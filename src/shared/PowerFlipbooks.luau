--!strict
-- Power-attack flipbooks (decision 0162): an animal's ★, ★★ and ★★★ power attack as a short film, rendered free
-- in Blender from the animal's own model (outside the repo: sahara-guardian/cutscenes/powers.py) and uploaded
-- as sheets of 2 x 4 frames, each 512 x 214 (a 2.39:1 picture), on a 1024 x 856 image. A "clear" book has a
-- see-through background and plays over the battle, blurred and darkened behind it; a "domain" book brings
-- its own world and covers the screen. Rumble Turns plays one when a card fires (Flipbook.luau on the
-- client), and both sides time the turn by it: the server lands the card's hits at the book's impact frame
-- and waits for its end before the next event. The data below was written by cutscenes/gen_flipbooks.py; the
-- side-on books' (STATION-270) by cutscenes/patch_books.py, from powers.py's meta.json.
-- Pure: no Roblox API calls.

local StationRules = require("./StationRules")

local PowerFlipbooks = {}

export type Pin = { x: number, y: number, scale: number }
export type Book = {
	title: string,
	frames: number,
	fps: number,
	impact: number, -- the frame (0-based) the hit lands on; the film holds there `hold` frames (a hit-stop)
	hold: number,
	look: string, -- "clear" | "domain"
	-- a staged power attack (STATION-271): its animal performs the baked clip of this name over the battle in the
	-- film's place, at the film's timing (HudRumble); an animal without that clip plays the sheets
	stage: string?,
	-- a side-on film (STATION-270): how far ahead of its first frame's feet its hit lands, in the animal's heights,
	-- and its own PIN point and scale (each is framed to hold its whole attack)
	reach: number?,
	pin: Pin?,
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
			reach = 1.674,
			pin = { x = 0.284, y = 0.852, scale = 3.834 },
			sheets = {
				"rbxassetid://114467254626675",
				"rbxassetid://138050976728961",
				"rbxassetid://122201324352125",
				"rbxassetid://121136606484189",
				"rbxassetid://135143338625174",
				"rbxassetid://75474369276978",
			},
		},
		{
			title = "Magma Eruption",
			frames = 84,
			fps = 24,
			impact = 34,
			hold = 4,
			look = "clear",
			reach = 5.485,
			pin = { x = 0.214, y = 0.89, scale = 5.549 },
			sheets = {
				"rbxassetid://82983078464791",
				"rbxassetid://114527861238675",
				"rbxassetid://85077176813745",
				"rbxassetid://72918283961971",
				"rbxassetid://80907911760282",
				"rbxassetid://132496936113297",
				"rbxassetid://138487707399892",
				"rbxassetid://107201222517588",
				"rbxassetid://119505242737899",
				"rbxassetid://79337230855663",
				"rbxassetid://105811598351845",
			},
		},
		{
			title = "Caldera Crash",
			frames = 144,
			fps = 24,
			impact = 82,
			hold = 5,
			look = "clear",
			stage = "caldera",
			reach = 8.324,
			pin = { x = 0.145, y = 0.889, scale = 7.368 },
			sheets = {
				"rbxassetid://71121709705527",
				"rbxassetid://72372484951784",
				"rbxassetid://104630770129832",
				"rbxassetid://91276950666153",
				"rbxassetid://118588176173897",
				"rbxassetid://116171493259681",
				"rbxassetid://118231160788157",
				"rbxassetid://128694680120395",
				"rbxassetid://86584056859283",
				"rbxassetid://72703242169531",
				"rbxassetid://134271595943387",
				"rbxassetid://128108291670600",
				"rbxassetid://125903832555029",
				"rbxassetid://113989360409582",
				"rbxassetid://128270395587340",
				"rbxassetid://83927788752522",
				"rbxassetid://91436130168612",
				"rbxassetid://87371717496757",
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
			reach = 0.932,
			pin = { x = 0.414, y = 0.818, scale = 2.609 },
			sheets = {
				"rbxassetid://75365960163278",
				"rbxassetid://76636829216625",
				"rbxassetid://89532911356756",
				"rbxassetid://97130141857929",
				"rbxassetid://92901488033638",
				"rbxassetid://99743028989801",
			},
		},
		{
			title = "Solar Flare",
			frames = 84,
			fps = 24,
			impact = 34,
			hold = 4,
			look = "clear",
			reach = 4.915,
			pin = { x = 0.237, y = 0.899, scale = 5.216 },
			sheets = {
				"rbxassetid://132485664361196",
				"rbxassetid://126666372363620",
				"rbxassetid://71550502022490",
				"rbxassetid://119581866083808",
				"rbxassetid://122242829566377",
				"rbxassetid://101165941265717",
				"rbxassetid://101037888269326",
				"rbxassetid://122504247439360",
				"rbxassetid://76323962573673",
				"rbxassetid://117764924152010",
				"rbxassetid://110698639546373",
			},
		},
		{
			title = "Sunfall",
			frames = 144,
			fps = 24,
			impact = 82,
			hold = 5,
			look = "clear",
			reach = 7.13,
			pin = { x = 0.223, y = 0.9, scale = 5.995 },
			sheets = {
				"rbxassetid://75925148248427",
				"rbxassetid://134563814447502",
				"rbxassetid://122970809147975",
				"rbxassetid://79387685005551",
				"rbxassetid://105554778272586",
				"rbxassetid://87273207546089",
				"rbxassetid://95052464776487",
				"rbxassetid://124817290225062",
				"rbxassetid://108279207609555",
				"rbxassetid://99487020921628",
				"rbxassetid://115011790692928",
				"rbxassetid://77295774277679",
				"rbxassetid://126058742685616",
				"rbxassetid://92768990462407",
				"rbxassetid://129548228071968",
				"rbxassetid://101666021069483",
				"rbxassetid://79577896243634",
				"rbxassetid://125750238766391",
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
			reach = 1.291,
			pin = { x = 0.391, y = 0.798, scale = 2.218 },
			sheets = {
				"rbxassetid://136494515519276",
				"rbxassetid://77911297608015",
				"rbxassetid://103673064154211",
				"rbxassetid://97656433278045",
				"rbxassetid://131201909975047",
				"rbxassetid://116634547567507",
			},
		},
		{
			title = "Firebird",
			frames = 84,
			fps = 24,
			impact = 34,
			hold = 4,
			look = "clear",
			reach = 4.39,
			pin = { x = 0.2, y = 0.875, scale = 4.374 },
			sheets = {
				"rbxassetid://126034028304294",
				"rbxassetid://79998474455804",
				"rbxassetid://81959773795927",
				"rbxassetid://133003882127902",
				"rbxassetid://98154204978652",
				"rbxassetid://110303887578582",
				"rbxassetid://113563672769874",
				"rbxassetid://72581608410535",
				"rbxassetid://78952592809268",
				"rbxassetid://89342827304171",
				"rbxassetid://127242475273435",
			},
		},
		{
			title = "Rebirth",
			frames = 144,
			fps = 24,
			impact = 82,
			hold = 5,
			look = "clear",
			reach = 3.15,
			pin = { x = 0.209, y = 0.873, scale = 5.301 },
			sheets = {
				"rbxassetid://95564517119111",
				"rbxassetid://102633637938952",
				"rbxassetid://123419587876962",
				"rbxassetid://120699173036139",
				"rbxassetid://139261810248892",
				"rbxassetid://99305294244161",
				"rbxassetid://123825476809602",
				"rbxassetid://79427245864482",
				"rbxassetid://76903822344961",
				"rbxassetid://71783236530552",
				"rbxassetid://101297792300450",
				"rbxassetid://111717762964646",
				"rbxassetid://80328759599512",
				"rbxassetid://114918069245691",
				"rbxassetid://81096672736925",
				"rbxassetid://135659231920533",
				"rbxassetid://71559106790060",
				"rbxassetid://82283805131637",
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

-- A staged clip's beats (seconds; STATION-271): it charges from `go`, leaps at `leap` (`apex` of its heights high) and
-- lands on `land`, its book's impact; holds; hops home from `back` to `home` (`hop` high). `shakes`: the camera's
-- shakes, each { start, seconds, studs }. The clip (rigs/clipsets) is keyed to the same beats.
export type Stage = {
	go: number,
	leap: number,
	land: number,
	back: number,
	home: number,
	apex: number,
	hop: number,
	shakes: { { number } },
}
PowerFlipbooks.STAGES = {
	caldera = {
		go = 1.45,
		leap = 2.9,
		land = 82 / 24,
		back = 5.06,
		home = 5.54,
		apex = 1.1,
		hop = 0.9,
		shakes = { { 1.3, 0.4, 0.6 }, { 1.45, 1.45, 0.2 }, { 82 / 24, 0.7, 1.6 } },
	},
} :: { [string]: Stage }

-- Where a staged animal is `t` seconds in: how far from home toward where it lands, `dist` studs off (it charges
-- faster and faster, then the leap carries on at the charge's last speed), and how high off the ground, `tall` its
-- height in studs.
function PowerFlipbooks.travel(s: Stage, t: number, dist: number, tall: number): (number, number)
	local run, fly = s.leap - s.go, s.land - s.leap
	local charge = dist / (1 + 1.6 * fly / run) -- (the charge ends at 1.6 times its mean speed)
	if t <= s.go or t >= s.home then
		return 0, 0
	elseif t < s.leap then
		local u = (t - s.go) / run
		return charge * (0.4 * u + 0.6 * u * u), 0
	elseif t < s.land then
		local u = (t - s.leap) / fly
		return charge + (dist - charge) * u, 4 * s.apex * tall * u * (1 - u)
	elseif t < s.back then
		return dist, 0
	end
	local u = (t - s.back) / (s.home - s.back)
	return dist * (1 - u * u * (3 - 2 * u)), 4 * s.hop * tall * u * (1 - u)
end

-- A pinned film's rect as fractions of a `w` x `h` screen (centre x, centre y, width, height): the frame's PIN
-- point on the animal's feet (`feetX`, `feetY` in pixels), PIN.scale times its height `tall` (PIN.min to PIN.max
-- of the screen), the cell's shape kept even when the screen is too narrow for it, and all of it on the screen.
function PowerFlipbooks.pin(
	feetX: number,
	feetY: number,
	tall: number,
	w: number,
	h: number,
	own: Pin? -- a book's own (Book.pin); PIN's when nil
): (number, number, number, number)
	local p: Pin, aspect = own or PowerFlipbooks.PIN, PowerFlipbooks.CELL_W / PowerFlipbooks.CELL_H
	local fh = math.clamp(tall / h * p.scale, PowerFlipbooks.PIN.min, PowerFlipbooks.PIN.max)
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
