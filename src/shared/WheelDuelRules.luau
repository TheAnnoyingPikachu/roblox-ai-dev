--!strict
-- Wheel Duel (decision 0198), the base of the combat SHANNON picked on 16 December 2026: every fighter has two
-- reels of cards, the top one its attack and the bottom one its power card. The player stops all of them in a row,
-- may nudge one a card, then plays a chain of presses, one per fighter, whose kind each power card decides. A run
-- of presses that are not a Miss is a chain (LINK more for every link), the same symbol on two to four power cards
-- pays like a slot line, and four of a kind is a jackpot. Then the Legion acts, and its power attack is parried.
-- Ported from the browser sample ("Wheel Duel: card chain", the combat concepts page); its numbers are drafts.
-- Pure: no Roblox APIs. Mutates the duel it is given, as RumbleRules does.

local RumbleRules = require("./RumbleRules")
local StationConfig = require("./StationConfig")
local Rng = require("./Rng")

local WheelDuelRules = {}

export type Grade = string -- "perfect" | "great" | "good" | "miss"
export type Card = {
	id: string,
	name: string,
	slot: string, -- "top" | "bot"
	about: string,
	-- top: the attack
	stars: number?,
	pow: number?,
	finish: boolean?,
	exposed: boolean?,
	shield: number?,
	hex: boolean?,
	heal: number?,
	all: boolean?,
	-- bot: the power card
	icon: string?,
	sym: string?, -- "fury" | "guard" | "spirit" | "storm" | "wild"; nil: a Fumble
	press: string?, -- "tap" | "stop" | "hold" | "combo" | "mash"; nil: no press
	mult: number?,
	worth: number?, -- a rough worth, for the bot and the suggestion of what to nudge to
	role: string?, -- only this role's reel holds it; nil: any
	crit: { [string]: number }?,
	twice: boolean?,
	keys: number?, -- a combo's length
	healAll: number?,
	bleed: number?,
	execute: number?,
	again: number?,
	taunt: number?,
	counter: number?,
	mark: boolean?,
	encore: number?,
	splash: number?,
	stun: boolean?,
	perLink: number?,
}
export type Fighter = {
	name: string,
	s: string,
	v: string?,
	role: string, -- "attack" | "defense" | "utility" | "titan"
	hp: number,
	maxHp: number,
	atk: number,
	wide: number, -- Speed's wider windows (RumbleRules.unit)
	exposed: boolean,
	top: { string }, -- the reels: card ids, N each
	bot: { string },
}
export type Foe = {
	id: string,
	name: string,
	model: string,
	role: string,
	boss: boolean,
	hp: number,
	maxHp: number,
	atk: number,
	hex: boolean,
	stun: boolean,
	mark: boolean,
	bleed: { amount: number, turns: number }?,
}
export type Intent = { kind: string, target: number } -- kind: "hit" | "power" | "heal"
export type Match = { n: number, sym: string?, who: { number }, mult: number }
export type Event = {
	t: string, -- "dmg" | "heal" | "shield" | "status" | "jackpot" | "nudge"
	side: string?, -- "me" | "foe"
	unit: number?,
	amount: number?,
	why: string?,
	ko: boolean?,
	text: string?,
	shield: number?,
}
export type Duel = {
	rng: Rng.State,
	squad: number,
	round: number,
	me: { Fighter },
	foe: { Foe },
	land: { { top: number?, bot: number? } },
	match: Match,
	links: number,
	nudges: number,
	shield: number,
	mark: number,
	taunt: number?,
	counter: number?,
	encore: number,
	again: { number },
	intent: { Intent? },
	grades: { Grade },
	pays: { number },
	won: boolean?,
	stats: { [string]: number },
}

