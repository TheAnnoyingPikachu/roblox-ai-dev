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

local Wild = {}
local _V, A, C = Vector3.new, CFrame.Angles, CFrame.new
local sin, rad = math.sin, math.rad
local cache = setmetatable({}, { __mode = "k" })
-- Species-specific breathing period, tail swing, neck mobility, wing/ear sweep, body compression.
local styles = {
	lion = { 4.5, 16, 9, 0, 0.05 },
	cheetah = { 2.8, 23, 10, 0, 0.06 },
	jackal = { 3.1, 19, 14, 0, 0.06 },
	meerkat = { 2.4, 11, 18, 10, 0.04 },
	flamingo = { 3.9, 6, 14, 16, 0.03 },
	giraffe = { 5, 13, 6, 0, 0.03 },
	tortoise = { 6, 4, 8, 0, 0.025 },
	rhino = { 4.4, 10, 7, 0, 0.04 },
	elephant = { 5.4, 12, 6, 13, 0.045 },
}
local hues = {
	sun = "ffbc38",
	moon = "acd9ff",
	shadow = "a889ff",
	phoenix = "ff722e",
	frost = "83ecff",
	lava = "ff6124",
	storm = "96bfff",
	crystal = "e8a2ff",
	diamond = "8bfff7",
	blackhole = "d487ff",
	star = "ffe793",
	peacock = "5af8ce",
	hurricane = "b5f1fd",
	lightning = "fff286",
	thunder = "8dc8ff",
	thunderbird = "85cfff",
	odin = "9cc6ff",
	zeus = "ffea8b",
	pharaoh = "ffd14b",
	war = "f0a561",
	dino = "ff934e",
	island = "a5ff9a",
	woodland = "89da65",
	acacia = "b1db55",
	amber = "ffab49",
	mesa = "fa9967",
	earth = "ffbd7c",
}
local function smooth(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function rig(m, s, asset)
	local base = m.PrimaryPart
	if not base then
		return
	end
	local b = {}
	for _, v in m:GetDescendants() do
		if v:IsA("Bone") and not v.Name:find("Goal_") then
			local p, cf = v.Parent, v.CFrame
			while p and p:IsA("Bone") do
				cf = p.CFrame * cf
				p = p.Parent
			end
			if p and p:IsA("BasePart") then
				local rest = base.CFrame:ToObjectSpace(p.CFrame) * cf
				b[v.Name] = { part = v, turn = rest.Rotation, inv = rest.Rotation:Inverse(), pos = rest.Position }
			end
		end
	end
	if not (b.body and b.head and b.leg_bl and b.leg_fr and b.leg_fl and b.leg_br and b.foot_bl and b.foot_br) then
		return
	end
	local variant = asset:match("^creature_%w+_(%w+)_forge$")
	local r = {
		b = b,
		kind = s,
		style = styles[s],
		length = math.max(1, b.leg_bl.pos.Y),
		tone = Color3.fromHex(hues[variant] or "ffd694"),
		phase = (m:GetAttribute("AnimalId") or 0) % 9,
		base = base,
	}
	r.support = {}
	for _, id in { "fl", "fr", "bl", "br" } do
		local foot, hip = b["foot_" .. id], b["leg_" .. id]
		if foot and hip then
			table.insert(r.support, { foot = foot, hip = hip.part, limit = (hip.pos - foot.pos).Magnitude * 0.09 })
		end
	end
	cache[m] = r
	return r
end
local function apply(b, x, y, z, dy)
	if not b then
		return
	end
	b.part.Transform = b.part.Transform * b.inv * C(0, dy or 0, 0) * A(rad(x), rad(y), rad(z)) * b.turn
end
local function emit(r, pos, color, count, size, ground)
	if not r.anchor then
		local a = Instance.new("Attachment")
		a.Name = "WildCue"
		a.Parent = r.base
		local p = Instance.new("ParticleEmitter")
		p.Name = "Accent"
		p.Rate = 0
		p.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		p.Lifetime = NumberRange.new(0.28, 0.58)
		p.SpreadAngle = Vector2.new(65, 65)
		p.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 1) })
		p.Parent = a
		r.anchor = a
		r.emitter = p
	end
	r.anchor.WorldPosition = pos
	local p = r.emitter
	p.Color = ColorSequence.new(color)
	p.LightEmission = if ground then 0.05 else 0.6
	p.Texture = if ground
		then "rbxasset://textures/particles/smoke_main.dds"
		else "rbxasset://textures/particles/sparkles_main.dds"
	p.Speed = NumberRange.new(size * 2, size * 5)
	p.Size = NumberSequence.new(size, if ground then size * 1.8 else 0.01)
	p:Emit(count)
