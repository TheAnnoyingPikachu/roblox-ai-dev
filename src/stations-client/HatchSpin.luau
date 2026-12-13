--!strict
-- The hatch scene (decision 0153; SHANNON, 2026-12-03: "a sort of case spin", every stat with "the same casino
-- style spin", "a special animation for the illusive lvl 70 stat"; then "less flashy and more in line with the
-- rest of the UI", "the animal spin section should extend downwards to reveal the stat rollers"). A sand panel
-- like the menus: a strip of animal cards from that egg spins and lands on the hatched animal, then a drawer
-- slides down under it with six slot reels that roll its stat levels (1 to BASE_MAX) and stop one after another;
-- a jackpot stat (STAR_FROM) spins on alone and bursts into the crown. A hatch in a coat drops one more drawer
-- with a strip of every coat, the animal wearing each, that lands on its coat (SHANNON, 2026-12-03: "make it drop
-- down again when you get a coat and make it spin through all the coats names and their like textures").
-- Nothing comes out of the egg in the world. Every frame is drawn from the scene's clock, so Skip only moves the
-- clock on.
-- Display only: the server has hatched the animal before this starts.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local StationConfig = require(Shared:WaitForChild("StationConfig"))
local StationRules = require(Shared:WaitForChild("StationRules"))
local StationTrade = require(Shared:WaitForChild("StationTrade"))
local Format = require(ReplicatedStorage:WaitForChild("Kit"):WaitForChild("Format"))
local App = require(script.Parent:WaitForChild("HudApp"))
local Portrait = require(script.Parent:WaitForChild("Portrait"))
local Style = require(script.Parent:WaitForChild("Style"))

local HatchSpin = {}

-- The scene's times, in seconds.
local SPIN_FROM, SPIN = 0.4, 5.4 -- the card strip spins from SPIN_FROM for SPIN
local SETTLE = 0.35 -- then slides the winner to the line
local OPEN_AFTER, OPENING = 0.25, 0.45 -- the drawer opens this long after, over this long
local STATS_AFTER = 0.35 -- the slot reels start this long after the drawer is open
local FIRST_STOP, NEXT_STOP = 1.0, 0.45 -- the first slot stops, then one more every NEXT_STOP
local JACKPOT_AFTER = 2.4 -- a jackpot reel spins on alone this long after the last of the others
local JACKPOT_SHOW = 4.6
local CLOSE_AFTER = 14 -- the scene closes by itself this long after its buttons show
local COAT_FROM, COAT_SPIN = 0.3, 4 -- the coat strip spins this long after its drawer is open, for this long
local COAT_READ = 1.2 -- the buttons come this long after the coat lands

-- The panel, in design units, scaled to fit the screen.
local W = 860
local HEAD = 60 -- the header band
local STRIP_Y, STRIP_H = HEAD + 16, 164 -- the card strip
local CARD = Vector2.new(108, 132)
local PICTURE = 88
local PITCH = 120 -- card to card
local CARDS, WIN = 44, 38 -- the hatched animal is card WIN
local RESULT_Y = STRIP_Y + STRIP_H + 10
local SHORT = RESULT_Y + 64 -- the panel with its drawer shut
local DRAWER = 184
local SLOT = Vector2.new(96, 120)
local SLOT_PITCH = 124
local STEP = 42 -- a slot's number to number
local COAT_DRAWER = 16 + STRIP_H + 44 -- the coat strip and its line
local COAT_ROUNDS = 3 -- the coat strip shows every coat this many times before the one it lands on
local ROW_GAP, ROW_H = 14, 48 -- the buttons under the panel
local STAGE = Vector2.new(W + 20, SHORT + DRAWER + ROW_GAP + ROW_H + 16) -- and COAT_DRAWER for a coat
local CREST_MEDAL = Vector2.new(0.5, 0.61) -- the plain disc of the jackpot crest, where the 70 goes

local C = Style.C
local GOLD = C.gold
local WHITE = Color3.new(1, 1, 1)
local STAT_NAME: { [string]: string } = {
	speed = "Speed",
	strength = "Strength",
	stamina = "Stamina",
	mana = "Mana",
	health = "Health",
	defence = "Defence",
}

local function rank(rarity: string): number
	return table.find(StationConfig.RARITIES, rarity) or 0
end

-- A slot number's colour: ink for the common rolls, then the rarity colours up to gold for BASE_MAX and above.
local function numberColour(n: number): Color3
	if n >= StationConfig.BASE_MAX then
		return GOLD
	elseif n >= 13 then
		return Style.RARITY.epic
	elseif n >= 10 then
		return Style.RARITY.rare
	end
	return C.ink
end

local function backOut(x: number): number -- 0 to 1 with an overshoot (TweenService's Back Out)
	if x <= 0 then
		return 0
	elseif x >= 1 then
		return 1
	end
	local c = 1.70158
	return 1 + (c + 1) * (x - 1) ^ 3 + c * (x - 1) ^ 2
end

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

local function image(parent: Instance, key: string, size: UDim2, z: number): ImageLabel
	local i = Instance.new("ImageLabel")
	i.Name, i.BackgroundTransparency, i.Size, i.ZIndex = key, 1, size, z
	i.Image = (Style.ICONS :: any)[key] or ""
	i.ScaleType = Enum.ScaleType.Stretch
	i.Parent = parent
	return i
end

local function label(parent: Instance, text: string, size: number, colour: Color3, fixed: UDim2): TextLabel
	local l = Style.text(parent, text, size, colour, fixed)
	l.TextXAlignment, l.TextYAlignment, l.TextWrapped = Enum.TextXAlignment.Center, Enum.TextYAlignment.Center, false
	return l
end

-- The cards on the strip: drawn from what the egg hatches, its variants shown far more often than they drop
-- (three cards in ten; a show, not the odds), the hatched animal at WIN and the egg's rarest drop just past it.
local function strip(a: any, egg: StationConfig.Egg?): { { s: string, v: string? } }
	local pool: { { s: string, v: string?, w: number } } = {}
	local rarest: { s: string, v: string? }? = nil
	if egg then
		for _, o in egg.odds do
			table.insert(pool, { s = o.id, w = o.bp })
		end
		for _, r in egg.rare do
			table.insert(pool, { s = r.s, v = r.v, w = if #egg.odds == 0 then r.ppm else 3000 / #egg.rare })
			if rarest == nil or rank(StationRules.rarity(r :: any)) > rank(StationRules.rarity(rarest :: any)) then
				rarest = { s = r.s, v = r.v }
			end
		end
	end
	if #pool == 0 then
		table.insert(pool, { s = a.s, v = a.v, w = 1 })
	end
	local total = 0
	for _, p in pool do
		total += p.w
	end
	local list = {}
	for k = 1, CARDS do
		local r, pick = math.random() * total, pool[#pool]
		for _, p in pool do
			r -= p.w
			if r <= 0 then
				pick = p
				break
			end
		end
		list[k] = { s = pick.s, v = pick.v }
	end
	list[WIN] = { s = a.s, v = a.v }
	if rarest and (rarest.s ~= a.s or rarest.v ~= a.v) then
		list[WIN + 1] = rarest -- the near miss
	end
	return list
end

type Card = {
	frame: Frame,
	scale: UIScale,
	dim: Frame,
	asset: string,
	key: string, -- the look of its picture: cards with one key pass their pictures on to each other
	colour: Color3,
	rainbow: boolean?,
	tint: Color3?,
	view: ViewportFrame?,
}
-- `word` under the picture (a rarity or a coat) in `colour`, which tints the card; `rainbow` (Portrait's) and
-- `tint` (over the whole picture) dress the animal; `colours` paints the card and its word (the rainbow coats).
type Look = { word: string, colour: Color3, rainbow: boolean?, tint: Color3?, colours: ColorSequence? }

-- A white card like the menus': animal `asset`'s picture over its look's word.
local function card(parent: Instance, asset: string, look: Look): Card
	local f = Style.card(parent, UDim2.fromOffset(CARD.X, CARD.Y), look.colour)
	f.AnchorPoint, f.Visible = Vector2.new(0.5, 0.5), false
	local scale = Instance.new("UIScale")
	scale.Parent = f
	local word = label(f, string.upper(look.word), 15, look.colour, UDim2.new(1, 0, 0, 22))
	word.Position, word.ZIndex = UDim2.fromOffset(0, PICTURE + 14), 2
	Style.outline(word)
	if look.colours then
		for _, on in { f:FindFirstChild("Face"), word } do
			local g = Instance.new("UIGradient")
			g.Color, g.Rotation = look.colours, 20
			g.Parent = on
		end
	end
	local dim = Instance.new("Frame") -- the cards that did not win fade into the strip
	dim.BackgroundColor3, dim.BackgroundTransparency, dim.BorderSizePixel = C.cardHi, 1, 0
	dim.Size, dim.ZIndex = UDim2.new(1, 0, 1, 4), 5
	Style.round(dim, 14)
	dim.Parent = f
	return {
		frame = f,
		scale = scale,
		dim = dim,
		asset = asset,
		key = asset .. (if look.rainbow then "*" else "") .. (if look.tint then look.tint:ToHex() else ""),
		colour = look.colour,
		rainbow = look.rainbow,
		tint = look.tint,
		view = nil,
	}
end

-- A strip's band across `parent` at `y`, with the line its winner stops on and a notch above and below it.
-- Returns its window, which the cards move in.
local function band(parent: Frame, y: number): Frame
	local b = Style.frame(parent, UDim2.fromOffset(W - 40, STRIP_H), C.cardHi)
	b.Position = UDim2.fromOffset(20, y)
	Style.round(b, 14)
	Style.stroke(b, C.ink, 3)
	local window = Instance.new("Frame") -- inset past the band's round corners, which clipping ignores
	window.BackgroundTransparency, window.ClipsDescendants = 1, true
	window.Position, window.Size = UDim2.fromOffset(6, 6), UDim2.new(1, -12, 1, -12)
	window.Parent = b
	for side = 0, 1 do -- the ends fade into the band
		local edge = Style.frame(window, UDim2.new(0, 110, 1, 0), C.cardHi)
		edge.Position, edge.ZIndex = UDim2.new(side, -110 * side, 0, 0), 10
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new(if side == 0 then 0 else 1, if side == 0 then 1 else 0)
		g.Parent = edge
	end
	local line = Style.frame(window, UDim2.new(0, 4, 1, 0), C.accent)
	line.AnchorPoint, line.Position, line.ZIndex = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0), 11
	Style.stroke(line, C.ink, 2)
	for side = 0, 1 do
		local notch = Style.frame(parent, UDim2.fromOffset(18, 18), C.accent)
		notch.AnchorPoint, notch.Rotation, notch.ZIndex = Vector2.new(0.5, 0.5), 45, 3
		notch.Position = UDim2.fromOffset(W / 2, y + side * STRIP_H)
		Style.round(notch, 3)
		Style.stroke(notch, C.ink, 3)
	end
	return window
end

-- A spinning strip: it spins from `at` for `length`, from `from` to the card it lands on (`win`, at `to`), and
-- stops `land` past that card's middle. `under` is the card under the line, for its tick.
type Strip = {
	cards: { Card },
	win: number,
	at: number,
	length: number,
	from: number,
	to: number,
	land: number,
	under: number,
}
local WIDTH = W - 40 - 12 -- a strip's window

-- Draw strip `sp` at time `t`. Only the cards in its window hold a picture, and one leaving gives its picture to
-- one coming in (from `spare`), so a spin clones about a window's worth of models, not one per card (two Studio
-- GPU hangs on 2026-12-03).
local function roll(sp: Strip, t: number, jumped: boolean, spare: { [string]: { ViewportFrame } })
	local landAt = sp.at + sp.length
	local spun = clamp01((t - sp.at) / sp.length)
	local offset = sp.from + (sp.to + sp.land - sp.from) * (1 - (1 - spun) ^ 4)
	if t > landAt then
		offset = sp.to + sp.land * (1 - math.sin(math.min((t - landAt) / SETTLE, 1) * math.pi / 2))
	end
	local under = math.floor((offset + PITCH / 2) / PITCH)
	if under ~= sp.under and t < landAt and t > sp.at then
		sp.under = under
		if not jumped then
			Style.sound("hatch_tick", 0.9 + 0.4 * spun)
		end
	end
	local won = clamp01((t - landAt) / 0.4)
	for k, c in sp.cards do
		local x = WIDTH / 2 + (k - 1) * PITCH - offset
		local seen = x > -CARD.X and x < WIDTH + CARD.X
		c.frame.Visible = seen
		if not seen and c.view then -- its picture goes back to the pool for a card coming in
			spare[c.key] = spare[c.key] or {}
			table.insert(spare[c.key], c.view)
			c.view = nil
		end
		if seen then
			c.frame.Position = UDim2.new(0, x, 0.5, -2)
			if c.view == nil then
				local view = spare[c.key] and table.remove(spare[c.key])
				if view == nil then
					view = Portrait.new(c.frame, c.asset, {
						size = UDim2.fromOffset(PICTURE, PICTURE),
						background = WHITE:Lerp(c.colour, 0.45),
						rainbow = c.rainbow,
						centre = true,
					})
					view.AnchorPoint, view.Position, view.ZIndex = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 10), 2
					if c.tint then -- a coat's colour lights the animal (its parts' colours hide under the texture)
						view.LightColor, view.Ambient = c.tint, c.tint:Lerp(Color3.new(), 0.3)
					end
					Style.stroke(view, C.ink, 2)
				end
				view.Parent = c.frame
				c.view = view
			end
			if k == sp.win then
				c.scale.Scale = 1 + 0.08 * backOut(won)
			else
				c.dim.BackgroundTransparency = 1 - 0.6 * won
			end
		end
	end
end

-- What a coat does, and how rare it is from `egg`: 1 in this many of its hatches.
local function coatLine(c: StationConfig.Coat, egg: StationConfig.Egg?): string
	local does = if c.all
		then `+{c.all}% every stat`
		elseif c.spectral then "survives a knockout once a battle"
		elseif c.xp then `+{c.xp}% XP from its {if App.Hud.rumbles() then "battles" else "waves"}`
		else `+{c.pct}% {STAT_NAME[c.stat :: string] or c.stat}{if c.charged then ", +1 stamina in battles" else ""}`
	local weight, all = c.ppm, StationRules.PPM
	if egg then
		weight = StationRules.coatWeight(egg, c)
		if egg.always then -- every hatch has a coat
			all = 0
			for _, o in StationConfig.COATS do
				all += StationRules.coatWeight(egg, o)
			end
		end
	end
	return `{c.name} coat: {does}  ·  1 in {Format.commas(math.max(1, math.floor(all / weight + 0.5)))} hatches`
end

-- Play the scene for the hatched animal `a` (the "hatched" message: s, v, trained, coat, rainbow, egg) over
-- `screen`. `choice(row, close)` fills the button row at the end. Yields until the scene is closed.
function HatchSpin.play(screen: ScreenGui, a: any, choice: (Frame, () -> ()) -> ())
	local rarity = StationRules.rarity(a)
	local colour = Style.RARITY[rarity] or C.card
	local egg = if a.egg == StationConfig.STARTER_EGG.id
		then StationConfig.STARTER_EGG
		else StationConfig.egg(a.egg or "")
	local big = rank(rarity)
	local stats = a.trained ~= nil -- an intro starter has no rolled levels: no drawer
	local worn = StationRules.coatOf(a) -- a coat: its own drawer under the stats
	local full = SHORT + (if stats then DRAWER else 0)
	local top = (STAGE.Y - (full + ROW_GAP + ROW_H)) / 2 -- in the middle, opened
	task.spawn(function() -- the sounds load while the panel comes up (the first spin of a session was silent)
		local sounds = {} -- Sounds, not ids: a bare id is fetched as an image ("Asset type does not match")
		for name, id in Style.SOUNDS :: any do
			if string.sub(name, 1, 6) == "hatch_" then
				local s = Instance.new("Sound")
				s.SoundId = id
				table.insert(sounds, s)
			end
		end
		pcall(ContentProvider.PreloadAsync, ContentProvider, sounds)
		local portraits = ReplicatedStorage:FindFirstChild("Portraits")
		local source = worn and portraits and portraits:FindFirstChild(StationRules.assetOf(a.s, a.v))
		local texture = source and source:GetAttribute("Coat") -- the rainbow coats' (a picture made before it loads stays grey)
		if type(texture) == "string" then
			pcall(ContentProvider.PreloadAsync, ContentProvider, { texture })
		end
		for _, s in sounds do
			s:Destroy()
		end
	end)

	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset = "StationsHatch", false, true
	gui.DisplayOrder, gui.ZIndexBehavior = screen.DisplayOrder + 3, Enum.ZIndexBehavior.Sibling
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	-- the menus' backdrop (a UIGradient on it hid it in Studio). A button with no words: it takes the clicks, which
	-- went through a Frame to the HUD behind (QA sweep, PLAY-12: a click on Continue opened the War Map)
	local shade = Instance.new("TextButton")
	shade.Text, shade.AutoButtonColor, shade.Active = "", false, true
	shade.BackgroundColor3, shade.BorderSizePixel, shade.Size = Color3.fromRGB(40, 25, 10), 0, UDim2.fromScale(1, 1)
	shade.BackgroundTransparency = 1
	shade.Parent = gui
	local stage = Instance.new("Frame")
	stage.BackgroundTransparency, stage.AnchorPoint = 1, Vector2.new(0.5, 0.5)
	stage.Position = UDim2.fromScale(0.5, 0.5)
	stage.Parent = gui
	local fit = Instance.new("UIScale")
	fit.Parent = stage
	-- `more`: the coat's drawer, as far as it has dropped. Every hatch opens at one size, so none gives a coat away
	local more = 0
	local function resize()
		local s = gui.AbsoluteSize
		stage.Size = UDim2.fromOffset(STAGE.X, STAGE.Y + more)
		fit.Scale = math.clamp(math.min(s.X / (STAGE.X + 20), s.Y / (STAGE.Y + more + 12)), 0.3, 1.4)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	resize()
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency, holder.Size = 1, UDim2.fromScale(1, 1)
	holder.Parent = stage
	local pop = Instance.new("UIScale") -- it opens like a menu: up from a little smaller
	pop.Scale = 0.9
	pop.Parent = holder

	-- the panel and its header band, as on the menus
	local panel = Style.panel(holder, UDim2.fromOffset(W, SHORT))
	panel.Position = UDim2.fromOffset((STAGE.X - W) / 2, top)
	local head = Style.frame(panel, UDim2.new(1, 0, 0, HEAD), Style.HEAD)
	Style.round(head, 18)
	local square = Style.frame(head, UDim2.new(1, 0, 0, 20), Style.HEAD) -- square under its bottom corners
	square.Position = UDim2.new(0, 0, 1, -20)
	local rule = Style.frame(head, UDim2.new(1, 0, 0, 3), C.ink)
	rule.Position = UDim2.fromScale(0, 1)
	local title = Style.text(head, `Opening {if egg then egg.name else "an egg"}`, 28, C.text, UDim2.new(1, -160, 1, 0))
	title.Position, title.TextYAlignment, title.ZIndex = UDim2.fromOffset(24, 0), Enum.TextYAlignment.Center, 2

	-- the card strip
	local window = band(panel, STRIP_Y)
	local cards: { Card } = {}
	for k, x in strip(a, egg) do
		local r = StationRules.rarity(x :: any)
		cards[k] = card(window, StationRules.assetOf(x.s, x.v), {
			word = r,
			colour = Style.RARITY[r] or C.card,
		})
	end
	cards[WIN].frame.ZIndex = 2 -- over its neighbours when it grows
	local landAt = SPIN_FROM + SPIN
	local animals: Strip = { -- the line stops somewhere on the winning card
		cards = cards,
		win = WIN,
		at = SPIN_FROM,
		length = SPIN,
		from = 3 * PITCH,
		to = (WIN - 1) * PITCH,
		land = (math.random() * 0.8 - 0.4) * CARD.X,
		under = -1,
	}

	-- what it is: its rarity and name, then its odds (its coat waits for its own drawer)
	local result = Instance.new("Frame")
	result.BackgroundTransparency, result.AnchorPoint = 1, Vector2.new(0.5, 0)
	result.Position, result.Size = UDim2.fromOffset(W / 2, RESULT_Y), UDim2.fromOffset(W - 40, 60)
	result.Parent = panel
	local resultPop = Instance.new("UIScale")
	resultPop.Scale = 0
	resultPop.Parent = result
	local named = Instance.new("Frame")
	named.BackgroundTransparency, named.Size = 1, UDim2.new(1, 0, 0, 34)
	local namedList = Style.list(named, 10, true)
	namedList.HorizontalAlignment, namedList.VerticalAlignment =
		Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center
	named.Parent = result
	local chip = Style.chip(named, string.upper(rarity), colour, WHITE)
	chip.TextSize, chip.Size = 18, UDim2.fromOffset(0, 30)
	local plain = if worn then StationTrade.nameOf({ s = a.s, v = a.v } :: any) else StationTrade.nameOf(a)
	local name = Style.text(named, plain, 26, C.text, UDim2.fromOffset(0, 34)) -- named in its coat once that lands
	name.AutomaticSize, name.TextWrapped, name.LayoutOrder = Enum.AutomaticSize.X, false, 1
	local lines = {}
	if a.v and egg then
		for _, drop in egg.rare do
			if drop.v == a.v and drop.ppm < StationRules.PPM then -- not "1 in 1" from an egg that always drops it
				table.insert(lines, `only 1 in {Format.commas(StationRules.PPM // drop.ppm)} {egg.name}s`)
			end
		end
	end
	local sub = label(result, table.concat(lines, "  ·  "), 16, C.muted, UDim2.new(1, 0, 0, 22))
	sub.Position = UDim2.fromOffset(0, 36)

	-- the drawer under the strip, with a slot reel per stat stopping left to right; a jackpot stat stops last
	local drawer = Instance.new("Frame")
	drawer.BackgroundTransparency, drawer.ClipsDescendants = 1, true
	drawer.Position, drawer.Size = UDim2.fromOffset(0, SHORT), UDim2.fromOffset(W, 0)
	drawer.Parent = panel
	local seam = Style.frame(drawer, UDim2.new(1, -48, 0, 3), C.cardHi)
	seam.Position = UDim2.fromOffset(24, 0)
	type Slot = {
		stat: string,
		value: number,
		from: number,
		to: number,
		stopAt: number,
		numbers: { TextLabel },
		frame: Frame,
		scale: UIScale,
	}
	local slots: { Slot } = {}
	local openAt = landAt + SETTLE + OPEN_AFTER
	local statsAt = openAt + OPENING + STATS_AFTER
	local jackpot: Slot? = nil
	local order = 0
	local left = (W - SLOT_PITCH * (#StationConfig.STATS - 1)) / 2
	for k, stat in if stats then StationConfig.STATS else {} do
		local value = StationRules.level(a, stat)
		local x = left + (k - 1) * SLOT_PITCH
		local statName = label(drawer, STAT_NAME[stat] or stat, 18, C.text, UDim2.fromOffset(SLOT_PITCH, 24))
		statName.AnchorPoint, statName.Position = Vector2.new(0.5, 0), UDim2.fromOffset(x, 14)
		local frame = Style.card(drawer, UDim2.fromOffset(SLOT.X, SLOT.Y))
		frame.AnchorPoint, frame.Position = Vector2.new(0.5, 0), UDim2.fromOffset(x, 42)
		local scale = Instance.new("UIScale")
		scale.Parent = frame
		local inside = Instance.new("Frame")
		inside.BackgroundTransparency, inside.ClipsDescendants = 1, true
		inside.Position, inside.Size = UDim2.fromOffset(6, 6), UDim2.new(1, -12, 1, -12)
		inside.Parent = frame
		local payline = Style.frame(inside, UDim2.new(1, 0, 0, STEP), C.sand)
		payline.AnchorPoint, payline.Position = Vector2.new(0, 0.5), UDim2.fromScale(0, 0.5)
		Style.round(payline, 8)
		local numbers = {}
		for i = 1, 3 do
			local n = label(inside, "", 36, C.ink, UDim2.new(1, 0, 0, STEP))
			n.AnchorPoint, n.ZIndex = Vector2.new(0, 0.5), 2
			Style.outline(n)
			numbers[i] = n
		end
		local start = math.random(0, 14)
		local s: Slot = {
			stat = stat,
			value = value,
			from = start,
			to = value + 15 * math.ceil((start + 24 - value) / 15),
			stopAt = 0,
			numbers = numbers,
			frame = frame,
			scale = scale,
		}
		if value > StationConfig.BASE_MAX and jackpot == nil then
			jackpot = s
		else
			s.stopAt = statsAt + FIRST_STOP + order * NEXT_STOP
			order += 1
		end
		slots[k] = s
	end
	local lastStop = if order > 0 then statsAt + FIRST_STOP + (order - 1) * NEXT_STOP else landAt + SETTLE
	local jackpotAt = math.huge
	if jackpot then
		jackpotAt = lastStop + JACKPOT_AFTER
		jackpot.stopAt = jackpotAt
		local d = jackpotAt - statsAt
		jackpot.to = math.floor(jackpot.from + 14 * d + 5 * d * d) -- where its spin (below) is when it stops
	end
	local doneAt = if jackpot then jackpotAt + JACKPOT_SHOW else lastStop + 0.7

	-- a coat: one more drawer drops under the stats, with a strip of every coat (the animal wearing each, the
	-- commonest first, so the card past the winner is a rarer one) that lands on its coat, then what it does
	local coatOpenAt, coatLandAt = math.huge, math.huge
	local coatDrawer = Instance.new("Frame")
	coatDrawer.BackgroundTransparency, coatDrawer.ClipsDescendants = 1, true
	coatDrawer.Position, coatDrawer.Size = UDim2.fromOffset(0, full), UDim2.fromOffset(W, 0)
	coatDrawer.Parent = panel
	local coatSays = label(coatDrawer, "", 18, C.text, UDim2.new(1, -40, 0, 26))
	coatSays.Position, coatSays.TextTransparency = UDim2.fromOffset(20, 16 + STRIP_H + 8), 1
	local coats: Strip? = nil
	if worn then
		coatOpenAt = doneAt
		coatLandAt = coatOpenAt + OPENING + COAT_FROM + COAT_SPIN
		doneAt = coatLandAt + SETTLE + COAT_READ
		local coatSeam = Style.frame(coatDrawer, UDim2.new(1, -48, 0, 3), C.cardHi)
		coatSeam.Position = UDim2.fromOffset(24, 0)
		local coatWindow = band(coatDrawer, 16)
		local rounds = {}
		for k = #StationConfig.COATS, 1, -1 do
			table.insert(rounds, StationConfig.COATS[k])
		end
		local win = COAT_ROUNDS * #rounds + (table.find(rounds, worn) or 1)
		local asset = StationRules.assetOf(a.s, a.v)
		local list: { Card } = {}
		for k = 1, win + 3 do
			local c = rounds[(k - 1) % #rounds + 1]
			local hue = Style.COAT[c.id] -- nil for the rainbow coats: the rainbow texture and a rainbow card
			list[k] = card(coatWindow, asset, {
				word = c.name,
				colour = hue or WHITE,
				rainbow = hue == nil,
				tint = hue,
				colours = if hue then nil else App.RAINBOW,
			})
		end
		list[win].frame.ZIndex = 2
		coats = {
			cards = list,
			win = win,
			at = coatOpenAt + OPENING + COAT_FROM,
			length = COAT_SPIN,
			from = 3 * PITCH,
			to = (win - 1) * PITCH,
			land = (math.random() * 0.8 - 0.4) * CARD.X,
			under = -1,
		}
		coatSays.Text = coatLine(worn, egg)
	end

	-- the jackpot's moment, over the panel: the crest with its 70, gold rays and a shower of coins
	local middle = Vector2.new(STAGE.X / 2, top + full / 2)
	local crestLayer = Instance.new("Frame")
	crestLayer.BackgroundTransparency, crestLayer.Size, crestLayer.Visible = 1, UDim2.fromScale(1, 1), false
	crestLayer.ZIndex = 20
	crestLayer.Parent = holder
	local crestShade = Instance.new("Frame")
	crestShade.BackgroundColor3, crestShade.BorderSizePixel, crestShade.ZIndex = Color3.fromRGB(40, 25, 10), 0, 20
	crestShade.Size, crestShade.Position = UDim2.new(1, 400, 1, 400), UDim2.fromOffset(-200, -200)
	crestShade.Parent = crestLayer
	local rays = image(crestLayer, "hatch_burst", UDim2.fromOffset(640, 640), 21)
	rays.AnchorPoint, rays.Position, rays.ImageColor3 =
		Vector2.new(0.5, 0.5), UDim2.fromOffset(middle.X, middle.Y), GOLD
	local crest = image(crestLayer, "hatch_jackpot", UDim2.fromOffset(300, 301), 22)
	crest.AnchorPoint, crest.Position = Vector2.new(0.5, 0.5), UDim2.fromOffset(middle.X, middle.Y)
	local crestScale = Instance.new("UIScale")
	crestScale.Parent = crest
	local seventy = label(crest, tostring(StationConfig.STAR_FROM), 92, Color3.fromRGB(255, 250, 225), UDim2.new())
	seventy.AnchorPoint, seventy.Size, seventy.ZIndex = Vector2.new(0.5, 0.5), UDim2.fromScale(0.4, 0.3), 23
	seventy.Position = UDim2.fromScale(CREST_MEDAL.X, CREST_MEDAL.Y)
	local seventyStroke = Instance.new("UIStroke")
	seventyStroke.Color, seventyStroke.Thickness = Color3.fromRGB(150, 70, 0), 6
	seventyStroke.Parent = seventy
	local jackWord = label(crestLayer, "JACKPOT!", 64, GOLD, UDim2.fromOffset(700, 76))
	jackWord.AnchorPoint, jackWord.Position, jackWord.ZIndex =
		Vector2.new(0.5, 0.5), UDim2.fromOffset(middle.X, middle.Y - 196), 24
	local jackStroke = Instance.new("UIStroke")
	jackStroke.Color, jackStroke.Thickness = C.ink, 5
	jackStroke.Parent = jackWord
	local jackLine = label(
		crestLayer,
		if jackpot
			then `{STAT_NAME[jackpot.stat] or jackpot.stat} hatched at level {jackpot.value}  ·  1 in {Format.commas(
				StationRules.PPM // StationConfig.JACKPOT_PPM
			)} hatches`
			else "",
		22,
		WHITE,
		UDim2.fromOffset(800, 30)
	)
	jackLine.AnchorPoint, jackLine.Position, jackLine.ZIndex =
		Vector2.new(0.5, 0.5), UDim2.fromOffset(middle.X, middle.Y + 182), 24
	Style.outline(jackLine)
	local coins: { { img: ImageLabel, vx: number, vy: number, spin: number, delay: number } } = {}
	for i = 1, 32 do
		local c = Instance.new("ImageLabel")
		c.BackgroundTransparency, c.Image, c.ZIndex = 1, Style.TOKEN.coins, 25
		c.AnchorPoint, c.Size = Vector2.new(0.5, 0.5), UDim2.fromOffset(28 + (i % 4) * 6, 28 + (i % 4) * 6)
		c.Visible = false
		c.Parent = crestLayer
		local angle = math.random() * math.pi * 2
		table.insert(coins, {
			img = c,
			vx = math.cos(angle) * (240 + math.random() * 380),
			vy = -240 - math.random() * 480,
			spin = (math.random() - 0.5) * 900,
			delay = math.random() * 0.8,
		})
	end

	-- the buttons, under the panel at the end
	local row = Instance.new("Frame")
	row.BackgroundTransparency, row.AnchorPoint, row.Visible = 1, Vector2.new(0.5, 0), false
	row.Size, row.ZIndex = UDim2.fromOffset(W, ROW_H), 30
	row.Parent = holder
	local rowList = Style.list(row, 14, true)
	rowList.HorizontalAlignment, rowList.VerticalAlignment =
		Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center
	-- the scene does not close by itself while the pointer is on its buttons (QA sweep, PLAY-12), or while the row
	-- asks something (its `Hold` attribute: Hud.hatchChoice's "Who leaves?")
	local over = false
	row.MouseEnter:Connect(function()
		over = true
	end)
	row.MouseLeave:Connect(function()
		over = false
	end)

	-- the clock: Skip moves it on to the next moment (the jackpot, the coat landing; never past one), or to the end
	local started = os.clock()
	local skipped = 0
	local closing: number? = nil
	local playing: { Sound } = {}
	local function now(): number
		return os.clock() - started + skipped
	end
	local skip = Style.button(head, "Skip", function()
		local t = now()
		for _, target in { jackpotAt - 0.15, coatLandAt - 0.15, doneAt } do
			if target > t and target < math.huge then
				skipped += target - t
				for _, s in playing do
					s:Stop()
				end
				break
			end
		end
	end, "ghost", UDim2.fromOffset(96, 40))
	skip.AnchorPoint, skip.Position, skip.ZIndex = Vector2.new(1, 0.5), UDim2.new(1, -16, 0.5, 0), 2
	local function close()
		if closing == nil then
			closing = os.clock()
		end
	end

	-- sounds by time; a jump of the clock (Skip) plays none of the ones it passes
	local cues: { { at: number, name: string, speed: number? } } = {
		{ at = 0, name = "hatch_egg" },
		{ at = SPIN_FROM - 0.05, name = "hatch_spin" },
		{ at = landAt - 2.4, name = "hatch_riser" },
		{ at = landAt, name = "hatch_land" },
	}
	if big >= rank("epic") then
		table.insert(cues, { at = landAt + 0.05, name = "hatch_epic" })
	end
	if stats then
		table.insert(cues, { at = openAt, name = "tab" }) -- the menus' paper flick as the drawer opens
	end
	for _, s in slots do
		if s ~= jackpot then
			table.insert(cues, { at = s.stopAt, name = if s.value >= 13 then "hatch_high" else "hatch_stat" })
		end
	end
	if jackpot then
		table.insert(cues, { at = jackpotAt - 2.3, name = "hatch_riser", speed = 1.15 })
		table.insert(cues, { at = jackpotAt, name = "hatch_jackpot" })
	end
	if coats then
		table.insert(cues, { at = coatOpenAt, name = "tab" })
		table.insert(cues, { at = coats.at - 0.05, name = "hatch_spin" })
		table.insert(cues, { at = coatLandAt - 2.4, name = "hatch_riser" })
		table.insert(cues, { at = coatLandAt, name = "hatch_land" })
		table.insert(cues, { at = coatLandAt + 0.05, name = "hatch_epic" })
	end
	local before = -1
	local spare: { [string]: { ViewportFrame } } = {} -- the strips' spare pictures, by look (`roll`)
	local buttonsShown = false

	while true do
		RunService.RenderStepped:Wait()
		if gui.Parent == nil then
			break
		end
		local t = now()
		local jumped = t - before > 0.25 and before >= 0
		for _, cue in cues do
			if before < cue.at and cue.at <= t and not jumped then
				local s = Style.sound(cue.name, cue.speed)
				if s then
					table.insert(playing, s)
				end
			end
		end

		-- in and out
		local out = if closing then clamp01((os.clock() - closing) / 0.15) else 0
		pop.Scale = (0.9 + 0.1 * backOut(t / 0.3)) * (1 - 0.1 * out)
		shade.BackgroundTransparency = 1 - 0.45 * clamp01(t / 0.2) * (1 - out)
		if closing and out >= 1 then
			break
		end

		-- the card strips: the coat's once its drawer starts to drop
		roll(animals, t, jumped, spare)
		if coats and t >= coatOpenAt then
			roll(coats, t, jumped, spare)
		end
		resultPop.Scale = backOut((t - landAt - 0.1) / 0.4)
		name.Text = if t >= coatLandAt then StationTrade.nameOf(a) else plain

		-- the drawer slides open, the panel growing downwards with it
		local opened = if stats then 1 - (1 - clamp01((t - openAt) / OPENING)) ^ 3 else 0
		local dropped = 1 - (1 - clamp01((t - coatOpenAt) / OPENING)) ^ 3 -- and the coat's drawer under it
		local tall = SHORT + DRAWER * opened + COAT_DRAWER * dropped
		panel.Size = UDim2.fromOffset(W, tall)
		drawer.Size = UDim2.fromOffset(W, DRAWER * opened)
		coatDrawer.Size = UDim2.fromOffset(W, COAT_DRAWER * dropped)
		coatSays.TextTransparency = 1 - clamp01((t - coatLandAt - 0.1) / 0.3)
		row.Position = UDim2.fromOffset(STAGE.X / 2, top + tall + ROW_GAP)
		if coats and more ~= COAT_DRAWER * dropped then
			more = COAT_DRAWER * dropped
			resize()
		end

		-- the slot reels
		for _, s in slots do
			local p
			if t <= statsAt then
				p = s.from
			elseif s == jackpot and t < s.stopAt then -- faster and faster until its moment
				local d = t - statsAt
				p = s.from + 14 * d + 5 * d * d
			elseif t < s.stopAt then
				local u = (t - statsAt) / (s.stopAt - statsAt)
				p = s.from + (s.to - s.from) * (1 - (1 - u) ^ 3)
			else
				local w = clamp01((t - s.stopAt) / 0.3)
				p = s.to + 0.25 * math.sin(w * math.pi) * (1 - w)
			end
			local landed = t >= s.stopAt
			local mid = math.floor(p + 0.5)
			for i, n in s.numbers do
				local at = mid + i - 2
				local shown = if landed and i == 2 then s.value else (at - 1) % 15 + 1 -- the level itself (a 0 too)
				n.Text = if s.value > StationConfig.BASE_MAX and landed and i ~= 2 then "" else tostring(shown) -- a 70 stands alone
				local tint = numberColour(shown)
				n.TextColor3, n.TextStrokeTransparency = tint, if tint == C.ink then 1 else 0.2
				n.TextTransparency = 0.6 * clamp01(math.abs(at - p))
				n.Position = UDim2.new(0, 0, 0.5, (at - p) * STEP)
			end
			Style.paint(s.frame, if landed and s.value >= 10 then C.card:Lerp(numberColour(s.value), 0.25) else C.card)
			s.scale.Scale = 1 + (if landed then 0.1 * math.sin(clamp01((t - s.stopAt) / 0.35) * math.pi) else 0)
			s.frame.Rotation = if s == jackpot
					and not landed
					and t > lastStop -- it shakes as it waits
				then math.sin(t * 60) * 3 * clamp01((t - lastStop) / JACKPOT_AFTER)
				else 0
		end

		-- the jackpot
		local j = t - jackpotAt
		crestLayer.Visible = j > 0 and j < JACKPOT_SHOW
		if crestLayer.Visible then
			local gone = clamp01((j - (JACKPOT_SHOW - 0.5)) / 0.5)
			crestShade.BackgroundTransparency = 1 - 0.5 * clamp01(j / 0.3) * (1 - gone)
			crestScale.Scale = (1.8 - 0.8 * backOut(j / 0.45)) * (1 - gone)
			crest.ImageTransparency = 1 - clamp01(j / 0.15)
			rays.Rotation = j * 20
			rays.ImageTransparency = 0.3 + 0.7 * math.max(gone, 1 - clamp01(j / 0.3))
			jackWord.TextTransparency = 1 - clamp01((j - 0.3) / 0.2) * (1 - gone)
			jackStroke.Transparency = jackWord.TextTransparency
			jackLine.TextTransparency = 1 - clamp01((j - 0.7) / 0.3) * (1 - gone)
			jackLine.TextStrokeTransparency = math.max(0.25, jackLine.TextTransparency)
			for _, c in coins do
				local ct = j - c.delay
				c.img.Visible = ct > 0 and gone < 1
				if ct > 0 then
					c.img.Position = UDim2.fromOffset(middle.X + c.vx * ct, middle.Y + c.vy * ct + 700 * ct * ct)
					c.img.Rotation = c.spin * ct
				end
			end
		end
		local shake = if j > 0 and j < 0.6 then 8 * (1 - j / 0.6) else 0
		holder.Position = UDim2.fromOffset(
			if shake > 0 then (math.random() - 0.5) * 2 * shake else 0,
			if shake > 0 then (math.random() - 0.5) * 2 * shake else 0
		)

		-- the end: the choice, then it closes by itself
		skip.Visible = t < doneAt
		if t >= doneAt and not buttonsShown then
			buttonsShown = true
			row.Visible = true
			task.spawn(choice, row, close)
		end
		if t >= doneAt + CLOSE_AFTER and not over and not row:GetAttribute("Hold") then
			close()
		end
		before = t
	end
	for _, s in playing do
		s:Stop()
	end
	gui:Destroy()
end

return HatchSpin
