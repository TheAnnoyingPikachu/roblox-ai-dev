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
	-- a staged power attack (STATION-271): its animal performs STAGES[stage] over the battle in the film's place, at
	-- the film's timing (HudRumble); an animal without the stage's clip plays the sheets
	stage: string?,
	-- a side-on film (STATION-270): how far ahead of its first frame's feet its hit lands, in the animal's heights,
	-- and its own PIN point and scale (each is framed to hold its whole attack)
	reach: number?,
	pin: Pin?,
	sheets: { string }, -- image content ids, 8 frames each, in order; none when no film was made (`staged`)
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
			stage = "cinder",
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
			stage = "magma",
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
			stage = "pounce",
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
			stage = "flare",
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
			stage = "sunfall",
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
			stage = "quills",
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
			stage = "firebird",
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
			stage = "rebirth",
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
-- A book with no film (STATION-276): its animal's model always performs it (its stage), at the length and hit every book
-- of its stars keeps, which the server times the card by.
local TIMES = { { 48, 19, 3 }, { 84, 34, 4 }, { 144, 82, 5 } } -- frames, impact and hold by stars
local function staged(stars: number, title: string, stage: string): Book
	local t = TIMES[stars]
	return {
		title = title,
		frames = t[1],
		fps = 24,
		impact = t[2],
		hold = t[3],
		look = "clear",
		stage = stage,
		sheets = {},
	}
end
for asset, title in
	{
		creature_elephant_forge = "Titan Orb",
		creature_elephant_frost_forge = "Glacial Surge",
		creature_elephant_dino_forge = "Fossil Spikes",
		creature_elephant_war_forge = "War Cry",
	}
do
	BOOKS[asset] = {
		staged(1, "Tusk Sweep", "tuskArc"),
		staged(2, title, "trumpetCast"),
		staged(3, "Fault Line", "herdQuake"),
	}
