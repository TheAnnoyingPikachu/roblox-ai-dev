--!strict
-- The rhinos' spells (magic.py's rhino and its variants). Drawn afresh each frame: see Spells.
return function(S: any)
	local C, Z, ease, seg, env = S.C, S.Z, S.ease, S.seg, S.env
	local TAU = S.TAU

	-- mathutils' normalized(): a zero vector stays zero
	local function unit(v: Vector3): Vector3
		return if v.Magnitude > 1e-6 then v.Unit else v
	end

	local UP = Vector3.yAxis
	local CRASH = 82 / 24 -- Caldera Crash's hit: the ★★★ book's impact frame, which the server times its hits by
	local GORE = 19 / 24 -- Cinder Gore's: the ★ book's
	local cinder: { [any]: { prints: { { p: Vector3, t: number } }, last: number, trail: { Vector3 }, arc: { Vector3 } } } = setmetatable(
		{},
		{ __mode = "k" }
	)
	-- the meteors that land round its charge: when, how far along the way to the foes, to which side (its lengths)
	local METEORS = {
		{ 1.62, 0.22, 0.9 },
		{ 1.80, 0.34, -1.2 },
		{ 1.97, 0.45, 1.3 },
		{ 2.16, 0.55, -0.9 },
		{ 2.34, 0.66, 1.0 },
		{ 2.52, 0.76, -1.4 },
		{ 2.72, 0.88, 0.8 },
	}
	local near = S.near
	-- the Rhino's and the Earth Rhino's staged power attacks (STATION-279): their hits are the books' too
	local HIT1, HIT3 = GORE, CRASH
	local own, bez = S.own, S.bez
	-- the Crystal Rhino's staged power attacks (STATION-277): Crystal Spires' stamp and hit, Shatterhorn's hit
	local STAMP, SPIRES, SHATTER = 0.6, 19 / 24, 82 / 24
	local crystal: { [any]: any } = setmetatable({}, { __mode = "k" }) -- each cast's own
	local caldera: {
		[any]: {
			home: Vector3,
			stomp: Vector3?,
			prints: { { p: Vector3, t: number } },
			last: number,
			trail: { Vector3 },
		},
	} = setmetatable(
		{},
		{ __mode = "k" }
	) :: any

	local spells = {
		-- Horn Lance: lowers its head while light gathers on its horn, then fires an amber beam from the horn into the
		-- target
		rhino = function(f)
			local k, t = f.k, f.t
			local horn = f.A.horn
			local charge = env(t, 0.2, 0.8, 0.86, 0.9)
			if charge > 0 then
				f.kit:orb(horn, 0.5 * k * charge, C.AMBER, 8, 1, nil, 3 * charge)
				for i = 0, 5 do -- motes drawn in to the horn
					local a = i / 6 * TAU + t * 3
					local v = (t * 2 + i / 6) % 1
					f.kit:spark(horn + f.V(math.cos(a), -0.5, math.sin(a)) * (1 - v) * 2.2 * k, 0.1 * k, C.AMBER, 8, v)
				end
			end
			local u = seg(t, 0.86, 1.2)
			if u ~= nil then
				local reach = ease(math.min(1, (t - 0.86) / (S.IMPACT - 0.86)))
				local w = 0.55 * k * (1 - ease(math.max(0, (t - 1.0) / 0.2)))
				local finish = horn:Lerp(f.TC, reach)
				f.kit:beam(horn, finish, w, C.AMBER, 8, 1)
				for i = 0, 3 do -- rings spiralling along the beam
					local v = (t * 3 + i / 4) % 1 * reach
					f.kit:ring(horn:Lerp(f.TC, v), 0.9 * k, 0.06 * k, C.AMBER, 6, 0.8, f.TC - horn)
				end
				f.kit:light(finish, C.AMBER, 6)
			end
			S.impact(f, C.AMBER, 3.5, 19)
		end,

		-- Magma Eruption: rears and slams; lava cracks race to the target, a pool of lava opens under it and erupts,
		-- throwing up molten rocks
		creature_rhino_lava_forge = function(f)
			local k, t = f.k, f.t
			local base = S.ground(f, f.A.chest)
			local u = seg(t, 0.82, S.IMPACT)
			local reach = if t > S.IMPACT then 1.0 elseif u ~= nil then ease(u) else 0
			if t >= 0.82 then -- lava cracks race to the target
				local fade = 1 - ease(math.max(0, (t - 1.2) / 0.3))
				for _, j in { -1, 1, 0 } do
					local pts = {}
					for s = 0, 8 do
						table.insert(
							pts,
							base:Lerp(f.T + f.V(j * 1.2, 0, 0) * k, reach * s / 8)
								+ f.V(0.35 * math.sin(s * 2.1 + j), 0, 0.05) * k
						)
					end
					f.kit:tube(pts, 0.16 * k, C.LAVA, 8, fade)
				end
			end
			local pool = env(t, 0.88, S.IMPACT, 1.25, 1.5)
			if pool > 0 then
				f.kit:disc(f.T, 1.8 * k * pool, Color3.new(0.9, 0.18, 0.02), 3, 0.9 * pool)
			end
			u = seg(t, S.IMPACT, 1.55)
			if u ~= nil then -- the eruption
				local h = 6 * k * ease(math.min(1, u * 3)) * (1 - ease(math.max(0, (u - 0.5) / 0.5)))
				f.kit:spike(f.T, f.T + Z(h), 1.5 * k, C.FIRE, 6, 0.85)
				f.kit:spike(f.T, f.T + Z(h * 0.8), 0.8 * k, C.YELLOW, 8, 0.9)
				f.kit:light(f.TC, C.LAVA, 10 * (1 - u))
				for i = 0, 6 do -- molten rocks thrown up
					local a = i / 7 * TAU + 0.5
					local d = f.V(math.cos(a), math.sin(a), 0)
					local q = f.T + d * 4 * k * u + Z(6 * k * u - 7 * k * u * u + 1 * k)
					f.kit:ball(q, 0.4 * k, Color3.new(0.12, 0.05, 0.04), 0)
					f.kit:orb(q, 0.45 * k, C.LAVA, 6, 0.6, false)
				end
			end
			S.impact(f, C.LAVA, 3.5, 67, nil, false)
		end,

		-- Caldera Crash (STATION-271), the ★★★ card the model performs (Creatures.client's STAGED "caldera", 6 s): it
		-- bellows in a ring of rising fire and stamps; charges with fire at its heels as meteors land round it; leaps
		-- and crashes into the foes, and the ground under them opens into a caldera that erupts in a ring of lava
		["creature_rhino_lava_forge@caldera"] = function(f)
			local k, t, kit, L, H = f.k, f.t, f.kit, f.L, f.H
			local st = caldera[f]
			if st == nil then
				st = { home = S.ground(f, f.mid), stomp = nil, prints = {}, last = -1, trail = {} }
				caldera[f] = st
			end
			local home = st.home
			local heels = S.ground(f, (f.A.wing_l + f.A.wing_r) / 2)

			-- the wind-up: embers stirred round it and the ground glowing under it
			local stir = env(t, 0.1, 0.6, 1.3, 1.7)
			if stir > 0 then
				for i = 0, 13 do
					local a = i / 14 * TAU + t * (1.2 + 0.15 * (i % 3))
					local v = (t * 0.6 + i * 0.137) % 1
					local r = (0.55 + 0.4 * ((i * 0.31) % 1)) * L
					kit:spark(
						home + f.V(math.cos(a) * r, math.sin(a) * r, v * 2.2 * H),
						0.14 * k,
						C.EMBER,
						8,
						stir * (1 - v)
					)
				end
				kit:disc(home, 0.6 * L * stir, C.LAVA, 3, 0.4 * stir)
				kit:light(home + UP * 0.5 * H, C.LAVA, 4 * stir)
			end
			-- a ring of fire rising round it as it rears (but between it and the camera), sinking once it has gone
			for i = 0, 7 do
				local up = ease(math.clamp((t - 0.12 - 0.07 * i) / 0.35, 0, 1))
					* (1 - ease(math.clamp((t - 1.75 - 0.05 * i) / 0.35, 0, 1)))
				local a = i / 8 * TAU + 0.39
				local base = home + f.V(math.cos(a), math.sin(a), 0) * 0.8 * L
				if up > 0 and not near(base, home) then
					local h = (0.9 + 0.35 * ((i * 0.618) % 1)) * H * up * (1 + 0.08 * math.sin(t * 17 + i))
					kit:spike(base, base + UP * h, 0.06 * L * (0.6 + 0.4 * up), C.FIRE, 6, 0.6)
					kit:spike(base, base + UP * h * 0.75, 0.025 * L, C.YELLOW, 8, 0.8)
				end
			end
			-- the stamp: a flash, a ring rolling out, rocks
			if t >= 1.3 and st.stomp == nil then
				st.stomp = S.ground(f, (f.A.paw_l + f.A.paw_r) / 2)
			end
			local u = seg(t, 1.3, 1.85)
			if u ~= nil and st.stomp then
				local at = st.stomp :: Vector3
				kit:star(at + UP * 0.5 * k, 3 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.LAVA, (1 - u) ^ 1.5)
				kit:shock(at + UP * 0.08, (0.6 + 6 * ease(u)) * k, 0.1 * k, C.FIRE, 1 - u)
				kit:burst(at + UP * 0.4 * k, u, 10, 3.5 * k, C.LAVA, 31, 0.16 * k, 0.8)
				kit:light(at, C.LAVA, 6 * (1 - u))
			end

			-- the charge and the leap: burning hoofprints, fire streaming from its heels, its body alight
			if t >= 1.45 and t < CRASH then
				if t - st.last >= 0.09 and t < 2.9 then
					st.last = t
					table.insert(st.prints, { p = heels, t = t })
				end
				table.insert(st.trail, (f.A.wing_l + f.A.wing_r) / 2 + UP * 0.3 * k)
				if #st.trail > 9 then
					table.remove(st.trail, 1)
				end
				if #st.trail >= 2 then
					kit:trail(st.trail, 0.5 * k, C.FIRE, 6, 0.7)
				end
				kit:orb((f.A.wing_l + f.A.wing_r) / 2, 0.5 * k, C.FIRE, 6, 0.6, false)
			end
			for _, m in st.prints do
				local a = 1 - (t - m.t) / 1.4
				if a > 0 then
					kit:disc(m.p, 0.5 * k, C.LAVA, 4, 0.8 * a)
				end
			end
			kit:aura(C.LAVA, 0.2 * env(t, 1.25, 1.5, 4.4, 5.0)) -- (stronger hides its own skin)
			-- meteors falling round the charge, each landing in a burst
			for i, m in METEORS do
				local land = home:Lerp(f.T, m[2]) + f.V(m[3] * 0.6 * L, 0, 0)
				local from = land + f.V(-0.35 * math.sign(m[3]), 0.5, 1) * 2.4 * f.sky
				local fall = seg(t, m[1] - 0.55, m[1])
				if fall ~= nil then
					local p = from:Lerp(land, fall * fall)
					kit:ball(p, 0.9 * k, C.ROCK, 0)
					kit:orb(p, 1.1 * k, C.FIRE, 6, 0.8, false)
					kit:beam(p, p + (from - land).Unit * 6 * k, 0.6 * k, C.FIRE, 6, 0.6)
				end
				local hit = seg(t, m[1], m[1] + 0.5)
				if hit ~= nil then
					kit:orb(
						land + UP * 0.5 * k,
						(0.8 + 2 * ease(math.min(1, hit * 3))) * k,
						C.LAVA,
						6,
						0.8 * (1 - hit) ^ 2
					)
					kit:shock(land + UP * 0.08, (0.4 + 3.5 * ease(hit)) * k, 0.1 * k, C.FIRE, 1 - hit)
					kit:burst(land + UP * 0.3 * k, hit, 6, 2 * k, C.EMBER, 40 + i, 0.14 * k, 0.9)
				end
				local scorch = env(t, m[1], m[1] + 0.1, m[1] + 1.2, m[1] + 2)
				if scorch > 0 then
					kit:disc(land, 0.9 * k, C.LAVA, 3, 0.6 * scorch)
				end
			end

			-- the crash: a flash, the ground opening into a caldera under the foes, a ring of lava erupting round it,
			-- a geyser in its middle, molten rocks thrown up, smoke
			u = seg(t, CRASH, CRASH + 0.6)
			if u ~= nil then
				kit:star(f.TC, 6 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.YELLOW, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.8 + 3.2 * L / k * ease(u)) * k, 0.14 * k, C.FIRE, 1 - u)
				kit:ring(f.TC, (0.6 + 2.6 * ease(u)) * k, 0.12 * k, C.YELLOW, 8, 1 - u, f.fwd)
				kit:burst(f.TC, u, 18, 6 * k, C.LAVA, 67, 0.2 * k, 0.6)
			end
			local pool = env(t, CRASH, CRASH + 0.25, 4.9, 5.7)
			if pool > 0 then
				kit:disc(f.T, 1.1 * L * pool, Color3.new(0.95, 0.22, 0.03), 4, 0.95 * pool)
				kit:ring(f.T + UP * 0.15 * k, 1.15 * L * pool, 0.3 * k, C.ROCK, 0, pool, UP)
				for j = 0, 5 do -- cracks racing out of the caldera
					local a = j / 6 * TAU + 0.3
					local reach = 1.1 * L + 1.4 * L * ease(math.min(1, (t - CRASH) / 0.35))
					local pts = {}
					for s = 0, 5 do
						local r = 1.0 * L + (reach - 1.0 * L) * s / 5
						table.insert(
							pts,
							f.T + f.V(math.cos(a + 0.15 * math.sin(s * 1.7 + j)) * r, math.sin(a) * r, 0.05)
						)
					end
					kit:tube(pts, 0.14 * k, C.LAVA, 8, pool)
				end
				kit:light(f.TC, C.LAVA, 10 * pool)
			end
			for j = 0, 7 do -- the ring of lava (but between it and the camera)
				local up = ease(math.clamp((t - CRASH - 0.03 * j) / 0.22, 0, 1))
					* (1 - ease(math.clamp((t - 4.6 - 0.05 * j) / 0.5, 0, 1)))
				local a = j / 8 * TAU
				local base = f.T + f.V(math.cos(a), math.sin(a), 0) * 0.85 * L
				if up > 0 and not near(base, f.T) then
					local h = (1.0 + 0.4 * ((j * 0.618) % 1)) * H * up * (1 + 0.1 * math.sin(t * 19 + j))
					kit:spike(base, base + UP * h, 0.07 * L, C.FIRE, 6, 0.65)
					kit:spike(base, base + UP * h * 0.8, 0.03 * L, C.YELLOW, 8, 0.85)
				end
			end
			local g = env(t, CRASH + 0.05, CRASH + 0.3, 4.3, 4.9)
			if g > 0 then -- the geyser
				local h = 2.2 * H * g * (1 + 0.06 * math.sin(t * 23))
				kit:spike(f.T, f.T + UP * h, 0.12 * L * g, C.LAVA, 6, 0.6)
				kit:spike(f.T, f.T + UP * h * 0.85, 0.05 * L * g, C.YELLOW, 8, 0.8)
			end
			u = seg(t, CRASH, CRASH + 1.1)
			if u ~= nil then -- molten rocks
				for j = 0, 9 do
					local a = j / 10 * TAU + 0.2
					local d = f.V(math.cos(a), math.sin(a), 0)
					local q = f.T
						+ d * (0.8 + 1.6 * ((j * 0.37) % 1)) * L * u
						+ UP * (2.6 * H * u - 2.9 * H * u * u + 0.4 * k)
					kit:ball(q, 0.45 * k, C.ROCK, 0)
					kit:orb(q, 0.5 * k, C.LAVA, 6, 0.7 * (1 - u), false)
				end
			end
			local smoke = env(t, CRASH + 0.4, 4.2, 5.2, 6.0)
			if smoke > 0 then
				kit:cloud(f.T + UP * (1.3 + 0.4 * (t - CRASH)) * H, 0.3 * L, C.ROCK, 5, 0.35 * smoke, 0)
			end
		end,

		-- Prism Beam: seven coloured lights circle into its crystal horn, then it fires a white beam wound with all seven
		-- colours; crystals of each colour burst from the target
		creature_rhino_crystal_forge = function(f)
			local k, t = f.k, f.t
			local horn = f.A.horn
			local c = env(t, 0.2, 0.75, 0.86, 0.92)
			if c > 0 then
				for n, rgb in S.RAINBOW do -- seven motes circling in to the horn
					local i = n - 1
					local a = t * 6 + i / 7 * TAU
					local rr = (1 - ease(seg(t, 0.2, 0.86) or 1)) * 2.5 * k + 0.4 * k
					f.kit:orb(horn + f.V(math.cos(a), math.sin(a) * 0.4, math.sin(a)) * rr, 0.25 * k, rgb, 8, c, false)
				end
				f.kit:orb(horn, 0.45 * k * c, C.WHITE, 9, c, nil, 3 * c)
			end
			local u = seg(t, 0.86, 1.2)
			if u ~= nil then
				local reach = ease(math.min(1, (t - 0.86) / (S.IMPACT - 0.86)))
				local finish = horn:Lerp(f.TC, reach)
				local fade = 1 - ease(math.max(0, (t - 1.02) / 0.18))
				f.kit:beam(horn, finish, 0.18 * k, C.WHITE, 9, fade, false)
				local d = unit(f.TC - horn)
				local side = unit(d:Cross(f.V(0, 0, 1)))
				local up = side:Cross(d)
				for n, rgb in S.RAINBOW do -- the colours twisting round it
					local i = n - 1
					local a = i / 7 * TAU + t * 10
					local off = (side * math.cos(a) + up * math.sin(a)) * 0.6 * k
					f.kit:beam(horn + off * 0.3, finish + off, 0.15 * k, rgb, 7, fade, false)
				end
			end
			u = seg(t, S.IMPACT, 1.5)
			if u ~= nil then -- crystals of seven colours burst out round it
				for n, rgb in S.RAINBOW do
					local i = n - 1
					local a = i / 7 * TAU + 0.2
					local d = f.V(math.cos(a), math.sin(a), 0.7).Unit
					local g = ease(math.min(1, u * 5)) * (1 - ease(math.max(0, (u - 0.65) / 0.35)))
					f.kit:diamond(f.T + d * 1.4 * k + Z(0.5 * k), 0.55 * k * g, 2.4 * k * g, rgb, 6, 1, nil, d)
				end
			end
			S.impact(f, C.WHITE, 4, 69)
		end,

		-- Sunfire Horn (the Molten Sun Rhino): its horn takes fire as molten cracks glow under it; a crack races to the
		-- target with sun spikes bursting along it, its horn fires, and a pillar of molten sun erupts
		creature_rhino_sahara_forge = function(f)
			local k, t = f.k, f.t
			local horn = f.A.horn
			local feet = S.ground(f, (f.A.paw_l + f.A.paw_r) / 2)
			local g = env(t, 0.15, 0.7, 0.9, 1.05)
			if g > 0 then
				f.kit:orb(horn, 0.6 * k * g, C.SUN, 9, g, nil, 4 * g)
				f.kit:disc(feet, 2.2 * k * g, C.LAVA, 3, 0.5 * g)
			end
			local u = seg(t, 0.8, 1.25)
			if u ~= nil then
				local run = ease(math.min(1, (t - 0.8) / (S.IMPACT - 0.8)))
				local fade = 1 - ease(math.max(0, (t - 1.05) / 0.2))
				f.kit:beam(feet + Z(0.05), feet:Lerp(f.T, run) + Z(0.05), 0.25 * k, C.LAVA, 8, fade)
				for i = 0, 6 do
					local v = (i + 1) / 8
					if v <= run then
						local p = feet:Lerp(f.T, v)
						f.kit:spike(
							p,
							p + Z((0.8 + 2.2 * v) * k * fade),
							0.4 * k,
							if i % 2 == 1 then C.SUN else C.LAVA,
							8,
							fade
						)
					end
				end
				f.kit:beam(horn, horn:Lerp(f.TC, run), 0.4 * k, C.SUN, 10, fade)
			end
			u = seg(t, S.IMPACT, 1.5)
			if u ~= nil then
				local rise = ease(math.min(1, u * 4)) * (1 - ease(math.max(0, (u - 0.5) / 0.5)))
				f.kit:beam(f.T, f.T + Z(9 * k * rise), 1.3 * k, C.LAVA, 8, rise)
				f.kit:beam(f.T, f.T + Z(9 * k * rise), 0.7 * k, C.YELLOW, 10, rise)
				f.kit:shock(f.T + Z(0.08), (1 + 6 * ease(u)) * k, 0.1 * k, C.SUN, 1 - u)
			end
			S.impact(f, C.SUN, 5, 96)
		end,

		-- Fault Line: stamps; a crack races along the ground to the target and a slab of rock bursts up under it
		creature_rhino_earth_forge = function(f)
			local k, t = f.k, f.t
			local feet = S.ground(f, (f.A.paw_l + f.A.paw_r) / 2)
			local u = seg(t, 0.5, 0.9)
			if u ~= nil or (t > 0.9 and t < 1.5) then -- the crack, glowing from below
				local reach = if u ~= nil then ease(u) else 1.0
				local fade = 1 - ease(math.max(0, (t - 1.2) / 0.3))
				local pts = {}
				for s = 0, 10 do
					local side = if s == 0 or s == 10 then 0 elseif s % 2 == 0 then 0.45 else -0.45
					table.insert(pts, feet:Lerp(f.T, reach * s / 10) + f.V(side, 0, 0.06) * k)
				end
				f.kit:tube(pts, 0.14 * k, C.LAVA, 6, fade)
				f.kit:spark(pts[#pts] + Z(0.3 * k), 0.3 * k, C.AMBER, 7, fade)
			end
			u = seg(t, 0.88, 1.55)
			if u ~= nil then -- the slab bursts up, stands, sinks back
				local g = math.max(0.04, ease(math.min(1, u * 5)) * (1 - ease(math.max(0, (u - 0.7) / 0.3))))
				f.kit:box(f.T + Z(1.6 * k * g), { 2.6 * k, 1.6 * k, 3.2 * k * g }, C.ROCK, 0, 1, 0.3)
				for i = 0, 3 do
					local a = i / 4 * S.TAU + 0.6
					local d = f.V(math.cos(a), math.sin(a), 0)
					f.kit:spike(f.T + d * 1.5 * k, f.T + d * 2.2 * k + Z(2.4 * k * g), 0.5 * k, C.ROCK, 0, 1)
				end
				f.kit:burst(f.TC, u, 14, 4 * k, C.ROCK, 91, 0.2 * k, nil, 0)
			end
			S.impact(f, C.AMBER, 3.5, 93)
		end,

		-- Cinder Gore (STATION-272: the Lava Rhino's ★, performed by its model): its horn takes fire as it rocks back;
		-- it bursts into a charge, leaving burning hoofprints, hooks its horn up through the foe in an arc of fire, and
		-- cinders spray up from the hit
		["creature_rhino_lava_forge@cinder"] = function(f)
			local k, t, kit, L = f.k, f.t, f.kit, f.L
			local st = cinder[f]
			if st == nil then
				st = { prints = {}, last = -1, trail = {}, arc = {} }
				cinder[f] = st
			end
			local horn = f.A.horn
			local g = env(t, 0.05, 0.3, 1.0, 1.4)
			if g > 0 then -- its horn alight
				kit:orb(horn, 0.7 * k * g, C.FIRE, 7, 0.8 * g, false)
				kit:light(horn, C.FIRE, 4 * g)
			end
			if t >= 0.3 and t < GORE then -- the charge: burning hoofprints, fire streaming off it
				local heels = (f.A.wing_l + f.A.wing_r) / 2
				if t - st.last >= 0.07 then
					st.last = t
					table.insert(st.prints, { p = S.ground(f, heels), t = t })
				end
				table.insert(st.trail, heels + UP * 0.3 * k)
				if #st.trail > 7 then
					table.remove(st.trail, 1)
				end
				if #st.trail >= 2 then
					kit:trail(st.trail, 0.5 * k, C.FIRE, 6, 0.7)
				end
			end
			for _, m in st.prints do
				local a = 1 - (t - m.t) / 1.0
				if a > 0 then
					kit:disc(m.p, 0.45 * k, C.LAVA, 4, 0.8 * a)
				end
			end
			if t >= GORE - 0.08 and t < GORE + 0.2 then -- the hook: its horn's sweep in fire
				table.insert(st.arc, horn)
			end
			local u = seg(t, GORE - 0.08, GORE + 0.6)
			if u ~= nil and #st.arc >= 2 then
				kit:trail(st.arc, 0.9 * k, C.FIRE, 7, 0.8 * (1 - u))
			end
			u = seg(t, GORE, GORE + 0.7)
			if u ~= nil then -- the hit: a flash, a ring, cinders thrown up and flames licking up round it
				kit:star(f.TC, 3.5 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.YELLOW, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.6 + 4 * ease(u)) * k, 0.1 * k, C.FIRE, 1 - u)
				kit:burst(f.TC, u, 16, 4.5 * k, C.EMBER, 57, 0.16 * k, 1.6)
				for j = 0, 4 do
					local a = j / 5 * TAU + 0.4
					local base = f.T + f.V(math.cos(a), math.sin(a), 0) * 0.3 * L
					if not near(base, f.T) then
						local h = (1.2 + 0.5 * ((j * 0.618) % 1)) * f.H * math.sin(math.pi * math.min(1, u * 1.4))
						kit:spike(base, base + UP * h, 0.05 * L, C.FIRE, 6, 0.6 * (1 - u))
					end
				end
				kit:light(f.TC, C.FIRE, 8 * (1 - u))
			end
			local scorch = env(t, GORE, GORE + 0.1, 1.3, 1.9)
			if scorch > 0 then
				kit:disc(f.T, 0.5 * L * scorch, C.LAVA, 4, 0.7 * scorch)
			end
		end,

		-- Crystal Spires (STATION-277: the Crystal Rhino's ★, performed by its model; it stays on its spot): the seven
		-- colours circle in to its horn as it rears; it stamps, and spires of crystal break out of the ground one after
		-- another all the way to the foe, each taller than the last, and a crown of them bursts up through it
		["creature_rhino_crystal_forge@spires"] = function(f)
			local k, t, kit, L, H = f.k, f.t, f.kit, f.L, f.H
			local st = crystal[f]
			if st == nil then
				st = { feet = S.ground(f, (f.A.paw_l + f.A.paw_r) / 2) }
				crystal[f] = st
			end
			local feet: Vector3 = st.feet
			local g = env(t, 0.1, 0.45, STAMP, STAMP + 0.1)
			if g > 0 then -- its horn lit as it rears
				kit:orb(f.A.horn, 0.5 * k * g, C.DIAMOND, 8, g, nil, 3 * g)
				local rr = (1 - ease(seg(t, 0.1, STAMP) or 1)) * 2.2 * k + 0.35 * k
				for n, rgb in S.RAINBOW do
					local a = t * 7 + n / 7 * TAU
					kit:orb(f.A.horn + f.V(math.cos(a), math.sin(a) * 0.4, math.sin(a)) * rr, 0.2 * k, rgb, 8, g, false)
				end
			end
			local u = seg(t, STAMP, STAMP + 0.5)
			if u ~= nil then -- the stamp
				kit:shock(feet + UP * 0.08, (0.5 + 4 * ease(u)) * k, 0.1 * k, C.DIAMOND, 1 - u)
				kit:burst(feet + UP * 0.3 * k, u, 8, 3 * k, C.WHITE, 131, 0.14 * k, 0.8)
			end
			local fade = 1 - ease(math.clamp((t - 1.25) / 0.4, 0, 1))
			if t >= STAMP and fade > 0 then -- the spires, reaching the foe on the hit
				local lean = (f.fwd * 0.25 + UP).Unit
				for i = 1, 6 do
					local v = i / 7
					local rise = ease(math.clamp((t - STAMP - v * (SPIRES - STAMP)) / 0.08, 0, 1)) * fade
					if rise > 0 then
						local side = if i % 2 == 0 then 0.12 else -0.12
						local base = feet:Lerp(f.T, v) + f.V(side * L, 0, 0)
						local h = (0.35 + 0.5 * v) * H * rise
						kit:spike(base, base + lean * h, 0.05 * L, S.RAINBOW[i], 6, 0.9)
						kit:spike(base, base + (lean + f.V(side * 6, 0, 0)).Unit * 0.5 * h, 0.03 * L, C.DIAMOND, 6, 0.9)
					end
				end
			end
			u = seg(t, SPIRES, SPIRES + 0.9)
			if u ~= nil then -- the crown of crystal under the foe
				local up = ease(math.min(1, u * 6)) * (1 - ease(math.max(0, (u - 0.6) / 0.4)))
				local foe = (f.TC - f.T).Y
				for n, rgb in S.RAINBOW do
					local a = n / 7 * TAU + 0.2
					local out = f.V(math.cos(a), math.sin(a), 0)
					local base = f.T + out * 0.12 * L
					kit:spike(
						base,
						base + (out * 0.55 + UP).Unit * (1.6 + 0.6 * (n % 2)) * foe * up,
						0.05 * L,
						rgb,
						6,
						0.9
					)
				end
				kit:spike(f.T, f.T + UP * 2.6 * foe * up, 0.08 * L, C.DIAMOND, 7, 0.9)
			end
			u = seg(t, SPIRES, SPIRES + 0.6)
			if u ~= nil then
				kit:star(f.TC, 4 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.WHITE, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.6 + 4 * ease(u)) * k, 0.1 * k, C.DIAMOND, 1 - u)
				for n, rgb in S.RAINBOW do
					kit:burst(f.TC, u, 3, 4.5 * k, rgb, 133 + n, 0.16 * k, 0.8)
				end
				kit:light(f.TC, C.DIAMOND, 9 * (1 - u))
			end
		end,

		-- Shatterhorn (STATION-277: the Crystal Rhino's ★★★, performed by its model): a lance of crystal grows on its
		-- horn as it grinds it on the ground, the seven colours winding in; it charges the whole way, crystals
		-- breaking out of the ground at its heels and the colours streaming off the lance; it hooks its horn up and the
		-- lance shatters through the foes as a crown of crystal bursts out of the ground under them; its horn flashes
		-- as it salutes
		["creature_rhino_crystal_forge@shatterhorn"] = function(f)
			local k, t, kit, L, H = f.k, f.t, f.kit, f.L, f.H
			local st = crystal[f]
			if st == nil then
				st = { prints = {}, last = -1, trails = { {}, {}, {} } }
				crystal[f] = st
			end
			local horn = f.A.horn
			-- the way its head points: from its crown to its horn, as seen from the side
			local way = f.A.horn - f.A.crown
			way -= f.right * way:Dot(f.right)
			local dir = if way.Magnitude > 1e-3 and way:Dot(f.fwd) > 0 then way.Unit else f.fwd
			local grow = ease(math.clamp((t - 0.2) / 1.1, 0, 1))
			if grow > 0 and t < SHATTER then -- the lance
				local len = 0.55 * L * grow
				kit:diamond(horn + dir * 0.3 * len, 0.07 * L * (0.4 + 0.6 * grow), len, C.DIAMOND, 6, 0.9, nil, dir)
				kit:light(horn, C.DIAMOND, 5 * grow)
				if t < 1.45 then
					local rr = (1 - grow) * 2.2 * k + 0.4 * k
					for n, rgb in S.RAINBOW do
						local a = t * 6 + n / 7 * TAU
						kit:orb(horn + f.V(math.cos(a), math.sin(a) * 0.4, math.sin(a)) * rr, 0.2 * k, rgb, 8, 1, false)
					end
				end
			end
			for i = 0, 2 do -- sparks where its horn grinds the ground, each sweep
				local v = seg(t, 0.2 + 0.3 * i, 0.5 + 0.3 * i)
				if v ~= nil then
					kit:burst(S.ground(f, horn) + UP * 0.2 * k, v, 6, 2 * k, C.WHITE, 141 + i, 0.1 * k, 0.6)
				end
			end
			if t >= 1.45 and t < SHATTER then -- the charge
				if t - st.last >= 0.1 then
					st.last = t
					table.insert(st.prints, { p = S.ground(f, (f.A.wing_l + f.A.wing_r) / 2), t = t, n = #st.prints })
				end
				for j = 1, 3 do
					S.streak(f, st.trails[j], horn + UP * (j - 2) * 0.35 * k, 8, 0.3 * k, S.RAINBOW[2 * j], 6, 0.6)
				end
			end
			for _, m in st.prints do -- a crystal breaks out where each stride fell, to one side and the other
				local a = t - m.t
				local rise = ease(math.min(1, a / 0.1)) * (1 - ease(math.clamp((a - 0.9) / 0.5, 0, 1)))
				if rise > 0 then
					local base = m.p + f.right * (if m.n % 2 == 0 then 0.28 else -0.28) * L
					local tip = base + (UP - f.fwd * 0.3).Unit * 0.4 * H * rise
					kit:spike(base, tip, 0.035 * L, S.RAINBOW[m.n % 7 + 1], 6, 0.9)
				end
			end
			kit:aura(C.DIAMOND, 0.15 * env(t, 1.2, 1.5, SHATTER, SHATTER + 0.4))
			local u = seg(t, SHATTER, SHATTER + 0.7)
			if u ~= nil then -- the hit: the lance shatters through them, its shards thrown on past them
				kit:star(f.TC, 6 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.WHITE, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.8 + 3 * L / k * ease(u)) * k, 0.14 * k, C.DIAMOND, 1 - u)
				kit:ring(f.TC, (0.6 + 2.6 * ease(u)) * k, 0.12 * k, C.WHITE, 8, 1 - u, f.fwd)
				for n, rgb in S.RAINBOW do
					local a = (n - 4) * 0.22
					local d = (f.fwd * math.cos(a) + UP * (0.35 + math.sin(a))).Unit
					local q = f.TC + d * (1 + 5 * ease(u)) * k * (0.7 + 0.1 * n)
					kit:diamond(q, 0.3 * k, 1.1 * k, rgb, 7, 1 - u, t * 9 + n, d)
					kit:burst(f.TC, u, 2, 5 * k, rgb, 150 + n, 0.16 * k, 0.6)
				end
				kit:light(f.TC, C.DIAMOND, 12 * (1 - u))
			end
			local crown = ease(math.clamp((t - SHATTER) / 0.18, 0, 1)) * (1 - ease(math.clamp((t - 4.3) / 0.5, 0, 1)))
			if crown > 0 then -- the crown of crystal under them (but not between them and the camera)
				local foe = (f.TC - f.T).Y
				for n, rgb in S.RAINBOW do
					local a = n / 7 * TAU + 0.2
					local out = f.V(math.cos(a), math.sin(a), 0)
					local base = f.T + out * 0.3 * L
					if not near(base, f.T) then
						local tip = base + (out * 0.5 + UP).Unit * (1.6 + 0.5 * (n % 2)) * foe * crown
						kit:spike(base, tip, 0.06 * L, rgb, 6, 0.9)
					end
				end
				kit:spike(f.T, f.T + UP * 3 * foe * crown, 0.1 * L, C.DIAMOND, 7, 0.9)
				kit:disc(f.T, 0.7 * L * crown, C.DIAMOND, 3, 0.4 * crown)
			end
			local flash = env(t, 4.45, 4.62, 4.75, 5.0)
			if flash > 0 then -- its salute: its horn flashes
				kit:orb(horn, 0.5 * k * flash, C.WHITE, 9, flash, nil, 3 * flash)
				kit:star(horn, 2.5 * k * flash, C.DIAMOND, flash)
			end
		end,

		-- Shoulder Charge (STATION-279: the Rhino's ★, performed by its model): dust at its heels on the charge, its
		-- shoulder lit as it turns it in, and the blow goes through the foe in a wave, stone chips off it
		["creature_rhino_forge@shouldercharge"] = function(f)
			local t, kit, L, H = f.t, f.kit, f.L, f.H
			local st = own(f)
			local heels = S.ground(f, (f.A.wing_l + f.A.wing_r) / 2)
			if t >= 0.3 and t < HIT1 then
				S.streak(f, st.trail, heels + UP * 0.03 * L, 10, 0.07 * L, C.SAND, 1, 0.6)
				kit:burst(heels + UP * 0.05 * H, (t * 4) % 1, 8, 0.18 * L, C.SAND, 213, 0.015 * L, nil, 0)
			end
			local brace = env(t, 0.55, 0.7, HIT1, HIT1 + 0.1)
			if brace > 0 then
				kit:orb(f.A.chest, 0.12 * L * brace, C.AMBER, 6, 0.5 * brace, false)
			end
			local u = seg(t, HIT1, HIT1 + 0.6)
			if u ~= nil then
				S.hit(f, u, C.AMBER, 1.2, 215)
				kit:crescent(
					f.TC + f.fwd * 0.2 * L * u,
					(0.2 + 0.25 * ease(u)) * L,
					0.05 * L,
					C.AMBER,
					f.right,
					f.fwd,
					7,
					1 - u
				)
				kit:burst(f.TC, u, 12, 0.35 * L, C.ROCK, 217, 0.02 * L, nil, 0)
			end
		end,

		-- Stampede (the Rhino's ★★★): each stamp rings the ground and its bellow calls up its herd, three rhinos of amber
		-- light behind it and on its far side, in its own stride; they charge the whole way together, the ground thrown
		-- up behind them, and as its horn hooks up through the foes the herd runs on through them and is gone
		["creature_rhino_forge@stampede"] = function(f)
			local t, kit, L, H = f.t, f.kit, f.L, f.H
			local st = own(f)
			local horn = f.A.horn
			st.far = st.far or (if near(st.home + f.right * L, st.home) then -1 else 1)
			for i, at in { 0.34, 0.66 } do
				local u = seg(t, at, at + 0.35)
				if u ~= nil then
					local paw = S.ground(f, if i == 1 then f.A.paw_l else f.A.paw_r)
					kit:shock(paw + UP * 0.08, (0.05 + 0.4 * ease(u)) * L, 0.015 * L, C.AMBER, 1 - u)
					kit:burst(paw + UP * 0.03 * H, u, 8, 0.2 * L, C.SAND, 219 + i, 0.015 * L, nil, 0)
				end
			end
			for i = 0, 2 do -- its bellow
				local u = seg(t, 0.92 + 0.1 * i, 1.3 + 0.1 * i)
				if u ~= nil then
					local way = (f.fwd + UP * 0.5).Unit
					kit:ring(
						horn + way * (0.05 + 0.3 * u) * L,
						(0.04 + 0.2 * ease(u)) * L,
						0.01 * L,
						C.AMBER,
						8,
						1 - u,
						way
					)
				end
			end
			local herd = env(t, 0.95, 1.35, HIT3 + 0.2, HIT3 + 0.6)
			if herd > 0 then
				local now = f.model:GetPivot()
				local _, yaw = (now.Rotation * st.at.Rotation:Inverse()):ToOrientation()
				local on = f.fwd * math.max(0, t - HIT3) * 3.5 * L -- (on through the foes)
				-- (a length apart along the battle or across it: nearer, the shot from the side sees one blur)
				for i, o in { { 1.2, 0.5 }, { 0.3, 1.25 }, { 1.3, 1.85 } } do
					local at = now.Position - st.at.Position + f.right * st.far * o[1] * L - f.fwd * o[2] * L + on
					kit:ghost("herd" .. i, nil, at - UP * 0.04 * H, C.AMBER, 5, 0.2 * herd, 0.92, yaw)
				end
			end
			if t >= 1.45 and t < HIT3 then
				if t - st.last >= 0.09 then
					st.last = t
					local heels = S.ground(f, (f.A.wing_l + f.A.wing_r) / 2)
					table.insert(st.prints, { p = heels - f.fwd * 0.6 * L + f.right * st.far * 0.5 * L, t = t })
				end
				S.streak(f, st.trail, horn, 8, 0.03 * L, C.AMBER, 7, 0.7)
			end
			for i, m in st.prints do -- the dust they raise
				local v = (t - m.t) / 0.9
				if v < 1 then
					kit:ball(m.p + UP * (0.08 + 0.25 * v) * H, (0.1 + 0.16 * v) * L, C.SAND, 0, 0.55 * (1 - v))
					local off = f.fwd * 0.3 * L + f.right * math.sin(i * 2.4) * 0.3 * L
					kit:ball(m.p + off + UP * (0.05 + 0.2 * v) * H, (0.07 + 0.12 * v) * L, C.SAND, 0, 0.45 * (1 - v))
				end
			end
			if t >= HIT3 - 0.1 and t < HIT3 + 0.2 then -- the hook: its horn's sweep
				table.insert(st.low, horn)
			end
			local u = seg(t, HIT3 - 0.1, HIT3 + 0.7)
			if u ~= nil and #st.low >= 2 then
				kit:trail(st.low, 0.06 * L, C.AMBER, 7, 0.8 * (1 - u))
			end
			u = seg(t, HIT3, HIT3 + 0.9)
			if u ~= nil then
				S.hit(f, u, C.AMBER, 1.8, 223)
				kit:burst(f.T + UP * 0.1 * H, u, 18, 0.7 * L, C.SAND, 225, 0.03 * L, nil, 0)
				for i = 0, 5 do -- the ground they tore up
					local a = i / 6 * TAU + 0.5
					local out = f.V(math.cos(a), math.sin(a), 0) * (0.15 + 0.5 * u) * L
						+ UP * (1.6 * u - 1.8 * u * u) * H
					kit:diamond(f.T + out, 0.03 * L, 0.06 * L, C.ROCK, 0, 1 - u, t * 6 + i)
				end
			end
			local flash = env(t, 4.5, 4.62, 4.75, 4.95)
			if flash > 0 then -- its salute
				kit:star(horn, 0.2 * L * flash, C.AMBER, flash)
			end
		end,

		-- Upheaval (the Earth Rhino's ★): it charges with its horn in the ground, a furrow behind it and earth thrown off
		-- it; its heave brings the ground up under the foe in a fan of rock, stones thrown high
		["creature_rhino_earth_forge@upheaval"] = function(f)
			local t, kit, L, H = f.t, f.kit, f.L, f.H
			local st = own(f)
			if t >= 0.3 and t < HIT1 then
				local at = S.ground(f, f.A.horn)
				S.streak(f, st.trail, at + UP * 0.02 * L, 12, 0.05 * L, C.ROCK, 0, 0.9)
				S.streak(f, st.high, at + UP * 0.03 * L, 8, 0.035 * L, C.AMBER, 7, 0.8) -- (lit: brown on the ground is lost)
				kit:burst(at + UP * 0.04 * H, (t * 5) % 1, 10, 0.2 * L, C.SAND, 227, 0.015 * L, nil, 0)
			end
			local u = seg(t, HIT1 - 0.03, HIT1 + 0.75)
			if u ~= nil then
				local up = ease(math.min(1, u * 5)) * (1 - ease(math.max(0, (u - 0.65) / 0.35)))
				for i = -2, 2 do -- the fan, side-on to the battle's shot
					local lean = math.rad(20 * i)
					local base = f.T + f.fwd * i * 0.06 * L
					local h = (0.9 + 0.25 * ((i * 0.618) % 1)) * H * up
					kit:spike(base, base + (UP * math.cos(lean) + f.fwd * math.sin(lean)) * h, 0.06 * L, C.ROCK, 0, 1)
				end
				for i = 0, 6 do
					local a = i / 7 * TAU
					local out = f.V(math.cos(a), math.sin(a), 0) * (0.1 + 0.45 * u) * L
						+ UP * (2.6 * u - 2.4 * u * u) * H
					kit:diamond(f.T + out, 0.025 * L, 0.05 * L, C.ROCK, 0, 1 - u, t * 7 + i)
				end
				kit:burst(f.T + UP * 0.1 * H, u, 14, 0.5 * L, C.SAND, 229, 0.02 * L, nil, 0)
			end
			u = seg(t, HIT1, HIT1 + 0.6)
			if u ~= nil then
				S.hit(f, u, C.AMBER, 1.2, 231)
			end
		end,

		-- Earthsplitter (the Earth Rhino's ★★★): each heave of its horn brings rocks up out of the ground round it; they
		-- hang over it on the charge and are thrown down on the foes ahead of it as it leaps; where it lands the ground
		-- splits under them, a glowing crack along the battle with rock thrown up along its far lip
		["creature_rhino_earth_forge@earthsplitter"] = function(f)
			local t, kit, L, H = f.t, f.kit, f.L, f.H
			local st = own(f)
			st.far = st.far or (if near(st.home + f.right * L, st.home) then -1 else 1)
			st.rocks = st.rocks or {}
			for i, at in { 0.4, 0.84 } do -- each heave
				local u = seg(t, at, at + 0.4)
				if u ~= nil then
					local p = S.ground(f, f.A.horn)
					kit:shock(p + UP * 0.08, (0.05 + 0.45 * ease(u)) * L, 0.015 * L, C.AMBER, 1 - u)
					kit:burst(p + UP * 0.05 * H, u, 10, 0.25 * L, C.SAND, 239 + i, 0.02 * L, nil, 0)
				end
			end
			S.prints(f, st, C.AMBER, 1.45, 2.9)
			local lift = 0.45 * ease(math.clamp((t - 0.4) / 0.25, 0, 1))
				+ 0.55 * ease(math.clamp((t - 0.84) / 0.3, 0, 1))
			local now = S.ground(f, f.A.back)
			for i = 0, 4 do
				local a = i / 5 * TAU + 0.5 * t
				local r = (0.035 + 0.02 * ((i * 0.618) % 1)) * L
				local ring = Vector3.new(math.cos(a), 0, math.sin(a)) * 0.55 * L
				local risen = st.home + ring + UP * (lift * 1.2 * H - r)
				local p: Vector3 = risen
				if t >= 2.9 then -- thrown
					local from: Vector3 = st.rocks[i] or now
					local to = f.T + Vector3.new(math.cos(i * 2.4), 0, math.sin(i * 2.4)) * 0.3 * L
					local land = HIT3 - 0.14 + 0.05 * i
					local u = math.clamp((t - 2.9) / (land - 2.9), 0, 1)
					p = bez(from, (from + to) / 2 + UP * 0.8 * H, to, u * u)
					local w = seg(t, land, land + 0.4)
					if w ~= nil then
						kit:burst(to + UP * 0.1 * H, w, 6, 0.2 * L, C.ROCK, 233 + i, 0.02 * L, nil, 0)
					end
					if u >= 1 then
						continue
					end
				elseif t >= 1.45 then -- over it on the charge
					local over = now + ring * 0.6 + UP * (1.35 + 0.06 * math.sin(t * 5 + i)) * H
					p = risen:Lerp(over, ease(math.min(1, (t - 1.45) / 0.3)))
					st.rocks[i] = p
				end
				if lift > 0 then
					kit:diamond(p, r, 2.2 * r, C.ROCK, 0, 1, t * 2 + i)
					kit:orb(p, 1.7 * r, C.AMBER, 5, 0.3, false) -- (lit: dark rock before the dark castle is lost)
				end
			end
			local u = seg(t, HIT3, HIT3 + 1.3)
			if u ~= nil then -- the ground splits
				local open = ease(math.min(1, u * 6))
				local fade = 1 - ease(math.max(0, (u - 0.6) / 0.4))
				local pts = {}
				for s = -5, 5 do
					local side = if s == -5 or s == 5 then 0 elseif s % 2 == 0 then 0.03 else -0.03
					table.insert(pts, f.T + f.fwd * s * 0.22 * open * L + f.right * side * L + UP * 0.05 * H)
				end
				kit:tube(pts, 0.02 * L, C.LAVA, 7, fade)
				for s = -4, 4 do
					local base = f.T + f.fwd * s * 0.26 * open * L + f.right * st.far * 0.08 * L
					local h = (0.55 + 0.35 * ((s * 0.618) % 1)) * H * open * fade
					local lean = (UP + f.fwd * 0.25 * math.sign(s) + f.right * st.far * 0.2).Unit
					kit:spike(base, base + lean * h, 0.05 * L, C.ROCK, 0, 1)
				end
			end
			u = seg(t, HIT3, HIT3 + 0.9)
			if u ~= nil then
				S.hit(f, u, C.AMBER, 1.8, 241)
				kit:burst(f.T + UP * 0.1 * H, u, 18, 0.8 * L, C.SAND, 243, 0.03 * L, nil, 0)
			end
		end,

		-- Club Quake (decision 0184): its tail club comes down on the blow; the ground rings and throws stones, and a
		-- row of rock spikes runs from the club to the target, the last coming up under it
		creature_rhino_dino_forge = function(f)
			local t, kit, L, H = f.t, f.kit, f.L, f.H
			local st = own(f)
			if t >= 0.92 then
				st.club = st.club or S.ground(f, f.A.tail) -- (the club moves on as it hops back)
				local from = st.club :: Vector3
				local u = seg(t, 0.92, 1.5)
				if u ~= nil then
					kit:shock(from + UP * 0.08, (0.1 + 0.6 * ease(u)) * L, 0.02 * L, C.SAND, 1 - u)
					kit:burst(from + UP * 0.05 * H, u, 14, 0.35 * L, C.ROCK, 251, 0.025 * L, nil, 0)
				end
				for i = 1, 6 do -- each a little later and taller
					local v = seg(t, 0.92 + 0.04 * i, 1.6)
					if v ~= nil then
						local up = ease(math.min(1, v * 4)) * (1 - ease(math.max(0, (v - 0.6) / 0.4)))
						local base = from:Lerp(f.T, i / 6)
						kit:spike(base, base + UP * (0.15 + 0.07 * i) * up * H, (0.02 + 0.006 * i) * L, C.ROCK, 0, 1)
					end
				end
				local hit = seg(t, 1.16, 1.6)
				if hit ~= nil then
					S.hit(f, hit, C.AMBER, 1.2, 253)
				end
			end
		end,
	}
	-- The rhinos' regular attacks, two looks each to pick between ("<asset>@fx1", "@fx2"): the blow lands STRIKE
	-- seconds into the attack clip, which ends at 0.95 s; sized by how well it was pressed (`f.power`)
	local STRIKE = 0.44
	local BONE = Color3.new(0.93, 0.87, 0.72)
	local function blow(f: any): number? -- 0 on the hit to 1 as the clip ends
		return seg(f.t, STRIKE, 0.93)
	end
	local function windup(f: any): number -- up as it comes in, gone just after the hit
		return env(f.t, 0.05, 0.25, STRIKE, STRIKE + 0.08)
	end
	local function count(f: any, n: number): number
		return math.floor(n * f.power + 0.5)
	end
	local function ramp(t: number, from: number, len: number): number
		return ease(math.clamp((t - from) / len, 0, 1))
	end
	local fx: { [string]: (any) -> () } = {
		-- Horn Breaker: its horn gathers amber light as it comes in, and a great lance of amber drives up through the
		-- foe, rings thrown off along it and stone chips off the hit
		["creature_rhino_forge@fx1"] = function(f)
			local kit, s = f.kit, f.k * f.power
			local horn = f.A.horn
			local w = windup(f)
			if w > 0 then
				kit:orb(horn, 0.45 * s * w, C.AMBER, 8, w, nil, 3 * w)
				S.streak(f, own(f).trail, horn, 8, 0.4 * s, C.AMBER, 6, 0.6 * w)
			end
			local u = blow(f)
			if u ~= nil then
				local way = unit(f.fwd + UP * 0.35)
				local out = ease(math.min(1, u * 5))
				local fade = 1 - ease(math.max(0, (u - 0.35) / 0.65))
				local from = f.TC - way * 1.5 * s
				kit:spike(from, from + way * (2 + 6 * out) * s, 0.9 * s, C.AMBER, 8, fade)
				for i = 0, 2 do
					local at = f.TC + way * (0.5 + 2 * i) * out * s
					kit:ring(at, (1.6 - 0.35 * i) * s * (0.6 + 0.4 * out), 0.07 * s, C.SAND, 7, fade, way, nil, 12)
				end
				S.hit(f, u, C.AMBER, f.power, 301)
				kit:burst(f.TC, u, count(f, 10), 4 * s, C.ROCK, 303, 0.2 * f.k, 0.6, 0)
			end
		end,
		-- Thunder Stomp: three waves of sand roll along the ground from it to the foe, and where they meet a geyser of
		-- dust bursts up under it, rocks thrown high and a second ring rolling out
		["creature_rhino_forge@fx2"] = function(f)
			local kit, s, t = f.kit, f.k * f.power, f.t
			local home: Vector3 = own(f).home
			for i = 0, 2 do
				local v = seg(t, 0.14 + 0.07 * i, STRIKE + 0.04 * i)
				if v ~= nil then
					local at = home:Lerp(f.T, ease(v)) + UP * 0.15 * s
					kit:crescent(at, (1.2 + 0.5 * i) * s, 0.22 * s, C.SAND, UP, f.fwd, 6, 0.9 * math.min(1, v * 4))
					kit:ball(at + UP * 0.4 * s, 0.6 * s, C.SAND, 0, 0.4)
				end
			end
			local u = blow(f)
			if u ~= nil then
				local up = ease(math.min(1, u * 4))
				local fade = 1 - ease(math.max(0, (u - 0.5) / 0.5))
				kit:spike(f.T, f.T + UP * 1.3 * f.H * f.power * up, 0.8 * s, C.SAND, 2, 0.8 * fade)
				for i = 0, 5 do
					local a = i / 6 * TAU + 0.4
					local d = f.V(math.cos(a), math.sin(a), 0)
					kit:ball(
						f.T + d * (0.5 + 1.2 * u) * s + UP * (0.3 + 1.1 * u) * f.H,
						(0.5 + 0.5 * u) * s,
						C.SAND,
						0,
						0.6 * (1 - u)
					)
					local out = d * (0.6 + 2.6 * u) * s + UP * math.max(0, 2.4 * u - 2.6 * u * u) * f.H
					kit:diamond(f.T + out + UP * 0.3 * s, 0.3 * s, 0.7 * s, C.ROCK, 0, 1 - u, t * 7 + i)
				end
				S.hit(f, u, C.AMBER, f.power, 305)
				local late = seg(t, STRIKE + 0.12, 0.93)
				if late ~= nil then
					kit:shock(f.T + UP * 0.08, (0.5 + 5 * ease(late)) * s, 0.1 * s, C.SAND, 1 - late)
				end
			end
		end,

		-- Magma Gore: its horn takes fire, and its hook tears an arc of fire up through the foe; gobs of lava are flung
		-- off it, flames stand along the cut and a pool of lava is left under it
		["creature_rhino_lava_forge@fx1"] = function(f)
			local kit, s = f.kit, f.k * f.power
			local horn = f.A.horn
			local w = windup(f)
			if w > 0 then
				kit:orb(horn, 0.5 * s * w, C.FIRE, 8, w, nil, 3 * w)
				S.streak(f, own(f).trail, horn, 8, 0.45 * s, C.FIRE, 6, 0.6 * w)
			end
			local u = blow(f)
			if u ~= nil then
				local sweep = ease(math.min(1, u * 4))
				local fade = 1 - ease(math.max(0, (u - 0.35) / 0.65))
				local at = f.TC + UP * 0.6 * s * sweep
				local facing = unit(f.fwd * 0.5 + UP)
				kit:crescent(at, (1.4 + 1.2 * sweep) * s, 0.35 * s, C.FIRE, f.right, facing, 8, fade)
				kit:crescent(at, (1.0 + 0.9 * sweep) * s, 0.18 * s, C.YELLOW, f.right, facing, 9, fade)
				for i = 0, count(f, 6) - 1 do -- gobs of lava
					local q = f.TC
						+ f.fwd * (i - 2.5) * 0.9 * s * u
						+ f.right * math.sin(i * 2.4) * 0.6 * s * u
						+ UP * math.max(-0.2, 3.2 * u - 3.6 * u * u) * f.H * (0.6 + 0.1 * i)
					kit:ball(q, 0.3 * s, C.ROCK, 0, 1 - u)
					kit:orb(q, 0.38 * s, C.LAVA, 6, 0.7 * (1 - u), false)
				end
				for j = -2, 2 do -- flames along the cut
					local base = f.T + f.fwd * j * 0.7 * s
					local h = (0.8 + 0.3 * ((j * 0.618) % 1)) * f.H * math.sin(math.pi * math.min(1, u * 1.5))
					kit:spike(base, base + UP * h, 0.3 * s, C.FIRE, 6, 0.7 * (1 - u))
				end
				kit:disc(f.T, 1.6 * s * ease(math.min(1, u * 3)), C.LAVA, 4, 0.8 * (1 - u))
				kit:star(f.TC, 3.5 * s * (0.6 + 0.4 * sweep), C.YELLOW, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.6 + 4 * ease(u)) * s, 0.1 * s, C.FIRE, 1 - u)
				kit:light(f.TC, C.FIRE, 8 * f.power * (1 - u))
			end
		end,
		-- Cinder Rain: the ground under the foe glows, and three burning rocks fall out of the sky on it one after
		-- another, each landing in a burst of fire and a ring
		["creature_rhino_lava_forge@fx2"] = function(f)
			local kit, s, t = f.kit, f.k * f.power, f.t
			local w = windup(f)
			if w > 0 then
				kit:disc(f.T, 1.8 * s * w, C.LAVA, 3, 0.45 * w)
			end
			for i, along in { 0, -1.4, 1.2 } do
				local land = STRIKE + 0.09 * (i - 1)
				local size = if i == 1 then 1 else 0.7
				local to = f.T + f.fwd * along * s
				local from = to + (UP - f.fwd * 0.45 + f.right * 0.2 * (i - 2)) * f.sky
				local fall = seg(t, land - 0.3, land)
				if fall ~= nil then
					local p = from:Lerp(to + UP * 0.6 * s, fall * fall)
					kit:ball(p, 0.9 * size * s, C.ROCK, 0)
					kit:orb(p, 1.1 * size * s, C.FIRE, 6, 0.8, false)
					kit:beam(p, p + unit(from - to) * 4 * s, 0.45 * size * s, C.FIRE, 6, 0.6)
				end
				local v = seg(t, land, math.min(land + 0.42, 0.93))
				if v ~= nil then
					kit:orb(
						to + UP * 0.5 * s,
						(0.8 + 1.8 * ease(math.min(1, v * 3))) * size * s,
						C.LAVA,
						6,
						0.8 * (1 - v) ^ 2
					)
					kit:spike(
						to,
						to + UP * 1.5 * f.H * size * math.sin(math.pi * math.min(1, v * 1.3)),
						0.5 * s,
						C.FIRE,
						6,
						0.7 * (1 - v)
					)
					kit:burst(to + UP * 0.3 * s, v, count(f, 8), 3 * s, C.EMBER, 306 + i, 0.14 * f.k, 0.9)
					if i == 1 then
						kit:star(f.TC, 4 * s * (0.6 + 0.4 * ease(math.min(1, v * 4))), C.YELLOW, (1 - v) ^ 1.5)
						kit:shock(to + UP * 0.08, (0.6 + 4.5 * ease(v)) * s, 0.1 * s, C.FIRE, 1 - v)
						kit:light(f.TC, C.LAVA, 9 * f.power * (1 - v))
					else
						kit:ring(to + UP * 0.1, (0.4 + 3 * ease(v)) * s, 0.08 * s, C.FIRE, 6, 1 - v, nil, nil, 12)
					end
				end
			end
		end,

		-- Prism Fangs: seven shards of crystal, one of each colour, form in an arch over the foe and stab in on it
		-- together; they shatter in a white flash and their pieces fly out
		["creature_rhino_crystal_forge@fx1"] = function(f)
			local kit, s, t = f.kit, f.k * f.power, f.t
			local shut = ramp(t, STRIKE - 0.08, 0.08)
			local u = blow(f)
			for n, rgb in S.RAINBOW do
				local a = (n - 1) / 6 * math.pi
				local d = f.fwd * math.cos(a) + UP * math.sin(a) + f.right * 0.25 * ((n % 2) - 0.5)
				if u == nil then
					local grown = env(t, 0.03 + 0.03 * n, 0.18 + 0.03 * n, 1, 2)
					if grown > 0 then
						local r = 3.6 * s * (1 - 0.8 * shut)
						kit:diamond(f.TC + d * r, 0.28 * s * grown, 1.6 * s * grown, rgb, 7, 1, nil, d)
					end
				else
					local q = f.TC + d * (0.6 + 4.5 * ease(u)) * s
					kit:diamond(q, 0.2 * s, 0.7 * s, rgb, 7, 1 - u, t * 9 + n, d)
					kit:burst(f.TC, u, 2, 4.5 * s, rgb, 310 + n, 0.16 * f.k, 0.8)
				end
			end
			if u ~= nil then
				kit:star(f.TC, 4.5 * s * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.WHITE, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.6 + 4.5 * ease(u)) * s, 0.1 * s, C.DIAMOND, 1 - u)
				kit:light(f.TC, C.DIAMOND, 9 * f.power * (1 - u))
			end
		end,
		-- Prism Split: a great crystal forms high over the foe; its horn fires a white beam up into it, which splits
		-- into seven beams of colour that rake down round the foe, a crystal sprouting where each lands
		["creature_rhino_crystal_forge@fx2"] = function(f)
			local kit, s, t = f.kit, f.k * f.power, f.t
			local top = f.T + UP * 0.75 * f.sky
			local g = env(t, 0.05, 0.3, 0.7, 0.9)
			if g > 0 then
				kit:diamond(top, 0.9 * s * g, 2.6 * s * g, C.DIAMOND, 7, 1, t * 3)
				kit:light(top, C.DIAMOND, 4 * g)
			end
			local shot = env(t, 0.24, 0.34, 0.6, 0.75)
			if shot > 0 then
				kit:beam(f.A.horn, top, 0.14 * s, C.WHITE, 9, shot)
			end
			local reach = ramp(t, STRIKE - 0.08, 0.08)
			local fade = 1 - ramp(t, 0.62, 0.3)
			local u = blow(f)
			if reach > 0 and fade > 0 then
				for n, rgb in S.RAINBOW do
					local to = f.T + f.fwd * (n - 4) * 0.9 * s + f.right * ((n % 2) - 0.5) * 0.8 * s
					kit:beam(top, top:Lerp(to, reach), 0.16 * s, rgb, 8, fade, false)
					if u ~= nil then
						local up = ease(math.min(1, u * 5))
						kit:spike(to, to + UP * (1.8 + 0.5 * (n % 3)) * s * up, 0.3 * s, rgb, 6, fade)
						kit:burst(to + UP * 0.2 * s, u, 2, 2.5 * s, rgb, 320 + n, 0.14 * f.k, 0.9)
					end
				end
			end
			if u ~= nil then
				kit:star(f.TC, 4 * s * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.WHITE, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.6 + 4.5 * ease(u)) * s, 0.1 * s, C.DIAMOND, 1 - u)
				kit:light(f.TC, C.WHITE, 8 * f.power * (1 - u))
			end
		end,

		-- Boulder Toss: it heaves a boulder out of the ground, which flies in a high arc and comes down on the foe; it
		-- breaks apart on it, its pieces thrown wide, and the ground cracks under the blow
		["creature_rhino_earth_forge@fx1"] = function(f)
			local kit, s, t = f.kit, f.k * f.power, f.t
			local st = own(f)
			local start: Vector3 = st.home + f.fwd * 0.6 * f.L
			local dust = seg(t, 0.08, 0.4)
			if dust ~= nil then
				kit:burst(start + UP * 0.2 * s, dust, count(f, 8), 2.5 * s, C.SAND, 331, 0.2 * f.k, 0.8, 0)
				kit:shock(start + UP * 0.08, (0.4 + 2.5 * ease(dust)) * s, 0.07 * s, C.AMBER, 1 - dust)
			end
			local v = seg(t, 0.08, STRIKE)
			if v ~= nil then
				local p = bez(start, (start + f.TC) / 2 + UP * 2.2 * f.H, f.TC, v ^ 1.5)
				kit:ball(p, 0.9 * s, C.ROCK, 0)
				for i = 0, 2 do
					local a = i / 3 * TAU + t * 6
					kit:ball(p + (f.fwd * math.cos(a) + UP * math.sin(a)) * 0.6 * s, 0.5 * s, C.ROCK, 0)
				end
				kit:orb(p, 1.3 * s, C.AMBER, 5, 0.3, false)
				S.streak(f, st.trail, p, 8, 0.7 * s, C.SAND, 2, 0.5)
			end
			local u = blow(f)
			if u ~= nil then
				for i = 0, 7 do -- its pieces
					local a = i / 8 * TAU + 0.3
					local out = (f.fwd * math.cos(a) + f.right * 0.5 * math.sin(a * 2)) * (0.8 + 3.5 * u) * s
						+ UP * math.max(-0.1, (1.2 + math.sin(a)) * (1.6 * u - 1.8 * u * u)) * f.H
					kit:diamond(f.TC + out, 0.35 * s, 0.8 * s, C.ROCK, 0, 1 - u, t * 8 + i)
				end
				for i = 0, 4 do
					kit:ball(
						f.T + f.fwd * (i - 2) * 0.9 * s + UP * (0.4 + 0.9 * u) * s,
						(0.6 + 0.6 * u) * s,
						C.SAND,
						0,
						0.5 * (1 - u)
					)
				end
				local run = ease(math.min(1, u * 5))
				for j = 0, 3 do -- cracks
					local a = j / 4 * TAU + 0.5
					local pts = {}
					for n = 0, 4 do
						local r = n / 4 * 4.5 * s * run
						table.insert(
							pts,
							f.T + f.V(math.cos(a + 0.2 * math.sin(n * 1.9 + j)) * r, math.sin(a) * r, 0.06)
						)
					end
					kit:tube(pts, 0.1 * s, C.LAVA, 6, 1 - u)
				end
				S.hit(f, u, C.AMBER, f.power, 333)
			end
		end,
		-- Stone Jaws: two slabs of rock break out of the ground before and behind the foe and slam shut on it, dust and
		-- chips thrown off where they meet, then sink back
		["creature_rhino_earth_forge@fx2"] = function(f)
			local kit, s, t = f.kit, f.k * f.power, f.t
			local shut = ramp(t, STRIKE - 0.07, 0.07)
			local tall = math.max(f.H, 2 * (f.TC - f.T).Y) * 1.1 * ramp(t, 0.12, 0.2) * (1 - ramp(t, 0.7, 0.22))
			local gap = (2.8 - 2.2 * shut) * s
			if tall > 0.05 then
				for side = -1, 1, 2 do
					local centre = f.T + f.fwd * side * gap + UP * tall / 2
					kit:box(centre, { 2.8 * s, 1.0 * s, tall }, C.ROCK, 0, 1)
					kit:box(centre - f.fwd * side * 0.52 * s, { 2.4 * s, 0.08 * s, tall * 0.8 }, C.AMBER, 6, 0.6)
					for j = -1, 1 do -- its teeth
						local base = centre + UP * tall / 2 + f.right * j * 0.9 * s
						kit:spike(base, base + UP * 0.8 * s - f.fwd * side * 0.4 * s, 0.4 * s, C.ROCK, 0, 1)
					end
					local dust = seg(t, 0.12, 0.42)
					if dust ~= nil then
						kit:burst(
							centre - UP * tall / 2,
							dust,
							count(f, 5),
							2 * s,
							C.SAND,
							340 + side,
							0.18 * f.k,
							0.8,
							0
						)
					end
				end
			end
			local u = blow(f)
			if u ~= nil then
				S.hit(f, u, C.AMBER, f.power, 343)
				kit:ring(f.TC, (0.6 + 4 * ease(u)) * s, 0.1 * s, C.SAND, 6, 1 - u, f.fwd, nil, 12)
				kit:burst(f.TC, u, count(f, 12), 4 * s, C.ROCK, 345, 0.2 * f.k, 0.8, 0)
				for i = 0, 3 do
					kit:ball(
						f.TC + f.right * (i - 1.5) * 0.8 * s + UP * (0.5 + 1.5 * u) * s,
						(0.6 + 0.7 * u) * s,
						C.SAND,
						0,
						0.5 * (1 - u)
					)
				end
			end
		end,

		-- Sunbreaker (the Molten Sun Rhino's, the grandest): a sun with six rays burns over its horn as molten ground
		-- glows under it; its horn fires a wide beam of sun through the foe and on past it, rings rolling down it, as a
		-- pillar of molten sun stands up under the foe and molten cracks run out from it
		["creature_rhino_sahara_forge@fx1"] = function(f)
			local kit, s, t = f.kit, f.k * f.power, f.t
			local horn = f.A.horn
			local w = windup(f)
			if w > 0 then
				local p = horn + UP * 1.2 * s
				kit:orb(p, 0.9 * s * w, C.SUN, 9, w, nil, 5 * w)
				for i = 0, 5 do
					local a = t * 3 + i / 6 * TAU
					local d = f.V(0, math.cos(a), math.sin(a))
					kit:spike(p + d * 1.0 * s * w, p + d * (2 + 0.4 * (i % 2)) * s * w, 0.16 * s, C.YELLOW, 8, w)
				end
				kit:disc(S.ground(f, horn), 2.4 * s * w, C.LAVA, 3, 0.5 * w)
			end
			local u = blow(f)
			if u ~= nil then
				local dir = unit(f.TC - horn)
				dir = if dir.Magnitude > 0.5 then dir else f.fwd
				local out = ease(math.min(1, u * 6))
				local fade = 1 - ease(math.max(0, (u - 0.3) / 0.6))
				local far = f.TC + dir * 5 * s * out
				kit:beam(horn, far, 0.9 * s * fade, C.SUN, 10, fade)
				for i = 0, 2 do
					local at = horn:Lerp(far, (u * 2.5 + i / 3) % 1)
					kit:ring(at, 1.7 * s, 0.07 * s, C.YELLOW, 9, fade, dir, nil, 12)
				end
				local rise = ease(math.min(1, u * 4)) * (1 - ease(math.max(0, (u - 0.5) / 0.5)))
				kit:beam(f.T, f.T + UP * f.sky * rise, 1.2 * s, C.LAVA, 8, rise)
				kit:beam(f.T, f.T + UP * f.sky * rise, 0.6 * s, C.YELLOW, 10, rise)
				for j = 0, 5 do -- molten cracks
					local a = j / 6 * TAU + 0.3
					local pts = {}
					for n = 0, 3 do
						local r = n / 3 * 5.5 * s * out
						table.insert(
							pts,
							f.T + f.V(math.cos(a + 0.25 * math.sin(n * 1.7 + j)) * r, math.sin(a) * r, 0.06)
						)
					end
					kit:tube(pts, 0.12 * s, C.LAVA, 8, 1 - u)
				end
				kit:star(f.TC, 6 * s * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.SUN, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (1 + 7 * ease(u)) * s, 0.12 * s, C.SUN, 1 - u)
				kit:ring(f.T + UP * 0.1, (0.5 + 4 * ease(u)) * s, 0.1 * s, C.YELLOW, 8, 1 - u, nil, nil, 16)
				kit:burst(f.TC, u, count(f, 14), 6 * s, C.GOLD, 351, 0.18 * f.k, 0.8)
				kit:light(f.TC, C.SUN, 14 * f.power * (1 - u))
			end
		end,
		-- Daybreak (the Molten Sun Rhino's): a sun with turning rays forms high in the sky and falls on the foe; where it
		-- lands a crown of sun spikes bursts out along the ground, a dome of light swells, a great ring opens upright
		-- round it and embers climb
		["creature_rhino_sahara_forge@fx2"] = function(f)
			local kit, s, t = f.kit, f.k * f.power, f.t
			local top = f.T + UP * f.sky - f.fwd * 0.3 * f.sky
			local form = ramp(t, 0.05, 0.2)
			if t < STRIKE and form > 0 then
				local fall = seg(t, 0.28, STRIKE)
				local p = if fall ~= nil then top:Lerp(f.TC, fall * fall) else top
				local R = 1.6 * s * form
				kit:orb(p, R, C.SUN, 9, 1, nil, 6)
				for i = 0, 7 do
					local a = t * 4 + i / 8 * TAU
					local d = f.V(0, math.cos(a), math.sin(a))
					kit:spike(p + d * R * 1.05, p + d * R * (2 + 0.3 * (i % 2)), 0.17 * R, C.YELLOW, 8, form)
				end
				if fall ~= nil then
					kit:beam(p, p + unit(top - f.TC) * 5 * s * fall, 0.8 * s, C.LAVA, 6, 0.5)
				end
				kit:disc(f.T, 2.5 * s * form, C.SUN, 3, 0.4 * form)
			end
			local u = blow(f)
			if u ~= nil then
				local out = ease(math.min(1, u * 5))
				local fade = 1 - ease(math.max(0, (u - 0.4) / 0.6))
				for i = 0, 11 do -- the crown
					local a = i / 12 * TAU
					local d = f.V(math.cos(a), math.sin(a), 0)
					kit:spike(
						f.T + d * 0.8 * s,
						f.T + (d + UP * 0.45) * (2 + 5 * out) * s,
						0.55 * s,
						if i % 2 == 1 then C.SUN else C.LAVA,
						8,
						fade
					)
				end
				kit:orb(f.TC, (1 + 4 * ease(math.min(1, u * 3))) * s, C.SUN, 7, 0.7 * (1 - u) ^ 2, false)
				kit:ring(f.TC, (1 + 6 * ease(u)) * s, 0.12 * s, C.YELLOW, 9, 1 - u, f.right, nil, 16)
				kit:shock(f.T + UP * 0.08, (1 + 7 * ease(u)) * s, 0.12 * s, C.SUN, 1 - u)
				kit:star(f.TC, 7 * s * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.YELLOW, (1 - u) ^ 1.5)
				kit:burst(f.TC, u, count(f, 14), 6 * s, C.GOLD, 353, 0.18 * f.k, 1.2)
				for i = 0, 7 do -- embers climbing
					local a = i * 2.4
					local at = f.T + f.V(math.cos(a), math.sin(a), 0) * (1 + 0.3 * i) * s
					kit:spark(at + UP * (0.5 + i * 0.25) * u * f.H * 1.5, 0.16 * f.k, C.EMBER, 8, 1 - u)
				end
				kit:disc(f.T, 3 * s, C.LAVA, 4, 0.7 * (1 - u))
				kit:light(f.TC, C.SUN, 14 * f.power * (1 - u))
			end
		end,

		-- Club Smash (the Ankylo Rhino's): its tail club glows amber and trails bone-white as it comes in, and a great
		-- club of bone swings down out of the air on the foe; shards of bone and embers fly, and rock stands up in a
		-- ring round the dent
		["creature_rhino_dino_forge@fx1"] = function(f)
			local kit, s, t = f.kit, f.k * f.power, f.t
			local st = own(f)
			local w = windup(f)
			if w > 0 then
				kit:orb(f.A.tail, 0.5 * s * w, C.AMBER, 7, 0.8 * w, false, 3 * w)
				S.streak(f, st.trail, f.A.tail, 10, 0.5 * s, BONE, 5, 0.6 * w)
			end
			local v = seg(t, STRIKE - 0.16, STRIKE)
			if v ~= nil then
				local from = f.TC + UP * 2.2 * f.H - f.fwd * 2.5 * s
				local p = bez(from, f.TC + UP * 2.6 * f.H + f.fwd * 1.5 * s, f.TC, v * v)
				kit:ball(p, 1.1 * s, BONE, 2)
				kit:orb(p, 1.5 * s, C.AMBER, 6, 0.5, false)
				for i = 0, 5 do -- its knobs
					local a = i / 6 * TAU + t * 5
					local d = f.fwd * math.cos(a) + UP * math.sin(a)
					kit:spike(p + d * 0.8 * s, p + d * 1.9 * s, 0.4 * s, BONE, 2, 1)
				end
				S.streak(f, st.low, p, 8, 1.0 * s, C.AMBER, 6, 0.7)
			end
			local u = blow(f)
			if u ~= nil then
				if #st.low >= 2 then
					kit:trail(st.low, 1.0 * s, C.AMBER, 6, 0.7 * (1 - math.min(1, u * 2.5)))
				end
				for i = 0, 7 do -- shards of bone
					local a = i / 8 * TAU + 0.2
					local out = f.V(math.cos(a), math.sin(a), 0) * (0.6 + 3.2 * u) * s
						+ UP * math.max(-0.1, 2.2 * u - 2.4 * u * u) * f.H * (0.6 + 0.4 * ((i * 0.618) % 1))
					kit:diamond(f.TC + out, 0.2 * s, 0.9 * s, BONE, 2, 1 - u, t * 9 + i)
				end
				local up = ease(math.min(1, u * 5)) * (1 - ease(math.max(0, (u - 0.6) / 0.4)))
				for i = 0, 5 do -- the dent's rim
					local a = i / 6 * TAU + 0.5
					local d = f.V(math.cos(a), math.sin(a), 0)
					kit:spike(f.T + d * 1.6 * s, f.T + d * 2.4 * s + UP * 1.6 * s * up, 0.45 * s, C.ROCK, 0, 1)
				end
				kit:disc(f.T, 1.6 * s, C.AMBER, 4, 0.6 * (1 - u))
				kit:burst(f.TC, u, count(f, 10), 4 * s, C.EMBER, 361, 0.14 * f.k, 1.2)
				S.hit(f, u, C.AMBER, f.power, 363)
			end
		end,
		-- Fossil Cage (the Ankylo Rhino's): a row of great ribs of bone grows out of the ground on both sides of the foe
		-- and snaps shut over it, amber burning inside and embers climbing through them; the ribs crumble away
		["creature_rhino_dino_forge@fx2"] = function(f)
			local kit, s, t = f.kit, f.k * f.power, f.t
			local rise = ramp(t, 0.1, 0.24)
			local shut = ramp(t, STRIKE - 0.08, 0.08)
			local gone = 1 - ramp(t, 0.7, 0.22)
			if rise > 0 and gone > 0 then
				local R = math.max(2.2 * s, 1.2 * (f.TC - f.T).Y)
				local sweep = rise * (0.5 + 0.45 * shut) * math.pi / 2
				for i = -2, 2 do
					local base = f.T + f.fwd * i * 0.9 * s
					local size = 1 - 0.12 * math.abs(i)
					for side = -1, 1, 2 do
						local pts = {}
						for j = 0, 5 do
							local a = j / 5 * sweep
							table.insert(
								pts,
								base
									+ f.right * side * R * size * math.cos(a)
									+ UP * R * 1.5 * size * math.sin(a)
									+ f.fwd * 0.5 * s * math.sin(a) * math.sign(i)
							)
						end
						kit:tube(pts, 0.24 * s, BONE, 2, gone, false, function(along: number)
							return 1 - 0.6 * along
						end)
					end
				end
				kit:orb(f.TC, 1.2 * s * shut, C.AMBER, 6, 0.5 * shut * gone, false)
				for i = 0, 7 do -- embers climbing through them
					local a = i * 2.4
					local lift = (t * 1.6 + i * 0.137) % 1
					kit:spark(
						f.T + f.V(math.cos(a) * 0.6, math.sin(a) * 1.6, 0) * s + UP * lift * 1.6 * R,
						0.14 * f.k,
						C.EMBER,
						8,
						rise * gone * (1 - lift)
					)
				end
			end
			local u = blow(f)
			if u ~= nil then
				S.hit(f, u, C.AMBER, f.power, 365)
				kit:burst(f.TC, u, count(f, 10), 4 * s, BONE, 367, 0.2 * f.k, 0.8, 2)
				kit:disc(f.T, 2 * s, C.AMBER, 4, 0.6 * (1 - u))
			end
		end,

		-- Abyssal Bite (the Anglerfish Rhino's): its lure lights and a second light drifts on a thread before the foe
		-- over a pool of dark water; two rows of long glowing teeth open above and below it and snap shut on it in a
		-- spray of bubbles
		["creature_rhino_ocean_forge@fx1"] = function(f)
			local kit, s, t = f.kit, f.k * f.power, f.t
			local lure = f.A.horn
			local w = windup(f)
			if w > 0 then
				local bait = f.TC + UP * 1.2 * s - f.fwd * 1.0 * s
				kit:orb(lure, 0.4 * s * w, C.TURQ, 9, w, nil, 4 * w)
				kit:orb(bait, 0.3 * s * w * (1 + 0.2 * math.sin(t * 30)), C.TURQ, 9, w, nil, 3 * w)
				kit:beam(lure, bait, 0.04 * s, C.AQUA, 6, 0.5 * w, false)
				kit:disc(f.T, 2.6 * s * w, C.DARK, 0, 0.6 * w)
			end
			local open = ramp(t, 0.2, 0.14) * (1 - ramp(t, 0.6, 0.3))
			if open > 0 then
				local shut = ramp(t, STRIKE - 0.06, 0.06)
				local gap = (2.6 - 2.2 * shut) * s
				local floor = (f.TC - f.T).Y
				local upper, lower = {}, {}
				for j = -3, 3 do
					local curve = 1 - (j / 3) ^ 2 * 0.35
					local mid = f.TC + f.fwd * j * 0.55 * s + f.right * ((j % 2) - 0.5) * 0.5 * s
					local top = mid + UP * gap * curve
					local bottom = mid - UP * math.min(gap * curve, floor)
					kit:spike(top, top - UP * 1.6 * s * open * curve, 0.28 * s, C.TURQ, 8, open)
					kit:spike(bottom, bottom + UP * 1.6 * s * open * curve, 0.28 * s, C.TURQ, 8, open)
					table.insert(upper, top)
					table.insert(lower, bottom)
				end
				kit:tube(upper, 0.2 * s, C.SEA, 4, open)
				kit:tube(lower, 0.2 * s, C.SEA, 4, open)
			end
			local u = blow(f)
			if u ~= nil then
				kit:star(f.TC, 4 * s * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.TURQ, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.6 + 4.5 * ease(u)) * s, 0.1 * s, C.SEA, 1 - u)
				kit:ring(f.TC, (0.6 + 3 * ease(u)) * s, 0.1 * s, C.AQUA, 7, 1 - u, f.right, nil, 16)
				kit:burst(f.TC, u, count(f, 12), 4 * s, C.AQUA, 371, 0.16 * f.k, 1.4)
				kit:light(f.TC, C.TURQ, 9 * f.power * (1 - u))
			end
		end,
		-- Trench Maelstrom (the Anglerfish Rhino's): dark water opens under the foe and turns, currents winding up
		-- round it with lure lights circling in them and bubbles rising; on the blow the whirl shoots up into a
		-- column of water
		["creature_rhino_ocean_forge@fx2"] = function(f)
			local kit, s, t = f.kit, f.k * f.power, f.t
			local g = env(t, 0.05, 0.3, 0.7, 0.92)
			if g > 0 then
				local tall = f.H * (0.4 + 1.8 * ramp(t, STRIKE, 0.1)) * g
				kit:orb(f.A.horn, 0.35 * s * g, C.TURQ, 9, g, nil, 3 * g)
				kit:disc(f.T, 2.8 * s * g, C.DARK, 0, 0.7 * g)
				for i = 0, 2 do
					local a = t * 8 + i * 2.1
					kit:ring(
						f.T + UP * 0.1,
						(2.6 - 0.6 * i) * s * g,
						0.1 * s,
						C.SEA,
						6,
						0.8 * g,
						UP,
						{ a, a + 2.2 },
						24
					)
				end
				kit:vortex(f.T, 2.2 * s * g, tall, C.AQUA, t, 4, 5, 0.6 * g, 1.4, 0.14 * s)
				for i = 0, 2 do -- lure lights in the currents
					local a = t * 9 + i / 3 * TAU
					local lift = 0.25 + 0.25 * i
					kit:orb(
						f.T + f.V(math.cos(a), math.sin(a), 0) * 2.2 * s * g * (0.35 + 0.65 * lift) + UP * lift * tall,
						0.25 * s,
						C.TURQ,
						9,
						g
					)
				end
				for i = 0, 9 do -- bubbles
					local a = i * 2.4
					local lift = (t * 1.8 + i * 0.137) % 1
					kit:spark(
						f.T + f.V(math.cos(a), math.sin(a), 0) * (0.4 + 0.15 * i) * s + UP * lift * (tall + f.H * 0.5),
						0.12 * f.k,
						C.AQUA,
						8,
						g * (1 - lift)
					)
				end
			end
			local u = blow(f)
			if u ~= nil then
				local rise = ease(math.min(1, u * 5)) * (1 - ease(math.max(0, (u - 0.45) / 0.55)))
				kit:beam(f.T, f.T + UP * 2.4 * f.H * rise, 1.0 * s, C.SEA, 6, 0.7 * rise, false)
				kit:beam(f.T, f.T + UP * 2.2 * f.H * rise, 0.45 * s, C.AQUA, 8, 0.8 * rise, false)
				kit:star(f.TC, 4 * s * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.TURQ, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.6 + 5 * ease(u)) * s, 0.1 * s, C.AQUA, 1 - u)
				kit:burst(f.T + UP * 1.5 * f.H * rise, u, count(f, 14), 4.5 * s, C.AQUA, 373, 0.16 * f.k, 1.6)
				kit:light(f.TC, C.SEA, 9 * f.power * (1 - u))
			end
		end,
	}
	for key, draw in fx do
		spells[key] = draw
	end
	-- (its two charges are the Rhino's own, and so are their effects)
	for _, name in { "shouldercharge", "stampede" } do
		spells[`creature_rhino_dino_forge@{name}`] = spells[`creature_rhino_forge@{name}`]
	end
	return spells
end
