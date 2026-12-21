--!strict
-- The Fossil Dig (decision 0180), dug in the world: the pit at your camp, the squares you walk on, the tool in your
-- hand and the skeleton going up on its plinth. The dig is the server's (`DigRules`): this asks to dig a square
-- (`dig_cell`) and draws what it is told. The camp itself is `Valley.dress`'s; all that is drawn here is this
-- client's own.
-- One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local DigRules = require(Shared:WaitForChild("DigRules"))
local ValleyMap = require(Shared:WaitForChild("ValleyMap"):WaitForChild("SelectMap"))
local Style = require(script.Parent:WaitForChild("Style"))
local GameArt = require(script.Parent:WaitForChild("GameArt"))
local App: any = require(script.Parent:WaitForChild("HudApp"))
local S = App.S
local C = App.C
local Hud = App.Hud
local send = App.send
local root = App.root
local player = Players.LocalPlayer

local CELLS = DigRules.W * DigRules.H
local REACH = 9 -- how far from you a square may be, across the ground
local TOP = { [0] = 0.45, [1] = 0.9, [2] = 1.4 } -- a square's top over the ground, by the layers left on it
local DIRT = {
	[0] = Color3.fromRGB(201, 156, 96),
	[1] = Color3.fromRGB(226, 189, 124),
	[2] = Color3.fromRGB(150, 82, 52),
}
local BONE = Color3.fromRGB(243, 232, 203)
local CRACKED = Color3.fromRGB(190, 168, 128)
local INK = Color3.fromRGB(42, 34, 51)
local TOOLS = {
	{ id = "brush", name = "Brush", how = "1 dig, safe" },
	{ id = "pick", name = "Pick", how = "1 dig, cracks" },
	{ id = "hammer", name = "Hammer", how = "3 digs, a +" },
}
-- the skeleton's slots on the plinth, in the order each kind of bone fills them (x along it, its top the origin)
local SLOTS: { [string]: { number } } = { skull = { 8 }, ribs = { 1.5, -2.5 }, leg = { 3.5, -5 } }
local SPINE = 5 -- the spine's height over the plinth

type Pit = {
	part: BasePart,
	folder: Folder,
	squares: { Model },
	drawn: { string },
	slots: { [string]: { Model } },
	board: TextLabel,
}

local pits: { [BasePart]: Pit } = {}
local view: DigRules.View? = nil -- your dig, as the server last told it
local tool = "brush"
local waiting = false -- one dig at a time: the next waits for the server's answer
local target: number? = nil

-- Building blocks ----------------------------------------------------------------------------------------------------

