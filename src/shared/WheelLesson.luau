--!strict
-- The Wheel's lesson (decision 0199, P13): the intro's one scripted fight, which cannot be lost. The Professor lends a team
-- (the caller's: `StationIntro.team()`, the Titan last) to fight three Shadow Knights on gentle reels (no Skull, so no
-- turn is thrown away), and `lesson` in the rules' options keeps every animal standing (a hit leaves at least 1 health), so the
-- only way out is the win. The same fight is what a player who was already in the campaign gets once. Pure, with no
-- clock and no Roblox API; it pays and saves nothing (the host does, when it is built).
--
-- `STEPS` says what the screen teaches and when: each step waits for a phase of the rules (`run.phase`), is shown the
-- first time that phase comes, and lasts until the person has done it. The words are the client's.

local W = require("./WheelDuelRules")
local WheelRun = require("./WheelRun")
local WheelShow = require("./WheelShow")
local StationConfig = require("./StationConfig")
local StationRules = require("./StationRules")

local WheelLesson = {}

WheelLesson.FOES = { "shadow_knight", "shadow_knight", "shadow_knight" }
-- Each knight's health: over what a perfect round deals (so the Legion always gets its turn, and the parry is always met)
-- and about two rounds for a player who lands most beats, three or four for one who lands few (fitted with the bots; not
-- with a person yet).
WheelLesson.HP = 600
-- The Legion's reels: the claws and the bite, never a Skull, and cards that do little (a dud, half, double).
WheelLesson.TOP = { "eclaw", "ebite", "eclaw", "ebite", "egore" }
WheelLesson.BOT = { "fizzle", "half", "dbl", "half", "fizzle" }

-- What is taught, in order, and the phase of the rules each waits for: stop the move reel and the effect reel, lock the
-- plays, order them, aim a play, do the QTE, the Legion's turn (parry), and the power bar (a special) once it is full.
WheelLesson.STEPS = {
	{ id = "reels", phase = "spin" },
	{ id = "lock", phase = "landed" },
	{ id = "order", phase = "order" },
	{ id = "aim", phase = "aim" },
	{ id = "qte", phase = "qte" },
	{ id = "parry", phase = "parry" },
	{ id = "special", phase = "choose" },
} :: { { id: string, phase: string } }

-- How the fight stands: "won" when it is over, else nil. Never "lost", and no round cap (`WheelRun.verdict`'s is for the
-- campaign): a player who lands nothing takes longer, and a host that has waited long enough lets them past.
function WheelLesson.verdict(rules: any): string?
	return if rules.phase == "over" then rules.result else nil
end

-- The step to show when the rules are in `phase` and `seen` holds the ids already shown (a set), or nil when this phase
-- teaches nothing or has been taught. A phase that comes again shows nothing again.
function WheelLesson.step(phase: string, seen: { [string]: boolean }): string?
	for _, s in WheelLesson.STEPS do
		if s.phase == phase then
			return if seen[s.id] then nil else s.id
		end
	end
	return nil
end

-- The lesson's fight, as `WheelDuelRules.new` takes it.
function WheelLesson.fight(): W.Fight
	local foes: { W.Foe } = {}
	for _, id in WheelLesson.FOES do
		local cfg = StationConfig.foe(id)
		table.insert(foes, { id = id, name = if cfg then cfg.name else id, hp = WheelLesson.HP })
	end
	return {
		name = "THE PROFESSOR'S LESSON",
		foes = foes,
		top = table.clone(WheelLesson.TOP),
		bot = table.clone(WheelLesson.BOT),
	}
end

-- What `WheelDuelRules.new` takes beside the fighters: the one fight, sized as it is written, and `lesson`.
function WheelLesson.options(): W.Options
	return { fights = { WheelLesson.fight() }, lesson = true }
end

-- The level for `team` (the Titan at `titan`): every animal on its full health, plain (no reel cards worn: the lesson is the
-- same for everyone). It is region 1's level 1 as far as the run's table goes, but is made for no run.
function WheelLesson.level(team: { StationRules.Owned }, titan: number?): WheelRun.Level
	local opts = WheelLesson.options()
	return {
		stage = 1,
		level = 1,
		fighters = WheelShow.fighters(team, titan),
		fight = (opts.fights :: { W.Fight })[1],
		opts = opts,
	}
end

return WheelLesson
