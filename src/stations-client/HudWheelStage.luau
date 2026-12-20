--!strict
-- The Wheel Duel stage preview (decision 0199, P4) and its round (P5): the team and a region's foes standing in a free
-- arena as a battle stands them, the camera on them (`WheelStage`), a name over each, a LEAVE and, from P5, a round of
-- Wheel Duel on the stage (`WheelRound`): PLAY ROUND for the person's own screens along the bottom (`WheelPlay`, P5b) or
-- WATCH BOT for a bot's play, while this says what is happening and how charged each animal's power bar is. Admins open it from the admin menu's Spawn tab ("Stage Preview", or "Boss
-- Preview" for a region's boss and two guards). The server stands the models (`Rumble.wheel`, the `wheel_stage`
-- request) and sends "wheel" on the Fx event; nothing here pays, saves or reaches a run. LEAVE is `rumble_leave`, and
-- an idle preview ends as an idle battle does. One part of the HUD: Hud.client.luau loads the parts in order, and
-- HudApp holds what they share.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Workspace = game:GetService("Workspace")

local Style = require(script.Parent:WaitForChild("Style"))
local WheelPlay = require(script.Parent:WaitForChild("WheelPlay"))
local WheelRound = require(script.Parent:WaitForChild("WheelRound"))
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
local function label(size: number, y: number, h: number, colour: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Size, t.AnchorPoint, t.Position = UDim2.fromOffset(520, h), Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, y)
	t.BackgroundTransparency, t.Font, t.TextSize = 1, Enum.Font.FredokaOne, size
	t.TextColor3, t.Text = colour, ""
	Style.outline(t)
	t.Parent = gui
	return t
end
local title = label(24, 14, 34, N.text)
title.Text = "STAGE PREVIEW"
local line, small = label(28, 50, 36, N.gold), label(18, 86, 24, N.muted) -- what the round is doing now

local power: Frame -- (below)

