--!strict
-- A ranch's land in the world, the ranch as a whole map (decisions 0070, 0157): writes the land of
-- src/shared/ValleyMap.luau into the terrain (the pond and the lagoon as water), cuts the Titan's Den's hall, and
-- dresses it: a gate where each path crosses the ring of dunes, each valley's own landmarks (crystals, hoodoos, an
-- arch and a balanced boulder, a waterfall, hot pools, a ruined fort, tusks, torches), palms, acacias, bushes and
-- rocks. Display only: no game rules live here.
--
-- Smooth terrain stands two studs above what a column is filled to (measured in Studio: a top voxel
-- that is a quarter full stands at its bottom + 3, a full one at its bottom + 6), so a column is
-- filled to its height less two.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StationConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StationConfig"))
local ValleyMap = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ValleyMap"):WaitForChild("SelectMap"))
local Props = require(script.Parent:WaitForChild("Props"))
local part, pillar = Props.part, Props.pillar

local Valley = {}

local M = Enum.Material
local VOXEL, SIDE = 4, 16 -- a voxel's size, and how many columns a side are written at once
local DEPTH = 44 -- how far under the homestead the land is solid
Valley.DEPTH = DEPTH -- (World starts a ranch's unseen wall this far down)
local MATERIAL: { [string]: Enum.Material } = {
	grass = M.Grass,
	path = M.Ground,
	sand = M.Sand,
	dune = M.Sand, -- the steep faces of the dunes
	savanna = M.Mud, -- the golden grass of the valleys, the hub's (decision 0143)
	rock = M.Rock, -- the mountains' and ridges' steep faces
	snow = M.Snow,
	salt = M.Salt, -- the Salt Flats
	redrock = M.Sandstone, -- the Rock Basin, red (Basalt's texture shows navy, whatever its colour)
	terrace = M.Limestone, -- the springs' white steps
	crystal = M.Concrete, -- Crystal Mountain's violet rock (Slate's texture shows navy)
	-- the floor of each training ground
	track = M.LeafyGrass, -- no grass blades up through its lanes and pond (decision 0086)
	gym = M.Ground,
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
	-- decision 0157: each valley its own colour; Sandstone, Concrete, Limestone, Salt and Snow are only the ranches'
	terrain:SetMaterialColor(M.Basalt, Color3.fromRGB(110, 106, 100))
	terrain:SetMaterialColor(M.Sandstone, Color3.fromRGB(206, 112, 74))
	terrain:SetMaterialColor(M.Concrete, Color3.fromRGB(104, 80, 164))
	terrain:SetMaterialColor(M.Limestone, Color3.fromRGB(236, 230, 214))
	terrain:SetMaterialColor(M.Slate, Color3.fromRGB(118, 120, 112))
	terrain:SetMaterialColor(M.Salt, Color3.fromRGB(246, 244, 236))
	terrain:SetMaterialColor(M.Snow, Color3.fromRGB(240, 240, 248))
	terrain:SetMaterialColor(M.LeafyGrass, Color3.fromRGB(104, 164, 70)) -- close to Grass: it lies under floors and ponds
	terrain:SetMaterialColor(M.Mud, Color3.fromRGB(206, 156, 74)) -- the hub's dry savanna grass (decision 0142)
	terrain.WaterColor = Color3.fromRGB(48, 150, 196)
	terrain.WaterTransparency, terrain.WaterReflectance = 0.35, 0.45
	terrain.WaterWaveSize, terrain.WaterWaveSpeed = 0.1, 6
end

-- Writes the land of the ranch whose frame is `frame` (its middle on the homestead's ground, looking at its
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
				continue -- outside the land's round: nothing is there
			end
			blocks += 1
			if blocks % 8 == 0 then
				task.wait() -- a little each frame: it is written while players play (World.land)
			end
			local x0, z0 = mid.X + cx, mid.Z + cz -- this block of columns, in the world
			-- heights at each column's middle, and a column further each way: for the slope, and so that the band
			-- reaches below the neighbouring columns' tops (else the rock under it shows on a cliff where blocks meet)
			local W = SIDE + 2
			local hs = table.create(W * W, 0)
			local low, high = math.huge, -math.huge
			for i = -1, SIDE do
				for j = -1, SIDE do
					local px, pz = plan(cx + i * VOXEL + 2, cz + j * VOXEL + 2)
					local h = ValleyMap.height(px, pz)
					hs[(i + 1) * W + j + 2] = h
					low = math.min(low, h)
					if i >= 0 and j >= 0 and i < SIDE and j < SIDE then
						high = math.max(high, h)
					end
				end
			end
			-- rock below, then a band of voxels the land's top and its water lie in
			local y0 = math.max(bottom, math.floor((frame.Y + low - 2) / VOXEL) * VOXEL - VOXEL)
			local y1 = math.ceil((frame.Y + math.max(high, ValleyMap.LAKE, ValleyMap.POND.water) + 2) / VOXEL) * VOXEL
				+ VOXEL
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
					local at = (i + 1) * W + j + 2
					local h = hs[at]
					local steep = (math.abs(hs[at + W] - h) + math.abs(hs[at + 1] - h)) / (2 * VOXEL)
					local px, pz = plan(cx + i * VOXEL + 2, cz + j * VOXEL + 2)
					local material = MATERIAL[ValleyMap.kind(px, pz, h, steep)]
					local fill = frame.Y + h - 2
					local wet = ValleyMap.water(px, pz, h)
					-- land stands 2 studs above what it is filled to, water's face is where it is filled to
					local pour = if wet then frame.Y + wet else -math.huge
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

-- Cuts the Titan's Den's hall out of the knoll ValleyMap raises over it (decisions 0075, 0157): heights cannot
-- hold a cave, so the hall is emptied after the land is written. Its floor is at the homestead's height.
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
	pine: (Instance, Vector3, number, Random) -> (),
	acacia: (Instance, Vector3, number, Random) -> (),
	bar: (Instance, Vector3, Vector3, number, Color3, Enum.Material?) -> Part,
	ball: (Instance, Vector3, number, Color3, Enum.Material?) -> Part,
	disc: (Instance, Vector3, number, number, Color3, Enum.Material?) -> Part,
	glow: (BasePart, Color3, number, number) -> (),
}

-- (distance from (x, z) to the path w, from where it starts to where it ends)
local function off(x: number, z: number, w: ValleyMap.Way): number
	local dx, dz = w.bx - w.sx, w.bz - w.sz
	local t = math.clamp(((x - w.sx) * dx + (z - w.sz) * dz) / (dx * dx + dz * dz), 0, 1)
	return math.sqrt((x - w.sx - dx * t) ^ 2 + (z - w.sz - dz * t) ^ 2)
end

-- Whether (x, z) in the plan is clear for a palm, bush or rock: inside the wall, off the homestead, the ring road, the
-- road to the teleporter, the water, the den's knoll, every ground, landmark and path.
local function wild(x: number, z: number, h: number): boolean
	local r = math.sqrt(x * x + z * z)
	if not ValleyMap.inside(x, z) or r < ValleyMap.ROAD + 14 or ValleyMap.water(x, z, h) then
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
	if (x - ValleyMap.DIG.x) ^ 2 + (z - ValleyMap.DIG.z) ^ 2 < (ValleyMap.DIG.r + 8) ^ 2 then
		return false
	end
	for _, l in ValleyMap.LANDMARKS do
		if (x - l.x) ^ 2 + (z - l.z) ^ 2 < (l.top + 8) ^ 2 then
			return false
		end
	end
	for _, list in { ValleyMap.WAYS, ValleyMap.LINKS, { ValleyMap.FISHWAY } } do
		for _, w in list do
			if off(x, z, w) < 14 or ((ValleyMap :: any).WindyBasin and w == ValleyMap.LINKS[1] and off(x, z, w) < 48) then
				return false
			end
		end
	end
	local fish = ValleyMap.FISH -- the Fishing Hole's bank, and its jetty out over the pond
	if (x - fish.x) ^ 2 + (z - fish.z) ^ 2 < (fish.pad + 16) ^ 2 then
		return false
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

local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(45, 40, 55)
local STONE = Color3.fromRGB(214, 196, 164)
local STONE_DARK = Color3.fromRGB(168, 148, 118)
local WOOD = Color3.fromRGB(170, 118, 72)
local WOOD_DARK = Color3.fromRGB(112, 76, 48)
local RED_ROCK = Color3.fromRGB(184, 92, 60)
local HOODOO = Color3.fromRGB(222, 170, 120)
local IVORY = Color3.fromRGB(240, 230, 204)
local FLAME = Color3.fromRGB(255, 170, 70)
local HOT_POOL = Color3.fromRGB(120, 220, 230)
local FALLS = Color3.fromRGB(214, 242, 255)
local CRYSTALS = { Color3.fromRGB(90, 230, 240), Color3.fromRGB(170, 110, 255), Color3.fromRGB(255, 120, 210) }

local function ground(id: string): ValleyMap.Ground
	for _, g in ValleyMap.GROUNDS do
		if g.id == id then
			return g
		end
	end
	error(`no ground {id}`)
end

-- Steam rising off a hot pool (a disc: its own +x is up).
local function steam(p: BasePart)
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.EmissionDirection = Enum.NormalId.Right
	e.Color = ColorSequence.new(Color3.fromRGB(240, 244, 248))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7) })
	e.Lifetime = NumberRange.new(2.5, 4)
	e.Rate = 2.5
	e.Speed = NumberRange.new(1.5, 3)
	e.Parent = p
