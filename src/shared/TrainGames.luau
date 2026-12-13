--!strict
-- The six training grounds' minigames (decision 0176, SHANNON's picks): Lane Weave, Heave!, Stroke and Breathe,
-- Rune Echo, Healing Bubbles and Shield Block, one a ground, played while an animal trains there. A game's course
-- comes from a seed. The screen plays it with `new`, `advance` and `input`; the server takes the same inputs and
-- replays them (`replay`), so no score is ever taken from a client. Times are seconds, rounded to a hundredth.
-- A good run takes up to 5 minutes off the training, once an hour a ground (StationProgress.play). No Roblox APIs.
-- Draft numbers, none playtested.

local Rng = require("./Rng")

local TrainGames = {}

TrainGames.MAX_INPUTS = 400

export type Game = { name: string, how: string, min: number }
TrainGames.GAMES = {
	track = {
		name = "Lane Weave",
		how = "Swipe or press left and right to change lanes. Dodge the rocks and take the stars for 30 seconds.",
		min = 20,
	},
	gym = {
		name = "Heave!",
		how = "Hold to build power and let go in the gold. Five lifts, each boulder heavier.",
		min = 3,
	},
	pool = {
		name = "Stroke and Breathe",
		how = "Tap left and right as each stroke reaches the ring. Miss the beat and your breath drops.",
		min = 3,
	},
	library = {
		name = "Rune Echo",
		how = "Watch the runes light up, then tap them back in order. Each round adds one.",
		min = 1,
	},
	spring = {
		name = "Healing Bubbles",
		how = "Pop the gold bubbles before they burst. Leave the dark ones: they end your streak.",
		min = 25,
	},
	guard = {
		name = "Shield Block",
		how = "Swipe or press towards each blow to turn your shield to it. Three hearts, and they get faster.",
		min = 5,
	},
} :: { [string]: Game }

TrainGames.GRADES = {
	{ from = 0.9, name = "Perfect!", cut = 300 },
	{ from = 0.7, name = "Great!", cut = 220 },
	{ from = 0.45, name = "Good", cut = 150 },
	{ from = 0.2, name = "Okay", cut = 60 },
	{ from = 0, name = "Try again", cut = 0 },
}

