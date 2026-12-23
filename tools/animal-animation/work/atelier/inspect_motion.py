import os,sys,json
from pathlib import Path
D=Path('work/atelier')
sys.path.insert(0,str(D.resolve()))
sys.path.append(str(Path('work/atlas').resolve()))
os.environ['OPENBLAS_NUM_THREADS']='1'
import numpy as np,check
for k in sys.argv[1:]:
 d=D/k
 rig=json.loads((d/'rig.json').read_text())
 with np.load(d/'poses.npz') as f,np.load(d/'skin.npz') as src:
  report=check.check('rhino' if k=='hydra' else k,rig,f,src,1)
  report['animal']=k
  (d/'scan.json').write_text(json.dumps(report,indent=1,allow_nan=False))
  check.summary(report)
