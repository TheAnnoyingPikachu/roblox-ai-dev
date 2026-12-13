--!strict
-- The moving show of every coat (decision 0181), about any creature the server marks "CoatShow": what circles it,
-- floats over it or runs round its feet, and the colour its glowing pieces take. Built and moved on this client
-- only; display only.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local FAR = 150 -- studs from the camera past which a show is put away
local MOST = 16 -- shows at once. shortcut: first come, not nearest; sort by distance if a crowd of coats shows it

type Step = (t: number, frame: CFrame) -> () -- `frame` is the hit box's: its middle, facing as the animal does
type Build = (folder: Folder, size: Vector3, light: PointLight, model: Model) -> Step
type Show = { folder: Folder, step: Step }

local shows: { [Model]: Show } = {}
local count = 0
local home = Instance.new("Folder")
home.Name = "CoatShows"
home.Parent = workspace

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function part(parent: Instance, size: Vector3, colour: Color3, material: Enum.Material?, ball: boolean?): Part
	local p = Instance.new("Part")
	p.Shape = if ball then Enum.PartType.Ball else Enum.PartType.Block
	p.Size, p.Color, p.Material = size, colour, material or Enum.Material.Neon
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Parent = parent
	return p
end

local function orb(parent: Instance, across: number, colour: Color3): Part
	return part(parent, Vector3.one * across, colour, nil, true)
end

-- A point that beams and lights hang from.
local function unseen(parent: Instance): Part
	local p = part(parent, Vector3.one * 0.1, Color3.new())
	p.Transparency = 1
	return p
end

local function tail(p: BasePart, width: number, colours: ColorSequence, seconds: number)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(0, width / 2, 0), Vector3.new(0, -width / 2, 0)
	a.Parent, b.Parent = p, p
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Color, trail.Lifetime, trail.LightEmission = colours, seconds, 1
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.FaceCamera = true
	trail.Parent = p
end

-- A bowed beam on `holder` between two places, each given as a CFrame whose right is the way the beam leaves it.
local function beam(holder: BasePart, from: CFrame, to: CFrame, bow: number, width: number, colour: Color3)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.CFrame, b.CFrame = from, to
	a.Parent, b.Parent = holder, holder
	local made = Instance.new("Beam")
	made.Attachment0, made.Attachment1 = a, b
	made.CurveSize0, made.CurveSize1 = bow, bow
	made.Width0, made.Width1, made.Segments = width, width, 20
	made.Color, made.LightEmission, made.FaceCamera = ColorSequence.new(colour), 1, true
	made.Transparency = NumberSequence.new(0.2)
	made.Parent = holder
	return made
end

-- A ring of `radius` round `holder`, level with it: two half circles.
local function ring(holder: BasePart, radius: number, width: number, colour: Color3)
	local from = CFrame.fromMatrix(Vector3.new(radius, 0, 0), Vector3.zAxis, Vector3.yAxis)
	local to = CFrame.fromMatrix(Vector3.new(-radius, 0, 0), -Vector3.zAxis, Vector3.yAxis)
	for _, side in { 1, -1 } do
		beam(holder, from, to, side * radius * 4 / 3, width, colour)
	end
end

-- A ring on the ground round the animal's feet.
local function footRing(folder: Folder, size: Vector3, colour: Color3, width: number): Step
	local holder = unseen(folder)
	ring(holder, math.max(size.X, size.Z) * 0.55, size.Y * width, colour)
	return function(t, frame)
		holder.CFrame = CFrame.new(frame.Position - Vector3.new(0, size.Y / 2 - 0.2, 0)) * CFrame.Angles(0, t * 0.6, 0)
	end
end

local function circle(a: number, radius: number, lift: number): Vector3
	return Vector3.new(math.cos(a) * radius, lift, math.sin(a) * radius)
end

local SHOWS: { [string]: Build } = {}

