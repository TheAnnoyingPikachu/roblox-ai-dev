--!strict
-- Wheel Duel v5 rules (decision 0199, STATION-354): the pure core of one run of the combat the owner picked, ported as
-- the browser prototype "Jungle Rumble - Wheel Duel v5" (artifact aa0cb1c2) plays ("L123" in a comment is a line of that
-- page as it was when this was ported, and drifts if the page is edited). A run is a team of up to four fighters against
-- fights of one to three foes. Each round every fighter stops a move reel and an effect reel (a plain aimed tap, no
-- timing grade), the player orders and aims the plays, every fighter does a QTE whose count the effect card sets, the
-- plays resolve, charge the power bar, then each foe spins its own reels and the player parries. After a won fight the
-- team heals and the player upgrades one reel.
--
-- Nothing here draws, times or talks to a server. Times are inputs (a tap `at` seconds after a reel was released), a
-- QTE comes in as (hits, n), and every random draw comes from the run's Rng in a fixed order, so a server can replay a
-- run from (team, seed, options, inputs): `replay`. A reel is a pure function of its start (drawn once, when it is
-- released) and a time: `reelAt`, `landAt`.
--
-- A run is one table that `apply` mutates. `run.phase` says which input is next:
--   choose  {t="special", level} or {t="spin"}     a fighter with a charged bar spends it, or spins
--   spin    {t="stop", at}                         the first tap stops the move reel, the next the effect reel
--   landed  {t="redraw", which} or {t="lock"}      only while the team's redraw is unspent (else it locks by itself)
--   order   {t="order", list}                      the fighters' indices in the order they aim, do QTEs and play
--   aim     {t="aim", target}                      a plan with two or more targets (`run.aim` says who and which)
--   qte     {t="qte", hits, n}                     `run.qte` is the spec the view runs and the judge scores
--   parry   {t="parry", hits, n}                   `run.qte` again, `run.eb` the foe's strike
--   pick    {t="pick", choice}                     one of `run.picks`
--   over    nothing; `run.result` is "won" or "lost"
-- `apply` returns (accepted, events); a refused input changes nothing.
-- Pure: no Roblox APIs. A comment "-- v5 quirk:" marks something v5 does that looks like a slip; it is ported as it is
-- until the owner decides. "-- owner:" marks a decision of the owner's that differs from v5.

local Rng = require("./Rng")

local WheelDuelRules = {}

export type Fighter = {
	id: string,
	class: string, -- "attack" | "defense" | "utility": decides its reels, its QTEs and when it rolls
	hp: number,
	have: number?, -- the health it starts the fight with, more than 0 and at most `hp` (default `hp`): the campaign's carry-over; `hp` stays its most
	power: number?, -- a multiplier on the damage it deals, moves and specials (default 1): the strength stat's hook
	charge: number?, -- the power bar it starts every fight with, 0 to 300 (default 0; v5's START CHARGED is 300): the War Drums' hook
	guard: number?, -- the share of a foe's hit it shrugs off, 0 to K.stat.GUARD_MAX (default 0), and its parry cuts that much more: the defence stat's hook
	wide: number?, -- a multiplier on the width of its QTE windows and its parry's, 1 to K.stat.WIDE_MAX (default 1): the speed stat's hook
	gain: number?, -- a multiplier on the power it gains, K.stat.GAIN_MIN to K.stat.GAIN_MAX (default 1): the mana stat's hook
	spare: boolean?, -- while it stands, the team has a second redraw each round (default false): the stamina stat's hook at high levels
	kit: string?, -- "tiger" | "wolf" | "owl" | "rhino": its starting reels and its three specials (default by class)
	bot: { string }?, -- its effect reel instead of its kit's (default the kit's): the permanent reel cards' hook (P11a); only the pool's cards and the two duds, at most K.reel.EFFECT_MAX
}
export type Event = { t: string, [string]: any }
export type Input = { t: string, [string]: any }
export type Foe = { id: string, name: string?, hp: number, boss: boolean? }
export type Fight = { name: string, foes: { Foe }, top: { string }, bot: { string }, index: number? }
-- `redraws`: the team's redraws at the start of each round, 0 to K.reel.REDRAWS (default K.reel.REDRAWS): the Drought twist's hook (P12).
-- `lesson`: nobody on the team can fall (a hit leaves it at 1 health at least), so the fight can only be won: the
-- intro's scripted lesson (P13).
-- `assist`: every QTE window of the person's (a play's, and the parry) is K.qte.ASSIST_WM times wider: the player's own
-- accessibility setting (decision 18, P14b), which the judge reads from the save, never from the client.
export type Options = {
	fights: { Fight }?,
	foeHp: number?,
	foeDmg: number?,
	redraws: number?,
	lesson: boolean?,
	assist: boolean?,
}

