--!strict
-- The minigames' window and the six training games (decision 0180). `TrainGames` judges a run as it is played and
-- the server replays the same inputs, so this only draws it and says what was pressed. The window (App.gameWindow)
-- is the Fossil Dig's too (HudDig). The frame is the HUD's own; the paintings are inside it (GameArt).
-- One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local TrainGames = require(Shared:WaitForChild("TrainGames"))
local StationRules = require(Shared:WaitForChild("StationRules"))
local Format = require(ReplicatedStorage:WaitForChild("Kit"):WaitForChild("Format"))
local Style = require(script.Parent:WaitForChild("Style"))
local Portrait = require(script.Parent:WaitForChild("Portrait"))
local GameArt = require(script.Parent:WaitForChild("GameArt"))
local App: any = require(script.Parent:WaitForChild("HudApp"))
local S = App.S
local C = App.C
local Hud = App.Hud
local send = App.send
local root = App.root
local screen = App.screen
local player = Players.LocalPlayer

local W, H = 720, 405 -- the playfield, design units (16:9, as the paintings are)

-- The window ---------------------------------------------------------------------------------------------------------
local shade = Instance.new("TextButton") -- a button, so no press reaches the HUD under it
shade.Name, shade.Text, shade.AutoButtonColor, shade.Selectable = "MiniGame", "", false, false
shade.Size, shade.BorderSizePixel, shade.ZIndex, shade.Visible = UDim2.fromScale(1, 1), 0, 30, false
shade.BackgroundColor3, shade.BackgroundTransparency = Color3.fromRGB(40, 25, 10), 0.35
shade.Parent = root
local panel = Style.panel(shade, UDim2.fromOffset(W + 32, H + 80))
panel.AnchorPoint, panel.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
local fit = Instance.new("UIScale")
fit.Parent = panel
local function refit()
	fit.Scale = math.min(1, (root.Size.X.Offset - 16) / (W + 32), (root.Size.Y.Offset - 16) / (H + 80))
end
root:GetPropertyChangedSignal("Size"):Connect(refit)
refit()
local title = Style.text(panel, "", 24, C.text, UDim2.fromOffset(360, 36))
title.Position = UDim2.fromOffset(20, 14)
local note = Style.text(panel, "", 18, C.text, UDim2.fromOffset(300, 36))
note.Position, note.TextXAlignment = UDim2.fromOffset(W + 32 - 74 - 300, 14), Enum.TextXAlignment.Right
local field = Style.frame(panel, UDim2.fromOffset(W, H), C.sand)
field.Position, field.ClipsDescendants = UDim2.fromOffset(16, 64), true
Style.round(field, 12)

local onClose: (() -> ())? = nil
local kept: { walk: number, jump: number, height: number }? = nil

-- Keeps the character where it is while a game is open, and gives its legs back after.
local function hold(still: boolean)
	local character = player.Character
	local h = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if h == nil then
		return
	end
	if still and kept == nil then
		kept = { walk = h.WalkSpeed, jump = h.JumpPower, height = h.JumpHeight }
		h.WalkSpeed, h.JumpPower, h.JumpHeight = 0, 0, 0
	elseif not still and kept then
		h.WalkSpeed, h.JumpPower, h.JumpHeight = kept.walk, kept.jump, kept.height
		kept = nil
	end
end

local window = {}
window.W, window.H, window.field = W, H, field

function window.close()
	local done = onClose
	onClose = nil
	if done then
		done()
	end
	field:ClearAllChildren()
	Style.round(field, 12) -- (the corner went with the children)
	if shade.Visible then
		GuiService.TouchControlsEnabled = S.openName == nil and not S.fighting
	end
	shade.Visible = false
	hold(false)
end

