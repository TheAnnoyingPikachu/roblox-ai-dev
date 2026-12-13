--!strict
local T = require("./framework")
local TrainGames = require("../src/shared/TrainGames")
local StationConfig = require("../src/shared/StationConfig")
local StationProgress = require("../src/shared/StationProgress")

local describe, it, expect = T.describe, T.it, T.expect

local NOW = 1794787200

type Input = { t: number, v: number }

-- The inputs of a player who never misses, worked out from the course.
local function perfect(station: string, seed: number): { Input }
	local g = TrainGames.new(station, seed) :: TrainGames.Play
	local out: { Input } = {}
	local function put(t: number, v: number)
		table.insert(out, { t = math.floor(t * 100 + 0.5) / 100, v = v })
	end
	if station == "track" then
		-- before each row, move to the lane with the star, else one with no rock
		local rows: { number }, at: { [number]: { [number]: boolean } } = {}, {}
		for _, item in g.items do
			if at[item.at] == nil then
				at[item.at] = {}
				table.insert(rows, item.at)
			end
			at[item.at][item.lane :: number] = item.rock
		end
		local last = 0
		for _, row in rows do
			local lane = 0
			for l = 1, 3 do
				if at[row][l] == false or (lane == 0 and at[row][l] == nil) then
					lane = l
				end
			end
			put(last, lane)
			last = row + 0.01
		end
	elseif station == "gym" then
		local t = 0
		for i = 1, 5 do
			put(t, 1)
			put(t + g.gold[i] * g.fill[i], 0)
			t += 3
		end
	elseif station == "pool" then
		for _, item in g.items do
			put(item.at, item.side :: number)
		end
	elseif station == "library" then
		local t = 0
		for len = 3, 7 do
			for k = 1, len do
				t += 1
				put(t, g.runes[k])
			end
		end
	elseif station == "spring" then
		for i, item in g.items do
			if not item.dark then
				put(item.at + 0.1, i)
			end
		end
	else
		local last = 0
		for _, item in g.items do
			put(last, item.side :: number)
			last = item.at + 0.01
		end
	end
	return out
end

local function run(station: string, seed: number, inputs: { Input }): number
	local g = TrainGames.replay(station, seed, TrainGames.encode(inputs))
	assert(g, "replay refused")
	expect(g.over).toBeTruthy()
	return TrainGames.score(g)
end

describe("TrainGames (decision 0180)", function()
	it("has a game for every training ground", function()
		for _, st in StationConfig.STATIONS do
			expect(TrainGames.GAMES[st.id]).toBeTruthy()
			expect(TrainGames.new(st.id, 1)).toBeTruthy()
		end
	end)

	it("gives a perfect run a Perfect on every course, and nothing for doing nothing", function()
		for _, st in StationConfig.STATIONS do
			for seed = 1, 40 do
				local score = run(st.id, seed, perfect(st.id, seed))
				expect(TrainGames.grade(score).cut).toBe(300)
				expect(TrainGames.grade(run(st.id, seed, {})).cut).toBe(0)
			end
		end
	end)

	-- the server replays a whole course at once; the screen steps it frame by frame and stops where it ends
	it("dates a run that ends early when it ended, not at the course's end", function()
		for _, case in { { "pool", "" }, { "gym", "100:1,400:1,700:1,1000:1,1300:1" }, { "guard", "" } } do
			local station, sent = case[1], case[2]
			local replayed = TrainGames.replay(station, 7, sent) :: TrainGames.Play
			local live = TrainGames.new(station, 7) :: TrainGames.Play
			local presses = if sent == "" then {} else { 1, 4, 7, 10, 13 }
			for frame = 1, math.floor(live.length * 60) do
				local t = frame / 60
				if presses[1] and t >= presses[1] then
					TrainGames.input(live, table.remove(presses, 1) :: number, 1)
				end
				TrainGames.advance(live, t)
			end
			expect(live.endedAt < live.length).toBeTruthy()
			expect(math.abs(replayed.endedAt - live.endedAt) < 0.05).toBeTruthy()
		end
	end)

	it("always leaves the track a lane with no rock", function()
		for seed = 1, 100 do
			local rocks: { [number]: number } = {}
			for _, item in (TrainGames.new("track", seed) :: TrainGames.Play).items do
				if item.rock then
					rocks[item.at] = (rocks[item.at] or 0) + 1
					expect(rocks[item.at] < 3).toBeTruthy()
				end
			end
		end
	end)

	it("refuses inputs no screen could have sent", function()
		for _, sent in { "nonsense", "100:9", "100:0", "200:1,100:2", "100:1,", string.rep("1:1,", 400) .. "1:1" } do
			expect(TrainGames.replay("track", 1, sent)).toBeNil()
		end
		expect(TrainGames.replay("nowhere", 1, "")).toBeNil()
		expect(TrainGames.replay("track", 1, "100:1,100:3")).toBeTruthy()
	end)

	it("takes the time off the animal training there once an hour", function()
		local p = StationProgress.defaults(0)
		p.animals = { { id = 1, s = "lion", at = "gym", since = NOW } :: any }
		local _, ok, code = StationProgress.play(p, "pool", 300, NOW)
		expect(ok).toBe(false)
		expect(code).toBe("not_training")
		local _, _, _, cut = StationProgress.play(p, "gym", 300, NOW)
		expect(cut).toBe(300)
		expect(p.animals[1].since).toBe(NOW - 300)
		local _, again, _, none = StationProgress.play(p, "gym", 300, NOW + 3599)
		expect(again).toBe(true)
		expect(none).toBe(0)
		local _, _, _, next = StationProgress.play(p, "gym", 150, NOW + 3600)
		expect(next).toBe(150)
		-- a run that earns nothing does not start the hour
		local q = StationProgress.defaults(0)
		q.animals = { { id = 1, s = "lion", at = "gym", since = NOW } :: any }
		StationProgress.play(q, "gym", 0, NOW)
		expect(q.played.gym).toBeNil()
	end)
end)
