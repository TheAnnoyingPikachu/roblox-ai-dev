--!strict
-- Wheel Duel (decision 0198), the rudimentary first build: the player's team against a squad of the Legion, on a
-- screen of its own. Every fighter has two reels of cards running sideways under a gold frame, the top one its
-- attack and the bottom one its power card (WheelDuelRules). Stop them all in a row, nudge one, then play the
-- chain: one press per fighter, the power card's kind (drawn by RumbleQte, judged here), then the Legion's turn
-- and its power attack's parry. Admins open it from the admin menu's Tests tab. It runs on this client alone and
-- pays and saves nothing: the server judges no press of it yet, so it must not pay before it does.
-- One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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
local WHITE = Color3.new(1, 1, 1)
local FONT = Enum.Font.FredokaOne
local ROLE = {
	attack = { colour = Color3.fromRGB(255, 116, 97), name = "Attacker" },
	defense = { colour = Color3.fromRGB(104, 169, 255), name = "Defender" },
	utility = { colour = Color3.fromRGB(82, 219, 161), name = "Support" },
	titan = { colour = Color3.fromRGB(244, 184, 64), name = "Titan" },
} :: { [string]: { colour: Color3, name: string } }
local SYMBOL = {
	fury = ROLE.attack.colour,
	guard = ROLE.defense.colour,
	spirit = ROLE.utility.colour,
	storm = ROLE.titan.colour,
	wild = Color3.fromRGB(255, 157, 232),
} :: { [string]: Color3 }
local SLOT_NAME = { top = "attack", bot = "power" } :: { [string]: string }
local BOARD = Vector2.new(1100, 720) -- the screen is drawn at this size and scaled to fit
local CW, CH, REEL_W = 84, 74, 249 -- a card on a reel, and a reel's window
local SPIN, WOB, WOBW, DEAD = 3.1, 0.3, 2.3, 14 -- cards a second, its wobble, and when the reels stop themselves
local BOT_SPIN = 1.25 -- the power reels run this much faster, the other way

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
	local b = Style.button(
		parent,
		s,
		onClick,
		kind or "primary",
		UDim2.fromOffset((size or Vector2.new(180, 44)).X, (size or Vector2.new(180, 44)).Y)
	)
	b.ZIndex = 5
	return b
end
local function row(parent: Instance, at: Vector2, size: Vector2): Frame
	local f = box(parent, at, size, nil, 4)
	local l = Style.list(f, 10, true)
	l.HorizontalAlignment, l.VerticalAlignment = Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center
	return f
end

local top = box(board, Vector2.new(0, 0), Vector2.new(BOARD.X, 40))
local titleL = text(top, "", 22, N.gold, Vector2.new(8, 0), Vector2.new(520, 40))
titleL.TextXAlignment = Enum.TextXAlignment.Left
local infoL = text(top, "", 18, N.muted, Vector2.new(520, 0), Vector2.new(400, 40))
infoL.TextXAlignment = Enum.TextXAlignment.Right
local foeRow = box(board, Vector2.new(0, 46), Vector2.new(BOARD.X, 112))
local sayL = text(board, "", 18, N.text, Vector2.new(0, 162), Vector2.new(BOARD.X, 30))
local middle = box(board, Vector2.new(70, 196), Vector2.new(BOARD.X - 140, 236), N.key, 3)
Style.round(middle, 18)
Style.stroke(middle, N.edge, 2)
local qteLayer = box(board, Vector2.new(0, 150), Vector2.new(BOARD.X, 330), nil, 20)
local teamRow = box(board, Vector2.new(0, 440), Vector2.new(BOARD.X, 280))

-- the presses: RumbleQte draws, this judges (a press counts the moment its key or finger goes down)
local queue: { { k: string, t: number } } = {}
local holding = false
local function push(k: string)
	if k ~= "release" or holding then
		table.insert(queue, { k = k, t = os.clock() })
	end
end
local qte = RumbleQte.new(qteLayer, push)
qte.compact(true)

-- the duel's state -------------------------------------------------------------------------------------------
local D: any = nil -- the WheelDuelRules duel
local phase = "closed" -- "setup" | "spin" | "review" | "chain" | "foe" | "end" | "closed"
local squad = 1
local pos: { [string]: number } = {} -- where each reel is, in cards, by "<slot><fighter>"
local spinFrom: { [string]: { p0: number, phase: number, dir: number, mul: number } } = {}
local spinAt = 0
local reviewAt = 0
local chosen: { any }? = nil -- the reel picked for a nudge
local views: { [string]: any } = {} -- the drawn pieces: "me1".."me4", "foe1".., "reel<slot><u>"

local function say(s: string)
	sayL.Text = s
