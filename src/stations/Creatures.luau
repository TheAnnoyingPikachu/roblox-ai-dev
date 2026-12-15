--!strict
-- Animal Stations creature models (decision 0033): the jointed Blender creatures in StationAssets.
-- Each is loaded once, scaled to its measured size and rigged from the manifest: a hidden Root on
-- the ground, a Motor6D from it to the body, and one from the body to the head, each leg and the
-- tail at the joint the Blender build recorded. Neon `_glow` meshes ride on their piece. An asset
-- with no head is a still prop (an egg, decision 0057; a piece of a place, decisions 0064 and 0065): no
-- joints, its pieces anchored. An animal can
-- wear its rainbow coat (decision 0058): the same model with a second texture. Models are
-- tagged "Creature"; the client animates the Motor6Ds from the Anim and AnimAt attributes set here
-- (stations-client/Creatures.client.luau). Display only: no game rules.

local CollectionService = game:GetService("CollectionService")
local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local StationAssets = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StationAssets"))
local StationConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StationConfig"))
local StationIntro = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StationIntro"))
local StationRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StationRules"))
local Players = game:GetService("Players")
local Analytics = require(script.Parent:WaitForChild("Analytics"))

local Creatures = {}

-- How long each one-shot animation lasts (seconds); the client holds the matching poses.
Creatures.LENGTH = { attack = 0.95, magic = 1.6, hit = 0.4, die = 1.2 }

-- The client's poses are written for legs this long (studs). A creature's Scale attribute is its
-- own leg length over this: poses, effects and the walk all grow with it.
local POSE_LEGS = 1.45
local STRIDE = 1.5 -- walk strides a second at Scale 1; bigger animals step slower
local STEP = 2.63 -- studs one stride covers at Scale 1 (the legs swing 27 degrees each way)

local FLAT = Vector3.new(1, 0, 1)
-- A creature's yaw comes from where its head is. A still prop has none: this is the turn the importer
-- gives every model of this build (measured on the lion and the rhino: their heads come in towards -Z).
local STILL_YAW = math.pi
local templates: { [string]: Model | boolean } = {} -- true while loading, false when it failed
local RETRY = 60 -- seconds a failed model stays missing before the next use tries it again (QA sweep, WLD-2)

-- An asset from InsertService, tried 3 times (2 s then 4 s apart) with at most 8 loads at once (beta blocker 8):
-- one failed load would otherwise refuse that animal for the server's life.
local loading, queued = 0, 0
local function insert(id: number, what: string): (boolean, any)
	queued += 1
	while loading >= 8 do
		task.wait(0.1)
	end
	queued -= 1
	loading += 1
	local ok, loaded
	for try = 1, 3 do
		ok, loaded = pcall(InsertService.LoadAsset, InsertService, id)
		if ok then
			break
		end
		warn(`[Creatures] {what} (asset {id}) failed to load, try {try} of 3: {tostring(loaded)}`)
		if try < 3 then
			task.wait(2 * try)
		end
	end
	loading -= 1
	if not ok then -- the dashboard's custom events need a player: the first one in the server stands for it
		local someone = Players:GetPlayers()[1]
		if someone then
			Analytics.event(someone, "ModelFailed", 1, what, tostring(id))
		end
	end
	return ok, loaded
end

local function vec(t: { number }): Vector3
	return Vector3.new(t[1], t[2], t[3])
end

local function textureOf(texture: number?, decal: number?): string?
	if texture then
		return `rbxassetid://{texture}`
	elseif decal then
		-- The upload could not resolve the decal's image id: read it from the decal itself.
		local ok, loaded = insert(decal, "a texture")
		local found = ok and loaded:FindFirstChildWhichIsA("Decal", true)
		return if found then found.Texture else nil
	end
	return nil
end

-- The texture of asset `name`'s coat `id` (decision 0181: every coat has one), read once; nil when it has none
-- or it did not load.
local coats: { [string]: string | boolean } = {}
local function coat(name: string, id: string): string?
	local key = `{name}/{id}`
	if coats[key] == nil then
		local entry: any = StationAssets[name]
		coats[key] = (entry and textureOf(entry[`{id}Texture`], entry[`{id}Decal`])) or false
	end
	return (coats[key] or nil) :: string?
