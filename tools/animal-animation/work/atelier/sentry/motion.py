from forge import *
from score import score
sys.path[:0]=[str(D),str(D/'mkfeet'),str(D.parent/'atlas')]
from solve import apply,qmul,rot,unit
from densify import densify
def run():
 X,A,mask=geometry()
 oldp=np.array(list(p.values()))
 raw=dict(z)
 for patch in ['mkface','mkfeet']:
  t=np.load(D/patch/'changes.npz');assert t['names'].tolist()==ns
  raw['weights'][t['rows']]=t['updated']
 np.savez(q/'patch.npz',weights=raw['weights'])
 if 'fast' not in sys.argv:raw=densify(raw,g,m['x'])
 names=rig();W=paint(X,A,mask)
 I=names.index;P=np.array(list(p.values()))
 out={'weights':W}
 for key in g['clips']:
  base=raw[key].astype('d')
  arr=np.zeros((len(base),len(names),7),'d')
  arr[:,[I(n) for n in ns]]=base
  arr[:,I('Jaw'),:3]+=apply(arr[:,I('head'),3:],P[I('Jaw')]-oldp[ns.index('Jaw')])
  times=np.linspace(0.,100.,len(arr))
  for sign,h in [(1,'L'),(-1,'R')]:
   up='leg_f'+h.lower();fore='Forearm'+h;wrist='Wrist'+h;palm='Palm'+h;end='Tips'+h
   scap='Scapula'+h
   a,b,c,r,s,u,twist=score(key,sign,times,g).T
   zero=arr[:,I('chest'),3:]
   def fk(n,q):
    i=I(n);j=I(parents[n])
    arr[:,i,:3]=arr[:,j,:3]+apply(arr[:,j,3:],P[i]-P[j])
    arr[:,i,3:]=q
   reach=smooth((a-24)/64)
   # Engaged shoulder slides around the ribs. Both ends of each skeletal link remain coincident.
   fk(scap,qmul(zero,rot(2*reach,sign*-6*reach,-sign*11*reach)))
   def aim(n,v,angle,lat,twist=0.):
    x,y,z=P[I(v)]-P[I(n)]
    r=np.rad2deg(np.arctan2(-y,-z))
    l=np.rad2deg(np.arctan2(-x,np.hypot(y,z)))
    Q=qmul(rot(angle),rot(0,-sign*lat))
    q=qmul(Q,qmul(rot(0,0,sign*twist),qmul(rot(0,-l),rot(-r))))
    q=qmul(zero,q);fk(n,q);return q
   shoulder=aim(up,fore,a,r)
   elbow=aim(fore,wrist,b,s)
   hand=aim(wrist,palm,c,u,twist)
   fk(palm,hand);fk(end,hand)
   fk('Sleeve'+h,unit(.45*zero+.55*shoulder))
   fk('Elbow'+h,unit(shoulder+elbow))
   fk('Carpus'+h,unit(elbow+hand))
  assert np.isfinite(arr).all() and abs(np.linalg.norm(arr[:,:,3:],axis=-1)-1.).max()<1e-4
  out[key]=arr.astype('f');out['blink_'+key]=raw['blink_'+key]
 np.savez(dest/'poses.npz',**out)
 (dest/'rig.json').write_text(json.dumps(g,indent=1))
 print('B',len(names),sum(len(out[k]) for k in g['clips']),flush=True)
if __name__=='__main__':run()
