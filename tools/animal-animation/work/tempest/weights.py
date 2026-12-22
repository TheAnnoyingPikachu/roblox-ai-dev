import numpy as np,json,sys
D='work/tempest/'
o=np.load(D+'orig.npz'); v=o['x'];a=o['a'];w=o['w']; names=o['n'];p=json.load(open(D+'orig.json'))
par=list(range(len(v)))
def root(i):
 while par[i]!=i:par[i]=par[par[i]];i=par[i]
 return i
for x,y,z in a:
 i,j,k=root(x),root(y),root(z)
 par[j]=i;par[k]=i
cl=np.array(list(map(root,range(len(v)))))
cs,ns=np.unique(cl,return_counts=True)
order=cs[np.argsort(-ns)]
def show(uid):
 I=np.where(cl==uid)[0]
 s=w[I].mean(axis=0)
 return '{} {} {} / {} {}'.format(uid,len(I),v[I].mean(axis=0).round(2),np.ptp(v[I],axis=0).round(2),','.join(f'{names[i]}{round(100*s[i])}' for i in np.argsort(-s)[:3] if s[i]>.04))
from pathlib import Path
guide=json.load(open(D+'guide.json'))
joints=[r[0] for r in guide['bind']][:53]
idOf={n:i for i,n in enumerate(joints)}
P={n:np.array([-x,z,y]) for n,x,y,z in guide['bind']}
assert len(joints)==53
# Component-level ids from the actual welded Hurricane Cheetah FBX.
parts={
 'fl':(6552,7510,1691),'fr':(7817,6990,7562),
 'bl':(7696,6600,5304),'br':(7768,7886,7314)}
head=7747;eyes=(3752,7520);mane=7866;badge=(7751,7821);tail=7869;trunk=7884
def ss(x):
 a=min(1,max(0,x));return a*a*(3-2*a)
def ramp(x,l,r):return ss((x-l)/(r-l))
def blend(u,t):
 return {k:u*val for k,val in t.items()}
