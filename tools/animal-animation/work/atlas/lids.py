LANDMARKS={
'cheetah':(18,8,22,14),
'cheetah_dino':(40,21,22,14),
'elephant':(87,64,15,11),
'elephant_dino':(68,132,11,10),
'elephant_frost':(84,84,14,12),
'elephant_ocean':(79,59,16,14),
'elephant_sahara':(79,98,10,7),
'elephant_war':(87,93,14,11),
'flamingo':(53,65,14,18),
'flamingo_dino':(60,58,10,8),
'flamingo_frost':(53,60,16,20),
'flamingo_peacock':(50,69,15,18),
'rhino_lava':(72,125,13,9),
'rhino_ocean':(85,115,12,8),
'rhino_sahara':(56,122,13,9),
'tortoise':(43,47,22,16),
'tortoise_dino':(54,49,19,14),
'tortoise_gemshell':(66,90,24,14),
'tortoise_island':(54,20,25,20),
'tortoise_mesa':(46,32,23,17),
'tortoise_sahara':(48,95,10,8),
'tortoise_woodland':(43,33,22,17),
'flamingo_phoenix':(51,65,14,18),
'flamingo_thunderbird':(57,61,15,19),
'giraffe':(42,100,17,12),
'giraffe_acacia':(26,129,14,9),
'giraffe_amber':(39,65,11,8),
'giraffe_diamond':(44,102,17,12),
'giraffe_dino':(42,76,15,11),
'jackal':(90,9,21,14),
'jackal_dino':(98,8,24,14),
'jackal_ocean':(86,4,19,14),
'jackal_odin':(66,32,22,11),
'jackal_pharaoh':(66,22,22,13),
'jackal_sphinx':(59,70,13,8),
'jackal_zeus':(69,59,21,12),
'lion':(101,-17,23,15),
'lion_dino':(34,76,17,10),
'lion_moon':(87,15,24,14),
'lion_ocean':(80,6,17,14),
'lion_sahara':(17,15,10,8),
'lion_shadow':(110,-54,24,15),
'lion_sun':(98,4,23,17),
'meerkat':(63,15,16,17),
'meerkat_blackhole':(64,2,19,18),
'meerkat_dino':(55,-49,19,13),
'meerkat_star':(69,7,15,15),
'meerkat_storm':(75,1,43,29),
'rhino':(72,108,12,9),
'rhino_crystal':(62,120,12,9),
'rhino_dino':(68,108,10,9),
'rhino_earth':(74,132,12,10),
'cheetah_hurricane':(0,-50,15,12),
'cheetah_lightning':(-22,34,19,11),
'cheetah_thunder':(33,-47,19,14),
}
import bpy as b,numpy as np,json,os
from pathlib import Path
def surface(mesh):
 v=np.array([p.co[:] for p in mesh.data.vertices])
 polys=mesh.data.loop_triangles
 t=np.array([p.vertices[:] for p in polys])
 loop=np.array([p.loops[:] for p in polys])
 a=np.empty((len(mesh.data.uv_layers[0].data),2),dtype='f')
 mesh.data.uv_layers[0].data.foreach_get('uv',a.ravel())
 img=next(i for i in b.data.images if i.name.endswith('Original albedo'))
 rgb=np.empty((img.size[1],img.size[0],img.channels),dtype='f')
 img.pixels.foreach_get(rgb.ravel())
 return v,t,a[loop],rgb[:,:,:3]
