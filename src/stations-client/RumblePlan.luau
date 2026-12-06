--!strict
-- Rumble Turns' boards (STATION-258 and 263, decisions 0163 and 0164; the HUD design board, P2): the stage pill at the
-- top, the chain bar under it while planning (SHANNON's "bar that shows you your potential max score": the turn's
-- presses as planned and BEST, the most the meter can gain), and the press strip down the left while a turn plays (a
-- tile a team animal, the one pressing lit). YOUR TEAM'S PLAN is gone while planning: the command box shows the plan.
-- The pill and the bar are drawn in board px in a scaled frame of their own (as RumbleMenu's), the strip in design
-- units. A strip tile is made once a team slot for the battle, with its portrait, and only re-laid after, so a redraw
-- makes no ViewportFrame. Display only: HudRumble decides.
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
--   board.chain(v?)              the chain bar: "CHAIN n", a segment a RumbleRules.presses segment (RUMBLE!'s icon; a
--                                move's numbered disc and a box a press in its suit, a move card's extras gold-edged,
--                                Guard a shield; a card's gold disc, sand boxes and its "★need" flag, faded and berry
--                                when wasted), then BEST "+n" in `v.colour` (the meter's next rank's colour, never its
--                                name). New boxes pop in, BEST counts to its new value. nil hides it and forgets the
--                                count, so a new turn's boxes pop again and BEST counts from 0
--   board.compact(phone, k, W, H)   the layout: k board px a design unit (the scaled frame), W x H the HUD root
--   board.reset()                the battle closed: every tile gone, the bar hidden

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
local SIZES: { number } = { 13, 11, 9, 7 } -- a chain box, shrinking until the bar fits
local SIZES_PHONE: { number } = { 10, 8, 6 }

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
export type ChainSeg = {
	kind: string, -- "rumble" | "move" | "power"
	n: number, -- the animal's team slot (its disc); 0 for RUMBLE!
	colour: Color3?, -- a move's suit colour (nil for power and rumble)
	boxes: number, -- presses (a move's own, plus `extra`)
	extra: number?, -- of `boxes`, a move card's extra presses (gold edge)
	need: number?, -- a power card's need
	wasted: boolean?, -- a power card the all-Perfect chain does not reach
}
export type Chain = { segs: { ChainSeg }, total: number, best: number, colour: Color3, note: string? }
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
	local F = W / k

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

	-- the chain bar
	local bar = frame(root, "RumbleChain")
	bar.Visible = false
	RumbleArt.piece(bar, "tab")
	local chainWord = words(bar, 13, C.ink)
	chainWord.AnchorPoint, chainWord.Position, chainWord.ZIndex = Vector2.new(0, 0.5), UDim2.new(0, 10, 0.5, -1), 1
	local chainPhone = strip(bar, 2)
	chainPhone.AnchorPoint, chainPhone.Position = Vector2.new(0, 0.5), UDim2.new(0, 10, 0.5, -1)
	chainPhone.Size, chainPhone.ZIndex = UDim2.fromOffset(0, 16), 1
	local chainIcon = Style.icon(chainPhone, "boon_chain", 14)
	chainIcon.LayoutOrder = 1
	local chainN = words(chainPhone, 12, C.ink)
	chainN.LayoutOrder = 2
	local segs = frame(bar, "Segments")
	-- (a chain too long even for the "×n" form is cut 18 short of BEST, never drawn over it)
	segs.ZIndex, segs.ClipsDescendants = 1, true
	Style.list(segs, 8, true).VerticalAlignment = CENTRE_Y
	local note = words(bar, 12, C.muted, true)
	note.AnchorPoint, note.ZIndex = Vector2.new(0, 0.5), 1
	local best = strip(bar, 4)
	best.AnchorPoint, best.Position, best.Size =
		Vector2.new(1, 0.5), UDim2.new(1, -10, 0.5, -1), UDim2.fromOffset(0, 24)
	local bestIcon = RumbleArt.icon(best, "best", 18)
	bestIcon.LayoutOrder = 1
	local bestWord = words(best, 12, C.muted, true)
	bestWord.Text, bestWord.LayoutOrder = "BEST", 2
	local bestN = words(best, 17, C.gold)
	bestN.Text, bestN.LayoutOrder = "+0", 3
	Style.stroke(bestN, C.ink, 2).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	local counter = Instance.new("NumberValue")
	local counting: Tween? = nil
	local shown, count = 0, 0 -- BEST on screen (the count's start), pieces drawn last time (the pops)
	local lastChain: Chain? = nil
	counter.Changed:Connect(function(v: number)
		shown = v
		bestN.Text = `+{math.floor(v + 0.5)}`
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
			bar.Visible, shown, count = false, 0, 0
			if counting then
				(counting :: Tween):Cancel()
			end
			counter.Value = 0
			return
		end
		bar.Visible = true
		Style.clear(segs)
		local any = false
		for _, s in v.segs do
			any = any or s.boxes > 0
		end
		-- the room the segments get: the bar's widest less its words
		local h = if small then 30 else 38
		local most = if small then W - 372 else math.min(860, 2 * ((W - 292) / k - F / 2))
		local least = math.min(if small then 340 else 520, most)
		local target = math.floor(v.best + 0.5)
		local leftW = if small then 16 + width(tostring(v.total), 12) else width(`CHAIN {v.total}`, 13)
		local rightW = if small
			then 18 + width(`+{target}`, 14) + 8
			else 22 + width("BEST", 12) + 4 + width(`+{target}`, 17) + 8
		local room = most - (10 + leftW + 8 + 8 + rightW + 10)
		local function need(size: number, short: boolean): number
			local total = 0
			for i, s in v.segs do
				local w = 16
				if s.kind ~= "rumble" then
					if s.boxes == 0 then
						w += 14
					elseif short then
						w += 4 + size + width(`×{s.boxes}`, 12)
					else
						w += 2 + s.boxes * (size + 2)
						if s.kind == "power" and s.need then
							w += 2 + width(`★{s.need}`, 12)
						end
					end
				end
				total += w + (if i > 1 then 8 else 0)
			end
			return total
		end
		local sizes: { number } = if small then SIZES_PHONE else SIZES
		local size, short = sizes[#sizes], true
		for _, s in sizes do
			if need(s, false) <= room then
				size, short = s, false
				break
			end
		end
		local used = if any then need(size, short) else width(v.note or "", 12)
		local w = math.clamp(10 + leftW + 8 + used + 8 + rightW + 10, least, math.max(least, most))
		bar.Size, bar.Position = UDim2.fromOffset(w, h), UDim2.fromOffset(F / 2 - w / 2, if small then 56 else 62)
		chainWord.Visible, chainPhone.Visible = not small, small
		chainWord.Text, chainN.Text = `CHAIN {v.total}`, tostring(v.total)
		local x = 10 + leftW + 8
		segs.Position, segs.Size = UDim2.fromOffset(x, 0), UDim2.new(0, math.max(0, w - x - rightW - 18), 1, -2)
		segs.Visible, note.Visible = any, not any
		note.Text, note.Position = v.note or "", UDim2.new(0, x, 0.5, -1)
		bestWord.Visible = not small
		bestIcon.Size = if small then UDim2.fromOffset(14, 14) else UDim2.fromOffset(18, 18)
		bestN.TextSize, bestN.Size = if small then 14 else 17, UDim2.fromOffset(0, (if small then 14 else 17) + 4)
		bestN.TextColor3 = v.colour

		-- the segments, popping in each piece past last time's count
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
		if any then
			for i, s in v.segs do
				local seg = strip(segs, 2)
				seg.LayoutOrder, seg.Size = i, UDim2.fromOffset(0, 16)
				if s.kind == "rumble" then
					local holder = piece(seg, 16, 1)
					local icon = RumbleArt.icon(holder, "rumble", 16)
					icon.Size = UDim2.fromScale(1, 1)
					continue
				end
				local power = s.kind == "power"
				disc(piece(seg, 16, 1), s.n, power)
				if s.boxes == 0 then -- Guard: no presses
					local holder = piece(seg, 12, 2)
					local shield = Style.icon(holder, "shield", 12)
					shield.Size = UDim2.fromScale(1, 1)
					continue
				end
				local fill = if power then C.sand else s.colour or C.accent
				local extra = s.extra or 0
				for b = 1, if short then 1 else s.boxes do
					local gold = power or b > s.boxes - extra
					pressBox(piece(seg, size, b + 1), size, fill, if gold then C.gold else C.ink, s.wasted == true)
				end
				if short then
					local times = words(seg, 12, C.ink, true)
					times.Text, times.LayoutOrder = `×{s.boxes}`, 999
				elseif power and s.need then
					local flag = words(seg, 12, if s.wasted then C.bad else C.ink, true)
					flag.Text, flag.LayoutOrder = `★{s.need}`, 999
				end
			end
		end
		count = pieces

		-- BEST counts to its new value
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

	local function compact(phone: boolean, scaleBy: number, w: number, _h: number)
		small, k, W = phone, scaleBy, w
		F = W / k
		root.Size, scale.Scale = UDim2.fromScale(1 / k, 1 / k), k
		bestIcon.Size = if small then UDim2.fromOffset(14, 14) else UDim2.fromOffset(18, 18)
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
