--!strict
-- Power-attack flipbooks (decision 0162): an animal's ★, ★★ and ★★★ power attack as a short film, rendered free
-- in Blender from the animal's own model (outside the repo: sahara-guardian/cutscenes/powers.py) and uploaded
-- as sheets of 2 x 4 frames, each 512 x 214 (a 2.39:1 picture), on a 1024 x 856 image. A "clear" book has a
-- see-through background and plays over the battle, blurred and darkened behind it; a "domain" book brings
-- its own world and covers the screen. Rumble Turns plays one when a card fires (Flipbook.luau on the
-- client), and both sides time the turn by it: the server lands the card's hits at the book's impact frame
-- and waits for its end before the next event. The data below is written by cutscenes/gen_flipbooks.py.
-- Pure: no Roblox API calls.

local StationRules = require("./StationRules")

local PowerFlipbooks = {}

export type Book = {
	title: string,
	frames: number,
	fps: number,
	impact: number, -- the frame (0-based) the hit lands on; the film holds there `hold` frames (a hit-stop)
	hold: number,
	look: string, -- "clear" | "domain"
	sheets: { string }, -- image content ids, 8 frames each, in order
}

PowerFlipbooks.COLS, PowerFlipbooks.ROWS = 2, 4
PowerFlipbooks.CELL_W, PowerFlipbooks.CELL_H = 512, 214
PowerFlipbooks.TAIL = 0.35 -- seconds between a book's last frame and the next event
-- Where the animal's feet stand in a clear film's frame (fractions; measured on the Sun Lion's ★★ sheet), how
-- many times the animal's on-screen height a pinned film is, and the least and most of the screen's height.
PowerFlipbooks.PIN = { x = 0.2, y = 0.8, scale = 2.2, min = 0.28, max = 0.62 }

-- Each model's books by stars (assets as StationRules.assetOf names them). Coats share their animal's books.
local BOOKS: { [string]: { Book } } = {
	creature_rhino_lava_forge = { -- Lava Rhino
		{
			title = "Cinder Gore",
			frames = 48,
			fps = 24,
			impact = 19,
			hold = 3,
			look = "clear",
			sheets = {
				"rbxassetid://72508456493703",
				"rbxassetid://128615827674963",
				"rbxassetid://90048370908579",
				"rbxassetid://126925668216951",
				"rbxassetid://94500222515911",
				"rbxassetid://124778842891921",
			},
		},
		{
			title = "Magma Eruption",
			frames = 84,
			fps = 24,
			impact = 34,
			hold = 4,
			look = "clear",
			sheets = {
				"rbxassetid://74127403052566",
				"rbxassetid://129499119557594",
				"rbxassetid://84325646284049",
				"rbxassetid://112225201186093",
				"rbxassetid://99911950847790",
				"rbxassetid://84397024875518",
				"rbxassetid://92135779820869",
				"rbxassetid://70679365252324",
				"rbxassetid://102812876904092",
				"rbxassetid://128360375126700",
				"rbxassetid://114303072615586",
			},
		},
		{
			title = "Caldera Crash",
			frames = 144,
			fps = 24,
			impact = 82,
			hold = 5,
			look = "domain",
			sheets = {
				"rbxassetid://82852363418276",
				"rbxassetid://118813420685294",
				"rbxassetid://135157759210652",
				"rbxassetid://139083564314075",
				"rbxassetid://94631214563444",
				"rbxassetid://74010786228402",
				"rbxassetid://126089321281273",
				"rbxassetid://92661239808113",
				"rbxassetid://139245449920349",
				"rbxassetid://72419131587546",
				"rbxassetid://129182306539879",
				"rbxassetid://80667690372228",
				"rbxassetid://79849331348062",
				"rbxassetid://103927808120452",
				"rbxassetid://99836142704251",
				"rbxassetid://120695092949564",
				"rbxassetid://77993596173201",
				"rbxassetid://95453244217709",
			},
		},
	},
	creature_lion_sun_forge = { -- Sun Lion
		{
			title = "Solar Pounce",
			frames = 48,
			fps = 24,
			impact = 19,
			hold = 3,
			look = "clear",
			sheets = {
				"rbxassetid://87149867594177",
				"rbxassetid://77412732194441",
				"rbxassetid://77883164237492",
				"rbxassetid://137553097718611",
				"rbxassetid://89086889022192",
				"rbxassetid://83379442584228",
			},
		},
		{
			title = "Solar Flare",
			frames = 84,
			fps = 24,
			impact = 34,
			hold = 4,
			look = "clear",
			sheets = {
				"rbxassetid://81457868868989",
				"rbxassetid://111523768355868",
				"rbxassetid://89911914683874",
				"rbxassetid://88391801387316",
				"rbxassetid://93257220193453",
				"rbxassetid://79568158405299",
				"rbxassetid://75463371427683",
				"rbxassetid://85279581883388",
				"rbxassetid://119857012097218",
				"rbxassetid://107024242157941",
				"rbxassetid://94366557276461",
			},
		},
		{
			title = "Sunfall",
			frames = 144,
			fps = 24,
			impact = 82,
			hold = 5,
			look = "domain",
			sheets = {
				"rbxassetid://112936252864578",
				"rbxassetid://103545943038467",
				"rbxassetid://112300837715740",
				"rbxassetid://101554611786332",
				"rbxassetid://90025700665227",
				"rbxassetid://105041559380513",
				"rbxassetid://104576769229453",
				"rbxassetid://81146921566620",
				"rbxassetid://107671465646892",
				"rbxassetid://136590512625065",
				"rbxassetid://79850105784923",
				"rbxassetid://114857266626130",
				"rbxassetid://122138559693229",
				"rbxassetid://77210687783646",
				"rbxassetid://75918131580109",
				"rbxassetid://82554541588732",
				"rbxassetid://132211921037108",
				"rbxassetid://136800611553810",
			},
		},
	},
	creature_flamingo_phoenix_forge = { -- Phoenix Flamingo
		{
			title = "Flame Quills",
			frames = 48,
			fps = 24,
			impact = 19,
			hold = 3,
			look = "clear",
			sheets = {
				"rbxassetid://117917860150449",
				"rbxassetid://116809037353800",
				"rbxassetid://104188409743863",
				"rbxassetid://129686609108835",
				"rbxassetid://114133995342633",
				"rbxassetid://124968046117322",
			},
		},
		{
			title = "Firebird",
			frames = 84,
			fps = 24,
			impact = 34,
			hold = 4,
			look = "clear",
			sheets = {
				"rbxassetid://124735631232306",
				"rbxassetid://103900733305706",
				"rbxassetid://86621860556194",
				"rbxassetid://77139184947930",
				"rbxassetid://121291012776683",
				"rbxassetid://99184079076105",
				"rbxassetid://121870378863902",
				"rbxassetid://130830479194264",
				"rbxassetid://139391190638705",
				"rbxassetid://132909416514085",
				"rbxassetid://75014742745311",
			},
		},
		{
			title = "Rebirth",
			frames = 144,
			fps = 24,
			impact = 82,
			hold = 5,
			look = "domain",
			sheets = {
				"rbxassetid://95193379117992",
				"rbxassetid://115951276063379",
				"rbxassetid://130070093290133",
				"rbxassetid://85400442543246",
				"rbxassetid://86017480300502",
				"rbxassetid://131647909446848",
				"rbxassetid://70542378682196",
				"rbxassetid://121924966784644",
				"rbxassetid://101889642295898",
				"rbxassetid://82714234925400",
				"rbxassetid://132597799016929",
				"rbxassetid://99641046363502",
				"rbxassetid://118866931477094",
				"rbxassetid://140232478838479",
				"rbxassetid://113892420061990",
				"rbxassetid://119449826059995",
				"rbxassetid://117763474780022",
				"rbxassetid://136232711870503",
			},
		},
	},
}
PowerFlipbooks.BOOKS = BOOKS

-- The book for the `stars` power attack of species `s` (version `v`), or nil when it has none.
function PowerFlipbooks.of(s: string, v: string?, stars: number): Book?
	local set = BOOKS[StationRules.assetOf(s, v)]
	return if set then set[stars] else nil
end

-- Seconds from a book's start to its hit, and from its hit to the next event.
function PowerFlipbooks.timing(book: Book): (number, number)
	local hit = book.impact / book.fps
	return hit, book.frames / book.fps - hit + PowerFlipbooks.TAIL
end

-- A pinned film's rect as fractions of a `w` x `h` screen (centre x, centre y, width, height): the frame's PIN
-- point on the animal's feet (`feetX`, `feetY` in pixels), PIN.scale times its height `tall` (PIN.min to PIN.max
-- of the screen), the cell's shape kept even when the screen is too narrow for it, and all of it on the screen.
function PowerFlipbooks.pin(
	feetX: number,
	feetY: number,
	tall: number,
	w: number,
	h: number
): (number, number, number, number)
	local p, aspect = PowerFlipbooks.PIN, PowerFlipbooks.CELL_W / PowerFlipbooks.CELL_H
	local fh = math.clamp(tall / h * p.scale, p.min, p.max)
	local fw = fh * h * aspect / w
	if fw > 1 then
		fw, fh = 1, w / aspect / h
	end
	local cx = math.clamp(feetX / w + (0.5 - p.x) * fw, fw / 2, 1 - fw / 2)
	local cy = math.clamp(feetY / h + (0.5 - p.y) * fh, fh / 2, 1 - fh / 2)
	return cx, cy, fw, fh
end

-- Frame `f` (0-based): its sheet (1-based) and its cell's top left on that sheet, in pixels.
function PowerFlipbooks.cell(f: number): (number, number, number)
	local per = PowerFlipbooks.COLS * PowerFlipbooks.ROWS
	local k = f % per
	return f // per + 1,
		(k % PowerFlipbooks.COLS) * PowerFlipbooks.CELL_W,
		(k // PowerFlipbooks.COLS) * PowerFlipbooks.CELL_H
end

return PowerFlipbooks
