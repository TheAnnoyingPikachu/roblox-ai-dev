--!strict
-- The meerkats' spells (magic.py's meerkat and its variants). Drawn afresh each frame: see Spells.
return function(S: any)
	local C, Z, ease, seg, env = S.C, S.Z, S.ease, S.seg, S.env
	local TAU = S.TAU

	-- the staged power attacks' (STATION-276): their books' hits, which the server times its hits by
	local STAR, HORIZON = 19 / 24, 82 / 24
	local UP = Vector3.yAxis
	-- the other meerkats' staged power attacks (STATION-279): their hits are the books' too
	local HIT1, HIT3 = STAR, HORIZON
	local own, hit = S.own, S.hit
	local GREY = Color3.new(0.55, 0.6, 0.66) -- the saucer's hull
	local staged: { [any]: any } = setmetatable({}, { __mode = "k" }) -- each cast's own: where it began, its streaks
	-- a black hole of radius `r` at `p`: a dark ball in a violet rim, a ring of light tipped to the battle's shot
	-- turning round it, dust falling in along the ring
	local function hole(f: any, p: Vector3, r: number)
		local kit = f.kit
		local n = (UP + f.right * 0.45).Unit
		local side = n:Cross(f.fwd)
		kit:ball(p, r, C.DARK, 0, 1)
		kit:shell(p, 1.12 * r, C.VIOLET, 0.9)
		kit:ring(p, 1.6 * r, math.min(0.1 * r, 0.16 * f.k), C.LAV, 8, 0.9, n)
		for i = 0, 7 do
			local a = i / 8 * TAU + f.t * 9
			local d = (2.6 - ((f.t * 2.5 + i * 0.13) % 1) * 1.5) * r
			kit:spark(p + (f.fwd * math.cos(a) + side * math.sin(a)) * d, math.min(0.1 * r, 0.14 * f.k), C.LAV, 7, 0.9)
		end
	end

	local spells = {
		-- Sun Orb: Holds its paws up and gathers a little sun overhead, rays turning round it, then hurls it at the
		-- target.
		meerkat = function(f)
			local k, t = f.k, f.t
			local hands = (f.A.paw_l + f.A.paw_r) / 2
			local grow = seg(t, 0.2, 0.7)
			if grow ~= nil then
				local p = hands + Z(0.5 * k)
				local R = 0.9 * k * ease(grow)
				f.kit:orb(p, R, C.SUN, 7, 1, nil, 4)
				for i = 0, 7 do -- rays turning round it
					local a = t * 4 + i / 8 * TAU
					local d = f.V(0.2 * math.sin(a), math.cos(a), math.sin(a))
					f.kit:spike(p + d * R, p + d * R * 1.9, 0.12 * k, C.SUN, 7, 0.8 * ease(grow))
				end
			end
			S.flight(f, hands + Z(0.5 * k), f.TC, 0.7, S.IMPACT, 2.5 * k, function(p: Vector3)
				f.kit:orb(p, 0.9 * k, C.SUN, 8, 1, nil, 4)
			end, { C.SUN, 0.8 * k })
			S.impact(f, C.SUN, 3.5, 11)
			local u = seg(t, S.IMPACT, S.IMPACT + 0.45)
			if u ~= nil then
				f.kit:orb(f.TC, (1 + 2.6 * ease(u)) * k, C.FIRE, 5, 0.6 * (1 - u), false)
			end
		end,

		-- Comet Strike: Points to the sky with a line of starlight; a comet streaks across the sky and crashes onto the
		-- target in a shower of stars.
		creature_meerkat_star_forge = function(f)
			local k, t = f.k, f.t
			local hand = f.A.paw_r
			f.kit:aura(C.STAR, 0.2 * env(t, 0.25, 0.4, 0.82, 0.92))
			local far = f.T + f.V(6, 10, f.sky * 1.4) * k -- high over the target and the paw: no zero-length line
			local u = seg(t, 0.35, S.IMPACT)
			if u ~= nil then
				local p = far:Lerp(f.TC, ease(u) ^ 1.6)
				local d = (far - f.TC).Unit
				f.kit:orb(p, 1.0 * k, C.STAR, 9, 1, nil, 4)
				f.kit:spike(p, p + d * 7 * k, 1.0 * k, C.VIOLET, 4, 0.55)
				f.kit:spike(p, p + d * 5 * k, 0.6 * k, C.STAR, 6, 0.7)
				for i = 0, 5 do
					local jitter = f.V(math.sin(i * 3 + t * 20), 0, math.cos(i * 2 + t * 17)) * 0.6 * k
					f.kit:spark(p + d * (1.5 + i) * k + jitter, 0.15 * k, C.WHITE, 9, 1 - i / 6)
				end
			end
			local line = env(t, 0.3, 0.45, 0.8, 0.9)
			if line > 0 then -- it points the way with a thin line of starlight
				f.kit:beam(hand, hand + (far - hand).Unit * 6 * k, 0.05 * k, C.STAR, 7, line)
			end
			u = seg(t, S.IMPACT, 1.55)
			if u ~= nil then
				f.kit:disc(f.T, 3 * k, C.DARK, 0, 0.7 * (1 - u))
				for i = 0, 9 do
					local a = i / 10 * TAU
					local q = f.T
						+ f.V(math.cos(a), math.sin(a), 0) * (1 + 4 * ease(u)) * k
						+ Z(3 * k * math.sin(math.pi * u))
					f.kit:spike(q - Z(0.3 * k), q + Z(0.3 * k), 0.25 * k, C.STAR, 8, 1 - u)
					f.kit:spike(q + Z(0.3 * k), q - Z(0.3 * k), 0.25 * k, C.STAR, 8, 1 - u)
				end
			end
			S.impact(f, C.STAR, 5, 57)
		end,

		-- Abduction Beam: Calls a flying saucer over the target, lifts it up in a green tractor beam, then zaps it back
		-- down.
		creature_meerkat_storm_forge = function(f)
			local k, t = f.k, f.t
			local hover = f.T + Z(f.sky * 0.7)
			local come = seg(t, 0.25, 0.55)
			if t >= 0.25 then
				local p = if come ~= nil then hover + f.V(-8, 6, 4) * k * (1 - ease(come)) else hover
				if t > 1.1 then
					p = hover + f.V(8, -4, 5) * k * ease(math.min(1, (t - 1.1) / 0.35))
				end
				p = p + Z(0.2 * k * math.sin(t * 9))
				-- the saucer: magic.py's squashed sphere (radius 2.6, 1 thick), as a flat beam half as thick, no core
				f.kit:beam(p - Z(0.25 * k), p + Z(0.25 * k), 2.6 * k, Color3.new(0.55, 0.6, 0.66), 0.2, 1.0, false)
				f.kit:orb(p + Z(0.5 * k), 1.0 * k, C.ALIEN, 3, 0.6, false)
				for i = 0, 7 do
					local a = i / 8 * TAU + t * 6
					local col = if i % 2 == 0 then C.ALIEN else C.YELLOW
					f.kit:spark(p + f.V(math.cos(a), math.sin(a), -0.05) * 2.4 * k, 0.22 * k, col, 9, 1)
				end
			end
			local beam = env(t, 0.55, 0.62, 0.86, S.IMPACT)
			if beam > 0 then -- the tractor beam on the target (the concept lifted it; the game cannot)
				f.kit:spike(f.T, hover, 2.0 * k, C.ALIEN, 3, 0.3 * beam)
				f.kit:light(f.TC, C.ALIEN, 5 * beam)
				for i = 0, 4 do
					local v = (t * 1.5 + i / 5) % 1
					f.kit:ring(f.T:Lerp(hover, v), 2.0 * k * (1 - v) + 0.4, 0.06 * k, C.ALIEN, 7, beam * (1 - v))
				end
			end
			local u = seg(t, 0.86, 1.0)
			if u ~= nil then -- and zaps it down (at the unmoved target)
				f.kit:bolt(hover - Z(0.5 * k), f.TC, C.ALIEN, 0.12 * k, 0.12, nil, math.floor(t * 30))
			end
			S.impact(f, C.ALIEN, 4, 59)
		end,

		-- Singularity: throws a tiny black dot that opens into a hole under the target, pulls everything in and bursts
		creature_meerkat_blackhole_forge = function(f)
			local k, t = f.k, f.t
			S.flight(f, f.A.paw_r, f.T + Z(0.3 * k), 0.45, 0.72, 3 * k, function(p)
				f.kit:ball(p, 0.18 * k, C.DARK, 0, 1)
			end, { C.VIOLET, 0.3 * k })
			local u = seg(t, 0.72, 1.25)
			if u ~= nil then
				local open = ease(math.min(1, u * 3)) * (1 - ease(math.max(0, (u - 0.85) / 0.15)))
				local R = math.max(0.05, 2.6 * open) * k
				f.kit:disc(f.T + Z(0.06 * k), R, C.DARK, 0, 1)
				f.kit:ring(f.T + Z(0.1 * k), R, 0.14 * k, C.VIOLET, 8, 1)
				f.kit:orb(f.TC, math.max(0.05, 0.9 * open) * k, C.DARK, 0, 0.9, false)
				for i = 0, 9 do -- dust spiralling in
					local a = i / 10 * TAU + t * 9
					local r = R * (1.6 - ((u * 2.5 + i * 0.1) % 1) * 1.3)
					local q = f.T + f.V(math.cos(a), math.sin(a), 0) * r + Z((0.3 + (i % 3) * 0.5) * k)
					f.kit:spark(q, 0.14 * k, C.LAV, 7, 0.9)
				end
			end
			u = seg(t, 1.2, 1.55)
			if u ~= nil then
				f.kit:orb(f.TC, (0.6 + 3 * ease(u)) * k, C.VIOLET, 8, (1 - u) ^ 2, false)
				f.kit:burst(f.TC, u, 18, 5 * k, C.LAV, 105, 0.16 * k)
				f.kit:ring(f.T + Z(0.1 * k), (1 + 4 * ease(u)) * k, 0.12 * k, C.VIOLET, 7, 1 - u)
			end
			S.impact(f, C.VIOLET, 3, 107, nil, false)
		end,

		-- Dark Star (STATION-276: the Black Hole Meerkat's ★, performed by its model): a dark star grows before its
		-- chest as it hunches over it and winds up; it hurls it, and the star swallows the foe for a moment and bursts
		["creature_meerkat_blackhole_forge@star"] = function(f)
			local k, t, kit = f.k, f.t, f.kit
			local st = staged[f]
			if st == nil then
				st = { from = nil }
				staged[f] = st
			end
			local hold = f.A.chest + f.fwd * 0.7 * k + UP * 0.3 * k
			local grow = seg(t, 0.05, 0.56)
			if grow ~= nil then
				hole(f, hold, (0.12 + 0.4 * ease(grow)) * k)
				kit:converge(hold, 1.6 * k, C.VIOLET, grow)
			elseif st.from == nil and t > 0.56 then
				st.from = hold
			end
			if st.from then
				S.flight(f, st.from, f.TC, 0.56, STAR, 1.2 * k, function(p: Vector3)
					hole(f, p, 0.8 * k)
				end, { C.VIOLET, 0.7 * k })
			end
			local u = seg(t, STAR, STAR + 0.7)
			if u ~= nil then
				local open = ease(math.min(1, u * 5)) * (1 - ease(math.clamp((u - 0.45) / 0.3, 0, 1)))
				if open > 0 then
					hole(f, f.TC, 0.8 * (f.TC - f.T).Y * open)
				end
				kit:star(f.TC, 4 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.VIOLET, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.6 + 4 * ease(u)) * k, 0.1 * k, C.VIOLET, 1 - u)
				kit:burst(f.TC, u, 16, 4.5 * k, C.LAV, 109, 0.15 * k, 0.8)
				kit:light(f.TC, C.VIOLET, 9 * (1 - u))
			end
		end,

		-- Event Horizon (STATION-276: the Black Hole Meerkat's ★★★, performed by its model): a hole opens under it as
		-- it barks the alarm and it drops in; its black hole closes over it and carries it up over the foes, lets it
		-- go and it comes down on them fists first; the hole falls on them after it, and a dark floor spreads under
		-- them, shards of it pulled up and in; it stands tall and bounds home
		["creature_meerkat_blackhole_forge@horizon"] = function(f)
			local k, t, kit, H = f.k, f.t, f.kit, f.H
			local st = staged[f]
			if st == nil then
				st = { home = S.ground(f, f.mid), top = nil, way = {}, back = {} }
				staged[f] = st
			end
			local body = (f.A.nose + f.A.tail) / 2 -- its middle now, curled or not: between its nose and its tail's end
			local R, foe = 0.65 * H, (f.TC - f.T).Y
			kit:aura(C.VIOLET, 0.08 * env(t, 0.4, 0.8, 1.1, 1.3)) -- (stronger hides its own dark coat)
			local pit = env(t, 0.35, 1.0, 1.35, 1.6)
			if pit > 0 then -- the hole opening under it
				kit:disc(st.home, R * pit, C.DARK, 0, 1, nil, 0.06)
				kit:ring(st.home + UP * 0.1 * k, R * pit, 0.12 * k, C.VIOLET, 8, pit)
				for i = 0, 7 do
					local a = i / 8 * TAU + t * 7
					local d = R * pit * (1.5 - ((t * 2 + i * 0.13) % 1) * 1.2)
					kit:spark(st.home + f.V(math.cos(a), math.sin(a), 0) * d + UP * 0.25 * k, 0.12 * k, C.LAV, 7, pit)
				end
			end
			-- its black hole: it closes over it as it drops in (it is curled inside, unseen) and carries it up over the
			-- foes; once it has let it go it hangs over them, smaller, and falls on them as it lands
			local closed = ease(math.clamp((t - 1.12) / 0.26, 0, 1))
			if closed > 0 and t < 2.9 then
				st.top = body
				hole(f, body, R * closed)
				if t > 1.45 then
					S.streak(f, st.way, body, 10, 0.5 * R, C.VIOLET, 5, 0.5)
				end
			elseif st.top and t < HORIZON + 0.55 then
				local top = st.top :: Vector3
				local out = ease(math.clamp((t - 2.9) / 0.2, 0, 1))
				local fall = ease(math.clamp((t - HORIZON + 0.12) / 0.12, 0, 1))
				local p = top:Lerp(Vector3.new(f.T.X, top.Y, f.T.Z), out):Lerp(f.TC, fall)
				local u = math.clamp((t - HORIZON) / 0.55, 0, 1)
				local r = R * (1 - 0.5 * out)
				if u > 0 then -- it swallows them for a moment
					r = math.max(r, 0.8 * foe) * (1 - ease(math.clamp((u - 0.25) / 0.45, 0, 1)))
				end
				if r > 0.02 then
					hole(f, p, r)
				end
			end
			if t >= 2.9 and t < HORIZON + 0.1 then -- the drop: darkness streaming off it
				S.streak(f, st.way, f.A.chest, 10, 0.5 * k, C.VIOLET, 6, 0.6)
			end
			local u = seg(t, HORIZON, HORIZON + 0.7)
			if u ~= nil then
				kit:star(f.TC, 6 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.LAV, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.8 + 3 * H / k * ease(u)) * k, 0.14 * k, C.VIOLET, 1 - u)
				kit:burst(f.TC, u, 20, 6 * k, C.LAV, 111, 0.18 * k, 0.6)
				kit:light(f.TC, C.VIOLET, 12 * (1 - u))
			end
			local floor = env(t, HORIZON, HORIZON + 0.25, 4.1, 4.6)
			if floor > 0 then -- the horizon: a dark floor under them ringed in violet, shards of it pulled up and in
				local wide = 0.9 * H * floor
				kit:disc(f.T, wide, C.DARK, 0, 1, nil, 0.06)
				kit:ring(f.T + UP * 0.1 * k, wide, 0.14 * k, C.VIOLET, 8, floor)
				for i = 0, 9 do
					local a = i / 10 * TAU + t * 2
					local v = (t * 0.9 + i * 0.37) % 1
					local q = f.T + f.V(math.cos(a), math.sin(a), 0) * wide * (1 - 0.8 * v) + UP * (0.2 + 2.4 * v) * foe
					kit:diamond(q, 0.18 * k, 0.5 * k, C.LAV, 6, floor * (1 - v), t * 6 + i)
				end
			end
			if t >= 5.0 and t < 5.7 then -- bounding home
				S.streak(f, st.back, f.A.chest, 8, 0.4 * k, C.VIOLET, 6, 0.5)
			end
		end,

		-- Quick Claw (STATION-279: the Meerkat's ★, performed by its model): dust off its dash, its paw lit as it winds
		-- back, and three lines of light raked down across the foe
		["creature_meerkat_forge@quickclaw"] = function(f)
			local t, kit, H = f.t, f.kit, f.H
			local st = own(f)
			if t >= 0.3 and t < HIT1 + 0.1 then
				S.streak(f, st.trail, f.A.chest, 9, 0.06 * H, C.SAND, 5, 0.5)
			end
			local wind = env(t, 0.5, 0.64, HIT1, HIT1 + 0.05)
			if wind > 0 then
				kit:orb(f.A.paw_r, 0.06 * H * wind, C.SUN, 9, wind, nil, 3 * wind)
			end
			local u = seg(t, HIT1 - 0.06, HIT1 + 0.3)
			if u ~= nil then -- the rake
				local foe = (f.TC - f.T).Y
				for i = -1, 1 do
					local p = f.TC + UP * i * 0.3 * foe + f.fwd * i * 0.12 * foe
					kit:crescent(p, 0.8 * foe, 0.06 * foe, C.SUN, f.right, (f.fwd - UP).Unit, 8, 1 - u)
				end
			end
			u = seg(t, HIT1, HIT1 + 0.6)
			if u ~= nil then
				hit(f, u, C.SUN, 1, 187)
			end
		end,

		-- Burrow Blitz (the Meerkat's ★★★): dirt flies as it digs and it goes down its hole; a mound runs under the
		-- ground to the foes, leaving a furrow; it bursts out of the ground in front of them in a fountain of earth,
		-- a little sun gathering on its fists, and brings it down on them
		["creature_meerkat_forge@burrow"] = function(f)
			local t, kit, H = f.t, f.kit, f.H
			local st = own(f)
			local under = S.ground(f, f.A.chest) -- the ground over it, wherever it is
			local dig = env(t, 0.26, 0.4, 1.15, 1.4)
			if dig > 0 then -- what it digs, thrown out behind it
				for i = 0, 7 do
					local v = (t * 2.2 + i * 0.31) % 1
					local out = -f.fwd * (0.2 + 0.9 * v) * H + f.right * math.sin(i * 2.4) * 0.25 * H
					kit:ball(
						st.home + out + UP * (1.6 * v - 1.9 * v * v + 0.05) * H,
						0.05 * H,
						C.SAND,
						0,
						dig * (1 - v)
					)
				end
			end
			local pit = env(t, 0.5, 1.1, 2.6, 3.2)
			if pit > 0 then -- its hole
				kit:disc(st.home, 0.4 * H * pit, C.DARK, 0, 1, nil, 0.06)
				kit:ring(st.home + UP * 0.05, 0.42 * H * pit, 0.05 * H, C.SAND, 1, pit)
			end
			if t >= 1.45 and t < 2.78 then -- the mound over it, dirt jumping off it
				if t - st.last >= 0.06 then
					st.last = t
					table.insert(st.low, under)
				end
				kit:ball(under - UP * 0.08 * H, 0.3 * H, C.SAND, 0, 1)
				for i = 0, 4 do
					local v = (t * 3 + i * 0.37) % 1
					local off = f.V(math.sin(i * 2.1) * 0.25 * H, 0.3 * H * v, (1.2 * v - 1.5 * v * v + 0.2) * H)
					kit:ball(under + off, 0.04 * H, C.SAND, 0, 1 - v)
				end
			end
			local furrow = 1 - math.clamp((t - 4.2) / 0.5, 0, 1)
			if furrow > 0 then
				for _, p in st.low do
					kit:ball(p - UP * 0.1 * H, 0.2 * H, C.SAND, 0, furrow)
				end
			end
			if st.out == nil and t >= 2.75 then
				st.out = under
			end
			local u = seg(t, 2.75, 3.35)
			if u ~= nil and st.out then -- out of the ground
				local at: Vector3 = st.out
				kit:disc(at, 0.4 * H, C.DARK, 0, 1 - u, nil, 0.06)
				kit:spike(
					at,
					at + UP * 1.6 * H * ease(math.min(1, u * 3)),
					0.25 * H * (1 - u),
					C.SAND,
					0,
					0.6 * (1 - u)
				)
				kit:burst(at + UP * 0.2 * H, u, 16, 1.2 * H, C.SAND, 189, 0.06 * H, nil, 0)
				for i = 0, 5 do -- stones thrown up with it
					local a = i / 6 * TAU + 0.5
					local out = f.V(math.cos(a), math.sin(a), 0) * (0.2 + 0.7 * u) * H
						+ UP * (2.4 * u - 2.6 * u * u) * H
					kit:diamond(at + out, 0.05 * H, 0.1 * H, C.ROCK, 0, 1 - u, t * 7 + i)
				end
			end
			local sun = env(t, 2.85, 3.1, HIT3, HIT3 + 0.05)
			if sun > 0 then -- the little sun on its fists
				local fists = (f.A.paw_l + f.A.paw_r) / 2
				kit:orb(fists, 0.16 * H * sun, C.SUN, 8, sun, nil, 4 * sun)
				S.streak(f, st.trail, fists, 8, 0.1 * H, C.SUN, 6, 0.6)
			end
			u = seg(t, HIT3, HIT3 + 0.8)
			if u ~= nil then
				hit(f, u, C.SUN, 1.6, 191)
				kit:orb(f.TC, (0.3 + 1.0 * ease(u)) * H, C.FIRE, 5, 0.6 * (1 - u), false)
				kit:shock(f.T + UP * 0.08, (0.2 + 1.6 * ease(u)) * H, 0.04 * H, C.SAND, 1 - u)
			end
		end,

		-- Ray Blast (the Alien Meerkat's ★; it stays on its spot): a charge builds between its paws, and it fires it at
		-- the foe as a ray, rings left hanging along it
		["creature_meerkat_storm_forge@rayblast"] = function(f)
			local t, kit, H = f.t, f.kit, f.H
			local paws = (f.A.paw_l + f.A.paw_r) / 2
			local charge = seg(t, 0.15, 0.7)
			if charge ~= nil then
				kit:orb(paws, (0.04 + 0.1 * ease(charge)) * H, C.ALIEN, 9, 1, nil, 4 * charge)
				kit:converge(paws, 0.35 * H, C.ALIEN, charge)
			end
			local u = seg(t, 0.7, 1.15)
			if u ~= nil then
				local head = math.clamp((t - 0.7) / (HIT1 - 0.7), 0, 1)
				local to = paws:Lerp(f.TC, head)
				local a = if t < HIT1 then 1 else 1 - (t - HIT1) / (1.15 - HIT1)
				kit:beam(paws, to, 0.05 * H * a, C.ALIEN, 9, a)
				kit:orb(to, 0.09 * H, C.ALIEN, 9, a, nil, 4 * a)
				for i = 1, 4 do
					if head >= i / 5 then
						local age = math.clamp((t - 0.7 - (HIT1 - 0.7) * i / 5) / 0.3, 0, 1)
						local p = paws:Lerp(f.TC, i / 5)
						kit:ring(p, (0.06 + 0.16 * age) * H, 0.012 * H, C.ALIEN, 8, (1 - age) * a, (f.TC - paws).Unit)
					end
				end
			end
			u = seg(t, HIT1, HIT1 + 0.6)
			if u ~= nil then
				hit(f, u, C.ALIEN, 1, 193)
				kit:orb(f.TC, (0.15 + 0.5 * ease(u)) * H, C.ALIEN, 5, 0.6 * (1 - u), false)
			end
		end,

		-- Mothership (the Alien Meerkat's ★★★): its saucer comes at its bark and takes it up in its beam, carries it
		-- over the foes and lets it go; as it lands on them the saucer fires straight down, and is gone
		["creature_meerkat_storm_forge@mothership"] = function(f)
			local t, kit, H = f.t, f.kit, f.H
			local st = own(f)
			local R = 0.4 * H -- the saucer's
			if t < 2.92 then
				st.top = f.A.crown + UP * 0.2 * H -- just over its head, while it holds it (higher is out of the picture)
			end
			local top: Vector3 = st.top
			local come, leave = seg(t, 0.45, 1.05), seg(t, 4.2, 4.8)
			if t >= 0.45 and t < 4.8 then
				local p = top
				if come ~= nil then
					p = top + (UP * 0.3 * H - f.fwd * 2.5 * H) * (1 - ease(come)) -- (in level: from above it is unseen)
				elseif leave ~= nil then
					p = top + (UP * 1.5 * H + f.fwd * 2.5 * H) * ease(leave)
				end
				p += UP * 0.04 * H * math.sin(t * 9)
				kit:beam(p - UP * 0.1 * R, p + UP * 0.1 * R, R, GREY, 0.2, 1, false)
				kit:orb(p + UP * 0.2 * R, 0.4 * R, C.ALIEN, 3, 0.6, false)
				for i = 0, 7 do
					local a = i / 8 * TAU + t * 6
					local rim = f.V(math.cos(a), math.sin(a), -0.02) * 0.92 * R
					kit:spark(p + rim, 0.08 * R, if i % 2 == 0 then C.ALIEN else C.YELLOW, 9, 1)
				end
			end
			local beam = env(t, 1.05, 1.2, 2.85, 2.95)
			if beam > 0 then -- its beam, down to the ground under it
				local ground = S.ground(f, top)
				kit:spike(ground, top, 0.6 * R, C.ALIEN, 3, 0.16 * beam) -- (faint: it is inside it)
				for i = 0, 4 do
					local v = (t * 1.5 + i / 5) % 1
					kit:ring(ground:Lerp(top, v), 0.6 * R * (1 - v) + 0.1, 0.03 * R, C.ALIEN, 7, beam * (1 - v))
				end
			end
			local u = seg(t, HIT3 - 0.05, HIT3 + 0.5)
			if u ~= nil then -- it fires
				local thin = (1 - u) ^ 2
				kit:beam(top, f.T, 0.3 * R * thin, C.ALIEN, 10, thin)
				kit:bolt(top, f.TC, C.ALIEN, 0.04 * R, 0.08, nil, math.floor(t * 30), nil, thin)
			end
			u = seg(t, HIT3, HIT3 + 0.8)
			if u ~= nil then
				hit(f, u, C.ALIEN, 1.6, 195)
				kit:orb(f.TC, (0.3 + 1.0 * ease(u)) * H, C.ALIEN, 5, 0.6 * (1 - u), false)
				kit:shock(f.T + UP * 0.08, (0.2 + 1.6 * ease(u)) * H, 0.04 * H, C.ALIEN, 1 - u)
			end
		end,

		-- Comet Dash (the Comet Meerkat's ★): it dashes in with a comet's tail behind it, and fangs of starlight close
		-- on the foe with its bite
		["creature_meerkat_star_forge@cometdash"] = function(f)
			local t, kit, H = f.t, f.kit, f.H
			local st = own(f)
			if t >= 0.3 and t < HIT1 + 0.1 then
				S.streak(f, st.trail, f.A.chest, 10, 0.12 * H, C.VIOLET, 5, 0.5)
				S.streak(f, st.high, f.A.chest, 7, 0.05 * H, C.STAR, 8, 0.8)
				kit:orb(f.A.nose, 0.07 * H, C.STAR, 9, 0.9, nil, 3)
			end
			local u = seg(t, HIT1 - 0.08, HIT1 + 0.25)
			if u ~= nil then -- the fangs: down from over it, and up out of the ground
				local foe = (f.TC - f.T).Y
				local shut = ease(math.min(1, u * 3))
				for _, j in { -1, 1 } do
					local x = f.fwd * j * 0.35 * foe
					local over = f.TC + x + UP * foe * (0.9 - 0.8 * shut)
					kit:spike(over + UP * 0.9 * foe, over, 0.22 * foe, C.STAR, 8, 1 - u * u)
					kit:spike(f.T + x, f.T + x + UP * foe * (0.3 + 0.6 * shut), 0.22 * foe, C.STAR, 8, 1 - u * u)
				end
			end
			u = seg(t, HIT1, HIT1 + 0.6)
			if u ~= nil then
				hit(f, u, C.STAR, 1, 197)
			end
		end,

		-- Shooting Star (the Comet Meerkat's ★★★): it points at the sky, springs up and becomes the comet: a head of
		-- starlight round it, its tail streaming the way it came; it falls on the foes, stars thrown up out of the
		-- crater, and small ones rain after it
		["creature_meerkat_star_forge@shootingstar"] = function(f)
			local t, kit, H = f.t, f.kit, f.H
			local st = own(f)
			local body = (f.A.nose + f.A.tail) / 2 -- its middle, curled or not
			local point = env(t, 0.3, 0.45, 0.95, 1.1)
			if point > 0 then
				kit:beam(f.A.paw_r, f.A.paw_r + UP * 0.9 * f.sky, 0.012 * H, C.STAR, 7, point)
			end
			kit:aura(C.STAR, 0.2 * env(t, 0.9, 1.4, HIT3, HIT3 + 0.3))
			local burn = env(t, 1.4, 1.7, HIT3, HIT3 + 0.12)
			if burn > 0 then -- the comet
				local was: Vector3 = st.was or body
				local back = if (was - body).Magnitude > 1e-3 then (was - body).Unit else -UP
				local way: Vector3 = (if st.way then (st.way :: Vector3):Lerp(back, 0.3) else back)
				st.way = if way.Magnitude > 1e-3 then way.Unit else back
				kit:orb(body, 0.45 * H * burn, C.STAR, 8, 0.8 * burn, nil, 4 * burn)
				kit:spike(body, body + st.way * 2.2 * H * burn, 0.4 * H, C.VIOLET, 4, 0.5 * burn)
				kit:spike(body, body + st.way * 1.5 * H * burn, 0.25 * H, C.STAR, 6, 0.7 * burn)
				for i = 0, 5 do
					local jitter = f.V(math.sin(i * 3 + t * 20), 0, math.cos(i * 2 + t * 17)) * 0.2 * H
					kit:spark(body + st.way * (0.5 + 0.3 * i) * H + jitter, 0.04 * H, C.WHITE, 9, burn * (1 - i / 6))
				end
			end
			st.was = body
			local u = seg(t, 2.72, 3.0)
			if u ~= nil then -- at the top of its rise
				kit:star(body, 1.2 * H * (0.5 + 0.5 * ease(u)), C.STAR, 1 - u)
			end
			u = seg(t, HIT3, HIT3 + 0.9)
			if u ~= nil then
				hit(f, u, C.STAR, 1.8, 199)
				kit:disc(f.T, 0.8 * H, C.DARK, 0, 0.7 * (1 - u), nil, 0.06)
				for i = 0, 9 do -- stars thrown up out of the crater
					local a = i / 10 * TAU
					local out = f.V(math.cos(a), math.sin(a), 0) * (0.2 + 1.0 * ease(u)) * H
					kit:diamond(
						f.T + out + UP * 0.6 * H * math.sin(math.pi * u),
						0.05 * H,
						0.14 * H,
						C.STAR,
						8,
						1 - u,
						t * 8 + i
					)
				end
			end
			for i = 0, 4 do -- the small ones after it
				local go = 3.7 + 0.16 * i
				local v = seg(t, go, go + 0.22)
				local to = f.T + f.V(math.cos(i * 2.3), math.sin(i * 2.3), 0) * 0.7 * H
				if v ~= nil then
					local from = to + UP * 1.6 * H - f.fwd * 0.7 * H
					local p = from:Lerp(to, v * v)
					kit:orb(p, 0.08 * H, C.STAR, 9, 1, nil, 2)
					kit:spike(p, p + (from - to).Unit * 0.5 * H, 0.07 * H, C.VIOLET, 5, 0.6)
				end
				local w = seg(t, go + 0.22, go + 0.55)
				if w ~= nil then
					kit:shock(to + UP * 0.08, (0.05 + 0.25 * ease(w)) * H, 0.02 * H, C.STAR, 1 - w)
					kit:spark(to + UP * 0.1 * H, 0.05 * H, C.WHITE, 9, 1 - w)
				end
			end
		end,
	}
	-- (the Frill Meerkat's three are the Meerkat's own, and so are their effects)
	spells.creature_meerkat_dino_forge = spells.meerkat
	for _, name in { "quickclaw", "burrow" } do
		spells[`creature_meerkat_dino_forge@{name}`] = spells[`creature_meerkat_forge@{name}`]
	end
	return spells
end
