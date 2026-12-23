from pathlib import Path
from zipfile import ZipFile,ZIP_DEFLATED
import json
from io import BytesIO
doc=Path("outputs/Creature_Sources.zip")
old=next(ri for ri in json.load(open('work/atelier/receiptReview.json',encoding='utf8')) if ri['file_name']==doc.name)
assert doc.stat().st_size==old['file_size_bytes']
assert Path(str(doc)+':user.library-file-id').read_text('utf-8')==old['library_file_id']
for f in old['xattrs']:
 assert Path(str(doc)+':'+f['name']).read_text('utf-8')==f['value']
new=BytesIO()
with ZipFile(doc) as r,ZipFile(new,'w',compression=ZIP_DEFLATED,compresslevel=4) as w:
 for file in r.namelist():
  chunk=r.read(file)
  if file=='README.txt':
   assert b'prep.py rhino_crystal' in chunk
   chunk=chunk.replace(b'prep.py rhino_crystal',b'prep.py --smooth rhino_crystal').replace(b'Bake writes a new Blender file',b'Use --smooth on the preparation command to repeat the final weighting\nand limb support pass. Skipping it produces a rough draft.\n\nBake writes a new Blender file')
  w.writestr(file,chunk)
with ZipFile(new) as v:
 assert v.testzip() is None and b'--smooth rhino_crystal' in v.read('README.txt')
 assert len(v.namelist())==540
with doc.open('r+b') as h:
 h.write(new.getvalue());h.truncate()
assert Path(str(doc)+':user.library-file-id').read_text('utf-8')==old['library_file_id']
print('checked',doc.stat().st_size)