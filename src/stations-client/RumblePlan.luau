--!strict
-- Rumble Turns' boards (STATION-258, decision 0163; the play-by-play concepts PBP1-6): the stage pill at the top, YOUR
-- TEAM'S PLAN down the left and ENEMY TEAM down the right, in cream sand-and-ink panels. Rows are made once (a team
-- row per slot for the battle, with its portrait; a foe row per slot) and only re-laid after, so a redraw makes no
-- ViewportFrame and no connection. Display only: HudRumble decides, and a tap or hover on a row goes back through `on`.
--
-- API (design units; side 1 is the team, side 2 the Legion):
--   RumblePlan.new(layer, on): Board          on.tap(side, slot) on a tap or click, on.hover(side, slot) on mouse-over
--   board.pill, board.team, board.enemy       the stage pill and the two panels (Frames in `layer`)
--   board.battle(b)                           a new battle: forgets the last one's rows (the next `plan` makes them)
--   board.stage(s)                            "Level 1/10 · Wave 1/2 · Turn 1", "⚡ left/cap" and a pip a point of
--                                             `cap`: gold left after the plan (a sale's points still left in leaf),
--                                             white what the plan spends; the pips are hidden on a phone
--   board.plan(rows, mode): { [slot]: GuiObject }   mode "plan" | "review" | "press"; each team row by slot, a
--                                             Style.card whose Face stroke is the one HudRumble's cursor turns white
--                                             (state rings are a separate "Edge" frame, so the cursor never undoes them)
--   board.foes(rows, targeting): { [slot]: GuiObject }   each foe row by slot; `targeting` rings the standing ones
--   board.summary(reach?, chips?)             under the plan in review: "11 presses, about 9 seconds" from
--                                             RumbleRules.reach, then a chip each (one naming COMBO is gold, RUMBLE
--                                             purple, any other sun); nil hides it
--   board.compact(on)                         the phone layout: portrait tiles, no headers; re-lays what is drawn
--   board.reset()                             the battle closed: every row gone, the summary hidden
--
-- PlanRow.state is "planned" | "planning" | "empty" | "fallen"; rows show planned in plan order, then the one being
-- planned, the empty ones, the fallen. `card` is the act's card (a mini at the right), `reach` the animal's entry of
-- RumbleRules.reach (review: one box a press, the note), `move` and `target` the review's words, `active` and `hitBy`
-- the press mode's active animal and the one a dodge is aimed at.

local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Style = require(script.Parent:WaitForChild("Style"))
local Portrait = require(script.Parent:WaitForChild("Portrait"))
local RumbleCards = require(script.Parent:WaitForChild("RumbleCards"))

local C, N = Style.C, Style.N
local WHITE = Color3.new(1, 1, 1)
local PULSE = TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
-- How long a press of each kind takes in a turn, and a fired card's film on top (the review's "about n seconds")
local SECONDS = { tap = 1.2, dir = 1.2, stop = 1.4, combo = 1.9, mash = 2.3 } :: { [string]: number }
local FILM = 0.8

export type PlanRow = {
	slot: number,
	name: string,
	asset: string,
	rainbow: boolean?,
	hp: number,
	maxHp: number,
	state: string,
	order: number?,
	line: string,
	card: any?,
	reach: any?,
	active: boolean?,
	hitBy: boolean?,
	move: string?,
	target: string?,
}
export type FoeRow = {
	slot: number,
	name: string,
	hp: number,
	maxHp: number,
	tag: string?,
	intent: string,
	card: boolean,
	down: boolean,
}
export type Stage = {
	level: number,
	levels: number,
	wave: number,
	waves: number,
	turn: number,
	left: number,
	cap: number,
	spent: number,
	back: number,
}
export type Board = {
	pill: Frame,
	team: Frame,
	enemy: Frame,
	battle: (b: any) -> (),
	stage: (s: Stage) -> (),
	plan: (rows: { PlanRow }, mode: string) -> { [number]: GuiObject },
	foes: (rows: { FoeRow }, targeting: boolean) -> { [number]: GuiObject },
	summary: (reach: any?, chips: { string }?) -> (),
	compact: (on: boolean) -> (),
	reset: () -> (),
}

