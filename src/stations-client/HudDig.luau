--!strict
-- The Fossil Dig's screen (decision 0180): the pit, three tools and what has come up. The dig is the server's
-- (`DigRules`): this asks to dig a square (`dig_cell`) and draws what it is told. It uses the minigames' window.
-- One part of the HUD: Hud.client.luau loads the parts in order, and HudApp holds what they share.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local DigRules = require(Shared:WaitForChild("DigRules"))
local Style = require(script.Parent:WaitForChild("Style"))
local GameArt = require(script.Parent:WaitForChild("GameArt"))
local App: any = require(script.Parent:WaitForChild("HudApp"))
local C = App.C
local Hud = App.Hud
local send = App.send
local window = App.gameWindow

local HEADING = "Fossil Dig"
local CELL = 62
local GX, GY = (window.W - DigRules.W * CELL) // 2, (window.H - DigRules.H * CELL) // 2
local DIRT = { Color3.fromRGB(214, 168, 100), Color3.fromRGB(148, 100, 56) } -- one layer left, two
local TOOLS = {
	{ id = "brush", name = "Brush", how = "1 dig, safe" },
	{ id = "pick", name = "Pick", how = "1 dig, cracks" },
	{ id = "hammer", name = "Hammer", how = "3 digs, a +" },
}

local tool = "brush"
local waiting = false -- one dig at a time: the next tap waits for the server's answer
local tiles: { TextButton } = {}
local chosen: { [string]: UIStroke } = {}
local found: TextLabel? = nil

local function pick(id: string)
	tool = id
	for name, stroke in chosen do
		stroke.Color, stroke.Thickness = if name == id then C.accent else C.ink, if name == id then 6 else 3
	end
end

