--!strict
-- The tutorial after the Professor's battles (decision 0170): the walk to the three starter eggs (a gold line to the
-- nests, and the eggs' own prompts), then a few cards round the ranch, ending on the War Map's first region. HudIntro
-- starts it (Hud.tour) and ends a replay (Hud.tourEnd); which part a session starts at is StationIntro's.
-- One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local StationIntro = require(Shared:WaitForChild("StationIntro"))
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
local player = Players.LocalPlayer

-- Every word of the walk and the tour, to edit here (decision 0170 lists them). The tour's cards come in
-- StationIntro.TOUR's order, each under its id.
local WORDS = {
	walk = "Your eggs are waiting! Follow the gold line and open them.",
	left = "Eggs left: %d",
	hatch = "Hatch from here",
	nest = "▼ Your egg",
	nests = "Eggs hatch in the nests at your ranch. Buy new eggs with coins in Eggs.",
	train = "Train an animal in Animals to make it stronger. It cannot fight until it is back.",
	upgrade = "Spend coins in Ranch to make your buildings better.",
	goals = "The strip at the top says what to do next, and what you win for it.",
	map = "Time to fight the Legion! The War Map shows every battle.",
	region = "This is Region 1. Press Finish, then Next to fight.",
	next = "Next",
	openMap = "Open the War Map",
	finish = "Finish",
	done = "You are ready!",
	replayed = "That was the replay",
}
-- what each card rings (HudGuide): the first of these on screen (a phone has Ranch under More)
local RING: { [string]: { string } } = {
	nests = { "Eggs" },
	train = { "Animals" },
	upgrade = { "Ranch", "More" },
	goals = { "GoalStrip" },
	map = { "ToBattle" },
}
local HELP_AFTER = 20 -- seconds at one egg before "Hatch from here" comes up

local stage: string? = nil -- "eggs" or "ranch" while it is on
local at = 1 -- the tour's card
local shown, since = "", 0 -- the card's words, and os.clock() when they came up
local lost: number? = nil -- since when the egg's nest has not been found
local pressed: () -> ()

-- A TextButton with no words: the ranch under the tour's cards cannot be pressed.
local veil = Instance.new("TextButton")
veil.Name, veil.Text, veil.AutoButtonColor, veil.Visible, veil.ZIndex = "TourVeil", "", false, false, 28
veil.Size, veil.BackgroundColor3, veil.BackgroundTransparency, veil.BorderSizePixel =
	UDim2.fromScale(1, 1), Style.C.night, 0.65, 0
veil.Parent = root
local card = Style.panel(root, UDim2.fromOffset(560, 150))
card.Name, card.Visible, card.ZIndex = "TourCard", false, 30
local text = Style.text(card, "", 19, C.text, UDim2.new(1, -36, 0, 72))
text.Position, text.TextXAlignment = UDim2.fromOffset(18, 10), Enum.TextXAlignment.Center
local button = Style.button(card, "", function()
	pressed()
end, "good", UDim2.fromOffset(280, 52))
button.AnchorPoint, button.Position, button.TextSize = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -14), 21
local cap = Style.key(button, "Space")
cap.AnchorPoint, cap.Position = Vector2.new(1, 0.5), UDim2.new(1, -12, 0.5, 0)

-- The gold line from the player's feet to the next egg's nest, and the word over it: seen by this player alone.
local mark = Instance.new("Part")
mark.Name, mark.Size, mark.Transparency = "TourNest", Vector3.one, 1
mark.Anchored, mark.CanCollide, mark.CanQuery, mark.CanTouch = true, false, false, false
local goal = Instance.new("Attachment")
goal.Parent = mark
local beam = Instance.new("Beam")
beam.Attachment1, beam.FaceCamera, beam.Width0, beam.Width1 = goal, true, 1.2, 1.2
beam.Color, beam.Transparency = ColorSequence.new(Style.N.gold), NumberSequence.new(0.25)
beam.LightEmission, beam.LightInfluence = 1, 0
beam.Parent = mark
local board = Instance.new("BillboardGui")
board.Size, board.StudsOffset, board.AlwaysOnTop = UDim2.fromOffset(170, 32), Vector3.new(0, 5, 0), true
board.Parent = mark
local over = Style.text(board, WORDS.nest, 20, Style.N.gold, UDim2.fromScale(1, 1))
over.TextXAlignment, over.TextStrokeTransparency = Enum.TextXAlignment.Center, 0.2
local feet: Attachment? = nil

local function nestOf(k: number): BasePart?
	for _, p in CollectionService:GetTagged("Egg") do
		local shell = p.Parent
		if
			p:GetAttribute("Ranch") == player:GetAttribute("Ranch")
			and p:GetAttribute("Index") == k
			and shell
			and shell:IsA("BasePart")
		then
			return shell
		end
	end
	return nil
end

local function hide()
	card.Visible, veil.Visible, mark.Parent, shown, S.tourWay = false, false, nil, "", nil
