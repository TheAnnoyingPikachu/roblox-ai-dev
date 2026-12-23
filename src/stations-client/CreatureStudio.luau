-- Preview only. Reconstruct the skin's bind frames under an independent control hierarchy.
local Creature = {}
local clips = require(script.Parent.Clips)
local wild = require(script.Parent.WildMotion)
-- Cycle count over eight seconds, stride, lift, resting height drop, tail motion.
local style = {
	lion = { 9, 2.72, 0.58, 2.63, 1 },
	cheetah = { 12, 3.16, 0.66, 2.44, 1.45 },
	jackal = { 11, 2.42, 0.65, 2.27, 1.24 },
	rhino = { 7, 2.15, 0.38, 1.67, 0.54 },
	elephant = { 6, 2.06, 0.37, 1.48, 0.56 },
	tortoise = { 5, 1.44, 0.43, 1.1, 0.27 },
	giraffe = { 7, 2.23, 0.47, 2.48, 0.85 },
	flamingo = { 8, 1.7, 0.91, 1.39, 0.22 },
	meerkat = { 13, 2.04, 0.74, 1.76, 0.89 },
}
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local sin, cos, pi, rad = math.sin, math.cos, math.pi, math.rad
local ids = { "fl", "fr", "bl", "br" }
-- Local muzzle, beak or trunk-tip offsets in normalized rig units.
local contacts = {
	cheetah = V(0, 0.28, -1.75),
	cheetah_hurricane = V(1.93, 1.48, -1.32),
	cheetah_lightning = V(0, -0.03, -1.11),
	cheetah_thunder = V(0, 0.08, -1.46),
	elephant = V(0, -0.96, 0.31),
	elephant_dino = V(0, -0.93, 0.19),
	elephant_frost = V(0, -0.60, 0.40),
	elephant_war = V(0, -0.58, 0.23),
	flamingo = V(0, -0.77, -3.30),
	flamingo_frost = V(0, -0.60, -3.07),
	flamingo_peacock = V(0, -1.05, -3.21),
	flamingo_phoenix = V(0, -0.65, -3),
	flamingo_thunderbird = V(0, -0.80, -2.72),
	giraffe = V(0, -1.02, -1.86),
	giraffe_acacia = V(0, -1.37, -1.80),
	giraffe_amber = V(0, -0.29, -2.23),
	giraffe_diamond = V(0, -1.05, -1.82),
	jackal = V(0, 0.33, -1.42),
	jackal_odin = V(0, 0.04, -2.03),
	jackal_pharaoh = V(0, 0.12, -1.43),
	jackal_zeus = V(0, -0.03, -2.36),
	lion = V(0, 0.1, -1.25),
	lion_moon = V(0, 0.15, -1.2),
	lion_shadow = V(0, 0.12, -1.15),
	lion_sun = V(0, 0.16, -1.13),
	meerkat = V(0, 0.46, -2.33),
	meerkat_blackhole = V(0, 0.65, -2.47),
	meerkat_star = V(0, 1.00, -2.94),
	meerkat_storm = V(0, -0.75, -1.40),
	rhino = V(0, -2.67, -2.82),
	rhino_crystal = V(0, -2.54, -2.74),
	rhino_earth = V(0, -3.00, -1.82),
	rhino_lava = V(0, -2.86, -2.33),
	tortoise = V(0, -0.08, -4.81),
	tortoise_island = V(0, 0.59, -4.56),
	tortoise_mesa = V(0, 0.52, -4.29),
	tortoise_woodland = V(0, 0.60, -5.33),
}
-- Turn angle, run cycles, sprint cycles, body sway and feeding pitch.
local motion = {
	lion = { 38, 12, 16, 1, -52 },
	cheetah = { 42, 16, 22, 0.83, -52 },
	jackal = { 43, 15, 20, 0.86, -52 },
	giraffe = { 29, 10, 14, 0.52, -59 },
	rhino = { 25, 10, 13, 0.62, -28 },
	elephant = { 23, 9, 12, 0.65, -6 },
	tortoise = { 14, 7, 9, 0.42, -34 },
	meerkat = { 34, 17, 22, 0.75, -47 },
	flamingo = { 35, 12, 15, 0.65, -66 },
}
-- Per portrait: chest drop, pelvis drop, forward reach from shoulder,
-- hind tuck from hip, settling delay, chin angle, look angle, neck sink,
-- rear stance adjustment and tail lift. Distances use normalized rig space.
-- Lift at mid-step, toe clearance angle, outward turn, lateral arc and weight shift.
local restSteps = {
	jackal = { 0.30, 14, 10, 0.09, 0.10 },
	elephant = { 0.16, 5, 4, 0.045, 0.075 },
	rhino = { 0.18, 7, 5, 0.06, 0.08 },
	giraffe = { 0.39, 16, 8, 0.115, 0.095 },
	tortoise = { 0.085, 6, 11, 0.055, 0.035 },
	flamingo = { 0.18, 13, 7, 0.04, 0.12 },
	meerkat = { 0.14, 10, 9, 0.055, 0.105 },
}
local settle = {
	cheetah = { 2.28, 2.12, 1.96, 0.53, 0.31, -17, -8, 1.25, 0.19, 21 },
	cheetah_hurricane = { 2.17, 2.08, 1.86, 0.48, 0.25, -18, 6, 1.34, 0.31, 12 },
	cheetah_lightning = { 2.19, 2.21, 1.87, 0.58, 0.23, -16, 7, 1.28, 0.24, 26 },
	cheetah_thunder = { 2.03, 1.97, 1.72, 0.47, 0.22, -14, -5, 0.78, 0.27, 31 },
	lion = { 2.38, 2.31, 2.06, 0.71, 0.36, -15, 8, 1.16, 0.25, 27 },
	lion_moon = { 2.29, 2.22, 1.95, 0.63, 0.41, -14, -7, 0.94, 0.21, 25 },
	lion_shadow = { 2.26, 2.17, 1.91, 0.59, 0.29, -17, 6, 1.27, 0.19, 29 },
	lion_sun = { 2.59, 2.62, 2.14, 0.96, 0.62, -19, 13, 0.91, 0.63, 17 },
	jackal = { 2.17, 2.08, 1.56, 0.56, 0.29, -17, -11, 0.86, 0.18, 20 },
	jackal_odin = { 1.97, 1.96, 1.58, 0.54, 0.35, -14, 7, 0.83, 0.17, 25 },
	jackal_pharaoh = { 2.04, 1.98, 1.42, 0.51, 0.33, -13, -8, 0.75, 0.14, 27 },
	jackal_zeus = { 2.1, 2.06, 1.67, 0.65, 0.23, -16, 9, 1.09, 0.2, 18 },
	elephant = { 1.34, 1.4, 0.81, 0.37, 0.46, -6, 7, 0.32, 0.23, 8 },
	elephant_dino = { 1.18, 1.29, 0.72, 0.29, 0.37, -5, -5, 0.28, 0.14, 13 },
	elephant_frost = { 1.12, 1.26, 0.75, 0.33, 0.54, -4, 6, 0.69, 0.25, 8 },
	elephant_war = { 1.08, 1.22, 0.7, 0.28, 0.49, -4, -5, 0.72, 0.21, 9 },
	giraffe = { 2.02, 2.1, 1.34, 0.54, 0.4, -33, 30, 0.08, 0.16, 32 },
	giraffe_acacia = { 1.88, 2.01, 1.23, 0.43, 0.54, -27, -22, 0.1, 0.2, 38 },
	giraffe_amber = { 2.01, 2.04, 1.29, 0.48, 0.36, -29, 26, 0.09, 0.18, 33 },
	giraffe_diamond = { 1.93, 1.99, 1.21, 0.44, 0.42, -26, -23, 0.11, 0.17, 36 },
	flamingo = { 0.93, 1.04, 0, 0.12, 0.17, -32, 51, 0, 0.03, 5 },
	flamingo_frost = { 0.68, 0.82, 0, 0.08, 0.19, -24, -39, 0, 0.06, 14 },
	flamingo_peacock = { 0.78, 0.89, 0, 0.15, 0.26, -28, 45, 0, 0.09, 11 },
	flamingo_phoenix = { 0.82, 0.91, 0, 0.11, 0.18, -31, -47, 0, 0.07, 9 },
	flamingo_thunderbird = { 0.73, 0.83, 0, 0.09, 0.21, -25, 38, 0, 0.08, 12 },
	meerkat = { 1.51, 1.56, 0, 0.28, 0.24, -14, 5, 0.02, 0.13, 9 },
	meerkat_blackhole = { 1.34, 1.43, 0, 0.19, 0.33, -10, -8, 0.04, 0.1, 11 },
	meerkat_star = { 1.46, 1.54, 0, 0.21, 0.26, -12, 6, 0.06, 0.14, 10 },
	meerkat_storm = { 1.37, 1.48, 0, 0.17, 0.3, -11, -6, 0.07, 0.12, 12 },
	rhino = { 1.15, 1.28, 0.62, 0.31, 0.44, -6, 4, 0.08, 0.2, 16 },
	rhino_crystal = { 1.02, 1.16, 0.51, 0.29, 0.51, -5, -4, 0.06, 0.22, 19 },
	rhino_earth = { 1.07, 1.22, 0.56, 0.27, 0.57, -4, 5, 0.04, 0.18, 14 },
	rhino_lava = { 1.13, 1.24, 0.59, 0.32, 0.39, -6, -6, 0.07, 0.19, 18 },
	tortoise = { 0.92, 0.92, 0.32, 0.18, 0.18, -6, 5, 0.84, 0.08, 4 },
	tortoise_island = { 0.71, 0.71, 0.26, 0.14, 0.23, -4, -3, 0.73, 0.06, 5 },
	tortoise_mesa = { 0.8, 0.8, 0.28, 0.17, 0.21, -5, 4, 0.76, 0.07, 5 },
	tortoise_woodland = { 0.77, 0.77, 0.25, 0.14, 0.24, -5, -4, 0.81, 0.06, 5 },
}
local function rot(x, y, z)
	return A(rad(x), rad(y), rad(z))
end
local function ease(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function swing(a, b)
	local axis = a:Cross(b)
	if axis.Magnitude < 0.00001 then
		return C()
	end
	return CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, a:Dot(b)))
