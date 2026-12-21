--!strict
-- What a Wheel Duel card looks like (decision 0199, the v5 HUD boards): each class and effect category's colours, the
-- one-line rule a card shows, a placeholder glyph, and how far, how big and how clear a card on a reel is by its
-- distance from the middle. Pure data and curves, no Roblox APIs (colours are 0xRRGGBB): `WheelHudKit` draws with them, and the spec keeps
-- every move and card the rules know in step with these tables. The boards' own glyphs are drawn vector art; until
-- there is art for them the glyph is an emoji or a letter (decision 0199: art is a placeholder).

local WheelCardLook = {}

export type Look = {
	frame: number, -- the frame and the picture's middle, as 0xRRGGBB
	light: number, -- the picture's top, and the class pill's words
	dark: number, -- the picture's bottom and edge, the name bar and the class pill
	word: string, -- the class pill's word
	effect: boolean, -- an effect card (a gold +N badge) or a move (a purple badge of its inputs)
}

local function look(frame: number, light: number, dark: number, word: string, effect: boolean): Look
	return { frame = frame, light = light, dark = dark, word = word, effect = effect }
end

-- The boards' kit (CARDS): frame, light, dark. A move's look is keyed by its class (`cls`), a card's by its category
-- (`cat`; the rules call the power cards' category SPECIAL, the boards POWER).
WheelCardLook.LOOKS = {
	attack = look(0xE8553A, 0xFF9A80, 0x6D2218, "ATTACK", false),
	defense = look(0x4A97E8, 0x9CCAFF, 0x1D3F6B, "DEFENCE", false),
	utility = look(0x44C46F, 0x9AF0B5, 0x1B5A31, "UTILITY", false),
	skull = look(0x8A8698, 0xC9C6D4, 0x3A3744, "SKULL", false),
	enemy = look(0xC2476B, 0xF08AA8, 0x561A2E, "LEGION", false),
	AMPLIFY = look(0xE0A020, 0xFFD877, 0x6B4A0A, "AMPLIFY", true),
	QTE = look(0x3F7FD0, 0x8FC0FF, 0x173A68, "QTE", true),
	BONUS = look(0x3AA05A, 0x8FE0A8, 0x17502B, "BONUS", true),
	TEAM = look(0x8A5CC8, 0xC8A6FF, 0x3D2268, "TEAM", true),
	DUD = look(0x7A7688, 0xBDB9CA, 0x34313E, "DUD", true),
	SPECIAL = look(0xA56BFF, 0xE0C8FF, 0x3B1D73, "POWER", true),
} :: { [string]: Look }

-- The plum card body, top to bottom, and the two badges' colours (the boards' kit), as 0xRRGGBB.
WheelCardLook.BODY_TOP = 0x3B2658
WheelCardLook.BODY_BOTTOM = 0x231536
WheelCardLook.MOVE_BADGE = 0x5B3FC0
WheelCardLook.EFFECT_BADGE = 0xFFD23C
WheelCardLook.EFFECT_BADGE_TEXT = 0x3A2606

-- A move row's look (`row.cls`), or a card row's (`row.cat`); a name the tables lack falls back to the dud grey.
function WheelCardLook.of(kind: string, row: { [string]: any }): Look
	return WheelCardLook.LOOKS[if kind == "move" then row.cls else row.cat] or WheelCardLook.LOOKS.DUD
end

-- The one line a card shows on the middle of a reel. The first nine rows are the boards' own words; the rest say what
-- the rules do in the same few words.
WheelCardLook.RULES = {
	swipe = "Plain hit, the free fallback",
	open = "+50% vs a full-health foe",
	claw = "Hits and leaves a Bleed",
	close = "Hits a weak foe harder",
	bite = "The biggest single hit",
	peck = "Weak hit, the free fallback",
	mend = "Heal one ally 20%",
	mark = "Foe takes +25% for 2 rounds",
	sap = "Foe deals 25% less",
	revive = "Stand a fallen ally back up",
	shove = "Basic hit, the free fallback",
	brace = "Take 30% less this round",
	taunt = "Single hits come to me",
	cover = "Shield an ally",
	ram = "A wider parry this round",
	skull = "A whiff. Nothing happens",
	eclaw = "A plain slash at one animal",
	egore = "Hits and leaves a Bleed",
	ebite = "A heavy single hit",
	amp3 = "Move becomes its amplified form",
	dbl = "The move hits twice as hard",
	half = "A milder amplified form",
	clutch = "Amplified form, on a Perfect only",
	steady = "Wider QTE windows",
	slow = "The QTE runs slower",
	net = "A miss counts as a Good",
	under = "Stronger when low on health",
	opener = "Stronger if nobody has struck",
	hunter = "Stronger against a Mark",
	vulture = "Stronger against a Bleed",
	ppay = "Stronger on a Perfect",
	cheer = "The next ally hits harder",
	pass = "The next ally's windows widen",
	fizzle = "Half strength",
	pw1 = "Charges the power bar",
	pw2 = "Charges the power bar more",
	pw3 = "Charges the power bar most",
} :: { [string]: string }