local function build()
	window.open(HEADING, "bg_dig")
	table.clear(tiles)
	table.clear(chosen)
	local frame = Style.frame(window.field, UDim2.fromOffset(DigRules.W * CELL + 16, DigRules.H * CELL + 16), C.ink)
	frame.Position, frame.ZIndex = UDim2.fromOffset(GX - 8, GY - 8), 2
	Style.round(frame, 14)
	for i = 1, DigRules.W * DigRules.H do
		local tile = Instance.new("TextButton")
		tile.Name, tile.Text, tile.AutoButtonColor, tile.BorderSizePixel = `Square{i}`, "", true, 0
		tile.Size = UDim2.fromOffset(CELL - 4, CELL - 4)
		tile.Position = UDim2.fromOffset(GX + (i - 1) % DigRules.W * CELL + 2, GY + (i - 1) // DigRules.W * CELL + 2)
		tile.Font, tile.TextSize, tile.TextColor3, tile.ZIndex = Enum.Font.FredokaOne, 30, C.ink, 3
		tile.BackgroundColor3 = DIRT[2]
		Style.round(tile, 10)
		tile.Parent = window.field
		tile.Activated:Connect(function()
			if waiting then
				return
			end
			waiting = true
			Style.sound("press", if tool == "hammer" then 0.6 else 1.1)
			task.spawn(function()
				send("dig_cell", i, tool)
				waiting = false
			end)
		end)
		tiles[i] = tile
	end
	for k, t in TOOLS do
		local b = Instance.new("TextButton")
		b.Name, b.Text, b.AutoButtonColor, b.BorderSizePixel = t.id, "", true, 0
		b.Size, b.Position = UDim2.fromOffset(136, 112), UDim2.fromOffset(window.W - 150, 22 + (k - 1) * 122)
		b.BackgroundColor3, b.ZIndex = C.sand, 4
		Style.round(b, 14)
		local stroke = Style.stroke(b, C.ink, 3)
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		b.Parent = window.field
		local art = GameArt.image(b, t.id, 64)
		art.Position, art.ZIndex = UDim2.fromOffset(68, 38), 5
		local name = Style.text(b, t.name, 18, C.text, UDim2.fromOffset(136, 22))
		name.Position, name.TextXAlignment, name.ZIndex = UDim2.fromOffset(0, 68), Enum.TextXAlignment.Center, 5
		local how = Style.small(b, t.how, 13, C.text, UDim2.fromOffset(136, 18))
		how.Position, how.TextXAlignment, how.ZIndex = UDim2.fromOffset(0, 90), Enum.TextXAlignment.Center, 5
		b.Activated:Connect(function()
			pick(t.id)
		end)
		chosen[t.id] = stroke
	end
	local side = Style.panel(window.field, UDim2.fromOffset(136, 190))
	side.Position, side.ZIndex = UDim2.fromOffset(14, 22), 4
	local label = Style.text(side, "", 16, C.text, UDim2.fromOffset(120, 174))
	label.Position, label.ZIndex = UDim2.fromOffset(8, 8), 5
	label.TextXAlignment = Enum.TextXAlignment.Center
	found = label
	local tip = Style.panel(window.field, UDim2.fromOffset(136, 170))
	tip.Position, tip.ZIndex = UDim2.fromOffset(14, 220), 4
	local words = Style.small(
		tip,
		"A number counts the bones touching that square. Brush a peeking bone to keep it whole.",
		13,
		C.text,
		UDim2.fromOffset(120, 154)
	)
	words.Position, words.ZIndex = UDim2.fromOffset(8, 8), 5
	words.TextXAlignment = Enum.TextXAlignment.Center
	pick(tool)
end

local function draw(view: DigRules.View)
	for i, cell in view.cells do
		local tile = tiles[i]
		local old = tile:FindFirstChild("Bone")
		tile.BackgroundColor3 = DIRT[cell.layers] or Color3.fromRGB(240, 214, 160)
		tile.Text = if cell.near and cell.near > 0 then tostring(cell.near) else ""
		if cell.peek and old == nil then
			-- a corner of something under the last of the dirt
			local peek = Style.frame(tile, UDim2.fromOffset(20, 10), Color3.fromRGB(247, 238, 214))
			peek.Name, peek.Position, peek.Rotation, peek.ZIndex = "Bone", UDim2.fromOffset(24, 30), -25, 4
			Style.round(peek, 5)
			Style.stroke(peek, C.ink, 2)
		elseif cell.bone and (old == nil or not old:IsA("ImageLabel")) then
			if old then
				old:Destroy()
			end
			local bone = GameArt.image(tile, cell.bone, 54)
			bone.Name, bone.Position, bone.ZIndex = "Bone", UDim2.fromScale(0.5, 0.5), 4
			-- the two legs and two sets of ribs lie different ways
			bone.Rotation = if i % 2 == 0 then 0 else 90
			bone.Size = UDim2.fromOffset(10, 10)
			TweenService:Create(bone, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(54, 54) })
				:Play()
			if cell.cracked then
				bone.ImageColor3 = Color3.fromRGB(190, 150, 130)
				local crack = Style.text(tile, "cracked", 12, C.bad, UDim2.fromOffset(58, 14))
				crack.Position, crack.TextXAlignment, crack.ZIndex =
					UDim2.fromOffset(0, 42), Enum.TextXAlignment.Center, 5
				Style.outline(crack)
			end
			Style.sound(if cell.cracked then "denied" else "claim")
		end
	end
end

-- The "Dig" prompt on the open land.
function Hud.dig()
	send("dig_start") -- the server answers with the dig (Hud.digFx)
end

function Hud.digFx(payload: any)
	local view = payload.view :: DigRules.View
	if not window.isOpen(HEADING) then
		build()
	end
	draw(view)
	window.note(`Digs left: {view.digs}`)
	if found then
		found.Text =
			`Bones\n{view.found} / {#DigRules.BONES}\n\nWhole: {view.whole}\n\nDigs today:\n{payload.left} more`
	end
	if payload.coins > 0 then
		Style.toast(
			App.screen,
			`+{payload.coins} coins` .. if payload.samples > 0 then `, +{payload.samples} samples` else "",
			3,
			"good"
		)
	end
	if view.over or view.digs <= 0 then
		local words = if view.found >= #DigRules.BONES and view.whole == view.found
			then "The whole skeleton, not a crack on it!"
			else `{view.found} of {#DigRules.BONES} bones, {view.whole} of them whole.`
		window.card("Dig over", words, {
			{
				if payload.left > 0 then "Dig again" else "Done",
				function()
					window.close()
					if payload.left > 0 then
						Hud.dig()
					end
				end,
			},
		})
	end
end

return nil