def project(data,P,sg,X,Y,N=150):
 v,t,uvs,tex=data
 h=np.array(P['head'])
 span=max(.045,float(h[1]-v[:,1].min()))*1.3
 base=np.array([[sg*.6,.8,0],[0,0,-1],[.8*sg,-.6,0]])
 delta=np.array([.54,.62,0])*N+np.array([75-X,75-Y,0])
 aligned=(v-h)@base.T*(N/span)+delta
 raster=aligned[t]
 lo=np.maximum(np.floor(raster[:,:,:2].min(1)).astype(int),0)
 hi=np.minimum(np.ceil(raster[:,:,:2].max(1)).astype(int),N-1)
 size=(hi-lo+1).clip(0,N)
 count=np.prod(size,axis=1)
 ids=np.repeat(np.arange(len(t)),count)
 o=np.arange(len(ids))-np.repeat(np.cumsum(count)-count,count)
 i=lo[ids,0]+o%size[ids,0];j=lo[ids,1]+o//size[ids,0]
 p=raster[ids,0,:];A=raster[ids,1,:]-p;B=raster[ids,2,:]-p
 denom=A[:,0]*B[:,1]-B[:,0]*A[:,1]
 den=np.where(abs(denom)<1e-7,1.,denom)
 x=i-p[:,0];y=j-p[:,1]
 u=(x*B[:,1]-y*B[:,0])/den;w=(y*A[:,0]-x*A[:,1])/den
 valid=(u>=-.00001)&(w>=-.00001)&(u+w<=1.00001)&(abs(denom)>1e-7)
 depth=p[:,2]+u*A[:,2]+w*B[:,2]
 order=np.where(valid)[0];order=order[np.argsort(depth[order])]
 d=np.zeros((N,N),float)-1e4;d[j[order],i[order]]=depth[order]
 chosen=np.where(valid & (depth>=d[j,i]))[0]
 u=u[chosen];w=w[chosen];tris=uvs[ids[chosen]]
 uv=(1-u-w)[:,None]*tris[:,0]+u[:,None]*tris[:,1]+w[:,None]*tris[:,2]
 rgb=np.full((N,N,3),.026)
 tu=(uv*np.array(tex.shape[1::-1])).astype(int)
 pixels=j[chosen],i[chosen]
 rgb[pixels]=tex[tu[:,1]%tex.shape[0],tu[:,0]%tex.shape[1]]
 ifaces=np.zeros((N,N),int)-1;ifaces[pixels]=ids[chosen]
 atlas=np.zeros((N,N,2));atlas[pixels]=uv
 return rgb,d,atlas,ifaces,base,delta,span/N,h

# Several older exports have a shifted head origin and asymmetric paint.
OFFSIDE={'cheetah':(55,-1),'cheetah_lightning':(133,0),'cheetah_thunder':(42,-2),'tortoise_sahara':(24,0),'jackal_dino':(0,0),'lion':(-3,0),'meerkat_dino':(-2,0),'giraffe_acacia':(24,0),'lion_sahara':(39,-1),'meerkat_star':(-20,0)}
def fit(k,data,P,sg,weight):
 X,Y,W,H=LANDMARKS[k]
 if sg<0:
  dx,dy=OFFSIDE.get(k,(0,0));X+=dx;Y+=dy
 rgb,d,atlas,ifaces,base,delta,scale,h=project(data,P,sg,X,Y)
 Y,X=np.mgrid[-75:75,-75:75];rad=np.maximum(abs(X/W),abs(Y/H))
 custom=k in ["jackal_ocean","flamingo_dino","lion_ocean","flamingo_frost","meerkat_storm","lion_moon","lion_sahara","lion_shadow","cheetah","cheetah_thunder","cheetah_lightning","elephant_war","elephant_ocean","jackal_dino","meerkat_dino","lion","lion_dino"]
 sample=((X/W)**2+(Y/H)**2<.99) if custom else (rad<.9)
 if k in ('jackal_ocean','flamingo_dino','lion_ocean'):sample=(X/W)**2+(Y/H)**2<.62
 if np.min(d[sample if custom else rad<=1.01])<-500:raise ValueError('open silhouette')
 lo,hi=np.percentile(d[sample],[3,97] if k=='flamingo_dino' else [1,99])
 if hi-lo>2.48*W:raise ValueError('depth discontinuity')
 if np.percentile(np.maximum(*np.abs(np.gradient(d)))[sample],91 if k=='flamingo_dino' else 97)>10:raise ValueError('occlusion')
 if np.std(rgb[sample].mean(1))<.026:raise ValueError('eye contrast')
 if k in ('jackal_ocean','flamingo_dino','lion_ocean'):sample &= d>lo-.1*W
 ids=data[1][ifaces[sample]]
 if weight[ids].mean()<.925:raise ValueError('non-rigid eye')
 # Bridge isolated UV seams and local recesses with a compact upper
 # envelope. Limit outward movement beyond the projected eye surface.
 d=d.clip(lo-.1*W,hi+.1*W)
 soft=d.copy()
 for dx,dy in ((-1,0),(1,0),(0,-1),(0,1)):
  soft=np.maximum(soft,np.roll(d,(dy,dx),(0,1))-.74)
 d=(soft*2+np.roll(soft,1,0)+np.roll(soft,-1,0)+np.roll(soft,1,1)+np.roll(soft,-1,1))/6
 d=np.maximum(d,soft-.12)
 # Sample coat colour from a narrow ring around the eyelid and a dark
 # lash from nearby pixels. Both point directly at the packed albedo.
 ring=(rad>1.03)&(rad<1.36)&(d>-100)
 colors=rgb[ring];avg=np.median(colors,axis=0)
 uv=atlas[ring][np.linalg.norm(colors-avg,axis=1).argmin()]
 mask=(rad<1.8)&(d>-100)
 ink=atlas[mask][rgb[mask].mean(1).argmin()]
 if rgb[mask].mean(1).min()>.08:
  a=data[3];j,i=np.unravel_index(a.mean(-1).argmin(),a.shape[:2]);ink=((i+.5)/a.shape[1],(j+.5)/a.shape[0])
 # Two individually draped lids on a quarter-step corrective chain.
 poses=[]
 nx,ny=31,13
 u,v=np.meshgrid(np.linspace(-1,1,nx),np.linspace(0,1,ny))
 for phase in np.linspace(0,1,5):
  lids=[]
  for side in (-1,1):
   mid=.10-.24*u**2
   lip=mid-.055*side
   t=side+(lip-side)*v*phase
   x=75+W*u*(1-.115*t**6)
   y=75+H*t*(1-.14*u**6)
   i=x.astype(int);j=y.astype(int);f=x-i;g=y-j
   z=((1-f)*d[j,i]+f*d[j,i+1])*(1-g)+((1-f)*d[j+1,i]+f*d[j+1,i+1])*g
   z+=.46+.43*v*phase+(.09 if side<0 else 0)
   if z.min()<-500:raise ValueError('outside skin')
   lids.append((np.stack((x,y,z),2).reshape(-1,3)-delta)@base*scale+h)
  poses.append(np.concatenate(lids).astype('f'))
 indices=[];uvs=[]
 for part,direction in enumerate((-1,1)):
  for j in range(ny-1):
   for i in range(nx-1):
    a=(part*ny+j)*nx+i
    quad=(a,a+1,a+nx+1,a+nx)
    indices.append(quad if direction*sg>0 else quad[::-1])
    uvs.extend([ink if j==ny-2 and 1<i<nx-3 else uv]*4)
 return poses,indices,np.asarray(uvs,dtype='f')
