--!strict
-- Rumble Turns' boards (STATION-258 and 263, decisions 0163 and 0164; SHANNON 2026-12-07's general menu): the stage
-- pill at the top, YOUR CHAIN while planning (SHANNON: "your projected chain as a breakdown of each QTE and the
-- predicted score and damage youll get"), and the press strip down the left while a turn plays (a tile a team
-- animal, the one pressing lit). YOUR CHAIN is a panel top-left on a desk: the turn's steps in play order, each with
-- its presses' kinds, a card's need and whether it fires, and the forecast's score and damage or healing, then
-- PREDICTED; on a phone it is one line under the pill (each step's presses as boxes in its suit, the score and the
-- damage). The pill and YOUR CHAIN are drawn in board px in a scaled frame of their own (as RumbleMenu's), the strip
-- in design units. A strip tile is made once a team slot for the battle, with its portrait, and only re-laid after,
-- so a redraw makes no ViewportFrame. Display only: HudRumble decides.
--
-- API (side 1 is the team):
--   RumblePlan.new(layer): Board
--   board.pill, board.team       the stage pill (in the scaled frame; HudRumble's film title reads its bottom) and the
--                                press strip (in `layer`)
--   board.battle(b)              a new battle: forgets the last one's tiles (the next `plan` makes them)
--   board.stage(s)               "Level 1/10 · Wave 1/2 · Turn 1", the stamina icon, "left/cap", "−spent" (berry) and
--                                "+back" (leaf), and a pip a point of `cap`, gold up to `left`; a phone shows
--                                "Level 1 · Wave 1/2 · Turn 1" (no "Level" when it would pass 340) and no pips or "/cap"
--   board.plan(rows?)            the press strip (rows in team order, the `active` one lit, `hitBy` ringed berry, a
--                                fallen one faded); nil hides it (planning)
--   board.chain(v?)              YOUR CHAIN: "n presses · about s", a row a ChainRow (its disc, RUMBLE!'s or a
--                                combo's icon; the name in its suit and what it is; a box a press with its kind's
--                                icon, a move card's extras and a card's gold-edged; a card's "★need" and whether it
--                                fires; "+score", damage or healing), then PREDICTED "+gain" in `v.colour` (the meter's
--                                next rank's colour, never its name), the damage and the healing; `v.note` alone for an
--                                empty plan. Rows shrink to fit, never scroll. New boxes pop in, the gain counts to its
--                                new value. nil hides it and forgets the count, so a new turn pops again from 0
--   board.compact(phone, k, W, H)   the layout: k board px a design unit (the scaled frame), W x H the HUD root
--   board.reset()                the battle closed: every tile gone, YOUR CHAIN hidden

local GuiService = game:GetService("GuiService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Style = require(script.Parent:WaitForChild("Style"))
local Portrait = require(script.Parent:WaitForChild("Portrait"))
local RumbleArt = require(script.Parent:WaitForChild("RumbleArt"))

local C = Style.C
local WHITE = Color3.new(1, 1, 1)
local PIP_OFF = Color3.fromRGB(233, 214, 174)
local CENTRE_Y = Enum.VerticalAlignment.Center
local POP = TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local COUNT = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SIZES_PHONE: { number } = { 10, 8, 6 } -- the phone line's box, shrinking until the line fits

export type PlanRow = {
	slot: number,
	name: string,
	asset: string,
	rainbow: boolean?,
	hp: number,
	maxHp: number,
	state: string, -- "fallen" | "planned"
	active: boolean?,
	hitBy: boolean?,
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
-- A step of the turn as it would play (RumbleRules.forecast's row and its RumbleRules.presses segment).
export type ChainRow = {
	kind: string, -- "rumble" | "item" | "move" | "guard" | "card" | "combo"
	n: number, -- its animal's team slot (the order disc); 0 for RUMBLE! and a combo
	name: string?, -- the animal's name, in `colour`
	colour: Color3, -- its suit's (a combo gold, RUMBLE! purple)
	what: string, -- "Maul", "★★ Solar Pounce", "RUMBLE!", "Pods → Flamingo", "COMBO ★★ (Lion, Rhino)"
	presses: { string }, -- its press kinds in order: "tap" | "stop" | "combo" | "mash"
	extra: number?, -- of `presses`, the last ones a move card adds (gold-edged)
	need: number?, -- a card's need
	state: string?, -- a card's "fires" | "wasted" | "comes back"
	score: number?, -- its meter gain (nil: no forecast, as when the rules refuse the plan)
	damage: number,
	heal: number,
}
export type Chain = {
	rows: { ChainRow },
	presses: number,
	seconds: number,
	gain: number,
	damage: number,
	heal: number,
	colour: Color3, -- the meter's next rank's
	note: string?,
}
export type Board = {
	pill: Frame,
	team: Frame,
	battle: (b: any) -> (),
	stage: (s: Stage) -> (),
	plan: (rows: { PlanRow }?) -> (),
	chain: (v: Chain?) -> (),
	compact: (phone: boolean, k: number, W: number, H: number) -> (),
	reset: () -> (),
}

type Row = { card: Frame, edge: Frame, ring: UIStroke, pic: ViewportFrame, order: TextLabel, tag: TextLabel }

local RumblePlan = {}

local function width(s: string, size: number): number
	return TextService:GetTextSize(s, size, Enum.Font.FredokaOne, Vector2.new(4000, 200)).X
end

local function frame(parent: Instance, name: string): Frame
	local f = Instance.new("Frame")
	f.Name, f.BackgroundTransparency, f.BorderSizePixel = name, 1, 0
	f.Parent = parent
	return f
end

-- A horizontal list as wide as what it holds, centred on its height.
local function strip(parent: Instance, gap: number): Frame
	local f = frame(parent, "Strip")
	f.AutomaticSize = Enum.AutomaticSize.X
	Style.list(f, gap, true).VerticalAlignment = CENTRE_Y
	return f
end

local function words(parent: Instance, size: number, colour: Color3, small: boolean?): TextLabel
	local l = if small
		then Style.small(parent, "", size, colour, UDim2.fromOffset(0, size + 4))
		else Style.text(parent, "", size, colour, UDim2.fromOffset(0, size + 4))
	l.AutomaticSize, l.TextWrapped = Enum.AutomaticSize.X, false
	return l
end

-- A ring just outside a tile for the animal pressing (gold) or the one a dodge is aimed at (berry).
local function edge(card: Frame): (Frame, UIStroke)
	local f = frame(card, "Edge")
	f.Visible, f.ZIndex = false, 3
	f.Position, f.Size = UDim2.fromOffset(-4, -4), UDim2.new(1, 8, 1, 8)
	Style.round(f, 17)
	return f, Style.stroke(f, C.gold, 4)
end

-- A chain-bar piece: a fixed-size slot holding a frame that can pop (a UIScale on a list child would re-lay the list).
local function slot(parent: Instance, size: number, order: number): (Frame, Frame)
	local s = frame(parent, "Slot")
	s.Size, s.LayoutOrder = UDim2.fromOffset(size, size), order
	local inner = frame(s, "Piece")
	inner.AnchorPoint, inner.Position, inner.Size =
		Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1)
	return s, inner
end

-- A press box: an edge (ink, or gold for a card's) round its fill, and the board's shade along its bottom.
local function pressBox(inner: Frame, size: number, fill: Color3, rim: Color3, faded: boolean)
	local r = math.max(3, size / 4)
	inner.BackgroundColor3, inner.BackgroundTransparency = rim, if faded then 0.5 else 0
	Style.round(inner, r)
	local f = Style.frame(inner, UDim2.new(1, -4, 1, -4), fill)
	f.Position, f.BackgroundTransparency = UDim2.fromOffset(2, 2), if faded then 0.5 else 0
	Style.round(f, math.max(1, r - 2))
	f.ClipsDescendants = true
	local shade = Style.frame(f, UDim2.new(1, 0, 0, math.min(3, size / 4)), C.ink)
	shade.AnchorPoint, shade.Position, shade.BackgroundTransparency = Vector2.new(0, 1), UDim2.fromScale(0, 1), 0.82
end

-- A numbered disc: ink with sand digits for a move, gold with ink digits for a card.
local function disc(inner: Frame, n: number, gold: boolean)
	inner.BackgroundColor3, inner.BackgroundTransparency = if gold then C.gold else C.ink, 0
	Style.round(inner, 99)
	if gold then
		Style.stroke(inner, C.ink, 1.5)
	end
	local l = Style.small(inner, tostring(n), 12, if gold then C.ink else C.sand, UDim2.fromScale(1, 1))
	l.TextXAlignment, l.TextWrapped = Enum.TextXAlignment.Center, false
end

function RumblePlan.new(layer: Frame): Board
	local small = false
	local k, W = 1, 1280
	local F, Fh = W / k, 720

	-- the board's own scaled frame: board px inside, k design units a px
	local root = frame(layer, "RumbleBoard")
	root.Size = UDim2.fromScale(1, 1)
	local scale = Instance.new("UIScale")
	scale.Parent = root

	-- the stage pill
	local pill = frame(root, "RumbleStage")
	RumbleArt.piece(pill, "tab")
	local pillRow = strip(pill, 10)
	pillRow.AnchorPoint, pillRow.Position = Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0.5, -2)
	pillRow.Size, pillRow.ZIndex = UDim2.fromOffset(0, 24), 1
	local where = words(pillRow, 19, C.ink)
	where.LayoutOrder = 1
	local stam = strip(pillRow, 3)
	stam.LayoutOrder, stam.Size = 2, UDim2.fromOffset(0, 24)
	local bolt = RumbleArt.icon(stam, "stamina", 19)
	bolt.LayoutOrder = 1
	local left = words(stam, 19, C.ink)
	left.LayoutOrder = 2
	local spent = words(stam, 15, C.bad, true)
	spent.LayoutOrder = 3
	local back = words(stam, 15, C.good, true)
	back.LayoutOrder = 4
	local pipRow = strip(pillRow, 2)
	pipRow.LayoutOrder, pipRow.Size = 3, UDim2.fromOffset(0, 14)
	local pips: { Frame } = {}
	local lastStage: Stage? = nil

	-- YOUR CHAIN on a desk: a cream panel top-left, a row a step, PREDICTED at its foot
	local panel = frame(root, "RumbleChain")
	panel.Visible, panel.Position = false, UDim2.fromOffset(16, 76)
	RumbleArt.piece(panel, "panel")
	local head = words(panel, 18, C.ink)
	head.Text, head.Position, head.ZIndex = "YOUR CHAIN", UDim2.fromOffset(14, 9), 1
	local timeLine = words(panel, 13, C.muted, true)
	timeLine.AnchorPoint, timeLine.Position, timeLine.ZIndex = Vector2.new(1, 0), UDim2.new(1, -14, 0, 12), 1
	local rowsFrame = frame(panel, "Rows")
	rowsFrame.Position = UDim2.fromOffset(12, 38)
	Style.list(rowsFrame, 3)
	local note = words(panel, 14, C.muted, true)
	note.Position, note.ZIndex = UDim2.fromOffset(14, 40), 1
	local foot = frame(panel, "Foot")
	foot.AnchorPoint, foot.Position, foot.Size = Vector2.new(0, 1), UDim2.new(0, 14, 1, -8), UDim2.new(1, -28, 0, 30)
	local footWords = strip(foot, 6)
	footWords.Size = UDim2.fromOffset(0, 30)
	local predicted = words(footWords, 15, C.ink)
	predicted.Text, predicted.LayoutOrder, predicted.ZIndex = "PREDICTED", 1, 1
	local perfect = words(footWords, 12, C.muted, true)
	perfect.Text, perfect.LayoutOrder, perfect.ZIndex = "if every press is Perfect", 2, 1
	local totals = strip(foot, 4)
	totals.AnchorPoint, totals.Position, totals.Size = Vector2.new(1, 0), UDim2.fromScale(1, 0), UDim2.fromOffset(0, 30)
	local bestIcon = RumbleArt.icon(totals, "best", 18)
	bestIcon.LayoutOrder = 1
	local bestN = words(totals, 20, C.gold)
	bestN.Text, bestN.LayoutOrder, bestN.ZIndex = "+0", 2, 1
	Style.stroke(bestN, C.ink, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	local dmgIcon = RumbleArt.icon(totals, "damage", 16)
	dmgIcon.LayoutOrder = 3
	local dmgN = words(totals, 15, C.ink)
	dmgN.LayoutOrder, dmgN.ZIndex = 4, 1
	local healIcon = RumbleArt.icon(totals, "heal", 16)
	healIcon.LayoutOrder = 5
	local healN = words(totals, 15, C.ink)
	healN.LayoutOrder, healN.ZIndex = 6, 1

	-- YOUR CHAIN on a phone: one line under the pill, each step's presses as boxes in its suit, the score, the damage
	local line = frame(root, "RumbleChainLine")
	line.Visible = false
	RumbleArt.piece(line, "tab")
	local segs = frame(line, "Segments")
	-- (a chain too long even for the "×n" form is cut short of the score, never drawn over it)
	segs.ZIndex, segs.ClipsDescendants = 1, true
	Style.list(segs, 6, true).VerticalAlignment = CENTRE_Y
	local lineNote = words(line, 12, C.muted, true)
	lineNote.AnchorPoint, lineNote.Position, lineNote.ZIndex = Vector2.new(0, 0.5), UDim2.new(0, 10, 0.5, -1), 1
	local lineEnd = strip(line, 3)
	lineEnd.AnchorPoint, lineEnd.Position, lineEnd.Size =
		Vector2.new(1, 0.5), UDim2.new(1, -10, 0.5, -1), UDim2.fromOffset(0, 20)
	local lineBest = RumbleArt.icon(lineEnd, "best", 14)
	lineBest.LayoutOrder = 1
	local lineN = words(lineEnd, 14, C.gold)
	lineN.Text, lineN.LayoutOrder, lineN.ZIndex = "+0", 2, 1
	Style.stroke(lineN, C.ink, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	local lineDmgIcon = RumbleArt.icon(lineEnd, "damage", 14)
	lineDmgIcon.LayoutOrder = 3
	local lineDmg = words(lineEnd, 13, C.ink)
	lineDmg.LayoutOrder, lineDmg.ZIndex = 4, 1

	local counter = Instance.new("NumberValue")
	local counting: Tween? = nil
	local shown, count = 0, 0 -- the gain on screen (the count's start), pieces drawn last time (the pops)
	local lastChain: Chain? = nil
	counter.Changed:Connect(function(v: number)
		shown = v
		bestN.Text = `+{math.floor(v + 0.5)}`
		lineN.Text = bestN.Text
	end)

	-- the press strip
	local team = frame(layer, "RumblePlan")
	team.Visible = false
	local teamLayout = Style.list(team, 6)
	local rows: { [number]: Row } = {}
	local listed: { PlanRow } = {}

	local function newRow(d: PlanRow): Row
		local card = RumbleArt.slot(team, UDim2.fromOffset(64, 64))
		card.Name = `Slot{d.slot}`
		local e, ring = edge(card)
		local pic = Portrait.new(card, d.asset, {
			size = UDim2.fromOffset(52, 52),
			background = C.cardHi,
			zoom = 0.9,
			rainbow = d.rainbow,
		})
		pic.ZIndex, pic.BackgroundTransparency = 1, 1 -- the animal stands in the slot's recess
		local order = Style.text(card, "", 14, C.ink, UDim2.fromOffset(24, 24))
		order.Name, order.BackgroundColor3, order.BackgroundTransparency = "Order", C.sand, 0
		order.Position, order.TextXAlignment, order.ZIndex = UDim2.fromOffset(-7, -7), Enum.TextXAlignment.Center, 4
		Style.round(order, 14)
		Style.stroke(order, C.ink, 2)
		local tag = Style.small(card, "", 12, WHITE, UDim2.new(1, 0, 0, 14))
		tag.AnchorPoint, tag.Position = Vector2.new(0, 1), UDim2.new(0, 0, 1, -3)
		tag.TextXAlignment, tag.TextWrapped, tag.TextTruncate, tag.ZIndex =
			Enum.TextXAlignment.Center, false, Enum.TextTruncate.AtEnd, 4
		tag.TextStrokeColor3, tag.TextStrokeTransparency = C.ink, 0
		return { card = card, edge = e, ring = ring, pic = pic, order = order, tag = tag }
	end

	local function layRow(r: Row, d: PlanRow)
		local fallen = d.state == "fallen"
		local lit = d.active == true or d.hitBy == true -- the press's animal, or the one a dodge is aimed at
		local s = if small then (if lit then 60 else 48) else (if lit then 84 else 64)
		r.card.Size, r.card.LayoutOrder = UDim2.fromOffset(s, s), d.slot
		RumbleArt.fade(r.card, if fallen then 0.45 elseif not lit then 0.35 else 0)
		r.pic.ImageTransparency = if fallen or not lit then 0.45 else 0
		local inset = if small then 6 else 8 -- the slot's painted rim shows round it
		r.pic.Position, r.pic.Size = UDim2.fromOffset(inset, inset), UDim2.new(1, -2 * inset, 1, -2 * inset)
		r.order.Text = tostring(d.slot) -- numbered by team slot, the order the animals act in
		r.tag.Visible = not small
		r.tag.Text = (string.match(d.name, "(%S+)$") or d.name) .. (if d.active then " (active)" else "")
		r.edge.Visible = lit
		r.ring.Color = if d.hitBy then C.bad else C.gold
	end

	local function placeTeam()
		team.Position = if small then UDim2.fromOffset(6, 6) else UDim2.fromOffset(16, 16)
		local h, w = 0, 0
		for _, d in listed do
			local r = rows[d.slot]
			if r then
				h += r.card.Size.Y.Offset + teamLayout.Padding.Offset
				w = math.max(w, r.card.Size.X.Offset)
			end
		end
		team.Size = UDim2.fromOffset(w, math.max(0, h - teamLayout.Padding.Offset))
	end

	local function plan(list: { PlanRow }?)
		team.Visible = list ~= nil
		if list == nil then
			return
		end
		listed = list
		for _, d in list do
			local r = rows[d.slot] or newRow(d)
			rows[d.slot] = r
			layRow(r, d)
		end
		placeTeam()
	end

	local function stage(s: Stage)
		lastStage = s
		local size = if small then 14 else 19
		local text = if small
			then `Level {s.level} · Wave {s.wave}/{s.waves} · Turn {s.turn}`
			else `Level {s.level}/{s.levels} · Wave {s.wave}/{s.waves} · Turn {s.turn}`
		local tiny = if small then 12 else 15
		left.Text = if small then tostring(s.left) else `{s.left}/{s.cap}`
		spent.Text, spent.Visible = `−{s.spent}`, s.spent > 0
		back.Text, back.Visible = `+{s.back}`, s.back > 0
		local stamW = size
			+ 3
			+ width(left.Text, size)
			+ (if s.spent > 0 then 3 + width(spent.Text, tiny) else 0)
			+ (if s.back > 0 then 3 + width(back.Text, tiny) else 0)
		if small and width(text, size) + 10 + stamW + 24 > 340 then -- no room beside the phone's top Admin
			text = `Wave {s.wave}/{s.waves} · Turn {s.turn}`
		end
		where.Text, where.TextSize, where.Size = text, size, UDim2.fromOffset(0, size + 4)
		left.TextSize, left.Size = size, UDim2.fromOffset(0, size + 4)
		bolt.Size = UDim2.fromOffset(size, size)
		for _, l in { spent, back } do
			l.TextSize, l.Size = tiny, UDim2.fromOffset(0, tiny + 4)
		end
		while #pips < s.cap do -- an ink pip round its fill (a UIStroke would draw outside the 9 x 14)
			local p = Style.frame(pipRow, UDim2.fromOffset(9, 14), C.ink)
			p.LayoutOrder = #pips + 1
			Style.round(p, 3)
			local fill = Style.frame(p, UDim2.new(1, -4, 1, -4), C.gold)
			fill.Name, fill.Position = "Fill", UDim2.fromOffset(2, 2)
			Style.round(fill, 2)
			table.insert(pips, p)
		end
		while #pips > s.cap do
			(table.remove(pips) :: Frame):Destroy()
		end
		for n, p in pips do
			(p:FindFirstChild("Fill") :: Frame).BackgroundColor3 = if n <= s.left then C.gold else PIP_OFF
		end
		pipRow.Visible = not small and s.cap > 0
		local w = width(text, size) + 10 + stamW + (if pipRow.Visible then 10 + s.cap * 11 - 2 else 0) + 24
		if small then
			pill.Size = UDim2.fromOffset(w, 38)
			pill.Position = UDim2.fromOffset(math.min(W / 2 - w / 2, W - 274 - w), 6) -- clear of the top Admin
		else
			w = math.max(520, w)
			pill.Size, pill.Position = UDim2.fromOffset(w, 48), UDim2.fromOffset(F / 2 - w / 2, 10)
		end
	end

	local function calm(): boolean
		return GuiService.ReducedMotionEnabled
	end

	local function chain(v: Chain?)
		lastChain = v
		if v == nil then
			panel.Visible, line.Visible, shown, count = false, false, 0, 0
			if counting then
				(counting :: Tween):Cancel()
			end
			counter.Value = 0
			return
		end
		panel.Visible, line.Visible = not small, small
		Style.clear(rowsFrame)
		Style.clear(segs)
		local target = math.floor(v.gain + 0.5)
		local dmg, heal = math.floor(v.damage + 0.5), math.floor(v.heal + 0.5)
		bestN.TextColor3, lineN.TextColor3 = v.colour, v.colour

		-- the pieces, popping in past last time's count
		local pieces = 0
		local function piece(parent: Instance, s: number, order: number): Frame
			pieces += 1
			local _, inner = slot(parent, s, order)
			if pieces > count and not calm() then
				local pop = Instance.new("UIScale")
				pop.Scale, pop.Parent = 0, inner
				local t = TweenService:Create(pop, POP, { Scale = 1 })
				task.delay((pieces - count - 1) * 0.02, function()
					t:Play()
				end)
			end
			return inner
		end

		if not small then
			local n = #v.rows
			-- at most 280 tall: clear of the keys hint over the team panel and of the submenus' box (HudRumble's
			-- layout), shrinking its rows rather than scrolling
			local most = math.max(160, math.min(280, Fh - 440))
			local h = if n > 0 then math.clamp(math.floor((most - 84 - (n - 1) * 3) / n), 18, 30) else 0
			local s, ts = math.max(12, h - 8), if h >= 24 then 14 else 12
			local pw = math.min(560, F - 32)
			local who = if pw >= 500 then 176 else 140
			for i, r in v.rows do
				local f = frame(rowsFrame, "Row")
				f.LayoutOrder, f.Size = i, UDim2.new(1, 0, 0, h)
				local d = math.min(h - 4, 22)
				local mark = frame(f, "Mark")
				mark.AnchorPoint, mark.Position, mark.Size =
					Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5), UDim2.fromOffset(d, d)
				if r.kind == "rumble" or r.kind == "combo" then
					RumbleArt.icon(mark, if r.kind == "rumble" then "rumble" else "combostars", d).Size =
						UDim2.fromScale(1, 1)
				else
					disc(mark, r.n, r.kind == "card")
				end
				-- the name in its suit (a shade darker: gold and sky are pale on the cream), then what it is
				local tint = `<font color="#{r.colour:Lerp(C.ink, 0.25):ToHex()}">`
				local what = (string.gsub(r.what, "[<>&]", { ["<"] = "&lt;", [">"] = "&gt;", ["&"] = "&amp;" }))
				local l = Style.text(f, "", ts, C.ink, UDim2.fromOffset(who, h))
				l.Position, l.RichText, l.TextWrapped, l.TextTruncate =
					UDim2.fromOffset(d + 6, 0), true, false, Enum.TextTruncate.AtEnd
				l.Text = if r.name then `{tint}{r.name}</font> · {what}` else `{tint}{what}</font>`
				local boxes = strip(f, 3)
				boxes.AnchorPoint, boxes.Position, boxes.Size =
					Vector2.new(0, 0.5), UDim2.new(0, d + 12 + who, 0.5, 0), UDim2.fromOffset(0, h)
				local extra, faded = r.extra or 0, r.state == "wasted" or r.state == "comes back"
				for b, kind in r.presses do
					local inner = piece(boxes, s, b)
					pressBox(
						inner,
						s,
						WHITE,
						if r.kind == "card" or b > #r.presses - extra then C.gold else C.ink,
						faded
					)
					local ic = RumbleArt.icon(inner, kind, s - 6)
					ic.AnchorPoint, ic.Position, ic.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), 2
					ic.ImageTransparency = if faded then 0.5 else 0
				end
				if r.need then
					local flag = words(boxes, 12, if r.state == "wasted" then C.bad else C.muted, true)
					flag.Text, flag.LayoutOrder = `★{r.need} · {r.state or ""}`, 99
				end
				-- its score, then its damage or healing
				local right = strip(f, 4)
				right.AnchorPoint, right.Position, right.Size =
					Vector2.new(1, 0.5), UDim2.fromScale(1, 0.5), UDim2.fromOffset(0, h)
				local score = if r.score then math.floor(r.score + 0.5) else 0
				local amount = math.floor((if r.heal >= 0.5 then r.heal else r.damage) + 0.5)
				local function pair(key: string, text: string, colour: Color3, order: number)
					RumbleArt.icon(right, key, ts + 2).LayoutOrder = order
					local t = words(right, ts, colour)
					t.Text, t.LayoutOrder, t.ZIndex = text, order + 1, 1
				end
				if score ~= 0 then
					pair("best", if score < 0 then `−{-score}` else `+{score}`, C.ink, 1)
				end
				if amount > 0 then
					local healing = r.heal >= 0.5
					pair(if healing then "heal" else "damage", (if healing then "+" else "") .. amount, C.muted, 3)
				end
			end
			local listH = if n > 0 then n * h + (n - 1) * 3 else 0
			rowsFrame.Size = UDim2.new(1, -24, 0, listH)
			note.Text, note.Visible, foot.Visible = v.note or "", n == 0, n > 0
			local secs = math.floor(v.seconds + 0.5)
			timeLine.Text = if v.presses > 0
				then `{v.presses} {if v.presses == 1 then "press" else "presses"} · about {secs} s`
				else ""
			dmgN.Text, healN.Text = tostring(dmg), `+{heal}`
			dmgIcon.Visible, dmgN.Visible, healIcon.Visible, healN.Visible = dmg > 0, dmg > 0, heal > 0, heal > 0
			panel.Size = UDim2.fromOffset(pw, if n > 0 then 38 + listH + 46 else 70)
		else
			local list: { ChainRow } = {} -- the steps with presses
			for _, r in v.rows do
				if #r.presses > 0 then
					table.insert(list, r)
				end
			end
			local rightW = 17 + width(`+{target}`, 14) + (if dmg > 0 then 20 + width(tostring(dmg), 13) else 0)
			local most = W - 372 -- (clear of the phone's top Admin and LEAVE)
			local least = math.min(340, most)
			local room = most - (10 + 8 + rightW + 10)
			local function need(size: number, short: boolean): number
				local total = 0
				for i, r in list do
					total += (if short then size + 2 + width(`×{#r.presses}`, 12) else #r.presses * (size + 2)) + (if i
							> 1
						then 6
						else 0)
				end
				return total
			end
			local size, short = SIZES_PHONE[#SIZES_PHONE], true
			for _, s in SIZES_PHONE do
				if need(s, false) <= room then
					size, short = s, false
					break
				end
			end
			lineNote.Text = v.note or "no presses"
			local used = if #list > 0 then need(size, short) else width(lineNote.Text, 12)
			local w = math.clamp(10 + used + 8 + rightW + 10, least, math.max(least, most))
			line.Size, line.Position = UDim2.fromOffset(w, 30), UDim2.fromOffset(F / 2 - w / 2, 56)
			segs.Position, segs.Size = UDim2.fromOffset(10, 0), UDim2.new(0, math.max(0, w - rightW - 28), 1, -2)
			segs.Visible, lineNote.Visible = #list > 0, #list == 0
			lineDmgIcon.Visible, lineDmg.Visible, lineDmg.Text = dmg > 0, dmg > 0, tostring(dmg)
			for i, r in list do
				local seg = strip(segs, 2)
				seg.LayoutOrder, seg.Size = i, UDim2.fromOffset(0, 16)
				local extra, faded = r.extra or 0, r.state == "wasted" or r.state == "comes back"
				for b = 1, if short then 1 else #r.presses do
					local gold = r.kind == "card" or b > #r.presses - extra
					pressBox(piece(seg, size, b), size, r.colour, if gold then C.gold else C.ink, faded)
				end
				if short then
					local times = words(seg, 12, C.ink, true)
					times.Text, times.LayoutOrder = `×{#r.presses}`, 999
				end
			end
		end
		count = pieces

		-- the predicted gain counts to its new value
		if counting then
			(counting :: Tween):Cancel()
		end
		if calm() or shown == target then
			counter.Value = target
		else
			local t = TweenService:Create(counter, COUNT, { Value = target })
			counting = t
			t:Play()
		end
	end

	local function reset()
		for _, r in rows do
			r.card:Destroy()
		end
		table.clear(rows)
		listed = {}
		team.Visible = false
		chain(nil)
	end

	local function compact(phone: boolean, scaleBy: number, w: number, h: number)
		small, k, W = phone, scaleBy, w
		F, Fh = W / k, h / k
		root.Size, scale.Scale = UDim2.fromScale(1 / k, 1 / k), k
		plan(if team.Visible then listed else nil)
		if lastStage then
			stage(lastStage :: Stage)
		end
		if lastChain then
			chain(lastChain)
		end
	end

	return {
		pill = pill,
		team = team,
		battle = function(_b: any)
			reset()
		end,
		stage = stage,
		plan = plan,
		chain = chain,
		compact = compact,
		reset = reset,
	}
end

return RumblePlan
