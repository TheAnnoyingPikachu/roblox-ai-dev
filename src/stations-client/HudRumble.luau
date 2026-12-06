--!strict
-- Rumble Turns (decisions 0161, 0163 and 0164, the official version): the battle's screens over a view from behind
-- the team of the arena the server (Rumble.luau) stands it in, flicking to a frontal close-up of whatever the
-- planning cursor is on. Planning goes animal by animal in team order (no "who goes first"): each standing animal's
-- ATTACK (a move or Guard), its TARGET when the move hits one foe, its ITEM and the item's ALLY, then its CARD (a
-- power card of its own suit; one card a turn may be sold there for stamina), and on to the next animal; the REVIEW
-- after the last shows the whole chain and each card's number. A step with nothing to choose is passed over, and Back
-- goes one step back, across animals too. RUMBLE! from S on the score meter (RumbleMeter: a tube down the right
-- side), stronger at each rank past it, and at ZZZ the plan opens on its UNLEASH screen. RumblePlan draws the stage
-- pill and YOUR TEAM'S PLAN, RumbleMenu the bottom menu, RumbleArt the Forge pieces: this file decides every option,
-- they only draw. GO runs the presses (RumbleQte draws them: Tap for Attack, Stop for Defence, Combo for Utility, Mash
-- for the Titan; a card's are shuffled), each animal's seen from its side. Then the play-by-play while the server
-- plays the turn (a ★ or ★★ card's film pinned over its hidden animal, a ★★★ one full screen), the Legion's
-- dodges, the cards to pick after a won level, and the end of a stage. Keys: Space or Enter to press, WASD or the arrows for a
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
local StationRules = require(Shared:WaitForChild("StationRules"))
local Style = require(script.Parent:WaitForChild("Style"))
local Flipbook = require(script.Parent:WaitForChild("Flipbook"))
local RumbleFx = require(script.Parent:WaitForChild("RumbleFx"))
local RumbleMeter = require(script.Parent:WaitForChild("RumbleMeter"))
local RumbleQte = require(script.Parent:WaitForChild("RumbleQte"))
local RumblePlan = require(script.Parent:WaitForChild("RumblePlan"))
local RumbleMenu = require(script.Parent:WaitForChild("RumbleMenu"))
local RumbleArt = require(script.Parent:WaitForChild("RumbleArt"))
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
	move = { name = "Move", short = "MOVE", colour = C.accent },
} :: { [string]: { name: string, short: string, colour: Color3 } }
local ARROW = { up = "↑", down = "↓", left = "←", right = "→" } :: { [string]: string }
local GRADE = {
	perfect = { "PERFECT!", N.gold },
	great = { "GREAT", N.lilac },
	good = { "GOOD", N.text },
	miss = { "MISS", N.bad },
} :: { [string]: { any } }
local STARS = { "★", "★★", "★★★" }
-- RumbleRules.fits' and check's reasons, as a card or the GO coin shows them ("suit" is worded per card below).
local WHY = {
	needs_move = "needs a move",
	no_damage = "needs a move that hits",
	already_all = "already hits every foe",
	stamina = "not enough stamina",
	unplanned = "plan every animal",
	rumble = "RUMBLE! needs S",
	order = "plan the animals in team order",
}
-- A card's short name: "ATK ★★", or a move card's own ("SWEEP").
local function cardText(c: RumbleRules.Card): string
	local mc = c.move and RumbleRules.MOVE_CARDS[c.move]
	return if mc then string.upper(mc.name) else `{SUIT[c.suit].short} {STARS[c.stars]}`
end
-- How long the server takes over each event (Rumble.luau's waits, its 0.15 s lead-in included), so the play-by-play
-- keeps up with it; any other event is the lead-in alone.
local TAKES = { rumble = 1.8, move = 1.3, card = 2.35, combo = 1.95, hit = 1.1, wave = 0.95, won = 0.95, item = 0.65 }
-- When each event's blows land on the server (a fired card without a flipbook; one with lands on its book's
-- impact frame): the meter moves then, so a rank-up lands on the hit that caused it. Any other event: its lead-in.
local IMPACT = { rumble = 0.6, move = 0.6, card = 1.05, combo = 0.75, hit = 0.6 }

type Act = RumbleRules.Act
local R = {
	b = nil :: any, -- the battle as the server last sent it
	busy = false,
	centre = nil :: CFrame?,
	folder = "",
	plan = { acts = {} } :: RumbleRules.Plan,
	pending = nil :: Act?,
	step = "attack", -- unleash, attack, target, item, ally, card, review, pressing, dodging, watching, over
	selling = false, -- the CARD step's sell mode: its cards are for sale (not a step: Back leaves it first)
	trail = {} :: { string }, -- the steps shown before this one this plan, oldest first (Back pops it)
	soldBy = nil :: number?, -- the animal whose CARD step sold R.plan.sell (only that step offers UNSELL)
	marks = {} :: { [string]: number }, -- the cursor each step was left on going forward, by step, animal and sell mode
	queue = {} :: { { k: string, t: number } }, -- presses waiting for the press runner
	picks = {} :: { number }, -- cards chosen after a won level
	speed = 1,
	items = { pods = true, horn = true } :: { [string]: boolean },
	narrating = nil :: any, -- the play-by-play running now
	books = {} :: { [number]: Flipbook.Loaded }, -- the plan's power cards' flipbooks by animal, loading since GO
	cursor = 1, -- the planning cursor: which of `opts`
	navStep = "", -- the step (and sell mode) the cursor was last set for: its key in `marks`
	opts = {} :: { { gui: GuiObject, fn: () -> (), side: number?, slot: number? } },
	rung = {} :: { { any } }, -- strokes the cursor restyled: {stroke, colour, thickness}
	plates = { {}, {} } :: { { [number]: GuiObject } }, -- YOUR TEAM'S PLAN's rows by slot ([2]: no foe board)
	aimed = "", -- "side:slot" the camera is on, "" home
	shot = nil :: CFrame?, -- the close shot held, nil home
	muted = {} :: { any }, -- Highlights and health bars switched off while a model glows (each has Enabled)
	faded = {} :: { BasePart }, -- parts faded out of the close shot's way
	stick = false,
	fov = 70, -- the player's own, back at close
	zzz = false, -- the meter's at ZZZ and its UNLEASH screen has been offered (once each time it gets there)
	active = 0, -- the animal pressing now, or being hit in a dodge (0: none)
	cut = nil :: any, -- the card scene on screen now: a cutscene's late end leaves a later one alone
	pulse = nil :: Tween?, -- the ring under the lit model breathing
}

-- The layer over the HUD: everything the battle shows.
local layer = Instance.new("Frame")
layer.Name, layer.BackgroundTransparency, layer.Size, layer.Visible, layer.ZIndex =
	"Rumble", 1, UDim2.fromScale(1, 1), false, 25
layer.Parent = root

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

-- The planning menu at the bottom (RumbleMenu: the play-by-play concepts' steps, the GO coin, the won panel). Its
-- cursor, its keys and Back are this file's.
local point, nav, back -- (set below) the cursor onto an option, a key while planning, one step back
local ui = RumbleMenu.new(layer, {
	back = function()
		back(true) -- (the BACK button makes its own sound)
	end,
	nav = function(k: string)
		nav(k)
	end,
	point = function(n: number)
		point(n)
	end,
})
local menu = ui.root -- shown while planning; it and the won panel are the keys' gate

-- The option on a board's row (the first on that animal or foe), while the keys would reach it.
local function rowOpt(side: number, slot: number): number?
	if not (menu.Visible or ui.over.Visible) or R.step == "unleash" then
		return nil
	end
	for n, o in R.opts do
		if o.side == side and o.slot == slot then
			return n
		end
	end
	return nil
end
-- the stage pill and YOUR TEAM'S PLAN (RumblePlan): a row's tap chooses its option, a hover points at it
local board = RumblePlan.new(layer, {
	tap = function(side: number, slot: number)
		local n = rowOpt(side, slot)
		if n then
			point(n)
			nav("press")
		end
	end,
	hover = function(side: number, slot: number)
		local n = rowOpt(side, slot)
		if n and n ~= R.cursor then
			point(n)
		end
	end,
})

-- the score meter (decision 0163): a tube down the right side; its RUMBLE! button by the badge arms the plan's RUMBLE!
local function toggleRumble()
	R.plan.rumble = not R.plan.rumble
	App.rumbleDraw()
end
local meter = RumbleMeter.new(layer, toggleRumble)

local leaveBtn = RumbleArt.button(layer, "LEAVE", function()
	request:InvokeServer("rumble_leave")
end, "tab", UDim2.fromOffset(96, 40))
leaveBtn.AnchorPoint = Vector2.new(1, 0)

-- the play-by-play while a turn plays out: RumbleArt's cream panel, x2 and SKIP on its tabs (x2 gold while on)
local feed = RumbleArt.panel(layer, UDim2.fromOffset(760, 120))
feed.Name, feed.AnchorPoint, feed.Position = "RumbleFeed", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -12)
local feedText = label(feed, "", 15, C.ink, UDim2.fromOffset(20, 10), UDim2.new(1, -152, 1, -20))
feedText.TextYAlignment, feedText.RichText = Enum.TextYAlignment.Bottom, true
local fastBtn: TextButton
fastBtn = RumbleArt.button(feed, "x2", function()
	R.speed = if R.speed == 1 then 2 else 1
	RumbleArt.set(fastBtn, if R.speed == 2 then "tabon" else "tab")
	request:InvokeServer("rumble_speed", R.speed)
end, "tab", UDim2.fromOffset(110, 44))
fastBtn.AnchorPoint = Vector2.new(1, 0)
local skipBtn = RumbleArt.button(feed, "SKIP", function()
	request:InvokeServer("rumble_speed", 3)
end, "tab", UDim2.fromOffset(110, 44))
skipBtn.AnchorPoint = Vector2.new(1, 1)

-- the presses (RumbleQte: the Forge concepts' ring, fire bar, combo and RUMBLE! button; its touch pad queues here)
local function push(k: string)
	table.insert(R.queue, { k = k, t = os.clock() })
end
local qte = RumbleQte.new(layer, push)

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
-- a strong outline and a light fill touch, so the model's own colours still show through (a solid gold Rhino before)
glow.FillTransparency, glow.OutlineTransparency = 0.75, 0
TweenService:Create(glow, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
	FillTransparency = 0.9,
}):Play()
-- and a ring on the ground under it (PBP2's target ring), its outline a hair off the land so the grass never eats it
local ring = Instance.new("CylinderHandleAdornment")
ring.Name, ring.Height, ring.Transparency, ring.Visible = "RumbleRing", 0.15, 0.15, false
local blur = Instance.new("BlurEffect") -- a whip's blur, on this client's camera only
blur.Name, blur.Size = "RumbleWhip", 0

-- The camera's home: behind the team and over their backs, the Legion beyond (SHANNON, 2026-12-06), higher for
-- a tall team and aimed up for a tall Legion. FOV 48 (SHANNON, 2026-12-06: "zoom out from the animals slightly";
-- 40 before) widens every shot without moving an eye: the home's eye stands over the field's watchtower and a
-- close-up's between the two sides. Rumble.luau stands the player's character out of it. HOME_BACK and HOME_DROP
-- keep the whole team above the review's GO coin, the Legion's heads under the stage pill and every model left of
-- the meter's column (x about 0.88) at 1920x1080: tune those two, not the formula.
local HOME_BACK, HOME_DROP = 112, 5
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
	local eye = (c * CFrame.new(-HOME_BACK, math.max(30, 12 + 1.3 * tall[1]), 0)).Position
	return CFrame.lookAt(eye, (c * CFrame.new(12, -4 - HOME_DROP + 0.5 * math.max(0, tall[2] - 12), 0)).Position)
end

-- The glow and the ring onto model `m` (gold for the team, berry for the Legion), or off; its own edge and coat
-- off meanwhile.
local function light(m: Model?, side: number?)
	for _, h in R.muted do
		h.Enabled = true
	end
	for _, p in R.faded do
		p.LocalTransparencyModifier = 0
	end
	R.muted, R.faded = {}, {}
	glow.Enabled = false -- out before it moves, so a swap always draws it afresh on the new model
	glow.Adornee, glow.Enabled = m, m ~= nil
	if R.pulse then
		R.pulse:Cancel()
		R.pulse = nil
	end
	local hit = if m then m:FindFirstChild("Hit") :: BasePart? else nil
	ring.Adornee, ring.Visible = hit :: any, hit ~= nil -- (nil lets the last model go; the type says PVInstance)
	if m == nil then
		return
	end
	glow.FillColor = if side == 1 then N.gold else N.bad
	glow.OutlineColor = glow.FillColor:Lerp(Color3.new(1, 1, 1), 0.25)
	glow.Parent = Workspace.CurrentCamera
	if hit then
		local r = 0.62 * math.max(hit.Size.X, hit.Size.Z)
		ring.Radius, ring.InnerRadius = r, r - 0.6
		ring.CFrame = CFrame.new(0, -hit.Size.Y / 2 + 0.15, 0) * CFrame.Angles(math.rad(90), 0, 0)
		ring.Color3 = if side == 1 then N.gold else C.bad
		ring.Parent = Workspace.CurrentCamera
		R.pulse = TweenService:Create(
			ring,
			TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Radius = r * 1.08, InnerRadius = r * 1.08 - 0.6 }
		);
		(R.pulse :: Tween):Play()
	end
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
	cam.FieldOfView = 48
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
-- screen, above the menu and the target plaque.
local function shot(m: Model, side: number): (CFrame, Vector3)
	local hit = m:FindFirstChild("Hit") :: BasePart?
	local mid = if hit then hit.Position else m:GetPivot().Position + Vector3.new(0, 4, 0)
	local size = if hit then hit.Size else Vector3.new(6, 8, 8)
	local out = (R.centre :: CFrame):VectorToWorldSpace(Vector3.new(if side == 1 then 0.94 else -0.94, 0, 0.34))
	local d = math.max(9, 3.2 * math.max(size.Y, 0.55 * math.max(size.X, size.Z))) + size.Z / 2
	local eye = mid + out * d + Vector3.new(0, size.Y * (if side == 1 then 0.3 else 0.1), 0)
	return CFrame.lookAt(eye, mid - Vector3.new(0, 0.135 * d, 0)), mid -- (0.11 at FOV 40: the middle stays put)
end

-- A team animal from its open side (the CHAIN x7 concept), aimed ahead of it so it stands left of centre striking
-- toward the Legion on the right, as the films are drawn; under the 100 degrees that would whip from home.
local function sideShot(m: Model): (CFrame, Vector3)
	local hit = m:FindFirstChild("Hit") :: BasePart?
	local mid = if hit then hit.Position else m:GetPivot().Position + Vector3.new(0, 4, 0)
	local size = if hit then hit.Size else Vector3.new(6, 8, 8)
	local c = R.centre :: CFrame
	local look = mid + c.XVector * (size.X * 0.9 + 6)
	-- (brought in as FOV 48 widens, tan 20 / tan 24: the presses and a pinned film keep their FOV-40 size)
	local eye = look + (c.ZVector * (math.max(14, 3.4 * size.Y) + 8) + Vector3.new(0, 0.35 * size.Y, 0)) * 0.8176
	return CFrame.lookAt(eye, look), mid
end

-- The camera flicks to model {side, slot} and lights it, or (nil) goes home; `beside`: its side shot (presses), not
-- the frontal one. Only a change moves it, so the redraw after every choice does not flick again. A model not on this
-- client yet (the place streams, and a new wave's foes stand just before its plan opens) is waited for: the old glow
-- goes at once and the flick comes when the model does, unless the cursor has moved on.
local function aim(side: number?, slot: number?, tries: number?, beside: boolean?)
	if side == nil then
		if R.aimed ~= "" then
			camHome(0.3)
		end
		return
	end
	local key = `{side}:{slot}` .. (if beside then ":side" else "")
	if key == R.aimed and tries == nil then
		return
	end
	R.aimed = key -- now, so a move on drops the wait below
	local m = modelOf(side, slot :: number)
	if m == nil or m:FindFirstChild("Hit") == nil or R.centre == nil then
		light(nil)
		task.delay(0.25, function() -- (no cap: a slow stream must still get its close-up; a move on ends it)
			if R.aimed == key then
				aim(side, slot, (tries or 0) + 1, beside)
			end
		end)
		return
	end
	local cf, mid
	if beside then
		cf, mid = sideShot(m)
	else
		cf, mid = shot(m, side)
	end
	light(m, side)
	-- a team animal's own side steps out (it alone, front-on); a foe keeps the Legion round it, so a move along the
	-- line is seen to move (two foes of a kind look alike alone); whatever stands between the eye and it fades
	local ray, f = mid - cf.Position, Workspace:FindFirstChild(R.folder)
	for _, o in if f then f:GetChildren() else {} do
		local hit = o:FindFirstChild("Hit") :: BasePart?
		if o ~= m and hit then
			local t = math.max(0, (hit.Position - cf.Position):Dot(ray) / ray:Dot(ray))
			local gone = if side == 1 and o:GetAttribute("Side") == 1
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
	camHome(if beside then 0.3 else 0.2, cf)
	if side == 1 and #R.faded == 0 and (tries or 0) < 4 then -- its teammates still streaming in: step them out then
		task.delay(0.5, function()
			if R.aimed == key then
				aim(side, slot, (tries or 0) + 1, beside)
			end
		end)
	end
end

-- A card's cutscene: the bars, its name, the camera in close on its animal (gp_cutscene: every card).
local function cutscene(unit: number, card: RumbleRules.Card, seconds: number)
	local u = R.b.team[unit]
	local m = modelOf(1, unit)
	local mine = {}
	R.cut = mine
	cutTitle.Text = `{string.upper(u.name)} · {STARS[card.stars]} POWER ATTACK`
	cutTitle.Position, cutTitle.Visible, bars[1].Visible, bars[2].Visible = UDim2.fromScale(0.5, 0.78), true, true, true
	if m then
		camHome(0.35, (shot(m, 1))) -- the hero's frontal shot; a whip from home
	end
	task.delay(seconds, function()
		if R.cut ~= mine then -- (its end can come a frame after the next card's scene began: leave that one be)
			return
		end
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

-- A fired card's flipbook (gp_cutscene: every card) with its name over it, loaded at GO or now. A clear (★, ★★)
-- book plays pinned over its animal, seen from the side, the team hidden meanwhile, its feet on the film's; a domain
-- (★★★) book fills the screen. Returns the event's length: the server lands the card's hits on the book's impact
-- frame and waits out the rest (it does not move the model while a book plays, so hiding it loses nothing).
local function film(unit: number, card: RumbleRules.Card, book: PowerFlipbooks.Book, alive: () -> boolean): number
	local loaded = R.books[unit]
	R.books[unit] = nil
	if loaded and loaded.book ~= book then
		Flipbook.free(loaded)
		loaded = nil
	end
	local mine = loaded or Flipbook.load(films, book)
	R.cut = mine
	cutTitle.Text = `{string.upper(R.b.team[unit].name)} · {string.upper(book.title)} {STARS[card.stars]}`
	cutTitle.Position, cutTitle.Visible, bars[1].Visible, bars[2].Visible =
		UDim2.fromScale(0.5, 0.78), true, false, false
	local m = if book.look == "clear" then modelOf(1, unit) else nil
	local hit = if m then m:FindFirstChild("Hit") :: BasePart? else nil
	-- the team's parts and health bars, hidden here and not in R.faded, which a light(nil) would show again mid-film
	local hidden: { BasePart } = {}
	local muted: { BillboardGui } = {}
	local place: (() -> (number?, number?, number?, number?))? = nil
	if m and hit then
		local body = hit
		camHome(0.3, (sideShot(m)))
		place = function(): (number?, number?, number?, number?)
			for _, p in hidden do -- again every frame: nothing else can show it mid-film
				p.LocalTransparencyModifier = 1
			end
			local cam = Workspace.CurrentCamera
			-- (WorldToScreenPoint leaves the top bar out, as the HUD does: IgnoreGuiInset is off)
			local feet = cam:WorldToScreenPoint(body.Position - Vector3.new(0, body.Size.Y / 2, 0))
			local head = cam:WorldToScreenPoint(body.Position + Vector3.new(0, body.Size.Y / 2, 0))
			if feet.Z < 0 or head.Z < 0 then
				return nil
			end
			local at, size = films.AbsolutePosition, films.AbsoluteSize
			local cx, cy, w, h =
				PowerFlipbooks.pin(feet.X - at.X, feet.Y - at.Y, math.abs(feet.Y - head.Y), size.X, size.Y)
			-- just over the picture; a tall one's top is up under the stage pill: just under the pill
			local under = (board.pill.AbsolutePosition.Y + board.pill.AbsoluteSize.Y - at.Y) / size.Y
			cutTitle.Position = if cy - h / 2 - under > 1.1 * cutTitle.AbsoluteSize.Y / size.Y
				then UDim2.new(cx, 0, cy - h / 2, -30)
				else UDim2.new(cx, 0, under, 34)
			return cx, cy, w, h
		end
	end
	task.spawn(function()
		task.wait(0.15 / R.speed) -- the server's lead-in to every event, so the film's hit frame is the server's hit
		if m and place then
			-- the whole team, as in its presses' side shot: the film's animal alone where it stood (a teammate a step
			-- nearer the camera would fill half the frame)
			local f = Workspace:FindFirstChild(R.folder)
			for _, o in if f then f:GetChildren() else {} do
				if o:GetAttribute("Side") == 1 then
					for _, p in o:GetDescendants() do
						if p:IsA("BasePart") then
							table.insert(hidden, p)
						elseif p:IsA("BillboardGui") and p.Enabled then
							p.Enabled = false
							table.insert(muted, p)
						end
					end
				end
			end
		end
		Flipbook.play(mine, {
			speed = function()
				return R.speed
			end,
			alive = alive,
			place = place,
		})
		for _, p in hidden do
			p.LocalTransparencyModifier = 0
		end
		for _, g in muted do
			g.Enabled = true
		end
		if R.step ~= "watching" and R.aimed ~= "" then -- skipped into a plan: its close-up steps the team out again
			R.aimed = ""
			point(R.cursor)
		end
		if R.cut == mine then
			cutTitle.Visible = false
		end
		Flipbook.free(mine)
		if place and R.b and R.step == "watching" then
			camHome(0.4)
		end
	end)
	local at, after = PowerFlipbooks.timing(book)
	return at + after
end

-- What the plan holds so far: its cards' cost, what a sale gives back, the stamina left.
local function costs(): (number, number, number)
	local b, cost, sold = R.b, 0, 0
	for _, a in R.plan.acts do
		for _, c in b.hand do
			if c.id == a.card then
				cost += RumbleRules.cost(c)
			end
		end
	end
	for _, c in b.hand do
		if c.id == R.plan.sell then
			sold = RumbleRules.SELL[c.stars]
		end
	end
	return cost, sold, b.stamina + sold - cost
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

-- An act's words: its move or Guard, what it goes to (a foe, "all foes", pbp2's "?" while the foe is to pick; nil for
-- Mend and Guard) and its item ("Acacia Pods → Rhino"), if it has one.
local function describe(a: Act): (string, string?, string?)
	local b = R.b
	local slot = b.items[a.item or 0]
	local ally = b.team[a.ally or 0]
	local item = if slot then RumbleRules.ITEMS[slot.id].name .. (if ally then ` → {ally.name}` else "") else nil
	if a.kind == "move" then
		local m = RumbleRules.MOVES[b.team[a.unit].role][a.move :: number]
		local f = b.foes[a.target or 0]
		return m.name, if m.heal then nil elseif m.all then "all foes" elseif f then f.name else "?", item
	end
	return "Guard", nil, item
end

-- What a foe does next: "Slash x2 → Sun Lion".
local function intent(f: RumbleRules.Foe): string
	local t = R.b.team[f.target]
	return `{f.next.name}{if f.next.hits > 1 then " x" .. f.next.hits else ""} → {if t then t.name else "?"}`
end

-- A team animal's model for its portraits, and whether it wears the rainbow texture (Rainbow and Prismatic).
local function look(u: RumbleRules.Unit): (string, boolean)
	return StationRules.assetOf(u.s, u.v), u.coat == "rainbow" or u.coat == "prismatic"
end

-- A power card's art and title (s_cards): the first standing animal of its suit and its film's name; a move card
-- (or a suit with nobody standing) has none and shows its icon.
local function art(c: RumbleRules.Card): (string?, string?)
	for _, u in R.b.team do
		if u.role == c.suit and u.hp > 0 then
			local book = PowerFlipbooks.of(u.s, u.v, c.stars)
			return StationRules.assetOf(u.s, u.v), if book then book.title else nil
		end
	end
	return nil, nil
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
	local why = RumbleRules.fits(u, a, c)
	if why == "suit" then
		local suit = SUIT[c.suit].name -- (an Attack, a Defence, a Utility)
		return false,
			if u.role == "titan"
				then "the Titan takes no card"
				else `only {if string.find(suit, "^[AEIO]") then "an" else "a"} {suit} animal`
	elseif why then
		return false, WHY[why] or why
	end
	local _, _, left = costs()
	if RumbleRules.cost(c) > left then
		return false, WHY.stamina
	end
	return true, ""
end

-- On to `step`, pushing the step shown onto the trail (Back pops it) and remembering the option it was left on
-- (Back lands there). Crossing to the next animal's ATTACK, or to the REVIEW, makes `act` the one being planned.
local function go(step: string, act: Act?)
	R.marks[R.navStep] = R.cursor
	table.insert(R.trail, R.step)
	if step == "attack" or step == "review" then
		R.pending = act
	end
	R.step, R.selling = step, false
	App.rumbleDraw()
end

-- The first standing animal after slot `after`, its act fresh; nil when all are planned. Team order (decision 0164):
-- the plan's acts are always in ascending unit order.
local function nextUnit(after: number): Act?
	for i, u in R.b.team do
		if i > after and u.hp > 0 then
			return { unit = i, kind = "move" }
		end
	end
	return nil
end

-- The act being planned is done: on to the next animal's ATTACK, or the review after the last.
local function finish()
	local p = R.pending :: Act
	table.insert(R.plan.acts, p)
	local n = nextUnit(p.unit)
	go(if n then "attack" else "review", n)
end

-- A fresh plan from the first standing animal's ATTACK, or the UNLEASH screen before it.
local function fresh(unleash: boolean?)
	R.plan, R.trail, R.marks, R.navStep, R.selling, R.soldBy = { acts = {} }, {}, {}, "", false, nil
	R.pending, R.step = nextUnit(0), if unleash then "unleash" else "attack"
	App.rumbleDraw()
end

-- The cursor onto option n: a white edge on its chip, slot or card and on its animal's row (none on a touch screen,
-- which has no keys), RumbleMenu's own look (gold, the fan raised round it, the plaque's page), and the camera on
-- that animal or foe, else on the one being planned, else home.
point = function(n: number)
	for _, r in R.rung do
		r[1].Color, r[1].Thickness = r[2], r[3]
	end
	R.rung, R.cursor = {}, n
	ui.point(n)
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

-- An option the keys can reach, in screen order (RumbleMenu registers each through this). Hovering it points at
-- it. A gui is hooked once, since the meter's RUMBLE!, UNLEASH and LATER outlive a draw.
local function opt(gui: GuiObject, fn: () -> (), side: number?, slot: number?)
	table.insert(R.opts, { gui = gui, fn = fn, side = side, slot = slot })
	gui.Selectable = false -- Roblox's own gamepad selection would take the d-pad and A as well
	if gui:GetAttribute("RumbleOpt") then
		return
	end
	gui:SetAttribute("RumbleOpt", true)
	gui.MouseEnter:Connect(function()
		if Style.touch() then -- a touch fires MouseEnter before Activated: the first tap must only point (C7)
			return
		end
		for n, o in R.opts do
			if o.gui == gui then
				if n ~= R.cursor and (menu.Visible or ui.over.Visible) then
					point(n)
				end
				return
			end
		end
	end)
end

-- A key while planning or on the won panel: left/up and right/down go round the options, press chooses (an option
-- that is off shakes, and its fn only says why), back goes one step back.
nav = function(k: string)
	local n, o = #R.opts, R.opts[R.cursor]
	if (k == "left" or k == "up" or k == "right" or k == "down") and n > 0 then
		Style.sound("hover")
		point((R.cursor - 1 + (if k == "left" or k == "up" then -1 else 1)) % n + 1)
	elseif k == "press" and o then
		local kind = o.gui:GetAttribute("Kind")
		if kind == "off" or kind == "nightOff" then
			Style.sound("denied")
			if not o.gui:FindFirstChild("Focus") then -- a fan card: layFan moves it, and a shake would undo that
				RumbleFx.shake(o.gui, 6, 0.25)
			end
		else
			Style.sound("press")
		end
		task.spawn(o.fn) -- an error must not cost the Sink (Space would jump)
	elseif k == "back" then
		back(false)
	end
end

-- One step back (C6), across animals too: the trail's last step, its choice dropped; sell mode first; on the
-- UNLEASH screen it is LATER; on the first animal's ATTACK it does nothing.
back = function(quiet: boolean?)
	local s, p = R.step, R.pending
	if not menu.Visible then -- (the won panel's keys come here too: it has no Back)
		return
	elseif R.selling then
		R.selling = false
	elseif s == "unleash" then
		R.step = "attack"
	else
		local to = table.remove(R.trail)
		if to == nil then
			return
		end
		if s == "card" and p and R.soldBy == p.unit then -- a sale goes with the CARD step that made it
			R.plan.sell, R.soldBy = nil, nil
		end
		if s == "attack" or s == "review" then -- back into the animal before
			p = table.remove(R.plan.acts)
			R.pending = p
		end
		local a = p :: Act
		if to == "attack" then
			a.kind, a.move, a.target, a.item, a.ally, a.card = "move", nil, nil, nil, nil, nil
		elseif to == "target" then
			a.target = nil
		elseif to == "item" then
			a.item, a.ally = nil, nil
		elseif to == "ally" then
			a.ally = nil
		else -- "card"
			a.card = nil
		end
		R.step = to
	end
	if not quiet then
		Style.sound("close")
	end
	App.rumbleDraw()
end

local runTurn, runDodges -- (set below)

-- The step's options (C3), which RumbleMenu draws: the animal's ATTACK (four moves and GUARD), its TARGET, ITEM and
-- ALLY, its CARD (and sell mode), the REVIEW, or the UNLEASH screen. A choice goes on by itself and a step with
-- nothing to choose is passed over. Returns the option a fresh step starts on.
local function options(): number?
	local b, p, s = R.b, R.pending, R.step
	local u = if p then b.team[p.unit] else nil
	local list: { RumbleMenu.Option } = {}
	local v: RumbleMenu.MenuView = { step = s, options = list, back = R.selling or #R.trail > 0 }
	local function say(why: string)
		Style.toast(screen, why, nil, "bad")
	end
	local function left(k: number): number -- uses of item slot k the plan leaves
		local n = b.items[k].left
		for _, a in R.plan.acts do
			n -= if a.item == k then 1 else 0
		end
		return n
	end
	-- whom item `id` goes to: the fallen for a Revive Feather, the standing (itself too) for Acacia Pods
	local function allies(id: string): { number }
		local out = {}
		for i, x in b.team do
			if (id == "feather") == (x.hp <= 0) then
				table.insert(out, i)
			end
		end
		return out
	end
	local function itemsLeft(): boolean -- an item to use now: a use left, and a Revive Feather only with someone down
		for k, slot in b.items do
			if left(k) > 0 and (slot.id ~= "feather" or #allies("feather") > 0) then
				return true
			end
		end
		return false
	end
	local function cardsFit(a: Act): boolean -- a card that could ride on `a` (one short of stamina shows greyed)
		for _, c in b.hand do
			local ok, why = playable(c, a)
			if ok or why == WHY.stamina then
				return true
			end
		end
		return false
	end
	-- a CARD step: a card could ride on `a`, or `a` is the last standing animal and a card can still be sold (one
	-- sale a turn stays reachable, even when no card fits anyone)
	local function cardStep(a: Act): boolean
		if cardsFit(a) then
			return true
		elseif nextUnit(a.unit) ~= nil or R.plan.sell ~= nil or b.sold then
			return false
		end
		for _, c in b.hand do
			local on = false
			for _, x in R.plan.acts do
				on = on or x.card == c.id
			end
			if not on then
				return true
			end
		end
		return false
	end
	-- On from step `from`: ITEM after the attack while an item can be used, then CARD when cardStep says so, else
	-- the next animal.
	local function ahead(from: string)
		if (from == "attack" or from == "target") and itemsLeft() then
			go("item")
		elseif cardStep(R.pending :: Act) then
			go("card")
		else
			finish()
		end
	end
	local function card(c: RumbleRules.Card, why: string?, fn: () -> ()): RumbleMenu.Option
		local asset, title = art(c)
		return { kind = "card", text = cardText(c), card = c, art = asset, title = title, off = why, fn = fn }
	end
	if p and u and s ~= "unleash" and s ~= "review" then -- the step bar: ATTACK / ITEM / CARD
		local function state(on: boolean, now: boolean, done: boolean): string
			return if now then "now" elseif not on then "skip" elseif done then "done" else "next"
		end
		v.bar = {
			if s == "attack" or s == "target" then "now" else "done",
			state(itemsLeft(), s == "item" or s == "ally", s == "card"),
			state(cardStep(p), s == "card", false),
		}
	end

	if s == "attack" and p and u then
		v.prompt = string.upper(`{u.name} · pick an attack`)
		for k, m in RumbleRules.MOVES[u.role] do
			table.insert(list, {
				kind = "move",
				text = m.name,
				boxes = m.weight,
				colour = (SUIT[u.role] or SUIT.move).colour,
				sub = if m.all then "hits every foe" elseif m.heal then "heals the most hurt" else "one foe",
				fn = function()
					local standing = {}
					for j, f in R.b.foes do
						if f.hp > 0 then
							table.insert(standing, j)
						end
					end
					if m.all or m.heal or #standing <= 1 then
						-- (the rules want a standing foe even for a move on every foe)
						p.kind, p.move, p.target = "move", k, standing[1]
						ahead("attack")
					else
						p.kind, p.move, p.target = "move", k, nil
						go("target")
					end
				end,
			})
		end
		table.insert(list, {
			kind = "guard",
			text = "GUARD",
			sub = "half damage, +1 stamina",
			fn = function()
				p.kind, p.move, p.target = "guard", nil, nil
				ahead("attack")
			end,
		})
	elseif s == "target" and p and u then
		local m = RumbleRules.MOVES[u.role][p.move :: number]
		v.prompt = string.upper(`{m.name}: pick a target`)
		for j, f in b.foes do
			if f.hp > 0 then
				table.insert(list, {
					kind = "foe",
					text = f.name,
					side = 2,
					slot = j,
					hp = { f.hp, f.maxHp },
					sub = `Next: {intent(f)}`,
					tag = if f.card and f.next.name == f.card.name then "CARD" else nil,
					rank = if f.boss then "BOSS" elseif f.elite then "ELITE" else nil,
					fn = function()
						p.target = j
						ahead("target")
					end,
				})
			end
		end
	elseif s == "item" and p and u then
		v.prompt = string.upper(`{u.name} · use an item?`)
		for k, slot in b.items do -- both slots: one with no use left shows greyed
			local n = left(k)
			local it = RumbleRules.ITEMS[slot.id]
			local needs = slot.id == "feather" or slot.id == "pods"
			local who = if needs then allies(slot.id) else {}
			local why = if n <= 0 and slot.left > 0
				then "Planned on another animal"
				elseif n <= 0 then "Used this level"
				elseif needs and #who == 0 then "Nobody has fallen"
				else nil
			table.insert(list, {
				kind = "item",
				text = it.name,
				tag = `×{n}`,
				sub = it.about,
				off = why,
				fn = function()
					if why then
						say(why)
						return
					end
					p.item, p.ally = k, if #who == 1 then who[1] else nil -- one to choose from: chosen
					if #who > 1 then
						go("ally")
					else
						ahead("item")
					end
				end,
			})
		end
		table.insert(list, {
			kind = "none",
			text = "NO ITEM",
			sub = "keep it for later",
			start = true, -- (an item is one use a level: a careless Enter must not spend it)
			fn = function()
				p.item, p.ally = nil, nil
				ahead("item")
			end,
		})
	elseif s == "ally" and p and u then
		local slot = b.items[p.item :: number]
		local name = RumbleRules.ITEMS[slot.id].name
		v.prompt = string.upper(`{name}: who gets {if string.sub(name, -1) == "s" then "them" else "it"}?`)
		for _, i in allies(slot.id) do
			local x = b.team[i]
			local asset, rainbow = look(x)
			table.insert(list, {
				kind = "ally",
				text = x.name,
				side = 1,
				slot = i,
				art = asset,
				rainbow = rainbow,
				hp = { x.hp, x.maxHp },
				sub = if slot.id == "feather"
					then "Fallen: a Revive Feather lifts it to half"
					else `Heals {math.floor(RumbleRules.HEAL_PODS * 100 + 0.5)}%`,
				fn = function()
					p.ally = i
					ahead("ally")
				end,
			})
		end
	elseif s == "card" and p and u then
		local free = {} -- cards on no act and not sold: the ones that can be sold
		for _, c in b.hand do
			local on = c.id == R.plan.sell
			for _, a in R.plan.acts do
				on = on or a.card == c.id
			end
			if not on then
				table.insert(free, c)
			end
		end
		if R.selling then
			v.prompt = "SELL A CARD FOR STAMINA"
			for _, c in free do
				local o = card(c, nil, function()
					R.plan.sell, R.soldBy, R.selling = c.id, p.unit, false
					Style.sound("claim")
					App.rumbleDraw()
				end)
				o.sell = RumbleRules.SELL[c.stars]
				table.insert(list, o)
			end
		else
			v.prompt = "YOUR CARDS · THE BIGGER THE CARD, THE LONGER THE CHAIN"
			local first = true
			for _, c in b.hand do
				local ok, why = playable(c, p)
				local o = card(c, if ok then nil else why, function()
					if not ok then
						say(why)
						return
					end
					p.card = c.id
					Style.sound("claim")
					finish()
				end)
				o.start = ok and first
				first = first and not ok
				table.insert(list, o)
			end
			table.insert(list, { kind = "nocard", text = "NO CARD", start = first, fn = finish })
			local sold = cardById(R.plan.sell)
			if sold and R.soldBy == p.unit then
				table.insert(list, {
					kind = "sell",
					text = "UNSELL",
					sub = `-{RumbleRules.SELL[sold.stars]} STAM`,
					fn = function()
						R.plan.sell, R.soldBy = nil, nil
						App.rumbleDraw()
					end,
				})
			elseif R.plan.sell == nil and not b.sold and #free > 0 then
				table.insert(list, {
					kind = "sell",
					text = "SELL A CARD",
					sub = "FOR STAMINA",
					fn = function()
						R.marks[R.navStep] = R.cursor -- (sell mode keeps a cursor of its own)
						R.selling = true
						App.rumbleDraw()
					end,
				})
			end
		end
	elseif s == "review" then
		local _, why = RumbleRules.check(b, R.plan)
		table.insert(list, {
			kind = "go",
			text = "GO",
			off = if why then WHY[why] or why else nil,
			fn = function()
				local ok, now = RumbleRules.check(R.b, R.plan)
				if ok then
					R.step = "pressing"
					App.rumbleDraw()
					task.spawn(runTurn)
				else
					say(WHY[now or ""] or now or "")
				end
			end,
		})
		if meter.button.Visible then
			table.insert(
				list,
				{ kind = "rumble", text = "RUMBLE!", gui = meter.button :: GuiObject, fn = toggleRumble }
			)
		end
		table.insert(list, {
			kind = "change",
			text = "CHANGE PLAN",
			fn = function()
				fresh()
			end,
		})
	elseif s == "unleash" then
		-- the meter's ZZZ screen holds the two choices; the camera is on the Titan that would join
		local function later()
			R.step = "attack" -- (R.pending is already the first animal's)
			App.rumbleDraw()
		end
		local function unleash()
			R.plan.rumble = true
			later()
		end
		local titan = RumbleRules.titan(b)
		local goBtn: GuiObject?, laterBtn: GuiObject? = meter.unleash(true, unleash, later)
		table.insert(list, {
			kind = "unleash",
			text = "UNLEASH",
			gui = goBtn,
			fn = unleash,
			side = if titan then 1 else nil,
			slot = titan,
		})
		table.insert(list, { kind = "later", text = "LATER", gui = laterBtn, fn = later })
	end
	ui.draw(v, opt)
	for k, o in list do
		if o.start then
			return k
		end
	end
	return nil
end

-- Everything the battle shows, from the battle and the plan.
App.rumbleDraw = function()
	local b = R.b
	if b == nil then
		return
	end
	local s = R.step
	local planning = s ~= "pressing" and s ~= "dodging" and s ~= "watching" and s ~= "over"
	local live = planning or s == "pressing" -- the plan's stamina shows until the server has the turn
	local cost, sold, left = costs()
	board.stage({
		level = b.level,
		levels = RumbleRules.LEVELS,
		wave = b.wave,
		waves = #b.waves,
		turn = b.turn,
		left = if live then left else b.stamina,
		cap = b.cap,
		spent = if live then cost else 0,
		back = if live then sold else 0,
	})
	if s ~= "watching" then -- (while a turn plays out, R.b is the battle before it: narrate moves the meter)
		meter.set(b.rumble, true)
	end
	meter.button.Visible = planning and b.rumble >= RumbleRules.FULL
	meter.armed(R.plan.rumble == true, RumbleRules.titan(b) ~= nil)
	if s ~= "unleash" then
		meter.unleash(false)
	end
	leaveBtn.Visible = s ~= "pressing" and s ~= "dodging"

	-- YOUR TEAM'S PLAN: a row a slot in team order (in review its presses, the rules' own count of the chain)
	local reach = if s == "review" then RumbleRules.reach(b, R.plan) else nil
	local rows: { RumblePlan.PlanRow } = {}
	for i, u in b.team do
		local a = actOf(i)
		local mine = planning and a == nil and R.pending ~= nil and R.pending.unit == i
		local act = a or (if mine then R.pending else nil)
		local what, to, item
		if act and (act.kind ~= "move" or act.move) then
			what, to, item = describe(act)
		end
		local asset, rainbow = look(u)
		table.insert(rows, {
			slot = i,
			name = u.name,
			asset = asset,
			rainbow = rainbow,
			hp = u.hp,
			maxHp = u.maxHp,
			state = if u.hp <= 0 then "fallen" elseif a then "planned" elseif mine then "planning" else "next",
			line = if u.hp <= 0
				then "Fallen"
				elseif what then what .. (if to then ` → {to}` else "")
				elseif mine then "being planned"
				else "next",
			item = item,
			card = if act then cardById(act.card) else nil,
			reach = if reach then reach.units[i] else nil,
			active = R.active == i and s ~= "dodging",
			hitBy = R.active == i and s == "dodging",
			move = what,
			target = to,
		})
	end
	R.plates = { board.plan(rows, if reach then "review" elseif planning then "plan" else "press"), {} }
	local chips = {}
	if reach and R.plan.rumble then
		local name, tier = RumbleRules.rank(b.rumble)
		local r = RumbleRules.RANKS[tier]
		table.insert(
			chips,
			`{if r.titan and RumbleRules.titan(b) then "TITAN" else name} RUMBLE! FIRST · x{r.power or 1}`
		)
	end
	if reach then
		for _, combo in RumbleRules.combos(b, R.plan) do
			table.insert(chips, `COMBO {STARS[combo.stars]} x{combo.n}!`)
			if combo.n >= 3 then
				table.insert(chips, "TITAN JOINS!")
			end
		end
	end
	board.summary(reach, chips)

	menu.Visible = planning
	feed.Visible = s == "watching"
	qte.root.Visible = s == "pressing" or s == "dodging"
	if s ~= "over" and ui.over.Visible then
		ui.panel(nil, opt)
	end
	if planning then
		R.opts = {}
		local start = options()
		-- by step, animal and sell mode (sell mode keeps a cursor of its own)
		local key = `{s}{if R.pending then R.pending.unit else ""}{if R.selling then "+" else ""}`
		if R.navStep ~= key then -- a step met afresh starts where it was left going forward, else on its start
			R.navStep, R.cursor = key, R.marks[key] or start or 1
		end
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

-- A timed press whose mark comes `mark` seconds in, needing key `want` ("press" or a direction); `draw(x)`
-- shows it with x = 1 at the mark. A press of the wrong direction is a Miss.
local function timed(draw: (x: number) -> (), mark: number, want: string, wide: number): string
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

-- Tap, a dodge's arrow (`foe`) or BLOCK! (the Legion's big hit, on the old Stop's 1.1 s mark so its grades are
-- the same): a ring closing on the gold.
local function tapPress(want: string?, wide: number?, foe: boolean?, block: boolean?): string
	local w, mark = wide or 1, if block then 1.1 else 0.9
	local key = if want then ARROW[want] else nil
	qte.hint(
		if block
			then "BLOCK! Press (Space) as the ring hits the gold"
			elseif key then `Press {key} as the ring hits the gold`
			else "Press (Space) as the ring hits the gold"
	)
	return timed(qte.ring({ key = want, wide = w, mark = mark, foe = foe, block = block }), mark, want or "press", w)
end

-- Stop: the fire runs along the bar; stop it in the gold.
local function stopPress(wide: number?): string
	qte.hint("Press (Space) as the fire reaches the gold")
	return timed(qte.stop({ wide = wide or 1, mark = 1.1 }), 1.1, "press", wide or 1)
end

-- Combo: three directions in order.
local function comboPress(keys: { string }): string
	local c = qte.combo(keys)
	qte.hint("Press the three directions in order")
	R.queue = {}
	local t0, at = os.clock(), 1
	while true do
		local k, t = take()
		if k and ARROW[k] then
			if k ~= keys[at] then
				c.wrong(at)
				return "miss"
			end
			c.hit(at)
			at += 1
			if at > #keys then
				return RumbleRules.comboGrade((t :: number) - t0)
			end
		end
		local s = os.clock() - t0
		if s > RumbleRules.COMBO_SECONDS.good then
			return "miss"
		end
		c.draw(s)
		task.wait()
	end
end

-- Mash: as many presses as you can toward `goal` (the ring fills there); returns how many.
local function mashPress(title: string, goal: number, colour: Color3, bolts: boolean?): number
	local m = qte.mash({ title = title, goal = goal, colour = colour, bolts = bolts })
	qte.hint("Press (Space) as fast as you can")
	R.queue = {}
	local t0, n = os.clock(), 0
	while true do
		local s = os.clock() - t0
		if s >= RumbleRules.MASH_SECONDS then
			break
		end
		if take() == "press" then
			n += 1
			m.count(n)
		end
		m.draw(s)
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
		return RumbleRules.mashGrade(mashPress("MASH!", RumbleRules.MASH.perfect, N.gold))
	end
end

local function graded(g: string)
	qte.grade(g)
	task.wait(0.3)
end

-- The plan's power cards' flipbooks start loading as the presses begin.
local function loadBooks(b: RumbleRules.Battle, plan: RumbleRules.Plan)
	freeBooks()
	for _, a in plan.acts do
		local c, u = cardById(a.card), b.team[a.unit]
		local book = if c and u and c.suit ~= "move" then PowerFlipbooks.of(u.s, u.v, c.stars) else nil
		if book then
			R.books[a.unit] = Flipbook.load(films, book)
		end
	end
end

-- The turn's presses (each animal's from its side, CHAIN xN over them, the next card's need under it), then the
-- plan and grades to the server.
runTurn = function()
	local b, plan = R.b, R.plan
	local grades, chain, mash = {}, 0, 0
	local segs = RumbleRules.presses(b, plan)
	loadBooks(b, plan)
	qte.chain(0)
	for i, seg in segs do
		if R.b ~= b then -- closed or replaced mid-turn: the new battle is not this turn's
			return
		end
		if #seg.presses == 0 then -- (Guard presses nothing)
			continue
		end
		local u = b.team[seg.unit]
		local nextCard: RumbleRules.Segment? = nil -- the card the chain builds toward now: the next one to come
		for k = i + 1, #segs do
			if segs[k].kind == "power" then
				nextCard = segs[k]
				break
			end
		end
		local need = if nextCard then nextCard.need else nil
		local stars = if nextCard then (nextCard.card :: RumbleRules.Card).stars else nil
		R.active = seg.unit
		App.rumbleDraw()
		if seg.unit ~= 0 then -- (RUMBLE! is the whole team's: it stays home)
			aim(1, seg.unit, nil, true)
		end
		qte.chain(chain, need, stars)
		if seg.kind == "power" then
			local card = seg.card :: RumbleRules.Card
			local book = PowerFlipbooks.of(u.s, u.v, card.stars)
			local title = if book then book.title else u.name
			if chain < (seg.need :: number) then
				qte.intro({
					title = title,
					colour = SUIT[card.suit].colour,
					stars = card.stars,
					wasted = `{chain}/{seg.need}`,
				})
				task.wait(1)
				continue
			end
			qte.intro({ title = title, colour = SUIT[card.suit].colour, stars = card.stars })
			task.wait(0.8)
		end
		for k, p in seg.presses do
			if R.b ~= b then
				return
			end
			local g
			if seg.kind == "rumble" then
				local rank = RumbleRules.rank(b.rumble)
				-- ZZZ: the standing Titan joins (none standing: the rules leave it out)
				local titan = rank == RumbleRules.RANKS[#RumbleRules.RANKS].name and RumbleRules.titan(b) ~= nil
				qte.title(`{if titan then "TITAN" else rank} RUMBLE! THE WHOLE TEAM CHARGES`)
				mash = mashPress(
					if titan then "TITAN RUMBLE!" else "RUMBLE!",
					RumbleRules.RUMBLE_MASH,
					RumbleMeter.COLOUR[rank],
					titan
				)
				g = RumbleRules.mashGrade(mash)
			else
				local what = if seg.kind == "power"
					then `{STARS[(seg.card :: RumbleRules.Card).stars]} POWER`
					else RumbleRules.MOVES[u.role][(actOf(seg.unit) :: Act).move :: number].name
				qte.title(string.upper(`{u.name} · {what} {k}/{#seg.presses}`))
				g = press(p)
			end
			table.insert(grades, g)
			if seg.kind ~= "rumble" and g ~= "miss" then
				chain += 1
			end
			qte.chain(chain, need, stars)
			graded(g)
		end
	end
	if R.b ~= b then
		return
	end
	R.active = 0
	camHome(0.4)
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
		if R.b == b then -- (closed during the round trip: close() has reset the screen, and fresh() needs R.b)
			fresh()
		end
	end
end

-- The Legion's turn: THEIR TURN: DODGE! with the whole volley queued, a dodge for every hit (the camera at home,
-- the animal hit lit), then the grades to the server.
runDodges = function()
	local b = R.b
	R.step = "dodging"
	qte.chain(0) -- (CHAIN would sit behind the header)
	qte.title(nil)
	local kinds = {}
	for _, d in b.dodges do
		table.insert(kinds, if d.press.kind == "stop" then "block" else (d.press.keys :: { string })[1])
	end
	local grades = {}
	for k, d in b.dodges do
		if R.b ~= b then -- closed or replaced: slide the bar out, and leave the new battle's camera alone
			qte.dodge(nil)
			return
		end
		local f, u = b.foes[d.foe], b.team[d.unit]
		R.active = d.unit
		App.rumbleDraw()
		qte.dodge(
			k,
			#b.dodges,
			string.upper(`{f.name} · {d.name} → {u.name}`) .. (if b.smoke then " · SMOKE: WIDER WINDOWS" else "")
		)
		light(modelOf(1, d.unit), 1)
		if k == 1 then
			qte.hint(nil)
			qte.queue(kinds, 0) -- the whole volley first, and a beat to read it
			task.wait(1.1)
		end
		qte.queue(kinds, k)
		local wide = u.wide * (if b.smoke then RumbleRules.SMOKE else 1)
		local g = if d.press.kind == "stop"
			then tapPress(nil, wide, true, true)
			else tapPress((d.press.keys :: { string })[1], wide, true)
		table.insert(grades, g)
		graded(g)
	end
	qte.dodge(nil)
	if R.b ~= b then
		return
	end
	light(nil)
	R.active = 0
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
	local TextService = game:GetService("TextService")
	local function say(text: string)
		table.insert(lines, (string.gsub(text, "[<>&]", { ["<"] = "&lt;", [">"] = "&gt;", ["&"] = "&amp;" })))
		-- at most 4, and the oldest go while the lot is taller than the box: a long move line wraps to 2 or 3
		local size, box = feedText.TextSize, feed.Size + feedText.Size
		local function fits(): boolean
			local h = 0
			for i, line in lines do
				local s = if i == #lines then size + 4 else size
				h += TextService:GetTextSize(line, s, feedText.Font, Vector2.new(box.X.Offset, 1000)).Y
			end
			return h <= box.Y.Offset
		end
		while #lines > 1 and (#lines > 4 or not fits()) do
			table.remove(lines, 1)
		end
		-- the newest line big in ink, the ones before it smaller and muted above it
		local n = #lines
		feedText.Text = (
			if n > 1 then `<font color="#{C.muted:ToHex()}">{table.concat(lines, "\n", 1, n - 1)}</font>\n` else ""
		) .. `<font size="{feedText.TextSize + 4}">{lines[n]}</font>`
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
		local at = IMPACT[e.t] or 0.15
		if e.t == "sell" then
			say(`Sold a {cardText(e.card)} card: +{RumbleRules.SELL[e.card.stars]} stamina`)
		elseif e.t == "rumble" then
			at = if e.titan then 1.07 else at -- a ZZZ's blows land with the Titan's spell (Rumble.luau)
			say(`{if e.titan then "TITAN" else e.rank} RUMBLE! {e.mash} mashes: {hitText(e.hits)}`)
		elseif e.t == "move" then
			local mc = e.card and RumbleRules.MOVE_CARDS[e.card.move]
			local drained = 0
			for _, d in e.drain or {} do
				drained += d.amount
			end
			say(
				(if mc then `{mc.name}! ` else "")
					.. `{name} · {e.name} ({counts(e.grades)}): `
					.. (if e.heal then `heals {b.team[e.heal.unit].name} +{e.heal.amount}` else hitText(e.hits))
					.. (if e.again then `, again: {hitText(e.again)}` else "")
					.. (if drained > 0 then `, drains +{drained} to the team` else "")
			)
		elseif e.t == "guard" then
			say(`{name} guards: half damage this turn, +1 stamina`)
		elseif e.t == "item" then
			say(`{name} uses the {RumbleRules.ITEMS[e.item].name}`)
		elseif e.t == "card" then
			if e.fired then
				local book = if u then PowerFlipbooks.of(u.s, u.v, e.card.stars) else nil
				if book then
					at = 0.15 + (PowerFlipbooks.timing(book))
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
		-- frame by frame at the speed, like the server's holds, so x2 keeps the two together; no delay, so a skip or
		-- a closed battle can never move the meter late
		local t, bump = 0, e.meter ~= nil
		while R.narrating == token do
			if bump and t >= math.min(at, lasts) then
				bump = false
				if e.t == "rumble" then
					meter.set(0, true) -- RUMBLE! pours the whole meter out; its own KOs refill it
				end
				meter.set(e.meter, true)
			end
			if t >= lasts then
				break
			end
			t += task.wait() * R.speed
		end
	end
end

-- A won level's cards, or the end of a stage: RumbleMenu's panel, whose options the keys and pad reach too (the
-- offer, then NEXT LEVEL or AGAIN, then LEAVE).
local function drawPanel()
	local b = R.b
	local list: { RumbleMenu.Option } = {}
	local v: RumbleMenu.Panel
	if b.phase == "pick" then
		local free = #b.offer == 0 -- the hand holds the whole deck: nothing to pick, Next goes on (decision 0163)
		for _, c in b.offer do
			local asset, title = art(c)
			table.insert(list, {
				kind = "offer",
				text = cardText(c),
				card = c,
				art = asset,
				title = title,
				chosen = table.find(R.picks, c.id) ~= nil,
				fn = function()
					local k = table.find(R.picks, c.id)
					if k then
						table.remove(R.picks, k)
					elseif #R.picks < RumbleRules.PICKS then
						table.insert(R.picks, c.id)
					else
						Style.toast(screen, `{RumbleRules.PICKS} cards at most: tap one to put it back`, nil, "bad")
					end
					drawPanel()
				end,
			})
		end
		table.insert(list, {
			kind = "next",
			text = "NEXT LEVEL",
			off = if #R.picks > 0 or free then nil else "pick a card",
			fn = function()
				if #R.picks > 0 or #R.b.offer == 0 then
					local ids = table.concat(R.picks, ",")
					R.picks = {}
					request:InvokeServer("rumble_pick", ids)
				else
					Style.toast(screen, "Pick a card first", nil, "bad")
				end
			end,
		})
		v = {
			title = `LEVEL {b.level} WON!`,
			chip = `Presses: {RumbleRules.letter(b.pays)}`,
			line = if free
				then `Your hand holds every card: on to level {b.level + 1}`
				else `Pick one or two cards for your hand (it carries to level {b.level + 1})`,
			options = list,
		}
	else
		local won = b.phase == "cleared"
		table.insert(list, {
			kind = "again",
			text = "AGAIN",
			fn = function()
				request:InvokeServer("rumble_again")
			end,
		})
		v = {
			title = if won then "STAGE CLEARED!" else "THE LEGION WON",
			line = if won
				then "All ten levels. The meter empties for the next stage."
				else `At level {b.level}: back to level 1 of the stage, with a fresh hand.`,
			options = list,
		}
	end
	table.insert(list, {
		kind = "leave",
		text = "LEAVE",
		fn = function()
			request:InvokeServer("rumble_leave")
		end,
	})
	R.opts = {}
	ui.panel(v, opt)
	point(math.clamp(R.cursor, 1, #R.opts)) -- (a pick redraws the panel: the cursor stays on that card)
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
		if k and (menu.Visible or ui.over.Visible) then -- planning (the UNLEASH screen too) or the won panel
			nav(k)
		elseif k and k ~= "back" then -- "back" would grade as nothing, but keep it out of the presses
			push(k)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 10, table.unpack(list))
end

-- The desk or the phone layout (decision 0114's two), at open and whenever the screen's size or input changes.
local function relayout()
	local small = Style.compact(root.Size.Y.Offset)
	meter.compact(small, root.Size.Y.Offset)
	qte.compact(small)
	board.compact(small)
	ui.compact(small)
	leaveBtn.Size = if small then UDim2.fromOffset(80, 36) else UDim2.fromOffset(96, 40)
	leaveBtn.Position = if small then UDim2.new(1, -6, 0, 6) else UDim2.new(1, -12, 0, 12)
	feed.Size = if small then UDim2.fromOffset(600, 104) else UDim2.fromOffset(760, 120)
	feedText.TextSize = if small then 12 else 14 -- the older lines; the newest is 4 bigger
	local size = if small then UDim2.fromOffset(96, 44) else UDim2.fromOffset(110, 44) -- 44: the touch rule
	fastBtn.Size, fastBtn.Position = size, UDim2.new(1, -12, 0, if small then 6 else 12)
	skipBtn.Size, skipBtn.Position = size, UDim2.new(1, -12, 1, if small then -6 else -12)
	if layer.Visible then -- (card faces take their phone details at a draw)
		App.rumbleDraw()
	end
end
root:GetPropertyChangedSignal("Size"):Connect(relayout)
Style.onInput(relayout)

local function open()
	if layer.Visible then
		return
	end
	relayout() -- (while hidden: the battle's first draw comes next)
	layer.Visible = true
	S.fighting = true
	screen:SetAttribute("Night", true)
	GuiService.TouchControlsEnabled = false
	Hud.navShown()
	R.fov = if Workspace.CurrentCamera then Workspace.CurrentCamera.FieldOfView else 70
	-- HudHover's card waits while the mouse is over one of the battle's panels or buttons (anything of the layer
	-- the eye stops on), not over the model behind it; `p` is in the HUD's pixels (the top bar left out). Painted
	-- pieces count by name: the meter's glow and the flames are big clear ImageLabels that stay Visible
	local gui = screen.Parent :: PlayerGui
	S.rumbleOver = function(p: Vector2): boolean
		for _, g in gui:GetGuiObjectsAtPosition(p.X, p.Y) do
			local painted = g:IsA("ImageLabel") and (g.Name == "Art" or g.Name == "Tube" or g.Name == "BadgeArt")
			if g:IsDescendantOf(layer) and (g:IsA("GuiButton") or painted or g.BackgroundTransparency < 0.9) then
				return true
			end
		end
		return false
	end
	bindKeys(true)
end

local function close()
	layer.Visible = false
	R.b, R.narrating = nil, nil
	R.speed = 1 -- the server starts every battle at x1
	RumbleArt.set(fastBtn, "tab")
	R.zzz, R.active, S.rumbleOver = false, 0, nil
	R.plan, R.pending, R.step, R.selling, R.marks, R.navStep = { acts = {} }, nil, "attack", false, {}, ""
	R.trail, R.soldBy = {}, nil -- (no fresh(): it needs R.b)
	meter.stop()
	board.reset()
	ui.panel(nil, opt)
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
	if first then
		board.battle(R.b)
	end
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
	R.narrating, R.cut = nil, nil -- (a skipped card's bars and title go now, not at its delay's end)
	cutTitle.Visible, bars[1].Visible, bars[2].Visible = false, false, false
	camHome(0.4)
	local phase = R.b.phase
	if phase == "plan" then
		-- at ZZZ the plan opens on the UNLEASH screen, once each time the meter gets there
		local _, tier = RumbleRules.rank(R.b.rumble)
		local offer = tier == #RumbleRules.RANKS and not R.zzz
		R.zzz = tier == #RumbleRules.RANKS
		fresh(offer)
	elseif phase == "dodge" then
		task.spawn(runDodges)
	else
		R.step, R.cursor, R.picks = "over", 1, {}
		App.rumbleDraw()
		drawPanel()
	end
end)

-- Before a battle: the two items for its slots (gp_item_bag), then Start.
local picker = RumbleArt.panel(root, UDim2.fromOffset(560, 300))
picker.AnchorPoint, picker.Position, picker.Visible, picker.ZIndex =
	Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), false, 26
label(picker, "RUMBLE TURNS", 26, C.ink, UDim2.fromOffset(22, 16), UDim2.new(1, -44, 0, 32))
label(
	picker,
	"Your team (or a test team) against ten levels of the Legion. Pick two items for your slots. Nothing is saved or paid.",
	15,
	C.muted,
	UDim2.fromOffset(22, 52),
	UDim2.new(1, -44, 0, 44)
)
local pickerRow = row(picker, UDim2.fromOffset(18, 104), UDim2.new(1, -36, 0, 110))
local pickerFoot = row(picker, UDim2.new(0, 18, 1, -60), UDim2.new(1, -36, 0, 48))
local function drawPicker()
	Style.clear(pickerRow)
	for _, id in { "pods", "feather", "gourd", "horn" } do
		local it = RumbleRules.ITEMS[id]
		RumbleArt.button(pickerRow, it.name, function()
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
		end, if R.items[id] then "tabon" else "tab", UDim2.fromOffset(250, 44))
	end
end
RumbleArt.button(pickerFoot, "Start", function()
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
end, "tabon", UDim2.fromOffset(160, 44))
RumbleArt.button(pickerFoot, "Cancel", function()
	picker.Visible = false
end, "tab", UDim2.fromOffset(140, 44))

-- the way in: the admin menu's Spawn tab (admins only until the server times the presses, decision 0164)
if App.adminTests then
	Style.button(App.adminTests, "Rumble Turns", function()
		App.show(nil)
		drawPicker()
		picker.Visible = true
	end, "primary", UDim2.new(1, 0, 0, 44)).LayoutOrder =
		-2
end

return nil
