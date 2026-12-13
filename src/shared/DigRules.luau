--!strict
-- The Fossil Dig (decision 0180, SHANNON's pick), on the open land by the sealed gate: five bones under a 6 by 5
-- pit, two layers of dirt over each square. Brush takes one layer and is safe (at one layer a bone under it peeks
-- through). Pick takes a square's whole depth for one dig, hammer a plus of five squares for three, and either one
-- cracks a bone it reaches. A cleared empty square says how many bones touch it. The server holds the dig; the
-- screen is only told what `view` gives. No Roblox APIs. Draft numbers, none playtested.

local Rng = require("./Rng")

local DigRules = {}

DigRules.W, DigRules.H = 6, 5
DigRules.BONES = { "skull", "ribs", "leg", "leg", "ribs" }
DigRules.PER_DAY = 3 -- the digs a day that pay coins; any number may be dug
DigRules.EGGS_PER_DAY = 3
DigRules.BASE_DIGS = 18
DigRules.TOOLS = { brush = 1, pick = 1, hammer = 3 } :: { [string]: number } -- the digs each takes
DigRules.SQUARE = 5 -- a square's side, studs

export type Dig = {
	layers: { number }, -- 2, 1 or 0 (cleared) a square, row by row
	under: { [number]: number }, -- square -> which bone
	cracked: { [number]: boolean }, -- by bone
	digs: number,
	found: number,
	egg: boolean?, -- this dig has given its Dino Egg
	paid: boolean?, -- one of the day's paying digs
}

-- Where square `cell`'s middle is from the pit's (studs; x across, z back from the way in).
function DigRules.place(cell: number): (number, number)
	local x, y = (cell - 1) % DigRules.W, (cell - 1) // DigRules.W
	return (x - (DigRules.W - 1) / 2) * DigRules.SQUARE, (y - (DigRules.H - 1) / 2) * DigRules.SQUARE
end

-- The square at (x, z) from the pit's middle, if any.
function DigRules.squareAt(x: number, z: number): number?
	local col = math.floor(x / DigRules.SQUARE + DigRules.W / 2)
	local row = math.floor(z / DigRules.SQUARE + DigRules.H / 2)
	if col < 0 or col >= DigRules.W or row < 0 or row >= DigRules.H then
		return nil
	end
	return row * DigRules.W + col + 1
end

-- The digs a dig starts with: the best strength level among the player's animals gives up to 7 more.
function DigRules.digs(strength: number): number
	return DigRules.BASE_DIGS + math.clamp(math.floor(strength / 20), 0, 7)
end

function DigRules.new(seed: number, digs: number): Dig
	local state = Rng.seed(seed, 0xD16)
	local d: Dig = { layers = {}, under = {}, cracked = {}, digs = digs, found = 0 }
	for i = 1, DigRules.W * DigRules.H do
		d.layers[i] = 2
	end
	for k = 1, #DigRules.BONES do
		local at
		repeat
			at, state = Rng.int(state, 1, DigRules.W * DigRules.H)
		until d.under[at] == nil
		d.under[at] = k
	end
	return d
end

local function plus(cell: number): { number }
	local x, y = (cell - 1) % DigRules.W, (cell - 1) // DigRules.W
	local out = { cell }
	for _, step in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local a, b = x + step[1], y + step[2]
		if a >= 0 and a < DigRules.W and b >= 0 and b < DigRules.H then
			table.insert(out, b * DigRules.W + a + 1)
		end
	end
	return out
end

function DigRules.over(d: Dig): boolean
	return d.digs <= 0 or d.found >= #DigRules.BONES
end

-- Dig `cell` with `tool`. Returns whether it was done, the code when not, and the bones it brought up.
function DigRules.dig(d: Dig, cell: number, tool: string): (boolean, string?, { number })
	local cost = DigRules.TOOLS[tool]
	local up: { number } = {}
	if cost == nil or d.layers[cell] == nil then
		return false, "dig", up
	elseif DigRules.over(d) then
		return false, "dig_over", up
	elseif d.digs < cost then
		return false, "dig_short", up
	end
	local cells = {}
	for _, c in if tool == "hammer" then plus(cell) else { cell } do
		if d.layers[c] > 0 then
			table.insert(cells, c)
		end
	end
	if #cells == 0 then
		return false, "dig_open", up
	end
	d.digs -= cost
	for _, c in cells do
		d.layers[c] = if tool == "brush" then d.layers[c] - 1 else 0
		local bone = d.under[c]
		if bone and d.layers[c] == 0 then
			d.found += 1
			table.insert(up, bone)
			if tool ~= "brush" then
				d.cracked[bone] = true
			end
		end
	end
	return true, nil, up
end

-- How many bones touch `cell` (the eight round it).
function DigRules.near(d: Dig, cell: number): number
	local x, y = (cell - 1) % DigRules.W, (cell - 1) // DigRules.W
	local n = 0
	for at in d.under do
		local a, b = (at - 1) % DigRules.W, (at - 1) // DigRules.W
		if at ~= cell and math.abs(a - x) <= 1 and math.abs(b - y) <= 1 then
			n += 1
		end
	end
	return n
end

-- What the screen may see: each square's layers, the bone on a cleared one (and whether it cracked), a peek at one
-- under a single layer, and a cleared empty square's count. Nothing about a square still two layers deep.
export type Cell = { layers: number, bone: string?, cracked: boolean?, peek: boolean?, near: number? }
export type View = { cells: { Cell }, digs: number, found: number, whole: number, over: boolean }

function DigRules.view(d: Dig): View
	local cells: { Cell } = {}
	local cracked = 0
	for i, layers in d.layers do
		local bone = d.under[i]
		local c: Cell = { layers = layers }
		if layers == 0 then
			if bone then
				c.bone, c.cracked = DigRules.BONES[bone], d.cracked[bone] == true
				cracked += if d.cracked[bone] then 1 else 0
			else
				c.near = DigRules.near(d, i)
			end
		elseif layers == 1 and bone then
			c.peek = true
		end
		cells[i] = c
	end
	return { cells = cells, digs = d.digs, found = d.found, whole = d.found - cracked, over = DigRules.over(d) }
end

-- What bringing up `bones` pays (a StationRewards.Spec's numbers, in wave pays), with the whole skeleton's bonus
-- when this dig has just found its fifth bone and none is cracked.
function DigRules.pay(d: Dig, bones: { number }): (number, number)
	local pays, samples = 0, 0
	for _, bone in bones do
		pays += if d.cracked[bone] then 0.1 else 0.3
	end
	if #bones > 0 and d.found >= #DigRules.BONES and next(d.cracked) == nil then
		pays += 0.5
		samples += 3
	end
	return pays, samples
end

-- The Dino Egg (decision 0182; SHANNON: eggs "must drop frequently enough to keep people playing", "2 or 3" a day
-- for who is at it a while). The day's first is sure by the end of the day's PER_DAY'th dig. Each bone brought up
-- whole has this chance in a million of coming with one, and a whole skeleton always does. One a dig,
-- EGGS_PER_DAY a day: about 15 to 20 digs for three.
DigRules.EGG_PPM = 60000

-- Whether `bones`, just brought up, come with the egg. `roll()` gives 0 to 999999; `sure`: this dig may not end
-- without one.
function DigRules.egg(d: Dig, bones: { number }, roll: () -> number, sure: boolean?): boolean
	if d.egg then
		return false
	end
	local _, samples = DigRules.pay(d, bones) -- samples come only with a skeleton just finished whole
	local won = samples > 0 or (sure == true and DigRules.over(d))
	for _, bone in bones do
		won = won or (not d.cracked[bone] and roll() < DigRules.EGG_PPM)
	end
	d.egg = won or nil
	return won
end

return DigRules
