--!strict
-- Rumble Turns on the battlefield (decision 0161, a greybox of SHANNON's Gameplay answers): each player's
-- battle (`RumbleRules`) in a free arena, the team on the left and the Legion on the right, seen from behind the team, and
-- each turn played on the models: a move steps up and strikes, a card plays its animal's power attack (its
-- flipbook on the client when it has one, decision 0162, else its spell), the Legion's hits land on whoever
-- they aimed at. The client plans and
-- presses (`HudRumble`) and gets the battle after each step in the "rumble" message. Nothing is saved or paid.
-- The models carry `Side`, `Hp` and `MaxHp`, so `Creatures.client` draws their bars and numbers as in a wave.

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RumbleRules = require(Shared:WaitForChild("RumbleRules"))
local PowerFlipbooks = require(Shared:WaitForChild("PowerFlipbooks"))
local StationConfig = require(Shared:WaitForChild("StationConfig"))
local StationRules = require(Shared:WaitForChild("StationRules"))
local Creatures = require(script.Parent:WaitForChild("Creatures"))

type Owned = StationRules.Owned
type Battle = RumbleRules.Battle
type Live = {
	battle: Battle,
	arena: number,
	folder: Folder,
	centre: CFrame,
	land: RaycastParams, -- the arena's ground, to stand feet on
	models: { { Model? } }, -- [1] the team by slot, [2] this wave's foes by slot
	homes: { { CFrame } },
	shown: string, -- which level and wave the foe models are
	busy: boolean, -- a turn is playing out
	speed: number, -- 1, or 2 (gp_speed: x2)
	skip: boolean, -- the rest of this turn lands at once
	token: number,
	owned: { Owned },
	titan: number?,
	items: { string },
	send: (payload: any) -> (),
}

local Rumble = {}

Rumble.AHEAD = 70 -- the battle's middle, this far up the field from the stand
Rumble.GAP = 20 -- each side this far from the middle
Rumble.STEP = 9 -- an attacker steps up to this far from its target

local lives: { [Player]: Live } = {}
local counter = 0

-- Whether arena `a` holds a Rumble Turns battle (the wave runs keep out of it).
function Rumble.active(a: number): boolean
	for _, L in lives do
		if L.arena == a then
			return true
		end
	end
	return false
end

-- Whether `player` is in one.
function Rumble.has(player: Player): boolean
	return lives[player] ~= nil
end

local function stand(arena: number): BasePart?
	for _, p in CollectionService:GetTagged("FieldStand") do
		if p:GetAttribute("Arena") == arena then
			return p :: BasePart
		end
	end
	return nil
end

-- Slot `i` of side `side` (1 the team, 2 the foes), its feet on the land, facing the other side.
local function home(L: Live, side: number, i: number): CFrame
	local x, z
	if side == 1 then -- a slanting line, the Titan at its back
		x, z = -Rumble.GAP - (i - 1) * 6, -15 + (i - 1) * 10
	else -- two files of three
		local col, row = (i - 1) // 3, (i - 1) % 3
		x, z = Rumble.GAP + col * 12 + row * 3, -14 + row * 13
	end
	local at = L.centre * CFrame.new(x, 0, z)
	local land = at.Position
	local hit = Workspace:Raycast(land + Vector3.new(0, 60, 0), Vector3.new(0, -120, 0), L.land)
	local y = if hit then hit.Position.Y + 0.05 else land.Y
	local p = Vector3.new(land.X, y, land.Z)
	local look = L.centre * CFrame.new(if side == 1 then 1000 else -1000, 0, z)
	return CFrame.lookAt(p, Vector3.new(look.X, y, look.Z))
end

-- Health on model `i` of `side` as the battle has it now (a fallen one lies down, a revived one stands).
local function one(L: Live, side: number, i: number)
	local x = ((if side == 1 then L.battle.team else L.battle.foes) :: { any })[i]
	local m = L.models[side][i]
	if m == nil or x == nil then
		return
	end
	local was = (m:GetAttribute("Hp") :: number?) or x.hp
	m:SetAttribute("MaxHp", x.maxHp)
	m:SetAttribute("Hp", x.hp)
	if x.hp <= 0 and was > 0 then
		Creatures.play(m, "die")
	elseif x.hp > 0 and was <= 0 then
		Creatures.play(m, "idle")
	end
end

-- Every model's health as the battle has it. During a turn the bars fall hit by hit (`struck`) instead: the
-- battle already holds the end of the turn.
local function sync(L: Live)
	for side = 1, 2 do
		for i in L.models[side] do
			one(L, side, i)
		end
	end
