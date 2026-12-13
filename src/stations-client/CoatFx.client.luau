--!strict
-- The moving show of the two rarest coats (decision 0181), about any creature the server marks "CoatShow":
-- Galaxy: a ringed planet and three comets circle the animal. Prismatic: six cut crystals circle it and its
-- outline turns through the colours. Built and moved on this client only; display only.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local FAR = 180 -- studs from the camera past which a show is put away

type Body = { part: BasePart, size: number, orbit: number, height: number, speed: number, at: number }
type Show = { kind: string, folder: Folder, bodies: { Body }, light: PointLight }

local shows: { [Model]: Show } = {}
local home = Instance.new("Folder")
home.Name = "CoatShows"
home.Parent = workspace

local function neon(parent: Instance, size: Vector3, colour: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Shape = shape or Enum.PartType.Block
	p.Size, p.Color, p.Material = size, colour, Enum.Material.Neon
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Parent = parent
	return p
end

local function tail(part: BasePart, width: number, colour: ColorSequence, seconds: number): Trail
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(0, width / 2, 0), Vector3.new(0, -width / 2, 0)
	a.Parent, b.Parent = part, part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Color, trail.Lifetime, trail.LightEmission = colour, seconds, 1
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.FaceCamera = true
	trail.Parent = part
	return trail
end

-- A ring of `radius` round `part`, level with it: two half circles of Beam, which follow the part by themselves.
local function ring(part: BasePart, radius: number, width: number, colour: Color3)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.CFrame = CFrame.fromMatrix(Vector3.new(radius, 0, 0), Vector3.zAxis, Vector3.yAxis)
	b.CFrame = CFrame.fromMatrix(Vector3.new(-radius, 0, 0), -Vector3.zAxis, Vector3.yAxis)
	a.Parent, b.Parent = part, part
	for _, side in { 1, -1 } do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a, b
		beam.CurveSize0, beam.CurveSize1 = side * radius * 4 / 3, side * radius * 4 / 3
		beam.Width0, beam.Width1, beam.Segments = width, width, 20
		beam.Color, beam.LightEmission, beam.FaceCamera = ColorSequence.new(colour), 1, true
		beam.Transparency = NumberSequence.new(0.15)
		beam.Parent = part
	end
end

-- A show for `model`, sized by its hit box; nil until that has arrived.
local function build(model: Model, kind: string): Show?
	local hit = model:FindFirstChild("Hit")
	if hit == nil or not hit:IsA("BasePart") then
		return nil
	end
	local tall = hit.Size.Y
	local folder = Instance.new("Folder")
	folder.Name = kind
	local bodies: { Body } = {}
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Shadows = math.min(tall * 2.5, 24), 1.4, false
	if kind == "galaxy" then
		local size = tall * 0.17
		local planet = neon(folder, Vector3.one * size, Color3.fromRGB(150, 105, 255), Enum.PartType.Ball)
		light.Color, light.Parent = planet.Color, planet
		ring(planet, size * 1.15, size * 0.24, Color3.fromRGB(150, 225, 255))
		table.insert(bodies, { part = planet, size = size, orbit = 1, height = 0.34, speed = 0.55, at = 0 })
		for k, colour in { Color3.new(1, 1, 1), Color3.fromRGB(110, 225, 255), Color3.fromRGB(255, 130, 225) } do
			local star = neon(folder, Vector3.one * tall * 0.07, colour, Enum.PartType.Ball)
			tail(star, tall * 0.075, ColorSequence.new(colour, Color3.fromRGB(90, 40, 190)), 0.7)
			table.insert(bodies, {
				part = star,
				size = tall * 0.07,
				orbit = 0.86 + k * 0.09,
				height = -0.3 + k * 0.2,
				speed = 1.5 - k * 0.22,
				at = k * 2.1,
			})
		end
	else
		for k = 1, 6 do
			local size = tall * (if k % 2 == 0 then 0.085 else 0.12)
			local crystal = neon(folder, Vector3.one * size, Color3.fromHSV(k / 6, 0.6, 1))
			crystal.Transparency = 0.12
			tail(crystal, size * 0.7, ColorSequence.new(crystal.Color, Color3.new(1, 1, 1)), 0.28)
			table.insert(bodies, {
				part = crystal,
				size = size,
				orbit = 1,
				height = if k % 2 == 0 then 0.22 else -0.02,
				speed = 0.75,
				at = k * math.pi / 3,
			})
		end
		light.Parent = bodies[1].part
	end
	folder.Parent = home
	return { kind = kind, folder = folder, bodies = bodies, light = light }
end

local function drop(model: Model)
	local show = shows[model]
	if show then
		show.folder:Destroy()
		shows[model] = nil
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
		local show = shows[model]
		if show == nil then
			show = build(model, kind)
			shows[model] = show :: Show
		end
		if show == nil then
			continue
		end
		local radius = math.max(hit.Size.X, hit.Size.Z) * 0.6
		local centre = hit.Position
		for k, body in show.bodies do
			local a = body.at + t * body.speed
			local lift = body.height * hit.Size.Y + math.sin(a * 2 + k) * hit.Size.Y * 0.06
			local at = centre + Vector3.new(math.cos(a) * radius * body.orbit, lift, math.sin(a) * radius * body.orbit)
			if show.kind == "galaxy" then
				-- tilted and turning: the planet's ring goes with it
				body.part.CFrame = CFrame.new(at)
					* CFrame.Angles(0, t * 0.7, 0)
					* CFrame.Angles(math.rad(24), 0, math.rad(14))
			else
				local colour = Color3.fromHSV((t * 0.22 + k / 6) % 1, 0.55, 1)
				body.part.Color = colour
				-- a cube stood on its corner, turning: a diamond from every side
				body.part.CFrame = CFrame.new(at)
					* CFrame.Angles(0, t * 2.4 + k, 0)
					* CFrame.Angles(math.rad(45), 0, math.rad(35.26))
			end
		end
		if show.kind == "prismatic" then
			local colour = Color3.fromHSV(t * 0.22 % 1, 0.45, 1)
			show.light.Color = colour
			local outline = model:FindFirstChild("Coat")
			if outline and outline:IsA("Highlight") then
				outline.OutlineColor = colour
			end
		else
			show.light.Brightness = 1.2 + math.sin(t * 2.6) * 0.5
			for i, d in model:GetChildren() do -- its glowing pieces shine like a nebula
				if d:IsA("MeshPart") and d.Material == Enum.Material.Neon then
					d.Color = Color3.fromHSV(0.55 + (math.sin(t * 0.9 + i) + 1) * 0.15, 0.7, 1)
				end
			end
		end
	end
end)
