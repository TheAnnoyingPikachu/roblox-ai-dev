--!strict
local T = require("./framework")
local ValleyMap = require("../src/shared/ValleyMap")
local StationConfig = require("../src/shared/StationConfig")

local describe, it, expect = T.describe, T.it, T.expect

-- how far (x, z) is from the middle of the oasis, and from its lake's
local function out(x: number, z: number): number
	return math.sqrt((x - ValleyMap.MID.x) ^ 2 + (z - ValleyMap.MID.z) ^ 2)
end
local function lake(x: number, z: number): number
	return math.sqrt((x - ValleyMap.POND.x) ^ 2 + (z - ValleyMap.POND.z) ^ 2)
end

describe("ValleyMap", function()
	it("has a ground for every station, in the stations' order, on whole voxels", function()
		expect(#ValleyMap.GROUNDS).toBe(#StationConfig.STATIONS)
		for k, st in StationConfig.STATIONS do
			local g = ValleyMap.GROUNDS[k]
			expect(g.id).toBe(st.id)
			expect(g.h % 4).toBe(0) -- terrain stands exactly level only on a voxel's edge
		end
	end)

	it("keeps the homestead and every ground level, clear of each other, the lake and the dunes", function()
		for _, p in { { 0, 0 }, { 60, -40 }, { -100, 20 }, { 0, 108 } } do
			expect(math.abs(ValleyMap.height(p[1], p[2])) < 1e-6).toBeTruthy()
		end
		for k, g in ValleyMap.GROUNDS do
			for _, off in { { 0, 0 }, { 88, 0 }, { -62, 62 }, { 0, -90 } } do
				expect(math.abs(ValleyMap.height(g.x + off[1], g.z + off[2]) - g.h) < 1e-6).toBeTruthy()
			end
			-- its levelled round (and the 46 studs the land takes to come to its height) does not reach the
			-- homestead's, another ground's, the lake's hollow or the foot of the dunes
			expect(math.sqrt(g.x ^ 2 + g.z ^ 2) > ValleyMap.HOME + ValleyMap.PAD).toBeTruthy()
			expect(lake(g.x, g.z) > ValleyMap.POND.rim + ValleyMap.PAD + 46).toBeTruthy()
			expect(out(g.x, g.z) + ValleyMap.PAD + 46 < ValleyMap.DUNES).toBeTruthy()
			for j, other in ValleyMap.GROUNDS do
				if j > k then
					expect(math.sqrt((g.x - other.x) ^ 2 + (g.z - other.z) ^ 2) > 2 * ValleyMap.PAD).toBeTruthy()
				end
			end
		end
		expect(out(0, -ValleyMap.OUT) + ValleyMap.GREEN < ValleyMap.WALL).toBeTruthy() -- the teleporter is inside
	end)

	it("runs a path to every ground, from the homestead or from another ground, with no step in it", function()
		-- two leave the homestead, the ways Ranch.luau keeps its buildings clear of; the other four start at a ground
		expect(#ValleyMap.EXITS).toBe(2)
		expect(math.abs(ValleyMap.EXITS[1] - 62) < 0.5).toBeTruthy()
		expect(math.abs(ValleyMap.EXITS[2] - 110) < 0.5).toBeTruthy()
		for k, w in ValleyMap.WAYS do
			local g = ValleyMap.GROUNDS[k]
			local last = ValleyMap.height(w.ax, w.az)
			expect(math.abs(last - w.h0) < 1e-6).toBeTruthy()
			for step = 1, 60 do
				local t = step / 60
				local x, z = w.ax + (w.bx - w.ax) * t, w.az + (w.bz - w.az) * t
				local h = ValleyMap.height(x, z)
				expect(math.abs(h - last) < 2.5).toBeTruthy() -- a slope a player walks, nowhere a cliff
				expect(ValleyMap.water(x, z, h)).toBeNil() -- and never through the lake
				last = h
			end
			expect(math.abs(last - g.h) < 1e-6).toBeTruthy()
			-- and it crosses no other ground's levelled round
			for j, other in ValleyMap.GROUNDS do
				if j ~= k and other.id ~= g.from then
					for step = 0, 40 do
						local t = step / 40
						local x, z = w.sx + (w.bx - w.sx) * t, w.sz + (w.bz - w.sz) * t
						expect(math.sqrt((x - other.x) ^ 2 + (z - other.z) ^ 2) > ValleyMap.PAD).toBeTruthy()
					end
				end
			end
		end
	end)

	it("raises a hill behind the Titan's Den with room in it for the den's hall, level before its gate", function()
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
		expect(den.face > ValleyMap.HOME).toBeTruthy() -- and the hall is outside the homestead's level round
	end)

	it("keeps the road to the teleporter, and the green there, level with the homestead", function()
		for z = 0, ValleyMap.OUT + ValleyMap.GREEN - 4, 4 do
			expect(math.abs(ValleyMap.height(0, -z)) < 1e-6).toBeTruthy()
			expect(math.abs(ValleyMap.height(30, -z)) < 1e-6).toBeTruthy() -- and level across the road
		end
		expect(ValleyMap.kind(0, -100, 0, 0.05)).toBe("path")
	end)

	it("closes the oasis with dunes all round, the land outside's level at its edge", function()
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
		expect(ValleyMap.inside(0, -ValleyMap.OUT)).toBeTruthy()
		expect(ValleyMap.inside(ValleyMap.MID.x, ValleyMap.MID.z + ValleyMap.WALL + 4)).toBeFalsy()
	end)

	it("has a lake in the middle, green round it and the homestead, and sand everywhere else", function()
		local wet = 0
		for x = -200, 240, 8 do
			for z = 360, 760, 8 do
				if ValleyMap.water(x, z, ValleyMap.height(x, z)) == ValleyMap.LAKE then
					wet += 1
				end
			end
		end
		expect(wet > 500).toBeTruthy() -- 8-stud squares: over 32,000 square studs of water
		expect(ValleyMap.water(0, 0, ValleyMap.height(0, 0))).toBeNil()
		expect(ValleyMap.kind(ValleyMap.POND.x + 150, ValleyMap.POND.z, 0, 0)).toBe("grass") -- by the lake
		expect(ValleyMap.kind(-70, -30, 0, 0)).toBe("grass") -- round the homestead
		expect(ValleyMap.kind(500, 0, 0, 0)).toBe("sand")
		expect(ValleyMap.kind(500, 0, 30, 0.8)).toBe("dune")
		expect(ValleyMap.kind(150, 283, 0, 0)).toBe("track")
	end)
end)
