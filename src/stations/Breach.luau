--!strict
-- The Breach (decision 0148): every hour on the hour the boss comes out of the huge Wave Portal and every
-- player in the hub sends their Titan, or without one their best animal (decision 0178). This module keeps the clock, picks who joins, runs the fight through
-- BreachRules in real time on the server (taps are only requests, `Breach.tap`), stands the boss and the Titans
-- and plays the log on them, and asks StationsServer to pay each helper (`hooks.pay`). It decides nothing
-- itself: the rules are BreachRules, the pay is the server's. The HUD reads ReplicatedStorage's Breach*
-- attributes (BreachAt, BreachBoss, BreachHp, BreachMaxHp) and the `breach` and `breach_done` messages.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BreachRules = require(Shared:WaitForChild("BreachRules"))
local StationRules = require(Shared:WaitForChild("StationRules"))
local Creatures = require(script.Parent:WaitForChild("Creatures"))
local World = require(script.Parent:WaitForChild("World"))

local Breach = {}

export type Hooks = {
	titan: (Player) -> StationRules.Owned?, -- what the player sends (BreachRules.entrant), or nil
	pay: (Player, number?, boolean) -> any, -- a helper's chest (and place, if beaten): the items paid, or nil
	fx: (Player, string, any) -> (),
}

local ENTRY = 4 -- seconds it roars in the portal's mouth before the fight starts
local GROUND = 0.4 -- the road before the portal, where the Titans stand
local RING = 0.4 + 1.35 * World.PORTAL_SCALE -- the top of the portal's ring (World.luau: its pillar), where the boss stands
local ROAD = 60 -- half the road north's width (World's ARENA_HALF): the road up to the portal is the hub too
local FRONT, GAP, PER_ROW = 96, 18, 6 -- the Titans' first row from the portal's middle, their spacing, a row's length

local due = BreachRules.nextAt(os.time())
local live: { fight: BreachRules.Fight, members: { Player }, start: number }? = nil

local function publish(name: string, value: any)
	ReplicatedStorage:SetAttribute(name, value)
end

-- The hub, and the road from it up to the portal's ring.
local function inHub(at: Vector3): boolean
	return Vector3.new(at.X, 0, at.Z).Magnitude <= World.HUB_RADIUS
		or (math.abs(at.X) <= ROAD and at.Z <= 0 and at.Z >= World.PORTAL.Z - World.PORTAL_RADIUS)
end

-- Where the `i`-th of `n` Titans stands: rows across the road before the boss, facing it.
local function spot(i: number, n: number): CFrame
	local row, col = (i - 1) // PER_ROW, (i - 1) % PER_ROW
	local inRow = math.min(PER_ROW, n - row * PER_ROW)
	local at = Vector3.new((col - (inRow - 1) / 2) * GAP, GROUND, World.PORTAL.Z + FRONT + row * GAP)
	return CFrame.lookAt(at, Vector3.new(at.X * 0.5, GROUND, World.PORTAL.Z))
end

-- What the client needs to dress a hit on `model` (set before Hp, they arrive in any order).
local function struck(model: Model?, dmg: number, hp: number, power: boolean, click: boolean, final: boolean)
	if model == nil then
		return
	end
	model:SetAttribute("HitPower", if power then 1 else 0)
	model:SetAttribute("HitDmg", dmg)
	model:SetAttribute("HitFinal", if final then 1 else 0)
	model:SetAttribute("HitCrit", 0)
	model:SetAttribute("HitKo", if hp <= 0 then 1 else 0)
	model:SetAttribute("HitClick", if click then 1 else 0)
	model:SetAttribute("HitAt", Workspace:GetServerTimeNow())
	model:SetAttribute("Hp", math.max(0, hp))
end

local function busy(model: Model): boolean -- an attack or the breath still playing
	local anim, at = model:GetAttribute("Anim"), model:GetAttribute("AnimAt")
	local length = if type(anim) == "string" then Creatures.LENGTH[anim] else nil
	return length ~= nil and anim ~= "hit" and type(at) == "number" and Workspace:GetServerTimeNow() - at < length
end