end

-- The card with `words` and, when `label` is given, its button: at the top (`top`) or in the middle.
local function put(words: string, label: string?, top: boolean, key: string)
	if shown ~= words then
		shown, since = words, os.clock()
	end
	card.Size = UDim2.fromOffset(math.min(560, root.Size.X.Offset - 24), if label then 150 else 92)
	card.AnchorPoint = Vector2.new(0.5, if top then 0 else 0.5)
	card.Position = UDim2.new(0.5, 0, if top then 0 else 0.5, if top then 12 else 0)
	text.Text, button.Visible, button.Text, cap.Text = words, label ~= nil, label or "", key
	card.Visible = true
end

local function toRanch()
	stage, at, S.tourEggs, S.tourNav = "ranch", 1, nil, true
	mark.Parent = nil
	Hud.introLayout() -- (the dock and the purses come back, under the veil)
end

local function walk(k: number)
	local left = 0
	for _, e in S.profile.eggs do
		left += if e.quick and e.since then 1 else 0
	end
	local nest = nestOf(k)
	local body = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if nest and body then
		if feet == nil or feet.Parent ~= body then -- (a new character after a reset)
			local a = Instance.new("Attachment")
			a.Position, a.Parent = Vector3.new(0, -2, 0), body
			feet, beam.Attachment0 = a, a
		end
		mark.CFrame, mark.Parent = nest.CFrame, workspace
	else
		mark.Parent = nil
	end
	lost = if nest then nil else lost or os.clock()
	local words = `{WORDS.walk}\n{string.format(WORDS.left, left)}`
	-- a player who cannot get there (or whose nest is not here) hatches from where they stand
	local stuck = (shown == words and os.clock() - since > HELP_AFTER) or (lost ~= nil and os.clock() - lost > 4)
	put(words, if stuck then WORDS.hatch else nil, true, "Enter")
end

local function finish()
	local replay = S.replaying
	stage, S.toured = nil, true -- (if the server refuses, the tour comes again at the next join: no card holds anyone)
	hide()
	if not replay then
		request:InvokeServer("intro", "done", 1)
	end
	Hud.tourEnd()
	Style.toast(screen, if replay then WORDS.replayed else WORDS.done, nil, "info")
end

pressed = function()
	if stage == nil or not (card.Visible and button.Visible) or os.clock() - since < 0.5 then
		return -- (a moment's wait: one press must not answer two cards)
	end
	if stage == "eggs" then
		local k = StationIntro.starterEgg(S.profile)
		if k and os.clock() >= (S.hatchFree or 0) then
			S.hatchFree = os.clock() + 2 -- until "hatched" says how long its scene shows (Hud.openEgg)
			if not send("open", k) then
				S.hatchFree = 0
			end
		end
		return
	end
	since = os.clock()
	local id = StationIntro.TOUR[at]
	if id == "region" then
		finish()
		return
	elseif id == "map" then
		App.warMap(1)
	end
	at += 1
end

-- On the walk Space and a gamepad's A are the jump, so the button there takes Enter or Y.
UserInputService.InputBegan:Connect(function(input)
	local key = input.KeyCode
	if UserInputService:GetFocusedTextBox() ~= nil then
		return
	end
	local walking = stage == "eggs"
	if
		key == Enum.KeyCode.Return
		or (walking and key == Enum.KeyCode.ButtonY)
		or (not walking and (key == Enum.KeyCode.Space or key == Enum.KeyCode.ButtonA))
	then
		pressed()
	end
end)

RunService.Heartbeat:Connect(function()
	if stage == nil or S.profile == nil then
		return
	end
	local cover = player.PlayerGui:FindFirstChild("StationsLoading") :: ScreenGui?
	-- (nothing under the loading cover or a hatch's scene)
	if (cover and cover.Enabled) or os.clock() < (S.hatchFree or 0) then
		hide()
	elseif stage == "eggs" then
		local k = StationIntro.starterEgg(S.profile)
		if k then
			walk(k)
		else -- every egg open, or none can be: on to the ranch
			toRanch()
		end
	else
		local id = StationIntro.TOUR[at]
		S.tourWay, veil.Visible = RING[id], true
		local label = if id == "map" then WORDS.openMap elseif id == "region" then WORDS.finish else WORDS.next
		put((WORDS :: any)[id], label, id == "region", "Space")
	end
end)

-- The walk, or the ranch tour when no starter egg is left to walk to (a replay has none).
function Hud.tour()
	show(nil)
	at, shown, lost = 1, "", nil
	if not S.replaying and StationIntro.starterEgg(S.profile) then
		stage, S.tourEggs = "eggs", true
	else
		toRanch()
	end
end

-- The tutorial is over (its end, or a replay left).
function Hud.tourEnd()
	stage = nil
	hide()
	S.intro, S.replaying, S.tourNav, S.tourEggs = false, false, nil, nil
	Hud.introLayout()
end

return nil
