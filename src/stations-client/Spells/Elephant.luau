--!strict
-- The elephants' spells (magic.py's elephant and its variants). Drawn afresh each frame: see Spells.
return function(S: any)
	local C, Z, ease, seg, env = S.C, S.Z, S.ease, S.seg, S.env
	local TAU = S.TAU
	local bez = S.bez

	-- what the regular-attack looks (@fx1, @fx2) share: the clip's beats and a few shapes
	local HIT, END = 0.44, 0.9 -- the blow lands; everything is gone
	local STEEL, IVORY, ORCA = Color3.new(0.1, 0.08, 0.08), Color3.new(0.93, 0.88, 0.75), Color3.new(0.04, 0.06, 0.1)
	local function pop(u: number, hold: number): number -- up fast, held until `hold`, then down
		return ease(math.min(1, u * 5)) * (1 - ease(math.max(0, (u - hold) / (1 - hold))))
	end
	local function count(f: any, n: number): number -- more pieces on a better press
		return math.max(1, math.floor(n * f.power + 0.5))
	end
	local function wake(a: Vector3, c: Vector3, b: Vector3, x: number, n: number): { Vector3 } -- the curve behind x
		local pts = {}
		for i = 0, n - 1 do
			table.insert(pts, bez(a, c, b, math.max(0, x - i * 0.05)))
		end
		return pts
	end

	return {
		-- Titan Orb: rears with its trunk high, gathering a huge violet orb at its tip, then throws it with its trunk
		elephant = function(f)
			local k, t = f.k, f.t
			local tip = f.A.trunk
			local grow = seg(t, 0.25, 0.8)
			if grow ~= nil then
				local R = 1.5 * k * ease(grow)
				f.kit:orb(tip + Z(R * 0.6), R, C.VIOLET, 7, 1, nil, 5)
				for i = 0, 9 do -- sparks drawn in
					local a = i / 10 * TAU + t * 4
					local v = (t * 2.5 + i / 10) % 1
					f.kit:spark(
						tip + Z(R * 0.6) + f.V(math.cos(a), math.sin(a) * 0.5, math.sin(a)) * (1 - v) * 4 * k,
						0.14 * k,
						C.GOLD,
						8,
						v
					)
				end
			end
			S.flight(f, tip + Z(1.5 * k * 0.6), f.TC, 0.8, S.IMPACT, 2 * k, function(p: Vector3)
				f.kit:orb(p, 1.5 * k, C.VIOLET, 8, 1, nil, 5)
			end, { C.VIOLET, 1.4 * k })
			S.impact(f, C.VIOLET, 5, 37)
			local u = seg(t, S.IMPACT, S.IMPACT + 0.5)
			if u ~= nil then
				f.kit:orb(f.TC, (1.5 + 3.5 * ease(u)) * k, C.GOLD, 4, 0.5 * (1 - u), false)
			end
		end,

		-- Frozen Tomb: trumpets a swirl of frost, slams down and sends a line of ice spikes racing to the target,
		-- freezing it in a block of ice that shatters
		creature_elephant_frost_forge = function(f)
			local k, t = f.k, f.t
			local tip = f.A.trunk
			local breath = env(t, 0.3, 0.45, 0.72, 0.82)
			if breath > 0 then -- frost swirling off its raised trunk
				f.kit:vortex(tip, 0.8 * k, 3 * k, C.FROST, t, 3, 3, 0.5 * breath, nil, 0.1)
			end
			local base = S.ground(f, f.A.chest)
			for i = 0, 6 do -- a line of ice spikes racing to the target
				local t0 = 0.82 + (S.IMPACT - 0.82) * i / 6
				local u = seg(t, t0, t0 + 0.65)
				if u == nil then
					continue
				end
				local p = base:Lerp(f.T, (i + 0.5) / 7.5) + f.V(if i % 2 ~= 0 then 0.8 else -0.8, 0, 0) * k
				local h = (1.6 + 0.3 * i) * k * ease(math.min(1, u * 5)) * (1 - ease(math.max(0, (u - 0.6) / 0.4)))
				f.kit:spike(p, p + Z(h) + f.V(0, -0.4, 0) * k, 0.55 * k, C.FROST, 4, 0.85)
			end
			local u = seg(t, S.IMPACT, 1.55)
			if u ~= nil then -- the target frozen in a block of ice, which shatters
				if u < 0.55 then
					local g = ease(math.min(1, u * 5))
					f.kit:box(f.T + Z(2.6 * k), { 3.0 * k * g, 3.0 * k * g, 5.6 * k * g }, C.FROST, 1.5, 0.45)
				else
					local s = (u - 0.55) / 0.45
					for i = 0, 9 do
						local a = i / 10 * TAU
						local q = f.T
							+ f.V(math.cos(a), math.sin(a), 0) * (1.2 + 3 * s) * k
							+ Z((1 + (i % 3) * 1.6) * k + 2 * k * s - 3 * k * s * s)
						f.kit:diamond(q, 0.35 * k, 0.9 * k, C.FROST, 3, 1 - s, t * 8 + i)
					end
				end
			end
			S.impact(f, C.FROST, 4, 87)
		end,

		-- War Axe (SHANNON's, 2026-11-22, its effects toned down a little): the axe in its trunk grows into a huge axe
		-- of iron and fire, which it swings up over its head and brings down through the target, splitting the ground
		creature_elephant_war_forge = function(f)
			local k, t = f.k, f.t
			local IRON, HAFT = Color3.new(0.1, 0.08, 0.08), Color3.new(0.28, 0.15, 0.07)
			local pivot = f.A.trunk -- its trunk's grip
			local g = ease(math.clamp((t - 0.42) / 0.48, 0, 1)) -- how far it has grown: most of it in the swing
			local sc = 0.3 + 0.7 * g
			local bd = 3.4 * k -- how far the blade's edge stands off the haft, full grown
			local v = f.TC - pivot
			local full = math.sqrt(math.max(v.Magnitude ^ 2 - bd ^ 2, 1))
			local reach = k + (full - k) * g
			-- the angle (0 = straight up, + forward) at which the edge meets the target
			local hit = math.atan2(v:Dot(f.fwd), v.Y) - math.atan2(bd, full)
			local back = -1.25 -- raised behind its head, over its back
			local function d(a: number): Vector3 -- along the haft
				return f.V(0, -math.sin(a), math.cos(a))
			end
			local function s(a: number): Vector3 -- the way the edge faces (the swing)
				return f.V(0, -math.cos(a), -math.sin(a))
			end
			local form = env(t, 0.25, 0.4, 2, 3)
			local swing = seg(t, 0.76, S.IMPACT)
			local gone = seg(t, 1.12, 1.45)
			local a
			if t < 0.76 then
				a = 0.35 + (back - 0.35) * ease(math.clamp((t - 0.3) / 0.45, 0, 1)) -- drawn back over its head
			elseif swing ~= nil then
				a = back + (hit - back) * swing ^ 2.2 -- faster and faster
			else
				a = hit + 0.05 * ease(math.min(1, (t - S.IMPACT) / 0.1)) -- bites in a little further
			end
			local alpha = if t < 1.12 then form elseif gone ~= nil then 1 - gone else 0

			local rune = env(t, 0.2, 0.45, 0.8, 0.95) -- the war rune flares over its back
			local top = f.A.back + Z(1.5 * k)
			if rune > 0 then
				f.kit:circle(top, 2.6 * k * rune, C.EMBER, t * 3, 5, 0.7 * rune, 6)
				f.kit:light(top, C.EMBER, 3 * rune)
			end
			if t > 0.25 and t < 0.76 then -- embers stream from the rune into the axe as it grows
				for i = 0, 7 do
					local u = (t * 2.2 + i / 8) % 1
					local q = pivot + d(a) * reach * ((i % 6) / 6)
					f.kit:spark(top:Lerp(q, ease(u)), 0.12 * k, C.FIRE, 6, 0.7 * (1 - u) * form)
				end
			end

			if alpha > 0.01 then
				local hd = pivot + d(a) * reach -- the axe's head
				f.kit:tube({ pivot - d(a) * k * sc, hd + d(a) * k * sc }, 0.26 * k * sc, HAFT, 0, alpha) -- the haft
				for j = 0, 3 do -- iron bands with glowing runes
					local at = pivot + d(a) * (reach * (0.15 + 0.22 * j))
					f.kit:ring(at, 0.32 * k * sc, 0.09 * k * sc, C.EMBER, 4, alpha, d(a), nil, 10)
				end
				f.kit:spike(hd + d(a) * 0.8 * k * sc, hd + d(a) * 2.2 * k * sc, 0.4 * k * sc, IRON, 0, alpha) -- top
				f.kit:spike(hd - s(a) * 0.3 * k * sc, hd - s(a) * 1.8 * k * sc, 0.45 * k * sc, IRON, 0, alpha) -- back
				-- the blade: a great half moon off the haft, iron with a molten edge
				local re, span = 3.0 * k * sc, 0.95
				local c = hd + s(a) * (bd * sc - re)
				local edge = {}
				for i = 0, 14 do
					local x = -span + 2 * span * i / 14
					table.insert(edge, c + (s(a) * math.cos(x) + d(a) * math.sin(x)) * re)
				end
				local rim = { hd - d(a) * 0.8 * k * sc }
				for _, p in edge do
					table.insert(rim, p)
				end
				table.insert(rim, hd + d(a) * 0.8 * k * sc)
				local hub = hd + s(a) * 0.3 * k * sc
				for i = 1, #rim - 1 do
					f.kit:triangle(hub, rim[i], rim[i + 1], IRON, 0, alpha, 0.24 * k)
				end
				local hot = if swing ~= nil or t >= S.IMPACT then 1 else 0.6
				f.kit:tube(edge, 0.18 * k * sc, C.FIRE, 6 * hot, alpha, false, function(x: number)
					return 0.5 + 0.5 * math.sin(math.pi * x)
				end)
				local mark = hd + s(a) * 1.1 * k * sc -- a rune ring on the blade
				f.kit:ring(mark, 0.7 * k * sc, 0.08 * k * sc, C.EMBER, 4, 0.6 * alpha, f.V(1, 0, 0))
				if swing ~= nil then -- a sheet of fire behind the edge as it sweeps
					for _, sheet in { { 1.1, C.EMBER, 4, 0.3 }, { 0.45, C.YELLOW, 6, 0.35 } } do
						local pts = {}
						for i = 0, 9 do
							local ai = back + (hit - back) * math.max(0, swing - i * 0.07) ^ 2.2
							table.insert(pts, pivot + d(ai) * reach + s(ai) * bd)
						end
						f.kit:trail(pts, sheet[1] * k, sheet[2], sheet[3], sheet[4])
					end
				end
			end

			local u = seg(t, S.IMPACT, 1.55)
			if u ~= nil then -- the ground splits along the cut
				local split = ease(math.min(1, u * 4)) * (1 - ease(math.max(0, (u - 0.55) / 0.45)))
				local along = f.fwd * 3.5 * k * split
				f.kit:tube({ f.T - along + Z(0.05), f.T + along + Z(0.05) }, 0.25 * k, C.LAVA, 6, 0.8 * split)
				for i = 0, 5 do
					local side = if i % 2 ~= 0 then 1 else -1
					local q = f.T + f.fwd * (i - 2.5) * 1.3 * k * split + f.V(0.7 * side * k, 0, 0)
					f.kit:spike(q, q + Z(1.4 * k * split) + f.V(0.5 * side * k, 0, 0), 0.5 * k, C.ROCK, 0, 1)
				end
				f.kit:burst(f.TC, u, 14, 4 * k, C.EMBER, 93, 0.15 * k, 0.9)
			end
			if gone ~= nil then -- the axe bursts into embers
				f.kit:burst(pivot + d(a) * reach + s(a) * 1.2 * k, gone, 10, 3 * k, C.FIRE, 95, 0.13 * k, 1.2)
			end
			S.impact(f, C.FIRE, 4, 97)
		end,

		-- Dawnbreaker (the Sahara Mammoth): a sun wheel blazes over its back as a sun sigil turns under the target; it
		-- stamps, a line of sun spikes races along the ground, and two colossal tusks of light erupt either side of the
		-- target and cross over it
		creature_elephant_sahara_forge = function(f)
			local k, t = f.k, f.t
			local feet = S.ground(f, (f.A.paw_l + f.A.paw_r) / 2)
			local back = f.A.back -- the tip of the sun spike on its back
			f.kit:aura(C.GOLD, 0.2 * env(t, 0.1, 0.6, 0.9, 1.1), 5)
			local g = env(t, 0.1, 0.5, 0.95, 1.25)
			if g > 0 then -- a sun wheel blazes over its back and its tusks glow
				f.kit:ring(back, 1.5 * k * g, 0.1 * k, C.SUN, 9, g, f.V(0, 1, 0), nil, 24)
				for i = 0, 11 do
					local a = t * 2 + i / 12 * TAU
					local d = f.V(math.cos(a), 0.0, math.sin(a))
					local tip = back + d * (2.6 + 0.8 * (i % 2)) * k * g
					f.kit:spike(back + d * 1.6 * k * g, tip, 0.16 * k, C.YELLOW, 9, g)
				end
				f.kit:orb(f.A.nose, 0.45 * k * g, C.SUN, 8, g)
			end
			local s = env(t, 0.25, 0.7, 1.2, 1.5)
			if s > 0 then -- a sun sigil turns on the ground under the target, gems circling over it
				f.kit:circle(f.T, 3.4 * k * s, C.GOLD, t * 1.5, 6, 0.9 * s, 12)
				for i = 0, 3 do
					local a = t * 3 + i / 4 * TAU
					local p = f.TC + f.V(math.cos(a), math.sin(a), 0.0) * 2.6 * k + Z(1.5 * k)
					f.kit:diamond(p, 0.25 * k, 0.6 * k, C.VIOLET, 7, s, t * 6)
				end
			end
			local u = seg(t, 0.84, 1.3)
			if u ~= nil then -- it stamps: a shock rolls out from its feet and a line of sun spikes races to the target
				local run = ease(math.min(1, (t - 0.84) / (S.IMPACT - 0.84)))
				local sink = 1 - ease(math.max(0, (t - 1.05) / 0.25))
				local wide = (1 + 4 * ease(math.min(1, u * 2))) * k
				f.kit:shock(feet + Z(0.08), wide, 0.1 * k, C.SUN, 1 - math.min(1, u * 2))
				for i = 0, 8 do
					local v = (i + 1) / 10
					if v <= run and sink > 0 then
						local side = f.V(if i % 2 == 1 then 0.5 else -0.5, 0.0, 0.0) * k
						local p = feet:Lerp(f.T, v) + side
						local tip = p + side * 0.6 + Z((1.2 + 1.8 * v) * k * sink)
						f.kit:spike(p, tip, 0.35 * k, if i % 2 == 1 then C.GOLD else C.YELLOW, 8, sink)
					end
				end
			end
			u = seg(t, S.IMPACT, 1.55)
			if u ~= nil then
				local rise = ease(math.min(1, u * 3.5)) * (1 - ease(math.max(0, (u - 0.65) / 0.35)))
				if rise > 0 then -- two colossal tusks of light erupt either side of the target and cross over it
					local function taper(x: number): number
						return 1 - 0.92 * x
					end
					for _, sgn in { -1, 1 } do
						local pts = {}
						for j = 0, 10 do
							local a = j / 10 * 1.4
							local at = f.V(sgn * (3.2 - 4.2 * (1 - math.cos(a))), 0.0, 7.5 * math.sin(a))
							table.insert(pts, f.T + at * k * rise)
						end
						f.kit:tube(pts, 0.75 * k, C.SUN, 6, rise, nil, taper)
						f.kit:tube(pts, 0.85 * k, C.GOLD, 3, 0.35 * rise, nil, taper)
					end
					f.kit:light(f.TC, C.SUN, 14 * rise)
				end
				for i = 0, 11 do -- a starburst of rays
					local a = i / 12 * TAU
					local d = f.V(math.cos(a), math.sin(a), 0.35).Unit
					f.kit:spike(f.TC, f.TC + d * (1 + 6 * ease(u)) * k, 0.3 * k * (1 - u), C.YELLOW, 9, 1 - u)
				end
				f.kit:shock(f.T + Z(0.08), (1 + 8 * ease(u)) * k, 0.1 * k, C.VIOLET, 1 - u)
				for i = 0, 7 do -- gems fly up and out
					local a = i / 8 * TAU + 0.4
					local p = f.TC
						+ f.V(math.cos(a), math.sin(a), 0.0) * 2.2 * k * (0.4 + ease(u))
						+ Z((5 * u - 4 * u * u) * k)
					f.kit:diamond(p, 0.3 * k, 0.7 * k, C.VIOLET, 7, 1 - u, u * 9)
				end
			end
			S.impact(f, C.SUN, 6, 93)
		end,

		-- Tusk heave (the Sahara Mammoth's regular attack; the hit at 0.44 s): its tusks glow as it drives in, the ground
		-- breaks into stone spikes under the target and a crescent of sunlight follows the tusks up
		["creature_elephant_sahara_forge@attack"] = function(f)
			local k, t = f.k, f.t
			local g = env(t, 0.15, 0.3, 0.5, 0.65)
			if g > 0 then
				f.kit:orb(f.A.nose, 0.4 * k * g, C.SUN, 8, g)
			end
			local u = seg(t, 0.38, 0.85)
			if u ~= nil then
				local rise = ease(math.min(1, u * 4)) * (1 - ease(math.max(0, (u - 0.55) / 0.45)))
				for i = -2, 2 do
					local p = f.T + f.V(0.9 * i, 0.0, 0.0) * k
					local tip = p + Z((1.4 + 0.8 * (2 - math.abs(i))) * k * rise)
					f.kit:spike(p, tip, 0.4 * k, if i % 2 == 0 then C.GOLD else C.SAND, 3, rise)
				end
				local at = f.TC + Z((-1 + 3 * ease(u)) * k)
				f.kit:crescent(at, 2.6 * k, 0.5 * k, C.SUN, f.V(1, 0, 0), f.V(0, -0.5, 1), 8, 1 - u)
				f.kit:shock(f.T + Z(0.08), (0.5 + 4 * ease(u)) * k, 0.08 * k, C.VIOLET, 1 - u)
				f.kit:burst(f.TC, u, 10, 3 * k, C.SAND, 37, 0.12 * k)
			end
		end,

		-- Tail Smash: swings its spiked tail round; a wave of bone spikes erupts along the ground to the target
		creature_elephant_dino_forge = function(f)
			local k, t = f.k, f.t
			local BONE = Color3.new(0.93, 0.88, 0.75)
			local from = S.ground(f, f.mid) + f.fwd * (f.L * 0.5)
			local g = env(t, 0.5, 0.65, 0.8, 0.92)
			if g > 0 then -- the sweep of the tail
				f.kit:crescent(f.A.tail, 2.2 * k, 0.3 * k, BONE, Vector3.yAxis, f.fwd, 4, g)
			end
			for i = 0, 7 do -- each spike a little later and a little bigger; the last comes up under the target
				local at = 0.7 + i * 0.03
				local u = seg(t, at, at + 0.6)
				if u ~= nil then
					local h = math.max(0.05, ease(math.min(1, u * 5)) * (1 - ease(math.max(0, (u - 0.6) / 0.4))))
					local p = from:Lerp(f.T, (i + 1) / 8) + f.V(((i % 2) * 2 - 1) * 0.5, 0, 0) * k
					local size = (1.2 + 0.25 * i) * k
					f.kit:spike(
						p - Z(0.2 * k),
						p + Z(h * size * 2) + f.fwd * (0.4 * size * h),
						0.35 * size,
						BONE,
						0.5,
						1
					)
				end
			end
			S.impact(f, BONE, 4, 109)
		end,

		-- Regular-attack looks (concepts, two per elephant; the blow lands at 0.44 s and all is gone by 0.9 s) --------

		-- Titan Stomp: violet gathers under its chest as a rune ring opens under the target; it stamps, and a ring of
		-- stone slabs is thrown up round the target as rings roll out and a violet pillar stands for a moment
		["creature_elephant_forge@fx1"] = function(f)
			local k, t = f.k * f.power, f.t
			local feet = S.ground(f, f.A.chest)
			local w = seg(t, 0.05, HIT)
			if w ~= nil then
				f.kit:converge(f.A.chest, 2.5 * k, C.VIOLET, w)
				f.kit:orb(feet + Z(0.6 * k), 0.7 * k * ease(w), C.VIOLET, 7, 0.8)
				f.kit:circle(f.T, 4 * k * ease(w), C.VIOLET, t * 2, 5, 0.6 * w, 8)
			end
			local u = seg(t, HIT, END)
			if u ~= nil then
				local v = math.clamp(u * 1.6 - 0.25, 0, 1)
				f.kit:shock(f.T + Z(0.12), (1 + 5.5 * ease(v)) * k, 0.14 * k, C.GOLD, if v > 0 then 1 - v else 0)
				local up = pop(u, 0.5)
				for i = 0, 9 do -- the slabs, every other one lit violet
					local a = i / 10 * TAU + 0.3
					local dir = f.V(math.cos(a), math.sin(a), 0)
					local p = f.T + dir * 3.2 * k
					local tip = p + dir * (1.2 * k * up) + Z((2.2 + 1.2 * (i % 3)) * k * up)
					local lit = i % 2 == 1
					f.kit:spike(
						p - Z(0.3 * k),
						tip,
						0.8 * k,
						if lit then C.VIOLET else C.ROCK,
						if lit then 5 else 0,
						up
					)
				end
				f.kit:beam(f.T, f.T + Z(f.sky * up), 1.1 * k * (1 - u), C.VIOLET, 7, 0.6 * (1 - u))
				f.kit:burst(f.T + Z(0.5 * k), u, count(f, 16), 6 * k, C.GOLD, 41, 0.2 * k, 1.2)
				S.hit(f, u, C.VIOLET, 1.4, 43)
			end
		end,

		-- Trunk Hammer: a violet orb swells over its trunk, then arcs high and comes down on the target like a hammer,
		-- bursting into an upright gold ring and violet rays
		["creature_elephant_forge@fx2"] = function(f)
			local k, t = f.k * f.power, f.t
			local from = f.A.trunk + Z(2 * k)
			local over = (from + f.TC) / 2 + Z(f.sky * 0.8)
			local R = 1.4 * k
			local w = seg(t, 0.05, 0.3)
			if w ~= nil then
				f.kit:orb(from, R * ease(w), C.VIOLET, 7, 1, nil, 5)
				f.kit:converge(from, 3 * k, C.GOLD, w)
			end
			local x = seg(t, 0.3, HIT)
			if x ~= nil then -- thrown: slow off the trunk, fast onto the target
				x = x ^ 1.8
				f.kit:orb(bez(from, over, f.TC, x), R, C.VIOLET, 8, 1, nil, 6)
				f.kit:trail(wake(from, over, f.TC, x, 8), 1.6 * k, C.VIOLET, 5, 0.55)
			end
			local u = seg(t, HIT, END)
			if u ~= nil then
				f.kit:orb(f.TC, (1.4 + 3.6 * ease(u)) * k, C.VIOLET, 5, 0.6 * (1 - u), false)
				f.kit:ring(f.TC, (1 + 5 * ease(u)) * k, 0.25 * k * (1 - u), C.GOLD, 8, 1 - u, f.right, nil, 16)
				for i = 0, 7 do -- rays in the upright plane, so a side-on camera sees them whole
					local a = i / 8 * TAU + 0.2
					local d = f.V(0, math.cos(a), math.sin(a))
					f.kit:spike(f.TC + d * k, f.TC + d * (2 + 6 * ease(u)) * k, 0.45 * k * (1 - u), C.VIOLET, 8, 1 - u)
				end
				f.kit:burst(f.TC, u, count(f, 14), 6 * k, C.GOLD, 47, 0.18 * k, 0.8)
				S.hit(f, u, C.GOLD, 1.3, 49)
			end
		end,

		-- Icicle Fall: a frost ring opens in the sky over the target and seven giant icicles drop out of it, the
		-- biggest in the middle; they stand in the ground, then shatter into shards
		["creature_elephant_frost_forge@fx1"] = function(f)
			local k, t = f.k * f.power, f.t
			local top = f.T + Z(f.sky)
			local g = env(t, 0.05, 0.25, 0.5, 0.7)
			if g > 0 then
				f.kit:ring(top, 3.4 * k * g, 0.16 * k, C.FROST, 6, g, nil, nil, 16)
				f.kit:vortex(f.A.trunk, 0.6 * k, 2.2 * k, C.FROST, t, 3, 3, 0.4 * g, nil, 0.1)
			end
			local u = seg(t, HIT, END)
			for i = 0, 6 do
				local land = HIT + i * 0.02
				local a = i / 6 * TAU
				local p = if i == 0 then f.T else f.T + f.V(math.cos(a), math.sin(a), 0) * 2.6 * k
				local len = (if i == 0 then 6 else 3.6) * k
				local fall = seg(t, land - 0.2, land)
				local h = if fall ~= nil then f.sky * (1 - fall * fall) elseif t > land and t < 0.7 then 0 else -1
				if h >= 0 then
					local fat = (if i == 0 then 1.1 else 0.65) * k
					f.kit:spike(p + Z(h + len), p + Z(h - 0.3 * k), fat, C.FROST, 4, 0.9)
				end
			end
			if u ~= nil then
				f.kit:disc(f.T, (1 + 5 * ease(u)) * k, C.FROST, 3, 0.45 * (1 - u))
				local s = seg(t, 0.7, END)
				if s ~= nil then -- the shards
					for i = 0, count(f, 12) - 1 do
						local a = i / 12 * TAU
						local q = f.T
							+ f.V(math.cos(a), math.sin(a), 0) * (1.5 + 4 * s) * k
							+ Z((1 + (i % 3) * 1.8) * k + 3 * k * s - 4 * k * s * s)
						f.kit:diamond(q, 0.4 * k, 1.1 * k, C.FROST, 4, 1 - s, t * 9 + i)
					end
				end
				S.hit(f, u, C.FROST, 1.3, 53)
			end
		end,

		-- Winter Crest: frost swirls off its trunk; on the blow a towering six-armed snowflake of ice flashes open
		-- upright behind the target as a crown of ice blades bursts out of the ground round it in a cloud of snow
		["creature_elephant_frost_forge@fx2"] = function(f)
			local k, t = f.k * f.power, f.t
			local w = env(t, 0.05, 0.2, 0.4, 0.5)
			if w > 0 then
				f.kit:vortex(f.A.trunk, 1.0 * k, 3 * k, C.FROST, t, 3, 4, 0.5 * w, nil, 0.12)
				f.kit:converge(f.A.nose, 2.4 * k, C.SILVER, seg(t, 0.05, HIT))
			end
			local u = seg(t, HIT, END)
			if u ~= nil then
				local open = pop(u, 0.45)
				local c = f.TC + Z(1.5 * k)
				local R = 5 * k * open
				if open > 0.02 then
					for i = 0, 5 do -- the snowflake: six arms, each with two barbs
						local a = i / 6 * TAU + u * 0.6
						local d = f.V(0, math.cos(a), math.sin(a))
						f.kit:beam(c, c + d * R, 0.2 * k, C.FROST, 8, open)
						for _, sgn in { -1, 1 } do
							local b = a + sgn * 1.05
							local e = f.V(0, math.cos(b), math.sin(b))
							f.kit:beam(c + d * R * 0.55, c + d * R * 0.55 + e * R * 0.32, 0.13 * k, C.SILVER, 8, open)
						end
						f.kit:diamond(c + d * R, 0.3 * k, 0.8 * k, C.WHITE, 6, open, 0, d)
					end
					for i = 0, 7 do -- the crown of ice blades
						local a = i / 8 * TAU + 0.4
						local dir = f.V(math.cos(a), math.sin(a), 0)
						local p = f.T + dir * 2.4 * k
						local tip = p + dir * 1.6 * k * open + Z((3 + (i % 2) * 1.4) * k * open)
						f.kit:spike(p - Z(0.2 * k), tip, 0.6 * k, C.FROST, 4, 0.85 * open)
					end
				end
				f.kit:cloud(f.T + Z(0.8 * k), (2 + 3 * ease(u)) * k, C.WHITE, 59, 0.5 * (1 - u), 0.5)
				f.kit:burst(f.TC, u, count(f, 14), 5 * k, C.WHITE, 61, 0.16 * k, 0.6)
				S.hit(f, u, C.FROST, 1.3, 63)
			end
		end,

		-- Ember Cleave: fire runs up its trunk axe under a war rune; the chop throws a huge upright crescent of fire
		-- through the target and on past it, leaving a burning cut hanging in the air and iron shards flying
		["creature_elephant_war_forge@fx1"] = function(f)
			local k, t = f.k * f.power, f.t
			local grip = f.A.trunk
			local w = env(t, 0.05, 0.25, 0.4, 0.5)
			if w > 0 then
				f.kit:circle(f.A.back + Z(1.5 * k), 2.2 * k * w, C.EMBER, t * 3, 5, 0.6 * w, 6)
				f.kit:orb(grip, 0.8 * k * w, C.FIRE, 7, w)
				f.kit:beam(grip, grip + Z(3.5 * k * w), 0.3 * k, C.FIRE, 7, 0.7 * w)
			end
			local go = seg(t, 0.34, END)
			if go ~= nil then -- the crescent: off the axe, through the target at the blow, on past it
				local far = f.TC + f.fwd * 6 * k
				local x = (t - 0.34) / (HIT - 0.34)
				local p = if x < 1 then grip:Lerp(f.TC, x * x) else f.TC:Lerp(far, ease((x - 1) / 4.6))
				local fade = if x < 1 then x else 1 - ease((x - 1) / 4.6)
				local size = (2 + 2.5 * math.min(1, x)) * k
				f.kit:crescent(p, size, 1.1 * k, C.EMBER, f.right, f.fwd, 6, 0.8 * fade)
				f.kit:crescent(p + f.fwd * 0.3 * k, size * 0.8, 0.5 * k, C.YELLOW, f.right, f.fwd, 8, fade)
			end
			local u = seg(t, HIT, END)
			if u ~= nil then
				local cut = pop(u, 0.4)
				local slant = f.V(0, 0.45, 1) * 4.5 * k -- the cut: from high behind the target to low before it
				f.kit:tube(
					{ f.TC + slant, f.TC, f.TC - slant },
					0.3 * k * cut,
					C.LAVA,
					8,
					cut,
					false,
					function(v: number)
						return math.sin(math.pi * v)
					end
				)
				for i = 0, count(f, 6) - 1 do -- iron shards
					local a = i / 6 * TAU + 0.5
					local q = f.TC + f.V(0.5 * math.cos(a), math.cos(a), math.sin(a)) * (1 + 5 * ease(u)) * k
					f.kit:diamond(q, 0.3 * k, 1.0 * k, STEEL, 0, 1 - u, t * 10 + i)
				end
				f.kit:burst(f.TC, u, count(f, 18), 6 * k, C.EMBER, 67, 0.16 * k, 1)
				S.hit(f, u, C.FIRE, 1.3, 69)
			end
		end,

		-- Iron Rain: a war rune burns under the target and six iron blades fall out of the sky on trails of fire,
		-- one after another, to stand in a ring round it; then they burst into embers
		["creature_elephant_war_forge@fx2"] = function(f)
			local k, t = f.k * f.power, f.t
			local rune = env(t, 0.05, 0.3, 0.6, END)
			if rune > 0 then
				f.kit:circle(f.T, 3.6 * k * rune, C.EMBER, -t * 2, 6, 0.8 * rune, 6)
				f.kit:orb(f.A.trunk, 0.5 * k * rune, C.FIRE, 7, rune)
			end
			local slope = Z(f.sky) + f.V(0, 5, 0) * k -- they come in from over its own head
			for i = 0, 5 do
				local land = HIT + i * 0.03
				local a = i / 6 * TAU + 0.5
				local p = if i == 0 then f.T else f.T + f.V(math.cos(a), math.sin(a), 0) * 2.6 * k
				local lean = slope.Unit
				local fall = seg(t, land - 0.2, land)
				local stuck = seg(t, land, 0.72)
				if fall ~= nil or stuck ~= nil then
					local at = if fall ~= nil then p + slope * (1 - fall * fall) else p
					f.kit:spike(at + lean * 4.2 * k, at - lean * 0.4 * k, 0.55 * k, STEEL, 0, 1)
					f.kit:ring(at + lean * 3 * k, 0.5 * k, 0.1 * k, C.EMBER, 5, 1, lean, nil, 8)
					if fall ~= nil then
						f.kit:beam(at + lean * 4 * k, at + lean * 10 * k, 0.4 * k, C.FIRE, 6, 0.5)
					end
				end
				local out = seg(t, 0.72, END)
				if out ~= nil then
					f.kit:burst(p + lean * 2 * k, out, 5, 3 * k, C.FIRE, 71 + i, 0.14 * k, 1.2)
				end
			end
			local u = seg(t, HIT, END)
			if u ~= nil then
				f.kit:disc(f.T, (1 + 4 * ease(u)) * k, C.LAVA, 4, 0.4 * (1 - u))
				f.kit:burst(f.TC, u, count(f, 12), 5 * k, C.EMBER, 79, 0.16 * k, 1)
				S.hit(f, u, C.EMBER, 1.3, 81)
			end
		end,

		-- Bone Cage: amber cracks spread under the target, then giant ribs erupt either side and snap shut over it
		-- under a spine of bone, before crumbling in a burst of bone shards and embers
		["creature_elephant_dino_forge@fx1"] = function(f)
			local k, t = f.k * f.power, f.t
			local w = env(t, 0.05, 0.3, 0.5, 0.7)
			if w > 0 then
				for i = 0, 6 do -- the cracks
					local a = i / 7 * TAU + 0.2
					local dir = f.V(math.cos(a), math.sin(a), 0)
					f.kit:beam(
						f.T + Z(0.06),
						f.T + Z(0.06) + dir * (2 + (i % 3)) * 1.5 * k * w,
						0.12 * k,
						C.AMBER,
						6,
						w
					)
				end
				f.kit:converge(f.A.chest, 2.2 * k, C.AMBER, seg(t, 0.05, HIT))
			end
			local rise = ease(math.clamp((t - 0.32) / (HIT - 0.32), 0, 1)) * (1 - ease(math.max(0, (t - 0.68) / 0.2)))
			if rise > 0.02 then
				local function taper(v: number): number
					return 1 - 0.85 * v
				end
				local ridge = {}
				for j = 0, 3 do
					local along = f.fwd * (j - 1.5) * 1.5 * k
					for _, sgn in { -1, 1 } do
						local pts = {}
						for n = 0, 7 do
							local a = n / 7 * 1.5
							local at = f.V(sgn * (3 - 3.2 * (1 - math.cos(a))), -0.25 * n / 7, 5.8 * math.sin(a))
							table.insert(pts, f.T + along + at * k * rise)
						end
						f.kit:tube(pts, 0.5 * k, IVORY, 0.5, 1, false, taper)
					end
					table.insert(ridge, f.T + along + f.V(0, -0.25, 5.8) * k * rise)
				end
				f.kit:tube(ridge, 0.4 * k, IVORY, 0.5, 1)
				f.kit:orb(f.TC, 1.6 * k * rise, C.AMBER, 5, 0.35 * rise, false)
			end
			local u = seg(t, HIT, END)
			if u ~= nil then
				local s = seg(t, 0.66, END)
				if s ~= nil then -- it crumbles
					for i = 0, count(f, 10) - 1 do
						local a = i / 10 * TAU
						local q = f.TC
							+ f.V(math.cos(a), math.sin(a), 0) * (1.5 + 3.5 * s) * k
							+ Z(((i % 3) * 1.5 + 2 * s - 5 * s * s) * k)
						f.kit:diamond(q, 0.3 * k, 1.2 * k, IVORY, 0.5, 1 - s, t * 8 + i)
					end
				end
				f.kit:burst(f.TC, u, count(f, 14), 5 * k, C.EMBER, 83, 0.14 * k, 1)
				S.hit(f, u, C.AMBER, 1.3, 85)
			end
		end,

		-- Extinction Fall: a target ring closes on the foe as a burning rock studded with bone falls out of the sky
		-- over the elephant's head; it lands in a crater of thrown-up stone, a dome of fire and a pool of lava
		["creature_elephant_dino_forge@fx2"] = function(f)
			local k, t = f.k * f.power, f.t
			local from = f.T + Z(f.sky * 1.2) + f.V(0, 7, 0) * k
			local to = f.T + Z(1.2 * k)
			local x = seg(t, 0.1, HIT)
			if x ~= nil then
				f.kit:ring(f.T + Z(0.1), (5.5 - 4 * x) * k, 0.12 * k, C.AMBER, 6, x, nil, nil, 16)
				x = x * x
				local p = from:Lerp(to, x)
				f.kit:ball(p, 1.4 * k, C.ROCK, 0, 1)
				f.kit:orb(p, 1.9 * k, C.EMBER, 5, 0.45, false)
				for i = 0, 4 do -- bone spikes sticking out of it
					local a = i / 5 * TAU + t * 5
					local d = f.V(0.4, math.cos(a), math.sin(a)).Unit
					f.kit:spike(p + d * 1.0 * k, p + d * 2.4 * k, 0.35 * k, IVORY, 0.5, 1)
				end
				f.kit:trail(wake(from, (from + to) / 2, to, x, 8), 2.2 * k, C.FIRE, 5, 0.5)
			end
			local u = seg(t, HIT, END)
			if u ~= nil then
				local up = pop(u, 0.5)
				for i = 0, 8 do -- the crater's rim
					local a = i / 9 * TAU
					local dir = f.V(math.cos(a), math.sin(a), 0)
					local p = f.T + dir * 2.8 * k
					f.kit:spike(p - Z(0.3 * k), p + (dir * 1.8 + Z(1.6 + (i % 2))) * k * up, 0.75 * k, C.ROCK, 0, up)
				end
				f.kit:orb(f.T + Z(k), (1.5 + 3.5 * ease(u)) * k, C.EMBER, 5, 0.6 * (1 - u), false)
				f.kit:disc(f.T, (1 + 3.5 * ease(u)) * k, C.LAVA, 5, 0.6 * (1 - u))
				f.kit:burst(f.T + Z(k), u, count(f, 20), 7 * k, C.FIRE, 89, 0.2 * k, 1.4)
				S.hit(f, u, C.AMBER, 1.5, 91)
			end
		end,

		-- Breach Slam: a great orca of water leaps out of the ground before the elephant, arcs over and dives onto the
		-- target, which vanishes in a crown of water spouts and spray
		["creature_elephant_ocean_forge@fx1"] = function(f)
			local k, t = f.k * f.power, f.t
			local from = S.ground(f, f.A.nose)
			local over = (from + f.TC) / 2 + Z(f.sky * 0.7)
			local x = seg(t, 0.12, HIT)
			if x ~= nil then
				x = x ^ 1.4
				local body = wake(from, over, f.TC, x, 6)
				local head, neck = body[1], body[3]
				f.kit:tube(body, 1.2 * k, ORCA, 0, 1, false, function(v: number)
					return 0.25 + 0.75 * math.sin(math.pi * math.min(1, v + 0.25))
				end)
				f.kit:ball(head - Z(0.4 * k), 0.75 * k, C.WHITE, 1, 1) -- its white belly
				if (neck - head).Magnitude > 1e-3 then -- its fin, standing off its back
					f.kit:triangle(neck, neck:Lerp(body[5], 0.6), neck + Z(2.2 * k), ORCA, 0, 1, 0.2 * k)
				end
				f.kit:trail(wake(from, over, f.TC, math.max(0, x - 0.2), 8), 2 * k, C.SEA, 4, 0.45)
				f.kit:burst(from, seg(t, 0.12, 0.5), count(f, 10), 4 * k, C.AQUA, 95, 0.16 * k, 1.5)
				f.kit:ring(from + Z(0.08), (0.5 + 4 * x) * k, 0.12 * k, C.AQUA, 5, 1 - x, nil, nil, 12)
			end
			local u = seg(t, HIT, END)
			if u ~= nil then
				local up = pop(u, 0.45)
				for i = 0, 9 do -- the crown of spouts
					local a = i / 10 * TAU
					local dir = f.V(math.cos(a), math.sin(a), 0)
					local p = f.T + dir * 2.4 * k
					local tip = p + dir * 2 * k * up + Z((3.5 + (i % 2) * 1.5) * k * up)
					f.kit:spike(p, tip, 0.6 * k, if i % 2 == 0 then C.SEA else C.AQUA, 4, 0.8 * up)
				end
				f.kit:orb(f.TC, (1.5 + 3 * ease(u)) * k, C.SEA, 4, 0.5 * (1 - u), false)
				f.kit:burst(f.TC, u, count(f, 20), 7 * k, C.WHITE, 97, 0.18 * k, 1.5)
				S.hit(f, u, C.AQUA, 1.4, 99)
			end
		end,

		-- Maelstrom Spout: a whirlpool turns under the target with black fins circling in it; on the blow a towering
		-- waterspout bursts up through the target and the fins are flung out
		["creature_elephant_ocean_forge@fx2"] = function(f)
			local k, t = f.k * f.power, f.t
			local pool = env(t, 0.05, 0.3, 0.6, END)
			local u = seg(t, HIT, END)
			if pool > 0 then
				f.kit:disc(f.T, 4.2 * k * pool, C.SEA, 2, 0.35 * pool)
				for i = 0, 2 do -- the whirlpool's arms
					local a = t * (7 + 2 * i) + i * 2.1
					local shade = if i == 0 then C.SEA elseif i == 1 then C.AQUA else C.WHITE
					f.kit:ring(f.T + Z(0.1), (4 - 1.1 * i) * k * pool, 0.16 * k, shade, 5, pool, nil, { a, a + 4 }, 16)
				end
				local out = if u ~= nil then ease(u) else 0
				for i = 0, 2 do -- the fins, flung out and up on the blow
					local a = t * 5 + i / 3 * TAU
					local dir = f.V(math.cos(a), math.sin(a), 0)
					local side = f.V(-math.sin(a), math.cos(a), 0)
					local p = f.T + dir * (2.8 + 3 * out) * k + Z((6 * out - 6 * out * out) * k)
					f.kit:triangle(
						p - side * k,
						p + side * 0.8 * k,
						p + Z(2 * k) - side * 0.6 * k,
						ORCA,
						0,
						pool,
						0.2 * k
					)
				end
				f.kit:converge(f.A.trunk, 2 * k, C.AQUA, seg(t, 0.05, HIT))
			end
			if u ~= nil then
				local up = pop(u, 0.5)
				local tall = f.sky * 0.9 * up
				if up > 0.02 then
					f.kit:beam(f.T, f.T + Z(tall), 1.3 * k * (1 - 0.5 * u), C.SEA, 5, 0.6 * up)
					f.kit:vortex(f.T, 2.6 * k, tall, C.AQUA, t, 3, 5, 0.8 * up, 3, 0.28 * k)
					f.kit:orb(f.T + Z(tall), 1.6 * k * up, C.WHITE, 4, 0.5 * up, false)
				end
				f.kit:burst(f.T + Z(tall), u, count(f, 16), 6 * k, C.WHITE, 101, 0.18 * k, 0.2)
				S.hit(f, u, C.SEA, 1.4, 103)
			end
		end,

		-- Dawn Pillar: a sun forms high over the target, its rays turning, above a gold sigil on the ground; on the
		-- blow a colossal pillar of sunlight comes down through the target, rings climbing it and gems flying out
		["creature_elephant_sahara_forge@fx1"] = function(f)
			local k, t = f.k * f.power, f.t
			local top = f.T + Z(f.sky)
			local g = env(t, 0.05, 0.3, 0.38, HIT)
			if g > 0 then
				f.kit:orb(top, 1.3 * k * g, C.SUN, 9, g, nil, 6 * g)
				f.kit:ring(top, 2.6 * k * g, 0.12 * k, C.SUN, 9, g, nil, nil, 16)
				for i = 0, 9 do
					local a = t * 3 + i / 10 * TAU
					local d = f.V(math.cos(a), math.sin(a), 0)
					f.kit:spike(top + d * 2.8 * k * g, top + d * (4 + (i % 2)) * k * g, 0.2 * k, C.YELLOW, 9, g)
				end
				f.kit:circle(f.T, 3.6 * k * g, C.GOLD, t * 1.5, 6, 0.8 * g, 8)
				f.kit:orb(f.A.nose, 0.45 * k * g, C.SUN, 8, g)
				if t < HIT then -- a thread of light marks where it will fall
					f.kit:beam(top, f.T, 0.06 * k, C.YELLOW, 8, 0.4 * g)
				end
			end
			local u = seg(t, HIT, END)
			if u ~= nil then
				local wide = 2.6 * k * (1 - 0.7 * ease(u))
				f.kit:beam(f.T, top, wide, C.YELLOW, 9, 1 - u)
				f.kit:beam(f.T, top, wide * 1.35, C.GOLD, 4, 0.35 * (1 - u), false)
				for i = 0, 2 do -- rings climbing the pillar
					local v = (u * 1.4 + i / 3) % 1
					f.kit:ring(f.T + Z(f.sky * v), wide * 1.7, 0.12 * k, C.SUN, 8, (1 - u) * (1 - v), nil, nil, 8)
				end
				for i = 0, count(f, 5) - 1 do -- gems fly up and out
					local a = i / 6.5 * TAU + 0.4
					local p = f.TC
						+ f.V(math.cos(a), math.sin(a), 0) * (2 + 5 * ease(u)) * k
						+ Z((6 * u - 5 * u * u) * k)
					f.kit:diamond(p, 0.35 * k, 0.8 * k, C.VIOLET, 7, 1 - u, u * 9)
				end
				f.kit:ring(f.T + Z(0.14), (1 + 9 * ease(u)) * k, 0.2 * k, C.VIOLET, 3, 1 - u, nil, nil, 16)
				f.kit:light(f.TC, C.SUN, 14 * (1 - u))
				S.hit(f, u, C.SUN, 1.6, 105)
			end
		end,

		-- Sunwheel Crush: the sun wheel lifts off its back, spinning, and is hurled in a high arc to saw down into the
		-- target, scoring a line of light along the ground; then it breaks into a starburst of rays
		["creature_elephant_sahara_forge@fx2"] = function(f)
			local k, t = f.k * f.power, f.t
			local from = f.A.back + Z(2.5 * k)
			local over = (from + f.TC) / 2 + Z(f.sky * 0.6)
			local grind = 0.6 -- it saws at the target until then
			local x = math.clamp((t - 0.26) / (HIT - 0.26), 0, 1) ^ 2
			local g = env(t, 0.05, 0.25, grind - 0.04, grind)
			if g > 0 then
				local c = bez(from, over, f.TC, x)
				local R = 2.4 * k * g
				f.kit:ring(c, R, 0.24 * k, C.SUN, 9, g, f.right, nil, 16)
				f.kit:ring(c, R * 0.55, 0.12 * k, C.GOLD, 7, g, f.right, nil, 12)
				f.kit:orb(c, 0.6 * k * g, C.SUN, 9, g, nil, 6 * g)
				for i = 0, 11 do -- its rays, turning in the upright plane
					local a = -t * 16 + i / 12 * TAU
					local d = f.V(0, math.cos(a), math.sin(a))
					f.kit:spike(c + d * R, c + d * R * (1.45 + 0.2 * (i % 2)), 0.22 * k, C.YELLOW, 9, g)
				end
				if x > 0 and x < 1 then
					f.kit:trail(wake(from, over, f.TC, x, 8), 1.8 * k, C.GOLD, 5, 0.5)
				end
			end
			local u = seg(t, HIT, END)
			if u ~= nil then
				local score = pop(u, 0.5)
				local line = f.fwd * 5 * k * score
				f.kit:tube({ f.T - line + Z(0.1), f.T + line + Z(0.1) }, 0.22 * k, C.YELLOW, 8, score)
				if t < grind then -- sparks thrown back off the wheel
					f.kit:burst(f.T + Z(0.5 * k), seg(t, HIT, grind), count(f, 12), 5 * k, C.YELLOW, 107, 0.14 * k, 1.6)
				end
				local b = seg(t, grind, END)
				if b ~= nil then -- the starburst
					for i = 0, 11 do
						local a = i / 12 * TAU + 0.26
						local d = f.V(0.25 * math.cos(a * 3), math.cos(a), math.sin(a)).Unit
						local long = (2 + 7 * ease(b)) * k * (if i % 2 == 0 then 1 else 0.65)
						f.kit:spike(
							f.TC,
							f.TC + d * long,
							0.4 * k * (1 - b),
							if i % 2 == 0 then C.SUN else C.YELLOW,
							9,
							1 - b
						)
					end
					for i = 0, count(f, 6) - 1 do
						local a = i / 6 * TAU
						local p = f.TC + f.V(math.cos(a), math.sin(a), 0.6) * (1.5 + 5 * ease(b)) * k
						f.kit:diamond(p, 0.3 * k, 0.75 * k, C.VIOLET, 7, 1 - b, b * 9)
					end
					f.kit:ring(f.T + Z(0.14), (1 + 8 * ease(b)) * k, 0.2 * k, C.VIOLET, 3, 1 - b, nil, nil, 16)
				end
				f.kit:light(f.TC, C.SUN, 12 * (1 - u))
				S.hit(f, u, C.SUN, 1.5, 109)
			end
		end,
	}
end
