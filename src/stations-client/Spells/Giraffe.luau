--!strict
-- The giraffes' spells (magic.py's giraffe and its variants). Drawn afresh each frame: see Spells.
return function(S: any)
	local C, Z, ease, seg, env, bez = S.C, S.Z, S.ease, S.seg, S.env, S.bez
	local TAU = S.TAU

	-- the staged power attacks' (STATION-277): Diamond Lash's throw and hit, Brilliant Cut's hit (their books')
	local THROW, LASH, CUT = 0.62, 19 / 24, 82 / 24
	local UP = Vector3.yAxis
	local staged: { [any]: any } = setmetatable({}, { __mode = "k" }) -- each cast's own
	-- the other giraffes' staged power attacks (STATION-279): their hits are the books' too
	local HIT1, HIT3 = LASH, CUT
	local own, hit = S.own, S.hit
	local BROWN, CREAM = Color3.new(0.35, 0.22, 0.1), Color3.new(0.95, 0.9, 0.7)
	-- the regular attack's looks: when its blow lands, and when the last of it must be gone (the clip is 0.95 s)
	local BLOW, DONE = 0.44, 0.92
	local function unit(v: Vector3, other: Vector3): Vector3
		return if v.Magnitude > 1e-3 then v.Unit else other
	end
	local function slim(x: number): number
		return 1 - 0.7 * x
	end

	local spells = {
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

		-- Sky Kick (STATION-279: the Giraffe's ★, performed by its model): it gallops in with light streaming off its
		-- hoof, and chops it down in a crescent of light that goes through the foe as a short lance
		["creature_giraffe_forge@skykick"] = function(f)
			local t, kit, L, H = f.t, f.kit, f.L, f.H
			local st = own(f)
			local hoof = f.A.paw_r
			if t >= 0.3 and t < HIT1 + 0.1 then
				S.streak(f, st.trail, hoof, 9, 0.02 * L, C.LAV, 6, 0.6)
			end
			local u = seg(t, 0.64, HIT1)
			if u ~= nil then -- the chop
				kit:crescent(hoof, 0.12 * L, 0.012 * L, C.WHITE, f.right, (f.fwd - UP).Unit, 8, 0.9 * u)
				kit:orb(hoof, 0.03 * L, C.LAV, 9, u, nil, 3 * u)
			end
			u = seg(t, HIT1, HIT1 + 0.6)
			if u ~= nil then
				hit(f, u, C.LAV, 1, 171)
				kit:spike(f.TC + UP * 0.45 * H * (1 - u), f.T, 0.03 * L * (1 - u), C.WHITE, 9, 1 - u)
				kit:ring(f.TC, (0.04 + 0.12 * ease(u)) * L, 0.006 * L, C.WHITE, 8, 1 - u, f.fwd)
			end
		end,

		-- Rain of Lances (the Giraffe's ★★★): its horns' light goes to the sky and a great lance forms over the foes,
		-- six more in a ring round it; they hang as it gallops up, the great one falls on its stroke, and the six rain
		-- one after another while its head is at the sky again
		["creature_giraffe_forge@lancerain"] = function(f)
			local t, kit, L, H = f.t, f.kit, f.L, f.H
			local st = own(f)
			local crown = f.A.crown
			local high = f.T + UP * 0.7 * H -- (no higher: the wide shot's top)
			local long, wide = 0.3 * H, 0.03 * L -- a lance
			local up = math.max(env(t, 0.3, 0.55, 1.15, 1.35), env(t, 3.95, 4.15, 4.7, 4.9))
			if up > 0 then -- its horns' light to the sky
				kit:beam(crown, crown + UP * 0.6 * f.sky, 0.004 * L, C.LAV, 6, up)
				kit:orb(crown, 0.025 * L * up, C.LAV, 9, up, nil, 3 * up)
			end
			local form = ease(math.clamp((t - 0.4) / 0.9, 0, 1))
			local function lance(tip: Vector3, alpha: number, scale: number) -- point down, its point at `tip`
				kit:spike(tip + UP * long * scale, tip, wide * scale, C.WHITE, 9, alpha)
				kit:orb(tip + UP * long * scale, 1.6 * wide * scale, C.LAV, 5, 0.6 * alpha, false)
			end
			local fall = math.clamp((t - HIT3 + 0.14) / 0.14, 0, 1)
			if form > 0 and t < HIT3 + 0.5 then -- the great lance
				lance(high:Lerp(f.T, fall * fall), if t < HIT3 then form else 1 - (t - HIT3) / 0.5, 1.5 * form)
				if t < HIT3 then
					kit:ring(high + UP * 0.75 * long, 0.2 * L * form, 0.004 * L, C.LAV, 6, form, UP)
				end
			end
			for i = 0, 5 do -- the six round it
				local a = i / 6 * TAU + 0.4
				local out = f.V(math.cos(a), math.sin(a), 0) * 0.32 * L
				local go = 3.95 + 0.13 * i
				local drop = math.clamp((t - go) / 0.14, 0, 1)
				local alpha = if t < go + 0.14 then form else 1 - (t - go - 0.14) / 0.5
				if form > 0 and alpha > 0 then
					lance((high + out):Lerp(f.T + out, drop * drop), alpha, 1)
				end
				local v = seg(t, go + 0.14, go + 0.5)
				if v ~= nil then
					kit:shock(f.T + out + UP * 0.08, (0.02 + 0.1 * ease(v)) * L, 0.005 * L, C.LAV, 1 - v)
					kit:spark(f.T + out + UP * 0.2, 0.012 * L, C.WHITE, 9, 1 - v)
				end
			end
			if t >= 1.45 and t < 2.8 then
				S.streak(f, st.trail, crown, 9, 0.02 * L, C.LAV, 6, 0.5)
			end
			local u = seg(t, HIT3, HIT3 + 0.8)
			if u ~= nil then
				hit(f, u, C.LAV, 1.6, 173)
				kit:beam(high + UP * 0.3 * H, f.T, 0.012 * L * (1 - u) ^ 2, C.WHITE, 10, (1 - u) ^ 2)
			end
		end,

		-- Thorn Lash (the Acacia Giraffe's ★; it stays on its spot): a thorny vine grows off its horns and arches over
		-- its neck as it winds back; the crack of its neck throws the vine out to the foe, where its thorns go through
		["creature_giraffe_acacia_forge@thornlash"] = function(f)
			local t, kit, L, H = f.t, f.kit, f.L, f.H
			local crown = f.A.crown
			local len = ease(math.clamp((t - 0.1) / 0.45, 0, 1))
			local alpha = 1 - math.clamp((t - 1.1) / 0.4, 0, 1)
			if len > 0 and alpha > 0 then
				local reach = ease(math.clamp((t - 0.62) / (HIT1 - 0.62), 0, 1)) -- how far its crack has run
				local back = crown - f.fwd * 0.3 * L + UP * 0.12 * H
				local tip = bez(back, (crown + f.TC) / 2 + UP * 0.5 * H, f.TC, reach)
				local ctrl = (crown + tip) / 2 + UP * 0.3 * H * (1 - 0.8 * reach)
				local pts = {}
				for s = 0, 10 do
					local p = bez(crown, ctrl, tip, s / 10 * len)
					table.insert(pts, p)
					if s % 2 == 1 then
						kit:spike(p, p + UP * 0.03 * L, 0.006 * L, CREAM, 1, alpha)
						kit:ball(p - UP * 0.012 * L, 0.012 * L, C.LEAF, 1.5, alpha)
					end
				end
				kit:tube(pts, 0.013 * L, BROWN, 0.2, alpha)
				kit:spark(pts[#pts], 0.015 * L, C.LEAF, 7, alpha)
			end
			local u = seg(t, HIT1, HIT1 + 0.6)
			if u ~= nil then
				hit(f, u, C.LEAF, 1, 175)
				kit:burst(f.TC, u, 14, 0.2 * L, C.LEAF, 177, 0.012 * L, nil, 4)
				for i = 0, 5 do -- its thorns, driven out through the foe
					local a = i / 6 * TAU + 0.3
					local d = f.fwd * math.cos(a) + UP * math.sin(a)
					local far = (0.05 + 0.12 * ease(math.min(1, u * 4))) * L
					kit:spike(f.TC + d * 0.02 * L, f.TC + d * far, 0.008 * L, CREAM, 2, 1 - u)
				end
			end
		end,

		-- Great Acacia (the Acacia Giraffe's ★★★): its stamp sends roots running along the ground ahead of its gallop;
		-- leaves gather round the foes as it rears, and on its second stamp a great acacia breaks out of the ground
		-- under them, thorned, its crown spreading flat; leaves fall from it, and it goes back to leaves
		["creature_giraffe_acacia_forge@greatacacia"] = function(f)
			local t, kit, L, H = f.t, f.kit, f.L, f.H
			local st = own(f)
			local from = st.home + f.fwd * 0.3 * L
			local u = seg(t, 0.62, 1.2)
			if u ~= nil then -- its stamp
				kit:shock(from + UP * 0.08, (0.05 + 0.4 * ease(u)) * L, 0.006 * L, C.LEAF, 1 - u)
			end
			local run = ease(math.clamp((t - 0.62) / 1.9, 0, 1))
			local fade = 1 - math.clamp((t - 4.5) / 0.4, 0, 1)
			if t >= 0.62 and fade > 0 then -- the roots
				for _, j in { -1, 1 } do
					local pts = {}
					for s = 0, 12 do
						local p = from:Lerp(f.T, run * s / 12)
						table.insert(pts, p + f.right * j * (0.03 + 0.025 * math.sin(s * 1.7 + j)) * L + UP * 0.1)
					end
					kit:tube(pts, 0.012 * L, BROWN, 0, fade)
					kit:tube(pts, 0.004 * L, C.LEAF, 6, 0.8 * fade) -- (lit: brown on the ground is lost)
				end
				if run < 1 then
					kit:spark(from:Lerp(f.T, run) + UP * 0.3, 0.012 * L, C.LEAF, 7, 1)
				end
			end
			kit:converge(f.T + UP * 0.1 * H, 0.3 * L, C.LEAF, seg(t, 2.9, HIT3))
			local grow = ease(math.clamp((t - HIT3) / 0.3, 0, 1))
			local left = 1 - math.clamp((t - 4.6) / 0.4, 0, 1)
			if grow > 0 and left > 0 then -- the tree
				local tall = 0.7 * H * grow
				local top, fork = f.T + UP * tall, f.T + UP * 0.6 * tall
				local function taper(x: number): number
					return 1 - 0.6 * x
				end
				kit:tube(
					{ f.T, f.T + UP * 0.5 * tall + f.right * 0.01 * L, top },
					0.05 * L,
					BROWN,
					0.2,
					left,
					nil,
					taper
				)
				for i = 0, 4 do -- its boughs, spreading flat
					local a = i / 5 * TAU + 0.5
					local d = f.V(math.cos(a), math.sin(a), 0)
					local tip = top + d * 0.22 * L * grow + UP * 0.05 * H * grow
					local mid = fork:Lerp(tip, 0.5)
					kit:tube({ fork, mid + UP * 0.08 * tall, tip }, 0.02 * L, BROWN, 0.2, left, nil, taper)
					kit:ball(tip, 0.09 * L * grow * left, C.LEAF, 1.5, 1)
					kit:spike(mid, mid + (d + UP).Unit * 0.03 * L, 0.005 * L, CREAM, 1, left)
				end
				kit:ball(top + UP * 0.03 * H, 0.11 * L * grow * left, C.LEAF, 1.5, 1)
			end
			u = seg(t, HIT3, HIT3 + 0.8)
			if u ~= nil then
				hit(f, u, C.LEAF, 1.6, 179)
				kit:burst(f.TC, u, 20, 0.3 * L, C.LEAF, 181, 0.014 * L, nil, 4)
			end
			local rain = env(t, HIT3 + 0.3, HIT3 + 0.6, 4.4, 4.9)
			if rain > 0 then -- leaves falling from it
				for i = 0, 13 do
					local v = (t * 0.6 + i * 0.29) % 1
					local out = f.V(math.cos(i * 2.4), math.sin(i * 2.4), 0) * 0.3 * L * (0.3 + 0.7 * ((i * 0.618) % 1))
					kit:spark(f.T + out + UP * (1 - v) * 0.7 * H, 0.01 * L, C.LEAF, 4, rain * (1 - v))
				end
			end
		end,

		-- Amber Hammer (the Amber Giraffe's ★): a block of amber sets round its horns as it gallops in, and breaks on
		-- the foe when it drives them down
		["creature_giraffe_amber_forge@amberhammer"] = function(f)
			local t, kit, L, H = f.t, f.kit, f.L, f.H
			local st = own(f)
			local crown = f.A.crown
			local grow = ease(math.clamp((t - 0.1) / 0.45, 0, 1))
			if grow > 0 and t < HIT1 then
				local neck = (crown - f.A.chest).Unit
				kit:diamond(crown + neck * 0.04 * L, 0.075 * L * grow, 0.24 * L * grow, C.AMBER, 5, 0.9, nil, neck)
				kit:orb(crown, 0.1 * L * grow, C.AMBER, 6, 0.5 * grow, false)
				if t >= 0.3 then
					S.streak(f, st.trail, crown, 9, 0.025 * L, C.AMBER, 6, 0.6)
				end
			end
			local u = seg(t, HIT1, HIT1 + 0.6)
			if u ~= nil then
				hit(f, u, C.AMBER, 1.1, 183)
				for i = 0, 7 do -- it breaks on the foe
					local a = i / 8 * TAU
					local out = (f.fwd * math.cos(a) + f.right * math.sin(a)) * (0.03 + 0.14 * u) * L
					kit:diamond(
						f.TC + out + UP * (0.5 * u - 0.7 * u * u) * 0.3 * H,
						0.014 * L,
						0.035 * L,
						C.AMBER,
						7,
						1 - u,
						t * 9 + i
					)
				end
			end
		end,

		-- Amber Scythe (the Amber Giraffe's ★★★): resin wells up on its lowered horns and sets into a blade; it gallops
		-- up with it, and its stroke goes across the foes as a great blade of light, amber breaking out of the ground
		-- in its wake; the spikes stand, and crack apart
		["creature_giraffe_amber_forge@amberscythe"] = function(f)
			local t, kit, L, H = f.t, f.kit, f.L, f.H
			local st = own(f)
			local crown = f.A.crown
			kit:converge(crown, 0.25 * H, C.AMBER, seg(t, 0.3, 1.0))
			-- its blades lie tipped towards the camera: flat, the side shot would see them edge on
			st.cam = st.cam or (if S.near(st.home + f.right * L, st.home) then 1 else -1)
			local flat = (UP + f.right * st.cam * 0.8).Unit
			local set = ease(math.clamp((t - 0.5) / 0.6, 0, 1))
			if set > 0 and t < HIT3 + 0.12 then -- the blade on its horns, the way its head points
				local head = (f.A.nose - crown) * Vector3.new(1, 0, 1)
				head = if head.Magnitude > 1e-3 then head.Unit else f.fwd
				kit:crescent(crown + UP * 0.02 * H, 0.22 * L * set, 0.03 * L, C.AMBER, flat, head, 6, 0.9)
				kit:orb(crown, 0.04 * L * set, C.AMBER, 8, 0.6 * set, nil, 3 * set)
			end
			if t >= 1.45 and t < 2.8 then
				S.streak(f, st.trail, crown, 9, 0.025 * L, C.AMBER, 6, 0.5)
			end
			local u = seg(t, 3.28, HIT3 + 0.35)
			if u ~= nil then -- its stroke, from the side its neck wound out to
				st.side = st.side or (if (crown - f.A.chest):Dot(f.right) > 0 then 1 else -1)
				local a = st.side * (1.9 - 3.8 * ease(math.min(1, u * 1.35)))
				local way = f.fwd * math.cos(a) + f.right * math.sin(a)
				local alpha = if t < HIT3 then 1 else 1 - (t - HIT3) / 0.35
				kit:crescent(f.TC, (0.35 + 0.25 * u) * L, 0.05 * L, C.AMBER, flat, way, 8, 0.8 * alpha)
				kit:crescent(f.TC, (0.35 + 0.25 * u) * L, 0.016 * L, C.WHITE, flat, way, 10, alpha)
			end
			local crack = seg(t, 4.4, 4.85)
			for i = 0, 6 do -- amber out of the ground in its wake, on the foes' far side
				local g = ease(math.clamp((t - HIT3 - 0.03 * i) / 0.12, 0, 1))
				if g > 0 and t < 4.85 then
					local a = (i - 3) / 3 * 1.4
					local d = f.fwd * math.cos(a) + f.right * math.sin(a)
					local base = f.T + d * 0.3 * L
					if crack == nil then
						kit:spike(
							base,
							base + (UP + d * 0.35).Unit * (0.36 + 0.1 * (i % 3)) * H * g,
							0.045 * L,
							C.AMBER,
							4,
							0.9
						)
					else
						for j = 0, 2 do
							local rise = (0.06 + 0.14 * j) * H + (0.5 * crack - 0.8 * crack * crack) * 0.3 * H
							local q = base + d * 0.1 * L * crack + UP * rise
							kit:diamond(q, 0.02 * L, 0.05 * L, C.AMBER, 7, 1 - crack, t * 9 + i + j)
						end
					end
				end
			end
			u = seg(t, HIT3, HIT3 + 0.8)
			if u ~= nil then
				hit(f, u, C.AMBER, 1.6, 185)
				kit:shock(f.T + UP * 0.08, (0.05 + 0.5 * ease(u)) * L, 0.008 * L, C.AMBER, 1 - u)
			end
		end,

		-- The regular attack's looks (concepts to pick between; the blow lands at BLOW, all of it is gone by DONE) -----

		-- Lance Fall: its horns light a ring high over the foe and a seal under it; a great lance of light falls
		-- through the ring into the foe, stands in it as a pillar of light, and throws shards out
		["creature_giraffe_forge@fx1"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local crown = f.A.crown
			local top = f.T + UP * f.sky
			local g = env(t, 0.05, 0.25, BLOW, BLOW + 0.1)
			if g > 0 then
				kit:orb(crown, 0.5 * s * g, C.LAV, 9, g, nil, 3 * g)
				kit:beam(crown, crown + UP * f.sky, 0.08 * s, C.LAV, 6, 0.7 * g)
				kit:ring(top, 2.2 * s * g, 0.1 * s, C.LAV, 7, g)
				kit:ring(top - UP * 1.2 * s, 1.3 * s * g, 0.07 * s, C.WHITE, 8, g)
				kit:circle(f.T, 2.4 * s * g, C.LAV, t * 3, 6, 0.8 * g)
			end
			local fall = seg(t, 0.3, BLOW)
			if fall ~= nil then
				local tip = top:Lerp(f.T, fall * fall)
				kit:spike(tip + UP * 7 * s, tip, 0.8 * s, C.WHITE, 10, 1)
				kit:trail({ tip + UP * 6 * s, tip + UP * 9 * s, tip + UP * 13 * s }, 1.5 * s, C.LAV, 4, 0.5)
			end
			local u = seg(t, BLOW, DONE)
			if u ~= nil then
				local fade = 1 - u
				kit:spike(f.T + UP * 7 * s, f.T - UP * 0.4 * s, 0.8 * s * (1 - 0.5 * u), C.WHITE, 9, fade)
				kit:beam(f.T, top, 0.5 * s * fade * fade, C.LAV, 8, fade * fade)
				for i = 0, 4 do -- shards kicked up
					local ang = i / 5 * TAU
					local q = f.T
						+ f.V(math.cos(ang), math.sin(ang), 0) * (1 + 3 * u) * s
						+ UP * (5 * u - 6 * u * u) * s
					kit:diamond(q, 0.22 * s, 0.7 * s, C.LAV, 7, fade, t * 9 + i)
				end
				hit(f, u, C.LAV, 1.2 * f.power, 301)
			end
		end,

		-- Neck Hammer: its head comes down like a hammer, a crescent of light on it and a streak behind; where it
		-- lands a row of light spikes breaks out of the ground through the foe and on past it
		["creature_giraffe_forge@fx2"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local crown = f.A.crown
			local g = env(t, 0.1, 0.3, BLOW, BLOW + 0.08)
			if g > 0 then
				S.streak(f, own(f).trail, crown, 8, 0.9 * s, C.LAV, 6, 0.7 * g)
				kit:orb(crown, 0.7 * s * g, C.LAV, 9, g, nil, 3 * g)
				local down = f.TC - crown
				down = unit(down - f.right * down:Dot(f.right), -UP)
				kit:crescent(crown, 2.2 * s * g, 0.22 * s, C.WHITE, f.right, down, 9, 0.9 * g)
			end
			local u = seg(t, BLOW, DONE)
			if u ~= nil then
				local fade = 1 - u
				for i = 0, 6 do -- the row of spikes, one after another
					local v = ease(math.clamp((t - BLOW - 0.03 * i) / 0.1, 0, 1))
					if v > 0 then
						local base = f.T + f.fwd * (i - 1) * 1.1 * s + f.right * ((i % 2) - 0.5) * 0.8 * s
						local tip = base + (UP + f.fwd * 0.4).Unit * (2 + 0.5 * i) * s * v
						kit:spike(base, tip, 0.45 * s, C.LAV, 7, fade)
					end
				end
				kit:ring(f.TC, (0.6 + 3.2 * ease(u)) * s, 0.14 * s, C.WHITE, 8, fade, f.right)
				kit:ring(f.TC, (0.4 + 2.2 * ease(u)) * s, 0.1 * s, C.LAV, 8, fade, f.fwd)
				hit(f, u, C.LAV, 1.1 * f.power, 303)
			end
		end,

		-- Facet Storm: its horns hang eight long diamonds in an arch over the foe, points in; they all stab in at
		-- once and break into turning facets
		["creature_giraffe_diamond_forge@fx1"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local crown = f.A.crown
			local g = env(t, 0.05, 0.25, BLOW, BLOW + 0.08)
			if g > 0 then
				kit:orb(crown, 0.5 * s * g, C.DIAMOND, 9, g, nil, 3 * g)
			end
			local stab = ease(math.clamp((t - 0.34) / 0.1, 0, 1))
			local u = seg(t, BLOW, DONE)
			for i = 0, 7 do
				local ang = i / 7 * math.pi
				local d = unit(f.fwd * math.cos(ang) + UP * math.sin(ang) + f.right * 0.45 * ((i % 2) * 2 - 1), UP)
				local show = env(t, 0.05 + 0.02 * i, 0.26, BLOW, BLOW + 0.01)
				if show > 0 then
					local p = f.TC + d * (4.5 - 3.6 * stab) * s
					kit:diamond(p, 0.35 * s * show, 2.2 * s * show, C.DIAMOND, 8, show, nil, d)
					kit:beam(crown, p, 0.03 * s, C.WHITE, 8, 0.3 * show * (1 - stab), false)
				end
				if u ~= nil then -- its facets
					for j = 0, 1 do
						local q = f.TC + d * (0.8 + (3 + 1.5 * j) * u) * s + UP * (1.5 * u - 2.5 * u * u) * s
						kit:diamond(q, 0.18 * s, 0.6 * s, C.DIAMOND, 7, 1 - u, t * 9 + i + j)
					end
				end
			end
			if u ~= nil then
				kit:ring(f.TC, (0.5 + 3 * ease(u)) * s, 0.12 * s, C.WHITE, 8, 1 - u, f.right)
				hit(f, u, C.DIAMOND, 1.1 * f.power, 305)
			end
		end,

		-- Crystal Bloom: a seal turns under the foe, and a cluster of great diamond crystals breaks out of the ground
		-- through it; they stand a moment, glinting, then shatter
		["creature_giraffe_diamond_forge@fx2"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local g = env(t, 0.08, 0.3, BLOW, BLOW + 0.12)
			if g > 0 then
				kit:circle(f.T, 2.6 * s * g, C.DIAMOND, -t * 2, 6, 0.8 * g)
				kit:orb(f.A.crown, 0.5 * s * g, C.DIAMOND, 9, g, nil, 3 * g)
			end
			local grow = ease(math.clamp((t - 0.38) / 0.07, 0, 1))
			local crack = seg(t, 0.68, DONE)
			if grow > 0 then
				for i = 0, 6 do
					local ang = i / 6 * TAU + 0.3
					local d = if i == 0 then Vector3.zero else f.V(math.cos(ang), math.sin(ang), 0)
					local dir = (UP + d * 0.55).Unit
					local base = f.T + d * 0.9 * s
					local long = (if i == 0 then 5.5 else 3 + 0.6 * (i % 3)) * s
					if crack == nil then
						kit:spike(base, base + dir * long * grow, (if i == 0 then 0.9 else 0.55) * s, C.DIAMOND, 6, 0.9)
						kit:spark(base + dir * long * grow, 0.12 * s, C.WHITE, 9, 0.5 + 0.5 * math.sin(t * 30 + i))
					else
						for j = 0, 2 do
							local q = base
								+ dir * long * (0.25 + 0.3 * j)
								+ d * 2.5 * s * crack
								+ UP * (1.5 * crack - 3 * crack * crack) * s
							kit:diamond(q, 0.2 * s, 0.7 * s, C.DIAMOND, 7, 1 - crack, t * 9 + i + j)
						end
					end
				end
			end
			if crack ~= nil then
				kit:burst(f.TC, crack, 10, 4 * s, C.WHITE, 309, 0.12 * s, 0.6)
			end
			local u = seg(t, BLOW, BLOW + 0.4)
			if u ~= nil then
				hit(f, u, C.DIAMOND, 1.1 * f.power, 307)
			end
		end,

		-- Thorn Coil: its stamp sends two thorned vines winding up round the foe; they pull tight on the blow in a
		-- burst of leaves, and wither
		["creature_giraffe_acacia_forge@fx1"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local stamp = seg(t, 0.08, 0.4)
			if stamp ~= nil then
				local feet = S.ground(f, (f.A.paw_l + f.A.paw_r) / 2)
				kit:shock(feet + UP * 0.08, (0.4 + 3 * ease(stamp)) * s, 0.09 * s, C.LEAF, 1 - stamp)
			end
			local rise = ease(math.clamp((t - 0.12) / 0.28, 0, 1))
			local tight = ease(math.clamp((t - 0.38) / 0.06, 0, 1))
			local fade = 1 - math.clamp((t - 0.7) / 0.22, 0, 1)
			if rise > 0.05 and fade > 0 then
				local tall = 2.2 * (f.TC - f.T).Y + s
				local wide = (2.6 - 1.5 * tight) * s
				for j = 0, 1 do
					local pts = {}
					for n = 0, 14 do
						local v = n / 14 * rise
						local ang = v * TAU * 1.5 + j * math.pi + t * 2
						local out = f.V(math.cos(ang), math.sin(ang), 0)
						local p = f.T + out * wide * (1 - 0.3 * v) + UP * v * tall
						table.insert(pts, p)
						if n % 3 == 1 then
							kit:spike(p, p + (out + UP * 0.3).Unit * 0.8 * s, 0.11 * s, CREAM, 1, fade)
						end
					end
					kit:tube(pts, 0.2 * s, BROWN, 0.2, fade, nil, slim)
					kit:tube(pts, 0.06 * s, C.LEAF, 6, 0.8 * fade) -- (lit: brown alone is lost)
					kit:ball(pts[#pts], 0.45 * s * fade, C.LEAF, 1.5, 1)
				end
			end
			local u = seg(t, BLOW, DONE)
			if u ~= nil then
				kit:burst(f.TC, u, 18, 4.5 * s, C.LEAF, 311, 0.16 * s, nil, 4)
				kit:ring(f.TC, (0.5 + 2.8 * ease(u)) * s, 0.12 * s, C.LEAF, 7, 1 - u)
				hit(f, u, C.LEAF, f.power, 313)
			end
		end,

		-- Thorn Pod Volley: the tree on its back lobs five seed pods high over the foe; they come down on and round
		-- it one after another, each bursting into thorns and a puff of leaves
		["creature_giraffe_acacia_forge@fx2"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local from = (f.A.back or f.A.crown) + UP * 0.2 * f.H
			for i = 0, 4 do
				local ang = i / 4 * TAU + 0.6
				local at = if i == 0 then f.TC else f.T + f.V(math.cos(ang), math.sin(ang), 0) * 1.8 * s
				local land = BLOW + 0.05 * i
				local top = (from + at) / 2 + UP * (5 + i) * s
				local v = seg(t, 0.08 + 0.03 * i, land)
				if v ~= nil then
					local pts = {}
					for n = 0, 4 do
						table.insert(pts, bez(from, top, at, math.max(0, v - 0.05 * n)))
					end
					kit:ball(pts[1], 0.4 * s, BROWN, 0.2, 1)
					kit:spark(pts[1] + UP * 0.4 * s, 0.16 * s, C.LEAF, 7, 1)
					kit:trail(pts, 0.5 * s, C.LEAF, 5, 0.5)
				end
				local w = seg(t, land, land + 0.32)
				if w ~= nil then
					local far = ease(math.min(1, w * 3))
					for n = 0, 2 do -- its thorns
						local turn = n / 3 * TAU + i
						local d = (f.V(math.cos(turn), math.sin(turn), 0) + UP * 0.8).Unit
						kit:spike(at + d * 0.2 * s, at + d * (0.4 + 1.6 * far) * s, 0.12 * s, CREAM, 2, 1 - w)
					end
					kit:ball(at, (0.5 + 1.1 * far) * s, C.LEAF, 1.5, 0.6 * (1 - w))
				end
			end
			local u = seg(t, BLOW, DONE)
			if u ~= nil then
				hit(f, u, C.LEAF, f.power, 317)
			end
		end,

		-- Resin Comet: resin gathers on its horns and is lobbed high; the glowing glob comes down on the foe and
		-- splashes: a pool on the ground, a crown of amber spikes, drops thrown up
		["creature_giraffe_amber_forge@fx1"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local crown = f.A.crown
			kit:converge(crown, 1.6 * s, C.AMBER, seg(t, 0.04, 0.2))
			local v = seg(t, 0.2, BLOW)
			if v ~= nil then
				local top = (crown + f.TC) / 2 + UP * 6 * s
				local pts = {}
				for n = 0, 5 do
					table.insert(pts, bez(crown, top, f.TC, math.max(0, v * v - 0.06 * n)))
				end
				kit:orb(pts[1], 0.9 * s, C.AMBER, 8, 1, nil, 4)
				kit:trail(pts, 1.3 * s, C.AMBER, 5, 0.6)
			end
			local u = seg(t, BLOW, DONE)
			if u ~= nil then
				local fade = 1 - u
				local up = math.sin(math.pi * math.min(1, u * 1.6))
				kit:disc(f.T, (0.6 + 3 * ease(math.min(1, u * 3))) * s, C.AMBER, 5, 0.7 * fade)
				kit:orb(f.TC, (1 + 1.6 * ease(math.min(1, u * 4))) * s, C.AMBER, 5, 0.6 * fade * fade, false)
				for i = 0, 7 do
					local ang = i / 8 * TAU
					local d = f.V(math.cos(ang), math.sin(ang), 0)
					local base = f.T + d * 1.5 * s
					kit:spike(base, base + (UP + d * 0.7).Unit * 2.6 * s * up, 0.4 * s, C.AMBER, 5, fade) -- the crown
					local q = f.T + d * (1 + 3.5 * u) * s + UP * (7 * u - 8 * u * u) * s
					kit:ball(q, 0.22 * s, C.AMBER, 6, fade) -- a drop
				end
				hit(f, u, C.AMBER, 1.1 * f.power, 319)
			end
		end,

		-- Amber Nova: motes of amber light draw in to a bead on the foe; on the blow it bursts into a great star of
		-- amber spikes, turning, with rings thrown off it
		["creature_giraffe_amber_forge@fx2"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local g = env(t, 0.08, 0.4, BLOW, BLOW + 0.05)
			kit:converge(f.TC, 3 * s, C.AMBER, seg(t, 0.08, BLOW))
			if g > 0 then
				kit:orb(f.TC, 0.5 * s * g, C.AMBER, 9, g, nil, 3 * g)
				kit:orb(f.A.crown, 0.4 * s * g, C.AMBER, 9, g)
			end
			local u = seg(t, BLOW, DONE)
			if u ~= nil then
				local fade = 1 - u
				local far = ease(math.min(1, u * 3))
				for i = 0, 11 do -- the star, side on to the camera
					local ang = i / 12 * TAU + u * 0.8
					local d = f.fwd * math.cos(ang) + UP * math.sin(ang)
					local long = if i % 2 == 0 then 5 else 3
					kit:spike(f.TC + d * 0.4 * s, f.TC + d * (1 + long * far) * s, 0.35 * s, C.AMBER, 7, fade)
				end
				for i = 0, 5 do -- and across it
					local ang = i / 6 * TAU - u * 0.8
					local d = f.right * math.cos(ang) + UP * math.sin(ang)
					kit:spike(f.TC + d * 0.4 * s, f.TC + d * (1 + 2.5 * far) * s, 0.28 * s, C.GOLD, 7, fade)
				end
				kit:ring(f.TC, (0.5 + 4 * ease(u)) * s, 0.14 * s, C.AMBER, 8, fade, f.right)
				hit(f, u, C.AMBER, 1.2 * f.power, 321)
			end
		end,

		-- Bone Whip: a whip of glowing vertebrae grows off its head and arches back over its neck; it cracks over
		-- onto the foe, an ember streak behind its tip, and bone splinters fly
		["creature_giraffe_dino_forge@fx1"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local crown = f.A.crown
			local len = ease(math.clamp((t - 0.06) / 0.2, 0, 1))
			local fade = 1 - math.clamp((t - 0.6) / 0.25, 0, 1)
			if len > 0.05 and fade > 0 then
				local reach = ease(math.clamp((t - 0.3) / (BLOW - 0.3), 0, 1))
				local back = crown - f.fwd * 3 * s + UP * 2.5 * s
				local tip = bez(back, (crown + f.TC) / 2 + UP * 5 * s, f.TC, reach)
				local ctrl = (crown + tip) / 2 + UP * 3 * s * (1 - 0.8 * reach)
				local pts = { crown }
				for n = 1, 10 do
					local p = bez(crown, ctrl, tip, n / 10 * len)
					table.insert(pts, p)
					kit:ball(p, (0.42 - 0.025 * n) * s, CREAM, 1, fade)
					if n % 2 == 1 then
						kit:spike(p, p + UP * 0.8 * s, 0.13 * s, CREAM, 1, fade)
					end
				end
				kit:tube(pts, 0.1 * s, C.EMBER, 6, fade)
				kit:orb(pts[#pts], 0.5 * s, C.EMBER, 8, fade)
				if reach > 0 and reach < 1 then
					S.streak(f, own(f).trail, pts[#pts], 7, 0.9 * s, C.EMBER, 6, 0.6)
				end
			end
			local u = seg(t, BLOW, DONE)
			if u ~= nil then
				local down = unit(f.fwd - UP, f.fwd)
				kit:crescent(f.TC, (1.5 + 2 * ease(u)) * s, 0.2 * s, C.WHITE, f.right, down, 9, 1 - u)
				for i = 0, 7 do -- splinters of bone
					local ang = i / 8 * TAU + 0.4
					local d = f.fwd * math.cos(ang) + f.right * 0.5 * math.sin(ang * 2) + UP * math.abs(math.sin(ang))
					local q = f.TC + d * (0.6 + 3.5 * u) * s + UP * (2 * u - 4 * u * u) * s
					kit:diamond(q, 0.14 * s, 0.9 * s, CREAM, 1, 1 - u, t * 9 + i, d)
				end
				kit:burst(f.TC, u, 14, 4 * s, C.EMBER, 323, 0.14 * s, 1)
				hit(f, u, C.EMBER, 1.1 * f.power, 325)
			end
		end,

		-- Fossil Jaws: its stomp cracks the ground up to the foe in a row of rock; great ribs rise on both sides of
		-- the foe and snap shut over it in embers and dust, then sink away
		["creature_giraffe_dino_forge@fx2"] = function(f)
			local t, kit, s = f.t, f.kit, f.k * f.power
			local feet = S.ground(f, (f.A.paw_l + f.A.paw_r) / 2)
			local fade = 1 - math.clamp((t - 0.7) / 0.22, 0, 1)
			local stamp = seg(t, 0.06, 0.4)
			if stamp ~= nil then
				kit:shock(feet + UP * 0.08, (0.4 + 3.5 * ease(stamp)) * s, 0.1 * s, C.SAND, 1 - stamp)
			end
			for i = 0, 5 do -- the rock, thrown up along the crack
				local v = ease(math.clamp((t - 0.08 - 0.05 * i) / 0.08, 0, 1))
				if v > 0 and fade > 0 then
					local p = feet:Lerp(f.T, (i + 1) / 7) + f.right * ((i % 2) - 0.5) * 0.7 * s
					local tall = (0.8 + 0.25 * i) * s * v
					kit:box(p + UP * tall * 0.4, { 0.8 * s, 0.9 * s, tall }, C.ROCK, 0, fade, i * 1.3)
					kit:spark(p + UP * 0.15, 0.2 * s, C.EMBER, 8, fade * (1 - v * 0.6))
				end
			end
			local grow = ease(math.clamp((t - 0.28) / 0.12, 0, 1))
			local shut = 0.15 + 0.85 * ease(math.clamp((t - 0.4) / 0.04, 0, 1))
			if grow > 0.05 and fade > 0 then
				kit:disc(f.T, 2.6 * s * grow, C.EMBER, 5, 0.5 * fade)
				for i = 0, 3 do -- the ribs, a pair at each step along it
					for side = -1, 1, 2 do
						local base = f.T + f.fwd * (i - 1.5) * 1.1 * s + f.right * side * 2.3 * s
						local pts = {}
						for n = 0, 5 do
							local w = n / 5 * math.pi / 2
							local inward = -f.right * side * 2.2 * s * (1 - math.cos(w)) * shut
							table.insert(pts, base + UP * 4 * s * math.sin(w) * grow * fade + inward)
						end
						kit:tube(pts, 0.28 * s, CREAM, 1, fade, nil, slim)
					end
				end
			end
			local u = seg(t, BLOW, DONE)
			if u ~= nil then
				kit:burst(f.TC, u, 16, 4.5 * s, C.EMBER, 327, 0.15 * s, 1.2)
				kit:cloud(f.T + f.fwd * 1.5 * s + UP * 0.6 * s, (1 + 1.5 * u) * s, C.SAND, 329, 0.5 * (1 - u))
				kit:cloud(f.T - f.fwd * 1.5 * s + UP * 0.6 * s, (1 + 1.5 * u) * s, C.SAND, 331, 0.5 * (1 - u))
				hit(f, u, C.EMBER, 1.2 * f.power, 333)
			end
		end,
	}
	-- (the Diplo Giraffe's are the Giraffe's own, and so are their effects)
	spells.creature_giraffe_dino_forge = spells.giraffe
	for _, name in { "skykick", "lancerain" } do
		spells[`creature_giraffe_dino_forge@{name}`] = spells[`creature_giraffe_forge@{name}`]
	end
	return spells
end
