-- Private preview cache, confined to the admin viewer's client.
local api = game:GetService("AssetService")
local cache
local V, C = Vector3.new, CFrame.new
local spec = {
	Jaw = { "head", 0, 112, -688 },
	Muzzle = { "head", 0, 147, -729 },
	EarL = { "head", -70, 216, -607 },
	EarR = { "head", 70, 216, -607 },
	BrowL = { "head", -46, 201, -671 },
	BrowR = { "head", 46, 201, -671 },
	RuffL = { "neck1", -96, 125, -534 },
	RuffR = { "neck1", 96, 125, -534 },
	Crest = { "neck1", 0, 235, -538 },
	Bib = { "neck1", 0, 54, -566 },
	BladeL = { "chest", -85, 12, -434 },
	BladeR = { "chest", 85, 12, -434 },
	RibL = { "spine", -66, 6, -116 },
	RibR = { "spine", 66, 6, -116 },
}
local function bake()
	local e = api:CreateEditableMeshAsync(Content.fromUri("rbxassetid://85615418058935"), { FixedSize = false })
	assert(e, "Mesh budget exhausted")
	local ids = {}
	for _, b in e:GetBones() do
		ids[e:GetBoneName(b)] = b
	end
	for n, d in spec do
		ids[n] = e:AddBone({ Name = n, ParentId = ids[d[1]], Virtual = false, CFrame = C(d[2], d[3], d[4]) })
	end
	for _, d in { "fl", "fr", "bl", "br" } do
		local id = ids["foot_" .. d]
		ids["Cuff_" .. d] =
			e:AddBone({ Name = "Cuff_" .. d, ParentId = id, Virtual = false, CFrame = C(e:GetBoneCFrame(id).Position) })
	end
	local key = {}
	local parent = {}
	local pt = {}
	local function find(x)
		while parent[x] ~= x do
			parent[x] = parent[parent[x]]
			x = parent[x]
		end
		return x
	end
	for _, id in e:GetVertices() do
		local p = e:GetPosition(id)
		pt[id] = p
		local k = string.format("%.2f/%.2f/%.2f", p.X, p.Y, p.Z)
		parent[id] = key[k] or id
		key[k] = id
	end
	for _, id in e:GetFaces() do
		local v = e:GetFaceVertices(id)
		for j = 2, 3 do
			parent[find(v[j])] = find(v[1])
		end
	end
	local groups = {}
	for id, p in pt do
		local k = find(id)
		local g = groups[k] or { lo = p, hi = p, n = 0 }
		g.lo = g.lo:Min(p)
		g.hi = g.hi:Max(p)
		g.n += 1
		groups[k] = g
	end

	local counts = {}
	for v, p in pt do
		local g = groups[find(v)]
		local x, y, z = math.abs(p.X), p.Y, p.Z
		local side = if p.X < 0 then "L" else "R"
		local n, w, base
		if g.hi.Z > 400 and g.lo.Z > 90 then
			-- All rays of the sun and the last section of the shaft share one joint.
			if g.n ~= 858 or z >= 580 then
				base = "tail4"
			elseif z >= 447 then
				base = "tail3"
				n = "tail4"
				w = (z - 447) / 133
			elseif z >= 288 then
				base = "tail2"
				n = "tail3"
				w = (z - 288) / 159
			else
				base = "tail"
				n = "tail2"
				w = math.clamp((z - 181) / 107, 0, 1)
			end
		elseif g.lo.Y < -465 and (g.hi.Y < -390 or y <= -405) then
			-- Keep each sole and its separate toe shells together, including the heel.
			base = "foot_" .. (if z < -300 then "f" else "b") .. string.lower(side)
		elseif g.lo.Y >= -430 and g.hi.Y <= -280 and g.lo.Y < -340 then
			local mid = (g.lo + g.hi) * 0.5
			base = "Cuff_" .. (if mid.Z < -300 then "f" else "b") .. (if mid.X < 0 then "l" else "r")
		elseif g.lo.Y < -465 and y < -287 then
			local d = (if z < -300 then "f" else "b") .. string.lower(side)
			base = "lower_" .. d
			n = "Cuff_" .. d
			w = math.clamp((-y - 287) / 83, 0, 1)
		elseif g.n == 2031 and g.lo.Z < -795 then
			base = "head"
			if y > 213 and x > 42 and z > -676 then
				n = "Ear" .. side
				w = math.clamp((y - 213) / 20, 0, 1) * math.clamp((x - 42) / 19, 0, 1)
			elseif y < 116 and z < -664 then
				n = "Jaw"
				w = math.clamp((116 - y) / 32, 0, 1) * math.clamp((-z - 664) / 55, 0, 1)
			elseif z < -720 then
				n = "Muzzle"
				w = 0.67 * math.clamp((-z - 720) / 42, 0, 1)
			end
		elseif g.n == 402 and g.lo.Z < -650 and g.lo.Y > 160 then
			n = "Brow" .. side
			w = 0.85
			base = "head"
		elseif g.lo.Z < -368 and (g.hi.Y > 140 or g.n == 246 and g.lo.Y < -240) and g.lo.Y > -269 and g.n < 1100 then
			local middle = (g.lo + g.hi) * 0.5
			n = if middle.Y > 256
				then "Crest"
				elseif middle.Y < 29 then "Bib"
				elseif middle.X < 0 then "RuffL"
				else "RuffR"
			w = math.clamp(0.3 + math.abs(z + 535) / 245 + math.max(0, x - 94) / 263, 0.3, 0.93)
			base = "neck1"
		elseif g.n == 1281 and g.lo.Z < -470 and x > 24 then
			n = (if z < -285 then "Blade" else "Rib") .. side
			w = 0.66 * math.clamp((x - 24) / 65, 0, 1) * math.clamp((y + 205) / 140, 0, 1)
			base = if z < -285 then "chest" elseif z < 10 then "spine" else "body"
		elseif (g.n == 150 or g.n == 144) and g.lo.Y < -465 and z < -350 and y > -137 then
			n = "Blade" .. side
			base = if p.X < 0 then "leg_fl" else "leg_fr"
			w = 0.54 * math.clamp((y + 137) / 160, 0, 1)
		end
		if base then
			if n and w > 0.001 then
				counts[n] = (counts[n] or 0) + 1
				e:SetVertexBones(v, { ids[base], ids[n] })
				e:SetVertexBoneWeights(v, { 1 - w, w })
			else
				e:SetVertexBones(v, { ids[base] })
				e:SetVertexBoneWeights(v, { 1 })
			end
		end
	end
	local part = api:CreateMeshPartAsync(Content.fromObject(e))
	return { part = part, mesh = e, counts = counts }
