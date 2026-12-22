import numpy as np,json
from pathlib import Path
D='work/jackal/'
o=np.load(D+'split.npz');v=o['x'];a=o['a'];cl=o['cl']
guide=json.load(open(D+'guide.json'))
joints=[r[0] for r in guide['bind']][:53]
idOf={n:i for i,n in enumerate(joints)}
P={n:np.array([-x,z,y]) for n,x,y,z in guide['bind']}
X,Y,Z=v.T
# Split file preserves component ids. Ankle rings are new interpolated mesh vertices.
foreL,foreR,hind,barrel,face,fur,earL=6653,6278,6803,6688,6724,6722,6659
limbs={'fl':cl==foreL,'fr':cl==foreR,'bl':(cl==hind)&(X>0),'br':(cl==hind)&(X<0)}
pads={n:s&(Z<.49) for n,s in limbs.items()}
def ss(x):
 a=min(1,max(0,x));return a*a*(3-2*a)
def ramp(x,l,r):return ss((x-l)/(r-l))
def blend(t,k):
 return {n:u*k for n,u in t.items()}
def add(t,x):
 for k,a in x.items():t[k]=t.get(k,0)+a
 return t
# Left ear is separate geometry. Its mirrored form identifies the opposite welded ear.
earid=np.zeros(len(v),bool)
I=np.where((cl==face)&(X<-.043)&(Z>3.77))[0]
diff=v[I,None]-v[cl==earL][None]*[-1.,1.,1.]
earid[I]=(np.min(np.sum(diff**2,axis=2),axis=1)<.036**2)|(Z[I]>4.39)
def axial(x,y,z):
 a=ramp(y,-.05,.81);b=ramp(y,-.60,.41);c=ramp(y,-.99,-.09);d=ramp(y,-1.62,-.43)
 t={'chest':1.-d,'Thorax':d*(1.-c),'spine':d*c*(1.-b),'Lumbar':d*c*b*(1.-a),'body':d*c*b*a}
 r=.39*ramp(abs(x),.12,.41)*ramp(y,-1.61,-1.11)*ramp(y,.16,-.48)
 t=blend(t,1-r);t['RibL' if x>0 else 'RibR']=r
 return t
def weights(i):
 x,y,z=v[i];c=cl[i]
 if c==earL or earid[i]:
  t=ramp(z,3.93,4.53)*max(ramp(z,4.35,4.67),ramp(abs(x),.21,.49))
  return {'head':1.-t,('EarL' if c==earL else 'EarR'):t}
 if c in [6668,4456]:return {'head':1.}
 if c==face:
  # Low jaw swings from the hinge. The eye surround stays rigid on the skull.
  if y<-2.765:
   line=3.427+.125*max(0.,y+3.33)
   j=.81*ramp(line-z,-.15,.146)*ramp(y,-2.77,-3.21)
   m=.26*ramp(y,-3.02,-3.6)*ramp(z,3.465,3.68)
   return {'head':1.-j-m,'Jaw':j,'Muzzle':m}
  # Collar fibers run from breastplate to scruff. Keep the cheek line on the skull.
  t=ramp(z,2.47,3.41);h=max(ramp(z,3.06,3.60),ramp(y,-2.16,-2.765))
  if z>3.59:
   lift=.20*ramp(z,4.12,4.36)*ramp(abs(x),.35,.1)*ramp(y,-2.59,-2.18)
   return {'head':1.-lift,'Crest':lift}
  r=.31*ramp(abs(x),.17,.58)
  b=.70*ramp(y,-1.9,-2.55)
  return {'head':h,'Atlas':(1-h)*t*(1-r),'RuffL' if x>0 else 'RuffR':(1-h)*t*r,'Bib':(1-h)*(1-t)*b,'neck1':(1-h)*(1-t)*(1-b)}
 if c==barrel:
  return axial(x,y,z)
 if c==fur or (c==hind and y>1.33):
  d=ramp(y,.83,1.56) if c==fur else ramp(y,1.33,1.85)
  t=ramp(y,1.22,2.22);k=ramp(y,1.84,2.81);l=ramp(y,2.33,3.32)
  return {'body':1.-d,'tail':d*(1.-t),'tail2':d*t*(1.-k),'tail3':d*t*k*(1.-l),'tail4':d*t*k*l}
 assert c in [foreL,foreR,hind],(i,c)
 f=c!=hind;s='L' if x>0 else 'R'
 leg=('f' if f else 'b')+s.lower()
 if z<.49:
  t=.82*ramp(P['foot_'+leg][1]-y,.054,.32)*ramp(z,.455,.21)
  heel=.64*ramp(y-P['foot_'+leg][1],-.04,.28)
  return {'foot_'+leg:1.-t-heel,'Cuff_'+leg:heel,'Toe_'+leg:t}
 k=ramp(z,.53,1.21);l=ramp(z,.93,1.98 if f else 1.88)
 if f:
  scap=ramp(z,1.80,3.08)
  top={'leg_'+leg:1.-scap,'Scapula'+s:.46*scap,'Blade'+s:.31*scap,'chest':.23*scap}
 else:
  thigh=ramp(z,2.79,1.81)*max(ramp(abs(x),.065,.43),ramp(z,2.03,1.64))
  top=blend(axial(x,y,z),1.-thigh);top['leg_'+leg]=thigh
 low={('Wrist_' if f else 'Hock_')+leg:1.-k,'lower_'+leg:k*(1.-l)}
 return add(low,blend(top,k*l))
def rounded(w):
 out=np.zeros_like(w)
 for j,row in enumerate(w):
  I=np.argsort(-row)[:4];raw=np.maximum(row[I],0.);raw/=raw.sum()
  r=np.rint(raw*255.);r[0]+=255-r.sum();out[j,I]=r/255.
 return out
def start():
 out=np.zeros((len(v),len(joints)))
 for i in range(len(v)):
  for n,t in weights(i).items():out[i,idOf[n]]=t
 return rounded(out)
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
