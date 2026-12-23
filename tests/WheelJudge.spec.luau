--!strict
-- WheelJudge (decision 0199, P6): the server's judge keeps a run equal to the person's mirror of it, believes a reel
-- stop and a QTE's presses only as far as the time that has gone by, replays a QTE itself, and refuses what the wire,
-- the order of the inputs or the rules do not allow.
local T = require("./framework")
local W = require("../src/shared/WheelDuelRules")
local StationIntro = require("../src/shared/StationIntro")
local WheelLesson = require("../src/shared/WheelLesson")
local WheelQte = require("../src/shared/WheelQte")
local WheelShow = require("../src/shared/WheelShow")
local WheelCampaign = require("../src/shared/WheelCampaign")
local J = require("../src/shared/WheelJudge")

local describe, it, expect = T.describe, T.it, T.expect

local function dice(seed: number): () -> number
	local x = seed * 7919 + 1
	return function()
		x = (x * 48271) % 2147483647
		return x / 2147483647
	end
end

local FIGHT = W.DEFAULT_FIGHTS[1]

-- The default team, every animal with `charge` power to start (so the power panel and the specials come up).
local function fighters(charge: number): { W.Fighter }
	local out = {}
	for _, f in W.DEFAULT_TEAM do
		local c = table.clone(f)
		c.charge = charge
		table.insert(out, c)
	end
	return out
end