end

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 80)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 230, 120)),
	ColorSequenceKeypoint.new(0.75, Color3.fromRGB(90, 170, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 110, 255)),
})

local DARK = Color3.fromRGB(70, 30, 110) -- the glow of their aura

-- An evil aura for a Hexbound model (decisions 0042, 0043): a dark glow, thick black-violet smoke
-- rising off the footprint and one faint deep-violet light. Built into the model, so it costs the
-- server nothing while it runs, and kept small: about 25 live particles and one light with no
-- shadows for each enemy.
local function aura(model: Model, root: BasePart, rootFrame: CFrame, size: { number }, unit: number)
	local w, l = size[1] * 0.8, size[3] * 0.8
	local base = Instance.new("Part")
	base.Name = "Aura"
	base.Size = Vector3.new(w, 0.2, l)
	base.CFrame = rootFrame * CFrame.new(0, 0.15, 0)
	base.Transparency = 1
	base.CanCollide, base.CanQuery, base.CanTouch, base.CastShadow, base.Massless = false, false, false, false, true
	local hold = Instance.new("WeldConstraint")
	hold.Part0, hold.Part1 = root, base
	hold.Parent = base
	base.Parent = model

	local haze = Instance.new("ParticleEmitter")
	haze.Name = "Haze"
	haze.Texture = "rbxasset://textures/particles/smoke_main.dds"
	haze.Color = ColorSequence.new(Color3.fromRGB(58, 24, 90), Color3.fromRGB(6, 4, 12))
	haze.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.5, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	haze.Size =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4 * unit), NumberSequenceKeypoint.new(1, 3.6 * unit) })
	haze.Lifetime = NumberRange.new(1.8, 3)
	haze.Rate = 12
	haze.Speed = NumberRange.new(0.8, 2.2)
	haze.RotSpeed = NumberRange.new(-20, 20)
	haze.LightEmission = 0.05
	haze.Acceleration = Vector3.new(0, 1.4, 0)
	haze.Shape = Enum.ParticleEmitterShape.Box
	haze.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	haze.EmissionDirection = Enum.NormalId.Top
	haze.Parent = base

	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = DARK, 9 * unit, 0.6, false
	light.Parent = base
end

