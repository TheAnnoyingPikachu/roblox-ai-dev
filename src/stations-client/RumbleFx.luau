--!strict
-- Rumble Turns' effects kit (STATION-257): flames, embers, bolts, cracks, shards, shakes, slams, big words, bursts,
-- rays and flashes for the score meter and the presses. Display only. Positions are fractions of the parent
-- unless a function says otherwise; sizes and speeds are design units (the HUD root's UIScale applies).
-- Everything is Frames, UIGradients and Roblox's own particle textures (client content, not uploads).
-- Every looping effect runs on one shared RenderStepped that disconnects when nothing is live, and each
-- effect drops out when its gui leaves the tree. Nothing here uses PressPops: it draws under the HUD.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local RumbleFx = {}

local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(58, 36, 18) -- Style.C.ink (required by Style's users; kept here so this has no Ui dependency)
local FONT = Enum.Font.FredokaOne

-- Built-in particle textures that render in UI (verified in Studio, 2026-12-06); tint with ImageColor3.
RumbleFx.TEX = {
	puff = "rbxasset://textures/particles/explosion01_core_main.dds", -- a fiery blob, already orange: tints go muddy
	smoke = "rbxasset://textures/particles/smoke_main.dds", -- a soft white puff: tints cleanly (flame bodies)
	glow = "rbxasset://textures/particles/explosion01_implosion_main.dds", -- a soft dot filling half the image
	ring = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	spark = "rbxasset://textures/particles/sparkles_main.dds", -- a 4-point star
}
local TEX = RumbleFx.TEX
local BURST_RAYS = "rbxassetid://80940059725191" -- Style.ICONS.hatch_burst

export type Flame = {
	count: number,
	low: number,
	high: number,
	core: Color3,
	tip: Color3,
	speed: number,
	base: number?, -- where the tongues stand, a fraction of the parent's height (0, its top edge, by default)
	clear: number?, -- how see-through the licks are (0 solid, the default)
	width: number?, -- the licks' width times this (1 by default; a phone's meter uses 0.6)
}
export type Flames = {
	set: (look: Flame?) -> (),
	scale: (k: number) -> (),
	freeze: (on: boolean) -> (),
	stop: () -> (),
}
export type Embers = { set: (perSecond: number, colour: Color3) -> (), stop: () -> () }
-- set: how many of the bolts strike (0 idles them, at most the count they were made with) and their edge
export type Bolts = { set: (count: number, edge: Color3) -> (), freeze: (on: boolean) -> (), stop: () -> () }
export type Words = {
	size: number,
	at: UDim2,
	top: Color3,
	bottom: Color3,
	mid: Color3?,
	sub: string?, -- white outlined line under the words
	ribbon: string?, -- a cream ribbon with ink words under them instead
	hold: number?,
	rot: number?,
}

-- One RenderStepped for every live effect. A step returns true when it is done.
type Step = (now: number, dt: number) -> boolean
local steps: { [Step]: boolean } = {}
local beat: RBXScriptConnection? = nil
local function run(step: Step)
	steps[step] = true
	if beat then
		return
	end
	beat = RunService.RenderStepped:Connect(function(dt: number)
		local now = os.clock()
		for s in steps do
			local ok, done = pcall(s, now, dt)
			if not ok then
				warn(`[RumbleFx] {done}`)
			end
			if not ok or done then
				steps[s] = nil
			end
		end
		if next(steps) == nil and beat then
			beat:Disconnect()
			beat = nil
		end
	end)
end
RumbleFx.run = run

-- True while every ancestor up to the ScreenGui is visible (an effect off screen costs nothing).
local function shown(gui: Instance): boolean
	local at: Instance? = gui
	while at do
		if at:IsA("GuiObject") then
			if not (at :: GuiObject).Visible then
				return false
			end
		elseif at:IsA("LayerCollector") then
			return (at :: LayerCollector).Enabled
		else
			return false
		end
		at = at.Parent
	end
	return false
end
RumbleFx.shown = shown

-- How many screen pixels a design unit is at `gui`: every UIScale from it up to the ScreenGui.
local function scaleOf(gui: Instance): number
	local s = 1
	local at: Instance? = gui
	while at and at:IsA("GuiBase2d") do
		local u = at:FindFirstChildOfClass("UIScale")
		if u then
			s *= u.Scale
		end
		at = at.Parent
	end
	return if s > 0 then s else 1
end

-- Cheap stateless dice: the same (i, j) always gives the same number in 0..1.
local function dice(i: number, j: number): number
	local h = math.sin(i * 12.9898 + j * 78.233) * 43758.5453
	return h - math.floor(h)
end

local function noise(x: number, y: number): number -- -1..1, math.noise stretched
	return math.clamp(math.noise(x, y) * 2, -1, 1)
end

local function tween(
	inst: Instance,
	seconds: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?,
	dir: Enum.EasingDirection?
)
	local t = TweenService:Create(
		inst,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
		goal
	)
	t:Play()
	return t
end

local function corner(inst: Instance, scale: number, offset: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale, offset)
	c.Parent = inst
end

local function image(parent: Instance, tex: string, colour: Color3, z: number): ImageLabel
	local i = Instance.new("ImageLabel")
	i.BackgroundTransparency = 1
	i.AnchorPoint = Vector2.new(0.5, 0.5)
	i.Image = tex
	i.ImageColor3 = colour
	i.ZIndex = z
	i.Parent = parent
	return i
end

-- A transparent frame the size of its parent: the holder of one effect.
local function layerIn(parent: Instance, name: string): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = UDim2.fromScale(1, 1)
	f.Parent = parent
	return f
end

-- Flames: rows of soft licks standing on the parent's top edge (or `look.base`), with tinted puffs rising
-- through them. A lick is the glow dot stretched tall with its lower half sunk behind what burns, so what
-- shows tapers to a point; each has a bright core. Put the parent behind what burns (a lower ZIndex).
function RumbleFx.flames(parent: GuiObject, look: Flame): Flames
	local holder = layerIn(parent, "Flames")
	local front: { ImageLabel } = {}
	local back: { ImageLabel } = {}
	local wide: { [ImageLabel]: number } = {} -- each lick's width and its fixed nudge off its slot
	local nudge: { [ImageLabel]: number } = {}
	local puffs: { ImageLabel } = {}
	local cur: Flame = look
	local k, frozen, on, phase, rise = 1, false, true, 0, 0

	local function tongue(into: { ImageLabel }, z: number)
		local i = #into + 1
		local f = image(holder, TEX.glow, WHITE, z)
		f.Name = "Tongue"
		f.AnchorPoint = Vector2.new(0.5, 0.75) -- the dot fills the middle half: 0.75 is its bottom
		local core = image(f, TEX.glow, WHITE, z)
		core.Name = "Core"
		core.AnchorPoint = Vector2.new(0.5, 0.75)
		core.Position = UDim2.fromScale(0.5, 0.75)
		core.Size = UDim2.fromScale(0.45, 0.6)
		wide[f] = 14 + 10 * dice(i, z)
		nudge[f] = (dice(i + 17, z) * 2 - 1) * 4
		into[i] = f
	end
	local function paint()
		local n, nb = cur.count, math.ceil(cur.count / 2)
		while #front < n do
			tongue(front, 3)
		end
		while #back < nb do
			tongue(back, 1)
		end
		while #puffs < n do
			local p = image(holder, TEX.smoke, WHITE, 2)
			p.AnchorPoint = Vector2.new(0.5, 0.75)
			table.insert(puffs, p)
		end
		local body, clear = cur.tip:Lerp(cur.core, 0.35), cur.clear or 0
		for i, f in front do
			f.Visible = i <= n
			f.ImageColor3, f.ImageTransparency = body, clear
			local core = f:FindFirstChild("Core") :: ImageLabel
			core.ImageColor3, core.ImageTransparency = cur.core, clear
		end
		for i, f in back do
			f.Visible = i <= nb
			f.ImageColor3, f.ImageTransparency = cur.tip, clear
			local core = f:FindFirstChild("Core") :: ImageLabel
			core.ImageColor3, core.ImageTransparency = body, clear
		end
		for i, p in puffs do
			p.Visible = i <= n
			p.ImageColor3 = cur.tip:Lerp(cur.core, 0.15)
		end
	end
	paint()

	local function draw()
		local n, nb = cur.count, math.ceil(cur.count / 2)
		local base = cur.base or 0
		local sink = math.min(14, cur.low * 0.4) -- the rounded bases stay behind what burns
		local span = cur.high - cur.low
		local w, clear = cur.width or 1, cur.clear or 0
		for i = 1, n do
			local f = front[i]
			local h = (cur.low + span * (0.5 + 0.5 * noise(i * 1.7, phase))) * k
			f.Position = UDim2.new((i - 0.5) / n, (nudge[f] + 3 * noise(i * 1.7 + 7.3, phase * 0.7)) * w, base, sink)
			f.Size = UDim2.fromOffset(wide[f] * 3.2 * w, h * 2)
			f.Rotation = 8 * noise(i * 1.7 + 3.1, phase * 0.8)
		end
		for i = 1, nb do
			local f = back[i]
			local h = (cur.low + span * (0.5 + 0.5 * noise(i * 2.3 + 40, phase * 0.9))) * 1.3 * k
			f.Position = UDim2.new((i - 0.5) / nb + 0.5 / n, nudge[f] * w, base, sink)
			f.Size = UDim2.fromOffset(wide[f] * 4.4 * w, h * 2)
			f.Rotation = 6 * noise(i * 2.3 + 11, phase * 0.6)
		end
		for i = 1, n do -- each puff rises from its slot, swells and fades, then starts again somewhere near
			local p = puffs[i]
			local life = rise + i / n
			local a = life % 1
			local cycle = math.floor(life)
			local tall = cur.high * k
			local size = tall * (0.6 + 0.7 * a)
			p.Position = UDim2.new((i - 0.5 + (dice(i, cycle) - 0.5)) / n, 0, base, sink - tall * (0.1 + 0.9 * a))
			p.Size = UDim2.fromOffset(size, size)
			p.ImageTransparency = math.min(1, clear + 0.05 + 0.95 * a * a)
			p.Rotation = (dice(cycle, i) * 2 - 1) * 90 * a
		end
	end

	run(function(_now: number, dt: number): boolean
		if holder.Parent == nil then
			return true
		end
		if frozen or not holder.Visible or not shown(holder) then
			return false
		end
		phase += dt * cur.speed
		rise += dt * (1.1 + 0.12 * cur.speed)
		draw()
		return false
	end)

	return {
		set = function(l: Flame?)
			on = l ~= nil
			if l then
				cur = l
				paint()
			end
			holder.Visible = on and k > 0.01
		end,
		scale = function(s: number)
			k = math.max(0, s)
			holder.Visible = on and k > 0.01
		end,
		freeze = function(hold: boolean)
			frozen = hold
		end,
		stop = function()
			holder:Destroy()
		end,
	}
end

-- Embers (or `kind` "spark": white four-point sparks): soft dots rising out of the parent's box and fading.
function RumbleFx.embers(parent: GuiObject, perSecond: number, colour: Color3, kind: string?): Embers
	local holder = layerIn(parent, "Embers")
	local pool: { ImageLabel } = {}
	local rate, tint, clock = perSecond, colour, 0
	local LIFE = 0.9
	local tex = if kind == "spark" then TEX.spark else TEX.glow
	local function grow()
		local n = math.ceil(rate * LIFE)
		while #pool < n do
			table.insert(pool, image(holder, tex, tint, 2))
		end
		for i, p in pool do
			p.Visible = i <= n
			p.ImageColor3 = tint
		end
	end
	grow()
	run(function(_now: number, dt: number): boolean
		if holder.Parent == nil then
			return true
		end
		if rate <= 0 or not shown(holder) then
			return false
		end
		clock += dt
		local n = math.ceil(rate * LIFE)
		for i = 1, n do
			local p = pool[i]
			local life = clock / LIFE + i / n
			local a = life % 1
			local c = math.floor(life)
			local big = (if kind == "spark" then 9 else 12) * (0.6 + 0.6 * dice(i + 5, c)) * (1 - 0.5 * a)
			p.Position = UDim2.new(
				dice(i, c),
				math.sin((a + dice(c, i)) * 6) * 8,
				0.1 + 0.5 * dice(i + 31, c),
				-(36 + 44 * dice(i + 57, c)) * a
			)
			p.Size = UDim2.fromOffset(big, big)
			p.ImageTransparency = 0.05 + 0.95 * a ^ 1.6
			p.Rotation = if kind == "spark" then 180 * a else 0
		end
		return false
	end)
	return {
		set = function(r: number, c: Color3)
			rate, tint = r, c
			grow()
		end,
		stop = function()
			holder:Destroy()
		end,
	}
end

local function place(f: Frame, a: Vector2, b: Vector2, thick: number)
	local d = b - a
	local mid = (a + b) / 2
	f.Position = UDim2.fromOffset(mid.X, mid.Y)
	f.Size = UDim2.fromOffset(d.Magnitude + thick * 0.5, thick)
	f.Rotation = math.deg(math.atan2(d.Y, d.X))
end

-- A straight stroke from a to b (design units from the parent's top-left corner).
function RumbleFx.segment(parent: GuiObject, a: Vector2, b: Vector2, thick: number, colour: Color3): Frame
	local f = Instance.new("Frame")
	f.Name = "Segment"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundColor3 = colour
	f.BorderSizePixel = 0
	place(f, a, b, thick)
	f.Parent = parent
	return f
end

-- Lightning: `count` five-segment zig-zags regrown every `every` seconds, each lit 0.07-0.1 s. Along the
-- parent when it is a bar (over 5:1) or a tall one (over 3:1 tall, the meter's tube), from its top edge down
-- when it is neither (a screen).
function RumbleFx.bolts(parent: GuiObject, count: number, every: number, edge: Color3): Bolts
	local holder = layerIn(parent, "Bolts")
	local SEGS = 5
	local pool: { Frame } = {}
	for _ = 1, count * SEGS do
		local f = RumbleFx.segment(holder, Vector2.zero, Vector2.one, 3, WHITE)
		f.Visible = false
		local s = Instance.new("UIStroke")
		s.Color, s.Thickness = edge, 2
		s.Parent = f
		table.insert(pool, f)
	end
	local frozen, due, off, seed, live = false, 0, 0, 0, count
	local pts: { Vector2 } = table.create(SEGS + 1, Vector2.zero)
	run(function(now: number): boolean
		if holder.Parent == nil then
			return true
		end
		if frozen or live == 0 or not shown(holder) then
			return false
		end
		if now >= off then
			for _, f in pool do
				f.Visible = false
			end
		end
		if now < due then
			return false
		end
		seed += 1
		due, off = now + every, now + 0.07 + 0.03 * dice(seed, 3)
		local size = holder.AbsoluteSize / scaleOf(holder)
		local wide = size.X > size.Y * 5
		local tall = size.Y > size.X * 3
		for b = 0, live - 1 do
			local r = seed * 7 + b
			local a: Vector2, z: Vector2
			if wide then
				local x0 = dice(r, 1) * 0.35
				a = Vector2.new(size.X * x0, size.Y * (0.2 + 0.6 * dice(r, 2)))
				z = Vector2.new(size.X * (x0 + 0.35 + 0.3 * dice(r, 3)), size.Y * (0.2 + 0.6 * dice(r, 4)))
			elseif tall then -- the wide case on its side
				local y0 = dice(r, 1) * 0.35
				a = Vector2.new(size.X * (0.2 + 0.6 * dice(r, 2)), size.Y * y0)
				z = Vector2.new(size.X * (0.2 + 0.6 * dice(r, 4)), size.Y * (y0 + 0.35 + 0.3 * dice(r, 3)))
			else
				local x = size.X * dice(r, 1)
				a = Vector2.new(x, 0)
				z = Vector2.new(x + (dice(r, 3) - 0.5) * size.X * 0.3, size.Y * (0.6 + 0.4 * dice(r, 4)))
			end
			local d = z - a
			local across = Vector2.new(-d.Y, d.X).Unit
				* math.min(d.Magnitude * 0.16, if wide then size.Y * 0.4 elseif tall then size.X * 0.4 else 60)
			for i = 0, SEGS do
				local j = if i == 0 or i == SEGS then 0 else (dice(r, i + 10) * 2 - 1)
				pts[i + 1] = a + d * (i / SEGS) + across * j
			end
			for i = 1, SEGS do
				local f = pool[b * SEGS + i]
				place(f, pts[i], pts[i + 1], 3)
				f.Visible = true
			end
		end
		return false
	end)
	return {
		set = function(n: number, e: Color3)
			live = math.clamp(n, 0, count) -- the pool stays the size it was made: nothing is built mid-battle
			for i, f in pool do
				(f:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = e
				if i > live * SEGS then
					f.Visible = false
				end
			end
		end,
		freeze = function(on: boolean)
			frozen = on
		end,
		stop = function()
			holder:Destroy()
		end,
	}
end

-- Breaks `target` into `n` shards on `fx` (a full-size layer): they fly out from the target's rect, spin,
-- fall and fade, gone after 0.8 s.
function RumbleFx.shatter(target: GuiObject, fx: Frame, colours: { Color3 }, n: number)
	local s = scaleOf(fx)
	local at = (target.AbsolutePosition - fx.AbsolutePosition) / s
	local size = target.AbsoluteSize / s
	local centre = at + size / 2
	local shards: { Frame } = {}
	local from: { Vector2 } = {}
	local vel: { Vector2 } = {}
	local spin: { number } = {}
	local strokes: { UIStroke } = {}
	local rng = Random.new()
	for i = 1, n do
		local f = Instance.new("Frame")
		f.Name = "Shard"
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		local side = rng:NextNumber(6, 22)
		f.Size = if rng:NextNumber() < 0.4 then UDim2.fromOffset(side * 2, side) else UDim2.fromOffset(side, side)
		f.Rotation = rng:NextNumber(0, 360)
		f.BackgroundColor3 = colours[rng:NextInteger(1, #colours)]
		f.BorderSizePixel = 0
		f.ZIndex = 20
		corner(f, 0, 3)
		local st = Instance.new("UIStroke")
		st.Color, st.Thickness = INK, 2
		st.Parent = f
		local p = at + Vector2.new(rng:NextNumber() * size.X, rng:NextNumber() * size.Y)
		f.Position = UDim2.fromOffset(p.X, p.Y)
		f.Parent = fx
		shards[i], from[i], strokes[i] = f, p, st
		vel[i] = Vector2.new((p.X - centre.X) * 3 + rng:NextNumber(-120, 120), -rng:NextNumber(140, 380))
		spin[i] = rng:NextNumber(-540, 540)
	end
	local start = os.clock()
	run(function(now: number, dt: number): boolean
		local t = now - start
		if t >= 0.8 or fx.Parent == nil then
			for _, f in shards do
				f:Destroy()
			end
			return true
		end
		local fade = math.clamp((t - 0.35) / 0.4, 0, 1)
		for i, f in shards do
			local p, v = from[i], vel[i]
			f.Position = UDim2.fromOffset(p.X + v.X * t, p.Y + v.Y * t + 550 * t * t)
			f.Rotation += spin[i] * dt
			f.BackgroundTransparency = fade
			strokes[i].Transparency = fade
		end
		return false
	end)
end

-- Cracks of light across `parent` (`size` its design size; the meter's straining tube): `n` zig-zags split it one
-- after another over `seconds`, white with a `colour` glow that brightens, and are gone at its end (the burst).
function RumbleFx.cracks(parent: GuiObject, size: Vector2, n: number, seconds: number, colour: Color3)
	local holder = layerIn(parent, "Cracks")
	local rng = Random.new()
	local lines: { { Frame } } = {}
	local glows: { UIStroke } = {}
	for c = 1, n do
		local a: Vector2, z: Vector2
		if c % 3 == 0 then -- down from the cap
			local x = size.X * rng:NextNumber(0.25, 0.75)
			a = Vector2.new(x, 0)
			z = Vector2.new(x + rng:NextNumber(-0.3, 0.3) * size.X, rng:NextNumber(0.2, 0.45) * size.Y)
		else -- across the glass, from either side
			local y = size.Y * rng:NextNumber(0.05, 0.95)
			a = Vector2.new(if c % 2 == 0 then -2 else size.X + 2, y)
			z = Vector2.new(size.X - a.X, y + rng:NextNumber(-0.5, 0.5) * size.X)
		end
		local d = z - a
		local across = if d.Magnitude > 0 then Vector2.new(-d.Y, d.X).Unit * math.min(d.Magnitude * 0.15, 10) else d
		local line: { Frame } = {}
		local p = a
		for i = 1, 4 do
			local q = if i == 4 then z else a + d * (i / 4) + across * rng:NextNumber(-1, 1)
			local f = RumbleFx.segment(holder, p, q, 2, WHITE)
			f.Visible = false
			local s = Instance.new("UIStroke")
			s.Color, s.Thickness = colour, 2
			s.Parent = f
			table.insert(line, f)
			table.insert(glows, s)
			p = q
		end
		lines[c] = line
	end
	local start = os.clock()
	run(function(now: number): boolean
		local t = now - start
		if t >= seconds or holder.Parent == nil then
			holder:Destroy()
			return true
		end
		for c, line in lines do
			local lit = t >= seconds * (c - 1) / n
			for _, f in line do
				f.Visible = lit
			end
		end
		for _, s in glows do
			s.Transparency = 0.6 * (1 - t / seconds)
		end
		return false
	end)
end

-- A jitter of `gui`'s Position that decays (or, `build`, grows to `amp`); it ends where it started. A second shake
-- while one runs restarts it.
local shaking: { [GuiObject]: { base: UDim2, amp: number, start: number, seconds: number, build: boolean? } } = {}
function RumbleFx.shake(gui: GuiObject, amp: number, seconds: number, build: boolean?)
	local s = shaking[gui]
	if s then
		s.amp, s.start, s.seconds, s.build = amp, os.clock(), seconds, build
		return
	end
	local mine = { base = gui.Position, amp = amp, start = os.clock(), seconds = seconds, build = build }
	shaking[gui] = mine
	run(function(now: number): boolean
		local t = (now - mine.start) / mine.seconds
		if t >= 1 or gui.Parent == nil then
			gui.Position = mine.base
			shaking[gui] = nil
			return true
		end
		local a = mine.amp * (if mine.build then t else 1 - t)
		gui.Position = mine.base + UDim2.fromOffset((math.random() * 2 - 1) * a, (math.random() * 2 - 1) * a)
		return false
	end)
end

-- The UIScale that slams use (a button's own press scale when it has one: two UIScales on one gui clash).
local function scaler(gui: GuiObject): UIScale
	local s = gui:FindFirstChildOfClass("UIScale")
	if s == nil then
		local made = Instance.new("UIScale")
		made.Name = "Slam"
		made.Parent = gui
		return made
	end
	return s
end

-- `gui` lands from `from` times its size (and `rot` degrees) with a bounce.
function RumbleFx.slam(gui: GuiObject, from: number, seconds: number, rot: number?)
	local s = scaler(gui)
	s.Scale = from
	tween(s, seconds, { Scale = 1 }, Enum.EasingStyle.Back)
	if rot then
		gui.Rotation = rot
		tween(gui, seconds, { Rotation = 0 }, Enum.EasingStyle.Back)
	end
end

function RumbleFx.punch(gui: GuiObject, amount: number)
	RumbleFx.slam(gui, amount, 0.15)
end

-- Big words slammed in: gradient letters with a thick ink edge, an optional line or ribbon under them;
-- they hold, fade and are destroyed. TextSize stops at 100, so the words are drawn at 80 and scaled.
local BASE = 80
function RumbleFx.words(parent: GuiObject, text: string, o: Words): TextLabel
	local k = o.size / BASE
	local l = Instance.new("TextLabel")
	l.Name = "Words"
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Position = o.at
	l.AutomaticSize = Enum.AutomaticSize.XY
	l.Size = UDim2.fromOffset(0, 0)
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.Text = text
	l.TextSize = BASE
	l.TextColor3 = WHITE
	l.ZIndex = 40
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = if o.mid
		then ColorSequence.new({
			ColorSequenceKeypoint.new(0, o.top),
			ColorSequenceKeypoint.new(0.5, o.mid),
			ColorSequenceKeypoint.new(1, o.bottom),
		})
		else ColorSequence.new(o.top, o.bottom)
	g.Parent = l
	local edge = Instance.new("UIStroke")
	edge.Color, edge.Thickness = INK, 6 / k
	edge.Parent = l
	local fades: { Instance } = { l, edge }
	if o.sub or o.ribbon then
		local s = Instance.new("TextLabel")
		s.Name = "Sub"
		s.AnchorPoint = Vector2.new(0.5, 0)
		s.Position = UDim2.new(0.5, 0, 1, 2 / k)
		s.AutomaticSize = Enum.AutomaticSize.XY
		s.Size = UDim2.fromOffset(0, 0)
		s.Font = FONT
		s.TextSize = (if o.ribbon then 28 else 26) / k
		s.Text = (o.ribbon or o.sub) :: string
		s.ZIndex = 41
		local st = Instance.new("UIStroke")
		st.Color, st.Thickness = INK, 3 / k
		st.ApplyStrokeMode = if o.ribbon then Enum.ApplyStrokeMode.Border else Enum.ApplyStrokeMode.Contextual
		st.Parent = s
		if o.ribbon then
			s.TextColor3 = INK
			s.BackgroundColor3 = Color3.fromRGB(255, 243, 217) -- Style.C.sand
			s.BackgroundTransparency = 0
			corner(s, 0, 10 / k)
			local p = Instance.new("UIPadding")
			p.PaddingLeft, p.PaddingRight = UDim.new(0, 18 / k), UDim.new(0, 18 / k)
			p.PaddingTop, p.PaddingBottom = UDim.new(0, 4 / k), UDim.new(0, 4 / k)
			p.Parent = s
		else
			s.TextColor3 = WHITE
			s.BackgroundTransparency = 1
		end
		s.Parent = l
		table.insert(fades, s)
		table.insert(fades, st)
	end
	local scale = Instance.new("UIScale")
	scale.Scale = k * 2.2
	scale.Parent = l
	l.Rotation = o.rot or 0
	l.Parent = parent
	tween(scale, 0.35, { Scale = k }, Enum.EasingStyle.Back)
	tween(l, 0.35, { Rotation = 0 }, Enum.EasingStyle.Back)
	task.delay(0.35 + (o.hold or 0.8), function()
		if l.Parent == nil then
			return
		end
		for _, f in fades do
			if f:IsA("UIStroke") then
				tween(f, 0.3, { Transparency = 1 })
			elseif f:IsA("TextLabel") then
				tween(f, 0.3, { TextTransparency = 1, BackgroundTransparency = 1 })
			end
		end
		task.delay(0.32, function()
			l:Destroy()
		end)
	end)
	return l
end

-- A ring bursting out of `at` (a fraction of the parent) and `n` sparks flying off it.
function RumbleFx.burst(parent: GuiObject, at: UDim2, colour: Color3, n: number, size: number?)
	local d = size or 64
	local holder = Instance.new("Frame")
	holder.Name = "Burst"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = at
	holder.Size = UDim2.fromOffset(d, d)
	holder.ZIndex = 30
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(1, 1)
	ring.BackgroundTransparency = 1
	ring.ZIndex = 30
	corner(ring, 1, 0)
	local edge = Instance.new("UIStroke")
	edge.Color, edge.Thickness = colour, 4
	edge.Parent = ring
	ring.Parent = holder
	local wave = image(holder, TEX.ring, colour, 30)
	wave.Position = UDim2.fromScale(0.5, 0.5)
	wave.Size = UDim2.fromScale(0.8, 0.8)
	wave.ImageTransparency = 0.1
	holder.Parent = parent
	tween(ring, 0.4, { Size = UDim2.fromScale(3, 3) })
	tween(edge, 0.4, { Transparency = 1 })
	tween(wave, 0.45, { Size = UDim2.fromScale(3.6, 3.6), ImageTransparency = 1 })
	for i = 1, n do
		local a = (i / n + math.random() * 0.15) * math.pi * 2
		local far = d * (0.7 + math.random() * 0.8)
		local s = image(holder, TEX.spark, colour:Lerp(WHITE, 0.5), 31)
		s.Position = UDim2.fromScale(0.5, 0.5)
		s.Size = UDim2.fromOffset(14, 14)
		tween(s, 0.45, {
			Position = UDim2.new(0.5, math.cos(a) * far, 0.5, math.sin(a) * far),
			Size = UDim2.fromOffset(6, 6),
			ImageTransparency = 1,
			Rotation = 180,
		})
	end
	task.delay(0.5, function()
		holder:Destroy()
	end)
end

-- The hatch scene's burst of rays at the parent's middle: grows to 1.4, spins, fades, gone after `seconds`.
function RumbleFx.rays(parent: GuiObject, size: number, seconds: number, colour: Color3?)
	local r = image(parent, BURST_RAYS, colour or WHITE, parent.ZIndex)
	r.Name = "Rays"
	r.Position = UDim2.fromScale(0.5, 0.5)
	r.Size = UDim2.fromOffset(size, size)
	r.ScaleType = Enum.ScaleType.Fit
	local s = Instance.new("UIScale")
	s.Scale = 0
	s.Parent = r
	tween(s, seconds * 0.35, { Scale = 1.4 }, Enum.EasingStyle.Back)
	tween(r, seconds, { Rotation = 90 * seconds }, Enum.EasingStyle.Linear)
	task.delay(seconds * 0.45, function()
		if r.Parent then
			tween(r, seconds * 0.55, { ImageTransparency = 1 })
		end
	end)
	task.delay(seconds, function()
		r:Destroy()
	end)
end

-- A flash over all of `gui` (its corners kept), from `from` transparency to gone.
function RumbleFx.flash(gui: GuiObject, colour: Color3, from: number, seconds: number)
	local f = Instance.new("Frame")
	f.Name = "Flash"
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = colour
	f.BackgroundTransparency = from
	f.BorderSizePixel = 0
	f.ZIndex = 50
	local c = gui:FindFirstChildOfClass("UICorner")
	if c then
		c:Clone().Parent = f
	end
	f.Parent = gui
	tween(f, seconds, { BackgroundTransparency = 1 })
	task.delay(seconds, function()
		f:Destroy()
	end)
end

return RumbleFx
