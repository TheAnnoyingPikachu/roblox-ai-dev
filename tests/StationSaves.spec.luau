--!strict
-- The save's permanent reel cards (decision 0199, P11b) and the golden saves (decision 0168, REL-19): two saves that old
-- builds of the game wrote (VERSION 11 and 21), made by those commits' own code (coins, XP, best wave and the finished
-- tutorial set by hand) and holding no one's data, which every later build must still load; today's `sanitize` reads them, and so does the server's save store.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local T = require("./framework")
local FakeDataStore = require("./fakes/DataStore")
local SaveStore = require("../src/kit/SaveStore")
local RumbleData = require("../src/shared/RumbleData")
local StationIntro = require("../src/shared/StationIntro")
local StationProgress = require("../src/shared/StationProgress")

local describe, it, expect = T.describe, T.it, T.expect

local IDS = StationProgress.REEL_IDS

local function code(path: string): string -- (a source file without its comments)
	return (string.gsub(fs.readFile(path), "%-%-[^\n]*", ""))
end

local function same(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not same(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

local function reelsTotal(p: StationProgress.Profile): number
	local total = 0
	for _, id in IDS do
		total += p.reels[id]
	end
	return total
end

describe("The permanent reel cards in the save (decision 0199, P11b)", function()
	it("names 14 cards, each once, and starts a save with none of any", function()
		local seen: { [string]: boolean } = {}
		for _, id in IDS do
			expect(seen[id]).toBeNil()
			seen[id] = true
		end
		expect(#IDS).toBe(14)
		local p = StationProgress.defaults(0)
		local keys = 0
		for _ in p.reels do
			keys += 1
		end
		expect(keys).toBe(14)
		expect(reelsTotal(p)).toBe(0)
		expect(StationProgress.defaults(0).reels ~= p.reels).toBe(true) -- (each save its own table)
	end)

	it("counts each known card up to MAX_CARDS, and drops the rest", function()
		local junk = StationProgress.sanitize({
			reels = {
				amp3 = 5,
				dbl = 1e9,
				half = 2.7,
				clutch = -3,
				under = "many",
				opener = 0 / 0,
				ppay = true,
				hunter = {},
				junk = 4,
				[1] = 9,
			},
		}, 0)
		expect(`{junk.reels.amp3} {junk.reels.dbl} {junk.reels.half} {junk.reels.clutch} {junk.reels.under}`).toBe(
			"5 99 2 0 0"
		)
		expect(`{junk.reels.opener} {junk.reels.ppay} {junk.reels.hunter} {junk.reels.vulture}`).toBe("0 0 0 0")
		expect((junk.reels :: any).junk).toBeNil()
		expect((junk.reels :: any)[1]).toBeNil()
		local keys = 0
		for _ in junk.reels do
			keys += 1
		end
		expect(keys).toBe(14)
		for _, notATable in { 5, "reels", true, {} } :: { any } do
			expect(reelsTotal(StationProgress.sanitize({ reels = notATable }, 0))).toBe(0)
		end
	end)

	it("gives a save from before them none, grants nothing for the old cards, and reads again the same", function()
		local old = StationProgress.defaults(0) :: any
		old.reels = nil
		StationProgress.addCards(old, { a1 = 7, double = 2 })
		local read = StationProgress.sanitize(old, 0)
		expect(reelsTotal(read)).toBe(0)
		expect(`{read.cards.a1} {read.cards.double}`).toBe("7 2")
		expect(same(StationProgress.sanitize(read, 0), read)).toBe(true)
	end)

	it(
		"gives a save that finished the intro before there were cards their back-fill, and still no reel cards",
		function()
			local pre = StationProgress.defaults(0) :: any
			pre.intro, pre.cards, pre.reels = true, nil, nil -- (the one branch of a read that grants anything: it must not grant these)
			local read = StationProgress.sanitize(pre, 0)
			expect(`{read.cards.a1} {read.cards.d1} {read.cards.u1}`).toBe("3 3 3")
			expect(reelsTotal(read)).toBe(0)
		end
	)

	it("survives a read, a snapshot and the trip to the client", function()
		local p = StationProgress.defaults(0)
		p.reels.amp3, p.reels.pass = 3, 99
		local back = StationProgress.sanitize(p, 0)
		expect(`{back.reels.amp3} {back.reels.pass} {back.reels.dbl}`).toBe("3 99 0")
		expect(StationProgress.snapshot(p, 5).reels.pass).toBe(99)
		expect(StationProgress.public(p).reels.amp3).toBe(3)
	end)
end)

describe("The Wheel's lesson flag in the save (decision 0199, P13b)", function()
	it("starts a save without it, and keeps it only for a save that has the intro", function()
		expect(StationProgress.defaults(0).lesson).toBe(false)
		local won = StationProgress.defaults(0) :: any
		won.intro, won.lesson = true, true
		expect(StationProgress.sanitize(won, 0).lesson).toBe(true)
		won.intro = false -- (the lesson cannot be won before the intro: a record that says so is repaired)
		won.animals, won.eggs, won.best = {}, {}, 0
		expect(StationProgress.sanitize(won, 0).lesson).toBe(false)
	end)

	it("reads only a true: a text, a number or a table is not a win", function()
		for _, junk in { "yes", 1, 0, {}, "true" } :: { any } do
			local p = StationProgress.defaults(0) :: any
			p.intro, p.lesson = true, junk
			expect(StationProgress.sanitize(p, 0).lesson).toBe(false)
		end
	end)

	it("gives a save from before it no lesson and nothing for the want of one, and reads again the same", function()
		local old = StationProgress.defaults(0) :: any
		old.intro, old.lesson = true, nil
		local read = StationProgress.sanitize(old, 0)
		expect(read.lesson).toBe(false)
		expect(StationIntro.lessonOwed(read)).toBe(true)
		expect(read.coins).toBe(StationProgress.defaults(0).coins)
		expect(same(StationProgress.sanitize(read, 0), read)).toBe(true)
	end)

	it("survives a read, a snapshot and the trip to the client", function()
		local p = StationProgress.defaults(0)
		p.intro, p.lesson = true, true
		expect(StationProgress.sanitize(p, 0).lesson).toBe(true)
		expect(StationProgress.snapshot(p, 5).lesson).toBe(true)
		expect(StationProgress.public(p).lesson).toBe(true)
	end)
end)

describe("The Wheel's access settings in the save (decision 0199, P14b)", function()
	it("starts a save with both off, and keeps a true as a true", function()
		local p = StationProgress.defaults(0)
		expect(p.assist).toBe(false)
		expect(p.calm).toBe(false)
		local on = StationProgress.defaults(0) :: any
		on.assist, on.calm = true, true
		local read = StationProgress.sanitize(on, 0)
		expect(read.assist).toBe(true)
		expect(read.calm).toBe(true)
		on.calm = false -- (each is its own: one on does not turn the other on)
		local one = StationProgress.sanitize(on, 0)
		expect(one.assist).toBe(true)
		expect(one.calm).toBe(false)
	end)

	it("reads only a true: a text, a number or a table is off", function()
		for _, junk in { "yes", 1, 0, {}, "true" } :: { any } do
			local p = StationProgress.defaults(0) :: any
			p.assist, p.calm = junk, junk
			local read = StationProgress.sanitize(p, 0)
			expect(read.assist).toBe(false)
			expect(read.calm).toBe(false)
		end
	end)

	it("gives a save from before them both off, and reads again the same", function()
		local old = StationProgress.defaults(0) :: any
		old.assist, old.calm = nil, nil
		local read = StationProgress.sanitize(old, 0)
		expect(read.assist).toBe(false)
		expect(read.calm).toBe(false)
		expect(same(StationProgress.sanitize(read, 0), read)).toBe(true)
	end)

	it("is set by setAccess as a pair, and anything but a true is off", function()
		local p = StationProgress.defaults(0)
		local back, ok = StationProgress.setAccess(p, true, false)
		expect(ok).toBe(true)
		expect(back.assist).toBe(true)
		expect(back.calm).toBe(false)
		StationProgress.setAccess(p, false, true)
		expect(p.assist).toBe(false)
		expect(p.calm).toBe(true)
		StationProgress.setAccess(p, "yes" :: any, 1 :: any)
		expect(p.assist).toBe(false)
		expect(p.calm).toBe(false)
	end)

	it("changes nothing of the sound or the rest of the save", function()
		local p = StationProgress.defaults(0)
		StationProgress.setSound(p, 4, 6, true)
		local coins, best = p.coins, p.best
		StationProgress.setAccess(p, true, true)
		expect(p.sound.music).toBe(4)
		expect(p.sound.effects).toBe(6)
		expect(p.sound.mute).toBe(true)
		expect(p.coins).toBe(coins)
		expect(p.best).toBe(best)
	end)

	it("survives a read, a snapshot and the trip to the client", function()
		local p = StationProgress.defaults(0)
		StationProgress.setAccess(p, true, true)
		expect(StationProgress.sanitize(p, 0).assist).toBe(true)
		expect(StationProgress.snapshot(p, 5).calm).toBe(true)
		local public = StationProgress.public(p)
		expect(public.assist).toBe(true)
		expect(public.calm).toBe(true)
	end)
end)

-- The clock the golden saves are read at: after every time they hold (`sanitize` clamps a time to it).
local NOW = 1798000000

type Golden = { file: string, version: number, animals: number, best: number, stars: { [number]: number } }
local GOLDEN: { Golden } = {
	{
		file = "tests/fakes/golden/StationsProfileV11.json",
		version = 11,
		animals = 4,
		best = 34,
		stars = { [3] = 2, [10] = 3, [25] = 1 },
	},
	{
		file = "tests/fakes/golden/StationsProfileV21.json",
		version = 21,
		animals = 6,
		best = 87,
		stars = { [3] = 2, [10] = 3, [25] = 1, [40] = 3, [80] = 2 },
	},
}

local function loadFile(file: string): any
	return serde.decode("json", fs.readFile(file))
end

local function tooNew(record: any): boolean -- (as StationsServer.server.luau's, which a spec below pins)
	return type(record) == "table" and type(record.version) == "number" and record.version > StationProgress.VERSION
end

local function stationStore(key: string, record: any)
	local store: any = FakeDataStore.new({ [key] = record })
	local clock = FakeDataStore.clock()
	local saves = SaveStore.new({
		store = store,
		defaults = StationProgress.defaults,
		sanitize = StationProgress.sanitize,
		snapshot = StationProgress.snapshot,
		wait = clock.wait,
		clock = clock.time,
		newId = function()
			return "golden"
		end,
		tooNew = tooNew,
	})
	return saves, store
end

describe("Golden saves: what old builds wrote, loaded by today's (decision 0168, REL-19)", function()
	for _, g in GOLDEN do
		it(`v{g.version}: is a save of its own version, from before the reel cards`, function()
			local record = loadFile(g.file)
			expect(record.version).toBe(g.version)
			expect(record.reels).toBeNil()
			expect(type(record.tour)).toBe("number") -- (the tutorial's step: what those builds wrote, not a flag)
			expect(tooNew(record)).toBe(false)
			expect(#record.animals).toBe(g.animals)
		end)

		it(`v{g.version}: loads through sanitize with everything it held, and no reel cards`, function()
			local record, before = loadFile(g.file), loadFile(g.file)
			local p = StationProgress.sanitize(record, NOW)
			expect(same(record, before)).toBe(true) -- (reading it changes nothing of the record)
			expect(p.version).toBe(StationProgress.VERSION)
			expect(`{p.coins} {p.xp} {p.best} {p.nextId}`).toBe(`{record.coins} {record.xp} {g.best} {record.nextId}`)
			expect(#p.animals).toBe(g.animals)
			for i, animal in record.animals do
				local got = p.animals[i]
				expect(`{got.id} {got.s} {got.v} {got.coat}`).toBe(`{animal.id} {animal.s} {animal.v} {animal.coat}`)
				expect(same(got.stats, animal.stats)).toBe(true)
				expect(same(got.trained, animal.trained)).toBe(true)
			end
			expect(same(p.team, record.team)).toBe(true)
			expect(#p.eggs).toBe(#record.eggs)
			for _, kind in RumbleData.CARD_KINDS do
				expect(p.cards[kind]).toBe(record.cards[kind])
			end
			for wave, stars in g.stars do
				expect(StationProgress.starsOf(p, wave)).toBe(stars)
			end
			expect(reelsTotal(p)).toBe(0)
			expect(p.lesson).toBe(false) -- (the lesson is owed to it, once)
			expect(p.assist).toBe(false) -- (the access settings: off)
			expect(p.calm).toBe(false)
			expect(StationIntro.lessonOwed(p)).toBe(true)
			expect(same(StationProgress.sanitize(p, NOW), p)).toBe(true)
		end)

		it(`v{g.version}: loads through the save store and is written back as this build's version`, function()
			local saves, store = stationStore("golden", loadFile(g.file))
			local session = saves:load("golden", NOW)
			expect(session.status).toBe("online")
			expect(session.profile.best).toBe(g.best)
			saves:apply("golden", function(p)
				p.reels.amp3 = 4
				return p
			end)
			saves:finish("golden", NOW + 1)
			local stored = store:read("golden")
			expect(`{stored.version} {stored.reels.amp3} {stored.reels.dbl} {stored.best}`).toBe(
				`{StationProgress.VERSION} 4 0 {g.best}`
			)
		end)
	end

	it("never loads or writes back a save a newer build wrote: the reel cards' bump is what protects them", function()
		local newer = StationProgress.defaults(NOW) :: any
		newer.version = StationProgress.VERSION + 1
		newer.reels = { amp3 = 5 }
		local saves, store = stationStore("golden", newer)
		expect(saves:load("golden", NOW).status).toBe("newer")
		expect(store.writes).toBe(0)
		expect(store:read("golden").reels.amp3).toBe(5)
		-- the server's own predicate and its pass-through (a spec of the real ones cannot run here, so their text is pinned)
		local server = code("src/stations/StationsServer.server.luau")
		local predicate =
			'tooNew = function(record)\n\t\treturn type(record) == "table" and type(record.version) == "number" and record.version > StationProgress.VERSION\n\tend,'
		expect(string.find(server, predicate, 1, true) ~= nil).toBe(true)
		expect(string.find(code("src/kit-roblox/modules/Saves.luau"), "tooNew = options.tooNew,", 1, true) ~= nil).toBe(
			true
		)
	end)
end)

describe("StationProgress.addReels (decision 0199, P11c)", function()
	local function total(p: StationProgress.Profile): number
		local n = 0
		for _, c in p.reels do
			n += c
		end
		return n
	end

	it("adds one of a card for each time its id comes, keeps the cap, and drops an id it does not know", function()
		local p = StationProgress.defaults(0)
		local back = StationProgress.addReels(p, { "amp3", "steady", "amp3", "nothing", "dbl" })
		expect(back).toBe(p)
		expect(`{p.reels.amp3} {p.reels.steady} {p.reels.dbl} {total(p)}`).toBe("2 1 1 4")
		expect(p.reels.nothing).toBeNil()
		p.reels.net = StationProgress.MAX_CARDS - 1
		StationProgress.addReels(p, { "net", "net", "net" })
		expect(p.reels.net).toBe(StationProgress.MAX_CARDS)
		StationProgress.addReels(p, {})
		expect(total(p)).toBe(4 + StationProgress.MAX_CARDS)
	end)

	it("writes a table of its own, because a snapshot shares the profile's: the old one is left as it was", function()
		local p = StationProgress.defaults(0)
		local shared = p.reels
		local snap = table.clone(p) -- (what `snapshot` and `public` hand out: the reels table is shared)
		StationProgress.addReels(p, { "pass" })
		expect(shared.pass).toBe(0)
		expect(snap.reels.pass).toBe(0)
		expect(p.reels.pass).toBe(1)
		expect(p.reels ~= shared).toBe(true)
	end)

	it("keeps what was added through a save and a load", function()
		local p = StationProgress.defaults(NOW)
		StationProgress.addReels(p, { "clutch", "clutch", "under" })
		local q = StationProgress.sanitize(p :: any, NOW + 5)
		expect(`{q.reels.clutch} {q.reels.under} {q.reels.amp3}`).toBe("2 1 0")
	end)
end)
