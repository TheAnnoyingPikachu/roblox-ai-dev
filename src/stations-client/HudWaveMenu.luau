--!strict
-- The Waves window (the Waves concept board): a road to the boss, not a number picker. On the left the
-- stages (ten waves each, a boss at the end), in the middle the stage's road and the wave picked on it
-- (who is coming, the power against yours, what a first clear pays), on the right who is fighting and the
-- button. One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local BattleRules = require(Shared:WaitForChild("BattleRules"))
local LevelRules = require(Shared:WaitForChild("LevelRules"))
local RumbleCampaign = require(Shared:WaitForChild("RumbleCampaign"))
local RumbleData = require(Shared:WaitForChild("RumbleData"))
local StationConfig = require(Shared:WaitForChild("StationConfig"))
local StationIntro = require(Shared:WaitForChild("StationIntro"))
local StationProgress = require(Shared:WaitForChild("StationProgress"))
local StationRewards = require(Shared:WaitForChild("StationRewards"))
local StationRules = require(Shared:WaitForChild("StationRules"))
local WheelMode = require(Shared:WaitForChild("WheelMode"))
local BreachRules = require(Shared:WaitForChild("BreachRules"))
local Format = require(ReplicatedStorage:WaitForChild("Kit"):WaitForChild("Format"))
local Portrait = require(script.Parent:WaitForChild("Portrait"))
local Style = require(script.Parent:WaitForChild("Style"))
local player = Players.LocalPlayer
local App: any = require(script.Parent:WaitForChild("HudApp"))
local S = App.S
local C = App.C
local Hud = App.Hud
local send = App.send
local redraw = App.redraw
local show = App.show
local waves = App.waves
local fight = App.fight
local ICON = App.ICON

local page = Style.page(waves)
local waveDetail = false -- a phone: the picked wave full-screen instead of the road (STATION-161)
local PORTAL_RADIUS = 30 -- World.PORTAL_RADIUS: who stands this near the portal's middle joins the fight
local WHITE = Color3.new(1, 1, 1)

-- The players standing in the wave portal's ring now, the local player left out.
local function inPortal(): { Player }
	local ring: BasePart? = nil
	for _, gate in CollectionService:GetTagged("WaveGate") do
		local p = gate.Parent
		ring = if p and p:IsA("BasePart") then p else ring
	end
	local out = {}
	for _, other in Players:GetPlayers() do
		local hrp = other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if other ~= player and ring and hrp then
			local d = hrp.Position - ring.Position
			if Vector2.new(d.X, d.Z).Magnitude <= PORTAL_RADIUS then
				table.insert(out, other)
			end
		end
	end
	return out
end

-- An enemy's card: its picture on the night, its name, how many of it.
local function foeCard(parent: Instance, e: any, n: number)
	local foe = StationConfig.foe(e.s) :: StationConfig.Foe
	local boss = e.boss == true or foe.kind == "dragon"
	local card = Style.card(parent, UDim2.fromOffset(112, 140), if boss then C.bad else nil)
	local tint = if foe.tint then Color3.fromRGB(foe.tint[1], foe.tint[2], foe.tint[3]) else nil
	local view = Portrait.new(
		card,
		foe.model,
		{ size = UDim2.fromOffset(100, 86), background = Color3.fromRGB(34, 22, 50), tint = tint, zoom = 0.82 }
	)
	view.Position = UDim2.fromOffset(6, 6)
	Style.round(view, 10)
	local name =
		Style.small(card, `{foe.name}{if e.elite then ", elite" else ""}`, 12, C.text, UDim2.new(1, -10, 0, 34))
	name.Position, name.TextWrapped, name.TextXAlignment = UDim2.fromOffset(5, 96), true, Enum.TextXAlignment.Center
	if n > 1 then
		local many = Style.chip(card, `x{n}`, C.ink, WHITE)
		many.AnchorPoint, many.Position, many.ZIndex, many.TextSize = Vector2.new(1, 0), UDim2.new(1, -4, 0, 4), 4, 13
	end
	if boss then
		local tag = Style.chip(card, "BOSS", C.bad, WHITE)
		tag.Position, tag.ZIndex, tag.TextSize = UDim2.fromOffset(4, 4), 4, 12
	end
end

-- The stages on the left: every one reached, the one after it, and the rest folded into one line.
local function stageList(col: Instance, here: number)
	local reach = LevelRules.stage(math.min(S.profile.best + 1, LevelRules.LAST)).n
	local last = LevelRules.stage(LevelRules.LAST).n
	for n = 1, math.min(reach + 1, last) do
		local st = LevelRules.stage((n - 1) * LevelRules.STAGE + 1)
		local stars = 0
		for w = st.first, st.last do
			stars += StationProgress.starsOf(S.profile, w)
		end
		local open = n <= reach
		local note = if n == here
			then "You are here"
			elseif not open then `Beat wave {st.first - 1}`
			else `{stars} stars`
		local b = Style.button(col, "", function()
			S.wave = math.clamp(S.profile.best + 1, st.first, st.last)
			redraw.waves()
		end, if n == here then "primary" elseif open then "ghost" else "off", UDim2.new(1, -8, 0, 74))
		b.LayoutOrder = n
		local top = Style.small(b, `STAGE {n} · WAVES {st.first} TO {st.last}`, 11, C.muted, UDim2.new(1, -20, 0, 16))
		top.Position, top.ZIndex = UDim2.fromOffset(12, 8), 3
		local name = Style.text(b, st.name, 17, C.text, UDim2.new(1, -20, 0, 22))
		name.Position, name.ZIndex = UDim2.fromOffset(12, 24), 3
		local sub = Style.small(b, note, 12, C.muted, UDim2.new(1, -20, 0, 16))
		sub.Position, sub.ZIndex = UDim2.fromOffset(12, 48), 3
	end
	if reach + 1 < last then
		local rest = Style.small(
			col,
			`Stages {reach + 2} to {last}: up to wave {LevelRules.LAST}`,
			12,
			C.muted,
			UDim2.new(1, -8, 0, 30)
		)
		rest.LayoutOrder, rest.TextWrapped = 100, true
	end
end

-- The stage's road: ten waves in a row, what is behind the player, the one picked and the boss at the end.
local function road(col: Instance, st: LevelRules.Stage)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size, holder.LayoutOrder = UDim2.new(1, -8, 0, 96), 2
	holder.Parent = col
	local line = Style.frame(holder, UDim2.new(1, -40, 0, 6), C.cardHi)
	line.Position = UDim2.fromOffset(20, 28)
	Style.round(line, 3)
	local nodes = Instance.new("Frame")
	nodes.BackgroundTransparency = 1
	nodes.Size = UDim2.fromScale(1, 1)
	local cells = Instance.new("UIGridLayout")
	cells.CellSize, cells.CellPadding = UDim2.new(0.1, -4, 1, 0), UDim2.fromOffset(4, 0)
	cells.SortOrder = Enum.SortOrder.LayoutOrder
	cells.Parent = nodes
	nodes.Parent = holder
	for w = st.first, st.last do
		local boss = w % LevelRules.BOSS_EVERY == 0
		local cleared, open = w <= S.profile.best, w <= S.profile.best + 1
		local cell = Instance.new("Frame")
		cell.BackgroundTransparency = 1
		cell.LayoutOrder = w
		cell.Parent = nodes
		local side = if boss then 56 else 48
		local kind = if w == S.wave then "primary" elseif cleared then "good" elseif boss then "danger" else "ghost"
		local b = Style.button(cell, if boss then "BOSS" else tostring(w), function()
			if w <= S.profile.best + 1 then
				S.wave, waveDetail = w, true
				redraw.waves()
			end
		end, if open or boss then kind else "off", UDim2.fromOffset(side, side))
		b.AnchorPoint, b.Position, b.TextSize =
			Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, if boss then 2 else 6), if boss then 14 else 18
		Style.radius(b, side / 2)
		local got = StationProgress.starsOf(S.profile, w)
		local under = if w == S.profile.best + 1 and w ~= S.wave
			then "Next"
			elseif boss then (if LevelRules.boss(w) then (LevelRules.boss(w) :: StationConfig.Foe).name else "")
			else string.rep("★", got) .. string.rep("☆", if cleared then 3 - got else 0)
		local t = Style.small(
			cell,
			under,
			11,
			if got > 0 then C.accent:Lerp(C.ink, 0.25) else C.muted,
			UDim2.new(1, 4, 0, 30)
		)
		t.Position, t.TextXAlignment, t.TextWrapped = UDim2.fromOffset(-2, 62), Enum.TextXAlignment.Center, true
		t.TextYAlignment = Enum.TextYAlignment.Top
	end