local function part(parent: Instance, size: Vector3, cf: CFrame, colour: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Size, p.CFrame, p.Color, p.Material = size, cf, colour, material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

local function ball(parent: Instance, d: number, at: CFrame, colour: Color3): Part
	local p = part(parent, Vector3.new(d, d, d), at, colour)
	p.Shape = Enum.PartType.Ball
	return p
end

local function rod(parent: Instance, from: CFrame, a: Vector3, b: Vector3, thick: number, colour: Color3): Part
	local p, q = from * a, from * b
	local up = if math.abs((q - p).Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	local aim = CFrame.lookAt((p + q) / 2, q, up) * CFrame.Angles(0, math.pi / 2, 0)
	local r = part(parent, Vector3.new((q - p).Magnitude, thick, thick), aim, colour)
	r.Shape = Enum.PartType.Cylinder
	return r
end

local function model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name, m.Parent = name, parent
	return m
end

local function knobbed(m: Instance, at: CFrame, a: Vector3, b: Vector3, thick: number)
	rod(m, at, a, b, thick, BONE)
	for _, e in { a, b } do
		ball(m, thick * 1.7, at * CFrame.new(e), BONE)
	end
end

local function skull(m: Instance, at: CFrame, s: number)
	ball(m, 2.4 * s, at * CFrame.new(0, 1.2 * s, 0.3 * s), BONE)
	part(m, Vector3.new(1.3, 0.9, 1.9) * s, at * CFrame.new(0, 0.95 * s, -1.2 * s), BONE)
	for _, side in { -1, 1 } do
		ball(m, 0.7 * s, at * CFrame.new(side * 0.75 * s, 1.55 * s, -0.55 * s), INK)
		rod(m, at, Vector3.new(side * 0.7, 2, 0.6) * s, Vector3.new(side * 1.2, 3, 1.6) * s, 0.4 * s, BONE)
	end
end

local function ribs(m: Instance, at: CFrame, s: number)
	for k = -1, 1 do
		local x = k * 1.15 * s
		local mid = Vector3.new(x, 1.1 * s, 0)
		for _, side in { -1, 1 } do
			local knee = Vector3.new(x, 0.85 * s, side * 1.2 * s)
			rod(m, at, mid, knee, 0.36 * s, BONE)
			rod(m, at, knee, Vector3.new(x, 0.2 * s, side * 1.75 * s), 0.3 * s, BONE)
		end
	end
end

-- A bone lying in its square.
local function lying(parent: Instance, kind: string, at: CFrame): Model
	local m = model(parent, "Bone")
	if kind == "skull" then
		skull(m, at, 1)
	elseif kind == "ribs" then
		ribs(m, at, 1)
	else
		knobbed(m, at, Vector3.new(-1.5, 0.4, -1), Vector3.new(1.5, 0.4, 1), 0.65)
	end
	return m
end

-- The same bone in its place on the skeleton, `top` the plinth's top.
local function standing(parent: Instance, kind: string, x: number, top: CFrame): Model
	local m = model(parent, kind)
	if kind == "skull" then
		skull(m, top * CFrame.new(x, SPINE - 0.4, 0) * CFrame.Angles(0, -math.pi / 2, 0), 1.4)
	elseif kind == "ribs" then
		ribs(m, top * CFrame.new(x, SPINE - 1.6, 0), 1.45)
	else
		for _, side in { -1, 1 } do
			knobbed(m, top, Vector3.new(x, SPINE, side * 1.5), Vector3.new(x + 0.6, 0.4, side * 2), 0.75)
		end
	end
	return m
end

local function tint(m: Model, colour: Color3, see: number)
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			p.Color = if p.Color == INK then INK else colour
			p.Transparency = see
		end
	end
end

local function numberSign(parent: Instance, at: CFrame, n: number)
	rod(parent, at, Vector3.zero, Vector3.new(0, 2.2, 0), 0.22, Color3.fromRGB(109, 69, 38))
	local sheet = part(parent, Vector3.new(1.8, 1.4, 0.2), at * CFrame.new(0, 2.8, 0), Color3.fromRGB(239, 224, 185))
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.PixelsPerStud, gui.SizingMode = face, 40, Enum.SurfaceGuiSizingMode.PixelsPerStud
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency, label.Size = 1, UDim2.fromScale(1, 1)
		label.Font, label.TextScaled, label.Text = Enum.Font.FredokaOne, true, tostring(n)
		label.TextColor3 = if n == 1
			then Color3.fromRGB(42, 111, 176)
			elseif n == 2 then Color3.fromRGB(47, 138, 60)
			else Color3.fromRGB(176, 58, 42)
		label.Parent = gui
		gui.Parent = sheet
	end
end

-- The pit -------------------------------------------------------------------------------------------------------------

local function centre(pit: Pit, cell: number, up: number): CFrame
	local x, z = DigRules.place(cell)
	return pit.part.CFrame * CFrame.new(x, up, z)
end

local function drawSquare(pit: Pit, i: number, cell: DigRules.Cell)
	local key = `{cell.layers} {cell.peek} {cell.bone} {cell.cracked} {cell.near}`
	if pit.drawn[i] == key then
		return
	end
	pit.drawn[i] = key
	local m = pit.squares[i]
	m:ClearAllChildren()
	local top = TOP[cell.layers]
	local side = DigRules.SQUARE - 0.2
	local block = part(m, Vector3.new(side, top - 0.2, side), centre(pit, i, (top + 0.2) / 2), DIRT[cell.layers])
	block.CanCollide, block.Material = true, Enum.Material.Sand
	local rng = Random.new(i)
	if cell.layers == 2 then
		for _ = 1, 4 do
			local at = centre(pit, i, top) * CFrame.new(rng:NextNumber(-1.8, 1.8), 0, rng:NextNumber(-1.8, 1.8))
			for _ = 1, 3 do
				local tip = Vector3.new(rng:NextNumber(-0.4, 0.4), 0.7, rng:NextNumber(-0.4, 0.4))
				rod(m, at, Vector3.zero, tip, 0.12, Color3.fromRGB(201, 154, 69))
			end
		end
	elseif cell.layers == 1 and cell.peek then
		-- a corner of something under the last of the dirt
		knobbed(m, centre(pit, i, top), Vector3.new(-0.3, 0, 0.2), Vector3.new(0.6, 0.15, -0.4), 0.35)
	elseif cell.bone then
		local at = centre(pit, i, top) * CFrame.Angles(0, if i % 2 == 0 then 0 else math.pi / 2, 0)
		local bone = lying(m, cell.bone, at)
		if cell.cracked then
			tint(bone, CRACKED, 0)
			rod(m, at, Vector3.new(-1.4, 1.2, 0.9), Vector3.new(0.1, 1.5, -0.2), 0.12, INK)
			rod(m, at, Vector3.new(0.1, 1.5, -0.2), Vector3.new(1.2, 1.2, 0.5), 0.12, INK)
		end
	elseif cell.near and cell.near > 0 then
		numberSign(m, centre(pit, i, top), cell.near)
	end
end

-- The skeleton's slots: solid for what is up, ghosts for what is still under.
local function fillStand(pit: Pit, v: DigRules.View?)
	local have: { [string]: { boolean } } = { skull = {}, ribs = {}, leg = {} }
	for _, cell in if v then v.cells else {} do
		if cell.bone then
			table.insert(have[cell.bone], cell.cracked == true)
		end
	end
	for kind, list in pit.slots do
		for n, m in list do
			local cracked = have[kind][n]
			if cracked == nil then
				tint(m, Color3.fromRGB(159, 212, 255), 0.75)
			else
				tint(m, if cracked then CRACKED else BONE, 0)
			end
		end
	end
end

local function words(v: DigRules.View?): string
	if v == nil then
		return "FIVE BONES\nARE BURIED\nHERE"
	end
	local head = if v.over then "DIG OVER" else `DIGS LEFT  {v.digs}`
	return `{head}\nBONES  {v.found} / {#DigRules.BONES}\nCRACKED  {v.found - v.whole}`
end

local function mine(pit: Pit): boolean
	return pit.part:GetAttribute("Ranch") == player:GetAttribute("Ranch")
end

local function draw(pit: Pit)
	local v = if mine(pit) then view else nil
	local covered: DigRules.Cell = { layers = 2 }
	for i = 1, CELLS do
		drawSquare(pit, i, if v then v.cells[i] else covered)
	end
	fillStand(pit, v)
	pit.board.Text = words(v)
end

local function addPit(anchor: Instance)
	if not anchor:IsA("BasePart") or pits[anchor] then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "DigPit", Workspace
	local squares: { Model } = {}
	for i = 1, CELLS do
		squares[i] = model(folder, `Square{i}`)
	end
	local stand = ValleyMap.DIG.stand
	local top = anchor.CFrame * CFrame.new(stand[1], stand[2], stand[3])
	-- the spine and tail stand there always; the slots fill
	local spine = model(folder, "Spine")
	local last: Vector3? = nil
	for k = 0, 11 do
		local at = Vector3.new(-7 + k * 1.2, SPINE + 1.2 * math.sin(k / 11 * math.pi), 0)
		ball(spine, 0.85, top * CFrame.new(at), BONE)
		if last then
			rod(spine, top, last, at, 0.45, BONE)
		end
		last = at
	end
	for k, at in { Vector3.new(-8.4, 4.3, 0), Vector3.new(-9.6, 3.4, 0), Vector3.new(-10.6, 2.3, 0) } do
		ball(spine, 0.75 - k * 0.1, top * CFrame.new(at), BONE)
	end
	local slots: { [string]: { Model } } = {}
	for kind, xs in SLOTS do
		slots[kind] = {}
		for n, x in xs do
			slots[kind][n] = standing(folder, kind, x, top)
		end
	end
	local board = ValleyMap.DIG.board
	local sheet = part(
		folder,
		Vector3.new(6.2, 3.4, 0.05),
		anchor.CFrame * CFrame.new(board[1], board[2], board[3]),
		Color3.new()
	)
	sheet.Transparency = 1
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.PixelsPerStud, gui.SizingMode = Enum.NormalId.Front, 40, Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.Parent = sheet
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency, label.Size = 1, UDim2.fromScale(1, 1)
	label.Font, label.TextScaled, label.TextColor3 = Enum.Font.FredokaOne, true, Color3.fromRGB(244, 240, 224)
	label.Parent = gui
	local pit: Pit = { part = anchor, folder = folder, squares = squares, drawn = {}, slots = slots, board = label }
	pits[anchor] = pit
	draw(pit)
end

local function myPit(): Pit?
	for _, pit in pits do
		if mine(pit) then
			return pit
		end
	end
	return nil
end

-- The character and the tool in its hand ------------------------------------------------------------------------------

local function body(): (BasePart?, Humanoid?)
	local character = player.Character
	if character == nil then
		return nil, nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?, character:FindFirstChildOfClass("Humanoid")
end

local carried: Model? = nil
local hold: AnimationTrack? = nil
local swing: AnimationTrack? = nil

local function drop()
	if carried then
		carried:Destroy()
		carried = nil
	end
	if hold then
		hold:Stop()
		hold = nil
	end
	swing = nil
end

local function equip()
	drop()
	local character = player.Character
	local _, humanoid = body()
	if character == nil or humanoid == nil then
		return
	end
	local r15 = humanoid.RigType == Enum.HumanoidRigType.R15
	local hand = character:FindFirstChild(if r15 then "RightHand" else "Right Arm") :: BasePart?
	if hand == nil then
		return
	end
	local grip = hand:FindFirstChild("RightGripAttachment") :: Attachment?
	local at = if grip then grip.WorldCFrame else hand.CFrame * CFrame.new(0, -1, 0)
	local m = model(character, "DigTool")
	local wood, metal = Color3.fromRGB(169, 113, 63), Color3.fromRGB(141, 146, 156)
	rod(m, at, Vector3.new(0, 0, 0.4), Vector3.new(0, 0, -1.6), 0.22, wood)
	if tool == "brush" then
		part(m, Vector3.new(0.8, 0.3, 0.35), at * CFrame.new(0, 0, -1.7), metal)
		part(m, Vector3.new(0.75, 0.25, 0.6), at * CFrame.new(0, 0, -2.15), Color3.fromRGB(239, 224, 185))
	elseif tool == "pick" then
		for _, side in { -1, 1 } do
			rod(m, at, Vector3.new(0, 0, -1.6), Vector3.new(0, side * 0.9, -1.25), 0.2, metal)
		end
	else
		part(m, Vector3.new(0.65, 1.2, 0.65), at * CFrame.new(0, 0, -1.7), metal)
	end
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			p.Anchored, p.Massless = false, true
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent = hand, p, p
		end
	end
	carried = m
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator then
		local function load(id: number): AnimationTrack
			local a = Instance.new("Animation")
			a.AnimationId = `rbxassetid://{id}`
			return animator:LoadAnimation(a)
		end
		hold = load(if r15 then 507768375 else 182393478) -- Roblox's own tool hold and swing
		swing = load(if r15 then 522635514 else 129967390)
		if hold then
			hold:Play()
		end
	end
end

local function puff(at: Vector3, big: boolean)
	local p = part(Workspace, Vector3.new(3, 0.2, 3), CFrame.new(at), DIRT[1])
	p.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(DIRT[1])
	e.Size = NumberSequence.new(if big then 2.4 else 1.2)
	e.Transparency = NumberSequence.new(0.25, 1)
	e.Lifetime, e.Speed, e.Rate = NumberRange.new(0.4, 0.8), NumberRange.new(4, 9), 0
	e.SpreadAngle, e.Acceleration = Vector2.new(60, 60), Vector3.new(0, -14, 0)
	e.Parent = p
	e:Emit(if big then 40 else 16)
	Debris:AddItem(p, 1.5)
end

-- The toolbar ---------------------------------------------------------------------------------------------------------

local bar = Style.panel(root, UDim2.fromOffset(470, 108))
bar.Name, bar.Visible = "DigBar", false
bar.AnchorPoint, bar.Position, bar.ZIndex = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -136), 4 -- over To battle
local status = Style.text(bar, "", 16, C.text, UDim2.new(1, -20, 0, 24))
status.Position, status.TextXAlignment, status.ZIndex = UDim2.fromOffset(10, 8), Enum.TextXAlignment.Center, 5
local buttons: { [string]: TextButton } = {}

local function choose(id: string)
	tool = id
	for name, b in buttons do
		Style.kind(b, if name == id then "primary" else "ghost")
	end
	if carried then
		equip()
	end
end

for k, t in TOOLS do
	local b = Style.button(bar, `      {t.name}\n      {t.how}`, function()
		task.defer(choose, t.id) -- after the button has put its own colour back
	end, "ghost", UDim2.fromOffset(144, 60))
	b.Position, b.TextSize, b.ZIndex = UDim2.fromOffset(10 + (k - 1) * 153, 38), 14, 5
	local art = GameArt.image(b, t.id, 40)
	art.Position, art.ZIndex = UDim2.new(0, 24, 0.5, 0), 9
	buttons[t.id] = b
end
choose(tool)

-- How to play: opens with the session's first dig, and again from the "?" on the toolbar --------------------------------

local help = Style.sheet(root, "digHelp", "How to dig", function()
	App.show(nil)
end, 560)
App.sheets.digHelp = help
local limit = help.frame:FindFirstChildOfClass("UISizeConstraint") :: UISizeConstraint
limit.MaxSize = Vector2.new(560, 560) -- no blank foot
Style.list(help.body, 10)
local numbered = 0
local function step(k: number, art: string?, text: string)
	local card = Style.card(help.body, UDim2.new(1, 0, 0, 66))
	card.LayoutOrder = k
	local icon: GuiObject
	if art then
		icon = GameArt.image(card, art, 46)
	else
		numbered += 1
		local chip = Style.frame(card, UDim2.fromOffset(34, 34), INK)
		Style.round(chip, 17)
		local n = Style.text(chip, tostring(numbered), 20, Color3.new(1, 1, 1), UDim2.fromScale(1, 1))
		n.TextXAlignment = Enum.TextXAlignment.Center
		icon = chip
	end
	icon.AnchorPoint, icon.Position = Vector2.new(0.5, 0.5), UDim2.new(0, 36, 0.5, 0)
	local line = Style.text(card, text, 16, C.text, UDim2.new(1, -82, 1, 0))
	line.Position = UDim2.fromOffset(70, 0)
end
step(1, nil, "Walk onto your squares. Tap or click one to dig it (or press F).")
step(2, "brush", `Brush, {DigRules.TOOLS.brush} dig: one layer off. Safe, and a bone below peeks through.`)
step(3, "pick", `Pick, {DigRules.TOOLS.pick} dig: clears the square. Cracks a bone under it.`)
step(4, "hammer", `Hammer, {DigRules.TOOLS.hammer} digs: clears a plus of five. Cracks any bone there.`)
step(5, nil, "A number on an empty square is how many bones touch it, corners too.")
step(6, nil, `Find all {#DigRules.BONES} bones before your digs run out. Uncracked bones pay more.`)

local again = Style.button(bar, "?", function()
	App.show("digHelp")
end, "ghost", UDim2.fromOffset(36, 36))
again.AnchorPoint, again.Position, again.ZIndex = Vector2.new(0.5, 0.5), UDim2.new(1, -6, 0, 4), 6
Style.radius(again, 18)
local explained = false

-- Digging -------------------------------------------------------------------------------------------------------------

local function near(pit: Pit, from: Vector3, cell: number): boolean
	local at = centre(pit, cell, 0).Position
	return Vector2.new(at.X - from.X, at.Z - from.Z).Magnitude <= REACH
end

local function cellAt(pit: Pit, at: Vector3): number?
	local rel = pit.part.CFrame:PointToObjectSpace(at)
	return DigRules.squareAt(rel.X, rel.Z)
end

-- The square a ray meets, at the height of the covered ones.
local function under(pit: Pit, ray: Ray): number?
	local t = (pit.part.Position.Y + TOP[1] - ray.Origin.Y) / ray.Direction.Y
	return if t > 0 then cellAt(pit, ray.Origin + ray.Direction * t) else nil
end

local function dig(cell: number?)
	local v, pit = view, myPit()
	local rootPart, humanoid = body()
	if waiting or v == nil or v.over or cell == nil or pit == nil or rootPart == nil or humanoid == nil then
		return
	end
	if S.openName then -- not from behind the how-to or a menu
		return
	end
	if (tool ~= "hammer" and v.cells[cell].layers == 0) or not near(pit, rootPart.Position, cell) then
		return
	end
	waiting = true
	local at = centre(pit, cell, TOP[v.cells[cell].layers]).Position
	if not humanoid.Sit then
		local flat = Vector3.new(at.X, rootPart.Position.Y, at.Z)
		if (flat - rootPart.Position).Magnitude > 0.5 then
			rootPart.CFrame = CFrame.lookAt(rootPart.Position, flat)
		end
	end
	if swing then
		swing:Play(0.05)
	end
	puff(at, tool == "hammer")
	Style.sound("press", if tool == "hammer" then 0.6 else if tool == "pick" then 0.9 else 1.3)
	task.spawn(function()
		send("dig_cell", cell, tool)
		waiting = false
	end)
end

-- the lit square: a gold frame on the one you would dig
local frame = model(Workspace, "DigTarget")
local edges: { Part } = {}
for k = 1, 4 do
	local long = k <= 2
	local size = if long then Vector3.new(4.9, 0.2, 0.25) else Vector3.new(0.25, 0.2, 4.9)
	edges[k] = part(frame, size, CFrame.new(), Color3.fromRGB(255, 194, 62), Enum.Material.Neon)
end

local function light(pit: Pit?, cell: number?)
	frame.Parent = if cell then Workspace else nil
	if pit == nil or cell == nil or view == nil then
		return
	end
	local at = centre(pit, cell, TOP[view.cells[cell].layers] + 0.1)
	for k, offset in
		{ Vector3.new(0, 0, 2.3), Vector3.new(0, 0, -2.3), Vector3.new(2.3, 0, 0), Vector3.new(-2.3, 0, 0) }
	do
		edges[k].CFrame = at * CFrame.new(offset)
	end
end

-- Keys and the pad (a tap or a click on a square digs it too).
local context = Instance.new("InputContext")
context.Name, context.Priority, context.Sink, context.Enabled = "FossilDig", 2500, true, false
local function action(name: string, keys: { Enum.KeyCode }, fn: () -> ())
	local a = Instance.new("InputAction")
	a.Name = name
	for _, key in keys do
		local b = Instance.new("InputBinding")
		b.KeyCode, b.Parent = key, a
	end
	a.Pressed:Connect(fn)
	a.Parent = context
end
action("Dig", { Enum.KeyCode.F, Enum.KeyCode.ButtonR2 }, function()
	dig(target)
end)
action("NextTool", { Enum.KeyCode.Q, Enum.KeyCode.ButtonL2 }, function()
	for k, t in TOOLS do
		if t.id == tool then
			choose(TOOLS[k % #TOOLS + 1].id)
			break
		end
	end
end)
context.Parent = ReplicatedStorage

local function point(ray: Ray)
	local pit = myPit()
	if context.Enabled and pit then
		dig(under(pit, ray))
	end
end
UserInputService.InputBegan:Connect(function(input, processed)
	local camera = Workspace.CurrentCamera
	if not processed and camera and input.UserInputType == Enum.UserInputType.MouseButton1 then
		point(camera:ScreenPointToRay(input.Position.X, input.Position.Y))
	end
end)
UserInputService.TouchTapInWorld:Connect(function(position, processed)
	local camera = Workspace.CurrentCamera
	if not processed and camera then
		point(camera:ScreenPointToRay(position.X, position.Y))
	end
end)

-- Each frame: whether you are digging, and the square you would dig (the mouse's, else the one before you).
RunService.Heartbeat:Connect(function()
	local v, pit = view, myPit()
	local rootPart = body()
	local live = v ~= nil
		and not v.over
		and pit ~= nil
		and rootPart ~= nil
		and not S.fighting
		and not S.intro
		and (rootPart.Position - pit.part.Position).Magnitude < 30
	if live ~= context.Enabled then
		context.Enabled, bar.Visible = live, live
		if live then
			equip()
		else
			drop()
		end
		for _, prompt in CollectionService:GetTagged("FossilDig") do
			if prompt:IsA("ProximityPrompt") and prompt:GetAttribute("Ranch") == player:GetAttribute("Ranch") then
				prompt.Enabled = not live
			end
		end
	end
	target = nil
	if live and v and pit and rootPart then
		if carried == nil or carried.Parent ~= player.Character then
			equip() -- a new character
		end
		status.Text = `{v.digs} digs left  ·  {v.found} of {#DigRules.BONES} bones  ·  {if Style.touch()
			then "tap a square"
			else "click a square, or F"}`
		local camera = Workspace.CurrentCamera
		if UserInputService.MouseEnabled and camera then
			local mouse = UserInputService:GetMouseLocation()
			local cell = under(pit, camera:ViewportPointToRay(mouse.X, mouse.Y))
			target = if cell and near(pit, rootPart.Position, cell) then cell else nil
		end
		if target == nil then
			target = cellAt(pit, rootPart.Position + rootPart.CFrame.LookVector * 3.5)
		end
	end
	light(pit, target)
end)

-- The server's answers ------------------------------------------------------------------------------------------------

-- The bone lifts out of its square and flies to the plinth.
local function fly(pit: Pit, cell: number, kind: string)
	local m = lying(pit.folder, kind, centre(pit, cell, TOP[0]))
	local from = m:GetPivot()
	local stand = ValleyMap.DIG.stand
	local to = pit.part.CFrame * CFrame.new(stand[1] + SLOTS[kind][1], stand[2] + SPINE, stand[3])
	task.spawn(function()
		local began = os.clock()
		while m.Parent do
			local k = math.min(1, (os.clock() - began) / 0.9)
			local at = from.Position:Lerp(to.Position, k) + Vector3.new(0, 8 * math.sin(k * math.pi), 0)
			m:PivotTo(CFrame.new(at) * from.Rotation * CFrame.Angles(0, k * math.pi * 2, 0))
			if k >= 1 then
				break
			end
			task.wait()
		end
		m:Destroy()
		fillStand(pit, view)
	end)
end

-- All five whole: the skeleton wakes, rears and drops back.
local function wake(pit: Pit)
	task.delay(1, function()
		local parts: { [BasePart]: CFrame } = {}
		for _, m in pit.folder:GetChildren() do
			if m.Name == "Spine" or SLOTS[m.Name] then
				for _, p in m:GetChildren() do
					if p:IsA("BasePart") then
						parts[p] = p.CFrame
					end
				end
			end
		end
		local stand = ValleyMap.DIG.stand
		local hips = pit.part.CFrame * CFrame.new(stand[1] - 5, stand[2] + 1, stand[3])
		Style.sound("claim", 0.6)
		local began = os.clock()
		while os.clock() - began < 2 do
			local k = (os.clock() - began) / 2
			local rear = hips * CFrame.Angles(0, 0, 0.3 * math.sin(k * math.pi) + 0.03 * math.sin(k * 40))
			for p, was in parts do
				p.CFrame = rear * hips:ToObjectSpace(was)
			end
			task.wait()
		end
		for p, was in parts do
			p.CFrame = was
		end
		puff(hips.Position, true)
	end)
end

-- The prompt at your camp's way in.
function Hud.dig()
	send("dig_start") -- the server answers with the dig (Hud.digFx)
end

function Hud.digFx(payload: any)
	local v = payload.view :: DigRules.View
	local old = view
	view = v
	if not explained then
		explained = true
		App.show("digHelp")
	end
	local pit = myPit()
	local arrived = false
	if pit then
		for i, cell in v.cells do
			drawSquare(pit, i, cell)
			if cell.bone and old and not old.cells[i].bone then
				fly(pit, i, cell.bone)
				Style.sound(if cell.cracked then "denied" else "claim")
				arrived = true
			end
		end
		if not arrived then
			fillStand(pit, v)
		end
		pit.board.Text = words(v)
	end
	if payload.coins > 0 then
		Style.toast(
			App.screen,
			`+{payload.coins} coins` .. if payload.samples > 0 then `, +{payload.samples} samples` else "",
			3,
			"good"
		)
	end
	if payload.egg then
		Style.toast(
			App.screen,
			`You found a secret Dino Egg! ({payload.eggs} of {DigRules.EGGS_PER_DAY} today)`,
			6,
			"good"
		)
	end
	if v.over and not (old and old.over) then
		local whole = v.found >= #DigRules.BONES and v.whole == v.found
		local said = if whole
			then `All {#DigRules.BONES} bones, not a crack on them!`
			else `Dig over: {v.found} of {#DigRules.BONES} bones, {v.found - v.whole} cracked.`
		local after = `{payload.left} more paying dig{if payload.left == 1 then "" else "s"} today.`
		if payload.eggs >= DigRules.EGGS_PER_DAY then
			after = "That's all of today's Dino Eggs."
		elseif payload.left == 0 then
			after = "No more coins today: dig on for Dino Eggs."
		elseif payload.eggs == 0 then
			after ..= " A Dino Egg is sure by the last."
		end
		Style.toast(App.screen, `{said} {after}`, 6, "good")
		if whole and pit then
			wake(pit)
		end
	end
end

CollectionService:GetInstanceAddedSignal("DigPit"):Connect(addPit)
CollectionService:GetInstanceRemovedSignal("DigPit"):Connect(function(anchor)
	local pit = pits[anchor :: BasePart]
	if pit then
		pit.folder:Destroy()
		pits[anchor :: BasePart] = nil
	end
end)
player:GetAttributeChangedSignal("Ranch"):Connect(function()
	for _, pit in pits do
		draw(pit)
	end
end)
for _, anchor in CollectionService:GetTagged("DigPit") do
	addPit(anchor)
end

return nil
