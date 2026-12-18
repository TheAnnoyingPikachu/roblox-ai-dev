--!strict
-- Wheel Duel v3 (decision 0198), the base of the combat SHANNON picked on 16 December 2026, as the browser sample
-- "Jungle Rumble - Wheel Duel (playable)" had it on 18 December: a run of three fights against the Legion. Each
-- animal acts in turn: it stops its MOVE reel (what it does) and its EFFECT reel (a card that amplifies, eases or
-- spoils it), may redraw one of the two (one redraw a round for the team), picks a target and plays the move's
-- presses. Hitting every press is a Perfect; fewer hits grade lower and pay less. A 3x or 2x card turns the move into
-- its amplified form, which hits more targets (`spread`) or harder (`scale`) with more presses. Then each foe spins
-- its own reels and the player parries. After a won fight the team heals and the player picks one of three reel
-- upgrades. Every number is the sample's draft.
-- Pure: no Roblox APIs. The screen (HudWheel) judges each press and passes the hits here. Mutates the run it is given.

local RumbleRules = require("./RumbleRules")
local StationConfig = require("./StationConfig")
local Rng = require("./Rng")

local WheelDuelRules = {}

WheelDuelRules.K = {
	BASE_DMG = 34, -- the sample's animal hit; a fighter here hits with its own damage, the Legion is scaled to match
	BASE_EDMG = 28, -- the Legion's hit against an average health of BASE_HP: twice the sample's, which the bots found
	-- far too soft against the game's animals (a sweep on 18 Dec)
	FOE_HP = 2.4, -- the Legion's health over the sample's: the same sweep, redone once the reels' stops became aimed
	BASE_HP = 107.5,
	CAP_P = 5, -- a move's multiplier at most
	CAP_E = 3.5, -- a foe's at most
	CHAIN = 0.1, -- every press graded above a Miss adds this for the fighters after it this round
	BONUS_CAP = 1,
	FIGHT_UP = 0.25, -- the Legion hits this much harder in each later fight
	REDRAWS = 1,
	HEAL = 0.4, -- after a won fight
	RISE = 0.3, -- a fallen animal comes back at this share
	TOP_MAX = 10,
	-- stopping a reel is a timing skill (the first Wheel Duel prototype): a stop this close to a card's middle (in
	-- cards) is Perfect or Great, any further is Loose. A Perfect adds a Focus star, a Loose one clears them.
	STOP_PERFECT = 0.12,
	STOP_GREAT = 0.28,
	FOCUS_MAX = 5,
	FOCUS = 0.05, -- the move pays this much more for each Focus star
	PERFECT_ONE = 0.08, -- and this for one Perfect stop on its two reels
	PERFECT_TWO = 0.2, -- or this for two
	BOT_MAX = 11,
}
local K = WheelDuelRules.K
WheelDuelRules.PAY = { perfect = 1.15, great = 0.95, good = 0.8, miss = 0.25 } :: { [string]: number }
WheelDuelRules.PARRY = { perfect = 0.85, great = 0.55, good = 0.3, miss = 0 } :: { [string]: number }
-- a press's window, either side of the mark, as a share of its run (ring, hold) or of the needle's sweep
WheelDuelRules.HW = {
	ring = { wide = 0.16, norm = 0.10, narrow = 0.06 },
	needle = { wide = 0.30, norm = 0.20, narrow = 0.12 },
	hold = { wide = 0.14, norm = 0.09, narrow = 0.055 },
} :: { [string]: { [string]: number } }
WheelDuelRules.PRESS_NAME = { ring = "RING", needle = "NEEDLE", hold = "HOLD", arrows = "ARROWS" }
WheelDuelRules.CLASS = { attack = "ATTACK", titan = "ATTACK", defense = "DEFENCE", utility = "UTILITY" }

export type Move = {
	id: string,
	name: string,
	cls: string, -- "ATTACK" | "UTILITY" | "DEFENCE" | "SKULL" | "ENEMY"
	icon: string,
	press: string, -- "ring" | "needle" | "hold" | "arrows" | "none"
	width: string, -- "wide" | "norm" | "narrow"
	tgt: string, -- "foe" | "ally" | "self" | "none"
	about: string,
	pow: number,
	amp: string?, -- the amplified form's name
	ampType: string?, -- "spread" | "scale"
}
export type Card = {
	id: string,
	name: string,
	cat: string, -- AMPLIFY QTE BONUS TEAM DUD
	icon: string,
	about: string,
	amp: number?, -- 3 or 2: amplifies the move
	nSpread: number?,
	nScale: number?,
	clutch: boolean?,
	mult: number?,
	wide: number?,
	slow: number?,
	net: boolean?,
	under: boolean?,
	opener: boolean?,
	hunter: boolean?,
	vulture: boolean?,
	ppay: boolean?,
	cheer: boolean?,
	pass: boolean?,
	dud: boolean?,
}
export type Event = {
	t: string, -- "dmg" | "heal" | "text"
	side: string?, -- "me" | "foe"
	unit: number?,
	amount: number?,
	blocked: number?,
	big: boolean?,
	ko: boolean?,
	text: string?,
	tone: string?, -- "good" | "bad" | "gold" | "blue"
}
export type Spec = {
	type: string, -- "ring" | "needle" | "hold" | "arrow"
	mark: number, -- seconds from its start to the middle of its window
	window: number, -- seconds either side of the mark
	limit: number, -- seconds before it counts as a Miss
	dir: string?, -- an arrow's: "up" | "down" | "left" | "right"
}

