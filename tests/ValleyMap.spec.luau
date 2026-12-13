--!strict
local T = require("./framework")
local ValleyMap = require("../src/shared/ValleyMap")
local StationConfig = require("../src/shared/StationConfig")

local describe, it, expect = T.describe, T.it, T.expect

local function dist(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

-- every levelled round: the homestead's, each ground's and each landmark's ({ x, z, radius, height })
local function rounds(): { { number } }
	local out = { { 0, 0, ValleyMap.HOME, 0 } }
	for _, g in ValleyMap.GROUNDS do
		table.insert(out, { g.x, g.z, ValleyMap.PAD, g.h })
	end
	for _, l in ValleyMap.LANDMARKS do
		table.insert(out, { l.x, l.z, l.top, l.h })
	end
	return out
end

describe("ValleyMap", function()
	it("has a ground for every station, in the stations' order, and every height on whole voxels", function()
		expect(#ValleyMap.GROUNDS).toBe(#StationConfig.STATIONS)
		for k, st in StationConfig.STATIONS do
			local g = ValleyMap.GROUNDS[k]
			expect(g.id).toBe(st.id)
			expect(g.h % 4).toBe(0) -- terrain stands exactly level only on a voxel's edge
		end
		for _, l in ValleyMap.LANDMARKS do
			expect(l.h % 4).toBe(0)
		end
		for _, id in { "windmill", "lodge", "war", "den", "spare" } do
			expect(ValleyMap.landmark(id).id).toBe(id)
		end
	end)

	it("keeps the homestead, every ground and every landmark level, apart, dry and inside the wall", function()
		for _, p in { { 0, 0 }, { 60, -40 }, { -100, 20 }, { 0, 108 } } do
			expect(math.abs(ValleyMap.height(p[1], p[2])) < 1e-6).toBeTruthy()
		end
		local all = rounds()
		for i, round in all do
			for a = 0, 330, 30 do
				for _, f in { 0, 0.5, 0.97 } do
					local x = round[1] + math.cos(math.rad(a)) * round[3] * f
					local z = round[2] + math.sin(math.rad(a)) * round[3] * f
					local h = ValleyMap.height(x, z)
					expect(math.abs(h - round[4]) < 1e-6).toBeTruthy()
					expect(ValleyMap.water(x, z, h)).toBeNil()
				end
			end
			expect(dist(round[1], round[2], ValleyMap.MID.x, ValleyMap.MID.z) + round[3] < ValleyMap.WALL).toBeTruthy()
			-- no two closer than the 46 studs each takes to bring the land to its height
			for j, other in all do
				if j > i then
					expect(dist(round[1], round[2], other[1], other[2]) - round[3] - other[3] > 92).toBeTruthy()
				end
			end
		end
		-- the grounds out on the map, past the ring of dunes
		for _, g in ValleyMap.GROUNDS do
			expect(dist(g.x, g.z, 0, 0) - ValleyMap.PAD > ValleyMap.GATES).toBeTruthy()
		end
		expect(ValleyMap.inside(0, -ValleyMap.OUT)).toBeTruthy() -- the teleporter is inside
	end)

	it("runs a path from the ring road to every ground and landmark, with no step in it", function()
		-- two ways leave the homestead for the ring road, the ways Ranch.luau keeps its buildings clear of
		expect(#ValleyMap.EXITS).toBe(2)
		expect(math.abs(ValleyMap.EXITS[1] - 62) < 0.5).toBeTruthy()
		expect(math.abs(ValleyMap.EXITS[2] - 110) < 0.5).toBeTruthy()
		for _, deg in ValleyMap.EXITS do
			for r = ValleyMap.RING, ValleyMap.ROAD, 5 do
				local x, z = math.cos(math.rad(deg)) * r, math.sin(math.rad(deg)) * r
				expect(math.abs(ValleyMap.height(x, z)) < 1e-6).toBeTruthy()
			end
		end
		expect(#ValleyMap.WAYS).toBe(#ValleyMap.GROUNDS)
		expect(#ValleyMap.LINKS).toBe(#ValleyMap.LANDMARKS)
		local paths = {}
		for k, w in ValleyMap.WAYS do
			table.insert(paths, { w, ValleyMap.GROUNDS[k].h, ValleyMap.GROUNDS[k].id })
		end
		for k, w in ValleyMap.LINKS do
			table.insert(paths, { w, ValleyMap.LANDMARKS[k].h, ValleyMap.LANDMARKS[k].id })
		end
		for _, p in paths do
			local w, goal, id = p[1] :: ValleyMap.Way, p[2] :: number, p[3] :: string
			-- it starts on the ring road and runs level with the homestead to where it starts to climb
			expect(math.abs(dist(w.sx, w.sz, 0, 0) - ValleyMap.ROAD) < 10).toBeTruthy()
			for step = 0, 10 do
				local t = step / 10
				local h = ValleyMap.height(w.sx + (w.ax - w.sx) * t, w.sz + (w.az - w.sz) * t)
				expect(math.abs(h) < 1e-3).toBeTruthy() -- (the blends leave millionths)
			end
			local last = ValleyMap.height(w.ax, w.az)
			for step = 1, 80 do
				local t = step / 80
				local x, z = w.ax + (w.bx - w.ax) * t, w.az + (w.bz - w.az) * t
				local h = ValleyMap.height(x, z)
				local run = dist(w.ax, w.az, w.bx, w.bz) / 80
				expect(math.abs(h - last) / run < 0.6).toBeTruthy() -- a slope a player walks up (31 degrees), nowhere a cliff
				expect(ValleyMap.water(x, z, h)).toBeNil() -- and never through water
				last = h
			end
			expect(math.abs(last - goal) < 1e-6).toBeTruthy()
			-- and it crosses no other ground's levelled round
			for _, g in ValleyMap.GROUNDS do
				if g.id ~= id then
					for step = 0, 40 do
						local t = step / 40
						local x, z = w.sx + (w.bx - w.sx) * t, w.sz + (w.bz - w.sz) * t
						expect(dist(x, z, g.x, g.z) > ValleyMap.PAD).toBeTruthy()
					end
				end
			end
		end
	end)

	it("raises a knoll over the Titan's Den with room in it for the den's hall, level before its gate", function()
		local den = ValleyMap.DEN
		local ux, uz = math.cos(math.rad(den.deg)), math.sin(math.rad(den.deg))
		local function at(along: number, across: number): number
			return ValleyMap.height(ux * along - uz * across, uz * along + ux * across)
		end
		for _, across in { -den.half - 4, 0, den.half + 4 } do
			expect(math.abs(at(den.face - 2, across)) < 1e-6).toBeTruthy() -- level where its front stands
		end
		for along = den.face + 8, den.back, 4 do -- over the hall the land is well above its ceiling
			for _, across in { -den.half, -8, 0, 8, den.half } do
				expect(at(along, across) >= den.tall + 5).toBeTruthy()
			end
		end
		expect(den.face > ValleyMap.GATES).toBeTruthy() -- out on the map, at the end of its path
		local link = ValleyMap.LINKS[table.find(ValleyMap.LANDMARKS, ValleyMap.landmark("den")) :: number]
		expect(math.abs(dist(link.bx, link.bz, 0, 0) - den.face) < 8).toBeTruthy()
	end)

	it("keeps the road to the teleporter, and the green there, level with the homestead", function()
		for z = 0, ValleyMap.OUT + ValleyMap.GREEN - 4, 4 do
			expect(math.abs(ValleyMap.height(0, -z)) < 1e-6).toBeTruthy()
			expect(math.abs(ValleyMap.height(30, -z)) < 1e-6).toBeTruthy() -- and level across the road
		end
		expect(ValleyMap.kind(0, -100, 0, 0.05)).toBe("path")
	end)

	it("closes the map with mountains all round, the land outside's level at its edge", function()
		for deg = 0, 355, 5 do
			local sx, sz = math.cos(math.rad(deg)), math.sin(math.rad(deg))
			local best = -math.huge
			for r = ValleyMap.WALL, ValleyMap.HALF - 80, 8 do
				best = math.max(best, ValleyMap.height(ValleyMap.MID.x + sx * r, ValleyMap.MID.z + sz * r))
			end
			expect(best > 200).toBeTruthy()
			local r = ValleyMap.HALF - 2
			expect(math.abs(ValleyMap.height(ValleyMap.MID.x + sx * r, ValleyMap.MID.z + sz * r) + 22) < 1e-6).toBeTruthy()
		end
		expect(ValleyMap.inside(ValleyMap.MID.x, ValleyMap.MID.z + ValleyMap.WALL + 4)).toBeFalsy()
		-- the ring of dunes between the oasis and the valleys, cut where a path crosses it
		local tops = 0
		for deg = 0, 355, 5 do
			local x, z = math.cos(math.rad(deg)) * ValleyMap.GATES, math.sin(math.rad(deg)) * ValleyMap.GATES
			if ValleyMap.height(x, z) > 25 then
				tops += 1
			end
		end
		expect(tops > 36).toBeTruthy()
	end)

	it("stands the Fishing Hole on a level bank of the pond, its jetty out over deep water", function()
		local f = ValleyMap.FISH
		-- the building's own frame: y out over the pond (towards its middle), x across
		local uy = { (ValleyMap.POND.x - f.x) / 84, (ValleyMap.POND.z - f.z) / 84 }
		local ux = { uy[2], -uy[1] }
		local function at(x: number, y: number): (number, number)
			return f.x + ux[1] * x + uy[1] * y, f.z + ux[2] * x + uy[2] * y
		end
		for x = -16, 16, 4 do -- where its huts and its jetty's foot stand: level with the homestead, and dry
			for y = -8, 4, 4 do
				local px, pz = at(x, y)
				local h = ValleyMap.height(px, pz)
				expect(math.abs(h) < 1e-6).toBeTruthy()
				expect(ValleyMap.water(px, pz, h)).toBeNil()
			end
		end
		for y = 12, 46, 2 do -- the jetty, and where a line lands beyond its end: water, deep from a few studs out
			local px, pz = at(0, y)
			local h = ValleyMap.height(px, pz)
			expect(ValleyMap.water(px, pz, h)).toBe(ValleyMap.POND.water)
			if y >= 16 then
				expect(h < ValleyMap.POND.water - 6).toBeTruthy()
			end
		end
		expect(f.r - f.pad > ValleyMap.ROAD).toBeTruthy() -- beyond the ring road, its path from there
		expect(
			ValleyMap.kind(
				(ValleyMap.FISHWAY.sx + ValleyMap.FISHWAY.bx) / 2,
				(ValleyMap.FISHWAY.sz + ValleyMap.FISHWAY.bz) / 2,
				0,
				0
			)
		).toBe("path")
	end)

	it("stands the Fossil Dig's camp on level open sand outside the gate (decision 0180)", function()
		local d = ValleyMap.DIG
		for r = 0, d.r, 4 do
			for a = 0, 345, 15 do
				local x, z = d.x + math.cos(math.rad(a)) * r, d.z + math.sin(math.rad(a)) * r
				local h = ValleyMap.height(x, z)
				expect(math.abs(h) < 0.5).toBe(true)
				expect(ValleyMap.kind(x, z, h, 0)).toBe("sand")
			end
		end
	end)

	it("has the pond and the lagoon, and each valley its own ground", function()
		local function wet(x0: number, z0: number, r: number): number
			local n = 0
			for x = x0 - r, x0 + r, 8 do
				for z = z0 - r, z0 + r, 8 do
					if ValleyMap.water(x, z, ValleyMap.height(x, z)) ~= nil then
						n += 1
					end
				end
			end
			return n
		end
		expect(wet(ValleyMap.POND.x, ValleyMap.POND.z, ValleyMap.POND.rim) > 120).toBeTruthy() -- 8-stud squares
		local lagoon = ValleyMap.LAGOON
		expect(wet(lagoon.x, lagoon.z, lagoon.rim) > 120).toBeTruthy()
		expect(ValleyMap.water(0, 0, ValleyMap.height(0, 0))).toBeNil()
		expect(ValleyMap.kind(-70, -30, 0, 0)).toBe("grass") -- round the homestead
		local function kindAt(x: number, z: number): string
			return ValleyMap.kind(x, z, ValleyMap.height(x, z), 0)
		end
		local function ground(id: string): ValleyMap.Ground
			for _, g in ValleyMap.GROUNDS do
				if g.id == id then
					return g
				end
			end
			error(id)
		end
		for _, g in ValleyMap.GROUNDS do
			expect(kindAt(g.x, g.z)).toBe(g.id)
		end
		local function beside(id: string, by: number): string -- off to the side of a ground, clear of its path
			local g = ground(id)
			local a = math.rad(g.deg + 90)
			return kindAt(g.x + math.cos(a) * by, g.z + math.sin(a) * by)
		end
		expect(beside("track", 120)).toBe("salt")
		expect(beside("gym", 130)).toBe("redrock")
		expect(beside("spring", 110)).toBe("terrace")
		local peak = kindAt(ValleyMap.PEAK.x, ValleyMap.PEAK.z)
		expect(peak == "crystal" or peak == "snow").toBeTruthy()
	end)
end)
