local Barn = {}
local World = require(script.Parent.World)
local function plot(i)
	return World.root():FindFirstChild("Ranch" .. i, true)
end
local Tween = game:GetService("TweenService")
local V = Vector3.new
local pond, tree = V(-10, 0, 6), V(12, 0, -7)
local claims = setmetatable({}, { __mode = "k" })
local cursor = {}
function Barn.rotate(i)
	cursor[i] = (cursor[i] or 0) + 1
end
function Barn.select(i, animals, team, titan, hidden)
	local pool = {}
	for _, a in animals do
		if not a.at and a.id ~= titan and not table.find(team, a.id) and not (hidden and hidden[a.id]) then
			table.insert(pool, a)
		end
	end
	local out = {}
	local p = plot(i)
	local tier = if p then p:GetAttribute("HabitatTier") or 0 else 0
	for k = 1, math.min(5 + tier, #pool) do
		local a = pool[(k - 1 + (cursor[i] or 0)) % #pool + 1]
		out[a.id] = a
	end
	return out
end
local obstacles = {
	{ pond, 10.7 },
	{ tree, 4.6 },
	{ V(6, 0, 18), 5.3 },
	{ V(-28, 0, 1), 5.9 },
	{ V(22.55, 0, 8.2), 3.8 },
	{ V(-8.9, 0, -24.4), 3.4 },
	{ V(-21, 0, -15), 7.4 },
}
local function clear(a, b)
	local d = b - a
	for _, v in obstacles do
		local o = v[1]
		local q = math.clamp((o - a):Dot(d) / math.max(0.001, d:Dot(d)), 0, 1)
		if
			(a + d * q - o).Magnitude < v[2]
			and (a + d * q - o).Magnitude < (a - o).Magnitude + 0.001
			and not ((a - o).Magnitude < v[2] and (b - o).Magnitude >= v[2] and (a - o):Dot(d) >= 0)
		then
			return false
		end
	end
	return true
end
local nodes = {}
for k = 1, 16 do
	local angle = k * math.pi / 8
	table.insert(nodes, V(math.cos(angle) * 25, 0, math.sin(angle) * 25))
end
table.insert(nodes, V(2, 0, 0))
for k = 1, 12 do
	local a = k * math.pi / 6
	table.insert(nodes, V(14 * math.cos(a), 0, 14 * math.sin(a)))
end
local radius = setmetatable({}, { __mode = "k" })
local function free(p, m)
	for other, q in claims do
		if other ~= m and other.Parent and other.PrimaryPart then
			local r = (radius[other] or 4) + (radius[m] or 4)
			if (q - p).Magnitude < r + 0.9 or (other.PrimaryPart.Position - p).Magnitude < r + 0.6 then
				return false
			end
		end
	end
	return true
end
local function route(a, b, m, origin)
	local function open(u, v)
		if not clear(u, v) then
			return false
		end
		local d = v - u
		for other in claims do
			if other ~= m and other.Parent == m.Parent and other.PrimaryPart then
				local rel = other.PrimaryPart.Position - origin - u
				local k = math.clamp(rel:Dot(d) / math.max(0.001, d:Dot(d)), 0, 1)
				if k > 0 and (rel - d * k).Magnitude < radius[m] + radius[other] + 0.3 then
					return false
				end
			end
		end
		return true
	end
	if open(a, b) then
		return { b }
	end
	local best, cost = nil, math.huge
	for _, q in nodes do
		local len = (q - a).Magnitude + (b - q).Magnitude
		if len < cost and open(a, q) and open(q, b) then
			best = { q, b }
			cost = len
		end
	end
	return best
end
function Barn.spawn(frame, ranch, i, rng)
	local p
	for _ = 1, 20 do
		p = ranch.somewhere(i, rng)
		if clear(V(p.X - frame.X, 0, p.Z - frame.Z), V(p.X - frame.X, 0, p.Z - frame.Z)) and free(p, nil) then
			break
		end
	end
	return p
end
function Barn.live(m, i, frame, creatures, ranch)
	local root = m.PrimaryPart
	if not root then
		return
	end
	local rng = Random.new(m:GetAttribute("AnimalId") * 137 + i)
	-- Pond chance, shade chance, favourite action, pace, preferred travel distance.
	local habits = {
		lion = { 0.19, 0.39, "Stretch", 0.89, 17 },
		cheetah = { 0.14, 0.18, "Stalk", 1.35, 29 },
		jackal = { 0.17, 0.18, "Sniff", 1.08, 13 },
		tortoise = { 0.16, 0.45, "Tuck", 0.67, 9 },
		elephant = { 0.4, 0.23, "Dust", 0.84, 21 },
		giraffe = { 0.15, 0.29, "Browse", 0.91, 18 },
		flamingo = { 0.46, 0.11, "Preen", 0.98, 12 },
		meerkat = { 0.12, 0.14, "Scout", 1.16, 10 },
		rhino = { 0.28, 0.25, "Paw", 0.86, 19 },
	}
	local habit = habits[m:GetAttribute("Species")] or { 0.25, 0.25, "Watch", 1, 17 }
	local pace = habit[4] * rng:NextNumber(0.94, 1.06)
	local species = m:GetAttribute("Species")
	local stride = (m:GetAttribute("Stride") or 1) * pace
	local social = species == "flamingo" or species == "meerkat" or species == "elephant" or species == "jackal"
	m:SetAttribute("Stride", stride)
	local y = root.Position.Y
	local origin = V(frame.X, y, frame.Z)
	local function localPos(v)
		return V(v.X, 0, v.Z) - V(origin.X, 0, origin.Z)
	end
	local function face(p)
		local a = root.Position
		if (p - a).Magnitude < 0.1 then
			return
		end
		m:SetAttribute("BarnActivity", "Turn")
		creatures.play(m, "idle")
		local turn = Tween:Create(
			root,
			TweenInfo.new(0.72, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ CFrame = CFrame.lookAt(a, p) }
		)
		turn:Play()
		turn.Completed:Wait()
	end
	local function act(action)
		m:SetAttribute("BarnActivity", action)
		creatures.play(m, if action == "Roam" then "walk" else "idle")
	end
	m:SetAttribute("BarnRoamer", true)
	local size = m:GetExtentsSize()
	radius[m] = math.clamp(0.2 * size.X + 0.23 * size.Z, 3.3, 8.25)
	local start = localPos(root.Position)
	if not free(root.Position, m) or not clear(start, start) then
		local best, top = nil, -math.huge
		for _n = 1, 90 do
			local p = localPos(ranch.somewhere(i, rng))
			if clear(p, p) then
				local dist = 34 - p.Magnitude
				for other in claims do
					if other.Parent == m.Parent and other.PrimaryPart then
						dist = math.min(dist, (other.PrimaryPart.Position - origin - p).Magnitude - radius[other])
					end
				end
				if dist > top then
					best = p
					top = dist
				end
			end
		end
		if best then
			root.CFrame = root.CFrame.Rotation + (origin + best)
		end
	end
	claims[m] = root.Position
	act("Watch")
	task.wait(rng:NextNumber(0.25, 2))
	local last = ""
	while m.Parent and root.Parent do
		local from = localPos(root.Position)
		local target, look, path, action
		local night = game.Lighting.ClockTime < 6 or game.Lighting.ClockTime >= 19
		local buddy
		if social and rng:NextNumber() < 0.48 then
			for other, q in claims do
				if other ~= m and other.Parent == m.Parent and other:GetAttribute("Species") == species then
					buddy = localPos(q)
					break
				end
			end
		end
		for k = 1, 30 do
			local roll = rng:NextNumber()
			if night and last ~= "Rest" and rng:NextNumber() < 0.5 then
				roll = habit[1] + 0.02
			end
			local a = rng:NextNumber(0, math.pi * 2)
			local dir = V(math.cos(a), 0, math.sin(a))
			if buddy and k <= 4 then
				target = buddy + dir * 11.5
				look = buddy
				action = "Watch"
			elseif k < 10 and roll < habit[1] and last ~= "Drink" then
				target = pond + dir * math.clamp(8 + 0.43 * m:GetExtentsSize().Z, 11.7, 18)
				look = pond
				action = "Drink"
			elseif k < 10 and roll < habit[1] + habit[2] and last ~= "Rest" then
				target = tree + dir * 9
				look = target + dir
				action = "Rest"
			else
				target = localPos(ranch.somewhere(i, rng))
				look = target + dir
				action = if last ~= habit[3] and rng:NextNumber() < 0.84 then habit[3] else "Watch"
				if action == "Watch" and last ~= "Habit" and rng:NextNumber() < 0.6 then
					action = "Habit"
				end
				if action == "Browse" then
					target = tree + dir * 11
					look = tree
				end
				if action == "Preen" then
					target = pond + dir * 14
					look = pond
				end
				if k < 8 and math.abs((target - from).Magnitude - habit[5]) > 8 then
					continue
				end
			end
			if target.Magnitude < 30 and (target - from).Magnitude > 3 and free(origin + target, m) then
				path = route(from, target, m, origin)
				if path then
					break
				end
			end
		end
		if not path then
			act(if last == "Habit" then "Watch" else "Habit")
			last = m:GetAttribute("BarnActivity")
			task.wait(4.5)
			continue
		end
		claims[m] = origin + target
		for _, q in path do
			local to = origin + q
			face(to)
			if not m.Parent then
				return
			end
			local len = (to - root.Position).Magnitude
			local fast = not night
				and len > 14
				and species ~= "tortoise"
				and rng:NextNumber() < (if species == "cheetah" then 0.78 else 0.26)
			local sprint = fast and (species == "cheetah" or species == "jackal" or species == "lion") and len > 22
			m:SetAttribute("Gait", if sprint then "Sprint" elseif fast then "Run" else "walk")
			m:SetAttribute("Stride", stride * (if sprint then 2.2 elseif fast then 1.48 else 1))
			act("Roam")
			local move = Tween:Create(
				root,
				TweenInfo.new(
					(to - root.Position).Magnitude / math.max(0.5, creatures.speed(m)),
					Enum.EasingStyle.Linear
				),
				{ CFrame = root.CFrame.Rotation + to }
			)
			move:Play()
			local waited = 0
			while
				m.Parent
				and (
					move.PlaybackState == Enum.PlaybackState.Playing
					or move.PlaybackState == Enum.PlaybackState.Paused
				)
			do
				task.wait(0.08)
				if not m.Parent then
					return
				end
				local blocked = false
				for other in claims do
					if other ~= m and other.Parent == m.Parent and other.PrimaryPart then
						local delta = other.PrimaryPart.Position - root.Position
						if
							delta.Magnitude < radius[m] + radius[other] + 0.45
							and delta:Dot(root.CFrame.LookVector) > 0.1
						then
							blocked = true
							break
						end
					end
				end
				if blocked and move.PlaybackState == Enum.PlaybackState.Playing then
					move:Pause()
					act("Watch")
				elseif not blocked and move.PlaybackState == Enum.PlaybackState.Paused then
					act("Roam")
					move:Play()
				end
				if blocked then
					waited += 0.08
					if waited > 1.12 then
						move:Cancel()
						break
					end
				end
			end
			if move.PlaybackState == Enum.PlaybackState.Cancelled then
				claims[m] = root.Position
				action = "Watch"
				look = root.Position + root.CFrame.LookVector
				break
			end
			if not m.Parent then
				return
			end
		end
		act("Watch")
		face(origin + look)
		if not m.Parent then
			return
		end
		last = action
		act(action)
		task.wait(
			if action == "Rest"
				then 9
				elseif action == "Drink" then 5
				elseif action == "Watch" then rng:NextNumber(3, 6)
				else 4.5
		)
	end
end
return Barn
