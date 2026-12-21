--!strict
local T = require("./framework")
local WheelQte = require("../src/shared/WheelQte")

local describe, it, expect = T.describe, T.it, T.expect
local Q = WheelQte

local STEP = Q.STEP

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
		for _, kind in Q.KINDS do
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
		for _, kind in Q.KINDS do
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
		for _, kind in Q.KINDS do
			local q, sent = drive(kind, 5, 77, 1, 1)
			local r = Q.replay(kind, 5, 77, 1, 1, sent)
			expect(r.hits).toBe(Q.hits(q))
			expect(r.grade).toBe(Q.result(q).grade)
			local again = Q.replay(kind, 5, 77, 1, 1, sent)
			expect(again.hits).toBe(r.hits)
		end
	end)

	it("replay: a script that sends nothing, or taps in a flood, does not win a timed QTE", function()
		for _, kind in { "strike", "skill", "echo", "reverse", "triple", "block" } do
			local flood: { Q.Input } = {}
			for i = 1, 300 do
				table.insert(flood, { t = i * 0.01, e = if kind == "block" then "U" else "tap" })
			end
			local r = Q.replay(kind, 3, 5, 1, 1, flood)
			expect(r.hits < 3).toBeTruthy()
		end
	end)
end)
