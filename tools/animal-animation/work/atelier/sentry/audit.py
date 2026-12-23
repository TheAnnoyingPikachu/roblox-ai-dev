from forge import *
sys.path[:0]=[str(D/'qa5'),str(D),str(D.parent/'atlas')]
import candidates
g=json.load(open(dest/'rig.json'));z=np.load(dest/'poses.npz');m=np.load(dest/'skin.npz')
r=candidates.check(k,g,z,m,1);candidates.summary(r)
print(r['warnings'])
np.savez(q/'err.npz',**candidates.hits)
print(len(candidates.hits['ids']))
(q/'audit.json').write_text(json.dumps(r,indent=1))
