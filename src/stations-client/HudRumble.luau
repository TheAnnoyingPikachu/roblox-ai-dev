--!strict
-- Rumble Turns (decision 0161, a greybox of SHANNON's Gameplay answers): the battle's screens over a view from
-- behind the team of the arena the server (Rumble.luau) stands it in, flicking to a frontal close-up of whatever the
-- planning cursor is on. Planning: tap each animal in the order it attacks,
-- pick a move and its target, an item and its ally, or Guard, then maybe a power card of its own suit; sell one
-- card a turn for stamina; RUMBLE! when the meter is full; the review shows the whole chain and each card's
-- number, and GO runs the presses (Tap for Attack, Stop for Defence, Combo for Utility, Mash for the Titan; a
-- card's are shuffled). Then the play-by-play while the server plays the turn, the Legion's dodges, the cards
-- to pick after a won level, and the end of a stage. Keys: Space or Enter to press, WASD or the arrows for a
-- direction; the planning menu by left/right (A/D, arrows, d-pad, stick), Space/Enter/A to choose, Backspace/B
-- back; on a touch screen the big buttons. Admins open it from the admin menu's Spawn tab.
-- One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RumbleRules = require(Shared:WaitForChild("RumbleRules"))
local PowerFlipbooks = require(Shared:WaitForChild("PowerFlipbooks"))
local Style = require(script.Parent:WaitForChild("Style"))
local Flipbook = require(script.Parent:WaitForChild("Flipbook"))
local remotes = ReplicatedStorage:WaitForChild("StationsRemotes")
local request = remotes:WaitForChild("Request") :: RemoteFunction
local fx = remotes:WaitForChild("Fx") :: RemoteEvent
local App: any = require(script.Parent:WaitForChild("HudApp"))
local S = App.S
local Hud = App.Hud
local REFUSED = App.REFUSED
local screen = App.screen
local root = App.root
local N, C = Style.N, Style.C

local SUIT = {
	attack = { name = "Attack", short = "ATK", colour = C.bad },
	defense = { name = "Defence", short = "DEF", colour = C.info },
	utility = { name = "Utility", short = "UTL", colour = C.good },
} :: { [string]: { name: string, short: string, colour: Color3 } }
local ROLE = { attack = "Attack", defense = "Defence", utility = "Utility", titan = "Titan" }
local ARROW = { up = "↑", down = "↓", left = "←", right = "→" } :: { [string]: string }
local GRADE = {
	perfect = { "PERFECT!", N.gold },
	great = { "GREAT", N.lilac },
	good = { "GOOD", N.text },
	miss = { "MISS", N.bad },
} :: { [string]: { any } }
local STARS = { "★", "★★", "★★★" }
-- How long the server takes over each event (Rumble.luau's waits, its 0.15 s lead-in included), so the play-by-play
-- keeps up with it; any other event is the lead-in alone.
local TAKES = { rumble = 1.8, move = 1.3, card = 2.35, combo = 1.95, hit = 1.1, wave = 0.95, won = 0.95 }

type Act = RumbleRules.Act
local R = {
	b = nil :: any, -- the battle as the server last sent it
	busy = false,
	centre = nil :: CFrame?,
	folder = "",
	plan = { acts = {} } :: RumbleRules.Plan,
	pending = nil :: Act?,
	step = "who", -- who, action, target, ally, card, review, pressing, dodging, watching, over
	queue = {} :: { { k: string, t: number } }, -- presses waiting for the press runner
	picks = {} :: { number }, -- cards chosen after a won level
	speed = 1,
	items = { pods = true, horn = true } :: { [string]: boolean },
	narrating = nil :: any, -- the play-by-play running now
	books = {} :: { [number]: Flipbook.Loaded }, -- the plan's power cards' flipbooks by animal, loading since GO
	cursor = 1, -- the planning cursor: which of `opts`
	navStep = "", -- the step the cursor was last reset for
	opts = {} :: { { gui: GuiObject, fn: () -> (), side: number?, slot: number? } },
	rung = {} :: { { any } }, -- strokes the cursor restyled: {stroke, colour, thickness}
	plates = { {}, {} } :: { { [number]: Frame } },
	aimed = "", -- "side:slot" the camera is on, "" home
	shot = nil :: CFrame?, -- the close shot held, nil home
	muted = {} :: { any }, -- Highlights and health bars switched off while a model glows (each has Enabled)
	faded = {} :: { BasePart }, -- parts faded out of the close shot's way
	stick = false,
	fov = 70, -- the player's own, back at close
}

-- The layer over the HUD: everything the battle shows.
local layer = Instance.new("Frame")
layer.Name, layer.BackgroundTransparency, layer.Size, layer.Visible, layer.ZIndex =
	"Rumble", 1, UDim2.fromScale(1, 1), false, 25
layer.Parent = root

local function box(parent: Instance, size: UDim2, anchor: Vector2, at: UDim2): Frame
	local f = Style.glass(parent, size)
	f.AnchorPoint, f.Position = anchor, at
	return f
end

local function row(parent: Instance, at: UDim2, size: UDim2, down: boolean?): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency, f.Position, f.Size = 1, at, size
	Style.list(f, 8, not down, not down)
	f.Parent = parent
	return f
end

local function label(parent: Instance, text: string, size: number, colour: Color3, at: UDim2, dims: UDim2): TextLabel
	local l = Style.text(parent, text, size, colour, dims)
	l.Position = at
	return l
end

local function button(parent: Instance, text: string, kind: string, w: number, fn: () -> ()): TextButton
	return Style.button(parent, text, fn, kind, UDim2.fromOffset(w, 44))
end

-- the top bar: where in the stage, stamina, the Rumble meter and its button, Leave
local top = box(layer, UDim2.fromOffset(700, 64), Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 10))
local status = label(top, "", 18, N.text, UDim2.fromOffset(16, 8), UDim2.fromOffset(330, 24))
local stamina = label(top, "", 16, N.gold, UDim2.fromOffset(16, 34), UDim2.fromOffset(200, 22))
local meterBack, meterSet = Style.track(top, UDim2.fromOffset(150, 14), N.gold)
meterBack.Position = UDim2.fromOffset(360, 14)
local meterText = label(top, "Rumble", 14, N.muted, UDim2.fromOffset(360, 34), UDim2.fromOffset(150, 20))
local function toggleRumble()
	R.plan.rumble = not R.plan.rumble
	App.rumbleDraw()
end
local rumbleBtn = button(top, "RUMBLE!", "gold", 150, toggleRumble)
rumbleBtn.Position = UDim2.fromOffset(528, 10)

local leaveBtn = button(layer, "Leave", "night", 110, function()
	request:InvokeServer("rumble_leave")
end)
leaveBtn.AnchorPoint, leaveBtn.Position = Vector2.new(1, 0), UDim2.new(1, -16, 0, 16)

-- the team down the left, the Legion down the right
local teamCol = row(layer, UDim2.fromOffset(16, 90), UDim2.fromOffset(270, 420), true)
local foeCol = row(layer, UDim2.new(1, -286, 0, 90), UDim2.fromOffset(270, 470), true)

-- A plate: a name, a health bar and a line under it; a tap calls `onTap`.
local function plate(
	parent: Instance,
	name: string,
	hp: number,
	maxHp: number,
	line: string,
	edge: Color3?,
	onTap: () -> ()
)
	local f = Style.glass(parent, UDim2.fromOffset(270, 66), 12)
	if edge then
		(f:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = edge
	end
	label(f, name, 16, N.text, UDim2.fromOffset(12, 6), UDim2.fromOffset(246, 20))
	local back, set = Style.track(f, UDim2.fromOffset(246, 8), if hp > 0 then N.good else N.key)
	back.Position = UDim2.fromOffset(12, 29)
	set(hp / math.max(1, maxHp))
	label(f, line, 13, N.muted, UDim2.fromOffset(12, 41), UDim2.fromOffset(246, 20))
	local hit = Instance.new("TextButton")
	hit.BackgroundTransparency, hit.Text, hit.Size, hit.ZIndex = 1, "", UDim2.fromScale(1, 1), 5
	hit.Parent = f
	hit.Activated:Connect(onTap)
	return f
end

-- the cards in hand, above the menu
local handBox = box(layer, UDim2.fromOffset(700, 92), Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -196))
local handRow = row(handBox, UDim2.fromOffset(10, 8), UDim2.new(1, -20, 1, -16))

-- the menu at the bottom: a title and a row of buttons
local menu = box(layer, UDim2.fromOffset(700, 176), Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -12))
local menuTitle = label(menu, "", 18, N.text, UDim2.fromOffset(14, 8), UDim2.new(1, -28, 0, 24))
local menuRow = row(menu, UDim2.fromOffset(14, 40), UDim2.new(1, -28, 1, -48))

-- the play-by-play while a turn plays out
local feed = box(layer, UDim2.fromOffset(700, 176), Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -12))
local feedText = label(feed, "", 15, N.text, UDim2.fromOffset(14, 8), UDim2.new(1, -160, 1, -16))
feedText.TextYAlignment = Enum.TextYAlignment.Bottom
local fastBtn = button(feed, "x2", "night", 120, function()
	R.speed = if R.speed == 1 then 2 else 1
	request:InvokeServer("rumble_speed", R.speed)
end)
fastBtn.Position = UDim2.new(1, -134, 0, 14)
local skipBtn = button(feed, "Skip", "night", 120, function()
	request:InvokeServer("rumble_speed", 3)
end)
skipBtn.Position = UDim2.new(1, -134, 0, 66)

