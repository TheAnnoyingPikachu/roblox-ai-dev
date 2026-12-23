--!strict
-- WheelMode (decision 0199, P12a): the daily bounty and the weekly tower on the Wheel, as the rules the host (P12c) needs
-- and nothing it already has. Both are the card campaign's modes (decisions 0174 and 0179) moved onto v5's levels, and
-- neither touches the campaign's progress: no `best`, no stars, no banked share, no kept run (decisions 0174 and 0179).
-- Pure, with no clock of its own. A Drought level reaches the judge and the client's mirror with its `redraws` through
-- `WheelRun.sheet` and `WheelShow.options` (P12c).
--
-- The bounty: one fight, level `4 + day % 5` of the highest region the player may start, every animal at full health
-- and the foes sized by the campaign's own tables, then by the day's twist. The twists keep their names and their
-- numbers from `RumbleData.TWISTS`: Iron Legion is `foeHp`, Fury is `foeDmg`, and Drought, which took stamina away from
-- the card combat, takes the redraws away here (`redraws = 0`, and the stamina stat's second one with it).
--
-- The tower: ten floors, the ten fights of one region, the one under the highest the player may start (as the card
-- tower's first region was). A floor's number is its battle's number, so the pay (`RumbleCampaign.climbed`, every fifth
-- floor once a week), the week's best and the leaderboard stay as they are. Health is carried and healed as in the
-- campaign (`WheelRun`); a loss anywhere ends the climb, the boss's one retry is the campaign's alone.
--
-- What pays is the card campaign's own `RumbleCampaign.claim` (the bounty) and `climbed` (a floor), which write the day,
-- the week and coins, XP and a card and nothing else. The host must not use `WheelPay.step`: it banks and settles, which
-- moves `best`, the stars and `won`.

local RumbleCampaign = require("./RumbleCampaign")
local RumbleData = require("./RumbleData")
local StationProgress = require("./StationProgress")
local StationRules = require("./StationRules")
local WheelRun = require("./WheelRun")

export type Profile = StationProgress.Profile

local WheelMode = {}

-- The bounty of UTC `day` for `p`: the region it is fought in and the bounty itself (its day, level and twist), as the
-- card combat has it (`RumbleCampaign.bounty`).
function WheelMode.bounty(p: Profile, day: number): (number, RumbleData.Bounty)
	local o = RumbleCampaign.bounty(p, day)
	return o.stage :: number, o.bounty :: RumbleData.Bounty
end

-- The bounty's fight on day `day` for `team` (the Titan, if any, is `titan`): what `WheelJudge.new` and the client's
-- mirror are made from, as `WheelRun.level` makes a campaign level (with `p`'s reel cards fitted, P11d), with the twist applied. Also the bounty, for the
-- host to pay, and the run the level was made from (at the bounty's level, every animal at full health: the host's
-- campaign table wants one). Nil when `day` is not a whole day or the team is not a team of one to four.
function WheelMode.bountyLevel(
	p: Profile,
	day: number,
	team: { StationRules.Owned },
	titan: number?
): (WheelRun.Level?, RumbleData.Bounty?, WheelRun.Run?)
	if type(day) ~= "number" or not (math.abs(day) < math.huge) or day ~= math.floor(day) then
		return nil, nil, nil
	end
	local stage, bounty = WheelMode.bounty(p, day)
	-- (a throwaway run at the bounty's level, at full health: `WheelRun.level` is all that reads it)
	local run = WheelRun.new(stage, #team, 0)
	if run == nil then
		return nil, nil, nil
	end
	run.level, run.stars = bounty.level, table.create(bounty.level - 1, 1)
	local level = WheelRun.level(run, team, titan, p.reels)
	if level == nil then
		return nil, nil, nil
	end
	local twist = RumbleData.TWISTS[bounty.twist]
	if twist ~= nil then
		level.opts.foeHp = (level.opts.foeHp or 1) * (twist.hp or 1)
		level.opts.foeDmg = (level.opts.foeDmg or 1) * (twist.dmg or 1)
		if twist.gain ~= nil then
			level.opts.redraws = 0
			for _, f in level.fighters do
				f.spare = false
			end
		end
	end
	return level, bounty, run
end

-- The region the tower of `p` is climbed in: the one under the highest it may start, the first at the least.
function WheelMode.towerStage(p: Profile): number
	return RumbleCampaign.tower(p).stage :: number
end

-- A new climb for a team of `size` (the Titan counted), at `now`: the tower region's first floor. Nil for a size that
-- is not one. It is not kept (leaving ends the climb), so it never matches `WheelRun.kept`'s hour.
function WheelMode.towerRun(p: Profile, size: number, now: number): WheelRun.Run?
	return WheelRun.new(WheelMode.towerStage(p), size, now)
end

-- The floor `run` is on: its battle's number, the one `RumbleCampaign.climbed` and the tower board count.
function WheelMode.floor(run: WheelRun.Run): number
	return RumbleData.number(run.stage, run.level)
end

-- How a floor's fight that ended `result` moves the climb on: as `WheelRun.finish` has it, except that a loss on the last
-- floor is a loss like any other and not the boss's retry. Nil for a result that is not one.
function WheelMode.finish(
	run: WheelRun.Run,
	result: string,
	stats: { qtes: number, landed: number, fell: number },
	shares: { number },
	now: number
): WheelRun.Outcome?
	if result == "lost" then
		return { kind = "lost", stars = 0, list = {}, run = nil }
	end
	return WheelRun.finish(run, result, stats, shares, now)
end

-- How a fight of `kind` ("campaign", "bounty", "tower" or "lesson") that ended `result` moves `run` on, as `finish` has it for
-- each: the campaign's own, the tower's, for the bounty's single fight a win clears it ("cleared") and a loss ends it
-- ("lost"), and for the intro's lesson (P13c) a win is its own "lesson" with no stars and no run, and a loss is not one (it
-- cannot be lost). Nil for a result or a kind that is not one.
function WheelMode.outcome(
	kind: string,
	run: WheelRun.Run,
	result: string,
	stats: { qtes: number, landed: number, fell: number },
	shares: { number },
	now: number
): WheelRun.Outcome?
	if kind == "campaign" then
		return WheelRun.finish(run, result, stats, shares, now)
	elseif kind == "tower" then
		return WheelMode.finish(run, result, stats, shares, now)
	elseif kind == "bounty" and (result == "won" or result == "lost") then
		return { kind = if result == "won" then "cleared" else "lost", stars = 0, list = {}, run = nil }
	elseif kind == "lesson" and result == "won" then
		return { kind = "lesson", stars = 0, list = {}, run = nil }
	end
	return nil
end

-- The run the level after a fight of `kind` is fought on, `out` being what `outcome` made of the fight that just ended
-- (region `stage`, a team of `size`, at `now`): the campaign goes on with the outcome's run, or starts its region again
-- from level 1 when the region was cleared or lost; a climb goes on only with the outcome's run (a won floor), so a loss
-- or the top floor ends it, and a bounty, which is one fight, never goes on. Nil and the reason otherwise: "run" (no run
-- can be made for that region and team) or "over".
function WheelMode.nextRun(
	kind: string,
	stage: number,
	size: number,
	out: WheelRun.Outcome,
	now: number
): (WheelRun.Run?, string?)
	if kind ~= "campaign" and kind ~= "tower" then
		return nil, "over"
	elseif out.run ~= nil then
		return out.run, nil
	elseif kind == "tower" then
		return nil, "over"
	end
	local run = WheelRun.new(stage, size, now)
	return run, if run then nil else "run"
end

-- What a twist does, in words, for the card on the War Map and the stage's header (P12d): the card combat's own words
-- (`RumbleData.TWISTS`), except Drought, which took stamina away from the cards and takes the redraws away here. A
-- twist that is not one has none.
function WheelMode.about(twist: string): string
	if twist == "drought" then
		return "No redraws, not even from stamina"
	end
	local t = RumbleData.TWISTS[twist]
	return if t then t.about else ""
end

return WheelMode
