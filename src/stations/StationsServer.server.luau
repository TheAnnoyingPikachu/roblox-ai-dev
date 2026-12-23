--!strict
-- Animal Stations server entry: builds the world, gives each player a home ranch (lowest free of
-- World.RANCHES, owners spawn at its gate), teleports players between their ranch and the hub,
-- loads saves (kit Saves), shows each ranch as its owner has built it and the eggs in its hatchery
-- (Ranch.luau), and routes every request (kit Router): buying eggs, starting one hatching and
-- opening it, ranch upgrades, the team and training. The client only names an action; prices, hatches and timings are decided here.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Areas = require(script.Parent:WaitForChild("Areas"))
local Creatures = require(script.Parent:WaitForChild("Creatures"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))
local Ranch = require(script.Parent:WaitForChild("Ranch"))
local World = require(script.Parent:WaitForChild("World"))
local LobbyRules = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("LobbyRules"))
local Follower = require(script.Parent:WaitForChild("Follower"))
local Rumble = require(script.Parent:WaitForChild("Rumble"))

local LiveConfig = require(script.Parent:WaitForChild("LiveConfig"))
LiveConfig.start() -- live tuning (decision 0131), before anything pays
local Badges = require(script.Parent:WaitForChild("Badges"))
local Codes = require(script.Parent:WaitForChild("Codes"))
local Notify = require(script.Parent:WaitForChild("Notify"))
World.build()
local BestBoard = require(script.Parent:WaitForChild("BestBoard"))
BestBoard.start() -- the hub's top-100 board (decision 0129)
local TowerBoard = require(script.Parent:WaitForChild("TowerBoard"))
TowerBoard.start() -- the weekly tower's top floors (decision 0179)
Creatures.publishPortraits()

-- What stands on each ranch follows its owner's upgrades (a free ranch shows a new one).
local shown: { [number]: string } = {}
local held: { [number]: string } = {} -- what stands in each ranch's nests and trays (`showEggs`)
local function show(i: number, upgrades: { [string]: number })
	local ids = {}
	for id in upgrades do
		table.insert(ids, id)
	end
	table.sort(ids)
	local key = ""
	for _, id in ids do
		key ..= `{id}{upgrades[id]},`
	end
	if shown[i] ~= key then
		shown[i] = key
		Ranch.render(i, upgrades)
		-- a new build has its nests and trays in new places: the eggs are stood again, or a ready egg stays at the
		-- old spot, under or inside the new Hatchery
		held[i] = nil
	end
end
for i = 1, World.RANCHES do
	show(i, {})
end
-- and the eggs waiting in its hatchery
local syncHerd: (i: number, animals: { any }, grounds: number, titan: number?, team: { number }) -> ()
-- New animals a hatch scene has not shown yet, by ranch: not stood in the pen until it has ("seen"), so the pen
-- never gives an animal away (decision 0173). HOLD_MAX seconds covers a scene that never says.
local unseen: { [number]: { [number]: boolean } } = {}
local HOLD_MAX = 30
-- `eggs`: the profile's list, each hatching one with `due`, when it can be opened (the Brooder shortens it)
-- Which nest each hatching egg sits in, in the order of the hatching eggs: an egg keeps its nest until it is
-- opened, so the others never move into a nest whose egg is still cracking (SHANNON, 2026-11-25). Display only.
local nestsOf: { [number]: { number } } = {}
local function nestList(i: number, hatching: number): { number }
	local list = nestsOf[i] or {}
	nestsOf[i] = list
	while #list > hatching do -- fewer than before without an opening (a rejoin, a reset): the last ones go
		table.remove(list)
	end
	while #list < hatching do -- a new egg started: the lowest free nest
		local n = 1
		while table.find(list, n) do
			n += 1
		end
		table.insert(list, n)
	end
	return list
end
local function showEggs(i: number, eggs: { { egg: string, since: number?, due: number? } })
	local key, hatching = "", 0
	for _, e in eggs do
		key ..= e.egg .. (if e.since then `+{e.due},` else ",")
		hatching += if e.since then 1 else 0
	end
	local places = nestList(i, hatching)
	key ..= table.concat(places, ".")
	if held[i] ~= key then
		held[i] = key
		Ranch.eggs(i, eggs, places)
	end
end

-- Max Players is a place setting a place file cannot carry: set it to 9 when publishing (a ranch and an arena each:
-- World.RANCHES, LobbyRules.PLAYERS). Set higher, a player with no ranch is sent away as they join (`join`).
if Players.MaxPlayers > World.RANCHES then
	warn(`[StationsServer] Max Players {Players.MaxPlayers} is above the {World.RANCHES} ranches`)
end

local owners: { [number]: Player } = {}

-- The admin menu (decision 0038) is for the game's owner, and for anyone running it in Studio.
-- The admin menu is SHANNON's only, in every server and in Studio (decision 0084): not the experience's
-- owner, which would be a group if it is ever published under one.
local ADMINS: { [number]: boolean } = { [96807256] = true }
local function isAdmin(player: Player): boolean
	return ADMINS[player.UserId] == true
end

-- What Roblox's rules allow each player, by their country and age (QA sweep, REL-8): asked as they load and kept for
-- the session. "Could not ask" is "not allowed": with no answer a player may not trade (`mayTrade`, both sides of an
-- invite). Nothing sold for Robux is random (decision 0181); ask here before that changes.
local policies: { [Player]: any } = {}
local function askPolicy(player: Player)
	for _ = 1, 3 do
		local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
		if player.Parent == nil then
			return
		elseif ok and type(info) == "table" then
			policies[player] = info
			return
		end
		warn(`[Policy] could not ask: {info}`)
		task.wait(5)
	end
end
local function mayTrade(player: Player): boolean
	local info = policies[player]
	return info ~= nil and info.IsPaidItemTradingAllowed == true
end

local function ranchOf(player: Player): number?
	for i, p in owners do
		if p == player then
			return i
		end
	end
	return nil
end

-- Move `player`'s character to `to`, near or far: the place streams, so what is round it is loaded first. That
-- waits, and the character may be reset or gone when it returns (QA sweep, WLD-13: an error, or the new character
-- moved in a race with its own spawn): only the character that was there before the wait is moved. False if not.
local function moveTo(player: Player, to: CFrame): boolean
	local character = player.Character
	pcall(player.RequestStreamAroundAsync, player, to.Position)
	if character == nil or character ~= player.Character then
		return false
	end
	character:PivotTo(to)
	return true
end

local function toRanch(player: Player)
	local i = ranchOf(player)
	if i then
		World.land(i) -- its land is written when its first owner arrives: wait for it
		moveTo(player, World.ranchSpawn(i))
	end
end

-- False when the server has no ranch left for `player`: they are being sent away, and nothing more is done for them.
local function join(player: Player): boolean
	player:SetAttribute("Admin", isAdmin(player))
	-- the best wave and the player level in Roblox's player list (decisions 0128, 0132); set from the save in onChanged
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Best battle", "Level" } do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = stats
	end
	stats.Parent = player
	-- a ranch of their own (LobbyRules, decision 0151)
	local taken = {}
	for i in owners do
		taken[i] = true
	end
	local slot = LobbyRules.place(taken)
	if slot == nil then
		-- No free ranch (only when Max Players is above World.RANCHES): with no ranch there are no nests, no herd and
		-- no training, so the player is told and sent on (QA sweep, WLD-11). Nothing of theirs is loaded.
		-- shortcut: a kick, and Roblox may offer this same server again while Max Players is above 9, set Max
		-- Players to 9 in Game Settings (then this never runs)
		player:Kick("This server is full. Please join again to play in another.")
		return false
	end
	owners[slot] = player
	player:SetAttribute("Ranch", slot)
	player:SetAttribute("RanchAt", World.ranchFrame(slot).Position) -- the intro's tour points its camera from here
	World.setRanchOwner(slot, player)
	task.spawn(World.land, slot) -- start on its land straight away (it yields as it writes)
	local function spawned(character: Model)
		character:WaitForChild("HumanoidRootPart")
		task.wait() -- the SpawnLocation places the character after CharacterAdded; move it after that
		-- a character reset in a Rumble battle goes back on the battle's spot, where its arena streams in, not to the
		-- ranch thousands of studs away (QA sweep, RUM-14)
		local spot = Rumble.spot(player)
		if spot then
			moveTo(player, spot)
		else
			toRanch(player)
		end
		player:SetAttribute("AtRanch", true) -- the loading cover lifts (LoadCover; QA sweep, PLAY-4)
	end
	player.CharacterAdded:Connect(spawned)
	if player.Character then
		task.spawn(spawned, player.Character)
	end
	return true
end

-- Saves, eggs, team and training (decision 0025) ---------------------------------------------------

local RS = game:GetService("ReplicatedStorage")
local Shared, Kit, KitRoblox = RS:WaitForChild("Shared"), RS:WaitForChild("Kit"), RS:WaitForChild("KitRoblox")
local Format = require(Kit:WaitForChild("Format"))
local Payload = require(Kit:WaitForChild("Payload"))
local Router = require(Kit:WaitForChild("Router"))
local RateLimit = require(Kit:WaitForChild("RateLimit"))
local Remotes = require(KitRoblox:WaitForChild("Remotes"))
local Saves = require(KitRoblox:WaitForChild("Saves"))
local BattleRules = require(Shared:WaitForChild("BattleRules"))
local LevelRules = require(Shared:WaitForChild("LevelRules"))
local Rng = require(Shared:WaitForChild("Rng"))
local StationConfig = require(Shared:WaitForChild("StationConfig"))
local StationGoals = require(Shared:WaitForChild("StationGoals"))
local StationIntro = require(Shared:WaitForChild("StationIntro"))
local StationNotices = require(Shared:WaitForChild("StationNotices"))
local StationProgress = require(Shared:WaitForChild("StationProgress"))
local StationTrade = require(Shared:WaitForChild("StationTrade"))
local StationRules = require(Shared:WaitForChild("StationRules"))
local StationRewards = require(Shared:WaitForChild("StationRewards"))
local FishingRules = require(Shared:WaitForChild("FishingRules"))
local TrainGames = require(Shared:WaitForChild("TrainGames"))
local BroodGames = require(Shared:WaitForChild("BroodGames"))
local DigRules = require(Shared:WaitForChild("DigRules"))
local WaveRuns = require(Shared:WaitForChild("WaveRuns"))
local BreachRules = require(Shared:WaitForChild("BreachRules"))
local ArenaRules = require(Shared:WaitForChild("ArenaRules"))
local WheelJudge = require(Shared:WaitForChild("WheelJudge"))
local WheelPay = require(Shared:WaitForChild("WheelPay"))
local ReelCards = require(Shared:WaitForChild("ReelCards"))

local rng = Rng.seed(os.time(), Random.new():NextInteger(1, 2 ^ 30))
local saves

-- A profile's eggs as Ranch.eggs shows them: each hatching one with the time it can be opened.
local function eggsOf(p: StationProgress.Profile): { { egg: string, since: number?, due: number? } }
	local out = {}
	for k, e in p.eggs do
		local egg = StationConfig.egg(e.egg)
		out[k] = {
			egg = e.egg,
			since = e.since,
			due = if e.since and egg then StationProgress.dueAt(p, e) else nil,
		}
	end
	return out
end

-- The Titan that stands in its den: the profile's, once the Titan's Den is built.
local function denTitan(p: StationProgress.Profile): number?
	return if (p.upgrades.den or 0) > 0 then p.titan else nil
end
-- Ranch `i`'s herd again from its owner's save.
local function resyncHerd(i: number)
	local owner = owners[i]
	local p = owner and saves.get(owner)
	if p then
		syncHerd(i, p.animals, p.upgrades.grounds or 0, denTitan(p), p.team)
	end
end
local remotes: Remotes.Handle
-- The save goes to its player at most once a frame, however many changes the frame made (QA sweep, SRV-14):
-- onChanged marks it due and `sendProfile` sends it, at the frame's end or sooner: just before the next message to
-- that player and before a request's answer, so the client never reads either against an older save than before.
local profileDue: { [Player]: boolean } = {}
-- when each player came to the tutorial step they are at (StationIntro.PASS_AFTER counts from it)
local stepAt: { [Player]: { tour: number, at: number } } = {}
local sendProfile: (player: Player) -> ()

local function ids(list: { { id: string } }): { string }
	local out = {}
	for _, x in list do
		table.insert(out, x.id)
	end
	return out
end

-- Every accepted change goes through here; the client sees the new profile via onChanged.
local function apply(
	player: Player,
	change: (StationProgress.Profile) -> (StationProgress.Profile, boolean, string?)
): (boolean, string?)
	local p = saves.get(player)
	if p == nil then
		return false, "loading"
	end
	local _, ok, code = change(StationProgress.sanitize(p, os.time())) -- dry run on a copy for the code
	if not ok then
		return false, code
	end
	saves.apply(player, function(q)
		return (StationIntro.settle((change(q))))
	end)
	return true, nil
end