end
BOOKS.creature_jackal_pharaoh_forge = { -- Pharaoh Jackal
	staged(1, "Tomb Fang", "fang"),
	staged(2, "Judgement of Anubis", "judgement"),
	staged(3, "Pharaoh's Hunt", "hunt"),
}
BOOKS.creature_tortoise_island_forge = { -- Island Tortoise
	staged(1, "Reef Ram", "ram"),
	staged(2, "Island Surge", "surge"),
	staged(3, "Tidal Breaker", "breaker"),
}
BOOKS.creature_meerkat_blackhole_forge = { -- Black Hole Meerkat
	staged(1, "Dark Star", "star"),
	staged(2, "Singularity", "singularity"),
	staged(3, "Event Horizon", "horizon"),
}
BOOKS.creature_cheetah_thunder_forge = { -- Thunder Cheetah (STATION-277)
	staged(1, "Thunder Rake", "rake"),
	staged(2, "Thunderhead", "thunderhead"),
	staged(3, "Stormbreak", "stormbreak"),
}
BOOKS.creature_rhino_crystal_forge = { -- Crystal Rhino
	staged(1, "Crystal Spires", "spires"),
	staged(2, "Prism Beam", "prism"),
	staged(3, "Shatterhorn", "shatterhorn"),
}
BOOKS.creature_giraffe_diamond_forge = { -- Diamond Giraffe
	staged(1, "Diamond Lash", "lash"),
	staged(2, "Diamond Prison", "prison"),
	staged(3, "Brilliant Cut", "cut"),
}
BOOKS.creature_jackal_odin_forge = { -- Odin Jackal (STATION-278)
	staged(1, "Gungnir", "gungnir"),
	staged(2, "Ravens", "ravens"),
	staged(3, "Ragnarok", "ragnarok"),
}
BOOKS.creature_tortoise_woodland_forge = { -- Woodland Tortoise
	staged(1, "Acorn Volley", "volley"),
	staged(2, "Sprouting Grove", "grove"),
	staged(3, "Great Oak", "oak"),
}
BOOKS.creature_flamingo_frost_forge = { -- Frost Phoenix Flamingo
	staged(1, "Frost Crescent", "crescent"),
	staged(2, "Frozen Pyre", "pyre"),
	staged(3, "Absolute Zero", "zero"),
}
BOOKS.creature_cheetah_forge = { -- Cheetah (STATION-279: every animal left with baked clips)
	staged(1, "Sky Pounce", "skypounce"),
	staged(2, "Wind Blades", "blades"),
	staged(3, "Gale Rush", "galerush"),
}
BOOKS.creature_cheetah_dino_forge = { -- Carno Cheetah (decision 0193): the Cheetah's three
	staged(1, "Sky Pounce", "skypounce"),
	staged(2, "Wind Blades", "blades"),
	staged(3, "Gale Rush", "galerush"),
}
BOOKS.creature_cheetah_lightning_forge = { -- Lightning Cheetah
	staged(1, "Zigzag Bolt", "zigzag"),
	staged(2, "Chain Lightning", "chain"),
	staged(3, "Lightspeed", "lightspeed"),
}
BOOKS.creature_cheetah_hurricane_forge = { -- Hurricane Cheetah
	staged(1, "Twister Tail", "twister"),
	staged(2, "Eye of the Storm", "eye"),
	staged(3, "Landfall", "landfall"),
}
BOOKS.creature_lion_forge = { -- Lion
	staged(1, "Claw Rush", "clawrush"),
	staged(2, "Golden Roar", "goldroar"),
	staged(3, "Royal Maul", "maul"),
}
BOOKS.creature_lion_moon_forge = { -- Moon Lion
	staged(1, "Crescent Claw", "moonclaw"),
	staged(2, "Moonfall", "moonfall"),
	staged(3, "Lunar Eclipse", "eclipse"),
}
BOOKS.creature_lion_shadow_forge = { -- Shadow Lion
	staged(1, "Night Fang", "nightfang"),
	staged(2, "Shadow Claws", "shadowclaws"),
	staged(3, "Pride of Shadows", "shadowpride"),
}
BOOKS.creature_lion_dino_forge = { -- Dino Lion (decision 0187): the lion's claws round its own roar
	staged(1, "Claw Rush", "clawrush"),
	staged(2, "Dino Roar", "dinoroar"),
	staged(3, "Royal Maul", "maul"),
}
BOOKS.creature_flamingo_dino_forge = { -- Ptero Flamingo (decision 0194): the Flamingo's three
	staged(1, "Stilt Kick", "stiltkick"),
	staged(2, "Feather Darts", "darts"),
	staged(3, "Flamboyance", "flamboyance"),
}
BOOKS.creature_flamingo_forge = { -- Flamingo
	staged(1, "Stilt Kick", "stiltkick"),
	staged(2, "Feather Darts", "darts"),
	staged(3, "Flamboyance", "flamboyance"),
}
BOOKS.creature_flamingo_peacock_forge = { -- King Flamingo
	staged(1, "Crown Strike", "crownstrike"),
	staged(2, "Royal Fan", "royalfan"),
	staged(3, "Coronation", "coronation"),
}
BOOKS.creature_flamingo_thunderbird_forge = { -- Thunderbird Flamingo
	staged(1, "Thunder Call", "thundercall"),
	staged(2, "Storm Stomp", "stormstomp"),
	staged(3, "Skybreaker", "skybreaker"),
}
BOOKS.creature_giraffe_dino_forge = { -- Diplo Giraffe (decision 0195): the Giraffe's three
	staged(1, "Sky Kick", "skykick"),
	staged(2, "Sky Lance", "skylance"),
	staged(3, "Rain of Lances", "lancerain"),
}
BOOKS.creature_giraffe_forge = { -- Giraffe
	staged(1, "Sky Kick", "skykick"),
	staged(2, "Sky Lance", "skylance"),
	staged(3, "Rain of Lances", "lancerain"),
}
BOOKS.creature_giraffe_acacia_forge = { -- Acacia Giraffe
	staged(1, "Thorn Lash", "thornlash"),
	staged(2, "Thorn Grove", "thorngrove"),
	staged(3, "Great Acacia", "greatacacia"),
}
BOOKS.creature_giraffe_amber_forge = { -- Amber Giraffe
	staged(1, "Amber Hammer", "amberhammer"),
	staged(2, "Amber Burst", "amberburst"),
	staged(3, "Amber Scythe", "amberscythe"),
}
BOOKS.creature_meerkat_forge = { -- Meerkat
	staged(1, "Quick Claw", "quickclaw"),
	staged(2, "Sun Orb", "sunorb"),
	staged(3, "Burrow Blitz", "burrow"),
}
BOOKS.creature_meerkat_dino_forge = { -- Frill Meerkat (decision 0192): the Meerkat's three, its orb with a frill's name
	staged(1, "Quick Claw", "quickclaw"),
	staged(2, "Frill Flare", "sunorb"),
	staged(3, "Burrow Blitz", "burrow"),
}
BOOKS.creature_meerkat_storm_forge = { -- Alien Meerkat
	staged(1, "Ray Blast", "rayblast"),
	staged(2, "Abduction Beam", "abduction"),
	staged(3, "Mothership", "mothership"),
}
BOOKS.creature_meerkat_star_forge = { -- Comet Meerkat
	staged(1, "Comet Dash", "cometdash"),
	staged(2, "Comet Strike", "cometstrike"),
	staged(3, "Shooting Star", "shootingstar"),
}
BOOKS.creature_jackal_forge = { -- Jackal
	staged(1, "Snap Bite", "snapbite"),
	staged(2, "Spirit Pack", "spiritpack"),
	staged(3, "Pack Ambush", "ambush"),
}
BOOKS.creature_jackal_dino_forge = { -- Raptor Jackal (decision 0190): the Jackal's bite and ambush round its own pounce
	staged(1, "Snap Bite", "snapbite"),
	staged(2, "Carrion Pounce", "carrion"),
	staged(3, "Pack Ambush", "ambush"),
}
BOOKS.creature_jackal_zeus_forge = { -- Zeus Jackal
	staged(1, "Storm Fang", "stormfang"),
	staged(2, "Thunderbolt", "thunderbolt"),
	staged(3, "Wrath of Olympus", "olympus"),
}
BOOKS.creature_rhino_forge = { -- Rhino
	staged(1, "Shoulder Charge", "shouldercharge"),
	staged(2, "Horn Lance", "hornlance"),
	staged(3, "Stampede", "stampede"),
}
BOOKS.creature_rhino_earth_forge = { -- Earth Rhino
	staged(1, "Upheaval", "upheaval"),
	staged(2, "Fault Line", "faultline"),
	staged(3, "Earthsplitter", "earthsplitter"),
}
BOOKS.creature_rhino_dino_forge = { -- Ankylo Rhino (decision 0184): the rhino's charges, and its own club
	staged(1, "Shoulder Charge", "shouldercharge"),
	staged(2, "Club Quake", "clubquake"),
	staged(3, "Stampede", "stampede"),
}
BOOKS.creature_tortoise_forge = { -- Tortoise
	staged(1, "Spin Dash", "spindash"),
	staged(2, "Shell Nova", "shellnova"),
	staged(3, "Jade Cannonball", "cannonball"),
}
BOOKS.creature_tortoise_dino_forge =
	{ -- Stego Tortoise (decision 0191): the Tortoise's three, its nova with a plate's name
		staged(1, "Spin Dash", "spindash"),
		staged(2, "Plate Nova", "shellnova"),
		staged(3, "Jade Cannonball", "cannonball"),
	}
