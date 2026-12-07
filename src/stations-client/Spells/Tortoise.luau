--!strict
-- The tortoises' spells (magic.py's tortoise and its variants). Drawn afresh each frame: see Spells.
return function(S: any)
	local C, Z, ease, seg, env, bez = S.C, S.Z, S.ease, S.seg, S.env, S.bez
	local TAU = S.TAU

	-- the staged power attacks' (STATION-276): their books' hits, which the server times its hits by
	local RAM, BREAKER = 19 / 24, 82 / 24
	local UP = Vector3.yAxis
	local FOAM = Color3.new(0.9, 0.97, 1)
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

	return {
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
			local BARK = Color3.new(0.35, 0.22, 0.1)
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
			local RED, BAND = Color3.new(0.72, 0.3, 0.16), Color3.new(0.88, 0.55, 0.3)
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
	}
end
