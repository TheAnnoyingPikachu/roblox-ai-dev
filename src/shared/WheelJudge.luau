--!strict
-- The server's judge of a Wheel Duel round (decision 0199, P6). It owns the authoritative `WheelDuelRules` run and takes
-- what the person's screens send, one input at a time, in order. The client keeps a mirror run from the same seed and
-- applies the input this returns, so the two stay in step; the client's own opinion of a QTE is never taken.
--
-- What it judges:
--   - every input goes through `WheelDuelRules.apply`, which refuses what the phase, the plans, the aim list or the
--     numbers do not allow (so a forged order, target, level or phase gets nowhere);
--   - a reel stop is believed only as far as the time that has really gone by since the reels were let go (`at` is
--     seconds on the reel's own clock, so it cannot be more than the server's own seconds since the last answer);
--   - a QTE is not reported as `hits` but as the presses themselves, on the QTE's fixed 120 Hz clock (a tick
--     number each), and the server replays them (`WheelQte.replay`) over the pattern its own seed fixed. A press
--     later than the seconds that have really gone by is refused, so a QTE cannot be answered sooner than it takes;
--   - the inputs come in as a number and a count (`seq`): one lost, repeated or reordered is refused.
-- What it does not judge: that a human pressed. A script that presses at the right moment gets the right result, as it
-- does on the card combat's press channel (decision 0168); what a round pays is capped by the campaign's tables.
--
-- Pure: the caller gives the clock (`now`, the server's seconds), and nothing here reads one. No Roblox APIs.

local W = require("./WheelDuelRules")
local WheelQte = require("./WheelQte")
local WheelShow = require("./WheelShow")

local WheelJudge = {}

export type Judge = {
	run: any, -- the authoritative WheelDuelRules run
	seq: number, -- inputs accepted so far
	askedAt: number, -- the server clock when the person was last asked for something new (the reels were let go)
	over: boolean,
}
export type Press = { k: number, e: string } -- tick, and "tap" | "release" | "U" | "R" | "D" | "L"
-- The rules' inputs, except a QTE or a parry carries its presses (`log`), not hits.
export type Input = {
	t: string,
	level: number?,
	at: number?,
	which: string?,
	target: number?,
	choice: number?,
	list: { number }?,
	log: { Press }?,
	hits: number?,
	n: number?,
}

WheelJudge.KINDS = { "spin", "special", "stop", "redraw", "lock", "order", "aim", "qte", "parry", "pick" }
WheelJudge.TICK = WheelQte.STEP -- a QTE's clock: the press times are whole ticks of this
WheelJudge.MAX_LOG = 160 -- presses in one QTE's report (a flurry of nine taps needs a few dozen)
WheelJudge.MAX_TICK = math.round(60 / WheelQte.STEP) -- a minute: the replay's own end
WheelJudge.MAX_PER_TICK = 3 -- presses on one tick (a tap and its release, or two arrows pressed in one frame, are a hand's most)
WheelJudge.MAX_LIST = 8
WheelJudge.LATE = 0.05 -- seconds of grace on a time bound (a clock's rounding, not latency: a client's time only counts from after the answer it heard)
WheelJudge.TEXT_MAX = 2400 -- the longest `text` the wire takes (160 presses of the longest code)

local PRESS = { tap = true, release = true, U = true, R = true, D = true, L = true } :: { [string]: boolean }

local function finite(x: any): boolean
	return type(x) == "number" and x == x and x > -math.huge and x < math.huge
end

---------------------------------------------------------------------------------------------------------------------
-- The wire: what travels as (kind, number, text) after the `seq`
---------------------------------------------------------------------------------------------------------------------

-- An input as the client builds it: the rules' own inputs, except a QTE or a parry which is `{ t, log }` with
-- `log = { { k = tick, e = "tap" | "release" | "U" | "R" | "D" | "L" } }`. Returns the kind, a number and a text.
function WheelJudge.encode(input: any): (string, number, string)
	local t = input.t
	if t == "special" then
		return t, input.level or 0, ""
	elseif t == "stop" then
		return t, input.at or 0, ""
	elseif t == "redraw" then
		return t, 0, input.which or ""
	elseif t == "aim" then
		return t, input.target or 0, ""
	elseif t == "pick" then
		return t, input.choice or 0, ""
	elseif t == "order" then
		local parts = {}
		for _, unit in input.list or {} do
			table.insert(parts, tostring(unit))
		end
		return t, 0, table.concat(parts, ",")
	elseif t == "qte" or t == "parry" then
		local parts = {}
		for _, p in input.log or {} do
			table.insert(parts, `{p.k}:{p.e}`)
		end
		return t, 0, table.concat(parts, ",")
	end
	return t, 0, ""
end

-- The input a (kind, number, text) from the wire stands for, or nil when it is not shaped like one. It checks shape
-- and size only; the rules and the judge check meaning.
function WheelJudge.decode(t: any, num: any, text: any): any?
	if type(t) ~= "string" or not finite(num) or type(text) ~= "string" or #text > WheelJudge.TEXT_MAX then
		return nil
	elseif t == "spin" or t == "lock" then
		return { t = t }
	elseif t == "special" then
		return { t = t, level = num }
	elseif t == "stop" then
		return { t = t, at = num }
	elseif t == "redraw" then
		return if text == "move" or text == "effect" then { t = t, which = text } else nil
	elseif t == "aim" then
		return { t = t, target = num }
	elseif t == "pick" then
		return { t = t, choice = num }
	elseif t == "order" then
		local list = {}
		for part in string.gmatch(text, "[^,]+") do
			local unit = tonumber(part)
			if unit == nil or not finite(unit) or #list >= WheelJudge.MAX_LIST then
				return nil
			end
			table.insert(list, unit)
		end
		return { t = t, list = list }
	elseif t == "qte" or t == "parry" then
		local log = {}
		for part in string.gmatch(text, "[^,]+") do
			local k, e = string.match(part, "^(%d+):(%a+)$")
			if k == nil or e == nil or PRESS[e] ~= true or #log >= WheelJudge.MAX_LOG then
				return nil
			end
			table.insert(log, { k = tonumber(k) :: number, e = e })
		end
		return { t = t, log = log }
	end
	return nil
end

---------------------------------------------------------------------------------------------------------------------
-- The person's QTE (the client's host: WheelPlay runs it, and the spec runs the same code)
---------------------------------------------------------------------------------------------------------------------

-- A QTE stepped in whole ticks (`WheelJudge.TICK`) whatever the frames' length, with each press applied at once and
-- logged with the tick it came in on (the ticks stepped so far): the judge's replay of that log does the same sums, so
-- it scores what the person saw. `log` is what `WheelJudge.encode` sends.
export type Host = { q: WheelQte.Run, k: number, rest: number, log: { Press }, here: number }

function WheelJudge.host(q: WheelQte.Run): Host
	return { q = q, k = 0, rest = 0, log = {}, here = 0 }
end

-- `e` (a tap, a release or an arrow) pressed now. A press the judge would refuse is dropped, and not applied either:
-- one past the log's or a tick's limit (a hand does not press four times in a tick; a slow frame that brings four at
-- once keeps the first three), one past a minute, or one that is not a press. One after the QTE is done changes nothing,
-- and is dropped so that it does not use up the log.
function WheelJudge.press(h: Host, e: string)
	local q = h.q
	if q.done or PRESS[e] ~= true or #h.log >= WheelJudge.MAX_LOG or h.k > WheelJudge.MAX_TICK then
		return
	end
	local last = h.log[#h.log]
	if last and last.k == h.k and h.here >= WheelJudge.MAX_PER_TICK then
		return
	end
	h.here = if last and last.k == h.k then h.here + 1 else 1
	table.insert(h.log, { k = h.k, e = e })
	if e == "tap" then
		WheelQte.tap(q)
	elseif e == "release" then
		WheelQte.release(q)
	else
		WheelQte.dir(q, e :: WheelQte.Dir)
	end
end

-- `dt` seconds on: its whole ticks are stepped, and the rest is kept for the next frame (the QTE keeps stepping once
-- done, as its screen's own timings need).
function WheelJudge.advance(h: Host, dt: number)
	h.rest += dt
	while h.rest >= WheelJudge.TICK do
		WheelQte.step(h.q, WheelJudge.TICK)
		h.k += 1
		h.rest -= WheelJudge.TICK
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The judge
---------------------------------------------------------------------------------------------------------------------

-- A judge of a round of `fighters` against `fight` (WheelShow.setup's two halves), from `seed`, begun at `now`.
-- `opts` (the campaign's `foeHp` and `foeDmg`, as `WheelCampaign.options` holds them, a bounty's `redraws` and the intro's
-- `lesson`) size the foes and the redraws and keep the animals standing; the client's mirror is made with the same ones (`WheelShow.options`). Nil and the rules' reason
-- when they cannot make a run.
function WheelJudge.new(
	fighters: { W.Fighter },
	fight: W.Fight,
	seed: number,
	now: number,
	opts: WheelShow.Sizing?
): (Judge?, string?)
	local run, why = W.new(fighters, seed, WheelShow.options(fight, opts))
	if run == nil then
		return nil, why
	end
	return { run = run, seq = 0, askedAt = now, over = false }, nil
end

-- A QTE's report checked and replayed: the hits the run's QTE gives those presses. Nil and a reason when it is not a
-- report that could have been played. The replay is the client host's own loop, a tick at a time (the presses of a
-- tick, then one `WheelQte.step` of a tick), so the two do the same float sums and cannot differ by a tie.
local function judgeLog(j: Judge, log: any, elapsed: number): (number?, string?)
	local n = if type(log) == "table" then #log else 0
	if type(log) ~= "table" or n > WheelJudge.MAX_LOG then
		return nil, "bad"
	end
	local last, same = 0, 0
	for i = 1, n do -- (the array part only: a key a hand added to the table is not a press)
		local p = log[i]
		if type(p) ~= "table" or PRESS[p.e] ~= true or not finite(p.k) then
			return nil, "bad"
		elseif p.k ~= math.floor(p.k) or p.k < last or p.k > WheelJudge.MAX_TICK then
			return nil, "bad"
		end
		same = if i > 1 and p.k == last then same + 1 else 1
		if same > WheelJudge.MAX_PER_TICK then
			return nil, "bad"
		end
		last = p.k
	end
	if last * WheelJudge.TICK > elapsed + WheelJudge.LATE then
		return nil, "early" -- (a press the QTE could not have had the time for)
	end
	local spec = j.run.qte
	local q = WheelQte.start(spec.kind, spec.n, WheelShow.qteSeed(j.run), spec.wm, spec.sl)
	local i = 1
	for tick = 0, WheelJudge.MAX_TICK do
		while i <= n and log[i].k == tick do
			local e = log[i].e
			if e == "tap" then
				WheelQte.tap(q)
			elseif e == "release" then
				WheelQte.release(q)
			else
				WheelQte.dir(q, e :: WheelQte.Dir)
			end
			i += 1
		end
		if q.done then
			break
		end
		WheelQte.step(q, WheelJudge.TICK)
	end
	return WheelQte.hits(q), nil
end

-- Takes the person's `seq`-th input at server time `now`. Returns (true, nil, the input as the rules took it) or
-- (false, why) with the run untouched. The client applies the returned input to its mirror: for a QTE it is the
-- rules' `{ t, hits, n }` with the server's hits, not a number the client chose.
function WheelJudge.input(j: Judge, seq: any, input: any, now: number): (boolean, string?, any?)
	if j.over then
		return false, "over", nil
	elseif seq ~= j.seq + 1 then
		return false, "seq", nil
	elseif type(input) ~= "table" or type(input.t) ~= "string" or not finite(now) then
		return false, "bad", nil
	end
	local run = j.run
	local rolling = run.cur -- (who is rolling now: a stop that hands the reels on is not a first stop)
	local elapsed = math.max(0, now - j.askedAt)
	local applied: any
	if input.t == "qte" or input.t == "parry" then
		if run.phase ~= input.t then
			return false, "phase", nil
		end
		local hits, why = judgeLog(j, input.log, elapsed)
		if hits == nil then
			return false, why, nil
		end
		applied = { t = input.t, hits = hits, n = run.qte.n }
	elseif input.t == "stop" then
		if not finite(input.at) then
			return false, "bad", nil
		elseif input.at > elapsed + WheelJudge.LATE then
			return false, "early", nil
		end
		applied = { t = "stop", at = input.at }
	else
		applied = input
	end
	local ok, events = W.apply(run, applied)
	if not ok then
		return false, events[1].why, nil
	end
	j.seq += 1
	if not (applied.t == "stop" and run.phase == "spin" and run.cur == rolling) then
		j.askedAt = now -- (a first stop leaves the other reel running on the same clock; anything else asks for something new)
	end
	j.over = run.phase == "over"
	return true, nil, applied
end

return WheelJudge
