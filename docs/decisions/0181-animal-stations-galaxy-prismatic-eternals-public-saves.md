# 0181: Animal Stations: coat looks, eternals with no coat, and where the public saves live

Date: 2026-12-13. Status: accepted (SHANNON asked, 2026-12-13). Task: STATION-319. Data change (rule 8).

## Coat looks

SHANNON: "make a coat for the galaxy and primsatic, make the coats as cool as you can", and on seeing them: "these
are awesome can you do a new and improved version for each coat?". Until now Rainbow was a texture, Prismatic wore
it too, and the other eight were a tint and particles.

- All ten coats have a texture of their own for every animal, painted by `tools/blender/stations/coats.py` from
  baked texel positions (it replaces `rainbow.py`): liquid rainbow swirls, ember lava cracks, frost ice and snow,
  storm lightning, obsidian black glass with violet fractures, verdant leaves and flowers, gilded filigree and gems,
  spectral ghost light, galaxy deep space, prismatic cut crystal.
- The textures are JPEG (`assets/stations/<asset>_<coat>.jpg`): as PNG they are six times larger.
- Each coat also moves (`stations-client/CoatFx`, on any creature the server marks `CoatShow`): a rainbow arch and
  comets, fireballs, ice shards, a stormcloud that strikes, black glass blades, leaves and fireflies, a halo and
  coins, wisps, a ringed planet, turning crystals. A spectral animal is also a little see-through.
- At most 16 shows run at once on a client, none past 150 studs.

## Eternals

SHANNON: "remove random coats from eternals and hide them from the egg store".

- A bought Eternal and the beta reward are granted with no coat (they rolled one like a hatch before). Coats already
  on an animal stay. Four of one Eternal can still be fused into a chosen coat.
- The egg store has no shelf for them at all. No egg hatches one, so the only way there was the Robux shelf, which
  showed a card once a product id was set. It is removed; selling them later needs a shelf again.
- The Beta Shop goes with the shelf (decision 0155's second way to the Sahara Guardian). The month's gifts are now
  the only way to it: all nine milestones, the last on the 28th day played in one calendar month.
- So nothing sold for Robux has a random part, and the `PaidRandomOk` attribute is gone.

## Public saves

- The public game is the place that has been the test place (universe 10778849796; decision 0121, item 44 B, and
  SHANNON on the workboard, 2026-12-08). Public players start fresh (workboard, 2026-12-08).
- `StationConfig.PRODUCTION_UNIVERSE` is that universe, passed to `Saves.suffix` for every store: the public game's
  stores are `StationsProfile2`, `StationsTrades2`, `StationsBestWave2`, `StationsTower2_<week>` and
  `StationsReady2`, with no suffix. None of them holds anything yet.
- Test progress stays in the `_staging` stores, unread. Nothing is deleted or copied. Studio still uses `_studio`.
- Setting it now, before any public save exists, means no later switch of names can wipe one.
- To undo before a public player saves: remove the constant and publish. After that, removing it hides their saves.
- Publish: the `stations-staging` target writes to this place today. It does not restart servers, so restart them
  from the Creator Hub afterwards. `stations-production` still needs its GitHub setup (decision 0169).
