--!strict
-- Turn the Egg (decision 0202): the egg minigame at the Hatchery, opened from a hatching egg's prompt. The egg rolls
-- to one side; the arrow and a closing ring say which and when, and the player taps that side. `BroodGames` judges a
-- run as it is played and the server replays the same inputs, so this only draws it and says what was pressed.
-- It borrows the minigames' window (App.gameWindow, HudGames) and paints its own scene in it: a barn at dusk, a
-- nest of straw, the egg's own portrait tilting on its base, a glow that grows with the warmth, embers on every
-- good turn. One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local BroodGames = require(Shared:WaitForChild("BroodGames"))
local StationConfig = require(Shared:WaitForChild("StationConfig"))
local StationProgress = require(Shared:WaitForChild("StationProgress"))
local Format = require(ReplicatedStorage:WaitForChild("Kit"):WaitForChild("Format"))
local Style = require(script.Parent:WaitForChild("Style"))
local App: any = require(script.Parent:WaitForChild("HudApp"))
local S = App.S
local C = App.C
local Hud = App.Hud
local send = App.send
local screen = App.screen
local window = App.gameWindow
local W, H = window.W, window.H
local field: Frame = window.field

local EMBER = Color3.fromRGB(255, 176, 64)
local GLOW = Color3.fromRGB(255, 214, 120)
local STRAW = Color3.fromRGB(205, 160, 84)
local PAD_X = { 96, W - 96 } -- the left and right pads
local PAD_Y, PAD = 250, 104
local EGG_AT, EGG = Vector2.new(W / 2, 322), 190

-- The controls: A and D (and the pad's) through the Input Action System so they stop moving the character while the
-- egg is open; the arrow keys, which Roblox's own controls take first, from UserInputService.
local K = Enum.KeyCode
local context = Instance.new("InputContext")
context.Name, context.Priority, context.Sink, context.Enabled = "BroodGame", 3000, true, false
local sides: { InputAction } = {}
for side, keys in { { K.A, K.DPadLeft }, { K.D, K.DPadRight } } do
	local a = Instance.new("InputAction")
	a.Name = `Side{side}`
	for _, key in keys do
		local b = Instance.new("InputBinding")
		b.KeyCode = key
		b.Parent = a
	end
	a.Parent = context
	sides[side] = a
end
local ARROWS: { [Enum.KeyCode]: number } = { [K.Left] = 1, [K.Right] = 2 }
context.Parent = ReplicatedStorage

type Run = {
	game: BroodGames.Play,
	log: { { t: number, v: number } },
	start: number,
	done: boolean,
}
local links: { RBXScriptConnection } = {}
local token = 0 -- a countdown or a late reply for a window since closed does nothing
local view: any = nil -- the scene now drawn: its pieces, set by `scene`

local function stop()
	view = nil
	token += 1
	context.Enabled = false
	for _, link in links do
		link:Disconnect()
	end
	table.clear(links)
end

local function at(x: number, y: number): UDim2
	return UDim2.fromOffset(x, y)
end

local function disc(parent: Instance, side: number, colour: Color3, x: number, y: number, alpha: number?): Frame
	local f = Style.frame(parent, UDim2.fromOffset(side, side), colour)
	f.AnchorPoint, f.Position, f.BackgroundTransparency = Vector2.new(0.5, 0.5), at(x, y), alpha or 0
	Style.round(f, side / 2)
	return f
end

-- Warm sparks that fly out of the egg and fade.
local function embers(layer: Instance, n: number, power: number)
	for _ = 1, n do
		local size = math.random(5, 10)
		local e = disc(layer, size, if math.random() < 0.5 then EMBER else GLOW, EGG_AT.X, EGG_AT.Y - 100)
		e.ZIndex = 9
		local a = math.rad(math.random(200, 340))
		local d = math.random(60, 130) * power
		TweenService:Create(e, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = at(EGG_AT.X + math.cos(a) * d, EGG_AT.Y - 100 + math.sin(a) * d),
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(2, 2),
		}):Play()
		task.delay(0.75, e.Destroy, e)
	end
end

