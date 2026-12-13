--!strict
-- The tutorial after the Professor's battle (decision 0170): welcome, buy three eggs, walk to the nests and open
-- them, meet the team, train one, look round the menus while it cooks, bring it back, upgrade the Hatchery, and the
-- War Map. The save's step is the server's (StationIntro); this shows its card, rings what to press (HudGuide reads
-- `S.tourWay`) and sends "next" for the cards that only tell.
-- One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local StationConfig = require(Shared:WaitForChild("StationConfig"))
local StationIntro = require(Shared:WaitForChild("StationIntro"))
local StationRules = require(Shared:WaitForChild("StationRules"))
local Portrait = require(script.Parent:WaitForChild("Portrait"))
local Style = require(script.Parent:WaitForChild("Style"))
local request = ReplicatedStorage:WaitForChild("StationsRemotes"):WaitForChild("Request") :: RemoteFunction
local App: any = require(script.Parent:WaitForChild("HudApp"))
local S = App.S
local C = App.C
local Hud = App.Hud
local root = App.root
local screen = App.screen
local show = App.show
local send = App.send
local N = Style.N
local player = Players.LocalPlayer

-- Every word of the tutorial, to edit here (decision 0170 lists them)
local WORDS = {
	welcome = "Well fought! The Legion dropped 300 coins and 9 power cards. Now let's get you animals of your own.",
	buy = "Eggs are how animals join you. Buy three Meadow Eggs.",
	bought = "Eggs bought: %d of %d",
	hatch = "Your eggs are in the nests. Follow the gold line and open them.",
	left = "Eggs left: %d",
	nest = "▼ Your egg",
	joined = "%s joined. %s",
	attack = "Attack hits hard.",
	defense = "Defence takes the hits.",
	utility = "Utility heals.",
	team = "This is your team!",
	train = "Training makes an animal stronger, even while you are away. Open Animals, pick one and press Train.",
	cooking = "Your animal is training while you look around.",
	training = "Training: a new level in %d seconds.",
	collect = "New level! Open Animals and press Stop to bring your animal back.",
	upgrade = "Here are 400 coins from me. Open Ranch and upgrade the Hatchery: it gives you a fourth nest.",
	fourth = "A fourth nest!",
	map = "Win Region 1's battles for coins, XP, stars and faster training. Beat its boss for 3 new power cards.",
	next = "Next",
	help = "Help me",
	finish = "Finish",
	done = "You are ready! Here are 300 coins for the road.",
}
-- the menus' cards, in order, each ringing its button
local MENUS = {
	{ ring = { "ToBattle" }, words = "The War Map: every battle against the Legion." },
	{ ring = { "Animals" }, words = "Animals: your herd. Pick your team and train them here." },
	{ ring = { "Eggs" }, words = "Eggs: buy new ones, and see what is hatching." },
	{ ring = { "Ranch", "More" }, words = "Ranch: spend coins to make your buildings better." },
	{ ring = { "GoalStrip" }, words = "The strip at the top says what to do next, and what you win for it." },
}
-- what a doing step rings: the first of these on screen, deepest first (HudGuide)
local RINGS: { [string]: { string } } = {
	buy = { "Buy 1", "Eggs" },
	train = { "Train", "AnimalCard", "Animals" },
	collect = { "Stop", "TrainingCard", "Animals" },
	upgrade = { "Upgrade:hatchery", "Ranch menu", "Ranch", "More" },
	map = { "Start Region 1" },
}
-- where each step is on HudIntro's dots (1 the Professor, 2 the battle)
local DOT = {
	welcome = 3,
	buy = 3,
	hatch = 4,
	team = 4,
	train = 5,
	menus = 6,
	collect = 7,
	upgrade = 8,
	map = 9,
}
local TELLS = { welcome = true, team = true, menus = true, map = true } -- cards with their own button
local HELP_AFTER = 30 -- seconds at a doing step before "Help me" comes up (at once with a gamepad)

local on = false
local step: string? = nil -- the step on screen
local since, pressedAt = 0, 0 -- os.clock() when the step came up, and at the last press
local menu = 1 -- which of MENUS
local herd = 0 -- the newest animal's id already told of
local joined = "" -- the last hatch's line
local moment = 0 -- os.clock() until which the camera shows the fourth nest
local pressed: () -> ()

-- A TextButton with no words: the ranch under a telling card cannot be pressed.
local veil = Instance.new("TextButton")
veil.Name, veil.Text, veil.AutoButtonColor, veil.Visible, veil.ZIndex = "TourVeil", "", false, false, 28
veil.Size, veil.BackgroundColor3, veil.BackgroundTransparency, veil.BorderSizePixel =
	UDim2.fromScale(1, 1), C.night, 0.7, 0
