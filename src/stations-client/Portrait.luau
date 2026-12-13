--!strict
-- Animal portraits (decision 0044): a small picture frame showing a creature's model, from a still
-- copy the server publishes in ReplicatedStorage.Portraits (Creatures.publishPortraits). Client
-- only, display only. A frame shows a plain placeholder until its model has arrived.
--
-- Picture frames cost a little every frame they are visible, so a list of portraits inside a
-- scrolling frame calls Portrait.cull to hide the ones scrolled out of sight.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StationAssets = require(Shared:WaitForChild("StationAssets"))
local UiLayout = require(Shared:WaitForChild("UiLayout"))

local Portrait = {}

local FOV = 26
local LOOK = Vector3.new(0.62, 0.22, -0.75).Unit -- from the front, a little to the right and above

-- coat: the coat it wears, whose texture the server leaves on the copy as "Coat_<id>". `true` is the rainbow coat
-- of a save from before coats.
-- centre: framed on what the camera sees of it (its visible parts), not the size its asset lists, so a long neck,
-- tail or tusks sit in the middle and it fills the picture (the hatch cards)
export type Options = {
	size: UDim2?,
	background: Color3?,
	tint: Color3?,
	silhouette: Color3?,
	zoom: number?,
	coat: (string | boolean)?,
	centre: boolean?,
}