end
function Creature.build(m, live)
	local s = m:GetAttribute("Species")
	local sun = m:GetAttribute("Asset") == "creature_lion_sun_forge"
	local cfg = style[s]
	local mesh = m:FindFirstChild(m:GetAttribute("Asset") .. "_body") or m:FindFirstChildWhichIsA("MeshPart", true)
	local base = m.PrimaryPart.CFrame
	local rest, nodes, named, world = {}, {}, {}, {}
	for _, b in mesh:GetDescendants() do
		if b:IsA("Bone") then
			local p, cf = b.Parent, b.CFrame
			while p:IsA("Bone") do
				cf = p.CFrame * cf
				p = p.Parent
			end
			rest[b.Name] = base:ToObjectSpace(p.CFrame) * cf
		end
	end
	local unit = rest.leg_bl.Y / 4.319
	local long = rest.neck3 ~= nil
	local biped = not rest.foot_fl
	if not live then
		mesh.root:Destroy()
	end
	local function make(n, parent, source)
		local cf = rest[n] or C(rest[source].Position)
		rest[n] = cf
		local b = if live then {} else Instance.new("Bone")
		b.Name = n
		b.CFrame = (if parent then rest[parent] else base:ToObjectSpace(mesh.CFrame)):ToObjectSpace(cf)
		b.Parent = nodes[parent] or mesh
		nodes[n] = b
		if not source then
			named[n] = { bone = b, turn = cf.Rotation }
		end
	end
	make("root")
	make("Pelvis", "root", "body")
	make("body", "Pelvis")
	make("Waist", "body", "spine")
	make("spine", "Waist")
	make("Withers", "spine", "chest")
	make("chest", "Withers")
	make("Throat", "chest", "neck1")
	make("neck1", "Throat")
	if long then
		make("Arch", "neck1", "neck2")
		make("neck2", "Arch")
		make("Crown", "neck2", "neck3")
		make("neck3", "Crown")
	end
	make("Gaze", if long then "neck3" else "neck1", "head")
	make("head", "Gaze")
	for j = 1, 4 do
		if rest["trunk" .. j] then
			make("Curl" .. j, if j == 1 then "head" else "trunk" .. (j - 1), "trunk" .. j)
			make("trunk" .. j, "Curl" .. j)
		end
	end
	for _, n in { "ear_l", "ear_r" } do
		if rest[n] then
			make(n, "head")
		end
	end
	make("TailFan", "body", "tail")
	make("tail", "TailFan")
	for i = 2, 4 do
		if not rest["tail" .. i] then
			break
		end
		make("tail" .. i, if i == 2 then "tail" else "tail" .. (i - 1))
	end
	for i, d in ids do
		make("Socket_" .. d, if i <= 2 then "chest" else "body", "leg_" .. d)
		make("leg_" .. d, "Socket_" .. d)
		if not rest["lower_" .. d] then
			continue
		end
		make("Hinge_" .. d, "leg_" .. d, "lower_" .. d)
		make("lower_" .. d, "Hinge_" .. d)
		make("Pad_" .. d, "lower_" .. d, "foot_" .. d)
		make("foot_" .. d, "Pad_" .. d)
		if not live then
			make("Cuff_" .. d, "foot_" .. d, "foot_" .. d)
		end
	end
	local function set(n, cf)
		cf = C(cf.Position * unit) * cf.Rotation
		local b = nodes[n]
		local parent = b.Parent.Name
		local p = world[parent] or rest[parent]
		b.Transform = (p * b.CFrame):ToObjectSpace(cf)
		world[n] = cf
	end
	local function drive(control, bone, pos, r)
		local cf = C(pos) * r
		set(control, cf)
		world[bone] = world[control] * rest[bone].Rotation
	end
	local function pos(n)
		return rest[n].Position / unit
	end
	local cuffPivot = if not live and m:GetAttribute("Asset") == "creature_cheetah_hurricane_forge"
		then { fl = V(0.61, 0.28, -0.24), fr = V(0.62, 0.28, 0.49), bl = V(0.04, 0.27, 0.44), br = V(-0.25, 0.26, 0.31) }
		else nil
	local function leg(d, start, goal, pitch, front, padYaw, stanceKey)
		local a, b, c = "leg_" .. d, "lower_" .. d, "foot_" .. d
		local upper, lower = pos(b) - pos(a), pos(c) - pos(b)
		-- Keep a grounded reach inside the shoulder's working range.
		if
			not live
			and (
				stanceKey == "Wake"
				or stanceKey == "Rest"
				or stanceKey == "Stretch"
				or stanceKey == "Lie"
				or stanceKey == "Sleep"
				or stanceKey == "die"
				or stanceKey == "Knockout"
			)
		then
			local flat = V(goal.X - start.X, 0, goal.Z - start.Z)
			local capacity = upper.Magnitude + lower.Magnitude + 0.17
			local reach = math.sqrt(math.max(0, capacity ^ 2 - (goal.Y - start.Y) ^ 2))
			if flat.Magnitude > reach then
				goal += flat.Unit * (reach - flat.Magnitude)
			end
		end
		local line = goal - start
		if not live then
			-- The knee lies on the intersection circle of two fixed-length segments.
			-- Rotate around that circle for clearance instead of lifting the joint.
			local side = if d:sub(2) == "l" then -1 else 1
			local u, v = upper.Magnitude, lower.Magnitude
			local bend = if s == "tortoise"
				then 125
				elseif s == "elephant" or s == "rhino" then 133
				elseif biped then 140
				else 149
			local minimum = math.sqrt(u * u + v * v + 2 * u * v * cos(rad(bend)))
			local maximum = u + v - 0.006
			local length = math.clamp(line.Magnitude, minimum, maximum)
			local axis = if line.Magnitude > 0.0001 then line.Unit else -Vector3.yAxis
			local excess = line.Magnitude - length
			if math.abs(excess) > 0.001 and goal.Y > pos(c).Y + 0.1 then
				-- Preserve the socket during airborne reaches.
				local desired = start + axis * length
				local moved = goal:Lerp(desired, 0.78)
				if moved.Y >= pos(c).Y then
					goal = moved
				end
			end
			start = goal - axis * length
			local along = (u * u - v * v + length * length) / (2 * length)
			local center = start + along * axis
			local radius = math.sqrt(math.max(0, u * u - along * along))
			local outward = V(side, 0, 0)
			local pole = V(side * (if s == "tortoise" then 0.55 else 0.18), 0, if front then 1 else -1)
			local planar = pole - axis * pole:Dot(axis)
			local radial = if planar.Magnitude > 0.00001 then planar.Unit else (outward - axis * axis.X * side).Unit
			local up = Vector3.yAxis - axis * axis.Y
			local floor = math.min(0.59, pos(c).Y + 0.07)
			if center.Y + radius * radial.Y < floor and radius * up.Magnitude > 0.00001 then
				local height = math.clamp((floor - center.Y) / (radius * up.Magnitude), -1, 1)
				local lateral = axis:Cross(up.Unit)
				if lateral:Dot(outward) < 0 then
					lateral = -lateral
				end
				radial = up.Unit * height + lateral * math.sqrt(math.max(0, 1 - height * height))
			end
			local joint = center + radial * radius
			drive("Socket_" .. d, a, start, swing(upper, joint - start))
			drive("Hinge_" .. d, b, joint, swing(lower, goal - joint))
			drive("Pad_" .. d, c, goal, rot(math.clamp(pitch, -38, 38), padYaw or 0, 0))
			local cuff = nodes["Cuff_" .. d]
			if cuff then
				local ankle = world["Pad_" .. d].Rotation
				local turn = ankle:Inverse() * world["Hinge_" .. d].Rotation
				local anchor = if cuffPivot
					then cuffPivot[d] * unit
					elseif s == "lion" then V(side * 0.07, 0.29, if front then 0.09 else 0.21) * unit
					else Vector3.zero
				local hinge = C():Lerp(turn, if cuffPivot then 0.32 elseif s == "lion" then 0.19 else 0.24)
				cuff.Transform = C(anchor) * hinge * C(-anchor)
			end
			return
		end
		local l = math.clamp(line.Magnitude, 0.62, upper.Magnitude + lower.Magnitude - 0.006)
		local dir = line.Unit
		start = goal - dir * l
		local pole = V(if d:sub(2) == "l" then -0.15 else 0.15, 0, if front then 1 else -1)
		local h = (upper.Magnitude ^ 2 - lower.Magnitude ^ 2 + l * l) / (2 * l)
		local knee = start
			+ dir * h
			+ (pole - dir * pole:Dot(dir)).Unit * math.sqrt(math.max(0, upper.Magnitude ^ 2 - h * h))
		if knee.Y < 0.59 then
			local flat = V(knee.X - goal.X, 0, knee.Z - goal.Z)
			local horizontal = math.sqrt(math.max(0, lower.Magnitude ^ 2 - (0.59 - goal.Y) ^ 2))
			if flat.Magnitude > 0.001 then
				knee = goal + flat.Unit * horizontal + V(0, 0.59 - goal.Y, 0)
			end
		end
		drive("Socket_" .. d, a, start, swing(upper, knee - start))
		drive("Hinge_" .. d, b, knee, swing(lower, goal - knee))
		drive("Pad_" .. d, c, goal, rot(pitch, padYaw or 0, 0))
	end
	local stepShape = restSteps[s]
	local plan = settle[m:GetAttribute("Asset"):sub(10, -7)]

	local preview = not live
	local profile = motion[s]
	local catPaw = s == "lion" or s == "cheetah" or s == "jackal"
	local bulky = s == "tortoise" or s == "elephant" or s == "rhino"
	local muzzle = contacts[m:GetAttribute("Asset"):sub(10, -7)] or V(0, 0.16, -1.13)
	local pivotZ = if biped then pos("foot_bl").Z else (pos("foot_fl").Z + pos("foot_bl").Z) * 0.5
	local detail = if not live and m:GetAttribute("Benchmark")
		then require(script.Parent.SunBenchmark).controller(m)
		else nil
	if detail then
		pivotZ = -2.5
	end
	local pivot = V(0, 0, pivotZ)
	local turnSize = if biped
		then profile[1]
		else math.min(profile[1], math.deg(2.38 / math.max(0.1, math.abs(pos("foot_fl").Z - pivotZ))))
	local brake = if detail then 2.8 else cfg[2] * 0.91
	return function(key, t, source, phase)
		for _, b in nodes do
			b.Transform = C()
		end
		if not sun and (key == "magic" or key == "flare" or key == "power") then
			local _, bones = clips.pose(m, source, t, t)
			if bones then
				wild.step(m, source, t, t, false)
				local face = nodes.head
				face.Transform = C(face.Transform.Position * (if preview and s == "tortoise" then 0 else 0.12))
					* C():Lerp(face.Transform.Rotation, 0.45)
				if preview then
					-- A local visual root correction keeps authored power poses above the stage.
					local chestNode = nodes.chest
					local pivotCF = nodes.spine.TransformedWorldCFrame
					local offset = pivotCF:PointToObjectSpace(chestNode.TransformedWorldCFrame.Position)
					local radius = (rest.chest.Position - rest.spine.Position).Magnitude
					if offset.Magnitude > 0.0001 and math.abs(offset.Magnitude - radius) > 0.0001 then
						local direction = pivotCF:VectorToWorldSpace(offset.Unit * (radius - offset.Magnitude))
						local localDelta = (chestNode.Parent.TransformedWorldCFrame * chestNode.CFrame):VectorToObjectSpace(
							direction
						)
						chestNode.Transform = C(localDelta) * chestNode.Transform
					end
					local floorLift = 0
					for _, d in ids do
						local n = "foot_" .. d
						if nodes[n] then
							local knee = nodes["lower_" .. d]
							local a = nodes["leg_" .. d].TransformedWorldCFrame.Position
							local b = knee.TransformedWorldCFrame.Position
							local tip = nodes[n].TransformedWorldCFrame.Position
							local upper, lower = (b - a).Unit, (tip - b).Unit
							local fold = math.acos(math.clamp(upper:Dot(lower), -1, 1))
							local limit = rad(if s == "tortoise" then 133 else 148)
							local axis = lower:Cross(upper)
							if fold > limit and axis.Magnitude > 0.00001 then
								local localAxis = (knee.Parent.TransformedWorldCFrame * knee.CFrame):VectorToObjectSpace(
									axis.Unit
								)
								knee.Transform = C(knee.Transform.Position)
									* CFrame.fromAxisAngle(localAxis, fold - limit)
									* knee.Transform.Rotation
							end
							local y =
								m.PrimaryPart.CFrame:PointToObjectSpace(nodes[n].TransformedWorldCFrame.Position).Y
							floorLift = math.max(floorLift, rest[n].Y - y)
						end
					end
					for _, n in { "tail4", "trunk4", "head" } do
						if nodes[n] then
							local height =
								m.PrimaryPart.CFrame:PointToObjectSpace(nodes[n].TransformedWorldCFrame.Position).Y
							floorLift = math.max(floorLift, 0.04 * unit - height)
						end
					end
					if floorLift > 0.001 then
						local root = nodes.root
						local up = root.WorldCFrame:VectorToObjectSpace(m.PrimaryPart.CFrame.UpVector * floorLift)
						root.Transform = C(up) * root.Transform
					end
				end
			end
			return named
		end
		local function ramp(a, b)
			return ease((t - a) / (b - a))
		end
		local function beat(a, b, c, d)
			return ramp(a, b) * (1 - ramp(c, d))
		end
		local q = t * 2 * pi / 4.5
		local breath = sin(q)
		local hx, hy, hz = 0, -0.11 + 0.045 * breath, 0
		local cx, cy, cz = 0, -0.1 + 0.093 * breath, 0
		local pitch, yaw, bank = 1.6 * breath, 4 * sin(q), 1.6 * cos(q)
		local sunFore = 0
		local reach, lift, fold, spread, tail, lash = 0, 0, 0, 0, 0, 0
		local swipe, flinch, slump, stretch, step = 0, 0, 0, 0, 0
		local wind, strike, follow, draw, stalk = 0, 0, 0, 0, 0
		local running = key == "Run" or key == "Sprint"
		local sprint = key == "Sprint"
		if running then
			key = "walk"
		end
		if key == "walk" then
			step = phase or t * (if sprint then 2 elseif running then 1.5 else cfg[1] / 8)
			if preview and running and not phase then
				local u = math.min(t, 8 - t, 0.86)
				local advance = (u - 0.5 * u + 0.25 * u * u / 0.86)
				local distance = if t < 0.86 then advance elseif t > 7.14 then 7.57 - advance else t - 0.215
				step = distance * (if sprint then profile[3] else profile[2]) / 7.57
			end
			q = step * 2 * pi
			hx = 0.16 * sin(q)
			cx = -0.16 * sin(q - 0.65)
			hy = -0.28 + 0.11 * cos(2 * q - 0.5)
			cy = -0.32 + 0.12 * cos(2 * q + 0.65)
			pitch = 2.4 * sin(2 * q - 0.8) - 4
			yaw = 2 * sin(q)
			bank = 2 * cos(q)
			tail = 8
			if running then
				local bound = if sprint then (if preview then 0.27 else 0.36) else 0.17
				hy += bound * sin(q)
				cy += bound * sin(q - 0.7)
				pitch -= 5
				tail += 7
			end
		elseif key == "Turn" then
			local u = beat(0, 0.26, 0.45, 0.82)
			yaw = 22 * u
			bank = 4 * u
			cx = -0.19 * u
		elseif key == "Heavy" or key == "Knockout" then
			local u = beat(0, 0.18, 0.32, 0.9)
			cz = 1.27 * u
			hz = 0.73 * u
			cy = -0.93 * u
			hy = -0.54 * u
			pitch = 19 * u
			yaw = -21 * u
			if key == "Knockout" then
				cy -= 1.26 * u
				hy -= 0.95 * u
				fold = u
			end
		elseif key == "Habit" then
			local k = beat(0.12, 1, 3.44, 4.44)
			if s == "lion" then
				yaw += 16 * sin(13 * t) * k
				bank += 10 * cos(13 * t) * k
				pitch += 6 * k
			elseif s == "cheetah" then
				cy -= 0.86 * k
				hy -= 0.43 * k
				cz += 0.41 * k
				stretch = 0.65 * k
				tail = 26 * k
			elseif s == "jackal" then
				cy -= 0.79 * k
				pitch -= 25 * k
				yaw += 11 * k * sin(t * 5)
			elseif s == "elephant" then
				pitch += 7 * k
				bank += 6 * sin(5 * t) * k
			elseif s == "rhino" then
				pitch -= 13 * k
				cy -= 0.39 * k
				yaw += 10 * k * sin(t * 4)
			elseif s == "flamingo" then
				bank += 4 * k
				hx = 0.23 * k
			elseif s == "giraffe" then
				yaw += 21 * k * sin(t * 1.3)
				pitch += 6 * k
			elseif s == "meerkat" then
				yaw += 29 * k * sin(t * 4)
				pitch += 8 * k
			else
				pitch += 12 * k
				hy -= 0.46 * k
				cy -= 0.46 * k
			end
		elseif key == "Watch" then
			yaw = 32 * beat(0.24, 0.78, 1.38, 2.12) - 22 * beat(1.73, 2.3, 3.2, 4.2)
			pitch += 9 * beat(0.1, 0.8, 3.1, 4.35)
			bank = -yaw * 0.18
			cx = -yaw * 0.009
		elseif key == "Rest" or key == "die" then
			local down = key == "die"
			local front = if down then ramp(0.15, 0.68) else beat(0.15, 1.22, 7.6, 8.75)
			local rear = if down then ramp(0.32, 0.93) else beat(0.64, 1.85, 7.05, 8.12)
			slump = if down then ramp(0.38, 1.1) else beat(1.45, 2.6, 6.32, 7.65)
			cy -= cfg[4] * front
			hy -= cfg[4] * rear
			hz += 0.44 * rear
			cz += 0.35 * front
			fold = rear
			stretch = front * (cfg[4] / 2.63)
			spread = 0.18 * front
			pitch -= (if long then 14 else 19) * slump
			yaw += if down then 36 * slump else 12 * slump
			bank -= if down then 31 * slump else 5 * slump
			tail = 9 * rear
		elseif key == "Drink" or key == "Stretch" then
			local drink = key == "Drink"
			local k = beat(0.08, 1.12, if drink then 3.95 else 3.2, if drink then 4.96 else 4.45)
			stretch = k * (if drink then 0.38 else 1)
			cy -= (if drink then 2.36 else 2.12) * k
			cz += if drink then -0.85 * k else 0.68 * k
			hz += if drink then -0.23 * k else 0.74 * k
			pitch += if drink then (-55 + 2.4 * sin(8 * t)) * k else 8 * k
			spread = 0.39 * k
			tail = if drink then 7 * k else 32 * k
			yaw *= 1 - k
		elseif
			key == "Sniff"
			or key == "Stalk"
			or key == "Tuck"
			or key == "Paw"
			or key == "Dust"
			or key == "Scout"
			or key == "Browse"
			or key == "Preen"
		then
			local k = beat(0.05, 0.92, 3.5, 4.48)
			if key == "Sniff" then
				cy -= 0.83 * k
				pitch -= (38 + 4 * cos(t * 9)) * k
				yaw += 18 * sin(t * 3) * k
			elseif key == "Stalk" then
				cy -= 1.03 * k
				hy -= 0.74 * k
				cz -= 0.56 * k
				pitch -= 7 * k
				tail = -8 * k
				stalk = k
			elseif key == "Tuck" then
				cy -= 0.54 * k
				hy -= 0.54 * k
				pitch -= 12 * k
			elseif key == "Paw" then
				pitch -= 15 * k
				cy -= 0.35 * k
				cz += 0.26 * k
			elseif key == "Dust" then
				pitch += 10 * k
				yaw += 12 * sin(t * 3) * k
				bank += 5 * cos(t * 4) * k
			elseif key == "Scout" then
				hy += 0.17 * k
				cy += 0.31 * k
				yaw += 31 * k * sin(t * 2.3)
				pitch += 9 * k
			elseif key == "Browse" then
				pitch += 12 * k + 2 * sin(t * 9) * k
				yaw -= 14 * k
			else
				yaw = 62 * k
				pitch -= 27 * k + 4 * k * sin(t * 6)
			end
		elseif key == "hit" then
			flinch = beat(0, 0.1, 0.15, 0.54)
			cz += 0.78 * flinch
			hz += 0.35 * flinch
			cy -= 0.46 * flinch
			pitch += 16 * flinch
			yaw -= 19 * flinch
			lash = flinch
		elseif key == "attack" then
			wind = beat(0, 0.21, 0.23, 0.4)
			draw = beat(0.055, 0.24, 0.26, 0.43)
			strike = beat(0.235, 0.415, 0.465, 0.72)
			follow = beat(0.42, 0.55, 0.56, 0.94)
			local heavy = s == "elephant" or s == "rhino" or s == "tortoise"
			local cat = s == "lion" or s == "cheetah"
			local thrust = if s == "jackal" then 1.36 elseif heavy then 0.87 else 1
			hy -= 0.54 * wind + 0.24 * follow
			hz += 0.45 * wind - 0.45 * strike
			cy += -0.45 * wind + 0.13 * strike - 0.47 * follow
			cz += 0.64 * wind - thrust * strike - 0.56 * follow
			if cat then
				cx = -0.44 * draw + 0.18 * strike - 0.24 * follow
				yaw = 13 * draw - 8 * strike - 13 * follow
				bank = 9 * draw - 12 * strike
				swipe = beat(0.1, 0.27, 0.47, 0.72)
				if s == "cheetah" then
					reach = 0.46 * strike
				end
			elseif s == "rhino" then
				pitch += -24 * wind + 16 * strike + 6 * follow
			elseif s == "tortoise" then
				pitch -= 12 * wind + 7 * strike
				cy -= 0.31 * strike
			elseif s == "elephant" then
				pitch += 10 * wind - 9 * strike
				yaw += 13 * wind - 12 * follow
			elseif s == "giraffe" then
				yaw = 17 * wind - 14 * follow
				pitch += 9 * wind - 28 * strike - 16 * follow
			elseif s == "flamingo" then
				pitch += 8 * wind - 33 * strike - 17 * follow
			elseif s == "meerkat" then
				bank = 8 * wind - 11 * strike
				pitch -= 7 * strike
			else
				pitch += 13 * wind - 12 * strike
				yaw = 7 * wind - 13 * follow
			end
			lash = strike + 0.6 * follow
		elseif key == "magic" or key == "flare" or key == "win" then
			local roar = key == "win"
			local rise = beat(0.08, 0.62, 0.74, 1.31)
			local cast = beat(0.66, 0.92, 1.02, 1.58)
			cy += 0.62 * rise - 0.66 * cast
			hy -= 0.42 * rise
			cz += 0.42 * rise - 0.57 * cast
			pitch += if roar then 28 * rise + 15 * cast else 23 * rise - 16 * cast
			lift = 0.76 * rise
			tail = 24 * rise
			lash = cast
			if key == "flare" then
				cy += 0.83 * rise - 0.24 * cast
				hy -= 0.31 * rise
				lift += 1.17 * rise
				reach = 0.75 * rise
				pitch += 11 * rise
				bank -= 7 * cast
			elseif roar then
				yaw += 14 * rise - 12 * cast
				pitch += 4 * sin(t * 18) * rise
			end
		elseif key == "pounce" or key == "sunfall" then
			local big = key == "sunfall"
			local take, hit, back, home =
				if big then 1.45 else 0.42,
				if big then 82 / 24 else 19 / 24,
				if big then 5.06 else 1.32,
				if big then 5.54 else 1.72
			local windup = beat(0, take * 0.8, take * 0.84, take + 0.1)
			local air = beat(take - 0.09, take + 0.13, hit - 0.12, hit + 0.07)
			local land = beat(hit - 0.11, hit + 0.07, hit + 0.12, back - 0.05)
			local retreat = beat(back - 0.1, back + 0.1, home - 0.08, home + 0.08)
			local recovery = beat(home - 0.08, home + 0.05, home + 0.08, home + 0.28)
			cy += -0.94 * windup + 0.47 * air - 1.18 * land + 0.48 * retreat - 0.36 * recovery
			hy += -0.78 * windup + 0.12 * air - 0.62 * land - 0.4 * recovery
			hz += 0.55 * windup
			cz += 0.6 * windup - 0.48 * land
			reach = air * (if big then 2.36 else 1.76) + 0.73 * land
			lift = air * 1.46 + retreat * 1.1
			fold = air * 0.44 + retreat * 0.27
			pitch += -9 * windup + 11 * air - 13 * land
			tail = windup * 19 - air * 12
			lash = land
		end
		local sip = if key == "Drink" then beat(0.08, 1.12, 3.95, 4.96) else 0
		local special = beat(0.06, 0.91, 3.5, 4.47)
		if sip > 0 then
			if s == "elephant" then
				cy = -0.2 - 0.28 * sip
				pitch = -5 * sip
			elseif s == "flamingo" then
				cy = -0.12 - 0.9 * sip
				hy = cy
				pitch = -88 * sip
			elseif s == "giraffe" then
				cy = -0.15 - 1.66 * sip
				pitch = -72 * sip
				spread = 1.34 * sip
			elseif s == "tortoise" then
				cy = -0.12 - 0.71 * sip
				hy = -0.12 - 0.54 * sip
				pitch = -35 * sip
			elseif s == "meerkat" then
				hy = -0.18 - 1.47 * sip
				cy = -0.21 - 3.65 * sip
				pitch = -65 * sip
			elseif s == "rhino" then
				cy = -0.2 - 1.17 * sip
				pitch = -25 * sip
			end
		end
		if s == "tortoise" then
			stretch *= 0.25
			local mid = (cy + hy) / 2
			cy = mid
			hy = mid
			cz = (hz + cz) / 2
			hz = cz
		end
		if biped and key ~= "Drink" then
			cz = cz * 0.54
			cy = hy + (cy - hy) * 0.48
		end
		local twist, arch = 0, 0
		if preview then
			if key == "walk" then
				-- Push weight over the planted side before lifting the other paw.
				local fore = cos(q - 1.94)
				local hind = cos(q + 1.508 - 1.94)
				if running then
					hx = 0.055 * sin(q)
					cx = -0.064 * sin(q)
				else
					hx = -0.14 * hind
					cx = -0.155 * fore
					cy = -0.34 - 0.089 * cos(2 * q - 2.4)
					hy = -0.29 - 0.082 * cos(2 * q + 0.616)
				end
				twist = (if running then 2.5 else 5) * cos(q - 0.38)
				arch = if running then 0.155 * sin(q - 0.5) else 0.048 * cos(q * 2)
				pitch = -4 + 0.92 * sin(2 * q - 0.82) - (if running then 5 else 0)
				bank = 0.84 * cos(q)
				yaw = 1.3 * sin(q - 0.16)
			elseif key == "attack" then
				twist = 8 * wind - 10 * strike
				arch = -0.09 * strike
			elseif key == "idle" then
				hx = 0.055 * sin(q)
				cx = -0.048 * sin(q)
				twist = 1.35 * sin(q - 0.4)
			end
		end
		-- Shared animation timing for local preview clones.
		local sleep, lick, brace, turn, stop, charge, slam, chew, swallow = 0, 0, 0, 0, 0, 0, 0, 0, 0
		local direction = if source == "Right" then -1 else 1
		if preview then
			if key == "idle" then
				local look = beat(0.52, 1.55, 2.35, 3.47) - 0.62 * beat(4.27, 5.17, 6.14, 7.86)
				breath = sin(4 * pi * t / 9 + 0.16 * sin(2 * pi * t / 9))
				hx = 0.12 * sin(2 * pi * t / 9)
				cx = -0.09 * sin(2 * pi * t / 9) - 0.05 * look
				cy = -0.14 + 0.083 * breath
				hy = -0.13 + 0.035 * breath
				yaw = 11 * look + 1.5 * breath
				bank = -2.2 * look
				pitch = 1.3 * breath + 2.5 * look
				twist = hx * 10
			elseif key == "Turn" then
				turn = turnSize * (ramp(0.16, 1.36) - ramp(1.86, 3.06))
				local lead = beat(0, 0.26, 0.93, 1.48) - beat(1.7, 1.96, 2.63, 3.18)
				yaw = 18 * lead
				bank = -4 * lead
				twist = -5 * lead
				cx = -0.14 * lead
				hx = 0.08 * lead
				cy = -0.2 - 0.1 * math.abs(lead)
				hy = -0.21
			elseif key == "Stop" then
				stop = brake * (1 - (1 - math.clamp(t / 0.82, 0, 1)) ^ 2)
				brace = beat(0, 0.39, 0.52, 1.22)
				local rebound = beat(0.56, 0.85, 0.88, 1.44)
				cy -= 0.71 * brace - 0.14 * rebound
				hy -= 0.36 * brace + 0.21 * rebound
				cz = -0.61 * brace + 0.12 * rebound
				hz = -0.38 * brace
				pitch = -10 * brace + 6 * rebound
				tail = 17 * brace
				lash = 0.27 * rebound
			elseif key == "Lie" or key == "Sleep" or key == "Wake" or key == "Rest" then
				local offset = if key == "Wake" then 6 else 0
				local fore = ramp(0.14, 1.19) * (1 - ramp(8.24, 9.43))
				local rear = ramp(0.76, 1.92) * (1 - ramp(7.16, 8.23))
				sleep = ramp(1.56, 2.97) * (1 - ramp(6.1, 7.15))
				if key == "Sleep" then
					fore = 1
					rear = 1
					sleep = 1
				elseif key == "Wake" then
					fore = 1 - ramp(2.24, 3.43)
					rear = 1 - ramp(1.16, 2.23)
					sleep = 1 - ramp(0.1, 1.15)
				end
				local stretchOut = if key == "Wake" or key == "Rest"
					then beat(7.08 - offset, 7.97 - offset, 8.29 - offset, 9.37 - offset)
					else 0
				breath = sin((if key == "Wake" then t + 6 else t) * pi / 3)
				local lowering = if key == "Sleep" or key == "Wake" then 0 else beat(1.68, 1.98, 2, 2.55)
				cy = -0.13 - (if detail then plan[1] else 2.59) * fore + 0.049 * breath - 0.12 * lowering
				hy = -0.12 - (if detail then plan[2] else 2.62) * rear + 0.022 * breath - 0.07 * lowering
				hz = 0.44 * rear + 0.72 * stretchOut
				cz = 0.34 * fore + 0.35 * stretchOut
				sunFore = fore
				fold = rear
				stretch = 0.89 * fore + 0.27 * stretchOut
				spread = 0.2 * fore
				pitch = -19 * sleep + 10 * stretchOut + 1.6 * breath * (1 - sleep)
				yaw = 13 * sleep
				bank = -7 * sleep
				slump = sleep
				tail = 12 * rear + 16 * stretchOut
			elseif key == "Drink" or key == "Eat" then
				local eating = key == "Eat"
				local k = beat(0.08, 1.12, 3.95, 4.96)
				swallow = beat(2.12, 2.36, 2.45, 2.79) + beat(3.64, 3.93, 4.04, 4.42)
				chew = (0.5 + 0.5 * cos(t * (if eating then 11 else 9))) * k * (1 - swallow)
				cy = -0.12 - 2.19 * k + 0.18 * swallow
				hy = -0.15 - 0.19 * k
				pitch = -52 * k + 8 * swallow + (if eating then 3 else 1) * chew
				yaw = if eating then 3 * sin(4 * t) * k else 0
				bank = if eating then 4 * sin(5 * t) * k else 0
				stretch = 0.36 * k
				spread = 0.42 * k
				cz = -0.82 * k
				hz = -0.26 * k
				tail = 8 * k
			elseif key == "Groom" then
				local k = beat(0.12, 1.03, 4.06, 5.16)
				lick = k * (0.5 + 0.5 * cos(6.3 * (t - 1.27)))
				cy -= 0.9 * k
				hy -= 1.3 * k
				cx = -0.35 * k
				fold = 0.48 * k
				pitch = -32 * k - 9 * lick
				yaw = -17 * k
				bank = 12 * k + 4 * lick
				tail = 13 * k
			elseif key == "attack" then
				pitch += -7 * wind + 4 * strike - 8 * follow
				hx = -0.22 * draw + 0.13 * strike
				arch = -0.16 * wind + 0.09 * strike - 0.08 * follow
			elseif key == "Heavy" then
				charge = beat(0.04, 0.42, 0.52, 0.84)
				local rise = beat(0.42, 0.76, 0.79, 1.06)
				slam = beat(0.8, 1.04, 1.13, 1.76)
				hy = -0.15 - 0.81 * charge - 0.4 * rise - 0.69 * slam
				cy = -0.15 - 0.7 * charge + 1.46 * rise - 1.31 * slam
				hz = 0.52 * charge - 0.65 * slam
				cz = 0.61 * charge + 0.28 * rise - 1.12 * slam
				pitch = -13 * charge + 21 * rise - 18 * slam
				lift = 2.1 * rise
				reach = 1.37 * rise + 1.23 * slam
				spread = 0.52 * rise + 0.39 * slam
				arch = -0.19 * charge + 0.23 * rise
				lash = slam
				tail = 25 * rise
			elseif key == "hit" then
				local echo = beat(0.13, 0.29, 0.31, 0.62)
				cx = 0.63 * direction * flinch
				hx = 0.27 * direction * echo
				yaw = direction * (-23 * flinch + 8 * echo)
				bank = direction * (-13 * flinch + 5 * echo)
				twist = direction * 8 * echo
				hy -= 0.29 * echo
			elseif key == "die" or key == "Knockout" then
				local fall = ramp(0.14, 0.67)
				local rear = ramp(0.42, 1)
				local roll = ramp(0.55, 1.24)
				local impact = beat(0.91, 1.08, 1.11, 1.48)
				cy = -0.16 - 2.78 * fall - 0.14 * impact
				hy = -0.14 - 2.7 * rear
				cx = 0.72 * roll
				hx = 0.39 * rear
				cz = 0.25 * fall
				hz = 0.34 * rear
				pitch = 13 * beat(0, 0.13, 0.19, 0.53) - 18 * roll
				yaw = -28 * roll
				bank = -32 * roll
				fold = rear
				stretch = 0.81 * fall
				spread = 0.46 * roll
				slump = roll
				tail = 10 * rear
				breath *= 1 - roll
			elseif key == "win" then
				local proud = beat(0.12, 0.74, 1.53, 2.45)
				pitch = 32 * proud + 2.5 * sin(15 * t) * proud
				yaw = 14 * proud - 23 * beat(0.93, 1.44, 1.65, 2.43)
				cy = -0.1 + 0.49 * proud
				hy = -0.13 - 0.38 * proud
				lift = 0
				tail = 26 * proud
				lash = 0.48 * proud
			elseif key == "flare" then
				local burst = beat(0.52, 0.91, 1.13, 1.63)
				spread = 0.87 * burst
				arch = 0.22 * burst
				twist = -8 * burst
				lash = 1.25 * burst
			elseif key == "sunfall" or key == "pounce" then
				local big = key == "sunfall"
				local hang = if big then beat(1.47, 2, 2.6, 3.35) else beat(0.42, 0.55, 0.6, 0.78)
				local dive = if big then beat(2.74, 3.26, 3.37, 3.65) else beat(0.58, 0.72, 0.76, 0.89)
				pitch += 12 * hang - 21 * dive
				bank += 8 * hang - 4 * dive
				spread += 0.64 * hang + 0.29 * dive
				arch = 0.24 * hang - 0.19 * dive
				twist = 9 * hang
				lift += 0.53 * hang
				reach += 0.55 * dive
				lash += 0.7 * dive
			end
		end
		-- Scale shared timing to each animal's anatomy. Keep live controllers untouched.
		local feeding = preview and (key == "Drink" or key == "Eat")
		local settling = preview
			and not detail
			and plan
			and (key == "Rest" or key == "Lie" or key == "Sleep" or key == "Wake")
		local frontFold, extension = 0, 0
		local resting = key == "Rest"
			or key == "Lie"
			or key == "Sleep"
			or key == "Wake"
			or key == "die"
			or key == "Knockout"
		local scrub = if key == "Groom" then beat(0.12, 1.03, 4.06, 5.16) else 0
		if preview and not detail then
			local size = profile[4]
			if key == "walk" then
				hx *= size
				cx *= size
				twist *= size
				arch *= size
				if s == "cheetah" and running then
					arch = 0.26 * sin(q - 0.4)
					pitch -= 3
				elseif s == "giraffe" then
					hx = -0.08 * cos(q - 1.46)
					pitch *= 0.4
				elseif biped then
					hx = 0.11 * cos(q)
					cx = -hx * 0.48
					pitch *= 0.55
				end
			elseif key == "idle" then
				yaw *= if s == "meerkat" then 1.9 elseif s == "tortoise" then 0.45 else size
				if s == "flamingo" then
					bank += 3 * breath
				elseif s == "jackal" then
					bank += 4 * beat(1, 1.4, 2, 2.7)
				end
			elseif resting then
				local depth = cfg[4] / 2.63
				cy *= depth
				hy *= depth
				stretch *= math.min(1, cfg[2] / 2.72)
				hx *= size
				cx *= size
				pitch *= size
				bank *= size
				yaw *= size
				if s == "giraffe" then
					stretch *= 0.63
				elseif s == "jackal" then
					stretch *= 0.81
				end
				if s == "flamingo" then
					pitch = -34 * slump
					yaw = 54 * slump
					bank = 13 * slump
				elseif s == "giraffe" then
					pitch = -31 * slump
					yaw = 34 * slump
					bank = -8 * slump
				elseif s == "elephant" then
					pitch = -8 * slump
					yaw = 10 * slump
				elseif s == "tortoise" then
					pitch = -6 * slump
					yaw = 3 * slump
				elseif s == "rhino" then
					pitch = -7 * slump
					cy *= 0.83
					hy *= 0.91
					stretch *= 0.55
				end
			elseif feeding then
				sip = beat(0.08, 1.12, 3.95, 4.96)
				pitch = profile[5] * sip + 5 * swallow + 1.6 * chew
				stretch *= size
				spread *= size
				if s == "giraffe" then
					cy = -0.13
						- (if m:GetAttribute("Asset") == "creature_giraffe_diamond_forge" then 1.29 else 1.53) * sip
					spread = 1.13 * sip
				elseif s == "flamingo" then
					hy = -0.12 - 0.96 * sip
					cy = hy
				elseif s == "meerkat" then
					hy = -0.12 - 1.75 * sip
					cy = hy
				elseif s == "elephant" then
					cy = -0.12 - 0.31 * sip
					cz = -0.24 * sip
				elseif s == "rhino" then
					cy = -0.13 - 0.88 * sip
				elseif s == "tortoise" then
					cy = -0.14 - 1.06 * sip
					hy = cy
				end
			elseif key == "Groom" and not catPaw then
				cx = 0
				cy = -0.14 - 0.3 * scrub
				hy = -0.12 - 0.28 * scrub
				fold = 0
				local wave = sin(5 * t) * scrub
				if s == "flamingo" then
					yaw = 65 * scrub
					pitch = -34 * scrub - 9 * lick
					bank = 9 * wave
				elseif s == "elephant" then
					pitch = 13 * scrub
					yaw = 12 * wave
					bank = 4 * wave
				elseif s == "giraffe" then
					yaw = 48 * scrub
					pitch = -24 * scrub - 6 * lick
					bank = 8 * wave
				elseif s == "meerkat" then
					pitch = -19 * scrub - 9 * lick
					yaw = 4 * wave
				elseif s == "rhino" then
					yaw = 13 * wave
					bank = 8 * wave
					pitch = -12 * scrub
					cx = 0.28 * wave
				else
					pitch = -9 * scrub
					yaw = 14 * wave
					bank = 3 * wave
					cz = 0.38 * lick
				end
			elseif key == "Heavy" then
				if bulky then
					lift *= 0.17
					reach *= 0.37
					spread *= 0.35
					cy = math.min(0.19, cy) * 0.7
					hy *= 0.72
					pitch = if s == "rhino"
						then -21 * charge + 17 * slam
						elseif s == "elephant" then 13 * charge - 14 * slam
						else -6 * charge + 5 * slam
					cz = 0.65 * charge - 1.16 * slam
				elseif biped then
					lift *= 0.44
					cz *= 0.5
					cy *= 0.55
					pitch *= 0.7
				elseif s == "giraffe" then
					pitch = -22 * slam + 9 * charge
					yaw = 14 * charge - 24 * slam
					lift *= 0.41
					cy *= 0.56
				end
			elseif key == "win" then
				pitch *= size
				yaw *= size
				if s == "flamingo" then
					lift = 1.14 * beat(0.21, 0.7, 1.45, 2.32)
				elseif s == "elephant" then
					pitch = 17 * beat(0.2, 0.72, 1.48, 2.4)
				elseif s == "jackal" then
					pitch *= 1.34
				end
			elseif key == "hit" then
				bank *= size
				yaw *= size
				cx *= size
			end
			if settling then
				-- All three short clips sample the same timeline as Rest.
				local clock = if key == "Sleep" then 4 elseif key == "Wake" then 6 + t else t
				local function curve(a, b)
					return ease((clock - a) / (b - a))
				end
				local delay = plan[5]
				local rearFirst = biped or s == "rhino" or s == "elephant"
				local frontAt = if rearFirst then 0.16 + delay else 0.16
				local rearAt = if rearFirst then 0.16 else 0.16 + delay
				local rise = if s == "giraffe" then 7.22 elseif biped then 7.07 else 7.38
				local frontDown = curve(frontAt, 1.38 + frontAt) * (1 - curve(rise, 9.14))
				local rearDown = curve(rearAt, 1.25 + rearAt) * (1 - curve(rise - 0.26, 8.69))
				local low = curve(1.51, 2.96) * (1 - curve(6.08, 7.23))
				local stretchBeat = curve(6.85, 7.67) * (1 - curve(7.78, 8.98))
				local exhale = if key == "Sleep" then sin(t * pi / 3) else sin(clock * pi / 3)
				breath = exhale
				sleep = low
				slump = low
				fold = rearDown
				frontFold = frontDown
				extension = stretchBeat
				cx = 0
				hx = 0
				twist = 0
				arch = if bulky then 0 else 0.018 * exhale
				cy = -0.14 - plan[1] * frontDown + 0.04 * exhale
				hy = -0.14 - plan[2] * rearDown + 0.022 * exhale
				cz = 0.12 * frontDown + 0.13 * stretchBeat
				hz = 0.16 * rearDown + 0.2 * stretchBeat
				stretch = 0
				spread = 0
				pitch = plan[6] * low + (if bulky then 1 else 3) * stretchBeat
				yaw = plan[7] * low
				bank = -plan[7] * 0.13 * low
				tail = 4 * rearDown
			end
			if s == "tortoise" then
				local avg = (cy + hy) * 0.5
				cy = avg
				hy = avg
				cz = (cz + hz) * 0.5
				hz = cz
				twist *= 0.31
				arch = 0
				pitch = math.clamp(pitch, -38, 14)
			end
		end
		-- The opposite foot carries the load until touchdown. Reversing the
		-- phase retraces the same contacts in Wake and in the continuous Rest.
		local function transfer(supportPhase, front, side)
			local lead = if plan[7] < 0 then -1 else 1
			if not front and not biped then
				lead = -lead
			end
			local span = if biped then 0.45 elseif s == "giraffe" then 0.62 else 0.5
			local u = math.clamp((supportPhase - (if side == lead then 0 else 1 - span)) / span, 0, 1)
			return ease(u), sin(pi * u) ^ 2
		end
		if settling and stepShape then
			local function support(supportPhase, front)
				local _, left = transfer(supportPhase, front, -1)
				local _, right = transfer(supportPhase, front, 1)
				return (left - right) * stepShape[5]
			end
			hx = support(fold, false)
			cx = if biped then hx else support(frontFold, true)
		end
		local pelvis = V(hx, hy, hz)
		local chest = V(cx, cy, cz)
		local bow = 0
		if s == "meerkat" then
			bow = -(79 + math.clamp((pos("head").Y - 13) * 1.56, 0, 14)) * sip - 41 * slump - 16 * strike
		elseif s == "flamingo" then
			bow = -24 * sip - 9 * strike
		elseif s == "tortoise" then
			bow = -7.4 * sip
		end
		if preview and s == "meerkat" then
			if feeding then
				bow = (if m:GetAttribute("Asset") == "creature_meerkat_storm_forge" then -88 else -82) * sip
			elseif resting then
				bow = -65 * slump
			end
		end
		local backR = rot(bow, 0, 0)
		if bow ~= 0 then
			local offset = pos("chest") - pos("body")
			chest = pelvis + backR:VectorToWorldSpace(offset) - offset
		end
		local waist = pos("spine") + pelvis:Lerp(chest, 0.5) + V(0, 0.05 * breath + arch, 0)
		if preview then
			local restLine = pos("chest") - pos("body")
			local line = restLine + chest - pelvis
			local axis = if line.Magnitude > 0.001 then line.Unit else restLine.Unit
			local aligned = swing(restLine, axis)
			local archVector = Vector3.yAxis - axis * axis.Y
			local bowAmount = if s == "tortoise"
				then 0
				else math.clamp(0.032 * breath + arch, -0.055 * restLine.Magnitude, 0.055 * restLine.Magnitude)
			local mid = aligned:VectorToWorldSpace(pos("spine") - pos("body")) + archVector * bowAmount
			mid = mid.Unit * (pos("spine") - pos("body")).Magnitude
			local tip = mid + (axis * restLine.Magnitude - mid).Unit * (pos("chest") - pos("spine")).Magnitude
			local shift = tip - line
			local keep = if biped then 0 elseif feeding then 0.82 else 0.42
			pelvis -= shift * keep
			chest += shift * (1 - keep)
			waist = pos("body") + pelvis + mid
			if s == "tortoise" then
				twist = 0
				bank = 0
				arch = 0
			end
		end
		local slope = math.deg(math.atan2(cy - hy, 4.7))
		drive("Pelvis", "body", pos("body") + pelvis, rot(bow * 0.7 + slope * 0.32, twist, -hx * 11))
		drive("Waist", "spine", waist, rot(bow + slope * 0.78 + arch * 12, (hx - cx) * 8 + twist * 0.31, bank * 0.13))
		drive(
			"Withers",
			"chest",
			pos("chest") + chest,
			rot(bow + slope * 0.6 - arch * 9, yaw * 0.16 - twist * 0.65, bank * 0.3)
		)
		-- One rigid face frame for the skull and its supporting joint. Bend below the muzzle.
		local throat = pos("neck1") + chest + V(-yaw * 0.006, pitch * (if long then 0.004 else 0.019), 0)
		if preview and key == "walk" then
			throat -= V(cx * 0.76, (cy + 0.32) * 0.78, 0)
		end
		if bow ~= 0 then
			local delta = pos("neck1") - pos("chest")
			throat += backR:VectorToWorldSpace(delta) - delta
		end
		if live and s == "meerkat" and sip > 0 then
			local chin = throat + rot(pitch, yaw, bank):VectorToWorldSpace(pos("head") - pos("neck1"))
			throat -= V(0, math.clamp(chin.Y - 1.9, 0, 3.6) * sip ^ 6, 0)
		end
		if s == "tortoise" then
			throat += V(0, 0, if key == "Tuck" then special * 1.1 else wind * 0.42 - strike * 0.88)
		end
		if s == "jackal" then
			throat += V(0, 0, -0.45 * strike)
		end
		if preview and not detail and resting then
			if catPaw then
				local sink = if settling then plan[8] else math.clamp(pos("head").Y - 4.79, 0.52, 1.35)
				throat += V(-0.2, -sink, -0.13) * slump
				pitch -= 6 * slump
			elseif s == "elephant" then
				throat += V(0, if settling then plan[8] elseif pos("trunk1").Y < 2.6 then 0.68 else 0.32, 0) * math.clamp(
					-cy,
					0,
					1
				)
			elseif s == "meerkat" then
				pitch -= 28 * slump
			elseif s == "tortoise" then
				pitch -= 8 * slump
			end
		end
		if preview and s == "tortoise" then
			throat += V(0, 0, slump * (if settling then plan[8] else 1.05) + scrub * 0.54)
		end
		local headR = rot(pitch, yaw, bank)
		local contact
		local anchor, baseNeck = throat, "neck1"
		if long then
			local r1 = rot(pitch * (0.72 + 0.59 * sip), yaw * 0.33, bank * 0.35)
			local r2 = rot(pitch * (0.93 + 0.38 * sip), yaw * 0.69, bank * 0.7)
			if s == "flamingo" then
				r1 = rot(pitch * (1.28 + 0.79 * sip), yaw * 0.51, bank)
				r2 = rot(pitch * (1.15 + 1.05 * sip), yaw * 0.8, bank)
			end
			if preview and resting then
				if s == "flamingo" then
					r1 = rot(32 * slump, yaw * 0.23, 0)
					r2 = rot(49 * slump, yaw * 0.82, 0)
				elseif s == "giraffe" then
					r1 = rot(-46 * slump, yaw * 0.4, 0)
					r2 = rot(-59 * slump, yaw * 0.9, 0)
				end
			end
			if feeding then
				if s == "flamingo" then
					r1 = rot(-118 * sip, yaw * 0.5, bank)
					r2 = rot(-151 * sip, yaw * 0.7, bank)
				else
					r1 = rot(-112 * sip, yaw * 0.5, bank)
					r2 = rot(-120 * sip, yaw * 0.7, bank)
				end
			end
			drive("Throat", "neck1", throat, r1)
			local mid = throat + r1:VectorToWorldSpace(pos("neck2") - pos("neck1"))
			drive("Arch", "neck2", mid, r2)
			anchor = mid + r2:VectorToWorldSpace(pos("neck3") - pos("neck2"))
			baseNeck = "neck3"
			drive("Crown", "neck3", anchor, headR)
		else
			drive("Throat", "neck1", throat, headR)
		end
		local skull = anchor + headR:VectorToWorldSpace(pos("head") - pos(baseNeck))
		if detail then
			if key == "Drink" or key == "Eat" then
				local lip = skull + headR:VectorToWorldSpace(V(0, 0.16, -1.13))
				local target = (if key == "Drink" then 0.327 else 0.51) + 0.31 * swallow + 0.04 * (1 - chew)
				skull += V(0, (target - lip.Y) * beat(0.51, 1.12, 3.96, 4.7), 0)
			elseif sleep > 0 or key == "die" or key == "Knockout" then
				skull += V(-0.24 * sleep, -0.91 * slump, -0.15 * sleep)
			end
		end
		-- Keep the lion's mane on the same rigid frame as the skull, including
		-- the final chin correction for sleep, defeat and drinking.
		if detail and not long then
			local shift = skull - (throat + headR:VectorToWorldSpace(pos("head") - pos("neck1")))
			if shift.Magnitude > 1e-5 then
				drive("Throat", "neck1", throat + shift, headR)
			end
		end
		if feeding and not rest.trunk1 then
			local tip = skull + headR:VectorToWorldSpace(muzzle)
			if not detail then
				-- Correct the complete neck chain so the skull remains attached.
				local surface = (if key == "Drink" then 0.34 else 0.5) / unit
				local shift = V(
					0,
					(surface + 0.29 * swallow + 0.027 * (1 - chew) - tip.Y)
						* (if s == "meerkat" then sip ^ 3 else beat(0.43, 1.12, 3.96, 4.79)),
					0
				)
				for _, pair in { { "Throat", "neck1" }, { "Arch", "neck2" }, { "Crown", "neck3" } } do
					local n = pair[2]
					if world[n] then
						drive(pair[1], n, world[n].Position / unit + shift, world[pair[1]].Rotation)
					end
				end
				skull += shift
				tip += shift
			end
			contact = tip * unit
		end
		if preview then
			local neck = world.neck1.Position / unit
			local root = world.chest.Position / unit
			local offset = neck - root
			local length = (pos("neck1") - pos("chest")).Magnitude
			local corrected
			if feeding and not rest.trunk1 then
				local y = math.clamp(offset.Y, -length * 0.998, length * 0.998)
				local horizontal = V(offset.X, 0, offset.Z)
				local axis = if horizontal.Magnitude > 0.0001 then horizontal.Unit else -Vector3.zAxis
				corrected = axis * math.sqrt(math.max(0, length * length - y * y)) + Vector3.yAxis * y
			else
				corrected = if offset.Magnitude > 0.00001 then offset.Unit * length else pos("neck1") - pos("chest")
			end
			local delta = corrected - offset
			for _, pair in { { "Throat", "neck1" }, { "Arch", "neck2" }, { "Crown", "neck3" } } do
				if world[pair[2]] then
					drive(pair[1], pair[2], world[pair[2]].Position / unit + delta, world[pair[1]].Rotation)
				end
			end
			skull += delta
			if contact then
				contact += delta * unit
			end
		end
		drive("Gaze", "head", skull, headR)
		if rest.trunk1 then
			local prev, r, baseName = skull, headR, "head"
			local dust = if key == "Dust" then special else 0
			for j = 1, 4 do
				local n = "trunk" .. j
				local nextP = prev + r:VectorToWorldSpace(pos(n) - pos(baseName))
				local curl = 3 * sin(q - j * 0.55) + dust * (16 * j) - wind * 32 + strike * (58 - j * 5) + 24 * follow
				r = rot(
					curl + 5 * sip,
					5 * sin(q - j * 0.4) + dust * 18 * sin(t * 3 - j * 0.34),
					-17 * wind + 19 * strike
				)
				if preview and s == "elephant" then
					if feeding then
						r = rot(-6 * sip + swallow * 8 * j, 2 * sin(q - j * 0.4), 0)
						if j == 4 then
							local tip = nextP + r:VectorToWorldSpace(muzzle)
							local surface = (if key == "Drink" then 0.34 else 0.5) / unit
							local shift = V(
								0,
								(surface + 0.46 * swallow + 0.029 * (1 - chew) - tip.Y) * beat(0.43, 1.12, 3.96, 4.79),
								0
							)
							for z = 1, 3 do
								local ctrl = "Curl" .. z
								drive(
									ctrl,
									"trunk" .. z,
									world[ctrl].Position / unit + shift * (z / 4),
									world[ctrl].Rotation
								)
							end
							nextP += shift
							contact = (tip + shift) * unit
						end
					elseif key == "Groom" then
						r = rot((18 * j + 7 * sin(t * 5)) * scrub, 22 * sin(4 * t) * scrub, 0)
					elseif key == "win" then
						r = rot((35 + j * 23) * beat(0.12, 0.75, 1.41, 2.38), 6 * sin(q), 0)
					elseif key == "Heavy" then
						r = rot(21 * j * charge - 9 * j * slam, 0, 0)
					elseif resting then
						local curlUp = math.clamp(-cy / 1.3, 0, 1)
						r = rot((30 + 17 * j) * curlUp, 22 * slump, 0)
						nextP += V(0, math.max(0, 0.76 - nextP.Y), 0)
					end
				end
				drive("Curl" .. j, n, nextP, r)
				prev, baseName = nextP, n
			end
			if preview then
				-- Use the authored curl as a guide and distribute height corrections
				-- over all four segments without changing their individual lengths.
				local tipRotation = world.Curl4.Rotation
				local wanted = world.trunk4.Position.Y / unit
				local remaining = (pos("trunk1") - pos("head")).Magnitude
				for j = 2, 4 do
					remaining += (pos("trunk" .. j) - pos("trunk" .. (j - 1))).Magnitude
				end
				local lastJoint = skull
				for j = 1, 4 do
					local n = "trunk" .. j
					local restVec = pos(n) - pos(if j == 1 then "head" else "trunk" .. (j - 1))
					local len = restVec.Magnitude
					remaining = math.max(0, remaining - len)
					local guide = world[n].Position / unit - lastJoint
					local y = guide.Y
					if feeding then
						local ratio = len / (len + remaining)
						local ideal = y + (wanted - lastJoint.Y - y) * ratio * 0.48
						y = math.clamp(
							ideal,
							wanted - lastJoint.Y - remaining * 0.999,
							wanted - lastJoint.Y + remaining * 0.999
						)
					end
					y = math.clamp(math.max(y, 0.28 - lastJoint.Y), -len, len)
					local flat = V(guide.X, 0, guide.Z)
					local along = if flat.Magnitude > 0.0001 then flat.Unit else -Vector3.zAxis
					local offset = Vector3.yAxis * y + along * math.sqrt(math.max(0, len * len - y * y))
					local at = lastJoint + offset
					drive("Curl" .. j, n, at, world["Curl" .. j].Rotation)
					lastJoint = at
				end
				if feeding then
					contact = (lastJoint + tipRotation:VectorToWorldSpace(muzzle)) * unit
				end
			end
			for _, n in { "ear_l", "ear_r" } do
				if rest[n] then
					set(
						n,
						C(skull + headR:VectorToWorldSpace(pos(n) - pos("head")))
							* headR
							* rot(
								0,
								(if n == "ear_l" then -1 else 1)
									* (
										9 * sin(q)
										+ 22 * strike
										+ (if key == "Habit" then 24 * special * sin(t * 6) else 0)
									),
								0
							)
							* rest[n].Rotation
					)
				end
			end
		end
		for i, d in ids do
			local front = i <= 2
			local side = if i % 2 == 1 then -1 else 1
			if front and biped then
				local wing = s == "flamingo"
				local open = if key == "Preen"
					then special * (if i == 1 then 42 else 12)
					elseif key == "win" then 36 * lift
					else 0
				local punch = if i == 2 then strike else follow * 0.73
				local arm = if wing then 8 * sin(q) + 12 * wind else 12 * side * sin(q) + 62 * punch - 24 * wind
				if preview then
					if key == "Groom" then
						open = if wing then scrub * (if i == 1 then 28 else 5) else 12 * scrub
						if not wing then
							arm += scrub * (64 + 19 * sin(7 * t + side))
						end
					elseif feeding and not wing then
						arm += sip * 49
					elseif key == "Heavy" then
						open = (if wing then 57 else 20) * charge
						arm += 53 * charge - 38 * slam
					elseif key == "Turn" then
						open = math.abs(turn) * 0.44
					end
				end
				drive(
					"Socket_" .. d,
					"leg_" .. d,
					pos("chest")
						+ backR:VectorToWorldSpace(pos("leg_" .. d) - pos("chest"))
						+ chest
						+ V(0, 0, -punch * 0.46),
					rot(arm + bow, 0, side * (open + 6 + strike * (if wing then 49 else 12)))
				)
				continue
			end
			local foot = pos("foot_" .. d)
			local hip = pos("leg_" .. d) + (if front then chest else pelvis)
			local x, y, z, tilt = 0, 0, 0, 0
			if key == "walk" then
				local stridePhase = (
					step + (if s == "giraffe" then ({ 0, 0.5, 0.08, 0.58 })[i] else ({ 0, 0.5, 0.24, 0.74 })[i])
				) % 1
				if running then
					stridePhase = (
						step
						+ (
							if biped
								then (i % 2) * 0.5
								elseif sprint then ({ 0, 0.11, 0.48, 0.59 })[i]
								else ({ 0, 0.5, 0.5, 0 })[i]
						)
					) % 1
				end
				local stance = if sprint then 0.38 elseif running then 0.48 else 0.62
				local u = math.clamp((stridePhase - stance) / (1 - stance), 0, 1)
				local arc = sin(pi * u) ^ 2
				z = if stridePhase < stance then (stridePhase / stance - 0.5) * cfg[2] else (0.5 - ease(u)) * cfg[2]
				z *= if sprint then 1.32 elseif running then 1.16 else 1
				y = arc * (if running then 1.46 else 1) * cfg[3] * (if front then 1 else 0.89)
				tilt = -22 * sin(pi * 2 * u) * arc
				hip += V(0, 0.14 * arc, -0.28 * cos(stridePhase * 2 * pi + 0.98))
				if preview then
					local roll = cos((stridePhase - stance * 0.5) * 2 * pi)
					local stride = cfg[2] * (if sprint then 1.32 elseif running then 1.16 else 1)
					-- Match ground speed at both ends of the swing. Avoid a stop on landing.
					if stridePhase >= stance then
						local sweep = (1 - stance) / stance
						z = stride * (0.5 + sweep * u - (1 + sweep) * u * u * (3 - 2 * u))
					end
					if running then
						local power = 0.72 + 0.28 * beat(0, 0.86, 7.14, 8)
						z *= power * (if sprint then 0.91 else 0.97)
						hip += V(0, 0.06 * arc - 0.105 * (1 - arc), -0.12 * roll + 0.115 * z)
					end
					hip += V(side * 0.035 * arc, -0.064 * roll, (if front then -0.105 else 0.095) * roll)
					tilt = -(if front then 16 else 20) * sin(2 * pi * u) * arc
					y += 0.9 * math.abs(sin(math.rad(tilt))) + 0.09 * arc * sin(2 * pi * u)
				end
				x = 0.105 * arc
			elseif front then
				z = -2.4 * stretch - reach
				y = lift
				tilt = lift * 8
				x = spread
				if i == 2 then
					y += swipe * (2.15 + 0.31 * draw - 1.28 * follow)
					z += 0.31 * draw - 3.08 * strike - 1.51 * follow
					x += swipe * (1.45 - 2.3 * ramp(0.27, 0.51))
					tilt += 22 * draw - 24 * strike - 12 * follow
					if key == "Paw" then
						y += 0.64 * special * (1 + sin(t * 5))
						z += 0.89 * special * cos(t * 5)
					end
					if key == "Stalk" then
						y += stalk * 0.27
						z -= stalk * 0.82
					end
				end
			else
				x = 0.63 * fold
				z = -0.96 * fold + reach * 0.83
				y = lift * 0.48
				tilt = -lift * 12
			end
			if key == "attack" and not biped and i == 1 then
				z -= 0.46 * strike
				y += 0.19 * wind
			end
			if key == "Habit" then
				if s == "flamingo" and i == 3 then
					y = 1.85 * special
					z = 0.56 * special
					tilt = -32 * special
				end
				if s == "jackal" and front then
					y = 0.67 * special * (1 + side * sin(9 * t))
					z = 0.91 * special * side * cos(9 * t)
				end
			elseif key == "Turn" then
				y = math.sin(pi * math.clamp((t - (i % 2) * 0.28) / 0.43, 0, 1)) * 0.42
			end
			local padYaw = 0
			if preview then
				if sleep > 0 and front and catPaw then
					x -= (if m:GetAttribute("Asset") == "creature_cheetah_hurricane_forge" then 0.09 else 0.35) * sleep
				elseif key == "Turn" then
					local start = ({ 0.11, 0.69, 0.98, 0.4 })[i]
					local reverse = ({ 0.69, 0.11, 0.4, 0.98 })[i] + 1.7
					local angle = turnSize * (ramp(start, start + 0.39) - ramp(reverse, reverse + 0.39))

					padYaw = angle - turn
					local shifted = rot(0, padYaw, 0):VectorToWorldSpace(foot - pivot) + pivot - foot
					x = shifted.X * side
					z = shifted.Z
					y = 0.48 * (sin(pi * ramp(start, start + 0.39)) + sin(pi * ramp(reverse, reverse + 0.39)))
				elseif key == "Stop" then
					local a = ({ 0, 0.19, 0.32, 0.08 })[i]
					local u = ramp(a, a + 0.33)
					local finish = ramp(0.79 + a, 1.11 + a)
					z = stop - brake * u + (0.78 - 0.31 * i) * (1 - u) - 0.42 * (u - finish)
					y = 0.56 * sin(pi * u) + 0.24 * sin(pi * finish)
				elseif key == "Groom" and catPaw and i == 2 then
					local k = beat(0.12, 1.03, 4.06, 5.16)
					y = 1.81 * k + 0.19 * lick
					z = -1.38 * k
					x = -math.min(0.76, math.abs(foot.X) * 0.62) * k
					tilt = 24 * k
				elseif key == "win" and i == 1 then
					y = 0.86 * beat(0.12, 0.48, 0.63, 0.99) + 0.49 * beat(1.74, 2, 2.06, 2.43)
					z = -0.74 * beat(0.24, 0.84, 1.85, 2.33)
				elseif key == "hit" and side == direction then
					x = 0.39 * beat(0.06, 0.23, 0.28, 0.6)
					y = 0.29 * beat(0.05, 0.14, 0.2, 0.38)
				elseif key == "die" or key == "Knockout" then
					x += side * 0.66 * slump
					z += side * 0.49 * slump
				end
			end
			if settling then
				local socket = pos("leg_" .. d)
				if front then
					local target = socket.Z - foot.Z - plan[3]
					z = target * frontFold - (if catPaw then 0.19 else 0.08) * extension
					x = (if catPaw then -0.04 elseif s == "giraffe" then 0.17 else 0.08) * frontFold
				else
					-- Fold toward the individual hip, preserving asymmetric bind stances.
					z = if biped then -plan[4] * fold else (socket.Z - foot.Z - plan[4]) * fold
					x = (math.clamp(side * (socket.X - foot.X), -0.58, 0.58) + plan[9]) * fold
				end
				tilt = 0
				if stepShape then
					local foldPhase = if front then frontFold else fold
					local plant, arc = transfer(foldPhase, front, side)
					local distance = if biped
						then -plan[4]
						else socket.Z - foot.Z - (if front then plan[3] else plan[4])
					local stride = math.clamp(math.abs(distance) * 0.14 + 0.83, 0.84, 1.23)
					local height = stepShape[1] * stride * (if front or biped then 1 else 0.83)
					local toe = stepShape[2] * arc
					x = (if foldPhase > 0.00001 then x * plant / foldPhase else 0) + stepShape[4] * arc
					z = distance * plant
					y = height * arc
					tilt = toe
					padYaw = -side * stepShape[3] * (plant + 0.32 * arc)
				end
			end
			if
				preview
				and (s == "lion" or s == "cheetah")
				and (settling or detail and (key == "Rest" or key == "Lie" or key == "Wake" or key == "Sleep"))
			then
				-- Transfer weight across the diagonal before the other paw releases.
				local pawPhase = if front then (if detail then sunFore else frontFold) else fold
				local delay = if (side < 0) == front then 0 else 0.22
				local u = math.clamp((pawPhase - delay) / 0.78, 0, 1)
				local plant = u * u * (3 - 2 * u)
				local arc = sin(pi * plant)
				if pawPhase > 0.00001 then
					local extra = if front
						then (if detail then -2.4 * (stretch - 0.89 * pawPhase) else -0.19 * extension)
						else 0
					z = (z - extra) * plant / pawPhase + extra
					x = x * plant / pawPhase + 0.09 * arc
				end
				local roll = (if front then 8 else 13) * plant
				local radius = if s == "lion" then (if front then 0.79 else 0.65) else 0.51
				y += radius * sin(rad(roll)) - 0.49 * (1 - cos(rad(roll))) + (if front then 0.36 else 0.29) * arc
				tilt = -roll + (if front then 14 else 9) * arc
				padYaw = -side * ((if front then 6 else 14) * plant + 4 * arc)
			end
			leg(d, hip, foot + V(side * x, y, z), tilt, front, padYaw, key)
		end
		local lag = if detail then detail(key, t, step, yaw, breath, slump, swipe, lash, beat, running) else nil
		local p = pos("tail") + pelvis
		for j, n in { "tail", "tail2", "tail3", "tail4" } do
			if not rest[n] then
				break
			end
			local r = rot(
				-tail - 5 * sin(q - j * 0.41) - slump * 3,
				(if lag then lag[j] * (0.52 + 0.26 * j) else cfg[5] * (10 + 6 * j) * sin(q - j * 0.65) + lash * 26)
					+ fold * 17 * j,
				0
			)
			if detail and (sleep > 0 or key == "die" or key == "Knockout") then
				local twitch = if sleep > 0 then 7 * beat(3.4, 3.67, 3.73, 4.15) else 0
				r = r:Lerp(rot(({ -17, -6, 14, 28 })[j], 16 * j + twitch * j * 0.28, -6 * j), slump)
			end
			if preview and not detail and resting then
				local raise = if settling
					then plan[10]
					elseif s == "giraffe" then 34
					elseif catPaw then 24
					elseif s == "rhino" then 16
					else 6
				local curl = math.clamp(-hy / cfg[4], 0, 1)
				r = r:Lerp(rot(-raise, 12 * j + 4 * sin(t * 1.2 - j * 0.4), 0), curl)
			end
			if j == 1 then
				drive("TailFan", n, p, r)
			else
				set(n, C(p) * r * rest[n].Rotation)
			end
			if j < 4 and rest["tail" .. (j + 1)] then
				p += r:VectorToWorldSpace(pos("tail" .. (j + 1)) - pos(n))
			end
		end
		if not preview or (key ~= "Turn" and key ~= "Stop") then
			return named, world, nil, contact
		end
		return named, world, C(0, 0, -stop * unit) * C(pivot * unit) * rot(0, turn, 0) * C(-pivot * unit)
	end,
		unit,
		cfg[2]
