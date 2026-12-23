import bpy as b,os,sys
from pathlib import Path
b.ops.wm.read_factory_settings(use_empty=True)
b.ops.import_scene.fbx(filepath=str(Path('../new-chat-4/integration/assets/stations/boss_hydra_forge.fbx').resolve()),use_anim=False,use_image_search=False)
for o in b.context.scene.objects:
 print(o.name,o.type,o.dimensions[:])
 if o.type=="MESH":print(len(o.data.vertices),len(o.data.loop_triangles),[g.name for g in o.vertex_groups])
 if o.type=="ARMATURE":
  for t in o.data.bones:print(t.name,t.parent and t.parent.name, *[round(x,3) for x in t.head_local])
for name in ["Jackal","SunLion_Step5","Elephant_Refined","Hurricane_Cheetah_StormEye"]:
 b.ops.wm.open_mainfile(filepath=str(Path('outputs/'+name+'.blend').resolve()),use_scripts=False)
 sc=b.context.scene
 print(name,[(o.name,o.type, o.hide_render) for o in sc.objects if o.type=="ARMATURE" or (o.type=="MESH" and len(o.data.vertices)>3000)][:12])
 print("keys",[(a.name,a.get("MotionKey")) for a in list(b.data.actions)[:2]],len(b.data.actions))
