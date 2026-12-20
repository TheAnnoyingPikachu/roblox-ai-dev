--!strict
-- The Wheel Duel stage preview (decision 0199, P4): the team and a region's foes standing in a free arena as a battle
-- stands them, the camera on them (`WheelStage`), a name over each and a LEAVE; nothing can be pressed. Admins open it
-- from the admin menu's Spawn tab ("Stage Preview", or "Boss Preview" for a region's boss and two guards). The server
-- stands the models (`Rumble.wheel`, the `wheel_stage` request) and sends "wheel" on the Fx event; the preview pays
-- nothing, saves nothing and reaches no run. LEAVE is `rumble_leave`, and an idle preview ends as an idle battle does.
-- One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Style = require(script.Parent:WaitForChild("Style"))
local WheelStage = require(script.Parent:WaitForChild("WheelStage"))
local remotes = ReplicatedStorage:WaitForChild("StationsRemotes")
local request = remotes:WaitForChild("Request") :: RemoteFunction
local fx = remotes:WaitForChild("Fx") :: RemoteEvent
local App: any = require(script.Parent:WaitForChild("HudApp"))
local S = App.S
local Hud = App.Hud
local screen = App.screen

local N = Style.N

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.Enabled = "WheelStagePreview", false, true, false
gui.DisplayOrder, gui.ZIndexBehavior = screen.DisplayOrder + 1, Enum.ZIndexBehavior.Sibling
gui.Parent = screen.Parent
local title = Instance.new("TextLabel")
title.Size, title.AnchorPoint, title.Position = UDim2.fromOffset(420, 34), Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 14)
title.BackgroundTransparency, title.Font, title.TextSize = 1, Enum.Font.FredokaOne, 24
title.TextColor3, title.Text = N.text, "STAGE PREVIEW"
Style.outline(title)
title.Parent = gui

local function close()
	if not gui.Enabled then
		return
	end
	gui.Enabled = false
	WheelStage.leave()
	S.fighting = false
	Hud.navShown()
end

local leave = Style.button(gui, "LEAVE", function()
	request:InvokeServer("rumble_leave") -- (the server's closed message comes too: close is safe twice)
	close()
end, "ghost", UDim2.fromOffset(160, 44))
leave.AnchorPoint, leave.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -18)

fx.OnClientEvent:Connect(function(kind: string, payload: any)
	if kind ~= "wheel" then
		return
	end
	if payload.closed then
		close()
		if payload.why == "idle" then
			Style.toast(screen, "No move for five minutes, so the stage preview ended.", nil, "info")
		end
		return
	end
	title.Text = `STAGE PREVIEW  ·  {payload.team} animals, {payload.foes} foes`
	gui.Enabled = true
	S.fighting = true
	Hud.navShown()
	WheelStage.enter(payload)
end)

local function start(boss: number)
	if S.fighting then
		Style.toast(screen, "Leave the battle first.", 3, "bad")
		return
	end
	App.show(nil)
	local ok, code = request:InvokeServer("wheel_stage", 1, 3, boss)
	if not ok then
		Style.toast(screen, App.REFUSED[code] or `Can't do that ({code})`, nil, "bad")
	end
end

-- the admin test's way in: the admin menu's Spawn tab
if App.adminTests then
	for _, kind in { { "Stage Preview", 0 }, { "Boss Preview", 1 } } do
		Style.button(App.adminTests, kind[1] :: string, function()
			start(kind[2] :: number)
		end, "primary", UDim2.new(1, 0, 0, 44)).LayoutOrder =
			-1
	end
end

return nil
