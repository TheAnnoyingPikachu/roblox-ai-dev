# The rig pipeline: a generated model to a rigged, animated animal

For an animal whose model is one generated mesh (ForgeGUI). It gets knees, a spine, a neck and a tail of several
bones, clips keyed with its feet held on the ground, and a board to pick from. Decision 0133.

```
run_creature.sh <dir> "<title>" [clip set]     # <dir>/raw.glb -> <dir>/rig/rig_full.blend and <dir>/board/index.html
blender -b <dir>/rig/rig_full.blend -P export_game.py -- <repo> <asset> <length in studs> <clip set> \
    idle=<clip> walk=<clip> attack=<clip> magic=<clip> hit=<clip> die=<clip> win=<clip>
```

`batch.sh <root>` runs every folder under `<root>` that has a model and no board yet, one after another (renders
one at a time: several at once hang the GPU). `look.py` renders a rigged model at rest from behind and in front,
drawn fronts only as Roblox draws it: look at a new model's legs there before anything else.

## Families

| Family | Measured by | What it has more |
|---|---|---|
| rhino, lion, cheetah, jackal | `autoland.py` | nothing: the four-legged rig as it is |
| elephant | `autoland.py` (clip set `elephant`) | four trunk bones (`"trunk": [curl up, sway]`) and an `ear_l` and `ear_r` (posed by name), all on springs |
| tortoise | `autoland.py` (clip set `tortoise`) | leg joints at the shell's underside so the shell never bends; a head that slides (`"pull": [d]`) |
| giraffe | `autoland.py` (clip set `giraffe`) | a neck that stands up: followed from the shoulders into `neck1` to `neck3` (`"neck": [pitch, turn, swing]`); its head is what is above the neck (`head_from_z`, `head_back_y`), and the neck's own line (`neck`) keeps it out of the saddle rule, so a tree or crystals on its back stay with its back |
| hydra | by hand (`species/hydra.json`: three necks did not suit `autoland.py`) | three necks and heads: the middle one is the spine's, the side ones `extras` on the chest (`lneck1..3`, `lhead`, `rneck1..3`, `rhead`; its own left is +X); `heads` makes each head rigid on its own bone; posed as `lneck`/`lhead`, `rneck`/`rhead` (a side not posed follows the middle one) |
| meerkat | `autoland_up.py` | stood up: its "hind legs" are its legs, planted; its "front legs" are its arms, which ride with the body and are posed by where the hands go; they are held up by its sides, paws at its belly, in every pose, whatever pose the model was made in (`rigpose.py`, `TUCK`), and a model made with its arms already tucked and its tail curled up behind is measured that way |

`"drop": [1]` sets any of them down on the ground (a meerkat on its haunches). A topple's `root` pivot is measured
from the root bone: `[roll, pivot x, pivot height above the floor, up, yaw]`.

Roblox shrinks a mesh more than 2048 units long on import (20.48 studs) but leaves its bones where the file put
them. `export_game.py` therefore sends a bigger model in at 20 studs; the game scales every model to its manifest
size, skin and bones together.

The model must face -Y (its head at -Y), stand in a neutral stance with its legs straight, and be one textured mesh. A model made mid-stride still works: when a pair's feet are more than 0.03 apart along its body, `autoland.py` measures each leg of that pair by itself (`legs.fl`, `fr`, `hl`, `hr`), `quadrig.py` keeps a leg that reaches ahead of the head line out of the head's weights, and `rigpose.py` stands each pair level in every pose.

| Step | Script | What it does |
|---|---|---|
| 1 | `autoland.py` | Measures the landmarks (`species.json`): the feet, the belly and rump, each leg's joints, the spine, neck and tail. Each knee gets a slight bend the way it folds: a dead-straight leg gives the rig no direction to bend it in. Skipped when a `species.json` is already there. |
| 2 | `split_remesh.py` | A voxel remesh of the body: clean, even quads. Only a proxy to work the weights out on. |
| 3 | `quadrig.py` | The skeleton from the landmarks, bone-heat weights on the proxy, rule fixes (no leg weight above the legs, a rigid head), smoothed weights, IK legs with each pole angle tried and picked. |
| 4 | `transfer_rig.py` | Keeps the model as generated (welded, faces turned out) and copies the proxy's weights to it. A remeshed and re-baked body comes out patchy where pieces overlap, so it is never shown. |
| 5 | `clips.py` | Bakes every clip of the set (`clipsets/<set>.py`) at 60 frames a second, with follow-through on the tail, measures its stretch and renders it. |
| 6 | `rom.py`, `bones.py` | Each joint at its limit, and the skeleton drawn over the model. |
| 7 | `build_board.py` | `board/index.html`: every clip as a loop with its stretch, the joint tests, the bones. |
| 8 | `export_game.py` | The model with every bone as `build/blender/stations/<asset>.fbx`, its manifest entry, and the picked clips baked into `src/stations-client/Clips/<asset>.luau`. Then `into_game.sh <repo> <asset>` (textures, coats, rig data, asset module) and the upload as for any model. |

## Clips

`rigpose.py` is the posing language: a pose is `{body, spine, neck, head, tail, fl, fr, hl, hr, carry, root}` in
world axes and model units, a clip a function of time. `keyed([(time, pose, ease), ...])` makes a one-shot from keys:
`out` settles into a wind-up, `in` lands a blow at full speed, `over` goes past and comes back. A planted foot that
moves between two keys is lifted in an arc; hips that would pull a planted foot off the ground sink instead.