-- The QTEs' minimum counts (the nine first and the three later). Copied from WheelQte.BASE_N, which must keep equal to this table.
local BASE_N: { [string]: number } = {
	strike = 1,
	charge = 1,
	flurry = 3,
	block = 1,
	chain = 3,
	skill = 1,
	triple = 3,
	reverse = 2,
	echo = 1,
	combo = 3,
	breakfree = 3,
	simon = 3,
}
-- Each class draws its QTEs from a shuffled bag of these (v5's bags also hold combo, breakfree and simon: later).
local QTE_KINDS: { [string]: { string } } = {
	attack = { "strike", "charge", "flurry" },
	defense = { "block", "chain" },
	utility = { "skill", "triple", "reverse", "echo" },
}

---------------------------------------------------------------------------------------------------------------------
-- Data: moves, cards, specials
---------------------------------------------------------------------------------------------------------------------

local MOVES: { [string]: any } = {}
-- `qte` is v5's old label (it only sets `inputs`: arrows 3, none 0, else 1); the playable QTE is the class bag's.
local function move(
	id: string,
	name: string,
	cls: string,
	tgt: string,
	pow: number,
	qw: string,
	qte: string,
	amp: string,
	ampType: string
)
	MOVES[id] = {
		id = id,
		name = name,
		cls = cls, -- whose reel it belongs on ("enemy": the Legion's)
		tgt = tgt, -- "foe" | "ally" | "self" | "none"
		pow = pow, -- the damage multiplier
		qw = qw, -- window class: "wide" | "norm" | "narrow"
		qte = qte,
		inputs = if qte == "arrows" then 3 elseif qte == "none" then 0 else 1,
		amp = if amp == "" then nil else amp, -- the amplified form's name
		ampType = if ampType == "" then nil else ampType, -- "spread" (more targets) | "scale" (harder)
	}
end
move("swipe", "SWIPE", "attack", "foe", 0.8, "wide", "ring", "SWEEP", "spread") -- L267
move("open", "OPENING SLASH", "attack", "foe", 1.0, "norm", "needle", "AMBUSH", "scale")
move("claw", "CLAW STRIKE", "attack", "foe", 0.7, "norm", "ring", "REND", "spread")
move("close", "CLOSING SLASH", "attack", "foe", 1.0, "norm", "needle", "EXECUTE", "scale")
move("bite", "BRUTAL BITE", "attack", "foe", 2.5, "narrow", "hold", "MAUL", "scale")
move("peck", "PECK", "utility", "foe", 0.5, "wide", "ring", "FLURRY", "scale")
move("mend", "MEND", "utility", "ally", 0, "norm", "ring", "MEND ALL", "spread")
move("mark", "MARK", "utility", "foe", 0, "norm", "needle", "DEEP MARK", "scale")
move("sap", "SAP", "utility", "foe", 0, "norm", "ring", "SAP ALL", "spread")
move("revive", "REVIVE", "utility", "ally", 0, "norm", "arrows", "RESURGE", "scale")
move("shove", "SHOVE", "defense", "foe", 0.8, "wide", "ring", "BULLDOZE", "scale")
move("brace", "BRACE", "defense", "self", 0, "norm", "needle", "SHIELD WALL", "spread")
move("taunt", "TAUNT", "defense", "self", 0, "norm", "hold", "CHALLENGE", "scale")
move("cover", "COVER", "defense", "ally", 0, "norm", "arrows", "BASTION", "scale")
move("ram", "RAM", "defense", "self", 0, "norm", "needle", "BATTERING LINE", "spread")
move("skull", "SKULL", "skull", "none", 0, "", "none", "", "") -- L282
move("eclaw", "CLAW", "enemy", "foe", 1.0, "norm", "ring", "RAKING SWEEP", "spread") -- L284
move("egore", "GORE", "enemy", "foe", 0.7, "norm", "ring", "RENDING HOWL", "spread")
move("ebite", "BITE", "enemy", "foe", 1.6, "norm", "ring", "MAUL", "scale")

local CARDS: { [string]: any } = {}
-- `qadd` is the card's QTE value (L322): the extra QTEs its animal does. The other fields are the card's rule flags.
local function card(id: string, name: string, cat: string, qadd: number, flags: { [string]: any }?)
	local c: { [string]: any } = { id = id, name = name, cat = cat, qadd = qadd }
	if flags ~= nil then
		for k, v in flags do
			c[k] = v
		end
	end
	CARDS[id] = c
end
-- amp: the form's strength. v5 quirk: nScale is carried by every amp card and no rule reads it.
card("amp3", "3x", "AMPLIFY", 3, { amp = 3, nSpread = 3, nScale = 3 }) -- L296
card("dbl", "2x", "AMPLIFY", 2, { mult = 2 })
card("half", "HALF AMP", "AMPLIFY", 2, { amp = 2, nSpread = 1, nScale = 2 })
card("clutch", "CLUTCH AMP", "AMPLIFY", 2, { amp = 3, nSpread = 1, nScale = 1, clutch = true })
card("steady", "STEADY HAND", "QTE", 1, { wide = 1.5 })
card("slow", "SLOW MO", "QTE", 1, { slow = 1.3 })
card("net", "SAFETY NET", "QTE", 1, { net = true })
card("under", "UNDERDOG", "BONUS", 2, { under = true })
card("opener", "OPENER", "BONUS", 2, { opener = true })
card("hunter", "HUNTER", "BONUS", 1, { hunter = true })
card("vulture", "VULTURE", "BONUS", 1, { vulture = true })
card("ppay", "PERFECT PAY", "BONUS", 2, { ppay = true })
card("cheer", "CHEER", "TEAM", 1, { cheer = true })
card("pass", "STEADY PASS", "TEAM", 1, { pass = true })
card("fizzle", "FIZZLE", "DUD", 0, { mult = 0.5 })
-- v5 quirk: the Skull card's text says "does nothing" but it is a plain card: the move pays in full (also a foe's).
card("skull", "SKULL", "DUD", 0, { dud = true })
-- What a special shows on its effect reel: never on a reel itself.
card("pw1", "POWER LV1", "SPECIAL", 2, { power = 1 }) -- L313
card("pw2", "POWER LV2", "SPECIAL", 3, { power = 2 })
card("pw3", "POWER LV3", "SPECIAL", 4, { power = 3 })

-- The reel upgrade pool (L2080): no Fizzle, Skull or power card.
local CARD_POOL = {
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

local SPECIALS: { [string]: any } = {}
-- A fighter's three specials, by its kit and the power level spent. `o` holds: main (damage x on the aimed foe, or the
-- weakest when `aim` is false), all (damage x on the other foes), burn / stun ("main" or "all"), burnPct, mark / sap
-- ({ who, bonus | pct }), heal, revive, shield, selfShield, taunt, pack, cleanse. A special is also the move its plan plays.
local function special(kit: string, level: number, name: string, aim: boolean, o: { [string]: any })
	local id = kit .. level
	local s: { [string]: any } = {
		id = id,
		kit = kit,
		level = level,
		name = name,
		aim = aim,
		tgt = if aim then "foe" else "none",
		pow = 0,
		qw = "norm",
		inputs = 1,
		special = level,
	}
	for k, v in o do
		s[k] = v
	end
	SPECIALS[id] = s
end
special("tiger", 1, "FLAME POUNCE", true, { main = 2.2, burn = "main" }) -- L351
special("tiger", 2, "BLAZING FRENZY", false, { all = 1.7, burn = "all" })
special("tiger", 3, "APEX INFERNO", true, { main = 3.8, all = 2.1, burn = "all", burnPct = 0.4 })
special("wolf", 1, "MOONLIT SLASH", true, { main = 2.0, mark = { who = "main", bonus = 0.35 } })
special("wolf", 2, "PACK HOWL", false, { all = 1.1, pack = 0.4 })
special("wolf", 3, "ALPHA'S HUNT", false, { all = 2.0, mark = { who = "all", bonus = 0.4 }, pack = 0.6 })
special("owl", 1, "STARLIGHT", false, { main = 0.9, heal = 0.22, cleanse = true })
special("owl", 2, "MOONBEAM", false, {
	heal = 0.32,
	cleanse = true,
	mark = { who = "all", bonus = 0.3 },
	sap = { who = "all", pct = 0.25 },
})
special("owl", 3, "ECLIPSE", false, {
	all = 1.2,
	heal = 0.45,
	revive = 0.4,
	shield = 0.14,
	cleanse = true,
	mark = { who = "all", bonus = 0.4 },
	sap = { who = "all", pct = 0.35 },
})
special("rhino", 1, "HORN CHARGE", true, { main = 1.8, taunt = 1, selfShield = 0.18 })
special("rhino", 2, "TREMOR STOMP", true, { main = 1.9, all = 1.0, stun = "main", shield = 0.12 })
special("rhino", 3, "FORTRESS QUAKE", false, { all = 2.0, stun = "all", shield = 0.22, taunt = 2 })

-- What a person's effect reel may hold (`Fighter.bot`): the upgrade pool and the two duds. A power card is never on a reel.
local ON_REEL: { [string]: boolean } = { fizzle = true, skull = true }
for _, id in CARD_POOL do
	ON_REEL[id] = true
end

-- Starting reels by kit (L377-387). Duplicates are the only weighting: swipe, mend, shove and amp3 come up twice.
local REELS: { [string]: { top: { string }, bot: { string } } } = {
	tiger = {
		top = { "swipe", "swipe", "open", "claw", "close", "bite", "skull" },
		-- v5 quirk: L379 spells the seventh card 'perfect_' (a placeholder) and L387 overwrites it with ppay: ppay is ported.
		bot = { "amp3", "amp3", "dbl", "opener", "vulture", "steady", "ppay", "fizzle", "skull" },
	},
	wolf = {
		top = { "swipe", "swipe", "open", "claw", "close", "bite", "skull" },
		bot = { "amp3", "amp3", "dbl", "under", "hunter", "net", "clutch", "fizzle", "skull" },
	},
	owl = {
		top = { "peck", "mend", "mend", "mark", "sap", "revive", "skull" },
		bot = { "amp3", "amp3", "half", "cheer", "pass", "slow", "dbl", "fizzle", "skull" },
	},
	rhino = {
		top = { "shove", "brace", "taunt", "cover", "ram", "shove", "skull" },
		bot = { "amp3", "amp3", "half", "pass", "net", "under", "dbl", "fizzle", "skull" },
	},
}
local KIT_OF = { attack = "tiger", defense = "rhino", utility = "owl" } :: { [string]: string }
-- Who rolls first (L1336): utility, then defence, then attack, ties by place in the team.
local PRIORITY = { utility = 0, defense = 1, attack = 2 } :: { [string]: number }

-- v5's own team and its three fights, for tests and bots. A campaign passes its own.
local DEFAULT_TEAM: { Fighter } = {
	{ id = "tiger", class = "attack", hp = 100 },
	{ id = "wolf", class = "attack", hp = 100, kit = "wolf" },
	{ id = "owl", class = "utility", hp = 90 },
	{ id = "rhino", class = "defense", hp = 140 },
}
local DEFAULT_FIGHTS: { Fight } = {
	{
		name = "THE OUTER RING",
		foes = {
			{ id = "grunt", name = "GRUNT", hp = 60 },
			{ id = "grunt", name = "GRUNT", hp = 60 },
			{ id = "grunt", name = "GRUNT", hp = 60 },
		},
		top = { "eclaw", "eclaw", "egore", "ebite", "skull" },
		bot = { "skull", "fizzle", "dbl", "amp3", "fizzle", "skull", "half", "fizzle" },
	},
	{
		name = "THE BARRICADE",
		foes = {
			{ id = "grunt", name = "GRUNT", hp = 60 },
			{ id = "brute", name = "BRUTE", hp = 110 },
			{ id = "grunt", name = "GRUNT", hp = 60 },
		},
		top = { "eclaw", "egore", "ebite", "ebite", "skull" },
		bot = { "skull", "fizzle", "dbl", "amp3", "amp3", "half", "fizzle", "skull" },
	},
	{
		name = "THE CAPTAIN",
		foes = {
			{ id = "guard", name = "GUARD", hp = 90 },
			{ id = "captain", name = "CAPTAIN", hp = 260, boss = true },
			{ id = "guard", name = "GUARD", hp = 90 },
		},
		top = { "eclaw", "egore", "ebite", "ebite", "eclaw", "skull" },
		bot = { "fizzle", "dbl", "amp3", "amp3", "half", "amp3", "skull", "dbl" },
	},
}

---------------------------------------------------------------------------------------------------------------------
-- Tuning: every number of the rules, grouped. v5's own (the older sample's bot-fitted ones are not used).
---------------------------------------------------------------------------------------------------------------------

