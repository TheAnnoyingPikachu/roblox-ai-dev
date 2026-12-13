--!strict
-- Rumble Turns on the battlefield (decisions 0161, 0163, 0164; SHANNON's Gameplay answers): each player's
-- battle (`RumbleRules`) in a free arena, the team on the left and the Legion on the right, seen from behind the team, and
-- each turn played on the models as the events come: in team order each animal's item shows first, then its move
-- steps up and strikes; then the cards play their power attacks in team order (decision 0164; a flipbook on the
-- client when it has one, decision 0162, else its spell), then the combos, and the Legion's hits land on whoever
-- they aimed at. The client plans and
-- presses (`HudRumble`) and gets the battle after each step in the "rumble" message. Nothing is saved or paid here:
-- a campaign battle's owner (StationsServer, decision 0167) is told after each step through `on`, and what it answers
-- goes out with the battle as its `note`.
-- The models carry `Side`, `Hp` and `MaxHp`, so `Creatures.client` draws their bars and numbers as in a wave.

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RumbleRules = require(Shared:WaitForChild("RumbleRules"))
local PowerFlipbooks = require(Shared:WaitForChild("PowerFlipbooks"))
local StationAssets = require(Shared:WaitForChild("StationAssets"))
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
	at: number, -- os.clock() of the last accepted turn, dodge or pick (the start too): an idle battle ends
	owned: { Owned },
	titan: number?,
	items: { string },
	send: (payload: any) -> (),
	on: ((player: Player, b: Battle) -> any?)?, -- after each turn and dodge: what to tell the HUD of it (`note`)
	note: any?,
}

local Rumble = {}