def weights(i):
 x,y,z=v[i];l=cl[i]
 for leg,(pad,band,stone) in parts.items():
  if l in (band,stone):return {'Cuff_'+leg:1.}
  if l==pad:
   cx,cy,cz=v[cl==pad].mean(axis=0)
   # Toe shell rolls around its own hinge, keeping the heel anchored.
   projected=cy-y+.18*(cx-x)
   t=.89*ramp(projected,.085,.62)*ramp(z,.795,.49)
   # Three nearly collinear sole vertices must have the same roll influence.
   if i in (3903,3907,951):t=.24
   return {'foot_'+leg:1.-t,'Toe_'+leg:t}
 if l in badge:return {'Bib':1.}
 if l in eyes:return {'BrowR' if l==3752 else 'BrowL':1.}
 if l==head:
  sx=.796*(x+.76)-.605*(y+5.4)
  fr=-.605*(x+.76)-.796*(y+5.4)
  side='L' if sx>0 else 'R'
  # Rigid eye-plates use dedicated blink bones. Keep the skin locked to skull.
  ear=ramp(abs(sx),.72,1.15)*ramp(z,6.5,6.85)*ramp(fr,.14,-.1)
  chin=ramp(z,5.53,5.29)*ramp(fr,.64,1.06)*ramp(abs(sx),.5,.18)
  lip=.32*ramp(fr,1.22,1.6)*ramp(z,5.42,5.65)
  return {'head':1.-ear-chin-lip,'Ear'+side:ear,'Jaw':chin,'Muzzle':lip}
 if l==tail:
  # Tail root overlaps the lumbar, tip mist is one solid unit on the distal bone.
  t0=ramp(y,.15,2.66); t1=ramp(y,2.02,3.87)
  t2=ramp(y,2.39,4.4)*.8; t3=ramp(y,3.17,5.21)*.31
  return {'body':(1-t0)*(1-t1),'tail':t0*(1-t1),'tail2':t1*(1-t2),'tail3':t1*t2*(1-t3),'tail4':t1*t2*t3}
 if l==mane:
  # Wind mantle shares the skull pivot at the cheek and flows toward the tips.
  lx=x+.35
  lfrac=ramp(lx,-1.9,1.9)
  lateral=ramp(abs(lx),.06,2.86)*.42+.19
  contact=.21*ramp(y,-3.02,-5.28)*ramp(z,4.64,6.74)
  return {'RuffL':lfrac*lateral*(1-contact),'RuffR':(1-lfrac)*lateral*(1-contact),
          'Crest':(1-lateral)*(1-contact),'head':contact}
 assert l==trunk
 # Pelvis, lumbar, thorax. Keep the underside separate from the limb shells.
 l0=ramp(y,-.94,.18)
 l1=ramp(y,-2.03,-.59)
 l2=ramp(y,-2.66,-1.41)
 l3=ramp(y,-3.37,-2.36)
 side='L' if x>-.17 else 'R'
 t={'body':l0,'Lumbar':l1*(1-l0),'spine':l2*(1-l1),'Thorax':l3*(1-l2),'chest':1-l3}
 pRib=.38*ramp(z,2.71,4.5)*ramp(abs(x),.18,.81)*ramp(y,-3.45,-2.28)*ramp(y,-.59,-1.65)
 if pRib:t=blend(1-pRib,t);t['Rib'+side]=pRib
 if y< -3.46 and z>3.91:
  neck=ramp(y,-3.5,-4.96)*ramp(z,4.,5.34)
  atlas=ramp(z,4.46,5.71);skull=ramp(z,5.2,5.91)
  t=blend(1-neck,t);t['neck1']=neck*(1-atlas);t['Atlas']=neck*atlas*(1-skull);t['head']=neck*atlas*skull
 front=y<-2.98
 leg=('f' if front else 'b')+side.lower()
 # Orthogonal falloff: inside chest, belly and central pelvis never catch an opposite limb.
 if front:
  reach=ramp(z,4.76,2.19)*ramp(y,-2.95,-3.61)
  span=ramp(x,.14,.89) if side=='L' else ramp(x,-.95,-1.57)
  limb=reach*max(span,ramp(z,2.73,2.06))
  blade=.71*ramp(z,2.3,3.99)
 else:
  reach=ramp(z,5.08,1.93)*ramp(y,-1.43,-.55)
  span=ramp(abs(x),.33,.88)
  limb=reach*max(span,ramp(z,2.97,2.12))
  blade=.66*ramp(z,2.09,4.4)
 if limb<1e-6:return t
 low=ramp(z,2.91 if front else 3.13,1.32 if front else 1.62)
 middle=ramp(z,2.19 if front else 2.52,1.08 if front else 1.3)
 cuff=ramp(z,1.62 if front else 1.86,.95 if front else 1.05)
 edge={'leg_'+leg:(1-low)*(1-blade),'lower_'+leg:low*(1-middle),
    ('Wrist_' if front else 'Hock_')+leg:middle*(1-.89*cuff),
    'Cuff_'+leg:.89*cuff*middle}
 if front:
  edge['Scapula'+side]=.67*(1-low)*blade;edge['Blade'+side]=.33*(1-low)*blade
 else:edge['body']=(1-low)*blade
 out=blend(1-limb,t)
 for k,amt in edge.items():out[k]=out.get(k,0)+limb*amt
 return out
def rounded(w):
 out=np.zeros_like(w)
 for j,row in enumerate(w):
  I=np.argsort(-row)[:4]
  raw=np.maximum(row[I],0.);raw/=raw.sum()
  r=np.rint(raw*255.)
  r[0]+=255-r.sum();out[j,I]=r/255.
 return out
def start():
 out=np.zeros((len(v),len(joints)))
 for i in range(len(v)):
  row=weights(i)
  for k,t in row.items():out[i,idOf[k]]=t
 return rounded(out)
def publish(out):
 out=rounded(out)
 assert np.min(out)>=0
 assert np.max(abs(out.sum(axis=1)-1))<1e-7
 assert (out>0).sum(axis=1).max()<=4
 for leg,(paw,cuff,stone) in parts.items():
  assert np.min(out[np.isin(cl,[cuff,stone]),idOf["Cuff_"+leg]])>.99999
 np.save(D+'weights.npy',out)
 print("HC export",out.shape,'influences',(out>0).sum(axis=1).max(),dict(zip(joints,map(int,(out>0).sum(axis=0)))))
if __name__=='__main__':
 base=start()
 np.save(D+'weights_first.npy',base)
 if Path(D+'legfix.json').is_file() and 'raw' not in sys.argv:
  for tag,pairs in json.load(open(D+'legfix.json')).items():
   i=int(tag);base[i]=0.
   for k,t in pairs.items():base[i,idOf[k]]=t/255.
 publish(base)
