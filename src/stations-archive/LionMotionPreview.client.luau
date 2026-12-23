if not game:GetService("RunService"):IsStudio() then
	return
end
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
local phases = { fl = 0, br = 0.25, fr = 0.5, bl = 0.75 }
local function pose(r, id, mode, t, len)
	local h = r.leg_fl.p.Y
	local function joint(name, x, y, z, p, parent)
		local j = r[name]
		parent = parent or CFrame.identity
		if not j then
			return parent
		end
		local move = C(p or Vector3.zero) * A(rad(x), rad(y), rad(z))
		j.b.Transform = j.inv * move * j.r
		return parent * C(j.p) * move * C(-j.p)
	end
	local u = math.clamp(t / len, 0, 1)
	local w = t * tau / 4.8
	local lift, travel, pitch, twist, bank, nod, look, swipe, other, curl, sway, air, fold, reach =
		0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
	local walking = mode == "Walk" or mode == "Run"
	local run = mode == "Run"
	local phase = t / len % 1
	local stride = if run then 2.6 else 1.22
	local power = mode == "Signature" or mode == "Ultimate"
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
	elseif walking then
		local q = phase * tau
		lift = if run then -0.04 - 0.105 * cos(q - 1.2) else -0.036 - 0.035 * cos(2 * q - 0.7)
		pitch = if run then 6 * sin(q - 0.4) else 1.55 * sin(2 * q + 0.7)
		twist = if run then 0 else 2.4 * sin(q)
		bank = if run then 1.4 * sin(q) else 2.5 * cos(q)
		sway = 0.042 * cos(q)
		nod = -pitch * 0.84 + (if run then -8 else -3)
		tailTime = q
		curl = if run then 16 else 4
	elseif mode == "Hit" then
		local f = bump(u, 0, 0.21, 1)
		travel = -0.18 * f
		lift = -0.115 * f
		pitch = 6 * f
		bank = -6 * f
		nod = 12 * f - 7 * bump(u, 0.2, 0.52, 0.94)
		look = -17 * f
		curl = -26 * f
	elseif mode == "Fall" then
		local sink = smooth((u - 0.18) / 0.48)
		local roll = smooth((u - 0.35) / 0.45)
		lift = -0.56 * sink + 0.045 * bump(u, 0.68, 0.75, 0.86)
		pitch = 6 * bump(u, 0, 0.13, 0.38) - 9 * bump(u, 0.14, 0.35, 0.62)
		bank = -74 * roll
		sway = 0.46 * roll
		fold = sink
		nod = -15 * sink
		look = 19 * roll
		curl = -17 * sink
	elseif mode == "Victory" or mode == "Magic" then
		local victory = mode == "Victory"
		local gather = bump(u, 0, 0.16, 0.34)
		local roar = bump(u, 0.14, 0.35, 0.94)
		local crest = bump(u, 0.2, 0.39, 0.8)
		pitch = -7 * gather + (if victory then 19 else 11) * roar
		lift = -0.16 * gather + 0.055 * crest
		nod = 17 * roar + 2 * sin(12 * pi * u) * crest
		look = side * roar * 12 * sin(2 * pi * u)
		swipe = roar * (if victory then 40 else 19)
		other = crest * (if victory then 31 else 8)
		curl = 26 * roar
		travel = -0.14 * roar + 0.08 * bump(u, 0.7, 0.84, 1)
	else
		local function strike(v, dir, amp, leap)
			local load = bump(v, 0, 0.22, 0.41)
			local go = bump(v, 0.22, 0.46, 0.9)
			local flight = bump(v, 0.24, 0.41, 0.56)
			local land = bump(v, 0.44, 0.57, 0.83)
			local rake = bump(v, 0.18, 0.39, 0.56)
			local follow = bump(v, 0.39, 0.53, 0.8)
			lift += amp * (-0.175 * load + 0.07 * go - 0.16 * land)
			air += flight * leap
			travel += amp * (-0.18 * load + 0.51 * go)
			pitch += -6 * load + 8 * flight - 6 * land
			twist += dir * (-7 * load + 9 * go - 5 * follow)
			bank += dir * (-5 * load + 5 * follow)
			nod += 5 * load - 13 * follow + 4 * land
			look += dir * (13 * load - 14 * follow)
			local paw = 79 * rake - 10 * follow
			local support = if leap > 0.2 then 68 * rake else 9 * flight
			swipe += if dir > 0 then paw else support
			other += if dir > 0 then support else paw
			reach += dir * (15 * rake - 21 * follow)
			curl += 22 * load - 17 * go
		end
		if not power then
			strike(u, side, 1, 0.085)
		elseif mode == "Ultimate" then
			local charge = bump(u, 0, 0.14, 0.29)
			pitch += 12 * charge
			nod += 16 * charge
			curl += 25 * charge
			for n = 0, 2 do
				strike(
					(u - 0.2 - n * 0.2) / 0.2,
					if n == 1 then -side else side,
					1,
					if n == 2 then (if id == 1 then 0.58 else 0.37) else 0.15
				)
			end
			local accent = bump(u, 0.72, 0.8, 0.96)
			if id == 2 then
				look -= accent * 26
				bank += accent * 7
			elseif id == 3 then
				pitch -= accent * 7
				travel += accent * 0.3
			elseif id == 4 then
				swipe += accent * 25
			elseif id == 5 then
				nod += accent * 12
				lift -= accent * 0.14
			end
			local finish = bump(u, 0.76, 0.85, 1)
			nod += 16 * finish
			pitch += 6 * finish
		elseif id == 1 or id == 5 then
			strike(u, side, 1.45, if id == 1 then 0.67 else 0.34)
		elseif id == 3 then
			strike(u * 2, 1, 0.84, 0.12)
			strike(u * 2 - 1, -1, 1.12, 0.28)
		else
			strike((u - 0.04) / 0.66, side, 1, 0.18)
			strike((u - 0.48) / 0.52, -side, 0.85, 0.12)
		end
	end
	local body = joint("body", pitch, twist, bank, V(sway, lift + air, -travel) * h)
	local spine = joint("spine", if run then -pitch * 0.65 else pitch * 0.18, -twist * 0.72, -bank * 0.22, nil, body)
	local chest = joint("chest", if run then -pitch * 0.4 else 0, -twist * 0.38, 0, nil, spine)
	joint("neck1", nod * 0.38, look * 0.32, 0)
	joint("head", nod * (if r.neck1 then 0.62 else 1), look * (if r.neck1 then 0.68 else 1), -bank * 0.43)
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
		if not front then
			a -= math.min(1, air * 2) * 38
			b += math.min(1, air * 2) * 12
		end
		a = a * (1 - fold) + fold * (if front then 54 else 39) + paw
		b = b * (1 - fold) - paw * 0.45
		joint(
			"leg_" .. suffix,
			a,
			if paw > 10 then reach else 0,
			if front then -reach * 0.45 else 0,
			if not foot then V(0, h * y, 0) else nil
		)
		joint("lower_" .. suffix, b, 0, 0)
		joint("foot_" .. suffix, -a - b - pitch + 18 * y + 20 * paw / 64, 0, 0)
	end
	for j = 1, 4 do
		local q = tailTime - (j - 1) * 0.61
		joint(
			if j == 1 then "tail" else "tail" .. j,
			-curl * (if j == 1 then 0.68 else 0.15) + 3 * sin(q),
			(if j == 1 then 13 else 7) * sin(q) + twist * 0.4,
			0
		)
	end
