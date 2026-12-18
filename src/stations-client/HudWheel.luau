--!strict
-- Wheel Duel v3 (decision 0198), the rudimentary in-game build of the browser sample: a run of three fights against
-- the Legion, on a screen of its own. Each animal in turn spins its two reels of cards in the middle of the screen,
-- the MOVE reel and the EFFECT reel, running sideways under a gold frame. The player stops them, may spend the team's
-- one redraw a round on either, picks a target and plays the move's presses (judged here, drawn by RumbleQte). Then
-- each foe spins its own reels and the player parries. Between fights the player picks one of three reel upgrades.
-- The rules are WheelDuelRules. Admins open it from the admin menu's Tests tab. It runs on this client alone and pays
-- and saves nothing: the server judges no press of it, so it must not pay before it does.
-- One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RumbleRules = require(Shared:WaitForChild("RumbleRules"))
local StationProgress = require(Shared:WaitForChild("StationProgress"))
local StationRules = require(Shared:WaitForChild("StationRules"))
local WheelDuelRules = require(Shared:WaitForChild("WheelDuelRules"))
local Style = require(script.Parent:WaitForChild("Style"))
local Portrait = require(script.Parent:WaitForChild("Portrait"))
local RumbleQte = require(script.Parent:WaitForChild("RumbleQte"))
local App: any = require(script.Parent:WaitForChild("HudApp"))
local S = App.S
local screen = App.screen

local W = WheelDuelRules
local N = Style.N
local WHITE, INK = Color3.new(1, 1, 1), Color3.fromRGB(20, 17, 10)
local FONT = Enum.Font.FredokaOne
local CLASS_COLOUR = {
	ATTACK = Color3.fromRGB(255, 116, 97),
	UTILITY = Color3.fromRGB(82, 219, 161),
	DEFENCE = Color3.fromRGB(104, 169, 255),
	SKULL = Color3.fromRGB(78, 70, 80),
	ENEMY = Color3.fromRGB(205, 92, 128),
} :: { [string]: Color3 }
local CAT_COLOUR = {
	AMPLIFY = Color3.fromRGB(244, 184, 64),
	QTE = Color3.fromRGB(176, 140, 255),
	BONUS = Color3.fromRGB(255, 157, 90),
	TEAM = Color3.fromRGB(82, 219, 161),
	DUD = Color3.fromRGB(96, 88, 98),
} :: { [string]: Color3 }
local TONE = { good = N.good, bad = N.bad, gold = N.gold, blue = Color3.fromRGB(140, 190, 255) } :: { [string]: Color3 }
local BOARD = Vector2.new(1100, 720) -- the screen is drawn at this size and scaled to fit
local CW, CH, STEP, WIN_W = 84, 104, 92, 640 -- a card on a reel, the gap from one to the next, and a reel's window
local DEAD = 14 -- a reel left spinning this long stops itself
local CLOSED = "wheel duel closed"
local ARROWS = "WheelDuelArrows"
local rng = Random.new()

-- the screen ---------------------------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.Enabled = "WheelDuel", false, true, false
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

local function box(parent: Instance, at: Vector2, size: Vector2, colour: Color3?, z: number?): Frame
	local f = Instance.new("Frame")
	f.Position, f.Size, f.BorderSizePixel = UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(size.X, size.Y), 0
	f.BackgroundColor3 = colour or N.key
	f.BackgroundTransparency = if colour then 0 else 1
	f.ZIndex = z or 1
	f.Parent = parent
	return f
