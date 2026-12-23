--!strict
local T = require("./framework")
local fs = require("@lune/fs")
local W = require("../src/shared/WheelDuelRules")
local WheelShow = require("../src/shared/WheelShow")

local describe, it, expect = T.describe, T.it, T.expect
local K = W.K

---------------------------------------------------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------------------------------------------------

local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 1e-9)
end

-- A tiny generator for the bots' own dice, so they never touch the run's Rng.
local function dice(seed: number): () -> number
	local x = seed * 7919 + 1
	return function()
		x = (x * 48271) % 2147483647
		return x / 2147483647
	end
end

-- A value as one string, tables with their keys in order: for comparing two runs.
local function flat(v: any): string
	if type(v) ~= "table" then
		return tostring(v)
	end
	local keys = {}
	for k in v do
		table.insert(keys, k)
	end
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)
	local parts = {}
	for _, k in keys do
		table.insert(parts, `{k}={flat(v[k])}`)
	end
	return `\{{table.concat(parts, ",")}\}`
end
local function digest(events: { any }): string
	local out = {}
	for _, e in events do
		table.insert(out, flat(e))
	end
	return table.concat(out, "\n")
end

local function stateDigest(run: any): string
	local parts = { run.phase, tostring(run.result), tostring(run.fight), tostring(run.round) }
	for _, u in run.me do
		table.insert(
			parts,
			`{u.id}:{u.hp}:{u.pw}:{tostring(u.down)}:{table.concat(u.top, ",")}:{table.concat(u.bot, ",")}`
		)
	end
	for _, u in run.foe do
		table.insert(parts, `{u.id}:{u.hp}:{tostring(u.down)}`)
	end
	return table.concat(parts, "|")
end

local function append(into: { any }, from: { any })
	for _, e in from do
		table.insert(into, e)
	end
end

-- Applies an input that must be accepted.
local function go(run: any, input: any, into: { any }?): { any }
	local ok, ev = W.apply(run, input)
	if not ok then
		error(`refused {input.t}: {ev[1].why} (phase {run.phase})`, 2)
	end
	if into then
		append(into, ev)
	end
	return ev
end

-- The first event of type `t` (with the fields of `where`); nil if none. Typed `any`: a test that reads a field means to fail loud.
local function find(events: { any }, t: string, where: { [string]: any }?): any
	for _, e in events do
		if e.t == t then
			local match = true
			for k, v in (where or {}) :: { [string]: any } do
				if e[k] ~= v then
					match = false
				end
			end
			if match then
				return e
			end
		end
	end
	return nil
end
local function findAll(events: { any }, t: string): { any }
	local out = {}
	for _, e in events do
		if e.t == t then
			table.insert(out, e)
		end
	end
	return out
end

local ROLLING = { choose = true, spin = true, landed = true }

-- One whole round by a scripted team. `pins[unit] = { top = id, bot = id }` fixes what that fighter's reels hold (each
-- reel has one card, so any tap lands it); `hits[unit]` is how many of its QTE's n it lands (a number, or "all" or
-- "none"; default all); `parry` the same for every parry. Stops before the next round's first input.
type Script = {
	pins: { [number]: { top: string?, bot: string? } }?,
	hits: { [number]: any }?,
	parry: any?,
	targets: { [number]: number }?,
	order: { number }?,
	special: { [number]: number }?,
	beforeQte: ((run: any) -> ())?,
}
local function hitsOf(spec: any, want: any): number
	if want == nil or want == "all" then
		return spec.n
	elseif want == "none" then
		return 0
	end
	return math.min(want, spec.n)
end
local function playRound(run: any, script: Script?, stopAt: string?): { any }
	local s: Script = script or ({} :: Script)
	local out: { any } = {}
	for unit, pin in (s.pins or {}) :: { [number]: { top: string?, bot: string? } } do
		local u = run.me[unit]
		if pin.top then
			table.clear(u.top)
			u.top[1] = pin.top
		end
		if pin.bot then
			table.clear(u.bot)
			u.bot[1] = pin.bot
		end
	end
	local round, fight = run.round, run.fight
	for guard = 1, 400 do
		local ph = run.phase
		if ph == stopAt or ph == "pick" or ph == "over" then
			return out
		elseif ROLLING[ph] and (run.round ~= round or run.fight ~= fight) then
			return out
		end
		if ph == "choose" then
			local level = (s.special or {})[run.cur.unit]
			go(run, if level then { t = "special", level = level } else { t = "spin" }, out)
		elseif ph == "spin" then
			go(run, { t = "stop", at = math.max(0.2, run.tapAt) }, out)
		elseif ph == "landed" then
			go(run, { t = "lock" }, out)
		elseif ph == "order" then
			local list: { any } = s.order or {}
			if s.order == nil then
				for _, plan in run.plans do
					table.insert(list, plan.unit)
				end
			end
			go(run, { t = "order", list = list }, out)
		elseif ph == "aim" then
			local want = (s.targets or {})[run.aim.unit]
			go(run, { t = "aim", target = want or run.aim.list[1] }, out)
		elseif ph == "qte" then
			if s.beforeQte then
				s.beforeQte(run)
			end
			go(run, { t = "qte", hits = hitsOf(run.qte, (s.hits or {})[run.qte.unit]), n = run.qte.n }, out)
		elseif ph == "parry" then
			go(run, { t = "parry", hits = hitsOf(run.qte, s.parry), n = run.qte.n }, out)
		else
			error(`stuck in {ph} (guard {guard})`)
		end
	end
	error("a round does not end")
end

-- A team of `n` fighters of the classes given, with plenty of health, against one foe with plenty too.
local function lab(classes: { string }, foeReels: { top: { string }, bot: { string } }?, o: { [string]: any }?): any
	local opt: { [string]: any } = o or {}
	local team = {}
	for i, class in classes do
		table.insert(team, {
			id = `f{i}`,
			class = class,
			hp = (opt.hps or {})[i] or opt.hp or 1000,
			have = (opt.haves or {})[i],
			charge = (opt.power or {})[i],
			power = (opt.strength or {})[i],
			kit = (opt.kits or {})[i],
			guard = (opt.guards or {})[i],
			wide = (opt.wides or {})[i],
			gain = (opt.gains or {})[i],
			spare = (opt.spares or {})[i],
			bot = (opt.bots or {})[i],
		})
	end
	local reels = foeReels or { top = { "eclaw" }, bot = { "skull" } }
	local fights = opt.fights
		or {
			{
				name = "LAB",
				foes = opt.foes or { { id = "dummy", hp = opt.foeHp or 1000 } },
				top = reels.top,
				bot = reels.bot,
				index = opt.index,
			},
		}
	local run, why =
		W.new(team, opt.seed or 1, { fights = fights, foeHp = opt.foeHpMult, foeDmg = opt.foeDmg, assist = opt.assist })
	assert(run, why)
	return run
end

---------------------------------------------------------------------------------------------------------------------
-- The bots: whole default runs by a policy
---------------------------------------------------------------------------------------------------------------------

type Bot = { name: string, hit: number, aim: number }
local BOTS: { Bot } = {
	{ name = "perfect", hit = 1, aim = 1 },
	{ name = "70% hits", hit = 0.7, aim = 0.7 },
	{ name = "40% hits", hit = 0.4, aim = 0.4 },
	{ name = "25% hits", hit = 0.25, aim = 0.25 },
	{ name = "none", hit = 0, aim = 0 },
}
-- The bot is WheelShow's (the stage's watched round plays with it too).
local botInput = WheelShow.bot

-- Plays a run to its end, or until a fight passes `maxRounds` rounds (a loss). Returns every event.
local function drive(run: any, bot: Bot, seed: number, maxRounds: number): { any }
	local rnd = dice(seed)
	local events: { any } = {}
	append(events, run.opening)
	for _ = 1, 20000 do
		if run.phase == "over" or run.round > maxRounds then
			return events
		end
		go(run, botInput(run, bot, rnd), events)
	end
	error("a run does not end")
end

type Outcome = { won: boolean, rounds: number, fights: number, damage: number }
-- A fight past this many rounds is given up as a loss: the module has no round limit of its own.
local ROUND_CAP = 60
local function playDefault(bot: Bot, seed: number): (Outcome, any, { any })
	local run = W.new(W.DEFAULT_TEAM, seed)
	assert(run, "the default team must make a run")
	local events = drive(run, bot, seed, ROUND_CAP)
	local damage = 0
	for _, e in events do
		if e.t == "dmg" and e.side == "me" then
			damage += e.amount
		end
	end
	local started = findAll(events, "fightStart")
	return {
		won = run.result == "won",
		rounds = #findAll(events, "roundStart"),
		fights = #started,
		damage = damage,
	},
		run,
		events
end

---------------------------------------------------------------------------------------------------------------------
-- Data
---------------------------------------------------------------------------------------------------------------------

