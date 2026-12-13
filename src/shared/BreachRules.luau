--!strict
-- Pure rules of the Breach (decision 0148): every hour on the hour (UTC) a boss comes out of the huge Wave
-- Portal, every player in the hub sends their Titan, or without one their best animal (`entrant`, decision 0178),
-- and the server fights it here in real time: `start`,
-- then `advance` to each moment and `strike` for a player's taps. Its health is sized from the animals that
-- joined (`health`), so a full lobby and a pair both win in about TARGET seconds; it leaves unbeaten after
-- LEAVES. Then `results` gives each player's damage, who helped and the top three, and `prize` what each gets.
-- Not BattleRules.battle: that fights a wave's crowd from StationConfig.FOES and ends when side 1 is all down,
-- where this is one boss many times a foe's size against up to nine Titans that get back up. A Titan's own
-- numbers still come from BattleRules.fighter, so its stats do the same jobs as in a wave.
-- Deterministic: the same Titans and taps give the same fight. No Roblox APIs: the server passes the clock.

local BattleRules = require("./BattleRules")
local StationConfig = require("./StationConfig")
local StationProgress = require("./StationProgress")
local StationRewards = require("./StationRewards")
local StationRules = require("./StationRules")

local BreachRules = {}

type Owned = StationRules.Owned