WheelDuelRules.N = 6 -- cards on a reel
WheelDuelRules.K = {
	EDGE = 1.25,
	WEAK = 0.8,
	ALL = 0.6,
	LINK = 0.1,
	PAIR = 1.15,
	TRIPLE = 1.3,
	JACK = 1.5,
	JACKHIT = 1.2,
	NUDGES = 2,
	NUDGECAP = 3,
	COAST = 0.45, -- how far a stopped reel may coast, in cards
	POWER = 2.2, -- a foe's power attack, times its hit
	BOSSALL = 0.7, -- a boss's power attack hits everyone at this share
	BOSSSTUN = 0.5,
	FINISH = 1.5,
	EXPOSED = 1.3,
	HEX = 0.75,
	MARK = 1.25,
	FHEAL = 0.15,
	MAXR = 20,
}
local K = WheelDuelRules.K
WheelDuelRules.SYMBOLS = {
	fury = { icon = "🔥", name = "Fury" },
	guard = { icon = "🛡️", name = "Guard" },
	spirit = { icon = "✨", name = "Spirit" },
	storm = { icon = "⚡", name = "Storm" },
	wild = { icon = "⭐", name = "Wild" },
}
WheelDuelRules.PRESS_NAME = { tap = "Ring", stop = "Needle", hold = "Hold", combo = "Arrows", mash = "Mash" }

-- Top reels: the attack. The names are the game's moves (RumbleRules.MOVES), the stars their weight.
local function top(role: string, w: number, pow: number, extra: { [string]: any }?): Card
	local m = RumbleRules.MOVES[role][w]
	local c: any = { id = `{role}_{w}`, name = m.name, slot = "top", stars = w, pow = pow, about = "A clean hit" }
	for k, v in extra or {} do
		c[k] = v
	end
	return c :: Card
end
WheelDuelRules.TOP = {
	attack = {
		top("attack", 1, 1),
		top("attack", 2, 1.5),
		top("attack", 3, 2, { finish = true, about = "Half again as hard on an enemy under half health" }),
		top("attack", 4, 3, { exposed = true, about = "Huge, but this animal takes 30% more this turn" }),
	},
	defense = {
		top("defense", 1, 1),
		top("defense", 2, 1.4, { shield = 0.8, about = "Adds a small team shield" }),
		top("defense", 3, 1.8, { shield = 1.6, about = "Adds a team shield" }),
		top("defense", 4, 1.6, { all = true, about = "Hits every enemy" }),
	},
	utility = {
		top("utility", 1, 1),
		top("utility", 2, 1.4, { hex = true, about = "The target hits 25% softer this turn" }),
		top("utility", 3, 0.8, { heal = 0.25, about = "Heals your weakest animal" }),
		top("utility", 4, 1.7, { all = true, about = "Hits every enemy" }),
	},
	titan = {
		top("titan", 1, 1),
		top("titan", 2, 1.5),
		top("titan", 3, 2.1),
		top("titan", 4, 1.8, { all = true, about = "Hits every enemy" }),
	},
} :: { [string]: { Card } }

-- Bottom reels: the power card. It decides the press and adds an effect.
local function bot(
	id: string,
	name: string,
	icon: string,
	sym: string?,
	press: string?,
	mult: number,
	worth: number,
	about: string,
	extra: { [string]: any }?
): Card
	local c: any =
		{ id = id, name = name, icon = icon, sym = sym, press = press, mult = mult, worth = worth, about = about }
	c.slot = "bot"
	for k, v in extra or {} do
		c[k] = v
	end
	return c :: Card