end
function Wild.step(m, anim, t, clock, barn, walkPhase, posed)
	local asset = m:GetAttribute("Asset")
	local s = active[asset]
	if not s or not m.PrimaryPart then
		return
	end
	local r = cache[m]
	if not r or r.base ~= m.PrimaryPart or not r.b.head.part.Parent then
		r = rig(m, s, asset)
	end
	if not r then
		return
	end
	local b, style, h = r.b, r.style, r.length
	local q = (clock + r.phase) * 6.283 / style[1]
	local state = if barn then m:GetAttribute("BarnActivity") else nil
	local walking = anim == "walk" or anim == "run"
	local idle = anim == "idle" or not anim
	local cycle = walkPhase or (t * (m:GetAttribute("Stride") or 1)) % 1
	local step = math.floor(cycle * 2)
	local k = smooth(t / 0.65) * smooth((4.5 - t) / 0.65)
	local amplitude = style[2]
	if not posed then
		if idle or walking then
			local sw = if walking then 1 else 0.53
			for j = 1, 4 do
				apply(
					b[if j == 1 then "tail" else "tail" .. j],
					2 * sin(q * 2 - j),
					sw * amplitude * sin(q * 1.7 - j * 0.62) / (j + 0.5),
					0
				)
			end
			apply(b.spine, 0.36 * sin(q), 0, 0.42 * sin(q + 0.2))
			apply(b.chest, 0.52 * sin(q - 0.35), 0, 0)
			if not barn then
				apply(b.head, 0.75 * sin(q), style[3] * 0.26 * sin(q * 0.67), 0.85 * sin(q * 0.44))
			end
			for j = 1, 4 do
				apply(b["trunk" .. j], 1.3 * sin(q - j * 0.44), 1.9 * sin(q * 0.7 - j * 0.4), 0)
			end
			local twitch = math.max(0, sin(q * 0.75)) ^ 10
			if s == "flamingo" or s == "meerkat" then
				apply(b.leg_fl, 0, 0, style[4] * twitch * 0.4)
				apply(b.leg_fr, 0, 0, -style[4] * twitch * 0.4)
			end
			if walking then
				-- Shoulder roll follows the upper leg; keep authored foot tracks.
				local roll = math.sin(cycle * 6.283)
				apply(b.neck1, 0.58 * roll, 0, -0.72 * roll)
			elseif state then
				local dip = math.sin(t * 6)
				if state == "Stretch" or state == "Stalk" then
					apply(b.chest, -6 * k, 0, 0, -h * style[5] * k)
					apply(b.head, 6 * k, 0, 0)
					apply(b.leg_fl, 14 * k, 0, 0)
					apply(b.leg_fr, 12 * k, 0, 0)
				elseif state == "Tuck" then
					apply(b.head, -21 * k, 0, 0, -0.16 * h * k)
					apply(b.neck1, -12 * k, 0, 0)
				elseif state == "Sniff" then
					apply(b.neck1, -17 * k, 0, 0)
					apply(b.head, (-16 + 4 * dip) * k, 14 * sin(t * 3) * k, 0)
				elseif state == "Scout" then
					apply(b.body, 4 * k, 0, 0)
					apply(b.head, 9 * k, 31 * sin(t * 2) * k, 0)
					apply(b.leg_fr, 26 * k, 0, 0)
					apply(b.leg_fl, 26 * k, 0, 0)
				elseif state == "Paw" then
					apply(b.head, -13 * k, 5 * dip * k, 0)
					apply(b.leg_fr, (12 + 16 * dip) * k, 0, 0)
					apply(b.lower_fr, -22 * k, 0, 0)
				elseif state == "Browse" then
					for j = 1, 3 do
						apply(b["neck" .. j], 4 * k, 3 * k * sin(t), 0)
					end
					apply(b.head, (8 + 3 * dip) * k, 0, 4 * k)
				elseif state == "Dust" then
					for j = 1, 4 do
						apply(b["trunk" .. j], 16 * k, 6 * sin(t * 3 - j * 0.4) * k, 0)
					end
					apply(b.head, 5 * k, 9 * sin(t * 3) * k, 0)
				elseif state == "Preen" then
					for j = 1, 3 do
						apply(b["neck" .. j], -5 * k, 17 * k, 0)
					end
					apply(b.head, (-12 + 6 * dip) * k, 26 * k, 0)
					apply(b.leg_fl, 0, 0, 22 * k)
				elseif state == "Drink" then
					if s == "giraffe" or s == "flamingo" then
						for j = 1, 3 do
							apply(b["neck" .. j], -12 * smooth(t) * smooth(5 - t), 0, 0)
						end
					end
				end
			end
		elseif s == "elephant" and (anim == "tuskArc" or anim == "herdQuake") then
			-- Pose over the breathing idle. Ramp each segment independently around the book's impact.
			local sweep = anim == "tuskArc"
			local land = if sweep then 19 / 24 else 82 / 24 - 0.42
			local load = smooth(t / (land - 0.26)) * (1 - smooth((t - land + 0.26) / 0.26))
			local follow = smooth((t - land + 0.23) / 0.23) * (1 - smooth((t - land) / (if sweep then 0.65 else 1.15)))
			local pitch = if sweep then -5 * load + 6 * follow else 17 * load - 5 * follow
			local yaw = if sweep then -26 * load + 23 * follow else 0
			apply(b.chest, pitch, yaw * 0.24, 0, h * (if sweep then 0 else 0.12 * load - 0.055 * follow))
			apply(b.head, pitch * 0.5, yaw, -yaw * 0.27)
			for j = 1, 4 do
				local lag = smooth((t - land + 0.29 - 0.048 * j) / 0.2) * (1 - smooth((t - land - 0.05 * j) / 0.74))
				apply(b["trunk" .. j], 13 * load - 10 * lag, if sweep then -8 * load + 10 * lag else 0, 0)
			end
			if not sweep then
				for _, id in { "fl", "fr" } do
					apply(b["leg_" .. id], 21 * load, 0, 0, h * 0.13 * load)
					apply(b["lower_" .. id], -29 * load, 0, 0)
				end
			end
		elseif anim == "attack" or anim == "magic" or anim == "hit" or anim == "win" then
			local hit = if anim == "attack"
				then 0.44
				elseif anim == "magic" then 0.92
				elseif anim == "hit" then 0.1
				else 0.58
			local f = smooth((t - hit + 0.17) / 0.17) * smooth((hit + 0.25 - t) / 0.25)
			apply(b.head, (if anim == "hit" then 4 else -3) * f, 0, 2 * f)
			apply(b.tail, 0, style[2] * f, 0)
		end
		-- Correct only downward penetration, retaining swing height and combat poses.
		if
			(walking or idle)
			and state ~= "Rest"
			and state ~= "Drink"
			and not (barn and asset == "creature_lion_sun_forge")
		then
			local cf = r.base.CFrame
			for _, leg in r.support do
				local dy = leg.foot.pos.Y - cf:PointToObjectSpace(leg.foot.part.TransformedWorldCFrame.Position).Y
				if dy > 0.001 then
					local hip = leg.hip
					local lift = hip.TransformedWorldCFrame:VectorToObjectSpace(cf.UpVector * math.min(dy, leg.limit))
					hip.Transform = hip.Transform * C(lift)
				end
			end
		end
	end
	if (workspace.CurrentCamera.CFrame.Position - r.base.Position).Magnitude < 145 then
		local key = m:GetAttribute("AnimAt") or 0
		if r.at ~= key or r.anim ~= anim or t < (r.prev or 0) then
			r.at = key
			r.anim = anim
			r.emitted = false
			r.beat = -1
		end
		r.prev = t
		local size = math.clamp(h * 0.18, 0.28, 1.45)
		if walking and step ~= r.beat then
			r.beat = step
			local foot = if step % 2 == 0 then b.foot_bl else b.foot_br
			emit(r, foot.part.TransformedWorldCFrame.Position, Color3.fromRGB(211, 175, 123), 2, size * 0.7, true)
		elseif not r.emitted then
			local cue = if anim == "attack"
				then 0.44
				elseif anim == "magic" then 0.92
				elseif anim == "win" then 0.62
				elseif anim == "hit" then 0.08
				elseif state == "Drink" then 1.9
				elseif state == "Paw" or state == "Dust" then 1.45
				else nil
			if cue and t >= cue then
				r.emitted = true
				local dust = state == "Paw" or state == "Dust"
				local joint = if dust
					then b.foot_fr or b.foot_br
					elseif state == "Drink" then b.trunk4 or b.head
					elseif anim == "attack" then b.foot_fr or b.head
					else b.chest or b.body
				emit(
					r,
					joint.part.TransformedWorldCFrame.Position,
					if state == "Drink"
						then Color3.fromRGB(113, 220, 255)
						elseif dust then Color3.fromRGB(216, 177, 118)
						else r.tone,
					if barn then 5 else 10,
					size,
					dust
				)
			end
		end
	end
	return true
end
return Wild
