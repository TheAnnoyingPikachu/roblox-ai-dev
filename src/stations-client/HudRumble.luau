--!strict
-- Rumble Turns (decisions 0161, 0163 and 0164, the official version): the battle's screens over a view from behind
-- the team of the arena the server (Rumble.luau) stands it in, flicking to a frontal close-up of whatever the
-- planning cursor is on. Planning starts and ends on HOME (SHANNON 2026-12-07: "a general menu that youre going to
-- start and end each turn on"; the HUD v2 boards of 2026-12-07): YOUR TEAM (the stamina bar, then each animal's
-- health, plan, item and card; a tap selects it), the side panel (‹ the animal › and ATTACK, ITEMS, GUARD, CARDS,
-- each opening its submenu in the box) and the box: YOUR CHAIN on HOME (a row an animal, the turn's damage, the QTE
-- chain with its predicted score, and GO once every standing animal has an attack or Guard), or the submenu: the
-- block of four (a one-foe move raises the box into the pick-a-foe pop-up), the items (the ally pop-up for one that
-- goes to an animal), Guard, the hand (a power card of its suit or a move card, NO CARD, SELL A CARD one a turn, or
-- UNSELL). ‹ › (Q / E, LB / RB) switch the animal anywhere. Nothing jumps on by itself; Back closes a pop-up or sell
-- mode, then a submenu; the plan's acts stay in team order whatever order they are planned in. Whatever the cursor
-- is on that costs or gives stamina shows on the bar first. The score gauge (RumbleMeter, decision 0165) rates each
-- set, a turn's attacks, from nothing, with the forecast as a ghost pin; RUMBLE! is ready once its charge (the
-- points since the last one) is FULL, stronger at each mark past it, and at the last the plan opens on its UNLEASH
-- screen. A won level and the stage's end show the overall rating.
-- RumblePlan draws the stage pill and the press strip, RumbleMenu the planning menu and the won panel, RumbleArt the
-- Forge pieces and icons: this file decides every option, they only draw. GO runs the presses (RumbleQte draws them: Tap for Attack, Stop for Defence, Combo for
-- Utility, Mash for the Titan; a card's are shuffled): every move's in team order, then the cards' as finishers
-- (decision 0164), each animal's seen from its side. Then the play-by-play while the server plays the turn (a card's
-- film seen from the side over the battle, its hit on the foes it strikes; each step's score floats off the meter), the
-- Legion's dodges, the cards to pick after a won level, and the end of a stage. Keys: Space or Enter to press, WASD
-- or the arrows for a direction; the
-- planning menu by the arrows (d-pad, stick: to the nearest option that way), Space/Enter/A to choose, Backspace/B
-- back; on a touch screen the box itself. Admins open it from the admin menu's Spawn tab.
-- A campaign battle (decision 0167: the War Map's launch panel starts it, `b.campaign`): while it is `locked` ITEMS and
-- SELL A CARD are not there at all; a won level's panel says what it banked and its stars, the boss's the region's
-- settlement and the way back to the War Map, a loss that the run starts again; LEAVE asks once while a run is on.
-- The intro's battles (decision 0167 J: `b.scripted`) have no LEAVE and no end panel (HudIntro's Skip and its cards
-- are theirs), and while HudIntro teaches them it sets `S.teach`: `plan` switches off every option of the planning
-- view but the lesson's, `may` says whether RUMBLE!, Back and the UNLEASH screen are on, `ok` is the press of a
-- lesson that only tells, and a press it teaches comes round again until something is pressed (`taught`).
-- One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local LevelRules = require(Shared:WaitForChild("LevelRules"))
local RumbleCampaign = require(Shared:WaitForChild("RumbleCampaign"))
local RumbleRules = require(Shared:WaitForChild("RumbleRules"))
local PowerFlipbooks = require(Shared:WaitForChild("PowerFlipbooks"))
local PREVIEW = require(game:GetService("ReplicatedStorage"):WaitForChild("Preview"))
if not PREVIEW then
	PowerFlipbooks.dropPreview()
end
local StationRules = require(Shared:WaitForChild("StationRules"))
local Format = require(ReplicatedStorage:WaitForChild("Kit"):WaitForChild("Format"))
local Style = require(script.Parent:WaitForChild("Style"))
local Flipbook = require(script.Parent:WaitForChild("Flipbook"))
local Clips = require(script.Parent:WaitForChild("Clips"))
local RumbleFx = require(script.Parent:WaitForChild("RumbleFx"))
local RumbleMeter = require(script.Parent:WaitForChild("RumbleMeter"))
local RumbleQte = require(script.Parent:WaitForChild("RumbleQte"))
local RumblePlan = require(script.Parent:WaitForChild("RumblePlan"))
local RumbleMenu = require(script.Parent:WaitForChild("RumbleMenu"))
local FoeTags = require(script.Parent:WaitForChild("FoeTags"))
local RumbleArt = require(script.Parent:WaitForChild("RumbleArt"))
local remotes = ReplicatedStorage:WaitForChild("StationsRemotes")
local request = remotes:WaitForChild("Request") :: RemoteFunction
local fx = remotes:WaitForChild("Fx") :: RemoteEvent
local pressed = remotes:WaitForChild("Press") :: RemoteEvent -- the presses, to the server as they are made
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
	titan = { name = "Titan", short = "TTN", colour = C.gold }, -- (the board's gold: its move tiles and chain boxes)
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
-- RumbleRules.fits' and check's reasons, as a card or the GO coin shows them (a card words "suit" itself).
local WHY = {
	needs_move = "needs a move",
	no_damage = "needs a move that hits",
	already_all = "already hits every foe",
	stamina = "not enough stamina",
	unplanned = "plan every animal",
	rumble = "RUMBLE! needs S",
	order = "plan the animals in team order",
	phase = "wait for your turn",
	sell = "one sale a turn",
	unit = "plan only standing animals",
	kind = "pick an action",
	move = "pick a move",
	target = "pick a foe",
	item = "that item is used up",
	ally = "pick who gets the item",
	card = "a card can go on one animal",
	suit = "a card is on the wrong animal",
}
-- A card's name: "Attack ★★" (the one name the lessons, the card's face and the goodbye give it: QA sweep, PLAY-19),
-- or a move card's own ("SWEEP").
local function cardText(c: RumbleRules.Card): string
	local mc = c.move and RumbleRules.MOVE_CARDS[c.move]
	return if mc then string.upper(mc.name) else `{SUIT[c.suit].name} {STARS[c.stars]}`
end
-- How long the server takes over each event (Rumble.luau's waits, its 0.15 s lead-in included), so the play-by-play
-- keeps up with it; any other event is the lead-in alone.
local TAKES = {
	rumble = 1.8,
	move = 1.3,
	card = 2.35,
	combo = 1.95,
	hit = 1.1,
	glance = 1.1,
	wave = 0.95,
	won = 0.95,
	item = 0.65,
	mend = 1.1,
	late = 1.1,
	roar = 1.35,
}
-- When each event's blows land on the server (a fired card without a flipbook; one with lands on its book's
-- impact frame): the meter moves then, so a rank-up lands on the hit that caused it. Any other event: its lead-in.
local IMPACT = { rumble = 0.6, move = 0.6, card = 1.05, combo = 0.75, hit = 0.6, glance = 0.6, mend = 0.6 }

type Act = RumbleRules.Act
local R = {
	b = nil :: any, -- the battle as the server last sent it
	busy = false,
	centre = nil :: CFrame?,
	camTween = nil :: Tween?, -- the camera's move under way (camHome)
	base = nil :: CFrame?, -- where camHome sent it, and when the sway about it may start
	still = 0,
	folder = "",
	plan = { acts = {} } :: RumbleRules.Plan, -- its acts always in ascending unit order (act() inserts sorted)
	step = "plan", -- unleash, plan, pressing, dodging, watching, over
	unit = 0, -- the animal selected, by team slot (0: none)
	tab = "home", -- the menu shown: home, or a submenu (moves: ATTACK; items; cards), kept across animals
	pick = nil :: string?, -- the tile whose picker is open ("move:k" the foes, "item:k" the allies): the act waits
	selling = false, -- the cards tab's sell mode: its cards are for sale (Back leaves it)
	at = "", -- the id of the option under the cursor (RumbleMenu's ids)
	marks = {} :: { [string]: string }, -- each row's last id: fan, foes, allies
	slide = 0, -- -1 / 0 / 1: the next draw slides the box's content that way (an animal switched), then 0
	phone = false, -- the menu's phone layout (relayout), so the words picked fit
	queue = {} :: { { k: string, t: number } }, -- presses waiting for the press runner
	J = nil :: RumbleRules.Judging?, -- this client's own judging of the press phase on now
	sent = 0, -- messages on the press channel this phase
	said = {} :: { [number]: string }, -- the server's grade of each ring, as they come
	picks = {} :: { number }, -- cards chosen after a won level
	boon = nil :: string?, -- or "heal", chosen in their place (decisions 0173 and 0186)
	ends = nil :: number?, -- the shared clock when the turn being planned runs out (nil: none runs)
	streak = 0, -- Perfect presses in a row, as timed here
	spare = 0, -- the stamina the pool has room for: a streak pays only into it
	holding = false, -- a held press is on: the key's coming up is told
	speed = 1,
	items = { pods = true, horn = true } :: { [string]: boolean },
	narrating = nil :: any, -- the play-by-play running now
	books = {} :: { [number]: Flipbook.Loaded }, -- the plan's power cards' flipbooks by animal, loading since GO
	cursor = 1, -- the planning cursor: which of `opts`
	opts = {} :: { RumbleMenu.Reg }, -- the options the keys reach, as RumbleMenu registers them
	aimed = "", -- "side:slot" the camera is on, "" home
	shot = nil :: CFrame?, -- the close shot held, nil home
	muted = {} :: { any }, -- Highlights and health bars switched off while a model glows (each has Enabled)
	faded = {} :: { BasePart }, -- parts faded out of the close shot's way
	stick = false,
	fov = 70, -- the player's own, back at close
	zzz = false, -- the meter's at ZZZ and its UNLEASH screen has been offered (once each time it gets there)
	active = 0, -- the animal pressing now, or being hit in a dodge (0: none)
	cut = nil :: any, -- the card scene on screen now: a cutscene's late end leaves a later one alone
	staging = false, -- an animal performing its card over the battle (perform): no hover card as it runs under the mouse
	pulse = nil :: Tween?, -- the ring under the lit model breathing
	note = nil :: any, -- a campaign battle's note from the server: `banked` (a won level's pay), `settled`, `resumed`
	sure = false, -- LEAVE has asked (a campaign run still on): the next press leaves
	after = nil :: number?, -- the region whose War Map opens when this battle closes (its boss fell)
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

-- The planning menu at the bottom (RumbleMenu: the command box, the GO cluster, the won panel). Its cursor, its keys
-- and Back are this file's; a tap or hover points by id.
local point, nav, back -- (set below) the cursor onto an option, a key while planning, Back
local ui = RumbleMenu.new(layer, {
	nav = function(k: string)
		nav(k)
	end,
	point = function(id: string)
		for n, o in R.opts do
			if o.id == id then
				point(n)
				return
			end
		end
	end,
})
local menu = ui.root -- shown while planning; it and the won panel are the keys' gate

-- the stage pill, the chain bar while planning and the press strip (RumblePlan)
local board = RumblePlan.new(layer)

-- the score gauge (decision 0165) at the right; the RUMBLE! button under it arms the plan's RUMBLE!
local function toggleRumble()
	if S.teach and not S.teach.may("rumble") then -- (off until the intro's own lesson)
		return
	end
	R.plan.rumble = not R.plan.rumble
	App.rumbleDraw()
end
local meter = RumbleMeter.new(layer, toggleRumble)
do -- the RUMBLE! button's medallion, half over its left edge ("RUMBLE! ON ✓" fills its width); relayout sizes it
	local ic = RumbleArt.icon(meter.button, "rumble", 26)
	ic.Name, ic.AnchorPoint, ic.Position, ic.ZIndex = "RumbleIcon", Vector2.new(0.5, 0.5), UDim2.fromScale(0, 0.5), 2
end

-- Send request `name` and, when the server refuses it, say why: whether it went through. A button that changes the
-- screen waits for this, so a refusal leaves the screen as it was (QA sweep, RUM-23).
local function asked(name: string, ...: any): boolean
	local ok, code = request:InvokeServer(name, ...)
	if not ok then
		Style.toast(screen, REFUSED[code] or `Can't do that ({code})`, nil, "bad")
	end
	return ok == true
end

-- LEAVE. Backing out of a campaign run that is still on ends it (decision 0167 H), so it asks once: the button reads
-- SURE? and the next press leaves. Between two levels (the card pick) the server keeps the run for an hour (QA
-- sweep, PLAY-32), so there it leaves at once and says so.
local leaveBtn: TextButton
local function leave()
	local b = R.b
	local between = b ~= nil and b.campaign and b.phase == "pick"
	-- (a bounty or a tower climb has no run to lose, so it is left at once)
	if
		b
		and b.campaign
		and not RumbleRules.aside(b)
		and b.phase ~= "lost"
		and b.phase ~= "cleared"
		and not between
		and not R.sure
	then
		R.sure, leaveBtn.Text = true, "SURE?"
		-- (QA sweep, PLAY-42: "you keep what you have won", and the stars just won were gone from the map)
		Style.toast(
			screen,
			"You keep the coins and XP. Stars count when the boss falls. The run goes back to level 1.",
			6,
			"info"
		)
		return
	end
	if asked("rumble_leave") then
		R.sure, leaveBtn.Text = false, "LEAVE"
		if between then
			Style.toast(screen, `Your run waits for an hour: come back to level {b.level + 1}.`, 6, "good")
		end
	end
end
leaveBtn = RumbleArt.button(layer, "LEAVE", leave, "tab", UDim2.fromOffset(96, 40))
leaveBtn.AnchorPoint = Vector2.new(1, 0)

-- the play-by-play while a turn plays out: RumbleArt's cream panel, x2 and SKIP on its tabs (x2 gold while on)
local feed = RumbleArt.panel(layer, UDim2.fromOffset(760, 120))
feed.Name, feed.AnchorPoint, feed.Position = "RumbleFeed", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -12)
local feedText = label(feed, "", 15, C.ink, UDim2.fromOffset(20, 10), UDim2.new(1, -152, 1, -20))
feedText.TextYAlignment, feedText.RichText = Enum.TextYAlignment.Bottom, true
local fastBtn: TextButton
local function toggleFast()
	local to = if R.speed == 1 then 2 else 1
	if asked("rumble_speed", to) then -- gold only once the server plays at that speed
		R.speed = to
		RumbleArt.set(fastBtn, if to == 2 then "tabon" else "tab")
	end
end
fastBtn = RumbleArt.button(feed, "x2", toggleFast, "tab", UDim2.fromOffset(110, 44))
fastBtn.AnchorPoint = Vector2.new(1, 0)
local skipBtn = RumbleArt.button(feed, "SKIP", function()
	asked("rumble_speed", 3)
end, "tab", UDim2.fromOffset(110, 44))
skipBtn.AnchorPoint = Vector2.new(1, 1)
do -- LEAVE, x2 and SKIP wear their pad button's picture while a pad is in hand (QA sweep, card 41)
	local input = game:GetService("UserInputService")
	for b, key in
		{ [leaveBtn] = Enum.KeyCode.ButtonSelect, [fastBtn] = Enum.KeyCode.ButtonY, [skipBtn] = Enum.KeyCode.ButtonX }
	do
		local g = Instance.new("ImageLabel")
		g.Name, g.BackgroundTransparency, g.ZIndex = "Pad", 1, 8
		g.Size, g.AnchorPoint, g.Position = UDim2.fromOffset(28, 28), Vector2.new(0.5, 0.5), UDim2.fromScale(0, 0.5)
		g.Image = input:GetImageForKeyCode(key)
		g.BackgroundColor3, g.BackgroundTransparency = C.ink, 0 -- (the picture is white: unseen on cream)
		Style.round(g, 14)
		local function show()
			g.Visible = input.PreferredInput == Enum.PreferredInput.Gamepad
		end
		show()
		Style.onInput(show)
		g.Parent = b
	end
end

-- the presses (RumbleQte: the Forge concepts' ring, fire bar, combo and RUMBLE! button; its touch pad queues here)
-- (stamped as the key goes down, on the clock the server shares: Workspace:GetServerTimeNow())
local function push(k: string)
	if k == "release" and not R.holding then
		return
	end
	table.insert(R.queue, { k = k, t = Workspace:GetServerTimeNow() })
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

-- The camera's home (SHANNON, 2026-12-07: "adjust the base camera position as it doesnt frame the fight very
-- well"; 2026-12-13: "much of the battle if framed very far to the left"): from the side of the line to the Legion,
-- HOME_YAW round and HOME_PITCH down, so the Legion stands on the left and the team on the right with nobody behind
-- anybody (from the -Z side the slanted team steps back in a row, its Titan last; from +Z it stacked up). As close as
-- it can stand with every Hit of both sides inside HOME_RECT, the screen the HUD leaves free (under the stage pill,
-- over the hint bar and the panels, left of the meter's column), and in the screen's middle as far as that allows.
-- A tall team, a long Legion or another screen shape fits by itself: tune these, not the fit. FOV 48 (SHANNON,
-- 2026-12-06: "zoom out from the animals slightly"). Rumble.luau stands the player's character out of it.
local HOME_YAW, HOME_PITCH = -math.rad(64), math.rad(26)
local HOME_RECT = { 0.04, 0.84, 0.17, 0.65 } -- x from, x to, y from, y to (down), of the screen; it holds the middle
-- (measured at 1736x764; a phone's has the team's chips up its left side and a short box below)
local PHONE_RECT = { 0.17, 0.82, 0.27, 0.69 }
local function view(): CFrame?
	local c, cam = R.centre, Workspace.CurrentCamera
	if c == nil or cam == nil then
		return nil
	end
	local pts = { c.Position }
	local f = Workspace:FindFirstChild(R.folder)
	for _, m in if f then f:GetChildren() else {} do
		local hit, side = m:FindFirstChild("Hit") :: BasePart?, m:GetAttribute("Side")
		if hit and (side == 1 or side == 2) then
			for i = 0, 7 do
				local corner = Vector3.new(i % 2 * 2 - 1, i // 2 % 2 * 2 - 1, i // 4 * 2 - 1)
				table.insert(pts, hit.CFrame * (corner * hit.Size / 2))
			end
		end
	end
	local yaw, pitch = HOME_YAW, HOME_PITCH
	local rect = if R.phone then PHONE_RECT else HOME_RECT
	local look = c:VectorToWorldSpace(
		Vector3.new(math.cos(yaw) * math.cos(pitch), -math.sin(pitch), -math.sin(yaw) * math.cos(pitch))
	)
	local rot = CFrame.lookAt(Vector3.zero, look)
	local right, up = rot.RightVector, rot.UpVector
	local tanV = math.tan(math.rad(48) / 2)
	local tanH = tanV * cam.ViewportSize.X / math.max(1, cam.ViewportSize.Y)
	local x0, x1 = (2 * rect[1] - 1) * tanH, (2 * rect[2] - 1) * tanH
	local y0, y1 = (1 - 2 * rect[4]) * tanV, (1 - 2 * rect[3]) * tanV
	-- standing w back, each point allows the eye's right and up shifts an interval: the least w where they all meet
	-- (halved for, as the rect holds the middle, a fit only gets easier further back), the eye as near as that lets it
	-- to where the fight is in the screen's middle (`slo`, `shi`: the same interval for the whole width)
	local function fit(w: number): Vector3?
		local ulo, uhi, vlo, vhi = -math.huge, math.huge, -math.huge, math.huge
		local slo, shi = -math.huge, math.huge
		for k, p in pts do
			local q = p - pts[1]
			local x, y, z = q:Dot(right), q:Dot(up), q:Dot(look) + w
			if z < 1 then
				return nil
			end
			ulo, uhi = math.max(ulo, x - x1 * z), math.min(uhi, x - x0 * z)
			vlo, vhi = math.max(vlo, y - y1 * z), math.min(vhi, y - y0 * z)
			if k > 1 then -- (the first is the battle's centre, not a body)
				slo, shi = math.max(slo, x - tanH * z), math.min(shi, x + tanH * z)
			end
		end
		if ulo > uhi or vlo > vhi then
			return nil
		end
		return pts[1] + right * math.clamp((slo + shi) / 2, ulo, uhi) + up * (vlo + vhi) / 2 - look * w
	end
	local near, far = 0, 4000
	for _ = 1, 30 do
		local w = (near + far) / 2
		if fit(w) then
			far = w
		else
			near = w
		end
	end
	local eye = fit(far) :: Vector3
	return CFrame.lookAt(eye, eye + look)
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
	FoeTags.away(to ~= nil) -- (the foes' row stands in for their tags while the camera is on an animal)
	if to == nil then
		R.aimed = ""
		light(nil)
	end
	local want = to or view()
	if cam == nil or want == nil then
		return
	end
	R.base, R.still = want, os.clock() + (seconds or 0) + 0.6 -- (the drift waits for the move to land)
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 48
	-- a move still under way is dropped first: a cut made under it was carried off to that move's end (seen in
	-- Studio, 2026-12-13: a battle opened on bare ground, the first shot's tween outliving the retaken one's cut)
	if R.camTween then
		R.camTween:Cancel()
		R.camTween = nil
	end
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
	R.camTween = TweenService:Create(cam, TweenInfo.new(seconds, Enum.EasingStyle.Quad), { CFrame = want })
	R.camTween:Play()
end

-- While nothing moves the camera, it sways a little round what it looks at, so a battle waiting on the player is
-- not a still picture (off with reduced motion). It eases in, and any camHome starts it over.
game:GetService("RunService").RenderStepped:Connect(function()
	local cam, base = Workspace.CurrentCamera, R.base
	if cam == nil or base == nil or R.centre == nil or not S.fighting or GuiService.ReducedMotionEnabled then
		return
	end
	local t = os.clock() - R.still
	if t <= 0 then
		return
	end
	local much = math.min(1, t / 3)
	local pivot = base.Position + base.LookVector * ((R.centre :: CFrame).Position - base.Position).Magnitude
	local turn = math.sin(t * 0.32) * math.rad(2.2) * much
	cam.CFrame = CFrame.new(pivot + Vector3.new(0, math.sin(t * 0.55) * 0.25 * much, 0))
		* CFrame.Angles(0, turn, 0)
		* CFrame.new(-pivot)
		* base
end)

-- The place itself: embers drifting over the arena, and in a campaign battle the light tinted to the region's
-- land (`colour`; qa_cmp_lands, the owner's "tint"). Both are this client's alone. `nil, false` takes them down.
do
	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "RumbleLand"
	local air = Instance.new("Part")
	air.Name, air.Anchored, air.Transparency, air.Size = "RumbleAir", true, 1, Vector3.new(80, 10, 80)
	air.CanCollide, air.CanQuery, air.CanTouch = false, false, false
	local embers = Instance.new("ParticleEmitter")
	embers.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	embers.Rate, embers.LightEmission = 14, 0.9
	embers.Lifetime, embers.Speed = NumberRange.new(4, 7), NumberRange.new(0.5, 2)
	embers.SpreadAngle, embers.Acceleration = Vector2.new(35, 35), Vector3.new(0, 0.5, 0)
	embers.Size = NumberSequence.new(0.7, 0.1)
	embers.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	embers.Parent = air
	App.dress = function(colour: Color3?, on: boolean)
		local cam, c = Workspace.CurrentCamera, R.centre
		if not on or cam == nil or c == nil then
			tint.Parent, air.Parent = nil, nil
			return
		end
		tint.TintColor = if colour then Color3.new(1, 1, 1):Lerp(colour, 0.35) else Color3.new(1, 1, 1)
		tint.Parent = if colour then cam else nil
		embers.Color = ColorSequence.new(colour or Color3.fromRGB(255, 190, 90))
		embers.Enabled = not GuiService.ReducedMotionEnabled
		air.Position = c.Position + Vector3.new(0, 4, 0)
		air.Parent = cam
	end
end

-- The character stands still for a battle's length, whatever the input (QA sweep, HUD-27: only the touch stick was
-- hidden, so a keyboard or gamepad player walked it off its spot), and is let go when the battle closes. The
-- speeds given back are the place's own: this screen never saw the character's, which may be a new one after a
-- reset. Returns the character's Humanoid, if it is there.
local function hold(still: boolean): Humanoid?
	local character = game:GetService("Players").LocalPlayer.Character
	local h = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local own = game:GetService("StarterPlayer")
	if h and still and h.WalkSpeed ~= 0 then
		h.WalkSpeed, h.JumpPower, h.JumpHeight = 0, 0, 0
	elseif h and not still then
		h.WalkSpeed, h.JumpPower, h.JumpHeight = own.CharacterWalkSpeed, own.CharacterJumpPower, own.CharacterJumpHeight
	end
	return h
end

-- Anything else that takes the camera (a respawn, another script) gives it back, on the shot it held; and a
-- character that respawns in the battle is held still like the one before it.
game:GetService("RunService").RenderStepped:Connect(function()
	local cam = Workspace.CurrentCamera
	if layer.Visible and cam and cam.CameraType ~= Enum.CameraType.Scriptable then
		camHome(nil, R.shot)
	end
	if layer.Visible then
		hold(true)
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

-- Whether `o` stands in front of `m` and over it on screen, seen from `cf` (`mid`: m's middle): nearer the eye, and off
-- the line to m by less than its own half-size and m's at its depth. Such a model fades so m is seen.
local function inFront(cf: CFrame, mid: Vector3, m: Model, o: Instance): boolean
	local hit, own = o:FindFirstChild("Hit") :: BasePart?, m:FindFirstChild("Hit") :: BasePart?
	if o == m or hit == nil or own == nil then
		return false
	end
	local ray = mid - cf.Position
	local t = math.max(0, (hit.Position - cf.Position):Dot(ray) / ray:Dot(ray))
	return t < 0.95
		and (cf.Position + ray * t - hit.Position).Magnitude < (hit.Size.Magnitude + own.Size.Magnitude * t) / 2
end
local FADE = 0.6 -- a film's other models: still there, the one behind seen through them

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
	-- the battle stays round it, teammates too (SHANNON, 2026-12-07: with them stepped out "you cannot see your other
	-- creatures"), so a move along the line is seen to move; whatever stands in front of it is hidden (QA sweep,
	-- PLAY-20: faded, the Titan was a grey ghost over a third of the screen and over the foe the lesson pointed at)
	local f = Workspace:FindFirstChild(R.folder)
	for _, o in if f then f:GetChildren() else {} do
		if inFront(cf, mid, m, o) then
			for _, p in o:GetDescendants() do
				if p:IsA("BasePart") then
					p.LocalTransparencyModifier = 1
					table.insert(R.faded, p)
				end
			end
		end
	end
	camHome(if beside then 0.3 else 0.2, cf)
end

-- HOME (SHANNON, 2026-12-07: "show the entire team on home"): the camera home, the whole team and the Legion in
-- shot, the animal being planned lit where it stands; its solo close-up is for the menus. A model still streaming
-- in gets its glow on the next point.
local function homeShot(unit: number)
	local key = `1:{unit}:wide`
	if key == R.aimed then
		return
	end
	camHome(0.3)
	local m = modelOf(1, unit)
	if m then
		R.aimed = key
		light(m, 1)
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

-- A film's shot (STATION-270): level, square to the battle from the +Z side, aimed at the middle of the picture whose
-- PIN point is on `feet`, and as far off as puts that picture at FILM of the screen's height (the side-on films are
-- rendered from the same place: powers.py POWERS_SIDE, each framed to hold its whole attack).
local FILM = 0.6
local function filmShot(feet: Vector3, tall: number, own: PowerFlipbooks.Pin?): CFrame
	local c, p: PowerFlipbooks.Pin = R.centre :: CFrame, own or PowerFlipbooks.PIN
	local fh = p.scale * tall -- the picture's height, in studs at the film's depth
	local fw = fh * PowerFlipbooks.CELL_W / PowerFlipbooks.CELL_H
	local mid = feet + c.XVector * ((0.5 - p.x) * fw) + Vector3.new(0, (p.y - 0.5) * fh, 0)
	local dist = fh / FILM / 2 / math.tan(math.rad(48 / 2)) -- camHome's field of view
	return CFrame.lookAt(mid + c.ZVector * dist, mid)
end

-- The team's other animals out of a power attack's way (SHANNON: "hide the other creatures" while it plays): their
-- parts into `hidden` (the caller keeps them hidden), their shown bars off into `muted`.
local function hideTeam(m: Model, hidden: { BasePart }, muted: { BillboardGui })
	local f = Workspace:FindFirstChild(R.folder)
	for _, o in if f then f:GetChildren() else {} do
		if o ~= m and o:GetAttribute("Side") == 1 then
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

-- A book's stage (PowerFlipbooks.STAGES) when its animal's baked clips hold the stage's clip; else nil: its sheets play.
local function stageOf(asset: string, book: PowerFlipbooks.Book): PowerFlipbooks.Stage?
	local s = if book.stage then PowerFlipbooks.STAGES[book.stage] else nil
	return if s and Clips.has(asset, s.clip) then s else nil
end

-- A staged power attack (STATION-271, STATION-272; SHANNON: "actually make the model do it"): the animal performs its
-- card's clip in its flipbook's place, at the book's timing, so the server's hits land on its impact. This client moves
-- it on the stage's path (PowerFlipbooks.travel) onto the foes it hits (`targets`) and home, and puts it back where
-- the server has it (the server leaves it be while a book plays); the camera watches side-on and shakes on its blows.
-- `hidden` (its teammates) is kept hidden; `muted` takes its own bars, which would fly with it.
local function perform(
	m: Model,
	hit: BasePart,
	book: PowerFlipbooks.Book,
	stage: PowerFlipbooks.Stage,
	targets: { { foe: number } },
	alive: () -> boolean,
	hidden: { BasePart },
	muted: { BillboardGui }
)
	local base, cam, c = m.PrimaryPart, Workspace.CurrentCamera, R.centre :: CFrame
	if base == nil or cam == nil then
		return
	end
	for _, g in m:GetDescendants() do
		if g:IsA("BillboardGui") and g.Enabled then
			g.Enabled = false
			table.insert(muted, g)
		end
	end
	local home, tall, long = base.CFrame, hit.Size.Y, math.max(hit.Size.X, hit.Size.Z)
	local ground = hit.Position.Y - tall / 2
	local sum, n, high, hits = Vector3.zero, 0, 0, {} :: { BasePart }
	for _, t in targets do
		local foe = modelOf(2, t.foe)
		local foeHit = if foe then foe:FindFirstChild("Hit") :: BasePart? else nil
		if foeHit then
			sum, n, high = sum + foeHit.Position, n + 1, high + foeHit.Size.Y
			table.insert(hits, foeHit)
		end
	end
	local ahead = (c.XVector * Vector3.new(1, 0, 1)).Unit -- the team faces the foes: the battle's +X
	local foes = if n > 0 then sum / n else home.Position + ahead * long
	local under = Vector3.new(foes.X, ground, foes.Z)
	local way = (under - home.Position) * Vector3.new(1, 0, 1)
	local dir = if way.Magnitude > 1e-3 then way.Unit else ahead
	local front = 0 -- how far the foes' near side is from their middle, along its way (their boxes' half depth)
	for _, h in hits do
		local cf, size = h.CFrame, h.Size / 2
		front += (math.abs(dir:Dot(cf.XVector)) * size.X + math.abs(dir:Dot(cf.ZVector)) * size.Z) / #hits
	end
	-- it stops `reach` of its lengths short of their near side (so a crash's forefeet come down on them)
	local dist = if stage.path then math.max(0, way.Magnitude - front - (stage.reach or 0) * long) else 0
	local land = home.Position + dir * dist
	-- it turns to them as it sets off, and back as it comes home
	local turned = CFrame.Angles(0, math.atan2(ahead:Cross(dir).Y, ahead:Dot(dir)), 0) * home.Rotation
	local function smooth(u: number): number
		u = math.clamp(u, 0, 1)
		return u * u * (3 - 2 * u)
	end
	-- the shots: level, from the battle's +Z side, `wide` studs across at `mid`, the ground 72 % of the way down (where
	-- a film's feet stand, PowerFlipbooks.PIN: the HUD's play-by-play is under it)
	local tan = math.tan(math.rad(48 / 2)) -- camHome's field of view
	local aspect = cam.ViewportSize.X / math.max(1, cam.ViewportSize.Y)
	local function side(mid: Vector3, wide: number): CFrame
		local h = wide / aspect
		local at = Vector3.new(mid.X, ground + 0.22 * h, mid.Z)
		return CFrame.lookAt(at + c.ZVector * (h / 2 / tan), at)
	end
	local close = 2 * tall * aspect -- (the least that holds a tall animal, a cry or a rear above it)
	local open = side(home.Position, math.max(2.6 * long, close))
	-- (the wide shot holds it and the foes it rushes or its spell flies to; the landing shot it and the foes it struck,
	-- as it stops clear of them)
	local reach = way.Magnitude
	local top = PowerFlipbooks.top(stage)
	-- (no less than 14 studs to spare: a meerkat's own length would leave the foes at the picture's edge)
	local spare = math.max(2.6 * long, 14)
	local wide = side(home.Position + dir * reach / 2, math.max(reach + spare, tall * (1.4 + top) / 0.7 * aspect))
	local crash = side(land:Lerp(under, 0.5), math.max(3.2 * long, close))
	-- the foes between that shot's camera and where it lands or its middle, bar those it struck, faded while it is
	-- there (as a film's: inFront)
	local ghosts: { BasePart } = {}
	local folder = Workspace:FindFirstChild(R.folder)
	local chest = Vector3.new(0, tall / 2, 0)
	for _, o in if folder then folder:GetChildren() else {} do
		local struck = table.find(hits, o:FindFirstChild("Hit") :: BasePart) ~= nil
		local before = inFront(crash, land + chest, m, o) or inFront(crash, land:Lerp(under, 0.5) + chest, m, o)
		if o:GetAttribute("Side") == 2 and not struck and before then
			for _, p in o:GetDescendants() do
				if p:IsA("BasePart") then
					table.insert(ghosts, p)
				end
			end
		end
	end
	-- its title up under the stage pill, out of its way
	cutTitle.Position = UDim2.new(
		0.5,
		0,
		(board.pill.AbsolutePosition.Y + board.pill.AbsoluteSize.Y - films.AbsolutePosition.Y) / films.AbsoluteSize.Y,
		34
	)
	local cfOf: { [string]: CFrame } = { home = open, wide = wide, land = crash }
	local shots = stage.shots
	-- the shot at `t`, and which it is nearer
	local function shotAt(t: number): (CFrame, string)
		for i = #shots, 1, -1 do
			local a = shots[i]
			if t >= a.t then
				local b = shots[math.min(i + 1, #shots)]
				local u = if b.t > a.t then smooth((t - a.t) / (b.t - a.t)) else 0
				return cfOf[a.on]:Lerp(cfOf[b.on], u), if u < 0.5 then a.on else b.on
			end
		end
		return cfOf[shots[1].on], shots[1].on
	end
	-- the clip's own clock: a game clip (`own`) runs slowed until its hit lands on the book's, then at its pace
	local hitAt = book.impact / book.fps
	local function clipAt(t: number): number
		local own = stage.own
		return if own == nil then t elseif t < hitAt then t * own / hitAt else t - (hitAt - own)
	end
	local was =
		{ m:GetAttribute("Anim"), m:GetAttribute("AnimAt"), m:GetAttribute("AimAt"), m:GetAttribute("AimHeight") }
	m:SetAttribute("AimAt", under) -- (its spell's ground under the foes)
	m:SetAttribute("AimHeight", if n > 0 then high / n else tall)
	m:SetAttribute("StageT", 0)
	m:SetAttribute("AnimAt", Workspace:GetServerTimeNow())
	m:SetAttribute("Anim", stage.clip)
	local from, length, t, began = cam.CFrame, book.frames / book.fps, 0, os.clock()
	local RunService = game:GetService("RunService")
	R.staging = true
	while t < length and alive() and m.Parent do
		t = math.min(length, t + RunService.RenderStepped:Wait() * R.speed)
		m:SetAttribute("StageT", clipAt(t))
		local along, up = PowerFlipbooks.travel(stage, t, dist, tall)
		local w = if dist > 0 then smooth(math.abs(along) / math.min(dist, long)) else 0
		base.CFrame = CFrame.new(home.Position + dir * along + Vector3.yAxis * up) * home.Rotation:Lerp(turned, w)
		for _, p in hidden do -- again every frame: nothing else can show them mid-film
			p.LocalTransparencyModifier = 1
		end
		local cf, on = shotAt(t)
		-- Cosmetic push before contact and release. Never change the battle or clip clocks.
		local accent = smooth(math.clamp((t - hitAt + 0.37) / 0.37, 0, 1))
			* smooth(math.clamp((hitAt + 0.47 - t) / 0.47, 0, 1))
		if PREVIEW then
			cf = cf * CFrame.new(0.014 * tall * accent, 0, -0.084 * tall * accent)
		end
		for _, p in ghosts do
			p.LocalTransparencyModifier = if on == "land" then FADE else 0
		end
		local s = 0
		for _, k in stage.shakes do
			local u = (t - k[1]) / k[2]
			s += if u >= 0 and u < 1 then k[3] * (1 - u) ^ 2 else 0
		end
		cf += (cf.RightVector * math.noise(t * 23, 0.5) + cf.UpVector * math.noise(t * 23, 7.5)) * 2 * s
		camHome(nil, from:Lerp(cf, smooth((os.clock() - began) / 0.3))) -- (from the battle's view, in its first moment)
	end
	R.staging = false
	base.CFrame = home
	for _, p in ghosts do
		p.LocalTransparencyModifier = 0
	end
	m:SetAttribute("StageT", nil)
	m:SetAttribute("Anim", was[1])
	m:SetAttribute("AnimAt", was[2])
	m:SetAttribute("AimAt", was[3])
	m:SetAttribute("AimHeight", was[4])
end

-- A fired card's flipbook (gp_cutscene: every card) with its name over it, loaded at GO or now, or its staged clip
-- (perform). A clear book plays pinned over the battle, its animal and its teammates hidden meanwhile: a side-on one
-- (`reach`) starts that far short of the foes it hits (`targets`), so its hit lands on them; another on its animal's
-- feet. A domain book fills the screen. Returns the event's length: the server lands the card's hits on the book's
-- impact frame and waits out the rest (it does not move the model while a book plays, so hiding it loses nothing).
local function film(
	unit: number,
	card: RumbleRules.Card,
	book: PowerFlipbooks.Book,
	targets: { { foe: number } },
	alive: () -> boolean
): number
	local m = if book.look == "clear" then modelOf(1, unit) else nil
	local hit = if m then m:FindFirstChild("Hit") :: BasePart? else nil
	local asset = if m then (m:GetAttribute("Asset") :: string?) or "" else ""
	local stage = if hit then stageOf(asset, book) else nil
	local loaded = R.books[unit]
	R.books[unit] = nil
	if loaded and (loaded.book ~= book or stage) then
		Flipbook.free(loaded)
		loaded = nil
	end
	local mine = if stage then nil else loaded or Flipbook.load(films, book)
	local token = mine or {}
	R.cut = token
	cutTitle.Text = `{string.upper(R.b.team[unit].name)} · {string.upper(book.title)} {STARS[card.stars]}`
	cutTitle.Position, cutTitle.Visible, bars[1].Visible, bars[2].Visible =
		UDim2.fromScale(0.5, 0.78), true, false, false
	-- the animal's parts and health bar, hidden here (and a teammate in front faded) and not in R.faded, which a
	-- light(nil) would show again mid-film
	local hidden: { BasePart } = {}
	local ghosts: { BasePart } = {}
	local muted: { BillboardGui } = {}
	local place: (() -> (number?, number?, number?, number?))? = nil
	local shotAt, middle = CFrame.identity, Vector3.zero
	if m and hit and mine then
		local tall = hit.Size.Y
		local feetAt = hit.Position - Vector3.new(0, tall / 2, 0)
		local sum, n = Vector3.zero, 0
		for _, t in targets do
			local foeModel = modelOf(2, t.foe)
			local foeHit = if foeModel then foeModel:FindFirstChild("Hit") :: BasePart? else nil
			if foeHit then
				sum, n = sum + foeHit.Position, n + 1
			end
		end
		if book.reach and n > 0 then -- in the foes' line, the hit's reach short of their middle, on its own ground
			local short = sum / n - (R.centre :: CFrame).XVector * (book.reach * tall)
			feetAt = Vector3.new(short.X, feetAt.Y, short.Z)
		end
		local headAt = feetAt + Vector3.new(0, tall, 0)
		shotAt, middle = filmShot(feetAt, tall, book.pin), feetAt + Vector3.new(0, tall / 2, 0)
		camHome(0.3, shotAt)
		place = function(): (number?, number?, number?, number?)
			for _, p in hidden do -- again every frame: nothing else can show it mid-film
				p.LocalTransparencyModifier = 1
			end
			for _, p in ghosts do
				p.LocalTransparencyModifier = FADE
			end
			local cam = Workspace.CurrentCamera
			-- (WorldToScreenPoint leaves the top bar out, as the HUD does: IgnoreGuiInset is off)
			local feet = cam:WorldToScreenPoint(feetAt)
			local head = cam:WorldToScreenPoint(headAt)
			if feet.Z < 0 or head.Z < 0 then
				return nil
			end
			local at, size = films.AbsolutePosition, films.AbsoluteSize
			local cx, cy, w, h =
				PowerFlipbooks.pin(feet.X - at.X, feet.Y - at.Y, math.abs(feet.Y - head.Y), size.X, size.Y, book.pin)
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
		if m and (place or stage) then
			hideTeam(m, hidden, muted)
		end
		if m and place then
			-- the film is the animal; the foes stay in the battle round it, faded only in front
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") then
					table.insert(hidden, p)
				elseif p:IsA("BillboardGui") and p.Enabled then
					p.Enabled = false
					table.insert(muted, p)
				end
			end
			local f = Workspace:FindFirstChild(R.folder)
			for _, o in if f then f:GetChildren() else {} do
				if o:GetAttribute("Side") ~= 1 and inFront(shotAt, middle, m, o) then
					for _, p in o:GetDescendants() do
						if p:IsA("BasePart") then
							table.insert(ghosts, p)
						end
					end
				end
			end
		end
		if stage and m and hit then
			perform(m, hit, book, stage, targets, alive, hidden, muted)
		elseif mine then
			Flipbook.play(mine, {
				speed = function()
					return R.speed
				end,
				alive = alive,
				place = place,
			})
		end
		for _, p in hidden do
			p.LocalTransparencyModifier = 0
		end
		for _, p in ghosts do
			p.LocalTransparencyModifier = 0
		end
		for _, g in muted do
			g.Enabled = true
		end
		if R.step ~= "watching" and R.aimed ~= "" then -- skipped into a plan: its close-up again
			R.aimed = ""
			point(R.cursor)
		end
		if R.cut == token then
			cutTitle.Visible = false
		end
		if mine then
			Flipbook.free(mine)
		end
		if (place or stage) and R.b and R.step == "watching" then
			camHome(0.4)
		end
	end)
	local at, after = PowerFlipbooks.timing(book)
	return at + after
end

-- What the plan holds so far: its moves' and cards' cost, what a sale gives back, the stamina left.
local function costs(): (number, number, number)
	local b, cost, sold = R.b, 0, 0
	for _, a in R.plan.acts do
		local u = b.team[a.unit]
		if u and a.kind == "move" and a.move then
			cost += RumbleRules.MOVES[u.role][a.move].cost
		elseif u and a.kind == "guard" and u.role == "titan" then
			cost += RumbleRules.ROAR_COST
		end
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

-- Who draws the Legion's hits under `plan` (RumbleRules.ready): a Bulwark Slam, else a Defence animal on Guard.
local function drawer(plan: any): number?
	local guard: number?, slam: number? = nil, nil
	for _, x in plan.acts do
		local u = R.b.team[x.unit]
		if u and x.kind == "guard" and u.role == "defense" then
			guard = x.unit
		elseif u and x.kind == "move" and x.move and RumbleRules.MOVES[u.role][x.move].taunt then
			slam = x.unit
		end
	end
	return slam or guard
end

-- What a foe does next: "Slash ×2 → Sun Lion".
local function intent(f: RumbleRules.Foe): string
	-- (a charger winding up hits nothing yet, so no Guard draws it: it names the animal it will rush)
	local t = R.b.team[if f.next.hits > 0 then drawer(R.plan) or f.target else f.target]
	return `{f.next.name}{if f.next.hits > 1 then " ×" .. f.next.hits else ""} → {if t then t.name else "?"}`
end

-- An enemy type's mark (decision 0177): its word in its colour.
local function tacticMark(id: string?): FoeTags.Line?
	local t = if id then RumbleRules.TACTICS[id] else nil
	return if t then { text = t.name, colour = Color3.fromRGB(table.unpack(t.rgb)) } else nil
end

-- A team animal's model for its portraits, and the coat it wears.
local function look(u: RumbleRules.Unit): (string, string?)
	return StationRules.assetOf(u.s, u.v), u.coat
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

-- Whether card `c` may go on act `a` (the shown animal's, or a stand-in before its first choice): ok, a short code
-- (fits' own, or "sold", "titan", "stamina") and the full words. A card on another animal may: choosing it moves it
-- here, so its cost and the card this act holds count as paid already.
local function playable(c: RumbleRules.Card, a: Act): (boolean, string, string)
	local u = R.b.team[a.unit]
	if R.plan.sell == c.id then
		return false, "sold", "sold this turn: unsell it to play it"
	end
	local why = RumbleRules.fits(u, a, c)
	if why == "suit" and u.role == "titan" then
		return false, "titan", "the Titan takes no card"
	elseif why == "suit" then
		local suit = SUIT[c.suit].name -- (an Attack, a Defence, a Utility)
		return false, "suit", `only {if string.find(suit, "^[AEIO]") then "an" else "a"} {suit} animal`
	elseif why then
		return false, why, WHY[why] or why
	end
	local _, _, left = costs()
	for _, x in R.plan.acts do
		local held = cardById(x.card)
		if held and (x.unit == a.unit or x.card == c.id) then
			left += RumbleRules.cost(held)
		end
	end
	if RumbleRules.cost(c) > left then
		return false, "stamina", WHY.stamina
	end
	return true, "", ""
end

-- A fresh plan on HOME with the first standing animal selected, or the UNLEASH screen before it. The fan's mark
-- stays, as RumbleMenu's raised card does while it is listed (both fall back by the same rule), so keys enter the fan
-- on it.
local function fresh(unleash: boolean?)
	R.plan, R.selling, R.pick, R.at, R.slide, R.tab = { acts = {} }, false, nil, "", 0, "home"
	R.marks = { fan = R.marks.fan }
	R.sure, leaveBtn.Text = false, "LEAVE"
	R.unit = 0
	for i, u in R.b.team do
		if u.hp > 0 then
			R.unit = i
			break
		end
	end
	R.step = if unleash then "unleash" else "plan"
	App.rumbleDraw()
end

-- The cursor onto option n: RumbleMenu's ring (the fan's focus, the plaque's page), and the camera on that foe or
-- ally, else on the animal the box shows, else home.
point = function(n: number)
	R.cursor = n
	local o = R.opts[n]
	ui.point(if o then o.id else nil, if o then o.gui else nil)
	if o then
		R.at = o.id
		if o.row then
			R.marks[o.row] = o.id
		end
	end
	if o and o.side then
		aim(o.side, o.slot)
	elseif R.step == "plan" and R.unit > 0 and R.tab == "home" then
		homeShot(R.unit)
	elseif R.step == "plan" and R.unit > 0 then
		aim(1, R.unit)
	else
		aim(nil)
	end
end

-- An option the keys can reach (RumbleMenu registers each, in its order). Hovering it points at it. A gui is hooked
-- once: RumbleMenu keeps its guis between draws, and the meter's RUMBLE!, UNLEASH and LATER outlive a draw.
local function opt(r: RumbleMenu.Reg)
	table.insert(R.opts, r)
	local gui = r.gui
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

-- A key while planning or on the won panel: a direction moves to the nearest option that way (RumbleMenu.near),
-- prev / next switch the animal (‹ ›), press chooses (an option that is off shakes, and its fn only says why), back
-- closes a picker or sell mode.
nav = function(k: string)
	local o = R.opts[R.cursor]
	if k == "left" or k == "right" or k == "up" or k == "down" then
		ui.settle() -- (near measures the final layout, never one mid-tween)
		local n = RumbleMenu.near(R.opts, R.cursor, k, R.marks)
		if n and n ~= R.cursor then
			Style.sound("hover")
			point(n)
		end
	elseif k == "prev" or k == "next" then
		if R.step == "plan" and menu.Visible then -- (the won panel's ids are "panel:*": E there does nothing)
			for _, r in R.opts do
				if r.id == k then
					task.spawn(r.fn)
					return
				end
			end
		end
	elseif k == "press" and S.teach and S.teach.quiet and os.clock() < S.teach.quiet then
		-- the lesson's words have just changed: a press meant for the card before is dropped (QA sweep, PLAY-2)
		return
	elseif k == "press" and S.teach and S.teach.ok then -- (the intro's lesson only tells: any press is its OK)
		task.spawn(S.teach.ok)
	elseif k == "press" and o then
		local kind = o.gui:GetAttribute("Kind")
		if kind == nil and o.row == "fan" then -- (a fan card's "Kind" is on its face, inside its holder)
			for _, g in o.gui:GetChildren() do
				kind = kind or g:GetAttribute("Kind")
			end
		end
		if kind == "off" or kind == "nightOff" then
			Style.sound("denied")
			if o.row ~= "fan" and not GuiService.ReducedMotionEnabled then -- (a shake would undo the fan's lay)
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

-- Back: LATER on the UNLEASH screen, else out of sell mode, else the picker closed (the act as it was before it
-- opened, the cursor on the tile that opened it), else a submenu back to HOME (the cursor on its side bar button),
-- else nothing. A sale goes only with UNSELL.
back = function(quiet: boolean?)
	-- (the won panel's keys come here too: it has no Back; nor does a lesson of the intro until it offers BACK)
	if not menu.Visible or (S.teach and not S.teach.may("home")) then
		return
	elseif R.step == "unleash" then
		R.step = "plan"
	elseif R.selling then
		R.selling, R.at = false, "sell"
	elseif R.pick then
		if string.match(R.at, "^foe:") or string.match(R.at, "^ally:") then -- (options' closePick, out of reach here)
			R.at = R.pick :: string
		end
		R.pick = nil
	elseif R.tab ~= "home" then
		R.at, R.tab = `tab:{R.tab}`, "home"
	else
		return
	end
	if not quiet then
		Style.sound("close")
	end
	App.rumbleDraw()
end

local runTurn, runDodges -- (set below)

-- The planning view, which RumbleMenu and RumblePlan draw: HOME (YOUR TEAM, the side bar of animal R.unit, ‹ ›, the
-- GO cluster) or a submenu (header and dots, its options or a picker, ‹ ›, BACK), and YOUR CHAIN with the meter's
-- forecast. Only an option's fn changes the plan (the view never makes an act), each ending in a redraw. Its helpers
-- live in here (the chunk's 200 locals). Returns the id the cursor starts on when R.at is not listed.
local function options(): string?
	local b = R.b
	-- the card ribbon's short words (the full ones need 3 lines on a ★ card); "suit" is "<SUIT> ONLY"
	local SHORT = {
		titan = "NO CARDS",
		needs_move = "NEEDS A MOVE",
		no_damage = "NEEDS A HIT",
		already_all = "HITS ALL",
		stamina = "NO STAMINA",
		sold = "SOLD",
	} :: { [string]: string }
	local function say(why: string)
		Style.toast(screen, why, nil, "bad")
	end
	local function cap(s: string): string -- "only a Defence animal": "Only a Defence animal"
		return (string.gsub(s, "^%l", string.upper))
	end
	local function complete(a: Act?): boolean
		return a ~= nil and (a.kind == "guard" or (a.move ~= nil and a.target ~= nil))
	end
	local function sorted(list: { Act }, x: Act) -- x into list in team order
		local k = 1
		while list[k] and list[k].unit < x.unit do
			k += 1
		end
		table.insert(list, k, x)
	end
	local function act(): Act -- the shown animal's act, made in team order at its first choice (fns only)
		local x = actOf(R.unit)
		if x == nil then
			x = { unit = R.unit, kind = "move" }
			sorted(R.plan.acts, x :: Act)
		end
		return x :: Act
	end
	local function left(k: number): number -- uses of item slot k that the other animals' acts leave
		local n = b.items[k].left
		for _, x in R.plan.acts do
			n -= if x.item == k and x.unit ~= R.unit then 1 else 0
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
	local function settle(a: Act) -- after a move or Guard changes: a card that no longer fits comes off
		local c = cardById(a.card)
		local why = if c then RumbleRules.fits(b.team[a.unit], a, c) else nil
		if why then
			a.card = nil
			say(`Card taken off: {WHY[why] or why}`)
		end
	end
	local function closePick() -- a tab or ‹ ›: the picker closes; the act is as it was before it opened
		if R.pick == nil then
			return
		end
		if string.match(R.at, "^foe:") or string.match(R.at, "^ally:") then -- onto the tile that opened it
			R.at = R.pick :: string
		end
		R.pick = nil
	end
	local function holder(id: number): Act? -- the act card `id` is on
		for _, x in R.plan.acts do
			if x.card == id then
				return x
			end
		end
		return nil
	end
	local stand = {} -- the standing animals: a dot each, and ‹ › go round them
	for i, x in b.team do
		if x.hp > 0 then
			table.insert(stand, i)
		end
	end
	-- A choice made. A move with its target, or Guard, finishes this animal: on to the next without a plan, and to
	-- GO once all have one (QA sweep, card 44). Else, and in a lesson, the cursor stays where it was.
	local function choose(at: string)
		R.at = at
		Style.sound("claim")
		local finished = at == "guard" or string.match(at, "^move:") ~= nil
		if not S.teach and finished and complete(actOf(R.unit)) then
			local from = table.find(stand, R.unit) or 1
			local nextUp: number? = nil
			for d = 1, #stand - 1 do
				local i = stand[(from - 1 + d) % #stand + 1]
				if not complete(actOf(i)) then
					nextUp = i
					break
				end
			end
			if nextUp then
				R.unit, R.tab, R.at = nextUp, "moves", ""
			else
				R.tab, R.at = "home", "go"
			end
		end
		App.rumbleDraw()
	end
	if not table.find(stand, R.unit) then
		R.unit = stand[1] or 0
	end
	local u = b.team[R.unit]
	if u == nil then -- (nobody standing: the battle is lost, its panel comes next)
		meter.forecast(nil)
		ui.draw(nil, opt)
		return nil
	end
	local a = actOf(R.unit) -- (nil until its first choice)
	local temp: Act = a or { unit = R.unit, kind = "move" } -- never inserted: for fits and playable
	local role = u.role
	local foes = {} -- the standing foes: a dead one is gone from the picker
	for j, f in b.foes do
		if f.hp > 0 then
			table.insert(foes, j)
		end
	end
	local pick = R.pick or ""
	local pickMove = tonumber(string.match(pick, "^move:(%d+)$"))
	local pickItem = tonumber(string.match(pick, "^item:(%d+)$"))
	local pickFoe = tonumber(string.match(R.at, "^foe:(%d+)$")) or foes[1]

	-- prov: the complete acts (the shown one as its picked move on the pointed foe while the foe picker is open), for
	-- YOUR CHAIN, the meter's forecast and the hand's lines. (Moving inside the picker does not redraw: BEST may be a
	-- KO out there; accepted.)
	local prov: RumbleRules.Plan = { acts = {}, sell = R.plan.sell, rumble = R.plan.rumble }
	for _, x in R.plan.acts do
		local y = table.clone(x)
		if y.unit == R.unit and pickMove then
			y.kind, y.move, y.target = "move", pickMove, pickFoe
		end
		local slot = b.items[y.item or 0]
		if slot and (slot.id == "pods" or slot.id == "feather") and y.ally == nil then
			y.item = nil
		end
		local c = cardById(y.card)
		if c and RumbleRules.fits(b.team[y.unit], y, c) then -- (the picked move would take it off)
			y.card = nil
		end
		if complete(y) then
			table.insert(prov.acts, y)
		end
	end
	if pickMove and a == nil then
		sorted(prov.acts, { unit = R.unit, kind = "move", move = pickMove, target = pickFoe })
	end

	-- YOUR CHAIN: a row a standing animal (RUMBLE!'s first while armed) with its attack, its presses and what it
	-- deals if every press is Perfect (RumbleRules.forecast); under them the QTE chain, every press of the turn in play
	-- order (RumbleRules.presses), and the meter's predicted gain in the colour of its next rank (never its name). A
	-- plan the rules refuse (no stamina) still lists its presses, with no score. The meter shows the gain as one ghost
	-- (not while RUMBLE! is armed: it pours the meter out first).
	local rr = RumbleRules.reach(b, prov)
	local fc = RumbleRules.forecast(b, prov)
	local provOf: { [number]: Act } = {}
	for _, x in prov.acts do
		provOf[x.unit] = x
	end
	local dealt, healed, kept = {}, {}, {} -- each animal's (0: RUMBLE!'s) damage and healing, a card that comes back
	for _, x in fc.rows do
		local i = if x.t == "rumble" then 0 else x.unit or -1
		dealt[i], healed[i] = (dealt[i] or 0) + x.damage, (healed[i] or 0) + x.heal
		kept[i] = kept[i] or (x.t == "card" and x.kept == true) or x.idle == true -- (idle: PLAY-11)
	end
	local cells: { RumbleMenu.Cell } = {}
	local kinds: { [number]: { string } } = {}
	local extras: { [number]: number? } = {}
	for _, seg in RumbleRules.presses(b, prov) do
		local who, r = b.team[seg.unit], rr.units[seg.unit]
		local power, n = seg.kind == "power", #seg.presses
		for k, q in seg.presses do
			table.insert(cells, {
				colour = if who then SUIT[who.role].colour else N.main,
				gold = power or k > n - (seg.extra or 0),
				faded = power and r ~= nil and r.wasted,
			})
			if not power then
				kinds[seg.unit] = kinds[seg.unit] or {}
				table.insert(kinds[seg.unit], q.kind)
			end
		end
		extras[seg.unit] = if power then extras[seg.unit] else seg.extra
	end
	-- the cards that fire, by stars: two or more of the same make a combo (RumbleRules.play; QA sweep, RUM-11)
	local firing = { 0, 0, 0 }
	for _, i in if b.locked then {} else stand do
		local c, r = cardById(provOf[i] and provOf[i].card), rr.units[i]
		if c and c.suit ~= "move" and r and not r.wasted and not kept[i] then
			firing[c.stars] += 1
		end
	end
	local rows: { RumbleMenu.ChainRow } = {}
	if prov.rumble then
		local _, power, joins = RumbleRules.charge(b.rumble)
		table.insert(rows, {
			n = 0,
			name = "RUMBLE!",
			colour = N.main,
			what = `×{power}` .. (if joins and RumbleRules.titan(b) then " + Titan" else ""),
			presses = kinds[0] or {},
			amount = dealt[0],
		})
	end
	for _, i in stand do
		local who, x = b.team[i], provOf[i]
		local line: RumbleMenu.ChainRow =
			{ n = i, name = who.name, colour = SUIT[who.role].colour, presses = kinds[i] or {}, extra = extras[i] }
		local c = if x then cardById(x.card) else nil
		if x and x.kind == "guard" then
			line.what = RumbleRules.GUARD[who.role]
			line.none = if who.role == "attack"
				then "ready to parry"
				elseif who.role == "utility" then "resting"
				elseif who.role == "titan" then "team hits harder"
				else "half damage"
		elseif x and x.move then
			local m = RumbleRules.MOVES[who.role][x.move]
			local mc = if c then RumbleRules.MOVE_CARDS[c.move or ""] else nil
			local f = b.foes[x.target or 0]
			line.what = m.name .. (if mc then ` + {mc.name}` else "")
			line.aim = if m.heal
				then "most hurt"
				elseif m.all or (c and c.move == "sweep") then "every foe"
				elseif f then `→ {f.name}`
				else nil
			if kept[i] and not m.heal and (dealt[i] or 0) <= 0 then -- its presses will score nothing (PLAY-11)
				line.aim = "no foe left"
			end
		end
		local r = rr.units[i]
		if c and c.suit ~= "move" and r then
			line.card = if not r.wasted then "fires" elseif kept[i] then "comes back" else "wasted"
			line.combo = line.card == "fires" and firing[c.stars] >= 2
		end
		local d, h = dealt[i] or 0, healed[i] or 0
		line.amount, line.heal = if d > 0 then d else h, d <= 0 and h > 0
		table.insert(rows, line)
	end
	local pressN, secs = RumbleMenu.time(rr)
	local setColour = RumbleMeter.COLOUR[(RumbleRules.rank(fc.gain))] -- the rank the set would earn
	local chain: RumbleMenu.Chain = {
		rows = rows,
		cells = cells,
		presses = pressN,
		seconds = secs,
		score = if #fc.rows > 0 then fc.gain else nil,
		colour = setColour,
		damage = fc.damage,
		heal = fc.heal,
	}
	meter.forecast(fc.gain)

	-- over each foe: what the plan takes off it, whether that fells it, and what it is about to do
	local sure = RumbleRules.forecast(b, prov, "good")
	local function taken(from: RumbleRules.Forecast, j: number): (number, boolean)
		local n, ko = 0, false
		for _, x in from.rows do
			for _, h in x.hits do
				if h.foe == j then
					n, ko = n + h.dmg, ko or h.ko == true
				end
			end
		end
		return n, ko
	end
	local fallen: { [number]: boolean } = {}
	for j in b.foes do
		local _, ko = taken(sure, j)
		fallen[j] = ko or nil
	end
	local threat, aimed = RumbleRules.coming(b, prov, fallen)
	local tags: { FoeTags.Tag } = {}
	for j, f in b.foes do
		local model = if f.hp > 0 then modelOf(2, j) else nil
		if model then
			local damage, ko = taken(fc, j)
			local _, koGood = taken(sure, j)
			local who = b.team[aimed[j] or 0]
			local move = `{f.next.name}{if f.next.hits > 1 then " ×" .. f.next.hits else ""}`
			table.insert(tags, {
				name = f.name,
				mark = tacticMark(f.tactic),
				model = model,
				hp = f.hp,
				maxHp = f.maxHp,
				damage = damage,
				ko = if koGood then "sure" elseif ko then "perfect" else nil,
				-- (a phone's has room for whom, or for what it does instead of hitting)
				next = if who == nil
					then nil
					elseif not R.phone then `{move} → {who.name}`
					elseif f.next.hits > 0 then `→ {who.name}`
					else f.next.name,
			})
		end
	end
	-- the battle's key (decision 0177): the shown animal's trait, then each enemy type standing, in plain words
	local lines: { FoeTags.Line } = {}
	local trait = if u.trait then RumbleRules.TRAITS[u.trait] else nil
	if trait then
		table.insert(lines, { text = `{u.name} · {trait.name}: {trait.about}`, colour = C.sand })
	end
	local told: { [string]: boolean } = {}
	-- (on a phone an open move list reaches up to the key: the types wait, their names are on the targets)
	for _, j in if R.phone and R.tab ~= "home" then {} else foes do
		local id = b.foes[j].tactic
		local m = tacticMark(id)
		if id and m and not told[id] then
			told[id] = true
			table.insert(lines, { text = `{m.text}: {RumbleRules.TACTICS[id].about}`, colour = m.colour })
		end
	end
	while R.phone and #lines > 2 do -- (two rows clear LEAVE: the animal's trait gives way to the enemy types)
		table.remove(lines, 1)
	end
	FoeTags.show(tags, R.phone, layer, pickMove ~= nil, lines)

	-- the cards: what can be sold, and when the cards tab is off
	local free = {} -- cards on no act and not sold: the ones that can be sold
	for _, c in b.hand do
		if holder(c.id) == nil and c.id ~= R.plan.sell then
			table.insert(free, c)
		end
	end
	local sellOff = if b.locked
		then "Selling opens after the first boss"
		elseif #free == 0 then "No card to sell"
		elseif b.sold then "One sale a turn"
		else nil
	-- the cards tab of animal i is off with an empty hand, and for the Titan unless it stands alone and a card can be
	-- sold or unsold (the one sale a turn stays reachable)
	local function cardsOff(i: number): string?
		if #b.hand == 0 then
			return "No cards in your hand"
		elseif b.team[i].role == "titan" and not (#stand == 1 and (R.plan.sell ~= nil or sellOff == nil)) then
			return "The Titan takes no card"
		end
		return nil
	end
	if R.tab == "cards" and cardsOff(R.unit) then
		R.tab, R.selling = "moves", false
	end
	local winded = u.tired == true -- (a Titan that roared last turn)
	if R.tab == "guard" and winded then
		R.tab = "moves"
	end

	-- the side panel: ATTACK, ITEMS, GUARD and CARDS open their submenu in the box (the open one gold)
	local function opener(key: string, off: string?): () -> ()
		return function()
			if off then
				say(off)
				return
			end
			closePick()
			R.selling, R.tab, R.at = false, key, `tab:{key}`
			App.rumbleDraw()
		end
	end
	local guarding = a ~= nil and a.kind == "guard"
	local cardsWhy = cardsOff(R.unit)
	local tabs: { RumbleMenu.Tab } = {
		{
			key = "moves",
			text = "ATTACK",
			icon = "moves",
			open = R.tab == "moves",
			done = a ~= nil and a.kind == "move" and complete(a),
			fn = opener("moves"),
		},
		{
			key = "items",
			text = "ITEMS",
			icon = "items",
			open = R.tab == "items",
			done = a ~= nil and a.item ~= nil,
			fn = opener("items"),
		},
		{
			key = "guard",
			text = string.upper(RumbleRules.GUARD[u.role]),
			icon = if u.role == "titan" then "horn" else "shield",
			sub = if winded then "next turn" else nil,
			open = R.tab == "guard",
			done = guarding,
			off = winded,
			fn = opener("guard", if winded then "Out of breath: it can Roar again next turn" else nil),
		},
		{
			key = "cards",
			text = "CARDS",
			icon = "cards",
			sub = if cardsWhy then "no cards" else nil,
			open = R.tab == "cards",
			done = a ~= nil and a.card ~= nil,
			off = cardsWhy ~= nil,
			fn = opener("cards", cardsWhy),
		},
	}
	-- (decision 0167 E: items open with region 1's boss; a battle with none, the daily bounty's, has no ITEMS either)
	if b.locked or #b.items == 0 then
		table.remove(tabs, 2)
	end

	-- YOUR TEAM: a card an animal in team order (a fallen one "DOWN", no option); a tap selects it
	local team: { RumbleMenu.Option } = {}
	for i, x in b.team do
		local y = actOf(i)
		local plan: string?, to: string? = nil, nil
		if y and y.kind == "guard" then
			plan = RumbleRules.GUARD[x.role]
			to = if x.role == "attack"
				then "hits back"
				elseif x.role == "defense" then "draws the hits"
				elseif x.role == "titan" then `team +{math.floor((RumbleRules.ROAR_HIT - 1) * 100 + 0.5)}%`
				else `+{b.guardBack} stamina`
		elseif y and complete(y) then
			local m = RumbleRules.MOVES[x.role][y.move :: number]
			local f = b.foes[y.target or 0]
			plan, to =
				m.name, if m.heal then "most hurt" elseif m.all then "every foe" elseif f then `→ {f.name}` else nil
		end
		local slot = if y then b.items[y.item or 0] else nil
		local asset, coat = look(x)
		table.insert(team, {
			id = `team:{i}`,
			kind = "team",
			text = x.name,
			art = asset,
			coat = coat,
			hp = { x.hp, x.maxHp },
			threat = threat[i],
			plan = plan,
			aim = to,
			item = if slot then slot.id else nil,
			carded = y ~= nil and y.card ~= nil,
			off = if x.hp <= 0 then "DOWN" else nil,
			chosen = i == R.unit,
			fn = function()
				R.unit, R.at = i, `team:{i}`
				Style.sound("hover")
				App.rumbleDraw()
			end,
		})
	end

	local content = if pickMove then "foe" elseif pickItem then "ally" elseif R.selling then "sell" else R.tab
	local list: { RumbleMenu.Option } = {}
	local side: { RumbleMenu.Option }? = nil
	local title: string? = nil
	local start: string? = nil
	local hint: string? = nil
	if content == "moves" then -- the block of four
		local c = cardById(temp.card)
		local cm = if c then c.move else nil
		local mc = if cm then RumbleRules.MOVE_CARDS[cm] else nil
		-- what this animal's move may cost: the stamina left, with what it holds now given back
		local purse = select(3, costs())
		local had = if a and a.kind == "move" and a.move then RumbleRules.MOVES[role][a.move].cost else 0
		for k, m in RumbleRules.MOVES[role] do
			local short = m.cost > purse + had
			-- a move card rides on every tile it fits (choosing that tile keeps it), on none it does not
			local fit = c ~= nil
				and mc ~= nil
				and RumbleRules.fits(u, { unit = R.unit, kind = "move", move = k }, c) == nil
			local hits = if m.heal then "heal" elseif m.all or (fit and cm == "sweep") then "all" else "one"
			local raw = RumbleRules.moveDamage(u, m.weight)
			local chosen = a ~= nil and a.kind == "move" and a.move == k
			local foe = if chosen and a then b.foes[a.target or 0] else nil
			table.insert(list, {
				id = `move:{k}`,
				kind = "move",
				text = m.name,
				colour = SUIT[role].colour,
				boxes = m.weight,
				extra = if fit and mc then mc.extra else 0,
				press = RumbleRules.PRESS[role],
				hits = hits,
				pill = if not chosen
					then (if hits == "heal" then "HEALS" elseif hits == "all" then "EVERY FOE" else "ONE FOE")
					elseif hits == "heal" then "→ MOST HURT"
					elseif hits == "all" then "→ EVERY FOE"
					else "→ " .. string.upper(if foe then foe.name else "?"),
				stat = (if hits == "heal"
					then `+{math.floor(RumbleRules.MEND_SHARE * 100 + 0.5)}% hp`
					elseif hits == "all" then `{math.floor(raw * RumbleRules.ALL_SHARE)} each`
					else `{math.floor(raw)} dmg`) .. (if fit and cm == "double" then " ×2" else ""),
				chosen = chosen,
				cost = m.cost,
				note = if m.finish
					then "+50% on hurt foes"
					elseif m.exposed then "You take +50%"
					elseif m.brace then "You take -25%"
					elseif m.taunt then "Hits come to you"
					elseif m.hex then "Foe takes +25%"
					elseif m.refund then "No miss: +1 stamina"
					else nil,
				off = if short then "NOT ENOUGH STAMINA" else nil,
				stam = if not chosen and not short and m.cost ~= had then had - m.cost else nil,
				fn = function()
					if short then
						say(cap(WHY.stamina))
						return
					end
					if m.all or m.heal or #foes <= 1 then
						local x = act()
						x.kind, x.move, x.target = "move", k, foes[1] -- (the rules want a standing foe even for all)
						settle(x)
						choose(`move:{k}`)
						return
					end
					-- one foe: the picker opens on its foe, else the one last pointed at, else the first; the act waits
					local mine = actOf(R.unit)
					local t = tonumber(string.match(R.marks.foes or "", "^foe:(%d+)$"))
					if not (t and table.find(foes, t)) then
						t = foes[1]
					end
					if mine and mine.kind == "move" and mine.move == k and table.find(foes, mine.target or 0) then
						t = mine.target
					end
					R.pick, R.at = `move:{k}`, `foe:{t}`
					App.rumbleDraw()
				end,
			})
		end
		start = if a and a.kind == "move" and a.move then `move:{a.move}` else "move:1"
	elseif content == "items" then
		for k, slot in b.items do
			local n = left(k)
			local it = RumbleRules.ITEMS[slot.id]
			local who = if slot.id == "feather" or slot.id == "pods" then allies(slot.id) else nil
			local off = if n <= 0 and slot.left > 0
				then "Planned on another animal"
				elseif n <= 0 then "Used this level"
				elseif who and #who == 0 then "No one is down"
				else nil
			local chosen = a ~= nil and a.item == k
			local ally = if chosen and a then b.team[a.ally or 0] else nil
			table.insert(list, {
				id = `item:{k}`,
				kind = "item",
				text = it.name,
				sub = it.about,
				tag = `×{n} left`,
				pill = if ally then "→ " .. string.upper(ally.name) else nil,
				icon = slot.id,
				off = off,
				chosen = chosen,
				fn = function()
					if off then
						say(off)
						return
					end
					if who and #who > 1 then -- the ally picker; the act waits
						local mine = actOf(R.unit)
						R.pick = `item:{k}`
						R.at = `ally:{if mine and mine.item == k and mine.ally then mine.ally else who[1]}`
						App.rumbleDraw()
						return
					end
					local x = act()
					x.item, x.ally = k, if who then who[1] else nil
					choose(`item:{k}`)
				end,
			})
			if chosen then
				start = `item:{k}`
			end
		end
		table.insert(list, {
			id = "noitem",
			kind = "noitem",
			text = "No item",
			sub = "Keep them for a later turn (one use each a level)",
			fn = function()
				local mine = actOf(R.unit)
				if mine then
					mine.item, mine.ally = nil, nil
				end
				choose("noitem")
			end,
		})
		start = start or "noitem" -- (a careless Enter must not spend an item)
	elseif content == "guard" then -- one tile: Guard in place of the attack; chosen again, the animal attacks again
		-- what the order does for this animal's class (decision 0186)
		local rests = u.role == "utility"
		local harder = math.floor((RumbleRules.ROAR_HIT - 1) * 100 + 0.5)
		local softer = math.floor(RumbleRules.ROAR_CUT.perfect * 100 + 0.5)
		local half = math.floor((1 - RumbleRules.GUARD_CUT) * 100 + 0.5)
		-- a Roar is paid for (decision 0188): with what the animal's attack holds now given back
		local roars = u.role == "titan"
		local had = if a and a.kind == "move" and a.move then RumbleRules.MOVES[u.role][a.move].cost else 0
		local short = roars and not guarding and select(3, costs()) + had < RumbleRules.ROAR_COST
		local what = {
			attack = "Press its hit well and strike back",
			defense = `Takes {half}% less, and draws the hits`,
			utility = "Gets its breath back",
			titan = `Team hits {harder}% harder, takes up to {softer}% less`,
		}
		local about = {
			attack = "Great or Perfect: no damage, and a full hit back. Choose it again to attack.",
			defense = "A Perfect block hits back twice as hard. Choose it again to attack.",
			utility = "No protection while it rests. Choose it again to attack.",
			titan = "Mash it. It still Stomps one foe. Not twice running. Choose it again to attack.",
		}
		table.insert(list, {
			id = "guard",
			kind = "guard",
			word = string.upper(RumbleRules.GUARD[u.role]),
			icon = if u.role == "titan" then "horn" else nil,
			text = (what :: any)[u.role],
			tag = if rests then `+{b.guardBack}` elseif roars then `−{RumbleRules.ROAR_COST}` else nil,
			sub = (about :: any)[u.role],
			chosen = guarding,
			off = if short then "NOT ENOUGH STAMINA" else nil,
			stam = if guarding or short
				then nil
				elseif rests then b.guardBack
				elseif roars then had - RumbleRules.ROAR_COST
				else nil,
			fn = function()
				if short then
					say(cap(WHY.stamina))
					return
				end
				local x = act()
				if x.kind == "guard" then
					x.kind = "move"
				else
					x.kind, x.move, x.target = "guard", nil, nil
					settle(x)
				end
				choose("guard")
			end,
		})
		start = "guard"
		-- what the Legion aims at this animal next, said where Guard is decided (QA sweep, RUM-8; a desk's header)
		local coming, every = {}, 0
		for _, j in foes do
			local f = b.foes[j]
			every += f.next.hits
			if f.next.hits > 0 and (drawer(R.plan) or f.target) == R.unit then
				table.insert(coming, f.next.name .. (if f.next.hits > 1 then ` ×{f.next.hits}` else ""))
			end
		end
		hint = if role == "titan"
			then "Covers the whole team"
			elseif
				role == "defense" and every > 0
			then `It draws all {every} hits` -- (short: the hint takes its width off the title)
			elseif #coming == 0 then "Nothing aimed at it"
			elseif #coming <= 2 then `Next on it: {table.concat(coming, ", ")}`
			else `Next on it: {#coming} foes' hits`
	elseif content == "foe" then
		local k = pickMove :: number
		title = string.upper(`{RumbleRules.MOVES[role][k].name} → pick a foe`)
		-- what the move takes off foe j if every press is Perfect (the forecast with the shown act on j)
		-- and what the acts before it take off j first (QA sweep, PLAY-13)
		local function hitOn(j: number): (number, number)
			local acts = {}
			for _, x in prov.acts do
				local y = table.clone(x)
				y.target = if y.unit == R.unit then j else y.target
				table.insert(acts, y)
			end
			local n, before, mine = 0, 0, false
			for _, x in RumbleRules.forecast(b, { acts = acts, sell = prov.sell, rumble = prov.rumble }).rows do
				if x.unit == R.unit and x.t == "move" then
					n, mine = n + x.damage, true
				elseif not mine then
					for _, h in x.hits do
						before += if h.foe == j then h.dmg else 0
					end
				end
			end
			return math.floor(n + 0.5), math.floor(before + 0.5)
		end
		for _, j in foes do
			local f = b.foes[j]
			local dmg, before = hitOn(j)
			table.insert(list, {
				dmg = dmg,
				before = before,
				id = `foe:{j}`,
				kind = "foe",
				text = f.name,
				side = 2,
				slot = j,
				hp = { f.hp, f.maxHp },
				sub = `Next: {intent(f)}`,
				tag = if f.card and f.next.name == f.card.name then "CARD" else nil,
				rank = if f.boss
					then "BOSS"
					elseif f.tactic then RumbleRules.TACTICS[f.tactic].name
					elseif f.elite then "ELITE"
					else nil,
				fn = function()
					local x = act()
					x.kind, x.move, x.target = "move", k, j
					settle(x) -- (only now can a card come off)
					R.pick = nil
					choose(`move:{k}`)
				end,
			})
		end
		start = R.at
	elseif content == "ally" then
		local k = pickItem :: number
		local slot = b.items[k]
		local name = RumbleRules.ITEMS[slot.id].name
		title = string.upper(`{name} → who gets {if string.sub(name, -1) == "s" then "them" else "it"}?`)
		for _, i in allies(slot.id) do
			local x = b.team[i]
			local asset, coat = look(x)
			table.insert(list, {
				id = `ally:{i}`,
				kind = "ally",
				text = x.name,
				side = 1,
				slot = i,
				art = asset,
				coat = coat,
				hp = { x.hp, x.maxHp },
				dmg = if slot.id == "feather" -- (the heal, as the rules give it)
					then math.ceil(x.maxHp / 2)
					else math.min(x.maxHp - x.hp, math.ceil(x.maxHp * RumbleRules.HEAL_PODS)),
				sub = if slot.id == "feather"
					then "Fallen: a Revive Feather lifts it to half"
					else `Heals {math.floor(RumbleRules.HEAL_PODS * 100 + 0.5)}%`,
				fn = function()
					local y = act()
					y.item, y.ally = k, i
					R.pick = nil
					choose(`item:{k}`)
				end,
			})
		end
		start = R.at
	else -- "cards" or "sell": the fan, then the small options on its right
		local selling = content == "sell"
		local all = true -- every standing animal complete in R.plan (a stand-in Guard below is not a plan)
		for _, i in stand do
			all = all and complete(actOf(i))
		end
		-- card c's row in reach with c on the shown act (taken off any other); a shown act not complete in prov
		-- stands in as Guard (keeping its item: a War Horn lowers the need)
		-- And how many cards of c's stars then fire, c among them: two or more make a combo (QA sweep, RUM-11).
		local function reachWith(c: RumbleRules.Card): (RumbleRules.ReachRow, number)
			local acts: { Act } = {}
			local mine: Act? = nil
			for _, x in prov.acts do
				local y = table.clone(x)
				y.card = if y.card == c.id then nil else y.card
				mine = if y.unit == R.unit then y else mine
				table.insert(acts, y)
			end
			local m: Act = mine or { unit = R.unit, kind = "guard", item = temp.item }
			if mine == nil then
				sorted(acts, m)
			end
			m.card = c.id
			local units = RumbleRules.reach(b, { acts = acts, sell = prov.sell, rumble = prov.rumble }).units
			local same = 0
			for _, y in if b.locked then {} else acts do
				local o, r = cardById(y.card), units[y.unit]
				same += if o and o.suit ~= "move" and o.stars == c.stars and r and not r.wasted then 1 else 0
			end
			return units[R.unit], same
		end
		local first, firstOk, chosenId = nil :: string?, nil :: string?, nil :: string?
		for _, c in b.hand do
			local id = `card:{c.id}`
			local asset, filmTitle = art(c)
			local h = holder(c.id)
			local o: RumbleMenu.Option
			if selling then
				local hn = if h then b.team[h.unit].name else ""
				o = {
					id = id,
					kind = "card",
					text = cardText(c),
					card = c,
					art = asset,
					title = filmTitle,
					sell = RumbleRules.SELL[c.stars],
					stam = if h then nil else RumbleRules.SELL[c.stars],
					off = if h then `ON {string.upper(hn)}` else nil,
					line = if h then `On the {hn}: take it off to sell it` else nil,
					fn = function()
						if h then
							say(`On the {hn}: take it off to sell it`)
							return
						end
						R.plan.sell, R.selling = c.id, false
						choose("sell")
					end,
				}
				firstOk = firstOk or (if h then nil else id)
			else
				local ok, code, words = playable(c, temp)
				local short = if ok
					then nil
					elseif code == "suit" then `{string.upper(SUIT[c.suit].name)} ONLY`
					else SHORT[code] or string.upper(words)
				local warn, line = nil, nil
				if short then
					line = if R.phone then cap(string.lower(short)) .. "." else cap(words) .. "."
				elseif c.suit == "move" then
					local mc = RumbleRules.MOVE_CARDS[c.move or ""]
					local n = if mc then mc.extra else 0
					local more = `+{n} press{if n == 1 then "" else "es"}`
					line = if R.phone
						then more .. "."
						else `{more} on {u.name}'s move.` .. (if mc then ` {mc.about}.` else "")
				else -- a power card: does the all-Perfect chain reach its need when it comes up?
					local r, same = reachWith(c)
					local need, most = r.need or 0, r.most or 0
					-- whom it hits, first (QA sweep, RUM-20; a desk's line: a phone's has room for the chain only)
					local hits = ({ "Hits one foe.", "One foe, the rest at half.", "Hits every foe." })[c.stars]
					if r.wasted and all then
						warn = if R.phone then "WASTED" else `NEEDS {need}: WASTED`
						line = if R.phone then `Chain {most}/{need}: wasted.` else `{hits} Chain {most}/{need}: wasted.`
					elseif r.wasted then
						warn = if R.phone then `{most}/{need}` else `CHAIN {most}/{need}`
						line = if R.phone then `{most}/{need} so far.` else `{hits} Chain {most}/{need} so far.`
					elseif same >= 2 then -- a combo is lined up (RUM-11): with three, a standing Titan joins
						local titan = same >= 3 and RumbleRules.titan(b) ~= nil and not R.phone
						warn = `COMBO ×{same}` .. (if titan then " + TITAN" else "")
						line = if R.phone then `Fires at {need}: it fires.` else `{hits} COMBO: plus a hit on all foes.`
					else
						line = if R.phone then `Fires at {need}: it fires.` else `{hits} Chain {most}/{need}: it fires.`
					end
				end
				local chosen = a ~= nil and a.card == c.id
				-- what choosing it does to the stamina: its cost (paid already if on another animal), and back the
				-- card it replaces on this animal
				local held = if a then cardById(a.card) else nil
				local delta = (if held then RumbleRules.cost(held) else 0) - (if h then 0 else RumbleRules.cost(c))
				o = {
					stam = if ok and not chosen and delta ~= 0 then delta else nil,
					id = id,
					kind = "card",
					text = cardText(c),
					card = c,
					art = asset,
					title = filmTitle,
					off = short,
					warn = warn,
					on = if h and h.unit ~= R.unit then `ON {string.upper(b.team[h.unit].name)}` else nil,
					line = line,
					chosen = chosen,
					fn = function()
						if not ok then
							say(cap(words))
							return
						end
						local was = holder(c.id) -- (on another animal: it moves here)
						if was then
							was.card = nil
						end
						act().card = c.id
						choose(id)
					end,
				}
				chosenId = if chosen then id else chosenId
				firstOk = firstOk or (if ok then id else nil)
			end
			first = first or id
			table.insert(list, o)
		end
		-- entering the fan lands on the card already raised (RumbleMenu's focus falls back by the same rule)
		local listed = false
		for _, o in list do
			listed = listed or o.id == R.marks.fan
		end
		if not listed and first then
			R.marks.fan = chosenId or firstOk or first
		end
		if selling then
			side = {
				{
					id = "back",
					kind = "small",
					text = "BACK",
					sub = if R.phone then nil else "leave sell mode",
					fn = function()
						R.selling, R.at = false, "sell"
						App.rumbleDraw()
					end,
				},
			}
			start = R.marks.fan or firstOk
		else
			local sold = cardById(R.plan.sell)
			side = {
				{
					id = "nocard",
					kind = "small",
					text = "NO CARD",
					sub = if R.phone then nil else "this animal",
					icon = "nocard",
					stam = if a and cardById(a.card)
						then RumbleRules.cost(cardById(a.card) :: RumbleRules.Card)
						else nil,
					fn = function()
						local mine = actOf(R.unit)
						if mine then
							mine.card = nil
						end
						choose("nocard")
					end,
				},
				if sold
					then {
						id = "sell",
						kind = "small",
						text = "UNSELL",
						sub = if R.phone then nil else `−{RumbleRules.SELL[sold.stars]}`,
						icon = "sell",
						stam = -RumbleRules.SELL[sold.stars],
						fn = function()
							R.plan.sell = nil
							choose("sell")
						end,
					}
					elseif b.locked then nil -- (no sale before the first boss: not offered at all)
					else {
						id = "sell",
						kind = "small",
						text = "SELL A CARD",
						sub = if R.phone then nil else "one a turn · +1 to +3",
						icon = "sell",
						off = sellOff,
						fn = function()
							if sellOff then -- (b.sold is a guard: begin() clears it every turn)
								say(sellOff)
								return
							end
							R.selling = true
							local mark = R.marks.fan
							local onFree = false
							for _, c in free do
								onFree = onFree or mark == `card:{c.id}`
							end
							R.at = if onFree and mark then mark else `card:{free[1].id}`
							App.rumbleDraw()
						end,
					},
			}
			start = chosenId or firstOk or "nocard"
		end
	end

	-- GO: once every standing animal has a move with its foe, or Guard
	local leftN = 0
	for _, i in stand do
		leftN += if complete(actOf(i)) then 0 else 1
	end
	local ready = leftN == 0
	local why: string? = nil
	if ready then
		local _, w = RumbleRules.check(b, R.plan)
		why = if w then WHY[w] or w else nil
	end
	-- ‹ ›: the animal before or after, wrapping; HOME or the open submenu and the cursor stay (the same tile is there)
	local function switch(d: number): () -> ()
		return function()
			closePick()
			R.selling = false
			R.unit = stand[((table.find(stand, R.unit) or 1) - 1 + d) % #stand + 1]
			if R.tab == "cards" and cardsOff(R.unit) then
				R.tab = "moves"
			end
			Style.sound("hover")
			App.rumbleDraw()
		end
	end
	if content == "home" then
		start = if ready then "go" else "tab:moves"
	end
	local word = ({
		moves = "ATTACK",
		items = "ITEMS",
		guard = string.upper(RumbleRules.GUARD[u.role]),
		cards = "CARDS",
	})[R.tab]
	local spent, _, stamLeft = costs()
	local v: RumbleMenu.MenuView = {
		name = u.name,
		head = string.upper(u.name) .. (if word then ` · {word}` else ""),
		hint = hint,
		content = content,
		tabs = tabs,
		team = team,
		stam = { left = math.clamp(stamLeft, 0, b.cap), cap = b.cap, spent = spent },
		title = title,
		options = list,
		side = side,
		prev = if #stand > 1 then switch(-1) else nil,
		next = if #stand > 1 then switch(1) else nil,
		home = function() -- BACK (DONE): the cursor on GO once it is ready, else on the submenu's side panel button
			closePick()
			R.selling = false
			R.at, R.tab = if ready then "go" else `tab:{R.tab}`, "home"
			Style.sound("close")
			App.rumbleDraw()
		end,
		done = ready,
		go = {
			ready = ready,
			left = leftN,
			why = why,
			fn = function()
				if not ready then
					say(`Plan every animal: {leftN} left`)
					return
				end
				local ok, now = RumbleRules.check(R.b, R.plan)
				if ok == nil then
					say(WHY[now or ""] or now or "")
					return
				end
				R.step = "pressing"
				App.rumbleDraw()
				task.spawn(runTurn)
			end,
		},
		chain = chain,
	}
	if S.teach then -- the intro's lesson leaves one control on, and the cursor on it
		S.teach.plan(v, R)
	end
	ui.draw(v, opt)
	return start
end

-- Everything the battle shows, from the battle and the plan.
App.rumbleDraw = function()
	local b = R.b
	if b == nil then
		return
	end
	local s = R.step
	local planning = s == "plan" or s == "unleash"
	if s ~= "plan" then
		FoeTags.hide()
	end
	local land = if b.campaign and S.lands then S.lands[b.stage] else nil
	App.dress(if land then land[2] else nil, true)
	board.stage({
		land = if land then land[1] else nil,
		level = b.level,
		levels = RumbleRules.LEVELS,
		wave = b.wave,
		waves = #b.waves,
		turn = b.turn,
		timed = not b.scripted,
		title = if b.scripted
			then (if S.teach then S.teach.title else "The Professor's team")
			elseif b.bounty then `{RumbleRules.TWISTS[b.bounty.twist].name} · Wave {b.wave}/{#b.waves}` -- (0174)
			elseif b.tower then `Floor {RumbleRules.number(b.stage, b.level)} · Wave {b.wave}/{#b.waves}` -- (0179)
			else nil,
	})
	if s ~= "watching" then -- (while a turn plays out, R.b is the battle before it: narrate moves the gauge)
		-- a new set starts from nothing: the last one's points stay up only through its dodges and a won panel
		meter.set(if planning or s == "pressing" then 0 else b.set, true)
		meter.charge(b.rumble, b.points, true)
	end
	meter.lift(Style.touch() and (s == "pressing" or s == "dodging"))
	meter.button.Visible = planning and b.rumble >= RumbleRules.FULL
	meter.armed(R.plan.rumble == true, RumbleRules.titan(b) ~= nil)
	if s ~= "unleash" then
		local o = R.opts[R.cursor]
		if o and (o.id == "unleash" or o.id == "later") then
			ui.point(nil, nil) -- (the screen goes with its buttons, and the one cursor ring would go with them)
		end
		meter.unleash(false)
	end
	leaveBtn.Visible = s ~= "pressing" and s ~= "dodging" and not b.scripted -- (the intro's way out is its Skip)

	if planning then
		board.plan(nil) -- no press strip while planning: YOUR TEAM and YOUR CHAIN say it
	else -- the press strip: whose presses are up, or who is hit
		local rows: { RumblePlan.PlanRow } = {}
		for i, u in b.team do
			local asset, coat = look(u)
			table.insert(rows, {
				slot = i,
				name = u.name,
				asset = asset,
				coat = coat,
				hp = u.hp,
				maxHp = u.maxHp,
				state = if u.hp <= 0 then "fallen" else "planned",
				active = R.active == i and s ~= "dodging",
				hitBy = R.active == i and s == "dodging",
			})
		end
		board.plan(rows)
	end

	menu.Visible = planning
	feed.Visible = s == "watching"
	if s ~= "watching" then -- so the next play-out never opens on the last one's words (QA sweep, PLAY-14)
		feedText.Text = ""
	end
	qte.root.Visible = s == "pressing" or s == "dodging"
	if not qte.root.Visible then -- or the next phase opens on the last one's ring and words
		qte.clear()
	end
	if s ~= "over" and ui.over.Visible then
		ui.panel(nil, opt)
	end
	if planning then
		R.opts = {}
		local start: string? = nil
		if s == "unleash" then
			-- the meter's ZZZ screen holds the two choices; the camera is on the Titan that would join
			meter.forecast(nil)
			ui.draw(nil, opt)
			local function later()
				R.step = "plan"
				App.rumbleDraw()
			end
			local function unleash()
				R.plan.rumble = true
				later()
			end
			local titan = RumbleRules.titan(b)
			local goBtn, laterBtn = meter.unleash(true, unleash, later)
			if goBtn then
				opt({ id = "unleash", gui = goBtn, fn = unleash, side = if titan then 1 else nil, slot = titan })
			end
			if laterBtn then
				opt({ id = "later", gui = laterBtn, fn = later })
			end
		else
			start = options()
			if meter.button.Visible then
				opt({ id = "rumble", gui = meter.button, fn = toggleRumble })
			end
			R.slide = 0
		end
		-- the cursor: on R.at while it is listed (nothing jumps), else on the content's start, else the first
		local at, from = nil, nil
		for n, o in R.opts do
			at = if o.id == R.at then n else at
			from = if o.id == start then n else from
		end
		point(at or from or 1)
	else
		meter.forecast(nil)
	end
end

-- The press runner ---------------------------------------------------------------------------------------
-- The server judges every press (decision 0168, batch 3). GO sends the plan; then each ring's opening and each key
-- goes to the server as it happens on the Press event, with its time on the clock the two share; `rumble_done`
-- closes the phase. The same rules (RumbleRules.judging) run here on the same times, so a grade shows at once; the
-- server's own comes back in the "rumble" message's `judged` and is shown when it differs (`agree`).

local function clock(): number
	return Workspace:GetServerTimeNow()
end

local function take(): (string?, number?)
	local e = table.remove(R.queue, 1)
	if e then
		return e.k, e.t
	end
	return nil, nil
end

-- A press phase begins here: this client's own judging of `rings`.
local function begin(rings: { RumbleRules.Ring })
	R.J = RumbleRules.judging(rings, clock(), R.b.scripted ~= nil)
	R.sent, R.said = 0, {}
end

-- One message of the press channel: ring `n` opened ("open"), a key went down in it, or it ran out ("end").
local function tell(n: number, what: string, at: number)
	R.sent += 1
	pressed:FireServer(n, what, at)
end

-- The server's grade for ring `n` is in: when it is not the one shown, the judging here takes it (the chain with
-- it) and its word pops. One that comes while the ring is open here is an earlier round's (a lesson's ring comes
-- round again), and is dropped.
local function agree(n: number, g: string)
	local J = R.J
	if J == nil or J.at == n then
		return
	end
	R.said[n] = g
	if J.grades[n] and J.grades[n] ~= g then
		RumbleRules.amend(J, n, g)
		if R.step == "pressing" or R.step == "dodging" then
			qte.grade(g, true)
		end
	end
end

-- Wait, a second at most, for the server's grade of every ring up to `upto`: whether the next card fires goes by
-- the server's chain.
local function heard(upto: number)
	local J, t = R.J :: RumbleRules.Judging, 0
	local function all(): boolean
		for n = 1, upto do
			if J.grades[n] and R.said[n] == nil then
				return false
			end
		end
		return true
	end
	while t < 1 and R.J == J and not all() do
		t += task.wait()
	end
end

-- Ring `n` of the phase, from its opening until the rules close it: its grade as timed here. `draw(s)` shows it
-- `s` seconds in, `key(k)` runs after each key the rules were given. `onKey`: it opens at its first key.
local function runRing(n: number, draw: (s: number) -> (), key: ((k: string) -> ())?, onKey: boolean?): string
	local J, b = R.J :: RumbleRules.Judging, R.b
	R.queue = {}
	while onKey and #R.queue == 0 and R.b == b do
		draw(0)
		task.wait()
	end
	local t0 = if onKey and R.queue[1] then R.queue[1].t else clock()
	R.said[n] = nil
	tell(n, "open", t0)
	if RumbleRules.open(J, n, t0) == nil then
		return "miss"
	end
	while R.b == b do
		local k, at = take()
		while k do -- every key since the last frame, each with the time it went down
			tell(n, k, at :: number)
			local g = RumbleRules.input(J, n, k, at :: number)
			if key then
				key(k)
			end
			if g then
				return g
			end
			k, at = take()
		end
		local t = clock()
		RumbleRules.settle(J, t)
		if J.at ~= n then -- it ran out: the server's clock closes its own on this
			tell(n, "end", t)
			return J.grades[n] or "miss"
		end
		draw(t - J.start)
		task.wait()
	end
	return "miss"
end

-- Tap, a dodge's arrow (`foe`) or BLOCK! (the Legion's big hit, on the Stop's mark): a ring closing on the gold.
-- A press of the wrong direction is a Miss.
local function tapPress(n: number, foe: boolean?): string
	local r = (R.J :: RumbleRules.Judging).rings[n]
	local want = if r.want ~= "press" then r.want else nil
	local block = foe == true and want == nil
	qte.hint(
		if block
			then "BLOCK! Press (Space) as the ring hits the gold"
			elseif want then `Press {ARROW[want]} as the ring hits the gold`
			else "Press (Space) as the ring hits the gold"
	)
	local draw = qte.ring({ key = want, wide = r.wide, mark = r.mark, foe = foe, block = block })
	return runRing(n, function(s)
		draw(s / r.mark)
	end)
end

-- Stop: the fire runs along the bar; stop it in the gold.
local function stopPress(n: number): string
	local r = (R.J :: RumbleRules.Judging).rings[n]
	qte.hint("Press (Space) as the fire reaches the gold")
	local draw = qte.stop({ wide = r.wide, mark = r.mark })
	return runRing(n, function(s)
		draw(s / r.mark)
	end)
end

-- Hold: keep it down while the fire runs, let go in the gold (the fire starts as the key goes down).
local function holdPress(n: number): string
	local J = R.J :: RumbleRules.Judging
	local r = J.rings[n]
	qte.hint("Hold (Space), and let go as the fire reaches the gold")
	local draw = qte.stop({ wide = r.wide, mark = r.mark, hold = true })
	R.holding = true
	local g = runRing(n, function(s)
		draw(if J.count == 1 then s / r.mark else 0)
	end)
	R.holding = false
	return g
end

-- Combo: three directions in order.
local function comboPress(n: number, keys: { string }): string
	local c, J, hit = qte.combo(keys), R.J :: RumbleRules.Judging, 0
	qte.hint("Press the three directions in order")
	return runRing(n, c.draw, function(k)
		if not ARROW[k] or hit < 0 then
			return
		elseif J.at == n and J.count == hit then -- (dropped: before the ring opened)
			return
		elseif J.grades[n] == "miss" then
			c.wrong(hit + 1)
			hit = -1
		else
			hit += 1
			c.hit(hit)
		end
	end)
end

-- Mash: as many presses as you can toward `goal` (the ring fills there) in MASH_SECONDS. `onKey`: the time starts
-- at the first press (a lesson's: QA sweep, PLAY-1).
local function mashPress(
	n: number,
	title: string,
	goal: number,
	colour: Color3,
	bolts: boolean?,
	onKey: boolean?
): string
	local m, J = qte.mash({ title = title, goal = goal, colour = colour, bolts = bolts }), R.J :: RumbleRules.Judging
	qte.hint("Press (Space) as fast as you can")
	return runRing(n, m.draw, function(k)
		if k == "press" and J.at == n then
			m.count(J.count)
		end
	end, onKey)
end

local function press(n: number, p: RumbleRules.Press, lesson: boolean): string
	if p.kind == "tap" then
		return tapPress(n)
	elseif p.kind == "stop" then
		return stopPress(n)
	elseif p.kind == "hold" then
		return holdPress(n)
	elseif p.kind == "combo" then
		return comboPress(n, p.keys :: { string })
	else
		return mashPress(n, "MASH!", RumbleRules.MASH.perfect, N.gold, nil, lesson)
	end
end

-- A press the intro teaches (HudIntro's `S.teach.press`, by the press's kind), ring `n`, waits for the player: left
-- alone it comes round again (a mash waits for its first press), and so does one that was missed, twice more (QA
-- sweep, PLAY-9). The rules say when (RumbleRules.again), so the server opens the same rounds.
local function taught(kind: string, n: number, run: (lesson: boolean) -> string): string
	local T, b = S.teach, R.b
	if T == nil or not T.press(kind) then
		return run(false)
	end
	local g
	while true do
		g = run(true)
		local J = R.J
		if R.b ~= b or S.teach ~= T or T.pressing ~= kind or J == nil or not RumbleRules.again(J, n) then
			break
		elseif J.idle ~= n then -- missed: its word, then once more
			qte.grade(g)
			task.wait(0.6)
		end
	end
	T.pressed(kind)
	return g
end

-- A graded press on screen, with the run of Perfect ones it makes (decision 0173: the server counts its own).
local function graded(g: string)
	R.streak = if g == "perfect" then R.streak + 1 else 0
	local paid = R.streak > 0 and R.streak % RumbleRules.STREAK == 0 and R.spare > 0
	if paid then
		R.spare -= 1
	end
	qte.grade(g, nil, R.streak, paid)
	task.wait(0.15)
end

-- The phase is over here: `rumble_done` with how many messages the press channel carried. The server answers
-- "early" until they have all come and its own clock says the last ring has run, so it is asked again each second
-- for as long as this battle waits on it, and says why after a few refusals.
local function finish(b: any)
	local tries = 0
	while R.b == b do
		local ok, code = request:InvokeServer("rumble_done", R.sent)
		tries += 1
		if ok or R.b ~= b then
			return
		elseif tries == 4 then
			Style.toast(screen, `Waiting for the server to count your presses ({code})`, nil, "info")
		end
		task.wait(1)
	end
end

-- The plan's power cards' flipbooks start loading as the presses begin.
local function loadBooks(b: RumbleRules.Battle, plan: RumbleRules.Plan)
	freeBooks()
	for _, a in plan.acts do
		local c, u = cardById(a.card), b.team[a.unit]
		local book = if c and u and c.suit ~= "move" then PowerFlipbooks.of(u.s, u.v, c.stars) else nil
		-- (a staged book plays on its animal: no sheets)
		if book and not stageOf(StationRules.assetOf(u.s, u.v), book) then
			R.books[a.unit] = Flipbook.load(films, book)
		end
	end
end

-- The plan to the server, then the turn's presses (each animal's from its side, CHAIN xN over them, the next card's
-- need under it), each to the server as it is made.
runTurn = function()
	local b, plan = R.b, R.plan
	qte.title(nil) -- the press screen is up from GO: not under the last turn's header (QA sweep, PLAY-14)
	qte.dodge(nil)
	local ok, code = request:InvokeServer("rumble_turn", RumbleRules.encode(plan))
	if R.b ~= b or R.step ~= "pressing" then -- closed, replaced, or the turn ran out during the round trip
		return
	elseif not ok then -- refused: the plan stays as it was planned
		Style.toast(screen, REFUSED[code] or `Can't do that ({code})`, nil, "bad")
		R.step = "plan"
		App.rumbleDraw()
		return
	end
	local segs = RumbleRules.presses(b, plan)
	R.streak, R.spare = b.streak, b.cap - b.stamina + (RumbleRules.check(b, plan) or 0)
	begin(RumbleRules.rings(segs))
	-- `n`: the ring, counted through every segment's presses as RumbleRules.rings lists them
	local J, n = R.J :: RumbleRules.Judging, 0
	loadBooks(b, plan)
	qte.chain(0)
	local kinds = {} -- every ring's kind, for the strip of what comes next
	for _, seg in segs do
		for _, p in seg.presses do
			table.insert(kinds, p.kind)
		end
	end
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
		qte.chain(J.chain, need, stars)
		if seg.kind == "power" then
			local card = seg.card :: RumbleRules.Card
			local book = PowerFlipbooks.of(u.s, u.v, card.stars)
			local title = if book then book.title else u.name
			heard(n) -- the server's chain decides whether it fires
			if R.b ~= b then
				return
			end
			if J.chain < (seg.need :: number) then
				qte.intro({
					title = title,
					colour = SUIT[card.suit].colour,
					stars = card.stars,
					wasted = `{J.chain}/{seg.need}`,
				})
				n += #seg.presses
				task.wait(0.6)
				continue
			end
			qte.intro({ title = title, colour = SUIT[card.suit].colour, stars = card.stars })
			task.wait(0.45)
		end
		for k, p in seg.presses do
			if R.b ~= b then
				return
			end
			n += 1
			local ringN = n
			qte.queue(kinds, n, true)
			local g
			if seg.kind == "rumble" then
				local step, power, joins = RumbleRules.charge(b.rumble)
				-- a full charge: the standing Titan joins (none standing: the rules leave it out)
				local titan = joins and RumbleRules.titan(b) ~= nil
				qte.title(`{if titan then "TITAN" else `×{power}`} RUMBLE! THE WHOLE TEAM CHARGES`)
				g = mashPress(
					ringN,
					if titan then "TITAN RUMBLE!" else "RUMBLE!",
					RumbleRules.RUMBLE_MASH,
					-- a colour a step, S's to the top rank's
					RumbleMeter.COLOUR[RumbleRules.RANKS[RumbleRules.S_TIER + math.max(step, 1) - 1].name],
					titan
				)
			else
				local what = if seg.kind == "power"
					then cardText(seg.card :: RumbleRules.Card)
					elseif (actOf(seg.unit) :: Act).kind == "guard" then "Roar"
					else RumbleRules.MOVES[u.role][(actOf(seg.unit) :: Act).move :: number].name
				qte.title(string.upper(`{u.name} · {what} {k}/{#seg.presses}`))
				g = taught(p.kind, ringN, function(lesson)
					return press(ringN, p, lesson)
				end)
			end
			qte.chain(J.chain, need, stars)
			graded(g)
		end
	end
	if R.b ~= b then
		return
	end
	qte.queue({}, 0)
	R.active = 0
	camHome(0.4)
	R.step = "watching"
	App.rumbleDraw()
	finish(b)
end

-- The Legion's turn: THEIR TURN: DODGE! with the whole volley queued, a dodge for every hit (the camera at home,
-- the animal hit lit), each press to the server as it is made.
runDodges = function()
	local b = R.b
	R.step = "dodging"
	begin(RumbleRules.dodgeRings(b))
	R.streak, R.spare = b.streak, b.cap - b.stamina
	qte.chain(0) -- (CHAIN would sit behind the header)
	qte.title(nil)
	local kinds = {}
	for _, d in b.dodges do
		table.insert(kinds, if d.press.kind == "stop" then "block" else (d.press.keys :: { string })[1])
	end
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
			task.wait(0.6)
		end
		qte.queue(kinds, k)
		graded(taught(if d.press.kind == "stop" then "dodge_stop" else "dodge", k, function()
			return tapPress(k, true)
		end))
	end
	qte.dodge(nil)
	if R.b ~= b then
		return
	end
	light(nil)
	R.active = 0
	R.step = "watching"
	App.rumbleDraw()
	finish(b)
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
	-- the set's points before each event (its score is the difference): a turn's attacks start a set from nothing
	local set = b.phase == "plan" and not (events[1] and events[1].t == "late")
	local was = if b.phase == "plan" then 0 else b.set
	for _, e in events do
		if R.narrating ~= token then
			return
		end
		local u = if e.unit then b.team[e.unit] else nil
		local name = if u then u.name else ""
		local lasts = TAKES[e.t] or 0.15 -- how long the server takes over it
		local at = IMPACT[e.t] or 0.15
		local thud = e.t == "combo"
			or e.t == "rumble"
			or (e.t == "move" and not (e.heal or e.idle))
			or (e.t == "hit" and e.dmg > 0)
		if e.t == "card" and e.fired then
			Style.sound("power")
		end
		if e.t == "sell" then
			say(`Sold the {cardText(e.card)} card: +{RumbleRules.SELL[e.card.stars]} stamina`)
		elseif e.t == "rumble" then
			at = if e.titan then 1.07 else at -- a ZZZ's blows land with the Titan's spell (Rumble.luau)
			say(`{if e.titan then "TITAN" else `×{e.power}`} RUMBLE! {e.mash} mashes: {hitText(e.hits)}`)
		elseif e.t == "move" then
			local mc = e.card and RumbleRules.MOVE_CARDS[e.card.move]
			lasts = if e.idle then 0.15 else lasts -- (the server plays no swing at nothing: PLAY-11)
			local drained = 0
			for _, d in e.drain or {} do
				drained += d.amount
			end
			say(
				(if mc then `{mc.name}! ` else "")
					.. `{name} · {e.name} ({counts(e.grades)}): `
					.. (
						if e.heal
							then `heals {b.team[e.heal.unit].name} +{e.heal.amount}`
							elseif e.idle then "no foe left to hit, so nothing scored and nothing lost" -- (PLAY-11)
							else hitText(e.hits)
					)
					.. (if e.again then `, again: {hitText(e.again)}` else "")
					.. (if drained > 0 then `, drains back +{drained}` else "")
			)
		elseif e.t == "guard" then
			local role = if u then u.role else "defense"
			say(
				if role == "attack"
					then `{name} readies a parry`
					elseif role == "utility" then `{name} rests: +{e.stamina} stamina`
					else `{name} guards: half damage, and the Legion comes for it`
			)
		elseif e.t == "roar" then
			S.sting("roar", 0.8)
			say(
				if e.cut
					then `{name} ROARS! Your team hits {math.floor((RumbleRules.ROAR_HIT - 1) * 100 + 0.5)}% harder, the Legion {math.floor(
						e.cut * 100 + 0.5
					)}% softer`
					else `{name}'s roar comes out a squeak. Mash it!`
			)
		elseif e.t == "late" then
			S.sting("lose", 0.5)
			say("Time's up! Your team missed its turn.")
		elseif e.t == "item" then
			say(`{name} uses the {RumbleRules.ITEMS[e.item].name}`)
		elseif e.t == "card" then
			if e.fired then
				local book = if u then PowerFlipbooks.of(u.s, u.v, e.card.stars) else nil
				if book then
					at = 0.15 + (PowerFlipbooks.timing(book))
					lasts = 0.15
						+ film(e.unit, e.card, book, e.hits or {}, function()
							return R.narrating == token and layer.Visible
						end)
				else
					cutscene(e.unit, e.card, TAKES.card / R.speed)
				end
				say(`{name} · {STARS[e.card.stars]} POWER ATTACK ({counts(e.grades)}): {hitText(e.hits)}`)
			elseif e.kept then -- (the refund is capped at the cap, so no number)
				lasts = 0.15
				say(`{name}'s {STARS[e.card.stars]} card goes back to the hand: no foe left, its stamina comes back`)
			else
				lasts = 0.15
				say(`{name}'s {STARS[e.card.stars]} card is wasted: the chain was {e.chain} of {e.need}`)
			end
		elseif e.t == "combo" then
			say(
				`COMBO {STARS[e.stars] or e.stars} ×{#e.units}`
					.. (if e.titan then " with the Titan" else "")
					.. `: {hitText(e.hits)}`
			)
		elseif e.t == "hit" then
			say(
				`{foe(e.foe)} · {e.name} → {b.team[e.unit].name}: `
					-- (the intro's first battles: the team blocks by itself, before dodges are taught)
					.. (if e.auto then "blocked, " elseif e.parry then "PARRIED! " else `{GRADE[e.grade][1]}, `)
					.. (if e.dmg > 0 then `{e.dmg} damage` else "no damage")
					.. (if e.guard and e.dmg > 0 then ` (on Guard: {if e.rush then "a quarter" else "half"})` else "")
					.. (if e.spared then " (its Spectral coat holds it on 1 health)" else "") -- (ECO-11)
					.. (
						if e.back
							then `, {if e.thorns then "thorns hit back" elseif e.guard then "thrown back" else "hit back"} for {e.back.dmg}`
							else ""
					)
			)
		elseif e.t == "mend" then
			say(`{foe(e.foe)} heals {if e.ally == e.foe then "itself" else foe(e.ally)} +{e.amount}`)
		elseif e.t == "glance" then -- hits too small to dodge (RumbleRules.slight): one line for the lot
			local sum = 0
			for _, h in e.hits do
				sum += h.dmg
			end
			say(`The Legion strikes: {sum} damage in all, too little to dodge`)
		elseif e.t == "wave" then
			say(`Wave {e.wave} comes on!`)
		elseif e.t == "won" then
			S.sting("win", 0.7)
			say(
				if b.scripted
					then "The battle is won!"
					else `Level {e.level} won! Overall {e.overall.rank}, {math.floor(e.overall.points + 0.5)} points`
			)
		elseif e.t == "lost" then
			S.sting("lose", 0.7)
			say("Your team is down.")
		end
		local tag = if e.t == "move" or e.t == "hit"
			then e.name
			elseif e.t == "rumble" then "RUMBLE!"
			elseif e.t == "combo" then `COMBO {STARS[e.stars] or ""}`
			elseif e.t == "card" and e.fired then `{STARS[e.card.stars]} POWER`
			elseif e.t == "guard" then "GUARD"
			elseif e.t == "roar" then "ROAR!"
			elseif e.t == "item" then RumbleRules.ITEMS[e.item].name
			else nil
		local tint = if e.t == "combo"
			then C.gold
			elseif e.t == "rumble" then N.main
			elseif u then SUIT[u.role].colour
			else C.ink
		-- frame by frame at the speed, like the server's holds, so x2 keeps the two together; no delay, so a skip or
		-- a closed battle can never move the meter late
		local t, bump = 0, e.meter ~= nil
		while R.narrating == token do
			if bump and t >= math.min(at, lasts) then
				bump = false
				meter.set(e.meter, true)
				meter.charge(e.charge, e.points, true)
				local d = e.meter - was
				was = e.meter
				if tag then -- (a loss floats in berry; under 1 floats nothing)
					meter.score(tag, d, tint)
				end
			end
			if thud and t >= math.min(at, lasts) then
				thud = false
				Style.sound("heavy_hit")
			end
			if t >= lasts then
				break
			end
			t += task.wait() * R.speed
		end
	end
	if set and R.narrating == token then -- the set is over: its rank
		meter.rated()
	end
end

-- A won level's cards, or the end of a stage: RumbleMenu's panel, whose options the keys and pad reach too (the
-- offer, then NEXT LEVEL or AGAIN, then LEAVE).
local function overallChip(o: RumbleRules.Overall): string
	return `OVERALL {o.rank} · {math.floor(o.points + 0.5)} PTS`
end
local function drawPanel()
	local b = R.b
	local level, all = RumbleRules.overall(b) -- (decision 0165: each rated by its average set)
	local list: { RumbleMenu.Option } = {}
	local v: RumbleMenu.Panel
	-- a campaign battle's own lines (decision 0167 G): the server's note says what was banked and settled
	local note = if b.campaign then R.note or {} else nil
	local function stars(n: number?): string
		return string.rep("★", n or 0) .. string.rep("☆", 3 - (n or 0))
	end
	-- What the level just won would have needed for three stars, by the rules' own tests (RumbleRules.onward), or nil
	-- with all three (QA sweep, RUM-12, PLAY-34).
	local function missed(lead: string): string?
		local tier = RumbleRules.starTier(b.stage)
		local out = {}
		if b.fell then
			table.insert(out, "nobody knocked out")
		end
		if select(2, RumbleRules.rank(level.points / math.max(1, level.sets))) < tier then
			table.insert(out, `rank {RumbleRules.RANKS[tier].name} or better`)
		end
		return if #out > 0 then `{lead} ★★★: {table.concat(out, " and ")}` else nil
	end
	local function paid(p: any): string
		return `{Format.commas(p.coins)} coins · {Format.commas(p.xp)} XP`
			.. (if p.samples > 0 then ` · {Format.plural(p.samples, "sample")}` else "")
			.. (if note and note.friend then " · friend +10%" else "") -- (decision 0175)
	end
	-- what the level just won banked: a level banks once a day (decision 0168), and one banked before says so
	local function banked(p: any): string
		return if p.already
			then `Already banked today: it pays again in {Format.left(86400 - Workspace:GetServerTimeNow() % 86400)}`
			else `Banked: {paid(p)}` .. (if p.train then `  ·  training {p.train // 60} min sooner` else "")
	end
	if b.phase == "pick" then
		local free = #b.offer == 0 -- the hand holds the whole deck: nothing to pick, Next goes on (decision 0163)
		for _, c in b.offer do
			local asset, title = art(c)
			local fits = false -- a card no animal of the team can play is greyed, and says why (QA sweep, PLAY-34)
			for i, u in b.team do
				fits = fits or RumbleRules.fits(u, { unit = i, kind = "move" }, c) == nil
			end
			table.insert(list, {
				id = `offer:{c.id}`,
				kind = "offer",
				text = cardText(c),
				card = c,
				art = asset,
				title = title,
				off = if fits
					then nil
					elseif c.suit == "move" then "NO ANIMAL FOR IT"
					else `NO {SUIT[c.suit].name} ANIMAL`,
				chosen = table.find(R.picks, c.id) ~= nil,
				fn = function()
					R.boon = nil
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
		-- or, in place of the cards, a small heal (decisions 0173 and 0186)
		local hurt = false
		for _, u in b.team do
			hurt = hurt or u.hp < u.maxHp
		end
		local heal = `HEAL {math.floor(RumbleRules.BOON_HEAL * 100 + 0.5)}%`
		table.insert(list, {
			id = "panel:heal",
			kind = "boon",
			text = if R.boon then `✓ {heal}` else heal,
			chosen = R.boon ~= nil,
			off = if hurt then nil else "nobody is hurt",
			fn = function()
				R.boon = if R.boon then nil else "heal"
				R.picks = {}
				drawPanel()
			end,
		})
		table.insert(list, {
			id = "panel:next", -- (its own id: E or RB on the panel never runs it as the planning "next")
			kind = "next",
			text = "NEXT LEVEL",
			off = if #R.picks > 0 or free or R.boon then nil else "pick a card",
			fn = function()
				if #R.picks > 0 or #R.b.offer == 0 or R.boon then
					if asked("rumble_pick", R.boon or table.concat(R.picks, ",")) then -- (refused: they stay picked)
						R.picks, R.boon = {}, nil
					end
				else
					Style.toast(screen, "Pick a card first", nil, "bad")
				end
			end,
		})
		v = {
			title = `LEVEL {b.level} WON!`,
			chip = overallChip(level),
			chipColour = RumbleMeter.COLOUR[level.rank],
			line = if free
				then `Your hand holds every card: heal, fill your stamina, or go on to level {b.level + 1}`
				else `Before level {b.level + 1}: take one or two cards, or heal, or start with full stamina`,
			more = if note
				then {
					stars(b.stars[b.level]) .. (if note.banked then `  ·  {banked(note.banked)}` else ""),
					-- the next reward (decision 0175), and when the stars count (QA sweep, PLAY-42)
					`{Format.plural(
						RumbleRules.LEVELS - b.level,
						"win"
					)} to the boss: {Format.plural(RumbleCampaign.boss(S.profile, b.stage), "new card")}. Stars count then.`,
					missed("For"), -- (the last entry: nil leaves the list a line shorter)
				}
				else nil,
			options = list,
		}
	elseif b.bounty and b.phase == "cleared" then -- (decision 0174) the daily bounty's prize; LEAVE is the way out
		local p = note and note.bounty
		local c = p and RumbleRules.ofKind(p.card)
		v = {
			title = "BOUNTY WON!",
			chip = overallChip(all),
			chipColour = RumbleMeter.COLOUR[all.rank],
			line = if p then banked(p) else "Today's bounty was claimed already.",
			more = if c then { `A power card for your deck: {SUIT[c.suit].name} {STARS[c.stars]}` } else nil,
			options = list,
		}
	elseif b.tower then -- (decision 0179) the climb is over: how high it got, and AGAIN from the bottom of it
		local won, t = b.phase == "cleared", note and note.tower
		local floor = RumbleRules.number(b.stage, b.level) - (if won then 0 else 1)
		table.insert(list, {
			id = "panel:again",
			kind = "again",
			text = "CLIMB AGAIN",
			fn = function()
				asked("rumble_again")
			end,
		})
		v = {
			title = if won then "TOP OF THE TOWER!" else `FLOOR {floor} CLEARED`,
			chip = overallChip(all),
			chipColour = RumbleMeter.COLOUR[all.rank],
			line = if t then `Your best this week: floor {t.best}.` else "Your best this week is on the War Map.",
			more = if t and t.coins > 0 then { `New floor reward: {Format.commas(t.coins)} coins` } else nil,
			options = list,
		}
	elseif note and b.phase == "cleared" then -- the region's boss has fallen: the settlement, then the War Map
		local got = note.settled
		local each, cards = {}, {}
		for k = 1, RumbleRules.LEVELS do
			each[k] = stars(b.stars[k])
		end
		for _, kind in if got then got.cards else {} do
			local c = RumbleRules.ofKind(kind)
			local mc = if c and c.move then RumbleRules.MOVE_CARDS[c.move] else nil
			table.insert(cards, if mc then mc.name elseif c then `{SUIT[c.suit].name} {STARS[c.stars]}` else kind)
		end
		table.insert(list, {
			id = "panel:map",
			kind = "again",
			text = "WAR MAP",
			fn = function()
				R.after = b.stage -- (read when the battle closes, which may be before the answer is here)
				if not asked("rumble_leave") then
					R.after = nil
				end
			end,
		})
		v = {
			title = `REGION {b.stage} CLEARED!`,
			chip = overallChip(all),
			chipColour = RumbleMeter.COLOUR[all.rank],
			line = if got and got.first
				then "The boss has fallen: the region's rewards are yours."
				else "The boss has fallen again.",
			more = {
				if note.banked == nil
					then ""
					elseif note.banked.already then `Level {b.level}: already banked today`
					else `Level {b.level} banked: {paid(note.banked)}`,
				if got and got.first
					then `First clear: +{paid(got)}`
					else "A replay: each level banks its pay as you win it, once a day.",
				table.concat(each, " "),
				`The boss's chest: {if #cards > 0 then table.concat(cards, ", ") else "nothing"}`,
				missed(`Level {b.level}, for`),
			},
			options = list,
		}
	else
		local won = b.phase == "cleared"
		table.insert(list, {
			id = "panel:again",
			kind = "again",
			text = "AGAIN",
			fn = function()
				asked("rumble_again")
			end,
		})
		v = {
			title = if won then "STAGE CLEARED!" else "THE LEGION WON",
			chip = overallChip(all),
			chipColour = RumbleMeter.COLOUR[all.rank],
			line = if won
				then "All ten levels. The points start again for the next stage."
				elseif b.bounty then "Nothing is lost: try today's bounty again."
				elseif note and note.again then "Lost to the boss. You get one more go at it."
				elseif note then `Lost at level {b.level}. The run starts again from level 1.`
				else `At level {b.level}: back to level 1 of the stage, with a fresh hand.`,
			more = if note and note.again
				then { `AGAIN starts at level {b.level} with your team rested. It waits for an hour.` }
				elseif note and not won and not b.bounty then { "What your won levels banked is yours to keep." }
				else nil,
			options = list,
		}
	end
	if RumbleRules.aside(b) or not (note and b.phase == "cleared") then -- (a cleared region's way out is its WAR MAP)
		table.insert(list, {
			id = "panel:leave",
			kind = "leave",
			text = if R.sure then "SURE?" else "LEAVE",
			fn = function()
				leave()
				if R.sure and R.b then -- it asked: the button says so
					drawPanel()
				end
			end,
		})
	end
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
	[Enum.KeyCode.Q] = "prev", -- the animal before or after (‹ ›)
	[Enum.KeyCode.E] = "next",
	[Enum.KeyCode.ButtonL1] = "prev",
	[Enum.KeyCode.ButtonR1] = "next",
	[Enum.KeyCode.ButtonSelect] = "leave",
	[Enum.KeyCode.ButtonY] = "fast",
	[Enum.KeyCode.ButtonX] = "skip",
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
		elseif state == Enum.UserInputState.End and k == "press" then
			k = "release"
		elseif state ~= Enum.UserInputState.Begin then
			k = nil
		end
		if k == "leave" or k == "fast" or k == "skip" then -- (the three buttons: never a press)
			if k == "leave" and leaveBtn.Visible then
				task.spawn(leave) -- (asks the server: it must not hold the key)
			elseif feed.Visible and k == "fast" then
				task.spawn(toggleFast)
			elseif feed.Visible and k == "skip" then
				task.spawn(asked, "rumble_speed", 3)
			end
		elseif k and k ~= "release" and (menu.Visible or ui.over.Visible) then -- planning (the UNLEASH screen too) or won
			nav(k)
		elseif k and k ~= "back" and k ~= "prev" and k ~= "next" then -- (they would grade as nothing: kept out)
			push(k)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 10, table.unpack(list))
end

-- The desk or the phone layout (decision 0114's two), at open and whenever the screen's size or input changes.
local function relayout()
	local small = Style.compact(root.Size.Y.Offset)
	qte.compact(small)
	-- the menu and the stage pill are drawn in the HUD design board's pixels, one of them k design units; the menu's
	-- three panels run along the bottom left of the meter's column, and a screen with no room for the desk's (992
	-- board px) takes the phone layout (the meter, QTE, LEAVE and Admin keep `small`)
	local W, H = root.Size.X.Offset, root.Size.Y.Offset
	meter.compact(small, H) -- (first, for its column)
	local column = -meter.root.Position.X.Offset + meter.root.Size.X.Offset + 8
	local room = W - column -- design units from the left edge to the meter's column
	local k = math.clamp(math.min(W / 1280, H / 720), 0.85, 1.7)
	local phone = small or room / k < 992
	if phone then
		k = 1
	end
	R.phone = phone
	board.compact(phone, k, W, H)
	ui.compact(phone, k, W, H, room)
	local ic = meter.button:FindFirstChild("RumbleIcon") :: ImageLabel?
	if ic then -- the medallion follows the meter's own layout
		ic.Size = if small then UDim2.fromOffset(18, 18) else UDim2.fromOffset(26, 26)
	end
	leaveBtn.Size = if small then UDim2.fromOffset(92, 49) else UDim2.fromOffset(96, 40) -- (49 units: 44 px)
	leaveBtn.Position = if small then UDim2.new(1, -6, 0, 6) else UDim2.new(1, -12, 0, 12)
	-- the play-by-play stays left of the meter's column, which now reaches the bottom
	local wide = math.min(if small then 600 else 760, W - column - 16)
	feed.Size = UDim2.fromOffset(wide, if small then 104 else 120)
	feed.Position = UDim2.new(0, math.min(W / 2, W - column - wide / 2), 1, -12)
	feedText.TextSize = if small then 12 else 14 -- the older lines; the newest is 4 bigger
	local size = if small then UDim2.fromOffset(100, 49) else UDim2.fromOffset(110, 44) -- 49 units: 44 px
	fastBtn.Size, fastBtn.Position = size, UDim2.new(1, -12, 0, if small then 6 else 12)
	skipBtn.Size, skipBtn.Position = size, UDim2.new(1, -12, 1, if small then -6 else -12)
	if layer.Visible then -- (card faces take their phone details at a draw)
		App.rumbleDraw()
	end
end
root:GetPropertyChangedSignal("Size"):Connect(relayout)
Style.onInput(relayout)

-- The turn clock (decision 0186): counts down while a turn is planned. The server keeps the time and takes the turn.
game:GetService("RunService").Heartbeat:Connect(function()
	if layer.Visible then
		local planning = R.step == "plan" or R.step == "unleash"
		local left = if R.ends and planning then math.ceil(R.ends - Workspace:GetServerTimeNow()) else nil
		board.clock(if left then math.max(0, left) else nil)
	end
end)

-- The cover over a battle's first moments (QA sweep, PLAY-3: the first shot was taken before the models had come,
-- from inside the Titan, with the lesson already over it): up with the battle's first message, off once everyone
-- standing is here and the home shot has been taken (the wait below, five seconds at most).
local cover = Instance.new("ScreenGui")
cover.Name, cover.ResetOnSpawn, cover.IgnoreGuiInset, cover.Enabled = "RumbleCover", false, true, false
cover.DisplayOrder = screen.DisplayOrder + 2 -- over the intro's lesson card and its ring too
local coverFill = Instance.new("TextButton") -- (a button: it takes the clicks meant for what it hides)
coverFill.Size, coverFill.BackgroundColor3, coverFill.BorderSizePixel = UDim2.fromScale(1, 1), C.night, 0
coverFill.AutoButtonColor, coverFill.Font, coverFill.TextSize = false, Enum.Font.FredokaOne, 28
coverFill.Text, coverFill.TextColor3 = "To battle…", N.text
coverFill.Parent = cover
cover.Parent = screen.Parent
local function uncover()
	if cover.Enabled then
		cover.Enabled = false
	end
end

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
	local pills = root:FindFirstChild("Player") -- the level and the purses: the press strip has their corner (PLAY-33)
	if pills and pills:IsA("GuiObject") then
		pills.Visible = false
	end
	-- a foe's next move and its target for HudHover's card, while planning (QA sweep, RUM-9, RUM-8)
	S.rumbleNext = function(slot: number): string?
		local f = if R.b then R.b.foes[slot] else nil
		return if f and f.hp > 0 and R.step == "plan" then `Next: {intent(f)}` else nil
	end
	R.fov = if Workspace.CurrentCamera then Workspace.CurrentCamera.FieldOfView else 70
	-- HudHover's card waits while the mouse is over one of the battle's panels or buttons (anything of the layer
	-- the eye stops on), not over the model behind it; `p` is in the HUD's pixels (the top bar left out). Painted
	-- pieces count by name: the meter's glow and the flames are big clear ImageLabels that stay Visible
	local gui = screen.Parent :: PlayerGui
	S.rumbleOver = function(p: Vector2): boolean
		if R.staging then
			return true
		end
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
	uncover()
	R.b, R.narrating = nil, nil
	R.speed = 1 -- the server starts every battle at x1
	RumbleArt.set(fastBtn, "tab")
	R.zzz, R.active, S.rumbleOver, S.rumbleNext = false, 0, nil, nil
	local pills = root:FindFirstChild("Player")
	if pills and pills:IsA("GuiObject") then -- (the intro shows them itself when it is done: HudIntro's layout)
		pills.Visible = not S.intro
	end
	R.note, R.sure, leaveBtn.Text = nil, false, "LEAVE"
	S.music(nil)
	if R.after then -- the region's boss fell and WAR MAP was pressed: its map, with the stars just won
		task.defer(App.warMap, R.after)
		R.after = nil
	end
	R.plan, R.step, R.selling, R.marks = { acts = {} }, "plan", false, { fan = R.marks.fan } -- (as fresh: ids recur)
	R.boon, R.holding, R.ends = nil, false, nil
	R.unit, R.tab, R.pick, R.at, R.slide = 0, "home", nil, "", 0 -- (no fresh(): it needs R.b)
	ui.point(nil, nil) -- before the meter's UNLEASH screen goes: the cursor ring may be in it
	meter.stop()
	board.reset()
	ui.panel(nil, opt)
	freeBooks()
	light(nil)
	R.shot, R.base, R.aimed, blur.Size = nil, nil, "", 0
	App.dress(nil, false)
	FoeTags.hide()
	bindKeys(false)
	S.fighting = false
	screen:SetAttribute("Night", false)
	GuiService.TouchControlsEnabled = true
	Hud.navShown()
	local h = hold(false)
	local cam = Workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = R.fov
		if h then -- after a reset in the battle the subject was the dead character's: the picture stayed on the arena
			cam.CameraSubject = h -- (QA sweep, PLAY-30)
		end
	end
end

fx.OnClientEvent:Connect(function(kind: string, payload: any)
	if kind ~= "rumble" then
		return
	end
	if payload.closed then
		local b = R.b
		close()
		if payload.why == "idle" then -- the server ended a battle left alone (ArenaRules.IDLE): say why
			-- shortcut: a toast that stays ten minutes, not a card that waits for a tap, upgrade if players come
			-- back later than that and ask where their battle went
			local kept = b and b.campaign and not RumbleRules.aside(b) and b.phase ~= "lost" and b.phase ~= "cleared"
			Style.toast(
				screen,
				"No move for five minutes, so your battle ended."
					.. (if kept then " Your run is kept for an hour: start the region again to go on." else ""),
				600,
				"info"
			)
		end
		return
	end
	if payload.judged then -- the server's grades of the rings just closed: { ring, grade } each
		for _, j in payload.judged do
			agree(j[1], j[2])
		end
		return
	end
	local first = R.b == nil
	if payload.battle then -- (a turn's events come without one: it plays out from the battle as it stood)
		R.b = payload.battle
	elseif first then
		return
	end
	R.note = payload.note
	if first and R.note and R.note.resumed then
		Style.toast(screen, `Your run goes on at level {R.note.resumed}`, nil, "good")
	end
	R.busy, R.folder, R.centre = payload.busy, payload.folder, payload.centre
	R.ends = payload.ends -- (nil while a turn plays out, and in a lesson's battle)
	if first then
		board.battle(R.b)
		-- the intro's battles leave SET and PTS off the gauge: no lesson explains them (QA sweep, PLAY-6)
		for _, name in { "Set", "Points" } do
			local words = layer:FindFirstChild(name, true)
			if words and words:IsA("GuiObject") then
				words.Visible = R.b.scripted == nil
			end
		end
		cover.Enabled = true
		task.delay(6, uncover) -- (whatever happens to the wait below, the cover never stays)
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
	-- the place streams: a battle's, level's or wave's models can come after its message, and the home shot is fitted
	-- to them, so it is taken again once everyone standing is here
	task.spawn(function()
		local b, waited = R.b, 0
		local function short(side: number, units: { any }): boolean -- fewer of `side`'s models here than stand
			local f, n = Workspace:FindFirstChild(R.folder), 0
			for _, u in units do
				n += if u.hp > 0 then 1 else 0
			end
			for _, m in if f then f:GetChildren() else {} do
				n -= if m:GetAttribute("Side") == side and m:FindFirstChild("Hit") then 1 else 0
			end
			return n > 0
		end
		while R.b == b and waited < 5 and (short(1, b.team) or short(2, b.foes)) do
			waited += task.wait(0.1)
		end
		if waited > 0 and R.b == b and R.shot == nil then
			camHome(if cover.Enabled then nil else 0.3) -- (under the cover: a cut, so it lifts on the finished shot)
		end
		if cover.Enabled then
			task.wait(0.1) -- (a frame or two for the cut to be drawn)
			uncover()
		end
		task.wait(0.2) -- (the health bars come just after their models)
		if R.b == b and R.step == "plan" then
			App.rumbleDraw() -- (the foes' tags stand on models and bars that may not have been here at the first draw)
		end
	end)
	local phase = R.b.phase
	if phase == "plan" or phase == "dodge" or phase == "pick" then
		local boss = false
		for _, f in R.b.foes do
			boss = boss or f.boss == true
		end
		S.music(if boss then "boss" else "fight")
	else
		S.music(nil)
	end
	if phase == "plan" then
		-- at a full charge the plan opens on the UNLEASH screen, once each time the charge gets there
		local full = RumbleRules.charge(R.b.rumble) == #RumbleRules.CHARGE
		-- (the intro teaches RUMBLE! on the meter's button, after Guard: its UNLEASH screen would come first)
		local offer = full and not R.zzz and not (S.teach and not S.teach.may("unleash"))
		R.zzz = full
		fresh(offer)
	elseif phase == "dodge" then
		task.spawn(runDodges)
	else
		R.step, R.cursor, R.picks, R.boon = "over", 1, {}, nil
		App.rumbleDraw()
		if not R.b.scripted then -- (an intro battle's end is HudIntro's card: the server's "intro" message brings it)
			drawPanel()
		end
	end
end)

-- Before a battle: the two items for its slots (gp_item_bag) and the team to field (the admin's own, or a test team
-- whose power attacks its models perform: WaveShow.team), then Start.
local TEAMS = {
	{ "", "Team: mine" },
	{ "mythics", "Team: Sun Lion, Lava Rhino, Phoenix Flamingo" },
	{ "pharaohs", "Team: Pharaoh Jackal, Island Tortoise, Black Hole Meerkat" },
	{ "storms", "Team: Thunder Cheetah, Crystal Rhino, Diamond Giraffe" },
	{ "ravens", "Team: Odin Jackal, Woodland Tortoise, Frost Phoenix Flamingo" },
	{ "cheetahs", "Team: Cheetah, Lightning Cheetah, Hurricane Cheetah" },
	{ "lions", "Team: Lion, Moon Lion, Shadow Lion" },
	{ "flamingos", "Team: Flamingo, King Flamingo, Thunderbird Flamingo" },
	{ "giraffes", "Team: Giraffe, Acacia Giraffe, Amber Giraffe" },
	{ "meerkats", "Team: Meerkat, Alien Meerkat, Comet Meerkat" },
	{ "jackals", "Team: Jackal, Zeus Jackal, Rhino" },
	{ "tortoises", "Team: Tortoise, Mesa Tortoise, Earth Rhino" },
}
local fielded = 1
local picker = RumbleArt.panel(root, UDim2.fromOffset(560, 408))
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
local pickerTeam = row(picker, UDim2.fromOffset(18, 222), UDim2.new(1, -36, 0, 48))
local pickerStage = row(picker, UDim2.fromOffset(18, 274), UDim2.new(1, -36, 0, 48))
local pickerFoot = row(picker, UDim2.new(0, 18, 1, -60), UDim2.new(1, -36, 0, 48))
local staged = 1 -- the campaign's stage to start at (decision 0166)
local function drawPicker()
	Style.clear(pickerRow)
	Style.clear(pickerTeam)
	Style.clear(pickerStage)
	RumbleArt.button(
		pickerStage,
		`Region {staged} of {#RumbleRules.STAGES}: {LevelRules.STAGE_NAMES[staged]}`,
		function()
			staged = staged % #RumbleRules.STAGES + 1
			drawPicker()
		end,
		if staged > 1 then "tabon" else "tab",
		UDim2.fromOffset(520, 44)
	)
	RumbleArt.button(pickerTeam, TEAMS[fielded][2], function()
		fielded = fielded % #TEAMS + 1
		drawPicker()
	end, if fielded > 1 then "tabon" else "tab", UDim2.fromOffset(520, 44))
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
	table.insert(ids, TEAMS[fielded][1])
	table.insert(ids, tostring(staged))
	picker.Visible = false
	local ok, code = request:InvokeServer("rumble_start", table.concat(ids, ","))
	if not ok then
		Style.toast(screen, REFUSED[code] or `Can't do that ({code})`, nil, "bad")
	end
end, "tabon", UDim2.fromOffset(160, 44))
RumbleArt.button(pickerFoot, "Cancel", function()
	picker.Visible = false
end, "tab", UDim2.fromOffset(140, 44))

-- the admin test's way in: the admin menu's Spawn tab (it pays and saves nothing; the campaign's is the War Map)
if App.adminTests then
	Style.button(App.adminTests, "Rumble Turns", function()
		App.show(nil)
		drawPicker()
		picker.Visible = true
	end, "primary", UDim2.new(1, 0, 0, 44)).LayoutOrder =
		-2
end

return nil
