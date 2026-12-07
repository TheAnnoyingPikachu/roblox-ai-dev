# Rumble Turns in the play-by-play look: the checkpoint

SHANNON, 2026-12-06, after the ForgeGUI play-by-play concepts of the battle menu: "ok caan you implement all of that
stuff into the game, but redo the score meter". Built as one PR: tasks STATION-256 to STATION-260, decision 0163
(the meter, move cards, the look) and an amendment to decision 0162 (the ★ and ★★ films pinned). Every number is a
greybox draft. Each question has a recommendation and what happens if it is rejected; nothing below is public or
irreversible. Then (same day) the official version: tasks STATION-261 to 264, decision 0164.

## The official version (2026-12-06): what SHANNON asked

- "ok no more grey box, we're making the official version. ok can we do the menus to be much more like the command menu
  playbyplay concepts? and make the bar like a down to up bar that fills slowly and changes colour and burns brighter
  with each rank of score, dont stick to the ZZZ example exactly, do what seems right and holds true to those number
  rating systems"
- "oh and zoom out from the animals slightly and give them enough space between each other"
- "also the menu should flow, so each option should take you to the next very plainly, attack item card one after the
  other, also make it so animals attack in the order that they are in the team so you cant choose who goes first"
- "also the choosing what enemy to hit doesnt reliably swap between their models"
- "also get rid of the enemy team thing in the top for now as its just clutter"
- Answers: an animal may now attack AND use an item AND carry a card in one turn ("Yes, all three");
  rank ladder D C B A S SS SSS Z ZZ ZZZ (ten ranks); menus get ForgeGUI-painted pieces.

Questions 1 (ladder), 2 (numbers), 12 (flow), 13 (Back), 14 (selling) and 15 (cream panels) are answered or replaced
by these words; the new questions follow 20.

## Questions for SHANNON (with recommendations)

1. (replaced, see 21-39) **Ladder:** D C B A, then S, SSS, Z and ZZZ as you named them. There is no SS or ZZ, though
   the concept bar shows ZZ. **Recommend:** keep. If you want them, SS would sit at 125 and ZZ at 250, which adds two
   shatters.
2. (replaced by 24) **Numbers:** S at 100, SSS 150, Z 200, ZZZ 300. RUMBLE! is x1, x1.6, x2.2, then x3 plus the
   Titan's ★★★. **Recommend:** play it and tune at the feel gate.
3. **RUMBLE! spends the whole meter** (its own KOs refill a little). **Recommend:** keep, so the choice is spend now or
   bank. The alternative is dropping one rank per use.
4. **The meter is kept across levels and empties at the stage's end or on a loss.** **Recommend:** keep.
5. **Two letters:** the won panel's press grade ("Presses: A") and the meter's rank. **Recommend:** keep both. The
   alternative is showing the meter's best rank that level.
6. **ZZZ:** an UNLEASH / LATER screen at the next plan, with the camera on the Titan. **Recommend:** keep.
7. **Move cards:** Sweep, Double and Drain are built. Pierce needs foes that guard; Swap Coat and the picker's
   "Weakness" need an element system. **Recommend:** tell us whether you want elements at all before anyone designs
   them.
8. **One card per animal:** a move card takes the power card's place. **Recommend:** keep (no remote change). The
   alternative is a second slot, which is a remote-contract change.
9. **Move-card numbers:** cost 2/2/1, extra presses 1/2/1, Drain heals 50% split over the team, one of each in the
   deck, the Titan carries none. **Recommend:** draft as listed.
10. **Card art** is the 3D portrait of the team animal of that class, with its film's title (SUNFALL). **Recommend:**
    keep for now. ForgeGUI has credits, so painted card art can be made, but it has to be uploaded to Roblox to show
    in the game, and uploads wait for your go. Say yes and the art follows, one picture a card.
11. **Card size shows its chain** (★ small, ★★★ big, move cards smallest). **Recommend:** keep.
12. (replaced, see 21-39) **Pokemon flow:** who → MOVES / ITEMS / YOUR CARDS / GUARD → pick. A card can go on first
    through YOUR CARDS, and after the move you are asked only if a card fits. **Recommend:** keep.
13. (replaced, see 21-39) **Back goes one step back,** and Back on the review reopens the last animal. This answers
    STATION-255's open question. **Recommend:** yes.
14. (replaced, see 21-39) **Selling** is through YOUR CARDS → SELL A CARD, so keys and pad can reach it.
    **Recommend:** yes.
