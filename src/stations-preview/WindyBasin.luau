--!strict
-- The shape of a ranch's land: the ranch as a whole map (decision 0157, SHANNON's pick of 3 December, after the solo
-- Dune Oasis of decision 0151). Every ranch has land of its own, far from every other. The homestead stands in an oasis
-- in the middle, with a pond beside it and a ring road round it; every training ground is a landmark in a valley of
-- its own (a rock basin for strength, a crystal mountain for mana, ...), reached by a path out from the ring road
-- through a gate in a ring of dunes, the valleys split by ridges and closed by mountains all round. The Windmill, the
-- Trophy Lodge, the Titan's Den and the War Camp stand out on the map too, each where it suits: the Windmill up on a
-- bluff, the Lodge on a crag, the Den in a cave at the foot of the north cliff, the War Camp on a mesa by the way in.
-- Pure: no Roblox API (its noise is Luau's own), so the layout is tested by Lune. The world writes its terrain from
-- `height` and `water` (src/stations/Valley.luau).
--
-- Everything is in a ranch's own plan: `x` to its right and `z` away from its teleporter (which is at (0, -OUT)), in
-- studs from the homestead's middle; heights are above the homestead's ground. Angles are degrees in that plan: 0 is
-- along +x, 90 along +z (away from the teleporter).

local ValleyMap = { WindyBasin = true }

ValleyMap.OUT = 200 -- the homestead's middle to its teleporter's
ValleyMap.MID = { x = 0, z = 0 } -- the middle of the map: the mountains stand round it
ValleyMap.DUNES = 700 -- the mountains all round rise from this far from the middle...
local CREST = 880 -- ...to their tops this far out
ValleyMap.WALL = 720 -- no one walks further from the middle than this
ValleyMap.HALF = 1020 -- the land is written this far from the middle
ValleyMap.HOME = 112 -- the radius levelled for the homestead
ValleyMap.PAD = 92 -- and for each training ground (its models are up to 175 studs long)
ValleyMap.RING = 45 -- the outside of the ring path round the homestead's meadow: the two ways out start on it
ValleyMap.ROAD = 150 -- the ring road round the homestead: every path out to the map starts on it
ValleyMap.GATES = 400 -- the ring of dunes round the oasis: each valley's path crosses it at its gate
ValleyMap.GREEN = 44 -- the radius levelled round the teleporter
-- The Titan's Den is dug into a knoll at the foot of the north cliff (decisions 0075, 0157). `deg`: the line it lies on,
-- out from the homestead's middle; `face` to `back`: how far out along that line its hall runs; `half`: half the
-- hall's width; `tall`: the hall's height; `top`: the knoll's height over it.
ValleyMap.DEN = { deg = 85, face = 650, back = 684, half = 17.5, tall = 21.5, top = 40 }
ValleyMap.LAKE = -12 -- the top of the lagoon's water
-- The oasis pond beside the homestead: its middle, the radius its hollow begins at, the radius it is deepest within,
-- and the top of its water: just under the bank, so the Fishing Hole's jetty stands low over it (decision 0158).
ValleyMap.POND = { x = -212, z = 212, rim = 86, deep = 40, water = -2 }
-- The Fishing Hole (decision 0158) stands on the pond's bank toward the homestead, BACK studs from the pond's middle,
-- its jetty out over the water toward that middle; `r`, `deg`: where, from the homestead's middle; `pad`: the round its
-- bank is cut level in (cut, never filled, so the pond keeps its depth).
local FISH_BACK = 84
local pondR = math.sqrt(ValleyMap.POND.x ^ 2 + ValleyMap.POND.z ^ 2)
ValleyMap.FISH = {
	x = ValleyMap.POND.x * (1 - FISH_BACK / pondR),
	z = ValleyMap.POND.z * (1 - FISH_BACK / pondR),
	r = pondR - FISH_BACK,
	deg = math.deg(math.atan2(ValleyMap.POND.z, ValleyMap.POND.x)),
	pad = 20,
}
ValleyMap.OASIS = 130 -- the grass round the pond reaches about this far from its middle
-- The lagoon the Swim Pool stands beside, under a cliff with a waterfall (its far side, `fall`: degrees).
ValleyMap.LAGOON = { x = 596.9, z = -402.6, rim = 140, deep = 90, fall = 326 }
-- Crystal Mountain, beyond the Magic Library: its summit, its height and the radius of its foot.
ValleyMap.PEAK = { x = -763, z = 204.5, tall = 470, foot = 420 }
ValleyMap.FLATS = 200 -- the Salt Flats' radius round the Speed Track
ValleyMap.BASIN = 236 -- the Rock Basin's radius round the Strength Yard: benched down to the yard's floor
ValleyMap.TERRACES = 230 -- the white terraces' radius round the Healing Spring
ValleyMap.RIDGE = 112 -- Sentinel Ridge's top round the Guard Yard
-- Ridges between the valleys (degrees), from the ring of dunes out to the mountains.
ValleyMap.SPLITS = { 37.5, 134, 184, 244, 301, 347.5 }

-- `deg`, `r`: where it is (its middle). `sx`, `sz`: where its path starts (on the ring road). `fx`, `fz`: the middle
-- of what its path comes from (the homestead). `zone`: the valley's name, on its gate.
export type Ground = {
	id: string,
	deg: number,
	r: number,
	x: number,
	z: number,
	h: number,
	zone: string,
	sx: number,
	sz: number,
	fx: number,
	fz: number,
}
-- The training grounds, in StationConfig.STATIONS' order, each in its valley. Heights are whole voxels (4 studs), so
-- the terrain stands exactly level there.
ValleyMap.GROUNDS = {
	{ id = "track", deg = 13, r = 590, h = -4, zone = "Salt Flats" },
	{ id = "gym", deg = 208, r = 540, h = -32, zone = "The Rock Basin" },
	{ id = "pool", deg = 322, r = 520, h = -8, zone = "Lagoon Falls" },
	{ id = "library", deg = 160, r = 540, h = 112, zone = "Crystal Mountain" },
	{ id = "spring", deg = 108, r = 520, h = 32, zone = "Whitestep Springs" },
	{ id = "guard", deg = 62, r = 520, h = 52, zone = "Sentinel Ridge" },
} :: { Ground }

-- The places out on the map that are not training grounds: a building's, or room for one. `top`: the radius
-- levelled at height `h`; `rise` "steep" stands it on a bluff whose path climbs a spur, "mesa" on a low table.
export type Landmark = {
	id: string,
	deg: number,
	r: number,
	h: number,
	top: number,
	rise: string?,
	zone: string,
	x: number,
	z: number,
}
ValleyMap.LANDMARKS = {
	{ id = "windmill", deg = 348, r = 400, h = 80, top = 34, rise = "steep", zone = "Windy Bluff" },
	{ id = "lodge", deg = 182, r = 380, h = 60, top = 30, rise = "steep", zone = "Champion's Crag" },
	{ id = "war", deg = 242, r = 380, h = 24, top = 56, rise = "mesa", zone = "Drum Mesa" },
	{ id = "den", deg = 85, r = 600, h = 0, top = 46, zone = "Titan's Hollow" },
	{ id = "spare", deg = 280, r = 520, h = 0, top = 56, zone = "Room to Grow" },
} :: { Landmark }

-- The Fossil Dig's camp (decision 0180; SHANNON: "in a space of the existing desert area"): open sand just outside the
-- gate. `r` is what the camp keeps clear; `board` and `stand` are where its chalkboard and its skeleton's plinth top
-- stand, in the camp's own numbers (x, y, z; its way in is -z).
ValleyMap.DIG = { x = 72, z = -176, r = 32, board = { 12, 3.8, -21.35 }, stand = { 0, 1.4, 23 } }

-- The two ways out of the homestead, from its ring path to the ring road (degrees): the ways Ranch.luau keeps its
-- buildings clear of (STATION-230).
ValleyMap.EXITS = { 62, 110 } :: { number }

local function polar(r: number, deg: number): (number, number)
	return math.cos(math.rad(deg)) * r, math.sin(math.rad(deg)) * r
end

function ValleyMap.landmark(id: string): Landmark
	for _, l in ValleyMap.LANDMARKS do
		if l.id == id then
			return l
		end
	end
	error(`no landmark {id}`)
end

-- A path: from s to b, level with the homestead until a, sloping from h0 to h1 for `rise` of the way from a to b,
-- then level to b.
export type Way = {
	sx: number,
	sz: number,
	ax: number,
	az: number,
	bx: number,
	bz: number,
	h0: number,
	h1: number,
	rise: number,
}
-- A path straight out from the ring road at `deg` to `edge` studs short of the middle of a place `r` out. It starts
-- level past the ring road's levelled band and comes to the place's height 46 studs short of its end, where the land
-- comes to the place's height too.
local function spoke(deg: number, r: number, edge: number, h: number): Way
	local ux, uz = polar(1, deg)
	local s, a, b = ValleyMap.ROAD + 6, ValleyMap.ROAD + 26, r - edge
	return {
		sx = ux * s,
		sz = uz * s,
		ax = ux * a,
		az = uz * a,
		bx = ux * b,
		bz = uz * b,
		h0 = 0,
		h1 = h,
		rise = (b - 46 - a) / (b - a),
	}
end

-- The paths, one a ground in the grounds' order (WAYS), then one a landmark in theirs (LINKS).
local ways: { Way } = {}
for _, g in ValleyMap.GROUNDS do
	g.x, g.z = polar(g.r, g.deg)
	g.fx, g.fz = 0, 0
	local w = spoke(g.deg, g.r, ValleyMap.PAD - 6, g.h)
	g.sx, g.sz = w.sx, w.sz
	table.insert(ways, w)
end
ValleyMap.WAYS = table.clone(ways)
local links: { Way } = {}
for _, l in ValleyMap.LANDMARKS do
	l.x, l.z = polar(l.r, l.deg)
	if l.id == "den" then -- right up to the den's gate
		table.insert(links, spoke(l.deg, ValleyMap.DEN.face, 6, 0))
	else
		table.insert(links, spoke(l.deg, l.r, l.top - 4, l.h))
	end
end
ValleyMap.LINKS = links
-- the Fishing Hole's path from the ring road (for its look only: the land on the way is about level already)
local fish = ValleyMap.FISH
local fishway = spoke(fish.deg, fish.r, 12, 0)
ValleyMap.FISHWAY = fishway
for _, w in links do
	table.insert(ways, w)
end
-- and the two short ways from the homestead's ring path to the ring road (for their look: the land is level there)
local exits: { { number } } = {} -- { from x, from z, to x, to z }
for _, deg in ValleyMap.EXITS do
	local ux, uz = polar(1, deg)
	table.insert(exits, { ux * ValleyMap.RING, uz * ValleyMap.RING, ux * ValleyMap.ROAD, uz * ValleyMap.ROAD })
end

-- Every round that is levelled: the homestead, the grounds and the landmarks ({ x, z, radius, height }).
local rounds: { { number } } = { { 0, 0, ValleyMap.HOME, 0 } }
for _, g in ValleyMap.GROUNDS do
	table.insert(rounds, { g.x, g.z, ValleyMap.PAD, g.h })
end
for _, l in ValleyMap.LANDMARKS do
	table.insert(rounds, { l.x, l.z, l.top, l.h })
end
table.insert(rounds, { ValleyMap.DIG.x, ValleyMap.DIG.z, ValleyMap.DIG.r + 2, 0 })

local DEN_X, DEN_Z = math.cos(math.rad(ValleyMap.DEN.deg)), math.sin(math.rad(ValleyMap.DEN.deg))
local POND, LAGOON, PEAK = ValleyMap.POND, ValleyMap.LAGOON, ValleyMap.PEAK
local FALL_X, FALL_Z = polar(1, LAGOON.fall)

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

local function ground(id: string): Ground
	for _, g in ValleyMap.GROUNDS do
		if g.id == id then
			return g
		end
	end
	error(`no ground {id}`)
end
local TRACK, GYM, SPRING, GUARD = ground("track"), ground("gym"), ground("spring"), ground("guard")

local function dist(x: number, z: number, px: number, pz: number): number
	return math.sqrt((x - px) ^ 2 + (z - pz) ^ 2)
end

-- Whether (x, z) is inside the wall no one walks past.
function ValleyMap.inside(x: number, z: number): boolean
	return dist(x, z, ValleyMap.MID.x, ValleyMap.MID.z) < ValleyMap.WALL
end

-- The land's height at (x, z).
-- Windy Bluff: a bowed ascent with a level arrival and a broad saddle.
local mill = ValleyMap.LINKS[1]
local function bend(x: number, z: number): number
	local t = math.clamp((x * 0.9781476 - z * 0.2079117 - 167) / 183, 0, 1)
	return 33 * math.sin(math.pi * t) ^ 2
end
local function stream(x: number, z: number): number
	local u = math.clamp((-x - 225) / 123, 0, 1)
	return dist(x, z, -225 - 123 * u, 212 - 51 * u + 13 * math.sin(u * 7))
end
function ValleyMap.height(x: number, z: number): number
	local r = math.sqrt(x * x + z * z)
	-- the oasis's floor: long low swells of sand that grow away from the homestead, then the savanna's
	local swell = math.abs(math.sin(x * 0.009 + 0.8 * math.sin(z * 0.005))) ^ 0.8
	local h = (12 * swell + 5 * math.noise(x * 0.011, z * 0.011, 9.1)) * smooth(160, 360, r)
	h += (8 * math.noise(x * 0.004, z * 0.004, 3.3) + 6) * smooth(380, 520, r)
	-- the ring of dunes round the oasis, and the ridges between the valleys out to the mountains
	local n = math.noise(x * 0.008, z * 0.008, 5.2)
	local cross = math.noise(x * 0.004, z * 0.004, 2.5)
	local crest = 365 + 72 * cross + 28 * math.sin(z * 0.016 + x * 0.013)
	local belt = math.exp(-((r - crest) / (62 + 20 * n)) ^ 2)
	h += belt * (28 + 36 * n + 24 * cross) + smooth(163, 295, r) * smooth(580, 400, r) * (13 * n + 9 * math.sin(
		x * 0.022 + cross * 4
	) * math.cos(z * 0.017))
	if r < 510 then
		h += smooth(170, 290, r) * math.max(0, math.noise(x * 0.011, z * 0.011, 12.3)) * 25
		h = math.max(-4, h)
	end
	if r > 440 then
		local a = math.deg(math.atan2(z, x))
		for _, split in ValleyMap.SPLITS do
			local side = r * math.sin(math.rad(math.min(math.abs((a - split + 180) % 360 - 180), 90)))
			h += (110 + 40 * math.noise(x * 0.008, z * 0.008, 7.7)) * smooth(81, 13, math.abs(side + 22 * n)) * smooth(
				440,
				560,
				r
			)
		end
	end
	-- the valleys' shapes. The Salt Flats: one white pan
	h += (TRACK.h - h) * smooth(ValleyMap.FLATS + 50, ValleyMap.FLATS, dist(x, z, TRACK.x, TRACK.z))
	-- the Rock Basin: a bowl cut down in benches like a quarry, the yard on its floor
	local d = dist(x, z, GYM.x, GYM.z)
	if d < ValleyMap.BASIN + 30 then
		local bench = GYM.h + math.floor(math.max(0, d - ValleyMap.PAD) / 24) * 12
		h += (math.min(bench, 44) - h) * smooth(ValleyMap.BASIN + 30, ValleyMap.BASIN, d)
	end
	-- Sentinel Ridge: a table of land with steep sides
	d = dist(x, z, GUARD.x, GUARD.z)
	h = math.max(h, (GUARD.h + 6) * smooth(ValleyMap.RIDGE + 50, ValleyMap.RIDGE, d))
	-- the bluff and the crag (steep), the mesa (low)
	for _, l in ValleyMap.LANDMARKS do
		if l.rise then
			d = dist(x, z, l.x, l.z)
			local side = if l.rise == "steep" then 36 else 26
			if d < l.top + side then
				h = math.max(h, l.h * smooth(l.top + side, l.top + 2, d))
			end
		end
	end
	-- the mountains all round
	h += (241 + 126 * math.noise(x * 0.002, z * 0.002, 5.5) + 78 * n + 32 * math.sin(x * 0.024 + z * 0.019)) * smooth(
		ValleyMap.DUNES + 20 * cross,
		CREST + 38 * n,
		r
	)
	if r > 724 then
		h += smooth(724, 803, r) * (9 * math.sin(h * 0.091) + 22 * math.noise(x * 0.021, z * 0.021, 8.6))
	end
	-- Crystal Mountain
	d = dist(x, z, PEAK.x, PEAK.z)
	if d < PEAK.foot then
		h = math.max(h, PEAK.tall * (1 - d / PEAK.foot) ^ 1.2 + 10 * math.noise(x * 0.02, z * 0.02, 6.6))
	end
	-- the white terraces of the springs: the land round them steps down like stairs
	d = dist(x, z, SPRING.x, SPRING.z)
	if d < ValleyMap.TERRACES + 40 then
		h += (math.floor(h / 8) * 8 - h) * smooth(ValleyMap.TERRACES + 40, ValleyMap.TERRACES, d)
	end
	-- the lagoon: a cliff on its far side (the waterfall's), then its hollow
	d = dist(x, z, LAGOON.x, LAGOON.z)
	if d < LAGOON.rim + 130 then
		local beyond = (x - LAGOON.x) * FALL_X + (z - LAGOON.z) * FALL_Z
		h = math.max(h, 170 * smooth(30, 100, beyond) * smooth(LAGOON.rim + 130, LAGOON.rim, d))
		h += (ValleyMap.LAKE - 16 - h) * smooth(LAGOON.rim, LAGOON.deep, d)
	end
	-- down to the level of the land outside, at the edge
	h += (-22 - h) * smooth(ValleyMap.HALF - 80, ValleyMap.HALF - 6, r)
	-- Eroded stream bank and grassy west bank.
	if x < -204 and x > -380 and z > 110 and z < 252 then
		local bank = stream(x, z)
		h += (-10 - h) * smooth(24, 6, bank)
	end
	if x > 150 and x < 520 and z < 90 and z > -280 then
		local along = x * 0.9781476 - z * 0.2079117
		local lateral = x * 0.2079117 + z * 0.9781476 + bend(x, z)
		local shelf = math.clamp((along - 169) / 176, 0, 1)
		local shape = smooth(144, 240, along) * smooth(500, 392, along) * smooth(135, 25, math.abs(lateral))
		local shoulder = 80 * shelf + 10 * math.sin(4 * math.pi * shelf) + 13 * n
		h += (shoulder - h) * shape
	end
	-- the pond's hollow
	h += (-30 - h) * smooth(POND.rim, POND.deep, dist(x, z, POND.x, POND.z))
	-- the paths, and the ring road round the homestead
	for _, w in ways do
		local curve = if w == mill then bend(x, z) else 0
		local wd, wt = near(x + curve * 0.2079117, z + curve * 0.9781476, w.ax, w.az, w.bx, w.bz)
		if w == mill and wd < 49 then
			local k = math.clamp(wt / 0.879, 0, 1)
			h += (80 * (k - 0.06 * math.sin(k * 2 * math.pi)) - h) * smooth(49, 13, wd)
		elseif wd < 44 then
			h += (w.h0 + (w.h1 - w.h0) * math.min(1, wt / w.rise) - h) * smooth(44, 11, wd)
		end
	end
	h -= h * smooth(26, 10, math.abs(r - ValleyMap.ROAD))
	-- what is levelled: the homestead, each ground and each landmark. Near one the land comes to its height; between
	-- two that stand close it steps from one's height to the other's, so each stays level to its edge
	local nearest, sum, weight = math.huge, 0, 0
	for _, round in rounds do
		local out = dist(x, z, round[1], round[2]) - round[3] -- how far outside its levelled round
		if out <= 0 then
			nearest, sum, weight = 0, round[4], 1 -- on it: exactly its height
			break
		elseif out < 46 then
			local w = 1 / out - 1 / 46 -- fades to nothing as it comes into reach, so nothing jumps
			nearest, sum, weight = math.min(nearest, out), sum + w * round[4], weight + w
		end
	end
	if weight > 0 then
		h += (sum / weight - h) * smooth(46, 0, nearest)
	end
	-- the green round the teleporter, and the road to it, straight along -z
	local tx, tz = x, z + ValleyMap.OUT
	h *= smooth(ValleyMap.GREEN, ValleyMap.GREEN + 50, math.sqrt(tx * tx + tz * tz))
	if z < 0 and math.abs(x) < 80 then
		local edge = -(ValleyMap.OUT + ValleyMap.GREEN)
		h *= 1 - smooth(80, 42, math.abs(x)) * smooth(edge - 40, edge, z)
	end
	-- the Fishing Hole's bank, cut level: never filled, so the pond is as deep under the jetty
	local fd = dist(x, z, fish.x, fish.z)
	if fd < fish.pad + 14 and h > 0 then
		h -= h * smooth(fish.pad + 14, fish.pad, fd)
	end
	-- the den's knoll: level ground before its gate, then a steep face up to a top that covers the hall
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

-- The top of the water over (x, z): the pond's or the lagoon's, or nil where there is none.
function ValleyMap.water(x: number, z: number, h: number): number?
	if x < -204 and x > -380 and z > 110 and z < 252 and stream(x, z) < 25 and h < POND.water then
		return POND.water
	end
	if dist(x, z, POND.x, POND.z) < POND.rim then
		return if h < POND.water then POND.water else nil
	elseif h < ValleyMap.LAKE and dist(x, z, LAGOON.x, LAGOON.z) < LAGOON.rim then
		return ValleyMap.LAKE
	end
	return nil
end

-- What the land is at (x, z), given its height and how steep it is there (0 level to 1 sheer): the id of a training
-- ground (its floor), or "path", "grass", "sand", "dune" (a steep face of sand), "savanna" (the golden grass beyond
-- the dunes), "rock", "snow", or a valley's own: "salt" (the Salt Flats), "redrock" (the Rock Basin), "terrace" (the
-- springs' white steps), "crystal" (Crystal Mountain's rock).
function ValleyMap.kind(x: number, z: number, h: number, steep: number): string
	for _, g in ValleyMap.GROUNDS do
		local d = dist(x, z, g.x, g.z)
		-- a floor frays into the land round it (decision 0086), all but the pool's, which is a beach
		local edge = if g.id == "pool" then 80 else 76 + 8 * math.noise(x * 0.05, z * 0.05, 5.1)
		if d < edge then
			return g.id
		end
	end
	local r = math.sqrt(x * x + z * z)
	for _, w in ways do
		local curve = if w == mill then bend(x, z) else 0
		if near(x + curve * 0.2079117, z + curve * 0.9781476, w.sx, w.sz, w.bx, w.bz) < 7 then
			return "path"
		end
	end
	for _, e in exits do
		if near(x, z, e[1], e[2], e[3], e[4]) < 5 then
			return "path"
		end
	end
	if near(x, z, fishway.sx, fishway.sz, fishway.bx, fishway.bz) < 5 then
		return "path"
	end
	if math.abs(r - ValleyMap.ROAD) < 6 or (z < -ValleyMap.RING and z > -ValleyMap.OUT and math.abs(x) < 9) then
		return "path"
	end
	for _, l in ValleyMap.LANDMARKS do
		if dist(x, z, l.x, l.z) < l.top + 4 then
			return "grass" -- the top of a bluff, a crag or the mesa, the den's yard, the spare valley's plot
		end
	end
	if
		(h < POND.water + 1.5 and dist(x, z, POND.x, POND.z) < POND.rim + 10)
		or (h < ValleyMap.LAKE + 4 and dist(x, z, LAGOON.x, LAGOON.z) < LAGOON.rim + 10)
	then
		return "sand" -- a shore
	end
	if x < -204 and x > -390 and z > 100 and z < 262 and stream(x, z) < 36 then
		return if h < 0 then "sand" else "grass"
	end
	if
		r > 175
		and r < 475
		and h < 125
		and dist(x, z, GYM.x, GYM.z) > ValleyMap.BASIN
		and dist(x, z, SPRING.x, SPRING.z) > ValleyMap.TERRACES
	then
		local n = math.noise(x * 0.012, z * 0.012, 5.6)
		if steep > 0.53 then
			return if h > 42 then "redrock" else "rock"
		end
		if x > 181 and z < 0 and math.abs(x * 0.2079117 + z * 0.9781476 + bend(x, z)) < 41 + 24 * n then
			return "grass"
		end
		if h > 19 and n > -0.24 then
			return "savanna"
		end
		if n > 0.28 or h < 1 then
			return "grass"
		end
	end
	if h > 300 and steep < 0.5 then
		return "snow"
	end
	if dist(x, z, PEAK.x, PEAK.z) < PEAK.foot and h > 60 then
		return "crystal"
	elseif h > 140 then
		return "rock" -- the mountains, steep or not
	elseif dist(x, z, TRACK.x, TRACK.z) < ValleyMap.FLATS + 20 * math.noise(x * 0.03, z * 0.03, 2.2) and h < 4 then
		return "salt"
	elseif dist(x, z, GYM.x, GYM.z) < ValleyMap.BASIN + 24 then
		return "redrock"
	elseif dist(x, z, SPRING.x, SPRING.z) < ValleyMap.TERRACES and h < SPRING.h + 70 then -- (their risers too)
		return "terrace"
	elseif dist(x, z, GUARD.x, GUARD.z) < ValleyMap.RIDGE + 60 or dist(x, z, LAGOON.x, LAGOON.z) < LAGOON.rim + 120 then
		return if steep > 0.55 then "rock" else "grass" -- the ridge's green top, the jungle round the lagoon
	end
	if steep > 0.6 or r > ValleyMap.DUNES + 20 then -- (and the mountains' feet)
		return if r < ValleyMap.GATES + 50 then "dune" else "rock"
	end
	local home = r - (ValleyMap.HOME + 16 + 8 * math.noise(x * 0.04, z * 0.04, 6.2))
	if home < 0 or dist(x, z, POND.x, POND.z) < ValleyMap.OASIS + 16 * math.noise(x * 0.03, z * 0.03, 4.4) then
		return "grass"
	end
	return if r < ValleyMap.GATES + 30 * math.noise(x * 0.01, z * 0.01, 8.8) then "sand" else "savanna"
end

return ValleyMap
