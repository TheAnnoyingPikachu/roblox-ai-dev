-- SavannahLife: client-only scenery. Active=false restores the world palette and removes our folder.
-- Never in the public game (decision 0203).
local StationConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("StationConfig"))
if game.GameId == StationConfig.PRODUCTION_UNIVERSE then
	return
end
local Run = game:GetService("RunService")
local Players = game:GetService("Players")
local me = Players.LocalPlayer
local land = workspace.Terrain
local map = require(game.ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ValleyMap"):WaitForChild("SelectMap"))
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local sin, cos, pi = math.sin, math.cos, math.pi
local Y = Vector3.yAxis
local M = Enum.Material
local colour = Color3.fromHex
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Include
ray.FilterDescendantsInstances = { land }
local function floor(x, z)
	return workspace:Raycast(V(x, 320, z), -Y * 510, ray)
end
local function radial(a, r)
	return V(cos(a) * r, 0, sin(a) * r)
end
local function build(center, hub)
	local group = Instance.new("Folder")
	group.Name = "SavannahLife"
	group.Parent = workspace
	local anim = {}
	local dest = group
	local count = 0
	local lite = game:GetService("UserInputService").TouchEnabled
	local rng = Random.new(if hub then 514 else 2801)
	local function rand(a, b)
		return rng:NextNumber(a, b)
	end
	local function pick(t)
		return t[rng:NextInteger(1, #t)]
	end
	local function part(name, cf, sz, col, form, shade)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = sz
		p.CFrame = cf
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = shade == true
		p.Material = M.SmoothPlastic
		p.Color = colour(col)
		if form == "round" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
		elseif form then
			p.Shape = form
		end
		p.Parent = dest
		count += 1
		return p
	end
	local function limb(a, b, w, col)
		return part(
			"Acacia",
			CFrame.lookAt((a + b) * 0.5, b) * A(0, 0, 0.4),
			V(w, w, (b - a).Magnitude + w * 0.48),
			col,
			nil,
			true
		)
	end
	local function acacia(p, s)
		local a = rand(0, 6.28)
		local elbow = p + Y * 9 * s + radial(a, s * 2)
		local bark = pick({ "714536", "6b4431", "805238" })
		limb(p - Y * 1.3 * s, elbow, 2.25 * s, bark)
		local tint = pick({
			{ "487036", "6c9439", "95b84b" },
			{ "3c7047", "58944b", "8abc54" },
			{
				"677931",
				"91a43d",
				"b7be52",
			},
		})
		for k = 1, 3 do
			local angle = a + k * 2.094
			local fork = elbow + radial(angle, rand(3, 5) * s) + Y * rand(2, 4) * s
			local tip = elbow
				+ radial(angle, (if k == 1 then 3 else 8) * s)
				+ Y * (if k == 1 then 10 else rand(5, 7)) * s
			limb(elbow, fork, 1.36 * s, bark)
			limb(fork, tip, 0.94 * s, bark)
			local width = rand(14, 19) * s
			local cf = C(tip) * A(rand(-0.09, 0.09), angle, rand(-0.06, 0.06))
			part("Shade", cf, V(width, 3.9 * s, width * 0.83), tint[1], "round", true)
			part("Crown", cf * C(0.55 * s, 1.25 * s, 0), V(width * 0.95, 4.1 * s, width * 0.81), tint[2], "round", true)
			part(
				"Sunlit leaves",
				cf * C(-1 * s, 2.48 * s, 0.4 * s),
				V(width * 0.65, 2.5 * s, width * 0.62),
				tint[3],
				"round"
			)
		end
	end
	local function stones(p, s)
		local a = rand(0, 6.28)
		local palette = pick({ { "a97452", "be855c", "d69e6b" }, { "887361", "ad8f72", "c2a88a" } })
		for n = 1, 3 do
			local q = s * (1.28 - 0.28 * n)
			local pos = p + radial(a + n * 2.3, (n - 1) * s) * 1.7
			part("Weathered stone", C(pos) * A(0.14, a + n, 0.15), V(5 * q, 2.7 * q, 3.9 * q), palette[n], nil, true)
		end
	end
	local function tuft(p, s, wet, bloom)
		local a = rand(0, 6)
		local palette = if wet
			then { "216e56", "42935c", "7ab946", "b2d05e" }
			else { "889036", "abb445", "d2b84c", "e5bd5c" }
		for i = 1, 5 do
			local h = s * rand(1.3, 2.8)
			local tilt = if wet then 0.28 + i * 0.18 else 0.18 + i * 0.13
			local cf = C(p - Y * 0.18) * A(0, a + i * 2.4, 0) * A(tilt, 0, 0) * C(0, h * 0.46, 0)
			part(
				"Blade",
				cf,
				V((if wet then 0.78 else 0.38) * s, h, 0.25 * s),
				palette[1 + (i % 4)],
				Enum.PartType.Wedge
			)
		end
		if bloom then
			local hue = pick({ "ff7046", "ffbe25", "fff1cc", "ff904a" })
			for j = 1, 3 do
				local top = p + radial(a + 2.09 * j, s * 0.68) + Y * s * rand(1.55, 2.3)
				part("Stem", C((top + V(top.X, p.Y, top.Z)) * 0.5), V(0.1 * s, top.Y - p.Y, 0.1 * s), "577c36")
				part("Wildflower", C(top) * A(0.26, j, 0.2), V(0.82, 0.51, 0.82) * s, hue, "round")
				part("Pollen", C(top + Y * 0.21 * s), V(0.37, 0.25, 0.37) * s, "ffc437", "round")
			end
		end
	end
	local function scrub(p, s)
		local a = rand(0, 6.28)
		for j = 1, 4 do
			local q = radial(j * 2.39 + a, 1.65 * s)
			local k = rand(0.8, 1.24) * s
			local cf = C(p + q + Y * k * 0.7) * A(rand(-0.3, 0.3), a + j, 0.19)
			part("Scrub", cf, V(3.5, 2.8, 3.2) * k, if j % 2 == 0 then "517a37" else "69953f", "round", true)
			if j % 2 == 1 then
				part("New growth", cf * C(0.3 * k, 0.79 * k, 0), V(2.85, 1.95, 2.6) * k, "a4bd4b", "round")
			end
		end
	end
	local function wings(p, bird)
		local s = if bird then 2.6 else 0.47
		local hue = if bird then "483933" else pick({ "ff852e", "62dede", "ffce3c" })
		local function wing()
			return part(
				if bird then "Swallow" else "Butterfly",
				C(p),
				V(s, s * 0.11, s * 0.64),
				hue,
				Enum.PartType.Wedge
			)
		end
		table.insert(anim, { p = p, l = wing(), r = wing(), bird = bird, s = s, a = rand(0, 6.28) })
	end
	local function pollen(p)
		local anchor = part("Motes", C(p + Y * 2), V(12, 2, 12), "ffffff")
		anchor.Transparency = 1
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Rate = 1.4
		e.Lifetime = NumberRange.new(2, 4)
		e.Speed = NumberRange.new(0.4, 1.2)
		e.Size = NumberSequence.new(0.23)
		e.Acceleration = V(0.55, 0.28, 0.1)
		e.Color = ColorSequence.new(colour("fff0a8"))
		e.LightEmission = 0.55
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.45, 0.22),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Parent = anchor
	end
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { group, land }
	local function clear(p, w)
		for _, v in workspace:GetPartBoundsInBox(C(p + Y * 3), V(w, 6, w), overlap) do
			if v.Transparency < 0.95 and v.Size.Y > 0.3 and v.Position.Y + v.Size.Y * 0.5 > p.Y + 0.45 then
				return false
			end
		end
		return true
	end
	local function allowed(x, z)
		if hub then
			return x * x + z * z > 52 ^ 2 and math.abs(x) > 14 and math.abs(z) > 14
		end
		if x * x + z * z < 108 ^ 2 or (math.abs(x) < 32 and z < 0 and z > -255) then
			return false
		end
		if math.abs(x - 80) < 62 and math.abs(z + 200) < 58 then
			return false
		end
		for _, g in map.GROUNDS do
			if (x - g.x) ^ 2 + (z - g.z) ^ 2 < (map.PAD + 9) ^ 2 then
				return false
			end
		end
		return true
	end
	local function relic(x, z)
		local v = floor(center.X + x, center.Z + z)
		if not v or v.Material ~= M.Sand or v.Normal.Y < 0.86 or not clear(v.Position, 16) then
			return
		end
		local base = C(v.Position) * A(0, rand(-0.38, 0.38), rand(-0.13, 0.13))
		local h = rand(6.2, 8.4)
		part("Old sandstone", base * C(0, h * 0.41, 0), V(4, h * 1.2, 2.4), "a57450", nil, true)
		part("Lintel", base * C(0, h, 0), V(4.7, 0.82, 3), "c09161", nil, true)
		part("Inlay", base * C(0, h * 0.65, 1.22) * A(0, 0, pi / 4), V(1.95, 1.95, 0.1), "70523f")
		part("Amber", base * C(0, h * 0.65, 1.31) * A(0, 0, pi / 4), V(1.23, 1.23, 0.12), "f0ba55")
		stones(v.Position, 1.2)
		scrub(v.Position + V(2, 0, 1), 0.93)
	end
	local cells = {}
	local function garden()
		local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		if not root or hub then
			return
		end
		local pos = root.Position - center
		local x0, z0 = math.round(pos.X / 34), math.round(pos.Z / 34)
		for key, c in cells do
			if math.abs(c.x - x0) > 4 or math.abs(c.z - z0) > 4 then
				c.f:Destroy()
				cells[key] = nil
			end
		end
		local prevRng = rng
		local budget = 6
		for i = -4, 4 do
			for j = -4, 4 do
				local x, z = x0 + i, z0 + j
				local key = x * 500 + z
				if cells[key] or budget <= 0 then
					continue
				end
				budget -= 1
				dest = Instance.new("Folder")
				dest.Name = "Understory"
				dest.Parent = group
				cells[key] = { x = x, z = z, f = dest }
				rng = Random.new(120345 + x * 503 + z)
				for k = 1, (if lite then 1 else 2) do
					local xx, zz = x * 34 + rand(-14, 14), z * 34 + rand(-14, 14)
					local radius = math.sqrt(xx * xx + zz * zz)
					local gate = math.abs(xx) > 12 and math.abs(xx) < 32 and zz < -98 and zz > -130
					local rim = radius > 91 and radius < 118 and math.abs(xx) > 9
					if not (gate or rim or allowed(xx, zz)) then
						continue
					end
					local hit = floor(center.X + xx, center.Z + zz)
					if
						not hit
						or hit.Normal.Y < 0.85
						or not (hit.Material == M.Sand or hit.Material == M.Grass or hit.Material == M.Mud)
					then
						continue
					end
					local p = hit.Position
					if not clear(p, 6) then
						continue
					end
					local s = rand(0.75, 1.18)
					if k == 1 and not rim then
						scrub(p, s)
					else
						tuft(p, s, gate or rim or k == 2, k == 2 or gate or rim)
					end
				end
			end
		end
		dest = group
		rng = prevRng
	end
	local trees = {}
	local lastGarden = 0
	local planted = false
	local function grow()
		-- Let the streamed terrain and station props arrive before picking clear ground.
		for attempt = 1, 16 do
			if not group.Parent then
				return
			end
			local ready = 0
			for j = 1, 12 do
				local pos = center + radial(j * pi / 6, if hub then 130 else 610)
				if floor(pos.X, pos.Z) then
					ready += 1
				end
			end
			if ready >= 11 and attempt >= 4 then
				break
			end
			task.wait(0.32)
		end
		if not group.Parent then
			return
		end
		planted = true
		if not hub then
			relic(-41, -306)
			relic(39, -317)
		end
		local function sample(x, z, large)
			if not allowed(x, z) then
				return
			end
			local r = floor(center.X + x, center.Z + z)
			if not r or r.Normal.Y < (if large then 0.93 else 0.81) then
				return
			end
			local mat = r.Material
			if mat ~= M.Mud and mat ~= M.Grass and mat ~= M.Sand and mat ~= M.Sandstone then
				return
			end
			local p = r.Position
			if large then
				for _, a in trees do
					if (p - a).Magnitude < 49 then
						return
					end
				end
				if not clear(p, 20) then
					return
				end
				for j = 1, 6 do
					local q = p + radial(j * pi / 3, 10)
					local v = floor(q.X, q.Z)
					if not v or v.Material == M.Ground or v.Material == M.Water then
						return
					end
				end
				table.insert(trees, p)
				local s = rand(0.76, 1.42)
				acacia(p, s)
				local dir = rand(0, 6.28)
				local base = p + radial(dir, 2.4 * s)
				scrub(base, s * 1.55)
				stones(p - radial(dir, 2 * s), s * 1.35)
				tuft(p + radial(dir + 1, 4 * s), s * 1.55, true, #trees % 2 == 0)
				if #trees % 3 == 0 and not lite then
					local q = p + radial(dir + 2, 7 * s)
					local v = floor(q.X, q.Z)
					if v and v.Material == mat then
						scrub(v.Position, s * 1.2)
					end
				end
			elseif not clear(p, if hub then 7 else 5) then
				return
			end
			local wet = mat == M.Grass or (x + 212) ^ 2 + (z - 212) ^ 2 < 110 ^ 2
			local size = rand(0.64, if hub then 0.98 else 1.25)
			local flowers = rand(0, 1) < (if wet or hub then 0.55 else 0.22)
			tuft(p, size, wet or hub, flowers)
			if hub and rand(0, 1) < 0.45 then
				scrub(p, size * 0.86)
			end
			if flowers and #anim < 22 and rand(0, 1) < 0.65 then
				wings(p, false)
				pollen(p)
			end
			if not large and not hub and rand(0, 1) < 0.16 then
				stones(p, size * 0.65)
			end
			if not hub and not lite then
				do
					local q = p + radial(rand(0, 6.28), rand(2, 6))
					local v = floor(q.X, q.Z)
					if v and v.Material == mat and v.Normal.Y > 0.78 then
						tuft(v.Position, size * rand(0.45, 0.82), wet, false)
					end
				end
			end
		end
		for j = 1, 5 do
			wings(center + Y * (if hub then 52 else 99) + V(j * 6, j % 3 * 4, j * 7), true)
		end
		if not hub then
			for j = 1, 185 do
				if not group.Parent then
					return
				end
				local a = rand(0, 6.28)
				local d = if j <= 31 then rand(167, 278) else rand(275, 683)
				sample(cos(a) * d, sin(a) * d, true)
				if j % 8 == 0 then
					task.wait()
				end
				if #trees >= (if lite then 30 else 48) then
					break
				end
			end
			for j = 1, 36 do
				if not group.Parent then
					return
				end
				local a = j * pi / 18
				for d = 40, 86, 4 do
					local q = map.POND
					local pos = center + V(q.x, 0, q.z) + radial(a, d)
					local r = floor(pos.X, pos.Z)
					if
						r
						and r.Material ~= M.Water
						and r.Normal.Y > 0.76
						and r.Material ~= M.Ground
						and r.Position.Y < 23
					then
						if clear(r.Position, 8) then
							tuft(r.Position, rand(1, 1.65), true, j % 5 == 0)
							if j % 4 == 0 then
								stones(r.Position, 0.78)
							end
						end
						break
					end
				end
				if j % 4 == 0 then
					task.wait()
				end
			end
		end
		for j = 1, (if hub then 140 else 420) do
			if not group.Parent then
				return
			end
			local a = rand(0, 6.28)
			local d = if hub then rand(58, 147) elseif j < 100 then rand(108, 205) else rand(182, 648)
			sample(cos(a) * d, sin(a) * d, false)
			if j % 9 == 0 then
				task.wait()
			end
			if count > (if hub then 520 elseif lite then 1960 else 3360) then
				break
			end
		end
		group:SetAttribute("Trees", #trees)
		group:SetAttribute("Parts", #group:GetChildren())
	end
	task.spawn(grow)
	return function(dt)
		if not dt then
			group:Destroy()
			return
		end
		local t = os.clock()
		if planted and t - lastGarden > 0.12 then
			garden()
			lastGarden = t
		end
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		for _, v in anim do
			if not v.bird and (cam.CFrame.Position - v.p).Magnitude > 175 then
				continue
			end
			local a = v.a + t * 0.68
			local at, tilt
			if v.bird then
				local b = t * (if hub then 0.12 else 0.065)
				local radius = if hub then 76 else 215
				local pos = v.p + radial(b, radius) + Y * 5 * sin(2 * b + v.a)
				at = CFrame.lookAt(pos, pos + radial(b + pi * 0.5, 1)) * A(0, 0, 0.19)
				tilt = 0.21 + math.max(0, sin(a)) * 0.54 * sin(9 * t + v.a)
			else
				local pos = v.p + radial(a, 2.6) + Y * (2.9 + 0.56 * sin(3 * a) + 0.28 * sin(7 * a))
				at = CFrame.lookAt(pos, pos + radial(a + pi * 0.5, 1))
				tilt = 0.72 + 0.61 * sin(t * 17 + v.a)
			end
			v.l.CFrame = at * A(0, 0, -tilt) * C(-v.s * 0.47, 0, 0)
			v.r.CFrame = at * A(0, 0, tilt) * C(v.s * 0.47, 0, 0)
		end
	end
end
local zone, draw
local timer, frame = 1, 0
local original = {}
local palette = { [M.Sand] = "bf935d", [M.Rock] = "827d70", [M.Mud] = "bb8a46", [M.Grass] = "639748" }
local function reset()
	if draw then
		draw()
		draw = nil
	end
	zone = nil
	for mat, c in original do
		if land:GetMaterialColor(mat):ToHex():lower() == palette[mat] then
			land:SetMaterialColor(mat, c)
		end
	end
	table.clear(original)
end
local function location(pos)
	if pos.X ^ 2 + pos.Z ^ 2 < 208 ^ 2 then
		return Vector3.zero
	end
	local x, z = math.round(pos.X / 2200), math.round((pos.Z - 1800) / 2200)
	if math.abs(x) > 1 or z < 0 or z > 2 then
		return
	end
	local center = V(x * 2200, 0, z * 2200 + 1800)
	if (pos - center).Magnitude < 830 then
		return center
	end
end
local conn = Run.Heartbeat:Connect(function(dt)
	timer += dt
	frame += dt
	if timer > 0.8 then
		timer = 0
		local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		local site = if root and script:GetAttribute("Active") ~= false then location(root.Position) else nil
		if zone ~= site then
			reset()
			if site and floor(site.X, site.Z) and (site == Vector3.zero or floor(site.X + 105, site.Z)) then
				zone = site
				for mat, c in palette do
					original[mat] = land:GetMaterialColor(mat)
					land:SetMaterialColor(mat, colour(c))
				end
				draw = build(site, site == Vector3.zero)
			end
		end
	end
	if draw and frame >= 1 / 30 then
		draw(frame)
		frame = 0
	end
end)
script.Destroying:Connect(function()
	conn:Disconnect()
	reset()
end)