BOOKS.creature_tortoise_mesa_forge = { -- Mesa Tortoise
	staged(1, "Boulder Roll", "boulderroll"),
	staged(2, "Rising Butte", "risingbutte"),
	staged(3, "Landslide", "landslide"),
}
PowerFlipbooks.BOOKS = BOOKS

-- The elephants' books are not in the public game yet (decision 0203): its server and client drop them.
function PowerFlipbooks.dropPreview()
	for asset in BOOKS do
		if string.match(asset, "^creature_elephant_") then
			BOOKS[asset] = nil
		end
	end
end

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

-- A staged power attack (STATION-271, STATION-272): what its animal performs in its book's place, on its book's clock.
-- `clip`: the baked clip it plays (Clips), keyed to the book's beats; or, with `own` (that clip's own hit, seconds), a
--   clip of the game's (its "magic") slowed until that hit so it lands on the book's impact.
-- `path`: where it goes, keys { t, along, up, arc, ease }: `along` from home (0) to where it lands (1), its middle
--   `reach` of its lengths short of the near side of the foes it hits: over half, so its front stops clear of them
--   (SHANNON: "be careful that the attacks dont get too close to the enemies when they rush at them"); `up`, and `arc` (a hop over the stretch ending at the key), in
--   its heights; `ease` how that stretch is run: "smooth" (the default), "linear", "in" (from a standstill) or "accel"
--   (a charge: faster and faster, ending at 1.6 times its mean speed). With no path it stays home.
-- `shots`: the camera's, keys { t, on } eased between: on its "home", over the "wide" way, or on where it will "land".
-- `shakes`: the camera's shakes, each { start, seconds, studs }.
export type Key = { t: number, along: number, up: number?, arc: number?, ease: string? }
export type Shot = { t: number, on: string }
export type Stage = {
	clip: string,
	own: number?,
	path: { Key }?,
	reach: number?,
	shots: { Shot },
	shakes: { { number } },
}
local function charged(
	go: number,
	leap: number,
	land: number
): number -- how far a charge gets before a leap at its speed
	return 1 / (1 + 1.6 * (land - leap) / (leap - go))
