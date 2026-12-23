local shared = game.ReplicatedStorage.Shared
local cfg = require(shared.StationConfig)
local rules = require(shared.StationRules)
local active = {}
for _, list in { cfg.EGGS, cfg.SECRET_EGGS, { cfg.STARTER_EGG } } do
	for _, egg in list do
		for _, v in egg.odds do
			if v.bp > 0 then
				active[rules.assetOf(v.id, nil)] = v.id
			end
		end
		for _, v in egg.rare do
			if v.ppm > 0 then
				active[rules.assetOf(v.s, v.v)] = v.s
			end
		end
	end
end
local Studio = require(script.Parent.CreatureStudio)

local aura = require(script.Parent.VariantAura)
local cache = setmetatable({}, { __mode = "k" })
local function build(m, bones)
	local pose, unit, stride = Studio.build(m, true)
	local root = bones.root.bone
	local rootCF = m.PrimaryPart.CFrame:ToObjectSpace(root.Parent.CFrame) * root.CFrame
	local links = {}
	for name, v in bones do
		local b = v.bone
		if b.Parent:IsA("Bone") then
			table.insert(links, { b = b, inv = b.CFrame:Inverse(), p = b.Parent.Name, name = name, last = b.Transform })
		end
	end
	return { root = rootCF, pose = pose, links = links, unit = unit, stride = stride, phase = 0, base = m.PrimaryPart }
end
return function(m, bones, anim, t, clock, dt, staged, speedHit)
	local a = m:GetAttribute("Asset")
	if not active[a] or not bones or m:GetAttribute("Species") ~= active[a] then
		return false
	end
	local barn = m:GetAttribute("BarnRoamer")
	if barn then
		aura(m, clock, workspace.CurrentCamera.CFrame)
	end
	local key = if barn and anim == "idle" then m:GetAttribute("BarnActivity") or "Watch" else anim
	if key == "Roam" then
		key = "walk"
	end
	if key == "walk" or key == "run" then
		key = m:GetAttribute("Gait") or (if anim == "run" then "Run" else "walk")
	end
	local prior = cache[m]
	if prior and prior.claws and anim ~= "attack" then
		for _, v in prior.claws do
			v.Enabled = false
		end
	end
	if staged or anim == "magic" or anim == "sleep" then
		if prior then
			prior.key = nil
		end
		return false
	end
	if not barn and not table.find({ "idle", "walk", "run", "hit", "win", "attack", "die" }, anim) then
		return false
	end
	if not barn and anim == "idle" and not m:GetAttribute("AnimalId") then
		return false
	end
	if (workspace.CurrentCamera.CFrame.Position - m.PrimaryPart.Position).Magnitude > 235 then
		return false
	end
	local r = cache[m]
	if not r or r.base ~= m.PrimaryPart or r.named ~= bones then
		local ok, value = pcall(build, m, bones)
		if not ok then
			warn(value)
			return false
		end
		r = value
		r.named = bones
		cache[m] = r
	end
	if
		key == "attack"
		and (active[a] == "lion" or active[a] == "cheetah" or active[a] == "meerkat")
		and not r.claws
	then
		r.claws = {}
		for _i = -1, 1 do
			local tr = Instance.new("Trail")
			tr.Name = "StrikeTrace"
			tr.Enabled = false
			tr.FaceCamera = true
			tr.Lifetime = 0.105
			tr.LightEmission = 0.77
			tr.Transparency = NumberSequence.new(0.19, 1)
			tr.Color = ColorSequence.new(Color3.fromRGB(255, 246, 192), Color3.fromRGB(245, 157, 75))
			local attachment0 = Instance.new("Attachment")
			attachment0.Parent = r.base
			tr.Attachment0 = attachment0
			local attachment1 = Instance.new("Attachment")
			attachment1.Parent = r.base
			tr.Attachment1 = attachment1
			tr.Parent = r.base
			table.insert(r.claws, tr)
		end
	end
	local walking = key == "walk" or key == "Run" or key == "Sprint"
	local speed = 2.63 * (m:GetAttribute("Scale") or 1) * (m:GetAttribute("Stride") or 1)
	if walking then
		local stride = if key == "Sprint" then 0.38 / 1.32 elseif key == "Run" then 0.48 / 1.16 else 0.62
		r.phase = (r.phase + dt * speed * stride / (r.unit * r.stride)) % 1
	end
	if key == "hit" and speedHit then
		key = "Heavy"
	end
	local _, world =
		r.pose(key, if key == "idle" then clock + (m:GetAttribute("AnimalId") or 0) * 0.537 else t, anim, r.phase)
	if r.key ~= key then
		r.key = key
		r.fade = 0
		for _, l in r.links do
			l.from = l.last
		end
	end
	r.fade =
		math.min(1, r.fade + dt / (if key == "hit" or key == "attack" then 0.065 elseif walking then 0.17 else 0.28))
	local blend = r.fade * r.fade * (3 - 2 * r.fade)
	for _, l in r.links do
		local parent = world[l.p]
		if l.p == "root" then
			parent = r.root
		end
		if world[l.name] and parent then
			local goal = l.inv * parent:ToObjectSpace(world[l.name])
			l.b.Transform = if blend == 1 then goal else l.from:Lerp(goal, blend)
			l.last = l.b.Transform
		end
	end
	if r.claws then
		for i, v in r.claws do
			local enabled = key == "attack" and t > 0.25 and t < 0.57
			if enabled then
				local hand = (bones.foot_fr or bones.leg_fr).bone.TransformedWorldCFrame.Position
				local tip = hand + Vector3.yAxis * (i - 2) * r.unit * 0.2 + r.base.CFrame.LookVector * r.unit * 0.4
				v.Attachment0.WorldPosition = tip
				v.Attachment1.WorldPosition = tip + Vector3.yAxis * r.unit * 0.08
			end
			v.Enabled = enabled
		end
	end
	return true, r.phase
end
