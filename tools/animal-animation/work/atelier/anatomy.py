"""Individual hinge, tissue and axial proportions in leg-height units."""
import numpy as np,json
from pathlib import Path
ROOT=Path(__file__).parent
# carpal pitch, rear pastern pitch, shoulder height bias, breast swing, joint fullness, dorsal response
SCULPT={
 'rhino':(-.004,.011,.010,.48,.40,.29),
 'rhino_lava':(-.006,.006,.015,.35,.46,.20),
 'rhino_earth':(-.009,.014,.009,.44,.51,.20),
 'rhino_sahara':(-.006,.014,-.007,.38,.30,.28),
 'rhino_crystal':(-.002,.006,.003,.42,.31,.15),
 'giraffe':(-.004,.009,.006,.25,.25,.58),
 'giraffe_amber':(-.005,.011,.009,.37,.36,.36),
 'giraffe_diamond':(-.008,.016,.011,.39,.29,.46),
 'giraffe_acacia':(-.007,.013,.007,.31,.41,.61),
 'flamingo':(0,.004,.002,.23,.38,.49),
 'flamingo_frost':(0,.002,.001,.21,.32,.32),
 'flamingo_peacock':(0,.004,.003,.31,.36,.51),
 'flamingo_phoenix':(0,.010,.003,.43,.41,.64),
 'flamingo_thunderbird':(0,.009,.006,.45,.39,.46),
 'meerkat':(0,.006,-.004,.49,.33,.58),
 'meerkat_star':(0,.011,.006,.47,.42,.69),
 'meerkat_storm':(0,.003,-.003,.36,.33,.42),
 'meerkat_blackhole':(0,.010,.009,.31,.27,.27),
 'tortoise':(-.011,.006,.007,.22,.35,.04),
 'tortoise_mesa':(-.003,.014,.004,.24,.30,.02),
 'tortoise_island':(-.008,.016,-.008,.27,.47,.06),
 'tortoise_sahara':(-.004,.008,.012,.16,.28,.015),
 'tortoise_gemshell':(-.006,.010,.003,.20,.35,.03),
 'tortoise_woodland':(-.008,.013,-.006,.21,.42,.05),
 'lion':(-.012,.011,.008,.65,.42,.56),
 'lion_moon':(-.009,.015,.012,.55,.40,.67),
 'lion_sahara':(-.004,.007,.005,.47,.36,.51),
 'lion_shadow':(-.002,.003,-.002,.61,.30,.45),
 'cheetah':(-.001,.004,.001,.68,.33,.72),
 'cheetah_thunder':(-.003,.006,.003,.62,.32,.69),
 'cheetah_lightning':(-.007,.011,.009,.72,.44,.77),
 'elephant_war':(-.002,.004,.003,.31,.35,.13),
 'elephant_dino':(-.007,.012,.005,.37,.39,.19),
 'elephant_frost':(-.003,.009,.009,.22,.42,.18),
 'elephant_sahara':(-.008,.006,.002,.32,.41,.23),
 'jackal_odin':(-.004,.003,.006,.59,.33,.62),
 'jackal_zeus':(-.008,.011,.011,.54,.43,.67),
 'jackal_sphinx':(-.006,.009,-.003,.43,.39,.37),
 'jackal_pharaoh':(-.011,.017,.007,.58,.41,.55),
 'hydra':(-.018,.016,.012,.45,.49,.25)
}
def fit(k,P,par):
 car,ank,blade,*_=SCULPT[k]
 h=(P['leg_bl'][2]+P['leg_br'][2])*.5
 for d in ('fl','fr','bl','br'):
  if 'lower_'+d not in P:continue
  high=d[0]=='f'
  name=('Wrist_' if high else 'Hock_')+d
  P[name][1]+=h*(car if high else ank)
  P['lower_'+d][2]+=h*blade*(.67 if high else -.53)
  P['Blade_'+d][2]+=h*blade
