--!strict
-- WheelShow (decision 0199, P5): the fighters a team makes (at v5's numbers, or by its animals' real stats, P8), the bot's whole runs, a beat for every
-- event, and the screen's display copy of health, down and power staying equal to the run it follows.
local T = require("./framework")
local W = require("../src/shared/WheelDuelRules")
local WheelShow = require("../src/shared/WheelShow")
local StationConfig = require("../src/shared/StationConfig")

local describe, it, expect = T.describe, T.it, T.expect

local function dice(seed: number): () -> number
	local x = seed * 7919 + 1
	return function()
		x = (x * 48271) % 2147483647
		return x / 2147483647
	end
end

-- The first species of a role, as an animal the team can hold.
local function owned(role: string): any
	for _, sp in StationConfig.SPECIES do
		if sp.role == role then
			return { s = sp.id }
		end
	end
	error(`no species of role {role}`)
end

local function team(roles: { string }): { any }
	local out = {}
	for _, r in roles do
		table.insert(out, owned(r))
	end
	return out
end

local FOE_IDS = { "shadow_knight", "shadow_archer", "heavy_knight" }
-- A list of fighters as one string, every number they carry.
local function flat(list: { any }): string
	local out = {}
	for _, f in list do
		table.insert(out, `{f.id}/{f.class}/{f.hp}/{f.power}/{f.charge}/{f.guard}/{f.wide}/{f.gain}/{f.spare}/{f.kit}`)
	end
	return table.concat(out, ";")
end

local function foes(n: number, boss: boolean): { { id: string, boss: boolean? } }
	local out = {}
	for i = 1, n do
		table.insert(out, { id = FOE_IDS[i], boss = if boss and i == 1 then true else nil })
	end
	return out
end

-- A run of a sheet and the bot playing it to the end, with every batch of events handed to `each` (the opening first).
local function play(
	sheet: WheelShow.Sheet,
	seed: number,
	policy: WheelShow.Policy,
	each: (run: any, batch: { any }) -> ()
)
	local run = W.new(sheet.fighters, seed, { fights = { sheet.fight } })
	assert(run, "the sheet must make a run")
	local rnd = dice(seed)
	each(run, run.opening)
	for _ = 1, 5000 do
		if run.phase == "over" or run.round > 60 then
			return
		end
		local ok, ev = W.apply(run, WheelShow.bot(run, policy, rnd))
		assert(ok, "the bot's input was refused")
		each(run, ev)
	end
	error("a run does not end")
end

local POLICIES: { WheelShow.Policy } = { { hit = 1, aim = 1 }, { hit = 0.7, aim = 0.5 }, { hit = 0.3, aim = 0.2 } }