local MOVES: { [string]: Move } = {}
local function move(
	id: string,
	name: string,
	cls: string,
	icon: string,
	press: string,
	width: string,
	tgt: string,
	about: string,
	pow: number,
	amp: string?,
	ampType: string?
)
	MOVES[id] = {
		id = id,
		name = name,
		cls = cls,
		icon = icon,
		press = press,
		width = width,
		tgt = tgt,
		about = about,
		pow = pow,
		amp = amp,
		ampType = ampType,
	}
end
move("swipe", "SWIPE", "ATTACK", "💨", "ring", "wide", "foe", "Plain hit. The free fallback.", 0.8, "SWEEP", "spread")
move(
	"open",
	"OPENING SLASH",
	"ATTACK",
	"⚔️",
	"needle",
	"norm",
	"foe",
	"+50% against a full-health target.",
	1,
	"AMBUSH",
	"scale"
)
move(
	"claw",
	"CLAW STRIKE",
	"ATTACK",
	"🐾",
	"ring",
	"norm",
	"foe",
	"Hits and applies Bleed for 2 turns.",
	0.7,
	"REND",
	"spread"
)
move(
	"close",
	"CLOSING SLASH",
	"ATTACK",
	"🗡️",
	"needle",
	"norm",
	"foe",
	"+50% against a target under 40% health.",
	1,
	"EXECUTE",
	"scale"
)
move(
	"bite",
	"BRUTAL BITE",
	"ATTACK",
	"🦷",
	"hold",
	"narrow",
	"foe",
	"The biggest single-target hit.",
	2.5,
	"MAUL",
	"scale"
)
move("peck", "PECK", "UTILITY", "🐦", "ring", "wide", "foe", "Weak hit. The free fallback.", 0.5, "FLURRY", "scale")
move(
	"mend",
	"MEND",
	"UTILITY",
	"❤️",
	"ring",
	"norm",
	"ally",
	"Heals one ally for 20% of their health.",
	0,
	"MEND ALL",
	"spread"
)
move(
	"mark",
	"MARK",
	"UTILITY",
	"🎯",
	"needle",
	"norm",
	"foe",
	"One enemy takes +25% damage for 2 rounds.",
	0,
	"DEEP MARK",
	"scale"
)
move(
	"sap",
	"SAP",
	"UTILITY",
	"☁️",
	"ring",
	"norm",
	"foe",
	"One enemy deals 25% less damage for 2 rounds.",
	0,
	"SAP ALL",
	"spread"
)
move(
	"revive",
	"REVIVE",
	"UTILITY",
	"✨",
	"arrows",
	"norm",
	"ally",
	"Revives a fallen ally at 20% health.",
	0,
	"RESURGE",
	"scale"
)
move(
	"shove",
	"SHOVE",
	"DEFENCE",
	"⏩",
	"ring",
	"wide",
	"foe",
	"Basic hit. The free fallback.",
	0.8,
	"BULLDOZE",
	"scale"
)
move(
	"brace",
	"BRACE",
	"DEFENCE",
	"🛡️",
	"needle",
	"norm",
	"self",
	"The defender takes 30% less damage this round.",
	0,
	"SHIELD WALL",
	"spread"
)
move(
	"taunt",
	"TAUNT",
	"DEFENCE",
	"💢",
	"hold",
	"norm",
	"self",
	"Single-target enemy attacks hit the defender.",
	0,
	"CHALLENGE",
	"scale"
)
move(
	"cover",
	"COVER",
	"DEFENCE",
	"🔰",
	"arrows",
	"norm",
	"ally",
	"Shields one ally for 20% of the defender's health.",
	0,
	"BASTION",
	"scale"
)
move(
	"ram",
	"RAM",
	"DEFENCE",
	"↔️",
	"needle",
	"norm",
	"self",
	"The defender's parry window is 40% wider.",
	0,
	"BATTERING LINE",
	"spread"
)
move("skull", "SKULL", "SKULL", "💀", "none", "", "none", "A whiff. Nothing happens this turn.", 0)
-- the Legion's
move(
	"eclaw",
	"CLAW",
	"ENEMY",
	"🐾",
	"ring",
	"norm",
	"foe",
	"A plain slash at one animal.",
	1,
	"RAKING SWEEP",
	"spread"
)
move("egore", "GORE", "ENEMY", "🩸", "ring", "norm", "foe", "Hits and leaves a Bleed.", 0.7, "RENDING HOWL", "spread")
move("ebite", "BITE", "ENEMY", "🦷", "ring", "norm", "foe", "A heavy single hit.", 1.6, "MAUL", "scale")
WheelDuelRules.MOVES = MOVES

local CARDS: { [string]: Card } = {}
local function card(id: string, name: string, cat: string, icon: string, about: string, o: { [string]: any })
	local c: any = { id = id, name = name, cat = cat, icon = icon, about = about }
	for k, v in o do
		c[k] = v
	end
	CARDS[id] = c :: Card
