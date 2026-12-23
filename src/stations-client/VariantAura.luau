local tween = game:GetService("TweenService")
local debris = game:GetService("Debris")
local V, C = Vector3.new, CFrame.new
local rng = Random.new()
local function part(parent, size, cf, col)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Name = "VariantAccent"
	p.Size = size
	p.CFrame = cf
	p.Color = col
	p.Parent = parent
	return p
end
local palette = {
	sun = "ffbd39",
	moon = "b3dfff",
	shadow = "bf8fff",
	phoenix = "ff863a",
	frost = "99ebff",
	lava = "ff5a28",
	storm = "9cbcff",
	crystal = "e0b0ff",
	diamond = "aaffff",
	blackhole = "c580ff",
	star = "fffbb1",
	peacock = "5af8ce",
	hurricane = "b5f1fd",
	lightning = "fff286",
	thunder = "8dc8ff",
	thunderbird = "85cfff",
	odin = "9cc6ff",
	zeus = "ffea8b",
	pharaoh = "ffd14b",
	war = "f0a561",
	dino = "ffae65",
	island = "a5ff9a",
	woodland = "89da65",
	acacia = "b1db55",
	amber = "ffab49",
	mesa = "fa9967",
	earth = "ffbd7c",
}
local actors = setmetatable({}, { __mode = "k" })
local function effect(parent, color, smoke, size)
	local p = Instance.new("ParticleEmitter")
	p.Name = "RanchAura"
	p.Rate = 0
	p.LightEmission = if smoke then 0.1 else 0.74
	p.Texture = if smoke
		then "rbxasset://textures/particles/smoke_main.dds"
		else "rbxasset://textures/particles/sparkles_main.dds"
	p.Color = ColorSequence.new(color)
	p.SpreadAngle = Vector2.new(36, 36)
	p.Speed = NumberRange.new(0.7, 1.7)
	p.Lifetime = NumberRange.new(0.55, 1.25)
	p.Transparency = NumberSequence.new(if smoke then 0.72 else 0.18, 1)
	p.Size = NumberSequence.new(size, if smoke then size * 2 else 0.02)
	p.Parent = parent
	return p
end
local function update(m, t, cam)
	local root = m.PrimaryPart
	if not root then
		return
	end
	if (root.Position - cam.Position).Magnitude > 125 then
		local far = actors[m]
		if far then
			if far.glow then
				far.glow.Enabled = false
			end
			if far.orbs then
				for _, p in far.orbs do
					p.Transparency = 1
				end
			end
		end
		return
	end
	local r = actors[m]
	if not r then
		local a = m:GetAttribute("Asset") or ""
		local variant = a:match("^creature_%w+_(%w+)_forge$")
		local height = m:GetExtentsSize().Y
		r = {
			v = variant,
			h = height,
			at = t,
			beat = 0,
			side = false,
			head = m:FindFirstChild("head", true),
			chest = m:FindFirstChild("chest", true),
		}
		if not r.head or not r.chest then
			return
		end
		if palette[variant] then
			r.color = Color3.fromHex(palette[variant])
			local anchor = Instance.new("Attachment")
			anchor.Parent = root
			r.anchor = anchor
			r.em = effect(anchor, r.color, variant == "frost", math.clamp(height * 0.059, 0.22, 1))
			if variant == "sun" or variant == "lava" or variant == "phoenix" then
				local light = Instance.new("PointLight")
				light.Color = r.color
				light.Range = math.min(13, height)
				light.Parent = anchor
				r.glow = light
			end
			if variant == "blackhole" or variant == "moon" or variant == "island" then
				r.orbs = {}
				for _i = 1, 3 do
					local p = part(m.Parent, V(0.16, 0.16, 0.16), root.CFrame, r.color)
					p.Shape = Enum.PartType.Ball
					table.insert(r.orbs, p)
				end
				m.Destroying:Once(function()
					for _, p in r.orbs do
						p:Destroy()
					end
				end)
			end
		end
		actors[m] = r
	end
	local _state = m:GetAttribute("BarnActivity")
	local walking = m:GetAttribute("Anim") == "walk" or m:GetAttribute("PreviewWalk") == true
	local pos = r.chest.TransformedWorldCFrame.Position
	if r.em then
		if r.v == "phoenix" then
			r.em.Acceleration = V(0, -5, 0)
		end
		r.anchor.WorldPosition = if r.v == "frost"
			then r.head.TransformedWorldCFrame.Position + root.CFrame.LookVector * r.h * 0.22
			else pos + V(0, r.h * 0.18, 0)
		if r.glow then
			r.glow.Enabled = true
			r.glow.Brightness = 0.32 + 0.17 * math.sin(t * 2.3)
		end
		if r.orbs then
			for i, p in r.orbs do
				p.Transparency = 0.13
				local a = t * 1.6 + i * 2.094
				p.Position = pos
					+ (
							if r.v == "island"
								then V(0.15 * (i - 2) + 0.04 * math.sin(a), 0.39 + 0.04 * math.cos(a), 0.09 * i)
								else V(math.cos(a) * 0.48, 0.28 + 0.13 * math.sin(a * 2), math.sin(a) * 0.48)
						)
						* r.h
			end
		end
		if t >= r.at then
			r.em:Emit(if r.v == "diamond" then 5 else 2)
			r.at = t + rng:NextNumber(0.8, 2.6)
		end
	end
	if walking and t > r.beat then
		r.beat = t + math.clamp(0.47 / (m:GetAttribute("Stride") or 1), 0.21, 0.85)
		r.side = not r.side
		local foot = m:FindFirstChild(if r.side then "foot_bl" else "foot_br", true)
		if foot and r.color and (r.v == "sun" or r.v == "frost" or r.v == "lava" or r.v == "phoenix") then
			local p = foot.TransformedWorldCFrame.Position
			local d = math.clamp(r.h * 0.084, 0.25, 0.92)
			local mark = part(
				m.Parent,
				V(d, 0.038, d * 1.36),
				C(p.X, root.Position.Y + 0.09, p.Z) * root.CFrame.Rotation,
				r.color
			)
			mark.Shape = Enum.PartType.Ball
			mark.Transparency = 0.46
			tween:Create(mark, TweenInfo.new(1.42), { Transparency = 1 }):Play()
			debris:AddItem(mark, 1.5)
		end
	end
end

return update
