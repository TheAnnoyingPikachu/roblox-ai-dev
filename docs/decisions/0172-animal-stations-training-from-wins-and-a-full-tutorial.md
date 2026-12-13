# 0172: Animal Stations: won battles train, stamina has no cap, and the tutorial teaches the rest

Date: 2026-12-13. Status: accepted (the owner said to do all four). Numbers are a first guess. Task: STATION-301.

## Won battles train

A campaign level banked (its first win of the UTC day, decision 0168) moves every training animal 3 minutes
on (`RumbleCampaign.TRAIN_CUT`). A second win that day does nothing, so level 1 cannot be farmed for it. The won panel
says so.

## Stamina

Changes 0171's pool. It is 8 plus 1 for each 100 of the team's Stamina stat, with no limit (was 14 at most). Guard
gives back 2 plus 1 for each 250, with no limit (was 5). A level starts with a third of the pool, 4 at least (was 4).
Half the pool was tried and rejected: common animals 15 levels under region 10's mark then won 9 runs of 20.

## Tutorial

The Professor's battle gains a third turn: Guard, an item (Acacia Pods), a move that costs stamina, then RUMBLE!
(`Script.ready` = 3, so no knight falls before it). The battle is no longer `locked`, so a sale and a combo are open
in it once the lessons are done.

## Also

The egg fix of STATION-293 is merged into this branch.