veil.Parent = root
local card = Style.panel(root, UDim2.fromOffset(580, 120))
card.Name, card.Visible, card.ZIndex = "TourCard", false, 30
local dots = App.introDots(card)
local text = Style.text(card, "", 17, C.text)
text.Position, text.AutomaticSize, text.ZIndex = UDim2.fromOffset(16, 32), Enum.AutomaticSize.None, 31
local detail = Style.small(card, "", 14, C.muted)
detail.AutomaticSize, detail.ZIndex = Enum.AutomaticSize.None, 31
local faces = Instance.new("Frame") -- the team, on its card
faces.BackgroundTransparency, faces.ZIndex = 1, 31
faces.AnchorPoint, faces.Position, faces.Size = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 62), UDim2.fromOffset(330, 92)
Style.list(faces, 12, true).HorizontalAlignment = Enum.HorizontalAlignment.Center
faces.Parent = card
local button = Style.button(card, "", function()
	pressed()
end, "good", UDim2.fromOffset(150, 46))
button.ZIndex, button.TextSize = 31, 19
local cap = Style.key(button, "Space")
cap.AnchorPoint, cap.Position = Vector2.new(1, 0.5), UDim2.new(1, -8, 0.5, 0)
local speaker = App.professor(card, 130) -- the Professor, beside his words (decision 0184)
if speaker then
	speaker.AnchorPoint, speaker.Position = Vector2.new(1, 0), UDim2.fromOffset(-6, 0)
end

-- The gold line from the player's feet to the next egg's nest, and the word over it: seen by this player alone.
local mark = Instance.new("Part")
mark.Name, mark.Size, mark.Transparency = "TourNest", Vector3.one, 1
mark.Anchored, mark.CanCollide, mark.CanQuery, mark.CanTouch = true, false, false, false
local goal = Instance.new("Attachment")
goal.Parent = mark
local beam = Instance.new("Beam")
beam.Attachment1, beam.FaceCamera, beam.Width0, beam.Width1 = goal, true, 1.2, 1.2
beam.Color, beam.Transparency = ColorSequence.new(N.gold), NumberSequence.new(0.25)
beam.LightEmission, beam.LightInfluence = 1, 0
beam.Parent = mark
local board = Instance.new("BillboardGui")
board.Size, board.StudsOffset, board.AlwaysOnTop = UDim2.fromOffset(170, 32), Vector3.new(0, 5, 0), true
board.Parent = mark
local over = Style.text(board, WORDS.nest, 20, N.gold, UDim2.fromScale(1, 1))
over.TextXAlignment, over.TextStrokeTransparency = Enum.TextXAlignment.Center, 0.2
local feet: Attachment? = nil

local function lineTo(k: number?)
	local nest: BasePart? = nil
	for _, p in if k then CollectionService:GetTagged("Egg") else {} do
		local shell = p.Parent
		if
			p:GetAttribute("Ranch") == player:GetAttribute("Ranch")
			and p:GetAttribute("Index") == k
			and shell
			and shell:IsA("BasePart")
		then
			nest = shell
		end
	end
	local body = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if nest and body then
		if feet == nil or feet.Parent ~= body then -- (a new character after a reset)
			local a = Instance.new("Attachment")
			a.Position, a.Parent = Vector3.new(0, -2, 0), body
			feet, beam.Attachment0 = a, a
		end
		mark.CFrame, mark.Parent = nest.CFrame, Workspace
	else
		mark.Parent = nil
	end
end

local function hide()
	card.Visible, veil.Visible, mark.Parent, S.tourWay = false, false, nil, nil
end

local function training(): any
	for _, a in S.profile.animals do
		if a.at then
			return a
		end
	end
	return nil
end

-- Seconds until the training animal's level lands (the tutorial's takes StationIntro.TRAIN_SECONDS).
local function left(a: any): number
	local stat = (StationConfig.station(a.at) :: StationConfig.Station).stat
	local lv = if a.trained then a.trained[stat] else 0
	local need = (math.floor(lv) + 1 - lv) * StationRules.levelSeconds(math.floor(lv) + 1)
	return math.ceil(need - (Workspace:GetServerTimeNow() - a.since))
end

