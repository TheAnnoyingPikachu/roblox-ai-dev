"""Elephant bind weights, in original vertex order. No geometry edits.

Only complete Blender-space coordinates are used to seed regions. Small bevels
on the welded body share an anchor across each plane change, so quantization
does not produce ragged seams on the original faceted mesh.
"""
import numpy as np,json
from pathlib import Path
D='work/elephant/'
o=np.load(D+'orig.npz')
v=o['x'];a=o['a']
guide=json.load(open(D+'guide.json'))
joints=[r[0] for r in guide['bind']]
idOf={n:i for i,n in enumerate(joints)}
P={n:np.array([-x,z,y]) for n,x,y,z in guide['bind']}
X,Y,Z=v.T
u=X-P['body'][0];l=abs(u)
par=list(range(len(v)))
def root(i):
 while par[i]!=i:par[i]=par[par[i]];i=par[i]
 return i
for x,y,z in a:
 i,j,k=root(x),root(y),root(z)
 par[j]=i;par[k]=i
cl=np.array(list(map(root,range(len(v)))))

edge=np.unique(np.sort(np.concatenate([a[:,k] for k in ((0,1),(1,2),(0,2))]),axis=1),axis=0)
main=cl==7571
eyes=np.isin(cl,[7558,7499])
nails={'fl':(7231,6802,7539),'fr':(7517,7184,7100),'bl':(7560,7210),'br':(7171,7407)}
limbs={};pads={}
for n,g in nails.items():
 fore=n[0]=='f'
 leg=(Y>-2.92)&(Y<.7) if fore else (Y>3.53)&(Y<7.)
 side=u>0 if n[1]=='l' else u<0
 limbs[n]=np.isin(cl,g)|(main&leg&side&((Z<3.4)|((l>.72)&(Z<6.08))))
 pads[n]=limbs[n]&(Z<1.5)
assert np.all(main|eyes|np.isin(cl,list(sum(nails.values(),()))))
# Partition bevels by the short surface edges. Preserve hard boundaries between islands.
par[:]=range(len(v))
for i,j in edge[np.linalg.norm(v[edge[:,0]]-v[edge[:,1]],axis=1)<.102]:
 par[root(i)]=root(j)
bevel=np.array(list(map(root,range(len(v)))))
# The one zero-area original face remains collinear under every pose.
bevel[bevel==bevel[6239]]=bevel[6679]
seeds=np.unique(bevel)
anchor=np.array([np.bincount(bevel,weights=t,minlength=len(v)) for t in v.T]).T/np.maximum(1,np.bincount(bevel,minlength=len(v)))[:,None]
def ss(x):
 a=min(1,max(0,x));return a*a*(3-2*a)
def ramp(x,l,r):return ss((x-l)/(r-l))
def blend(t,k):
 return {n:u*k for n,u in t.items()}
def add(t,x):
 for k,a in x.items():t[k]=t.get(k,0)+a
 return t

def mix(a,b,s):
 return add(blend(a,1-s),blend(b,s))
def cubic(keys,r):
 i=int(np.floor(r));q=r-i
 t={}
 for j,w in enumerate(((1-q)**3,4-6*q*q+3*q**3,1+3*q+3*q*q-3*q**3,q**3-0.),i-1):
  k=keys[min(len(keys)-1,max(0,j))]
  t[k]=t.get(k,0.)+w/6
 return t
def lineparam(q,pts):
 vec=np.diff(pts,axis=0)
 at=np.sum((q-pts[:-1])*vec,axis=1)/np.sum(vec*vec,axis=1)
 at=np.clip(at,0,1)
 d2=np.sum((q-pts[:-1]-at[:,None]*vec)**2,axis=1)
 i=np.argmin(d2)
 return i+at[i]
shaft=['head','trunk1','TrunkA','trunk2','TrunkB','trunk3','TrunkC','trunk4','TrunkD','TrunkTip']
arc=np.array([[-6.2,7.37]]+[list(P[j][1:]) for j in shaft[1:]]+[[-5.43,2.55]])
trunk=main&(l<1.04)&(Y<-5.08)&((Z<6.32)|((Y<-5.66)&(Z<7.22)))
tusks=main&(l>1.04)&(Y<-5.72)&(Z<7.04)
ears=main&(l>2.45)&((Y<-2.48)|((Y<-2.11)&(l>3.4)))&(Z>5.51)
tail=main&(Y>7.07)
def axial(d,y,z,s):
 keys=['head','Atlas','neck1','chest','Thorax','spine','Lumbar','body']
 q=np.interp(y,[-4.68,-3.45,-2.3,.15,1.76,3.17,4.56,5.94],np.arange(len(keys)))
 # Head and tail poles clamp earlier than the transition to the spine.
 if y<-4.68:q=max(-1.,(y+4.68)*2.7)
 if y>5.94:q=7+min(1.,y-5.94)
 t=cubic(keys,q)
 r=.42*ramp(d,1.05,2.95)*ramp(y,-.04,1.55)*ramp(y,4.13,2.12)
 if r>0:t=mix(t,{'Rib'+s:1},r)
 return t