def norm(q):return q/np.maximum(1.e-10,np.linalg.norm(q,axis=-1,keepdims=True))
def top4(w):
 ix=np.argpartition(-w,3,axis=1)[:,:4]
 val=np.take_along_axis(w,ix,axis=1)
 val/=np.maximum(1e-8,val.sum(1,keepdims=True))
 w.fill(0.)
 np.put_along_axis(w,ix,val,axis=1)
 return w
def refine(k,P,par,A,W,v,slices):
 from solve import apply
 names=list(P);idx=names.index
 h=P['leg_bl'][2];car,ank,sb,swing,pad,lag=SCULPT[k]
 weights=W.astype(float).copy()
 if weights.max()>1.01:weights/=255.
 more=[];paint=[]
 def joint(n,p,r,amount,w,position=None,orient=None):
  i,j=idx(p),idx(r)
  if w.max()<.002:return
  base=P[p]*(1-amount)+P[r]*amount
  P[n]=base;par[n]=p
  src,tgt=A[:,i],A[:,j]
  q0,q1=src[:,3:],tgt[:,3:]
  q1=q1*np.where(np.sum(q0*q1,axis=1,keepdims=True)<0,-1.,1.)
  q=norm(q0*(1-amount)+q1*amount) if orient is None else orient
  p0=src[:,:3]+apply(q0,base-P[p]);p1=tgt[:,:3]+apply(q1,base-P[r])
  x=p0*(1-amount)+p1*amount if position is None else position
  more.append(np.hstack([x,q]));paint.append(w)
 def support(n,p,r,t,scale):
  i,j=idx(p),idx(r)
  total=np.minimum(weights[:,i]/(1-t),weights[:,j]/t)
  total[(weights>0).sum(axis=1)+ (np.stack(paint,axis=1)>0).sum(axis=1) >3 if len(paint) else (weights>0).sum(axis=1)>3]=0
  w=total*scale
  weights[:,i]-=w*(1-t);weights[:,j]-=w*t
  if w.max()>=.002:joint(n,p,r,t,w)
  else:
   weights[:,i]+=w*(1-t);weights[:,j]+=w*t
 # Blend opposite rotations around the actual joint. Keep rigid soles and facial planes.
 for d in ('fl','fr','bl','br'):
  if 'lower_'+d not in P:continue
  front=d[0]=='f';up='leg_'+d;low='lower_'+d
  hinge=('Wrist_' if front else 'Hock_')+d
  support('KneePad_'+d,up,low,.5,pad*.66)
  support('Carpal_'+d,low,hinge,.5,pad*.39)
  support(('Deltoid_' if front else 'Flank_')+d,'Blade_'+d,up,.53,swing*.47)
 support('Lumbar','body','spine',.54,lag*.78)
 support('Withers','spine','chest',.58,lag*.64)
 end='neck3' if 'neck3' in P else 'neck1'
 support('Occiput',end,'head',.43,min(.33,lag*.62))
 if 'neck3' in P:
  support('CervicalA','neck1','neck2',.53,.47)
  support('CervicalB','neck2','neck3',.46,.43)
 if k.startswith('elephant'):
  for i in range(1,4):support('Proboscis'+str(i),'trunk'+str(i),'trunk'+str(i+1),.5,.54)
 # New motion at the feather ends and the distal tuft keeps the leading edge loaded.
 if k.startswith('flamingo'):
  for side in 'lr':
   n='leg_f'+side
   i=idx(n);x=np.abs(v[:,0]-P['chest'][0])
   span=max(np.max(x[weights[:,i]>.14],initial=.1*h),.1*h)
   rem=weights[:,i]*np.clip((x/span-.58)*1.9,0,.80)
   if rem.max()<.002:continue
   weights[:,i]-=rem
   sig=1 if side=='l' else -1
   from solve import qmul,rot
   roll=A[:,i,5];q=qmul(A[:,i,3:],rot(0,roll*15,-roll*sig*6))
   joint('Primaries'+side.upper(),n,n,.5,rem,orient=q)
 if 'tail4' in P and not k.startswith('tortoise'):support('TailFan','tail3','tail4',.62,.61)
 if k.startswith('meerkat'):
  for s in 'LR':support('Wrist'+s,'leg_f'+s.lower(),'Forearm'+s,.7,.46)
 A=np.concatenate([A,np.stack(more,axis=1)],axis=1)
 for sl in slices.values():
  q=A[sl,:,3:]
  q[1:]*=np.cumprod(np.where((q[1:]*q[:-1]).sum(2,keepdims=True)<0,-1.,1.),axis=0)
 original=W.copy()
 W=top4(np.maximum(0,np.column_stack([weights]+paint)))
 # Use the baseline weights if a corrective bulge would push the surface below a planted paw.
 from smooth import mat
 changed=np.where((W[:,len(names):].sum(1)>.000001))[0]
 if len(changed):
  R=mat(A[:,:,3:].astype('f'))[:,:,2,:]
  t=A[:,:,2]-np.einsum('tji,ji->tj',R,np.array(list(P.values()),'f'))
  rows=np.concatenate([R,t[:,:,None]],axis=2).reshape(len(A),-1).astype('f')
  points=(W[changed,:,None]*np.column_stack([v[changed],np.ones(len(changed))])[:,None,:]).astype('f').reshape(len(changed),-1)
  for i in range(0,len(changed),200):
   ids=changed[i:i+200][(rows@points[i:i+200].T).min(axis=0)<-.00002*h]
   W[ids]=0;W[ids,:len(names)]=original[ids]
 return P,par,A,W