15. (replaced, see 21-39) **Cream panels in Rumble** instead of 0114's dark glass. Wave fights stay glass.
    **Recommend:** yes, for Rumble Turns only.
16. **The camera cuts to each animal's side shot while it presses** (the CHAIN x7 concept). **Recommend:** yes.
17. **★/★★ films play over the hidden animal from a side shot, with no blur.** The films' close-ups read as a window
    around it. **Recommend:** try it. The alternative is keeping the blur, or pinning only the wide shots.
18. **BLOCK! is a red ring with a shield, on the old 1.1 s timing. Defence's Stop wears the HOLD bar but is still one
    press.** **Recommend:** keep; a real Hold comes with new press kinds.
19. **Please try a real gamepad and a phone.** Studio stood in with `UiInput`/`UiSize`. The pad buttons now show on
    touch only.
20. **For your information:** a pre-existing softlock is fixed. If the hand held every card, the won panel could not
    go on.

The official version (STATION-261 to 264, decision 0164):

21. **Team order:** animals act 1, 2, 3, then the Titan; there is no "who goes first" step. **Recommend:** keep. If
    rejected: the who step returns and the rules take any order again.
22. **All three in one act, the item first:** an animal attacks or Guards, uses an item and carries a card in one turn,
    and its item takes effect before its move. **Recommend:** keep. If rejected: an item takes the attack's place again.
23. **The War Horn counts for every card that turn,** also the cards of animals before the one that blows it.
    **Recommend:** keep (one rule, shown on the review). If rejected: only the cards after it.
24. **Ten ranks and RUMBLE!'s powers:** D 0, C 25, B 50, A 75, S 100, SS 125, SSS 150, Z 200, ZZ 250, ZZZ 300;
    RUMBLE! from S at x1, x1.3, x1.6, x2.2, x2.6, then x3 plus the standing Titan's ★★★. **Recommend:** play it and tune
    at the feel gate. If rejected: name the ranks or numbers to change; each is one line of `RumbleRules.RANKS`.
25. **The meter falls:** a Miss press takes 7% of it off, a hit let through in the dodges 12%, a Good dodge 6%; it can
    fall a rank. **Recommend:** keep. If a sloppy player feels punished: 5% and 9% (in the simulation the sloppy presser
    then gets 3.7 RUMBLE!s a stage and clears 81% of stages).
26. **Slower fill past S:** each gain counts S / the meter (two thirds at SSS, half at Z, 0.4 at ZZ). **Recommend:**
    keep, so ZZZ is earned. If rejected: every gain counts in full at every rank, and ZZZ comes much sooner.
27. **Gains:** a fired card 10/16/22 by its stars, a combo 6 a card, a KO 2, a Perfect press 2, a Great press 1 (new).
    **Recommend:** as drafted. If rejected: name the numbers to change (`RumbleRules.FILL`).
28. **The pacing,** from a bot simulation, not proof. The median turn each rank is first reached by a good presser: S 3,
    SS 4, SSS 5, Z 9, ZZ 17, and ZZZ in 22% of 30-turn runs; a clean presser reaches ZZZ on turn 12; a sloppy one sits
    at B to A (S on 13% of turns) and gets 1.9 RUMBLE!s a stage (9.3 before), clearing 73% of stages (83% before).
    **Recommend:** accept: style ranks reward clean play. If rejected: the lower losses of question 25.
29. **An item's 0.5 s beat** before its animal's move, with its ally's new health shown then. **Recommend:** keep. If
    rejected: no beat (the item shows as the move starts).
30. **Spacing by size and the zoom by the field of view:** 6 studs between neighbours whatever their size, the Legion's
    second file half a lane over, and the camera widened from FOV 40 to 48 instead of moved back. **Recommend:** keep
    (reasons as decision 0164's question 10: moving back puts the field's watchtower in the home shot). If rejected: a
    fixed spacing, or the camera moved back with the watchtower and the banner hidden while Rumble is open.
31. **Rank colours:** D steel, C sky, B green, A amber, S purple (kept), SS magenta, SSS crimson, Z electric cyan, ZZ
    white-blue plasma, ZZZ gold. **Recommend:** keep. If rejected: any colour can change alone.