-- a phone's lines are smaller and higher, and its title and power rows are left out for the room
local function tighten()
	local tight = Style.compact(screen.AbsoluteSize.Y)
	title.TextSize, title.Position = 24, UDim2.new(0.5, 0, 0, 14)
	line.TextSize, line.Position = if tight then 22 else 28, UDim2.new(0.5, 0, 0, if tight then 6 else 50)
	small.TextSize, small.Position = if tight then 15 else 18, UDim2.new(0.5, 0, 0, if tight then 32 else 86)
	title.Visible, power.Visible = not tight, not tight -- (a phone's stage keeps the room for the round)
end

-- each animal's power bar (v5: 100 a level, three levels), left, under the HUD's level and coins
power = Instance.new("Frame")
power.AnchorPoint, power.Position, power.Size = Vector2.new(0, 0), UDim2.fromOffset(14, 146), UDim2.fromOffset(210, 0)
power.AutomaticSize, power.BackgroundTransparency = Enum.AutomaticSize.Y, 1
power.Parent = gui
local list = Instance.new("UIListLayout")
list.Padding, list.VerticalAlignment, list.SortOrder =
	UDim.new(0, 4), Enum.VerticalAlignment.Top, Enum.SortOrder.LayoutOrder
list.Parent = power
local rows: { { fill: (f: number) -> (), lvl: TextLabel } } = {}

local function build(fighters: { any })
	for _, c in power:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	rows = {}
	for i, f in fighters do
		local row = Instance.new("Frame")
		row.Size, row.BackgroundColor3, row.BackgroundTransparency = UDim2.new(1, 0, 0, 24), N.glass, 0.3
		row.LayoutOrder = i
		Style.round(row, 8)
		row.Parent = power
		local who = Instance.new("TextLabel")
		who.Size, who.Position, who.BackgroundTransparency = UDim2.new(0, 84, 1, 0), UDim2.fromOffset(8, 0), 1
		who.Font, who.TextSize, who.TextColor3 = Enum.Font.FredokaOne, 13, N.text
		who.TextXAlignment, who.TextTruncate, who.Text =
			Enum.TextXAlignment.Left, Enum.TextTruncate.AtEnd, string.upper(f.class)
		who.Parent = row
		local track, fill = Style.bar(row, UDim2.fromOffset(84, 10), N.gold)
		track.Position, track.AnchorPoint = UDim2.new(0, 94, 0.5, 0), Vector2.new(0, 0.5)
		fill(0)
		local lvl = Instance.new("TextLabel")
		lvl.Size, lvl.Position, lvl.BackgroundTransparency = UDim2.new(0, 28, 1, 0), UDim2.new(1, -32, 0, 0), 1
		lvl.Font, lvl.TextSize, lvl.TextColor3, lvl.Text = Enum.Font.FredokaOne, 14, N.gold, ""
		lvl.Parent = row
		rows[i] = { fill = fill, lvl = lvl }
	end
end

local play: TextButton
local watch: TextButton
local again: TextButton
local last = { stage = 1, n = 3, boss = 0 } -- the request that stood this stage, for AGAIN
local show: any, seed = nil, 0 -- the last "wheel" message's sheet and seed

local deck = WheelPlay.new(gui) -- the player's own screens, along the bottom while a round runs

local function close()
	if not gui.Enabled then
		return
	end
	WheelRound.stop()
	gui.Enabled = false
	WheelStage.leave()
	S.fighting = false
	Hud.navShown()
end

local leave = Style.button(gui, "LEAVE", function()
	request:InvokeServer("rumble_leave") -- (the server's closed message comes too: close is safe twice)
	close()
end, "ghost", UDim2.fromOffset(120, 44))
leave.AnchorPoint, leave.Position, leave.ZIndex = Vector2.new(1, 0), UDim2.new(1, -14, 0, 10), 50 -- (over the deck)

local watchHooks: WheelRound.Hooks = {
	caption = function(a, b)
		line.Text, small.Text = a, b or ""
	end,
	shown = function(s)
		for i, u in s.me do
			local r = rows[i]
			if r then
				r.fill(u.pw / 300)
				r.lvl.Text = if u.down then "KO" else `LV{math.min(3, math.floor(u.pw / 100))}`
			end
		end
	end,
	finished = function(result) -- (a round that could not play keeps its own caption)
		if result == "won" or result == "lost" then
			line.Text, small.Text =
				if result == "won" then "ROUND WON" else "ROUND LOST", "AGAIN stands the stage afresh"
		end
		again.Visible = true
	end,
}
local playHooks: WheelRound.Hooks = {
	caption = watchHooks.caption,
	shown = watchHooks.shown,
	finished = watchHooks.finished,
	play = deck,
}

local function begin(hooks: WheelRound.Hooks)
	if show then
		play.Visible, watch.Visible = false, false
		WheelRound.begin(show, seed, hooks)
	end
end
play = Style.button(gui, "PLAY ROUND", function()
	begin(playHooks)
end, "primary", UDim2.fromOffset(200, 44))
play.AnchorPoint, play.Position, play.Visible = Vector2.new(0, 1), UDim2.new(0.5, 6, 1, -18), false
watch = Style.button(gui, "WATCH BOT", function()
	begin(watchHooks)
end, "night", UDim2.fromOffset(170, 44))
watch.AnchorPoint, watch.Position, watch.Visible = Vector2.new(1, 1), UDim2.new(0.5, -6, 1, -18), false
again = Style.button(gui, "AGAIN", function()
	again.Visible = false
	request:InvokeServer("wheel_stage", last.stage, last.n, last.boss) -- (stands it afresh: the models are whole again)
end, "primary", UDim2.fromOffset(190, 44))
again.AnchorPoint, again.Position, again.Visible = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -18), false

fx.OnClientEvent:Connect(function(kind: string, payload: any)
	if kind ~= "wheel" then
		return
	elseif payload.answer then -- (the judge's answer to a person's input: the round takes it)
		WheelRound.answer(payload.answer.seq, payload.answer.applied)
		return
	end
	if payload.closed then
		close()
		if payload.why == "idle" then
			Style.toast(screen, "No move for five minutes, so the stage preview ended.", nil, "info")
		end
		return
	end
	WheelRound.stop()
	tighten()
	title.Text = `STAGE PREVIEW  ·  {payload.team} animals, {payload.foes} foes`
	line.Text, small.Text = "", ""
	show, seed = payload.show, payload.seed
	build(if show then show.fighters else {})
	play.Visible, watch.Visible, again.Visible = show ~= nil, show ~= nil, false
	gui.Enabled = true
	S.fighting = true
	Hud.navShown()
	local cam = Workspace.CurrentCamera
	if cam then
		payload.rect = WheelPlay.rect(cam.ViewportSize) -- (the stage keeps clear of the deck the round draws)
	end
	WheelStage.enter(payload)
end)

local function start(boss: number)
	if S.fighting then
		Style.toast(screen, "Leave the battle first.", 3, "bad")
		return
	end
	App.show(nil)
	last = { stage = 1, n = 3, boss = boss }
	local ok, code = request:InvokeServer("wheel_stage", last.stage, last.n, last.boss)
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
