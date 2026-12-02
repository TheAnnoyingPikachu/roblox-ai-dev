--!strict
-- The shape of a ranch's land (decisions 0070, 0140 and 0142). Three ranches share one valley: their homesteads stand
-- close round the group's middle, where the teleporter is, and each ranch's six training grounds fan out into
-- the peaks behind it. Two grounds are reached from the homestead; the others from a ground before them, so a
-- path never has to cross one. Pure: no Roblox API (its noise is Luau's own), so the layout is tested by Lune.
-- The world writes its terrain from `height` and `water` (src/stations/Valley.luau).
--
-- Everything is in a ranch's own plan: `x` to its right and `z` away from the group's middle (the middle is at
-- (0, -OUT)), in studs from the homestead's middle; heights are above the homestead's ground, which is also the
-- middle's. A ranch's plan holds for its third of the valley (`inside`): the land is the same either side of the
-- line between two ranches, so the three thirds meet with no step.
--
-- The look is the Kopje Ranch (decision 0142): a golden savanna ("dry") with green only round the homestead and the
-- water, granite kopjes (piles of boulders, `KOPJES`) standing between the grounds, and a rim of rounded granite
-- domes in place of snowy peaks.

local ValleyMap = {}

ValleyMap.OUT = 160 -- the group's middle to each homestead's middle
ValleyMap.WALL = 730 -- no one walks further from the group's middle than this
ValleyMap.HALF = 920 -- the valley is written this far each way from the group's middle
ValleyMap.HOME = 112 -- the radius levelled for the homestead
ValleyMap.PAD = 92 -- and for each training ground (its models are up to 175 studs long)
ValleyMap.RING = 45 -- the outside of the ring path round the homestead's meadow: every way out starts on it
ValleyMap.GREEN = 44 -- the radius levelled at the group's middle, for the teleporter
-- The Titan's Den is dug into a hill against the homestead's edge (decision 0075). `deg`: the line it
-- lies on, out from the homestead's middle; `face` to `back`: how far out along that line its hall
-- runs; `half`: half the hall's width; `tall`: the hall's height; `top`: the hill's height over it.
ValleyMap.DEN = { deg = 150, face = 116, back = 148, half = 17.5, tall = 21.5, top = 28 }
ValleyMap.LAKE = -12 -- the top of the lake's water, beside the pool's beach
ValleyMap.HUB = 0 -- the group's middle is level with the homesteads
local TARN = { x = -215, z = 322, r = 40 } -- the tarn: its middle and the radius of its water

-- `sx`, `sz`: where its path starts. `fx`, `fz`: the middle of what its path comes from (the homestead, or the
-- ground named by `from`).
export type Ground = {
	id: string,
	x: number,
	z: number,
	h: number,
	from: string?,
	sx: number,
	sz: number,
	fx: number,
	fz: number,
}
-- The training grounds, in StationConfig.STATIONS' order. Heights are whole voxels (4 studs), so the
-- terrain stands exactly level there. Packed close (decision 0140, the squashed plan). The gym and the guard yard mirror each other across the ranch's
-- middle line, at one height: what a neighbour has across the line between two ranches is then the same.
ValleyMap.GROUNDS = {
	{ id = "track", x = 112, z = 210, h = 0, sx = 0, sz = 0, fx = 0, fz = 0 }, -- near, right of the middle line
	{ id = "gym", x = -314, z = 189, h = 4, from = "pool", sx = 0, sz = 0, fx = 0, fz = 0 }, -- out on the left flank
	{ id = "pool", x = -81, z = 224, h = -8, sx = 0, sz = 0, fx = 0, fz = 0 }, -- near, left: the beach on the watering hole
	{ id = "library", x = 97, z = 440, h = 8, from = "track", sx = 0, sz = 0, fx = 0, fz = 0 }, -- behind the heart kopje
	{ id = "spring", x = -97, z = 440, h = 4, from = "pool", sx = 0, sz = 0, fx = 0, fz = 0 }, -- under the waterfall
	{ id = "guard", x = 314, z = 189, h = 4, from = "track", sx = 0, sz = 0, fx = 0, fz = 0 }, -- out on the right flank
} :: { Ground }
-- The ways out of the homestead (degrees: 0 is to its right, 90 away from the group's middle).
ValleyMap.EXITS = {} :: { number }
-- The waterfall comes down behind the spring from this way (a unit vector).
ValleyMap.FALL = { x = -0.16, z = 0.987 } -- (straight out from the group's middle: down the face of a granite dome)
-- The kopjes: piles of granite boulders { x, z, r } (r: how far the pile reaches from its middle), standing in the
-- gaps between the grounds, clear of every ground, path and the homestead (a spec checks). The first stands on the
-- Titan's Den's hill, as the lookout rock the den is dug under.
ValleyMap.KOPJES = {
	{ x = -128, z = 74, r = 30 }, -- the lookout rock, over the den
	{ x = 8, z = 330, r = 32 }, -- the heart kopje, between the four inner grounds
	{ x = -236, z = 34, r = 32 }, -- the left flank, by the line to the next ranch
	{ x = 236, z = 34, r = 32 }, -- the right flank
	{ x = -300, z = 400, r = 38 }, -- back left, beyond the watering hole
	{ x = 300, z = 400, r = 38 }, -- back right
	{ x = 0, z = 560, r = 40 }, -- at the foot of the domes
	{ x = 180, z = 80, r = 14 }, -- small ones
	{ x = 210, z = 300, r = 18 },
}

local function ground(id: string): Ground
	for _, g in ValleyMap.GROUNDS do
		if g.id == id then
			return g
		end
	end
	error(`no ground {id}`)
end

export type Way = { sx: number, sz: number, ax: number, az: number, bx: number, bz: number, h0: number, h1: number }
-- The paths, one a ground in the grounds' order: straight from where it starts (s) to the ground's edge (b). One
-- from the homestead starts on its ring path and is level as far as the homestead's edge (a), then slopes to
-- the ground's height. One from another ground starts at that ground's edge (s and a are the same) and slopes
-- from its height.
local ways: { Way } = {}
for _, g in ValleyMap.GROUNDS do
	local parent = if g.from then ground(g.from) else nil
	g.fx, g.fz = if parent then parent.x else 0, if parent then parent.z else 0
	local dx, dz = g.x - g.fx, g.z - g.fz
	local d = math.sqrt(dx * dx + dz * dz)
	local ux, uz = dx / d, dz / d
	local b = d - (ValleyMap.PAD - 6)
	if parent then
		local a = ValleyMap.PAD - 6
		g.sx, g.sz = g.fx + ux * a, g.fz + uz * a
		table.insert(ways, {
			sx = g.sx,
			sz = g.sz,
			ax = g.sx,
			az = g.sz,
			bx = g.fx + ux * b,
			bz = g.fz + uz * b,
			h0 = parent.h,
			h1 = g.h,
		})
	else
		g.sx, g.sz = ux * ValleyMap.RING, uz * ValleyMap.RING
		table.insert(ValleyMap.EXITS, (math.deg(math.atan2(uz, ux)) + 360) % 360)
		table.insert(ways, {
			sx = g.sx,
			sz = g.sz,
			ax = ux * (ValleyMap.HOME - 6),
			az = uz * (ValleyMap.HOME - 6),
			bx = ux * b,
			bz = uz * b,
			h0 = 0,
			h1 = g.h,
		})
	end
end
ValleyMap.WAYS = ways

-- The river: down the waterfall into the spring's basin, out of it over cascades, into the lake by the beach.
ValleyMap.STREAM = { { -127, 628 }, { -119, 576 }, { -111, 527 }, { -185, 415 }, { -207, 368 } }
local CASCADE = 0.75 -- how far along the river it leaves the spring's basin

local DEN_X, DEN_Z = math.cos(math.rad(ValleyMap.DEN.deg)), math.sin(math.rad(ValleyMap.DEN.deg))
local SIN60, COS60 = math.sin(math.rad(60)), math.cos(math.rad(60))

local function smooth(a: number, b: number, v: number): number
	local t = math.clamp((v - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function ridge(x: number, z: number, f: number): number
	return 1 - math.min(1, math.abs(math.noise(x * f, z * f, 3.7)) * 1.6)
end

-- (distance from (x, z) to the segment a to b, how far along it the nearest point is: 0 to 1)
local function near(x: number, z: number, ax: number, az: number, bx: number, bz: number): (number, number)
	local dx, dz = bx - ax, bz - az
	local t = math.clamp(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0, 1)
	return math.sqrt((x - ax - dx * t) ^ 2 + (z - az - dz * t) ^ 2), t
end

-- (distance from (x, z) to the brook, how far along the whole of it the nearest point is: 0 to 1)
function ValleyMap.stream(x: number, z: number): (number, number)
	local best, at = math.huge, 0
	local line = ValleyMap.STREAM
	for i = 1, #line - 1 do
		local d, t = near(x, z, line[i][1], line[i][2], line[i + 1][1], line[i + 1][2])
		if d < best then
			best, at = d, (i - 1 + t) / (#line - 1)
		end
	end
	return best, at
end

-- How far (x, z) is from the group's middle, and from the nearer of the two lines that part this ranch's third
-- of the valley from its neighbours' (below zero: over the line, in a neighbour's third).
local function third(x: number, z: number): (number, number)
	local gz = z + ValleyMap.OUT
	return math.sqrt(x * x + gz * gz), gz * SIN60 - math.abs(x) * COS60
end

-- How far (x, z) is outside the nearest kopje's reach (below zero: under its boulders).
function ValleyMap.kopje(x: number, z: number): number
	local best = math.huge
	for _, k in ValleyMap.KOPJES do
		best = math.min(best, math.sqrt((x - k.x) ^ 2 + (z - k.z) ^ 2) - k.r)
	end
	return best
end

-- Whether (x, z) is in this ranch's third of the valley, where its plan holds.
function ValleyMap.inside(x: number, z: number): boolean
	local r, edge = third(x, z)
	return edge >= 0 and r < ValleyMap.HALF
end

-- The land's height at (x, z).
function ValleyMap.height(x: number, z: number): number
	local r, edge = third(x, z)
	edge = math.max(0, edge)
	-- a savanna that rises gently to the rim, a low ridge down each line between two ranches (low enough that the
	-- neighbours are in sight), and swells that fade out at those lines and at the middle
	local h = 26 * smooth(260, 720, r) ^ 1.5
	h += 20 * smooth(190, 420, r) * math.exp(-(edge / 80) ^ 2)
	local n = 0.6 * ridge(x, z, 0.0036) + 0.4 * ridge(x + 900, z, 0.0085)
	local roll = math.noise(x * 0.011, z * 0.011, 9.1) + 0.5 * math.noise(x * 0.027, z * 0.027, 2.3)
	h += (16 * (n - 0.42) + 9 * roll) * smooth(0, 110, edge) * smooth(130, 250, r) * (0.45 + 0.55 * smooth(240, 640, r))
	-- the valley is closed all round by rounded granite domes, then down to the level of the land outside
	local dome = math.clamp(0.5 + 0.6 * math.noise(x * 0.0065, z * 0.0065, 5.5), 0, 1) ^ 1.3
	h += (104 + 76 * dome * smooth(0, 110, edge) - h) * smooth(ValleyMap.WALL - 60, ValleyMap.WALL + 90, r)
	h += (-22 - h) * smooth(ValleyMap.HALF - 100, ValleyMap.HALF - 6, r)
	-- the green at the group's middle
	h *= smooth(ValleyMap.GREEN, ValleyMap.GREEN + 50, r)
	-- the lake's hollow
	local lake = math.sqrt((x - TARN.x) ^ 2 + (z - TARN.z) ^ 2)
	h += (ValleyMap.LAKE - 6 - h) * smooth(TARN.r + 34, TARN.r - 6, lake)
	local sd, st = ValleyMap.stream(x, z)
	if st > CASCADE and sd < 26 then -- the river's cut below the spring: down from its basin to the lake
		local bed = 8 + (ValleyMap.LAKE - 8) * (st - CASCADE) / (1 - CASCADE)
		h += (math.min(h, bed) - h) * smooth(26, 8, sd)
	end
	if z < 0 then -- the road to the group's middle, straight along -z
		local across = math.abs(x)
		if across < 80 then
			h *= 1 - smooth(80, 42, across)
		end
	end
	for _, w in ways do
		local wd, wt = near(x, z, w.ax, w.az, w.bx, w.bz)
		if wd < 44 then
			h += (w.h0 + (w.h1 - w.h0) * wt - h) * smooth(44, 11, wd)
		end
	end
	-- what is levelled: the homestead and each ground. Near one the land comes to its height; between
	-- two that stand close it steps from one's height to the other's, so each stays level to its edge
	local home = math.sqrt(x * x + z * z)
	local nearest, sum, weight = math.huge, 0, 0
	for k = 0, #ValleyMap.GROUNDS do
		local g = ValleyMap.GROUNDS[k]
		local out = if g then math.sqrt((x - g.x) ^ 2 + (z - g.z) ^ 2) - ValleyMap.PAD else home - ValleyMap.HOME -- how far outside its levelled round
		if out <= 0 then
			nearest, sum, weight = 0, if g then g.h else 0, 1 -- on it: exactly its height
			break
		elseif out < 46 then
			local w = 1 / out - 1 / 46 -- fades to nothing as it comes into reach, so nothing jumps
			nearest, sum, weight = math.min(nearest, out), sum + w * (if g then g.h else 0), weight + w
		end
	end
	if weight > 0 then
		h += (sum / weight - h) * smooth(46, 0, nearest)
	end
	-- the den's hill: level ground before its gate, then a steep face up to a top that covers the hall
	local along, across = x * DEN_X + z * DEN_Z, math.abs(z * DEN_X - x * DEN_Z)
	local den = ValleyMap.DEN
	if along > den.face - 4 and along < den.back + 30 and across < den.half + 24 then
		if along <= den.face then
			h *= smooth(den.half + 8, den.half + 24, across)
		else
			local knoll = den.top
				* smooth(den.face, den.face + 7, along)
				* smooth(den.half + 24, den.half + 7, across)
				* smooth(den.back + 30, den.back + 6, along)
			h = math.max(h, knoll)
		end
	end
	local d = sd
	if d < 9 then -- the river's bed
		local clear = true
		for _, g in ValleyMap.GROUNDS do
			clear = clear and math.sqrt((x - g.x) ^ 2 + (z - g.z) ^ 2) > ValleyMap.PAD
		end
		if clear then
			h -= 2.4 * smooth(9, 3, d)
		end
	end
	return h
end

-- The top of the water over (x, z): the tarn's, the brook's, or nil where there is none.
function ValleyMap.water(x: number, z: number, h: number): number?
	if h < ValleyMap.LAKE and (x - TARN.x) ^ 2 + (z - TARN.z) ^ 2 < (TARN.r + 30) ^ 2 then
		return ValleyMap.LAKE
	end
	if ValleyMap.stream(x, z) < 5 and h > ValleyMap.LAKE then
		return h + 1.3
	end
	return nil
end

-- What the land is at (x, z), given its height and how steep it is there (0 level to 1 sheer): the id
-- of a training ground (its floor), or "path", "sand", "rock", "grass" (green: the homestead and by the water) or
-- "dry" (the golden savanna: everywhere else).
function ValleyMap.kind(x: number, z: number, h: number, steep: number): string
	for _, g in ValleyMap.GROUNDS do
		local d = math.sqrt((x - g.x) ^ 2 + (z - g.z) ^ 2)
		-- a floor frays into the land round it (decision 0086), all but the pool's, which is the beach
		local edge = if g.id == "pool" then 80 else 76 + 8 * math.noise(x * 0.05, z * 0.05, 5.1)
		if d < edge then
			return g.id
		end
	end
	for _, w in ways do
		if near(x, z, w.sx, w.sz, w.bx, w.bz) < 7 then
			return "path"
		end
	end
	if z < -ValleyMap.RING and z > -ValleyMap.OUT and math.abs(x) < 9 then
		return "path"
	end
	if h < ValleyMap.LAKE + 5 and (x - TARN.x) ^ 2 + (z - TARN.z) ^ 2 < (TARN.r + 52) ^ 2 and steep < 0.5 then
		return "sand"
	elseif steep > 0.34 then
		return "rock"
	end
	local home = math.sqrt(x * x + z * z) - (ValleyMap.HOME + 16 + 8 * math.noise(x * 0.04, z * 0.04, 6.2))
	local lake = math.sqrt((x - TARN.x) ^ 2 + (z - TARN.z) ^ 2) - (TARN.r + 46)
	if home < 0 or lake < 0 or ValleyMap.stream(x, z) < 30 then
		return "grass"
	end
	return "dry"
end

return ValleyMap
