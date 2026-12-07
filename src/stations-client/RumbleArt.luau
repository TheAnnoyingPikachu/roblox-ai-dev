--!strict
-- Rumble Turns' painted pieces (the official look; ForgeGUI, assets/stations/icons/rumble_*.png, registered in
-- docs/assets/register.md): the cream panel, the cream and gold tabs, the recessed slot, the chevrons, the GO coin,
-- the tick, the score gauge's pieces (rumble_gauge_*.png), and the command box's icons (rumble_ic_*.png). Each is
-- a 9-slice or a picture over a plain Style-coloured shape that shows until the picture has loaded (a fresh upload can be blank for minutes). Display only.
--
-- API (design units):
--   RumbleArt.ART[key]                 { id, size, slice?, scale?, plain, round } for panel, tab, tabon, slot,
--                                      chevron, chevron_left, go, check, gauge_face, gauge_band,
--                                      gauge_fire, gauge_fire_w, gauge_fire_hot, gauge_pin, gauge_badge
--   RumbleArt.ICON[key]                the icons' ids ("" until uploaded): moves, items, cards (tabs), tap, stop,
--                                      combo, mash (presses), one, all, heal (what a move hits), stamina, damage,
--                                      pods, feather, gourd, horn (the items), sell, nocard, change, best,
--                                      combostars, rumble, star (hud_star)
--   RumbleArt.icon(parent, key, size)  an ImageLabel "Icon" of ICON[key] on an ink-edged rounded tile in the icon's
--                                      main colour (no emoji, no words)
--   RumbleArt.loaded(img, fn)          fn now and again once img has loaded (polled: IsLoaded's signal never fires)
--   RumbleArt.piece(parent, key)       the art filling `parent` ("Art", ZIndex 0) over its fallback ("Plain",
--                                      ZIndex -1); put content at ZIndex 1 or more
--   RumbleArt.set(gui, key)            swap a piece's art (a tile's slot to the gold tab once it is chosen)
--   RumbleArt.fade(gui, t)             a piece's art and fallback this see-through (greyed options, faded rows)
--   RumbleArt.surface(gui, on)         show or hide a piece's art and fallback
--   RumbleArt.off(b, off, t?)          an art button greyed (its "Kind" "off", which Style.button's click and
--                                      HudRumble's keys read: denied and a shake; the art at `t`, 0.55 by default;
--                                      muted words) or back (Kind "ghost", ink words). Never Style.kind on an art
--                                      button: it paints the clear Face over the art
--   RumbleArt.panel(parent, size)      a cream panel: a clear Frame holding the art
--   RumbleArt.slot(parent, size)       a recessed slot, with a clear "Face" (a 0-thick UIStroke)
--   RumbleArt.button(parent, text, fn, key, size, off?)   Style.button (press, squash, sound, "Kind") on art
--                                      `key`, ink text; its Face is clear with a 0-thick stroke; `off` greys it
--                                      (RumbleArt.off at 0.45)
--   RumbleArt.chevron(parent, dir, size, fn)   "left" or "right"; shows ‹ › until the picture loads
--   RumbleArt.goCoin(parent, fn, off?) the GO coin filling `parent`
--   RumbleArt.tick(parent, size)       the green tick

local ContentProvider = game:GetService("ContentProvider")
local Style = require(script.Parent:WaitForChild("Style"))

local C = Style.C
local RumbleArt = {}

export type Art = { id: string, size: Vector2, slice: Rect?, scale: number?, plain: Color3, round: number }
-- SliceScale: the painted corner (20-26 px) at 12-13 design units
RumbleArt.ART = {
	panel = {
		id = "rbxassetid://126769659584425",
		size = Vector2.new(480, 298),
		slice = Rect.new(22, 22, 458, 276),
		scale = 0.6,
		plain = C.sand,
		round = 18,
	},
	tab = {
		id = "rbxassetid://102540087661941",
		size = Vector2.new(360, 95),
		slice = Rect.new(20, 20, 340, 71),
		scale = 0.6,
		plain = C.sand,
		round = 12,
	},
	tabon = {
		id = "rbxassetid://116048132469599",
		size = Vector2.new(360, 90),
		slice = Rect.new(20, 20, 340, 68),
		scale = 0.6,
		plain = C.gold,
		round = 12,
	},
	slot = {
		id = "rbxassetid://104201175171395",
		size = Vector2.new(360, 173),
		slice = Rect.new(26, 26, 334, 147),
		scale = 0.5,
		plain = C.cardHi,
		round = 12,
	},
	chevron = { id = "rbxassetid://94589481130636", size = Vector2.new(160, 160), plain = C.sand, round = 12 },
	chevron_left = { id = "rbxassetid://122913573754846", size = Vector2.new(160, 160), plain = C.sand, round = 12 },
	go = { id = "rbxassetid://86698427503803", size = Vector2.new(313, 320), plain = C.gold, round = 999 },
	check = { id = "rbxassetid://130626695646992", size = Vector2.new(123, 128), plain = C.good, round = 999 },
	-- The score gauge (decision 0165; rumble_gauge_*.png, ForgeGUI pieces cut by Claude): the dial, then four
	-- pictures on square canvases centred on the pin's hub (the band's blocks as white light, the fire fan painted,
	-- as white light and its white-hot cores, the pin tip-up) and the badge cut out of the dial to lie over the pin's root.
	gauge_face = { id = "rbxassetid://95137230003400", size = Vector2.new(1024, 698), plain = C.sand, round = 24 },
	gauge_band = { id = "rbxassetid://97035602142344", size = Vector2.new(768, 768), plain = C.sand, round = 0 },
	gauge_fire = { id = "rbxassetid://122540372658660", size = Vector2.new(640, 640), plain = C.sand, round = 0 },
	gauge_fire_w = { id = "rbxassetid://85427708458432", size = Vector2.new(640, 640), plain = C.sand, round = 0 },
	gauge_fire_hot = { id = "rbxassetid://71204375027286", size = Vector2.new(640, 640), plain = C.sand, round = 0 },
	gauge_pin = { id = "rbxassetid://106064475889167", size = Vector2.new(61, 512), plain = C.sand, round = 0 },
	gauge_badge = { id = "rbxassetid://76066391803166", size = Vector2.new(256, 256), plain = C.ink, round = 999 },
} :: { [string]: Art }