end
local function text(parent: Instance, s: string, size: number, colour: Color3?, at: Vector2?, dim: Vector2?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.Font, l.TextSize, l.Text = 1, FONT, size, s
	l.TextColor3, l.TextWrapped, l.RichText = colour or N.text, true, true
	l.Position = UDim2.fromOffset((at or Vector2.zero).X, (at or Vector2.zero).Y)
	l.Size = if dim then UDim2.fromOffset(dim.X, dim.Y) else UDim2.fromScale(1, 1)
	l.ZIndex = (parent :: any).ZIndex or 1
	l.Parent = parent
	return l
end
local function button(parent: Instance, s: string, onClick: () -> (), kind: string?, size: Vector2?): TextButton
	local sz = size or Vector2.new(180, 44)
	local b = Style.button(parent, s, onClick, kind or "primary", UDim2.fromOffset(sz.X, sz.Y))
	b.ZIndex, b.TextWrapped = 5, true
	return b
end
local function row(parent: Instance, at: Vector2, size: Vector2): Frame
	local f = box(parent, at, size, nil, 4)
	local l = Style.list(f, 12, true)
	l.HorizontalAlignment, l.VerticalAlignment = Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center
	return f
end

local top = box(board, Vector2.new(0, 0), Vector2.new(BOARD.X, 40))
local titleL = text(top, "", 22, N.gold, Vector2.new(8, 0), Vector2.new(640, 40))
titleL.TextXAlignment = Enum.TextXAlignment.Left
local infoL = text(top, "", 18, N.muted, Vector2.new(660, 0), Vector2.new(430, 40))
infoL.TextXAlignment = Enum.TextXAlignment.Right
local foeRow = box(board, Vector2.new(0, 46), Vector2.new(BOARD.X, 112))
local sayL = text(board, "", 18, N.text, Vector2.new(0, 162), Vector2.new(BOARD.X, 28))
local stage = box(board, Vector2.new(40, 194), Vector2.new(BOARD.X - 80, 312), N.key, 3)
Style.round(stage, 18)
Style.stroke(stage, N.edge, 2)
local reelGroup = box(stage, Vector2.zero, Vector2.new(BOARD.X - 80, 312), nil, 3)
local panelGroup = box(stage, Vector2.zero, Vector2.new(BOARD.X - 80, 312), nil, 3)
local qteLayer = box(board, Vector2.new(0, 160), Vector2.new(BOARD.X, 320), nil, 20) -- (its hint sits under it, above the team)
local teamRow = box(board, Vector2.new(0, 514), Vector2.new(BOARD.X, 120))
local hintL = text(board, "", 15, N.muted, Vector2.new(0, 642), Vector2.new(BOARD.X, 24))

-- the presses' keys: RumbleQte draws, this judges (a press counts the moment its key or finger goes down)
local queue: { { k: string, t: number } } = {}
local holding = false
local function push(k: string)
	if k ~= "release" or holding then
		table.insert(queue, { k = k, t = os.clock() })
	end
end
local qte = RumbleQte.new(qteLayer, push)
qte.compact(true)
qte.root.Visible = false

-- the run's state --------------------------------------------------------------------------------------------
local run: any = nil -- the WheelDuelRules run
local loopThread: thread? = nil -- the coroutine playing the run; any other one stops at its next guard
local views: { [string]: any } = {} -- "me1".., "foe1"..
local acting: { any }? = nil -- { "me" | "foe", index }
local picking: { side: string, list: { number }, at: number }? = nil

local function guard()
	if coroutine.running() ~= loopThread then
		error(CLOSED, 0)
	end
end
local function pause(s: number)
	task.wait(s)
	guard()
end
local function say(s: string)
	sayL.Text = s
end
local function float(id: string, s: string, colour: Color3)
	local v = views[id]
	if v == nil then
		return
	end
	local l = text(v.card, s, 24, colour, Vector2.new(0, 8), Vector2.new(v.card.Size.X.Offset, 30))
	l.ZIndex, l.TextStrokeTransparency = 30, 0
	TweenService:Create(
		l,
		TweenInfo.new(1),
		{ Position = UDim2.fromOffset(0, -30), TextTransparency = 1, TextStrokeTransparency = 1 }
	):Play()
	task.delay(1.05, function()
		l:Destroy()
	end)
end

-- the two reels in the middle ----------------------------------------------------------------------------------
type Reel = { ids: { string }, move: boolean, strip: Frame, pos: number, mot: any?, gradeL: TextLabel }
local reels: { [string]: Reel } = {}
local whoL = text(reelGroup, "", 22, WHITE, Vector2.new(18, 6), Vector2.new(560, 32))
whoL.TextXAlignment = Enum.TextXAlignment.Left
local ampL = text(reelGroup, "", 22, N.gold, Vector2.new(440, 6), Vector2.new(560, 32))
ampL.TextXAlignment = Enum.TextXAlignment.Right
local descL = text(reelGroup, "", 15, N.muted, Vector2.new(18, 282), Vector2.new(984, 26))
for k, slot in { "top", "bot" } do
	local y = 42 + (k - 1) * 120
	local label = text(
		reelGroup,
		if slot == "top" then "MOVE" else "EFFECT",
		16,
		N.muted,
		Vector2.new(14, y),
		Vector2.new(110, CH + 8)
	)
	label.TextXAlignment = Enum.TextXAlignment.Left
	local win = Instance.new("TextButton")
	win.Position, win.Size, win.Text, win.AutoButtonColor =
		UDim2.fromOffset(120, y), UDim2.fromOffset(WIN_W, CH + 8), "", false
	win.BackgroundColor3, win.BorderSizePixel, win.ClipsDescendants, win.ZIndex = Color3.fromRGB(27, 18, 11), 0, true, 3
	win.Parent = reelGroup
	Style.round(win, 12)
	Style.stroke(win, N.edge, 2)
	local strip = box(win, Vector2.new(0, 4), Vector2.new(STEP, CH), nil, 4)
	for side = 0, 1 do -- the edges fade into the dark
		local fade = box(win, Vector2.new(side * (WIN_W - 90), 0), Vector2.new(90, CH + 8), Color3.fromRGB(10, 5, 0), 7)
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new(if side == 0 then 0.1 else 1, if side == 0 then 1 else 0.1)
		g.Parent = fade
	end
	local mark = box(win, Vector2.new((WIN_W - CW) / 2 - 4, 0), Vector2.new(CW + 8, CH + 8), nil, 8)
	Style.round(mark, 12)
	Style.stroke(mark, N.gold, 4)
	win.MouseButton1Down:Connect(function()
		push("press")
	end)
	local gradeL = text(reelGroup, "", 20, WHITE, Vector2.new(14, y + 70), Vector2.new(104, 26))
	gradeL.TextXAlignment = Enum.TextXAlignment.Left
	reels[slot] = { ids = {}, move = slot == "top", strip = strip, pos = 0, mot = nil, gradeL = gradeL }
end
local function setPos(slot: string, p: number)
	local r = reels[slot]
	r.pos = p
	local n = #r.ids
	if n > 0 then
		r.strip.Position = UDim2.fromOffset(WIN_W / 2 - (n + p % n + 0.5) * STEP, 4)
	end
end
local function face(parent: Instance, x: number, id: string, isMove: boolean)
	local m = if isMove then W.MOVES[id] else nil
	local c = if isMove then nil else W.CARDS[id]
	local colour = if m then CLASS_COLOUR[m.cls] else CAT_COLOUR[(c :: any).cat]
	local f = box(parent, Vector2.new(x, 0), Vector2.new(CW, CH), colour, 4)
	Style.round(f, 10)
	Style.stroke(f, INK, 2)
	text(
		f,
		if m then (W.PRESS_NAME :: any)[m.press] or "" else (c :: any).cat,
		10,
		INK,
		Vector2.new(0, 4),
		Vector2.new(CW, 12)
	).ZIndex =
		5
	text(f, if m then m.icon else (c :: any).icon, 30, INK, Vector2.new(0, 16), Vector2.new(CW, 40)).ZIndex = 5
	local name =
		text(f, if m then m.name else (c :: any).name, 12, WHITE, Vector2.new(3, CH - 38), Vector2.new(CW - 6, 34))
	name.ZIndex, name.BackgroundTransparency, name.BackgroundColor3 = 6, 0.2, INK
	Style.round(name, 6)
end
local function fill(slot: string, ids: { string })
	local r = reels[slot]
	r.ids, r.mot, r.gradeL.Text = ids, nil, ""
	r.strip:ClearAllChildren()
	local n = #ids
	r.strip.Size = UDim2.fromOffset(3 * n * STEP, CH)
	for copy = 0, 2 do
		for k, id in ids do
			face(r.strip, (copy * n + k - 1) * STEP + (STEP - CW) / 2, id, r.move)
		end
	end
	setPos(slot, rng:NextInteger(0, n - 1))
end
-- A reel runs at its fight's speed (the effect reel the other way, faster), surging and slowing in later fights.
local function speedOf(slot: string): number
	local f = math.max(1, run and run.fight or 1)
	local w = 1 + W.WOBBLE[f] * math.sin(os.clock() * 2.3 + (if slot == "top" then 0 else 2.1))
	return W.SPIN[f] * (if slot == "top" then 1 else -W.BOT_SPIN) * math.max(0.45, w)
end
local function spin(slot: string)
	reels[slot].mot, reels[slot].gradeL.Text = { spin = true }, ""
end
local function settle(slot: string, to: number, seconds: number, snap: boolean)
	local r = reels[slot]
	r.mot = { spin = false, t0 = os.clock(), from = r.pos, to = to, seconds = seconds, snap = snap }
end
-- The player stops a reel: it snaps to the card under the gold frame (the first prototype's stop), and the stop is
-- graded by how centred that card was. Returns the card and the grade.
local function stopReel(slot: string): (number, string)
	local r = reels[slot]
	local to = math.floor(r.pos + 0.5)
	local grade = W.stopGrade(math.abs(r.pos - to))
	settle(slot, to, 0.14, true)
	local look = ({
		perfect = { "PERFECT!", N.good },
		great = { "GREAT", N.gold },
		loose = { if run and run.focus > 0 then "FOCUS LOST" else "LOOSE", N.bad },
	})[grade]
	r.gradeL.Text, r.gradeL.TextColor3, r.gradeL.TextSize = look[1], look[2], 26
	TweenService:Create(r.gradeL, TweenInfo.new(0.3, Enum.EasingStyle.Back), { TextSize = 20 }):Play()
	return to % #r.ids + 1, grade
end
-- A foe's reel coasts on to card `idx`, which the rules picked.
local function stopAt(slot: string, idx: number)
	local r = reels[slot]
	local n = #r.ids
	local dir = if slot == "top" then 1 else -1
	local to = if dir > 0 then math.ceil(r.pos + 1) else math.floor(r.pos - 1)
	while to % n ~= idx - 1 do
		to += dir
	end
	settle(slot, to, 0.45, false)
end
RunService.RenderStepped:Connect(function(dt: number)
	for slot, r in reels do
		local m = r.mot
		if m and m.spin then
			setPos(slot, r.pos + speedOf(slot) * dt)
		elseif m then
			local t = math.min(1, (os.clock() - m.t0) / m.seconds)
			local e = if m.snap
				then 1 + 2.70158 * (t - 1) ^ 3 + 1.70158 * (t - 1) ^ 2 -- (overshoots, then settles: the snap)
				else 1 - (1 - t) ^ 2
			setPos(slot, m.from + (m.to - m.from) * e)
			if t >= 1 then
				r.mot = nil
			end
		end
	end
end)

local function onKey(k: string)
	push(k)
end
local stopB = button(reelGroup, "STOP (Space)", function()
	onKey("press")
end, "primary", Vector2.new(196, 56))
local goB = button(reelGroup, "GO (Space)", function()
	onKey("press")
end, "primary", Vector2.new(196, 56))
local redrawTopB = button(reelGroup, "↻ Redraw move (R)", function()
	onKey("redrawTop")
end, "ghost", Vector2.new(196, 44))
local redrawBotB = button(reelGroup, "↻ Redraw card (C)", function()
	onKey("redrawBot")
end, "ghost", Vector2.new(196, 44))
stopB.Position, goB.Position = UDim2.fromOffset(808, 128), UDim2.fromOffset(808, 128)
redrawTopB.Position, redrawBotB.Position = UDim2.fromOffset(808, 66), UDim2.fromOffset(808, 196)
local function buttons(mode: string)
	stopB.Visible = mode == "spin"
	goB.Visible = mode == "landed"
	redrawTopB.Visible = mode == "landed" and run ~= nil and run.redraws > 0
	redrawBotB.Visible = redrawTopB.Visible
	hintL.Text = if mode == "spin"
		then "Space or a tap stops a reel on the card in the gold frame: centre it for a Perfect"
		elseif mode == "landed" then (if run and run.redraws > 0
			then "Space: go  ·  R or C: the round's one redraw"
			else "Space: go")
		else ""
end

-- the fighters ---------------------------------------------------------------------------------------------------
local function healthBar(parent: Instance, at: Vector2, w: number, colour: Color3): Frame
	local track = box(parent, at, Vector2.new(w, 10), Color3.fromRGB(12, 8, 22), 2)
	Style.round(track, 5)
	local bar = box(track, Vector2.zero, Vector2.new(w, 10), colour, 3)
	Style.round(bar, 5)
	return bar
end
local function fighterCard(parent: Frame, key: string, x: number, w: number, colour: Color3): any
	local card = Instance.new("TextButton")
	card.Position, card.Size, card.Text, card.AutoButtonColor =
		UDim2.fromOffset(x, 0), UDim2.fromOffset(w, 108), "", false
	card.BackgroundColor3, card.BorderSizePixel, card.ZIndex = Color3.fromRGB(36, 30, 26), 0, 2
	card.Parent = parent
	Style.round(card, 14)
	local edge = Style.stroke(card, colour, 2)
	card.MouseButton1Down:Connect(function()
		push(key)
	end)
	return { card = card, edge = edge, colour = colour, w = w - 80 }
end
local function build()
	foeRow:ClearAllChildren()
	teamRow:ClearAllChildren()
	views = {}
	local nf = #run.foe
	local fw = math.min(250, (BOARD.X - 20) / nf - 10)
	for j, F in run.foe do
		local x = (BOARD.X - nf * (fw + 10) + 10) / 2 + (j - 1) * (fw + 10)
		local v = fighterCard(foeRow, `foe{j}`, x, fw, CLASS_COLOUR.ENEMY)
		Portrait.new(v.card, F.model, { size = UDim2.fromOffset(56, 56) }).Position = UDim2.fromOffset(8, 8)
		local nm = text(v.card, `{j}. {F.name}`, 17, WHITE, Vector2.new(70, 6), Vector2.new(fw - 76, 22))
		nm.TextXAlignment = Enum.TextXAlignment.Left
		v.fill = healthBar(v.card, Vector2.new(70, 34), fw - 80, Color3.fromRGB(240, 138, 69))
		v.hp = text(v.card, "", 13, N.muted, Vector2.new(70, 46), Vector2.new(fw - 80, 16))
		v.hp.TextXAlignment = Enum.TextXAlignment.Left
		v.chips = text(v.card, "", 13, N.text, Vector2.new(8, 70), Vector2.new(fw - 16, 32))
		v.chips.TextXAlignment = Enum.TextXAlignment.Left
		views[`foe{j}`] = v
	end
	local nm = #run.me
	local mw = math.min(250, (BOARD.X - 20) / nm - 10)
	for i, u in run.me do
		local x = (BOARD.X - nm * (mw + 10) + 10) / 2 + (i - 1) * (mw + 10)
		local v = fighterCard(teamRow, `me{i}`, x, mw, CLASS_COLOUR[u.cls])
		v.card.BackgroundColor3 = Color3.fromRGB(28, 58, 41)
		Portrait.new(v.card, StationRules.assetOf(u.s, u.v), { size = UDim2.fromOffset(56, 56) }).Position =
			UDim2.fromOffset(8, 8)
		local n = text(v.card, `{i}. {u.name}`, 17, WHITE, Vector2.new(70, 6), Vector2.new(mw - 76, 22))
		n.TextXAlignment = Enum.TextXAlignment.Left
		v.fill = healthBar(v.card, Vector2.new(70, 34), mw - 80, CLASS_COLOUR[u.cls])
		v.hp = text(v.card, "", 13, N.muted, Vector2.new(70, 46), Vector2.new(mw - 80, 16))
		v.hp.TextXAlignment = Enum.TextXAlignment.Left
		v.chips = text(v.card, "", 13, N.gold, Vector2.new(8, 70), Vector2.new(mw - 16, 32))
		v.chips.TextXAlignment = Enum.TextXAlignment.Left
		views[`me{i}`] = v
	end
end
local function pct(x: number): string
	return `{math.floor(x * 100 + 0.5)}%`
end
local function paint()
	if run == nil then
		return
	end
	local f = W.FIGHTS[run.fight]
	titleL.Text = if f
		then `WHEEL DUEL · FIGHT {run.fight}/{#W.FIGHTS}: {f.name}{if run.round > 0
			then ` · Round {run.round}`
			else ""}`
		else "WHEEL DUEL"
	infoL.Text = if f
		then `Focus {string.rep("★", run.focus)}{string.rep("☆", W.K.FOCUS_MAX - run.focus)}    Chain +{pct(
			run.chain
		)}    Redraw {run.redraws}`
		else ""
	for _, side in { "foe", "me" } do
		for i, u in (if side == "foe" then run.foe else run.me) do
			local v = views[`{side}{i}`]
			if v == nil then
				continue
			end
			v.fill.Size = UDim2.fromOffset(v.w * math.max(0, u.hp / u.maxHp), 10)
			v.hp.Text = if u.down then "Down" else `{u.hp}/{u.maxHp}`
			v.card.BackgroundTransparency = if u.down then 0.6 else 0
			local st, out = u.st, {}
			if side == "foe" then
				if u.boss then
					table.insert(out, "Boss")
				end
				if st.mark then
					table.insert(out, `🎯 Marked +{pct(st.mark.bonus)}`)
				end
				if st.sap then
					table.insert(out, `☁️ Sapped −{pct(st.sap.pct)}`)
				end
			else
				table.insert(out, u.cls)
				if st.brace then
					table.insert(out, `🛡️ −{pct(st.brace)}`)
				end
				if (st.shield or 0) > 0 then
					table.insert(out, `🔰 {st.shield}`)
				end
				if (st.taunt or 0) > 0 then
					table.insert(out, `💢 Taunt {st.taunt}`)
				end
				if st.ram then
					table.insert(out, "↔️ Ram")
				end
			end
			if st.bleed then
				table.insert(out, "🩸 Bleeding")
			end
			v.chips.Text = table.concat(out, " · ")
			local on = acting and acting[1] == side and acting[2] == i
			local can = picking and picking.side == side and table.find(picking.list, i) ~= nil
			local cursor = can and picking and picking.list[picking.at] == i
			v.edge.Color = if cursor then WHITE elseif can or on then N.gold else v.colour
			v.edge.Thickness = if cursor or on then 4 elseif can then 3 else 2
		end
	end
end

-- what happened, one event at a time
local function show(events: { any })
	for _, e in events do
		guard()
		local id = `{e.side}{e.unit}`
		if e.t == "dmg" then
			local blocked = if (e.blocked or 0) > 0 then ` ({e.blocked} blocked)` else ""
			float(id, `{if e.big then "💥" else ""}−{e.amount}{blocked}`, if e.side == "foe" then WHITE else N.bad)
			if e.ko then
				task.delay(0.35, float, id, "DOWN", N.bad)
			end
		elseif e.t == "heal" then
			float(id, `+{e.amount}`, N.good)
		else
			float(id, e.text, TONE[e.tone or ""] or WHITE)
		end
		paint()
		pause(if e.t == "dmg" then 0.3 else 0.2)
	end
	paint()
end

-- the presses -------------------------------------------------------------------------------------------------
local function take(): { k: string, t: number }?
	return table.remove(queue, 1)
end
local function waitKey(accept: { string }, limit: number?): string?
	queue = {}
	local t0 = os.clock()
	while true do
		guard()
		local e = take()
		while e do
			if table.find(accept, e.k) then
				return e.k
			end
			e = take()
		end
		if limit and os.clock() - t0 > limit then
			return nil
		end
		task.wait()
	end
end
-- the widget's gold band is RumbleRules' Good window times `wide`: this sets it to the spec's window
local function wideOf(spec: WheelDuelRules.Spec): number
	return spec.window * 1000 / RumbleRules.WINDOW.good
end
-- A ring (or the needle's fire bar): pressed within `window` of `mark` seconds in.
local function timed(spec: WheelDuelRules.Spec, foe: boolean): boolean
	local draw = if spec.type == "ring"
		then qte.ring({ wide = wideOf(spec), mark = spec.mark, foe = foe, block = foe })
		else qte.stop({ wide = wideOf(spec), mark = spec.mark })
	qte.hint(
		if spec.type == "ring"
			then "Press (Space) as the ring hits the gold"
			else "Press (Space) as the fire reaches the gold"
	)
	queue = {}
	local t0 = os.clock()
	while true do
		guard()
		local e = take()
		while e do
			if e.k == "press" then
				return math.abs(e.t - t0 - spec.mark) <= spec.window
			end
			e = take()
		end
		local s = os.clock() - t0
		if s > math.max(spec.limit, spec.mark + spec.window + 0.05) then
			return false
		end
		draw(s / spec.mark)
		task.wait()
	end
end
-- Hold: the fire runs while the key is down; let go in the gold.
local function hold(spec: WheelDuelRules.Spec): boolean
	local draw = qte.stop({ wide = wideOf(spec), mark = spec.mark, hold = true })
	qte.hint("Hold (Space), and let go as the fire reaches the gold")
	queue = {}
	local wait0, t0 = os.clock(), nil :: number?
	holding = true
	while true do
		guard()
		local e = take()
		while e do
			if e.k == "press" and t0 == nil then
				t0 = e.t
			elseif e.k == "release" and t0 then
				holding = false
				return math.abs(e.t - t0 - spec.mark) <= spec.window
			end
			e = take()
		end
		if t0 == nil then
			if os.clock() - wait0 > 3 then
				holding = false
				return false
			end
			draw(0)
		else
			local s = os.clock() - t0
			if s > spec.mark + spec.window + 0.05 then
				holding = false
				return false
			end
			draw(s / spec.mark)
		end
		task.wait()
	end
end
-- Arrows: each direction within its time; a wrong one misses that arrow.
local function arrows(specs: { WheelDuelRules.Spec }): number
	local keys = {}
	for i, sp in specs do
		keys[i] = sp.dir :: string
	end
	local c = qte.combo(keys)
	qte.hint(`Press the {#keys} arrows in order`)
	queue = {}
	local hits = 0
	for i, sp in specs do
		local t0, done = os.clock(), false
		while not done do
			guard()
			local e = take()
			while e and not done do
				if e.k == sp.dir then
					hits += 1
					c.hit(i)
					done = true
				elseif table.find(RumbleRules.KEYS, e.k) then
					c.wrong(i)
					done = true
				else
					e = take()
				end
			end
			if not done then
				local s = os.clock() - t0
				if s > sp.limit then
					c.wrong(i)
					done = true
				else
					c.draw(s / sp.limit * RumbleRules.COMBO_SECONDS.good)
					task.wait()
				end
			end
		end
	end
	return hits
end
-- Plays a move's (or a parry's) presses. Returns how many landed.
local function play(specs: { WheelDuelRules.Spec }, title: string, foe: boolean): number
	stage.Visible, qte.root.Visible = false, true
	hintL.Text, sayL.Text = "", ""
	local hits = 0
	if specs[1].type == "arrow" then
		qte.title(title)
		hits = arrows(specs)
	else
		for i, sp in specs do
			qte.title(if #specs > 1 then `{title}  {i}/{#specs}` else title)
			local ok = if sp.type == "hold" then hold(sp) else timed(sp, foe)
			hits += if ok then 1 else 0
			qte.words(if ok then "HIT!" else "MISS", if ok then N.good else N.bad, 0.3)
			pause(0.35)
		end
	end
	qte.clear()
	qte.grade(W.gradeOf(hits, #specs))
	pause(0.6)
	qte.clear()
	qte.root.Visible, stage.Visible = false, true
	return hits
end

-- the panels in the middle -------------------------------------------------------------------------------------
local function panel(): Frame
	panelGroup:ClearAllChildren()
	reelGroup.Visible, panelGroup.Visible = false, true
	hintL.Text = ""
	return panelGroup
end
local function heading(p: Frame, s: string, colour: Color3)
	text(p, s, 30, colour, Vector2.new(0, 14), Vector2.new(p.Size.X.Offset, 40)).ZIndex = 4
end
local function blurb(p: Frame, s: string, y: number)
	text(p, s, 16, N.muted, Vector2.new(50, y), Vector2.new(p.Size.X.Offset - 100, 70)).ZIndex = 4
end

local context = Instance.new("InputContext") -- the keys, bound below
local open: (go: boolean?) -> ()
local function close()
	loopThread, run, acting, picking = nil, nil, nil, nil
	gui.Enabled, context.Enabled = false, false
	holding, queue = false, {}
	reels.top.mot, reels.bot.mot = nil, nil
	ContextActionService:UnbindAction(ARROWS)
	qte.clear()
	qte.root.Visible, stage.Visible = false, true
end

-- A target from `list` (of "foe" or "ally"): tap one, press its number, or move with ◀ ▶ and press Space.
local function chooseTarget(side: string, list: { number }): number
	if #list == 1 then
		return list[1]
	end
	local key = if side == "foe" then "foe" else "me"
	picking = { side = key, list = list, at = 1 }
	local accept = { "press", "left", "right" }
	for _, i in list do
		table.insert(accept, `{key}{i}`)
		table.insert(accept, `n{i}`)
	end
	say(
		`Pick a target: tap {if side == "foe" then "an enemy" else "an animal"}, press its number, or ◀ ▶ and Space.`
	)
	hintL.Text = "1-5: target  ·  ◀ ▶: move  ·  Space: pick"
	paint()
	while true do
		local k = waitKey(accept) :: string
		local p = picking :: any
		if k == "press" then
			picking = nil
			return p.list[p.at]
		elseif k == "left" or k == "right" then
			p.at = (p.at - 1 + (if k == "left" then -1 else 1)) % #list + 1
			paint()
		else
			picking = nil
			return tonumber(string.match(k, "%d+")) :: number
		end
	end
end

local function landed(amp: any?)
	local b = run.beat
	descL.Text = `{b.move.icon} {b.move.name}: {b.move.about}     {b.card.icon} {b.card.name}: {b.card.about}`
	ampL.Text = if amp then `{amp.K}x AMPLIFIED! {amp.name}!` else ""
	local u, pay = run.me[b.a], W.stopPay(run)
	whoL.Text = `{u.name}'s turn · {u.cls}{if pay > 1
		then `   <font color="#{N.good:ToHex()}">stops +{pct(pay - 1)}</font>`
		else ""}`
	if amp then
		ampL.TextSize = 30
		TweenService:Create(ampL, TweenInfo.new(0.4, Enum.EasingStyle.Back), { TextSize = 22 }):Play()
	end
end

-- An animal's turn.
local function myBeat(i: number)
	local u = run.me[i]
	W.beginBeat(run, i)
	acting = { "me", i }
	reelGroup.Visible, panelGroup.Visible = true, false
	fill("top", u.top)
	fill("bot", u.bot)
	whoL.Text = `{u.name}'s turn · {u.cls}`
	whoL.TextColor3 = CLASS_COLOUR[u.cls]
	descL.Text, ampL.Text = "", ""
	paint()
	buttons("spin")
	spin("top")
	spin("bot")
	say(`{u.name}: stop each reel with the card you want in the gold frame.`)
	waitKey({ "press" }, DEAD)
	local topAt, g = stopReel("top")
	W.stopped(run, "top", g)
	paint()
	waitKey({ "press" }, DEAD)
	local botAt, g2 = stopReel("bot")
	W.stopped(run, "bot", g2)
	buttons("none")
	pause(0.5)
	landed(W.land(run, topAt, botAt))
	while true do
		buttons("landed")
		paint()
		say(
			`{u.name}: {run.beat.move.name} with {run.beat.card.name}. Space to go{if run.redraws > 0
				then ", or redraw a reel"
				else ""}.`
		)
		local k = waitKey({ "press", "redrawTop", "redrawBot" })
		if k == "press" then
			break
		end
		if W.redraw(run) then
			local slot = if k == "redrawTop" then "top" else "bot"
			buttons("spin")
			paint()
			spin(slot)
			waitKey({ "press" }, DEAD)
			local at, g3 = stopReel(slot)
			W.stopped(run, slot, g3)
			buttons("none")
			pause(0.5)
			if slot == "top" then
				topAt = at
			else
				botAt = at
			end
			landed(W.land(run, topAt, botAt))
		end
	end
	buttons("none")
	local b = run.beat
	if b.move.id == "skull" then
		W.whiff(run)
		say(`{u.name}: WHIFF! The chain breaks.`)
		float(`me{i}`, "WHIFF", N.bad)
		paint()
		pause(0.9)
		return
	end
	local side, list = W.targets(run)
	local target = if side == "none" then nil else chooseTarget(side, list)
	paint()
	local amp = W.ampOf(b.move, b.card)
	local specs = W.specs(run)
	local hits = play(specs, `{string.upper(u.name)} · {if amp then amp.name else b.move.name}`, false)
	local grade, ev, info = W.resolve(run, hits, #specs, target)
	say(
		`{u.name}: {b.move.name} · {string.upper(grade)}{if info.net then " (Safety Net)" else ""}{if info.fizzled
			then " · the Clutch fizzles"
			else ""}{if grade == "miss" then " · the chain breaks" else ""}`
	)
	show(ev)
	pause(0.3)
end

-- A foe's turn: its reels land where the rules say, then the parry.
local function foeBeat(j: number)
	local F = run.foe[j]
	acting = { "foe", j }
	reelGroup.Visible, panelGroup.Visible = true, false
	fill("top", F.top)
	fill("bot", F.bot)
	whoL.Text, whoL.TextColor3 = `{F.name}'s turn`, CLASS_COLOUR.ENEMY
	descL.Text, ampL.Text = "", ""
	buttons("none")
	paint()
	local b = W.enemyLand(run, j)
	spin("top")
	spin("bot")
	pause(0.4)
	stopAt("top", b.top)
	pause(0.35)
	stopAt("bot", b.bot)
	pause(0.6)
	descL.Text = `{b.move.icon} {b.move.name}: {b.move.about}     {b.card.icon} {b.card.name}: {b.card.about}`
	ampL.Text = if b.amp then `{b.amp.K}x AMPLIFIED! {b.amp.name}!` else ""
	if b.skip then
		say(`{F.name} whiffs.`)
		float(`foe{j}`, "WHIFF", N.muted)
		pause(0.8)
		return
	end
	local who = if #b.targets > 1 then "everyone" else run.me[b.primary].name
	say(`{F.name}: {if b.amp then b.amp.name else b.move.name} at {who}. Parry!`)
	pause(0.8)
	local specs = W.parrySpecs(run)
	local hits = play(specs, `{string.upper(F.name)} · PARRY!`, true)
	local grade, ev = W.enemyResolve(run, hits, #specs)
	say(`Parry: {string.upper(grade)}{if grade ~= "miss" then ` (−{pct(W.PARRY[grade])} damage)` else ""}.`)
	show(ev)
	pause(0.3)
end

local function fight(n: number): string?
	W.startFight(run, n)
	build()
	acting = nil
	paint()
	local p = panel()
	heading(p, `FIGHT {n}: {W.FIGHTS[n].name}`, N.gold)
	blurb(p, `{#run.foe} of the Legion stand in the way.`, 70)
	pause(1.4)
	while true do
		show(W.startRound(run))
		if W.over(run) then
			break
		end
		say(`Round {run.round}.`)
		for i, u in run.me do
			if not u.down and not W.over(run) then
				myBeat(i)
			end
		end
		if W.over(run) then
			break
		end
		acting = nil
		show(W.enemyPhase(run))
		for j, F in run.foe do
			if not F.down and not W.over(run) then
				foeBeat(j)
			end
		end
		W.endRound(run)
		acting = nil
		paint()
		if W.over(run) then
			break
		end
	end
	acting = nil
	paint()
	return W.over(run)
end

local function rewards()
	local opts = W.picks(run)
	local p = panel()
	heading(p, "FIGHT WON · CHOOSE A REWARD", N.gold)
	blurb(p, "The team heals 40% and the fallen return at 30% either way.", 56)
	local r = row(p, Vector2.new(0, 110), Vector2.new(p.Size.X.Offset, 110))
	local accept = { "press" }
	for k, o in opts do
		local word = if o.type == "widen" then "WIDEN SLICE" elseif o.type == "add" then "ADD CARD" else "SWAP A SKULL"
		button(r, `{k}. {word}\n{o.text}`, function()
			push(`pick{k}`)
		end, "ghost", Vector2.new(300, 100))
		table.insert(accept, `pick{k}`)
		table.insert(accept, `n{k}`)
	end
	if #opts == 0 then
		button(r, "Continue", function()
			push("press")
		end, "primary", Vector2.new(200, 50))
	end
	hintL.Text = if #opts > 0 then "1-3: choose" else "Space: continue"
	say("Pick one upgrade for the next fight.")
	local k = waitKey(accept) :: string
	local idx = tonumber(string.match(k, "%d+"))
	W.applyPick(run, if idx then opts[idx] else nil)
	paint()
end

local function finish(won: boolean, reached: number)
	local p = panel()
	heading(p, if won then "VICTORY!" else "DEFEAT", if won then N.gold else N.bad)
	local st = run.stats
	text(
		p,
		`Fights won {if won then #W.FIGHTS else reached - 1}/{#W.FIGHTS} · {st.perfects} Perfects · {st.amps} amplified moves`,
		18,
		N.text,
		Vector2.new(0, 64),
		Vector2.new(p.Size.X.Offset, 26)
	).ZIndex =
		4
	blurb(p, "A test: nothing is paid or saved.", 96)
	local r = row(p, Vector2.new(0, 190), Vector2.new(p.Size.X.Offset, 60))
	button(r, "Run again", function()
		open(true)
	end, "primary", Vector2.new(200, 50))
	button(r, "Leave", close, "ghost", Vector2.new(140, 50))
	say(if won then "The Captain falls. The run is won." else "Your team is down.")
end

local function loop()
	for n = 1, #W.FIGHTS do
		if fight(n) ~= "won" then
			return finish(false, n)
		end
		if n < #W.FIGHTS then
			rewards()
		end
	end
	finish(true, #W.FIGHTS)
end
local function start()
	task.spawn(function()
		loopThread = coroutine.running()
		local ok, err = xpcall(loop, function(e)
			return if e == CLOSED then e else debug.traceback(tostring(e))
		end)
		if not ok and err ~= CLOSED then
			warn(`Wheel Duel stopped: {err}`)
		end
	end)
end

-- keys: Space or Enter stops, goes and presses; R and C redraw; the numbers pick; the arrows (and WASD) the combo's
context.Name, context.Priority, context.Sink, context.Enabled = "WheelDuelKeys", 2600, true, false
local function action(name: string, keys: { Enum.KeyCode }, down: () -> (), up: (() -> ())?)
	local a = Instance.new("InputAction")
	a.Name = name
	for _, key in keys do
		local b = Instance.new("InputBinding")
		b.KeyCode, b.Parent = key, a
	end
	a.Pressed:Connect(down)
	if up then
		a.Released:Connect(up)
	end
	a.Parent = context
end
action("Go", { Enum.KeyCode.Space, Enum.KeyCode.Return, Enum.KeyCode.ButtonA }, function()
	push("press")
end, function()
	push("release")
end)
action("RedrawMove", { Enum.KeyCode.R, Enum.KeyCode.ButtonX }, function()
	push("redrawTop")
end)
action("RedrawCard", { Enum.KeyCode.C, Enum.KeyCode.ButtonY }, function()
	push("redrawBot")
end)
for k, key in { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five } do
	action(`Pick{k}`, { key }, function()
		push(`n{k}`)
	end)
end
for _, d in
	{
		{ "up", Enum.KeyCode.W, Enum.KeyCode.DPadUp },
		{ "down", Enum.KeyCode.S, Enum.KeyCode.DPadDown },
		{ "left", Enum.KeyCode.A, Enum.KeyCode.DPadLeft },
		{ "right", Enum.KeyCode.D, Enum.KeyCode.DPadRight },
	}
do
	action(`Key_{d[1]}`, { d[2], d[3] }, function()
		push(d[1] :: string)
	end)
end
-- The arrow keys: the default camera's ContextActionService binding ("RbxCameraKeypress") takes them before any
-- InputContext, so the duel binds them there too, above it, while it is open (bound in `open`, unbound in `close`).
local ARROW_KEY = {
	[Enum.KeyCode.Up] = "up",
	[Enum.KeyCode.Down] = "down",
	[Enum.KeyCode.Left] = "left",
	[Enum.KeyCode.Right] = "right",
} :: { [Enum.KeyCode]: string }
local function onArrow(_: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin and ARROW_KEY[input.KeyCode] then
		push(ARROW_KEY[input.KeyCode])
	end
	return Enum.ContextActionResult.Sink
end
context.Parent = ReplicatedStorage

-- the way in: the team from the save
local function fielded(): ({ any }, any?)
	local p = S.profile
	if p == nil then
		return {}, nil
	end
	local team = {}
	for _, id in p.team do
		local _, a = StationProgress.find(p, id)
		if a then
			table.insert(team, a)
		end
	end
	local titan = nil
	if p.titan then
		local _, a = StationProgress.find(p, p.titan)
		titan = a
	end
	return team, titan
end
open = function(go: boolean?)
	if S.fighting then -- (a battle's own keys outrank these)
		Style.toast(screen, "Leave the battle first.", 3, "bad")
		return
	end
	close()
	local team, titan = fielded()
	run = W.new(team, titan, math.random(1, 1e6))
	gui.Enabled, context.Enabled = true, true
	ContextActionService:BindActionAtPriority(
		ARROWS,
		onArrow,
		false,
		Enum.ContextActionPriority.High.Value + 1,
		Enum.KeyCode.Up,
		Enum.KeyCode.Down,
		Enum.KeyCode.Left,
		Enum.KeyCode.Right
	)
	refit()
	foeRow:ClearAllChildren()
	teamRow:ClearAllChildren()
	views = {}
	titleL.Text, infoL.Text, sayL.Text = "WHEEL DUEL", "", ""
	local p = panel()
	if run == nil then
		blurb(p, "Put animals in your team first (the Animals menu).", 70)
		button(
			row(p, Vector2.new(0, 170), Vector2.new(p.Size.X.Offset, 56)),
			"Leave",
			close,
			"ghost",
			Vector2.new(140, 50)
		)
		return
	end
	if go then
		start()
		return
	end
	heading(p, "WHEEL DUEL", N.gold)
	blurb(
		p,
		"A run of three fights against the Legion. On each animal's turn, stop its MOVE reel and its EFFECT reel, redraw one if you like (the team has one redraw a round), pick a target and play the presses. A 3x card amplifies the move into more presses for more targets or more power. Then parry the Legion's attacks. A test: nothing is paid or saved.",
		64
	)
	local r = row(p, Vector2.new(0, 190), Vector2.new(p.Size.X.Offset, 56))
	button(r, "Start the run", start, "primary", Vector2.new(220, 50))
	button(r, "Leave", close, "ghost", Vector2.new(140, 50))
	hintL.Text = `{#run.me} animal{if #run.me == 1 then "" else "s"}: their roles pick their reels`
end
App.wheelOpen = open

if App.adminTests then
	Style.button(App.adminTests, "Wheel Duel", function()
		App.show(nil)
		open()
	end, "primary", UDim2.new(1, 0, 0, 44)).LayoutOrder =
		-3
end
Players.LocalPlayer.CharacterRemoving:Connect(close)

return nil