end
local function float(id: string, s: string, colour: Color3)
	local v = views[id]
	if v == nil then
		return
	end
	local l = text(v.card, s, 26, colour, Vector2.new(0, 10), Vector2.new(v.card.Size.X.Offset, 30))
	l.ZIndex, l.TextStrokeTransparency = 30, 0
	TweenService:Create(
		l,
		TweenInfo.new(0.9),
		{ Position = UDim2.fromOffset(0, -30), TextTransparency = 1, TextStrokeTransparency = 1 }
	):Play()
	task.delay(0.95, function()
		l:Destroy()
	end)
end

-- a fighter's column or a foe's card
local function healthBar(parent: Frame, at: Vector2, w: number, colour: Color3): Frame
	local track = box(parent, at, Vector2.new(w, 10), Color3.fromRGB(12, 8, 22), 2)
	Style.round(track, 5)
	local fill = box(track, Vector2.zero, Vector2.new(w, 10), colour, 3)
	Style.round(fill, 5)
	return fill
end
local function reelView(parent: Frame, u: number, slot: string, at: Vector2)
	local f = D.me[u]
	local win = Instance.new("TextButton")
	win.Position, win.Size, win.Text, win.AutoButtonColor =
		UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(REEL_W, CH + 8), "", false
	win.BackgroundColor3, win.BorderSizePixel, win.ClipsDescendants, win.ZIndex = Color3.fromRGB(27, 18, 11), 0, true, 3
	win.Parent = parent
	Style.round(win, 10)
	local edge = Style.stroke(win, ROLE[f.role].colour, 3)
	local strip = box(win, Vector2.new(0, 4), Vector2.new(CW * W.N * 3, CH), nil, 4)
	for copy = 0, 2 do
		for k, id in f[slot] do
			local c = W.CARD[id]
			local colour = if slot == "top"
				then ROLE[f.role].colour:Lerp(Color3.fromRGB(42, 29, 18), ({ 0.66, 0.46, 0.22, 0 })[c.stars])
				elseif c.sym then SYMBOL[c.sym]
				else Color3.fromRGB(70, 88, 77)
			local face = box(strip, Vector2.new((copy * W.N + k - 1) * CW + 3, 0), Vector2.new(CW - 6, CH), colour, 4)
			Style.round(face, 9)
			Style.stroke(face, Color3.fromRGB(13, 10, 6), 2)
			local big = text(
				face,
				if slot == "top" then `{c.stars}★` else c.icon,
				if slot == "top" then 26 else 30,
				Color3.fromRGB(20, 17, 10),
				Vector2.new(0, 4),
				Vector2.new(CW - 6, 44)
			)
			big.ZIndex = 5
			local name = text(face, c.name, 12, WHITE, Vector2.new(2, CH - 20), Vector2.new(CW - 10, 17))
			name.ZIndex, name.BackgroundTransparency, name.BackgroundColor3, name.TextTruncate =
				6, 0.2, Color3.fromRGB(13, 10, 6), Enum.TextTruncate.AtEnd
			Style.round(name, 5)
		end
	end
	for _, side in { 0, 1 } do -- the edges fade into the dark
		local fade =
			box(win, Vector2.new(side * (REEL_W - 56), 0), Vector2.new(56, CH + 8), Color3.fromRGB(10, 5, 0), 7)
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new(if side == 0 then 0.15 else 1, if side == 0 then 1 else 0.15)
		g.Parent = fade
	end
	local frameBox = box(win, Vector2.new((REEL_W - CW) / 2, 1), Vector2.new(CW, CH + 6), nil, 8)
	Style.round(frameBox, 10)
	local gold = Style.stroke(frameBox, N.gold, 3)
	local tag = text(parent, "", 14, N.text, Vector2.new(at.X, at.Y + CH + 9), Vector2.new(REEL_W, 20))
	views[`reel{slot}{u}`] = { win = win, strip = strip, gold = gold, edge = edge, tag = tag }
	win.MouseButton1Down:Connect(function()
		if phase == "spin" then
			(App :: any).wheelStop(u, slot)
		elseif phase == "review" and D.me[u].hp > 0 then
			chosen = if chosen and chosen[1] == u and chosen[2] == slot then nil else { u, slot }
			(App :: any).wheelReview()
		end
	end)
end
local function setPos(u: number, slot: string, p: number)
	pos[`{slot}{u}`] = p
	local v = views[`reel{slot}{u}`]
	if v then
		local m = p % W.N
		v.strip.Position = UDim2.fromOffset(REEL_W / 2 - (m + W.N) * CW, 4)
	end
