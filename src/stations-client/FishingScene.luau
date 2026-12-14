--!strict
-- What a player sees at their Fishing Hole while they fish (decision 0189): the rod and line, the float, the shapes
-- stirring under the pond, splashes and rings, and what comes up out of the water. Everything is this client's own,
-- made of parts in one folder that `stop` takes away. It draws only: HudFishing decides what happens.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Scene = {}

local V = Vector3.new
local RGB = Color3.fromRGB
local UP = Vector3.yAxis
local ROD = 7 -- studs
local SEGMENTS = 8
local INK, WOOD, BAND = RGB(58, 36, 16), RGB(154, 90, 44), RGB(255, 194, 58)
local SHADOW = RGB(8, 34, 58)
local SIZES = { 3.6, 4.6, 5.6, 7, 8.6 } -- a shadow's width by the catch's tier
local rng = Random.new()

local folder: Folder? = nil
local water = 0
local origin = CFrame.identity -- at the pond's face below the jetty's end, looking out
local rod: { BasePart } = {}
local tipPart: BasePart, floatRed: BasePart, floatTop: BasePart, floatStick: BasePart
local line: Beam
local from: Attachment, to: Attachment
local aimRing: any
type Drop = { part: BasePart, v: Vector3, life: number }
local drops: { Drop } = {}
type Ring = { part: BasePart, stroke: UIStroke, age: number, size: number }
local rings: { Ring } = {}
type Shape = {
	discs: { BasePart },
	glints: { BasePart },
	at: Vector3,
	to: Vector3,
	way: Vector3,
	size: number,
	next: number,
}
local ambient: { Shape } = {}
local biter: Shape? = nil
local nextDrop, nextRing, clock = 0, 0, 0

