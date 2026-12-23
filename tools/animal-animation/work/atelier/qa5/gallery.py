from pathlib import Path
import sys,base64,json,re
Q=Path(__file__).resolve().parent
D=Q.parent;sys.path[:0]=[str(D),'work/atlas']
import acting,stride,fighting
expanded={
 'rhino_earth':[
  ['spark','#adf6ad','Emerald ridge','Five stone spires rise from the armour. Green sparks flash like light caught in the inlays.'],
  ['leaf','#d0e66d','Acacia grove','A miniature grove grows across the shoulder plates. Leaves float past its hanging gold charms.'],
  ['dust','#efcd99','Ivory plough','Two curved tusks frame the horn. Pale dust rolls out beneath each charge.']],
 'tortoise_mesa':[
  ['spark','#ffbf55','Desert sundial','A bronze sun wheel crowns the arch. Its golden points scatter glints across the sandstone.'],
  ['pennant','#6ce4cf','Mesa outpost','Two towers carry turquoise flags. Flecks of gold and turquoise sail off the bunting.'],
  ['petal','#ff93ab','Cactus garden','Flowering cacti surround the arch. A cloud of pink petals follows the shell.']],
 'tortoise_island':[
  ['beacon','#ffe694','Harbour light','A striped lighthouse rises above the palms. Two warm beams sweep across the horizon.'],
  ['wind','#84e9ed','Twin sails','Two cream sails with turquoise panels catch a spiralling sea breeze.'],
  ['bug','#ffd487','Hibiscus lagoon','Three oversized flowers open among the palms. Tiny golden pollinators circle the island.']],
 'elephant_war':[
  ['streak','#ffc873','Bronze siege bow','A broad bronze bow sits on a swivel behind the helmet. Gold streaks trace the charge.'],
  ['wave','#f8ba78','Twin war drums','Two red drums with gold lacing ride above the saddle. Each beat sends rings across the ground.'],
  ['brazier','#ffb12f','Watchfires','A pair of golden braziers light the platform. Embers drift above the flames.']],
 'elephant_dino':[
  ['dust','#ffe1a2','Frill of spears','Six ivory horns sweep forward from the outer frill, scattering ochre dust.'],
  ['crack','#ff9852','Obsidian guard','Overlapping black plates shield both flanks. Amber seams echo the glowing cracks at its feet.'],
  ['feather','#ff8d49','Firebird crest','A swept plume rises above the frill. Copper feathers peel away with the movement.']],
 'jackal_pharaoh':[
  ['spark','#ffce54','Winged sun disk','Turquoise and gold wings frame a solar disk above the saddle. Tiny sun glints follow its path.'],
  ['glyph','#66e7d9','Royal cobra','A gold cobra rises between the ears beneath a ruby sun. Turquoise glyphs circle its hood.'],
  ['orbit','#b59cff','Suspended pyramid','A violet pyramid hovers above two gold and violet rings. Crystal fragments orbit the jackal.']]}
custom={
 'hydra':['The outer heads squabble until the middle one cuts in.','A seven-part tail counterbalances the four-foot charge.','The outer jaws flare apart before the centre head lunges.'],
 'lion_sun':['The chin lifts before the weight of the mane follows.','Watch the shoulder line stretch as the front feet reach.','The chest draws back before both paws drive into the landing.'],
 'cheetah_hurricane':['A low stalk breaks into a burst of speed.','The long tail counters the quick swing of the back legs.','Watch the paws and cuffs as the shoulders turn into the storm.'],
 'jackal':['The front feet take turns digging while the nose follows the trail.','A quick reach through the shoulders keeps the body close to the ground.','The ears and muzzle point to the target before a sharp bite.'],
 'elephant':['The trunk curls back to throw dust towards the shoulders.','A swinging trunk balances each measured step.','The trunk leads a rising arc as the front feet brace for release.']}
def enc(f):return 'data:image/webp;base64,'+base64.b64encode(f.read_bytes()).decode('ascii')
def read(f):return json.loads(f.read_text(encoding='utf-8-sig'))
def variant(k,letter):
 d=Q/'alts'
 key=k+letter
 still=read(d/'stills'/(key+'.json'))
 flip=read(d/'motion'/(key+'.json'))
 assert len(still)==3 and flip['key']==still[2]['key'] and len(flip['frames'])%6==0
 return dict(still=still,flip=flip,art=enc(d/'stills'/(key+'.webp')),reel=enc(d/'motion'/(key+'.webp')))
def make():
 rows=[]
 reviewed=read(Q/'reviewed.json')
 seed={k:v for k,v in reviewed.items() if v is not None}
 assert len(seed)==38 and set(reviewed)-set(seed)==set(expanded)
 for line in (D/'directions.txt').read_text('utf8').strip().splitlines():
  k,name,*options=line.split('|')
  choices=[]
  for i in range(0,6,2):
   motif,c,title=options[i].split(' ',2)
   choices.append([motif,'#'+c,title,options[i+1]])
  alts={}
  if k in expanded:
   choices.extend(expanded[k])
   alts={a:variant(k,a) for a in 'DEF'}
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
  rows.append(dict(id=k,name=name,family=k.split('_')[0].title(),options=choices,still=still,notes=notes,alerts=alerts,powers=powers,joints=joints,flip=flip,alts=alts,
     art=enc(D/'stills'/(k+'.webp')),reel=enc(D/'motion'/(k+'.webp'))))
 assert len(set(r['id'] for r in rows))==44 and sum(bool(r['alerts']) for r in rows)==14
 assert len(set(o[2] for r in rows for o in r['options']))==150
 assert set(r['id'] for r in rows)==set(reviewed)
 html=(Q/'review.html').read_text('utf8').replace('/*ARTWORK*/',(Q/'fx.js').read_text('utf8')).replace('__SEED__',json.dumps(seed)).replace('__CATALOG__','\n'.join('<script class="entry" type="application/json">'+json.dumps(r,ensure_ascii=False,separators=(',',':')).replace('</','<\\/')+'</script>' for r in rows))
 out=Path('outputs/Creature_Concepts.html');out.write_text(html,'utf8')
 print(out.stat().st_size,len(rows),len(set(o[0] for r in rows for o in r['options'])),sum(len(r['flip']['frames']) for r in rows))
if __name__=='__main__':make()
