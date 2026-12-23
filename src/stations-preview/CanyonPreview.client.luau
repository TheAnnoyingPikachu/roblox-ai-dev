-- Never in the public game (decision 0203).
local StationConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("StationConfig"))
if game.GameId == StationConfig.PRODUCTION_UNIVERSE then
	return
end
-- Canyon study. Additional client scenery only. Nothing writes to the terrain or original map.
local player = game.Players.LocalPlayer
local map = require(game.ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ValleyMap"):WaitForChild("SelectMap"))
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local pi, cos, sin, rad = math.pi, math.cos, math.sin, math.rad
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include
ground.FilterDescendantsInstances = { workspace.Terrain }
local function sample(p)
	return workspace:Raycast(V(p.X, 650, p.Z), V(0, -760, 0), ground)
end
local function point(a, r)
	return V(cos(a) * r, 0, sin(a) * r)
end
local function zone(p)
	if p.X * p.X + p.Z * p.Z < 202 ^ 2 then
		return Vector3.zero
	end
	local x, z = math.round(p.X / 2200), math.round((p.Z - 1800) / 2200)
	if math.abs(x) > 1 or z < 0 or z > 2 then
		return
	end
	local c = V(x * 2200, 0, 1800 + z * 2200)
	if (p - c).Magnitude < 825 then
		return c
	end
end
local function sculpt(group, center)
	local hub = center == Vector3.zero
	local rng = Random.new(if hub then 316 else 951)
	local function r(a, b)
		return rng:NextNumber(a, b)
	end
	local function pick(t)
		return t[rng:NextInteger(1, #t)]
	end
	local rim = true
	local function rock(cf, w, h, d, color, name)
		if rim then
			local dir = ((cf.Position - center) * V(1, 0, 1)).Unit
			local half = (
				math.abs(cf.RightVector:Dot(dir)) * w
				+ math.abs(cf.UpVector:Dot(dir)) * h
				+ math.abs(cf.LookVector:Dot(dir)) * d
			) * 0.5
			local shift = (if hub then 158 else 722) + half - (cf.Position - center):Dot(dir)
			if shift > 0 then
				cf = cf + dir * shift
			end
		end
		local part = Instance.new("Part")
		part.Name = name or "Stratum"
		part.Size = V(w, h, d)
		part.CFrame = cf
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Material = if name == "Foliage" then Enum.Material.Grass else Enum.Material.Sandstone
		part.Color = Color3.fromHex(color)
		if name == "Foliage" and w > h and h > d * 0.35 and w < 2 * d then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		end
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = group
	end
	local desert = { "895039", "a55b3f", "bf744b", "cc8a59", "edb574" }
	local sun = { "9e6546", "bb7950", "cd905c", "e1a970", "efc485" }
	local cool = { "524855", "6b5b60", "876e68", "a58776", "c5a083" }
	local lush = { "465658", "556968", "74847a", "95a18a", "b6b999" }
	local function plants(cf, s)
		for j = 1, 3 do
			local sz = s * r(0.65, 1.14)
			rock(
				cf * C((j - 2) * s * 0.76, sz * 0.23, r(-0.35, 0.35) * s) * A(0.12, r(-0.5, 0.5), r(-0.2, 0.2)),
				sz * 1.36,
				sz * 0.92,
				sz * 1.22,
				pick({ "547740", "719642", "779744", "96af50" }),
				"Foliage"
			)
		end
	end
	local function column(base, w, h, d, pal, green, small)
		local cf = base * A(0, r(-0.2, 0.2), r(-0.084, 0.084))
		local a, b = r(0.25, 0.48), r(0.65, 0.86)
		local shift = r(-0.07, 0.07)
		local function layer(lo, hi, scale, index, off)
			rock(
				cf * C(shift * w * lo, (lo + hi) * 0.5 * h, off * d) * A(0, r(-0.045, 0.045), 0),
				w * scale,
				(hi - lo) * h,
				d * scale,
				pal[index]
			)
		end
		layer(-0.36, a, 1.16, 2, -0.035)
		if not small then
			rock(cf * C(0, 0.058 * h, -d * 0.19) * A(0.19, 0.11, 0.035), w * 1.28, h * 0.51, d * 1.17, pal[2])
			rock(cf * C(-0.12 * w, 0.03 * h, -0.41 * d) * A(0.26, -0.17, -0.06), w * 0.78, h * 0.35, d * 0.99, pal[3])
		end
		layer(a - 0.055, b, 1.025, 3, 0)
		if not small then
			layer(a - 0.04, a + 0.024, 1.055, 1, 0.023)
		end
		layer(b - 0.055, 1, 0.9, 4, 0.046)
		layer(0.965, 1.035, 0.96, 5, 0.065)
		if not small then
			local offset = if r(0, 1) > 0.5 then 1 else -1
			rock(
				cf * C(w * 0.28 * offset, h * 0.55, -d * 0.19) * A(0.056, 0.44 * offset, 0.032),
				w * 0.51,
				h * 0.76,
				d * 0.77,
				pal[3]
			)
			rock(
				cf * C(-w * 0.26 * offset, h * 0.27, -d * 0.31) * A(0.114, -0.35 * offset, -0.09),
				w * 0.56,
				h * 0.55,
				d * 0.74,
				pal[2]
			)
		end
		if green or (hub and not small and w > 28) then
			rock(cf * C(shift * w, h * 1.046, d * 0.065), w * 0.91, h * 0.035, d * 0.91, "839b4c", "Foliage")
			plants(cf * C(shift * w, h * 1.07, -d * 0.19), math.min(w * 0.19, 12))
			if not small then
				for j = 1, 3 do
					local length = h * r(0.08, 0.31)
					rock(
						cf * C(shift * w + w * (0.13 + j * 0.064), 1.05 * h - length * 0.5, -0.425 * d),
						w * 0.048,
						length,
						d * 0.038,
						if j == 2 then "748c42" else "59753e",
						"Foliage"
					)
				end
			end
		end
	end
	-- Beyond the walkable rim. Leave the battle approach, peak and waterfall clear.
	local n = if hub then 16 else 36
	for i = 1, n do
		if not group.Parent then
			return
		end
		local deg = if hub then -46 + 272 * (i - 1) / (n - 1) else (i - 1) * 360 / n
		local a = rad(deg + r(-2, 2))
		if not hub and ((deg >= 308 and deg <= 337) or (deg >= 150 and deg <= 182)) then
			continue
		end
		local rad0 = if hub then r(200, 222) else r(772, 787)
		local site = center + point(a, rad0)
		local pal = if hub
			then (if i <= 3 or i >= n - 2 then cool else lush)
			elseif deg > 285 or deg <= 35 then lush
			elseif deg > 200 and deg < 269 then desert
			else cool
		local s = if hub then 0.39 else 1
		local width = r(78, 123) * s
		local tall = (if i % 3 == 1 then r(300, 390) else r(155, 305)) * s
		local base = CFrame.lookAt(site, V(center.X, 0, center.Z))
		column(base, width, tall, 72 * s, pal, i % 3 == 0, false)
		for _, side in { -1, 1 } do
			local h = tall * r(0.34, 0.78)
			column(
				base * C(side * width * r(0.38, 0.74), 0, -23 * s),
				width * r(0.48, 0.75),
				h,
				52 * s,
				pal,
				side == 1 and i % 2 == 1,
				false
			)
		end
		if hub or i % 2 == 1 then
			local shelf = base * C(0, tall * 0.34, -43 * s)
			rock(shelf, width * 0.85, s * 19, s * 36, pal[3])
			rock(shelf * C(0, s * 10, 0), width * 0.84, s * 3, s * 35, "759443", "Foliage")
			plants(shelf * C(-width * 0.13, s * 13, -6 * s), s * 8)
			for j = 1, 4 do
				local len = (12 + 7 * (j % 3)) * s
				rock(
					shelf * C(width * (0.2 - j * 0.055), s * 11 - len / 2, -s * 18),
					s * 3,
					len,
					s * 2,
					"517441",
					"Foliage"
				)
			end
		end
		if i % 3 == 0 then
			task.wait()
		end
	end
	rim = false
	-- Grounded shoulder rocks only on high, unused slopes. Never dress paths, pads or water.
	local function safe(p, margin)
		local u = p - center
		if not hub then
			for _, g in map.GROUNDS do
				if (u.X - g.x) ^ 2 + (u.Z - g.z) ^ 2 < (map.PAD + margin + 8) ^ 2 then
					return false
				end
				local along = V(g.x, 0, g.z).Unit
				if math.abs(u:Dot(V(-along.Z, 0, along.X))) < margin + 32 and u:Dot(along) > 0 then
					return false
				end
			end
		end
		for j = 0, 6 do
			local hit = sample(p + point(j * pi / 3, if j == 0 then 0 else margin))
			if
				not hit
				or hit.Material == Enum.Material.Ground
				or hit.Material == Enum.Material.Water
				or hit.Material == Enum.Material.LeafyGrass
			then
				return false
			end
		end
		return true
	end
	if not hub then
		for i = 1, 64 do
			if not group.Parent then
				return
			end
			local a = if i <= 40
				then i * pi / 20 + r(-0.051, 0.051)
				else rad(map.SPLITS[(i - 41) % 6 + 1]) + r(-0.046, 0.046)
			local d = if i <= 40 then r(365, 405) else r(465, 688)
			local p = center + point(a, d)
			local hit = sample(p)
			if hit and hit.Position.Y > 44 and safe(p, 30) then
				local pos = hit.Position
				if math.abs(pos.X - center.X) < 37 and pos.Z < center.Z then
					continue
				end
				local base = CFrame.lookAt(pos, V(center.X, pos.Y, center.Z)) * A(0, r(-0.38, 0.38), 0)
				local palette = if hit.Material == Enum.Material.Sand
					then sun
					elseif hit.Material == Enum.Material.Sandstone then desert
					else lush
				local size = r(13, 24)
				column(base * C(0, -size * 0.32, 0), size * 1.3, size * 1.22, size * 0.96, palette, i % 3 == 0, true)
				for j = 1, 3 do
					local off = base * V((j - 2) * size * 0.76, 0, -size * r(0.26, 0.63))
					local g = sample(off)
					if g and g.Material == hit.Material then
						local cf = C(g.Position) * base.Rotation * A(0.08, r(-0.18, 0.18), r(-0.18, 0.18))
						rock(cf, size * 0.91, size * r(0.36, 0.86), size * 0.7, palette[3])
						if j == 1 then
							plants(cf * C(0, size * 0.3, 0), size * 0.22)
						end
					end
				end
			end
			if i % 6 == 0 then
				task.wait()
			end
		end
	end
	group:SetAttribute("Ready", true)
end
local current, layer
local function clear()
	if layer then
		layer:Destroy()
		layer = nil
	end
	current = nil
end
local elapsed = 1
local link = game:GetService("RunService").Heartbeat:Connect(function(dt)
	elapsed += dt
	if elapsed < 0.65 then
		return
	end
	elapsed = 0
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local nextZone = if root and script:GetAttribute("Active") ~= false then zone(root.Position) else nil
	if current == nextZone then
		return
	end
	clear()
	if not nextZone then
		return
	end
	current = nextZone
	local group = Instance.new("Folder")
	group.Name = "CanyonPreview"
	group.Parent = workspace
	layer = group
	task.spawn(function()
		for _ = 1, 12 do
			if not group.Parent then
				return
			end
			if nextZone == Vector3.zero or (sample(nextZone + V(390, 0, 0)) and sample(nextZone - V(390, 0, 0))) then
				break
			end
			task.wait(0.5)
		end
		if group.Parent then
			sculpt(group, nextZone)
		end
	end)
end)
script.Destroying:Connect(function()
	link:Disconnect()
	clear()
end)
