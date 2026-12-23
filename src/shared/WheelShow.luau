--!strict
-- A Wheel Duel round on the stage (decision 0199, P5): the pure half of showing one. `setup` turns a team and a
-- region's foes into the fighters and the fight `WheelDuelRules.new` takes: the foes at v5's own numbers (the
-- campaign's come with P9), the animals' by their real stats (`WheelStats`, P8). `bot` plays a run the way a person
-- might, so a round can be watched and a spec can play whole runs. `gap` says how long each event holds the stage before the next, and `Shown` keeps
-- the health, down and power the screen has reached while a batch of events plays (`apply` returns a batch at once:
-- the run is already at the end of it). No Roblox API here, so it runs under lune.

local W = require("./WheelDuelRules")
local StationConfig = require("./StationConfig")
local StationRules = require("./StationRules")
local WheelStats = require("./WheelStats")

local K = W.K

-- (`foeHp` and `foeDmg` are a campaign level's sizing, `WheelCampaign.options`; `redraws` is the bounty's Drought twist, 0, and
-- the rules' default when it is nil; `lesson` is the intro's, a fight nobody on the team can lose (P13); the stage preview
-- has none of them; `assist` is the player's own wider-QTE setting, P14b, which the host sets from the save on every level it
-- stands)
export type Sizing = { foeHp: number?, foeDmg: number?, redraws: number?, lesson: boolean?, assist: boolean? }
export type Sheet = {
	fighters: { W.Fighter },
	fight: W.Fight,
	foeHp: number?,
	foeDmg: number?,
	redraws: number?,
	lesson: boolean?,
	assist: boolean?,
}
export type Policy = { hit: number, aim: number }
export type Unit = { hp: number, maxHp: number, down: boolean, pw: number }
export type Shown = { me: { Unit }, foe: { Unit } }

local WheelShow = {}

-- The rules' options for a round of `fight` sized by `sizing` (a sheet is one; so are a level's `opts`). The judge and the
-- client's mirror are both made from this, so what one carries the other does (decision 0199, P12c).
function WheelShow.options(fight: W.Fight, sizing: Sizing?): W.Options
	return {
		fights = { fight },
		foeHp = if sizing then sizing.foeHp else nil,
		foeDmg = if sizing then sizing.foeDmg else nil,
		redraws = if sizing then sizing.redraws else nil,
		lesson = if sizing then sizing.lesson else nil,
		assist = if sizing then sizing.assist else nil,
	}
end

---------------------------------------------------------------------------------------------------------------------
-- The fighters and the fight
---------------------------------------------------------------------------------------------------------------------

-- v5's health by class (its default team: 100, 100, 90, 140), for an animal of the reference stats (WheelStats), and by
-- foe tier (grunt, guard, captain).
local FIGHTER_HP = { attack = 100, defense = 140, utility = 90 }
local FOE_HP = { grunt = 60, guard = 90, captain = 260 }