end

-- The wave picked: who is coming, both sides' power in one bar and in words, and what clearing it pays.
local function wavePanel(col: Instance, team: { any })
	local card = Style.card(col, UDim2.new(1, -8, 0, 0))
	card.AutomaticSize, card.LayoutOrder = Enum.AutomaticSize.Y, 3
	local inner = Instance.new("Frame")
	inner.BackgroundTransparency = 1
	inner.Size, inner.AutomaticSize = UDim2.fromScale(1, 0), Enum.AutomaticSize.Y
	Style.list(inner, 10)
	Style.pad(inner, 14)
	inner.Parent = card
	local foes = LevelRules.enemies(S.wave)
	local crowd = LevelRules.crowd(S.wave)
	local head = Style.text(inner, `Wave {S.wave}`, 24, C.text, UDim2.new(1, 0, 0, 30))
	head.LayoutOrder = 1
	local sub = Style.small(
		inner,
		`{if crowd.rushes > 1 then `{crowd.rushes} rushes` else "One rush"}, {#foes} of the Legion`,
		13,
		C.muted,
		UDim2.new(1, 0, 0, 18)
	)
	sub.LayoutOrder = 2
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size, row.AutomaticSize, row.LayoutOrder = UDim2.fromScale(1, 0), Enum.AutomaticSize.Y, 3
	Style.list(row, 8, true, true)
	row.Parent = inner
	local groups, kinds = {}, {}
	for _, e in foes do
		local key = e.s .. (if e.elite then "*" else "")
		if groups[key] == nil then
			groups[key] = { e = e, n = 0 }
			table.insert(kinds, key)
		end
		groups[key].n += 1
	end
	for _, key in kinds do
		foeCard(row, groups[key].e, groups[key].n)
	end

	-- the power match-up (decision 0096): the side with more power nearly always wins
	local ours, theirs = BattleRules.teamPower(team, 1), LevelRules.power(S.wave)
	local versus = Instance.new("Frame")
	versus.BackgroundTransparency = 1
	versus.Size, versus.LayoutOrder = UDim2.new(1, 0, 0, 44), 4
	versus.Parent = inner
	Style.small(versus, `Your team {Format.commas(ours)}`, 13, C.text, UDim2.new(0.5, 0, 0, 18))
	local right = Style.small(versus, `Legion {Format.commas(theirs)}`, 13, C.text, UDim2.new(0.5, 0, 0, 18))
	right.Position, right.TextXAlignment = UDim2.fromScale(0.5, 0), Enum.TextXAlignment.Right
	local bar, set = Style.bar(versus, UDim2.new(1, 0, 0, 14), C.good)
	bar.Position = UDim2.fromOffset(0, 22)
	bar.BackgroundColor3 = C.bad
	set(ours / math.max(1, ours + theirs))
	-- a team animal away training (it left its place to train; Stop puts it back) before "train first": the
	-- first-15-minutes sweep lost wave 2 to a Lion that the guide had sent to train
	local away = nil
	for _, a in S.profile.animals do
		if a.at and a.slot then
			away = a
			break
		end
	end
	local odds = if #team == 0
		then "Your team is empty: open Animals and put one on it."
		elseif away and ours < theirs * 1.1 then `Your {App.nameOf(away)} is training, not fighting`
		elseif ours >= theirs * 1.1 then "You are stronger"
		elseif ours >= theirs then "A close one"
		else "They are stronger: train first, or bring a friend"
	local verdict =
		Style.text(inner, odds, 16, if ours >= theirs then C.good:Lerp(C.ink, 0.3) else C.bad, UDim2.new(1, 0, 0, 22))
	verdict.LayoutOrder = 5
	if away and #team > 0 and ours < theirs * 1.1 then
		local back = Style.button(inner, `Bring {App.nameOf(away)} back`, function()
			send("stop", away.id)
		end, "primary", UDim2.fromOffset(240, 40))
		back.LayoutOrder = 6
	end

	-- (with the Wheel open a dive never raises `best`, so nothing in Rift Dive is a first clear: decision 0199, P12b)
	local shown = if StationConfig.WHEEL_OPEN then StationProgress.replayed(S.profile, S.wave) else S.profile
	local first = S.wave > shown.best
	local payHead =
		Style.small(inner, if first then "FIRST CLEAR PAYS" else "A REPLAY PAYS", 12, C.muted, UDim2.new(1, 0, 0, 16))
	payHead.LayoutOrder = 7
	local coinsWon, xpWon, samplesWon = StationProgress.payout(shown, S.wave, player:GetAttribute("Friend") == true)
	local pay = Instance.new("Frame")
	pay.BackgroundTransparency = 1
	pay.Size, pay.LayoutOrder = UDim2.new(1, 0, 0, 26), 8
	Style.list(pay, 16, true)
	pay.Parent = inner
	Style.amount(pay, "coins", Format.commas(coinsWon))
	Style.amount(pay, "xp", `{xpWon} XP`)
	if samplesWon > 0 then
		Style.amount(pay, "samples", tostring(samplesWon))
	end
	local note = Style.small(
		inner,
		`A wave you have cleared pays {LevelRules.REPLAY_PCT}% again.`,
		12,
		C.muted,
		UDim2.new(1, 0, 0, 16)
	)
	note.LayoutOrder = 9
end

-- The Professor's loan (decision 0119): when one is open for the wave picked, the four legends, which of the
-- player's animals the chosen one stands in for (a Titan for the War Elephant), and Take: it fights the next wave.
local loanPick, loanReplaces, loanTaken = 1, nil :: number?, false
local function loanCard(col: Instance, team: { any })
	local kind = StationIntro.loanFor(S.profile, S.wave, math.floor(Workspace:GetServerTimeNow()))
	if kind == nil or #team == 0 then
		loanTaken = false
		return
	end
	local legend = StationIntro.TEAM[loanPick]
	local legendTitan = StationRules.role(legend :: any) == StationConfig.TITAN
	local fits = {}
	for _, a in team do
		if (StationRules.role(a) == StationConfig.TITAN) == legendTitan then
			table.insert(fits, a)
		end
	end
	local chosen = nil
	for _, a in fits do
		chosen = chosen or (if a.id == loanReplaces then a else nil)
	end
	chosen = chosen or fits[1]
	loanReplaces = chosen and chosen.id
	local card = Style.card(col, UDim2.new(1, -8, 0, 214), C.gold)
	card.LayoutOrder = 5
	local title = Style.text(card, "The Professor's loan", 17, C.text, UDim2.new(1, -20, 0, 22))
	title.Position, title.ZIndex = UDim2.fromOffset(10, 8), 3
	local sub = Style.small(
		card,
		if kind == "boss"
			then "For the boss: a legend at max level fights in place of one of yours, this wave only."
			else "Once a day: a legend at max level fights in place of one of yours, for one wave.",
		12,
		C.muted,
		UDim2.new(1, -20, 0, 32)
	)
	sub.Position, sub.TextWrapped, sub.ZIndex = UDim2.fromOffset(10, 30), true, 3
	for k, a in StationIntro.TEAM do
		local va = StationConfig.variant(a.s, a.v) :: StationConfig.Variant
		local pick = Style.button(card, "", function()
			loanPick, loanTaken = k, false
			redraw.waves()
		end, if k == loanPick then "primary" else "ghost", UDim2.fromOffset(54, 54))
		pick.Position, pick.ZIndex = UDim2.fromOffset(10 + (k - 1) * 60, 62), 3
		local view =
			Portrait.new(pick, StationRules.assetOf(a.s, a.v), { size = UDim2.fromOffset(46, 46), background = C.sand })
		view.Position, view.ZIndex = UDim2.fromOffset(4, 4), 4
		pick.Name = va.name
	end
	local swap = Style.small(
		card,
		if chosen
			then `{(StationConfig.variant(legend.s, legend.v) :: StationConfig.Variant).name} in place of:`
			else "No animal of that kind in your team",
		12,
		C.text,
		UDim2.new(1, -20, 0, 16)
	)
	swap.Position, swap.ZIndex = UDim2.fromOffset(10, 120), 3
	local row = Instance.new("Frame")
	row.BackgroundTransparency, row.ZIndex = 1, 3
	row.Position, row.Size = UDim2.fromOffset(10, 138), UDim2.new(1, -20, 0, 30)
	Style.list(row, 6, true)
	row.Parent = card
	for _, a in fits do
		local b = Style.button(row, App.nameOf(a), function()
			loanReplaces, loanTaken = a.id, false
			redraw.waves()
		end, if a.id == loanReplaces then "good" else "ghost", UDim2.fromOffset(0, 30))
		b.AutomaticSize, b.TextSize = Enum.AutomaticSize.X, 13
	end
	local take = Style.button(
		card,
		if loanTaken then "On loan for your next wave · Cancel" else "Take the loan",
		function()
			if loanTaken then
				loanTaken = not send("loan", 0, 0)
			elseif loanReplaces then
				loanTaken = send("loan", loanPick, loanReplaces) == true
			end
			redraw.waves()
		end,
		if loanTaken then "good" elseif chosen then "primary" else "off",
		UDim2.new(1, -20, 0, 36)
	)
	take.Position, take.TextSize, take.ZIndex = UDim2.fromOffset(10, 172), 15, 3