end
WheelDuelRules.BOT = {
	bot("fumble", "Fumble", "💤", nil, nil, 0.6, 0, "No press. The attack lands at 60%"),
	bot("strike", "Power Strike", "💥", "fury", "tap", 1.35, 2, "Hits 35% harder"),
	bot("sure", "Sure Shot", "🎯", "fury", "stop", 1, 2, "A Perfect hits 80% harder, a Great 30%", {
		crit = { perfect = 1.8, great = 1.3 },
	}),
	bot("flurry", "Flurry", "🌀", "storm", "combo", 0.7, 2.2, "The attack lands twice at 70%", { twice = true }),
	bot("frenzy", "Frenzy", "🥁", "storm", "mash", 1.5, 2.4, "Hits 50% harder"),
	bot("guard", "Guard", "🛡️", "guard", "hold", 1, 1.6, "Adds a team shield for this turn", { shield = 1.5 }),
	bot("wind", "Second Wind", "💚", "spirit", "tap", 1, 1.6, "Heals your weakest animal", { heal = 0.25 }),
	bot("wild", "Wild", "⭐", "wild", "tap", 1.25, 2.6, "Hits 25% harder and matches any symbol"),
	bot(
		"rend",
		"Rend",
		"🩸",
		"fury",
		"stop",
		1.1,
		2.3,
		"The target bleeds for 35% of the hit on its next two turns",
		{
			bleed = 0.35,
			role = "attack",
		}
	),
	bot("finisher", "Finisher", "☠️", "fury", "hold", 1.2, 2.4, "Twice as hard on an enemy under half health", {
		execute = 2,
		role = "attack",
	}),
	bot("again", "Pounce Again", "🐾", "storm", "combo", 1, 2.5, "After the chain, half of the hit lands again", {
		again = 0.5,
		role = "attack",
	}),
	bot("wall", "Iron Wall", "🧱", "guard", "hold", 0.8, 2, "A big team shield for this turn", {
		shield = 3.5,
		role = "defense",
	}),
	bot(
		"taunt",
		"Taunt",
		"📣",
		"guard",
		"stop",
		1,
		1.8,
		"Enemies aim at this animal this turn, and it takes 40% less",
		{
			taunt = 0.6,
			role = "defense",
		}
	),
	bot(
		"counter",
		"Counter",
		"🔁",
		"guard",
		"tap",
		1,
		2,
		"A Great or better parry this turn hits the attacker back",
		{
			counter = 3,
			role = "defense",
		}
	),
	bot("bless", "Blessing", "🌿", "spirit", "combo", 0.8, 2, "Heals the whole team", {
		healAll = 0.12,
		keys = 4,
		role = "utility",
	}),
	bot("mark", "Mark", "🔮", "spirit", "combo", 1, 2.1, "The target takes 25% more for the rest of the chain", {
		mark = true,
		role = "utility",
	}),
	bot("encore", "Encore", "🎶", "spirit", "stop", 1, 2, "The next animal in the chain hits 40% harder", {
		encore = 1.4,
		role = "utility",
	}),
	bot("after", "Aftershock", "🌋", "storm", "mash", 1, 2.5, "Every other enemy takes half of the hit", {
		splash = 0.5,
		role = "titan",
	}),
	bot(
		"roar",
		"Roar",
		"🗯️",
		"storm",
		"mash",
		1,
		2.6,
		"On a Good or better the target loses its turn (a boss hits at half)",
		{
			stun = true,
			role = "titan",
		}
	),
	bot("stampede", "Stampede", "💨", "fury", "mash", 1, 2.4, "20% harder for every link already in the chain", {
		perLink = 0.2,
		role = "titan",
	}),
} :: { Card }
local CARD: { [string]: Card } = {}
for _, list in WheelDuelRules.TOP do
	for _, c in list do
		CARD[c.id] = c
	end
end
for _, c in WheelDuelRules.BOT do
	CARD[c.id] = c
end
WheelDuelRules.CARD = CARD
-- A fresh reel pair for each role: top two ★, two ★★, one ★★★, one ★★★★; bottom four power cards and two Fumbles.
WheelDuelRules.START_TOP = { 1, 3, 1, 2, 4, 2 }
WheelDuelRules.START_BOT = {
	attack = { "strike", "fumble", "finisher", "sure", "fumble", "flurry" },
	defense = { "guard", "fumble", "wall", "strike", "fumble", "taunt" },
	utility = { "wind", "fumble", "mark", "strike", "fumble", "bless" },
	titan = { "frenzy", "fumble", "after", "strike", "fumble", "roar" },
} :: { [string]: { string } }