end
-- Broad-phase checks in normalized model space. These do not replace mesh inspection.
function Creature.monitor(m)
	local base = m.PrimaryPart
	local rest, bones = {}, {}
	for _, bone in m:GetDescendants() do
		if bone:IsA("Bone") then
			rest[bone.Name] = base.CFrame:PointToObjectSpace(bone.WorldPosition)
			bones[bone.Name] = bone
		end
	end
	local unit = rest.leg_bl.Y / 4.319
	local spans = {}
	local function span(a, b)
		if rest[a] and rest[b] then
			local len = (rest[a] - rest[b]).Magnitude
			if len > 0.001 then
				table.insert(spans, { a, b, len })
			end
		end
	end
	span("body", "spine")
	span("spine", "chest")
	span("chest", "neck1")
	span("neck1", "neck2")
	span("neck2", "neck3")
	span(if rest.neck3 then "neck3" else "neck1", "head")
	span("head", "trunk1")
	for i = 1, 3 do
		span("trunk" .. i, "trunk" .. (i + 1))
		span(if i == 1 then "tail" else "tail" .. i, "tail" .. (i + 1))
	end
	for _, d in ids do
		span("leg_" .. d, "lower_" .. d)
		span("lower_" .. d, "foot_" .. d)
	end
	local function distance(p, a, b)
		local line = b - a
		return (p - a - line * math.clamp((p - a):Dot(line) / math.max(0.00001, line:Dot(line)), 0, 1)).Magnitude
	end
	return function(solved)
		local frame = base.CFrame
		local points = {}
		for name, b in bones do
			points[name] = if solved and solved[name]
				then solved[name].Position
				else frame:PointToObjectSpace(b.TransformedWorldCFrame.Position)
		end
		local drift, bend, below = 0, 0, 0
		local worst, joint, low, overlap = "", "", "", nil
		for _, v in spans do
			local ratio = math.abs((points[v[1]] - points[v[2]]).Magnitude / v[3] - 1)
			if ratio > drift then
				drift = ratio
				worst = v[2]
			end
		end
		for _, d in ids do
			local a, b, c = points["leg_" .. d], points["lower_" .. d], points["foot_" .. d]
			if c and b then
				local angle = math.deg(math.acos(math.clamp((b - a).Unit:Dot((c - b).Unit), -1, 1)))
				if angle > bend then
					bend = angle
					joint = d
				end
				local sink = (rest["foot_" .. d].Y - c.Y) / unit
				if sink > below then
					below = sink
					low = d
				end
				local other = points["foot_" .. d:sub(1, 1) .. "l"]
				if d:sub(2) == "r" and other and (c - other).Magnitude < unit * 0.52 then
					overlap = "feet " .. d
				end
				if distance(c, points.body, points.chest) < unit * 0.57 then
					overlap = "torso / " .. d
				end
			end
		end
		if (points.head - points.chest).Magnitude < (rest.head - rest.chest).Magnitude * 0.36 then
			overlap = "head / chest"
		end
		for _, n in { "head", "trunk4", "tail4" } do
			if points[n] and -points[n].Y / unit > below then
				below = -points[n].Y / unit
				low = n
			end
		end
		local issues = {}
		if drift > 0.045 then
			table.insert(issues, "Length " .. worst)
		end
		if bend > 151 then
			table.insert(issues, "Fold " .. joint)
		end
		if below > 0.085 then
			table.insert(issues, "Floor " .. low)
		end
		if overlap then
			table.insert(issues, "Overlap? " .. overlap)
		end
		return string.format(
			"Length Δ %.1f%%    Bend %.0f°    Below floor %.2f",
			100 * drift,
			bend,
			math.max(0, below)
		),
			table.concat(issues, "  ·  ")
	end