A clip set is `CLIPS = {key: (name, kind, description, seconds, function, loops)}`. Lengths are the game's: an idle
loops in 4.8 s, an attack is 0.95 s with its blow at 0.44, a power attack 1.6 s with its blow at 0.92, a hit 0.4 s,
a fall 1.2 s. `clipsets/quad.py` is the fallback for any four-legged animal; a species has its own
(`clipsets/rhino.py`, `lion.py`, `cheetah.py`, `jackal.py`, `elephant.py`, `meerkat.py`, `tortoise.py`, `giraffe.py`), and a variant's own power attack sits beside its species'
(`power_prism`). Distances are in model units, so a set fits its family's build; `"drop": [1]` lays the belly on the
ground whatever the build. Every set has a walk at the game's pace: `Creatures.speed` is about 0.4 of a body length
a second, which is a walk, not a trot.

Stretch is the share of the surface whose faces have an edge a quarter longer than at rest. Look at the renders as
well as the number: a tear can move without the number changing.

## Warping

For a face or trunk that bends out of shape in a clip. Optional keys in `species.json`, then run `quadrig.py` and
`transfer_rig.py` again:

| Key | What it does |
|---|---|
| `face_hold: [from_y, to_y]` | the face stays solid, with a soft blend from `from_y` (none) to `to_y` (all head) |
| `ruff: [y, z]` | a chest mane ahead of `y` and above `z` is not pulled by the forelegs |
| `rigid_body`, `stiff` | the trunk rides the hips whole, and the neck turns `stiff` times as much |
| `paw: height` | the paw (below the ankle, blended over `height`) rides the foot bone and stays flat on the floor; skinned to the forearm it tips into the floor |
| `sink` | the most the hips sink to keep a foot planted, for a swipe that drags the belly to the floor |
| `soft: degrees` | smooth shading below that angle, for a dense mesh that looks crumpled |

`blender -b <creature>/rig/rig_full.blend -P warp.py -- <this folder> <species.json> <clip set> <clip,clip>` measures
it: for face, mane and trunk, how far each leaves its rest shape.

## A variant of a rigged animal

A new animal (a dinosaur rhino, say) from one already rigged, on the same skeleton, so it keeps that animal's clips.
No generator and no credits: Blender only, about a minute a build.

```
blender -b <base>/rig/rig_full.blend -P variant.py -- <recipe> <dir>     # <dir>/rig/rig_full.blend, texture.png
blender -b <dir>/rig/rig_full.blend -P preview.py -- <dir> <clip set> idle=<clip> attack=<clip> ...
uv run --with pillow python loops.py <dir>                               # <dir>/loops/*.webp
blender -b <dir>/rig/rig_full.blend -P export_game.py -- ...             # as for any animal, once it is picked
./into_game.sh <repo> <asset>                                            # then its textures, coats and rig data
```

Before showing one, read what `preview.py` prints: want **0 floating** pieces at rest and each clip's **loose** under
0.03 (`pieces.py` has the measure and its self-check). `loops.py` also writes `<dir>/sheet.jpg`, every clip on one page.

A recipe (`variants/<name>.py`, `rhino_ankylo` to copy) says how the hide is painted, what is built on it (spikes,
plates, lumps, a tail; each rides the skin under it or a named bone) and where a longer tail's joints go. Its clip
set (`clipsets/<name>.py`) starts from the base animal's and adds what shows off the new parts.

`variant.py` first closes the skin (`close_skin.py`): generated models are full of small holes, so the shape is
filled as voxels and skinned again, faceted, and weighted like the skin it replaces. Small painted detail is lost on
the way (eyes, nails): a recipe builds those as pieces. Look at the renders for pieces that float or leave the body
in a clip, and give armour on the trunk a trunk bone, or it swings with whichever leg is nearest.

To close the holes of an animal already in the game without changing how it looks, `backing.py` puts a closed skin just
inside it: its texture, coats and clips stay good, and only its FBX is exported and uploaded again.

```
blender -b <creature>/rig/rig_full.blend -P backing.py -- <dir>          # <dir>/rig/rig_full.blend
```

## Wiring a new variant into the game

Every file the Ankylo Rhino touched, so none is found by a failing test (all under `src/shared/` unless said):

| File | What to add |
|---|---|
| `StationConfig.luau` | the variant (name, rarity, job, value) and its weight in the egg that holds it |
| `StationRules.luau` | the asset it is drawn with |
| `RumbleRules.luau` | its battle trait (two versions of one animal may not share one) |
| `PowerFlipbooks.luau` | its three power attacks, and a `STAGES` entry for a new one |
| `src/stations-client/Spells/init.luau`, `Spells/<Species>.luau` | where its effect starts, and the effect |
| `StationProgress.luau` | `VERSION` up by one (new content in the save) |
| `tests/StationProgress.spec.luau`, `tests/PowerFlipbooks.spec.luau` | the `VERSION` and `CONTENT` record; the staged-attack count |
| `docs/assets/register.md`, `docs/decisions/`, `studio/tasks/` | a row for each file uploaded, the numbers chosen, the task |

`into_game.sh` writes `AnimalRig.luau`, `StationAssets.luau` and the coats. The upload run writes `uploaded.json`
(take its entries by name). Then `lune run tests/run`.