-- The rigged template for `name`, or nil when the asset is not uploaded or did not load.
local function build(name: string): Model?
	local entry = StationAssets[name]
	if entry == nil or entry.model == nil then
		return nil
	end
	local ok, loaded = insert(entry.model, name)
	if not ok then
		return nil
	end
	local texture = textureOf(entry.texture, entry.decal)
	local model = Instance.new("Model")
	model.Name = name
	local parts: { [string]: MeshPart } = {}
	for _, d in loaded:GetDescendants() do
		if d:IsA("MeshPart") then
			parts[d.Name] = d
			d.Anchored = true
			d.CanCollide, d.CanQuery, d.CanTouch, d.Massless = false, false, false, true
			local glow = entry.glow[d.Name]
			if glow then
				d.Material = Enum.Material.Neon
				d.Color = Color3.fromRGB(glow[1], glow[2], glow[3])
				d.CastShadow = false
			elseif texture then
				d.TextureID = texture
			end
			d.Parent = model
		end
	end
	loaded:Destroy()
	for _, partName in entry.parts do
		if parts[partName] == nil then
			warn(`[Creatures] {name}: mesh {partName} is missing from model {entry.model}`)
			return nil
		end
	end
	-- Fit the measured size, whatever unit scale the importer used: by its longest side, since a
	-- floor is too thin to measure by its height.
	local _, extents = model:GetBoundingBox()
	local longest = math.max(entry.size[1], entry.size[2], entry.size[3])
	model:ScaleTo(model:GetScale() * longest / math.max(extents.X, extents.Y, extents.Z))

	-- Manifest space (x right, y up, z towards the head, origin on the ground under the middle)
	-- to world: the body's centre gives the place, the head's direction from it the yaw.
	local body, head = parts[`{name}_body`], parts[`{name}_head`] :: MeshPart?
	local cb = vec(entry.centres[body.Name])
	local yaw = STILL_YAW
	local bones: { [string]: Bone } = {} -- a skinned model's (decision 0102), by joint
	if entry.skinned then
		for _, d in body:GetDescendants() do
			if d:IsA("Bone") then
				bones[d.Name] = d
			end
		end
		local headBone, rootBone = bones.head, bones.body
		if headBone == nil or rootBone == nil or entry.root == nil then
			warn(`[Creatures] {name}: its bones are missing from model {entry.model}`)
			return nil
		end
		local want = (vec(entry.joints[`{name}_head`]) - vec(entry.root :: { number })) * FLAT
		local have = (headBone.WorldPosition - rootBone.WorldPosition) * FLAT
		yaw = math.atan2(have.X, have.Z) - math.atan2(want.X, want.Z)
	elseif head then
		local want, have = (vec(entry.centres[head.Name]) - cb) * FLAT, (head.Position - body.Position) * FLAT
		yaw = math.atan2(have.X, have.Z) - math.atan2(want.X, want.Z)
	end
	local frame = CFrame.new(body.Position) * CFrame.Angles(0, yaw, 0) * CFrame.new(-cb)
	for partName, c in entry.centres do
		local off = (frame * vec(c) - parts[partName].Position).Magnitude
		if off > 0.15 then
			warn(`[Creatures] {name}: {partName} is {off} studs from where the manifest puts it`)
		end
	end

	-- The Root faces the way the creature does (a CFrame looks along -Z; manifest +Z is the head). A
	-- piece of a place was built where it stands: its Root is on the place's ground, `lift` below it.
	local rootFrame = frame * CFrame.new(0, -(entry.lift or 0), 0) * CFrame.Angles(0, math.pi, 0)
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(2, 0.2, 4)
	root.CFrame = rootFrame
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide, root.CanQuery, root.CanTouch = false, false, false
	root.Parent = model
	model.PrimaryPart = root
	if entry.skinned then -- one whole mesh: it rides on the Root, and its bones are its joints
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = root, body
		weld.Parent = body
		body.Anchored = false
		body.DoubleSided = true -- a generated model's thin pieces show from behind too
	elseif head == nil then
		if string.sub(name, 1, 4) == "hub_" or string.sub(name, 1, 5) == "home_" then
			for _, p in parts do
				p.DoubleSided = true -- cloth, thatch and flags are one sheet thick (decisions 0141, 0144)
			end
		end
		return model -- a still prop: its pieces stay anchored round the Root
	end

	-- A joint at world point `at` with the Root's axes: x right, y up, -z forward.
	local function joint(jointName: string, part0: BasePart, part1: BasePart, at: Vector3)
		local j = CFrame.new(at) * rootFrame.Rotation
		local m = Instance.new("Motor6D")
		m.Name = jointName
		m.Part0, m.Part1 = part0, part1
		m.C0 = part0.CFrame:Inverse() * j
		m.C1 = part1.CFrame:Inverse() * j
		m.Parent = part0
	end
	if not entry.skinned then
		joint("body", root, body, frame * cb)
		for partName, j in entry.joints do
			joint(string.sub(partName, #name + 2), body, parts[partName], frame * vec(j)) -- "head", "leg_fl", ...
		end
	end
	for partName in entry.glow do -- "<asset>_<piece>_glow" rides on "<asset>_<piece>"
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = parts[string.sub(partName, 1, -6)], parts[partName]
		weld.Parent = parts[partName]
	end
	for _, p in parts do
		p.Anchored = false
	end
	-- an unseen box round the whole animal, so the cursor can find it (its meshes take no rays)
	local hit = Instance.new("Part")
	hit.Name = "Hit"
	hit.Size = vec(entry.size)
	hit.CFrame = rootFrame * CFrame.new(0, entry.size[2] / 2, 0)
	hit.Transparency = 1
	hit.CanCollide, hit.CanTouch, hit.Massless = false, false, true
	local hold = Instance.new("WeldConstraint")
	hold.Part0, hold.Part1 = root, hit
	hold.Parent = hit
	hit.Parent = model
	CollectionService:AddTag(hit, "CreatureHit")
	-- the leg length the poses scale by: the front legs' joint on an animal, the hips' on a Hexbound
	-- (their front "legs" are arms, hung from the shoulders)
	local hexbound = string.sub(name, 1, 4) == "foe_"
	local winged = string.find(name, "^foe_dragon") ~= nil
	local mounted = string.find(name, "^foe_cavalry") ~= nil -- a rider on a horse: four-legged (decision 0104)
	-- an animal that stands upright is the same (the meerkats, decision 0055): its arms hang far above its hips
	local upright = (hexbound and not mounted)
		or entry.joints[`{name}_leg_fl`][2] > 2 * entry.joints[`{name}_leg_bl`][2]
		-- a flamingo on the bird rig too: its front pair are its folded wings, not far above its hips
		or string.find(name, "^creature_flamingo.*_forge$") ~= nil
	local unit = entry.joints[if upright then `{name}_leg_bl` else `{name}_leg_fl`][2] / POSE_LEGS
	model:SetAttribute("Scale", unit)
	model:SetAttribute("Stride", STRIDE / math.sqrt(unit))
	if hexbound then
		model:SetAttribute("Hexbound", true)
		if not mounted then
			model:SetAttribute(if winged then "Winged" else "Biped", true)
		end
		aura(model, root, rootFrame, entry.size, unit)
	elseif upright then
		model:SetAttribute("Biped", true) -- it stands, walks and falls like one; its attacks are its own
	end

	if next(entry.glow) then -- a glowing variant lights its surroundings and sheds embers
		local _, rgb = next(entry.glow)
		local colour = Color3.fromRGB((rgb :: any)[1], (rgb :: any)[2], (rgb :: any)[3])
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows = colour, 7 * unit, 1.4, false
		light.Parent = body
		local embers = Instance.new("ParticleEmitter")
		embers.Name = "Embers"
		embers.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		embers.Color = ColorSequence.new(colour, colour:Lerp(Color3.new(1, 1, 1), 0.5))
		embers.LightEmission = 1
		embers.Size =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3 * unit), NumberSequenceKeypoint.new(1, 0) })
		embers.Lifetime = NumberRange.new(1.2, 2.4)
		embers.Rate = 14
		embers.Speed = NumberRange.new(1.5 * unit, 3 * unit)
		embers.SpreadAngle = Vector2.new(35, 35)
		embers.EmissionDirection = Enum.NormalId.Top
		embers.Acceleration = Vector3.new(0, 2, 0)
		embers.Parent = body
	end
	return model