-- the presses: a panel in the middle, and the big buttons for a touch screen
local pressBox = box(layer, UDim2.fromOffset(460, 250), Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.44))
local pressTitle = label(pressBox, "", 18, N.text, UDim2.fromOffset(14, 8), UDim2.new(1, -28, 0, 24))
local pressChain = label(pressBox, "", 15, N.gold, UDim2.fromOffset(14, 34), UDim2.new(1, -28, 0, 20))
local stage = Instance.new("Frame")
stage.BackgroundTransparency, stage.Position, stage.Size = 1, UDim2.fromOffset(20, 62), UDim2.new(1, -40, 0, 150)
stage.ClipsDescendants = true
stage.Parent = pressBox
local pressHint = label(pressBox, "", 14, N.muted, UDim2.new(0, 14, 1, -30), UDim2.new(1, -28, 0, 22))
local verdict = label(layer, "", 40, N.gold, UDim2.fromScale(0.5, 0.2), UDim2.fromOffset(500, 50))
verdict.AnchorPoint, verdict.TextXAlignment, verdict.Visible = Vector2.new(0.5, 0.5), Enum.TextXAlignment.Center, false
Style.outline(verdict)

local function push(k: string)
	table.insert(R.queue, { k = k, t = os.clock() })
end

local pad = Instance.new("Frame")
pad.BackgroundTransparency, pad.Size, pad.Visible = 1, UDim2.fromScale(1, 1), false
pad.Parent = layer
for _, d in { { "left", 0, 1 }, { "up", 1, 0 }, { "down", 1, 2 }, { "right", 2, 1 } } do
	local k = d[1] :: string
	local b = button(pad, ARROW[k], "night", 76, function()
		push(k)
	end)
	b.Size = UDim2.fromOffset(76, 64)
	b.TextSize = 32
	b.AnchorPoint, b.Position =
		Vector2.new(0, 1), UDim2.new(0, 20 + (d[2] :: number) * 82, 1, -20 - (2 - (d[3] :: number)) * 70)
end
local pressBtn = button(pad, "PRESS", "gold", 180, function()
	push("press")
end)
pressBtn.Size, pressBtn.TextSize = UDim2.fromOffset(180, 120), 28
pressBtn.AnchorPoint, pressBtn.Position = Vector2.new(1, 1), UDim2.new(1, -24, 1, -24)

-- a centred panel: a won level's cards, the end of a stage, the items before one
local panel = box(layer, UDim2.fromOffset(600, 320), Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5))
local panelTitle = label(panel, "", 24, N.gold, UDim2.fromOffset(18, 14), UDim2.new(1, -36, 0, 30))
local panelText = label(panel, "", 15, N.text, UDim2.fromOffset(18, 50), UDim2.new(1, -36, 0, 60))
local panelRow = row(panel, UDim2.fromOffset(18, 116), UDim2.new(1, -36, 0, 130))
local panelFoot = row(panel, UDim2.new(0, 18, 1, -60), UDim2.new(1, -36, 0, 48))

-- the cutscene's bars and title (a card's power attack)
local bars = {}
for k = 0, 1 do
	local b = Style.frame(layer, UDim2.new(1, 0, 0, 90), Color3.new(0, 0, 0))
	b.AnchorPoint, b.Position, b.Visible = Vector2.new(0, k), UDim2.fromScale(0, k), false
	table.insert(bars, b)
end
local cutTitle = label(layer, "", 44, N.gold, UDim2.fromScale(0.5, 0.78), UDim2.fromOffset(900, 56))
cutTitle.AnchorPoint, cutTitle.TextXAlignment, cutTitle.Visible =
	Vector2.new(0.5, 0.5), Enum.TextXAlignment.Center, false
Style.outline(cutTitle)
-- a fired card's flipbook (decision 0162): under the play-by-play, its x2 and Skip, and the title
local films = Instance.new("Frame")
films.Name, films.BackgroundTransparency, films.Size, films.ZIndex = "Films", 1, UDim2.fromScale(1, 1), 0
films.Parent = layer

-- The glow on whatever the planning cursor is on: one, moved from model to model (Roblox draws 31 at most).
local glow = Instance.new("Highlight")
glow.Name, glow.Enabled, glow.DepthMode = "RumbleGlow", false, Enum.HighlightDepthMode.Occluded
glow.FillTransparency, glow.OutlineTransparency = 0.45, 0
TweenService:Create(glow, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
	FillTransparency = 0.75,
}):Play()
local blur = Instance.new("BlurEffect") -- a whip's blur, on this client's camera only
blur.Name, blur.Size = "RumbleWhip", 0

-- The camera's home: behind the team and over their backs, the Legion beyond (SHANNON, 2026-12-06), higher for
-- a tall team and aimed up for a tall Legion. FOV 40 keeps the player's character (Rumble.luau) out of shot.
local function view(): CFrame?
	local c = R.centre
	if c == nil then
		return nil
	end
	local tall = { 9, 9 }
	local f = Workspace:FindFirstChild(R.folder)
	for _, m in if f then f:GetChildren() else {} do
		local hit, side = m:FindFirstChild("Hit") :: BasePart?, m:GetAttribute("Side")
		if hit and (side == 1 or side == 2) then
			tall[side :: number] = math.max(tall[side :: number], hit.Size.Y)
		end
	end
	local eye = (c * CFrame.new(-80, math.max(30, 12 + 1.3 * tall[1]), 0)).Position
	return CFrame.lookAt(eye, (c * CFrame.new(12, -4 + 0.5 * math.max(0, tall[2] - 12), 0)).Position)
end

-- The glow onto model `m` (gold for the team, berry for the Legion), or off; its own edge and coat off meanwhile.
local function light(m: Model?, side: number?)
	for _, h in R.muted do
		h.Enabled = true
	end
	for _, p in R.faded do
		p.LocalTransparencyModifier = 0
	end
	R.muted, R.faded = {}, {}
	glow.Adornee, glow.Enabled = m, m ~= nil
	if m == nil then
		return
	end
	glow.FillColor = if side == 1 then N.gold else N.bad
	glow.OutlineColor = glow.FillColor:Lerp(Color3.new(1, 1, 1), 0.25)
	glow.Parent = Workspace.CurrentCamera
	for _, h in m:GetDescendants() do
		if h:IsA("Highlight") and h.Enabled then
			h.Enabled = false
			table.insert(R.muted, h)
		end
	end
