--!strict
local T = require("./framework")
local WheelQte = require("../src/shared/WheelQte")

local describe, it, expect = T.describe, T.it, T.expect
local Q = WheelQte

local STEP = Q.STEP

-- the nine first kinds and the three later ones (built before they are dealt or drawn, P17a)
local ALL: { string } = table.clone(Q.KINDS)
for _, kind in Q.LATER do
	table.insert(ALL, kind)
end

-- A bot that plays every QTE as well as a person could: it reads the run's own state and presses in the middle of
-- each window. It returns the result and the inputs it sent (with their times), which `replay` must reproduce.
local function drive(kind: string, n: number, seed: number, wm: number?, sl: number?)
	local q = Q.start(kind, n, seed, wm, sl)
	local sent: { Q.Input } = {}
	local t, tick = 0, 0
	local function send(e: string)
		table.insert(sent, { t = t, e = e })
		if e == "tap" then
			Q.tap(q)
		elseif e == "release" then
			Q.release(q)
		else
			Q.dir(q, e :: Q.Dir)
		end
	end
	while not q.done and tick < 120 * 90 do
		local s = q.st :: any
		if q.ph == "run" then
			if kind == "strike" then
				if s.ph == "ring" and math.abs(s.r - 0.4) <= s.half * 0.4 then
					send("tap")
				end
			elseif kind == "charge" then
				if s.ph == "ready" then
					send("tap")
				elseif s.ph == "hold" and math.abs(s.f - s.zone) <= s.half * 0.3 then
					send("release")
				end
			elseif kind == "flurry" then
				if tick % 6 == 0 then
					send("tap")
				end
			elseif kind == "block" then
				if s.ph == "show" then
					send(s.dir)
				end
			elseif kind == "chain" then
				if s.show then
					send(s.dirs[s.i + 1])
				end
			elseif kind == "skill" or kind == "echo" then
				if s.ph == "spin" and math.abs(s.th - s.zone) <= s.half * 0.4 then
					send("tap")
				end
			elseif kind == "triple" then
				if s.ph == "spin" and s.k < #s.zones and math.abs(s.th - s.zones[s.k + 1]) <= s.half * 0.4 then
					send("tap")
				end
			elseif kind == "reverse" then
				if s.ph == "spin" and math.abs(s.sd - s.zd) <= s.half * 0.4 then
					send("tap")
				end
			elseif kind == "combo" then
				if s.k < q.n and math.abs(s.L[s.k + 1] - s.t) <= s.w * 0.4 then
					send("tap")
				end
			elseif kind == "breakfree" then
				if tick % 6 == 0 then
					send(if s.last == "L" then "R" else "L")
				end
			elseif kind == "simon" then
				if s.ph == "repeat" and s.idx < #s.seq then
					send(s.seq[s.idx + 1])
				end
			end
		end
		Q.step(q, STEP)
		t += STEP
		tick += 1
	end
	return q, sent
end

