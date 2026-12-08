--!strict
-- The cheetahs' spells (magic.py's cheetah and its variants). Drawn afresh each frame: see Spells.
return function(S: any)
	local C, Z, ease, seg, env = S.C, S.Z, S.ease, S.seg, S.env

	-- the staged power attacks' (STATION-277): their books' hits, which the server times its hits by
	local RAKE, STORM = 19 / 24, 82 / 24
	local UP = Vector3.yAxis
	local CLOUD = Color3.new(0.42, 0.36, 0.75)
	local staged: { [any]: any } = setmetatable({}, { __mode = "k" }) -- each cast's own: where it began, its prints
	-- the bolts that fall round the foes after Stormbreak's: seconds after it, across and back from them (its lengths)
	local BOLTS = { { 0.22, 0.35, -0.2 }, { 0.42, -0.4, 0.1 }, { 0.62, 0.15, 0.4 }, { 0.8, -0.2, -0.35 } }

	return {
		-- Wind Blades: two quick swipes send crescents of wind at the target, then a double swipe sends a big one at the
		-- impact
		cheetah = function(f)
			local k, t = f.k, f.t
			local blades = {
				{ t0 = 0.5, paw = "paw_r", tilt = 0.6 },
				{ t0 = 0.7, paw = "paw_l", tilt = -0.6 },
				{ t0 = 0.86, paw = "paw_l", tilt = 0.0 },
			}
			for n, blade in blades do
				local i, t0, tilt = n - 1, blade.t0, blade.tilt
				local big = if i == 2 then 1.7 else 1.0
				local t1 = t0 + (if i < 2 then 0.18 else S.IMPACT - 0.86 + 0.0001)
				local a = f.mid + f.V(0, -0.45 * f.L, 0.1 * f.H)
				local u = seg(t, t0, t1)
				if u ~= nil then
					local p = a:Lerp(f.TC, ease(u))
					f.kit:crescent(
						p,
						1.3 * big * k,
						0.13 * big * k,
						C.MINT,
						f.V(math.sin(tilt), 0, math.cos(tilt)),
						f.V(0, -1, 0),
						7
					)
					local pts = {}
					for j = 0, 5 do
						table.insert(pts, a:Lerp(f.TC, ease(math.max(0, u - j * 0.08))))
					end
					f.kit:trail(pts, 0.45 * big * k, C.MINT, 2, 0.2)
				end
				local h = seg(t, t1, t1 + 0.3)
				if h ~= nil then -- a slash mark on the target
					local d = if i < 2 then f.V(0.7, 0, if i ~= 1 then 0.7 else -0.7).Unit else f.V(1, 0, 0)
					f.kit:tube(
						{
							f.TC - d * 1.6 * big * k + f.V(0, -0.4, 0),
							f.TC + d * 1.6 * big * k + f.V(0, -0.4, 0),
						},
						0.1 * big * k,
						C.WHITE,
						9,
						1 - h,
						nil,
						function(x: number)
							return math.sin(math.pi * x)
						end
					)
				end
			end
			S.impact(f, C.MINT, 3, 15, nil, false)
		end,

		-- Chain Lightning: lightning crackles at its tail tip, then a bolt leaps to the target and chains on to two more
		-- behind it
		creature_cheetah_lightning_forge = function(f)
			local k, t = f.k, f.t
			local tail = f.A.tail
			f.kit:aura(C.YELLOW, 0.15 * env(t, 0.25, 0.4, 0.86, 0.95), 6)
			if 0.3 <= t and t <= 0.86 then -- crackling at the tail tip
				for j = 0, 1 do
					f.kit:bolt(
						tail,
						tail + f.V(math.sin(t * 40 + j), math.cos(t * 33 + j), 0.8) * 1.2 * k,
						C.YELLOW,
						0.05 * k,
						0.25,
						4,
						math.floor(t * 24) + j
					)
				end
				f.kit:orb(tail, 0.35 * k, C.YELLOW, 8, 1, nil, 2)
			end
			local apex = f.mid + f.V(0, -0.2 * f.L, 1.3 * f.H)
			local hops = {
				{ t0 = 0.84, a = tail, b = apex },
				{ t0 = 0.86, a = apex, b = f.TC },
				{ t0 = S.IMPACT + 0.06, a = f.TC, b = f.T + f.V(3.5, -4, 0) * k },
				{ t0 = S.IMPACT + 0.14, a = f.T + f.V(3.5, -4, 0) * k, b = f.T + f.V(-3.5, -6, 0) * k },
			}
			for n, hop in hops do
				local i, t0, a, b = n - 1, hop.t0, hop.a, hop.b
				local u = seg(t, t0, t0 + 0.2)
				if u ~= nil then
					f.kit:bolt(a, b, C.YELLOW, 0.13 * k, 0.12, nil, math.floor(t * 30) + i, nil, 1 - u * 0.5, 2)
					f.kit:light(b, C.YELLOW, 6)
				end
				if i > 1 then
					local h = seg(t, t0, t0 + 0.4)
					if h ~= nil then
						f.kit:ring(b + Z(0.1), (0.4 + 2 * h) * k, 0.1 * k, C.YELLOW, 7, 1 - h)
						f.kit:burst(b, h, 8, 2 * k, C.YELLOW, 61 + i, 0.12 * k)
					end
				end
			end
			S.impact(f, C.YELLOW, 3.5, 63)
		end,

		-- Thunderhead: a storm cloud boils up over its back, drifts over the target and hammers it with three bolts and a
		-- thunderclap
		creature_cheetah_thunder_forge = function(f)
			local k, t = f.k, f.t
			local start = f.mid + Z(f.H * 0.9)
			local over = f.T + Z(f.sky * 0.65)
			local g = env(t, 0.15, 0.5, 1.2, 1.55)
			if g > 0 then
				local u = seg(t, 0.5, 0.82)
				local p = if t < 0.5 then start elseif u ~= nil then start:Lerp(over, ease(u)) else over
				f.kit:cloud(p, 2.6 * k * g, Color3.new(0.42, 0.36, 0.75), 3, 0.95, 0.6)
				if math.floor(t * 20) % 3 == 0 then -- flickers inside it
					f.kit:light(p, C.STORM, 8 * g)
				end
				if t > 0.86 then
					for i = 0, 13 do -- rain
						local q = p
							+ f.V((i % 5 - 2) * 1.0, (i // 5 - 1) * 1.0, -1.5) * k
							- Z(((t * 6 + i * 0.37) % 1) * (f.sky * 0.6))
						f.kit:tube({ q, q - Z(0.8 * k) }, 0.04 * k, Color3.new(0.7, 0.75, 1.0), 2, 0.6 * g)
					end
				end
			end
			for i = 0, 2 do
				local u = seg(t, 0.86 + i * 0.05, 0.98 + i * 0.05)
				if u ~= nil then
					local finish = f.TC + f.V((i - 1) * 0.6, 0, (1 - i) * 0.4) * k
					f.kit:bolt(
						over - Z(1.5 * k),
						finish,
						C.STORM,
						0.16 * k,
						0.1,
						nil,
						i * 5 + math.floor(t * 25),
						nil,
						nil,
						2
					)
					f.kit:light(finish, C.STORM, 8)
				end
			end
			local u = seg(t, S.IMPACT, 1.4)
			if u ~= nil then -- the thunderclap
				for j = 0, 1 do
					f.kit:ring(f.T + Z(0.2 + 1.2 * j), (0.8 + 5 * ease(u)) * k, 0.12 * k, C.STORM, 7, 1 - u)
				end
			end
			S.impact(f, C.STORM, 3, 65)
		end,

		-- Eye of the Storm: streaks of wind race a ring round the target, so fast a cyclone closes in on it
		creature_cheetah_hurricane_forge = function(f)
			local k, t = f.k, f.t
			local u = seg(t, 0.35, S.IMPACT)
			if u ~= nil then
				local g = math.max(0.05, ease(u))
				local R = (4.5 - 3 * ease(u)) * k
				for j = 0, 1 do
					local pts = {}
					for i = 0, 9 do
						local a = t * 14 + j * math.pi - i * 0.22
						table.insert(pts, f.T + f.V(math.cos(a), math.sin(a), 0) * R + Z((0.8 + 0.5 * j) * k))
					end
					f.kit:trail(pts, 0.9 * k, C.MINT, 5, 0.7)
				end
				f.kit:vortex(f.T, R * 0.8, 5 * k * g, C.SILVER, t, 5, 4, 0.5 * g)
				f.kit:ring(f.T + Z(0.1 * k), R, 0.1 * k, C.MINT, 5, g)
			end
			u = seg(t, S.IMPACT, 1.5)
			if u ~= nil then -- the cyclone bursts outward
				f.kit:vortex(f.T, (1.5 + 2.5 * u) * k, 6 * k, C.SILVER, t, 6, 5, 1 - u)
				f.kit:burst(f.TC, u, 14, 5 * k, C.MINT, 95, 0.15 * k)
			end
			S.impact(f, C.MINT, 4, 97)
		end,

		-- Thunder Rake (STATION-277: the Thunder Cheetah's ★, performed by its model): static crackles along its back as
		-- it crouches; it dashes in a streak of storm light and rakes three claw marks down through the foe as a bolt
		-- falls on it out of a clear sky
		["creature_cheetah_thunder_forge@rake"] = function(f)
			local k, t, kit = f.k, f.t, f.kit
			local st = staged[f]
			if st == nil then
				st = { trail = {} }
				staged[f] = st
			end
			local g = env(t, 0.03, 0.2, 0.3, 0.4)
			if g > 0 then -- the crouch: static crackling along its back
				for j = 0, 2 do
					local a = f.A.back + f.V(0, (j - 1) * 0.25 * f.L, 0.1 * f.H)
					local to = a + f.V(math.sin(t * 40 + j * 2), 0, 0.6 + 0.4 * math.cos(t * 33 + j)) * 1.1 * k
					kit:bolt(a, to, C.STORM, 0.05 * k, 0.25, 4, math.floor(t * 24) + j, nil, g)
				end
				kit:converge(f.A.back, 0.35 * f.L, C.STORM, seg(t, 0.03, 0.3) or 1)
			end
			local fly = env(t, 0.3, 0.36, RAKE, RAKE + 0.15)
			if fly > 0 then -- the dash: a streak of storm light, lightning snapping off it to the ground
				S.streak(f, st.trail, f.A.chest, 9, 0.7 * k, C.STORM, 6, 0.65 * fly)
				local mid = st.trail[math.ceil(#st.trail / 2)]
				if math.floor(t * 30) % 2 == 0 then
					kit:bolt(mid, S.ground(f, mid), C.STORM, 0.05 * k, 0.3, 4, math.floor(t * 30), nil, fly)
				end
			end
			local u = seg(t, RAKE - 0.04, RAKE + 0.4)
			if u ~= nil then -- the rake: three claw marks torn down through it, side-on to the battle's shot
				local d, across = (f.fwd * 0.5 - UP).Unit, (f.fwd + UP * 0.5).Unit
				local len = 1.8 * k * ease(math.min(1, u * 5))
				for j = -1, 1 do
					local mid = f.TC + across * 0.55 * j * k
					local pts = {}
					for i = 0, 5 do
						table.insert(pts, mid + d * len * (i / 2.5 - 1))
					end
					kit:tube(pts, 0.16 * k, C.STORM, 8, 1 - u, false, function(x: number)
						return math.sin(math.pi * x)
					end)
				end
			end
			u = seg(t, RAKE, RAKE + 0.6)
			if u ~= nil then -- the thunderclap: one bolt out of the sky onto it
				if u < 0.4 then
					local a = 1 - u / 0.4
					kit:bolt(f.T + UP * f.sky, f.TC, C.STORM, 0.14 * k, 0.1, nil, math.floor(t * 30), nil, a, 2)
				end
				kit:star(f.TC, 4 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.STORM, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.6 + 4 * ease(u)) * k, 0.1 * k, C.STORM, 1 - u)
				kit:burst(f.TC, u, 14, 4 * k, C.WHITE, 121, 0.14 * k, 0.8)
				kit:light(f.TC, C.STORM, 9 * (1 - u))
			end
		end,

		-- Stormbreak (STATION-277: the Thunder Cheetah's ★★★, performed by its model): its thunderhead boils up over
		-- it and strikes it; charged, it sprints so fast it leaves itself behind while the cloud races ahead to hang
		-- over the foes; it leaps, and the storm breaks on them as it lands, bolt after bolt; it yowls, and thunder
		-- rolls out from it
		["creature_cheetah_thunder_forge@stormbreak"] = function(f)
			local k, t, kit, L = f.k, f.t, f.kit, f.L
			local st = staged[f]
			if st == nil then
				st = { home = S.ground(f, f.mid), at = f.model:GetPivot(), prints = {}, last = -1, trail = {} }
				staged[f] = st
			end
			local now = f.model:GetPivot()
			local moved = now.Position - st.at.Position
			local high = 0.85 * f.sky
			-- (over it, it is small and low enough for the shot on its home)
			local over = (st.home + UP * 1.26 * f.H):Lerp(f.T + UP * high, ease(math.clamp((t - 1.3) / 1.2, 0, 1)))
			local cloud = env(t, 0.1, 0.7, 4.3, 4.9)
			if cloud > 0 then -- its thunderhead, over it and then over them
				local R = (0.12 + 0.22 * ease(math.clamp((t - 1.3) / 1.6, 0, 1))) * L * cloud
				kit:cloud(over, R, CLOUD, 3, 0.95, 0.6)
				if math.floor(t * 20) % 3 == 0 then -- flickers inside it
					kit:light(over, C.STORM, 8 * cloud)
				end
				if t > 2.2 and t < 4.4 then -- rain on the foes
					for i = 0, 13 do
						local q = over
							+ f.V((i % 5 - 2) * 0.5, (i // 5 - 1) * 0.6, -0.5) * R
							- UP * ((t * 5 + i * 0.37) % 1) * (high - 0.5 * R)
						kit:tube({ q, q - UP * 0.8 * k }, 0.04 * k, Color3.new(0.7, 0.75, 1.0), 2, 0.6 * cloud)
					end
				end
			end
			local u = seg(t, 0.98, 1.3)
			if u ~= nil then -- the lightning takes it: a bolt out of its cloud into its back, a ring rolling out under it
				kit:bolt(
					over - UP * 0.1 * L,
					f.A.back,
					C.STORM,
					0.16 * k,
					0.1,
					nil,
					math.floor(t * 25),
					nil,
					1 - 0.5 * u,
					2
				)
				kit:shock(st.home + UP * 0.08, (0.5 + 4 * ease(u)) * k, 0.1 * k, C.STORM, 1 - u)
				kit:light(f.A.back, C.STORM, 10 * (1 - u))
			end
			kit:aura(C.STORM, 0.2 * env(t, 0.98, 1.1, 4.3, 5.0))
			if t > 1.0 and t < 4.3 and math.floor(t * 24) % 2 == 0 then -- charged: static snapping off its back
				local a = f.A.back + UP * 0.1 * f.H
				local to = a + f.V(math.sin(t * 40), math.cos(t * 31) * 0.6, 0.8) * 1.2 * k
				kit:bolt(a, to, C.STORM, 0.05 * k, 0.25, 4, math.floor(t * 24), nil, 0.9)
			end
			-- the sprint and the leap: two of itself left behind it in its own stride, lit pawprints, a streak
			if t >= 1.45 and t < STORM then
				local _, yaw = (now.Rotation * st.at.Rotation:Inverse()):ToOrientation()
				local go = ease(math.clamp((t - 1.45) / 0.3, 0, 1))
				for i = 1, 2 do
					local back = f.fwd * 0.42 * i * L * go
					kit:ghost("after" .. i, nil, moved - back, C.STORM, 5, 0.42 - 0.14 * i, 1, yaw)
				end
				if t - st.last >= 0.07 and t < 2.9 then
					st.last = t
					table.insert(st.prints, { p = S.ground(f, (f.A.paw_l + f.A.paw_r) / 2), t = t })
				end
				S.streak(f, st.trail, f.A.back + UP * 0.2 * k, 10, 0.6 * k, C.STORM, 6, 0.65)
			end
			for _, m in st.prints do
				local a = 1 - (t - m.t) / 1.0
				if a > 0 then
					kit:disc(m.p, 0.3 * k, C.STORM, 5, 0.8 * a)
				end
			end
			-- the break: the storm comes down on them all at once, then bolt after bolt round them
			u = seg(t, STORM, STORM + 0.7)
			if u ~= nil then
				if u < 0.45 then
					local a = 1 - u / 0.45
					kit:bolt(over, f.T, C.STORM, 0.3 * k, 0.08, 9, 1 + math.floor(t * 30), 10, a, 3)
					kit:beam(over, f.T, 0.5 * k * a, C.WHITE, 9, 0.6 * a)
				end
				kit:star(f.TC, 6 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.WHITE, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.8 + 3 * L / k * ease(u)) * k, 0.14 * k, C.STORM, 1 - u)
				kit:ring(f.TC, (0.6 + 2.6 * ease(u)) * k, 0.12 * k, C.WHITE, 8, 1 - u, f.fwd)
				kit:burst(f.TC, u, 18, 6 * k, C.STORM, 123, 0.18 * k, 0.6)
				kit:light(f.TC, C.STORM, 12 * (1 - u))
			end
			for i, b in BOLTS do
				local at = f.T + f.V(b[2] * L, b[3] * L, 0)
				local v = seg(t, STORM + b[1], STORM + b[1] + 0.35)
				if v ~= nil then
					kit:bolt(over, at, C.STORM, 0.14 * k, 0.1, nil, i * 5 + math.floor(t * 25), nil, 1 - v, 2)
					kit:shock(at + UP * 0.08, (0.4 + 2.5 * ease(v)) * k, 0.08 * k, C.STORM, 1 - v)
					kit:light(at, C.STORM, 8 * (1 - v))
				end
			end
			local scorch = env(t, STORM, STORM + 0.1, 4.4, 5.0)
			if scorch > 0 then
				kit:disc(f.T, 0.6 * L * scorch, C.STORM, 3, 0.45 * scorch)
			end
			for i = 0, 1 do -- its yowl: thunder rolling out from it
				local v = seg(t, 4.45 + 0.15 * i, 4.95 + 0.15 * i)
				if v ~= nil then
					local feet = S.ground(f, f.A.chest) + UP * 0.15 * k
					kit:ring(feet, (0.5 + 5 * ease(v)) * k, 0.1 * k, C.STORM, 7, 1 - v)
				end
			end
		end,
	}
end
