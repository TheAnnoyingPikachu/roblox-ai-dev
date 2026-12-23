from pathlib import Path
import sys,base64,json,re
D=Path('work/atelier');sys.path[:0]=[str(D),'work/atlas']
import acting,stride,fighting
custom={
 'hydra':['The outer heads squabble until the middle one cuts in.','A seven-part tail counterbalances the four-foot charge.','The outer jaws flare apart before the centre head lunges.'],
 'lion_sun':['The chin lifts before the weight of the mane follows.','Watch the shoulder line stretch as the front feet reach.','The chest draws back before both paws drive into the landing.'],
 'cheetah_hurricane':['A low stalk breaks into a burst of speed.','The long tail counters the quick swing of the back legs.','Watch the paws and cuffs as the shoulders turn into the storm.'],
 'jackal':['The front feet take turns digging while the nose follows the trail.','A quick reach through the shoulders keeps the body close to the ground.','The ears and muzzle point to the target before a sharp bite.'],
 'elephant':['The trunk curls back to throw dust towards the shoulders.','A swinging trunk balances each measured step.','The trunk leads a rising arc as the front feet brace for release.']}
def enc(f):return 'data:image/webp;base64,'+base64.b64encode(f.read_bytes()).decode('ascii')
def read(f):return json.loads(f.read_text(encoding='utf-8-sig'))
def make():
 rows=[]
 for line in (D/'directions.txt').read_text('utf8').strip().splitlines():
  k,name,*options=line.split('|')
  choices=[]
  for i in range(0,6,2):
   motif,c,title=options[i].split(' ',2)
   choices.append([motif,'#'+c,title,options[i+1]])
  new=k=='hydra' or k not in custom
  still=read(D/'stills'/(k+'.json'))
  flip=read(D/'motion'/(k+'.json'))
  for o in still:o['name']=re.sub(r'^\d+\s*[•·]\s*','',o['name'])
  assert len(still)==3 and flip['key']==still[2]['key']
  notes=custom[k] if k in custom else [m.NOTES[k] for m in (acting,stride,fighting)]
  alerts=[];powers=[];joints=0
  if new:
   rig=read(D/k/'rig.json');scan=read(D/k/'scan.json')
   powers=[b['title'] for b in rig['book']]
   joints=scan['joints']
   for zone,v in scan['fold']['areas'].items():
    if v['percent']>.50:alerts.append(rig['clips'][v['clip']][0]+' · '+{'fr':'front right','fl':'front left','br':'back right','bl':'back left','other':'body'}[zone])
  rows.append(dict(id=k,name=name,family=k.split('_')[0].title(),options=choices,still=still,notes=notes,alerts=alerts,powers=powers,joints=joints,flip=flip,
     art=enc(D/'stills'/(k+'.webp')),reel=enc(D/'motion'/(k+'.webp'))))
 assert len(set(r['id'] for r in rows))==44 and sum(bool(r['alerts']) for r in rows)==14
 assert len(set(o[2] for r in rows for o in r['options']))==132
 html=(D/'review.html').read_text('utf8').replace('/*ARTWORK*/',(D/'fx.js').read_text('utf8')).replace('__CATALOG__','\n'.join('<script class="entry" type="application/json">'+json.dumps(r,ensure_ascii=False,separators=(',',':')).replace('</','<\\/')+'</script>' for r in rows))
 out=Path('outputs/Creature_Directions.html');out.write_text(html,'utf8')
 print(out.stat().st_size,len(rows),len(set(o[0] for r in rows for o in r['options'])),sum(len(r['flip']['frames']) for r in rows))
if __name__=='__main__':make()
