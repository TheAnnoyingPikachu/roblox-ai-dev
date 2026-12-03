--!strict
-- A ranch's Dune Oasis in the world (decisions 0070, 0151): writes the land of src/shared/ValleyMap.luau into the
-- terrain (its lake as water), cuts the Titan's Den's hall, and dresses it: palms round the lake and on the green,
-- bushes and rocks round the training grounds and out on the sand. Display only: no game rules live here.
--
-- Smooth terrain stands two studs above what a column is filled to (measured in Studio: a top voxel
-- that is a quarter full stands at its bottom + 3, a full one at its bottom + 6), so a column is
-- filled to its height less two.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ValleyMap = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ValleyMap"))

local Valley = {}

local M = Enum.Material
local VOXEL, SIDE = 4, 16 -- a voxel's size, and how many columns a side are written at once
local DEPTH = 44 -- how far under the homestead the land is solid
local MATERIAL: { [string]: Enum.Material } = {
	grass = M.Grass,
	path = M.Ground,
	sand = M.Sand,
	dune = M.Sandstone, -- the steep faces of the dunes, a deeper gold
	-- the floor of each training ground
	track = M.LeafyGrass, -- no grass blades up through its lanes and pond (decision 0086)
	gym = M.Sandstone,
	pool = M.Sand,
	library = M.Slate,
	spring = M.LeafyGrass,
	guard = M.Limestone,
}

-- The colours of the land's materials: the animals' world is bright and flat-toned.
function Valley.colours(terrain: Terrain)
	-- decision 0085: warm grey stone, deeper greens, a deeper blue water; decision 0151: the oasis's golden sand
	terrain:SetMaterialColor(M.Ground, Color3.fromRGB(176, 150, 112))
	terrain:SetMaterialColor(M.Sand, Color3.fromRGB(238, 204, 132))
	terrain:SetMaterialColor(M.Rock, Color3.fromRGB(138, 138, 124))
	terrain:SetMaterialColor(M.Basalt, Color3.fromRGB(110, 106, 100))
	terrain:SetMaterialColor(M.Sandstone, Color3.fromRGB(212, 166, 104))
	terrain:SetMaterialColor(M.Limestone, Color3.fromRGB(226, 210, 172))
	terrain:SetMaterialColor(M.Slate, Color3.fromRGB(118, 120, 112))
	terrain:SetMaterialColor(M.LeafyGrass, Color3.fromRGB(104, 164, 70)) -- close to Grass: it lies under floors and ponds
	terrain:SetMaterialColor(M.Mud, Color3.fromRGB(206, 156, 74)) -- the hub's dry savanna grass (decision 0142)
	terrain.WaterColor = Color3.fromRGB(48, 150, 196)
	terrain.WaterTransparency, terrain.WaterReflectance = 0.35, 0.45
	terrain.WaterWaveSize, terrain.WaterWaveSpeed = 0.1, 6
end