WheelDuelRules.K = {
	damage = {
		BASE = 34, -- a player's hit at multiplier 1 (L256)
		FOE_BASE = 14, -- a Legion hit at multiplier 1 (L256); the older sample doubled it after bots
		CAP_MOVE = 5, -- a move's multiplier at most: the biggest hit is 170 (L257)
		CAP_FOE = 3.5, -- a foe's multiplier at most (L257)
		CAP_SPECIAL = 8, -- a special's multiplier at most: 272 (L332)
		FOE_UP = 0.25, -- the Legion hits this much harder for each fight index (L2051)
	},
	-- hits / n at or above each is that grade (L643); under GOOD is a Miss
	grade = { PERFECT = 0.999, GREAT = 0.66, GOOD = 0.33 },
	pay = {
		MOVE = { perfect = 1.15, great = 0.95, good = 0.8, miss = 0.25 }, -- a move's damage, heal and shield (L258)
		SPECIAL = { perfect = 1.25, great = 1.05, good = 0.85, miss = 0.5 }, -- a special never fully fizzles (L331)
		PARRY = { perfect = 0.85, great = 0.55, good = 0.3, miss = 0 }, -- the share of a foe's hit parried (L2028)
	},
	qte = {
		MAX_N = 9, -- QTEs of one move at most (never reached with v5's data: 6 for a move, 7 for a special)
		BASE_N = BASE_N, -- the nine kinds' minimum count; WheelQte.BASE_N must equal it
		WM = { wide = 1.55, norm = 1, narrow = 0.62 }, -- window width by the move's window class (L580)
		WM_FLOOR = 0.42, -- no window multiplier goes under this (a player's QTE only, L1634)
		SCALE_WM = 0.65, -- a scaled amp narrows the windows (L1632)
		FOE_SCALE_WM = 0.7, -- the same against a foe's scaled attack (L2022)
		PASS_WM = 1.25, -- Steady Pass widens the next ally's windows (L1631)
		DEFENCE_PARRY_WM = 1.4, -- the parry window is wider when the animal parrying is a defender (L2024)
		ASSIST_WM = 1.5, -- the QTE assist setting widens every window of the person's by half again (not v5's: P14b, decision 18)
	},
	-- the limits of what a fighter's stats may do (P8): not v5's, which has none, so a stat can never break a number
	stat = {
		GUARD_MAX = 0.8, -- a fighter shrugs off this share of a foe's hit at most
		PARRY_CAP = 0.95, -- a parry cuts this share at most, guard and all
		WIDE_MAX = 3, -- its QTE windows are this many times as wide at most
		GAIN_MIN = 0.5, -- the power it gains is this many times as much at least, and GAIN_MAX at most
		GAIN_MAX = 4,
	},
	bonus = {
		CHAIN = 0.1, -- each QTE above a Miss adds this for the fighters after it (L1666)
		CAP = 1, -- the bonuses add up to +100% at most (L1694)
		UNDER = 0.6, -- Underdog: under UNDER_BELOW of its health
		UNDER_BELOW = 0.4,
		OPENER = 0.5, -- Opener: nobody has struck yet this round
		HUNTER = 0.4, -- Hunter: against a Marked target
		VULTURE = 0.4, -- Vulture: against a Bleeding (or Burning) target
		PPAY = 0.5, -- Perfect Pay: on a Perfect
		CHEER = 0.25, -- Cheer: on the next ally's move
	},
	move = {
		AMBUSH = 0.5, -- Opening Slash against a target at full health, times the amp's strength (L1773)
		LOW = 0.4, -- Closing Slash: a target under this share of its health
		LOW_BONUS = 0.5, -- ...takes this much more, or dies to an Execute
		MEND = 0.2, -- Mend: share of the target's health, times pay, card and bonus
		REVIVE_DOWN = 0.2, -- Revive on a fallen ally
		REVIVE_LIVE = 0.15, -- Revive on a standing ally heals this instead
		COVER = 0.2, -- Cover: share of the CASTER's health as a shield
		CLUTCH_SPREAD = 3, -- a Clutch spread move hits this many more on a Perfect, whatever the card says (L1652)
		SPREAD_EPS = 0.001, -- the spread count rounds up with this slack (L1652)
		FOE_SPREAD = 0.8, -- a spread Claw's power factor (L2044)
	},
	status = {
		TURNS = 2, -- bleed, burn, mark and sap last this many ticks or rounds
		BLEED_SHARE = 0.3, -- a Claw's or a burn's tick is this share of the hit (L1765)
		BLEED_MIN = 2, -- ...and never under this
		MARK = 0.25, -- Mark move: damage taken, times amp strength and card
		SAP = 0.25, -- Sap move: damage dealt less, times card
		SAP_CAP = 0.6,
		BRACE = 0.3, -- Brace move: damage taken less this round, times card
		BRACE_CAP = 0.6,
		RAM = 1.4, -- Ram move: the parry window wider this round
		TAUNT_BASE = 1, -- Taunt move: rounds, plus up to TAUNT_EXTRA by the share of QTEs landed
		TAUNT_EXTRA = 2,
		TAUNT_CLUTCH = 3, -- a landed Clutch Taunt
		STUN = 1, -- a stunned foe loses this many strikes
	},
	power = {
		LEVEL = 100, -- one power level
		MAX = 300, -- a full bar: three levels (L330)
		LEVELS = 3, -- the most levels one special can spend (MAX / LEVEL; the spec checks)
		HIT = 9, -- per QTE landed, as it lands; not for a special's
		BONUS = { perfect = 22, great = 9, good = 0, miss = 0 }, -- on top at the end of a QTE; not for a special's
		PARRY_HIT = 4, -- per ring landed in a parry, to the animal that was hit
		PARRY_BONUS = { perfect = 10, great = 4, good = 0, miss = 0 },
	},
	reel = {
		MOVE_SPEED = 7, -- slots a second (L1471)
		EFFECT_SPEED = 7.6,
		LAND_AHEAD = 2, -- a stop lands ceil(position) + this slots on (L1358)
		TAP_GUARD = 0.15, -- a tap earlier than this after the release does nothing (L2861)
		MAX_T = 120, -- a tap later than this is refused: a bound for the judge, not a v5 number
		REDRAWS = 1, -- a round, for the whole team (L1429)
		MOVE_MAX = 10, -- slots a move reel grows to by upgrades (L2086)
		EFFECT_MAX = 11,
	},
	pick = {
		COUNT = 3, -- options offered (L2083)
		TRIES = 60, -- draws tried before the list is given up on, so a full reel set cannot loop
		SWAP_TOP = 0.5, -- chance a swap upgrade takes the move reel's Skull, else the effect reel's
		ROTATE_TRIES = 12, -- after this many tries the type is drawn instead of widen, add, swap in turn
		HEAL = 0.4, -- after a won fight, of maximum health (L2100)
		RISE = 0.3, -- a fallen animal comes back at this share
	},
	display = { BIG_HIT = 45, BIG_FOE_HIT = 24 }, -- only the `big` flag of a dmg event (L1754, L2049)
	-- the three data tables below hold the per-row numbers (each row cites its line or sits next to it)
	moves = MOVES,
	cards = CARDS,
	specials = SPECIALS,
}
local K = WheelDuelRules.K
WheelDuelRules.MOVES = MOVES
WheelDuelRules.CARDS = CARDS
WheelDuelRules.SPECIALS = SPECIALS
WheelDuelRules.CARD_POOL = CARD_POOL
WheelDuelRules.REELS = REELS
WheelDuelRules.KIT_OF = KIT_OF
WheelDuelRules.QTE_KINDS = QTE_KINDS
WheelDuelRules.BASE_N = BASE_N
WheelDuelRules.DEFAULT_TEAM = DEFAULT_TEAM
WheelDuelRules.DEFAULT_FIGHTS = DEFAULT_FIGHTS

---------------------------------------------------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------------------------------------------------

local function roll(run: any): number
	local x, s = Rng.next(run.rng)
	run.rng = s
	return x
end
local function pick<T>(run: any, list: { T }): T
	return list[math.floor(roll(run) * #list) + 1]
end
-- JS Math.round for the positive numbers here
local function round(x: number): number
	return math.floor(x + 0.5)
end
-- A number that is not NaN or infinite: a bare `x <= 0` lets both through.
local function finite(x: any): boolean
	return type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge
end
local function isInt(x: any, lo: number, hi: number): boolean
	return type(x) == "number" and x == math.floor(x) and x >= lo and x <= hi
end

-- Indices of the standing units of `list`.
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

-- Indices of the standing units other than `skip`, weakest first (by health, or by its share): ties keep their place,
-- as JS's stable sort did.
local function weakest(list: { any }, skip: number?, byRatio: boolean): { number }
	local out = {}
	for i, u in list do
		if i ~= skip and not u.down then
			table.insert(out, i)
		end
	end
	table.sort(out, function(x, y)
		local a, b = list[x], list[y]
		local ka, kb = if byRatio then a.hp / a.maxHp else a.hp, if byRatio then b.hp / b.maxHp else b.hp
		if ka ~= kb then
			return ka < kb
		end
		return x < y
	end)
	return out
end

local function units(run: any, side: string): { any }
	return if side == "me" then run.me else run.foe
end
local function say(ev: { Event }, side: string, unit: number, text: string, tone: string?)
	table.insert(ev, { t = "text", side = side, unit = unit, text = text, tone = tone })
end
local function setStatus(ev: { Event }, side: string, i: number, u: any, key: string, value: any)
	u.st[key] = value
	table.insert(ev, {
		t = "status",
		side = side,
		unit = i,
		key = key,
		op = "set",
		value = if type(value) == "table" then table.clone(value) else value,
	})
end
local function endStatus(ev: { Event }, side: string, i: number, u: any, key: string)
	u.st[key] = nil
	table.insert(ev, { t = "status", side = side, unit = i, key = key, op = "end" })
end

local function hurt(run: any, ev: { Event }, side: string, i: number, amt: number, big: boolean?)
	local u = units(run, side)[i]
	-- v5 quirk: v5's hurt has no guard for a unit already down; no v5 path reaches it, so the guard changes nothing.
	if u.down then
		return
	end
	amt = math.max(0, round(amt))
	local blocked = 0
	local shield = u.st.shield
	if side == "me" and shield ~= nil and shield > 0 then
		blocked = math.min(shield, amt)
		u.st.shield = shield - blocked
		amt -= blocked
	end
	u.hp = math.max(if side == "me" and run.lesson then 1 else 0, u.hp - amt)
	local ko = u.hp <= 0
	if ko then
		u.down, u.st = true, {}
		if side == "me" then
			u.pw = 0
			run.stats.fell += 1
		end
	end
	table.insert(ev, { t = "dmg", side = side, unit = i, amount = amt, blocked = blocked, big = big == true, ko = ko })
end
local function heal(ev: { Event }, side: string, i: number, u: any, amt: number)
	amt = math.max(1, round(amt))
	local was = u.hp
	u.hp = math.min(u.maxHp, u.hp + amt)
	table.insert(ev, { t = "heal", side = side, unit = i, amount = u.hp - was })
end

-- 0 to 3: the levels of a fighter's power bar it could spend.
local function powerLevel(u: any): number
	return math.min(K.power.LEVELS, math.floor((u.pw + 1e-6) / K.power.LEVEL))
end
WheelDuelRules.powerLevel = powerLevel
local function powerGain(ev: { Event }, i: number, u: any, amt: number, why: string)
	if u.down or amt <= 0 then
		return
	end
	amt = round(amt * u.gain) -- (the mana stat: more or less of it; a whole number as ever)
	local was = u.pw
	u.pw = math.min(K.power.MAX, u.pw + amt)
	if u.pw > was then
		table.insert(ev, { t = "power", unit = i, amount = u.pw - was, total = u.pw, level = powerLevel(u), why = why })
	end
end

-- Perfect, Great, Good or Miss from `hits` of `n` QTEs.
local function gradeOf(hits: number, n: number): string
	local r = if n > 0 then hits / n else 0
	if r >= K.grade.PERFECT then
		return "perfect"
	elseif r >= K.grade.GREAT then
		return "great"
	elseif r >= K.grade.GOOD then
		return "good"
	end
	return "miss"
end
WheelDuelRules.gradeOf = gradeOf

-- The amplified form card `c` makes of move `m`, or nil. A special never amplifies (it has no amp name).
local function ampOf(m: any?, c: any?): any?
	if c == nil or c.amp == nil or m == nil or m.amp == nil then
		return nil
	end
	return {
		k = c.amp,
		type = m.ampType,
		name = m.amp,
		nSpread = c.nSpread,
		nScale = c.nScale,
		clutch = c.clutch == true,
	}
end
WheelDuelRules.ampOf = ampOf

-- How many QTEs a move's plan does: its own inputs or the kind's minimum, plus the effect card's QTE value, at most 9.
function WheelDuelRules.qteCount(kind: string, inputs: number, qadd: number): number
	return math.min(K.qte.MAX_N, math.max(inputs, BASE_N[kind] or 1) + qadd)
end

-- "won" when no foe stands (tested first, so a double wipe is a win), "lost" when no animal does, else nil.
function WheelDuelRules.over(run: any): string?
	if #alive(run.foe) == 0 then
		return "won"
	elseif #alive(run.me) == 0 then
		return "lost"
	end
	return nil
end

local function needsTarget(plan: any): boolean
	local m = plan.move
	return m.id ~= "skull" and (m.tgt == "foe" or m.tgt == "ally")
end
-- Who a plan's move may aim at: ("foe", indices of `run.foe`), ("ally", indices of `run.me`) or ("none", {}).
function WheelDuelRules.targets(run: any, plan: any): (string, { number })
	local m = plan.move
	if not needsTarget(plan) then
		return "none", {}
	elseif m.tgt == "foe" then
		return "foe", alive(run.foe)
	elseif m.id == "revive" then
		local down = {}
		for i, u in run.me do
			if u.down then
				table.insert(down, i)
			end
		end
		return "ally", if #down > 0 then down else alive(run.me)
	end
	return "ally", alive(run.me)
end

-- The sum of the bonuses on a move of `R` against `t` (nil for a heal or a shield), at most +100%.
local function bonusFor(run: any, R: any, t: any?): number
	local c, B = R.card, K.bonus
	local a = run.me[R.unit]
	local b = R.chain
	if c.under and a.hp < a.maxHp * B.UNDER_BELOW then
		b += B.UNDER
	end
	-- v5 quirk: Opener is "nobody has struck yet" in play order, while the chain follows QTE order.
	if c.opener and not run.struck then
		b += B.OPENER
	end
	if c.hunter and t ~= nil and t.st.mark ~= nil then
		b += B.HUNTER
	end
	if c.vulture and t ~= nil and t.st.bleed ~= nil then
		b += B.VULTURE
	end
	if c.ppay and R.grade == "perfect" then
		b += B.PPAY
	end
	if R.cheer then
		b += B.CHEER
	end
	b += run.pack
	if t ~= nil and t.st.mark ~= nil then
		b += t.st.mark.bonus
	end
	return math.min(B.CAP, b)
end

---------------------------------------------------------------------------------------------------------------------
-- Reels
---------------------------------------------------------------------------------------------------------------------

-- A reel is { ids, pos0, speed, state, ... }: it was released at slot `pos0` (drawn once) and moves `speed` slots a second.
local function newReel(run: any, ids: { string }, speed: number)
	return { ids = ids, pos0 = math.floor(roll(run) * #ids), speed = speed, state = "spin" }
end

-- The card under the marker `t` seconds after the reel `slot` ("move" or "effect") was released.
function WheelDuelRules.reelAt(run: any, slot: string, t: number): string?
	local reel = run.reels[slot]
	if reel == nil then
		return nil
	end
	local n = #reel.ids
	return reel.ids[math.floor(reel.pos0 + reel.speed * t + 0.5) % n + 1]
end

-- The card a tap at `t` would land on, and the slot it lands on: ceil(position) + 2 slots ahead (L1358).
function WheelDuelRules.landAt(run: any, slot: string, t: number): (string?, number?)
	local reel = run.reels[slot]
	if reel == nil then
		return nil, nil
	end
	local tgt = math.ceil(reel.pos0 + reel.speed * t) + K.reel.LAND_AHEAD
	return reel.ids[tgt % #reel.ids + 1], tgt
end

-- The middle of the first landing window at or after `notBefore` seconds whose card is `id` (nil if the reel has none):
-- for a bot, a view's demo or a test. Each window is 1 / speed seconds wide.
function WheelDuelRules.stopTime(run: any, slot: string, id: string, notBefore: number): number?
	local reel = run.reels[slot]
	if reel == nil then
		return nil
	end
	local n, best = #reel.ids, nil
	local from = reel.pos0 + reel.speed * notBefore + K.reel.LAND_AHEAD + 0.5
	for j = 0, n - 1 do
		if reel.ids[j + 1] == id then
			local tgt = j + math.ceil((from - j) / n) * n
			local t = (tgt - K.reel.LAND_AHEAD - 0.5 - reel.pos0) / reel.speed
			if best == nil or t < best then
				best = t
			end
		end
	end
	return best
end

---------------------------------------------------------------------------------------------------------------------
-- The flow of a run
---------------------------------------------------------------------------------------------------------------------

type Step = (run: any, ev: { Event }) -> ()
local startRound: Step
local nextRoller: Step
local startAim: Step
local startQtePhase: Step
local startPlayOut: Step
local startEnemyPhase: Step
local nextEnemy: Step
local startFight: (run: any, ev: { Event }, n: number) -> ()
local endFight: (run: any, ev: { Event }, result: string) -> ()

-- Whether the fight is over; if so it is closed (a pick, the next fight, or the end of the run).
local function checkEnd(run: any, ev: { Event }): boolean
	local result = WheelDuelRules.over(run)
	if result == nil then
		return false
	end
	endFight(run, ev, result)
	return true
end

local function topPool(u: any): { string }
	local r = {}
	for _, id in u.top do
		if id ~= "skull" and not table.find(r, id) then
			table.insert(r, id)
		end
	end
	return r
end
-- Up to three reel upgrades: a second slice of a move (widen), a new effect card (add), or a Skull swapped (swap).
local function makePicks(run: any): { any }
	local opts, used, tries = {}, {}, 0
	local types = { "widen", "add", "swap" }
	while #opts < K.pick.COUNT and tries < K.pick.TRIES do
		tries += 1
		local ty = types[#opts % 3 + 1]
		if tries > K.pick.ROTATE_TRIES then
			ty = pick(run, types)
		end
		-- v5 quirk: the animal is drawn from the whole team, a fallen one included (it still gets the upgrade).
		local who = math.floor(roll(run) * #run.me) + 1
		local u = run.me[who]
		local o: any = nil
		if ty == "widen" then
			local pool = topPool(u)
			if #u.top < K.reel.MOVE_MAX and #pool > 0 then
				o = { type = ty, unit = who, id = pick(run, pool), reel = "top" }
			end
		elseif ty == "add" then
			if #u.bot < K.reel.EFFECT_MAX then
				o = { type = ty, unit = who, id = pick(run, CARD_POOL), reel = "bot" }
			end
		else
			local reel = if roll(run) < K.pick.SWAP_TOP then "top" else "bot"
			local pool = topPool(u)
			if table.find(u[reel], "skull") and (reel == "bot" or #pool > 0) then
				o = {
					type = ty,
					unit = who,
					id = if reel == "top" then pick(run, pool) else pick(run, CARD_POOL),
					reel = reel,
				}
			end
		end
		if o ~= nil then
			local key = `{o.type}{o.unit}{o.id}`
			if not used[key] then
				used[key] = true
				table.insert(opts, o)
			end
		end
	end
	return opts
end

-- The team heals for the next fight and the fallen come back.
local function healTeam(run: any, ev: { Event })
	for i, u in run.me do
		if u.down then
			-- the max(1) is new: v5's round would leave a one-health animal standing at 0
			u.down, u.hp = false, math.max(1, round(u.maxHp * K.pick.RISE))
			table.insert(ev, { t = "revive", unit = i, hp = u.hp })
		else
			local was = u.hp
			u.hp = math.min(u.maxHp, u.hp + round(u.maxHp * K.pick.HEAL))
			table.insert(ev, { t = "heal", side = "me", unit = i, amount = u.hp - was })
		end
		u.st = {}
	end
end

local function finishRun(run: any, ev: { Event }, result: string)
	run.phase, run.result = "over", result
	table.insert(ev, { t = "runEnd", result = result, stats = table.clone(run.stats) })
end

function endFight(run: any, ev: { Event }, result: string)
	table.insert(ev, { t = "fightEnd", result = result, fight = run.fight })
	if result == "lost" then
		finishRun(run, ev, "lost")
	elseif run.fight >= #run.fights then
		finishRun(run, ev, "won")
	else
		run.picks = makePicks(run)
		if #run.picks == 0 then
			-- owner: no option can be built (v5 soft-locks): the pick is skipped, the team still heals.
			table.insert(ev, { t = "pickSkipped" })
			healTeam(run, ev)
			startFight(run, ev, run.fight + 1)
			return
		end
		run.phase = "pick"
		local shown = {}
		for _, o in run.picks do
			table.insert(shown, table.clone(o))
		end
		table.insert(ev, { t = "picks", options = shown })
	end
end

function startFight(run: any, ev: { Event }, n: number)
	local f = run.fights[n]
	run.fight, run.round, run.foe, run.pack = n, 0, {}, 0
	run.foeMult = (1 + K.damage.FOE_UP * (f.index or n - 1)) * run.foeDmg
	for _, d in f.foes do
		local hp = math.max(1, round(d.hp * run.foeHp))
		table.insert(run.foe, {
			id = d.id,
			name = d.name or d.id,
			boss = d.boss == true,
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
		-- owner: the power bar starts over in every fight (v5 kept it from one fight to the next).
		u.pw = u.start
	end
	run.reels, run.qte, run.eb = {}, nil, nil
	-- (the foes' health and the team's power are here so a screen can start its bars over: nothing else evented them)
	local foeHp, power = {}, {}
	for i, d in run.foe do
		foeHp[i] = d.hp
	end
	for i, u in run.me do
		power[i] = u.pw
	end
	table.insert(ev, { t = "fightStart", fight = n, name = f.name, foes = #run.foe, hp = foeHp, pw = power })
	startRound(run, ev)
end

-- Bleeds and burns of one side tick, in place order: two ticks, then gone.
local function bleedTick(run: any, ev: { Event }, side: string)
	for i, u in units(run, side) do
		local b = u.st.bleed
		if not u.down and b ~= nil then
			hurt(run, ev, side, i, b.tick)
			b.turns -= 1
			if not u.down and b.turns <= 0 then
				endStatus(ev, side, i, u, "bleed")
			end
		end
	end
end

function startRound(run: any, ev: { Event })
	-- v5 quirk: there is no round limit, so a fight can go on for ever; the caller (a server, a bot) bounds the rounds.
	run.round += 1
	run.chain, run.redraws, run.cheerNext, run.passNext, run.struck, run.pack =
		0, run.redrawStart, false, false, false, 0
	table.insert(ev, { t = "roundStart", round = run.round, fight = run.fight })
	bleedTick(run, ev, "me")
	if checkEnd(run, ev) then
		return
	end
	for _, u in run.me do -- (after the bleed: an animal it just downed no longer gives its stamina's second redraw)
		if u.spare and not u.down then
			run.redraws += 1 -- (the stamina stat: a second one for the team, once however many have it)
			break
		end
	end
	local order = alive(run.me)
	table.sort(order, function(x, y)
		local px, py = PRIORITY[run.me[x].class], PRIORITY[run.me[y].class]
		if px ~= py then
			return px < py
		end
		return x < y
	end)
	run.rollOrder, run.plans, run.rollAt, run.cur = order, {}, 0, nil
	nextRoller(run, ev)
end

-- A fighter's two reels are released (the move reel's start is drawn first, then the effect reel's).
local function startSpin(run: any, ev: { Event })
	local u = run.me[run.cur.unit]
	local moveReel = newReel(run, u.top, K.reel.MOVE_SPEED)
	local effectReel = newReel(run, u.bot, K.reel.EFFECT_SPEED)
	run.reels, run.tapAt, run.phase = { move = moveReel, effect = effectReel }, 0, "spin"
	table.insert(ev, { t = "spin", unit = run.cur.unit })
end

-- The next fighter in the roll order begins its roll; after the last, the order is asked (or aiming starts).
function nextRoller(run: any, ev: { Event })
	run.rollAt += 1
	local unit = run.rollOrder[run.rollAt]
	if unit == nil then
		if #run.plans >= 2 then
			run.phase = "order"
			table.insert(ev, { t = "phase", name = "order", round = run.round })
		else
			startAim(run, ev)
		end
		return
	end
	local plan = { unit = unit, level = 0, done = false, skip = false, noTarget = false, cheer = false, pass = false }
	table.insert(run.plans, plan)
	run.cur = plan
	local level = powerLevel(run.me[unit])
	if level >= 1 then
		run.phase = "choose"
		table.insert(ev, { t = "rollOffer", unit = unit, level = level })
	else
		startSpin(run, ev)
	end
end

-- The roll is final: the next fighter rolls.
local function lockIn(run: any, ev: { Event })
	local plan = run.cur
	table.insert(ev, { t = "locked", unit = plan.unit, move = plan.move.id, card = plan.card.id })
	if ampOf(plan.move, plan.card) ~= nil then
		run.stats.amps += 1
	end
	nextRoller(run, ev)
end

-- Both reels have stopped: the move and the card are known. With no redraw left the roll locks by itself.
local function afterLand(run: any, ev: { Event })
	local plan = run.cur
	local mid, cid = run.reels.move.card, run.reels.effect.card
	plan.move, plan.card = MOVES[mid], CARDS[cid]
	local amp = ampOf(plan.move, plan.card)
	table.insert(ev, { t = "rolled", unit = plan.unit, move = mid, card = cid, amp = if amp then amp.name else nil })
	if run.redraws <= 0 then
		lockIn(run, ev)
	else
		run.phase = "landed"
	end
end

-- The aim phase: plans in order, a plan with one target takes it, with none is skipped, with two or more asks.
local function aimNext(run: any, ev: { Event })
	while run.aimAt < #run.plans do
		run.aimAt += 1
		local plan = run.plans[run.aimAt]
		if needsTarget(plan) then
			local side, list = WheelDuelRules.targets(run, plan)
			if #list == 0 then
				plan.noTarget = true
				table.insert(ev, { t = "aim", unit = plan.unit, target = "none" })
			elseif #list == 1 then
				plan.target = list[1]
				table.insert(ev, { t = "aim", unit = plan.unit, side = side, target = list[1] })
			else
				run.phase, run.aim = "aim", { unit = plan.unit, side = side, list = list }
				table.insert(ev, { t = "aimOffer", unit = plan.unit, side = side, list = table.clone(list) })
				return
			end
		end
	end
	startQtePhase(run, ev)
end
function startAim(run: any, ev: { Event })
	run.aimAt, run.aim = 0, nil
	aimNext(run, ev)
end

-- The next kind of QTE of a class, from its shuffled bag: every kind once before any repeats, and the first of a new
-- bag is never the last of the old one.
local function nextKind(run: any, class: string): string
	local bag = run.bags[class]
	if #bag == 0 then
		bag = table.clone(QTE_KINDS[class])
		for i = #bag, 2, -1 do
			local j = math.floor(roll(run) * i) + 1
			bag[i], bag[j] = bag[j], bag[i]
		end
		if #bag > 1 and bag[#bag] == run.lastKind[class] then
			bag[#bag], bag[1] = bag[1], bag[#bag]
		end
		run.bags[class] = bag
	end
	local kind = table.remove(bag) :: string
	run.lastKind[class] = kind
	return kind
end

local function qteStart(run: any, ev: { Event }, plan: any)
	local u = run.me[plan.unit]
	local m, c = plan.move, plan.card
	plan.cheer, plan.pass = run.cheerNext, run.passNext
	run.cheerNext, run.passNext = false, false
	local kind = nextKind(run, u.class)
	local amp = ampOf(m, c)
	local wm = (K.qte.WM[m.qw] or 1) * (c.wide or 1) * u.wide * (if plan.pass then K.qte.PASS_WM else 1)
	if amp ~= nil and not amp.clutch and amp.type == "scale" then
		wm *= K.qte.SCALE_WM
	end
	run.qte = {
		unit = plan.unit,
		kind = kind,
		n = WheelDuelRules.qteCount(kind, m.inputs, c.qadd),
		wm = math.max(K.qte.WM_FLOOR, wm) * (if run.assist then K.qte.ASSIST_WM else 1), -- (the floor, then the assist)
		sl = c.slow or 1,
		clutch = amp ~= nil and amp.clutch,
		special = plan.special,
		cheer = plan.cheer,
		pass = plan.pass,
		parry = false,
	}
	run.phase = "qte"
	table.insert(ev, { t = "qteStart", spec = table.clone(run.qte) })
end

-- The QTE phase: plans in order; a Skull or a plan with no target does none (a Skull breaks the chain).
local function qteNext(run: any, ev: { Event })
	while run.qteAt < #run.plans do
		run.qteAt += 1
		local plan = run.plans[run.qteAt]
		if plan.move.id == "skull" or plan.noTarget then
			plan.skip = true
			if plan.move.id == "skull" then
				run.chain = 0
			end
			table.insert(ev, { t = "qteSkip", unit = plan.unit, why = if plan.noTarget then "noTarget" else "skull" })
		else
			qteStart(run, ev, plan)
			return
		end
	end
	startPlayOut(run, ev)
end
function startQtePhase(run: any, ev: { Event })
	run.chain, run.cheerNext, run.passNext, run.qteAt = 0, false, false, 0
	qteNext(run, ev)
end

---------------------------------------------------------------------------------------------------------------------
-- Play out
---------------------------------------------------------------------------------------------------------------------

-- The standing units of `list` after `primary`, weakest first, at most `count`.
local function extras(list: { any }, primary: number, count: number, byRatio: boolean): { number }
	local rest = weakest(list, primary, byRatio)
	local out = {}
	for k = 1, math.min(count, #rest) do
		out[k] = rest[k]
	end
	return out
end

-- A normal move plays (L1721). All damage is worked out here from the QTE's result, against what stands now.
local function applyMove(run: any, ev: { Event }, plan: any)
	local R = plan.R
	local m, amp, a = R.move, R.amp, run.me[R.unit]
	local D, S = K.damage, K.status
	local p = R.target
	if m.tgt == "foe" and (p == nil or run.foe[p].down) then
		local alt = weakest(run.foe, nil, false)
		if #alt > 0 then
			table.insert(ev, { t = "retarget", unit = R.unit, from = p, to = alt[1] })
			p = alt[1]
		end
	end
	local tg: { number } = {}
	if m.tgt == "foe" then
		tg = { p }
		if amp ~= nil and amp.type == "spread" then
			for _, j in extras(run.foe, p, R.spreadN, false) do
				table.insert(tg, j)
			end
		end
	else
		local first = if m.tgt == "ally" then p else R.unit
		tg = { first }
		if amp ~= nil and amp.type == "spread" then
			for _, j in extras(run.me, first, R.spreadN, true) do
				table.insert(tg, j)
			end
		end
	end
	-- (a screen needs who acts, to lunge it at its first target; the play-out had no marker, and nothing replays events)
	table.insert(ev, { t = "act", unit = R.unit, id = m.id, side = if m.tgt == "foe" then "foe" else "me", to = tg[1] })
	local big = amp ~= nil and R.ok
	local function dmg(t: any, pow: number, useStr: boolean, extraB: number?): number
		local b = math.min(K.bonus.CAP, bonusFor(run, R, t) + (extraB or 0))
		local mult = math.min(D.CAP_MOVE, pow * (1 + b) * R.pay * R.cm * (if useStr then R.str else 1))
		-- v5 quirk: a Clutch below Perfect still plays its move, at 0 damage: a Claw still bleeds, Mend still heals 1,
		-- Revive of a fallen ally still gives it 1 health.
		return if amp ~= nil and not R.ok then 0 else D.BASE * mult * a.strength
	end
	local id, miss = m.id, R.grade == "miss"
	if id == "swipe" or id == "shove" or id == "peck" or id == "bite" then
		for _, j in tg do
			local d = dmg(run.foe[j], m.pow, m.ampType == "scale")
			hurt(run, ev, "foe", j, d, big or d >= K.display.BIG_HIT)
		end
	elseif id == "claw" then
		for _, j in tg do
			local t = run.foe[j]
			local d = dmg(t, m.pow, false)
			hurt(run, ev, "foe", j, d, big)
			if not miss and not t.down then
				local tick = math.max(S.BLEED_MIN, round(d * S.BLEED_SHARE))
				setStatus(ev, "foe", j, t, "bleed", { tick = tick, turns = S.TURNS })
			end
		end
	elseif id == "open" then
		for _, j in tg do
			local t = run.foe[j]
			-- v5 quirk: the Ambush bonus grows with the amp's strength (up to 3x) but the +100% cap eats anything above 2.
			local extraB = if t.hp >= t.maxHp then K.move.AMBUSH * R.str else 0
			hurt(run, ev, "foe", j, dmg(t, m.pow, false, extraB), big or extraB > K.move.AMBUSH)
			if extraB > 0 then
				say(ev, "foe", j, `AMBUSH +{round(extraB * 100)}%`, "gold")
			end
		end
	elseif id == "close" then
		local j = tg[1]
		local t = run.foe[j]
		local low = t.hp < t.maxHp * K.move.LOW
		if amp ~= nil and R.ok and low and not t.boss and (R.grade == "perfect" or R.grade == "great") then
			say(ev, "foe", j, "EXECUTED", "gold")
			hurt(run, ev, "foe", j, t.hp, true)
		else
			if amp ~= nil and low and t.boss then
				say(ev, "foe", j, "BOSS RESISTS")
			end
			hurt(run, ev, "foe", j, dmg(t, m.pow, false, if low then K.move.LOW_BONUS else 0), big or low)
		end
	elseif id == "mend" then
		for _, j in tg do
			local t = run.me[j]
			heal(ev, "me", j, t, t.maxHp * K.move.MEND * R.pay * R.cm * (1 + math.min(1, bonusFor(run, R, nil))))
		end
	elseif id == "mark" then
		if miss then
			say(ev, "foe", p, "FAILED", "bad")
		else
			local bonus = S.MARK * R.str * R.cm
			setStatus(ev, "foe", p, run.foe[p], "mark", { turns = S.TURNS, bonus = bonus })
			say(ev, "foe", p, `MARKED +{round(bonus * 100)}%`, "gold")
		end
	elseif id == "sap" then
		for _, j in tg do
			if miss then
				say(ev, "foe", j, "FAILED", "bad")
			else
				local pct = math.min(S.SAP_CAP, S.SAP * R.cm)
				setStatus(ev, "foe", j, run.foe[j], "sap", { turns = S.TURNS, pct = pct })
			end
		end
	elseif id == "revive" then
		local t = run.me[p]
		if t.down then
			t.down, t.st = false, {}
			-- the factors are grouped as v5 groups them: another order rounds a half the other way for some health
			local base = R.pay * R.str * R.cm
			t.hp = math.max(1, round(t.maxHp * K.move.REVIVE_DOWN * base))
			table.insert(ev, { t = "revive", unit = p, hp = t.hp })
		else
			heal(ev, "me", p, t, t.maxHp * K.move.REVIVE_LIVE * R.pay * R.cm)
		end
	elseif id == "brace" then
		for _, j in tg do
			if miss then
				say(ev, "me", j, "FAILED", "bad")
			else
				setStatus(ev, "me", j, run.me[j], "brace", math.min(S.BRACE_CAP, S.BRACE * R.cm))
			end
		end
	elseif id == "taunt" then
		if miss then
			say(ev, "me", R.unit, "FAILED", "bad")
		else
			local turns = S.TAUNT_BASE + round(S.TAUNT_EXTRA * (if amp ~= nil then R.hits / R.n else 0))
			if amp ~= nil and amp.clutch and R.ok then
				turns = S.TAUNT_CLUTCH
			end
			setStatus(ev, "me", R.unit, a, "taunt", turns)
		end
	elseif id == "cover" then
		local t = run.me[p]
		-- v5 quirk: on a Miss with no amp the card says FAILED, yet the shield is still given.
		if miss and amp == nil then
			say(ev, "me", p, "FAILED", "bad")
		end
		local v = round(a.maxHp * K.move.COVER * R.pay * R.str * R.cm * (1 + math.min(1, bonusFor(run, R, nil))))
		setStatus(ev, "me", p, t, "shield", (t.st.shield or 0) + v)
	elseif id == "ram" then
		for _, j in tg do
			if miss then
				say(ev, "me", j, "FAILED", "bad")
			else
				setStatus(ev, "me", j, run.me[j], "ram", S.RAM)
			end
		end
	end
	plan.done = true
	if m.pow > 0 then
		run.struck = true
	end
end

-- A special's statuses (burn, mark, sap, stun) on foe `j`, after its hit of `d`: none on a Miss or a foe that fell.
local function specStatus(ev: { Event }, R: any, sp: any, j: number, t: any, d: number, isMain: boolean)
	if R.grade == "miss" or t.down then
		return
	end
	local S = K.status
	local function who(w: string?): boolean
		return w == "all" or (w == "main" and isMain)
	end
	if sp.burn ~= nil and who(sp.burn) then
		local tick = math.max(S.BLEED_MIN, round(d * (sp.burnPct or S.BLEED_SHARE)))
		setStatus(ev, "foe", j, t, "bleed", { tick = tick, turns = S.TURNS, fire = true })
	end
	if sp.mark ~= nil and who(sp.mark.who) then
		local old = t.st.mark
		setStatus(
			ev,
			"foe",
			j,
			t,
			"mark",
			{ turns = S.TURNS, bonus = math.max(sp.mark.bonus, if old then old.bonus else 0) }
		)
	end
	if sp.sap ~= nil and who(sp.sap.who) then
		local old = t.st.sap
		setStatus(ev, "foe", j, t, "sap", { turns = S.TURNS, pct = math.max(sp.sap.pct, if old then old.pct else 0) })
	end
	if sp.stun ~= nil and who(sp.stun) then
		if t.boss then
			say(ev, "foe", j, "BOSS RESISTS")
		else
			setStatus(ev, "foe", j, t, "stun", S.STUN)
		end
	end
end

-- A special plays (L1910): the team's effects first (in team order), then the taunt, the foes' hits (the aimed one
-- first), the statuses, the pack.
-- v5 quirk: a special guarantees its roll, not its grade: a Miss still pays SPAY.miss and drops the statuses.
local function applySpecial(run: any, ev: { Event }, plan: any)
	local R = plan.R
	local sp, a = R.move, run.me[R.unit]
	local D = K.damage
	local en = alive(run.foe)
	local main: number? = nil
	local others: { number } = {}
	if sp.aim then
		main = R.target
		if main == nil or run.foe[main].down then
			local from = main
			main = weakest(run.foe, nil, false)[1]
			table.insert(ev, { t = "retarget", unit = R.unit, from = from, to = main })
		end
		for _, j in en do
			if j ~= main then
				table.insert(others, j)
			end
		end
	elseif sp.main ~= nil and sp.all == nil then
		main = weakest(run.foe, nil, false)[1]
	else
		others = en
	end
	table.insert(
		ev,
		{ t = "act", unit = R.unit, id = sp.id, side = if main ~= nil then "foe" else nil, to = main, special = true }
	)
	for i, u in run.me do
		if u.down then
			if sp.revive ~= nil then
				u.down, u.st, u.pw = false, {}, 0
				u.hp = math.max(1, round(u.maxHp * sp.revive * R.pay))
				table.insert(ev, { t = "revive", unit = i, hp = u.hp })
			end
		elseif sp.heal ~= nil then
			heal(ev, "me", i, u, u.maxHp * sp.heal * R.pay)
		end
		if not u.down then
			if sp.cleanse and u.st.bleed ~= nil then
				endStatus(ev, "me", i, u, "bleed")
			end
			if sp.shield ~= nil then
				setStatus(ev, "me", i, u, "shield", (u.st.shield or 0) + round(a.maxHp * sp.shield * R.pay))
			end
			if sp.selfShield ~= nil and i == R.unit then
				setStatus(ev, "me", i, u, "shield", (u.st.shield or 0) + round(a.maxHp * sp.selfShield * R.pay))
			end
		end
	end
	if sp.taunt ~= nil then
		setStatus(ev, "me", R.unit, a, "taunt", math.max(a.st.taunt or 0, sp.taunt))
	end
	local hasDmg = sp.main ~= nil or sp.all ~= nil
	if hasDmg then
		local seq: { { j: number, mult: number, isMain: boolean } } = {}
		if main ~= nil and sp.main ~= nil then
			table.insert(seq, { j = main, mult = sp.main, isMain = true })
		end
		if sp.all ~= nil then
			for _, j in others do
				table.insert(seq, { j = j, mult = sp.all, isMain = false })
			end
		end
		for _, z in seq do
			local j, mult = z.j, z.mult
			local t = run.foe[j]
			if not t.down then
				-- v5 quirk: a special's hit ignores the card's multiplier and the amp's strength (it has neither)
				local b = math.min(K.bonus.CAP, bonusFor(run, R, t))
				local d = D.BASE * math.min(D.CAP_SPECIAL, mult * (1 + b) * R.pay) * a.strength
				hurt(run, ev, "foe", j, d, true)
				specStatus(ev, R, sp, j, t, d, z.isMain)
			end
		end
	elseif sp.mark ~= nil or sp.sap ~= nil or sp.stun ~= nil or sp.burn ~= nil then
		for _, j in en do
			specStatus(ev, R, sp, j, run.foe[j], 0, true)
		end
	end
	if sp.pack ~= nil then
		if R.grade == "miss" then
			say(ev, "me", R.unit, "HOWL FAILED")
		else
			run.pack = math.max(run.pack, sp.pack)
			say(ev, "me", R.unit, `PACK +{round(sp.pack * 100)}%`, "blue")
		end
	end
	plan.done = true
	if hasDmg then
		run.struck = true
	end
end

function startPlayOut(run: any, ev: { Event })
	run.phase = "play"
	table.insert(ev, { t = "phase", name = "play", round = run.round })
	for _, plan in run.plans do
		-- the fight ends the instant a side is wiped: the plans left do not play
		if checkEnd(run, ev) then
			return
		end
		if plan.skip then
			plan.done = true
		elseif plan.special ~= nil then
			applySpecial(run, ev, plan)
		else
			applyMove(run, ev, plan)
		end
	end
	if checkEnd(run, ev) then
		return
	end
	startEnemyPhase(run, ev)
end

---------------------------------------------------------------------------------------------------------------------
-- The Legion's turn
---------------------------------------------------------------------------------------------------------------------

function startEnemyPhase(run: any, ev: { Event })
	run.foeAt = 0
	bleedTick(run, ev, "foe")
	if checkEnd(run, ev) then
		return
	end
	table.insert(ev, { t = "phase", name = "legion", round = run.round })
	nextEnemy(run, ev)
end

-- The round's end: braces, shields and rams go; taunts, marks and saps count down. Then the next round begins.
local function endRound(run: any, ev: { Event })
	for _, u in run.me do
		-- v5 quirk: a Cover's shield, a Brace and a Ram last only to the end of the round that made them.
		u.st.brace, u.st.shield, u.st.ram = nil, nil, nil
		local taunt = u.st.taunt
		if taunt ~= nil then
			u.st.taunt = if taunt > 1 then taunt - 1 else nil
		end
	end
	for j, e in run.foe do
		for _, key in { "mark", "sap" } do
			local s = e.st[key]
			if s ~= nil then
				s.turns -= 1
				if s.turns <= 0 then
					endStatus(ev, "foe", j, e, key)
				end
			end
		end
	end
	table.insert(ev, { t = "roundEnd", round = run.round })
	startRound(run, ev)
end

-- Each standing foe in place order: a stunned one loses its turn, the rest spin their reels (a draw each) and, unless
-- the move is a Skull, pick who they hit and wait for the parry.
function nextEnemy(run: any, ev: { Event })
	if checkEnd(run, ev) then
		return
	end
	while run.foeAt < #run.foe do
		run.foeAt += 1
		local j = run.foeAt
		local e = run.foe[j]
		if e.down then
			continue
		end
		local stun = e.st.stun
		if stun ~= nil and stun > 0 then
			if stun > 1 then
				e.st.stun = stun - 1
			else
				e.st.stun = nil
			end
			table.insert(ev, { t = "foeStun", foe = j })
			continue
		end
		local mid = pick(run, e.top)
		local cid = pick(run, e.bot)
		local m, c = MOVES[mid], CARDS[cid]
		-- v5 quirk: no fight list has a Clutch card; a foe's would be plain (its amp is dropped).
		local amp = if c.clutch then nil else ampOf(m, c)
		if mid == "skull" then
			table.insert(ev, { t = "foeRoll", foe = j, move = mid, card = cid, skip = true })
			continue
		end
		local al = alive(run.me)
		local taunter = nil
		for _, i in al do
			if (run.me[i].st.taunt or 0) > 0 then
				taunter = i -- v5 quirk: the LAST taunting animal in team order, not the strongest taunt
			end
		end
		local primary = taunter or pick(run, al)
		local targets: { number } = if amp ~= nil and amp.type == "spread" then table.clone(al) else { primary }
		local wm = 1
		if amp ~= nil and amp.type == "scale" then
			wm *= K.qte.FOE_SCALE_WM
		end
		for _, i in targets do
			wm *= run.me[i].st.ram or 1
		end
		if run.me[primary].class == "defense" then
			wm *= K.qte.DEFENCE_PARRY_WM
		end
		wm *= run.me[primary].wide
		if run.assist then
			wm *= K.qte.ASSIST_WM
		end
		run.eb = { foe = j, move = m, card = c, amp = amp, targets = targets, primary = primary }
		run.qte = {
			unit = primary,
			foe = j,
			kind = "strike",
			n = WheelDuelRules.qteCount("strike", 1, c.qadd),
			wm = wm,
			sl = 1,
			clutch = false,
			parry = true,
		}
		run.phase = "parry"
		table.insert(ev, {
			t = "foeRoll",
			foe = j,
			move = mid,
			card = cid,
			amp = if amp then amp.name else nil,
			targets = table.clone(targets),
			primary = primary,
		})
		table.insert(ev, { t = "qteStart", spec = table.clone(run.qte) })
		return
	end
	endRound(run, ev)
end

---------------------------------------------------------------------------------------------------------------------
-- Inputs
---------------------------------------------------------------------------------------------------------------------

-- `keys`: the fields of the input the handler reads, checked by it: the only ones `apply` keeps in the log.
type Handler = { phase: string, keys: { string }, run: (run: any, ev: { Event }, input: Input) -> string? }

local function onSpin(run: any, ev: { Event }, _input: Input): string?
	startSpin(run, ev)
	return nil
end

-- owner: the fighter spends its whole bar on its special of `level` (at most the whole levels the bar holds; the one
-- SPECIAL button sends the most): that special is the roll, no reels, no redraw. The part of the bar under a whole
-- level goes too ("uses your entire bar", decision 23; v5 spent `level` levels and kept the rest, which bought nothing).
local function onSpecial(run: any, ev: { Event }, input: Input): string?
	local plan = run.cur
	local u = run.me[plan.unit]
	local level = input.level
	if not isInt(level, 1, K.power.LEVELS) or level > powerLevel(u) then
		return "level"
	end
	local sp = SPECIALS[u.kit .. level]
	-- v5 quirk: the bar is spent at once, even if the fight ends before the special plays.
	local spent = u.pw
	u.pw = 0
	plan.special, plan.level, plan.move, plan.card = level, level, sp, CARDS["pw" .. level]
	run.stats.specials += 1
	table.insert(ev, { t = "special", unit = plan.unit, level = level, id = sp.id, spent = spent })
	table.insert(ev, {
		t = "power",
		unit = plan.unit,
		amount = -spent,
		total = u.pw,
		level = powerLevel(u),
		why = "spent",
	})
	lockIn(run, ev)
	return nil
end

-- A tap `at` seconds after the reels were released: it stops the move reel, else the effect reel.
local function onStop(run: any, ev: { Event }, input: Input): string?
	local at = input.at
	if type(at) ~= "number" or at ~= at or at < K.reel.TAP_GUARD or at > K.reel.MAX_T then
		return "tap_time"
	end
	if at < run.tapAt then
		return "tap_order"
	end
	local slot = if run.reels.move.state == "spin" then "move" else "effect"
	local reel = run.reels[slot]
	local pos = reel.pos0 + reel.speed * at
	local tgt = math.ceil(pos) + K.reel.LAND_AHEAD
	reel.state, reel.tgt, reel.card = "stopped", tgt, reel.ids[tgt % #reel.ids + 1]
	run.tapAt = at
	table.insert(ev, { t = "stop", unit = run.cur.unit, slot = slot, at = at, from = pos, to = tgt, card = reel.card })
	if run.reels.move.state ~= "spin" and run.reels.effect.state ~= "spin" then
		afterLand(run, ev)
	end
	return nil
end

-- The team's redraw (one a round, two while an animal with the stamina stat's `spare` stands): a reel runs on from where it stopped (no new start), the other keeps its card.
local function onRedraw(run: any, ev: { Event }, input: Input): string?
	local which = input.which
	if which ~= "move" and which ~= "effect" then
		return "which"
	end
	run.redraws -= 1
	local old = run.reels[which]
	run.reels[which] = { ids = old.ids, pos0 = old.tgt, speed = old.speed, state = "spin" }
	run.tapAt, run.phase = 0, "spin"
	table.insert(ev, { t = "redraw", unit = run.cur.unit, which = which, left = run.redraws })
	return nil
end

local function onLock(run: any, ev: { Event }, _input: Input): string?
	lockIn(run, ev)
	return nil
end

-- The order the plans are aimed, QTE'd and played in: any permutation of the fighters that rolled.
local function onOrder(run: any, ev: { Event }, input: Input): string?
	local list = input.list
	if type(list) ~= "table" or #list ~= #run.plans then
		return "order"
	end
	local byUnit, seen, out = {}, {}, {}
	for _, plan in run.plans do
		byUnit[plan.unit] = plan
	end
	for k = 1, #list do
		local unit = list[k]
		if type(unit) ~= "number" or byUnit[unit] == nil or seen[unit] then
			return "order"
		end
		seen[unit] = true
		table.insert(out, byUnit[unit])
	end
	run.plans = out
	table.insert(ev, { t = "order", list = table.clone(list) })
	startAim(run, ev)
	return nil
end

local function onAim(run: any, ev: { Event }, input: Input): string?
	local info = run.aim
	if type(input.target) ~= "number" or table.find(info.list, input.target) == nil then
		return "target"
	end
	local plan = run.plans[run.aimAt]
	plan.target, run.aim = input.target, nil
	table.insert(ev, { t = "aim", unit = plan.unit, side = info.side, target = input.target })
	aimNext(run, ev)
	return nil
end

-- A fighter's QTE is scored: `hits` of `n` landed.
local function onQte(run: any, ev: { Event }, input: Input): string?
	local q = run.qte
	if input.n ~= q.n or not isInt(input.hits, 0, q.n) then
		return "qte_result"
	end
	local hits, n = input.hits, q.n
	run.stats.qtes, run.stats.landed = run.stats.qtes + n, run.stats.landed + hits -- (what was pressed: a Net's save is not)
	local plan = run.plans[run.qteAt]
	local u = run.me[plan.unit]
	local m, c = plan.move, plan.card
	local amp = ampOf(m, c)
	local grade, net = gradeOf(hits, n), false
	if c.net and grade == "miss" then
		grade, net = "good", true
	end
	local R: { [string]: any } = {
		unit = plan.unit,
		move = m,
		card = c,
		amp = amp,
		hits = hits,
		n = n,
		grade = grade,
		net = net,
		target = plan.target,
		cheer = plan.cheer,
		chain = run.chain,
		ok = true,
		str = 1,
		spreadN = 0,
		cm = c.mult or 1,
	}
	R.pay = if plan.special ~= nil then K.pay.SPECIAL[grade] else K.pay.MOVE[grade]
	if amp ~= nil then
		if amp.clutch then
			R.ok = grade == "perfect"
			R.str = if R.ok then amp.k else 1
			if not R.ok then
				R.pay = 0
			end
		elseif amp.type == "scale" then
			R.str = 1 + (amp.k - 1) * hits / n
		end
		if amp.type == "spread" then
			-- v5 quirk: a Clutch spread move hits 3 more on a Perfect whatever the card's own number; any other spread
			-- count rounds up, so even a Miss can have one (its statuses still fail).
			R.spreadN = if amp.clutch
				then (if R.ok then K.move.CLUTCH_SPREAD else 0)
				else math.max(0, math.min(amp.nSpread, math.ceil(amp.nSpread * hits / n - K.move.SPREAD_EPS)))
		end
	end
	if plan.special == nil then
		powerGain(ev, plan.unit, u, K.power.HIT * hits, "hit")
		powerGain(ev, plan.unit, u, K.power.BONUS[grade], "bonus")
	end
	if grade == "perfect" then
		run.stats.perfects += 1
	end
	-- v5 quirk: the chain follows QTE order, while Opener, Pack, Mark and Hunter follow play order.
	run.chain = if grade == "miss" then 0 else run.chain + K.bonus.CHAIN
	if c.cheer then
		run.cheerNext = true
	end
	if c.pass then
		run.passNext = true
	end
	plan.R, run.qte = R, nil
	table.insert(ev, {
		t = "grade",
		unit = plan.unit,
		hits = hits,
		n = n,
		grade = grade,
		net = net,
		pay = R.pay,
		str = R.str,
		spreadN = R.spreadN,
		ok = R.ok,
		chain = R.chain,
	})
	qteNext(run, ev)
	return nil
end

-- The parry is scored: the foe's hit lands, cut by the grade, on each of its targets.
local function onParry(run: any, ev: { Event }, input: Input): string?
	local q = run.qte
	if input.n ~= q.n or not isInt(input.hits, 0, q.n) then
		return "qte_result"
	end
	local hits, n = input.hits, q.n
	run.stats.qtes, run.stats.landed = run.stats.qtes + n, run.stats.landed + hits
	local b = run.eb
	local e = run.foe[b.foe]
	local m, c, amp = b.move, b.card, b.amp
	local D, S = K.damage, K.status
	-- v5 quirk: Safety Net is for a player's own QTE only, never the parry.
	local grade = gradeOf(hits, n)
	-- (the defence stat: a parry of the animal that was hit cuts more of the blow, a Miss's none still none)
	local red = math.min(K.stat.PARRY_CAP, K.pay.PARRY[grade] * (1 + run.me[b.primary].guard))
	powerGain(ev, b.primary, run.me[b.primary], K.power.PARRY_HIT * hits, "parry")
	powerGain(ev, b.primary, run.me[b.primary], K.power.PARRY_BONUS[grade], "parry")
	table.insert(ev, { t = "parryResult", foe = b.foe, hits = hits, n = n, grade = grade, red = red })
	local str = if amp ~= nil and amp.type == "scale" then amp.k else 1
	for _, i in b.targets do
		local u = run.me[i]
		local pow = m.pow
		if amp ~= nil and amp.type == "spread" and m.id == "eclaw" then
			pow *= K.move.FOE_SPREAD
		end
		local d = D.FOE_BASE * math.min(D.CAP_FOE, pow * str * (c.mult or 1)) * run.foeMult
		if e.st.sap ~= nil then
			d *= 1 - e.st.sap.pct
		end
		d *= 1 - red
		if u.st.brace ~= nil then
			d *= 1 - u.st.brace
		end
		d *= 1 - u.guard
		hurt(run, ev, "me", i, d, d >= K.display.BIG_FOE_HIT or amp ~= nil)
		-- v5 quirk: Gore's bleed ignores the parry, the brace, the sap, the fight's scale and the defence stat's guard (a
		-- flat 3 for 2 rounds) and replaces a bleed the animal already has.
		if m.id == "egore" and not u.down then
			local tick = math.max(S.BLEED_MIN, round(D.FOE_BASE * m.pow * S.BLEED_SHARE))
			setStatus(ev, "me", i, u, "bleed", { tick = tick, turns = S.TURNS })
		end
	end
	run.qte, run.eb = nil, nil
	nextEnemy(run, ev)
	return nil
end

-- The reel upgrade `choice` of `run.picks` is taken; the team heals and the next fight begins.
local function onPick(run: any, ev: { Event }, input: Input): string?
	if not isInt(input.choice, 1, #run.picks) then
		return "choice"
	end
	local o = run.picks[input.choice]
	local u = run.me[o.unit]
	if o.type == "swap" then
		u[o.reel][table.find(u[o.reel], "skull") :: number] = o.id
	else
		table.insert(u[o.reel], o.id)
	end
	table.insert(ev, { t = "pickTaken", option = table.clone(o) })
	run.picks = {}
	healTeam(run, ev)
	startFight(run, ev, run.fight + 1)
	return nil
end

local HANDLERS: { [string]: Handler } = {
	spin = { phase = "choose", keys = {}, run = onSpin },
	special = { phase = "choose", keys = { "level" }, run = onSpecial },
	stop = { phase = "spin", keys = { "at" }, run = onStop },
	redraw = { phase = "landed", keys = { "which" }, run = onRedraw },
	lock = { phase = "landed", keys = {}, run = onLock },
	order = { phase = "order", keys = { "list" }, run = onOrder },
	aim = { phase = "aim", keys = { "target" }, run = onAim },
	qte = { phase = "qte", keys = { "hits", "n" }, run = onQte },
	parry = { phase = "parry", keys = { "hits", "n" }, run = onParry },
	pick = { phase = "pick", keys = { "choice" }, run = onPick },
}

local function refused(why: string): { Event }
	return { { t = "refused", why = why } }
end

-- Takes the next input of a run. Returns (true, the events it caused) or (false, one `refused` event) with the run
-- untouched. Accepted inputs are kept in `run.log` for `replay`.
function WheelDuelRules.apply(run: any, input: Input): (boolean, { Event })
	local h = if type(input) == "table" and type(input.t) == "string" then HANDLERS[input.t] else nil
	if h == nil then
		return false, refused("unknown")
	elseif run.phase ~= h.phase then
		return false, refused("phase")
	end
	local ev: { Event } = {}
	local why = h.run(run, ev, input)
	if why ~= nil then
		return false, refused(why)
	end
	-- the log outlives the call and a client chose the input: keep what the handler read, and of a list only its entries
	local copy: Input = { t = input.t }
	for _, k in h.keys do
		copy[k] = input[k]
	end
	if type(copy.list) == "table" then
		copy.list = table.move(copy.list, 1, #copy.list, 1, {})
	end
	table.insert(run.log, copy)
	return true, ev
end

---------------------------------------------------------------------------------------------------------------------
-- A run
---------------------------------------------------------------------------------------------------------------------

-- A run for `team` (one to four fighters; the Titan is a fourth, class "attack") with `seed`. Options: `fights` (one
-- to three foes each; default DEFAULT_FIGHTS), `foeHp` and `foeDmg` (multipliers on every foe's health and hit,
-- default 1), `redraws` (a round's redraws before the stamina stat's second one, default K.reel.REDRAWS, none for the
-- Drought bounty), `lesson` (nobody on the team can fall: default false) and `assist` (the person's QTE windows wider: default false). The first fight and round have begun:
-- `run.opening` holds their events and `run.phase` the next input.
-- Nil and a reason for a team or option that cannot fight.
function WheelDuelRules.new(team: { Fighter }, seed: number, opts: Options?): (any?, string?)
	if opts ~= nil and type(opts) ~= "table" then
		return nil, "options"
	end
	local o: Options = opts or {}
	local fights = o.fights or DEFAULT_FIGHTS
	local foeHp, foeDmg = o.foeHp or 1, o.foeDmg or 1
	local redraws = if o.redraws == nil then K.reel.REDRAWS else o.redraws
	if type(team) ~= "table" or #team < 1 or #team > 4 then
		return nil, "team"
	elseif
		not finite(seed)
		or not finite(foeHp)
		or foeHp <= 0
		or not finite(foeDmg)
		or foeDmg <= 0
		or not isInt(redraws, 0, K.reel.REDRAWS)
		or (o.lesson ~= nil and type(o.lesson) ~= "boolean")
		or (o.assist ~= nil and type(o.assist) ~= "boolean")
	then
		return nil, "options"
	elseif type(fights) ~= "table" or #fights < 1 then
		return nil, "fights"
	end
	for _, f in fights do
		if
			type(f) ~= "table"
			or type(f.foes) ~= "table"
			or type(f.top) ~= "table"
			or type(f.bot) ~= "table"
			or #f.foes < 1
			or #f.foes > 3
			or #f.top < 1
			or #f.bot < 1
			or (f.index ~= nil and (not finite(f.index) or f.index < 0))
		then
			return nil, "fight"
		end
		for _, d in f.foes do
			if type(d) ~= "table" or not finite(d.hp) or d.hp <= 0 then
				return nil, "foe"
			end
		end
		for _, id in f.top do
			if MOVES[id] == nil then
				return nil, "move"
			end
		end
		for _, id in f.bot do
			if CARDS[id] == nil then
				return nil, "card"
			end
		end
	end
	local me = {}
	for _, f in team do
		if type(f) ~= "table" then
			return nil, "fighter"
		end
		local kit = f.kit or KIT_OF[f.class]
		if PRIORITY[f.class] == nil or REELS[kit] == nil or not finite(f.hp) or f.hp <= 0 then
			return nil, "fighter"
		end
		local start, strength = f.charge or 0, f.power or 1
		if not finite(start) or start < 0 or start > K.power.MAX or not finite(strength) or strength <= 0 then
			return nil, "fighter"
		end
		local have = f.have or f.hp -- (no 0: an animal is down by its flag, and a 0 that is not down would be a trap)
		if not finite(have) or have <= 0 or have > f.hp then
			return nil, "fighter"
		end
		local S = K.stat
		local guard, wide, gain = f.guard or 0, f.wide or 1, f.gain or 1
		if
			not (finite(guard) and guard >= 0 and guard <= S.GUARD_MAX)
			or not (finite(wide) and wide >= 1 and wide <= S.WIDE_MAX)
			or not (finite(gain) and gain >= S.GAIN_MIN and gain <= S.GAIN_MAX)
			or (f.spare ~= nil and type(f.spare) ~= "boolean")
		then
			return nil, "fighter"
		end
		local bot: { string } = table.clone(REELS[kit].bot)
		if f.bot ~= nil then
			local own: any = f.bot
			local n = 0
			if type(own) == "table" then
				for _ in own do
					n += 1
				end
			end
			if type(own) ~= "table" or n < 1 or n > K.reel.EFFECT_MAX then
				return nil, "fighter"
			end
			-- (slots 1 to n all there and all allowed, and n keys in all: a hole or a stray key leaves one of them empty. `#` of
			-- a table with holes is only some border, so it is not asked.)
			for i = 1, n do
				if not ON_REEL[own[i]] then
					return nil, "fighter"
				end
			end
			bot = table.clone(own)
		end
		table.insert(me, {
			id = f.id,
			class = f.class,
			kit = kit,
			hp = have,
			maxHp = f.hp,
			start = start,
			strength = strength,
			guard = guard,
			wide = wide,
			gain = gain,
			spare = f.spare == true,
			top = table.clone(REELS[kit].top),
			bot = bot,
			pw = start,
			st = {},
			down = false,
		})
	end
	local run: any = {
		seed = seed,
		rng = Rng.seed(seed, #me),
		fights = fights,
		foeHp = foeHp,
		foeDmg = foeDmg,
		redrawStart = redraws,
		lesson = o.lesson == true,
		assist = o.assist == true,
		foeMult = 1,
		me = me,
		foe = {},
		fight = 0,
		round = 0,
		phase = "",
		result = nil,
		chain = 0,
		redraws = 0,
		cheerNext = false,
		passNext = false,
		struck = false,
		pack = 0,
		plans = {},
		rollOrder = {},
		rollAt = 0,
		aimAt = 0,
		qteAt = 0,
		foeAt = 0,
		tapAt = 0,
		reels = {},
		bags = { attack = {}, defense = {}, utility = {} },
		lastKind = {},
		picks = {},
		stats = { perfects = 0, amps = 0, specials = 0, qtes = 0, landed = 0, fell = 0 },
		log = {},
		opening = {},
	}
	startFight(run, run.opening, 1)
	return run, nil
end

-- A run replayed from its start and the inputs `run.log` kept: (the run, every event) or nil if an input is refused.
function WheelDuelRules.replay(team: { Fighter }, seed: number, opts: Options?, log: { Input }): (any?, { Event })
	local run = WheelDuelRules.new(team, seed, opts)
	if run == nil then
		return nil, {}
	end
	local all = table.clone(run.opening)
	for _, input in log do
		local ok, ev = WheelDuelRules.apply(run, input)
		table.move(ev, 1, #ev, #all + 1, all)
		if not ok then
			return nil, all
		end
	end
	return run, all
end

return WheelDuelRules