export type Grade = { from: number, name: string, cut: number }
function TrainGames.grade(score: number): Grade
	for _, g in TrainGames.GRADES do
		if score >= g.from then
			return g
		end
	end
	return TrainGames.GRADES[#TrainGames.GRADES]
end

-- A game under way. `items` is its course, in time order; `events` collects what the last `advance` or `input`
-- did, for the screen to show and clear.
export type Item = {
	at: number,
	lane: number?,
	rock: boolean?,
	x: number?,
	dark: boolean?,
	life: number?,
	side: number?,
	fly: number?,
	done: boolean?,
}
export type Play = {
	station: string,
	items: { Item },
	length: number, -- it is over by then, whatever was pressed
	t: number,
	over: boolean,
	endedAt: number,
	events: { { kind: string, i: number? } },
	-- what the games count (each uses its own)
	nextItem: number,
	lane: number,
	shield: number,
	hits: number,
	got: number,
	streak: number,
	best: number,
	breath: number,
	hearts: number,
	total: number,
	lifts: number,
	pressAt: number?,
	fill: { number },
	gold: { number },
	half: { number },
	runes: { number },
	len: number,
	at: number,
	rounds: number,
}

local function roller(seed: number)
	local state = Rng.seed(seed, 0x7A11)
	return function(lo: number, hi: number): number
		local v
		v, state = Rng.next(state)
		return lo + v * (hi - lo)
	end, function(lo: number, hi: number): number
		local v
		v, state = Rng.int(state, lo, hi)
		return v
	end
end

local function hundredth(x: number): number
	return math.floor(x * 100 + 0.5) / 100
end

local BUILD: { [string]: (Play, (number, number) -> number, (number, number) -> number) -> () } = {}

function BUILD.track(g, num, int)
	g.length, g.lane = 30, 2
	local at = 2
	while at < 29.4 do
		local rock = int(1, 3)
		table.insert(g.items, { at = hundredth(at), lane = rock, rock = true })
		local other = (rock + int(0, 1)) % 3 + 1 -- one of the two other lanes
		if at > 9 and num(0, 1) < 0.35 then
			table.insert(g.items, { at = hundredth(at), lane = other, rock = true })
			other = 6 - rock - other -- the one left free
		end
		if num(0, 1) < 0.65 then
			table.insert(g.items, { at = hundredth(at), lane = other, rock = false })
			g.total += 1
		end
		at += 1.05 - 0.4 * at / 30
	end
end

function BUILD.gym(g, num, _int)
	g.length = 60
	for i, fill in { 1.6, 1.45, 1.3, 1.2, 1.1 } do
		g.fill[i], g.gold[i], g.half[i] = fill, hundredth(num(0.6, 0.85)), ({ 0.09, 0.085, 0.08, 0.07, 0.06 })[i]
	end
end

function BUILD.pool(g, _num, _int)
	local at = 2
	for i = 1, 30 do
		table.insert(g.items, { at = hundredth(at), side = (i - 1) % 2 + 1 })
		at += 0.9 - 0.25 * (i - 1) / 29
	end
	g.total, g.breath, g.length = 30, 1, g.items[30].at + 1
end

function BUILD.library(g, _num, int)
	g.length = 180
	for i = 1, 7 do
		g.runes[i] = int(1, 6)
	end
	g.len = 3
end

function BUILD.spring(g, num, _int)
	g.length = 30
	local at = 1
	while at < 27 do
		local dark = at > 3 and num(0, 1) < 0.25
		table.insert(
			g.items,
			{ at = hundredth(at), x = hundredth(num(0.08, 0.92)), dark = dark, life = hundredth(2.4 - 0.7 * at / 27) }
		)
		if not dark then
			g.total += 1
		end
		at += 0.75 - 0.3 * at / 27
	end
end

function BUILD.guard(g, _num, int)
	local at = 2
	for i = 1, 22 do
		table.insert(g.items, { at = hundredth(at), side = int(1, 4), fly = hundredth(1.1 - 0.4 * (i - 1) / 21) })
		at += 1.4 - 0.65 * (i - 1) / 21
	end
	g.total, g.hearts, g.length = 22, 3, g.items[22].at + 0.5
end

function TrainGames.new(station: string, seed: number): Play?
	local build = BUILD[station]
	if build == nil then
		return nil
	end
	local g: Play = {
		station = station,
		items = {},
		length = 0,
		t = 0,
		over = false,
		endedAt = 0,
		events = {},
		nextItem = 1,
		lane = 0,
		shield = 0,
		hits = 0,
		got = 0,
		streak = 0,
		best = 0,
		breath = 0,
		hearts = 0,
		total = 0,
		lifts = 0,
		pressAt = nil,
		fill = {},
		gold = {},
		half = {},
		runes = {},
		len = 0,
		at = 0,
		rounds = 0,
	}
	local num, int = roller(seed)
	build(g, num, int)
	return g
end

local function finish(g: Play, at: number)
	if not g.over then
		g.over, g.endedAt = true, at
	end
end

local function note(g: Play, kind: string, i: number?)
	table.insert(g.events, { kind = kind, i = i })
end

-- How full Heave!'s meter is `held` seconds into lift `i`: past 1.1 the boulder slips.
function TrainGames.power(g: Play, i: number, held: number): number
	return held / g.fill[i]
end

local function lifted(g: Play, mark: number)
	g.lifts += 1
	g.got += mark
	g.pressAt = nil
	note(g, if mark >= 1 then "perfect" elseif mark > 0 then "good" else "slip", g.lifts)
end

local STROKE = 0.18 -- seconds either side of a beat

-- Runs the course up to `t`: what reaches the player by then is judged.
function TrainGames.advance(g: Play, t: number)
	if g.over or t < g.t then
		return
	end
	g.t = t
	if g.station == "track" then
		while g.items[g.nextItem] and g.items[g.nextItem].at <= t do
			local it = g.items[g.nextItem]
			if it.lane == g.lane then
				it.done = true
				if it.rock then
					g.hits += 1
					note(g, "hit", g.nextItem)
				else
					g.got += 1
					note(g, "star", g.nextItem)
				end
			end
			g.nextItem += 1
		end
	elseif g.station == "gym" then
		local from = g.pressAt
		if from and TrainGames.power(g, g.lifts + 1, t - from) > 1.1 then
			lifted(g, 0)
			if g.lifts >= 5 then
				finish(g, from + 1.1 * g.fill[5]) -- when it slipped: the server gets here in one step
			end
		end
	elseif g.station == "pool" then
		while g.items[g.nextItem] and g.items[g.nextItem].at + STROKE < t do
			if not g.items[g.nextItem].done then
				g.breath -= 0.14
				note(g, "miss", g.nextItem)
			end
			g.nextItem += 1
			if g.breath <= 0 then
				finish(g, g.items[g.nextItem - 1].at + STROKE) -- when the breath ran out, not at `t`
				break
			end
		end
	elseif g.station == "spring" then
		for i = g.nextItem, #g.items do
			local it = g.items[i]
			if it.at + (it.life :: number) >= t then
				break
			end
			if not it.done and not it.dark then
				g.streak = 0
				note(g, "burst", i)
			end
			g.nextItem = i + 1
		end
	elseif g.station == "guard" then
		while not g.over and g.items[g.nextItem] and g.items[g.nextItem].at <= t do
			local it = g.items[g.nextItem]
			it.done = true
			if it.side == g.shield then
				g.got += 1
				note(g, "block", g.nextItem)
			else
				g.hearts -= 1
				note(g, "hurt", g.nextItem)
				if g.hearts <= 0 then
					finish(g, it.at)
				end
			end
			g.nextItem += 1
		end
	end
	if t >= g.length then
		finish(g, g.length)
	end
end

-- What `v` may be: the lane (1 to 3), press (1) or let go (0), the side of a stroke, the rune (1 to 6), the
-- bubble, the side the shield turns to (1 up, 2 right, 3 down, 4 left).
function TrainGames.range(g: Play): (number, number)
	if g.station == "track" then
		return 1, 3
	elseif g.station == "gym" then
		return 0, 1
	elseif g.station == "pool" then
		return 1, 2
	elseif g.station == "library" then
		return 1, 6
	elseif g.station == "spring" then
		return 1, #g.items
	end
	return 1, 4
end

function TrainGames.input(g: Play, t: number, v: number)
	TrainGames.advance(g, t)
	if g.over then
		return
	end
	if g.station == "track" then
		g.lane = v
	elseif g.station == "gym" then
		if v == 1 then
			g.pressAt = g.pressAt or t
		elseif g.pressAt then
			local i = g.lifts + 1
			local power = TrainGames.power(g, i, t - g.pressAt)
			local off = math.abs(power - g.gold[i])
			lifted(g, if power > 1 then 0 elseif off <= g.half[i] then 1 elseif off <= g.half[i] + 0.12 then 0.5 else 0)
			if g.lifts >= 5 then
				finish(g, t)
			end
		end
	elseif g.station == "pool" then
		for i = g.nextItem, #g.items do
			local it = g.items[i]
			if it.at - t > STROKE then
				break
			end
			if not it.done and it.side == v and math.abs(it.at - t) <= STROKE then
				it.done = true
				g.got += 1
				g.breath = math.min(1, g.breath + 0.03)
				note(g, "stroke", i)
				return
			end
		end
		g.breath -= 0.08
		note(g, "splash")
		if g.breath <= 0 then
			finish(g, t)
		end
	elseif g.station == "library" then
		if g.runes[g.at + 1] ~= v then
			note(g, "wrong")
			finish(g, t)
			return
		end
		g.at += 1
		if g.at >= g.len then
			g.rounds += 1
			g.len += 1
			g.at = 0
			note(g, "round")
			if g.len > #g.runes then
				finish(g, t)
			end
		end
	elseif g.station == "spring" then
		local it = g.items[v]
		if it and not it.done and it.at <= t and t <= it.at + (it.life :: number) then
			it.done = true
			if it.dark then
				g.hits += 1
				g.streak = 0
				note(g, "dark", v)
			else
				g.got += 1
				g.streak += 1
				g.best = math.max(g.best, g.streak)
				note(g, "pop", v)
			end
		end
	else
		g.shield = v
	end
end

-- 0 to 1.
function TrainGames.score(g: Play): number
	local s = 0
	if g.station == "track" then
		-- half for the stars, half for running the course, a tenth off a rock
		s = 0.5 * g.got / math.max(1, g.total) + 0.5 * math.min(1, g.t / g.length) - 0.1 * g.hits
	elseif g.station == "gym" then
		s = g.got / 5
	elseif g.station == "pool" or g.station == "guard" then
		s = g.got / g.total
	elseif g.station == "library" then
		s = g.rounds / 5
	elseif g.station == "spring" then
		s = 0.7 * g.got / g.total + 0.3 * g.best / g.total - 0.05 * g.hits
	end
	return math.clamp(s, 0, 1)
end

-- The inputs as they travel: "time in hundredths : value", comma separated.
function TrainGames.encode(inputs: { { t: number, v: number } }): string
	local out = {}
	for k, e in inputs do
		out[k] = `{math.floor(e.t * 100 + 0.5)}:{e.v}`
	end
	return table.concat(out, ",")
end

-- The server's replay of a run: the finished game, or nil when the inputs are not ones a screen could have sent
-- (a bad shape, out of order, a value the game has none of, too many).
function TrainGames.replay(station: string, seed: number, sent: string): Play?
	local g = TrainGames.new(station, seed)
	if g == nil then
		return nil
	end
	local lo, hi = TrainGames.range(g)
	local last, n = 0, 0
	if sent ~= "" then
		for _, piece in string.split(sent, ",") do
			local time, value = string.match(piece, "^(%d+):(%d+)$")
			local t, v = tonumber(time), tonumber(value)
			n += 1
			if t == nil or v == nil or n > TrainGames.MAX_INPUTS or v < lo or v > hi or t / 100 < last then
				return nil
			end
			last = t / 100
			TrainGames.input(g, last, v)
		end
	end
	TrainGames.advance(g, g.length)
	return g
end

return TrainGames