-- Six arched bands over the back, and two comets winding round with rainbow tails.
SHOWS.rainbow = function(folder, size, light)
	local tall, radius = size.Y, math.max(size.X, size.Z) * 0.62
	local stripes = {}
	for i, hue in { 0, 0.09, 0.16, 0.36, 0.6, 0.78 } do
		stripes[i] = ColorSequenceKeypoint.new((i - 1) / 5, Color3.fromHSV(hue, 0.85, 1))
	end
	local arch = unseen(folder)
	for i, stripe in stripes do
		local r = size.Z * 0.55 - (i - 1) * tall * 0.04
		local band = beam(
			arch,
			CFrame.fromMatrix(Vector3.new(0, 0, r), Vector3.yAxis, Vector3.xAxis),
			CFrame.fromMatrix(Vector3.new(0, 0, -r), -Vector3.yAxis, Vector3.xAxis),
			r * 1.3,
			tall * 0.045,
			stripe.Value
		)
		band.LightEmission = 0.25
	end
	local comets = {}
	for k = 1, 2 do
		comets[k] = orb(folder, tall * 0.075, Color3.new(1, 1, 1))
		tail(comets[k], tall * 0.13, ColorSequence.new(stripes), 0.9)
	end
	light.Parent = arch
	return function(t, frame)
		-- across the viewer's line of sight: seen from the animal's front the arch was a stick
		local towards = (workspace.CurrentCamera.CFrame.Position - frame.Position) * Vector3.new(1, 0, 1)
		if towards.Magnitude > 0.1 then
			arch.CFrame = CFrame.lookAlong(frame.Position + Vector3.new(0, tall * 0.2, 0), towards.Unit)
				* CFrame.Angles(0, math.pi / 2, 0)
		end
		light.Color = Color3.fromHSV(t * 0.2 % 1, 0.5, 1)
		for k, comet in comets do
			local lift = math.sin(t * 1.3 + k * math.pi) * tall * 0.38
			comet.CFrame = CFrame.new(frame.Position + circle(t * 2.2 + k * math.pi, radius, lift))
		end
	end
end

-- Three fireballs and a ring of fire, the light flickering.
SHOWS.ember = function(folder, size, light)
	local tall, radius = size.Y, math.max(size.X, size.Z) * 0.6
	local ground = footRing(folder, size, rgb(255, 110, 20), 0.11)
	local balls = {}
	for k = 1, 3 do
		balls[k] = orb(folder, tall * 0.1, rgb(255, 170, 40))
		tail(balls[k], tall * 0.11, ColorSequence.new(rgb(255, 220, 90), rgb(190, 20, 0)), 0.55)
	end
	light.Color, light.Parent = rgb(255, 130, 40), balls[1]
	return function(t, frame)
		ground(t, frame)
		light.Brightness = 1.8 + math.noise(t * 9, 0.3, 0) * 1.4
		for k, ball in balls do
			local a = t * (1.1 + k * 0.25) + k * 2.1
			local lift = math.sin(a * 1.7 + k) * tall * 0.3
			ball.CFrame = CFrame.new(frame.Position + circle(a, radius, lift))
		end
	end
end

-- Six ice shards in a slow ring over a ring of rime.
SHOWS.frost = function(folder, size, light)
	local tall, radius = size.Y, math.max(size.X, size.Z) * 0.62
	local ground = footRing(folder, size, rgb(205, 242, 255), 0.09)
	local shards = {}
	for k = 1, 6 do
		local long = tall * (if k % 2 == 0 then 0.17 else 0.27)
		shards[k] = part(folder, Vector3.new(tall * 0.055, long, tall * 0.055), rgb(176, 232, 255))
		shards[k].Transparency = 0.15
		tail(shards[k], tall * 0.04, ColorSequence.new(rgb(230, 250, 255), rgb(120, 180, 255)), 0.5)
	end
	light.Color, light.Parent = rgb(170, 220, 255), shards[1]
	return function(t, frame)
		ground(t, frame)
		for k, shard in shards do
			local a = t * 0.55 + k * math.pi / 3
			local lift = math.sin(t * 1.4 + k) * tall * 0.07
			shard.CFrame = CFrame.new(frame.Position + circle(a, radius, lift))
				* CFrame.Angles(0, -a, math.rad(16))
				* CFrame.Angles(0, t * 1.6 + k, 0)
		end
	end
end

