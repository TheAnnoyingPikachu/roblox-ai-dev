from pathlib import Path
import sys
sys.path.insert(0,str(Path('work/atelier').resolve()))
import studio
for k in sys.argv[sys.argv.index('--')+1:]:
 studio.verify(k,dense=True)
 print('CHECKED',k,flush=True)
