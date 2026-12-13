--!strict
-- The loading cover (beta blocker 5, SHANNON's pick A; its look from the Moments board): the game's name, what is
-- being loaded, a moving stripe and a tip. While the server waits for a save another server still holds
-- (`ProfileLoading`, kit Saves' waitBusy), it says so and that nothing is lost. Display only.
-- At every join it also holds until the save is here (the `Level` attribute, set from it), the server has moved the
-- player to their ranch (`AtRanch`) and the Professor's four pictures are here (QA sweep, PLAY-4: his card came up
-- over the hub with four empty tiles, then the world jumped to the ranch under it).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StationIntro = require(Shared:WaitForChild("StationIntro"))
local StationRules = require(Shared:WaitForChild("StationRules"))
local Style = require(script.Parent:WaitForChild("Style"))
local C = Style.C

-- every word on the cover (decision 0170)
local WORDS = {
	title = "Jungle Rumble!",
	busy = "Your save is still closing on another server. This takes a moment, and nothing is lost.",
	save = "Opening your save...",
	ranch = "Building your ranch...",
	team = "Calling the animals...",
}
local TIPS = {
	"Tip: start an egg before you fight. An empty nest is wasted time.",
	"Tip: training goes on while you are away. Fill every station before you leave.",
	"Tip: play with friends. Everyone in the portal's ring joins the wave, and everyone gets full pay.",
	"Tip: four of one animal fuse into a coat of the next tier.",
}

local player = Players.LocalPlayer
local screen = Instance.new("ScreenGui")
screen.Name, screen.ResetOnSpawn, screen.IgnoreGuiInset, screen.DisplayOrder = "StationsLoading", false, true, 50
screen.Enabled = false
local cover = Instance.new("TextButton") -- (no words: a click must not reach the HUD behind it)
cover.Text, cover.AutoButtonColor = "", false
cover.Size, cover.BackgroundColor3, cover.BorderSizePixel = UDim2.fromScale(1, 1), C.night, 0
cover.Parent = screen
local card = Style.panel(cover, UDim2.fromOffset(520, 230))
card.AnchorPoint, card.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
local title = Style.text(card, WORDS.title, 30, C.text, UDim2.new(1, -48, 0, 38))
title.Position = UDim2.fromOffset(24, 20)
local words = Style.text(card, WORDS.save, 17, C.muted, UDim2.new(1, -48, 0, 46))
words.Position = UDim2.fromOffset(24, 62)
-- shortcut: the wait has no measure of its own, so the bar is a stripe that sweeps; give it the real share if
-- kit Saves ever reports one
local track = Style.frame(card, UDim2.new(1, -48, 0, 16), Color3.new(1, 1, 1))
track.Position, track.ClipsDescendants = UDim2.fromOffset(24, 122), true
Style.round(track, 8)
Style.stroke(track, C.ink, 2)
local stripe = Style.frame(track, UDim2.fromScale(0.3, 1), C.good)
Style.round(stripe, 8)
local tip = Style.text(card, TIPS[1], 15, C.muted, UDim2.new(1, -48, 0, 44))
tip.Position = UDim2.fromOffset(24, 154)
screen.Parent = player:WaitForChild("PlayerGui")

-- Saving is in trouble (QA sweep, SRV-11): the server sets `Unsaved` once three writes in a row have failed and
-- clears it when one is stored. A strip at the top of the screen says so for as long as it lasts.
local trouble = Instance.new("ScreenGui")
trouble.Name, trouble.ResetOnSpawn, trouble.DisplayOrder, trouble.Enabled = "StationsSaving", false, 45, false
local strip = Style.panel(trouble, UDim2.fromOffset(500, 44))
strip.AnchorPoint, strip.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 8)
local troubleWords =
	Style.text(strip, "Saving is having trouble. What you do now may not be kept.", 16, C.text, UDim2.new(1, -24, 1, 0))
troubleWords.Position, troubleWords.TextXAlignment = UDim2.fromOffset(12, 0), Enum.TextXAlignment.Center
trouble.Parent = player:WaitForChild("PlayerGui")
local function unsaved()
	trouble.Enabled = player:GetAttribute("Unsaved") == true
end
player:GetAttributeChangedSignal("Unsaved"):Connect(unsaved)
unsaved()

-- What the player is still waiting for, in words; nil once the save, the ranch and the pictures are here.
-- shortcut: HOLD seconds at most, so a model that never loads cannot lock the screen; a "Play anyway" button if
-- players are ever seen waiting it out
local HOLD = 20
local joined = os.clock()
local function waitingFor(): string?
	if player:GetAttribute("Level") == nil then
		return WORDS.save
	elseif player:GetAttribute("AtRanch") ~= true then
		return WORDS.ranch
	end
	local folder = ReplicatedStorage:FindFirstChild("Portraits")
	for _, a in StationIntro.TEAM do
		if folder == nil or folder:FindFirstChild(StationRules.assetOf(a.s, a.v)) == nil then
			return WORDS.team
		end
	end
	return nil
end
local function arriving(): boolean
	return os.clock() - joined <= HOLD and waitingFor() ~= nil
end

local sweep: RBXScriptConnection? = nil
local function sync()
	local busy = player:GetAttribute("ProfileLoading") == true
	local on = busy or arriving()
	words.Text = if busy then WORDS.busy else waitingFor() or WORDS.ranch
	screen.Enabled = on
	if on and sweep == nil then
		tip.Text = TIPS[math.random(#TIPS)]
		local started = os.clock()
		sweep = RunService.RenderStepped:Connect(function()
			stripe.Position = UDim2.fromScale(((os.clock() - started) * 0.5) % 1.3 - 0.3, 0)
		end)
	elseif not on and sweep then
		sweep:Disconnect()
		sweep = nil
	end
end
player:GetAttributeChangedSignal("ProfileLoading"):Connect(sync)
sync()
while arriving() or player:GetAttribute("ProfileLoading") == true do -- (a few seconds at a join)
	if player:GetAttribute("ProfileLoading") == true then
		joined = os.clock() -- (HOLD counts from when the save is ours)
	end
	task.wait(0.2)
	sync()
end
sync()
