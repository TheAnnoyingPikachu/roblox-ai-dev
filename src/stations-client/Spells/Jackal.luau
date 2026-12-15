--!strict
-- The jackals' spells (magic.py's jackal and its variants). Drawn afresh each frame: see Spells.
return function(S: any)
	local C, Z, ease, seg, env, bez = S.C, S.Z, S.ease, S.seg, S.env, S.bez
	local TAU = S.TAU

	-- a ghost jackal mid-leap
	local SPIRIT_LEAP = {
		body = { 8, 0, 0, 0, 0.3 },
		leg_fl = { 52 },
		leg_fr = { 48 },
		leg_bl = { -36 },
		leg_br = { -36 },
		tail = { -26 },
		head = { -6 },
	}
	local SPIRIT = Color3.new(0.3, 0.75, 1.0)

	-- the staged power attacks' (STATION-276): their books' hits, which the server times its hits by
	local FANG, HUNT = 19 / 24, 82 / 24
	local UP = Vector3.yAxis
	local staged: { [any]: any } = setmetatable({}, { __mode = "k" }) -- each cast's own: where it began, its prints
	-- a howl from `t0`: three rings of light leaving its muzzle up and forward, one after another
	local function howl(f: any, t0: number, colour: Color3?)
		local way = (UP + f.fwd * 0.35).Unit
		for i = 0, 2 do
			local u = seg(f.t, t0 + 0.12 * i, t0 + 0.45 + 0.12 * i)
			if u ~= nil then
				local p = f.A.nose + way * (0.4 + 2.4 * u) * f.k
				f.kit:ring(p, (0.3 + 1.5 * ease(u)) * f.k, 0.08 * f.k, colour or C.TURQ, 8, 1 - u, way)
			end
		end
	end

	-- the Odin Jackal's (STATION-278): its books' hits, and when the spear leaves it
	local GUNGNIR, RAGNAROK, CAST = 19 / 24, 82 / 24, 0.64
	local INK = Color3.new(0.12, 0.08, 0.2)
	-- the Jackal's and the Zeus Jackal's staged power attacks (STATION-279): their hits are the books' too
	local HIT1, HIT3 = FANG, HUNT
	local own, hit = S.own, S.hit
	local STORM = Color3.new(0.25, 0.25, 0.35) -- the Zeus Jackal's thunderhead
	-- a raven at `p` flying along `d`, its wings held up in a V and beating
	local function raven(f: any, p: Vector3, d: Vector3, alpha: number, phase: number)
		local k, kit = 1.8 * f.k, f.kit
		local side = d:Cross(UP)
		side = if side.Magnitude > 0.01 then side.Unit else f.right
		local flap = 0.5 + 0.6 * math.sin(f.t * 30 + phase)
		kit:ball(p, 0.4 * k, INK, 0, alpha)
		kit:spike(p, p + d * 0.9 * k, 0.18 * k, INK, 0, alpha)
		for s = -1, 1, 2 do
			local tip = p + side * s * 1.3 * k + UP * flap * k
			kit:triangle(p + d * 0.3 * k, p - d * 0.5 * k, tip, INK, 0, alpha, 0.06 * k)
		end
	end
	-- the spear Gungnir, `len` long, its point at `tip`, flying along `d`
	local function spear(f: any, tip: Vector3, d: Vector3, len: number, alpha: number)
		local kit = f.kit
		kit:beam(tip - d * len, tip - d * 0.2 * len, 0.022 * len, C.SILVER, 6, alpha)
		kit:spike(tip - d * 0.26 * len, tip, 0.07 * len, C.AQUA, 9, alpha)
		kit:spike(tip - d * 0.26 * len, tip - d * 0.36 * len, 0.07 * len, C.AQUA, 9, alpha)
		kit:ring(tip - d * 0.4 * len, 0.08 * len, 0.012 * len, C.WHITE, 8, alpha, d)
	end

	local spells = {
		-- Spirit Pack: howls up two ghostly jackals of blue light, which leap from its sides and tear through the target
		jackal = function(f)
			local k, t = f.k, f.t
			f.kit:aura(C.AQUA, 0.2 * env(t, 0.25, 0.45, 0.8, 0.95))
			for _, side in { 1, -1 } do
				local u = seg(t, 0.45, 1.05)
				if u == nil then
					continue
				end
				local start = f.V(side * 0.35 * f.L, 0.2 * f.L, 0)
				local to = f.T - f.mid
				local finish = Vector3.new(to.X, 0, to.Z) + f.V(side * 0.2 * f.L, -0.15 * f.L, 0)
				local arc = (if side > 0 then 0.75 else 0.2) * f.H
				local ctrl = (start + finish) / 2 + Z(arc)
				local p = bez(start, ctrl, finish, ease(u))
				local fade = env(t, 0.45, 0.55, 0.95, 1.05)
				f.kit:ghost(if side > 0 then "left" else "right", SPIRIT_LEAP, p, SPIRIT, 5, 0.9 * fade, 0.85)
				local tail = {}
				for i = 0, 7 do
					table.insert(tail, f.mid + bez(start, ctrl, finish, ease(math.max(0, u - i * 0.04))))
				end
				f.kit:trail(tail, 0.5 * k, C.AQUA, 4, 0.4 * fade)
			end
			S.impact(f, C.AQUA, 3.5, 5)
			local u = seg(t, S.IMPACT, 1.3)
			if u ~= nil then -- blue spirit flames on the target
				for i = 0, 5 do
					local a = i / 6 * TAU + t * 3
					f.kit:spike(
						f.T + f.V(math.cos(a), math.sin(a), 0) * 0.9 * k,
						f.T
							+ f.V(math.cos(a) * 0.4, math.sin(a) * 0.4, 0) * k
							+ Z((2 + 1.5 * math.sin(i)) * k * (1 - u)),
						0.3 * k,
						C.AQUA,
						6,
						0.7 * (1 - u)
					)
				end
			end
		end,

		-- Judgement of Anubis: Sits like a temple statue; a golden ankh appears over the target, held by a turquoise
		-- beam from its brow gem, then slams down; glyphs rise round the target.
		creature_jackal_pharaoh_forge = function(f)
			local k, t = f.k, f.t
			f.kit:aura(C.TURQ, 0.25 * env(t, 0.25, 0.45, 0.82, 0.92))
			local top = f.T + Z(f.sky * 0.55)
			local form = env(t, 0.3, 0.75, 2, 3)
			local u = seg(t, 0.84, S.IMPACT)
			local p = if u == nil then top else top:Lerp(f.T + Z(2.2 * k), ease(u))
			if t < S.IMPACT + 0.01 and form > 0 then -- a golden ankh in the sky, then down like a hammer
				local s = 1.4 * k
				f.kit:ring(p + Z(1.1 * s), 0.6 * s, 0.13 * s, C.GOLD, 8, form, f.V(1, 0, 0))
				f.kit:tube({ p + Z(0.55 * s), p - Z(1.8 * s) }, 0.15 * s, C.GOLD, 8, form)
				f.kit:tube({ p + f.V(0, -1.0, 0) * s, p + f.V(0, 1.0, 0) * s }, 0.15 * s, C.GOLD, 8, form)
				f.kit:orb(p + Z(1.1 * s), 0.3 * s, C.TURQ, 8, form)
				f.kit:light(p, C.GOLD, 4 * form)
			end
			local beam = env(t, 0.5, 0.6, 0.84, 0.9)
			if beam > 0 then -- its brow gem holds a turquoise beam on the ankh
				f.kit:beam(f.A.crown, p + Z(1.5 * k), 0.12 * k, C.TURQ, 8, beam)
			end
			u = seg(t, S.IMPACT, 1.5)
			if u ~= nil then
				for i = 0, 9 do -- a ring of glyphs rising off the ground
					local a = i / 10 * TAU + t
					local q = f.T + f.V(math.cos(a), math.sin(a), 0) * 2.8 * k + Z(1.5 * k * u)
					f.kit:box(q, { 0.4 * k, 0.1 * k, 0.6 * k }, if i % 2 ~= 0 then C.GOLD else C.TURQ, 6, 1 - u)
				end
			end
			S.impact(f, C.TURQ, 4, 41)
		end,

		-- Tomb Fang (STATION-276: the Pharaoh Jackal's ★, performed by its model): its brow gem draws in turquoise light
		-- as it coils; it springs in a streak of it and golden jaws snap shut on the foe; it howls
		["creature_jackal_pharaoh_forge@fang"] = function(f)
			local k, t, kit = f.k, f.t, f.kit
			local st = staged[f]
			if st == nil then
				st = { trail = {} }
				staged[f] = st
			end
			local g = env(t, 0.05, 0.35, 0.42, 0.6)
			if g > 0 then -- its brow gem drawing light in
				kit:orb(f.A.crown, 0.3 * k * g, C.TURQ, 8, g, nil, 3 * g)
				kit:converge(f.A.crown, 0.35 * f.L, C.TURQ, seg(t, 0.05, 0.42) or 1)
			end
			local fly = env(t, 0.4, 0.5, FANG, FANG + 0.15)
			if fly > 0 then -- the spring: a streak of turquoise
				S.streak(f, st.trail, f.A.chest, 8, 0.6 * k, C.TURQ, 6, 0.6 * fly)
			end
			local u = seg(t, FANG - 0.1, FANG + 0.45)
			if u ~= nil then -- golden jaws snapping shut on it, both rows of fangs side-on to the battle's shot
				local gap = (0.05 + 1.5 * (1 - ease(math.min(1, u / 0.18)))) * k
				local fade = 1 - ease(math.max(0, (u - 0.5) / 0.5))
				for j = -2, 2 do
					local long = (if j % 2 == 0 then 1.3 else 0.8) * k
					local upper = f.TC + f.V(0, 0.42 * j * k, 0) + UP * gap
					local lower = f.TC + f.V(0, (0.42 * j + 0.21) * k, 0) - UP * gap
					kit:spike(upper + UP * long, upper, 0.2 * k, C.GOLD, 8, fade)
					kit:spike(lower - UP * long, lower, 0.2 * k, C.GOLD, 8, fade)
				end
			end
			u = seg(t, FANG, FANG + 0.6)
			if u ~= nil then
				kit:star(f.TC, 4 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.TURQ, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.6 + 4 * ease(u)) * k, 0.1 * k, C.TURQ, 1 - u)
				kit:burst(f.TC, u, 14, 4 * k, C.GOLD, 113, 0.14 * k, 0.8)
				kit:light(f.TC, C.TURQ, 9 * (1 - u))
			end
			howl(f, 1.02)
		end,

		-- Pharaoh's Hunt (STATION-276: the Pharaoh Jackal's ★★★, performed by its model): it sits like a temple statue
		-- in a circle of glyphs and howls up two spirit jackals; the pack gallops, a golden pyramid gathering point
		-- down in the sky over the foes; it leaps and bites as the tomb falls on them in a pillar of light and obelisks
		-- rise round them; it howls
		["creature_jackal_pharaoh_forge@hunt"] = function(f)
			local k, t, kit, L, H = f.k, f.t, f.kit, f.L, f.H
			local st = staged[f]
			if st == nil then
				st = { home = S.ground(f, f.mid), at = f.model:GetPivot(), prints = {}, last = -1, trail = {} }
				staged[f] = st
			end
			local now = f.model:GetPivot()
			local moved = now.Position - st.at.Position
			local g = env(t, 0.3, 0.7, 1.3, 1.6)
			if g > 0 then -- the statue: a circle of glyphs turning under it, glyphs rising round it
				kit:circle(st.home, 0.6 * L * g, C.TURQ, t * 2, 6, g)
				for i = 0, 7 do
					local a = i / 8 * TAU + t
					local v = (t * 0.6 + i * 0.37) % 1
					local q = st.home + f.V(math.cos(a), math.sin(a), 0) * 0.6 * L + UP * (0.2 + 1.2 * v) * H
					kit:box(q, { 0.4 * k, 0.1 * k, 0.6 * k }, if i % 2 ~= 0 then C.GOLD else C.TURQ, 6, g * (1 - v))
				end
			end
			howl(f, 0.85)
			-- its pack: two spirit jackals the howl calls up at its flanks, in its own stride and turned as it is (the
			-- far one a little behind it, the near one most of a length: the side shot sees all three), gone as it bites
			local pack = env(t, 0.95, 1.35, HUNT - 0.12, HUNT + 0.12)
			if pack > 0 then
				local near = if S.near(st.home + f.right, st.home) then 1 else -1
				local _, yaw = (now.Rotation * st.at.Rotation:Inverse()):ToOrientation()
				for _, side in { 1, -1 } do
					local back = f.fwd * (if side == near then 0.75 else 0.3) * L
					local at = moved + f.right * side * 0.5 * L - back - UP * 0.075 * H -- (its feet on the ground)
					kit:ghost(if side > 0 then "right" else "left", nil, at, C.TURQ, 5, 0.45 * pack, 0.85, yaw)
				end
			end
			-- the gallop: turquoise pawprints, light streaming off it
			if t >= 1.45 and t < HUNT then
				if t - st.last >= 0.08 and t < 2.9 then
					st.last = t
					table.insert(st.prints, { p = S.ground(f, (f.A.paw_l + f.A.paw_r) / 2), t = t })
				end
				S.streak(f, st.trail, f.A.back + UP * 0.2 * k, 9, 0.5 * k, C.TURQ, 6, 0.6)
			end
			for _, m in st.prints do
				local a = 1 - (t - m.t) / 1.2
				if a > 0 then
					kit:disc(m.p, 0.35 * k, C.TURQ, 4, 0.7 * a)
				end
			end
			kit:aura(C.TURQ, 0.07 * env(t, 0.5, 0.9, 4.4, 5.0)) -- (stronger hides its own dark coat)
			-- the tomb: a golden pyramid gathering point down in the sky over the foes, its eye open, until it falls
			local high = f.T + UP * 1.2 * f.sky
			local s = ease(math.clamp((t - 1.35) / 1.8, 0, 1)) * (1 - ease(math.clamp((t - HUNT - 0.05) / 0.2, 0, 1)))
			if s > 0 then
				local tip = high:Lerp(f.T, ease(math.clamp((t - HUNT + 0.14) / 0.14, 0, 1)))
				local r = 0.32 * L * s
				local eye = tip + UP * 1.9 * r
				kit:spike(tip + UP * 1.3 * r, tip, r, C.GOLD, 7, math.min(1, 1.5 * s))
				kit:orb(eye, 0.3 * r, C.TURQ, 8, s, nil, 3 * s)
				kit:ring(eye, 0.6 * r, 0.07 * r, C.GOLD, 8, s, f.right)
				kit:light(tip, C.GOLD, 6 * s)
			end
			local pillar = env(t, HUNT - 0.05, HUNT + 0.05, 4.0, 4.6)
			if pillar > 0 then -- the crash: a pillar of light where it fell
				kit:beam(high, f.T, 0.3 * L * pillar, C.TURQ, 8, 0.5 * pillar)
				kit:beam(high, f.T, 0.08 * L * pillar, C.GOLD, 9, 0.8 * pillar)
				kit:disc(f.T, 0.7 * L * pillar, C.TURQ, 4, 0.35 * pillar)
				kit:light(f.TC, C.TURQ, 12 * pillar)
			end
			local u = seg(t, HUNT, HUNT + 0.7)
			if u ~= nil then
				kit:star(f.TC, 6 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.WHITE, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.8 + 3 * L / k * ease(u)) * k, 0.14 * k, C.TURQ, 1 - u)
				kit:ring(f.TC, (0.6 + 2.6 * ease(u)) * k, 0.12 * k, C.GOLD, 8, 1 - u, f.fwd)
				kit:burst(f.TC, u, 18, 6 * k, C.GOLD, 115, 0.18 * k, 0.6)
			end
			for j = 0, 5 do -- golden obelisks rising round them (but not between them and the camera, or it)
				local up = ease(math.clamp((t - HUNT - 0.03 * j) / 0.2, 0, 1))
					* (1 - ease(math.clamp((t - 4.3 - 0.04 * j) / 0.5, 0, 1)))
				local a = (j + 0.5) / 6 * TAU
				local base = f.T + f.V(math.cos(a), math.sin(a), 0) * 0.8 * L
				if up > 0 and not S.near(base, f.T) and (base - f.T):Dot(f.fwd) > -0.4 * L then
					local h = (0.9 + 0.4 * (j % 2)) * H * up
					kit:box(base + UP * h / 2, { 0.1 * L, 0.1 * L, h }, C.GOLD, 5, 0.9)
					kit:spike(base + UP * h, base + UP * (h + 0.14 * L), 0.07 * L, C.TURQ, 8, 0.9)
				end
			end
			howl(f, 4.5)
		end,

		-- Sandstorm Riddle: The sun disc between its ears blazes as a sandstorm with golden glyphs whirls round the
		-- target, then the disc fires a beam of sunlight into it.
		creature_jackal_sphinx_forge = function(f)
			local k, t = f.k, f.t
			local disc = env(t, 0.2, 0.5, 0.95, 1.1)
			if disc > 0 then
				f.kit:orb(f.A.crown + Z(0.4 * k), 0.55 * k, C.SUN, 8, disc, nil, 3 * disc)
			end
			local storm = env(t, 0.4, 0.8, 1.15, 1.5)
			if storm > 0 then
				f.kit:vortex(f.T, 2.6 * k, 6 * k * storm, C.SAND, t, 6, 1.5, 0.6 * storm, nil, 0.25)
				for i = 0, 7 do
					local a = -t * 5 + i / 8 * TAU
					local q = f.T + f.V(math.cos(a), math.sin(a), 0) * 3.2 * k + Z((1 + 0.5 * math.sin(a * 2)) * k)
					f.kit:box(q, { 0.35 * k, 0.08 * k, 0.5 * k }, C.GOLD, 7, storm)
				end
				f.kit:burst(f.T + Z(1.5 * k), (t * 1.5) % 1, 12, 3 * k, C.SAND, 43, 0.12 * k, nil, 1)
			end
			local u = seg(t, 0.86, 1.2)
			if u ~= nil then
				local reach = ease(math.min(1, (t - 0.86) / (S.IMPACT - 0.86)))
				local a = f.A.crown + Z(0.4 * k)
				f.kit:beam(a, a:Lerp(f.TC, reach), 0.35 * k * (1 - u * 0.7), C.SUN, 9, 1)
			end
			S.impact(f, C.SUN, 4, 45)
		end,

		-- Ravens: howls; two ravens of shadow dive at the target from either side and cross through it
		creature_jackal_odin_forge = function(f)
			local k, t = f.k, f.t
			local g = env(t, 0.2, 0.5, 0.7, 0.85)
			if g > 0 then
				f.kit:orb(f.A.nose, 0.4 * k * g, C.SHADOW, 7, g)
			end
			local u = seg(t, 0.5, 1.3)
			if u ~= nil then
				local fade = 1 - ease(math.max(0, (u - 0.8) / 0.2))
				for _, j in { -1, 1 } do
					local from = f.TC + f.V(j * 7, 1, 6) * k
					local to = f.TC + f.V(-j * 5, -1, 1.5) * k
					local p = bez(from, f.TC, to, u)
					local d = (bez(from, f.TC, to, u + 0.04) - p).Unit
					local side = d:Cross(Vector3.yAxis).Unit
					local flap = math.sin(t * 30 + j) * 0.6
					f.kit:ball(p, 0.4 * k, INK, 0, fade)
					f.kit:spike(p, p + d * 0.9 * k, 0.18 * k, INK, 0, fade)
					for _, s in { -1, 1 } do
						f.kit:triangle(
							p + d * 0.3 * k,
							p - d * 0.5 * k,
							p + side * s * 1.6 * k + Z(flap * k),
							INK,
							0,
							fade,
							0.06 * k
						)
					end
					local pts = {}
					for i = 0, 5 do
						table.insert(pts, bez(from, f.TC, to, math.max(0, u - i * 0.03)))
					end
					f.kit:trail(pts, 0.7 * k, C.SHADOW, 4, 0.5 * fade)
				end
			end
			S.impact(f, C.SHADOW, 3.5, 101)
		end,

		-- Thunderbolt: a storm cloud gathers over the target and one huge bolt comes down out of it
		creature_jackal_zeus_forge = function(f)
			local k, t = f.k, f.t
			local top = f.T + Z(f.sky)
			local g = env(t, 0.2, 0.7, 1.3, 1.6)
			if g > 0 then
				f.kit:cloud(top, 3.2 * k * g, Color3.new(0.25, 0.25, 0.35), 7, g)
				if t < S.IMPACT then -- it flickers inside
					local seed = 1 + math.floor(t * 20)
					f.kit:bolt(
						top + f.V(-1.5, 0, 0) * k,
						top + f.V(1.5, 0.5, -0.6) * k,
						C.YELLOW,
						0.05 * k,
						0.5 * k,
						5,
						seed,
						7,
						g
					)
				end
			end
			local u = seg(t, S.IMPACT - 0.04, 1.25)
			if u ~= nil then
				local a = 1 - u
				f.kit:bolt(top, f.T, C.YELLOW, 0.35 * k, 1.2 * k, 9, 1 + math.floor(t * 30), 10, a, 3)
				f.kit:beam(top, f.T, 0.5 * k * math.max(0.05, a), C.WHITE, 9, a * 0.6)
				f.kit:light(f.TC, C.YELLOW, 12 * a * k * k)
				f.kit:disc(f.T + Z(0.05 * k), 2.5 * k, C.YELLOW, 5, a * 0.6)
			end
			S.impact(f, C.YELLOW, 4.5, 103)
		end,

		-- Gungnir (STATION-278: the Odin Jackal's ★, performed by its model; it stays on its spot): the spear forms over
		-- its back, its runes turning on the ground under it; the snap of its head throws it, and it goes through the foe
		["creature_jackal_odin_forge@gungnir"] = function(f)
			local k, t, kit, L, H = f.k, f.t, f.kit, f.L, f.H
			local st = staged[f]
			if st == nil then
				st = { trail = {} }
				staged[f] = st
			end
			local hold = f.A.back + UP * 0.9 * H
			local way = (f.TC - hold).Unit
			local len = 1.2 * L
			local g = env(t, 0.12, 0.5, CAST, CAST + 0.02)
			if g > 0 then -- the spear forms
				spear(f, hold + way * 0.5 * len * g, way, len * g, g)
				kit:converge(hold, 2.5 * k, C.AQUA, (t * 2.5) % 1)
				kit:circle(S.ground(f, f.mid) + UP * 0.1, 0.7 * L * g, C.AQUA, t * 2, 6, 0.8 * g, 6)
				kit:orb(f.A.nose, 0.3 * k * g, C.AQUA, 8, g)
			end
			local u = seg(t, CAST, GUNGNIR)
			if u ~= nil then -- thrown
				local tip = (hold + way * 0.5 * len):Lerp(f.TC, u)
				spear(f, tip, way, len, 1)
				S.streak(f, st.trail, tip - way * len, 6, 0.5 * k, C.AQUA, 6, 0.6)
			end
			u = seg(t, GUNGNIR, GUNGNIR + 0.7)
			if u ~= nil then -- through it
				spear(f, f.TC + way * 0.25 * len, way, len, 1 - u * u)
				kit:star(f.TC, 4.5 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.AQUA, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.6 + 4.5 * ease(u)) * k, 0.1 * k, C.AQUA, 1 - u)
				kit:circle(f.T + UP * 0.1, (1 + 2 * ease(u)) * k, C.WHITE, -t * 3, 7, 1 - u, 6)
				kit:burst(f.TC, u, 14, 4.5 * k, C.SILVER, 171, 0.15 * k, 0.8)
				kit:light(f.TC, C.AQUA, 10 * (1 - u))
			end
			howl(f, 1.2, C.AQUA)
		end,

		-- Ragnarok (STATION-278: the Odin Jackal's ★★★, performed by its model): it paws the earth and its runes turn
		-- under it; its howl brings its two ravens down out of the sky. They fly beside it on the gallop while the spear
		-- forms, point down, over the foes, and go in ahead of it; the spear falls on its landing, the runes break in
		-- lightning round it, and the ravens wheel over it until it howls
		["creature_jackal_odin_forge@ragnarok"] = function(f)
			local k, t, kit, L, H = f.k, f.t, f.kit, f.L, f.H
			local st = staged[f]
			if st == nil then
				st = { home = S.ground(f, f.mid), trail = {}, from = {} }
				staged[f] = st
			end
			local home: Vector3 = st.home
			local runes = env(t, 0.2, 0.6, 1.3, 1.6)
			if runes > 0 then
				kit:circle(home + UP * 0.1, 0.8 * L * runes, C.AQUA, t * 1.5, 6, 0.8 * runes, 6)
				kit:ring(home + UP * 0.1, 0.85 * L * runes, 0.06 * k, C.WHITE, 7, 0.6 * runes)
			end
			for _, at in { 0.34, 0.6 } do -- each scrape of its paw
				local u = seg(t, at, at + 0.3)
				if u ~= nil then
					kit:shock(S.ground(f, f.A.paw_l) + UP * 0.08, (0.3 + 1.6 * ease(u)) * k, 0.07 * k, C.AQUA, 1 - u)
				end
			end
			howl(f, 0.8, C.AQUA)
			howl(f, 4.45, C.AQUA)
			local over = f.T + UP * 1.5 * H
			local fade = env(t, 0.7, 1.1, 4.5, 4.9)
			for i = -1, 1, 2 do -- its ravens
				if fade <= 0 then
					break
				end
				local function wheel(c: Vector3, R: number, tt: number): Vector3
					local a = tt * 4 + i * math.pi / 2
					return c + f.V(math.cos(a), math.sin(a), 0) * R
				end
				local roost = home + UP * (1.6 * H + (1 - ease(math.clamp((t - 0.7) / 0.6, 0, 1))) * f.sky)
				local beside = f.A.back -- (f.mid is where the cast began)
					+ UP * (0.6 * H + 0.15 * H * math.sin(t * 7 + i))
					+ f.right * i * 0.5 * L
					+ f.fwd * 0.3 * L
				local p: Vector3, d: Vector3 = beside, f.fwd
				if t < 1.45 then
					p = wheel(roost, 0.7 * L, t)
					d = (wheel(roost, 0.7 * L, t + 0.03) - p).Unit
				elseif t < 2.86 then
					p = wheel(roost, 0.7 * L, 1.45):Lerp(beside, ease(math.min(1, (t - 1.45) / 0.3)))
				elseif t < RAGNAROK then
					st.from[i] = st.from[i] or beside
					local from: Vector3 = st.from[i]
					local to = f.TC + f.right * i * 0.3 * L
					local ctrl = (from + to) / 2 + UP * 1.2 * H
					local u = ease(math.clamp((t - 2.86) / (RAGNAROK - 0.06 - 2.86), 0, 1))
					p = bez(from, ctrl, to, u)
					local ahead = bez(from, ctrl, to, math.min(1, u + 0.04)) - p
					d = if ahead.Magnitude > 0.01 then ahead.Unit else f.fwd
				else
					local to = wheel(over, 0.6 * L, t)
					p = (f.TC + f.right * i * 0.3 * L):Lerp(to, ease(math.min(1, (t - RAGNAROK) / 0.3)))
					d = (wheel(over, 0.6 * L, t + 0.03) - to).Unit
				end
				raven(f, p, d, fade, i)
			end
			local len = 1.1 * L
			local form = ease(math.clamp((t - 1.5) / 1.0, 0, 1))
			local fall = math.clamp((t - RAGNAROK + 0.14) / 0.14, 0, 1)
			local tip = (f.T + UP * 0.9 * f.sky):Lerp(f.T - UP * 0.25 * len, fall * fall)
			local stay = env(t, 1.5, 1.6, 4.4, 4.8)
			if stay > 0 and form > 0 then -- the spear: it forms over the foes, falls, and stands in the ground
				spear(f, tip, -UP, len * form, stay)
				kit:light(tip + UP * 0.3 * len, C.AQUA, 6 * form * stay)
				if t < RAGNAROK then
					kit:ring(tip + UP * 0.5 * len * form, 0.9 * k * form, 0.05 * k, C.WHITE, 7, 0.7 * form, UP)
					for i = 0, 3 do
						local a = i / 4 * TAU + t * 4
						local q = tip + UP * 0.5 * len * form + f.V(math.cos(a), math.sin(a), 0) * 0.9 * k
						kit:spark(q, 0.12 * k, C.AQUA, 9, form)
					end
				end
			end
			if t >= 1.45 and t < RAGNAROK then -- the gallop
				S.streak(f, st.trail, f.A.back, 8, 0.45 * k, C.AQUA, 6, 0.5)
			end
			local u = seg(t, RAGNAROK, RAGNAROK + 0.9)
			if u ~= nil then
				local thin = (1 - u) ^ 2
				kit:beam(f.T + UP * 2.4 * f.sky, f.T, 0.3 * k * thin, C.WHITE, 10, thin)
				kit:star(f.TC, 7 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.AQUA, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, 0.8 * k + 1.4 * L * ease(u), 0.14 * k, C.AQUA, 1 - u)
				kit:circle(f.T + UP * 0.1, (0.4 + 0.5 * ease(u)) * L, C.AQUA, -t * 2, 6, 0.7 * (1 - u), 8)
				kit:burst(f.TC, u, 20, 6 * k, C.SILVER, 173, 0.18 * k, 0.6)
				kit:light(f.TC, C.AQUA, 14 * (1 - u))
			end
			u = seg(t, RAGNAROK + 0.1, RAGNAROK + 0.7)
			if u ~= nil then -- the runes break: lightning from the spear to the ground round it (none across the shot)
				local head = tip + UP * 0.8 * len
				for i = 0, 5 do
					local a = i / 6 * TAU + 0.4
					local to = f.T + f.V(math.cos(a), math.sin(a), 0) * (0.5 + 0.4 * ((i * 0.37) % 1)) * L
					if not S.near(to, f.T) then
						kit:bolt(head, to, C.AQUA, 0.05 * k, 0.4 * k, 6, i + math.floor(t * 20), 8, 1 - u, 1)
					end
				end
			end
		end,

		-- Snap Bite (STATION-279: the Jackal's ★, performed by its model): dust off its run, and jaws of pale light that
		-- snap shut on the foe with its bite, and once more, smaller, with its second
		["creature_jackal_forge@snapbite"] = function(f)
			local t, kit, L = f.t, f.kit, f.L
			local st = own(f)
			if t >= 0.3 and t < HIT1 + 0.1 then
				S.streak(f, st.trail, S.ground(f, f.A.chest) + UP * 0.05 * L, 9, 0.06 * L, C.SAND, 2, 0.5)
			end
			for i, at in { HIT1, 1.08 } do -- each snap: an upper and a lower row of fangs closing
				local u = seg(t, at - 0.08, at + 0.3)
				if u ~= nil then
					local size = (if i == 1 then 0.16 else 0.11) * L
					local gap = (0.1 + 1.6 * (1 - ease(math.min(1, u / 0.22)))) * size
					local fade = 1 - ease(math.max(0, (u - 0.5) / 0.5))
					for j = -1, 1 do
						local x = f.V(0, 0.7 * j * size, 0)
						kit:spike(f.TC + x + UP * (gap + size), f.TC + x + UP * gap, 0.3 * size, SPIRIT, 8, fade)
						kit:spike(f.TC + x - UP * (gap + size), f.TC + x - UP * gap, 0.3 * size, C.WHITE, 8, fade)
					end
				end
			end
			local u = seg(t, HIT1, HIT1 + 0.6)
			if u ~= nil then
				hit(f, u, C.AQUA, 1, 201)
			end
		end,

		-- Pack Ambush (the Jackal's ★★★): it finds the scent and howls; its pack answers from where it lies up round the
		-- foes, a spirit flame each with eyes in it; as it gallops in they spring on the foes one after another, the last as it lands on
		-- them itself, and spirit flames go up round them; it howls
		["creature_jackal_forge@ambush"] = function(f)
			local t, kit, L, H = f.t, f.kit, f.L, f.H
			local st = own(f)
			howl(f, 0.9, C.AQUA)
			howl(f, 4.5, C.AQUA)
			kit:aura(C.AQUA, 0.12 * env(t, 0.8, 1.2, HIT3, HIT3 + 0.4))
			S.prints(f, st, C.AQUA, 1.45, 2.9)
			if t >= 1.45 and t < HIT3 then
				S.streak(f, st.trail, f.A.back + UP * 0.05 * L, 9, 0.07 * L, C.AQUA, 6, 0.6)
			end
			-- (none of them on the camera's side of the foes, nor beyond them, where the battle's shot ends)
			-- (asked from home: from the foes the opening shot's camera is back down the field, on neither side)
			st.far = st.far or (if S.near(st.home + f.right * L, st.home) then -1 else 1)
			local far: Vector3 = f.right * st.far
			for i, lie in { far * 0.95 + f.fwd * 0.2, far * 0.55 - f.fwd * 0.85, far * 0.9 - f.fwd * 0.45 } do
				local from = f.T + lie * 1.1 * L
				local go = HIT3 - 0.62 + 0.14 * i
				local wait = env(t, 1.0 + 0.1 * i, 1.3 + 0.1 * i, go, go + 0.1)
				if wait > 0 then -- a spirit flame with eyes in it
					local eyes = from + UP * 0.45 * H
					local side = lie:Cross(UP).Unit * 0.06 * L
					kit:spark(eyes + side, 0.04 * L, C.WHITE, 9, wait)
					kit:spark(eyes - side, 0.04 * L, C.WHITE, 9, wait)
					kit:spike(from, from + UP * (0.8 + 0.1 * math.sin(t * 9 + i)) * H, 0.12 * L, SPIRIT, 5, 0.4 * wait)
					kit:disc(from, 0.25 * L, SPIRIT, 3, 0.3 * wait)
				end
				local u = seg(t, go, go + 0.42)
				if t < go + 0.42 then
					-- (kept from the start, unseen: a copy stands where the animal did when it was made, and that must be home)
					local p = bez(from, (from + f.T) / 2 + UP * 0.9 * H, f.T + UP * 0.2 * H, ease(u or 0))
					local turn = CFrame.lookAt(Vector3.zero, -lie) * CFrame.lookAt(Vector3.zero, f.fwd):Inverse()
					local _, yaw = turn:ToOrientation()
					local o = p - f.mid
					local fade = if u then env(u, 0, 0.2, 0.8, 1) else 0
					kit:ghost(
						"pack" .. i,
						SPIRIT_LEAP,
						Vector3.new(o.X, p.Y - f.T.Y, o.Z),
						SPIRIT,
						5,
						0.9 * fade,
						0.85,
						yaw
					)
					kit:spark(p + UP * 0.3 * H, 0.05 * L, C.AQUA, 8, 0.6 * fade)
				end
				u = seg(t, go + 0.42, go + 0.8)
				if u ~= nil then
					kit:burst(f.TC, u, 8, 0.4 * L, SPIRIT, 203 + i, 0.02 * L)
				end
			end
			local u = seg(t, HIT3, HIT3 + 0.8)
			if u ~= nil then
				hit(f, u, C.AQUA, 1.6, 207)
				for i = 0, 5 do -- spirit flames round them
					local a = i / 6 * TAU + t * 3
					local d = f.V(math.cos(a), math.sin(a), 0)
					local tip = f.T + d * 0.15 * L + UP * (0.5 + 0.3 * math.sin(i)) * H * (1 - u)
					kit:spike(f.T + d * 0.3 * L, tip, 0.06 * L, C.AQUA, 6, 0.7 * (1 - u))
				end
			end
		end,

		-- Storm Fang (the Zeus Jackal's ★): the charge takes it, a spark on its brow and lightning over its back; it springs
		-- in a streak of it, and as it bites it earths through its jaws, into the ground and out along it
		["creature_jackal_zeus_forge@stormfang"] = function(f)
			local t, kit, L = f.t, f.kit, f.L
			local st = own(f)
			local seed = math.floor(t * 30)
			local g = env(t, 0.05, 0.3, 0.42, 0.55)
			if g > 0 then
				kit:orb(f.A.crown, 0.05 * L * g, C.YELLOW, 9, g, nil, 4 * g)
				kit:bolt(f.A.crown, f.A.back, C.YELLOW, 0.008 * L, 0.2, 5, seed, 8, g)
				kit:bolt(f.A.back, f.A.tail, C.YELLOW, 0.008 * L, 0.2, 5, seed + 3, 8, g)
			end
			if t >= 0.42 and t < HIT1 + 0.1 then
				S.streak(f, st.trail, f.A.chest, 8, 0.07 * L, C.YELLOW, 8, 0.7)
				S.streak(f, st.high, f.A.chest, 5, 0.03 * L, C.WHITE, 9, 0.9)
			end
			local hold = env(t, HIT1, HIT1 + 0.03, 1.02, 1.1)
			if hold > 0 then
				local base = S.ground(f, f.A.nose)
				kit:bolt(f.A.nose, base, C.YELLOW, 0.015 * L, 0.2, 4, seed, 9, hold)
				for i = 0, 4 do
					local a = i / 5 * TAU + 0.7
					local to = base + f.V(math.cos(a), math.sin(a), 0) * (0.5 + 0.3 * ((i * 0.37) % 1)) * L
					if not S.near(to, base) then
						kit:bolt(
							base + UP * 0.03 * L,
							to + UP * 0.03 * L,
							C.YELLOW,
							0.01 * L,
							0.18,
							5,
							seed + i,
							8,
							hold,
							1
						)
					end
				end
				kit:light(f.A.nose, C.YELLOW, 8 * hold)
			end
			local u = seg(t, HIT1, HIT1 + 0.6)
			if u ~= nil then
				hit(f, u, C.YELLOW, 1, 209)
			end
		end,

		-- Wrath of Olympus (the Zeus Jackal's ★★★): its storm gathers over it as it rears, and the thunder answers its
		-- stamp; the storm rides over it on the gallop, striking the ground at its heels; it leaps, and as it lands the
		-- sky falls on the foes in three bolts, one after another, and runs out along the ground; it howls
		["creature_jackal_zeus_forge@olympus"] = function(f)
			local t, kit, L, H = f.t, f.kit, f.L, f.H
			local st = own(f)
			local seed = math.floor(t * 30)
			local roof = st.home + UP * 1.25 * H -- (higher is out of its opening shot)
			local gather = env(t, 0.45, 0.9, 1.4, 1.7)
			if gather > 0 then
				kit:cloud(roof, 0.5 * L * gather, STORM, 7, gather)
			end
			local u = seg(t, 0.92, 1.25)
			if u ~= nil then -- the thunder answers its stamp
				local a = 1 - u
				local paws = S.ground(f, (f.A.paw_l + f.A.paw_r) / 2)
				kit:bolt(roof, paws, C.YELLOW, 0.03 * L, 0.15, 7, seed, 10, a, 2)
				kit:shock(paws + UP * 0.08, (0.1 + 0.9 * ease(u)) * L, 0.02 * L, C.YELLOW, a)
				kit:light(paws, C.YELLOW, 10 * a)
			end
			local ride = env(t, 1.45, 1.7, HIT3, HIT3 + 0.5)
			local over = S.ground(f, f.A.back) + UP * 2.4 * H
			if ride > 0 then -- its storm rides over it, flickering inside
				kit:cloud(over, 0.6 * L * ride, STORM, 11, ride)
				kit:bolt(over - f.fwd * 0.3 * L, over + f.fwd * 0.3 * L, C.YELLOW, 0.012 * L, 0.2, 5, seed, 7, ride)
			end
			if t >= 1.5 and t < 2.9 and t - st.last >= 0.16 then -- and strikes at its heels
				st.last = t
				table.insert(st.prints, { p = S.ground(f, f.A.tail) - f.fwd * 0.2 * L, t = t, from = over })
			end
			for _, m in st.prints do
				local v = (t - m.t) / 0.22
				if v < 1 then
					kit:bolt(m.from, m.p, C.YELLOW, 0.025 * L, 0.15, 6, seed, 9, 1 - v, 1)
					kit:light(m.p, C.YELLOW, 6 * (1 - v))
				end
				local scorch = 1 - (t - m.t) / 1.2
				if scorch > 0 then
					kit:disc(m.p, 0.08 * L, C.YELLOW, 5, 0.7 * scorch)
				end
			end
			if t >= 1.45 and t < HIT3 then
				S.streak(f, st.trail, f.A.back, 8, 0.06 * L, C.YELLOW, 7, 0.6)
			end
			kit:aura(C.YELLOW, 0.1 * env(t, 0.9, 1.3, HIT3, HIT3 + 0.4))
			for i = 0, 2 do -- the sky falls
				local v = seg(t, HIT3 - 0.03 + 0.12 * i, HIT3 + 0.4 + 0.12 * i)
				if v ~= nil then
					local a = (1 - v) ^ 1.5
					local to = f.T + f.fwd * (i - 1) * 0.35 * L
					local from = to + UP * 5 * H + f.fwd * (1 - i) * 0.2 * L
					kit:bolt(from, to, C.YELLOW, 0.03 * L, 0.1, 9, seed + i, 10, a, 3)
					kit:beam(from, to, 0.035 * L * math.max(0.05, a), C.WHITE, 9, 0.6 * a)
					kit:disc(to + UP * 0.05, 0.3 * L, C.YELLOW, 5, 0.6 * a)
				end
			end
			u = seg(t, HIT3, HIT3 + 0.9)
			if u ~= nil then
				hit(f, u, C.YELLOW, 1.8, 211)
				for i = 0, 5 do -- and runs out along the ground (none across the shot)
					local a = i / 6 * TAU + 0.4
					local to = f.T + f.V(math.cos(a), math.sin(a), 0) * (0.7 + 0.4 * ((i * 0.37) % 1)) * L
					if not S.near(to, f.T) then
						kit:bolt(
							f.T + UP * 0.05 * L,
							to + UP * 0.03 * L,
							C.YELLOW,
							0.012 * L,
							0.18,
							6,
							seed + i,
							8,
							1 - u,
							1
						)
					end
				end
			end
			howl(f, 4.5, C.YELLOW)
		end,

		-- Carrion Pounce (the Raptor Jackal's middle book, decision 0190): a ring of light closes on the foe while it
		-- sinks and wriggles, then it comes down muzzle first and bone spikes burst up round the foe
		creature_jackal_dino_forge = function(f)
			local k, t = f.k, f.t
			f.kit:aura(C.AQUA, 0.18 * env(t, 0.2, 0.5, 0.85, 1.05))
			local u = seg(t, 0.25, S.IMPACT)
			if u ~= nil then
				f.kit:ring(f.T + UP * 0.05 * f.L, (2.2 - 1.6 * ease(u)) * k, 0.08 * k, C.AQUA, 7, 0.4 + 0.5 * u, UP)
			end
			S.impact(f, C.AQUA, 3.5, 61)
			local v = seg(t, S.IMPACT, S.IMPACT + 0.6)
			if v ~= nil then
				local rise = ease(math.min(1, v * 4)) * (1 - ease(math.max(0, 2 * v - 1)))
				for i = 0, 5 do
					local a = i / 6 * TAU
					local base = f.T + f.V(math.cos(a), math.sin(a), 0) * 0.8 * k
					f.kit:spike(base, base + UP * 1.1 * rise * f.H, 0.05 * f.L, C.WHITE, 0, 1)
				end
			end
		end,
	}
	-- (its Snap Bite and Pack Ambush are the Jackal's own, and so are their effects)
	for _, name in { "snapbite", "ambush" } do
		spells[`creature_jackal_dino_forge@{name}`] = spells[`creature_jackal_forge@{name}`]
	end
	return spells
end
