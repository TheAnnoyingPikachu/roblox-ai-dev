import bpy as b,traceback,sys
from pathlib import Path
sys.path.insert(0,str(Path('work/atelier').resolve()))
import studio
for k in sys.argv[sys.argv.index('--')+1:]:
 try:
  studio.build(k)
  studio.verify(k)
  print("DONE",k,flush=True)
 except Exception:
  traceback.print_exc()
  print('FAILED',k,flush=True)