end
local player = game.Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local clipsModule = player:WaitForChild("PlayerScripts"):WaitForChild("StationsClient", 20):WaitForChild("Clips")
local Clips = require(clipsModule)
local moves = require(game.ReplicatedStorage.Shared.AnimalMoves)
local function sahara(p, stage, t, len)
	local key = "creature_lion_sahara_forge"
	local base = moves.IDLES[key](t)
	local a, b, k = base, base, 0
	if stage == 2 or stage == 3 then
		local q = t * tau / len
		local n = 27 * sin(q)
		a = {
			leg_fl = { n },
			leg_br = { n },
			leg_fr = { -n },
			leg_bl = { -n },
			body = { 1.5 * sin(2 * q), 0, 2 * sin(q), 0, 0.07 * math.abs(sin(q)) },
			head = { 3 * sin(2 * q + 0.6), 3 * sin(q) },
			tail = { 0, 16 * sin(q) },
		}
		b = a
	elseif (stage == 4 or stage == 5) and t < len then
		local frames = if stage == 4 then moves.ATTACKS[key] else moves.POWERS[key]
		for j = 2, #frames do
			if frames[j][1] >= t then
				local prev, nextFrame = frames[j - 1], frames[j]
				a, b = prev[2], nextFrame[2]
				k = smooth((t - prev[1]) / (nextFrame[1] - prev[1]))
				break
			end
		end
	end
	for name, j in p.r do
		local first, last = a[name] or {}, b[name] or {}
		local v = {}
		for n = 1, 6 do
			v[n] = (first[n] or 0) * (1 - k) + (last[n] or 0) * k
		end
		j.b.Transform = j.inv * C(V(v[4], v[5], v[6]) * p.h / 1.45) * A(rad(v[1]), rad(v[2]), rad(v[3])) * j.r
	end
