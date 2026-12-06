--!strict
-- Rumble Turns' boards (STATION-258 and 263, decisions 0163 and 0164; the play-by-play concepts PBP1-6): the stage
-- pill at the top and YOUR TEAM'S PLAN down the left, in RumbleArt's painted panels (the ENEMY TEAM panel is gone:
-- SHANNON, 2026-12-06, "just clutter"; a foe's details are on the menu's target plaque). A row is made once a team
-- slot for the battle, with its portrait, and only re-laid after, so a redraw makes no ViewportFrame and no
-- connection. Display only: HudRumble decides, and a tap or hover on a row goes back through `on`.
--
-- API (design units; side 1 is the team):
--   RumblePlan.new(layer, on): Board          on.tap(side, slot) on a tap or click, on.hover(side, slot) on mouse-over
--   board.pill, board.team                    the stage pill and the plan's panel (Frames in `layer`)
--   board.battle(b)                           a new battle: forgets the last one's rows (the next `plan` makes them)
--   board.stage(s)                            "Level 1/10 · Wave 1/2 · Turn 1", "⚡ left/cap" and a pip a point of
--                                             `cap`: gold left after the plan (a sale's points still left in leaf),
--                                             white what the plan spends; the pips are hidden on a phone
--   board.plan(rows, mode): { [slot]: GuiObject }   mode "plan" | "review" | "press"; each team row by slot, a
--                                             RumbleArt slot whose clear Face has the 0-thick stroke HudRumble's
--                                             cursor turns white (state rings are a separate "Edge" frame, so the
--                                             cursor never undoes them)
--   board.summary(reach?, chips?)             under the plan in review: "11 presses, about 9 seconds" from
--                                             RumbleRules.reach, then a chip each (one naming COMBO is gold, RUMBLE
--                                             purple, any other sun); nil hides it
--   board.compact(on)                         the phone layout: portrait tiles, no headers; re-lays what is drawn
--   board.reset()                             the battle closed: every row gone, the summary hidden
--
-- PlanRow.state is "planned" | "planning" | "next" | "fallen"; the rows stand in team order, numbered by slot (the
-- animals act in that order, decision 0164). `line` is the act's words (or "being planned", "next", "Fallen"), `item`
-- its item ("Acacia Pods → Rhino"), `card` its card (a mini at the right), `reach` the animal's entry of
-- RumbleRules.reach (review: one box a press, the note), `move` and `target` the review's words, `active` and `hitBy`
-- the press mode's active animal and the one a dodge is aimed at.

local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Style = require(script.Parent:WaitForChild("Style"))
local Portrait = require(script.Parent:WaitForChild("Portrait"))
local RumbleCards = require(script.Parent:WaitForChild("RumbleCards"))
local RumbleArt = require(script.Parent:WaitForChild("RumbleArt"))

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
	line: string,
	item: string?,
	card: any?,
	reach: any?,
	active: boolean?,
	hitBy: boolean?,
	move: string?,
	target: string?,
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
	pill: Frame, -- a Frame: HudRumble's film title reads its bottom
	team: Frame,
	battle: (b: any) -> (),
	stage: (s: Stage) -> (),
	plan: (rows: { PlanRow }, mode: string) -> { [number]: GuiObject },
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
	item: TextLabel,
	bar: Frame,
	setHp: (number) -> (),
	check: Frame,
	ko: ImageLabel,
	mini: Frame?,
	miniKey: string,
	move: TextLabel,
	target: TextLabel,
	boxes: Frame,
	note: TextLabel,
	tag: TextLabel,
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
	local pill = RumbleArt.panel(layer, UDim2.fromOffset(560, 44))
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
	local team = RumbleArt.panel(layer, UDim2.fromOffset(360, 100))
	team.Name = "RumblePlan"
	local teamHead = label(team, 22, C.ink)
	teamHead.Text, teamHead.Position, teamHead.Size =
		"YOUR TEAM'S PLAN", UDim2.fromOffset(14, 10), UDim2.new(1, -28, 0, 30)
	local teamList = Instance.new("Frame")
	teamList.BackgroundTransparency, teamList.Size = 1, UDim2.fromScale(1, 1)
	local teamLayout = Style.list(teamList, 8)
	teamList.Parent = team
	local rows: { [number]: Row } = {}
	local shown: { PlanRow } = {}
	local mode = "plan"

	-- the review's summary under it
	local sum = RumbleArt.panel(layer, UDim2.fromOffset(420, 40))
	sum.Name, sum.Visible = "RumbleSummary", false
	local sumText = label(sum, 18, C.ink)
	sumText.Size, sumText.TextXAlignment = UDim2.fromScale(1, 1), Enum.TextXAlignment.Center
	local sumChips = Instance.new("Frame")
	sumChips.BackgroundTransparency, sumChips.Position, sumChips.Size =
		1, UDim2.new(0, 0, 1, 10), UDim2.new(1, 0, 0, 60)
	Style.list(sumChips, 6, true, true)
	sumChips.Parent = sum

	local function newRow(d: PlanRow): Row
		local card = RumbleArt.slot(teamList, UDim2.fromOffset(336, 76))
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
		local bar, setHp = Style.bar(card, UDim2.fromOffset(56, 7), C.good)
		bar.ZIndex = 2
		local check = RumbleArt.tick(card, 28)
		check.ZIndex = 4
		local ko = Style.icon(card, "ko", 30)
		ko.AnchorPoint, ko.ZIndex = Vector2.new(0.5, 0.5), 4
		local target = Style.chip(card, "", C.sand)
		target.AnchorPoint, target.Position, target.ZIndex = Vector2.new(1, 0), UDim2.new(1, -8, 0, 8), 2
		local boxes = row(card, 3)
		boxes.Position, boxes.Size = UDim2.fromOffset(80, 48), UDim2.new(1, -130, 0, 16)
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
			name = label(card, 18, C.ink),
			line = label(card, 14, C.ink, true),
			item = label(card, 13, C.muted, true),
			bar = bar,
			setHp = setHp,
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
		local planned, fallen = d.state == "planned", d.state == "fallen"
		local later = d.state == "next" -- (not `next`: the global keeps its name)
		local lit = d.active == true or d.hitBy == true -- the press's animal, or the one a dodge is aimed at
		local s = if not press then 56 elseif small then (if lit then 60 else 48) else (if lit then 84 else 64)
		r.card.Size = if tile
			then UDim2.fromOffset(s, s)
			elseif review then UDim2.fromOffset(396, 92)
			else UDim2.fromOffset(336, 76)
		RumbleArt.fade(r.card, if fallen then 0.45 elseif press and not lit then 0.35 else 0)
		r.pic.ImageTransparency = if later or fallen or (press and not lit) then 0.45 else 0
		r.pic.BackgroundTransparency = if press then 1 else 0 -- a press tile's animal stands in the slot's recess
		if tile then
			local inset = if not press then 4 elseif small then 6 else 8 -- the slot's painted rim shows round it
			r.pic.Position, r.pic.Size = UDim2.fromOffset(inset, inset), UDim2.new(1, -2 * inset, 1, -2 * inset)
		elseif review then
			r.pic.Position, r.pic.Size = UDim2.fromOffset(8, 14), UDim2.fromOffset(64, 64)
		else
			r.pic.Position, r.pic.Size = UDim2.fromOffset(44, 6), UDim2.fromOffset(56, 56)
		end

		r.order.Text = tostring(d.slot) -- every row is numbered by its team slot, the order the animals act in
		if tile or review then
			r.order.Position, r.order.Size, r.order.TextSize = UDim2.fromOffset(-7, -7), UDim2.fromOffset(24, 24), 14
		else
			r.order.Position, r.order.Size, r.order.TextSize = UDim2.fromOffset(8, 24), UDim2.fromOffset(28, 28), 16
		end

		local rowPlan = not tile and not review
		r.name.Visible, r.line.Visible = rowPlan, rowPlan
		r.name.Text, r.line.Text = d.name, d.line
		r.name.Position, r.name.Size = UDim2.fromOffset(108, 6), UDim2.fromOffset(176, 22)
		r.line.Position, r.line.Size = UDim2.fromOffset(108, 30), UDim2.fromOffset(186, 18)
		r.line.TextColor3 = if later or fallen then C.muted else C.ink
		r.item.Visible, r.item.Text = (rowPlan or review) and d.item ~= nil, d.item or ""
		if review then
			r.item.Position, r.item.Size = UDim2.fromOffset(82, 28), UDim2.fromOffset(260, 16)
		else
			r.item.Position, r.item.Size = UDim2.fromOffset(108, 50), UDim2.fromOffset(186, 16)
		end
		r.bar.Visible = rowPlan and not fallen -- the numbers are on the ally plaque
		r.bar.Position = UDim2.fromOffset(44, 64)
		r.setHp(d.hp / math.max(1, d.maxHp))

		r.move.Visible, r.target.Visible, r.boxes.Visible, r.note.Visible =
			review, review and d.target ~= nil, review, review
		if review then
			r.move.Text = d.move or d.line
			r.move.Position, r.move.Size = UDim2.fromOffset(82, 6), UDim2.fromOffset(170, 22)
			r.target.Text = d.target or ""
			r.note.Position, r.note.Size = UDim2.fromOffset(82, 68), UDim2.fromOffset(260, 16)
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
				mini.AnchorPoint, mini.Position = Vector2.new(1, 0.5), UDim2.new(1, -10, 0.5, 0)
			end
		end
		r.check.Visible = planned and not press and not review
		if tile then
			r.check.AnchorPoint, r.check.Position, r.check.Size =
				Vector2.new(1, 1), UDim2.new(1, 5, 1, 5), UDim2.fromOffset(20, 20)
		elseif mini then -- the tick on the mini's corner
			r.check.AnchorPoint, r.check.Position, r.check.Size =
				Vector2.new(0.5, 0.5), UDim2.new(1, -10, 0.5, -20), UDim2.fromOffset(20, 20)
		else
			r.check.AnchorPoint, r.check.Position, r.check.Size =
				Vector2.new(1, 0.5), UDim2.new(1, -12, 0.5, 0), UDim2.fromOffset(28, 28)
		end
		r.ko.Visible = fallen and not press
		r.ko.Position = if tile
			then UDim2.fromScale(0.5, 0.5)
			elseif review then UDim2.fromOffset(40, 46) -- on the portrait's middle
			else UDim2.fromOffset(72, 34)

		local planning = d.state == "planning" and not press
		local ring = planning or (press and lit)
		r.edge.Visible = ring
		r.ring.Color = if press and d.hitBy then C.bad else C.gold
		r.ring.Thickness = if press then 4 else 3
		if planning then
			r.pulse:Play()
		else
			r.pulse:Pause()
			r.ring.Transparency = 0
		end
		r.card.LayoutOrder = d.slot
	end

	-- The team panel's size and the summary's place from the rows it holds.
	local function placeTeam()
		local tile = small or mode == "press"
		local review = mode == "review" and not tile
		RumbleArt.surface(team, not tile)
		teamHead.Visible = not tile
		team.Position = if small then UDim2.fromOffset(6, 6) else UDim2.fromOffset(16, 16)
		teamList.Position = if tile then UDim2.fromOffset(0, 0) else UDim2.fromOffset(12, 48)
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
			team.Size = UDim2.fromOffset(if review then 420 else 360, 48 + h + 14)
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
		table.clear(rows)
		shown = {}
		sum.Visible = false
		placeTeam()
	end

	local function compact(phone: boolean)
		small = phone
		plan(shown, mode)
		if lastStage then
			stage(lastStage :: Stage)
		end
	end

	placeTeam()
	return {
		pill = pill,
		team = team,
		battle = function(_b: any)
			reset()
		end,
		stage = stage,
		plan = plan,
		summary = summary,
		compact = compact,
		reset = reset,
	}
end

return RumblePlan