-- The command box's icons (rumble_ic_<key>.png; `star` is the HUD's hud_star): "" until uploaded.
RumbleArt.ICON = {
	moves = "rbxassetid://111526573847331",
	items = "rbxassetid://94988654430609",
	cards = "rbxassetid://98726420702813",
	tap = "rbxassetid://85683840731601",
	stop = "rbxassetid://87986825646335",
	combo = "rbxassetid://131985457519860",
	mash = "rbxassetid://135363603173243",
	one = "rbxassetid://71614252005046",
	all = "rbxassetid://94147310384087",
	heal = "rbxassetid://92149374326442",
	stamina = "rbxassetid://87343775693710",
	damage = "rbxassetid://103163182941331",
	pods = "rbxassetid://97521105963122",
	feather = "rbxassetid://134322304930324",
	gourd = "rbxassetid://138271019276464",
	horn = "rbxassetid://87689436500972",
	sell = "rbxassetid://81325342272715",
	nocard = "rbxassetid://108508771543940",
	change = "rbxassetid://103538344477085",
	best = "rbxassetid://130358497745588",
	combostars = "rbxassetid://90064111923949",
	rumble = "rbxassetid://74494226015388",
	star = "rbxassetid://106093731909487",
} :: { [string]: string }
-- each icon's main colour, for its fallback square (the picked sheet, scratchpad hudboard/icons_picked.png)
local PLAIN = {
	moves = C.bad,
	tap = C.bad,
	one = C.bad,
	combo = C.good,
	heal = C.good,
	stop = C.info,
	all = C.accent,
	damage = C.accent,
	feather = C.accent,
	cards = C.gold,
	mash = C.gold,
	stamina = C.gold,
	horn = C.gold,
	sell = C.gold,
	change = C.gold,
	best = C.gold,
	combostars = C.gold,
	star = C.gold,
	rumble = Style.N.main,
} :: { [string]: Color3 }

task.spawn(function() -- fetch them all at once, so a menu's first draw rarely shows the fallbacks
	local ids = {}
	for _, a in RumbleArt.ART do
		table.insert(ids, a.id)
	end
	for _, id in RumbleArt.ICON do
		if id ~= "" then
			table.insert(ids, id)
		end
	end
	pcall(ContentProvider.PreloadAsync, ContentProvider, ids)
end)

-- Runs `fn` now and again once `img` has loaded. IsLoaded's change signal never fires (Studio, 2026-12-07: a fresh
-- label's IsLoaded turned true with no signal), so it is polled while the image is in the game.
function RumbleArt.loaded(img: ImageLabel, fn: () -> ())
	fn()
	if img.IsLoaded then
		return
	end
	task.spawn(function()
		local seen, waited = false, 0
		while not img.IsLoaded do
			waited += task.wait(0.25)
			if img:IsDescendantOf(game) then
				seen = true
			elseif seen or waited > 30 then -- destroyed, or never shown
				return
			end
		end
		fn()
	end)
end