end
card("amp3", "3x", "AMPLIFY", "3x", "The move becomes its amplified form", { amp = 3, nSpread = 3, nScale = 3 })
card("dbl", "2x", "AMPLIFY", "2x", "Damage, healing and shields x2", { mult = 2 })
card("half", "HALF AMP", "AMPLIFY", "2x", "Amplified form at 2x, or +1 target", { amp = 2, nSpread = 1, nScale = 2 })
card("clutch", "CLUTCH AMP", "AMPLIFY", "3x!", "Amplified, one press: below Perfect it fizzles", {
	amp = 3,
	nSpread = 1,
	nScale = 1,
	clutch = true,
})
card("steady", "STEADY HAND", "QTE", "↔️", "Every press window is 50% wider", { wide = 1.5 })
card("slow", "SLOW MO", "QTE", "⏳", "The presses run 30% slower", { slow = 1.3 })
card("net", "SAFETY NET", "QTE", "🥅", "A total Miss counts as a Good", { net = true })
card("under", "UNDERDOG", "BONUS", "⬆️", "+60% if the user is under 40% health", { under = true })
card("opener", "OPENER", "BONUS", "1st", "+50% if this animal acts first this round", { opener = true })
card("hunter", "HUNTER", "BONUS", "🎯", "+40% against a Marked target", { hunter = true })
card("vulture", "VULTURE", "BONUS", "🩸", "+40% against a Bleeding target", { vulture = true })
card("ppay", "PERFECT PAY", "BONUS", "⭐", "+50% if you land a Perfect", { ppay = true })
card("cheer", "CHEER", "TEAM", "🎉", "The next ally's move gets +25%", { cheer = true })
card("pass", "STEADY PASS", "TEAM", "➡️", "The next ally's press window is 25% wider", { pass = true })
card("fizzle", "FIZZLE", "DUD", "☁️", "The move pays only half its number", { mult = 0.5 })
card("skull", "SKULL", "DUD", "💀", "Does nothing. A wasted slot.", { dud = true })
WheelDuelRules.CARDS = CARDS
WheelDuelRules.CARD_POOL = {
	"amp3",
	"dbl",
	"half",
	"clutch",
	"steady",
	"slow",
	"net",
	"under",
	"opener",
	"hunter",
	"vulture",
	"ppay",
	"cheer",
	"pass",
}

