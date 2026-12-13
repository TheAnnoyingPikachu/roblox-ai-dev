--!strict
local T = require("./framework")
local BattleRules = require("../src/shared/BattleRules")
local LevelRules = require("../src/shared/LevelRules")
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

	it("lends the team for three battles, each teaching its own lessons, every lesson once", function()
		expect(#StationIntro.FIGHTS).toBe(3)
		local taught = {}
		for _, f in StationIntro.FIGHTS do
			for id in f.setup.lessons :: { [string]: boolean } do
				expect(taught[id]).toBeNil()
				taught[id] = true
			end
		end
		for _, id in { "tap", "ring", "needle", "chain", "mash", "shield" } do
			expect(`{id} {taught[id]}`).toBe(`{id} true`)
		end
		-- the team has a press for every press lesson
		for _, a in StationIntro.team() do
			taught[BattleRules.pressOf(a :: any)] = nil
		end
		expect(taught.ring or taught.needle or taught.chain or taught.mash).toBeNil()
	end)

	it("cannot be lost, whatever the player does not press, no legend falls, and each lesson comes up", function()
		for k, f in StationIntro.FIGHTS do
			local team, log = StationIntro.team(), {}
			local foes = LevelRules.enemies(f.wave, BattleRules.players(team))
			local won, _, seconds, ends = BattleRules.battle(team, foes, log, {}, f.setup)
			expect(`{k} {won}`).toBe(`{k} true`)
			expect(seconds < BattleRules.MAX_SECONDS / 2).toBe(true)
			for _, share in ends do
				expect(share > 0.5).toBe(true)
			end
			local lessons = f.setup.lessons :: { [string]: boolean }
			local full, foePower = {}, false
			for _, h in log do
				full[h.slot] = full[h.slot] or (h.side == 1 and (h.energy or 0) >= 1)
				foePower = foePower or (h.side == 2 and h.power == true)
			end
			for i, a in team do
				local press = BattleRules.pressOf(a :: any)
				-- a press fills in the battle that teaches it, and never before it is taught
				expect(`{k} {press} {full[i] == true}`).toBe(`{k} {press} {lessons[press] == true or k > 2}`)
			end
			if lessons.shield then
				expect(foePower).toBe(true) -- an enemy power attack to raise the shield against
			end
		end
	end)

	it("keeps the team standing even where it would lose (the net under the blessing)", function()
		local hard = { clicks = true, immortal = true }
		local plain = { clicks = true }
		-- since the smooth curve (decision 0123) the intro's waves are winnable alone: the net is checked 20 waves on
		local wave = StationIntro.FIGHTS[#StationIntro.FIGHTS].wave + 20
		local won = LevelRules.fight(StationIntro.team(), wave, {}, plain)
		expect(won).toBe(false) -- without help the legends lose this wave
		local saved, _, _, ends = LevelRules.fight(StationIntro.team(), wave, {}, hard)
		expect(saved).toBe(true)
		for _, share in ends do
			expect(share > 0).toBe(true)
		end
	end)

	it("gives a new save three starter Meadow Eggs holding the rolled animals, hatching in seconds, once", function()
		local p = StationProgress.defaults(0)
		expect(p.intro).toBe(false)
		local before = p.coins
		local animals = StationIntro.starters(Rng.seed(7, 1, 3))
		local _, ok = StationIntro.finish(p, 1000, animals)
		expect(ok).toBe(true)
		expect(p.intro).toBe(true)
		expect(p.coins).toBe(before + StationIntro.COINS)
		expect(#p.eggs).toBe(3)
		for k, e in p.eggs do
			expect(e.egg).toBe("meadow")
			expect(e.animal).toBe(animals[k])
			expect(e.since).toBe(1000)
			expect(StationProgress.dueAt(p, e)).toBe(1000 + StationProgress.QUICK_SECONDS)
		end
		local _, again, code = StationIntro.finish(p, 2000, animals)
		expect(again).toBe(false)
		expect(code).toBe("intro_done")
		expect(#p.eggs).toBe(3)
		expect(p.coins).toBe(before + StationIntro.COINS) -- once
	end)

	it("gives the nine starter cards with the starter eggs, three ★ of each suit, once", function()
		local p = StationProgress.defaults(0)
		expect(p.cards.a1 + p.cards.d1 + p.cards.u1).toBe(0)
		local animals = StationIntro.starters(Rng.seed(7, 1, 3))
		StationIntro.finish(p, 1000, animals)
		local total = 0
		for _, kind in RumbleRules.CARD_KINDS do
			total += p.cards[kind]
		end
		expect(`{p.cards.a1} {p.cards.d1} {p.cards.u1} {total}`).toBe("3 3 3 9")
		StationIntro.finish(p, 2000, animals)
		expect(p.cards.a1).toBe(3)
		expect(StationProgress.sanitize(p, 2000).cards.a1).toBe(3) -- and reading the save gives no more
	end)

	it("opens a starter egg after its five seconds, and it survives a save", function()
		local p = StationProgress.defaults(0)
		StationIntro.finish(p, 1000, StationIntro.starters(Rng.seed(7, 1, 3)))
		local q = StationProgress.sanitize(p, 1001)
		expect(q.intro).toBe(true)
		expect(q.eggs[1].quick).toBe(true)
		expect(StationProgress.due(q, q.eggs[1], 1004)).toBe(false)
		expect(StationProgress.due(q, q.eggs[1], 1005)).toBe(true)
		expect(StationProgress.public(q).eggs[1].quick).toBe(true)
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
				local drops = not va.exclusive and not StationConfig.RETIRED[key]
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

describe("StationIntro the first-time tutorial (decision 0170)", function()
	local function won(): StationProgress.Profile
		local p = StationProgress.defaults(0)
		StationIntro.finish(p, 1000, StationIntro.starters(Rng.seed(7, 1, 3)))
		return p
	end

	it("goes battles, walk to the eggs, ranch tour, done, and only a finished player may skip or leave", function()
		local p = StationProgress.defaults(0)
		expect(StationIntro.step(p)).toBe("battles")
		expect(StationIntro.mayLeave(p)).toBe(false)
		expect(select(3, StationIntro.endTour(p))).toBe("tour")
		p = won()
		for hatched = 0, 2 do
			expect(`{hatched} {StationIntro.step(p)} {StationIntro.mayLeave(p)}`).toBe(`{hatched} eggs false`)
			expect(select(3, StationIntro.endTour(p))).toBe("tour") -- an egg still waits for its walk
			local q, ok = StationProgress.crack(p, StationIntro.starterEgg(p) :: number, 1005)
			expect(ok).toBe(true)
			p = q
		end
		expect(#p.team).toBe(3)
		expect(StationIntro.step(p)).toBe("ranch")
		expect(StationIntro.mayLeave(p)).toBe(false)
		local _, ok = StationIntro.endTour(p)
		expect(ok).toBe(true)
		expect(StationIntro.step(p)).toBeNil()
		expect(StationIntro.mayLeave(p)).toBe(true)
		expect(StationIntro.TOUR[#StationIntro.TOUR]).toBe("region")
	end)

	it("carries on from the same step after leaving and rejoining", function()
		local p = won()
		expect(StationIntro.step(StationProgress.sanitize(p, 2000))).toBe("eggs")
		p = StationProgress.crack(p, 1, 1005)
		local again = StationProgress.sanitize(p, 2000)
		expect(`{StationIntro.step(again)} {#again.eggs}`).toBe("eggs 2")
		StationIntro.endTour(again) -- refused: nothing changes
		expect(again.tour).toBe(true)
		expect(StationProgress.public(again).tour).toBe(true) -- the client reads the step from the same functions
	end)

	it("passes the walk over when no egg can be opened", function()
		local full = won()
		for _ = 1, StationProgress.value(full, "barn") do
			StationProgress.give(full, "jackal", nil, 1)
		end
		expect(StationIntro.starterEgg(full)).toBeNil()
		expect(StationIntro.step(full)).toBe("ranch")
		local stored = won()
		for _, e in stored.eggs do
			e.since = nil -- in the egg storage, not in a nest
		end
		expect(StationIntro.step(stored)).toBe("ranch")
		local _, ok = StationIntro.endTour(stored)
		expect(ok).toBe(true)
	end)

	it("never shows again to a save that finished or skipped the old intro", function()
		local old = StationProgress.defaults(0) :: any
		old.intro, old.tour = true, nil
		expect(StationIntro.step(StationProgress.sanitize(old, 0))).toBeNil()
		local odd = StationProgress.defaults(0) :: any
		odd.tour = true -- no tour before the battles
		expect(StationProgress.sanitize(odd, 0).tour).toBe(false)
	end)

	it("passes over a battle refused for GIVE_UP seconds, but not for a player in a wave run", function()
		local wait = StationIntro.GIVE_UP
		expect(StationIntro.passOver("busy", nil, 100)).toBe(false) -- the first refusal only starts the clock
		expect(StationIntro.passOver("busy", 100, 100 + wait - 1)).toBe(false)
		expect(StationIntro.passOver("busy", 100, 100 + wait)).toBe(true)
		expect(StationIntro.passOver("error", 100, 100 + wait)).toBe(true)
		expect(StationIntro.passOver("in_run", 100, 100 + wait)).toBe(false)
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

-- Battle `k` of the Rumble intro played by a bot: every animal's move `move` (1 the lightest, 4 the heaviest) on the
-- first standing foe, every press `press`, every dodge `dodge`, RUMBLE! (with no mash) as soon as it is ready when
-- `rumble`. How many turns it took, or nil when it had not ended after 30.
local function played(k: number, seed: number, press: string, dodge: string, move: number, rumble: boolean?): number?
	local b = StationIntro.rumble(k, seed) :: RumbleRules.Battle
	local turns = 0
	while b.phase ~= "cleared" and turns < 30 do
		if b.phase == "dodge" then
			RumbleRules.dodge(b, table.create(#b.dodges, dodge))
			continue
		end
		expect(b.phase).toBe("plan")
		local target = 1
		while b.foes[target].hp <= 0 do
			target += 1
		end
		local acts = {}
		for i in b.team do
			table.insert(acts, { unit = i, kind = "move", move = move, target = target })
		end
		local plan = { acts = acts, rumble = if rumble and b.rumble >= RumbleRules.FULL then true else nil }
		local events =
			RumbleRules.resolve(b, plan, { p = table.create(RumbleRules.reach(b, plan).presses, press), mash = 0 })
		expect(events ~= nil).toBe(true)
		turns += 1
		for _, u in b.team do
			expect(u.hp >= 1).toBe(true) -- nobody can fall
		end
	end
	return if b.phase == "cleared" then turns else nil
end

describe("StationIntro the Rumble Turns intro (decision 0167)", function()
	it("is three scripted battles for the Professor's four, each with its own lessons in order", function()
		expect(#StationIntro.RUMBLE).toBe(3)
		expect(#StationIntro.FIGHTS).toBe(3) -- today's intro stays for everyone the switch keeps out
		expect(StationConfig.RUMBLE_OPEN).toBe(false)
		local taught = {}
		for k, fight in StationIntro.RUMBLE do
			expect(#fight.lessons >= 5).toBe(true)
			for _, id in fight.lessons do
				expect(taught[id]).toBeNil()
				taught[id] = k
			end
			local b = StationIntro.rumble(k, 1) :: RumbleRules.Battle
			expect(`{#b.team} {b.team[4].role} {#b.waves} {#b.foes} {b.locked}`).toBe("4 titan 1 3 true")
			expect(b.scripted).toBe(fight.scripted)
			local opts = StationIntro.options(k) :: RumbleRules.Options -- (what the server's Rumble.start is given)
			expect(`{opts.scripted == fight.scripted} {opts.locked}`).toBe("true true")
			for _, code in fight.scripted.foes do
				expect(StationConfig.foe((string.gsub(code, "^[%*!]", ""))) ~= nil).toBe(true)
			end
		end
		-- moves and each class's press, then cards and the chain, then dodges, Guard and RUMBLE!
		for id, k in { tap = 1, stop = 1, combo = 1, mash = 1, card = 2, chain = 2, dodge = 3, guard = 3, rumble = 3 } do
			expect(`{id} {taught[id]}`).toBe(`{id} {k}`)
		end
		expect(StationIntro.rumble(4, 1)).toBeNil()
		expect(StationIntro.options(4)).toBeNil()
	end)

	it("deals no cards in the first battle, a fixed hand of three ★ and a ★★ in the second", function()
		local first = StationIntro.rumble(1, 1) :: RumbleRules.Battle
		expect(#first.hand).toBe(0)
		local second = StationIntro.rumble(2, 1) :: RumbleRules.Battle
		local hand = {}
		for _, c in second.hand do
			table.insert(hand, RumbleRules.kindOf(c))
		end
		expect(table.concat(hand, " ")).toBe("a1 d1 u1 a2")
		expect(second.stamina).toBe(RumbleRules.STAMINA_START)
		-- the Attack ★ on the Jackal fires on the chain of four light moves
		local plan: RumbleRules.Plan = { acts = {} }
		for i in second.team do
			table.insert(plan.acts, { unit = i, kind = "move", move = 1, target = 2 })
		end
		plan.acts[1].card = second.hand[1].id
		local reach = RumbleRules.reach(second, plan)
		expect(`{reach.units[1].need} {reach.units[1].most} {reach.units[1].wasted}`).toBe("3 4 false")
		-- and the ★★ is wasted on it: it needs 6
		plan.acts[1].card = second.hand[4].id
		reach = RumbleRules.reach(second, plan)
		expect(`{reach.units[1].need} {reach.units[1].wasted}`).toBe("6 true")
	end)

	it("has no dodges before the third battle: the team blocks by itself", function()
		for k = 1, 3 do
			local b = StationIntro.rumble(k, 5) :: RumbleRules.Battle
			local plan: RumbleRules.Plan = { acts = {} }
			for i in b.team do
				table.insert(plan.acts, { unit = i, kind = "move", move = 1, target = 2 })
			end
			RumbleRules.resolve(b, plan, { p = table.create(4, "miss") })
			expect(`{k} {b.phase}`).toBe(`{k} {if k == 3 then "dodge" else "plan"}`)
		end
		-- the third's first Legion turn: the arrows of the knight and the drake, then the ogre's Stop
		local b = StationIntro.rumble(3, 5) :: RumbleRules.Battle
		local plan: RumbleRules.Plan = { acts = {} }
		for i in b.team do
			table.insert(plan.acts, { unit = i, kind = "guard" })
		end
		RumbleRules.resolve(b, plan, { p = {} })
		local order = {}
		for _, d in b.dodges do
			table.insert(order, d.press.kind)
		end
		expect(table.concat(order, " ")).toBe("dir dir dir stop")
		RumbleRules.dodge(b, table.create(4, "miss"))
		expect(`{b.turn} {b.foes[2].next.name}`).toBe(`2 {RumbleRules.CARD.name}`) -- the card to Guard against
	end)

	it(
		"plays the second battle as its lessons go: the ★ fells one foe, then the ★★ has a foe left to finish",
		function()
			for _, press in { "good", "great", "perfect" } do
				for aim = 1, 3 do
					local b = StationIntro.rumble(2, 99 + aim) :: RumbleRules.Battle
					local function turn(move: number, target: number, card: number): any
						local plan: RumbleRules.Plan = { acts = {} }
						for i, u in b.team do
							-- (the lesson gives a healer its first move, not Mend: QA sweep, PLAY-16)
							local m = if RumbleRules.MOVES[u.role][move].heal then 1 else move
							table.insert(plan.acts, { unit = i, kind = "move", move = m, target = target })
						end
						plan.acts[1].card = card
						local n = RumbleRules.reach(b, plan).presses
						for _, e in RumbleRules.resolve(b, plan, { p = table.create(n, press) }) :: { any } do
							if e.t == "card" then
								return e
							end
						end
						return nil
					end
					-- four light moves on one foe do not fell it: the Attack ★ does, and nobody else is touched
					expect(turn(1, aim, b.hand[1].id).fired).toBe(true)
					local standing = {}
					for j, f in b.foes do
						expect(`{j} {f.hp}`).toBe(`{j} {if j == aim then 0 else f.maxHp}`)
						if f.hp > 0 then
							table.insert(standing, j)
						end
					end
					expect(b.stamina).toBe(RumbleRules.COST[2]) -- just enough for the ★★
					-- each animal's second move on the next foe (the healer's first: a chain of 7): the ★★ fires and ends
					-- the battle, and nobody healed a team that was not hurt
					expect(turn(2, standing[1], b.hand[3].id).fired).toBe(true)
					expect(b.phase).toBe("cleared")
				end
			end
		end
	)

	it("ends whatever is pressed: every press missed in 6 turns at most, all Good in about 3", function()
		for k = 1, 3 do
			for seed = 1, 5 do
				-- the lightest moves; in the third battle RUMBLE! is let go when its lesson comes
				local missed = played(k, seed * 311, "miss", "miss", 1, k == 3) :: number
				local good = played(k, seed * 311, "good", "good", 1, k == 3) :: number
				expect(`{k} {missed ~= nil and missed <= 6}`).toBe(`{k} true`)
				-- (the second's sturdier knights take light moves alone six turns: its cards are what end it sooner)
				expect(`{k} {good ~= nil and good >= 2 and good <= (if k == 2 then 6 else 3)}`).toBe(`{k} true`)
				-- heavier moves end it sooner (the third lasts until RUMBLE! is ready, on its third turn)
				expect(played(k, seed * 311, "miss", "miss", 4, k == 3) :: number <= 3).toBe(true)
			end
		end
		-- the third, with RUMBLE! never pressed and only the lightest moves, still ends
		expect(played(3, 311, "miss", "miss", 1) ~= nil).toBe(true)
	end)

	it(
		"keeps RUMBLE! for the third battle's third turn, after the Doom Slam has landed on the guard (QA sweep, PLAY-18)",
		function()
			for _, press in { "miss", "perfect" } do
				for seed = 1, 5 do
					local b = StationIntro.rumble(3, seed) :: RumbleRules.Battle
					expect(b.rumble < RumbleRules.FULL and b.rumble >= 0.8 * RumbleRules.FULL).toBe(true) -- nearly full
					-- turn 1 as its lesson goes: everyone's lightest move on the Dark Drake, which stands through it
					local plan: RumbleRules.Plan = { acts = {} }
					for i in b.team do
						table.insert(plan.acts, { unit = i, kind = "move", move = 1, target = 2 })
					end
					RumbleRules.resolve(b, plan, { p = table.create(RumbleRules.reach(b, plan).presses, press) })
					RumbleRules.dodge(b, table.create(#b.dodges, press))
					-- turn 2: however well that was pressed RUMBLE! is not ready and every foe stands, so the turn is the
					-- Guard's
					local drake = b.foes[2]
					local who = drake.target
					expect(`{b.turn} {b.rumble < RumbleRules.FULL}`).toBe("2 true")
					expect(drake.next.name).toBe(RumbleRules.CARD.name)
					plan = { acts = {} }
					for i in b.team do -- the guard, and the others' heaviest move on the Drake itself
						local act = if i == who
							then { unit = i, kind = "guard" }
							else { unit = i, kind = "move", move = 4, target = 2 }
						table.insert(plan.acts, act)
					end
					expect(select(2, RumbleRules.check(b, { acts = plan.acts, rumble = true }))).toBe("rumble")
					RumbleRules.resolve(b, plan, { p = table.create(RumbleRules.reach(b, plan).presses, press) })
					for _, f in b.foes do
						expect(f.hp >= 1).toBe(true) -- nobody falls before RUMBLE! is ready
					end
					expect(b.phase).toBe("dodge") -- the Legion's turn comes: the battle is not over
					local slams = 0
					for k, e in RumbleRules.dodge(b, table.create(#b.dodges, "miss")) :: { any } do
						if e.name == RumbleRules.CARD.name then
							slams += 1
							expect(`{e.unit} {e.guard} {e.dmg > 0}`).toBe(`{who} true true`)
							expect(e.dmg <= RumbleRules.CARD.mult * drake.dmg * RumbleRules.GUARD_CUT).toBe(true)
						end
						expect(k > 0).toBe(true)
					end
					expect(slams).toBe(RumbleRules.CARD.hits)
					-- turn 3: RUMBLE! is ready whatever was pressed, and ends the fight with no mash at all
					expect(`{b.turn} {b.rumble >= RumbleRules.FULL}`).toBe("3 true")
					plan = { acts = {}, rumble = true }
					for i in b.team do
						table.insert(plan.acts, { unit = i, kind = "guard" })
					end
					local events = RumbleRules.resolve(b, plan, { p = { "miss" }, mash = 0 }) :: { any }
					expect(events[1].t).toBe("rumble")
					expect(b.phase).toBe("cleared")
				end
			end
		end
	)
end)
