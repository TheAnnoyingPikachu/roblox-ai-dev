--!strict
-- The lions' spells (magic.py's lion and its variants). Drawn afresh each frame: see Spells.
return function(S: any)
	local C, Z, ease, seg, env = S.C, S.Z, S.ease, S.seg, S.env
	local TAU = S.TAU

	-- the staged power attacks' (STATION-272): their books' hits, which the server times its hits by
	local POUNCE, SUNFALL = 19 / 24, 82 / 24
	local UP = Vector3.yAxis
	-- STATION-279's (the Lion, the Moon Lion, the Shadow Lion): every ★ and ★★★ book hits on these
	local HIT1, HIT3 = POUNCE, SUNFALL
	local own, prints, hit = S.own, S.prints, S.hit
	-- three claw marks raked down through the foe, leaning toward the lion (`lean` 1) or away from it (-1)
	local function claws(f: any, u: number, colour: Color3, lean: number)
		local w = ease(math.min(1, u * 3))
		for j = -1, 1 do
			local top = f.TC + f.V(0, (0.15 * j - 0.15 * lean) * f.L, 0.8 * f.H)
			local bottom = f.T + f.V(0, (0.15 * j + 0.2 * lean) * f.L, 0.05)
			f.kit:beam(top, top:Lerp(bottom, w), 0.22 * f.k, colour, 9, 1 - u)
		end
	end
	local function roar(f: any, u: number, colour: Color3) -- a ring of light rolling off its head
		local k = f.k
		f.kit:ring(f.A.crown + f.fwd * 0.5 * k, (0.5 + 3.5 * ease(u)) * k, 0.12 * k, colour, 8, 1 - u, f.fwd)
	end
	local staged: { [any]: any } = setmetatable({}, { __mode = "k" }) -- each cast's own: where it began, its prints
	-- the sunbeams that fall round Sunfall's gallop: when, how far along the way to the foes, to which side (its lengths)
	local BEAMS =
		{ { 1.6, 0.2, 0.9 }, { 1.85, 0.35, -1.1 }, { 2.1, 0.5, 1.2 }, { 2.35, 0.62, -0.9 }, { 2.6, 0.75, 1.0 } }
	-- a sun of radius `r` with twelve rays turning round it, in the plane the battle's side shot sees
	local function sun(f: any, p: Vector3, r: number, alpha: number)
		f.kit:orb(p, r, C.SUN, 8, alpha, nil, 6 * alpha)
		for i = 0, 11 do
			local a = f.t * 1.5 + i / 12 * TAU
			local d = f.V(0.0, math.cos(a), math.sin(a))
			f.kit:spike(p + d * r * 1.05, p + d * r * (2 + 0.3 * (i % 2)), 0.17 * r, C.YELLOW, 8, alpha)
		end
	end

	-- The lions' regular attacks (STATION-368): one look for each Wheel Duel attack move, in the lion's own colour, sized
	-- by how well it was pressed (`f.power`). The blow lands STRIKE seconds into the attack clip.
	local STRIKE = 0.44
	local COAT = {
		creature_lion_sun_forge = C.SUN,
		creature_lion_shadow_forge = C.SHADOW,
		creature_lion_moon_forge = C.MOON,
		creature_lion_dino_forge = C.EMBER,
		creature_lion_ocean_forge = C.ROSE, -- (its red stripes)
	}
	local function slash(f: any, a: Vector3, b: Vector3, u: number, colour: Color3, w: number) -- a cut drawn from a to b
		f.kit:beam(a, a:Lerp(b, ease(math.min(1, u * 4))), w, colour, 9, 1 - ease(math.max(0, (u - 0.4) / 0.6)))
	end
	local function sparks(f: any, u: number, colour: Color3, R: number, seed: number) -- sparks, a ground ring, a light
		local s = f.k * f.power
		f.kit:burst(f.TC, u, math.floor(8 * f.power + 0.5), R * s, colour, seed, 0.1 * f.k)
		f.kit:shock(f.T + UP * 0.08, (0.5 + R * ease(u)) * s, 0.07 * f.k, colour, 1 - u)
		f.kit:light(f.TC, colour, 6 * f.power * (1 - u))
	end
	-- a regular attack: `draw(f, u, colour, s)` from just before the blow (u 0 to 1), `s` the effects' size
	local function strike(draw: (any, number, Color3, number) -> ()): (any) -> ()
		return function(f)
			local u = seg(f.t, STRIKE - 0.08, STRIKE + 0.45)
			if u ~= nil then
				draw(f, u, COAT[f.model:GetAttribute("Asset")] or C.GOLD, f.k * f.power)
			end
		end
	end

	local spells = {
		-- (any attack with no move named, Rumble Turns' too): three claws raked down through the foe
		["lion@attack"] = strike(function(f, u, colour)
			claws(f, u, colour, 1)
			sparks(f, u, colour, 2.5, 201)
		end),
		-- Swipe: three long claw lines swept across the foe from one side to the other, and through it (a level line
		-- straight across would be end-on to a side shot)
		["lion@swipe"] = strike(function(f, u, colour, s)
			for j = -1, 1 do
				local z = 0.7 * j * s
				slash(
					f,
					f.TC + f.V(-2.4 * s, 1.4 * s, z + 0.4 * s),
					f.TC + f.V(2.4 * s, -1.4 * s, z - 0.4 * s),
					u,
					colour,
					0.22 * s
				)
			end
			sparks(f, u, colour, 3, 203)
		end),
		-- Opening Slash: light streams off it as it comes in, and one great cut falls from high on one side
		["lion@open"] = function(f)
			local colour = COAT[f.model:GetAttribute("Asset")] or C.GOLD
			local go = env(f.t, 0.1, 0.2, STRIKE, STRIKE + 0.1)
			if go > 0 then
				S.streak(f, own(f).trail, f.A.chest, 8, 0.5 * f.k, colour, 6, 0.6 * go)
			end
			strike(function(_, u, _, s)
				slash(f, f.TC + f.V(-1.8 * s, 0, 2.6 * s), f.TC + f.V(1.8 * s, 0, -2.2 * s), u, colour, 0.45 * s)
				f.kit:star(f.TC, 3 * s * (0.6 + 0.4 * ease(math.min(1, u * 4))), colour, (1 - u) ^ 1.5)
				sparks(f, u, colour, 2.5, 205)
			end)(f)
		end,
		-- Claw Strike (it bleeds): three claws raked down, and red drops thrown off the wound
		["lion@claw"] = strike(function(f, u, colour, s)
			claws(f, u, colour, 1)
			f.kit:burst(f.TC, u, 10, 2.5 * s, C.ROSE, 207, 0.12 * f.k, -0.6)
			sparks(f, u, colour, 2, 209)
		end),
		-- Closing Slash: two cuts crossing on the foe, and a ring thrown off where they meet
		["lion@close"] = strike(function(f, u, colour, s)
			for side = -1, 1, 2 do
				slash(
					f,
					f.TC + f.V(-2 * s * side, 0, 2.2 * s),
					f.TC + f.V(2 * s * side, 0, -2.2 * s),
					math.max(0, u - 0.1 * (side + 1) / 2) / (1 - 0.1 * (side + 1) / 2),
					colour,
					0.32 * s
				)
			end
			f.kit:ring(f.TC, (0.5 + 2.5 * ease(u)) * s, 0.1 * s, colour, 8, 1 - u, f.fwd)
			sparks(f, u, colour, 3, 211)
		end),
		-- Brutal Bite: fangs of light snap shut on the foe from above and below, and the hit bursts
		["lion@bite"] = strike(function(f, u, colour, s)
			local shut = ease(math.min(1, u * 4))
			for j = -1, 1 do
				local at = f.TC + f.V(0.5 * s * j, 0, 0)
				for _, from in { at + UP * (1.1 - 0.2 * math.abs(j)) * f.H, S.ground(f, at) } do
					f.kit:spike(from, from:Lerp(at, 0.9 * shut), 0.3 * s, colour, 8, 1 - u)
				end
			end
			hit(f, u, colour, 0.8 * f.power, 213)
		end),

		-- Golden Roar: glows gold as it draws in a breath, then roars a cone of golden light with rings of sound rolling
		-- down it
		lion = function(f)
			local k, t = f.k, f.t
			f.kit:aura(C.GOLD, 0.16 * env(t, 0.25, 0.75, 0.86, 1.0), 5)
			local mouth = f.A.nose
			local u = seg(t, 0.86, 1.3)
			if u ~= nil then
				local reach = ease(math.min(1, (t - 0.86) / (S.IMPACT - 0.86)))
				local fade = 1 - ease(math.max(0, (t - 1.05) / 0.25))
				local finish = mouth:Lerp(f.TC, reach)
				local d = f.TC - mouth
				d = if d.Magnitude > 1e-6 then d.Unit else f.fwd
				-- the cone of the roar, wide at the target
				f.kit:spike(finish + d * 0.1, mouth, 2.4 * k * reach, C.GOLD, 3, 0.3 * fade)
				for i = 0, 3 do
					local v = ((t - 0.86) * 3 + i / 4) % 1 * reach
					f.kit:ring(mouth:Lerp(f.TC, v), (0.3 + 2.2 * v) * k, 0.08 * k, C.GOLD, 7, 0.9 * fade, d)
				end
				f.kit:light(mouth, C.GOLD, 5 * fade)
			end
			S.impact(f, C.GOLD, 3.5, 27)
		end,

		-- Solar Flare: a sun with twelve rays rises behind its head, then fires a blazing beam that bursts into a star of
		-- light on the target
		creature_lion_sun_forge = function(f)
			local k, t = f.k, f.t
			local head = f.A.crown + f.V(0, 1.2, 1.4) * k
			local g = env(t, 0.2, 0.7, 0.95, 1.2)
			if g > 0 then -- a sun with twelve rays rises behind its head
				f.kit:orb(head, 1.3 * k * g, C.SUN, 8, g, nil, 6 * g)
				for i = 0, 11 do
					local a = t * 1.5 + i / 12 * TAU
					local d = f.V(0.0, math.cos(a), math.sin(a))
					f.kit:spike(
						head + d * 1.4 * k * g,
						head + d * (2.6 + 0.4 * (i % 2)) * k * g,
						0.22 * k,
						C.YELLOW,
						8,
						g
					)
				end
			end
			local u = seg(t, 0.86, 1.2)
			if u ~= nil then
				local reach = ease(math.min(1, (t - 0.86) / (S.IMPACT - 0.86)))
				local fade = 1 - ease(math.max(0, (t - 1.02) / 0.18))
				f.kit:beam(head, head:Lerp(f.TC, reach), 0.75 * k, C.SUN, 9, fade)
				f.kit:light(f.TC, C.SUN, 10 * fade)
			end
			u = seg(t, S.IMPACT, 1.4)
			if u ~= nil then -- a starburst of rays
				for i = 0, 11 do
					local a = i / 12 * TAU
					local d = f.V(math.cos(a), -0.2, math.sin(a)).Unit
					f.kit:spike(f.TC, f.TC + d * (1 + 5 * ease(u)) * k, 0.3 * k * (1 - u), C.YELLOW, 9, 1 - u)
				end
			end
			S.impact(f, C.SUN, 4, 77)
		end,

		-- Sun's Judgement (the Sahara Guardian): rears up as its halo blazes and sand whirls round it; a greater halo
		-- opens in the sky over the target, then it slams down and a pillar of sunlight falls through it, a crown of sun
		-- spikes bursting from the ground
		creature_lion_sahara_forge = function(f)
			local k, t = f.k, f.t
			-- the middle of the sun halo it wears: the crown anchor is the tip of one of its spikes (studs at its built
			-- 12.6 height)
			local halo = f.A.crown + f.V(-2.44, 1.22, -3.33) * (f.H / 12.6)
			local top = f.T + Z(11 * k)
			f.kit:aura(C.GOLD, 0.2 * env(t, 0.1, 0.6, 0.9, 1.1), 5)
			local g = env(t, 0.1, 0.5, 1.0, 1.3)
			if g > 0 then -- its halo blazes: a ring of light, sixteen turning rays, four gems circling
				f.kit:ring(halo, 1.3 * k * (1 + 0.25 * g), 0.1 * k, C.SUN, 9, g, f.V(0, 1, 0), nil, 24)
				for i = 0, 15 do
					local a = t * 2.5 + i / 16 * TAU
					local d = f.V(math.cos(a), 0.0, math.sin(a))
					f.kit:spike(
						halo + d * 1.4 * k,
						halo + d * (2.2 + 1.2 * (1 - i % 2)) * k * g,
						0.16 * k,
						C.YELLOW,
						9,
						g
					)
				end
				for i = 0, 3 do
					local a = -t * 4 + i / 4 * TAU
					local p = halo + f.V(math.cos(a), 0.0, math.sin(a)) * 2.0 * k
					f.kit:diamond(p, 0.22 * k, 0.5 * k, C.VIOLET, 7, g, t * 6)
				end
			end
			local w = env(t, 0.1, 0.4, 0.8, 0.95)
			if w > 0 then -- sand whirls up round it as it rears
				local feet = S.ground(f, halo + f.V(0, 2.5, 0) * k)
				f.kit:vortex(feet, 2.4 * k, 4.5 * k * w, C.SAND, t, 5, 1.5, 0.45 * w, nil, 0.2)
			end
			local s = env(t, 0.3, 0.75, 1.15, 1.4)
			if s > 0 then -- a second, greater halo opens in the sky over the target
				f.kit:ring(top, 3.2 * k * s, 0.14 * k, C.SUN, 9, s, nil, nil, 28)
				f.kit:ring(top, 2.4 * k * s, 0.06 * k, C.VIOLET, 7, s, nil, nil, 20)
				for i = 0, 11 do
					local a = -t * 2 + i / 12 * TAU
					local d = f.V(math.cos(a), math.sin(a), 0.0)
					f.kit:spike(top + d * 3.3 * k * s, top + d * (4.3 + 0.9 * (i % 2)) * k * s, 0.2 * k, C.YELLOW, 9, s)
				end
				for i = 0, 2 do -- rings drop down the column, closing on the target
					local v = ((t - 0.3) * 2.2 + i / 3) % 1
					f.kit:ring(
						top:Lerp(f.T, v),
						(3.0 - 1.6 * v) * k,
						0.05 * k,
						C.GOLD,
						6,
						0.7 * s * (1 - v),
						nil,
						nil,
						16
					)
				end
			end
			local u = seg(t, 0.86, 1.45)
			if u ~= nil then -- the judgement: a pillar of sunlight slams down, and its roar strikes with it
				local reach = ease(math.min(1, (t - 0.86) / (S.IMPACT - 0.86)))
				local fade = 1 - ease(math.max(0, (t - 1.15) / 0.3))
				f.kit:beam(top, top:Lerp(f.T, reach), 1.7 * k, C.SUN, 10, fade)
				f.kit:beam(top, top:Lerp(f.T, reach), 2.3 * k, C.VIOLET, 5, 0.35 * fade, false)
				f.kit:beam(f.A.nose, f.A.nose:Lerp(f.TC, reach), 0.35 * k, C.GOLD, 8, 0.8 * fade)
				f.kit:light(f.TC, C.SUN, 14 * fade)
			end
			u = seg(t, S.IMPACT, 1.55)
			if u ~= nil then
				local rise = ease(math.min(1, u * 4)) * (1 - ease(math.max(0, (u - 0.6) / 0.4)))
				for i = 0, 15 do -- a crown of sun spikes bursts out of the ground round the target
					local a = i / 16 * TAU
					local out = f.V(math.cos(a), math.sin(a), 0.0)
					local base = f.T + out * 2.4 * k
					local tip = base + (out * 0.45 + Z(1)).Unit * (3.2 + 2.0 * (1 - i % 2)) * k * rise
					f.kit:spike(base, tip, 0.42 * k, if i % 2 == 1 then C.GOLD else C.YELLOW, 8, rise)
				end
				for i = 0, 1 do -- two shock rings roll out, the second one violet
					local v = u - i * 0.16
					if v > 0 then
						local R = (1 + 7 * ease(math.min(1, v))) * k
						f.kit:shock(f.T + Z(0.08), R, 0.1 * k, if i == 1 then C.VIOLET else C.SUN, 1 - math.min(1, v))
					end
				end
				for i = 0, 7 do -- gems fly up and out
					local a = i / 8 * TAU + 0.4
					local p = f.TC
						+ f.V(math.cos(a), math.sin(a), 0.0) * 2.2 * k * (0.4 + ease(u))
						+ Z((5 * u - 4 * u * u) * k)
					f.kit:diamond(p, 0.3 * k, 0.7 * k, C.VIOLET, 7, 1 - u, u * 9)
				end
				if u < 0.5 then -- lightning down the pillar
					for i = 0, 3 do
						local a = i / 4 * TAU + 0.8
						local out = f.V(math.cos(a), math.sin(a), 0.0)
						f.kit:bolt(
							top + out * 2.0 * k,
							f.T + out * 3.0 * k,
							C.YELLOW,
							0.1 * k,
							0.14,
							nil,
							math.floor(t * 30) + i,
							nil,
							1 - u * 2
						)
					end
				end
			end
			S.impact(f, C.SUN, 5.5, 91)
		end,

		-- Shadow Claws: crouches low as a pool of shadow spreads from its paws under the target, then swipes and three
		-- giant claws rake up out of it
		creature_lion_shadow_forge = function(f)
			local k, t = f.k, f.t
			local paws = S.ground(f, (f.A.paw_l + f.A.paw_r) / 2)
			local spread = seg(t, 0.3, 0.86)
			local reach = if spread ~= nil then ease(spread) elseif t > 0.86 then 1.0 else 0
			local fade = 1 - ease(math.max(0, (t - 1.25) / 0.3))
			if reach > 0 and fade > 0 then -- a pool of shadow spreads to the target
				for s = 0, 5 do
					local p = paws:Lerp(f.T, reach * s / 5)
					f.kit:disc(p, (1.0 + 1.6 * s / 5) * k, C.DARK, 0, 0.85 * fade)
				end
				f.kit:ring(f.T + Z(0.05), 2.6 * k * reach, 0.08 * k, C.SHADOW, 7, fade)
			end
			local u = seg(t, 0.88, 1.5)
			if u ~= nil then -- three great claws rake up out of it
				local function taper(x: number): number
					return 1 - 0.9 * x
				end
				for i = 0, 2 do
					local x = (i - 1) * 1.0 * k
					local g = if u > i * 0.05 then ease(math.min(1, (u - i * 0.05) * 5)) else 0
					g *= 1 - ease(math.max(0, (u - 0.7) / 0.3))
					if g <= 0 then
						continue
					end
					local base = f.T + f.V(x, 2.2 * k, 0)
					local pts = {}
					for j = 0, 10 do
						local a = j / 10 * 1.4
						table.insert(pts, base + f.V(0, -(1 - math.cos(a)) * 3.6, math.sin(a) * 5.6) * k * g)
					end
					f.kit:tube(pts, 0.6 * k, C.DARK, 0.3, 1, nil, taper)
					f.kit:tube(pts, 0.68 * k, C.SHADOW, 5, 0.45, nil, taper)
				end
			end
			if 0.2 < t and t < 1.2 then
				f.kit:orb(f.A.tail, 0.4 * k, C.SHADOW, 8, 1, false, 2)
			end
			S.impact(f, C.SHADOW, 3.5, 79)
		end,

		-- Sunfang (the Sahara Guardian's regular attack; the hit at 0.44 s): its halo flares as it lunges, and three claws
		-- of sunlight rake across the target
		["creature_lion_sahara_forge@attack"] = function(f)
			local k, t = f.k, f.t
			local halo = f.A.crown + f.V(-2.44, 1.22, -3.33) * (f.H / 12.6)
			local g = env(t, 0.1, 0.3, 0.5, 0.7)
			if g > 0 then
				f.kit:ring(halo, 1.3 * k * (1 + 0.2 * g), 0.08 * k, C.SUN, 9, g, f.V(0, 1, 0), nil, 24)
			end
			local u = seg(t, 0.36, 0.8)
			if u ~= nil then
				local reach = ease(math.min(1, u * 4))
				local fade = 1 - ease(math.max(0, (u - 0.4) / 0.6))
				for i = -1, 1 do
					local a = f.TC + f.V(-2.2, 0.0, 1.6 + 0.9 * i) * k
					local b = f.TC + f.V(2.2, 0.0, -1.6 + 0.9 * i) * k
					f.kit:beam(a, a:Lerp(b, reach), 0.16 * k, C.YELLOW, 9, fade)
				end
				f.kit:star(f.TC, 3 * k * (0.6 + 0.4 * reach), C.SUN, fade)
				f.kit:shock(f.T + Z(0.08), (0.5 + 3.5 * ease(u)) * k, 0.07 * k, C.SUN, 1 - u)
				f.kit:burst(f.TC, u, 10, 3 * k, C.GOLD, 31, 0.1 * k)
			end
		end,

		-- Moonfall: roars at the sky; a pale moon forms high over the target and drops on it
		creature_lion_moon_forge = function(f)
			local k, t = f.k, f.t
			local top = f.T + Z(f.sky)
			local up = env(t, 0.25, 0.45, 0.75, 0.88)
			if up > 0 then
				f.kit:beam(f.A.nose, f.A.nose + Z(f.sky * 1.1), 0.08 * k, C.MOON, 5, up * 0.7)
			end
			local form = env(t, 0.35, 0.8, 2, 3)
			if t < 0.8 and form > 0 then
				f.kit:orb(top, 1.8 * k * form, C.SILVER, 7, form, nil, 4 * form)
				f.kit:ring(top, 2.6 * k * form, 0.08 * k, C.MOON, 5, form)
			end
			local u = seg(t, 0.8, S.IMPACT)
			if u ~= nil then -- it falls, faster and faster
				local p = top:Lerp(f.T + Z(1.8 * k), u * u)
				f.kit:orb(p, 1.8 * k, C.SILVER, 8, 1, nil, 5)
				local pts = {}
				for i = 0, 4 do
					table.insert(pts, p + Z((1.5 + 2 * i) * k))
				end
				f.kit:trail(pts, 2.4 * k, C.MOON, 4, 0.5)
			end
			u = seg(t, S.IMPACT, 1.5)
			if u ~= nil then -- and breaks into shards of moon
				f.kit:orb(f.T + Z(1.2 * k), 1.8 * k * (1 + u), C.SILVER, 6, (1 - u) ^ 2, false)
				for i = 0, 7 do
					local a = i / 8 * TAU
					local q = f.T
						+ f.V(math.cos(a), math.sin(a), 0) * (1 + 3 * u) * k
						+ Z((0.5 + (i % 3) * 0.7) * k + 3 * k * u - 4 * k * u * u)
					f.kit:diamond(q, 0.3 * k, 0.7 * k, C.SILVER, 6, 1 - u, t * 8 + i)
				end
				f.kit:ring(f.T + Z(0.1 * k), (1 + 4 * ease(u)) * k, 0.12 * k, C.MOON, 6, 1 - u)
			end
			S.impact(f, C.MOON, 4.5, 99)
		end,

		-- Solar Pounce (STATION-272: the Sun Lion's ★, performed by its model): sunlight gathers under it as it coils;
		-- it springs trailing light, its raised paw ablaze, and rakes three claws of sunlight down through the foe; it
		-- roars
		["creature_lion_sun_forge@pounce"] = function(f)
			local k, t, kit, L, H = f.k, f.t, f.kit, f.L, f.H
			local st = staged[f]
			if st == nil then
				st = { home = S.ground(f, f.mid), trail = {} }
				staged[f] = st
			end
			local g = env(t, 0.05, 0.35, 0.42, 0.6)
			if g > 0 then -- sunlight gathering under it
				kit:disc(st.home, 0.45 * L * g, C.SUN, 4, 0.5 * g)
				kit:converge(st.home + UP * 0.3 * k, 0.5 * L, C.SUN, seg(t, 0.05, 0.42) or 1)
			end
			local fly = env(t, 0.4, 0.5, POUNCE, POUNCE + 0.15)
			if fly > 0 then -- the leap: a streak of light, its raised paw ablaze
				table.insert(st.trail, f.A.chest)
				if #st.trail > 8 then
					table.remove(st.trail, 1)
				end
				if #st.trail >= 2 then
					kit:trail(st.trail, 0.6 * k, C.SUN, 6, 0.6 * fly)
				end
				kit:orb(f.A.paw_r, 0.6 * k, C.YELLOW, 8, 0.9 * fly, false, 3 * fly)
			end
			local u = seg(t, POUNCE - 0.06, POUNCE + 0.4)
			if u ~= nil then -- three claws of sunlight raking down through it, toward the lion
				local w = ease(math.min(1, u * 3))
				for j = -1, 1 do
					local top = f.TC + f.V(0, (0.15 * j - 0.15) * L, 0.8 * H)
					local bottom = f.T + f.V(0, (0.15 * j + 0.2) * L, 0.05)
					kit:beam(top, top:Lerp(bottom, w), 0.22 * k, C.SUN, 9, 1 - u)
				end
			end
			u = seg(t, POUNCE, POUNCE + 0.6)
			if u ~= nil then
				kit:star(f.TC, 4 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.YELLOW, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.6 + 4 * ease(u)) * k, 0.1 * k, C.SUN, 1 - u)
				kit:burst(f.TC, u, 14, 4 * k, C.YELLOW, 61, 0.14 * k, 0.8)
				kit:light(f.TC, C.SUN, 9 * (1 - u))
			end
			u = seg(t, 1.0, 1.4)
			if u ~= nil then -- the roar: a ring of light rolling off its head
				kit:ring(f.A.crown + f.fwd * 0.5 * k, (0.5 + 3 * ease(u)) * k, 0.12 * k, C.SUN, 8, 1 - u, f.fwd)
			end
		end,

		-- Sunfall (STATION-272: the Sun Lion's ★★★, performed by its model): a sun rises behind its mane as it rears and
		-- roars, and it slams its forepaws down; a giant sun gathers in the sky over the foes as it gallops, sunbeams
		-- falling round it; it leaps and crashes down on them as the sun falls in a pillar of light and a crown of sun
		-- spikes bursts from the ground; it roars
		["creature_lion_sun_forge@sunfall"] = function(f)
			local k, t, kit, L, H = f.k, f.t, f.kit, f.L, f.H
			local st = staged[f]
			if st == nil then
				st = { home = S.ground(f, f.mid), stomp = nil, prints = {}, last = -1, trail = {} }
				staged[f] = st
			end
			local g = env(t, 0.5, 1.1, 1.45, 1.8)
			if g > 0 then -- the sun behind its mane
				sun(f, f.A.crown + f.V(0, 1.2, 1.4) * k, 1.1 * k * g, g)
			end
			if t >= 1.3 and st.stomp == nil then
				st.stomp = S.ground(f, (f.A.paw_l + f.A.paw_r) / 2)
			end
			local u = seg(t, 1.3, 1.85)
			if u ~= nil and st.stomp then -- the slam
				local at = st.stomp :: Vector3
				kit:star(at + UP * 0.5 * k, 3 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.YELLOW, (1 - u) ^ 1.5)
				kit:shock(at + UP * 0.08, (0.6 + 5 * ease(u)) * k, 0.1 * k, C.SUN, 1 - u)
				kit:burst(at + UP * 0.4 * k, u, 10, 3 * k, C.YELLOW, 35, 0.14 * k, 0.8)
			end
			-- the giant sun over the foes, growing until it falls
			local high = f.T + UP * 1.3 * f.sky
			local s = ease(math.clamp((t - 1.35) / 1.8, 0, 1))
				* (1 - ease(math.clamp((t - SUNFALL + 0.05) / 0.15, 0, 1)))
			if s > 0 then
				sun(f, high, 0.22 * L * s, math.min(1, 1.5 * s))
				kit:light(high, C.SUN, 8 * s)
			end
			-- the gallop: golden pawprints, light streaming off it
			if t >= 1.45 and t < SUNFALL then
				if t - st.last >= 0.08 and t < 2.9 then
					st.last = t
					table.insert(st.prints, { p = S.ground(f, (f.A.paw_l + f.A.paw_r) / 2), t = t })
				end
				table.insert(st.trail, f.A.back + UP * 0.2 * k)
				if #st.trail > 9 then
					table.remove(st.trail, 1)
				end
				if #st.trail >= 2 then
					kit:trail(st.trail, 0.5 * k, C.SUN, 6, 0.6)
				end
			end
			for _, m in st.prints do
				local a = 1 - (t - m.t) / 1.2
				if a > 0 then
					kit:disc(m.p, 0.35 * k, C.SUN, 4, 0.7 * a)
				end
			end
			kit:aura(C.SUN, 0.18 * env(t, 1.3, 1.6, 4.4, 5.0)) -- (stronger hides its own coat)
			for i, b in BEAMS do -- sunbeams falling round the gallop
				local land = st.home:Lerp(f.T, b[2]) + f.V(b[3] * 0.5 * L, 0, 0)
				local v = seg(t, b[1], b[1] + 0.55)
				if v ~= nil then
					local top = land + UP * 2.2 * f.sky
					kit:beam(top, top:Lerp(land, ease(math.min(1, v * 4))), 0.5 * k * (1 - v), C.SUN, 8, 0.8 * (1 - v))
					kit:shock(land + UP * 0.08, (0.4 + 2.5 * ease(v)) * k, 0.08 * k, C.YELLOW, 1 - v)
					kit:burst(land + UP * 0.3 * k, v, 6, 1.8 * k, C.YELLOW, 20 + i, 0.12 * k, 0.9)
				end
			end
			-- the crash: the sun falls on the foes in a pillar of light
			local pillar = env(t, SUNFALL - 0.1, SUNFALL + 0.05, 4.0, 4.6)
			if pillar > 0 then
				kit:beam(high, f.T, 0.35 * L * pillar, C.SUN, 8, 0.55 * pillar)
				kit:beam(high, f.T, 0.14 * L * pillar, C.WHITE, 9, 0.8 * pillar)
				kit:disc(f.T, L * pillar, C.SUN, 4, 0.7 * pillar)
				kit:light(f.TC, C.SUN, 12 * pillar)
			end
			u = seg(t, SUNFALL, SUNFALL + 0.7)
			if u ~= nil then
				kit:star(f.TC, 6 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.WHITE, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.8 + 3 * L / k * ease(u)) * k, 0.14 * k, C.SUN, 1 - u)
				kit:ring(f.TC, (0.6 + 2.6 * ease(u)) * k, 0.12 * k, C.YELLOW, 8, 1 - u, f.fwd)
				kit:burst(f.TC, u, 18, 6 * k, C.YELLOW, 71, 0.18 * k, 0.6)
			end
			for j = 0, 9 do -- a crown of sun spikes bursting from the ground (but not between it and the camera)
				local up = ease(math.clamp((t - SUNFALL - 0.02 * j) / 0.2, 0, 1))
					* (1 - ease(math.clamp((t - 4.3 - 0.04 * j) / 0.5, 0, 1)))
				local out = f.V(math.cos(j / 10 * TAU), math.sin(j / 10 * TAU), 0)
				local base = f.T + out * 0.8 * L
				if up > 0 and not S.near(base, f.T) then
					local h = (0.8 + 0.5 * ((j * 0.618) % 1)) * H * up
					kit:spike(base, base + (UP + out * 0.35).Unit * h, 0.06 * L, C.SUN, 7, 0.7)
				end
			end
			u = seg(t, 4.35, 4.9)
			if u ~= nil then -- the roar: a ring of light rolling off its head
				kit:ring(f.A.crown + f.fwd * 0.5 * k, (0.5 + 3.5 * ease(u)) * k, 0.12 * k, C.SUN, 8, 1 - u, f.fwd)
			end
		end,

		-- Claw Rush (the Lion's ★): gold gathers on its right forepaw as it bounds in, and three claws of gold light rake
		-- down through the foe; it snarls
		["creature_lion_forge@clawrush"] = function(f)
			local k, t, kit = f.k, f.t, f.kit
			local st = own(f)
			local go = env(t, 0.3, 0.4, HIT1, HIT1 + 0.15)
			if go > 0 then
				S.streak(f, st.trail, f.A.chest, 8, 0.6 * k, C.GOLD, 6, 0.6 * go)
				kit:orb(f.A.paw_r, 0.5 * k, C.YELLOW, 8, 0.9 * go, false, 3 * go)
			end
			local u = seg(t, HIT1 - 0.05, HIT1 + 0.4)
			if u ~= nil then
				claws(f, u, C.GOLD, 1)
			end
			u = seg(t, HIT1, HIT1 + 0.6)
			if u ~= nil then
				hit(f, u, C.GOLD, 1, 161)
			end
			u = seg(t, 1.0, 1.4)
			if u ~= nil then
				roar(f, u, C.GOLD)
			end
		end,

		-- Royal Maul (the Lion's ★★★): its claws strike sparks from the ground as it rakes it, and stay alight; it
		-- gallops in gold, leaps and crashes down on the foes, and each swipe after rakes three claws of gold through
		-- them; it roars
		["creature_lion_forge@maul"] = function(f)
			local k, t, kit = f.k, f.t, f.kit
			local st = own(f)
			for i, at in { 0.6, 0.96 } do -- the rakes: sparks off the ground under the paw
				local u = seg(t, at - 0.1, at + 0.3)
				if u ~= nil then
					local paw = S.ground(f, if i == 1 then f.A.paw_r else f.A.paw_l)
					kit:burst(paw + UP * 0.2 * k, u, 8, 2 * k, C.YELLOW, 170 + i, 0.12 * k, 0.9)
					kit:shock(paw + UP * 0.08, (0.3 + 1.6 * ease(u)) * k, 0.07 * k, C.GOLD, 1 - u)
				end
			end
			local lit = env(t, 0.5, 1.2, 4.3, 5.0)
			kit:aura(C.GOLD, 0.16 * lit)
			if lit > 0 then -- its claws alight
				kit:orb(f.A.paw_l, 0.35 * k, C.YELLOW, 8, 0.8 * lit, false, 2 * lit)
				kit:orb(f.A.paw_r, 0.35 * k, C.YELLOW, 8, 0.8 * lit, false, 2 * lit)
			end
			if t >= 1.45 and t < HIT3 then
				S.streak(f, st.trail, f.A.back + UP * 0.2 * k, 9, 0.5 * k, C.GOLD, 6, 0.6)
			end
			prints(f, st, C.GOLD, 1.45, 2.9)
			local u = seg(t, HIT3, HIT3 + 0.7)
			if u ~= nil then
				hit(f, u, C.GOLD, 1.5, 173)
			end
			for i, at in { 3.82, 4.1 } do -- the swipes: one from each side
				u = seg(t, at - 0.04, at + 0.4)
				if u ~= nil then
					claws(f, u, C.GOLD, if i == 1 then -1 else 1)
					kit:burst(f.TC, u, 8, 3 * k, C.YELLOW, 175 + i, 0.14 * k, 0.8)
				end
			end
			u = seg(t, 4.4, 4.95)
			if u ~= nil then
				roar(f, u, C.GOLD)
			end
		end,

		-- Crescent Claw (the Moon Lion's ★): moonlight gathers on its raised forepaw; the swipe throws a crescent of it
		-- that flies to the foe, growing, and bursts on it in a ring of pale light
		["creature_lion_moon_forge@moonclaw"] = function(f)
			local k, t, kit, L = f.k, f.t, f.kit, f.L
			local st = own(f)
			local g = env(t, 0.08, 0.4, 0.5, 0.56)
			if g > 0 then
				kit:orb(f.A.paw_r, 0.5 * k * g, C.MOON, 8, 0.9 * g, false, 3 * g)
				kit:converge(f.A.paw_r, 1.6 * k, C.SILVER, seg(t, 0.08, 0.5) or 1)
			end
			if t < 0.52 then
				st.from = f.A.paw_r
			end
			local go = seg(t, 0.52, HIT1)
			if go ~= nil then
				local p = st.from:Lerp(f.TC, go)
				kit:crescent(p, (0.12 + 0.2 * go) * L, 0.035 * L, C.MOON, f.right, f.fwd, 9, 1)
				kit:crescent(p, (0.12 + 0.2 * go) * L, 0.012 * L, C.WHITE, f.right, f.fwd, 10, 1)
				S.streak(f, st.trail, p, 6, 0.5 * k, C.SILVER, 6, 0.5)
				kit:light(p, C.MOON, 5)
			end
			local u = seg(t, HIT1, HIT1 + 0.6)
			if u ~= nil then
				hit(f, u, C.MOON, 1, 181)
				kit:ring(f.TC, (0.5 + 3 * ease(u)) * k, 0.1 * k, C.SILVER, 8, 1 - u, f.fwd)
				kit:crescent(
					f.TC + f.fwd * 0.2 * L * u,
					0.32 * L,
					0.035 * L * (1 - u),
					C.MOON,
					f.right,
					f.fwd,
					9,
					1 - u
				)
			end
		end,

		-- Lunar Eclipse (the Moon Lion's ★★★): a full moon rises over the foes as it bows; its roar draws a shadow
		-- across it, and it gallops under the black moon's ring, its pawprints alight; it leaps, and as it crashes down
		-- the ring bursts and the light falls on the foes in a pillar; the moon comes back as it lifts its head to it
		["creature_lion_moon_forge@eclipse"] = function(f)
			local k, t, kit, L = f.k, f.t, f.kit, f.L
			local st = own(f)
			local up = ease(math.clamp((t - 0.2) / 0.75, 0, 1)) * (1 - ease(math.clamp((t - 5.0) / 0.5, 0, 1)))
			local dark = ease(math.clamp((t - 0.95) / 0.5, 0, 1)) * (1 - ease(math.clamp((t - HIT3 - 0.7) / 0.6, 0, 1)))
			-- it rises small behind the lion, where the opening's shot can see it, and crosses the sky to the foes, growing
			local cross = ease(math.clamp((t - 1.2) / 0.7, 0, 1))
			local R = (0.1 + 0.14 * cross) * L
			local moon = (st.home + UP * (0.85 + 0.35 * up) * f.H - f.fwd * 0.15 * L):Lerp(
				f.T + UP * 1.25 * f.sky,
				cross
			)
			if up > 0 then
				kit:orb(moon, R * up, C.SILVER, 6, up, nil, 5 * up * (1 - dark))
				if dark > 0 then -- the shadow slides over it from one side, and off it to the other
					local side = if t < HIT3 then 1 else -1
					kit:ball(moon + f.V(0, 2.2 * R * (1 - dark) * side, 0), 1.04 * R, C.DARK, 0, math.min(1, 4 * dark))
					kit:ring(moon, 1.14 * R, 0.07 * R, C.WHITE, 10, dark, f.right)
				end
			end
			kit:aura(C.MOON, 0.2 * env(t, 0.95, 1.45, 4.3, 5.0))
			if t >= 1.45 and t < HIT3 then
				S.streak(f, st.trail, f.A.back + UP * 0.2 * k, 9, 0.5 * k, C.SILVER, 6, 0.6)
			end
			prints(f, st, C.MOON, 1.45, 2.9)
			local u = seg(t, 0.95, 1.5)
			if u ~= nil then
				roar(f, u, C.MOON)
			end
			local pillar = env(t, HIT3 - 0.05, HIT3 + 0.08, 3.9, 4.5)
			if pillar > 0 then -- the light falls on the foes
				kit:beam(moon, f.T, 0.3 * L * pillar, C.MOON, 8, 0.5 * pillar)
				kit:beam(moon, f.T, 0.12 * L * pillar, C.WHITE, 9, 0.8 * pillar)
				kit:disc(f.T, 0.9 * L * pillar, C.MOON, 4, 0.6 * pillar)
				kit:light(f.TC, C.MOON, 12 * pillar)
			end
			u = seg(t, HIT3, HIT3 + 0.8)
			if u ~= nil then
				hit(f, u, C.MOON, 1.6, 183)
				kit:ring(moon, (1.14 + 3 * ease(u)) * R, 0.07 * R * (1 - u), C.WHITE, 10, 1 - u, f.right)
			end
			for j = 0, 5 do -- shards of moonlight thrown up round them (but not between them and the camera)
				local v = seg(t, HIT3 + 0.03 * j, HIT3 + 0.9 + 0.03 * j)
				local base = f.T + f.V(math.cos(j / 6 * TAU), math.sin(j / 6 * TAU), 0) * 0.7 * L
				if v ~= nil and not S.near(base, f.T) then
					kit:diamond(base + UP * 1.2 * f.H * ease(v), 0.05 * L, 0.14 * L, C.SILVER, 8, 1 - v, 3 * v, UP)
				end
			end
			u = seg(t, 4.45, 4.95)
			if u ~= nil then
				roar(f, u, C.MOON)
			end
		end,

		-- Night Fang (the Shadow Lion's ★): a pool of shadow opens under it and it goes with it across the ground, dark
		-- as its shadow; under the foe fangs of shadow snap shut as it bites
		["creature_lion_shadow_forge@nightfang"] = function(f)
			local k, t, kit, L = f.k, f.t, f.kit, f.L
			local st = own(f)
			local under = S.ground(f, f.A.back)
			local pool = env(t, 0.05, 0.3, 1.2, 1.5)
			if pool > 0 then
				kit:disc(under + UP * 0.06, 0.5 * L * pool, C.DARK, 0, 0.85 * pool)
				kit:ring(under + UP * 0.1, 0.5 * L * pool, 0.05 * k, C.SHADOW, 6, 0.8 * pool, UP)
			end
			local go = env(t, 0.3, 0.4, HIT1 - 0.06, HIT1 + 0.04)
			if go > 0 then
				S.streak(f, st.trail, under + UP * 0.15, 9, 0.9 * k, C.DARK, 0, 0.8 * go)
				S.streak(f, st.low, f.A.back, 7, 0.4 * k, C.SHADOW, 6, 0.6 * go)
				kit:aura(C.DARK, 0.6 * go)
			end
			local u = seg(t, HIT1 - 0.08, HIT1 + 0.35)
			if u ~= nil then -- the fangs: a pair from above and a pair from below, closing on its middle
				local shut = ease(math.min(1, u * 4))
				for j = -1, 1, 2 do
					local at = f.TC + f.V(0, 0.11 * L * j, 0)
					for _, from in { at + UP * 0.9 * f.H, S.ground(f, at) } do
						kit:spike(from, from:Lerp(at, 0.9 * shut), 0.05 * L, C.SHADOW, 8, 1 - u)
					end
				end
			end
			u = seg(t, HIT1, HIT1 + 0.6)
			if u ~= nil then
				hit(f, u, C.SHADOW, 1, 191)
			end
		end,

		-- Pride of Shadows (the Shadow Lion's ★★★): its shadow spreads, and two lions of shadow rise out of it beside it
		-- as it looks about; the roar sends all three, and they gallop and leap together; the shadows go on
		-- through the foes as it crashes down, claws of shadow raking up after them, and sink away as it roars
		["creature_lion_shadow_forge@shadowpride"] = function(f)
			local k, t, kit, L = f.k, f.t, f.kit, f.L
			local st = own(f)
			local now = f.model:GetPivot()
			local _, yaw = (now.Rotation * st.at.Rotation:Inverse()):ToOrientation()
			local pool = env(t, 0.1, 0.6, 1.3, 1.7)
			if pool > 0 then
				kit:disc(st.home + UP * 0.06, 0.9 * L * pool, C.DARK, 0, 0.8 * pool)
				kit:ring(st.home + UP * 0.1, 0.9 * L * pool, 0.06 * k, C.SHADOW, 6, 0.8 * pool, UP)
			end
			local through = ease(math.clamp((t - HIT3) / 0.35, 0, 1))
			local gone = ease(math.clamp((t - 4.2) / 0.5, 0, 1))
			-- (both on the side away from the camera: one nearer it fills the shot)
			st.far = st.far or (if S.near(st.home + f.right * L, st.home) then -1 else 1)
			for i = 1, 2 do
				local rise = ease(math.clamp((t - (if i == 1 then 0.3 else 0.8)) / 0.4, 0, 1))
				if rise > 0 and gone < 1 then
					local off = f.right * 0.75 * L * i * st.far
						+ f.fwd * (0.9 * through + 0.3 - 0.5 * i) * L
						- UP * (1 - rise + gone) * f.H
					kit:ghost("pride" .. i, nil, now.Position - st.at.Position + off, C.DARK, 0, 0.8, 1, yaw)
				end
			end
			if t >= 1.45 and t < HIT3 then
				S.streak(f, st.trail, S.ground(f, f.A.back) + UP * 0.15, 9, 0.9 * k, C.DARK, 0, 0.7)
			end
			prints(f, st, C.SHADOW, 1.45, 2.9)
			local u = seg(t, 1.26, 1.7)
			if u ~= nil then
				roar(f, u, C.SHADOW)
			end
			local dark = env(t, HIT3 - 0.1, HIT3 + 0.1, 4.2, 4.7)
			if dark > 0 then
				kit:disc(f.T + UP * 0.06, 0.8 * L * dark, C.DARK, 0, 0.85 * dark)
				kit:ring(f.T + UP * 0.1, 0.8 * L * dark, 0.06 * k, C.SHADOW, 6, 0.8 * dark, UP)
			end
			u = seg(t, HIT3, HIT3 + 0.7)
			if u ~= nil then
				hit(f, u, C.SHADOW, 1.6, 193)
			end
			for j = -1, 1 do -- the claws of shadow, raking up out of the pool one after another
				local v = seg(t, HIT3 + 0.12 + 0.1 * (j + 1), HIT3 + 0.9 + 0.1 * (j + 1))
				if v ~= nil then
					local base = f.T + f.V(0, 0.22 * L * j, 0)
					local h = 1.5 * f.H * ease(math.min(1, v * 4)) * (1 - ease(math.max(0, 2 * v - 1)))
					kit:spike(base, base + (UP - f.fwd * 0.25).Unit * h, 0.06 * L, C.SHADOW, 7, 0.85)
				end
			end
			u = seg(t, 4.45, 4.95)
			if u ~= nil then
				roar(f, u, C.SHADOW)
			end
		end,

		-- Dino Roar (the Dino Lion's middle book, decision 0187): embers gather as it draws breath, its roar rolls down
		-- on the foe in red rings, and bone spikes burst up under it
		creature_lion_dino_forge = function(f)
			local k, t, kit = f.k, f.t, f.kit
			kit:aura(C.EMBER, 0.18 * env(t, 0.25, 0.75, 0.9, 1.1), 5)
			local mouth = f.A.nose
			local u = seg(t, 0.86, 1.3)
			if u ~= nil then
				local d = f.TC - mouth
				d = if d.Magnitude > 1e-6 then d.Unit else f.fwd
				local reach = ease(math.min(1, (t - 0.86) / (S.IMPACT - 0.86)))
				for i = 0, 3 do
					local v = ((t - 0.86) * 3 + i / 4) % 1 * reach
					kit:ring(mouth:Lerp(f.TC, v), (0.3 + 2.2 * v) * k, 0.1 * k, C.EMBER, 7, 0.9 * (1 - u), d)
				end
				kit:light(mouth, C.EMBER, 5 * (1 - u))
			end
			for i = -2, 2 do
				local v = seg(t, S.IMPACT + 0.03 * (i + 2), S.IMPACT + 0.6 + 0.03 * (i + 2))
				if v ~= nil then
					local up = ease(math.min(1, v * 4)) * (1 - ease(math.max(0, 2 * v - 1)))
					local base = f.T + f.V(0, 0.16 * f.L * i, 0)
					kit:spike(base, base + UP * (1.2 - 0.2 * math.abs(i)) * up * f.H, 0.05 * f.L, C.WHITE, 0, 1)
				end
			end
			S.impact(f, C.EMBER, 3.5, 27)
		end,
	}
	-- (its claws are the Lion's own, and so are their effects)
	for _, name in { "clawrush", "maul" } do
		spells[`creature_lion_dino_forge@{name}`] = spells[`creature_lion_forge@{name}`]
	end
	return spells
end
