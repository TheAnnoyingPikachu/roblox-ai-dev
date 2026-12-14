--!strict
-- The server's judging of Rumble Turns' presses (decision 0168, batch 3; QA sweep, SRV-6, SRV-2, RUM-6, RUM-22): the
-- grade of a press from its timestamp, how far a timestamp is believed, the clock on a phase, and what a client may
-- be told of a battle.
local T = require("./framework")
local RumbleRules = require("../src/shared/RumbleRules")
local StationConfig = require("../src/shared/StationConfig")
local StationRules = require("../src/shared/StationRules")

local describe, it, expect = T.describe, T.it, T.expect
type Ring = RumbleRules.Ring

local TIMING, MARK, WINDOW = RumbleRules.TIMING, RumbleRules.MARK, RumbleRules.WINDOW
local GAP = TIMING.gap

local function near(a: number?, b: number): boolean
	return a ~= nil and math.abs(a - b) < 1e-9
end

local function animal(s: string): StationRules.Owned
	return { s = s, stats = StationRules.versionStats(s) :: StationConfig.Stats }
end

-- A Lion (attack: Tap), a Rhino (defence: Stop), a Flamingo (utility: Combo) and an Elephant Titan (Mash).
local function battle(): RumbleRules.Battle
	local team = { animal("lion"), animal("rhino"), animal("flamingo"), animal("elephant") }
	local b = RumbleRules.new(team, 4, { "horn", "pods" }, 12345) :: RumbleRules.Battle
	for _, f in b.foes do
		f.hp, f.maxHp = 1e6, 1e6
	end
	return b
end

local function moves(b: RumbleRules.Battle, weight: number?): RumbleRules.Plan
	local acts = {}
	for i in b.team do
		table.insert(acts, { unit = i, kind = "move", move = weight or 1, target = 1 })
	end
	return { acts = acts }
end

local function tap(): Ring
	return { seg = 1, kind = "timed", want = "press", mark = MARK.tap, wide = 1, chains = true }
end
local function arrow(key: string, wide: number?): Ring
	return { seg = 1, kind = "timed", want = key, mark = MARK.tap, wide = wide or 1, chains = false }
end
local function combo(): Ring
	return { seg = 1, kind = "combo", keys = { "up", "left", "up" }, mark = MARK.tap, wide = 1, chains = true }
end
local function mash(): Ring
	return { seg = 1, kind = "mash", mark = MARK.tap, wide = 1, chains = true, rumble = true }
end

-- One Tap ring opened at 100 and pressed `ms` from its mark.
local function tapped(ms: number): string?
	local J = RumbleRules.judging({ tap() }, 100)
	RumbleRules.open(J, 1, 100)
	return RumbleRules.input(J, 1, "press", 100 + MARK.tap + ms / 1000)
end

