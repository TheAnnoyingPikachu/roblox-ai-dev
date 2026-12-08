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

	-- STATION-279's (the Cheetah, the Lightning Cheetah, the Hurricane Cheetah): every ★ and ★★★ book hits on these
	local HIT1, HIT3 = RAKE, STORM
	local RAIN = Color3.new(0.75, 0.9, 0.95)
	local function taper(x: number): number
		return math.sin(math.pi * x)
	end
	local function own(f: any): any -- a cast's own: where it began, its prints and trails
		local st = staged[f]
		if st == nil then
			st = {
				home = S.ground(f, f.mid),
				from = f.A.chest,
				at = f.model:GetPivot(),
				prints = {},
				last = -1,
				trail = {},
				low = {},
				high = {},
			}
			staged[f] = st
		end
		return st
	end
	local function prints(f: any, st: any, colour: Color3, t0: number, t1: number) -- lit pawprints left on a sprint
		local t = f.t
		if t >= t0 and t < t1 and t - st.last >= 0.07 then
			st.last = t
			table.insert(st.prints, { p = S.ground(f, (f.A.paw_l + f.A.paw_r) / 2), t = t })
		end
		for _, m in st.prints do
			local a = 1 - (t - m.t) / 1.0
			if a > 0 then
				f.kit:disc(m.p, 0.3 * f.k, colour, 5, 0.8 * a)
			end
		end
	end
	local function after(f: any, st: any, colour: Color3, n: number, go: number) -- copies of itself left behind it
		local now = f.model:GetPivot()
		local _, yaw = (now.Rotation * st.at.Rotation:Inverse()):ToOrientation()
		for i = 1, n do
			local back = f.fwd * 0.42 * i * f.L * go
			f.kit:ghost("after" .. i, nil, now.Position - st.at.Position - back, colour, 5, 0.42 - 0.14 * i, 1, yaw)
		end
	end
	-- the hit they share: a star, a ring rolling out along the ground, sparks, a light (`big`: a ★★★'s is larger)
	local function hit(f: any, u: number, colour: Color3, big: number, seed: number)
		local k, kit = f.k, f.kit
		kit:star(f.TC, 4 * big * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), colour, (1 - u) ^ 1.5)
		kit:shock(f.T + UP * 0.08, 0.6 * k + 0.35 * big * f.L * ease(u), 0.1 * big * k, colour, 1 - u)
		kit:burst(f.TC, u, 14, 4 * big * k, C.WHITE, seed, 0.14 * k, 0.8)
		kit:light(f.TC, colour, 9 * big * (1 - u))
	end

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

		-- Sky Pounce (STATION-279: the Cheetah's ★, performed by its model): the wind draws in under it as it coils; it
		-- goes up and over on a streak of it and comes down forepaws first, tearing a cross through the foe
		["creature_cheetah_forge@skypounce"] = function(f)
			local k, t, kit, L = f.k, f.t, f.kit, f.L
			local st = own(f)
			local g = env(t, 0.03, 0.2, 0.4, 0.46)
			if g > 0 then
				kit:converge(f.A.chest, 0.4 * L, C.MINT, seg(t, 0.03, 0.42) or 1)
				kit:ring(st.home + UP * 0.08, (0.45 - 0.2 * g) * L, 0.05 * k, C.MINT, 4, 0.7 * g)
			end
			local fly = env(t, 0.42, 0.48, HIT1, HIT1 + 0.15)
			if fly > 0 then
				S.streak(f, st.trail, f.A.chest, 9, 0.7 * k, C.MINT, 5, 0.6 * fly)
			end
			local u = seg(t, HIT1 - 0.04, HIT1 + 0.4)
			if u ~= nil then -- both forepaws: a cross torn down through it
				local len = 0.16 * L * ease(math.min(1, u * 5))
				for j = -1, 1, 2 do
					local d = (f.fwd * 0.6 * j - UP).Unit
					kit:tube({ f.TC - d * len, f.TC, f.TC + d * len }, 0.16 * k, C.WHITE, 8, 1 - u, false, taper)
				end
			end
			u = seg(t, HIT1, HIT1 + 0.6)
			if u ~= nil then -- the air it brought down with it rolls out
				hit(f, u, C.MINT, 1, 131)
				kit:ring(f.T + UP * 0.3 * k, 0.4 * k + 0.3 * L * ease(u), 0.06 * k, C.WHITE, 6, 0.7 * (1 - u))
			end
		end,

		-- Gale Rush (the Cheetah's ★★★): the wind gathers round it as it stretches and settles into the blocks; it
		-- sprints trailing lines of it, leaps with a blade of wind on each forepaw and crosses them through the foes;
		-- the wind it brought turns on them, then lets go
		["creature_cheetah_forge@galerush"] = function(f)
			local k, t, kit, L = f.k, f.t, f.kit, f.L
			local st = own(f)
			local wind = env(t, 0.3, 0.95, 1.45, 1.7)
			if wind > 0 then
				kit:vortex(st.home, 0.5 * L, 0.7 * f.H, C.MINT, t, 4, 4, 0.5 * wind, 1.5, 0.01 * L)
				kit:ring(st.home + UP * 0.08, (0.6 - 0.15 * wind) * L, 0.05 * k, C.MINT, 4, 0.6 * wind)
			end
			for i = 0, 1 do -- its haunches sway: the dust jumps
				local u = seg(t, 1.12 + 0.16 * i, 1.5 + 0.16 * i)
				if u ~= nil then
					kit:shock(st.home + UP * 0.08, (0.2 + 0.4 * ease(u)) * L, 0.06 * k, C.SILVER, 0.7 * (1 - u))
				end
			end
			if t >= 1.45 and t < HIT3 then
				S.streak(f, st.trail, f.A.back + UP * 0.2 * k, 10, 0.6 * k, C.MINT, 6, 0.65)
				S.streak(f, st.low, f.A.chest - UP * 0.15 * f.H, 8, 0.25 * k, C.WHITE, 5, 0.5)
				S.streak(f, st.high, f.A.tail, 8, 0.25 * k, C.WHITE, 5, 0.5)
			end
			prints(f, st, C.MINT, 1.45, 2.9)
			local u = seg(t, 2.9, HIT3)
			if u ~= nil then -- the leap: a blade of wind on each forepaw
				for j = -1, 1, 2 do
					local paw = if j < 0 then f.A.paw_l else f.A.paw_r
					kit:crescent(paw, 0.1 * L * u, 0.03 * L * u, C.MINT, f.V(0.7 * j, 0, 0.7), f.fwd, 7, u)
				end
			end
			u = seg(t, HIT3, HIT3 + 0.55)
			if u ~= nil then -- they cross: two great blades go through the foes
				local p = f.TC + f.fwd * (0.4 * u - 0.1) * L
				for j = -1, 1, 2 do
					local n = f.V(0.75 * j, 0, 0.66)
					kit:crescent(p, (0.25 + 0.2 * u) * L, 0.035 * L, C.MINT, n, f.fwd, 8, 1 - u ^ 2)
					kit:crescent(p, (0.25 + 0.2 * u) * L, 0.012 * L, C.WHITE, n, f.fwd, 9, 1 - u ^ 2)
				end
				hit(f, u, C.MINT, 1.5, 133)
			end
			local whirl = env(t, HIT3 + 0.1, HIT3 + 0.4, 4.2, 4.6)
			if whirl > 0 then
				local spread = 1 + 1.2 * ease(math.clamp((t - 4.2) / 0.4, 0, 1))
				kit:vortex(f.T, 0.3 * L * spread, 0.66 * f.sky, C.SILVER, t, 5, 5, 0.5 * whirl, 1.5, 0.012 * L)
				kit:ring(f.T + UP * 0.1, 0.35 * L * spread, 0.06 * k, C.MINT, 5, 0.7 * whirl)
				for i = 0, 5 do -- leaves in it
					local a, h = t * 7 + i * 1.05, (t * 0.9 + i * 0.17) % 1
					local out = f.V(math.cos(a), math.sin(a), 0) * 0.26 * L * spread * (0.4 + 0.6 * h)
					kit:spark(f.T + out + UP * h * 0.6 * f.sky, 0.12 * k, C.MINT, 6, whirl)
				end
			end
			u = seg(t, 4.48, 4.9)
			if u ~= nil then -- the prance
				local feet = S.ground(f, f.A.chest) + UP * 0.08
				kit:shock(feet, (0.15 + 0.3 * ease(u)) * L, 0.05 * k, C.MINT, 0.8 * (1 - u))
			end
		end,

		-- Zigzag Bolt (the Lightning Cheetah's ★): its tail's tip spits as it crouches; its dash is a bolt along the
		-- ground, one of itself left behind it; its jaws shut on the foe and the charge jumps to either side
		["creature_cheetah_lightning_forge@zigzag"] = function(f)
			local k, t, kit, L = f.k, f.t, f.kit, f.L
			local st = own(f)
			local g = env(t, 0.03, 0.15, 0.3, 0.4)
			if g > 0 then
				for j = 0, 1 do
					local to = f.A.tail + f.V(math.sin(t * 40 + j), math.cos(t * 33 + j), 0.8) * 0.09 * L
					kit:bolt(f.A.tail, to, C.YELLOW, 0.05 * k, 0.25, 4, math.floor(t * 24) + j, nil, g)
				end
				kit:orb(f.A.tail, 0.03 * L, C.YELLOW, 8, g, nil, 2)
			end
			if t < HIT1 then
				st.stop = f.A.chest
			end
			local path = env(t, 0.3, 0.34, HIT1 + 0.1, HIT1 + 0.45)
			if path > 0 then -- from where it stood to where it is
				kit:bolt(st.from, st.stop, C.YELLOW, 0.12 * k, 0.07, 9, 7, 9, path)
				kit:bolt(st.from, st.stop, C.WHITE, 0.04 * k, 0.1, 9, math.floor(t * 30), 9, 0.7 * path)
			end
			if t >= 0.32 and t < HIT1 then
				after(f, st, C.YELLOW, 1, 1.2)
			end
			local u = seg(t, HIT1, HIT1 + 0.6)
			if u ~= nil then
				hit(f, u, C.YELLOW, 1, 141)
				if u < 0.5 then
					for j = -1, 1, 2 do
						local to = f.T + f.right * 0.3 * L * j + f.fwd * 0.15 * L
						kit:bolt(f.TC, to, C.YELLOW, 0.08 * k, 0.15, 6, j + math.floor(t * 30), nil, 1 - 2 * u, 1)
					end
				end
			end
		end,

		-- Lightspeed (the Lightning Cheetah's ★★★): its arched tail gathers a charge and cracks it down on its own
		-- back; charged, it sprints as a bolt along the ground with two of itself behind it; it leaps, and as it lands
		-- its tail cracks forward: one bolt through all the foes, which chains on round them; it shakes the static off
		["creature_cheetah_lightning_forge@lightspeed"] = function(f)
			local k, t, kit, L = f.k, f.t, f.kit, f.L
			local st = own(f)
			local tail = f.A.tail
			local g = env(t, 0.25, 0.4, 0.98, 1.05)
			if g > 0 then
				local full = seg(t, 0.25, 1.0) or 1
				for j = 0, 1 do
					local to = tail + f.V(math.sin(t * 40 + j), math.cos(t * 33 + j), 0.8) * 0.1 * L
					kit:bolt(tail, to, C.YELLOW, 0.05 * k, 0.25, 4, math.floor(t * 24) + j, nil, g)
				end
				kit:orb(tail, (0.02 + 0.03 * full) * L, C.YELLOW, 8, g, nil, 2)
				kit:converge(tail, 0.3 * L, C.YELLOW, full)
			end
			local u = seg(t, 1.0, 1.3)
			if u ~= nil then
				kit:bolt(tail, f.A.back, C.YELLOW, 0.14 * k, 0.15, 5, math.floor(t * 25), nil, 1 - u, 1)
				kit:shock(st.home + UP * 0.08, (0.1 + 0.4 * ease(u)) * L, 0.1 * k, C.YELLOW, 1 - u)
				kit:light(f.A.back, C.YELLOW, 10 * (1 - u))
			end
			kit:aura(C.YELLOW, 0.2 * env(t, 1.0, 1.1, 4.4, 4.9))
			if t > 1.0 and t < 4.4 and math.floor(t * 24) % 2 == 0 then -- static snapping off its back
				local a = f.A.back + UP * 0.1 * f.H
				local to = a + f.V(math.sin(t * 40), math.cos(t * 31) * 0.6, 0.8) * 0.1 * L
				kit:bolt(a, to, C.YELLOW, 0.05 * k, 0.25, 4, math.floor(t * 24), nil, 0.9)
			end
			if t < HIT3 then
				st.stop = f.A.chest
			end
			local path = env(t, 1.45, 1.55, HIT3 + 0.2, HIT3 + 0.7)
			if path > 0 then
				kit:bolt(st.from, st.stop, C.YELLOW, 0.14 * k, 0.05, 11, 9, 9, path)
				kit:bolt(st.from, st.stop, C.WHITE, 0.05 * k, 0.07, 11, math.floor(t * 30), 9, 0.7 * path)
			end
			if t >= 1.45 and t < HIT3 then
				after(f, st, C.YELLOW, 2, ease(math.clamp((t - 1.45) / 0.3, 0, 1)))
			end
			prints(f, st, C.YELLOW, 1.45, 2.9)
			u = seg(t, HIT3, HIT3 + 0.7)
			if u ~= nil then
				local out = f.TC + f.fwd * 0.6 * L
				if u < 0.5 then
					local a = 1 - 2 * u
					kit:bolt(tail, out, C.YELLOW, 0.3 * k, 0.06, 9, 1 + math.floor(t * 30), 10, a, 3)
					kit:beam(tail, out, 0.4 * k * a, C.WHITE, 9, 0.6 * a)
				end
				hit(f, u, C.YELLOW, 1.6, 143)
				kit:ring(f.TC, (0.06 + 0.22 * ease(u)) * L, 0.12 * k, C.WHITE, 8, 1 - u, f.fwd)
			end
			local function round(n: number): Vector3 -- where the chain goes next, round the foes
				local a = n * 2.4
				local high = (0.8 + 0.6 * (n % 2)) * (f.TC - f.T).Y
				return f.T + f.V(math.cos(a), math.sin(a), 0) * 0.32 * L + UP * high
			end
			for i = 0, 5 do
				local v = seg(t, HIT3 + 0.15 + 0.13 * i, HIT3 + 0.4 + 0.13 * i)
				if v ~= nil then
					local to = round(i + 1)
					kit:bolt(round(i), to, C.YELLOW, 0.1 * k, 0.15, 6, i * 5 + math.floor(t * 25), nil, 1 - v, 1)
					kit:ring(S.ground(f, to) + UP * 0.1, (0.03 + 0.12 * v) * L, 0.07 * k, C.YELLOW, 7, 1 - v)
					kit:light(to, C.YELLOW, 6 * (1 - v))
				end
			end
			local hold = env(t, HIT3 + 0.2, HIT3 + 0.4, 4.1, 4.4)
			if hold > 0 and math.floor(t * 20) % 2 == 0 then -- its tail, still forward over its head, keeps spitting
				local to = f.TC + f.V(math.sin(t * 9), 0, math.cos(t * 7)) * 0.1 * L
				kit:bolt(tail, to, C.YELLOW, 0.06 * k, 0.2, 6, math.floor(t * 20), nil, 0.8 * hold)
			end
			u = seg(t, 4.45, 4.95)
			if u ~= nil then
				kit:burst(f.A.back, u, 12, 0.3 * L, C.YELLOW, 145, 0.12 * k, 0.5)
				kit:shock(
					S.ground(f, f.A.back) + UP * 0.08,
					(0.1 + 0.3 * ease(u)) * L,
					0.06 * k,
					C.YELLOW,
					0.8 * (1 - u)
				)
			end
		end,

		-- Twister Tail (the Hurricane Cheetah's ★): its tail stirs a little twister out of the air over its tip; the
		-- crack of the tail throws it, and it grows along the ground to the foe, turns on it, and unravels
		["creature_cheetah_hurricane_forge@twister"] = function(f)
			local k, t, kit, L = f.k, f.t, f.kit, f.L
			local st = own(f)
			local tall = 2.2 * (f.TC - f.T).Y
			if t < 0.58 then
				st.tip = f.A.tail
			end
			local spin = env(t, 0.16, 0.4, 0.58, 0.6)
			if spin > 0 then
				kit:vortex(st.tip, 0.07 * L * spin, 0.2 * L * spin, C.SILVER, t, 4, 5, 0.8 * spin, 1.5, 0.006 * L)
				kit:ring(st.tip, 0.05 * L * spin, 0.03 * k, C.MINT, 6, spin)
			end
			if t >= 0.6 and t < 1.6 then
				local go = math.clamp((t - 0.6) / (HIT1 - 0.6), 0, 1)
				local at = S.bez(st.tip, S.ground(f, st.tip:Lerp(f.T, 0.3)), f.T, ease(go))
				local fade = 1 - ease(math.clamp((t - 1.2) / 0.4, 0, 1))
				local R = (0.07 + 0.13 * go) * L * (2 - fade)
				kit:vortex(at, R, 0.2 * L + (tall - 0.2 * L) * go, C.SILVER, t, 5, 5, 0.7 * fade, 1.5, 0.012 * L)
				kit:ring(S.ground(f, at) + UP * 0.1, R, 0.05 * k, C.MINT, 5, 0.8 * fade)
				S.streak(f, st.trail, S.ground(f, at) + UP * 0.1, 8, 0.4 * k, C.MINT, 4, 0.4 * fade)
				for i = 0, 3 do -- dust in it
					local a, h = t * 9 + i * 1.57, (t * 1.3 + i * 0.25) % 1
					local out = f.V(math.cos(a), math.sin(a), 0) * R * (0.3 + 0.7 * h)
					kit:spark(S.ground(f, at) + out + UP * h * tall * go, 0.1 * k, C.SILVER, 4, fade)
				end
			end
			local u = seg(t, HIT1, HIT1 + 0.6)
			if u ~= nil then
				hit(f, u, C.MINT, 1, 151)
			end
		end,

		-- Landfall (the Hurricane Cheetah's ★★★): its whirl raises a cyclone round it; it sprints in the eye of it;
		-- its leap, a second whirl, throws the cyclone ahead onto the foes, where it rages (rain driven sideways,
		-- stones going round) and blows itself out
		["creature_cheetah_hurricane_forge@landfall"] = function(f)
			local k, t, kit, L = f.k, f.t, f.kit, f.L
			local st = own(f)
			local eye = S.ground(f, f.A.back):Lerp(f.T, ease(math.clamp((t - 2.9) / 0.4, 0, 1)))
			local storm = env(t, 0.4, 0.9, 4.3, 4.8)
			if storm > 0 then
				local big = ease(math.clamp((t - 2.9) / 0.5, 0, 1))
				local R = (0.42 + 0.14 * big + 0.5 * ease(math.clamp((t - 4.3) / 0.5, 0, 1))) * L
				local tall = 1.3 * f.H + (1.1 * f.sky - 1.3 * f.H) * big
				kit:vortex(eye, R, tall, C.SILVER, t, 5, 4, 0.45 * storm, 1.5, 0.012 * L)
				kit:vortex(eye, 0.6 * R, 0.7 * tall, C.MINT, t + 1.3, 3, 5, 0.4 * storm, 1.5, 0.01 * L)
				kit:ring(eye + UP * 0.1, R, 0.06 * k, C.MINT, 5, 0.8 * storm)
				for j = 0, 1 do -- streaks of wind racing round it
					local pts = {}
					for i = 0, 9 do
						local a = t * 12 + j * math.pi - i * 0.22
						table.insert(pts, eye + f.V(math.cos(a), math.sin(a), 0) * R + UP * (0.15 + 0.2 * j) * tall)
					end
					kit:trail(pts, 0.5 * k, C.MINT, 5, 0.6 * storm)
				end
			end
			local u = seg(t, 0.9, 1.3)
			if u ~= nil then -- it lands from its whirl: the wind is up
				kit:shock(st.home + UP * 0.08, (0.2 + 0.5 * ease(u)) * L, 0.08 * k, C.MINT, 1 - u)
			end
			if t >= 1.45 and t < HIT3 then
				S.streak(f, st.trail, f.A.back + UP * 0.2 * k, 10, 0.6 * k, C.MINT, 6, 0.6)
			end
			prints(f, st, C.MINT, 1.45, 2.9)
			u = seg(t, HIT3, HIT3 + 0.7)
			if u ~= nil then
				hit(f, u, C.MINT, 1.7, 153)
				kit:ring(f.TC, (0.06 + 0.25 * ease(u)) * L, 0.12 * k, C.WHITE, 8, 1 - u, f.fwd)
			end
			local rage = env(t, HIT3, HIT3 + 0.2, 4.3, 4.6)
			if rage > 0 then
				for i = 0, 11 do
					local fall = 1 - (t * 4 + i * 0.37) % 1
					local q = f.T + f.V((i % 4 - 1.5) * 0.2, (i // 4 - 1) * 0.25, 0) * L + UP * fall * 0.9 * f.sky
					kit:tube({ q, q - (UP - f.fwd * 0.7) * 0.07 * L }, 0.04 * k, RAIN, 2, 0.6 * rage)
				end
				for i = 0, 4 do
					local a, h = t * 6 + i * 1.26, (t * 0.5 + i * 0.2) % 1
					local p = f.T + f.V(math.cos(a), math.sin(a), 0) * 0.45 * L + UP * (0.1 + 0.7 * h) * f.sky
					kit:diamond(p, 0.025 * L, 0.05 * L, C.SILVER, 2, rage, t * 5 + i)
				end
				if math.floor(t * 20) % 4 == 0 then
					kit:light(f.T + UP * 0.6 * f.sky, C.MINT, 8 * rage)
				end
			end
			u = seg(t, 4.3, 4.9)
			if u ~= nil then
				kit:shock(f.T + UP * 0.08, (0.5 + 0.7 * ease(u)) * L, 0.1 * k, C.SILVER, 1 - u)
			end
		end,
	}
end
