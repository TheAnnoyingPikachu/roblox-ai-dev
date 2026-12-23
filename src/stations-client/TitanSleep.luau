-- Sleep cycles in creature-root coordinates. Only used by the den's sleep state.
local Sleep = {}
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local rigs = setmetatable({}, { __mode = "k" })
-- period, rest depth in leg lengths, head pitch, yaw, cheek tilt, trunk curl, tail sweep
local styles = {
	creature_elephant_forge = { 5.6, 0.64, 30, 11, -6, 34, 19 },
	creature_elephant_war_forge = { 6.4, 0.54, 38, -8, 4, 53, 10 },
	creature_elephant_frost_forge = { 7.8, 0.54, 43, 6, -4, 18, 7 },
	creature_elephant_dino_forge = { 4.9, 0.65, 22, -14, 8, 11, 14 },
	creature_elephant_sahara_forge = { 8.6, 0.66, 31, 12, -7, 0, 18 },
}
local function bind(model, root)
	local r = {}
	for _, b in model:GetDescendants() do
		if b:IsA("Bone") then
			local rest, up = b.CFrame, b.Parent
			while up and up:IsA("Bone") do
				rest = up.CFrame * rest
				up = up.Parent
			end
			if up and up:IsA("BasePart") then
				local frame = root.CFrame:ToObjectSpace(up.CFrame) * rest
				r[b.Name] = { bone = b, turn = frame.Rotation, back = frame.Rotation:Inverse(), pos = frame.Position }
			end
		end
	end
	if not (r.body and r.head and r.leg_fl and r.leg_fr and r.leg_bl and r.leg_br) then
		return
	end
	return r
end
local function pulse(u, center, width)
	local delta = math.abs((u - center + 0.5) % 1 - 0.5)
	return if delta >= width then 0 else (0.5 + 0.5 * cos(pi * delta / width)) ^ 2
end
function Sleep.pose(model, t)
	local asset = model:GetAttribute("Asset")
	local style = styles[asset]
	local root = model.PrimaryPart
	if not style or not root then
		return false
	end
	local r = rigs[model]
	if not r or not r.body.bone:IsDescendantOf(model) then
		r = bind(model, root)
		if not r then
			return false
		end
		if
			style[6] == 0
			or (
				r.trunk4
				and r.foot_br
				and r.foot_fr
				and r.foot_bl
				and r.foot_fl
				and r.tail4
				and (
					asset ~= "creature_elephant_forge" and asset ~= "creature_elephant_war_forge"
					or (r.ear_l and r.ear_r)
				)
			)
		then
			rigs[model] = r
		end
	end
	local function set(name, x, y, z, dy)
		local j = r[name]
		if j then
			j.bone.Transform = j.back * CFrame.new(0, dy or 0, 0) * CFrame.Angles(rad(x), rad(y), rad(z)) * j.turn
		end
	end
	local h = r.leg_fl.pos.Y
	local angle = 2 * pi * (t / style[1] % 4)
	local u = angle / (8 * pi)
	local breath = sin(angle - 0.28 * cos(angle))
	local sigh = pulse(u, 0.81, 0.108)
	local flick = pulse(u, 0.36, 0.032) - 0.46 * pulse(u, 0.397, 0.03)
	local dream = pulse(u, 0.57, 0.023) + 0.65 * pulse(u, 0.615, 0.02)
	local dino = asset == "creature_elephant_dino_forge"
	local frost = asset == "creature_elephant_frost_forge"
	local war = asset == "creature_elephant_war_forge"
	local depth = style[2] * h
	local rise = h * (0.014 * breath + 0.035 * sigh)
	set("root", 0, 0, 0)
	set("body", 0, 0, 0, rise - depth)
	set("spine", 0.55 * breath + 0.8 * sigh, 0, 0)
	set("chest", 0.5 * sin(angle - 0.35), 0, 0.38 * breath)
	for _, suffix in { "fl", "fr", "bl", "br" } do
		local side = if suffix:sub(2) == "l" then -1 else 1
		local front = suffix:sub(1, 1) == "f"
		local hip = r["leg_" .. suffix].pos
		local foot = r["foot_" .. suffix]
		local bend = if front then -18 else 21
		local pitch = if front then 82 else 75
		if foot and r["lower_" .. suffix] then
			-- Fold at the knee, then rotate the whole leg until the ankle rests just above the floor.
			local knee = r["lower_" .. suffix].pos
			local v = knee - hip + CFrame.Angles(rad(bend), 0, 0) * (foot.pos - knee)
			local drop = math.clamp((hip.Y - depth - foot.pos.Y - 0.045 * h) / math.sqrt(v.Y ^ 2 + v.Z ^ 2), 0, 1)
			pitch = math.deg(math.acos(drop) + math.atan2(v.Z, -v.Y))
		end
		set("leg_" .. suffix, pitch, side * (if front then -8 else -12), side * 4)
		set("lower_" .. suffix, bend, 0, 0)
		set("foot_" .. suffix, -12 + (if dino and suffix == "fr" then 5 * dream else 0), 0, 0)
	end
	set("neck1", -0.8 + 0.6 * breath, 0, 0)
	set(
		"head",
		style[3] + 1.25 * sin(angle - 0.5) + 4 * sigh + (if war then 1.8 * dream else 0),
		style[4] + 1.6 * sin(angle / 2),
		style[5] + 0.7 * breath
	)
	set("ear_l", 0, -6 - 13 * flick, 3 * breath)
	set("ear_r", 0, 5 + 9 * dream, -2 * breath)
	set("trunk1", style[6] + 2 * sin(angle - 0.7), style[4] * 0.45, 0)
	set("trunk2", 16 + 4 * sigh, style[4] * 0.6, 2 * breath)
	set("trunk3", 10 + 4 * sin(angle - 1.1), 0, 0)
	set("trunk4", 5 + 8 * dream + 3 * sin(angle - 1.6), 4 * flick, 0)
	local sweep = style[7] * (flick + 0.18 * sin(angle / 2))
	set("tail", if dino then -17 elseif frost then 0 else -20, sweep, 0)
	set("tail2", if dino then 4 else -6, 0.55 * sweep, 0)
	set("tail3", 0, 0.35 * sweep + (if dino then 7 * dream else 0), 0)
	set("tail4", 0, 3 * sin(angle - 0.9), 0)
	return true
end
function Sleep.release(model)
	local r = rigs[model]
	if not r then
		return
	end
	rigs[model] = nil
	for _, j in r do
		if j.bone.Parent then
			j.bone.Transform = CFrame.identity
		end
	end
end
return Sleep