def limbweight(n,x,y,z):
 fore=n[0]=='f'
 d=y-P['foot_'+n][1]
 toe=.65*ramp(d,-.22,-.77);heel=.65*ramp(d,.03,.82)
 pad={'Toe_'+n:toe,'Cuff_'+n:heel,'foot_'+n:1-toe-heel}
 # Top of the nail caps and leading plane of each foot stay on the same carrier.
 if z<1.36:return pad
 ankle=('Wrist_' if fore else 'Hock_')+n
 rise=ramp(z,1.36,2.15 if fore else 2.03)
 shin=ramp(z,1.60 if fore else 1.32,3.08 if fore else 2.73)
 if rise<1:return mix(pad,{ankle:1},rise)
 knee=ramp(z,2.70 if fore else 2.50,4.87 if fore else 4.55)
 return {ankle:1-shin,'lower_'+n:shin*(1-knee),'leg_'+n:shin*knee}
def seed(i):
 x,y,z=anchor[i]
 x-=P['body'][0];d=abs(x);s='L' if x>0 else 'R';leg=('f' if y<1.65 else 'b')+s.lower()
 if eyes[i]:return {'head':1}
 if not main[i]:return {'Toe_'+leg:.65,'foot_'+leg:.35}
 if y<-5.07 and d<1.04 and (z<6.3 or (z<7.23 and y<-5.66)):
  # Curve along the curled trunk, from the forehead to the open tip.
  coord=lineparam(np.array([y,z]),arc)
  if z<2.55 and y>-5.96:coord=max(8.45+1.65*(z-1.55),coord)
  if coord>9:coord=9+min((coord-9)*2.1,1.)
  if z>=2.28 and y>-5.96 and z<2.6:return {shaft[-1]:1}
  t=cubic(shaft,coord-.35)
  return mix(t,{"head":1.},ramp(z,6.05,6.76)*ramp(y,-7.33,-6.14))
 if d>1.04 and y<-5.72 and z<7.04:return {'Tusk'+s:1}
 if y>7.08:
  r=lineparam(np.array([y,z]),np.array([[6.92,7.52],[7.57,7.14],[8.05,6.86],[9.21,5.54],[9.42,3.79],[9.6,2.26]]))
  return cubic(['body','tail','tail2','tail3','tail4'],r-.33)
 if y<-4.5:
  if z>=8.05 and z<=9.64:return {'head':1}
  jaw=.86*ramp(y,-4.35,-4.96)*ramp(y,-5.65,-5.21)*ramp(z,6.83,6.41)*ramp(d,1.48,.74)
  m=.22*ramp(y,-5.42,-6.36)*ramp(z,8.21,7.25)*ramp(z,6.43,6.98)
  c=.24*ramp(z,9.74,10.69)
  return {'Jaw':jaw,'Muzzle':m,'Crest':c,'head':1.-jaw-m-c}
 torso=axial(d,y,z,s)
 if ears[i]:
  root=ramp(d,2.02,3.88)
  tip=ramp(d,3.53,6.32)
  return mix({'head':1},{'ear_'+s.lower():1-tip,'Ear'+s:tip},root)
 if y<-2.71:
  f=ramp(y,-2.69,-3.88)*ramp(z,5.4,7.3)
  crest=.24*ramp(z,9.74,10.69)
  bib=.35*ramp(d,1.69,.49)*ramp(z,6.18,4.65)*ramp(y,-2.72,-3.28)
  ruff=.24*ramp(d,.95,2.09)*ramp(z,5.2,7.2)*ramp(z,9.3,8.0)*ramp(y,-2.72,-3.26)*ramp(y,-4.36,-3.59)
  return mix(mix(torso,{'head':1.-crest,'Crest':crest},f),{'Bib':bib/(bib+ruff) if bib else 0.,'Ruff'+s:ruff/(bib+ruff) if ruff else 0.},bib+ruff)
 if z>7.8:return torso
 if y<.94:
  scap=ramp(d,.33,1.62)*ramp(y,1.,-.28)*ramp(y,-2.7,-1.86)
  torso=mix(torso,{'Blade'+s:.405,'Scapula'+s:.595},.72*scap*ramp(z,7.82,5.84))
  limb=ramp(d,.28,1.27)*ramp(y,.80,-.27)*ramp(y,-2.75,-1.81)*ramp(z,6.52,3.47)
  if z<3.45:limb=1.
 elif 3.36<y<7.07:
  limb=ramp(d,.12,1.14)*ramp(y,2.98,4.30)*ramp(z,6.48,3.36)
  if z<3.45:limb=1.
 else:return torso
 return mix(torso,limbweight(leg,x,y,z),limb)
def rounded(w):
 out=np.zeros_like(w)
 for j,row in enumerate(w):
  I=np.argsort(-row)[:4];raw=np.maximum(row[I],0.);raw/=raw.sum()
  r=np.rint(raw*255.);r[0]+=255-r.sum();out[j,I]=r/255.
 return out
def start():
 out=np.zeros((len(v),len(joints)))
 for i in seeds:
  for n,t in seed(i).items():out[i,idOf[n]]=t
 return rounded(out[bevel])
def publish(w):
 out=rounded(w)
 assert np.min(out)>=0 and np.max(abs(out.sum(1)-1))<1e-7 and (out>0).sum(1).max()<=4
 assert out[:,[idOf['BrowL'],idOf['BrowR']]].sum()==0.
 np.save(D+'weights.npy',out)
 print(out.shape,{n:int(k.sum()) for n,k in pads.items()},dict(zip(joints,map(int,(out>0).sum(0)))))
if __name__=='__main__':
 base=start()
 if Path(D+'polish.json').is_file():
  for tag,row in json.load(open(D+'polish.json')).items():
   i=int(tag);base[i]=0.
   for n,t in row.items():base[i,idOf[n]]=t/255.
 publish(base)
