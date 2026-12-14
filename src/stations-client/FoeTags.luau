--!strict
-- What the plan does to each standing foe (the owner, 2026-12-13: "display projected damage so players know when
-- the enemies will be knocked out not just during the target picker screen"). Over its head: the share of its health
-- bar the plan takes, the figure, KO when that fells it, and on a desk what it is about to do and to whom. While the
-- camera is on an animal (`away`), the foes' tags give way to the same in a row under the stage pill (but not over
-- the target picker, whose tiles say it). Display only:
-- HudRumble works the figures out (RumbleRules.forecast).

local Players = game:GetService("Players")

local Style = require(script.Parent:WaitForChild("Style"))
local C, N = Style.C, Style.N

-- A line in a colour: an enemy type's mark, or a line of the battle's key (decision 0177).
export type Line = { text: string, colour: Color3 }
export type Tag = {
	name: string,
	mark: Line?, -- its enemy type
	model: Model,
	hp: number,
	maxHp: number,
	damage: number, -- every press Perfect
	ko: string?, -- "sure": Good presses fell it; "perfect": only Perfect ones do
	next: string?, -- "Slash → Lion"; a phone's "→ Lion"
}

local FoeTags = {}
local made: { Instance } = {}
local row: Frame? = nil
local heads: { BillboardGui } = {}
local cameraAway = false

function FoeTags.hide()
	for _, x in made do
		x:Destroy()
	end
	table.clear(made)
	table.clear(heads)
	row = nil
end

function FoeTags.away(away: boolean)
	cameraAway = away
	if row then
		row.Visible = away
	end
	for _, gui in heads do
		gui.Enabled = not away
	end
end

local function pill(parent: Instance, text: string, size: number, colour: Color3, ink: Color3): TextLabel
	local l = Style.chip(parent, text, colour, ink)
	l.TextSize, l.Size = size, UDim2.fromOffset(0, size + 8)
	return l
end

-- KO!, KO if only Perfect presses get there, the figure, or nothing.
local function verdict(t: Tag, long: boolean): (string?, Color3, Color3)
	if t.ko == "sure" then
		return "KO!", C.bad, Color3.new(1, 1, 1)
	elseif t.ko == "perfect" then
		return if long then "KO if perfect" else "KO?", C.gold, C.ink
	end
	return if t.damage > 0 then `-{t.damage}` else nil, C.sand, C.ink
end

-- A health bar's share the plan takes, in gold from where it would leave it to where it stands.
local function lost(back: Instance, t: Tag): Frame
	local now = math.clamp(t.hp / t.maxHp, 0, 1)
	local after = math.clamp((t.hp - t.damage) / t.maxHp, 0, 1)
	local f = Instance.new("Frame")
	f.Name, f.BorderSizePixel, f.ZIndex = "Projected", 0, 2
	f.BackgroundColor3 = N.gold
	f.Position, f.Size = UDim2.fromScale(after, 0), UDim2.fromScale(now - after, 1)
	f.Parent = back
	return f
end