-- A placeholder glyph for each row; `GLYPH_FALLBACK` (by look key) covers any the rules add before art does.
WheelCardLook.GLYPHS = {
	swipe = "🐾",
	open = "⚔",
	claw = "🐾",
	close = "🗡",
	bite = "🦷",
	peck = "🐦",
	mend = "💚",
	mark = "🎯",
	sap = "💤",
	revive = "✨",
	shove = "💥",
	brace = "🛡",
	taunt = "💬",
	cover = "🛡",
	ram = "🐏",
	skull = "💀",
	eclaw = "🐾",
	egore = "🩸",
	ebite = "🦷",
	amp3 = "⭐",
	dbl = "⭐",
	half = "⭐",
	clutch = "⭐",
	steady = "✋",
	slow = "⌛",
	net = "🕸",
	under = "⬆",
	opener = "⚡",
	hunter = "🎯",
	vulture = "🩸",
	ppay = "💰",
	cheer = "📣",
	pass = "🤝",
	fizzle = "☁",
	pw1 = "🔥",
	pw2 = "🔥",
	pw3 = "🔥",
} :: { [string]: string }
WheelCardLook.GLYPH_FALLBACK = {
	attack = "⚔",
	defense = "🛡",
	utility = "✨",
	skull = "💀",
	enemy = "👹",
	AMPLIFY = "⭐",
	QTE = "⌛",
	BONUS = "⬆",
	TEAM = "🤝",
	DUD = "☁",
	SPECIAL = "🔥",
} :: { [string]: string }

function WheelCardLook.glyph(kind: string, row: { [string]: any }): string
	local key = if kind == "move" then row.cls else row.cat
	return WheelCardLook.GLYPHS[row.id] or WheelCardLook.GLYPH_FALLBACK[key] or "?"
end

-- A rule is keyed by row id, and the move and the card called "skull" share one: the card is a dud with no effect on
-- the move (a move that rolled Skull is a different thing).
local CARD_RULES = { skull = "No effect on the move" }

-- The one line a move or card says of itself.
function WheelCardLook.rule(kind: string, row: { [string]: any }): string
	return (if kind == "card" then CARD_RULES[row.id] else nil) or WheelCardLook.RULES[row.id] or ""
end

-- The text over a panel's right edge: the card's name, what it adds, what it does (the boards: "3x: +3 QTEs, amplified
-- move"; "Opening Slash: +50% vs a full-health foe").
function WheelCardLook.head(kind: string, row: { [string]: any }): string
	local rule = WheelCardLook.rule(kind, row)
	-- (the rules' names are capitals: the boards write "Opening Slash", and leave "3x" as it is)
	local name = string.gsub(row.name, "%f[%w]%a%w*", function(word: string)
		return string.upper(string.sub(word, 1, 1)) .. string.lower(string.sub(word, 2))
	end)
	if kind == "move" then
		return `{name}: {rule}`
	end
	local add = if row.qadd > 0 then `+{row.qadd} QTE{if row.qadd == 1 then "" else "s"}, ` else ""
	return `{name}: {add}{rule}`
end

-- A card on a reel by its distance `d` from the middle (in slots, signed): how far it sits from the centre (deck
-- units), how big it is next to the middle card, and how clear. The boards' row of five cards, read off at their
-- 1000-wide deck; the cards past the third thin out the same way.
local OFFSET = { 0, 68, 121.5, 165 }
local SCALE = { 1, 0.75, 0.58, 0.46 }
local ALPHA = { 1, 0.9, 0.62, 0.38 }
local PAST = { offset = 44, scale = 0.12, alpha = 0.2 } -- each slot past the third

function WheelCardLook.at(d: number): (number, number, number)
	local a = math.abs(d)
	local i = math.floor(a)
	local offset, scale, alpha
	if i >= 3 then
		local over = a - 3
		offset = OFFSET[4] + over * PAST.offset
		scale = math.max(0.3, SCALE[4] - over * PAST.scale)
		alpha = math.max(0.12, ALPHA[4] - over * PAST.alpha)
	else
		local f = a - i
		offset = OFFSET[i + 1] + (OFFSET[i + 2] - OFFSET[i + 1]) * f
		scale = SCALE[i + 1] + (SCALE[i + 2] - SCALE[i + 1]) * f
		alpha = ALPHA[i + 1] + (ALPHA[i + 2] - ALPHA[i + 1]) * f
	end
	return if d < 0 then -offset else offset, scale, alpha
end

return WheelCardLook