end
local function build()
	for _, f in { foeRow, teamRow } do
		f:ClearAllChildren()
	end
	views = {}
	local nf = #D.foe
	local fw = math.min(250, (BOARD.X - 20) / nf - 10)
	for j, F in D.foe do
		local x = (BOARD.X - nf * (fw + 10) + 10) / 2 + (j - 1) * (fw + 10)
		local card = Instance.new("TextButton")
		card.Position, card.Size, card.Text, card.AutoButtonColor =
			UDim2.fromOffset(x, 0), UDim2.fromOffset(fw, 108), "", false
		card.BackgroundColor3, card.BorderSizePixel, card.ZIndex = Color3.fromRGB(42, 30, 22), 0, 2
		card.Parent = foeRow
		Style.round(card, 14)
		local edge = Style.stroke(card, ROLE[F.role].colour, 2)
		Portrait.new(card, F.model, { size = UDim2.fromOffset(56, 56) }).Position = UDim2.fromOffset(8, 8)
		local nm = text(card, F.name, 17, WHITE, Vector2.new(70, 6), Vector2.new(fw - 76, 22))
		nm.TextXAlignment = Enum.TextXAlignment.Left
		local rl = text(
			card,
			ROLE[F.role].name .. (if F.boss then " · boss" else ""),
			13,
			ROLE[F.role].colour,
			Vector2.new(70, 28),
			Vector2.new(fw - 76, 16)
		)
		rl.TextXAlignment = Enum.TextXAlignment.Left
		local fill = healthBar(card, Vector2.new(70, 48), fw - 80, Color3.fromRGB(240, 138, 69))
		local hp = text(card, "", 13, N.muted, Vector2.new(70, 60), Vector2.new(fw - 80, 16))
		hp.TextXAlignment = Enum.TextXAlignment.Left
		local chips = text(card, "", 13, N.text, Vector2.new(8, 78), Vector2.new(fw - 16, 24))
		chips.TextXAlignment = Enum.TextXAlignment.Left
		views[`foe{j}`] = { card = card, edge = edge, fill = fill, hp = hp, chips = chips, w = fw - 80 }
		card.MouseButton1Down:Connect(function()
			if (phase == "spin" or phase == "review") and F.hp > 0 then
				D.mark = j;
				(App :: any).wheelPaint()
				if phase == "review" then
					(App :: any).wheelReview()
				end
			end
		end)
	end
	local cw = REEL_W + 16
	for u, f in D.me do
		local x = (BOARD.X - #D.me * (cw + 8) + 8) / 2 + (u - 1) * (cw + 8)
		local card = box(teamRow, Vector2.new(x, 0), Vector2.new(cw, 276), Color3.fromRGB(28, 58, 41), 2)
		Style.round(card, 14)
		local edge = Style.stroke(card, ROLE[f.role].colour, 2)
		Portrait.new(card, StationRules.assetOf(f.s, f.v), { size = UDim2.fromOffset(44, 44) }).Position =
			UDim2.fromOffset(8, 6)
		local nm = text(card, f.name, 16, WHITE, Vector2.new(58, 4), Vector2.new(cw - 150, 20))
		nm.TextXAlignment = Enum.TextXAlignment.Left
		local rl = text(card, ROLE[f.role].name, 12, ROLE[f.role].colour, Vector2.new(58, 22), Vector2.new(90, 14))
		rl.TextXAlignment = Enum.TextXAlignment.Left
		local hp = text(card, "", 12, N.muted, Vector2.new(cw - 98, 6), Vector2.new(90, 14))
		hp.TextXAlignment = Enum.TextXAlignment.Right
		local fill = healthBar(card, Vector2.new(58, 38), cw - 66, ROLE[f.role].colour)
		local chips = text(card, "", 12, N.gold, Vector2.new(130, 22), Vector2.new(cw - 138, 14))
		chips.TextXAlignment = Enum.TextXAlignment.Right
		views[`me{u}`] = { card = card, edge = edge, fill = fill, hp = hp, chips = chips, w = cw - 66 }
		reelView(card, u, "top", Vector2.new(8, 54))
		reelView(card, u, "bot", Vector2.new(8, 54 + CH + 8 + 30))
		setPos(u, "top", 0.5)
		setPos(u, "bot", 0.5)
	end
end

-- what is on screen, from the duel
local function tagOf(u: number, slot: string): string
	local c = W.card(D, u, slot)
	if D.me[u].hp <= 0 then
		return "Down"
	elseif c == nil then
		return if phase == "spin" then "spinning" else `{SLOT_NAME[slot]} reel`
	elseif slot == "top" then
		return `{c.name} <font color="#{N.gold:ToHex()}">{string.rep("★", c.stars)}</font>`
	end
	return `{c.icon} {c.name} · <font color="#{N.muted:ToHex()}">{if c.press then W.PRESS_NAME[c.press] else "no press"}</font>`
end
local function paint()
	if D == nil then
		return
	end
	titleL.Text = `WHEEL DUEL · {W.SQUADS[squad].name}{if D.round > 0 then ` · Round {D.round}` else ""}`
	infoL.Text = `Chain ×{string.format("%.1f", 1 + W.K.LINK * D.links)}   Nudges {D.nudges}{if D.shield > 0
		then `   Shield {D.shield}`
		else ""}`
	local live = phase ~= "setup" and phase ~= "end"
	for j, F in D.foe do
		local v = views[`foe{j}`]
		v.fill.Size = UDim2.fromOffset(v.w * math.max(0, F.hp / F.maxHp), 10)
		v.hp.Text = if F.hp > 0 then `{F.hp}/{F.maxHp}` else "Down"
		v.card.BackgroundTransparency = if F.hp > 0 then 0 else 0.6
		v.edge.Color = if live and D.mark == j and F.hp > 0 then N.gold else ROLE[F.role].colour
		v.edge.Thickness = if live and D.mark == j and F.hp > 0 then 4 else 2
		local it, out = D.intent[j], {}
		if live and F.hp > 0 then
			if D.mark == j then
				table.insert(out, "🎯 Target")
			end
			if F.stun then
				table.insert(out, if F.boss then "Shaken" else "Stunned")
			elseif it then
				local who = D.me[W.aimOf(D, j)]
				table.insert(
					out,
					if it.kind == "heal"
						then "Heals"
						elseif it.kind == "power" then `<font color="#{N.bad:ToHex()}">⚠ Power → {if F.boss
							then "all"
							else who.name}</font>`
						else `Hits → {who.name}`
				)
			end
			for k, on in { Hexed = F.hex, Marked = F.mark, Bleeding = F.bleed ~= nil } do
				if on then
					table.insert(out, k)
				end
			end
		end
		v.chips.Text = table.concat(out, " · ")
	end
	for u, f in D.me do
		local v = views[`me{u}`]
		v.fill.Size = UDim2.fromOffset(v.w * math.max(0, f.hp / f.maxHp), 10)
		v.hp.Text = if f.hp > 0 then `{f.hp}/{f.maxHp}` else "Down"
		v.card.BackgroundTransparency = if f.hp > 0 then 0 else 0.6
		local out = {}
		if live and f.hp > 0 then
			local e = if f.role == "titan" then 1 else W.edge(f.role, D.foe[W.fixMark(D)].role)
			if e > 1 then
				table.insert(out, "▲ Strong")
			elseif e < 1 then
				table.insert(out, "▼ Weak")
			end
			if D.taunt == u then
				table.insert(out, "Taunting")
			end
			if D.counter == u then
				table.insert(out, "Counter")
			end
			if f.exposed then
				table.insert(out, "Exposed")
			end
		end
		v.chips.Text = table.concat(out, " · ")
		local next = if phase == "spin" then W.pending(D)[1] else nil
		for _, slot in { "top", "bot" } do
			local r = views[`reel{slot}{u}`]
			r.tag.Text = tagOf(u, slot)
			local hit = slot == "bot" and W.card(D, u, slot) ~= nil and table.find(D.match.who, u) ~= nil
			r.gold.Color = if next and next[1] == u and next[2] == slot then WHITE elseif hit then N.good else N.gold
			r.edge.Color = if chosen and chosen[1] == u and chosen[2] == slot then WHITE else ROLE[f.role].colour
		end
	end
end
App.wheelPaint = paint

-- each fight's events, one by one
local WHY = {
	up = "▲",
	down = "▼",
	splash = "🌋",
	again = "🐾",
	bleed = "🩸",
	counter = "🔁",
	jackpot = "🎰",
} :: { [string]: string }
local function show(events: { any })
	for _, e in events do
		if e.t == "dmg" then
			local id = `{e.side}{e.unit}`
			if e.amount > 0 then
				float(id, `{WHY[e.why or ""] or ""}−{e.amount}`, if e.side == "foe" then WHITE else N.bad)
			elseif e.shield then
				float(id, "SHIELD", N.gold)
			end
			if e.ko then
				task.delay(0.3, float, id, "DOWN", N.bad)
			end
		elseif e.t == "heal" then
			float(`{e.side or "me"}{e.unit}`, `+{e.amount}`, N.good)
		elseif e.t == "status" then
			float(`{e.side}{e.unit}`, e.text, N.gold)
		elseif e.t == "shield" then
			local a = W.alive(D.me)[1]
			if a then
				float(`me{a}`, `+{e.amount} shield`, N.gold)
			end
		elseif e.t == "nudge" then
			say("A clean chain: +1 nudge.")
		end
		paint()
		task.wait(if e.t == "dmg" then 0.25 else 0.15)
	end
	paint()
end

-- the presses -------------------------------------------------------------------------------------------------
local function take(): { k: string, t: number }?
	return table.remove(queue, 1)
end
-- A ring closing on the gold (`stop`: the fire bar instead): pressed near `mark` seconds in.
local function timed(kind: string, wide: number, foe: boolean?): string
	local mark = if kind == "tap" then RumbleRules.MARK.tap else RumbleRules.MARK.stop
	local draw = if kind == "tap"
		then qte.ring({ wide = wide, mark = mark, foe = foe, block = foe })
		else qte.stop({ wide = wide, mark = mark })
	qte.hint(
		if kind == "tap"
			then "Press (Space) as the ring hits the gold"
			else "Press (Space) as the fire reaches the gold"
	)
	queue = {}
	local t0 = os.clock()
	while true do
		local e = take()
		while e do
			if e.k == "press" and (e.t - t0 - mark) * 1000 > -450 then
				return RumbleRules.judge((e.t - t0 - mark) * 1000, wide)
			end
			e = take()
		end
		local s = os.clock() - t0
		if (s - mark) * 1000 > RumbleRules.WINDOW.good * wide + 40 then
			return "miss"
		end
		draw(s / mark)
		task.wait()
	end
end
-- Hold: the fire runs while the key is down; let go in the gold.
local function hold(wide: number): string
	local mark = RumbleRules.MARK.stop
	local draw = qte.stop({ wide = wide, mark = mark, hold = true })
	qte.hint("Hold (Space), and let go as the fire reaches the gold")
	queue = {}
	local wait0, t0 = os.clock(), nil :: number?
	holding = true
	while true do
		local e = take()
		while e do
			if e.k == "press" and t0 == nil then
				t0 = e.t
			elseif e.k == "release" and t0 then
				holding = false
				return RumbleRules.judge((e.t - t0 - mark) * 1000, wide)
			end
			e = take()
		end
		if t0 == nil then
			if os.clock() - wait0 > 5 then
				holding = false
				return "miss"
			end
			draw(0)
		else
			local s = os.clock() - t0
			if (s - mark) * 1000 > RumbleRules.WINDOW.good * wide + 40 then
				holding = false
				return "miss"
			end
			draw(s / mark)
		end
		task.wait()
	end
end
-- Arrows: `n` directions in order; a wrong one is a Miss.
local function combo(n: number): string
	local keys = {}
	for i = 1, n do
		keys[i] = RumbleRules.KEYS[math.random(1, 4)]
	end
	local c = qte.combo(keys)
	qte.hint(`Press the {n} directions in order`)
	queue = {}
	local t0, hit = os.clock(), 0
	local limit = RumbleRules.COMBO_SECONDS.good * n / 3
	while true do
		local e = take()
		while e do
			if e.k == keys[hit + 1] then
				hit += 1
				c.hit(hit)
				if hit == n then
					return RumbleRules.comboGrade((e.t - t0) * 3 / n)
				end
			elseif table.find(RumbleRules.KEYS, e.k) then
				c.wrong(hit + 1)
				return "miss"
			end
			e = take()
		end
		local s = os.clock() - t0
		if s > limit then
			return "miss"
		end
		c.draw(s)
		task.wait()
	end
end
-- Mash: as many presses as you can in MASH_SECONDS from the first one.
local function mash(): string
	local m = qte.mash({ title = "MASH!", goal = RumbleRules.MASH.perfect, colour = N.gold })
	qte.hint("Press (Space) as fast as you can")
	queue = {}
	local wait0, t0, n = os.clock(), nil :: number?, 0
	while true do
		local e = take()
		while e do
			if e.k == "press" then
				t0 = t0 or e.t
				n += 1
				m.count(n)
			end
			e = take()
		end
		if t0 == nil then
			if os.clock() - wait0 > 5 then
				return "miss"
			end
			m.draw(0)
		else
			local s = os.clock() - t0
			if s >= RumbleRules.MASH_SECONDS then
				return RumbleRules.mashGrade(n)
			end
			m.draw(s)
		end
		task.wait()
	end
end
local function press(kind: string, title: string, wide: number, keys: number?, foe: boolean?): string
	middle.Visible, qte.root.Visible = false, true
	qte.title(title)
	local g
	if kind == "tap" or kind == "stop" then
		g = timed(kind, wide, foe)
	elseif kind == "hold" then
		g = hold(wide)
	elseif kind == "combo" then
		g = combo(keys or 3)
	else
		g = mash()
	end
	qte.grade(g)
	task.wait(0.5)
	qte.clear()
	qte.root.Visible = false
	return g
end

-- the round ---------------------------------------------------------------------------------------------------
local function panel(): Frame
	middle:ClearAllChildren()
	Style.round(middle, 18)
	Style.stroke(middle, N.edge, 2)
	middle.Visible = true
	return middle
end
local context = Instance.new("InputContext") -- the keys, bound below
local startSpin: () -> ()
local review: () -> ()
local finish: () -> ()

local function close()
	phase, D = "closed", nil
	gui.Enabled = false
	holding, queue = false, {}
	context.Enabled = false
end

local function chainOf(): string
	local out = {}
	for _, u in W.alive(D.me) do
		local c = W.card(D, u, "bot")
		table.insert(out, `{D.me[u].name}: {if c and c.press then W.PRESS_NAME[c.press] else "no press"}`)
	end
	return table.concat(out, "  →  ")
end

review = function()
	phase = "review"
	reviewAt = os.clock()
	paint()
	local p = panel()
	local m = D.match
	local line = if m.n >= 4
		then `JACKPOT! Four {W.SYMBOLS[m.sym].icon}: +{math.floor((m.mult - 1) * 100 + 0.5)}% and a team finisher`
		elseif m.n >= 2 then `{if m.n == 3 then "TRIPLE" else "PAIR"} {W.SYMBOLS[m.sym].icon}: +{math.floor(
			(m.mult - 1) * 100 + 0.5
		)}% for those animals`
		else "No match on the power row"
	text(p, line, 24, if m.n >= 2 then N.gold else N.muted, Vector2.new(0, 10), Vector2.new(p.Size.X.Offset, 30)).ZIndex =
		4
	text(p, chainOf(), 16, N.text, Vector2.new(10, 44), Vector2.new(p.Size.X.Offset - 20, 24)).ZIndex = 4
	local F = D.foe[W.fixMark(D)]
	text(
		p,
		`Target: {F.name} · tap an enemy to change`,
		15,
		N.muted,
		Vector2.new(0, 70),
		Vector2.new(p.Size.X.Offset, 22)
	).ZIndex =
		4
	local r = row(p, Vector2.new(0, 98), Vector2.new(p.Size.X.Offset, 48))
	if chosen and D.nudges > 0 then
		local u, slot = chosen[1], chosen[2]
		local k = D.land[u][slot]
		local reel = D.me[u][slot]
		for _, dir in { -1, 1 } do
			local c = W.CARD[reel[W.wrap(k + dir)]]
			local label = if slot == "top" then `{c.name} {string.rep("★", c.stars)}` else `{c.icon} {c.name}`
			button(r, if dir < 0 then `◀ {label}` else `{label} ▶`, function()
				if phase == "review" and W.nudge(D, u, slot, dir) then
					chosen = nil
					local v = views[`reel{slot}{u}`]
					local from = pos[`{slot}{u}`]
					local to = from + dir
					TweenService:Create(
						v.strip,
						TweenInfo.new(0.2, Enum.EasingStyle.Back),
						{ Position = UDim2.fromOffset(REEL_W / 2 - (to % W.N + W.N) * CW, 4) }
					):Play()
					pos[`{slot}{u}`] = to
					task.delay(0.22, review)
				end
			end, "ghost", Vector2.new(260, 44))
		end
	else
		text(
			r,
			if D.nudges > 0
				then `Nudges: {D.nudges}. Tap a reel to move it one card.`
				else "No nudges left. A chain of only Great or better earns one.",
			15,
			N.muted,
			nil,
			Vector2.new(600, 44)
		)
	end
	local go = row(p, Vector2.new(0, 160), Vector2.new(p.Size.X.Offset, 56))
	button(go, "Play the chain", function()
		(App :: any).wheelChain()
	end, "primary", Vector2.new(240, 50))
	say(
		if m.n >= 4
			then "Four of a kind!"
			else "This is the chain you will play. Nudge a reel if the card next to it is better."
	)
end
App.wheelReview = review

local function settle(u: number, slot: string)
	local key = `{slot}{u}`
	local from = spinFrom[key]
	local p = pos[key]
	local k = W.stop(D, u, slot, p % W.N)
	local want = k - 0.5
	local dir = from.dir
	local to = p + dir * (((want - p % W.N) * dir) % W.N)
	if math.abs(to - p) > W.N / 2 then -- (a coast backwards, not a lap forwards)
		to -= dir * W.N
	end
	spinFrom[key] = nil
	local v = views[`reel{slot}{u}`]
	TweenService:Create(
		v.strip,
		TweenInfo.new(0.25, Enum.EasingStyle.Back),
		{ Position = UDim2.fromOffset(REEL_W / 2 - (to % W.N + W.N) * CW, 4) }
	):Play()
	pos[key] = to
	paint()
	if #W.pending(D) == 0 then
		task.delay(0.45, function()
			if phase == "spin" then
				review()
			end
		end)
	end
end
local function stopReel(u: number, slot: string)
	if phase == "spin" and spinFrom[`{slot}{u}`] and D.me[u].hp > 0 then
		settle(u, slot)
	end
end
App.wheelStop = stopReel
local function stopNext()
	local n = W.pending(D)[1]
	if n then
		stopReel(n[1], n[2])
	end
end

startSpin = function()
	W.startRound(D)
	phase, chosen = "spin", nil
	spinAt = os.clock()
	for _, u in W.alive(D.me) do
		for _, slot in { "top", "bot" } do
			spinFrom[`{slot}{u}`] = {
				p0 = math.random() * W.N,
				phase = math.random() * 6.28,
				dir = if slot == "top" then 1 else -1,
				mul = (if slot == "top" then 1 else BOT_SPIN) * (1 + 0.07 * u),
			}
		end
	end
	paint()
	local p = panel()
	text(p, `Round {D.round}: stop the reels`, 26, N.gold, Vector2.new(0, 14), Vector2.new(p.Size.X.Offset, 34)).ZIndex =
		4
	text(
		p,
		"Left to right: each animal's attack reel, then its power reel. Read the enemy plans: ⚠ Power is the one you will parry.",
		15,
		N.muted,
		Vector2.new(30, 52),
		Vector2.new(p.Size.X.Offset - 60, 40)
	).ZIndex =
		4
	local r = row(p, Vector2.new(0, 110), Vector2.new(p.Size.X.Offset, 70))
	local b = button(r, "STOP", stopNext, "primary", Vector2.new(260, 64))
	b.TextSize = 30
	text(
		p,
		"Space or STOP stops the glowing reel · or tap any reel",
		14,
		N.muted,
		Vector2.new(0, 192),
		Vector2.new(p.Size.X.Offset, 22)
	).ZIndex =
		4
	say(`{W.SQUADS[squad].name}: round {D.round}.`)
end

local function chain()
	if phase ~= "review" then
		return
	end
	phase, chosen = "chain", nil
	paint()
	for _, u in W.alive(D.me) do
		if #W.alive(D.foe) == 0 then
			break
		end
		local f, t, b = D.me[u], W.card(D, u, "top"), W.card(D, u, "bot")
		local v = views[`me{u}`]
		v.edge.Color, v.edge.Thickness = N.gold, 4
		local g = nil
		if b.press then
			g = press(b.press, `{string.upper(f.name)} · {t.name} + {b.icon} {b.name}`, f.wide, b.keys)
		end
		local links = D.links
		local ev = W.attack(D, u, g)
		local total = 0
		for _, e in ev do
			if e.t == "dmg" then
				total += e.amount
			end
		end
		say(
			`{f.name}: {t.name}{if b.press then ` + {b.name}` else ", fumbled"} for {total}{if links > 0
				then ` · chain ×{string.format("%.1f", 1 + W.K.LINK * links)}`
				else ""}{if g == "miss" then " · the chain breaks" else ""}`
		)
		show(ev)
		v.edge.Color, v.edge.Thickness = ROLE[f.role].colour, 2
		task.wait(if b.press then 0.1 else 0.4)
	end
	local ev = W.chainEnd(D)
	for _, e in ev do
		if e.t == "jackpot" then
			qte.root.Visible = true
			qte.words("JACKPOT!", N.gold, 1)
			task.wait(1)
			qte.root.Visible = false
		end
	end
	show(ev)
	if W.over(D) then
		return finish()
	end
	phase = "foe"
	local p = panel()
	text(p, "The Legion's turn", 26, N.bad, Vector2.new(0, 70), Vector2.new(p.Size.X.Offset, 40)).ZIndex = 4
	for j, F in D.foe do
		local it = D.intent[j]
		if F.hp > 0 and it and #W.alive(D.me) > 0 then
			local g = nil
			if W.needsParry(D, j) then
				local who = D.me[W.aimOf(D, j)]
				say(`{F.name}: power attack at {if F.boss then "everyone" else who.name}. Parry!`)
				g = press("tap", `{string.upper(F.name)} · POWER ATTACK · PARRY!`, who.wide, nil, true)
				middle.Visible = true
			elseif not F.stun or F.boss then
				say(
					if it.kind == "heal" then `{F.name} heals an ally.` else `{F.name} hits {D.me[W.aimOf(D, j)].name}.`
				)
			end
			show(W.foeAct(D, j, g))
			task.wait(0.25)
		end
	end
	W.endRound(D)
	paint()
	if W.over(D, true) then
		return finish()
	end
	startSpin()
end
App.wheelChain = function()
	task.spawn(chain)
end

finish = function()
	phase = "end"
	paint()
	local p = panel()
	local won = D.won == true
	text(
		p,
		if won then "VICTORY!" else "DEFEAT",
		34,
		if won then N.gold else N.bad,
		Vector2.new(0, 10),
		Vector2.new(p.Size.X.Offset, 44)
	).ZIndex =
		4
	local st = D.stats
	text(
		p,
		`Press grade {W.letter(D)} · {D.round} rounds · {st.pairs + st.triples + st.jackpots} matches ({st.jackpots} jackpot{if st.jackpots
				== 1
			then ""
			else "s"}) · best hit {st.best}`,
		17,
		N.text,
		Vector2.new(0, 60),
		Vector2.new(p.Size.X.Offset, 26)
	).ZIndex =
		4
	text(p, "A test: nothing is paid or saved.", 14, N.muted, Vector2.new(0, 90), Vector2.new(p.Size.X.Offset, 20)).ZIndex =
		4
	local r = row(p, Vector2.new(0, 130), Vector2.new(p.Size.X.Offset, 56))
	button(r, "Fight again", function()
		(App :: any).wheelOpen(squad, true)
	end, "primary", Vector2.new(200, 50))
	if won and squad < #W.SQUADS then
		button(r, `Next: {W.SQUADS[squad + 1].name}`, function()
			(App :: any).wheelOpen(squad + 1, true)
		end, "primary", Vector2.new(220, 50))
	end
	button(r, "Leave", close, "ghost", Vector2.new(140, 50))
	say(if won then "The squad is beaten." else "Your team is down.")
end

-- keys: Space or Enter stops, plays and presses; the arrows (and WASD) are the combo's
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
	if phase == "spin" then
		stopNext()
	elseif phase == "review" and os.clock() - reviewAt > 0.45 then -- (the last stop's key must not also play)
		App.wheelChain()
	else
		push("press")
	end
end, function()
	push("release")
end)
for _, d in
	{
		{ "up", Enum.KeyCode.Up, Enum.KeyCode.W, Enum.KeyCode.DPadUp },
		{ "down", Enum.KeyCode.Down, Enum.KeyCode.S, Enum.KeyCode.DPadDown },
		{ "left", Enum.KeyCode.Left, Enum.KeyCode.A, Enum.KeyCode.DPadLeft },
		{ "right", Enum.KeyCode.Right, Enum.KeyCode.D, Enum.KeyCode.DPadRight },
	}
do
	action(`Key_{d[1]}`, { d[2], d[3], d[4] }, function()
		push(d[1] :: string)
	end)
end
context.Parent = ReplicatedStorage

-- the reels turn while they spin; a reel left spinning for DEAD seconds stops itself
RunService.RenderStepped:Connect(function()
	if phase ~= "spin" or D == nil then
		return
	end
	local t = os.clock() - spinAt
	for key, s in spinFrom do
		local slot, u = string.sub(key, 1, 3), tonumber(string.sub(key, 4)) :: number
		setPos(
			u,
			slot,
			s.p0 + s.dir * SPIN * s.mul * (t + (WOB / WOBW) * (math.cos(s.phase) - math.cos(WOBW * t + s.phase)))
		)
	end
	if t > DEAD then
		while #W.pending(D) > 0 do
			stopNext()
		end
	end
end)

-- the way in: the team from the save, then a squad to fight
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
local function open(which: number, go: boolean?)
	if S.fighting then -- (a battle's own keys outrank these)
		Style.toast(screen, "Leave the battle first.", 3, "bad")
		return
	end
	squad = which
	local team, titan = fielded()
	D = W.new(team, titan, squad, math.random(1, 1e6))
	gui.Enabled, context.Enabled = true, true
	refit()
	if D == nil then
		phase = "setup"
		local p = panel()
		text(
			p,
			"Put animals in your team first (the Animals menu).",
			20,
			N.text,
			Vector2.new(0, 70),
			Vector2.new(p.Size.X.Offset, 40)
		).ZIndex =
			4
		button(
			row(p, Vector2.new(0, 140), Vector2.new(p.Size.X.Offset, 56)),
			"Leave",
			close,
			"ghost",
			Vector2.new(140, 50)
		)
		return
	end
	build()
	if go then
		startSpin()
		return
	end
	phase = "setup"
	paint()
	local p = panel()
	text(p, "WHEEL DUEL", 30, N.gold, Vector2.new(0, 8), Vector2.new(p.Size.X.Offset, 40)).ZIndex = 4
	text(
		p,
		"Every animal has two reels of cards: the top one picks its attack, the bottom one its power card, which decides the press you play. Matching symbols on the power row pay extra. A test: nothing is paid or saved.",
		15,
		N.muted,
		Vector2.new(40, 48),
		Vector2.new(p.Size.X.Offset - 80, 60)
	).ZIndex =
		4
	local r = row(p, Vector2.new(0, 112), Vector2.new(p.Size.X.Offset, 50))
	for k, sq in W.SQUADS do
		button(r, sq.name, function()
			open(k)
		end, if k == squad then "primary" else "ghost", Vector2.new(170, 44))
	end
	local g = row(p, Vector2.new(0, 172), Vector2.new(p.Size.X.Offset, 56))
	button(g, "Fight", startSpin, "primary", Vector2.new(200, 50))
	button(g, "Leave", close, "ghost", Vector2.new(140, 50))
	say(`{#D.me} animals against the {W.SQUADS[squad].name}. Tap a reel to read its cards.`)
end
App.wheelOpen = open

if App.adminTests then
	Style.button(App.adminTests, "Wheel Duel", function()
		App.show(nil)
		open(squad)
	end, "primary", UDim2.new(1, 0, 0, 44)).LayoutOrder =
		-3
end
Players.LocalPlayer.CharacterRemoving:Connect(close)

return nil