def attach(k,mesh,rig,P,cache,actions):
 if k=='cheetah_hurricane':
  print('BLINK_SKIP',k,'alignment',flush=True);return ''
 data=surface(mesh)
 weight=cache['weights'][:,list(P).index('head')].astype(float)
 if weight.max()>1.01:weight/=255.
 bind=json.load(open(Path(__file__).resolve().parent/k/'orig.json'))
 try:pair=[fit(k,data,bind,sg,weight) for sg in (1,-1)]
 except (ValueError,KeyError) as ex:
  print('BLINK_SKIP',k,str(ex),flush=True)
  return ''
 rig['Blink']=0.
 rig.id_properties_ui('Blink').update(min=0.,max=1.,description='Natural blink. Both lids meet just below the middle of the eye.')
 for letter,(poses,indices,uvs) in zip('LR',pair):
  skin=b.data.meshes.new('Eyelids.'+letter)
  skin.from_pydata(poses[0].tolist(),[],indices)
  skin.materials.append(mesh.data.materials[0])
  uv=skin.uv_layers.new(name='Albedo')
  uv.data.foreach_set('uv',uvs.ravel())
  lid=b.data.objects.new(skin.name,skin)
  mesh.users_collection[0].objects.link(lid)
  vg=lid.vertex_groups.new(name='SOL-head')
  vg.add(list(range(len(poses[0]))),1.,'REPLACE')
  lid.modifiers.new('Anatomy','ARMATURE').object=rig
  prev=lid.shape_key_add(name='Open',from_mix=False)
  for j,coords in enumerate(poses[1:]):
   key=lid.shape_key_add(name='Closed %d%%'%((j+1)*25),from_mix=False)
   key.data.foreach_set('co',coords.ravel())
   key.relative_key=prev;prev=key
   driver=key.driver_add('value').driver
   var=driver.variables.new();var.name='v';var.type='SINGLE_PROP'
   var.targets[0].id=rig;var.targets[0].data_path='["Blink"]'
   driver.expression='min(1,max(0,4*v-%d))'%j
 for key,ac in actions.items():
  raw=np.asarray(cache.get('blink_'+key,[0,0])).reshape(-1)
  bag=ac.layers[0].strips[0].channelbag(ac.slots[0])
  c=bag.fcurves.new('["Blink"]',index=0,group_name='Expression')
  frames=np.column_stack((np.linspace(1,1+24*ac['Duration'],len(raw)),np.clip(raw,0,1))).astype('f')
  p=c.keyframe_points;p.add(len(raw));p.foreach_set('co',frames.ravel())
  p.foreach_set('interpolation',np.ones(len(raw),dtype='i'))
  c.update()
 print('BLINK_OK',k,flush=True)
 return 'Blink in Armature 02 object properties controls the upper and lower eyelids.\n\n'
