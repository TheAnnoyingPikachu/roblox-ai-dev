--!strict
local T = require("./framework")
local PowerFlipbooks = require("../src/shared/PowerFlipbooks")

local describe, it, expect = T.describe, T.it, T.expect

describe("PowerFlipbooks", function()
	it("gives every book whole sheets of 8 frames, a hit inside the film, a look and real ids", function()
		for _, set in PowerFlipbooks.BOOKS do
			expect(#set).toBe(3)
			for _, book in set do
				expect(book.impact > 0 and book.impact + book.hold < book.frames).toBeTruthy()
				expect(book.look == "clear" or book.look == "domain").toBeTruthy()
				-- every film is side-on now (STATION-270): clear, its hit's reach and its own pin inside the picture
				expect(book.look).toBe("clear")
				if #book.sheets == 0 then -- no film was made (STATION-276): only its model performs it
					expect(book.stage ~= nil and book.reach == nil and book.pin == nil).toBeTruthy()
				else
					expect(#book.sheets == (book.frames + 7) // 8).toBeTruthy()
					expect((book.reach or 0) > 0).toBeTruthy()
					local own = book.pin :: PowerFlipbooks.Pin
					expect(own ~= nil and own.x > 0 and own.x < 1 and own.y > 0 and own.y <= 1 and own.scale > 1).toBeTruthy()
				end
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
		expect((rhino :: PowerFlipbooks.Book).look).toBe("clear")
		expect(PowerFlipbooks.of("rhino", "lava_rhino", 4)).toBeNil()
		local meerkat = PowerFlipbooks.of("meerkat", "blackhole_meerkat", 3) :: PowerFlipbooks.Book -- (one without a film)
		expect(meerkat.title).toBe("Event Horizon")
		expect(#meerkat.sheets).toBe(0)
		expect(PowerFlipbooks.timing(meerkat)).toBe(82 / 24) -- the hit every ★★★ book keeps
		expect(PowerFlipbooks.of("jackal", "sphinx_jackal", 1)).toBeNil() -- (posed the old way: no clips to stage)
	end)

	it("times a book: its hit, then the rest of the film and a short tail", function()
		local book = PowerFlipbooks.of("rhino", "lava_rhino", 1) :: PowerFlipbooks.Book
		local hit, after = PowerFlipbooks.timing(book)
		expect(math.abs(hit - 19 / 24) < 1e-9).toBeTruthy()
		expect(math.abs(hit + after - (48 / 24 + PowerFlipbooks.TAIL)) < 1e-9).toBeTruthy()
	end)

	it(
		"stages every book on its animal's baked clip or elephant pose, on the book's clock: lands on the hit, ends home",
		function()
			local staged, procedural = 0, 0
			for asset, set in PowerFlipbooks.BOOKS do
				for _, book in set do
					expect(book.stage ~= nil).toBeTruthy() -- (STATION-272: every film is performed by its model)
					local s = PowerFlipbooks.STAGES[book.stage :: string]
					expect(s ~= nil).toBeTruthy()
					staged += 1
					local clips = (require :: any)("../src/stations-client/Clips/" .. asset).clips
					local hit, length = book.impact / book.fps, book.frames / book.fps
					if s.clip == "tuskArc" or s.clip == "herdQuake" then
						-- WildMotion overlays these two poses on the baked breathing loop.
						procedural += 1
						expect(asset:match("^creature_elephant_") ~= nil).toBeTruthy()
						expect(clips.idle ~= nil and clips.idle.loop and clips.idle.length > 0).toBeTruthy()
						expect(s.own == nil).toBeTruthy()
						expect(hit).toBe(if s.clip == "tuskArc" then 19 / 24 else 82 / 24)
						expect(length).toBe(if s.clip == "tuskArc" then 2 else 6)
					else
						local clip = clips[s.clip]
						expect(clip ~= nil and not clip.loop).toBeTruthy()
						if s.own then -- a game clip slowed to the book's hit: its own hit inside it
							expect(s.own > 0 and s.own < hit and s.own < clip.length).toBeTruthy()
						else -- a clip keyed to the book
							expect(math.abs(clip.length - length) < 1e-9).toBeTruthy()
						end
					end
					if s.path then
						expect((s.reach or 0) >= 0.6).toBeTruthy() -- its front stops clear of the foes it rushes
						local d, up = PowerFlipbooks.travel(s, hit, 40, 10)
						expect(math.abs(d - 40) < 1e-9 and math.abs(up) < 1e-9).toBeTruthy()
						d, up = PowerFlipbooks.travel(s, length, 40, 10)
						expect(math.abs(d) < 1e-9 and math.abs(up) < 1e-9).toBeTruthy()
					end
					for _, k in s.shots do
						expect(k.on == "home" or k.on == "wide" or k.on == "land").toBeTruthy()
					end
				end
			end
			expect(procedural).toBe(8)
			expect(staged).toBe(123 + 4 * 3) -- four elephant variants, three books each
		end
	)

	it("charges a crash faster and faster, leaps on at its speed, lands on the hit and hops home", function()
		local s, dist, tall = PowerFlipbooks.STAGES.caldera, 40, 10
		local p = s.path :: { PowerFlipbooks.Key }
		local go, leap, land, back, home = p[2].t, p[3].t, p[4].t, p[5].t, p[6].t
		local function at(t: number): number
			return (PowerFlipbooks.travel(s, t, dist, tall))
		end
		expect(at(0)).toBe(0)
		expect(at(go)).toBe(0)
		local e = 1e-4
		local before, after = (at(leap) - at(leap - e)) / e, (at(leap + e) - at(leap)) / e
		expect(math.abs(before - after) < 0.01 * after).toBeTruthy() -- no jolt at take-off
		expect((at(go + 0.2) - at(go)) < (at(leap) - at(leap - 0.2))).toBeTruthy()
		local _, top = PowerFlipbooks.travel(s, (leap + land) / 2, dist, tall)
		expect(math.abs(top - (p[4].arc :: number) * tall) < 1e-9).toBeTruthy()
		expect(PowerFlipbooks.top(s)).toBe(p[4].arc)
		expect(at(back)).toBe(dist)
		expect(at(home - e) < 0.01).toBeTruthy()
		expect(at(6)).toBe(0)
		local _, high = PowerFlipbooks.travel(PowerFlipbooks.STAGES.rebirth, 2.85, dist, tall) -- the phoenix up high
		expect(math.abs(high - 1.7 * tall) < 1e-9).toBeTruthy()
		expect(PowerFlipbooks.travel(PowerFlipbooks.STAGES.quills, 0.5, dist, tall)).toBe(0) -- a throw stays home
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

	local function near(a: number, b: number): boolean
		return math.abs(a - b) < 1e-9
	end

	it("pins a film's feet point on the animal's feet, sized by its height, in the cell's shape", function()
		local p, aspect = PowerFlipbooks.PIN, PowerFlipbooks.CELL_W / PowerFlipbooks.CELL_H
		local cx, cy, fw, fh = PowerFlipbooks.pin(500, 450, 200, 1600, 900) -- left of the middle, as from the side shot
		expect(near(fh, 200 / 900 * p.scale)).toBeTruthy()
		expect(near(fw * 1600 / (fh * 900), aspect)).toBeTruthy()
		expect(near((cx - fw / 2 + p.x * fw) * 1600, 500)).toBeTruthy()
		expect(near((cy - fh / 2 + p.y * fh) * 900, 450)).toBeTruthy()
		-- a tiny or a huge animal: the least and the most of the screen's height
		local _, _, _, low = PowerFlipbooks.pin(800, 450, 1, 1600, 900)
		local _, _, _, high = PowerFlipbooks.pin(800, 450, 5000, 1600, 900)
		expect(near(low, p.min)).toBeTruthy()
		expect(near(high, p.max)).toBeTruthy()
	end)

	it("pins by a book's own point and scale when it has them", function()
		local own = { x = 0.1, y = 0.7, scale = 4 }
		local cx, cy, fw, fh = PowerFlipbooks.pin(300, 600, 100, 1600, 900, own)
		expect(near(fh, 100 / 900 * 4)).toBeTruthy()
		expect(near((cx - fw / 2 + own.x * fw) * 1600, 300)).toBeTruthy()
		expect(near((cy - fh / 2 + own.y * fh) * 900, 600)).toBeTruthy()
	end)

	it("keeps a pinned film on the screen and in shape on a narrow one", function()
		local cx, cy, fw, fh = PowerFlipbooks.pin(0, 900, 300, 1600, 900) -- feet at the bottom-left corner
		expect(near(cx, fw / 2)).toBeTruthy()
		expect(near(cy, 1 - fh / 2)).toBeTruthy()
		cx, cy, fw, fh = PowerFlipbooks.pin(1600, 0, 300, 1600, 900)
		expect(near(cx, 1 - fw / 2)).toBeTruthy()
		expect(near(cy, fh / 2)).toBeTruthy()
		cx, cy, fw, fh = PowerFlipbooks.pin(400, 600, 5000, 800, 1000) -- taller than wide: the width runs out
		expect(fw).toBe(1)
		expect(near(fw * 800 / (fh * 1000), PowerFlipbooks.CELL_W / PowerFlipbooks.CELL_H)).toBeTruthy()
		expect(near(cx, 0.5)).toBeTruthy()
	end)
end)
