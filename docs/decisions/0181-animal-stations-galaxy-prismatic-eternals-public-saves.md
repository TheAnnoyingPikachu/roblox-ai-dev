# 0181: Animal Stations: Galaxy and Prismatic looks, eternals with no coat, and where the public saves live

Date: 2026-12-13. Status: accepted (SHANNON asked, 2026-12-13). Task: STATION-319. Data change (rule 8).

## Galaxy and Prismatic coats

SHANNON: "make a coat for the galaxy and primsatic, make the coats as cool as you can". Until now Galaxy was a tint
and Prismatic wore the rainbow texture.

- Each has a texture of its own for every animal, painted by `tools/blender/stations/coats.py` from the same baked
  texel positions as the rainbow coat: Galaxy is deep space with nebulae, a star band, pointed stars and the
  animal's markings lit like constellations; Prismatic is cut crystal, jewel-coloured triangular facets.
- The textures are JPEG (`assets/stations/<asset>_galaxy.jpg`, `_prismatic.jpg`): as PNG they are six times larger.
- Each also moves (`stations-client/CoatFx`, on any creature the server marks `CoatShow`): a ringed planet and three
  comets about a Galaxy animal; six turning crystals and a colour-turning outline on a Prismatic one.
- Which coats are textures is `StationConfig.PAINTED_COATS`; a picture takes the coat's id.

## Eternals

SHANNON: "remove random coats from eternals and hide them from the egg store".

- A bought Eternal and the beta reward are granted with no coat (they rolled one like a hatch before). Coats already
  on an animal stay. Four of one Eternal can still be fused into a chosen coat.
- The egg store has no shelf for them at all. No egg hatches one, so the only way there was the Robux shelf, which
  showed a card once a product id was set. It is removed; selling them later needs a shelf again.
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