32. **Steps with nothing to choose are skipped:** TARGET with one foe standing or a move on every foe, ALLY with one
    candidate, ITEM with no use left, CARD when no card fits (except the last standing animal's while a card can still
    be sold: the Titan's CARD step is then a sale only); the camera then never flicks to the auto-picked foe or ally.
    **Recommend:** keep. If rejected: every step always shows.
33. **The ITEM step's cursor starts on NO ITEM,** so a careless confirm never spends a once-a-level item; a slot used
    this level shows greyed. **Recommend:** keep. If rejected: the cursor starts on the first item.
34. **Selling** is on a CARD step only, one a turn, and UNSELL only on the step that sold; the last standing animal's
    CARD step is always there while a card can be sold, so dead cards can always be sold. **Recommend:** keep. If
    rejected: tell us where selling should be.
35. **On a phone** the step bar shows only on ATTACK and ITEM, and in CARD the fan may cover the animal's feet.
    **Recommend:** keep. If rejected: a smaller fan.
36. **Reduced motion** follows Roblox's own Reduce Motion setting (no HUD option). **Recommend:** keep. If rejected: a
    HUD option of our own.
37. **The ENEMY TEAM panel is removed "for now"** (your words): a foe's name, rank, health and next attack are on the
    target plaque. **Recommend:** keep it removed. If you want it back, it comes back from the git history.
38. **Opening Rumble to players** needs the server to time the presses itself (rule 4) and your reward answers; until
    then it stays admin only, pays and saves nothing, and the grades stay the client's. **Recommend:** a separate
    milestone after the feel gate. If rejected: server-timed presses become the next task.
39. **Text ink** is the HUD's own dark brown (`Style.C.ink`, #3A2412), not the concept's #3B2A1E: the same to the eye,
    and decision 0091 keeps colours to the HUD's palette. **Recommend:** keep. If rejected: the concept's colour joins
    `Style.C`.
40. **The meter hides what is above** (your ask): under S the tube reads D to S, S at the top; each climb past S, SS,
    SSS, Z, ZZ and ZZZ breaks through the cap, bigger each time, and replays after a fall; past S the tube stays full
    of the reached rank's colour while the next rank's colour charges up to the next break under a locked "?".
    **Recommend:** keep. If rejected: say what the tube should show past S (for example the next rank's letter instead
    of "?").
41. **For your information:** one of the field camp's banners stood in the middle of Rumble's home shot, in front of
    the team; it now stands 58 studs back, behind the camera (`Battlefield.luau`). The wave fights see the same field.
42. **Cards are finishers** (your "dont worry about that left to right rule as well, just make it as good as you
    can", read as the rule that animals act in team order): the moves still play in team order, then every card fires
    at the end of the chain, so a card is never wasted just because its animal goes first. **Recommend:** keep. If
    rejected: tell us which rule you meant, and cards go back to firing straight after their own animal's move.
    With finishers, the moves often clear the wave before the cards come up: such a card now stays in your hand with
    its stamina back (its presses still fill the meter). **Recommend:** keep. If rejected: the card is spent as before.
43. **Your predicted score and damage** (your 2026-12-07 menu) assume every press is Perfect: YOUR CHAIN's PREDICTED
    line and each row's score are the best the turn can do, in the next rank's colour. **Recommend:** keep, and say
    "if every press is Perfect" under it. If rejected: predict with Great presses (a likelier number, never reached
    exactly).
44. **Moves cost no stamina** (cards cost 2 / 4 / 6, Guard gives 1 back), as the rules have it. **Recommend:** keep. If
    rejected: give each move weight a stamina cost.
45. **Stamina is one pool for the team** (as the rules have it): YOUR TEAM shows the pool ("6 / 10") and on each animal
    what it spends ("−4" for its card, "+1" for Guard). **Recommend:** keep. If rejected: each animal gets its own
    stamina (a rules change for the next PR).
46. **The card fan warns when a card would be wasted** (the chain cannot reach its need by then). **Recommend:** keep.
    If rejected: no warning, the card just fizzles.
47. **The 22 new icons** (ForgeGUI, Claude's picks of three versions each; the contact sheets are on the board).
    **Recommend:** keep. If rejected: name the ones to redo.
48. **GUARD on the general menu toggles** Guard on the selected animal (no menu of its own; again clears it).
    **Recommend:** keep. If rejected: a GUARD tile in the attack menu beside the four moves.
49. **YOUR CHAIN stays on screen in the attack, item and card menus**, so you watch the chain, score and damage change
    as you pick. **Recommend:** keep. If rejected: only on the general menu.
50. **A score for each attack on the bar:** while planning, each attack's predicted score stacks on the tube above the
    fill in its animal's colour with its "+n"; in the turn, "Maul +6" floats off the tube as each attack lands.
    **Recommend:** keep. If rejected: say which of the two you meant.

## Evidence so far

Facts, from the HudRumble passes 259 and 260 (2026-12-06), in the build before pass 258 replaced HudRumble's old
hand of cards and menu (pass 258 has no evidence of its own yet: see "Not done"):

- Checks: `lune run tests/run` 928/928 passed, 0 failed, 0 load errors; `selene src tests` 0 errors, 0 warnings;
  `stylua --check` clean; `node tools/validate-tasks.mjs` 336 task files valid. CI has not run (no PR yet).
- Build stamp in Studio: corner label `build dev`, server log `[Build] dev (place 0, job ): local build, no CI stamp`
  (a local build of `build/stations-pit.rbxl` with every changed file of the branch synced in; not saved).
- Seen in Studio in real battles (team "mythics", the Legion of level 1), with test-only helpers in the Studio copies
  (a press that presses itself on the mark, a pause, a BLOCK! forced on the first dodge, foes at 1,000,000 health):
  - the press screen: the ring, Stop's fire bar, the arrow combo and the mash, each from the pressing animal's side
    shot with its teammates stepped out; CHAIN xN climbing; the next card's need ("★★ needs 6", "★★ READY");
    PERFECT! pops; S RUMBLE! as a 30-tap mash;
  - a wasted ★★★ (the Rhino's Caldera Crash, "the chain was 3 of 9") and a ★★ intro (the Lion's Solar Flare at
    CHAIN x10);
  - THEIR TURN: DODGE! with "1 of 5", the dodge queue, the attacked animal's plate saying "Under attack!" (a plate
    pass 258 removed), and a red BLOCK! ring;
  - the Lion's ★★ Solar Flare (a real turn) and the Flamingo's ★ Flame Quills pinned over their hidden animal from
    its side shot, the team hidden, the title under the meter; the Lion's ★★★ Sunfall still full screen with bars;
  - the gold ring under the lit team animal and the berry ring under the lit foe in the target step;
  - the animal card: shown over a visible foe; not over a foe hidden by the target step's fade; not where the meter
    covers a visible foe. `GetGuiObjectsAtPosition` returned no object under a hidden panel.
- The home view (F2), measured: every team `Hit` corner projected at 1920x1080 in the review step. The drafts (86, 10)
  put the Elephant's `Hit` bottom at 0.949 of the screen, under the GO coin's x, and the Legion's heads (0.159) above
  the meter's bottom (0.232). Tuned to `HOME_BACK` 112, `HOME_DROP` 5: lowest team point 0.742 (GO coin's top 0.789),
  highest Legion head 0.278 to 0.295, every animal inside x 0.06 to 0.94. The team stands about a quarter smaller
  than in the drafts.

Not done or not yet true:

- The official version (STATION-261 to 264) has not been run in Studio. The lead's checks: a whole flow by keys, pad
  and touch on desk and `UiSize` 890x400 (ATTACK -> TARGET -> ITEM -> ALLY -> CARD with sell and unsell -> next
  animal -> REVIEW -> Back to the first ATTACK and forward; a fallen animal in the middle; one foe standing; the Titan;
  no items left; a hand of dead cards sold on the last animal's CARD step; GO; ZZZ -> UNLEASH -> LATER); ten quick
  left/right swaps between two foes of a kind and straight into TARGET on a fresh wave; every `Hit` box pair and corner
  for HOME_BACK/HOME_DROP (mythics, a big Eternal team with a Sahara Tortoise in slot 1 by the summoning circle, whose
  right edge is modelled at x 0.90, past the meter's letters at 0.88, the level 10 boss wave); the character out of the
  home shot on a phone; a pinned film at its old size; the meter at every rank, a loss across a rank, a drop to 0,
  Reduce Motion on, and the shimmer's direction; one fresh-cache join for the art's fallbacks; HudRumble's loadstring
  locals probe.
- Pass 258's whole-flow playtest has not been run: the shipped menu (RumbleMenu, RumblePlan and RumbleCards drawn
  by HudRumble) has not been played through in Studio, and no build stamp of it is recorded (visual_spec G5 step 4).
- Balance is untested: decision 0161's run simulation is not in the repo, and this build changes the meter and the
  deck.
