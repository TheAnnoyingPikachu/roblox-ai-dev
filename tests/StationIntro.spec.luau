--!strict
local T = require("./framework")
local Rng = require("../src/shared/Rng")
local RumbleRules = require("../src/shared/RumbleRules")
local StationConfig = require("../src/shared/StationConfig")
local StationIntro = require("../src/shared/StationIntro")
local StationProgress = require("../src/shared/StationProgress")
local StationRules = require("../src/shared/StationRules")

local describe, it, expect = T.describe, T.it, T.expect

describe("StationIntro", function()
	it("lends one legend of each class and the Titan", function()
		local roles = {}
		for _, a in StationIntro.team() do
			roles[StationRules.role(a)] = true
			expect(StationConfig.variant(a.s, a.v :: string) ~= nil).toBe(true)
		end
		expect(roles.attack and roles.defense and roles.utility and roles.titan).toBe(true)
	end)

	it("says what stands at each stop of the ranch tour (decision 0185)", function()
		local p = StationProgress.defaults(0)
		local new = StationIntro.ranchNow(p)
		expect(#new).toBe(4)
		expect(`{new[1]} | {new[2]}`).toBe(
			`Brand new: nothing upgraded yet | {StationProgress.value(p, "hatchery")} nests, all empty`
		)
		expect(`{new[3]} | {new[4]}`).toBe(
			`Animals: 0 of {StationProgress.value(p, "barn")} | All quiet: nobody is training`
		)
		p.upgrades.hatchery = 1
		table.insert(p.eggs, { egg = "meadow", since = 0 } :: any)
		table.insert(p.animals, { at = "track" } :: any)
		local later = StationIntro.ranchNow(p)
		expect(`{later[1]} | {later[2]}`).toBe(
			`Upgrade levels bought: 1 | {StationProgress.value(p, "hatchery")} nests, 1 with an egg`
		)
		expect(later[4]).toBe("Training now: 1")
	end)

	it("pays for the three eggs and the nine starter cards when the battle is won, once", function()
		local p = StationProgress.defaults(0)
		expect(`{StationIntro.step(p)} {p.tour}`).toBe("battle 0")
		local before = p.coins
		local _, ok = StationIntro.finish(p)
		expect(ok).toBe(true)
		expect(`{p.intro} {p.tour} {p.coins - before} {#p.eggs}`).toBe(`true 1 {StationIntro.COINS} 0`)
		expect(`{p.cards.a1} {p.cards.d1} {p.cards.u1}`).toBe("3 3 3")
		local _, again, code = StationIntro.finish(p)
		expect(`{again} {code} {p.coins - before} {p.cards.a1}`).toBe(`false intro_done {StationIntro.COINS} 3`)
		local q = StationProgress.sanitize(p, 2000)
		expect(`{StationIntro.step(q)} {StationProgress.public(q).tour}`).toBe("welcome 1") -- a rejoin carries on
	end)

	it("rolls the starters from every animal an egg can drop, sums its odds to 10000", function()
		local starter = StationConfig.STARTER_EGG
		local odds, inside = 0, {}
		for _, o in starter.odds do
			odds += o.bp
			inside[o.id] = true
		end
		expect(odds).toBe(10000)
		for _, r in starter.rare do
			inside[`{r.s}/{r.v}`] = true
		end
		for _, sp in StationConfig.SPECIES do
			expect(`{sp.id} {inside[sp.id] == true}`).toBe(`{sp.id} true`)
			for _, va in sp.variants or {} do
				local key = `{sp.id}/{va.id}`
				local drops = not va.exclusive
					and not StationConfig.RETIRED[key]
					and not StationConfig.secret(sp.id, va.id)
				expect(`{key} {inside[key] == true}`).toBe(`{key} {drops}`)
			end
		end
	end)

	it(
		"gives every player one animal of each class, a rare or better, and under one in a hundred a legendary",
		function()
			local rare = table.find(StationConfig.RARITIES, "rare") :: number
			local legendary = table.find(StationConfig.RARITIES, "legendary") :: number
			local rng = Rng.seed(11, 5, 9)
			local players, legends = 20000, 0
			for _ = 1, players do
				local animals
				animals, rng = StationIntro.starters(rng)
				expect(#animals).toBe(3)
				local best, roles = 0, {}
				for _, a in animals do
					best = math.max(best, table.find(StationConfig.RARITIES, StationRules.rarity(a)) :: number)
					table.insert(roles, StationRules.role(a))
				end
				table.sort(roles)
				expect(table.concat(roles, " ")).toBe("attack defense utility") -- (QA sweep, CMP-1)
				expect(best >= rare).toBe(true)
				legends += if best >= legendary then 1 else 0
			end
			-- 0.80% over 200,000 players (1.03% before the three had to be one of each class: no Titan hatches now)
			local share = legends / players
			expect(share > 0.006 and share < 0.0105).toBe(true)
		end
	)

	it("never shows to a save from before it that has already played", function()
		local old = StationProgress.defaults(0) :: any
		StationProgress.give(old, "jackal", nil, 1)
		old.intro = nil
		expect(StationProgress.sanitize(old, 0).intro).toBe(true)
		local best = StationProgress.defaults(0) :: any
		best.intro, best.best = nil, 4
		expect(StationProgress.sanitize(best, 0).intro).toBe(true)
		local empty = StationProgress.defaults(0) :: any
		empty.intro = nil
		expect(StationProgress.sanitize(empty, 0).intro).toBe(false)
	end)
end)

-- The battle played by a bot: every animal's move `move` on the first standing foe, every press `press`, and on turn
-- 2 the Attack card on the Jackal. (turns taken, the chain's card fired, foes standing after turn 1)
local function played(seed: number, press: string, move: number): (number?, number)
	local b = StationIntro.rumble(seed)
	local turns, standing = 0, 0
	while b.phase ~= "cleared" and turns < 30 do
		if b.phase == "dodge" then
			RumbleRules.dodge(b, table.create(#b.dodges, press))
			continue
		end
		expect(b.phase).toBe("plan")
		local target = 1
		while b.foes[target].hp <= 0 do
			target += 1
		end
		local plan: RumbleRules.Plan = { acts = {} }
		for i in b.team do
			table.insert(plan.acts, { unit = i, kind = "move", move = move, target = target })
		end
		local events =
			RumbleRules.resolve(b, plan, { p = table.create(RumbleRules.reach(b, plan).presses, press), mash = 0 })
		expect(events ~= nil).toBe(true)
		turns += 1
		if turns == 1 then
			for _, f in b.foes do
				standing += if f.hp > 0 then 1 else 0
			end
		end
		for _, u in b.team do
			expect(u.hp >= 1).toBe(true) -- nobody can fall
		end
	end
	return if b.phase == "cleared" then turns else nil, standing
end

describe("StationIntro the Professor's battle (decision 0170)", function()
	it("teaches moves, the dodge, a card, then Guard, an item, a strong move and RUMBLE!", function()
		expect(table.concat(StationIntro.LESSONS, " ")).toBe(
			"moves tap stop combo mash dodge hand card chain guard item heavy rumble"
		)
		local b = StationIntro.rumble(1)
		expect(`{#b.team} {b.team[4].role} {#b.foes} {b.items[1].id}`).toBe("4 titan 2 pods")
		for _, code in StationIntro.SCRIPT.foes do
			expect(StationConfig.foe(code) ~= nil).toBe(true)
		end
		local hand = {}
		for _, c in b.hand do
			table.insert(hand, RumbleRules.kindOf(c))
		end
		expect(table.concat(hand, " ")).toBe("a1 d1 u1")
		-- the Attack ★ on the Jackal fires on the chain of four light moves
		local plan: RumbleRules.Plan = { acts = {} }
		for i in b.team do
			table.insert(plan.acts, { unit = i, kind = "move", move = 1, target = 1 })
		end
		plan.acts[1].card = b.hand[1].id
		local reach = RumbleRules.reach(b, plan)
		expect(`{reach.units[1].need} {reach.units[1].wasted}`).toBe("3 false")
	end)

	it("hits back after turn 1, so there is something to dodge", function()
		local b = StationIntro.rumble(5)
		local plan: RumbleRules.Plan = { acts = {} }
		for i in b.team do
			table.insert(plan.acts, { unit = i, kind = "move", move = 1, target = 1 })
		end
		RumbleRules.resolve(b, plan, { p = table.create(RumbleRules.reach(b, plan).presses, "perfect"), mash = 0 })
		expect(b.phase).toBe("dodge")
		for _, d in b.dodges do
			expect(d.press.kind).toBe("dir") -- the knights' arrows, the one dodge the lesson teaches
		end
	end)

	it("ends whatever is pressed, and no foe falls before the card's turn", function()
		for seed = 1, 20 do
			for _, press in { "miss", "good", "perfect" } do
				local turns, standing = played(seed, press, 1)
				expect(`{press} {turns ~= nil}`).toBe(`{press} true`)
				expect(standing).toBe(2)
				expect((turns :: number) >= 3 and (turns :: number) <= 6).toBe(true)
			end
		end
	end)

	it("has RUMBLE! full on the third turn, with a knight left for every lesson of that turn", function()
		for _, press in { "miss", "perfect" } do
			local b = StationIntro.rumble(3)
			while b.turn < 3 do
				if b.phase == "dodge" then
					RumbleRules.dodge(b, table.create(#b.dodges, press))
					continue
				end
				local plan: RumbleRules.Plan = { acts = {} }
				for i in b.team do
					table.insert(plan.acts, { unit = i, kind = "move", move = 1, target = 1 })
				end
				RumbleRules.resolve(b, plan, { p = table.create(RumbleRules.reach(b, plan).presses, press), mash = 0 })
			end
			expect(`{b.rumble >= RumbleRules.FULL} {b.foes[1].hp > 0} {b.foes[2].hp > 0}`).toBe("true true true")
			local lessons: RumbleRules.Plan = {
				rumble = true,
				acts = {
					{ unit = 1, kind = "move", move = 2, target = 1 },
					{ unit = 2, kind = "guard", item = 1, ally = 1 },
					{ unit = 3, kind = "move", move = 1, target = 1 },
					{ unit = 4, kind = "move", move = 1, target = 1 },
				},
			}
			local cost, why = RumbleRules.check(b, lessons)
			expect(`{cost ~= nil} {why}`).toBe("true nil")
		end
	end)
end)

describe("StationIntro the tutorial's steps (decision 0170)", function()
	local function won(): StationProgress.Profile
		local p = StationProgress.defaults(0)
		StationIntro.finish(p)
		return p
	end
	local function buyThree(p: StationProgress.Profile): StationProgress.Profile
		local rng = Rng.seed(7, 1, 3)
		for _ = 1, StationIntro.EGGS do
			local animal
			animal, rng = StationIntro.starterFor(rng, StationIntro.held(p))
			local _, ok = StationIntro.buy(p, "meadow", animal, 1000)
			expect(ok).toBe(true)
			StationIntro.settle(p)
		end
		return p
	end

	it("walks buy, hatch, team, train, menus, collect, upgrade, map, in that order, each gift once", function()
		local p = won()
		local start = p.coins
		local function at(step: string?)
			expect(StationIntro.step(p)).toBe(step)
		end
		at("welcome")
		expect(select(3, StationIntro.buy(p, "meadow", StationIntro.starters(Rng.seed(1, 1, 1))[1], 0))).toBe("tour")
		StationIntro.advance(p)
		at("buy")
		expect(select(3, StationIntro.advance(p))).toBe("not_yet")
		buyThree(p)
		at("hatch")
		expect(`{#p.eggs} {start - p.coins}`).toBe("3 300")
		expect(select(3, StationIntro.buy(p, "meadow", StationIntro.starters(Rng.seed(1, 1, 1))[1], 0))).toBe("tour")
		for _ = 1, 3 do
			local q, ok = StationProgress.crack(p, StationIntro.starterEgg(p) :: number, 1000 + 5)
			expect(ok).toBe(true)
			p = StationIntro.settle(q)
		end
		expect(`{#p.animals} {#p.team}`).toBe("3 3")
		at("team")
		StationIntro.advance(p)
		at("train")
		local first = p.animals[1].id
		local q, ok = StationProgress.train(p, first, "gym", 5000)
		expect(ok).toBe(true)
		p = StationIntro.hurry(q, first, 5000)
		local before = StationRules.level(p.animals[1] :: any, "strength")
		local landed = StationProgress.settle(StationProgress.sanitize(p, 5000), 5000 + StationIntro.TRAIN_SECONDS)
		expect(StationRules.level(landed.animals[1] :: any, "strength")).toBe(before + 1)
		local early = StationProgress.settle(StationProgress.sanitize(p, 5000), 5000 + StationIntro.TRAIN_SECONDS - 2)
		expect(StationRules.level(early.animals[1] :: any, "strength")).toBe(before)
		p = StationIntro.settle(p)
		at("menus")
		StationIntro.advance(p)
		at("collect")
		local stopped, done = StationProgress.stop(p, first, 5000 + StationIntro.TRAIN_SECONDS)
		expect(done).toBe(true)
		local coins = stopped.coins
		p = StationIntro.settle(stopped)
		at("upgrade")
		expect(p.coins - coins).toBe(StationIntro.UPGRADE_GIFT)
		local up, bought = StationProgress.upgrade(p, "hatchery", 6000)
		expect(bought).toBe(true)
		p = StationIntro.settle(up)
		at("map")
		coins = p.coins
		local _, finished = StationIntro.advance(p)
		expect(finished).toBe(true)
		at(nil)
		expect(`{p.coins - coins} {p.tour}`).toBe(`{StationIntro.END_COINS} 0`)
		expect(select(3, StationIntro.advance(p))).toBe("tour") -- and no gift a second time
		expect(p.coins - coins).toBe(StationIntro.END_COINS)
		-- the coins a new player ends with, and what they hold
		expect(p.upgrades.hatchery).toBe(1)
	end)

	it("skips a step that needs nothing done: stopping the training during the menus", function()
		local p = won()
		p.tour = table.find(StationIntro.STEPS, "menus") :: number
		StationIntro.advance(p)
		expect(StationIntro.step(p)).toBe("upgrade")
	end)

	it("lets a player past a step the server says they have waited long enough at", function()
		local p = won()
		p.tour = table.find(StationIntro.STEPS, "train") :: number -- (no animal: it cannot be done)
		expect(select(3, StationIntro.advance(p))).toBe("not_yet")
		local _, ok = StationIntro.advance(p, true)
		expect(ok).toBe(true)
		expect(StationIntro.step(p)).toBe("menus")
	end)

	it("covers what a player cannot pay for a tutorial egg, and sells no other egg then", function()
		local p = won()
		StationIntro.advance(p)
		p.coins = 30
		local animal = StationIntro.starters(Rng.seed(2, 1, 1))[1]
		expect(select(3, StationIntro.buy(p, "golden", animal, 0))).toBe("tutorial")
		local _, ok = StationIntro.buy(p, "meadow", animal, 0)
		expect(`{ok} {p.coins} {p.eggs[1].quick}`).toBe("true 0 true")
	end)

	it("passes over a battle refused for GIVE_UP seconds, but not for a player in a wave run", function()
		local wait = StationIntro.GIVE_UP
		expect(StationIntro.passOver("busy", nil, 100)).toBe(false) -- the first refusal only starts the clock
		expect(StationIntro.passOver("busy", 100, 100 + wait - 1)).toBe(false)
		expect(StationIntro.passOver("busy", 100, 100 + wait)).toBe(true)
		expect(StationIntro.passOver("in_run", 100, 100 + wait)).toBe(false)
	end)

	it("never shows to a save from before the tutorial that had finished the old intro", function()
		local old = StationProgress.defaults(0) :: any
		old.intro, old.tour = true, nil
		expect(StationIntro.step(StationProgress.sanitize(old, 0))).toBeNil()
		local odd = StationProgress.defaults(0) :: any
		odd.tour = 4 -- no step before the battle is won
		expect(StationProgress.sanitize(odd, 0).tour).toBe(0)
	end)
end)

describe("StationIntro the Professor's loan (decision 0119)", function()
	it("offers the first boss's loan, then one a day, and lends a legend at level 70", function()
		local p = StationProgress.defaults(0)
		local day = 86400 * 20000
		expect(StationIntro.loanFor(p, 9, day)).toBeNil()
		expect(StationIntro.loanFor(p, StationIntro.LOAN_WAVE, day)).toBe("boss")
		local legend = StationIntro.lent(1) :: any
		expect(legend.trained.speed).toBe(StationConfig.STAR_FROM)
		expect(StationIntro.lent(9)).toBeNil()
		p = StationProgress.give(p, "jackal", nil, 3, false)
		p = StationProgress.give(p, "elephant", nil, 3, false)
		local jackal, elephant = p.team[1], p.titan :: number
		expect(select(2, StationIntro.canLend(p, 4, jackal, 10, day))).toBe("loan_titan")
		expect(select(2, StationIntro.canLend(p, 1, elephant, 10, day))).toBe("loan_titan")
		expect(select(2, StationIntro.canLend(p, 1, 999, 10, day))).toBe("loan_slot")
		local used, ok = StationIntro.useLoan(p, 1, jackal, 10, day)
		expect(ok).toBe(true)
		expect(table.find(used.met, "jackal/pharaoh_jackal") ~= nil).toBeTruthy()
		expect(StationIntro.loanFor(used, 14, day)).toBeNil() -- one a day
		expect(StationIntro.loanFor(used, 14, day + 86400)).toBe("daily")
		expect(select(2, StationIntro.useLoan(used, 1, jackal, 14, day + 3600))).toBe(false)
	end)

	it("keeps the loan's record through sanitize", function()
		local p = StationProgress.defaults(0) :: any
		p.loan = { boss = true, day = 20001 }
		local back = StationProgress.sanitize(p, 0)
		expect(back.loan.boss).toBe(true)
		expect(back.loan.day).toBe(20001)
		p.loan = "junk"
		expect(StationProgress.sanitize(p, 0).loan.boss).toBe(false)
	end)
end)

describe("StationIntro the Wheel's lesson (decision 0199, P13b)", function()
	local function owed(): StationProgress.Profile -- a save that finished the card intro and its tour
		local p = StationProgress.defaults(0)
		p.intro, p.tour = true, 0
		return p
	end

	it("is owed once to a save that has the intro and its tour done and has not won the lesson", function()
		expect(StationIntro.lessonOwed(owed())).toBe(true)
		expect(StationIntro.lessonOwed(StationProgress.defaults(0))).toBe(false) -- (a new player: the intro is the lesson)
		local midTour = owed()
		midTour.tour = 3
		expect(StationIntro.lessonOwed(midTour)).toBe(false) -- (the tutorial first)
		local past = owed()
		past.tour = #StationIntro.STEPS + 1 -- (a step past the last: the server's own word for finished is `step` nil)
		expect(StationIntro.step(past)).toBeNil()
		expect(StationIntro.lessonOwed(past)).toBe(true)
		local done = owed()
		done.lesson = true
		expect(StationIntro.lessonOwed(done)).toBe(false)
	end)

	it("does not make the card intro's win count: finish leaves the lesson owed", function()
		local p = StationProgress.defaults(0)
		StationIntro.finish(p)
		expect(p.lesson).toBe(false)
		p.tour = 0 -- (the tutorial walked)
		expect(StationIntro.lessonOwed(p)).toBe(true)
	end)

	it("is the intro for a new player: the coins, the nine cards and the tour, and the flag", function()
		local p = StationProgress.defaults(0)
		local coins, a1 = p.coins, p.cards.a1
		local _, first, why = StationIntro.finishLesson(p)
		expect(first).toBe(true)
		expect(why).toBeNil()
		expect(p.intro).toBe(true)
		expect(p.lesson).toBe(true)
		expect(p.tour).toBe(1)
		expect(p.coins).toBe(coins + StationIntro.COINS)
		expect(p.cards.a1).toBe(a1 + StationProgress.STARTER_CARDS.a1)
		for _, a in StationIntro.TEAM do -- (the borrowed legends are met, as the card intro's win meets them)
			expect(table.find(p.met, StationProgress.metKey(a.s, a.v)) ~= nil).toBe(true)
		end
		expect(StationIntro.lessonOwed(p)).toBe(false)
	end)

	it("only sets the flag for a save that has the intro, and pays nothing", function()
		local p = owed()
		local coins, tour, a1 = p.coins, p.tour, p.cards.a1
		local _, first, why = StationIntro.finishLesson(p)
		expect(first).toBe(false)
		expect(why).toBeNil()
		expect(p.lesson).toBe(true)
		expect(`{p.coins} {p.tour} {p.cards.a1} {#p.met}`).toBe(`{coins} {tour} {a1} 0`) -- (and meets nobody)
		expect(StationIntro.lessonOwed(p)).toBe(false)
	end)

	it("is once: a save with the flag set is refused and nothing changes (a replay pays nothing)", function()
		local first = StationProgress.defaults(0)
		StationIntro.finishLesson(first)
		local second = owed()
		StationIntro.finishLesson(second)
		for _, p in { first, second } do
			local coins, tour = p.coins, p.tour
			local _, again, why = StationIntro.finishLesson(p)
			expect(again).toBe(false)
			expect(why).toBe("lesson_done")
			expect(p.coins).toBe(coins)
			expect(p.tour).toBe(tour)
			expect(p.lesson).toBe(true)
		end
	end)
end)
