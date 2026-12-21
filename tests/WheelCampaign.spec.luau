--!strict
-- WheelCampaign (decision 0199, P9): the hundred fights' foes, reels and sizes, the stars, and the bots' win rates that
-- the sizes were fitted to (`tests/WheelFit.luau` makes the tables again when one of these bands is broken on purpose).
local T = require("./framework")
local W = require("../src/shared/WheelDuelRules")
local WheelCampaign = require("../src/shared/WheelCampaign")
local WheelShow = require("../src/shared/WheelShow")
local RumbleData = require("../src/shared/RumbleData")
local StationConfig = require("../src/shared/StationConfig")

local describe, it, expect = T.describe, T.it, T.expect

local REGIONS, LEVELS = WheelCampaign.REGIONS, WheelCampaign.LEVELS

local function list(stage: number, level: number): { W.Foe }
	local foes = WheelCampaign.foes(stage, level)
	assert(foes, "a battle")
	return foes
end

-- Every reel set as one string, to see a change in any of them.
local function reelText(set: { top: { string }, bot: { string } }): string
	return table.concat(set.top, ",") .. "|" .. table.concat(set.bot, ",")
end

local function has(pool: { string }, id: string): boolean
	return table.find(pool, id) ~= nil
end

describe("WheelCampaign the hundred fights", function()
	it("has ten regions of ten and refuses anything outside them", function()
		expect(REGIONS).toBe(10)
		expect(LEVELS).toBe(10)
		expect(#RumbleData.STAGES).toBe(REGIONS)
		local bads: { { any } } = {
			{ 0, 1 },
			{ 11, 1 },
			{ 1, 0 },
			{ 1, 11 },
			{ 1.5, 1 },
			{ 1, 2.5 },
			{ -1, 1 },
			{ 0 / 0, 1 },
			{ 1, 0 / 0 },
			{ "1", 1 },
			{ 1, "1" },
			{ math.huge, 1 },
			{ 1, -math.huge },
		}
		for _, bad in bads do
			expect(WheelCampaign.foes(bad[1], bad[2])).toBeNil()
			expect(WheelCampaign.fight(bad[1], bad[2])).toBeNil()
			expect(WheelCampaign.options(bad[1], bad[2])).toBeNil()
		end
		expect(WheelCampaign.fight(1, 1) ~= nil and WheelCampaign.fight(10, 10) ~= nil).toBeTruthy()
	end)

	it(
		"sizes the fights: one foe, one, two up to the sixth battle, then three, and the boss with two guards",
		function()
			local want = { 1, 1, 2, 2, 2, 2, 3, 3, 3, 3 }
			for stage = 1, REGIONS do
				for level = 1, LEVELS do
					local n = RumbleData.number(stage, level)
					local count = if n <= 6 then want[n] else 3
					expect(#list(stage, level)).toBe(count)
				end
			end
		end
	)

	it(
		"draws every foe from its region: the pools, the elites, the boss and the foes the first region introduces",
		function()
			local intro = { [3] = "cavalry", [5] = "heavy_knight", [7] = "battle_priest" }
			for stage = 1, REGIONS do
				local st = RumbleData.STAGES[stage]
				for level = 1, LEVELS do
					local pool = st.pools[math.min(#st.pools, (level - 1) // 3 + 1)]
					local foes = list(stage, level)
					for k, foe in foes do
						expect(StationConfig.foe(foe.id) ~= nil).toBeTruthy()
						expect(foe.name).toBe((StationConfig.foe(foe.id) :: any).name)
						local last = k == #foes
						if level == LEVELS then
							expect(foe.boss).toBe(if k == 2 then true else nil)
							expect(if k == 2 then foe.id == st.boss else has(pool, foe.id)).toBeTruthy()
						elseif last and level >= 4 then
							expect(has(st.elites or pool, foe.id)).toBeTruthy()
							expect(foe.boss).toBeNil()
						elseif not (stage == 1 and intro[level] and k == 1) then
							expect(has(pool, foe.id)).toBeTruthy()
						end
					end
					if stage == 1 and intro[level] then
						expect(foes[1].id).toBe(intro[level])
					end
				end
			end
		end
	)

	it(
		"gives each foe v5's health for its tier times its kind's: a grunt 60, a brute 110, a guard 90, a captain 260",
		function()
			local T_ = WheelCampaign.TIER
			expect(T_.grunt).toBe(60)
			expect(T_.elite).toBe(110)
			expect(T_.guard).toBe(90)
			expect(T_.boss).toBe(260)
			for stage = 1, REGIONS do
				for level = 1, LEVELS do
					local foes = list(stage, level)
					for k, foe in foes do
						local tier = if level == LEVELS
							then (if k == 2 then "boss" else "guard")
							elseif k == #foes and level >= 4 then "elite"
							else "grunt"
						local kind = WheelCampaign.KIND_HP[(StationConfig.foe(foe.id) :: any).kind]
						expect(foe.hp).toBe(math.round(T_[tier] * kind))
					end
				end
			end
			local kinds = { knight = 1, archer = 0.7, mage = 0.8, ogre = 1.5, cavalry = 1.1, golem = 2, dragon = 1.6 }
			for kind, share in kinds do
				expect(WheelCampaign.KIND_HP[kind]).toBe(share)
			end
		end
	)

	it("never repeats a foe in a fight", function()
		for stage = 1, REGIONS do
			for level = 1, LEVELS do
				local seen: { [string]: boolean } = {}
				for _, foe in list(stage, level) do
					expect(seen[foe.id]).toBeNil()
					seen[foe.id] = true
				end
			end
		end
	end)

	it("makes the same fight every time, and a copy: changing one never changes the next", function()
		local reels = {}
		for k, set in WheelCampaign.REELS do
			reels[k] = reelText(set)
		end
		for stage = 1, REGIONS, 3 do
			local a, b = WheelCampaign.fight(stage, 7) :: W.Fight, WheelCampaign.fight(stage, 7) :: W.Fight
			expect(#a.foes).toBe(#b.foes)
			local ids, hp, shape = {}, b.foes[1].hp, reelText(b)
			for k, foe in a.foes do
				expect(foe.id).toBe(b.foes[k].id)
				ids[k] = foe.id
			end
			a.foes[1].hp = 1
			a.foes[1].id = "x"
			table.insert(a.top, "skull")
			a.top[1] = "x"
			table.insert(a.bot, "skull")
			a.bot[1] = "x"
			local c = WheelCampaign.fight(stage, 7) :: W.Fight
			expect(c.foes[1].hp).toBe(hp)
			expect(c.foes[1].id).toBe(ids[1])
			expect(reelText(c)).toBe(shape)
			for k, set in WheelCampaign.REELS do
				expect(reelText(set)).toBe(reels[k]) -- (the sets themselves are untouched)
			end
		end
	end)

	it("spins the Legion's reels harder as the regions go on, and gives a boss the captain's at least", function()
		-- the formula written out again, not read from the module
		local function wantRank(stage: number, level: number): number
			local rank = 1 + (stage - 1) // 2 + (if level >= 7 then 1 else 0)
			if level == LEVELS then
				rank = math.max(3, rank)
			end
			return math.min(5, rank)
		end
		for stage = 1, REGIONS do
			for level = 1, LEVELS do
				local rank = WheelCampaign.rank(stage, level)
				expect(rank).toBe(wantRank(stage, level))
				local fight = WheelCampaign.fight(stage, level) :: W.Fight
				expect(reelText(fight)).toBe(reelText(WheelCampaign.REELS[rank]))
				expect(fight.index).toBe(if level == LEVELS then 2 else 0)
			end
		end
		expect(WheelCampaign.rank(1, 1)).toBe(1)
		expect(WheelCampaign.rank(10, 9)).toBe(5)
		expect(#WheelCampaign.REELS).toBe(5)
		-- v5's own three come first, as the rules hold them
		for i = 1, 3 do
			expect(reelText(WheelCampaign.REELS[i])).toBe(reelText(W.DEFAULT_FIGHTS[i]))
		end
		-- the two harder sets, and all five different
		expect(reelText(WheelCampaign.REELS[4])).toBe(
			"eclaw,egore,ebite,ebite,eclaw,ebite|dbl,amp3,amp3,half,amp3,dbl,fizzle,skull"
		)
		expect(reelText(WheelCampaign.REELS[5])).toBe(
			"ebite,eclaw,ebite,egore,ebite,ebite|amp3,amp3,dbl,amp3,half,amp3,dbl,skull"
		)
		local seen: { [string]: boolean } = {}
		for _, set in WheelCampaign.REELS do
			expect(seen[reelText(set)]).toBeNil()
			seen[reelText(set)] = true
		end
	end)

	it("makes every battle a run the rules take, with the reference team", function()
		local n = 0
		for stage = 1, REGIONS do
			local team, titan = WheelCampaign.reference(stage)
			local fighters = WheelShow.fighters(team, titan)
			for level = 1, LEVELS do
				local run, why = W.new(fighters, 1, WheelCampaign.options(stage, level))
				expect(why).toBeNil()
				expect(run ~= nil and #run.foe == #list(stage, level)).toBeTruthy()
				n += 1
			end
		end
		expect(n).toBe(100)
	end)
end)

describe("WheelCampaign the sizes", function()
	it("has a finite, positive health and hit for each of the hundred, and hands them to the run", function()
		expect(#WheelCampaign.HP).toBe(REGIONS)
		expect(#WheelCampaign.DMG).toBe(REGIONS)
		for stage = 1, REGIONS do
			expect(#WheelCampaign.HP[stage]).toBe(LEVELS)
			expect(#WheelCampaign.DMG[stage]).toBe(LEVELS)
			for level = 1, LEVELS do
				local hp, dmg = WheelCampaign.size(stage, level)
				expect(hp > 0 and hp < 1e4 and hp == hp).toBeTruthy()
				expect(dmg > 0 and dmg < 1e4 and dmg == dmg).toBeTruthy()
				local opts = WheelCampaign.options(stage, level) :: W.Options
				expect(opts.foeHp).toBe(hp)
				expect(opts.foeDmg).toBe(dmg)
				expect(#(opts.fights :: { W.Fight })).toBe(1)
			end
		end
	end)

	it(
		"hits harder as the regions go on: the last region's is several times the first's, and none drops far",
		function()
			for level = 1, LEVELS - 1 do
				local _, first = WheelCampaign.size(1, level)
				local _, last = WheelCampaign.size(REGIONS, level)
				expect(last > 4 * first).toBeTruthy()
				for stage = 2, REGIONS do
					local _, before = WheelCampaign.size(stage - 1, level)
					local _, now = WheelCampaign.size(stage, level)
					expect(now > 0.85 * before).toBeTruthy()
				end
			end
		end
	)

	it("hits harder from level to level inside a region, but for the boss's, whose own tier is the load", function()
		for stage = 1, REGIONS do
			for level = 2, LEVELS - 1 do
				local _, before = WheelCampaign.size(stage, level - 1)
				local _, now = WheelCampaign.size(stage, level)
				expect(now > before).toBeTruthy()
			end
		end
	end)
end)

describe("WheelCampaign the reference team and the stars", function()
	it(
		"is the War Map's: three animals before the Titan, four after with the Titan last, trained to the level asked",
		function()
			for stage = 1, REGIONS do
				local team, titan = WheelCampaign.reference(stage)
				expect(#team).toBe(if stage <= 2 then 3 else 4)
				expect(titan).toBe(if stage <= 2 then nil else 4)
				for k, a in team do
					expect(a.s).toBe(RumbleData.REFERENCE[k])
					for _, stat in StationConfig.STATS do
						expect((a.trained :: any)[stat]).toBe(RumbleData.NEEDS[stage])
					end
				end
			end
			local other = WheelCampaign.reference(5, 3)
			expect((other[1].trained :: any).speed).toBe(3)
		end
	)

	it("gives the stars of a won fight: the win, nobody knocked out, the share of beats landed", function()
		local function stars(result: string, qtes: number, landed: number, fell: number, stage: number): number
			return WheelCampaign.stars(result, { qtes = qtes, landed = landed, fell = fell }, stage)
		end
		expect(stars("lost", 10, 10, 0, 1)).toBe(0)
		expect(stars("lost", 0, 0, 3, 1)).toBe(0)
		expect(stars("won", 100, 10, 2, 1)).toBe(1)
		expect(stars("won", 100, 10, 0, 1)).toBe(2)
		expect(stars("won", 100, 99, 1, 1)).toBe(2)
		expect(stars("won", 100, 99, 0, 1)).toBe(3)
		-- the third star at each region's own share, and not a beat under it
		for stage = 1, REGIONS do
			local third = WheelCampaign.THIRD[stage]
			expect(stars("won", 1000, math.ceil(third * 1000), 0, stage)).toBe(3)
			expect(stars("won", 1000, math.ceil(third * 1000) - 1, 0, stage)).toBe(2)
		end
		expect(stars("won", 0, 0, 0, 1)).toBe(2) -- (no beats at all is no share)
	end)

	it("asks more of the third star in the later regions, and holds the numbers the notes give", function()
		expect(table.concat(WheelCampaign.THIRD, ",")).toBe("0.6,0.65,0.7,0.75,0.8,0.85,0.85,0.85,0.85,0.85")
		for stage = 2, REGIONS do
			expect(WheelCampaign.THIRD[stage] >= WheelCampaign.THIRD[stage - 1]).toBeTruthy()
		end
	end)

	it("counts a fight's beats, the ones landed and the animals knocked out, as the events say", function()
		local function dice(seed: number): () -> number
			local x = seed * 7919 + 1
			return function()
				x = (x * 48271) % 2147483647
				return x / 2147483647
			end
		end
		for stage = 1, REGIONS, 3 do
			local team, titan = WheelCampaign.reference(stage)
			local fighters = WheelShow.fighters(team, titan)
			for level = 7, 10 do
				local run = W.new(fighters, level, WheelCampaign.options(stage, level)) :: any
				local rnd = dice(level)
				local qtes, landed, fell = 0, 0, 0
				for _ = 1, 20000 do
					if run.phase == "over" or run.round > 40 then
						break
					end
					local input = WheelShow.bot(run, { hit = 0.5, aim = 0.5 }, rnd)
					local ok, events = W.apply(run, input)
					expect(ok).toBe(true)
					for _, e in events do
						if e.t == "grade" or e.t == "parryResult" then
							qtes += e.n
							landed += e.hits
						elseif e.t == "dmg" and e.side == "me" and e.ko then
							fell += 1
						end
					end
				end
				expect(run.stats.qtes).toBe(qtes)
				expect(run.stats.landed).toBe(landed)
				expect(run.stats.fell).toBe(fell)
				expect(qtes > 0 and landed <= qtes).toBeTruthy()
			end
		end
	end)
end)

-- The bots' own dice (the run's Rng is never touched), as `WheelFit` has them.
local function dice(seed: number): () -> number
	local x = seed * 7919 + 1
	return function()
		x = (x * 48271) % 2147483647
		return x / 2147483647
	end
end

local POLICY = {
	perfect = { hit = 1, aim = 1 },
	good = { hit = 0.7, aim = 0.7 },
	mid = { hit = 0.4, aim = 0.4 },
	poor = { hit = 0.25, aim = 0.25 },
}

-- The share of `seeds` runs of battle (`stage`, `level`) that `policy` wins, with the reference team of animal level
-- `need` (the region's own when nil), and the mean rounds and stars. Seeds the fit never used.
local function rate(stage: number, level: number, policy: any, seeds: number, need: number?): (number, number, number)
	local team, titan = WheelCampaign.reference(stage, need)
	local fighters = WheelShow.fighters(team, titan)
	local won, rounds, stars = 0, 0, 0
	for seed = 1, seeds do
		local s = seed * 977 + level * 13 + stage
		local run = W.new(fighters, s, WheelCampaign.options(stage, level)) :: any
		local rnd = dice(s)
		for _ = 1, 20000 do
			if run.phase == "over" or run.round > 40 then
				break
			end
			expect((W.apply(run, WheelShow.bot(run, policy, rnd)))).toBe(true)
		end
		if run.result == "won" then
			won += 1
			rounds += run.round
			stars += WheelCampaign.stars("won", run.stats, stage)
		end
	end
	return won / seeds, if won > 0 then rounds / won else 0, stars / seeds
end

-- The mean over a region's nine regular levels.
local function regular(stage: number, policy: any, seeds: number, need: number?): (number, number)
	local win, rounds = 0, 0
	for level = 1, LEVELS - 1 do
		local w, r = rate(stage, level, policy, seeds, need)
		win += w / (LEVELS - 1)
		rounds += r / (LEVELS - 1)
	end
	return win, rounds
end

describe("WheelCampaign the bots' table", function()
	it(
		"is won by a perfect player, mostly by a good one, sometimes by a middling one and least by a poor one",
		function()
			for stage = 1, REGIONS do
				local perfect = regular(stage, POLICY.perfect, 6)
				local good, rounds = regular(stage, POLICY.good, 20)
				local mid = regular(stage, POLICY.mid, 20)
				local poor = regular(stage, POLICY.poor, 20)
				expect(perfect >= 0.99).toBeTruthy()
				expect(good >= 0.85).toBeTruthy()
				expect(mid >= 0.15 and mid <= 0.75).toBeTruthy()
				expect(poor <= 0.5).toBeTruthy()
				expect(perfect >= good and good >= mid and mid >= poor).toBeTruthy()
				expect(rounds >= 2.6 and rounds <= 4.8).toBeTruthy() -- (a fight is a few rounds)
			end
		end
	)

	it("makes a fight as long as it was fitted to be: the rounds a good player takes, level by level", function()
		for stage = 1, REGIONS do
			for level = 1, LEVELS do
				local _, rounds = rate(stage, level, POLICY.good, 12)
				local target = (if stage == 1 then WheelCampaign.TARGET.short else WheelCampaign.TARGET.rounds)[level]
				expect(rounds >= 0.7 * target and rounds <= 1.6 * target).toBeTruthy() -- (a little long: the win-rate ease slows the fit's rounds)
			end
		end
	end)

	it("is no wall level by level: the first six of a region are nearly always won, the next three mostly", function()
		for stage = 1, REGIONS do
			for level = 1, LEVELS - 1 do
				local win = rate(stage, level, POLICY.good, 30)
				if level <= 6 then
					expect(win >= 0.85).toBeTruthy()
				else
					expect(win >= 0.55).toBeTruthy()
				end
			end
		end
	end)

	it(
		"makes the boss of every region a fight a good player wins most of the time, and a perfect one always",
		function()
			for stage = 1, REGIONS do
				local perfect = rate(stage, LEVELS, POLICY.perfect, 8)
				local good, rounds = rate(stage, LEVELS, POLICY.good, 60)
				local mid = rate(stage, LEVELS, POLICY.mid, 40)
				expect(perfect >= 0.99).toBeTruthy()
				expect(good >= 0.65 and good <= 0.99).toBeTruthy()
				expect(mid <= 0.25).toBeTruthy()
				expect(rounds >= 4 and rounds <= 7.5).toBeTruthy()
			end
		end
	)

	it("asks for the animal level of the region: a team far under it fails, one far over it walks it", function()
		for _, stage in { 3, 5, 8 } do
			local need = RumbleData.NEEDS[stage]
			local under = regular(stage, POLICY.good, 16, 0)
			local at = regular(stage, POLICY.good, 16, need)
			local over = regular(stage, POLICY.good, 16, 70)
			expect(under < at and at < over).toBeTruthy()
			expect(under <= 0.8).toBeTruthy()
			expect(at >= 0.9).toBeTruthy()
			expect(over >= 0.95).toBeTruthy()
			local bossUnder = rate(stage, LEVELS, POLICY.good, 20, 0)
			local bossOver = rate(stage, LEVELS, POLICY.good, 20, 70)
			expect(bossUnder <= 0.4).toBeTruthy()
			expect(bossOver >= 0.9).toBeTruthy()
		end
	end)

	it("gives a good player a star or two in the later regions, and the third only to a better one", function()
		for _, stage in { 4, 7, 10 } do
			local _, _, stars = rate(stage, 5, POLICY.good, 40)
			local _, _, best = rate(stage, 5, POLICY.perfect, 8)
			expect(stars >= 1 and stars < 2.1).toBeTruthy() -- the win, sometimes nobody falling, not the beats' share
			expect(best >= 2.5).toBeTruthy() -- (a perfect player lands every beat, and a hit rarely knocks one out)
		end
	end)
end)
