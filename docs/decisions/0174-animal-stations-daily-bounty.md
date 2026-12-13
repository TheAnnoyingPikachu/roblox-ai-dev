# 0174: Animal Stations: a daily bounty level with a twist and a better prize

Date: 2026-12-13. Status: accepted (the owner approved the idea; the numbers are a first guess). Task: STATION-303.

## The level

One bounty a UTC day, a single level fought with the player's own team and no items: level 4 to 8 (by the day, never
the boss's) of the highest region the player can start. One of three twists, by the day: Iron Legion (foes have half
again as much health), Fury (foes hit 40% harder), Drought (only 1 stamina comes back a turn).

## The prize

Once a day, on winning: three times that level's first-clear coins, its first-clear XP and one power card from the
region's chest table (no move card). Training moves on as after any banked win (`RumbleCampaign.TRAIN_CUT`).

Losing or leaving costs nothing and it can be tried until it is won. It does not touch campaign progress, stars, the
kept run, the daily level banks or the count of levels won. The save keeps only the day claimed (`bounty`). A bounty
won after midnight is the one of the day it was started.

## Where

A card on the War Map's world view. It is gated as a campaign start is (`campaignStart`), and a campaign level still
on must be finished or left first. The request is `rumble_bounty`.
