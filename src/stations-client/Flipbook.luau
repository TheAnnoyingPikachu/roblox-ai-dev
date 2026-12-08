--!strict
-- Plays a power attack's flipbook (decision 0162, PowerFlipbooks) over the battle. A book's sheets are
-- ImageLabels that stay drawn the whole time, because an ImageLabel loads only while it is drawn: one with
-- Visible = false or ImageTransparency = 1 never loads, and changing its Image blanks it for frames. So a
-- loaded book waits as 2 x 2 px dots at 0.99 in a corner, and while it plays every sheet but the one on show
-- stays such a dot inside the picture; the frame steps by the clock, so a slow device skips frames instead
-- of running late. Tried in Studio (2026-12-05): 18 sheets, no blank frame, on time at 15 to 60 fps.
-- A clear book blurs and darkens the battle behind it; a domain book covers it; a pinned book (`place`) plays
-- in a window over its animal with neither.

local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local PowerFlipbooks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PowerFlipbooks"))

type Book = PowerFlipbooks.Book
export type Loaded = { book: Book, frame: Frame, labels: { ImageLabel } }
export type Options = {
	speed: () -> number, -- its pace (x1, x2), read every frame
	alive: () -> boolean, -- false stops it (a skip, a closed battle)
	-- Pinned (a ★/★★ film over its animal): the picture's centre x, y, width and height as fractions of the
	-- screen, read every frame so it follows the model; nil keeps the last. No bars and no backdrop then.
	place: (() -> (number?, number?, number?, number?))?,
}

local Flipbook = {}

local ASPECT = PowerFlipbooks.CELL_W / PowerFlipbooks.CELL_H
local DOT = UDim2.fromOffset(2, 2)
local FULL = UDim2.fromScale(1, 1)
local HIDE = 0.99 -- drawn, so it loads and stays loaded, yet not seen

-- A book's sheets as labels in `screen` (a full-screen frame that stays drawn while the book may play),
-- waiting as dots, and loading from now on.
function Flipbook.load(screen: Frame, book: Book): Loaded
	local frame = Instance.new("Frame")
	frame.Name, frame.BackgroundTransparency, frame.BorderSizePixel = "Flipbook", 1, 0
	frame.Size, frame.ClipsDescendants = DOT, true
	local labels: { ImageLabel } = {}
	local list: { Instance } = {}
	for i, id in book.sheets do
		local l = Instance.new("ImageLabel")
		l.Name, l.BackgroundTransparency, l.BorderSizePixel = `Sheet{i}`, 1, 0
		l.Image, l.ImageRectSize = id, Vector2.new(PowerFlipbooks.CELL_W, PowerFlipbooks.CELL_H)
		l.Size, l.ImageTransparency = DOT, HIDE
		l.Parent = frame
		table.insert(labels, l)
		table.insert(list, l)
	end
	frame.Parent = screen
	task.spawn(function() -- (the labels themselves: plain ids reported Failure for these images)
		ContentProvider:PreloadAsync(list)
	end)
	return { book = book, frame = frame, labels = labels }
end

-- Lets a book's labels go.
function Flipbook.free(loaded: Loaded)
	loaded.frame:Destroy()
end

-- The black bars above and below the picture, made once per screen.
local function barsOf(screen: Frame): { Frame }
	local bars = {}
	for k = 0, 1 do
		local name = `Bar{k}`
		local b = screen:FindFirstChild(name) :: Frame?
		if b == nil then
			local f = Instance.new("Frame")
			f.Name, f.BackgroundColor3, f.BorderSizePixel, f.Visible = name, Color3.new(0, 0, 0), 0, false
			f.AnchorPoint, f.Position = Vector2.new(0, k), UDim2.fromScale(0, k)
			f.Parent = screen
			b = f
		end
		table.insert(bars, b :: Frame)
	end
	return bars
end

-- The clear look's backdrop: the battle behind it blurred and darkened, warm.
local function backdrop(on: boolean)
	local blur = Lighting:FindFirstChild("FlipbookBlur")
	local tint = Lighting:FindFirstChild("FlipbookTint")
	if on and blur == nil then
		local b = Instance.new("BlurEffect")
		b.Name, b.Size = "FlipbookBlur", 14
		b.Parent = Lighting
		local c = Instance.new("ColorCorrectionEffect")
		c.Name, c.Brightness, c.TintColor = "FlipbookTint", -0.15, Color3.fromRGB(255, 214, 190)
		c.Parent = Lighting
	elseif not on then
		if blur then
			blur:Destroy()
		end
		if tint then
			tint:Destroy()
		end
	end
end

-- Plays a loaded book in the screen it was loaded in, to its end or until `alive()` is false; then it
-- waits as dots again (the caller frees it).
function Flipbook.play(loaded: Loaded, options: Options)
	local book, frame, labels = loaded.book, loaded.frame, loaded.labels
	local screen = frame.Parent :: Frame?
	if screen == nil or #labels == 0 then -- (a book with no film: its model performs it, PowerFlipbooks' `staged`)
		return
	end
	-- fractions of the screen, not pixels: the HUD's root is scaled (a UIScale) and would scale pixels again
	local size = screen.AbsoluteSize
	local w, h = 1, size.X / ASPECT / size.Y
	if h > 1 then
		w, h = size.Y * ASPECT / size.X, 1
	end
	frame.AnchorPoint, frame.Position, frame.Size =
		Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(w, h)
	local place = options.place
	local bars = if place then {} else barsOf(screen)
	for _, b in bars do
		b.Size, b.Visible = UDim2.fromScale(1, (1 - h) / 2 + 0.002), true
	end
	backdrop(place == nil and book.look == "clear")
	local shown = 1
	labels[1].Size, labels[1].ImageTransparency = FULL, 0
	local t, last = 0, os.clock()
	while options.alive() do
		if place then
			local cx, cy, pw, ph = place()
			if cx and cy and pw and ph then
				frame.Position, frame.Size = UDim2.fromScale(cx, cy), UDim2.fromScale(pw, ph)
			end
		end
		local f = math.floor(t * book.fps)
		if f >= book.frames then
			break
		end
		local s, x, y = PowerFlipbooks.cell(f)
		if s ~= shown then
			labels[shown].Size, labels[shown].ImageTransparency = DOT, HIDE
			labels[s].Size, labels[s].ImageTransparency = FULL, 0
			shown = s
		end
		labels[s].ImageRectOffset = Vector2.new(x, y)
		RunService.RenderStepped:Wait()
		local now = os.clock()
		t += (now - last) * options.speed()
		last = now
	end
	labels[shown].Size, labels[shown].ImageTransparency = DOT, HIDE
	frame.AnchorPoint, frame.Position, frame.Size = Vector2.zero, UDim2.new(), DOT
	for _, b in bars do
		b.Visible = false
	end
	backdrop(false)
end

return Flipbook
