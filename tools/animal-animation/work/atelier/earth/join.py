from source import *
from fit import fit,quant
import fit as fitlib
d=prep("trial");out=prep("final");geo=np.load(d/'skin.npz');x=geo['x'];f=geo['a']
p=Q/'motion'/k
z=dict(np.load(p/'poses.npz'));g=json.load(open(p/'rig.json'))
W=z['weights'];names=list(g['P'])
original=W.copy()
for patch in ['face','cuff']:
 a=np.load(D/('qa5_earth_'+patch)/'changes.npz')
 W[a['rows']]=a['updated']
# Keep belly seams on the barrel. All flanks on the midline follow the ribs and backbone.
ix=np.arange(len(x))
for i in range(30):
 np.minimum.at(ix,f,ix[f[:,[1,2,0]]]);np.minimum.at(ix,f,ix[f[:,[2,0,1]]]);ix=ix[ix]
for n in [8757,6601,3629,13700,13753]:
 ids=f[n];print(n,ix[ids],ids.tolist(),x[ids].round(2).tolist(),flush=True)
def paint(index,**mapping):
 W[index]=0
 for n,v in mapping.items():W[index,names.index(n)]=v
# An isolated belly point had 75% front wrist weight, causing a spur on the floor.
paint(3690,spine=.41,chest=.42,Withers=.13,RibL=.04)
for v in (997,998,7597):paint(v,chest=.806,neck1=.194)

W[:]=quant(W)
print('changes',np.sum(np.any(abs(W-original)>1e-7,axis=1)),flush=True)
np.savez(d/'poses.npz',**z)
for target in [d,out]:shutil.copyfile(p/'rig.json',target/'rig.json')
scan(d)
fitlib.D=d.parent;fitlib.Q=out.parent
if len(np.load(d/'trouble.npz')['ids']):
 shutil.copyfile(d/'trouble.npz',out/'trouble.npz')
 fitlib.fit(k)
else:shutil.copyfile(d/'poses.npz',out/'poses.npz')
scan(out)