end

-- The camera to `to` (a close shot) or home (which puts the glow out), over `seconds` or at once; the guard holds it.
local function camHome(seconds: number?, to: CFrame?)
	local cam = Workspace.CurrentCamera
	R.shot = to
	if to == nil then
		R.aimed = ""
		light(nil)
	end
	local want = to or view()
	if cam == nil or want == nil then
		return
	end
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 40
	if seconds == nil then
		cam.CFrame = want
		return
	end
	if cam.CFrame.LookVector:Dot(want.LookVector) < -0.17 then
		-- past 100 degrees a tween slerps through a roll and flies through the models: a whip instead, a cut under a
		-- blur landing with a swing about the vertical
		local swing = if cam.CFrame.LookVector:Cross(want.LookVector).Y > 0 then -0.35 else 0.35
		cam.CFrame = CFrame.new(want.Position) * CFrame.Angles(0, swing, 0) * want.Rotation
		blur.Size, blur.Parent = 14, cam
		TweenService:Create(blur, TweenInfo.new(seconds), { Size = 0 }):Play()
	end
	TweenService:Create(cam, TweenInfo.new(seconds, Enum.EasingStyle.Quad), { CFrame = want }):Play()
end

-- Anything else that takes the camera (a respawn, another script) gives it back, on the shot it held.
game:GetService("RunService").RenderStepped:Connect(function()
	local cam = Workspace.CurrentCamera
	if layer.Visible and cam and cam.CameraType ~= Enum.CameraType.Scriptable then
		camHome(nil, R.shot)
	end
end)

local function modelOf(side: number, slot: number): Model?
	local f = Workspace:FindFirstChild(R.folder)
	for _, m in if f then f:GetChildren() else {} do
		if m:GetAttribute("Side") == side and m:GetAttribute("RumbleSlot") == slot then
			return m :: Model
		end
	end
	return nil
end

-- A frontal close shot of model `m` (side 1 the team, 2 the Legion), by the battle's axes: 20 degrees round toward
-- +Z, away from the slant and the front file, far enough and aimed low enough that it stands in the top half of the
-- screen, above the hand of cards and the menu.
local function shot(m: Model, side: number): (CFrame, Vector3)
	local hit = m:FindFirstChild("Hit") :: BasePart?
	local mid = if hit then hit.Position else m:GetPivot().Position + Vector3.new(0, 4, 0)
	local size = if hit then hit.Size else Vector3.new(6, 8, 8)
	local out = (R.centre :: CFrame):VectorToWorldSpace(Vector3.new(if side == 1 then 0.94 else -0.94, 0, 0.34))
	local d = math.max(9, 3.2 * math.max(size.Y, 0.55 * math.max(size.X, size.Z))) + size.Z / 2
	local eye = mid + out * d + Vector3.new(0, size.Y * (if side == 1 then 0.3 else 0.1), 0)
	return CFrame.lookAt(eye, mid - Vector3.new(0, 0.11 * d, 0)), mid
end

-- The camera flicks to model {side, slot} and lights it, or (nil) goes home. Only a change moves it, so the redraw
-- after every choice does not flick again; a model still streaming in is tried again at the next move.
local function aim(side: number?, slot: number?, tries: number?)
	if side == nil then
		if R.aimed ~= "" then
			camHome(0.3)
		end
		return
	end
	local key = `{side}:{slot}`
	local m = modelOf(side, slot :: number)
	if (key == R.aimed and tries == nil) or m == nil or R.centre == nil then
		return
	end
	R.aimed = key
	local cf, mid = shot(m, side)
	light(m, side)
	-- its own side steps out of the shot (it alone, front-on), and whatever else stands between the eye and it fades
	local ray, f = mid - cf.Position, Workspace:FindFirstChild(R.folder)
	for _, o in if f then f:GetChildren() else {} do
		local hit = o:FindFirstChild("Hit") :: BasePart?
		if o ~= m and hit then
			local t = math.max(0, (hit.Position - cf.Position):Dot(ray) / ray:Dot(ray))
			local gone = if o:GetAttribute("Side") == side
				then 1
				elseif t < 0.95 and (cf.Position + ray * t - hit.Position).Magnitude < hit.Size.Magnitude / 2 then 0.8
				else 0
			if gone > 0 then
				for _, p in o:GetDescendants() do
					if p:IsA("BasePart") then
						p.LocalTransparencyModifier = gone
						table.insert(R.faded, p)
					elseif gone == 1 and p:IsA("BillboardGui") and p.Enabled then -- its health bar goes with it
						p.Enabled = false
						table.insert(R.muted, p)
					end
				end
			end
		end
	end
	camHome(0.2, cf)
	if #R.faded == 0 and (tries or 0) < 4 then -- the others may still be streaming in: step them out when they come
		task.delay(0.5, function()
			if R.aimed == key then
				aim(side, slot, (tries or 0) + 1)
			end
		end)
	end
end

-- A card's cutscene: the bars, its name, the camera in close on its animal (gp_cutscene: every card).
local function cutscene(unit: number, card: RumbleRules.Card, seconds: number)
	local u = R.b.team[unit]
	local m = modelOf(1, unit)
	cutTitle.Text = `{string.upper(u.name)} · {STARS[card.stars]} POWER ATTACK`
	cutTitle.Visible, bars[1].Visible, bars[2].Visible = true, true, true
	if m then
		camHome(0.35, (shot(m, 1))) -- the hero's frontal shot; a whip from home
	end
	task.delay(seconds, function()
		cutTitle.Visible, bars[1].Visible, bars[2].Visible = false, false, false
		if R.step == "watching" then
			camHome(0.4)
		end
	end)
end

-- Lets go of the flipbooks a turn loaded (a wasted card never played its own).
local function freeBooks()
	for unit, loaded in R.books do
		Flipbook.free(loaded)
		R.books[unit] = nil
	end
end

-- A fired card's flipbook (gp_cutscene: every card) with its name over it, loaded at GO or now. Returns the
-- event's length: the server lands the card's hits on the book's impact frame and waits out the rest.
local function film(unit: number, card: RumbleRules.Card, book: PowerFlipbooks.Book, alive: () -> boolean): number
	local loaded = R.books[unit]
	R.books[unit] = nil
	if loaded and loaded.book ~= book then
		Flipbook.free(loaded)
		loaded = nil
	end
	local mine = loaded or Flipbook.load(films, book)
	cutTitle.Text = `{string.upper(R.b.team[unit].name)} · {string.upper(book.title)} {STARS[card.stars]}`
	cutTitle.Visible = true
	task.spawn(function()
		task.wait(0.15 / R.speed) -- the server's lead-in to every event, so the film's hit frame is the server's hit
		Flipbook.play(mine, {
			speed = function()
				return R.speed
			end,
			alive = alive,
		})
		cutTitle.Visible = false
		Flipbook.free(mine)
	end)
	local hit, after = PowerFlipbooks.timing(book)
	return hit + after
end

local function flash(text: string, colour: Color3, seconds: number?)
	verdict.Text, verdict.TextColor3, verdict.Visible = text, colour, true
	local mine = text .. os.clock()
	verdict:SetAttribute("Mine", mine)
	task.delay(seconds or 0.45, function()
		if verdict:GetAttribute("Mine") == mine then
			verdict.Visible = false
		end
	end)
end

