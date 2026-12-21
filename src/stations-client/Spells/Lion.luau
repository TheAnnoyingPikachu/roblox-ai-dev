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

	-- The lions' epic regular attacks (the attack-fx concepts): two looks for each lion, `<asset>@fx1` and `@fx2`, to
	-- pick between. A wind-up on the lion, the blow at STRIKE, an aftermath over before the clip ends (0.95 s).
	local mix, bez = S.mix, S.bez
	local function fadeout(x: number, a: number, b: number): number -- 1 until a, fading to 0 at b
		return 1 - ease(math.clamp((x - a) / (b - a), 0, 1))
	end
	local function pop(v: number): number -- up fast, held, and away
		return ease(math.min(1, v * 4)) * (1 - ease(math.max(0, 2 * v - 1)))
	end
	local function thin(x: number): number
		return 1 - 0.9 * x
	end
	local function unit(d: Vector3, fallback: Vector3): Vector3
		return if d.Magnitude > 1e-6 then d.Unit else fallback
	end
	-- the blow they share (a star, a ground ring, sparks, a light), `big` times the staged attacks'; its 0 to 1
	local function blow(f: any, colour: Color3, big: number, seed: number): number?
		local u = seg(f.t, STRIKE, STRIKE + 0.46)
		if u ~= nil then
			hit(f, u, colour, big * f.power, seed)
		end
		return u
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

		-- King's Rake (the Lion): gold gathers on its forepaw as it comes in; three giant claws of gold swing over and
		-- down through the foe, and three burning gashes tear along the ground past it
		["creature_lion_forge@fx1"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local go = env(t, 0.05, 0.2, STRIKE, STRIKE + 0.1)
			if go > 0 then
				S.streak(f, own(f).trail, f.A.paw_r, 8, 0.6 * s, C.GOLD, 6, 0.7 * go)
				kit:orb(f.A.paw_r, 0.6 * s * go, C.YELLOW, 8, 0.9 * go, nil, 3 * go)
				kit:converge(f.A.paw_r, 1.8 * s, C.GOLD, seg(t, 0.05, 0.4))
			end
			local u = seg(t, STRIKE - 0.1, STRIKE + 0.42)
			if u ~= nil then
				local sweep = ease(math.min(1, u * 4.5))
				local fade = fadeout(u, 0.4, 1)
				local a = mix(2.3, -0.4, sweep) -- (from over the lion's side of it, round to beyond it)
				local facing = f.fwd * math.cos(a) + UP * math.sin(a)
				for j = -1, 1 do
					local p = f.TC + f.V(0.9 * j * s, 0, 0.3 * s)
					local R = (3.2 - 0.5 * math.abs(j)) * s
					kit:crescent(p, R, 0.4 * s, C.GOLD, f.right, facing, 9, fade)
					kit:crescent(p, R, 0.14 * s, C.WHITE, f.right, facing, 10, fade)
					local from = f.T + f.V(0.9 * j * s, 1.5 * s, 0.08)
					kit:beam(from, from + f.fwd * 6.5 * s * sweep, 0.16 * s, C.YELLOW, 9, fade)
				end
			end
			blow(f, C.GOLD, 1.2, 221)
		end,

		-- Royal Decree (the Lion): its roar rolls to the foe in gold rings, and a giant crown of gold falls out of the
		-- sky round it and slams into the ground, a column of gold light and dust thrown up
		["creature_lion_forge@fx2"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local call = seg(t, 0.06, 0.4)
			if call ~= nil then
				for i = 0, 2 do
					local v = (call * 2 + i / 3) % 1
					local at = f.A.nose:Lerp(f.TC, v)
					kit:ring(at, (0.4 + 2 * v) * s, 0.08 * s, C.GOLD, 7, 0.8 * (1 - v), f.fwd, nil, 12)
				end
			end
			local drop = seg(t, 0.14, STRIKE)
			local fade = fadeout(t, 0.68, 0.9)
			if t >= 0.14 and fade > 0 then
				local fall = if drop ~= nil then 1 - drop * drop else 0
				local show = if drop ~= nil then math.min(1, drop * 5) else fade
				local R = 2.7 * s
				local p = f.T + UP * (0.1 + 9 * s * fall)
				kit:ring(p, R, 0.16 * s, C.GOLD, 8, show, nil, nil, 16)
				kit:ring(p + UP * 0.9 * s, R, 0.1 * s, C.YELLOW, 8, show, nil, nil, 16)
				for i = 0, 7 do -- its points, a jewel on every other one
					local a = i / 8 * TAU + 1.5 * fall
					local out = f.V(math.cos(a), math.sin(a), 0)
					local base = p + out * R + UP * 0.9 * s
					local tip = base + UP * (2.4 + 1.1 * (i % 2)) * s + out * 0.6 * s
					kit:spike(base, tip, 0.45 * s, C.GOLD, 8, show)
					if i % 2 == 1 then
						kit:diamond(tip + UP * 0.4 * s, 0.25 * s, 0.7 * s, C.WHITE, 8, show, t * 5)
					end
				end
				if drop ~= nil then
					kit:beam(p, f.T, 0.5 * s, C.YELLOW, 5, 0.3 * show, false)
				end
			end
			local u = blow(f, C.GOLD, 1.3, 223)
			if u ~= nil then
				kit:beam(f.T, f.T + UP * 9 * s, 2.2 * s * (1 - u), C.GOLD, 6, 0.5 * (1 - u), false)
				kit:burst(f.T + UP * 0.3 * s, u, math.floor(10 * f.power), 5 * s, C.SAND, 225, 0.2 * s, 0.2, 1)
			end
		end,

		-- Solar Lance (the Sun Lion): a rayed sun kindles behind its mane and fires a lance of sunlight clean through
		-- the foe, rings racing down it, and a fan of rays bursts where it strikes
		["creature_lion_sun_forge@fx1"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local head = f.A.crown + f.V(0, 1.0, 1.3) * s
			local g = env(t, 0.05, 0.3, STRIKE, 0.56)
			if g > 0 then
				sun(f, head, 0.9 * s * g, g)
				kit:converge(head, 2.6 * s, C.YELLOW, seg(t, 0.05, 0.4))
			end
			local d = unit(f.TC - head, f.fwd)
			if seg(t, STRIKE - 0.06, 0.86) ~= nil then
				local reach = ease(math.min(1, (t - STRIKE + 0.06) / 0.06))
				local fade = fadeout(t, 0.58, 0.86)
				local tip = head:Lerp(f.TC + d * 7 * s, reach)
				kit:beam(head, tip, 0.7 * s * (0.5 + 0.5 * fade), C.SUN, 9, fade)
				kit:beam(head, tip, 1.4 * s, C.YELLOW, 4, 0.3 * fade, false)
				for i = 0, 2 do
					local v = ((t - STRIKE) * 2.5 + i / 3) % 1
					kit:ring(head:Lerp(f.TC, v), (0.9 + 0.9 * v) * s, 0.07 * s, C.YELLOW, 8, fade * (1 - v), d, nil, 12)
				end
			end
			local u = blow(f, C.SUN, 1.2, 231)
			if u ~= nil then
				for i = 0, 9 do
					local a = i / 10 * TAU + 0.2
					local ray = f.V(0, math.cos(a), math.sin(a))
					kit:spike(f.TC, f.TC + ray * (1.5 + 5 * ease(u)) * s, 0.35 * s * (1 - u), C.YELLOW, 9, 1 - u)
				end
			end
		end,

		-- Sunrise (the Sun Lion): the ground under the foe glows and a great half sun rises out of it, heat rising
		-- round it; at the blow its rays flare out overhead and a ring of light rolls off it
		["creature_lion_sun_forge@fx2"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local up = env(t, 0.08, STRIKE, 0.64, 0.9)
			if up > 0 then
				local R = 2.4 * s
				local c = f.T + f.fwd * 0.6 * s + UP * mix(-1.0, 0.25, up) * R
				local flare = ease(math.clamp((t - STRIKE + 0.04) / 0.08, 0, 1)) * fadeout(t, 0.6, 0.9)
				kit:orb(c, R * (0.85 + 0.15 * up), C.SUN, 8, up, nil, 3 * up)
				kit:disc(f.T, 4.5 * s * up, C.SUN, 4, 0.5 * up)
				for i = 0, 8 do
					local a = (0.06 + 0.88 * i / 8) * math.pi
					local ray = f.V(0, math.cos(a), math.sin(a))
					local far = c + ray * R * (1.35 + (1.6 + 0.5 * (i % 2)) * flare)
					kit:spike(c + ray * R * 1.05, far, 0.2 * R, C.YELLOW, 8, up)
				end
				for i = 0, 7 do -- motes of heat rising off the ground round it
					local a = i / 8 * TAU
					local v = (t * 2.2 + i * 0.37) % 1
					local at = f.T + f.V(math.cos(a), math.sin(a), 0) * 3.4 * s + UP * 4 * s * v
					kit:spark(at, 0.14 * s * (1 - v), C.YELLOW, 8, up * (1 - v))
				end
			end
			local u = blow(f, C.SUN, 1.3, 233)
			if u ~= nil then
				kit:ring(f.TC, (1.5 + 5 * ease(u)) * s, 0.14 * s * (1 - u), C.YELLOW, 9, 1 - u, f.right, nil, 20)
				kit:beam(f.T, f.T + UP * 10 * s, 1.6 * s * (1 - u), C.SUN, 7, 0.6 * (1 - u), false)
			end
		end,

		-- Void Rend (the Shadow Lion): it comes in dark as its shadow while a ball of night closes on the foe; three
		-- black rifts edged in violet tear open down through it one after another, and the night bursts
		["creature_lion_shadow_forge@fx1"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local st = own(f)
			local go = env(t, 0.05, 0.2, STRIKE, STRIKE + 0.08)
			if go > 0 then
				kit:aura(C.DARK, 0.5 * go)
				S.streak(f, st.trail, f.A.back, 9, 0.8 * s, C.DARK, 0, 0.8 * go)
				S.streak(f, st.low, f.A.back, 7, 0.3 * s, C.SHADOW, 6, 0.6 * go)
			end
			local hold = env(t, 0.14, 0.4, STRIKE, STRIKE + 0.07)
			if hold > 0 then
				kit:ball(f.TC, 1.7 * s * hold, C.DARK, 0, 0.9 * hold)
				kit:converge(f.TC, 4.5 * s, C.SHADOW, seg(t, 0.14, STRIKE))
			end
			for j = -1, 1 do
				local at = STRIKE - 0.06 + 0.05 * (j + 1)
				local v = seg(t, at, at + 0.38)
				if v ~= nil then
					local a = f.TC + f.V(0.9 * j, 2.4 + 0.7 * j, 3.6) * s
					local b = f.TC + f.V(0.9 * j, -2.4 + 0.7 * j, -1.6) * s
					local len = (b - a).Magnitude * ease(math.min(1, v * 5))
					local wide = 0.75 * s * pop(v) + 0.02
					kit:diamond(a:Lerp(b, 0.5), wide, len, C.DARK, 0, 1, 0, b - a)
					kit:diamond(a:Lerp(b, 0.5), wide * 1.5, len * 1.06, C.SHADOW, 7, 0.5 * (1 - v), 0, b - a)
				end
			end
			local u = blow(f, C.SHADOW, 1.2, 241)
			if u ~= nil then
				kit:ring(f.TC, (0.6 + 5 * ease(u)) * s, 0.12 * s * (1 - u), C.SHADOW, 8, 1 - u, f.right, nil, 20)
				kit:burst(f.TC, u, math.floor(12 * f.power), 5 * s, C.DARK, 243, 0.22 * s, 0.4, 0)
			end
		end,

		-- Grave Grasp (the Shadow Lion): a pool of shadow opens under the foe and six great talons of shadow rise out
		-- of it in a ring and clench shut over it like a hand; violet wisps wind up as they sink away
		["creature_lion_shadow_forge@fx2"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local pool = env(t, 0.08, 0.32, 0.72, 0.92)
			if pool > 0 then
				kit:disc(f.T + UP * 0.06, 3.6 * s * pool, C.DARK, 0, 0.85 * pool)
				kit:ring(f.T + UP * 0.1, 3.6 * s * pool, 0.07 * s, C.SHADOW, 6, 0.8 * pool, UP, nil, 16)
			end
			local g = ease(math.clamp((t - 0.2) / (STRIKE - 0.2), 0, 1))
			local fade = fadeout(t, 0.62, 0.88)
			if g > 0 and fade > 0 then
				local shut = ease(math.clamp((t - STRIKE + 0.1) / 0.1, 0, 1))
				for i = 0, 5 do
					local a = i / 6 * TAU + 0.3
					local out = f.V(math.cos(a), math.sin(a), 0)
					local pts = {}
					for j = 0, 6 do
						local v = j / 6
						local lean = (0.15 + 0.85 * shut) * v * v * 2.7 * s
						table.insert(pts, f.T + out * (2.9 * s - lean) + UP * v * 4 * s * g * (0.3 + 0.7 * fade))
					end
					kit:tube(pts, 0.45 * s, C.DARK, 0.3, fade, nil, thin)
					kit:tube(pts, 0.52 * s, C.SHADOW, 5, 0.4 * fade, nil, thin)
				end
			end
			local u = blow(f, C.SHADOW, 1.3, 245)
			if u ~= nil then
				kit:vortex(f.T, 2.2 * s, 5 * s * ease(u), C.SHADOW, t, 3, 5, 0.6 * (1 - u), nil, 0.12 * s)
			end
		end,

		-- Crescent Fall (the Moon Lion): a giant crescent moon turns into being high over the foe inside a pale halo,
		-- then drops edge first and cleaves down through it into the ground, moon shards and a split of light thrown out
		["creature_lion_moon_forge@fx1"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local top = f.TC + UP * 8 * s
			local rest = f.T + UP * 2.4 * s
			local form = ease(math.clamp((t - 0.05) / 0.22, 0, 1))
			local drop = seg(t, 0.32, STRIKE)
			local fade = fadeout(t, 0.62, 0.88)
			if form > 0 and fade > 0 then
				local p = if t < 0.32 then top elseif drop ~= nil then top:Lerp(rest, drop * drop) else rest
				local a = -math.pi / 2 + (1 - ease(math.clamp((t - 0.05) / 0.27, 0, 1))) * 1.5 * TAU
				local facing = f.fwd * math.cos(a) + UP * math.sin(a)
				kit:crescent(p, 2.8 * s * form, 0.5 * s, C.MOON, f.right, facing, 9, fade)
				kit:crescent(p, 2.8 * s * form, 0.17 * s, C.WHITE, f.right, facing, 10, fade)
				if t < STRIKE then
					local left = if drop ~= nil then 1 - drop else 1
					kit:ring(top, 3.6 * s * form, 0.06 * s, C.SILVER, 6, 0.7 * form * left, f.right, nil, 20)
					kit:light(p, C.MOON, 5 * form)
				end
				if drop ~= nil then
					kit:trail({ p, p + UP * 2 * s, p + UP * 4 * s, p + UP * 6 * s }, 2.2 * s, C.MOON, 4, 0.5 * drop)
				end
			end
			local u = blow(f, C.MOON, 1.2, 251)
			if u ~= nil then
				local run = f.fwd * 5 * s * ease(math.min(1, u * 4))
				kit:beam(f.T + UP * 10 * s, f.T, 0.12 * s * (1 - u), C.WHITE, 10, 1 - u)
				kit:beam(f.T - run + UP * 0.1, f.T + run + UP * 0.1, 0.14 * s, C.SILVER, 9, 1 - u)
				for i = 0, 7 do
					local a = i / 8 * TAU
					local q = f.T
						+ f.V(math.cos(a), math.sin(a), 0) * (1 + 3.5 * u) * s
						+ UP * (0.5 + (i % 3) * 0.7 + 4 * u - 5 * u * u) * s
					kit:diamond(q, 0.3 * s, 0.75 * s, C.SILVER, 6, 1 - u, t * 8 + i)
				end
			end
		end,

		-- Eclipse Pulse (the Moon Lion): it roars a full moon up over the foe and a shadow slides across it, the ground
		-- going dark; at the blow the black moon's ring bursts and its light falls on the foe in a pillar, shards of
		-- moonlight drifting up round it
		["creature_lion_moon_forge@fx2"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local R = 1.6 * s
			local moon = f.TC + UP * (0.6 * f.H + 4 * s)
			local up = env(t, 0.05, 0.22, 0.72, 0.9)
			local dark = if t < STRIKE then ease(math.clamp((t - 0.14) / 0.24, 0, 1)) else fadeout(t, 0.56, 0.76)
			local call = seg(t, 0.06, 0.4)
			if call ~= nil then
				roar(f, call, C.MOON)
			end
			if up > 0 then
				kit:orb(moon, R * up, C.SILVER, 6, up, nil, 4 * up * (1 - dark))
				if dark > 0 then -- the shadow slides over it from one side, and off it to the other
					local side = if t < STRIKE then 1 else -1
					local over = moon + f.V(0, 2.2 * R * (1 - dark) * side, 0)
					kit:ball(over, 1.04 * R * up, C.DARK, 0, math.min(1, 4 * dark))
					kit:ring(moon, 1.14 * R, 0.07 * R, C.WHITE, 10, dark * up, f.right, nil, 20)
					kit:disc(f.T, 4.5 * s, C.DARK, 0, 0.6 * dark * up)
				end
			end
			local pillar = env(t, STRIKE - 0.03, STRIKE + 0.04, 0.6, 0.85)
			if pillar > 0 then
				kit:beam(moon, f.T, 1.6 * s * pillar, C.MOON, 8, 0.5 * pillar)
				kit:beam(moon, f.T, 0.6 * s * pillar, C.WHITE, 9, 0.8 * pillar)
				kit:disc(f.T, 4 * s * pillar, C.MOON, 4, 0.6 * pillar, nil, 0.06)
				kit:light(f.TC, C.MOON, 12 * pillar)
			end
			local u = blow(f, C.MOON, 1.3, 253)
			if u ~= nil then
				kit:ring(moon, (1.14 + 3 * ease(u)) * R, 0.07 * R * (1 - u), C.WHITE, 10, 1 - u, f.right, nil, 20)
				for i = 0, 5 do
					local a = i / 6 * TAU + 0.5
					local base = f.T + f.V(math.cos(a), math.sin(a), 0) * 2.8 * s
					kit:diamond(base + UP * 4 * s * ease(u), 0.25 * s, 0.75 * s, C.SILVER, 8, 1 - u, 3 * u + i)
				end
			end
		end,

		-- Sunwheel (the Sahara Guardian): its halo blazes and it hurls a great spinning wheel of sunlight, rayed all
		-- round, that saws through the foe and on up into the sky, sparks pouring off it and violet gems thrown out
		["creature_lion_sahara_forge@fx1"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local st = own(f)
			local halo = f.A.crown + f.V(-2.44, 1.22, -3.33) * (f.H / 12.6)
			if t < 0.3 then
				st.from = halo
			end
			kit:aura(C.GOLD, 0.2 * env(t, 0.05, 0.2, 0.5, 0.7), 5)
			local show = env(t, 0.03, 0.15, 0.58, 0.72)
			if show > 0 then
				local d = unit(f.TC - st.from, f.fwd)
				local p = if t < 0.3
					then halo
					else st.from:Lerp(f.TC, math.min(1, (t - 0.3) / (STRIKE - 0.3)))
						+ (d + UP * 0.6) * 14 * s * math.max(0, t - STRIKE)
				local R = 2.3 * s * (0.45 + 0.55 * ease(math.min(1, t / 0.3)))
				kit:ring(p, R, 0.12 * s, C.SUN, 9, show, f.right, nil, 20)
				kit:ring(p, 0.55 * R, 0.06 * s, C.VIOLET, 7, show, f.right, nil, 8)
				for i = 0, 9 do
					local a = -t * 16 + i / 10 * TAU
					local ray = f.V(0, math.cos(a), math.sin(a))
					kit:spike(p + ray * R * 1.05, p + ray * R * (1.55 + 0.35 * (i % 2)), 0.2 * R, C.YELLOW, 9, show)
				end
				if t >= 0.3 and t < STRIKE then
					S.streak(f, st.trail, p, 7, 1.2 * s, C.SUN, 6, 0.5 * show)
				end
				kit:light(p, C.SUN, 8 * show)
			end
			local u = blow(f, C.SUN, 1.5, 261)
			if u ~= nil then
				if t < 0.62 then -- the wheel's sparks, as it saws
					kit:burst(f.TC, (t * 7) % 1, 8, 3 * s, C.YELLOW, 263 + math.floor(t * 7), 0.12 * s)
				end
				for i = 0, 3 do
					local a = i / 4 * TAU + 0.6
					local q = f.TC
						+ f.V(0.4 * math.cos(a), math.cos(a), math.sin(a)) * (1 + 4 * ease(u)) * s
						+ UP * (2 * u - 3 * u * u) * s
					kit:diamond(q, 0.3 * s, 0.8 * s, C.VIOLET, 7, 1 - u, u * 9 + i)
				end
				kit:burst(f.T + UP * 0.3 * s, u, math.floor(10 * f.power), 6 * s, C.SAND, 265, 0.2 * s, 0.3, 1)
			end
		end,

		-- Pyramid of Dawn (the Sahara Guardian): sand whirls round the foe as four gem-tipped obelisks drive up out of
		-- the ground about it; beams of sun join their tips at a point high above, and at the blow that point pours a
		-- pillar of sunlight down through the foe, a crown of sun spikes and a violet ring bursting from the ground
		["creature_lion_sahara_forge@fx2"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local apex = f.T + UP * 7.5 * s
			local w = env(t, 0.05, 0.2, 0.36, STRIKE)
			if w > 0 then
				kit:vortex(f.T, 2.6 * s, 4 * s * w, C.SAND, t, 3, 1.5, 0.45 * w, nil, 0.2 * s)
			end
			local up = env(t, 0.06, 0.3, 0.68, 0.9)
			local link = env(t, 0.26, 0.4, 0.62, 0.75)
			if up > 0 then
				for i = 0, 3 do
					local a = i / 4 * TAU + TAU / 8
					local base = f.T + f.V(math.cos(a), math.sin(a), 0) * 3.2 * s
					local tip = base + UP * 4.5 * s * up
					kit:spike(base, tip, 0.5 * s, C.SAND, 1, 1)
					kit:diamond(tip + UP * 0.4 * s, 0.3 * s, 0.8 * s, C.VIOLET, 7, up, t * 6)
					if link > 0 then
						kit:beam(tip, tip:Lerp(apex, link), 0.12 * s, C.YELLOW, 9, link)
					end
				end
			end
			if link > 0 then
				kit:orb(apex, 0.9 * s * link, C.SUN, 8, link, nil, 5 * link)
			end
			local pillar = env(t, STRIKE - 0.03, STRIKE + 0.03, 0.62, 0.8)
			if pillar > 0 then
				kit:beam(apex, f.T, 1.5 * s * pillar, C.SUN, 10, pillar)
				kit:beam(apex, f.T, 2.2 * s * pillar, C.VIOLET, 5, 0.35 * pillar, false)
				kit:light(f.TC, C.SUN, 14 * pillar)
			end
			local u = blow(f, C.SUN, 1.5, 267)
			if u ~= nil then
				kit:ring(f.T + UP * 0.1, (1 + 6 * ease(u)) * s, 0.1 * s, C.VIOLET, 7, 1 - u, nil, nil, 16)
				for i = 0, 7 do
					local a = i / 8 * TAU
					local out = f.V(math.cos(a), math.sin(a), 0)
					local base = f.T + out * 1.6 * s
					local tall = (2.6 + 1.4 * (i % 2)) * s * pop(u)
					kit:spike(base, base + (out * 0.45 + UP).Unit * tall, 0.36 * s, C.YELLOW, 8, 1 - u * u)
				end
			end
		end,

		-- Tyrant Jaws (the Dino Lion): its roar rolls out in ember rings and the jaws of a giant fossil skull open
		-- round the foe, ember-eyed, a row of bone fangs above and a row below; they crash shut on it and amber
		-- shards and bone chips fly
		["creature_lion_dino_forge@fx1"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local call = seg(t, 0.05, 0.38)
			if call ~= nil then
				roar(f, call, C.EMBER)
			end
			local show = env(t, 0.1, 0.28, 0.72, 0.9)
			if show > 0 then
				local shut = ease(math.clamp((t - STRIKE + 0.09) / 0.09, 0, 1))
				local gap = mix(3.0, 0.1, shut) * s
				kit:orb(f.TC, 1.3 * s, C.EMBER, 6, 0.45 * show * (1 - shut), false)
				for side = -1, 1, 2 do
					for j = -2, 2 do -- (the jaws hinge on the lion's side of it: the gap is wider beyond)
						local tip = f.TC + f.V(0, (0.8 * j + 0.2 * side) * s, 0) + UP * side * gap * (1 - 0.18 * j)
						local len = (2.0 - 0.3 * math.abs(j)) * s * show
						kit:spike(tip + UP * side * len, tip, 0.42 * s, C.WHITE, 0.5, 1)
					end
					local gum = UP * side * (gap + 2.0 * s)
					kit:beam(
						f.TC + f.V(0, 2.2 * s, 0) + gum * 0.8,
						f.TC + f.V(0, -2.0 * s, 0) + gum * 1.15,
						0.4 * s * show,
						C.WHITE,
						0.5,
						1,
						false
					)
					local eye = f.TC + f.V(0.7 * side * s, 1.2 * s, 0) + UP * (gap + 3.0 * s)
					kit:orb(eye, 0.3 * s, C.EMBER, 9, show, nil, 2)
				end
			end
			local u = blow(f, C.EMBER, 1.2, 271)
			if u ~= nil then
				for i = 0, 5 do
					local a = i / 6 * TAU + 0.4
					local q = f.TC
						+ f.V(0.4 * math.sin(a), math.cos(a), math.sin(a)) * (0.8 + 4 * ease(u)) * s
						+ UP * (2 * u - 3 * u * u) * s
					kit:diamond(q, 0.28 * s, 0.75 * s, C.AMBER, 7, 1 - u, u * 9 + i)
				end
				kit:burst(f.TC, u, math.floor(10 * f.power), 4.5 * s, C.WHITE, 272, 0.16 * s, 0.6, 0.5)
			end
		end,

		-- Extinction Strike (the Dino Lion): a burning rock falls slantwise out of the sky behind it, trailing fire,
		-- onto a glowing mark under the foe; a column of fire goes up, rocks and bone spikes are thrown from the
		-- crater, and a wave of embers rolls out
		["creature_lion_dino_forge@fx2"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local st = own(f)
			local fall = seg(t, 0.1, STRIKE)
			if fall ~= nil then
				local p = (f.TC - f.fwd * 10 * s + UP * 13 * s):Lerp(f.T + UP * 0.9 * s, fall ^ 1.5)
				S.streak(f, st.trail, p, 8, 1.7 * s, C.FIRE, 6, 0.7)
				S.streak(f, st.low, p, 6, 0.8 * s, C.AMBER, 8, 0.8)
				kit:ball(p, 1.1 * s, C.ROCK, 0, 1)
				kit:orb(p, 1.6 * s, C.EMBER, 6, 0.6, false, 4)
				kit:disc(f.T, 3 * s * fall, C.EMBER, 4, 0.45 * fall)
				kit:ring(f.T + UP * 0.1, 3 * s * (1.6 - 0.6 * fall), 0.06 * s, C.AMBER, 7, fall, nil, nil, 16)
			end
			local u = blow(f, C.EMBER, 1.4, 273)
			if u ~= nil then
				kit:beam(f.T, f.T + UP * 8 * s * ease(math.min(1, u * 5)), 1.5 * s * (1 - u), C.FIRE, 8, 1 - u)
				for i = 0, 7 do
					local a = i / 8 * TAU + 0.3
					local out = f.V(math.cos(a), math.sin(a), 0)
					local rock = f.T + out * (1 + 4 * u) * s + UP * math.max(0, 7 * u - 8 * u * u) * s
					kit:ball(rock, (0.5 - 0.2 * (i % 2)) * s, C.ROCK, 0, 1 - u * u)
					if i % 2 == 0 then
						local base = f.T + out * 2.2 * s
						kit:spike(base, base + (UP + out * 0.5).Unit * 3.2 * s * pop(u), 0.4 * s, C.WHITE, 0.5, 1)
					end
				end
				kit:burst(f.TC, u, math.floor(14 * f.power), 6 * s, C.AMBER, 275, 0.16 * s, 1.2)
				if u > 0.2 then
					local v = (u - 0.2) / 0.8
					kit:shock(f.T + UP * 0.08, (1 + 7 * ease(v)) * s, 0.1 * s, C.AMBER, 1 - v)
				end
			end
		end,

		-- Spine Volley (the Lionfish Lion): its long striped spines fan up off its back, red and white, then loose in
		-- a volley that arcs over and stakes the foe one after another, each with a spurt of venom; striped rings roll
		-- out and venom bubbles up from a violet pool
		["creature_lion_ocean_forge@fx1"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local st = own(f)
			if t < 0.3 then
				st.from = f.A.back
			end
			local g = ease(math.clamp((t - 0.05) / 0.2, 0, 1))
			local fade = fadeout(t, 0.68, 0.9)
			for i = 0, 6 do
				local a = 0.45 + 0.37 * i
				local e = f.V(0.3 * (i % 3 - 1), math.cos(a), math.sin(a)).Unit
				local land = STRIKE + 0.022 * i
				local base: Vector3, tip: Vector3
				if t < 0.3 then
					base, tip = st.from, st.from + e * 3 * s * g
				elseif t < land then
					local v = (t - 0.3) / (land - 0.3)
					local a0, b0 = st.from + e * 3 * s, f.TC + e * 0.2 * s
					local c = (a0 + b0) / 2 + UP * 4 * s
					tip = bez(a0, c, b0, v)
					base = tip + unit(bez(a0, c, b0, v - 0.1) - tip, e) * 3 * s
				else
					base, tip = f.TC + e * 3.2 * s, f.TC + e * 0.2 * s
				end
				if g > 0 and fade > 0 then
					kit:spike(base, tip, 0.22 * s, if i % 2 == 0 then C.ROSE else C.WHITE, 7, fade)
					kit:spark(tip, 0.2 * s, C.VIOLET, 9, fade)
				end
				local v = seg(t, land, land + 0.3)
				if v ~= nil then
					kit:burst(f.TC + e * 0.2 * s, v, 4, 2 * s, C.VIOLET, 281 + i, 0.14 * s, 0.6)
				end
			end
			local u = blow(f, C.ROSE, 1.1, 289)
			if u ~= nil then
				kit:disc(f.T, 3.2 * s * ease(math.min(1, u * 3)), C.VIOLET, 3, 0.5 * (1 - u))
				for i = 0, 1 do
					local v = u - 0.18 * i
					if v > 0 then
						local colour = if i == 0 then C.ROSE else C.WHITE
						kit:ring(f.T + UP * 0.1, (1 + 5.5 * ease(v)) * s, 0.12 * s, colour, 8, 1 - u, nil, nil, 20)
					end
				end
				for i = 0, 7 do
					local a = i / 8 * TAU
					local v = (u * 1.5 + i * 0.29) % 1
					local q = f.T + f.V(math.cos(a), math.sin(a), 0) * 1.8 * s + UP * 4.5 * s * v
					kit:spark(
						q,
						0.26 * s * (1 - 0.5 * v),
						if i % 2 == 0 then C.VIOLET else C.PINK,
						8,
						(1 - u) * (1 - v)
					)
				end
			end
		end,

		-- Reef Bloom (the Lionfish Lion): a whirl of sea water winds up round the foe, and at the blow a great fan of
		-- red and white fin spines, webbed between, bursts open out of the ground all round it as a column of water
		-- shoots up through the middle and striped rings roll out
		["creature_lion_ocean_forge@fx2"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local w = env(t, 0.06, 0.25, STRIKE, 0.6)
			if w > 0 then
				kit:vortex(f.T, 2.8 * s, 4.5 * s * w, C.SEA, t, 4, 4, 0.5 * w, nil, 0.14 * s)
				kit:disc(f.T, 3.6 * s * w, C.AQUA, 3, 0.4 * w)
			end
			local open = ease(math.clamp((t - STRIKE + 0.06) / 0.08, 0, 1)) * fadeout(t, 0.66, 0.9)
			if open > 0 then
				local tips = {}
				for i = 0, 11 do
					local a = i / 12 * TAU
					local out = f.V(math.cos(a), math.sin(a), 0)
					local base = f.T + out * 1.2 * s
					local tip = base + (out * 0.75 + UP).Unit * (4.6 + 0.8 * (i % 2)) * s * open
					tips[i + 1] = tip
					kit:spike(base, tip, 0.3 * s, if i % 2 == 0 then C.ROSE else C.WHITE, 7, 1)
				end
				for i = 1, 12 do -- the fin's web between the spines
					kit:triangle(f.T, tips[i], tips[i % 12 + 1], C.ROSE, 3, 0.3 * open, 0.05)
				end
			end
			local u = blow(f, C.AQUA, 1.2, 291)
			if u ~= nil then
				kit:beam(f.T, f.T + UP * 9 * s * ease(math.min(1, u * 5)), 1.3 * s * (1 - u), C.AQUA, 6, 0.7 * (1 - u))
				kit:burst(f.TC, u, math.floor(12 * f.power), 6 * s, C.SEA, 293, 0.2 * s, 1.2)
				for i = 0, 1 do
					local v = u - 0.18 * i
					if v > 0 then
						local colour = if i == 0 then C.ROSE else C.WHITE
						kit:ring(f.T + UP * 0.1, (1 + 6 * ease(v)) * s, 0.12 * s, colour, 8, 1 - u, nil, nil, 20)
					end
				end
			end
		end,
	}
	-- (its claws are the Lion's own, and so are their effects)
	for _, name in { "clawrush", "maul" } do
		spells[`creature_lion_dino_forge@{name}`] = spells[`creature_lion_forge@{name}`]
	end
	return spells
end