-- How fast the reels run in each fight, in cards a second, and how much later fights make them surge and slow (the
-- first prototype's). The effect reel runs the other way, `BOT_SPIN` times faster.
WheelDuelRules.SPIN = { 3.5, 4.3, 5.2 }
WheelDuelRules.WOBBLE = { 0, 0.25, 0.42 }
WheelDuelRules.BOT_SPIN = 1.17

-- Starting reels by role (the sample's Tiger for attackers, Wolf for the Titan, Owl for support, Rhino for defence).
WheelDuelRules.REELS = {
	attack = {
		top = { "swipe", "swipe", "open", "claw", "close", "bite", "skull" },
		bot = { "amp3", "amp3", "dbl", "opener", "vulture", "steady", "ppay", "fizzle", "skull" },
	},
	titan = {
		top = { "swipe", "swipe", "open", "claw", "close", "bite", "skull" },
		bot = { "amp3", "amp3", "dbl", "under", "hunter", "net", "clutch", "fizzle", "skull" },
	},
	utility = {
		top = { "peck", "mend", "mend", "mark", "sap", "revive", "skull" },
		bot = { "amp3", "amp3", "half", "cheer", "pass", "slow", "dbl", "fizzle", "skull" },
	},
	defense = {
		top = { "shove", "brace", "taunt", "cover", "ram", "shove", "skull" },
		bot = { "amp3", "amp3", "half", "pass", "net", "under", "dbl", "fizzle", "skull" },
	},
} :: { [string]: { top: { string }, bot: { string } } }

-- The run's fights. A foe's health is the sample's, times the team's average damage over BASE_DMG.
WheelDuelRules.FIGHTS = {
	{
		name = "THE OUTER RING",
		foes = { { "shadow_knight", 60 }, { "shadow_knight", 60 }, { "shadow_knight", 60 } },
		top = { "eclaw", "eclaw", "egore", "ebite", "skull" },
		bot = { "skull", "fizzle", "dbl", "amp3", "fizzle", "skull", "half", "fizzle" },
	},
	{
		name = "THE BARRICADE",
		foes = { { "shadow_knight", 60 }, { "heavy_knight", 110 }, { "shadow_knight", 60 } },
		top = { "eclaw", "egore", "ebite", "ebite", "skull" },
		bot = { "skull", "fizzle", "dbl", "amp3", "amp3", "half", "fizzle", "skull" },
	},
	{
		name = "THE CAPTAIN",
		foes = { { "shieldbearer", 90 }, { "ogre_enforcer", 260, true }, { "shieldbearer", 90 } },
		top = { "eclaw", "egore", "ebite", "ebite", "eclaw", "skull" },
		bot = { "fizzle", "dbl", "amp3", "amp3", "half", "amp3", "skull", "dbl" },
	},
} :: { { name: string, foes: { any }, top: { string }, bot: { string } } }

local function roll(run: any): number
	local x, s = Rng.next(run.rng)
	run.rng = s
	return x
end
local function pick<T>(run: any, list: { T }): T
	return list[math.floor(roll(run) * #list) + 1]
end
local function alive(list: { any }): { number }
	local out = {}
	for i, u in list do
		if not u.down then
			table.insert(out, i)
		end
	end
	return out
end
WheelDuelRules.alive = alive
local function ratio(u: any): number
	return u.hp / u.maxHp
end

-- A run for `team` (owned animals, in order) and the Titan. Nil if there is no one to fight.
function WheelDuelRules.new(team: { any }, titan: any?, seed: number): any?
	local me = {}
	local function add(a: any, isTitan: boolean)
		local u = RumbleRules.unit(a, isTitan)
		local reels = WheelDuelRules.REELS[u.role]
		table.insert(me, {
			name = u.name,
			s = u.s,
			v = u.v,
			role = u.role,
			cls = WheelDuelRules.CLASS[u.role],
			hp = u.hp,
			maxHp = u.maxHp,
			atk = u.dmg,
			top = table.clone(reels.top),
			bot = table.clone(reels.bot),
			st = {},
			down = false,
		})
	end
	for _, a in team do
		add(a, false)
	end
	if titan then
		add(titan, true)
	end
	if #me == 0 then
		return nil
	end
	local dmg, hp = 0, 0
	for _, u in me do
		dmg += u.atk
		hp += u.maxHp
	end
	return {
		rng = Rng.seed(seed, #me),
		me = me,
		foe = {},
		fight = 0,
		round = 0,
		chain = 0,
		acted = 0,
		redraws = K.REDRAWS,
		cheerNext = false,
		passNext = false,
		beat = nil,
		eb = nil,
		-- the sample's fights are for four animals: a smaller team meets a Legion as much smaller, foe for foe
		hpScale = dmg / #me / K.BASE_DMG * math.min(1, #me / 4),
		edmg = K.BASE_EDMG * hp / #me / K.BASE_HP * math.min(1, #me / 4),
		focus = 0,
		stats = { perfects = 0, amps = 0, stops = 0 },
	}
end

function WheelDuelRules.startFight(run: any, n: number)
	local f = WheelDuelRules.FIGHTS[n]
	run.fight, run.round, run.foe = n, 0, {}
	for _, d in f.foes do
		local spec = StationConfig.foe(d[1]) :: any
		local hp = math.max(1, math.floor(d[2] * run.hpScale * K.FOE_HP + 0.5))
		table.insert(run.foe, {
			id = d[1],
			name = spec.name,
			model = spec.model,
			boss = d[3] == true,
			hp = hp,
			maxHp = hp,
			top = f.top,
			bot = f.bot,
			st = {},
			down = false,
		})
	end
	for _, u in run.me do
		u.st = {}
	end
end

local function hurt(run: any, ev: { Event }, side: string, i: number, amt: number, big: boolean?)
	local t = (if side == "me" then run.me else run.foe)[i]
	if t.down then
		return
	end
	amt = math.max(0, math.floor(amt + 0.5))
	local blocked = 0
	if side == "me" and (t.st.shield or 0) > 0 then
		blocked = math.min(t.st.shield, amt)
		t.st.shield -= blocked
		amt -= blocked
	end
	t.hp = math.max(0, t.hp - amt)
	local ko = t.hp <= 0
	if ko then
		t.down, t.st = true, {}
	end
	table.insert(ev, { t = "dmg", side = side, unit = i, amount = amt, blocked = blocked, big = big, ko = ko })
end
local function heal(ev: { Event }, side: string, i: number, t: any, amt: number)
	amt = math.max(1, math.floor(amt + 0.5))
	local was = t.hp
	t.hp = math.min(t.maxHp, t.hp + amt)
	table.insert(ev, { t = "heal", side = side, unit = i, amount = t.hp - was })
end
local function say(ev: { Event }, side: string, i: number, text: string, tone: string?)
	table.insert(ev, { t = "text", side = side, unit = i, text = text, tone = tone })
end
local function bleedTick(run: any, ev: { Event }, side: string)
	for i, u in (if side == "me" then run.me else run.foe) do
		if not u.down and u.st.bleed then
			local b = u.st.bleed
			hurt(run, ev, side, i, b.tick)
			b.turns -= 1
			if b.turns <= 0 and u.st.bleed == b then
				u.st.bleed = nil
			end
		end
	end
end

-- Whether the fight is over: "won", "lost" or nil.
function WheelDuelRules.over(run: any): string?
	if #alive(run.foe) == 0 then
		return "won"
	elseif #alive(run.me) == 0 then
		return "lost"
	end
	return nil
end

-- A new round: the chain, the redraw and the team's turn order start again, and the team's Bleeds tick.
function WheelDuelRules.startRound(run: any): { Event }
	run.round += 1
	run.chain, run.acted, run.redraws, run.cheerNext, run.passNext = 0, 0, K.REDRAWS, false, false
	local ev = {}
	bleedTick(run, ev, "me")
	return ev
end

-- The amplified form card `c` makes of move `m`, or nil.
function WheelDuelRules.ampOf(m: Move?, c: Card?): any?
	if c == nil or c.amp == nil or m == nil or m.amp == nil then
		return nil
	end
	return {
		K = c.amp,
		type = m.ampType,
		name = m.amp,
		nSpread = c.nSpread,
		nScale = c.nScale,
		clutch = c.clutch == true,
	}
end

-- Fighter `i`'s turn begins: its reels are `run.me[i].top` and `.bot`.
function WheelDuelRules.beginBeat(run: any, i: number)
	run.beat = { a = i, cheer = run.cheerNext, pass = run.passNext, first = run.acted == 0, stops = {} }
	run.cheerNext, run.passNext = false, false
end

-- The reels landed on card `top` of the move reel and `bot` of the effect reel (indices). Returns the amplified
-- form, if any.
function WheelDuelRules.land(run: any, top: number, bot: number): any?
	local b = run.beat
	local u = run.me[b.a]
	b.top, b.bot = top, bot
	b.move, b.card = MOVES[u.top[top]], CARDS[u.bot[bot]]
	return WheelDuelRules.ampOf(b.move, b.card)
end

-- How well a reel was stopped, from how far it was from a card's middle (in cards).
function WheelDuelRules.stopGrade(off: number): string
	return if off <= K.STOP_PERFECT then "perfect" elseif off <= K.STOP_GREAT then "great" else "loose"
end

-- The beat's reel `slot` ("top" or "bot") was stopped with `grade` (a redraw's stop replaces the first): a Perfect
-- adds a Focus star, a Loose stop clears them.
function WheelDuelRules.stopped(run: any, slot: string, grade: string)
	run.beat.stops[slot] = grade
	if grade == "perfect" then
		run.focus = math.min(K.FOCUS_MAX, run.focus + 1)
		run.stats.stops += 1
	elseif grade == "loose" then
		run.focus = 0
	end
end

-- What the beat's stops add to its move: each Focus star, and one or two Perfect stops.
function WheelDuelRules.stopPay(run: any): number
	local n = 0
	for _, g in run.beat.stops do
		n += if g == "perfect" then 1 else 0
	end
	return 1 + K.FOCUS * run.focus + (if n >= 2 then K.PERFECT_TWO elseif n == 1 then K.PERFECT_ONE else 0)
end

-- Spends the round's redraw (on either reel). False if it is spent.
function WheelDuelRules.redraw(run: any): boolean
	if run.redraws <= 0 then
		return false
	end
	run.redraws -= 1
	return true
end

-- Who the beat's move may target: "foe" (indices into `run.foe`), "ally" (into `run.me`) or "none" (self moves).
function WheelDuelRules.targets(run: any): (string, { number })
	local m = run.beat.move
	if m.tgt == "foe" then
		return "foe", alive(run.foe)
	elseif m.id == "revive" then
		local down = {}
		for i, u in run.me do
			if u.down then
				table.insert(down, i)
			end
		end
		return "ally", if #down > 0 then down else alive(run.me)
	elseif m.tgt == "ally" then
		return "ally", alive(run.me)
	end
	return "none", {}
end

local DIRS = { "up", "down", "left", "right" }
-- The presses of the beat's move: one, or more for an amplified form.
function WheelDuelRules.specs(run: any): { Spec }
	local b = run.beat
	local m, c = b.move, b.card
	local amp = WheelDuelRules.ampOf(m, c)
	local sl = c.slow or 1
	local wm = (c.wide or 1) * (if b.pass then 1.25 else 1)
	if amp and not amp.clutch and amp.type == "scale" then
		wm *= 0.65
	end
	local out: { Spec } = {}
	if m.press == "arrows" then
		local n = if amp and not amp.clutch then 3 * amp.K else 3
		for _ = 1, n do
			table.insert(out, { type = "arrow", mark = 0, window = 0, limit = 0.95 * sl, dir = pick(run, DIRS) })
		end
		return out
	end
	local n = 1
	if amp and not amp.clutch then
		n = if amp.type == "spread" then amp.nSpread else amp.nScale
	end
	local half = WheelDuelRules.HW[m.press][m.width] * wm
	for _ = 1, n do
		if m.press == "ring" then
			local dur = 1.25 * sl
			table.insert(out, { type = "ring", mark = 0.6 * dur, window = half * dur, limit = dur })
		elseif m.press == "needle" then
			-- the sample's needle sweeps 2 units in 1.5 s: `half` units either side is 0.75 * half seconds
			table.insert(out, { type = "needle", mark = 0.8, window = 0.75 * half, limit = 0.8 + 0.75 * half + 0.25 })
		else
			local dur = 1.25 * sl
			local zone = 0.52 + roll(run) * 0.26
			table.insert(out, { type = "hold", mark = zone * dur, window = half * dur, limit = dur })
		end
	end
	return out
end

local function gradeOf(hits: number, n: number): string
	local r = if n > 0 then hits / n else 0
	return if r >= 0.999 then "perfect" elseif r >= 0.66 then "great" elseif r >= 0.33 then "good" else "miss"
end
WheelDuelRules.gradeOf = gradeOf

local function bonusFor(run: any, R: any, t: any?): number
	local c, b = R.c, R.chain
	local a = run.me[R.a]
	if c.under and a.hp < a.maxHp * 0.4 then
		b += 0.6
	end
	if c.opener and R.first then
		b += 0.5
	end
	if c.hunter and t and t.st.mark then
		b += 0.4
	end
	if c.vulture and t and t.st.bleed then
		b += 0.4
	end
	if c.ppay and R.grade == "perfect" then
		b += 0.5
	end
	if R.cheer then
		b += 0.25
	end
	if t and t.st.mark then
		b += t.st.mark.bonus
	end
	return math.min(K.BONUS_CAP, b)
end
-- the extra targets of a spread form: the weakest others standing
local function extras(list: { any }, primary: number, count: number, byRatio: boolean): { number }
	local r = {}
	for i, u in list do
		if i ~= primary and not u.down then
			table.insert(r, i)
		end
	end
	table.sort(r, function(x, y)
		local a, b = list[x], list[y]
		if byRatio then
			return ratio(a) < ratio(b)
		end
		return a.hp < b.hp
	end)
	local out = {}
	for k = 1, math.min(count, #r) do
		out[k] = r[k]
	end
	return out
end

-- A whiff (a Skull on the move reel): the chain breaks.
function WheelDuelRules.whiff(run: any)
	run.chain = 0
	run.acted += 1
end

-- Resolves the beat's move after its presses (`hits` of `n` landed) on `target` (nil for self moves). Returns the
-- grade, what the move did, and `{ net, fizzled, amp }`.
function WheelDuelRules.resolve(run: any, hits: number, n: number, target: number?): (string, { Event }, any)
	local b = run.beat
	local m, c = b.move, b.card
	local a = run.me[b.a]
	local amp = WheelDuelRules.ampOf(m, c)
	local grade, net = gradeOf(hits, n), false
	if c.net and grade == "miss" then
		grade, net = "good", true
	end
	local R = {
		a = b.a,
		c = c,
		grade = grade,
		first = b.first,
		cheer = b.cheer,
		chain = run.chain,
		pay = WheelDuelRules.PAY[grade],
		cm = (c.mult or 1) * WheelDuelRules.stopPay(run),
		ok = true,
		str = 1,
		spreadN = 0,
	}
	if amp then
		if amp.clutch then
			R.ok = grade == "perfect"
			R.str = if R.ok then amp.K else 1
			if not R.ok then
				R.pay = 0
			end
		elseif amp.type == "scale" then
			R.str = 1 + (amp.K - 1) * hits / n
		end
		if amp.type == "spread" then
			R.spreadN = if amp.clutch
				then (if R.ok then 3 else 0)
				else math.min(hits, if amp.nSpread == 1 then 1 else 3)
		end
	end
	if grade == "perfect" then
		run.stats.perfects += 1
	end
	if amp then
		run.stats.amps += 1
	end
	run.chain = if grade == "miss" then 0 else run.chain + K.CHAIN
	run.acted += 1
	if c.cheer then
		run.cheerNext = true
	end
	if c.pass then
		run.passNext = true
	end
	local ev: { Event } = {}
	local big = amp ~= nil and R.ok
	local list = {}
	if m.tgt == "foe" then
		list = { target :: number }
		if amp and amp.type == "spread" then
			for _, j in extras(run.foe, target :: number, R.spreadN, false) do
				table.insert(list, j)
			end
		end
	else
		local first = if m.tgt == "self" then b.a else target :: number
		list = { first }
		if amp and amp.type == "spread" then
			for _, j in extras(run.me, first, R.spreadN, true) do
				table.insert(list, j)
			end
		end
	end
	local function dmg(t: any, pow: number, useStr: boolean, extraB: number?): number
		local bonus = math.min(1, bonusFor(run, R, t) + (extraB or 0))
		local mult = pow * (1 + bonus) * R.pay * R.cm * (if useStr then R.str else 1)
		local d = a.atk * math.min(K.CAP_P, mult)
		return if amp and not R.ok then 0 else d
	end
	local failed = grade == "miss"
	local id = m.id
	if id == "swipe" or id == "shove" or id == "peck" or id == "bite" then
		for _, j in list do
			local d = dmg(run.foe[j], m.pow, m.ampType == "scale")
			hurt(run, ev, "foe", j, d, big or d >= a.atk * 1.3)
		end
	elseif id == "claw" then
		for _, j in list do
			local t = run.foe[j]
			local d = dmg(t, m.pow, false)
			hurt(run, ev, "foe", j, d, big)
			if not failed and not t.down then
				t.st.bleed = { tick = math.max(2, math.floor(d * 0.3 + 0.5)), turns = 2 }
				say(ev, "foe", j, "BLEEDING", "bad")
			end
		end
	elseif id == "open" then
		for _, j in list do
			local t = run.foe[j]
			local extraB = if t.hp >= t.maxHp then 0.5 * R.str else 0
			hurt(run, ev, "foe", j, dmg(t, m.pow, false, extraB), big or extraB > 0.5)
			if extraB > 0 then
				say(ev, "foe", j, `AMBUSH +{math.floor(extraB * 100 + 0.5)}%`, "gold")
			end
		end
	elseif id == "close" then
		local j = list[1]
		local t = run.foe[j]
		local low = t.hp < t.maxHp * 0.4
		if amp and R.ok and low and not t.boss and (grade == "perfect" or grade == "great") then
			say(ev, "foe", j, "EXECUTED", "gold")
			hurt(run, ev, "foe", j, t.hp, true)
		else
			if amp and low and t.boss then
				say(ev, "foe", j, "BOSS RESISTS")
			end
			hurt(run, ev, "foe", j, dmg(t, m.pow, false, if low then 0.5 else 0), big or low)
		end
	elseif id == "mend" then
		for _, j in list do
			local t = run.me[j]
			heal(ev, "me", j, t, t.maxHp * 0.2 * R.pay * R.cm * (1 + math.min(1, bonusFor(run, R, nil))))
		end
	elseif id == "mark" then
		local j = list[1]
		if failed then
			say(ev, "foe", j, "FAILED", "bad")
		else
			local bonus = 0.25 * R.str * R.cm
			run.foe[j].st.mark = { turns = 2, bonus = bonus }
			say(ev, "foe", j, `MARKED +{math.floor(bonus * 100 + 0.5)}%`, "gold")
		end
	elseif id == "sap" then
		for _, j in list do
			if failed then
				say(ev, "foe", j, "FAILED", "bad")
			else
				local pct = math.min(0.6, 0.25 * R.cm)
				run.foe[j].st.sap = { turns = 2, pct = pct }
				say(ev, "foe", j, `SAPPED -{math.floor(pct * 100 + 0.5)}%`, "blue")
			end
		end
	elseif id == "revive" then
		local j = list[1]
		local t = run.me[j]
		if t.down then
			t.down, t.st = false, {}
			t.hp = math.max(1, math.floor(t.maxHp * 0.2 * R.pay * R.str * R.cm + 0.5))
			say(ev, "me", j, "REVIVED!", "good")
			table.insert(ev, { t = "heal", side = "me", unit = j, amount = t.hp })
		else
			heal(ev, "me", j, t, t.maxHp * 0.15 * R.pay * R.cm)
		end
	elseif id == "brace" then
		for _, j in list do
			if failed then
				say(ev, "me", j, "FAILED", "bad")
			else
				run.me[j].st.brace = math.min(0.6, 0.3 * R.cm)
				say(ev, "me", j, `BRACED -{math.floor(run.me[j].st.brace * 100 + 0.5)}%`, "blue")
			end
		end
	elseif id == "taunt" then
		if failed then
			say(ev, "me", b.a, "FAILED", "bad")
		else
			a.st.taunt = 1 + math.floor(2 * (if amp then hits / n else 0) + 0.5)
			if amp and amp.clutch and R.ok then
				a.st.taunt = 3
			end
			say(ev, "me", b.a, `TAUNT x{a.st.taunt}`, "gold")
		end
	elseif id == "cover" then
		local j = list[1]
		if failed and not amp then
			say(ev, "me", j, "FAILED", "bad")
		end
		local v = math.floor(a.maxHp * 0.2 * R.pay * R.str * R.cm * (1 + math.min(1, bonusFor(run, R, nil))) + 0.5)
		run.me[j].st.shield = (run.me[j].st.shield or 0) + v
		say(ev, "me", j, `+{v} SHIELD`, "blue")
	elseif id == "ram" then
		for _, j in list do
			if failed then
				say(ev, "me", j, "FAILED", "bad")
			else
				run.me[j].st.ram = 1.4
				say(ev, "me", j, "PARRY +40%", "gold")
			end
		end
	end
	if c.cheer then
		say(ev, "me", b.a, "CHEER! next ally +25%", "gold")
	end
	if c.pass then
		say(ev, "me", b.a, "PASS! next window +25%", "blue")
	end
	return grade, ev, { net = net, fizzled = amp ~= nil and not R.ok, amp = amp, stopPay = WheelDuelRules.stopPay(run) }
end

-- The Legion's turn begins: its Bleeds tick.
function WheelDuelRules.enemyPhase(run: any): { Event }
	local ev = {}
	bleedTick(run, ev, "foe")
	return ev
end

-- Foe `j` spins its reels (they land where the rng says) and picks who it hits. Returns its beat: `move`, `card`,
-- `amp`, `targets` (indices into `run.me`), `primary`, `top` and `bot` (the landed indices), and `skip` for a whiff.
function WheelDuelRules.enemyLand(run: any, j: number): any
	local e = run.foe[j]
	local top, bot = math.floor(roll(run) * #e.top) + 1, math.floor(roll(run) * #e.bot) + 1
	local m, c = MOVES[e.top[top]], CARDS[e.bot[bot]]
	local amp = if c.clutch then nil else WheelDuelRules.ampOf(m, c)
	local b: any = { j = j, move = m, card = c, amp = amp, top = top, bot = bot, targets = {} }
	run.eb = b
	if m.id == "skull" then
		b.skip = true
		return b
	end
	local al, taunter = alive(run.me), nil
	for _, i in al do
		if (run.me[i].st.taunt or 0) > 0 then
			taunter = i
		end
	end
	b.primary = taunter or pick(run, al)
	b.targets = if amp and amp.type == "spread" then al else { b.primary }
	return b
end

-- The parry's presses: rings, more of them against an amplified attack.
function WheelDuelRules.parrySpecs(run: any): { Spec }
	local b = run.eb
	local amp, n, wm = b.amp, 1, 1
	if amp then
		n = if amp.type == "spread" then amp.nSpread else amp.nScale
		if amp.type == "scale" then
			wm *= 0.7
		end
		if amp.type == "spread" and n < 3 and amp.K == 3 then
			n = 3
		end
	end
	for _, i in b.targets do
		if run.me[i].st.ram then
			wm *= run.me[i].st.ram
		end
	end
	if run.me[b.primary].cls == "DEFENCE" then
		wm *= 1.4
	end
	local out = {}
	for _ = 1, n do
		local dur = 1.2
		table.insert(
			out,
			{ type = "ring", mark = 0.6 * dur, window = WheelDuelRules.HW.ring.norm * wm * dur, limit = dur }
		)
	end
	return out
end

-- The foe's attack lands, cut by the parry (`hits` of `n`). Returns the parry's grade and what happened.
function WheelDuelRules.enemyResolve(run: any, hits: number, n: number): (string, { Event })
	local b = run.eb
	local e, m, c, amp = run.foe[b.j], b.move, b.card, b.amp
	local grade = gradeOf(hits, n)
	local red = WheelDuelRules.PARRY[grade]
	local str = if amp and amp.type == "scale" then amp.K else 1
	local ev: { Event } = {}
	for _, i in b.targets do
		local t = run.me[i]
		local pow = m.pow
		if amp and amp.type == "spread" and m.id == "eclaw" then
			pow *= 0.8
		end
		local d = run.edmg * math.min(K.CAP_E, pow * str * (c.mult or 1)) * (1 + K.FIGHT_UP * (run.fight - 1))
		if e.st.sap then
			d *= 1 - e.st.sap.pct
		end
		d *= 1 - red
		if t.st.brace then
			d *= 1 - t.st.brace
		end
		hurt(run, ev, "me", i, d, d >= run.edmg * 1.7 or amp ~= nil)
		if m.id == "egore" and not t.down then
			t.st.bleed = { tick = math.max(2, math.floor(run.edmg * m.pow * 0.3 + 0.5)), turns = 2 }
			say(ev, "me", i, "BLEEDING", "bad")
		end
	end
	return grade, ev
end

-- The round's end: braces, shields and rams go; taunts, marks and saps count down.
function WheelDuelRules.endRound(run: any)
	for _, u in run.me do
		u.st.brace, u.st.shield, u.st.ram = nil, nil, nil
		if (u.st.taunt or 0) > 0 then
			u.st.taunt -= 1
		end
	end
	for _, e in run.foe do
		for _, k in { "mark", "sap" } do
			if e.st[k] then
				e.st[k].turns -= 1
				if e.st[k].turns <= 0 then
					e.st[k] = nil
				end
			end
		end
	end
end

-- Three reel upgrades to choose from after a won fight: a second slice of a move, a new effect card, or a Skull
-- swapped for either.
function WheelDuelRules.picks(run: any): { any }
	local opts, used, tries = {}, {}, 0
	local types = { "widen", "add", "swap" }
	local function topPool(u: any): { string }
		local r = {}
		for _, id in u.top do
			if id ~= "skull" and not table.find(r, id) then
				table.insert(r, id)
			end
		end
		return r
	end
	local standing = alive(run.me)
	while #opts < 3 and tries < 60 and #standing > 0 do
		tries += 1
		local t = if tries > 12 then pick(run, types) else types[#opts % 3 + 1]
		local who = pick(run, standing)
		local u = run.me[who]
		local o = nil
		if t == "widen" and #u.top < K.TOP_MAX then
			local id = pick(run, topPool(u))
			o = { type = t, who = who, id = id, reel = "top", text = `{u.name} gets a second {MOVES[id].name} slice.` }
		elseif t == "add" and #u.bot < K.BOT_MAX then
			local id = pick(run, WheelDuelRules.CARD_POOL)
			o = {
				type = t,
				who = who,
				id = id,
				reel = "bot",
				text = `{u.name} adds {CARDS[id].name} to the effect reel.`,
			}
		elseif t == "swap" then
			local reel = if roll(run) < 0.5 then "top" else "bot"
			if table.find(u[reel], "skull") then
				local id = if reel == "top" then pick(run, topPool(u)) else pick(run, WheelDuelRules.CARD_POOL)
				local nm = if reel == "top" then MOVES[id].name else CARDS[id].name
				o = { type = t, who = who, id = id, reel = reel, text = `{u.name}: a Skull becomes {nm}.` }
			end
		end
		if o then
			local key = `{o.type}{o.who}{o.id}`
			if not used[key] then
				used[key] = true
				table.insert(opts, o)
			end
		end
	end
	return opts
end

-- Takes upgrade `o` (or none), then the team heals for the next fight and the fallen come back.
function WheelDuelRules.applyPick(run: any, o: any?)
	if o then
		local u = run.me[o.who]
		if o.type == "swap" then
			u[o.reel][table.find(u[o.reel], "skull") :: number] = o.id
		else
			table.insert(u[o.reel], o.id)
		end
	end
	for _, u in run.me do
		if u.down then
			u.down, u.hp = false, math.floor(u.maxHp * K.RISE + 0.5)
		else
			u.hp = math.min(u.maxHp, u.hp + math.floor(u.maxHp * K.HEAL + 0.5))
		end
		u.st = {}
	end
end

return WheelDuelRules
