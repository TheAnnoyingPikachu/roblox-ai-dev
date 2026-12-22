import sys,os,json,time,traceback
from pathlib import Path
P=Path("work/atlas").resolve()
sys.path.insert(0,str(P))
import numpy as np,solve,pack,check
for k in sys.argv[1:]:
 if k.startswith('--'): continue
 try:
  d=P/k
  if '--reuse' not in sys.argv:
   solve.solve(k)
   g=json.loads((d/'rig.json').read_text())
   with np.load(d/'poses.npz') as cache,np.load(d/'orig.npz') as orig:
    report=check.check(k,g,cache,orig,9)
   (d/'checks.json').write_text(json.dumps(report,indent=1,allow_nan=False))
   check.summary(report)
   pack.pack(k)
  print('PREPPED',k,flush=True)
 except Exception:
  traceback.print_exc()
  print('FAILED',k,flush=True)