-- A short word that floats up and goes.
local function shout(layer: Instance, words: string, x: number, y: number, colour: Color3)
	local label = Style.text(layer, words, 32, colour, UDim2.fromOffset(240, 42))
	label.AnchorPoint, label.Position, label.ZIndex = Vector2.new(0.5, 0.5), at(x, y), 12
	label.TextXAlignment = Enum.TextXAlignment.Center
	Style.outline(label)
	TweenService:Create(label, TweenInfo.new(0.7), {
		Position = at(x, y - 46),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	task.delay(0.75, label.Destroy, label)
end

-- The barn at dusk, the nest, the egg and the two pads. `k`'s egg is the one in the nest.
local function scene(k: number)
	local e = S.profile.eggs[k]
	local back = Style.frame(field, UDim2.fromScale(1, 1), Color3.new(1, 1, 1))
	back.ZIndex = 0
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.fromRGB(46, 28, 52), Color3.fromRGB(196, 108, 52))
	grad.Parent = back
	-- slow dust in the lamp light
	for _ = 1, 16 do
		local d = disc(back, math.random(3, 6), GLOW, math.random(0, W), math.random(40, H), 0.6)
		d.ZIndex = 1
		TweenService:Create(
			d,
			TweenInfo.new(math.random(40, 90) / 10, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{
				Position = at(d.Position.X.Offset + math.random(-30, 30), d.Position.Y.Offset - math.random(40, 120)),
				BackgroundTransparency = 0.95,
			}
		):Play()
	end
	-- the glow: rings that swell with the warmth
	local rings = {}
	for i, size in { 360, 280, 210 } do
		rings[i] = disc(field, size, GLOW, EGG_AT.X, EGG_AT.Y - 100, 0.93 - i * 0.02)
		rings[i].ZIndex = 2
	end
	-- the nest
	local nest = Style.frame(field, UDim2.fromOffset(330, 70), Color3.fromRGB(150, 104, 50))
	nest.AnchorPoint, nest.Position, nest.ZIndex = Vector2.new(0.5, 0.5), at(EGG_AT.X, EGG_AT.Y + 4), 3
	Style.round(nest, 35)
	Style.stroke(nest, C.ink, 3)
	local lining = Style.frame(field, UDim2.fromOffset(280, 44), Color3.fromRGB(205, 160, 84))
	lining.AnchorPoint, lining.Position, lining.ZIndex = Vector2.new(0.5, 0.5), at(EGG_AT.X, EGG_AT.Y - 4), 4
	Style.round(lining, 22)
	local straw = Random.new(7)
	for _ = 1, 22 do
		local s = Style.frame(
			field,
			UDim2.fromOffset(straw:NextInteger(26, 46), 5),
			STRAW:Lerp(C.ink, straw:NextNumber(0, 0.35))
		)
		s.AnchorPoint, s.Rotation = Vector2.new(0.5, 0.5), straw:NextInteger(-35, 35)
		s.Position, s.ZIndex = at(EGG_AT.X + straw:NextInteger(-150, 150), EGG_AT.Y + straw:NextInteger(-18, 26)), 4
		Style.round(s, 3)
	end
	-- the egg: its own portrait, tilting on its base
	local egg = App.eggArt(field, e.egg, EGG)
	egg.BackgroundTransparency = 1
	egg.AnchorPoint, egg.Position, egg.ZIndex = Vector2.new(0.5, 0.86), at(EGG_AT.X, EGG_AT.Y - 8), 6
	local front = Style.frame(field, UDim2.fromOffset(330, 40), Color3.fromRGB(150, 104, 50)) -- the rim, over its foot
	front.AnchorPoint, front.Position, front.ZIndex = Vector2.new(0.5, 0.5), at(EGG_AT.X, EGG_AT.Y + 22), 7
	Style.round(front, 20)
	Style.stroke(front, C.ink, 3)
	front.BackgroundTransparency = 0
	-- the pads
	local pads, closing = {}, {}
	for side = 1, 2 do
		local pad = disc(field, PAD, Color3.fromRGB(70, 44, 48), PAD_X[side], PAD_Y, 0.15)
		pad.ZIndex = 8
		Style.stroke(pad, C.sand, 4)
		local arrow = Style.text(pad, if side == 1 then "‹" else "›", 78, C.sand, UDim2.fromScale(1, 1))
		arrow.TextXAlignment, arrow.TextYAlignment = Enum.TextXAlignment.Center, Enum.TextYAlignment.Center
		arrow.ZIndex = 9
		local ring = disc(field, PAD, Color3.new(1, 1, 1), PAD_X[side], PAD_Y, 1) -- the ring that closes on the pad
		ring.ZIndex = 10
		local line = Style.stroke(ring, C.gold, 6)
		line.Name, line.Enabled = "Line", false
		local key = Style.key(field, if side == 1 then "A" else "D")
		key.AnchorPoint, key.Position, key.ZIndex = Vector2.new(0.5, 0), at(PAD_X[side], PAD_Y + PAD / 2 + 12), 9
		pads[side], closing[side] = pad, ring
	end
	-- the warmth bar
	local bar, set = Style.bar(field, UDim2.fromOffset(300, 20), C.accent)
	bar.AnchorPoint, bar.Position, bar.ZIndex = Vector2.new(0.5, 0), at(W / 2, 14), 9
	local mark = Style.text(field, "", 16, C.sand, UDim2.fromOffset(300, 22))
	mark.AnchorPoint, mark.Position, mark.ZIndex = Vector2.new(0.5, 0), at(W / 2, 38), 9
	mark.TextXAlignment = Enum.TextXAlignment.Center
	Style.outline(mark)
	for _, cut in { 0.2, 0.45, 0.7, 0.9 } do -- where each grade starts
		local tick = Style.frame(bar, UDim2.fromOffset(2, 20), C.ink)
		tick.Position, tick.ZIndex = UDim2.new(cut, -1, 0, 0), 10
	end
	view = {
		egg = egg,
		rings = rings,
		pads = pads,
		closing = closing,
		set = set,
		mark = mark,
		rot = 0,
		pulse = 0,
	}
	return view
end

-- The egg as it should lean at `t`: a shiver and a lean towards the coming side from the tell, a roll as it comes,
-- a settle after, and a slow breath between.
local function lean(game: BroodGames.Play, t: number): number
	for _, w in game.wobbles do
		local sign = if w.side == 1 then -1 else 1
		local dt = t - w.at
		if dt >= -BroodGames.TELL and dt < -0.05 then
			local p = 1 - -dt / BroodGames.TELL
			return sign * (2 + 5 * p) + math.sin(t * 46) * 2.2 * p
		elseif dt >= -0.05 and dt < 0.3 then
			return sign * 26
		elseif dt >= 0.3 and dt < 0.5 then
			return sign * 26 * (1 - (dt - 0.3) / 0.2)
		end
	end
	return math.sin(t * 2) * 1.5
end

local function draw(game: BroodGames.Play, t: number, dt: number)
	local v = view
	if v == nil then
		return
	end
	v.rot += (lean(game, t) - v.rot) * math.min(1, dt * 16)
	v.pulse = math.max(0, v.pulse - dt * 3)
	v.egg.Rotation = v.rot
	local grow = EGG * (1 + 0.07 * v.pulse)
	v.egg.Size = UDim2.fromOffset(grow, grow)
	v.egg.Position = at(EGG_AT.X + v.rot * 0.9, EGG_AT.Y - 8)
	-- the glow follows the warmth so far
	local warm = BroodGames.score(game)
	for i, ring in v.rings do
		ring.BackgroundTransparency = 0.93 - i * 0.02 - warm * 0.1 - v.pulse * 0.06 + math.sin(t * 3 + i) * 0.015
	end
	v.set(warm)
	local g = BroodGames.grade(warm)
	v.mark.Text = if g.warm > 0 then `{g.name} {math.floor(g.warm * 100 + 0.5)}% sooner` else "Keep it warm"
	-- the pad of the coming roll lights, and its ring closes on it
	for side = 1, 2 do
		local ring, pad = v.closing[side], v.pads[side]
		local active, lit = nil, false
		for _, w in game.wobbles do
			if w.side == side and not w.done and t >= w.at - BroodGames.TELL and t <= w.at + BroodGames.WINDOW then
				active = w
				lit = math.abs(t - w.at) <= BroodGames.WINDOW
			end
		end
		local line = ring:FindFirstChild("Line") :: UIStroke
		line.Enabled = active ~= nil
		if active then
			local p = math.max(0, active.at - t) / BroodGames.TELL
			local s = PAD * (1 + 0.9 * p)
			ring.Size = UDim2.fromOffset(s, s)
			line.Color = if lit then C.good else C.gold
			pad.BackgroundColor3 = if lit then Color3.fromRGB(150, 98, 40) else Color3.fromRGB(104, 66, 52)
		else
			pad.BackgroundColor3 = Color3.fromRGB(70, 44, 48)
		end
	end
	local done = 0
	for _, w in game.wobbles do
		done += if w.done then 1 else 0
	end
	window.note(`Roll {math.min(done + 1, #game.wobbles)} of {#game.wobbles}`)
end

local function press(r: Run, side: number)
	if r.done or r.game.over or #r.log >= BroodGames.MAX_INPUTS then
		return
	end
	local t = math.floor((os.clock() - r.start) * 100) / 100
	BroodGames.input(r.game, t, side)
	table.insert(r.log, { t = t, v = side })
	local events = r.game.events
	r.game.events = {}
	for _, ev in events do
		local x = PAD_X[side]
		if ev.kind == "snug" or ev.kind == "near" then
			if view then
				view.pulse = 1
			end
			embers(field, if ev.kind == "snug" then 14 else 7, if ev.kind == "snug" then 1 else 0.6)
			shout(
				field,
				if ev.kind == "snug" then "Snug!" else "Near",
				EGG_AT.X,
				120,
				if ev.kind == "snug" then C.gold else C.sand
			)
			Style.sound("press", 1 + math.min(r.game.streak, 10) * 0.04)
		elseif ev.kind == "slip" then
			shout(field, "Wrong way!", x, PAD_Y - 80, C.bad)
			Style.sound("denied")
		else
			shout(field, "Not now", x, PAD_Y - 80, C.sand)
		end
	end
end

local function finish(r: Run)
	r.done = true
	context.Enabled = false
	local log = BroodGames.encode(r.log)
	window.card("Done!", "Counting the warmth...", {})
	local mine = token
	task.delay(0.4, function()
		if mine == token and not send("brood_end", log) then
			window.card("That run did not count", "Nothing was lost.", { { "Close", window.close, "ghost" } })
		end
	end)
end

-- The course has arrived: count down, then play it.
local function play(seed: number)
	local game = BroodGames.new(seed)
	local mine = token
	local count = Style.text(field, "", 90, Color3.new(1, 1, 1), UDim2.fromOffset(200, 120))
	count.AnchorPoint, count.Position, count.ZIndex = Vector2.new(0.5, 0.5), at(W / 2, 150), 25
	count.TextXAlignment = Enum.TextXAlignment.Center
	Style.outline(count)
	local old = field:FindFirstChild("Card")
	if old then
		old:Destroy()
	end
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
		local r: Run = { game = game, log = {}, start = os.clock(), done = false }
		context.Enabled = true
		local help = Style.text(field, "Tap the side the egg rolls to", 18, C.sand, UDim2.fromOffset(300, 24))
		help.AnchorPoint, help.Position, help.ZIndex = Vector2.new(0.5, 0), at(W / 2, 62), 9
		help.TextXAlignment = Enum.TextXAlignment.Center
		Style.outline(help)
		-- a tap anywhere: the left half or the right
		local pad = Instance.new("TextButton")
		pad.Name, pad.Text, pad.BackgroundTransparency, pad.Selectable = "Pad", "", 1, false
		pad.Size, pad.ZIndex = UDim2.fromScale(1, 1), 11
		pad.Parent = field
		table.insert(
			links,
			pad.InputBegan:Connect(function(input: InputObject)
				local kind = input.UserInputType
				if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
					press(r, if input.Position.X < pad.AbsolutePosition.X + pad.AbsoluteSize.X / 2 then 1 else 2)
				end
			end)
		)
		table.insert(
			links,
			UserInputService.InputBegan:Connect(function(input: InputObject)
				local side = ARROWS[input.KeyCode]
				if side then
					press(r, side)
				end
			end)
		)
		for side, a in sides do
			table.insert(
				links,
				a.Pressed:Connect(function()
					press(r, side)
				end)
			)
		end
		local last = os.clock()
		table.insert(
			links,
			RunService.RenderStepped:Connect(function()
				if S.fighting then
					window.close()
					return
				end
				local now = os.clock()
				local dt = now - last
				last = now
				if r.done then
					return
				end
				local t = math.floor((now - r.start) * 100) / 100
				BroodGames.advance(r.game, t)
				for _, ev in r.game.events do
					if ev.kind == "miss" then
						shout(field, "Missed", EGG_AT.X, 120, C.sand)
					end
				end
				r.game.events = {}
				draw(r.game, math.min(t, r.game.length), dt)
				if r.game.over then
					finish(r)
				end
			end)
		)
	end)
end

-- A slim card along the top, so the egg and the pads stay in sight: what the game is, or why it cannot be played now.
local function banner(heading: string, words: string, buttons: { { any } })
	local old = field:FindFirstChild("Card")
	if old then
		old:Destroy()
	end
	local card = Style.panel(field, UDim2.fromOffset(664, 104))
	card.Name, card.ZIndex = "Card", 20
	card.AnchorPoint, card.Position = Vector2.new(0.5, 0), at(W / 2, 8)
	local big = Style.text(card, heading, 24, C.text, UDim2.fromOffset(380, 30))
	big.Position = at(16, 8)
	local text = Style.text(card, words, 15, C.text, UDim2.fromOffset(390, 60))
	text.Position = at(16, 38)
	for n, b in buttons do
		local made = Style.button(card, b[1], b[2], b[3] or "good", UDim2.fromOffset(112, 52))
		made.Position = at(664 - 16 - 120 * (#buttons - n + 1) + 8, 26)
	end
end

-- Opens the egg `k`'s nest scene with a card over it (what it does, or why it cannot be turned now).
function Hud.brood(k: number)
	local e = S.profile and S.profile.eggs[k]
	if e == nil or e.since == nil then
		return
	end
	if e.quick then
		Style.toast(screen, "This egg is nearly hatched")
		return
	end
	local now = Workspace:GetServerTimeNow()
	local rest = (e.tended or 0) + StationProgress.BROOD_EVERY - now
	local def = StationConfig.egg(e.egg)
	window.open("Turn the Egg", nil, stop)
	scene(k)
	local warm = math.floor((e.warm or 0) * 100 + 0.5)
	local words
	if (e.warm or 0) >= StationProgress.BROOD_CAP then
		words = "This egg is as warm as it will get."
	elseif rest > 0 then
		words = `Let it rest. You can turn it again in {Format.left(rest)}.`
	else
		words = `Tap the side the egg rolls to. A warm egg hatches sooner. Warmth so far: {warm}% of {math.floor(
			StationProgress.BROOD_CAP * 100
		)}%.`
	end
	local buttons: { { any } } = {
		{
			"Turn it",
			function()
				send("brood_start", k)
			end,
		},
		{ "Not now", window.close, "ghost" },
	}
	if (e.warm or 0) >= StationProgress.BROOD_CAP or rest > 0 then
		buttons = { { "Close", window.close, "ghost" } }
	end
	banner(if def then def.name else "Your egg", words, buttons)
end

-- The server's word: a course to play, or how a run went.
function Hud.broodFx(payload: any)
	if payload.seed then
		if window.isOpen("Turn the Egg") then
			play(payload.seed)
		end
		return
	end
	if not window.isOpen("Turn the Egg") then
		return
	end
	local g = BroodGames.grade(payload.score)
	local words = if payload.warm > 0
		then `{math.floor(payload.warm * 100 + 0.5)}% off its wait. It hatches in {Format.left(
			math.max(0, payload.due - Workspace:GetServerTimeNow())
		)}.`
		elseif payload.earned > 0 then "This egg is as warm as it will get."
		else "No warmth this time."
	Style.sound(if payload.warm > 0 then "claim" else "press")
	window.card(g.name, words, { { "Done", window.close } })
end

return nil
