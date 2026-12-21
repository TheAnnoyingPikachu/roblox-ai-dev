--!strict
-- Turn the Egg: the egg minigame at the Hatchery (decision 0202). A hatching egg wobbles and rolls; an arrow tells which
-- way a moment before, and the player taps that side as it rolls. A good run warms the egg: it hatches that share of its
-- time sooner (StationProgress.brood). A run's course comes from a seed. The screen plays it with `new`, `advance` and
-- `input`; the server takes the same inputs and replays them (`replay`), so no score is ever taken from a client.
-- Times are seconds, rounded to a hundredth, as TrainGames'. No Roblox APIs. Draft numbers, none playtested.

local Rng = require("./Rng")

local BroodGames = {}

BroodGames.MAX_INPUTS = 120
BroodGames.WOBBLES = 12
BroodGames.LEAD = 2 -- seconds before the first roll
BroodGames.TELL = 0.8 -- the arrow shows this long before a roll
BroodGames.WINDOW = 0.4 -- a tap counts this far before or after the roll
BroodGames.TIGHT = 0.15 -- ... and is snug this near it
BroodGames.STRAY = 0.03 -- a point lost for each tap that was no wobble's (a score of 1 is 12 points)
BroodGames.SNUG_POINTS = 0.6

-- A grade warms the egg by `warm`: that share of its hatch time comes off (StationProgress.brood adds them up to
-- BROOD_CAP).
BroodGames.GRADES = {
	{ from = 0.9, name = "Perfect!", warm = 0.1 },
	{ from = 0.7, name = "Great!", warm = 0.07 },
	{ from = 0.45, name = "Good", warm = 0.04 },
	{ from = 0.2, name = "Okay", warm = 0.02 },
	{ from = 0, name = "Try again", warm = 0 },
}

export type Grade = { from: number, name: string, warm: number }
function BroodGames.grade(score: number): Grade
	for _, g in BroodGames.GRADES do
		if score >= g.from then
			return g
		end
	end
	return BroodGames.GRADES[#BroodGames.GRADES]
end

-- `side` is 1 for the left, 2 for the right.
export type Wobble = { at: number, side: number, done: boolean?, tight: boolean? }
export type Play = {
	wobbles: { Wobble },
	length: number, -- it is over by then, whatever was pressed
	t: number,
	over: boolean,
	endedAt: number, -- always `length`: a run cannot end early
	events: { { kind: string, i: number? } },
	points: number,
	strays: number,
	got: number,
	streak: number,
	best: number,
}

local function round(t: number): number
	return math.floor(t * 100 + 0.5) / 100
end

-- The course of `seed`: a roll every 1.25 to 1.75 seconds, never three the same way in a row.
function BroodGames.new(seed: number): Play
	local state = Rng.seed(seed, 0xB200)
	local wobbles: { Wobble } = {}
	local at, v = BroodGames.LEAD, 0
	for i = 1, BroodGames.WOBBLES do
		local side
		side, state = Rng.int(state, 1, 2)
		local prev, before = wobbles[i - 1], wobbles[i - 2]
		if prev and before and prev.side == before.side and side == prev.side then
			side = 3 - side
		end
		wobbles[i] = { at = round(at), side = side }
		v, state = Rng.next(state)
		at += 1.25 + v * 0.5
	end
	local length = round(wobbles[#wobbles].at + BroodGames.WINDOW + 0.8)
	return {
		wobbles = wobbles,
		length = length,
		t = 0,
		over = false,
		endedAt = length,
		events = {},
		points = 0,
		strays = 0,
		got = 0,
		streak = 0,
		best = 0,
	}
end

local function miss(g: Play, i: number, kind: string)
	g.wobbles[i].done = true
	g.streak = 0
	table.insert(g.events, { kind = kind, i = i })
end

-- Time moves to `t`: a roll nobody caught is a miss.
function BroodGames.advance(g: Play, t: number)
	if g.over or t <= g.t then
		return
	end
	g.t = math.min(t, g.length)
	for i, w in g.wobbles do
		if not w.done and w.at + BroodGames.WINDOW < g.t then
			miss(g, i, "miss")
		end
	end
	if g.t >= g.length then
		g.over = true
	end
end

-- The player tapped side `v` (1 or 2) at `t`.
function BroodGames.input(g: Play, t: number, v: number)
	BroodGames.advance(g, t)
	if g.over and t > g.length then
		return
	end
	for i, w in g.wobbles do
		if not w.done and math.abs(t - w.at) <= BroodGames.WINDOW then
			if w.side ~= v then
				miss(g, i, "slip") -- the egg rolled the other way
				return
			end
			w.done = true
			w.tight = math.abs(t - w.at) <= BroodGames.TIGHT
			g.points += if w.tight then 1 else BroodGames.SNUG_POINTS
			g.got += 1
			g.streak += 1
			g.best = math.max(g.best, g.streak)
			table.insert(g.events, { kind = if w.tight then "snug" else "near", i = i })
			return
		end
	end
	g.strays += 1
	table.insert(g.events, { kind = "stray" })
end

-- 0 to 1: the points over the rolls, less a little for each stray tap.
function BroodGames.score(g: Play): number
	return math.clamp((g.points - BroodGames.STRAY * g.strays) / #g.wobbles, 0, 1)
end

function BroodGames.encode(inputs: { { t: number, v: number } }): string
	local out = {}
	for k, e in inputs do
		out[k] = `{math.floor(e.t * 100 + 0.5)}:{e.v}`
	end
	return table.concat(out, ",")
end

-- The server's replay of a run: the finished game, or nil when the inputs are not ones a screen could have sent
-- (a bad shape, out of order, a side there is not, too many, a tap after the run was over).
function BroodGames.replay(seed: number, sent: string): Play?
	local g = BroodGames.new(seed)
	local last, n = 0, 0
	if sent ~= "" then
		for _, piece in string.split(sent, ",") do
			local time, value = string.match(piece, "^(%d+):(%d+)$")
			local t, v = tonumber(time), tonumber(value)
			n += 1
			if
				t == nil
				or v == nil
				or n > BroodGames.MAX_INPUTS
				or v < 1
				or v > 2
				or t / 100 < last
				or t / 100 > g.length
			then
				return nil
			end
			last = t / 100
			BroodGames.input(g, last, v)
		end
	end
	BroodGames.advance(g, g.length)
	return g
end

return BroodGames
