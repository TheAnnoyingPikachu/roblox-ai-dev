--!strict
-- The flamingos' spells (magic.py's flamingo and its variants). Drawn afresh each frame: see Spells.
return function(S: any)
	local C, Z, ease, seg, env, bez = S.C, S.Z, S.ease, S.seg, S.env, S.bez
	local TAU = S.TAU

	-- a ghost flamingo diving, wings spread
	local FIREBIRD = {
		leg_bl = { 0, 0, 80 },
		leg_br = { 0, 0, -80 },
		body = { -20, 0, 0, 0, 0.2, 0 },
		head = { -10 },
		leg_fl = { -30 },
		leg_fr = { -30 },
		tail = { -10 },
	}

	-- mathutils' normalized(): a zero vector stays zero
	local function unit(v: Vector3): Vector3
		return if v.Magnitude > 1e-6 then v.Unit else v
	end

	-- the staged power attacks' (STATION-272): their books' hits, which the server times its hits by
	local QUILLS, REBIRTH = 19 / 24, 82 / 24
	local UP = Vector3.yAxis
	-- STATION-279's (the Flamingo, the King Flamingo, the Thunderbird Flamingo): every ★ and ★★★ book hits on these
	local HIT1, HIT3 = QUILLS, REBIRTH
	local own, hit = S.own, S.hit
	local HUES = { C.TURQ, C.GOLD, C.SEA } -- the eyes of the King's fan
	local THUNDERHEAD = Color3.new(0.32, 0.32, 0.48)
	-- `n` feathers thrown out from `p` as far as `reach`, turning, and sinking as they fade
	local function feathers(f: any, p: Vector3, u: number, n: number, reach: number, seed: number, colour: Color3)
		for i = 1, n do
			local a = ((i * 0.618 + seed * 0.37) % 1) * TAU
			local r = (0.5 + 0.5 * ((i * 0.37 + seed) % 1)) * reach * ease(math.min(1, u * 2.5))
			local q = p + f.V(0.5 * math.cos(a), math.cos(1.7 * a), math.sin(a)) * r - UP * 0.5 * reach * u * u
			local axis = f.V(math.sin(a), 0.3, math.cos(a)).Unit
			f.kit:diamond(
				q,
				0.035 * reach,
				0.14 * reach,
				if i % 3 == 0 then C.WHITE else colour,
				6,
				1 - u,
				4 * u + i,
				axis
			)
		end
	end
	-- a crown of light at `p`: a band of radius `R`, five points on it and a jewel on each
	local function crown(f: any, p: Vector3, R: number, alpha: number)
		f.kit:ring(p, R, 0.1 * R, C.GOLD, 8, alpha, UP)
		for i = 0, 4 do
			local a = i / 5 * TAU
			local b = p + f.V(math.cos(a), math.sin(a), 0) * R
			f.kit:spike(b, b + UP * 0.75 * R, 0.17 * R, C.GOLD, 8, alpha)
			f.kit:orb(b + UP * 0.8 * R, 0.1 * R, HUES[i % 3 + 1], 8, alpha)
		end
	end
	-- a call: three rings rolling up off its beak, the first from `t0` to `t1`
	local function call(f: any, t0: number, t1: number, colour: Color3)
		for i = 0, 2 do
			local u = seg(f.t, t0 + 0.15 * i, t1 + 0.15 * i)
			if u ~= nil then
				local k = f.k
				f.kit:ring(f.A.nose + UP * (0.3 + 2.5 * u) * k, (0.3 + 1.8 * u) * k, 0.08 * k, colour, 8, 1 - u, UP)
			end
		end
	end
	local staged: { [any]: any } = setmetatable({}, { __mode = "k" }) -- each cast's own: where it began, its trail
	-- its wings of fire: a fan of flames `s` studs long from each wing, back and up, in the plane the side shot sees
	local function wings(f: any, s: number, alpha: number, outer: Color3?, inner: Color3?, at: Vector3?)
		if alpha <= 0 then
			return
		end
		for side = -1, 1, 2 do
			local base = at or (if side < 0 then f.A.wing_l else f.A.wing_r)
			for i = 0, 4 do
				local a = math.rad(25 + 22 * i)
				local d = f.V(0.25 * side, math.cos(a), math.sin(a)).Unit
				local len = (0.9 + 0.2 * math.sin(f.t * 13 + i * 1.7 + side)) * (1.1 - 0.12 * math.abs(i - 2)) * s
				f.kit:spike(base, base + d * len, 0.12 * s, outer or C.FIRE, 7, alpha)
				f.kit:spike(base, base + d * len * 0.7, 0.05 * s, inner or C.YELLOW, 8, alpha)
			end
		end
	end

	-- the Frost Phoenix Flamingo's (STATION-278): its books' hits, when the crescent leaves its foot, and when the
	-- ice on the foes breaks
	local CRESCENT, ZERO, KICK, BREAK = 19 / 24, 82 / 24, 0.68, 4.15
	local ICE = Color3.new(0.8, 0.96, 1)
	-- ice at `p`: a tall spike and `n` round it leaning out, `g` of the way grown to `h` high
	local function ice(f: any, p: Vector3, h: number, n: number, g: number, alpha: number)
		if g <= 0 or alpha <= 0 then
			return
		end
		f.kit:spike(p, p + UP * h * g, 0.16 * h, C.FROST, 3, alpha)
		f.kit:spike(p, p + UP * h * g * 0.7, 0.07 * h, ICE, 6, alpha)
		for i = 0, n - 1 do
			local a = i / n * TAU + 0.4
			local d = f.V(math.cos(a), math.sin(a), 0)
			local len = (0.45 + 0.3 * ((i * 0.37) % 1)) * h * g
			local tip = p + d * (0.1 * h + 0.45 * len) + UP * len
			f.kit:spike(p + d * 0.1 * h, tip, 0.11 * h, if i % 2 == 0 then C.FROST else ICE, 3, alpha)
		end
	end

	-- The flamingos' regular attacks (two looks each, to pick between): the blow lands STRIKE seconds into the attack
	-- clip and all is over by DONE; sized by how well it was pressed (`f.power`)
	local STRIKE, DONE = 0.44, 0.9
	local BONE = Color3.new(0.93, 0.88, 0.74)
	-- what their blows share: a star, a ring rolling `R` out along the ground, a light
	local function blow(f: any, u: number, colour: Color3, R: number)
		local s = f.k * f.power
		f.kit:star(f.TC, 1.2 * R * s * (0.6 + 0.4 * ease(math.min(1, u * 4))), colour, (1 - u) ^ 1.5)
		f.kit:shock(f.T + UP * 0.08, (0.6 + R * ease(u)) * s, 0.1 * s, colour, 1 - u)
		f.kit:light(f.TC, colour, 10 * f.power * (1 - u))
	end

	local spells = {
		-- Feather Darts: spreads its wings as glowing pink feathers form along them, then sweeps them forward and fires
		-- the feathers in a volley
		flamingo = function(f)
			local k, t = f.k, f.t
			for i = 0, 7 do
				local wing = if i % 2 == 0 then "wing_l" else "wing_r"
				local side = if i % 2 == 0 then 1 else -1
				local j = i // 2
				local show = env(t, 0.25 + j * 0.06, 0.4 + j * 0.06, 2, 3)
				local t0 = 0.72 + j * 0.03
				local held = f.A[wing] + f.V(side * -0.3 * j, 0.2 * j, 0.3 * j) * k
				if t < t0 and show > 0 then
					f.kit:spike(held, held + f.V(0, -1.1, 0.2) * k, 0.18 * k, C.PINK, 7, show)
				end
				local u = seg(t, t0, t0 + 0.18)
				if u ~= nil then
					local ctrl = (held + f.TC) / 2 + Z(1.5 * k)
					local p = bez(held, ctrl, f.TC + f.V(side * 0.3 * j, 0, 0.4 * j - 0.6) * k, u)
					local q = bez(held, ctrl, f.TC, math.min(1, u + 0.05))
					f.kit:spike(p - unit(q - p) * 0.9 * k, p + unit(q - p) * 0.4 * k, 0.17 * k, C.PINK, 8, 1)
					local pts = {}
					for m = 0, 4 do
						table.insert(pts, bez(held, ctrl, f.TC, math.max(0, u - m * 0.05)))
					end
					f.kit:trail(pts, 0.25 * k, C.PINK, 3, 0.5)
				end
				local h = seg(t, t0 + 0.18, t0 + 0.5)
				if h ~= nil then
					f.kit:spark(
						f.TC + f.V(side * 0.3 * j, -0.5, 0.4 * j - 0.6) * k,
						0.25 * k * (1 - h),
						C.WHITE,
						9,
						1 - h
					)
				end
			end
			S.impact(f, C.PINK, 3, 23)
		end,

		-- Royal Fan: raises its great fan; every eye spot lights up, then they all fire beams into the target and a crown
		-- of light forms over it
		creature_flamingo_peacock_forge = function(f)
			local k, t = f.k, f.t
			local tail = f.A.tail
			local behind = tail + f.V(0, 0.6, 1.2) * k
			local show = env(t, 0.2, 0.55, 0.95, 1.15)
			local hues = { C.TURQ, C.GOLD, C.SEA }
			local eyes = {}
			for i = 0, 8 do -- eye spots glow in a fan behind it
				local a = math.pi * (0.15 + 0.7 * i / 8)
				local q = behind + (f.V(0.5, 0.85, 0) * math.cos(a) * 3.2 + f.V(0, 0.3, 0) + Z(math.sin(a) * 2.6)) * k
				table.insert(eyes, q)
				if show > 0 then
					f.kit:orb(q, 0.4 * k * show, hues[i % 3 + 1], 8, show)
				end
			end
			if show > 0 then
				f.kit:light(behind, C.TURQ, 4 * show)
			end
			for n, q in eyes do
				local i = n - 1
				local u = seg(t, 0.8 + i * 0.012, 1.15)
				if u ~= nil then
					local reach = ease(math.min(1, (t - 0.8 - i * 0.012) / 0.1))
					f.kit:beam(
						q,
						q:Lerp(f.TC, reach),
						0.08 * k,
						hues[i % 3 + 1],
						8,
						1 - ease(math.max(0, (t - 1.0) / 0.15)),
						false
					)
				end
			end
			local u = seg(t, S.IMPACT, 1.5)
			if u ~= nil then -- a crown of light over the target
				local p = f.TC + Z((2.2 + 0.8 * u) * k)
				f.kit:ring(p, 1.2 * k, 0.12 * k, C.GOLD, 8, 1 - u)
				for i = 0, 4 do
					local a = i / 5 * TAU
					local b = p + f.V(math.cos(a), math.sin(a), 0) * 1.2 * k
					f.kit:spike(b, b + Z(0.9 * k), 0.2 * k, C.GOLD, 8, 1 - u)
				end
			end
			S.impact(f, C.TURQ, 3.5, 71)
		end,

		-- Firebird: wreathed in flames, it spreads its wings and sends a giant bird of fire diving onto the target, which
		-- bursts in a ring of fire
		creature_flamingo_phoenix_forge = function(f)
			local k, t = f.k, f.t
			f.kit:aura(C.FIRE, 0.3 * env(t, 0.2, 0.5, 0.75, 0.9), 7)
			for i = 0, 4 do -- flames licking up round it
				local v = (t * 2 + i / 5) % 1
				local a = i / 5 * TAU
				local p = f.mid + f.V(math.cos(a) * 0.4 * f.L, math.sin(a) * 0.3 * f.L, -0.3 * f.H + v * 0.9 * f.H)
				f.kit:spike(p, p + Z(1.2 * k), 0.3 * k * (1 - v), C.FIRE, 7, env(t, 0.2, 0.4, 0.8, 0.9) * (1 - v))
			end
			local u = seg(t, 0.5, 1.05)
			if u ~= nil then
				local start = f.V(0, 0, 0.5 * f.H)
				local finish = (f.T - f.mid) + f.V(0, 0.2 * f.L, 0.25 * f.H)
				local ctrl = (start + finish) / 2 + Z(0.8 * f.H)
				local w = ease(seg(t, 0.5, S.IMPACT) or 1)
				local p = bez(start, ctrl, finish, w)
				local fade = env(t, 0.5, 0.6, S.IMPACT, 1.05)
				f.kit:ghost("firebird", FIREBIRD, p, C.FIRE, 3, 0.45 * fade, 1.4)
				f.kit:light(f.mid + p, C.FIRE, 6 * fade)
				local pts = {}
				for i = 0, 7 do
					table.insert(pts, f.mid + bez(start, ctrl, finish, math.max(0, w - i * 0.05)))
				end
				f.kit:trail(pts, 1.5 * k, C.EMBER, 5, 0.5 * fade)
			end
			u = seg(t, S.IMPACT, 1.5)
			if u ~= nil then
				f.kit:orb(f.TC, (1 + 3 * ease(u)) * k, C.FIRE, 6, 0.7 * (1 - u), false)
				f.kit:ring(f.T + Z(0.1), (1 + 3.5 * u) * k, 0.3 * k, C.FIRE, 7, 1 - u)
				f.kit:burst(f.TC, u, 20, 4 * k, C.EMBER, 73, 0.15 * k, 0.8)
			end
			S.impact(f, C.FIRE, 3, 75, false)
		end,

		-- Storm Stomp: drives its foot down; lightning runs along the ground to the target and strikes up through it
		creature_flamingo_thunderbird_forge = function(f)
			local k, t = f.k, f.t
			local foot = S.ground(f, f.mid)
			local u = seg(t, 0.84, 1.3)
			if u ~= nil then
				local reach = ease(math.min(1, u * 6))
				local a = 1 - ease(math.max(0, (u - 0.5) / 0.5))
				for j = -1, 1 do
					local to = foot:Lerp(f.T, reach) + f.V(j * 0.8 * (1 - reach), 0, 0) * k
					local colour = if j == 0 then C.YELLOW else C.ELEC
					f.kit:bolt(
						foot + Z(0.15 * k),
						to + Z(0.15 * k),
						colour,
						0.12 * k,
						0.6 * k,
						8,
						3 + j + math.floor(t * 30),
						8,
						a,
						1
					)
				end
				f.kit:ring(foot + Z(0.1 * k), (0.5 + 3 * ease(u)) * k, 0.1 * k, C.ELEC, 6, a)
			end
			u = seg(t, S.IMPACT, 1.4)
			if u ~= nil then
				f.kit:bolt(f.T, f.T + Z(5 * k), C.YELLOW, 0.2 * k, 0.8 * k, 6, 1 + math.floor(t * 30), 9, 1 - u, 2)
			end
			S.impact(f, C.ELEC, 4, 119)
		end,

		-- Frozen Pyre: ice flames climb round the target like a pyre, freeze solid, then shatter
		creature_flamingo_frost_forge = function(f)
			local k, t = f.k, f.t
			local u = seg(t, 0.55, 1.2)
			if u ~= nil then
				local climb = ease(math.min(1, (t - 0.55) / (S.IMPACT - 0.55)))
				local frozen = t >= S.IMPACT
				for i = 0, 7 do
					local a = i / 8 * TAU
					local d = f.V(math.cos(a), math.sin(a), 0)
					local flick = if frozen then 0 else 0.25 * math.sin(t * 22 + i * 1.7)
					local h = (1.5 + 3.2 * climb * (0.7 + 0.15 * (i % 3)) + flick) * k
					local b = f.T + d * 1.7 * k
					if frozen then
						f.kit:spike(b, b + Z(h) - d * 0.5 * k, 0.5 * k, C.WHITE, 2, 0.9)
					else
						f.kit:spike(b, b + Z(h) - d * 0.5 * k * climb, 0.5 * k, C.FROST, 7, 0.75)
					end
				end
				if frozen then
					f.kit:orb(f.TC, 2.0 * k, C.FROST, 3, 0.45, false)
				end
			end
			u = seg(t, 1.2, 1.55)
			if u ~= nil then
				for i = 0, 9 do
					local a = i / 10 * TAU
					local q = f.TC
						+ f.V(math.cos(a), math.sin(a), 0) * (1.2 + 3.5 * u) * k
						+ Z((i % 3) * 0.9 * k + 2 * k * u - 3 * k * u * u)
					f.kit:diamond(q, 0.3 * k, 0.8 * k, C.FROST, 7, 1 - u, t * 9 + i)
				end
			end
			S.impact(f, C.FROST, 3.5, 121)
		end,

		-- Flame Quills (STATION-272: the Phoenix Flamingo's ★, performed by its model): its wings take fire as it
		-- coils; as it throws its neck forward a fan of seven burning quills leaves its shoulders and arcs onto the foe,
		-- each landing in a flash of fire; it cries
		["creature_flamingo_phoenix_forge@quills"] = function(f)
			local k, t, kit = f.k, f.t, f.kit
			wings(f, 0.55 * f.H, 0.6 * env(t, 0.12, 0.42, 1.0, 1.4))
			for i = 0, 6 do -- thrown from alternating shoulders, landing round the hit one after another
				local land = QUILLS - 0.04 + 0.016 * i
				local from = if i % 2 == 0 then f.A.wing_l else f.A.wing_r
				local to = f.TC + f.V(0, (i - 3) * 0.06 * f.L, (i % 3 - 1) * 0.15 * f.H)
				local u = seg(t, 0.55 + 0.02 * i, land)
				if u ~= nil then
					local ctrl = (from + to) / 2 + UP * (0.5 + 0.1 * i) * f.H
					local p, q = bez(from, ctrl, to, u), bez(from, ctrl, to, math.max(0, u - 0.12))
					kit:spike(q, p, 0.18 * k, C.FIRE, 7, 0.9)
					kit:orb(p, 0.35 * k, C.YELLOW, 8, 0.8, false)
					kit:trail({ bez(from, ctrl, to, math.max(0, u - 0.3)), q, p }, 0.3 * k, C.EMBER, 5, 0.5)
				end
				local h = seg(t, land, land + 0.35)
				if h ~= nil then
					kit:orb(to, (0.4 + 1.2 * ease(h)) * k, C.FIRE, 6, 0.8 * (1 - h), false)
					kit:burst(to, h, 5, 1.5 * k, C.EMBER, 80 + i, 0.1 * k, 0.8)
				end
			end
			local u = seg(t, QUILLS, QUILLS + 0.6)
			if u ~= nil then
				kit:shock(f.T + UP * 0.08, (0.6 + 3.5 * ease(u)) * k, 0.1 * k, C.FIRE, 1 - u)
				kit:light(f.TC, C.FIRE, 8 * (1 - u))
			end
			u = seg(t, 1.05, 1.6)
			if u ~= nil then -- the cry: a ring of flame off its head
				kit:ring(f.A.crown, (0.4 + 2.5 * ease(u)) * k, 0.1 * k, C.FIRE, 7, 1 - u, f.fwd)
			end
		end,

		-- Rebirth (STATION-272: the Phoenix Flamingo's ★★★, performed by its model): flames lick up round it as it cries;
		-- it bursts into flame and rises wrapped in a great bird of fire, dives head first on the foes, which erupt in a
		-- pillar and a ring of fire; it cries with its wings of fire
		["creature_flamingo_phoenix_forge@rebirth"] = function(f)
			local k, t, kit, L, H = f.k, f.t, f.kit, f.L, f.H
			local st = staged[f]
			if st == nil then
				st = { home = S.ground(f, f.mid), from = f.A.back, trail = {} }
				staged[f] = st
			end
			local lick = env(t, 0.3, 0.6, 1.1, 1.3)
			if lick > 0 then -- flames licking up round it
				for i = 0, 5 do
					local v = (t * 2 + i / 6) % 1
					local a = i / 6 * TAU
					local p = st.home + f.V(math.cos(a) * 0.45 * L, math.sin(a) * 0.35 * L, v * 0.9 * H)
					kit:spike(p, p + UP * 1.2 * k, 0.3 * k * (1 - v), C.FIRE, 7, lick * (1 - v))
				end
			end
			local u = seg(t, 1.2, 1.8)
			if u ~= nil then -- it bursts into flame
				kit:star(f.A.back, 5 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.YELLOW, (1 - u) ^ 1.5)
				kit:ring(f.A.back, (0.5 + 3 * ease(u)) * k, 0.15 * k, C.FIRE, 7, 1 - u, f.right)
				kit:shock(st.home + UP * 0.08, (0.6 + 5 * ease(u)) * k, 0.12 * k, C.FIRE, 1 - u)
				kit:burst(f.A.back, u, 16, 5 * k, C.FIRE, 151, 0.2 * k, 0.5)
			end
			local g = env(t, 1.15, 1.4, REBIRTH - 0.02, REBIRTH + 0.05)
			if g > 0 then -- the great bird of fire round it as it flies and dives, a stream of embers behind
				local grow = 1.25 + 0.4 * ease(math.clamp((t - 1.4) / 1.2, 0, 1))
				kit:ghost("rebirth", FIREBIRD, f.A.back - st.from, C.FIRE, 3, 0.4 * g, grow)
				table.insert(st.trail, f.A.back)
				if #st.trail > 10 then
					table.remove(st.trail, 1)
				end
				if #st.trail >= 2 then
					kit:trail(st.trail, 1.2 * k, C.EMBER, 5, 0.5 * g)
				end
				kit:light(f.A.back, C.FIRE, 6 * g)
			end
			kit:aura(C.FIRE, 0.2 * env(t, 1.2, 1.4, 4.4, 5.2)) -- (stronger hides its own feathers)
			u = seg(t, REBIRTH, REBIRTH + 0.8)
			if u ~= nil then
				kit:star(f.TC, 7 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.YELLOW, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.8 + 3 * L / k * ease(u)) * k, 0.14 * k, C.FIRE, 1 - u)
				kit:burst(f.TC, u, 24, 6 * k, C.EMBER, 173, 0.2 * k, 0.8)
			end
			local p = env(t, REBIRTH, REBIRTH + 0.15, 4.2, 4.9)
			if p > 0 then -- a pillar of flame out of a pool of fire
				local h = 2.4 * H * p * (1 + 0.06 * math.sin(t * 21))
				kit:spike(f.T, f.T + UP * h, 0.14 * L * p, C.FIRE, 6, 0.6)
				kit:spike(f.T, f.T + UP * h * 0.85, 0.06 * L * p, C.YELLOW, 8, 0.8)
				kit:disc(f.T, 0.9 * L * p, C.FIRE, 4, 0.8 * p)
				kit:light(f.TC, C.FIRE, 10 * p)
			end
			for j = 0, 7 do -- the ring of fire (but not between it and the camera)
				local up = ease(math.clamp((t - REBIRTH - 0.03 * j) / 0.2, 0, 1))
					* (1 - ease(math.clamp((t - 4.4 - 0.05 * j) / 0.5, 0, 1)))
				local base = f.T + f.V(math.cos(j / 8 * TAU), math.sin(j / 8 * TAU), 0) * 0.9 * L
				if up > 0 and not S.near(base, f.T) then
					local h = (0.9 + 0.4 * ((j * 0.618) % 1)) * H * up * (1 + 0.1 * math.sin(t * 19 + j))
					kit:spike(base, base + UP * h, 0.06 * L, C.FIRE, 6, 0.6)
				end
			end
			wings(f, 0.8 * H, 0.7 * env(t, 4.2, 4.6, 4.95, 5.3)) -- as it cries
		end,

		-- Frost Crescent (STATION-278: the Frost Phoenix Flamingo's ★, performed by its model; it stays on its spot):
		-- snow winds up round its pirouette and frost spreads under its foot; its kick throws a crescent of ice, a line
		-- of frost on the ground under it; the foe is frozen where it stands, and the ice breaks
		["creature_flamingo_frost_forge@crescent"] = function(f)
			local k, t, kit, L, H = f.k, f.t, f.kit, f.L, f.H
			local st = staged[f]
			if st == nil then
				st = { foot = S.ground(f, f.mid) }
				staged[f] = st
			end
			local foot: Vector3 = st.foot
			local spin = env(t, 0.2, 0.44, KICK, KICK + 0.12)
			if spin > 0 then
				kit:vortex(foot, 0.45 * L, 0.9 * H, C.FROST, t, 6, 5, 0.5 * spin, 2, 0.05 * k)
				kit:ring(foot + UP * 0.1, 0.5 * L * spin, 0.07 * k, ICE, 6, 0.8 * spin)
				kit:disc(foot + UP * 0.05, 0.5 * L * spin, C.FROST, 2, 0.3 * spin)
			end
			if st.from == nil and t >= KICK then
				st.from = f.mid + f.fwd * 0.45 * L
			end
			local from: Vector3? = st.from
			local u = seg(t, KICK, CRESCENT)
			if u ~= nil and from then
				local way = (f.TC - from).Unit
				local p = from:Lerp(f.TC, u)
				local R = (0.3 + 0.2 * u) * H
				kit:crescent(p, R, 0.14 * R, C.FROST, f.right, way, 8, 0.95)
				kit:crescent(p - way * 0.15 * R, 0.8 * R, 0.08 * R, C.WHITE, f.right, way, 9, 0.9)
				kit:tube({ S.ground(f, from) + UP * 0.08, S.ground(f, p) + UP * 0.08 }, 0.1 * k, ICE, 5, 0.7)
				for i = 0, 4 do
					local q = from:Lerp(f.TC, math.max(0, u - 0.08 * i)) + UP * math.sin(i * 2.3 + t * 20) * 0.3 * R
					kit:spark(q, 0.12 * k, C.WHITE, 8, 1 - i / 5)
				end
			end
			u = seg(t, CRESCENT, CRESCENT + 0.6)
			if u ~= nil then
				kit:star(f.TC, 4 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.FROST, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.6 + 4 * ease(u)) * k, 0.1 * k, ICE, 1 - u)
				kit:burst(f.TC, u, 14, 4.5 * k, C.WHITE, 191, 0.15 * k, 0.8)
				kit:light(f.TC, C.FROST, 9 * (1 - u))
			end
			if t >= CRESCENT and t < 1.3 then -- frozen
				ice(f, f.T, 2.3 * (f.TC - f.T).Y, 5, ease(math.min(1, (t - CRESCENT) / 0.12)), 0.75)
			end
			u = seg(t, 1.3, 1.9)
			if u ~= nil then -- and the ice breaks
				kit:burst(f.TC, u, 16, 5 * k, ICE, 193, 0.16 * k, 0.6)
				kit:shock(f.T + UP * 0.08, (0.5 + 3 * ease(u)) * k, 0.08 * k, C.WHITE, 1 - u)
				for i = 0, 6 do
					local a = i / 7 * TAU
					local q = f.TC
						+ f.V(math.cos(a), math.sin(a), 0) * (0.5 + 2.6 * u) * k
						+ UP * (2.4 * u - 3.4 * u * u) * k
					kit:diamond(q, 0.16 * k, 0.55 * k, C.FROST, 6, 1 - u, t * 9 + i)
				end
			end
		end,

		-- Absolute Zero (STATION-278: the Frost Phoenix Flamingo's ★★★, performed by its model): the sweep of its beak
		-- lays frost round it, and wings of ice open as it rises. It flies at the foes low, snow off its tail and a wake
		-- of ice coming up under it; pulled up short before them it draws the cold to its beak, and lets it go as it
		-- lands: they stand in a glacier, which breaks, and snow comes down over them
		["creature_flamingo_frost_forge@zero"] = function(f)
			local k, t, kit, L, H = f.k, f.t, f.kit, f.L, f.H
			local st = staged[f]
			if st == nil then
				st = { home = S.ground(f, f.mid), trail = {}, wake = {}, last = 0 }
				staged[f] = st
			end
			local home: Vector3 = st.home
			local nose = f.A.nose
			local frost = env(t, 0.25, 0.8, 1.5, 2.2)
			if frost > 0 then
				kit:disc(home + UP * 0.05, 0.8 * L * frost, C.FROST, 2, 0.3 * frost)
				kit:ring(home + UP * 0.1, 0.8 * L * frost, 0.07 * k, ICE, 6, 0.8 * frost)
				if t < 1.0 then
					kit:spark(S.ground(f, nose) + UP * 0.15, 0.3 * k, C.WHITE, 9, frost)
				end
			end
			-- (this one's wing anchors are under it)
			wings(f, 0.6 * H, 0.6 * env(t, 0.95, 1.2, BREAK, BREAK + 0.3), C.FROST, C.WHITE, f.A.back)
			if t >= 1.5 and t < 3.0 then -- the flight
				S.streak(f, st.trail, f.A.tail, 9, 0.5 * k, C.WHITE, 6, 0.5)
				if t - st.last >= 0.1 then
					st.last = t
					table.insert(st.wake, { S.ground(f, f.A.back), t }) -- (f.mid: where it began)
				end
			end
			for i, w in st.wake do
				local g = ease(math.clamp((t - w[2] - 0.05) / 0.2, 0, 1))
					* (1 - ease(math.clamp((t - 4.5) / 0.4, 0, 1)))
				ice(f, w[1], (0.16 + 0.1 * ((i * 0.37) % 1)) * H, 2, g, 0.8)
			end
			local gather = env(t, 2.9, 3.2, ZERO, ZERO + 0.05)
			if gather > 0 then
				kit:orb(nose, 0.55 * k * gather, C.FROST, 9, gather, nil, 4 * gather)
				kit:converge(nose, 3 * k, C.WHITE, (t * 2.5) % 1)
			end
			local u = seg(t, ZERO, ZERO + 0.5)
			if u ~= nil then -- the cold goes out
				local thin = (1 - u) ^ 2
				kit:beam(nose, f.TC, 0.5 * k * thin, C.FROST, 8, 0.8 * thin)
				kit:beam(nose, f.TC, 0.2 * k * thin, C.WHITE, 10, thin)
				kit:star(f.TC, 6 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.WHITE, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, 0.8 * k + 1.1 * L * ease(u), 0.14 * k, ICE, 1 - u)
				kit:light(f.TC, C.FROST, 14 * (1 - u))
			end
			if t >= ZERO and t < BREAK then -- the glacier
				local g = ease(math.min(1, (t - ZERO) / 0.22))
				ice(f, f.T, 1.05 * H, 7, g, 0.72)
				kit:disc(f.T + UP * 0.05, 0.55 * L * g, C.FROST, 2, 0.4)
				kit:cloud(f.T + UP * 0.1 * H, 0.35 * L, C.WHITE, 197, 0.25 * g, 1)
				for i = 0, 5 do
					local v = (t * 1.3 + i * 0.31) % 1
					local a = i * 2.4
					local q = f.T
						+ f.V(math.cos(a), math.sin(a), 0) * 0.25 * L
						+ UP * (0.2 + 0.7 * ((i * 0.37) % 1)) * H
					kit:spark(q, 0.14 * k * math.sin(v * math.pi), C.WHITE, 9, g)
				end
			end
			u = seg(t, BREAK, BREAK + 0.9)
			if u ~= nil then -- and it breaks
				kit:star(f.TC, 6 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.FROST, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, 0.6 * k + 0.9 * L * ease(u), 0.12 * k, C.WHITE, 1 - u)
				kit:ring(f.TC, (0.6 + 2.6 * ease(u)) * k, 0.12 * k, ICE, 8, 1 - u, f.fwd)
				kit:burst(f.TC, u, 22, 6 * k, ICE, 199, 0.18 * k, 0.6)
				for i = 0, 9 do
					local a = i / 10 * TAU + 0.3
					local out = f.V(math.cos(a), math.sin(a), 0) * (0.3 + ((i * 0.37) % 1)) * 0.7 * L * u
					local q = f.T + out + UP * (0.4 * H + 1.3 * H * u - 1.7 * H * u * u)
					kit:diamond(q, 0.045 * L, 0.14 * H, if i % 2 == 0 then C.FROST else ICE, 6, 1 - u, t * 7 + i)
				end
				kit:light(f.TC, C.WHITE, 12 * (1 - u))
			end
			local snow = env(t, ZERO, ZERO + 0.4, 4.6, 5.1)
			if snow > 0 then
				for i = 0, 11 do
					local v = (t * 0.5 + i * 0.29) % 1
					local out = f.V(math.cos(i * 2.4), math.sin(i * 2.4), 0) * 0.5 * L * (0.3 + 0.7 * ((i * 0.618) % 1))
					kit:spark(f.T + out + UP * (1 - v) * 1.3 * H, 0.09 * k, C.WHITE, 9, snow * (1 - v))
				end
			end
		end,

		-- Stilt Kick (the Flamingo's ★): it sprints in trailing pink, and its kick lands in a crescent of pink light and
		-- a puff of feathers
		["creature_flamingo_forge@stiltkick"] = function(f)
			local k, t, kit, H = f.k, f.t, f.kit, f.H
			local st = own(f)
			local go = env(t, 0.3, 0.4, HIT1, HIT1 + 0.15)
			if go > 0 then
				S.streak(f, st.trail, f.A.back, 8, 0.5 * k, C.PINK, 6, 0.6 * go)
			end
			local u = seg(t, HIT1 - 0.06, HIT1 + 0.35)
			if u ~= nil then -- the kick's arc, up through the foe
				local p, way = f.TC - f.fwd * 0.3 * H, (f.fwd + UP).Unit -- (from its foot: it stops short of them)
				kit:crescent(p, (0.3 + 0.25 * u) * H, 0.05 * H * (1 - u), C.PINK, f.right, way, 9, 1 - u)
				kit:crescent(p, (0.3 + 0.25 * u) * H, 0.02 * H * (1 - u), C.WHITE, f.right, way, 10, 1 - u)
			end
			u = seg(t, HIT1, HIT1 + 0.7)
			if u ~= nil then
				hit(f, u, C.PINK, 1, 201)
				feathers(f, f.TC, u, 10, 0.5 * H, 203, C.PINK)
			end
		end,

		-- Flamboyance (the Flamingo's ★★★): its call rolls up off its beak and a flock of pink flamingos answers, falling
		-- in behind it as it takes off; they fly as one and close up in the dive, each landing in a burst of feathers,
		-- which drift down over the foes as it bows
		["creature_flamingo_forge@flamboyance"] = function(f)
			local k, t, kit, H, L = f.k, f.t, f.kit, f.H, f.L
			local st = own(f)
			call(f, 0.6, 1.1, C.PINK)
			local join = ease(math.clamp((t - 1.3) / 0.6, 0, 1))
			if join > 0 and t < HIT3 then
				local now = f.model:GetPivot()
				local _, yaw = (now.Rotation * st.at.Rotation:Inverse()):ToOrientation()
				local spread = 1 - 0.6 * ease(math.clamp((t - 2.85) / (HIT3 - 2.85), 0, 1))
				for i = 1, 4 do -- a V behind it: two rows, a bird to each side
					local row, side = math.ceil(i / 2), if i % 2 == 0 then 1 else -1
					local off = f.right * 0.9 * L * row * side * spread
						- f.fwd * (0.9 * L * row * spread + 3 * L * (1 - join))
						+ UP * (0.15 * row * spread + 1.5 * (1 - join)) * H
					kit:ghost("flock" .. i, nil, now.Position - st.at.Position + off, C.PINK, 5, 0.55 * join, 1, yaw)
				end
			end
			if t >= 1.5 and t < HIT3 then
				S.streak(f, st.trail, f.A.back, 9, 0.5 * k, C.PINK, 6, 0.6)
			end
			-- (its own wings stay folded: wings of light carry it)
			wings(f, 0.55 * H, 0.8 * env(t, 1.5, 1.7, HIT3 - 0.05, HIT3 + 0.15), C.PINK, C.WHITE, f.A.back)
			local u = seg(t, HIT3, HIT3 + 0.8)
			if u ~= nil then
				hit(f, u, C.PINK, 1.6, 211)
				feathers(f, f.TC, u, 14, 0.9 * H, 213, C.PINK)
			end
			for i = 1, 4 do -- the flock landing round them, one after another
				local v = seg(t, HIT3 + 0.06 * i, HIT3 + 0.06 * i + 0.6)
				if v ~= nil then
					local a = i / 4 * TAU + 0.6
					local p = f.T + f.V(math.cos(a), math.sin(a), 0) * 0.8 * L + UP * 0.3 * H
					kit:star(p, 0.3 * H * (0.6 + 0.4 * ease(math.min(1, v * 4))), C.PINK, (1 - v) ^ 1.5)
					feathers(f, p, v, 5, 0.4 * H, 215 + i, C.ROSE)
				end
			end
			for i = 0, 9 do -- feathers drifting down over the foes
				local v = seg(t, 3.6 + 0.07 * i, 4.9 + 0.07 * i)
				if v ~= nil then
					local a = 2.4 * i
					local p = f.T
						+ f.V(math.cos(a), math.sin(a), 0) * (0.3 + 0.08 * i) * L
						+ UP * 1.6 * (1 - v) * H
						+ f.right * 0.3 * math.sin(6 * v + i)
					local axis = f.V(math.sin(a), 0.3, math.cos(a)).Unit
					local colour = if i % 3 == 0 then C.WHITE else C.PINK
					kit:diamond(p, 0.03 * H, 0.12 * H, colour, 6, math.min(1, 4 * (1 - v)), 3 * v + i, axis)
				end
			end
		end,

		-- Crown Strike (the King Flamingo's ★): it prances in, gold off its fan; a crown of light forms over the foe as
		-- it coils its neck back, and its beak drives the crown down onto it
		["creature_flamingo_peacock_forge@crownstrike"] = function(f)
			local k, t, H = f.k, f.t, f.H
			local st = own(f)
			local go = env(t, 0.3, 0.4, HIT1, HIT1 + 0.15)
			if go > 0 then
				S.streak(f, st.trail, f.A.tail, 8, 0.6 * k, C.GOLD, 6, 0.6 * go)
			end
			local form = seg(t, 0.45, HIT1)
			if form ~= nil then -- the crown: it forms high and falls with the beak
				local fall = ease(math.clamp((t - 0.68) / (HIT1 - 0.68), 0, 1))
				crown(f, f.TC + UP * (1.0 - 0.6 * fall * fall) * H, 0.22 * H, math.min(1, 3 * form))
			end
			local u = seg(t, HIT1, HIT1 + 0.6)
			if u ~= nil then
				hit(f, u, C.GOLD, 1, 221)
				crown(f, f.TC + UP * 0.4 * H, (0.22 + 0.2 * ease(u)) * H, (1 - u) ^ 2)
			end
		end,

		-- Coronation (the King Flamingo's ★★★): gold gathers as it bows, and as it rises a great fan of light opens
		-- behind it, an eye on every ray; a crown as wide as the foes forms high over them while it runs, and falls on
		-- them under its stomp in a pillar of gold; gold feathers fly at each step of its strut
		["creature_flamingo_peacock_forge@coronation"] = function(f)
			local k, t, kit, H, L = f.k, f.t, f.kit, f.H, f.L
			local st = own(f)
			local bow = seg(t, 0.2, 0.9)
			if bow ~= nil then
				kit:converge(f.A.back, 0.4 * H, C.GOLD, bow)
			end
			local show = env(t, 0.85, 1.15, 4.6, 5.0)
			if show > 0 then -- the fan (Royal Fan's, in the plane the side shot sees): nine rays from its tail
				local tail = f.A.tail
				for i = 0, 8 do
					local a = math.pi * (0.15 + 0.7 * i / 8)
					local d = f.V(0.5, 0.85, 0) * math.cos(a) + f.V(0, 0.25, 0) + UP * math.sin(a)
					local tip = tail + d * 0.95 * H * show
					kit:beam(tail, tip, 0.025 * H, C.GOLD, 7, 0.45 * show)
					kit:orb(tip, 0.07 * H * show, HUES[i % 3 + 1], 8, show)
				end
				kit:light(tail + UP * 0.5 * H, C.GOLD, 4 * show)
			end
			-- the crown over the foes: it grows while the King runs, and falls with the stomp
			local grow = ease(math.clamp((t - 1.45) / 1.3, 0, 1))
			local gone = seg(t, HIT3, HIT3 + 0.9)
			if grow > 0 and t < HIT3 + 0.9 then
				local fall = ease(math.clamp((t - HIT3 + 0.3) / 0.3, 0, 1))
				local at = f.T + UP * (0.9 * f.sky * (1 - fall) + 0.5 * H * fall)
				crown(f, at, 0.75 * L * grow * (1 + 0.6 * (gone or 0)), 1 - (gone or 0))
			end
			if t >= 1.45 and t < HIT3 then
				S.streak(f, st.trail, f.A.back, 9, 0.5 * k, C.GOLD, 6, 0.6)
			end
			local pillar = env(t, HIT3 - 0.05, HIT3 + 0.08, 3.9, 4.4)
			if pillar > 0 then
				kit:beam(f.T + UP * 1.3 * f.sky, f.T, 0.5 * L * pillar, C.GOLD, 8, 0.45 * pillar)
				kit:disc(f.T, 1.2 * L * pillar, C.GOLD, 4, 0.6 * pillar)
				kit:light(f.TC, C.GOLD, 12 * pillar)
			end
			local u = seg(t, HIT3, HIT3 + 0.8)
			if u ~= nil then
				hit(f, u, C.GOLD, 1.7, 231)
			end
			for i, at in { 4.15, 4.4, 4.65 } do -- its strut: gold feathers at each step
				u = seg(t, at, at + 0.5)
				if u ~= nil then
					feathers(f, S.ground(f, f.A.back) + UP * 0.2 * H, u, 6, 0.5 * H, 233 + i, C.GOLD)
				end
			end
		end,

		-- Thunder Call (the Thunderbird Flamingo's ★; it stays on its spot): a thundercloud gathers over the foe as it
		-- sinks; it throws its head up and calls, and the bolt comes down
		["creature_flamingo_thunderbird_forge@thundercall"] = function(f)
			local k, t, kit, H = f.k, f.t, f.kit, f.H
			local high = f.T + UP * 1.25 * f.sky
			local seed = math.floor(t * 30)
			local cloud = env(t, 0.1, 0.55, 1.1, 1.5)
			if cloud > 0 then
				for i = -1, 1 do
					local p = high + f.V(0, 0.35 * H * i, -0.1 * H * math.abs(i))
					kit:cloud(p, 0.35 * H * cloud, THUNDERHEAD, 240 + i, 0.9 * cloud, 1)
				end
				if (t * 14) % 1 < 0.3 and t < HIT1 then -- it flickers
					kit:light(high, C.ELEC, 4)
				end
			end
			call(f, 0.62, 1.0, C.YELLOW)
			local u = seg(t, HIT1 - 0.04, HIT1 + 0.35)
			if u ~= nil then
				kit:bolt(high, f.T, C.YELLOW, 0.2 * k, 0.08, 7, seed, 10, 1 - u, 2)
				kit:bolt(high, f.T, C.WHITE, 0.08 * k, 0.05, 7, seed + 1, 10, 1 - u)
				kit:light(f.TC, C.YELLOW, 14 * (1 - u))
			end
			u = seg(t, HIT1, HIT1 + 0.6)
			if u ~= nil then
				hit(f, u, C.ELEC, 1, 241)
			end
			for j = 0, 3 do -- sparks left running over the ground
				local v = seg(t, HIT1 + 0.1 + 0.1 * j, HIT1 + 0.5 + 0.1 * j)
				if v ~= nil then
					local from = f.T + UP * 0.15
					local d = f.V(math.cos(1.9 * j), math.sin(1.9 * j), 0)
					kit:bolt(from, from + d * (0.4 + 0.5 * v) * H, C.ELEC, 0.06 * k, 0.2, 5, seed + j, 8, 1 - v)
				end
			end
		end,

		-- Skybreaker (the Thunderbird Flamingo's ★★★): each stomp sends lightning out along the ground as a storm
		-- gathers over it; it springs up into the cloud, which flickers round it, and comes down on the foes with the
		-- bolt behind it; lightning runs out from where it lands, and sparks still crawl on it as it cries
		["creature_flamingo_thunderbird_forge@skybreaker"] = function(f)
			local k, t, kit, H, L = f.k, f.t, f.kit, f.H, f.L
			local st = own(f)
			local seed = math.floor(t * 30)
			local low = st.home + UP * 0.15
			for i, at in { 0.42, 0.86 } do -- the stomps
				local u = seg(t, at, at + 0.45)
				if u ~= nil then
					kit:shock(st.home + UP * 0.08, (0.4 + 2.5 * ease(u)) * k, 0.08 * k, C.ELEC, 1 - u)
					for j = 0, 3 do
						local a = j / 4 * TAU + i
						local d = f.V(math.cos(a), math.sin(a), 0)
						kit:bolt(
							low,
							low + d * (0.3 + 0.7 * ease(u)) * H,
							C.YELLOW,
							0.07 * k,
							0.2,
							6,
							seed + j,
							8,
							1 - u
						)
					end
				end
			end
			local top = st.home + UP * 2.3 * H -- the storm over home: over the top of its rise
			local storm = env(t, 0.3, 1.3, 3.0, HIT3 + 0.3)
			if storm > 0 then
				-- (behind where it flies, as the camera sees it: round it, the cloud hides it)
				st.far = st.far or (if S.near(st.home + f.right * H, st.home) then -1 else 1)
				for i = -2, 2 do
					local p = top + f.V(0, 0.5 * H * i, -0.12 * H * math.abs(i)) + f.right * 0.7 * H * st.far
					kit:cloud(p, 0.5 * H * storm, THUNDERHEAD, 250 + i, 0.9 * storm, 1)
				end
				if (t * 11) % 1 < 0.35 then -- lightning inside it
					local across = f.V(0, 0.8 * H, 0)
					kit:bolt(top - across, top + across, C.ELEC, 0.06 * k, 0.12, 6, seed, 8, 0.8 * storm)
					kit:light(top, C.ELEC, 5 * storm)
				end
			end
			kit:aura(C.ELEC, 0.25 * env(t, 1.5, 2.2, 4.3, 4.9))
			if t >= 1.5 and t < HIT3 then
				S.streak(f, st.trail, f.A.back, 9, 0.5 * k, C.YELLOW, 7, 0.7)
			end
			wings(f, 0.6 * H, 0.8 * env(t, 1.5, 1.7, HIT3 - 0.05, HIT3 + 0.15), C.ELEC, C.YELLOW, f.A.back)
			if t >= 2.9 and t < HIT3 + 0.35 then -- the dive: the bolt from the cloud, behind it and then on the foes
				local a = if t < HIT3 then 1 else 1 - (t - HIT3) / 0.35
				-- (once it has landed the bolt comes straight down: from the cloud it would cross the close shot)
				local from = if t < HIT3 then top else f.T + UP * 1.3 * f.sky
				local to = if t < HIT3 then f.A.back else f.T
				kit:bolt(from, to, C.YELLOW, 0.18 * k, 0.07, 9, seed, 10, a, 1)
				kit:bolt(from, to, C.WHITE, 0.08 * k, 0.05, 9, seed + 1, 10, a)
				kit:light(to, C.YELLOW, 12 * a)
			end
			local u = seg(t, HIT3, HIT3 + 0.8)
			if u ~= nil then
				hit(f, u, C.YELLOW, 1.8, 251)
				for j = 0, 5 do -- lightning running out along the ground
					local a = j / 6 * TAU + 0.3
					local from = f.T + UP * 0.15
					local d = f.V(math.cos(a), math.sin(a), 0)
					kit:bolt(
						from,
						from + d * (0.4 + 1.2 * ease(u)) * L,
						C.ELEC,
						0.1 * k,
						0.15,
						7,
						seed + j,
						9,
						1 - u,
						1
					)
				end
			end
			local crawl = env(t, HIT3, HIT3 + 0.2, 4.3, 4.7)
			if crawl > 0 and (t * 9) % 1 < 0.5 then -- sparks still crawling on it
				kit:bolt(f.A.back, f.A.crown, C.ELEC, 0.05 * k, 0.2, 6, seed, 8, 0.8 * crawl)
			end
			call(f, 4.6, 5.0, C.YELLOW)
		end,

		-- Stilt Scythe (the Flamingo's fx1): wings of pink light flare as it comes in; its kick throws three great
		-- crescents up through the foe, a pillar of pink stands where it lands and feathers fly
		["creature_flamingo_forge@fx1"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			wings(f, 2.4 * s, 0.7 * env(t, 0.05, 0.2, 0.3, 0.38), C.PINK, C.WHITE, f.A.back)
			local u = seg(t, STRIKE - 0.06, STRIKE + 0.36)
			if u ~= nil then
				local way = (f.fwd + UP).Unit
				local p = f.TC - f.fwd * 1.5 * s
				for i = 0, 2 do
					local R = (1.8 + 1.0 * i + 2.0 * ease(u)) * s
					local colour = if i == 1 then C.WHITE else C.PINK
					kit:crescent(p, R, 0.24 * s * (1 - u), colour, f.right, way, 9, 1 - u)
				end
			end
			u = seg(t, STRIKE, DONE)
			if u ~= nil then
				blow(f, u, C.PINK, 4)
				kit:beam(f.T, f.T + UP * 7 * s, 0.9 * s * (1 - u) ^ 2, C.PINK, 7, 0.6 * (1 - u))
				feathers(f, f.TC, u, 6, 4.5 * s, 301, C.PINK)
			end
		end,

		-- Feather Cyclone (the Flamingo's fx2): a whirlwind winds up round the foe with feathers circling in on it;
		-- on the blow it bursts wide, a ring rolls up off it and the feathers are thrown out
		["creature_flamingo_forge@fx2"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local spin = env(t, 0.06, 0.3, STRIKE, STRIKE + 0.3)
			if spin > 0 then
				local wide = 1 + 1.2 * ease(math.clamp((t - STRIKE) / 0.3, 0, 1))
				kit:vortex(f.T, 2.6 * s * wide, 6 * s, C.PINK, t, 3, 6, 0.7 * spin, 2, 0.14 * s)
			end
			local u = seg(t, 0.08, STRIKE)
			if u ~= nil then -- feathers circling in
				kit:ring(f.T + UP * 0.1, (4 - 2.5 * u) * s, 0.08 * s, C.ROSE, 6, u)
				for i = 0, 5 do
					local a = i / 6 * TAU + t * 14
					local d = f.V(math.cos(a), math.sin(a), 0)
					local q = f.T + d * (3.6 - 2.6 * u * u) * s + UP * (0.6 + 0.8 * i + 1.5 * u) * s
					local colour = if i % 3 == 0 then C.WHITE else C.PINK
					kit:diamond(q, 0.14 * s, 0.6 * s, colour, 6, math.min(1, 4 * u), a, (d + UP * 0.5).Unit)
				end
			end
			u = seg(t, STRIKE, DONE)
			if u ~= nil then
				blow(f, u, C.PINK, 3.5)
				kit:ring(f.TC + UP * 4 * s * ease(u), (1 + 3 * ease(u)) * s, 0.12 * s, C.ROSE, 7, 1 - u)
				feathers(f, f.TC + UP * s, u, 5, 5 * s, 311, C.PINK)
			end
		end,

		-- Blazing Talons (the Phoenix Flamingo's fx1): its wings take fire as it comes in; three talons of flame rake
		-- down through the foe from above, and a pillar of fire goes up under it in a ring of flames
		["creature_flamingo_phoenix_forge@fx1"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			kit:aura(C.FIRE, 0.3 * env(t, 0.05, 0.2, STRIKE, STRIKE + 0.15), 7)
			wings(f, 2.6 * s, 0.7 * env(t, 0.05, 0.22, STRIKE, STRIKE + 0.12), nil, nil, f.A.back)
			local u = seg(t, STRIKE - 0.08, STRIKE + 0.3)
			if u ~= nil then
				local shut = ease(math.min(1, u * 4))
				for j = -1, 1 do
					local from = f.TC + f.V(1.1 * j * s, 1.6 * s, 5 * s)
					local to = f.TC + f.V(0.6 * j * s, -1.4 * s, -1.2 * s)
					kit:spike(from, from:Lerp(to, shut), 0.5 * s, C.FIRE, 7, 1 - u)
					kit:spike(from, from:Lerp(to, 0.9 * shut), 0.22 * s, C.YELLOW, 9, 1 - u)
				end
			end
			u = seg(t, STRIKE, DONE)
			if u ~= nil then
				blow(f, u, C.FIRE, 4)
				local rise = ease(math.min(1, u * 5)) * (1 - u)
				kit:spike(f.T, f.T + UP * 8 * s * rise, 1.2 * s, C.FIRE, 6, 0.7)
				kit:spike(f.T, f.T + UP * 6.5 * s * rise, 0.55 * s, C.YELLOW, 8, 0.8)
				for i = 0, 5 do
					local a = i / 6 * TAU
					local b = f.T + f.V(math.cos(a), math.sin(a), 0) * 2.2 * s
					local h = (2 + 0.6 * (i % 3)) * s * rise * (1 + 0.1 * math.sin(t * 25 + i))
					kit:spike(b, b + UP * h, 0.4 * s, C.FIRE, 7, 0.8)
				end
				kit:burst(f.TC, u, 14, 5 * s, C.EMBER, 321, 0.14 * s, 0.9)
			end
		end,

		-- Sunfall (the Phoenix Flamingo's fx2): a small sun forms high over the foe, its rays turning, and falls on it;
		-- it goes off in a ball of fire, a ring of it standing up and tongues of flame running out along the ground
		["creature_flamingo_phoenix_forge@fx2"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local st = own(f)
			if t >= 0.06 and t < STRIKE then
				local high = f.TC + UP * 0.9 * f.sky - f.fwd * 2.5 * s
				local grow = ease(math.min(1, (t - 0.06) / 0.2))
				local fall = ease(math.clamp((t - 0.36) / (STRIKE - 0.36), 0, 1))
				local p = high:Lerp(f.TC, fall * fall)
				local r = 1.3 * s * grow
				kit:orb(p, r, C.FIRE, 8, 1, nil, 6)
				for i = 0, 7 do
					local a = t * 3 + i / 8 * TAU
					local d = f.V(0.3 * math.cos(a), math.cos(a), math.sin(a)).Unit
					kit:spike(p + d * r, p + d * r * (1.9 + 0.3 * (i % 2)), 0.2 * r, C.YELLOW, 8, grow)
				end
				if fall > 0 then
					S.streak(f, st.trail, p, 6, 1.1 * s, C.EMBER, 5, 0.6)
				end
			end
			local u = seg(t, STRIKE, DONE)
			if u ~= nil then
				blow(f, u, C.FIRE, 4.5)
				kit:orb(f.TC, (1 + 4 * ease(u)) * s, C.FIRE, 6, 0.7 * (1 - u), false)
				kit:orb(f.TC, (0.6 + 2 * ease(u)) * s, C.YELLOW, 8, (1 - u) ^ 2, false)
				kit:ring(f.TC, (1 + 4.5 * ease(u)) * s, 0.18 * s, C.YELLOW, 8, 1 - u, f.right)
				for i = 0, 7 do
					local a = i / 8 * TAU
					local d = f.V(math.cos(a), math.sin(a), 0)
					local b = f.T + d * (1 + 3 * ease(u)) * s
					kit:spike(b, b + (UP + d * 0.4) * 2.2 * s * (1 - u), 0.4 * s, C.FIRE, 7, 1 - u)
				end
				kit:burst(f.TC, u, 16, 6 * s, C.EMBER, 323, 0.15 * s, 0.8)
			end
		end,

		-- Jewel Rain (the King Flamingo's fx1): seven jewels in the colours of its fan form in an arch high over the
		-- foe, over a circle of gold on the ground, and fall on it one after another, each on a thread of gold
		["creature_flamingo_peacock_forge@fx1"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			kit:circle(f.T, 3.2 * s, C.GOLD, t * 2, 6, 0.8 * env(t, 0.06, 0.25, 0.36, STRIKE))
			for i = 0, 6 do
				local land = STRIKE - 0.03 + 0.025 * i
				local to = f.TC + f.fwd * (i - 3) * 0.4 * s
				local show = seg(t, 0.08 + 0.03 * i, land)
				if show ~= nil then
					local hang = f.TC + f.fwd * (i - 3) * s + UP * (5.5 - 0.25 * (i - 3) ^ 2) * s
					local drop = ease(math.clamp((t - land + 0.1) / 0.1, 0, 1))
					local p = hang:Lerp(to, drop * drop)
					kit:diamond(p, 0.38 * s, 1.5 * s, HUES[i % 3 + 1], 8, math.min(1, 5 * show), t * 6 + i)
					if drop > 0 then
						kit:beam(hang, p, 0.08 * s, C.GOLD, 7, 0.6)
					end
				end
				local h = seg(t, land, land + 0.3)
				if h ~= nil then
					kit:orb(to, (0.5 + 1.2 * ease(h)) * s, HUES[i % 3 + 1], 7, 1 - h, false)
				end
			end
			local u = seg(t, STRIKE, DONE)
			if u ~= nil then
				blow(f, u, C.GOLD, 4)
				kit:burst(f.TC, u, 12, 5 * s, C.TURQ, 331, 0.14 * s, 0.8)
			end
		end,

		-- Throne Fan (the King Flamingo's fx2): a great fan of gold rays opens up out of the ground round the foe, an
		-- eye on every ray, while a crown forms over it; the crown drops onto it and flies wide in a pillar of gold
		["creature_flamingo_peacock_forge@fx2"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local show = env(t, 0.08, 0.36, 0.6, DONE)
			if show > 0 then
				local base = f.T + UP * 0.2 * s
				for i = 0, 8 do
					local a = math.pi * (0.1 + 0.8 * i / 8)
					local d = (f.fwd + f.right * 0.35) * math.cos(a) + UP * math.sin(a)
					local tip = base + d * 6.5 * s * show
					kit:beam(base, tip, 0.1 * s, C.GOLD, 7, 0.6 * show)
					kit:orb(tip, 0.4 * s * show, HUES[i % 3 + 1], 8, show)
				end
			end
			local form = seg(t, 0.15, STRIKE)
			if form ~= nil then
				local drop = ease(math.clamp((t - 0.34) / (STRIKE - 0.34), 0, 1))
				crown(f, f.TC + UP * 4.5 * s * (1 - drop * drop), 1.6 * s, math.min(1, 3 * form))
			end
			local u = seg(t, STRIKE, DONE)
			if u ~= nil then
				blow(f, u, C.GOLD, 4)
				crown(f, f.TC, (1.6 + 2 * ease(u)) * s, (1 - u) ^ 2)
				kit:beam(f.T, f.T + UP * 1.2 * f.sky, s * (1 - u), C.GOLD, 8, 0.5 * (1 - u))
				kit:burst(f.TC, u, 12, 5 * s, C.GOLD, 333, 0.14 * s, 0.8)
			end
		end,

		-- Thunder Cage (the Thunderbird Flamingo's fx1): five spikes of lightning rise in a ring round the foe, sparks
		-- jumping from tip to tip; on the blow every tip fires into it, and lightning runs out along the ground
		["creature_flamingo_thunderbird_forge@fx1"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local seed = math.floor(t * 30)
			local up = env(t, 0.06, 0.25, STRIKE + 0.1, STRIKE + 0.3)
			local tips = {}
			for i = 0, 4 do
				local a = i / 5 * TAU + 0.3
				local b = f.T + f.V(math.cos(a), math.sin(a), 0) * 2.8 * s
				tips[i + 1] = b + UP * (0.2 + 4.5 * up) * s
				if up > 0 then
					kit:spike(b, tips[i + 1], 0.3 * s, C.YELLOW, 8, up)
				end
			end
			if up > 0 and t < STRIKE then
				kit:ring(f.T + UP * 0.1, 2.8 * s, 0.07 * s, C.ELEC, 6, up)
				for i = 1, 5 do
					if (seed + i) % 3 ~= 0 then -- they flicker
						kit:bolt(tips[i], tips[i % 5 + 1], C.ELEC, 0.06 * s, 0.12, 5, seed + i, 9, up)
					end
				end
			end
			local u = seg(t, STRIKE - 0.03, STRIKE + 0.3)
			if u ~= nil then
				for i = 1, 5 do
					local colour = if i % 2 == 0 then C.YELLOW else C.ELEC
					kit:bolt(tips[i], f.TC, colour, 0.12 * s, 0.14, 5, seed + i, 10, 1 - u)
				end
			end
			u = seg(t, STRIKE, DONE)
			if u ~= nil then
				blow(f, u, C.ELEC, 4)
				for j = 0, 2 do
					local from = f.T + UP * 0.15
					local d = f.V(math.cos(2.1 * j + 0.5), math.sin(2.1 * j + 0.5), 0)
					kit:bolt(
						from,
						from + d * (1.5 + 3.5 * ease(u)) * s,
						C.YELLOW,
						0.07 * s,
						0.18,
						5,
						seed + j,
						8,
						1 - u
					)
				end
			end
		end,

		-- Sky Lance (the Thunderbird Flamingo's fx2): a thunderhead and a ring of storm gather high over the foe and a
		-- lance of lightning takes shape under them; it drops point first, stands in the foe and crackles out
		["creature_flamingo_thunderbird_forge@fx2"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local seed = math.floor(t * 30)
			local high = f.T + UP * 1.2 * f.sky
			local storm = env(t, 0.05, 0.3, STRIKE + 0.05, STRIKE + 0.25)
			if storm > 0 then
				kit:cloud(high + UP * 0.8 * s, 2.6 * s * storm, THUNDERHEAD, 341, 0.9 * storm, 1)
				kit:ring(high, (4 - 1.5 * storm) * s, 0.1 * s, C.ELEC, 7, storm)
				if (t * 14) % 1 < 0.35 then
					kit:light(high, C.ELEC, 5)
				end
			end
			local form = seg(t, 0.12, STRIKE)
			if form ~= nil then
				local drop = ease(math.clamp((t - 0.36) / (STRIKE - 0.36), 0, 1))
				local p = (high - UP * 1.5 * s):Lerp(f.TC + UP * 2 * s, drop * drop)
				local len = 5 * s * math.min(1, 2 * form)
				kit:diamond(p, 0.5 * s, len, C.YELLOW, 9, 1)
				if drop > 0 then
					kit:bolt(high, p + UP * 0.5 * len, C.ELEC, 0.1 * s, 0.1, 6, seed, 10, 1, 1)
				end
			end
			local u = seg(t, STRIKE, DONE)
			if u ~= nil then
				blow(f, u, C.YELLOW, 4.5)
				kit:spike(f.TC + UP * 6 * s, f.T, 0.6 * s * (1 - u), C.YELLOW, 9, 1 - u)
				kit:bolt(high, f.TC + UP * 6 * s, C.WHITE, (0.02 + 0.14 * (1 - u)) * s, 0.06, 6, seed, 10, (1 - u) ^ 2)
				kit:ring(f.TC, (0.8 + 3.5 * ease(u)) * s, 0.12 * s, C.ELEC, 8, 1 - u, f.right)
				for j = 0, 2 do
					local from = f.T + UP * 0.15
					local d = f.V(math.cos(2.1 * j + 1.1), math.sin(2.1 * j + 1.1), 0)
					kit:bolt(from, from + d * (1 + 3 * ease(u)) * s, C.ELEC, 0.07 * s, 0.18, 5, seed + j, 8, 1 - u)
				end
			end
		end,

		-- Glacier Fangs (the Frost Phoenix Flamingo's fx1): cold gathers at its beak and frost spreads under the foe;
		-- a row of ice fangs, each taller than the last, drives up through it leaning forward, then breaks to shards
		["creature_flamingo_frost_forge@fx1"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local chill = env(t, 0.06, 0.3, 0.6, DONE)
			if chill > 0 then
				kit:disc(f.T + UP * 0.05, 3.2 * s * chill, C.FROST, 2, 0.35 * chill)
				kit:ring(f.T + UP * 0.1, 3.2 * s * chill, 0.08 * s, ICE, 6, 0.8 * chill)
			end
			kit:converge(f.A.nose, 2 * s, C.WHITE, seg(t, 0.08, 0.4))
			local lean = (UP + f.fwd * 0.45).Unit
			local whole = 1 - ease(math.clamp((t - 0.68) / 0.12, 0, 1))
			for i = 0, 4 do
				local g = ease(math.clamp((t - (STRIKE - 0.06 + 0.03 * i)) / 0.08, 0, 1))
				if g > 0 and whole > 0 then
					local b = f.T + f.fwd * (0.8 * i - 2) * s + f.right * (if i % 2 == 0 then 0.5 else -0.5) * s
					local h = (2.2 + 1.2 * i) * s * g
					kit:spike(b, b + lean * h, (0.45 + 0.12 * i) * s, C.FROST, 3, 0.85 * whole)
					kit:spike(b, b + lean * h * 0.75, (0.2 + 0.05 * i) * s, ICE, 6, whole)
				end
			end
			local u = seg(t, STRIKE, STRIKE + 0.24)
			if u ~= nil then
				blow(f, u, C.FROST, 3.5)
			end
			u = seg(t, 0.68, DONE)
			if u ~= nil then -- and they break
				kit:burst(f.TC + f.fwd * s, u, 16, 5 * s, ICE, 351, 0.16 * s, 0.6)
				kit:shock(f.T + UP * 0.08, (1 + 4 * ease(u)) * s, 0.08 * s, C.WHITE, 1 - u)
				for i = 0, 3 do
					local a = i / 4 * TAU
					local q = f.TC
						+ f.fwd * (0.8 * (i % 5) - 2) * s
						+ f.V(math.cos(a), math.sin(a), 0) * 3 * u * s
						+ UP * (1 + i % 3 + 3 * u - 4 * u * u) * s
					kit:diamond(q, 0.2 * s, 0.7 * s, if i % 2 == 0 then C.FROST else ICE, 6, 1 - u, t * 9 + i)
				end
			end
		end,

		-- Snowflake Seal (the Frost Phoenix Flamingo's fx2): a great six-armed snowflake of ice opens over the foe,
		-- turning as it grows; on the blow it flashes and flies apart, the foe stands frozen in ice, and snow falls
		["creature_flamingo_frost_forge@fx2"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local c = f.T + UP * 5 * s
			local e1 = (f.fwd + f.right * 0.35).Unit
			local grow = ease(math.clamp((t - 0.06) / 0.3, 0, 1))
			local u = seg(t, STRIKE, DONE)
			local R = 4.5 * s * grow * (1 + 0.5 * ease(u or 0))
			local alpha = if u then (1 - u) ^ 2 else grow
			if grow > 0 and alpha > 0.01 then
				for i = 0, 5 do
					local a = 2.5 * (1 - grow) + i / 6 * TAU
					local d = e1 * math.cos(a) + UP * math.sin(a)
					kit:tube({ c, c + d * R }, 0.13 * s, C.FROST, 6, alpha)
					for side = -1, 1, 2 do
						local a2 = a + side * math.pi / 3
						local from = c + d * 0.55 * R
						kit:tube(
							{ from, from + (e1 * math.cos(a2) + UP * math.sin(a2)) * 0.3 * R },
							0.09 * s,
							ICE,
							6,
							alpha
						)
					end
					kit:diamond(c + d * R, 0.22 * s, 0.9 * s, C.WHITE, 7, alpha, 0, d)
				end
				kit:ring(c, 0.45 * R, 0.07 * s, ICE, 6, alpha, e1:Cross(UP))
			end
			if u ~= nil then
				blow(f, u, C.FROST, 4)
				local held = 1 - ease(math.clamp((u - 0.55) / 0.45, 0, 1))
				ice(f, f.T, 3.5 * s, 5, ease(math.min(1, u * 6)), 0.75 * held)
				for i = 0, 7 do -- snow
					local v = (u * 1.5 + i * 0.29) % 1
					local out = f.V(math.cos(i * 2.4), math.sin(i * 2.4), 0) * (1 + 0.3 * i) * s
					kit:spark(f.T + out + UP * (1 - v) * 5 * s, 0.1 * s, C.WHITE, 9, (1 - u) * (1 - v))
				end
			end
		end,

		-- Bone Wings (the Ptero Flamingo's fx1): a pair of huge skeleton wings, amber between the finger bones, opens
		-- over the foe and claps shut on it; chips of bone, embers and amber shards fly from the blow
		["creature_flamingo_dino_forge@fx1"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local grow = env(t, 0.06, 0.3, 0.62, DONE)
			if grow > 0 then
				local shut = ease(math.clamp((t - 0.36) / (STRIKE - 0.36), 0, 1))
				local root = f.TC + UP * 3.2 * s
				kit:ball(root, 0.45 * s, BONE, 2, grow)
				for side = -1, 1, 2 do
					local w = (f.fwd + f.right * 0.4).Unit * side
					local last: Vector3? = nil
					for j = 0, 3 do
						local phi = S.mix(1.0 - 0.38 * j, -0.5 - 0.3 * j, shut)
						local tip = root + (w * math.cos(phi) + UP * math.sin(phi)) * (4 + 0.5 * j) * s * grow
						kit:beam(root, tip, 0.14 * s, BONE, 2, grow, false)
						kit:ball(tip, 0.2 * s, BONE, 2, grow)
						if last then
							kit:triangle(root, last, tip, C.AMBER, 4, 0.35 * grow, 0.06 * s)
						end
						last = tip
					end
				end
			end
			local u = seg(t, 0.1, STRIKE)
			if u ~= nil then -- embers rising under the foe
				for i = 0, 5 do
					local v = (t * 2.5 + i / 6) % 1
					local at = f.T + f.V(math.cos(i * 2.4), math.sin(i * 2.4), 0) * 1.8 * s + UP * v * 4 * s
					kit:spark(at, 0.12 * s * (1 - v), C.EMBER, 8, u)
				end
			end
			u = seg(t, STRIKE, DONE)
			if u ~= nil then
				blow(f, u, C.AMBER, 4)
				kit:burst(f.TC, u, 12, 4.5 * s, BONE, 361, 0.14 * s, 0.6, 2)
				kit:burst(f.TC, u, 10, 5.5 * s, C.EMBER, 363, 0.12 * s, 1)
				for i = 0, 3 do
					local a = i / 4 * TAU + 0.5
					local q = f.TC
						+ (f.fwd * math.cos(a) + f.right * 0.4 * math.sin(a)) * 3.5 * u * s
						+ UP * (1.5 * math.sin(a) + 3 * u - 4 * u * u) * s
					kit:diamond(q, 0.22 * s, 0.8 * s, C.AMBER, 7, 1 - u, t * 8 + i)
				end
			end
		end,

		-- Fossil Cage (the Ptero Flamingo's fx2): glowing amber cracks run out over the ground under the foe; a giant
		-- ribcage of bone bursts up out of them and closes over it as amber and embers erupt up through the middle
		["creature_flamingo_dino_forge@fx2"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local crack = env(t, 0.06, 0.34, 0.6, DONE)
			if crack > 0 then
				local low = UP * 0.08
				for i = 0, 5 do
					local a = i / 6 * TAU + 0.4
					local d = f.V(math.cos(a), math.sin(a), 0)
					local bend = f.T + d * 1.6 * s * crack + f.V(math.sin(a), -math.cos(a), 0) * 0.4 * s * crack
					kit:tube({ f.T + low, bend + low, f.T + d * 3.4 * s * crack + low }, 0.09 * s, C.AMBER, 6, crack)
				end
				kit:disc(f.T, 1.4 * s * crack, C.EMBER, 4, 0.5 * crack)
			end
			local g = ease(math.clamp((t - STRIKE + 0.08) / 0.1, 0, 1)) * (1 - ease(math.clamp((t - 0.7) / 0.18, 0, 1)))
			if g > 0 then
				for i = 0, 3 do
					local x = f.fwd * (i - 1.5) * 1.2 * s
					for side = -1, 1, 2 do
						local base = f.T + x + f.right * side * 2.3 * s
						local ctrl = base + UP * 5 * s + f.right * side * 0.8 * s
						local top = f.T + x + UP * 4.6 * s + f.right * side * 0.3 * s
						local pts = {}
						for m = 0, 5 do
							table.insert(pts, bez(base, ctrl, top, m / 5 * g))
						end
						kit:tube(pts, 0.26 * s, BONE, 2, 1, false, function(v: number)
							return 1 - 0.7 * v
						end)
					end
				end
				local spine = f.T + UP * 4.7 * s
				kit:beam(spine - f.fwd * 2.2 * s * g, spine + f.fwd * 2.2 * s * g, 0.3 * s, BONE, 2, g, false)
			end
			local u = seg(t, STRIKE, DONE)
			if u ~= nil then
				blow(f, u, C.AMBER, 4)
				local rise = ease(math.min(1, u * 5)) * (1 - u)
				kit:spike(f.T, f.T + UP * 7.5 * s * rise, 0.9 * s, C.AMBER, 7, 0.7)
				kit:burst(f.T + UP * s, u, 16, 6 * s, C.EMBER, 371, 0.15 * s, 1.2)
			end
		end,
	}
	-- (the Ptero Flamingo's are the Flamingo's own, and so are their effects)
	spells.creature_flamingo_dino_forge = spells.flamingo
	for _, name in { "stiltkick", "flamboyance" } do
		spells[`creature_flamingo_dino_forge@{name}`] = spells[`creature_flamingo_forge@{name}`]
	end
	return spells
end