end

-- The foe models for the battle's level and wave.
local function standFoes(L: Live)
	for _, m in L.models[2] do
		if m then
			m:Destroy()
		end
	end
	L.models[2], L.homes[2] = {}, {}
	for i, f in L.battle.foes do
		local at = home(L, 2, i)
		L.homes[2][i] = at
		local m = Creatures.spawnFoe(f.id, at, L.folder, f.boss)
		if m then
			local cfg = StationConfig.foe(f.id)
			Creatures.describeFoe(m, f.id, if cfg then cfg.stats else {} :: any)
			m:SetAttribute("Side", 2)
			m:SetAttribute("RumbleSlot", i)
			m:SetAttribute("FoeName", f.name)
			if f.elite or f.boss then
				local edge = Instance.new("Highlight")
				edge.FillTransparency, edge.OutlineTransparency = 1, 0
				edge.OutlineColor = if f.boss then Color3.fromRGB(255, 70, 90) else Color3.fromRGB(255, 210, 80)
				edge.Parent = m
			end
		end
		L.models[2][i] = m
	end
	L.shown = `{L.battle.level}:{L.battle.wave}`
	sync(L)
end

local function standTeam(L: Live)
	for _, m in L.models[1] do
		if m then
			m:Destroy()
		end
	end
	L.models[1], L.homes[1] = {}, {}
	for i, a in L.owned do
		local at = home(L, 1, i)
		L.homes[1][i] = at
		local m = Creatures.spawn(Creatures.asset(a.s, a.v), at, L.folder, nil, a.coat or a.rainbow)
		if m then
			Creatures.describe(m, a.s, a.v, a)
			m:SetAttribute("Side", 1)
			m:SetAttribute("RumbleSlot", i)
		end
		L.models[1][i] = m
	end
	sync(L)
end

local function message(L: Live, events: { any }?)
	L.send({
		battle = L.battle,
		events = events,
		busy = L.busy,
		folder = L.folder.Name,
		centre = L.centre,
	})
end

-- Wait `s` seconds of the show at its speed, frame by frame so x2 takes effect at once (the client's play-by-play and
-- flipbooks keep the same clock) and a skip ends it. False once the battle is gone.
local function hold(L: Live, token: number, s: number): boolean
	local t = 0
	while t < s and not L.skip and L.token == token do
		t += task.wait() * L.speed
	end
	return L.token == token and L.folder.Parent ~= nil
end

-- A strike of `dmg` lands on model `m` (a heal when negative): its bar falls, its number floats, its hit shows.
local function struck(m: Model?, dmg: number, power: boolean)
	if m == nil then
		return
	end
	local hp = (m:GetAttribute("Hp") :: number?) or 0
	local left = math.clamp(hp - dmg, 0, (m:GetAttribute("MaxHp") :: number?) or hp)
	if dmg > 0 then
		m:SetAttribute("HitPower", if power then 1 else 0)
		m:SetAttribute("HitDmg", dmg)
		m:SetAttribute("HitAt", Workspace:GetServerTimeNow())
	end
	m:SetAttribute("Hp", left)
	if left <= 0 and hp > 0 then
		Creatures.play(m, "die")
	end
end

-- `m` steps up to `to` (or on the spot), plays `clip`, and comes back after the blow.
local function lunge(L: Live, m: Model?, from: CFrame?, to: CFrame?, clip: string)
	if m == nil or from == nil then
		return
	end
	Creatures.play(m, clip)
	local root = m.PrimaryPart
	if root == nil or to == nil or L.skip then
		return
	end
	local dir = (to.Position - from.Position) * Vector3.new(1, 0, 1)
	local reach = math.max(0, dir.Magnitude - Rumble.STEP)
	local goal = from + dir.Unit * reach
	local t = 0.35 / L.speed
	TweenService:Create(root, TweenInfo.new(t, Enum.EasingStyle.Quad), { CFrame = goal }):Play()
	task.delay(0.75 / L.speed, function()
		if root.Parent then
			TweenService:Create(root, TweenInfo.new(t, Enum.EasingStyle.Quad), { CFrame = from }):Play()
		end
	end)
end