describe("RumbleRules: how far a press's timestamp is believed", function()
	it("allows half the measured round trip plus the jitter, and never more than the cap", function()
		expect(RumbleRules.allowance(0)).toBe(TIMING.jitter)
		expect(near(RumbleRules.allowance(0.3), 0.15 + TIMING.jitter)).toBe(true)
		expect(near(RumbleRules.allowance(0.4), 0.2 + TIMING.jitter)).toBe(true)
		expect(RumbleRules.allowance(0.7)).toBe(TIMING.lag)
		expect(RumbleRules.allowance(60)).toBe(TIMING.lag)
		expect(RumbleRules.allowance(-5)).toBe(TIMING.jitter)
		expect(RumbleRules.allowance(0 / 0)).toBe(TIMING.jitter)
		expect(TIMING.lag < MARK.tap - WINDOW.good / 1000).toBe(true) -- (a claim cannot reach back past a ring's Good)
	end)

	it("believes a timestamp inside the allowance exactly, so an honest Perfect on a slow phone stays one", function()
		-- 250 ms each way (a round trip of 0.5 s) and the message 100 ms later still
		expect(RumbleRules.believed(50, 50.35, 0.5)).toBe(50)
		-- 150 ms each way, on time
		expect(RumbleRules.believed(50, 50.15, 0.3)).toBe(50)
		-- a wired player
		expect(RumbleRules.believed(50, 50.02, 0.03)).toBe(50)
	end)

	it("moves a timestamp from the future to its arrival: no time that has not passed on the server", function()
		expect(RumbleRules.believed(51, 50, 0.1)).toBe(50)
		expect(RumbleRules.believed(math.huge, 50, 0.1)).toBe(50)
		expect(RumbleRules.believed(0 / 0, 50, 0.1)).toBe(50)
	end)

	it("moves a timestamp older than the allowance up to it: a claimed delay buys nothing past the measured", function()
		expect(near(RumbleRules.believed(49, 50, 0.1), 50 - 0.05 - TIMING.jitter)).toBe(true)
		expect(RumbleRules.believed(0, 50, 10)).toBe(50 - TIMING.lag)
		expect(RumbleRules.believed(-math.huge, 50, 0)).toBe(50 - TIMING.jitter)
		-- bad jitter: the message came 400 ms after the press on a 100 ms round trip, so the press reads 200 ms late
		expect(near(RumbleRules.believed(50, 50.4, 0.1), 50.2)).toBe(true)
	end)
end)

-- A turn over the wire, as HudRumble and Rumble.luau run it: the client opens each ring, sends each key with the time
-- it went down, and judges with the same rules; each message reaches the server `delay(i)` seconds later (never out
-- of order) and is believed as far as `ping` allows. Returns the client's grades and the server's.
local function wired(delay: (i: number) -> number, ping: number): (string, string, RumbleRules.Judging, number)
	local rings = { tap(), combo(), mash(), tap() }
	local C, S = RumbleRules.judging(rings, 50), RumbleRules.judging(rings, 50)
	local t, sent, arrival = 50, 0, 0
	local function send(n: number, key: string, at: number)
		sent += 1
		arrival = math.max(arrival, at + delay(sent))
		local believed = RumbleRules.believed(at, arrival, ping)
		if key == "open" then
			RumbleRules.open(S, n, believed)
		else
			RumbleRules.input(S, n, key, believed)
		end
	end
	local function ring(n: number, keys: { { any } })
		local start = RumbleRules.open(C, n, t) :: number
		send(n, "open", t)
		for _, k in keys do
			RumbleRules.input(C, n, k[1], start + k[2])
			send(n, k[1], start + k[2])
			t = start + k[2]
		end
		if C.at == n then -- it runs out
			t = start + RumbleRules.MASH_SECONDS + 0.01
			RumbleRules.settle(C, t)
			send(n, "end", t)
		end
		t += 0.15 -- (the grade shows)
	end
	ring(1, { { "press", MARK.tap } })
	ring(2, { { "up", 0.3 }, { "left", 0.6 }, { "up", 0.9 } })
	local presses = {}
	for i = 1, RumbleRules.MASH.perfect do
		table.insert(presses, { "press", i * 0.13 })
	end
	ring(3, presses)
	ring(4, { { "press", MARK.tap + 0.1 } })
	local function said(J: RumbleRules.Judging): string
		return `{J.grades[1]} {J.grades[2]} {J.grades[3]} {J.grades[4]} {J.mash}`
	end
	return said(C), said(S), S, arrival
end

describe("RumbleRules: a turn judged over the wire", function()
	it("gives a slow phone with jitter the grades its own screen showed", function()
		local jitter = { 0.02, 0.09, 0, 0.05, 0.1, 0.03, 0.07 }
		local client, server, S, last = wired(function(i)
			return 0.15 + jitter[i % #jitter + 1] -- 150 to 250 ms one way
		end, 0.4)
		expect(client).toBe("perfect perfect perfect great 14")
		expect(server).toBe(client)
		expect(RumbleRules.finish(S, last)).toBeTruthy()
	end)

	it("judges a press whose message came later than the allowance as later than it was, never as earlier", function()
		local client, server = wired(function(i)
			return if i == 2 then 0.5 else 0.05 -- the first Tap's key hangs for half a second
		end, 0.1)
		expect(client).toBe("perfect perfect perfect great 14")
		-- believed 0.5 - (0.05 + 0.15) = 0.3 s after the mark: past the Good window
		expect(server).toBe("miss perfect perfect great 14")
	end)

	it("gives a client that backdates every press no more than the allowance", function()
		-- a script answering 0.2 s late on each ring that claims it was on time: with a ping of 100 ms it is believed
		local rings = { tap() }
		local S = RumbleRules.judging(rings, 0)
		RumbleRules.open(S, 1, 0)
		local late = MARK.tap + 0.2
		expect(RumbleRules.input(S, 1, "press", RumbleRules.believed(MARK.tap, late, 0.1))).toBe("perfect")
		-- 0.5 s late is not: it is taken to be 0.3 s late
		S = RumbleRules.judging(rings, 0)
		RumbleRules.open(S, 1, 0)
		expect(RumbleRules.input(S, 1, "press", RumbleRules.believed(MARK.tap, MARK.tap + 0.5, 0.1))).toBeNil()
		expect(S.grades[1]).toBe("miss") -- (it had run out)
	end)
end)

describe("RumbleRules: a press's grade from its timestamp", function()
	it("grades a Tap by how far from the mark the key went down, with judge's windows", function()
		expect(tapped(0)).toBe("perfect")
		expect(tapped(-80)).toBe("perfect")
		expect(tapped(81)).toBe("great")
		expect(tapped(-159)).toBe("great")
		expect(tapped(161)).toBe("good")
		expect(tapped(279)).toBe("good")
		expect(tapped(-281)).toBe("miss")
	end)

	it("puts a Stop's mark later than a Tap's", function()
		local b = battle()
		local rings = RumbleRules.rings(RumbleRules.presses(b, moves(b)))
		expect(`{rings[1].kind} {rings[1].want} {rings[1].mark}`).toBe(`timed press {MARK.tap}`)
		expect(`{rings[2].kind} {rings[2].want} {rings[2].mark}`).toBe(`timed press {MARK.stop}`)
		expect(`{rings[3].kind} {#(rings[3].keys :: { string })}`).toBe("combo 3")
		expect(`{rings[4].kind} {rings[4].chains}`).toBe("mash true")
		local J = RumbleRules.judging(rings, 0)
		RumbleRules.open(J, 1, 0)
		RumbleRules.input(J, 1, "press", MARK.tap)
		local start = RumbleRules.open(J, 2, 5) :: number
		expect(RumbleRules.input(J, 2, "press", start + MARK.stop)).toBe("perfect")
	end)

	it("drops a press in a timed ring's first moment and grades the next one (QA sweep, RUM-6)", function()
		local J = RumbleRules.judging({ tap() }, 100)
		RumbleRules.open(J, 1, 100)
		expect(RumbleRules.judge(-800)).toBe("miss") -- (what the press below scored before)
		expect(RumbleRules.input(J, 1, "press", 100.1)).toBeNil()
		expect(RumbleRules.input(J, 1, "left", 100.29)).toBeNil()
		expect(J.at).toBe(1)
		expect(RumbleRules.input(J, 1, "press", 100 + MARK.tap)).toBe("perfect")
	end)

	it("never drops a press inside a wide dodge's Good window", function()
		local wide = 1.5 * RumbleRules.SMOKE -- the quickest animal behind a Smoke Gourd
		local J = RumbleRules.judging({ arrow("left", wide) }, 0)
		RumbleRules.open(J, 1, 0)
		expect(MARK.tap - WINDOW.good * wide / 1000 < TIMING.early).toBe(true)
		expect(RumbleRules.input(J, 1, "left", 0.28)).toBe("good")
	end)

	it("makes the wrong arrow a Miss and ignores a press where an arrow is wanted", function()
		local J = RumbleRules.judging({ arrow("left"), tap() }, 0)
		RumbleRules.open(J, 1, 0)
		expect(RumbleRules.input(J, 1, "press", 0.5)).toBeNil()
		expect(RumbleRules.input(J, 1, "right", 0.9)).toBe("miss")
		RumbleRules.open(J, 2, 2)
		expect(RumbleRules.input(J, 2, "up", 2.9)).toBe("miss") -- (a direction when a press was wanted)
	end)

	it("grades a combo by when its third right key went down; a wrong key is a Miss at once", function()
		local J = RumbleRules.judging({ combo(), combo(), combo() }, 0)
		RumbleRules.open(J, 1, 0)
		expect(RumbleRules.input(J, 1, "up", 0.3)).toBeNil()
		expect(RumbleRules.input(J, 1, "press", 0.4)).toBeNil() -- (not an arrow: nothing)
		expect(RumbleRules.input(J, 1, "left", 0.6)).toBeNil()
		expect(RumbleRules.input(J, 1, "up", 1.0)).toBe("perfect")
		local s = RumbleRules.open(J, 2, 2) :: number
		RumbleRules.input(J, 2, "up", s + 0.5)
		expect(RumbleRules.input(J, 2, "up", s + 0.6)).toBe("miss")
		s = RumbleRules.open(J, 3, 5) :: number
		RumbleRules.input(J, 3, "up", s + 0.5)
		RumbleRules.input(J, 3, "left", s + 1.0)
		expect(RumbleRules.input(J, 3, "up", s + RumbleRules.COMBO_SECONDS.great + 0.1)).toBe("good")
		expect(J.chain).toBe(2)
	end)

	it("counts a mash's presses for its two seconds from its start, however late the first one comes", function()
		local J = RumbleRules.judging({ mash() }, 0)
		RumbleRules.open(J, 1, 0)
		for k = 1, 10 do -- a late start: nothing for the first second, then ten in the second
			expect(RumbleRules.input(J, 1, "press", 1 + k * 0.09)).toBeNil()
		end
		RumbleRules.input(J, 1, "up", 1.95) -- (not a press)
		expect(RumbleRules.input(J, 1, "press", RumbleRules.MASH_SECONDS + 0.01)).toBeNil() -- too late: dropped
		expect(J.at).toBe(0)
		expect(`{J.grades[1]} {J.mash}`).toBe("great 10")
	end)

	it("fills RUMBLE! at the mash that scores Perfect (QA sweep, RUM-22)", function()
		expect(RumbleRules.RUMBLE_MASH).toBe(RumbleRules.MASH.perfect)
		local function hit(n: number): number
			local b = battle()
			b.rumble = RumbleRules.FULL
			local plan: RumbleRules.Plan = { acts = {}, rumble = true }
			for i in b.team do
				table.insert(plan.acts, { unit = i, kind = "guard" })
			end
			local p = { "perfect" }
			for _, u in b.team do
				if u.role == "titan" then
					table.insert(p, "miss") -- (its Roar's press: unheard, so it adds nothing to the RUMBLE!)
				end
			end
			local events = RumbleRules.resolve(b, plan, { p = p :: any, mash = n }) :: { any }
			for _, e in events do
				if e.t == "rumble" then
					return e.hits[1].dmg
				end
			end
			error("no rumble")
		end
		expect(math.abs(hit(14) - 2 * hit(0)) <= 1).toBe(true)
		expect(hit(200)).toBe(hit(14))
	end)
end)

describe("RumbleRules: the clock on a press phase (QA sweep, SRV-2)", function()
	it("opens a ring no sooner than the gap after the one before ended", function()
		local J = RumbleRules.judging({ tap(), tap() }, 100)
		expect(RumbleRules.open(J, 1, 99)).toBe(100) -- not before the phase opened
		RumbleRules.input(J, 1, "press", 100 + MARK.tap)
		expect(near(RumbleRules.open(J, 2, 100 + MARK.tap), 100 + MARK.tap + GAP)).toBe(true)
		-- so a press on the client's own mark reads early by the time the client jumped
		expect(RumbleRules.input(J, 2, "press", 100 + 2 * MARK.tap)).toBe(RumbleRules.judge(-GAP * 1000, 1))
	end)

	it("refuses to finish while a ring runs, and takes its grades once it has run out", function()
		local J = RumbleRules.judging({ tap() }, 0)
		RumbleRules.open(J, 1, 0)
		local out, why = RumbleRules.finish(J, MARK.tap + 0.1)
		expect(out).toBeNil()
		expect(why).toBe("early")
		expect(J.at).toBe(1)
		expect(RumbleRules.input(J, 1, "press", MARK.tap)).toBe("perfect") -- (the refusal changed nothing)
		out = RumbleRules.finish(J, 1)
		expect(table.concat((out :: any).p, " ")).toBe("perfect")
	end)

	it("a client that sends nothing gets every press a Miss, and no sooner than the rings take", function()
		local rings = { tap(), combo(), mash() }
		local J = RumbleRules.judging(rings, 50)
		local whole = (MARK.tap + WINDOW.good / 1000) + GAP + RumbleRules.COMBO_SECONDS.good + GAP + 2
		expect(RumbleRules.finish(J, 50)).toBeNil()
		expect(RumbleRules.finish(J, 50 + whole - 0.01)).toBeNil()
		expect(`{J.done} {J.free}`).toBe("0 50") -- (a refusal changes nothing)
		local out = RumbleRules.finish(J, 50 + whole + 0.01) :: { p: { string }, mash: number }
		expect(`{table.concat(out.p, " ")} {out.mash}`).toBe("miss miss miss 0")
	end)

	it("finishes a phase with no ring at once (every animal on Guard)", function()
		local out = RumbleRules.finish(RumbleRules.judging({}, 7), 7) :: { p: { string }, mash: number }
		expect(#out.p).toBe(0)
	end)

	it("drops a key sent early: for a ring not open yet, or stamped before its ring opened", function()
		local J = RumbleRules.judging({ tap(), tap() }, 0)
		expect(RumbleRules.input(J, 1, "press", MARK.tap)).toBeNil() -- nothing is open
		RumbleRules.open(J, 1, 1)
		expect(RumbleRules.input(J, 2, "press", 1 + MARK.tap)).toBeNil() -- the next ring's
		expect(RumbleRules.input(J, 1, "press", 0.5)).toBeNil() -- before it opened
		expect(RumbleRules.input(J, 1, "press", 1 + MARK.tap)).toBe("perfect")
	end)

	it("drops a key sent twice and an opening sent twice", function()
		local J = RumbleRules.judging({ tap(), tap() }, 0)
		expect(RumbleRules.open(J, 1, 0)).toBe(0)
		expect(RumbleRules.open(J, 1, 0.5)).toBeNil() -- (it does not start again)
		expect(RumbleRules.input(J, 1, "press", MARK.tap + 0.2)).toBe("good")
		expect(RumbleRules.input(J, 1, "press", MARK.tap)).toBeNil()
		expect(RumbleRules.open(J, 1, 1.5)).toBeNil() -- closed: no second go
		expect(J.grades[1]).toBe("good")
	end)

	it("drops what is sent past the phase's last ring", function()
		local J = RumbleRules.judging({ tap() }, 0)
		expect(RumbleRules.open(J, 2, 0)).toBeNil()
		expect(RumbleRules.open(J, 0, 0)).toBeNil()
		expect(RumbleRules.open(J, 1.5, 0)).toBeNil()
		expect(RumbleRules.input(J, 2, "press", MARK.tap)).toBeNil()
		RumbleRules.open(J, 1, 0)
		RumbleRules.input(J, 1, "press", MARK.tap)
		expect(RumbleRules.input(J, 1, "press", MARK.tap + 0.05)).toBeNil()
		expect(#(RumbleRules.finish(J, 1) :: any).p).toBe(1)
	end)

	it("makes a skipped ring a Miss that takes its full length", function()
		local J = RumbleRules.judging({ mash(), tap(), tap() }, 0)
		-- RUMBLE!'s mash and a Tap never opened: the third ring cannot open before they would have ended
		local start = RumbleRules.open(J, 3, 0.1) :: number
		expect(near(start, 2 + GAP + MARK.tap + WINDOW.good / 1000 + GAP)).toBe(true)
		expect(`{J.grades[1]} {J.grades[2]} {J.mash}`).toBe("miss miss 0")
		expect(RumbleRules.open(J, 2, 9)).toBeNil() -- (no going back)
	end)

	it("ends a ring left open by the next one's opening as it stands, at its full length", function()
		local J = RumbleRules.judging({ tap(), tap() }, 0)
		RumbleRules.open(J, 1, 0)
		expect(near(RumbleRules.open(J, 2, 0.5), MARK.tap + WINDOW.good / 1000 + GAP)).toBe(true)
		expect(J.grades[1]).toBe("miss")
	end)

	it("lets a lesson's ring come round again while nothing is pressed, and never outside a lesson", function()
		local J = RumbleRules.judging({ tap(), tap() }, 0, true)
		for round = 1, 5 do -- left alone it waits for its player, as often as it takes
			RumbleRules.open(J, 1, round * 3)
			RumbleRules.settle(J, round * 3 + 2)
			expect(`{J.at} {J.grades[1]} {RumbleRules.again(J, 1)}`).toBe("0 miss true")
		end
		expect(RumbleRules.open(J, 1, 20)).toBe(20) -- round again
		expect(J.grades[1]).toBeNil()
		expect(RumbleRules.input(J, 1, "press", 20 + MARK.tap)).toBe("perfect") -- done right: it is over
		expect(RumbleRules.again(J, 1)).toBe(false)
		expect(RumbleRules.open(J, 1, 22)).toBeNil()
		local paid = RumbleRules.judging({ tap() }, 0)
		RumbleRules.open(paid, 1, 0)
		RumbleRules.settle(paid, 2)
		expect(RumbleRules.open(paid, 1, 2.5)).toBeNil()
	end)

	it("lets a lesson's missed ring come round twice more, then takes the Miss (QA sweep, PLAY-9)", function()
		local J = RumbleRules.judging({ combo(), tap() }, 0, true)
		for try = 1, RumbleRules.LESSON_TRIES do
			expect(RumbleRules.open(J, 1, try * 5) ~= nil).toBe(true)
			expect(RumbleRules.input(J, 1, "left", try * 5 + 0.5)).toBe("miss") -- (the combo wants another arrow)
			expect(`{try} {RumbleRules.again(J, 1)}`).toBe(`{try} {try < RumbleRules.LESSON_TRIES}`)
		end
		expect(RumbleRules.open(J, 1, 30)).toBeNil() -- three tries: the turn goes on with the Miss
		expect(`{J.grades[1]} {J.chain}`).toBe("miss 0")
		-- a ring before the last closed one never comes back, and a paid battle's Miss stands at once
		RumbleRules.open(J, 2, 31)
		RumbleRules.input(J, 2, "press", 31 + MARK.tap)
		expect(RumbleRules.again(J, 1)).toBe(false)
		local paid = RumbleRules.judging({ combo() }, 0)
		RumbleRules.open(paid, 1, 0)
		RumbleRules.input(paid, 1, "left", 0.5)
		expect(RumbleRules.open(paid, 1, 2)).toBeNil()
		-- the third try done right is the ring's grade, and its press joins the chain
		local K = RumbleRules.judging({ tap() }, 0, true)
		for try = 1, 2 do
			RumbleRules.open(K, 1, try * 5)
			RumbleRules.settle(K, try * 5 + 0.2)
			expect(RumbleRules.input(K, 1, "up", try * 5 + 0.5)).toBe("miss") -- (an arrow where a press was wanted)
		end
		RumbleRules.open(K, 1, 20)
		expect(RumbleRules.input(K, 1, "press", 20 + MARK.tap)).toBe("perfect")
		expect((RumbleRules.finish(K, 30) :: any).p[1]).toBe("perfect")
		expect(K.chain).toBe(1)
	end)

	it("does not count the rounds a lesson's ring was left alone as tries (seen in Studio, 2026-12-13)", function()
		local J = RumbleRules.judging({ tap(), tap() }, 0, true)
		for round = 1, 4 do -- a child watches it go round four times
			RumbleRules.open(J, 1, round * 3)
			RumbleRules.settle(J, round * 3 + 2)
		end
		for try = 1, RumbleRules.LESSON_TRIES do -- then misses: still two more goes
			expect(RumbleRules.open(J, 1, 20 + try * 5) ~= nil).toBe(true)
			RumbleRules.settle(J, 20 + try * 5 + 0.2)
			expect(RumbleRules.input(J, 1, "up", 20 + try * 5 + 0.5)).toBe("miss")
			expect(`{try} {RumbleRules.again(J, 1)}`).toBe(`{try} {try < RumbleRules.LESSON_TRIES}`)
		end
	end)

	it("does not take the client's word that a ring ran out for a key", function()
		local J = RumbleRules.judging({ tap() }, 0, true)
		RumbleRules.open(J, 1, 0)
		expect(RumbleRules.input(J, 1, "end", MARK.tap)).toBeNil() -- (on the mark: no grade, and the ring stays open)
		expect(`{J.at} {J.touched}`).toBe("1 false")
		RumbleRules.settle(J, 2)
		expect(RumbleRules.open(J, 1, 2.5)).toBe(2.5) -- still untouched: the lesson's ring comes round again
	end)

	it("drops a mash's or a combo's key stamped before its ring could open", function()
		local J = RumbleRules.judging({ tap(), mash(), combo() }, 0)
		RumbleRules.open(J, 1, 0)
		RumbleRules.input(J, 1, "press", MARK.tap) -- the next ring opens no sooner than the gap after
		local second = MARK.tap + GAP
		expect(RumbleRules.open(J, 2, MARK.tap + GAP / 2)).toBe(second)
		RumbleRules.input(J, 2, "press", second - 0.01)
		RumbleRules.input(J, 2, "press", second + 0.1)
		expect(J.count).toBe(1)
		RumbleRules.settle(J, 4)
		local third = second + RumbleRules.MASH_SECONDS + GAP
		expect(RumbleRules.open(J, 3, third - 0.05)).toBe(third)
		expect(RumbleRules.input(J, 3, "down", third - 0.01)).toBeNil() -- (a wrong arrow, but before the ring: no Miss)
		expect(J.at).toBe(3)
	end)

	it("gives a wasted card's rings no grade and no time when the client never opens them", function()
		local card = tap()
		card.seg, card.need = 2, 3
		local after = tap()
		after.seg = 3
		-- the card is the turn's last: the phase finishes as soon as the ring before it has closed
		local J = RumbleRules.judging({ tap(), card, table.clone(card) }, 0)
		RumbleRules.open(J, 1, 0)
		RumbleRules.input(J, 1, "press", MARK.tap)
		local out = RumbleRules.finish(J, MARK.tap + 0.05) :: any
		expect(`{#out.p} {out.p[1]} {J.fires[2]}`).toBe("1 perfect false")
		-- a move comes after the card: its ring opens the gap after the last one, not a card's length later
		J = RumbleRules.judging({ tap(), card, table.clone(card), after }, 0)
		RumbleRules.open(J, 1, 0)
		RumbleRules.input(J, 1, "press", MARK.tap)
		expect(RumbleRules.open(J, 4, MARK.tap + 0.02)).toBe(MARK.tap + GAP)
		expect(`{J.grades[2]} {J.grades[3]}`).toBe("nil nil")
	end)

	it("runs a power card's rings only when the server's own chain reached its need", function()
		local b = battle()
		table.insert(b.hand, { id = 900, suit = "attack", stars = 1 })
		b.stamina = 10
		local plan = moves(b)
		plan.acts[1].card = 900
		local segs = RumbleRules.presses(b, plan)
		local rings = RumbleRules.rings(segs)
		expect(`{#rings} {rings[5].need} {rings[6].need}`).toBe("6 3 3")
		-- the chain is 2 of 3 (a Miss on the Stop and on the mash): the card's rings do not open and take no time
		local J = RumbleRules.judging(rings, 0)
		local t = 0
		local function ring(n: number, keys: { string }, after: number): string?
			local start, g = RumbleRules.open(J, n, t) :: number, nil
			for _, k in keys do
				g = RumbleRules.input(J, n, k, start + after)
			end
			t = start + after + 0.3
			return g
		end
		ring(1, { "press" }, MARK.tap)
		ring(2, { "up" }, MARK.stop) -- the wrong way: a Miss
		ring(3, rings[3].keys :: { string }, 1)
		RumbleRules.open(J, 4, t)
		for _ = 1, 3 do
			RumbleRules.input(J, 4, "press", J.start + 1)
		end
		t = J.start + 2.3
		expect(RumbleRules.open(J, 5, t)).toBeNil()
		expect(RumbleRules.open(J, 6, t)).toBeNil()
		local out = RumbleRules.finish(J, t) :: { p: { string }, mash: number }
		expect(table.concat(out.p, " ")).toBe("perfect miss perfect miss")
		local events = RumbleRules.resolve(b, plan, out) :: { any } -- (the grades fit the turn as the rules walk it)
		expect(events ~= nil).toBe(true)
		local wasted = false
		for _, e in events do
			wasted = wasted or (e.t == "card" and e.fired == false)
		end
		expect(wasted).toBe(true)
	end)

	it("lets the client's judging take the server's grade for a closed ring, its chain with it", function()
		local J = RumbleRules.judging({ tap(), tap() }, 0)
		RumbleRules.open(J, 1, 0)
		RumbleRules.input(J, 1, "press", MARK.tap)
		RumbleRules.open(J, 2, 2)
		RumbleRules.amend(J, 2, "miss") -- still open: nothing
		RumbleRules.amend(J, 1, "nonsense")
		expect(`{J.grades[1]} {J.grades[2]} {J.chain}`).toBe("perfect nil 1")
		RumbleRules.amend(J, 1, "miss")
		expect(`{J.grades[1]} {J.chain}`).toBe("miss 0")
		RumbleRules.amend(J, 1, "great")
		RumbleRules.amend(J, 1, "good")
		expect(`{J.grades[1]} {J.chain}`).toBe("good 1")
	end)

	it("gives a fired card's unopened rings a Miss each, and the turn still resolves", function()
		local b = battle()
		table.insert(b.hand, { id = 900, suit = "attack", stars = 1 })
		b.stamina = 10
		local plan = moves(b)
		plan.acts[1].card = 900
		local rings = RumbleRules.rings(RumbleRules.presses(b, plan))
		local J = RumbleRules.judging(rings, 0)
		J.chain = 3 -- (as if the four moves' presses had scored three)
		J.done, J.grades = 4, { "perfect", "perfect", "perfect", "miss" }
		local out = RumbleRules.finish(J, 100) :: { p: { string }, mash: number }
		expect(table.concat(out.p, " ")).toBe("perfect perfect perfect miss miss miss")
		expect(RumbleRules.resolve(b, plan, out) ~= nil).toBe(true)
	end)

	it("makes the Legion's rings from its dodges: an arrow or BLOCK!, as wide as the animal hit is quick", function()
		local b = battle()
		local plan = moves(b)
		RumbleRules.resolve(b, plan, { p = { "good", "good", "good", "good" } })
		expect(b.phase).toBe("dodge")
		b.smoke = true
		local rings = RumbleRules.dodgeRings(b)
		expect(#rings).toBe(#b.dodges)
		for k, d in b.dodges do
			local r = rings[k]
			local block = d.press.kind == "stop"
			expect(r.want).toBe(if block then "press" else (d.press.keys :: { string })[1])
			expect(r.mark).toBe(if block then MARK.stop else MARK.tap)
			expect(r.wide).toBe(b.team[d.unit].wide * RumbleRules.SMOKE)
			expect(r.chains).toBe(false)
		end
		-- judged, the grades are what `dodge` takes
		local J = RumbleRules.judging(rings, 0)
		for n, r in rings do
			local start = RumbleRules.open(J, n, J.free + 1) :: number
			RumbleRules.input(J, n, r.want :: string, start + r.mark)
		end
		local out = RumbleRules.finish(J, J.free) :: { p: { string }, mash: number }
		expect(#out.p).toBe(#rings)
		expect(RumbleRules.dodge(b, out.p) ~= nil).toBe(true)
	end)
end)

describe("RumbleRules: what a client is told of a battle (QA sweep, SRV-6, SRV-14, RUM-25)", function()
	it("leaves out the seed, the deck, the coming waves and what the screen never reads", function()
		local b = battle()
		local seen = RumbleRules.public(b)
		expect(seen.seed).toBe(0)
		expect(#seen.deck + #seen.pays + #seen.start).toBe(0)
		expect(seen.began).toBeNil()
		expect(#seen.waves).toBe(#b.waves)
		for _, wave in seen.waves do
			expect(#wave).toBe(0)
		end
		expect(`{b.seed} {#b.deck > 0} {#b.start} {b.began ~= nil}`).toBe("12345 true 4 true") -- (the battle is whole)
		expect(#seen.hand).toBe(#b.hand)
		expect(seen.foes[1].target).toBe(b.foes[1].target) -- this turn's, shown while planning
	end)

	it("draws the presses from `keys`, not from the seed, so the client draws the same ones", function()
		local b = battle()
		local plan = moves(b, 4)
		local function keys(x: RumbleRules.Battle): string
			local out = {}
			for _, seg in RumbleRules.presses(x, plan) do
				for _, p in seg.presses do
					table.insert(out, p.kind .. table.concat(p.keys or {}, ""))
				end
			end
			return table.concat(out, " ")
		end
		local before = keys(b)
		expect(keys(RumbleRules.public(b))).toBe(before)
		b.seed = 777
		expect(keys(b)).toBe(before)
		b.keys = 777
		expect(keys(b) ~= before).toBe(true)
	end)

	it("plans and forecasts on what the client has as on the battle, through a turn that wins the level", function()
		local b = battle()
		table.insert(b.hand, { id = 900, suit = "attack", stars = 1 })
		b.stamina = 10
		b.wave = #b.waves
		b.foes = { b.foes[1] }
		b.foes[1].hp = 1
		local plan = moves(b)
		plan.acts[1].card = 900
		local seen = RumbleRules.public(b)
		expect(RumbleRules.check(seen, plan)).toBe(RumbleRules.check(b, plan))
		local mine, theirs = RumbleRules.forecast(seen, plan), RumbleRules.forecast(b, plan)
		expect(`{mine.gain} {mine.damage} {#mine.rows}`).toBe(`{theirs.gain} {theirs.damage} {#theirs.rows}`)
		expect(RumbleRules.reach(seen, plan).presses).toBe(RumbleRules.reach(b, plan).presses)
		-- and one that only clears a wave
		local c = battle()
		c.foes = { c.foes[1] }
		c.foes[1].hp = 1
		expect(RumbleRules.forecast(RumbleRules.public(c), moves(c)).gain).toBe(RumbleRules.forecast(c, moves(c)).gain)
	end)
end)