-- Opens the window on an empty field with `backdrop` painted on it; `closing` runs when it shuts.
function window.open(heading: string, backdrop: string?, closing: (() -> ())?)
	window.close()
	title.Text, note.Text = heading, ""
	if backdrop then -- (Turn the Egg paints its own, HudBrood)
		local art = GameArt.image(field, backdrop, W, H)
		art.Position, art.ZIndex = UDim2.fromOffset(W / 2, H / 2), 0
	end
	onClose = closing
	shade.Visible = true
	App.show(nil)
	GuiService.TouchControlsEnabled = false -- (on a phone the stick and jump button lay over the game, decision 0183)
	hold(true)
end

function window.isOpen(heading: string): boolean
	return shade.Visible and title.Text == heading
end

function window.note(text: string)
	note.Text = text
end

-- A card over the field: a heading, a few lines, and its buttons (the first is the one to press).
function window.card(heading: string, words: string, buttons: { { any } })
	local old = field:FindFirstChild("Card")
	if old then
		old:Destroy()
	end
	local card = Style.panel(field, UDim2.fromOffset(440, 220))
	card.Name, card.ZIndex = "Card", 20
	card.AnchorPoint, card.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	local big = Style.text(card, heading, 30, C.text, UDim2.fromOffset(400, 40))
	big.Position, big.TextXAlignment = UDim2.fromOffset(20, 16), Enum.TextXAlignment.Center
	local text = Style.text(card, words, 17, C.text, UDim2.fromOffset(400, 84))
	text.Position, text.TextXAlignment = UDim2.fromOffset(20, 62), Enum.TextXAlignment.Center
	local row = Instance.new("Frame")
	row.BackgroundTransparency, row.Size, row.Position = 1, UDim2.fromOffset(400, 60), UDim2.fromOffset(20, 150)
	row.Parent = card
	local list = Style.list(row, 12, true)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	for k, b in buttons do
		local made = Style.button(row, b[1], b[2], b[3] or "good", UDim2.fromOffset(180, 56))
		made.LayoutOrder = k
		if k == 1 and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = made
		end
	end
end

local close = Style.button(panel, "×", window.close, "danger", UDim2.fromOffset(56, 56))
close.Position, close.TextSize = UDim2.fromOffset(W + 32 - 70, 4), 30
App.gameWindow = window

-- The controls: keys and pad through the Input Action System (they stop moving the character while a game runs),
-- a swipe or a tap on the field, and the games' own buttons.
local context = Instance.new("InputContext")
context.Name, context.Priority, context.Sink, context.Enabled = "MiniGame", 3000, true, false
local function action(name: string, keys: { Enum.KeyCode }): InputAction
	local a = Instance.new("InputAction")
	a.Name = name
	for _, key in keys do
		local b = Instance.new("InputBinding")
		b.KeyCode = key
		b.Parent = a
	end
	a.Parent = context
	return a
end
local K = Enum.KeyCode
local moves = { -- 1 up, 2 right, 3 down, 4 left
	action("Up", { K.Up, K.W, K.DPadUp }),
	action("Right", { K.D, K.DPadRight }),
	action("Down", { K.Down, K.S, K.DPadDown }),
	action("Left", { K.A, K.DPadLeft }),
}
local holdKey = action("Hold", { K.Space, K.ButtonA })
-- Roblox's own character and camera controls take the Left and Right arrows before any context sees them
local ARROWS: { [Enum.KeyCode]: number } = { [K.Left] = 4, [K.Right] = 2 }
context.Parent = ReplicatedStorage

-- What a game's view does with the run. `dir`, `hold` and `tap` take the player's controls.
type View = {
	draw: (t: number) -> (),
	event: ((kind: string, i: number?) -> ())?,
	dir: ((d: number) -> ())?,
	hold: ((down: boolean) -> ())?,
	tap: ((x: number, y: number) -> ())?,
}
type Run = {
	game: TrainGames.Play,
	log: { { t: number, v: number } },
	start: number,
	view: View,
	done: boolean,
}
local run: Run? = nil
local links: { RBXScriptConnection } = {}
local token = 0 -- a countdown or a late reply for a window since closed does nothing

local function now(r: Run): number
	return math.floor((os.clock() - r.start) * 100) / 100
end

