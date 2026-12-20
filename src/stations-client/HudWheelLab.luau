--!strict
-- The QTE Lab (decision 0199): the nine Wheel Duel v5 QTEs, one at a time, to try and to feel. Pick a QTE, how many
-- beats, how wide its windows and how slow, and play it as often as you like; the result shows beside it. The rules are
-- `WheelQte` (a pure state machine, stepped here every frame) and `WheelQteView` draws it. Admins open it from the
-- admin menu's Tests tab. It runs on this client alone: it pays nothing, saves nothing and sends nothing to the
-- server, which judges no press of it.
-- One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local WheelQte = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WheelQte"))
local Style = require(script.Parent:WaitForChild("Style"))
local WheelQteView = require(script.Parent:WaitForChild("WheelQteView"))
local App: any = require(script.Parent:WaitForChild("HudApp"))
local S = App.S
local screen = App.screen

local N = Style.N
local FONT = Enum.Font.FredokaOne
local BOARD = Vector2.new(1000, 560) -- drawn at this size, scaled to fit the screen
local KEYS = "WheelQteLabKeys"
local CLASS_COLOUR = {
	ATTACK = Color3.fromRGB(255, 116, 97),
	DEFENCE = Color3.fromRGB(104, 169, 255),
	UTILITY = Color3.fromRGB(82, 219, 161),
} :: { [string]: Color3 }
local GRADE_WORD = { P = "PERFECT!", G = "GREAT", O = "GOOD", M = "MISS" } :: { [string]: string }
local GRADE_COLOUR = { P = N.gold, G = N.lilac, O = N.text, M = N.bad } :: { [string]: Color3 }
local WINDOWS = { { "Narrow", "narrow" }, { "Normal", "norm" }, { "Wide", "wide" } }
local SPEEDS = { { "Normal", 1 }, { "Slow-mo", 1.3 } }
local ARROW_KEYS = {
	[Enum.KeyCode.Up] = "U",
	[Enum.KeyCode.W] = "U",
	[Enum.KeyCode.DPadUp] = "U",
	[Enum.KeyCode.Right] = "R",
	[Enum.KeyCode.D] = "R",
	[Enum.KeyCode.DPadRight] = "R",
	[Enum.KeyCode.Down] = "D",
	[Enum.KeyCode.S] = "D",
	[Enum.KeyCode.DPadDown] = "D",
	[Enum.KeyCode.Left] = "L",
	[Enum.KeyCode.A] = "L",
	[Enum.KeyCode.DPadLeft] = "L",
} :: { [Enum.KeyCode]: string }
local ARROW_KEY_LIST: { Enum.KeyCode } = {}
for code in ARROW_KEYS do
	table.insert(ARROW_KEY_LIST, code)
end

-- the screen ---------------------------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.Enabled = "WheelQteLab", false, true, false
gui.DisplayOrder, gui.ZIndexBehavior = screen.DisplayOrder + 3, Enum.ZIndexBehavior.Sibling
gui.Parent = screen.Parent
local back = Instance.new("TextButton") -- (a button: it takes the clicks meant for the world behind it)
back.Size, back.BackgroundColor3, back.BorderSizePixel, back.AutoButtonColor, back.Text =
	UDim2.fromScale(1, 1), N.glass, 0, false, ""
back.Parent = gui
local board = Instance.new("Frame")
board.Size, board.AnchorPoint, board.Position, board.BackgroundTransparency =
	UDim2.fromOffset(BOARD.X, BOARD.Y), Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 1
board.Parent = gui
local fit = Instance.new("UIScale")
fit.Parent = board
local function refit()
	local cam = Workspace.CurrentCamera
	if cam then
		local v = cam.ViewportSize
		fit.Scale = math.min(v.X / BOARD.X, v.Y / BOARD.Y, 1.4)
	end
end
refit()
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(refit)
end

local function text(parent: Instance, s: string, size: number, colour: Color3, at: Vector2, dim: Vector2): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.Font, l.TextSize, l.Text, l.TextColor3 = 1, FONT, size, s, colour
	l.Position, l.Size = UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(dim.X, dim.Y)
	l.TextWrapped = true
	l.Parent = parent
	return l