-- A small stormcloud overhead that strikes the ground, and sparks racing round.
SHOWS.storm = function(folder, size, light)
	local tall, radius = size.Y, math.max(size.X, size.Z) * 0.58
	local PIECES, EVERY, FOR = 5, 0.8, 0.16
	local heart = unseen(folder)
	heart.Size = Vector3.new(tall * 0.8, tall * 0.08, tall * 0.45) -- where the cloud's smoke is born
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Shape, smoke.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
	smoke.Color = ColorSequence.new(rgb(158, 166, 196), rgb(70, 76, 108))
	smoke.Size = NumberSequence.new(tall * 0.2, tall * 0.28)
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.12),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Lifetime, smoke.Rate, smoke.Speed = NumberRange.new(1.4), 34, NumberRange.new(0, tall * 0.03)
	smoke.RotSpeed, smoke.Rotation = NumberRange.new(-30, 30), NumberRange.new(0, 360)
	smoke.LightEmission, smoke.LightInfluence, smoke.LockedToPart = 0, 0, true
	smoke.Parent = heart
	local bolt = {}
	for k = 1, PIECES do
		bolt[k] = part(folder, Vector3.one * 0.1, rgb(255, 250, 160))
	end
	local sparks = {}
	for k = 1, 3 do
		sparks[k] = orb(folder, tall * 0.06, rgb(190, 235, 255))
		tail(sparks[k], tall * 0.05, ColorSequence.new(rgb(255, 255, 200), rgb(60, 130, 255)), 0.25)
	end
	light.Color, light.Parent = rgb(150, 200, 255), heart
	local struck = -1
	return function(t, frame)
		local cloud = frame.Position + Vector3.new(0, tall * 0.85 + math.sin(t * 1.5) * tall * 0.03, 0)
		heart.CFrame = CFrame.new(cloud)
		local n = math.floor(t / EVERY)
		local lit = t % EVERY < FOR
		if lit and struck ~= n then
			struck = n
			local rand = Random.new(n)
			local ground = frame.Position
				+ circle(rand:NextNumber(0, math.pi * 2), radius * rand:NextNumber(0.6, 1.1), -size.Y / 2)
			local last = cloud
			for k, piece in bolt do
				local jag = if k == PIECES then Vector3.zero else rand:NextUnitVector() * tall * 0.14
				local to = cloud:Lerp(ground, k / PIECES) + jag
				piece.Size = Vector3.new(tall * 0.03, tall * 0.03, (to - last).Magnitude)
				piece.CFrame = CFrame.lookAt((last + to) / 2, to)
				last = to
			end
		end
		for _, piece in bolt do
			piece.Transparency = if lit then 0 else 1
		end
		light.Brightness = if lit then 4 else 0.8
		for k, spark in sparks do
			local a = t * 4.2 + k * 2.1
			local jitter = math.noise(t * 11, k * 7.3, 0) * tall * 0.25
			spark.CFrame = CFrame.new(frame.Position + circle(a, radius, (k - 2) * tall * 0.22 + jitter))
		end
	end
end

-- Five shards of black glass tumbling slowly, edged by violet trails.
SHOWS.obsidian = function(folder, size, light)
	local tall, radius = size.Y, math.max(size.X, size.Z) * 0.62
	local ground = footRing(folder, size, rgb(132, 40, 210), 0.07)
	local shards = {}
	for k = 1, 5 do
		local across = Vector3.new(tall * 0.1, tall * 0.34, tall * 0.1) * (if k % 2 == 0 then 0.72 else 1)
		local blade = part(folder, across, rgb(22, 8, 38)) -- Neon this dark stays black under any sky
		local seam = part(folder, Vector3.new(across.X * 0.16, across.Y * 0.92, across.Z * 0.16), rgb(214, 110, 255))
		tail(blade, tall * 0.05, ColorSequence.new(rgb(222, 120, 255), rgb(60, 0, 120)), 0.5)
		shards[k] = { blade = blade, seam = seam, out = Vector3.new(across.X / 2, 0, across.Z / 2) }
	end
	light.Color, light.Parent = rgb(170, 80, 255), shards[1].blade
	return function(t, frame)
		ground(t, frame)
		for k, shard in shards do
			local a = t * 0.7 + k * math.pi * 0.4
			local lift = math.sin(t * 1.1 + k * 1.7) * tall * 0.2
			shard.blade.CFrame = CFrame.new(frame.Position + circle(a, radius, lift))
				* CFrame.Angles(0, t * 1.2 + k, math.rad(14))
			shard.seam.CFrame = shard.blade.CFrame * CFrame.new(shard.out) -- down one of its corners
		end
	end
end