-- Writes the oasis of the ranch whose frame is `frame` (its middle on the homestead's ground, looking at its
-- teleporter; turned a whole number of quarter turns, so the plan's axes lie along the world's). Yields: about 800
-- blocks, eight a frame.
function Valley.write(terrain: Terrain, frame: CFrame)
	local half = ValleyMap.HALF
	local mid = frame * Vector3.new(ValleyMap.MID.x, 0, ValleyMap.MID.z)
	local function plan(dx: number, dz: number): (number, number)
		local p = frame:PointToObjectSpace(mid + Vector3.new(dx, 0, dz))
		return p.X, p.Z
	end
	local bottom = frame.Y - 2 - DEPTH
	local span = SIDE * VOXEL
	local blocks = 0
	for cx = -half, half - 1, span do
		for cz = -half, half - 1, span do
			if math.sqrt((cx + span / 2) ^ 2 + (cz + span / 2) ^ 2) > half + span then
				continue -- outside the oasis's round: nothing is there
			end
			blocks += 1
			if blocks % 8 == 0 then
				task.wait() -- a little each frame: it is written while players play (World.land)
			end
			local x0, z0 = mid.X + cx, mid.Z + cz -- this block of columns, in the world
			-- heights at each column's middle, one further each way for the slope
			local hs = table.create((SIDE + 1) * (SIDE + 1), 0)
			local low, high = math.huge, -math.huge
			for i = 0, SIDE do
				for j = 0, SIDE do
					local px, pz = plan(cx + i * VOXEL + 2, cz + j * VOXEL + 2)
					local h = ValleyMap.height(px, pz)
					hs[i * (SIDE + 1) + j + 1] = h
					if i < SIDE and j < SIDE then
						low, high = math.min(low, h), math.max(high, h)
					end
				end
			end
			-- rock below, then a band of voxels the land's top and its water lie in
			local y0 = math.max(bottom, math.floor((frame.Y + low - 2) / VOXEL) * VOXEL - VOXEL)
			local y1 = math.ceil((frame.Y + math.max(high, ValleyMap.LAKE) + 2) / VOXEL) * VOXEL + VOXEL
			if y0 > bottom then
				local centre = Vector3.new(x0 + span / 2, (bottom + y0) / 2, z0 + span / 2)
				terrain:FillBlock(CFrame.new(centre), Vector3.new(span, y0 - bottom, span), M.Sandstone)
			end
			local layers = (y1 - y0) // VOXEL
			local mats, occs = table.create(SIDE), table.create(SIDE)
			for i = 1, SIDE do
				local matX, occX = table.create(layers), table.create(layers)
				for k = 1, layers do
					matX[k], occX[k] = table.create(SIDE, M.Air), table.create(SIDE, 0)
				end
				mats[i], occs[i] = matX, occX
			end
			for i = 0, SIDE - 1 do
				for j = 0, SIDE - 1 do
					local at = i * (SIDE + 1) + j + 1
					local h = hs[at]
					local steep = (math.abs(hs[at + SIDE + 1] - h) + math.abs(hs[at + 1] - h)) / (2 * VOXEL)
					local px, pz = plan(cx + i * VOXEL + 2, cz + j * VOXEL + 2)
					local material = MATERIAL[ValleyMap.kind(px, pz, h, steep)]
					local fill = frame.Y + h - 2
					local wet = ValleyMap.water(px, pz, h)
					local pour = if wet then frame.Y + wet - 2 else -math.huge
					for k = 1, layers do
						local y = y0 + (k - 1) * VOXEL
						local solid = math.clamp((fill - y) / VOXEL, 0, 1)
						if solid >= 0.5 or (solid > 0 and pour <= y) then
							mats[i + 1][k][j + 1], occs[i + 1][k][j + 1] = material, solid
						elseif pour > y then
							mats[i + 1][k][j + 1], occs[i + 1][k][j + 1] = M.Water, math.clamp((pour - y) / VOXEL, 0, 1)
						end
					end
				end
			end
			-- WriteVoxels takes its cells as [x][y][z] along the world's axes: turn this block's (i, j)
			-- into them (i runs along the world's x and j along its z already)
			terrain:WriteVoxels(
				Region3.new(Vector3.new(x0, y0, z0), Vector3.new(x0 + span, y1, z0 + span)),
				VOXEL,
				mats,
				occs
			)
		end
	end
end

-- Cuts the Titan's Den's hall out of the hill ValleyMap raises behind it (decision 0075): heights cannot
-- hold a cave, so the hall is emptied after the land is written. Its floor is the homestead's ground.
function Valley.den(terrain: Terrain, frame: CFrame)
	local den = ValleyMap.DEN
	local out = Vector3.new(math.cos(math.rad(den.deg)), 0, math.sin(math.rad(den.deg)))
	local mid = (den.face - 4 + den.back) / 2
	local centre = frame * (out * mid + Vector3.new(0, (den.tall - 2) / 2, 0)) -- from 2 below the ground (a voxel's top)
	local look = CFrame.lookAt(centre, centre + frame:VectorToWorldSpace(out))
	terrain:FillBlock(look, Vector3.new(den.half * 2, den.tall + 2, den.back - den.face + 4), Enum.Material.Air)
	-- its floor bare rock: the terrain's grass grew up through the den's stone floor and straw bed. The
	-- hall is cut from 2 below the ground, so the rock is the 4 under that (no higher: it would bury the floor)
	local floor = frame * (out * mid + Vector3.new(0, -4, 0))
	terrain:FillBlock(
		CFrame.lookAt(floor, floor + frame:VectorToWorldSpace(out)),
		Vector3.new(den.half * 2 + 4, 4, den.back - den.face + 8),
		Enum.Material.Slate
	)
end

export type Kit = {
	palm: (Instance, Vector3, number, Random) -> (),
	rock: (Instance, Vector3, number, Random) -> (),
	bush: (Instance, Vector3, number, Random) -> (),
}

-- Whether (x, z) in the plan is clear for a palm, bush or rock: inside the wall, off the homestead, the road to the
-- teleporter, the water, the den's hill, every ground and every path.
local function wild(x: number, z: number, h: number): boolean
	if not ValleyMap.inside(x, z) or x * x + z * z < (ValleyMap.HOME + 12) ^ 2 or ValleyMap.water(x, z, h) then
		return false
	end
	if z < 0 and z > -(ValleyMap.OUT + ValleyMap.GREEN + 12) and math.abs(x) < ValleyMap.GREEN + 12 then
		return false
	end
	for _, g in ValleyMap.GROUNDS do
		if (x - g.x) ^ 2 + (z - g.z) ^ 2 < (ValleyMap.PAD + 4) ^ 2 then
			return false
		end
	end
	for _, w in ValleyMap.WAYS do
		local dx, dz = w.bx - w.sx, w.bz - w.sz
		local t = math.clamp(((x - w.sx) * dx + (z - w.sz) * dz) / (dx * dx + dz * dz), 0, 1)
		if (x - w.sx - dx * t) ^ 2 + (z - w.sz - dz * t) ^ 2 < 14 * 14 then
			return false
		end
	end
	local den = ValleyMap.DEN
	local ox, oz = math.cos(math.rad(den.deg)), math.sin(math.rad(den.deg))
	local along, across = x * ox + z * oz, math.abs(z * ox - x * oz)
	return not (along > den.face - 12 and along < den.back + 40 and across < den.half + 30)
end

-- One kopje (decision 0142): a pile of granite boulders written into the terrain, a big dome with round boulders
-- leaning on it and one perched on top, reaching `r` from (x, z). `place(x, z, up)` is where a boulder's middle goes
-- in the world, `up` above the land at (x, z). The same pile for the same `seed`. (The hub's: World.savanna.)
function Valley.pile(
	terrain: Terrain,
	place: (number, number, number) -> Vector3,
	x: number,
	z: number,
	r: number,
	seed: number
)
	local rng = Random.new(seed)
	local function ball(bx: number, bz: number, up: number, br: number)
		terrain:FillBall(place(bx, bz, up), br, M.Rock)
	end
	local big = r * 0.55
	ball(x, z, big * 0.15, big)
	local a0 = rng:NextNumber(0, math.pi * 2)
	local n = rng:NextInteger(3, 4)
	for j = 1, n do -- round boulders leaning on it, spread evenly round it
		local a = a0 + j / n * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
		local d = r * rng:NextNumber(0.55, 0.8)
		local br = r * rng:NextNumber(0.3, 0.45)
		ball(x + math.cos(a) * d, z + math.sin(a) * d, br * 0.2, br)
	end
	local a = rng:NextNumber(0, math.pi * 2) -- and one perched on top, off centre
	ball(x + math.cos(a) * big * 0.3, z + math.sin(a) * big * 0.3, big * 1.05 + r * 0.22, r * 0.3)
end

-- Dresses the oasis of `frame` (decision 0151): palms round the lake and on the green, a border of bushes and rocks
-- round each training ground, and a few palms, bushes and rocks out on the sand.
function Valley.dress(parent: Instance, frame: CFrame, rng: Random, kit: Kit)
	local function on(x: number, z: number, up: number?): Vector3
		return (frame * CFrame.new(x, ValleyMap.height(x, z) + (up or 0), z)).Position
	end
	-- palms all round the lake's shore
	local pond = ValleyMap.POND
	for k = 0, 21 do
		local a = math.rad(k * 360 / 22 + rng:NextNumber(-6, 6))
		local d = rng:NextNumber(pond.rim - 22, pond.rim + 30)
		local x, z = pond.x + math.cos(a) * d, pond.z + math.sin(a) * d
		if wild(x, z, ValleyMap.height(x, z)) then
			kit.palm(parent, on(x, z, -0.5), rng:NextNumber(1.0, 1.5), rng)
		end
	end
	-- palms on the green, scrub and rocks on the sand
	local planted, tries = 0, 0
	local mx, mz, reach = ValleyMap.MID.x, ValleyMap.MID.z, ValleyMap.WALL - 30
	while planted < 34 and tries < 3000 do
		tries += 1
		local x, z = mx + rng:NextNumber(-reach, reach), mz + rng:NextNumber(-reach, reach)
		local h = ValleyMap.height(x, z)
		local steep = (math.abs(ValleyMap.height(x + 4, z) - h) + math.abs(ValleyMap.height(x, z + 4) - h)) / 8
		local kind = ValleyMap.kind(x, z, h, steep)
		if steep < 0.4 and (x - mx) ^ 2 + (z - mz) ^ 2 < reach * reach and wild(x, z, h) then
			planted += 1
			local roll = rng:NextNumber()
			if kind == "grass" or roll < 0.15 then
				kit.palm(parent, on(x, z, -0.5), rng:NextNumber(0.9, 1.4), rng)
			elseif roll < 0.6 then
				kit.bush(parent, on(x, z), rng:NextNumber(1.0, 1.4), rng)
			else
				kit.rock(parent, on(x, z), rng:NextNumber(3, 6), rng)
			end
		end
	end
	-- round each training ground (decision 0086): a border of bushes and rocks on its rim, open where a path comes
	-- in or leaves
	for _, g in ValleyMap.GROUNDS do
		local open = { math.deg(math.atan2(g.fz - g.z, g.fx - g.x)) }
		for _, other in ValleyMap.GROUNDS do
			if other.from == g.id then
				table.insert(open, math.deg(math.atan2(other.z - g.z, other.x - g.x)))
			end
		end
		for a = 0, 359, 9 do
			local clear = true
			for _, way in open do
				clear = clear and math.abs((a - way + 180) % 360 - 180) > 16
			end
			local r = ValleyMap.PAD + 2 + rng:NextNumber(-3, 5)
			local x, z = g.x + math.cos(math.rad(a)) * r, g.z + math.sin(math.rad(a)) * r
			if clear and not ValleyMap.water(x, z, ValleyMap.height(x, z)) then
				if rng:NextNumber() < 0.6 then
					kit.bush(parent, on(x, z), rng:NextNumber(1.1, 1.7), rng)
				else
					kit.rock(parent, on(x, z), rng:NextNumber(2, 4), rng)
				end
			end
		end
	end
end

return Valley