local function part(size: Vector3, color: Color3, parent: Instance?, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size, p.Color, p.Material = size, color, material or Enum.Material.SmoothPlastic
	p.Parent = parent or folder
	return p
end

local function mesh(p: BasePart, kind: Enum.MeshType)
	local m = Instance.new("SpecialMesh")
	m.MeshType = kind
	m.Parent = p
end

local function ball(size: Vector3, color: Color3, parent: Instance?, material: Enum.Material?): Part
	local p = part(size, color, parent, material)
	mesh(p, Enum.MeshType.Sphere)
	return p
end

-- A flat oval lying on the water (a sphere mesh takes the part's shape; a cylinder mesh only draws circles).
local function disc(wide: number, long: number, color: Color3, clear: number): Part
	local p = part(V(wide, 0.06, long), color)
	mesh(p, Enum.MeshType.Sphere)
	p.Transparency = clear
	return p
end

local function ringPart(color: Color3): Ring
	local p = part(V(1, 0.05, 1), color)
	p.Transparency = 1
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.CanvasSize, gui.LightInfluence =
		Enum.NormalId.Top, Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(256, 256), 0
	gui.Parent = p
	local face = Instance.new("Frame")
	face.BackgroundTransparency, face.AnchorPoint, face.Position, face.Size =
		1, Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.new(1, -20, 1, -20)
	face.Parent = gui
	local round = Instance.new("UICorner")
	round.CornerRadius, round.Parent = UDim.new(0.5, 0), face
	local stroke = Instance.new("UIStroke")
	stroke.Thickness, stroke.Color, stroke.Transparency, stroke.Parent = 9, color, 1, face
	return { part = p, stroke = stroke, age = 9, size = 1 }
end

-- A fish's shadow under the water: a long body and, behind it, its tail.
local function shape(size: number): Shape
	return {
		discs = { disc(size * 0.58, size * 1.35, SHADOW, 0.55), disc(size * 0.55, size * 0.36, SHADOW, 0.6) },
		glints = {},
		at = V(0, 0, 0),
		to = V(0, 0, 0),
		way = V(0, 0, -1),
		size = size,
		next = 0,
	}
end

local function glints(s: Shape, n: number, color: Color3)
	for _ = 1, n do
		local g = part(V(0.3, 0.3, 0.3), color, folder, Enum.Material.Neon)
		mesh(g, Enum.MeshType.Sphere)
		table.insert(s.glints, g)
	end
end

local function drop(s: Shape)
	for _, p in s.discs do
		p:Destroy()
	end
	for _, p in s.glints do
		p:Destroy()
	end
end

-- A spot on the pond: `out` studs beyond the jetty's end, `side` studs to the right of it.
function Scene.spot(out: number, side: number): Vector3
	return (origin * CFrame.new(side, 0, -out)).Position
end

local function somewhere(): Vector3
	return Scene.spot(rng:NextNumber(9, 32), rng:NextNumber(-14, 14))
end

-- Draws `s` heading the way it last moved (`way`, when that is far enough to say), its tail beating.
local function showShape(s: Shape, lift: number, fade: number, way: Vector3)
	local flat = V(way.X, 0, way.Z)
	if flat.Magnitude > 0.3 then
		s.way = flat.Unit
	end
	local here = V(s.at.X, water + lift, s.at.Z)
	local face = CFrame.lookAt(here, here + s.way)
	local body, tail = s.discs[1], s.discs[2]
	body.CFrame = face
	tail.CFrame = face
		* CFrame.new(0, 0.02, s.size * 0.62)
		* CFrame.Angles(0, math.sin(clock * 5 + s.size) * 0.5, 0)
		* CFrame.new(0, 0, s.size * 0.17)
	body.Transparency = 1 - 0.45 * fade
	tail.Transparency = 1 - 0.4 * fade
	for j, g in s.glints do
		local a = clock * 1.3 + j * 6.28 / #s.glints
		g.Position = V(
			s.at.X + math.cos(a) * s.size * 0.4,
			water + 0.45 + 0.2 * math.sin(clock * 4 + j * 2),
			s.at.Z + math.sin(a) * s.size * 0.3
		)
		g.Transparency = 1 - fade
	end
end

function Scene.splash(at: Vector3, n: number, force: number, color: Color3?)
	for _ = 1, n do
		nextDrop = nextDrop % #drops + 1
		local d = drops[nextDrop]
		d.part.Position, d.part.Color, d.part.Transparency = at, color or RGB(234, 250, 255), 0
		d.v = V(rng:NextNumber(-0.45, 0.45), rng:NextNumber(0.5, 1), rng:NextNumber(-0.45, 0.45)) * force
		d.life = rng:NextNumber(0.5, 1.1)
	end
end

function Scene.ripple(at: Vector3, size: number)
	nextRing = nextRing % #rings + 1
	local r = rings[nextRing]
	r.part.Position, r.age, r.size = V(at.X, water + 0.22, at.Z), 0, size
end

-- Sets the scene up at the jetty's end `spot` (the prompt's part), whose pond face is at height `surface`.
function Scene.start(spot: BasePart, surface: number)
	Scene.stop()
	local look = spot.CFrame.LookVector * V(1, 0, 1)
	water = surface
	origin =
		CFrame.lookAt(V(spot.Position.X, surface, spot.Position.Z), V(spot.Position.X, surface, spot.Position.Z) + look)
	local f = Instance.new("Folder")
	f.Name = "Fishing"
	f.Parent = Workspace
	folder = f

	rod = {}
	for i = 1, SEGMENTS do
		local p = part(V(1, 0.3, 0.3), if i <= 2 then INK else WOOD, folder, Enum.Material.Wood)
		p.Shape = Enum.PartType.Cylinder
		rod[i] = p
	end
	tipPart = part(V(0.2, 0.2, 0.2), BAND)
	floatRed = ball(V(0.8, 0.8, 0.8), RGB(224, 72, 60))
	floatTop = ball(V(0.66, 0.5, 0.66), RGB(255, 255, 255))
	floatStick = part(V(0.1, 0.7, 0.1), INK)
	from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Parent, to.Parent = tipPart, floatRed
	line = Instance.new("Beam")
	line.Attachment0, line.Attachment1 = from, to
	line.Width0, line.Width1, line.FaceCamera, line.Segments = 0.09, 0.09, true, 18
	line.LightInfluence, line.Transparency = 0.3, NumberSequence.new(0.05)
	line.Parent = tipPart

	drops = {}
	for i = 1, 90 do
		local p = ball(V(0.24, 0.24, 0.24), RGB(234, 250, 255))
		p.Transparency = 1
		drops[i] = { part = p, v = V(0, 0, 0), life = 0 }
	end
	rings = {}
	for i = 1, 14 do
		rings[i] = ringPart(RGB(255, 255, 255))
	end
	aimRing = ringPart(RGB(255, 214, 90))

	ambient = {}
	for i, size in { 3.4, 4.8, 6.6 } do
		local s = shape(size)
		if i > 1 then
			glints(s, if i == 3 then 4 else 2, if i == 3 then BAND else RGB(207, 242, 255))
		end
		s.at = somewhere()
		s.to = s.at
		ambient[i] = s
	end
end

function Scene.stop()
	if folder then
		folder:Destroy()
	end
	folder, biter, ambient, drops, rings, rod = nil, nil, {}, {}, {}, {}
end

-- The rod in `hand`, pointing along `dir` and bent towards `pull` by `bend` (0 to 1). Returns where its tip is.
function Scene.rod(hand: Vector3, dir: Vector3, bend: number, pull: Vector3, visible: boolean): Vector3
	local towards = (pull - hand).Unit
	local mid = hand + dir * ROD * 0.62
	local tip = hand + dir * ROD + (towards - dir) * ROD * 0.34 * bend
	local last = hand
	for i, p in rod do
		local t = i / SEGMENTS
		local u = 1 - t
		local at = hand * (u * u) + mid * (2 * u * t) + tip * (t * t)
		local d = at - last
		local thick = 0.34 - i * 0.028
		p.Size = V(d.Magnitude + 0.04, thick, thick)
		p.CFrame = CFrame.lookAt(last + d / 2, at) * CFrame.Angles(0, math.rad(90), 0)
		p.Transparency = if visible then 0 else 1
		last = at
	end
	tipPart.Position = tip
	tipPart.Transparency = if visible then 0 else 1
	return tip
end

-- The float at `at` and the line to it from the rod's tip, sagging `sag` studs and as red as it is strained.
function Scene.float(at: Vector3, sag: number, strain: number, visible: boolean)
	local far = math.clamp((at - tipPart.Position).Magnitude / 18, 1, 2)
	floatRed.Size = V(0.8, 0.8, 0.8) * far
	floatTop.Size = V(0.66, 0.5, 0.66) * far
	floatStick.Size = V(0.1, 0.7, 0.1) * far
	floatRed.Position = at
	floatTop.Position = at + V(0, 0.22 * far, 0)
	floatStick.Position = at + V(0, 0.7 * far, 0)
	for _, p in { floatRed, floatTop, floatStick } do
		p.Transparency = if visible then 0 else 1
	end
	line.Enabled = visible
	-- the beam bends along each attachment's right vector: point both down
	from.WorldCFrame = CFrame.fromMatrix(tipPart.Position, -UP, Vector3.xAxis)
	to.WorldCFrame = CFrame.fromMatrix(at + V(0, 0.3 * far, 0), -UP, Vector3.xAxis)
	line.CurveSize0, line.CurveSize1 = sag, -sag
	line.Color = ColorSequence.new(RGB(255, 255, 255):Lerp(RGB(235, 40, 30), strain))
end

function Scene.aim(at: Vector3?, pulse: number)
	local r = aimRing
	if r == nil then
		return
	end
	r.stroke.Transparency = if at then 0.1 else 1
	if at then
		local w = 2.6 * pulse
		r.part.Size = V(w, 0.05, w)
		r.part.Position = V(at.X, water + 0.25, at.Z)
	end
end

-- The shape that has come for the bait, sized by the catch's `tier`: it rises from the deep `close` of the way
-- (0 to 1) from where it started to `at`, heading `way` (or the way it is swimming). Nil `at` takes it away.
function Scene.biter(tier: number?, at: Vector3?, close: number, way: Vector3?)
	if tier == nil or at == nil then
		if biter then
			drop(biter)
			biter = nil
		end
		return
	end
	local s = biter
	if s == nil then
		s = shape(SIZES[tier] or 4)
		if tier >= 2 then
			glints(s, if tier >= 4 then 6 else 2, if tier >= 4 then BAND else RGB(207, 242, 255))
		end
		s.at = at + (origin.LookVector * 7) + V(rng:NextNumber(-5, 5), 0, 0)
		biter = s
	end
	s.to = at
	local t = close * close
	showShape(s, 0.14, math.clamp(close * 2, 0, 1), way or at - s.at)
	s.at = s.at:Lerp(at, math.clamp(0.02 + t * 0.2, 0, 1))
end

function Scene.update(dt: number)
	if folder == nil then
		return
	end
	clock += dt
	for _, s in ambient do
		if clock > s.next then
			s.to, s.next = somewhere(), clock + rng:NextNumber(5, 9)
		end
		local d = s.to - s.at
		s.at = s.at:Lerp(s.to, math.min(1, dt * 0.14))
		showShape(s, 0.1, if biter then 0.4 else 1, d)
		if rng:NextNumber() < dt * 0.4 then
			Scene.ripple(s.at + V(rng:NextNumber(-1.5, 1.5), 0, rng:NextNumber(-1.5, 1.5)), rng:NextNumber(0.6, 1.2))
		end
	end
	for _, d in drops do
		if d.life > 0 then
			d.life -= dt
			d.v -= V(0, 26 * dt, 0)
			d.part.Position += d.v * dt
			if d.life <= 0 then
				d.part.Transparency = 1
			end
		end
	end
	for _, r in rings do
		if r.age < 1.2 then
			r.age += dt
			local w = 0.6 + r.age * r.size * 3.4
			local at = r.part.Position
			r.part.Size = V(w, 0.05, w)
			r.part.Position = at
			r.stroke.Transparency = math.clamp(0.25 + r.age / 1.2, 0, 1)
		end
	end
end

-- What comes up ------------------------------------------------------------------------------------------------
export type Catch = {
	draw: (cf: CFrame) -> (), -- stands it at `cf` (its middle)
	open: (t: number) -> (), -- 0 shut to 1 open
	height: number,
}

local function egg(id: string): Catch?
	local portraits = ReplicatedStorage:FindFirstChild("Portraits")
	local source = portraits and portraits:FindFirstChild(`egg_{id}`)
	if source == nil or not source:IsA("Model") then
		return nil
	end
	local model = source:Clone()
	model:ScaleTo(model:GetScale() * 3.2 / model:GetExtentsSize().Y)
	local middle = model:GetBoundingBox()
	local offset = middle:ToObjectSpace(model:GetPivot())
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
		end
	end
	model.Parent = folder
	local at = CFrame.identity
	local wob = 0
	return {
		draw = function(cf)
			at = cf
			model:PivotTo(cf * CFrame.Angles(0, 0, wob) * offset)
		end,
		open = function(t)
			wob = math.sin(t * 30) * 0.22 * (1 - t)
			model:PivotTo(at * CFrame.Angles(0, 0, wob) * offset)
		end,
		height = 3.2,
	}
end

-- A thing built of parts: each at its own place within it, moved together; `move` shifts some as it opens.
local function built(
	height: number,
	make: (add: (BasePart, CFrame) -> number) -> (t: number, place: (number, CFrame) -> ()) -> ()
): Catch
	local parts: { BasePart } = {}
	local places: { CFrame } = {}
	local at = CFrame.identity
	local move = make(function(p, offset)
		table.insert(parts, p)
		places[#parts] = offset
		return #parts
	end)
	local function place(i: number, offset: CFrame)
		places[i] = offset
		parts[i].CFrame = at * offset
	end
	local opened = 0
	return {
		draw = function(cf)
			at = cf
			for i, p in parts do
				p.CFrame = cf * places[i]
			end
			move(opened, place)
		end,
		open = function(t)
			opened = t
			move(t, place)
		end,
		height = height,
	}
end

local GOLD = RGB(255, 210, 74)
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder's axis stood up

local function cylinder(wide: number, tall: number, color: Color3, material: Enum.Material?): Part
	local p = part(V(tall, wide, wide), color, folder, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function chest(big: boolean): Catch
	return built(if big then 2.8 else 2.3, function(add)
		local wood, lidWood = RGB(138, 90, 48), RGB(154, 102, 56)
		add(part(V(2.8, 1.3, 1.8), wood, folder, Enum.Material.WoodPlanks), CFrame.new(0, -0.5, 0))
		for _, x in { -0.95, 0.95 } do
			add(part(V(0.28, 1.4, 1.9), BAND, folder, Enum.Material.Metal), CFrame.new(x, -0.5, 0))
		end
		local coins = {}
		for i = 1, if big then 26 else 14 do
			local c = add(cylinder(0.5, 0.14, GOLD, Enum.Material.Metal), CFrame.new(0, -0.5, 0))
			coins[i] =
				{ i = c, x = rng:NextNumber(-1, 1), z = rng:NextNumber(-0.55, 0.55), y = rng:NextNumber(0.02, 0.35) }
		end
		if big then
			for _, x in { -0.6, 0.15, 0.75 } do
				add(
					part(V(0.4, 0.4, 0.4), RGB(110, 230, 170), folder, Enum.Material.Glass),
					CFrame.new(x, 0.45, 0.1) * CFrame.Angles(0.7, 0.6, 0.2)
				)
			end
		end
		local lid: { { i: number, offset: CFrame } } = {}
		local hinge = CFrame.new(0, 0.2, -0.9)
		local function onLid(p: BasePart, offset: CFrame)
			table.insert(lid, { i = add(p, hinge * offset), offset = offset })
		end
		onLid(cylinder(1.8, 2.8, lidWood, Enum.Material.WoodPlanks), CFrame.new(0, 0, 0.9))
		for _, x in { -0.95, 0.95 } do
			onLid(cylinder(1.92, 0.28, BAND, Enum.Material.Metal), CFrame.new(x, 0, 0.9))
		end
		onLid(part(V(0.44, 0.5, 0.2), BAND, folder, Enum.Material.Metal), CFrame.new(0, -0.1, 1.84))
		return function(t, place)
			local swing = hinge * CFrame.Angles(-1.9 * t, 0, 0)
			for _, l in lid do
				place(l.i, swing * l.offset)
			end
			for _, c in coins do
				local y = c.y + math.sin(math.min(t, 1) * math.pi) * rng:NextNumber(0.2, 0.5)
				place(c.i, CFrame.new(c.x, -0.05 + y, c.z) * UPRIGHT)
			end
		end
	end)
end

local function pouch(): Catch
	return built(2.2, function(add)
		local hide = RGB(132, 86, 48)
		-- a coin on its front, so it reads as a purse
		add(
			cylinder(0.9, 0.16, GOLD, Enum.Material.Metal),
			CFrame.new(0, -0.3, 0.96) * CFrame.Angles(0, math.rad(90), 0)
		)
		add(ball(V(2, 1.6, 2), hide), CFrame.new(0, -0.3, 0))
		add(cylinder(0.8, 0.6, hide), CFrame.new(0, 0.6, 0) * UPRIGHT)
		add(cylinder(1.1, 0.18, BAND, Enum.Material.Metal), CFrame.new(0, 0.45, 0) * UPRIGHT)
		add(ball(V(1, 0.5, 1), hide), CFrame.new(0, 0.95, 0))
		local coins = {}
		for i = 1, 12 do
			coins[i] = add(cylinder(0.55, 0.14, GOLD, Enum.Material.Metal), CFrame.new(0, -0.3, 0))
		end
		return function(t, place)
			for k, i in coins do
				local a = k * 0.55
				local out = t * (1.2 + (k % 3) * 0.35)
				local y = -0.3 + math.sin(t * math.pi) * (1.6 + (k % 4) * 0.25) - t * 0.75
				place(i, CFrame.new(math.cos(a) * out, y, math.sin(a) * out) * CFrame.Angles(t * 9 + a, 0, 0) * UPRIGHT)
			end
		end
	end)
end

local function jar(): Catch
	return built(2.4, function(add)
		local glass = cylinder(1.6, 1.8, RGB(191, 239, 255), Enum.Material.Glass)
		glass.Transparency = 0.5
		add(glass, CFrame.new(0, -0.2, 0) * UPRIGHT)
		for i = 0, 5 do
			add(
				ball(V(0.55, 0.55, 0.55), RGB(111, 224, 106), folder, Enum.Material.Neon),
				CFrame.new(math.cos(i * 2.4) * 0.35, -0.8 + i * 0.24, math.sin(i * 2.4) * 0.35)
			)
		end
		add(cylinder(1.7, 0.16, BAND, Enum.Material.Metal), CFrame.new(0, 0.72, 0) * UPRIGHT)
		local cork = add(cylinder(0.9, 0.5, RGB(197, 154, 82), Enum.Material.Wood), CFrame.new(0, 1.05, 0) * UPRIGHT)
		return function(t, place)
			place(
				cork,
				CFrame.new(t * 1.8, 1.05 + math.sin(t * math.pi) * 2 - t * 2, 0) * CFrame.Angles(0, 0, t * 6) * UPRIGHT
			)
		end
	end)
end

local function charm(color: Color3): Catch
	return built(2.4, function(add)
		local gem =
			add(part(V(1.1, 1.1, 1.1), color, folder, Enum.Material.Neon), CFrame.Angles(math.rad(45), 0, math.rad(45)))
		local loop = {}
		for i = 1, 18 do
			loop[i] = add(part(V(0.52, 0.2, 0.2), BAND, folder, Enum.Material.Metal), CFrame.identity)
		end
		return function(t, place)
			place(
				gem,
				CFrame.new(0, t * 0.9, 0) * CFrame.Angles(0, t * 7, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45))
			)
			local r = 1.3 + t * 0.5
			for i, p in loop do
				local a = i / 18 * math.pi * 2
				place(p, CFrame.new(math.cos(a) * r, math.sin(a) * r, 0) * CFrame.Angles(0, 0, a + math.pi / 2))
			end
		end
	end)
end

-- What catch `id` (FishingRules.CATCHES) looks like; `eggId` is the egg it gave, if it is one.
function Scene.catch(id: string, eggId: string?): Catch
	if eggId then
		local e = egg(eggId) or egg("meadow")
		if e then
			return e
		end
	end
	if id == "chest" or id == "treasure" then
		return chest(id == "treasure")
	elseif id == "pouch" then
		return pouch()
	elseif id == "jar" then
		return jar()
	elseif id == "hatch" then
		return charm(RGB(255, 150, 210))
	end
	return charm(RGB(110, 200, 255))
end

function Scene.water(): number
	return water
end

-- How far beyond the jetty's end a point is, and how far to its right.
function Scene.toSpot(p: Vector3): (number, number)
	local l = origin:PointToObjectSpace(p)
	return -l.Z, l.X
end

return Scene