end
local portraits = game.ReplicatedStorage:WaitForChild("Portraits", 30)
local old = pg:FindFirstChild("LionMotionStudy")
if old then
	old:Destroy()
end
local function make(kind, parent, props)
	local o = Instance.new(kind)
	for k, v in props do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local rgb = Color3.fromRGB
local gold, white, ink, slate = rgb(255, 196, 91), rgb(238, 243, 251), rgb(12, 18, 29), rgb(36, 48, 67)
local gui = make(
	"ScreenGui",
	pg,
	{ Name = "LionMotionStudy", DisplayOrder = 9999, ResetOnSpawn = false, IgnoreGuiInset = true }
)
local function box(kind, parent, x, y, w, h, col)
	return make(
		kind,
		parent,
		{ Position = UDim2.fromScale(x, y), Size = UDim2.fromScale(w, h), BackgroundColor3 = col, BorderSizePixel = 0 }
	)
end
local bg = box("Frame", gui, 0, 0, 1, 1, ink)
local function label(parent, s, x, y, w, h, color, button)
	local l = box(if button then "TextButton" else "TextLabel", parent, x, y, w, h, slate)
	l.BackgroundTransparency = if button then 0 else 1
	l.TextColor3 = color
	l.Text = s
	l.Font = Enum.Font.GothamBold
	l.TextScaled = true
	make("UITextSizeConstraint", l, { MaxTextSize = if button then 16 else 21 })
	if button then
		make("UICorner", l, { CornerRadius = UDim.new(0, 9) })
	end
	return l
end
local function btn(s, x, y, w, cb)
	local b = label(bg, s, x, y, w, 0.054, white, true)
	b.Activated:Connect(cb)
	return b
end
local names = { "Sun Lion", "Moon Lion", "Shadow Lion", "Lion", "Sahara Guardian" }
local tags = { "_sun", "_moon", "_shadow", "", "_sahara" }
local stages = { "Idle", "Walk", "Run", "Attack", "Magic", "Hit", "Fall", "Victory", "Signature", "Ultimate" }
local keys = { "idle", "walk", "run", "attack", "magic", "hit", "die", "win" }
local lengths = { 4.8, 0.85, 0.56, 0.95, 1.6, 0.4, 1.2, 1.6, 2, 6 }
local specials = { "pounce", "moonclaw", "nightfang", "clawrush" }
local ultimates = { "sunfall", "eclipse", "shadowpride", "maul" }
local id, stage, rate, clock, playing, auto, view = 1, 9, 1, 0, true, true, 1
local variants, buttons, panels = {}, {}, {}
local _title = label(bg, "LION   /   MOTION STUDY", 0.075, 0.023, 0.206, 0.052, gold)
local info = label(bg, "", 0.13, 0.704, 0.74, 0.042, white)
local bar = box("Frame", bg, 0.035, 0.675, 0.93, 0.006, slate)
local fill = box("Frame", bar, 0, 0, 0, 1, gold)
local function highlight(b, on)
	b.BackgroundColor3 = if on then gold else slate
	b.TextColor3 = if on then ink else white