end
local B = {}
function B.prepare(m)
	if not cache then
		cache = bake()
	end
	local mesh = m:FindFirstChildWhichIsA("MeshPart", true)
	local size, cf, tex = mesh.Size, mesh.CFrame, mesh.TextureID
	mesh:ApplyMesh(cache.part)
	mesh.TextureID = tex
	mesh.Size = size
	mesh.CFrame = cf
	m:SetAttribute("Benchmark", true)
	return cache.counts
end
function B.bind(m)
	local mesh = m:FindFirstChildWhichIsA("MeshPart", true)
	local scale = mesh.Size / mesh.MeshSize
	local bones = {}
	for n, d in spec do
		local parent = mesh:FindFirstChild(d[1], true)
		local bone = Instance.new("Bone")
		bone.Name = n
		bone.CFrame = parent.WorldCFrame:ToObjectSpace(mesh.CFrame * C(V(d[2], d[3], d[4]) * scale))
		bone.Parent = parent
		bones[n] = { bone = bone, axis = mesh.CFrame:ToObjectSpace(bone.WorldCFrame).Rotation }
	end
	return bones
end
function B.controller(m)
	local bones = B.bind(m)
	local function adjust(n, x, y, z, p)
		local b = bones[n]
		b.bone.Transform = C(p or Vector3.zero) * CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
	end
	local sin, cos, pi = math.sin, math.cos, math.pi
	local previous, lastKey, lastYaw = nil, nil, 0
	local follow, velocity = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
	local mane, maneSpeed = 0, 0
	return function(key, t, step, yaw, breath, slump, swipe, lash, beat, running)
		local walk = key == "walk"
		local angle = 2 * pi * step
		local dt = if previous and key == lastKey then t - previous else -1
		local speed = if dt > 0 then math.clamp((yaw - lastYaw) / dt, -180, 180) else 0
		local desired = (if walk then 12 * sin(angle - 0.42) else 12 * sin(t * 2.1)) - 0.14 * speed + lash * 16
		if dt < 0 or dt > 0.22 then
			for i = 1, 4 do
				follow[i] = desired
				velocity[i] = 0
			end
			mane = 0
			maneSpeed = 0
		elseif dt > 0 then
			local count = math.ceil(dt * 120)
			local h = dt / count
			for _ = 1, count do
				for i = 1, 4 do
					local target = if i == 1 then desired else follow[i - 1]
					local freq = 18 - i * 1.65
					velocity[i] += ((target - follow[i]) * freq * freq - 1.46 * freq * velocity[i]) * h
					follow[i] += velocity[i] * h
				end
				maneSpeed += (-speed * 13 - 245 * mane - 21 * maneSpeed) * h
				mane += maneSpeed * h
			end
		end
		previous = t
		lastKey = key
		lastYaw = yaw
		local roar = if key == "win"
				or key == "magic"
				or key == "flare"
			then beat(0.13, 0.55, 0.91, 1.43)
			elseif key == "sunfall" then beat(0.32, 1.1, 1.5, 1.94)
			elseif key == "attack" then beat(0.12, 0.33, 0.54, 0.76)
			else 0
		local lap = if key == "Drink" then beat(0.7, 1.1, 3.8, 4.52) * (0.5 + 0.5 * sin(9 * t)) else 0
		if key == "Eat" then
			lap = beat(0.7, 1.12, 3.89, 4.4) * (0.85 + 0.81 * cos(11 * t))
		elseif key == "Groom" then
			lap = beat(0.12, 1.03, 4.06, 5.16) * (0.74 + 0.74 * cos(6.3 * (t - 1.27)))
		elseif key == "Heavy" then
			roar = beat(0.43, 0.73, 1, 1.34)
		end
		local pant = if running then 1.8 + 0.9 * sin(t * 9) else 0.48 + 0.42 * breath
		local blink = math.max(0, cos(2 * pi * (t - 1.7) / 3.84)) ^ 228
		pant *= 1 - slump
		blink = math.max(blink, slump)
		adjust("Jaw", -pant - 6.8 * roar - 3 * lap, 0, 0)
		adjust("Muzzle", 0.42 * roar, 0, 0, V(0, 0.013 * roar + 0.004 * breath, -0.008 * roar))
		for _, side in { "L", "R" } do
			local sign = if side == "L" then -1 else 1
			local flick = math.max(0, cos(t * 2.14 + sign * 0.65)) ^ 36 * (1 - 0.85 * slump)
			if key == "Sleep" then
				flick = if sign < 0 then beat(2.04, 2.14, 2.19, 2.48) else beat(7.1, 7.2, 7.26, 7.56)
			end
			local load = if walk then -sign * cos(angle - 1.92) else sign * swipe
			adjust(
				"Ear" .. side,
				8 * flick + 14 * roar,
				sign * (17 * flick - 7 * slump),
				sign * (4 * sin(t * 2) - 14 * roar)
			)
			adjust("Brow" .. side, 0, 0, sign * (5 * roar + 2 * blink), V(0, -0.054 * blink + 0.024 * roar, 0))
			local free = 1 - 0.82 * slump
			adjust(
				"Ruff" .. side,
				(2 * breath - 3 * load) * free,
				math.clamp(mane, -8, 8) * free,
				sign * (1.4 * breath + 3 * roar) * free
			)
			adjust(
				"Blade" .. side,
				load * 4.5,
				0,
				sign * load * 2,
				V(sign * (0.024 * breath + 0.025 * math.abs(load)), -0.072 * load, -0.122 * load)
			)
			adjust("Rib" .. side, 0, 0, sign * 0.8 * breath, V(sign * 0.054 * breath, 0.035 * breath, 0))
		end
		adjust(
			"Crest",
			(1.8 * breath + 3 * lash) * (1 - 0.8 * slump),
			mane * 0.68 * (1 - slump),
			1.4 * sin(t * 2) * (1 - slump)
		)
		adjust("Bib", -1.6 * breath + 3 * roar, mane * 0.46, 0)
		return follow
	end
end
return B
