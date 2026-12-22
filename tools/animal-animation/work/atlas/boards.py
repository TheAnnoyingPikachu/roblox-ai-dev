"""Three poses from the editable actions, rendered in one orthographic exposure.
Usage: blender -b -t 4 --factory-startup -P work/atlas/boards.py -- rhino giraffe
"""
import bpy as b
from mathutils import Vector, Matrix
import numpy as np
import sys,time,math,json
from pathlib import Path

ROOT=Path('outputs/Atlas').resolve()
W,H=1360,664
FONT=Path('C:/Windows/Fonts')
palette={
 'lion':'FFBD59','giraffe':'F5BA6D','cheetah':'F9C649','elephant':'8FDEC9',
 'meerkat':'FFB088','tortoise':'BED97C','jackal':'F2AA74','rhino':'E8B27F','flamingo':'F2939C',
 'sahara':'FAC888','dino':'DFC781','ocean':'5ADBEE','frost':'94DFFF','war':'F29767',
 'lightning':'59ECFF','thunder':'FEE652','hurricane':'85D5FF','phoenix':'FF9643',
 'thunderbird':'B09FFC','peacock':'69E5C2','acacia':'B1E87D','amber':'FFAB57',
 'diamond':'A4F4FF','odin':'A4BDF3','zeus':'F1D575','pharaoh':'FFCC6A','sphinx':'EFC88F',
 'sun':'FFBD4C','moon':'B3CEFF','shadow':'C0A0FA','blackhole':'AA9FFB','star':'FCDD74',
 'storm':'8BFFA7','earth':'CBC67B','lava':'FF875C','crystal':'7CF5FF','gemshell':'A4DDFF',
 'island':'9BE599','mesa':'F8A876','woodland':'BDC96F',
}
# Portrait take, preferred moment, camera angle and brisk movement.
studies={
 'rhino':('Habit',.31,38,'Sprint','A forefoot scrapes before the charge.'),
 'flamingo':('Habit',.55,22,'Run','A wing fan balances each high step.'),
 'tortoise':('Habit',.35,32,'walk','The shell stays level as the feet take turns.'),
 'meerkat':('Habit',.29,16,'Run','Quick glances break a still sentry pose.'),
 'lion':('Habit',.28,22,'Run','The mane follows a slow lift of the chin.'),
 'giraffe':('Habit',.36,19,'Trot','A long reach ends with a careful bite.'),
 'jackal':('Alert',.27,18,'Trot','The ears turn first, then the muzzle.'),
 'cheetah':('Habit',.47,34,'Sprint','A low stalk gives way to a long stride.'),
 'elephant':('Shake',.38,25,'walk','A measured stride carries a swinging trunk.'),
}
names={'meerkat_blackhole':'Black Hole Meerkat','meerkat_storm':'Alien Meerkat','meerkat_star':'Comet Meerkat',
       'meerkat_dino':'Frill Meerkat','jackal_dino':'Raptor Jackal','jackal_ocean':'Shark Jackal',
       'tortoise_dino':'Stego Tortoise','tortoise_sahara':'Sunfire War-Tortoise','cheetah_dino':'Carno Cheetah',
       'rhino_sahara':'Molten Sun Rhino','rhino_dino':'Ankylo Rhino','rhino_ocean':'Anglerfish Rhino',
       'flamingo_peacock':'King Flamingo','flamingo_frost':'Frost Phoenix Flamingo','flamingo_dino':'Ptero Flamingo',
       'lion_sahara':'Sahara Guardian','lion_ocean':'Lionfish Lion','giraffe_dino':'Diplo Giraffe',
       'elephant_frost':'Frost Mammoth','elephant_dino':'Dino-Elephant','elephant_ocean':'Orca Elephant','elephant_sahara':'Sahara Mammoth'}
themes=json.loads((Path(__file__).parent/'themes.json').read_text(encoding='utf-8-sig'))
def pretty(k):
 return names.get(k,' '.join(s.title() for s in k.split('_')[::-1]))
def rgb(hexcode):
 c=np.array([int(hexcode[n:n+2],16) for n in (0,2,4)])/255
 return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