describe("WheelDuelRules data", function()
	it("has every move of v5 with its numbers", function()
		-- id, class, target, pow, window class, press label, inputs, amp name, amp type
		local rows: { { any } } = {
			{ "swipe", "attack", "foe", 0.8, "wide", "ring", 1, "SWEEP", "spread" },
			{ "open", "attack", "foe", 1.0, "norm", "needle", 1, "AMBUSH", "scale" },
			{ "claw", "attack", "foe", 0.7, "norm", "ring", 1, "REND", "spread" },
			{ "close", "attack", "foe", 1.0, "norm", "needle", 1, "EXECUTE", "scale" },
			{ "bite", "attack", "foe", 2.5, "narrow", "hold", 1, "MAUL", "scale" },
			{ "peck", "utility", "foe", 0.5, "wide", "ring", 1, "FLURRY", "scale" },
			{ "mend", "utility", "ally", 0, "norm", "ring", 1, "MEND ALL", "spread" },
			{ "mark", "utility", "foe", 0, "norm", "needle", 1, "DEEP MARK", "scale" },
			{ "sap", "utility", "foe", 0, "norm", "ring", 1, "SAP ALL", "spread" },
			{ "revive", "utility", "ally", 0, "norm", "arrows", 3, "RESURGE", "scale" },
			{ "shove", "defense", "foe", 0.8, "wide", "ring", 1, "BULLDOZE", "scale" },
			{ "brace", "defense", "self", 0, "norm", "needle", 1, "SHIELD WALL", "spread" },
			{ "taunt", "defense", "self", 0, "norm", "hold", 1, "CHALLENGE", "scale" },
			{ "cover", "defense", "ally", 0, "norm", "arrows", 3, "BASTION", "scale" },
			{ "ram", "defense", "self", 0, "norm", "needle", 1, "BATTERING LINE", "spread" },
			{ "skull", "skull", "none", 0, "", "none", 0, nil, nil },
			{ "eclaw", "enemy", "foe", 1.0, "norm", "ring", 1, "RAKING SWEEP", "spread" },
			{ "egore", "enemy", "foe", 0.7, "norm", "ring", 1, "RENDING HOWL", "spread" },
			{ "ebite", "enemy", "foe", 1.6, "norm", "ring", 1, "MAUL", "scale" },
		}
		local count = 0
		for _ in W.MOVES do
			count += 1
		end
		expect(count).toBe(#rows)
		for _, r in rows do
			local m = W.MOVES[r[1]]
			expect(m ~= nil).toBeTruthy()
			expect(m.cls).toBe(r[2])
			expect(m.tgt).toBe(r[3])
			expect(m.pow).toBe(r[4])
			expect(m.qw).toBe(r[5])
			expect(m.qte).toBe(r[6])
			expect(m.inputs).toBe(r[7])
			expect(m.amp).toBe(r[8])
			expect(m.ampType).toBe(r[9])
		end
	end)

	it("has every effect card with its QTE value and flags", function()
		-- id, qadd, then the one flag it carries
		local rows: { { any } } = {
			{ "amp3", 3, "amp", 3 },
			{ "dbl", 2, "mult", 2 },
			{ "half", 2, "amp", 2 },
			{ "clutch", 2, "clutch", true },
			{ "steady", 1, "wide", 1.5 },
			{ "slow", 1, "slow", 1.3 },
			{ "net", 1, "net", true },
			{ "under", 2, "under", true },
			{ "opener", 2, "opener", true },
			{ "hunter", 1, "hunter", true },
			{ "vulture", 1, "vulture", true },
			{ "ppay", 2, "ppay", true },
			{ "cheer", 1, "cheer", true },
			{ "pass", 1, "pass", true },
			{ "fizzle", 0, "mult", 0.5 },
			{ "skull", 0, "dud", true },
			{ "pw1", 2, "power", 1 },
			{ "pw2", 3, "power", 2 },
			{ "pw3", 4, "power", 3 },
		}
		local count = 0
		for _ in W.CARDS do
			count += 1
		end
		expect(count).toBe(#rows)
		for _, r in rows do
			local c = W.CARDS[r[1]]
			expect(c ~= nil).toBeTruthy()
			expect(c.qadd).toBe(r[2])
			expect(c[r[3]]).toBe(r[4])
		end
		expect(W.CARDS.amp3.nSpread).toBe(3)
		expect(W.CARDS.half.nSpread).toBe(1)
		expect(W.CARDS.clutch.nSpread).toBe(1)
		expect(#W.CARD_POOL).toBe(14)
		for _, id in W.CARD_POOL do
			expect(id == "fizzle" or id == "skull" or string.sub(id, 1, 2) == "pw").toBe(false)
		end
	end)

	it("has the twelve specials with their numbers", function()
		-- id, aim, main, all
		local rows: { { any } } = {
			{ "tiger1", true, 2.2, nil },
			{ "tiger2", false, nil, 1.7 },
			{ "tiger3", true, 3.8, 2.1 },
			{ "wolf1", true, 2.0, nil },
			{ "wolf2", false, nil, 1.1 },
			{ "wolf3", false, nil, 2.0 },
			{ "owl1", false, 0.9, nil },
			{ "owl2", false, nil, nil },
			{ "owl3", false, nil, 1.2 },
			{ "rhino1", true, 1.8, nil },
			{ "rhino2", true, 1.9, 1.0 },
			{ "rhino3", false, nil, 2.0 },
		}
		local count = 0
		for _ in W.SPECIALS do
			count += 1
		end
		expect(count).toBe(12)
		for _, r in rows do
			local s = W.SPECIALS[r[1]]
			expect(s.aim).toBe(r[2])
			expect(s.main).toBe(r[3])
			expect(s.all).toBe(r[4])
			expect(s.tgt).toBe(if r[2] then "foe" else "none")
		end
		local s = W.SPECIALS
		expect(s.tiger3.burnPct).toBe(0.4)
		expect(s.wolf1.mark.bonus).toBe(0.35)
		expect(s.wolf3.pack).toBe(0.6)
		expect(s.owl3.revive).toBe(0.4)
		expect(s.owl3.sap.pct).toBe(0.35)
		expect(s.rhino2.shield).toBe(0.12)
		expect(s.rhino3.taunt).toBe(2)
	end)

	it("starts every kit with v5's reels and the default team and fights with v5's numbers", function()
		expect(table.concat(W.REELS.tiger.top, " ")).toBe("swipe swipe open claw close bite skull")
		expect(table.concat(W.REELS.tiger.bot, " ")).toBe("amp3 amp3 dbl opener vulture steady ppay fizzle skull")
		expect(table.concat(W.REELS.wolf.bot, " ")).toBe("amp3 amp3 dbl under hunter net clutch fizzle skull")
		expect(table.concat(W.REELS.owl.top, " ")).toBe("peck mend mend mark sap revive skull")
		expect(table.concat(W.REELS.rhino.top, " ")).toBe("shove brace taunt cover ram shove skull")
		for _, reels in W.REELS do
			expect(#reels.top).toBe(7)
			expect(#reels.bot).toBe(9)
			for _, id in reels.top do
				expect(W.MOVES[id] ~= nil).toBeTruthy()
			end
			for _, id in reels.bot do
				expect(W.CARDS[id] ~= nil).toBeTruthy()
			end
		end
		local hp = 0
		for _, f in W.DEFAULT_TEAM do
			hp += f.hp
		end
		expect(hp).toBe(430)
		expect(#W.DEFAULT_FIGHTS).toBe(3)
		local totals = {}
		for i, f in W.DEFAULT_FIGHTS do
			local sum = 0
			for _, foe in f.foes do
				sum += foe.hp
			end
			totals[i] = sum
		end
		expect(totals[1]).toBe(180)
		expect(totals[2]).toBe(230)
		expect(totals[3]).toBe(440)
		expect(W.DEFAULT_FIGHTS[3].foes[2].boss).toBe(true)
		expect(#W.DEFAULT_FIGHTS[1].top).toBe(5)
		expect(#W.DEFAULT_FIGHTS[3].bot).toBe(8)
	end)

	it("keeps BASE_N equal to WheelQte's, once that module is in the tree (this module must not require it)", function()
		local path = "src/shared/WheelQte.luau"
		if not fs.isFile(path) then
			return -- STATION-353 is not here yet: the first PR that has both runs this
		end
		local body = string.match(fs.readFile(path), "WheelQte%.BASE_N%s*=%s*(%b{})") :: string
		local found = 0
		for kind, n in string.gmatch(body, "(%a+)%s*=%s*(%d+)") do
			expect(W.BASE_N[kind]).toBe(tonumber(n))
			found += 1
		end
		expect(found).toBe(12) -- (the nine first and the three later)
		expect((string.find(fs.readFile("src/shared/WheelDuelRules.luau"), 'WheelQte"', 1, true))).toBeNil()
	end)

	it("holds v5's tuning numbers in K", function()
		expect(K.damage.BASE).toBe(34)
		expect(K.damage.FOE_BASE).toBe(14)
		expect(K.damage.CAP_MOVE).toBe(5)
		expect(K.damage.CAP_FOE).toBe(3.5)
		expect(K.damage.CAP_SPECIAL).toBe(8)
		expect(K.damage.FOE_UP).toBe(0.25)
		expect(K.pay.MOVE.perfect).toBe(1.15)
		expect(K.pay.MOVE.great).toBe(0.95)
		expect(K.pay.MOVE.good).toBe(0.8)
		expect(K.pay.MOVE.miss).toBe(0.25)
		expect(K.pay.SPECIAL.perfect).toBe(1.25)
		expect(K.pay.SPECIAL.great).toBe(1.05)
		expect(K.pay.SPECIAL.good).toBe(0.85)
		expect(K.pay.SPECIAL.miss).toBe(0.5)
		expect(K.pay.PARRY.perfect).toBe(0.85)
		expect(K.pay.PARRY.great).toBe(0.55)
		expect(K.pay.PARRY.good).toBe(0.3)
		expect(K.pay.PARRY.miss).toBe(0)
		expect(K.qte.WM.wide).toBe(1.55)
		expect(K.qte.WM.narrow).toBe(0.62)
		expect(K.qte.WM_FLOOR).toBe(0.42)
		expect(K.qte.SCALE_WM).toBe(0.65)
		expect(K.qte.FOE_SCALE_WM).toBe(0.7)
		expect(K.qte.PASS_WM).toBe(1.25)
		expect(K.qte.DEFENCE_PARRY_WM).toBe(1.4)
		expect(K.bonus.CHAIN).toBe(0.1)
		expect(K.bonus.CAP).toBe(1)
		expect(K.bonus.UNDER).toBe(0.6)
		expect(K.bonus.UNDER_BELOW).toBe(0.4)
		expect(K.bonus.OPENER).toBe(0.5)
		expect(K.bonus.HUNTER).toBe(0.4)
		expect(K.bonus.VULTURE).toBe(0.4)
		expect(K.bonus.PPAY).toBe(0.5)
		expect(K.bonus.CHEER).toBe(0.25)
		expect(K.power.LEVEL).toBe(100)
		expect(K.power.MAX).toBe(300)
		expect(K.power.LEVELS * K.power.LEVEL).toBe(K.power.MAX)
		expect(K.power.HIT).toBe(9)
		expect(K.power.BONUS.perfect).toBe(22)
		expect(K.power.BONUS.great).toBe(9)
		expect(K.power.PARRY_HIT).toBe(4)
		expect(K.power.PARRY_BONUS.perfect).toBe(10)
		expect(K.power.PARRY_BONUS.great).toBe(4)
		expect(K.reel.MOVE_SPEED).toBe(7)
		expect(K.reel.EFFECT_SPEED).toBe(7.6)
		expect(K.reel.TAP_GUARD).toBe(0.15)
		expect(K.reel.REDRAWS).toBe(1)
		expect(K.reel.MOVE_MAX).toBe(10)
		expect(K.reel.EFFECT_MAX).toBe(11)
		expect(K.pick.COUNT).toBe(3)
		expect(K.pick.TRIES).toBe(60)
		expect(K.pick.SWAP_TOP).toBe(0.5)
		expect(K.pick.ROTATE_TRIES).toBe(12)
		expect(K.pick.HEAL).toBe(0.4)
		expect(K.pick.RISE).toBe(0.3)
		expect(K.status.TURNS).toBe(2)
		expect(K.move.MEND).toBe(0.2)
		expect(K.move.REVIVE_DOWN).toBe(0.2)
		expect(K.move.REVIVE_LIVE).toBe(0.15)
		expect(K.move.COVER).toBe(0.2)
		expect(K.move.AMBUSH).toBe(0.5)
		expect(K.move.LOW).toBe(0.4)
		expect(K.status.MARK).toBe(0.25)
		expect(K.status.SAP).toBe(0.25)
		expect(K.status.BRACE).toBe(0.3)
		expect(K.status.RAM).toBe(1.4)
	end)

	it("keeps the kinds' base counts in step with the nine first QTEs", function()
		local kinds = { "strike", "charge", "flurry", "block", "chain", "skill", "triple", "reverse", "echo" }
		local seen = 0
		for _, class in { "attack", "defense", "utility" } do
			for _, kind in W.QTE_KINDS[class] do
				expect(W.BASE_N[kind] ~= nil).toBeTruthy()
				expect(table.find(kinds, kind) ~= nil).toBeTruthy()
				seen += 1
			end
		end
		expect(seen).toBe(9)
		expect(#W.QTE_KINDS.attack).toBe(3)
		expect(#W.QTE_KINDS.defense).toBe(2)
		expect(#W.QTE_KINDS.utility).toBe(4)
		expect(W.BASE_N.flurry).toBe(3)
		expect(W.BASE_N.chain).toBe(3)
		expect(W.BASE_N.triple).toBe(3)
		expect(W.BASE_N.reverse).toBe(2)
		expect(W.BASE_N.echo).toBe(1)
	end)

	it("has the three later QTEs' base count (3 each) and deals none of them yet (P17a: P17c deals them)", function()
		for _, kind in { "combo", "breakfree", "simon" } do
			expect(W.BASE_N[kind]).toBe(3)
			for _, class in { "attack", "defense", "utility" } do
				expect(table.find(W.QTE_KINDS[class], kind)).toBeNil()
			end
		end
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- Reels and rolls
---------------------------------------------------------------------------------------------------------------------

describe("WheelDuelRules reels", function()
	it("rolls the team in class order (utility, defence, attack), then by place", function()
		local run = W.new(W.DEFAULT_TEAM, 1)
		expect(table.concat(run.rollOrder, ",")).toBe("3,4,1,2") -- owl, rhino, tiger, wolf
		expect(run.cur.unit).toBe(3)
		expect(run.phase).toBe("spin")
		local lone = lab({ "defense", "attack", "utility", "attack" })
		expect(table.concat(lone.rollOrder, ",")).toBe("3,1,2,4")
	end)

	it("draws each reel's start once, move reel first, from the run's Rng", function()
		local Rng = require("../src/shared/Rng")
		local run = W.new(W.DEFAULT_TEAM, 11)
		local x, state = Rng.next(Rng.seed(11, 4))
		local y = Rng.next(state)
		expect(run.reels.move.pos0).toBe(math.floor(x * 7))
		expect(run.reels.effect.pos0).toBe(math.floor(y * 9))
		expect(run.reels.move.speed).toBe(7)
		expect(run.reels.effect.speed).toBe(7.6)
		expect(#run.reels.move.ids).toBe(7)
		expect(#run.reels.effect.ids).toBe(9)
	end)

	it("lands a tap on the card ceil(position) + 2 slots ahead", function()
		local run = W.new(W.DEFAULT_TEAM, 5)
		local reel = run.reels.move
		local n, p0 = #reel.ids, reel.pos0
		-- exactly on a slot: that slot + 2
		local card, tgt = W.landAt(run, "move", 0)
		expect(tgt).toBe(p0 + 2)
		expect(card).toBe(reel.ids[(p0 + 2) % n + 1])
		-- 0.2 of a slot on: ceil is the next slot, so + 3
		card, tgt = W.landAt(run, "move", 0.2 / 7)
		expect(tgt).toBe(p0 + 3)
		expect(card).toBe(reel.ids[(p0 + 3) % n + 1])
		-- the card under the marker is the rounded position
		expect(W.reelAt(run, "move", 0)).toBe(reel.ids[p0 % n + 1])
		expect(W.reelAt(run, "move", 0.6 / 7)).toBe(reel.ids[(p0 + 1) % n + 1])
		expect(W.reelAt(run, "nope", 0)).toBeNil()
	end)

	it(
		"gives each landing a window of 1 / speed seconds: 143 ms on the move reel, 132 ms on the effect reel",
		function()
			local run = W.new(W.DEFAULT_TEAM, 9)
			for _, slot in { "move", "effect" } do
				local reel = run.reels[slot]
				local id = reel.ids[3]
				local mid = W.stopTime(run, slot, id, 0) :: number
				local _, tgt = W.landAt(run, slot, mid)
				local w = 1 / reel.speed
				expect(select(2, W.landAt(run, slot, mid + 0.45 * w))).toBe(tgt)
				expect(select(2, W.landAt(run, slot, mid - 0.45 * w))).toBe(tgt)
				expect(select(2, W.landAt(run, slot, mid + 0.55 * w))).toBe((tgt :: number) + 1)
				expect(select(2, W.landAt(run, slot, mid - 0.55 * w))).toBe((tgt :: number) - 1)
			end
			expect(near(1 / 7, 0.142857, 1e-6)).toBeTruthy()
		end
	)

	it(
		"finds a stop time for every card on a reel, never before the time asked, and none for a card it lacks",
		function()
			local run = W.new(W.DEFAULT_TEAM, 4)
			for _, slot in { "move", "effect" } do
				local reel = run.reels[slot]
				for _, id in reel.ids do
					for _, from in { 0, 0.15, 1.7 } do
						local t = W.stopTime(run, slot, id, from) :: number
						expect(t >= from).toBeTruthy()
						expect((W.landAt(run, slot, t))).toBe(id)
					end
				end
			end
			expect(W.stopTime(run, "move", "bite", 0) == nil).toBe(not table.find(run.reels.move.ids, "bite"))
			expect(W.stopTime(run, "move", "amp3", 0)).toBeNil()
		end
	)

	it(
		"makes a reel a pure function of its start and a time: reelAt, landAt and stopTime read, never draw or write",
		function()
			local a, b = W.new(W.DEFAULT_TEAM, 21), W.new(W.DEFAULT_TEAM, 21)
			local before, snapshot = a.rng, flat(a)
			for k = 0, 40 do
				local t = k * 0.07
				expect(W.reelAt(a, "move", t)).toBe(W.reelAt(b, "move", t))
				expect(W.reelAt(a, "effect", t)).toBe(W.reelAt(b, "effect", t))
				local ca, ta = W.landAt(a, "effect", t)
				local cb, tb = W.landAt(b, "effect", t)
				expect(ca).toBe(cb)
				expect(ta).toBe(tb)
				expect(W.stopTime(a, "move", "swipe", t)).toBe(W.stopTime(b, "move", "swipe", t))
			end
			expect(a.rng).toBe(before)
			expect(flat(a)).toBe(snapshot) -- no field of the run, the reels included, was touched
			local starts = {}
			for seed = 1, 12 do
				starts[(W.new(W.DEFAULT_TEAM, seed) :: any).reels.move.pos0] = true
			end
			local distinct = 0
			for _ in starts do
				distinct += 1
			end
			expect(distinct > 3).toBeTruthy() -- another seed, another reel
		end
	)

	it("takes the first tap on the move reel and the next on the effect reel, and only after the guard", function()
		local run = W.new(W.DEFAULT_TEAM, 2)
		local frozen = stateDigest(run)
		for _, bad in { 0, 0.14, -1, 500, 0 / 0, "x" } :: { any } do
			local ok, ev = W.apply(run, { t = "stop", at = bad })
			expect(ok).toBe(false)
			expect(ev[1].t).toBe("refused")
		end
		expect(stateDigest(run)).toBe(frozen)
		expect(#run.log).toBe(0)
		local first = go(run, { t = "stop", at = 0.4 })
		expect(first[1].slot).toBe("move")
		expect(first[1].card).toBe((W.landAt(run, "move", 0.4)))
		expect(run.phase).toBe("spin")
		local ok = W.apply(run, { t = "stop", at = 0.3 }) -- the second tap cannot come before the first
		expect(ok).toBe(false)
		local second = go(run, { t = "stop", at = 0.5 })
		expect(second[1].slot).toBe("effect")
		expect(second[1].card).toBe((W.landAt(run, "effect", 0.5)))
		expect(run.phase).toBe("landed")
		expect(find(second, "rolled").move).toBe(first[1].card)
		expect(find(second, "rolled").card).toBe(second[1].card)
	end)

	it(
		"gives the team one redraw a round: a reel runs on from where it stopped, then the roll locks by itself",
		function()
			local run = W.new(W.DEFAULT_TEAM, 3)
			go(run, { t = "stop", at = 0.2 })
			go(run, { t = "stop", at = 0.3 })
			expect(run.phase).toBe("landed")
			local ok = W.apply(run, { t = "redraw", which = "bottom" })
			expect(ok).toBe(false)
			expect(run.redraws).toBe(1)
			local oldTgt, oldEffect = run.reels.move.tgt, run.reels.effect.card
			go(run, { t = "redraw", which = "move" })
			expect(run.phase).toBe("spin")
			expect(run.redraws).toBe(0)
			expect(run.reels.move.pos0).toBe(oldTgt) -- not a new random start
			expect(run.reels.effect.card).toBe(oldEffect) -- the other reel keeps its card
			expect((W.apply(run, { t = "redraw", which = "move" }))).toBe(false) -- not in a spin
			go(run, { t = "stop", at = 0.2 })
			expect(run.cur.unit).toBe(4) -- the next fighter has begun: nothing waited for a lock
			expect(run.phase).toBe("spin")
			go(run, { t = "stop", at = 0.2 })
			go(run, { t = "stop", at = 0.3 })
			expect(run.cur.unit).toBe(1) -- no redraw left: the roll locked by itself
			expect(run.redraws).toBe(0)
		end
	)

	it("lets the player lock without redrawing", function()
		local run = W.new(W.DEFAULT_TEAM, 3)
		go(run, { t = "stop", at = 0.2 })
		go(run, { t = "stop", at = 0.3 })
		local locked = go(run, { t = "lock" })
		expect(find(locked, "locked") ~= nil).toBeTruthy()
		expect(run.cur.unit).toBe(4)
		expect(run.redraws).toBe(1) -- still there for the next roll
	end)

	it("spends the whole bar on a special that no redraw can touch", function()
		local run = lab({ "attack" }, nil, { power = { 300 } })
		expect(run.phase).toBe("choose")
		expect((W.apply(run, { t = "stop", at = 0.3 }))).toBe(false)
		expect((W.apply(run, { t = "special", level = 4 }))).toBe(false)
		expect((W.apply(run, { t = "special", level = 0 }))).toBe(false)
		expect((W.apply(run, { t = "special", level = 1.5 }))).toBe(false)
		expect(run.me[1].pw).toBe(300)
		local ev = go(run, { t = "special", level = 2 })
		expect(run.me[1].pw).toBe(0) -- (a level 2 asked of a bar of 300: all of it goes, not 200)
		local plan = run.plans[1]
		expect(plan.move.id).toBe("tiger2")
		expect(plan.card.id).toBe("pw2")
		expect(find(ev, "special").spent).toBe(300)
		expect(run.redraws).toBe(1)
		expect(run.stats.specials).toBe(1)
		expect(run.phase).toBe("qte") -- one fighter: no order, the foe is the only target
		local weak = lab({ "utility" }, nil, { power = { 100 } })
		expect((W.apply(weak, { t = "special", level = 2 }))).toBe(false) -- above what the bar holds
		go(weak, { t = "special", level = 1 })
		expect(weak.me[1].pw).toBe(0)
		expect(weak.plans[1].move.id).toBe("owl1")
		local spin = lab({ "defense" }, nil, { power = { 250 } })
		go(spin, { t = "spin" })
		expect(spin.phase).toBe("spin")
		expect(spin.me[1].pw).toBe(250) -- spinning instead spends nothing
	end)

	it("spends the part of the bar under a whole level too, and says so in its events", function()
		for _, bar in { 100, 150, 250, 299.5, 300 } do
			local run = lab({ "attack" }, nil, { power = { bar } })
			local level = W.powerLevel(run.me[1])
			local ev = go(run, { t = "special", level = level }) -- (what the one SPECIAL button sends)
			expect(run.me[1].pw).toBe(0)
			expect(find(ev, "special").spent).toBe(bar)
			expect(find(ev, "special").level).toBe(level)
			local power = find(ev, "power")
			expect(power.amount).toBe(-bar)
			expect(power.total).toBe(0)
			expect(power.level).toBe(0)
			expect(run.plans[1].move.id).toBe(`tiger{level}`) -- (the strength is the level the bar held)
		end
		local lower = lab({ "attack" }, nil, { power = { 300 } })
		go(lower, { t = "special", level = 1 })
		expect(lower.me[1].pw).toBe(0) -- (a lower level asked of a full bar still empties it: only the button's level is sensible)
		expect(lower.plans[1].move.id).toBe("tiger1")
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- QTEs
---------------------------------------------------------------------------------------------------------------------

describe("WheelDuelRules QTEs", function()
	it("counts a plan's QTEs as min(9, max(inputs, base of the kind) + the card's value)", function()
		expect(W.qteCount("flurry", 1, 3)).toBe(6) -- a swipe with 3x in the Flurry
		expect(W.qteCount("strike", 1, 3)).toBe(4)
		expect(W.qteCount("strike", 3, 2)).toBe(5) -- Revive's three arrows, with 2x
		expect(W.qteCount("skill", 3, 2)).toBe(5)
		expect(W.qteCount("triple", 1, 4)).toBe(7) -- a level 3 special in the triple zone
		expect(W.qteCount("skill", 1, 4)).toBe(5)
		expect(W.qteCount("echo", 1, 0)).toBe(1)
		expect(W.qteCount("flurry", 9, 3)).toBe(9) -- the cap
		expect(W.qteCount("reverse", 1, 0)).toBe(2)
		-- through a run: the count the run asks for is the formula's
		local run = lab({ "attack" })
		playRound(run, { pins = { { top = "swipe", bot = "amp3" } } }, "qte")
		expect(run.qte.n).toBe(W.qteCount(run.qte.kind, 1, 3))
		local rev = lab({ "utility", "attack" })
		rev.me[2].down, rev.me[2].hp = true, 0
		playRound(rev, { pins = { { top = "revive", bot = "dbl" } } }, "qte")
		expect(rev.qte.n).toBe(W.qteCount(rev.qte.kind, 3, 2))
		expect(rev.qte.n >= 5).toBeTruthy()
	end)

	it("grades hits over n: Perfect at all, Great at two in three, Good at one in three, else Miss", function()
		expect(W.gradeOf(1, 1)).toBe("perfect")
		expect(W.gradeOf(0, 1)).toBe("miss")
		expect(W.gradeOf(2, 3)).toBe("great")
		expect(W.gradeOf(1, 3)).toBe("good")
		expect(W.gradeOf(0, 3)).toBe("miss")
		-- the fewest hits for Great and Good at each n (spec B 2.1)
		local great = { [3] = 2, [4] = 3, [5] = 4, [6] = 4, [7] = 5, [8] = 6, [9] = 6 }
		local good = { [2] = 1, [3] = 1, [4] = 2, [5] = 2, [6] = 2, [7] = 3, [8] = 3, [9] = 3 }
		for n, h in great do
			expect(W.gradeOf(h, n)).toBe("great")
			expect(W.gradeOf(h - 1, n) ~= "great").toBeTruthy()
		end
		for n, h in good do
			expect(W.gradeOf(h, n)).toBe("good")
			expect(W.gradeOf(h - 1, n)).toBe("miss")
		end
	end)

	it(
		"draws each class's kinds from a shuffled bag, none twice before all, and never the same across a refill",
		function()
			local run = lab({ "attack" }, nil, { foeHp = 1e9 })
			local kinds = {}
			for _ = 1, 9 do
				local ev = playRound(run, { pins = { { top = "swipe", bot = "skull" } }, hits = { "none" } }, "qte")
				table.insert(kinds, run.qte.kind)
				playRound(run, { hits = { "none" } })
				expect(ev ~= nil).toBeTruthy()
			end
			for bag = 0, 2 do
				local seen = {}
				for k = 1, 3 do
					seen[kinds[bag * 3 + k]] = true
				end
				expect(seen.strike and seen.charge and seen.flurry).toBeTruthy()
			end
			expect(kinds[4] ~= kinds[3]).toBeTruthy()
			expect(kinds[7] ~= kinds[6]).toBeTruthy()
			-- the Titan (a fourth fighter of class attack) draws from the same bag
			local team = lab({ "attack", "attack" }, nil, { foeHp = 1e9 })
			local drawn = {}
			for _ = 1, 3 do
				local pins = { { top = "swipe", bot = "skull" }, { top = "swipe", bot = "skull" } }
				playRound(team, { pins = pins, hits = { "none", "none" } }, "qte")
				table.insert(drawn, team.qte.kind)
				playRound(team, { hits = { "none", "none" } }, "qte")
				-- the first QTE of the round was just drawn; the second comes after it
				go(team, { t = "qte", hits = 0, n = team.qte.n })
				table.insert(drawn, team.qte.kind)
				playRound(team, { hits = { "none", "none" } })
				if #drawn >= 4 then
					break
				end
			end
			expect(#drawn >= 4).toBeTruthy()
			local firstBag = { drawn[1], drawn[2], drawn[3] }
			table.sort(firstBag)
			expect(table.concat(firstBag, ",")).toBe("charge,flurry,strike")
			local d = lab({ "defense" }, nil, { foeHp = 1e9 })
			local dk = {}
			for _ = 1, 4 do
				playRound(d, { pins = { { top = "shove", bot = "skull" } } }, "qte")
				table.insert(dk, d.qte.kind)
				playRound(d, { hits = { "none" } })
			end
			expect(dk[1] ~= dk[2] and dk[3] ~= dk[4] and dk[2] ~= dk[3]).toBeTruthy()
			local u = lab({ "utility" }, nil, { foeHp = 1e9 })
			local uk = {}
			for _ = 1, 4 do
				playRound(u, { pins = { { top = "peck", bot = "skull" } } }, "qte")
				uk[u.qte.kind] = true
				playRound(u, { hits = { "none" } })
			end
			expect(uk.skill and uk.triple and uk.reverse and uk.echo).toBeTruthy()
		end
	)

	it("sizes a QTE's window and speed from the move, the card and the ally before it", function()
		local function spec(top: string, bot: string): any
			local run = lab({ "attack" })
			playRound(run, { pins = { { top = top, bot = bot } } }, "qte")
			return run.qte
		end
		expect(near(spec("swipe", "skull").wm, 1.55)).toBeTruthy() -- a wide move
		expect(near(spec("claw", "skull").wm, 1)).toBeTruthy()
		expect(near(spec("claw", "steady").wm, 1.5)).toBeTruthy() -- Steady Hand
		expect(near(spec("bite", "skull").wm, 0.62)).toBeTruthy() -- a narrow move
		expect(near(spec("claw", "amp3").wm, 1)).toBeTruthy() -- a spread amp keeps the window
		expect(near(spec("open", "amp3").wm, 0.65)).toBeTruthy() -- a scale amp narrows it
		expect(near(spec("bite", "amp3").wm, 0.42)).toBeTruthy() -- ...but never under the floor
		expect(near(spec("bite", "clutch").wm, 0.62)).toBeTruthy() -- a Clutch is not narrowed
		expect(spec("bite", "clutch").clutch).toBe(true)
		expect(spec("swipe", "slow").sl).toBe(1.3) -- Slow Mo
		expect(spec("swipe", "skull").sl).toBe(1)
		-- Steady Pass widens the next ally's window by 1.25
		local run = lab({ "utility", "attack" })
		local pins = { { top = "peck", bot = "pass" }, { top = "claw", bot = "skull" } }
		playRound(run, { pins = pins }, "qte")
		go(run, { t = "qte", hits = run.qte.n, n = run.qte.n })
		expect(run.qte.unit).toBe(2)
		expect(near(run.qte.wm, 1.25)).toBeTruthy()
		expect(run.qte.pass).toBe(true)
	end)

	it("refuses a QTE result of the wrong size and leaves the run as it was", function()
		local run = lab({ "attack" })
		playRound(run, { pins = { { top = "swipe", bot = "skull" } } }, "qte")
		local frozen = stateDigest(run)
		local n = run.qte.n
		for _, bad in
			{
				{ hits = 0, n = n + 1 },
				{ hits = n + 1, n = n },
				{ hits = -1, n = n },
				{ hits = 0.5, n = n },
				{ hits = "x", n = n },
			} :: { any }
		do
			expect((W.apply(run, { t = "qte", hits = bad.hits, n = bad.n }))).toBe(false)
		end
		expect((W.apply(run, { t = "parry", hits = 0, n = n }))).toBe(false) -- not the parry's turn
		expect((W.apply(run, { t = "nope" }))).toBe(false)
		expect(stateDigest(run)).toBe(frozen)
		go(run, { t = "qte", hits = n, n = n })
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- Damage and the moves
---------------------------------------------------------------------------------------------------------------------

-- What a unit lost in a list of events (every dmg event on that side and unit).
local function lost(ev: { any }, side: string, unit: number): number
	local sum = 0
	for _, e in ev do
		if e.t == "dmg" and e.side == side and e.unit == unit then
			sum += e.amount
		end
	end
	return sum
end
-- The first hit a unit took (before any bleed of the foes' turn).
local function firstHit(ev: { any }, side: string, unit: number): number
	for _, e in ev do
		if e.t == "dmg" and e.side == side and e.unit == unit then
			return e.amount
		end
	end
	return 0
end
local function healed(ev: { any }, unit: number): number
	local sum = 0
	for _, e in ev do
		if e.t == "heal" and e.side == "me" and e.unit == unit then
			sum += e.amount
		end
	end
	return sum
end

-- One round of one fighter whose reels are pinned to `top` and `bot`, its QTE of kind `kind` landing `hits`.
-- `o.prep(run)` changes the run first; the rest of `o` goes to lab.
local function solo(top: string, bot: string, kind: string, hits: any, o: { [string]: any }?): (any, { any })
	local opt: { [string]: any } = o or {}
	local class = opt.class or "attack"
	local run = lab({ class }, nil, opt)
	run.bags[class] = { kind }
	if opt.prep then
		opt.prep(run)
	end
	local ev = playRound(run, { pins = { { top = top, bot = bot } }, hits = { hits }, parry = opt.parry or "all" })
	return run, ev
end
-- A team of `classes` with each one's move and card pinned (`plays[i] = { top, bot }`) and QTE kind (`kindOf[class]`).
local function squad(
	classes: { string },
	plays: { { string } },
	hits: { [number]: any }?,
	o: { [string]: any }?
): (any, { any })
	local opt: { [string]: any } = o or {}
	local run = lab(classes, nil, opt)
	run.bags.attack, run.bags.defense, run.bags.utility = { "strike" }, { "block" }, { "echo" }
	if opt.prep then
		opt.prep(run)
	end
	local pins = {}
	for i, p in plays do
		pins[i] = { top = p[1], bot = p[2] }
	end
	local ev = playRound(run, { pins = pins, hits = hits, parry = opt.parry or "all", targets = opt.targets })
	return run, ev
end

describe("WheelDuelRules damage", function()
	it("works v5's examples: a Perfect Swipe is 34 x 0.8 x 1.15 = 31", function()
		local _, ev = solo("swipe", "skull", "strike", "all")
		expect(lost(ev, "foe", 1)).toBe(31)
		local _, bite = solo("bite", "skull", "strike", "all")
		expect(lost(bite, "foe", 1)).toBe(98) -- 2.5 x 1.15 x 34
	end)

	it("pays by grade: Perfect 1.15, Great 0.95, Good 0.8, Miss 0.25", function()
		local want = { [3] = 26, [2] = 26, [1] = 22, [0] = 7 }
		for hits, dmg in want do
			local _, ev = solo("swipe", "skull", "flurry", hits)
			local g = find(ev, "grade")
			expect(g.n).toBe(3)
			expect(lost(ev, "foe", 1)).toBe(if hits == 3 then 31 else dmg)
		end
		local _, perfect = solo("swipe", "skull", "flurry", 3)
		expect(find(perfect, "grade").pay).toBe(1.15)
		local _, great = solo("swipe", "skull", "flurry", 2)
		expect(find(great, "grade").pay).toBe(0.95)
		local _, good = solo("swipe", "skull", "flurry", 1)
		expect(find(good, "grade").pay).toBe(0.8)
		local _, miss = solo("swipe", "skull", "flurry", 0)
		expect(find(miss, "grade").pay).toBe(0.25)
	end)

	it("caps a normal move at 5 x 34 = 170: a Perfect Bite with a full 3x, or a Bite with 2x", function()
		local _, amp = solo("bite", "amp3", "strike", "all")
		expect(find(amp, "grade").n).toBe(4)
		expect(find(amp, "grade").str).toBe(3)
		expect(lost(amp, "foe", 1)).toBe(170)
		local _, dbl = solo("bite", "dbl", "strike", "all") -- 2.5 x 1.15 x 2 = 5.75
		expect(lost(dbl, "foe", 1)).toBe(170)
		local _, half = solo("bite", "amp3", "strike", 2) -- Good, strength 1 + 2 x 2/4 = 2: 2.5 x 0.8 x 2 = 4
		expect(find(half, "grade").str).toBe(2)
		expect(lost(half, "foe", 1)).toBe(136)
	end)

	it("scales a scale amp by the hits landed, and lets only Bite, Shove and Peck use that strength", function()
		local _, peck = solo("peck", "amp3", "strike", 2, { class = "utility" }) -- 0.5 x 0.8 x 2 = 0.8
		expect(lost(peck, "foe", 1)).toBe(27)
		local _, shove = solo("shove", "amp3", "strike", "all", { class = "defense" }) -- 0.8 x 1.15 x 3 = 2.76
		expect(lost(shove, "foe", 1)).toBe(94)
		-- Close, Open and Taunt keep their own amp rules: a Close with a full 3x is not three times a Close
		local _, close = solo("close", "amp3", "strike", "all")
		expect(lost(close, "foe", 1)).toBe(39) -- 1 x 1.15 x 34, no strength
	end)

	it("adds the chain 0.1 for every earlier QTE that was not a Miss, in QTE order, and a Miss resets it", function()
		-- Great Swipe, Opener, chain 0.2 behind a Mend and a Brace: (1 + 0.2 + 0.5) x 0.8 x 0.95 = 1.292 -> 44
		local _, a = squad(
			{ "utility", "defense", "attack" },
			{ { "mend", "skull" }, { "brace", "skull" }, { "swipe", "opener" } },
			{ [3] = 2 }
		)
		expect(lost(a, "foe", 1)).toBe(44)
		local grades = findAll(a, "grade")
		expect(grades[1].chain).toBe(0)
		expect(near(grades[2].chain, 0.1)).toBeTruthy()
		expect(near(grades[3].chain, 0.2)).toBeTruthy()
		-- the same behind a Miss: the chain starts again
		local _, b = squad(
			{ "utility", "defense", "attack" },
			{ { "mend", "skull" }, { "brace", "skull" }, { "swipe", "opener" } },
			{ [1] = "none", [3] = 2 } :: { [number]: any }
		)
		expect(near(findAll(b, "grade")[3].chain, 0.1)).toBeTruthy()
		-- a 2x Swipe: 0.8 x 1.2 x 0.95 x 2 = 1.824 -> 62
		local _, c = squad(
			{ "utility", "defense", "attack" },
			{ { "mend", "skull" }, { "brace", "skull" }, { "swipe", "dbl" } },
			{ [3] = 2 }
		)
		expect(lost(c, "foe", 1)).toBe(62)
	end)

	it("keeps the +100% bonus cap: chain 0.3, a Perfect Pay and a mark make 1.05, which pays as 1.0", function()
		local _, ev = squad(
			{ "utility", "defense", "defense", "attack" },
			{ { "mark", "skull" }, { "brace", "skull" }, { "brace", "skull" }, { "swipe", "ppay" } }
		)
		expect(lost(ev, "foe", 1)).toBe(63) -- 0.8 x 2 x 1.15 x 34 = 62.56 (uncapped it would be 64)
		expect(near(findAll(ev, "grade")[4].chain, 0.3)).toBeTruthy()
	end)

	it(
		"adds each bonus card: Opener only while nobody has struck, Underdog below 40%, Hunter on a mark, Vulture on a bleed",
		function()
			-- Opener, nobody struck before: (1 + 0.5) x 0.8 x 1.15 = 1.38 -> 47
			local _, opener = solo("swipe", "opener", "strike", "all")
			expect(lost(opener, "foe", 1)).toBe(47)
			-- v5 quirk: an ally's Peck struck first (play order), so no Opener, though the chain still counts it
			local _, late = squad({ "utility", "attack" }, { { "peck", "skull" }, { "swipe", "opener" } })
			expect(firstHit(late, "foe", 1)).toBe(math.round(34 * 0.5 * 1.15)) -- the Peck
			expect(lost(late, "foe", 1) - firstHit(late, "foe", 1)).toBe(math.round(34 * 0.8 * 1.1 * 1.15)) -- 1.1: chain only
			-- Underdog is strict: 399 of 1000 gets +60%, 400 does not
			local function under(hp: number): number
				local _, ev = solo("swipe", "under", "strike", "all", {
					prep = function(run)
						run.me[1].hp = hp
					end,
				})
				return lost(ev, "foe", 1)
			end
			expect(under(399)).toBe(50) -- 0.8 x 1.6 x 1.15
			expect(under(400)).toBe(31)
			local function prepFoe(key: string, value: any): (any) -> ()
				return function(run)
					run.foe[1].st[key] = value
				end
			end
			local _, hunter =
				solo("swipe", "hunter", "strike", "all", { prep = prepFoe("mark", { turns = 2, bonus = 0.25 }) })
			expect(lost(hunter, "foe", 1)).toBe(52) -- (1 + 0.4 + 0.25) x 0.8 x 1.15
			local _, plain =
				solo("swipe", "skull", "strike", "all", { prep = prepFoe("mark", { turns = 2, bonus = 0.25 }) })
			expect(lost(plain, "foe", 1)).toBe(39)
			local _, vulture =
				solo("swipe", "vulture", "strike", "all", { prep = prepFoe("bleed", { tick = 2, turns = 2 }) })
			expect(firstHit(vulture, "foe", 1)).toBe(44) -- 1.4 x 0.8 x 1.15
			local _, noBleed = solo("swipe", "vulture", "strike", "all")
			expect(lost(noBleed, "foe", 1)).toBe(31)
		end
	)

	it("gives Cheer +25% to the next ally's QTE and Safety Net turns a Miss into a Good", function()
		local _, cheer = squad({ "utility", "attack" }, { { "mend", "cheer" }, { "swipe", "skull" } })
		-- chain 0.1 + cheer 0.25 = 0.35: 0.8 x 1.35 x 1.15 = 1.242 -> 42
		expect(lost(cheer, "foe", 1)).toBe(42)
		expect(findAll(cheer, "qteStart")[2].spec.cheer).toBe(true)
		local _, net = solo("swipe", "net", "flurry", 0)
		local g = find(net, "grade")
		expect(g.n).toBe(4)
		expect(g.grade).toBe("good")
		expect(g.net).toBe(true)
		expect(lost(net, "foe", 1)).toBe(22)
		-- without the net a Miss stays a Miss
		local _, bare = solo("swipe", "skull", "flurry", 0)
		expect(find(bare, "grade").grade).toBe("miss")
	end)

	it("spreads a Swipe over extra foes by the hits landed, weakest first, even on a Miss", function()
		local foes = { { id = "a", hp = 300 }, { id = "b", hp = 100 }, { id = "c", hp = 200 } }
		-- 6 QTEs, 2 landed: ceil(3 x 2/6 - 0.001) = 1 extra, the weakest (b): 0.8 x 0.8 (Good) x 34 = 21.76 -> 22
		local _, two = solo("swipe", "amp3", "flurry", 2, { foes = foes })
		expect(find(two, "grade").n).toBe(6)
		expect(find(two, "grade").spreadN).toBe(1)
		expect(lost(two, "foe", 1)).toBe(22)
		expect(lost(two, "foe", 2)).toBe(22)
		expect(lost(two, "foe", 3)).toBe(0)
		-- all landed: all three foes
		local _, all = solo("swipe", "amp3", "flurry", 6, { foes = foes })
		expect(find(all, "grade").spreadN).toBe(3)
		expect(lost(all, "foe", 3) > 0).toBeTruthy()
		-- v5 quirk: 1 of 6 is a Miss, and still takes a second foe (ceil(0.5 - 0.001) = 1)
		local _, miss = solo("swipe", "amp3", "flurry", 1, { foes = foes })
		expect(find(miss, "grade").grade).toBe("miss")
		expect(find(miss, "grade").spreadN).toBe(1)
		expect(lost(miss, "foe", 2) > 0).toBeTruthy()
		local _, none = solo("swipe", "amp3", "flurry", 0, { foes = foes })
		expect(find(none, "grade").spreadN).toBe(0)
		expect(lost(none, "foe", 2)).toBe(0)
	end)

	it("retargets a move whose foe has fallen to the weakest standing one", function()
		local foes = { { id = "a", hp = 20 }, { id = "b", hp = 500 }, { id = "c", hp = 300 } }
		local run = lab({ "attack", "attack" }, nil, { foes = foes })
		run.bags.attack = { "strike", "strike", "strike", "strike" }
		-- both fighters aim at foe 1; the first fells it, the second is turned to the weakest left (foe 3)
		local ev = playRound(run, {
			pins = { { top = "bite", bot = "skull" }, { top = "swipe", bot = "skull" } },
			targets = { [1] = 1, [2] = 1 },
		})
		local r = find(ev, "retarget")
		expect(r.from).toBe(1)
		expect(r.to).toBe(3)
		expect(lost(ev, "foe", 3) > 0).toBeTruthy()
		expect(lost(ev, "foe", 2)).toBe(0)
	end)

	it("gives Ambush +50% x strength on a foe at full health, but the +100% cap eats anything past 2", function()
		local _, plain = solo("open", "skull", "strike", "all") -- (1 + 0.5) x 1.15 = 1.725 -> 59
		expect(lost(plain, "foe", 1)).toBe(59)
		local _, hurtFoe = solo("open", "skull", "strike", "all", {
			prep = function(run)
				run.foe[1].hp = 999
			end,
		})
		expect(lost(hurtFoe, "foe", 1)).toBe(39)
		local _, amp = solo("open", "amp3", "strike", "all") -- extra 1.5, capped at 1: 2 x 1.15 = 2.3 -> 78
		expect(lost(amp, "foe", 1)).toBe(78)
		local _, two = solo("open", "half", "strike", "all") -- extra 1.0: the same 78
		expect(lost(two, "foe", 1)).toBe(78)
	end)

	it(
		"kills a foe under 40% with a Perfect or Great amp Close, not a boss, and gives a Close +50% on any foe that low",
		function()
			local function low(boss: boolean): (any) -> ()
				return function(run)
					run.foe[1].hp, run.foe[1].boss = 100, boss
				end
			end
			local foes = { { id = "x", hp = 300 }, { id = "y", hp = 300 } }
			local _, kill = solo("close", "amp3", "strike", "all", { foes = foes, prep = low(false) })
			expect(find(kill, "text", { text = "EXECUTED" }) ~= nil).toBeTruthy()
			expect(lost(kill, "foe", 1)).toBe(100)
			local _, boss = solo("close", "amp3", "strike", "all", { foes = foes, prep = low(true) })
			expect(find(boss, "text", { text = "BOSS RESISTS" }) ~= nil).toBeTruthy()
			expect(lost(boss, "foe", 1)).toBe(59) -- (1 + 0.5) x 1.15 x 34
			-- a Good grade does not execute: 4 QTEs, 2 landed
			local _, good = solo("close", "amp3", "strike", 2, { foes = foes, prep = low(false) })
			expect(find(good, "text", { text = "EXECUTED" })).toBeNil()
			expect(lost(good, "foe", 1)).toBe(math.round(34 * 1.5 * 0.8))
			-- no amp: the +50% only
			local _, bare = solo("close", "skull", "strike", "all", { foes = foes, prep = low(false) })
			expect(lost(bare, "foe", 1)).toBe(59)
			-- 120 of 300 is exactly 40%: not low
			local _, edge = solo("close", "amp3", "strike", "all", {
				foes = foes,
				prep = function(run)
					run.foe[1].hp = 120
				end,
			})
			expect(find(edge, "text", { text = "EXECUTED" })).toBeNil()
		end
	)

	it("fizzles a Clutch below Perfect to 0 damage but still plays the move's other half", function()
		-- Clutch: 4 QTEs (strike 1 + 2... qadd 2 -> 3); Great is not Perfect
		local _, ok = solo("bite", "clutch", "strike", "all")
		expect(find(ok, "grade").ok).toBe(true)
		expect(find(ok, "grade").str).toBe(3)
		expect(lost(ok, "foe", 1)).toBe(170)
		local _, fizzled = solo("bite", "clutch", "strike", 2)
		expect(find(fizzled, "grade").ok).toBe(false)
		expect(lost(fizzled, "foe", 1)).toBe(0)
		-- v5 quirk: a Clutch Claw that fizzles to 0 still bleeds, at the 2 minimum
		local run, claw = solo("claw", "clutch", "strike", 2)
		expect(firstHit(claw, "foe", 1)).toBe(0)
		expect(run.foe[1].st.bleed ~= nil).toBeTruthy()
		expect(run.foe[1].st.bleed.tick).toBe(2)
		-- v5 quirk: a fizzled Clutch Mend still heals 1
		local _, mend = solo("mend", "clutch", "echo", 2, {
			class = "utility",
			hp = 100,
			prep = function(r)
				r.me[1].hp = 50
			end,
		})
		expect(healed(mend, 1)).toBe(1)
		-- a Clutch spread hits 3 more on a Perfect, whatever its card says
		local foes = { { id = "a", hp = 300 }, { id = "b", hp = 300 }, { id = "c", hp = 300 } }
		local _, spread = solo("swipe", "clutch", "strike", "all", { foes = foes })
		expect(find(spread, "grade").spreadN).toBe(3)
		expect(firstHit(spread, "foe", 2) > 0 and firstHit(spread, "foe", 3) > 0).toBeTruthy()
	end)

	it("makes Claw bleed for 30% of its hit (at least 2) for two rounds, none on a Miss", function()
		local run, ev = solo("claw", "skull", "strike", "all")
		expect(firstHit(ev, "foe", 1)).toBe(27) -- 0.7 x 1.15 x 34 = 27.37
		local b = run.foe[1].st.bleed
		expect(b.tick).toBe(8) -- 27.37 x 0.3 = 8.2
		expect(b.turns).toBe(1) -- one tick came at the end of the round
		expect(run.foe[1].hp).toBe(1000 - 27 - 8)
		expect(find(ev, "status", { key = "bleed", op = "set" }) ~= nil).toBeTruthy()
		-- the second round: nothing new; the bleed ticks once more and ends
		local ev2 = playRound(run, { pins = { { top = "mark", bot = "skull" } } })
		expect(run.foe[1].st.bleed).toBeNil()
		expect(run.foe[1].hp).toBe(1000 - 27 - 8 - 8 - 0)
		expect(find(ev2, "status", { key = "bleed", op = "end" }) ~= nil).toBeTruthy()
		local mrun, miss = solo("claw", "skull", "flurry", 0)
		expect(mrun.foe[1].st.bleed).toBeNil()
		expect(firstHit(miss, "foe", 1)).toBe(math.round(34 * 0.7 * 0.25))
		-- a small hit still bleeds 2
		local _, _ = solo("claw", "skull", "flurry", 1)
		local srun = solo("claw", "skull", "flurry", 1)
		expect(srun.foe[1].st.bleed.tick).toBe(math.max(2, math.round(34 * 0.7 * 0.8 * 0.3)))
	end)
end)

describe("WheelDuelRules moves of the support classes", function()
	it("heals with Mend by 20% of max health x pay x (1 + the bonuses), at least 1", function()
		local prep = function(run: any)
			run.me[1].hp = 10
		end
		local _, ev = solo("mend", "skull", "echo", "all", { class = "utility", hp = 100, prep = prep })
		expect(healed(ev, 1)).toBe(23) -- 100 x 0.2 x 1.15
		local _, miss = solo("mend", "skull", "echo", "none", { class = "utility", hp = 100, prep = prep })
		expect(healed(miss, 1)).toBe(5) -- pay 0.25
		-- the chain lifts a heal like a hit: 0.2 x 1.15 x 1.1 x 100 = 25.3
		local run = lab({ "utility", "utility" }, nil, { hp = 100 })
		run.me[2].hp = 10
		run.bags.utility = { "echo", "echo" }
		local ev2 = playRound(
			run,
			{ pins = { { top = "mark", bot = "skull" }, { top = "mend", bot = "skull" } }, targets = { [2] = 2 } }
		)
		expect(healed(ev2, 2)).toBe(25)
		-- it never goes over max health
		local _, full = solo("mend", "skull", "echo", "all", { class = "utility", hp = 100 })
		expect(healed(full, 1)).toBe(0)
	end)

	it("marks a foe for 25% x strength x the card's multiplier, two rounds, and a Miss fails", function()
		local run, ev = solo("mark", "skull", "echo", "all", { class = "utility" })
		expect(find(ev, "status", { key = "mark", op = "set" }).value.bonus).toBe(0.25)
		expect(run.foe[1].st.mark.turns).toBe(1) -- one round has passed
		local ev2 = playRound(run, { pins = { { top = "skull", bot = "skull" } } })
		expect(run.foe[1].st.mark).toBeNil()
		expect(find(ev2, "status", { key = "mark", op = "end" }) ~= nil).toBeTruthy()
		local _, dbl = solo("mark", "dbl", "echo", "all", { class = "utility" })
		expect(find(dbl, "status", { key = "mark" }).value.bonus).toBe(0.5)
		local _, amp = solo("mark", "amp3", "echo", "all", { class = "utility" })
		expect(find(amp, "status", { key = "mark" }).value.bonus).toBe(0.75)
		local mrun, miss = solo("mark", "skull", "echo", "none", { class = "utility" })
		expect(find(miss, "text", { text = "FAILED" }) ~= nil).toBeTruthy()
		expect(mrun.foe[1].st.mark).toBeNil()
		-- a marked foe takes 25% more from the next ally: (1 + 0.1 chain + 0.25) x 0.8 x 1.15 -> 42
		local _, team = squad({ "utility", "attack" }, { { "mark", "skull" }, { "swipe", "skull" } })
		expect(lost(team, "foe", 1)).toBe(42)
	end)

	it("saps a foe by 25% x the card's multiplier (at most 60%) and the amp spreads it", function()
		local run = solo("sap", "skull", "echo", "all", { class = "utility" })
		expect(run.foe[1].st.sap.pct).toBe(0.25)
		expect(run.foe[1].st.sap.turns).toBe(1)
		local drun = solo("sap", "dbl", "echo", "all", { class = "utility" })
		expect(drun.foe[1].st.sap.pct).toBe(0.5)
		local foes = { { id = "a", hp = 300 }, { id = "b", hp = 100 }, { id = "c", hp = 200 } }
		local srun = solo("sap", "amp3", "echo", "all", { class = "utility", foes = foes })
		expect(srun.foe[1].st.sap ~= nil and srun.foe[2].st.sap ~= nil and srun.foe[3].st.sap ~= nil).toBeTruthy()
		local mrun, miss = solo("sap", "skull", "echo", "none", { class = "utility" })
		expect(mrun.foe[1].st.sap).toBeNil()
		expect(find(miss, "text", { text = "FAILED" }) ~= nil).toBeTruthy()
	end)

	it(
		"revives a fallen ally at 20% of max x pay, or heals a standing one by 15%, and the revived acts next round",
		function()
			local function down(run: any)
				-- as if it fell last round: it is out of this round's roll order
				run.me[2].down, run.me[2].hp = true, 0
				table.remove(run.rollOrder, table.find(run.rollOrder, 2) :: number)
			end
			local run, ev = squad({ "utility", "attack" }, { { "revive", "skull" } }, nil, { hp = 100, prep = down })
			expect(find(ev, "revive").unit).toBe(2)
			expect(find(ev, "revive").hp).toBe(23) -- 100 x 0.2 x 1.15
			expect(run.me[2].down).toBe(false)
			expect(findAll(ev, "grade")[1].n).toBe(3) -- Revive's three arrows
			expect(find(ev, "locked", { unit = 2 })).toBeNil() -- it had no roll this round
			expect(table.find(run.rollOrder, 2) ~= nil).toBeTruthy() -- but rolls next round
			local _, live = squad({ "utility", "attack" }, { { "revive", "skull" } }, nil, {
				hp = 100,
				targets = { [1] = 2 },
				prep = function(r)
					r.me[2].hp = 10
				end,
			})
			expect(healed(live, 2)).toBe(17) -- 100 x 0.15 x 1.15
			-- a fallen ally the player does not pick: the only fallen one is the target, no question asked
			expect(find(ev, "aimOffer")).toBeNil()
		end
	)

	it("braces for 30% (60% at most), taunts for 1 to 3 rounds, rams at 1.4 and covers with a shield", function()
		local brace = solo("brace", "skull", "block", "all", { class = "defense" })
		-- the round has ended: a brace lasts to the end of the round that made it
		expect(brace.me[1].st.brace).toBeNil()
		local _, bev = solo("brace", "skull", "block", "all", { class = "defense" })
		expect(find(bev, "status", { key = "brace" }).value).toBe(0.3)
		local _, bdbl = solo("brace", "dbl", "block", "all", { class = "defense" })
		expect(find(bdbl, "status", { key = "brace" }).value).toBe(0.6)
		-- and it cuts the Legion's hit: 14 x 0.7 = 9.8 -> 10, with no parry
		local _, cut = solo("brace", "skull", "block", "all", { class = "defense", parry = "none" })
		expect(lost(cut, "me", 1)).toBe(10)
		-- Taunt: 1 round plain, up to 1 + 2 with an amp by the share landed, 3 on a Perfect Clutch
		local _, t1 = solo("taunt", "skull", "block", "all", { class = "defense" })
		expect(find(t1, "status", { key = "taunt" }).value).toBe(1)
		local _, t3 = solo("taunt", "amp3", "block", "all", { class = "defense" })
		expect(find(t3, "status", { key = "taunt" }).value).toBe(3)
		local _, t2 = solo("taunt", "amp3", "block", 2, { class = "defense" }) -- 2 of 4: 1 + round(2 x 0.5)
		expect(find(t2, "status", { key = "taunt" }).value).toBe(2)
		local _, tc = solo("taunt", "clutch", "block", "all", { class = "defense" })
		expect(find(tc, "status", { key = "taunt" }).value).toBe(3)
		local _, tm = solo("taunt", "skull", "block", "none", { class = "defense" })
		expect(find(tm, "status", { key = "taunt" })).toBeNil()
		expect(find(tm, "text", { text = "FAILED" }) ~= nil).toBeTruthy()
		-- Ram makes the parry easier to land by 1.4, and again by 1.4 for a defender
		local _, ram = solo("ram", "skull", "block", "all", { class = "defense" })
		local parry = findAll(ram, "qteStart")
		expect(near(parry[#parry].spec.wm, 1.96)).toBeTruthy()
		local _, noRam = solo("skull", "skull", "block", "all", { class = "defense" })
		local plain = findAll(noRam, "qteStart")
		expect(near(plain[#plain].spec.wm, 1.4)).toBeTruthy()
		local _, attacker = solo("skull", "skull", "strike", "all", { class = "attack" })
		local an = findAll(attacker, "qteStart")
		expect(near(an[#an].spec.wm, 1)).toBeTruthy()
	end)

	it(
		"covers an ally with a shield of the caster's max health x 20% x pay, and a Miss without an amp still shields",
		function()
			local taunt = function(r: any)
				r.me[2].st.taunt = 1
			end
			local _, ev = squad(
				{ "defense", "attack" },
				{ { "cover", "skull" }, { "skull", "skull" } },
				nil,
				{ targets = { [1] = 2 }, parry = "none", prep = taunt }
			)
			expect(find(ev, "status", { key = "shield", unit = 2 }).value).toBe(230) -- 1000 x 0.2 x 1.15
			-- the Legion's hit goes into the shield first: 14 against 230, hp untouched
			local hit = find(ev, "dmg", { side = "me", unit = 2 })
			expect(hit.blocked).toBe(14)
			expect(hit.amount).toBe(0)
			-- v5 quirk: the Miss says FAILED and still shields (pay 0.25 -> 50)
			local _, miss = squad(
				{ "defense", "attack" },
				{ { "cover", "skull" }, { "skull", "skull" } },
				{ [1] = "none" },
				{ targets = { [1] = 2 } }
			)
			expect(find(miss, "text", { text = "FAILED" }) ~= nil).toBeTruthy()
			expect(find(miss, "status", { key = "shield", unit = 2 }).value).toBe(50)
			-- with 3x of an amp the shield grows by the hits landed
			local _, amp = squad(
				{ "defense", "attack" },
				{ { "cover", "amp3" }, { "skull", "skull" } },
				nil,
				{ targets = { [1] = 2 } }
			)
			expect(find(amp, "status", { key = "shield", unit = 2 }).value).toBe(690) -- 1000 x 0.2 x 1.15 x 3
		end
	)
end)

---------------------------------------------------------------------------------------------------------------------
-- The Legion's turn
---------------------------------------------------------------------------------------------------------------------

-- One round of a lone fighter that plays a Skull against a foe whose reels are pinned to `move` and `card`.
local function foeTurn(move: string, card: string, parry: any, o: { [string]: any }?): (any, { any })
	local opt: { [string]: any } = o or {}
	local classes = opt.classes or { "attack" }
	local run = lab(classes, { top = { move }, bot = { card } }, opt)
	if opt.prep then
		opt.prep(run)
	end
	local pins = {}
	for i = 1, #classes do
		pins[i] = { top = "skull", bot = "skull" }
	end
	local ev = playRound(run, { pins = pins, parry = parry })
	return run, ev
end

describe("WheelDuelRules the Legion's strike", function()
	it("takes v5's examples: a Claw on the second fight, Great parry, 14 x 1.25 x 0.45 = 8; a capped Bite", function()
		local _, a = foeTurn("eclaw", "under", 2, { index = 1 }) -- n = 3, 2 landed: Great
		expect(findAll(a, "parryResult")[1].grade).toBe("great")
		expect(lost(a, "me", 1)).toBe(8)
		local _, b = foeTurn("ebite", "amp3", 0, { index = 2 }) -- 1.6 x 3 = 4.8, capped at 3.5: 14 x 3.5 x 1.5
		expect(find(b, "qteStart", {}) ~= nil).toBeTruthy()
		expect(lost(b, "me", 1)).toBe(74)
		local _, c = foeTurn("ebite", "amp3", 4, { index = 2 })
		expect(lost(c, "me", 1)).toBe(11)
	end)

	it("scales a foe's hit by the fight: x1, x1.25, x1.5, and by the foeDmg option", function()
		local want = { [0] = 14, [1] = 18, [2] = 21 }
		for index, dmg in want do
			local _, ev = foeTurn("eclaw", "skull", 0, { index = index })
			expect(lost(ev, "me", 1)).toBe(dmg)
		end
		local _, twice = foeTurn("eclaw", "skull", 0, { index = 0, foeDmg = 2 })
		expect(lost(twice, "me", 1)).toBe(28)
		local _, half = foeTurn("eclaw", "skull", 0, { index = 0, foeDmg = 0.5 })
		expect(lost(half, "me", 1)).toBe(7)
		local run = lab({ "attack" }, nil, { foeHpMult = 0.5, foeHp = 300 })
		expect(run.foe[1].hp).toBe(150)
		local tiny = lab({ "attack" }, nil, { foeHpMult = 0.001, foeHp = 300 })
		expect(tiny.foe[1].hp).toBe(1) -- never 0
		-- without an index, the fight's place in the run sets it
		local solo2 = W.new({ { id = "a", class = "attack", hp = 1000 } }, 1, {
			fights = {
				{ name = "A", foes = { { id = "x", hp = 1 } }, top = { "skull" }, bot = { "skull" } },
				{ name = "B", foes = { { id = "y", hp = 100 } }, top = { "skull" }, bot = { "skull" } },
			},
		})
		expect(solo2.foeMult).toBe(1)
	end)

	it("lets a Fizzle halve the hit, a Skull card change nothing, and a double card double it", function()
		local _, fiz = foeTurn("eclaw", "fizzle", 0)
		expect(lost(fiz, "me", 1)).toBe(7)
		local _, skull = foeTurn("eclaw", "skull", 0)
		expect(lost(skull, "me", 1)).toBe(14) -- v5 quirk: the Skull card is a plain x1, a foe's too
		local _, dbl = foeTurn("eclaw", "dbl", 0)
		expect(lost(dbl, "me", 1)).toBe(28)
		local _, cap = foeTurn("ebite", "dbl", 0) -- 1.6 x 2 = 3.2, under the cap: 14 x 3.2 = 44.8
		expect(lost(cap, "me", 1)).toBe(45)
	end)

	it("cuts a hit by the parry: Perfect 85%, Great 55%, Good 30%, Miss none", function()
		-- Bite + 3x: 4 rings; 49 before the cut
		local want = { [4] = 7, [3] = 22, [2] = 34, [1] = 49, [0] = 49 }
		for hits, dmg in want do
			local _, ev = foeTurn("ebite", "amp3", hits)
			expect(lost(ev, "me", 1)).toBe(dmg)
		end
		local _, e = foeTurn("ebite", "amp3", 3)
		local r = find(e, "parryResult")
		expect(r.grade).toBe("great")
		expect(r.red).toBe(0.55)
		expect(near(find(e, "qteStart").spec.wm, 0.7)).toBeTruthy() -- a scale amp narrows the parry
		expect(find(e, "qteStart").spec.n).toBe(4)
	end)

	it("multiplies sap, the parry and a brace in that order, and a shield soaks first", function()
		local _, ev = foeTurn("eclaw", "under", 2, {
			prep = function(run)
				run.foe[1].st.sap = { turns = 2, pct = 0.25 }
				run.me[1].st.brace = 0.3
			end,
		})
		expect(lost(ev, "me", 1)).toBe(3) -- 14 x 0.75 x 0.45 x 0.7 = 3.3
		local run, sh = foeTurn("eclaw", "skull", 0, {
			prep = function(r)
				r.me[1].st.shield = 10
			end,
		})
		local hit = find(sh, "dmg", { side = "me" })
		expect(hit.blocked).toBe(10)
		expect(hit.amount).toBe(4)
		expect(run.me[1].hp).toBe(996)
		expect(run.me[1].st.shield).toBeNil() -- and it is gone with the round
	end)

	it("hits every standing animal with a spread, the primary being the taunter, and one only otherwise", function()
		local run, ev = foeTurn("eclaw", "half", 0, { classes = { "attack", "defense", "utility" } })
		local roll = find(ev, "foeRoll")
		expect(#roll.targets).toBe(3)
		-- 0.8 x 14 = 11.2 -> 11 each
		for i = 1, 3 do
			expect(lost(ev, "me", i)).toBe(11)
		end
		expect(run.me[1].hp).toBe(989)
		local _, one = foeTurn("eclaw", "skull", 0, { classes = { "attack", "defense", "utility" } })
		expect(#find(one, "foeRoll").targets).toBe(1)
		-- v5 quirk: the LAST animal that taunts is the primary, not the one with the longest taunt
		local _, taunt = foeTurn("eclaw", "half", 0, {
			classes = { "attack", "defense", "utility" },
			prep = function(r)
				r.me[1].st.taunt, r.me[2].st.taunt = 3, 1
			end,
		})
		expect(find(taunt, "foeRoll").primary).toBe(2)
		local _, single = foeTurn("eclaw", "skull", 0, {
			classes = { "attack", "defense", "utility" },
			prep = function(r)
				r.me[3].st.taunt = 1
			end,
		})
		expect(find(single, "foeRoll").primary).toBe(3)
		expect(lost(single, "me", 3) > 0).toBeTruthy()
		-- a fallen animal is never hit
		local _, fallen = foeTurn("eclaw", "half", 0, {
			classes = { "attack", "defense", "utility" },
			prep = function(r)
				r.me[2].down, r.me[2].hp = true, 0
			end,
		})
		expect(#find(fallen, "foeRoll").targets).toBe(2)
		expect(lost(fallen, "me", 2)).toBe(0)
	end)

	it("makes Gore bleed 3 for 2 rounds whatever the parry, the brace and the sap, replacing an old bleed", function()
		local run, ev = foeTurn("egore", "skull", 4, {
			prep = function(r)
				r.me[1].st.bleed = { tick = 9, turns = 1 }
			end,
		})
		-- 14 x 0.7 = 9.8, the parry (Perfect, n = 1) leaves 1.47 -> 1
		expect(firstHit(ev, "me", 1)).toBe(1)
		expect(find(ev, "status", { key = "bleed", side = "me", op = "set" }).value.tick).toBe(3)
		-- the next round began and the bleed ticked once
		expect(run.me[1].st.bleed.turns).toBe(1)
		expect(run.me[1].hp).toBe(1000 - 1 - 3) -- the old bleed of 9 was replaced before it ticked
		local late, _ = foeTurn("egore", "skull", 1, {
			index = 2,
			prep = function(r)
				r.foe[1].st.sap = { turns = 2, pct = 0.6 }
				r.me[1].st.brace = 0.6
			end,
		})
		expect(late.me[1].st.bleed.tick).toBe(3) -- not scaled by the fight, the sap or the brace
		expect(late.me[1].st.bleed.turns).toBe(1)
	end)

	it("skips a Skull move and a stunned foe, and strikes in place order with a draw each", function()
		local run, sk = foeTurn("skull", "skull", 0)
		expect(find(sk, "foeRoll").skip).toBe(true)
		expect(lost(sk, "me", 1)).toBe(0)
		expect(run.round).toBe(2) -- the round ended on its own: no parry was asked
		local srun, stun = foeTurn("eclaw", "skull", 0, {
			prep = function(r)
				r.foe[1].st.stun = 1
			end,
		})
		expect(find(stun, "foeStun").foe).toBe(1)
		expect(find(stun, "foeRoll")).toBeNil()
		expect(srun.foe[1].st.stun).toBeNil()
		local foes = { { id = "a", hp = 1000 }, { id = "b", hp = 1000 }, { id = "c", hp = 1000 } }
		local _, three = foeTurn("eclaw", "skull", 0, { foes = foes, hp = 1000 })
		local rolls = findAll(three, "foeRoll")
		expect(#rolls).toBe(3)
		expect(rolls[1].foe).toBe(1)
		expect(rolls[2].foe).toBe(2)
		expect(rolls[3].foe).toBe(3)
		local _, lone = foeTurn("eclaw", "skull", 0, {
			foes = foes,
			prep = function(r)
				r.foe[2].down, r.foe[2].hp = true, 0
			end,
		})
		expect(#findAll(lone, "foeRoll")).toBe(2)
	end)

	it(
		"knocks an animal down at 0 health, clears its statuses and power, and ends the run when the last falls",
		function()
			local run, ev = foeTurn("eclaw", "skull", 0, {
				classes = { "attack", "defense" },
				hps = { 10, 1000 },
				prep = function(r)
					r.me[1].pw = 150
					r.me[1].st.brace = 0.1
					r.me[1].st.taunt = 1 -- so it is the one hit
				end,
			})
			local hit = find(ev, "dmg", { side = "me" })
			expect(hit.unit).toBe(1)
			expect(hit.ko).toBe(true)
			expect(run.me[1].down).toBe(true)
			expect(run.me[1].pw).toBe(0)
			expect((next(run.me[1].st))).toBeNil()
			expect(run.round).toBe(2) -- the fight goes on with one animal left
			local last, fin = foeTurn("eclaw", "skull", 0, { hp = 5 })
			expect(last.phase).toBe("over")
			expect(last.result).toBe("lost")
			expect(find(fin, "runEnd").result).toBe("lost")
			expect(find(fin, "fightEnd").result).toBe("lost")
			expect((W.apply(last, { t = "spin" }))).toBe(false)
		end
	)
end)

---------------------------------------------------------------------------------------------------------------------
-- The power bar and the specials
---------------------------------------------------------------------------------------------------------------------

describe("WheelDuelRules power bar", function()
	it("charges 9 per QTE landed, plus 22 for a Perfect and 9 for a Great", function()
		local run = solo("swipe", "skull", "strike", "all", { parry = "none" })
		expect(run.me[1].pw).toBe(31)
		local great = solo("swipe", "skull", "flurry", 2, { parry = "none" })
		expect(great.me[1].pw).toBe(27) -- 2 x 9 + 9
		local good = solo("swipe", "skull", "flurry", 1, { parry = "none" })
		expect(good.me[1].pw).toBe(9)
		local miss = solo("swipe", "skull", "flurry", 0, { parry = "none" })
		expect(miss.me[1].pw).toBe(0)
		local _, ev = solo("swipe", "skull", "strike", "all", { parry = "none" })
		local gains = findAll(ev, "power")
		expect(gains[1].amount).toBe(9)
		expect(gains[1].why).toBe("hit")
		expect(gains[2].amount).toBe(22)
		expect(gains[2].why).toBe("bonus")
	end)

	it(
		"charges the animal that was struck at 4 per ring parried, plus 10 for a Perfect parry and 4 for a Great",
		function()
			local want = { [3] = 22, [2] = 12, [1] = 4, [0] = 0 }
			for hits, pw in want do
				local run = foeTurn("eclaw", "under", hits)
				expect(run.me[1].pw).toBe(pw)
			end
			-- the primary gets it, not the others the strike covered
			local run = foeTurn("eclaw", "half", 3, {
				classes = { "attack", "defense" },
				prep = function(r)
					r.me[2].st.taunt = 1
				end,
			})
			expect(run.me[1].pw).toBe(0)
			expect(run.me[2].pw).toBe(22)
		end
	)

	it("stops at 300 and counts a level per 100", function()
		local run = solo("swipe", "skull", "strike", "all", {
			parry = "none",
			prep = function(r)
				r.me[1].pw = 290
			end,
		})
		expect(run.me[1].pw).toBe(300)
		local up = {}
		for _, pw in { 0, 99, 100, 199, 200, 299, 300 } do
			table.insert(up, W.powerLevel({ pw = pw }))
		end
		expect(table.concat(up, ",")).toBe("0,0,1,1,2,2,3")
	end)

	it("spends no charge to gain none: a special's own QTE adds nothing", function()
		local run = lab({ "attack" }, nil, { power = { 100 } })
		run.bags.attack = { "strike" }
		local ev = playRound(run, { special = { [1] = 1 }, parry = "none" })
		for _, e in ev do
			if e.t == "power" then
				expect(e.why == "spent" or e.why == "parry").toBeTruthy()
			end
		end
		expect(run.me[1].pw).toBe(0)
	end)

	it("spends the levels at once, even if the fight ends before the special plays", function()
		local run = lab({ "utility", "attack" }, nil, { power = { 0, 100 }, foeHp = 5 })
		run.bags.utility = { "echo" }
		local ev = playRound(run, { pins = { { top = "peck", bot = "skull" } }, special = { [2] = 1 } })
		expect(run.phase).toBe("over") -- the Peck felled the only foe
		expect(run.me[2].pw).toBe(0)
		expect(find(ev, "special") ~= nil).toBeTruthy()
		expect(run.stats.specials).toBe(1)
	end)

	it("starts every fight with the bar the fighter began the run with (the owner's change: v5 kept it)", function()
		local fights = {
			{ name = "A", foes = { { id = "x", hp = 1 } }, top = { "skull" }, bot = { "skull" } },
			{ name = "B", foes = { { id = "y", hp = 100 } }, top = { "skull" }, bot = { "skull" } },
		}
		local run = lab({ "attack", "defense" }, nil, { fights = fights, power = { 0, 150 } })
		expect(run.me[2].pw).toBe(150)
		run.me[1].pw = 250
		run.bags.attack = { "strike" }
		playRound(run, { pins = { { top = "swipe", bot = "skull" }, { top = "skull", bot = "skull" } } }, "pick")
		expect(run.phase).toBe("pick")
		go(run, { t = "pick", choice = 1 })
		expect(run.fight).toBe(2)
		expect(run.me[1].pw).toBe(0)
		expect(run.me[2].pw).toBe(150)
	end)

	it("clears the bar of a fallen animal", function()
		local run = solo("swipe", "skull", "strike", "all", {
			hp = 10,
			parry = "none",
			prep = function(r)
				r.me[1].pw = 120
			end,
		})
		expect(run.phase).toBe("over")
		expect(run.me[1].pw).toBe(0)
	end)
end)

local KIT_CLASS = { tiger = "attack", wolf = "attack", owl = "utility", rhino = "defense" }
-- The caster of `kit` spends level `level` on a team (the caster first, then `allies` by class) against two foes.
local function cast(kit: string, level: number, hits: any, o: { [string]: any }?): (any, { any })
	local opt: { [string]: any } = o or {}
	local classes = { KIT_CLASS[kit] }
	local kits = { kit }
	for _, a in opt.allies or {} do
		table.insert(classes, a)
	end
	local run = lab(classes, nil, {
		kits = kits,
		power = { 300 },
		foes = opt.foes or { { id = "a", hp = 1000 }, { id = "b", hp = 1000 } },
		hps = opt.hps,
		hp = 1000,
	})
	run.bags.attack, run.bags.defense, run.bags.utility = { "strike" }, { "block" }, { "skill" }
	if opt.prep then
		opt.prep(run)
	end
	local pins = {}
	for i = 1, #classes do
		pins[i] = { top = "skull", bot = "skull" }
	end
	local ev = playRound(
		run,
		{ pins = pins, special = { [1] = level }, hits = { [1] = hits }, parry = "none", targets = opt.targets }
	)
	return run, ev
end

describe("WheelDuelRules specials", function()
	it(
		"deals Flame Pounce, Blazing Frenzy and Apex Inferno at 34 x multiplier x 1.25 and burns 30% (40%) for two rounds",
		function()
			local run, ev = cast("tiger", 1, "all")
			expect(firstHit(ev, "foe", 1)).toBe(94) -- 2.2 x 1.25 x 34 = 93.5
			expect(firstHit(ev, "foe", 2)).toBe(0)
			expect(find(ev, "status", { key = "bleed", unit = 1 }).value.tick).toBe(28)
			expect(find(ev, "status", { key = "bleed", unit = 1 }).value.fire).toBe(true)
			expect(run.foe[2].st.bleed).toBeNil()
			local r2, e2 = cast("tiger", 2, "all")
			expect(firstHit(e2, "foe", 1)).toBe(72) -- 1.7 x 1.25 x 34 = 72.25
			expect(firstHit(e2, "foe", 2)).toBe(72)
			expect(r2.foe[2].st.bleed.tick).toBe(22)
			local _, e3 = cast("tiger", 3, "all")
			expect(firstHit(e3, "foe", 1)).toBe(162) -- 3.8 x 1.25 x 34 = 161.5
			expect(firstHit(e3, "foe", 2)).toBe(89) -- 2.1 x 1.25 x 34 = 89.25
			expect(find(e3, "status", { key = "bleed", unit = 1 }).value.tick).toBe(65) -- 40% of 161.5
			expect(find(e3, "status", { key = "bleed", unit = 2 }).value.tick).toBe(36)
		end
	)

	it("takes v5's examples: Apex Inferno with chain 0.3 is 210, Alpha's Hunt Great with chain 0.2 is 86", function()
		local run = lab(
			{ "utility", "defense", "defense", "attack" },
			nil,
			{ kits = { "owl", "rhino", "rhino", "tiger" }, power = { 0, 0, 0, 300 } }
		)
		run.bags.attack, run.bags.defense, run.bags.utility = { "strike" }, { "block" }, { "echo" }
		local ev = playRound(run, {
			pins = {
				{ top = "mend", bot = "skull" },
				{ top = "brace", bot = "skull" },
				{ top = "brace", bot = "skull" },
			},
			special = { [4] = 3 },
			parry = "none",
		})
		expect(firstHit(ev, "foe", 1)).toBe(210)
		local wrun = lab(
			{ "utility", "defense", "attack" },
			nil,
			{ kits = { "owl", "rhino", "wolf" }, power = { 0, 0, 300 } }
		)
		wrun.bags.attack, wrun.bags.defense, wrun.bags.utility = { "strike" }, { "block" }, { "echo" }
		local wev = playRound(wrun, {
			pins = { { top = "mend", bot = "skull" }, { top = "brace", bot = "skull" } },
			special = { [3] = 3 },
			hits = { [3] = 4 }, -- 4 of 5: Great
			parry = "none",
		})
		expect(find(wev, "grade", { unit = 3 }).grade).toBe("great")
		expect(firstHit(wev, "foe", 1)).toBe(86) -- 2.0 x 1.2 x 1.05 x 34 = 85.68
	end)

	it("lets Moonlit Slash mark its target, Pack Howl lift the plans after it, Alpha's Hunt mark all", function()
		local run, ev = cast("wolf", 1, "all")
		expect(firstHit(ev, "foe", 1)).toBe(85)
		expect(run.foe[1].st.mark.bonus).toBe(0.35)
		expect(run.foe[2].st.mark).toBeNil()
		local w2, e2 = cast("wolf", 2, "all")
		expect(firstHit(e2, "foe", 1)).toBe(47) -- 1.1 x 1.25 x 34 = 46.75
		expect(firstHit(e2, "foe", 2)).toBe(47)
		expect(find(e2, "text", { text = "PACK +40%" }) ~= nil).toBeTruthy()
		expect(w2.pack).toBe(0) -- it ends with the round
		-- the plans after it gain 40%: the Swipe behind it has chain 0.1 + pack 0.4: 0.8 x 1.5 x 1.15 = 1.38 -> 47
		local pr = lab({ "attack", "attack" }, nil, { kits = { "wolf", "tiger" }, power = { 300, 0 } })
		pr.bags.attack = { "strike", "strike" }
		local pe =
			playRound(pr, { pins = { [2] = { top = "swipe", bot = "skull" } }, special = { [1] = 2 }, parry = "none" })
		expect(lost(pe, "foe", 1) > 0).toBeTruthy()
		expect(firstHit(pe, "foe", 1)).toBe(47)
		local swipe = findAll(pe, "dmg")
		expect(swipe[2].amount).toBe(47)
		local _, e3 = cast("wolf", 3, "all")
		expect(firstHit(e3, "foe", 1)).toBe(85)
		expect(firstHit(e3, "foe", 2)).toBe(85)
		expect(find(e3, "status", { key = "mark", unit = 2 }).value.bonus).toBe(0.4)
		expect(find(e3, "text", { text = "PACK +60%" }) ~= nil).toBeTruthy()
	end)

	it("lets the Owl's three specials heal, cleanse, mark, sap, revive and shield by their numbers", function()
		local prep = function(r: any)
			r.me[1].hp = 100
			r.me[1].st.bleed = { tick = 5, turns = 2 }
		end
		local run, e1 = cast("owl", 1, "all", { prep = prep })
		expect(firstHit(e1, "foe", 1)).toBe(38) -- Starlight hits the weakest foe (equal: the first): 0.9 x 1.25 x 34
		expect(firstHit(e1, "foe", 2)).toBe(0)
		expect(run.me[1].st.bleed).toBeNil() -- cleansed
		expect(find(e1, "status", { key = "bleed", op = "end", side = "me" }) ~= nil).toBeTruthy()
		expect(healed(e1, 1)).toBe(275) -- 1000 x 0.22 x 1.25
		local _, e2 = cast("owl", 2, "all", { prep = prep })
		expect(healed(e2, 1)).toBe(400)
		expect(find(e2, "status", { key = "mark", unit = 1 }).value.bonus).toBe(0.3)
		expect(find(e2, "status", { key = "sap", unit = 2 }).value.pct).toBe(0.25)
		expect(find(e2, "dmg", { side = "foe" })).toBeNil() -- no damage at all
		-- Eclipse: 51 to each foe, heals 45%, raises the fallen at 40%, shields all 14%, marks 40%, saps 35%
		local down = function(r: any)
			prep(r)
			r.me[2].down, r.me[2].hp = true, 0
			table.remove(r.rollOrder, table.find(r.rollOrder, 2) :: number)
		end
		local r3, e3 = cast("owl", 3, "all", { allies = { "attack" }, prep = down })
		expect(firstHit(e3, "foe", 1)).toBe(51) -- 1.2 x 1.25 x 34
		expect(firstHit(e3, "foe", 2)).toBe(51)
		expect(find(e3, "revive").hp).toBe(500) -- 1000 x 0.4 x 1.25
		expect(find(e3, "status", { key = "shield", unit = 1 }).value).toBe(175) -- 1000 x 0.14 x 1.25
		expect(find(e3, "status", { key = "shield", unit = 2 }).value).toBe(175) -- the revived one too
		expect(find(e3, "status", { key = "mark", unit = 2, side = "foe" }).value.bonus).toBe(0.4)
		expect(find(e3, "status", { key = "sap", unit = 1, side = "foe" }).value.pct).toBe(0.35)
		expect(r3.me[2].down).toBe(false)
	end)

	it("lets the Rhino's specials taunt, shield and stun, and a boss shrugs a stun off", function()
		local run, e1 = cast("rhino", 1, "all")
		expect(firstHit(e1, "foe", 1)).toBe(77) -- 1.8 x 1.25 x 34 = 76.5
		expect(find(e1, "status", { key = "taunt", side = "me" }).value).toBe(1)
		expect(find(e1, "status", { key = "shield", side = "me" }).value).toBe(225) -- 1000 x 0.18 x 1.25
		expect(run.me[1].st.shield).toBeNil() -- gone with the round
		local _, e2 = cast("rhino", 2, "all")
		expect(firstHit(e2, "foe", 1)).toBe(81) -- 1.9 x 1.25 x 34 = 80.75
		expect(firstHit(e2, "foe", 2)).toBe(43) -- 1.0 x 1.25 x 34 = 42.5
		expect(find(e2, "status", { key = "stun", unit = 1 }).value).toBe(1)
		expect(find(e2, "status", { key = "stun", unit = 2 })).toBeNil() -- the main one only
		expect(find(e2, "status", { key = "shield", side = "me" }).value).toBe(150)
		expect(find(e2, "foeStun").foe).toBe(1) -- it lost its turn at once
		expect(#findAll(e2, "foeRoll")).toBe(1)
		local _, e3 = cast("rhino", 3, "all")
		expect(firstHit(e3, "foe", 1)).toBe(85)
		expect(#findAll(e3, "foeStun")).toBe(2)
		expect(#findAll(e3, "foeRoll")).toBe(0)
		expect(find(e3, "status", { key = "taunt", side = "me" }).value).toBe(2)
		local boss: { any } = { { id = "a", hp = 1000, boss = true }, { id = "b", hp = 1000 } }
		local _, eb = cast("rhino", 2, "all", { foes = boss })
		expect(find(eb, "text", { text = "BOSS RESISTS" }) ~= nil).toBeTruthy()
		expect(find(eb, "foeStun")).toBeNil()
	end)

	it(
		"keeps a special's roll but lets its QTE Miss: half pay, no statuses (v5 guarantees the roll, not the grade)",
		function()
			local run, ev = cast("tiger", 1, "none")
			expect(find(ev, "grade").grade).toBe("miss")
			expect(firstHit(ev, "foe", 1)).toBe(37) -- 2.2 x 0.5 x 34 = 37.4
			expect(run.foe[1].st.bleed).toBeNil()
			local _, wolf = cast("wolf", 2, "none")
			expect(find(wolf, "text", { text = "HOWL FAILED" }) ~= nil).toBeTruthy()
			local _, owl = cast("owl", 2, "none", {
				prep = function(r)
					r.me[1].hp = 100
				end,
			})
			expect(find(owl, "status", { key = "mark", side = "foe" })).toBeNil()
			expect(healed(owl, 1)).toBe(160) -- 1000 x 0.32 x 0.5
			local _, good = cast("tiger", 1, 2) -- a level 1 special does 1 + 2 = 3 QTEs: 2 of 3 is Great
			expect(find(good, "grade").n).toBe(3)
			expect(find(good, "grade").pay).toBe(1.05)
		end
	)

	it("kicks down a special that has no standing foe: a fallen aim is retargeted to the weakest", function()
		local foes = { { id = "a", hp = 10 }, { id = "b", hp = 1000 } }
		local run = lab({ "attack", "attack" }, nil, { kits = { "tiger", "tiger" }, power = { 0, 100 }, foes = foes })
		run.bags.attack = { "strike", "strike" }
		local ev = playRound(run, {
			pins = { { top = "bite", bot = "skull" } },
			special = { [2] = 1 },
			targets = { [1] = 1, [2] = 1 },
			parry = "none",
		})
		expect(find(ev, "retarget").to).toBe(2)
		expect(firstHit(ev, "foe", 2) > 0).toBeTruthy()
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- Order, aim and statuses
---------------------------------------------------------------------------------------------------------------------

describe("WheelDuelRules order and aim", function()
	it("asks for an order only when two or more plans stand, and takes any permutation", function()
		local solo1 = lab({ "attack" })
		go(solo1, { t = "stop", at = 0.2 })
		go(solo1, { t = "stop", at = 0.3 })
		go(solo1, { t = "lock" })
		expect(solo1.phase == "qte" or solo1.phase == "play" or solo1.phase == "parry").toBeTruthy() -- no order phase
		local run = lab({ "utility", "defense", "attack" })
		for _ = 1, 3 do
			go(run, { t = "stop", at = 0.2 })
			go(run, { t = "stop", at = 0.3 })
			if run.phase == "landed" then
				go(run, { t = "lock" })
			end
		end
		expect(run.phase).toBe("order")
		local frozen = stateDigest(run)
		local badOrders: { any } = { { 1, 2 }, { 1, 1, 2 }, { 1, 2, 5 }, { 1, 2, 3, 4 }, { "a" :: any, 2, 3 }, "x" }
		for _, bad in badOrders do
			expect((W.apply(run, { t = "order", list = bad }))).toBe(false)
		end
		expect(stateDigest(run)).toBe(frozen)
		go(run, { t = "order", list = { 3, 1, 2 } })
		expect(run.plans[1].unit).toBe(3)
		expect(run.plans[3].unit).toBe(2)
	end)

	it("plays, QTEs and chains in the order chosen: an ally struck first leaves Opener to the next", function()
		local function firstStrike(order: { number }): number
			local run = lab({ "utility", "attack" })
			run.bags.attack, run.bags.utility = { "strike" }, { "echo" }
			local ev = playRound(run, {
				pins = { { top = "peck", bot = "opener" }, { top = "swipe", bot = "opener" } },
				order = order,
				parry = "none",
			})
			local grades = findAll(ev, "grade")
			expect(grades[1].unit).toBe(order[1])
			return firstHit(ev, "foe", 1)
		end
		-- the Peck first: 0.5 x 1.5 x 1.15 = 0.8625 -> 29; the Swipe first: 0.8 x 1.5 x 1.15 = 1.38 -> 47
		expect(firstStrike({ 1, 2 })).toBe(29)
		expect(firstStrike({ 2, 1 })).toBe(47)
	end)

	it("takes a lone target at once, skips a move with none, and asks when there is a choice", function()
		local run = lab({ "attack" })
		local ev = playRound(run, { pins = { { top = "swipe", bot = "skull" } } })
		expect(find(ev, "aimOffer")).toBeNil()
		expect(find(ev, "aim", { target = 1 }) ~= nil).toBeTruthy()
		local two = lab({ "attack" }, nil, { foes = { { id = "a", hp = 100 }, { id = "b", hp = 100 } } })
		two.me[1].top[1] = "swipe"
		go(two, { t = "stop", at = 0.2 })
		go(two, { t = "stop", at = 0.3 })
		go(two, { t = "lock" })
		expect(two.phase).toBe("aim")
		expect(table.concat(two.aim.list, ",")).toBe("1,2")
		expect((W.apply(two, { t = "aim", target = 3 }))).toBe(false)
		expect((W.apply(two, { t = "aim", target = "1" }))).toBe(false)
		go(two, { t = "aim", target = 2 })
		expect(two.plans[1].target).toBe(2)
		-- a self move (Brace) and a Skull ask nothing
		local self = lab({ "defense" }, nil, { foes = { { id = "a", hp = 100 }, { id = "b", hp = 100 } } })
		local sev = playRound(self, { pins = { { top = "brace", bot = "skull" } } })
		expect(find(sev, "aimOffer")).toBeNil()
		-- a fallen foe is not offered, and a fight with the last foe standing does not ask
		local down = lab({ "attack" }, nil, { foes = { { id = "a", hp = 100 }, { id = "b", hp = 100 } } })
		down.foe[1].down, down.foe[1].hp = true, 0
		local dev = playRound(down, { pins = { { top = "swipe", bot = "skull" } } })
		expect(find(dev, "aimOffer")).toBeNil()
		expect(firstHit(dev, "foe", 2) > 0).toBeTruthy()
	end)

	it("offers the fallen to a Revive, the standing to a Mend, and all else to a Cover", function()
		local run = lab({ "utility", "attack", "attack" })
		run.me[3].down = true
		run.me[2].hp = 400
		local plan = { move = W.MOVES.revive }
		local side, list = W.targets(run, plan)
		expect(side).toBe("ally")
		expect(table.concat(list, ",")).toBe("3")
		run.me[3].down = false
		side, list = W.targets(run, plan)
		expect(table.concat(list, ",")).toBe("1,2,3") -- none fallen: any ally
		side, list = W.targets(run, { move = W.MOVES.mend })
		expect(table.concat(list, ",")).toBe("1,2,3")
		side, list = W.targets(run, { move = W.MOVES.swipe })
		expect(side).toBe("foe")
		side, list = W.targets(run, { move = W.MOVES.brace })
		expect(side).toBe("none")
		expect(#list).toBe(0)
		side, list = W.targets(run, { move = W.MOVES.skull })
		expect(side).toBe("none")
	end)
end)

describe("WheelDuelRules statuses", function()
	it("sets, ticks and ends a bleed in two rounds, and a new one replaces the old", function()
		local run = lab({ "attack" })
		run.foe[1].st.bleed = { tick = 6, turns = 2 }
		local ev = playRound(run, { pins = { { top = "skull", bot = "skull" } } })
		expect(run.foe[1].hp).toBe(1000 - 6)
		expect(run.foe[1].st.bleed.turns).toBe(1)
		local ev2 = playRound(run, { pins = { { top = "skull", bot = "skull" } } })
		expect(run.foe[1].hp).toBe(1000 - 12)
		expect(run.foe[1].st.bleed).toBeNil()
		expect(find(ev2, "status", { key = "bleed", op = "end" }) ~= nil).toBeTruthy()
		expect(ev ~= nil).toBeTruthy()
		-- a Claw over a bleed replaces it (it does not stack): the tick is the new one
		local over = lab({ "attack" })
		over.foe[1].st.bleed = { tick = 20, turns = 2 }
		over.bags.attack = { "strike" }
		playRound(over, { pins = { { top = "claw", bot = "skull" } } })
		expect(over.foe[1].st.bleed.tick).toBe(8)
		-- an animal's bleed ticks at the start of the next round, two rounds in all
		local quiet = { top = { "skull" }, bot = { "skull" } }
		local me = lab({ "attack", "defense" }, quiet, { hps = { 5, 1000 } })
		me.me[1].st.bleed = { tick = 2, turns = 2 }
		local idle = { pins = { { top = "skull", bot = "skull" }, { top = "skull", bot = "skull" } } }
		playRound(me, idle)
		expect(me.me[1].hp).toBe(3)
		playRound(me, idle)
		expect(me.me[1].hp).toBe(1)
		expect(me.me[1].st.bleed).toBeNil()
		-- a bleed that fells an animal (it keeps its place; the others fight on)
		local ko = lab({ "attack", "defense" }, quiet, { hps = { 2, 1000 } })
		ko.me[1].st.bleed = { tick = 2, turns = 2 }
		local kev = playRound(ko, idle)
		expect(ko.me[1].down).toBe(true)
		expect(find(kev, "dmg", { side = "me", unit = 1 }).ko).toBe(true)
		expect(ko.me[1].st.bleed).toBeNil()
		expect(table.concat(ko.rollOrder, ",")).toBe("2")
	end)

	it("fells the last animal by its bleed at the start of a round and ends the run", function()
		local quiet = { top = { "skull" }, bot = { "skull" } }
		local run = lab({ "attack" }, quiet, { hp = 2 })
		run.me[1].st.bleed = { tick = 2, turns = 2 }
		local ev = playRound(run, { pins = { { top = "skull", bot = "skull" } } })
		expect(run.phase).toBe("over")
		expect(run.result).toBe("lost")
		expect(find(ev, "runEnd").result).toBe("lost")
	end)

	it("counts marks and saps down at the end of the round, and a taunt by one a round", function()
		local run = lab({ "attack" })
		run.foe[1].st.mark = { turns = 2, bonus = 0.25 }
		run.foe[1].st.sap = { turns = 1, pct = 0.25 }
		run.me[1].st.taunt = 3
		playRound(run, { pins = { { top = "skull", bot = "skull" } } })
		expect(run.foe[1].st.mark.turns).toBe(1)
		expect(run.foe[1].st.sap).toBeNil()
		expect(run.me[1].st.taunt).toBe(2)
		playRound(run, { pins = { { top = "skull", bot = "skull" } } })
		expect(run.foe[1].st.mark).toBeNil()
		expect(run.me[1].st.taunt).toBe(1)
		playRound(run, { pins = { { top = "skull", bot = "skull" } } })
		expect(run.me[1].st.taunt).toBeNil()
	end)

	it("wipes a brace, a shield and a ram at the end of the round that made them", function()
		local run = lab({ "attack" })
		run.me[1].st.brace, run.me[1].st.shield, run.me[1].st.ram = 0.3, 50, 1.4
		playRound(run, { pins = { { top = "skull", bot = "skull" } }, parry = "none" })
		expect((next(run.me[1].st))).toBeNil()
	end)

	it("keeps a stun for the foe's next turn only, one turn", function()
		local run = lab({ "attack" }, nil, { foes = { { id = "a", hp = 1000 }, { id = "b", hp = 1000 } } })
		run.foe[1].st.stun = 1
		local ev = playRound(run, { pins = { { top = "skull", bot = "skull" } }, parry = "none" })
		expect(#findAll(ev, "foeStun")).toBe(1)
		expect(run.foe[1].st.stun).toBeNil()
		local again = playRound(run, { pins = { { top = "skull", bot = "skull" } }, parry = "none" })
		expect(find(again, "foeStun")).toBeNil()
		expect(#findAll(again, "foeRoll")).toBe(2)
	end)

	it("clears every status of a unit that falls, and a revived one starts clean", function()
		local run = lab({ "utility", "attack" }, nil, { hp = 100 })
		run.me[2].st = { bleed = { tick = 3, turns = 2 }, brace = 0.3 }
		run.me[2].hp = 0
		run.me[2].down = true
		table.remove(run.rollOrder, 2)
		run.bags.utility = { "echo" }
		playRound(run, { pins = { { top = "revive", bot = "skull" } } })
		expect(run.me[2].down).toBe(false)
		expect((next(run.me[2].st))).toBeNil()
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- Picks, the end of a fight and of a run
---------------------------------------------------------------------------------------------------------------------

local function twoFights(): { any }
	return {
		{ name = "A", foes = { { id = "x", hp = 1 } }, top = { "skull" }, bot = { "skull" } },
		{ name = "B", foes = { { id = "y", hp = 100 } }, top = { "eclaw" }, bot = { "skull" } },
	}
end
-- A run of `classes` (the first an attacker) that has just felled the first fight's foe: `prep` may change it before.
local function atPick(classes: { string }, o: { [string]: any }?): any
	local opt: { [string]: any } = o or {}
	local run =
		lab(classes, nil, { fights = twoFights(), seed = opt.seed, hps = opt.hps, kits = opt.kits, hp = opt.hp })
	run.bags.attack = { "strike" }
	if opt.prep then
		opt.prep(run)
	end
	local pins, striker = {}, nil
	for i, class in classes do
		if class == "attack" and striker == nil then
			striker = i
			pins[i] = { top = "swipe", bot = "skull" }
		else
			pins[i] = { top = "skull", bot = "skull" }
		end
	end
	playRound(run, { pins = pins }, "pick")
	return run
end
local function fall(run: any, unit: number)
	run.me[unit].down, run.me[unit].hp = true, 0
	table.remove(run.rollOrder, table.find(run.rollOrder, unit) :: number)
end

describe("WheelDuelRules reel upgrades between fights", function()
	it("offers three, rotating widen, add, swap, each valid for the animal it names", function()
		local run = atPick({ "attack", "defense", "utility" }, { seed = 5 })
		expect(run.phase).toBe("pick")
		expect(#run.picks).toBe(3)
		expect(run.picks[1].type).toBe("widen")
		expect(run.picks[2].type).toBe("add")
		expect(run.picks[3].type).toBe("swap")
		local keys = {}
		for _, o in run.picks do
			local u = run.me[o.unit]
			expect(u ~= nil).toBeTruthy()
			keys[`{o.type}{o.unit}{o.id}`] = true
			if o.type == "widen" then
				expect(table.find(u.top, o.id) ~= nil and o.id ~= "skull").toBeTruthy()
				expect(o.reel).toBe("top")
			elseif o.type == "add" then
				expect(table.find(W.CARD_POOL, o.id) ~= nil).toBeTruthy()
				expect(o.reel).toBe("bot")
			else
				expect(table.find(u[o.reel], "skull") ~= nil).toBeTruthy()
				expect(o.id ~= "skull").toBeTruthy()
			end
		end
		local count = 0
		for _ in keys do
			count += 1
		end
		expect(count).toBe(3) -- no two alike
	end)

	it("takes a choice into the animal's reel: widen and add append, swap replaces the first Skull", function()
		for choice = 1, 3 do
			local run = atPick({ "attack", "defense", "utility" }, { seed = 9 })
			local o = table.clone(run.picks[choice])
			local u = run.me[o.unit]
			local topBefore, botBefore = #u.top, #u.bot
			local skullAt = table.find(u[o.reel], "skull")
			local ev = go(run, { t = "pick", choice = choice })
			expect(find(ev, "pickTaken").option.id).toBe(o.id)
			if o.type == "widen" then
				expect(#u.top).toBe(topBefore + 1)
				expect(u.top[#u.top]).toBe(o.id)
			elseif o.type == "add" then
				expect(#u.bot).toBe(botBefore + 1)
				expect(u.bot[#u.bot]).toBe(o.id)
			else
				expect(u[o.reel][skullAt]).toBe(o.id)
				expect(#u.top).toBe(topBefore)
				expect(#u.bot).toBe(botBefore)
			end
			expect(run.fight).toBe(2)
			expect(run.round).toBe(1)
			expect(run.phase).toBe("spin")
		end
	end)

	it("refuses a bad choice and any other input while it waits", function()
		local run = atPick({ "attack", "defense" })
		local frozen = stateDigest(run)
		for _, bad in { 0, 4, 1.5, "1", -1 } :: { any } do
			expect((W.apply(run, { t = "pick", choice = bad }))).toBe(false)
		end
		expect((W.apply(run, { t = "spin" }))).toBe(false)
		expect((W.apply(run, { t = "stop", at = 0.5 }))).toBe(false)
		expect(stateDigest(run)).toBe(frozen)
	end)

	it(
		"heals the team 40% of max health, raises the fallen at 30%, clears statuses and starts the next fight",
		function()
			local run = atPick({ "attack", "defense", "utility", "utility" }, {
				hps = { 100, 140, 90, 100 },
				prep = function(r)
					r.me[1].hp, r.me[2].hp, r.me[3].hp = 10, 10, 10
					r.me[2].st.shield, r.me[3].st.bleed = 20, { tick = 3, turns = 2 }
					fall(r, 4)
				end,
			})
			local ev = go(run, { t = "pick", choice = 1 })
			expect(run.me[1].hp).toBe(50) -- +40
			expect(run.me[2].hp).toBe(66) -- +56
			expect(run.me[3].hp).toBe(46) -- +36
			expect(run.me[4].hp).toBe(30) -- raised at 30%
			expect(run.me[4].down).toBe(false)
			expect((next(run.me[2].st))).toBeNil()
			expect((next(run.me[3].st))).toBeNil()
			expect(find(ev, "revive").unit).toBe(4)
			expect(run.fight).toBe(2)
			expect(run.foe[1].id).toBe("y")
			expect(run.foe[1].hp).toBe(100)
			expect(run.pack).toBe(0)
			-- never over max
			local full = atPick({ "attack", "defense" }, {
				hps = { 100, 100 },
				prep = function(r)
					r.me[2].hp = 90
				end,
			})
			go(full, { t = "pick", choice = 1 })
			expect(full.me[2].hp).toBe(100)
			expect(full.me[1].hp).toBe(100)
			-- the heal counts as 1 for a tiny animal, and an animal of 1 health is raised to at least 1
			local tiny = atPick({ "utility", "defense", "attack" }, {
				hps = { 100, 1, 100 },
				prep = function(r)
					fall(r, 2)
				end,
			})
			go(tiny, { t = "pick", choice = 1 })
			expect(tiny.me[2].hp).toBe(1)
			expect(tiny.me[2].down).toBe(false)
		end
	)

	it("draws its animal from the whole team, a fallen one included, and is the same for the same seed", function()
		local seen = {}
		for seed = 1, 20 do
			local run = atPick({ "utility", "attack", "attack" }, {
				seed = seed,
				prep = function(r)
					fall(r, 3)
				end,
			})
			for _, o in run.picks do
				seen[o.unit] = true
			end
		end
		expect(seen[1] and seen[2] and seen[3]).toBeTruthy() -- v5 quirk: the fallen one still gets upgrades
		local a = atPick({ "attack", "utility" }, { seed = 4 })
		local b = atPick({ "attack", "utility" }, { seed = 4 })
		expect(flat(a.picks)).toBe(flat(b.picks))
		local different = false
		for seed = 5, 12 do
			if flat(atPick({ "attack", "utility" }, { seed = seed }).picks) ~= flat(a.picks) then
				different = true
			end
		end
		expect(different).toBe(true)
	end)

	it("stops asking after 60 tries and, with nothing to offer, skips the pick but still heals", function()
		local run = lab({ "attack", "defense" }, nil, { fights = twoFights(), hps = { 100, 100 } })
		-- every reel at its cap and no Skull on it: no upgrade can be built
		for _, u in run.me do
			for i = #u.top, 1, -1 do
				u.top[i] = nil
			end
			for i = #u.bot, 1, -1 do
				u.bot[i] = nil
			end
			for i = 1, K.reel.MOVE_MAX do
				u.top[i] = "swipe"
			end
			for i = 1, K.reel.EFFECT_MAX do
				u.bot[i] = "amp3"
			end
		end
		run.me[2].hp = 10
		local ev = playRound(run, nil, "pick")
		expect(run.phase).toBe("spin") -- no pick phase: the next fight has begun
		expect(run.fight).toBe(2)
		expect(find(ev, "pickSkipped") ~= nil).toBeTruthy()
		expect(find(ev, "picks")).toBeNil()
		expect(run.me[2].hp).toBe(50)
	end)

	it(
		"adds nothing for a pick of a move the animal already has in the cap: a full top reel only offers add and swap",
		function()
			local run = lab({ "attack" }, nil, { fights = twoFights() })
			run.bags.attack = { "strike" }
			for i = #run.me[1].top, 1, -1 do
				run.me[1].top[i] = nil
			end
			for i = 1, 10 do
				run.me[1].top[i] = "swipe"
			end
			for i = #run.me[1].bot, 1, -1 do
				run.me[1].bot[i] = nil
			end
			for i = 1, 3 do
				run.me[1].bot[i] = "amp3"
			end
			playRound(run, nil, "pick")
			expect(run.phase).toBe("pick")
			expect(#run.picks > 0).toBeTruthy()
			for _, o in run.picks do
				expect(o.type ~= "widen").toBeTruthy()
			end
		end
	)
end)

describe("WheelDuelRules the end of a fight and a run", function()
	it("ends a fight when the last foe falls, and the plans left do not play", function()
		local foes = { { id = "a", hp = 1 } }
		local run = lab({ "attack", "utility" }, nil, { foes = foes, fights = nil })
		run.bags.attack, run.bags.utility = { "strike" }, { "echo" }
		local ev = playRound(run, {
			pins = { { top = "swipe", bot = "skull" }, { top = "mend", bot = "skull" } },
			order = { 1, 2 },
			parry = "none",
		})
		expect(run.phase).toBe("over")
		expect(run.result).toBe("won")
		expect(find(ev, "fightEnd").result).toBe("won")
		expect(find(ev, "foeRoll")).toBeNil() -- the Legion did not strike
		expect(find(ev, "heal")).toBeNil() -- the Mend behind the killing blow was lost
	end)

	it("wins the run after the third fight with no pick, loses it when every animal falls", function()
		local run = W.new(W.DEFAULT_TEAM, 3, { foeHp = 0.001 })
		local events = drive(run, BOTS[1], 3, 30)
		expect(run.result).toBe("won")
		expect(run.phase).toBe("over")
		expect(#findAll(events, "fightStart")).toBe(3)
		expect(#findAll(events, "picks")).toBe(2)
		local last = events[#events]
		expect(last.t).toBe("runEnd")
		expect(last.result).toBe("won")
		expect(events[#events - 1].t).toBe("fightEnd")
		expect(find(events, "pickSkipped")).toBeNil()
		-- nothing more is taken
		for _, input in { { t = "spin" }, { t = "pick", choice = 1 }, { t = "lock" } } do
			expect((W.apply(run, input))).toBe(false)
		end
		local lose = W.new(W.DEFAULT_TEAM, 3, { foeDmg = 50 })
		local lev = drive(lose, BOTS[#BOTS], 3, 30)
		expect(lose.result).toBe("lost")
		expect(find(lev, "runEnd").result).toBe("lost")
		expect(#findAll(lev, "picks")).toBe(0)
	end)

	it("counts a double wipe as a win: the foes are tested first", function()
		local both = { me = { { down = true }, { down = true } }, foe = { { down = true } } }
		expect(W.over(both)).toBe("won")
		expect(W.over({ me = { { down = true } }, foe = { { down = false } } })).toBe("lost")
		expect(W.over({ me = { { down = false } }, foe = { { down = false } } })).toBeNil()
		expect(W.over({ me = { { down = false } }, foe = { { down = true } } })).toBe("won")
	end)

	it("keeps the fight number, resets the round and the foes, and puts a fresh state each fight", function()
		local run = atPick({ "attack", "defense" })
		expect(run.fight).toBe(1)
		go(run, { t = "pick", choice = 1 })
		expect(run.fight).toBe(2)
		expect(run.round).toBe(1)
		expect(#run.foe).toBe(1)
		expect(run.stats.perfects >= 1).toBeTruthy()
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- Determinism, replay, odd teams, robustness
---------------------------------------------------------------------------------------------------------------------

describe("WheelDuelRules determinism and replay", function()
	it("plays the same events for the same seed and inputs, others for another seed", function()
		local bot = BOTS[2]
		local a = W.new(W.DEFAULT_TEAM, 31)
		local b = W.new(W.DEFAULT_TEAM, 31)
		local ea, eb = drive(a, bot, 5, 40), drive(b, bot, 5, 40)
		expect(digest(ea)).toBe(digest(eb))
		expect(stateDigest(a)).toBe(stateDigest(b))
		expect(#ea > 50).toBeTruthy()
		local c = W.new(W.DEFAULT_TEAM, 32)
		local ec = drive(c, bot, 5, 40)
		expect(digest(ec) ~= digest(ea)).toBeTruthy()
		-- the same seed with other inputs goes another way
		local d = W.new(W.DEFAULT_TEAM, 31)
		local ed = drive(d, bot, 6, 40)
		expect(digest(ed) ~= digest(ea)).toBeTruthy()
	end)

	it(
		"draws every random number from the run's Rng, and the opening does not move with the player's inputs",
		function()
			local a, b = W.new(W.DEFAULT_TEAM, 8), W.new(W.DEFAULT_TEAM, 8)
			expect(digest(a.opening)).toBe(digest(b.opening))
			expect(a.rng).toBe(b.rng)
			go(a, { t = "stop", at = 0.2 })
			go(b, { t = "stop", at = 0.9 })
			expect(a.rng).toBe(b.rng) -- a tap draws nothing
		end
	)

	it("replays a recorded run to the same events and the same end", function()
		for seed = 1, 6 do
			local run = W.new(W.DEFAULT_TEAM, seed)
			local events = drive(run, BOTS[(seed % 3) + 2], seed, 40)
			local copy, all = W.replay(W.DEFAULT_TEAM, seed, nil, run.log)
			expect(copy ~= nil).toBeTruthy()
			expect(digest(all)).toBe(digest(events))
			expect(stateDigest(copy)).toBe(stateDigest(run))
			expect(#copy.log).toBe(#run.log)
		end
		-- options go with it
		local opts = { foeHp = 0.5, foeDmg = 1.5 }
		local run = W.new(W.DEFAULT_TEAM, 4, opts)
		drive(run, BOTS[2], 4, 40)
		local copy = W.replay(W.DEFAULT_TEAM, 4, opts, run.log)
		expect(copy ~= nil and stateDigest(copy) == stateDigest(run)).toBeTruthy()
		-- a log that does not fit is refused at the step that breaks it
		local bad = table.clone(run.log)
		table.insert(bad, 3, { t = "pick", choice = 1 })
		local none, partial = W.replay(W.DEFAULT_TEAM, 4, opts, bad)
		expect(none).toBeNil()
		expect(partial[#partial].t).toBe("refused")
	end)

	it("keeps its own copy of every input: changing the table passed in later does not alter the log", function()
		local run = W.new(W.DEFAULT_TEAM, 2)
		local input = { t = "stop", at = 0.4 }
		go(run, input)
		input.at = 99
		expect(run.log[1].at).toBe(0.4)
	end)

	it("changes nothing on a refused input, at every step of a run, whatever the phase", function()
		local junk: { any } = {
			{ t = "stop", at = 0 },
			{ t = "stop", at = 1e9 },
			{ t = "qte", hits = 99, n = 99 },
			{ t = "parry", hits = 99, n = 99 },
			{ t = "order", list = { 9, 9, 9, 9, 9 } },
			{ t = "aim", target = 99 },
			{ t = "pick", choice = 99 },
			{ t = "special", level = 9 },
			{ t = "redraw", which = "x" },
			{ t = "nope" },
			{},
			"text",
			7,
		}
		local run = W.new(W.DEFAULT_TEAM, 14)
		local rnd = dice(14)
		for _ = 1, 400 do
			if run.phase == "over" then
				break
			end
			local frozen, logLen, rng = stateDigest(run), #run.log, run.rng
			for _, bad in junk do
				local ok, ev = W.apply(run, bad :: any)
				expect(ok).toBe(false)
				expect(ev[1].t).toBe("refused")
			end
			expect(stateDigest(run)).toBe(frozen)
			expect(#run.log).toBe(logLen)
			expect(run.rng).toBe(rng)
			go(run, botInput(run, BOTS[2], rnd))
		end
	end)
end)

describe("WheelDuelRules odd teams and fights", function()
	it("runs a team of one fighter to the end", function()
		local team = { { id = "solo", class = "attack", hp = 300 } }
		for seed = 1, 5 do
			local run = W.new(team, seed, { foeHp = 0.5 })
			local ev = drive(run, BOTS[1], seed, 40)
			expect(run.phase).toBe("over")
			expect(#findAll(ev, "fightStart") >= 1).toBeTruthy()
			expect(findAll(ev, "roundStart")[1].round).toBe(1)
		end
	end)

	it("runs a team of three animals and a Titan, the Titan an attacker with its own place and reels", function()
		local team = {
			{ id = "tiger", class = "attack", hp = 100 },
			{ id = "owl", class = "utility", hp = 90 },
			{ id = "rhino", class = "defense", hp = 140 },
			{ id = "titan", class = "attack", hp = 400, kit = "tiger" },
		}
		local run = W.new(team, 3)
		expect(table.concat(run.rollOrder, ",")).toBe("2,3,1,4")
		expect(run.me[4].class).toBe("attack")
		expect(run.me[4].maxHp).toBe(400)
		for seed = 1, 4 do
			local r = W.new(team, seed, { foeHp = 0.4 })
			drive(r, BOTS[1], seed, 40)
			expect(r.phase).toBe("over")
			expect(r.result).toBe("won")
		end
	end)

	it("runs one-foe fights and three-foe fights to the end", function()
		local one, three = {}, {}
		for i = 1, 3 do
			one[i] = {
				name = `ONE{i}`,
				foes = { { id = "x", hp = 80 } },
				top = { "eclaw", "skull" },
				bot = { "skull", "dbl" },
			}
			three[i] = {
				name = `THREE{i}`,
				foes = { { id = "a", hp = 60 }, { id = "b", hp = 60 }, { id = "c", hp = 60, boss = i == 3 } },
				top = { "eclaw", "egore", "ebite", "skull" },
				bot = { "skull", "amp3", "half" },
			}
		end
		for _, fights in { one, three } do
			local run = W.new(W.DEFAULT_TEAM, 6, { fights = fights })
			drive(run, BOTS[1], 6, 40)
			expect(run.result).toBe("won")
			expect(run.fight).toBe(3)
		end
	end)

	it("refuses a team, a fight or an option it cannot run, with a reason", function()
		local ok = { id = "a", class = "attack", hp = 10 }
		local function bad(team: any, opts: any?): string?
			local run, why = W.new(team, 1, opts)
			expect(run).toBeNil()
			return why
		end
		expect(bad({})).toBe("team")
		expect(bad({ ok, ok, ok, ok, ok })).toBe("team")
		expect(bad({ { id = "a", class = "mage", hp = 10 } })).toBe("fighter")
		expect(bad({ { id = "a", class = "attack", hp = 0 } })).toBe("fighter")
		expect(bad({ { id = "a", class = "attack", hp = 10, charge = 301 } })).toBe("fighter")
		expect(bad({ ok }, { foeHp = 0 })).toBe("options")
		expect(bad({ ok }, { foeDmg = -1 })).toBe("options")
		expect(bad({ ok }, { fights = {} })).toBe("fights")
		local fight = { name = "F", foes = { { id = "x", hp = 5 } }, top = { "skull" }, bot = { "skull" } }
		expect(bad({ ok }, { fights = { { name = "F", foes = {}, top = { "skull" }, bot = { "skull" } } } })).toBe(
			"fight"
		)
		expect(bad({ ok }, {
			fights = {
				{
					name = "F",
					foes = { fight.foes[1], fight.foes[1], fight.foes[1], fight.foes[1] },
					top = { "skull" },
					bot = { "skull" },
				},
			},
		})).toBe("fight")
		expect(
			bad(
				{ ok },
				{ fights = { { name = "F", foes = { { id = "x", hp = 0 } }, top = { "skull" }, bot = { "skull" } } } }
			)
		).toBe("foe")
		expect(bad({ ok }, { fights = { { name = "F", foes = fight.foes, top = { "nope" }, bot = { "skull" } } } })).toBe(
			"move"
		)
		expect(bad({ ok }, { fights = { { name = "F", foes = fight.foes, top = { "skull" }, bot = { "nope" } } } })).toBe(
			"card"
		)
		local run, why = W.new({ ok }, 1)
		expect(run ~= nil and why == nil).toBeTruthy()
	end)

	it("keeps fighters of a kit apart: Wolf has its own reels and its own specials", function()
		local run = W.new(W.DEFAULT_TEAM, 1)
		expect(run.me[2].kit).toBe("wolf")
		expect(table.concat(run.me[2].bot, " ")).toBe(table.concat(W.REELS.wolf.bot, " "))
		expect(run.me[1].kit).toBe("tiger")
		-- the run's reels are its own copy: changing one run never changes the table or another run
		table.insert(run.me[1].top, "bite")
		expect(#W.REELS.tiger.top).toBe(7)
		expect(#(W.new(W.DEFAULT_TEAM, 1) :: any).me[1].top).toBe(7)
	end)
end)

describe("WheelDuelRules robustness", function()
	it("never errors, loops or breaks its numbers under a thousand random inputs, valid and not", function()
		for seed = 1, 6 do
			local run = W.new(W.DEFAULT_TEAM, seed, { foeDmg = 0.3 })
			local rnd = dice(seed + 100)
			local garbage: { any } = {
				{ t = "stop", at = 0.5 },
				{ t = "lock" },
				{ t = "spin" },
				{ t = "special", level = 1 },
				{ t = "redraw", which = "move" },
				{ t = "order", list = { 1, 2, 3, 4 } },
				{ t = "aim", target = 1 },
				{ t = "pick", choice = 2 },
				{ t = "qte", hits = 1, n = 1 },
				{ t = "parry", hits = 0, n = 1 },
			}
			local steps = 0
			for _ = 1, 1500 do
				if run.phase == "over" then
					break
				end
				steps += 1
				local input = if rnd() < 0.5
					then botInput(run, BOTS[3], rnd)
					else garbage[math.floor(rnd() * #garbage) + 1]
				local ok, applied = pcall(function(): any
					return (W.apply(run, input))
				end)
				expect(ok).toBe(true)
				expect(type(applied)).toBe("boolean") -- the first thing apply returns: whether it took the input
				for _, u in run.me do
					expect(u.hp >= 0 and u.hp <= u.maxHp).toBeTruthy()
					expect(u.pw >= 0 and u.pw <= K.power.MAX).toBeTruthy()
					expect(u.down == (u.hp <= 0)).toBeTruthy()
				end
				for _, u in run.foe do
					expect(u.hp >= 0 and u.hp <= u.maxHp).toBeTruthy()
				end
				expect(run.redraws >= 0 and run.redraws <= K.reel.REDRAWS).toBeTruthy()
			end
			expect(steps > 100).toBeTruthy()
		end
	end)

	it("bounds the work of each input: a whole round takes under 400 events, a pick draw under 60 tries", function()
		local run = W.new(W.DEFAULT_TEAM, 2, { foeHp = 50, foeDmg = 0.01 })
		local rnd = dice(2)
		local worst = 0
		for _ = 1, 1500 do
			if run.phase == "over" then
				break
			end
			local ok, ev = W.apply(run, botInput(run, BOTS[3], rnd))
			expect(ok).toBe(true)
			worst = math.max(worst, #ev)
		end
		expect(worst < 400).toBeTruthy()
		expect(K.pick.TRIES).toBe(60)
	end)
end)

describe("WheelDuelRules quirks and edges", function()
	it("scales the damage a fighter deals by its power (default 1), never a heal", function()
		local _, base = solo("swipe", "skull", "strike", "all")
		local _, twice = solo("swipe", "skull", "strike", "all", { strength = { 2 } })
		expect(firstHit(base, "foe", 1)).toBe(31)
		expect(firstHit(twice, "foe", 1)).toBe(63) -- 34 x 0.8 x 1.15 x 2 = 62.56
		local _, half = solo("swipe", "skull", "strike", "all", { strength = { 0.5 } })
		expect(firstHit(half, "foe", 1)).toBe(16)
		local special = lab({ "attack" }, nil, { kits = { "tiger" }, power = { 300 }, strength = { 2 } })
		special.bags.attack = { "strike" }
		local ev = playRound(special, { special = { [1] = 1 }, parry = "none" })
		expect(firstHit(ev, "foe", 1)).toBe(187) -- 2.2 x 1.25 x 34 x 2
		local prep = function(r: any)
			r.me[1].hp = 10
		end
		local _, heal =
			solo("mend", "skull", "echo", "all", { class = "utility", hp = 100, prep = prep, strength = { 3 } })
		expect(healed(heal, 1)).toBe(23)
		local ok = W.new({ { id = "a", class = "attack", hp = 10, power = 1.5 } }, 1)
		expect(ok ~= nil).toBeTruthy()
		local none, why = W.new({ { id = "a", class = "attack", hp = 10, power = 0 } }, 1)
		expect(none).toBeNil()
		expect(why).toBe("fighter")
	end)

	it("stacks shields: two Covers on one ally add up, the second one lifted by the chain", function()
		local _, ev = squad(
			{ "defense", "defense" },
			{ { "cover", "skull" }, { "cover", "skull" } },
			nil,
			{ targets = { [1] = 2, [2] = 2 }, parry = "none" }
		)
		local shields = {}
		for _, e in ev do
			if e.t == "status" and e.key == "shield" and e.unit == 2 then
				table.insert(shields, e.value)
			end
		end
		expect(shields[1]).toBe(230) -- 1000 x 0.2 x 1.15
		expect(shields[2]).toBe(230 + 253) -- and 1000 x 0.2 x 1.15 x 1.1 more
	end)

	it("lets a fizzled Clutch Revive raise a fallen ally at 1 health", function()
		local run, ev = squad({ "utility", "attack" }, { { "revive", "clutch" } }, { [1] = 2 }, {
			hp = 100,
			foeDmg = 0.01, -- so the Legion does not fell it again
			prep = function(r)
				r.me[2].down, r.me[2].hp = true, 0
				table.remove(r.rollOrder, 2)
			end,
		})
		expect(find(ev, "grade").ok).toBe(false)
		expect(find(ev, "revive").hp).toBe(1)
		expect(run.me[2].down).toBe(false)
	end)

	it("never gives a foe a Clutch: the card is plain and its amp is dropped", function()
		local _, ev = foeTurn("ebite", "clutch", 0) -- 3 rings, none landed: 14 x 1.6 = 22.4 -> 22
		expect(lost(ev, "me", 1)).toBe(22)
		expect(find(ev, "foeRoll").amp).toBeNil()
	end)

	it("keeps Safety Net out of the parry: only a player's own QTE is rescued", function()
		local _, ev = foeTurn("eclaw", "net", 0)
		expect(find(ev, "parryResult").grade).toBe("miss")
		expect(lost(ev, "me", 1)).toBe(14)
	end)

	it("draws each foe's move and card from the fight's lists, every entry in time", function()
		local seen = {}
		for seed = 1, 30 do
			local run = lab(
				{ "attack" },
				{ top = { "eclaw", "egore", "ebite", "skull" }, bot = { "skull", "dbl" } },
				{ seed = seed, hp = 1e6 }
			)
			local ev = playRound(run, { pins = { { top = "skull", bot = "skull" } }, parry = "none" })
			local roll = find(ev, "foeRoll")
			seen[`{roll.move}/{roll.card}`] = true
		end
		for _, id in { "eclaw", "egore", "ebite", "skull" } do
			expect(seen[`{id}/skull`] or seen[`{id}/dbl`]).toBeTruthy()
		end
		expect(seen["eclaw/skull"] and seen["eclaw/dbl"]).toBeTruthy()
	end)

	it("gives fight n a foe scale of 1 + 0.25 x (n - 1) when the fight carries no index", function()
		local run = atPick({ "attack", "defense" })
		expect(run.foeMult).toBe(1)
		go(run, { t = "pick", choice = 1 })
		expect(run.foeMult).toBe(1.25)
	end)

	it("grades at the thresholds: 0.999 is Perfect, 0.66 Great, 0.33 Good, a hair under is the grade below", function()
		expect(W.gradeOf(999, 1000)).toBe("perfect")
		expect(W.gradeOf(998, 1000)).toBe("great")
		expect(W.gradeOf(66, 100)).toBe("great")
		expect(W.gradeOf(65, 100)).toBe("good")
		expect(W.gradeOf(33, 100)).toBe("good")
		expect(W.gradeOf(32, 100)).toBe("miss")
		expect(W.gradeOf(0, 0)).toBe("miss")
	end)

	it("keeps nScale as data no rule reads, and the Tiger's seventh bottom card as Perfect Pay", function()
		expect(W.CARDS.amp3.nScale).toBe(3)
		expect(W.CARDS.half.nScale).toBe(2)
		expect(W.REELS.tiger.bot[7]).toBe("ppay")
	end)

	it("refuses a redraw once the special is chosen, and gives a new round its redraw back", function()
		local run = lab({ "attack", "attack" }, nil, { power = { 100, 0 } })
		go(run, { t = "special", level = 1 })
		expect((W.apply(run, { t = "redraw", which = "move" }))).toBe(false)
		-- the second fighter spins and uses the team's redraw; the next round has one again
		go(run, { t = "stop", at = 0.2 })
		go(run, { t = "stop", at = 0.3 })
		expect(run.phase).toBe("landed")
		go(run, { t = "redraw", which = "effect" })
		expect(run.redraws).toBe(0)
		run.bags.attack = { "strike", "strike" }
		playRound(run, nil)
		expect(run.round).toBe(2)
		expect(run.redraws).toBe(1)
	end)

	it("keeps the Cheer and Steady Pass bonuses to the next QTE only", function()
		local _, ev = squad(
			{ "utility", "utility", "attack" },
			{ { "mark", "cheer" }, { "mend", "skull" }, { "swipe", "skull" } }
		)
		local specs = findAll(ev, "qteStart")
		expect(specs[2].spec.cheer).toBe(true)
		expect(specs[3].spec.cheer).toBe(false)
	end)
end)

---------------------------------------------------------------------------------------------------------------------
-- Rules pinned one by one: each of these fails if the rule it names is dropped or bent
---------------------------------------------------------------------------------------------------------------------

-- The first event of type `t` before the first event of type `before`, by position: both must be there.
local function comesBefore(events: { any }, t: string, before: string): boolean
	local a, b = nil, nil
	for i, e in events do
		if e.t == t and a == nil then
			a = i
		elseif e.t == before and b == nil then
			b = i
		end
	end
	return a ~= nil and b ~= nil and a < b
end

-- A run of the three classes, whole reels, that has just won its first fight (the foe was already down).
local function naturalPick(seed: number): any
	local run = lab({ "attack", "defense", "utility" }, nil, { fights = twoFights(), seed = seed })
	run.foe[1].down, run.foe[1].hp = true, 0
	playRound(run, nil, "pick")
	return run
end

describe("WheelDuelRules pinned rules", function()
	it("groups a Revive's factors as v5 does: pay x strength x card first, then the health", function()
		local function revived(maxHp: number, bot: string): number
			local _, ev = squad({ "utility", "attack" }, { { "revive", bot } }, nil, {
				hps = { 100, maxHp },
				prep = function(r)
					r.me[2].down, r.me[2].hp = true, 0
					table.remove(r.rollOrder, table.find(r.rollOrder, 2) :: number)
				end,
			})
			return find(ev, "revive").hp
		end
		-- 150 x 0.2 x (1.15 x 3) is 103.49999999999999 grouped like that, 103.5 left to right
		expect(revived(150, "amp3")).toBe(103)
		expect(revived(250, "amp3")).toBe(173) -- 172.5 left to right
		expect(revived(100, "skull")).toBe(23) -- a plain Revive is unchanged
	end)

	it("refuses a NaN, an infinity or a missing table in a team, a fight or an option, with a reason", function()
		local nan, inf = 0 / 0, math.huge
		local function fighter(o: { [string]: any }): any
			local f: { [string]: any } = { id = "a", class = "attack", hp = 10 }
			for k, v in o do
				f[k] = v
			end
			return f
		end
		local function fight(o: { [string]: any }): any
			local f: { [string]: any } =
				{ name = "F", foes = { { id = "x", hp = 5 } }, top = { "skull" }, bot = { "skull" } }
			for k, v in o do
				f[k] = v
			end
			return { fights = { f } }
		end
		local function why(team: any, opts: any?, seed: any?): string?
			local run, reason = W.new(team, if seed == nil then 1 else seed, opts)
			expect(run).toBeNil()
			return reason
		end
		for _, bad in { nan, inf, -inf } :: { any } do
			expect(why({ fighter({ hp = bad }) })).toBe("fighter")
			expect(why({ fighter({ charge = bad }) })).toBe("fighter")
			expect(why({ fighter({ power = bad }) })).toBe("fighter")
			expect(why({ fighter({}) }, nil, bad)).toBe("options")
			expect(why({ fighter({}) }, { foeHp = bad })).toBe("options")
			expect(why({ fighter({}) }, { foeDmg = bad })).toBe("options")
			expect(why({ fighter({}) }, fight({ foes = { { id = "x", hp = bad } } }))).toBe("foe")
			expect(why({ fighter({}) }, fight({ index = bad }))).toBe("fight")
		end
		expect(why({ fighter({}) }, fight({ index = -1 }))).toBe("fight")
		expect(why({ fighter({}) }, fight({ foes = { 5 } }))).toBe("foe")
		expect(why({ fighter({}) }, fight({ foes = false }))).toBe("fight")
		expect(why({ fighter({}) }, fight({ top = false }))).toBe("fight")
		expect(why({ fighter({}) }, fight({ bot = "x" }))).toBe("fight")
		expect(why({ fighter({}) }, { fights = { 5 } })).toBe("fight")
		expect(why({ fighter({}) }, { fights = "x" })).toBe("fights")
		expect(why({ fighter({}) }, "x")).toBe("options")
		expect(why(nil)).toBe("team")
		expect(why("x")).toBe("team")
		expect(why({ 5 })).toBe("fighter")
		-- what is allowed stays allowed: no health bound but being a real number, index 0, a full bar
		local run = W.new({ fighter({ hp = 1e9, charge = 300, power = 0.01 }) }, -3.5, fight({ index = 0 }))
		expect(run ~= nil).toBeTruthy()
	end)

	it("keeps in the log only the fields the input's handler reads, a list as its entries alone", function()
		local run = W.new(W.DEFAULT_TEAM, 2)
		local big = {}
		for i = 1, 1000 do
			big[i] = i
		end
		expect((W.apply(run, { t = "stop", at = 0.4, junk = big, other = "x" }))).toBe(true)
		local kept = run.log[1]
		expect(kept.t).toBe("stop")
		expect(kept.at).toBe(0.4)
		expect(kept.junk).toBeNil()
		expect(kept.other).toBeNil()
		go(run, { t = "stop", at = 0.5 })
		go(run, { t = "lock", at = big }) -- a field the handler never reads
		expect(run.log[3].at).toBeNil()
		expect(run.log[3].t).toBe("lock")
		-- an order keeps its list apart from the caller's, without any key but 1..n
		local three = lab({ "utility", "defense", "attack" })
		for _ = 1, 3 do
			go(three, { t = "stop", at = 0.2 })
			go(three, { t = "stop", at = 0.3 })
			if three.phase == "landed" then
				go(three, { t = "lock" })
			end
		end
		local list: any = { 3, 1, 2 }
		list.extra = big
		go(three, { t = "order", list = list })
		local saved = three.log[#three.log].list
		expect(saved == list).toBe(false)
		expect(table.concat(saved, ",")).toBe("3,1,2")
		expect(saved.extra).toBeNil()
		-- what is kept still replays to the same run
		local copy = W.replay(
			{
				{ id = "f1", class = "utility", hp = 1000 },
				{ id = "f2", class = "defense", hp = 1000 },
				{ id = "f3", class = "attack", hp = 1000 },
			},
			1,
			{
				fights = three.fights,
			},
			three.log
		)
		expect(copy ~= nil and stateDigest(copy) == stateDigest(three)).toBeTruthy()
	end)

	it("heals the team and raises the fallen before the next fight begins, so a raised animal rolls at once", function()
		local run = atPick({ "attack", "defense", "utility" }, {
			prep = function(r)
				fall(r, 2)
			end,
		})
		expect(run.phase).toBe("pick")
		local ev = go(run, { t = "pick", choice = 1 })
		expect(comesBefore(ev, "revive", "fightStart")).toBe(true)
		expect(comesBefore(ev, "heal", "fightStart")).toBe(true)
		expect(run.me[2].down).toBe(false)
		expect(table.find(run.rollOrder, 2) ~= nil).toBe(true) -- in the new fight's first round
		expect(#run.rollOrder).toBe(3)
	end)

	it("ends the fight at once when a bleed fells the last foe or the last animal: no phase begins after it", function()
		local run = lab({ "attack" }, nil, { foeHp = 3 })
		run.foe[1].st.bleed = { tick = 5, turns = 2 }
		local ev = playRound(run, { pins = { { top = "skull", bot = "skull" } } })
		expect(run.phase).toBe("over")
		expect(run.result).toBe("won")
		expect(find(ev, "phase", { name = "legion" })).toBeNil()
		expect(find(ev, "foeRoll")).toBeNil()
		expect(ev[#ev].t).toBe("runEnd")
		local quiet = { top = { "skull" }, bot = { "skull" } }
		local me = lab({ "attack" }, quiet, { hp = 2 })
		me.me[1].st.bleed = { tick = 2, turns = 2 }
		local mev = playRound(me, { pins = { { top = "skull", bot = "skull" } } })
		expect(me.result).toBe("lost")
		local last = 0
		for i, e in mev do
			if e.t == "roundStart" then
				last = i
			end
		end
		for i = last + 1, #mev do
			expect(mev[i].t ~= "phase").toBeTruthy() -- the second round never reached its roll or its plays
			expect(mev[i].t ~= "spin").toBeTruthy()
		end
	end)

	it("shuffles each class's bag: every order and every first kind turns up, not a fixed one", function()
		local firstKinds, orders = {}, {}
		local distinctOrders = 0
		for seed = 1, 60 do
			local run = lab({ "utility" }, nil, { seed = seed, foeHp = 1e9 })
			playRound(run, { pins = { { top = "peck", bot = "skull" } } }, "qte")
			local rest = {}
			for k = #run.bags.utility, 1, -1 do
				table.insert(rest, run.bags.utility[k])
			end
			local order = `{run.qte.kind},{table.concat(rest, ",")}`
			firstKinds[run.qte.kind] = (firstKinds[run.qte.kind] or 0) + 1
			if not orders[order] then
				orders[order] = true
				distinctOrders += 1
			end
		end
		for _, kind in W.QTE_KINDS.utility do
			expect((firstKinds[kind] or 0) >= 5).toBeTruthy() -- 15 of 60 each, on average
		end
		expect(distinctOrders >= 12).toBeTruthy() -- of the 24 orders of four kinds
	end)
	it(
		"tells the primary of a Legion strike from the animals it covers: its class, its power, Ram on any target",
		function()
			local function window(prep: (any) -> (), card: string): number
				local _, ev = foeTurn("eclaw", card, 0, { classes = { "attack", "defense" }, prep = prep })
				return find(ev, "qteStart").spec.wm
			end
			-- the window is a defender's (x1.4) only when the animal that takes the hit is one
			expect(near(
				window(function(r)
					r.me[2].st.taunt = 1
				end, "skull"),
				1.4
			)).toBeTruthy()
			expect(near(
				window(function(r)
					r.me[1].st.taunt = 1
				end, "skull"),
				1
			)).toBeTruthy()
			-- a spread covers both: Ram on the one that is not the primary still widens it, 1.4 x 1.4
			expect(near(
				window(function(r)
					r.me[1].st.ram, r.me[2].st.taunt = 1.4, 1
				end, "half"),
				1.96
			)).toBeTruthy()
			-- the parry's charge goes to the primary, though the last animal it covers is another
			local run = foeTurn("eclaw", "half", 3, {
				classes = { "defense", "attack" },
				prep = function(r)
					r.me[1].st.taunt = 1
				end,
			})
			expect(run.me[1].pw).toBe(22) -- 3 rings x 4 + 10 for a Perfect parry
			expect(run.me[2].pw).toBe(0)
		end
	)

	it("refuses a parry of the wrong size and leaves the run as it was", function()
		local run = lab({ "attack" })
		playRound(run, { pins = { { top = "skull", bot = "skull" } } }, "parry")
		expect(run.phase).toBe("parry")
		local n = run.qte.n
		local frozen = stateDigest(run)
		expect((W.apply(run, { t = "parry", hits = 0, n = n + 1 }))).toBe(false)
		expect((W.apply(run, { t = "parry", hits = 0, n = n - 1 }))).toBe(false)
		expect((W.apply(run, { t = "parry", hits = n + 1, n = n }))).toBe(false)
		expect(stateDigest(run)).toBe(frozen)
		go(run, { t = "parry", hits = 0, n = n })
	end)

	it("counts a QTE as the larger of the move's inputs and the kind's minimum, not their sum", function()
		expect(W.qteCount("triple", 3, 0)).toBe(3) -- Revive's three arrows in the triple: not 5
		expect(W.qteCount("chain", 3, 1)).toBe(4) -- Cover's arrows in the chain: not 6
		expect(W.qteCount("flurry", 3, 0)).toBe(3)
		expect(W.qteCount("reverse", 3, 2)).toBe(5)
		expect(W.qteCount("unknown", 1, 1)).toBe(2)
	end)

	it("spends a shield on every hit that lands on it, and takes the caster's health, not the ally's", function()
		-- 20 of shield against two strikes of 14: the first is soaked, the second takes 6 of it and hurts for 8
		local _, ev = foeTurn("eclaw", "skull", 0, {
			foes = { { id = "a", hp = 1000 }, { id = "b", hp = 1000 } },
			prep = function(r)
				r.me[1].st.shield = 20
			end,
		})
		local hits = {}
		for _, e in ev do
			if e.t == "dmg" and e.side == "me" then
				table.insert(hits, e)
			end
		end
		expect(#hits).toBe(2)
		expect(hits[1].blocked).toBe(14)
		expect(hits[1].amount).toBe(0)
		expect(hits[2].blocked).toBe(6)
		expect(hits[2].amount).toBe(8)
		-- Cover: 100 x 0.2 x 1.15 = 23 from a 100-health caster for an ally of 1000
		local _, cover = squad(
			{ "defense", "attack" },
			{ { "cover", "skull" }, { "skull", "skull" } },
			nil,
			{ hps = { 100, 1000 }, targets = { [1] = 2 }, parry = "none" }
		)
		expect(find(cover, "status", { key = "shield", unit = 2 }).value).toBe(23)
		-- Eclipse: 14% of the Owl's 100 x 1.25 = 17.5 -> 18 on an ally of 1000, and on the Owl itself
		local _, eclipse = cast("owl", 3, "all", { allies = { "attack" }, hps = { 100, 1000 } })
		expect(find(eclipse, "status", { key = "shield", unit = 2 }).value).toBe(18)
		expect(find(eclipse, "status", { key = "shield", unit = 1 }).value).toBe(18)
	end)

	it("spreads from the primary out to the weakest others, allies by their share of health", function()
		-- the primary is the weakest foe: the extra goes to the weakest of the rest (foe 3), the primary is hit once
		local foes = { { id = "a", hp = 100 }, { id = "b", hp = 300 }, { id = "c", hp = 200 } }
		local _, ev = solo("swipe", "amp3", "flurry", 2, { foes = foes })
		expect(find(ev, "grade").spreadN).toBe(1)
		expect(lost(ev, "foe", 1)).toBe(22)
		expect(lost(ev, "foe", 3)).toBe(22)
		expect(lost(ev, "foe", 2)).toBe(0)
		-- a Mend ALL: Owl (the primary), then the ally with the smaller share (500 of 1000), not the smaller health (60 of 100)
		local _, mend = squad(
			{ "utility", "attack", "attack" },
			{ { "mend", "amp3" }, { "skull", "skull" }, { "skull", "skull" } },
			{ [1] = 1 },
			{
				hps = { 1000, 1000, 100 },
				prep = function(r)
					r.me[2].hp, r.me[3].hp = 500, 60
				end,
			}
		)
		expect(find(mend, "grade").spreadN).toBe(1)
		expect(healed(mend, 2) > 0).toBe(true)
		expect(healed(mend, 3)).toBe(0)
	end)

	it("turns a special whose foe has fallen to the weakest standing foe, and Starlight hits the weakest", function()
		local foes = { { id = "a", hp = 10 }, { id = "b", hp = 300 }, { id = "c", hp = 50 } }
		local run = lab({ "attack", "attack" }, nil, { kits = { "tiger", "tiger" }, power = { 0, 100 }, foes = foes })
		run.bags.attack = { "strike", "strike" }
		local ev = playRound(run, {
			pins = { { top = "bite", bot = "skull" } },
			special = { [2] = 1 },
			targets = { [1] = 1, [2] = 1 },
			parry = "none",
		})
		expect(find(ev, "retarget").to).toBe(3) -- the first standing is foe 2, the weakest is foe 3
		expect(firstHit(ev, "foe", 3) > 0).toBeTruthy()
		expect(lost(ev, "foe", 2)).toBe(0)
		local _, star =
			cast("owl", 1, "all", { foes = { { id = "a", hp = 300 }, { id = "b", hp = 50 }, { id = "c", hp = 200 } } })
		expect(firstHit(star, "foe", 2)).toBe(38)
		expect(firstHit(star, "foe", 1)).toBe(0)
		expect(firstHit(star, "foe", 3)).toBe(0)
	end)

	it("offers a Skull to swap but never to widen, never one upgrade twice, and swaps the first Skull", function()
		for seed = 1, 80 do
			local run = naturalPick(seed)
			local seen = {}
			for _, o in run.picks do
				if o.type == "widen" then
					expect(o.id ~= "skull").toBeTruthy()
				end
				local key = `{o.type}{o.unit}{o.id}`
				expect(seen[key]).toBeNil()
				seen[key] = true
			end
		end
		-- one animal with one move to widen and nothing to add or swap: one offer, not three alike
		for seed = 1, 10 do
			local run = lab({ "attack" }, nil, { fights = twoFights(), seed = seed })
			run.bags.attack = { "strike" }
			local u = run.me[1]
			for i = #u.top, 1, -1 do
				u.top[i] = nil
			end
			u.top[1] = "swipe"
			for i = #u.bot, 1, -1 do
				u.bot[i] = nil
			end
			for i = 1, K.reel.EFFECT_MAX do
				u.bot[i] = "amp3"
			end
			playRound(run, nil, "pick")
			expect(#run.picks).toBe(1)
			expect(run.picks[1].type).toBe("widen")
		end
		-- a swap takes the first Skull and leaves the cards around it
		local run = atPick({ "attack", "defense" }, { seed = 2 })
		local u = run.me[1]
		for i = #u.top, 1, -1 do
			u.top[i] = nil
		end
		for i, id in { "swipe", "skull", "claw" } do
			u.top[i] = id
		end
		run.picks = { { type = "swap", unit = 1, id = "bite", reel = "top" } }
		go(run, { t = "pick", choice = 1 })
		expect(table.concat(u.top, ",")).toBe("swipe,bite,claw")
	end)

	it("pins the first upgrades offered for three seeds: who, what and which reel, in draw order", function()
		local function offered(seed: number): string
			local run = naturalPick(seed)
			local parts = {}
			for _, o in run.picks do
				table.insert(parts, `{o.type}:{o.unit}:{o.id}:{o.reel}`)
			end
			return table.concat(parts, " ")
		end
		-- pinned from the module as ported: a change here changes what every recorded run was offered
		expect(offered(3)).toBe("widen:3:mark:top add:1:opener:bot swap:2:taunt:top")
		expect(offered(4)).toBe("widen:1:claw:top add:3:steady:bot swap:2:pass:bot")
		expect(offered(8)).toBe("widen:3:revive:top add:2:net:bot swap:1:slow:bot")
	end)

	it("pays Hunter only against a marked foe, and a Skull in the line ends the chain", function()
		local _, bare = solo("swipe", "hunter", "strike", "all")
		expect(lost(bare, "foe", 1)).toBe(31) -- 0.8 x 1.15 x 34: no Mark, no bonus
		local _, ev = squad(
			{ "utility", "defense", "attack" },
			{ { "mend", "skull" }, { "skull", "skull" }, { "swipe", "skull" } }
		)
		local grades = findAll(ev, "grade")
		expect(#grades).toBe(2) -- the Skull does no QTE
		expect(grades[2].chain).toBe(0) -- and the Mend's 0.1 is gone
	end)

	it("lets Opener work again each round, and a special that strikes uses it up like a move", function()
		local run = lab({ "attack" })
		run.bags.attack = { "strike", "strike" }
		local pins = { pins = { { top = "swipe", bot = "opener" } } }
		expect(firstHit(playRound(run, pins), "foe", 1)).toBe(47) -- 0.8 x 1.5 x 1.15 x 34
		expect(firstHit(playRound(run, pins), "foe", 1)).toBe(47) -- the next round starts with nobody struck
		local two = lab({ "attack", "attack" }, nil, { power = { 100, 0 } })
		two.bags.attack = { "strike", "strike" }
		local ev = playRound(
			two,
			{ pins = { [2] = { top = "swipe", bot = "opener" } }, special = { [1] = 1 }, parry = "none" }
		)
		local hits = {}
		for _, e in ev do
			if e.t == "dmg" and e.side == "foe" then
				table.insert(hits, e.amount)
			end
		end
		expect(hits[1]).toBe(94) -- Flame Pounce
		expect(hits[2]).toBe(34) -- 0.8 x 1.1 (chain only) x 1.15 x 34: the special struck first, no Opener
	end)

	it("keeps the stronger of two marks and the longer of two taunts, and leaves no bleed on a corpse", function()
		local _, mark = cast("wolf", 1, "all", {
			prep = function(r)
				r.foe[1].st.mark = { turns = 1, bonus = 0.75 }
			end,
		})
		expect(find(mark, "status", { key = "mark", op = "set", side = "foe", unit = 1 }).value.bonus).toBe(0.75)
		local _, taunt = cast("rhino", 1, "all", {
			prep = function(r)
				r.me[1].st.taunt = 3
			end,
		})
		expect(find(taunt, "status", { key = "taunt", side = "me" }).value).toBe(3)
		local run, claw = solo("claw", "skull", "strike", "all", {
			prep = function(r)
				r.foe[1].hp = 5
			end,
		})
		expect(run.foe[1].down).toBe(true)
		expect(find(claw, "status", { key = "bleed" })).toBeNil()
		expect((next(run.foe[1].st))).toBeNil()
	end)

	it("cleanses an animal's bleed with the Owl's three specials, and Fortress Quake shields 22%", function()
		local bleeding = function(r: any)
			r.me[1].hp = 100
			r.me[1].st.bleed = { tick = 5, turns = 2 }
		end
		for level = 1, 3 do
			local run = cast("owl", level, "all", { prep = bleeding })
			expect(run.me[1].st.bleed).toBeNil()
		end
		local _, quake = cast("rhino", 3, "all")
		expect(find(quake, "status", { key = "shield", side = "me" }).value).toBe(275) -- 1000 x 0.22 x 1.25
	end)

	it("draws in a fixed order: a foe's move, then its card, then its target unless an animal taunts", function()
		local Rng = require("../src/shared/Rng")
		local top, bot = { "eclaw", "egore", "ebite" }, { "skull", "dbl", "fizzle", "amp3" }
		local function draws(state: number, count: number): { number }
			local out = {}
			for _ = 1, count do
				local x
				x, state = Rng.next(state)
				table.insert(out, x)
			end
			return out
		end
		local function after(state: number, count: number): number
			for _ = 1, count do
				local _, nextState = Rng.next(state)
				state = nextState
			end
			return state
		end
		-- a round of two fighters who play Skulls: the foe's turn follows the last input (the order)
		local function atFoe(reels: any, prep: ((any) -> ())?, seed: number?): (any, number)
			local run = lab({ "attack", "utility" }, reels, { seed = seed or 6 })
			playRound(run, { pins = { { top = "skull", bot = "skull" }, { top = "skull", bot = "skull" } } }, "order")
			if prep then
				prep(run)
			end
			local before = run.rng
			go(run, { t = "order", list = { 1, 2 } })
			return run, before
		end
		local run, before = atFoe({ top = top, bot = bot })
		local x = draws(before, 3)
		expect(run.phase).toBe("parry")
		expect(run.eb.move.id).toBe(top[math.floor(x[1] * #top) + 1])
		expect(run.eb.card.id).toBe(bot[math.floor(x[2] * #bot) + 1])
		expect(run.eb.primary).toBe(math.floor(x[3] * 2) + 1)
		expect(run.rng).toBe(after(before, 3))
		-- an animal that taunts is the target without a draw: two draws, not three
		local taunted, tBefore = atFoe({ top = top, bot = bot }, function(r)
			r.me[2].st.taunt = 1
		end)
		expect(taunted.eb.primary).toBe(2)
		expect(taunted.rng).toBe(after(tBefore, 2))
		-- a Skull move draws no target: its move and card, then the next round's two reel starts
		local skull, sBefore = atFoe({ top = { "skull" }, bot = bot })
		expect(skull.round).toBe(2)
		expect(skull.rng).toBe(after(sBefore, 2 + 2))
		-- a stunned foe draws nothing: only the next round's two reel starts
		local stunned, stBefore = atFoe({ top = top, bot = bot }, function(r)
			r.foe[1].st.stun = 1
		end)
		expect(stunned.round).toBe(2)
		expect(stunned.rng).toBe(after(stBefore, 2))
	end)

	it("ends whole runs on the same Rng state: no draw is added, dropped or reordered", function()
		-- pinned from the module as ported: a replay of a recorded run depends on every draw
		local a = W.new(W.DEFAULT_TEAM, 31)
		drive(a, BOTS[2], 5, 40)
		expect(a.rng).toBe(3856953543)
		expect(#a.log).toBe(132)
		local b = W.new(W.DEFAULT_TEAM, 7)
		drive(b, BOTS[1], 3, 40)
		expect(b.rng).toBe(2524118244)
		expect(#b.log).toBe(83)
		local c = W.new(W.DEFAULT_TEAM, 12, { foeDmg = 1.5 })
		drive(c, BOTS[3], 4, 40)
		expect(c.rng).toBe(1720061684)
		expect(#c.log).toBe(144)
	end)

	it(
		"never changes what it was given or shares: the team, the fights and the data are the same after runs",
		function()
			local team = {
				{ id = "a", class = "attack", hp = 100 },
				{ id = "b", class = "utility", hp = 90, power = 1.5, charge = 200 },
			}
			local function snapshot(): string
				return table.concat({
					flat(team),
					flat(W.DEFAULT_TEAM),
					flat(W.DEFAULT_FIGHTS),
					flat(W.REELS),
					flat(W.K),
					flat(W.CARD_POOL),
					flat(W.KIT_OF),
					flat(W.QTE_KINDS),
					flat(W.BASE_N),
				}, "\n")
			end
			local before = snapshot()
			for seed = 1, 3 do
				local run = W.new(team, seed, { foeHp = 1.5, foeDmg = 0.5 })
				drive(run, BOTS[2], seed, 30)
				local def = W.new(W.DEFAULT_TEAM, seed, { foeHp = 0.5 })
				drive(def, BOTS[3], seed, 30)
			end
			expect(snapshot() == before).toBe(true)
		end
	)
end)

---------------------------------------------------------------------------------------------------------------------
-- Bots
---------------------------------------------------------------------------------------------------------------------

type Stats = { name: string, won: number, runs: number, rounds: number, fights: number, damage: number, capped: number }
local SEEDS = 200
local cache: { Stats }? = nil
local function botStats(): { Stats }
	if cache then
		return cache
	end
	local out: { Stats } = {}
	for _, bot in BOTS do
		local st: Stats = { name = bot.name, won = 0, runs = SEEDS, rounds = 0, fights = 0, damage = 0, capped = 0 }
		for seed = 1, SEEDS do
			local o, run = playDefault(bot, seed)
			st.won += if o.won then 1 else 0
			st.rounds += o.rounds
			st.fights += o.fights
			st.damage += o.damage
			st.capped += if run.phase ~= "over" then 1 else 0
		end
		table.insert(out, st)
	end
	cache = out
	return out
end

describe("WheelDuelRules the stats' hooks (P8)", function()
	it("changes nothing for a fighter that does not use them: the same run, event for event", function()
		for seed = 1, 4 do
			local function game(explicit: boolean): string
				local team = {}
				for _, f in W.DEFAULT_TEAM do
					local c = table.clone(f)
					if explicit then
						c.guard, c.wide, c.gain, c.spare = 0, 1, 1, false
					end
					table.insert(team, c)
				end
				local run = W.new(team, seed)
				assert(run, "the team must make a run")
				return digest(drive(run, BOTS[2], seed, 12))
			end
			expect(game(true)).toBe(game(false))
		end
	end)

	it("shrugs off a share of a foe's hit with guard, and cuts a parried hit by more", function()
		local _, none = foeTurn("eclaw", "skull", 0, { index = 0 })
		expect(lost(none, "me", 1)).toBe(14)
		local _, half = foeTurn("eclaw", "skull", 0, { index = 0, guards = { 0.5 } })
		expect(lost(half, "me", 1)).toBe(7)
		-- a Miss's parry cuts nothing, guard or no (the grade is the parry, the guard only makes it count for more)
		expect(find(half, "parryResult").red).toBe(0)
		-- a Great parry, the fight's second index: 14 x 1.25 x (1 - 0.55 x 1.2) x (1 - 0.2) = 4.76
		local _, g = foeTurn("eclaw", "under", 2, { index = 1, guards = { 0.2 } })
		expect(near(find(g, "parryResult").red, 0.66)).toBeTruthy()
		expect(lost(g, "me", 1)).toBe(5)
		-- a Perfect parry is cut no further than the cap
		local _, p = foeTurn("eclaw", "under", 3, { index = 0, guards = { 0.8 } })
		expect(near(find(p, "parryResult").red, 0.95)).toBeTruthy()
		-- the guard of the animal that was struck counts, not that of the one beside it
		local _, beside =
			foeTurn("eclaw", "skull", 0, { index = 0, classes = { "attack", "defense" }, guards = { 0, 0.5 } })
		expect(lost(beside, "me", 1)).toBe(14)
	end)

	it("widens the windows of a fighter's own QTE and of its parry by its wide", function()
		local function windows(o: { [string]: any }): number
			local run = lab({ "attack" }, nil, o)
			run.bags.attack = { "strike" }
			playRound(run, { pins = { { top = "swipe", bot = "skull" } } }, "qte")
			return run.qte.wm
		end
		local function parryWindows(o: { [string]: any }): number
			local run = lab({ "attack" }, { top = { "eclaw" }, bot = { "skull" } }, o)
			playRound(run, { pins = { { top = "skull", bot = "skull" } } }, "parry")
			return run.qte.wm
		end
		expect(near(windows({ wides = { 1.5 } }) / windows({}), 1.5)).toBeTruthy()
		expect(near(parryWindows({ wides = { 1.25 } }) / parryWindows({}), 1.25)).toBeTruthy()
		expect(near(parryWindows({}), 1)).toBeTruthy()
	end)

	it("scales the power a fighter gains by its gain, the animal that was struck's too", function()
		local base = solo("swipe", "skull", "strike", "all", { parry = "none" })
		expect(base.me[1].pw).toBe(31)
		local twice, ev = solo("swipe", "skull", "strike", "all", { parry = "none", gains = { 2 } })
		expect(twice.me[1].pw).toBe(62) -- 9 x 2 and 22 x 2
		expect(findAll(ev, "power")[1].amount).toBe(18)
		local half = solo("swipe", "skull", "strike", "all", { parry = "none", gains = { 0.5 } })
		expect(half.me[1].pw).toBe(16) -- round(4.5) and 11
		-- a gain that is not a whole number rounds each gain to the nearest: 9 x 1.06 = 9.54 and 22 x 1.06 = 23.32
		local near1, ev1 = solo("swipe", "skull", "strike", "all", { parry = "none", gains = { 1.06 } })
		expect(findAll(ev1, "power")[1].amount).toBe(10)
		expect(near1.me[1].pw).toBe(33)
		local parried = foeTurn("eclaw", "under", 3, { gains = { 2 } })
		expect(parried.me[1].pw).toBe(44) -- (4 x 3 and 10) x 2, where it was 22
	end)

	it("gives the team a second redraw each round while a fighter with spare stands", function()
		local none = lab({ "attack", "defense" }, nil, {})
		expect(none.redraws).toBe(1)
		local run = lab({ "attack", "defense" }, nil, { spares = { false, true } })
		expect(run.redraws).toBe(2)
		go(run, { t = "stop", at = 0.2 })
		go(run, { t = "stop", at = 0.3 })
		go(run, { t = "redraw", which = "move" })
		expect(run.redraws).toBe(1)
		go(run, { t = "stop", at = 0.2 })
		expect(run.phase).toBe("landed") -- (a redraw is left, so the roll waits for a lock or another)
		go(run, { t = "redraw", which = "effect" })
		expect(run.redraws).toBe(0)
		-- a fighter that is down no longer gives it: the next round has the one
		local down = lab({ "attack", "defense" }, nil, { spares = { false, true } })
		down.me[2].down = true
		playRound(down, nil)
		expect(down.round >= 2).toBeTruthy()
		expect(down.redraws).toBe(1)
	end)

	it("reads the guard of the animal that is struck, for its parry and for every target of a spread", function()
		local two = { "attack", "attack" }
		-- a taunting animal takes the foe's hit, whatever the dice would pick; `g` is its guard and the other animal's is 0
		for who = 1, 2 do
			local function guards(g: number, h: number): { number }
				return if who == 1 then { g, h } else { h, g }
			end
			local function taunt(run: any)
				run.me[who].st.taunt = 2
			end
			local _, hit =
				foeTurn("eclaw", "skull", 0, { index = 0, classes = two, guards = guards(0.5, 0), prep = taunt })
			expect(lost(hit, "me", who)).toBe(7)
			expect(lost(hit, "me", 3 - who)).toBe(0)
			local _, plain =
				foeTurn("eclaw", "skull", 0, { index = 0, classes = two, guards = guards(0, 0.5), prep = taunt })
			expect(lost(plain, "me", who)).toBe(14)
			-- a Great parry (0.55) is cut by the struck animal's own guard: 0.55 x 1.5, and 0.55 with none
			local _, g =
				foeTurn("eclaw", "under", 2, { index = 1, classes = two, guards = guards(0.5, 0), prep = taunt })
			expect(find(g, "parryResult").grade).toBe("great")
			expect(near(find(g, "parryResult").red, 0.55 * 1.5)).toBeTruthy()
			local _, n =
				foeTurn("eclaw", "under", 2, { index = 1, classes = two, guards = guards(0, 0.5), prep = taunt })
			expect(near(find(n, "parryResult").red, 0.55)).toBeTruthy()
		end
		-- a Raking Sweep strikes both animals, each cut by its own guard whoever's parry it was
		for _, guards in { { 0, 0.5 }, { 0.5, 0 } } do
			for seed = 1, 3 do
				local _, sweep = foeTurn("eclaw", "amp3", 0, { index = 0, classes = two, guards = guards, seed = seed })
				local a, b = lost(sweep, "me", 1), lost(sweep, "me", 2)
				local more, less = math.max(a, b), math.min(a, b)
				expect(more > 0 and math.abs(more - 2 * less) <= 1).toBeTruthy()
				expect(if guards[1] == 0 then a > b else b > a).toBeTruthy()
			end
		end
	end)

	it("reads the wide of the animal whose QTE it is, and of the animal whose parry it is", function()
		local function own(o: { [string]: any }): { [number]: number }
			local run = lab({ "attack", "attack" }, nil, o)
			run.bags.attack = { "strike" }
			local seen: { [number]: number } = {}
			playRound(run, {
				pins = { { top = "swipe", bot = "skull" }, { top = "swipe", bot = "skull" } },
				parry = "all",
				beforeQte = function(r: any)
					if r.qte.parry ~= true then
						seen[r.qte.unit] = r.qte.wm
					end
				end,
			})
			return seen
		end
		local base, wide = own({}), own({ wides = { 1, 2 } })
		expect(base[1] ~= nil and base[2] ~= nil).toBeTruthy()
		expect(near(wide[1] / base[1], 1)).toBeTruthy()
		expect(near(wide[2] / base[2], 2)).toBeTruthy()
		local swapped = own({ wides = { 2, 1 } })
		expect(near(swapped[1] / base[1], 2)).toBeTruthy()
		expect(near(swapped[2] / base[2], 1)).toBeTruthy()
		-- the parry's: the animal that is hit (it taunts) is the one whose wide counts
		local function parryWm(o: { [string]: any }, who: number): number
			local run = lab({ "attack", "attack" }, { top = { "eclaw" }, bot = { "skull" } }, o)
			run.me[who].st.taunt = 2
			playRound(run, { pins = { { top = "skull", bot = "skull" }, { top = "skull", bot = "skull" } } }, "parry")
			return run.qte.wm
		end
		for who = 1, 2 do
			local plain = parryWm({}, who)
			expect(near(parryWm({ wides = if who == 1 then { 1.5, 1 } else { 1, 1.5 } }, who) / plain, 1.5)).toBeTruthy()
			expect(near(parryWm({ wides = if who == 1 then { 1, 1.5 } else { 1.5, 1 } }, who) / plain, 1)).toBeTruthy()
		end
	end)

	it("holds the stat limits at the numbers the notes give", function()
		local S = W.K.stat
		expect(S.GUARD_MAX).toBe(0.8)
		expect(S.PARRY_CAP).toBe(0.95)
		expect(S.WIDE_MAX).toBe(3)
		expect(S.GAIN_MIN).toBe(0.5)
		expect(S.GAIN_MAX).toBe(4)
	end)

	it("gives one extra redraw, not one for each animal with spare, and not one a downed animal's", function()
		local both = lab({ "attack", "defense", "utility" }, nil, { spares = { true, true, true } })
		expect(both.redraws).toBe(2)
		-- the round's bleed downs the only spare animal before the roll: that round has the one
		local foeless = { top = { "skull" }, bot = { "skull" } }
		local run = lab({ "attack", "defense" }, foeless, { spares = { false, true }, hps = { 1000, 4 } })
		expect(run.redraws).toBe(2)
		run.me[2].st.bleed = { tick = 5, turns = 2 }
		playRound(run, nil)
		expect(run.round).toBe(2)
		expect(run.me[2].down).toBe(true)
		expect(run.redraws).toBe(1)
		-- ...and a spare animal that stands keeps it
		local stands = lab({ "attack", "defense" }, foeless, { spares = { false, true }, hps = { 1000, 1000 } })
		stands.me[2].st.bleed = { tick = 5, turns = 2 }
		playRound(stands, nil)
		expect(stands.round).toBe(2)
		expect(stands.me[2].down).toBe(false)
		expect(stands.redraws).toBe(2)
	end)

	it("refuses a fighter whose numbers are out of range, and takes the limits themselves", function()
		local S = W.K.stat
		local bads = {
			{ guard = -0.01 },
			{ guard = S.GUARD_MAX + 0.01 },
			{ guard = 0 / 0 },
			{ wide = 0.99 },
			{ wide = S.WIDE_MAX + 0.01 },
			{ wide = math.huge },
			{ gain = S.GAIN_MIN - 0.01 },
			{ gain = S.GAIN_MAX + 0.01 },
			{ gain = 0 / 0 },
			{ spare = "yes" },
		}
		for _, bad in bads do
			local f: { [string]: any } = { id = "x", class = "attack", hp = 100 }
			for k, v in bad do
				f[k] = v
			end
			local run, why = W.new({ f :: any }, 1)
			expect(run).toBeNil()
			expect(why).toBe("fighter")
		end
		local at = {
			id = "x",
			class = "attack",
			hp = 100,
			guard = S.GUARD_MAX,
			wide = S.WIDE_MAX,
			gain = S.GAIN_MIN,
			spare = true,
		}
		expect(W.new({ at }, 1) ~= nil).toBeTruthy()
		at.wide, at.gain, at.guard, at.spare = 1, S.GAIN_MAX, 0, false
		expect(W.new({ at }, 1) ~= nil).toBeTruthy()
	end)
end)

describe("WheelDuelRules the health carried into a fight (P10)", function()
	it("changes nothing for a fighter that starts at its full health: the same run, event for event", function()
		for seed = 1, 4 do
			local function game(explicit: boolean): (string, number)
				local team = {}
				for _, f in W.DEFAULT_TEAM do
					local c = table.clone(f)
					if explicit then
						c.have = c.hp
					end
					table.insert(team, c)
				end
				local run = W.new(team, seed)
				assert(run, "the team must make a run")
				return digest(drive(run, BOTS[2], seed, 12)), run.rng
			end
			local a, ra = game(true)
			local b, rb = game(false)
			expect(a).toBe(b)
			expect(ra).toBe(rb)
		end
	end)

	it("starts a fighter hurt without shrinking it: `have` is the health, `hp` the most", function()
		local run = lab({ "attack", "defense" }, nil, { hp = 100, haves = { 30, 100 } })
		expect(run.me[1].hp).toBe(30)
		expect(run.me[1].maxHp).toBe(100)
		expect(run.me[2].hp).toBe(100)
		expect(run.me[2].down).toBe(false)
		-- it takes a hit as a whole animal does, and a heal stops at the most, not at where it began
		local _, ev = foeTurn("eclaw", "skull", 0, { index = 0, hp = 100, haves = { 30 } })
		expect(lost(ev, "me", 1)).toBe(14)
		local _, mend = solo("mend", "skull", "echo", "all", { class = "utility", hp = 100, haves = { 95 } })
		expect(healed(mend, 1)).toBe(5) -- a Perfect Mend is 23, and 5 is all that fits
		local _, low = solo("mend", "skull", "echo", "all", { class = "utility", hp = 100, haves = { 10 } })
		expect(healed(low, 1)).toBe(23) -- (the same 23 as when prep set the health by hand)
	end)

	it("lets a fighter that starts on its last hit point be knocked out, and counts it", function()
		local run, ev = foeTurn("eclaw", "skull", 0, { index = 0, hp = 100, haves = { 1 } })
		expect(run.me[1].down).toBe(true)
		expect(lost(ev, "me", 1) > 0).toBeTruthy()
		expect(run.stats.fell).toBe(1)
	end)

	it("refuses a start that is no health, more than the most, or not a number, and takes the limits", function()
		local bads: { any } = { 0, -1, 100.01, 1e9, 0 / 0, math.huge, -math.huge, "50", true }
		for _, bad in bads do
			local run, why = W.new({ { id = "x", class = "attack", hp = 100, have = bad } :: any }, 1)
			expect(run).toBeNil()
			expect(why).toBe("fighter")
		end
		local one = W.new({ { id = "x", class = "attack", hp = 100, have = 1e-9 } }, 1)
		expect(one ~= nil and one.me[1].hp == 1e-9).toBeTruthy()
		local full = W.new({ { id = "x", class = "attack", hp = 100, have = 100 } }, 1)
		expect(full ~= nil and full.me[1].hp == 100).toBeTruthy()
		-- one fighter's bad start refuses the team
		local team: { any } = {
			{ id = "a", class = "attack", hp = 100 },
			{ id = "b", class = "defense", hp = 100, have = 0 },
		}
		local run, why = W.new(team, 1)
		expect(run).toBeNil()
		expect(why).toBe("fighter")
	end)

	it("replays a run from carried health, the log and the start alone", function()
		local team = {}
		for i, f in W.DEFAULT_TEAM do
			local c = table.clone(f)
			c.have = math.max(1, math.floor(c.hp * math.min(1, 0.3 + 0.2 * i)))
			table.insert(team, c)
		end
		local a = W.new(team, 7)
		assert(a, "a run")
		drive(a, BOTS[2], 7, 12)
		local b = W.replay(team, 7, nil, a.log)
		expect(b ~= nil and b.rng == a.rng and b.round == a.round and b.phase == a.phase).toBeTruthy()
		for i, u in a.me do
			expect((b :: any).me[i].hp).toBe(u.hp)
		end
		-- (the start itself: a replay that dropped `have` would begin whole, and the end alone may not show it)
		local r0 = W.replay(team, 7, nil, {}) :: any
		assert(r0, "a replay of nothing is the start")
		for i, f in team do
			expect(r0.me[i].hp).toBe(f.have)
		end
		expect(r0.me[1].hp < r0.me[1].maxHp).toBeTruthy()
	end)
end)

describe("WheelDuelRules the run's stats for the stars (P9)", function()
	it("counts the beats a fight asks of the player, its own QTEs' and its parries', and the ones landed", function()
		local run, ev = solo("swipe", "skull", "strike", "all", { parry = "all" })
		local grade, parry = find(ev, "grade"), find(ev, "parryResult")
		expect(grade.hits).toBe(grade.n)
		expect(run.stats.qtes).toBe(grade.n + parry.n)
		expect(run.stats.landed).toBe(grade.hits + parry.hits)
		local half, hev = solo("swipe", "under", "strike", 1, { parry = "none" }) -- (one beat of several landed)
		local g, p = find(hev, "grade"), find(hev, "parryResult")
		expect(g.n > 1 and g.hits == 1 and p.hits == 0).toBeTruthy()
		expect(half.stats.qtes).toBe(g.n + p.n)
		expect(half.stats.landed).toBe(1)
		local missed = solo("swipe", "skull", "strike", "none", { parry = "none" })
		expect(missed.stats.landed).toBe(0)
		expect(missed.stats.qtes > 0).toBeTruthy()
	end)

	it("counts what was pressed, not what a Safety Net saves", function()
		local run, ev = solo("swipe", "net", "strike", "none", { parry = "none" })
		expect(find(ev, "grade").grade).toBe("good") -- (the Net lifted a Miss)
		expect(find(ev, "grade").net).toBe(true)
		expect(run.stats.landed).toBe(0)
	end)

	it("counts each knock-out of the player's side once, and none for a foe", function()
		local win, winEv = solo("swipe", "skull", "strike", "all", { foeHp = 1 })
		local killed = false
		for _, e in winEv do
			killed = killed or (e.t == "dmg" and e.side == "foe" and e.ko == true)
		end
		expect(killed).toBe(true) -- (a foe went down in this play)
		expect(win.stats.fell).toBe(0)
		local run, ev = foeTurn("eclaw", "skull", 0, { index = 0, hp = 1 })
		expect(lost(ev, "me", 1) > 0 and run.me[1].down).toBe(true)
		expect(run.stats.fell).toBe(1)
		local two, evs = foeTurn("eclaw", "amp3", 0, { index = 0, hp = 1, classes = { "attack", "attack", "attack" } })
		local kos = 0
		for _, e in evs do
			if e.t == "dmg" and e.side == "me" and e.ko then
				kos += 1
			end
		end
		expect(two.stats.fell).toBe(kos)
		expect(kos >= 2).toBeTruthy()
		local fine = foeTurn("eclaw", "skull", 3, { index = 0 })
		expect(fine.stats.fell).toBe(0)
	end)
end)

describe("WheelDuelRules bots", function()
	it("has a perfect bot that wins every one of 30 seeds", function()
		for seed = 1, 30 do
			local o = playDefault(BOTS[1], seed)
			expect(o.won).toBe(true)
			expect(o.fights).toBe(3)
		end
	end)

	it("has a bot that lands a quarter of its QTEs and wins some of 30 seeds but not all", function()
		local won = 0
		for seed = 1, 30 do
			won += if playDefault(BOTS[4], seed).won then 1 else 0
		end
		expect(won > 0).toBe(true)
		expect(won < 30).toBe(true)
	end)

	it("has a bot that lands nothing and loses every one of 30 seeds", function()
		for seed = 1, 30 do
			local o, run = playDefault(BOTS[#BOTS], seed)
			expect(o.won).toBe(false)
			expect(run.result).toBe("lost")
		end
	end)

	it(
		"wins less as it lands less: the win rate never rises from the perfect bot to the one that lands nothing",
		function()
			local stats = botStats()
			for i = 2, #stats do
				expect(stats[i].won <= stats[i - 1].won).toBeTruthy()
			end
			expect(stats[1].won).toBe(SEEDS)
			expect(stats[#stats].won).toBe(0)
			-- and it costs more health: the damage taken never falls either
			for i = 2, #stats do
				expect(stats[i].damage >= stats[i - 1].damage).toBeTruthy()
			end
		end
	)

	it("plays the same game for the same seed", function()
		for _, bot in BOTS do
			local a, b = playDefault(bot, 11), playDefault(bot, 11)
			expect(a.won).toBe(b.won)
			expect(a.rounds).toBe(b.rounds)
			expect(a.damage).toBe(b.damage)
		end
	end)

	it("prints the bots' numbers", function()
		local stats = botStats()
		local lines = {
			`WheelDuelRules bots, default team and three fights, {SEEDS} seeds each`,
			"bot        win rate   rounds/fight   damage taken/run   gave up",
		}
		for _, st in stats do
			table.insert(
				lines,
				string.format(
					"%-10s %7.1f%% %14.2f %18.1f %9d",
					st.name,
					100 * st.won / st.runs,
					st.rounds / st.fights,
					st.damage / st.runs,
					st.capped
				)
			)
		end
		print(table.concat(lines, "\n"))
		expect(#lines).toBe(2 + #BOTS)
	end)
end)

describe("WheelDuelRules a fighter's own effect reel (P11a)", function()
	local function whyNot(bot: any): string?
		local run, why = W.new({ { id = "a", class = "attack", hp = 10, bot = bot } }, 1)
		expect(run).toBeNil()
		return why
	end

	it("changes nothing for a fighter whose own reel is its kit's: the same run, event for event", function()
		for seed = 1, 3 do
			local function game(explicit: boolean): (string, number)
				local team = {}
				for _, f in W.DEFAULT_TEAM do
					local c = table.clone(f)
					if explicit then
						c.bot = table.clone(W.REELS[c.kit or W.KIT_OF[c.class]].bot)
					end
					table.insert(team, c)
				end
				local run = W.new(team, seed)
				assert(run, "the team must make a run")
				return digest(drive(run, BOTS[2], seed, 12)), run.rng
			end
			local a, ra = game(true)
			local b, rb = game(false)
			expect(a).toBe(b)
			expect(ra).toBe(rb)
		end
	end)

	it("gives a fighter the reel it brings, as a copy, and the others their kit's", function()
		local own = { "amp3", "dbl", "fizzle", "skull" }
		local run = lab({ "attack", "utility" }, nil, { bots = { own } })
		expect(flat(run.me[1].bot)).toBe(flat(own))
		own[1] = "pass" -- (the run does not follow the table it was given)
		expect(run.me[1].bot[1]).toBe("amp3")
		expect(flat(run.me[2].bot)).toBe(flat(W.REELS.owl.bot))
		expect(flat(run.me[1].top)).toBe(flat(W.REELS.tiger.top)) -- (the move reel is the kit's)
	end)

	it("takes a reel of one slot up to EFFECT_MAX, and a card that is already on a base reel twice", function()
		local full = {}
		for i = 1, K.reel.EFFECT_MAX do
			full[i] = W.CARD_POOL[i]
		end
		local run = W.new({ { id = "a", class = "attack", hp = 10, bot = full } }, 1)
		expect(run ~= nil).toBe(true)
		expect(#run.me[1].bot).toBe(K.reel.EFFECT_MAX)
		expect(W.new({ { id = "a", class = "attack", hp = 10, bot = { "amp3", "amp3", "amp3" } } }, 1) ~= nil).toBe(
			true
		)
	end)

	it("refuses a reel that is empty, too long, not a list, or holds a card a reel may not", function()
		local long = {}
		for i = 1, K.reel.EFFECT_MAX + 1 do
			long[i] = "dbl"
		end
		expect(whyNot({})).toBe("fighter")
		expect(whyNot(long)).toBe("fighter")
		expect(whyNot("amp3")).toBe("fighter")
		expect(whyNot(5)).toBe("fighter")
		expect(whyNot({ "pw1" })).toBe("fighter") -- (a special's card is never on a reel)
		expect(whyNot({ "nope" })).toBe("fighter")
		expect(whyNot({ "swipe" })).toBe("fighter") -- (a move is not an effect card)
		expect(whyNot({ 5 })).toBe("fighter")
		local keyed: any = { "amp3" }
		keyed.x = "dbl"
		expect(whyNot(keyed)).toBe("fighter") -- (a table with a key that is not a slot)
		expect(whyNot({ "amp3", nil, "dbl" })).toBe("fighter")
		local both: any = { "amp3", nil, "dbl" } -- (a hole and a stray key together: the count and the border can agree)
		both.x = "pass"
		expect(whyNot(both)).toBe("fighter")
		local far: any = { "amp3", "dbl", "half" } -- (a slot past the end, with the end's own hole)
		far[5] = "pass"
		expect(whyNot(far)).toBe("fighter")
	end)

	it("plays with the reel it was given: the same seed and bot over another reel is another game", function()
		local function game(bot: { string }): string
			local run = W.new({ { id = "a", class = "attack", hp = 1000, bot = bot } }, 3, {
				fights = { { name = "F", foes = { { id = "x", hp = 100000 } }, top = { "skull" }, bot = { "skull" } } },
			})
			assert(run, "the team must make a run")
			return digest(drive(run, BOTS[1], 3, 6))
		end
		expect(game({ "dbl" }) ~= game({ "skull" })).toBe(true)
		expect(game({ "dbl" })).toBe(game({ "dbl" }))
	end)
end)

describe("WheelDuelRules the redraws option (P12)", function()
	it("gives the team K.reel.REDRAWS a round when it is not given, and when it is given as that", function()
		for _, opts in { {}, { redraws = W.K.reel.REDRAWS } } do
			local run = W.new(W.DEFAULT_TEAM, 3, opts)
			assert(run, "the default team must make a run")
			expect(run.redraws).toBe(W.K.reel.REDRAWS)
		end
	end)

	it("with none, locks every roll by itself, in every round", function()
		local run = W.new(W.DEFAULT_TEAM, 3, { redraws = 0 })
		assert(run, "the default team must make a run")
		expect(run.redraws).toBe(0)
		local first = run.cur.unit
		go(run, { t = "stop", at = 0.2 })
		go(run, { t = "stop", at = 0.3 })
		expect(run.cur.unit ~= first).toBe(true) -- the roll locked by itself: the next fighter has begun
		expect(run.phase).toBe("spin")
		-- a bot plays on through the fights, and after no step of it, in any round, has the team a redraw
		local rnd, starts = dice(3), 0
		for _ = 1, 20000 do
			if run.phase == "over" or run.round > 6 then
				break
			end
			for _, e in go(run, botInput(run, BOTS[1], rnd)) do
				starts += if e.t == "roundStart" then 1 else 0
			end
			expect(run.redraws).toBe(0)
		end
		expect(starts >= 3 and run.fight >= 2).toBe(true)
	end)

	it("leaves the stamina stat's second redraw to the fighter that has it", function()
		local team = {}
		for i, f in W.DEFAULT_TEAM do
			local c = table.clone(f)
			c.spare = i == 1
			table.insert(team, c)
		end
		local run = W.new(team, 3, { redraws = 0 })
		assert(run, "the team must make a run")
		expect(run.redraws).toBe(1) -- (the Drought bounty takes `spare` off its fighters as well)
	end)

	it("refuses an amount that is not a whole number from none to K.reel.REDRAWS", function()
		for _, bad in { -1, W.K.reel.REDRAWS + 1, 0.5, 0 / 0, math.huge, "0", true, false } do
			local run, why = W.new(W.DEFAULT_TEAM, 3, { redraws = bad :: any })
			expect(run).toBeNil()
			expect(why).toBe("options")
		end
	end)
end)

describe("WheelDuelRules the QTE assist option (decision 18, P14b)", function()
	local MORE = { top = { "eclaw" }, bot = { "half" } } -- (a foe that strikes every round, so there is a parry)

	it("is off unless it is given, and refuses anything but a boolean", function()
		local plain = W.new(W.DEFAULT_TEAM, 3, {})
		assert(plain, "the default team must make a run")
		expect(plain.assist).toBe(false)
		local on = W.new(W.DEFAULT_TEAM, 3, { assist = true })
		assert(on, "the default team must make a run")
		expect(on.assist).toBe(true)
		local off = W.new(W.DEFAULT_TEAM, 3, { assist = false })
		assert(off, "the default team must make a run")
		expect(off.assist).toBe(false)
		for _, bad in { "yes", 1, 0, {} } :: { any } do
			local run, why = W.new(W.DEFAULT_TEAM, 3, { assist = bad } :: any)
			expect(run).toBeNil()
			expect(why).toBe("options")
		end
	end)

	it("widens the person's first QTE by K.qte.ASSIST_WM and changes nothing else about it", function()
		expect(W.K.qte.ASSIST_WM).toBe(1.5) -- (half again: the proposal in decision 0199, P14a, for the owner to change)
		for seed = 1, 6 do
			local a = lab({ "attack", "utility" }, MORE, { seed = seed })
			local b = lab({ "attack", "utility" }, MORE, { seed = seed, assist = true })
			playRound(a, nil, "qte")
			playRound(b, nil, "qte")
			expect(a.phase).toBe("qte")
			expect(b.phase).toBe("qte")
			expect(b.qte.wm).toBe(a.qte.wm * W.K.qte.ASSIST_WM)
			expect(b.qte.kind).toBe(a.qte.kind)
			expect(b.qte.n).toBe(a.qte.n)
			expect(b.qte.sl).toBe(a.qte.sl)
			expect(b.qte.unit).toBe(a.qte.unit)
		end
	end)

	it("takes the floor first: a window the floor holds is widened from the floor", function()
		local pin = { pins = { { top = "bite", bot = "amp3" } } } -- (a narrow move with a scaled amp: under the floor)
		local a = lab({ "attack" }, MORE, {})
		local b = lab({ "attack" }, MORE, { assist = true })
		playRound(a, pin, "qte")
		playRound(b, pin, "qte")
		expect(a.qte.wm).toBe(W.K.qte.WM_FLOOR)
		expect(b.qte.wm).toBe(W.K.qte.WM_FLOOR * W.K.qte.ASSIST_WM)
	end)

	it("widens the parry too, and the same run reaches the same parry without it", function()
		for seed = 1, 6 do
			local a = lab({ "attack", "defense" }, MORE, { seed = seed })
			local b = lab({ "attack", "defense" }, MORE, { seed = seed, assist = true })
			playRound(a, nil, "parry")
			playRound(b, nil, "parry")
			expect(a.phase).toBe("parry")
			expect(b.phase).toBe("parry")
			expect(b.qte.wm).toBe(a.qte.wm * W.K.qte.ASSIST_WM)
			expect(b.qte.foe).toBe(a.qte.foe)
			expect(b.qte.n).toBe(a.qte.n)
		end
	end)
end)