local CORNERS = {}
for i = 0, 7 do
	table.insert(CORNERS, Vector3.new(i % 2 * 2 - 1, (i // 2) % 2 * 2 - 1, (i // 4) * 2 - 1))
end

-- The middle of `model`'s visible parts as seen from direction `look`, and how far back along it a camera must
-- stand for them to fill a square picture.
local function frameOn(model: Model, look: Vector3): (Vector3, number)
	local eye = CFrame.lookAt(Vector3.zero, -look) -- the camera's axes: X right, Y up, Z towards it
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			for _, corner in CORNERS do
				local at = eye:PointToObjectSpace(d.CFrame * (d.Size / 2 * corner))
				lo, hi = lo:Min(at), hi:Max(at)
			end
		end
	end
	local half = math.max(hi.X - lo.X, hi.Y - lo.Y) / 2 * 1.04 -- a little room round it
	-- back by a quarter of its depth for the parts nearer the camera, which look bigger (fitted by eye in Studio)
	return eye:PointToWorldSpace((lo + hi) / 2), half / math.tan(math.rad(FOV / 2)) + (hi.Z - lo.Z) / 4
end

-- What a coat's glowing pieces take in a picture; rainbow and prismatic take every colour.
local GLOW: { [string]: Color3 } = {
	ember = Color3.fromRGB(255, 130, 30),
	frost = Color3.fromRGB(170, 230, 255),
	storm = Color3.fromRGB(255, 240, 120),
	obsidian = Color3.fromRGB(190, 90, 255),
	verdant = Color3.fromRGB(150, 240, 90),
	gilded = Color3.fromRGB(255, 200, 60),
	spectral = Color3.fromRGB(150, 255, 225),
	galaxy = Color3.fromRGB(110, 160, 255),
}

local function fill(view: ViewportFrame, source: Model, asset: string, options: Options)
	local entry = StationAssets[asset]
	if entry == nil or source.PrimaryPart == nil then
		return
	end
	local model = source:Clone()
	local id = if options.coat == true then "rainbow" else options.coat
	local texture = if type(id) == "string" then source:GetAttribute(`Coat_{id}`) else nil
	if type(texture) == "string" then
		for i, d in model:GetDescendants() do
			if d:IsA("MeshPart") and d.Material == Enum.Material.Neon then
				local glow = GLOW[id :: string]
				d.Color = if glow then glow else Color3.fromHSV(i * 0.21 % 1, 0.8, 1)
			elseif d:IsA("MeshPart") then
				d.TextureID = texture
			end
		end
	end
	if options.tint then -- a foe's colour (its StationConfig tint): over its texture, glow untouched
		for _, d in model:GetDescendants() do
			if d:IsA("MeshPart") and d.Material ~= Enum.Material.Neon then
				d.Color = options.tint
			end
		end
	end
	if options.silhouette then -- the Seen tab (decision 0118): one flat colour, no texture, no glow
		for _, d in model:GetDescendants() do
			if d:IsA("MeshPart") then
				d.Color, d.TextureID, d.Material = options.silhouette, "", Enum.Material.SmoothPlastic
			elseif d:IsA("BasePart") then
				d.Color, d.Material = options.silhouette, Enum.Material.SmoothPlastic
			elseif d:IsA("SurfaceAppearance") or d:IsA("Decal") or d:IsA("Texture") then
				d:Destroy()
			end
		end
	end
	model.Parent = view
	local root = (model.PrimaryPart :: BasePart).CFrame -- faces the way the creature does (-Z)
	local look = root:VectorToWorldSpace(LOOK)
	local middle, away = root * Vector3.new(0, entry.size[2] * 0.5, 0), UiLayout.frameDistance(entry.size, FOV)
	if options.centre then
		middle, away = frameOn(model, look)
	end
	away *= options.zoom or 1
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	camera.CFrame = CFrame.lookAt(middle + look * away, middle)
	camera.Parent = view
	view.CurrentCamera = camera
	for _, d in view:GetChildren() do
		if d:IsA("TextLabel") then
			d:Destroy()
		end
	end
end

-- A portrait of asset `asset` (an uploaded model name such as "creature_lion" or "foe_knight").
function Portrait.new(parent: Instance, asset: string, options: Options?): ViewportFrame
	local o = options or {}
	local view = Instance.new("ViewportFrame")
	view.Size = o.size or UDim2.fromOffset(88, 88)
	view.BackgroundColor3 = o.background or Color3.fromRGB(30, 27, 48)
	view.BorderSizePixel = 0
	view.Ambient = Color3.fromRGB(170, 170, 185)
	view.LightColor = Color3.fromRGB(255, 244, 228)
	view.LightDirection = Vector3.new(-0.6, -1, -0.5)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = view
	local wait = Instance.new("TextLabel") -- until the model is there
	wait.Size, wait.BackgroundTransparency, wait.Text = UDim2.fromScale(1, 1), 1, "..."
	wait.TextColor3, wait.TextSize, wait.Font = Color3.fromRGB(150, 145, 180), 22, Enum.Font.FredokaOne
	wait.Parent = view
	view.Parent = parent

	local folder = ReplicatedStorage:FindFirstChild("Portraits")
	local source = folder and folder:FindFirstChild(asset)
	if source then
		fill(view, source :: Model, asset, o)
	else
		task.spawn(function()
			local f = ReplicatedStorage:WaitForChild("Portraits", 60)
			local m = f and f:WaitForChild(asset, 60)
			if m and view.Parent then
				fill(view, m :: Model, asset, o)
			end
		end)
	end
	return view
end

-- Show only the portraits inside `scroller` that are inside its window; hide the rest.
function Portrait.cull(scroller: ScrollingFrame)
	local top = scroller.AbsolutePosition.Y
	local bottom = top + scroller.AbsoluteSize.Y
	for _, d in scroller:GetDescendants() do
		if d:IsA("ViewportFrame") then
			local y = d.AbsolutePosition.Y
			d.Visible = y + d.AbsoluteSize.Y > top - 40 and y < bottom + 40
		end
	end
end

-- Keep `scroller`'s portraits culled as it scrolls, resizes and fills.
function Portrait.keepCulled(scroller: ScrollingFrame)
	local queued = false
	local function soon()
		if queued then
			return
		end
		queued = true
		task.defer(function()
			queued = false
			Portrait.cull(scroller)
		end)
	end
	scroller:GetPropertyChangedSignal("CanvasPosition"):Connect(soon)
	scroller:GetPropertyChangedSignal("AbsoluteSize"):Connect(soon)
	scroller:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(soon)
	scroller.DescendantAdded:Connect(function(d)
		if d:IsA("ViewportFrame") then
			soon()
		end
	end)
end

return Portrait