def rings(k,v,W,P,A,limit=None):
 # Split the longest facets across the carpal and stifle folds, preserving original UV charts.
 a=np.load(ROOT/k/'orig.npz')['a'].astype(int)
 h=P['leg_bl'][2];names=list(P)
 step=.125 if k.startswith(('cheetah','jackal','flamingo','giraffe')) else .155
 idx=[i for i,n in enumerate(names) if n.startswith(('lower_','leg_','foot_','Hock_','Wrist_','Carpal_','KneePad_'))]
 mask=(W[:,idx].sum(1)>.50)&(v[:,2]<h*.93)&(v[:,2]>h*.065)
 edges=np.unique(np.sort(np.stack((a.ravel(),a[:,[1,2,0]].ravel()),axis=1),axis=1),axis=0)
 edges=edges[mask[edges].sum(1)>0]
 i,j=edges.T
 big=(abs(v[i,2]-v[j,2])>h*step)&(abs(W[i]-W[j]).sum(1)>.34)
 choices=edges[big] if limit is None else limit
 vid={};selected=[];orig=[];new=[]
 for i,j in choices:
  if len(vid)>650:break
  vid[(i,j)]=vid[(j,i)]=len(v)+len(selected);selected.append((int(i),int(j)))
 if not selected:
  np.savez(ROOT/k/'skin.npz',x=v,a=a,src=np.arange(len(a)),edges=np.empty((0,2),int))
  return W
 for src,(u,f,t) in enumerate(a):
  mids=[vid.get((u,f)),vid.get((f,t)),vid.get((t,u))]
  count=sum(m is not None for m in mids)
  if not count:
   new.append((u,f,t));orig.append(src);continue
  if count==3:
   i,j,r=mids
   new.extend([(u,i,r),(i,f,j),(r,j,t),(i,j,r)])
  else:
   while mids[0] is None or (count==2 and mids[1] is None):
    u,f,t=f,t,u;mids=mids[1:]+mids[:1]
   i,j,_=mids
   if count==1:new.extend([(u,i,t),(i,f,t)])
   else:new.extend([(u,i,t),(i,j,t),(i,f,j)])
  orig.extend([src]*(count+1))
 selected=np.array(selected,int)
 pts=v[selected].mean(1)
 mid=W[selected].mean(1)
 # Carry the bend through the centre of the inserted ring.
 for name in names:
  if not name.startswith(('KneePad_','Carpal_')):continue
  d=name[-2:]
  left,right=('leg_'+d,'lower_'+d) if name.startswith('Knee') else ('lower_'+d,('Wrist_' if d[0]=='f' else 'Hock_')+d)
  a1,b1=names.index(left),names.index(right)
  pull=np.minimum(mid[:,a1],mid[:,b1])*.26
  mid[:,a1]-=pull;mid[:,b1]-=pull;mid[:,names.index(name)]+=2*pull
 mid=top4(mid)
 # Reject new edges whose interpolated skin drags a corner through its neighbours.
 from smooth import mat
 merged=np.vstack([v,pts]);allweights=np.vstack([W,mid])
 tr=mat(A[::8,:,3:].astype('f'))
 t=A[::8,:,:3].astype('f')-np.einsum('fbij,bj->fbi',tr,np.array(list(P.values()),'f'))
 rows=np.concatenate((tr,t[:,:,:,None]),axis=3).transpose(0,2,1,3).reshape(-1,len(P)*4)
 def predict(ids):
  q=merged[ids]
  g=allweights[ids]
  buf=(g[:,:,None]*np.column_stack((q,np.ones(len(q))))[:,None,:]).astype('f')
  return (rows@buf.reshape(len(q),-1).T).reshape(len(tr),3,len(q))
 new=np.asarray(new)
 affected=new[(new>=len(v)).any(1)]
 vertices,ind=np.unique(affected,return_inverse=True)
 xyz=predict(vertices)
 u,y,z=ind.reshape(-1,3).T
 origN=np.cross(merged[affected[:,1]]-merged[affected[:,0]],merged[affected[:,2]]-merged[affected[:,0]])
 avg=allweights[affected].mean(1).astype('f')
 rotation=(tr.transpose(0,2,3,1).reshape(-1,len(P))@avg.T).reshape(len(tr),3,3,-1)
 ns=np.einsum('fijt,tj->fit',rotation,origN)
 test=np.zeros(len(selected),bool)
 bad=np.zeros(len(affected),bool)
 for i in range(0,len(tr),80):
  window=xyz[i:i+80]
  normals=np.cross(window[:,:,y]-window[:,:,u],window[:,:,z]-window[:,:,u],axis=1)
  bad|=np.min((normals*ns[i:i+80]).sum(1),axis=0)<.16*(origN**2).sum(1)
 reject=affected[bad].ravel()-len(v)
 test[reject[reject>=0]]=True
 verts=vertices>=len(v)
 test[vertices[verts]-len(v)]|=xyz[:,2,verts].min(axis=0)<-h*.00003
 if limit is None:
  # Sweep the inserted surface at the complete action cadence for floor contacts.
  R=mat(A[:,:,3:].astype('f'))[:,:,2,:]
  t=A[:,:,2]-np.einsum('tbi,bi->tb',R,np.array(list(P.values()),'f'))
  mat_z=np.concatenate([R,t[:,:,None]],axis=2).reshape(len(A),-1).astype('f')
  pos=(mid[:,:,None]*np.column_stack([pts,np.ones(len(pts))])[:,None,:]).astype('f')
  test|=(mat_z@pos.reshape(len(pts),-1).T).min(axis=0)<-.00002*h
 if test.any():return rings(k,v,W,P,A,selected[~test])
 np.savez(ROOT/k/'skin.npz',x=np.vstack([v,pts]),a=np.array(new),src=np.array(orig),edges=selected)
 return np.vstack([W,mid])

