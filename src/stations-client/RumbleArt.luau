--!strict
-- Rumble Turns' painted pieces (the official look; ForgeGUI, assets/stations/icons/rumble_*.png, registered in
-- docs/assets/register.md): the cream panel, the cream and gold tabs, the recessed slot, the chevrons, the GO coin,
-- the tick, and the meter's tube and badge. Each is a 9-slice or a picture over a plain Style-coloured shape that
-- shows until the picture has loaded (a fresh upload can be blank for minutes). Display only.
--
-- API (design units):
--   RumbleArt.ART[key]                 { id, size, slice?, scale?, plain, round } for panel, tab, tabon, slot,
--                                      chevron, chevron_left, go, check, tube, badge
--   RumbleArt.piece(parent, key)       the art filling `parent` ("Art", ZIndex 0) over its fallback ("Plain",
--                                      ZIndex -1); put content at ZIndex 1 or more
--   RumbleArt.set(gui, key)            swap a piece's art (a chip's slot to the gold tab under the cursor)
--   RumbleArt.fade(gui, t)             a piece's art and fallback this see-through (greyed options, faded rows)
--   RumbleArt.surface(gui, on)         show or hide a piece's art and fallback (the phone's team tiles: no panel)
--   RumbleArt.panel(parent, size)      a cream panel: a clear Frame holding the art
--   RumbleArt.slot(parent, size)       a recessed slot, with a clear "Face" whose 0-thick UIStroke is HudRumble's
--                                      cursor edge (it turns it white)
--   RumbleArt.button(parent, text, fn, key, size, off?)   Style.button (press, squash, sound, "Kind") on art
--                                      `key`, ink text; its Face is clear with a 0-thick stroke (the cursor edge)
--   RumbleArt.chevron(parent, dir, size, fn)   "left" or "right"; shows ‹ › until the picture loads
--   RumbleArt.goCoin(parent, fn, off?) the GO coin filling `parent`
--   RumbleArt.tab(parent, text, state, size, textSize)   a step of the step bar, a label only: "now" gold,
--                                      "done" cream with a tick, "next" cream, "skip" faded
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
	tube = {
		id = "rbxassetid://85835248223793",
		size = Vector2.new(106, 512),
		slice = Rect.new(52, 64, 54, 448), -- (0, 64, 106, 448) drew only the left half: both rims are corners
		scale = 0.5,
		plain = C.ink,
		round = 999,
	},
	badge = { id = "rbxassetid://136661411517866", size = Vector2.new(255, 256), plain = C.ink, round = 999 },
} :: { [string]: Art }

task.spawn(function() -- fetch them all at once, so a menu's first draw rarely shows the fallbacks
	local ids = {}
	for _, a in RumbleArt.ART do
		table.insert(ids, a.id)
	end
	pcall(ContentProvider.PreloadAsync, ContentProvider, ids)
end)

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
	img:GetPropertyChangedSignal("IsLoaded"):Connect(function()
		plain.Visible = img.Visible and not img.IsLoaded
	end)
	plain.Visible = not img.IsLoaded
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
	local face = Instance.new("Frame") -- the cursor edge's home: a 0-thick stroke HudRumble turns white
	face.Name, face.BackgroundTransparency, face.Size, face.ZIndex = "Face", 1, UDim2.fromScale(1, 1), 1
	Style.round(face, 12)
	Style.stroke(face, C.ink, 0)
	face.Parent = f
	return f
end

function RumbleArt.button(
	parent: Instance,
	text: string,
	fn: () -> (),
	key: string,
	size: UDim2,
	off: boolean?
): TextButton
	local b = Style.button(parent, text, fn, if off then "off" else "ghost", size)
	local face, lip = b:FindFirstChild("Face") :: Frame, b:FindFirstChild("Lip") :: Frame
	face.BackgroundTransparency, face.ZIndex, lip.Visible = 1, 1, false
	local edge = face:FindFirstChildOfClass("UIStroke") :: UIStroke
	edge.Thickness = 0 -- HudRumble's cursor edge turns it white
	RumbleArt.piece(b, key)
	if off then
		RumbleArt.fade(b, 0.45) -- Style's "off" colours the words; the face it would paint is clear
	else
		b.TextColor3 = C.ink
	end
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
	img:GetPropertyChangedSignal("IsLoaded"):Connect(glyph)
	glyph()
	return b
end

function RumbleArt.goCoin(parent: Instance, fn: () -> (), off: boolean?): TextButton
	return RumbleArt.button(parent, "GO", fn, "go", UDim2.fromScale(1, 1), off)
end

function RumbleArt.tick(parent: Instance, size: number): Frame
	return holder(parent, UDim2.fromOffset(size, size), "check")
end

function RumbleArt.tab(parent: Instance, text: string, state: string, size: UDim2, textSize: number): Frame
	local f = holder(parent, size, if state == "now" then "tabon" else "tab")
	local words = Style.text(f, text, textSize, if state == "skip" then C.muted else C.ink, UDim2.fromScale(1, 1))
	words.Name, words.TextXAlignment, words.ZIndex = "Words", Enum.TextXAlignment.Center, 1
	if state == "skip" then
		RumbleArt.fade(f, 0.5)
	elseif state == "done" then
		words.Size = UDim2.new(1, -size.Y.Offset * 0.5, 1, 0) -- room for the tick
		local t = RumbleArt.tick(f, math.floor(size.Y.Offset * 0.46))
		t.AnchorPoint, t.Position, t.ZIndex = Vector2.new(1, 0.5), UDim2.new(1, -10, 0.5, 0), 2
	end
	return f
end

return RumbleArt
