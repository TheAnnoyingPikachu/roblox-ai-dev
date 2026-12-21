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
	-- (its two charges are the Rhino's own, and so are their effects)
	for _, name in { "shouldercharge", "stampede" } do
		spells[`creature_rhino_dino_forge@{name}`] = spells[`creature_rhino_forge@{name}`]
	end
	return spells
end
