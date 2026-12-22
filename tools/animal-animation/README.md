# Animal animation checkpoint

This branch preserves the animal studies separately from the published game. Nothing in these folders is mapped into the production Rojo project.

## Review

Open an editable file under [blender](../../assets/animal-animation/blender) in Blender 5.2. Select the control armature, open the Action Editor and choose a numbered take. The original model, native actions and textures are packed. The [reference folder](../../assets/animal-animation/reference) has the production plan, the Solar Crown design and two motion reels.

| Study | Files | Focus |
| --- | --- | --- |
| Sun Lion | SunLion_Step5 | Solar Crown, mane continuity and claw contact |
| Hurricane Cheetah | Hurricane_Cheetah_StormEye | Storm Eye, spine extension and foot placement |
| Jackal | Jackal | Independent ears, digging and changes of weight |
| Elephant | Elephant | Trunk chain, folding legs, bathing and three power attacks |

## Studio playback

Use a private copy of Jungle Rumble with the corresponding Animation Hub scripts. Insert one model from [studio](../../assets/animal-animation/studio) into ServerScriptService in Edit. Check for an existing host with the same name first. Use Studio Play as an admin, select the matching animal in Animation Hub and choose **Compare Rigify**. Remove the preview host to undo the import. The viewers use the game's portrait meshes, shared modules and asset permissions.

The editable Luau in `viewers` matches each package. The Elephant package includes a correction to the Titan Orb release point measured from the trunk tip. It needs a new playback check. Two small right elbow faces showed local folding during deep poses. Neither test result establishes mobile performance.

## What this protects

- `studio-snapshot` contains selected scripts from the animation place that differ from integration commit `77b4392`. Compare these against the corresponding source modules before merging. Some files also contain older game code. This is a reference copy, not a full place export.
- `work` preserves motion curves, bind data, weighting and selected Blender authoring and QA scripts. The editable Blender files and Studio packages are the restoration points. The historical scripts can reference intermediate files that are omitted here.
- `work/atlas` contains unfinished roster tools. The presence of a curve or an asset name does not imply that its rig or motion has been approved. The roster includes inactive source models.

From the repository root, run `python tools/animal-animation/verify.py` to check the binary manifest, parse the Python sources, and validate all four model packages and their embedded Luau.