end
-- Work on one disposable, local preview mesh. Never mutate the portrait asset.
function Creature.refine(m, valid)
	if m:GetAttribute("Benchmark") or not valid() then
		return
	end
	local mesh = m:FindFirstChildWhichIsA("MeshPart", true)
	local api = game:GetService("AssetService")
	local edit, part
	local ok, err = pcall(function()
		edit = api:CreateEditableMeshAsync(mesh.MeshContent, { FixedSize = false })
		assert(edit, "Preview mesh memory unavailable")
		if not valid() then
			return
		end
		local names = {}
		for _, id in edit:GetBones() do
			names[id] = edit:GetBoneName(id)
		end
		local species = m:GetAttribute("Species")
		local pos, groups, parent, key = {}, {}, {}, {}
		local function root(v)
			while parent[v] ~= v do
				parent[v] = parent[parent[v]]
				v = parent[v]
			end
			return v
		end
		-- Join UV seams before deciding whether a small component is rigid.
		local vertices = edit:GetVertices()
		for index, v in vertices do
			if index % 5500 == 0 then
				task.wait()
				if not valid() then
					return
				end
			end
			local p = edit:GetPosition(v)
			local k = string.format("%.2f/%.2f/%.2f", p.X, p.Y, p.Z)
			parent[v] = key[k] or v
			key[k] = v
			pos[v] = p
		end
		for index, face in edit:GetFaces() do
			if index % 6500 == 0 then
				task.wait()
				if not valid() then
					return
				end
			end
			local v = edit:GetFaceVertices(face)
			local a = root(v[1])
			parent[root(v[2])] = a
			parent[root(v[3])] = a
		end
		local vertexIds, weights = {}, {}
		for index, v in vertices do
			if index % 5500 == 0 then
				task.wait()
				if not valid() then
					return
				end
			end
			local k = root(v)
			local g = groups[k] or { n = 0, score = {}, max = 0, lo = pos[v], hi = pos[v] }
			g.lo = g.lo:Min(pos[v])
			g.hi = g.hi:Max(pos[v])
			groups[k] = g
			g.n += 1
			local list, w = edit:GetVertexBones(v), edit:GetVertexBoneWeights(v)
			vertexIds[v], weights[v] = list, w
			for j, id in list do
				g.score[id] = (g.score[id] or 0) + w[j]
				if g.score[id] > g.max then
					g.max = g.score[id]
					g.id = id
				end
			end
		end
		local changed, rigid = 0, 0
		local hurricaneSkin = m:GetAttribute("Asset") == "creature_cheetah_hurricane_forge"
		local byName = {}
		for id, name in names do
			byName[name] = id
		end
		-- Work in each asset's own mesh coordinates. Foot and cuff islands share
		-- the pad frame; the bottom of the connected shin follows the same frame.
		local bind = {}
		for name, id in byName do
			bind[name] = edit:GetBoneCFrame(id).Position
		end
		local scale = math.abs(bind.leg_bl.Y - bind.root.Y) / 4.319
		local skull = bind.head
		local beak = species == "flamingo"
		local faceDepth = if beak
			then 1.15
			elseif species == "rhino" then 2.4
			elseif species == "tortoise" then 2.6
			else 1.55
		local limbs = {}
		for _, d in { "fl", "fr", "bl", "br" } do
			local foot = bind["foot_" .. d]
			if foot then
				local cuff = edit:AddBone({
					Name = "Cuff_" .. d,
					ParentId = byName["foot_" .. d],
					Virtual = false,
					CFrame = C(foot),
				})
				limbs[d] = {
					cuff = cuff,
					paw = byName["foot_" .. d],
					pos = foot,
					lower = byName["lower_" .. d],
					top = bind["lower_" .. d],
				}
			end
		end
		for _, g in groups do
			local name = names[g.id] or ""
			local d = name:match("^lower_(..)$") or name:match("^foot_(..)$")
			if d and limbs[d] and g.hi.Y < limbs[d].pos.Y + 0.91 * scale and (g.hi - g.lo).Magnitude < 4.8 * scale then
				g.rigid = if g.lo.Y > limbs[d].pos.Y - 0.02 * scale then limbs[d].cuff else limbs[d].paw
			elseif
				name == "head"
				and g.max >= 0.49 * g.n
				and g.lo.Y > skull.Y - faceDepth * scale
				and g.hi.Z < skull.Z + 2.45 * scale
				and g.n < 8500
			then
				g.rigid = byName.head
			end
		end
		local function pin(v, id)
			edit:SetVertexBones(v, { id })
			edit:SetVertexBoneWeights(v, { 1 })
		end
		local function bias(v, target, alpha, list, w)
			if alpha > 0.995 then
				pin(v, target)
				return
			end
			local keys, values = { target }, { alpha }
			local total = alpha
			for i, id in list do
				local add = (1 - alpha) * w[i]
				if id == target then
					values[1] += add
					total += add
				elseif add > 0.004 and #keys < 4 then
					table.insert(keys, id)
					table.insert(values, add)
					total += add
				end
			end
			for j = 1, #values do
				values[j] /= total
			end
			edit:SetVertexBones(v, keys)
			edit:SetVertexBoneWeights(v, values)
		end
		local pinned, faces = 0, 0
		local shell = edit:GetBoneByName("spine")
		local line = edit:GetBoneCFrame(shell).Position.Y
		for index, v in vertices do
			if index % 5500 == 0 then
				task.wait()
				if not valid() then
					return
				end
			end
			local g = groups[root(v)]
			local list, w = vertexIds[v], weights[v]
			local name = names[g.id] or ""
			local anchor = nil
			if species == "tortoise" and pos[v].Y > line and (name == "body" or name == "spine" or name == "chest") then
				-- All shell scenery moves with the spine, including the upper rim.
				anchor = shell
			elseif
				g.n < 420
				and g.max > g.n * 0.71
				and (
					name == "head"
					or name:match("^foot_")
					or name == "tail4"
					or name == "chest"
					or name == "body"
					or name == "spine"
				)
			then
				anchor = g.id
			end
			if hurricaneSkin then
				local p = pos[v]
				local paw = if g.n == 366
					then "fl"
					elseif g.n == 372 then "fr"
					elseif g.n == 396 then (if p.X < 0 then "bl" else "br")
					else nil
				if paw and p.Y < -320 then
					anchor = byName["foot_" .. paw]
				elseif (g.n == 1755 or g.n == 348 or g.n == 354) and p.Y > 90 then
					anchor = byName.head
				elseif
					(g.n == 426 or g.n == 438 or g.n == 444 or g.n == 456 or g.n == 162 or g.n == 168 or g.n == 180)
					and p.Y < -275
				then
					local limb = (if p.Z < -300 then "f" else "b") .. (if p.X < 0 then "l" else "r")
					anchor = limbs[limb].cuff
				elseif g.n == 32424 then
					-- A continuous falloff across the wind crest prevents isolated spikes.
					local blend = ease((-p.Z - 110) / 405)
					edit:SetVertexBones(v, { byName.spine, byName.chest, byName.head })
					edit:SetVertexBoneWeights(v, { 0.72 * (1 - blend), 0.28 - 0.09 * blend, 0.81 * blend })
					changed += 1
					continue
				end
			end
			if g.rigid and not hurricaneSkin then
				anchor = g.rigid
			end
			local vpos = pos[v]
			if not anchor and vpos.Y < bind.root.Y + 1.95 * scale then
				local chosen, near = nil, math.huge
				for d, limb in limbs do
					local height = (vpos.Y - limb.pos.Y) / scale
					if height < 1.4 then
						local t = math.clamp(height * scale / math.max(0.01, limb.top.Y - limb.pos.Y), 0, 1)
						local axis = limb.pos:Lerp(limb.top, t)
						local dist = (vpos - axis).Magnitude / scale
						if dist < near then
							near = dist
							chosen = d
						end
					end
				end
				if
					chosen
					and near
						< (if hurricaneSkin
							then 1.68
							elseif species == "meerkat" then 2.1
							elseif species == "flamingo" then 0.86
							else 1.44)
				then
					local limb = limbs[chosen]
					local y = (vpos.Y - limb.pos.Y) / scale
					local pinHeight = if hurricaneSkin then 0.83 elseif species == "flamingo" then 0.2 else 0.38
					local amount = 1 - ease((y - pinHeight) / (if hurricaneSkin then 0.67 else 0.64))
					local related = false
					for j, id in list do
						if (id == limb.lower or id == limb.paw or id == byName["leg_" .. chosen]) and w[j] > 0.045 then
							related = true
						end
					end
					if amount > 0.005 and (related or hurricaneSkin and g.n == 1986) then
						bias(v, if hurricaneSkin then limb.cuff else limb.paw, amount, list, w)
						pinned += 1
						continue
					end
				end
			end
			if
				not anchor
				and not hurricaneSkin
				and vpos.Y > skull.Y - faceDepth * scale
				and vpos.Z < skull.Z + 1.5 * scale
			then
				local headShare = 0
				for j, id in list do
					if id == byName.head then
						headShare += w[j]
					end
				end
				local blend = ease((headShare - 0.28) / 0.52) * ease(((skull.Z - vpos.Z) / scale + 1.5) / 1.05)
				if blend > 0.01 then
					bias(v, byName.head, blend, list, w)
					faces += 1
					continue
				end
			end
			if anchor then
				edit:SetVertexBones(v, { anchor })
				edit:SetVertexBoneWeights(v, { 1 })
				rigid += 1
			elseif #list > 1 then
				local best = 1
				for j = 2, #list do
					if w[j] > w[best] then
						best = j
					end
				end
				local main = names[list[best]] or ""
				local keep, amount, total = {}, {}, 0
				for j, id in list do
					local other = names[id] or ""
					local far = (
						main == "head" and (other:match("^foot_") or other:match("^leg_") or other:match("^tail"))
					)
						or (main:match("^tail") and (other:match("^foot_") or other == "head"))
						or (
							main:match("^foot_")
							and (other == "head" or other:match("^tail") or other:match("^foot_") and other ~= main)
						)
					if j == best or (w[j] >= 0.035 and not far) then
						table.insert(keep, id)
						table.insert(amount, w[j])
						total += w[j]
					end
				end
				if #keep < #list and total > 0 and total < 0.9999 then
					for j = 1, #keep do
						amount[j] /= total
					end
					edit:SetVertexBones(v, keep)
					edit:SetVertexBoneWeights(v, amount)
					changed += 1
				end
			end
		end
		if not valid() then
			return
		end
		part = api:CreateMeshPartAsync(Content.fromObject(edit))
		if not valid() then
			return
		end
		local size, cf, tex = mesh.Size, mesh.CFrame, mesh.TextureID
		mesh:ApplyMesh(part)
		mesh.Size = size
		mesh.CFrame = cf
		mesh.TextureID = tex
		m:SetAttribute("ShinBlend", pinned)
		m:SetAttribute("FaceBlend", faces)
		m:SetAttribute("CleanWeights", changed)
		m:SetAttribute("RigidVertices", rigid)
	end)
	if part then
		part:Destroy()
	end
	if not ok or not valid() then
		if edit then
			edit:Destroy()
		end
		if not ok and valid() then
			m:SetAttribute("SkinFallback", true)
			warn("Preview weights", err)
		end
	elseif edit then
		m.Destroying:Once(function()
			edit:Destroy()
		end)
	end
end
return Creature
