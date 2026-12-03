# 0155: The Sahara Guardian comes only from a month's gifts all claimed or the Beta Shop

Date: 2026-12-03. Status: accepted (SHANNON) for the aim; how a month counts as finished and the shelf's look are
Claude's. Task: STATION-244. Replaces the beta reward of decision 0117 and makes the welcome page of decision 0150
true.

## Context

Decision 0117 gave the beta reward, the Sahara Guardian (`sahara_lion`, Eternal), to every save that played while
`StationConfig.BETA_GIFT` was set, once, at load. Decision 0150's welcome page already promised something else:
"Finish this month's gifts or get it in the Beta Shop. It is gone when the beta ends." SHANNON then asked: "make the
beta lion exclusive to those 2 conditions".

## Decision

- **A month's gifts.** While `BETA_GIFT` is set, a save that has claimed every milestone of the month planner it is
  counting (`StationRewards.MILESTONES`, days 1 to 28; `StationRewards.monthDone`) gets the Guardian once
  (`Profile.beta`, as before), in a coat rolled as for a purchase. The server asks after each month claim and at
  load; the load call only heals a claim whose gift was lost. Playing the beta alone no longer gives it.
- **The Beta Shop.** The Guardian's `PRODUCTS` entry is marked `beta`: the Eggs window's shelf shows it under
  "Beta Shop · gone when the beta ends", above the other Eternals, only while `BETA_GIFT` is set. A receipt for it is
  still granted after the beta ends, so nobody pays for nothing. Its `product` id stays nil ("Coming soon") until
  SHANNON makes the developer product and sets its price.
- The month card in Gifts says "claim all 9 for the Sahara Guardian (beta only)" while the save has not had it.
- Ending the beta is still one line: `BETA_GIFT = nil` stops both.

## Facts and assumptions

- Fact: the game is not public. Only saves on the private test place can hold a Guardian from the old rule, and
  they keep it (`Profile.beta` is set, so the month never gives a second).
- Assumption: "this month's gifts" means any month's planner finished while the beta runs, not one named month.
- Assumption: a save gets the Guardian at most once from the month, even if it also bought one.
- Hypothesis: the monthly planner needs 28 days played in one calendar month, so a player who starts after the
  4th cannot finish that month; a beta shorter than about a month leaves the shop as the only way.

## Not yet

The developer product (SHANNON, on the Creator Dashboard, at 499 Robux: SHANNON's price), the bundles and never
selling an animal the player owns (the shop step), a beta end date.
