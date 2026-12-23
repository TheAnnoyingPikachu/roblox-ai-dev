"""Animal-specific bind and bevel-safe skin, coordinates in original Blender units.
Returns an ordered skeleton, parent links, and <=4 quantised influences per vertex.
"""
import json
from pathlib import Path
import numpy as np
D=Path(__file__).resolve().parent
def ease(t,a,b):
 x=np.clip((t-a)/(b-a),0.,1.)
 return x*x*(3.-2.*x)
def components(edges,n):
 # Parallel union by minimum index, compact to dense labels.
 p=np.arange(n)
 u,v=edges.T
 for _ in range(32):
  i,j=p[u],p[v]
  mask=i!=j
  if not mask.any():break
  np.minimum.at(p,np.maximum(i[mask],j[mask]),np.minimum(i[mask],j[mask]))
  p=p[p]
 while (p!=p[p]).any():p=p[p]
 return np.unique(p,return_inverse=True)[1].reshape(-1)
def bounds(v,c):
 n=int(c.max())+1
 lo=np.full((n,3),np.inf);hi=-lo
 np.minimum.at(lo,c,v);np.maximum.at(hi,c,v)
 return lo[c],hi[c]
def fit(k):
 d=D/k; sp=k.split('_')[0]
 src={g:np.array(x,dtype=float) for g,x in json.load(open(d/'orig.json')).items()}
 with np.load(d/'orig.npz') as data:
  v=data['x'];a=data['a'];names=data['n'].tolist();base=data['w']
 bird=sp=='flamingo';sentinel=sp=='meerkat';birdlike=bird or sentinel
 shell=sp=='tortoise';longneck=bird or sp=='giraffe';ele=sp=='elephant'
 legset=('bl','br') if birdlike else ('fl','fr','bl','br')
 h=src['leg_bl'][2];xc=src['body'][0]
 edges=np.stack((a.ravel(),a[:,[1,2,0]].ravel()),axis=1)
 c=components(edges,len(v));lo,hi=bounds(v,c)
 extent=hi-lo; centre=(hi+lo)*.5
 # Bevels often have one very small edge between large facets. Evaluate
 # deformation on the centre of each bevel to avoid shearing this edge.
 gap=np.linalg.norm(v[edges[:,0]]-v[edges[:,1]],axis=1)
 blocks=components(edges[gap<h*(.0095 if longneck else .0145)],len(v))
 bl,bh=bounds(v,blocks)
 x,y,z=np.where(((bh-bl).max(axis=1)<h*.085)[:,None],(bh+bl)*.5,v).T
 radius=abs(x-xc)
 def old(g):return base[:,names.index(g)] if g in names else np.zeros(len(v))
 oldtail=sum(old(t) for t in ['tail','tail2','tail3','tail4'])
 oldtrunk=sum(old('trunk'+str(i)) for i in range(1,5))
 oldhead=old('head')
 P={};par={}
 def add(n,p,b):
  P[n]=np.array(p,dtype=float)
  if b:par[n]=b
 add('root',src.get('root',[0,0,0]),None)
 # Seven-bone imports use a body-centre pivot. Establish a pelvis and
 # thoracic hinge from both sides of the stance, including uneven stances.
 if 'chest' not in src:
  rear=(src['leg_bl']+src['leg_br'])*.5
  front=(src['leg_fl']+src['leg_fr'])*.5
  src['body']=[xc,rear[1],1.05*h]
  src['chest']=np.array([xc,.70*front[1]+.30*rear[1],1.19*h])
  src['spine']=(src['chest']+src['body'])*.5
  src['neck1']=src['chest']*.44+src['head']*.56
 add('body',src['body'],'root')
 add('spine',src['spine'],'body')
 add('chest',src['chest'],'spine')
 add('neck1',src['neck1'],'chest')
 if longneck:
  add('neck2',src['neck2'],'neck1');add('neck3',src['neck3'],'neck2')
 add('head',src['head'],'neck3' if longneck else 'neck1')
 head=P['head']
 # Inferred head proportions from the face patch, excluding tall plumage.
 size={'rhino':.51,'tortoise':.68,'meerkat':.57,'elephant':.46,'cheetah':.38,'lion':.43,'jackal':.35,'flamingo':.23,'giraffe':.19}[sp]*h
 add('Jaw',head+[0,-size*.41,-size*.25],'head')
 add('Crest',head+[0,size*.1,size*.72],'head')
 for s,sig in [('L',1),('R',-1)]:
  add('Rib'+s,P['spine']+[sig*.44*h,0,0],'spine')
  if ele:add('ear_'+s.lower(),src.get('ear_'+s.lower(),head+[sig*.8*size,.44*size,.18*size]),'head')
  add('Ear'+s,head+[sig*(1.3 if ele else .63)*size,.15*size,(.16 if ele else .62)*size],'ear_'+s.lower() if ele else 'head')
  if birdlike:
   g='leg_f'+s.lower()
   arm=src[g].copy()
   if sentinel:
    arm[2]=P['chest'][2]+.05*h
    arm[1]=P['chest'][1]-.17*h
   add(g,arm,'chest')
   if sentinel:add('Forearm'+s,arm+[sig*.023*h,-.24*h,-.29*h],g)
 if ele:
  # Refit the centreline from low trunk rings. The original scan sometimes
  # places all four pivots in the last quarter of the shaft.
  shaft=(abs(v[:,0]-xc)<h*.152)&(v[:,1]<head[1]-.06*h)&(v[:,2]<head[2]-.14*h)
  if k=='elephant_sahara':shaft&=v[:,1]>-7.5
  end=np.percentile(v[shaft,2],2) if shaft.sum() else h*.23
  start=max(end+h*.35,head[2]-.17*h)
  for i in range(4):
   alt=start-(start-end)*i*.256
   ring=v[shaft&(abs(v[:,2]-alt)<h*.126),1]
   yy=np.median(ring) if len(ring)>3 else src.get('trunk'+str(i+1),[0,head[1]-.28*h])[1]
   add('trunk'+str(i+1),[xc,yy,alt],('trunk'+str(i)) if i else 'head')
 for i,t in enumerate(['tail','tail2','tail3','tail4']):
  prev='tail'+str(i) if i>1 else ('tail' if i else 'body')
  p=src.get(t)
  if p is None:
   p=P[prev]+np.array([0,.125,-.01 if shell else -.056])*h
   if i==0:p=P['body']+[0,h*.17,0]
  add(t,p,prev)
 for d in legset:
  front=d[0]=='f';s=1 if d[1]=='l' else -1
  A=src['leg_'+d].copy()
  F=src.get('foot_'+d,A*np.array([1.,1.,.135])).copy()
  cloud=(v[:,2]<h*.19)&(abs(v[:,0]-F[0])<h*1.15)&(abs(v[:,1]-F[1])<h*1.02)&((v[:,0]-xc)*s>0)
  if not birdlike:
   other=src.get('foot_'+('b' if front else 'f')+d[-1],src['leg_'+('b' if front else 'f')+d[-1]])
   cloud&=abs(v[:,1]-F[1])<abs(v[:,1]-other[1])
  if ele:cloud&=abs(v[:,0]-xc)>h*.11
  if k=='flamingo_frost':cloud&=v[:,1]<-1.
  if cloud.sum()>5:
   pts=v[cloud,:2]
   centre2=np.percentile(pts,[2,98],axis=0).mean(0)
   centre2[1]+=h*({'meerkat':.13,'flamingo':.19,'rhino':.052,'tortoise':0.}.get(sp,.045))
   F[:2]+=np.clip(centre2-F[:2],-h*.50,h*.50)*(.93 if 'foot_'+d not in src else .53)
  if k=='flamingo_frost':F[2]=.54
  K=src.get('lower_'+d,.5*(A+F)).copy()
  if 'lower_'+d not in src:K[1]+=(.078 if front else -.09)*h
  K[:2]+=(F-src.get('foot_'+d,A))[:2]*.34
  K[2]=A[2]*.52
  H=K*.403+F*.597
  # Distinct carpal / tarsal hinges with a slight pre-flex at bind.
  H[1]+=h*((-.022 if front else .071) if not bird else .066)
  if sentinel:H[1]+=h*.045
  if shell:H[0]+=s*h*.045
  add('Blade_'+d,A+[0,0,h*.125],'chest' if front else 'body')
  add('leg_'+d,A,'Blade_'+d)
  add('lower_'+d,K,'leg_'+d)
  hinge=('Wrist_' if front else 'Hock_')+d
  add(hinge,H,'lower_'+d);add('foot_'+d,F,hinge)
  add('Toe_'+d,F+[0,-h*(.15 if birdlike else .10),-.058*h],'foot_'+d)
 assert set(src)<=set(P),(k,set(src)-set(P))
 keys={name:i for i,name in enumerate(P)}
 W=np.zeros((len(v),len(P)),float)
 def paint(name,amount):
  amount=np.clip(amount,0,1)
  W[:]*=(1-amount)[:,None]
  W[:,keys[name]]+=amount
 W[:,keys['body']]=1.
 if sentinel:
  paint('spine',ease(z,P['body'][2],P['spine'][2]))
  paint('chest',ease(z,P['spine'][2],P['chest'][2]))
 elif not shell:
  paint('spine',ease(y,P['body'][1],P['spine'][1]))
  paint('chest',ease(y,P['spine'][1],P['chest'][1]))
 for s,side in [('L',x>xc),('R',x<=xc)]:
  rib=ease(abs(y-P['spine'][1]),h*.52,h*.06)*ease(radius,.1*h,.41*h)
  paint('Rib'+s,rib*side*(.042 if shell else .34))
 # Anatomically distribute each neck independently of the shell / mane.
 if longneck or sentinel:
  if bird:
   neck=ease(z,P['neck1'][2]-.28*h,P['neck1'][2]+.08*h)*ease(y,P['chest'][1]+.27*h,P['neck1'][1]+.11*h)
  else:neck=ease(z,P['neck1'][2]-.23*h,P['neck1'][2]+.08*h)
  paint('neck1',neck)
  if longneck:
   for j in [2,3]:
    q=P['neck'+str(j)]
    amount=ease(z,q[2]-.166*h,q[2]+.121*h)
    if bird:amount*=ease(y,P['chest'][1]+.43*h,q[1]+.09*h)
    paint('neck'+str(j),amount)
  skull=ease(z,head[2]-.15*h,head[2]+.023*h)
  if bird:skull*=ease(y,head[1]+.53*h,head[1]+.18*h)
  skull=np.maximum(skull,ease(oldhead,.24,.62))
 else:
  baseY=P['neck1'][1]
  paint('neck1',ease(y,baseY+.5*h,baseY-.08*h))
  skull=ease(y,baseY+.032*h,head[1]-.043*h)
  skull=np.maximum(skull,ease(oldhead,.24,.69))
  if sp=='lion':skull=np.maximum(skull,ease(y,baseY+.30*h,baseY-.12*h)*ease(z,head[2]-.53*h,head[2]-.1*h))
 paint('head',skull)
 # Skull eye line never shares weight with the jaw.
 jaw=ease(y,head[1]-.39*size,head[1]-1.14*size)*ease(z,head[2]-.17*size,head[2]-.58*size)
 if not ele:paint('Jaw',jaw*skull*(.42 if sp=='rhino' else .77))
 crest=ease(z,head[2]+size*.9,head[2]+size*1.54)*ease(radius,size*.69,size*.21)
 paint('Crest',skull*crest*(.42 if bird or sp=='lion' else .075))
 for s,side in [('L',x>xc),('R',x<=xc)]:
  ear=ease(z,head[2]+.56*size,head[2]+1.26*size)*ease(radius,size*.43,size*.90)*ease(y,head[1]-.75*size,head[1]-.18*size)
  if ele:
   ear=np.maximum(old('ear_'+s.lower()),ease(radius,.73*size,1.61*size)*ease(z,head[2]-.21*h,head[2]+.09*h)*ease(y,P['neck1'][1]+.21*h,head[1]+.18*h))
   paint('ear_'+s.lower(),ear*side)
   ear*=ease(radius,size,2.0*size)
  if not (bird or shell):paint('Ear'+s,side*ear*(1 if ele else skull)*.82)

 if ele:
  area=ease(radius,h*.164,h*.077)*ease(y,head[1]-.016*h,head[1]-.147*h)
  area=np.maximum(area,oldtrunk*ease(radius,.20*h,.112*h))
  for i in range(1,5):
   g='trunk'+str(i);knot=P[g][2]
   t=area*ease(z,knot+.16*h,knot-.085*h)
   if i==1:paint(g,t)
   else:
    m=np.clip(t,0,1)*W[:,[keys['trunk'+str(j)] for j in range(1,i)]].sum(axis=1)
    paint(g,m)
 # Tail follows the chain rather than the hip. Keep rigid shell ornaments.
 tail=ease(oldtail,.11,.72)
 if shell:tail*=ease(y,P['tail'][1]-.04*h,P['tail'][1]+.31*h)*ease(z,P['tail'][2]+.21*h,P['tail'][2]-.08*h)
 if bird:tail=np.maximum(tail,ease(y,P['tail'][1]-.17*h,P['tail'][1]+.46*h)*ease(z,P['tail'][2]-.47*h,P['tail'][2]-.19*h))
 paint('tail',tail)
 for i in (2,3,4):
  name='tail'+str(i);prev=P['tail'+str(i-1) if i>2 else 'tail']
  axis=P[name]-prev
  pos=((x-prev[0])*axis[0]+(y-prev[1])*axis[1]+(z-prev[2])*axis[2])/max(float(axis@axis),1.e-8)
  t=ease(pos,.45,1.66)
  paint(name,t*tail)
 if birdlike:
  for s,sign in [('L',1),('R',-1)]:
   g='leg_f'+s.lower();q=P[g]
   lateral=(x-xc)*sign
   if bird:
    span=abs(q[0]-xc)
    app=ease(lateral,span*.40,span*1.14)*ease(z,q[2]-.44*h,q[2]-.17*h)*ease(z,q[2]+.52*h,q[2]+.17*h)
    app*=ease(y,P['neck1'][1]-.05*h,q[1]-.05*h)*ease(y,P['tail2'][1]+.61*h,P['tail'][1]-.05*h)
    app*=1-ease(oldhead,.22,.69)
    paint(g,app)
   else:
    app=ease(lateral,.05*h,.32*h)*ease(y,q[1]+.12*h,q[1]-.29*h)*ease(z,q[2]+.31*h,q[2]-.14*h)*ease(z,q[2]-.78*h,q[2]-.57*h)
    paint(g,app)
    paint('Forearm'+s,app*ease(z,q[2]-.21*h,q[2]-.48*h))
 # Distinguish shin hardware and armour from dangled tails or trunk rings.
 # Select each leg spatially, then move the short bevels as a coherent unit.
 B=np.stack([P['foot_'+d] for d in legset])
 L=np.stack([P['leg_'+d] for d in legset])
 f=ease(z,.18*h,.92*h)[:,None]
 dx=(x[:,None]-((1-f)*B[:,0]+f*L[:,0]))/h
 dy=(y[:,None]-((1-f)*B[:,1]+f*L[:,1]))/h
 dist=(dx**2+dy**2)**.5
 nearest=dist.argmin(axis=1)
 if birdlike:nearest=np.where(z<.68*h,(v[:,0]<xc).astype(int),nearest)
 width={'rhino':.47,'cheetah':.30,'giraffe':.168,'elephant':.34,'tortoise':.81,'lion':.33,'jackal':.29,'flamingo':.19,'meerkat':.40}[sp]
 if k=='rhino_sahara':width=.71
 if k=='jackal_odin':width=.37
 eligible=(tail<.69)&(oldtrunk<.42)
 if k=='flamingo_frost':eligible&=~((lo[:,2]<.32)&(hi[:,1]>3.))
 if ele:eligible&=y>head[1]+.044*h
 for j,d in enumerate(legset):
  front=d[0]=='f';u=z/L[j,2]
  owned=(j==nearest)&eligible
  influence=sum(old(g+d) for g in ('foot_','lower_','leg_'))
  broad=np.maximum(ease(dist[:,j],width*1.39,width*.62),ease(influence,.05,.48))
  ankle=ease(u,.58,.31)*ease(dist[:,j],width*1.71+.12,width*.87)
  if bird:ankle=np.maximum(ankle,ease(u,.63,.38))
  if sentinel:ankle=np.maximum(ankle,ease(u,.61,.34))
  # Lower part of limb islands including nails and collars. The ring at
  # the junction blends back to the shoulder rather than crossing sides.
  separate=(lo[:,2]<.26*h)&(hi[:,2]<1.28*h)&(extent[:,0]<max(width*2.43,.45)*h)&(extent[:,1]<h*(width*2.7+.21))
  radial=np.maximum(np.maximum(ankle,broad),separate.astype(float))
  if not birdlike:radial=np.maximum(radial, ease(u,.48,.22)*ease(dist[:,j],width*2.25,width*1.49))
  top=ease(u,1.17 if not shell else 1.05,.67 if not shell else .56)
  if not bird:
   fullwidth=abs(L[j,0]-xc)
   top*=np.maximum(ease(u,.84,.47),ease(radius,.10*fullwidth,.8*fullwidth))
  strength=owned*radial*top
  if k=='elephant_war':
   # Metal apron and flank guards are chest or spine driven, not leg armour.
   strength*=~np.isin(c,[1,4,10,23,35,41,49,50,63,74,89,100,110,121])
   strength*=1-ease(y,.35,1.88)*ease(y,4.48,3.12)*ease(z,.83,2.10)
  if k=='elephant_frost':
   strength*=~np.isin(c,[1,5,7,9,26,29,42])

  # Longitudinal deformation profiles. Pad stays rigid through contact,
  # while a short metatarsal section carries the foot's angular change.
  ankleH=(P[('Wrist_' if front else 'Hock_')+d][2]/L[j,2])
  lock=max(P['foot_'+d][2]/L[j,2]+.067,.22)
  if shell:lock=.28
  if sentinel:lock=.29
  pad=ease(u,lock+.15,lock)
  toe=ease((B[j,1]-y)/h,.026,.25 if not shell else .38)*pad*.74
  cuff=(1.-pad)*ease(u,ankleH+.185,ankleH-.02)
  if not np.any((cuff>.05)&(strength>.56)):
   cuff=np.maximum(cuff,.26*ease(u,.658,.43)*ease(u,.169,.215))
   pad=np.minimum(1.-cuff,pad)
   toe=np.minimum(toe,.74*pad)
  thigh=(1.-pad-cuff)*ease(u,.387,.707)
  shin=np.maximum(1.-pad-cuff-thigh,0.)
  blade=ease(u,.705,1.04)*thigh*.63
  W*=1.-strength[:,None]
  for g,weight in [('Blade_',blade),('leg_',thigh-blade),('lower_',shin),('Wrist_' if front else 'Hock_',cuff),('foot_',pad-toe),('Toe_',toe)]:
   W[:,keys[g+d]]+=strength*weight
 if k=='elephant_war':
  for gs,bone in [([4,49,121,10,23,35,41,50,74,89,110],'chest'),([63,100],'spine')]:
   pick=np.isin(c,gs)
   W[pick]=0.
   W[pick,keys[bone]]=1.
 # Rigid eye islands and tiny ornaments ride their supporting surface.
 eye=(oldhead>.48)&(extent.max(1)<size*.76)&(z>head[2]-.14*size)&(z<head[2]+.81*size)&(y<head[1]+.12*size)
 W[eye]=0;W[eye,keys['head']]=1.
 # Dino and Sahara elephant FBXs split identical surface points at seams.
 # Give both sides one deformation even if the importer merges the seam.
 if k in ('elephant_dino','elephant_sahara'):
  _,inverse,counts=np.unique(v,axis=0,return_inverse=True,return_counts=True)
  inverse=inverse.reshape(-1)
  shared=np.zeros((len(counts),len(P)))
  np.add.at(shared,inverse,W)
  W=(shared/counts[:,None])[inverse]
 # Max four influences and an integer sum of 255 at each vertex.
 idx=np.argpartition(-W,3,axis=1)[:,:4]
 R=np.maximum(np.take_along_axis(W,idx,axis=1),0.)
 R=np.rint(255.*R/R.sum(axis=1,keepdims=True))
 R[np.arange(len(v)),R.argmax(axis=1)]+=255.-R.sum(axis=1)
 W.fill(0.);np.put_along_axis(W,idx,R/255.,axis=1)
 assert np.all(np.isfinite(W)) and np.max(abs(W.sum(1)-1))<1.e-6 and W.min()>=0.
 return P,par,W