-- A power attack's spell from `m` onto the foes `slots` (its first the one it aims at).
local function spell(L: Live, m: Model?, slots: { number })
	if m == nil then
		return
	end
	local first = L.models[2][slots[1] or 0]
	local hit = if first then first:FindFirstChild("Hit") :: BasePart? else nil
	if hit then
		m:SetAttribute("AimAt", hit.Position - Vector3.new(0, hit.Size.Y / 2, 0))
		m:SetAttribute("AimHeight", hit.Size.Y)
	end
	local aim = {}
	for _, j in slots do
		table.insert(aim, tostring(j))
	end
	m:SetAttribute("PowerAim", table.concat(aim, ","))
	m:SetAttribute("PowerAllies", "")
	Creatures.play(m, "magic")
end

local function strikes(L: Live, hits: { RumbleRules.Strike }?, power: boolean)
	for _, h in hits or {} do
		struck(L.models[2][h.foe], h.dmg, power)
	end
end

-- Play `events` on the models, then let the player go on.
local function play(L: Live, events: { any })
	local token = L.token
	L.busy, L.skip = true, false
	message(L, events)
	local b = L.battle
	for _, e in events do
		if not hold(L, token, 0.15) then
			return
		end
		local T, F = L.models[1], L.models[2]
		if e.t == "rumble" then
			local slots = {}
			for _, h in e.hits do
				table.insert(slots, h.foe)
			end
			for i, m in T do
				if i == e.titan then -- a ZZZ RUMBLE!: the Titan casts its ★★★ on every foe
					spell(L, m, slots)
				else
					lunge(L, m, L.homes[1][i], L.centre * CFrame.new(Rumble.GAP - 4, 0, 0), "attack")
				end
			end
			-- the Titan's spell lands 0.92 into its clip; the totals stay 1.65 either way
			local lead = if e.titan then 0.92 else 0.45
			if not hold(L, token, lead) then
				return
			end
			strikes(L, e.hits, true)
			hold(L, token, 1.65 - lead)
		elseif e.t == "move" then
			local m = T[e.unit]
			local first = e.hits[1]
			local all = #e.hits > 1
			lunge(L, m, L.homes[1][e.unit], if first and not all then L.homes[2][first.foe] else nil, "attack")
			if not hold(L, token, 0.45) then
				return
			end
			strikes(L, e.hits, false)
			if e.heal then -- Mend
				struck(T[e.heal.unit], -e.heal.amount, false)
			end
			local rest = 0.7
			if e.again then -- Double: a second swing inside the same 0.7, so the client's clock holds
				if m then
					Creatures.play(m, "attack")
				end
				if not hold(L, token, 0.35) then
					return
				end
				strikes(L, e.again, false)
				rest = 0.35
			end
			for _, d in e.drain or {} do -- Drain: the team's heal pops
				struck(T[d.unit], -d.amount, false)
			end
			hold(L, token, rest)
		elseif e.t == "card" and e.fired then
			local u = b.team[e.unit]
			local book = PowerFlipbooks.of(u.s, u.v, e.card.stars)
			if book then -- its flipbook plays on the client: the hits land on its impact frame
				local hit, after = PowerFlipbooks.timing(book)
				if not hold(L, token, hit) then
					return
				end
				strikes(L, e.hits, true)
				hold(L, token, after)
			else
				local slots = {}
				for _, h in e.hits do
					table.insert(slots, h.foe)
				end
				spell(L, T[e.unit], slots)
				if not hold(L, token, 0.9) then
					return
				end
				strikes(L, e.hits, true)
				hold(L, token, 1.3)
			end
		elseif e.t == "combo" then
			for _, u in e.units do
				Creatures.play(T[u] :: Model, "attack")
			end
			if e.titan then
				spell(L, T[e.titan], { 1 })
			end
			if not hold(L, token, 0.6) then
				return
			end
			strikes(L, e.hits, true)
			hold(L, token, 1.2)
		elseif e.t == "hit" then
			local f = F[e.foe]
			lunge(L, f, L.homes[2][e.foe], L.homes[1][e.unit], "attack")
			if not hold(L, token, 0.45) then
				return
			end
			if e.dmg > 0 then
				struck(T[e.unit], e.dmg, false)
			end
			if e.back then -- a Perfect dodge hits back
				Creatures.play(T[e.unit] :: Model, "attack")
				struck(f, e.back.dmg, false)
			end
			hold(L, token, 0.5)
		elseif e.t == "item" then -- a revive or a heal shows on its ally at once
			one(L, 1, e.ally or e.unit)
		elseif e.t == "wave" or e.t == "won" then
			if not hold(L, token, 0.8) then
				return
			end
		end
	end
	if L.token ~= token then
		return
	end
	if L.shown ~= `{b.level}:{b.wave}` then -- the next wave walks on, or the next level's first
		standFoes(L)
	end
	sync(L)
	L.busy = false
	message(L, nil)