-- The Legion's squads, each sized to the team that fights it: a foe's health is FOE_SIZE's `hp` times the team's
-- damage added up, its hit `atk` times the team's average health (the browser sample's balance at any level), then
-- times its squad's own `hp` and `atk`. One duel is one fight, so the squads are tougher than the sample's, whose
-- run of three carried the team's health from fight to fight; the spec's bots check the ladder.
WheelDuelRules.FOE_SIZE = {
	attack = { hp = 2.27, atk = 0.29 },
	defense = { hp = 3.18, atk = 0.2 },
	utility = { hp = 1.82, atk = 0.16 },
	boss = { hp = 7.9, atk = 0.31 },
} :: { [string]: { hp: number, atk: number } }
WheelDuelRules.SQUADS = {
	{ name = "Scouts", hp = 1.6, atk = 1.8, foes = { "shadow_knight", "shieldbearer", "battle_priest" } },
	{
		name = "Vanguard",
		hp = 1.4,
		atk = 1.5,
		foes = { "shadow_knight", "shieldbearer", "battle_priest", "shadow_archer" },
	},
	{
		name = "Warband",
		hp = 1.35,
		atk = 1.45,
		foes = { "heavy_knight", "ogre_enforcer", "battle_priest" },
		boss = "ogre_enforcer",
	},
} :: { { name: string, hp: number, atk: number, foes: { string }, boss: string? } }

local BEATS = { defense = "attack", attack = "utility", utility = "defense" } :: { [string]: string }
function WheelDuelRules.edge(a: string, b: string): number
	return if BEATS[a] == b then K.EDGE elseif BEATS[b] == a then K.WEAK else 1
end

local function roll(d: Duel): number
	local x, s = Rng.next(d.rng)
	d.rng = s
	return x