-- When it comes: on the hour by the server's UTC clock, with a countdown on every screen for the last WARN
-- seconds. It does not come when fewer than MIN_TITANS animals can join from the hub (the plan's recommendation).
BreachRules.EVERY, BreachRules.WARN, BreachRules.MIN_TITANS = 3600, 300, 1

-- The bosses (SHANNON: several to pick from later; the Hydra is the only one yet). Every `swing` seconds it
-- bites one Titan for `bite` % of that Titan's max HP, and every `breathEvery`-th attack is its breath, `breath`
-- % on every Titan standing. Damage by share, so a weak Titan and a strong one stand about as long.
export type Boss = {
	id: string,
	name: string,
	asset: string,
	swing: number,
	bite: number,
	breath: number,
	breathEvery: number,
}
BreachRules.BOSSES = {
	{
		id = "hydra",
		name = "Eclipse Hydra",
		asset = "boss_hydra_forge",
		swing = 3,
		bite = 35,
		breath = 20,
		breathEvery = 4,
	},
} :: { Boss }
function BreachRules.boss(id: string): Boss?
	for _, b in BreachRules.BOSSES do
		if b.id == id then
			return b
		end
	end
	return nil
end

-- DRAFT, awaiting SHANNON (decision 0148). The health is what these Titans deal in TARGET seconds with each
-- player tapping EXPECT_CLICKS times a second; a lobby that does not tap is about a third slower and runs out
-- of time at LEAVES. A Titan knocked out is up again DOWN seconds later at full HP.
BreachRules.TARGET, BreachRules.LEAVES, BreachRules.EXPECT_CLICKS = 120, 150, 2
BreachRules.MIN_HEALTH = 100 -- low enough that one young animal alone can still win (decision 0178)
BreachRules.DOWN = 6

-- DRAFT, awaiting SHANNON: a helper did at least HELPER_PCT % of the boss's health; an animal that is not a
-- Titan only has to land a blow, as beside Titans it could not reach that share (decision 0178). Every helper gets the
-- chest (CHEST pays are counted in the player's own wave pays, StationRewards.wavePay, and EGG_PPM in a
-- million is the chance of an egg); the top three by damage also get TOP, if it was beaten. An egg here is the
-- one below the player's best (QA sweep, ECO-4: first place was the best egg every hour, alone in a server too).
BreachRules.HELPER_PCT = 0.2
BreachRules.CHEST = { pays = 3, samples = 5 }
BreachRules.EGG_PPM = 100000
BreachRules.TOP = {
	{ pays = 10, samples = 20, egg = true },
	{ pays = 6, samples = 12 },
	{ pays = 4, samples = 8 },
} :: { { pays: number, samples: number, egg: boolean? } }

-- The next hour's start after `now` (seconds since 1970, UTC).
function BreachRules.nextAt(now: number): number
	return (math.floor(now / BreachRules.EVERY) + 1) * BreachRules.EVERY
end

-- What `p` sends (decision 0178): the Titan in its slot, else their strongest animal, one that is not training
-- if there is one. War Camp and Den as in a wave. Nil: no animal.
function BreachRules.entrant(p: StationProgress.Profile): StationRules.Owned?
	for _, a in StationProgress.fighters(p) do
		if StationProgress.isTitan(a) then
			return a
		end
	end
	local best: StationProgress.Animal?, bestScore = nil, -1
	for _, a in p.animals do
		local score = BattleRules.powerOf(a) + (if a.at then 0 else 1e12)
		if score > bestScore then
			best, bestScore = a, score
		end
	end
	if best == nil then
		return nil
	end
	local q = table.clone(p) -- fighters() reads the team and the Titan slot
	local big = StationProgress.isTitan(best)
	q.team, q.titan = if big then {} else { best.id }, if big then best.id else nil
	return StationProgress.fighters(q)[1]
end

-- One blow: side 1 a Titan (`slot` is its player's place in the fight), side 2 the boss (slot 0), whose
-- breath also strikes the Titans in `also`. `hp` is the target's HP after it.
export type Hit = {
	t: number,
	side: number,
	slot: number,
	tslot: number,
	dmg: number,
	hp: number,
	power: boolean?,
	click: boolean?,
	also: { { slot: number, dmg: number, hp: number } }?,
}
export type Fight = {
	boss: Boss,
	hp: number,
	maxHp: number,
	t: number,
	titans: { BattleRules.Fighter },
	up: { number }, -- when each knocked-out Titan stands again
	struck: { number }, -- each player's strike clock: no more than one strike every STRIKE_GAP
	bossNext: number,
	attacks: number,
	bitten: number, -- the last Titan the boss bit: it bites round the line
	log: { Hit },
	over: string?, -- "won" or "left"
}

-- Whether Titan `i` stands at `t`; one whose DOWN is over gets up at full HP.
local function standing(fight: Fight, i: number, t: number): boolean
	local f = fight.titans[i]
	if f.hp <= 0 and fight.up[i] <= t then
		f.hp = f.maxHp
	end
	return f.hp > 0
end

local function hurt(fight: Fight, i: number, pct: number): (number, number)
	local f = fight.titans[i]
	local dmg = math.max(1, math.ceil(f.maxHp * pct / 100))
	f.hp = math.max(0, f.hp - dmg)
	if f.hp == 0 then
		fight.up[i] = fight.t + BreachRules.DOWN
		f.next = fight.up[i] + f.swing
	end
	return dmg, f.hp
end

local function strikeBoss(fight: Fight, hit: Hit)
	fight.hp = math.max(0, fight.hp - hit.dmg)
	hit.hp = fight.hp
	table.insert(fight.log, hit)
	if fight.hp <= 0 then
		fight.over = "won"
	end
end

-- A fight of `titans` (each player's Titan, in the players' order) against boss `id`, with `health` (or what
-- `health` gives).
function BreachRules.start(titans: { Owned }, id: string?, health: number?): Fight
	local boss = BreachRules.boss(id or "hydra") or BreachRules.BOSSES[1]
	local fighters, up, struck = {}, {}, {}
	for i, a in titans do
		table.insert(fighters, BattleRules.fighter(a, 1, i))
		table.insert(up, 0)
		table.insert(struck, -1)
	end
	local hp = health or BreachRules.health(titans, boss.id)
	return {
		boss = boss,
		hp = hp,
		maxHp = hp,
		t = 0,
		titans = fighters,
		up = up,
		struck = struck,
		bossNext = boss.swing,
		attacks = 0,
		bitten = 0,
		log = {},
		over = nil,
	}
end

-- Play the fight on to second `to` (from its start): every blow due by then, in time order (a Titan before
-- the boss at the same moment). It ends when the boss falls or at LEAVES.
function BreachRules.advance(fight: Fight, to: number)
	local stop = math.min(to, BreachRules.LEAVES)
	while fight.over == nil do
		local who, at = 0, fight.bossNext
		for i, f in fight.titans do
			if f.next < at or (f.next == at and who == 0) then
				who, at = i, f.next
			end
		end
		if at > stop then
			break
		end
		fight.t = at
		if who == 0 then
			local boss = fight.boss
			fight.attacks += 1
			fight.bossNext = at + boss.swing
			local up = {}
			for i in fight.titans do
				if standing(fight, i, at) then
					table.insert(up, i)
				end
			end
			if #up > 0 and fight.attacks % boss.breathEvery == 0 then
				local hit: Hit = { t = at, side = 2, slot = 0, tslot = up[1], dmg = 0, hp = 0, power = true, also = {} }
				for k, i in up do
					local dmg, hp = hurt(fight, i, boss.breath)
					if k == 1 then
						hit.dmg, hit.hp = dmg, hp
					else
						table.insert(hit.also :: any, { slot = i, dmg = dmg, hp = hp })
					end
				end
				table.insert(fight.log, hit)
			elseif #up > 0 then
				local i = up[1]
				for _, k in up do
					if k > fight.bitten then
						i = k
						break
					end
				end
				fight.bitten = i
				local dmg, hp = hurt(fight, i, boss.bite)
				table.insert(fight.log, { t = at, side = 2, slot = 0, tslot = i, dmg = dmg, hp = hp })
			end
		else
			local f = fight.titans[who]
			standing(fight, who, at)
			f.energy += f.gain
			local power = f.energy >= BattleRules.POWER_COST -- it fires itself: no press in the Breach
			if power then
				f.energy = 0
			end
			f.next = at + f.swing + f.rest
			local dmg = if power then f.dmg * BattleRules.POWER else f.dmg
			strikeBoss(fight, { t = at, side = 1, slot = who, tslot = 0, dmg = dmg, hp = 0, power = power })
		end
	end
	if fight.over == nil then
		fight.t = math.max(fight.t, stop)
		if stop >= BreachRules.LEAVES then
			fight.over = "left"
		end
	end
end

-- Player `slot` taps `n` times now (fight.t): each a strike of their Titan worth a click's share of its attack
-- (BattleRules.STRIKE_SECONDS of its attacking). Believed only as far as the clock allows: one strike every
-- STRIKE_GAP, at most a second's worth saved up. Returns how many landed (none while the Titan is down).
function BreachRules.strike(fight: Fight, slot: number, n: number): number
	local f = fight.titans[slot]
	if f == nil or fight.over or not standing(fight, slot, fight.t) then
		return 0
	end
	local gap = BattleRules.STRIKE_GAP
	local from = math.max(fight.struck[slot], fight.t - 1)
	local count = math.clamp(math.floor((fight.t - from) / gap + 1e-9), 0, math.max(0, math.floor(n)))
	fight.struck[slot] = from + count * gap
	local dmg = math.max(1, math.floor(f.dmg * BattleRules.STRIKE_SECONDS / (f.swing + f.rest)))
	for _ = 1, count do
		if fight.over == nil then
			strikeBoss(fight, { t = fight.t, side = 1, slot = slot, tslot = 0, dmg = dmg, hp = 0, click = true })
		end
	end
	return count
end

-- The boss's health for these Titans: what they deal in TARGET seconds, each tapping EXPECT_CLICKS a second.
function BreachRules.health(titans: { Owned }, id: string?): number
	local trial = BreachRules.start(titans, id, math.huge)
	local steps = BreachRules.TARGET * BreachRules.EXPECT_CLICKS
	for s = 1, steps do
		BreachRules.advance(trial, s / BreachRules.EXPECT_CLICKS)
		for i in trial.titans do
			BreachRules.strike(trial, i, 1)
		end
	end
	local sum = 0
	for _, e in trial.log do
		sum += if e.side == 1 then e.dmg else 0
	end
	return math.max(BreachRules.MIN_HEALTH, math.floor(sum))
end

-- After the fight: each player's damage (by slot), whether they helped, and the top three helpers' slots
-- (most damage first; a tie goes to the earlier slot).
export type Results = { dealt: { number }, helped: { boolean }, top: { number } }
function BreachRules.results(fight: Fight): Results
	local dealt, helped, order = {}, {}, {}
	for i in fight.titans do
		dealt[i] = 0
	end
	for _, e in fight.log do
		if e.side == 1 then
			dealt[e.slot] += e.dmg
		end
	end
	for i, d in dealt do
		local titan = fight.titans[i].role == StationConfig.TITAN
		helped[i] = d > 0 and (not titan or d >= fight.maxHp * BreachRules.HELPER_PCT / 100)
		if helped[i] then
			table.insert(order, i)
		end
	end
	table.sort(order, function(a: number, b: number): boolean
		return if dealt[a] ~= dealt[b] then dealt[a] > dealt[b] else a < b
	end)
	local top = {}
	for k = 1, math.min(#BreachRules.TOP, #order) do
		top[k] = order[k]
	end
	return { dealt = dealt, helped = helped, top = top }
end

-- A helper's reward as a StationRewards spec: the chest, an egg when `roll` (0 to 999,999) is under EGG_PPM,
-- and the prize of place `rank` (1 to 3, or nil) when the boss was beaten.
function BreachRules.prize(rank: number?, beaten: boolean, roll: number): StationRewards.Spec
	local top = if beaten and rank then BreachRules.TOP[rank] else nil
	local eggs = (if roll < BreachRules.EGG_PPM then 1 else 0) + (if top and top.egg then 1 else 0)
	return {
		pays = BreachRules.CHEST.pays + (if top then top.pays else 0),
		samples = BreachRules.CHEST.samples + (if top then top.samples else 0),
		egg = if eggs > 0 then "below" else nil,
		eggs = if eggs > 0 then eggs else nil,
	}
end

return BreachRules