-- Leaves spiralling up, fireflies wandering and a ring of vine.
SHOWS.verdant = function(folder, size, light)
	local tall, radius = size.Y, math.max(size.X, size.Z) * 0.62
	local ground = footRing(folder, size, rgb(94, 200, 60), 0.09)
	local greens = { rgb(72, 164, 48), rgb(134, 198, 56), rgb(44, 122, 46), rgb(196, 214, 66) }
	local leaves = {}
	for k = 1, 9 do
		local leaf = Vector3.new(tall * 0.15, tall * 0.015, tall * 0.085)
		leaves[k] = part(folder, leaf, greens[k % 4 + 1], Enum.Material.SmoothPlastic)
	end
	local flies = {}
	for k = 1, 4 do
		flies[k] = orb(folder, tall * 0.035, rgb(255, 244, 120))
		tail(flies[k], tall * 0.025, ColorSequence.new(rgb(255, 244, 120)), 0.3)
	end
	light.Color, light.Parent = rgb(190, 255, 110), flies[1]
	return function(t, frame)
		ground(t, frame)
		for k, leaf in leaves do
			local rise = (t * 0.22 + k / 9) % 1 -- 0 at the feet, 1 above the head
			local a = t * 1.3 + k * 2.4
			leaf.CFrame = CFrame.new(
				frame.Position + circle(a, radius * (1.05 - rise * 0.35), (rise - 0.5) * tall * 1.3)
			) * CFrame.Angles(math.sin(t * 3 + k) * 0.6, -a, math.sin(t * 2 + k) * 0.6)
			leaf.Transparency = math.max(0, rise - 0.8) * 5 -- fades out at the top
		end
		for k, fly in flies do
			local at = Vector3.new(
				math.noise(t * 0.5, k * 3.1, 0) * size.X * 2,
				math.noise(t * 0.5, k * 5.7, 1) * tall,
				math.noise(t * 0.5, k * 9.2, 2) * size.Z * 1.6
			)
			fly.CFrame = CFrame.new(frame * at)
		end
	end
end

-- A halo over the head and five gold coins spinning round.
SHOWS.gilded = function(folder, size, light)
	local tall, radius = size.Y, math.max(size.X, size.Z) * 0.62
	local halo = unseen(folder)
	ring(halo, tall * 0.2, tall * 0.055, rgb(255, 208, 60))
	local coins = {}
	for k = 1, 5 do
		local across = Vector3.new(tall * 0.025, tall * 0.14, tall * 0.14)
		local coin = part(folder, across, rgb(255, 188, 30), Enum.Material.Metal)
		coin.Shape, coin.Reflectance = Enum.PartType.Cylinder, 0.3
		tail(coin, tall * 0.05, ColorSequence.new(rgb(255, 244, 170), rgb(255, 180, 20)), 0.35)
		coins[k] = coin
	end
	light.Color, light.Parent = rgb(255, 206, 80), halo
	return function(t, frame)
		-- over the front of the animal, where its head is
		local head = frame * CFrame.new(0, tall * 0.62 + math.sin(t * 2) * tall * 0.03, -size.Z * 0.28)
		halo.CFrame = head * CFrame.Angles(math.rad(-12), t, 0)
		for k, coin in coins do
			local a = t * 0.9 + k * math.pi * 0.4
			local lift = math.sin(t * 1.8 + k * 1.3) * tall * 0.16 - tall * 0.05
			coin.CFrame = CFrame.new(frame.Position + circle(a, radius, lift)) * CFrame.Angles(0, t * 4 + k, 0)
		end
	end
end

-- Three spirit wisps drifting in figures of eight, over a pale ring.
SHOWS.spectral = function(folder, size, light)
	local tall = size.Y
	local ground = footRing(folder, size, rgb(110, 255, 220), 0.06)
	local wisps = {}
	for k = 1, 3 do
		wisps[k] = orb(folder, tall * 0.1, rgb(175, 255, 232))
		wisps[k].Transparency = 0.25
		tail(wisps[k], tall * 0.12, ColorSequence.new(rgb(196, 255, 240), rgb(20, 90, 140)), 1.3)
	end
	light.Color, light.Parent = rgb(130, 255, 220), wisps[1]
	return function(t, frame)
		ground(t, frame)
		light.Brightness = 1.2 + math.sin(t * 2) * 0.6
		for k, wisp in wisps do
			local a = t * 0.9 + k * math.pi * 2 / 3
			local at = Vector3.new(
				math.sin(a) * size.X * 1.05,
				math.sin(a * 2 + k) * tall * 0.34 + tall * 0.08,
				math.sin(a * 2) * size.Z * 0.42
			)
			wisp.CFrame = CFrame.new(frame * at)
		end
	end
end