-- What the plan holds so far: its cards' cost, what a sale gives back, the stamina left.
local function costs(): (number, number, number)
	local b, cost, back = R.b, 0, 0
	for _, a in R.plan.acts do
		for _, c in b.hand do
			if c.id == a.card then
				cost += RumbleRules.COST[c.stars]
			end
		end
	end
	for _, c in b.hand do
		if c.id == R.plan.sell then
			back = RumbleRules.SELL[c.stars]
		end
	end
	return cost, back, b.stamina + back - cost
end

local function actOf(unit: number): Act?
	for _, a in R.plan.acts do
		if a.unit == unit then
			return a
		end
	end
	return nil
end

local function cardById(id: number?): RumbleRules.Card?
	for _, c in R.b.hand do
		if c.id == id then
			return c
		end
	end
	return nil
end

local function dots(n: number): string
	return string.rep("●", n)
end

-- One line for an act: its move and target, item, Guard, card.
local function describe(a: Act): string
	local b = R.b
	local u = b.team[a.unit]
	local t = ""
	if a.kind == "move" then
		local m = RumbleRules.MOVES[u.role][a.move :: number]
		local f = b.foes[a.target or 0]
		t = `{m.name} {dots(m.weight)}`
			.. (if m.heal then "" elseif m.all then " on every foe" elseif f then ` → {f.name}` else "")
	elseif a.kind == "item" then
		local slot = b.items[a.item or 0]
		local ally = b.team[a.ally or 0]
		t = RumbleRules.ITEMS[slot.id].name .. (if ally then ` → {ally.name}` else "")
	else
		t = "Guard"
	end
	local c = cardById(a.card)
	if c then
		t ..= `  + {SUIT[c.suit].short} {STARS[c.stars]}`
	end
	return t
end

-- Whether card `c` may go on the act being planned, and why not.
local function playable(c: RumbleRules.Card, a: Act): (boolean, string)
	local u = R.b.team[a.unit]
	if R.plan.sell == c.id then
		return false, "sold"
	end
	for _, x in R.plan.acts do
		if x.card == c.id then
			return false, "on another animal"
		end
	end
	if u.role == "titan" then
		return false, "the Titan takes no card"
	elseif c.suit ~= u.role then
		return false, `only a {SUIT[c.suit].name} animal`
	elseif c.suit == "attack" and a.kind ~= "move" then
		return false, "needs a move"
	end
	local _, _, left = costs()
	if RumbleRules.COST[c.stars] > left then
		return false, "not enough stamina"
	end
	return true, ""
end

local finish -- (set below) the act being planned is done

-- The cursor onto option n: a white edge on its button or card and on its animal's plate (none on a touch screen,
-- which has no keys), and the camera on that animal, else on the one being planned, else home.
local function point(n: number)
	for _, r in R.rung do
		r[1].Color, r[1].Thickness = r[2], r[3]
	end
	R.rung, R.cursor = {}, n
	local o = R.opts[n]
	if o == nil then
		return
	end
	local edges: { GuiObject } = if Style.touch() then {} else { o.gui }
	local pf = if o.side then R.plates[o.side][o.slot :: number] else nil
	if pf and #edges > 0 then
		table.insert(edges, pf)
	end
	for _, g in edges do
		local s = (g:FindFirstChild("Face") or g):FindFirstChildOfClass("UIStroke")
		if s then
			table.insert(R.rung, { s, s.Color, s.Thickness })
			s.Color, s.Thickness = N.text, 4
		end
	end
	if o.side then
		aim(o.side, o.slot)
	elseif R.pending then
		aim(1, R.pending.unit)
	else
		aim(nil)
	end
end

-- An option the keys can reach, in screen order. Hovering it, or its animal's plate, moves the cursor there too.
local function opt(gui: GuiObject, fn: () -> (), side: number?, slot: number?)
	table.insert(R.opts, { gui = gui, fn = fn, side = side, slot = slot })
	local n = #R.opts
	gui.Selectable = false -- Roblox's own gamepad selection would take the d-pad and A as well
	local function hover()
		if R.cursor ~= n and menu.Visible then
			point(n)
		end
	end
	gui.MouseEnter:Connect(hover)
	local pf = if side then R.plates[side][slot :: number] else nil
	if pf then
		pf.MouseEnter:Connect(hover)
	end
end

-- A key while planning: left/up and right/down move round the options, press chooses, back drops the animal being
-- planned (as Back does).
local function nav(k: string)
	local n, o = #R.opts, R.opts[R.cursor]
	if (k == "left" or k == "up" or k == "right" or k == "down") and n > 0 then
		Style.sound("hover")
		point((R.cursor - 1 + (if k == "left" or k == "up" then -1 else 1)) % n + 1)
	elseif k == "press" and o then
		Style.sound(if o.gui:GetAttribute("Kind") == "nightOff" then "denied" else "press")
		task.spawn(o.fn) -- an error must not cost the Sink (Space would jump)
	elseif k == "back" and R.pending then
		Style.sound("press")
		R.pending, R.step = nil, "who"
		App.rumbleDraw()
	end
end

