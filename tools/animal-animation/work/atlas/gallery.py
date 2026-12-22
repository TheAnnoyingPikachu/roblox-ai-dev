"""Compile a standalone, offline gallery from the original 51 pose boards."""
import ast, base64, json, struct, zlib
from pathlib import Path
from html import escape

HOME=Path(__file__).resolve().parent
OUT=HOME.parents[1]/'outputs'
ATLAS=OUT/'Atlas'

def read(path):
    return (HOME/path).read_text(encoding='utf-8-sig')

# Read only static metadata from the Blender authoring script.
metadata={node.targets[0].id:ast.literal_eval(node.value) for node in ast.parse(read('boards.py')).body
          if isinstance(node,ast.Assign) and isinstance(node.targets[0],ast.Name)
          and node.targets[0].id in ('names','palette','studies')}
themes=json.loads(read('themes.json'))
queue=json.loads(read('queue.json'))
keys=queue['active']+queue['inactive']
families=list(dict.fromkeys(k.partition('_')[0] for k in keys))
assert len(keys)==len(set(keys))==51 and len(queue['active'])==39 and len(families)==9

def png(k):
    raw=(ATLAS/(k+'.png')).read_bytes()
    assert raw[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack('>II',raw[16:24])==(1360,664),k
    offset=8
    while offset<len(raw):
        n=int.from_bytes(raw[offset:offset+4],'big')
        last=offset+8+n
        assert zlib.crc32(raw[offset+4:last])==int.from_bytes(raw[last:last+4],'big'),k
        offset=last+4
    assert offset==len(raw) and raw[-8:-4]==b'IEND',k
    return base64.b64encode(raw).decode('ascii')

def card(i,k):
    g=k.split('_')
    name=escape(metadata['names'].get(k,' '.join(t.title() for t in g[::-1])))
    color=metadata['palette'][g[-1]]
    state='studio' if k in queue['active'] else 'blender'
    availability='Studio preview' if state=='studio' else 'Blender only'
    note=escape(metadata['studies'][g[0]][4])
    return f'''<button class="study" id="{k}" data-family="{g[0]}" data-state="{state}" style="--tint:#{color}" aria-label="Open {name}" aria-haspopup="dialog">
<span class="info"><b>{name}</b><small>{i:02d}</small></span>
<span class="triptych"><img src="data:image/png;base64,{png(k)}" width="1360" height="664" loading="lazy" decoding="async" alt="{note}"></span>
<span class="legend"><span class="tag">{availability}</span><span>{g[0].title()}</span><span class="open">Full board ↗</span></span>
<span class="effect" hidden>{escape(themes[k])}</span></button>'''

HEAD="""<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Creature studies · Jungle Rumble</title>
<style>
:root{color-scheme:dark;--page:#0b161c;--ink:#13252d;--line:#33464e;--cream:#fff4df;--muted:#afc6cc;--gold:#ffb669;--green:#91dfcd}
*{box-sizing:border-box}body{margin:0;color:var(--cream);background:var(--page);font:16px/1.5 "Segoe UI",system-ui,sans-serif}
body:has(dialog[open]){overflow:hidden}button,input,select{font:inherit;color:inherit;min-height:40px;border:1px solid var(--line);background:var(--ink);border-radius:7px;padding:7px 13px}button,select{cursor:pointer}button:hover,select:hover{border-color:var(--green)}:focus-visible{outline:3px solid var(--gold);outline-offset:3px}button{font-weight:600}button[hidden]{display:none}
main{max-width:1690px;margin:auto;padding:clamp(18px,4vw,61px);padding-top:32px}
header{display:grid;grid-template-columns:1.1fr 1fr;align-items:end;gap:20px;padding:10px 0 26px}h1,h2,p{margin:0}h1,h2,.info b{font-family:Georgia,serif}
h1{font-size:clamp(38px,5.2vw,82px);line-height:1.1;letter-spacing:-.045em}
.overline,small,.tag,output{font:700 12px Consolas,monospace;text-transform:uppercase;letter-spacing:1.25px}
.overline{color:var(--gold);margin-bottom:10px}header p{max-width:575px;font-size:16px;line-height:1.52;color:var(--muted);justify-self:end}
nav{display:flex;align-items:center;flex-wrap:wrap;gap:10px;padding:14px 0;border-block:1px solid var(--line)}
input{flex:1;min-width:145px;max-width:360px}input::placeholder{color:var(--muted)}select{padding-right:25px}
#reset{color:var(--green);background:none;border-color:transparent}output{margin-left:auto;color:var(--muted)}
#grid{margin-top:24px;display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:clamp(14px,1.7vw,28px)}
.study{display:block;padding:0;text-align:left;overflow:hidden;transition:border-color .2s,transform .2s;border-radius:12px}
.study:hover{border-color:var(--tint);transform:translateY(-2px)}
.info,.legend,.controls{display:flex;align-items:center;gap:12px;padding:14px 20px}
.info b{font-size:clamp(20px,2vw,30px);letter-spacing:-.02em;line-height:1.24}.info small{color:var(--tint);margin-left:auto}
.triptych{display:block;width:100%;aspect-ratio:1304/400;overflow:hidden;background:#28424b}
.triptych img{display:block;width:104.2945%;height:auto;transform:translate(-2.0588%,-19.1265%)}
.legend{font-size:14px;color:var(--muted);padding-block:12px}.tag{font-size:11px;color:var(--green);letter-spacing:.8px}
[data-state=blender] .tag{color:#ccbae7}.legend .open{color:var(--tint);margin-left:auto}.legend>span:nth-child(2){border-left:1px solid var(--line);padding-left:12px}
#empty{text-align:center;padding:10vh 0;color:var(--muted)}
dialog{width:min(1480px,97vw);max-width:97vw;max-height:96dvh;padding:0;background:#101d24;border:1px solid #54666a;border-radius:12px;color:inherit}
dialog::backdrop{background:#02090de8}.controls{flex-wrap:wrap;padding:10px 14px;gap:8px;border-bottom:1px solid var(--line)}
h2{font-size:22px;margin-right:auto}#counter{color:var(--green);margin-right:8px}
#paper{overflow:auto;text-align:center;max-height:calc(96dvh - 144px)}
#board{display:block;margin:auto;width:auto;max-width:100%;height:auto;max-height:calc(96dvh - 151px);cursor:zoom-in}
#paper.big #board{width:1360px;max-width:none;max-height:none;cursor:zoom-out}
#foot{border-top:1px solid var(--line);padding:12px 17px;font-size:15px;color:var(--muted)}
#foot b{color:var(--gold);padding-right:14px}#close{color:var(--cream)}
@media(min-width:1500px){#grid{grid-template-columns:repeat(3,minmax(0,1fr))}}
@media(max-width:900px){header{display:block}header p{max-width:none;margin-top:14px}#grid{grid-template-columns:1fr}.info b{font-size:24px}}
@media(max-width:600px){main{padding-top:16px}header p{font-size:15px}input{max-width:none;flex-basis:100%}select{font-size:14px;padding:7px;flex:1}.info,.legend{padding:11px 13px}.legend{font-size:12px;gap:6px}.tag{font-size:10px}h2{flex-basis:100%}.controls{padding:9px;gap:6px}.controls button{font-size:14px;padding:5px 9px}.legend>span:nth-child(2){display:none}}
@media(prefers-reduced-motion:reduce){.study{transition:none}.study:hover{transform:none}}
</style></head><body><main>
<header><div><div class="overline">Jungle Rumble &nbsp; / &nbsp; Step 04</div><h1>Creature studies</h1></div>
<p>Each board shows a combat pose, an everyday gesture and a stride from Blender. The Studio catalogue previews species-specific movement and selected coat effects for 39 creatures. The other 12 are Blender studies. The live game is unchanged.</p></header>
<nav aria-label="Filter boards"><input id="search" type="search" aria-label="Search names and effects" placeholder="Search names and effects">
<select id="family" aria-label="Species"><option value="">All species</option>"""
MIDDLE="""</select>
<select id="state" aria-label="Preview location"><option value="">All studies</option><option value="studio">Studio preview</option><option value="blender">Blender only</option></select>
<button id="reset">Clear filters</button><output id="count" role="status">51 boards</output></nav>
<div id="grid">"""
TAIL=r"""</div>
<p id="empty" hidden>No studies match. Try a different name or clear the filters.</p>
<dialog id="viewer" aria-labelledby="title"><div class="controls">
<h2 id="title"></h2><small id="counter"></small>
<button id="prev" aria-label="Previous board" title="Previous board (left arrow)">←</button>
<button id="next" aria-label="Next board" title="Next board (right arrow)">→</button>
<button id="zoom">Zoom</button><button id="close">Close</button></div>
<div id="paper"><img id="board" alt=""></div><p id="foot"><b>Effect concept</b><span id="note"></span></p></dialog>
</main><script>
'use strict';
const $=id=>document.getElementById(id);
const cards=[...document.querySelectorAll('.study')],viewer=$('viewer'),paper=$('paper'),board=$('board');
let list=cards, index=0;
function filter(){
 const term=$('search').value.toLowerCase().trim().split(/\s+/),species=$('family').value,status=$('state').value;
 list=cards.filter(c=>{
  const haystack=(c.id.replaceAll('_',' ')+' '+c.textContent+' '+c.querySelector('img').alt).toLowerCase();
  c.hidden=!!((species&&species!==c.dataset.family)||(status&&status!==c.dataset.state)||!term.every(t=>haystack.includes(t)));
  return !c.hidden;
 });
 $('count').textContent=list.length+' of '+cards.length+' boards';
 $('empty').hidden=!!list.length;
}
for(const id of ['search','family','state']) $(id).addEventListener('input',filter);
$('reset').onclick=()=>{for(const id of ['search','family','state']) $(id).value='';filter();$('search').focus()};
function zoom(big){
 paper.classList.toggle('big',big);
 $('zoom').textContent=big?'Fit':'Zoom';
 paper.scrollTo({left:big?(board.offsetWidth-paper.clientWidth)/2:0,top:0});
}
function show(i){
 if(!list.length)return;
 index=(i+list.length)%list.length;
 const c=list[index], src=c.querySelector('img'), name=c.querySelector('b').textContent;
 board.src=src.src;board.alt=name+'. '+src.alt;
 $('title').textContent=name;
 $('counter').textContent=(index+1)+' / '+list.length;
 $('note').textContent=c.querySelector('.effect').textContent;
 $('prev').disabled=$('next').disabled=list.length===1;
 if(!viewer.open)viewer.showModal();
 zoom(false);
}
for(const c of cards)c.onclick=()=>show(list.indexOf(c));
$('prev').onclick=()=>show(index-1);
$('next').onclick=()=>show(index+1);
$('zoom').onclick=board.onclick=()=>zoom(!paper.classList.contains('big'));
$('close').onclick=()=>viewer.close();
viewer.onclick=e=>{if(e.target===viewer)viewer.close()};
document.addEventListener('keydown',e=>{
 if(e.ctrlKey||e.altKey||e.metaKey)return;
 if(viewer.open){
  if(e.key==='ArrowLeft'||e.key==='ArrowRight'){e.preventDefault();show(index+(e.key==='ArrowLeft'?-1:1))}
  if(e.key.toLowerCase()==='z')$('zoom').click();
 } else if(e.key==='/'&&document.activeElement!==$('search')){e.preventDefault();$('search').focus()}
});
filter();
</script></body></html>"""

def main():
    options=''.join(f'<option value="{g}">{g.title()}</option>' for g in families)
    target=OUT/'Creature_Studies.html'
    boards=[card(i,k) for i,k in enumerate(keys,1)]
    html=HEAD+options+MIDDLE+'\n'.join(boards)+TAIL
    assert html.count('data:image/png;base64,')==51 and html.count('data-state="studio"')==39
    assert html.count('data-state="blender"')==12 and 'https://' not in html
    target.write_text(html,encoding='utf-8',newline='\n')
    print(f'{target.name}   {target.stat().st_size:,} bytes   {len(keys)} boards')

if __name__=='__main__':
    main()
