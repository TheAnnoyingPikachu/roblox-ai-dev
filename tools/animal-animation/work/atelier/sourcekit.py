from pathlib import Path
import zipfile,json
D=Path('work/atelier');A=Path('work/atlas')
K=json.load(open(D/'list.json'))+['hydra']
old=['lion_sun','cheetah_hurricane','jackal','elephant']
out=Path('outputs/Creature_Sources.zip')
readme="""JUNGLE RUMBLE  /  CREATURE WORKSHOP  /  STAGE 04
These development sources accompany the editable Blender files. You can
review the HTML picker and .blend studies directly without building anything.

Contents
  assets/stations   Original FBX and textures for the 40 new studies
  work/atelier      Anatomy, skin, limb solvers, custom motion and review tools
  work/atlas        Shared timing, motion curves, actions and measurement code
  work/atelier/bridge   Source for the local Studio review
  work/atelier/stills and motion   Renders for all 44 gallery entries
  checks            Per-model verification of reopened Blender files

The four older rigs are preserved in the Blender bundles. This source kit
includes their gallery renders. The new rig generator targets the other 40.
The six source assets without an original root joint use a scaled family
skeleton for the hidden reference. The visible study has its own fit.

Editing the effect ideas
  Each line in work/atelier/directions.txt holds the creature key and title,
  followed by three pairs of effect descriptions and drawing instructions.
  Each drawing instruction starts with an effect style and hex colour.
  Modify the template in review.html and the drawing code in fx.js.
  Use python -B work/atelier/gallery.py to regenerate the picker.
  Use node work/atelier/test.js for the offline control and drawing tests.

Rebuilding a model
Use a fresh working directory. Extract the complete archive, then run from
its root. Python with NumPy and Blender 5.2 with Rigify are required.
Pre-extracted mesh and skeleton data are included. Keep them paired with
the same original FBX and texture. Example commands for Crystal Rhino follow.

  python -B work/atelier/prep.py rhino_crystal
  python -B work/atelier/inspect_motion.py rhino_crystal
  blender -b --factory-startup --disable-autoexec -P work/atelier/bake.py -- rhino_crystal
  blender -b --factory-startup --disable-autoexec -P work/atelier/render.py -- rhino_crystal
  blender -b --factory-startup --disable-autoexec -P work/atelier/motion.py -- rhino_crystal
  python -B work/atelier/gallery.py

Bake writes a new Blender file under outputs/Atelier. Work in a clean copy
to avoid overwriting edited takes. Review the log for FAILED or a traceback.
The full rebuild uses keys from work/atelier/list.json and the extra key hydra.
Never regenerate an armature over a working animation rig.

Studio review
The model file is delivered separately. For a temporary test, insert it in
ServerScriptService in a private copy of this project, run Studio Play as a
game admin, then open the Animation Hub and select Rhino. Use Rigify review
and the creature selector. Remove the review host to undo the installation.
The viewer relies on this project's portrait templates, CreatureStudio,
AnimationHub, and mesh permissions. Reference models without a supported
legacy rig stay in their original pose. Effects are gallery mockups only.
The offline tests verify compilation and the motion payload. Live client
playback has not been verified. The viewer contains no combat changes.

Rebuilding the Studio file requires the motion solve for all 40 entries.
Run python -B work/atelier/bridge/build.py in a fresh output folder.
The script needs Blender, NumPy and a local Zstandard shared library.
Set ZSTD_DLL if the shared library cannot be found.
"""
reports={}
for f in ('models0','models1','lastpair'):
 for line in (D/(f+'.log')).read_text(encoding='utf8',errors='ignore').splitlines():
  if 'BLEND_QA {' in line:
   j=json.loads(line.split('BLEND_QA ')[1]);reports[j['animal']]=j
assert sorted(K)==sorted(reports.keys())
with zipfile.ZipFile(out,'x',compression=zipfile.ZIP_DEFLATED,compresslevel=4) as z:
 z.writestr('README.txt',readme)
 z.writestr('outputs/Atelier/','')
 for k in K:
  for ext in ('.png','.fbx'):
   filename=('boss_' if k=='hydra' else 'creature_')+k+'_forge'+ext
   z.write(Path('../new-chat-4/integration/assets/stations')/filename,'assets/stations/'+filename)
  for n in ['orig.npz','orig.json','par.json','scan.json','rig.json']:z.write(D/k/n)
  z.writestr('checks/'+k+'.json',json.dumps(reports[k],indent=2))
 for k in K+old:
  for folder in ['motion','stills']:
   for ext in ['.webp','.json']:z.write(D/folder/(k+ext))
 for file in ['gait.py','check.py','books.py','daily.py','combat.py','portraits.json','themes.json']:z.write(A/file)
 for f in [*D.glob('*.py'),*D.glob('bridge/*.py'),*D.glob('bridge/*.luau')]:
  if f.name in ['package.py','batch.py','probe.py','temp_check.py','sourcekit.py']:continue
  s=f.read_text('utf-8-sig').replace('../new-chat-4/integration/assets/stations','assets/stations').replace("WORKSPACE.parent/'new-chat-4/integration/assets/stations'","WORKSPACE/'assets/stations'").replace('work/atlas/blend.py','work/atelier/bake.py')
  if f.suffix=='.py':compile(s,f.name,'exec')
  z.writestr(f.as_posix(),s.encode('utf8'))
 for name in ('list.json','test.js','review.html','fx.js','directions.txt'):z.write(D/name)
with zipfile.ZipFile(out) as z:
 assert z.testzip() is None
 print(out,out.stat().st_size,len(z.namelist()))