-- A ringed planet and three comets.
SHOWS.galaxy = function(folder, size, light, model)
	local tall, radius = size.Y, math.max(size.X, size.Z) * 0.6
	local planet = orb(folder, tall * 0.17, rgb(150, 105, 255))
	ring(planet, tall * 0.195, tall * 0.04, rgb(150, 225, 255))
	local comets = {}
	for k, colour in { Color3.new(1, 1, 1), rgb(110, 225, 255), rgb(255, 130, 225) } do
		comets[k] = orb(folder, tall * 0.07, colour)
		tail(comets[k], tall * 0.075, ColorSequence.new(colour, rgb(90, 40, 190)), 0.7)
	end
	light.Color, light.Parent = planet.Color, planet
	return function(t, frame)
		local lift = tall * 0.34 + math.sin(t * 1.1) * tall * 0.06
		-- tilted and turning: the planet's ring goes with it
		planet.CFrame = CFrame.new(frame.Position + circle(t * 0.55, radius, lift))
			* CFrame.Angles(0, t * 0.7, 0)
			* CFrame.Angles(math.rad(24), 0, math.rad(14))
		for k, comet in comets do
			local a = t * (1.5 - k * 0.22) + k * 2.1
			local at =
				circle(a, radius * (0.86 + k * 0.09), (-0.3 + k * 0.2) * tall + math.sin(a * 2 + k) * tall * 0.06)
			comet.CFrame = CFrame.new(frame.Position + at)
		end
		light.Brightness = 1.2 + math.sin(t * 2.6) * 0.5
		for i, d in model:GetChildren() do -- its glowing pieces shine like a nebula
			if d:IsA("MeshPart") and d.Material == Enum.Material.Neon then
				d.Color = Color3.fromHSV(0.55 + (math.sin(t * 0.9 + i) + 1) * 0.15, 0.7, 1)
			end
		end
	end
end

-- Six cut crystals turning, and the outline turning through the colours with them.
SHOWS.prismatic = function(folder, size, light, model)
	local tall, radius = size.Y, math.max(size.X, size.Z) * 0.6
	local crystals = {}
	for k = 1, 6 do
		local across = tall * (if k % 2 == 0 then 0.085 else 0.12)
		crystals[k] = part(folder, Vector3.one * across, Color3.fromHSV(k / 6, 0.6, 1))
		crystals[k].Transparency = 0.12
		tail(crystals[k], across * 0.7, ColorSequence.new(crystals[k].Color, Color3.new(1, 1, 1)), 0.28)
	end
	light.Parent = crystals[1]
	return function(t, frame)
		for k, crystal in crystals do
			local a = t * 0.75 + k * math.pi / 3
			local lift = (if k % 2 == 0 then 0.22 else -0.02) * tall + math.sin(a * 2 + k) * tall * 0.06
			crystal.Color = Color3.fromHSV((t * 0.22 + k / 6) % 1, 0.55, 1)
			-- a cube stood on its corner, turning: a diamond from every side
			crystal.CFrame = CFrame.new(frame.Position + circle(a, radius, lift))
				* CFrame.Angles(0, t * 2.4 + k, 0)
				* CFrame.Angles(math.rad(45), 0, math.rad(35.26))
		end
		local colour = Color3.fromHSV(t * 0.22 % 1, 0.45, 1)
		light.Color = colour
		local outline = model:FindFirstChild("Coat")
		if outline and outline:IsA("Highlight") then
			outline.OutlineColor = colour
		end
	end
end

-- What a coat's glowing pieces take; rainbow and prismatic cycle (Creatures.client), galaxy does above.
local NEON: { [string]: Color3 } = {
	ember = rgb(255, 130, 30),
	frost = rgb(170, 230, 255),
	storm = rgb(255, 240, 120),
	obsidian = rgb(190, 90, 255),
	verdant = rgb(150, 240, 90),
	gilded = rgb(255, 200, 60),
	spectral = rgb(150, 255, 225),
}

local function drop(model: Model)
	local show = shows[model]
	if show then
		show.folder:Destroy()
		shows[model] = nil
		count -= 1
	end
end

-- A show for `model`, sized by its hit box.
local function build(model: Model, kind: string, hit: BasePart)
	local make = SHOWS[kind]
	if make == nil or count >= MOST then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = kind
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Shadows = math.min(hit.Size.Y * 2.5, 24), 1.4, false
	shows[model] = { folder = folder, step = make(folder, hit.Size, light, model) }
	count += 1
	folder.Parent = home
	local tint = NEON[kind]
	if tint then
		for _, d in model:GetChildren() do
			if d:IsA("MeshPart") and d.Material == Enum.Material.Neon then
				d.Color = tint
			end
		end
	end
end

CollectionService:GetInstanceRemovedSignal("Creature"):Connect(function(model)
	drop(model :: Model)
end)

RunService.RenderStepped:Connect(function()
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	local t = os.clock()
	for _, instance in CollectionService:GetTagged("Creature") do
		local model = instance :: Model
		local kind = model:GetAttribute("CoatShow")
		if type(kind) ~= "string" then
			continue
		end
		local hit = model:FindFirstChild("Hit") :: BasePart?
		if
			hit == nil
			or not model:IsDescendantOf(workspace)
			or (hit.Position - camera.CFrame.Position).Magnitude > FAR
		then
			drop(model)
			continue
		end
		if shows[model] == nil then
			build(model, kind, hit)
		end
		local show = shows[model]
		if show then
			show.step(t, hit.CFrame)
		end
	end
end)
