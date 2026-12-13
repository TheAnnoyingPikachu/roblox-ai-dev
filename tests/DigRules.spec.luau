--!strict
local T = require("./framework")
local DigRules = require("../src/shared/DigRules")
local StationProgress = require("../src/shared/StationProgress")

local describe, it, expect = T.describe, T.it, T.expect

local CELLS = DigRules.W * DigRules.H

local function boneAt(d: DigRules.Dig): number
	return next(d.under) :: number
end

describe("DigRules (decision 0180)", function()
	it("buries five bones in five squares, and shows nothing of them", function()
		for seed = 1, 50 do
			local d = DigRules.new(seed, 18)
			local n = 0
			for _ in d.under do
				n += 1
			end
			expect(n).toBe(#DigRules.BONES)
			for _, c in DigRules.view(d).cells do
				expect(c.layers).toBe(2)
				expect(c.bone).toBeNil()
				expect(c.peek).toBeNil()
				expect(c.near).toBeNil()
			end
		end
	end)

	it("brushes a bone up whole, with a peek first; the pick and the hammer crack it", function()
		local d = DigRules.new(7, 18)
		local at = boneAt(d)
		DigRules.dig(d, at, "brush")
		expect(DigRules.view(d).cells[at].peek).toBe(true)
		local _, _, up = DigRules.dig(d, at, "brush")
		expect(#up).toBe(1)
		expect(DigRules.view(d).cells[at].cracked).toBe(false)
		expect(d.digs).toBe(16)
		for _, tool in { "pick", "hammer" } do
			local e = DigRules.new(7, 18)
			DigRules.dig(e, boneAt(e), tool)
			expect(DigRules.view(e).cells[boneAt(e)].cracked).toBe(true)
		end
	end)

	it("charges a dig's cost, refuses an open square, no tool, no digs, and stops when over", function()
		local d = DigRules.new(3, 4)
		expect((DigRules.dig(d, 1, "hammer"))).toBe(true)
		expect(d.digs).toBe(1)
		local ok, code = DigRules.dig(d, 1, "pick")
		expect(ok).toBe(false)
		expect(code).toBe("dig_open")
		expect(d.digs).toBe(1)
		expect((DigRules.dig(d, CELLS, "shovel"))).toBe(false)
		expect((DigRules.dig(d, CELLS + 1, "pick"))).toBe(false)
		local _, short = DigRules.dig(d, CELLS, "hammer")
		expect(short).toBe("dig_short")
		DigRules.dig(d, CELLS, "pick")
		local _, over = DigRules.dig(d, CELLS - 1, "pick")
		expect(over).toBe("dig_over")
	end)

	it("pays a whole bone more than a cracked one, and the skeleton only when all five are whole", function()
		for _, tool in { "brush", "pick" } do
			local d = DigRules.new(11, 40)
			local pays, samples = 0, 0
			for cell in d.under do
				for _ = 1, 2 do
					local _, _, up = DigRules.dig(d, cell, tool)
					local a, b = DigRules.pay(d, up)
					pays, samples = pays + a, samples + b
				end
			end
			expect(math.floor(pays * 10 + 0.5)).toBe(if tool == "brush" then 20 else 5)
			expect(samples).toBe(if tool == "brush" then 3 else 0)
			expect(DigRules.over(d)).toBe(true)
		end
	end)

	it("gives the Dino Egg by a whole bone's chance, never twice a dig, and always for a whole skeleton", function()
		local function never()
			return 999999
		end
		local function always()
			return 0
		end
		local d = DigRules.new(1, 18)
		expect(DigRules.egg(d, {}, always)).toBe(false)
		d.cracked[1] = true
		expect(DigRules.egg(d, { 1 }, always)).toBe(false) -- a cracked bone hides none
		expect(DigRules.egg(d, { 2 }, never)).toBe(false)
		expect(DigRules.egg(d, { 2 }, always)).toBe(true)
		expect(DigRules.egg(d, { 3 }, always)).toBe(false)
		local due = DigRules.new(1, 2)
		expect(DigRules.egg(due, {}, never, true)).toBe(false) -- not before the dig is over
		due.digs = 0
		expect(DigRules.egg(due, {}, never, false)).toBe(false)
		expect(DigRules.egg(due, {}, never, true)).toBe(true) -- the day's first is sure by then
		local whole = DigRules.new(1, 18)
		whole.found = #DigRules.BONES
		expect(DigRules.egg(whole, { 5 }, never)).toBe(true)
	end)

	it("places every square in the pit and finds it again from where it stands", function()
		for cell = 1, CELLS do
			local x, z = DigRules.place(cell)
			expect(DigRules.squareAt(x, z)).toBe(cell)
			expect(DigRules.squareAt(x + 2.4, z - 2.4)).toBe(cell)
		end
		local half = DigRules.W * DigRules.SQUARE / 2
		expect(DigRules.squareAt(half + 0.1, 0)).toBeNil()
		expect(DigRules.squareAt(-half - 0.1, 0)).toBeNil()
		expect(DigRules.squareAt(0, DigRules.H * DigRules.SQUARE / 2 + 0.1)).toBeNil()
	end)

	it("counts the digs a day and gives a strong animal more", function()
		expect(DigRules.digs(0)).toBe(18)
		expect(DigRules.digs(59)).toBe(20)
		expect(DigRules.digs(999)).toBe(25)
		local p = StationProgress.defaults(0)
		for _ = 1, DigRules.PER_DAY + 2 do -- no limit on digging
			local _, ok = StationProgress.startDig(p, 100)
			expect(ok).toBe(true)
		end
		expect(p.dug.n).toBe(DigRules.PER_DAY + 2)
		StationProgress.dugEgg(p, 100)
		StationProgress.dugEgg(p, 100)
		StationProgress.startDig(p, 100)
		expect(StationProgress.dugEggs(p, 100)).toBe(2)
		expect(StationProgress.dugEggs(p, 101)).toBe(0)
		StationProgress.startDig(p, 101)
		expect(p.dug.n).toBe(1)
		expect(p.dug.eggs).toBe(0)
	end)
end)
