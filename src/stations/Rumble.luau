--!strict
-- Rumble Turns on the battlefield (decisions 0161, 0163, 0164; SHANNON's Gameplay answers): each player's
-- battle (`RumbleRules`) in a free arena, the team on the left and the Legion on the right, seen from behind the team, and
-- each turn played on the models as the events come: in team order each animal's item shows first, then its move
-- steps up and strikes; then the cards play their power attacks in team order (decision 0164; a flipbook on the
-- client when it has one, decision 0162, else its spell), then the combos, and the Legion's hits land on whoever
-- they aimed at. The client plans and
-- presses (`HudRumble`) and gets the battle after each step in the "rumble" message. The server judges every press
-- itself (decision 0168, batch 3): `turn` takes the plan and opens the press phase, `press` takes each ring's opening
-- and each key with its timestamp, `done` closes the phase on the server's clock and resolves it with the server's
-- own grades; the dodges are a phase of their own, opened when the turn has played out. A client never sends a grade.
-- Nothing is saved or paid here:
-- a campaign battle's owner (StationsServer, decision 0167) is told after each step through `on`, and what it answers
-- goes out with the battle as its `note`.
-- The models carry `Side`, `Hp` and `MaxHp`, so `Creatures.client` draws their bars and numbers as in a wave.

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RumbleRules = require(Shared:WaitForChild("RumbleRules"))
local WheelJudge = require(Shared:WaitForChild("WheelJudge"))
local WheelLesson = require(Shared:WaitForChild("WheelLesson"))
local WheelMode = require(Shared:WaitForChild("WheelMode"))
local WheelRun = require(Shared:WaitForChild("WheelRun"))
local WheelShow = require(Shared:WaitForChild("WheelShow"))
local PowerFlipbooks = require(Shared:WaitForChild("PowerFlipbooks"))
local PREVIEW = require(game:GetService("ReplicatedStorage"):WaitForChild("Preview"))
if not PREVIEW then
	PowerFlipbooks.dropPreview()
end
local StationAssets = require(Shared:WaitForChild("StationAssets"))
local StationConfig = require(Shared:WaitForChild("StationConfig"))
local StationRules = require(Shared:WaitForChild("StationRules"))
local Creatures = require(script.Parent:WaitForChild("Creatures"))

type Owned = StationRules.Owned
type Battle = RumbleRules.Battle
-- A press phase: the turn's presses (`plan`) or the Legion's dodges (no plan).
type Phase = {
	J: RumbleRules.Judging,
	plan: RumbleRules.Plan?,
	got: number, -- messages of the press channel taken since it opened (`done` waits for all the client sent)
	told: number, -- the client has been told every ring's grade up to this one
}
-- What the models of a battle need and nothing of its rules: where they stand, whose they are, and a `battle` read for
-- its team's and foes' `hp`, `maxHp`, `id`, `name`, `boss`, `elite` and `tactic`, and its `level` and `wave`. A Live is a
-- Stage with a RumbleRules battle behind it; the Wheel Duel stage preview (decision 0199, P4) is one with a plain
-- sheet and a judge (decision 0199, P6) and nothing else.
type Stage = {
	battle: any,
	arena: number,
	folder: Folder,
	centre: CFrame,
	land: RaycastParams,
	models: { { Model? } },
	homes: { { CFrame } },
	shown: string,
	token: number,
	at: number,
	owned: { Owned },
	titan: number?,
	send: (payload: any) -> (),
	player: Player,
}
-- What the owner is told of a fight that is over: the region, the level (as it was fought), what it came to, the kind of
-- campaign it was ("campaign", "bounty" or "tower", P12c), the bounty that was fought and `paid`, the coins a climb has
-- paid so far, which the owner adds to (it is the host's, per climb).
type StepInfo = {
	stage: number,
	level: number,
	out: WheelRun.Outcome,
	kind: string,
	bounty: { day: number, level: number, twist: string }?,
	paid: { coins: number },
}
type Step = (player: Player, info: StepInfo) -> any?
-- A Wheel campaign level on a stage preview (decision 0199, P10b): the region, the run as the level began, the level the
-- judge is judging and, once the fight is over, what it came to. `step` is the owner's (StationsServer): it pays what
-- the fight earned and returns the `note` the HUD shows; `away` walks the player back to the portal when the turn clock
-- closes the stage (as the idle sweep does); `turn` counts the turn clock's arming. `kind` (P12c) is "campaign" (the
-- region's levels, with the run kept for the hour) or an aside that reads and writes no kept run: "bounty" (one fight,
-- `bounty` its day, level and twist), "tower" (the floors of one region, a loss ending the climb) or "lesson" (P13c: the
-- intro's scripted fight, which cannot be lost).
type Campaign = {
	kind: string,
	bounty: { day: number, level: number, twist: string }?,
	paid: { coins: number },
	stage: number,
	run: WheelRun.Run,
	level: WheelRun.Level,
	out: WheelRun.Outcome?,
	step: Step,
	away: (player: Player) -> (),
	turn: number,
}
-- A stage preview: a Stage and the judge of the person's round on it (decision 0199, P6): the run its inputs are
-- judged against, and for a Wheel campaign level (P10b) the level.
type Preview = Stage & { judge: WheelJudge.Judge, campaign: Campaign? }
type Live = {
	battle: Battle,
	press: Phase?, -- the press phase open now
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
	player: Player,
	ends: number?, -- the shared clock when the turn being planned runs out (decision 0186); nil while none runs
	turn: string?, -- the turn `ends` was wound for
	late: boolean?, -- the last turn ran out: its dodges do not count as the player being there (`at`)
}

local Rumble = {}

Rumble.AHEAD = 66 -- the battle's middle, this far up the field from the stand (its lines clear of the summoning circle)
Rumble.GAP = 24 -- each side's first line this far from the middle
Rumble.STEP = 9 -- an attacker steps up to this far from its target
Rumble.PAD = 6 -- studs between two neighbours' sides in a line, whatever their size (SHANNON: "enough space")
Rumble.SLANT = 4 -- each next animal stands this much further back, the Titan last
Rumble.FILE, Rumble.STAGGER = 14, 7 -- the Legion's second file: this far behind the first, this far to the side
Rumble.GRACE = 1.5 -- a GO pressed as the clock shows 0:00 still has this long to arrive
Rumble.ITEM = 0.5 -- an item's beat before its animal's move (the client's TAKES.item is 0.15 + this)

local lives: { [Player]: Live } = {}
local wheels: { [Player]: Preview } = {} -- the stage previews: models and a judge, no battle, so no turn or press reaches one
local counter = 0
local random = Random.new() -- (seeded by the engine: nothing a client can work out)

-- A seed nobody can guess. The battle gets a new one before every step that draws (a turn's resolve, the dodges', a
-- pick, a restart), so what a client has seen drawn says nothing of the next draw (QA sweep, SRV-6: the rules'
-- generator is small enough to search, were one seed to serve a whole battle).
local function seed(): number
	return random:NextInteger(1, 2147483646)
end

-- The clock the presses are judged on: the one a client reads as Workspace:GetServerTimeNow().
local function clock(): number
	return Workspace:GetServerTimeNow()
end

-- Whether arena `a` holds a Rumble Turns battle (the wave runs keep out of it).
function Rumble.active(a: number): boolean
	for _, L in lives do
		if L.arena == a then
			return true
		end
	end
	for _, W in wheels do
		if W.arena == a then
			return true
		end
	end
	return false
end

-- Whether `player` is in one (or in a stage preview, which holds an arena the same way).
function Rumble.has(player: Player): boolean
	return lives[player] ~= nil or wheels[player] ~= nil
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
local function stood(L: Stage, side: number, x: number, z: number): CFrame
	local land = (L.centre * CFrame.new(x, 0, z)).Position
	local hit = Workspace:Raycast(land + Vector3.new(0, 60, 0), Vector3.new(0, -120, 0), L.land)
	local y = if hit then hit.Position.Y + 0.05 else land.Y
	local look = L.centre * CFrame.new(if side == 1 then 1000 else -1000, 0, z)
	return CFrame.lookAt(Vector3.new(land.X, y, land.Z), Vector3.new(look.X, y, look.Z))
end

-- Every slot of side `side` (1 the team, 2 this wave's foes), left to right as the camera behind the team sees
-- them. The team is one line in team order, each a little further back; the Legion files of three, the second
-- STAGGER over so none hides behind another. Neighbours stand PAD apart by their models' widths: big ones take room.
local function homes(L: Stage, side: number): { CFrame }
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
local function one(L: Stage, side: number, i: number, hp: number?)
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
local function sync(L: Stage)
	for side = 1, 2 do
		for i in L.models[side] do
			one(L, side, i)
		end
	end
end

-- The foe models for the battle's level and wave.
local function standFoes(L: Stage)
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
			local tactic = f.tactic and RumbleRules.TACTICS[f.tactic] -- its colour over an elite's gold (decision 0177)
			if f.elite or f.boss or tactic then
				local edge = Instance.new("Highlight")
				edge.FillTransparency, edge.OutlineTransparency = 1, 0
				edge.OutlineColor = if tactic
					then Color3.fromRGB(table.unpack(tactic.rgb))
					elseif f.boss then Color3.fromRGB(255, 70, 90)
					else Color3.fromRGB(255, 210, 80)
				edge.Parent = m
			end
		end
		L.models[2][i] = m
	end
	L.shown = `{L.battle.level}:{L.battle.wave}`
	sync(L)
end

local function standTeam(L: Stage)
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

-- The "rumble" message. The battle goes as RumbleRules.public gives it (no seed, no deck, no coming waves), and
-- not at all with a turn's events: the HUD plays those from the battle it has and takes the new one when they end
-- (QA sweep, SRV-6, SRV-14, RUM-25).
local function message(L: Live, events: { any }?)
	L.send({
		ends = if events or L.busy then nil else L.ends,
		battle = if events then nil else RumbleRules.public(L.battle),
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
		elseif e.t == "move" and not e.idle then -- (idle: no foe left, so no swing; the client's clock skips it too)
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
		elseif e.t == "glance" then -- the Legion's hits too small to dodge (RumbleRules.slight): all at once
			local went = {}
			for _, h in e.hits do
				if not went[h.foe] then
					went[h.foe] = true
					lunge(L, F[h.foe], L.homes[2][h.foe], L.homes[1][h.unit], "attack")
				end
			end
			if not hold(L, token, 0.45) then
				return
			end
			for _, h in e.hits do
				struck(T[h.unit], h.dmg, false)
				if h.back then -- Thorns
					struck(F[h.foe], h.back.dmg, false)
				end
			end
			hold(L, token, 0.5)
		elseif e.t == "mend" then -- a healer: its strike clip, then its ally's health comes back
			if F[e.foe] then
				Creatures.play(F[e.foe], "attack")
			end
			if not hold(L, token, 0.45) then
				return
			end
			struck(F[e.ally], -e.amount, false)
			hold(L, token, 0.5)
		elseif e.t == "item" then -- before its animal's move: a revive or a heal shows on its ally, then a beat
			if e.hp then
				one(L, 1, e.ally, e.hp)
			end
			if not hold(L, token, Rumble.ITEM) then
				return
			end
		elseif e.t == "roar" then -- the Titan rears up and stamps as it roars (its "magic" clip lands 0.92 s in)
			local m = T[e.unit]
			if m then
				m:SetAttribute("PowerAim", "") -- (no spell of an earlier turn's aim with it)
				Creatures.play(m, "magic")
			end
			hold(L, token, 1.2)
		elseif e.t == "late" then -- the turn clock ran out (decision 0186): a beat to read why
			hold(L, token, 0.95)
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
local wind: (Live) -> () -- (below: the turn clock, which plays a missed turn)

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
	if L.battle.phase == "dodge" then -- the Legion's turn: its rings open from now, however fast the show was played
		L.press = {
			J = RumbleRules.judging(RumbleRules.dodgeRings(L.battle), clock(), L.battle.scripted ~= nil),
			got = 0,
			told = 0,
		}
	end
	L.busy = false
	wind(L)
	message(L, nil)
end

-- The turn being planned has TURN_SECONDS (decision 0186): when they run out the team misses it and the Legion takes
-- its turn. Wound once a turn, as the turn is shown; a scripted battle waits for its player. `play` is its show.
function wind(L: Live)
	local b = L.battle
	local key = `{b.stage}:{b.level}:{b.wave}:{b.turn}`
	if b.phase ~= "plan" or b.scripted or L.turn == key then
		return
	end
	local ends = clock() + RumbleRules.TURN_SECONDS
	L.turn, L.ends = key, ends
	task.delay(RumbleRules.TURN_SECONDS + Rumble.GRACE, function()
		if lives[L.player] ~= L or L.ends ~= ends or L.press or L.busy then
			return -- (the battle is gone, or the turn was taken)
		end
		b.seed = seed()
		local events = RumbleRules.skip(b)
		if events == nil then
			return
		end
		L.ends, L.late = nil, true -- (not `at`: a player who has walked off still goes idle)
		if L.on then
			local ok, note = pcall(L.on, L.player, b)
			L.note = if ok then note else nil
		end
		play(L, events)
	end)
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
	local first = seed()
	local battle = RumbleRules.new(team, titan, items, first, opts)
	if battle == nil then -- a kept run for a team of another size (RumbleCampaign.options gives none): from level 1
		local fresh = table.clone(opts :: RumbleRules.Options)
		fresh.resume = nil
		battle = RumbleRules.new(team, titan, items, first, fresh)
	end
	(battle :: Battle).keys = seed() -- the press patterns' seed goes to the client: never the battle's own
	local L: Live = {
		battle = battle :: Battle,
		arena = arena,
		folder = folder,
		centre = CFrame.new(s.Position) * CFrame.new(0, 0, -Rumble.AHEAD),
		land = land,
		models = { {}, {} },
		homes = { {}, {} },
		shown = "",
		press = nil,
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
		player = player,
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
	wind(L)
	message(L, nil)
	return true, nil
end

-- Wheel campaign runs kept for the hour, by UserId (decision 0199, P10b): the level as it began, for a run left without
-- backing out (the player left the game, the stage went idle or the turn clock ran out) or between two levels. P11
-- moves them into the save; until then a server restart forgets them.
local kept: { [number]: WheelRun.Run } = {}

-- Keep `run` (nil: drop the slot) for `player` as the campaign's own run, as of `now`. Only a campaign's: a bounty or a
-- climb never reaches the slot (decision 0199, P12c), so nothing it does can lose the run a player left to try one.
local function remember(player: Player, c: Campaign, run: WheelRun.Run?, now: number)
	if c.kind ~= "campaign" then
		return
	elseif run then
		kept[player.UserId] = WheelRun.keep(run, now)
	else
		kept[player.UserId] = nil
	end
end

-- The sheet the stage's models and bars read: each animal at the health it starts on (`have`, else its most) and each
-- foe at its sized health (`foeHp`; the stage preview has none).
local function sheetOf(team: { Owned }, fighters: { any }, foes: { any }, foeHp: number?, level: number): any
	local sheet =
		{ level = level, wave = 1, team = {}, foes = {} } :: { level: number, wave: number, team: { any }, foes: { any } }
	for i, a in team do
		local va = if a.v then StationConfig.variant(a.s, a.v) else nil -- (Odin Jackal, not Jackal)
		local sp = StationConfig.species(a.s)
		local f = fighters[i]
		sheet.team[i] = { hp = f.have or f.hp, maxHp = f.hp, name = if va then va.name elseif sp then sp.name else a.s }
	end
	for i, f in foes do
		local hp = math.round(f.hp * (foeHp or 1))
		sheet.foes[i] = { id = f.id, boss = f.boss, name = f.name, hp = hp, maxHp = hp }
	end
	return sheet
end

-- The client's name pills (the models carry them as StageName).
local function named(W: Stage)
	for side, list in { W.battle.team, W.battle.foes } do
		for i, m in W.models[side] do
			if m then
				m:SetAttribute("StageName", list[i].name)
			end
		end
	end
end

-- Stand a stage for `player`: a folder in `arena`'s field with the team and the foes of `sheet` on it, the player
-- out of shot, and the judge of the round on it. Nothing is sent.
local function raise(
	player: Player,
	team: { Owned },
	titan: number?,
	arena: number,
	send: (any) -> (),
	sheet: any,
	judge: WheelJudge.Judge
): (Preview?, string?)
	Rumble.stop(player)
	local s = stand(arena)
	if s == nil then
		return nil, "arena"
	end
	counter += 1
	local folder = Instance.new("Folder")
	folder.Name = `Rumble{player.UserId}`
	folder.Parent = Workspace
	local land = RaycastParams.new()
	land.FilterType = Enum.RaycastFilterType.Include
	land.FilterDescendantsInstances = { if s.Parent then s.Parent:FindFirstChild("Ground") or s else s }
	local W: Preview = {
		battle = sheet,
		arena = arena,
		folder = folder,
		centre = CFrame.new(s.Position) * CFrame.new(0, 0, -Rumble.AHEAD),
		land = land,
		models = { {}, {} },
		homes = { {}, {} },
		shown = "",
		token = counter,
		at = os.clock(),
		owned = team,
		titan = titan,
		send = send,
		player = player,
		judge = judge,
	}
	wheels[player] = W
	standTeam(W)
	standFoes(W)
	named(W)
	player:SetAttribute("Rumble", folder.Name)
	task.spawn(function() -- stand the player out of shot, as a battle does
		local to = Rumble.spot(player) :: CFrame
		pcall(player.RequestStreamAroundAsync, player, to.Position)
		if player.Character and wheels[player] == W then
			player.Character:PivotTo(to)
		end
	end)
	return W, nil
end

-- The "wheel" message that stands a round: `{ folder, centre, team, foes, show, seed }` (the fighters and the fight the
-- round runs from, and its seed), and for a campaign level `campaign`.
local function standing(W: Preview, sheet: any, roundSeed: number, campaign: any?): any
	return {
		folder = W.folder.Name,
		centre = W.centre,
		team = #W.battle.team,
		foes = #W.battle.foes,
		show = sheet,
		seed = roundSeed,
		campaign = campaign,
	}
end

-- The Wheel Duel stage preview (decision 0199, P4; admins only, StationsServer's `wheel_stage`): `team` (its Titan at
-- `titan`) and `foes` (Legion ids, a boss marked) stand in arena `arena` as a battle stands them, from a sheet of
-- numbers and no battle, at the animals' real stats against v5's foes (`WheelShow.setup`). No turn clock runs, and nothing is saved or paid (no
-- campaign, no `on`); it ends with `Rumble.stop` and the idle sweep (`Rumble.beat` holds that off during a round),
-- like a battle. A person's round on it is judged (P6): the stage holds the round's `WheelJudge`, and
-- `Rumble.wheelInput` takes each input of it. `send` takes the "wheel" message: `{ folder, centre, team, foes, show,
-- seed }` (the fighters and the fight a round runs from, and its seed), `{ answer = { seq, applied } }` for each input
-- the judge takes (`applied` is the input as the rules took it: a QTE's hits are the server's), and `{ closed, why }`
-- at its end.
function Rumble.wheel(
	player: Player,
	team: { Owned },
	titan: number?,
	foes: { { id: string, boss: boolean? } },
	arena: number,
	send: (any) -> ()
): (boolean, string?)
	local setup = WheelShow.setup(team, titan, foes) -- (the animals by their real stats, P8; the foes at v5's own health)
	local roundSeed = seed()
	local judge = WheelJudge.new(setup.fighters, setup.fight, roundSeed, clock())
	if judge == nil then
		return false, "judge"
	end
	local sheet = sheetOf(team, setup.fighters, setup.fight.foes, nil, 1)
	local W, why = raise(player, team, titan, arena, send, sheet, judge)
	if W == nil then
		return false, why
	end
	-- (the client plays a mirror of the round from the sheet and the seed, and takes what the judge answers)
	send(standing(W, setup, roundSeed, nil))
	return true, nil
end

-- A judge on a new seed for `lv` (a level resumed or played again is never the same dice), and the seed the client's
-- mirror is made with. `why` when it cannot be made.
local function judgeOf(lv: WheelRun.Level): (WheelJudge.Judge?, number, string?)
	local roundSeed = seed()
	local judge = WheelJudge.new(lv.fighters, lv.fight, roundSeed, clock(), lv.opts)
	if judge == nil then
		return nil, 0, "judge"
	end
	return judge, roundSeed, nil
end

-- The level `run` is at for `team`: the fight and its sizing, and a judge on a new seed for it (`judgeOf`). `why` when
-- it cannot be made. `reels` are the person's saved reel cards, and `assist` their QTE assist setting: the host reads both
-- from the save (P11d, P14b).
local function levelOf(
	run: WheelRun.Run,
	team: { Owned },
	titan: number?,
	reels: { [string]: number }?,
	assist: boolean?
): (WheelRun.Level?, WheelJudge.Judge?, number, string?)
	local lv = WheelRun.level(run, team, titan, reels)
	if lv == nil then
		return nil, nil, 0, "level"
	end
	WheelRun.assisted(lv, assist)
	local judge, roundSeed, why = judgeOf(lv)
	return lv, judge, roundSeed, why
end

-- What the HUD is told of the run at the level now on: the campaign's (P10b) and which kind it is, with a bounty's twist
-- and a climb's floor (P12c).
local function runOf(run: WheelRun.Run, resumed: boolean, c: Campaign): any
	return {
		stage = run.stage,
		level = run.level,
		levels = WheelRun.LEVELS,
		resumed = resumed,
		stars = table.clone(run.stars),
		retry = run.retry == true,
		kind = c.kind,
		twist = if c.bounty then c.bounty.twist else nil,
		floor = if c.kind == "tower" then WheelMode.floor(run) else nil,
	}
end

-- The turn clock (decision 0186's, with `WheelRun.TURN`): a person who leaves the server waiting past it loses the
-- stage, and the run stays as the level began. It reads the judge's own record of when it last asked (`askedAt`), so
-- one chain of timers serves the whole level, and ends with the level or the stage.
local function arm(W: Preview)
	local c = W.campaign
	if c == nil then
		return
	end
	c.turn += 1
	local mine = c.turn
	local function check()
		if wheels[W.player] ~= W or c.turn ~= mine or c.out ~= nil then
			return
		end
		local asked, now = W.judge.askedAt, clock()
		if WheelRun.late(asked, now) then
			Rumble.stop(W.player, "late")
			task.spawn(c.away, W.player)
		else
			task.delay(math.max(WheelRun.TURN - (now - asked), 0) + 0.5, check)
		end
	end
	task.delay(WheelRun.TURN + 0.5, check)
end

-- The Wheel Duel campaign (decision 0199, P10b; StationsServer's `wheel_campaign`): the player's `team` (the Titan at
-- `titan`) walk region `stage` a level at a time, on the stage preview's stage. The run is the one kept for them (an
-- hour, in memory), else level 1; `fresh` starts again. Each level stands its own foes at the campaign's sizing and the
-- animals on the health the run carries; the judge is the level's (a person's inputs are `wheelInput`'s). When a
-- fight is over `step(player, { stage, level, out, kind, bounty, paid })` pays what it earned (the host's, in the save)
-- and what it returns rides the answer as `done.note`; `wheelNext` stands the level after it. The "wheel" message adds
-- `campaign = { stage, level, levels, resumed, stars, retry, kind, twist, floor }` to the preview's (`kind` is "campaign"
-- here; a bounty and a climb are `wheelMode`'s). `reels` is the person's saved reel cards, which each level's fighters
-- wear (P11d): the host reads them from the save, never from the client. Without, the fighters are plain. `assist` is the
-- save's QTE assist (P14b), read the same way when each level is stood.
function Rumble.wheelCampaign(
	player: Player,
	team: { Owned },
	titan: number?,
	stage: number,
	arena: number,
	send: (any) -> (),
	step: Step,
	fresh: boolean?,
	away: (player: Player) -> (),
	reels: { [string]: number }?,
	assist: boolean?
): (boolean, string?)
	local now = os.time()
	for id, old in kept do -- (the stale ones go)
		if WheelRun.kept(old, old.stage, #old.hp, now) == nil then
			kept[id] = nil
		end
	end
	if fresh then
		kept[player.UserId] = nil
	end
	local run, resumed = WheelRun.start(kept[player.UserId], stage, #team, now)
	if run == nil then
		return false, "run"
	end
	local lv, judge, roundSeed, why = levelOf(run, team, titan, reels, assist)
	if lv == nil or judge == nil then
		return false, why
	end
	local sheet = sheetOf(team, lv.fighters, lv.fight.foes, lv.opts.foeHp, run.level)
	local W, no = raise(player, team, titan, arena, send, sheet, judge)
	if W == nil then
		return false, no
	end
	local c: Campaign = {
		kind = "campaign",
		paid = { coins = 0 },
		stage = stage,
		run = run,
		level = lv,
		out = nil,
		step = step,
		away = away,
		turn = 0,
	}
	W.campaign = c
	kept[player.UserId] = WheelRun.keep(run, now)
	arm(W)
	send(standing(W, WheelRun.sheet(lv), roundSeed, runOf(run, resumed, c)))
	return true, nil
end

-- The Wheel's daily bounty or weekly tower (decision 0199, P12; StationsServer's `wheel_bounty` and `wheel_tower`), stood
-- on the stage preview's stage as `wheelCampaign` stands a level. `kind` "bounty" is day `day`'s one fight of the
-- highest region `p` may start, under the day's twist (`WheelMode.bountyLevel`); "tower" is the ten floors of its tower
-- region from the first (`WheelMode.towerRun`), `wheelNext` taking the next floor and a loss ending the climb. Neither
-- reads or writes the run kept for the campaign (`remember` skips them), and `step` is told the kind (and the bounty) with
-- each fight. Refused with `why` when `kind` is neither or the team makes no level.
function Rumble.wheelMode(
	player: Player,
	kind: string,
	p: WheelMode.Profile,
	day: number,
	team: { Owned },
	titan: number?,
	arena: number,
	send: (any) -> (),
	step: Step,
	away: (player: Player) -> ()
): (boolean, string?)
	local lv, bounty, run
	if kind == "bounty" then
		lv, bounty, run = WheelMode.bountyLevel(p, day, team, titan)
	elseif kind == "tower" then
		run = WheelMode.towerRun(p, #team, os.time())
		lv = if run then WheelRun.level(run, team, titan, p.reels) else nil
	else
		return false, "kind"
	end
	if lv == nil or run == nil then
		return false, "level"
	end
	WheelRun.assisted(lv, p.assist) -- (the save's, as `p` is the sanitized save)
	local judge, roundSeed, why = judgeOf(lv)
	if judge == nil then
		return false, why
	end
	local sheet = sheetOf(team, lv.fighters, lv.fight.foes, lv.opts.foeHp, run.level)
	local W, no = raise(player, team, titan, arena, send, sheet, judge)
	if W == nil then
		return false, no
	end
	local c: Campaign = {
		kind = kind,
		bounty = bounty,
		paid = { coins = 0 },
		stage = run.stage,
		run = run,
		level = lv,
		out = nil,
		step = step,
		away = away,
		turn = 0,
	}
	W.campaign = c
	arm(W)
	send(standing(W, WheelRun.sheet(lv), roundSeed, runOf(run, false, c)))
	return true, nil
end

-- The Wheel's lesson (decision 0199, P13c; StationsServer's `introWheel`): the Professor's `team` (the Titan at `titan`) fight
-- the intro's scripted lesson (`WheelLesson`) on the stage as a level is stood, a fight nobody on the team can lose, with no
-- round cap. It reads and writes no run (`remember` skips it, so the campaign's kept run is left alone) and has no next level
-- (`wheelNext` refuses it "over"); `step` is told kind "lesson" when it is won, which is where the intro's win is saved. The
-- "wheel" message's `campaign` has `kind = "lesson"`. Refused with `why` when no judge or run can be made or no stage stands.
-- `assist` is the save's QTE assist (P14b).
function Rumble.wheelLesson(
	player: Player,
	team: { Owned },
	titan: number?,
	arena: number,
	send: (any) -> (),
	step: Step,
	away: (player: Player) -> (),
	assist: boolean?
): (boolean, string?)
	local lv = WheelRun.assisted(WheelLesson.level(team, titan), assist)
	local judge, roundSeed, why = judgeOf(lv)
	if judge == nil then
		return false, why
	end
	local run = WheelRun.new(lv.stage, #team, os.time())
	if run == nil then
		return false, "run"
	end
	local sheet = sheetOf(team, lv.fighters, lv.fight.foes, lv.opts.foeHp, run.level)
	local W, no = raise(player, team, titan, arena, send, sheet, judge)
	if W == nil then
		return false, no
	end
	local c: Campaign = {
		kind = "lesson",
		paid = { coins = 0 },
		stage = lv.stage,
		run = run,
		level = lv,
		out = nil,
		step = step,
		away = away,
		turn = 0,
	}
	W.campaign = c
	arm(W)
	send(standing(W, WheelRun.sheet(lv), roundSeed, runOf(run, false, c)))
	return true, nil
end

-- Whether `player` is on a level of the Wheel campaign itself (not a bounty or a climb) that is not over: starting
-- anything else would back out of it and drop the run kept for it.
function Rumble.wheelBusy(player: Player): boolean
	local W = wheels[player]
	local c = if W then W.campaign else nil
	return c ~= nil and c.kind == "campaign" and c.out == nil
end

-- The level after the one just fought, on the same stage: the run goes on (a won level's next, the boss's retry), or
-- a lost or cleared region starts again at level 1 (`reels`: the save's reel cards as they are now, so the cards a boss
-- just paid are worn at once). A climb goes on to its next floor and is refused ("over") once it has
-- ended, and so is a bounty, which is one fight (P12c). Refused while a level is on.
function Rumble.wheelNext(player: Player, reels: { [string]: number }?, assist: boolean?): (boolean, string?)
	local W = wheels[player]
	local c = if W then W.campaign else nil
	if W == nil or c == nil then
		return false, "none"
	elseif c.out == nil then
		return false, "phase"
	end
	local now = os.time()
	-- (a bounty is one fight, and a climb ends with a loss or its top floor: neither starts again. Pressing NEXT is not
	-- resuming: `resumed` is for wheelCampaign's pick-up)
	local run, over = WheelMode.nextRun(c.kind, c.stage, #W.owned, c.out, now)
	if run == nil then
		return false, over
	end
	local lv, judge, roundSeed, why = levelOf(run, W.owned, W.titan, reels, assist)
	if lv == nil or judge == nil then
		return false, why
	end
	c.run, c.level, c.out = run, lv, nil
	W.judge, W.battle = judge, sheetOf(W.owned, lv.fighters, lv.fight.foes, lv.opts.foeHp, run.level)
	W.at = os.clock()
	remember(player, c, run, now)
	standTeam(W)
	standFoes(W)
	named(W)
	arm(W)
	W.send(standing(W, WheelRun.sheet(lv), roundSeed, runOf(run, false, c)))
	return true, nil
end

-- `player` backs out of the campaign level now on (LEAVE, another battle, a wave fight): the run is dropped, and what
-- its won levels banked stays. Between two levels (or after a loss) the run is as `finish` left it: kept for the boss's
-- retry or the next level, gone otherwise.
function Rumble.wheelOut(player: Player)
	local W = wheels[player]
	local c = if W then W.campaign else nil
	if c and c.out == nil then
		remember(player, c, nil, 0)
	end
end

-- The input a person's screens send for the round on their stage preview (decision 0199, P6): `seq` is its count and
-- (`kind`, `number`, `text`) is `WheelJudge.encode`'s wire. Taken, the judge's answer goes out on the "wheel" message
-- with its `seq`, and the preview counts as busy. Refused, the reason comes back and the run is as it was. On a
-- campaign level, the input that ends the fight (the rules' own end, or the round past `WheelRun.ROUND_CAP`) also
-- settles it: `WheelRun.finish` moves the run on, the host's `step` pays, and the answer carries `done = { kind,
-- level, stars, list, note, next }`.
function Rumble.wheelInput(player: Player, seq: number, kind: string, number: number, text: string): (boolean, string?)
	local W = wheels[player]
	if W == nil then
		return false, "none"
	end
	local input = WheelJudge.decode(kind, number, text)
	if input == nil then
		return false, "bad"
	end
	local ok, why, applied = WheelJudge.input(W.judge, seq, input, clock())
	if not ok then
		return false, why
	end
	W.at = os.clock()
	local answer: any = { seq = seq, applied = applied }
	local c = W.campaign
	if c and c.out == nil then
		local rules = W.judge.run
		-- (the lesson has no round cap and cannot be lost: only its win ends it)
		local verdict = if c.kind == "lesson" then WheelLesson.verdict(rules) else WheelRun.verdict(rules)
		if verdict then
			W.judge.over = true -- (a fight past the round cap is lost: nothing more is taken from it)
			local now = os.time()
			local out =
				WheelMode.outcome(c.kind, c.run, verdict, rules.stats, WheelRun.shares(rules), now) :: WheelRun.Outcome
			c.out = out
			local upNext = out.run
			remember(player, c, upNext, now)
			local fine, note = pcall(
				c.step,
				player,
				{ stage = c.stage, level = c.run.level, out = out, kind = c.kind, bounty = c.bounty, paid = c.paid }
			)
			if not fine then
				warn(`[Rumble] the campaign's owner failed after a fight: {tostring(note)}`)
				note = nil
			end
			answer.done = {
				kind = out.kind,
				level = c.run.level,
				stars = out.stars,
				list = out.list,
				note = note,
				next = if upNext then upNext.level else nil,
			}
		end
	end
	W.send({ answer = answer })
	return true, nil
end

-- A stage preview's round is under way: the idle sweep must not end it (the client reports every minute or so).
-- `begun` is the report a person's round makes as it starts, which the client waits to have answered before anything
-- of the round plays: the reels' clock starts then (not when the stage stood, which may be minutes before the person
-- pressed PLAY), if no input of it has been taken yet. So a stop's time never counts from before the client heard it.
function Rumble.beat(player: Player, begun: boolean?): boolean
	local W = wheels[player]
	if W == nil then
		return false
	end
	W.at = os.clock()
	if begun and W.judge.seq == 0 then
		W.judge.askedAt = clock()
	end
	return true
end

-- `player`'s live battle, if any (the campaign's owner reads its phase, stage and stars).
function Rumble.battle(player: Player): Battle?
	local L = lives[player]
	return if L then L.battle else nil
end

-- Where `player`'s character stands for their battle, if they are in one: off to the camera's side, out of the
-- FOV-48 home shot on 16:9, 21:9 and a phone. A character reset in a battle is put back here (StationsServer).
function Rumble.spot(player: Player): CFrame?
	local L: Stage? = lives[player] or wheels[player]
	return if L then L.centre * CFrame.new(0, 4, 135) else nil
end

-- os.clock() of the last move `player`'s battle accepted (a turn, a dodge, a pick, or its start), if they are in
-- one: StationsServer ends a battle left idle (ArenaRules.idle).
function Rumble.at(player: Player): number?
	local L: Stage? = lives[player] or wheels[player]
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

-- The player's turn begins: their plan, checked in full (RumbleRules.check), opens the press phase on the server's
-- clock. One plan a turn: a second while the presses run is refused, or a plan could be pressed again for better
-- grades.
function Rumble.turn(player: Player, plan: RumbleRules.Plan): (boolean, string?)
	local L, why = liveOf(player)
	if L == nil then
		return false, why
	elseif L.press then
		return false, "pressing"
	end
	local b = L.battle
	local cost, no = RumbleRules.check(b, plan)
	if cost == nil then
		return false, no
	end
	L.at, L.ends, L.late = os.clock(), nil, nil
	L.press = {
		J = RumbleRules.judging(RumbleRules.rings(RumbleRules.presses(b, plan)), clock(), b.scripted ~= nil),
		plan = plan,
		got = 0,
		told = 0,
	}
	return true, nil
end

-- Tell the HUD each ring's grade as the server judged it, once: it shows its own at once and this one if it differs.
local function tell(L: Live, P: Phase)
	local judged = {}
	for n = P.told + 1, P.J.done do
		if n == P.J.at then -- (a lesson's ring open again: told when it closes)
			break
		end
		if P.J.grades[n] then
			table.insert(judged, { n, P.J.grades[n] })
		end
		P.told = n
	end
	if #judged > 0 then
		L.send({ judged = judged })
	end
end

-- One message of the press channel (StationsServer's Press event; nothing in it is trusted): ring `n` opened
-- ("open"), a key went down in it ("press" or a direction), or it ran out on the client ("end"), at `claim` on the
-- shared clock. The time is believed only as far back from now as the player's measured delay allows
-- (RumbleRules.believed), and the rules drop whatever does not fit the phase.
function Rumble.press(player: Player, n: any, key: any, claim: any)
	local L = lives[player]
	local P = if L and not L.busy then L.press else nil
	if L == nil or P == nil then
		return
	end
	P.got += 1
	if type(n) ~= "number" or type(key) ~= "string" or type(claim) ~= "number" then
		return
	end
	local at = RumbleRules.believed(claim, clock(), player:GetNetworkPing())
	if key == "open" then
		if RumbleRules.open(P.J, n, at) then
			P.told = math.min(P.told, n - 1) -- (a lesson's ring come round again is judged again)
		end
	else
		RumbleRules.input(P.J, n, key, at) -- ("end" is no key: it only lets the server's clock close the ring)
	end
	tell(L, P)
end

-- The press phase is over: the client has sent `sent` messages on the press channel. Refused "early" until they
-- have all come (a request may overtake an event) and until the server's clock says every ring has run
-- (RumbleRules.finish: a turn cannot be answered sooner than its presses take). Then the turn or the dodges resolve
-- with the server's grades and play out.
function Rumble.done(player: Player, sent: number): (boolean, string?)
	local L, why = liveOf(player)
	if L == nil then
		return false, why
	end
	local P = L.press
	if P == nil then
		return false, "phase"
	elseif P.got < sent then
		return false, "early"
	end
	local out, no = RumbleRules.finish(P.J, clock())
	if out == nil then
		return false, no
	end
	tell(L, P)
	L.press = nil
	local b = L.battle
	b.seed = seed()
	local events
	if P.plan then
		events, no = RumbleRules.resolve(b, P.plan, out)
	else
		events, no = RumbleRules.dodge(b, out.p)
	end
	if events == nil then -- (cannot be: the plan was checked as the phase opened and nothing has changed since)
		return false, no
	end
	if not L.late then
		L.at = os.clock()
	end
	L.note = noted(L, player)
	task.spawn(play, L, events)
	return true, nil
end

-- Cards picked after a won level (RumbleRules.pick): the next level's foes walk on.
function Rumble.pick(player: Player, ids: { number }, boon: string?): (boolean, string?)
	local L, why = liveOf(player)
	if L == nil then
		return false, why
	end
	if L.battle.phase == "pick" then -- (a new seed for the next level's waves and targets)
		L.battle.seed = seed()
	end
	local ok, no = RumbleRules.pick(L.battle, ids, boon)
	if not ok then
		return false, no
	end
	L.at = os.clock()
	L.note = nil
	standFoes(L)
	wind(L)
	message(L, nil)
	return true, nil
end

-- The stage again from its first level, after a loss or the last level (RumbleRules.restart).
function Rumble.again(player: Player): (boolean, string?)
	local L, why = liveOf(player)
	if L == nil then
		return false, why
	end
	L.battle.seed = seed()
	local ok, no = RumbleRules.restart(L.battle)
	if not ok then
		return false, no
	end
	L.at, L.press, L.turn, L.late = os.clock(), nil, nil, nil
	standTeam(L)
	standFoes(L)
	wind(L)
	message(L, nil)
	return true, nil
end

-- x2 (2) or the rest of this turn at once (3) while a turn plays out, or back to x1 (1). It shortens only the show:
-- the presses and the dodges are judged on the server's clock at their own speed whatever this is (QA sweep, SRV-2).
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
	local L: Stage? = lives[player] or wheels[player]
	if L == nil then
		return
	end
	lives[player], wheels[player] = nil, nil
	L.token = -1
	L.folder:Destroy()
	if player.Parent then
		player:SetAttribute("Rumble", nil)
		L.send({ closed = true, why = why })
	end
end

return Rumble