-- `team` in slot order (the Titan, if any, is `titan`: a fourth attacker) as the fighters `WheelDuelRules.new` takes,
-- each by its real stats (`WheelStats`); the campaign's fights (`WheelCampaign`) take the same ones.
function WheelShow.fighters(team: { StationRules.Owned }, titan: number?): { W.Fighter }
	local fighters: { W.Fighter } = {}
	local attackers = 0
	for i, a in team do
		local role = StationRules.role(a)
		local class = if i == titan or role == "titan" then "attack" else role
		local kit = nil
		if class == "attack" then
			attackers += 1
			kit = if attackers % 2 == 1 then "tiger" else "wolf" -- (v5's two attackers differ)
		end
		local n = WheelStats.of(a)
		table.insert(fighters, {
			id = a.v or a.s,
			class = class,
			hp = math.max(1, math.round((FIGHTER_HP[class] or 100) * n.hp)),
			power = n.power,
			charge = n.charge,
			guard = n.guard,
			wide = n.wide,
			gain = n.gain,
			spare = n.spare,
			kit = kit,
		})
	end
	return fighters
end

-- `team` against `foes` of one fight: a fight with a boss is v5's third, the captain's (its guards, its reels and its
-- x1.5 hit), else its first, the outer ring's.
function WheelShow.setup(team: { StationRules.Owned }, titan: number?, foes: { { id: string, boss: boolean? } }): Sheet
	local fighters = WheelShow.fighters(team, titan)
	local captain = false
	for _, f in foes do
		captain = captain or f.boss == true
	end
	local base = W.DEFAULT_FIGHTS[if captain then 3 else 1]
	local list: { W.Foe } = {}
	for _, f in foes do
		local cfg = StationConfig.foe(f.id)
		local tier = if f.boss then FOE_HP.captain elseif captain then FOE_HP.guard else FOE_HP.grunt
		table.insert(list, { id = f.id, name = if cfg then cfg.name else f.id, hp = tier, boss = f.boss })
	end
	local fight: W.Fight = {
		name = base.name,
		foes = list,
		top = table.clone(base.top),
		bot = table.clone(base.bot),
		index = if captain then 2 else 0,
	}
	return { fighters = fighters, fight = fight }
end

---------------------------------------------------------------------------------------------------------------------
-- A bot
---------------------------------------------------------------------------------------------------------------------

-- What each class wants on its reels, best first (the effect reel's list is the same for all).
local WANT_MOVE: { [string]: { string } } = {
	attack = { "bite", "close", "open", "claw", "swipe" },
	utility = { "mark", "sap", "peck", "mend", "revive" },
	defense = { "shove", "cover", "brace", "taunt", "ram" },
}
local WANT_CARD = {
	"amp3",
	"clutch",
	"half",
	"dbl",
	"ppay",
	"under",
	"opener",
	"hunter",
	"vulture",
	"cheer",
	"pass",
	"steady",
	"net",
	"slow",
}

local function bestOf(reel: { string }, list: { string }): string?
	for _, id in list do
		if table.find(reel, id) then
			return id
		end
	end
	return nil
end

-- The input a bot gives to the run as it stands: it aims its taps at the card it wants (`aim` of the time), redraws a
-- Skull, never skips a special it can afford, aims at the weakest foe and lands each QTE beat with chance `hit`.
-- `rnd` is its own dice, so it never touches the run's Rng.
function WheelShow.bot(run: any, policy: Policy, rnd: () -> number): W.Input
	local ph = run.phase
	if ph == "choose" then
		return { t = "special", level = W.powerLevel(run.me[run.cur.unit]) }
	elseif ph == "spin" then
		local slot = if run.reels.move.state == "spin" then "move" else "effect"
		local u = run.me[run.cur.unit]
		local id = if slot == "move" then bestOf(u.top, WANT_MOVE[u.class]) else bestOf(u.bot, WANT_CARD)
		local from = math.max(K.reel.TAP_GUARD, run.tapAt)
		local at = if id and rnd() < policy.aim then W.stopTime(run, slot, id, from) else nil
		return { t = "stop", at = at or from + rnd() * 1.3 }
	elseif ph == "landed" then
		local plan = run.cur
		if plan.move.id == "skull" and run.redraws > 0 then
			return { t = "redraw", which = "move" }
		elseif (plan.card.id == "skull" or plan.card.id == "fizzle") and run.redraws > 0 then
			return { t = "redraw", which = "effect" }
		end
		return { t = "lock" }
	elseif ph == "order" then
		local list = {}
		for _, plan in run.plans do
			table.insert(list, plan.unit)
		end
		return { t = "order", list = list }
	elseif ph == "aim" then
		local best, bestKey = run.aim.list[1], math.huge
		for _, j in run.aim.list do
			local u = if run.aim.side == "foe" then run.foe[j] else run.me[j]
			local key = if run.aim.side == "foe" then u.hp else u.hp / u.maxHp
			if key < bestKey then
				best, bestKey = j, key
			end
		end
		return { t = "aim", target = best }
	elseif ph == "qte" or ph == "parry" then
		local n = run.qte.n
		local hits = 0
		for _ = 1, n do
			if rnd() < policy.hit then
				hits += 1
			end
		end
		return { t = ph, hits = hits, n = n }
	elseif ph == "pick" then
		return { t = "pick", choice = 1 }
	end
	error(`stuck in {ph}`)
end

---------------------------------------------------------------------------------------------------------------------
-- Time: how long each event holds the stage
---------------------------------------------------------------------------------------------------------------------

-- Seconds, from v5's own beats (a hit lands 0.3 s after its lunge, a QTE ring a beat 0.7 s). An event the screen
-- says nothing about is 0, but it still has to be named: the spec fails on an event that is missing, so a new one in
-- the rules is never dropped silently.
WheelShow.GAP = {
	fightStart = 1.4,
	roundStart = 1.0,
	rollOffer = 0.5,
	spin = 0.4,
	special = 0.9,
	power = 0,
	stop = 0.6,
	rolled = 0.9,
	redraw = 0.5,
	locked = 0.3,
	phase = 0.8,
	order = 0.6,
	aim = 0.3,
	aimOffer = 0,
	qteSkip = 0.3,
	qteStart = 0, -- (by its beats: see `gap`)
	grade = 0.9,
	act = 0.55,
	retarget = 0,
	dmg = 0.35,
	heal = 0.35,
	status = 0,
	text = 0.5,
	revive = 0.6,
	foeStun = 0.7,
	foeRoll = 1.0,
	parryResult = 0.9,
	roundEnd = 0.3,
	fightEnd = 1.5,
	picks = 0,
	pickTaken = 0,
	pickSkipped = 0,
	runEnd = 1.5,
	refused = 0,
} :: { [string]: number }

local BEAT = 0.7 -- one QTE ring, seconds

-- When a person plays, the events that come before one of their inputs must not hold it up (a second tap on the other
-- reel comes at once), and a QTE's ring is the view's to time, not this hold's.
WheelShow.PLAY_GAP = {
	spin = 0,
	rollOffer = 0,
	stop = 0,
	redraw = 0,
	aim = 0.1,
	locked = 0.4,
	rolled = 0.6,
	qteStart = 0.4,
} :: { [string]: number }

-- `play`: a person is giving the inputs (else a bot is).
function WheelShow.gap(e: W.Event, play: boolean?): number
	local own = if play then WheelShow.PLAY_GAP[e.t] else nil
	if own then
		return own
	elseif e.t == "qteStart" then
		return 0.5 + BEAT * e.spec.n
	end
	return WheelShow.GAP[e.t] or 0
end

-- What a reel's card is called: a move, a card or a special's id.
function WheelShow.label(id: string): string
	local row = W.MOVES[id] or W.CARDS[id] or W.SPECIALS[id]
	return if row then row.name else id
end

---------------------------------------------------------------------------------------------------------------------
-- What the screen has reached
---------------------------------------------------------------------------------------------------------------------

local function units(list: { any }): { Unit }
	local out = {}
	for i, u in list do
		out[i] = { hp = u.hp, maxHp = u.maxHp, down = u.down == true, pw = u.pw or 0 }
	end
	return out
end

-- The run as it stands (a fresh run, or one the screen has played every event of).
function WheelShow.shown(run: any): Shown
	return { me = units(run.me), foe = units(run.foe) }
end

-- Take one event in: hp falls and rises with `dmg` and `heal`, `revive` stands one up, `power` sets the bar, and a
-- new fight brings its foes and starts the team's power over.
function WheelShow.apply(s: Shown, e: W.Event)
	local list = if e.side == "foe" then s.foe else s.me
	if e.t == "fightStart" then
		for i = #s.foe, 1, -1 do
			s.foe[i] = nil
		end
		for i, hp in e.hp do
			s.foe[i] = { hp = hp, maxHp = hp, down = false, pw = 0 }
		end
		for i, pw in e.pw do
			s.me[i].pw = pw
		end
	elseif e.t == "dmg" then
		local u = list[e.unit]
		u.hp = math.max(0, u.hp - e.amount)
		u.down = u.down or e.ko == true
		if u.down and e.side == "me" then
			u.pw = 0
		end
	elseif e.t == "heal" then
		local u = list[e.unit]
		u.hp = math.min(u.maxHp, u.hp + e.amount)
	elseif e.t == "revive" then
		local u = s.me[e.unit]
		u.hp, u.down, u.pw = e.hp, false, 0
	elseif e.t == "power" then
		s.me[e.unit].pw = e.total
	end
end

---------------------------------------------------------------------------------------------------------------------
-- What a person's screens need (P5b)
---------------------------------------------------------------------------------------------------------------------

-- A tap `elapsed` seconds after the reels were released, kept inside what the rules accept (no earlier than their
-- guard or the first tap, no later than their bound): a screen never sends a tap the run would refuse.
function WheelShow.tapAt(elapsed: number, run: any): number
	local r = K.reel
	return math.min(math.max(elapsed, r.TAP_GUARD, run.tapAt or 0), r.MAX_T - 0.1)
end

-- The card on a reel's slot `i` (a reel is a ring of its ids; slots count on from 0, and `i` may be anywhere).
function WheelShow.slotId(ids: { string }, i: number): string
	return ids[i % #ids + 1]
end

-- How long a reel tapped at slot `from` takes to settle on slot `to` (v5: ease-out, so twice the straight-line time).
function WheelShow.slideTime(from: number, to: number, speed: number): number
	return 2 * math.max(0, to - from) / speed
end

-- Where that reel is `elapsed` seconds after the tap, and whether it has settled.
function WheelShow.slide(from: number, to: number, speed: number, elapsed: number): (number, boolean)
	local dur = WheelShow.slideTime(from, to, speed)
	if elapsed >= dur then
		return to, true
	end
	local u = elapsed / dur
	return from + (to - from) * (1 - (1 - u) ^ 2), false
end

-- How a card `d` slots from the marker is drawn on a strip: its scale and its opacity.
function WheelShow.cardLook(d: number): (number, number)
	local a = math.abs(d)
	return math.clamp(1.04 - a * 0.16, 0.6, 1.04), math.clamp(1.05 - a * 0.28, 0.3, 1)
end

-- `list` with the entry at `from` taken out and put back at `to`, the others closing up: a drag's live re-order.
function WheelShow.moveTo(list: { number }, from: number, to: number): { number }
	local out = table.clone(list)
	if from < 1 or from > #out then
		return out
	end
	local v = table.remove(out, from) :: number
	table.insert(out, math.clamp(to, 1, #out + 1), v)
	return out
end

-- The direction a finger or mouse moved by (`dx`, `dy`) pixels counts as, "U", "R", "D" or "L", or nil when it moved `min`
-- pixels or fewer on both axes (a tap). The bigger axis wins and a tie goes to the vertical one (screen y grows downward, so a
-- positive `dy` is "D"). The QTE's block and chain patterns take these (P14d).
function WheelShow.swipe(dx: number, dy: number, min: number): string?
	if math.abs(dx) <= min and math.abs(dy) <= min then
		return nil
	elseif math.abs(dx) > math.abs(dy) then
		return if dx > 0 then "R" else "L"
	end
	return if dy > 0 then "D" else "U"
end

-- Whether the Wheel's stage is to be calm (decision 0199, P14c): no camera sway, no bobbing or pulsing, and every effect
-- that flashes, shakes or pulses is left out. It is on for the player's own setting (the save's `calm`; `profile` is the
-- client's copy of it, nil before it has arrived) and for the system's reduced-motion setting (`reduced`), which the stage's
-- camera already honoured. Nothing in the rules reads it: only what is drawn changes.
function WheelShow.calm(profile: { calm: boolean? }?, reduced: boolean?): boolean
	return reduced == true or (profile ~= nil and profile.calm == true)
end

-- The index a pad lands on when it walks a list of `n` entries one step (`dir` 1 or -1) from `at` (nil when nothing is chosen
-- yet: the first going on, the last going back), wrapping round the ends. 0 for an empty list. The order board's cards and
-- the aim's targets are walked with it (P14a).
function WheelShow.cycle(at: number?, dir: number, n: number): number
	if n < 1 then
		return 0
	end
	local from = if at then math.clamp(at, 1, n) else (if dir > 0 then 0 else n + 1)
	return (from - 1 + (if dir > 0 then 1 else -1)) % n + 1
end

-- A seed for the QTE the run waits for now: it differs for every input of the run (the log grows), so no two QTEs of
-- a run play the same pattern, and the same run asks the same seed again. P6's judge uses it too (it comes from the
-- run, so the client and the server make the same one).
function WheelShow.qteSeed(run: any): number
	local n = (run.seed % 1000003) * 7919 + #run.log * 40503 + run.fight * 97 + run.round * 31
	return n % 2147483646 + 1
end

return WheelShow