end
local function button(s: string, at: Vector2, dim: Vector2, onClick: () -> (), kind: string?): TextButton
	local b = Style.button(board, s, onClick, kind or "night", UDim2.fromOffset(dim.X, dim.Y))
	b.Position = UDim2.fromOffset(at.X, at.Y)
	return b
end

local titleL = text(board, "QTE LAB", 30, N.gold, Vector2.zero, Vector2.new(500, 40))
titleL.TextXAlignment = Enum.TextXAlignment.Left
local subL = text(
	board,
	"Wheel Duel v5's QTEs, nine of twelve. Nothing here pays, saves or reaches the server.",
	16,
	N.muted,
	Vector2.new(0, 42),
	Vector2.new(820, 24)
)
subL.TextXAlignment = Enum.TextXAlignment.Left

-- the run ---------------------------------------------------------------------------------------------------------
local run: WheelQte.Run? = nil
local kind, beats, windowKey, slow = "strike", 1, "norm", 1
local finished = true
local history: { string } = {}
local resultL = text(board, "", 36, N.text, Vector2.new(400, 438), Vector2.new(560, 44))
local historyL = text(board, "", 18, N.muted, Vector2.new(400, 484), Vector2.new(560, 24))
local hintL = text(
	board,
	"Tap: click, Space or A.   Arrows: swipe, the pad, arrow keys, WASD or the D-pad.",
	14,
	N.muted,
	Vector2.new(400, 516),
	Vector2.new(560, 40)
)
hintL.TextXAlignment = Enum.TextXAlignment.Left

local view = WheelQteView.new(board, {
	tap = function()
		if run then
			WheelQte.tap(run)
		end
	end,
	release = function()
		if run then
			WheelQte.release(run)
		end
	end,
	dir = function(d: string)
		if run then
			WheelQte.dir(run, d :: WheelQte.Dir)
		end
	end,
})
view.root.Position = UDim2.fromOffset(400, 92)
view.root.Visible = false

local kindButtons: { [string]: TextButton } = {}
local windowButtons: { [string]: TextButton } = {}
local speedButtons: { [number]: TextButton } = {}
local beatsL: TextLabel

local function paintNow()
	for k, b in kindButtons do
		Style.kind(b, if k == kind then "gold" else "night")
	end
	for k, b in windowButtons do
		Style.kind(b, if k == windowKey then "gold" else "night")
	end
	for k, b in speedButtons do
		Style.kind(b, if k == slow then "gold" else "night")
	end