end

local function template(name: string): Model?
	while templates[name] == true do -- another thread is loading it
		task.wait()
	end
	if templates[name] == nil then
		templates[name] = true
		-- an error in the build must not leave the mark at `true`: every later use would wait for ever (WLD-1)
		local ok, model = pcall(build, name)
		if not ok then
			warn(`[Creatures] {name} could not be built: {tostring(model)}`)
		end
		templates[name] = ok and model or false
		if templates[name] == false then
			task.delay(RETRY, function()
				templates[name] = nil
			end)
		end
	end
	return (templates[name] or nil) :: Model?
end

-- Set which animation the creature plays, from now. The client reads these attributes.
function Creatures.play(model: Model, anim: string)
	model:SetAttribute("Anim", anim)
	model:SetAttribute("AnimAt", Workspace:GetServerTimeNow())
end

-- Studs a second that match the creature's walk animation, so its feet do not slide.
function Creatures.speed(model: Model): number
	return STEP * (model:GetAttribute("Scale") :: number) * (model:GetAttribute("Stride") :: number)
end

-- A creature standing at `at` (its feet there, facing along the CFrame's look vector), at the
-- size it was built. Nil when the asset is not uploaded yet or did not load.
-- The asset that shows species `s`, or its variant `v`: a variant "<word>_<species>" is the asset
-- "creature_<species>_<word>" (StationRules.spec keeps the ids in that form).
function Creatures.asset(s: string, v: string?): string
	return StationRules.assetOf(s, v)
end

-- How a Hexbound foe looks (decision 0042) is in its StationConfig entry: the model of its kind, a
-- size and a tint. A tier of a kind is the same model bigger, smaller or tinted, not a new one.
export type Look = { model: string, size: number?, tint: Color3? }
local function lookOf(foeId: string): Look?
	local f = StationConfig.foe(foeId)
	if f == nil then
		return nil
	end
	local t = f.tint
	return { model = f.model, size = f.size, tint = if t then Color3.fromRGB(t[1], t[2], t[3]) else nil }
end

-- What the card under the cursor reads: an animal's species, variant and six stats (its own, with
-- its training, or its version's), set as attributes so every player's client sees them.
function Creatures.describe(model: Model, s: string, v: string?, animal: StationRules.Owned?)
	model:SetAttribute("Species", s)
	local coatOf = if animal then StationRules.coatOf(animal) else nil
	model:SetAttribute("Rainbow", if coatOf and (coatOf.id == "rainbow" or coatOf.id == "prismatic") then true else nil)
	model:SetAttribute("CoatId", if coatOf then coatOf.id else nil)
	model:SetAttribute("Variant", v)
	-- which of its owner's animals it is: the card under the cursor opens it (STATION-163)
	model:SetAttribute("AnimalId", if animal then (animal :: any).id else nil)
	local plain = StationRules.versionStats(s, v) :: StationConfig.Stats
	for _, stat in StationConfig.STATS do
		model:SetAttribute(stat, if animal then StationRules.stat(animal, stat) else (plain :: any)[stat])
	end
end

-- The same for a Hexbound foe: its id and the stats it has at this wave.
function Creatures.describeFoe(model: Model, foeId: string, stats: StationConfig.Stats)
	model:SetAttribute("FoeId", foeId)
	for _, stat in StationConfig.STATS do
		model:SetAttribute(stat, (stats :: any)[stat])
	end
end

-- What a coat of decision 0110 wears over its texture: an outline (a Highlight) and particles about it. `fill` and
-- `fillT` tint the model only when its texture did not load. What moves about it is stations-client/CoatFx's.
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local COAT_LOOKS: { [string]: { fill: Color3, fillT: number, edge: Color3?, fx: { Color3 } } } = {
	ember = { fill = rgb(255, 110, 30), fillT = 0.55, fx = { rgb(255, 230, 90), rgb(255, 70, 10) } },
	frost = { fill = rgb(150, 220, 255), fillT = 0.45, fx = { rgb(255, 255, 255), rgb(170, 220, 255) } },
	storm = {
		fill = rgb(70, 160, 255),
		fillT = 0.35,
		edge = rgb(255, 236, 80),
		fx = { rgb(255, 255, 160), rgb(120, 150, 255) },
	},
	obsidian = {
		fill = rgb(25, 18, 40),
		fillT = 0.25,
		edge = rgb(170, 90, 255),
		fx = { rgb(200, 140, 255), rgb(90, 40, 160) },
	},
	verdant = { fill = rgb(70, 190, 70), fillT = 0.5, fx = { rgb(150, 240, 90), rgb(50, 150, 50) } },
	galaxy = {
		fill = rgb(40, 20, 110),
		fillT = 1,
		edge = rgb(150, 120, 255),
		fx = { rgb(255, 255, 255), rgb(150, 120, 255) },
	},
	gilded = {
		fill = rgb(255, 196, 40),
		fillT = 0.4,
		edge = rgb(255, 240, 170),
		fx = { rgb(255, 252, 210), rgb(255, 200, 60) },
	},
	spectral = {
		fill = rgb(190, 255, 245),
		fillT = 0.2,
		edge = rgb(120, 255, 230),
		fx = { rgb(220, 255, 250), rgb(120, 255, 230) },
	},
	prismatic = {
		fill = rgb(255, 255, 255),
		fillT = 1,
		edge = rgb(255, 255, 255),
		fx = { rgb(170, 240, 255), rgb(255, 170, 240) },
	},
}

-- `coatId`: the coat it wears (decision 0110; `true` is the rainbow coat of a caller from before coats).
-- A coat puts its own texture on and is marked "CoatShow" (CoatFx); rainbow and prismatic add glitter, and the
-- client turns the Neon pieces of a model whose "Rainbow" attribute is set (`describe`) through the colours. All
-- but rainbow also wear COAT_LOOKS.
function Creatures.spawn(name: string, at: CFrame, parent: Instance, look: Look?, coatId: (string | boolean)?): Model?
	local source = template(name)
	if source == nil then
		return nil
	end
	local id = if coatId == true then "rainbow" elseif type(coatId) == "string" then coatId else nil
	local texture = if id then coat(name, id) else nil
	local model = source:Clone()
	model:PivotTo(at)
	if texture then
		for _, d in model:GetDescendants() do
			if d:IsA("MeshPart") and d.Material ~= Enum.Material.Neon then
				d.TextureID = texture
			end
		end
	end
	model:SetAttribute("CoatShow", id) -- what CoatFx moves about it
	if id == "spectral" then -- a ghost: a little of what is behind it shows through
		for _, d in model:GetDescendants() do
			if d:IsA("MeshPart") and d.Transparency == 0 then
				d.Transparency = 0.22
			end
		end
	end
	if id == "rainbow" or id == "prismatic" then
		local unit = model:GetAttribute("Scale") :: number
		local glitter = Instance.new("ParticleEmitter")
		glitter.Name = "Glitter"
		glitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		glitter.Color = RAINBOW
		glitter.LightEmission = 0.9
		glitter.Size =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45 * unit), NumberSequenceKeypoint.new(1, 0) })
		glitter.Lifetime = NumberRange.new(0.8, 1.6)
		glitter.Rate = 7
		glitter.Speed = NumberRange.new(0.5 * unit, 2 * unit)
		glitter.SpreadAngle = Vector2.new(180, 180)
		glitter.Parent = model:FindFirstChild(`{name}_body`)
	end
	local dress = if id then COAT_LOOKS[id] else nil
	if dress then
		local h = Instance.new("Highlight")
		h.Name, h.DepthMode = "Coat", Enum.HighlightDepthMode.Occluded
		h.FillColor, h.FillTransparency = dress.fill, if texture then 1 else dress.fillT
		h.OutlineColor, h.OutlineTransparency = dress.edge or dress.fill, if dress.edge then 0 else 0.6
		h.Parent = model
		local unit = model:GetAttribute("Scale") :: number
		local fx = Instance.new("ParticleEmitter")
		fx.Name = "CoatFx"
		fx.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		fx.Shape, fx.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
		fx.Color = ColorSequence.new(dress.fx[1], dress.fx[2])
		fx.LightEmission, fx.Rate = 0.4, 30
		fx.Lifetime = NumberRange.new(0.8, 1.6)
		fx.Speed = NumberRange.new(0.5 * unit, 2 * unit)
		fx.SpreadAngle = Vector2.new(180, 180)
		fx.Size = NumberSequence.new(0.7 * unit, 0)
		fx.Acceleration = if id == "ember"
			then Vector3.new(0, 6, 0) * unit
			elseif id == "frost" or id == "verdant" then Vector3.new(0, -2, 0) * unit
			else Vector3.zero
		fx.Parent = model:FindFirstChild(`{name}_body`) or model:FindFirstChildWhichIsA("MeshPart", true)
	end
	if look then
		local size = look.size or 1
		if size ~= 1 then
			model:ScaleTo(model:GetScale() * size)
			local scale = (model:GetAttribute("Scale") :: number) * size
			model:SetAttribute("Scale", scale)
			model:SetAttribute("Stride", STRIDE / math.sqrt(scale))
		end
		if look.tint then
			for _, d in model:GetDescendants() do
				if d:IsA("MeshPart") and d.Material ~= Enum.Material.Neon then
					d.Color = look.tint
				end
			end
		end
	end
	model:SetAttribute("Asset", name)
	Creatures.play(model, "idle")
	CollectionService:AddTag(model, "Creature")
	model.Parent = parent
	return model
