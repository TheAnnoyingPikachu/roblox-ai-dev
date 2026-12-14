# 0188: Animal Stations: a harder campaign that asks for levels, and says so

Date: 2026-12-14. Status: accepted (the owner asked for it); measured headless, screens seen in Studio only.
Task: STATION-336. Changes 0167, 0168 (batches 6 and 7), 0177 and 0186.

## Why

The owner: the campaign was too easy, and training should mean something. A planning bot (not kept in the repository)
found that regions 1 to 4 fell to free attacks with no training, that a player with sharp presses never needed to
train, and that Mend, the Parry's strike back and the Roar were seldom worth choosing. A phone did not say whom the
enemy was after.

## Presses

| | Perfect | Great | Good | Miss |
| --- | --- | --- | --- | --- |
| An attack does | 100% | 92% | 85% | 40% |
| A dodge lets through | 20% | 30% | 40% | 100% |

Letters: S 97%, A 90%, B 84%.

## Levels

An animal's level is its six stat levels averaged, rounded down. In Jungle Rumble each one adds 2% health and hit.
It is on every card in Your animals.

Each region asks for one: 0, 4, 8, 12, 16, 20, 25, 30, 36, 42 (`RumbleRules.NEEDS`). A region's `campaign` number (in
place of `late`) makes its foes stronger in a campaign battle, so that a team of rare animals at that level, pressing
Great, clears it, and 8 levels short does not. The spec holds this: run it after a change to the moves, `PAY`, `LET`,
`SIZE` or a `campaign`. Commons need more levels, and better pressing fewer. The War Map says "Needs Lv 16. Your team
is Lv 12.", coloured by the team against rare animals at that level.

Training at no Training Grounds upgrade, four animals: Lv 16 is 24 station-hours, Lv 30 is 89, Lv 42 is 238. Two to
six stations run at once, and they run while the player is away.

## Moves

- Mend heals 30% of the most hurt animal's full health on Perfect presses, in place of 1.5 times its hit.
- A Parry strikes back as hard as the animal's free attack.
- A Roar costs 2 stamina, and the Titan still Stomps one foe.

## Enemies and screens

- The special enemies arrive one at a time through region 1: a Charger at level 3, an Armoured at 5, a Healer at 7.
- A team card shows what the foes' next hits take off it with nothing dodged: in red on the health bar, and as a
  figure. A phone's foe tags say whom each is after. A phone's explanation bubbles moved above LEAVE.

## Not done

The intro's lessons (step 2) and family moves (step 3). The admin's test fight sizes its foes from the team, so it is
not harder. No person has played these numbers yet.
