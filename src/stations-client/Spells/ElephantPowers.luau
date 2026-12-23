return function(S)
	local out = {}
	for asset, hex in
		{
			creature_elephant_forge = "ffca69",
			creature_elephant_frost_forge = "96efff",
			creature_elephant_dino_forge = "c0e07b",
			creature_elephant_war_forge = "ff693f",
		}
	do
		local colour = Color3.fromHex(hex)
		out[asset .. "@tuskArc"] = function(f)
			local t, k = f.t, f.k
			local u = S.seg(t, 0.45, 1.1)
			if u then
				f.kit:crescent(
					f.mid + f.fwd * f.L * 0.48,
					2.3 * k,
					0.22 * k,
					colour,
					Vector3.yAxis,
					f.fwd,
					4,
					math.sin(math.pi * u)
				)
			end
			local hit = S.seg(t, 19 / 24, 1.44)
			if hit then
				S.hit(f, hit, colour, 0.8, 51)
			end
		end
		out[asset .. "@herdQuake"] = function(f)
			local t, k = f.t, f.k
			local start = S.ground(f, f.mid) + f.fwd * f.L * 0.32
			local hit = 82 / 24
			local charge = S.seg(t, 0.55, hit - 0.42)
			if charge then
				f.kit:converge(start, 3.6 * k, colour, charge)
			end
			for j = 0, 6 do
				local at = hit - 0.42 + j * 0.07
				local u = S.seg(t, at, at + 0.84)
				if u then
					local point = start:Lerp(f.T, j / 6)
					f.kit:shock(point + Vector3.yAxis * 0.1, (0.25 + u * 3.4) * k, 0.14 * k, colour, 1 - u)
					f.kit:burst(point, u, 7, 2.6 * k, colour, 90 + j, 0.16 * k, 0.82)
				end
			end
			local u = S.seg(t, hit, hit + 1.32)
			if u then
				S.hit(f, u, colour, 1.65, 71)
			end
		end
	end
	return out
end