end

-- Start a battle for `player` with `team` (its Titan at `titan`) and `items`, in arena `arena`; `send` sends
-- the "rumble" message. Refused without the arena's stand.
function Rumble.start(
	player: Player,
	team: { Owned },
	titan: number?,
	items: { string },
	arena: number,
	send: (any) -> ()
): (boolean, string?)
	Rumble.stop(player)
	local s = stand(arena)
	if s == nil then
		return false, "arena"
	end
	counter += 1
	local folder = Instance.new("Folder")
	folder.Name = `Rumble{player.UserId}`
	folder.Parent = Workspace
	local land = RaycastParams.new()
	land.FilterType = Enum.RaycastFilterType.Include
	land.FilterDescendantsInstances = { if s.Parent then s.Parent:FindFirstChild("Ground") or s else s }
	local L: Live = {
		battle = RumbleRules.new(team, titan, items, os.time() + counter * 7919),
		arena = arena,
		folder = folder,
		centre = CFrame.new(s.Position) * CFrame.new(0, 0, -Rumble.AHEAD),
		land = land,
		models = { {}, {} },
		homes = { {}, {} },
		shown = "",
		busy = false,
		speed = 1,
		skip = false,
		token = counter,
		owned = team,
		titan = titan,
		items = items,
		send = send,
	}
	lives[player] = L
	standTeam(L)
	standFoes(L)
	player:SetAttribute("Rumble", folder.Name)
	task.spawn(function() -- the place streams: load the arena round the player, then stand them out of shot
		local to = L.centre * CFrame.new(0, 4, 100) -- off to the camera's side, out of shot
		pcall(player.RequestStreamAroundAsync, player, to.Position)
		if player.Character and lives[player] == L then
			player.Character:PivotTo(to)
		end
	end)
	message(L, nil)
	return true, nil
end

local function liveOf(player: Player): (Live?, string?)
	local L = lives[player]
	if L == nil then
		return nil, "none"
	elseif L.busy then
		return nil, "busy"
	end
	return L, nil
end

-- The player's turn: their plan and every press's grade (RumbleRules.resolve); it plays out on the models.
function Rumble.turn(player: Player, plan: RumbleRules.Plan, grades: { string }, mash: number): (boolean, string?)
	local L, why = liveOf(player)
	if L == nil then
		return false, why
	end
	local events, no = RumbleRules.resolve(L.battle, plan, { p = grades, mash = mash })
	if events == nil then
		return false, no
	end
	task.spawn(play, L, events)
	return true, nil
end

-- The player's dodges (RumbleRules.dodge); the Legion's hits play out.
function Rumble.dodge(player: Player, grades: { string }): (boolean, string?)
	local L, why = liveOf(player)
	if L == nil then
		return false, why
	end
	local events, no = RumbleRules.dodge(L.battle, grades)
	if events == nil then
		return false, no
	end
	task.spawn(play, L, events)
	return true, nil
end

-- Cards picked after a won level (RumbleRules.pick): the next level's foes walk on.
function Rumble.pick(player: Player, ids: { number }): (boolean, string?)
	local L, why = liveOf(player)
	if L == nil then
		return false, why
	end
	local ok, no = RumbleRules.pick(L.battle, ids)
	if not ok then
		return false, no
	end
	standFoes(L)
	message(L, nil)
	return true, nil
end

-- The stage again from its first level, after a loss or the last level (RumbleRules.restart).
function Rumble.again(player: Player): (boolean, string?)
	local L, why = liveOf(player)
	if L == nil then
		return false, why
	end
	local ok, no = RumbleRules.restart(L.battle)
	if not ok then
		return false, no
	end
	standTeam(L)
	standFoes(L)
	message(L, nil)
	return true, nil
end

-- x2 (2) or the rest of this turn at once (3) while a turn plays out, or back to x1 (1).
function Rumble.speed(player: Player, n: number): (boolean, string?)
	local L = lives[player]
	if L == nil then
		return false, "none"
	end
	if n == 3 then
		L.skip = true
	else
		L.speed = n
	end
	return true, nil
end

-- The player leaves their battle (or left the game): its models go.
function Rumble.stop(player: Player)
	local L = lives[player]
	if L == nil then
		return
	end
	lives[player] = nil
	L.token = -1
	L.folder:Destroy()
	if player.Parent then
		player:SetAttribute("Rumble", nil)
		L.send({ closed = true })
	end
end

return Rumble