local function come(hooks: Hooks)
	local members, team = {}, {}
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character.PrimaryPart
		local titan = if root and inHub(root.Position) then hooks.titan(player) else nil
		if titan then
			table.insert(members, player)
			table.insert(team, titan)
		end
	end
	if #team < BreachRules.MIN_TITANS then
		return -- nobody in the hub: it does not come
	end
	local fight = BreachRules.start(team, BreachRules.BOSSES[1].id)
	local boss = fight.boss
	local folder = Instance.new("Folder")
	folder.Name = "Breach"
	folder.Parent = Workspace
	-- the boss in the portal's mouth, facing the hub; it roars (its `win` clip) as it comes out
	local mouth = World.PORTAL + Vector3.new(0, RING, 0)
	local bossModel = Creatures.spawn(boss.asset, CFrame.lookAt(mouth, mouth + Vector3.new(0, 0, 1)), folder)
	if bossModel then
		bossModel:SetAttribute("Side", 2)
		bossModel:SetAttribute("MaxHp", fight.maxHp)
		bossModel:SetAttribute("Hp", fight.hp)
		Creatures.play(bossModel, "win")
	end
	local aim = if bossModel then bossModel:FindFirstChild("Hit") :: BasePart? else nil
	local ours: { Model? } = {}
	for i, a in team do
		local model =
			Creatures.spawn(Creatures.asset(a.s, a.v), spot(i, #team), folder, nil, a.coat or a.rainbow) :: Model?
		if model then
			Creatures.describe(model, a.s, a.v, a)
			model:SetAttribute("Side", 1)
			model:SetAttribute("Owner", members[i].UserId)
			model:SetAttribute("MaxHp", fight.titans[i].maxHp)
			model:SetAttribute("Hp", fight.titans[i].hp)
		end
		ours[i] = model
	end
	publish("BreachBoss", boss.name)
	publish("BreachMaxHp", fight.maxHp)
	publish("BreachHp", fight.hp)
	for _, player in Players:GetPlayers() do
		hooks.fx(player, "breach", { name = boss.name, joined = table.find(members, player) ~= nil })
	end
	task.wait(ENTRY)
	if bossModel then
		Creatures.play(bossModel, "idle")
	end
	local start = os.clock()
	live = { fight = fight, members = members, start = start }
	local shown = 0
	-- shortcut: a clip starts when its blow lands (the fight is decided live, not ahead); lead it if it looks late
	while true do
		BreachRules.advance(fight, os.clock() - start)
		for k = shown + 1, #fight.log do
			local e = fight.log[k]
			local final = fight.over == "won" and k == #fight.log
			if e.side == 1 then
				local actor = ours[e.slot]
				if actor and not e.click then
					if e.power and aim then -- its spell lands on the boss
						actor:SetAttribute("AimAt", aim.Position - Vector3.new(0, aim.Size.Y / 2, 0))
						actor:SetAttribute("AimHeight", aim.Size.Y)
					end
					Creatures.play(actor, if e.power then "magic" else "attack")
				end
				struck(bossModel, e.dmg, e.hp, e.power == true, e.click == true, final)
				if bossModel and e.power and not busy(bossModel) then
					Creatures.play(bossModel, "hit")
				end
			else
				if bossModel then
					Creatures.play(bossModel, if e.power then "magic" else "attack")
				end
				local hits = { { slot = e.tslot, dmg = e.dmg, hp = e.hp } }
				for _, x in e.also or {} do
					table.insert(hits, x)
				end
				for _, x in hits do
					local model = ours[x.slot]
					struck(model, x.dmg, x.hp, e.power == true, false, false)
					if model then
						Creatures.play(model, if x.hp <= 0 then "die" else "hit")
					end
				end
			end
		end
		shown = #fight.log
		for i, f in fight.titans do -- a Titan back up after its knock-out
			local model = ours[i]
			if model and f.hp > 0 and model:GetAttribute("Hp") == 0 then
				model:SetAttribute("Hp", f.hp)
				Creatures.play(model, "idle")
			end
		end
		publish("BreachHp", fight.hp)
		if fight.over then
			break
		end
		task.wait(0.1)
	end
	live = nil
	local beaten = fight.over == "won"
	if bossModel then
		Creatures.play(bossModel, if beaten then "die" else "win") -- or it roars and goes back through
	end
	for _, model in ours do
		if model and beaten then
			Creatures.play(model, "win")
		end
	end
	-- the pay: a chest for every helper, the top three's prizes on top (BreachRules.prize, via the server's save)
	local r = BreachRules.results(fight)
	local top = {}
	for _, i in r.top do
		table.insert(top, { name = members[i].DisplayName, dmg = r.dealt[i] })
	end
	for _, player in Players:GetPlayers() do
		local i = table.find(members, player)
		local items = if i and r.helped[i] then hooks.pay(player, table.find(r.top, i), beaten) else nil
		hooks.fx(player, "breach_done", {
			name = boss.name,
			beaten = beaten,
			top = top,
			dmg = if i then r.dealt[i] else nil,
			rank = if i then table.find(r.top, i) else nil,
			items = items,
		})
	end
	publish("BreachBoss", nil)
	task.wait(6)
	if bossModel and not beaten then -- it sinks back into the portal
		for _, d in bossModel:GetDescendants() do
			if d:IsA("BasePart") then
				TweenService:Create(d, TweenInfo.new(1.2), { Transparency = 1 }):Play()
			end
		end
		task.wait(1.2)
	end
	folder:Destroy()
end

-- Start the clock: it comes on every hour (BreachRules.nextAt) while the server runs.
function Breach.start(hooks: Hooks)
	publish("BreachAt", due)
	task.spawn(function()
		while true do
			task.wait(1)
			if os.time() >= due then
				due = BreachRules.nextAt(os.time())
				local ok, err = pcall(come, hooks)
				if not ok then
					live = nil
					publish("BreachBoss", nil)
					local left = Workspace:FindFirstChild("Breach")
					if left then
						left:Destroy()
					end
					warn(`[Breach] {err}`)
				end
				publish("BreachAt", due)
			end
		end
	end)
end

-- Admin (STATION-225): it comes in ten seconds, to try it without waiting for the hour.
function Breach.now(): (boolean, string?)
	if live or ReplicatedStorage:GetAttribute("BreachBoss") then
		return false, "breach_on"
	end
	due = os.time() + 10
	publish("BreachAt", due)
	return true, nil
end

-- A player in the fight taps `n` times since their last batch: strikes of their Titan, as many as
-- BreachRules.strike believes (the router's tokens limit how often a batch comes).
function Breach.tap(player: Player, n: number): (boolean, string?)
	local i = if live then table.find(live.members, player) else nil
	if live == nil or i == nil then
		return false, "no_fight"
	end
	BreachRules.advance(live.fight, os.clock() - live.start)
	BreachRules.strike(live.fight, i, n) -- taps it does not believe are dropped quietly, as a wave's clicks
	return true, nil
end

return Breach