function RumbleArt.icon(parent: Instance, key: string, size: number): ImageLabel
	local i = Instance.new("ImageLabel")
	i.Name, i.Size, i.ScaleType = "Icon", UDim2.fromOffset(size, size), Enum.ScaleType.Fit
	i.Image = RumbleArt.ICON[key] or ""
	-- on its tile for good: the look SHANNON playtested and called great (the tile was meant to go once the picture
	-- loaded, but that signal never fired)
	i.BackgroundColor3, i.BackgroundTransparency, i.BorderSizePixel = PLAIN[key] or C.muted, 0, 0
	Style.round(i, size // 4)
	Style.stroke(i, C.ink, 2)
	i.Parent = parent
	return i
end

local function dress(img: ImageLabel, plain: Frame, key: string)
	local a = RumbleArt.ART[key]
	img.Image = a.id
	img.ScaleType = if a.slice then Enum.ScaleType.Slice else Enum.ScaleType.Fit
	if a.slice then
		img.SliceCenter, img.SliceScale = a.slice, a.scale or 0.6
	end
	plain.BackgroundColor3 = a.plain
	local corner = plain:FindFirstChildOfClass("UICorner") :: UICorner
	corner.CornerRadius = UDim.new(0, a.round)
end

function RumbleArt.piece(parent: GuiObject, key: string): ImageLabel
	local plain = Style.frame(parent, UDim2.fromScale(1, 1))
	plain.Name, plain.ZIndex = "Plain", -1
	Style.round(plain, 12)
	Style.stroke(plain, C.ink, 3)
	local img = Instance.new("ImageLabel")
	img.Name, img.BackgroundTransparency, img.Size, img.ZIndex = "Art", 1, UDim2.fromScale(1, 1), 0
	dress(img, plain, key)
	RumbleArt.loaded(img, function()
		plain.Visible = img.Visible and not img.IsLoaded
	end)
	img.Parent = parent
	return img
end

local function parts(gui: Instance): (ImageLabel?, Frame?)
	return gui:FindFirstChild("Art") :: ImageLabel?, gui:FindFirstChild("Plain") :: Frame?
end
function RumbleArt.set(gui: Instance, key: string)
	local img, plain = parts(gui)
	if img and plain then
		dress(img, plain, key)
	end
end
function RumbleArt.fade(gui: Instance, t: number)
	local img, plain = parts(gui)
	if img and plain then
		img.ImageTransparency, plain.BackgroundTransparency = t, t
	end
end
function RumbleArt.surface(gui: Instance, on: boolean)
	local img, plain = parts(gui)
	if img and plain then
		img.Visible, plain.Visible = on, on and not img.IsLoaded
	end
end

local function holder(parent: Instance, size: UDim2, key: string): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency, f.BorderSizePixel, f.Size = 1, 0, size
	RumbleArt.piece(f, key)
	f.Parent = parent
	return f
end
function RumbleArt.panel(parent: Instance, size: UDim2): Frame
	return holder(parent, size, "panel")
end
function RumbleArt.slot(parent: Instance, size: UDim2): Frame
	local f = holder(parent, size, "slot")
	local face = Instance.new("Frame")
	face.Name, face.BackgroundTransparency, face.Size, face.ZIndex = "Face", 1, UDim2.fromScale(1, 1), 1
	Style.round(face, 12)
	Style.stroke(face, C.ink, 0)
	face.Parent = f
	return f
end

function RumbleArt.off(b: TextButton, off: boolean, t: number?)
	b:SetAttribute("Kind", if off then "off" else "ghost")
	RumbleArt.fade(b, if off then t or 0.55 else 0)
	b.TextColor3 = if off then C.muted else C.ink
end

function RumbleArt.button(
	parent: Instance,
	text: string,
	fn: () -> (),
	key: string,
	size: UDim2,
	off: boolean?
): TextButton
	local b = Style.button(parent, text, fn, "ghost", size)
	local face, lip = b:FindFirstChild("Face") :: Frame, b:FindFirstChild("Lip") :: Frame
	face.BackgroundTransparency, face.ZIndex, lip.Visible = 1, 1, false
	local edge = face:FindFirstChildOfClass("UIStroke") :: UIStroke
	edge.Thickness = 0
	RumbleArt.piece(b, key)
	RumbleArt.off(b, off == true, 0.45)
	return b
end

function RumbleArt.chevron(parent: Instance, dir: string, size: UDim2, fn: () -> ()): TextButton
	local b = RumbleArt.button(parent, "", fn, if dir == "left" then "chevron_left" else "chevron", size)
	b:SetAttribute("Sound", "hover")
	b.TextSize = 30
	local img = b:FindFirstChild("Art") :: ImageLabel
	local function glyph() -- the arrow in words until the picture shows
		b.Text = if img.IsLoaded then "" elseif dir == "left" then "‹" else "›"
	end
	RumbleArt.loaded(img, glyph)
	return b
end

function RumbleArt.goCoin(parent: Instance, fn: () -> (), off: boolean?): TextButton
	return RumbleArt.button(parent, "GO", fn, "go", UDim2.fromScale(1, 1), off)
end

function RumbleArt.tick(parent: Instance, size: number): Frame
	return holder(parent, UDim2.fromOffset(size, size), "check")
end

return RumbleArt