-- the hand: each card's suit, stars, cost and chain; a tap puts it on the animal being planned; Sell
local function drawHand()
	Style.clear(handRow)
	local b = R.b
	local planning = R.step ~= "pressing" and R.step ~= "dodging" and R.step ~= "watching" and R.step ~= "over"
	handBox.Size = UDim2.fromOffset(700, if #b.hand > 6 then 174 else 92) -- six fit a row; the deck's 12 fit two
	for k, c in b.hand do
		local suit = SUIT[c.suit]
		local f = Style.glass(handRow, UDim2.fromOffset(100, 74), 10)
		f.LayoutOrder = k;
		(f:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = suit.colour
		label(f, `{suit.short} {STARS[c.stars]}`, 17, suit.colour, UDim2.fromOffset(8, 4), UDim2.fromOffset(88, 22))
		local on = nil
		for _, a in R.plan.acts do
			if a.card == c.id then
				on = b.team[a.unit].name
			end
		end
		local line = if R.plan.sell == c.id
			then `sold +{RumbleRules.SELL[c.stars]}`
			elseif on then `on {on}`
			else `{RumbleRules.COST[c.stars]} stam · {RumbleRules.CHAIN[c.stars]} chain`
		label(f, line, 12, N.muted, UDim2.fromOffset(8, 26), UDim2.fromOffset(88, 18))
		if planning and R.step == "card" and R.pending and playable(c, R.pending) then
			(f:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = N.gold
			local pick = Instance.new("TextButton")
			pick.BackgroundTransparency, pick.Text, pick.Size, pick.ZIndex = 1, "", UDim2.fromScale(1, 1), 5
			pick.Parent = f
			local function choose()
				(R.pending :: Act).card = c.id
				finish()
			end
			pick.Activated:Connect(choose)
			opt(f, choose)
		elseif planning and not b.sold and R.plan.sell == nil and on == nil and R.step ~= "review" then
			local sell = Style.button(f, `Sell +{RumbleRules.SELL[c.stars]}`, function()
				R.plan.sell = c.id
				App.rumbleDraw()
			end, "night", UDim2.fromOffset(84, 24))
			sell.TextSize, sell.Position = 12, UDim2.fromOffset(8, 46)
		end
	end
	if #b.hand == 0 then
		label(
			handRow,
			"No cards in hand: more come after each won level",
			14,
			N.muted,
			UDim2.new(),
			UDim2.fromOffset(500, 30)
		)
	end
end

-- the review: the chain in order, each card's number against the most the chain can be by then
local function reviewLines(): string
	local b, lines, most = R.b, {}, 0
	if R.plan.rumble then
		table.insert(lines, "RUMBLE! first: mash for extra hits")
	end
	local horn = 0
	for _, a in R.plan.acts do
		if a.kind == "item" and b.items[a.item or 0].id == "horn" then
			horn += RumbleRules.HORN
		end
	end
	for k, a in R.plan.acts do
		local u = b.team[a.unit]
		if a.kind == "move" then
			most += RumbleRules.MOVES[u.role][a.move :: number].weight
		end
		local line = `{k}. {u.name}: {describe(a)}`
		local c = cardById(a.card)
		if c then
			local need = math.max(0, RumbleRules.CHAIN[c.stars] - horn)
			line ..= if most >= need
				then `   (needs {need}, up to {most} by then)`
				else `   (needs {need}, only {most} by then: WASTED)`
			most += c.stars + 1
		end
		table.insert(lines, line)
	end
	for _, combo in RumbleRules.combos(b, R.plan) do
		table.insert(
			lines,
			`Combo: {combo.n} x {STARS[combo.stars]}` .. (if combo.n >= 3 then " and the Titan joins!" else "!")
		)
	end
	return table.concat(lines, "\n")
end

local runTurn, runDodges -- (set below)

local function drawMenu()
	Style.clear(menuRow)
	local b = R.b
	local p = R.pending
	local function back()
		R.pending, R.step = nil, "who"
		App.rumbleDraw()
	end
	local function item(text: string, kind: string, w: number, fn: () -> (), side: number?, slot: number?)
		opt(button(menuRow, text, kind, w, fn), fn, side, slot)
	end
	if R.step == "who" then
		menuTitle.Text = if #R.plan.acts == 0
			then "Tap your animals in the order they attack"
			else "Next: tap the animal that goes next"
		for i, u in b.team do
			if u.hp > 0 and actOf(i) == nil then
				item(u.name, "nightMain", 150, function()
					R.pending, R.step = { unit = i, kind = "move" }, "action"
					App.rumbleDraw()
				end, 1, i)
			end
		end
		if #R.plan.acts > 0 or R.plan.sell then
			item("Change plan", "night", 150, function()
				R.plan, R.pending, R.step = { acts = {} }, nil, "who"
				App.rumbleDraw()
			end)
		end
	elseif R.step == "action" and p then
		local u = b.team[p.unit]
		menuTitle.Text = `{u.name} ({ROLE[u.role]}): a move, an item or Guard`
		for k, m in RumbleRules.MOVES[u.role] do
			item(`{m.name} {dots(m.weight)}`, "nightMain", 150, function()
				p.kind, p.move = "move", k
				R.step = if m.all or m.heal then "card" else "target"
				if R.step == "card" then
					p.target = nil
					for j, f in b.foes do
						if f.hp > 0 and p.target == nil then
							p.target = j -- (the rules want a standing foe even for a move on every foe)
						end
					end
				end
				App.rumbleDraw()
			end)
		end
		for k, slot in b.items do
			local used = 0
			for _, a in R.plan.acts do
				if a.kind == "item" and a.item == k then
					used += 1
				end
			end
			if slot.left - used > 0 then
				item(RumbleRules.ITEMS[slot.id].name, "night", 150, function()
					p.kind, p.item, p.move, p.target = "item", k, nil, nil
					R.step = if slot.id == "feather" or slot.id == "pods" then "ally" else "card"
					App.rumbleDraw()
				end)
			end
		end
		item("Guard", "night", 110, function()
			p.kind, p.move, p.target = "guard", nil, nil
			R.step = "card"
			App.rumbleDraw()
		end)
		item("Back", "night", 90, back)
	elseif R.step == "target" and p then
		menuTitle.Text = `Who does {RumbleRules.MOVES[b.team[p.unit].role][p.move :: number].name} hit?`
		for j, f in b.foes do
			if f.hp > 0 then
				item(f.name, "nightMain", 160, function()
					p.target, R.step = j, "card"
					App.rumbleDraw()
				end, 2, j)
			end
		end
		item("Back", "night", 90, back)
	elseif R.step == "ally" and p then
		local slot = b.items[p.item :: number]
		menuTitle.Text = `Who gets the {RumbleRules.ITEMS[slot.id].name}?`
		for i, u in b.team do
			if (slot.id == "feather") == (u.hp <= 0) then
				item(u.name, "nightMain", 150, function()
					p.ally, R.step = i, "card"
					App.rumbleDraw()
				end, 1, i)
			end
		end
		item("Back", "night", 90, back)
	elseif R.step == "card" and p then
		local any = false
		for _, c in b.hand do
			any = any or playable(c, p)
		end
		menuTitle.Text = if any
			then `A power card on {b.team[p.unit].name}? Tap a lit card in your hand`
			else `{b.team[p.unit].name}: no card it can take now`
		item("No card", "nightMain", 150, function()
			finish()
		end)
		item("Back", "night", 90, back)
	elseif R.step == "review" then
		menuTitle.Text = "Your chain: check it, then GO!"
		local lines = label(menuRow, reviewLines(), 14, N.text, UDim2.new(), UDim2.fromOffset(500, 120))
		lines.TextYAlignment = Enum.TextYAlignment.Top
		local side = Instance.new("Frame")
		side.BackgroundTransparency, side.Size = 1, UDim2.fromOffset(140, 120)
		Style.list(side, 8)
		side.Parent = menuRow
		local _, why = RumbleRules.check(b, R.plan)
		local function go()
			if RumbleRules.check(R.b, R.plan) then
				R.step = "pressing"
				App.rumbleDraw()
				task.spawn(runTurn)
			end
		end
		opt(button(side, if why then `({why})` else "GO!", if why then "nightOff" else "gold", 140, go), go)
		local function again()
			R.plan, R.pending, R.step = { acts = {} }, nil, "who"
			App.rumbleDraw()
		end
		opt(button(side, "Change plan", "night", 140, again), again)
		if rumbleBtn.Visible then
			table.insert(R.opts, { gui = rumbleBtn, fn = toggleRumble }) -- persistent: no hover hookup
		end
	end
end

finish = function()
	local p = R.pending :: Act
	table.insert(R.plan.acts, p)
	R.pending = nil
	local left = false
	for i, u in R.b.team do
		left = left or (u.hp > 0 and actOf(i) == nil)
	end
	R.step = if left then "who" else "review"
	App.rumbleDraw()
end

-- Everything the battle shows, from the battle and the plan.
App.rumbleDraw = function()
	local b = R.b
	if b == nil then
		return
	end
	local planning = R.step ~= "pressing" and R.step ~= "dodging" and R.step ~= "watching" and R.step ~= "over"
	status.Text = `Level {b.level}/{RumbleRules.LEVELS} · Wave {b.wave}/{#b.waves} · Turn {b.turn}`
	local _, back, left = costs()
	stamina.Text = if planning or R.step == "pressing"
		then `Stamina {left}/{b.cap}` .. (if back > 0 then ` (+{back} sold)` else "")
		else `Stamina {b.stamina}/{b.cap}`
	meterSet(b.rumble / RumbleRules.FULL)
	meterText.Text = if b.rumble >= RumbleRules.FULL then "Rumble meter FULL" else `Rumble {b.rumble}%`
	rumbleBtn.Visible = planning and b.rumble >= RumbleRules.FULL
	rumbleBtn.Text = if R.plan.rumble then "RUMBLE! on" else "RUMBLE!"
	leaveBtn.Visible = R.step ~= "pressing" and R.step ~= "dodging"

	Style.clear(teamCol)
	R.plates = { {}, {} }
	for i, u in b.team do
		local a = actOf(i)
		local order = 0
		for k, x in R.plan.acts do
			if x == a then
				order = k
			end
		end
		local line = if u.hp <= 0
			then "Fallen"
			elseif a and planning then `{order}. {describe(a)}`
			elseif R.pending and R.pending.unit == i and planning then "Planning..."
			elseif planning then "Tap to plan"
			else ""
		local edge = if R.pending and R.pending.unit == i and planning then N.gold else nil
		R.plates[1][i] = plate(
			teamCol,
			`{u.name} · {ROLE[u.role]}  {u.hp}/{u.maxHp}`,
			u.hp,
			u.maxHp,
			line,
			edge,
			function()
				if R.step == "who" and u.hp > 0 and actOf(i) == nil then
					R.pending, R.step = { unit = i, kind = "move" }, "action"
					App.rumbleDraw()
				elseif R.step == "ally" and R.pending then
					local slot = b.items[R.pending.item :: number]
					if (slot.id == "feather") == (u.hp <= 0) then
						R.pending.ally, R.step = i, "card"
						App.rumbleDraw()
					end
				end
			end
		)
		R.plates[1][i].LayoutOrder = i
	end
	Style.clear(foeCol)
	for j, f in b.foes do
		local intent = ""
		if f.hp > 0 then
			local t = b.team[f.target]
			intent = `{f.next.name}{if f.next.hits > 1 then " x" .. f.next.hits else ""} → {if t then t.name else "?"}`
				.. (if f.card and f.next.name == f.card.name then "  (CARD)" else "")
		end
		local tag = if f.boss then "  BOSS" elseif f.elite then "  ELITE" else ""
		local edge = if R.step == "target" and f.hp > 0 then N.gold else nil
		R.plates[2][j] = plate(
			foeCol,
			`{f.name}{tag}  {f.hp}/{f.maxHp}`,
			f.hp,
			f.maxHp,
			if f.hp > 0 then intent else "Down",
			edge,
			function()
				if R.step == "target" and R.pending and f.hp > 0 then
					R.pending.target, R.step = j, "card"
					App.rumbleDraw()
				end
			end
		)
		R.plates[2][j].LayoutOrder = j
	end

	handBox.Visible = planning
	menu.Visible = planning
	feed.Visible = R.step == "watching"
	pressBox.Visible = R.step == "pressing" or R.step == "dodging"
	pad.Visible = pressBox.Visible
	panel.Visible = R.step == "over"
	if planning then
		if R.navStep ~= R.step then
			R.navStep, R.cursor = R.step, 1 -- a new step starts on its first option
		end
		R.opts = {}
		drawHand()
		drawMenu()
		point(math.clamp(R.cursor, 1, math.max(1, #R.opts)))
	else
		R.navStep = "" -- the next plan starts on its first animal
	end
end

-- The press runner ---------------------------------------------------------------------------------------

local function take(): (string?, number?)
	local e = table.remove(R.queue, 1)
	if e then
		return e.k, e.t
	end
	return nil, nil
end

local function widget(): Frame
	Style.clear(stage)
	local f = Instance.new("Frame")
	f.BackgroundTransparency, f.Size = 1, UDim2.fromScale(1, 1)
	f.Parent = stage
	return f
end

local function circle(parent: Instance, d: number, colour: Color3, thick: number): Frame
	local c = Instance.new("Frame")
	c.AnchorPoint, c.Position, c.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(d, d)
	c.BackgroundTransparency = 1
	Style.round(c, 999)
	Style.stroke(c, colour, thick)
	c.Parent = parent
	return c
end

-- A timed press whose mark comes `mark` seconds in, needing key `want` ("press" or a direction); `draw(f)`
-- shows it with f = 1 at the mark. A press of the wrong direction is a Miss.
local function timed(draw: (f: number) -> (), mark: number, want: string, wide: number): string
	R.queue = {}
	local t0 = os.clock()
	local late = mark + RumbleRules.WINDOW.good * wide / 1000
	while true do
		local k, at = take()
		if k == want then
			return RumbleRules.judge(((at :: number) - t0 - mark) * 1000, wide)
		elseif k and ARROW[k] then
			return "miss" -- the wrong way (or a direction when a press was wanted)
		end
		local t = os.clock() - t0
		if t > late then
			return "miss"
		end
		draw(t / mark)
		task.wait()
	end
end

-- Tap: a ring closes on the mark.
local function tapPress(want: string?, wide: number?): string
	local f = widget()
	circle(f, 70, N.gold, 4)
	local ring = circle(f, 220, N.lilac, 3)
	if want and ARROW[want] then
		local l = label(f, ARROW[want], 44, N.gold, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(70, 60))
		l.AnchorPoint, l.TextXAlignment = Vector2.new(0.5, 0.5), Enum.TextXAlignment.Center
	end
	pressHint.Text = if want and ARROW[want]
		then `Press {ARROW[want]} as the ring meets the circle`
		else "Press (Space) as the ring meets the circle"
	return timed(function(x: number)
		local d = 70 + 150 * math.max(0, 1 - x)
		ring.Size = UDim2.fromOffset(d, d)
	end, 0.9, want or "press", wide or 1)
end

-- Stop: a needle sweeps across; stop it in the gold zone.
local function stopPress(wide: number?): string
	local f = widget()
	local bar = Style.frame(f, UDim2.new(1, 0, 0, 24), N.key)
	bar.Position = UDim2.fromScale(0, 0.4)
	Style.round(bar, 8)
	local zone = Style.frame(bar, UDim2.fromScale(0.16 * (wide or 1), 1), N.gold)
	zone.AnchorPoint, zone.Position = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0)
	local needle = Style.frame(f, UDim2.fromOffset(6, 56), N.text)
	needle.AnchorPoint = Vector2.new(0.5, 0)
	needle.Position = UDim2.new(0, 0, 0.4, -16)
	pressHint.Text = "Press (Space) when the needle is in the gold"
	return timed(function(x: number)
		needle.Position = UDim2.new(math.min(1, x * 0.5), 0, 0.4, -16)
	end, 1.1, "press", wide or 1)
end

-- Combo: three directions in order.
local function comboPress(keys: { string }): string
	local f = widget()
	local labels = {}
	for i, k in keys do
		local l = label(f, ARROW[k], 48, N.text, UDim2.new(0.5, (i - 2) * 90, 0.5, 0), UDim2.fromOffset(80, 64))
		l.AnchorPoint, l.TextXAlignment = Vector2.new(0.5, 0.5), Enum.TextXAlignment.Center
		labels[i] = l
	end
	pressHint.Text = "Press the three directions in order"
	R.queue = {}
	local t0, at = os.clock(), 1
	while true do
		local k, t = take()
		if k and ARROW[k] then
			if k ~= keys[at] then
				return "miss"
			end
			labels[at].TextColor3 = N.gold
			at += 1
			if at > #keys then
				return RumbleRules.comboGrade((t :: number) - t0)
			end
		end
		if os.clock() - t0 > RumbleRules.COMBO_SECONDS.good then
			return "miss"
		end
		task.wait()
	end
end

-- Mash: as many presses as you can; returns how many.
local function mashPress(title: string?): number
	local f = widget()
	local count = label(f, "0", 56, N.gold, UDim2.fromScale(0.5, 0.45), UDim2.fromOffset(200, 70))
	count.AnchorPoint, count.TextXAlignment = Vector2.new(0.5, 0.5), Enum.TextXAlignment.Center
	pressHint.Text = (title or "MASH!") .. " Press (Space) as fast as you can"
	R.queue = {}
	local t0, n = os.clock(), 0
	while os.clock() - t0 < RumbleRules.MASH_SECONDS do
		local k = take()
		if k == "press" then
			n += 1
			count.Text = tostring(n)
		end
		task.wait()
	end
	return n
end

local function press(p: RumbleRules.Press): string
	if p.kind == "tap" then
		return tapPress()
	elseif p.kind == "stop" then
		return stopPress()
	elseif p.kind == "combo" then
		return comboPress(p.keys :: { string })
	else
		return RumbleRules.mashGrade(mashPress())
	end
end

local function graded(g: string)
	local look = GRADE[g]
	flash(look[1], look[2])
	task.wait(0.3)
end

-- The plan's power cards' flipbooks start loading as the presses begin.
local function loadBooks(b: RumbleRules.Battle, plan: RumbleRules.Plan)
	freeBooks()
	for _, a in plan.acts do
		local c, u = cardById(a.card), b.team[a.unit]
		local book = if c and u then PowerFlipbooks.of(u.s, u.v, c.stars) else nil
		if book then
			R.books[a.unit] = Flipbook.load(films, book)
		end
	end
end

-- The turn's presses, then the plan and grades to the server.
runTurn = function()
	local b, plan = R.b, R.plan
	local grades, chain, mash = {}, 0, 0
	loadBooks(b, plan)
	for _, seg in RumbleRules.presses(b, plan) do
		local u = b.team[seg.unit]
		if seg.kind == "power" then
			local card = seg.card :: RumbleRules.Card
			if chain < (seg.need :: number) then
				flash(`{u.name}'s {STARS[card.stars]} card is WASTED ({chain} of {seg.need})`, N.bad, 1)
				task.wait(1)
				continue
			end
			flash(`{STARS[card.stars]} POWER ATTACK!`, N.gold, 0.8)
			task.wait(0.8)
		end
		for k, p in seg.presses do
			pressTitle.Text = if seg.kind == "rumble"
				then "RUMBLE! The Titan leads the stampede"
				elseif
					seg.kind == "power"
				then `{u.name}: {STARS[(seg.card :: RumbleRules.Card).stars]} power ({k}/{#seg.presses})`
				else `{u.name}: {describe(actOf(seg.unit) :: Act)} ({k}/{#seg.presses})`
			pressChain.Text = `Chain {chain}`
			local g
			if seg.kind == "rumble" then
				mash = mashPress("RUMBLE!")
				g = RumbleRules.mashGrade(mash)
			else
				g = press(p)
			end
			table.insert(grades, g)
			if seg.kind ~= "rumble" and g ~= "miss" then
				chain += 1
			end
			pressChain.Text = `Chain {chain}`
			graded(g)
		end
	end
	R.step = "watching"
	App.rumbleDraw()
	local ok, code = request:InvokeServer(
		"rumble_turn",
		RumbleRules.encode(plan),
		RumbleRules.encodeGrades(grades),
		math.min(mash, 200)
	)
	if not ok then
		Style.toast(screen, REFUSED[code] or `Can't do that ({code})`, nil, "bad")
		R.plan, R.pending, R.step = { acts = {} }, nil, "who"
		App.rumbleDraw()
	end
end

-- The Legion's turn: a dodge for every hit, then the grades to the server.
runDodges = function()
	local b = R.b
	R.step = "dodging"
	App.rumbleDraw()
	flash("THEIR TURN: DODGE!", N.bad, 1)
	task.wait(1.1)
	local grades = {}
	for k, d in b.dodges do
		local f, u = b.foes[d.foe], b.team[d.unit]
		pressTitle.Text = `{f.name}: {d.name} → {u.name} ({k}/{#b.dodges})`
		pressChain.Text = if b.smoke then "Smoke Gourd: wider windows" else ""
		local wide = u.wide * (if b.smoke then RumbleRules.SMOKE else 1)
		local g = if d.press.kind == "stop" then stopPress(wide) else tapPress((d.press.keys :: { string })[1], wide)
		table.insert(grades, g)
		graded(g)
	end
	R.step = "watching"
	App.rumbleDraw()
	local ok, code = request:InvokeServer("rumble_dodge", RumbleRules.encodeGrades(grades))
	if not ok then
		Style.toast(screen, REFUSED[code] or `Can't do that ({code})`, nil, "bad")
	end
end

-- The play-by-play of `events`, line by line as the server plays them.
local function narrate(events: { any })
	local b = R.b
	local lines = {}
	local function say(text: string)
		table.insert(lines, text)
		while #lines > 6 do
			table.remove(lines, 1)
		end
		feedText.Text = table.concat(lines, "\n")
	end
	local function foe(j: number): string
		local f = b.foes[j]
		return if f then f.name else "a foe"
	end
	local function hitText(hits: { any }?): string
		local list = hits or {}
		local parts, down, same = {}, 0, true
		for _, h in list do
			table.insert(parts, `{h.dmg} to {foe(h.foe)}` .. (if h.ko then " (down!)" else ""))
			down += if h.ko then 1 else 0
			same = same and h.dmg == list[1].dmg
		end
		if #list >= 3 and same then -- a hit on every foe: one short line
			return `{list[1].dmg} to each of {#list} foes` .. (if down > 0 then ` ({down} down!)` else "")
		end
		return if #parts > 0 then table.concat(parts, ", ") else "no damage"
	end
	local function counts(gs: { string }?): string
		local n = { perfect = 0, great = 0, good = 0, miss = 0 }
		for _, g in gs or {} do
			n[g] += 1
		end
		local out = {}
		for _, g in { "perfect", "great", "good", "miss" } do
			if n[g] > 0 then
				table.insert(out, `{n[g]} {GRADE[g][1]}`)
			end
		end
		return table.concat(out, " ")
	end
	feedText.Text = ""
	local token = {}
	R.narrating = token
	for _, e in events do
		if R.narrating ~= token then
			return
		end
		local u = if e.unit then b.team[e.unit] else nil
		local name = if u then u.name else ""
		local lasts = TAKES[e.t] or 0.15 -- how long the server takes over it
		if e.t == "sell" then
			say(
				`Sold a {SUIT[e.card.suit].short} {STARS[e.card.stars]} card: +{RumbleRules.SELL[e.card.stars]} stamina`
			)
		elseif e.t == "rumble" then
			say(`RUMBLE! {e.mash} mashes: {hitText(e.hits)}`)
		elseif e.t == "move" then
			say(
				`{name} · {e.name} ({counts(e.grades)}): `
					.. (if e.heal then `heals {b.team[e.heal.unit].name} +{e.heal.amount}` else hitText(e.hits))
			)
		elseif e.t == "guard" then
			say(`{name} guards: half damage this turn, +1 stamina`)
		elseif e.t == "item" then
			say(`{name} uses the {RumbleRules.ITEMS[e.item].name}`)
		elseif e.t == "card" then
			if e.fired then
				local book = if u then PowerFlipbooks.of(u.s, u.v, e.card.stars) else nil
				if book then
					lasts = 0.15
						+ film(e.unit, e.card, book, function()
							return R.narrating == token and layer.Visible
						end)
				else
					cutscene(e.unit, e.card, TAKES.card / R.speed)
				end
				say(`{name} · {STARS[e.card.stars]} POWER ATTACK ({counts(e.grades)}): {hitText(e.hits)}`)
			else
				lasts = 0.15
				say(`{name}'s {STARS[e.card.stars]} card is wasted: the chain was {e.chain} of {e.need}`)
			end
		elseif e.t == "combo" then
			say(`COMBO {e.stars} x{#e.units}` .. (if e.titan then " with the Titan" else "") .. `: {hitText(e.hits)}`)
		elseif e.t == "hit" then
			say(
				`{foe(e.foe)} · {e.name} → {b.team[e.unit].name}: {GRADE[e.grade][1]}, `
					.. (if e.dmg > 0 then `{e.dmg} damage` else "no damage")
					.. (if e.back then `, hit back for {e.back.dmg}` else "")
			)
		elseif e.t == "wave" then
			say(`Wave {e.wave} comes on!`)
		elseif e.t == "won" then
			say(`Level {e.level} won! Grade {e.grade}`)
		elseif e.t == "lost" then
			say("Your team is down.")
		end
		local t = 0 -- frame by frame at the speed, like the server's holds, so x2 keeps the two together
		while t < lasts and R.narrating == token do
			t += task.wait() * R.speed
		end
	end
end

-- A won level's cards, or the end of a stage.
local function drawPanel()
	local b = R.b
	Style.clear(panelRow)
	Style.clear(panelFoot)
	if b.phase == "pick" then
		panelTitle.Text = `Level {b.level} won! Grade {RumbleRules.letter(b.pays)}`
		panelText.Text = `Pick one or two cards for your hand (it carries to level {b.level + 1}).`
		for _, c in b.offer do
			local chosen = table.find(R.picks, c.id) ~= nil
			local suit = SUIT[c.suit]
			button(panelRow, `{suit.short} {STARS[c.stars]}`, if chosen then "gold" else "night", 120, function()
				local k = table.find(R.picks, c.id)
				if k then
					table.remove(R.picks, k)
				elseif #R.picks < RumbleRules.PICKS then
					table.insert(R.picks, c.id)
				end
				drawPanel()
			end)
		end
		button(panelFoot, "Next level", if #R.picks > 0 then "gold" else "nightOff", 180, function()
			if #R.picks > 0 then
				local ids = table.concat(R.picks, ",")
				R.picks = {}
				request:InvokeServer("rumble_pick", ids)
			end
		end)
	else
		local won = b.phase == "cleared"
		panelTitle.Text = if won then "Stage cleared!" else `The Legion won at level {b.level}`
		panelText.Text = if won
			then "All ten levels. The Rumble meter empties for the next stage."
			else "Back to level 1 of the stage, with a fresh hand."
		button(panelFoot, "Again", "gold", 160, function()
			request:InvokeServer("rumble_again")
		end)
	end
	button(panelFoot, "Leave", "night", 140, function()
		request:InvokeServer("rumble_leave")
	end)
end

-- The keys while a battle is on: Space and Enter press, WASD and the arrows are directions; none walks.
local KEYS = {
	[Enum.KeyCode.Space] = "press",
	[Enum.KeyCode.Return] = "press",
	[Enum.KeyCode.ButtonA] = "press",
	[Enum.KeyCode.W] = "up",
	[Enum.KeyCode.Up] = "up",
	[Enum.KeyCode.S] = "down",
	[Enum.KeyCode.Down] = "down",
	[Enum.KeyCode.A] = "left",
	[Enum.KeyCode.Left] = "left",
	[Enum.KeyCode.D] = "right",
	[Enum.KeyCode.Right] = "right",
	[Enum.KeyCode.DPadUp] = "up",
	[Enum.KeyCode.DPadDown] = "down",
	[Enum.KeyCode.DPadLeft] = "left",
	[Enum.KeyCode.DPadRight] = "right",
	[Enum.KeyCode.ButtonB] = "back",
	[Enum.KeyCode.Backspace] = "back",
} :: { [Enum.KeyCode]: string }
local function bindKeys(on: boolean)
	if not on then
		ContextActionService:UnbindAction("RumbleKeys")
		return
	end
	local list = {}
	for k in KEYS do
		table.insert(list, k)
	end
	table.insert(list, Enum.KeyCode.Thumbstick1)
	R.stick = false
	ContextActionService:BindActionAtPriority("RumbleKeys", function(_, state, input)
		local k = KEYS[input.KeyCode]
		if input.KeyCode == Enum.KeyCode.Thumbstick1 then -- comes as Change: one step per push past 0.6, again under 0.3
			local p = input.Position
			local big = math.max(math.abs(p.X), math.abs(p.Y))
			k = nil
			if big < 0.3 then
				R.stick = false
			elseif big > 0.6 and not R.stick then
				R.stick = true
				k = if math.abs(p.X) >= math.abs(p.Y)
					then (if p.X > 0 then "right" else "left")
					else (if p.Y > 0 then "up" else "down")
			end
		elseif state ~= Enum.UserInputState.Begin then
			k = nil
		end
		if k and menu.Visible then
			nav(k)
		elseif k and k ~= "back" then -- "back" would grade as nothing, but keep it out of the presses
			push(k)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 10, table.unpack(list))
end

local function open()
	if layer.Visible then
		return
	end
	layer.Visible = true
	S.fighting = true
	screen:SetAttribute("Night", true)
	GuiService.TouchControlsEnabled = false
	Hud.navShown()
	R.fov = if Workspace.CurrentCamera then Workspace.CurrentCamera.FieldOfView else 70
	bindKeys(true)
end

local function close()
	layer.Visible = false
	R.b, R.narrating = nil, nil
	R.speed = 1 -- the server starts every battle at x1
	freeBooks()
	light(nil)
	R.shot, R.aimed, blur.Size = nil, "", 0
	bindKeys(false)
	S.fighting = false
	screen:SetAttribute("Night", false)
	GuiService.TouchControlsEnabled = true
	Hud.navShown()
	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = R.fov
	end
end

fx.OnClientEvent:Connect(function(kind: string, payload: any)
	if kind ~= "rumble" then
		return
	end
	if payload.closed then
		close()
		return
	end
	local first = R.b == nil
	if first or not payload.events then -- (a turn plays out from the battle as it stood: its end comes next)
		R.b = payload.battle
	end
	R.busy, R.folder, R.centre = payload.busy, payload.folder, payload.centre
	open()
	if first then
		camHome()
	end
	if payload.events then -- a turn plays out
		R.step = "watching"
		App.rumbleDraw()
		task.spawn(narrate, payload.events)
		return
	end
	if R.busy then
		return
	end
	R.narrating = nil
	camHome(0.4)
	local phase = R.b.phase
	if phase == "plan" then
		R.plan, R.pending, R.step = { acts = {} }, nil, "who"
		App.rumbleDraw()
	elseif phase == "dodge" then
		task.spawn(runDodges)
	else
		R.step = "over"
		App.rumbleDraw()
		drawPanel()
	end
end)

-- Before a battle: the two items for its slots (gp_item_bag), then Start.
local picker = box(root, UDim2.fromOffset(560, 300), Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5))
picker.Visible, picker.ZIndex = false, 26
label(picker, "Rumble Turns (greybox)", 24, N.gold, UDim2.fromOffset(18, 14), UDim2.new(1, -36, 0, 30))
label(
	picker,
	"Your team (or a test team) against ten levels of the Legion. Pick two items for your slots. Nothing is saved or paid.",
	15,
	N.text,
	UDim2.fromOffset(18, 50),
	UDim2.new(1, -36, 0, 44)
)
local pickerRow = row(picker, UDim2.fromOffset(18, 104), UDim2.new(1, -36, 0, 110))
local pickerFoot = row(picker, UDim2.new(0, 18, 1, -60), UDim2.new(1, -36, 0, 48))
local function drawPicker()
	Style.clear(pickerRow)
	for _, id in { "pods", "feather", "gourd", "horn" } do
		local it = RumbleRules.ITEMS[id]
		button(pickerRow, it.name, if R.items[id] then "gold" else "night", 250, function()
			local n = 0
			for _, on in R.items do
				n += if on then 1 else 0
			end
			if R.items[id] then
				R.items[id] = nil
			elseif n < 2 then
				R.items[id] = true
			end
			drawPicker()
		end)
	end
end
button(pickerFoot, "Start", "gold", 160, function()
	local ids = {}
	for id, on in R.items do
		if on then
			table.insert(ids, id)
		end
	end
	picker.Visible = false
	local ok, code = request:InvokeServer("rumble_start", table.concat(ids, ","))
	if not ok then
		Style.toast(screen, REFUSED[code] or `Can't do that ({code})`, nil, "bad")
	end
end)
button(pickerFoot, "Cancel", "night", 140, function()
	picker.Visible = false
end)

-- the way in: the admin menu's Spawn tab (decision 0161: admins only while it is a greybox)
if App.adminTests then
	Style.button(App.adminTests, "Rumble Turns (greybox)", function()
		App.show(nil)
		drawPicker()
		picker.Visible = true
	end, "primary", UDim2.new(1, 0, 0, 44)).LayoutOrder =
		-2
end

return nil
