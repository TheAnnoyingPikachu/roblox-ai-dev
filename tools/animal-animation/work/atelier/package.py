from pathlib import Path
import json,zipfile
D=Path('work/atelier');O=Path('outputs')
archives={'lion_sun':'SunLion_Step5','cheetah_hurricane':'Hurricane_Cheetah_StormEye','jackal':'Jackal','elephant':'Elephant_Refined'}
groups={"Felines_Rigify.zip":["lion_sun","cheetah_hurricane","lion","lion_moon","lion_sahara","lion_shadow","cheetah","cheetah_thunder","cheetah_lightning"],"Jackals_and_Hydra_Rigify.zip":["jackal","jackal_odin","jackal_zeus","jackal_sphinx","jackal_pharaoh","hydra"],"Elephants_Rigify.zip":["elephant","elephant_war","elephant_dino","elephant_frost","elephant_sahara"],"Rhinos_Rigify.zip":["rhino","rhino_lava","rhino_earth","rhino_sahara","rhino_crystal"],"Giraffes_Rigify.zip":["giraffe","giraffe_amber","giraffe_acacia","giraffe_diamond"],"Flamingos_and_Meerkats_Rigify.zip":["flamingo","flamingo_frost","flamingo_peacock","flamingo_phoenix","flamingo_thunderbird","meerkat","meerkat_star","meerkat_storm","meerkat_blackhole"],"Tortoises_Rigify.zip":["tortoise","tortoise_mesa","tortoise_island","tortoise_sahara","tortoise_gemshell","tortoise_woodland"]}
assert len({k for ks in groups.values() for k in ks})==44
for name,keys in groups.items():
 target=O/name
 if target.exists():raise FileExistsError(target)
 readme="""JUNGLE RUMBLE   /   04   /   MOTION STUDIES
Blender 5.2   •   24 frames per second

Extract the archive, open one .blend and press Space to preview. To choose a
different take, select the armature, switch the Dope Sheet to Action Editor
and pick a clip in the action dropdown. Match the scene end frame to the
selected action's manual frame range. The scene initially loops the idle.

New studies have an 02 Controls rig and a START HERE text block in Blender.
Enable overlays to pose the character. The text block explains how to use
IK controls, FK layers and secondary controls. Keep the saved controls and
actions together. Regenerating a rig could discard animation controls.

The original shapes and painted textures inform each new fit. Species share
base motion code. Each performance adds directed poses, accents and timing.
These are study copies. No new effect is baked in. Existing studies retain
their earlier art direction and controls. No live game files are replaced.

READING THE CHECKS
The reports folder covers only new studies. Each report checks the motion
source on every frame. A fold alert identifies a patch whose surface normal
may reverse during a bend. A change in orientation can also be intentional.
Inspect these takes first during step 5. A clean scan does not certify that
every silhouette is perfect. Regions fl/fr/bl/br mean front left/right and
back left/right. 'other' means outside those leg regions.

"""
 with zipfile.ZipFile(target,'x',allowZip64=True) as z:
  for k in keys:
   fn=O/(archives[k]+'.blend') if k in archives else O/'Atelier'/(k+'.blend')
   z.write(fn,fn.name)
   readme+=fn.name+'\n'
   if k in archives:
    readme+='  Earlier individual study, included for comparison.\n\n'
   else:
    path=D/k/'scan.json'
    scan=json.loads(path.read_text())
    z.write(path,'reports/'+k+'.json')
    readme+=f"  {scan['actions']} actions, {scan['joints']} motion joints, {scan['frames']:,} source frames checked.\n"
    if scan['warnings']:
     for reg,o in scan['fold']['areas'].items():
      if o['percent']>.50:readme+=f"  Review {o['clip']} / {reg} ({o['percent']:.3f}% of region).\n"
    else:readme+='  No threshold warnings.\n'
    readme+='\n'
  z.writestr('READ ME.txt',readme.encode())
 with zipfile.ZipFile(target) as z:assert z.testzip() is None
 print(name,len(keys),target.stat().st_size,flush=True)