end
local function paint()
	beatsL.Text = tostring(beats)
	historyL.Text = if #history == 0 then "" else "Last: " .. table.concat(history, "  ")
	paintNow()
	task.defer(paintNow) -- (Style.button puts a button's colour back as its click ends)
end

local function start()
	run = WheelQte.start(kind, beats, math.random(1, 1e6), WheelQte.WM[windowKey], slow)
	finished = false
	resultL.Text = ""
	view.show(run)
	paint()
end

local function finish()
	local r = run
	if r == nil then
		return
	end
	finished = true
	local res = WheelQte.result(r)
	resultL.Text = `{res.hits}/{res.n}   {GRADE_WORD[res.grade]}`
	resultL.TextColor3 = GRADE_COLOUR[res.grade]
	table.insert(history, 1, res.grade)
	if #history > 6 then
		table.remove(history)
	end
	paint()
	Style.sound("claim", if res.grade == "M" then 0.8 else 1.1)
end

local function pick(k: string)
	kind, beats = k, WheelQte.BASE_N[k]
	start()
end

-- the controls --------------------------------------------------------------------------------------------------
local classY = { ATTACK = 92, DEFENCE = 176, UTILITY = 260 }
for _, cls in { "ATTACK", "DEFENCE", "UTILITY" } do
	local head = text(board, cls, 18, CLASS_COLOUR[cls], Vector2.new(0, classY[cls]), Vector2.new(360, 22))
	head.TextXAlignment = Enum.TextXAlignment.Left
	local i = 0
	for _, k in WheelQte.KINDS do
		if WheelQte.CLASS[k] == cls then
			local col, row = i % 3, i // 3
			kindButtons[k] = button(
				WheelQte.TITLE[k],
				Vector2.new(col * 124, classY[cls] + 26 + row * 50),
				Vector2.new(116, 44),
				function()
					pick(k)
				end
			)
			kindButtons[k].TextSize = 13
			i += 1
		end
	end
end
local function rowLabel(s: string, y: number)
	local l = text(board, s, 16, N.muted, Vector2.new(0, y + 6), Vector2.new(86, 30))
	l.TextXAlignment = Enum.TextXAlignment.Left
end
rowLabel("BEATS", 402)
button("−", Vector2.new(90, 402), Vector2.new(44, 40), function()
	beats = math.max(1, beats - 1)
	start()
end)
beatsL = text(board, "1", 26, N.text, Vector2.new(138, 406), Vector2.new(60, 32))
button("+", Vector2.new(202, 402), Vector2.new(44, 40), function()
	beats = math.min(WheelQte.MAX_N, beats + 1)
	start()
end)
rowLabel("WINDOW", 454)
for i, w in WINDOWS do
	windowButtons[w[2] :: string] = button(
		w[1] :: string,
		Vector2.new(90 + (i - 1) * 90, 454),
		Vector2.new(84, 40),
		function()
			windowKey = w[2] :: string
			start()
		end
	)
end
rowLabel("SPEED", 504)
for i, w in SPEEDS do
	speedButtons[w[2] :: number] = button(
		w[1] :: string,
		Vector2.new(90 + (i - 1) * 100, 504),
		Vector2.new(94, 40),
		function()
			slow = w[2] :: number
			start()
		end
	)
end

-- opening and closing -------------------------------------------------------------------------------------------
local function close()
	gui.Enabled, run = false, nil
	view.hide()
	ContextActionService:UnbindAction(KEYS)
	GuiService.TouchControlsEnabled = true
end
button("Leave", Vector2.new(860, 0), Vector2.new(140, 44), close, "ghost")

-- The keys: one action takes the tap keys and the arrows before the camera's own arrow-key binding can.
local function onKey(_: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	local code = input.KeyCode
	local r = run
	if r == nil then
		return Enum.ContextActionResult.Sink
	end
	if code == Enum.KeyCode.Space or code == Enum.KeyCode.Return or code == Enum.KeyCode.ButtonA then
		if state == Enum.UserInputState.Begin then
			WheelQte.tap(r)
		else
			WheelQte.release(r)
		end
	elseif state == Enum.UserInputState.Begin then
		local d = ARROW_KEYS[code]
		if d then
			WheelQte.dir(r, d :: WheelQte.Dir)
		elseif code == Enum.KeyCode.R and finished then
			start()
		end
	end
	return Enum.ContextActionResult.Sink
end

RunService.RenderStepped:Connect(function(dt: number)
	local r = run
	if r == nil or not gui.Enabled then
		return
	end
	WheelQte.step(r, dt)
	view.draw()
	if r.done and r.doneT > 0.22 and not finished then
		finish()
	end
end)

local function open()
	if S.fighting then -- (a battle's own keys outrank these)
		Style.toast(screen, "Leave the battle first.", 3, "bad")
		return
	end
	gui.Enabled = true
	refit()
	GuiService.TouchControlsEnabled = false
	ContextActionService:BindActionAtPriority(
		KEYS,
		onKey,
		false,
		Enum.ContextActionPriority.High.Value + 10,
		Enum.KeyCode.Space,
		Enum.KeyCode.Return,
		Enum.KeyCode.ButtonA,
		Enum.KeyCode.R,
		unpack(ARROW_KEY_LIST)
	)
	pick(kind)
end

-- the admin test's way in: the admin menu's Tests tab
if App.adminTests then
	Style.button(App.adminTests, "QTE Lab", function()
		App.show(nil)
		open()
	end, "primary", UDim2.new(1, 0, 0, 44)).LayoutOrder =
		-3
end
Players.LocalPlayer.CharacterRemoving:Connect(close)

return nil