end

-- Dresses the land of `frame` (decision 0157): a gate with the valley's name where each path crosses the ring of
-- dunes, each valley's landmarks, palms round the pond and the lagoon, a border round each training ground, and
-- palms, acacias, bushes and rocks out on the land. Heights come from ValleyMap, so it needs no terrain.
-- The middle of the Fossil Dig's camp on the ranch at `frame` (decision 0180), its way in (-z) towards the gate.
function Valley.digSite(frame: CFrame): CFrame
	local d = ValleyMap.DIG
	local at = (frame * CFrame.new(d.x, ValleyMap.height(d.x, d.z), d.z)).Position
	local gate = (frame * CFrame.new(0, 0, -(ValleyMap.HOME - 8))).Position
	return CFrame.lookAt(at, Vector3.new(gate.X, at.Y, gate.Z))
end

-- The camp round the pit: the plank frame, the rope fence, the sign, the board, the tool rack, the tent and table, the
-- lamps and the skeleton's plinth. What changes as you dig (squares, bones, numbers) is each client's (HudDig).
local function digCamp(parent: Instance, camp: CFrame)
	local CANVAS, RED = Color3.fromRGB(239, 224, 185), Color3.fromRGB(185, 80, 58)
	local ROPE, METAL = Color3.fromRGB(232, 210, 160), Color3.fromRGB(141, 146, 156)
	local GOLD = Color3.fromRGB(255, 194, 62)
	local function block(sx: number, sy: number, sz: number, cf: CFrame, colour: Color3, material: Enum.Material?)
		return part(parent, Vector3.new(sx, sy, sz), camp * cf, colour, material or M.SmoothPlastic)
	end
	local function post(x: number, z: number, high: number, thick: number)
		pillar(parent, (camp * CFrame.new(x, 0, z)).Position, high, thick, WOOD_DARK, M.Wood)
	end
	-- the pit's floor and its planks (low enough to step over)
	block(30, 0.3, 25, CFrame.new(0, 0.15, 0), Color3.fromRGB(122, 85, 48), M.Ground)
	for _, z in { -13, 13 } do
		block(32, 1.2, 1, CFrame.new(0, 0.6, z), WOOD, M.WoodPlanks)
	end
	for _, x in { -15.5, 15.5 } do
		block(1, 1.2, 25, CFrame.new(x, 0.6, 0), WOOD, M.WoodPlanks)
	end
	-- the rope fence, open on the way in
	local posts = {}
	for _, x in { -19.5, -13, -6.5, 0, 6.5, 13, 19.5 } do
		table.insert(posts, { x, 17 })
	end
	for _, z in { 8.5, 0, -8.5 } do
		table.insert(posts, { 19.5, z })
	end
	for _, x in { 19.5, 13, 6.5, -6.5, -13, -19.5 } do
		table.insert(posts, { x, -17 })
	end
	for _, z in { -8.5, 0, 8.5 } do
		table.insert(posts, { -19.5, z })
	end
	for k, p in posts do
		local q = posts[k % #posts + 1]
		post(p[1], p[2], 2.6, 0.3)
		block(0.7, 0.4, 0.7, CFrame.new(p[1], 2.8, p[2]), GOLD)
		if not (p[2] == -17 and q[2] == -17 and math.abs(p[1] + q[1]) < 1) then
			local from, to = Vector3.new(p[1], 2.2, p[2]), Vector3.new(q[1], 2.2, q[2])
			local rope = block(0.18, 0.18, (to - from).Magnitude, CFrame.lookAt((from + to) / 2, to), ROPE, M.Fabric)
			rope.CanCollide = false
		end
	end
	-- the sign and the chalkboard by the way in (the board's words are each client's)
	for _, x in { -17, -7 } do
		post(x, -21, 7.4, 0.4)
	end
	Props.label(block(11, 2.6, 0.6, CFrame.new(-12, 7, -21), WOOD, M.WoodPlanks), "FOSSIL DIG", WHITE, 0.3)
	for _, x in { 9, 15 } do
		post(x, -21, 5.6, 0.22)
	end
	block(6.4, 3.6, 0.4, CFrame.new(12, 3.8, -21), Color3.fromRGB(47, 64, 56))
	if not StationConfig.DIG_OPEN then -- a barrier across the way in, walked through so the owner can still test it
		local HAZARD = Color3.fromRGB(255, 196, 30)
		local function soft(p: BasePart): BasePart
			p.CanCollide, p.CanQuery = false, false
			return p
		end
		for _, x in { -6, 6 } do
			post(x, -17.6, 6, 0.4)
		end
		for k = 0, 9 do
			soft(block(1.2, 0.8, 0.3, CFrame.new(-5.4 + k * 1.2, 2.2, -17.6), if k % 2 == 0 then HAZARD else INK))
		end
		Props.label(soft(block(12, 2.8, 0.4, CFrame.new(0, 5.4, -17.6), HAZARD)), "UNDER CONSTRUCTION", INK, 0.4)
	end
	-- the tool rack
	for _, x in { -29, -21 } do
		post(x, -2, 5.6, 0.35)
	end
	block(8.6, 0.5, 0.5, CFrame.new(-25, 5.3, -2), WOOD, M.Wood)
	for _, x in { -27.5, -25, -22.5 } do
		block(0.45, 3.2, 0.45, CFrame.new(x, 3.4, -2.3), WOOD, M.Wood)
	end
	block(1.5, 0.6, 0.7, CFrame.new(-27.5, 1.8, -2.3), METAL, M.Metal)
	block(1.4, 1, 0.6, CFrame.new(-27.5, 1.1, -2.3), CANVAS, M.Fabric)
	block(3, 0.45, 0.5, CFrame.new(-25, 4.6, -2.3), METAL, M.Metal)
	block(2.1, 1.2, 1.2, CFrame.new(-22.5, 4.8, -2.3), METAL, M.Metal)
	-- the tent, its table and some crates
	for _, side in { -1, 1 } do
		local foot, ridge = Vector3.new(25 + side * 5.5, 0, 5), Vector3.new(25, 7, 5)
		local panel = block(
			0.3,
			9,
			10,
			CFrame.new((foot + ridge) / 2) * CFrame.Angles(0, 0, side * math.atan2(5.5, 7)),
			if side < 0 then CANVAS else RED,
			M.Fabric
		)
		panel.CanCollide = false
	end
	for _, z in { 0, 10 } do
		post(25, z, 7.6, 0.25)
	end
	block(6, 0.4, 3.6, CFrame.new(24, 2.3, -9), WOOD, M.WoodPlanks)
	for _, x in { 21.5, 26.5 } do
		for _, z in { -10.4, -7.6 } do
			post(x, z, 2.2, 0.2)
		end
	end
	block(2.6, 0.08, 2, CFrame.new(23, 2.54, -9) * CFrame.Angles(0, 0.25, 0), CANVAS)
	block(1.2, 1, 1.4, CFrame.new(25.6, 3, -9), Color3.fromRGB(243, 232, 203))
	for _, c in { { -24, 8, 3 }, { -27, 9, 2.4 }, { 20, 13, 2.6 } } do
		block(c[3], c[3], c[3], CFrame.new(c[1], c[3] / 2, c[2]), WOOD, M.WoodPlanks)
	end
	-- the lamps at the corners
	for _, x in { -22, 22 } do
		for _, z in { -18.5, 18.5 } do
			post(x, z, 5, 0.25)
			local lamp = block(1.1, 1.3, 1.1, CFrame.new(x, 5.6, z), Color3.fromRGB(255, 207, 106), M.Neon)
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness = lamp.Color, 14, 0.8
			light.Parent = lamp
			block(1.5, 0.3, 1.5, CFrame.new(x, 6.4, z), INK)
		end
	end
	-- the plinth the skeleton goes up on
	local stand = ValleyMap.DIG.stand
	block(24, stand[2], 8, CFrame.new(stand[1], stand[2] / 2, stand[3]), Color3.fromRGB(168, 154, 140), M.Slate)
	block(9, 0.8, 0.3, CFrame.new(stand[1], 0.8, stand[3] - 4.1), GOLD)
end

function Valley.dress(parent: Instance, frame: CFrame, rng: Random, kit: Kit)
	local height = ValleyMap.height
	local function on(x: number, z: number, up: number?): Vector3
		return (frame * CFrame.new(x, height(x, z) + (up or 0), z)).Position
	end
	local function polar(cx: number, cz: number, r: number, deg: number): (number, number)
		return cx + math.cos(math.rad(deg)) * r, cz + math.sin(math.rad(deg)) * r
	end
	-- a frame on the land at (x, z) looking along the plan's angle `deg`
	local function facing(x: number, z: number, deg: number): CFrame
		local p = on(x, z)
		local dx, dz = polar(0, 0, 1, deg)
		return CFrame.lookAt(p, p + frame:VectorToWorldSpace(Vector3.new(dx, 0, dz)))
	end
	local function steep(x: number, z: number): number
		local h = height(x, z)
		return (math.abs(height(x + 4, z) - h) + math.abs(height(x, z + 4) - h)) / 8
	end
	local function flat(x: number, z: number): boolean -- clear, and gentle enough to stand something on
		return steep(x, z) < 0.45 and wild(x, z, height(x, z))
	end
	-- `n` spots from `r0` to `r1` round (cx, cz) where `ok` says, each given to `put`
	local function around(
		cx: number,
		cz: number,
		r0: number,
		r1: number,
		n: number,
		ok: (number, number) -> boolean,
		put: (number, number) -> ()
	)
		local done, tries = 0, 0
		while done < n and tries < n * 40 do
			tries += 1
			local x, z = polar(cx, cz, rng:NextNumber(r0, r1), rng:NextNumber(0, 360))
			if ok(x, z) then
				done += 1
				put(x, z)
			end
		end
	end
	-- an upright block from the land at `base` (a world point) to `top` (a world height), turned as `turn`
	local function post(base: Vector3, top: number, size: number, turn: CFrame, colour: Color3, material: Enum.Material)
		local y0 = base.Y - 2
		return part(
			parent,
			Vector3.new(size, top - y0, size),
			CFrame.new(base.X, (y0 + top) / 2, base.Z) * turn.Rotation,
			colour,
			material
		)
	end
	-- a stone gateway across the plan's angle `deg` at (x, z), `wide` between its posts, `tall` to its lintel
	local function gateway(x: number, z: number, deg: number, wide: number, tall: number, colour: Color3): CFrame
		local look = facing(x, z, deg + 180) -- its front to the homestead
		for _, side in { -1, 1 } do
			local px, pz = polar(x, z, wide / 2, deg + 90 * side)
			local base, top = on(px, pz), look.Y + tall
			post(base, top, 6, look, colour, M.Cobblestone)
			part(parent, Vector3.new(8, 2, 8), CFrame.new(base.X, top + 1, base.Z) * look.Rotation, STONE, M.Slate)
		end
		part(
			parent,
			Vector3.new(wide + 12, 3.4, 6.4),
			look * CFrame.new(0, tall + 1.5, 0),
			colour:Lerp(STONE, 0.4),
			M.Slate
		)
		return look
	end

	-- the gates: one where each path crosses the ring of dunes, the valley's name hung under it. The bluff, the crag
	-- and the mesa stand on the ring itself: their names are on a board where their path leaves the ring road.
	local places: { { any } } = {}
	for _, g in ValleyMap.GROUNDS do
		table.insert(places, { g.deg, g.zone, g.r - ValleyMap.PAD })
	end
	for _, l in ValleyMap.LANDMARKS do
		table.insert(places, { l.deg, l.zone, l.r - l.top })
	end
	for _, place in places do
		local deg, zone, near = place[1] :: number, place[2] :: string, place[3] :: number
		if near > ValleyMap.GATES + 20 then
			local x, z = polar(0, 0, ValleyMap.GATES, deg)
			local look = gateway(x, z, deg, 30, 24, STONE_DARK)
			local board = part(parent, Vector3.new(24, 4.2, 0.8), look * CFrame.new(0, 19.6, 0), WOOD, M.WoodPlanks)
			Props.label(board, zone, WHITE, 0.6)
			for _, dx in { -8, 8 } do
				part(parent, Vector3.new(0.3, 3, 0.3), look * CFrame.new(dx, 23.2, 0), INK, M.Metal)
			end
		else
			local x, z = polar(0, 0, ValleyMap.ROAD + 18, deg)
			local look = facing(x, z, deg + 180) * CFrame.new(9, 0, 0) -- beside the path, its front to the homestead
			for _, dx in { -7, 7 } do
				pillar(parent, (look * CFrame.new(dx, 0, 0)).Position, 10, 0.45, WOOD_DARK, M.Wood)
			end
			Props.label(
				part(parent, Vector3.new(16, 3.4, 0.6), look * CFrame.new(0, 8.5, 0), WOOD, M.WoodPlanks),
				zone,
				WHITE,
				0.6
			)
		end
	end

	-- Crystal Mountain: crystals all over it, the biggest on its summit, and a ring round the Magic Library
	local peak, library = ValleyMap.PEAK, ground("library")
	local libraryWay = ValleyMap.WAYS[table.find(ValleyMap.GROUNDS, library) :: number]
	local function crystal(x: number, z: number, size: number)
		local colour = CRYSTALS[rng:NextInteger(1, #CRYSTALS)]
		local base = CFrame.new(on(x, z, -size * 0.12))
		for k = 1, 3 do
			local s = size * (if k == 1 then 1 else rng:NextNumber(0.45, 0.7))
			local lean = CFrame.Angles(
				math.rad(rng:NextNumber(-28, 28)),
				math.rad(rng:NextNumber(0, 90)),
				math.rad(rng:NextNumber(-28, 28))
			)
			local p =
				part(parent, Vector3.new(s * 0.3, s, s * 0.3), base * lean * CFrame.new(0, s * 0.4, 0), colour, M.Neon)
			p.CastShadow = false
		end
	end
	around(peak.x, peak.z, 40, peak.foot * 0.8, 34, function(x, z)
		return height(x, z) > 70
			and (x - library.x) ^ 2 + (z - library.z) ^ 2 > (ValleyMap.PAD + 10) ^ 2
			and off(x, z, libraryWay) > 16
			and x * x + z * z < (ValleyMap.HALF - 120) ^ 2
	end, function(x, z)
		crystal(x, z, rng:NextNumber(18, 42))
	end)
	crystal(peak.x, peak.z, 96)
	local home = math.deg(math.atan2(-library.z, -library.x)) -- where its path comes in
	for a = 0, 330, 30 do
		if math.abs((library.deg + 180 + a - home + 180) % 360 - 180) > 28 then
			local x, z = polar(library.x, library.z, ValleyMap.PAD + 8, library.deg + 180 + a)
			crystal(x, z, rng:NextNumber(8, 14))
		end
	end

	-- the Salt Flats: hoodoos round the track, pillars of rock with a cap
	local track = ground("track")
	around(track.x, track.z, ValleyMap.PAD + 30, ValleyMap.FLATS + 20, 14, flat, function(x, z)
		local tall, r = rng:NextNumber(18, 42), rng:NextNumber(3, 5.5)
		local base = on(x, z, -1)
		pillar(parent, base, tall, r, HOODOO, M.Sandstone)
		pillar(
			parent,
			base + Vector3.new(0, tall * 0.3, 0),
			tall * 0.25,
			r * 1.2,
			HOODOO:Lerp(RED_ROCK, 0.35),
			M.Sandstone
		)
		local cap = CFrame.new(base + Vector3.new(0, tall + r * 0.4, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		part(parent, Vector3.new(r * 3.4, r * 1.1, r * 3), cap, RED_ROCK, M.Slate)
	end)

	-- the Rock Basin: a red arch where its path comes over the rim, and a great boulder balanced on a pillar
	local gym = ground("gym")
	local ax, az = polar(0, 0, gym.r - ValleyMap.BASIN + 10, gym.deg)
	gateway(ax, az, gym.deg, 34, 32, RED_ROCK)
	for _, turn in { -120, 120, -90, 90 } do
		local x, z = polar(gym.x, gym.z, ValleyMap.BASIN - 30, gym.deg + turn)
		if flat(x, z) then
			local base = on(x, z, -1)
			pillar(parent, base, 26, 4.5, RED_ROCK, M.Slate)
			kit.ball(parent, base + Vector3.new(0, 26 + 11, 0), 24, RED_ROCK:Lerp(HOODOO, 0.3), M.Slate)
			break
		end
	end

	-- Lagoon Falls: palms round the shore, a waterfall down the cliff beyond it
	local lagoon = ValleyMap.LAGOON
	around(lagoon.x, lagoon.z, lagoon.rim - 30, lagoon.rim + 40, 16, flat, function(x, z)
		kit.palm(parent, on(x, z, -0.5), rng:NextNumber(1.0, 1.5), rng)
	end)
	local last: Vector3? = nil
	local outward =
		frame:VectorToWorldSpace(Vector3.new(math.cos(math.rad(lagoon.fall)), 0, math.sin(math.rad(lagoon.fall))))
	for d = 40, 160, 6 do
		local x, z = polar(lagoon.x, lagoon.z, d, lagoon.fall)
		if height(x, z) >= ValleyMap.LAKE then
			local p = on(x, z, 1) - outward * 5 -- hung out from the face: the terrain stands a few studs off the heights
			if last then
				local sheet = part(
					parent,
					Vector3.new(30, 1, (p - last).Magnitude + 1),
					CFrame.lookAt((last + p) / 2, p),
					FALLS,
					M.SmoothPlastic -- (Glass barely shows)
				)
				sheet.Transparency, sheet.CanCollide, sheet.CastShadow = 0.15, false, false
			else
				local foam = kit.disc(parent, frame * Vector3.new(x, ValleyMap.LAKE + 0.2, z), 34, 0.4, WHITE, M.Neon)
				foam.Transparency, foam.CanCollide = 0.45, false
			end
			last = p
		end
	end

	-- Whitestep Springs: hot pools on the white steps, some steaming
	local spring = ground("spring")
	local pools = 0
	around(spring.x, spring.z, ValleyMap.PAD + 12, ValleyMap.TERRACES - 10, 10, function(x, z)
		return steep(x, z) < 0.12 and wild(x, z, height(x, z))
	end, function(x, z)
		local d = rng:NextNumber(9, 16)
		kit.disc(parent, on(x, z, 0.3), d + 2.4, 0.5, Color3.fromRGB(246, 242, 232), M.Limestone)
		local pool = kit.disc(parent, on(x, z, 0.45), d, 0.4, HOT_POOL, M.Glass)
		pool.Transparency = 0.15
		pools += 1
		if pools % 2 == 0 then
			steam(pool)
		end
	end)

	-- Sentinel Ridge: an old fort's broken walls and towers round the Guard Yard, open to its path, pines below
	local guard = ground("guard")
	local wall, inward = ValleyMap.PAD + 18, math.deg(math.atan2(-guard.z, -guard.x))
	for a = 0, 350, 10 do
		local open = math.abs((a - inward + 180) % 360 - 180) < 22
		if not open and rng:NextNumber() < 0.72 then
			local x, z = polar(guard.x, guard.z, wall, a)
			local tall = rng:NextNumber(4, 13)
			local size = Vector3.new(math.rad(10) * wall + 0.4, tall + 2, 5) -- along the ring, up, across it
			part(parent, size, facing(x, z, a) * CFrame.new(0, tall / 2 - 1, 0), STONE_DARK, M.Cobblestone)
		end
	end
	for _, a in { 45, 135, 225, 315 } do
		local x, z = polar(guard.x, guard.z, wall, inward + a)
		local base = on(x, z, -2)
		local tall = rng:NextNumber(24, 34)
		pillar(parent, base, tall, 7, STONE_DARK, M.Cobblestone)
		for k = 0, 3 do -- what is left of its battlements
			if rng:NextNumber() < 0.75 then
				local bx, bz = polar(0, 0, 6, k * 90 + 45)
				part(parent, Vector3.new(3, 3.5, 3), base + Vector3.new(bx, tall + 1.6, bz), STONE, M.Cobblestone)
			end
		end
	end
	around(guard.x, guard.z, wall + 14, ValleyMap.RIDGE + 70, 14, flat, function(x, z)
		kit.pine(parent, on(x, z), rng:NextNumber(1.1, 1.6), rng)
	end)

	-- Titan's Hollow: two great tusks either side of the den's gate, curving in over its path
	local den = ValleyMap.DEN
	local ux, uz = math.cos(math.rad(den.deg)), math.sin(math.rad(den.deg))
	local function denAt(along: number, across: number, up: number): Vector3
		local x, z = ux * along - uz * across, uz * along + ux * across
		return frame * Vector3.new(x, up, z)
	end
	for _, side in { -1, 1 } do
		local w = den.half + 12
		local points = {
			denAt(den.face - 6, side * w, -3),
			denAt(den.face - 18, side * (w + 5), 26),
			denAt(den.face - 36, side * (w - 1), 50),
			denAt(den.face - 48, side * (w - 12), 62),
		}
		for k = 1, 3 do
			kit.bar(parent, points[k], points[k + 1], 6.2 - k * 1.3, IVORY, M.SmoothPlastic)
			kit.ball(parent, points[k + 1], (6.2 - k * 1.3) * 2, IVORY, M.SmoothPlastic) -- a smooth bend
		end
	end

	-- Drum Mesa: torches round the War Camp's parade ground
	local mesa = ValleyMap.landmark("war")
	local toward = math.deg(math.atan2(-mesa.z, -mesa.x))
	for a = 0, 330, 30 do
		if math.abs((a - toward + 180) % 360 - 180) > 20 then
			local x, z = polar(mesa.x, mesa.z, mesa.top - 4, a)
			local base = on(x, z)
			pillar(parent, base, 7, 0.4, WOOD_DARK, M.Wood)
			part(parent, Vector3.new(1.8, 0.8, 1.8), base + Vector3.new(0, 7.3, 0), INK, M.Metal)
			local flame = part(parent, Vector3.new(1, 1.6, 1), base + Vector3.new(0, 8.4, 0), FLAME, M.Neon)
			flame.CanCollide, flame.CastShadow = false, false
			if a % 60 == 0 then
				kit.glow(flame, FLAME, 18, 1.4)
			end
		end
	end

	-- Room to Grow: a board on the spare valley's empty plot, and a sealed gate in the mountains behind it
	local spare = ValleyMap.landmark("spare")
	local sign = facing(spare.x, spare.z, spare.deg + 180)
	for _, dx in { -8, 8 } do
		pillar(parent, (sign * CFrame.new(dx, 0, 0)).Position, 10, 0.5, WOOD_DARK, M.Wood)
	end
	Props.label(
		part(parent, Vector3.new(18, 3.6, 0.6), sign * CFrame.new(0, 8, 0), WOOD, M.WoodPlanks),
		spare.zone,
		WHITE,
		0.6
	)
	local sx, sz = polar(0, 0, ValleyMap.WALL - 14, spare.deg)
	local shut = gateway(sx, sz, spare.deg, 30, 36, STONE_DARK)
	part(parent, Vector3.new(24, 34, 2.4), shut * CFrame.new(0, 17, 2), WOOD_DARK, M.WoodPlanks)
	for _, y in { 7, 17, 27 } do
		part(parent, Vector3.new(24.4, 1.2, 2.8), shut * CFrame.new(0, y, 2), INK, M.Metal)
	end

	digCamp(parent, Valley.digSite(frame)) -- the Fossil Dig (decision 0180)

	-- palms all round the pond's shore
	local pond = ValleyMap.POND
	for k = 0, 21 do
		local a = math.rad(k * 360 / 22 + rng:NextNumber(-6, 6))
		local d = rng:NextNumber(pond.rim - 22, pond.rim + 30)
		local x, z = pond.x + math.cos(a) * d, pond.z + math.sin(a) * d
		if wild(x, z, height(x, z)) then
			kit.palm(parent, on(x, z, -0.5), rng:NextNumber(1.0, 1.5), rng)
		end
	end
	-- out on the land: palms on the green, acacias on the golden grass, scrub and rocks on the sand
	around(0, 0, ValleyMap.ROAD + 14, ValleyMap.WALL - 30, 60, function(x, z)
		return steep(x, z) < 0.4 and wild(x, z, height(x, z))
	end, function(x, z)
		local kind = ValleyMap.kind(x, z, height(x, z), steep(x, z))
		local roll = rng:NextNumber()
		if kind == "grass" or (kind == "sand" and roll < 0.12) then
			kit.palm(parent, on(x, z, -0.5), rng:NextNumber(0.9, 1.4), rng)
		elseif kind == "savanna" and roll < 0.45 then
			kit.acacia(parent, on(x, z, -0.3), rng:NextNumber(1.0, 1.4), rng)
		elseif roll < 0.65 then
			kit.bush(parent, on(x, z), rng:NextNumber(1.0, 1.4), rng)
		else
			kit.rock(parent, on(x, z), rng:NextNumber(3, 6), rng)
		end
	end)
	-- round each training ground (decision 0086): a border of bushes and rocks on its rim, open where its path comes in
	for _, g in ValleyMap.GROUNDS do
		local open = math.deg(math.atan2(-g.z, -g.x))
		for a = 0, 359, 9 do
			local r = ValleyMap.PAD + 2 + rng:NextNumber(-3, 5)
			local x, z = g.x + math.cos(math.rad(a)) * r, g.z + math.sin(math.rad(a)) * r
			if math.abs((a - open + 180) % 360 - 180) > 16 and not ValleyMap.water(x, z, height(x, z)) then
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