end

-- A still prop (an egg) standing at `at`, its front along the CFrame's look, `scale` times the size it
-- was built. Nil when the asset is not uploaded yet or did not load.
function Creatures.still(name: string, at: CFrame, scale: number, parent: Instance): Model?
	local source = template(name)
	if source == nil then
		return nil
	end
	local model = source:Clone()
	model:ScaleTo(model:GetScale() * scale)
	model:PivotTo(at)
	model.Parent = parent
	return model
end

-- Still copies of every uploaded model for the client's picture frames (decision 0044): the meshes
-- in their rest pose, with no joints, lights, particles or hit box, in ReplicatedStorage.Portraits.
-- They load in the background and appear as they are ready; the client waits for each.
-- The Professor's four go first (a new player's loading cover waits for them); the rest once nothing that stands
-- in the world is waiting for a load, or after PORTRAIT_WAIT seconds (QA sweep, WLD-5: a new server's first player
-- waited behind every picture).
local PORTRAIT_WAIT = 30
function Creatures.publishPortraits()
	local folder = ReplicatedStorage:FindFirstChild("Portraits") or Instance.new("Folder")
	folder.Name = "Portraits"
	folder.Parent = ReplicatedStorage
	local function publish(name: string)
		local source = template(name)
		if source == nil then
			return
		end
		local copy = source:Clone()
		for _, d in copy:GetDescendants() do
			if
				d:IsA("Motor6D")
				or d:IsA("WeldConstraint")
				or d:IsA("ParticleEmitter")
				or d:IsA("PointLight")
				or d.Name == "Hit"
				or d.Name == "Aura"
			then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		for _, c in StationConfig.COATS do -- their textures, for a coated animal's picture
			copy:SetAttribute(`Coat_{c.id}`, coat(name, c.id))
		end
		copy.Parent = folder
	end
	local first: { [string]: boolean } = {}
	for _, a in StationIntro.TEAM do
		local name = StationRules.assetOf(a.s, a.v)
		first[name] = true
		task.spawn(publish, name)
	end
	task.spawn(function()
		local since = os.clock()
		repeat
			task.wait(0.5) -- (first: what the server stands as it starts has asked for its models by then)
		until (loading == 0 and queued == 0) or os.clock() - since > PORTRAIT_WAIT
		for name, entry in StationAssets do
			local kind = string.sub(name, 1, 4)
			if
				entry.model == nil
				or first[name]
				or kind == "hub_"
				or kind == "area"
				or kind == "kit_"
				or kind == "home"
				or kind == "dig_"
				or kind == "scen"
			then -- the pieces of places, and scenery, are never pictured
				continue
			end
			task.spawn(publish, name)
		end
	end)
