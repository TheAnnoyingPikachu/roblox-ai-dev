# Rumble Turns in the play-by-play look: the checkpoint

SHANNON, 2026-12-06, after the ForgeGUI play-by-play concepts of the battle menu: "ok caan you implement all of that
stuff into the game, but redo the score meter". Built as one PR: tasks STATION-256 to STATION-260, decision 0163
(the meter, move cards, the look) and an amendment to decision 0162 (the ★ and ★★ films pinned). Every number is a
greybox draft. Each question has a recommendation and what happens if it is rejected; nothing below is public or
irreversible.

## Questions for SHANNON (with recommendations)

1. **Ladder:** D C B A, then S, SSS, Z and ZZZ as you named them. There is no SS or ZZ, though the concept bar shows
   ZZ. **Recommend:** keep. If you want them, SS would sit at 125 and ZZ at 250, which adds two shatters.
2. **Numbers:** S at 100, SSS 150, Z 200, ZZZ 300. RUMBLE! is x1, x1.6, x2.2, then x3 plus the Titan's ★★★.
   **Recommend:** play it and tune at the feel gate.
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
12. **Pokemon flow:** who → MOVES / ITEMS / YOUR CARDS / GUARD → pick. A card can go on first through YOUR CARDS, and
    after the move you are asked only if a card fits. **Recommend:** keep.
13. **Back goes one step back,** and Back on the review reopens the last animal. This answers STATION-255's open
    question. **Recommend:** yes.
14. **Selling** is through YOUR CARDS → SELL A CARD, so keys and pad can reach it. **Recommend:** yes.
15. **Cream panels in Rumble** instead of 0114's dark glass. Wave fights stay glass. **Recommend:** yes, for Rumble
    Turns only.
16. **The camera cuts to each animal's side shot while it presses** (the CHAIN x7 concept). **Recommend:** yes.
17. **★/★★ films play over the hidden animal from a side shot, with no blur.** The films' close-ups read as a window
    around it. **Recommend:** try it. The alternative is keeping the blur, or pinning only the wide shots.
18. **BLOCK! is a red ring with a shield, on the old 1.1 s timing. Defence's Stop wears the HOLD bar but is still one
    press.** **Recommend:** keep; a real Hold comes with new press kinds.
19. **Please try a real gamepad and a phone.** Studio stood in with `UiInput`/`UiSize`. The pad buttons now show on
    touch only.
20. **For your information:** a pre-existing softlock is fixed. If the hand held every card, the won panel could not
    go on.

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

- On a phone (`UiSize` 890x400) the team clears the GO coin and CHANGE PLAN, but the Legion's heads stand behind the
  compact meter (its bottom is 0.39 of the screen, the heads at about 0.29; a 58 px top bar assumed). Clearing it
  with these two numbers takes `HOME_BACK` about 154 and `HOME_DROP` -4, which shrinks the animals by another third
  everywhere. Assumption: better solved by the phone layout (the meter's place) than by the camera.
- Pass 258's whole-flow playtest has not been run: the shipped menu (RumbleMenu, RumblePlan and RumbleCards drawn
  by HudRumble) has not been played through in Studio, and no build stamp of it is recorded (visual_spec G5 step 4).
- Balance is untested: decision 0161's run simulation is not in the repo, and this build changes the meter and the
  deck.