local function drain(r: Run)
	local events = r.game.events
	r.game.events = {}
	if r.view.event then
		for _, e in events do
			r.view.event(e.kind, e.i)
		end
	end
end

-- The player did `v` (TrainGames.range): judge it now and keep it for the server.
local function press(v: number)
	local r = run
	if r == nil or r.done or r.game.over or #r.log >= TrainGames.MAX_INPUTS then
		return
	end
	local t = now(r)
	TrainGames.input(r.game, t, v)
	table.insert(r.log, { t = t, v = v })
	drain(r)
end

local function stop()
	run = nil
	token += 1
	context.Enabled = false
	for _, link in links do
		link:Disconnect()
	end
	table.clear(links)
end

-- Pieces the views share --------------------------------------------------------------------------------------------
local function at(x: number, y: number): UDim2
	return UDim2.fromOffset(x, y)
end

local function picture(parent: Instance, name: string, side: number, x: number, y: number): ImageLabel
	local img = GameArt.image(parent, name, side)
	img.Position, img.ZIndex = at(x, y), 3
	return img
end

-- A short word that floats up and goes.
local function shout(layer: Instance, words: string, x: number, y: number, colour: Color3?)
	local label = Style.text(layer, words, 30, colour or C.text, UDim2.fromOffset(220, 40))
	label.AnchorPoint, label.Position, label.ZIndex = Vector2.new(0.5, 0.5), at(x, y), 8
	label.TextXAlignment = Enum.TextXAlignment.Center
	Style.outline(label)
	TweenService:Create(label, TweenInfo.new(0.6), {
		Position = at(x, y - 40),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	task.delay(0.65, label.Destroy, label)
end

-- A picture that swells and fades where it was.
local function burst(img: ImageLabel)
	img.Name = "Gone"
	TweenService:Create(img, TweenInfo.new(0.25), {
		Size = UDim2.fromOffset(img.Size.X.Offset * 1.5, img.Size.Y.Offset * 1.5),
		ImageTransparency = 1,
	}):Play()
	task.delay(0.3, img.Destroy, img)
end

local function bigButton(layer: Instance, words: string, x: number, y: number, w: number, fn: () -> ()): TextButton
	local b = Style.button(layer, words, fn, "gold", UDim2.fromOffset(w, 76))
	b.AnchorPoint, b.Position, b.ZIndex, b.Selectable = Vector2.new(0.5, 0.5), at(x, y), 6, false
	b.TextSize = 28
	return b
end

local views: { [string]: (TrainGames.Play, Frame) -> View } = {}

-- Lane Weave: three lanes down the salt, rocks and stars coming, the player's own animal running.
function views.track(game: TrainGames.Play, layer: Frame): View
	local RUNNER, SPEED = 330, 240
	local function x(lane: number, y: number): number
		return W / 2 + (lane - 2) * (58 + 22 * y / H) -- the track widens towards the player
	end
	local dashes: { Frame } = {}
	for k = 0, 15 do
		local d = Style.frame(layer, UDim2.fromOffset(6, 26), Color3.fromRGB(255, 250, 232))
		d.AnchorPoint, d.ZIndex = Vector2.new(0.5, 0.5), 1
		Style.round(d, 3)
		dashes[k + 1] = d
	end
	local runner = Instance.new("Frame")
	runner.AnchorPoint, runner.Size, runner.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromOffset(104, 104), 5
	runner.BackgroundTransparency, runner.Position = 1, at(x(2, RUNNER), RUNNER)
	runner.Parent = layer
	for _, a in if S.profile then S.profile.animals else {} do
		if a.at == "track" then
			local view = Portrait.new(runner, StationRules.assetOf(a.s, a.v), {
				size = UDim2.fromScale(1, 1),
				rainbow = a.rainbow,
			})
			view.ZIndex, view.BackgroundTransparency = 5, 1 -- the animal alone, no card behind it
			break
		end
	end
	local function go(lane: number)
		lane = math.clamp(lane, 1, 3)
		if lane ~= game.lane then
			press(lane)
			TweenService:Create(runner, TweenInfo.new(0.1), { Position = at(x(game.lane, RUNNER), RUNNER) }):Play()
		end
	end
	bigButton(layer, "‹", 70, H - 56, 100, function()
		go(game.lane - 1)
	end)
	bigButton(layer, "›", W - 70, H - 56, 100, function()
		go(game.lane + 1)
	end)
	local shown: { [number]: ImageLabel } = {}
	return {
		draw = function(t)
			for k, d in dashes do
				local y = ((k - 1) // 2 * 60 + t * SPEED) % 480 - 40
				local lane = if k % 2 == 1 then 1.5 else 2.5
				d.Position = at(x(lane, y), y)
			end
			for i, it in game.items do
				local y = RUNNER - (it.at - t) * SPEED
				local img = shown[i]
				if img == nil and y > -50 and y < H + 50 and not it.done then
					img = picture(layer, if it.rock then "rock" else "star", if it.rock then 70 else 50, 0, -100)
					shown[i] = img
				end
				if img then
					img.Position = at(x(it.lane :: number, y), y)
					if y > H + 60 then
						img:Destroy()
						shown[i] = nil
					end
				end
			end
			window.note(`★ {game.got} / {game.total}    {math.max(0, math.ceil(game.length - t))}s`)
		end,
		event = function(kind, i)
			local img = shown[i :: number]
			if kind == "star" and img then
				shown[i :: number] = nil
				burst(img)
				Style.sound("claim", 1.3)
			elseif kind == "hit" then
				shout(layer, "Oof!", runner.Position.X.Offset, RUNNER - 70, C.bad)
				Style.sound("denied")
			end
		end,
		dir = function(d)
			if d == 4 then
				go(game.lane - 1)
			elseif d == 2 then
				go(game.lane + 1)
			end
		end,
		tap = function(px)
			go(game.lane + (if px < W / 2 then -1 else 1))
		end,
	}
end

-- Heave!: hold to build power, let go in the gold.
function views.gym(game: TrainGames.Play, layer: Frame): View
	local boulder = picture(layer, "boulder", 130, W / 2 - 40, 260)
	local bar = Style.frame(layer, UDim2.fromOffset(46, 300), C.card)
	bar.Position, bar.ZIndex = at(590, 52), 4
	Style.round(bar, 12)
	Style.stroke(bar, C.ink, 4)
	local fill = Style.frame(bar, UDim2.fromScale(1, 0), C.good)
	fill.AnchorPoint, fill.Position, fill.ZIndex = Vector2.new(0, 1), UDim2.fromScale(0, 1), 4
	Style.round(fill, 12)
	local gold = Style.frame(bar, UDim2.fromScale(1, 0.2), Color3.fromRGB(255, 196, 40))
	gold.ZIndex, gold.BackgroundTransparency = 5, 0.25
	Style.stroke(gold, C.ink, 2)
	local function lift(down: boolean)
		if down ~= (game.pressAt ~= nil) then
			press(if down then 1 else 0)
		end
	end
	local button = bigButton(layer, "HOLD", 110, H - 60, 160, function() end)
	for _, pressed in { button :: GuiButton, layer:FindFirstChild("Pad") :: GuiButton } do
		pressed.InputBegan:Connect(function(input: InputObject)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
				lift(true)
			end
		end)
	end
	table.insert(
		links,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
				lift(false)
			end
		end)
	)
	return {
		draw = function(t)
			local i = math.min(game.lifts + 1, 5)
			local side = 110 + 24 * i
			local power = if game.pressAt then TrainGames.power(game, i, t - game.pressAt) else 0
			local shake = if power > 0 then math.sin(t * 60) * 3 * power else 0
			boulder.Size = UDim2.fromOffset(side, side)
			boulder.Position = at(W / 2 - 40 + shake, 340 - side / 2 - math.min(power, 1) * 90)
			fill.Size = UDim2.fromScale(1, math.min(power, 1))
			gold.Position = UDim2.fromScale(0, 1 - math.min(1, game.gold[i] + game.half[i]))
			gold.Size = UDim2.fromScale(1, game.half[i] * 2)
			window.note(`Lift {i} / 5`)
		end,
		event = function(kind)
			local words = if kind == "perfect" then "Perfect!" elseif kind == "good" then "Good" else "Slipped!"
			shout(layer, words, W / 2 - 40, 120, if kind == "slip" then C.bad else C.accent)
			Style.sound(if kind == "slip" then "denied" else "claim")
		end,
		hold = lift,
	}
end

-- Stroke and Breathe: a stroke falls to each paw in time; the breath bar drops on a miss.
function views.pool(game: TrainGames.Play, layer: Frame): View
	local RING = 318
	local xs = { 240, 480 }
	local paws: { ImageButton } = {}
	for side, px in xs do
		local paw = Instance.new("ImageButton")
		paw.Name, paw.BackgroundTransparency, paw.Image = `Paw{side}`, 1, GameArt.id("paw")
		paw.AnchorPoint, paw.Position, paw.Size = Vector2.new(0.5, 0.5), at(px, RING), UDim2.fromOffset(120, 120)
		paw.ImageTransparency, paw.ZIndex, paw.Selectable = 0.3, 4, false
		paw.Parent = layer
		paw.InputBegan:Connect(function(input: InputObject)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
				press(side)
			end
		end)
		paws[side] = paw
	end
	local track = Style.frame(layer, UDim2.fromOffset(300, 24), C.card)
	track.AnchorPoint, track.Position, track.ZIndex = Vector2.new(0.5, 0), at(W / 2, 18), 4
	Style.round(track, 12)
	Style.stroke(track, C.ink, 3)
	local breath = Style.frame(track, UDim2.fromScale(1, 1), C.info)
	breath.ZIndex = 4
	Style.round(breath, 12)
	local word = Style.text(track, "Breath", 14, C.ink, UDim2.fromScale(1, 1))
	word.TextXAlignment, word.ZIndex = Enum.TextXAlignment.Center, 5
	local shown: { [number]: Frame } = {}
	local function flash(side: number)
		local paw = paws[side]
		paw.ImageTransparency = 0
		TweenService:Create(paw, TweenInfo.new(0.2), { ImageTransparency = 0.3 }):Play()
	end
	return {
		draw = function(t)
			for i, it in game.items do
				local y = RING - (it.at - t) * 210
				local dot = shown[i]
				if dot == nil and y > 40 and y < RING + 40 and not it.done then
					dot = Style.frame(layer, UDim2.fromOffset(56, 56), Color3.fromRGB(240, 252, 255))
					dot.AnchorPoint, dot.ZIndex = Vector2.new(0.5, 0.5), 5
					Style.round(dot, 28)
					Style.stroke(dot, C.info, 6)
					shown[i] = dot
				end
				if dot then
					dot.Position = at(xs[it.side :: number], y)
					if it.done or y > RING + 45 then
						dot:Destroy()
						shown[i] = nil
					end
				end
			end
			breath.Size = UDim2.fromScale(math.clamp(game.breath, 0, 1), 1)
			window.note(`Length {if game.got * 2 < game.total then 1 else 2} of 2    {game.got} strokes`)
		end,
		event = function(kind, i)
			if kind == "stroke" then
				local side = game.items[i :: number].side :: number
				flash(side)
				shout(layer, "Splash!", xs[side], RING - 80, C.info)
				Style.sound("press", 1.2)
			else
				shout(layer, "Miss", W / 2, RING - 80, C.bad)
			end
		end,
		dir = function(d)
			if d == 4 then
				press(1)
			elseif d == 2 then
				press(2)
			end
		end,
		tap = function(px)
			press(if px < W / 2 then 1 else 2)
		end,
	}
end

-- Rune Echo: watch the runes light, then tap them back in order.
function views.library(game: TrainGames.Play, layer: Frame): View
	local DIM = Color3.fromRGB(150, 140, 170)
	local runes: { ImageButton } = {}
	local yours = false
	local say = Style.text(layer, "", 26, Color3.new(1, 1, 1), UDim2.fromOffset(400, 36))
	say.AnchorPoint, say.Position, say.ZIndex = Vector2.new(0.5, 0), at(W / 2, 30), 5
	say.TextXAlignment = Enum.TextXAlignment.Center
	Style.outline(say)
	local function light(v: number)
		local rune = runes[v]
		rune.ImageColor3, rune.Size = Color3.new(1, 1, 1), UDim2.fromOffset(132, 132)
		Style.sound("claim", 0.7 + v * 0.12)
		task.delay(0.36, function()
			rune.ImageColor3, rune.Size = DIM, UDim2.fromOffset(112, 112)
		end)
	end
	local function show()
		yours = false
		say.Text = "Watch"
		local mine = token
		task.delay(0.7, function()
			for k = 1, game.len do
				if mine ~= token or game.over then
					return
				end
				light(game.runes[k])
				task.wait(0.55)
			end
			if mine == token then
				yours, say.Text = true, "Your turn"
			end
		end)
	end
	for v = 1, 6 do
		local rune = Instance.new("ImageButton")
		rune.Name, rune.BackgroundTransparency, rune.Image = `Rune{v}`, 1, GameArt.id(`rune{v}`)
		rune.AnchorPoint, rune.Size, rune.ImageColor3, rune.ZIndex =
			Vector2.new(0.5, 0.5), UDim2.fromOffset(112, 112), DIM, 4
		rune.Position = at(W / 2 + ((v - 1) % 3 - 1) * 150, 150 + (v - 1) // 3 * 145)
		rune.Parent = layer
		rune.Activated:Connect(function()
			if yours then
				light(v)
				press(v)
			end
		end)
		runes[v] = rune
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = runes[1]
	end
	show()
	return {
		draw = function()
			window.note(`Round {math.min(game.rounds + 1, 5)} of 5`)
		end,
		event = function(kind)
			if kind == "round" then
				shout(layer, "Yes!", W / 2, 90, C.good)
				if not game.over then
					show()
				end
			else
				shout(layer, "Not that one", W / 2, 90, C.bad)
				Style.sound("denied")
			end
		end,
	}
end

-- Healing Bubbles: pop the gold ones before they burst.
function views.spring(game: TrainGames.Play, layer: Frame): View
	local shown: { [number]: ImageButton } = {}
	return {
		draw = function(t)
			for i, it in game.items do
				local age = (t - it.at) / (it.life :: number)
				local bubble = shown[i]
				if bubble == nil and age >= 0 and age < 1 and not it.done then
					bubble = Instance.new("ImageButton")
					local b = bubble :: ImageButton
					b.Name, b.BackgroundTransparency = `Bubble{i}`, 1
					b.Image = GameArt.id(if it.dark then "bubble_dark" else "bubble_gold")
					b.AnchorPoint, b.Size, b.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromOffset(84, 84), 4
					b.Parent = layer
					b.InputBegan:Connect(function(input: InputObject)
						local kind = input.UserInputType
						if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
							press(i)
						end
					end)
					b.Activated:Connect(function(input: InputObject) -- a pad's choose
						if input and input.UserInputType == Enum.UserInputType.Gamepad1 then
							press(i)
						end
					end)
					shown[i] = b
				end
				if bubble then
					local px = 50 + (it.x :: number) * (W - 100) + math.sin(t * 3 + i) * 8
					bubble.Position = at(px, H - 30 - age * (H - 60))
					if age >= 1 then
						bubble:Destroy()
						shown[i] = nil
					end
				end
			end
			window.note(`Streak {game.streak}    {math.max(0, math.ceil(game.length - t))}s`)
		end,
		event = function(kind, i)
			local bubble = shown[i :: number]
			if bubble == nil or kind == "burst" then
				return
			end
			shown[i :: number] = nil
			local p = bubble.Position
			shout(
				layer,
				if kind == "pop" then `+{game.streak}` else "Yuck!",
				p.X.Offset,
				p.Y.Offset,
				if kind == "pop" then C.good else C.bad
			)
			Style.sound(if kind == "pop" then "press" else "denied", 1.4)
			bubble:Destroy()
		end,
	}
end

-- Shield Block: turn the shield to the side each blow comes from.
function views.guard(game: TrainGames.Play, layer: Frame): View
	local OUT = { Vector2.new(0, -1), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(-1, 0) }
	local shield = picture(layer, "shield", 112, W / 2, H / 2)
	shield.ZIndex = 5
	local function turn(d: number)
		press(d)
		local o = OUT[d]
		TweenService:Create(shield, TweenInfo.new(0.08), { Position = at(W / 2 + o.X * 70, H / 2 + o.Y * 70) }):Play()
	end
	local shown: { [number]: ImageLabel } = {}
	return {
		draw = function(t)
			for i, it in game.items do
				local left = (it.at - t) / (it.fly :: number)
				local blow = shown[i]
				if blow == nil and left <= 1 and left > 0 and not it.done then
					blow = picture(layer, "blow", 90, 0, -100)
					blow.Rotation = ((it.side :: number) - 1) * 90
					shown[i] = blow
				end
				if blow then
					local o, far = OUT[it.side :: number], 110 + math.max(0, left) * 260
					blow.Position = at(W / 2 + o.X * far, H / 2 + o.Y * far * 0.62)
				end
			end
			window.note(`{string.rep("♥", math.max(0, game.hearts))}    {game.got} blocked`)
		end,
		event = function(kind, i)
			local blow = shown[i :: number]
			if blow then
				shown[i :: number] = nil
				burst(blow)
			end
			local o = OUT[game.items[i :: number].side :: number]
			shout(
				layer,
				if kind == "block" then "Blocked!" else "Ouch!",
				W / 2 + o.X * 120,
				H / 2 + o.Y * 90,
				if kind == "block" then C.good else C.bad
			)
			Style.sound(if kind == "block" then "claim" else "denied")
		end,
		dir = turn,
		tap = function(px, py)
			local dx, dy = (px - W / 2) / W, (py - H / 2) / H
			turn(if math.abs(dx) > math.abs(dy) then (if dx > 0 then 2 else 4) else (if dy > 0 then 3 else 1))
		end,
	}
end

-- A run --------------------------------------------------------------------------------------------------------------
local start: (string) -> ()

local function finish(r: Run, station: string)
	r.done = true
	context.Enabled = false
	local log = TrainGames.encode(r.log)
	window.card("Done!", "Counting your run...", {})
	local mine = token
	task.delay(0.4, function()
		if mine == token and not send("play_end", log) then
			window.card("That run did not count", "Nothing was lost.", {
				{
					"Play again",
					function()
						start(station)
					end,
				},
				{ "Close", window.close, "ghost" },
			})
		end
	end)
end

-- The course has arrived: count down and play it.
local function play(station: string, seed: number)
	local game = TrainGames.new(station, seed)
	if game == nil then
		return
	end
	window.open(TrainGames.GAMES[station].name, `bg_{station}`, stop)
	local mine = token
	local count = Style.text(field, "", 90, Color3.new(1, 1, 1), UDim2.fromOffset(200, 120))
	count.AnchorPoint, count.Position, count.ZIndex = Vector2.new(0.5, 0.5), at(W / 2, H / 2), 25
	count.TextXAlignment = Enum.TextXAlignment.Center
	Style.outline(count)
	task.spawn(function()
		for _, n in { "3", "2", "1" } do
			count.Text = n
			Style.sound("press")
			task.wait(0.6)
			if mine ~= token then
				return
			end
		end
		count:Destroy()
		local layer = Instance.new("Frame")
		layer.BackgroundTransparency, layer.Size, layer.ZIndex = 1, UDim2.fromScale(1, 1), 1
		layer.Parent = field
		-- under the game's own pieces: a swipe or a tap anywhere on the field
		local pad = Instance.new("TextButton")
		pad.Name, pad.Text, pad.BackgroundTransparency, pad.Selectable = "Pad", "", 1, false
		pad.Size, pad.ZIndex = UDim2.fromScale(1, 1), 0
		pad.Parent = layer
		local view = views[station](game, layer)
		local r: Run = { game = game, log = {}, start = os.clock(), view = view, done = false }
		run = r
		context.Enabled = true
		local from: Vector3? = nil
		pad.InputBegan:Connect(function(input: InputObject)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
				from = input.Position
			end
		end)
		table.insert(
			links,
			UserInputService.InputChanged:Connect(function(input: InputObject)
				local kind = input.UserInputType
				if
					from
					and view.dir
					and (kind == Enum.UserInputType.MouseMovement or kind == Enum.UserInputType.Touch)
				then
					local d = input.Position - from
					if d.Magnitude > 30 then
						from = nil
						view.dir(
							if math.abs(d.X) > math.abs(d.Y)
								then (if d.X > 0 then 2 else 4)
								else (if d.Y > 0 then 3 else 1)
						)
					end
				end
			end)
		)
		table.insert(
			links,
			UserInputService.InputEnded:Connect(function(input: InputObject)
				local began = from
				from = nil
				local kind = input.UserInputType
				if
					began
					and view.tap
					and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch)
				then
					local size = pad.AbsoluteSize
					view.tap(
						(input.Position.X - pad.AbsolutePosition.X) / size.X * W,
						(input.Position.Y - pad.AbsolutePosition.Y) / size.Y * H
					)
				end
			end)
		)
		table.insert(
			links,
			UserInputService.InputBegan:Connect(function(input: InputObject)
				local d = ARROWS[input.KeyCode]
				if d and view.dir then
					view.dir(d)
				end
			end)
		)
		for d, a in moves do
			table.insert(
				links,
				a.Pressed:Connect(function()
					if view.dir then
						view.dir(d)
					end
				end)
			)
		end
		table.insert(
			links,
			holdKey.Pressed:Connect(function()
				if view.hold then
					view.hold(true)
				end
			end)
		)
		table.insert(
			links,
			holdKey.Released:Connect(function()
				if view.hold then
					view.hold(false)
				end
			end)
		)
		table.insert(
			links,
			RunService.RenderStepped:Connect(function()
				if S.fighting then
					window.close()
					return
				end
				if r.done then
					return
				end
				local t = now(r)
				TrainGames.advance(r.game, t)
				drain(r)
				r.view.draw(math.min(t, r.game.length))
				if r.game.over then
					finish(r, station)
				end
			end)
		)
	end)
end

function start(station: string)
	send("play_start", station) -- the server answers with the course (Hud.playFx)
end

-- A ground's "Play" prompt.
function Hud.train(station: string)
	local game = TrainGames.GAMES[station]
	if game == nil or S.profile == nil then
		return
	end
	local training = false
	for _, a in S.profile.animals do
		training = training or a.at == station
	end
	if not training then
		Style.toast(screen, `Send an animal to train here to play {game.name}`)
		return
	end
	window.open(game.name, `bg_{station}`)
	window.card(game.name, `{game.how}\nA good run takes up to 5 minutes off the training.`, {
		{
			"Play",
			function()
				start(station)
			end,
		},
		{ "Not now", window.close, "ghost" },
	})
end

-- The server's word: a course to play, or how a run went.
function Hud.playFx(payload: any)
	local game = TrainGames.GAMES[payload.station]
	if payload.seed then
		play(payload.station, payload.seed)
		return
	end
	if not window.isOpen(game.name) then
		return
	end
	local words = if payload.cut > 0
		then `{Format.left(payload.cut)} off the training!`
		elseif payload.earned > 0 then `This ground has paid. It pays again in {Format.left(payload.next)}.`
		else "No time off the training this run."
	Style.sound(if payload.cut > 0 then "claim" else "press")
	window.card(TrainGames.grade(payload.score).name, words, {
		{
			"Play again",
			function()
				start(payload.station)
			end,
		},
		{ "Done", window.close, "ghost" },
	})
end

return nil