type Row = {
	card: Frame,
	edge: Frame,
	ring: UIStroke,
	pulse: Tween,
	pic: ViewportFrame,
	order: TextLabel,
	name: TextLabel,
	line: TextLabel,
	bar: Frame,
	setHp: (number) -> (),
	hp: TextLabel,
	check: ImageLabel,
	ko: ImageLabel,
	mini: Frame?,
	miniKey: string,
	move: TextLabel,
	target: TextLabel,
	boxes: Frame,
	note: TextLabel,
	tag: TextLabel,
}
type FoeGui = {
	card: Frame,
	edge: Frame,
	top: Frame,
	name: TextLabel,
	tag: TextLabel,
	hp: TextLabel,
	bar: Frame,
	setHp: (number) -> (),
	low: Frame,
	intent: TextLabel,
	chip: TextLabel,
}

local RumblePlan = {}

local function label(parent: Instance, size: number, colour: Color3, small: boolean?): TextLabel
	local l = if small
		then Style.small(parent, "", size, colour, UDim2.new())
		else Style.text(parent, "", size, colour, UDim2.new())
	l.TextWrapped, l.TextTruncate, l.ZIndex = false, Enum.TextTruncate.AtEnd, 2
	return l
end

-- A label as wide as its words, for a row of them in a list.
local function word(parent: Instance, size: number, colour: Color3, small: boolean?): TextLabel
	local l = label(parent, size, colour, small)
	l.Size, l.AutomaticSize = UDim2.fromOffset(0, size + 4), Enum.AutomaticSize.X
	return l
end

local function row(parent: Instance, gap: number): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency, f.ZIndex = 1, 2
	Style.list(f, gap, true).VerticalAlignment = Enum.VerticalAlignment.Center
	f.Parent = parent
	return f
end

-- A ring just outside a row's face for its state (planning, active, aimed at), kept off the Face stroke the cursor uses.
local function edge(card: Frame): (Frame, UIStroke, Tween)
	local f = Instance.new("Frame")
	f.Name, f.BackgroundTransparency, f.Visible, f.ZIndex = "Edge", 1, false, 3
	f.Position, f.Size = UDim2.fromOffset(-4, -4), UDim2.new(1, 8, 1, 8)
	Style.round(f, 17)
	local ring = Style.stroke(f, C.gold, 3)
	f.Parent = card
	return f, ring, TweenService:Create(ring, PULSE, { Transparency = 0.5 })
end

-- A hit area over a row: its taps and its mouse-over go to `on`.
local function hit(card: Frame, on: any, side: number, slot: number)
	local b = Instance.new("TextButton")
	b.Name, b.BackgroundTransparency, b.Text, b.Size, b.ZIndex = "Hit", 1, "", UDim2.fromScale(1, 1), 6
	b.Parent = card
	b.Activated:Connect(function()
		on.tap(side, slot)
	end)
	b.MouseEnter:Connect(function()
		on.hover(side, slot)
	end)
end

local function width(s: string, size: number): number
	return TextService:GetTextSize(s, size, Enum.Font.FredokaOne, Vector2.new(4000, 200)).X
end

