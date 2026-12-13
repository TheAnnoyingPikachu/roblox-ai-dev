--!strict
-- The minigames' pictures (decision 0180): ForgeGUI paintings, and the three dig tools drawn for the game, uploaded
-- with Studio's upload_image. The files are assets/stations/minigames; the register has them.

local ids = {
	bg_track = 138661267906106,
	bg_gym = 127081106724401,
	bg_pool = 128038392980753,
	bg_library = 73853534123157,
	bg_spring = 109376242830186,
	bg_guard = 103511742823362,
	bg_dig = 78754955338141,
	rock = 76332135975244,
	star = 81549083827176,
	boulder = 94965506782908,
	paw = 140396005374593,
	rune1 = 73015851674555,
	rune2 = 118091724661817,
	rune3 = 139091916417400,
	rune4 = 116594846387760,
	rune5 = 101394092797299,
	rune6 = 116817767525228,
	bubble_gold = 95656563435999,
	bubble_dark = 77135589302835,
	shield = 138059506020801,
	blow = 84141238136765,
	skull = 114684880972618,
	ribs = 99141154515753,
	leg = 123977196273923,
	brush = 92351675132046,
	pick = 121301397540228,
	hammer = 123799338350355,
}

local GameArt = {}

function GameArt.id(name: string): string
	return `rbxassetid://{(ids :: any)[name]}`
end

-- A picture `side` by `side` (or `tall`) in `parent`, centred on wherever its Position is put.
function GameArt.image(parent: Instance, name: string, side: number, tall: number?): ImageLabel
	local img = Instance.new("ImageLabel")
	img.Name = name
	img.BackgroundTransparency = 1
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Size = UDim2.fromOffset(side, tall or side)
	img.Image = GameArt.id(name)
	img.Parent = parent
	return img
end

return GameArt