end
for i = 1, 2 do
	local viewport = box("ViewportFrame", bg, 0.025 + (i - 1) * 0.48, 0.123, 0.47, 0.525, rgb(26, 37, 54))
	make("UICorner", viewport, { CornerRadius = UDim.new(0, 15) })
	viewport.Ambient = rgb(172, 177, 192)
	viewport.LightColor = rgb(255, 238, 210)
	viewport.LightDirection = V(-0.45, -1, 0.35)
	local world = make("WorldModel", viewport, {})
	local cam = make("Camera", viewport, { FieldOfView = 34 })
	viewport.CurrentCamera = cam
	local header = label(
		bg,
		if i == 1 then "ORIGINAL" else "NEW   /   CODEX",
		0.038 + (i - 1) * 0.48,
		0.143,
		0.145,
		0.04,
		if i == 1 then white else gold
	)
	panels[i] = { world = world, cam = cam, header = header, viewport = viewport }
end
local function selectStage(n)
	stage = n
	clock = 0
	for i, b in buttons do
		highlight(b, i == n)
	end
end
local function spawnPair()
	for i, b in variants do
		highlight(b, i == id)
	end
	local asset = "creature_lion" .. tags[id] .. "_forge"
	local src = portraits:FindFirstChild(asset)
	for _i, p in panels do
		p.world:ClearAllChildren()
		p.model = nil
		if not src then
			continue
		end
		local m = src:Clone()
		m:SetAttribute("Asset", asset)
		for _, v in m:GetDescendants() do
			if v:IsA("BasePart") then
				v.Anchored = true
			end
		end
		m:PivotTo(C())
		m.Parent = p.world
		p.model = m
		p.r = rig(m)
		p.h = p.r.leg_fl.p.Y
		local h = p.h
		local scale = h / 1.45
		m:SetAttribute("Scale", scale)
		local _disk = make("Part", p.world, {
			Shape = Enum.PartType.Cylinder,
			Anchored = true,
			Size = V(0.09 * h, 5.6 * h, 5.6 * h),
			CFrame = C(0, -0.045 * h, 0) * A(0, 0, pi / 2),
			Color = rgb(63, 81, 103),
			Material = Enum.Material.SmoothPlastic,
		})
		make("Part", p.world, {
			Shape = Enum.PartType.Cylinder,
			Anchored = true,
			Size = V(0.13 * h, 5.56 * h, 5.56 * h),
			CFrame = C(0, -0.063 * h, 0) * A(0, 0, pi / 2),
			Color = rgb(46, 61, 80),
		})
	end
	panels[1].header.Text = if id == 5 then "REST POSE" else "ORIGINAL"
	clock = 0
end
for i, name in names do
	variants[i] = btn(name, 0.295 + (i - 1) * 0.119, 0.022, 0.112, function()
		id = i
		spawnPair()
	end)
end
btn("Close", 0.898, 0.022, 0.075, function()
	gui:Destroy()
end)
for i, n in stages do
	buttons[i] = btn(n, 0.025 + (i - 1) * 0.0955, 0.776, 0.089, function()
		auto = false
		playing = true
		selectStage(i)
	end)
