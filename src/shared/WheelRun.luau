--!strict
-- WheelRun (decision 0199, P10a): one person's walk through a region of the Wheel Duel campaign, level by level, as a
-- plain table. It is what the card campaign's kept run is for the card combat, for a combat whose levels are single
-- fights: it remembers between two fights the level to play, each animal's health, the stars of the levels won and the
-- boss's one retry; it builds the next fight from them (health carried, healed and floored); it says how a fight's end
-- moves the run on; and it holds the clocks' numbers. Pure, with no clock of its own (the time comes in as an argument),
-- and it pays and saves nothing: the host (P10b) calls `RumbleCampaign.bank` and `settle` with what `finish` says,
-- keeps the table in memory for an hour (the save holds it from P11), and ties the judge to the level `level` made.
--
-- The rules (decisions 0166 and 0167, which stay): each level starts every animal on at least a quarter of its health;
-- a won level goes on to the next, a lost one goes back to level 1, except the first loss on level 10, which is kept as
-- that level with the team rested (a retry); a run is kept for an hour; backing out keeps what was banked. What is new
-- for the Wheel: a won level heals the team as v5's own pick screen does (40% of its health, a fallen animal back at
-- 30%), because the card combat's healing (items, a pick's boon) does not exist here before P11.
--
-- The fields of a `Run` are those of the card campaign's snapshot that mean something here (`RumbleData.Snapshot`
-- minus the seed, hand, points, sets and charge), so P11 can move it into the save by adding the seed.

local W = require("./WheelDuelRules")
local ReelCards = require("./ReelCards")
local WheelCampaign = require("./WheelCampaign")
local WheelShow = require("./WheelShow")
local StationRules = require("./StationRules")

export type Run = {
	stage: number, -- the region, 1 to 10
	level: number, -- the level to play next (it is the one being played while a fight is on), 1 to 10
	hp: { number }, -- each animal's share of its most health at this level's start before the floor, Titan last: 1 to 4 entries, 0 to 1
	stars: { number }, -- the stars (1 to 3) of the levels won so far: exactly level - 1 entries
	retry: boolean?, -- the boss's one retry is under way
	at: number, -- the clock when the run was last kept
}

-- A level ready to fight: what `WheelJudge.new` and the client's mirror are made from.
export type Level = { stage: number, level: number, fighters: { W.Fighter }, fight: W.Fight, opts: W.Options }

-- How a fight ended the run: "next" (the run goes on at the next level), "cleared" (the region's boss fell: the run is
-- over and `list` holds the ten levels' stars), "retry" (a first loss on level 10: the run is kept as that level, rested)
-- or "lost" (the run is over). `stars` is this level's, `list` the stars of every level won so far with it.
export type Outcome = { kind: string, stars: number, list: { number }, run: Run? }

local WheelRun = {}

WheelRun.REGIONS = WheelCampaign.REGIONS
WheelRun.LEVELS = WheelCampaign.LEVELS
-- Copied from the card combat's (`RumbleRules.FLOOR`, `TURN_SECONDS` and `StationProgress.RUN_SECONDS`, which the
-- spec ties these to while the card combat is there), so this does not depend on what P16 deletes.
WheelRun.FLOOR = 0.25 -- each level starts every animal on at least this share of its most health
WheelRun.RUN_SECONDS = 3600 -- a kept run is good for this long
WheelRun.TURN_SECONDS = 120 -- a person has this long to answer
WheelRun.PLAYOUT = 60 -- and this much more for the client to play out the last answer's events before it can
WheelRun.TURN = WheelRun.TURN_SECONDS + WheelRun.PLAYOUT
-- The rules have no limit on a fight; a fight whose round passes this many is lost (the client stops at the same number).
WheelRun.ROUND_CAP = 12
WheelRun.MAX_ANIMALS = 4 -- three animals and the Titan

local function finite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function whole(n: any, lo: number, hi: number): boolean
	return finite(n) and n == math.floor(n) and n >= lo and n <= hi
end

local function copyOf(run: Run): Run
	return {
		stage = run.stage,
		level = run.level,
		hp = table.clone(run.hp),
		stars = table.clone(run.stars),
		retry = run.retry,
		at = run.at,
	}
end

-- A new run at level 1 for a team of `size` animals (the Titan counted), kept at `now`. Nil if the region or the size
-- is not one.
function WheelRun.new(stage: number, size: number, now: number): Run?
	if not whole(stage, 1, WheelRun.REGIONS) or not whole(size, 1, WheelRun.MAX_ANIMALS) or not finite(now) then
		return nil
	end
	local hp = {}
	for i = 1, size do
		hp[i] = 1
	end
	return { stage = stage, level = 1, hp = hp, stars = {}, at = now }
end

-- `run` (a copy), if it is a run kept for `stage` and a team of `size` less than an hour ago; else nil. As in the card
-- campaign it is the team's size that is matched, not who is in it.
function WheelRun.kept(run: Run?, stage: number, size: number, now: number): Run?
	if
		run == nil
		or not finite(now)
		or run.stage ~= stage
		or #run.hp ~= size
		or now - run.at > WheelRun.RUN_SECONDS
	then
		return nil
	end
	return copyOf(run)
end

