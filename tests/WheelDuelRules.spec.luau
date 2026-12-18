--!strict
local T = require("./framework")
local StationProgress = require("../src/shared/StationProgress")
local WheelDuelRules = require("../src/shared/WheelDuelRules")

local describe, it, expect = T.describe, T.it, T.expect
local W = WheelDuelRules

-- The sample's four: an attacker, a defender, a support and a Titan, all at `level`.
local function team(level: number?): ({ any }, any)
	local p = StationProgress.defaults(0)
	for _, s in { "lion", "rhino", "flamingo", "elephant" } do
		StationProgress.give(p, s, nil, level or 1)
	end
	return { p.animals[1], p.animals[2], p.animals[3] }, p.animals[4]
end
local function run(seed: number?): any
	local t, titan = team()
	local r = W.new(t, titan, seed or 7)
	W.startFight(r, 1)
	W.startRound(r)
	return r
end
-- Fighter `i`'s beat with move `top` and card `bot` (ids), pinned on its reels.
local function beat(r: any, i: number, top: string, bot: string)
	local u = r.me[i]
	u.top[1], u.bot[1] = top, bot
	W.beginBeat(r, i)
	return W.land(r, 1, 1)
end

-- A whole run by a bot that lands each press with chance `p` (and parries with `parry`), stops each reel on the card
-- it wants with chance `p` / 2 (else anywhere) and Perfect with chance `p`², redraws a Skull or a dud, and finishes the
-- weakest foe. Returns how many fights it won (3 is the run).
local function play(seed: number, p: number, parry: number, solo: boolean?): number
	local t, titan = team()
	local r = W.new(if solo then {} else t, titan, seed)
	local x = seed * 7919 + 1
	local function chance(): number
		x = (x * 48271) % 2147483647
		return x / 2147483647
	end
	local function hits(n: number, q: number): number
		local h = 0
		for _ = 1, n do
			h += if chance() < q then 1 else 0
		end
		return h
	end
	for f = 1, #W.FIGHTS do
		W.startFight(r, f)
		while true do
			W.startRound(r)
			if W.over(r) then
				break
			end
			for i in r.me do
				local u = r.me[i]
				if not u.down and not W.over(r) then
					W.beginBeat(r, i)
					local function stop(slot: string): number
						local reel = u[slot]
						local want = if slot == "top" then 0 else (table.find(reel, "amp3") or 0)
						if slot == "top" then
							repeat
								want = math.floor(chance() * #reel) + 1
							until reel[want] ~= "skull"
						end
						local at = if chance() < p / 2 then want else math.floor(chance() * #reel) + 1
						local roll = chance()
						W.stopped(r, slot, if roll < p * p then "perfect" elseif roll < p then "great" else "loose")
						return at
					end
					W.land(r, stop("top"), stop("bot"))
					local b = r.beat
					if b.move.id == "skull" and W.redraw(r) then
						W.land(r, stop("top"), b.bot)
					elseif (b.card.id == "skull" or b.card.id == "fizzle") and W.redraw(r) then
						W.land(r, b.top, stop("bot"))
					end
					if r.beat.move.id == "skull" then
						W.whiff(r)
					else
						local side, list = W.targets(r)
						local target = nil
						if side ~= "none" then
							local pool = if side == "foe" then r.foe else r.me
							target = list[1]
							for _, j in list do
								if pool[j].hp / pool[j].maxHp < pool[target].hp / pool[target].maxHp then
									target = j
								end
							end
						end
						local specs = W.specs(r)
						W.resolve(r, hits(#specs, p), #specs, target)
					end
				end
			end
			if W.over(r) then
				break
			end
			W.enemyPhase(r)
			for j in r.foe do
				if not r.foe[j].down and not W.over(r) then
					local eb = W.enemyLand(r, j)
					if not eb.skip then
						local specs = W.parrySpecs(r)
						W.enemyResolve(r, hits(#specs, parry), #specs)
					end
				end
			end
			W.endRound(r)
			if W.over(r) or r.round > 40 then
				break
			end
		end
		if W.over(r) ~= "won" then
			return f - 1
		end
		W.applyPick(r, W.picks(r)[1])
	end
	return #W.FIGHTS
end
local function rate(p: number, parry: number, solo: boolean?): number
	local won = 0
	for seed = 1, 300 do
		won += if play(seed, p, parry, solo) == #W.FIGHTS then 1 else 0
	end
	return math.floor(won / 3 + 0.5)
end

describe("WheelDuelRules", function()
	it("gives every role a move reel and an effect reel of real cards", function()
		for role, reels in W.REELS do
			for _, id in reels.top do
				expect(W.MOVES[id] ~= nil).toBeTruthy()
			end
			for _, id in reels.bot do
				expect(W.CARDS[id] ~= nil).toBeTruthy()
			end
			expect(W.CLASS[role] ~= nil).toBeTruthy()
		end
		local r = run()
		expect(#r.me).toBe(4)
		expect(r.me[4].cls).toBe("ATTACK") -- the Titan takes an attacker's reels
		expect(#r.foe).toBe(3)
		expect(W.new({}, nil, 1)).toBeNil()
	end)

	it("amplifies a move with a 3x card into more presses, and a Clutch into one", function()
		local r = run()
		local amp = beat(r, 1, "swipe", "amp3")
		expect(amp.type).toBe("spread")
		expect(#W.specs(r)).toBe(3)
		amp = beat(r, 1, "bite", "amp3")
		expect(amp.type).toBe("scale")
		local plain = W.HW.hold.narrow * 1.25
		local specs = W.specs(r)
		expect(#specs).toBe(3)
		expect(math.abs(specs[1].window - plain * 0.65) < 1e-6).toBeTruthy() -- the scaled form's window is narrower
		beat(r, 1, "bite", "clutch")
		expect(#W.specs(r)).toBe(1)
		beat(r, 2, "cover", "amp3")
		expect(#W.specs(r)).toBe(9) -- arrows: three times three
		expect(beat(r, 1, "swipe", "dbl")).toBeNil() -- 2x doubles, it does not amplify
	end)

	it("grades by the share of presses landed, and a chain grows until a Miss", function()
		local r = run()
		beat(r, 1, "swipe", "amp3")
		expect((W.resolve(r, 3, 3, 1))).toBe("perfect")
		expect(math.abs(r.chain - 0.1) < 1e-9).toBeTruthy()
		beat(r, 1, "swipe", "amp3")
		expect((W.resolve(r, 2, 3, 1))).toBe("great")
		beat(r, 1, "swipe", "amp3")
		expect((W.resolve(r, 1, 3, 1))).toBe("good")
		expect(math.abs(r.chain - 0.3) < 1e-9).toBeTruthy()
		beat(r, 1, "swipe", "amp3")
		expect((W.resolve(r, 0, 3, 1))).toBe("miss")
		expect(r.chain).toBe(0)
		beat(r, 1, "swipe", "net")
		expect((W.resolve(r, 0, 1, 1))).toBe("good") -- the Safety Net
	end)

	it("fizzles a Clutch below Perfect, and spreads a 3x swipe over three foes", function()
		local r = run()
		beat(r, 1, "bite", "clutch")
		local _, ev, info = W.resolve(r, 0, 1, 1)
		expect(info.fizzled).toBeTruthy()
		expect(ev[1].amount).toBe(0)
		r = run()
		beat(r, 1, "swipe", "amp3")
		_, ev = W.resolve(r, 3, 3, 2)
		local hit = {}
		for _, e in ev do
			if e.t == "dmg" then
				hit[e.unit] = true
			end
		end
		expect(hit[1] and hit[2] and hit[3]).toBeTruthy()
	end)

	it("cuts a hit by the parry, sends it to a taunting animal, and a brace softens it", function()
		local r = run()
		for _, u in r.me do
			u.maxHp, u.hp = 1e6, 1e6
		end
		local function struck(parry: number): (number, number)
			r.foe[1].top, r.foe[1].bot = { "ebite" }, { "skull" }
			local eb = W.enemyLand(r, 1)
			local before = r.me[eb.primary].hp
			W.enemyResolve(r, parry, 1)
			return before - r.me[eb.primary].hp, eb.primary
		end
		local full = struck(0)
		local parried = struck(1)
		expect(parried < full * 0.2).toBeTruthy()
		r.me[2].st.taunt = 1
		local _, who = struck(0)
		expect(who).toBe(2)
		r.me[2].st.brace = 0.3
		local braced = struck(0)
		expect(braced < full).toBeTruthy()
	end)

	it("grades a reel's stop by how centred it is, and Focus builds on Perfects and breaks on a Loose stop", function()
		local r = run()
		expect(W.stopGrade(0.05)).toBe("perfect")
		expect(W.stopGrade(0.2)).toBe("great")
		expect(W.stopGrade(0.4)).toBe("loose")
		beat(r, 1, "swipe", "steady")
		W.stopped(r, "top", "perfect")
		W.stopped(r, "bot", "perfect")
		expect(r.focus).toBe(2)
		expect(math.abs(W.stopPay(r) - (1 + 2 * W.K.FOCUS + W.K.PERFECT_TWO)) < 1e-9).toBeTruthy()
		local loose = run()
		beat(loose, 1, "swipe", "steady")
		W.stopped(loose, "top", "loose")
		W.stopped(loose, "bot", "great")
		expect(W.stopPay(loose)).toBe(1)
		local _, a = W.resolve(r, 1, 1, 1)
		local _, b = W.resolve(loose, 1, 1, 1)
		expect(a[1].amount > b[1].amount).toBeTruthy() -- the same swipe, stopped better
		r.focus = 3
		beat(r, 1, "swipe", "steady")
		W.stopped(r, "top", "loose")
		expect(r.focus).toBe(0)
	end)

	it("offers three upgrades after a fight, and heals the team and raises the fallen", function()
		local r = run()
		r.me[1].down, r.me[1].hp = true, 0
		r.me[2].hp = 1
		local opts = W.picks(r)
		expect(#opts).toBe(3)
		local o = opts[1]
		local u = r.me[o.who]
		local before = #u[o.reel]
		W.applyPick(r, o)
		expect(#u[o.reel]).toBe(if o.type == "swap" then before else before + 1)
		expect(r.me[1].down).toBeFalsy()
		expect(r.me[1].hp > 0).toBeTruthy()
		expect(r.me[2].hp > 1).toBeTruthy()
	end)

	it("rewards skill and parrying over a whole run (the bots)", function()
		local sharp, average, weak = rate(0.95, 0.95), rate(0.75, 0.75), rate(0.45, 0.45)
		local noParry, solo = rate(0.75, 0), rate(0.75, 0.75, true)
		print(
			`WheelDuel runs won: sharp {sharp}%, average {average}%, weak {weak}%, average never parrying {noParry}%, average with the Titan alone {solo}%`
		)
		expect(solo >= 30).toBeTruthy() -- a new player fields one animal
		expect(sharp > average and average > weak).toBeTruthy()
		expect(noParry < average).toBeTruthy()
		expect(sharp >= 50).toBeTruthy()
	end)
end)