end
local HIT1, HIT2, HIT3 = 19 / 24, 34 / 24, 82 / 24 -- the books' impacts: ★, ★★, ★★★
local WIDE = { { t = 0, on = "wide" } }
-- the ★★★ that charge, leap and crash on the foes (the Lava Rhino's Caldera Crash, the Sun Lion's Sunfall)
local CRASH: { Key } = {
	{ t = 0, along = 0 },
	{ t = 1.45, along = 0 },
	{ t = 2.9, along = charged(1.45, 2.9, HIT3), ease = "accel" },
	{ t = HIT3, along = 1, arc = 1.1, ease = "linear" },
	{ t = 5.06, along = 1 },
	{ t = 5.54, along = 0, arc = 0.9 },
}
local CRASH_SHOTS: { Shot } = {
	{ t = 0, on = "home" },
	{ t = 1.25, on = "home" },
	{ t = 1.9, on = "wide" },
	{ t = HIT3 - 0.1, on = "wide" },
	{ t = HIT3 + 0.2, on = "land" },
	{ t = 4.91, on = "land" },
	{ t = 5.36, on = "wide" },
}
-- the ★★★ that rise high over home and dive onto the foes (the phoenix's)
local SOAR: { Key } = {
	{ t = 0, along = 0 },
	{ t = 1.4, along = 0 },
	{ t = 2.85, along = -0.05, up = 1.7 }, -- it rises as a phoenix
	{ t = HIT3, along = 1, ease = "in" }, -- and dives onto them
	{ t = 5.0, along = 1 },
	{ t = 5.6, along = 0, arc = 0.6 },
}
local SOAR_SHOTS: { Shot } = {
	{ t = 0, on = "home" },
	{ t = 1.2, on = "home" },
	{ t = 2.0, on = "wide" },
	{ t = HIT3 - 0.1, on = "wide" },
	{ t = HIT3 + 0.2, on = "land" },
	{ t = 4.85, on = "land" },
	{ t = 5.3, on = "wide" },
}
-- the ★★★ that charge the whole way and strike with no leap (the Crystal Rhino's Shatterhorn)
local CHARGE: { Key } = {
	{ t = 0, along = 0 },
	{ t = 1.45, along = 0 },
	{ t = HIT3, along = 1, ease = "accel" },
	{ t = 5.06, along = 1 },
	{ t = 5.54, along = 0, arc = 0.9 },
}
-- the ★★★ that gallop up and rear over the foes, with no leap (the giraffes')
local REAR: { Key } = {
	{ t = 0, along = 0 },
	{ t = 1.45, along = 0 },
	{ t = 2.75, along = 1 },
	{ t = 5.06, along = 1 },
	{ t = 5.54, along = 0, arc = 0.2 },
}
local REAR_SHOTS: { Shot } = {
	{ t = 0, on = "home" },
	{ t = 1.25, on = "home" },
	{ t = 1.9, on = "wide" },
	{ t = 2.6, on = "wide" },
	{ t = 3.0, on = "land" },
	{ t = 4.91, on = "land" },
	{ t = 5.36, on = "wide" },
}
-- the ★ that dash or pounce onto a foe from `go` (seconds) and come back (`back`: its arc home, low for a tall one)
local function strike(go: number, arc: number, back: number?): { Key }
	return {
		{ t = 0, along = 0 },
		{ t = go, along = 0 },
		{ t = HIT1, along = 1, arc = arc, ease = if arc > 0 then "linear" else "accel" },
		{ t = 1.32, along = 1 },
		{ t = 1.72, along = 0, arc = back or 0.6 },
	}
end
PowerFlipbooks.STAGES = {
	tuskArc = { clip = "tuskArc", path = strike(0.32, 0), reach = 0.64, shots = WIDE, shakes = { { HIT1, 0.32, 0.7 } } },
	trumpetCast = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.46, 0.86 } } },
	herdQuake = { clip = "herdQuake", shots = WIDE, shakes = { { HIT3 - 0.42, 0.48, 0.6 }, { HIT3, 0.8, 1.5 } } },
	-- the Lava Rhino
	cinder = { clip = "cinder", path = strike(0.3, 0), reach = 0.65, shots = WIDE, shakes = { { HIT1, 0.35, 0.8 } } },
	magma = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.5, 0.9 } } },
	caldera = {
		clip = "caldera",
		path = CRASH,
		reach = 0.65,
		shots = CRASH_SHOTS,
		shakes = { { 1.3, 0.4, 0.6 }, { 1.45, 1.45, 0.2 }, { HIT3, 0.7, 1.6 } },
	},
	-- the Sun Lion
	pounce = { clip = "pounce", path = strike(0.42, 0.8), reach = 0.65, shots = WIDE, shakes = { { HIT1, 0.3, 0.7 } } },
	flare = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.4, 0.6 } } },
	sunfall = {
		clip = "sunfall",
		path = CRASH,
		reach = 0.65,
		shots = CRASH_SHOTS,
		shakes = { { 1.3, 0.4, 0.5 }, { 1.45, 1.45, 0.15 }, { HIT3, 0.7, 1.4 } },
	},
	-- the Phoenix Flamingo
	quills = { clip = "quills", shots = WIDE, shakes = { { HIT1, 0.3, 0.6 } } },
	firebird = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.5, 0.8 } } },
	rebirth = {
		clip = "rebirth",
		path = SOAR,
		reach = 0.7,
		shots = SOAR_SHOTS,
		shakes = { { 1.2, 0.3, 0.4 }, { HIT3, 0.8, 1.6 } },
	},
	-- the Pharaoh Jackal (STATION-276)
	fang = { clip = "fang", path = strike(0.42, 0.7), reach = 0.65, shots = WIDE, shakes = { { HIT1, 0.3, 0.6 } } },
	judgement = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.4, 0.7 } } },
	hunt = {
		clip = "hunt",
		path = CRASH,
		reach = 0.65,
		shots = CRASH_SHOTS,
		shakes = { { 1.45, 1.45, 0.12 }, { HIT3, 0.7, 1.3 } },
	},
	-- the Island Tortoise: it goes home shut in its shell, spinning on its plate (no hop)
	ram = {
		clip = "ram",
		path = {
			{ t = 0, along = 0 },
			{ t = 0.3, along = 0 },
			{ t = HIT1, along = 1, ease = "accel" },
			{ t = 1.3, along = 1 },
			{ t = 1.8, along = 0 },
		},
		reach = 0.65,
		shots = WIDE,
		shakes = { { HIT1, 0.4, 0.9 } },
	},
	surge = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.5, 0.8 } } },
	breaker = {
		clip = "breaker",
		path = {
			{ t = 0, along = 0 },
			{ t = 1.45, along = 0 },
			{ t = 2.9, along = charged(1.45, 2.9, HIT3), up = 0.6, ease = "accel" }, -- it rides the crest of its wave
			{ t = HIT3, along = 1, arc = 0.8, ease = "linear" }, -- and is thrown off it onto them
			{ t = 5.06, along = 1 },
			{ t = 5.56, along = 0 },
		},
		reach = 0.65,
		shots = CRASH_SHOTS,
		shakes = { { 1.3, 0.4, 0.7 }, { 1.45, 1.45, 0.2 }, { HIT3, 0.8, 1.7 } },
	},
	-- the Black Hole Meerkat
	star = { clip = "star", shots = WIDE, shakes = { { HIT1, 0.3, 0.6 } } },
	singularity = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.5, 0.6 } } },
	horizon = {
		clip = "horizon",
		path = {
			{ t = 0, along = 0 },
			{ t = 1.45, along = 0 },
			{ t = 2.9, along = 1, up = 1.8 }, -- its black hole carries it up over them
			{ t = HIT3, along = 1, ease = "in" }, -- and it drops out of it onto them
			{ t = 5.0, along = 1 },
			{ t = 5.6, along = 0, arc = 0.6 },
		},
		reach = 0.7,
		shots = CRASH_SHOTS,
		shakes = { { 1.2, 0.3, 0.3 }, { HIT3, 0.8, 1.5 } },
	},
	-- the Thunder Cheetah (STATION-277)
	rake = { clip = "rake", path = strike(0.3, 0), reach = 0.65, shots = WIDE, shakes = { { HIT1, 0.3, 0.7 } } },
	thunderhead = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.5, 0.8 } } },
	stormbreak = {
		clip = "stormbreak",
		path = CRASH,
		reach = 0.65,
		shots = CRASH_SHOTS,
		shakes = { { 1.2, 0.3, 0.6 }, { HIT3, 0.8, 1.6 }, { HIT3 + 0.3, 0.6, 0.8 } },
	},
	-- the Crystal Rhino: its spires go to the foe, and its ★★★ is one long charge (it does not leap)
	spires = { clip = "spires", shots = WIDE, shakes = { { 0.6, 0.25, 0.5 }, { HIT1, 0.35, 0.8 } } },
	prism = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.5, 0.7 } } },
	shatterhorn = {
		clip = "shatterhorn",
		path = CHARGE,
		reach = 0.65,
		shots = CRASH_SHOTS,
		shakes = { { 1.45, 1.9, 0.2 }, { HIT3, 0.8, 1.7 } },
	},
	-- the Diamond Giraffe: its shards fly to the foe, and for its ★★★ it gallops up to them, pulls up, rears and comes
	-- down on them (it does not leap; a low hop home, as it is tall)
	lash = { clip = "lash", shots = WIDE, shakes = { { HIT1, 0.3, 0.6 } } },
	prison = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.5, 0.7 } } },
	cut = {
		clip = "cut",
		path = REAR,
		reach = 0.8,
		shots = REAR_SHOTS,
		shakes = { { 1.45, 1.3, 0.15 }, { HIT3, 0.8, 1.7 } },
	},
	-- the Odin Jackal (STATION-278): it throws its spear from home
	gungnir = { clip = "gungnir", shots = WIDE, shakes = { { HIT1, 0.35, 0.8 } } },
	ravens = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.4, 0.6 } } },
	ragnarok = {
		clip = "ragnarok",
		path = CRASH,
		reach = 0.65,
		shots = CRASH_SHOTS,
		shakes = { { 0.34, 0.2, 0.2 }, { 0.6, 0.2, 0.2 }, { HIT3, 0.8, 1.7 }, { HIT3 + 0.35, 0.6, 0.6 } },
	},
	-- the Woodland Tortoise: it marches up and stops well short, as its oak comes up under the foes; it goes home
	-- shut in its shell, spinning on its plate
	volley = { clip = "volley", shots = WIDE, shakes = { { 0.6, 0.2, 0.3 }, { HIT1, 0.3, 0.6 } } },
	grove = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.5, 0.7 } } },
	oak = {
		clip = "oak",
		path = {
			{ t = 0, along = 0 },
			{ t = 1.45, along = 0 },
			{ t = 2.75, along = 1 },
			{ t = 5.06, along = 1 },
			{ t = 5.56, along = 0 },
		},
		reach = 0.8,
		shots = {
			{ t = 0, on = "home" },
			{ t = 1.25, on = "home" },
			{ t = 1.9, on = "wide" },
			{ t = 2.6, on = "wide" },
			{ t = 3.0, on = "land" },
			{ t = 4.91, on = "land" },
			{ t = 5.36, on = "wide" },
		},
		shakes = { { 1.45, 1.3, 0.12 }, { 2.75, 0.65, 0.25 }, { HIT3, 0.9, 1.6 } },
	},
	-- the Frost Phoenix Flamingo: it flies at them low, pulls up short, and lands as the cold goes out
	crescent = { clip = "crescent", shots = WIDE, shakes = { { HIT1, 0.3, 0.6 } } },
	pyre = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.5, 0.7 } } },
	zero = {
		clip = "zero",
		path = {
			{ t = 0, along = 0 },
			{ t = 1.4, along = 0 },
			{ t = 2.95, along = 1, up = 0.45 },
			{ t = 3.24, along = 1, up = 0.45 },
			{ t = HIT3, along = 1, ease = "in" },
			{ t = 5.0, along = 1 },
			{ t = 5.6, along = 0, arc = 0.6 },
		},
		reach = 0.8,
		shots = {
			{ t = 0, on = "home" },
			{ t = 1.2, on = "home" },
			{ t = 2.0, on = "wide" },
			{ t = 2.8, on = "wide" },
			{ t = 3.2, on = "land" },
			{ t = 4.85, on = "land" },
			{ t = 5.3, on = "wide" },
		},
		shakes = { { HIT3, 0.7, 1.1 }, { 4.15, 0.5, 1.2 } },
	},
	-- STATION-279, the cheetahs: the Cheetah pounces on an arc, the Lightning Cheetah dashes, the Hurricane Cheetah's
	-- twister goes for it; all three ★★★ are CRASH's sprint and leap
	skypounce = {
		clip = "skypounce",
		path = strike(0.42, 0.8),
		reach = 0.65,
		shots = WIDE,
		shakes = { { HIT1, 0.3, 0.7 } },
	},
	blades = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.4, 0.6 } } },
	galerush = { clip = "galerush", path = CRASH, reach = 0.65, shots = CRASH_SHOTS, shakes = { { HIT3, 0.7, 1.4 } } },
	zigzag = { clip = "zigzag", path = strike(0.3, 0), reach = 0.65, shots = WIDE, shakes = { { HIT1, 0.3, 0.7 } } },
	chain = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.4, 0.7 } } },
	lightspeed = {
		clip = "lightspeed",
		path = CRASH,
		reach = 0.65,
		shots = CRASH_SHOTS,
		shakes = { { 1.02, 0.3, 0.5 }, { HIT3, 0.8, 1.6 } },
	},
	twister = { clip = "twister", shots = WIDE, shakes = { { HIT1, 0.3, 0.6 } } },
	eye = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.5, 0.7 } } },
	landfall = {
		clip = "landfall",
		path = CRASH,
		reach = 0.65,
		shots = CRASH_SHOTS,
		shakes = { { 0.9, 0.3, 0.4 }, { HIT3, 0.9, 1.5 }, { HIT3 + 0.5, 0.5, 0.5 } },
	},
	-- the Lion's, the Moon Lion's and the Shadow Lion's: the Lion bounds in and the Shadow Lion goes in with its shadow,
	-- the Moon Lion throws its crescent from home; all three ★★★ are CRASH's gallop and leap
	clawrush = { clip = "clawrush", path = strike(0.3, 0), reach = 0.65, shots = WIDE, shakes = { { HIT1, 0.3, 0.7 } } },
	goldroar = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.4, 0.7 } } },
	dinoroar = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.5, 0.9 } } },
	carrion = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.4, 0.6 } } },
	maul = {
		clip = "maul",
		path = CRASH,
		reach = 0.65,
		shots = CRASH_SHOTS,
		shakes = { { HIT3, 0.8, 1.4 }, { 3.82, 0.4, 0.5 }, { 4.1, 0.4, 0.5 } },
	},
	moonclaw = { clip = "moonclaw", shots = WIDE, shakes = { { HIT1, 0.3, 0.6 } } },
	moonfall = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.5, 0.7 } } },
	eclipse = { clip = "eclipse", path = CRASH, reach = 0.65, shots = CRASH_SHOTS, shakes = { { HIT3, 0.9, 1.5 } } },
	nightfang = {
		clip = "nightfang",
		path = strike(0.34, 0),
		reach = 0.65,
		shots = WIDE,
		shakes = { { HIT1, 0.3, 0.7 } },
	},
	shadowclaws = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.4, 0.7 } } },
	shadowpride = {
		clip = "shadowpride",
		path = CRASH,
		reach = 0.65,
		shots = CRASH_SHOTS,
		shakes = { { 1.26, 0.3, 0.4 }, { HIT3, 0.9, 1.5 } },
	},
	-- the Flamingo's, the King Flamingo's and the Thunderbird Flamingo's: the Flamingo sprints in to kick and the King
	-- prances in to peck, the Thunderbird calls its bolt from home; the Flamingo flies with its flock and dives, the
	-- King is CRASH's run and leap, the Thunderbird rises into its storm and dives as the phoenix does
	stiltkick = {
		clip = "stiltkick",
		path = strike(0.3, 0),
		reach = 0.6, -- (as near as a rush may stop: its kick is short)
		shots = WIDE,
		shakes = { { HIT1, 0.3, 0.7 } },
	},
	darts = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.4, 0.6 } } },
	flamboyance = {
		clip = "flamboyance",
		path = {
			{ t = 0, along = 0 },
			{ t = 1.4, along = 0 },
			{ t = 2.85, along = 0.55, up = 1.3 },
			{ t = HIT3, along = 1, ease = "in" },
			{ t = 5.0, along = 1 },
			{ t = 5.6, along = 0, arc = 0.6 },
		},
		reach = 0.7,
		shots = SOAR_SHOTS,
		shakes = { { HIT3, 0.8, 1.4 } },
	},
	crownstrike = {
		clip = "crownstrike",
		path = strike(0.3, 0),
		reach = 0.7,
		shots = WIDE,
		shakes = { { HIT1, 0.3, 0.7 } },
	},
	royalfan = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.4, 0.7 } } },
	coronation = {
		clip = "coronation",
		path = CRASH,
		reach = 0.7,
		shots = CRASH_SHOTS,
		shakes = { { HIT3, 0.9, 1.5 } },
	},
	thundercall = { clip = "thundercall", shots = WIDE, shakes = { { HIT1, 0.5, 0.7 } } },
	stormstomp = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.5, 0.7 } } },
	skybreaker = {
		clip = "skybreaker",
		path = SOAR,
		reach = 0.7,
		shots = SOAR_SHOTS,
		shakes = { { 0.42, 0.3, 0.3 }, { 0.86, 0.3, 0.3 }, { HIT3, 1.0, 1.6 } },
	},
	-- the Giraffe's, the Acacia Giraffe's and the Amber Giraffe's: the Giraffe gallops in to kick and the Amber to bring
	-- its horns down, the Acacia cracks its vine from home; all three gallop up and rear as the Diamond Giraffe does
	skykick = {
		clip = "skykick",
		path = strike(0.3, 0, 0.2),
		reach = 0.65,
		shots = WIDE,
		shakes = { { HIT1, 0.3, 0.7 } },
	},
	skylance = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.5, 0.7 } } },
	lancerain = { clip = "lancerain", path = REAR, reach = 0.8, shots = REAR_SHOTS, shakes = { { HIT3, 0.8, 1.6 } } },
	thornlash = { clip = "thornlash", shots = WIDE, shakes = { { HIT1, 0.3, 0.6 } } },
	thorngrove = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.5, 0.7 } } },
	greatacacia = {
		clip = "greatacacia",
		path = REAR,
		reach = 0.8,
		shots = REAR_SHOTS,
		shakes = { { 0.62, 0.3, 0.4 }, { HIT3, 0.9, 1.7 } },
	},
	amberhammer = {
		clip = "amberhammer",
		path = strike(0.3, 0, 0.2),
		reach = 0.8,
		shots = WIDE,
		shakes = { { HIT1, 0.35, 0.8 } },
	},
	amberburst = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.5, 0.7 } } },
	amberscythe = {
		clip = "amberscythe",
		path = REAR,
		reach = 0.7,
		shots = REAR_SHOTS,
		shakes = { { HIT3, 0.8, 1.6 } },
	},
	-- the Meerkat's, the Alien Meerkat's and the Comet Meerkat's: the Meerkat and the Comet dash in, the Alien fires from
	-- home; the Meerkat goes under the ground to the foes and is thrown up out of it, the Alien's saucer carries it as
	-- the Black Hole Meerkat's hole does (lower), the Comet rises over home and falls on them as the phoenix does
	quickclaw = {
		clip = "quickclaw",
		path = strike(0.3, 0),
		reach = 0.7,
		shots = WIDE,
		shakes = { { HIT1, 0.3, 0.6 } },
	},
	sunorb = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.4, 0.6 } } },
	burrow = {
		clip = "burrow",
		path = {
			{ t = 0, along = 0 },
			{ t = 1.2, along = 0 },
			{ t = 1.5, along = 0, up = -1.4 }, -- down its hole
			{ t = 2.75, along = 1, up = -1.4 }, -- under the ground to them
			{ t = 2.95, along = 1, up = 1.1, ease = "linear" }, -- thrown up out of it
			{ t = HIT3, along = 1, ease = "in" }, -- and down onto them
			{ t = 5.0, along = 1 },
			{ t = 5.6, along = 0, arc = 0.6 },
		},
		reach = 0.7,
		shots = CRASH_SHOTS,
		shakes = { { 2.8, 0.5, 0.5 }, { HIT3, 0.8, 1.5 } },
	},
	rayblast = { clip = "rayblast", shots = WIDE, shakes = { { HIT1, 0.3, 0.6 } } },
	abduction = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.4, 0.7 } } },
	mothership = {
		clip = "mothership",
		path = { -- (the Black Hole Meerkat's, lower: its saucer over its head stays in the picture)
			{ t = 0, along = 0 },
			{ t = 1.45, along = 0 },
			{ t = 2.9, along = 1, up = 1.1 },
			{ t = HIT3, along = 1, ease = "in" },
			{ t = 5.0, along = 1 },
			{ t = 5.6, along = 0, arc = 0.6 },
		},
		reach = 0.7,
		shots = CRASH_SHOTS,
		shakes = { { HIT3, 0.9, 1.6 } },
	},
	cometdash = {
		clip = "cometdash",
		path = strike(0.3, 0),
		reach = 0.7,
		shots = WIDE,
		shakes = { { HIT1, 0.3, 0.7 } },
	},
	cometstrike = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.5, 0.7 } } },
	shootingstar = {
		clip = "shootingstar",
		path = SOAR,
		reach = 0.7,
		shots = SOAR_SHOTS,
		shakes = { { HIT3, 1.0, 1.6 } },
	},
	-- the Jackal and the Zeus Jackal: the Jackal runs in and the Zeus Jackal springs; both chase as the Pharaoh Jackal does
	snapbite = { clip = "snapbite", path = strike(0.3, 0), reach = 0.65, shots = WIDE, shakes = { { HIT1, 0.3, 0.6 } } },
	spiritpack = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.4, 0.6 } } },
	ambush = { clip = "ambush", path = CRASH, reach = 0.65, shots = CRASH_SHOTS, shakes = { { HIT3, 0.7, 1.3 } } },
	stormfang = {
		clip = "stormfang",
		path = strike(0.42, 0.7),
		reach = 0.65,
		shots = WIDE,
		shakes = { { HIT1, 0.35, 0.7 } },
	},
	thunderbolt = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.6, 0.8 } } },
	olympus = {
		clip = "olympus",
		path = CRASH,
		reach = 0.65,
		shots = CRASH_SHOTS,
		shakes = { { 0.92, 0.4, 0.4 }, { HIT3, 0.9, 1.7 }, { HIT3 + 0.24, 0.6, 0.6 } },
	},
	-- the Rhino and the Earth Rhino: both charge in for their ★; the Rhino charges the whole way as the Crystal Rhino does,
	-- the Earth Rhino leaps and crashes as the Lava Rhino does
	shouldercharge = {
		clip = "shouldercharge",
		path = strike(0.3, 0),
		reach = 0.65,
		shots = WIDE,
		shakes = { { HIT1, 0.4, 0.9 } },
	},
	hornlance = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.4, 0.7 } } },
	stampede = {
		clip = "stampede",
		path = CHARGE,
		reach = 0.65,
		shots = CRASH_SHOTS,
		shakes = { { 0.34, 0.25, 0.25 }, { 0.66, 0.25, 0.25 }, { 1.45, 1.9, 0.3 }, { HIT3, 0.9, 1.8 } },
	},
	upheaval = { clip = "upheaval", path = strike(0.3, 0), reach = 0.65, shots = WIDE, shakes = { { HIT1, 0.4, 0.9 } } },
	faultline = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.5, 0.8 } } },
	clubquake = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.5, 0.9 } } },
	earthsplitter = {
		clip = "earthsplitter",
		path = CRASH,
		reach = 0.65,
		shots = CRASH_SHOTS,
		shakes = { { 0.46, 0.2, 0.3 }, { 0.9, 0.3, 0.3 }, { 1.45, 1.45, 0.15 }, { HIT3, 0.9, 1.8 } },
	},
	-- the Tortoise and the Mesa Tortoise: the Tortoise skates in and home on its plate, and for its ★★★ is shot over the
	-- field from home; the Mesa Tortoise rolls its boulder from home, and for its ★★★ its butte lifts it and it slides
	-- down on the foes. Neither hops home
	spindash = {
		clip = "spindash",
		path = strike(0.3, 0, 0),
		reach = 0.65,
		shots = WIDE,
		shakes = { { HIT1, 0.4, 0.8 } },
	},
	shellnova = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.5, 0.8 } } },
	cannonball = {
		clip = "cannonball",
		path = {
			{ t = 0, along = 0 },
			{ t = 2.3, along = 0 },
			{ t = HIT3, along = 1, arc = 3.2, ease = "linear" }, -- shot high over the field
			{ t = 5.06, along = 1 },
			{ t = 5.56, along = 0 },
		},
		reach = 0.65,
		shots = CRASH_SHOTS,
		shakes = { { 2.3, 0.4, 0.4 }, { HIT3, 0.9, 1.8 } },
	},
	boulderroll = { clip = "boulderroll", shots = WIDE, shakes = { { 0.22, 0.25, 0.3 }, { HIT1, 0.4, 0.8 } } },
	risingbutte = { clip = "magic", own = 0.92, shots = WIDE, shakes = { { HIT2, 0.5, 0.8 } } },
	landslide = {
		clip = "landslide",
		path = {
			{ t = 0, along = 0 },
			{ t = 1.3, along = 0 },
			{ t = 2.35, along = 0, up = 1.5 }, -- its butte lifts it
			{ t = 2.62, along = 0, up = 1.5 },
			{ t = HIT3, along = 1, ease = "in" }, -- and it slides down on them
			{ t = 5.06, along = 1 },
			{ t = 5.56, along = 0 },
		},
		reach = 0.65,
		shots = CRASH_SHOTS,
		shakes = { { 1.3, 1.05, 0.25 }, { 2.62, 0.8, 0.3 }, { HIT3, 0.9, 1.8 } },
	},
} :: { [string]: Stage }