-- The run's state as one string, for comparing the judge's run with the person's mirror of it.
local function state(run: any): string
	local parts = { run.phase, tostring(run.result), tostring(run.fight), tostring(run.round), tostring(#run.log) }
	for _, u in run.me do
		table.insert(parts, `{u.id}:{u.hp}:{u.pw}:{tostring(u.down)}`)
	end
	for _, f in run.foes or {} do
		table.insert(parts, `{f.id}:{f.hp}:{tostring(f.down)}`)
	end
	return table.concat(parts, "|")
end

-- A person at the client's own QTE host (`WheelJudge.host`, the code WheelPlay runs): a press a frame, the frames a
-- tick long or the `frame` seconds each time. Reports the presses by tick, with the hits the host's own run got.
local function playQte(
	run: any,
	rand: () -> number,
	noisy: boolean,
	frame: (() -> number)?
): ({ { k: number, e: string } }, number)
	local spec = run.qte
	local h = J.host(WheelQte.start(spec.kind, spec.n, WheelShow.qteSeed(run), spec.wm, spec.sl))
	local q = h.q
	local function send(e: string)
		J.press(h, e)
	end
	local kind = spec.kind
	while not q.done and h.k < J.MAX_TICK do
		local s = q.st :: any
		if q.ph == "run" then
			if noisy then
				local r = rand()
				if r < 0.05 then
					send("tap")
				elseif r < 0.08 then
					send("release")
				elseif r < 0.11 then
					send(({ "U", "R", "D", "L" })[math.floor(rand() * 4) + 1])
				end
			elseif kind == "strike" then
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
				if h.k % 6 == 0 then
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
		J.advance(h, if frame then frame() else J.TICK)
	end
	return h.log, WheelQte.hits(q)
end

local K_GUARD = W.K.reel.TAP_GUARD

type Sim = {
	j: J.Judge,
	mirror: any,
	now: number,
	rand: () -> number,
	noisy: boolean,
	frame: (() -> number)?, -- the person's frames, if not a tick each
	qtes: number,
	same: number,
	kinds: { [string]: boolean },
}

-- A campaign fight in place of v5's: the fighters, the fight and the sizing (WheelCampaign.options) the two are made with.
type Camp = {
	fighters: { W.Fighter },
	fight: W.Fight,
	foeHp: number,
	foeDmg: number,
	lesson: boolean?,
	assist: boolean?,
}

local function sim(seed: number, charge: number, noisy: boolean, camp: Camp?): Sim
	local team = if camp then camp.fighters else fighters(charge)
	local j = J.new(team, if camp then camp.fight else FIGHT, seed, 0, camp) :: J.Judge
	local mirror = W.new(team, seed, {
		fights = { if camp then camp.fight else FIGHT },
		foeHp = if camp then camp.foeHp else nil,
		foeDmg = if camp then camp.foeDmg else nil,
		lesson = if camp then camp.lesson else nil,
		assist = if camp then camp.assist else nil,
	})
	return {
		j = j,
		mirror = mirror,
		now = 0,
		rand = dice(seed),
		noisy = noisy,
		frame = nil,
		qtes = 0,
		same = 0,
		kinds = {},
	}
end

-- What the person's screens send in the mirror's phase, after `think` seconds of the person's own time.
local function nextInput(s: Sim): (any, number)
	local M, rand = s.mirror, s.rand
	local ph = M.phase
	if ph == "choose" then
		local level = W.powerLevel(M.me[M.cur.unit])
		if level >= 1 and rand() < 0.6 then
			return { t = "special", level = math.max(1, math.ceil(rand() * level)) }, 0.4
		end
		return { t = "spin" }, 0.4
	elseif ph == "spin" then
		local at = math.max(M.tapAt + 0.01, K_GUARD + rand() * 1.4)
		return { t = "stop", at = at }, 0 -- (the time it takes is `at` on the reels' own clock)
	elseif ph == "landed" then
		if M.redraws > 0 and rand() < 0.4 then
			return { t = "redraw", which = if rand() < 0.5 then "move" else "effect" }, 0.3
		end
		return { t = "lock" }, 0.3
	elseif ph == "order" then
		local list = {}
		for _, p in M.plans do
			table.insert(list, p.unit)
		end
		for i = #list, 2, -1 do
			local k = math.floor(rand() * i) + 1
			list[i], list[k] = list[k], list[i]
		end
		return { t = "order", list = list }, 1
	elseif ph == "aim" then
		return { t = "aim", target = M.aim.list[math.floor(rand() * #M.aim.list) + 1] }, 0.5
	elseif ph == "qte" or ph == "parry" then
		local log, hits = playQte(M, rand, s.noisy, s.frame)
		s.qtes += 1
		s.kinds[M.qte.kind] = true
		local last = if #log > 0 then log[#log].k else 0
		local ticks = math.max(last, J.MAX_TICK // 40) -- (the QTE ran for a while after its last press)
		return { t = ph, log = log, expect = hits }, ticks * J.TICK + 0.3
	end
	error(`no input for phase {ph}`)
end

-- Plays the run to the end, judge and mirror together, asserting each input is taken and the two runs stay equal.
local function playOut(s: Sim, stopAt: string?)
	local steps = 0
	while s.mirror.phase ~= "over" and s.mirror.phase ~= stopAt and steps < 500 do
		steps += 1
		local input, think = nextInput(s)
		local want = input.expect
		input.expect = nil
		if input.t == "stop" then
			s.now = math.max(s.now, s.j.askedAt + input.at + 0.02)
		else
			s.now += think
		end
		local ok, why, applied = J.input(s.j, s.j.seq + 1, input, s.now)
		if not ok then
			error(`step {steps} {input.t} in {s.mirror.phase}: refused ({why})`)
		end
		if want ~= nil then
			expect((applied :: any).hits).toBe(want) -- (the server's replay is the client's own result)
			s.same += 1
		end
		local mok = W.apply(s.mirror, applied :: W.Input)
		expect(mok).toBeTruthy()
		expect(state(s.j.run)).toBe(state(s.mirror))
	end
end

-- A judge brought to the start of `phase`, with the person's mirror.
local function reach(phase: string, seed: number, charge: number?): Sim
	local s = sim(seed, charge or 0, false)
	playOut(s, phase)
	expect(s.mirror.phase).toBe(phase)
	return s
end

describe("WheelJudge: a round the judge and the person's mirror play together", function()
	it(
		"sizes the foes and starts the animals hurt as a campaign level does, judge and mirror equal throughout",
		function()
			for _, at in { { 1, 1 }, { 3, 7 }, { 6, 10 }, { 10, 9 } } do
				for seed = 1, 3 do
					local team, titan = WheelCampaign.reference(at[1])
					local lineup = WheelShow.fighters(team, titan)
					for i, f in lineup do
						f.have = math.max(1, math.floor(f.hp * (0.3 + 0.2 * (i % 3)))) -- (30%, 50%, 70%)
					end
					local opts = WheelCampaign.options(at[1], at[2]) :: W.Options
					local camp = {
						fighters = lineup,
						fight = (opts.fights :: { W.Fight })[1],
						foeHp = opts.foeHp :: number,
						foeDmg = opts.foeDmg :: number,
					}
					local s = sim(seed, 0, false, camp)
					expect(s.j.run.foeHp).toBe(camp.foeHp)
					expect(s.j.run.foeDmg).toBe(camp.foeDmg)
					expect(s.j.run.me[1].hp < s.j.run.me[1].maxHp).toBeTruthy()
					expect(s.j.run.foe[1].hp).toBe(math.round(camp.fight.foes[1].hp * camp.foeHp))
					playOut(s)
					expect(s.j.over).toBeTruthy()
					expect(s.j.run.result).toBe(s.mirror.result)
				end
			end
		end
	)

	it("sizes nothing without options, as the stage preview's judge never did", function()
		local plain = J.new(fighters(0), FIGHT, 1, 0) :: J.Judge
		local sized = J.new(fighters(0), FIGHT, 1, 0, { foeHp = 3, foeDmg = 2 }) :: J.Judge
		expect(plain.run.foe[1].hp).toBe(FIGHT.foes[1].hp)
		expect(sized.run.foe[1].hp).toBe(FIGHT.foes[1].hp * 3)
		expect(sized.run.foeDmg).toBe(2)
		local half = J.new(fighters(0), FIGHT, 1, 0, { foeHp = 2 }) :: J.Judge
		expect(half.run.foeDmg).toBe(1) -- (only what is given is taken)
		local bad, why = J.new(fighters(0), FIGHT, 1, 0, { foeHp = -1 })
		expect(bad).toBeNil()
		expect(why ~= nil).toBeTruthy()
	end)

	it("takes every input the screens send and stays equal to the mirror to the end of the run", function()
		for seed = 1, 14 do
			local s = sim(seed, if seed % 3 == 0 then 250 else 0, false)
			playOut(s)
			expect(s.j.over).toBeTruthy()
			expect(s.j.run.result ~= nil).toBeTruthy()
			expect(s.j.run.result).toBe(s.mirror.result)
			expect(s.j.seq).toBe(#s.j.run.log)
		end
	end)

	it(
		"replays a QTE to the very hits the person's own run got, whatever was pressed (every kind, both ways)",
		function()
			local seen: { [string]: boolean } = {}
			local checked = 0
			for seed = 21, 90 do
				local s = sim(seed, if seed % 3 == 0 then 250 else 0, seed % 2 == 0)
				playOut(s)
				checked += s.same
				for kind in s.kinds do
					seen[kind] = true
				end
			end
			expect(checked > 150).toBeTruthy()
			for _, kind in WheelQte.KINDS do
				expect(seen[kind]).toBeTruthy() -- (each of the nine came up, and each was replayed to the client's own hits)
			end
		end
	)

	it("replays a QTE hosted over uneven frames to the hits the host's own run got", function()
		local seen: { [string]: boolean } = {}
		local lens = { 1 / 30, 1 / 60, 1 / 144, 0.0123, 1 / 240 }
		for seed = 101, 170 do
			local s = sim(seed, if seed % 3 == 0 then 250 else 0, seed % 2 == 0)
			local pick = dice(seed + 7)
			s.frame = function()
				return lens[math.floor(pick() * #lens) + 1]
			end
			playOut(s)
			for kind in s.kinds do
				seen[kind] = true
			end
		end
		for _, kind in WheelQte.KINDS do
			expect(seen[kind]).toBeTruthy()
		end
	end)

	it("keeps a host's presses inside what the judge takes, a slow frame's mash among them", function()
		local s = reach("qte", 5)
		local spec = s.mirror.qte
		local h = J.host(WheelQte.start(spec.kind, spec.n, WheelShow.qteSeed(s.mirror), spec.wm, spec.sl))
		for _ = 1, 400 do -- (a mash all in one frame: eight presses to a tick)
			J.press(h, "tap")
			J.press(h, "release")
		end
		expect(#h.log).toBe(J.MAX_PER_TICK)
		J.advance(h, 1 / 30) -- (four ticks)
		expect(h.k).toBe(4)
		J.press(h, "sideways") -- (not a press)
		J.press(h, "")
		expect(#h.log).toBe(J.MAX_PER_TICK)
		for _ = 1, 100 do -- (three a tick, past the limit of the log)
			J.press(h, "tap")
			J.press(h, "release")
			J.press(h, "tap")
			J.advance(h, J.TICK)
		end
		expect(#h.log).toBe(J.MAX_LOG)
		expect(h.q.done).toBe(false) -- (the QTE was running the whole while, so it was the limit that held)
		local ok = J.input(s.j, s.j.seq + 1, { t = "qte", log = h.log }, s.now + 60)
		expect(ok).toBeTruthy()
		local late = J.host(WheelQte.start(spec.kind, spec.n, WheelShow.qteSeed(s.mirror), spec.wm, spec.sl))
		late.k = J.MAX_TICK -- (a QTE that has run a minute: the last tick the judge takes a press on)
		J.press(late, "tap")
		expect(#late.log).toBe(1)
		late.k = J.MAX_TICK + 1 -- (one past it: the judge refuses a press that late, so none is taken)
		J.press(late, "tap")
		expect(#late.log).toBe(1)
	end)

	it("takes no press once the QTE is done (it would change nothing and use up the log)", function()
		local s = reach("qte", 5)
		local spec = s.mirror.qte
		local h = J.host(WheelQte.start(spec.kind, spec.n, WheelShow.qteSeed(s.mirror), spec.wm, spec.sl))
		while not h.q.done and h.k < J.MAX_TICK do
			J.advance(h, J.TICK)
		end
		expect(h.q.done).toBe(true)
		local n = #h.log
		J.press(h, "tap")
		J.press(h, "release")
		expect(#h.log).toBe(n)
	end)

	it("keeps pace with real time at any frame length: the part of a frame left over carries to the next", function()
		for _, hz in { 30, 60, 144, 240, 1000 } do
			local h = J.host(WheelQte.start("strike", 3, 1, 1, nil))
			for _ = 1, hz do -- (a second of frames)
				J.advance(h, 1 / hz)
			end
			expect(math.abs(h.k - 120) <= 1).toBeTruthy()
		end
	end)

	it("takes the hits from the presses and never from a number the client names", function()
		local s = reach("qte", 5)
		local ok, _, applied =
			J.input(s.j, s.j.seq + 1, { t = "qte", hits = 99, n = s.mirror.qte.n, log = {} }, s.now + 5)
		expect(ok).toBeTruthy()
		expect((applied :: any).hits).toBe(0)
		expect((applied :: any).n).toBe(s.mirror.qte.n)
	end)
end)

describe("WheelJudge: what it refuses", function()
	it("refuses an input out of turn: a skipped, repeated or old count, and anything once the run is over", function()
		local s = reach("spin", 3)
		local input = { t = "stop", at = 0.5 }
		local before = state(s.j.run)
		local ok, why = J.input(s.j, s.j.seq + 2, input, 10)
		expect(ok).toBeFalsy()
		expect(why).toBe("seq")
		ok, why = J.input(s.j, s.j.seq, input, 10)
		expect(why).toBe("seq")
		ok, why = J.input(s.j, "1", input, 10)
		expect(why).toBe("seq")
		expect(state(s.j.run)).toBe(before)
		ok = J.input(s.j, s.j.seq + 1, input, 10)
		expect(ok).toBeTruthy()
		local done = sim(9, 0, false)
		playOut(done)
		ok, why = J.input(done.j, done.j.seq + 1, { t = "lock" }, done.now + 1)
		expect(ok).toBeFalsy()
		expect(why).toBe("over")
	end)

	it("refuses an input of the wrong phase or an unknown kind, and leaves the run and the count alone", function()
		local s = reach("spin", 4)
		local before, seq = state(s.j.run), s.j.seq
		for _, input in
			{
				{ t = "lock" },
				{ t = "order", list = { 1, 2, 3 } },
				{ t = "qte", log = {} },
				{ t = "parry", log = {} },
				{ t = "nope" },
				{ t = 5 },
				{},
				"stop",
			} :: { any }
		do
			local ok = J.input(s.j, s.j.seq + 1, input, 100)
			expect(ok).toBeFalsy()
		end
		expect(state(s.j.run)).toBe(before)
		expect(s.j.seq).toBe(seq)
	end)

	it("believes a reel stop only as far as the seconds since the reels were let go", function()
		local s = reach("spin", 6)
		local t0 = s.j.askedAt
		for _, at in { 1.2, 5, 119 } do
			local ok, why = J.input(s.j, s.j.seq + 1, { t = "stop", at = at }, t0 + 1.0)
			expect(ok).toBeFalsy()
			expect(why).toBe("early")
		end
		for _, at in { 0 / 0, math.huge, "1", -1, 0.1 } do -- (not a time, or a tap before the guard)
			local ok = J.input(s.j, s.j.seq + 1, { t = "stop", at = at }, t0 + 200)
			expect(ok).toBeFalsy()
		end
		local ok = J.input(s.j, s.j.seq + 1, { t = "stop", at = 1.0 + J.LATE / 2 }, t0 + 1.0)
		expect(ok).toBeTruthy()
	end)

	it("keeps the reels' clock across the first stop, and starts it afresh after a redraw", function()
		local s = reach("spin", 8)
		local t0 = s.j.askedAt
		expect(J.input(s.j, s.j.seq + 1, { t = "stop", at = 0.4 }, t0 + 0.5)).toBeTruthy()
		expect(s.j.run.phase).toBe("spin") -- (the effect reel is still running)
		expect(s.j.askedAt).toBe(t0)
		-- a second stop on the same clock, long after the first answer, is not 'early'
		local ok = J.input(s.j, s.j.seq + 1, { t = "stop", at = 2.6 }, t0 + 2.7)
		expect(ok).toBeTruthy()
		expect(s.j.askedAt).toBe(t0 + 2.7) -- (the roll is in: the next thing asked starts here)
		expect(s.j.run.phase).toBe("landed")
		expect(s.j.run.redraws > 0).toBeTruthy()
		local again = s.j.askedAt + 3
		expect(J.input(s.j, s.j.seq + 1, { t = "redraw", which = "move" }, again)).toBeTruthy()
		expect(s.j.askedAt).toBe(again)
		local ok2, why = J.input(s.j, s.j.seq + 1, { t = "stop", at = 2.0 }, again + 1)
		expect(ok2).toBeFalsy() -- (two seconds on a clock that has run for one)
		expect(why).toBe("early")
	end)

	it("replays a QTE over its own pattern, and refuses presses that could not have had the time", function()
		local s = reach("qte", 10)
		local good = { { k = 120, e = "tap" }, { k = 240, e = "release" } }
		local t0 = s.j.askedAt
		local ok, why = J.input(s.j, s.j.seq + 1, { t = "qte", log = good }, t0 + 1.9) -- (a press at 2.0 s, answered at 1.9)
		expect(ok).toBeFalsy()
		expect(why).toBe("early")
		local ok2 = J.input(s.j, s.j.seq + 1, { t = "qte", log = good }, t0 + 2.04)
		expect(ok2).toBeTruthy()
		-- and a score above nothing: the bot's own presses, that scored, are scored the same by the judge
		local scored = 0
		for seed = 10, 40 do
			local r = reach("qte", seed)
			local log, live = playQte(r.mirror, dice(seed), false)
			local ok3, _, applied = J.input(r.j, r.j.seq + 1, { t = "qte", log = log }, r.j.askedAt + 70)
			expect(ok3).toBeTruthy()
			expect((applied :: any).hits).toBe(live)
			scored += if live > 0 then 1 else 0
		end
		expect(scored > 10).toBeTruthy()
	end)

	it("refuses a QTE report that is not a list of whole, ordered ticks of known presses", function()
		local s = reach("qte", 12)
		local far = s.now + 1000
		local before = state(s.j.run)
		for _, log in
			{
				{ { k = 5, e = "tap" }, { k = 4, e = "tap" } }, -- out of order
				{ { k = 1.5, e = "tap" } },
				{ { k = -1, e = "tap" } },
				{ { k = J.MAX_TICK + 1, e = "tap" } },
				{ { k = 1, e = "jump" } },
				{ { k = 1 } },
				{ { k = 0 / 0, e = "tap" } },
				{ 5 },
				"tap",
			} :: { any }
		do
			local ok, why = J.input(s.j, s.j.seq + 1, { t = "qte", log = log }, far)
			expect(ok).toBeFalsy()
			expect(why).toBe("bad")
		end
		local flood = {}
		for _ = 1, J.MAX_LOG + 1 do
			table.insert(flood, { k = 100, e = "tap" })
		end
		local ok, why = J.input(s.j, s.j.seq + 1, { t = "qte", log = flood }, far)
		expect(ok).toBeFalsy()
		expect(why).toBe("bad")
		expect(J.input(s.j, s.j.seq + 1, { t = "qte" }, far)).toBeFalsy() -- (no log at all)
		expect(state(s.j.run)).toBe(before)
	end)

	it("leaves what the rules judge to the rules: a forged order, aim, level or pick is refused", function()
		local o = reach("order", 14)
		local list = {}
		for _, p in o.mirror.plans do
			table.insert(list, p.unit)
		end
		for _, bad in
			{ { list[1], list[1], list[1] }, { list[1] }, { 99, 98, 97 }, { list[1], list[2], list[3], 9 }, {} }
		do
			expect(J.input(o.j, o.j.seq + 1, { t = "order", list = bad }, o.now + 1)).toBeFalsy()
		end
		expect(J.input(o.j, o.j.seq + 1, { t = "order", list = list }, o.now + 1)).toBeTruthy()
		local a = sim(14, 0, false)
		playOut(a, "aim")
		expect(J.input(a.j, a.j.seq + 1, { t = "aim", target = 999 }, a.now + 1)).toBeFalsy()
		expect(J.input(a.j, a.j.seq + 1, { t = "aim", target = "1" }, a.now + 1)).toBeFalsy()
		expect(J.input(a.j, a.j.seq + 1, { t = "aim", target = a.mirror.aim.list[1] }, a.now + 1)).toBeTruthy()
		local c = sim(15, 300, false)
		expect(c.mirror.phase).toBe("choose")
		for _, bad in { 0, 4, 1.5, -1 } do
			expect(J.input(c.j, c.j.seq + 1, { t = "special", level = bad }, 1)).toBeFalsy()
		end
		expect(J.input(c.j, c.j.seq + 1, { t = "pick", choice = 1 }, 1)).toBeFalsy() -- (no pick is asked in one fight)
		expect(J.input(c.j, c.j.seq + 1, { t = "special", level = 3 }, 1)).toBeTruthy()
	end)
end)

describe("WheelJudge: the wire", function()
	it("carries every input as a kind, a number and a text, and reads it back the same", function()
		local cases: { any } = {
			{ t = "spin" },
			{ t = "lock" },
			{ t = "special", level = 2 },
			{ t = "stop", at = 1.2345678901 },
			{ t = "redraw", which = "effect" },
			{ t = "redraw", which = "move" },
			{ t = "aim", target = 3 },
			{ t = "pick", choice = 2 },
			{ t = "order", list = { 3, 1, 2 } },
			{ t = "qte", log = { { k = 0, e = "tap" }, { k = 50, e = "release" }, { k = 7200, e = "U" } } },
			{ t = "parry", log = {} },
		}
		for _, input in cases do
			local t, num, text = J.encode(input)
			local back = J.decode(t, num, text)
			expect(back ~= nil).toBeTruthy()
			local b = back :: any
			expect(b.t).toBe(input.t)
			expect(b.level).toBe(input.level)
			expect(b.at).toBe(input.at)
			expect(b.which).toBe(input.which)
			expect(b.target).toBe(input.target)
			expect(b.choice).toBe(input.choice)
			expect(#(b.list or {})).toBe(#(input.list or {}))
			for i, unit in input.list or {} do
				expect(b.list[i]).toBe(unit)
			end
			expect(#(b.log or {})).toBe(#(input.log or {}))
			for i, p in input.log or {} do
				expect(b.log[i].k).toBe(p.k)
				expect(b.log[i].e).toBe(p.e)
			end
		end
	end)

	it("refuses what is not shaped like an input", function()
		local function bad(t: any, num: any, text: any)
			expect(J.decode(t, num, text)).toBeNil()
		end
		bad(nil, 0, "")
		bad(5, 0, "")
		bad("nope", 0, "")
		bad("stop", "1", "")
		bad("stop", 0 / 0, "")
		bad("stop", math.huge, "")
		bad("stop", 1, 5)
		bad("redraw", 0, "both")
		bad("order", 0, "1,x,3")
		bad("order", 0, "1,2,3,4,5,6,7,8,9")
		bad("qte", 0, "5:jump")
		bad("qte", 0, "x:tap")
		bad("qte", 0, "1.5:tap")
		bad("qte", 0, "-1:tap")
		bad("qte", 0, "5:Tap")
		bad("qte", 0, string.rep("1:tap,", J.MAX_LOG + 1))
		bad("qte", 0, string.rep("a", J.TEXT_MAX + 1))
		expect(J.decode("qte", 0, "")).toBeTruthy() -- (no presses at all is a report)
		expect(#(J.decode("qte", 0, string.rep("1:tap,", J.MAX_LOG)) :: any).log).toBe(J.MAX_LOG)
	end)

	it("lists every kind the rules take, so the router's enum cannot fall behind", function()
		local kinds: { [string]: boolean } = {}
		for _, k in J.KINDS do
			kinds[k] = true
		end
		for _, k in { "spin", "special", "stop", "redraw", "lock", "order", "aim", "qte", "parry", "pick" } do
			expect(kinds[k]).toBeTruthy()
		end
		expect(#J.KINDS).toBe(10)
	end)
end)

describe("WheelJudge: the review's cases", function()
	it("starts the next roller's clock when a stop hands the reels on, not only after a redraw", function()
		local s = reach("spin", 8)
		local t0 = s.j.askedAt
		expect(J.input(s.j, s.j.seq + 1, { t = "stop", at = 0.4 }, t0 + 0.5)).toBeTruthy()
		-- the second stop: the reels have run 5 s, and a second reel stop is bound by the clock too
		local ok, why = J.input(s.j, s.j.seq + 1, { t = "stop", at = 5 }, t0 + 1.0)
		expect(ok).toBeFalsy()
		expect(why).toBe("early")
		expect(J.input(s.j, s.j.seq + 1, { t = "stop", at = 0.9 }, t0 + 1.0)).toBeTruthy()
		expect(s.j.run.phase).toBe("landed")
		local again = t0 + 1.1
		expect(J.input(s.j, s.j.seq + 1, { t = "redraw", which = "move" }, again)).toBeTruthy()
		local rolling = s.j.run.cur
		local late = again + 9.05
		expect(J.input(s.j, s.j.seq + 1, { t = "stop", at = 9.0 }, late)).toBeTruthy() -- (the redrawn reel's long wait)
		expect(s.j.run.phase).toBe("spin") -- (the roll locked itself and the next roller's reels are loose)
		expect(s.j.run.cur ~= rolling).toBeTruthy()
		expect(s.j.askedAt).toBe(late)
		for _, at in { 8.0, 1.0 } do -- (the next roller has had no time at all)
			local ok2, why2 = J.input(s.j, s.j.seq + 1, { t = "stop", at = at }, late)
			expect(ok2).toBeFalsy()
			expect(why2).toBe("early")
		end
	end)

	it("holds a time bound to a hair: 0.04 s over is let by, 0.06 s over is not", function()
		local a = reach("spin", 6)
		expect(J.input(a.j, a.j.seq + 1, { t = "stop", at = 1.04 }, a.j.askedAt + 1.0)).toBeTruthy()
		local b = reach("spin", 6)
		local ok, why = J.input(b.j, b.j.seq + 1, { t = "stop", at = 1.06 }, b.j.askedAt + 1.0)
		expect(ok).toBeFalsy()
		expect(why).toBe("early")
		local c = reach("qte", 10)
		local late = { { k = 120, e = "tap" } } -- (a press at 1.0 s)
		expect(J.input(c.j, c.j.seq + 1, { t = "qte", log = late }, c.j.askedAt + 0.96)).toBeTruthy()
		local d = reach("qte", 10)
		local ok2, why2 = J.input(d.j, d.j.seq + 1, { t = "qte", log = late }, d.j.askedAt + 0.94)
		expect(ok2).toBeFalsy()
		expect(why2).toBe("early")
	end)

	it("takes presses on a tick and at tick 0, up to three on one, and refuses a fourth", function()
		for _, log in
			{
				{ { k = 0, e = "tap" }, { k = 0, e = "release" } },
				{ { k = 5, e = "tap" }, { k = 5, e = "release" } },
				{ { k = 5, e = "U" }, { k = 5, e = "R" }, { k = 5, e = "tap" }, { k = 6, e = "tap" } },
			} :: { any }
		do
			local s = reach("qte", 10)
			expect(J.input(s.j, s.j.seq + 1, { t = "qte", log = log }, s.j.askedAt + 70)).toBeTruthy()
		end
		local s = reach("qte", 10)
		local four = { { k = 5, e = "tap" }, { k = 5, e = "tap" }, { k = 5, e = "tap" }, { k = 5, e = "tap" } }
		local ok, why = J.input(s.j, s.j.seq + 1, { t = "qte", log = four }, s.j.askedAt + 70)
		expect(ok).toBeFalsy()
		expect(why).toBe("bad")
	end)

	it("takes exactly MAX_LOG presses and a press at MAX_TICK, and not one more of either", function()
		local function spread(n: number): { any }
			local log = {}
			for i = 1, n do
				table.insert(log, { k = 50 + i, e = "tap" })
			end
			return log
		end
		local a = reach("qte", 10)
		expect(J.MAX_LOG).toBe(160)
		expect(J.input(a.j, a.j.seq + 1, { t = "qte", log = spread(160) }, a.j.askedAt + 70)).toBeTruthy()
		local b = reach("qte", 10)
		local ok, why = J.input(b.j, b.j.seq + 1, { t = "qte", log = spread(161) }, b.j.askedAt + 70)
		expect(ok).toBeFalsy()
		expect(why).toBe("bad")
		local c = reach("qte", 10)
		expect(J.MAX_TICK).toBe(7200)
		expect(J.input(c.j, c.j.seq + 1, { t = "qte", log = { { k = 7200, e = "tap" } } }, c.j.askedAt + 70)).toBeTruthy()
	end)

	it("reads only the list in a report, so a key added to the table is not a press", function()
		local plain = reach("qte", 10)
		local extra = reach("qte", 10)
		local log = { { k = 130, e = "tap" }, { k = 200, e = "release" } }
		local padded: any = { log[1], log[2] }
		for i = 1, 500 do
			padded[`x{i}`] = { k = 1, e = "tap" }
		end
		padded[1000] = { k = 3, e = "tap" }
		local _, _, a = J.input(plain.j, plain.j.seq + 1, { t = "qte", log = log }, plain.j.askedAt + 70)
		local _, _, b = J.input(extra.j, extra.j.seq + 1, { t = "qte", log = padded }, extra.j.askedAt + 70)
		expect((b :: any).hits).toBe((a :: any).hits)
	end)

	it("refuses a clock that is not a number, and keeps the run and the clock it had", function()
		local s = reach("spin", 6)
		local before, at = state(s.j.run), s.j.askedAt
		for _, now in { 0 / 0, math.huge, -math.huge } do
			local ok, why = J.input(s.j, s.j.seq + 1, { t = "stop", at = 1 }, now)
			expect(ok).toBeFalsy()
			expect(why).toBe("bad")
		end
		expect(state(s.j.run)).toBe(before)
		expect(s.j.askedAt).toBe(at)
	end)

	it("limits what the wire text may be, to the byte", function()
		expect(J.decode("spin", 0, string.rep(",", J.TEXT_MAX)) ~= nil).toBeTruthy()
		expect(J.decode("spin", 0, string.rep(",", J.TEXT_MAX + 1))).toBeNil()
		expect(J.TEXT_MAX).toBe(2400)
		local j, why = J.new({}, FIGHT, 1, 0)
		expect(j).toBeNil()
		expect(type(why)).toBe("string")
	end)

	it(
		"scores a QTE the way a person's tick clock did, mashing and all, in every kind that has a title card",
		function()
			-- echo had 6 mismatches in 100 runs with the replay that sliced float seconds, and none with the tick loop
			local seen = 0
			for seed = 1, 300 do
				local s = reach("qte", seed)
				local run = s.j.run
				run.qte = { kind = "echo", n = 9, wm = 1.55, sl = 1 } -- (the QTE the review found a tie in)
				local log, live = playQte(run, dice(seed * 31), true)
				local ok, _, applied = J.input(s.j, s.j.seq + 1, { t = "qte", log = log }, s.j.askedAt + 70)
				expect(ok).toBeTruthy()
				expect((applied :: any).hits).toBe(live)
				seen += if live > 0 then 1 else 0
			end
			expect(seen > 20).toBeTruthy() -- (not 0 against 0)
		end
	)
end)

describe("WheelJudge: the intro's lesson (decision 0199, P13c)", function()
	local lv = WheelLesson.level(StationIntro.team(), #StationIntro.team())

	it("takes a whole lesson, QTE by QTE, and ends it won with nobody down", function()
		for seed = 1, 4 do
			local camp = { fighters = lv.fighters, fight = lv.fight, foeHp = 1, foeDmg = 1, lesson = true }
			local s = sim(seed, 0, true, camp)
			playOut(s)
			expect(s.mirror.phase).toBe("over")
			expect(WheelLesson.verdict(s.j.run)).toBe("won")
			expect(s.j.run.stats.fell).toBe(0)
			expect(s.qtes > 0).toBe(true)
		end
	end)

	it("keeps every animal up in the judge's run and the mirror's even with the Legion hitting hard", function()
		for seed = 1, 4 do
			local camp = { fighters = lv.fighters, fight = lv.fight, foeHp = 1, foeDmg = 80, lesson = true }
			local s = sim(seed, 0, true, camp)
			playOut(s)
			expect(WheelLesson.verdict(s.j.run)).toBe("won")
			for i, u in s.j.run.me do
				expect(u.down).toBe(false)
				expect(u.hp >= 1).toBe(true)
				expect(s.mirror.me[i].hp).toBe(u.hp)
			end
		end
	end)
end)

describe("WheelJudge: the QTE assist (decision 18, P14b)", function()
	local function camp(assist: boolean): Camp
		return { fighters = fighters(0), fight = FIGHT, foeHp = 1, foeDmg = 1, assist = assist }
	end

	it("makes the judge's run and the mirror's both assisted from the same options", function()
		local s = sim(2, 0, true, camp(true))
		expect(s.j.run.assist).toBe(true)
		expect(s.mirror.assist).toBe(true)
		local plain = sim(2, 0, true, camp(false))
		expect(plain.j.run.assist).toBe(false)
		expect(plain.mirror.assist).toBe(false)
	end)

	it("takes whole fights, QTE by QTE, with the mirror equal to the judge to the end", function()
		for seed = 1, 4 do
			local s = sim(seed, 0, true, camp(true))
			playOut(s)
			expect(s.mirror.phase).toBe(s.j.run.phase)
			expect(s.qtes > 0).toBe(true)
			for i, u in s.j.run.me do
				expect(s.mirror.me[i].hp).toBe(u.hp)
			end
			for i, u in s.j.run.foe do
				expect(s.mirror.foe[i].hp).toBe(u.hp)
			end
		end
	end)
end)
