from pathlib import Path
import os,sys,shutil,json
for k in ['OPENBLAS_NUM_THREADS','MKL_NUM_THREADS','OMP_NUM_THREADS']:os.environ[k]='1'
import numpy as np
D=Path("work/atelier").resolve();Q=D/"earth";k="rhino_earth";src=D/k
sys.path[:0]=[str(Q),str(D/"qa5"),str(D),"work/atlas"]
import candidates,check
def prep(name):
 d=Q/name/k;d.mkdir(parents=True,exist_ok=True)
 for f in ['orig.npz','orig.json','par.json','rig.json']:shutil.copyfile(src/f,d/f)
 with np.load(src/'orig.npz') as z:
  x=z['x'];a=z['a']
 np.savez(d/'skin.npz',x=x,a=a,edges=np.empty((0,2),int),src=np.arange(len(a)))
 return d
def scan(d):
 g=json.loads((d/'rig.json').read_text())
 with np.load(d/'poses.npz') as z,np.load(d/'skin.npz') as m:
  r=candidates.check(k,g,z,m,1)
  np.savez(d/'trouble.npz',**candidates.hits)
  print(k,len(candidates.hits['ids']),flush=True)
  (d/'scan.json').write_text(json.dumps(r,indent=1))
  check.summary(r)
  print(r['warnings'],flush=True)
if __name__=='__main__':
 d=prep("base")
 with np.load(src/'poses.npz') as p:
  np.savez(d/'poses.npz',**{n:(p[n][:7617] if n=='weights' else p[n]) for n in p.files})
 scan(d)