-- The run to play: the kept one, resumed (true), or a new one at level 1 (false). Nil when no run can be made.
function WheelRun.start(run: Run?, stage: number, size: number, now: number): (Run?, boolean)
	local kept = WheelRun.kept(run, stage, size, now)
	if kept then
		return kept, true
	end
	return WheelRun.new(stage, size, now), false
end

-- `run` as a copy kept at `now` (the hour runs from the last keep).
function WheelRun.keep(run: Run, now: number): Run
	local out = copyOf(run)
	out.at = now
	return out
end

-- The fight of `run`'s level for `team` (the Titan, if any, is `titan`): the fighters by their real stats (`WheelShow`),
-- each starting on the health the run carries but at least a quarter of its most (`have`; `hp` stays its most), and the
-- campaign's own fight and sizing for the battle. With `reels` (the person's saved reel cards, a count of each, P11d) each
-- fighter wears what `ReelCards.fit` hands it, on the effect reel the judge and the client's mirror both play; without,
-- the fighters are the campaign's own (a test, the tuning harness). Nil when the team is not the size the run was made for.
function WheelRun.level(run: Run, team: { StationRules.Owned }, titan: number?, reels: ReelCards.Owned?): Level?
	if #team ~= #run.hp then
		return nil
	end
	local opts = WheelCampaign.options(run.stage, run.level)
	if opts == nil then
		return nil
	end
	local fighters = WheelShow.fighters(team, titan)
	if reels ~= nil then
		fighters = ReelCards.fit(fighters, reels)
	end
	for i, f in fighters do
		local carried = math.round(f.hp * run.hp[i])
		f.have = math.min(f.hp, math.max(math.ceil(f.hp * WheelRun.FLOOR), carried))
	end
	return {
		stage = run.stage,
		level = run.level,
		fighters = fighters,
		fight = (opts.fights :: { W.Fight })[1],
		opts = opts,
	}
end

-- `level` with the person's QTE assist on when `assist` is a true (decision 0199, P14b): their windows are wider, in the judge
-- and in the client's mirror alike (the sizing is theirs). Anything but a true leaves the level as it is. The host calls it with
-- the save's setting on every level it stands, never with a value from the client; every level's `opts` is its own table
-- (nothing is shared between two people's levels), so it is set in place. Returns `level`.
function WheelRun.assisted(level: Level, assist: boolean?): Level
	if assist == true then
		level.opts.assist = true
	end
	return level
end

-- What the client is sent to play `level`: the fighters and the fight and the sizing the judge was made from (a Drought
-- bounty's `redraws` and the intro's `lesson` with them), so its mirror is the judge's twin (`WheelShow.options`).
function WheelRun.sheet(level: Level): WheelShow.Sheet
	local opts = level.opts
	return {
		fighters = level.fighters,
		fight = level.fight,
		foeHp = opts.foeHp,
		foeDmg = opts.foeDmg,
		redraws = opts.redraws,
		lesson = opts.lesson,
		assist = opts.assist,
	}
end

-- Each animal's health when a fight ends, as a share of its most (0 for one that has fallen).
function WheelRun.shares(rules: any): { number }
	local out = {}
	for i, u in rules.me do
		out[i] = if u.down then 0 else u.hp / u.maxHp
	end
	return out
end

-- What the fight (the rules' run) has come to: "won" or "lost" when it is over, "lost" when it has gone on past
-- `ROUND_CAP` rounds, else nil (still being fought).
function WheelRun.verdict(rules: any): string?
	if rules.phase == "over" then
		return rules.result
	elseif rules.round > WheelRun.ROUND_CAP then
		return "lost"
	end
	return nil
end

-- Whether the person has kept the server waiting too long: asked at `askedAt`, it is `now`.
function WheelRun.late(askedAt: number, now: number): boolean
	return now - askedAt > WheelRun.TURN
end

-- How a fight that ended `result` ("won" or "lost", the rules' own) with `stats` (the rules' run stats) and each
-- animal's end `shares` moves `run` on, at `now`. `run` is left as it was. Nil for a result that is not one.
function WheelRun.finish(
	run: Run,
	result: string,
	stats: { qtes: number, landed: number, fell: number },
	shares: { number },
	now: number
): Outcome?
	local stage, level = run.stage, run.level
	if result == "won" then
		local stars = WheelCampaign.stars("won", stats, stage)
		local list = table.clone(run.stars)
		table.insert(list, stars)
		if level >= WheelRun.LEVELS then
			return { kind = "cleared", stars = stars, list = list, run = nil }
		end
		local hp = {}
		for i = 1, #run.hp do
			local share = shares[i] or 0
			hp[i] = if share > 0 then math.min(1, share + W.K.pick.HEAL) else W.K.pick.RISE
		end
		return {
			kind = "next",
			stars = stars,
			list = list,
			run = { stage = stage, level = level + 1, hp = hp, stars = table.clone(list), at = now },
		}
	elseif result == "lost" then
		if level >= WheelRun.LEVELS and not run.retry then
			local hp = {}
			for i = 1, #run.hp do
				hp[i] = 1
			end
			return {
				kind = "retry",
				stars = 0,
				list = table.clone(run.stars),
				run = { stage = stage, level = level, hp = hp, stars = table.clone(run.stars), retry = true, at = now },
			}
		end
		return { kind = "lost", stars = 0, list = {}, run = nil }
	end
	return nil
end

return WheelRun
