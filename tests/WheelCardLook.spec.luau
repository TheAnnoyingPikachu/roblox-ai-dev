--!strict
-- WheelCardLook (decision 0199, the v5 HUD boards): every move and card the rules know has a look, a rule line and a
-- glyph, nothing in the tables is left over from a row the rules dropped, and a card's place on a reel by its
-- distance from the middle is symmetric, continuous and fades the farther it sits.
local T = require("./framework")
local W = require("../src/shared/WheelDuelRules")
local Look = require("../src/shared/WheelCardLook")

local describe, it, expect = T.describe, T.it, T.expect

describe("WheelCardLook tables", function()
	it("gives every move and card a look of the right kind", function()
		for id, row in W.MOVES do
			local l = Look.of("move", row)
			expect(Look.LOOKS[row.cls] == l).toBeTruthy()
			expect(l.effect).toBeFalsy()
			expect(#l.word > 0).toBeTruthy()
			expect(id).toBe(row.id)
		end
		for _, row in W.CARDS do
			local l = Look.of("card", row)
			expect(Look.LOOKS[row.cat] == l).toBeTruthy()
			expect(l.effect).toBeTruthy()
		end
	end)

	it("gives every move and card a rule line and a glyph, and keeps no row the rules dropped", function()
		for _, kind in { "move", "card" } do
			for id, row in if kind == "move" then W.MOVES else W.CARDS do
				expect(#(Look.RULES[id] or "") > 0).toBeTruthy()
				expect(#(Look.GLYPHS[id] or "") > 0).toBeTruthy()
				expect(#Look.glyph(kind, row) > 0).toBeTruthy()
			end
		end
		for id in Look.RULES do
			expect(W.MOVES[id] ~= nil or W.CARDS[id] ~= nil).toBeTruthy()
		end
		for id in Look.GLYPHS do
			expect(W.MOVES[id] ~= nil or W.CARDS[id] ~= nil).toBeTruthy()
		end
	end)

	it("falls back to a class glyph and the dud look for a row it has not heard of", function()
		local row = { id = "new", name = "NEW", cls = "attack", cat = "NEW", qadd = 0 }
		expect(Look.glyph("move", row)).toBe(Look.GLYPH_FALLBACK.attack)
		expect(Look.glyph("card", row)).toBe("?")
		expect(Look.of("card", row) == Look.LOOKS.DUD).toBeTruthy()
		for key in Look.LOOKS do
			expect(#(Look.GLYPH_FALLBACK[key] or "") > 0).toBeTruthy()
		end
	end)

	it("writes a panel head the way the boards do", function()
		expect(Look.head("move", W.MOVES.open)).toBe("Opening Slash: +50% vs a full-health foe")
		expect(Look.head("card", W.CARDS.amp3)).toBe("3x: +3 QTEs, Move becomes its amplified form")
		expect(Look.head("card", W.CARDS.steady)).toBe("Steady Hand: +1 QTE, Wider QTE windows")
		-- (the Skull move and the Skull card share an id and say different things)
		expect(Look.head("move", W.MOVES.skull)).toBe("Skull: A whiff. Nothing happens")
		expect(Look.head("card", W.CARDS.skull)).toBe("Skull: No effect on the move")
		expect(Look.rule("card", W.CARDS.skull) ~= Look.rule("move", W.MOVES.skull)).toBeTruthy()
	end)
end)

describe("WheelCardLook.at", function()
	it("sits the middle card in the middle, whole and clear", function()
		local x, s, a = Look.at(0)
		expect(x).toBe(0)
		expect(s).toBe(1)
		expect(a).toBe(1)
	end)

	it("is the same on both sides, and the farther a card is the farther out, smaller and fainter", function()
		local px, ps, pa = 0, 1, 1
		for i = 1, 24 do
			local d = i * 0.25
			local x, s, a = Look.at(d)
			local nx, ns, na = Look.at(-d)
			expect(nx).toBe(-x)
			expect(ns).toBe(s)
			expect(na).toBe(a)
			expect(x > px).toBeTruthy()
			expect(s <= ps).toBeTruthy()
			expect(a <= pa).toBeTruthy()
			expect(s > 0 and a > 0).toBeTruthy()
			px, ps, pa = x, s, a
		end
	end)

	it("moves smoothly as a reel turns, with no jump at a slot or at the third", function()
		for _, d in { 0.999, 1.999, 2.999, 3.999 } do
			local x0, s0, a0 = Look.at(d)
			local x1, s1, a1 = Look.at(d + 0.002)
			expect(math.abs(x1 - x0) < 0.3).toBeTruthy()
			expect(math.abs(s1 - s0) < 0.005).toBeTruthy()
			expect(math.abs(a1 - a0) < 0.005).toBeTruthy()
		end
	end)
end)