end

-- A foe standing at `at`, in its own size and tint. Nil when its model is not uploaded.
-- A boss stands bigger (decision 0127): a dragon BOSS_DRAGON times, a foe of the line BOSS_SIZE times, tinted
-- BOSS_TINT.
Creatures.BOSS_DRAGON, Creatures.BOSS_SIZE = 1.3, 1.8
Creatures.BOSS_TINT = Color3.fromRGB(150, 40, 70)
function Creatures.spawnFoe(foeId: string, at: CFrame, parent: Instance, boss: boolean?): Model?
	local look = lookOf(foeId)
	if look and boss then
		local f = StationConfig.foe(foeId) :: StationConfig.Foe
		local dragon = f.kind == "dragon"
		look.size = (look.size or 1) * (if dragon then Creatures.BOSS_DRAGON else Creatures.BOSS_SIZE)
		if not dragon then
			look.tint = Creatures.BOSS_TINT
		end
	end
	return if look then Creatures.spawn(look.model, at, parent, look) else nil
end

-- The size in studs a foe is once spawned (width, height, depth), for placing a line of them.
function Creatures.foeSize(foeId: string): Vector3
	local f = StationConfig.foe(foeId) :: StationConfig.Foe
	local size = StationAssets[f.model].size
	return Vector3.new(size[1], size[2], size[3]) * (f.size or 1)
end

return Creatures