describe("WheelQte", function()
	it(
		"counts a move's beats like the prototype: its presses or the kind's base, plus the card's value, at most 9",
		function()
			expect(Q.count("strike", 1, 0)).toBe(1)
			expect(Q.count("flurry", 1, 0)).toBe(3)
			expect(Q.count("flurry", 1, 2)).toBe(5)
			expect(Q.count("block", 3, 0)).toBe(3) -- a three-press move makes even a block three prompts
			expect(Q.count("chain", 3, 9)).toBe(9)
			expect(Q.count("skill", nil, nil)).toBe(1)
		end
	)

	it("grades hits over beats: all Perfect, two in three Great, one in three Good, else Miss", function()
		expect(Q.grade(3, 3)).toBe("P")
		expect(Q.grade(2, 3)).toBe("G")
		expect(Q.grade(1, 3)).toBe("O")
		expect(Q.grade(0, 3)).toBe("M")
		expect(Q.grade(1, 2)).toBe("O")
		expect(Q.grade(3, 4)).toBe("G")
		expect(Q.grade(2, 5)).toBe("O")
		expect(Q.grade(1, 5)).toBe("M")
		expect(Q.grade(6, 9)).toBe("G")
	end)

	it("can be won with perfect presses, every kind, any count, narrow to wide windows and slow motion", function()
		local seed = 1
		for _, kind in ALL do
			for _, n in { Q.BASE_N[kind], 4, 9 } do
				for _, wm in { 0.62, 1, 1.55 } do
					for _, sl in { 1, 1.3 } do
						seed += 1
						local q = drive(kind, n, seed, wm, sl)
						expect(q.done).toBeTruthy()
						expect(Q.hits(q)).toBe(q.n)
						expect(Q.result(q).grade).toBe("P")
					end
				end
			end
		end
	end)

	it("is lost with no input at all, every kind, and always ends", function()
		for _, kind in ALL do
			local q = Q.start(kind, 3, 7)
			Q.advance(q, 40)
			expect(q.done).toBeTruthy()
			expect(#q.res).toBe(3)
			expect(Q.hits(q)).toBe(0)
			expect(Q.result(q).grade).toBe("M")
		end
	end)

	it("takes no input during the title card, and none after it is done", function()
		local q = Q.start("strike", 1, 3)
		Q.advance(q, 0.2)
		Q.tap(q) -- still the title card
		expect(#q.res).toBe(0)
		Q.advance(q, 5)
		expect(q.done).toBeTruthy()
		local before = #q.res
		Q.tap(q)
		expect(#q.res).toBe(before)
	end)

	it("strike: a tap with the ring on the gold hits; too early and too late miss", function()
		local hit = Q.start("strike", 1, 3)
		Q.advance(hit, Q.START_GAP + 0.02 + 0.5) -- 0.5 s into the ring: inside 0.39 to 0.63
		Q.tap(hit)
		expect(hit.res[1]).toBe(true)
		local early = Q.start("strike", 1, 3)
		Q.advance(early, Q.START_GAP + 0.02 + 0.2)
		Q.tap(early)
		expect(early.res[1]).toBe(false)
		expect(early.why[1]).toBe("EARLY")
		local late = Q.start("strike", 1, 3)
		Q.advance(late, 5)
		expect(late.why[1]).toBe("LATE")
	end)

	it("charge: letting go in the gold hits; a quick tap is early; holding on is a miss without waiting", function()
		local q = Q.start("charge", 1, 5)
		Q.advance(q, Q.START_GAP + 0.1)
		local s = q.st :: any
		expect(s.ph).toBe("ready")
		Q.tap(q)
		Q.advance(q, s.zone * s.dur)
		Q.release(q)
		expect(q.res[1]).toBe(true)

		local quick = Q.start("charge", 1, 5)
		Q.advance(quick, Q.START_GAP + 0.1)
		Q.tap(quick)
		Q.advance(quick, 0.05)
		Q.release(quick)
		expect(quick.why[1]).toBe("EARLY")

		local long = Q.start("charge", 1, 5)
		Q.advance(long, Q.START_GAP + 0.1)
		Q.tap(long)
		Q.advance(long, 1.2) -- never lets go
		expect(long.done).toBeTruthy()
		expect(long.why[1]).toBe("TOO LONG")
	end)

	it("flurry: the gauge's taps decide the tiers (3 beats, 8 taps: 3 taps one, 6 two, 8 all three)", function()
		local function taps(count: number): number
			local q = Q.start("flurry", 3, 9)
			Q.advance(q, Q.START_GAP + 0.1)
			expect((q.st :: any).need).toBe(8)
			for _ = 1, count do
				Q.tap(q)
			end
			Q.advance(q, 5)
			return Q.hits(q)
		end
		expect(taps(2)).toBe(0)
		expect(taps(3)).toBe(1)
		expect(taps(5)).toBe(1)
		expect(taps(6)).toBe(2)
		expect(taps(8)).toBe(3)
		expect(taps(40)).toBe(3)
		for n, want in { [4] = 9, [6] = 10, [9] = 13 } do
			local q = Q.start("flurry", n, 9)
			expect((q.st :: any).need).toBe(want)
		end
	end)

	it("block and chain: only the arrow shown counts, and each prompt times out", function()
		local q = Q.start("block", 1, 11)
		Q.advance(q, Q.START_GAP + 0.6)
		local s = q.st :: any
		expect(s.ph).toBe("show")
		local wrong = if s.dir == "U" then "D" else "U"
		Q.dir(q, wrong :: Q.Dir)
		expect(q.res[1]).toBe(false)
		expect(q.why[1]).toBe("WRONG")

		local chain = Q.start("chain", 5, 12)
		local last = ""
		for _, d in (chain.st :: any).dirs do
			expect(d ~= last).toBeTruthy() -- never the same arrow twice running
			last = d
		end
		Q.advance(chain, 30)
		expect(chain.done).toBeTruthy()
		expect(Q.hits(chain)).toBe(0)
	end)

	it("triple: a sweep of three zones, then the rest; a tap just before a zone counts as its miss", function()
		local q = Q.start("triple", 4, 13)
		Q.advance(q, Q.START_GAP + 0.1)
		local s = q.st :: any
		expect(#s.zones).toBe(3)
		expect(s.zones[1] < s.zones[2] and s.zones[2] < s.zones[3]).toBeTruthy()
		local bot = drive("triple", 4, 13)
		expect(Q.hits(bot)).toBe(4)
		expect(#(bot.st :: any).zones).toBe(1) -- the second sweep held the fourth
	end)

	it("reverse: the needle flips each beat and speeds up to 1.35 times", function()
		local q = Q.start("reverse", 6, 14)
		local s = q.st :: any
		Q.advance(q, 10)
		expect(q.done).toBeTruthy()
		expect(s.k).toBe(6)
		expect(s.dir).toBe(1) -- six flips: back to clockwise
	end)

	it("echo: the zone is shown for 0.45 s with the needle parked, and then the needle starts", function()
		local q = Q.start("echo", 1, 15)
		Q.advance(q, Q.START_GAP + 0.2)
		local s = q.st :: any
		expect(s.ph).toBe("show")
		expect(s.th).toBe(0)
		Q.tap(q) -- ignored while it shows
		expect(#q.res).toBe(0)
		Q.advance(q, 0.5)
		expect(s.ph).toBe("spin")
	end)

	it("no timed window is narrower than MIN_HALF seconds either side, even at the smallest multiplier", function()
		local strike = Q.start("strike", 1, 1, 0.01).st :: any
		expect(strike.half * strike.T >= Q.MIN_HALF - 1e-9).toBeTruthy()
		local charge = Q.start("charge", 1, 1, 0.01).st :: any
		expect(charge.half * charge.dur >= Q.MIN_HALF - 1e-9).toBeTruthy()
		for _, kind in { "skill", "triple", "echo" } do
			local s = Q.start(kind, 1, 1, 0.01).st :: any
			expect(s.half / (360 / s.rot) >= Q.MIN_HALF - 1e-9).toBeTruthy()
		end
		local rev = Q.start("reverse", 1, 1, 0.01).st :: any
		expect(rev.half / (360 / rev.rot * 1.35) >= Q.MIN_HALF - 1e-9).toBeTruthy()
		expect(Q.start("strike", 1, 1, 0.01).wm).toBe(Q.WM_MIN)
	end)

	it(
		"keeps the prototype's windows at the default width (strike 0.14 of the ring, charge 0.125 of the bar)",
		function()
			local strike = Q.start("strike", 1, 1).st :: any
			expect(strike.half).toBe(0.14)
			expect(strike.T).toBe(0.85)
			expect((Q.start("charge", 1, 1).st :: any).half).toBe(0.125)
			expect((Q.start("skill", 1, 1).st :: any).half).toBe(27)
			expect((Q.start("echo", 1, 1).st :: any).half).toBe(33)
			expect((Q.start("triple", 3, 1).st :: any).half).toBe(19)
			expect((Q.start("reverse", 2, 1).st :: any).half).toBe(30)
		end
	)

	it(
		"holds the three later kinds apart from the nine first until they are drawn and dealt, each with its class and words",
		function()
			expect(table.concat(Q.LATER, ",")).toBe("combo,breakfree,simon")
			for _, kind in Q.LATER do
				expect(table.find(Q.KINDS, kind)).toBeNil()
			end
			expect(#Q.KINDS).toBe(9)
			expect(Q.CLASS.combo).toBe("ATTACK")
			expect(Q.CLASS.breakfree).toBe("DEFENCE")
			expect(Q.CLASS.simon).toBe("DEFENCE")
			for _, kind in ALL do
				expect(Q.BASE_N[kind] ~= nil).toBeTruthy()
				expect(#(Q.TITLE[kind] or "") > 0).toBeTruthy()
				expect(#(Q.HELP[kind] or "") > 0).toBeTruthy()
				expect(Q.CLASS[kind] ~= nil).toBeTruthy()
			end
			expect(Q.TITLE.combo).toBe("COMBO CHAIN")
			expect(Q.TITLE.breakfree).toBe("BREAK FREE")
			expect(Q.TITLE.simon).toBe("COUNTER PATTERN")
			expect(Q.BASE_N.combo).toBe(3)
			expect(Q.BASE_N.breakfree).toBe(3)
			expect(Q.BASE_N.simon).toBe(3)
		end
	)

	it(
		"combo: the orb lands on a schedule, a tap on a landing hits, and the three misses are early, ignored and late",
		function()
			local q = Q.start("combo", 5, 1)
			local s = q.st :: any
			local want = { 0.62, 1.02, 1.62, 2.02, 2.42 } -- (0.4 s apart, a half longer on every third hop)
			for i, at in want do
				expect(math.abs(s.L[i] - at) < 1e-9).toBeTruthy()
			end
			expect(s.w).toBe(0.115)
			Q.advance(q, Q.START_GAP + 0.1)
			Q.tap(q) -- (0.52 s before the first landing: too soon to count at all)
			expect(#q.res).toBe(0)
			Q.advance(q, s.L[1] - 0.2 - s.t) -- (0.2 s before it: inside 0.35 but outside the window)
			Q.tap(q)
			expect(#q.res).toBe(1)
			expect(q.res[1]).toBe(false)
			expect(q.why[1]).toBe("EARLY")
			Q.advance(q, s.L[2] - s.t) -- (to the second landing)
			Q.tap(q)
			expect(q.res[2]).toBe(true)
			Q.advance(q, 5) -- (no more taps: the rest are late)
			expect(q.done).toBeTruthy()
			expect(q.why[3]).toBe("LATE")
			expect(Q.hits(q)).toBe(1)
		end
	)

	it("combo: the window is 0.115 s a side, scaled by wm, and never under MIN_HALF", function()
		expect((Q.start("combo", 3, 1, 1.55).st :: any).w).toBe(0.115 * 1.55)
		expect((Q.start("combo", 3, 1, 0.01).st :: any).w).toBe(Q.MIN_HALF)
		expect((Q.start("combo", 3, 1, 0.62).st :: any).w >= Q.MIN_HALF).toBeTruthy()
		-- slowness stretches the schedule and not the window
		local slow = Q.start("combo", 3, 1, 1, 1.3).st :: any
		expect(math.abs(slow.L[1] - 0.62 * 1.3) < 1e-9).toBeTruthy()
		expect(slow.w).toBe(0.115)
	end)

	it(
		"breakfree: the gauge needs 8 alternating taps at n 3, fewer when wide and more when narrow, and tiers are the beats",
		function()
			expect((Q.start("breakfree", 3, 1).st :: any).need).toBe(8)
			expect((Q.start("breakfree", 3, 1, 1.55).st :: any).need).toBe(7)
			expect((Q.start("breakfree", 3, 1, 0.62).st :: any).need).toBe(9)
			expect((Q.start("breakfree", 6, 1).st :: any).need).toBe(10)
			expect(math.abs((Q.start("breakfree", 3, 1).st :: any).D - 1.7) < 1e-9).toBeTruthy()
			expect(math.abs((Q.start("breakfree", 6, 1).st :: any).D - 1.7 * 1.35) < 1e-9).toBeTruthy()
			local function played(taps: number): number
				local q = Q.start("breakfree", 3, 1)
				Q.advance(q, Q.START_GAP + 0.01)
				for i = 1, taps do
					Q.dir(q, if i % 2 == 1 then "L" else "R")
					Q.advance(q, 0.05)
				end
				Q.advance(q, 5)
				return Q.hits(q)
			end
			expect(played(2)).toBe(0)
			expect(played(3)).toBe(1) -- (3 of 8 is a third of the way)
			expect(played(6)).toBe(2)
			expect(played(8)).toBe(3)
			expect(played(20)).toBe(3)
		end
	)

	it(
		"breakfree: the same side twice stumbles, other presses do nothing, and no first tap in 1.3 s is stuck",
		function()
			local q = Q.start("breakfree", 3, 1)
			Q.advance(q, Q.START_GAP + 0.01)
			Q.dir(q, "U") -- (an arrow of the other kind)
			Q.tap(q) -- (a tap with no side)
			Q.release(q)
			expect((q.st :: any).taps).toBe(0)
			Q.dir(q, "L")
			Q.dir(q, "L") -- (the same side twice)
			expect(math.abs((q.st :: any).taps - 0.4) < 1e-9).toBeTruthy()
			expect((q.st :: any).stumble > 0).toBeTruthy()
			Q.dir(q, "R")
			expect(math.abs((q.st :: any).taps - 1.4) < 1e-9).toBeTruthy()
			-- a stumble first of all cannot take the gauge under nothing
			local p = Q.start("breakfree", 3, 1)
			Q.advance(p, Q.START_GAP + 0.01)
			Q.dir(p, "L")
			Q.dir(p, "L")
			Q.dir(p, "L")
			expect((p.st :: any).taps).toBe(0)
			local idle = Q.start("breakfree", 3, 1)
			Q.advance(idle, Q.START_GAP + 1.4)
			expect(idle.done).toBeTruthy()
			expect(idle.why[1]).toBe("STUCK")
			expect(Q.hits(idle)).toBe(0)
			local slow = Q.start("breakfree", 3, 1)
			Q.advance(slow, Q.START_GAP + 0.01)
			Q.dir(slow, "L")
			Q.advance(slow, 5)
			expect(slow.why[3]).toBe("SLOW")
		end
	)

	it(
		"simon: the pattern is played, then answered a step each; waves are of three; input while it plays does nothing",
		function()
			local function sizes(n: number): string
				return table.concat((Q.start("simon", n, 1).st :: any).sizes, ",")
			end
			expect(sizes(3)).toBe("3")
			expect(sizes(4)).toBe("3,1")
			expect(sizes(5)).toBe("3,2")
			expect(sizes(6)).toBe("3,3")
			expect(sizes(7)).toBe("3,3,1")
			expect(math.abs((Q.start("simon", 3, 1).st :: any).step - 0.30) < 1e-9).toBeTruthy()
			expect(math.abs((Q.start("simon", 3, 1, 0.62).st :: any).step - 0.30 * math.sqrt(0.62)) < 1e-9).toBeTruthy()
			local q = Q.start("simon", 4, 5)
			Q.advance(q, Q.START_GAP + 0.01)
			Q.dir(q, "U") -- (during the intro: ignored)
			Q.advance(q, 0.2)
			local s = q.st :: any
			expect(s.ph).toBe("watch")
			expect(#s.seq).toBe(3)
			Q.dir(q, s.seq[1]) -- (while the pattern plays: ignored)
			expect(#q.res).toBe(0)
			Q.advance(q, 0.12 + 3 * s.step + 0.06)
			expect(s.ph).toBe("repeat")
			local first = s.seq[1]
			Q.dir(q, first)
			expect(q.res[1]).toBe(true)
			local wrong = if s.seq[2] == "U" then "D" else "U"
			Q.dir(q, wrong :: any)
			expect(q.res[2]).toBe(false)
			expect(q.why[2]).toBe("WRONG")
			Q.dir(q, s.seq[3]) -- (the wrong one used its step, with no second try)
			expect(q.res[3]).toBe(true)
			expect(s.ph).toBe("between")
			Q.advance(q, 0.3)
			expect(s.ph).toBe("watch")
			expect(#s.seq).toBe(1) -- (the second wave is the one step left)
		end
	)

	it(
		"simon: a step not answered in 1.15 s is late, the pattern comes from the seed, and the whole QTE ends",
		function()
			local a, b = Q.start("simon", 3, 9), Q.start("simon", 3, 9)
			Q.advance(a, 0.7)
			Q.advance(b, 0.7)
			expect(table.concat((a.st :: any).seq, "")).toBe(table.concat((b.st :: any).seq, ""))
			local seen = {}
			for seed = 1, 12 do
				local q = Q.start("simon", 3, seed)
				Q.advance(q, 0.7)
				seen[table.concat((q.st :: any).seq, "")] = true
			end
			local kinds = 0
			for _ in seen do
				kinds += 1
			end
			expect(kinds > 3).toBeTruthy() -- (the pattern moves with the seed)
			local q = Q.start("simon", 3, 2)
			Q.advance(q, 0.7 + 1.0)
			expect(#q.res).toBe(0)
			Q.advance(q, 1.3)
			expect(q.why[1]).toBe("LATE")
			Q.advance(q, 10)
			expect(q.done).toBeTruthy()
			expect(#q.res).toBe(3)
		end
	)

	it("is seeded: the same seed gives the same QTE and a replay of the sent inputs gives the same result", function()
		local seen = {}
		for seed = 1, 8 do
			local q = Q.start("skill", 1, seed)
			Q.advance(q, 1)
			seen[math.floor((q.st :: any).zone)] = true
		end
		local count = 0
		for _ in seen do
			count += 1
		end
		expect(count > 1).toBeTruthy() -- the zone moves with the seed
		for _, kind in ALL do
			local q, sent = drive(kind, 5, 77, 1, 1)
			local r = Q.replay(kind, 5, 77, 1, 1, sent)
			expect(r.hits).toBe(Q.hits(q))
			expect(r.grade).toBe(Q.result(q).grade)
			local again = Q.replay(kind, 5, 77, 1, 1, sent)
			expect(again.hits).toBe(r.hits)
		end
	end)

	it("replay: a script that sends nothing, or taps in a flood, does not win a timed QTE", function()
		for _, kind in { "strike", "skill", "echo", "reverse", "triple", "block", "combo", "simon" } do
			local flood: { Q.Input } = {}
			for i = 1, 300 do
				table.insert(flood, { t = i * 0.01, e = if kind == "block" or kind == "simon" then "U" else "tap" })
			end
			local r = Q.replay(kind, 3, 5, 1, 1, flood)
			expect(r.hits < 3).toBeTruthy()
		end
	end)
end)
