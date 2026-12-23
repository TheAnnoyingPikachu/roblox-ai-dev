# Animal animation studies

These previews are separate from the published game. None of the review folders are mapped into the production Rojo project. No combat logic has changed.

## Open the new roster

1. Use a private Studio copy of Jungle Rumble that has the admin Animation Hub and access to the portrait assets. If ServerScriptService already contains AtlasRigReview, use the existing host. Otherwise, insert [Animal_Studies.rbxmx](../../assets/animal-animation/studio/Animal_Studies.rbxmx) under ServerScriptService.
2. Start Studio Play as an admin, open Animation Hub, choose Rhino and select **Compare rigs**. Select the animal name at the top to switch between all 39 studies. The change keeps the selected action.
3. Use the movement, living and combat tabs. Select a take to play, drag the timeline to stop at a frame, or use Sequence. The mode button cycles through the new rig, original and paired views. Six older seven-bone portraits use a still reference in the original view.
4. Remove only the AtlasRigReview host to uninstall this review. Both the host and client are restricted to Studio and the admin role. Each rig loads on demand.

The current egg tables contain 37 animals. Four have earlier individual studies. The combined viewer adds 33 egg animals and six other portraits. A further 12 source models have no matching portrait in this place. Their editable animation data and pose boards are included for Blender.

## Restore the Blender files

Each [action bank](work/atlas) contains all 50 actions, eyelid curves, skin weights, bind geometry, joint hierarchy and a diagnostic report. Species have tailored movement, daily behaviour and combat curves, with additional adjustments per variant. They share control code and some timing. The 51 new armatures use custom controls. The four earlier studies use the separate files below.

From the repository root, run `python tools/animal-animation/verify.py` for package and data integrity. To recreate native Blender files from the saved samples, check out the matching FBX and PNG source pairs under `assets/stations`. In PowerShell, from the repository root, run

```powershell
Set-Location tools/animal-animation
& 'C:\Program Files\Blender Foundation\Blender 5.2\blender.exe' -b --factory-startup --disable-autoexec --python-exit-code 12 -P work/atlas/restore.py -- rhino flamingo_phoenix jackal_ocean
```

Remove the final `--` and the animal IDs to rebuild all 51. This writes files to `tools/animal-animation/outputs/Atlas`. Open a .blend and choose an action on its control armature. [View pose boards](../../assets/animal-animation/reference/atlas) for three poses from each file and the proposed visual effect. To regenerate the searchable offline gallery after rebuilding all models, run `python work/atlas/gallery.py` from the same directory.

The action samples are stored once as compressed NumPy arrays to avoid committing another 670 MB of generated .blend files. Rebuilding uses the saved poses directly. Rerunning the solver via `go.py` will overwrite those samples. Use a separate checkout for experiments. Rebuilding the Studio package from source also requires NumPy and Zstandard. Run surface.py in Blender before pack.py to include the full original Rhino and Dino Elephant meshes. Then run backup.py to assemble the package from the 39 packed banks.

## What was checked

All 51 new Blender files were reopened and sampled at three frames per action. Automated checks covered 274,834 source frames, including foot contact, segment lengths, joint gaps, loops and triangle orientation. Studio tests selected and scrubbed all 1,950 combined viewer clips. These tests do not establish mobile performance or replace watching each action end to end.

[Review notes](REVIEW.md) list the remaining local skin folds to check by eye. Eyelids are Blender shape keys. Twenty-four source models have insufficient jaw separation for independent deformation. The Studio comparison uses joint motion and effects without the Blender eyelid shapes. The slope control rotates the demonstration platform and the terrain strip checks foot speed. Live terrain adaptation and battle integration remain separate work.

## Earlier individual files

Use the editable [Blender studies](../../assets/animal-animation/blender) and [individual Studio packages](../../assets/animal-animation/studio) for Sun Lion, Hurricane Cheetah, Jackal and Elephant. Import at most one version of each into ServerScriptService and choose **Compare Rigify** on the matching animal. Use Elephant_Refined for the latest foreleg weighting and Titan Orb release. Its original version is retained.

The [reference folder](../../assets/animal-animation/reference) also contains the production plan, Solar Crown design and two motion reels. The original studio-snapshot folder preserves selected scripts from the animation place at the first checkpoint. Review them against the integration branch before merging. It is a partial reference copy.
## 23 December review snapshot

The latest standalone Earth Rhino is in assets/animal-animation/blender/Earth_Rhino_Rigify.blend and assets/animal-animation/studio/Earth_Rhino_Rigify.rbxlx. Open the latter separately. The Atelier and Stage5 folders retain the two editable passes, including alternate versions. Rigify_Review.rbxmx is the additional review package. Work scripts are archived for reference and may require the original generation workspace.

The dec23 folder records Studio edits since the earlier snapshot. BarnLife belongs to ServerScriptService.Stations. The other nine files belong to StarterPlayer.StarterPlayerScripts.StationsClient. Creatures is a LocalScript and Clips is the parent of the baked modules. Keep these out of the production mappings until the source differences, admin access, habitat capacity, and pose transitions have been reviewed.

The collections folder under assets/animal-animation preserves the separate model collections, art and prototype files. Atlas contains the earlier editable animation set. Additional Atlas files under outputs cover Dino and Sea. Matching names in distinct folders may represent different rig or mesh revisions. Prototypes, including Wheel VI, are review material only. Do not import these over an active game or use them to change combat rules.
