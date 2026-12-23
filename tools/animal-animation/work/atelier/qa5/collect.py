from pathlib import Path
import sys,os,shutil,json
for l in ('OPENBLAS_NUM_THREADS','MKL_NUM_THREADS','OMP_NUM_THREADS'):os.environ[l]='1'
D=Path('work/atelier');Q=D/'qa5';sys.path[:0]=[str(Q),str(D),'work/atlas']
import candidates,numpy as np
def collect(k):
 d=D/k;out=Q/k;out.mkdir(exist_ok=True)
 for f in ['skin.npz','orig.npz','orig.json','par.json','rig.json']:
  if not (out/f).exists():shutil.copyfile(d/f,out/f)
 g=json.loads((d/'rig.json').read_text())
 with np.load(d/'poses.npz') as z,np.load(d/'skin.npz') as m:
  r=candidates.check(k,g,z,m,1)
  assert r['warnings']==json.load(open(d/'scan.json'))['warnings']
  np.savez(out/'trouble.npz',**candidates.hits)
  print(k,len(candidates.hits['ids']),flush=True)
if __name__=='__main__':
 for k in sys.argv[1:]:collect(k)