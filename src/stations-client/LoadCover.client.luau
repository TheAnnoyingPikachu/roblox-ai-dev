--!strict
-- The loading cover (beta blocker 5, SHANNON's pick A; its look from the Moments board): while the server waits
-- for a save another server still holds (`ProfileLoading`, kit Saves' waitBusy), the screen says so, says plainly
-- that nothing is lost, and gives a tip. Display only.
-- At every join it also holds until the server has moved the player to their ranch (the `AtRanch` attribute) and the
-- Professor's four pictures are here (QA sweep, PLAY-4: his card came up over the hub with four empty tiles, then
-- the world jumped to the ranch under it).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StationConfig = require(Shared:WaitForChild("StationConfig"))
local StationIntro = require(Shared:WaitForChild("StationIntro"))
local StationRules = require(Shared:WaitForChild("StationRules"))
local Style = require(script.Parent:WaitForChild("Style"))
local C = Style.C

local TIPS = {
	"Tip: start an egg before you fight. An empty nest is wasted time.",
	"Tip: training goes on while you are away. Fill every station before you leave.",
	"Tip: four of one animal fuse into a coat of the next tier.",
	-- last: the wave fights' party, left out for whoever plays Rumble Turns, which is played alone (HUD-26)
	"Tip: play with friends. Everyone in the portal's ring joins the wave, and everyone gets full pay.",
}

local player = Players.LocalPlayer
local screen = Instance.new("ScreenGui")
screen.Name, screen.ResetOnSpawn, screen.IgnoreGuiInset, screen.DisplayOrder = "StationsLoading", false, true, 50
screen.Enabled = false
local cover = Instance.new("Frame")
cover.Size, cover.BackgroundColor3, cover.BorderSizePixel = UDim2.fromScale(1, 1), C.night, 0
cover.Parent = screen
local card = Style.panel(cover, UDim2.fromOffset(520, 230))
card.AnchorPoint, card.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
local title = Style.text(card, "Loading your ranch", 30, C.text, UDim2.new(1, -48, 0, 38))
title.Position = UDim2.fromOffset(24, 20)
local words = Style.text(
	card,
	"Your save is still closing on another server. This takes a moment, and nothing is lost.",
	17,
	C.muted,
	UDim2.new(1, -48, 0, 46)
)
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

-- Whether the player is still on the way in: not at the ranch yet, or a picture of the offer card not here.
-- shortcut: HOLD seconds at most, so a model that never loads cannot lock the screen; a "Play anyway" button if
-- players are ever seen waiting it out
local HOLD = 20
local joined = os.clock()
local function arriving(): boolean
	if os.clock() - joined > HOLD then
		return false
	elseif player:GetAttribute("AtRanch") ~= true then
		return true
	end
	local folder = ReplicatedStorage:FindFirstChild("Portraits")
	for _, a in StationIntro.TEAM do
		if folder == nil or folder:FindFirstChild(StationRules.assetOf(a.s, a.v)) == nil then
			return true
		end
	end
	return false
end

local SAVE_WORDS = words.Text
local sweep: RBXScriptConnection? = nil
local function sync()
	local busy = player:GetAttribute("ProfileLoading") == true
	local on = busy or arriving()
	words.Text = if busy then SAVE_WORDS else "Getting your ranch ready. This takes a moment."
	screen.Enabled = on
	if on and sweep == nil then
		local rumbles = StationConfig.RUMBLE_OPEN or player:GetAttribute("Admin") == true
		tip.Text = TIPS[math.random(if rumbles then #TIPS - 1 else #TIPS)]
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
while arriving() do -- (a few seconds at a join; then only the attribute above moves the cover)
	task.wait(0.2)
end
sync()
