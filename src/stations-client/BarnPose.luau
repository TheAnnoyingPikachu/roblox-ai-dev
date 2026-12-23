-- Lion motion study. Standalone preview only. No production dependencies beyond reading the portrait models and existing clips.
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local sin, cos, pi, rad = math.sin, math.cos, math.pi, math.rad
local tau = 2 * pi
local function smooth(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function bump(t, a, b, c)
	return smooth((t - a) / (b - a)) * (1 - smooth((t - b) / (c - b)))
end
local function rig(m)
	local bones = {}
	for _, b in m:GetDescendants() do
		if b:IsA("Bone") then
			local rest, up = b.CFrame, b.Parent
			while up:IsA("Bone") do
				rest = up.CFrame * rest
				up = up.Parent
			end
			local cf = m.PrimaryPart.CFrame:ToObjectSpace(up.CFrame) * rest
			bones[b.Name] = { p = cf.Position, b = b, r = cf.Rotation, inv = cf.Rotation:Inverse() }
		end
	end
	return bones
end
-- Independent control bones under the neutral root part, outside the weighted mesh.
local function controls(m, r)
	local base = Instance.new("Bone")
	base.Name = "Controls"
	base.Parent = m.PrimaryPart
	for _, n in
		{
			"body",
			"head",
			"chest",
			"tail",
			"foot_fl",
			"foot_fr",
			"foot_bl",
			"foot_br",
			"leg_fl",
			"leg_fr",
			"leg_bl",
			"leg_br",
		}
	do
		local b = Instance.new("Bone")
		b.Name = "Goal_" .. n
		b.CFrame = C(r[n].p)
		b.Parent = base
		r[n].goal = b
	end
end
local function align(a, b)
	local cross = a:Cross(b)
	if cross.Magnitude < 1e-6 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(cross.Unit, math.atan2(cross.Magnitude, a:Dot(b)))
end
local phases = { fl = 0, br = 0.25, fr = 0.5, bl = 0.75 }
local function pose(r, id, mode, t, len)
	local h = r.leg_fl.p.Y
	local function joint(name, x, y, z, p, parent)
		local j = r[name]
		parent = parent or CFrame.identity
		if not j then
			return parent
		end
		local requested = C(p or Vector3.zero) * A(rad(x), rad(y), rad(z))
		local move = requested
		if j.goal then
			j.goal.Transform = requested
			move = j.goal.Transform
		end
		j.b.Transform = j.inv * move * j.r
		return parent * C(j.p) * move * C(-j.p)
	end
	local u = math.clamp(t / len, 0, 1)
	local function hold(a, b, c, d)
		return smooth((u - a) / (b - a)) * smooth((d - u) / (d - c))
	end
	local fore = hold(0, 0.16, 0.84, 1)
	local rear = hold(0.075, 0.265, 0.77, 0.94)
	local settleHead = hold(0.17, 0.34, 0.72, 0.85)
	local drink = hold(0.055, 0.24, 0.78, 0.95)
	local sip = drink * (0.5 + 0.5 * cos((t - 1.35) * tau / 0.72))
	local rest = mode == "Rest"
	local drinking = mode == "Drink"
	local w = t * tau / 4.8
	local lift, travel, pitch, twist, bank, nod, look, swipe, other, curl, sway, air, fold, reach =
		0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
	local walking = mode == "Walk" or mode == "Run"
	local run = mode == "Run"
	local phase = t / len % 1
	local stride = if run then 44.9 / (4 * h) else 21.08 / (4 * h)
	local _power = mode == "Signature" or mode == "Ultimate"
	local side = if id == 2 or id == 4 then -1 else 1
	local tailTime = t * tau / 4.8
	if mode == "Idle" then
		local glance = bump(u, 0.12, 0.33, 0.67)
		lift = 0.014 * sin(w * 2)
		pitch = 0.85 * sin(w * 2 - 0.4)
		look = side * (21 * glance - 6 * bump(u, 0.68, 0.8, 0.98))
		nod = 2 * sin(2 * w - 0.8) + 3 * glance - 4 * bump(u, 0.46, 0.51, 0.58)
		bank = 1.2 * sin(w)
		sway = 0.02 * sin(w)
		tailTime = w
		curl = 18 * bump(u, 0.68, 0.78, 1)
	elseif
		mode == "Rest"
		or mode == "Groom"
		or mode == "Drink"
		or mode == "Stretch"
		or mode == "Sit"
		or mode == "Stalk"
	then
		local k = smooth(u * 5) * smooth((1 - u) * 5)
		local breathe = sin(w * 1.6)
		if mode == "Rest" then
			lift = -0.67 * rear + 0.012 * breathe * rear
			pitch = -16 * (fore - rear) - 1.8 * settleHead
			nod = -16 * fore - 12 * settleHead + 1.4 * breathe
			look = 14 * settleHead
			bank = 2 * settleHead
			twist = 2 * rear
			curl = 8 * rear
			tailTime = t * 0.74
		elseif mode == "Sit" or mode == "Groom" then
			lift = -0.58 * k
			pitch = 20 * k
			nod = -17 * k + 2 * breathe
			look = k * (if mode == "Sit" then 22 * sin(t * 1.45) else -28)
			if mode == "Groom" then
				nod -= k * (20 + 7 * sin(t * 8))
				swipe = k * 39
				reach = -10 * k
			end
		elseif mode == "Drink" then
			lift = -0.18 * fore - 0.036 * drink
			pitch = -12 * fore - 1.2 * sip
			nod = -43 * drink - 7 * sip
			look = 2 * sin(t * 2) * drink
			curl = 8 * fore
			travel = 0.075 * drink
		elseif mode == "Stretch" then
			pitch = -16 * k
			lift = -0.115 * k
			travel = -0.27 * k
			nod = 16 * k
			curl = 33 * k
			swipe = 36 * k
			other = 36 * k
		elseif mode == "Stalk" then
			walking = true
			phase = t / 1.35 % 1
			stride = 0.85
			lift = -0.27 * k
			pitch = -5 * k
			nod = 6 * k
			sway = 0.06 * sin(phase * tau)
			curl = -22 * k
		else
			lift = 0.03 * sin(t * 6) * k
			bank = 5 * sin(t * 5) * k
			look = 26 * k
			nod = k * (9 + 5 * sin(t * 6))
			swipe = k * 33
			curl = k * 29
			tailTime = t * 6
		end
	end
	local body = joint("body", pitch, twist, bank, V(sway, lift + air, -travel) * h)
	local spine = joint("spine", if run then -pitch * 0.65 else pitch * 0.18, -twist * 0.72, -bank * 0.22, nil, body)
	local chest = joint("chest", if run then -pitch * 0.4 else 0, -twist * 0.38, 0, nil, spine)
	joint(
		"neck1",
		nod * 0.38,
		look * 0.32,
		0,
		V(
			0,
			if drinking then -1.2 * drink - 0.45 * sip elseif rest then -1.31 * settleHead else 0,
			if rest then -0.24 * settleHead else 0
		)
	)
	joint(
		"head",
		nod * (if r.neck1 then 0.62 else 1),
		look * (if r.neck1 then 0.68 else 1),
		-bank * 0.43 + (if rest then 18 * settleHead else 0)
	)
	for suffix, offset in phases do
		local front = suffix:sub(1, 1) == "f"
		local left = suffix:sub(2) == "l"
		local paw = if front then (if left then swipe else other) else 0
		local z, y = 0, 0
		if walking then
			local ph = (phase + (if run then (if front then 0.04 else 0.52) + (if left then 0 else 0.12) else offset))
				% 1
			local stance = if run then 0.36 else 0.61
			if ph < stance then
				z = (ph - stance * 0.5) * stride
			else
				local k = (ph - stance) / (1 - stance)
				z = (0.5 - smooth(k)) * stance * stride
				y = (if run then 0.32 else 0.17) * sin(pi * k) ^ 2
			end
		end
		local hip = r["leg_" .. suffix].p
		local grip = if mode == "Rest"
				or mode == "Fall"
				or (not front and (mode == "Sit" or mode == "Groom"))
			then 0
			else 1
		if mode == "Sunfall" or mode == "Pounce" then
			grip = if walking then 1 else 1 - smooth(phase * 2)
		end
		if front then
			grip *= 1 - smooth(math.abs(paw) / 15)
		end
		local foot = r["foot_" .. suffix]
		local a, b = 0, 0
		if foot then
			local knee = r["lower_" .. suffix].p
			local parent = if front then chest else body
			local v = parent:PointToObjectSpace(foot.p + V(0, (y + air) * h, (z - travel * 0.78) * h)) - hip
			local top, low = knee - hip, foot.p - knee
			local function size(p)
				return math.sqrt(p.Y ^ 2 + p.Z ^ 2)
			end
			local function angle(p)
				return math.atan2(-p.Z, -p.Y)
			end
			local l1, l2 = size(top), size(low)
			local d = math.clamp(size(v), math.abs(l1 - l2) + 0.001, l1 + l2)
			local alpha = math.acos(math.clamp((d * d + l1 * l1 - l2 * l2) / (2 * d * l1), -1, 1))
			local beta = math.acos(math.clamp((d * d + l2 * l2 - l1 * l1) / (2 * d * l2), -1, 1))
			local bend = if front then -1 else 1
			a = math.deg(angle(v) + bend * alpha - angle(top))
			b = math.deg(angle(v) - bend * beta - angle(low)) - a
		else
			a = math.deg(math.asin(math.clamp(-z, -0.95, 0.95))) - pitch
		end
		if mode == "Rest" then
			local k = if front then fore else rear
			a = a * (1 - k) + k * (if front then 79 else 63)
			b = b * (1 - k) + k * (if front then -18 else 27)
		elseif (mode == "Sit" or mode == "Groom") and not front then
			local k = smooth(u * 5) * smooth((1 - u) * 5)
			a = a * (1 - k) + 48 * k
			b = b * (1 - k) + 38 * k
		elseif (mode == "Pounce" or mode == "Sunfall") and not front and not walking then
			a -= phase * 38
			b += phase * 15
		end
		if not front then
			a -= math.min(1, air * 2) * 38
			b += math.min(1, air * 2) * 12
		end
		a = a * (1 - fold) + fold * (if front then 54 else 39) + paw
		b = b * (1 - fold) - paw * 0.45
		local shoulder = V(0, 0, 0)
		joint(
			"leg_" .. suffix,
			a,
			if paw > 10 then reach else 0,
			if front then -reach * 0.45 else 0,
			if not foot then V(0, h * y, 0) else nil
		)
		joint("lower_" .. suffix, b, 0, 0)
		joint("foot_" .. suffix, -a - b - pitch + 18 * y + 20 * paw / 64, 0, 0)
		if grip > 0 then
			local parent = if front then chest else body
			local l, k, f = r["leg_" .. suffix], r["lower_" .. suffix], foot
			local goal = f.p + V(if drinking and front then (if left then -0.48 else 0.48) * fore else 0, y * h, z * h)
			f.goal.Transform = C(goal - f.p)
			local dest = f.goal.CFrame.Position + f.goal.Transform.Position
			local v1, v2 = k.p - hip, f.p - k.p
			local u1, u2 = v1.Magnitude, v2.Magnitude
			local aim = parent:PointToObjectSpace(dest) - hip
			shoulder = V(0, 0, math.clamp(aim.Z * 0.32, -0.49, 0.49))
			local reachVec = aim - shoulder
			local excess = math.max(0, reachVec.Magnitude - u1 - u2 + 0.035)
			shoulder += reachVec.Unit * math.min(excess, 0.45)
			l.goal.Transform = C(shoulder)
			local v = aim - l.goal.Transform.Position
			local dist = math.clamp(v.Magnitude, 0.05, u1 + u2 - 0.001)
			local dir = v.Unit
			local pole = V(if left then -0.17 else 0.17, 0, if front then 1 else -1)
			local along = (u1 * u1 - u2 * u2 + dist * dist) / (2 * dist)
			local hinge = dir * along
				+ (pole - dir * pole:Dot(dir)).Unit * math.sqrt(math.max(0, u1 * u1 - along * along))
			local upper = align(v1, hinge)
			local lower = align(v2, dir * dist - hinge)
			local sole = (parent.Rotation * lower):Inverse() * A(-y * 0.85, 0, 0)
			for bone, move in { [l] = C(shoulder) * upper, [k] = upper:Inverse() * lower, [f] = sole } do
				bone.b.Transform = bone.b.Transform:Lerp(bone.inv * move * bone.r, grip)
			end
		end
	end
	for j = 1, 4 do
		local q = tailTime - (j - 1) * 0.81
		if rest then
			q = 0.25 * q + 1.2 + 0.05 * sin(t * 3 - j)
		end
		joint(
			if j == 1 then "tail" else "tail" .. j,
			-curl * (if j == 1 then 0.68 else 0.15) + 4 * sin(q),
			(if j == 1 then 13 else 7) * sin(q) + twist * 0.4,
			0
		)
	end
end

local cache = setmetatable({}, { __mode = "k" })
return function(m, elapsed)
	local state = m:GetAttribute("BarnActivity")
	if not state or state == "Roam" then
		return false
	end
	local j = cache[m]
	if not j then
		j = rig(m)
		if not (j.body and j.head and j.leg_fl and j.leg_br) then
			return false
		end
		if m:GetAttribute("Asset") == "creature_lion_sun_forge" then
			if not (j.tail4 and j.foot_fl and j.foot_fr and j.foot_bl and j.foot_br and j.chest) then
				return false
			end
			controls(m, j)
		end
		cache[m] = j
	end
	for _, v in j do
		if type(v) == "table" and v.b then
			v.b.Transform = CFrame.identity
		end
	end
	local t = math.max(0, elapsed)
	local rise = smooth(t / 0.75)
	local h = math.max(0.5, j.leg_fl.p.Y)
	if j.head.goal then
		local mode = ({ Rest = "Rest", Drink = "Drink" })[state] or "Idle"
		local length = ({ Rest = 9, Drink = 5 })[state] or 4.8
		pose(j, 1, mode, math.min(t, length), length)
		return true
	end
	local function move(name, x, y, z, lift)
		local b = j[name]
		if b then
			b.b.Transform = b.inv * C(0, lift or 0, 0) * A(rad(x), rad(y), rad(z)) * b.r
		end
	end
	local breath = sin(t * 2)
	local nod, look, tilt, drop = 2 * breath, 13 * sin(1.35 * t), 0, 0
	if state == "Drink" then
		local k = rise * (if state == "Drink" then smooth((5 - t) / 0.75) else 1)
		nod = -k * (26 + 5 * sin(t * 6))
		tilt = -6 * k
		drop = 0.07 * k
		look = 4 * sin(2 * t)
	elseif state == "Rest" then
		local k = rise * smooth((9 - t) / 1.1)
		nod = -12 * k + breath
		look = 8 * k
		drop = 0.08 * k
	end
	move("body", tilt, 0, 0, h * (0.009 * breath - drop))
	move("head", nod, look, 2 * breath)
	move("neck1", nod * 0.32, look * 0.2, 0)
	move("tail", 0, 9 * sin(t * 3), 0)
	move("tail2", 0, 7 * sin(t * 3 - 0.7), 0)
	for _, leg in { "fl", "fr", "bl", "br" } do
		move("leg_" .. leg, -tilt, 0, 0, h * drop)
		move("lower_" .. leg, 0, 0, 0)
		move("foot_" .. leg, 0, 0, 0)
	end
	return true
end