Rumble.AHEAD = 66 -- the battle's middle, this far up the field from the stand (its lines clear of the summoning circle)
Rumble.GAP = 24 -- each side's first line this far from the middle
Rumble.STEP = 9 -- an attacker steps up to this far from its target
Rumble.PAD = 6 -- studs between two neighbours' sides in a line, whatever their size (SHANNON: "enough space")
Rumble.SLANT = 4 -- each next animal stands this much further back, the Titan last
Rumble.FILE, Rumble.STAGGER = 14, 7 -- the Legion's second file: this far behind the first, this far to the side
Rumble.ITEM = 0.5 -- an item's beat before its animal's move (the client's TAKES.item is 0.15 + this)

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

-- Places across the field (centred on 0) for models `w` studs wide standing side by side, PAD between them.
local function lanes(w: { number }): { number }
	local out, at = {}, 0
	for i, x in w do
		at += if i > 1 then (w[i - 1] + x) / 2 + Rumble.PAD else 0
		out[i] = at
	end
	for i in out do
		out[i] -= at / 2
	end
	return out
end

-- The point `x` along the battle and `z` across it, its feet on the land, facing the other side.
local function stood(L: Live, side: number, x: number, z: number): CFrame
	local land = (L.centre * CFrame.new(x, 0, z)).Position
	local hit = Workspace:Raycast(land + Vector3.new(0, 60, 0), Vector3.new(0, -120, 0), L.land)
	local y = if hit then hit.Position.Y + 0.05 else land.Y
	local look = L.centre * CFrame.new(if side == 1 then 1000 else -1000, 0, z)
	return CFrame.lookAt(Vector3.new(land.X, y, land.Z), Vector3.new(look.X, y, look.Z))
end

-- Every slot of side `side` (1 the team, 2 this wave's foes), left to right as the camera behind the team sees
-- them. The team is one line in team order, each a little further back; the Legion files of three, the second
-- STAGGER over so none hides behind another. Neighbours stand PAD apart by their models' widths: big ones take room.
local function homes(L: Live, side: number): { CFrame }
	local w = {}
	if side == 1 then
		for i, a in L.owned do
			local asset = StationAssets[Creatures.asset(a.s, a.v)]
			w[i] = if asset then asset.size[1] else 6
		end
	else
		for i, f in L.battle.foes do -- (Rumble's boss is the ogre commander: never a dragon's BOSS_DRAGON)
			w[i] = Creatures.foeSize(f.id).X * (if f.boss then Creatures.BOSS_SIZE else 1)
		end
	end
	local out = {}
	local per = if side == 1 then math.max(1, #w) else 3
	for first = 1, #w, per do
		local file = (first - 1) // per
		for k, z in lanes(table.move(w, first, math.min(#w, first + per - 1), 1, {})) do
			local i = first + k - 1
			local x = if side == 1 then -Rumble.GAP - (i - 1) * Rumble.SLANT else Rumble.GAP + file * Rumble.FILE
			out[i] = stood(L, side, x, z + file * Rumble.STAGGER)
		end
	end
	return out
end

-- Health on model `i` of `side` as the battle has it now, or `hp` (a fallen one lies down, a revived one stands).
local function one(L: Live, side: number, i: number, hp: number?)
	local x = ((if side == 1 then L.battle.team else L.battle.foes) :: { any })[i]
	local m = L.models[side][i]
	if m == nil or x == nil then
		return
	end
	local now = hp or x.hp
	local was = (m:GetAttribute("Hp") :: number?) or now
	m:SetAttribute("MaxHp", x.maxHp)
	m:SetAttribute("Hp", now)
	if now <= 0 and was > 0 then
		Creatures.play(m, "die")
	elseif now > 0 and was <= 0 then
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
	L.models[2], L.homes[2] = {}, homes(L, 2)
	for i, f in L.battle.foes do
		local m = Creatures.spawnFoe(f.id, L.homes[2][i], L.folder, f.boss)
		if m then
			-- reaches a client whole, Hit and all: the HUD aims by its Hit
			m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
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
	L.models[1], L.homes[1] = {}, homes(L, 1)
	for i, a in L.owned do
		local m = Creatures.spawn(Creatures.asset(a.s, a.v), L.homes[1][i], L.folder, nil, a.coat or a.rainbow)
		if m then
			-- reaches a client whole, Hit and all: the HUD aims by its Hit
			m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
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
		note = L.note,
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

-- Play `events` on the models (it returns early once the battle is gone).
local function show(L: Live, token: number, events: { any })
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
				if T[u] then -- (a model that did not load is not there)
					Creatures.play(T[u], "attack")
				end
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
				if T[e.unit] then
					Creatures.play(T[e.unit], "attack")
				end
				struck(f, e.back.dmg, false)
			end
			hold(L, token, 0.5)
		elseif e.t == "item" then -- before its animal's move: a revive or a heal shows on its ally, then a beat
			if e.hp then
				one(L, 1, e.ally, e.hp)
			end
			if not hold(L, token, Rumble.ITEM) then
				return
			end
		elseif e.t == "wave" or e.t == "won" then
			if not hold(L, token, 0.8) then
				return
			end
		end
	end
end

-- Play `events` on the models, then let the player go on. Whatever throws on the way, the turn still ends: the
-- battle already holds its result, and a play-out that died with `busy` set refused every later request (QA sweep,
-- SRV-5 and RUM-15).
local function play(L: Live, events: { any })
	local token = L.token
	L.busy, L.skip = true, false
	message(L, events)
	local played, err = pcall(show, L, token, events)
	if L.token ~= token then
		return
	end
	local synced, err2 = pcall(function()
		local b = L.battle
		if L.shown ~= `{b.level}:{b.wave}` then -- the next wave walks on, or the next level's first
			standFoes(L)
		end
		sync(L)
	end)
	if not (played and synced) then
		warn(`[Rumble] a turn's play-out failed: {tostring(if played then err2 else err)}`)
	end
	L.busy = false
	message(L, nil)
end

-- Start a battle for `player` with `team` (its Titan at `titan`) and `items`, in arena `arena`; `send` sends
-- the "rumble" message. `opts` are RumbleRules.new's (the admin test gives only its stage: foes sized from the
-- team, the test deck, nothing locked; a campaign battle gives RumbleCampaign.options), `on` is told the battle
-- after each turn and dodge and `note` goes out with the first message. Refused without the arena's stand.
function Rumble.start(
	player: Player,
	team: { Owned },
	titan: number?,
	items: { string },
	arena: number,
	send: (any) -> (),
	opts: RumbleRules.Options?,
	on: ((Player, Battle) -> any?)?,
	note: any?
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
	local seed = os.time() + counter * 7919
	local battle = RumbleRules.new(team, titan, items, seed, opts)
	if battle == nil then -- a kept run for a team of another size (RumbleCampaign.options gives none): from level 1
		local fresh = table.clone(opts :: RumbleRules.Options)
		fresh.resume = nil
		battle = RumbleRules.new(team, titan, items, seed, fresh)
	end
	local L: Live = {
		battle = battle :: Battle,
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
		at = os.clock(),
		owned = team,
		titan = titan,
		items = items,
		send = send,
		on = on,
		note = note,
	}
	lives[player] = L
	standTeam(L)
	standFoes(L)
	player:SetAttribute("Rumble", folder.Name)
	task.spawn(function() -- the place streams: load the arena round the player, then stand them out of shot
		local to = Rumble.spot(player) :: CFrame
		pcall(player.RequestStreamAroundAsync, player, to.Position)
		if player.Character and lives[player] == L then
			player.Character:PivotTo(to)
		end
	end)
	message(L, nil)
	return true, nil
end

-- `player`'s live battle, if any (the campaign's owner reads its phase, stage and stars).
function Rumble.battle(player: Player): Battle?
	local L = lives[player]
	return if L then L.battle else nil
end

-- Where `player`'s character stands for their battle, if they are in one: off to the camera's side, out of the
-- FOV-48 home shot on 16:9, 21:9 and a phone. A character reset in a battle is put back here (StationsServer).
function Rumble.spot(player: Player): CFrame?
	local L = lives[player]
	return if L then L.centre * CFrame.new(0, 4, 135) else nil
end

-- os.clock() of the last move `player`'s battle accepted (a turn, a dodge, a pick, or its start), if they are in
-- one: StationsServer ends a battle left idle (ArenaRules.idle).
function Rumble.at(player: Player): number?
	local L = lives[player]
	return if L then L.at else nil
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

-- What the battle's owner says of the turn or dodge just resolved (`on`), for the HUD. An error there must not stop
-- the show: the battle has moved on, and a client never told of it could only leave (QA sweep, RUM-15).
local function noted(L: Live, player: Player): any?
	if L.on == nil then
		return nil
	end
	local ok, note = pcall(L.on, player, L.battle)
	if not ok then
		warn(`[Rumble] the battle's owner failed after a turn: {tostring(note)}`)
		return nil
	end
	return note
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
	L.at = os.clock()
	L.note = noted(L, player)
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
	L.at = os.clock()
	L.note = noted(L, player)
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
	L.at = os.clock()
	L.note = nil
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
	L.at = os.clock()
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

-- The player leaves their battle (or left the game): its models go. `why` tells the HUD when the battle was ended
-- for them ("idle").
function Rumble.stop(player: Player, why: string?)
	local L = lives[player]
	if L == nil then
		return
	end
	lives[player] = nil
	L.token = -1
	L.folder:Destroy()
	if player.Parent then
		player:SetAttribute("Rumble", nil)
		L.send({ closed = true, why = why })
	end
end

return Rumble
