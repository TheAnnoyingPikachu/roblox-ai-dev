-- Sun Lion preview. Reconstruct the skin's bind frames under an independent control hierarchy.
local Lion = {}
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local sin, cos, pi, rad = math.sin, math.cos, math.pi, math.rad
local ids = { "fl", "fr", "bl", "br" }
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
function Lion.build(m)
	local mesh = m:FindFirstChildWhichIsA("MeshPart", true)
	local base = m.PrimaryPart.CFrame
	local rest, nodes, named, world = {}, {}, {}, {}
	for _, b in mesh:GetDescendants() do
		if b:IsA("Bone") then
			rest[b.Name] = base:ToObjectSpace(b.WorldCFrame)
		end
	end
	mesh.root:Destroy()
	local function make(n, parent, source)
		local cf = rest[n] or C(rest[source].Position)
		rest[n] = cf
		local b = Instance.new("Bone")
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
	make("Gaze", "neck1", "head")
	make("head", "Gaze")
	make("TailFan", "body", "tail")
	make("tail", "TailFan")
	for i = 2, 4 do
		make("tail" .. i, if i == 2 then "tail" else "tail" .. (i - 1))
	end
	for i, d in ids do
		make("Socket_" .. d, if i <= 2 then "chest" else "body", "leg_" .. d)
		make("leg_" .. d, "Socket_" .. d)
		make("Hinge_" .. d, "leg_" .. d, "lower_" .. d)
		make("lower_" .. d, "Hinge_" .. d)
		make("Pad_" .. d, "lower_" .. d, "foot_" .. d)
		make("foot_" .. d, "Pad_" .. d)
	end
	local function set(n, cf)
		local b = nodes[n]
		local parent = b.Parent.Name
		local p = world[parent] or rest[parent]
		b.Transform = (p * b.CFrame):ToObjectSpace(cf)
		world[n] = cf
	end
	local function drive(control, bone, pos, r)
		local cf = C(pos) * r
		set(control, cf)
		world[bone] = cf * rest[bone].Rotation
	end
	local function pos(n)
		return rest[n].Position
	end
	local function leg(d, start, goal, pitch, front)
		local a, b, c = "leg_" .. d, "lower_" .. d, "foot_" .. d
		local upper, lower = pos(b) - pos(a), pos(c) - pos(b)
		local line = goal - start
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
		drive("Pad_" .. d, c, goal, rot(pitch, 0, 0))
	end
	return function(key, t)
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
		local reach, lift, fold, spread, tail, lash = 0, 0, 0, 0, 0, 0
		local swipe, flinch, slump, stretch, step = 0, 0, 0, 0, 0
		if key == "walk" then
			step = t * 1.125
			q = step * 2 * pi
			hx = 0.16 * sin(q)
			cx = -0.16 * sin(q - 0.65)
			hy = -0.28 + 0.11 * cos(2 * q - 0.5)
			cy = -0.32 + 0.12 * cos(2 * q + 0.65)
			pitch = 2.4 * sin(2 * q - 0.8) - 4
			yaw = 2 * sin(q)
			bank = 2 * cos(q)
			tail = 8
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
			cy -= 2.63 * front
			hy -= 2.63 * rear
			hz += 0.44 * rear
			cz += 0.35 * front
			fold = rear
			stretch = front
			spread = 0.18 * front
			pitch -= 23 * slump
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
		elseif key == "hit" then
			flinch = beat(0, 0.1, 0.15, 0.54)
			cz += 0.78 * flinch
			hz += 0.35 * flinch
			cy -= 0.46 * flinch
			pitch += 16 * flinch
			yaw -= 19 * flinch
			lash = flinch
		elseif key == "attack" then
			local wind = beat(0.01, 0.23, 0.24, 0.43)
			swipe = beat(0.2, 0.43, 0.49, 0.86)
			cx = 0.4 * wind - 0.38 * swipe
			cz = 0.45 * wind - 0.8 * swipe
			cy -= 0.4 * wind + 0.2 * swipe
			yaw = 16 * wind - 18 * swipe
			bank = -yaw * 0.58
			lash = swipe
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
			local wind = beat(0, take * 0.8, take * 0.84, take + 0.1)
			local air = beat(take - 0.09, take + 0.13, hit - 0.12, hit + 0.07)
			local land = beat(hit - 0.11, hit + 0.07, hit + 0.12, back - 0.05)
			local retreat = beat(back - 0.1, back + 0.1, home - 0.08, home + 0.08)
			local settle = beat(home - 0.08, home + 0.05, home + 0.08, home + 0.28)
			cy += -0.94 * wind + 0.47 * air - 1.18 * land + 0.48 * retreat - 0.36 * settle
			hy += -0.78 * wind + 0.12 * air - 0.62 * land - 0.4 * settle
			hz += 0.55 * wind
			cz += 0.6 * wind - 0.48 * land
			reach = air * (if big then 2.36 else 1.76) + 0.73 * land
			lift = air * 1.46 + retreat * 1.1
			fold = air * 0.44 + retreat * 0.27
			pitch += -9 * wind + 11 * air - 13 * land
			tail = wind * 19 - air * 12
			lash = land
		end
		local pelvis = V(hx, hy, hz)
		local chest = V(cx, cy, cz)
		local slope = math.deg(math.atan2(cy - hy, 4.7))
		drive("Pelvis", "body", pos("body") + pelvis, rot(slope * 0.32, 0, -hx * 9))
		drive(
			"Waist",
			"spine",
			pos("spine") + pelvis:Lerp(chest, 0.5) + V(0, 0.05 * breath, 0),
			rot(slope * 0.78, (hx - cx) * 8, bank * 0.13)
		)
		drive("Withers", "chest", pos("chest") + chest, rot(slope * 0.6, yaw * 0.16, bank * 0.3))
		local throat = pos("neck1") + chest + V(-yaw * 0.009, pitch * 0.022, 0)
		drive("Throat", "neck1", throat, rot(pitch * 0.62, yaw * 0.52, bank * 0.48))
		local skull = throat + rot(pitch * 0.74, yaw * 0.6, 0):VectorToWorldSpace(pos("head") - pos("neck1"))
		drive("Gaze", "head", skull, rot(pitch, yaw, bank))
		for i, d in ids do
			local front = i <= 2
			local side = if i % 2 == 1 then -1 else 1
			local foot = pos("foot_" .. d)
			local hip = pos("leg_" .. d) + (if front then chest else pelvis)
			local x, y, z, tilt = 0, 0, 0, 0
			if key == "walk" then
				local phase = (step + ({ 0, 0.5, 0.24, 0.74 })[i]) % 1
				local u = math.clamp((phase - 0.62) / 0.38, 0, 1)
				local arc = sin(pi * u) ^ 2
				z = if phase < 0.62 then (phase / 0.62 - 0.5) * 2.72 else (0.5 - ease(u)) * 2.72
				y = arc * (if front then 0.58 else 0.49)
				tilt = -22 * sin(pi * 2 * u) * arc
				hip += V(0, 0.14 * arc, -0.28 * cos(phase * 2 * pi + 0.98))
				x = 0.105 * arc
			elseif front then
				z = -2.4 * stretch - reach
				y = lift
				tilt = lift * 8
				x = spread
				if i == 2 then
					y += swipe * 1.46
					z -= swipe * 1.86
					x += swipe * (1.4 - 2.2 * ramp(0.29, 0.55))
					tilt -= swipe * 25
				end
			else
				x = 0.63 * fold
				z = -0.96 * fold + reach * 0.83
				y = lift * 0.48
				tilt = -lift * 12
			end
			leg(d, hip, foot + V(side * x, y, z), tilt, front)
		end
		local p = pos("tail") + pelvis
		for j, n in { "tail", "tail2", "tail3", "tail4" } do
			local r = rot(
				-tail - 5 * sin(q - j * 0.41) - slump * 3,
				(10 + 6 * j) * sin(q - j * 0.65) + lash * 26 + fold * 17 * j,
				0
			)
			if j == 1 then
				drive("TailFan", n, p, r)
			else
				set(n, C(p) * r * rest[n].Rotation)
			end
			if j < 4 then
				p += r:VectorToWorldSpace(pos("tail" .. (j + 1)) - pos(n))
			end
		end
		return named
	end
end
return Lion
