--!strict
-- The shape of a ranch's land: the Dune Oasis (decision 0151, SHANNON's pick of the solo ranch concepts). Every ranch
-- has land of its own, far from every other: a round of sand closed by tall dunes, a lake with green round it in the
-- middle, the homestead at the south end with its teleporter beyond its gate, and the six training grounds round the
-- lake. Two grounds are reached from the homestead; the others from one of those, so a path never has to cross one.
-- Pure: no Roblox API (its noise is Luau's own), so the layout is tested by Lune. The world writes its terrain from
-- `height` and `water` (src/stations/Valley.luau).
--
-- Everything is in a ranch's own plan: `x` to its right and `z` away from its teleporter (which is at (0, -OUT)), in
-- studs from the homestead's middle; heights are above the homestead's ground.

local ValleyMap = {}

ValleyMap.OUT = 200 -- the homestead's middle to its teleporter's
ValleyMap.MID = { x = 0, z = 400 } -- the middle of the oasis: the dunes stand round it
ValleyMap.DUNES = 680 -- the dunes rise from this far from the middle...
local CREST = 940 -- ...to their tops this far out
ValleyMap.WALL = 700 -- no one walks further from the middle than this
ValleyMap.HALF = 1020 -- the land is written this far from the middle
ValleyMap.HOME = 112 -- the radius levelled for the homestead
ValleyMap.PAD = 92 -- and for each training ground (its models are up to 175 studs long)
ValleyMap.RING = 45 -- the outside of the ring path round the homestead's meadow: every way out starts on it
ValleyMap.GREEN = 44 -- the radius levelled round the teleporter
-- The Titan's Den is dug into a hill against the homestead's edge (decision 0075). `deg`: the line it
-- lies on, out from the homestead's middle; `face` to `back`: how far out along that line its hall
-- runs; `half`: half the hall's width; `tall`: the hall's height; `top`: the hill's height over it.
ValleyMap.DEN = { deg = 150, face = 116, back = 148, half = 17.5, tall = 21.5, top = 28 }
ValleyMap.LAKE = -12 -- the top of the lake's water
-- The lake: its middle, the radius its hollow begins at, and the radius it is deepest within (its water reaches about
-- 110 studs out).
ValleyMap.POND = { x = 20, z = 560, rim = 140, deep = 70 }
ValleyMap.OASIS = 200 -- the grass round the lake reaches about this far from its middle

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
-- The training grounds, in StationConfig.STATIONS' order. Heights are whole voxels (4 studs), so the terrain stands
-- exactly level there. The track and the pool are just behind the homestead, either side of the house: their paths
-- leave it at 62 and 110 degrees, the ways Ranch.luau keeps its buildings clear of (STATION-230).
ValleyMap.GROUNDS = {
	{ id = "track", x = 150, z = 283, h = 0, sx = 0, sz = 0, fx = 0, fz = 0 }, -- behind the house, right
	{ id = "gym", x = -400, z = 440, h = 0, from = "pool", sx = 0, sz = 0, fx = 0, fz = 0 }, -- the west shore
	{ id = "pool", x = -109, z = 301, h = 0, sx = 0, sz = 0, fx = 0, fz = 0 }, -- behind the house, left
	{ id = "library", x = 330, z = 800, h = 4, from = "track", sx = 0, sz = 0, fx = 0, fz = 0 }, -- north-east, under the dunes
	{ id = "spring", x = -290, z = 820, h = 4, from = "pool", sx = 0, sz = 0, fx = 0, fz = 0 }, -- north-west, under the dunes
	{ id = "guard", x = 430, z = 420, h = 0, from = "track", sx = 0, sz = 0, fx = 0, fz = 0 }, -- the east shore
} :: { Ground }
-- The ways out of the homestead (degrees: 0 is to its right, 90 away from the teleporter).
ValleyMap.EXITS = {} :: { number }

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

local DEN_X, DEN_Z = math.cos(math.rad(ValleyMap.DEN.deg)), math.sin(math.rad(ValleyMap.DEN.deg))
local MX, MZ, POND = ValleyMap.MID.x, ValleyMap.MID.z, ValleyMap.POND

local function smooth(a: number, b: number, v: number): number
	local t = math.clamp((v - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- (distance from (x, z) to the segment a to b, how far along it the nearest point is: 0 to 1)
local function near(x: number, z: number, ax: number, az: number, bx: number, bz: number): (number, number)
	local dx, dz = bx - ax, bz - az
	local t = math.clamp(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz), 0, 1)
	return math.sqrt((x - ax - dx * t) ^ 2 + (z - az - dz * t) ^ 2), t
end

-- How far (x, z) is from the middle of the oasis, and from the middle of its lake.
local function far(x: number, z: number): (number, number)
	return math.sqrt((x - MX) ^ 2 + (z - MZ) ^ 2), math.sqrt((x - POND.x) ^ 2 + (z - POND.z) ^ 2)
end

-- Whether (x, z) is inside the wall no one walks past.
function ValleyMap.inside(x: number, z: number): boolean
	return (far(x, z)) < ValleyMap.WALL
end

-- The land's height at (x, z).
function ValleyMap.height(x: number, z: number): number
	local r, lake = far(x, z)
	-- the oasis's floor: long swells of sand that grow away from the lake, then the dunes all round, then down to the
	-- level of the land outside
	local swell = math.abs(math.sin(x * 0.009 + 0.8 * math.sin(z * 0.005))) ^ 0.8
	local road = math.sqrt(x * x + math.max(0, -ValleyMap.OUT - z, z) ^ 2) -- from the line homestead to teleporter
	local h = (30 * swell + 6 * math.noise(x * 0.011, z * 0.011, 9.1)) * smooth(200, 600, r) * smooth(60, 240, road)
	h += (300 + 120 * math.noise(x * 0.002, z * 0.002, 5.5)) * smooth(ValleyMap.DUNES, CREST, r)
	h += (-22 - h) * smooth(ValleyMap.HALF - 80, ValleyMap.HALF - 6, r)
	-- the lake's hollow
	h += (-30 - h) * smooth(POND.rim, POND.deep, lake)
	-- the green round the teleporter, and the road to it, straight along -z
	local tx, tz = x, z + ValleyMap.OUT
	h *= smooth(ValleyMap.GREEN, ValleyMap.GREEN + 50, math.sqrt(tx * tx + tz * tz))
	if z < 0 and math.abs(x) < 80 then
		local edge = -(ValleyMap.OUT + ValleyMap.GREEN)
		h *= 1 - smooth(80, 42, math.abs(x)) * smooth(edge - 40, edge, z)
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
	return h
end

-- The top of the water over (x, z): the lake's, or nil where there is none.
function ValleyMap.water(x: number, z: number, h: number): number?
	if h < ValleyMap.LAKE and (x - POND.x) ^ 2 + (z - POND.z) ^ 2 < POND.rim ^ 2 then
		return ValleyMap.LAKE
	end
	return nil
end

-- What the land is at (x, z), given its height and how steep it is there (0 level to 1 sheer): the id of a training
-- ground (its floor), or "path", "grass" (green: the homestead and round the lake), "dune" (a steep face of sand) or
-- "sand" (everywhere else).
function ValleyMap.kind(x: number, z: number, h: number, steep: number): string
	for _, g in ValleyMap.GROUNDS do
		local d = math.sqrt((x - g.x) ^ 2 + (z - g.z) ^ 2)
		-- a floor frays into the land round it (decision 0086), all but the pool's, which is a beach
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
	local _, lake = far(x, z)
	if h < ValleyMap.LAKE + 4 and lake < POND.rim + 10 then
		return "sand" -- the lake's shore
	elseif steep > 0.6 then
		return "dune"
	end
	local home = math.sqrt(x * x + z * z) - (ValleyMap.HOME + 16 + 8 * math.noise(x * 0.04, z * 0.04, 6.2))
	if home < 0 or lake < ValleyMap.OASIS + 16 * math.noise(x * 0.03, z * 0.03, 4.4) then
		return "grass"
	end
	return "sand"
end

return ValleyMap