local function over(t: Tag, hit: BasePart, small: boolean)
	-- on its health bar (Creatures')
	local bar = hit:FindFirstChild("HealthBar")
	local back = if bar then bar:FindFirstChildOfClass("Frame") else nil
	if back and t.damage > 0 then
		table.insert(made, lost(back, t))
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "FoeTag"
	gui.LightInfluence, gui.MaxDistance = 0, 500 -- (like the bar it stands on: nothing is between it and the camera)
	local tall = (if small then 26 + (if t.next then 19 else 0) else 54) + (if t.mark then 22 else 0)
	gui.Size = UDim2.fromOffset(if small then 116 else 190, tall)
	gui.SizeOffset = Vector2.new(0, 0.5) -- (standing on the point over the bar, not across it)
	gui.StudsOffset = Vector3.new(0, hit.Size.Y / 2 + 1.7, 0)
	gui.Adornee = hit
	local column = Instance.new("Frame")
	column.BackgroundTransparency, column.Size = 1, UDim2.fromScale(1, 1)
	column.Parent = gui
	local list = Style.list(column, 2)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	list.SortOrder = Enum.SortOrder.LayoutOrder
	if t.mark then
		pill(column, t.mark.text, if small then 11 else 12, t.mark.colour, C.ink).LayoutOrder = 0
	end
	local text, colour, ink = verdict(t, not small)
	if text then
		pill(column, text, (if small then 13 else 15) + (if t.ko == "sure" then 3 else 0), colour, ink).LayoutOrder = 1
	end
	if t.next then
		pill(column, t.next, if small then 11 else 12, C.ink, C.sand).LayoutOrder = 2
	end
	gui.Enabled = not cameraAway
	gui.Parent = hit
	table.insert(made, gui)
	table.insert(heads, gui)
end

local function card(parent: Frame, order: number, t: Tag, small: boolean)
	local f = Style.frame(parent, UDim2.fromOffset(if small then 92 else 170, if small then 34 else 46), C.sand)
	f.LayoutOrder = order
	Style.round(f, 10)
	Style.stroke(f, if t.mark then t.mark.colour else C.ink, if t.mark then 4 else 2)
	if not small then
		local name = Style.text(f, t.name, 13, C.ink, UDim2.new(1, -62, 0, 22))
		name.Position, name.TextWrapped, name.TextTruncate = UDim2.fromOffset(8, 4), false, Enum.TextTruncate.AtEnd
	end
	local text, colour, ink = verdict(t, false)
	if text then
		local badge = pill(f, text, 13, colour, ink)
		badge.AnchorPoint = if small then Vector2.new(0.5, 0) else Vector2.new(1, 0)
		badge.Position = if small then UDim2.new(0.5, 0, 0, 2) else UDim2.new(1, -5, 0, 4)
	end
	local back = Instance.new("Frame")
	back.BorderSizePixel, back.BackgroundColor3 = 0, C.ink
	back.Position, back.Size = UDim2.new(0, 7, 1, -12), UDim2.new(1, -14, 0, 7)
	back.Parent = f
	local fill = Instance.new("Frame")
	fill.BorderSizePixel, fill.BackgroundColor3 = 0, N.bad
	fill.Size = UDim2.fromScale(math.clamp(t.hp / t.maxHp, 0, 1), 1)
	fill.Parent = back
	if t.damage > 0 then
		lost(back, t)
	end
end

-- `key`: the lines that explain what is on screen, in the top bar's row on the right (the owner, 2026-12-14: "less
-- vertical and more horizontal"); a phone's in the half right of the stage pill, clear of the foes' tags.
function FoeTags.show(tags: { Tag }, small: boolean, parent: GuiObject, picking: boolean, key: { Line })
	FoeTags.hide()
	if #key > 0 then
		local k = Instance.new("Frame")
		k.Name, k.BackgroundTransparency, k.AutomaticSize = "BattleKey", 1, Enum.AutomaticSize.Y
		k.AnchorPoint = Vector2.new(1, 0)
		k.Position = UDim2.new(1, if small then -6 else -12, 0, if small then -44 else -46)
		-- (the top bar's own buttons are at its left; it wraps when they are many)
		k.Size = if small then UDim2.new(0.5, -110, 0, 0) else UDim2.new(1, -200, 0, 0)
		local across = Style.list(k, 6, true)
		across.SortOrder, across.HorizontalAlignment = Enum.SortOrder.LayoutOrder, Enum.HorizontalAlignment.Right
		across.Wraps = true
		for i, line in key do
			pill(k, line.text, if small then 11 else 13, line.colour, C.ink).LayoutOrder = i
		end
		k.Parent = parent
		table.insert(made, k)
	end
	local r: Frame? = nil
	if not picking then
		local f = Instance.new("Frame")
		f.Name, f.BackgroundTransparency, f.Visible = "FoeStrip", 1, cameraAway
		-- under the stage pill; a phone's long row also clears the owner's Admin button
		local long = #tags > 3 and Players.LocalPlayer:GetAttribute("Admin") == true
		f.AnchorPoint = Vector2.new(0.5, 0)
		f.Position = UDim2.new(0.5, 0, 0, if not small then 100 elseif long then 52 else 8)
		f.Size, f.AutomaticSize = UDim2.fromOffset(0, if small then 34 else 46), Enum.AutomaticSize.X
		local list = Style.list(f, 8, true)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		f.Parent = parent
		table.insert(made, f)
		r, row = f, f
	end
	for order, t in tags do
		if r then
			card(r, order, t, small)
		end
		local hit = t.model:FindFirstChild("Hit") :: BasePart?
		if hit then
			over(t, hit, small)
		end
	end
end

return FoeTags