function RumblePlan.new(
	layer: Frame,
	on: { tap: (side: number, slot: number) -> (), hover: (side: number, slot: number) -> () }
): Board
	local small = false

	-- the stage pill
	local pill = Style.pill(layer, UDim2.fromOffset(560, 44))
	pill.Name, pill.AnchorPoint = "RumbleStage", Vector2.new(0.5, 0)
	local pillRow = row(pill, 10)
	pillRow.Size = UDim2.fromScale(1, 1)
	local pillList = pillRow:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	pillList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	local where = word(pillRow, 20, C.ink)
	where.LayoutOrder = 1
	local bolt = word(pillRow, 18, C.ink)
	bolt.LayoutOrder = 2
	local pipRow = row(pillRow, 2) -- the stamina as a segmented bar on an ink track
	pipRow.BackgroundColor3, pipRow.BackgroundTransparency = C.ink, 0
	Style.round(pipRow, 6)
	local pipPad = Instance.new("UIPadding")
	pipPad.PaddingLeft, pipPad.PaddingRight = UDim.new(0, 3), UDim.new(0, 3)
	pipPad.Parent = pipRow
	pipRow.LayoutOrder, pipRow.Size, pipRow.AutomaticSize = 3, UDim2.fromOffset(0, 16), Enum.AutomaticSize.X
	local pips: { Frame } = {}
	local lastStage: Stage? = nil

	-- the team's panel
	local team = Style.panel(layer, UDim2.fromOffset(330, 100))
	team.Name = "RumblePlan"
	local teamHead = label(team, 22, C.ink)
	teamHead.Text, teamHead.Position, teamHead.Size =
		"YOUR TEAM'S PLAN", UDim2.fromOffset(14, 8), UDim2.new(1, -28, 0, 30)
	local teamList = Instance.new("Frame")
	teamList.BackgroundTransparency, teamList.Size = 1, UDim2.fromScale(1, 1)
	local teamLayout = Style.list(teamList, 8)
	teamList.Parent = team
	local rows: { [number]: Row } = {}
	local shown: { PlanRow } = {}
	local mode = "plan"

	-- the review's summary under it
	local sum = Style.pill(layer, UDim2.fromOffset(420, 40))
	sum.Name, sum.Visible = "RumbleSummary", false
	local sumText = label(sum, 18, C.ink)
	sumText.Size, sumText.TextXAlignment = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center
	local sumChips = Instance.new("Frame")
	sumChips.BackgroundTransparency, sumChips.Position, sumChips.Size =
		1, UDim2.new(0, 0, 1, 10), UDim2.new(1, 0, 0, 60)
	Style.list(sumChips, 6, true, true)
	sumChips.Parent = sum

	-- the Legion's panel
	local enemy = Style.panel(layer, UDim2.fromOffset(300, 100))
	enemy.Name, enemy.AnchorPoint = "RumbleEnemy", Vector2.new(1, 0)
	local enemyHead = label(enemy, 20, C.ink)
	enemyHead.Text, enemyHead.Position, enemyHead.Size = "ENEMY TEAM", UDim2.fromOffset(12, 6), UDim2.new(1, -24, 0, 28)
	local foeList = Instance.new("Frame")
	foeList.BackgroundTransparency, foeList.Size = 1, UDim2.fromScale(1, 1)
	Style.list(foeList, 6)
	foeList.Parent = enemy
	local foeRows: { [number]: FoeGui } = {}
	local foeShown: { FoeRow } = {}
	local targeting = false

	local function surface(f: Frame, visible: boolean)
		for _, name in { "Face", "Lip" } do
			local part = f:FindFirstChild(name) :: GuiObject?
			if part then
				part.Visible = visible
			end
		end
	end

	local function newRow(d: PlanRow): Row
		local card = Style.card(teamList, UDim2.fromOffset(306, 64))
		card.Name = `Slot{d.slot}`
		local e, ring, pulse = edge(card)
		local pic = Portrait.new(card, d.asset, {
			size = UDim2.fromOffset(52, 52),
			background = C.cardHi,
			zoom = 0.9,
			rainbow = d.rainbow,
		})
		pic.ZIndex = 1
		local order = label(card, 16, C.ink)
		order.Name, order.BackgroundColor3, order.BackgroundTransparency = "Order", C.sand, 0
		order.TextXAlignment, order.TextTruncate, order.ZIndex = Enum.TextXAlignment.Center, Enum.TextTruncate.None, 4
		Style.round(order, 14)
		Style.stroke(order, C.ink, 2)
		local bar, setHp = Style.bar(card, UDim2.fromOffset(110, 8), C.good)
		bar.ZIndex = 2
		local check = Style.icon(card, "check", 26)
		check.ZIndex = 4
		local ko = Style.icon(card, "ko", 30)
		ko.AnchorPoint, ko.ZIndex = Vector2.new(0.5, 0.5), 4
		local target = Style.chip(card, "", C.sand)
		target.AnchorPoint, target.Position, target.ZIndex = Vector2.new(1, 0), UDim2.new(1, -8, 0, 8), 2
		local boxes = row(card, 3)
		boxes.Position, boxes.Size = UDim2.fromOffset(80, 36), UDim2.new(1, -130, 0, 16)
		local tag = label(card, 12, WHITE, true)
		tag.AnchorPoint, tag.Position, tag.Size = Vector2.new(0, 1), UDim2.new(0, 0, 1, -3), UDim2.new(1, 0, 0, 14)
		tag.TextXAlignment, tag.ZIndex = Enum.TextXAlignment.Center, 4
		tag.TextStrokeColor3, tag.TextStrokeTransparency = C.ink, 0
		hit(card, on, 1, d.slot)
		return {
			card = card,
			edge = e,
			ring = ring,
			pulse = pulse,
			pic = pic,
			order = order,
			name = label(card, 17, C.ink),
			line = label(card, 13, C.muted, true),
			bar = bar,
			setHp = setHp,
			hp = label(card, 12, C.muted, true),
			check = check,
			ko = ko,
			mini = nil,
			miniKey = "",
			move = label(card, 18, C.ink),
			target = target,
			boxes = boxes,
			note = label(card, 12, C.muted, true),
			tag = tag,
		}
	end

	-- One square a press: the move's white, a move card's extras in its colour, a gap, the card's power presses.
	local function drawBoxes(r: Row, d: PlanRow)
		Style.clear(r.boxes)
		local reach = d.reach
		if reach == nil then
			return
		end
		local colour = if d.card then RumbleCards.colour(d.card) else WHITE
		local n = 0
		local function square(fill: Color3, faint: boolean)
			n += 1
			local f = Style.frame(r.boxes, UDim2.fromOffset(16, 16), fill)
			f.LayoutOrder, f.ZIndex, f.BackgroundTransparency = n, 2, if faint then 0.6 else 0
			Style.round(f, 3)
			Style.stroke(f, C.ink, 2).Transparency = if faint then 0.6 else 0
		end
		local moves = #reach.move
		for k = 1, moves do
			square(if k > moves - (reach.extra or 0) then colour else WHITE, false)
		end
		if #reach.power > 0 then
			n += 1
			local gap = Instance.new("Frame")
			gap.BackgroundTransparency, gap.Size, gap.LayoutOrder = 1, UDim2.fromOffset(3, 16), n
			gap.Parent = r.boxes
			for _ = 1, #reach.power do
				square(colour, reach.wasted == true)
			end
		end
	end

	local function note(r: Row, d: PlanRow)
		local reach = d.reach
		r.note.TextColor3 = C.muted
		if reach and reach.need then
			if reach.wasted then
				r.note.Text, r.note.TextColor3 = `WASTED: needs {reach.need}, {reach.most or 0} by then`, C.bad
			else
				r.note.Text = `needs {reach.need} · {reach.most or 0} by then ✓`
			end
		elseif d.card and d.card.move then
			r.note.Text = `{string.upper(d.card.move)}: +{reach and reach.extra or 0} press`
		else
			r.note.Text = ""
		end
	end

	local function layRow(r: Row, d: PlanRow)
		local press = mode == "press"
		local tile = small or press
		local review = mode == "review" and not tile
		local planned, fallen, empty = d.state == "planned", d.state == "fallen", d.state == "empty"
		local s = if not press then 56 elseif small then (if d.active then 60 else 48) else (if d.active then 84 else 64)
		r.card.Size = if tile
			then UDim2.fromOffset(s, s)
			elseif review then UDim2.fromOffset(396, 84)
			else UDim2.fromOffset(306, 64)
		Style.paint(r.card, if fallen then C.off elseif empty then C.cardHi else WHITE)
		local face = r.card:FindFirstChild("Face") :: Frame
		face.BackgroundTransparency = if press and not d.active then 0.35 else 0
		r.pic.ImageTransparency = if empty or fallen or (press and not d.active) then 0.45 else 0
		if tile then
			r.pic.Position, r.pic.Size = UDim2.fromOffset(4, 4), UDim2.new(1, -8, 1, -8)
		elseif review then
			r.pic.Position, r.pic.Size = UDim2.fromOffset(8, 10), UDim2.fromOffset(64, 64)
		else
			r.pic.Position, r.pic.Size = UDim2.fromOffset(42, 6), UDim2.fromOffset(52, 52)
		end

		r.order.Text = if d.order then tostring(d.order) else ""
		r.order.Visible = d.order ~= nil
		if tile or review then
			r.order.Position, r.order.Size, r.order.TextSize = UDim2.fromOffset(-7, -7), UDim2.fromOffset(24, 24), 14
		else
			r.order.Position, r.order.Size, r.order.TextSize = UDim2.fromOffset(8, 18), UDim2.fromOffset(28, 28), 16
		end

		local rowPlan = not tile and not review
		r.name.Visible, r.line.Visible = rowPlan, rowPlan
		r.name.Text, r.line.Text = d.name, d.line
		r.name.Position, r.name.Size = UDim2.fromOffset(102, 5), UDim2.fromOffset(158, 21)
		r.line.Position, r.line.Size = UDim2.fromOffset(102, 26), UDim2.fromOffset(158, 16)
		r.bar.Visible, r.hp.Visible = rowPlan and not fallen, rowPlan and not fallen
		r.bar.Position = UDim2.fromOffset(102, 47)
		r.setHp(d.hp / math.max(1, d.maxHp))
		r.hp.Text, r.hp.Position, r.hp.Size = `{d.hp}/{d.maxHp}`, UDim2.fromOffset(216, 42), UDim2.fromOffset(52, 16)

		r.move.Visible, r.target.Visible, r.boxes.Visible, r.note.Visible =
			review, review and d.target ~= nil, review, review
		if review then
			r.move.Text = d.move or d.line
			r.move.Position, r.move.Size = UDim2.fromOffset(82, 8), UDim2.fromOffset(170, 24)
			r.target.Text = d.target or ""
			r.note.Position, r.note.Size = UDim2.fromOffset(82, 58), UDim2.fromOffset(260, 16)
			drawBoxes(r, d)
			note(r, d)
		end

		r.tag.Visible = press and not small
		r.tag.Text = (string.match(d.name, "(%S+)$") or d.name) .. (if d.active then " (active)" else "")

		local key = if d.card then `{d.card.id}` else ""
		if key ~= r.miniKey then
			if r.mini then
				(r.mini :: Frame):Destroy()
			end
			r.mini = if d.card then RumbleCards.mini(r.card, d.card) else nil
			r.miniKey = key
		end
		local mini = r.mini
		if mini then
			mini.Visible, mini.ZIndex = not press, 3
			if tile then
				mini.AnchorPoint, mini.Position = Vector2.new(0, 0.5), UDim2.new(1, 4, 0.5, 0)
			elseif review then
				mini.AnchorPoint, mini.Position = Vector2.new(1, 1), UDim2.new(1, -10, 1, -6)
			else
				mini.AnchorPoint, mini.Position = Vector2.new(1, 0.5), UDim2.new(1, -8, 0.5, 0)
			end
		end
		r.check.Visible = planned and not press and not review
		if tile then
			r.check.AnchorPoint, r.check.Position, r.check.Size =
				Vector2.new(1, 1), UDim2.new(1, 5, 1, 5), UDim2.fromOffset(20, 20)
		elseif mini then -- the tick on the mini's corner
			r.check.AnchorPoint, r.check.Position, r.check.Size =
				Vector2.new(0.5, 0.5), UDim2.new(1, -8, 0.5, -20), UDim2.fromOffset(20, 20)
		else
			r.check.AnchorPoint, r.check.Position, r.check.Size =
				Vector2.new(1, 0.5), UDim2.new(1, -10, 0.5, 0), UDim2.fromOffset(28, 28)
		end
		r.ko.Visible = fallen and not press
		r.ko.Position = if tile then UDim2.fromScale(0.5, 0.5) else UDim2.fromOffset(68, 32)

		local planning = d.state == "planning" and not press
		local ring = planning or (press and (d.active == true or d.hitBy == true))
		r.edge.Visible = ring
		r.ring.Color = if press and d.hitBy then C.bad else C.gold
		r.ring.Thickness = if press and d.active then 4 else 3
		if planning then
			r.pulse:Play()
		else
			r.pulse:Pause()
			r.ring.Transparency = 0
		end
		r.card.LayoutOrder = if d.state == "planned"
			then d.order or 0
			elseif d.state == "planning" then 100
			elseif empty then 200 + d.slot
			else 300 + d.slot
	end

	-- The team panel's size and the summary's place from the rows it holds.
	local function placeTeam()
		local tile = small or mode == "press"
		local review = mode == "review" and not tile
		surface(team, not tile)
		teamHead.Visible = not tile
		team.Position = if small then UDim2.fromOffset(6, 6) else UDim2.fromOffset(16, 16)
		teamList.Position = if tile then UDim2.fromOffset(0, 0) else UDim2.fromOffset(12, 46)
		local gap = if tile then 6 else 8
		teamLayout.Padding = UDim.new(0, gap)
		local h, w = 0, 0
		for _, d in shown do
			local r = rows[d.slot]
			if r then
				local size = r.card.Size
				h += size.Y.Offset + gap
				w = math.max(w, size.X.Offset)
			end
		end
		h = math.max(0, h - gap)
		if tile then
			team.Size = UDim2.fromOffset(w, h)
		else
			team.Size = UDim2.fromOffset(if review then 420 else 330, 46 + h + 14)
		end
		local y = team.Position.Y.Offset + team.Size.Y.Offset + 12
		sum.Position = UDim2.fromOffset(team.Position.X.Offset, y)
		sum.Size = if small then UDim2.fromOffset(250, 32) else UDim2.fromOffset(420, 40)
		sumText.TextSize = if small then 15 else 18
	end

	local function plan(list: { PlanRow }, m: string): { [number]: GuiObject }
		mode, shown = m, list
		local out: { [number]: GuiObject } = {}
		for _, d in list do
			local r = rows[d.slot] or newRow(d)
			rows[d.slot] = r
			layRow(r, d)
			out[d.slot] = r.card
		end
		placeTeam()
		return out
	end

	local function newFoe(slot: number): FoeGui
		local card = Style.card(foeList, UDim2.fromOffset(276, 56), C.bad)
		card.Name, card.LayoutOrder = `Foe{slot}`, slot
		local e, ring = edge(card)
		ring.Color = C.bad
		local top = row(card, 6)
		local name = word(top, 15, C.ink)
		name.LayoutOrder = 1
		local tag = Style.chip(top, "", C.bad, WHITE)
		tag.Size, tag.TextSize, tag.LayoutOrder, tag.ZIndex = UDim2.fromOffset(0, 18), 12, 2, 2
		local hp = label(card, 12, C.muted, true)
		hp.AnchorPoint, hp.Position, hp.Size = Vector2.new(1, 0), UDim2.new(1, -10, 0, 4), UDim2.fromOffset(90, 16)
		hp.TextXAlignment = Enum.TextXAlignment.Right
		local bar, setHp = Style.bar(card, UDim2.fromOffset(260, 10), C.bad)
		bar.ZIndex = 2
		local low = row(card, 6)
		local intent = word(low, 12, C.ink, true)
		intent.LayoutOrder = 1
		local chip = Style.chip(low, "CARD", C.gold)
		chip.Size, chip.TextSize, chip.LayoutOrder, chip.ZIndex = UDim2.fromOffset(0, 16), 12, 2, 2
		hit(card, on, 2, slot)
		return {
			card = card,
			edge = e,
			top = top,
			name = name,
			tag = tag,
			hp = hp,
			bar = bar,
			setHp = setHp,
			low = low,
			intent = intent,
			chip = chip,
		}
	end

	local function layFoe(g: FoeGui, d: FoeRow)
		g.card.Size = if small then UDim2.fromOffset(196, 40) else UDim2.fromOffset(276, 56)
		Style.paint(g.card, if d.down then C.off else WHITE:Lerp(C.bad, 0.2))
		g.top.Position, g.top.Size = UDim2.fromOffset(10, 2), UDim2.new(1, if small then -12 else -100, 0, 22)
		g.name.Text, g.name.TextSize = d.name, if small then 14 else 15
		g.tag.Visible = d.tag ~= nil and not small
		g.tag.Text = d.tag or ""
		g.tag.BackgroundColor3 = if d.tag == "ELITE" then C.gold else C.bad
		g.tag.TextColor3 = if d.tag == "ELITE" then C.ink else WHITE
		g.tag.TextStrokeTransparency = if d.tag == "ELITE" then 1 else 0.25
		g.hp.Visible, g.hp.Text = not small, `{d.hp}/{d.maxHp}`
		g.bar.Position = if small then UDim2.fromOffset(6, 25) else UDim2.fromOffset(8, 25)
		g.bar.Size = if small then UDim2.fromOffset(184, 8) else UDim2.fromOffset(260, 10)
		g.setHp(if d.down then 0 else d.hp / math.max(1, d.maxHp))
		g.low.Visible = not small
		g.low.Position, g.low.Size = UDim2.fromOffset(10, 37), UDim2.new(1, -20, 0, 16)
		g.intent.Text = if d.down then "DOWN" else d.intent
		g.intent.TextColor3 = if d.down then C.muted else C.ink
		g.chip.Visible = d.card and not d.down
		g.edge.Visible = targeting and not d.down
	end

	local function placeFoes()
		surface(enemy, not small)
		enemyHead.Visible = not small
		enemy.Position = if small then UDim2.new(1, -6, 0, 54) else UDim2.new(1, -16, 0, 64)
		foeList.Position = if small then UDim2.fromOffset(2, 0) else UDim2.fromOffset(12, 40)
		local h = 0
		for _ in foeShown do
			h += (if small then 40 else 56) + 6
		end
		h = math.max(0, h - 6)
		enemy.Size = if small then UDim2.fromOffset(200, h) else UDim2.fromOffset(300, 40 + h + 14)
	end

	local function foes(list: { FoeRow }, aim: boolean): { [number]: GuiObject }
		foeShown, targeting = list, aim
		local out: { [number]: GuiObject } = {}
		for _, d in list do
			local g = foeRows[d.slot] or newFoe(d.slot)
			foeRows[d.slot] = g
			layFoe(g, d)
			out[d.slot] = g.card
		end
		for slot, g in foeRows do -- a smaller wave
			if out[slot] == nil then
				g.card:Destroy()
				foeRows[slot] = nil
			end
		end
		placeFoes()
		return out
	end

	local function stage(s: Stage)
		lastStage = s
		local size = if small then 15 else 20
		where.Text, where.TextSize = `Level {s.level}/{s.levels} · Wave {s.wave}/{s.waves} · Turn {s.turn}`, size
		bolt.Text, bolt.TextSize = `⚡ {s.left}/{s.cap}`, if small then 15 else 18
		where.Size, bolt.Size = UDim2.fromOffset(0, size + 4), UDim2.fromOffset(0, size + 4)
		while #pips < s.cap do
			local p = Style.frame(pipRow, UDim2.fromOffset(10, 11), WHITE)
			p.LayoutOrder, p.ZIndex = #pips + 1, 2
			Style.round(p, 2)
			table.insert(pips, p)
		end
		while #pips > s.cap do
			(table.remove(pips) :: Frame):Destroy()
		end
		local back = math.clamp(s.back, 0, math.max(0, s.left))
		local gold = math.max(0, s.left - back)
		local pipW = math.clamp(math.floor(170 / math.max(1, s.cap)) - 3, 5, 10)
		for k, p in pips do
			p.Size = UDim2.fromOffset(pipW, 11)
			p.BackgroundColor3 = if k <= gold
				then C.gold
				elseif k <= gold + back then C.good
				elseif k <= gold + back + s.spent then WHITE
				else C.cardHi
			p.BackgroundTransparency = if k > gold + back + s.spent then 0.8 else 0
		end
		pipRow.Visible = not small
		local pipsW = s.cap * (pipW + 2) + 6
		local w = width(where.Text, size)
			+ width(bolt.Text, bolt.TextSize)
			+ 10
			+ (if small then 0 else 10 + pipsW)
			+ 40
		pill.Size = if small then UDim2.fromOffset(math.max(340, w), 34) else UDim2.fromOffset(math.max(560, w), 44)
		pill.Position = if small then UDim2.new(0.5, 0, 0, 6) else UDim2.new(0.5, 0, 0, 12)
	end

	local function summary(reach: any?, chips: { string }?)
		sum.Visible = reach ~= nil
		Style.clear(sumChips)
		if reach == nil then
			return
		end
		local secs, counted = 0, 0
		for _, u in reach.units do
			for _, k in u.move do
				secs += SECONDS[k] or SECONDS.tap
				counted += 1
			end
			if not u.wasted and #u.power > 0 then
				for _, k in u.power do
					secs += SECONDS[k] or SECONDS.tap
					counted += 1
				end
				secs += FILM
			end
		end
		secs += math.max(0, reach.presses - counted) * SECONDS.mash -- RUMBLE!'s mash, which is no animal's
		local n, t = reach.presses, math.floor(secs + 0.5)
		sumText.Text = `{n} {if n == 1 then "press" else "presses"}, about {t} {if t == 1 then "second" else "seconds"}`
		for k, text in chips or {} do
			local upper = string.upper(text)
			local fill = if string.find(upper, "RUMBLE")
				then N.main
				elseif string.find(upper, "COMBO") then C.gold
				else C.accent
			local chip = Style.chip(sumChips, text, fill, if fill == N.main then WHITE else C.ink)
			chip.LayoutOrder = k
		end
		placeTeam()
	end

	local function reset()
		for _, r in rows do
			r.pulse:Cancel()
			r.card:Destroy()
		end
		for _, g in foeRows do
			g.card:Destroy()
		end
		table.clear(rows)
		table.clear(foeRows)
		shown, foeShown = {}, {}
		sum.Visible = false
		placeTeam()
		placeFoes()
	end

	local function compact(phone: boolean)
		small = phone
		plan(shown, mode)
		foes(foeShown, targeting)
		if lastStage then
			stage(lastStage :: Stage)
		end
	end

	placeTeam()
	placeFoes()
	return {
		pill = pill,
		team = team,
		enemy = enemy,
		battle = function(_b: any)
			reset()
		end,
		stage = stage,
		plan = plan,
		foes = foes,
		summary = summary,
		compact = compact,
		reset = reset,
	}
end

return RumblePlan
