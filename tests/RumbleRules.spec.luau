--!strict
local T = require("./framework")
local BattleRules = require("../src/shared/BattleRules")
local LevelRules = require("../src/shared/LevelRules")
local RumbleData = require("../src/shared/RumbleData")
local RumbleRules = require("../src/shared/RumbleRules")
local StationConfig = require("../src/shared/StationConfig")
local StationRules = require("../src/shared/StationRules")

local describe, it, expect = T.describe, T.it, T.expect

local function animal(s: string): StationRules.Owned
	return { s = s, stats = StationRules.versionStats(s) :: StationConfig.Stats }
end

-- A Lion (attack), a Rhino (defence), a Flamingo (utility) and an Elephant Titan, with two items.
local function battle(items: { string }?): RumbleRules.Battle
	local team = { animal("lion"), animal("rhino"), animal("flamingo"), animal("elephant") }
	return RumbleRules.new(team, 4, items or { "horn", "pods" }, 12345) :: RumbleRules.Battle
end

-- A card of `suit` and `stars` put in the hand, its id.
local function give(b: RumbleRules.Battle, suit: string, stars: number): number
	local id = 100 + #b.hand
	table.insert(b.hand, { id = id, suit = suit, stars = stars })
	return id
end

-- A move card of `kind` put in the hand, its id.
local function giveMove(b: RumbleRules.Battle, kind: string): number
	local id = 100 + #b.hand
	table.insert(b.hand, { id = id, suit = "move", stars = 1, move = kind })
	return id
end

-- Foes that stand through anything.
local function tough(b: RumbleRules.Battle)
	for _, f in b.foes do
		f.hp, f.maxHp = 1e6, 1e6
	end
end

-- Foes whose hits are worth a dodge (a first level's are not: RumbleRules.slight).
local function fierce(b: RumbleRules.Battle)
	for _, f in b.foes do
		f.dmg = 1e3
	end
end

local function near(a: number, b: number, eps: number): boolean
	return math.abs(a - b) <= eps
end

-- The first event of kind `t`.
local function firstOf(events: { any }, t: string): any
	for _, e in events do
		if e.t == t then
			return e
		end
	end
	return nil
end

-- Every animal's lightest move on the first standing foe, in team order.
local function light(b: RumbleRules.Battle): RumbleRules.Plan
	local target = 1
	while b.foes[target].hp <= 0 do
		target += 1
	end
	local acts = {}
	for i, u in b.team do
		if u.hp > 0 then
			table.insert(acts, { unit = i, kind = "move", move = 1, target = target })
		end
	end
	return { acts = acts }
end

-- A grade for every press the plan runs: `g` for moves, `power` for a card's presses.
local function pressAll(b: RumbleRules.Battle, plan: RumbleRules.Plan, g: string, power: string?): { string }
	local out, chain = {}, 0
	for _, seg in RumbleRules.presses(b, plan) do
		if seg.kind == "power" and chain < (seg.need :: number) then
			continue
		end
		for _ = 1, #seg.presses do
			local grade = if seg.kind == "power" then power or g else g
			table.insert(out, grade)
			if seg.kind ~= "rumble" and grade ~= "miss" then
				chain += 1
			end
		end
	end
	return out
end

describe("RumbleRules: the battle", function()
	it("starts a stage: four animals, the Titan last, a hand of four, 4 stamina, the first wave", function()
		local b = battle()
		expect(#b.team).toBe(4)
		expect(b.team[4].role).toBe("titan")
		expect(b.team[1].role).toBe("attack")
		expect(#b.hand).toBe(RumbleRules.HAND_START)
		expect(#b.deck).toBe(12 + #RumbleRules.MOVE_DECK)
		expect(b.stamina).toBe(4)
		expect(b.level).toBe(1)
		expect(#b.foes).toBe(3)
		expect(b.phase).toBe("plan")
		expect(#b.items).toBe(2)
	end)

	it("is the same battle from the same seed", function()
		local a, b = battle(), battle()
		local pa, pb = RumbleRules.presses(a, light(a)), RumbleRules.presses(b, light(b))
		expect(#pa).toBe(#pb)
		expect(a.foes[2].id).toBe(b.foes[2].id)
		expect(a.foes[1].target).toBe(b.foes[1].target)
	end)

	it("judges presses by the wide windows, Speed widening them", function()
		expect(RumbleRules.judge(70)).toBe("perfect")
		expect(RumbleRules.judge(-150)).toBe("great")
		expect(RumbleRules.judge(270)).toBe("good")
		expect(RumbleRules.judge(300)).toBe("miss")
		expect(RumbleRules.judge(300, 1.2)).toBe("good")
		expect(RumbleRules.mashGrade(14)).toBe("perfect")
		expect(RumbleRules.mashGrade(3)).toBe("miss")
		expect(RumbleRules.comboGrade(nil)).toBe("miss")
		expect(RumbleRules.comboGrade(1.0)).toBe("perfect")
	end)
end)

describe("RumbleRules: the plan", function()
	it("needs every standing animal once, and a standing target", function()
		local b = battle()
		local plan = light(b)
		expect(RumbleRules.check(b, plan)).toBe(0)
		table.remove(plan.acts, 2)
		local _, why = RumbleRules.check(b, plan)
		expect(why).toBe("unplanned")
		plan = light(b)
		plan.acts[1].target = 9
		_, why = RumbleRules.check(b, plan)
		expect(why).toBe("target")
	end)

	it("keeps each suit to its class, the Titan to none, and an Attack card to a move", function()
		local b = battle()
		local plan = light(b)
		plan.acts[1].card = give(b, "defense", 1)
		local _, why = RumbleRules.check(b, plan)
		expect(why).toBe("suit")
		plan = light(b)
		plan.acts[4].card = give(b, "attack", 1)
		_, why = RumbleRules.check(b, plan)
		expect(why).toBe("suit")
		plan = light(b)
		plan.acts[1] = { unit = 1, kind = "guard", card = give(b, "attack", 1) }
		_, why = RumbleRules.check(b, plan)
		expect(why).toBe("needs_move")
		plan.acts[2] = { unit = 2, kind = "guard", card = give(b, "defense", 1) } -- Defence may ride on Guard
		plan.acts[1] = { unit = 1, kind = "move", move = 1, target = 1 }
		expect(RumbleRules.check(b, plan)).toBe(2)
	end)

	it("costs 2, 4 and 6 stamina, and a sale gives half back once a turn", function()
		local b = battle()
		local plan = light(b)
		plan.acts[1].card = give(b, "attack", 3)
		local _, why = RumbleRules.check(b, plan)
		expect(why).toBe("stamina") -- 6 with 4 in the pool
		plan.sell = give(b, "utility", 2) -- +2
		expect(RumbleRules.check(b, plan)).toBe(6)
		b.sold = true
		_, why = RumbleRules.check(b, plan)
		expect(why).toBe("sell")
	end)

	it("lines up a combo when two animals carry cards of the same stars", function()
		local b = battle()
		local plan = light(b)
		plan.acts[1].card = give(b, "attack", 1)
		plan.acts[2].card = give(b, "defense", 1)
		local combos = RumbleRules.combos(b, plan)
		expect(#combos).toBe(1)
		expect(combos[1].stars).toBe(1)
		expect(combos[1].n).toBe(2)
	end)

	it("takes the acts in team order only, a fallen animal left out", function()
		local b = battle()
		local plan = light(b)
		plan.acts[1], plan.acts[2] = plan.acts[2], plan.acts[1]
		local _, why = RumbleRules.check(b, plan)
		expect(why).toBe("order")
		plan = light(b)
		plan.acts[4], plan.acts[3] = plan.acts[3], plan.acts[4] -- the Titan acts last
		_, why = RumbleRules.check(b, plan)
		expect(why).toBe("order")
		b.team[2].hp = 0
		expect(RumbleRules.check(b, light(b))).toBe(0) -- 1, 3, 4
	end)

	it("lets an animal attack or Guard and use an item and carry a card, all in one act", function()
		local b = battle({ "pods", "horn" })
		b.team[1].hp = 1
		local plan = light(b)
		plan.acts[1].item, plan.acts[1].ally, plan.acts[1].card = 1, 1, give(b, "attack", 1) -- Pods on itself
		plan.acts[2] = { unit = 2, kind = "guard", item = 2, card = give(b, "defense", 1) } -- War Horn on Guard
		expect(RumbleRules.check(b, plan)).toBe(4)
		plan.acts[4].item = 2 -- the slot's one use is taken
		local _, why = RumbleRules.check(b, plan)
		expect(why).toBe("item")
		plan.acts[4].item = nil
		plan.acts[1].ally = nil -- Pods needs a standing ally
		_, why = RumbleRules.check(b, plan)
		expect(why).toBe("ally")
		plan.acts[1] = { unit = 1, kind = "item", item = 1, ally = 1 } -- an item alone is no act any more
		_, why = RumbleRules.check(b, plan)
		expect(why).toBe("kind")
		local f = battle({ "feather" })
		local p2 = light(f)
		p2.acts[1].item, p2.acts[1].ally = 1, 2 -- the Revive Feather wants a fallen ally
		_, why = RumbleRules.check(f, p2)
		expect(why).toBe("ally")
	end)

	it("plays an animal's item first, then its move, then its card", function()
		local b = battle({ "pods" })
		tough(b)
		b.team[1].hp = 1
		local plan = light(b)
		plan.acts[3].item, plan.acts[3].ally = 1, 1 -- the Flamingo heals the Lion
		plan.acts[3].card = give(b, "utility", 1) -- 4 presses by then: fires
		local events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "perfect") }) :: { any }
		local at = {}
		for k, e in events do
			if e.unit == 3 and at[e.t] == nil then
				at[e.t] = k
			end
		end
		expect(at.item < at.move and at.move < at.card).toBe(true)
		local item = events[at.item]
		expect(item.item).toBe("pods")
		expect(item.ally).toBe(1)
		expect(item.hp).toBe(1 + math.ceil(b.team[1].maxHp * RumbleRules.HEAL_PODS))
		expect(b.items[1].left).toBe(0)
		expect(events[at.card].fired).toBe(true)
		local g = battle({ "gourd" })
		tough(g)
		fierce(g)
		local p2 = light(g)
		p2.acts[2] = { unit = 2, kind = "guard", item = 1 }
		local ev = RumbleRules.resolve(g, p2, { p = pressAll(g, p2, "good") }) :: { any }
		expect(g.smoke).toBe(true)
		local kinds = {}
		for _, e in ev do
			if e.unit == 2 then
				table.insert(kinds, e.t)
			end
		end
		expect(table.concat(kinds, ",")).toBe("item,guard")
	end)
end)

describe("RumbleRules: the chain and the cards", function()
	it("fires a card once the team's chain has reached its number", function()
		local b = battle()
		tough(b) -- (a card with no foe left comes back to the hand)
		fierce(b)
		local plan = light(b) -- one press each: the Flamingo's card comes after all 4
		local id = give(b, "utility", 1)
		plan.acts[3].card = id
		local hp = 0
		for _, f in b.foes do
			hp += f.hp
		end
		local events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "perfect") }) :: { any }
		local card = nil
		for _, e in events do
			if e.t == "card" then
				card = e
			end
		end
		expect(card.fired).toBe(true)
		expect(card.chain >= 3).toBe(true)
		-- the card's 2 spent, Peck's 1 back, and 1 for every third Perfect in a row (six presses here)
		expect(b.stamina).toBe(2 + 1 + 6 // RumbleRules.STREAK)
		for _, c in b.hand do
			expect(c.id ~= id).toBe(true) -- out of the hand
		end
		expect(b.rumble > 0).toBe(true)
	end)

	it("wastes a card whose number the chain has not reached; a Miss adds nothing and breaks nothing", function()
		local b = battle()
		local plan = light(b)
		plan.acts[2].card = give(b, "defense", 2) -- 4 move presses before the cards: never 6
		local events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "perfect") }) :: { any }
		local wasted = false
		for _, e in events do
			if e.t == "card" and e.fired == false then
				wasted = true
			end
		end
		expect(wasted).toBe(true)

		local c = battle()
		tough(c)
		c.stamina = 99 -- (the chain is the point, not the stamina)
		local p2 = light(c)
		p2.acts[4].card = nil
		p2.acts[1].move, p2.acts[2].move = 4, 4 -- 10 presses before the cards (4 + 4 + 1 + 1)
		p2.acts[3].card = give(c, "utility", 2) -- needs 6
		local grades = pressAll(c, p2, "good")
		grades[1], grades[5] = "miss", "miss" -- 8 still land
		local ev = RumbleRules.resolve(c, p2, { p = grades }) :: { any }
		local fired = false
		for _, e in ev do
			if e.t == "card" then
				fired = e.fired
			end
		end
		expect(fired).toBe(true)
	end)

	it("lets the War Horn, on any animal's act, cut every card's number by 2", function()
		local b = battle({ "horn" })
		local plan = light(b)
		plan.acts[3].item = 1 -- the Flamingo blows it: on any act it counts for every card
		plan.acts[2].card = give(b, "defense", 1) -- 4 presses before it: needs 3 - 2
		expect(RumbleRules.check(b, plan)).toBe(2)
		local segs = RumbleRules.presses(b, plan)
		local need = nil
		for _, s in segs do
			if s.kind == "power" then
				need = s.need
			end
		end
		expect(need).toBe(1)
		local c = battle({ "horn" })
		tough(c)
		c.stamina = 10
		local p2 = light(c)
		p2.acts[4].item = 1 -- the Titan blows it, last of all
		p2.acts[1].card = give(c, "attack", 2) -- needs 6 - 2: the 4 moves make it
		local ev = RumbleRules.resolve(c, p2, { p = pressAll(c, p2, "perfect") }) :: { any }
		expect(firstOf(ev, "card").fired).toBe(true)
	end)

	it("refuses grades that do not fit the presses, and changes nothing", function()
		local b = battle()
		local plan = light(b)
		local before = b.foes[1].hp
		local _, why = RumbleRules.resolve(b, plan, { p = { "perfect" } })
		expect(why).toBe("grades")
		expect(b.foes[1].hp).toBe(before)
		expect(b.phase).toBe("plan")
	end)
end)