end
local function pick<T>(d: Duel, list: { T }): T
	return list[math.floor(roll(d) * #list) + 1]
end
local function alive(list: { any }): { number }
	local out = {}
	for i, u in list do
		if u.hp > 0 then
			table.insert(out, i)
		end
	end
	return out
end
WheelDuelRules.alive = alive
local function wrap(i: number): number
	return (i - 1) % WheelDuelRules.N + 1
end
WheelDuelRules.wrap = wrap

-- A duel for `team` (owned animals in order, the Titan last) against squad `squad` (1 to 3). Nil if the team
-- is empty.
function WheelDuelRules.new(team: { any }, titan: any?, squad: number, seed: number): Duel?
	local me: { Fighter } = {}
	local function add(a: any, isTitan: boolean)
		local u = RumbleRules.unit(a, isTitan)
		local tops = {}
		for _, w in WheelDuelRules.START_TOP do
			table.insert(tops, `{u.role}_{w}`)
		end
		table.insert(me, {
			name = u.name,
			s = u.s,
			v = u.v,
			role = u.role,
			hp = u.hp,
			maxHp = u.maxHp,
			atk = u.dmg,
			wide = u.wide,
			exposed = false,
			top = tops,
			bot = table.clone(WheelDuelRules.START_BOT[u.role]),
		})
	end
	for _, a in team do
		add(a, false)
	end
	if titan then
		add(titan, true)
	end
	local sq = WheelDuelRules.SQUADS[squad]
	if #me == 0 or sq == nil then
		return nil
	end
	local dmg, hp = 0, 0
	for _, u in me do
		dmg += u.atk
		hp += u.maxHp
	end
	local foes: { Foe } = {}
	for _, id in sq.foes do
		local f = StationConfig.foe(id) :: any
		local boss = sq.boss == id
		local size = WheelDuelRules.FOE_SIZE[if boss then "boss" else f.role]
		local h = math.max(1, math.floor(size.hp * sq.hp * dmg))
		table.insert(foes, {
			id = id,
			name = f.name,
			model = f.model,
			role = if boss then "titan" else f.role,
			boss = boss,
			hp = h,
			maxHp = h,
			atk = size.atk * sq.atk * hp / #me,
			hex = false,
			stun = false,
			mark = false,
			bleed = nil,
		})
	end
	local land = {}
	for _ in me do
		table.insert(land, {})
	end
	return {
		rng = Rng.seed(seed, squad),
		squad = squad,
		round = 0,
		me = me,
		foe = foes,
		land = land,
		match = { n = 0, who = {}, mult = 1 },
		links = 0,
		nudges = K.NUDGES,
		shield = 0,
		mark = 1,
		encore = 0,
		again = {},
		intent = {},
		grades = {},
		pays = {},
		won = nil,
		stats = {
			perfect = 0,
			great = 0,
			good = 0,
			miss = 0,
			pairs = 0,
			triples = 0,
			jackpots = 0,
			fumbles = 0,
			best = 0,
		},
	}
end

-- The card fighter `u` landed on reel `slot`, or nil before it stops.
function WheelDuelRules.card(d: Duel, u: number, slot: string): Card?
	local k = (d.land[u] :: any)[slot]
	return if k then CARD[(d.me[u] :: any)[slot][k]] else nil
end

function WheelDuelRules.fixMark(d: Duel): number
	local f = d.foe[d.mark]
	if f == nil or f.hp <= 0 then
		d.mark = alive(d.foe)[1] or 1
	end
	return d.mark
end

-- A new round: the reels clear and every live foe says what it will do (one of them its power attack).
function WheelDuelRules.startRound(d: Duel)
	d.round += 1
	d.links, d.match, d.grades, d.again, d.encore = 0, { n = 0, who = {}, mult = 1 }, {}, {}, 0
	for u in d.me do
		d.land[u] = {}
	end
	local live, me = alive(d.foe), alive(d.me)
	local power = if #live > 0 then pick(d, live) else 0
	local hurt = false
	for _, j in live do
		hurt = hurt or d.foe[j].hp < d.foe[j].maxHp * 0.7
	end
	d.intent = {}
	for j, f in d.foe do
		if f.hp > 0 and #me > 0 then
			d.intent[j] = {
				kind = if j == power then "power" elseif f.role == "utility" and hurt then "heal" else "hit",
				target = pick(d, me),
			}
		end
	end
	WheelDuelRules.fixMark(d)
end

-- The reels still spinning, in the order they are stopped: each live fighter's top, then its bottom.
function WheelDuelRules.pending(d: Duel): { { any } }
	local out = {}
	for _, u in alive(d.me) do
		for _, slot in { "top", "bot" } do
			if (d.land[u] :: any)[slot] == nil then
				table.insert(out, { u, slot })
			end
		end
	end
	return out
end

-- The slot line on the power row: the same symbol on two, three or four fighters (a Wild matches any).
function WheelDuelRules.matchOf(d: Duel): Match
	local best: Match = { n = 0, who = {}, mult = 1 }
	for _, sym in { "fury", "guard", "spirit", "storm" } do
		local who = {}
		for _, u in alive(d.me) do
			local c = WheelDuelRules.card(d, u, "bot")
			if c and (c.sym == sym or c.sym == "wild") then
				table.insert(who, u)
			end
		end
		if #who > best.n then
			best = { n = #who, sym = sym, who = who, mult = 1 }
		end
	end
	if best.n < 2 then
		return { n = 0, who = {}, mult = 1 }
	end
	best.mult = if best.n >= 4 then K.JACK elseif best.n == 3 then K.TRIPLE else K.PAIR
	return best
end

-- Stops reel `slot` of fighter `u` where it was (`at`, in cards: 0 is the first card's left edge) when the
-- key went down; it coasts a little, which is the luck. Returns the card it lands on (1 to N).
function WheelDuelRules.stop(d: Duel, u: number, slot: string, at: number): number
	local coast = (roll(d) * 2 - 1) * K.COAST
	local k = wrap(math.floor(at + coast) + 1);
	(d.land[u] :: any)[slot] = k
	d.match = WheelDuelRules.matchOf(d)
	return k
end

-- Moves a stopped reel one card (`dir` 1 or -1) for a nudge. False when none is left.
function WheelDuelRules.nudge(d: Duel, u: number, slot: string, dir: number): boolean
	local k = (d.land[u] :: any)[slot]
	if d.nudges < 1 or k == nil or d.me[u].hp <= 0 then
		return false
	end
	(d.land[u] :: any)[slot] = wrap(k + dir)
	d.nudges -= 1
	d.match = WheelDuelRules.matchOf(d)
	return true
end

local function hurt(d: Duel, ev: { Event }, j: number, x: number, why: string?): number
	local f = d.foe[j]
	if f == nil or f.hp <= 0 then
		return 0
	end
	local n = math.min(f.hp, math.max(1, math.floor(x + 0.5)))
	f.hp -= n
	table.insert(ev, { t = "dmg", side = "foe", unit = j, amount = n, why = why, ko = f.hp <= 0 })
	return n
end
local function weakest(d: Duel): number?
	local best: number? = nil
	for _, i in alive(d.me) do
		if best == nil or d.me[i].hp / d.me[i].maxHp < d.me[best].hp / d.me[best].maxHp then
			best = i
		end
	end
	return best
end
local function heal(d: Duel, ev: { Event }, i: number?, share: number)
	local u = if i then d.me[i] else nil
	if u == nil or u.hp <= 0 then
		return
	end
	local h = math.min(u.maxHp - u.hp, math.floor(u.maxHp * share + 0.5))
	if h > 0 then
		u.hp += h
		table.insert(ev, { t = "heal", side = "me", unit = i, amount = h })
	end
end
local function status(ev: { Event }, side: string, i: number, text: string)
	table.insert(ev, { t = "status", side = side, unit = i, text = text })
end

-- Fighter `u`'s link of the chain, its press graded `g` (nil when its power card has no press).
function WheelDuelRules.attack(d: Duel, u: number, g: Grade?): { Event }
	local A, ev = d.me[u], {} :: { Event }
	local t, b = WheelDuelRules.card(d, u, "top"), WheelDuelRules.card(d, u, "bot")
	if A.hp <= 0 or t == nil or b == nil or #alive(d.foe) == 0 then
		return ev
	end
	WheelDuelRules.fixMark(d)
	local pressed = b.press ~= nil
	local grade = g or "miss"
	local pay = if pressed then RumbleRules.pay(grade) else 1
	local ok = pressed and grade ~= "miss"
	local mult = (b.mult :: number) * pay * (1 + K.LINK * d.links)
	if b.crit and b.crit[grade] then
		mult *= b.crit[grade]
	end
	if b.perLink then
		mult *= 1 + b.perLink * d.links
	end
	if table.find(d.match.who, u) then
		mult *= d.match.mult
	end
	if d.encore > 0 then
		mult *= d.encore
		d.encore = 0
	end
	local target = d.mark
	local list = if t.all then alive(d.foe) else { target }
	local total = 0
	for _ = 1, if b.twice then 2 else 1 do
		for _, j in list do
			local F = d.foe[j]
			if F.hp > 0 then
				local e = WheelDuelRules.edge(A.role, F.role)
				local x = A.atk * (t.pow :: number) * mult * (if t.all then K.ALL else 1) * e
				x *= if F.mark then K.MARK else 1
				if t.finish and F.hp * 2 < F.maxHp then
					x *= K.FINISH
				end
				if b.execute and F.hp * 2 < F.maxHp then
					x *= b.execute
				end
				total += hurt(d, ev, j, x, if e > 1 then "up" elseif e < 1 then "down" else nil)
			end
		end
	end
	if b.splash then
		for _, j in alive(d.foe) do
			if not table.find(list, j) then
				hurt(d, ev, j, total * b.splash, "splash")
			end
		end
	end
	d.stats.best = math.max(d.stats.best, total)
	local sh = math.floor(A.atk * ((t.shield or 0) + (b.shield or 0)) * pay + 0.5)
	if sh > 0 then
		d.shield += sh
		table.insert(ev, { t = "shield", amount = sh })
	end
	if t.heal then
		heal(d, ev, weakest(d), t.heal * pay)
	end
	if b.heal then
		heal(d, ev, weakest(d), b.heal * pay)
	end
	if b.healAll then
		for _, i in alive(d.me) do
			heal(d, ev, i, b.healAll * pay)
		end
	end
	local F = d.foe[target]
	if t.hex and F.hp > 0 then
		F.hex = true
		status(ev, "foe", target, "HEXED")
	end
	if t.exposed then
		A.exposed = true
		status(ev, "me", u, "EXPOSED")
	end
	if ok then
		if b.taunt then
			d.taunt = u
			status(ev, "me", u, "TAUNT")
		end
		if b.counter then
			d.counter = u
			status(ev, "me", u, "COUNTER SET")
		end
		if b.encore then
			d.encore = 1 + (b.encore - 1) * pay
			status(ev, "me", u, "ENCORE")
		end
		if b.mark and F.hp > 0 then
			F.mark = true
			status(ev, "foe", target, "MARKED")
		end
		if b.stun and F.hp > 0 then
			F.stun = true
			status(ev, "foe", target, if F.boss then "SHAKEN" else "STUNNED")
		end
		if b.bleed and F.hp > 0 and total > 0 then
			F.bleed = { amount = math.max(1, math.floor(total * b.bleed + 0.5)), turns = 2 }
			status(ev, "foe", target, "BLEEDING")
		end
		if b.again and total > 0 then
			table.insert(d.again, math.floor(total * b.again + 0.5))
		end
	end
	if pressed then
		d.links = if ok then d.links + 1 else 0
		table.insert(d.grades, grade)
		table.insert(d.pays, RumbleRules.pay(grade))
		d.stats[grade] += 1
	else
		d.stats.fumbles += 1
	end
	return ev
end

-- After the last link: Pounce Again's echoes, a jackpot's team hit, and a nudge for a chain of only Great or better.
function WheelDuelRules.chainEnd(d: Duel): { Event }
	local ev, m = {} :: { Event }, d.match
	for _, x in d.again do
		if #alive(d.foe) > 0 then
			hurt(d, ev, WheelDuelRules.fixMark(d), x, "again")
		end
	end
	d.again = {}
	if m.n >= 4 and #alive(d.foe) > 0 then
		local pay = 1
		if #d.grades > 0 then
			pay = 0
			for _, g in d.grades do
				pay += RumbleRules.pay(g)
			end
			pay /= #d.grades
		end
		local x = 0
		for _, i in alive(d.me) do
			x += d.me[i].atk
		end
		table.insert(ev, { t = "jackpot" })
		for _, j in alive(d.foe) do
			hurt(d, ev, j, x * K.JACKHIT * pay, "jackpot")
		end
	end
	if m.n >= 2 then
		local k = if m.n >= 4 then "jackpots" elseif m.n == 3 then "triples" else "pairs"
		d.stats[k] += 1
	end
	local clean = #d.grades > 0
	for _, g in d.grades do
		clean = clean and (g == "perfect" or g == "great")
	end
	if clean and d.nudges < K.NUDGECAP then
		d.nudges += 1
		table.insert(ev, { t = "nudge" })
	end
	for _, f in d.foe do
		f.mark = false
	end
	d.encore = 0
	return ev
end

-- Whether foe `j`'s act this turn is its power attack, which the player parries.
function WheelDuelRules.needsParry(d: Duel, j: number): boolean
	local f, it = d.foe[j], d.intent[j]
	return it ~= nil and f.hp > 0 and it.kind == "power" and not (f.stun and not f.boss) and #alive(d.me) > 0
end

-- Who foe `j` hits: a taunting fighter, else the one it said, else the first one standing.
function WheelDuelRules.aimOf(d: Duel, j: number): number
	local it = d.intent[j]
	if d.taunt and d.me[d.taunt].hp > 0 then
		return d.taunt
	elseif it and d.me[it.target].hp > 0 then
		return it.target
	end
	return alive(d.me)[1] or 1
end

-- Foe `j` acts; `g` grades the parry of its power attack.
function WheelDuelRules.foeAct(d: Duel, j: number, g: Grade?): { Event }
	local F, it, ev = d.foe[j], d.intent[j], {} :: { Event }
	if it == nil or F.hp <= 0 then
		return ev
	end
	if F.bleed then
		hurt(d, ev, j, F.bleed.amount, "bleed")
		F.bleed.turns -= 1
		if F.bleed.turns <= 0 then
			F.bleed = nil
		end
		if F.hp <= 0 then
			return ev
		end
	end
	local soft = 1
	if F.stun then
		F.stun = false
		if not F.boss then
			status(ev, "foe", j, "LOSES ITS TURN")
			return ev
		end
		soft = K.BOSSSTUN
	end
	if #alive(d.me) == 0 then
		return ev
	end
	if it.kind == "heal" then
		local live = alive(d.foe)
		local low = live[1]
		for _, k in live do
			if d.foe[k].hp / d.foe[k].maxHp < d.foe[low].hp / d.foe[low].maxHp then
				low = k
			end
		end
		local X = d.foe[low]
		local h = math.min(X.maxHp - X.hp, math.floor(X.maxHp * K.FHEAL + 0.5))
		if h > 0 then
			X.hp += h
			table.insert(ev, { t = "heal", side = "foe", unit = low, amount = h })
		end
		return ev
	end
	local power = it.kind == "power"
	local all = power and F.boss
	local list = if all then alive(d.me) else { WheelDuelRules.aimOf(d, j) }
	for _, i in list do
		local U = d.me[i]
		local x = F.atk * soft * WheelDuelRules.edge(F.role, U.role)
		x *= (if F.hex then K.HEX else 1) * (if U.exposed then K.EXPOSED else 1)
		if d.taunt == i then
			x *= CARD.taunt.taunt :: number
		end
		if power then
			x *= K.POWER * (if all then K.BOSSALL else 1) * RumbleRules.LET[g or "miss"]
		end
		local n = math.floor(x + 0.5)
		local sh = math.min(d.shield, n)
		d.shield -= sh
		n = math.min(U.hp, n - sh)
		U.hp -= n
		table.insert(ev, { t = "dmg", side = "me", unit = i, amount = n, shield = sh, ko = U.hp <= 0 })
	end
	local c = d.counter
	if power and c and d.me[c].hp > 0 and (g == "perfect" or g == "great") then
		hurt(d, ev, j, d.me[c].atk * (CARD.counter.counter :: number), "counter")
	end
	return ev
end

-- The end of the Legion's turn: shields, Taunt, Counter, Exposed, Hex and stuns last no longer.
function WheelDuelRules.endRound(d: Duel)
	d.taunt, d.counter, d.shield = nil, nil, 0
	for _, u in d.me do
		u.exposed = false
	end
	for _, f in d.foe do
		f.hex, f.stun = false, false
	end
end

-- Whether the duel is over (sets `won`). `turnEnd`: after the Legion's turn, when running out of rounds loses.
function WheelDuelRules.over(d: Duel, turnEnd: boolean?): boolean
	if #alive(d.foe) == 0 then
		d.won = true
	elseif #alive(d.me) == 0 or (turnEnd and d.round >= K.MAXR) then
		d.won = false
	end
	return d.won ~= nil
end

-- The worth of a card, for the bot and the nudge's hint: stars on top, `worth` below.
function WheelDuelRules.worth(c: Card): number
	return if c.slot == "top" then c.stars :: number else c.worth :: number
end

-- A bot's stop: aims at the reel's best card and misses by `sigma` cards (a normal spread).
function WheelDuelRules.botStop(d: Duel, u: number, slot: string, sigma: number): number
	local reel = (d.me[u] :: any)[slot] :: { string }
	local best = 1
	for k, id in reel do
		if WheelDuelRules.worth(CARD[id]) > WheelDuelRules.worth(CARD[reel[best]]) then
			best = k
		end
	end
	local a, b = math.max(roll(d), 1e-9), roll(d)
	local spread = math.sqrt(-2 * math.log(a)) * math.cos(2 * math.pi * b)
	return WheelDuelRules.stop(d, u, slot, best - 0.5 + spread * sigma)
end

-- A bot's nudges: off a Fumble to the better neighbour, while it has some.
function WheelDuelRules.botNudge(d: Duel)
	for _, u in alive(d.me) do
		local c = WheelDuelRules.card(d, u, "bot")
		if d.nudges > 0 and c and c.id == "fumble" then
			local k = d.land[u].bot :: number
			local reel = d.me[u].bot
			local up, down = CARD[reel[wrap(k + 1)]], CARD[reel[wrap(k - 1)]]
			WheelDuelRules.nudge(d, u, "bot", if (up.worth :: number) >= (down.worth :: number) then 1 else -1)
		end
	end
end

-- The press grade's letter for the whole duel (RumbleRules.letter).
function WheelDuelRules.letter(d: Duel): string
	return RumbleRules.letter(d.pays)
end

return WheelDuelRules