def hydra_fit():
 from skin import ease
 d=ROOT/'hydra'
 src=json.load(open(d/'orig.json'));local=json.load(open(d/'par.json'))
 mesh=np.load(d/'orig.npz')
 verts=mesh['x'];groups=mesh['n'].tolist();old=mesh['w']
 x,y,z=verts.T
 P={};par={}
 def add(n,xyz,parent):
  P[n]=np.array(xyz,dtype=float)
  if parent:par[n]=parent
 for n in ('root','body','spine','chest'):add(n,src[n],local[n])
 for prefix in ('','l','r'):
  for part in ('neck1','neck2','neck3','head'):
   n=prefix+part;add(n,src[n],local[n])
  q=P[prefix+'head']
  add(prefix+'Jaw',q+[0,-.5,-.26 if prefix=='r' else 0.],prefix+'head')
 for name in ('tail','tail2','tail3','tail4','tail5','tail6','tail7'):
  add(name,src[name],local[name])
 add('Crest',P['head']+[0,.24,.65],'head')
 for s,sig in [('L',1),('R',-1)]:
  add('Rib'+s,P['spine']+[1.09*sig,0,0],'spine')
  add('Ear'+s,P['head']+[.72*sig,.1,.65],'head')
 for side in ('fl','fr','bl','br'):
  front=side[0]=='f';leg='leg_'+side;low='lower_'+side;foot='foot_'+side;hinge=('Wrist_' if front else 'Hock_')+side
  add('Blade_'+side,np.array(src[leg])+[0,0,.31],local[leg])
  add(leg,src[leg],'Blade_'+side)
  add(low,src[low],leg);add(hinge,P[low]*.43+np.array(src[foot])*.57+[0,-.045 if front else .14,0],low)
  add(foot,src[foot],hinge);add('Toe_'+side,P[foot]+[0,-.42,-.16],foot)
 W=np.zeros((len(x),len(P)))
 i=list(P).index
 for j,n in enumerate(groups):W[:,i(n)]=old[:,j]
 for suf in ('fl','fr','bl','br'):
  pre='Wrist_' if suf[0]=='f' else 'Hock_'
  a,m,f,blade,heel,toe=[i(p+suf) for p in ('leg_','lower_','foot_','Blade_',pre,'Toe_')]
  amount=W[:,[a,m,f]].sum(1)
  padlock=ease(z,1.12,.47)*(amount>.62)
  W*=(1.-padlock[:,None])
  amount+=padlock*(1.-amount)
  pad=ease(z,.94,.55);claw=pad*ease(y,P['foot_'+suf][1]-.11,P['foot_'+suf][1]-.65)
  up=ease(z,1.02,2.01);shoulder=ease(z,2.02,3.2)*.55
  wrist=(1-pad)*ease(z,1.45,.91)
  for col,w in zip([a,m,f,blade,heel,toe],[up*(1-shoulder),np.maximum(0,1-up-wrist-pad),pad-claw,up*shoulder,wrist,claw]): W[:,col]=w*amount
 for pref in ('','l','r'):
  n=pref+'head';q=P[n];a=i(n);j=i(pref+'Jaw')
  amount=W[:,a]*ease(y,q[1]-.33,q[1]-1.3)*(ease(z,q[2]-.16,q[2]-.86) if pref=='r' else ease(z,q[2]+.45,q[2]-.03))*.78
  W[:,a]-=amount;W[:,j]+=amount
 for s,sig in [('L',1),('R',-1)]:
  strength=W[:,i('spine')]*ease(x*sig,.5,1.6)*.32
  W[:,i('spine')]-=strength;W[:,i('Rib'+s)]+=strength
  crest=W[:,i('head')]*ease(z,P['head'][2]+.76,P['head'][2]+1.88)*.35*(sig*x>0)
  W[:,i('head')]-=crest
  W[:,i('Ear'+s)]+=crest*.54;W[:,i('Crest')]+=crest*.46
 W[W.sum(1)<.01,i('body')]=1
 return P,par,top4(W)