end
local pause, cycle, speed, angle
pause = btn("Pause", 0.094, 0.882, 0.14, function()
	playing = not playing
end)
cycle = btn("Auto", 0.246, 0.882, 0.14, function()
	auto = not auto
end)
speed = btn("1x", 0.398, 0.882, 0.14, function()
	rate = if rate == 1 then 0.5 elseif rate == 0.5 then 0.25 else 1
end)
angle = btn("View", 0.55, 0.882, 0.185, function()
	view = view % 4 + 1
end)
btn("Replay", 0.747, 0.882, 0.155, function()
	clock = 0
	playing = true
end)
selectStage(stage)
spawnPair()
local views = { "Three-quarter", "Side", "Front", "Orbit" }
local scrub = box("TextButton", bg, 0.035, 0.659, 0.93, 0.04, ink)
scrub.Text = ""
scrub.BackgroundTransparency = 1
scrub.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		playing = false
		clock = math.clamp((input.Position.X - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 0.9999) * lengths[stage]
	end
end)
local connection
connection = game:GetService("RunService").RenderStepped:Connect(function(dt)
	if not gui.Parent then
		connection:Disconnect()
		return
	end
	if not panels[1].model then
		info.Text = "Loading " .. names[id] .. "…"
		if portraits:FindFirstChild("creature_lion" .. tags[id] .. "_forge") then
			spawnPair()
		end
		return
	end
	pause.Text = if playing then "Pause" else "Play"
	cycle.Text = if auto then "Auto on" else "Loop"
	speed.Text = tostring(rate) .. "x speed"
	angle.Text = views[view]
	highlight(cycle, auto)
	if playing then
		clock += math.min(0.12, dt) * rate
	end
	local len = lengths[stage]
	local loop = stage <= 3
	local dur = len + (if loop then 0 elseif stage == 7 then 0.95 else 0.43)
	local repeats = if dur < 1.1 then 5 elseif dur < 2.1 then 3 else 1
	if clock >= dur * repeats then
		if auto then
			selectStage(stage % #stages + 1)
			return
		end
		clock = clock % dur
	end
	local t = clock % dur
	local key = keys[stage] or (if stage == 9 then specials[id] else ultimates[id])
	fill.Size = UDim2.fromScale(math.min(1, t / len), 1)
	info.Text = names[id]
		.. "     /     "
		.. stages[stage]
		.. "     •     "
		.. string.format("%.2f s", len)
		.. (if id == 5 then "     •     Procedural reference" elseif stage >= 9 then "     •     " .. key else "")
	for i, p in panels do
		local m, h = p.model, p.h
		local theta = if view == 1 then 1.03 elseif view == 2 then pi / 2 elseif view == 3 then 0 else os.clock() * 0.52
		local aim = V(
			0,
			if stage >= 9 then 1.33 elseif stage == 8 then 1.16 else 0.93,
			if id == 5 then -0.85 elseif stage >= 9 then -0.67 else -0.23
		) * h
		local distance = math.max(
			5.75,
			8.2 / math.max(0.2, p.viewport.AbsoluteSize.X / math.max(p.viewport.AbsoluteSize.Y, 1))
		) * (if id == 5 then 1.79 elseif stage >= 9 or stage == 8 then 1.22 else 1)
		p.cam.CFrame = CFrame.lookAt(aim + V(sin(theta), 0.19, -cos(theta)) * h * distance, aim)
		if i == 2 then
			if t >= len and stage ~= 7 then
				pose(p.r, id, "Idle", t - len, 4.8)
			else
				pose(p.r, id, stages[stage], math.min(t, len), len)
			end
		elseif id == 5 then
			p.header.Text = if stage <= 5 then "REFERENCE" else "IDLE REF"
			sahara(p, stage, t, len)
		elseif key then
			if stage == 2 or stage == 3 then
				local data = require(clipsModule[m.Name])
				m:SetAttribute("Stride", data.clips.walk.stride / (len * 2.63 * m:GetAttribute("Scale")))
			end
			Clips.pose(m, key, t, t)
		end
	end
end)
gui.Destroying:Connect(function()
	connection:Disconnect()
end)
