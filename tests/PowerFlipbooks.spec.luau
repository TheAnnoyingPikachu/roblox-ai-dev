--!strict
local T = require("./framework")
local PowerFlipbooks = require("../src/shared/PowerFlipbooks")

local describe, it, expect = T.describe, T.it, T.expect

describe("PowerFlipbooks", function()
	it("gives every book whole sheets of 8 frames, a hit inside the film, a look and real ids", function()
		for _, set in PowerFlipbooks.BOOKS do
			expect(#set).toBe(3)
			for _, book in set do
				expect(#book.sheets == (book.frames + 7) // 8).toBeTruthy()
				expect(book.impact > 0 and book.impact + book.hold < book.frames).toBeTruthy()
				expect(book.look == "clear" or book.look == "domain").toBeTruthy()
				for _, id in book.sheets do
					expect(string.match(id, "^rbxassetid://%d+$") ~= nil).toBeTruthy()
				end
				expect(#book.title > 0).toBeTruthy()
			end
			expect(set[1].frames < set[2].frames and set[2].frames < set[3].frames).toBeTruthy()
		end
	end)

	it("finds an animal's book by species and version, and none for an animal without", function()
		local rhino = PowerFlipbooks.of("rhino", "lava_rhino", 3)
		expect(rhino ~= nil).toBeTruthy()
		expect((rhino :: PowerFlipbooks.Book).title).toBe("Caldera Crash")
		expect((rhino :: PowerFlipbooks.Book).look).toBe("domain")
		expect(PowerFlipbooks.of("rhino", "lava_rhino", 4)).toBeNil()
		expect(PowerFlipbooks.of("jackal", nil, 1)).toBeNil()
	end)

	it("times a book: its hit, then the rest of the film and a short tail", function()
		local book = PowerFlipbooks.of("rhino", "lava_rhino", 1) :: PowerFlipbooks.Book
		local hit, after = PowerFlipbooks.timing(book)
		expect(math.abs(hit - 19 / 24) < 1e-9).toBeTruthy()
		expect(math.abs(hit + after - (48 / 24 + PowerFlipbooks.TAIL)) < 1e-9).toBeTruthy()
	end)

	it("finds a frame's sheet and cell, two across and four down", function()
		local s, x, y = PowerFlipbooks.cell(0)
		expect(s).toBe(1)
		expect(x).toBe(0)
		expect(y).toBe(0)
		s, x, y = PowerFlipbooks.cell(7)
		expect(s).toBe(1)
		expect(x).toBe(512)
		expect(y).toBe(642)
		s, x, y = PowerFlipbooks.cell(9)
		expect(s).toBe(2)
		expect(x).toBe(512)
		expect(y).toBe(0)
		s = PowerFlipbooks.cell(143)
		expect(s).toBe(18)
	end)
end)
