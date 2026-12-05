--!strict
local T = require("./framework")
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
	return RumbleRules.new(team, 4, items or { "horn", "pods" }, 12345)
end

-- A card of `suit` and `stars` put in the hand, its id.
local function give(b: RumbleRules.Battle, suit: string, stars: number): number
	local id = 100 + #b.hand
	table.insert(b.hand, { id = id, suit = suit, stars = stars })
	return id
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
		expect(#b.deck).toBe(12)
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
end)

describe("RumbleRules: the chain and the cards", function()
	it("fires a card once the team's chain has reached its number", function()
		local b = battle()
		local plan = light(b) -- one press each: the Flamingo's card comes after 3 presses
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
		expect(b.stamina).toBe(2)
		for _, c in b.hand do
			expect(c.id ~= id).toBe(true) -- out of the hand
		end
		expect(b.rumble > 0).toBe(true)
	end)

	it("wastes a card whose number the chain has not reached; a Miss adds nothing and breaks nothing", function()
		local b = battle()
		local plan = light(b)
		plan.acts[2].card = give(b, "defense", 1) -- after 2 presses: never 3
		local events = RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "perfect") }) :: { any }
		local wasted = false
		for _, e in events do
			if e.t == "card" and e.fired == false then
				wasted = true
			end
		end
		expect(wasted).toBe(true)

		local c = battle()
		local p2 = light(c)
		p2.acts[4].card = nil
		p2.acts[1].move, p2.acts[2].move = 4, 4 -- 8 presses before the Flamingo
		p2.acts[3].card = give(c, "utility", 2) -- needs 6
		local grades = pressAll(c, p2, "good")
		grades[1], grades[5] = "miss", "miss" -- 6 still land
		local ev = RumbleRules.resolve(c, p2, { p = grades }) :: { any }
		local fired = false
		for _, e in ev do
			if e.t == "card" then
				fired = e.fired
			end
		end
		expect(fired).toBe(true)
	end)

	it("lets the War Horn cut a card's number by 2", function()
		local b = battle({ "horn" })
		local plan = light(b)
		plan.acts[1] = { unit = 1, kind = "item", item = 1 }
		plan.acts[2].card = give(b, "defense", 1) -- 1 press before it: needs 3 - 2
		local segs = RumbleRules.presses(b, plan)
		local need = nil
		for _, s in segs do
			if s.kind == "power" then
				need = s.need
			end
		end
		expect(need).toBe(1)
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
	it("gives one dodge a hit; a Perfect takes nothing and hits back, a Miss takes it all", function()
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
		expect(events[1].dmg).toBe(0)
		expect(events[1].back ~= nil).toBe(true)
		expect(b.team[first.unit].hp <= hp).toBe(true)
		expect(b.phase).toBe("plan")
		expect(b.turn).toBe(2)
		expect(b.stamina).toBe(4 + RumbleRules.STAMINA_TURN)
	end)

	it("sends every hit to a Defence animal on Guard, which takes half", function()
		local b = battle()
		for _, f in b.foes do
			f.hp, f.maxHp = 1e6, 1e6
		end
		local plan = light(b)
		plan.acts[2] = { unit = 2, kind = "guard" }
		RumbleRules.resolve(b, plan, { p = pressAll(b, plan, "good") })
		for _, d in b.dodges do
			expect(d.unit).toBe(2)
		end
		expect(b.stamina).toBe(5) -- Guard gives 1 back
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
			if code == "*" .. RumbleRules.BOSS_ID then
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

describe("RumbleRules: what the client sends", function()
	it("turns a plan into a short string and back", function()
		local plan: RumbleRules.Plan = {
			rumble = true,
			sell = 7,
			acts = {
				{ unit = 1, kind = "move", move = 4, target = 2, card = 5 },
				{ unit = 2, kind = "guard" },
				{ unit = 3, kind = "item", item = 1, ally = 2 },
			},
		}
		local text = RumbleRules.encode(plan)
		local back = RumbleRules.decode(text) :: RumbleRules.Plan
		expect(back.rumble).toBe(true)
		expect(back.sell).toBe(7)
		expect(#back.acts).toBe(3)
		expect(back.acts[1].move).toBe(4)
		expect(back.acts[1].card).toBe(5)
		expect(back.acts[2].kind).toBe("guard")
		expect(back.acts[3].ally).toBe(2)
		expect(RumbleRules.encode(back)).toBe(text)
	end)

	it("refuses anything that is not a plan or a grade", function()
		expect(RumbleRules.decode("1m4x2")).toBeNil()
		expect(RumbleRules.decode("1q")).toBeNil()
		expect(RumbleRules.decode("12m4")).toBeNil()
		expect(RumbleRules.decodeGrades("pgoz")).toBeNil()
		local g = RumbleRules.decodeGrades("pgom") :: { string }
		expect(g[3]).toBe("good")
		expect(RumbleRules.encodeGrades(g)).toBe("pgom")
	end)
end)