describe("RumbleRules: the Legion's turn", function()
	it("gives one dodge a hit; a Perfect takes a fifth and hits back, a Miss takes it all", function()
		local b = battle()
		for _, f in b.foes do -- tough enough to stand through the turn
			f.hp, f.maxHp = 1e6, 1e6
		end
		local plan = light(b)
		RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
		expect(b.phase).toBe("dodge")
		local hits = 0
		for _, f in b.foes do
			hits += f.next.hits
		end
		expect(#b.dodges).toBe(hits)
		local first = b.dodges[1]
		local grades = {}
		for k = 1, #b.dodges do
			grades[k] = if k == 1 then "perfect" else "miss"
		end
		local hp = b.team[first.unit].hp
		local events = RumbleRules.dodge(b, grades) :: { any }
		expect(events[1].dmg > 0).toBe(true)
		expect(events[1].back ~= nil).toBe(true)
		expect(b.team[first.unit].hp <= hp).toBe(true)
		expect(b.phase).toBe("plan")
		expect(b.turn).toBe(2)
		expect(b.stamina).toBe(4 + RumbleRules.STAMINA_TURN + 1) -- (1: Peck, no press missed)
	end)

	it(
		"lets a fifth of a hit through a Perfect dodge, 30% through a Great one, 40% through a Good one (decision 0188)",
		function()
			expect(`{RumbleRules.LET.perfect} {RumbleRules.LET.great} {RumbleRules.LET.good} {RumbleRules.LET.miss}`).toBe(
				"0.2 0.3 0.4 1"
			)
			local function taken(grade: string): number
				local b = battle()
				tough(b)
				for _, f in b.foes do -- (worth a dodge: over SLIGHT of its animal's health)
					f.dmg = 1000
				end
				for _, u in b.team do -- no Defence, and health to spare: the hit's own share is what is read
					u.def, u.hp, u.maxHp = 0, 10000, 10000
				end
				local plan = light(b)
				RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
				local d = b.dodges[1]
				local hit = (RumbleRules.dodge(b, table.create(#b.dodges, grade)) :: { any })[1]
				expect(hit.dmg).toBe(math.floor(d.dmg * RumbleRules.LET[grade]))
				return hit.dmg / d.dmg
			end
			expect(taken("miss")).toBe(1)
			expect(taken("good")).toBe(0.4)
			expect(taken("great")).toBe(0.3)
			expect(taken("perfect")).toBe(0.2)
		end
	)

	it("sends every hit to a Defence animal on Guard, which takes half", function()
		local b = battle()
		for _, f in b.foes do
			f.hp, f.maxHp = 1e6, 1e6
		end
		fierce(b)
		local plan = light(b)
		plan.acts[2] = { unit = 2, kind = "guard" }
		RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
		expect(#b.dodges > 0).toBe(true)
		for _, d in b.dodges do
			expect(d.unit).toBe(2)
		end
		expect(b.stamina).toBe(4 + 1) -- a Defender's Guard gives no stamina back; Peck's 1
	end)

	it("splits the Guard order by class: parry, block and bait, rest (decision 0186)", function()
		-- every foe hits unit `who` once, which is on the Guard order or not; its damage from one dodge at `grade`
		local function hit(who: number, guard: boolean, grade: string): (number, any, any)
			local b = battle()
			tough(b)
			local u = b.team[who]
			u.trait, u.def, u.guard = nil, 0, guard or nil
			u.hp, u.maxHp = 1000, 1000
			b.phase = "dodge"
			b.dodges = { { foe = 1, unit = who, press = { kind = "stop" }, dmg = 100, name = "Slash" } }
			local events = RumbleRules.dodge(b, { grade }) :: { any }
			return 1000 - u.hp, firstOf(events, "hit"), b
		end
		-- the Lion (attack) parries: a Great or a Perfect takes nothing and hits back, anything less is not halved
		local took, e = hit(1, true, "great")
		expect(took).toBe(0)
		expect(e.parry).toBe(true)
		expect(e.back.dmg > 0).toBe(true)
		expect((hit(1, true, "miss"))).toBe(100)
		expect((hit(1, true, "good"))).toBe((hit(1, false, "good")))
		-- the Rhino (defence) takes half; the Flamingo (utility) is only resting; the Titan's order is its Roar, not a
		-- Guard
		expect((hit(2, true, "miss"))).toBe(50)
		expect((hit(3, true, "miss"))).toBe(100)
		expect((hit(4, true, "miss"))).toBe(100)
		-- a parry is never taken as too small to dodge
		local b = battle()
		b.team[1].guard = true
		b.dodges = { { foe = 1, unit = 1, press = { kind = "stop" }, dmg = 1, name = "Slash" } }
		expect(RumbleRules.slight(b)).toBe(false)
		-- and only the Utility animal gets stamina back
		for who, rests in { false, false, true } do
			local c = battle()
			tough(c)
			local plan = light(c)
			plan.acts[who] = { unit = who, kind = "guard" }
			local events = RumbleRules.resolve(c, plan, { p = pressAll(c, plan, "good") }) :: { any }
			local told = firstOf(events, "guard")
			expect(told.unit).toBe(who)
			expect(told.stamina).toBe(if rests then c.guardBack else nil)
		end
	end)

	it(
		"lets a Titan roar and still Stomp, for stamina: harder hits, softer Legion, not twice running (decision 0188)",
		function()
			-- the Lion's one hit, then a hit on the Lion, with the Titan's order given at `grade` or not at all
			local function turn(grade: string?): (number, number, RumbleRules.Battle)
				local b = battle()
				tough(b)
				fierce(b) -- (hits worth a dodge, or they resolve by themselves and the turn is over)
				local lion = b.team[1]
				lion.trait, lion.def, lion.hp, lion.maxHp = nil, 0, 1000, 1000
				local plan = { acts = { { unit = 1, kind = "move", move = 1, target = 1 } } }
				if grade then
					table.insert(plan.acts, { unit = 4, kind = "guard" })
				end
				for _, i in { 2, 3 } do
					b.team[i].hp = 0
				end
				if not grade then
					b.team[4].hp = 0
				end
				local p = { "perfect" }
				if grade then
					table.insert(p, grade)
				end
				local hp = b.foes[1].hp
				b.stamina = 8
				local _, why = RumbleRules.resolve(b, plan, { p = p :: any, mash = 0 })
				expect(why).toBe(nil)
				expect(b.stamina).toBe(8 - (if grade then RumbleRules.ROAR_COST else 0))
				local dealt = hp - b.foes[1].hp
				b.phase = "dodge"
				b.dodges = { { foe = 1, unit = 1, press = { kind = "stop" }, dmg = 100, name = "Slash" } }
				RumbleRules.dodge(b, { "miss" })
				return dealt, 1000 - lion.hp, b
			end
			local plain, took = turn(nil)
			local loud, softer, b = turn("great")
			local function stomp(grade: string): number
				return RumbleRules.moveDamage(b.team[4], 1) * RumbleRules.PAY[grade]
			end
			expect(math.abs(loud - (plain + stomp("great")) * RumbleRules.ROAR_HIT) <= 3).toBe(true)
			expect(math.abs(softer - took * (1 - RumbleRules.ROAR_CUT.great)) <= 2).toBe(true)
			expect(b.team[4].guard).toBe(nil) -- it draws no hits and brings no stamina back
			expect(b.team[4].tired).toBe(true)
			b.phase = "plan"
			expect(select(2, RumbleRules.check(b, { acts = { { unit = 4, kind = "guard" } } }, true))).toBe("tired")
			local quiet, full = turn("miss") -- a Miss: a roar that nobody hears, and a soft Stomp
			expect(math.abs(quiet - (plain + stomp("miss"))) <= 2).toBe(true)
			expect(full).toBe(took)
			local short = battle()
			short.stamina = RumbleRules.ROAR_COST - 1
			local roar = { acts = { { unit = 4, kind = "guard" } } }
			expect(select(2, RumbleRules.check(short, roar, true))).toBe("stamina")
		end
	)

	it("takes the Legion's turn when the clock runs out, and nobody acts (decision 0186)", function()
		local b = battle()
		tough(b)
		fierce(b)
		local stamina, hp = b.stamina, b.foes[1].hp
		local events = RumbleRules.skip(b) :: { any }
		expect(events[1].t).toBe("late")
		expect(b.phase).toBe("dodge")
		expect(#b.dodges > 0).toBe(true)
		expect(b.stamina).toBe(stamina)
		expect(b.foes[1].hp).toBe(hp)
		expect((RumbleRules.skip(b))).toBe(nil) -- only a turn being planned can run out
		local s = battle()
		s.scripted = { foes = {}, hand = {} } :: any
		expect((RumbleRules.skip(s))).toBe(nil) -- a lesson waits for its player
	end)

	it("lands hits too small to dodge by themselves, each as a Good dodge, in one event (QA sweep, PLAY-32)", function()
		local b, twin = battle(), battle()
		tough(b)
		tough(twin)
		fierce(twin)
		for _, f in b.foes do
			f.dmg = 2
		end
		local hp = 0
		for _, u in b.team do
			hp += u.hp
			u.trait = nil -- (Second Wind would heal the glance back)
		end
		local plan = light(b)
		local events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") }) :: { any }
		RumbleRules.resolve(twin, plan, { p = pressAll(twin, plan, "good") })
		expect(twin.phase).toBe("dodge") -- hits worth a dodge still ask for one
		local glance = firstOf(events, "glance")
		expect(#glance.hits > 0).toBe(true)
		for _, h in glance.hits do
			expect(`{h.t} {h.grade} {h.auto} {h.dmg}`).toBe("hit good true 1")
			hp -= h.dmg
		end
		local after = 0
		for _, u in b.team do
			after += u.hp
		end
		expect(after).toBe(hp)
		expect(`{b.phase} {b.turn}`).toBe("plan 2") -- the next turn has begun
		expect(b.rumble).toBe(twin.rumble) -- RUMBLE!'s charge pays nothing for them
		expect(#b.pays).toBe(#twin.pays) -- and they are not in the level's letter
		expect(RumbleRules.forecast(b, light(b)) ~= nil).toBe(true)
		-- one hit over SLIGHT of its animal's health, or hits that would fell an animal, are dodged
		local c = battle()
		tough(c)
		c.foes[1].dmg = 2
		RumbleRules.ready(c)
		expect(RumbleRules.slight(c)).toBe(false) -- (the other foes hit as hard as ever)
		for _, f in c.foes do
			f.dmg = 2
		end
		RumbleRules.ready(c)
		expect(RumbleRules.slight(c)).toBe(true)
		c.team[c.dodges[1].unit].hp = 1
		expect(RumbleRules.slight(c)).toBe(false)
	end)

	it("loses the stage when nobody stands, and starts it again from level 1", function()
		local b = battle()
		for _, f in b.foes do
			f.hp, f.maxHp, f.dmg = 1e6, 1e6, 1e6
		end
		local plan = light(b)
		RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
		local misses = {}
		for k = 1, #b.dodges do
			misses[k] = "miss"
		end
		-- (every foe aims at one animal each, so knock the rest down first)
		for i = 1, 4 do
			b.team[i].hp = 1
		end
		local wanted = {}
		for _, d in b.dodges do
			wanted[d.unit] = true
		end
		for i = 1, 4 do
			if not wanted[i] then
				b.team[i].hp = 0
			end
		end
		RumbleRules.dodge(b, misses)
		expect(b.phase).toBe("lost")
		expect(RumbleRules.restart(b)).toBe(true)
		expect(b.level).toBe(1)
		expect(b.phase).toBe("plan")
		expect(b.rumble).toBe(0)
		expect(b.team[1].hp).toBe(b.team[1].maxHp)
	end)
end)

describe("RumbleRules: the stage", function()
	it("offers cards after a won level, carries the hand and lifts everyone to the floor", function()
		local b = battle()
		local hand = #b.hand
		for _, f in b.foes do
			f.hp = 1
		end
		b.waves = { b.waves[1] } -- one wave
		b.team[1].hp = 1
		local plan = light(b)
		RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "perfect") })
		expect(b.phase).toBe("pick")
		expect(#b.offer).toBe(RumbleRules.OFFER)
		local _, why = RumbleRules.pick(b, { b.offer[1].id, b.offer[2].id, b.offer[3].id })
		expect(why).toBe("count")
		expect(RumbleRules.pick(b, { b.offer[1].id, b.offer[2].id })).toBe(true)
		expect(#b.hand).toBe(hand + 2)
		expect(b.level).toBe(2)
		expect(b.team[1].hp >= math.ceil(b.team[1].maxHp * RumbleRules.FLOOR)).toBe(true)
		expect(b.stamina).toBe(RumbleRules.STAMINA_START)
	end)

	it("lets RUMBLE! go only with a full meter, and empties it", function()
		local b = battle()
		local plan = light(b)
		plan.rumble = true
		local _, why = RumbleRules.check(b, plan)
		expect(why).toBe("rumble")
		b.rumble = RumbleRules.FULL
		for _, f in b.foes do
			f.hp, f.maxHp = 1e6, 1e6
		end
		local events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good"), mash = 20 }) :: { any }
		expect(events[1].t).toBe("rumble")
		expect(#events[1].hits).toBe(#b.foes)
		expect(b.rumble < RumbleRules.FULL).toBe(true)
	end)

	it("builds ten levels, the last ending on the boss", function()
		local b = battle()
		expect(#RumbleRules.WAVES).toBe(RumbleRules.LEVELS)
		for L = 1, RumbleRules.LEVELS - 1 do
			b.phase, b.offer = "pick", { b.deck[1] }
			RumbleRules.pick(b, { b.deck[1].id })
			expect(b.level).toBe(L + 1)
		end
		local last = b.waves[#b.waves]
		local boss = false
		for _, code in last do
			if code == "*" .. RumbleRules.STAGES[1].boss then
				boss = true
			end
		end
		expect(boss).toBe(true)
		for _, wave in b.waves do
			for _, code in wave do
				local id = string.gsub(code, "^[%*!]", "")
				expect(StationConfig.foe(id) ~= nil).toBe(true)
			end
		end
	end)
end)

describe("RumbleRules: the campaign", function()
	it(
		"is ten stages of ten levels with every foe of the Legion in one; nine bosses, the Ogre Commander twice",
		function()
			expect(#RumbleRules.STAGES * RumbleRules.LEVELS).toBe(100)
			local met, bosses, different = {}, {}, 0
			for k, st in RumbleRules.STAGES do
				expect((st :: any).title).toBeNil() -- decision 0167 B: every boss under its own name
				local led = bosses[st.boss]
				different += if led then 0 else 1
				expect(`{k} {st.boss} {led}`).toBe(`{k} {st.boss} {if k == 8 then 5 else nil}`)
				bosses[st.boss], met[st.boss] = bosses[st.boss] or k, true
				expect(#st.pools >= 1 and #st.pools <= 3).toBe(true)
				for _, list in { st.elites or {}, table.unpack(st.pools) } do
					for _, id in list do
						expect(StationConfig.foe(id) ~= nil).toBe(true)
						met[id] = true
					end
				end
			end
			for _, foe in StationConfig.FOES do
				expect(met[foe.id]).toBe(true)
			end
			expect(different).toBe(9)
			expect(RumbleRules.STAGES[5].boss).toBe("ogre_commander")
			expect(RumbleRules.STAGES[10].boss).toBe("ancient_alpha_dragon")
		end
	)

	it("fields a stage's own foes, its elites from level 4 and its boss under its own name", function()
		local team = { animal("lion"), animal("rhino"), animal("flamingo"), animal("elephant") }
		local b = RumbleRules.new(team, 4, {}, 99, { stage = 6 }) :: RumbleRules.Battle
		expect(b.stage).toBe(6)
		for _, f in b.foes do
			expect(table.find(RumbleRules.STAGES[6].pools[1], f.id) ~= nil).toBe(true)
		end
		for L = 1, RumbleRules.LEVELS - 1 do
			b.phase, b.offer = "pick", { b.deck[1] }
			RumbleRules.pick(b, { b.deck[1].id })
			local lead = string.sub(b.waves[#b.waves][1], 2)
			if L + 1 >= 4 and L + 1 < RumbleRules.LEVELS then
				expect(table.find(RumbleRules.STAGES[6].elites :: { string }, lead) ~= nil).toBe(true)
			end
		end
		expect(b.waves[#b.waves][2]).toBe("*shadow_dragon")
		expect((RumbleRules.new(team, 4, {}, 99, { stage = 5 }) :: RumbleRules.Battle).stage).toBe(5)
		b = RumbleRules.new(team, 4, {}, 99, { stage = 99 }) :: RumbleRules.Battle
		expect(b.stage).toBe(10) -- past the last: the last
		b.level, b.wave, b.waves = 10, 1, { { "*ancient_alpha_dragon" } }
		RumbleRules.restart(b)
		expect(b.stage).toBe(10)
		expect((RumbleRules.new(team, 4, {}, 99) :: RumbleRules.Battle).stage).toBe(1)
	end)
end)

describe("RumbleRules: what the client sends", function()
	it("turns a plan into a short string and back", function()
		local plan: RumbleRules.Plan = {
			rumble = true,
			sell = 7,
			acts = {
				{ unit = 1, kind = "move", move = 4, target = 2, item = 2, card = 5 },
				{ unit = 2, kind = "guard", item = 1, ally = 3 },
				{ unit = 3, kind = "move", move = 1, target = 1 },
			},
		}
		local text = RumbleRules.encode(plan)
		expect(text).toBe("!;$7;1mw4t2s2c5;2gs1a3;3mw1t1")
		local back = RumbleRules.decode(text) :: RumbleRules.Plan
		expect(back.rumble).toBe(true)
		expect(back.sell).toBe(7)
		expect(#back.acts).toBe(3)
		expect(back.acts[1].move).toBe(4)
		expect(back.acts[1].item).toBe(2)
		expect(back.acts[1].card).toBe(5)
		expect(back.acts[2].kind).toBe("guard")
		expect(back.acts[2].item).toBe(1)
		expect(back.acts[2].ally).toBe(3)
		expect(RumbleRules.encode(back)).toBe(text)
	end)

	it("refuses anything that is not a plan", function()
		expect(RumbleRules.decode("1m4x2")).toBeNil()
		expect(RumbleRules.decode("1q")).toBeNil()
		expect(RumbleRules.decode("12m4")).toBeNil()
		expect(RumbleRules.decode("3is1a2")).toBeNil() -- an item alone (decision 0164)
	end)
end)

describe("RumbleRules: the score gauge", function()
	it("names a set's rank at its edges, with the progress to the next", function()
		local function is(v: number, name: string, tier: number?, progress: number?)
			local n, t, p = RumbleRules.rank(v)
			expect(n).toBe(name)
			if tier then
				expect(t).toBe(tier)
			end
			if progress then
				expect(near(p, progress, 1e-9)).toBe(true)
			end
		end
		is(0, "D", 1, 0)
		is(5.9, "D")
		is(6, "C")
		is(12, "B", 3, 0)
		is(29, "A", 4, 0.9)
		is(30, "S", 5, 0)
		is(41, "S")
		is(42, "SS", 6, 0)
		is(56, "SSS", 7, 0)
		is(73, "SSS")
		is(74, "Z", 8, 0)
		is(85, "Z", 8, 0.5)
		is(96, "ZZ", 9, 0)
		is(119, "ZZ")
		is(120, "ZZZ", 10, 1)
		is(1e9, "ZZZ", 10, 1)
		expect(#RumbleRules.RANKS).toBe(10)
		expect(RumbleRules.RANKS[#RumbleRules.RANKS].at).toBe(RumbleRules.TOP)
		expect(RumbleRules.RANKS[RumbleRules.S_TIER].name).toBe("S")
	end)

	-- A turn of the lightest moves (one press each) on tough foes with RUMBLE!'s charge at `charge`, press k graded
	-- `grades[k]` (the last one given for the rest): its events.
	local function turnAt(charge: number, grades: { string }): ({ any }, RumbleRules.Battle)
		local b = battle()
		tough(b)
		b.rumble = charge
		local plan = light(b)
		local p = pressAll(b, plan, grades[#grades])
		for k, g in grades do
			p[k] = g
		end
		return RumbleRules.resolve(b, plan, { p = p }) :: { any }, b
	end

	it("rates each set from nothing: its points count whole, onto the stage's points and the charge", function()
		local events, b = turnAt(250, { "perfect" })
		expect(firstOf(events, "move").meter).toBe(RumbleRules.FILL.perfect)
		expect(b.set).toBe(4 * RumbleRules.FILL.perfect)
		expect(b.points).toBe(b.set)
		expect(b.rumble).toBe(250 + b.set)
		expect(b.sets).toBe(1)
		local _, great = turnAt(0, { "great" })
		expect(great.set).toBe(4 * RumbleRules.FILL.great)
		-- the next set starts at 0 again; the points go on
		local dodges = {}
		for k = 1, #b.dodges do
			dodges[k] = "great"
		end
		RumbleRules.dodge(b, dodges)
		local plan = light(b)
		local again = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "great") }) :: { any }
		expect(firstOf(again, "move").meter).toBe(RumbleRules.FILL.great)
		expect(b.sets).toBe(2)
		expect(b.points).toBe(4 * RumbleRules.FILL.perfect + 4 * RumbleRules.FILL.great)
	end)

	it("falls on a Miss press, a share of the set, the points and the charge with it", function()
		local events, b = turnAt(50, { "perfect", "miss", "good" })
		local keep = RumbleRules.FILL.perfect * (1 - RumbleRules.LOSE.miss)
		expect(near(events[2].meter, keep, 1e-9)).toBe(true)
		expect(near(b.set, keep, 1e-9)).toBe(true) -- Goods add nothing
		expect(near(b.points, keep, 1e-9)).toBe(true)
		expect(near(b.rumble, 50 + keep, 1e-9)).toBe(true)
		local _, clean = turnAt(0, { "miss" })
		expect(clean.set).toBe(0) -- never under 0
		expect(clean.rumble).toBe(0)
	end)

	it("a hit let through in the dodges costs RUMBLE!'s charge, a Good less, a Great nothing", function()
		local _, b = turnAt(200, { "good" })
		expect(b.phase).toBe("dodge")
		local grades = {}
		for k = 1, #b.dodges do
			grades[k] = if k == 1 then "miss" elseif k == 2 then "good" else "great"
		end
		local hits = RumbleRules.dodge(b, grades) :: { any }
		expect(near(hits[1].charge, 200 * (1 - RumbleRules.LOSE.hit), 1e-9)).toBe(true)
		expect(hits[2].grade).toBe("good")
		expect(near(hits[2].charge, hits[1].charge * (1 - RumbleRules.LOSE.hit * RumbleRules.LET.good), 1e-9)).toBe(
			true
		)
		expect(#hits).toBe(3)
		expect(hits[3].grade).toBe("great")
		expect(hits[3].dmg > 0).toBe(true) -- a Great lets some through (QA sweep, ECO-2)...
		expect(near(hits[3].charge, hits[2].charge, 1e-9)).toBe(true) -- ...and costs the charge nothing
		for _, e in hits do -- the set and the points are the attacks': a hit takes neither
			expect(e.meter).toBe(0)
			expect(e.points).toBe(0)
		end
	end)

	it("a Perfect dodge scores for the stage and the charge, not for the set", function()
		local _, b = turnAt(0, { "perfect" })
		local set, points = b.set, b.points
		local grades = {}
		for k = 1, #b.dodges do
			grades[k] = "perfect"
		end
		local hits = RumbleRules.dodge(b, grades) :: { any }
		expect(#hits > 0).toBe(true)
		expect(b.set).toBe(set)
		expect(b.points).toBe(points + #hits * RumbleRules.FILL.dodge)
		expect(hits[#hits].meter).toBe(set)
		expect(hits[#hits].points).toBe(b.points)
	end)

	it("keeps the charge up to its last step while the points go on", function()
		local top = RumbleRules.CHARGE[#RumbleRules.CHARGE].at
		local _, b = turnAt(top - 3, { "perfect" })
		expect(b.rumble).toBe(top)
		expect(b.points).toBe(4 * RumbleRules.FILL.perfect)
	end)

	-- RUMBLE! at the charge `value`, with 20 mashes on tough foes: its event.
	local function rumbleAt(value: number, fallenTitan: boolean?, grade: string?): (any, RumbleRules.Battle)
		local b = battle()
		tough(b)
		if fallenTitan then
			b.team[4].hp = 0
		end
		b.rumble = value
		local plan = light(b)
		plan.rumble = true
		local events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, grade or "good"), mash = 7 }) :: { any }
		return events[1], b
	end
	-- RUMBLE!'s hit on each foe before its charge's power, as the rules add it up.
	local function base(b: RumbleRules.Battle): number
		local team = 0
		for _, x in b.team do
			if x.hp > 0 then
				team += x.dmg
			end
		end
		return team * RumbleRules.RUMBLE_MULT * (1 + 7 / RumbleRules.RUMBLE_MASH)
	end

	it("is ready at FULL and hits 1.3, 1.6, 2.2 and 2.6 times as hard at the steps past it", function()
		local b = battle()
		b.rumble = RumbleRules.FULL - 1
		expect((RumbleRules.charge(b.rumble))).toBe(0)
		local plan = light(b)
		plan.rumble = true
		local _, why = RumbleRules.check(b, plan)
		expect(why).toBe("rumble")
		local s = rumbleAt(RumbleRules.FULL)
		expect(s.power).toBe(1)
		for _, x in { { 130, 1.3 }, { 165, 1.6 }, { 250, 2.2 }, { 365, 2.6 } } do
			local e = rumbleAt(x[1])
			expect(e.power).toBe(x[2])
			expect(e.titan).toBeNil()
			expect(near(e.hits[1].dmg / s.hits[1].dmg, x[2], 0.01)).toBe(true)
		end
	end)

	it("brings the standing Titan's ★★★ in at the last step, and is exactly x3 when the Titan is down", function()
		local e, b = rumbleAt(500)
		expect(e.power).toBe(3)
		expect(e.titan).toBe(4)
		expect(RumbleRules.titan(b)).toBe(4) -- (the HUD's labels ask this)
		local t = b.team[4]
		local titan = t.dmg * RumbleRules.CARD_BASE * RumbleRules.POWER[3] * t.mana
		expect(near(e.hits[1].dmg, math.floor(base(b) * 3 + titan), 1)).toBe(true)
		local down, c = rumbleAt(500, true)
		expect(down.titan).toBeNil()
		expect(RumbleRules.titan(c)).toBeNil()
		expect(down.hits[1].dmg).toBe(math.floor(base(c) * 3))
	end)

	it("fires at the charge armed, not one its own Perfect mash press brings it to", function()
		local e = rumbleAt(499.5, nil, "perfect") -- its Perfect would make it 500
		expect(e.power).toBe(2.6)
		expect(e.titan).toBeNil()
	end)

	it("spends the whole charge, its own KOs charging FILL.ko each", function()
		local e = rumbleAt(260)
		expect(e.charge).toBe(0)
		local b = battle()
		for _, f in b.foes do
			f.hp = 1
		end
		b.rumble = 260
		local plan = light(b)
		plan.rumble = true
		local events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good"), mash = 0 }) :: { any }
		expect(events[1].charge).toBe(RumbleRules.FILL.ko * #events[1].hits)
		expect(events[1].meter).toBe(events[1].charge) -- the set scores them too
	end)

	it("stamps the set, the points and the charge on every event; the last one is the battle's", function()
		local b = battle()
		tough(b)
		local plan = light(b)
		plan.acts[3].card = give(b, "utility", 1)
		local events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "perfect") }) :: { any }
		expect(firstOf(events, "card").fired).toBe(true)
		for _, e in events do
			expect(type(e.meter)).toBe("number")
			expect(type(e.points)).toBe("number")
			expect(type(e.charge)).toBe("number")
		end
		expect(events[#events].meter).toBe(b.set)
		expect(events[#events].points).toBe(b.points)
		expect(events[#events].charge).toBe(b.rumble)
	end)

	it("keeps the points and the charge from level to level and empties them on a restart", function()
		local b = battle()
		b.rumble, b.points, b.sets, b.phase, b.offer = 180, 240, 9, "pick", { b.deck[1] }
		expect(RumbleRules.pick(b, { b.deck[1].id })).toBe(true)
		expect(b.rumble).toBe(180)
		expect(b.points).toBe(240)
		expect(b.mark.points).toBe(240) -- the new level's overall counts from here
		expect(b.mark.sets).toBe(9)
		b.phase = "lost"
		expect(RumbleRules.restart(b)).toBe(true)
		expect(b.rumble + b.points + b.sets + b.set).toBe(0)
	end)

	it("rates a level and the stage overall by their average set", function()
		local b = battle()
		b.points, b.sets, b.mark = 100, 4, { points = 40, sets = 2 }
		local level, stage = RumbleRules.overall(b)
		expect(level.points).toBe(60)
		expect(level.sets).toBe(2)
		expect(level.rank).toBe("S") -- 30 a set
		expect(stage.points).toBe(100)
		expect(stage.rank).toBe("A") -- 25 a set
		-- a won level says its own
		local w = battle()
		w.wave = #w.waves
		for _, f in w.foes do
			f.hp = 1
		end
		for i, f in w.foes do
			f.hp = if i == 1 then 1 else 0
		end
		local plan = light(w)
		local events = RumbleRules.resolve(w, plan, { p = pressAll(w, plan, "perfect") }) :: { any }
		local won = firstOf(events, "won")
		expect(won.overall.sets).toBe(1)
		expect(won.overall.points).toBe(won.points)
		expect(won.overall.rank).toBe((RumbleRules.rank(won.points)))
	end)
end)

describe("RumbleRules: move cards", function()
	it("deals Sweep, Double and Drain into the deck and the offers", function()
		local b = battle()
		expect(#b.deck).toBe(15)
		for i, kind in { "sweep", "double", "drain" } do
			local c = b.deck[12 + i]
			expect(c.id).toBe(12 + i)
			expect(c.suit).toBe("move")
			expect(c.stars).toBe(1)
			expect(c.move).toBe(kind)
		end
		b.hand = {}
		for id = 1, 11 do
			table.insert(b.hand, b.deck[id])
		end
		for _, f in b.foes do
			f.hp = 1
		end
		b.waves = { b.waves[1] }
		local plan = light(b)
		RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "perfect") })
		expect(b.phase).toBe("pick")
		local offered = {}
		for _, c in b.offer do
			offered[c.id] = true
		end
		expect(offered[13] and offered[14] and offered[15]).toBe(true)
	end)

	it("rides only on a move that hits, Sweep only on a one-foe move, never on the Titan", function()
		local b = battle()
		local sweep, double, drain = giveMove(b, "sweep"), giveMove(b, "double"), giveMove(b, "drain")
		local function card(id: number): RumbleRules.Card
			for _, c in b.hand do
				if c.id == id then
					return c
				end
			end
			error("no card")
		end
		for i = 1, 3 do
			local u = b.team[i]
			for k, m in RumbleRules.MOVES[u.role] do
				local act: RumbleRules.Act = { unit = i, kind = "move", move = k, target = 1 }
				if not m.heal then
					expect(RumbleRules.fits(u, act, card(double))).toBeNil()
					expect(RumbleRules.fits(u, act, card(drain))).toBeNil()
					expect(RumbleRules.fits(u, act, card(sweep))).toBe(if m.all then "already_all" else nil)
				end
			end
		end
		local function why(act: RumbleRules.Act): string?
			local plan = light(b)
			plan.acts[act.unit] = act
			local _, reason = RumbleRules.check(b, plan)
			return reason
		end
		expect(why({ unit = 1, kind = "guard", card = double })).toBe("needs_move")
		expect(why({ unit = 2, kind = "guard", item = 2, ally = 1, card = drain })).toBe("needs_move")
		expect(why({ unit = 3, kind = "move", move = 3, target = 1, card = double })).toBe("no_damage") -- Mend
		expect(why({ unit = 2, kind = "move", move = 4, target = 1, card = sweep })).toBe("already_all") -- Quake
		expect(why({ unit = 4, kind = "move", move = 1, target = 1, card = double })).toBe("suit")
		expect(why({ unit = 1, kind = "move", move = 1, target = 1, card = sweep })).toBeNil()
		expect(RumbleRules.cost(card(sweep))).toBe(2)
		expect(RumbleRules.cost(card(double))).toBe(2)
		expect(RumbleRules.cost(card(drain))).toBe(1)
		expect(RumbleRules.cost({ id = 0, suit = "attack", stars = 2 })).toBe(4)
		expect(RumbleRules.fits(b.team[1], { unit = 1, kind = "move" }, card(sweep))).toBeNil() -- move not picked yet
		expect(
			RumbleRules.fits(b.team[1], { unit = 1, kind = "move" }, { id = 0, suit = "move", stars = 1, move = "x" })
		).toBe("card")
	end)

	it("adds its extra presses to the move, makes no power segment and no combo", function()
		local b = battle()
		local plan = light(b)
		plan.acts[1].card = giveMove(b, "double")
		plan.acts[2].card = giveMove(b, "sweep")
		plan.acts[3].card = giveMove(b, "drain")
		local want = { 1 + 2, 1 + 1, 1 + 1, 1 }
		local segs = RumbleRules.presses(b, plan)
		expect(#segs).toBe(4)
		for i, seg in segs do
			expect(seg.kind).toBe("move")
			expect(#seg.presses).toBe(want[i])
			expect(seg.extra).toBe(want[i] - 1)
		end
		expect(segs[3].presses[2].keys ~= nil).toBe(true) -- the Flamingo's extra is a combo too
		expect(#RumbleRules.combos(b, plan)).toBe(0)
	end)

	-- The Lion's move `move` with move card `kind` on foe 1, every press `g`: its move event.
	local function lion(b: RumbleRules.Battle, kind: string?, move: number?, g: string?): any
		b.stamina = b.cap
		local plan = light(b)
		plan.acts[1].move, plan.acts[1].target = move or 1, 1
		if kind then
			plan.acts[1].card = giveMove(b, kind)
		end
		local events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, g or "perfect") }) :: { any }
		return firstOf(events, "move")
	end

	it("Sweep hits every standing foe, and its extra press adds no damage", function()
		local b = battle()
		tough(b)
		local e = lion(b, "sweep")
		expect(#e.grades).toBe(2)
		expect(#e.hits).toBe(#b.foes)
		expect(e.card.move).toBe("sweep")
		local each = math.floor(RumbleRules.moveDamage(b.team[1], 1) * RumbleRules.ALL_SHARE)
		for _, h in e.hits do
			expect(h.dmg).toBe(each)
		end
	end)

	it("Double hits again, the nearest standing foe when the first blow fells the target", function()
		local b = battle()
		tough(b)
		local e = lion(b, "double")
		expect(e.hits[1].foe).toBe(1)
		expect(e.again[1].foe).toBe(1)
		expect(e.again[1].dmg).toBe(e.hits[1].dmg)
		local c = battle()
		tough(c)
		c.foes[1].hp = 1
		local f = lion(c, "double")
		expect(f.hits[1].ko).toBe(true)
		expect(f.again[1].foe).toBe(2)
	end)

	it("Drain heals the standing team by half the damage, shared, up to full health", function()
		local b = battle()
		tough(b)
		b.team[1].hp = b.team[1].maxHp - 1
		b.team[2].hp = 1
		local e = lion(b, "drain", 4)
		local each = math.floor(e.hits[1].dmg * RumbleRules.DRAIN_SHARE / 4)
		expect(each >= 2).toBe(true) -- (so the cap below is tested)
		local got = {}
		for _, d in e.drain do
			got[d.unit] = d.amount
		end
		expect(got[1]).toBe(1) -- capped at full health
		expect(got[2]).toBe(each)
		expect(got[3]).toBeNil() -- full: no entry
		expect(got[4]).toBeNil()
		expect(b.team[2].hp).toBe(1 + each)
	end)

	it("leaves the hand once played, sells for 1, and rides the plan string", function()
		local b = battle()
		tough(b)
		local id = giveMove(b, "double")
		lion(b, "double")
		for _, c in b.hand do
			expect(c.move == "double" and c.id ~= id).toBe(false)
		end
		local s = battle()
		tough(s)
		local plan = light(s)
		plan.sell = giveMove(s, "drain")
		expect(RumbleRules.check(s, plan)).toBe(0)
		RumbleRules.resolve(s, plan, { p = pressAll(s, plan, "good") })
		expect(s.stamina).toBe(RumbleRules.STAMINA_START + 2) -- the sale's 1 and Peck's
		local text = "1mw1t1c13"
		local back = RumbleRules.decode(text) :: RumbleRules.Plan
		expect(back.acts[1].card).toBe(13)
		expect(RumbleRules.encode(back)).toBe(text)
	end)

	it("reach counts the presses an all-Perfect turn runs and finds a wasted card", function()
		local b = battle()
		local plan = light(b)
		plan.rumble = true
		plan.acts[1].card = giveMove(b, "double") -- 3 presses
		plan.acts[2].card = give(b, "defense", 1) -- 3 + 1 + 1 + 1 = 6 by then: fires, 2 presses
		plan.acts[3].card = give(b, "utility", 3) -- 8 by then: needs 9, wasted
		local r = RumbleRules.reach(b, plan)
		expect(r.presses).toBe(#pressAll(b, plan, "perfect"))
		expect(r.units[1].extra).toBe(2)
		expect(#r.units[1].move).toBe(3)
		expect(r.units[2].wasted).toBe(false)
		expect(r.units[2].most).toBe(6)
		expect(#r.units[2].power).toBe(2)
		expect(r.units[3].wasted).toBe(true)
		expect(r.units[3].need).toBe(9)
		expect(r.units[3].most).toBe(8)
		expect(#r.units[3].power).toBe(4)
	end)

	it("goes on with no pick when the offer is empty, and still wants one when it is not", function()
		local b = battle()
		b.phase, b.offer = "pick", { b.deck[1] }
		local ok, why = RumbleRules.pick(b, {})
		expect(ok).toBe(false)
		expect(why).toBe("count")
		b.offer = {}
		expect(RumbleRules.pick(b, {})).toBe(true)
		expect(b.level).toBe(2)
	end)

	it("the same item twice is one item (QA sweep, ECO-16)", function()
		local b = battle({ "horn", "horn" })
		expect(#b.items).toBe(1)
		expect(b.items[1].id).toBe("horn")
		local c = battle({ "feather", "feather", "pods" })
		expect(`{#c.items} {c.items[1].id} {c.items[2].id}`).toBe("2 feather pods")
	end)

	it("a refused pick leaves the hand as it was (QA sweep, SRV-1)", function()
		local b = battle()
		b.phase, b.offer = "pick", { b.deck[1], b.deck[2] }
		local hand = #b.hand
		for _, ids in { { b.deck[1].id, 999999 }, { b.deck[1].id, b.deck[1].id } } do
			local ok, why = RumbleRules.pick(b, ids)
			expect(ok).toBe(false)
			expect(why).toBe("card")
			expect(#b.hand).toBe(hand)
			expect(b.phase).toBe("pick")
		end
		expect(RumbleRules.pick(b, { b.deck[1].id, b.deck[2].id })).toBe(true)
		expect(#b.hand >= hand).toBe(true) -- (the next level deals from the hand it carried)
	end)
end)

describe("RumbleRules: the finishers and BEST", function()
	local function deep(t: any): any -- a Battle has no cycles
		if type(t) ~= "table" then
			return t
		end
		local out = {}
		for k, v in t do
			out[k] = deep(v)
		end
		return out
	end

	local function frozen(value: any): any
		if type(value) == "table" and not table.isfrozen(value) then
			table.freeze(value)
			for _, child in value do
				frozen(child)
			end
		end
		return value
	end

	-- A real all-Perfect resolve of a copy of `b`: the meter's gain as `best` counts it, the events and the copy.
	local function real(b: RumbleRules.Battle, plan: RumbleRules.Plan): (number, { any }, RumbleRules.Battle)
		local copy = deep(b)
		local grades = { p = pressAll(copy, plan, "perfect"), mash = RumbleRules.RUMBLE_MASH }
		local events = RumbleRules.resolve(copy, plan, grades) :: { any }
		return events[#events].meter, events, copy -- (a set starts from nothing)
	end

	it("fires every card after all the moves, in team order, so going first wastes none", function()
		local b = battle()
		tough(b)
		local plan = light(b)
		plan.acts[1].card = give(b, "attack", 1)
		plan.acts[2].card = give(b, "defense", 1)
		local power, units = false, {}
		for _, seg in RumbleRules.presses(b, plan) do
			if seg.kind == "power" then
				power = true
				table.insert(units, seg.unit)
			else
				expect(power).toBe(false) -- no move after the first card
			end
		end
		expect(table.concat(units, ",")).toBe("1,2")
		local events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "perfect") }) :: { any }
		local lastMove, lion = 0, nil
		for k, e in events do
			if e.t == "move" then
				lastMove = k
			elseif e.t == "card" and e.unit == 1 then
				lion = e
				expect(k > lastMove).toBe(true)
			end
		end
		expect(lion.fired).toBe(true) -- the old order wasted it after the Lion's 1 press
		expect(lion.chain).toBe(4 + 2) -- every move's press, then its own 2
	end)

	it("passes a card on to the nearest standing foe when the moves felled its own", function()
		local b = battle()
		tough(b)
		b.foes[1].hp = 1 -- the Lion's own move fells it
		local plan = light(b)
		plan.acts[1].card = give(b, "attack", 1)
		local events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "perfect") }) :: { any }
		local card = firstOf(events, "card")
		expect(card.fired).toBe(true)
		expect(card.hits[1].foe).toBe(2)
	end)

	it("keeps a card that comes up after the moves cleared the field: its stamina back, no card fill", function()
		local b = battle()
		b.stamina = 99 -- (the moves' cost is not the point)
		for _, f in b.foes do
			f.hp = 1
		end
		local plan = light(b)
		plan.acts[2].move = 4 -- the Rhino's Quake fells every foe before the cards
		local bare = RumbleRules.best(b, plan)
		local _, _, plain = real(b, plan)
		local id = give(b, "attack", 1)
		plan.acts[1].card = id
		local best = RumbleRules.best(b, plan)
		local gain, events, copy = real(b, plan)
		local card = firstOf(events, "card")
		expect(card.fired).toBe(false)
		expect(card.kept).toBe(true)
		expect(#card.grades).toBe(2) -- its presses still ran (the client asked for them)
		expect(firstOf(events, "wave") ~= nil).toBe(true)
		local held = false
		for _, c in copy.hand do
			held = held or c.id == id
		end
		expect(held).toBe(true)
		expect(copy.stamina).toBe(plain.stamina) -- as if no card was planned
		expect(best).toBe(gain)
		expect(best).toBe(bare) -- no FILL.card, and its two presses score nothing either (QA sweep, PLAY-11)
	end)

	it("checks a part-planned turn with `partial`, refusing all but the unplanned", function()
		local b = battle()
		local plan: RumbleRules.Plan =
			{ acts = { { unit = 1, kind = "move", move = 1, target = 1, card = give(b, "attack", 1) } } }
		local _, why = RumbleRules.check(b, plan)
		expect(why).toBe("unplanned")
		expect(RumbleRules.check(b, plan, true)).toBe(2)
		expect(RumbleRules.best(b, plan) > 0).toBe(true) -- a part-planned turn counts its acts
		plan.acts[1].card = give(b, "attack", 3) -- 6 with 4 in the pool
		_, why = RumbleRules.check(b, plan, true)
		expect(why).toBe("stamina")
		expect(RumbleRules.best(b, plan)).toBe(0) -- refused: 0
	end)

	it("forecasts less from Good presses than from Perfect ones", function()
		local b = battle()
		tough(b)
		local plan = light(b)
		local good, perfect = RumbleRules.forecast(b, plan, "good"), RumbleRules.forecast(b, plan)
		expect(good.damage > 0 and good.damage < perfect.damage).toBe(true)
	end)

	it("gives each dearer move its tradeoff", function()
		local b = battle()
		tough(b)
		fierce(b)
		for _, u in b.team do
			u.def, u.hp, u.maxHp = 0, 10000, 10000 -- (hits worth a dodge, so the turn waits on them)
		end
		b.stamina = 99
		local plan = light(b)
		plan.acts[1].move = 4 -- Savage Rush: the Lion takes half as much again
		plan.acts[2].move = 3 -- Bulwark Slam: every hit comes to the Rhino
		plan.acts[3].move = 2 -- Hex Bolt: every hit on its foe does a quarter more, the Lion's before it too
		local plain = RumbleRules.forecast(b, light(b)).rows[1].damage
		RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "perfect") })
		expect(b.foes[1].hexed).toBe(true)
		expect(plain > 0 and b.team[1].exposed == true and b.team[2].taunt == true).toBe(true)
		for _, d in b.dodges do
			expect(d.unit).toBe(2)
		end
	end)

	it("charges a move its stamina and refuses one it cannot pay", function()
		local b = battle()
		b.stamina = 3
		local plan = light(b)
		plan.acts[1].move = 4
		expect(select(2, RumbleRules.check(b, plan))).toBe("stamina")
		plan.acts[1].move = 3
		expect(RumbleRules.check(b, plan)).toBe(2)
	end)

	it("best never changes the battle", function()
		local b = battle()
		b.stamina, b.rumble = 10, RumbleRules.FULL
		local plan = light(b)
		plan.rumble = true
		plan.acts[1].card = give(b, "attack", 1)
		plan.acts[2].card = give(b, "defense", 1) -- a ★ combo
		plan.acts[3].item, plan.acts[3].ally = 2, 1 -- Acacia Pods on the Lion
		plan.acts[4].item = 1 -- the War Horn
		frozen(b)
		frozen(plan)
		local best = RumbleRules.best(b, plan) -- (a write would throw)
		expect(best > 0).toBe(true)
		expect(RumbleRules.best(b, plan)).toBe(best)
	end)

	it("best is exactly the gain an all-Perfect resolve makes, with RUMBLE! or without", function()
		for _, rumble in { false, true } do
			local b = battle()
			b.stamina = 10
			tough(b) -- (a cleared field would keep the card, not fire it)
			if rumble then
				b.rumble = RumbleRules.FULL
			end
			local plan = light(b)
			plan.rumble = rumble
			for i = 1, 3 do
				plan.acts[i].move = 4 -- 13 presses before the card: it fires
			end
			plan.acts[3].card = give(b, "utility", 3)
			b.stamina = 99 -- (the moves' cost is not the point)
			local best = RumbleRules.best(b, plan)
			local gain, events = real(b, plan)
			expect(firstOf(events, "card").fired).toBe(true)
			expect(best > 0).toBe(true)
			expect(best).toBe(gain)
		end
	end)

	it("best is 0 with no presses, and on an empty plan", function()
		local b = battle()
		b.stamina, b.rumble = 10, 40
		local plan: RumbleRules.Plan = { acts = {} }
		expect(RumbleRules.best(b, plan)).toBe(0)
		for i = 1, 3 do -- (the Titan's guard order is its Roar, which presses and stomps)
			table.insert(plan.acts, { unit = i, kind = "guard" })
		end
		expect(RumbleRules.best(b, plan)).toBe(0)
	end)

	it("best is the set's points whatever the charge", function()
		local b = battle()
		b.stamina = 99
		local plan = light(b)
		for i = 1, 3 do
			plan.acts[i].move = 4
		end
		plan.acts[1].card = give(b, "attack", 1)
		plan.acts[2].card = give(b, "defense", 2)
		local best = RumbleRules.best(b, plan)
		expect(best > 0).toBe(true)
		b.rumble = RumbleRules.CHARGE[#RumbleRules.CHARGE].at
		expect(RumbleRules.best(b, plan)).toBe(best)
	end)

	it("best counts a turn that clears the wave", function()
		local b = battle()
		b.stamina = 10
		for _, f in b.foes do
			f.hp = 1
		end
		local plan = light(b)
		plan.acts[2].move = 4 -- the Rhino's Quake: every foe
		local best = RumbleRules.best(b, plan)
		local gain, events = real(b, plan)
		expect(events[#events].t).toBe("wave")
		expect(best > 0).toBe(true)
		expect(best).toBe(gain)
	end)

	it("best counts a turn that clears the stage, though the meter empties after it", function()
		local b = battle()
		b.stamina = 10
		b.level, b.wave = RumbleRules.LEVELS, #b.waves
		for _, f in b.foes do
			f.hp = 1
		end
		local plan = light(b)
		plan.acts[2].move = 4
		local best = RumbleRules.best(b, plan)
		local gain, events, copy = real(b, plan)
		expect(events[#events].t).toBe("won")
		expect(copy.rumble).toBe(0) -- (why `best` reads the last event's meter)
		expect(best > 0).toBe(true)
		expect(best).toBe(gain)
	end)

	it("forecasts each attack's score and damage: rows that add up to the real all-Perfect turn", function()
		local b = battle()
		tough(b)
		b.stamina = 10
		b.team[3].hp = 1 -- for the Pods
		local plan = light(b)
		plan.acts[1].card = give(b, "attack", 1)
		plan.acts[2].item, plan.acts[2].ally = 2, 3 -- slot 2: the Pods
		frozen(b)
		local f = RumbleRules.forecast(b, plan)
		local gain, events = real(b, plan)
		expect(f.gain).toBe(gain)
		expect(RumbleRules.best(b, plan)).toBe(f.gain)
		local score, damage, moves, cards, items = 0, 0, 0, 0, 0
		for _, row in f.rows do
			score += row.score
			damage += row.damage
			moves += if row.t == "move" then 1 else 0
			cards += if row.t == "card" then 1 else 0
			items += if row.t == "item" then 1 else 0
		end
		expect(math.abs(score - f.gain) < 1e-9).toBe(true)
		expect(damage).toBe(f.damage)
		expect(moves).toBe(#plan.acts)
		expect(cards).toBe(1)
		expect(items).toBe(1)
		local dealt = 0 -- the real turn's damage, every hit counted once
		for _, e in events do
			for _, list in { e.hits or {}, e.again or {} } do
				for _, h in list do
					dealt += h.dmg
				end
			end
		end
		expect(f.damage).toBe(dealt)
		expect(f.heal > 0).toBe(true) -- the Pods' heal on the hurt Flamingo
		for _, row in f.rows do
			if row.t == "move" then
				expect(row.score > 0).toBe(true) -- its Perfect presses
			end
		end
	end)

	it("forecasts nothing for a plan the rules refuse", function()
		local b = battle()
		b.stamina = 0
		local plan = light(b)
		plan.acts[1].card = give(b, "attack", 3) -- 6 stamina it does not have
		local f = RumbleRules.forecast(b, plan)
		expect(f.gain).toBe(0)
		expect(f.damage).toBe(0)
		expect(#f.rows).toBe(0)
	end)
end)

-- Decision 0167: the campaign's battles and the intro's scripted ones.
type Battle = RumbleRules.Battle

-- A Lion, a Rhino and a Flamingo with every stat at `level` (no Titan).
local function trio(level: number?): { StationRules.Owned }
	local out = {}
	for _, s in { "lion", "rhino", "flamingo" } do
		local a = animal(s)
		local trained = {} :: any
		for _, stat in StationConfig.STATS do
			trained[stat] = level or 0
		end
		a.trained = trained
		table.insert(out, a)
	end
	return out
end

local STARTERS = { "a1", "a1", "a1", "d1", "d1", "d1", "u1", "u1", "u1" }

local function kinds(cards: { RumbleRules.Card }): string
	local out = {}
	for _, c in cards do
		table.insert(out, RumbleRules.kindOf(c))
	end
	table.sort(out)
	return table.concat(out, " ")
end

-- The heaviest move of `u` that hurts and that `stamina` still pays for, and its cost.
local function dearest(u: any, stamina: number): (number, number)
	local moves = RumbleRules.MOVES[u.role]
	for k = 4, 2, -1 do
		if moves[k].cost <= stamina and not moves[k].heal then
			return k, moves[k].cost
		end
	end
	return 1, 0
end

-- The bot of decisions 0166 and 0167: every standing animal's heaviest move it can pay for, on the first standing foe, every press
-- `press`, every dodge `dodge`; no cards (it takes the first one offered and never plays it), no items, no Guard,
-- no RUMBLE!. Whether it cleared the stage. `answers` (decision 0177): it also aims at a healer first and Guards the
-- animal a charger rushes.
local function botClears(b: Battle, press: string, dodge: string, answers: boolean?): boolean
	for _ = 1, 2000 do
		if b.phase == "plan" then
			local target = 1
			while b.foes[target].hp <= 0 do
				target += 1
			end
			local rushed = {}
			for j, f in if answers then b.foes else {} do
				if f.hp > 0 and f.tactic == "healer" then
					target = j
				end
				if f.hp > 0 and f.next.name == RumbleRules.RUSH.name then
					rushed[f.target] = true
				end
			end
			local acts, left = {}, b.stamina
			for i, u in b.team do
				if u.hp > 0 and rushed[i] and u.role ~= "titan" then -- (a Titan cannot Guard: it hits on)
					table.insert(acts, { unit = i, kind = "guard" })
				elseif u.hp > 0 then
					local move, cost = dearest(u, left)
					left -= cost
					table.insert(acts, { unit = i, kind = "move", move = move, target = target })
				end
			end
			local plan = { acts = acts }
			RumbleRules.resolve(b, plan, { p = pressAll(b, plan, press) })
		elseif b.phase == "dodge" then
			RumbleRules.dodge(b, table.create(#b.dodges, dodge))
		elseif b.phase == "pick" then
			RumbleRules.pick(b, if b.offer[1] then { b.offer[1].id } else {})
		else
			break
		end
	end
	return b.phase == "cleared"
end

-- The last wave down to one foe on its last point of health: any hit wins the level.
local function nearlyWon(b: Battle)
	b.wave = #b.waves
	b.foes = { b.foes[1] }
	b.foes[1].hp = 1
end

describe("RumbleRules: strength by battle number (decision 0167)", function()
	it("numbers a battle by its stage and level, as the War Map numbers its waves", function()
		expect(RumbleRules.number(1, 1)).toBe(1)
		expect(RumbleRules.number(3, 10)).toBe(30)
		expect(RumbleRules.number(10, 10)).toBe(100)
	end)

	it("sizes a campaign battle's foes by its number: two very different teams meet the same foes", function()
		local weak = { animal("jackal"), animal("tortoise"), animal("meerkat") }
		local strong = trio(140)
		table.insert(strong, animal("elephant"))
		for _, stage in { 1, 4, 10 } do
			local a = RumbleRules.new(weak, nil, {}, 77, { stage = stage, campaign = true }) :: Battle
			local b = RumbleRules.new(strong, 4, {}, 77, { stage = stage, campaign = true }) :: Battle
			expect(a.campaign).toBe(true)
			expect(#a.foes).toBe(#b.foes)
			for i, f in a.foes do
				expect(`{f.id} {f.maxHp} {f.dmg}`).toBe(`{b.foes[i].id} {b.foes[i].maxHp} {b.foes[i].dmg}`)
			end
		end
		-- the admin test still sizes them from the team, so any team can try any region
		local a = RumbleRules.new(weak, nil, {}, 77) :: Battle
		local b = RumbleRules.new(strong, 4, {}, 77) :: Battle
		expect(a.campaign).toBeNil()
		expect(b.foes[1].maxHp > 2 * a.foes[1].maxHp).toBe(true)
	end)

	it("sizes them from the power of the wave of that number, a boss battle's above the next region's first", function()
		local size = RumbleRules.SIZE
		for _, n in { 1, 37, 100 } do
			local hp, dmg = RumbleRules.sized(n)
			local p = LevelRules.power(n)
			expect(near(hp, size.hp[1] * p ^ size.hp[2], 1e-9)).toBe(true)
			expect(near(dmg, size.dmg[1] * p ^ size.dmg[2], 1e-9)).toBe(true)
		end
		local hp9, hp10, hp11 = RumbleRules.sized(9), RumbleRules.sized(10), RumbleRules.sized(11)
		expect(hp10 > hp11 and hp11 > hp9).toBe(true)
		-- within a stage a level's own growth is on top, as in the admin test
		local b = RumbleRules.new(trio(), nil, {}, 5, { stage = 4, campaign = true }) :: Battle -- (a region with no ease)
		local hp, dmg = RumbleRules.sized(31)
		local by = RumbleRules.STAGES[4].campaign :: number
		local knight = RumbleRules.KINDS.knight
		for _, f in b.foes do
			local kind = RumbleRules.KINDS[(StationConfig.foe(f.id) :: any).kind]
			local hits, share = RumbleRules.HITS + RumbleRules.HITS_LEVEL, RumbleRules.SHARE + RumbleRules.SHARE_LEVEL
			expect(f.maxHp).toBe(math.floor(dmg * hits * kind.hp * by))
			expect(f.dmg).toBe(math.floor(hp * share * kind.dmg * by))
		end
		expect(knight.hp).toBe(1)
	end)

	it("is the admin test's fight for a team of that power: a trio's own numbers are near SIZE's", function()
		local size = RumbleRules.SIZE
		for _, names in
			{ { "lion", "rhino", "flamingo" }, { "jackal", "tortoise", "meerkat" }, { "cheetah", "rhino", "giraffe" } }
		do
			for _, level in { 0, 15, 70, 140 } do
				local team, hp, dmg = {}, 0, 0
				for _, s in names do
					local a = animal(s)
					local trained = {} :: any
					for _, stat in StationConfig.STATS do
						trained[stat] = level
					end
					a.trained = trained
					table.insert(team, a)
					local bonus = RumbleData.LEVEL_BONUS -- SIZE is fitted to the stats alone (decision 0188)
					RumbleData.LEVEL_BONUS = 0
					local u = RumbleRules.unit(a)
					RumbleData.LEVEL_BONUS = bonus
					hp, dmg = hp + u.maxHp / #names, dmg + u.dmg / #names
				end
				local p = BattleRules.teamPower(team)
				local byHp, byDmg = size.hp[1] * p ^ size.hp[2] / hp, size.dmg[1] * p ^ size.dmg[2] / dmg
				expect(byHp > 0.7 and byHp < 1.4).toBe(true)
				expect(byDmg > 0.7 and byDmg < 1.4).toBe(true)
			end
		end
	end)

	it(
		"softens regions 1 to 3 and no other: their foes' health and hits times their ease, in the admin test too",
		function()
			local eases = {}
			for k, st in RumbleRules.STAGES do
				table.insert(eases, tostring(st.ease or 1))
				expect(k > 3 or (st.ease :: number) < 1).toBe(true)
			end
			-- region 2 as soft as region 1 nearly (SHANNON, 2026-12-08), region 3 halfway back to full strength
			expect(table.concat(eases, " ")).toBe("0.5 0.55 0.8 1 1 1 1 1 1 1")
			for stage = 1, 3 do
				local ease = RumbleRules.STAGES[stage].ease :: number
				for _, campaign in { false, true } do
					local soft = RumbleRules.new(trio(), nil, {}, 9, { stage = stage, campaign = campaign }) :: Battle
					RumbleRules.STAGES[stage].ease = nil
					local plain = RumbleRules.new(trio(), nil, {}, 9, { stage = stage, campaign = campaign }) :: Battle
					RumbleRules.STAGES[stage].ease = ease
					for i, f in soft.foes do
						expect(near(f.maxHp, plain.foes[i].maxHp * ease, 1)).toBe(true)
						expect(near(f.dmg, plain.foes[i].dmg * ease, 1)).toBe(true)
					end
				end
			end
		end
	)

	it("makes each region's foes stronger in a campaign battle only, by its `campaign` (decision 0188)", function()
		for stage, st in RumbleRules.STAGES do
			local by, own = st.campaign or 1, st.campaign
			expect(stage == 1 or by > 1).toBe(true)
			for _, campaign in { true, false } do
				local sized = RumbleRules.new(trio(), nil, {}, 9, { stage = stage, campaign = campaign }) :: Battle
				st.campaign = nil
				local plain = RumbleRules.new(trio(), nil, {}, 9, { stage = stage, campaign = campaign }) :: Battle
				st.campaign = own
				for i, f in sized.foes do -- (the admin test sizes foes from the team: it is as it was)
					local times = if campaign then by else 1
					-- (each is rounded down, so the plain one's lost fraction is multiplied too)
					expect(near(f.maxHp, plain.foes[i].maxHp * times, times + 1)).toBe(true)
					expect(near(f.dmg, plain.foes[i].dmg * times, times + 1)).toBe(true)
				end
			end
		end
	end)

	-- Decision 0188: each region asks for an animal level (NEEDS). A team of rare animals and the free Elephant,
	-- every stat at that level, the bot of decision 0167 (which answers healers and chargers), pressing Great.
	local function fighters(names: { string }, level: number): { StationRules.Owned }
		local team = {}
		for _, s in names do
			local a = animal(s)
			local trained = {} :: any
			for _, stat in StationConfig.STATS do
				trained[stat] = level
			end
			a.trained = trained
			table.insert(team, a)
		end
		return team
	end
	local RARE, COMMON = RumbleRules.REFERENCE, { "jackal", "tortoise", "meerkat", "elephant" }
	local function clears(names: { string }, stage: number, level: number, grade: string): number
		local team = fighters(names, level)
		local wins = 0
		for seed = 1, 20 do
			local b = RumbleRules.new(team, 4, {}, seed * 7717, { stage = stage, campaign = true }) :: Battle
			wins += if botClears(b, grade, grade, true) then 1 else 0
		end
		return wins
	end

	it(
		"lets a brand new team, three commons and no Titan, win region 1 untrained and region 2 with a little training",
		function()
			local function wins(stage: number, level: number, grade: string): number
				local team, n = fighters({ "jackal", "tortoise", "meerkat" }, level), 0
				for seed = 1, 20 do
					local b = RumbleRules.new(team, nil, {}, seed * 7717, { stage = stage, campaign = true }) :: Battle
					n += if botClears(b, grade, grade, true) then 1 else 0
				end
				return n
			end
			expect(RumbleRules.NEEDS[1]).toBe(0)
			expect(wins(1, 0, "good") >= 14).toBe(true)
			expect(wins(2, RumbleRules.NEEDS[2], "great") >= 12).toBe(true)
			expect(wins(2, RumbleRules.NEEDS[2] + 4, "good") >= 12).toBe(true)
			expect(wins(2, 0, "good") <= 3).toBe(true) -- (training is asked for)
		end
	)

	it("asks for the animal level each region names: clears at it, and loses 8 levels short", function()
		for stage = 3, #RumbleRules.STAGES do
			local need = RumbleRules.NEEDS[stage]
			expect(need >= RumbleRules.NEEDS[stage - 1] + 4).toBe(true)
			expect(`{stage} {clears(RARE, stage, need, "great") >= 12}`).toBe(`{stage} true`)
			expect(`{stage} {clears(RARE, stage, need - 8, "great") <= 3}`).toBe(`{stage} true`)
		end
	end)

	it("colours a region by the team against rare animals at its level, War Camp and rarity counted", function()
		for stage = 3, #RumbleRules.STAGES do
			local need = RumbleRules.NEEDS[stage]
			local words = {}
			for _, level in { need - 8, need, need + 8 } do
				table.insert(words, RumbleRules.odds(fighters(RARE, level), stage))
			end
			expect(`{stage} {table.concat(words, " ")}`).toBe(`{stage} hard even easy`)
		end
		expect(RumbleRules.odds(fighters(COMMON, 16), 5)).toBe("hard") -- (commons need more levels)
		local camped = fighters(COMMON, 16)
		for _, a in camped do
			(a :: any).camp = { attack = 200, health = 200, charge = 100 }
		end
		expect(RumbleRules.odds(camped, 5)).toBe("easy")
		expect(RumbleRules.odds(fighters(COMMON, 0), 1)).toBe("easy") -- (a region that asks for no level)
		expect(RumbleRules.odds({}, 1)).toBe("hard") -- (no team)
		expect(RumbleRules.teamLevel(fighters(RARE, 12))).toBe(12)
	end)

	it("lets a trio at an even match that presses Good and dodges Good finish region 1 in 18 runs of 20", function()
		local wins = 0
		for seed = 1, 20 do
			local b = RumbleRules.new(trio(), nil, {}, seed * 7717) :: Battle
			wins += if botClears(b, "good", "good") then 1 else 0
		end
		expect(wins >= 18).toBe(true)
	end)

	it("lets that trio finish region 2 in 12 runs of 20, and a team of four with a Titan region 3", function()
		local four = trio()
		table.insert(four, animal("elephant"))
		for stage, team in { [2] = trio(), [3] = four } do
			local wins = 0
			for seed = 1, 20 do
				local b = RumbleRules.new(team, if #team == 4 then 4 else nil, {}, seed * 7717, { stage = stage }) :: Battle
				wins += if botClears(b, "good", "good") then 1 else 0
			end
			expect(`{stage} {wins >= 12}`).toBe(`{stage} true`)
		end
	end)
end)

describe("RumbleRules: the player's cards and what is locked (decision 0167)", function()
	it("fields the cards the player owns as the deck, by kind, and the test deck without", function()
		expect(table.concat(RumbleRules.CARD_KINDS, " ")).toBe("a1 a2 a3 d1 d2 d3 u1 u2 u3 sweep double drain")
		for _, kind in RumbleRules.CARD_KINDS do -- a kind names its card and back
			expect(RumbleRules.kindOf(RumbleRules.ofKind(kind) :: RumbleRules.Card)).toBe(kind)
		end
		expect(RumbleRules.ofKind("junk")).toBeNil()
		local b = RumbleRules.new(trio(), nil, {}, 5, { deck = { "a1", "a1", "d2", "u3", "sweep", "junk" } }) :: Battle
		expect(#b.deck).toBe(5)
		for i, c in b.deck do
			expect(c.id).toBe(i)
		end
		expect(kinds(b.deck)).toBe("a1 a1 d2 sweep u3")
		expect(b.deck[3].suit .. b.deck[3].stars).toBe("defense2")
		expect(b.deck[5].move).toBe("sweep")
		expect(#b.hand).toBe(4)
		-- the nine starter cards: a hand of four, and an offer of four of the other five after a level
		b = RumbleRules.new(trio(), nil, {}, 5, { deck = STARTERS }) :: Battle
		expect(#b.deck).toBe(9)
		nearlyWon(b)
		local plan = light(b)
		RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
		expect(b.phase).toBe("pick")
		expect(#b.offer).toBe(4)
		-- no cards at all: no hand, and a won level goes on with no pick
		b = RumbleRules.new(trio(), nil, {}, 5, { deck = {} }) :: Battle
		expect(#b.hand).toBe(0)
		nearlyWon(b)
		plan = light(b)
		RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
		expect(RumbleRules.pick(b, {})).toBe(true)
		expect(b.level).toBe(2)
	end)

	it("refuses a sale and an item and forms no combo while locked", function()
		local function planned(locked: boolean): (Battle, RumbleRules.Plan, number)
			local team = { animal("lion"), animal("rhino"), animal("flamingo"), animal("elephant") }
			local b = RumbleRules.new(team, 4, { "pods", "horn" }, 12345, { locked = locked }) :: Battle
			tough(b)
			b.stamina = 10
			local plan = light(b)
			plan.acts[1].card = give(b, "attack", 1)
			plan.acts[2].card = give(b, "defense", 1)
			return b, plan, give(b, "utility", 1)
		end
		local b, plan, spare = planned(true)
		expect(b.locked).toBe(true)
		expect(RumbleRules.check(b, plan)).toBe(4)
		plan.sell = spare
		expect(select(2, RumbleRules.check(b, plan))).toBe("locked")
		plan.sell = nil
		plan.acts[3].item, plan.acts[3].ally = 1, 1
		expect(select(2, RumbleRules.check(b, plan))).toBe("locked")
		plan.acts[3].item, plan.acts[3].ally = nil, nil
		expect(#RumbleRules.combos(b, plan)).toBe(0)
		local events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "perfect") }) :: { any }
		expect(firstOf(events, "card").fired).toBe(true)
		expect(firstOf(events, "combo")).toBeNil()
		-- the same turn in a battle that is not locked
		b, plan, spare = planned(false)
		expect(b.locked).toBeNil()
		expect(#RumbleRules.combos(b, plan)).toBe(1)
		plan.sell = spare
		plan.acts[3].item, plan.acts[3].ally = 1, 1
		expect(RumbleRules.check(b, plan)).toBe(4)
		events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "perfect") }) :: { any }
		expect(firstOf(events, "combo") ~= nil).toBe(true)
	end)
end)

describe("RumbleRules: a run's stars and its snapshot (decision 0167)", function()
	it("stars a won level: the win, nobody knocked out in it, a level rating of S or better", function()
		local function win(b: Battle, press: string): any
			nearlyWon(b)
			local plan = light(b)
			return firstOf(RumbleRules.resolve(b, plan, { p = pressAll(b, plan, press) }) :: { any }, "won")
		end
		local b = battle()
		expect(#b.stars).toBe(0)
		expect(b.fell).toBe(false)
		expect(win(b, "good").stars).toBe(2) -- Good presses score nothing: a D
		expect(b.stars[1]).toBe(2)
		-- a knock-out in the level costs a star, and the next level starts clean
		b = battle()
		tough(b)
		for _, u in b.team do
			u.hp = math.min(u.hp, 1)
		end
		b.team[4].hp = b.team[4].maxHp
		local plan = light(b)
		RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
		RumbleRules.dodge(b, table.create(#b.dodges, "miss"))
		expect(b.fell).toBe(true)
		expect(b.phase).toBe("plan")
		expect(win(b, "good").stars).toBe(1)
		RumbleRules.pick(b, { b.offer[1].id })
		expect(b.fell).toBe(false)
		expect(win(b, "good").stars).toBe(2)
		expect(table.concat(b.stars, "")).toBe("12")
		-- S or better over the level: the third star
		b = battle()
		b.points += RumbleRules.RANKS[RumbleRules.S_TIER].at
		expect(win(b, "perfect").stars).toBe(3)
		local level = RumbleRules.overall(b)
		expect(level.rank).toBe("S")
		-- a restart starts the run's stars again
		b.phase = "lost"
		RumbleRules.restart(b)
		expect(#b.stars).toBe(0)
	end)

	it("keeps each level's start as a snapshot of plain data, whatever happens in the level", function()
		local b = RumbleRules.new(trio(), nil, {}, 4242, { stage = 3, campaign = true, deck = STARTERS }) :: Battle
		local first = RumbleRules.snapshot(b)
		expect(`{first.stage} {first.level} {first.seed} {#first.hp} {#first.hand} {#first.stars}`).toBe(
			"3 1 4242 3 4 0"
		)
		expect(first.points + first.sets + first.charge).toBe(0)
		b.team[2].hp = 10
		b.points, b.sets, b.rumble = 55.5, 4, 61.25
		nearlyWon(b)
		local plan = light(b)
		RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
		expect(RumbleRules.snapshot(b)).toBe(first) -- the level's start still
		RumbleRules.pick(b, { b.offer[1].id })
		local snap = RumbleRules.snapshot(b)
		expect(snap.level).toBe(2)
		expect(#snap.hand).toBe(5)
		expect(table.concat(snap.stars, "")).toBe("2") -- level 1's: won with nobody knocked out
		expect(snap.hp[1]).toBe(1)
		expect(snap.hp[2]).toBe(math.ceil(b.team[2].maxHp * RumbleRules.FLOOR) / b.team[2].maxHp)
		expect(snap.points).toBe(b.points)
		expect(snap.sets).toBe(5)
		expect(snap.charge).toBe(b.rumble)
		for key, v in snap :: any do -- nothing but numbers, strings and lists of them
			for _, x in if type(v) == "table" then v else { v } do
				expect(`{key} {type(x) == "number" or type(x) == "string"}`).toBe(`{key} true`)
			end
		end
		b.team[1].hp, b.points = 1, b.points + 9
		table.remove(b.hand)
		expect(RumbleRules.snapshot(b)).toBe(snap)
		expect(#snap.hand).toBe(5)
	end)

	it(
		"resumes a snapshot: the same level, hand, health and score, dealt from a new seed; a team of another size gets nothing",
		function()
			local opts: RumbleRules.Options = { stage = 3, campaign = true, deck = STARTERS, locked = true }
			local b = RumbleRules.new(trio(), nil, {}, 4242, opts) :: Battle
			b.team[2].hp = 10
			b.points, b.sets, b.rumble = 55.5, 4, 61.25
			nearlyWon(b)
			local plan = light(b)
			RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
			RumbleRules.pick(b, { b.offer[1].id, b.offer[2].id })
			local snap = RumbleRules.snapshot(b)
			-- (the stage is the snapshot's, whatever `new` is given; the seed is the new one, so leaving a level and
			-- coming back does not replay the draws already seen: QA sweep, SRV-6)
			local again = table.clone(opts)
			again.stage, again.resume = 9, snap
			local back = RumbleRules.new(trio(), nil, {}, 999, again) :: Battle
			expect(`{back.stage} {back.level} {back.seed} {back.wave} {back.turn} {back.phase}`).toBe(
				"3 2 999 1 1 plan"
			)
			expect(back.campaign and back.locked).toBe(true)
			expect(#back.waves).toBe(#b.waves)
			expect(#back.foes).toBe(#b.foes)
			expect(kinds(back.hand)).toBe(kinds(b.hand))
			expect(#back.hand).toBe(6)
			for i, u in b.team do
				expect(back.team[i].hp).toBe(u.hp)
			end
			expect(`{back.points} {back.sets} {back.rumble} {back.stamina}`).toBe(
				`{b.points} {b.sets} {b.rumble} {b.stamina}`
			)
			expect(back.mark.points).toBe(b.points)
			expect(table.concat(back.stars, "")).toBe(table.concat(b.stars, ""))
			local resnap = RumbleRules.snapshot(back)
			expect(table.concat(resnap.hp, " ")).toBe(table.concat(snap.hp, " "))
			expect(table.concat(resnap.hand, " ") ~= "").toBe(true)
			-- a restart of the resumed battle is a whole stage from level 1 with a fresh team
			back.phase = "lost"
			RumbleRules.restart(back)
			expect(`{back.level} {back.team[2].hp == back.team[2].maxHp} {#back.hand}`).toBe("1 true 4")
			-- a team of another size: the run is gone
			local pair = trio()
			table.remove(pair)
			again.resume = snap
			expect(RumbleRules.new(pair, nil, {}, 999, again)).toBeNil()
			-- a card that is no longer owned is not in the resumed hand
			again.deck = { "a1" }
			expect(#(RumbleRules.new(trio(), nil, {}, 999, again) :: Battle).hand).toBe(1)
		end
	)
end)

describe("RumbleRules: a scripted battle (decision 0167, the intro's)", function()
	local function scripted(script: RumbleRules.Script): Battle
		local team = { animal("lion"), animal("rhino"), animal("flamingo"), animal("elephant") }
		return RumbleRules.new(team, 4, {}, 12345, { scripted = script, locked = true }) :: Battle
	end

	it("fields its foes as one wave, its hand and its charge, and ends cleared when they fall", function()
		local b =
			scripted({ foes = { "shadow_knight", "*dark_drake", "shadow_archer" }, hand = { "a1", "u2" }, charge = 90 })
		expect(`{#b.waves} {#b.foes} {b.foes[2].id} {b.foes[2].boss} {b.foes[2].card ~= nil}`).toBe(
			"1 3 dark_drake true true"
		)
		expect(kinds(b.hand)).toBe("a1 u2")
		expect(#b.deck).toBe(2)
		expect(b.rumble).toBe(90)
		nearlyWon(b)
		local plan = light(b)
		local events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") }) :: { any }
		expect(b.phase).toBe("cleared")
		expect(firstOf(events, "won").stage ~= nil).toBe(true)
	end)

	it("blesses the team's health and sizes the foes without it, times the script's own numbers", function()
		local plain = scripted({ foes = { "shadow_knight" }, hand = {} })
		local b = scripted({ foes = { "shadow_knight" }, hand = {}, health = 4, hp = 0.5, dmg = 2 })
		for i, u in b.team do
			expect(u.maxHp).toBe(plain.team[i].maxHp * 4)
			expect(u.hp).toBe(u.maxHp)
		end
		expect(near(b.foes[1].maxHp, plain.foes[1].maxHp * 0.5, 1)).toBe(true)
		expect(near(b.foes[1].dmg, plain.foes[1].dmg * 2, 1)).toBe(true)
		-- (a scripted battle is not softened by region 1's ease)
		local hits, share = RumbleRules.HITS + RumbleRules.HITS_LEVEL, RumbleRules.SHARE + RumbleRules.SHARE_LEVEL
		expect(plain.foes[1].maxHp).toBe(math.floor(plain.base.dmg * hits))
		expect(plain.foes[1].dmg).toBe(math.floor(plain.base.hp * share))
	end)

	it("lets a Miss press land at the script's floor, and a team that cannot fall keep its last health", function()
		local b = scripted({ foes = { "shadow_knight", "ogre_enforcer" }, hand = {}, floor = 0.4, immortal = true })
		tough(b)
		for _, u in b.team do
			u.hp = 2
		end
		local plan = light(b)
		local events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "miss") }) :: { any }
		local move = firstOf(events, "move")
		expect(move.hits[1].dmg).toBe(math.floor(RumbleRules.moveDamage(b.team[1], 1) * 0.4))
		expect(b.phase).toBe("dodge")
		RumbleRules.dodge(b, table.create(#b.dodges, "miss"))
		expect(b.phase).toBe("plan")
		expect(b.fell).toBe(false)
		for _, u in b.team do
			expect(u.hp >= 1).toBe(true)
		end
		-- without a floor a Miss lands its own pay (decision 0188)
		local bare = scripted({ foes = { "shadow_knight" }, hand = {} })
		tough(bare)
		plan = light(bare)
		events = RumbleRules.resolve(bare, plan, { p = pressAll(bare, plan, "miss") }) :: { any }
		local soft = math.floor(RumbleRules.moveDamage(bare.team[1], 1) * RumbleRules.PAY.miss)
		expect(firstOf(events, "move").hits[1].dmg).toBe(soft)
	end)

	it("blocks every hit by itself when asked: no dodge phase, the hits in the turn's events", function()
		local b = scripted({ foes = { "shadow_knight", "shadow_archer" }, hand = {}, block = true })
		tough(b)
		local plan = light(b)
		expect(#RumbleRules.forecast(b, plan).rows).toBe(4) -- (the blocks are no rows of the forecast)
		local events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") }) :: { any }
		expect(`{b.phase} {b.turn} {#b.dodges}`).toBe("plan 2 0")
		local blocks = 0
		for _, e in events do
			if e.t == "hit" then
				blocks += 1
				expect(`{e.auto} {e.dmg} {e.grade}`).toBe("true 0 great")
			end
		end
		expect(blocks).toBe(4) -- a Slash and a Volley of three
		for _, u in b.team do
			expect(u.hp).toBe(u.maxHp)
		end
		expect(#b.pays).toBe(4) -- the moves' presses only: a block is not graded
	end)

	it("has RUMBLE! ready from the script's turn on whatever was pressed", function()
		local b = scripted({ foes = { "shadow_knight" }, hand = {}, charge = 90, ready = 2, immortal = true })
		tough(b)
		local plan = light(b)
		plan.rumble = true
		expect(select(2, RumbleRules.check(b, plan))).toBe("rumble")
		plan.rumble = nil
		RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "miss") })
		RumbleRules.dodge(b, table.create(#b.dodges, "miss")) -- (a hit let through costs charge)
		expect(`{b.turn} {b.rumble}`).toBe(`2 {RumbleRules.FULL}`)
		plan.rumble = true
		expect(RumbleRules.check(b, plan)).toBe(0)
	end)
end)

describe("RumbleRules: in a battle (decision 0168, batch 5)", function()
	it(
		"scores nothing for an attack that comes up with no foe left, and takes nothing off for its Misses (PLAY-11)",
		function()
			local function turn(late: string): (RumbleRules.Battle, { any })
				local b = battle()
				for _, f in b.foes do
					f.hp = 1
				end
				b.stamina = 6 -- Quake's 4 and the move card's 2
				local plan = light(b)
				plan.acts[2].move = 4 -- the Rhino's Quake fells every foe: the Flamingo and the Elephant hit nothing
				plan.acts[3].card = giveMove(b, "double")
				local p = {}
				for _, seg in RumbleRules.presses(b, plan) do
					for _ = 1, #seg.presses do
						table.insert(p, if seg.unit > 2 then late else "perfect")
					end
				end
				return b, RumbleRules.resolve(b, plan, { p = p }) :: { any }
			end
			local b, events = turn("miss")
			local hit, idle = b.set, 0
			for _, e in events do
				if e.t == "move" and e.idle then
					idle += 1
					expect(#e.hits).toBe(0)
					expect(e.unit > 2).toBe(true)
				end
			end
			expect(idle).toBe(2)
			expect(#b.pays).toBe(1 + 4) -- the Lion's press and the Quake's four: the letter leaves the rest out
			local move = false
			for _, c in b.hand do
				move = move or c.move == "double"
			end
			expect(move).toBe(true) -- the move card on an idle move stays in the hand
			-- and its stamina came back (the next wave's turn has begun: one turn's stamina on top, and five Perfects'
			-- streak)
			expect(b.stamina).toBe(RumbleRules.MOVES.defense[4].cost - 2 + RumbleRules.STAMINA_TURN + 1)
			expect((turn("perfect")).set).toBe(hit) -- Perfect or Miss, the presses that hit nothing score the same
			-- Mend is no attack: it still heals and scores with the field clear
			b = battle()
			for _, f in b.foes do
				f.hp = 1
			end
			b.team[1].hp = 1
			b.stamina = 99
			local plan = light(b)
			plan.acts[2].move, plan.acts[3].move = 4, 3 -- Quake, then Mend
			events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "perfect") }) :: { any }
			expect(events[3].heal ~= nil and events[3].idle == nil).toBe(true)
		end
	)

	it("forecasts each row's strikes, and marks an attack that would hit nothing (PLAY-13, PLAY-11)", function()
		local b = battle()
		tough(b)
		b.foes[1].hp = 5
		local rows = RumbleRules.forecast(b, light(b)).rows
		expect(`{rows[1].hits[1].foe} {rows[1].hits[1].dmg} {rows[1].hits[1].ko}`).toBe("1 5 true")
		expect(rows[2].hits[1].foe).toBe(2) -- the next animal's hit passes on to the nearest foe standing
		for _, f in b.foes do
			f.hp = 1
		end
		local plan = light(b)
		plan.acts[2].move = 4
		rows = RumbleRules.forecast(b, plan).rows
		expect(`{rows[3].idle} {rows[3].score} {#rows[3].hits}`).toBe("true 0 0")
		expect(rows[2].idle).toBe(nil)
	end)

	it("asks rank A for the third star in regions 1 and 2, and S from region 3 (ECO-14)", function()
		expect(RumbleRules.starTier(1)).toBe(RumbleRules.S_TIER - 1)
		expect(RumbleRules.starTier(2)).toBe(RumbleRules.S_TIER - 1)
		expect(RumbleRules.starTier(3)).toBe(RumbleRules.S_TIER)
		local function stars(stage: number): number
			local b = RumbleRules.new({ animal("lion"), animal("rhino") }, nil, {}, 7, { stage = stage }) :: Battle
			nearlyWon(b)
			b.points += RumbleRules.RANKS[RumbleRules.S_TIER - 1].at -- a level rated A, under S
			local plan = light(b)
			local won = firstOf(RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") }) :: { any }, "won")
			expect(won.overall.rank).toBe("A")
			return won.stars
		end
		expect(stars(1)).toBe(3)
		expect(stars(2)).toBe(3)
		expect(stars(3)).toBe(2)
	end)

	it("starts a stage with RUMBLE! part charged by the War Drums (ECO-11)", function()
		expect(RumbleRules.headStart(100)).toBe(0)
		expect(RumbleRules.headStart(110)).toBe(5)
		expect(RumbleRules.headStart(150)).toBe(25)
		for _, u in StationConfig.UPGRADES do -- and no upgrade's words still name the waves
			expect(`{u.id} {string.find(u.gives, "in waves") or string.find(u.gives, "from waves")}`).toBe(`{u.id} nil`)
		end
		local function team(charge: number?): { StationRules.Owned }
			local out = { animal("lion"), animal("rhino") }
			for _, a in out do
				(a :: any).camp = if charge then { attack = 100, health = 100, charge = charge } else nil
			end
			return out
		end
		expect((RumbleRules.new(team(nil), nil, {}, 7) :: Battle).rumble).toBe(0)
		local b = RumbleRules.new(team(150), nil, {}, 7) :: Battle
		expect(b.rumble).toBe(25)
		expect(b.rumble < RumbleRules.FULL).toBe(true) -- a head start, never a free RUMBLE!
		b.phase = "lost"
		RumbleRules.restart(b)
		expect(b.rumble).toBe(25) -- each time the stage starts
		local snap = table.clone(RumbleRules.snapshot(b))
		snap.level, snap.charge = 3, 60
		local resumed = RumbleRules.new(team(150), nil, {}, 7, { resume = snap }) :: Battle
		expect(resumed.rumble).toBe(60) -- a kept run goes on with the charge it had
		-- the intro's battles keep their script's charge
		local script = { foes = { "shadow_knight" }, hand = {}, charge = 90 }
		expect((RumbleRules.new(team(150), nil, {}, 7, { scripted = script }) :: Battle).rumble).toBe(90)
	end)

	it("leaves a Spectral animal on 1 health at its first knockout of a level (ECO-11)", function()
		local ghost = animal("lion");
		(ghost :: any).coat = "spectral"
		local b = RumbleRules.new({ ghost, animal("rhino") }, nil, {}, 7) :: Battle
		expect(b.team[1].spectral).toBe(true)
		expect(b.team[2].spectral).toBe(nil)
		local function struck(): any
			tough(b)
			fierce(b)
			b.foes = { b.foes[1] }
			b.foes[1].target, b.foes[1].next = 1, { name = "Slash", kind = "dir", hits = 1, mult = 1 }
			local plan = light(b)
			RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
			return firstOf(RumbleRules.dodge(b, table.create(#b.dodges, "miss")) :: { any }, "hit")
		end
		local full = b.team[1].hp
		local e = struck()
		expect(`{e.spared} {e.dmg} {b.team[1].hp} {b.fell}`).toBe(`true {full - 1} 1 false`)
		e = struck() -- once: the next one knocks it out
		expect(`{e.spared} {b.team[1].hp} {b.fell}`).toBe("nil 0 true")
		-- the next level it holds again
		nearlyWon(b)
		local plan = light(b)
		RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
		RumbleRules.pick(b, if b.offer[1] then { b.offer[1].id } else {})
		expect(b.team[1].spared).toBe(nil)
		expect(struck().spared).toBe(true)
		-- a plain coat is knocked out
		b = RumbleRules.new({ animal("lion"), animal("rhino") }, nil, {}, 7) :: Battle
		expect(`{struck().spared} {b.team[1].hp}`).toBe("nil 0")
	end)

	it("gives a level one more stamina at its start for each animal in a coat that starts charged (ECO-11)", function()
		local function team(n: number): { StationRules.Owned }
			local out = { animal("lion"), animal("rhino"), animal("flamingo") }
			for i = 1, n do
				(out[i] :: any).coat = "galaxy"
			end
			return out
		end
		local plain = RumbleRules.new(team(0), nil, {}, 7) :: Battle
		expect(plain.stamina).toBe(RumbleRules.STAMINA_START)
		expect(plain.team[1].charged).toBe(nil)
		local b = RumbleRules.new(team(2), nil, {}, 7) :: Battle
		expect(b.team[1].charged).toBe(true)
		expect(b.stamina).toBe(RumbleRules.STAMINA_START + 2 * RumbleRules.CHARGED_STAMINA)
		b.cap = RumbleRules.STAMINA_START + 1
		nearlyWon(b)
		local plan = light(b)
		RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
		RumbleRules.pick(b, if b.offer[1] then { b.offer[1].id } else {})
		expect(`{b.level} {b.stamina}`).toBe(`2 {b.cap}`) -- every level, and never past the cap
	end)
end)

describe("RumbleRules: menus and words (decision 0168, batch 7)", function()
	-- A Lion, a Rhino, a Flamingo and an Elephant with Stamina at `level` and nothing else trained.
	local function swimmers(level: number): { StationRules.Owned }
		local team = {}
		for _, s in { "lion", "rhino", "flamingo", "elephant" } do
			local a = animal(s)
			a.trained = { speed = 0, strength = 0, stamina = level, mana = 0, health = 0, defence = 0 }
			table.insert(team, a)
		end
		return team
	end
	local function summed(team: { StationRules.Owned }): number
		local sum = 0
		for _, a in team do
			sum += StationRules.stat(a, "stamina")
		end
		return sum
	end

	it("brings one more stamina in a turn for every 600 of the team's Stamina, two at most (ECO-12)", function()
		expect(`{RumbleRules.STAMINA_GAIN} {RumbleRules.GAIN_MAX}`).toBe("600 2")
		local gains = {}
		for _, level in { 0, 10, 30, 70, 140 } do
			local team = swimmers(level)
			local b = RumbleRules.new(team, 4, {}, 7) :: Battle
			expect(b.gain).toBe(
				RumbleRules.STAMINA_TURN + math.min(RumbleRules.GAIN_MAX, summed(team) // RumbleRules.STAMINA_GAIN)
			)
			table.insert(gains, tostring(b.gain))
		end
		expect(table.concat(gains, " ")).toBe("2 2 3 3 4")
	end)

	it("grows the room, the start and what Guard gives back with the team's Stamina, with no limit", function()
		for _, level in { 0, 30, 140, 1000 } do
			local team = swimmers(level)
			local b = RumbleRules.new(team, 4, {}, 7) :: Battle
			local cap = RumbleRules.CAP + summed(team) // RumbleRules.STAMINA_ROOM
			expect(`{b.cap} {b.stamina} {b.guardBack}`).toBe(
				`{cap} {math.max(RumbleRules.STAMINA_START, cap // 3)} {RumbleRules.GUARD_BACK + summed(team) // RumbleRules.GUARD_ROOM}`
			)
		end
		expect((RumbleRules.new(swimmers(140), 4, {}, 7) :: Battle).cap > 14).toBe(true) -- (the old most)
	end)

	it("pays that stamina in as each turn after the first begins, never past the room", function()
		local b = RumbleRules.new(swimmers(30), 4, {}, 7) :: Battle
		local start = math.max(RumbleRules.STAMINA_START, b.cap // 3)
		expect(`{b.gain} {b.stamina}`).toBe(`3 {start}`)
		tough(b)
		local plan = light(b)
		RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
		if b.phase == "dodge" then
			RumbleRules.dodge(b, table.create(#b.dodges, "perfect"))
		end
		expect(`{b.turn} {b.stamina}`).toBe(`2 {start + 3 + 1}`) -- (1: Peck, no press missed)
		b.stamina = b.cap - 1
		plan = light(b)
		RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
		if b.phase == "dodge" then
			RumbleRules.dodge(b, table.create(#b.dodges, "perfect"))
		end
		expect(`{b.turn} {b.stamina}`).toBe(`3 {b.cap}`)
	end)

	it("leaves a scripted battle on two a turn, whatever its team's Stamina: the intro counts its stamina", function()
		local opts = { scripted = { foes = { "shadow_knight" }, hand = {} }, locked = true }
		local b = RumbleRules.new(swimmers(140), 4, {}, 7, opts) :: Battle
		expect(b.gain).toBe(RumbleRules.STAMINA_TURN)
	end)
end)

describe("RumbleRules: streaks, picks and held presses (decision 0173)", function()
	it("gives 1 stamina for every third Perfect in a row, and starts over after anything less", function()
		local b = battle()
		tough(b)
		fierce(b)
		local plan = light(b)
		local good = pressAll(b, plan, "perfect")
		good[2] = "great"
		RumbleRules.resolve(b, plan, { p = good })
		expect(b.streak).toBe(#good - 2)
	end)

	it("throws the blow back harder from a Perfect block on Guard", function()
		local function back(guard: boolean, who: number?): number
			local b = battle()
			tough(b)
			b.phase = "dodge"
			local unit = who or 2 -- the Rhino, a Defender
			b.team[unit].guard, b.team[unit].trait = guard, nil
			b.dodges = { { foe = 1, unit = unit, press = { kind = "stop" }, dmg = 1, name = "Bite" } }
			for _, e in RumbleRules.dodge(b, { "perfect" }) :: { any } do
				if e.t == "hit" then
					return e.back.dmg
				end
			end
			return 0
		end
		expect(math.abs(back(true) - back(false) * RumbleRules.REFLECT) <= 1).toBe(true)
		local lion = battle().team[1] -- an Attacker's parry hits back as hard as its free move (decision 0188)
		expect(back(true, 1)).toBe(math.floor(RumbleRules.moveDamage(lion, 1)))
	end)

	it("takes a small heal instead of cards, and no full pool (decision 0186)", function()
		local function won(): RumbleRules.Battle
			local b = battle()
			b.phase = "pick"
			b.team[1].hp = 1
			return b
		end
		local b = won()
		expect((RumbleRules.pick(b, {}, "heal"))).toBe(true)
		expect(RumbleRules.BOON_HEAL).toBe(0.2)
		expect(b.team[1].hp).toBe(
			math.max(1 + math.ceil(b.team[1].maxHp * 0.2), math.ceil(b.team[1].maxHp * RumbleRules.FLOOR))
		)
		expect((RumbleRules.pick(won(), {}, "stamina"))).toBe(false)
		b = won()
		expect((RumbleRules.pick(b, { 1 }, "heal"))).toBe(false)
	end)

	it("judges a held press from the moment the key goes down to the moment it comes up", function()
		local function grade(held: number): string?
			local J = RumbleRules.judging(
				RumbleRules.rings({
					{ unit = 1, kind = "power", presses = { { kind = "hold" } }, need = 0 },
				}),
				0
			)
			RumbleRules.open(J, 1, 0)
			expect(RumbleRules.input(J, 1, "release", 0.1)).toBe(nil) -- nothing held yet
			expect(RumbleRules.input(J, 1, "press", 0.5)).toBe(nil)
			return RumbleRules.input(J, 1, "release", 0.5 + held)
		end
		expect(grade(RumbleRules.MARK.stop)).toBe("perfect")
		expect(grade(0.2)).toBe("miss")
	end)
end)

-- The team of `battle()` against tough foes, its traits taken off so a test can put one on.
local function plain(): Battle
	local b = battle()
	tough(b)
	for _, u in b.team do
		u.trait = nil
	end
	return b
end

-- The damage the lion's move `move` does to the first foe, with `trait` on it and `set` done to the foe.
local function lionHits(trait: string?, move: number, set: ((f: any) -> ())?): number
	local b = plain()
	b.team[1].trait = trait
	b.stamina = 10
	if set then
		set(b.foes[1])
	end
	local plan = { acts = { { unit = 1, kind = "move", move = move, target = 1 } } }
	return RumbleRules.forecast(b, plan).damage
end

-- (decisions 0190 to 0195: each dinosaur plays with its species' own trait until one is picked)
local NO_OWN_TRAIT = {
	dino_jackal = true,
	dino_tortoise = true,
	dino_meerkat = true,
	dino_cheetah = true,
	dino_flamingo = true,
	dino_giraffe = true,
	ocean_elephant = true,
	ocean_lion = true,
	ocean_rhino = true,
	ocean_jackal = true,
}
describe("RumbleRules: traits (decision 0177)", function()
	it("gives every version of every animal a trait, its versions each their own, no Titan one that heals", function()
		local known = 0
		for _, sp in StationConfig.SPECIES do
			local ids, seen = { sp.id }, {}
			for _, v in sp.variants do
				table.insert(ids, v.id)
			end
			for _, id in ids do
				if NO_OWN_TRAIT[id] then
					expect(RumbleRules.traitOf(sp.id, id)).toBe(RumbleRules.TRAIT_OF[sp.id])
					continue
				end
				local trait = RumbleRules.TRAIT_OF[id]
				expect(`{id} {RumbleRules.TRAITS[trait or ""] ~= nil}`).toBe(`{id} true`)
				expect(`{id} {seen[trait]}`).toBe(`{id} nil`)
				seen[trait], known = id, known + 1
				if sp.role == StationConfig.TITAN then
					expect(`{id} {trait == "wind" or trait == "leech"}`).toBe(`{id} false`)
				end
			end
		end
		local listed = 0
		for _ in RumbleRules.TRAIT_OF do
			listed += 1
		end
		expect(listed).toBe(known) -- (no id that no animal has)
		expect(RumbleRules.unit(animal("lion")).trait).toBe("hunter")
		expect(RumbleRules.traitOf("lion", "sun_lion")).toBe("leech")
		expect(RumbleRules.traitOf("lion", "gone")).toBe("hunter") -- (a version the save has and the game lost)
	end)

	it("makes Hunter, Ambusher and Breaker hit harder where they say", function()
		local full = lionHits(nil, 2)
		local function hurt(f: any)
			f.hp = f.maxHp * 0.4
		end
		expect(near(lionHits("ambusher", 2), full * RumbleRules.AMBUSH, 2)).toBe(true)
		expect(lionHits("ambusher", 2, hurt)).toBe(full)
		expect(lionHits("hunter", 2)).toBe(full)
		expect(near(lionHits("hunter", 2, hurt), full * RumbleRules.HUNTER, 2)).toBe(true)
		local function boss(f: any)
			f.boss = true
		end
		expect(lionHits("breaker", 2)).toBe(full)
		expect(near(lionHits("breaker", 2, boss), full * RumbleRules.BREAKER, 2)).toBe(true)
	end)

	it("takes less with Thick Hide, hits back with Thorns and widens a Nimble animal's dodges", function()
		local function hurt(trait: string?): (number, any)
			local b = plain()
			fierce(b)
			for _, u in b.team do
				u.trait, u.maxHp, u.hp = trait, 1e4, 1e4 -- (1000 is over SLIGHT of it: the hit is dodged)
			end
			local plan = light(b)
			RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
			local wide = RumbleRules.dodgeRings(b)[1].wide
			local events = RumbleRules.dodge(b, table.create(#b.dodges, "miss")) :: { any }
			return firstOf(events, "hit").dmg, { e = firstOf(events, "hit"), wide = wide }
		end
		local full, base = hurt(nil)
		expect(near(hurt("hide"), full * RumbleRules.HIDE, 2)).toBe(true)
		expect(base.e.back).toBeNil()
		local _, thorns = hurt("thorns")
		expect(thorns.e.thorns).toBe(true)
		expect(thorns.e.back.dmg > 0).toBe(true)
		-- a Perfect dodge hits back by itself: Thorns adds no second, unreported strike (decision 0188)
		local b = plain()
		fierce(b)
		for _, u in b.team do
			u.trait, u.maxHp, u.hp = "thorns", 1e4, 1e4
		end
		local plan = light(b)
		RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
		local foe = b.foes[b.dodges[1].foe]
		local before = foe.hp
		local grades = table.create(#b.dodges, "miss")
		grades[1] = "perfect"
		local e = firstOf(RumbleRules.dodge(b, grades) :: { any }, "hit")
		expect(e.thorns).toBeNil()
		if #b.dodges <= 1 then
			expect(foe.hp).toBe(math.max(0, before - e.back.dmg))
		end
		local _, nimble = hurt("nimble")
		expect(near(nimble.wide, base.wide * RumbleRules.NIMBLE, 1e-9)).toBe(true)
	end)

	it("heals with Second Wind as a turn ends and with Life Drain as its move lands", function()
		local b = plain()
		local u = b.team[1]
		u.trait, u.maxHp, u.hp = "wind", 1000, 500
		local plan = light(b)
		RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
		if b.phase == "dodge" then
			RumbleRules.dodge(b, table.create(#b.dodges, "perfect"))
		end
		expect(u.hp).toBe(500 + 1000 * RumbleRules.WIND)

		b = plain()
		b.team[1].trait, b.team[1].maxHp, b.team[1].hp = "leech", 1e6, 1
		plan = light(b)
		local events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "perfect") }) :: { any }
		local move = firstOf(events, "move")
		expect(move.drain[1].amount).toBe(math.floor(move.hits[1].dmg * RumbleRules.LEECH))
		expect(move.drain[1].unit).toBe(1)
	end)
end)

-- A campaign battle's first level of `stage` with a team nothing fells.
local function region(stage: number, level: number): Battle
	local team = trio(200)
	local b = RumbleRules.new(team, nil, {}, 5, { stage = stage, campaign = true }) :: Battle
	while b.level < level do
		nearlyWon(b)
		local plan = light(b)
		RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "perfect") })
		RumbleRules.pick(b, if b.offer[1] then { b.offer[1].id } else {})
	end
	return b
end

describe("RumbleRules: enemy types (decision 0177)", function()
	it("brings them one at a time through region 1, never on a boss or in the intro (decision 0188)", function()
		for stage = 1, #RumbleRules.STAGES do
			for level = 1, RumbleRules.LEVELS, 3 do
				local b = region(stage, level)
				for _, f in b.foes do
					local of = RumbleRules.TACTIC_OF[f.id]
					local due = of ~= nil and RumbleRules.number(stage, level) >= RumbleRules.TACTICS[of].from
					expect(f.tactic).toBe(if due and not f.boss then of else nil)
				end
			end
		end
		for level, id in RumbleRules.INTRODUCES do -- met for sure, on the level that brings it in
			local b = region(1, level)
			expect(b.foes[1].id).toBe(id)
			expect(b.foes[1].tactic).toBe(RumbleRules.TACTIC_OF[id])
			expect(RumbleRules.TACTICS[RumbleRules.TACTIC_OF[id]].from).toBe(level)
		end
		local scripted = RumbleRules.new(trio(), nil, {}, 5, {
			stage = 9,
			scripted = { foes = { "cavalry", "shieldbearer", "battle_priest" }, hand = {} },
		}) :: Battle
		for _, f in scripted.foes do
			expect(f.tactic).toBeNil()
		end
		for _, u in scripted.team do
			expect(u.trait).toBeNil()
		end
		for id, tactic in RumbleRules.TACTIC_OF do
			expect(StationConfig.foe(id) ~= nil and RumbleRules.TACTICS[tactic] ~= nil).toBe(true)
		end
	end)

	it("halves a 1 or 2 box move on an armoured foe, not a bigger one, a hexed foe or a Breaker", function()
		local function armoured(f: any)
			f.tactic = "armoured"
		end
		for move = 1, 2 do
			expect(near(lionHits(nil, move, armoured), lionHits(nil, move) * RumbleRules.ARMOUR, 1)).toBe(true)
		end
		expect(lionHits(nil, 3, armoured)).toBe(lionHits(nil, 3))
		expect(lionHits("breaker", 1, armoured)).toBe(lionHits("breaker", 1))
		local function hexed(f: any)
			f.tactic, f.hexed = "armoured", true
		end
		expect(near(lionHits(nil, 1, hexed), lionHits(nil, 1) * RumbleRules.HEX, 2)).toBe(true)
	end)

	it("lets a healer heal the most hurt foe after the turn, unless it is knocked out first", function()
		local b = plain()
		b.foes[2].tactic = "healer"
		b.foes[2].maxHp, b.foes[2].hp = 1000, 1000
		b.foes[3].hp = b.foes[3].maxHp // 2
		local plan = light(b)
		local events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") }) :: { any }
		local mend = firstOf(events, "mend")
		expect(`{mend.foe} {mend.ally} {mend.amount}`).toBe(`2 3 {1000 * RumbleRules.FOE_HEAL}`)

		b = plain()
		b.foes[1].tactic, b.foes[1].hp = "healer", 1
		b.foes[3].hp = b.foes[3].maxHp // 2
		plan = light(b)
		events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") }) :: { any }
		expect(firstOf(events, "mend")).toBeNil()
	end)

	it("winds a charger up for a turn, then rushes the same animal; a Guard takes a quarter", function()
		local function rushed(guard: boolean): (number, Battle)
			local b = plain()
			for _, u in b.team do
				u.maxHp, u.hp, u.def = 1e4, 1e4, 0
			end
			for _, f in b.foes do
				f.tactic, f.dmg = "charger", 1000
			end
			-- the turn under way, then every one winds up: nothing to dodge, so the rush is planned at once
			local plan = light(b)
			RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
			RumbleRules.dodge(b, table.create(#b.dodges, "perfect"))
			expect(b.foes[1].next.name).toBe(RumbleRules.WINDUP.name)
			for _, f in b.foes do
				f.target = 2 -- the Defender: only its Guard takes the rush's edge off
			end
			local marked = 2
			plan = light(b)
			RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
			expect(`{b.phase} {b.foes[1].next.name} {b.foes[1].target}`).toBe(`plan {RumbleRules.RUSH.name} {marked}`)
			plan = light(b)
			if guard then
				plan.acts[marked] = { unit = marked, kind = "guard" }
			end
			RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
			local events = RumbleRules.dodge(b, table.create(#b.dodges, "miss")) :: { any }
			for _, e in events do
				if e.t == "hit" and e.foe == 1 then
					expect(e.rush).toBe(true)
					return e.dmg, b
				end
			end
			error("no rush")
		end
		local open = rushed(false)
		expect(open).toBe(math.floor(1000 * RumbleRules.RUSH.mult))
		expect(rushed(true)).toBe(math.floor(1000 * RumbleRules.RUSH.mult * RumbleRules.RUSH_GUARD))
	end)

	it("keeps regions 2 to 7 beatable: the starters clear each, answering the types or not", function()
		for stage = 2, 7 do
			local level = RumbleRules.NEEDS[stage] + 20 -- commons need more (decision 0188)
			local team = {}
			for _, s in { "jackal", "tortoise", "meerkat", "elephant" } do
				local a = animal(s)
				local trained = {} :: any
				for _, stat in StationConfig.STATS do
					trained[stat] = level
				end
				a.trained = trained
				table.insert(team, a)
			end
			for _, answers in { false, true } do
				local wins = 0
				for seed = 1, 20 do
					local b = RumbleRules.new(team, 4, {}, seed * 7717, { stage = stage, campaign = true }) :: Battle
					wins += if botClears(b, "good", "good", answers) then 1 else 0
				end
				expect(`{stage} {answers} {wins >= 16}`).toBe(`{stage} {answers} true`)
			end
		end
	end)
end)

describe("RumbleRules: the weekly tower (decision 0179)", function()
	local function climb(stage: number): RumbleRules.Battle
		local b = RumbleRules.new(trio(), nil, {}, 4242, { stage = stage, campaign = true, tower = true }) :: Battle
		b.level = RumbleRules.LEVELS
		return b
	end
	local function win(b: RumbleRules.Battle)
		nearlyWon(b)
		local plan = light(b)
		RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
	end

	it("goes on into the next region after a boss, as hurt as the team is", function()
		local b = climb(2)
		local hurt = b.team[1].maxHp - 1 -- (above the health every level starts an animal with: FLOOR)
		b.team[1].hp = hurt
		win(b)
		expect(b.phase).toBe("pick")
		RumbleRules.pick(b, { b.offer[1].id })
		expect(`{b.stage} {b.level}`).toBe("3 1")
		expect(b.team[1].hp).toBe(hurt)
	end)

	it("ends when the last region's boss falls", function()
		local b = climb(#RumbleRules.STAGES)
		win(b)
		expect(b.phase).toBe("cleared")
	end)
end)

describe("RumbleRules: levels and warnings (decision 0188)", function()
	local function levelled(s: string, level: number): StationRules.Owned
		local a = animal(s)
		local trained = {} :: any
		for _, stat in StationConfig.STATS do
			trained[stat] = level
		end
		a.trained = trained
		return a
	end

	it("gives an animal level as its six stat levels averaged, and 2% more hit and health for each", function()
		local a = levelled("lion", 10)
		expect(StationRules.animalLevel(a)).toBe(10);
		(a.trained :: any).speed = 4 -- (54 of 60 levels: rounded down)
		expect(StationRules.animalLevel(a)).toBe(9)
		local with = RumbleRules.unit(levelled("lion", 10))
		local bonus = RumbleData.LEVEL_BONUS
		RumbleData.LEVEL_BONUS = 0
		local without = RumbleRules.unit(levelled("lion", 10))
		RumbleData.LEVEL_BONUS = bonus
		expect(with.dmg).toBe(math.floor(without.dmg * 1.2))
		expect(with.maxHp).toBe(math.floor(without.maxHp * 1.2))
		expect(with.hp).toBe(with.maxHp)
	end)

	it("says what each animal is in for: the hits aimed at it, drawn by a Defender's Guard", function()
		local b = battle()
		fierce(b)
		local damage, targets = RumbleRules.coming(b, { acts = {} })
		local total = 0
		for j, f in b.foes do
			expect(targets[j]).toBe(f.target)
		end
		for _, d in damage do
			total += d
		end
		expect(total > 0).toBe(true)
		local guarded, drawn = RumbleRules.coming(b, { acts = { { unit = 2, kind = "guard" } } })
		for j in b.foes do
			expect(drawn[j]).toBe(2)
		end
		expect(guarded[1]).toBeNil()
		local none = RumbleRules.coming(b, { acts = {} }, { true, true, true, true, true, true })
		expect(next(none)).toBeNil()
		expect(b.team[2].guard).toBeNil() -- (it changes nothing)
	end)

	it("Mends 30% of the most hurt animal's full health, times the presses' pay", function()
		local b = battle()
		tough(b)
		b.stamina = 8
		local titan = b.team[4]
		titan.hp = 1
		local plan = light(b)
		plan.acts[3].move = 3 -- the Flamingo's Mend
		local events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "perfect") }) :: { any }
		for _, e in events do
			if e.t == "move" and e.heal then
				expect(e.heal.unit).toBe(4)
				expect(e.heal.amount).toBe(math.floor(titan.maxHp * RumbleRules.MEND_SHARE))
			end
		end
		expect(titan.hp > 1).toBe(true)
	end)
end)