describe("WheelShow.setup", function()
	it("makes a run of one to four animals against one to three foes, with or without a boss", function()
		local roles = { "attack", "defense", "utility", "titan" }
		for n = 1, 4 do
			local mine = {}
			for i = 1, n do
				mine[i] = roles[i]
			end
			for f = 1, 3 do
				for _, boss in { false, true } do
					local sheet = WheelShow.setup(team(mine), if n == 4 then 4 else nil, foes(f, boss))
					expect(#sheet.fighters).toBe(n)
					local run, why = W.new(sheet.fighters, 1, { fights = { sheet.fight } })
					expect(run ~= nil).toBeTruthy()
					expect(why).toBeNil()
					expect(#run.foe).toBe(f)
				end
			end
		end
	end)

	it("gives v5's health by class and counts a Titan as an attacker", function()
		local sheet = WheelShow.setup(team({ "attack", "defense", "utility", "titan" }), 4, foes(1, false))
		local classes, hp = {}, {}
		for i, f in sheet.fighters do
			classes[i], hp[i] = f.class, f.hp
		end
		expect(table.concat(classes, ",")).toBe("attack,defense,utility,attack")
		expect(table.concat(hp, ",")).toBe("100,140,90,100")
	end)

	it("gives an animal its own numbers from its stats (WheelStats), and v5's from the reference ones", function()
		local WheelStats = require("../src/shared/WheelStats")
		local sp = StationConfig.SPECIES[1]
		local levels = { speed = 40, strength = 60, stamina = 70, mana = 30, health = 50, defence = 20 }
		local a: any = {
			s = sp.id,
			stats = table.clone(sp.stats),
			trained = levels,
			camp = { attack = 120, health = 130, charge = 140 },
		}
		local n = WheelStats.of(a)
		local f = WheelShow.setup({ a }, nil, foes(1, false)).fighters[1]
		expect(f.hp).toBe(math.round(100 * n.hp))
		expect(f.power).toBe(n.power)
		expect(f.charge).toBe(n.charge)
		expect(f.guard).toBe(n.guard)
		expect(f.wide).toBe(n.wide)
		expect(f.gain).toBe(n.gain)
		expect(f.spare).toBe(n.spare)
		expect(n.spare and n.charge > 0 and n.guard > 0 and n.wide > 1 and n.gain > 1).toBeTruthy() -- (a case that tests them all)
		-- health rounds to the nearest: a stat of 11 makes 100 x 0.4171 = 41.71, which is 42 (not 41, nor 41.71)
		local small: any =
			{ s = sp.id, stats = { speed = 0, strength = 25, stamina = 0, mana = 0, health = 11, defence = 0 } }
		local exact = 100 * WheelStats.of(small).hp
		expect(exact - math.floor(exact) > 0.5).toBeTruthy()
		expect(WheelShow.setup({ small }, nil, foes(1, false)).fighters[1].hp).toBe(math.floor(exact) + 1)
		local plain = WheelShow.setup(team({ "attack" }), nil, foes(1, false)).fighters[1]
		expect(plain.power).toBe(1)
		expect(plain.charge).toBe(0)
		expect(plain.guard).toBe(0)
		expect(plain.wide).toBe(1)
		expect(plain.gain).toBe(1)
		expect(plain.spare).toBe(false)
	end)

	it("makes the same fighters for a campaign fight as for the stage: setup's own", function()
		for _, classes in
			{ { "attack" }, { "attack", "defense", "utility" }, { "attack", "attack", "utility", "defense" } }
		do
			local t = team(classes)
			expect(flat(WheelShow.fighters(t, #t))).toBe(flat(WheelShow.setup(t, #t, foes(1, false)).fighters))
			expect(flat(WheelShow.fighters(t, nil))).toBe(flat(WheelShow.setup(t, nil, foes(1, false)).fighters))
		end
	end)

	it("lets two attackers differ, as v5's do", function()
		local sheet = WheelShow.setup(team({ "attack", "attack", "attack" }), nil, foes(1, false))
		expect(sheet.fighters[1].kit).toBe("tiger")
		expect(sheet.fighters[2].kit).toBe("wolf")
		expect(sheet.fighters[3].kit).toBe("tiger")
	end)

	it("takes the outer ring's grunts, or the captain's fight for a boss", function()
		local ring = WheelShow.setup(team({ "attack" }), nil, foes(3, false))
		expect(ring.fight.name).toBe(W.DEFAULT_FIGHTS[1].name)
		expect(ring.fight.index).toBe(0)
		for _, f in ring.fight.foes do
			expect(f.hp).toBe(60)
		end
		local cap = WheelShow.setup(team({ "attack" }), nil, foes(3, true))
		expect(cap.fight.name).toBe(W.DEFAULT_FIGHTS[3].name)
		expect(cap.fight.index).toBe(2)
		expect(table.concat(cap.fight.top, ",")).toBe(table.concat(W.DEFAULT_FIGHTS[3].top, ","))
		expect(cap.fight.foes[1].hp).toBe(260)
		expect(cap.fight.foes[1].boss).toBe(true)
		expect(cap.fight.foes[2].hp).toBe(90)
		expect(cap.fight.foes[1].name).toBe("Shadow Knight")
	end)

	it("copies the fight's reels, so one run can not change the next", function()
		local a = WheelShow.setup(team({ "attack" }), nil, foes(1, false))
		table.insert(a.fight.top, "swipe")
		expect(#a.fight.top).toBe(#W.DEFAULT_FIGHTS[1].top + 1)
		local b = WheelShow.setup(team({ "attack" }), nil, foes(1, false))
		expect(#b.fight.top).toBe(#W.DEFAULT_FIGHTS[1].top)
	end)
end)

describe("WheelShow for a person's screens", function()
	local K = W.K

	it("keeps a tap inside what the rules accept, so a screen never sends a refused one", function()
		expect(WheelShow.tapAt(0, { tapAt = 0 })).toBe(K.reel.TAP_GUARD)
		expect(WheelShow.tapAt(0.2, { tapAt = 0.9 })).toBe(0.9)
		expect(WheelShow.tapAt(5, { tapAt = 0.9 })).toBe(5)
		expect(WheelShow.tapAt(1e9, { tapAt = 0 }) < K.reel.MAX_T).toBeTruthy()
		-- whole runs played with taps that come too early, every one accepted
		for seed = 1, 10 do
			local sheet = WheelShow.setup(team({ "attack", "defense", "utility" }), nil, foes(2, false))
			local run = W.new(sheet.fighters, seed, { fights = { sheet.fight } })
			assert(run, "the sheet must make a run")
			local rnd = dice(seed)
			for _ = 1, 3000 do
				if run.phase == "over" or run.round > 60 then
					break
				end
				local input = WheelShow.bot(run, POLICIES[2], rnd)
				if input.t == "stop" then
					input = { t = "stop", at = WheelShow.tapAt(rnd() * 0.4, run) } -- (0 to 0.4 s: often under the guard)
				end
				local ok, ev = W.apply(run, input)
				expect(ok).toBe(true)
				expect(ev[1] ~= nil).toBeTruthy()
			end
		end
	end)

	it("settles a tapped reel on the card the rules say it lands on", function()
		local sheet = WheelShow.setup(team({ "attack", "defense", "utility" }), nil, foes(1, false))
		for seed = 1, 30 do
			local run = W.new(sheet.fighters, seed, { fights = { sheet.fight } })
			assert(run, "the sheet must make a run")
			local rnd = dice(seed)
			while run.phase ~= "spin" and run.phase ~= "over" do
				W.apply(run, WheelShow.bot(run, POLICIES[1], rnd))
			end
			for _, slot in { "move", "effect" } do
				local reel = run.reels[slot]
				if reel.state == "spin" then
					local at = WheelShow.tapAt(rnd() * 2, run)
					local card, tgt = W.landAt(run, slot, at)
					local from = reel.pos0 + reel.speed * at
					local last = from
					for k = 0, 40 do
						local pos = WheelShow.slide(from, tgt, reel.speed, k * 0.05)
						expect(pos >= last - 1e-9).toBeTruthy() -- (it never goes back)
						expect(pos <= tgt + 1e-9).toBeTruthy()
						last = pos
					end
					local at_end, done =
						WheelShow.slide(from, tgt, reel.speed, WheelShow.slideTime(from, tgt, reel.speed))
					expect(done).toBe(true)
					expect(at_end).toBe(tgt)
					expect(WheelShow.slotId(reel.ids, tgt)).toBe(card)
				end
			end
		end
	end)

	it("finds a card on a slot below zero, and draws the far ones smaller and fainter", function()
		expect(WheelShow.slotId({ "a", "b", "c" }, 0)).toBe("a")
		expect(WheelShow.slotId({ "a", "b", "c" }, -1)).toBe("c")
		expect(WheelShow.slotId({ "a", "b", "c" }, 7)).toBe("b")
		local s0, a0 = WheelShow.cardLook(0)
		local s3, a3 = WheelShow.cardLook(3)
		expect(s0 > s3 and a0 > a3).toBeTruthy()
		local s9, a9 = WheelShow.cardLook(-9)
		expect(s9).toBe(0.6)
		expect(a9).toBe(0.3)
	end)

	it(
		"carries the sizing to the rules' options, the assist and the lesson with it, and nothing when there is none",
		function()
			local fight = W.DEFAULT_FIGHTS[1]
			local o = WheelShow.options(fight, { foeHp = 2, foeDmg = 3, redraws = 0, lesson = true, assist = true })
			expect(o.foeHp).toBe(2)
			expect(o.foeDmg).toBe(3)
			expect(o.redraws).toBe(0)
			expect(o.lesson).toBe(true)
			expect(o.assist).toBe(true)
			local none = WheelShow.options(fight, nil)
			expect(none.assist).toBeNil()
			expect(none.lesson).toBeNil()
			expect(#(none.fights :: { any })).toBe(1)
		end
	)

	it("reads a swipe as the direction of its bigger axis, and a small move as a tap", function()
		local min = 26
		expect(WheelShow.swipe(40, 0, min)).toBe("R")
		expect(WheelShow.swipe(-40, 0, min)).toBe("L")
		expect(WheelShow.swipe(0, 40, min)).toBe("D") -- (screen y grows downward)
		expect(WheelShow.swipe(0, -40, min)).toBe("U")
		expect(WheelShow.swipe(26, 0, min)).toBeNil() -- (the distance itself is not a swipe: more than it is)
		expect(WheelShow.swipe(0, -26, min)).toBeNil()
		expect(WheelShow.swipe(27, 0, min)).toBe("R")
		expect(WheelShow.swipe(0, 27, min)).toBe("D")
		expect(WheelShow.swipe(0, 0, min)).toBeNil()
		expect(WheelShow.swipe(20, -20, min)).toBeNil() -- (both axes inside it)
		expect(WheelShow.swipe(30, -27, min)).toBe("R") -- (the bigger axis wins, whichever the sign)
		expect(WheelShow.swipe(-27, 30, min)).toBe("D")
		expect(WheelShow.swipe(-30, 27, min)).toBe("L")
		expect(WheelShow.swipe(27, -30, min)).toBe("U")
		expect(WheelShow.swipe(30, 30, min)).toBe("D") -- (a tie goes to the vertical, as the box always did)
		expect(WheelShow.swipe(-30, -30, min)).toBe("U")
		expect(WheelShow.swipe(30, 5, 0)).toBe("R") -- (any other distance)
		expect(WheelShow.swipe(5, 5, 100)).toBeNil()
	end)

	it("is calm for the player's own setting or the system's reduced motion, and for nothing else", function()
		expect(WheelShow.calm(nil, nil)).toBe(false) -- (the profile has not arrived)
		expect(WheelShow.calm(nil, false)).toBe(false)
		expect(WheelShow.calm({}, false)).toBe(false)
		expect(WheelShow.calm({ calm = false }, false)).toBe(false)
		expect(WheelShow.calm({ calm = true }, false)).toBe(true)
		expect(WheelShow.calm({ calm = true }, nil)).toBe(true)
		expect(WheelShow.calm(nil, true)).toBe(true) -- (the system's, as the camera always honoured it)
		expect(WheelShow.calm({ calm = false }, true)).toBe(true)
		expect(WheelShow.calm({ calm = true }, true)).toBe(true)
		expect(WheelShow.calm({ calm = "yes" :: any }, false)).toBe(false) -- (only a true)
		expect(WheelShow.calm({ calm = 1 :: any }, "yes" :: any)).toBe(false)
	end)

	it("walks a list a step at a time for a pad, round the ends", function()
		expect(WheelShow.cycle(nil, 1, 4)).toBe(1) -- (nothing chosen: the first going on, the last going back)
		expect(WheelShow.cycle(nil, -1, 4)).toBe(4)
		expect(WheelShow.cycle(1, 1, 4)).toBe(2)
		expect(WheelShow.cycle(4, 1, 4)).toBe(1)
		expect(WheelShow.cycle(1, -1, 4)).toBe(4)
		expect(WheelShow.cycle(3, -1, 4)).toBe(2)
		expect(WheelShow.cycle(1, 1, 1)).toBe(1) -- (one entry: it stays)
		expect(WheelShow.cycle(1, -1, 1)).toBe(1)
		expect(WheelShow.cycle(5, 1, 4)).toBe(1) -- (a stale index is held to the list: 5 is the last, going on wraps to the first)
		expect(WheelShow.cycle(0, -1, 4)).toBe(4) -- (and 0 is the first, going back wraps to the last)
		expect(WheelShow.cycle(nil, 1, 0)).toBe(0)
		local seen: { [number]: boolean } = {}
		local at: number? = nil
		for _ = 1, 4 do
			at = WheelShow.cycle(at, 1, 4)
			seen[at :: number] = true
		end
		expect(seen[1] and seen[2] and seen[3] and seen[4]).toBeTruthy() -- (four steps visit all four)
	end)

	it("moves a dragged entry and lets the others close up", function()
		expect(table.concat(WheelShow.moveTo({ 1, 2, 3, 4 }, 1, 3), ",")).toBe("2,3,1,4")
		expect(table.concat(WheelShow.moveTo({ 1, 2, 3, 4 }, 4, 1), ",")).toBe("4,1,2,3")
		expect(table.concat(WheelShow.moveTo({ 1, 2, 3, 4 }, 2, 2), ",")).toBe("1,2,3,4")
		expect(table.concat(WheelShow.moveTo({ 1, 2, 3, 4 }, 2, 99), ",")).toBe("1,3,4,2")
		expect(table.concat(WheelShow.moveTo({ 1, 2, 3, 4 }, 9, 1), ",")).toBe("1,2,3,4")
		local list = { 5, 6, 7 }
		WheelShow.moveTo(list, 1, 3)
		expect(table.concat(list, ",")).toBe("5,6,7") -- (a new list: the caller's is not touched)
	end)

	it("seeds every QTE of a run differently, and the same run the same", function()
		local sheet = WheelShow.setup(team({ "attack", "defense", "utility", "titan" }), 4, foes(3, true))
		local run = W.new(sheet.fighters, 7, { fights = { sheet.fight } })
		assert(run, "the sheet must make a run")
		local rnd = dice(7)
		local seen: { [number]: boolean } = {}
		local n = 0
		for _ = 1, 3000 do
			if run.phase == "over" or run.round > 60 then
				break
			end
			if run.phase == "qte" or run.phase == "parry" then
				local seed = WheelShow.qteSeed(run)
				expect(seed).toBe(WheelShow.qteSeed(run))
				expect(seed >= 1 and seed < 2147483647).toBeTruthy()
				expect(seen[seed]).toBeNil()
				seen[seed] = true
				n += 1
			end
			W.apply(run, WheelShow.bot(run, POLICIES[2], rnd))
		end
		expect(n > 10).toBeTruthy()
	end)

	it("does not hold a person's input up with the events before it", function()
		for _, name in { "spin", "rollOffer", "stop", "redraw" } do
			expect(WheelShow.gap({ t = name }, true)).toBe(0)
		end
		expect(
			WheelShow.gap({ t = "qteStart", spec = { n = 3 } }, true)
				< WheelShow.gap({ t = "qteStart", spec = { n = 3 } })
		).toBeTruthy()
		expect(WheelShow.gap({ t = "foeRoll" }, true)).toBe(WheelShow.gap({ t = "foeRoll" })) -- (the Legion's telegraph stays)
		for name in WheelShow.PLAY_GAP do
			expect(WheelShow.GAP[name] ~= nil).toBeTruthy() -- (an own hold only replaces a named one)
		end
	end)
end)

describe("WheelShow.gap", function()
	it("has a beat for every event a played run emits", function()
		local seen: { [string]: boolean } = {}
		for seed = 1, 12 do
			for _, boss in { false, true } do
				local sheet =
					WheelShow.setup(team({ "attack", "defense", "utility", "titan" }), 4, foes(1 + seed % 3, boss))
				play(sheet, seed, POLICIES[1 + seed % 3], function(_, batch)
					for _, e in batch do
						seen[e.t] = true
						expect(WheelShow.GAP[e.t] ~= nil).toBeTruthy()
						local g = WheelShow.gap(e)
						expect(g >= 0 and g < 10).toBeTruthy()
					end
				end)
			end
		end
		expect(seen.act).toBe(true)
		expect(seen.parryResult).toBe(true)
		expect(seen.grade).toBe(true)
	end)

	it("holds a QTE for its beats", function()
		local one = WheelShow.gap({ t = "qteStart", spec = { n = 1 } })
		local three = WheelShow.gap({ t = "qteStart", spec = { n = 3 } })
		expect(three > one).toBeTruthy()
	end)

	it("labels a move, a card and a special by name, and an unknown id as itself", function()
		expect(WheelShow.label("swipe")).toBe(W.MOVES.swipe.name)
		expect(WheelShow.label("dbl")).toBe(W.CARDS.dbl.name)
		expect(WheelShow.label("tiger3")).toBe(W.SPECIALS.tiger3.name)
		expect(WheelShow.label("nothing")).toBe("nothing")
	end)
end)

describe("WheelShow.shown", function()
	it("equals the run at the end of every batch, so a screen can draw from it", function()
		local runs = 0
		for seed = 1, 20 do
			for _, boss in { false, true } do
				local sheet =
					WheelShow.setup(team({ "attack", "defense", "utility", "titan" }), 4, foes(1 + seed % 3, boss))
				local shown: WheelShow.Shown? = nil
				play(sheet, seed, POLICIES[1 + seed % 3], function(run, batch)
					if shown == nil then
						shown = WheelShow.shown(run) -- (the opening changes no health: the run is as new)
					end
					local s = shown :: WheelShow.Shown
					for _, e in batch do
						WheelShow.apply(s, e)
					end
					for side, list in { me = run.me, foe = run.foe } do
						for i, u in list do
							local got = (s :: any)[side][i]
							expect(got.hp).toBe(u.hp)
							expect(got.down).toBe(u.down == true)
						end
					end
					for i, u in run.me do
						expect(s.me[i].pw).toBe(u.pw)
					end
				end)
				runs += 1
			end
		end
		expect(runs).toBe(40)
	end)
end)

describe("WheelShow.shown across fights", function()
	it("starts the foes and the power over with each new fight", function()
		local fights = 0
		for seed = 1, 8 do
			local run = W.new(W.DEFAULT_TEAM, seed) -- (v5's three default fights)
			assert(run, "the default team must make a run")
			local rnd = dice(seed)
			local shown = WheelShow.shown(run)
			local function check(batch: { any })
				for _, e in batch do
					if e.t == "fightStart" then
						fights += 1
					end
					WheelShow.apply(shown, e)
				end
				expect(#shown.foe).toBe(#run.foe)
				for j, u in run.foe do
					expect(shown.foe[j].hp).toBe(u.hp)
					expect(shown.foe[j].down).toBe(u.down == true)
				end
				for i, u in run.me do
					expect(shown.me[i].hp).toBe(u.hp)
					expect(shown.me[i].pw).toBe(u.pw)
				end
			end
			check(run.opening)
			for _ = 1, 5000 do
				if run.phase == "over" or run.round > 60 then
					break
				end
				local ok, ev = W.apply(run, WheelShow.bot(run, POLICIES[1 + seed % 3], rnd))
				assert(ok, "the bot's input was refused")
				check(ev)
			end
		end
		expect(fights > 8).toBeTruthy() -- (some run won its first fight)
	end)
end)

describe("the act event", function()
	it("names each unit that plays, in the order it did its QTE", function()
		local acts = 0
		for seed = 1, 20 do
			local sheet = WheelShow.setup(team({ "attack", "defense", "utility", "titan" }), 4, foes(3, seed % 2 == 0))
			local graded: { number } = {}
			local at = 0
			play(sheet, seed, POLICIES[1 + seed % 3], function(run, batch)
				for _, e in batch do
					if e.t == "roundStart" then
						graded, at = {}, 0
					elseif e.t == "grade" then
						table.insert(graded, e.unit)
					elseif e.t == "act" then
						at += 1
						acts += 1
						expect(e.unit).toBe(graded[at])
						expect(e.unit >= 1 and e.unit <= #run.me).toBeTruthy()
						expect(W.MOVES[e.id] ~= nil or W.SPECIALS[e.id] ~= nil).toBeTruthy()
					end
				end
			end)
		end
		expect(acts > 50).toBeTruthy()
	end)
end)