local function teamFaces()
	Style.clear(faces)
	for k, a in S.profile.animals do
		if k > StationIntro.EGGS then
			break
		end
		local box = Instance.new("Frame")
		box.BackgroundTransparency, box.LayoutOrder, box.Size, box.ZIndex = 1, k, UDim2.fromOffset(100, 92), 31
		box.Parent = faces
		local view = Portrait.new(
			box,
			StationRules.assetOf(a.s, a.v),
			{ size = UDim2.fromOffset(68, 68), background = C.cardHi }
		)
		view.AnchorPoint, view.Position = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0)
		Style.round(view, 14)
		local word = Style.small(box, (WORDS :: any)[StationRules.role(a)] or "", 12, C.muted)
		word.AutomaticSize, word.ZIndex = Enum.AutomaticSize.None, 31
		word.Position, word.Size, word.TextXAlignment =
			UDim2.fromOffset(-10, 72), UDim2.new(1, 20, 0, 18), Enum.TextXAlignment.Center
	end
end

-- The fourth nest, a moment after it is bought.
local function showNest()
	for _, floor in CollectionService:GetTagged("RanchNest") do
		local camera = Workspace.CurrentCamera
		if floor:IsA("BasePart") and floor:GetAttribute("Ranch") == player:GetAttribute("Ranch") and camera then
			moment = os.clock() + 3
			show(nil)
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = CFrame.lookAt(floor.Position + Vector3.new(14, 15, 14), floor.Position)
			task.delay(3, function()
				camera.CameraType = Enum.CameraType.Custom
			end)
		end
	end
end

local function enter(to: string, from: string?)
	step, since, menu = to, os.clock(), 1
	show(nil)
	if to == "hatch" or to == "buy" then
		herd, joined = 0, ""
		for _, a in S.profile.animals do
			herd = math.max(herd, a.id)
		end
	elseif to == "team" then
		teamFaces()
	elseif to == "map" then
		if from == "upgrade" then
			showNest()
		end
		task.delay(if from == "upgrade" then 3 else 0, function()
			if on and step == "map" then
				App.warMap(1)
			end
		end)
	end
end

-- The doing steps' "Help me": the same press the player would make. A refused one asks the server to let them past,
-- which it does once they have been here StationIntro.PASS_AFTER.
local function help()
	local ok = false
	if step == "buy" then
		ok = send("buy", StationIntro.EGG)
	elseif step == "hatch" then
		local k = StationIntro.starterEgg(S.profile)
		if k and os.clock() >= (S.hatchFree or 0) then
			S.hatchFree = os.clock() + 2 -- until "hatched" says how long its scene shows (Hud.openEgg)
			ok = send("open", k)
			if not ok then
				S.hatchFree = 0
			end
		end
	elseif step == "train" then
		local a = S.profile.animals[1]
		ok = a ~= nil and send("train", a.id, "gym")
	elseif step == "collect" then
		local a = training()
		ok = a ~= nil and send("stop", a.id)
	elseif step == "upgrade" then
		ok = send("upgrade", "hatchery")
	end
	if not ok then
		request:InvokeServer("intro", "next", S.profile.tour)
	end
end

pressed = function()
	if not (on and card.Visible and button.Visible) or os.clock() - math.max(since, pressedAt) < 0.5 then
		return -- (a moment's wait: one press must not answer two cards)
	end
	pressedAt = os.clock()
	Style.sound("press")
	if step == "menus" and menu < #MENUS then
		menu += 1
	elseif step and TELLS[step] then
		request:InvokeServer("intro", "next", S.profile.tour)
	else
		help()
	end
end

UserInputService.InputBegan:Connect(function(input)
	local key = input.KeyCode
	if not on or UserInputService:GetFocusedTextBox() ~= nil then
		return
	end
	-- (on a doing step Space and a gamepad's A are the jump and the menus', so its button takes Enter or Y)
	local tells = step ~= nil and TELLS[step]
	if
		key == Enum.KeyCode.Return
		or (tells and (key == Enum.KeyCode.Space or key == Enum.KeyCode.ButtonA))
		or (not tells and key == Enum.KeyCode.ButtonY)
	then
		pressed()
	end
end)

-- The card: the words, a second line and its button, under the purses. While a menu is open on a doing step it is a
-- strip over the menu's header instead, so it covers none of the menu's buttons (closing it brings the card back).
local function put(words: string, more: string, label: string?, tall: boolean?)
	local W = root.Size.X.Offset
	local small = Style.compact(root.Size.Y.Offset)
	local strip = S.openName ~= nil and (step == "map" or not TELLS[step :: string])
	local w = if strip then math.max(300, math.min(520, W - 220)) else math.min(580, W - 24)
	local h = if strip then 44 elseif tall then 214 elseif small then 110 else 122
	card.Size = UDim2.fromOffset(w, h)
	card.AnchorPoint, card.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, if strip then 2 else 78)
	if speaker then -- only where there is room beside the card
		local height = math.min(h, 150)
		local width = math.floor(height * speaker.Size.X.Offset / speaker.Size.Y.Offset)
		speaker.Size = UDim2.fromOffset(width, height)
		speaker.Visible = not strip and (W - w) / 2 >= width + 8
	end
	local room = w - 32 - (if label and not tall and not strip then 162 else 0)
	text.Text, text.TextSize = words, if strip then 13 elseif small then 15 else 17
	text.Position = UDim2.fromOffset(16, if strip then 6 else 32)
	text.Size = UDim2.fromOffset(if tall then w - 32 else room, if strip then 34 elseif tall then 28 else h - 56)
	text.TextXAlignment = if tall then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
	text.TextYAlignment = Enum.TextYAlignment.Top
	detail.Visible = not strip
	detail.Text, detail.Position, detail.Size = more, UDim2.new(0, 16, 1, -24), UDim2.fromOffset(math.max(80, room), 18)
	local row = card:FindFirstChild("Dots") :: GuiObject
	row.Visible = not strip
	faces.Visible = tall == true and not strip
	button.Visible, button.Text = label ~= nil and not strip, label or ""
	button.AnchorPoint = Vector2.new(1, 1)
	button.Position = UDim2.new(1, -10, 1, -8)
	local pad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	cap.Text = if step and TELLS[step] then (if pad then "A" else "Space") else (if pad then "Y" else "Enter")
	cap.Visible = not Style.touch()
	card.Visible = true
