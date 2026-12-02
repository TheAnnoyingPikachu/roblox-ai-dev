--!strict
local T = require("./framework")
local ValleyMap = require("../src/shared/ValleyMap")
local StationConfig = require("../src/shared/StationConfig")

local describe, it, expect = T.describe, T.it, T.expect

-- how far (x, z) is from the group's middle
local function out(x: number, z: number): number
	return math.sqrt(x * x + (z + ValleyMap.OUT) ^ 2)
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

	it("keeps the homestead and every ground level, clear of each other and inside the ranch's third", function()
		for _, p in { { 0, 0 }, { 60, -40 }, { -100, 20 }, { 0, 108 } } do
			expect(math.abs(ValleyMap.height(p[1], p[2])) < 1e-6).toBeTruthy()
		end
		for k, g in ValleyMap.GROUNDS do
			for _, off in { { 0, 0 }, { 88, 0 }, { -62, 62 }, { 0, -90 } } do
				expect(math.abs(ValleyMap.height(g.x + off[1], g.z + off[2]) - g.h) < 1e-6).toBeTruthy()
			end
			-- its levelled round does not reach the homestead's, another ground's or the wall
			expect(math.sqrt(g.x ^ 2 + g.z ^ 2) > ValleyMap.HOME + ValleyMap.PAD).toBeTruthy()
			expect(out(g.x, g.z) + ValleyMap.PAD < ValleyMap.WALL).toBeTruthy()
			for j, other in ValleyMap.GROUNDS do
				if j > k then
					expect(math.sqrt((g.x - other.x) ^ 2 + (g.z - other.z) ^ 2) > 2 * ValleyMap.PAD).toBeTruthy()
				end
			end
			-- nor, with the 46 studs the land takes to come to its height, over the line into a neighbour's third
			for deg = 0, 350, 10 do
				local r = ValleyMap.PAD + 46
				expect(ValleyMap.inside(g.x + math.cos(math.rad(deg)) * r, g.z + math.sin(math.rad(deg)) * r)).toBeTruthy()
			end
		end
	end)

	it("runs a path to every ground, from the homestead or from another ground, with no step in it", function()
		expect(#ValleyMap.EXITS).toBe(2) -- two leave the homestead; the other four start at a ground
		for k, w in ValleyMap.WAYS do
			local g = ValleyMap.GROUNDS[k]
			local last = ValleyMap.height(w.ax, w.az)
			expect(math.abs(last - w.h0) < 1e-6).toBeTruthy()
			for step = 1, 60 do
				local t = step / 60
				local h = ValleyMap.height(w.ax + (w.bx - w.ax) * t, w.az + (w.bz - w.az) * t)
				expect(math.abs(h - last) < 2.5).toBeTruthy() -- a slope a player walks, nowhere a cliff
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

	it("keeps the road to the group's middle, and the green there, level with the homestead", function()
		for z = 0, ValleyMap.OUT + ValleyMap.GREEN - 4, 4 do
			expect(math.abs(ValleyMap.height(0, -z)) < 1e-6).toBeTruthy()
			expect(math.abs(ValleyMap.height(30, -z)) < 1e-6).toBeTruthy() -- and level across the road
		end
		expect(ValleyMap.kind(0, -100, 0, 0.05)).toBe("path")
	end)

	it(
		"meets its neighbours' land with no step: the same height either side of the line between two ranches",
		function()
			-- a point on that line is as far to this ranch's right as to its neighbour's left
			for r = 4, ValleyMap.HALF - 4, 12 do
				local x, z = r * math.sin(math.rad(60)), r * math.cos(math.rad(60)) - ValleyMap.OUT
				expect(math.abs(ValleyMap.height(x, z) - ValleyMap.height(-x, z)) < 1e-6).toBeTruthy()
				expect(ValleyMap.kind(x, z, 0, 0) == ValleyMap.kind(-x, z, 0, 0)).toBeTruthy()
			end
		end
	)

	it("closes the valley: peaks at its rim all round, the land outside's level at its edge", function()
		for deg = -58, 58, 4 do
			local sx, sz = math.sin(math.rad(deg)), math.cos(math.rad(deg))
			local best = -math.huge
			for r = ValleyMap.WALL - 20, ValleyMap.HALF - 60, 8 do
				best = math.max(best, ValleyMap.height(sx * r, sz * r - ValleyMap.OUT))
			end
			expect(best > 100).toBeTruthy()
			local r = ValleyMap.HALF - 2
			expect(math.abs(ValleyMap.height(sx * r, sz * r - ValleyMap.OUT) + 22) < 1e-6).toBeTruthy()
		end
	end)

	it("stands every kopje clear of the homestead, every ground and every path, in the ranch's own third", function()
		for _, k in ValleyMap.KOPJES do
			if k ~= ValleyMap.KOPJES[1] then -- (the first stands on the den's hill, by the homestead on purpose)
				expect(math.sqrt(k.x ^ 2 + k.z ^ 2) - k.r > ValleyMap.HOME + 20).toBeTruthy()
			end
			for _, g in ValleyMap.GROUNDS do
				expect(math.sqrt((k.x - g.x) ^ 2 + (k.z - g.z) ^ 2) - k.r > ValleyMap.PAD + 6).toBeTruthy()
			end
			for _, w in ValleyMap.WAYS do
				local dx, dz = w.bx - w.sx, w.bz - w.sz
				local t = math.clamp(((k.x - w.sx) * dx + (k.z - w.sz) * dz) / (dx * dx + dz * dz), 0, 1)
				expect(math.sqrt((k.x - w.sx - dx * t) ^ 2 + (k.z - w.sz - dz * t) ^ 2) - k.r > 12).toBeTruthy()
			end
			expect(ValleyMap.inside(k.x, k.z)).toBeTruthy()
			expect(ValleyMap.kopje(k.x, k.z) < 0).toBeTruthy()
		end
		expect(ValleyMap.kind(400, 300, 0, 0)).toBe("dry") -- the savanna is golden
		expect(ValleyMap.kind(-70, -30, 0, 0)).toBe("grass") -- but green round the homestead
	end)

	it("has a tarn by the pool, and water in the brook above the spring", function()
		local lake = 0
		for x = -400, 0, 8 do
			for z = 200, 560, 8 do
				if ValleyMap.water(x, z, ValleyMap.height(x, z)) == ValleyMap.LAKE then
					lake += 1
				end
			end
		end
		expect(lake > 12).toBeTruthy() -- 8-stud squares: over 750 square studs of water
		local x, z = -123, 602 -- half way down the brook's first stretch
		expect(ValleyMap.stream(x, z) < 2).toBeTruthy()
		local h = ValleyMap.height(x, z)
		expect(ValleyMap.water(x, z, h) == h + 1.3).toBeTruthy()
		expect(ValleyMap.kind(112, 210, 0, 0)).toBe("track")
	end)
end)