local EASE: { [string]: (number) -> number } = {
	smooth = function(u)
		return u * u * (3 - 2 * u)
	end,
	linear = function(u)
		return u
	end,
	["in"] = function(u)
		return u * u
	end,
	accel = function(u)
		return 0.4 * u + 0.6 * u * u
	end,
}

-- Where a staged animal is `t` seconds in: how far from home toward where it lands, `dist` studs off, and how high
-- off the ground, `tall` its height in studs.
function PowerFlipbooks.travel(s: Stage, t: number, dist: number, tall: number): (number, number)
	local keys = s.path
	if keys == nil then
		return 0, 0
	end
	local a = keys[1]
	for i = 2, #keys do
		local b = keys[i]
		if t < b.t then
			if t <= a.t then
				break
			end
			local u = (t - a.t) / (b.t - a.t)
			local e = EASE[b.ease or "smooth"](u)
			local up = (a.up or 0) + ((b.up or 0) - (a.up or 0)) * e + 4 * (b.arc or 0) * u * (1 - u)
			return (a.along + (b.along - a.along) * e) * dist, up * tall
		end
		a = b
	end
	return a.along * dist, (a.up or 0) * tall
end

-- The highest a staged animal goes, in its heights (its shots keep it in frame).
function PowerFlipbooks.top(s: Stage): number
	local top = 0
	for _, k in s.path or {} do
		top = math.max(top, (k.up or 0) + (k.arc or 0))
	end
	return top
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