end

-- Who is fighting: the player, whoever stands in the portal's ring, and an open place for each one left.
local function partyColumn(col: Instance, team: { any })
	local head = Style.text(col, "Who is fighting", 20, C.text, UDim2.new(1, -8, 0, 26))
	head.LayoutOrder = 0
	local function place(order: number, name: string, sub: string, mark: string?, onClick: (() -> ())?, who: number?)
		local card = if onClick
			then Style.button(col, "", onClick, "ghost", UDim2.new(1, -8, 0, 64)) :: any
			else Style.card(col, UDim2.new(1, -8, 0, 64))
		card.LayoutOrder = order
		local face = Style.frame(card, UDim2.fromOffset(44, 44), if mark then C.sand else C.good)
		face.Position, face.ZIndex = UDim2.fromOffset(10, 10), 3
		Style.round(face, 22)
		Style.stroke(face, C.ink, 2)
		if who then -- their avatar's head, from Roblox's own thumbnails
			local avatar = Instance.new("ImageLabel")
			avatar.BackgroundTransparency, avatar.Size, avatar.ZIndex = 1, UDim2.fromScale(1, 1), 3
			avatar.Image = `rbxthumb://type=AvatarHeadShot&id={who}&w=150&h=150`
			Style.round(avatar, 22)
			avatar.Parent = face
		end
		if mark then
			local plus = Style.text(face, mark, 26, C.muted, UDim2.fromScale(1, 1))
			plus.TextXAlignment, plus.ZIndex = Enum.TextXAlignment.Center, 3
		end
		local n = Style.text(card, name, 16, C.text, UDim2.new(1, -72, 0, 20))
		n.Position, n.TextTruncate, n.ZIndex = UDim2.fromOffset(64, 12), Enum.TextTruncate.AtEnd, 3
		local s = Style.small(card, sub, 12, C.muted, UDim2.new(1, -72, 0, 16))
		s.Position, s.ZIndex = UDim2.fromOffset(64, 34), 3
	end
	place(1, "You", `Team power {Format.commas(Hud.teamPower())}`, nil, nil, player.UserId)
	loanCard(col, team)
	local others = inPortal()
	for i, other in others do
		place(5 + i, other.DisplayName, "In the portal", nil, nil, other.UserId)
	end
	for k = #others + 2, 3 do
		place(5 + k, "An open place", "Invite a friend", "+", Hud.invite)
	end
	local how = Style.small(
		col,
		"Everyone in the portal's ring joins. The wave grows with each team, and everyone gets full pay.",
		12,
		C.muted,
		UDim2.new(1, -8, 0, 46)
	)
	how.LayoutOrder, how.TextWrapped = 10, true
	local go = Style.button(col, `Fight wave {S.wave}`, function()
		fight(S.wave)
	end, if #team > 0 then "danger" else "off", UDim2.new(1, -8, 0, 62))
	go.LayoutOrder, go.TextSize = 11, 22 -- (no key on it: B closes the window, QA sweep, HUD-9)
	-- stars (decision 0097): the total, and a chest every StationProgress.CHEST_STARS
	local due = StationProgress.chestsDue(S.profile)
	local chest = Style.button(col, if due > 0 then "Open a star chest!" else "Star chests", function()
		if StationProgress.chestsDue(S.profile) > 0 then
			send("claim_chest")
		end
	end, if due > 0 then "primary" else "off", UDim2.new(1, -8, 0, 44))
	chest.LayoutOrder, chest.TextSize = 12, 16
	local box = Instance.new("ImageLabel") -- the star chest's picture (STATION-148)
	box.BackgroundTransparency, box.Image = 1, ICON.chest
	box.AnchorPoint, box.Position, box.Size, box.ZIndex =
		Vector2.new(0, 0.5), UDim2.new(0, 8, 0.5, -2), UDim2.fromOffset(36, 36), 3
	box.Parent = chest
end

-- The Wave Portal (STATION-232, SHANNON's pick of the portal concepts, "portal home C"): tabs down the side.
-- Campaign opens on the world view of its regions, a region on its War Map, a battle on the launch panel.
-- The campaign's regions are the first CAMPAIGN stages, so its battles are waves 1 to 100 with their own
-- fights, stars and pay. Rift Dive holds the old climb to wave 300 until the spire is built; Modes and Events
-- show what is coming. Display only.
-- For whoever may play Rumble Turns' campaign (decision 0167 A and I: admins until StationConfig.RUMBLE_OPEN) the
-- launch panel starts the region's stage of ten levels instead, alone, or resumes the run kept for it; the server
-- (`rumble_campaign`) decides. For everyone else nothing here differs.
local CAMPAIGN = 10
local LANDS = { -- each region's land, and its colour while its picture loads (ForgeGUI art: ui_region_<n>)
	{ "Sunny Meadow", Color3.fromRGB(150, 205, 110) },
	{ "Acacia Plains", Color3.fromRGB(214, 190, 110) },
	{ "Kopje Ridge", Color3.fromRGB(196, 140, 100) },
	{ "Dusk Marsh", Color3.fromRGB(120, 110, 150) },
	{ "Banner Badlands", Color3.fromRGB(200, 110, 80) },
	{ "Dragon Scorch", Color3.fromRGB(110, 90, 90) },
	{ "Iron Cliffs", Color3.fromRGB(120, 140, 150) },
	{ "Ogre Highlands", Color3.fromRGB(120, 150, 120) },
	{ "Golem Canyon", Color3.fromRGB(200, 160, 110) },
	{ "Burning Fields", Color3.fromRGB(150, 70, 90) },
}
S.lands = LANDS -- (a battle wears its region's name and colour: HudRumble)
-- Where things stand on a 16:9 map, as fractions of its width and height.
local ROAD = { -- a region's ten battles, bottom left to the boss's fort at top right
	{ 0.08, 0.84 },
	{ 0.2, 0.7 },
	{ 0.33, 0.8 },
	{ 0.45, 0.64 },
	{ 0.37, 0.45 },
	{ 0.5, 0.33 },
	{ 0.64, 0.46 },
	{ 0.77, 0.6 },
	{ 0.86, 0.4 },
	{ 0.86, 0.17 },
}
local SPOTS = { -- the world view's ten regions on the painted land, the ranch valley to the citadel
	{ 0.11, 0.76 },
	{ 0.28, 0.7 },
	{ 0.33, 0.5 },
	{ 0.43, 0.62 },
	{ 0.52, 0.49 },
	{ 0.6, 0.36 },
	{ 0.69, 0.57 },
	{ 0.73, 0.23 },
	{ 0.83, 0.42 },
	{ 0.9, 0.13 },
}
local MODES = { -- the Modes tab: SHANNON's picks from the waves overhaul board, each a later update
	{ "Boss Rush", "SOLO", "Eight bosses back to back, against the clock" },
	{ "Last Stand", "SOLO", "An endless horde and no boons: how long can you hold?" },
	{ "Titan Duel", "SOLO", "Your Titan against a champion, won on timing" },
	{ "Daily Hunt", "SOLO", "One fight a day, the same for everyone" },
	{ "War Path", "SOLO · SQUAD", "A branching run of fights and shrines to a boss" },
	{ "Weekly Warlord", "SQUAD", "Squads race for the most damage on the Warlord" },
	{ "Expeditions", "IDLE", "Send a spare team away for hours and bring back a haul" },
}
local tab, view = "campaign", "world"

local function starsIn(st: LevelRules.Stage): number
	local n = 0
	for w = st.first, st.last do
		n += StationProgress.starsOf(S.profile, w)
	end
	return n
end

-- A painted map filling its holder at 16:9, the colour showing until (or unless) its picture loads.
local function map(holder: Instance, image: string, colour: Color3): ImageLabel
	local m = Instance.new("ImageLabel")
	m.Image, m.ScaleType, m.BackgroundColor3 = Style.image(image), Enum.ScaleType.Crop, colour
	m.AnchorPoint, m.Position, m.Size = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0), UDim2.fromScale(1, 1)
	local fit = Instance.new("UIAspectRatioConstraint")
	fit.AspectRatio = 16 / 9
	fit.Parent = m
	Style.round(m, 14)
	Style.stroke(m, C.ink, 3)
	m.Parent = holder
	return m
end

-- A road between points of a map (fractions of it): ink under a fill, laid again whenever the map resizes.
local function roads(m: GuiObject, points: { { number } }, done: number)
	local strips: { { Frame } } = {}
	for k = 1, #points - 1 do
		local under = Style.frame(m, UDim2.new(), C.ink)
		local fill = Style.frame(m, UDim2.new(), if k < done then C.accent else Color3.fromRGB(250, 236, 205))
		Style.round(under, 7)
		Style.round(fill, 4)
		strips[k] = { under, fill }
	end
	local function lay()
		local size = m.AbsoluteSize
		for k, pair in strips do
			local a = Vector2.new(points[k][1] * size.X, points[k][2] * size.Y)
			local b = Vector2.new(points[k + 1][1] * size.X, points[k + 1][2] * size.Y)
			local mid, d = (a + b) / 2, b - a
			for i, f in pair do
				f.AnchorPoint, f.Position = Vector2.new(0.5, 0.5), UDim2.fromOffset(mid.X, mid.Y)
				f.Size, f.Rotation =
					UDim2.fromOffset(d.Magnitude, if i == 1 then 14 else 8), math.deg(math.atan2(d.Y, d.X))
			end
		end
	end
	m:GetPropertyChangedSignal("AbsoluteSize"):Connect(lay)
	task.defer(lay)
end

-- A paper pill laid over a map.
local function tag(parent: Instance, text: string, at: UDim2, anchor: Vector2): Frame
	local p = Style.pill(parent, UDim2.fromOffset(0, 36), 18)
	p.AutomaticSize, p.AnchorPoint, p.Position, p.ZIndex = Enum.AutomaticSize.X, anchor, at, 6
	local t = Style.text(p, text, 16, C.text, UDim2.fromOffset(0, 36))
	t.AutomaticSize, t.TextXAlignment, t.ZIndex = Enum.AutomaticSize.X, Enum.TextXAlignment.Center, 7
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 14), UDim.new(0, 14)
	pad.Parent = t
	return p
end

-- Whether this player's campaign battles are Rumble Turns (decision 0167 A).
local function rumbles(): boolean
	return StationConfig.RUMBLE_OPEN or player:GetAttribute("Admin") == true
end

-- The daily bounty's card (decision 0174): its twist and prize, or when the next one comes (as drawn: it does not
-- tick). Claimed, it still answers, with the server's refusal.
local function bountyCard(parent: Instance, at: UDim2, short: boolean): TextButton
	local now = Workspace:GetServerTimeNow()
	local day = StationRewards.day(now)
	local o = RumbleCampaign.bounty(S.profile, day)
	local bounty = o.bounty :: RumbleData.Bounty
	local twist = RumbleData.TWISTS[bounty.twist]
	local claimed = RumbleCampaign.claimed(S.profile, day)
	local coins, xp = RumbleCampaign.prize(
		S.profile,
		RumbleData.number(o.stage :: number, bounty.level),
		player:GetAttribute("Friend") == true
	)
	local b = Style.button(parent, "", function()
		if send(if StationConfig.WHEEL_OPEN then "wheel_bounty" else "rumble_bounty") then -- (decision 0199, P12d)
			show(nil)
		end
	end, if claimed then "off" else "primary", UDim2.fromOffset(220, if short then 54 else 104))
	b.Name, b.Position, b.ZIndex = "DailyBounty", at, 8
	local function line(label: TextLabel, y: number)
		label.Position, label.ZIndex, label.TextYAlignment = UDim2.fromOffset(10, y), 9, Enum.TextYAlignment.Top
	end
	line(Style.text(b, "DAILY BOUNTY", 17, C.text, UDim2.new(1, -20, 0, 20)), if short then 6 else 8)
	if short then
		local one = if claimed
			then `Claimed, next in {Format.left(86400 - now % 86400)}`
			else `{twist.name} · {Format.commas(coins)} coins and a card`
		line(Style.small(b, one, 12, C.text, UDim2.new(1, -20, 0, 16)), 30)
		return b
	end
	local about = if StationConfig.WHEEL_OPEN then WheelMode.about(bounty.twist) else twist.about
	line(Style.small(b, `{twist.name}: {about}`, 12, C.text, UDim2.new(1, -20, 0, 32)), 30)
	local prize = if claimed
		then `Claimed, next in {Format.left(86400 - now % 86400)}`
		else `Win {Format.commas(coins)} coins, {Format.commas(xp)} XP and a power card`
	line(Style.small(b, prize, 12, C.text, UDim2.new(1, -20, 0, 32)), 66)
	return b