end

local function render()
	local now = step :: string
	local p = S.profile
	dots(DOT[now])
	veil.Visible = TELLS[now] == true and now ~= "map"
	S.tourWay = RINGS[now]
	if now ~= "hatch" then -- (lineTo keeps it in the world: a part moved in and out each frame would blink)
		mark.Parent = nil
	end
	-- the goal strip only on its own card: its goals would talk over the tutorial's
	App.goalStrip.Visible = now == "menus" and MENUS[menu].ring[1] == "GoalStrip"
	local stuck = os.clock() - since > HELP_AFTER or UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	local helpWord = if stuck then WORDS.help else nil
	if now == "welcome" then
		put(WORDS.welcome, "", WORDS.next)
	elseif now == "buy" then
		put(WORDS.buy, string.format(WORDS.bought, #p.animals + #p.eggs, StationIntro.EGGS), helpWord)
	elseif now == "hatch" then
		for _, a in p.animals do
			if a.id > herd then
				herd = a.id
				joined = string.format(WORDS.joined, App.nameOf(a), (WORDS :: any)[StationRules.role(a)] or "")
			end
		end
		local k = StationIntro.starterEgg(p)
		local n = 0
		for _, e in p.eggs do
			n += if e.quick and e.since then 1 else 0
		end
		lineTo(k)
		put(WORDS.hatch, `{joined} {string.format(WORDS.left, n)}`, helpWord)
	elseif now == "team" then
		put(WORDS.team, "", WORDS.next, true)
	elseif now == "train" then
		put(WORDS.train, "", helpWord)
	elseif now == "menus" then
		local a = training()
		S.tourWay = MENUS[menu].ring
		put(MENUS[menu].words, if a then WORDS.cooking else "", WORDS.next)
	elseif now == "collect" then
		local a = training()
		local wait = if a then left(a) else 0
		if wait > 0 then
			S.tourWay = nil
			put(string.format(WORDS.training, wait), "", nil)
		else
			put(WORDS.collect, "", helpWord)
		end
	elseif now == "upgrade" then
		put(WORDS.upgrade, "", helpWord)
	elseif now == "map" then
		put(if os.clock() < moment then WORDS.fourth else WORDS.map, "", WORDS.finish)
	end
end

RunService.Heartbeat:Connect(function()
	if not on or S.profile == nil then
		return
	end
	local now = StationIntro.step(S.profile)
	if now == nil then -- its last step is done, or Region 1 was started from the War Map
		Hud.tourEnd()
		Style.toast(screen, WORDS.done, nil, "info")
		return
	end
	local cover = player.PlayerGui:FindFirstChild("StationsLoading") :: ScreenGui?
	-- (nothing under the loading cover or a hatch's scene)
	if (cover and cover.Enabled) or os.clock() < (S.hatchFree or 0) then
		hide()
		return
	end
	if now ~= step then
		enter(now, step)
	end
	render()
end)

-- The tutorial goes on from the save's step.
function Hud.tour()
	show(nil)
	on, step, S.tourNav = true, nil, true
	Hud.introLayout()
end

function Hud.tourEnd()
	on, step = false, nil
	hide()
	App.goalStrip.Visible = true
	S.intro, S.tourNav = false, nil
	Hud.introLayout()
end

return nil
