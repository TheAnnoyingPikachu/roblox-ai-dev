--!strict
local T = require("./framework")
local BattleRules = require("../src/shared/BattleRules")
local LevelRules = require("../src/shared/LevelRules")
local Rng = require("../src/shared/Rng")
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

	it("gives every player a rare or better, and about one in a hundred a legendary or better", function()
		local rare = table.find(StationConfig.RARITIES, "rare") :: number
		local legendary = table.find(StationConfig.RARITIES, "legendary") :: number
		local rng = Rng.seed(11, 5, 9)
		local players, legends = 20000, 0
		for _ = 1, players do
			local animals
			animals, rng = StationIntro.starters(rng)
			expect(#animals).toBe(3)
			local best = 0
			for _, a in animals do
				best = math.max(best, table.find(StationConfig.RARITIES, StationRules.rarity(a)) :: number)
			end
			expect(best >= rare).toBe(true)
			legends += if best >= legendary then 1 else 0
		end
		local share = legends / players -- 1.03% by the odds
		expect(share > 0.0075 and share < 0.013).toBe(true)
	end)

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
		expect(table.find(used.met, "jackal/sphinx_jackal") ~= nil).toBeTruthy()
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
