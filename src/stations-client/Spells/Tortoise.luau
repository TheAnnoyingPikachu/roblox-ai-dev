--!strict
-- The tortoises' spells (magic.py's tortoise and its variants). Drawn afresh each frame: see Spells.
return function(S: any)
	local C, Z, ease, seg, env, bez = S.C, S.Z, S.ease, S.seg, S.env, S.bez
	local TAU = S.TAU

	-- the staged power attacks' (STATION-276): their books' hits, which the server times its hits by
	local RAM, BREAKER = 19 / 24, 82 / 24
	local UP = Vector3.yAxis
	local FOAM = Color3.new(0.9, 0.97, 1)
	-- the Tortoise's and the Mesa Tortoise's staged power attacks (STATION-279): their hits are the books' too
	local HIT1, HIT3 = RAM, BREAKER
	local own = S.own
	local MESA, BAND = Color3.new(0.72, 0.3, 0.16), Color3.new(0.88, 0.55, 0.3) -- the Mesa Tortoise's red rock
	-- its butte: bands of red rock `h` high on `base`, `w` wide and narrower upward, under a wider cap
	local function butte(f: any, base: Vector3, h: number, w: number)
		for i = 0, 3 do
			local wide = (1 - 0.08 * i) * w
			f.kit:box(
				base + UP * h * (i + 0.5) / 4,
				{ wide, wide, h / 4 },
				if i % 2 == 0 then MESA else BAND,
				0,
				1,
				0.4
			)
		end
		f.kit:box(base + UP * (h + 0.02 * w), { 1.1 * w, 1.1 * w, 0.04 * w }, MESA, 0, 1, 0.4)
	end
	local staged: { [any]: any } = setmetatable({}, { __mode = "k" }) -- each cast's own: where it began
	-- a curling wall of water `h` high across its path at `p`: `n` tubes side by side (each from the bottom, up the
	-- back and over the top; a taller wall's are thicker), foam on their crests
	local function wall(f: any, p: Vector3, h: number, n: number)
		local k, R = f.k, h / 2
		local r = math.max(0.55 * k, 0.13 * h)
		for j = 1, n do
			local c = p + f.right * (j - (n + 1) / 2) * r / 0.55 + Z(R)
			local pts = {}
			for x = 0, 14 do
				local a = x / 14 * 1.3 * math.pi
				table.insert(pts, c - f.fwd * R * math.sin(a) - Z(R * math.cos(a)))
			end
			f.kit:tube(pts, r, C.SEA, 2, 0.6, nil, function(x: number)
				return 1.2 - 0.9 * x
			end)
			f.kit:spark(pts[#pts], 0.55 * r, FOAM, 3, 0.9)
		end
	end
	-- vines and glowing flowers sprung up round the target, `g` of the way grown
	local function garden(f: any, g: number)
		local k = f.k
		for i = 0, 5 do
			local a = i / 6 * TAU + 0.3
			local b = f.T + f.V(math.cos(a), math.sin(a), 0) * 1.6 * k
			local tip = b + Z(2.8 * k * g) - f.V(math.cos(a), math.sin(a), 0) * 0.9 * k * g
			local bend = f.V(math.cos(a + 1), math.sin(a + 1), 0) * 0.4 * k
			f.kit:tube({ b, b:Lerp(tip, 0.5) + bend, tip }, 0.12 * k, C.LEAF, 1, 1)
			f.kit:orb(tip, 0.35 * k * g, if i % 2 == 0 then C.PINK else C.STAR, 7, 1, false)
		end
	end
	-- the splash where a wave breaks on the target (`u` 0 -> 1): a flash, a ring, spray, spouts thrown up round it
	local function splash(f: any, u: number, size: number, seed: number)
		local k, kit = f.k, f.kit
		kit:star(f.TC, 4 * size * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), FOAM, (1 - u) ^ 1.5)
		kit:shock(f.T + UP * 0.08, (0.6 + 4 * size * ease(u)) * k, 0.1 * k, C.SEA, 1 - u)
		kit:burst(f.TC, u, 20, 4.5 * size * k, C.AQUA, seed, 0.2 * k, 0.8, 3)
		kit:disc(f.T, 3 * size * k * math.min(1, u * 3), C.SEA, 1.5, 0.5 * (1 - u))
		kit:light(f.TC, C.AQUA, 8 * size * (1 - u))
		for i = 0, 5 do
			local a = i / 6 * TAU + 0.5
			local b = f.T + f.V(math.cos(a), math.sin(a), 0) * 1.4 * size * k
			local h = (1 + 0.6 * (i % 2)) * 2.2 * size * k * math.sin(math.pi * math.min(1, u * 1.6))
			if h > 0.05 and not S.near(b, f.T) then
				kit:spike(b, b + UP * h, 0.3 * size * k, C.SEA, 3, 0.7 * (1 - u))
			end
		end
	end
	-- it skims on its plate, shut in its shell and spinning: a ring of water under its rim, spray flung off it
	local function skim(f: any, alpha: number)
		if alpha <= 0 then
			return
		end
		local c = S.ground(f, f.A.back)
		f.kit:ring(c + UP * 0.15 * f.k, 0.5 * f.L, 0.1 * f.k, C.AQUA, 5, 0.6 * alpha)
		for i = 0, 5 do
			local a = i / 6 * TAU - f.t * 14
			local q = c + f.V(math.cos(a), math.sin(a), 0) * 0.55 * f.L + UP * 0.3 * f.k
			f.kit:spark(q, 0.16 * f.k, FOAM, 6, 0.8 * alpha)
		end
	end

	-- the Woodland Tortoise's (STATION-278): its books' hits, and when the acorns leave its trees
	local VOLLEY, OAK, TOSS = 19 / 24, 82 / 24, 0.6
	local BARK, CAP, GREEN = Color3.new(0.35, 0.22, 0.1), Color3.new(0.9, 0.15, 0.1), Color3.new(0.2, 0.55, 0.15)
	-- a sprout at `p`, `g` of the way grown to `h` high: a stem and a flower
	local function sprout(f: any, p: Vector3, h: number, g: number, i: number)
		if g <= 0 then
			return
		end
		local top = p + UP * h * g + f.right * math.sin(i * 2.1) * 0.25 * h * g
		f.kit:tube({ p, p:Lerp(top, 0.5) + f.fwd * 0.12 * h * g, top }, 0.06 * h, C.LEAF, 1, 1)
		f.kit:ball(top, 0.22 * h * g, if i % 3 == 0 then C.PINK elseif i % 3 == 1 then C.STAR else C.JADE, 3, 1)
	end

	-- the looks of their regular attacks (concepts, two for each tortoise: "<asset>@fx1" and "@fx2"): the blow lands at
	-- 0.44 s into the clip and all of it is over by 0.9 s; `f.power` (the press grade) sizes them
	local STRIKE = 0.44
	local BONE = Color3.new(0.93, 0.88, 0.75)
	local function thin(x: number): number
		return 1.2 - 0.9 * x
	end
	-- a wheel of jade runes standing on its rim, its middle at `c`, `r` across, turned `spin` (its face to a side-on
	-- camera, and a little to one behind)
	local function wheel(f: any, c: Vector3, r: number, spin: number, alpha: number)
		local axle = (f.right + f.fwd * 0.2).Unit
		local side = axle:Cross(UP).Unit
		f.kit:ring(c, r, 0.07 * r, C.JADE, 7, alpha, axle, nil, 20)
		f.kit:ring(c, 0.55 * r, 0.04 * r, C.JADE, 6, alpha, axle, nil, 12)
		for i = 0, 5 do
			local a = spin + i / 6 * TAU
			local d = side * math.cos(a) + UP * math.sin(a)
			f.kit:tube({ c + d * 0.15 * r, c + d * 0.95 * r }, 0.035 * r, C.JADE, 6, alpha)
			f.kit:spark(c + (side * math.cos(a + 0.5) + UP * math.sin(a + 0.5)) * 0.78 * r, 0.09 * r, C.WHITE, 9, alpha)
		end
	end

	local spells = {
		-- Shell Nova: Pulls into its shell over a spinning jade rune circle, glowing brighter, then bursts in a dome of
		-- jade light that rolls out over the target.
		tortoise = function(f)
			local k, t = f.k, f.t
			local charge = env(t, 0.2, 0.85, 0.92, 1.0)
			f.kit:aura(C.JADE, if 0.2 < t and t < 1.0 then 0.15 + 0.35 * charge else 0.0, 4 + 6 * charge)
			local under = S.ground(f, f.mid)
			if charge > 0 then
				f.kit:circle(under, 0.75 * f.L * charge, C.JADE, t * 2, 6, charge)
			end
			local u = seg(t, S.IMPACT, S.IMPACT + 0.45)
			if u ~= nil then
				local reach = (under - f.T).Magnitude + 2 * k
				local R = 0.4 * f.L + reach * ease(u)
				f.kit:orb(f.mid, R, C.JADE, 2, 0.1 * (1 - u), false)
				f.kit:ring(under + Z(0.1), R, 0.2 * k, C.JADE, 7, 1 - u)
				f.kit:light(f.mid, C.JADE, 10 * (1 - u))
			end
			local hit = seg(t, S.IMPACT + 0.12, S.IMPACT + 0.6)
			if hit ~= nil then
				f.kit:orb(f.TC, (0.6 + 1.2 * ease(hit)) * k, C.JADE, 7, 0.8 * (1 - hit))
				f.kit:burst(f.TC, hit, 14, 3 * k, C.JADE, 9, 0.14 * k)
			end
		end,

		-- Gem Barrage: Six glowing gems lift off its shell and hover, then fire at the target one after another and
		-- shatter on it.
		creature_tortoise_gemshell_forge = function(f)
			local k, t = f.k, f.t
			local back = f.A.back
			local cols = { C.ROSE, C.TURQ, Color3.new(0.9, 0.3, 1.0), C.GOLD, C.ROSE, C.TURQ }
			for i = 0, 5 do
				local col = cols[i + 1]
				local rise = seg(t, 0.2 + i * 0.04, 0.55 + i * 0.04)
				local holdAt = back + f.V(0.3, (i - 2.5) * 0.9, 1.8 + 0.4 * math.sin(i)) * k
				local t0 = 0.6 + i * 0.054
				if t < t0 then
					if rise ~= nil or t > 0.55 + i * 0.04 then
						local p = back:Lerp(holdAt, ease(if rise ~= nil then rise else 1))
						f.kit:diamond(p, 0.35 * k, 0.9 * k, col, 6, 1, t * 6 + i)
						f.kit:light(p, col, 1)
					end
					continue
				end
				local u = seg(t, t0, t0 + 0.2)
				if u ~= nil then
					local finish = f.TC + f.V(0, (i - 2.5) * 0.3, (i % 3 - 1) * 0.6) * k
					local ctrl = (holdAt + finish) / 2 + Z(2 * k)
					local p = bez(holdAt, ctrl, finish, u)
					f.kit:diamond(p, 0.35 * k, 0.9 * k, col, 8, 1, t * 12, finish - holdAt)
					local tail = {}
					for m = 0, 4 do
						table.insert(tail, bez(holdAt, ctrl, finish, math.max(0, u - m * 0.06)))
					end
					f.kit:trail(tail, 0.3 * k, col, 4, 0.5)
				end
				local h = seg(t, t0 + 0.2, t0 + 0.55)
				if h ~= nil then
					f.kit:burst(f.TC, h, 8, 2 * k, col, 47 + i, 0.14 * k)
				end
			end
			S.impact(f, C.ROSE, 3.5, 49, nil, true)
		end,

		-- Island Surge: Rears and stamps; a wave rises before it and rolls over the target, and vines and glowing
		-- flowers spring up round it.
		creature_tortoise_island_forge = function(f)
			local k, t = f.k, f.t
			local start = S.ground(f, f.A.chest) + f.V(0, -1.0, 0) * k
			local rise = seg(t, 0.45, 0.82)
			local roll = seg(t, 0.82, S.IMPACT + 0.06)
			if rise ~= nil or roll ~= nil then
				local p = if roll == nil then start else start:Lerp(f.T, ease(roll))
				local h = 4 * k * (if rise ~= nil then ease(rise) else 1)
				wall(f, p, h, 5)
				f.kit:burst(p + Z(h) + f.fwd * h * 0.3, (t * 2) % 1, 8, 1.2 * k, FOAM, 51, 0.18 * k, nil, 2)
			end
			local u = seg(t, S.IMPACT, 1.5)
			if u ~= nil then
				f.kit:burst(f.TC, u, 22, 4 * k, C.AQUA, 53, 0.22 * k, nil, 3)
				f.kit:disc(f.T, 3 * k * math.min(1, u * 3), C.SEA, 1.5, 0.5 * (1 - u))
				if u > 0.15 then
					garden(f, ease(math.min(1, (u - 0.15) * 3)))
				end
			end
			S.impact(f, C.AQUA, 3.5, 55, nil, false)
		end,

		-- Reef Ram (STATION-276: the Island Tortoise's ★, performed by its model): the sea gathers under it as it
		-- braces; it charges with its head in, a bow wave curling off its chest and a wake behind it, and the wave
		-- breaks over the foe; it skims home shut in its shell, spinning
		["creature_tortoise_island_forge@ram"] = function(f)
			local k, t, kit, L = f.k, f.t, f.kit, f.L
			local st = staged[f]
			if st == nil then
				st = { home = S.ground(f, f.mid), wake = {} }
				staged[f] = st
			end
			local g = env(t, 0.03, 0.2, 0.3, 0.45)
			if g > 0 then
				kit:disc(st.home, 0.5 * L * g, C.SEA, 3, 0.5 * g)
				kit:converge(f.A.chest, 0.4 * L, C.SEA, seg(t, 0.03, 0.3) or 1)
			end
			local run = env(t, 0.3, 0.42, RAM, RAM + 0.12)
			if run > 0 then
				local under = S.ground(f, f.A.chest)
				wall(f, under + f.fwd * 0.1 * L, 0.45 * f.H * run, 7)
				S.streak(f, st.wake, S.ground(f, f.A.tail) + UP * 0.3 * k, 10, k, C.AQUA, 4, 0.5 * run)
				kit:burst(under + UP * 0.2 * f.H, (t * 3) % 1, 8, 2 * k, FOAM, 61, 0.14 * k, nil, 2)
			end
			local u = seg(t, RAM, RAM + 0.6)
			if u ~= nil then
				splash(f, u, 1.3, 63)
			end
			skim(f, env(t, 1.26, 1.36, 1.72, 1.86))
		end,

		-- Tidal Breaker (STATION-276: the Island Tortoise's ★★★, performed by its model): the tide is drawn in round it
		-- as it rears, and it stamps; a wave rises under it and carries it shut in its shell on its crest, then throws
		-- it; it comes down on the foes like a boulder as the wave breaks over them in a column of water, and vines
		-- and flowers spring up; it skims home spinning
		["creature_tortoise_island_forge@breaker"] = function(f)
			local k, t, kit, L, H = f.k, f.t, f.kit, f.L, f.H
			local st = staged[f]
			if st == nil then
				st = { home = S.ground(f, f.mid), at = f.model:GetPivot().Position, stomp = nil, h = 0 }
				staged[f] = st
			end
			local moved = f.model:GetPivot().Position - st.at
			local under = st.home + moved * Vector3.new(1, 0, 1) -- the ground under its middle
			local g = env(t, 0.3, 0.9, 1.3, 1.5)
			if g > 0 then
				kit:circle(st.home, 0.6 * L * g, C.SEA, t * 2, 5, g)
				kit:converge(f.A.chest, 0.4 * L, C.SEA, seg(t, 0.3, 1.3) or 1)
			end
			if t >= 1.3 and st.stomp == nil then
				st.stomp = S.ground(f, (f.A.paw_l + f.A.paw_r) / 2)
			end
			local u = seg(t, 1.3, 1.85)
			if u ~= nil and st.stomp then -- the stamp
				local at = st.stomp :: Vector3
				kit:star(at + UP * 0.5 * k, 3 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), FOAM, (1 - u) ^ 1.5)
				kit:shock(at + UP * 0.08, (0.6 + 5 * ease(u)) * k, 0.1 * k, C.SEA, 1 - u)
				kit:burst(at + UP * 0.4 * k, u, 12, 3 * k, C.AQUA, 35, 0.16 * k, 0.8, 3)
			end
			-- its wave: it rises behind it from the stamp and lifts it on its crest; once it is thrown the wave runs on
			-- under it, rearing, and breaks on the foes as it lands
			local rise = ease(math.clamp((t - 1.3) / 0.5, 0, 1))
			if rise > 0 and t < BREAKER + 0.06 then
				local p, h = under - f.fwd * 0.3 * L, moved.Y + 0.35 * H * rise
				if t < 2.9 then
					st.h = h
				else
					local v = (t - 2.9) / (BREAKER - 2.9)
					p, h = p:Lerp(f.T, v * v), st.h * (1 + 0.3 * v)
				end
				wall(f, p, h, 6)
				kit:burst(p + UP * h + f.fwd * h * 0.3, (t * 2) % 1, 10, 1.4 * k, FOAM, 51, 0.18 * k, nil, 2)
				kit:disc(p, 0.5 * L, C.SEA, 1.5, 0.4 * rise)
			end
			local pillar = env(t, BREAKER - 0.05, BREAKER + 0.06, 3.9, 4.5)
			if pillar > 0 then -- the crash: a column of water thrown up where it broke
				kit:beam(f.T, f.T + UP * 1.5 * f.sky * pillar, 0.22 * L * pillar, C.SEA, 3, 0.45 * pillar, false)
				kit:beam(f.T, f.T + UP * 1.2 * f.sky * pillar, 0.1 * L * pillar, FOAM, 6, 0.6 * pillar, false)
				kit:disc(f.T, 0.5 * L * pillar, C.SEA, 3, 0.4 * pillar)
				kit:burst(f.T + UP * f.sky * pillar, (t * 2.5) % 1, 12, 3 * k, FOAM, 57, 0.2 * k, nil, 3)
			end
			u = seg(t, BREAKER, BREAKER + 0.8)
			if u ~= nil then
				splash(f, u, 1.6, 59)
			end
			local grown = env(t, BREAKER + 0.2, BREAKER + 0.55, 4.5, 4.95)
			if grown > 0 then
				garden(f, grown)
			end
			skim(f, env(t, 5.04, 5.14, 5.5, 5.64))
		end,

		-- Sun Barrage (the Sunfire War-Tortoise): hunkers down as its sun cannon drinks in the light, then fires three
		-- blazing sun shells that arc onto the target and burst in rings of sunfire
		creature_tortoise_sahara_forge = function(f)
			local k, t = f.k, f.t
			local muzzle = f.A.chest -- the cannon's mouth: the body's frontmost point
			local g = env(t, 0.15, 0.75, 0.85, 1.0)
			if g > 0 then
				f.kit:orb(muzzle, 0.9 * k * g, C.SUN, 8, g, nil, 5 * g)
				for i = 0, 2 do
					local v = ((t - 0.15) * 2 + i / 3) % 1
					f.kit:ring(muzzle, (2.2 - 1.8 * v) * k * g, 0.05 * k, C.GOLD, 6, 0.8 * g * v)
				end
			end
			for i, t0 in { 0.84, 0.92, 1.0 } do
				local land = f.T + f.V((i - 2) * 2.2, 0, 0) * k
				S.flight(f, muzzle, land + Z(0.4 * k), t0, t0 + 0.28, 6 * k, function(p: Vector3)
					f.kit:orb(p, 0.55 * k, C.SUN, 9, 1)
				end, { C.GOLD, 0.3 * k })
				local u = seg(t, t0 + 0.28, t0 + 0.75)
				if u ~= nil then
					f.kit:shock(land + Z(0.08), (0.5 + 4 * ease(u)) * k, 0.09 * k, C.SUN, 1 - u)
					f.kit:orb(land + Z(0.8 * k), (0.4 + 1.4 * ease(math.min(1, u * 3))) * k, C.YELLOW, 8, (1 - u) ^ 1.5)
					f.kit:burst(land + Z(0.6 * k), u, 10, 3 * k, C.GOLD, 49 + i, 0.12 * k)
				end
			end
			if t > 0.82 and t < 1.1 then
				f.kit:star(muzzle, 2.4 * k, C.SUN, 1 - (t - 0.82) / 0.28)
			end
			S.impact(f, C.SUN, 5, 95)
		end,

		-- Sprouting Grove: pulls into its shell; saplings burst up round the target and close over it
		creature_tortoise_woodland_forge = function(f)
			local k, t = f.k, f.t
			local g0 = env(t, 0.3, 0.6, 0.8, 0.9)
			if g0 > 0 then
				f.kit:ring(S.ground(f, f.mid) + Z(0.1 * k), f.L * 0.6 * g0, 0.1 * k, C.LEAF, 5, g0)
			end
			local u = seg(t, 0.8, 1.55)
			if u ~= nil then
				local g = math.max(0.04, ease(math.min(1, u * 4)) * (1 - ease(math.max(0, (u - 0.75) / 0.25))))
				local function taper(x: number): number
					return 1 - 0.6 * x
				end
				for i = 0, 6 do
					local a = i / 7 * TAU
					local d = f.V(math.cos(a), math.sin(a), 0)
					local b = f.T + d * 2.2 * k
					local pts = {}
					for s = 0, 5 do
						local x = s / 5
						table.insert(pts, b + (Z(4.2 * x) - d * 2.0 * x * x) * k * g)
					end
					f.kit:tube(pts, 0.2 * k, BARK, 0, 1, nil, taper)
					f.kit:ball(pts[#pts], 0.8 * k * g, C.LEAF, 1, 1)
					f.kit:ball(pts[4], 0.45 * k * g, C.JADE, 1, 1)
				end
				f.kit:burst(f.TC, u, 14, 4 * k, C.LEAF, 111, 0.16 * k, nil, 4)
			end
			S.impact(f, C.LEAF, 3, 113, nil, false)
		end,

		-- Rising Butte: the ground rumbles and a flat-topped tower of red rock shoots up under the target, then sinks
		creature_tortoise_mesa_forge = function(f)
			local k, t = f.k, f.t
			local RED = MESA
			local g0 = env(t, 0.5, 0.7, 0.85, 0.92)
			if g0 > 0 then
				f.kit:ring(f.T + Z(0.1 * k), 2.2 * k, 0.1 * k, C.AMBER, 5, g0)
				f.kit:burst(f.T + Z(0.2 * k), (t * 3) % 1, 8, 2.2 * k, RED, 114, 0.12 * k, nil, 0)
			end
			local u = seg(t, 0.86, 1.55)
			if u ~= nil then
				local g = math.max(0.04, ease(math.min(1, u * 6)) * (1 - ease(math.max(0, (u - 0.7) / 0.3))))
				local H = 5 * k * g
				for i = 0, 3 do -- bands of rock, narrower upward, under a wider cap
					local w = (3.2 - 0.3 * i) * k
					f.kit:box(f.T + Z(H * (i + 0.5) / 4), { w, w, H / 4 }, if i % 2 == 0 then RED else BAND, 0, 1, 0.4)
				end
				f.kit:box(f.T + Z(H + 0.15 * k), { 3.6 * k, 3.6 * k, 0.3 * k }, RED, 0, 1, 0.4)
				f.kit:burst(f.T + Z(0.5 * k), u, 14, 4.5 * k, RED, 115, 0.22 * k, nil, 0)
			end
			S.impact(f, C.AMBER, 4, 117)
		end,

		-- Acorn Volley (STATION-278: the Woodland Tortoise's ★, performed by its model; it stays on its spot): its
		-- trees shake as it rocks its shell, its buck throws their acorns in a high lob onto the foe, and where they
		-- crack, sprouts and toadstools come up
		["creature_tortoise_woodland_forge@volley"] = function(f)
			local k, t, kit, H = f.k, f.t, f.kit, f.H
			local st = staged[f]
			if st == nil then
				st = {}
				staged[f] = st
			end
			local back = f.A.back + UP * 0.25 * H
			local g = env(t, 0.15, 0.3, TOSS, TOSS + 0.1)
			if g > 0 then -- leaves coming off its trees
				kit:orb(back, 0.5 * k * g, C.LEAF, 6, 0.6 * g)
				for i = 0, 7 do
					local v = (t * 2.2 + i * 0.37) % 1
					local out = f.V(math.cos(i * 2.4), math.sin(i * 2.4), 0) * (0.3 + 0.6 * v) * 0.3 * f.L
					kit:spark(back + out - UP * v * 0.5 * H, 0.1 * k, C.LEAF, 5, g * (1 - v))
				end
			end
			if st.from == nil and t >= TOSS then
				st.from = back
			end
			local from: Vector3? = st.from
			if from then
				for i = 0, 4 do -- five acorns, one after another; the last lands on the hit
					local land = VOLLEY - 0.022 * (4 - i)
					local to = f.TC + f.V(math.cos(i * 2.2), math.sin(i * 2.2), 0) * 0.5 * k
					local ctrl = (from + to) / 2 + UP * (1.1 + 0.15 * i) * H
					local u = seg(t, TOSS + 0.012 * i, land)
					if u ~= nil then
						local p = bez(from, ctrl, to, u)
						kit:ball(p, 0.5 * k, BARK, 0, 1)
						kit:ball(p + UP * 0.28 * k, 0.4 * k, GREEN, 0, 1)
						local pts = {}
						for m = 0, 4 do
							table.insert(pts, bez(from, ctrl, to, math.max(0, u - m * 0.06)))
						end
						kit:trail(pts, 0.22 * k, C.LEAF, 3, 0.5)
					end
					local h = seg(t, land, land + 0.25)
					if h ~= nil then
						kit:spark(to, 0.5 * k * (1 - h), C.STAR, 8, 1 - h)
					end
				end
			end
			local u = seg(t, VOLLEY, VOLLEY + 0.6)
			if u ~= nil then
				kit:star(f.TC, 4 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.LEAF, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.6 + 4 * ease(u)) * k, 0.1 * k, C.LEAF, 1 - u)
				kit:burst(f.TC, u, 16, 4.5 * k, C.LEAF, 181, 0.16 * k, 0.8)
				kit:light(f.TC, C.LEAF, 8 * (1 - u))
			end
			local grow = env(t, VOLLEY, VOLLEY + 0.25, 1.35, 1.7)
			if grow > 0 then
				for i = 0, 5 do
					local a = i / 6 * TAU + 0.5
					local p = f.T + f.V(math.cos(a), math.sin(a), 0) * (1.2 + 0.5 * (i % 2)) * k
					if i % 2 == 0 then
						sprout(f, p, 1.6 * k, grow, i)
					else -- a toadstool
						kit:beam(p, p + UP * 0.7 * k * grow, 0.1 * k, C.WHITE, 1, 1)
						kit:ball(p + UP * 0.7 * k * grow, 0.32 * k * grow, CAP, 1, 1)
					end
				end
			end
		end,

		-- Great Oak (STATION-278: the Woodland Tortoise's ★★★, performed by its model): it sets a seed of light in the
		-- earth with its nose; flowers come up in its steps as it marches on the foes; the ground under them splits
		-- with light as it rears, and on its stamp a great oak comes up under them, throwing earth and leaves; its
		-- leaves come down over them, and it sinks back into the ground
		["creature_tortoise_woodland_forge@oak"] = function(f)
			local k, t, kit, L, H = f.k, f.t, f.kit, f.L, f.H
			local st = staged[f]
			if st == nil then
				st = { steps = {}, last = 0 }
				staged[f] = st
			end
			local nose = f.A.nose
			local seed = env(t, 0.3, 0.5, 0.85, 1.0)
			if seed > 0 then
				local at = nose:Lerp(S.ground(f, nose), ease(math.clamp((t - 0.5) / 0.35, 0, 1)))
				kit:orb(at, 0.35 * k * seed, C.STAR, 9, seed, nil, 3 * seed)
			end
			if st.seed == nil and t >= 0.85 then
				st.seed = S.ground(f, nose)
			end
			local sown: Vector3? = st.seed
			if sown then
				local u = seg(t, 0.85, 1.5)
				if u ~= nil then -- it takes
					kit:shock(sown + UP * 0.08, 0.4 * k + 0.5 * L * ease(u), 0.08 * k, C.LEAF, 1 - u)
					kit:ring(sown + UP * 0.1, 0.3 * k + 0.25 * L * ease(u), 0.06 * k, C.STAR, 6, 1 - u)
				end
				sprout(f, sown, 1.4 * k, env(t, 0.9, 1.3, 4.6, 5.0), 1)
			end
			if t >= 1.45 and t < 2.75 and t - st.last >= 0.11 then -- the march
				st.last = t
				local side = f.right * (((#st.steps * 0.618) % 1) - 0.5) * 0.5 * L
				table.insert(st.steps, { S.ground(f, f.A.back) - f.fwd * 0.3 * L + side, t }) -- (f.mid: where it began)
			end
			for i, step in st.steps do
				sprout(f, step[1], (1.1 + 0.6 * ((i * 0.37) % 1)) * k, env(t, step[2], step[2] + 0.3, 4.6, 5.0), i)
			end
			local crack = seg(t, 2.6, OAK)
			if crack ~= nil then -- its roots run under the foes
				for i = 0, 5 do
					local a = i / 6 * TAU + 0.2
					local d, side = f.V(math.cos(a), math.sin(a), 0), f.V(-math.sin(a), math.cos(a), 0)
					local pts = {}
					for s = 0, 4 do
						local out = d * s / 4 * ease(crack) * 0.6 * L + side * math.sin(s * 1.7 + i) * 0.05 * L
						table.insert(pts, f.T + UP * 0.1 + out)
					end
					kit:tube(pts, 0.07 * k, C.STAR, 7, 0.9)
				end
				local v = (t * 1.5) % 1
				kit:ring(f.T + UP * 0.1, 0.6 * L * v, 0.05 * k, C.LEAF, 6, 1 - v)
			end
			local g = ease(math.clamp((t - OAK) / 0.3, 0, 1)) * (1 - ease(math.clamp((t - 4.85) / 0.35, 0, 1)))
			if t >= OAK and g > 0 then -- the great oak
				local tall = 1.25 * H * g
				local top = f.T + UP * tall
				local function taper(x: number): number
					return 1.25 - 0.8 * x
				end
				local trunk = { f.T - UP * 0.1, f.T + UP * 0.5 * tall + f.right * 0.03 * L, top }
				kit:tube(trunk, 0.085 * L * g, BARK, 0, 1, nil, taper)
				for i = 0, 5 do
					local a = i / 6 * TAU + 0.5
					local d = f.V(math.cos(a), math.sin(a), 0)
					local root =
						{ f.T + UP * 0.25 * tall, f.T + d * 0.12 * L * g + UP * 0.08 * tall, f.T + d * 0.3 * L * g }
					kit:tube(root, 0.035 * L * g, BARK, 0, 1, nil, taper)
					local from = f.T + UP * (0.55 + 0.06 * (i % 3)) * tall
					local tip = f.T + d * 0.24 * L * g + UP * (0.8 + 0.08 * (i % 2)) * tall
					kit:tube({ from, from:Lerp(tip, 0.5) + UP * 0.05 * tall, tip }, 0.03 * L * g, BARK, 0, 1)
					kit:ball(tip, 0.16 * L * g, if i % 2 == 0 then C.LEAF else GREEN, 0, 1)
				end
				kit:ball(top, 0.2 * L * g, GREEN, 0, 1)
				kit:ball(top + UP * 0.1 * L * g + f.right * 0.08 * L * g, 0.15 * L * g, C.LEAF, 0, 1)
				kit:light(top, C.STAR, 6 * g)
			end
			local u = seg(t, OAK, OAK + 0.9)
			if u ~= nil then
				kit:star(f.TC, 6 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.STAR, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, 0.8 * k + 1.1 * L * ease(u), 0.14 * k, C.LEAF, 1 - u)
				kit:ring(f.T + UP * 0.1, 0.6 * k + 0.7 * L * ease(u), 0.1 * k, C.STAR, 7, 1 - u)
				kit:burst(f.TC + UP * H, u, 24, 0.6 * L, C.LEAF, 183, 0.18 * k, 0.5)
				kit:burst(f.T, u, 12, 0.5 * L, BARK, 185, 0.2 * k, 1.2)
				kit:light(f.TC, C.STAR, 12 * (1 - u))
			end
			local fall = env(t, OAK + 0.3, OAK + 0.6, 4.9, 5.3)
			if fall > 0 then -- its leaves coming down
				for i = 0, 13 do
					local v = (t * 0.45 + i * 0.29) % 1
					local out = f.V(math.cos(i * 2.4), math.sin(i * 2.4), 0) * 0.3 * L * (0.3 + 0.7 * ((i * 0.618) % 1))
					local sway = f.right * math.sin(t * 3 + i) * 0.03 * L
					local colour = if i % 3 == 0 then C.STAR else C.LEAF
					kit:spark(f.T + out + sway + UP * (1 - v) * 1.4 * H, 0.11 * k, colour, 4, fall * (1 - v * v))
				end
			end
		end,

		-- Spin Dash (STATION-279: the Tortoise's ★, performed by its model): its runes wind it up; it skates in on its
		-- plate, the rim of its shell a ring of jade light, and chips of jade fly off it where it strikes; it skates home
		["creature_tortoise_forge@spindash"] = function(f)
			local t, kit, L, H = f.t, f.kit, f.L, f.H
			local st = own(f)
			local shell = (f.A.chest + f.A.tail) / 2
			local under = S.ground(f, shell)
			local g = env(t, 0.1, 0.25, 0.32, 0.5)
			if g > 0 then
				kit:circle(st.home, 0.6 * L * g, C.JADE, t * 8, 6, g)
			end
			local spin = env(t, 0.2, 0.32, 1.76, 1.9)
			if spin > 0 then -- (tipped to the camera: flat, the battle's shot sees it edge-on)
				st.cam = st.cam or (if S.near(st.home + f.right * L, st.home) then 1 else -1)
				kit:ring(shell, 0.62 * L, 0.03 * L, C.JADE, 7, 0.8 * spin, (UP + f.right * st.cam * 0.5).Unit)
				for i = 0, 2 do
					local a = t * 22 + i / 3 * TAU
					local rim = Vector3.new(math.cos(a), 0, math.sin(a)) * 0.6 * L
					kit:spark(under + rim + UP * 0.1 * H, 0.03 * L, C.WHITE, 9, spin)
				end
			end
			if t >= 0.3 and t < HIT1 + 0.05 then
				S.streak(f, st.trail, under + UP * 0.04 * H, 10, 0.12 * L, C.JADE, 5, 0.6)
			end
			if t >= 1.32 and t < 1.76 then
				S.streak(f, st.low, under + UP * 0.04 * H, 8, 0.08 * L, C.JADE, 4, 0.4)
			end
			local u = seg(t, HIT1, HIT1 + 0.6)
			if u ~= nil then
				S.hit(f, u, C.JADE, 1.2, 245)
				for i = 0, 5 do
					local a = i / 6 * TAU
					local out = f.V(math.cos(a), math.sin(a), 0) * (0.1 + 0.4 * u) * L
						+ UP * (1.5 * u - 1.6 * u * u) * H
					kit:diamond(f.TC + out, 0.02 * L, 0.05 * L, C.JADE, 7, 1 - u, t * 8 + i)
				end
			end
		end,

		-- Jade Cannonball (the Tortoise's ★★★): its runes wind it up, the circle turning faster and the shell brighter,
		-- while a second circle opens under the foes; it is shot off and comes over the field as a comet of jade, and
		-- where it lands its nova goes off, a dome of jade light and shards of it thrown up
		["creature_tortoise_forge@cannonball"] = function(f)
			local t, kit, L, H = f.t, f.kit, f.L, f.H
			local st = own(f)
			local shell = (f.A.chest + f.A.tail) / 2
			local wind = env(t, 0.8, 1.2, 2.3, 2.45)
			if wind > 0 then
				local w = math.clamp((t - 0.9) / 1.4, 0, 1)
				kit:circle(st.home, (0.5 + 0.35 * w) * L, C.JADE, t * t * 3, 6, wind)
				kit:ring(st.home + UP * 0.1, (0.55 + 0.35 * w) * L, 0.015 * L, C.WHITE, 7, 0.6 * wind)
				kit:converge(shell, 0.6 * L, C.JADE, (t * (1 + 2 * w)) % 1)
				kit:orb(shell, 0.45 * L, C.JADE, 3 + 4 * w, 0.25 * w * wind, false)
			end
			kit:aura(C.JADE, 0.35 * env(t, 0.9, 2.2, HIT3, HIT3 + 0.3))
			local mark = env(t, 1.3, 1.8, HIT3, HIT3 + 0.6)
			if mark > 0 then -- where it will fall
				kit:circle(f.T, 0.6 * L * mark, C.JADE, -t * 2, 6, 0.8 * mark)
			end
			local u = seg(t, 2.3, 2.75)
			if u ~= nil then -- it is shot off
				kit:shock(st.home + UP * 0.08, (0.3 + 0.9 * ease(u)) * L, 0.03 * L, C.JADE, 1 - u)
				kit:spike(st.home, st.home + UP * 1.2 * H * (1 - u), 0.3 * L * (1 - u), C.JADE, 6, 0.6 * (1 - u))
				kit:burst(st.home + UP * 0.2 * H, u, 14, 0.7 * L, C.JADE, 247, 0.02 * L)
			end
			if t >= 2.3 and t < HIT3 + 0.1 then -- the comet
				kit:orb(shell, 0.5 * L, C.JADE, 7, 0.45, nil, 4)
				S.streak(f, st.trail, shell, 12, 0.3 * L, C.JADE, 6, 0.6)
				S.streak(f, st.high, shell, 8, 0.1 * L, C.WHITE, 8, 0.8)
			end
			u = seg(t, HIT3, HIT3 + 0.9)
			if u ~= nil then -- its nova
				S.hit(f, u, C.JADE, 1.8, 249)
				local R = (0.3 + 1.0 * ease(u)) * L
				kit:orb(f.T, R, C.JADE, 2, 0.14 * (1 - u), false)
				kit:ring(f.T + UP * 0.1, R, 0.03 * L, C.JADE, 7, 1 - u)
				for i = 0, 7 do
					local a = i / 8 * TAU
					local out = f.V(math.cos(a), math.sin(a), 0) * (0.15 + 0.6 * u) * L + UP * (2 * u - 2.2 * u * u) * H
					kit:diamond(f.T + out, 0.025 * L, 0.06 * L, C.JADE, 7, 1 - u, t * 8 + i)
				end
			end
			local crater = env(t, HIT3, HIT3 + 0.1, 4.4, 5.0)
			if crater > 0 then
				kit:disc(f.T, 0.45 * L * crater, C.DARK, 0, 0.6 * crater)
			end
		end,

		-- Boulder Roll (the Mesa Tortoise's ★; it stays on its spot): its stamp brings a boulder of red rock up out of
		-- the ground before it; it rams it off and it bounds down the field, its seams lit, and breaks on the foe
		["creature_tortoise_mesa_forge@boulderroll"] = function(f)
			local t, kit, L, H = f.t, f.kit, f.L, f.H
			local st = own(f)
			local r = 0.3 * H
			local rest = st.home + f.fwd * (0.5 * L + 1.3 * r) -- where it comes up, before its nose
			local u = seg(t, 0.22, 0.55)
			if u ~= nil then -- its stamp
				local paws = S.ground(f, (f.A.paw_l + f.A.paw_r) / 2)
				kit:shock(paws + UP * 0.08, (0.05 + 0.4 * ease(u)) * L, 0.015 * L, C.AMBER, 1 - u)
				kit:burst(rest + UP * 0.1 * H, u, 10, 0.25 * L, MESA, 251, 0.02 * L, nil, 0)
			end
			local p: Vector3? = nil
			local roll = 0
			if t >= 0.22 and t < 0.5 then -- it comes up
				p = rest + UP * r * (2 * ease(math.min(1, (t - 0.22) / 0.22)) - 1)
			elseif t >= 0.5 and t < HIT1 then -- rammed off
				local v = (t - 0.5) / (HIT1 - 0.5)
				local at = rest:Lerp(f.T - f.fwd * r, v)
				p = at + UP * (r + 0.5 * H * math.abs(math.sin(v * math.pi * 3)) * (1 - v))
				roll = v * 14
				S.streak(f, st.trail, at + UP * 0.03 * H, 10, 0.5 * r, C.SAND, 1, 0.6)
			end
			if p then
				kit:ball(p, r, MESA, 0, 1)
				st.cam = st.cam or (if S.near(st.home + f.right * L, st.home) then 1 else -1)
				for i = 0, 2 do -- its seams, on the face the camera sees: they show it turning
					local a = i / 3 * TAU - roll
					local on = (f.fwd * math.cos(a) + UP * math.sin(a)) * 0.65 + f.right * st.cam * 0.75
					kit:spark(p + on * r, 0.2 * r, C.AMBER, 8, 1)
				end
			end
			u = seg(t, HIT1, HIT1 + 0.7)
			if u ~= nil then -- it breaks on the foe
				S.hit(f, u, C.AMBER, 1.2, 253)
				for i = 0, 7 do
					local a = i / 8 * TAU
					local out = f.V(math.cos(a), math.sin(a), 0) * (0.1 + 0.5 * u) * L + UP * (1.8 * u - 2 * u * u) * H
					kit:ball(f.TC + out, (0.3 - 0.15 * u) * r, if i % 2 == 0 then MESA else BAND, 0, 1 - u * u)
				end
				kit:burst(f.TC, u, 14, 0.5 * L, C.SAND, 255, 0.02 * L, nil, 0)
			end
		end,

		-- Landslide (the Mesa Tortoise's ★★★): its stamp breaks the ground and its butte comes up under it, lifting it
		-- high over the field; the butte's side gives way under it as it shuts itself in, and it rides the slope down on
		-- the foes with the rubble; butte and slope sink back into the ground
		["creature_tortoise_mesa_forge@landslide"] = function(f)
			local t, kit, L, H = f.t, f.kit, f.L, f.H
			local st = own(f)
			local now: Vector3 = f.model:GetPivot().Position
			local lift = math.max(0, now.Y - st.at.Position.Y)
			if t < 2.6 then
				st.peak = lift -- how high its butte stands, once it has left it
			end
			local stand = 1 - ease(math.clamp((t - 4.1) / 0.8, 0, 1)) -- (both sink back from 4.1 s)
			local peak: number = st.peak * stand
			local u = seg(t, 1.3, 1.7)
			if u ~= nil then -- its stamp
				kit:shock(st.home + UP * 0.08, (0.2 + 0.7 * ease(u)) * L, 0.02 * L, C.AMBER, 1 - u)
			end
			if peak > 0.01 then
				butte(f, st.home, peak, 1.1 * L)
				if t < 2.4 then
					kit:burst(st.home + UP * 0.05 * H, (t * 2.5) % 1, 10, 0.9 * L, MESA, 257, 0.02 * L, nil, 0)
				end
			end
			if t >= 2.6 and peak > 0.01 then -- the slope, as far as it has slid
				if t < HIT3 + 0.05 then
					st.foot = S.ground(f, now) + UP * lift
				end
				local foot: Vector3 = st.foot
				local toe = S.ground(f, foot)
				local top = st.home + UP * peak
				local on = toe + UP * (foot.Y - toe.Y) * stand
				kit:triangle(top, st.home, toe, MESA, 0, 1, 0.5 * L)
				if (on - toe).Magnitude > 0.05 then
					kit:triangle(top, on, toe, BAND, 0, 1, 0.5 * L)
				end
				if t < HIT3 then
					st.cam = st.cam or (if S.near(st.home + f.right * L, st.home) then 1 else -1)
					kit:burst(foot, (t * 4) % 1, 10, 0.3 * L, C.SAND, 259, 0.02 * L, nil, 0)
					for i = 0, 3 do -- the rubble going down with it, on the face the camera sees
						local v = (t * 1.6 + i * 0.27) % 1
						local q = top:Lerp(foot, v) + f.right * st.cam * 0.27 * L
						local hop = UP * 0.12 * H * math.abs(math.sin(v * 9 + i))
						kit:ball(q + hop, 0.035 * L, if i % 2 == 0 then BAND else MESA, 0, 1)
					end
				end
			end
			u = seg(t, HIT3, HIT3 + 0.9)
			if u ~= nil then
				S.hit(f, u, C.AMBER, 1.8, 261)
				kit:burst(f.T + UP * 0.1 * H, u, 18, 0.8 * L, C.SAND, 263, 0.03 * L, nil, 0)
				for i = 0, 7 do -- its rubble, thrown on over them
					local a = i / 8 * TAU
					local out = f.V(math.cos(a), math.sin(a), 0) * (0.15 + 0.6 * u) * L
						+ UP * (1.6 * u - 1.8 * u * u) * H
					kit:ball(f.T + out, 0.04 * L, if i % 2 == 0 then MESA else BAND, 0, 1 - u * u)
				end
			end
			u = seg(t, 4.1, 4.9)
			if u ~= nil then -- they go back into the ground
				kit:burst(st.home + UP * 0.1 * H, u, 12, 0.9 * L, C.SAND, 265, 0.025 * L, nil, 0)
			end
		end,

		-- Shell Slam (the Tortoise's regular attack, look 1): a great ribbed shell of jade light forms high over the foe
		-- while a ring closes on the ground under it, and drops on it like a lid; shards of jade fly up from its rim
		["creature_tortoise_forge@fx1"] = function(f)
			local k, t, kit, pw = f.k, f.t, f.kit, f.power
			local R = 2.6 * k * pw
			local g = env(t, 0.05, 0.3, 0.46, 0.6)
			if g > 0 then
				kit:ring(f.T + UP * 0.1, R * (1.5 - 0.5 * g), 0.07 * k, C.JADE, 6, g, nil, nil, 16)
				kit:orb(f.A.back, 0.5 * k * g, C.JADE, 7, 0.7 * g)
			end
			local u = seg(t, STRIKE, 0.9)
			local a = if u ~= nil then 1 - ease(math.min(1, u * 1.5)) else math.clamp((t - 0.08) / 0.12, 0, 1)
			if a > 0 then
				local fall = math.clamp((t - 0.08) / (STRIKE - 0.08), 0, 1)
				local c = f.T + UP * 0.9 * f.sky * (1 - fall ^ 4)
				kit:orb(c, R, C.JADE, 3, 0.45 * a, false)
				kit:ring(c + UP * 0.1, R, 0.1 * k, C.JADE, 7, a, nil, nil, 16)
				for i = 0, 2 do -- its ribs
					local d = f.V(math.cos(i / 3 * math.pi + 0.5), math.sin(i / 3 * math.pi + 0.5), 0)
					local pts = {}
					for s = 0, 8 do
						local th = s / 8 * math.pi
						table.insert(pts, c + d * R * math.cos(th) + UP * R * math.sin(th))
					end
					kit:tube(pts, 0.06 * k, C.JADE, 6, a)
				end
			end
			if u ~= nil then
				S.hit(f, u, C.JADE, 1.3 * pw, 301)
				for i = 0, 5 do
					local ang = i / 6 * TAU + 0.4
					local out = f.V(math.cos(ang), math.sin(ang), 0) * (R + 1.5 * k * u)
						+ UP * (0.3 + 5 * u - 5.4 * u * u) * k * pw
					kit:diamond(f.T + out, 0.22 * k, 0.6 * k, C.JADE, 7, 1 - u, t * 8 + i)
				end
			end
		end,

		-- Rune Wheel (the Tortoise's regular attack, look 2): a ring of runes lights under its shell and stands up as a
		-- wheel of jade, which rolls down the field growing, throwing sparks, and bursts on the foe: its spokes fly out
		["creature_tortoise_forge@fx2"] = function(f)
			local k, t, kit, pw = f.k, f.t, f.kit, f.power
			local st = own(f)
			local wind = env(t, 0.04, 0.14, 0.2, 0.28)
			if wind > 0 then
				kit:ring(S.ground(f, f.A.back) + UP * 0.1, 0.6 * f.L * wind, 0.08 * k, C.JADE, 6, wind, nil, nil, 16)
			end
			local roll = seg(t, 0.16, STRIKE)
			if roll ~= nil then
				local r = (1.1 + 1.1 * roll) * k * pw
				local at = (st.home + f.fwd * 0.5 * f.L):Lerp(f.T - f.fwd * 0.5 * k, roll * roll)
				wheel(f, at + UP * r, r, -t * 18, math.min(1, roll * 5))
				S.streak(f, st.trail, at + UP * 0.1, 8, 0.4 * k, C.JADE, 5, 0.6)
				kit:burst(at, (t * 6) % 1, 5, 1.2 * k, C.WHITE, 303, 0.1 * k)
			end
			local u = seg(t, STRIKE, 0.88)
			if u ~= nil then
				local R = (2 + 2.4 * ease(u)) * k * pw
				wheel(f, f.TC, R, -t * 6, 1 - u)
				for i = 0, 5 do
					local a = i / 6 * TAU + 0.3
					local d = f.fwd * math.cos(a) + UP * math.sin(a)
					kit:spike(f.TC + d * 0.4 * R, f.TC + d * (0.9 + 0.7 * u) * R, 0.2 * k, C.JADE, 6, 1 - u)
				end
				kit:star(f.TC, 4.5 * k * pw * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.JADE, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.6 + 4.5 * ease(u)) * k * pw, 0.1 * k, C.JADE, 1 - u)
				kit:burst(f.TC, u, 12, 4 * k * pw, C.WHITE, 305, 0.14 * k, 0.8)
				kit:light(f.TC, C.JADE, 10 * (1 - u))
			end
		end,

		-- Whirlpool Snare (the Island Tortoise's regular attack, look 1): a whirlpool winds up round the foe, closing
		-- and climbing with petals riding it, then bursts: a spout, rings of foam going up, and flowers left behind
		["creature_tortoise_island_forge@fx1"] = function(f)
			local k, t, kit, pw = f.k, f.t, f.kit, f.power
			local spin = env(t, 0.05, 0.25, STRIKE, STRIKE + 0.08)
			if spin > 0 then
				local close = math.clamp((t - 0.05) / (STRIKE - 0.05), 0, 1)
				local R = (3.4 - 1.8 * close * close) * k
				local tall = (1.5 + 3.5 * close) * k * pw
				kit:vortex(f.T, R, tall, C.SEA, t * (1 + close), 4, 4, 0.7 * spin, 1.6, 0.14 * k)
				kit:disc(f.T, R, C.SEA, 2, 0.45 * spin)
				kit:ring(f.T + UP * 0.12, R, 0.08 * k, FOAM, 6, spin, nil, nil, 16)
				for i = 0, 5 do
					local a = t * 9 + i / 6 * TAU
					local v = (t * 1.5 + i / 6) % 1
					local q = f.T + f.V(math.cos(a), math.sin(a), 0) * R * (0.4 + 0.6 * v) + UP * v * tall
					kit:spark(q, 0.18 * k, if i % 2 == 0 then C.PINK else C.STAR, 7, spin)
				end
			end
			local u = seg(t, STRIKE, 0.9)
			if u ~= nil then
				splash(f, u, 1.2 * pw, 311)
				local up = math.sin(math.pi * math.min(1, u * 1.3))
				kit:beam(
					f.T,
					f.T + UP * (0.2 + 0.8 * f.sky * up),
					0.5 * k * pw * (1 - u),
					C.SEA,
					3,
					0.5 * (1 - u),
					false
				)
				for i = 0, 1 do
					local v = (u * 1.6 + i / 2) % 1
					kit:ring(
						f.T + UP * v * 0.7 * f.sky,
						(1 + 1.6 * v) * k * pw,
						0.07 * k,
						FOAM,
						6,
						(1 - u) * (1 - v),
						nil,
						nil,
						16
					)
				end
			end
			local grown = env(t, 0.5, 0.62, 0.78, 0.9)
			if grown > 0 then
				garden(f, grown)
			end
		end,

		-- Tide Hammer (the Island Tortoise's regular attack, look 2): streams of water are drawn up into a great ball of
		-- sea over its shell; it lobs the ball onto the foe, where it breaks in a crown of water arcs and spouts
		["creature_tortoise_island_forge@fx2"] = function(f)
			local k, t, kit, pw = f.k, f.t, f.kit, f.power
			local st = own(f)
			local hold = f.A.back + UP * (0.5 * f.H + 1.2 * k)
			local r = 1.5 * k * pw
			local g = seg(t, 0.05, 0.3)
			if g ~= nil then
				kit:orb(hold, r * ease(g), C.SEA, 6, 0.9, nil, 3)
				kit:converge(hold, 2.2 * r, C.AQUA, g)
				for i = 0, 3 do
					local a = i / 4 * TAU + t * 3
					local b = S.ground(f, hold) + f.V(math.cos(a), math.sin(a), 0) * 1.6 * k
					local bend = f.V(math.cos(a + 1), math.sin(a + 1), 0) * 0.5 * k
					kit:tube({ b, b:Lerp(hold, 0.5) + bend, hold }, 0.1 * k, C.AQUA, 3, 0.7 * ease(g))
				end
			end
			if st.lob == nil and t >= 0.3 then
				st.lob = hold
			end
			local lob: Vector3? = st.lob
			local fly = seg(t, 0.3, STRIKE)
			if lob and fly ~= nil then
				local p = bez(lob, (lob + f.TC) / 2 + UP * 0.6 * f.sky, f.TC, fly)
				kit:orb(p, r, C.SEA, 7, 1, nil, 4)
				S.streak(f, st.trail, p, 8, 0.8 * r, C.AQUA, 4, 0.6)
				kit:burst(p, (t * 5) % 1, 6, 1.5 * k, FOAM, 313, 0.14 * k, nil, 3)
			end
			local u = seg(t, STRIKE, 0.9)
			if u ~= nil then
				splash(f, u, 1.5 * pw, 315)
				for i = 0, 5 do -- its crown: arcs of water thrown out and over
					local a = i / 6 * TAU + 0.2
					local d = f.V(math.cos(a), math.sin(a), 0)
					local reach = (1 + 3.2 * ease(u)) * k * pw
					local pts = {}
					for s = 0, 5 do
						local x = s / 5
						table.insert(
							pts,
							f.T + d * reach * x + UP * math.sin(math.pi * x) * 2.6 * k * pw * (1 - 0.5 * u)
						)
					end
					kit:tube(pts, 0.22 * k, C.SEA, 2, 0.8 * (1 - u), nil, thin)
					kit:spark(pts[#pts], 0.3 * k, FOAM, 3, 0.9 * (1 - u))
				end
			end
		end,

		-- Root Lash (the Woodland Tortoise's regular attack, look 1): roots run humping along the ground from it to the
		-- foe, then three thorned roots whip up out of the earth round the foe and cross over it; leaves and bark fly
		["creature_tortoise_woodland_forge@fx1"] = function(f)
			local k, t, kit, pw = f.k, f.t, f.kit, f.power
			local st = own(f)
			local from = st.home + f.fwd * 0.45 * f.L
			local run = ease(math.clamp((t - 0.06) / 0.32, 0, 1))
			local gone = 1 - ease(math.clamp((t - 0.7) / 0.18, 0, 1))
			if run > 0 and gone > 0 then
				for j = -1, 1 do
					local pts = {}
					for s = 0, 10 do
						local x = s / 10 * run
						local side = f.right * (0.7 * j * (1 - x) + 0.25 * math.sin(x * 9 + j * 2)) * k
						local hump = UP * (0.1 + 0.3 * math.abs(math.sin(x * 11 + j))) * k
						table.insert(pts, from:Lerp(f.T, x) + side + hump)
					end
					kit:tube(pts, 0.2 * k, BARK, 0, gone, nil, thin)
				end
			end
			local lash = ease(math.clamp((t - 0.34) / (STRIKE - 0.34), 0, 1)) * gone
			if lash > 0 then
				for i = 0, 2 do
					local a = i / 3 * TAU + 0.9
					local d = f.V(math.cos(a), math.sin(a), 0)
					local b = f.T + d * 2 * k
					local pts = {}
					for s = 0, 7 do
						local x = s / 7 * lash
						table.insert(pts, b + UP * math.sin(x * 2.4) * 4.2 * k * pw - d * x * x * 3.6 * k)
					end
					kit:tube(pts, 0.26 * k, BARK, 0, 1, nil, thin)
					kit:ball(pts[#pts], 0.4 * k * lash, C.LEAF, 1, 1)
					for n = 2, 6, 2 do -- its thorns
						kit:spike(pts[n], pts[n] + (d * 0.5 + UP * 0.6) * 0.7 * k * lash, 0.12 * k, GREEN, 0, 1)
					end
				end
			end
			local u = seg(t, STRIKE, 0.88)
			if u ~= nil then
				kit:star(f.TC, 4.5 * k * pw * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.LEAF, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.6 + 4.5 * ease(u)) * k * pw, 0.1 * k, C.LEAF, 1 - u)
				kit:burst(f.TC, u, 18, 4.5 * k * pw, C.LEAF, 317, 0.16 * k, 0.8, 4)
				kit:burst(f.T + UP * 0.3 * k, u, 8, 3 * k, BARK, 319, 0.18 * k, 1.2, 0)
				kit:light(f.TC, C.LEAF, 9 * (1 - u))
			end
		end,

		-- Falling Timber (the Woodland Tortoise's regular attack, look 2): a tall tree shoots up behind the foe, creaks
		-- over and comes down across it, crown first; leaves burst from it and drift down, and it fades
		["creature_tortoise_woodland_forge@fx2"] = function(f)
			local k, t, kit, pw = f.k, f.t, f.kit, f.power
			local tall = 6 * k * pw
			local base = f.T + f.fwd * 0.8 * tall + f.right * 0.28 * tall
			local grow = ease(math.clamp((t - 0.05) / 0.22, 0, 1))
			local gone = 1 - ease(math.clamp((t - 0.68) / 0.2, 0, 1))
			local g = env(t, 0.05, 0.15, 0.3, 0.4)
			if g > 0 then
				kit:orb(f.A.back, 0.4 * k * g, C.LEAF, 6, g)
				kit:ring(base + UP * 0.1, 1.2 * k * g, 0.08 * k, C.LEAF, 5, g)
			end
			if grow > 0 and gone > 0 then
				local v = math.clamp((t - 0.3) / (STRIKE - 0.3), 0, 1)
				local th = 1.35 * v * v - 0.1 * math.sin(math.pi * math.clamp((t - STRIKE) / 0.2, 0, 1))
				local dir = UP * math.cos(th) - (f.fwd * 0.8 + f.right * 0.28).Unit * math.sin(th)
				local h = tall * grow
				local top = base + dir * h
				kit:tube({ base - UP * 0.2, base + dir * h * 0.5, top }, 0.42 * k * pw, BARK, 0, gone, nil, thin)
				for i = 0, 1 do -- its boughs
					local at = base + dir * h * (0.5 + 0.2 * i)
					local tip = at + (dir * 0.5 + f.right * (i * 2 - 1) * 0.6 + f.fwd * 0.3) * 0.3 * h
					kit:tube({ at, tip }, 0.16 * k, BARK, 0, gone)
					kit:ball(tip, 0.8 * k * grow, C.LEAF, 0, gone)
				end
				kit:ball(top, 1.5 * k * grow, GREEN, 0, gone)
				kit:ball(top + dir * 0.9 * k + f.right * 0.7 * k, 1.1 * k * grow, C.LEAF, 0, gone)
				kit:ball(top - f.right * 0.8 * k + dir * 0.3 * k, k * grow, C.LEAF, 0, gone)
			end
			local u = seg(t, STRIKE, 0.9)
			if u ~= nil then
				kit:star(f.TC, 5 * k * pw * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.STAR, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.6 + 5 * ease(u)) * k * pw, 0.1 * k, C.LEAF, 1 - u)
				kit:burst(f.TC + UP * k, u, 22, 5 * k * pw, C.LEAF, 321, 0.18 * k, 0.9, 4)
				kit:burst(f.T + UP * 0.3 * k, u, 8, 3 * k, BARK, 323, 0.2 * k, 1.2, 0)
				kit:light(f.TC, C.STAR, 9 * (1 - u))
				for i = 0, 7 do -- leaves coming down
					local v = (u * 1.2 + i * 0.29) % 1
					local out = f.V(math.cos(i * 2.4), math.sin(i * 2.4), 0) * (1 + 2 * ((i * 0.618) % 1)) * k
					kit:spark(f.T + out + UP * (1 - v) * 4 * k, 0.12 * k, C.LEAF, 4, (1 - u) * (1 - v * v))
				end
			end
		end,

		-- Canyon Split (the Mesa Tortoise's regular attack, look 1): its stamp sends a crack of amber light zigzagging
		-- along the ground to the foe, and a row of red rock fangs bursts up along it, leaning on, tallest under the foe
		["creature_tortoise_mesa_forge@fx1"] = function(f)
			local k, t, kit, pw = f.k, f.t, f.kit, f.power
			local st = own(f)
			local from = st.home + f.fwd * 0.45 * f.L
			local stamp = seg(t, 0.05, 0.3)
			if stamp ~= nil then
				kit:shock(from + UP * 0.08, (0.3 + 2.5 * ease(stamp)) * k, 0.07 * k, C.AMBER, 1 - stamp)
			end
			local lit = env(t, 0.08, 0.14, 0.6, 0.85)
			if lit > 0 then
				local run = ease(math.clamp((t - 0.08) / 0.32, 0, 1))
				local pts = {}
				for s = 0, 8 do
					local side = f.right * math.sin(s * 2.4) * 0.45 * k
					table.insert(pts, from:Lerp(f.T, s / 8 * run) + side + UP * 0.12)
				end
				kit:tube(pts, 0.11 * k * pw, C.AMBER, 7, lit)
				kit:burst(pts[#pts], (t * 5) % 1, 5, 1.2 * k, C.SAND, 325, 0.1 * k, nil, 0)
			end
			local u = seg(t, 0.4, 0.9)
			if u ~= nil then
				local rise = ease(math.min(1, u * 6)) * (1 - ease(math.max(0, (u - 0.6) / 0.4)))
				for i = 0, 4 do
					local p = f.T + f.fwd * (i - 1) * 1.1 * k + f.right * ((i % 2) - 0.5) * 0.9 * k
					local h = (4.6 - 1.1 * math.abs(i - 1)) * k * pw * rise
					kit:spike(p, p + (UP + f.fwd * 0.4) * h, 0.6 * k, if i % 2 == 0 then MESA else BAND, 0, 1)
					kit:spark(p + UP * 0.15 * k, 0.35 * k, C.AMBER, 7, rise)
				end
			end
			local v = seg(t, STRIKE, 0.9)
			if v ~= nil then
				S.hit(f, v, C.AMBER, 1.2 * pw, 327)
				kit:burst(f.T + UP * 0.3 * k, v, 14, 4 * k * pw, C.SAND, 329, 0.16 * k, nil, 0)
				for i = 0, 5 do -- chips of rock
					local a = i / 6 * TAU
					local out = f.V(math.cos(a), math.sin(a), 0) * (0.5 + 3 * v) * k + UP * (1 + 5 * v - 6 * v * v) * k
					kit:ball(f.T + out, (0.3 - 0.15 * v) * k, if i % 2 == 0 then MESA else BAND, 0, 1 - v * v)
				end
			end
		end,

		-- Hoodoo Crown (the Mesa Tortoise's regular attack, look 2): a rune ring marks the ground and five banded
		-- hoodoos of red rock come up round the foe one after another, then bow in over it like a closing claw; amber
		-- light bursts up out of their middle and they sink
		["creature_tortoise_mesa_forge@fx2"] = function(f)
			local k, t, kit, pw = f.k, f.t, f.kit, f.power
			local mark = env(t, 0.04, 0.14, 0.32, 0.42)
			if mark > 0 then
				kit:circle(f.T, 2.7 * k * pw * mark, C.AMBER, t * 2, 6, mark)
				kit:burst(f.T + UP * 0.2 * k, (t * 4) % 1, 6, 2.5 * k, C.SAND, 331, 0.1 * k, nil, 0)
			end
			local shut = ease(math.clamp((t - 0.36) / (STRIKE - 0.36), 0, 1))
			local gone = 1 - ease(math.clamp((t - 0.66) / 0.2, 0, 1))
			for i = 0, 4 do -- (open towards itself)
				local up = ease(math.clamp((t - 0.1 - 0.04 * i) / 0.14, 0, 1)) * gone
				if up > 0 then
					local a = -math.pi / 2 + (i - 2) * 0.9
					local d = f.V(math.cos(a), math.sin(a), 0)
					local b = f.T + d * 2.7 * k * pw
					local h = (4 + 0.8 * (i % 2)) * k * pw * up
					local lean = -d * 0.55 * shut * h
					for s = 0, 2 do
						local x = (s + 0.5) / 3
						local w = (1.3 - 0.25 * s) * k
						local colour = if s % 2 == 0 then MESA else BAND
						kit:box(b + UP * h * x + lean * x * x, { w, w, h / 3 }, colour, 0, 1, a)
					end
					kit:box(b + UP * h + lean, { 1.5 * k, 1.5 * k, 0.25 * k }, MESA, 0, 1, a)
				end
			end
			local v = seg(t, STRIKE, 0.9)
			if v ~= nil then
				S.hit(f, v, C.AMBER, 1.3 * pw, 333)
				kit:beam(f.T, f.T + UP * 0.9 * f.sky, 0.7 * k * pw * (1 - v), C.AMBER, 7, 0.8 * (1 - v))
				kit:burst(f.T + UP * 0.3 * k, v, 14, 4 * k * pw, C.SAND, 335, 0.16 * k, nil, 0)
				for i = 0, 5 do -- rubble off them
					local a = i / 6 * TAU + 0.5
					local out = f.V(math.cos(a), math.sin(a), 0) * (1 + 2.5 * v) * k + UP * (3 + 2 * v - 5 * v * v) * k
					kit:ball(f.T + out, (0.3 - 0.15 * v) * k, if i % 2 == 0 then BAND else MESA, 0, 1 - v * v)
				end
			end
		end,

		-- Thagomizer Sweep (the Stego Tortoise's regular attack, look 1): embers gather on its tail, and a great crescent
		-- of bone edged in ember, four tail spikes on its edge, swings up over and down onto the foe; bone spikes
		-- stand up out of the scorched ground
		["creature_tortoise_dino_forge@fx1"] = function(f)
			local k, t, kit, pw = f.k, f.t, f.kit, f.power
			local g = env(t, 0.05, 0.2, 0.34, 0.44)
			if g > 0 then
				kit:orb(f.A.tail, 0.45 * k * g, C.EMBER, 7, g)
				kit:converge(f.A.tail, 1.8 * k, C.AMBER, seg(t, 0.05, 0.34) or 1)
			end
			local sw = seg(t, 0.28, 0.62)
			if sw ~= nil then
				local th = -0.9 + 3.0 * ease(math.min(1, sw / 0.47)) -- (down on it at the blow)
				local facing = UP * math.cos(th) + f.fwd * math.sin(th)
				local R = 3.4 * k * pw
				local c = f.TC - f.fwd * 0.6 * R + UP * 0.2 * R
				local a = 1 - ease(math.max(0, (sw - 0.47) / 0.53))
				kit:crescent(c, R, 0.45 * k, BONE, f.right, facing, 5, a)
				kit:crescent(c, R * 0.86, 0.25 * k, C.EMBER, f.right, facing, 7, 0.7 * a)
				for i = -1, 2 do -- its tail spikes
					local o = th + (i - 0.5) * 0.22
					local d = UP * math.cos(o) + f.fwd * math.sin(o)
					kit:spike(c + d * R, c + d * (R + 1.5 * k * pw), 0.3 * k, BONE, 2, a)
				end
			end
			local v = seg(t, STRIKE, 0.9)
			if v ~= nil then
				S.hit(f, v, C.AMBER, 1.3 * pw, 337)
				kit:burst(f.TC, v, 16, 4.5 * k * pw, C.EMBER, 339, 0.14 * k, 0.9)
				kit:disc(f.T, 2.6 * k * pw * math.min(1, v * 4), C.DARK, 0, 0.6 * (1 - v))
				local pop = math.sin(math.pi * math.min(1, v * 1.2)) ^ 0.5
				for i = 0, 3 do
					local ang = i / 4 * TAU + 0.6
					local d = f.V(math.cos(ang), math.sin(ang), 0)
					local b = f.T + d * 1.4 * k
					kit:spike(b, b + (UP + d * 0.5) * 2.6 * k * pw * pop, 0.35 * k, BONE, 1, 1)
				end
			end
		end,

		-- Amber Rain (the Stego Tortoise's regular attack, look 2): its plates glow and send embers up; five shards of
		-- burning amber slant down out of the sky one after another and stand where they strike, the last and biggest
		-- on the foe
		["creature_tortoise_dino_forge@fx2"] = function(f)
			local k, t, kit, pw = f.k, f.t, f.kit, f.power
			local g = env(t, 0.04, 0.12, 0.3, 0.4)
			if g > 0 then
				kit:orb(f.A.back, 0.5 * k * g, C.AMBER, 7, 0.8 * g)
				for i = 0, 5 do
					local v = (t * 3 + i / 6) % 1
					local out = f.V(math.cos(i * 2.4), math.sin(i * 2.4), 0) * 0.6 * k
					kit:spark(f.A.back + out + UP * v * 0.8 * f.sky, 0.14 * k, C.EMBER, 8, g * (1 - v))
				end
			end
			local back = (UP - f.fwd * 0.45).Unit -- the way they came
			for i = 0, 4 do
				local land = STRIKE - 0.05 * (4 - i)
				local big = if i == 4 then 1.6 else 1
				local to = if i == 4
					then f.T
					else f.T + f.right * math.cos(i * 2.3) * 1.6 * k + f.fwd * (0.4 + 0.5 * i) * k
				local fl = seg(t, land - 0.17, land)
				if fl ~= nil then
					local p = to + back * 1.1 * f.sky * (1 - fl * fl)
					kit:diamond(p, 0.4 * k * pw * big, 1.3 * k * pw * big, C.AMBER, 7, 1, t * 10, back)
					kit:spike(p, p + back * 3 * k * big, 0.3 * k * big, C.EMBER, 6, 0.6)
				end
				local q = seg(t, land, 0.9)
				if q ~= nil then
					local stand = 1 - ease(math.max(0, (q - 0.6) / 0.4))
					local tip = to + (UP + f.fwd * 0.3 * ((i % 3) - 1)) * 1.8 * k * pw * big * stand
					kit:spike(to, tip, 0.45 * k * big, C.AMBER, 5, 0.9 * stand)
					local pop = seg(t, land, land + 0.2)
					if pop ~= nil then
						kit:ring(to + UP * 0.1, (0.4 + 1.6 * pop) * k, 0.06 * k, C.EMBER, 6, 1 - pop, nil, nil, 12)
						kit:burst(to + UP * 0.3 * k, pop, 5, 1.6 * k, C.EMBER, 341 + i, 0.1 * k)
					end
				end
			end
			local v = seg(t, STRIKE, 0.9)
			if v ~= nil then
				S.hit(f, v, C.EMBER, 1.3 * pw, 347)
				kit:burst(f.TC, v, 12, 4 * k * pw, C.AMBER, 349, 0.14 * k, 0.9)
			end
		end,

		-- Solar Lance (the Sunfire War-Tortoise's regular attack, look 1): its sun cannon drinks in rings of light, then
		-- fires a thick beam of sunfire through the foe, rings racing down it; a sun swells on the foe and bursts in
		-- rays, a ring and a shock wave
		["creature_tortoise_sahara_forge@fx1"] = function(f)
			local k, t, kit, pw = f.k, f.t, f.kit, f.power
			local muzzle = f.A.chest
			local g = env(t, 0.04, 0.3, 0.38, 0.44)
			if g > 0 then
				kit:orb(muzzle, 0.9 * k * g, C.SUN, 8, g, nil, 5 * g)
				kit:converge(muzzle, 2.6 * k, C.GOLD, seg(t, 0.04, 0.38) or 1)
				for i = 0, 1 do
					local v = ((t - 0.04) * 3 + i / 2) % 1
					local at = muzzle + f.fwd * 0.3 * k
					kit:ring(at, (2.4 - 2 * v) * k * g, 0.05 * k, C.GOLD, 6, 0.8 * g * v, f.fwd, nil, 16)
				end
			end
			kit:aura(C.SUN, 0.4 * env(t, 0.04, 0.3, 0.5, 0.7))
			local fire = env(t, 0.39, STRIKE, 0.52, 0.66)
			if fire > 0 then
				local far = f.TC + f.fwd * 6 * k * pw
				kit:beam(muzzle, far, 0.8 * k * pw * fire, C.SUN, 9, fire)
				for i = 0, 1 do
					local v = ((t - 0.39) * 4 + i / 2) % 1
					kit:ring(
						muzzle:Lerp(far, v),
						(0.8 + 1.6 * v) * k * pw,
						0.07 * k,
						C.YELLOW,
						7,
						fire * (1 - v),
						f.fwd,
						nil,
						16
					)
				end
				kit:star(muzzle, 2.4 * k * fire, C.SUN, fire)
			end
			local u = seg(t, STRIKE, 0.9)
			if u ~= nil then
				local big = ease(math.min(1, u * 3))
				kit:orb(f.TC, (0.8 + 2.2 * big) * k * pw, C.YELLOW, 8, (1 - u) ^ 1.5, nil, 6)
				kit:star(f.TC, 6 * k * pw * (0.6 + 0.4 * big), C.SUN, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.6 + 5.5 * ease(u)) * k * pw, 0.1 * k, C.SUN, 1 - u)
				kit:ring(f.TC, (0.8 + 4 * ease(u)) * k * pw, 0.08 * k, C.GOLD, 7, 1 - u, f.fwd, nil, 16)
				for i = 0, 5 do -- its rays
					local a = i / 6 * TAU + 0.5
					local d = (f.fwd * math.cos(a) + UP * math.sin(a) + f.right * 0.3 * ((i % 2) * 2 - 1)).Unit
					kit:spike(f.TC + d * 1.2 * k, f.TC + d * (2 + 3.5 * big) * k * pw, 0.3 * k, C.GOLD, 6, 1 - u)
				end
				kit:burst(f.TC, u, 14, 5 * k * pw, C.GOLD, 351, 0.14 * k)
			end
		end,

		-- High Noon (the Sunfire War-Tortoise's regular attack, look 2): a sun with a turning corona forms high over
		-- the foe above a golden sun circle on the ground; a pillar of light comes down on the foe, halos climbing it,
		-- and rays of gold shoot out along the ground
		["creature_tortoise_sahara_forge@fx2"] = function(f)
			local k, t, kit, pw = f.k, f.t, f.kit, f.power
			local top = f.T + UP * 0.95 * f.sky
			local g = env(t, 0.04, 0.3, 0.4, STRIKE)
			if g > 0 then
				kit:circle(f.T, 3.2 * k * pw * g, C.GOLD, t * 3, 6, g)
			end
			local sun = env(t, 0.06, 0.32, 0.5, 0.7)
			if sun > 0 then
				kit:orb(top, 1.7 * k * pw * sun, C.SUN, 8, sun, nil, 5 * sun)
				kit:beam(top, f.T, 0.05 * k, C.YELLOW, 5, 0.4 * sun)
				if t < 0.47 then -- its corona
					for i = 0, 7 do
						local a = t * 2.5 + i / 8 * TAU
						local d = f.fwd * math.cos(a) + UP * math.sin(a)
						local tip = top + d * (3.2 + (i % 2)) * k * pw * sun
						kit:spike(top + d * 2 * k * pw * sun, tip, 0.3 * k, C.GOLD, 6, sun)
					end
				end
			end
			local pillar = env(t, 0.42, 0.46, 0.58, 0.86)
			if pillar > 0 then
				kit:beam(f.T, top, 1.5 * k * pw * pillar, C.SUN, 8, 0.8 * pillar)
				kit:disc(f.T, 3 * k * pw * pillar, C.YELLOW, 4, 0.5 * pillar)
				for i = 0, 2 do -- halos going up it
					local v = ((t - 0.42) * 2.5 + i / 3) % 1
					local at = f.T + UP * v * 0.9 * f.sky
					kit:ring(at, (2.6 - 0.8 * v) * k * pw, 0.07 * k, C.GOLD, 7, pillar * (1 - v), nil, nil, 12)
				end
			end
			local u = seg(t, STRIKE, 0.9)
			if u ~= nil then
				local big = ease(math.min(1, u * 3))
				kit:star(f.TC, 6 * k * pw * (0.6 + 0.4 * big), C.SUN, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.6 + 6 * ease(u)) * k * pw, 0.1 * k, C.SUN, 1 - u)
				for i = 0, 7 do -- rays along the ground
					local a = i / 8 * TAU + 0.2
					local d = f.V(math.cos(a), math.sin(a), 0)
					local b = f.T + d * 1.2 * k + UP * 0.2 * k
					kit:spike(
						b,
						f.T + d * (2.5 + 3.5 * big) * k * pw + UP * (0.2 + 1.2 * big) * k,
						0.35 * k,
						C.GOLD,
						6,
						1 - u
					)
				end
				kit:burst(f.TC, u, 16, 5 * k * pw, C.GOLD, 353, 0.14 * k)
				kit:light(f.TC, C.SUN, 12 * (1 - u))
			end
		end,
	}
	-- (the Stego Tortoise's three are the Tortoise's own, and so are their effects)
	spells.creature_tortoise_dino_forge = spells.tortoise
	for _, name in { "spindash", "cannonball" } do
		spells[`creature_tortoise_dino_forge@{name}`] = spells[`creature_tortoise_forge@{name}`]
	end
	return spells
end