def paper(sc,k):
 start=time.perf_counter()
 p=k.split('_');animal=p[0]
 accent=rgb(palette[p[-1]])
 deep=rgb('101D24')
 edge=rgb('2D424A')
 ivory=rgb('FEF6E6')
 soft=rgb('B5CBD2')
 rig=next(o for o in sc.objects if o.name.startswith('02 ') and o.type=='ARMATURE')
 mesh=next(o for o in sc.objects if o.type=='MESH' and 'Original mesh' in o.name)
 actions={ac['MotionKey']:ac for ac in b.data.actions if ac.get('MotionKey')}
 sc.render.engine='BLENDER_WORKBENCH'
 sc.render.resolution_x=W;sc.render.resolution_y=H;sc.render.resolution_percentage=100
 sc.render.film_transparent=False
 sc.render.image_settings.file_format='PNG';sc.render.image_settings.color_mode='RGB'
 sc.render.image_settings.compression=28
 sc.view_settings.view_transform='Standard';sc.view_settings.exposure=.12
 ss=sc.display.shading;ss.light='STUDIO';ss.studio_light='paint.sl';ss.color_type='TEXTURE'
 ss.show_specular_highlight=False;ss.show_shadows=False;ss.show_cavity=False
 sc.display.render_aa='8'
 cam=b.data.objects.new('View',b.data.cameras.new('View'))
 sc.collection.objects.link(cam);sc.camera=cam;cam.location=(W/2,-H/2,10000)
 cam.data.type='ORTHO';cam.data.ortho_scale=W;cam.data.clip_start=1;cam.data.clip_end=19000
 mats={};fonts={}
 def place(geom,col):
  key=tuple(col)
  if key not in mats:
   ma=b.data.materials.new('Pigment');ma.diffuse_color=(*col,1.);mats[key]=ma
  geom.materials.append(mats[key])
  o=b.data.objects.new('Print',geom);sc.collection.objects.link(o);return o
 def polygon(points,col):
  m=b.data.meshes.new('Paper')
  m.from_pydata(points,[],[list(range(len(points)))])
  return place(m,col)
 def rect(x,y,w,h,z,c):
  polygon([(x,-y,z),(x,-y-h,z),(x+w,-y-h,z),(x+w,-y,z)],c)
 def txt(s,x,y,height,col,font='segoeuib',r=False,space=1.,limit=None):
  # Pixel height is the cap height.
  if font not in fonts:fonts[font]=b.data.fonts.load(str(FONT/(font+'.ttf')))
  curve=b.data.curves.new('Lettering','FONT');curve.font=fonts[font]
  curve.body=s;curve.size=height*1.44;curve.space_character=space
  curve.align_x='RIGHT' if r else 'LEFT';curve.resolution_u=5
  o=place(curve,col);o.location=(x,-y,6200)
  if limit:
   b.context.view_layer.update()
   if o.dimensions.x>limit:o.scale*=limit/o.dimensions.x
  return o
 def oval(cx,y,w,rh,z,color):
  pts=[(cx+w*math.cos(a),-y+rh*math.sin(a),z) for a in np.linspace(0,math.tau,52,endpoint=False)]
  polygon(pts,color)
 # Single exposure with three depth planes. The face study sits behind
 # both full views so the matte can crop the shoulders without a cutout.
 x1=504;x2=866;top=127;bottom=527;pad=29;gap=7
 fields=[(pad,x1-gap,0),(x1,x2,-3300),(x2+gap,W-pad,0)]
 key,t,view,stride,personal=studies[animal]
 label=pretty(k)
 choices={'cheetah_thunder':'pounce','flamingo_peacock':'flare','flamingo_phoenix':'sunfall','flamingo_thunderbird':'sunfall','lion_shadow':'flare','lion_sahara':'sunfall','jackal_odin':'sunfall','jackal_dino':'flare','phoenix':'sunfall','rhino_crystal':'sunfall','meerkat_star':'sunfall','tortoise_island':'sunfall','tortoise_mesa':'sunfall'}
 power=choices.get(k, 'sunfall' if animal=='tortoise' else 'pounce')
 active=actions[power]
 contact=active.get('Contact',{'pounce':19,'flare':34,'sunfall':82}[power]/24)
 if animal=='jackal' and power=='pounce':contact-=.105
 # Choose a clean silhouette where the feet separate, with a small
 # preference for the airborne forefoot. All candidates are keyed poses.
 def cue(ac,time):
  if rig.animation_data.action!=ac:
   rig.animation_data.action=ac;rig.animation_data.action_slot=ac.slots[0]
  frame=round(1+time*24);sc.frame_set(frame)
  return frame
 def stride_time():
  ac=actions[stride];feet=[v for v in rig.pose.bones if v.name.startswith('SOL-foot_')]
  best=-1e5;u=.19
  for i in range(1,15):
   moment=ac['Duration']*i/16
   cue(ac,moment)
   coords=np.array([p.matrix.translation[:] for p in feet])
   lateral=-coords[:,1]-.24*coords[:,0]
   dist=np.diff(np.sort(lateral))
   score=np.min(dist)*1.9+np.ptp(lateral)*.24+np.ptp(coords[:,2])*.72
   if score>best:best=score;u=moment
  return u
 # Face membership comes from the fitted rig, never a guessed crop
 # of a particular species' original mesh.
 groups={g.index for g in mesh.vertex_groups if g.name in ('SOL-head','SOL-Jaw','SOL-Muzzle','SOL-BrowL','SOL-BrowR')}
 face=np.array([v.index for v in mesh.data.vertices if sum(g.weight for g in v.groups if g.group in groups)>.61])
 roll=14 if animal=='tortoise' else 8
 yaw=48 if animal in ('lion','rhino','cheetah','jackal') else 44
 if animal=='flamingo':yaw=36
 shots=[(power,contact,-yaw,roll),(key,t*actions[key]['Duration'],view,5),(stride,stride_time(),76,roll-3)]
 # Front and side silhouettes face the center of the page.
 for ix,(name,moment,az,el) in enumerate(shots):
  a=actions[name]
  frame=cue(a,moment)
  lo,hi,z=fields[ix];width=hi-lo;height=bottom-top
  bg=rgb('67828A')*.92+accent*.035
  if ix==1:bg=rgb('233941')*.70+accent*.19
  if k.endswith(('shadow','blackhole')):bg=bg*1.46
  rect(lo,top,width,height,z-1400,bg)
  face_view=ix==1
  geom=b.data.meshes.new_from_object(mesh.evaluated_get(b.context.evaluated_depsgraph_get()))
  obj=b.data.objects.new(name,geom);sc.collection.objects.link(obj)
  az=math.radians(az);el=math.radians(el)
  direction=Vector((-math.sin(az)*math.cos(el),math.cos(az)*math.cos(el),-math.sin(el)))
  rot=direction.to_track_quat('-Z','Y').to_matrix().transposed()
  pts=np.empty(len(geom.vertices)*3,dtype='f');geom.vertices.foreach_get('co',pts)
  xyz=pts.reshape((-1,3)) @ np.array(rot).T
  framepts=xyz if not face_view or len(face)<12 else xyz[face]
  if face_view:
   low,high=np.percentile(framepts,[.6,99.4],axis=0)
  else:low,high=framepts.min(0),framepts.max(0)
  center=(low+high)*.5;extent=high-low
  fill=(.9,.86) if not face_view else (.87,.73)
  f=min(width*fill[0]/extent[0],height*fill[1]/extent[1])
  cx=(lo+hi)*.5;cy=(top+bottom)*.5
  if face_view:
   cy-=height*.052
   if animal in ('rhino','elephant','lion'):f*=1.10
   if animal=='rhino':
    cy+=22;f*=1.17
  else:
   cy+=height*.023
   # Soft contact ovals, offset on the ground plane by each foot.
   baseline=cy+extent[1]*f*.5
   for i in range(16):
    w=1-i/17
    oval(cx,baseline-9,width*w*.484,(9+width*.039)*w,z-980+i,bg*(.977-i*.038))
   for p0 in [v for v in rig.pose.bones if v.name.startswith('SOL-foot_')]:
    ground=p0.matrix.translation.copy();ground.z=0
    pt=(np.array(rot@ground)-center)*f
    px,py=cx+pt[0],cy-pt[1]
    for i in range(6):
     oval(px,py,35-i*3,6-i*.75,z-900+i,bg*(.67-.075*i))
  obj.matrix_world=Matrix.Translation((cx,-cy,z))@Matrix.Scale(f,4)@Matrix.Translation(Vector(-center))@rot.to_4x4()
  caption=a.name.split('|')[-1].strip()
  tx=lo+(11 if ix else 0)
  txt(['01    COMBAT','02    DAILY LIFE','03    MOVEMENT'][ix],tx,562,13,accent,'consolab',space=1.12)
  txt('F %03d'%frame,hi-(10 if ix<2 else 1),562,13,soft,'consola',True)
  txt(caption,tx,603,26,ivory,limit=width-14)
 mesh.hide_render=True
 # Four-sided masking so even oversize portraits terminate at trim.
 rect(0,0,W,top,5200,deep);rect(0,bottom,W,H-bottom,5200,deep)
 for x,w in ((0,pad),(x1-gap,gap),(x2,gap),(W-pad,pad)):rect(x,top,w,height,5200,deep)
 txt('JUNGLE RUMBLE    /    CREATURE STUDIES',pad,35,12,accent,'consolab',space=1.17)
 txt(label,pad-2,95,44,ivory,'georgiab',limit=608)
 txt(personal,W-pad,92,18,ivory,'segoeui',True,limit=652)
 txt('BLENDER     /     STEP 04',W-pad,35,12,soft,'consolab',True,space=1.1)
 rect(pad,626,W-2*pad,1.3,5350,edge)
 txt('FX CONCEPT',pad,649,11,accent,'consolab',space=1.1)
 txt(themes[k],pad+124,649,15,soft,'segoeui',limit=738)
 txt('%02d ACTIONS      %02d DEFORM JOINTS      24 FPS'%(len(actions),rig['Joints']),W-pad,649,10,soft,'consolab',True,space=1.12)
 sc.render.filepath=str(ROOT/(k+'.png'))
 b.ops.render.render(write_still=True)
 print('BOARD_OK',k,'seconds',round(time.perf_counter()-start,3),flush=True)

if __name__=='__main__':
 for k in sys.argv[sys.argv.index('--')+1:]:
  if k.startswith('--'):continue
  b.ops.wm.open_mainfile(filepath=str(ROOT/(k+'.blend')),use_scripts=False)
  paper(b.context.scene,k)