-- The planners and the daily wheel (decision 0094). What a reward gives is worked out on a copy of the
-- save with today counted; the animals inside won eggs (and a jackpot's mythic) are rolled here, then the
-- save is changed with them, so a change that runs twice gives the same.
local function today(player: Player): StationProgress.Profile?
	local p = saves.get(player)
	if p == nil then
		return nil
	end
	return StationRewards.visit(StationProgress.sanitize(p, os.time()), os.time())
end

local function rollEggs(items: StationRewards.Items): { StationRules.Owned }
	local animals = {}
	for _, id in items.eggs do
		local a
		a, rng = StationRules.hatch(id, rng)
		table.insert(animals, a :: StationRules.Owned)
	end
	return animals
end

-- Goals (decision 0115): whatever goal the save now shows as reached is paid, one after another, each
-- with a note to the player. Called after every change of a save (onChanged).
local payingGoals: { [Player]: boolean } = {}
local function payGoals(player: Player)
	if payingGoals[player] then
		return
	end
	payingGoals[player] = true
	for _ = 1, #StationGoals.LIST + #StationGoals.LEVELS do
		local p = saves.get(player)
		local q = if p then StationProgress.sanitize(p, os.time()) else nil
		local goal = if q then StationGoals.due(q) or StationGoals.levelDue(q) else nil
		if q == nil or goal == nil then
			break
		end
		local items = StationGoals.items(q, goal)
		local animals, now = rollEggs(items), os.time()
		Analytics.because(player, "goal")
		local ok = apply(player, function(r)
			return StationGoals.finish(r, goal.id, items, animals, now)
		end)
		if not ok then
			break
		end
		remotes.fx(player, "goal", { text = goal.text, items = items })
	end
	payingGoals[player] = nil
end

local function rewardWeek(player: Player): (boolean, string?)
	local p = today(player)
	if p == nil then
		return false, "loading"
	end
	local spec, code = StationRewards.nextWeek(p)
	if spec == nil then
		return false, code
	end
	local items = StationRewards.resolve(p, spec)
	local animals, now = rollEggs(items), os.time()
	local ok, why = apply(player, function(q)
		StationRewards.visit(q, now)
		return StationRewards.claimWeek(q, items, animals, now)
	end)
	if ok then
		remotes.fx(player, "reward", { items = items })
	end
	return ok, why
end

-- A reward given by one of StationRewards' claim rules (decision 0178): what `spec` is for `p`, the eggs' animals
-- rolled here, then `rule` changes the save and the player is shown what came.
local function claimReward(
	player: Player,
	p: StationProgress.Profile,
	spec: StationRewards.Spec,
	rule: (
		StationProgress.Profile,
		StationRewards.Items,
		{ StationRules.Owned },
		number
	) -> (any, boolean, string?)
): (boolean, string?)
	local items = StationRewards.resolve(p, spec)
	local animals, now = rollEggs(items), os.time()
	local ok, why = apply(player, function(q)
		StationRewards.visit(q, now)
		return rule(q, items, animals, now)
	end)
	if ok then
		remotes.fx(player, "reward", { items = items })
	end
	return ok, why
end

-- Give `player` the beta reward once (StationConfig.BETA_GIFT) when a month's gifts are all claimed, and show
-- it (decision 0155). Asked after each month claim and at load, which heals a claim whose gift was lost.
local function betaGift(player: Player)
	local p = saves.get(player)
	if StationConfig.BETA_GIFT == nil or p == nil or p.beta or not saves.isOnline(player) then
		return
	end
	if not StationRewards.monthDone(p) then
		return
	end
	local given: any = nil
	saves.apply(player, function(q)
		local r, _, _, animal = StationRewards.betaGift(q, nil)
		given = given or animal
		return r
	end)
	if given then
		remotes.fx(player, "granted", { animal = given, why = "beta" })
	end
end

local function rewardMonth(player: Player, d: number): (boolean, string?)
	local p = today(player)
	if p == nil then
		return false, "loading"
	end
	local can, code = StationRewards.canMonth(p, d)
	if not can then
		return false, code
	end
	local items = StationRewards.resolve(p, StationRewards.MONTH[d])
	local animals, now = rollEggs(items), os.time()
	local ok, why = apply(player, function(q)
		StationRewards.visit(q, now)
		return StationRewards.claimMonth(q, d, items, animals, now)
	end)
	if ok then
		remotes.fx(player, "reward", { items = items })
		betaGift(player)
	end
	return ok, why
end

-- The Fishing Hole (decision 0159). A cast takes a bait and rolls what is on the line; the client hooks the bite and
-- reels it in on its reel bar, then asks to land it. The server cannot see the reel: it lands a catch no sooner than a
-- perfect reel could (`minReel`) and no later than MAX_REEL after its bite, and bait is what limits the catches.
local casts: { [Player]: { k: number, tier: number, at: number, bite: number } } = {}
local FISH_REACH = 14 -- how near the end of the jetty a player must stand to cast

local function castLine(player: Player): (boolean, string?)
	local i = ranchOf(player)
	local spot = if i then Ranch.fishSpot(i) else nil
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if spot == nil or root == nil or (root.Position - spot.Position).Magnitude > FISH_REACH then
		return false, "fish_far"
	end
	local now = os.time()
	local ok, code = apply(player, function(q)
		return FishingRules.cast(q, now)
	end)
	local p = saves.get(player)
	if not ok or p == nil then
		return false, code
	end
	local power = FishingRules.power(StationProgress.sanitize(p, now))
	local roll, wait
	roll, rng = Rng.int(rng, 0, 999999)
	wait, rng = Rng.int(rng, FishingRules.BITE_MIN * 10, FishingRules.BITE_MAX * 10)
	local k = FishingRules.roll(power, roll / 1e6)
	local tier = FishingRules.CATCHES[k].tier
	casts[player] = { k = k, tier = tier, at = os.clock(), bite = wait / 10 }
	remotes.fx(player, "fish", { bite = wait / 10, tier = tier, power = power })
	return true, nil
end

local function landCatch(player: Player): (boolean, string?)
	local c = casts[player]
	if c == nil then
		return false, "fish_none"
	end
	casts[player] = nil
	local since = os.clock() - c.at - c.bite -- the client's bite came later than this (the trip), never sooner
	if since < FishingRules.minReel(c.tier) - 0.5 then
		return false, "fish_early"
	elseif since > FishingRules.MAX_REEL then
		return false, "fish_gone"
	end
	local p = saves.get(player)
	if p == nil then
		return false, "loading"
	end
	local now = os.time()
	local items = FishingRules.items(StationProgress.sanitize(p, now), c.k)
	local animals = rollEggs(items)
	local ok, why = apply(player, function(q)
		return StationRewards.grant(q, items, animals, nil, now)
	end)
	if ok then
		remotes.fx(player, "fish", { caught = c.k, items = items })
	end
	return ok, why
end

-- The training grounds' games and the Fossil Dig (decision 0180). A training game is played on the client from the
-- seed sent here; the client sends back what it pressed and the run is replayed (TrainGames.replay), so no score is
-- taken from a client. A dig is held here and the screen is told only what `DigRules.view` gives. Each bone is paid
-- as it comes up, so leaving loses nothing.
local playing: { [Player]: { station: string, seed: number, at: number } } = {}
local digging: { [Player]: DigRules.Dig } = {}

local function playStart(player: Player, station: string): (boolean, string?)
	local p = saves.get(player)
	if p == nil then
		return false, "loading"
	end
	-- (a run worth nothing changes nothing: this only asks whether an animal trains there)
	local _, can, code = StationProgress.play(StationProgress.sanitize(p, os.time()), station, 0, os.time())
	if not can then
		return false, code
	end
	local seed
	seed, rng = Rng.int(rng, 1, 2 ^ 31 - 1)
	playing[player] = { station = station, seed = seed, at = os.clock() }
	remotes.fx(player, "play", { station = station, seed = seed })
	return true, nil
end

local function playEnd(player: Player, sent: string): (boolean, string?)
	local run = playing[player]
	if run == nil then
		return false, "play_none"
	end
	playing[player] = nil
	local game = TrainGames.replay(run.station, run.seed, sent)
	-- a run cannot end sooner than its own clock, or than the least its game takes
	if game == nil or os.clock() - run.at < math.max(game.endedAt, TrainGames.GAMES[run.station].min) - 1 then
		return false, "play_bad"
	end
	local score = TrainGames.score(game)
	local grade = TrainGames.grade(score)
	local now, cut = os.time(), 0
	local ok, why = apply(player, function(q)
		local r, done, code, taken = StationProgress.play(q, run.station, grade.cut, now)
		cut = taken
		return r, done, code
	end)
	if ok then
		local p = saves.get(player)
		local last = if p then p.played[run.station] else nil
		remotes.fx(player, "play", {
			station = run.station,
			score = score,
			cut = cut,
			earned = grade.cut,
			next = if last then math.max(0, last + StationProgress.PLAY_EVERY - now) else 0,
		})
	end
	return ok, why
end

-- Turn the Egg (decision 0202): the same shape as a training game. `brood_start` checks the egg may be turned now and
-- stands near its nest, and answers with the course's seed; `brood_end` replays what was pressed (BroodGames.replay),
-- refuses a run that ended before its own clock could, and takes the grade's share off the egg's hatch time.
local broodRuns: { [Player]: { k: number, seed: number, at: number } } = {}
local BROOD_REACH = 24 -- how near its nest a player must stand to turn an egg

local function nearNest(player: Player, k: number): boolean
	local i = ranchOf(player)
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if i == nil or root == nil then
		return false
	end
	for _, pr in CollectionService:GetTagged("Egg") do
		local shell = pr.Parent
		if pr:GetAttribute("Ranch") == i and pr:GetAttribute("Index") == k and shell and shell:IsA("BasePart") then
			return (root.Position - shell.Position).Magnitude <= BROOD_REACH
		end
	end
	return false
end

local function broodStart(player: Player, k: number): (boolean, string?)
	local p = saves.get(player)
	if p == nil then
		return false, "loading"
	end
	local now = os.time()
	-- (a run worth nothing changes nothing: this only asks whether the egg may be turned)
	local _, can, code = StationProgress.brood(StationProgress.sanitize(p, now), k, 0, now)
	if not can then
		return false, code
	elseif not nearNest(player, k) then
		return false, "brood_far"
	end
	local seed
	seed, rng = Rng.int(rng, 1, 2 ^ 31 - 1)
	broodRuns[player] = { k = k, seed = seed, at = os.clock() }
	remotes.fx(player, "brood", { k = k, seed = seed })
	return true, nil
end

local function broodEnd(player: Player, sent: string): (boolean, string?)
	local run = broodRuns[player]
	if run == nil then
		return false, "brood_none"
	end
	broodRuns[player] = nil
	local game = BroodGames.replay(run.seed, sent)
	-- a run cannot end sooner than its own course takes
	if game == nil or os.clock() - run.at < game.endedAt - 1 then
		return false, "brood_bad"
	end
	local score = BroodGames.score(game)
	local grade = BroodGames.grade(score)
	local now, took = os.time(), 0
	local ok, why = apply(player, function(q)
		local r, done, code, share = StationProgress.brood(q, run.k, grade.warm, now)
		took = share
		return r, done, code
	end)
	if ok then
		local p = saves.get(player)
		local e = if p then p.eggs[run.k] else nil
		remotes.fx(player, "brood", {
			k = run.k,
			score = score,
			warm = took,
			earned = grade.warm,
			due = if p and e then StationProgress.dueAt(p, e) else nil,
			next = now + StationProgress.BROOD_EVERY,
		})
	end
	return ok, why
end

local function digsLeft(p: StationProgress.Profile, day: number): number
	return math.max(0, DigRules.PER_DAY - (if p.dug.day == day then p.dug.n else 0))
end

local function sendDig(player: Player, coins: number, samples: number, egg: boolean?)
	local d, p = digging[player], saves.get(player)
	if d == nil or p == nil then
		return
	end
	local now = StationProgress.sanitize(p, os.time())
	local day = StationRewards.day(os.time())
	remotes.fx(player, "dig", {
		view = DigRules.view(d),
		left = digsLeft(now, day), -- digs that still pay coins today
		eggs = StationProgress.dugEggs(now, day),
		egg = egg,
		coins = coins,
		samples = samples,
	})
end

-- Digging is done at the camp: a request from far off is refused.
local DIG_REACH = 60
local function atDig(player: Player): boolean
	local i = ranchOf(player)
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	return i ~= nil and root ~= nil and (root.Position - World.digSite(i).Position).Magnitude <= DIG_REACH
end

local function digStart(player: Player): (boolean, string?)
	if not (StationConfig.DIG_OPEN or isAdmin(player)) then
		return false, "dig_closed"
	elseif not atDig(player) then
		return false, "dig_far"
	end
	local d = digging[player]
	if d and not DigRules.over(d) then
		sendDig(player, 0, 0) -- the one under way goes on
		return true, nil
	end
	local day = StationRewards.day(os.time())
	local ok, code = apply(player, function(q)
		return StationProgress.startDig(q, day)
	end)
	local p = saves.get(player)
	if not ok or p == nil then
		return false, code
	end
	local strength = 0
	for _, a in StationProgress.sanitize(p, os.time()).animals do
		strength = math.max(strength, StationRules.level(a :: any, "strength"))
	end
	local seed
	seed, rng = Rng.int(rng, 1, 2 ^ 31 - 1)
	local fresh = DigRules.new(seed, DigRules.digs(strength))
	fresh.paid = StationProgress.sanitize(p, os.time()).dug.n <= DigRules.PER_DAY
	digging[player] = fresh
	sendDig(player, 0, 0)
	return true, nil
end

local function digCell(player: Player, cell: number, tool: string): (boolean, string?)
	local d, p = digging[player], saves.get(player)
	if d == nil or p == nil then
		return false, "dig_over"
	elseif not atDig(player) then
		return false, "dig_far"
	end
	local ok, code, up = DigRules.dig(d, cell, tool)
	if not ok then
		return false, code
	end
	local coins, samples, egg = 0, 0, false
	local pays, jars = DigRules.pay(d, up)
	if not d.paid then -- past the day's paying digs only the egg is left to find (decision 0182)
		pays, jars = 0, 0
	end
	local now = os.time()
	local day = StationRewards.day(now)
	local clean = StationProgress.sanitize(p, now)
	local found = StationProgress.dugEggs(clean, day)
	-- the day's first egg is sure by the end of the PER_DAY'th dig
	local sure = found == 0 and clean.dug.day == day and clean.dug.n >= DigRules.PER_DAY
	local function roll(): number
		local n
		n, rng = Rng.int(rng, 0, 999999)
		return n
	end
	local won = found < DigRules.EGGS_PER_DAY and DigRules.egg(d, up, roll, sure)
	if pays > 0 or won then
		local items = StationRewards.resolve(
			clean,
			{ pays = pays, samples = jars, egg = if won then StationConfig.DINO_EGG else nil }
		)
		items.coins = math.floor(items.coins)
		local animals = rollEggs(items)
		local function give()
			return apply(player, function(q)
				local after, granted, why = StationRewards.grant(q, items, animals, nil, now)
				if granted and #items.eggs > 0 then
					StationProgress.dugEgg(after, day)
				end
				return after, granted, why
			end)
		end
		local given = give()
		egg = given and won
		if not given and won then -- no room even to wait for the egg: the bone still pays
			items.eggs = {}
			given = give()
		end
		if given then
			coins, samples = items.coins, items.samples
		end
	end
	sendDig(player, coins, samples, egg)
	return true, nil
end

local function spinWheel(player: Player): (boolean, string?)
	local p = today(player)
	if p == nil then
		return false, "loading"
	end
	local now = os.time()
	if not StationRewards.canSpin(p, now) then
		return false, "spun"
	end
	local roll
	roll, rng = Rng.int(rng, 0, 999999)
	local prize = StationRewards.prizeOf(p, roll)
	local items = StationRewards.resolve(p, StationRewards.WHEEL[prize].prize)
	local animals = rollEggs(items)
	local mythic = nil
	if items.jackpot then
		local all = StationRewards.mythics()
		local k
		k, rng = Rng.int(rng, 1, #all)
		mythic = all[k]
	end
	local ok, why = apply(player, function(q)
		StationRewards.visit(q, now)
		return StationRewards.spin(q, prize, items, animals, mythic, now)
	end)
	if ok then
		remotes.fx(player, "spun", { prize = prize, items = items, mythic = mythic })
	end
	return ok, why
end

local function buy(player: Player, eggId: string): (boolean, string?)
	local p = saves.get(player)
	if p == nil then
		return false, "loading"
	end
	local now = os.time()
	local copy = StationProgress.sanitize(p, now)
	if StationIntro.step(copy) == "buy" then -- the tutorial's eggs (decision 0170): rolled by class, into the nests
		local starter
		starter, rng = StationIntro.starterFor(rng, StationIntro.held(copy))
		Analytics.because(player, "intro")
		local done, why = apply(player, function(q)
			return StationIntro.buy(q, eggId, starter, now)
		end)
		if done then
			remotes.fx(player, "bought", eggId)
		end
		return done, why
	end
	local ok, code = StationProgress.canBuy(p, eggId)
	if not ok then
		return false, code
	end
	local animal
	animal, rng = StationRules.hatch(eggId, rng)
	local hatched = animal :: StationRules.Owned
	saves.apply(player, function(q)
		return (StationProgress.buy(q, eggId, hatched))
	end)
	remotes.fx(player, "bought", eggId) -- it waits in the egg storage until the player hatches it
	return true, nil
end

-- Admin menu: stand any animal's or Hexbound foe's model in front of the admin to look at it, and
-- play a test wave in the arena. Display only: nothing is added to a profile. LOOKS lists every
-- animal, then its variant, then every foe, in the order the client's menu shows them.
local StationAssets = require(Shared:WaitForChild("StationAssets"))
local WaveShow = require(script.Parent:WaitForChild("WaveShow"))
local TradeLedger = require(script.Parent:WaitForChild("TradeLedger"))
local Breach = require(script.Parent:WaitForChild("Breach"))
local RumbleRules = require(Shared:WaitForChild("RumbleRules"))
local RumbleData = require(Shared:WaitForChild("RumbleData"))
local RumbleCampaign = require(Shared:WaitForChild("RumbleCampaign"))
type Look = { s: string?, v: string?, foe: string?, asset: string }
local LOOKS: { Look } = {}
-- the admin menu's choices (SHANNON, 2026-11-27): a coat for an added animal ("none" or a coat id), and the eggs
local ADMIN_COATS, ADMIN_EGGS = { "none" }, {}
for _, c in StationConfig.COATS do
	table.insert(ADMIN_COATS, c.id)
end
for _, e in StationConfig.EGGS do
	table.insert(ADMIN_EGGS, e.id)
end
for _, e in StationConfig.SECRET_EGGS do -- (the admin menu is SHANNON's alone)
	table.insert(ADMIN_EGGS, e.id)
end
for _, sp in StationConfig.SPECIES do
	table.insert(LOOKS, { s = sp.id, asset = Creatures.asset(sp.id) })
	for _, va in sp.variants do
		table.insert(LOOKS, { s = sp.id, v = va.id, asset = Creatures.asset(sp.id, va.id) })
	end
end
for _, f in StationConfig.FOES do
	table.insert(LOOKS, { foe = f.id, asset = f.model })
end

local function lookSize(look: Look): Vector3
	if look.foe then
		return Creatures.foeSize(look.foe)
	end
	local size = StationAssets[look.asset].size
	return Vector3.new(size[1], size[2], size[3])
end

local lookRuns: { [Player]: number } = {} -- the admin's latest animation button press, so a looping move knows to stop

local function looks(player: Player): Instance
	local name = `AdminShow{player.UserId}`
	local f = workspace:FindFirstChild(name)
	if f == nil then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = workspace
	end
	return f :: Instance
end

-- Stand `list` in a row in front of `player`, side by side, facing back at them.
local function standBefore(player: Player, list: { Look })
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil then
		return
	end
	local flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	flat = if flat.Magnitude < 0.01 then Vector3.new(0, 0, -1) else flat.Unit
	local feet = root.Position - Vector3.new(0, 3, 0)
	local facing = CFrame.lookAt(feet, feet + flat)
	local total, deepest = 0, 0
	for _, look in list do
		local size = lookSize(look)
		total += size.X + 5
		deepest = math.max(deepest, size.Z)
	end
	local x = -total / 2
	local folder = looks(player)
	for _, look in list do
		local size = lookSize(look)
		local spot = facing * Vector3.new(x + (size.X + 5) / 2, 0, -(12 + deepest / 2))
		x += size.X + 5
		task.spawn(function()
			local at = CFrame.lookAt(spot, spot - flat)
			if look.foe then
				local model = Creatures.spawnFoe(look.foe, at, folder)
				if model then
					Creatures.describeFoe(model, look.foe, (StationConfig.foe(look.foe) :: StationConfig.Foe).stats)
				end
			else
				local model = Creatures.spawn(look.asset, at, folder)
				if model then
					Creatures.describe(model, look.s :: string, look.v, nil)
				end
			end
		end)
	end
end

-- Wave fights (decision 0043). The server picks the team and decides the fight with the pure rules,
-- pays at once and then replays the fight in the arena (WaveShow), one player at a time. A player
-- who leaves mid-replay keeps what the fight paid, but the next fight waits until this one's
-- fight time is up, so skipping the replay does not make farming faster. The player's taps fire
-- their power attacks during the replay (decision 0092): a fight nobody taps in decides the pay at
-- once, and a fight the taps turn into a win pays when it ends (a tap never loses a won fight).
-- Every fight is part of a wave run (decision 0098): HP carries over, a win offers three boons (picking
-- one starts the next wave), and the run's pot is banked when the player leaves (half after a loss).
-- Stars (decision 0097) are kept per wave.
--
-- Shared fights (decision 0108): a fight is a party's, of one to LobbyRules.SQUAD players. Everyone standing
-- in the wave portal's ring when a wave starts joins it, at a run's first wave and at every one after. The
-- party shares the run (its wave, its boons, each animal's carried HP); every member is paid what they
-- would be alone, by their own save, and keeps their own pot. After a win they vote for the boon.
type Pot = { coins: number, samples: number }
type Party = {
	members: { Player }, -- in the order they joined: a member's place is their team's `owner` in the fight
	run: WaveRuns.Run,
	hp: { [Player]: { number } }, -- each member's carried HP, by their own animals in order
	pots: { [Player]: Pot },
	wins: { [Player]: number }, -- the waves each member has won in this run
	votes: { [Player]: string },
	round: number, -- counts the votes, so an old vote's timer does nothing
	readyAt: number, -- os.clock() when the party's fight is over: its arena is free and its next wave may start
	holdTo: number, -- os.clock() until when its arena is kept for it while it picks a boon
	arena: number, -- the arena its run fights in (decision 0147), every wave after its first too
}
local partyOf: { [Player]: Party } = {}
-- os.clock() when each player may fight another wave: the time of the fight they were last in, their own whatever
-- party they are in or have left (QA sweep, SRV-3: kept on the party it was thrown away with it, and a wave started
-- and left at once paid about twice a second). Cleared when the player leaves the game.
local waitOf: { [Player]: number } = {}
-- Who has begun to leave: nothing new is stood or started for them (QA sweep, SRV-13)
local leaving: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
-- The Professor's loan each player has taken for their next wave (decision 0119): legend `k` of StationIntro.TEAM
-- in place of their animal `replaces`. Kept here, not in the save: the save only records a loan once it is used.
local loans: { [Player]: { k: number, replaces: number } } = {}
local VOTE_SECONDS = 7 -- a party's boon vote is this long from the offer (SHANNON, 2026-11-24); alone, no limit
local HOLD_SECONDS = 30 -- how long an arena waits for a party to pick its boon (SHANNON, 2026-11-24: was 60)
local heldBy: { [number]: Party } = {} -- the party that last fought in each arena (decision 0147)
local showTo: { [number]: number } = {} -- until when an intro or a test fight (no party's) has its arena
local settle: (party: Party) -> ()

-- When arena `a` is free for `mine` (os.clock(), for ArenaRules.pick; 0: nothing on it): another party's fight
-- until its `readyAt`, and while it picks its boon; an intro or a test fight until `showTo`.
local function arenaTo(a: number, mine: Party?): number
	if Rumble.active(a) then -- a Rumble Turns battle (decision 0161) holds it until the player leaves
		return math.huge
	end
	local p, host = heldBy[a], WaveShow.active(a)
	if p ~= nil and p == mine then
		return 0
	end
	local t = if host == nil then 0 elseif p then p.readyAt else showTo[a] or 0 -- (a show on it is `p`'s, if any)
	if p and #p.members > 0 and p.run.offer ~= nil then
		t = math.max(t, p.holdTo)
	end
	return t
end

-- An arena for `mine` (nil: an intro or a test fight), `keep` for a run's next wave: its number, or nil and the
-- seconds until the first frees.
local function freeArena(mine: Party?, keep: number?): (number?, number)
	local untils = {}
	for a = 1, ArenaRules.COUNT do
		untils[a] = arenaTo(a, mine)
	end
	local now = os.clock()
	local a, at = ArenaRules.pick(untils, now, keep)
	return a, if a then 0 else ArenaRules.wait(at, now)
end

-- A finished fight's result still in arena `a` makes way for `members`' (not a fight still on).
local function makeWay(a: number, members: { Player }, mine: Party?)
	local onField = WaveShow.active(a)
	if onField and not table.find(members, onField) and arenaTo(a, mine) <= os.clock() then
		WaveShow.clear(onField)
	end
end

-- An intro or a test fight (no party, no pay) for `player` alone, in the first free arena.
local function soloShow(player: Player, wave: number, team: any, report: (any) -> (), setup: any?): (boolean, string?)
	local own: number? = nil
	for k = 1, ArenaRules.COUNT do -- the player's own earlier show (the intro's battle before) makes way, in place
		if WaveShow.active(k) == player and heldBy[k] == nil then
			showTo[k], own = nil, k
		end
	end
	local a = freeArena(nil, own)
	if a == nil then
		return false, "busy"
	end
	makeWay(a, { player })
	local ok, why = WaveShow.run(a, { player }, wave, team, report, setup)
	if ok then
		heldBy[a], showTo[a] = nil, os.clock() + BattleRules.MAX_SECONDS + 4
	end
	return ok, why
end

-- Back to the road before the wave portal (from an arena far off: the place streams, so load it first).
local function toPortal(player: Player)
	moveTo(player, World.arenaGate())
end

-- Whether every member of `party` has voted for a boon on offer.
local function allVoted(party: Party): boolean
	if party.run.offer == nil or #party.members == 0 then
		return false
	end
	for _, m in party.members do
		if party.votes[m] == nil then
			return false
		end
	end
	return true
end

-- `player` leaves their party, if any, and their pot is paid: all of it, or WaveRuns.LOSS_KEEP % after a
-- loss. The party goes on without them.
local function bankRun(player: Player, lost: boolean)
	local party = partyOf[player]
	partyOf[player] = nil
	if party == nil then
		return
	end
	local k = table.find(party.members, player)
	if k then
		table.remove(party.members, k)
	end
	local pot = party.pots[player] or { coins = 0, samples = 0 }
	local coins, samples = WaveRuns.bank({ pot = pot, boons = party.run.boons } :: any, lost) -- Golden Hour
	local waves = party.wins[player] or 0
	party.pots[player], party.hp[player], party.votes[player], party.wins[player] = nil, nil, nil, nil
	if coins > 0 or samples > 0 then
		Analytics.because(player, "run_pot")
		saves.apply(player, function(q)
			return StationProgress.earn(q, coins, samples)
		end)
	end
	local egg = nil
	if not lost and WaveRuns.count(party.run, "jackpot") > 0 then -- Jackpot Egg (decision 0120): the best unlocked
		local p = saves.get(player)
		if p then
			egg = StationRewards.bestEgg(StationProgress.sanitize(p, os.time()))
			local items: StationRewards.Items = { coins = 0, samples = 0, eggs = { egg }, seconds = 0, jackpot = false }
			local animals, now = rollEggs(items), os.time()
			saves.apply(player, function(q) -- a full cellar keeps it waiting in the rewards (StationRewards.grant)
				return StationRewards.grant(q, items, animals, nil, now)
			end)
		end
	end
	remotes.fx(player, "banked", { coins = coins, samples = samples, lost = lost, waves = waves, egg = egg })
	if allVoted(party) then -- the others were only waiting for this player's vote
		settle(party)
	end
end

-- Whether `p` has a team to fight with now.
local function hasTeam(p: Player): boolean
	local save = saves.get(p)
	return save ~= nil and #StationProgress.fighters(StationProgress.sanitize(save, os.time())) > 0
end

-- Everyone who fights `party`'s next wave: its members who still have a team, and anyone else standing in
-- the wave portal's ring with one (they leave the run they were in). LobbyRules.SQUAD at most.
local function muster(party: Party)
	for _, m in table.clone(party.members) do
		if not hasTeam(m) then
			bankRun(m, false)
		end
	end
	for _, p in Players:GetPlayers() do
		if #party.members >= LobbyRules.SQUAD then
			break
		end
		-- (the time of their own last fight is not up yet; or in a Rumble battle of their own: a character that
		-- reaches the ring from one, by a reset or a script, is not gathered, so no player holds two arenas)
		if os.clock() < (waitOf[p] or 0) or Rumble.has(p) then
			continue
		end
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if partyOf[p] ~= party and root and root:IsA("BasePart") and World.inPortal(root.Position) and hasTeam(p) then
			bankRun(p, false)
			partyOf[p] = party
			table.insert(party.members, p)
		end
	end
end

-- Rumble Turns' campaign (decision 0167, "For the server and the HUD"): a region's stage of ten levels with the
-- player's own team, started from the War Map's launch panel. Every amount is worked out here from the save and the
-- server's own battle (rule 4), and each save change captures its inputs, since it runs again at write time.

-- Keep the run as its level began, for an hour from now: at each level's start, and when its player leaves the game
-- or the place closes (a card pick still open is made first: RumbleCampaign.left).
local function campaignKeep(player: Player)
	local b = Rumble.battle(player)
	local snap, now = if b and b.campaign and not RumbleRules.aside(b) then RumbleCampaign.left(b) else nil, os.time()
	if snap then
		saves.apply(player, function(q)
			return RumbleCampaign.keep(q, snap, now)
		end)
	end
end

-- `player` backs out of their battle (LEAVE, another battle, a wave fight): a campaign run is dropped, and what its
-- won levels banked stays. A lost battle's run is as `campaignStep` left it: gone, or the boss's level kept for one
-- more go (RumbleCampaign.lost), which AGAIN and the War Map then resume.
local function rumbleOut(player: Player)
	local b = Rumble.battle(player)
	if b and b.campaign and not RumbleRules.aside(b) and b.phase ~= "lost" then -- (a bounty or climb has no run)
		saves.apply(player, RumbleCampaign.drop)
	end
	Rumble.wheelOut(player) -- (a Wheel campaign level on is backed out of the same way: its run is dropped, between levels it is kept)
	Rumble.stop(player)
end

-- An idle battle gives its arena back (SHANNON, 2026-12-09; QA sweep, SRV-4): one with no accepted turn, dodge or
-- pick for ArenaRules.IDLE seconds ends as when its player leaves the game, so a campaign run is kept for the hour
-- and can be resumed. The HUD says why ("idle") and the player stands before the portal again, as after LEAVE.
-- The intro's scripted card battles are left alone: every player has an arena, so an idle lesson takes nobody's, and
-- ending it would leave a new player on an empty screen. The Wheel's lesson (P13c) is a stage preview and no battle, so it
-- is not: an idle one is closed by the turn clock (`WheelRun.TURN`) or by this sweep, the player stands at the portal and
-- the intro's request starts it again.
task.spawn(function()
	while true do
		task.wait(10)
		for _, player in Players:GetPlayers() do
			local b, at = Rumble.battle(player), Rumble.at(player) -- (a stage preview has `at` and no battle)
			if at and not (b and b.scripted) and ArenaRules.idle(at, os.clock()) then
				campaignKeep(player)
				Rumble.stop(player, "idle")
				task.spawn(toPortal, player)
			end
		end
	end
end)

-- After each turn and dodge of a campaign battle (Rumble.start's `on`): a won level banks its replay share at once
-- (once a day for each level: decision 0168; the HUD is told when today's was banked before),
-- the boss falling settles the region (the rest of the first-clear pay, the stars, the best battle, the chest) and a
-- loss drops the run, but for the first loss to the boss: that keeps the boss's level for one more go (`again`: QA
-- sweep, PLAY-32, ECO-9). What it returns is the battle's `note`, which the HUD's panel shows. The win it pays for was
-- judged by the server, press by press on its own clock (Rumble.luau; decision 0168, batch 3).
local function campaignStep(player: Player, b: RumbleRules.Battle): any?
	local friend = player:GetAttribute("Friend") == true
	if b.phase == "lost" then
		Analytics.event(player, "RumbleLost", 1, `region {b.stage}`, `level {b.level}`) -- (QA sweep, REL-11)
		local snap, now, again = RumbleRules.snapshot(b), os.time(), false
		saves.apply(player, function(q)
			local r, kept = RumbleCampaign.lost(q, snap, now)
			again = kept
			return r
		end)
		return if again then { again = true } else nil
	elseif b.phase ~= "pick" and b.phase ~= "cleared" then
		return nil
	end
	local stage, level, day = b.stage, b.level, StationRewards.day(os.time()) -- (the server's UTC day)
	Analytics.because(player, "rumble_pay")
	local banked: RumbleCampaign.Pay? = nil
	saves.apply(player, function(q)
		local r, _, _, pay = RumbleCampaign.bank(q, stage, level, day, friend)
		banked = banked or pay
		return r
	end)
	if b.phase == "pick" then
		if stage == 1 then -- the funnel's battles before the first boss (QA sweep, REL-11): `best` moves only at the boss
			Analytics.step(player, Analytics.BATTLE + level)
		end
		return { banked = banked, friend = friend }
	end
	local stars, state, first = table.clone(b.stars), rng, true
	local settled: RumbleCampaign.Settled? = nil
	saves.apply(player, function(q)
		local r, _, _, out, after = RumbleCampaign.settle(q, stage, stars, state, friend)
		if first then -- (at write time it runs again from the same state: the same cards)
			first, settled, rng = false, out, after
		end
		return r
	end)
	local sum = 0
	for _, n in stars do
		sum += n
	end
	Analytics.event(player, "RegionCleared", 1, `region {stage}`, `{sum} stars`) -- (QA sweep, REL-11)
	return { banked = banked, settled = settled, friend = friend }
end

-- The end of a Wheel Duel fight (decision 0199, P10b and P12c; Rumble.wheelInput's `step`), by `info.kind`. The campaign's:
-- a won level banks and the boss falling settles the region, as the card campaign's `campaignStep` does and through the
-- same bank and settle (WheelPay); a lost fight pays nothing. The bounty's: a win claims the day's prize (`claim`, as
-- `bountyStep` does). The tower's: each floor won counts for the week and pays its reward floors (`climbed`, as
-- `towerStep` does) and what the climb has paid comes back with its best. The bounty and the tower pay through
-- those two alone, never the campaign's bank and settle, which would move `best`, the stars and the levels won. The
-- lesson's (P13c) is the intro's win, saved by nothing else. The fight
-- was judged by the server, input by input (rule 4). What it returns is the `note` the HUD shows with the result.
local function wheelStep(
	player: Player,
	info: {
		stage: number,
		level: number,
		out: any,
		kind: string?,
		bounty: RumbleData.Bounty?,
		paid: { coins: number }?,
	}
): any?
	local friend = player:GetAttribute("Friend") == true
	local won = info.out.kind == "next" or info.out.kind == "cleared"
	if info.kind == "lesson" then
		-- The intro's lesson (decision 0199, P13c): its win is the intro for a new player (the coins, the cards, the tour)
		-- and the flag for a player who is owed it; a replay saves nothing. Before StationConfig.WHEEL_OPEN only an admin
		-- reaches it, as a test, and nothing is saved. The fight was judged by the server like any other (rule 4).
		local save = saves.get(player)
		local copy = if save
				and StationConfig.WHEEL_OPEN
				and info.out.kind == "lesson"
			then StationProgress.sanitize(save, os.time())
			else nil
		if copy == nil or copy.lesson then
			return { lesson = true, saved = false }
		end
		local first = not copy.intro
		if first then
			Analytics.step(player, Analytics.INTRO_WON)
			Analytics.because(player, "intro") -- (the coins of the intro's win: an owed player's flag has none)
		end
		saves.apply(player, function(q)
			return (StationIntro.finishLesson(q))
		end)
		return { lesson = true, saved = true, intro = first }
	end
	if info.kind == "bounty" then
		if not won or info.bounty == nil then
			return nil
		end
		local stage, bounty, state, first = info.stage, info.bounty, rng, true
		local prize: RumbleCampaign.Prize? = nil
		Analytics.because(player, "rumble_pay")
		saves.apply(player, function(q)
			local r, _, _, out, after = RumbleCampaign.claim(q, stage, bounty, state, friend)
			if first then
				first, prize, rng = false, out, after
			end
			return r
		end)
		return { bounty = prize, friend = friend }
	elseif info.kind == "tower" then
		local week = RumbleCampaign.week(StationRewards.day(os.time()))
		local paid = info.paid or { coins = 0 }
		if won then
			local floor, coins, first = RumbleData.number(info.stage, info.level), 0, true
			Analytics.because(player, "rumble_pay")
			saves.apply(player, function(q)
				local got = RumbleCampaign.climbed(q, floor, week, friend)
				if first then
					first, coins = false, got
				end
				return q
			end)
			paid.coins += coins
			if StationConfig.WHEEL_OPEN and saves.isOnline(player) then -- (the board is the players': an admin's tests are not on it)
				TowerBoard.report(player.UserId, floor)
			end
		end
		local p = saves.get(player)
		local t = if p then p.tower else nil
		return { tower = { best = if t and t.week == week then t.best else 0, coins = paid.coins } }
	elseif not won then
		Analytics.event(player, "RumbleLost", 1, `region {info.stage}`, `level {info.level}`) -- (as campaignStep's loss: P11c)
		return nil
	end
	local day, state, first = StationRewards.day(os.time()), rng, true
	local note: WheelPay.Note? = nil
	Analytics.because(player, "rumble_pay")
	saves.apply(player, function(q)
		local r, n, after = WheelPay.step(q, info.stage, info.level, info.out, day, friend, state)
		if first then -- (at write time it runs again from the same state: the same cards)
			first, note, rng = false, n, after
		end
		return r
	end)
	-- (only a fight that paid is logged: an admin may play a region the save has not opened, and that pays nothing)
	if info.out.kind == "next" and info.stage == 1 and note and note.banked then -- (the funnel's battles before the first boss, as campaignStep's)
		Analytics.step(player, Analytics.BATTLE + info.level)
	elseif info.out.kind == "cleared" and note and note.settled then
		local sum = 0
		for _, n in info.out.list do
			sum += n
		end
		Analytics.event(player, "RegionCleared", 1, `region {info.stage}`, `{sum} stars`)
	end
	return note
end

-- The daily bounty's battle (decision 0174): nothing of it is kept or banked; winning it claims the day's prize.
local function bountyStep(player: Player, b: RumbleRules.Battle): any?
	if b.phase ~= "cleared" then
		return nil
	end
	local stage, bounty, state, first = b.stage, b.bounty :: RumbleData.Bounty, rng, true
	local friend = player:GetAttribute("Friend") == true
	local prize: RumbleCampaign.Prize? = nil
	Analytics.because(player, "rumble_pay")
	saves.apply(player, function(q)
		local r, _, _, out, after = RumbleCampaign.claim(q, stage, bounty, state, friend)
		if first then
			first, prize, rng = false, out, after
		end
		return r
	end)
	return { bounty = prize, friend = friend }
end

-- The weekly tower (decision 0179): each floor won counts for the week and pays its reward floors; nothing else of
-- the battle is kept or banked.
local towerPaid: { [RumbleRules.Battle]: number } = setmetatable({}, { __mode = "k" }) :: any
local function towerStep(player: Player, b: RumbleRules.Battle): any?
	if b.phase ~= "pick" and b.phase ~= "cleared" and b.phase ~= "lost" then
		return nil
	end
	local week = RumbleCampaign.week(StationRewards.day(os.time()))
	if b.phase ~= "lost" then
		local floor, coins, first = RumbleData.number(b.stage, b.level), 0, true
		local friend = player:GetAttribute("Friend") == true
		Analytics.because(player, "rumble_pay")
		saves.apply(player, function(q)
			local got = RumbleCampaign.climbed(q, floor, week, friend)
			if first then
				first, coins = false, got
			end
			return q
		end)
		towerPaid[b] = (towerPaid[b] or 0) + coins
		if saves.isOnline(player) then
			TowerBoard.report(player.UserId, floor)
		end
	end
	local p = saves.get(player)
	local t = if p then p.tower else nil
	return { tower = { best = if t and t.week == week then t.best else 0, coins = towerPaid[b] or 0 } }
end

-- The two items a request names for a battle's slots ("pods,horn").
local function rumbleItems(text: string): { string }
	local picked = {}
	for id in string.gmatch(text, "[%a]+") do
		if RumbleData.ITEMS[id] and #picked < 2 then
			table.insert(picked, id)
		end
	end
	return picked
end

-- Start region `stage` for `player` with their own team, or resume the run kept for it. `items` fill the slots once
-- the save's items are open (RumbleCampaign.unlocks). `day`: the daily bounty of that day instead (decision 0174),
-- at the region it is in whatever `stage` says. `tower`: the weekly tower instead (decision 0179), likewise.
local function campaignStart(
	player: Player,
	stage: number,
	items: { string },
	day: number?,
	tower: boolean?
): (boolean, string?)
	if StationConfig.WHEEL_OPEN then -- (decision 0199, P15b: the campaign, bounty and tower are the Wheel's; this combat goes in P16)
		return false, "wheel"
	elseif not (StationConfig.RUMBLE_OPEN or isAdmin(player)) then
		return false, "admin"
	elseif partyOf[player] then
		return false, "in_run"
	end
	local save, now = saves.get(player), os.time()
	if save == nil then
		return false, "loading"
	end
	local copy = StationProgress.sanitize(save, now)
	local at = StationIntro.step(copy)
	if at ~= nil and at ~= "map" then -- (decision 0170: the tutorial first)
		return false, "tutorial"
	end
	if day or tower then
		local b = Rumble.battle(player) -- a campaign level still on is finished or left first: its run is not touched
		if day and RumbleCampaign.claimed(copy, day) then
			return false, "claimed"
		elseif tower and not RumbleCampaign.towerOpen(copy) then
			return false, "tower"
		elseif b and b.campaign and not RumbleRules.aside(b) and b.phase ~= "lost" and b.phase ~= "cleared" then
			return false, "in_battle"
		end
		local aside = if day then RumbleCampaign.bounty(copy, day) else RumbleCampaign.tower(copy)
		stage = aside.stage :: number
	end
	local ok, why = RumbleCampaign.canStart(copy, stage)
	if not ok then
		return false, why
	end
	-- Starting from inside a battle is backing out of it: its run is not there to resume. Only after the checks above,
	-- so a refused start leaves the battle and its run as they were (QA sweep, SRV-12); the battle's own arena is free
	-- for the new one, so the arena below does not refuse a player who was in a battle.
	rumbleOut(player)
	local p = StationProgress.sanitize(saves.get(player) :: any, now) -- (read again: without the run just dropped)
	local team = StationProgress.fighters(p)
	local titan = nil
	for i, a in team do
		if StationRules.role(a) == "titan" then
			titan = i
		end
	end
	local opts = if day
		then RumbleCampaign.bounty(p, day)
		elseif tower then RumbleCampaign.tower(p)
		else RumbleCampaign.options(p, stage, #team, now)
	WaveShow.clear(player)
	local arena = freeArena(nil)
	if arena == nil then
		return false, "busy"
	end
	makeWay(arena, { player })
	local started, no = Rumble.start(
		player,
		team,
		titan,
		if opts.locked then {} else items,
		arena,
		function(payload)
			remotes.fx(player, "rumble", payload)
		end,
		opts,
		if day then bountyStep elseif tower then towerStep else campaignStep,
		if opts.resume then { resumed = opts.resume.level } else nil
	)
	if started then
		campaignKeep(player)
		if at == "map" then
			Analytics.because(player, "intro")
			apply(player, StationIntro.advance)
		end
		Analytics.step(player, Analytics.BATTLE)
	end
	return started, no
end

-- The Wheel's daily bounty (`tower` false) or weekly tower (decision 0199, P12c; `wheel_bounty` and `wheel_tower`): the card
-- campaign's gates as `campaignStart` has them (the tutorial first; a bounty already claimed; a tower not yet open; a
-- level of the campaign itself, or a card battle, still on, whose run is not touched), the same team and the same region
-- (`canStart`), then the fight on the Wheel stage (Rumble.wheelMode). What it pays is `wheelStep`'s alone. Everyone since
-- StationConfig.WHEEL_OPEN, the admin until then, and an admin without a team gets none (the test team is the
-- campaign's: a bounty it won would claim the day).
local function wheelAside(player: Player, tower: boolean): (boolean, string?)
	if not (StationConfig.WHEEL_OPEN or isAdmin(player)) then
		return false, "admin"
	elseif partyOf[player] then
		return false, "in_run"
	end
	local save, now = saves.get(player), os.time()
	if save == nil then
		return false, "loading"
	end
	local copy, day = StationProgress.sanitize(save, now), StationRewards.day(now)
	local at, b = StationIntro.step(copy), Rumble.battle(player)
	if at ~= nil and at ~= "map" then -- (decision 0170: the tutorial first)
		return false, "tutorial"
	elseif tower and not RumbleCampaign.towerOpen(copy) then
		return false, "tower"
	elseif not tower and RumbleCampaign.claimed(copy, day) then
		return false, "claimed"
	elseif
		Rumble.wheelBusy(player)
		or (b and b.campaign and not RumbleRules.aside(b) and b.phase ~= "lost" and b.phase ~= "cleared")
	then
		return false, "in_battle"
	end
	local aside = if tower then RumbleCampaign.tower(copy) else RumbleCampaign.bounty(copy, day)
	local ok, why = RumbleCampaign.canStart(copy, aside.stage :: number)
	if not ok then
		return false, why
	end
	rumbleOut(player) -- (only after the checks above: a refused start leaves what is on as it was)
	local p = StationProgress.sanitize(saves.get(player) :: any, now)
	p.reels = ReelCards.owned(p.reels, p.cards) -- (what they wear: their reel cards and their old cards' worth; this copy is not saved)
	local team = StationProgress.fighters(p)
	local titan = nil
	for i, a in team do
		if StationRules.role(a) == "titan" then
			titan = i
		end
	end
	WaveShow.clear(player)
	local arena = freeArena(nil)
	if arena == nil then
		return false, "busy"
	end
	makeWay(arena, { player })
	return Rumble.wheelMode(player, if tower then "tower" else "bounty", p, day, team, titan, arena, function(payload)
		remotes.fx(player, "wheel", payload)
	end, wheelStep, toPortal)
end

-- The intro's battle (decisions 0167 J and 0170): a scripted Rumble battle with the Professor's four that cannot be
-- lost (StationIntro.SCRIPT). Nothing is saved or paid in it and it has no card pick; `cleared` is called when its
-- foes have fallen. The "intro" message goes out once the battle's last turn has played out.
local function introRumble(player: Player, cleared: () -> ()): (boolean, string?)
	if partyOf[player] then
		return false, "in_run"
	end
	rumbleOut(player) -- (a battle they are in makes way, and gives its arena back)
	WaveShow.clear(player)
	local arena = freeArena(nil)
	if arena == nil then
		return false, "busy"
	end
	makeWay(arena, { player })
	local team = StationIntro.team()
	return Rumble.start(
		player,
		team,
		#team,
		StationIntro.ITEMS,
		arena,
		function(payload)
			remotes.fx(player, "rumble", payload)
			local b = payload.battle
			if b and b.phase == "cleared" and not payload.busy and payload.events == nil then
				remotes.fx(player, "intro")
			end
		end,
		StationIntro.options(),
		function(_, b)
			if b.phase == "cleared" then
				cleared()
			end
			return nil
		end
	)
end

-- The intro's battle on the Wheel (decision 0199, P13c): the Professor's four fight the scripted lesson, which cannot be
-- lost (`Rumble.wheelLesson`), on the Wheel stage. Nothing is paid in it: the win is saved by `wheelStep`'s "lesson" branch,
-- which gives a new player the intro and a player who is owed it the flag. Refused as the card intro's is (`in_run`, `busy`),
-- and `in_battle` while a level of the Wheel campaign is on, whose run it would drop.
local function introWheel(player: Player): (boolean, string?)
	if partyOf[player] then
		return false, "in_run"
	elseif Rumble.wheelBusy(player) then
		return false, "in_battle"
	end
	rumbleOut(player) -- (a battle they are in makes way, and gives its arena back)
	WaveShow.clear(player)
	local arena = freeArena(nil)
	if arena == nil then
		return false, "busy"
	end
	makeWay(arena, { player })
	local team = StationIntro.team()
	local save = saves.get(player) -- (the QTE assist is the save's, read here)
	local assist = save ~= nil and StationProgress.sanitize(save, os.time()).assist
	return Rumble.wheelLesson(player, team, #team, arena, function(payload)
		remotes.fx(player, "wheel", payload)
	end, wheelStep, toPortal, assist)
end

local function waveFight(player: Player, level: number, continuing: boolean?): (boolean, string?)
	local p = saves.get(player)
	if p == nil then
		return false, "loading"
	end
	if os.clock() < (waitOf[player] or 0) then
		return false, "busy"
	end
	if not continuing then
		local ok, code = StationProgress.canFight(StationProgress.sanitize(p, os.time()), level)
		if not ok then
			return false, code
		end
	end
	-- Only now does a Rumble Turns battle make way, its arena free for this fight: a wave refused above leaves the
	-- battle and its campaign run as they were (QA sweep, SRV-12).
	rumbleOut(player)
	local party = partyOf[player]
	local arena, freeIn = freeArena(party, if continuing and party then party.arena else nil)
	if arena == nil then -- every arena is taken (or this run's): wait in the portal to join a fight's next wave
		return false, `field:{freeIn}`
	end
	if not continuing then -- a new run: the old one (if any) is banked
		bankRun(player, false)
		local seed
		seed, rng = Rng.int(rng, 1, 2 ^ 30)
		party = {
			members = { player },
			run = WaveRuns.new(level, 0, seed),
			hp = {},
			pots = {},
			wins = {},
			votes = {},
			round = 0,
			readyAt = 0,
			holdTo = 0,
			arena = arena,
		}
		partyOf[player] = party
	end
	if party == nil or party.run.wave ~= level then
		return false, "wave"
	end
	muster(party)
	if #party.members == 0 then
		return false, "no_team"
	end
	-- the fight's team: every member's animals, marked with the member's place, at the HP the run carries
	local members = table.clone(party.members)
	local team, ownerOf, hp = {}, {}, {}
	local lent: { [Player]: { k: number, replaces: number } } = {}
	local pay: { [Player]: { coins: number, xp: number, samples: number, first: boolean, friend: boolean } } = {}
	for k, m in members do
		local copy = StationProgress.sanitize(saves.get(m) :: any, os.time())
		local carried = party.hp[m]
		local loan = loans[m]
		if loan and not StationIntro.canLend(copy, loan.k, loan.replaces, level, os.time()) then
			loan = nil -- not for this wave (the boss's loan waits for wave 10)
		end
		for j, a in StationProgress.fighters(copy) do
			local mine = table.clone(a) :: any
			local fresh = false
			if loan and a.id == loan.replaces then -- the Professor's legend stands in for this wave (decision 0119)
				mine, fresh = StationIntro.lent(loan.k) :: any, true
				lent[m] = loan
			end
			mine.owner = k
			table.insert(team, mine)
			table.insert(ownerOf, k)
			table.insert(hp, if carried and carried[j] and not fresh then carried[j] else 1)
		end
		local friend = m:GetAttribute("Friend") == true
		-- (with the Wheel open Rift Dive pays a replay's share and never raises `best` or the stars: decision 0199, P12)
		local coins, xp, samples = StationProgress.payout(
			if StationConfig.WHEEL_OPEN then StationProgress.replayed(copy, level) else copy,
			level,
			friend
		)
		pay[m] = {
			coins = coins,
			xp = xp,
			samples = samples,
			first = level > copy.best and not StationConfig.WHEEL_OPEN,
			friend = friend,
		}
		party.pots[m] = party.pots[m] or { coins = 0, samples = 0 }
		party.wins[m] = party.wins[m] or 0
	end
	local run = table.clone(party.run)
	run.hp = hp
	party.run = run
	makeWay(arena, members, party)
	local setup = WaveRuns.setup(run)
	local won, _, seconds = LevelRules.fight(team :: any, level, {}, setup)
	local began = os.clock()
	party.readyAt = began + math.min(seconds, BattleRules.MAX_SECONDS) + 4 -- the walk-in too
	for _, m in members do
		waitOf[m] = party.readyAt
	end
	local started, why = WaveShow.run(arena, members, level, team :: any, function(result)
		-- clicks shorten a fight (decision 0106): the next may start once this one's own time is up
		party.readyAt = math.min(party.readyAt, began + math.min(result.seconds, BattleRules.MAX_SECONDS) + 4)
		for _, m in members do
			if waitOf[m] then -- (not one who has left the game)
				waitOf[m] = math.min(waitOf[m], party.readyAt)
			end
		end
		local after: WaveRuns.Run? = nil
		if party.run == run and result.won then
			after = WaveRuns.won(run, result.ends, 0, 0)
			for _, m in members do
				party.hp[m] = {}
			end
			for i, k in ownerOf do
				table.insert(party.hp[members[k]], (after :: WaveRuns.Run).hp[i])
			end
			party.run, party.votes = after :: WaveRuns.Run, {}
			party.round += 1
			party.holdTo = os.clock() + HOLD_SECONDS
			if #party.members > 1 and level < LevelRules.LAST then -- a short vote: settled when time is up
				local round = party.round
				task.delay(VOTE_SECONDS, function()
					if party.round == round then
						settle(party)
					end
				end)
			end
		end
		local last = result.won and level >= LevelRules.LAST -- the last wave (decision 0107): the run is over
		for k, m in members do
			if partyOf[m] ~= party then -- left meanwhile: paid for what was settled at the start, no more
				continue
			end
			local mine = pay[m]
			Analytics.because(m, "wave_pay")
			if not result.won and level <= 3 then -- an early loss: the funnel's leak (decision 0113)
				Analytics.event(m, "WaveLost", 1, `wave {level}`)
			end
			if result.won and not won then -- the taps won it
				saves.apply(m, function(q)
					return (StationProgress.clear(q, level, true, mine.friend, StationConfig.WHEEL_OPEN))
				end)
			end
			if not StationConfig.WHEEL_OPEN then
				saves.apply(m, function(q)
					return StationProgress.setStars(q, level, result.stars[k])
				end)
			end
			if #members > 1 then -- fought beside a teammate's animals: they are met (decision 0118)
				saves.apply(m, function(q)
					for _, a in team do
						q = StationProgress.meet(q, a.s, a.v)
					end
					return q
				end)
			end
			local out = table.clone(result)
			out.stars, out.missed, out.party = result.stars[k], result.missed[k], #members
			out.coins, out.xp, out.samples =
				if result.won then mine.coins else 0,
				if result.won then mine.xp else 0,
				if result.won then mine.samples else 0
			out.first = mine.first
			if StationConfig.WHEEL_OPEN then -- a dive saves no stars and no best: say so, and where a retry may start
				local saved = saves.get(m)
				out.stars, out.dive = 0, true
				out.retry = math.min(level, (if saved then saved.best else 0) + 1)
			end
			out.readyIn = math.max(0, party.readyAt - os.clock()) -- a skipped fight's next wave waits (decision 0048)
			out.boons, out.wins, out.twice = party.run.boons, party.wins[m], WaveRuns.twice(party.run) -- for the boon cards' stacks and the run's end
			if after then
				local coins, samples = WaveRuns.bonus(run, mine.coins, mine.samples)
				local pot = party.pots[m]
				pot.coins += coins
				pot.samples += samples
				party.wins[m] += 1
				if last then
					out.last = true
				else
					out.offer, out.streak, out.pot = after.offer, after.streak, pot
				end
				if level % LevelRules.BOSS_EVERY == 0 then -- the boss chest, one each
					local q = saves.get(m)
					local items = if q
						then StationRewards.resolve(
							StationProgress.sanitize(q, os.time()),
							StationRewards.bossChest(level)
						)
						else nil
					if items then
						local animals, now = rollEggs(items), os.time()
						local given = apply(m, function(r)
							return StationRewards.grant(r, items, animals, nil, now)
						end)
						out.chest = if given then items else nil
					end
				end
			end
			if last or not result.won then -- the run is over: the pot in full after the last wave, a part after a loss
				bankRun(m, not result.won)
			end
			remotes.fx(m, "wavedone", out)
		end
	end, setup)
	if not started then
		party.readyAt = 0
		for _, m in members do -- nothing was fought or paid: nothing to wait for
			waitOf[m] = nil
		end
		if not continuing then -- the run never began: nothing to bank
			for _, m in table.clone(party.members) do
				partyOf[m] = nil
			end
		end
		return false, why
	end
	if WaveShow.active(arena) ~= members[1] then
		-- The show was cleared during the walk-in (its host left the game or the fight): no fight ran. The arena is
		-- not marked as the party's and no loan is used; whoever is still in the party is out of a run that cannot
		-- go on, their pots paid, as when a run loses its arena (`settle`), with no wait for a fight they never had
		-- (the one who left keeps theirs: SRV-3).
		-- shortcut: they read "over"'s words, "Another party took the field", upgrade if the waves stay past the beta
		for _, m in table.clone(party.members) do
			waitOf[m] = nil
			bankRun(m, false)
			remotes.fx(m, "over", {})
			task.spawn(toPortal, m)
		end
		return true, nil
	end
	heldBy[arena], showTo[arena] = party, nil
	for m, loan in lent do -- the wave is on: the loan is used (decision 0119)
		loans[m] = nil
		local now = os.time()
		apply(m, function(q)
			return StationIntro.useLoan(q, loan.k, loan.replaces, level, now)
		end)
	end
	for _, m in members do
		if continuing or m ~= player then -- whoever did not ask for this wave is told it is on
			remotes.fx(m, "began", { wave = level, party = #members })
		end
		Analytics.step(m, Analytics.BATTLE)
		-- a fight the team wins untouched is paid as it starts, but only to who is still in it: one left during the
		-- walk-in (the show is gone, or its player is out of the party) pays nothing (QA sweep, SRV-3)
		if won and partyOf[m] == party and WaveShow.active(arena) == members[1] then
			Analytics.because(m, "wave_pay")
			saves.apply(m, function(q)
				return (StationProgress.clear(q, level, true, pay[m].friend, StationConfig.WHEEL_OPEN))
			end)
		end
	end
	return true, nil
end

-- The votes are in (or their time is up): the party's boon is picked (WaveRuns.tally) and its next wave starts.
function settle(party: Party)
	local run = party.run
	if run.offer == nil or #party.members == 0 then
		return
	end
	local votes = {}
	for _, m in party.members do
		if party.votes[m] then
			table.insert(votes, party.votes[m])
		end
	end
	local id = WaveRuns.tally(run, votes)
	local picked, ok = WaveRuns.pick(run, id or "")
	if not ok then
		return
	end
	party.run, party.votes = picked, {}
	party.round += 1
	for _, m in party.members do -- everyone's HUD adds it to the run's stack; a party's also says which won the vote
		remotes.fx(m, "boon", { id = id, again = if picked.offer then picked.offer else nil })
	end
	if picked.offer then -- Twin Picks: the rest of the offer for a second pick (a party votes again)
		party.holdTo = os.clock() + HOLD_SECONDS
		if #party.members > 1 then
			local round = party.round
			task.delay(VOTE_SECONDS, function()
				if party.round == round then
					settle(party)
				end
			end)
		end
		return
	end
	if not waveFight(party.members[1], picked.wave, true) then
		-- they took too long and their arena is another's now: the run ends here, its pots paid
		for _, m in table.clone(party.members) do
			WaveShow.clear(m)
			bankRun(m, false)
			remotes.fx(m, "over", {})
			task.spawn(toPortal, m)
		end
	end
end

-- Vote for boon `id` from the run's offer (decision 0098). One player's vote picks it; a party's boon is
-- the one most of them vote for (decision 0108), once all have voted or VOTE_SECONDS after it was offered.
-- The next wave then starts.
local function pickBoon(player: Player, id: string): (boolean, string?)
	local party = partyOf[player]
	local offer = if party then party.run.offer else nil
	if party == nil or offer == nil or not table.find(offer, id) then
		return false, "boon"
	elseif saves.get(player) == nil then
		return false, "loading"
	end
	party.votes[player] = id
	party.holdTo = math.max(party.holdTo, os.clock() + VOTE_SECONDS + 2)
	if allVoted(party) then
		local wait = party.readyAt - os.clock()
		if wait > 0 then -- a skipped fight (decision 0048): the next wave waits for that fight's own time
			local round = party.round
			task.delay(wait, function()
				if party.round == round then
					settle(party)
				end
			end)
		else
			settle(party)
		end
		return true, nil
	end
	local voted, picks = 0, {}
	for _, m in party.members do
		voted += if party.votes[m] then 1 else 0
		if party.votes[m] then -- who voted for which (the avatar dots on the boon cards, STATION-160)
			table.insert(picks, { user = m.UserId, id = party.votes[m] })
		end
	end
	for _, m in party.members do
		remotes.fx(m, "votes", { voted = voted, of = #party.members, seconds = VOTE_SECONDS, picks = picks })
	end
	return true, nil
end

-- Open the next star chest (decision 0097).
local function openChest(player: Player): (boolean, string?)
	local p = today(player)
	if p == nil then
		return false, "loading"
	end
	local spec, code = StationRewards.nextChest(p)
	if spec == nil then
		return false, code
	end
	local items = StationRewards.resolve(p, spec)
	local animals, now = rollEggs(items), os.time()
	local ok, why = apply(player, function(q)
		return StationRewards.claimChest(q, items, animals, now)
	end)
	if ok then
		remotes.fx(player, "reward", { items = items })
	end
	return ok, why
end

-- Trading (decisions 0084, 0099): two players in this server swap animals. A trade lives here, not in the
-- saves. Each side puts in up to StationTrade.MAX of its own animals (not training, not locked). Any change
-- makes both unready, flashes the changed slot and holds Ready for StationTrade.READY_DELAY seconds. When
-- both are ready the window locks and both Confirm after StationTrade.CONFIRM_SECONDS. Then the server
-- checks both saves again, writes both sides to the ledger (TradeLedger), checks once more and applies both
-- with no yield between them. Trading opens at player level StationTrade.MIN_LEVEL, with at most
-- StationTrade.PER_DAY trades a day; a player can turn requests off or block someone for the session.
type Trade = {
	a: Player,
	b: Player,
	offer: { [Player]: { number } },
	ready: { [Player]: boolean },
	stage: string, -- "build" | "confirm"
	changedAt: number, -- os.clock() of the last change
	confirmAt: number, -- os.clock() from which Confirm is allowed
	confirmed: { [Player]: boolean },
	flash: { by: Player, id: number, at: number }?,
	committing: boolean,
}
local trades: { [Player]: Trade } = {}
local invites: { [Player]: { from: Player, at: number } } = {} -- by the player who was asked
local asked: { [Player]: { [Player]: number } } = {} -- when each player last asked each other one
local blocked: { [Player]: { [number]: boolean } } = {} -- UserIds each player has blocked this session
local INVITE_SECONDS = 30

local function partner(t: Trade, player: Player): Player
	return if t.a == player then t.b else t.a
end

local function pushTrade(t: Trade)
	local now = os.clock()
	for _, me in { t.a, t.b } do
		local them = partner(t, me)
		local theirs = {}
		local pt = saves.get(them)
		if pt then
			for _, a in StationTrade.copies(pt, t.offer[them]) do
				table.insert(theirs, {
					id = a.id,
					s = a.s,
					v = a.v,
					rainbow = a.rainbow,
					coat = a.coat,
					stats = a.stats,
					trained = a.trained,
				})
			end
		end
		local flash = t.flash
		local mine = saves.get(me)
		remotes.fx(me, "trade", {
			with = them.DisplayName,
			level = if pt then StationProgress.playerLevel(pt) else 0,
			traded = if pt then pt.trades.total else 0,
			mine = t.offer[me],
			theirs = theirs,
			ready = t.ready[me] == true,
			theyReady = t.ready[them] == true,
			stage = t.stage,
			readyIn = math.max(0, t.changedAt + StationTrade.READY_DELAY - now),
			confirmIn = math.max(0, t.confirmAt - now),
			confirmed = t.confirmed[me] == true,
			theyConfirmed = t.confirmed[them] == true,
			flash = if flash and now - flash.at < 5
				then { mine = flash.by == me, id = flash.id, left = 5 - (now - flash.at) }
				else nil,
			left = if mine then StationTrade.left(mine, os.time()) else 0,
		})
	end
end

local function closeTrade(t: Trade, why: string)
	trades[t.a], trades[t.b] = nil, nil
	for _, who in { t.a, t.b } do
		if who.Parent then
			remotes.fx(who, "trade", { closed = why })
		end
	end
end

-- Back to building: both unready, and Ready held a moment (after any change, or a failed confirm).
local function changed(t: Trade)
	t.ready[t.a], t.ready[t.b] = false, false
	t.stage, t.confirmed = "build", {}
	t.changedAt = os.clock()
end

local function names(list: { StationRules.Owned }): { string }
	local out = {}
	for _, a in list do
		table.insert(out, StationTrade.nameOf(a))
	end
	return out
end

local function finishTrade(t: Trade): (boolean, string?)
	local pa, pb = saves.get(t.a), saves.get(t.b)
	if pa == nil or pb == nil then
		closeTrade(t, "failed")
		return false, "loading"
	end
	local giveA, giveB = table.clone(t.offer[t.a]), table.clone(t.offer[t.b])
	local getA, getB = StationTrade.copies(pb, giveB), StationTrade.copies(pa, giveA)
	local id = HttpService:GenerateGUID(false)
	local now = os.time()
	local sideA: StationTrade.Side =
		{ id = id, with = t.b.DisplayName, give = giveA, get = getA, gave = names(getB), got = names(getA) }
	local sideB: StationTrade.Side =
		{ id = id, with = t.a.DisplayName, give = giveB, get = getB, gave = names(getA), got = names(getB) }
	-- every check on copies first: neither save changes unless both can
	local function check(): string?
		local qa, qb = saves.get(t.a), saves.get(t.b)
		if qa == nil or qb == nil or trades[t.a] ~= t then
			return "trade_none"
		end
		for _, q in { qa, qb } do
			local can, code = StationTrade.canTrade(StationProgress.sanitize(q, now), now)
			if not can then
				return code
			end
		end
		local _, okA, codeA = StationTrade.commit(StationProgress.sanitize(qa, now), sideA, now)
		local _, okB, codeB = StationTrade.commit(StationProgress.sanitize(qb, now), sideB, now)
		return if okA and okB then nil else (codeA or codeB)
	end
	local code = check()
	if code then
		changed(t)
		pushTrade(t)
		return false, code
	end
	-- the ledger, so a crash between the two saves is finished at the next login (decision 0099). With
	-- both saves offline (Studio) nothing persists, so there is nothing to protect; a mix is refused.
	local onlineA, onlineB = saves.isOnline(t.a), saves.isOnline(t.b)
	if onlineA ~= onlineB then
		changed(t)
		pushTrade(t)
		return false, "trade_saving"
	end
	t.committing = true
	if onlineA then
		local wroteA = TradeLedger.write(t.a.UserId, sideA, now)
		local wroteB = wroteA and TradeLedger.write(t.b.UserId, sideB, now)
		code = if wroteA and wroteB then check() else "trade_store"
		if code then
			t.committing = false
			if wroteA then -- best effort: a side left in the ledger is never applied once cancelled
				task.spawn(TradeLedger.cancel, t.a.UserId, id)
			end
			if wroteB then
				task.spawn(TradeLedger.cancel, t.b.UserId, id)
			end
			if trades[t.a] == t then
				changed(t)
				pushTrade(t)
			end
			return false, code
		end
	end
	-- both applies, with no yield between them
	saves.apply(t.a, function(q)
		return (StationTrade.commit(q, sideA, now))
	end)
	saves.apply(t.b, function(q)
		return (StationTrade.commit(q, sideB, now))
	end)
	closeTrade(t, "done")
	remotes.fx(t.a, "trade_done", { got = sideA.got, gave = sideA.gave, with = sideA.with })
	remotes.fx(t.b, "trade_done", { got = sideB.got, gave = sideB.gave, with = sideB.with })
	return true, nil
end

-- At login: finish any trade the ledger has for the player that their save never got (decision 0099).
local function healTrades(player: Player)
	if not saves.isOnline(player) then
		return
	end
	local list = TradeLedger.read(player.UserId)
	local now = os.time()
	for _, e in list or {} do
		local at = if type(e) == "table" and type(e.at) == "number" then e.at else 0
		local p = saves.get(player)
		if p == nil then
			return
		end
		if
			type(e.id) == "string"
			and not e.cancelled
			and now - at < StationTrade.HEAL_SECONDS
			and not StationTrade.has(p, e.id)
		then
			local side: StationTrade.Side = {
				id = e.id,
				with = tostring(e.with or "?"),
				give = if type(e.give) == "table" then e.give else {},
				get = if type(e.get) == "table" then e.get else {},
				gave = if type(e.gave) == "table" then e.gave else {},
				got = if type(e.got) == "table" then e.got else {},
			}
			local _, ok, code = StationTrade.commit(StationProgress.sanitize(p, now), side, at)
			if ok then
				saves.apply(player, function(q)
					return (StationTrade.commit(q, side, at))
				end)
				print(`[TradeLedger] finished trade {e.id} for {player.UserId}`)
			else
				warn(`[TradeLedger] trade {e.id} for {player.UserId} cannot be finished ({code}); check it by hand`)
			end
		end
	end
end

local router = Router.new({
	ready = function(player)
		return saves ~= nil and saves.isLoaded(player)
	end,
	actions = {
		profile = {
			args = {},
			handler = function(player)
				local p = saves.get(player)
				remotes.fx(player, "profile", if p then StationProgress.public(p) else nil)
				return true
			end,
		},
		buy = { args = { Payload.enum(ids(StationConfig.EGGS)) }, handler = buy },
		-- the hatch scene has shown its animal: it may stand in the pen now
		seen = {
			args = {},
			handler = function(player)
				local i = ranchOf(player)
				if i and unseen[i] then
					unseen[i] = nil
					resyncHerd(i)
				end
				return true
			end,
		},
		-- the planners and the daily wheel (decision 0094): count today, claim, spin
		rewards = {
			args = {},
			handler = function(player)
				local now = os.time()
				return apply(player, function(q)
					return StationRewards.visit(q, now), true, nil
				end)
			end,
		},
		claim_week = { args = {}, handler = rewardWeek },
		claim_month = { args = { Payload.int({ min = 1, max = 31 }) }, handler = rewardMonth },
		spin = { args = {}, handler = spinWheel },
		fish_cast = { args = {}, handler = castLine },
		fish_land = { args = {}, handler = landCatch },
		-- the training grounds' games and the Fossil Dig (decision 0180)
		play_start = { args = { Payload.enum(ids(StationConfig.STATIONS)) }, handler = playStart },
		play_end = { args = { Payload.string({ max = 6000, pattern = "^[%d:,]*$" }) }, handler = playEnd },
		brood_start = { args = { Payload.int({ min = 1, max = 100 }) }, handler = broodStart },
		brood_end = { args = { Payload.string({ max = 1500, pattern = "^[%d:,]*$" }) }, handler = broodEnd },
		dig_start = { args = {}, handler = digStart },
		dig_cell = {
			args = {
				Payload.int({ min = 1, max = DigRules.W * DigRules.H }),
				Payload.enum({ "brush", "pick", "hammer" }),
			},
			handler = digCell,
		},
		trade_ask = {
			args = { Payload.int({ min = 1, max = 1e12 }) },
			handler = function(player, userId: number)
				local target = Players:GetPlayerByUserId(userId)
				local mine, theirs = saves.get(player), if target then saves.get(target) else nil
				if not StationTrade.ON then
					return false, "trade_closed"
				elseif target == nil or target == player or mine == nil or theirs == nil then
					return false, "trade_nobody"
				elseif not mayTrade(player) then -- Roblox's rules for this player (QA sweep, REL-8)
					return false, "trade_policy"
				elseif not mayTrade(target) then -- (said as "not taking requests": their rules are their own)
					return false, "trade_off"
				end
				local can, code = StationTrade.canTrade(mine, os.time())
				if not can then
					return false, code
				elseif not (StationTrade.canTrade(theirs, os.time())) then
					return false, "trade_their_level"
				elseif theirs.trades.off or (blocked[target] and blocked[target][player.UserId]) then
					return false, "trade_off"
				elseif trades[player] or trades[target] then
					return false, "trade_busy"
				end
				asked[player] = asked[player] or {}
				local last = asked[player][target]
				if last and os.clock() - last < StationTrade.ASK_GAP then
					return false, "trade_ask_wait"
				end
				asked[player][target] = os.clock()
				invites[target] = { from = player, at = os.clock() }
				remotes.fx(target, "trade_invite", { from = player.UserId, name = player.DisplayName })
				return true, nil
			end,
		},
		trade_answer = {
			args = { Payload.int({ min = 1, max = 1e12 }), Payload.boolean() },
			handler = function(player, userId: number, yes: boolean)
				local invite = invites[player]
				if
					invite == nil
					or invite.from.UserId ~= userId
					or invite.from.Parent == nil
					or os.clock() - invite.at > INVITE_SECONDS
				then
					return false, "trade_expired"
				end
				invites[player] = nil
				if not yes then
					remotes.fx(invite.from, "trade", { closed = "declined" })
					return true, nil
				elseif trades[player] or trades[invite.from] then
					return false, "trade_busy"
				end
				local mine = saves.get(player)
				local can, code = if mine then StationTrade.canTrade(mine, os.time()) else false, "loading"
				if not can then
					return false, code
				end
				local t: Trade = {
					a = invite.from,
					b = player,
					offer = { [invite.from] = {}, [player] = {} },
					ready = {},
					stage = "build",
					changedAt = os.clock(),
					confirmAt = 0,
					confirmed = {},
					flash = nil,
					committing = false,
				}
				trades[t.a], trades[t.b] = t, t
				pushTrade(t)
				return true, nil
			end,
		},
		trade_put = {
			args = { Payload.int({ min = 1, max = 1e12 }) },
			handler = function(player, id: number)
				local t, p = trades[player], saves.get(player)
				if t == nil or p == nil then
					return false, "trade_none"
				elseif t.stage ~= "build" or t.committing then
					return false, "trade_confirming"
				end
				local offer, ok, code = StationTrade.toggle(p, t.offer[player], id)
				if not ok then
					return false, code
				end
				t.offer[player] = offer
				t.flash = { by = player, id = id, at = os.clock() }
				changed(t) -- any change: both look again
				pushTrade(t)
				return true, nil
			end,
		},
		trade_ready = {
			args = {},
			handler = function(player)
				local t = trades[player]
				if t == nil then
					return false, "trade_none"
				elseif t.stage ~= "build" or t.committing then
					return false, "trade_confirming"
				elseif #t.offer[t.a] + #t.offer[t.b] == 0 then
					return false, "trade_empty"
				elseif not t.ready[player] and os.clock() < t.changedAt + StationTrade.READY_DELAY then
					return false, "trade_wait"
				end
				t.ready[player] = not t.ready[player]
				if t.ready[t.a] and t.ready[t.b] then -- the window locks: both look at the summary first
					t.stage, t.confirmAt, t.confirmed = "confirm", os.clock() + StationTrade.CONFIRM_SECONDS, {}
				end
				pushTrade(t)
				return true, nil
			end,
		},
		trade_confirm = {
			args = {},
			handler = function(player)
				local t = trades[player]
				if t == nil then
					return false, "trade_none"
				elseif t.stage ~= "confirm" or t.committing then
					return false, "trade_none"
				elseif os.clock() < t.confirmAt then
					return false, "trade_wait"
				end
				t.confirmed[player] = true
				if t.confirmed[t.a] and t.confirmed[t.b] then
					return finishTrade(t)
				end
				pushTrade(t)
				return true, nil
			end,
		},
		trade_cancel = {
			args = {},
			handler = function(player)
				local t = trades[player]
				if t and not t.committing then
					closeTrade(t, "cancelled")
				end
				return true, nil
			end,
		},
		-- music and effects volume, and mute (decision 0122)
		sound = {
			args = { Payload.int({ min = 0, max = 10 }), Payload.int({ min = 0, max = 10 }), Payload.boolean() },
			handler = function(player, music: number, effects: number, mute: boolean)
				return apply(player, function(p)
					return StationProgress.setSound(p, music, effects, mute)
				end)
			end,
		},
		-- the Wheel's access settings (decision 0199, P14b): the QTE assist and reduce flashing, each on or off. The judge
		-- reads the assist from the save, never from anything the client sends with a round.
		access = {
			args = { Payload.boolean(), Payload.boolean() },
			handler = function(player, assist: boolean, calm: boolean)
				return apply(player, function(p)
					return StationProgress.setAccess(p, assist, calm)
				end)
			end,
		},
		-- a notice is read (decision 0150): the letter in the corner stops calling for it
		notice = {
			args = { Payload.enum(StationNotices.ids()) },
			handler = function(player, id: string)
				return apply(player, function(p)
					return StationProgress.readNotice(p, id)
				end)
			end,
		},
		-- requests off or on (saved), and blocking a player for this session (decision 0099)
		trade_off = {
			args = { Payload.boolean() },
			handler = function(player, off: boolean)
				return apply(player, function(p)
					return StationTrade.setOff(p, off)
				end)
			end,
		},
		trade_block = {
			args = { Payload.int({ min = 1, max = 1e12 }) },
			handler = function(player, userId: number)
				blocked[player] = blocked[player] or {}
				blocked[player][userId] = true
				local invite = invites[player]
				if invite and invite.from.UserId == userId then
					invites[player] = nil
				end
				return true, nil
			end,
		},
		-- lock an animal so it can never go in a trade, or unlock it
		lock = {
			args = { Payload.int({ min = 1, max = 1e12 }) },
			handler = function(player, id: number)
				return apply(player, function(p)
					return StationTrade.lock(p, id)
				end)
			end,
		},
		-- release an animal for a few coins, or fuse four of one into the next coat tier (decision 0112)
		release = {
			args = { Payload.int({ min = 1, max = 1e12 }) },
			handler = function(player, id: number)
				return apply(player, function(p)
					return StationProgress.release(p, id)
				end)
			end,
		},
		fuse = {
			args = {
				Payload.int({ min = 1, max = 1e12 }),
				Payload.int({ min = 1, max = 1e12 }),
				Payload.int({ min = 1, max = 1e12 }),
				Payload.int({ min = 1, max = 1e12 }),
			},
			handler = function(player, a: number, b: number, c: number, d: number)
				local save, first = saves.get(player), nil
				if save then
					_, first = StationProgress.find(save, a)
				end
				if first == nil then
					return false, "animal"
				end
				local next = StationProgress.COAT_TIERS[StationProgress.coatTier(first) + 1]
				if next == nil then
					return false, "fuse_top"
				end
				local coat = next[math.random(1, #next)] -- the server picks which coat of the tier
				return apply(player, function(p)
					return StationProgress.fuse(p, { a, b, c, d }, coat)
				end)
			end,
		},
		team = {
			args = { Payload.int({ min = 1, max = 1e12 }) },
			handler = function(player, id: number)
				-- the team that fights is the team that is paid: no changes under a live battle (QA sweep, ECO-15)
				if Rumble.has(player) then
					return false, "in_battle"
				end
				return apply(player, function(p)
					return StationProgress.toggleTeam(p, id)
				end)
			end,
		},
		-- animal `id` in for team member `out` (a hatch's "Swap into my team"): one change, refused as `team` is
		swap = {
			args = { Payload.int({ min = 1, max = 1e12 }), Payload.int({ min = 1, max = 1e12 }) },
			handler = function(player, id: number, out: number)
				if Rumble.has(player) then
					return false, "in_battle"
				end
				return apply(player, function(p)
					return StationProgress.swapTeam(p, id, out)
				end)
			end,
		},
		train = {
			args = { Payload.int({ min = 1, max = 1e12 }), Payload.enum(ids(StationConfig.STATIONS)) },
			handler = function(player, id: number, stationId: string)
				local now, battling = os.time(), Rumble.has(player)
				return apply(player, function(p)
					if battling and (table.find(p.team, id) or p.titan == id) then -- (it would leave the team)
						return p, false, "in_battle"
					end
					local q, ok, code = StationProgress.train(p, id, stationId, now)
					if ok and StationIntro.step(q) == "train" then
						q = StationIntro.hurry(q, id, now)
					end
					return q, ok, code
				end)
			end,
		},
		stop = {
			args = { Payload.int({ min = 1, max = 1e12 }) },
			handler = function(player, id: number)
				-- shortcut: every stop is refused in a battle, also of an animal that would not walk back on to the
				-- team, upgrade if a menu ever opens during a battle
				if Rumble.has(player) then
					return false, "in_battle"
				end
				local now = os.time()
				return apply(player, function(p)
					return StationProgress.stop(p, id, now)
				end)
			end,
		},
		-- an animal family finished (decision 0178): `s` is its species
		claim_family = {
			args = { Payload.string({ max = 24 }) },
			handler = function(player, s: string)
				local p = today(player)
				if p == nil then
					return false, "loading"
				end
				return claimReward(player, p, StationRewards.FAMILY, function(q, items, animals, now)
					return StationRewards.claimFamily(q, s, items, animals, now)
				end)
			end,
		},
		redeem = {
			args = { Payload.string({ max = 64 }) },
			cost = 4, -- guessing is slow: about a try a second
			handler = function(player, text: string)
				local p = today(player)
				if p == nil then
					return false, "loading"
				end
				local key = StationRewards.codeKey(text)
				local gift = if key then Codes.find(key, LiveConfig.latest("codes")) else nil
				if key == nil or gift == nil then
					return false, "code_unknown"
				end
				return claimReward(player, p, gift :: any, function(q, items, animals, now)
					return StationRewards.redeem(q, key, items, animals, now)
				end)
			end,
		},
		-- start hatching the egg at this place in the player's list, or open it when it is done
		hatch = {
			args = { Payload.int({ min = 1, max = 100 }) },
			handler = function(player, k: number)
				local now = os.time()
				return apply(player, function(p)
					return StationProgress.start(p, k, now)
				end)
			end,
		},
		open = {
			args = { Payload.int({ min = 1, max = 100 }) },
			handler = function(player, k: number)
				local p = saves.get(player)
				if p == nil then
					return false, "loading"
				end
				local now = os.time()
				local _, ok, code, born = StationProgress.crack(StationProgress.sanitize(p, now), k, now) -- on a copy
				if not ok or born == nil then
					return false, code
				end
				local nth, hatching = 0, 0 -- its place among the hatching eggs, and how many hatch
				for j, e in p.eggs do
					hatching += if e.since then 1 else 0
					nth += if j <= k and e.since then 1 else 0
				end
				-- read now (the profile is changed in place below); a starter egg's scene spins the starter table
				local eggId = if p.eggs[k].quick then StationConfig.STARTER_EGG.id else p.eggs[k].egg
				local i = ranchOf(player)
				if i then -- its own nest is free from now on (the others keep theirs)
					table.remove(nestList(i, hatching), nth)
				end
				local newId = (born :: any).id :: number
				if i then
					unseen[i] = unseen[i] or {}
					unseen[i][newId] = true
					task.delay(HOLD_MAX, function()
						if unseen[i] and unseen[i][newId] then
							unseen[i][newId] = nil
							resyncHerd(i)
						end
					end)
				end
				saves.apply(player, function(q)
					return (StationIntro.settle((StationProgress.crack(q, k, now))))
				end)
				remotes.fx(player, "hatched", {
					s = born.s,
					v = born.v,
					stats = born.stats,
					trained = born.trained,
					rainbow = born.rainbow,
					coat = born.coat,
					egg = eggId, -- the client's HatchSpin scene; nothing hatches in the world (decision 0153)
				})
				-- an epic or rarer hatch, or any coat, is announced to the server (SHANNON, 2026-11-24)
				local rank = table.find(StationConfig.RARITIES, StationRules.rarity(born :: any)) or 0
				if rank >= (table.find(StationConfig.RARITIES, "epic") or 99) or born.coat then
					local what = Format.a(`{StationRules.rarity(born :: any)} {StationTrade.nameOf(born :: any)}`) -- (HUD-25)
					for _, other in Players:GetPlayers() do
						if other ~= player then
							remotes.fx(other, "announce", { who = player.DisplayName, what = what })
						end
					end
				end
				return true, nil
			end,
		},
		-- the admin menu: `look` stands the k-th animal or foe (0 = all of them) before the admin
		look = {
			args = { Payload.int({ min = 0, max = 100 }) },
			handler = function(player, k: number)
				if not isAdmin(player) or (k ~= 0 and LOOKS[k] == nil) then
					return false, "admin"
				end
				standBefore(player, if k == 0 then LOOKS else { LOOKS[k] })
				return true, nil
			end,
		},
		-- the admin menu (decisions 0049, 0058; coats and levels SHANNON, 2026-11-27): add the k-th animal of `LOOKS`
		-- (never a foe) to the admin's own ranch with every stat at `level`, in coat `coat` ("none" or a coat id)
		admin_add = {
			args = {
				Payload.int({ min = 1, max = 100 }),
				Payload.int({ min = 1, max = StationConfig.MAX_LEVEL }),
				Payload.enum(ADMIN_COATS),
			},
			handler = function(player, k: number, level: number, coat: string)
				local look = LOOKS[k]
				if not isAdmin(player) or look == nil or look.s == nil then
					return false, "admin"
				end
				return apply(player, function(p)
					local q, ok, code =
						StationProgress.give(p, look.s :: string, look.v, level, if coat == "none" then nil else coat)
					return q, ok, code
				end)
			end,
		},
		-- admin: `count` eggs of `egg` into the admin's own egg storage (or waiting when it is full)
		admin_egg = {
			args = { Payload.enum(ADMIN_EGGS), Payload.int({ min = 1, max = 10 }) },
			handler = function(player, egg: string, count: number)
				local p = saves.get(player)
				if not isAdmin(player) or p == nil then
					return false, "admin"
				end
				local items =
					StationRewards.resolve(StationProgress.sanitize(p, os.time()), { egg = egg, eggs = count })
				local animals, now = rollEggs(items), os.time()
				return apply(player, function(q)
					return StationRewards.grant(q, items, animals, nil, now)
				end)
			end,
		},
		-- admin: every egg hatching now is ready to open
		admin_skip = {
			args = {},
			handler = function(player)
				if not isAdmin(player) then
					return false, "admin"
				end
				local now = os.time()
				return apply(player, function(p)
					return StationProgress.skipHatching(p, now)
				end)
			end,
		},
		look_anim = {
			args = { Payload.enum({ "idle", "walk", "attack", "magic", "hit", "die" }) },
			handler = function(player, anim: string)
				if not isAdmin(player) then
					return false, "admin"
				end
				-- an attack or power move replays until another button is pressed, to watch it again and again
				local run = (lookRuns[player] or 0) + 1
				lookRuns[player] = run
				local function playAll()
					for _, model in looks(player):GetChildren() do
						Creatures.play(model :: Model, anim)
					end
				end
				playAll()
				if anim == "attack" or anim == "magic" then
					task.spawn(function()
						while true do
							task.wait(Creatures.LENGTH[anim] + 0.4)
							if player.Parent == nil then
								lookRuns[player] = nil
								return
							elseif lookRuns[player] ~= run then
								return
							end
							playAll()
						end
					end)
				end
				return true, nil
			end,
		},
		look_clear = {
			args = {},
			handler = function(player)
				if not isAdmin(player) then
					return false, "admin"
				end
				lookRuns[player] = (lookRuns[player] or 0) + 1 -- stops a looping move
				looks(player):ClearAllChildren()
				WaveShow.clear(player)
				return true, nil
			end,
		},
		-- fight wave `n` with the player's own team, and everyone's in the wave portal (decision 0108);
		-- `wave_done` leaves the fight
		wave = {
			args = { Payload.int({ min = 1, max = 1e6 }) },
			handler = waveFight,
		},
		-- fire the power attack of the animal in team slot `n` (decision 0092), with a mash's presses (0106)
		power = {
			-- presses -1 (BattleRules.FAILED): the press was messed up, the power spent on a plain hit
			args = { Payload.int({ min = 1, max = 4 }), Payload.optional(Payload.int({ min = -1, max = 30 })) },
			handler = WaveShow.power,
		},
		-- the clicks since the client last sent: each a strike (decision 0106); half a token, so clicking
		-- never starves power and shield. `aim`: the foe they were on, by slot (BattleRules: Tap.aim)
		strike = {
			args = { Payload.int({ min = 1, max = 20 }), Payload.optional(Payload.int({ min = 1, max = 200 })) },
			cost = 0.5,
			handler = WaveShow.strike,
		},
		-- raise the team's shield (decision 0097)
		shield = { args = {}, handler = WaveShow.shield },
		-- the Breach (decision 0148): a player's taps on the boss since their last batch, half a token like a wave's
		breach_tap = { args = { Payload.int({ min = 1, max = 20 }) }, cost = 0.5, handler = Breach.tap },
		-- admin: the Breach comes in ten seconds, to try it without waiting for the hour
		-- Rumble Turns (decision 0161): the greybox of the turn-based team battle, admins only while it is one.
		-- `items` are two ITEMS ids ("pods,horn"), and a test team's name to field it in place of the admin's own
		-- ("pods,horn,pharaohs"); the plan and grades are RumbleRules' strings, checked there.
		rumble_start = {
			args = { Payload.string({ max = 40 }) },
			handler = function(player, items: string)
				if not isAdmin(player) then
					return false, "admin"
				elseif partyOf[player] then
					return false, "in_run"
				end
				local p = saves.get(player)
				local test = WaveShow.asked(items)
				local team = if p and not test
					then StationProgress.fighters(StationProgress.sanitize(p, os.time()))
					else {}
				if #team == 0 then -- a test team asked for, or no team yet: the strongest test team
					team = WaveShow.team(test or "mythics")
				end
				local titan = nil
				for i, a in team do
					if StationRules.role(a) == "titan" then
						titan = i
					end
				end
				rumbleOut(player)
				WaveShow.clear(player)
				local a = freeArena(nil)
				if a == nil then
					return false, "busy"
				end
				makeWay(a, { player })
				-- the test: foes sized from the team, the test deck, nothing locked, at the stage asked for
				-- ("pods,horn,7"; decisions 0166 and 0167)
				return Rumble.start(player, team, titan, rumbleItems(items), a, function(payload)
					remotes.fx(player, "rumble", payload)
				end, { stage = tonumber(string.match(items, "%d+")) })
			end,
		},
		-- The Wheel Duel stage preview (decision 0199, P4): admins only. The admin's own team (else the strongest test
		-- team) and `n` of region `stage`'s foes, the region's boss first and the rest its guards when `boss` is 1,
		-- stand in a free arena with nothing behind them: no battle, nothing pressed, paid or saved, and no
		-- RumbleCampaign. LEAVE is rumble_leave; an idle preview ends as an idle battle does.
		wheel_stage = {
			args = {
				Payload.int({ min = 1, max = #RumbleData.STAGES }),
				Payload.int({ min = 1, max = 3 }),
				Payload.int({ min = 0, max = 1 }),
			},
			handler = function(player, stage: number, n: number, boss: number)
				if not isAdmin(player) then
					return false, "admin"
				elseif partyOf[player] then
					return false, "in_run"
				end
				local p = saves.get(player)
				local team = if p then StationProgress.fighters(StationProgress.sanitize(p, os.time())) else {}
				if #team == 0 then
					team = WaveShow.team("mythics")
				end
				local titan = nil
				for i, a in team do
					if StationRules.role(a) == "titan" then
						titan = i
					end
				end
				local region = RumbleData.STAGES[stage]
				local pool = region.pools[#region.pools]
				local foes = {}
				for i = 1, n do
					if boss == 1 and i == 1 then
						table.insert(foes, { id = region.boss, boss = true })
					else
						table.insert(foes, { id = pool[(i - 1) % #pool + 1] })
					end
				end
				rumbleOut(player)
				WaveShow.clear(player)
				local a = freeArena(nil)
				if a == nil then
					return false, "busy"
				end
				makeWay(a, { player })
				return Rumble.wheel(player, team, titan, foes, a, function(payload)
					remotes.fx(player, "wheel", payload)
				end)
			end,
		},
		-- A round on the stage preview is under way (P5): the client reports it every minute or so, and the idle sweep
		-- leaves the preview alone; `begun` (1) is the first report, as the round starts. Admins until
		-- StationConfig.WHEEL_OPEN, and only while a preview is up.
		wheel_beat = {
			args = { Payload.optional(Payload.int({ min = 0, max = 1 })) },
			handler = function(player, begun: number?)
				if not (StationConfig.WHEEL_OPEN or isAdmin(player)) then
					return false, "admin"
				elseif not Rumble.beat(player, begun == 1) then
					return false, "none"
				end
				return true, nil
			end,
		},
		-- A person's input to the round on their stage preview (decision 0199, P6): its count `seq` and the wire of
		-- `WheelJudge.encode` (a kind, a number, a text). The server judges it (rule 4): taken, the judge's answer
		-- comes on the "wheel" message with the `seq`; refused, the reason comes back and the round is over. Admins until StationConfig.WHEEL_OPEN.
		wheel_input = {
			args = {
				Payload.int({ min = 1, max = 1e6 }),
				Payload.enum(WheelJudge.KINDS),
				Payload.number({ min = 0, max = 1e6 }),
				Payload.string({ max = WheelJudge.TEXT_MAX }),
			},
			handler = function(player, seq: number, kind: string, num: number, text: string)
				if not (StationConfig.WHEEL_OPEN or isAdmin(player)) then
					return false, "admin"
				end
				return Rumble.wheelInput(player, seq, kind, num, text)
			end,
		},
		-- The Wheel Duel campaign (decision 0199, P10b): region `stage` with the player's own team, a level at a time on the
		-- stage preview's stage, or the run kept for it (`fresh` 1 starts it over). Each fight is judged by the server
		-- (wheel_input) and pays the card campaign's bank and settle (WheelPay, wheelStep). LEAVE is rumble_leave: backing
		-- out of a level drops the run, between two levels it is kept; an idle or late stage keeps it for an hour. Admins
		-- until StationConfig.WHEEL_OPEN; an admin may start a region the save has not opened and, without a team, with the
		-- test team (such a fight banks nothing the save has not opened).
		wheel_campaign = {
			args = {
				Payload.int({ min = 1, max = #RumbleData.STAGES }),
				Payload.optional(Payload.int({ min = 0, max = 1 })),
			},
			handler = function(player, stage: number, fresh: number?)
				local admin = isAdmin(player)
				if not (StationConfig.WHEEL_OPEN or admin) then
					return false, "admin"
				elseif partyOf[player] then
					return false, "in_run"
				end
				local save, now = saves.get(player), os.time()
				if save == nil then
					return false, "loading"
				end
				local copy = StationProgress.sanitize(save, now)
				local at = StationIntro.step(copy)
				if at ~= nil and at ~= "map" then -- (decision 0170: the tutorial first)
					return false, "tutorial"
				end
				local ok, why = RumbleCampaign.canStart(copy, stage)
				if not ok and not (admin and (why == "closed" or why == "no_team")) then
					return false, why
				end
				-- Only after the checks above: a refused start leaves the stage and its run as they were
				rumbleOut(player)
				local team = StationProgress.fighters(copy)
				if #team == 0 then -- (only an admin gets here without a team: the strongest test team)
					team = WaveShow.team("mythics")
				end
				local titan = nil
				for i, a in team do
					if StationRules.role(a) == "titan" then
						titan = i
					end
				end
				WaveShow.clear(player)
				local a = freeArena(nil)
				if a == nil then
					return false, "busy"
				end
				makeWay(a, { player })
				local started, no = Rumble.wheelCampaign(player, team, titan, stage, a, function(payload)
					remotes.fx(player, "wheel", payload)
				end, wheelStep, fresh == 1, toPortal, ReelCards.owned(copy.reels, copy.cards), copy.assist)
				if started then -- (as the card campaign's start does: the tutorial's map step is done, and the funnel's battle)
					if at == "map" then
						Analytics.because(player, "intro")
						apply(player, StationIntro.advance)
					end
					Analytics.step(player, Analytics.BATTLE)
				end
				return started, no
			end,
		},
		-- The Wheel's lesson (decision 0199, P13c): the Professor's scripted fight, which cannot be lost, on the Wheel stage.
		-- Admins only: everyone else reaches it through `intro` (a new player's battle, a player who is owed it, a replay)
		-- once StationConfig.WHEEL_OPEN. Before then a win saves nothing (`wheelStep`), so an admin may test it as often as
		-- they like.
		wheel_lesson = {
			args = {},
			handler = function(player)
				if not isAdmin(player) then
					return false, "admin"
				end
				return introWheel(player)
			end,
		},
		-- The Wheel's daily bounty (decision 0199, P12c): today's level of the highest region the player may start, under
		-- the day's twist, with their own team, once a day; winning it claims the card bounty's prize. It reads and writes
		-- no campaign progress and no kept run. Admins until StationConfig.WHEEL_OPEN.
		wheel_bounty = {
			args = {},
			handler = function(player)
				return wheelAside(player, false)
			end,
		},
		-- The Wheel's weekly tower (decision 0199, P12c): the ten floors of the region under the highest the player may
		-- start, one climb with their own team (a loss ends it, `wheel_next` takes the next floor); each floor won pays
		-- what the card tower's floors do. It reads and writes no campaign progress and no kept run. Admins until
		-- StationConfig.WHEEL_OPEN.
		wheel_tower = {
			args = {},
			handler = function(player)
				return wheelAside(player, true)
			end,
		},
		-- The next level of the Wheel campaign stage the player is on, once the one just fought is over: the run goes on,
		-- or a lost or cleared region starts again at level 1 (decision 0199, P10b). A tower's next floor too, and
		-- refused ("over") after a bounty or a climb that has ended (P12c).
		wheel_next = {
			args = {},
			handler = function(player)
				if not (StationConfig.WHEEL_OPEN or isAdmin(player)) then
					return false, "admin"
				end
				local save = saves.get(player)
				if save == nil then
					return false, "loading"
				end
				-- (the reel cards worn and the QTE assist are the save's as they are now, read here: nothing of them comes from
				-- the client)
				local copy = StationProgress.sanitize(save, os.time())
				return Rumble.wheelNext(player, ReelCards.owned(copy.reels, copy.cards), copy.assist)
			end,
		},
		-- Rumble Turns' campaign (decision 0167): region `stage` with the player's own team, or the run kept for it;
		-- `items` as rumble_start's ("pods,horn"). Everyone since StationConfig.RUMBLE_OPEN (true); admins always.
		rumble_campaign = {
			args = {
				Payload.int({ min = 1, max = #RumbleData.STAGES }),
				Payload.optional(Payload.string({ max = 40 })),
			},
			handler = function(player, stage: number, items: string?)
				return campaignStart(player, stage, rumbleItems(items or ""))
			end,
		},
		-- The daily bounty (decision 0174): today's level with the player's own team and no items.
		rumble_bounty = {
			args = {},
			handler = function(player)
				return campaignStart(player, 0, {}, StationRewards.day(os.time()))
			end,
		},
		-- The weekly tower (decision 0179): every region in one run with the player's own team and no items.
		rumble_tower = {
			args = {},
			handler = function(player)
				return campaignStart(player, 0, {}, nil, true)
			end,
		},
		-- The server judges the presses (decision 0168, batch 3; rule 4): `rumble_turn` brings only the plan and opens
		-- the turn's press phase, the Press event below brings each ring's opening and each key with its time, and
		-- `rumble_done` closes the phase open now (the turn's presses or the Legion's dodges) once the client has sent
		-- `sent` messages on that event: refused "early" until they are all here and the server's clock says every
		-- ring has run. No request carries a grade.
		rumble_turn = {
			args = { Payload.string({ max = 200 }) },
			handler = function(player, planText: string)
				local plan = RumbleRules.decode(planText)
				if plan == nil then
					return false, "payload"
				end
				return Rumble.turn(player, plan)
			end,
		},
		rumble_done = { args = { Payload.int({ min = 0, max = 100000 }) }, handler = Rumble.done },
		rumble_pick = {
			args = { Payload.string({ max = 20 }) },
			handler = function(player, idsText: string)
				local picked = {}
				for d in string.gmatch(idsText, "%d+") do
					table.insert(picked, tonumber(d) :: number)
				end
				local boon = if idsText == "heal" then idsText else nil
				local ok, why = Rumble.pick(player, picked, boon)
				if ok then -- the next level has begun: a campaign run is kept from here
					campaignKeep(player)
				end
				return ok, why
			end,
		},
		rumble_again = {
			args = {},
			handler = function(player)
				local b = Rumble.battle(player)
				if b == nil or not b.campaign then
					return Rumble.again(player)
				elseif b.phase ~= "lost" and b.phase ~= "cleared" then
					return false, "phase"
				elseif b.bounty then -- (today's bounty, which a new day may have changed)
					return campaignStart(player, 0, {}, StationRewards.day(os.time()))
				elseif b.tower then
					return campaignStart(player, 0, {}, nil, true)
				end
				-- a campaign run starts again through Start: the save's cards and locks as they are now
				local items = {}
				for _, it in b.items do
					table.insert(items, it.id)
				end
				return campaignStart(player, b.stage, items)
			end,
		},
		rumble_speed = { args = { Payload.int({ min = 1, max = 3 }) }, handler = Rumble.speed },
		rumble_leave = {
			args = {},
			handler = function(player)
				if Rumble.has(player) then
					-- between two levels (the card pick) the run is kept, as when the player leaves the game there: the
					-- next level waits for the hour (QA sweep, PLAY-32). Anywhere else LEAVE is backing out.
					local b = Rumble.battle(player)
					if b and b.campaign and b.phase == "pick" then
						campaignKeep(player)
						Rumble.stop(player)
					else
						rumbleOut(player)
					end
					toPortal(player)
				end
				return true, nil
			end,
		},
		breach_now = {
			args = {},
			handler = function(player)
				if not isAdmin(player) then
					return false, "admin"
				end
				return Breach.now()
			end,
		},
		-- pick a boon after a won wave in a run; it starts the next wave (decision 0098)
		boon = {
			args = { Payload.enum(ids(WaveRuns.BOONS)) }, -- every boon (decision 0120)
			handler = pickBoon,
		},
		claim_chest = { args = {}, handler = openChest },
		-- skip the rest of the fight's replay (decision 0048): the result shows at once and the run goes on
		wave_skip = { args = {}, handler = WaveShow.skip },
		wave_done = {
			args = {},
			handler = function(player)
				WaveShow.clear(player) -- reports a fight still on, then the run is banked
				bankRun(player, false)
				toPortal(player)
				return true, nil
			end,
		},
		-- teleport the player to their own ranch (leaving a fight, if they are in one)
		-- `k`: to the player's own training ground `k` instead of the gate (QA sweep, PLAY-38: a 30 to 40 second walk)
		home = {
			args = { Payload.optional(Payload.int({ min = 1, max = #StationConfig.STATIONS })) },
			handler = function(player, k: number?)
				local i = ranchOf(player)
				if i == nil or player.Character == nil then
					return false, "ranch"
				end
				rumbleOut(player) -- (the new intro's last battle still stands behind the goodbye: decision 0167 J)
				WaveShow.clear(player)
				bankRun(player, false)
				World.land(i)
				if not moveTo(player, if k then World.areaSpot(i, k) else World.ranchSpawn(i)) then
					return false, "loading"
				end
				return true, nil
			end,
		},
		-- visit another player's ranch in this server (decision 0128): stand at its spawn. Their prompts stay theirs.
		visit = {
			args = { Payload.int({ min = 1, max = 1e12 }) },
			handler = function(player, userId: number)
				local them = Players:GetPlayerByUserId(userId)
				local i = if them and them ~= player then ranchOf(them) else nil
				if i == nil or player.Character == nil then
					return false, "visit"
				end
				rumbleOut(player) -- (as `home`: a battle left standing kept its arena; QA sweep, SRV-4)
				WaveShow.clear(player)
				bankRun(player, false)
				World.land(i)
				if not moveTo(player, World.ranchSpawn(i)) then
					return false, "loading"
				end
				return true, nil
			end,
		},
		-- travel from anywhere (decision 0093): to the hub or the wave arena's gate (leaving a fight, if
		-- in one); `home` above goes to the player's own ranch. Places far away are streamed in first.
		travel = {
			args = { Payload.enum({ "hub", "arena" }) },
			handler = function(player, where: string)
				if player.Character == nil then
					return false, "loading"
				end
				rumbleOut(player) -- (as `home`: no battle stands behind a player at the hub or the portal's ring)
				WaveShow.clear(player)
				bankRun(player, false)
				if not moveTo(player, if where == "hub" then World.hubSpawn() else World.arenaGate()) then
					return false, "loading"
				end
				return true, nil
			end,
		},
		-- the intro (decisions 0116, 0158 and 0170). "fight" starts the Professor's battle, which cannot be lost;
		-- winning it pays for the eggs and starts the tutorial. "next" moves past tutorial step `k` (the save's `tour`:
		-- a doing step only when done, or after PASS_AFTER at it). "look" streams in what the Professor's words look at
		-- (`k` 0 the castle, else the player's own training ground `k`, decision 0185) for the
		-- words. "skip" leaves a replay: only a player who has finished may, and a replay gives nothing.
		intro = {
			args = { Payload.enum({ "fight", "next", "skip", "look" }), Payload.int({ min = 0, max = 100 }) },
			handler = function(player, what: string, k: number)
				local p = saves.get(player)
				if p == nil then
					return false, "loading"
				end
				local copy = StationProgress.sanitize(p, os.time())
				local finished = StationIntro.step(copy) == nil
				if what == "look" then
					local at = StationIntro.CASTLE_AT
					local to = Vector3.new(at[1], at[2], at[3])
					local slot = player:GetAttribute("Ranch") :: number?
					if k > 0 and k <= #StationConfig.STATIONS and slot then
						to = World.areaFrame(slot, k).Position
					end
					pcall(player.RequestStreamAroundAsync, player, to, 5)
					return true, nil
				elseif what == "next" then
					if copy.tour ~= k then -- (a second press of the same step moves nothing)
						return false, "tour"
					end
					local since = stepAt[player]
					local pass = since ~= nil and since.tour == k and os.clock() - since.at >= StationIntro.PASS_AFTER
					Analytics.because(player, "intro")
					return apply(player, function(q)
						return StationIntro.advance(q, pass)
					end)
				elseif what == "skip" then
					if not finished then
						return false, "first_time"
					end
					rumbleOut(player)
					return true, nil
				elseif copy.intro and not finished then
					return false, "intro_done" -- (the battle is won: the tutorial goes on from its step)
				elseif finished and partyOf[player] then
					return false, "in_run"
				end
				-- The battle is won: the coins for the eggs and the cards, once, and the borrowed legends are met
				-- (decision 0118). A replay (every player's "Replay the intro"; QA sweep, RUM-7) gives nothing:
				-- StationIntro.finish itself refuses a done save (under spec).
				local function won()
					if copy.intro then
						return
					end
					Analytics.step(player, Analytics.INTRO_WON)
					Analytics.because(player, "intro")
					apply(player, if StationConfig.WHEEL_OPEN then StationIntro.finishLesson else StationIntro.finish)
					saves.apply(player, function(q)
						for _, a in StationIntro.team() do
							q = StationProgress.meet(q, a.s, a.v)
						end
						return q
					end)
				end
				local ok, why
				if StationConfig.WHEEL_OPEN then -- (decision 0199, P13c: the intro's battle is the Wheel's lesson from the flip on)
					ok, why = introWheel(player)
				else
					ok, why = introRumble(player, won)
				end
				if ok then
					player:SetAttribute("IntroStuck", nil)
					if not copy.intro then
						Analytics.step(player, Analytics.INTRO)
					end
					return true, nil
				end
				-- no free arena or another refusal that lasts must not hold a first-time player (decision 0170)
				local since = player:GetAttribute("IntroStuck") :: number?
				if not copy.intro and StationIntro.passOver(why, since, os.clock()) then
					player:SetAttribute("IntroStuck", nil)
					won()
					return false, "passed"
				end
				player:SetAttribute("IntroStuck", since or os.clock())
				return false, why
			end,
		},
		-- the Professor's loan (decision 0119): legend `k` (1 to 4, StationIntro.TEAM) stands in for the player's animal
		-- `replaces` in their next wave it may be taken for; k = 0 takes it back. Used (and saved) when that wave starts.
		loan = {
			args = { Payload.int({ min = 0, max = #StationIntro.TEAM }), Payload.int({ min = 0, max = 1e12 }) },
			handler = function(player, k: number, replaces: number)
				local p = saves.get(player)
				if p == nil then
					return false, "loading"
				elseif k == 0 then
					loans[player] = nil
					return true, nil
				end
				local copy, now = StationProgress.sanitize(p, os.time()), os.time()
				local wave = if copy.loan.boss then 1 else StationIntro.LOAN_WAVE -- any wave once the boss's is used
				local ok, code = StationIntro.canLend(copy, k, replaces, wave, now)
				if ok then
					loans[player] = { k = k, replaces = replaces }
				end
				return ok, code
			end,
		},
		-- a test wave in the arena: `team` is "mine" (the admin's own team), "starters" or "mythics"
		testwave = {
			args = { Payload.int({ min = 1, max = 200 }), Payload.enum({ "mine", "starters", "mythics" }) },
			handler = function(player, wave: number, which: string)
				if not isAdmin(player) then
					return false, "admin"
				end
				local team = {}
				if which == "mine" then
					local p = saves.get(player)
					for _, a in if p then StationProgress.fighters(StationProgress.sanitize(p, os.time())) else {} do
						table.insert(team, a)
					end
				end
				if #team == 0 then
					team = WaveShow.team(if which == "mythics" then "mythics" else "starters")
				end
				return soloShow(player, wave, team :: any, function(result)
					result.stars, result.missed = result.stars[1], result.missed[1]
					remotes.fx(player, "waveshow", result)
				end)
			end,
		},
		upgrade = {
			args = { Payload.enum(ids(StationConfig.UPGRADES)) },
			handler = function(player, id: string)
				local now = os.time()
				local ok, code = apply(player, function(p)
					local u = StationConfig.upgrade(id)
					if StationIntro.step(p) == "upgrade" and id == "hatchery" and u then
						p.coins = math.max(p.coins, u.levels[1].coins) -- (decision 0170: nobody is stuck short)
					end
					return StationProgress.upgrade(p, id, now)
				end)
				if ok then
					remotes.fx(player, "upgraded", id)
				end
				return ok, code
			end,
		},
		-- The owner empties their Windmill at the mill (decision 0073).
		collect = {
			args = {},
			handler = function(player)
				local p = saves.get(player)
				local now = os.time()
				local coins = if p then StationProgress.held(StationProgress.sanitize(p, now), now) else 0
				local ok, code = apply(player, function(q)
					return StationProgress.collect(q, now)
				end)
				if ok then
					remotes.fx(player, "collected", coins)
				end
				return ok, code
			end,
		},
		-- The owner collects what the ranch animals earned, from the Ranch menu (decision 0124).
		collect_herd = {
			args = {},
			handler = function(player)
				local p = saves.get(player)
				local now = os.time()
				local coins = if p then StationProgress.herdHeld(StationProgress.sanitize(p, now), now) else 0
				local ok, code = apply(player, function(q)
					return StationProgress.collectHerd(q, now)
				end)
				if ok then
					remotes.fx(player, "collected", coins)
				end
				return ok, code
			end,
		},
		-- Studio only: a test funds button in the ranch menu to try the upgrades without
		-- fighting for them. The action does not exist on a live server.
		funds = if RunService:IsStudio()
			then {
				args = {},
				handler = function(player)
					saves.apply(player, function(q)
						q.coins = math.min(q.coins + 1e6, StationProgress.MAX_COINS)
						q.samples = math.min(q.samples + 500, StationProgress.MAX_SAMPLES)
						return q
					end)
					return true
				end,
			}
			else nil,
	},
	onError = function(action, err)
		warn(`[StationsServer] {action}: {err}`)
	end,
})
-- every request but clicks and presses names what changes the save next, and a refusal is counted (decision 0113)
for name, action in router.options.actions do
	local handler = action.handler
	local counted = not (name == "strike" or name == "power" or name == "breach_tap")
	action.handler = function(player, ...)
		if counted then
			Analytics.because(player, name)
		end
		local ok, code = handler(player, ...)
		if counted and not ok and code then
			Analytics.event(player, "Refused", 1, name, tostring(code))
		end
		sendProfile(player) -- the changed save, before the answer (SRV-14)
		return ok, code
	end
end
remotes = Remotes.create("StationsRemotes", router)
do -- (SRV-14: see profileDue)
	local fx, fxAll = remotes.fx, remotes.fxAll
	sendProfile = function(player)
		if profileDue[player] then
			profileDue[player] = nil
			local p = saves.get(player)
			if p then
				fx(player, "profile", StationProgress.public(p))
			end
		end
	end
	remotes.fx = function(player, kind, payload)
		sendProfile(player)
		fx(player, kind, payload)
	end
	remotes.fxAll = function(kind, payload)
		for player in profileDue do
			sendProfile(player)
		end
		fxAll(kind, payload)
	end
end

-- The press channel of Rumble Turns (decision 0168, batch 3): a client fires it as each ring opens and each key goes
-- down, (ring, "open" | "press" | a direction | "end", the time on Workspace:GetServerTimeNow()). An event, not a
-- request: a mash is faster than the router's four a second, and events keep their order. Rumble.press trusts
-- nothing in it; past 60 a second a message is counted and not read.
do
	local pressLimit = RateLimit.new({ burst = 60, perSecond = 60 })
	local pressed = Instance.new("RemoteEvent")
	pressed.Name = "Press"
	pressed.OnServerEvent:Connect(function(player: Player, n: any, key: any, at: any)
		if pressLimit:take(player, os.clock()) then
			Rumble.press(player, n, key, at)
		else
			Rumble.press(player, nil, nil, nil)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		pressLimit:reset(player)
	end)
	pressed.Parent = remotes.folder
end

-- The Hall of Fame at the hub (decision 0095): the best animals in this server, at most two of any one
-- player's, rarest first and rainbow coats before plain ones. Worked out again a moment after any change.
local RANK = {
	common = 1,
	uncommon = 2,
	rare = 3,
	epic = 4,
	legendary = 5,
	mythic = 6,
	divine = 7,
	celestial = 8,
	secret = 9,
	eternal = 10,
}
local fameQueued = false
local function updateFame()
	if fameQueued then
		return
	end
	fameQueued = true
	task.delay(2, function()
		fameQueued = false
		local all = {}
		for _, player in Players:GetPlayers() do
			local p = saves and saves.get(player)
			if p then
				local mine = {}
				for _, a in p.animals do
					local score = (RANK[StationRules.rarity(a :: any)] or 0) * 2
						+ (if StationRules.coatOf(a :: any) then 1 else 0)
					table.insert(mine, {
						s = a.s,
						v = a.v,
						rainbow = a.rainbow,
						coat = a.coat,
						owner = player.DisplayName,
						score = score,
					})
				end
				table.sort(mine, function(x, y)
					return x.score > y.score
				end)
				for k = 1, math.min(2, #mine) do
					table.insert(all, mine[k])
				end
			end
		end
		table.sort(all, function(x, y)
			return x.score > y.score
		end)
		World.setFame(all)
	end)
end

saves = Saves.start({
	name = StationConfig.store("StationsProfile"), -- decision 0160: SAVE_SET's fresh start
	productionUniverseId = StationConfig.PRODUCTION_UNIVERSE,
	-- never a blank profile (beta blocker 5, SHANNON's pick A): a save another server still holds is waited for up
	-- to two minutes behind the loading cover, and a session that cannot save sends the player to rejoin
	waitBusy = 120,
	-- an old server never loads a save newer content wrote (beta blocker 6): the player goes to a newer one
	tooNew = function(record)
		return type(record) == "table" and type(record.version) == "number" and record.version > StationProgress.VERSION
	end,
	onStatus = function(player, status)
		-- "unsaved": three writes in a row failed (QA sweep, SRV-11). The player is told for as long as it lasts
		-- (LoadCover reads `Unsaved`), it is logged, and nobody is kicked: the session keeps trying.
		player:SetAttribute("Unsaved", status == "unsaved" or nil)
		if status ~= "online" then
			Analytics.event(player, "SaveTrouble", 1, status)
		end
		if status == "newer" then
			player:Kick("A new update is out. Please rejoin to play it.")
		elseif status ~= "online" and status ~= "unsaved" and not RunService:IsStudio() then
			player:Kick(
				if status == "lost"
					then "Your ranch was opened on another server. Please rejoin."
					else "Your ranch couldn't load. Please rejoin in a minute."
			)
		end
	end,
	-- a run's pot is banked while the save can still take it (beta blocker 7)
	beforeFinish = function(player)
		campaignKeep(player) -- a campaign run is kept for an hour (decision 0167)
		Rumble.stop(player)
		bankRun(player, false)
		if saves.isOnline(player) then
			Notify.left(player, saves.get(player)) -- decision 0178
		end
	end,
	defaults = StationProgress.defaults,
	sanitize = StationProgress.sanitize,
	snapshot = StationProgress.snapshot,
	onChanged = function(player, profile)
		player:SetAttribute("Coins", profile.coins)
		player:SetAttribute("NewPlayer", not profile.intro or nil) -- the loading cover waits for Begin (LoadCover)
		local since = stepAt[player]
		if since == nil or since.tour ~= profile.tour then
			stepAt[player] = { tour = profile.tour, at = os.clock() }
		end
		-- A save changes while its player leaves too (a kept run, a banked pot, a timed write): a pet stood then
		-- was never removed and its loop ran on for the server's life (QA sweep, SRV-13)
		if player.Parent ~= nil and not leaving[player] then
			local _, first = StationProgress.find(profile, profile.team[1] or 0)
			Follower.sync(player, first) -- the team's first animal follows its owner (decision 0128)
			BestBoard.report(player, profile.best)
			Badges.update(player, profile) -- (at join too: decision 0178)
		end
		local level = StationProgress.playerLevel(profile)
		player:SetAttribute("Level", level) -- on others' cards under the cursor
		local board = player:FindFirstChild("leaderstats")
		for name, value in { ["Best battle"] = profile.best, Level = level } do
			local stat = if board then board:FindFirstChild(name) else nil
			if stat and stat:IsA("IntValue") then
				stat.Value = value
			end
		end
		Analytics.changed(player, profile)
		-- The funnel's steps a save shows (decision 0113; QA sweep, REL-11). Only the furthest is logged: Roblox
		-- counts the steps before it as done. `best` is the battle number in the campaign and in the waves; the
		-- campaign moves it only when a boss falls, so its battles before the first boss are logged by campaignStep.
		local step = if profile.best >= RumbleData.LEVELS
			then Analytics.BOSS + math.min(profile.best // RumbleData.LEVELS, #RumbleData.STAGES)
			elseif profile.best >= 1 then Analytics.BATTLE + profile.best
			elseif profile.intro and profile.tour == 0 then Analytics.INTRO_DONE
			elseif #profile.animals > 0 then Analytics.ANIMAL
			elseif profile.intro and #profile.eggs >= StationIntro.EGGS then Analytics.INTRO_EGGS
			elseif profile.intro then Analytics.INTRO_WON
			else nil
		if step then
			Analytics.step(player, step)
		end
		if not profileDue[player] then -- sent once this frame, as it then is (SRV-14)
			profileDue[player] = true
			task.defer(sendProfile, player)
		end
		if StationGoals.due(profile) or StationGoals.levelDue(profile) then
			task.defer(payGoals, player)
		end
		updateFame()
		local i = ranchOf(player)
		if i then
			show(i, profile.upgrades)
			showEggs(i, eggsOf(profile))
			if syncHerd then -- not yet while this script is still starting
				syncHerd(i, profile.animals, profile.upgrades.grounds or 0, denTitan(profile), profile.team)
			end
		end
	end,
})

-- Robux and the beta (decision 0117) ---------------------------------------------------------------------------
-- A Robux purchase (developer products, StationConfig.PRODUCTS): granted once per receipt into the save, and
-- reported granted to Roblox only once the save is written. Anything else is "not processed yet": Roblox sends
-- the receipt again (when the player is next in a server), and the grant is idempotent by its PurchaseId.
MarketplaceService.ProcessReceipt = function(info)
	local item = StationConfig.product(info.ProductId)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if item == nil or player == nil or not saves.isOnline(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local key = `r{info.PurchaseId}`
	local given: any, why: string? = nil, nil
	saves.apply(player, function(q)
		local r, _, code, animal = StationProgress.grant(q, item.s, item.v, key, nil) -- (no coat: 0181)
		given, why = given or animal, why or code
		return r
	end)
	if why == "full" then
		remotes.fx(player, "full_purchase", item.v)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local p = saves.get(player)
	if p == nil or table.find(p.receipts, key) == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	for _ = 1, 3 do
		if saves.flush(player) then
			if given then
				remotes.fx(player, "granted", { animal = given, why = "robux" })
				Analytics.event(player, "RobuxAnimal", 1, item.id)
			end
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		task.wait(2)
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

local function load(player: Player)
	Analytics.step(player, 1)
	task.spawn(askPolicy, player)
	saves.load(player)
	healTrades(player) -- a trade a crash cut short (decision 0099)
	betaGift(player)
	Notify.joined(player)
end
-- Who has a Roblox friend in this server (decision 0175): the "Friend" attribute, which the pay reads and the HUD's
-- invite row shows. Asked again when anyone comes or goes; only the newest asking writes (the call yields).
local asking = 0
local function seekFriends()
	asking += 1
	local mine, here = asking, Players:GetPlayers()
	for _, p in here do
		task.spawn(function()
			local found = false
			for _, other in here do
				if not found and other ~= p then
					local ok, yes = pcall(p.IsFriendsWithAsync, p, other.UserId)
					found = ok and yes == true
				end
			end
			if asking == mine then
				p:SetAttribute("Friend", found or nil)
			end
		end)
	end
end

Notify.start()
Players.PlayerAdded:Connect(function(player)
	task.spawn(seekFriends)
	if join(player) then
		load(player)
	end
end)
for _, p in Players:GetPlayers() do
	if join(p) then
		task.spawn(load, p)
	end
end
task.spawn(seekFriends)

Players.PlayerRemoving:Connect(function(player)
	task.defer(seekFriends) -- after the player has gone
	leaving[player] = true
	Follower.remove(player)
	campaignKeep(player) -- (the save's own PlayerRemoving may come first or after: beforeFinish does the same)
	Rumble.stop(player)
	waitOf[player] = nil
	stepAt[player] = nil
	task.spawn(BestBoard.leave, player)
	payingGoals[player] = nil
	casts[player], playing[player], digging[player], broodRuns[player] = nil, nil, nil, nil
	Badges.forget(player)
	task.defer(updateFame) -- after the player has gone
	task.defer(Analytics.forget, player)
	local t = trades[player]
	if t then
		closeTrade(t, "left")
	end
	invites[player] = nil
	asked[player], blocked[player] = nil, nil
	loans[player], policies[player] = nil, nil
	looks(player):Destroy()
	WaveShow.clear(player)
	bankRun(player, false)
	local i = ranchOf(player)
	if i then
		owners[i] = nil
		World.setRanchOwner(i, nil)
		show(i, {})
		nestsOf[i], unseen[i] = nil, nil
		showEggs(i, {})
		syncHerd(i, {}, 0, nil, {})
	end
end)

-- The public game: the team walks the pen (decisions 0037, 0080). With PREVIEW, the rest of the herd roams the
-- barn instead (decision 0203).
local BarnLife = require(script.Parent:WaitForChild("BarnLife"))
local herds: { [number]: { [number]: Model | boolean } } = {} -- false while its model loads
local dice = Random.new()

local places: { [number]: { [number]: boolean } } = {} -- true for one that stands in the Titan's Den

local function somewhere(i: number): Vector3 -- a spot in the meadow (Ranch.luau's layout)
	return Ranch.somewhere(i, dice)
end

local function wander(model: Model, i: number)
	local root = model.PrimaryPart :: BasePart
	while model.Parent do
		local from, to = root.Position, somewhere(i)
		local facing = CFrame.lookAt(from, Vector3.new(to.X, from.Y, to.Z))
		Creatures.play(model, "walk")
		local turn = TweenService:Create(root, TweenInfo.new(0.6), { CFrame = facing })
		turn:Play()
		turn.Completed:Wait()
		local seconds = (to - from).Magnitude / Creatures.speed(model)
		local walk = TweenService:Create(
			root,
			TweenInfo.new(seconds, Enum.EasingStyle.Linear),
			{ CFrame = facing.Rotation + to }
		)
		walk:Play()
		walk.Completed:Wait()
		local roll = dice:NextNumber()
		local anim = if roll < 0.2 then "magic" elseif roll < 0.45 then "attack" else "idle"
		Creatures.play(model, anim)
		task.wait((Creatures.LENGTH[anim] or 0) + dice:NextNumber(2, 6))
	end
end

-- Training (decision 0066): the animal that trains at a station is seen in that station's area, at
-- its work: `Areas.act` says where and how. One that goes a round (the track's lap, the pool's
-- length) is moved along it here, like the herd; the others stand and play their clip.
local trainers: { [number]: { [string]: { id: number, level: number, model: Model | boolean } } } = {}

-- What an animal at work kicks up: dust behind a runner, splashes round a swimmer (at the water's top).
local function spray(model: Model, act: Areas.Act)
	local root = model.PrimaryPart :: BasePart
	local at = Instance.new("Attachment")
	at.Position = Vector3.new(0, act.splash or 0.3, 0)
	at.Parent = root
	local puff = Instance.new("ParticleEmitter")
	local swims = act.anim == "swim"
	puff.Texture = "rbxasset://textures/particles/smoke_main.dds"
	puff.Color = ColorSequence.new(if swims then Color3.fromRGB(225, 245, 255) else Color3.fromRGB(214, 184, 142))
	puff.Transparency = NumberSequence.new(0.45, 1)
	puff.Size = NumberSequence.new(if swims then 1.2 else 0.8, if swims then 3.2 else 2.6)
	puff.Lifetime, puff.Rate = NumberRange.new(0.6, 1.1), if swims then 14 else 9
	puff.Speed, puff.SpreadAngle = NumberRange.new(2, 5), Vector2.new(60, 60)
	puff.Acceleration = Vector3.new(0, if swims then -9 else 2, 0)
	puff.EmissionDirection = Enum.NormalId.Top
	puff.Parent = at
end

-- Tells the station's kit what its animal works at and which animal that is
-- (stations-client/Kit.client.luau moves the kit by these), or with no model that nothing does.
local function mark(i: number, station: string, model: Model?, act: Areas.Act?)
	local plot = World.root():FindFirstChild(`Ranch{i}`, true)
	local built = plot and plot:FindFirstChild("Built")
	local folder = built and built:FindFirstChild(station)
	if folder then
		folder:SetAttribute("Work", if model and act then act.kit else nil)
		local worker = folder:FindFirstChild("Worker") or Instance.new("ObjectValue")
		worker.Name, (worker :: ObjectValue).Value = "Worker", model
		worker.Parent = folder
		-- and its kit is fitted to the animal's size
		local size = if model then StationAssets[model.Name].size else nil
		Areas.fit(folder, if model and act then act.kit else nil, size, if model then model:GetPivot() else nil)
	end
end

local function work(model: Model, act: Areas.Act)
	model:SetAttribute("Gaze", act.gaze)
	model:SetAttribute("Work", act.kit)
	if act.anim == "run" or act.anim == "swim" then
		spray(model, act)
	end
	Creatures.play(model, act.anim)
	local round = act.round
	if round == nil then
		return
	end
	local root = model.PrimaryPart :: BasePart
	local speed = Creatures.speed(model) * (if act.anim == "run" then 2.4 else 0.9)
	local k = 1
	while model.Parent do
		local from, to = round[k], round[k % #round + 1]
		local facing = CFrame.lookAt(from, Vector3.new(to.X, from.Y, to.Z))
		if root.CFrame.LookVector:Dot(facing.LookVector) < 0 then -- the end of a length: turn round first
			local turn = TweenService:Create(root, TweenInfo.new(1.2), { CFrame = facing.Rotation + from })
			turn:Play()
			turn.Completed:Wait()
		end
		local seconds = (to - from).Magnitude / speed
		local go = TweenService:Create(
			root,
			TweenInfo.new(seconds, Enum.EasingStyle.Linear),
			{ CFrame = facing.Rotation + to }
		)
		go:Play()
		go.Completed:Wait()
		k = k % #round + 1
	end
end

local function syncTrainers(i: number, animals: { StationProgress.Animal }, level: number)
	local at = trainers[i] or {}
	trainers[i] = at
	local wanted: { [string]: StationProgress.Animal } = {}
	for _, a in animals do
		if a.at and wanted[a.at] == nil then
			wanted[a.at] = a
		end
	end
	for station, t in at do
		local a = wanted[station]
		if a == nil or a.id ~= t.id or t.level ~= level then -- stopped, replaced, or its area has changed
			if typeof(t.model) == "Instance" then
				t.model:Destroy()
			end
			at[station] = nil
			mark(i, station, nil, nil)
		elseif typeof(t.model) == "Instance" then
			Creatures.describe(t.model, a.s, a.v, a :: any) -- training moves its stats
			-- the ranch may have been built again since (another upgrade): its kit must hear again
			mark(i, station, t.model, { anim = "", kit = t.model:GetAttribute("Work") :: string? })
		end
	end
	local plot = World.root():FindFirstChild(`Ranch{i}`, true) :: Instance
	for station, a in wanted do
		if at[station] == nil then
			local t = { id = a.id, level = level, model = false :: Model | boolean }
			at[station] = t
			task.spawn(function()
				local name = Creatures.asset(a.s, a.v)
				local act = Areas.act(i, station, level, StationAssets[name].size)
				local start = act.at or CFrame.lookAt((act.round :: { Vector3 })[1], (act.round :: { Vector3 })[2])
				local model = Creatures.spawn(name, start, plot, nil, a.coat or a.rainbow)
				if model and at[station] == t then
					t.model = model
					Creatures.describe(model, a.s, a.v, a :: any)
					mark(i, station, model, act)
					work(model, act)
				elseif model then
					model:Destroy() -- stopped while it loaded
				end
			end)
		end
	end
end

-- `titan`: the id of the Titan that stands in its den (decision 0072) and does not roam.
-- `team`: the ids of the team, excluded from barn roaming.
function syncHerd(i: number, animals: { StationProgress.Animal }, grounds: number, titan: number?, team: { number })
	syncTrainers(i, animals, grounds)
	local herd = herds[i] or {}
	herds[i] = herd
	local placed = places[i] or {}
	places[i] = placed
	local den = if titan then Ranch.den(i) else nil
	local wanted: { [number]: StationProgress.Animal } = if StationConfig.PREVIEW
		then BarnLife.select(i, animals, team, titan, unseen[i])
		else {}
	for _, a in animals do -- one that trains is in its training area, not here
		local penned = not StationConfig.PREVIEW and table.find(team, a.id) ~= nil
		if a.at == nil and ((den and a.id == titan) or penned) and not (unseen[i] and unseen[i][a.id]) then
			wanted[a.id] = a
		end
	end
	for id, model in herd do
		if wanted[id] == nil or placed[id] ~= (den ~= nil and id == titan) then -- gone, or its place changed
			if typeof(model) == "Instance" then
				model:Destroy()
			end
			herd[id], placed[id] = nil, nil
		end
	end
	local plot = World.root():FindFirstChild(`Ranch{i}`, true) :: Instance
	for id, a in wanted do
		local standing = herd[id]
		if typeof(standing) == "Instance" then
			Creatures.describe(standing, a.s, a.v, a :: any) -- training may have moved its stats
		end
		if herd[id] == nil then
			herd[id] = false
			local home = if id == titan then den else nil
			placed[id] = home ~= nil
			task.spawn(function()
				local at = home
					or CFrame.new(
						if StationConfig.PREVIEW
							then BarnLife.spawn(World.ranchFrame(i), Ranch, i, dice)
							else somewhere(i)
					)
				local model = Creatures.spawn(Creatures.asset(a.s, a.v), at, plot, nil, a.coat or a.rainbow)
				if model and herd[id] == false then
					herd[id] = model
					Creatures.describe(model, a.s, a.v, a :: any)
					if home then
						Creatures.play(model, "sleep") -- the Titan sleeps in its den (Creatures.client's TRAIN)
					else
						if StationConfig.PREVIEW then
							BarnLife.live(model, i, World.ranchFrame(i), Creatures, Ranch)
						else
							wander(model, i)
						end
					end
				elseif model then
					model:Destroy() -- sold or gone while it loaded
				end
			end)
		end
	end
end

task.spawn(function()
	while StationConfig.PREVIEW and task.wait(120) do
		for i in owners do
			BarnLife.rotate(i)
			resyncHerd(i)
		end
	end
end)

for i, owner in owners do -- anyone whose profile loaded before this point
	local p = saves.get(owner)
	if p then
		syncHerd(i, p.animals, p.upgrades.grounds or 0, denTitan(p), p.team)
	end
end

-- The Breach's clock and show (decision 0148). A helper is paid like a boss chest: the rules say what
-- (BreachRules.prize), the egg's roll and the animals inside are rolled here, then the save is changed with them.
Breach.start({
	titan = function(player: Player): StationRules.Owned?
		local p = saves.get(player)
		return if p then BreachRules.entrant(StationProgress.sanitize(p, os.time())) else nil
	end,
	pay = function(player: Player, rank: number?, beaten: boolean): StationRewards.Items?
		local p = saves.get(player)
		if p == nil then
			return nil
		end
		local roll
		roll, rng = Rng.int(rng, 0, 999999)
		local items =
			StationRewards.resolve(StationProgress.sanitize(p, os.time()), BreachRules.prize(rank, beaten, roll))
		local animals, now = rollEggs(items), os.time()
		Analytics.because(player, "breach")
		local ok = apply(player, function(q)
			return StationRewards.grant(q, items, animals, nil, now)
		end)
		return if ok then items else nil
	end,
	fx = function(player: Player, kind: string, payload: any)
		remotes.fx(player, kind, payload)
	end,
})
