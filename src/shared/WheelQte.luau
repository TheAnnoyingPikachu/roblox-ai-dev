--!strict
-- Wheel Duel v5's quick-time events (decision 0199), twelve: strike, charge and flurry (an attacker's timed hits),
-- block and chain (a defender's button prompts), and the utility dial family: skill, triple, reverse and echo; and the
-- three later ones (P17a, built but not yet drawn or dealt, `LATER`): combo (an attacker's bouncing orb), breakfree
-- (a defender's left-right mash) and simon (a defender's pattern from memory). Each is a small state machine ported from the prototype's "QTE engine" (same constants and formulas),
-- fed by `step` (time) and the player's inputs (`tap`, `release`, `dir`), so the one judge serves the admin QTE Lab
-- now and the server later (it replays the reported press times with `replay`). A QTE is a list of exactly `n`
-- hit-or-miss beats; `grade` turns hits into P, G, O or M.
-- Randomness is seeded (`Rng`): the same kind, params and inputs give the same result. No Roblox APIs.
-- Draft numbers. One difference from the prototype: a timed window is never narrower than MIN_HALF seconds
-- either side of its mark (the prototype's narrowest reach 0.05 s, which a phone's lag does not allow).

local Rng = require("./Rng")

local WheelQte = {}

export type Dir = "U" | "R" | "D" | "L"
export type Run = {
	kind: string,
	n: number,
	wm: number, -- window width multiplier (move width x Steady Hand x Steady Pass, floored)
	sl: number, -- slowness: multiplies durations (Slow Mo is 1.3)
	rng: Rng.State,
	t: number, -- seconds into the current phase
	ph: string, -- "gap" (the title card), "run" or "done"
	gap: number,
	res: { boolean }, -- one entry per beat, in order
	why: { string }, -- why a beat missed: EARLY, LATE, WRONG, TOO LONG, or "" for a hit
	done: boolean,
	doneT: number, -- seconds since done
	st: any, -- the kind's own state: the view reads it to draw
}
export type Result = { hits: number, n: number, grade: string }

WheelQte.KINDS = { "strike", "charge", "flurry", "block", "chain", "skill", "triple", "reverse", "echo" }
-- Built and judged, but not yet in `KINDS`: no widget draws them and no class deals them (P17b draws them, P17c deals them
-- and moves them into `KINDS`, which the admin QTE Lab and the class bags read).
WheelQte.LATER = { "combo", "breakfree", "simon" }
WheelQte.CLASS = {
	strike = "ATTACK",
	charge = "ATTACK",
	flurry = "ATTACK",
	block = "DEFENCE",
	chain = "DEFENCE",
	skill = "UTILITY",
	triple = "UTILITY",
	reverse = "UTILITY",
	echo = "UTILITY",
	combo = "ATTACK",
	breakfree = "DEFENCE",
	simon = "DEFENCE",
} :: { [string]: string }
WheelQte.BASE_N = {
	strike = 1,
	charge = 1,
	flurry = 3,
	block = 1,
	chain = 3,
	skill = 1,
	triple = 3,
	reverse = 2,
	echo = 1,
	combo = 3,
	breakfree = 3,
	simon = 3,
} :: { [string]: number }
WheelQte.TITLE = {
	strike = "RING STRIKE",
	charge = "CHARGE & RELEASE",
	flurry = "FLURRY",
	block = "BLOCK PROMPT",
	chain = "PROMPT CHAIN",
	skill = "SINGLE CHECK",
	triple = "TRIPLE ZONE",
	reverse = "REVERSING CHECK",
	echo = "ECHO CHECK",
	combo = "COMBO CHAIN",
	breakfree = "BREAK FREE",
	simon = "COUNTER PATTERN",
} :: { [string]: string }
WheelQte.HELP = {
	strike = "TAP when the ring meets the gold",
	charge = "HOLD to charge, let go in the gold",
	flurry = "MASH! Tap as fast as you can",
	block = "SWIPE or press the arrow shown",
	chain = "Answer every prompt, FAST",
	skill = "TAP when the needle is in the gold",
	triple = "TAP in every gold zone as the needle passes",
	reverse = "TAP in the gold. The needle flips each time",
	echo = "REMEMBER the gold zone, then TAP where it was",
	combo = "An orb bounces down a row of pads: TAP on every landing",
	breakfree = "Alternate LEFT and RIGHT. The same side twice stumbles",
	simon = "WATCH the pads light up, then repeat the pattern",
} :: { [string]: string }
WheelQte.WM = { wide = 1.55, norm = 1, narrow = 0.62 } :: { [string]: number } -- a move's window width
WheelQte.WM_MIN = 0.42 -- no window multiplier goes below this
WheelQte.MIN_HALF = 0.09 -- seconds: no timed window is narrower than this either side of its mark
WheelQte.MAX_N = 9
WheelQte.START_GAP = 0.42 -- the title card before a QTE takes input
WheelQte.MAX_DT = 0.05 -- the prototype's frame step cap; `step` never takes a longer one
WheelQte.STEP = 1 / 120 -- `advance` and `replay` step this finely

local T_RING = 0.85
local DIRS: { Dir } = { "U", "R", "D", "L" }
local AFTER = 0.1 -- seconds from a resolved beat to the next ring or charge

-- n beats for a move: its presses (`inputs`), at least the kind's own base, plus the card's QTE value, at most 9.
function WheelQte.count(kind: string, inputs: number?, qadd: number?): number
	return math.min(WheelQte.MAX_N, math.max(inputs or 1, WheelQte.BASE_N[kind] or 1) + (qadd or 0))
end

-- hits / n: Perfect at all, Great at two in three, Good at one in three, otherwise Miss.
function WheelQte.grade(hits: number, n: number): string
	local r = hits / n
	if r >= 0.999 then
		return "P"
	elseif r >= 0.66 then
		return "G"
	elseif r >= 0.33 then
		return "O"
	end
	return "M"
end

local function rnd(q: Run, a: number, b: number): number
	local v
	v, q.rng = Rng.next(q.rng)
	return a + v * (b - a)
end

-- A random arrow, never the one before it.
local function promptDir(q: Run, s: any): Dir
	local d: Dir
	repeat
		local i
		i, q.rng = Rng.int(q.rng, 1, 4)
		d = DIRS[i]
	until d ~= s.last
	s.last = d
	return d
end

-- One beat's outcome. A QTE ends with its n-th.
local function unit(q: Run, ok: boolean, why: string?)
	if q.done then
		return
	end
	table.insert(q.res, ok)
	table.insert(q.why, if ok then "" else why or "MISS")
	if #q.res >= q.n then
		q.done, q.ph = true, "done"
	end
end

-- The timed windows --------------------------------------------------------------------------------------------

type Kind = {
	init: (q: Run) -> (),
	update: (q: Run, dt: number) -> (),
	down: ((q: Run) -> ())?,
	up: ((q: Run) -> ())?,
	dir: ((q: Run, d: Dir) -> ())?,
}
local KINDS: { [string]: Kind } = {}

-- strike: a ring closes on a target ring; tap as they meet. `r` runs 1 down to 0, the target is 0.4.
KINDS.strike = {
	init = function(q)
		local T = T_RING * q.sl
		q.st = { ph = "pause", t = 0, wait = 0.02, T = T, half = math.max(0.14 * q.wm, WheelQte.MIN_HALF / T), r = 1 }
	end,
	update = function(q, dt)
		local s = q.st
		s.t += dt
		if s.ph == "pause" then
			if s.t >= s.wait then
				s.ph, s.t, s.r = "ring", 0, 1
			end
			return
		end
		s.r = 1 - s.t / s.T
		if s.r < 0.4 - s.half - 0.05 then
			unit(q, false, "LATE")
			s.ph, s.t, s.wait = "pause", 0, AFTER
		end
	end,
	down = function(q)
		local s = q.st
		if s.ph ~= "ring" then
			return
		end
		if math.abs(s.r - 0.4) <= s.half then
			unit(q, true)
		else
			unit(q, false, if s.r > 0.4 then "EARLY" else "LATE")
		end
		s.ph, s.t, s.wait = "pause", 0, AFTER
	end,
}

-- charge: hold, and let go with the bar `f` (0 to 1 over `dur`) in the gold; holding on past it is a miss at once.
KINDS.charge = {
	init = function(q)
		local dur = 0.9 * q.sl
		q.st = {
			ph = "pause",
			t = 0,
			wait = 0.02,
			f = 0,
			zone = 0.65,
			half = math.max(0.125 * q.wm, WheelQte.MIN_HALF / dur),
			dur = dur,
		}
	end,
	update = function(q, dt)
		local s = q.st
		s.t += dt
		if s.ph == "pause" then
			if s.t >= s.wait then
				s.ph, s.t, s.f, s.zone = "ready", 0, 0, rnd(q, 0.52, 0.78)
			end
		elseif s.ph == "ready" then
			if s.t > 1.3 then
				unit(q, false, "LATE")
				s.ph, s.t, s.wait = "pause", 0, AFTER
			end
		elseif s.ph == "hold" then
			s.f += dt / s.dur
			if s.f > s.zone + s.half + 0.02 or s.f >= 1 then
				s.f = math.min(1, s.f)
				unit(q, false, "TOO LONG")
				s.ph, s.t, s.wait = "pause", 0, AFTER
			end
		end
	end,
	down = function(q)
		local s = q.st
		if s.ph == "ready" then
			s.ph, s.f = "hold", 0
		end
	end,
	up = function(q)
		local s = q.st
		if s.ph ~= "hold" then
			return
		end
		if math.abs(s.f - s.zone) <= s.half then
			unit(q, true)
		else
			unit(q, false, if s.f < s.zone then "EARLY" else "LATE")
		end
		s.ph, s.t, s.wait = "pause", 0, AFTER
	end,
}

-- flurry: tap to fill a gauge before time runs out; beat j is won when the gauge passes j/n.
local function flurryFinish(q: Run)
	local s = q.st
	if s.ended then
		return
	end
	s.ended = true
	local hits = math.min(q.n, math.floor(s.fill * q.n + 1e-6))
	for j = 1, q.n do
		unit(q, j <= hits, "LATE")
	end
end
KINDS.flurry = {
	init = function(q)
		local S = math.max(1, q.n / 3)
		q.st = {
			taps = 0,
			need = math.max(4, math.floor(8 * (1 + 0.3 * (S - 1)) / q.wm ^ 0.3 + 0.5)),
			D = 1.5 * q.sl * (1 + 0.35 * (S - 1)),
			started = false,
			tt = 0, -- seconds since the first tap
			idle = 0, -- seconds waiting for it
			fill = 0,
			ended = false,
		}
	end,
	update = function(q, dt)
		local s = q.st
		if s.ended then
			return
		end
		if not s.started then
			s.idle += dt
			if s.idle > 1.3 then
				flurryFinish(q)
			end
			return
		end
		s.tt += dt
		if s.tt >= s.D then
			flurryFinish(q)
		end
	end,
	down = function(q)
		local s = q.st
		if s.ended then
			return
		end
		s.started = true
		s.taps += 1
		s.fill = math.min(1, s.taps / s.need)
		if s.fill >= 1 then
			flurryFinish(q)
		end
	end,
}

-- block: one arrow at a time after a short random pause; the first arrow pressed decides, and time runs out.
KINDS.block = {
	init = function(q)
		q.st = {
			ph = "pause",
			t = 0,
			wait = rnd(q, 0.1, 0.28),
			dir = "U",
			last = "",
			T = 0.72 * q.sl * math.sqrt(q.wm),
		}
	end,
	update = function(q, dt)
		local s = q.st
		s.t += dt
		if s.ph == "pause" then
			if s.t >= s.wait then
				s.ph, s.t, s.dir = "show", 0, promptDir(q, s)
			end
			return
		end
		if s.t >= s.T then
			unit(q, false, "LATE")
			s.ph, s.t, s.wait = "pause", 0, rnd(q, 0.12, 0.3)
		end
	end,
	dir = function(q, d)
		local s = q.st
		if s.ph ~= "show" then
			return
		end
		unit(q, d == s.dir, "WRONG")
		s.ph, s.t, s.wait = "pause", 0, rnd(q, 0.12, 0.3)
	end,
}

-- chain: n arrows drawn up front (the next few are shown), each with the same time; short gaps between.
KINDS.chain = {
	init = function(q)
		local s = { i = 0, t = 0, pause = 0.02, T = 0.66 * q.sl * math.sqrt(q.wm), dirs = {}, last = "", show = false }
		for _ = 1, q.n do
			table.insert(s.dirs, promptDir(q, s))
		end
		q.st = s
	end,
	update = function(q, dt)
		local s = q.st
		s.t += dt
		if not s.show then
			if s.t >= s.pause then
				s.show, s.t = true, 0
			end
			return
		end
		if s.t >= s.T then
			unit(q, false, "LATE")
			s.i += 1
			s.show, s.t, s.pause = false, 0, 0.06
		end
	end,
	dir = function(q, d)
		local s = q.st
		if not s.show then
			return
		end
		local want = s.dirs[s.i + 1]
		unit(q, d == want, "WRONG")
		s.i += 1
		s.show, s.t, s.pause = false, 0, 0.06
	end,
}

-- The dial family: a needle (degrees, 0 at twelve o'clock, clockwise) sweeps at 360 / rot a second; tap with it
-- inside the gold zone (`zone` +- `half` degrees). A needle past the zone by a few degrees is a late miss.
local function floorHalf(deg: number, rot: number, fast: number?): number
	return math.max(deg, WheelQte.MIN_HALF * 360 / rot * (fast or 1))
end

KINDS.skill = {
	init = function(q)
		local rot = 1.5 * q.sl
		q.st = { ph = "pause", t = 0, wait = 0.02, th = 0, zone = 180, half = floorHalf(27 * q.wm, rot), rot = rot }
	end,
	update = function(q, dt)
		local s = q.st
		s.t += dt
		if s.ph == "pause" then
			if s.t >= s.wait then
				s.ph, s.t, s.th, s.zone = "spin", 0, 0, rnd(q, 110, 320)
			end
			return
		end
		s.th += dt * 360 / s.rot
		if s.th > s.zone + s.half + 8 then
			unit(q, false, "LATE")
			s.ph, s.t, s.wait = "pause", 0, 0.12
		end
	end,
	down = function(q)
		local s = q.st
		if s.ph ~= "spin" then
			return
		end
		local ok = math.abs(s.th - s.zone) <= s.half
		unit(q, ok, if s.th < s.zone then "EARLY" else "LATE")
		s.ph, s.t, s.wait = "pause", 0, 0.12
	end,
}

-- triple: up to three zones on one sweep (n = 3 is one sweep, 4 is a sweep of 3 then 1); each tap answers the next.
local function tripleWave(q: Run, s: any)
	local cnt = math.min(3, q.n - s.done)
	local a, b = 90, 330
	local seg = (b - a) / cnt
	s.zones = {}
	for j = 0, cnt - 1 do
		table.insert(s.zones, a + seg * (j + 0.5) + rnd(q, -seg * 0.18, seg * 0.18))
	end
	s.k, s.th, s.ph = 0, 0, "spin"
end
KINDS.triple = {
	init = function(q)
		local rot = 2.0 * q.sl
		q.st = {
			ph = "pause",
			t = 0,
			wait = 0.02,
			th = 0,
			zones = {},
			k = 0, -- zones of this sweep answered
			done = 0, -- zones answered in all
			half = floorHalf(19 * q.wm, rot),
			rot = rot,
		}
	end,
	update = function(q, dt)
		local s = q.st
		s.t += dt
		if s.ph == "pause" then
			if s.t >= s.wait then
				tripleWave(q, s)
			end
			return
		end
		s.th += dt * 360 / s.rot
		while not q.done and s.k < #s.zones and s.th > s.zones[s.k + 1] + s.half + 6 do
			unit(q, false, "LATE")
			s.k += 1
			s.done += 1
		end
		if not q.done and s.k >= #s.zones then
			s.ph, s.t, s.wait = "pause", 0, 0.2
		end
	end,
	down = function(q)
		local s = q.st
		if s.ph ~= "spin" or s.k >= #s.zones then
			return
		end
		local z = s.zones[s.k + 1]
		if s.th < z - s.half - 22 then
			return -- too soon to count
		end
		unit(q, math.abs(s.th - z) <= s.half, "EARLY")
		s.k += 1
		s.done += 1
	end,
}

-- reverse: the needle flips direction every beat and speeds up; the zone lies `zd` degrees ahead of where it starts.
local function revNext(s: any)
	s.ph, s.t, s.wait = "pause", 0, 0.12
	s.k += 1
	s.dir = -s.dir
	s.th0 = s.th
end
KINDS.reverse = {
	init = function(q)
		local rot = 1.6 * q.sl
		q.st = {
			ph = "pause",
			t = 0,
			wait = 0.02,
			th = 0, -- the needle (unbounded)
			th0 = 0, -- where this beat's needle started
			dir = 1,
			k = 0, -- beats resolved
			sd = 0, -- degrees swept this beat
			zd = 120, -- the zone's distance ahead of th0
			half = floorHalf(30 * q.wm, rot, 1.35),
			rot = rot,
		}
	end,
	update = function(q, dt)
		local s = q.st
		s.t += dt
		if s.ph == "pause" then
			if s.t >= s.wait then
				s.ph, s.sd, s.zd = "spin", 0, rnd(q, 80, 190)
			end
			return
		end
		s.sd += dt * 360 / s.rot * math.min(1.35, 1 + 0.08 * s.k)
		s.th = s.th0 + s.dir * s.sd
		if s.sd > s.zd + s.half + 8 then
			unit(q, false, "LATE")
			revNext(s)
		end
	end,
	down = function(q)
		local s = q.st
		if s.ph ~= "spin" then
			return
		end
		unit(q, math.abs(s.sd - s.zd) <= s.half, if s.sd < s.zd then "EARLY" else "LATE")
		revNext(s)
	end,
}

-- echo: the zone shows for 0.45 s with the needle parked, then hides while the needle sweeps; tap where it was.
KINDS.echo = {
	init = function(q)
		local rot = 1.4 * q.sl
		q.st = { ph = "pause", t = 0, wait = 0.02, th = 0, zone = 180, half = floorHalf(33 * q.wm, rot), rot = rot }
	end,
	update = function(q, dt)
		local s = q.st
		s.t += dt
		if s.ph == "pause" then
			if s.t >= s.wait then
				s.ph, s.t, s.th, s.zone = "show", 0, 0, rnd(q, 110, 320)
			end
			return
		end
		if s.ph == "show" then
			if s.t >= 0.45 then
				s.ph, s.t = "spin", 0
			end
			return
		end
		s.th += dt * 360 / s.rot
		if s.th > s.zone + s.half + 8 then
			unit(q, false, "LATE")
			s.ph, s.t, s.wait = "pause", 0, 0.12
		end
	end,
	down = function(q)
		local s = q.st
		if s.ph ~= "spin" then
			return
		end
		unit(q, math.abs(s.th - s.zone) <= s.half, if s.th < s.zone then "EARLY" else "LATE")
		s.ph, s.t, s.wait = "pause", 0, 0.12
	end,
}

-- The three later kinds (P17a) ------------------------------------------------------------------------------------

-- combo: an orb bounces along a row of `n` pads and lands on one after another; tap as it lands. `L` are the landing
-- times (seconds from the first frame), the first after `lead`, then `iv` apart and a half longer on every third (the orb's
-- longer hop). A tap within `w` of the landing hits, a tap before it but within 0.35 s is EARLY (and uses the landing), a
-- tap earlier still is ignored, and a landing no one tapped by `w` after it is LATE. `w` is never under MIN_HALF.
KINDS.combo = {
	init = function(q)
		local lead, iv = 0.62 * q.sl, 0.40 * q.sl
		local at, L = lead, {}
		for k = 0, q.n - 1 do
			if k > 0 then
				at += iv * (if k % 3 == 2 then 1.5 else 1)
			end
			table.insert(L, at)
		end
		q.st = { t = 0, k = 0, L = L, iv = iv, w = math.max(0.115 * q.wm, WheelQte.MIN_HALF) }
	end,
	update = function(q, dt)
		local s = q.st
		s.t += dt
		while not q.done and s.k < q.n and s.t > s.L[s.k + 1] + s.w do
			unit(q, false, "LATE")
			s.k += 1
		end
	end,
	down = function(q)
		local s = q.st
		if s.k >= q.n then
			return
		end
		local d = s.L[s.k + 1] - s.t
		if d > 0.35 then
			return
		end
		unit(q, math.abs(d) <= s.w, "EARLY")
		s.k += 1
	end,
}

-- breakfree: alternate left and right ("L" and "R") to fill the gauge before `D` runs out, as flurry's mash does, but
-- the same side twice stumbles (a taps' worth of 0.6 lost). The gauge's tiers are the beats; no first tap in 1.3 s is stuck.
local function breakFinish(q: Run)
	local s = q.st
	if s.ended then
		return
	end
	s.ended = true
	local hits = math.min(q.n, math.floor(s.fill * q.n + 1e-6))
	for j = 1, q.n do
		unit(q, j <= hits, if s.started then "SLOW" else "STUCK")
	end
end

KINDS.breakfree = {
	init = function(q)
		local S = math.max(1, q.n / 3)
		q.st = {
			taps = 0,
			need = math.max(4, math.floor(8 * (1 + 0.3 * (S - 1)) / q.wm ^ 0.3 + 0.5)),
			D = 1.7 * q.sl * (1 + 0.35 * (S - 1)),
			started = false,
			tt = 0, -- seconds since the first tap
			idle = 0, -- seconds waiting for it
			last = "", -- the side tapped last
			fill = 0,
			stumble = 0, -- seconds the stumble still shows
			ended = false,
		}
	end,
	update = function(q, dt)
		local s = q.st
		if s.ended then
			return
		end
		s.stumble = math.max(0, s.stumble - dt)
		if not s.started then
			s.idle += dt
			if s.idle > 1.3 then
				breakFinish(q)
			end
			return
		end
		s.tt += dt
		if s.tt >= s.D then
			breakFinish(q)
		end
	end,
	dir = function(q, d)
		local s = q.st
		if s.ended or (d ~= "L" and d ~= "R") then
			return
		end
		if s.last == d then
			s.taps = math.max(0, s.taps - 0.6)
			s.stumble = 0.25
			s.fill = math.min(1, s.taps / s.need)
			return
		end
		s.last, s.started = d, true
		s.taps += 1
		s.fill = math.min(1, s.taps / s.need)
		if s.fill >= 1 then
			breakFinish(q)
		end
	end,
}

-- simon: watch a pattern of up to three arrows light up, then press them back in order; a longer QTE is more waves. Each
-- step answered is a beat, a wrong arrow is a miss that uses the step (no second try), and a step not answered in 1.15 s is
-- LATE. Input while the pattern plays is ignored. `step` is how long each arrow lights (a narrower window plays it faster).
local function simonWave(q: Run, s: any)
	s.seq = {}
	for _ = 1, s.sizes[s.w] do
		local i
		i, q.rng = Rng.int(q.rng, 1, 4)
		table.insert(s.seq, DIRS[i])
	end
	s.ph, s.t, s.idx = "watch", 0, 0
end

local function simonAfter(q: Run, s: any)
	if not q.done and s.idx >= #s.seq then
		s.ph, s.t = "between", 0
	end
end

KINDS.simon = {
	init = function(q)
		local sizes, rem = {}, q.n
		while rem > 0 do
			table.insert(sizes, math.min(3, rem))
			rem -= 3
		end
		q.st = { sizes = sizes, w = 1, ph = "intro", t = 0, seq = {}, idx = 0, step = 0.30 * math.sqrt(q.wm) * q.sl }
	end,
	update = function(q, dt)
		local s = q.st
		s.t += dt
		if s.ph == "intro" then
			if s.t >= 0.1 then
				simonWave(q, s)
			end
		elseif s.ph == "watch" then
			if s.t > 0.12 + #s.seq * s.step + 0.05 then
				s.ph, s.t, s.idx = "repeat", 0, 0
			end
		elseif s.ph == "repeat" then
			if s.t > 1.15 then
				unit(q, false, "LATE")
				s.idx += 1
				s.t = 0
				simonAfter(q, s)
			end
		elseif s.ph == "between" then
			if s.t >= 0.25 then
				s.w += 1
				simonWave(q, s)
			end
		end
	end,
	dir = function(q, d)
		local s = q.st
		if s.ph ~= "repeat" then
			return
		end
		unit(q, d == s.seq[s.idx + 1], "WRONG")
		s.idx += 1
		s.t = 0
		simonAfter(q, s)
	end,
}

-- Running one ----------------------------------------------------------------------------------------------------

-- Start a QTE of `kind`: `n` beats (use `count`), window multiplier `wm` and slowness `sl` (both default 1),
-- seeded by `seed`. It takes no input until its title card (`gap`, default START_GAP seconds) is over.
function WheelQte.start(kind: string, n: number, seed: number, wm: number?, sl: number?, gap: number?): Run
	local def = KINDS[kind]
	assert(def ~= nil, `unknown QTE kind {kind}`)
	local q: Run = {
		kind = kind,
		n = math.clamp(math.floor(n), 1, WheelQte.MAX_N),
		wm = math.max(WheelQte.WM_MIN, wm or 1),
		sl = sl or 1,
		rng = Rng.seed(seed, #kind, 0x57),
		t = 0,
		ph = "gap",
		gap = gap or WheelQte.START_GAP,
		res = {},
		why = {},
		done = false,
		doneT = 0,
		st = nil,
	}
	def.init(q)
	return q
end

-- Advance `dt` seconds (at most MAX_DT: a longer frame is cut, as the prototype does; `advance` splits it).
function WheelQte.step(q: Run, dt: number)
	dt = math.min(dt, WheelQte.MAX_DT)
	if q.done then
		q.doneT += dt
		return
	end
	q.t += dt
	if q.ph == "gap" then
		if q.t >= q.gap then
			q.ph, q.t = "run", 0
		end
		return
	end
	KINDS[q.kind].update(q, dt)
end

-- Advance any number of seconds in STEP slices.
function WheelQte.advance(q: Run, seconds: number)
	local left = seconds
	while left > 1e-9 do
		local dt = math.min(left, WheelQte.STEP)
		WheelQte.step(q, dt)
		left -= dt
	end
end

local function live(q: Run): boolean
	return not q.done and q.ph == "run"
end

-- A tap, a click, Space or Enter going down.
function WheelQte.tap(q: Run)
	local f = KINDS[q.kind].down
	if f and live(q) then
		f(q)
	end
end

-- The button, key or finger coming up (only charge cares).
function WheelQte.release(q: Run)
	local f = KINDS[q.kind].up
	if f and live(q) then
		f(q)
	end
end

-- An arrow (a swipe, a pad or a key): "U", "R", "D" or "L" (block and chain only).
function WheelQte.dir(q: Run, d: Dir)
	local f = KINDS[q.kind].dir
	if f and live(q) then
		f(q, d)
	end
end

function WheelQte.hits(q: Run): number
	local h = 0
	for _, ok in q.res do
		if ok then
			h += 1
		end
	end
	return h
end

-- The result once `done` (before that, what has been scored so far).
function WheelQte.result(q: Run): Result
	local hits = WheelQte.hits(q)
	return { hits = hits, n = q.n, grade = WheelQte.grade(hits, q.n) }
end

-- What the server will do with a reported run: the same kind, count, window, slowness and seed, and the inputs the
-- player sent as `{ t = seconds since the run's first frame, e = "tap" | "release" | "U" | "R" | "D" | "L" }` in
-- time order; it is stepped to `endAt` seconds (the QTE's longest possible length is far shorter than that).
export type Input = { t: number, e: string }
function WheelQte.replay(
	kind: string,
	n: number,
	seed: number,
	wm: number?,
	sl: number?,
	inputs: { Input },
	endAt: number?
): Result
	local q = WheelQte.start(kind, n, seed, wm, sl)
	local at = 0
	for _, i in inputs do
		if i.t > at then
			WheelQte.advance(q, i.t - at)
			at = i.t
		end
		if i.e == "tap" then
			WheelQte.tap(q)
		elseif i.e == "release" then
			WheelQte.release(q)
		else
			WheelQte.dir(q, i.e :: Dir)
		end
	end
	local to = endAt or 60
	if to > at then
		WheelQte.advance(q, to - at)
	end
	return WheelQte.result(q)
end

return WheelQte
