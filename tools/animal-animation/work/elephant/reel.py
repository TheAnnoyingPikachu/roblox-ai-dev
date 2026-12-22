import bpy as b,os,sys,math,time
from mathutils import Vector as V
D=os.path.abspath("work/elephant")
b.ops.wm.open_mainfile(filepath=os.path.abspath("outputs/Elephant.blend"),use_scripts=False)
sc=b.context.scene
rig=next(o for o in sc.objects if o.name.startswith("02 "))
sc.render.engine="BLENDER_WORKBENCH"
sc.render.resolution_x=960;sc.render.resolution_y=600;sc.render.resolution_percentage=100
sc.render.fps=24;sc.render.film_transparent=False
sc.view_settings.view_transform='Standard'
ss=sc.display.shading
ss.light='STUDIO';ss.color_type='TEXTURE';ss.studio_light='paint.sl';ss.show_cavity=False;ss.show_specular_highlight=False
ss.show_shadows=False;ss.show_cavity=False;ss.cavity_type='WORLD';ss.curvature_ridge_factor=.2;ss.curvature_valley_factor=.36;sc.display.shadow_shift=.09
sc.display.render_aa='5'
sc.world=b.data.worlds.new("World");sc.world.color=(.029,.051,.068)
cam=b.data.objects.new('Portrait',b.data.cameras.new('Portrait'));sc.collection.objects.link(cam);sc.camera=cam;cam.data.type='ORTHO';cam.data.ortho_scale=32.4;sc.view_settings.exposure=.28
b.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.012))
floor=b.context.object;mat=b.data.materials.new("Slate");mat.diffuse_color=(.064,.105,.122,1);floor.data.materials.append(mat)
b.ops.mesh.primitive_cylinder_add(vertices=64,radius=13.3,depth=.115,location=(0,0,-.06))
p=b.context.object;mat=b.data.materials.new('Pedestal');mat.diffuse_color=(.123,.185,.201,1);p.data.materials.append(mat)
cam.location=(18,-10,6.55);cam.rotation_euler=(V((0,-.15,2.6))-cam.location).to_track_quat('-Z','Y').to_euler()

for i in range(12):
 b.ops.mesh.primitive_circle_add(vertices=64,radius=1,fill_type='NGON',location=(.05,-.46,-.0023+.000145*i))
 shadow=b.context.object;shadow.scale=(3.9-.112*i,8.35-.27*i,1)
 shade=b.data.materials.new('Shade');shade.diffuse_color=(.123-.0065*i,.185-.009*i,.201-.0095*i,1);shadow.data.materials.append(shade)
rig.animation_data.action=None
track=rig.animation_data.nla_tracks.new()
scale=cam.data.ortho_scale
def label(s,x,y,size,clr):
 curve=b.data.curves.new('lettering','FONT')
 curve.font=b.data.fonts.load('C:/Windows/Fonts/bahnschrift.ttf')
 curve.body=s;curve.size=size
 o=b.data.objects.new('Text',curve);sc.collection.objects.link(o)
 o.parent=cam;o.location=(x*2.6,y*2.6,-3);curve.size=size*2.6
 m=b.data.materials.new('ink');m.diffuse_color=(*clr,1);curve.materials.append(m)
 return o
label("ELEPHANT", -5.7,3.12,.439,(1.,.67,.26))
label("RIGIFY     /     MOTION STUDY", -5.67,2.79,.20,(.79,.83,.85))
shots=[["Alert","Listening",0,75,44],["walk","Walk",0,96,70],["Sprint","Charge",0,72,79],["Shake","Ear fan",0,132,32],["Habit","Dust bath",0,204,64],["Lie","Settle",0,162,72],["Sleep","Sleep",0,42,72],["Wake","Wake",0,150,72],["attack","Trunk swing",0,30,44],["pounce","Tusk Sweep",0,48,53],["flare","Titan Orb",0,84,40],["sunfall","Fault Line",0,144,65],["win","Victory",0,64,47]]
pos=1
for i,(k,desc,lo,n,yaw) in enumerate(shots):
 ac=next(a for a in b.data.actions if a.get("MotionKey")==k)
 st=track.strips.new(k,pos,ac)
 st.action_frame_start=lo+1;st.action_frame_end=lo+n+1;st.frame_start=pos;st.frame_end=pos+n
 st.extrapolation='NOTHING'
 o=label('%02d     /     %s'%(i+1,desc.upper()),-5.68,-3.36,.286,(1.,.87,.64))
 for f,hide in [(pos-1,True),(pos,False),(pos+n,True)]:
  o.hide_render=hide;o.keyframe_insert(data_path='hide_render',frame=f)
 a=math.radians(yaw)
 target=V((0,-.8,5.76))
 for f,theta in [(pos,a),(pos+n-1,a+.09 if k not in ['Lie','Sleep','Wake'] else a)]:
  cam.location=target+V((-50*math.sin(theta),-50*math.cos(theta),10.8))
  cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
  cam.keyframe_insert(data_path="location",frame=f);cam.keyframe_insert(data_path="rotation_euler",frame=f)
 pos+=n
sc.frame_start=1;sc.frame_end=pos-1
sc.render.filepath=D+'/motion/';sc.render.image_settings.file_format='PNG';sc.render.image_settings.compression=8
if 'trial' in sys.argv:
 for frame in [71,263,467,1024]:
  sc.frame_set(frame)
  sc.render.filepath=D+'/sample'+str(frame)+'.png'
  b.ops.render.render(write_still=True)
else:b.ops.render.render(animation=True)
print('NFRAMES',pos-1)
