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

	return {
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
	}
end
