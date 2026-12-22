"""Rebuild saved action banks as native Blender files. Run from tools/animal-animation."""
from pathlib import Path
import bpy, sys, json
root=Path('work/atlas').resolve()
sys.path.insert(0,str(root))
import blend, boards
queue=json.loads((root/'queue.json').read_text())
keys=queue['active']+queue['inactive']
requested=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else keys
if not requested or any(k not in keys for k in requested):raise ValueError('Select animal IDs from queue.json')
for k in requested:
 blend.build(k)
 blend.verify(k)
 boards.paper(bpy.context.scene,k)
 print('Saved study',k,flush=True)