end

-- The weekly tower's card (decision 0179): your best floor this week and the board's top three.
local function towerCard(parent: Instance, at: UDim2, short: boolean): TextButton
	local open = RumbleCampaign.towerOpen(S.profile)
	local week = RumbleCampaign.week(StationRewards.day(Workspace:GetServerTimeNow()))
	local t = S.profile.tower
	local best = if t and t.week == week then t.best else 0
	local b = Style.button(parent, "", function()
		if send(if StationConfig.WHEEL_OPEN then "wheel_tower" else "rumble_tower") then -- (decision 0199, P12d)
			show(nil)
		end
	end, if open then "primary" else "off", UDim2.fromOffset(220, if short then 54 else 104))
	b.Name, b.Position, b.ZIndex = "WeeklyTower", at, 8
	local function line(label: TextLabel, y: number)
		label.Position, label.ZIndex, label.TextYAlignment = UDim2.fromOffset(10, y), 9, Enum.TextYAlignment.Top
	end
	line(Style.text(b, "WEEKLY TOWER", 17, C.text, UDim2.new(1, -20, 0, 20)), if short then 6 else 8)
	local mine = if not open
		then "Beat region 1's boss to open it"
		elseif best > 0 then `Your best: floor {best}`
		elseif StationConfig.WHEEL_OPEN then "Ten floors of one region"
		else "Every region in one run"
	local rows = string.split(tostring(game:GetService("ReplicatedStorage"):GetAttribute("TowerTop") or ""), "\n")
	if short then -- (a phone has room for the leader's floor, not the board)
		local leader = string.match(rows[1], "floor (%d+)$")
		line(
			Style.small(
				b,
				mine .. (if open and leader then ` · top {leader}` else ""),
				12,
				C.text,
				UDim2.new(1, -20, 0, 16)
			),
			30
		)
		return b
	end
	line(Style.small(b, mine, 12, C.text, UDim2.new(1, -20, 0, 16)), 30)
	local top = if rows[1] == ""
		then "Nobody on the board yet this week."
		else table.concat(rows, "\n", 1, math.min(3, #rows))
	local board = Style.small(b, top, 11, C.text, UDim2.new(1, -20, 0, 52))
	board.TextTruncate = Enum.TextTruncate.AtEnd
	line(board, 48)
	return b
end

-- The world view: the campaign's regions across one land, each with its stars, the locked ones shut.
local function world()
	-- a phone has no room for the painted land (QA sweep, PHN-4: its ten regions lay in one heap): the way on and
	-- the day's cards in a row, then the regions as cards, five or so across
	local phone = Style.compact(App.root.Size.Y.Offset)
	local col, lead, grid, holder, m
	if phone then
		col = Style.column(page, UDim.new(0, 0), UDim.new(1, 0), 1, 6)
		lead, grid = Style.section(col, 1, 6, true), Style.section(col, 2, 6, true)
	else
		holder = Style.frame(page, UDim2.fromScale(1, 1))
		holder.BackgroundTransparency = 1
	end
	if rumbles() then
		local bounty = bountyCard(if lead then lead else page, UDim2.fromOffset(12, 56), phone)
		local tower = towerCard(if lead then lead else page, UDim2.fromOffset(12, 168), phone)
		bounty.LayoutOrder, tower.LayoutOrder = 2, 3
	end
	if holder then
		m = map(holder, "ui_world", Color3.fromRGB(200, 180, 130))
	end
	local here = LevelRules.stage(math.min(S.profile.best + 1, CAMPAIGN * LevelRules.STAGE)).n
	if m then
		roads(m, SPOTS, here)
	end
	for n = 1, CAMPAIGN do
		local st = LevelRules.stage((n - 1) * LevelRules.STAGE + 1)
		local open = st.first <= S.profile.best + 1
		local b = Style.button(
			if grid then grid else m,
			"",
			function()
				if open then
					view, S.wave = "region", math.clamp(S.profile.best + 1, st.first, st.last)
					redraw.waves()
				end
			end,
			if n == here then "primary" elseif open then "ghost" else "off",
			UDim2.fromOffset(if phone then 140 else 124, 54)
		)
		b.LayoutOrder = n
		if m then
			b.AnchorPoint, b.Position, b.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(SPOTS[n][1], SPOTS[n][2]), 5
			-- the badges grow and shrink with the map, so SPOTS never overlap (they are spaced for 124 px on 1000)
			local grow = Instance.new("UIScale")
			local function fit()
				grow.Scale = math.clamp(m.AbsoluteSize.X / 1000, 0.7, 1.2)
			end
			fit()
			m:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
			grow.Parent = b
		end
		local top = Style.small(b, `REGION {n}`, 12, C.muted, UDim2.new(1, -12, 0, 13))
		top.Position, top.ZIndex, top.TextXAlignment = UDim2.fromOffset(6, 4), 6, Enum.TextXAlignment.Center
		local name = Style.text(b, LANDS[n][1], 14, C.text, UDim2.new(1, -12, 0, 17))
		name.Position, name.ZIndex, name.TextXAlignment = UDim2.fromOffset(6, 17), 6, Enum.TextXAlignment.Center
		name.TextTruncate = Enum.TextTruncate.AtEnd
		local sub = Style.small(
			b,
			if open then `★ {starsIn(st)} / {LevelRules.STAGE * 3}` else "Locked",
			12,
			C.muted,
			UDim2.new(1, -12, 0, 14)
		)
		sub.Position, sub.ZIndex, sub.TextXAlignment = UDim2.fromOffset(6, 35), 6, Enum.TextXAlignment.Center
		if not open then
			local lock = Style.icon(b, "ui_lock", 18) -- inside the badge, beside "Locked": on the corner it hit the next badge
			lock.AnchorPoint, lock.Position, lock.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(0.5, -32, 0, 42), 7
		end
	end
	if m then
		tag(m, "Your ranch valley", UDim2.fromOffset(12, 12), Vector2.zero)
	end
	-- "Continue" only with a run kept for the region (QA sweep, PLAY-42: it said so with nothing to continue)
	local run = rumbles()
		and RumbleCampaign.kept(
			S.profile,
			here,
			#StationProgress.fighters(S.profile),
			math.floor(Workspace:GetServerTimeNow())
		)
	local go = Style.button(
		if lead then lead else m,
		`{if rumbles() and not run then "Start" else "Continue:"} Region {here}`,
		function()
			view = "region"
			S.wave = math.min(S.profile.best + 1, CAMPAIGN * LevelRules.STAGE)
			redraw.waves()
		end,
		"good",
		UDim2.fromOffset(240, 54)
	)
	go.LayoutOrder, go.TextSize = 1, 19
	if m then
		go.AnchorPoint, go.Position, go.ZIndex = Vector2.new(1, 1), UDim2.new(1, -12, 1, -12), 8
	end
end

-- The colour of a region's level line, by RumbleData.odds (decision 0188).
local ODDS = {
	easy = C.good:Lerp(C.ink, 0.3),
	even = C.text,
	hard = C.bad,
}

-- "Needs Lv 16. Your team is Lv 12.": what a region asks for, in place of easy and hard (decision 0188).
local function levelLine(team: { any }, n: number): (string, Color3)
	local need, ours = RumbleData.NEEDS[n], RumbleData.teamLevel(team)
	local odds = RumbleData.odds(team, n)
	local says = if need == 0 then "No training needed." else `Needs Lv {need}. Your team is Lv {ours}.`
	if odds == "hard" and need > 0 and ours >= need then -- (the level is a rare animal's)
		says ..= " Rarer animals would help."
	end
	return says, ODDS[odds]
end

-- A region's War Map: its ten battles on a road to the boss's fort, the picked one under the map with Next.
-- In Rumble Turns a region is one run of ten levels (QA sweep, HUD-3): the nodes are the run's levels and cannot be
-- picked, the run kept for the region flies the banner, and the bar is about the whole region.
local function region(team: { any })
	local st = LevelRules.stage(S.wave)
	local rumble = rumbles()
	local run = if rumble
		then RumbleCampaign.kept(S.profile, st.n, #team, math.floor(Workspace:GetServerTimeNow()))
		else nil
	local phone = Style.compact(App.root.Size.Y.Offset)
	local holder = Style.frame(page, UDim2.new(1, 0, 1, if phone then -96 else -104))
	holder.BackgroundTransparency = 1
	local m: GuiObject = if phone then holder else map(holder, `ui_region_{st.n}`, LANDS[st.n][2])
	if not phone then
		roads(m, ROAD, math.max(S.profile.best - st.first + 2, if run then run.level else 0))
	end
	for k, at in ROAD do
		local w = st.first + k - 1
		local boss = w % LevelRules.BOSS_EVERY == 0
		local cleared, open = w <= S.profile.best, w <= S.profile.best + 1
		local won = run ~= nil and k < run.level -- in the run kept: its stars are the run's until the boss falls
		local side = if phone then 30 elseif boss then 70 else 52
		local b: GuiObject
		if rumble then
			local here = k == (if run then run.level else 1)
			local colour = if here then C.accent elseif cleared or won then C.good elseif boss then C.bad else C.card
			b = Style.frame(m, UDim2.fromOffset(side, side), colour)
			Style.round(b, side / 2)
			Style.stroke(b, C.ink, 3)
			local n = Style.text(b, if boss then "" else tostring(k), 20, C.text, UDim2.fromScale(1, 1))
			n.TextXAlignment, n.ZIndex = Enum.TextXAlignment.Center, 6
		else
			local button = Style.button(
				m,
				if boss then "" else tostring(w),
				function()
					if open then
						S.wave = w
						redraw.waves()
					end
				end,
				if w == S.wave
					then "primary"
					elseif cleared then "good"
					elseif boss then "danger"
					elseif open then "ghost"
					else "off",
				UDim2.fromOffset(side, side)
			)
			button.TextSize = 20
			Style.radius(button, side / 2)
			b = button
		end
		b.AnchorPoint, b.ZIndex = Vector2.new(0.5, 0.5), 5
		b.Position = if phone then UDim2.new(0.5, (k - 5.5) * 42, 0, 62) else UDim2.fromScale(at[1], at[2])
		if boss then
			local helm = Style.icon(b, "ui_boss", if phone then 30 else 54)
			helm.AnchorPoint, helm.Position, helm.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.45), 7
		end
		-- the next battle flies the banner; in Rumble Turns the level a kept run goes on from
		local flies = if run then k == run.level else w == S.profile.best + 1
		if flies then
			local flag = Style.icon(b, "ui_flag", if phone then 22 else 40)
			flag.AnchorPoint, flag.Position, flag.ZIndex = Vector2.new(0, 1), UDim2.new(0.6, 0, 0, 6), 8
		end
		local got = StationProgress.starsOf(S.profile, w)
		if run and won then
			got = math.max(got, run.stars[k] or 0)
		end
		if (cleared or won) and not phone then -- (a phone's row has no room: the title counts the region's stars)
			local stars = Style.text(
				m,
				string.rep("★", got) .. string.rep("☆", 3 - got),
				16,
				C.accent,
				UDim2.fromOffset(70, 18)
			)
			stars.AnchorPoint, stars.Position = Vector2.new(0.5, 0), UDim2.new(at[1], 0, at[2], side / 2 + 2)
			stars.TextXAlignment, stars.ZIndex = Enum.TextXAlignment.Center, 6
			Style.outline(stars)
		end
	end
	tag(
		m,
		`Region {st.n} of {CAMPAIGN}: {LANDS[st.n][1]} · ★ {starsIn(st)} / {LevelRules.STAGE * 3}`,
		UDim2.new(0.5, 0, 0, if phone then 4 else 12),
		Vector2.new(0.5, 0)
	)
	local back = Style.button(m, "‹ World", function()
		view = "world"
		redraw.waves()
	end, "ghost", UDim2.fromOffset(110, 44))
	back.Position, back.ZIndex, back.TextSize = UDim2.fromOffset(12, if phone then 0 else 12), 8, 17
	back:SetAttribute("Sound", "close")
	for _, step in { -1, 1 } do -- the regions either side
		local n = st.n + step
		local open = n >= 1 and n <= CAMPAIGN and (n - 1) * LevelRules.STAGE + 1 <= S.profile.best + 1
		local arrow = Style.button(m, if step < 0 then "‹" else "›", function()
			if open then
				local to = LevelRules.stage((n - 1) * LevelRules.STAGE + 1)
				S.wave = math.clamp(S.profile.best + 1, to.first, to.last)
				redraw.waves()
			end
		end, if open then "ghost" else "off", UDim2.fromOffset(44, 44))
		arrow.AnchorPoint, arrow.ZIndex, arrow.TextSize = Vector2.new(1, 0), 8, 26
		arrow.Position = UDim2.new(1, if step < 0 then -62 else -12, 0, if phone then 0 else 12)
	end

	-- the battle picked: who, how strong, what it pays, and Next to the launch panel
	local bar = Style.card(page, UDim2.new(1, -8, 0, 88))
	bar.AnchorPoint, bar.Position = Vector2.new(0, 1), UDim2.new(0, 4, 1, -6)
	local boss = if S.wave % LevelRules.BOSS_EVERY == 0 then LevelRules.boss(S.wave) else nil
	if rumble then -- Rumble Turns' boss of the region, under its own name (decision 0167 B)
		boss = StationConfig.foe(RumbleData.STAGES[st.n].boss)
	end
	local head = Style.text(
		bar,
		if rumble
			then `Boss: {if boss then boss.name else "?"}`
			elseif boss then `Battle {S.wave}: {(boss :: StationConfig.Foe).name}`
			else `Battle {S.wave}`,
		22,
		C.text,
		UDim2.new(0.5, 0, 0, 28)
	)
	head.Position, head.ZIndex, head.TextTruncate = UDim2.fromOffset(16, 10), 3, Enum.TextTruncate.AtEnd
	local ours, theirs = BattleRules.teamPower(team, 1), LevelRules.power(S.wave)
	local needs, tint = "", C.text
	if rumble then
		needs, tint = levelLine(team, st.n)
	end
	local odds = Style.small(
		bar,
		if rumble
			then `{if run then `Your run waits at level {run.level}` else "Ten levels in one run"} · {needs}`
			else `{#LevelRules.enemies(S.wave)} of the Legion · {if ours >= theirs
				then "you are stronger"
				else "they are stronger"}`,
		14,
		if rumble then tint elseif ours >= theirs then C.good:Lerp(C.ink, 0.3) else C.bad,
		UDim2.new(0.5, 0, 0, 18)
	)
	odds.Position, odds.ZIndex = UDim2.fromOffset(16, 42), 3
	local coinsWon, xpWon = StationProgress.payout(S.profile, S.wave, player:GetAttribute("Friend") == true)
	local later: string? = nil
	if rumble then -- Rumble Turns banks a level's replay share as it is won, the rest when the boss falls (0167 G)
		-- the whole region's pay: each level's share unless it was banked today (it banks once a day, decision
		-- 0168), and what the boss's fall adds to them all
		local day = StationRewards.day(Workspace:GetServerTimeNow())
		local banked, last = 0, { coins = 0, xp = 0 }
		coinsWon, xpWon = 0, 0
		for w = st.first, st.last do
			local won, rest = RumbleCampaign.pays(S.profile, w, player:GetAttribute("Friend") == true)
			if RumbleCampaign.banked(S.profile, w, day) then
				banked += 1
			else
				coinsWon, xpWon = coinsWon + won.coins, xpWon + won.xp
			end
			last.coins, last.xp = last.coins + rest.coins, last.xp + rest.xp
		end
		coinsWon, xpWon = coinsWon + last.coins, xpWon + last.xp
		later = "for all ten levels"
		if last.coins + last.xp > 0 then
			later ..= ` · {Format.commas(last.coins)} coins and {last.xp} XP of it when the boss falls`
		end
		if banked > 0 then
			later ..= ` · {banked} banked today`
		end
	end
	local pay = Instance.new("Frame")
	pay.BackgroundTransparency, pay.ZIndex = 1, 3
	pay.Position, pay.Size = UDim2.fromOffset(16, 62), UDim2.new(0.5, 0, 0, 22)
	Style.list(pay, 12, true).VerticalAlignment = Enum.VerticalAlignment.Center
	pay.Parent = bar
	Style.amount(pay, "coins", Format.commas(coinsWon))
	Style.amount(pay, "xp", `{xpWon} XP`)
	if later then
		local more = Style.small(pay, later, 13, C.muted, UDim2.fromOffset(0, 22))
		more.AutomaticSize, more.TextWrapped, more.LayoutOrder = Enum.AutomaticSize.X, false, 9
	end
	-- (Rumble Turns: named for what the launch panel behind it starts, where the items are picked)
	local next = if run then `Resume level {run.level}` elseif rumble then `Start Region {st.n}` else "Next  ›"
	local go = Style.button(bar, next, function()
		view = "launch"
		redraw.waves()
	end, "good", UDim2.fromOffset(180, 60))
	go.AnchorPoint, go.Position, go.TextSize =
		Vector2.new(1, 0.5), UDim2.new(1, -14, 0.5, -2), if rumble then 18 else 24
end

-- The launch panel of Rumble Turns' campaign (decision 0167 I): region `n`'s stage of ten levels, who is in it, and
-- Start, or Resume when a run is kept for it. The two items are picked here once they are open (0167 E).
local slots = { pods = true, horn = true } :: { [string]: boolean }
local function stagePanel(left: Instance, right: Instance, team: { any }, n: number)
	local stage = RumbleData.STAGES[n]
	local card = Style.card(left, UDim2.new(1, -8, 0, 0))
	card.AutomaticSize, card.LayoutOrder = Enum.AutomaticSize.Y, 3
	local inner = Instance.new("Frame")
	inner.BackgroundTransparency = 1
	inner.Size, inner.AutomaticSize = UDim2.fromScale(1, 0), Enum.AutomaticSize.Y
	Style.list(inner, 10)
	Style.pad(inner, 14)
	inner.Parent = card
	Style.text(inner, `Region {n}: {LANDS[n][1]}`, 24, C.text, UDim2.new(1, 0, 0, 30)).LayoutOrder = 1
	Style.small(
		inner,
		if StationConfig.WHEEL_OPEN
			then "Wheel Duel · spin the reels, time the hits, your own team"
			else "Rumble Turns · turn by turn, your own team",
		13,
		C.muted,
		UDim2.new(1, 0, 0, 18)
	).LayoutOrder =
		2
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size, row.AutomaticSize, row.LayoutOrder = UDim2.fromScale(1, 0), Enum.AutomaticSize.Y, 3
	Style.list(row, 8, true, true)
	row.Parent = inner
	local seen = {}
	for _, pool in stage.pools do
		for _, id in pool do
			if not seen[id] then
				seen[id] = true
				foeCard(row, { s = id }, 1)
			end
		end
	end
	foeCard(row, { s = stage.boss, boss = true }, 1)
	-- (decision 0168, batch 4: a run can be left between two levels, and the boss tried once more)
	local rule = Style.text(
		inner,
		"Ten levels back to back. Leave between two levels and your run waits an hour. Lose to the boss and you get one more go.",
		16,
		C.text,
		UDim2.new(1, 0, 0, 44)
	)
	rule.LayoutOrder, rule.TextWrapped = 4, true
	local pays = Style.small(
		inner,
		"Each level you win pays at once, once a day. When the boss falls: the rest of a first clear's pay, the stars and a card chest.",
		13,
		C.muted,
		UDim2.new(1, 0, 0, 34)
	)
	pays.LayoutOrder, pays.TextWrapped = 5, true
	if n == 3 then -- (QA sweep, ECO-18: region 3 is sized for a team with a Titan; the Region 2 boss's goal gives one)
		local has, paid = S.profile.titan ~= nil, table.find(S.profile.goals, "boss20") ~= nil
		local titan = Style.small(
			inner,
			if has
				then "Your Titan fights beside your team here: this region is sized for a team of four."
				elseif paid then "No Titan in its slot: open Animals and put yours in. This region needs one."
				else "Your first Titan comes when the Region 2 boss falls. This region needs one.",
			13,
			if has then C.muted elseif paid then C.bad else C.text,
			UDim2.new(1, 0, 0, 34)
		)
		titan.LayoutOrder, titan.TextWrapped = 6, true
	end

	Style.text(right, "Your team", 20, C.text, UDim2.new(1, -8, 0, 26)).LayoutOrder = 0
	Style.small(
		right,
		`{Format.plural(#team, "animal")} · power {Format.commas(Hud.teamPower())}`,
		13,
		C.muted,
		UDim2.new(1, -8, 0, 18)
	).LayoutOrder =
		1
	if RumbleCampaign.unlocks(S.profile.best).items and not StationConfig.WHEEL_OPEN then -- (the Wheel has no items, decision 0199, P15a)
		Style.small(right, "Two items for the run", 13, C.muted, UDim2.new(1, -8, 0, 18)).LayoutOrder = 2
		for k, id in { "pods", "feather", "gourd", "horn" } do
			local b = Style.button(right, RumbleData.ITEMS[id].name, function()
				local held = 0
				for _ in slots do
					held += 1
				end
				if slots[id] then
					slots[id] = nil
				elseif held < 2 then
					slots[id] = true
				else
					Style.toast(App.screen, "Two items at most: tap one to put it back", nil, "bad")
				end
				redraw.waves()
			end, if slots[id] then "good" else "ghost", UDim2.new(1, -8, 0, 44))
			b.LayoutOrder, b.TextSize = 1 + 2 * k, 15
			local about = Style.small(right, RumbleData.ITEMS[id].about, 12, C.muted, UDim2.new(1, -8, 0, 0))
			about.LayoutOrder, about.AutomaticSize, about.TextWrapped = 2 + 2 * k, Enum.AutomaticSize.Y, true
		end
	end
	local ok, why = RumbleCampaign.canStart(S.profile, n)
	-- (the Wheel's kept run is in the server's memory, so the panel cannot know it: it says Start and the server resumes it)
	local run = if ok and not StationConfig.WHEEL_OPEN
		then RumbleCampaign.kept(S.profile, n, #team, math.floor(Workspace:GetServerTimeNow()))
		else nil
	local go = Style.button(
		right,
		if run
			then `Resume level {run.level}`
			elseif ok then `Start Region {n}`
			elseif why == "no_team" then "No team yet: see Animals"
			else "Locked",
		function()
			local ids = {}
			for id in slots do
				table.insert(ids, id)
			end
			-- (decision 0199, P15a: the Wheel's region, with no items, once it is open)
			local started = if StationConfig.WHEEL_OPEN
				then send("wheel_campaign", n)
				else send("rumble_campaign", n, table.concat(ids, ","))
			if started then -- (refused: `send` says why)
				show(nil)
			end
		end,
		if ok then "danger" else "off",
		UDim2.new(1, -8, 0, 62)
	)
	go.LayoutOrder, go.TextSize = 11, 22
	if Style.compact(App.root.Size.Y.Offset) then -- the rest scrolls above it (QA sweep, PHN-5: three swipes down)
		local sheet = left.Parent :: GuiObject
		(left :: GuiObject).Size = UDim2.new(1, 0, 1, -62)
		go.AnchorPoint, go.Position, go.Size = Vector2.new(0, 1), UDim2.new(0, 4, 1, -4), UDim2.new(1, -12, 0, 52)
		go.Parent = sheet
	end
	local note = Style.small(
		right,
		if why == "no_team"
			then "Your team is empty: open Animals and put one on it."
			elseif not ok then `Clear Region {n - 1}: {LANDS[math.max(1, n - 1)][1]} first.`
			elseif run and run.retry then "One more go at the boss, with your team rested."
			elseif run then "Your run was kept: it goes on from this level's start."
			else "A run is kept for an hour if you leave between two levels, or leave the game.",
		13,
		if ok then C.muted else C.bad,
		UDim2.new(1, -8, 0, 36)
	)
	note.LayoutOrder, note.TextWrapped = 12, true
end

-- The launch panel: the battle in full and who fights it (the loan, the portal's ring, invites), then Fight.
local function launch(team: { any })
	local phone = Style.compact(App.root.Size.Y.Offset)
	local left = Style.column(page, UDim.new(0, 0), if phone then UDim.new(1, 0) else UDim.new(1, -294), 1, 10)
	local back = Style.button(left, "‹ War Map", function()
		view = "region"
		redraw.waves()
	end, "ghost", UDim2.fromOffset(150, 44))
	back.LayoutOrder, back.TextSize = -100, 17
	back:SetAttribute("Sound", "close")
	local right = if phone
		then Style.section(left, 9, 8)
		else Style.column(page, UDim.new(1, -282), UDim.new(0, 282), 3, 8)
	if rumbles() then
		stagePanel(left, right, team, LevelRules.stage(S.wave).n)
		return
	end
	wavePanel(left, team)
	partyColumn(right, team)
end

-- The Modes tab: every mode to come, each a tile that a later update opens.
local function modes()
	local col = Style.column(page, UDim.new(0, 0), UDim.new(1, 0), 1, 14, true)
	local head = Style.text(col, "Modes", 22, C.text, UDim2.new(1, -8, 0, 28))
	head.LayoutOrder = 0
	for k, mode in MODES do
		local card = Style.card(col, UDim2.fromOffset(230, 150))
		card.LayoutOrder = k
		local name = Style.text(card, mode[1], 19, C.text, UDim2.new(1, -24, 0, 24))
		name.Position, name.ZIndex = UDim2.fromOffset(12, 12), 3
		local kind = Style.chip(card, mode[2], C.cardHi, C.ink)
		kind.Position, kind.ZIndex = UDim2.fromOffset(12, 42), 3
		local line = Style.small(card, mode[3], 13, C.muted, UDim2.new(1, -24, 0, 36))
		line.Position, line.ZIndex, line.TextWrapped = UDim2.fromOffset(12, 72), 3, true
		local soon = Style.chip(card, "Coming in an update", C.off, C.muted)
		soon.Position, soon.ZIndex = UDim2.fromOffset(12, 114), 3
		local lock = Style.icon(card, "ui_lock", 34)
		lock.AnchorPoint, lock.Position, lock.ZIndex = Vector2.new(1, 0), UDim2.new(1, -8, 0, 8), 3
	end
end

-- The Events tab: the Breach's hour (BreachRules), and the weekly events to come.
local function events()
	local col = Style.column(page, UDim.new(0, 0), UDim.new(1, 0), 1, 12)
	local head = Style.text(col, "Events", 22, C.text, UDim2.new(1, -8, 0, 28))
	head.LayoutOrder = 0
	local now = Workspace:GetServerTimeNow()
	local left = math.ceil(now / BreachRules.EVERY) * BreachRules.EVERY - now
	for k, e in
		{
			{
				"The Breach",
				`Every hour on the hour a boss comes through the War Portal: stand in the hub and your Titan, or your best animal, fights it. Next in {math.ceil(
					left / 60
				)} min.`,
				true,
			},
			{ "Weekly Warlord", "Squads race for the most damage on the Legion Warlord. Coming in an update.", false },
		}
	do
		local card = Style.card(col, UDim2.new(1, -8, 0, 92), if e[3] then C.bad else nil)
		card.LayoutOrder = k
		local name = Style.text(card, e[1], 19, C.text, UDim2.new(1, -28, 0, 24))
		name.Position, name.ZIndex = UDim2.fromOffset(14, 12), 3
		local line = Style.small(card, e[2], 14, C.muted, UDim2.new(1, -28, 0, 44))
		line.Position, line.ZIndex, line.TextWrapped = UDim2.fromOffset(14, 40), 3, true
	end
end

redraw.waves = function()
	Style.clear(page)
	Style.clear(waves.chips)
	Style.clear(waves.count)
	Style.clear(waves.tabs)
	S.wave = math.clamp(S.wave, 1, math.min(S.profile.best + 1, LevelRules.LAST))
	local total = StationProgress.starTotal(S.profile)
	-- Rumble Turns counts regions and levels, not waves: only its Rift Dive tab is the old climb (QA sweep, PLAY-22)
	waves.title.Text = if rumbles() then "War Map" else "Wave Portal"
	if not rumbles() or tab == "rift" then
		Style.chip(waves.chips, `Best: wave {S.profile.best}`)
	end
	Style.chip(
		waves.chips,
		`{total} stars · next chest at {(S.profile.chests + 1) * StationProgress.CHEST_STARS}`,
		C.gold,
		C.ink
	)
	for _, t in
		{
			{ "campaign", "Campaign", "ui_tab_campaign" },
			{ "rift", "Rift Dive", "ui_tab_rift" },
			-- (no Modes tab until a mode opens: all seven were padlocks. QA sweep, PLAY-36 and REL-10. `modes` draws it)
			{ "events", "Events", "ui_tab_events" },
		}
	do
		local b = Style.tab(waves, t[2], tab == t[1], function()
			tab, view = t[1], "world"
			redraw.waves()
		end)
		local icon = Style.icon(b, t[3], 32)
		icon.AnchorPoint, icon.Position, icon.ZIndex = Vector2.new(0, 0.5), UDim2.new(0, 8, 0.5, -2), 4
		((b:FindFirstChild("Label") :: TextLabel):FindFirstChild("Inset") :: UIPadding).PaddingLeft = UDim.new(0, 48)
	end
	local team = StationProgress.fighters(S.profile)
	-- (Style.column: each tab, each view of the campaign and a phone's picked wave keep their own place)
	page:SetAttribute("View", `{tab}/{view}/{waveDetail}`)
	if tab == "campaign" then
		if view ~= "world" and S.wave > CAMPAIGN * LevelRules.STAGE then -- past the campaign: its last region
			S.wave = CAMPAIGN * LevelRules.STAGE
		end
		if view == "world" then
			world()
		elseif view == "region" then
			region(team)
		else
			launch(team)
		end
		return
	elseif tab == "modes" then
		return modes()
	elseif tab == "events" then
		return events()
	end
	-- the Rift Dive tab: until the spire is built, the old climb to wave 300 (stages, road, wave, party)
	local st = LevelRules.stage(S.wave)
	local phone = Style.compact(App.root.Size.Y.Offset)
	if phone and waveDetail then -- the picked wave and who fights it, full-screen (STATION-161)
		local col = Style.column(page, UDim.new(0, 0), UDim.new(1, 0), 1, 10)
		Style.back(col, function()
			waveDetail = false
			redraw.waves()
		end)
		wavePanel(Style.section(col, 1, 10), team)
		partyColumn(Style.section(col, 2, 8), team)
		return
	end
	local list = if phone then Style.column(page, UDim.new(0, 0), UDim.new(1, 0), 1, 12) else nil
	stageList(
		if list then Style.section(list, 2, 8) else Style.column(page, UDim.new(0, 0), UDim.new(0, 240), 1, 8),
		st.n
	)
	local mid = if list
		then Style.section(list, 1, 10)
		else Style.column(page, UDim.new(0, 252), UDim.new(1, -546), 2, 10)
	local cleared, stars = 0, 0
	for w = st.first, st.last do
		cleared += if w <= S.profile.best then 1 else 0
		stars += StationProgress.starsOf(S.profile, w)
	end
	local title = Style.text(mid, `Stage {st.n} · {st.name}`, 22, C.text, UDim2.new(1, -8, 0, 28))
	title.LayoutOrder = 0
	local sub = Style.small(
		mid,
		`{cleared} of {LevelRules.STAGE} cleared · {stars} of {LevelRules.STAGE * 3} stars`,
		13,
		C.muted,
		UDim2.new(1, -8, 0, 18)
	)
	sub.LayoutOrder = 1
	road(mid, st)
	if list then -- a phone: pick a wave on the road to see it and fight it
		local hint =
			Style.small(mid, "Tap a wave to see who is coming and fight it.", 13, C.muted, UDim2.new(1, -8, 0, 18))
		hint.LayoutOrder = 99
		return
	end
	wavePanel(mid, team)
	partyColumn(Style.column(page, UDim.new(1, -282), UDim.new(0, 282), 3, 8), team)
end

-- Region `n`'s War Map (HudRumble: the way back after its boss has fallen), its boss's battle picked. When that
-- clear was the save's furthest and a region follows, the next region's map with its first battle picked: the big
-- "Next" then starts what is new, where it started the region just cleared again (QA sweep, CMP-9). The region
-- before is one ‹ away, to replay.
App.warMap = function(n: number)
	local first = S.profile ~= nil and S.profile.best == n * LevelRules.STAGE and n < CAMPAIGN
	local at = (if S.profile then S.profile.best else 0) + 1 -- a region not yet cleared (HudTour): its next battle
	S.wave = if at <= n * LevelRules.STAGE then at else n * LevelRules.STAGE + (if first then 1 else 0)
	waveDetail, tab, view = false, "campaign", "region"
	show("waves")
end

function S.openWaves()
	S.wave = if S.profile then math.min(S.profile.best + 1, LevelRules.LAST) else 1
	waveDetail, tab, view = false, "campaign", "world"
	show("waves")
end

return nil
