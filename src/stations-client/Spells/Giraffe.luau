--!strict
-- The giraffes' spells (magic.py's giraffe and its variants). Drawn afresh each frame: see Spells.
return function(S: any)
	local C, Z, ease, seg, env, bez = S.C, S.Z, S.ease, S.seg, S.env, S.bez
	local TAU = S.TAU

	-- the staged power attacks' (STATION-277): Diamond Lash's throw and hit, Brilliant Cut's hit (their books')
	local THROW, LASH, CUT = 0.62, 19 / 24, 82 / 24
	local UP = Vector3.yAxis
	local staged: { [any]: any } = setmetatable({}, { __mode = "k" }) -- each cast's own

	return {
		-- Sky Lance: points its head at the sky; a great spear of light forms high over the target and plunges into it
		giraffe = function(f)
			local k, t = f.k, f.t
			local crown = f.A.crown
			local up = env(t, 0.3, 0.45, 0.8, 0.9)
			if up > 0 then
				f.kit:beam(crown, crown + Z(f.sky * 1.2), 0.1 * k, C.LAV, 6, up)
			end
			local top = f.T + Z(f.sky)
			local form = env(t, 0.4, 0.82, 2, 3)
			if t < 0.86 and form > 0 then
				f.kit:spike(top + Z(2.5 * k), top - Z(3.5 * k * form), 0.7 * k * form, C.WHITE, 9, form)
				f.kit:orb(top + Z(2.5 * k), 1.2 * k * form, C.LAV, 5, 0.6 * form, false)
				f.kit:ring(top, 2.4 * k * form, 0.1 * k, C.LAV, 6, form)
			end
			local u = seg(t, 0.86, S.IMPACT)
			if u ~= nil then
				local tip = top:Lerp(f.T + Z(0.6 * k), ease(u))
				f.kit:spike(tip + Z(6 * k), tip, 0.7 * k, C.WHITE, 10, 1)
				local pts = {}
				for i = 0, 4 do
					table.insert(pts, tip + Z((6 + 2 * i) * k))
				end
				f.kit:trail(pts, 1.4 * k, C.LAV, 4, 0.5)
			end
			u = seg(t, S.IMPACT, 1.45)
			if u ~= nil then
				f.kit:spike(f.T + Z(6 * k), f.T - Z(0.5 * k), 0.7 * k, C.WHITE, 9, 1 - u)
				for i = 0, 5 do -- shards kicked up
					local a = i / 6 * TAU
					local q = f.T
						+ f.V(math.cos(a), math.sin(a), 0) * (1 + 2 * u) * k
						+ Z(2.5 * k * math.sin(math.pi * math.min(1, u * 1.5)))
					f.kit:diamond(q, 0.25 * k, 0.6 * k, C.LAV, 6, 1 - u, t * 8)
				end
			end
			S.impact(f, C.LAV, 4, 35)
		end,

		-- Thorn Grove: stamps; roots burrow to the target and thorny acacia branches erupt all round it, leaves flying
		creature_giraffe_acacia_forge = function(f)
			local k, t = f.k, f.t
			local feet = S.ground(f, (f.A.paw_l + f.A.paw_r) / 2)
			local u = seg(t, 0.45, 0.9)
			if u ~= nil or t > 0.9 then -- roots burrow along under the ground, leaves sparkling where they pass
				local reach = if u ~= nil then ease(u) else 1.0
				local fade = 1 - ease(math.max(0, (t - 1.2) / 0.3))
				for _, j in { -1, 1 } do
					local pts = {}
					for s = 0, 8 do
						table.insert(
							pts,
							feet:Lerp(f.T, reach * s / 8) + f.V(j * (0.5 + 0.4 * math.sin(s * 1.7)), 0, 0.08) * k
						)
					end
					f.kit:tube(pts, 0.18 * k, Color3.new(0.35, 0.22, 0.1), 0, fade)
				end
				f.kit:spark(feet:Lerp(f.T, reach) + Z(0.3 * k), 0.25 * k, C.LEAF, 7, fade)
			end
			u = seg(t, 0.88, 1.55)
			if u ~= nil then -- thorny branches erupt round it
				local g = ease(math.min(1, u * 4)) * (1 - ease(math.max(0, (u - 0.65) / 0.35)))
				local function taper(x: number): number
					return 1 - 0.7 * x
				end
				for i = 0, 5 do
					local a = i / 6 * TAU + 0.2
					local d = f.V(math.cos(a), math.sin(a), 0)
					local b = f.T + d * 2.0 * k
					local pts = {}
					for s = 0, 5 do
						table.insert(pts, b + (d * -0.8 * s / 5 + Z(3.5 * s / 5) + d * 0.4 * math.sin(s)) * k * g)
					end
					f.kit:tube(pts, 0.22 * k, Color3.new(0.35, 0.22, 0.1), 0.2, 1, nil, taper)
					for _, s in { 2, 3, 4 } do
						local q = pts[s + 1]
						f.kit:spike(q, q + (d + Z(0.5)).Unit * 0.8 * k * g, 0.1 * k, Color3.new(0.95, 0.9, 0.7), 1, 1)
					end
					f.kit:ball(pts[#pts], 0.55 * k * g, C.LEAF, 1.5, 1)
				end
				f.kit:burst(f.TC, u, 16, 4 * k, C.LEAF, 81, 0.18 * k, nil, 4)
			end
			S.impact(f, C.LEAF, 3, 83, nil, false)
		end,

		-- Diamond Prison: its horns flash and throw a diamond over the target; diamond pillars slam down round it into a
		-- cage, then shatter
		creature_giraffe_diamond_forge = function(f)
			local k, t = f.k, f.t
			local crown = f.A.crown
			local g = env(t, 0.25, 0.65, 0.8, 0.88)
			if g > 0 then
				f.kit:orb(crown, 0.6 * k * g, C.DIAMOND, 9, g, nil, 3 * g)
			end
			local u = seg(t, 0.62, 0.84)
			if u ~= nil then -- a shard of light arcs over to the target
				local p = bez(crown, (crown + f.TC) / 2 + Z(4 * k), f.TC + Z(4 * k), ease(u))
				f.kit:diamond(p, 0.4 * k, 1.2 * k, C.DIAMOND, 9, 1, t * 10)
			end
			u = seg(t, 0.82, 1.55)
			if u ~= nil then -- diamond pillars slam down round it into a cage, then shatter
				local close = ease(math.min(1, (t - 0.82) / (S.IMPACT - 0.82)))
				local shatter = seg(t, 1.15, 1.55)
				for i = 0, 5 do
					local a = i / 6 * TAU
					local d = f.V(math.cos(a), math.sin(a), 0)
					if shatter == nil then
						local p = f.T + d * (2.0 - 0.6 * close) * k + Z((2.2 + 6 * (1 - close)) * k)
						f.kit:diamond(p, 0.5 * k, 4.6 * k, C.DIAMOND, 6, 0.85, a)
					else
						for j = 0, 2 do
							local q = f.T
								+ d * (1.4 + 3 * shatter) * k
								+ Z((1 + j * 1.4) * k + 2 * k * shatter - 3 * k * shatter * shatter)
							f.kit:diamond(q, 0.3 * k, 0.8 * k, C.DIAMOND, 7, 1 - shatter, t * 9 + j)
						end
					end
				end
				if shatter == nil and t >= S.IMPACT then
					f.kit:ring(f.T + Z(4.4 * k), 1.6 * k, 0.12 * k, C.WHITE, 8, 1)
				end
			end
			S.impact(f, C.DIAMOND, 3.5, 85)
		end,

		-- Amber Burst: resin wells up on its crown and is flung at the target; it hardens round it into a block of amber
		-- that holds it, then cracks apart
		creature_giraffe_amber_forge = function(f)
			local k, t = f.k, f.t
			local crown = f.A.crown
			local g = env(t, 0.25, 0.65, 0.8, 0.88)
			if g > 0 then
				f.kit:orb(crown, 0.6 * k * g, C.AMBER, 9, g, nil, 3 * g)
			end
			local u = seg(t, 0.62, 0.9)
			if u ~= nil then -- three globs of resin arc over to the target
				for i = -1, 1 do
					local v = math.clamp(u * 1.15 - 0.07 * (i + 1), 0, 1)
					local p = bez(crown, (crown + f.TC) / 2 + Z(4 * k) + f.V(i * 1.2, 0, 0) * k, f.TC, ease(v))
					f.kit:ball(p, 0.35 * k, C.AMBER, 6, 1)
				end
			end
			u = seg(t, 0.88, 1.55)
			if u ~= nil then -- the resin hardens round it, holds, then cracks apart
				local grow = ease(math.min(1, (t - 0.88) / (S.IMPACT - 0.88)))
				local crack = seg(t, 1.2, 1.55)
				if crack == nil then
					f.kit:orb(f.TC, 2.2 * k * grow, C.AMBER, 5, 0.75, false)
					f.kit:ring(f.T + Z(0.2 * k), 2.4 * k * grow, 0.14 * k, C.AMBER, 7, 1)
				else
					for i = 0, 7 do
						local a = i / 8 * TAU
						local d = f.V(math.cos(a), math.sin(a), 0)
						local q = f.TC
							+ d * (1.2 + 3 * crack) * k
							+ Z((i % 3) * 0.8 * k + 2 * k * crack - 3 * k * crack * crack)
						f.kit:diamond(q, 0.35 * k, 0.7 * k, C.AMBER, 7, 1 - crack, t * 9 + i)
					end
				end
			end
			S.impact(f, C.AMBER, 3.5, 87)
		end,

		-- Diamond Lash (STATION-277: the Diamond Giraffe's ★, performed by its model; it stays on its spot): shards of
		-- diamond gather round its horns as its neck winds out; the whip of it flings them in a fan with a crescent of
		-- light, and they break on the foe
		["creature_giraffe_diamond_forge@lash"] = function(f)
			local k, t, kit = f.k, f.t, f.kit
			local st = staged[f]
			if st == nil then
				st = {}
				staged[f] = st
			end
			local crown = f.A.crown
			local g = env(t, 0.1, 0.5, THROW, THROW + 0.05)
			if g > 0 then -- the wind-up
				kit:orb(crown, 0.5 * k * g, C.DIAMOND, 9, g, nil, 3 * g)
				for i = 0, 4 do
					local a = i / 5 * TAU + t * 5
					local p = crown + f.V(math.cos(a), math.sin(a), 0.3) * 1.1 * k
					kit:diamond(p, 0.16 * k * g, 0.5 * k * g, C.DIAMOND, 8, g, t * 8 + i)
				end
			end
			if st.from == nil and t >= THROW then
				st.from = crown
			end
			local u = seg(t, THROW, LASH)
			if u ~= nil and st.from then -- the lash
				local from: Vector3 = st.from
				local way = (f.TC - from).Unit
				for i = -2, 2 do
					local to = f.TC + UP * i * 0.35 * (f.TC - f.T).Y
					local p = bez(from, (from + to) / 2 + UP * (1.5 + i) * k, to, u)
					kit:diamond(p, 0.22 * k, 1.0 * k, C.DIAMOND, 8, 1, nil, way)
				end
				local mid = from:Lerp(f.TC, u) + UP * 6 * k * u * (1 - u)
				kit:crescent(mid, 1.6 * k, 0.14 * k, C.WHITE, f.right, way, 8, 0.8)
			end
			u = seg(t, LASH, LASH + 0.6)
			if u ~= nil then
				kit:star(f.TC, 4 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.DIAMOND, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, (0.6 + 4 * ease(u)) * k, 0.1 * k, C.DIAMOND, 1 - u)
				kit:burst(f.TC, u, 14, 4.5 * k, C.WHITE, 161, 0.15 * k, 0.8)
				for i = 0, 5 do -- the shards break on it
					local a = i / 6 * TAU
					local q = f.TC
						+ f.V(math.cos(a), math.sin(a), 0) * (0.6 + 2.4 * u) * k
						+ UP * (2.2 * u - 3 * u * u) * k
					kit:diamond(q, 0.2 * k, 0.6 * k, C.DIAMOND, 7, 1 - u, t * 9 + i)
				end
				kit:light(f.TC, C.DIAMOND, 9 * (1 - u))
			end
		end,

		-- Brilliant Cut (STATION-277: the Diamond Giraffe's ★★★, performed by its model): a great diamond forms high
		-- over the foes while its head is at the sky, and hangs there turning as it gallops up; reared, its horns
		-- blaze and take hold of it, and it falls point first on their stroke: a line of light down through the foes
		-- and along the ground under them, the diamond breaking into its facets, and its dust settling over them
		["creature_giraffe_diamond_forge@cut"] = function(f)
			local k, t, kit, L, H = f.k, f.t, f.kit, f.L, f.H
			local st = staged[f]
			if st == nil then
				st = { trail = {} }
				staged[f] = st
			end
			local crown = f.A.crown
			local foe = (f.TC - f.T).Y
			local high = f.T + UP * 1.1 * H
			local tall, wide = 0.45 * H, 0.11 * L
			local form = ease(math.clamp((t - 0.4) / 1.0, 0, 1))
			local fall = math.clamp((t - CUT + 0.14) / 0.14, 0, 1)
			local at = high:Lerp(f.T + UP * tall / 2, fall * fall)
			if form > 0 and t < CUT + 0.06 then -- the great diamond
				kit:diamond(at, wide * form, tall * form, C.DIAMOND, 6, 0.9, t * 1.5)
				kit:ring(at, 1.5 * wide * form, 0.05 * wide, C.WHITE, 7, 0.8 * form, UP)
				kit:light(at, C.DIAMOND, 8 * form)
				for i = 0, 5 do -- glints round it
					local a = i / 6 * TAU - t * 2
					local p = at + f.V(math.cos(a), math.sin(a), 0) * 1.8 * wide + UP * math.sin(t * 3 + i) * 0.3 * tall
					kit:spark(p, 0.1 * k, C.WHITE, 9, form)
				end
			end
			local up = env(t, 0.3, 0.55, 1.15, 1.35)
			if up > 0 then -- its horns' light to the sky
				kit:beam(crown, crown + UP * 0.6 * f.sky, 0.08 * k, C.DIAMOND, 6, up)
				kit:orb(crown, 0.5 * k * up, C.DIAMOND, 9, up, nil, 3 * up)
			end
			local hold = env(t, 2.85, 3.1, CUT - 0.1, CUT)
			if hold > 0 then -- reared: its horns blaze and take hold of it
				kit:orb(crown, 0.6 * k * hold, C.WHITE, 9, hold, nil, 4 * hold)
				kit:beam(crown, at, 0.05 * k, C.DIAMOND, 7, 0.7 * hold)
			end
			if t >= 1.45 and t < 2.8 then -- the gallop: light streaming off its horns
				S.streak(f, st.trail, crown, 9, 0.4 * k, C.DIAMOND, 6, 0.5)
			end
			local u = seg(t, CUT, CUT + 0.8)
			if u ~= nil then -- the cut
				local thin, reach = (1 - u) ^ 2, 0.9 * L * ease(math.min(1, u * 4))
				kit:beam(high + UP * 0.3 * H, f.T, 0.25 * k * thin, C.WHITE, 10, thin)
				local line = { f.T - f.fwd * reach + UP * 0.1, f.T + f.fwd * reach + UP * 0.1 }
				kit:tube(line, 0.12 * k * (1 - u), C.DIAMOND, 8, 1 - u)
				kit:star(f.TC, 7 * k * (0.6 + 0.4 * ease(math.min(1, u * 4))), C.WHITE, (1 - u) ^ 1.5)
				kit:shock(f.T + UP * 0.08, 0.8 * k + 1.2 * L * ease(u), 0.14 * k, C.DIAMOND, 1 - u)
				kit:ring(f.TC, (0.6 + 2.6 * ease(u)) * k, 0.12 * k, C.WHITE, 8, 1 - u, f.fwd)
				kit:burst(f.TC, u, 20, 6 * k, C.DIAMOND, 163, 0.18 * k, 0.6)
				kit:light(f.TC, C.DIAMOND, 14 * (1 - u))
			end
			u = seg(t, CUT, CUT + 1.2)
			if u ~= nil then -- its facets, thrown up and out, turning
				for i = 0, 8 do
					local a = i / 9 * TAU + 0.3
					local out = f.V(math.cos(a), math.sin(a), 0) * (0.4 + ((i * 0.37) % 1)) * L * u
					local q = f.T + out + UP * (0.5 * tall + 1.6 * H * u - 1.9 * H * u * u)
					kit:diamond(q, 0.3 * wide, 0.25 * tall, C.DIAMOND, 7, 1 - u, t * 7 + i)
				end
			end
			local dust = env(t, CUT + 0.3, CUT + 0.6, 4.2, 4.9)
			if dust > 0 then -- diamond dust settling over them
				for i = 0, 11 do
					local v = (t * 0.5 + i * 0.29) % 1
					local out = f.V(math.cos(i * 2.4), math.sin(i * 2.4), 0) * 0.5 * L * (0.3 + 0.7 * ((i * 0.618) % 1))
					kit:spark(f.T + out + UP * (1 - v) * 2.2 * foe, 0.09 * k, C.WHITE, 9, dust * (1 - v))
				end
			end
		end,
	}
end
