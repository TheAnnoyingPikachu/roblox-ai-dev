--!strict
-- The two screens between the rolls and the QTEs of a Wheel Duel round a person plays (decision 0199, P5b): the
-- ORDER board, where the rolled moves are put in the order they will be aimed, QTE'd and played in (tap one and tap
-- another to swap them, or drag one along; v5 sorts Utility, Defence, Attack to start with, so a Mark or a Cheer comes
-- before the hit it helps), and the AIM, where a ring over each foe or ally a move may hit takes the tap. The rules
-- judge both (`order` takes any permutation of the plans' animals, `aim` a value of `run.aim.list`); this only draws
-- and collects them. `WheelPlay` owns the deck and the overlay these sit on, and steps `step` every frame.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WheelShow = require(Shared:WaitForChild("WheelShow"))
local Style = require(script.Parent:WaitForChild("Style"))
local WheelStage = require(script.Parent:WaitForChild("WheelStage"))

local N = Style.N
local FONT = Enum.Font.FredokaOne
local COL_W, PITCH = 142, 150 -- an order column and the step between two
local RING, RING_MIN = 96, 44 -- an aim ring's widest, and the least a finger can hit
local GRAB = 8 -- screen pixels a pointer moves before a press is a drag
local READY = 0.35 -- seconds after a screen opens that it ignores presses (v5: 0.35)
local CLASS = {
	attack = Color3.fromRGB(232, 85, 58),
	utility = Color3.fromRGB(68, 196, 111),
	defense = Color3.fromRGB(74, 151, 232),
} :: { [string]: Color3 }
local RANK = { utility = 1, defense = 2, attack = 3 } :: { [string]: number }

type Col = { unit: number, btn: TextButton, head: TextLabel, x: number }
type Drag = { unit: number, grab: number, from: number, moved: boolean }

-- A pad or a keyboard picks without a pointer: `prev` and `next` (the pad's bumpers) walk the order board's cards or the aim's
-- targets, `left` and `right` move the chosen card (or walk the targets), `go` takes it (P14a).
local function onPad(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
end

export type View = {
	order: Frame,
	aim: Frame,
	openOrder: (run: any, now: number) -> (),
	openAim: (run: any, now: number) -> (),
	step: (now: number) -> (),
	key: (k: string, now: number) -> (),
	close: () -> (),
}

local WheelPlanView = {}

local function text(parent: Instance, s: string, size: number, colour: Color3, at: Vector2, dim: Vector2): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.Font, l.TextSize, l.Text, l.TextColor3 = 1, FONT, size, s, colour
	l.Position, l.Size, l.TextWrapped = UDim2.fromOffset(at.X, at.Y), UDim2.fromOffset(dim.X, dim.Y), true
	Style.outline(l)
	l.Parent = parent
	return l
end

-- `deck` is the board's 1000 x 220 deck; `overlay` covers the screen, for the rings over the models.
function WheelPlanView.new(
	deck: Instance,
	overlay: Instance,
	submit: (input: any) -> (),
	name: (side: string, i: number) -> string
): View
	local orderF = Instance.new("Frame")
	orderF.Name, orderF.Size, orderF.BackgroundTransparency, orderF.Visible =
		"Order", UDim2.fromOffset(1000, 220), 1, false
	orderF.Parent = deck
	local o1 = text(orderF, "DRAG THE CARDS TO SET THE ORDER", 24, N.gold, Vector2.new(150, 0), Vector2.new(700, 28))
	text(
		orderF,
		"Utility first helps your Marks. Cheer and Pass buff the next card.  Or tap two to swap them.",
		16,
		N.text,
		Vector2.new(100, 28),
		Vector2.new(800, 20)
	)
	local aimF = Instance.new("Frame")
	aimF.Name, aimF.Size, aimF.BackgroundTransparency, aimF.Visible = "Aim", UDim2.fromOffset(1000, 220), 1, false
	aimF.Parent = deck
	local a1 = text(aimF, "TAP A TARGET", 28, N.gold, Vector2.new(250, 40), Vector2.new(500, 34))
	local a2 = text(aimF, "", 18, N.text, Vector2.new(200, 76), Vector2.new(600, 24))

	local readyAt = 0
	local now0 = 0
	local last = 0

	-- the order board
	local cols: { Col } = {}
	local order: { number } = {} -- the animals, in the order they will play
	local selected: number? = nil
	local drag: Drag? = nil
	local plain: { number } = {} -- v5's own start: the class sort
	local ordered = false

	local function left(): number
		return 500 - (#order * PITCH - (PITCH - COL_W)) / 2
	end
	local function slotX(i: number): number
		return left() + (i - 1) * PITCH
	end
	local function pointer(input: InputObject): number -- the pointer, in the board's units
		local s = orderF.AbsoluteSize.X / 1000
		return (input.Position.X - orderF.AbsolutePosition.X) / s
	end
	local function indexOf(unit: number): number
		return table.find(order, unit) or 1
	end
	local function paintCols()
		for _, c in cols do
			local i = indexOf(c.unit)
			c.head.Text = `{i}  {string.upper(name("me", c.unit))}`
			local stroke = c.btn:FindFirstChildOfClass("UIStroke")
			if stroke then
				local on = selected == c.unit
				stroke.Color, stroke.Thickness = if on then Color3.new(1, 1, 1) else N.edge, if on then 4 else 2
			end
		end
	end
	local function clearCols()
		for _, c in cols do
			c.btn:Destroy()
		end
		cols = {}
	end
	local function confirm()
		if ordered or now0 < readyAt then
			return
		end
		ordered = true
		submit({ t = "order", list = table.clone(order) })
	end
	local function reset()
		order, selected = table.clone(plain), nil
		paintCols()
	end
	local function tapCol(unit: number)
		if selected == nil then
			selected = unit
		elseif selected == unit then
			selected = nil
		else
			local a, b = indexOf(selected), indexOf(unit)
			order[a], order[b] = order[b], order[a]
			selected = nil
		end
		Style.sound("tab")
		paintCols()
	end

	local resetB = Style.button(orderF, "RESET", reset, "night", UDim2.fromOffset(220, 44))
	resetB.AnchorPoint, resetB.Position = Vector2.new(0.5, 0), UDim2.fromOffset(330, 174)
	local goB = Style.button(orderF, "CONFIRM ORDER", confirm, "gold", UDim2.fromOffset(340, 44))
	goB.AnchorPoint, goB.Position = Vector2.new(0.5, 0), UDim2.fromOffset(650, 174)

	local function openOrder(r: any, now: number)
		now0, readyAt, ordered, selected, drag = now, now + READY, false, nil, nil
		clearCols()
		order = {}
		for _, plan in r.plans do
			table.insert(order, plan.unit)
		end
		table.sort(order, function(a: number, b: number)
			local ra, rb = RANK[r.me[a].class] or 4, RANK[r.me[b].class] or 4
			return if ra ~= rb then ra < rb else a < b
		end)
		plain = table.clone(order)
		for _, plan in r.plans do
			local u = plan.unit
			local colour = CLASS[r.me[u].class] or N.edge
			local b = Instance.new("TextButton")
			b.Size, b.Position, b.AutoButtonColor, b.Text =
				UDim2.fromOffset(COL_W, 116), UDim2.fromOffset(0, 52), false, ""
			b.BackgroundColor3, b.BackgroundTransparency = N.glass, 0.1
			Style.round(b, 12)
			Style.stroke(b, N.edge, 2)
			b.Parent = orderF
			local head = text(b, "", 18, Color3.new(1, 1, 1), Vector2.zero, Vector2.new(COL_W, 28))
			head.BackgroundTransparency, head.BackgroundColor3 = 0, colour
			Style.round(head, 12)
			head.TextScaled = true
			local fit = Instance.new("UITextSizeConstraint")
			fit.MaxTextSize, fit.MinTextSize = 18, 10
			fit.Parent = head
			local move = text(
				b,
				plan.move.name,
				22,
				colour:Lerp(Color3.new(1, 1, 1), 0.35),
				Vector2.new(4, 32),
				Vector2.new(COL_W - 8, 46)
			)
			move.TextScaled = true
			local card = text(b, plan.card.name, 17, N.muted, Vector2.new(4, 82), Vector2.new(COL_W - 8, 28))
			card.TextScaled = true
			for _, l in { move, card } do
				local limit = Instance.new("UITextSizeConstraint")
				limit.MaxTextSize, limit.MinTextSize = l.TextSize, 10
				limit.Parent = l
			end
			local col: Col = { unit = u, btn = b, head = head, x = 0 }
			col.x = slotX(table.find(order, u) or 1)
			b.InputBegan:Connect(function(input: InputObject)
				if
					(
						input.UserInputType == Enum.UserInputType.MouseButton1
						or input.UserInputType == Enum.UserInputType.Touch
					)
					and now0 >= readyAt
					and not ordered
				then
					drag = { unit = u, grab = pointer(input) - col.x, from = input.Position.X, moved = false }
				end
			end)
			table.insert(cols, col)
		end
		paintCols()
		o1.Text = if #cols <= 1
			then "ONE CARD TO PLAY"
			elseif onPad() then "L1 / R1 PICK  ·  D-PAD MOVES  ·  A CONFIRMS"
			else "DRAG THE CARDS TO SET THE ORDER"
		aimF.Visible, orderF.Visible = false, true
	end

	UserInputService.InputChanged:Connect(function(input: InputObject)
		local d = drag
		if
			d == nil
			or (
				input.UserInputType ~= Enum.UserInputType.MouseMovement
				and input.UserInputType ~= Enum.UserInputType.Touch
			)
		then
			return
		end
		if not d.moved and math.abs(input.Position.X - d.from) > GRAB then
			d.moved = true
		end
		if d.moved then
			local x = pointer(input)
			for _, c in cols do
				if c.unit == d.unit then
					c.x = math.clamp(x - d.grab, left() - PITCH / 2, left() + #cols * PITCH)
					c.btn.ZIndex = 5
				end
			end
			local slot = math.clamp(math.floor((x - left()) / PITCH) + 1, 1, #order)
			if slot ~= indexOf(d.unit) then
				order = WheelShow.moveTo(order, indexOf(d.unit), slot)
				Style.sound("tab")
				paintCols()
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local d = drag
		if
			d
			and (
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			drag = nil
			if not d.moved then
				tapCol(d.unit)
			end
			for _, c in cols do
				c.btn.ZIndex = 1
			end
		end
	end)

	-- the aim
	local rings: { { btn: TextButton, hit: BasePart, arrow: TextLabel, num: TextLabel, t: number } } = {}
	local function clearRings()
		for _, r in rings do
			r.btn:Destroy()
		end
		rings = {}
	end
	local aimList: { number } = {}
	local aimed = false
	local focus = 1 -- the ring a pad or the arrows have chosen (an index of `rings`, the targets that can be seen); `go` takes it
	local function paintRings()
		for i, r in rings do
			local on = i == focus
			local stroke = r.btn:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color, stroke.Thickness = if on then Color3.new(1, 1, 1) else N.gold, if on then 9 else 5
			end
			r.btn.BackgroundTransparency = if on then 0.55 else 0.82
		end
	end
	-- one step of the walk over the rings that are on the screen (a ring off to the side has no one to point at)
	local function walk(dir: number)
		local at = focus
		for _ = 1, #rings do
			at = WheelShow.cycle(at, dir, #rings)
			if rings[at].btn.Visible then
				focus = at
				Style.sound("tab")
				paintRings()
				return
			end
		end
	end
	local function pick(target: number)
		if aimed or now0 < readyAt or table.find(aimList, target) == nil then
			return
		end
		aimed = true
		submit({ t = "aim", target = target })
	end
	local function openAim(r: any, now: number)
		now0, readyAt, aimed = now, now + 0.25, false
		clearRings()
		local info = r.aim
		aimList = info.list
		local plan = r.plans[r.aimAt]
		a2.Text = `{name("me", info.unit)}: {plan.move.name}`
		local sideNo = if info.side == "foe" then 2 else 1
		for k, t in aimList do
			local model = WheelStage.model(sideNo, t)
			local hit = model and model:FindFirstChild("Hit")
			if hit and hit:IsA("BasePart") then
				local b = Instance.new("TextButton")
				b.Size, b.AnchorPoint, b.AutoButtonColor, b.Text =
					UDim2.fromOffset(RING, RING), Vector2.new(0.5, 0.5), false, ""
				b.BackgroundColor3, b.BackgroundTransparency = Color3.fromRGB(255, 220, 80), 0.82
				Style.round(b, 48)
				Style.stroke(b, N.gold, 5)
				b.Parent = overlay
				local arrow = text(b, "▼", 34, N.gold, Vector2.new(0, -42), Vector2.new(96, 40))
				arrow.TextXAlignment, arrow.AnchorPoint = Enum.TextXAlignment.Center, Vector2.new(0.5, 0)
				local num = text(b, tostring(k), 18, Color3.new(1, 1, 1), Vector2.new(0, 98), Vector2.new(96, 22))
				num.Visible, num.AnchorPoint = not Style.touch(), Vector2.new(0.5, 0)
				b.Activated:Connect(function()
					pick(t)
				end)
				table.insert(rings, { btn = b, hit = hit, arrow = arrow, num = num, t = t })
			end
		end
		focus = 1
		paintRings()
		a1.Text = if onPad() then "D-PAD CHOOSES  ·  A PICKS" else "TAP A TARGET"
		orderF.Visible, aimF.Visible = false, true
	end

	local function step(now: number)
		local dt = math.min(0.1, now - last)
		last, now0 = now, now
		if orderF.Visible then
			for _, c in cols do
				local d = drag
				if not (d and d.moved and d.unit == c.unit) then
					c.x += (slotX(indexOf(c.unit)) - c.x) * math.min(1, dt * 16)
				end
				c.btn.Position = UDim2.fromOffset(c.x, 52)
			end
		end
		if #rings > 0 then
			local cam = Workspace.CurrentCamera
			if cam then
				local at: { Vector2 } = {}
				for i, r in rings do
					local p, on = cam:WorldToViewportPoint(r.hit.Position + Vector3.new(0, 1, 0))
					r.btn.Visible = on
					at[i] = Vector2.new(p.X, p.Y)
				end
				-- a ring never reaches the next one (on a phone the foes stand close), nor falls under a thumb's size
				local near = RING
				for i = 1, #at do
					for j = i + 1, #at do
						near = math.min(near, (at[i] - at[j]).Magnitude)
					end
				end
				local size = math.clamp(near * 0.9, RING_MIN, RING)
				for i, r in rings do
					r.btn.Size = UDim2.fromOffset(size, size)
					r.btn.Position = UDim2.fromOffset(at[i].X, at[i].Y)
					r.arrow.Position =
						UDim2.new(0.5, 0, 0, -38 + (if WheelStage.calm() then 0 else 5 * math.sin(now * 8)))
					r.num.Position = UDim2.new(0.5, 0, 0, size + 2)
				end
			end
		end
	end

	return {
		order = orderF,
		aim = aimF,
		openOrder = openOrder,
		openAim = openAim,
		step = step,
		key = function(k: string, now: number)
			now0 = now
			if orderF.Visible then
				local n = tonumber(k)
				if n and n <= #order then
					tapCol(order[n])
				elseif k == "go" then
					confirm()
				elseif k == "r" then
					reset()
				elseif
					#order > 0 and (k == "prev" or k == "next" or ((k == "left" or k == "right") and selected == nil))
				then
					selected = order[WheelShow.cycle(
						if selected then indexOf(selected) else nil,
						if k == "prev" or k == "left" then -1 else 1,
						#order
					)]
					Style.sound("tab")
					paintCols()
				elseif (k == "left" or k == "right") and selected then
					local i = indexOf(selected)
					local j = i + (if k == "left" then -1 else 1)
					if j >= 1 and j <= #order then
						order = WheelShow.moveTo(order, i, j)
						paintCols()
					end
				end
			elseif aimF.Visible then
				local n = tonumber(k)
				if n and aimList[n] then
					pick(aimList[n])
				elseif k == "left" or k == "prev" or k == "right" or k == "next" then
					walk(if k == "left" or k == "prev" then -1 else 1)
				elseif k == "go" then
					pick(if rings[focus] then rings[focus].t else aimList[1])
				end
			end
		end,
		close = function()
			drag, selected = nil, nil
			orderF.Visible, aimF.Visible = false, false
			clearCols()
			clearRings()
		end,
	}
end

return WheelPlanView
