from pathlib import Path
import os,sys,json,traceback
import solve
sys.path.append(str(Path('work/atlas').resolve()))
import numpy as np,check
D=Path('work/atelier')
for k in sys.argv[1:]:
 if k.startswith('--'):continue
 try:
  solve.solve(k)
  p=D/k
  g=json.loads((p/'rig.json').read_text())
  with np.load(p/'poses.npz') as cache,np.load(p/'skin.npz') as orig:
   r=check.check('rhino' if k=='hydra' else k,g,cache,orig,6);r['animal']=k
  (p/'checks.json').write_text(json.dumps(r,indent=1,allow_nan=False))
  check.summary(r)
  print('READY',k,flush=True)
 except Exception:
  traceback.print_exc();print('FAILED',k,flush=True)