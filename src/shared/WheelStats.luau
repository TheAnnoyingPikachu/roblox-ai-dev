--!strict
-- What an animal's six stats do in a Wheel Duel round (decision 0199, P8; decision 17: every stat does one visible
-- thing). `of` turns an owned animal into the numbers `WheelDuelRules.Fighter` takes, as multipliers on v5's own
-- numbers for a typical animal, so an animal with the reference stats plays exactly as v5 does:
--   health   -> hp: the wave fights' own formula (BattleRules.HP_BASE + HP_PER_HEALTH x health), over a typical animal's
--   strength -> power: the wave fights' damage formula (DMG_BASE + DMG_PER_STRENGTH x strength), over a typical animal's
--   defence  -> guard: the share of a foe's hit shrugged off, defence / (defence + DEF_HALF) (100 defence halves it, as
--               in a wave fight), and the animal's parry cuts that much more
--   speed    -> wide: its QTE windows are up to 1.5 times as wide (the card combat's: 1 + 0.5 x speed / (speed + 100))
--   mana     -> gain: it gains up to twice the power (the card combat's: 1 + mana / (mana + 100))
--   stamina  -> spare: at a high stamina level (SPARE_LEVEL) the team has a second redraw each round while it stands
--   War Camp -> its attack and health percents scale power and hp as they do in a wave fight; its charge percent over
--               100 starts the power bar partly charged (the card combat's War Drums, over the bar of three levels).
-- The stat values are `StationRules.stat`'s (grown by training, coat and all). These are first numbers, to be refitted
-- with bots (decision 0199, assumption 20); a stat that is never trained still does its one thing, only less.
-- An animal with no `stats` (a test sheet) gets the reference numbers. Pure: no Roblox API.

local BattleRules = require("./BattleRules")
local RumbleData = require("./RumbleData")
local StationRules = require("./StationRules")

export type Numbers = {
	hp: number, -- times a class's v5 health
	power: number,
	guard: number,
	wide: number,
	gain: number,
	spare: boolean,
	charge: number, -- the power bar's start, 0 to 300
}

local WheelStats = {}

-- A typical animal (an uncommon's) at level 0: the stats v5's own numbers stand for.
WheelStats.REF = { health = 45, strength = 25 }
WheelStats.SPARE_LEVEL = 70 -- the stamina level (of 140) that earns the team a second redraw: a fully trained stat
WheelStats.BAR = 3 -- the card combat's RUMBLE! bar was 100: this one is three levels of 100, so a head start counts this many times over
WheelStats.MAX_CHARGE = 300 -- WheelDuelRules.K.power.MAX (the spec checks)
WheelStats.GUARD_MAX = 0.8 -- WheelDuelRules.K.stat.GUARD_MAX (the spec checks)

-- v5's own numbers: what an animal with no stats to read is.
local function neutral(): Numbers
	return { hp = 1, power = 1, guard = 0, wide = 1, gain = 1, spare = false, charge = 0 }
end

-- The numbers of `animal` (an `Owned`), or the reference numbers when it has no stats.
function WheelStats.of(animal: StationRules.Owned): Numbers
	if animal.stats == nil then
		return neutral()
	end
	local function stat(name: any): number
		return StationRules.stat(animal, name)
	end
	local B, ref = BattleRules, WheelStats.REF
	local hp = (B.HP_BASE + B.HP_PER_HEALTH * stat("health")) / (B.HP_BASE + B.HP_PER_HEALTH * ref.health)
	local power = (B.DMG_BASE + B.DMG_PER_STRENGTH * stat("strength"))
		/ (B.DMG_BASE + B.DMG_PER_STRENGTH * ref.strength)
	local camp = animal.camp
	local drums = 100
	if camp then
		hp *= camp.health / 100
		power *= camp.attack / 100
		drums = camp.charge
	end
	local defence, speed, mana = stat("defence"), stat("speed"), stat("mana")
	return {
		hp = math.max(0.1, hp),
		power = math.max(0.1, power),
		guard = math.min(WheelStats.GUARD_MAX, defence / (defence + B.DEF_HALF)),
		wide = 1 + 0.5 * speed / (speed + 100),
		gain = 1 + mana / (mana + 100),
		spare = StationRules.level(animal, "stamina") >= WheelStats.SPARE_LEVEL,
		charge = math.min(WheelStats.MAX_CHARGE, RumbleData.headStart(drums) * WheelStats.BAR),
	}
end

return WheelStats
