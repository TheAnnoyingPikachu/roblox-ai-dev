"""Create the offline Stage 5 review bundle from the signed-off lists and saved audits."""
from pathlib import Path
from collections import Counter
from html import escape
import csv, io, json, zipfile, hashlib

Q=Path(__file__).resolve().parent
D=Q.parent
O=D.parents[1]/'outputs'
M=D/'qa5_movement'
L=D/'qa5_legacy'
R=D/'qa5_rhinos'
B=D/'qa5_birds'
target=O/'Stage5_QA.zip'
def load(path):
    return json.loads(path.read_text('utf-8-sig'))
def dump(obj):
    return json.dumps(obj,indent=2,ensure_ascii=False,allow_nan=False)+'\n'
def table(rows):
    out=io.StringIO(newline='')
    writer=csv.DictWriter(out,fieldnames=list(rows[0]))
    writer.writeheader()
    writer.writerows(rows)
    return out.getvalue().encode('utf-8-sig')
def link(path,label):
    return f'<a href="{escape(path)}">{escape(label)}</a>'
def fold(s):
    return max([0]+[a['percent'] for sec,a in s['fold']['areas'].items() if sec!='other'])
def grid(head,rows):
    return '<div class="scroll"><table><thead><tr>'+''.join(f'<th>{h}</th>' for h in head)+'</tr></thead><tbody>'+''.join('<tr>'+''.join(f'<td>{x}</td>' for x in row)+'</tr>' for row in rows)+'</tbody></table></div>'

def build():
    reviewed=load(Q/'reviewed.json')
    picks={k:v for k,v in reviewed.items() if v is not None}
    revised=load(Q/'choices.json')
    legacy={'lion_sun','cheetah_hurricane','elephant','jackal'}
    assert len(picks)==38 and len(revised)==12 and all(k in picks and picks[k]==v for k,v in revised.items())
    assert set(revised).isdisjoint(legacy) and all(k.split('_')[0] in ('rhino','flamingo','giraffe') for k in revised)
    published=dict(revised,lion_sun=picks['lion_sun'])
    names={}; choices=[]
    for line in (D/'directions.txt').read_text('utf-8-sig').splitlines():
        k,name,*opts=line.split('|')
        names[k]=name
        if k in picks:
            i=picks[k]
            choices.append(dict(id=k,creature=name,code=i,choice='No new effect' if i<0 else 'ABC'[i],
                                direction='' if i<0 else opts[i*2].split(' ',2)[-1],description='' if i<0 else opts[i*2+1]))
    chosen={r['id']:r for r in choices}
    assert set(chosen)==set(picks)
    dense={}
    for log in ('full0','full1','blend_r','blend_g','blend_s','blend_b'):
        text=(Q/(log+'.log')).read_text('utf-8-sig')
        for line in text.splitlines():
            if line.startswith('BLEND_QA '):
                d=json.loads(line[9:])
                key=d['animal']
                assert 'CHECKED '+key in text.splitlines()
                dense[key]=d
    assert set(dense)==set(picks)-legacy
    files={}; summaries=[]; alerts=[]; cards=[]; changes=[]; corrections=[]
    def add(name,source):
        assert name not in files
        if isinstance(source,Path):
            assert source.is_file(),source
        files[name]=source
    add('choices/roster.json',Q/'reviewed.json')
    add('choices/revised.json',dump(published))
    add('choices/newer_rigs.json',Q/'choices.json')
    add('choices/selected.csv',table(choices))
    add('checks/movement.csv',M/'final'/'summary.csv')
    add('checks/method.txt',(M/'README.md').read_text('utf8').split('## Reading the numbers')[1].split('## Trial')[0].strip())
    for k in picks:
        title=names[k]
        direction=chosen[k]['direction'] or 'No new effect'
        root=f'checks/{k}/'
        links=[]; visuals=[]
        def attach(label,fn,source):
            add(root+fn,source)
            links.append(link(root+fn,label))
        def plates(src,stem,tags,tag):
            for suffix in tags:
                file=f'{stem}_{suffix}.png'
                add('views/'+file,src/file)
                visuals.append(link('views/'+file,tag+' '+suffix))
        revision=k in published
        status='Revised' if revision else 'Earlier study' if k in legacy else 'Checked'
        if k in legacy:
            den=load(L/(k+'_dense.json'))
            if k=='lion_sun':
                attach('Original playback','original_playback.json',L/'lion_sun_dense.json')
                attach('Playback','lion_sun_stage5_dense.json',L/'lion_sun_stage5_dense.json')
                attach('Sprint verification','sprint_staged.json',L/'sprint_staged.json')
                doc=load(L/'sprint_staged.json')
                src=O/'Stage5'/'lion_sun.blend'
                assert doc['sha256']==hashlib.sha256(src.read_bytes()).hexdigest()
                assert doc['all']['below']==0 and doc['verified_unchanged_actions']==49
                add('models/'+src.name,src)
                den=load(L/'lion_sun_stage5_dense.json')
                changes.append(dict(id=k,creature=title,initial_weight_rows=0,cuff_trial_rows=0,
                   edited_clips=1,original_surface_flags='Sprint Z -0.07457',current_surface_flags='Sprint Z -0.000051 at minimum',
                   original_peak_leg_percent='',current_peak_leg_percent='',original_motion_reviews='',current_motion_reviews=''))
                corrections.append([link('models/'+src.name,title),0,1,'Separate Sprint check','See below'])
            else:
                attach('Playback','playback.json',L/(k+'_dense.json'))
            attach('Source comparison','provenance.json',L/(k+'_provenance.json'))
            count=den['source_frames']
            evaluated=den['frames']
            errors='Front toe interpolation corrected for Sprint in Blender' if k=='lion_sun' else 'Playback and source comparison only'
            nflags=angle=joint=at=''
        else:
            den=dense[k]
            count=evaluated=den['frames']
            attach('Playback','playback.json',dump(den))
            current=(Q if revision else D)/k/'scan.json'
            s=load(current)
            mov=load(M/'final'/(k+'.json'))
            assert mov['frames']==count==s['frames'] and len(mov['joins'])==88
            assert (D/mov['pose_source']).stat().st_mtime_ns==mov['source_mtime_ns']['poses.npz'],k
            attach('Surface','surface.json',current)
            attach('Movement','movement.json',M/'final'/(k+'.json'))
            for a in mov['review']:
                alerts.append(dict(creature=title,id=k,metric=a['metric'],value=round(a['value'],8),
                       action=a.get('clip',a.get('join','')),frame=a.get('frame',''),joint=a.get('joint',a.get('leg',''))))
            nflags=len(mov['review'])
            peak=mov['peak']['angle_step_deg']
            angle=round(peak['value'],3)
            joint=peak['joint']
            at=f"{peak['clip']} {peak['frame']}"
            errors=', '.join(s['warnings']) or 'No surface warnings'
            if revision:
                original=load(D/k/'scan.json')
                old_motion=load(M/(k+'.json'))
                fit=load(Q/k/'fit.json')
                changed=Q/k/'changed_motion.json'
                changeset=load(changed) if changed.exists() else {'changed':[]}
                attach('Original surface','original_surface.json',D/k/'scan.json')
                attach('Original movement','original_movement.json',M/(k+'.json'))
                attach('Weight fit','fit.json',Q/k/'fit.json')
                if changed.exists():attach('Edited clips','changed_motion.json',changed)
                item=dict(id=k,creature=title,initial_weight_rows=fit['vertices'],cuff_trial_rows=changeset.get('cuff_rows',0),
                          edited_clips=len(changeset['changed']),original_surface_flags=' | '.join(original['warnings']),
                          current_surface_flags=' | '.join(s['warnings']),original_peak_leg_percent=round(fold(original),5),
                          current_peak_leg_percent=round(fold(s),5),original_motion_reviews=len(old_motion['review']),current_motion_reviews=nflags)
                changes.append(item)
                src=O/'Stage5'/(k+'.blend')
                add('models/'+src.name,src)
                corrections.append([link('models/'+src.name,title),fit['vertices'],len(changeset['changed']),
                     f'{fold(original):.3f}% &rarr; {fold(s):.3f}%',f"{len(old_motion['review'])} &rarr; {nflags}"])
                if k.startswith('rhino'):
                    plates(R,k,('rest','attack','impact','side'),'Original')
                    if k=='rhino_sahara':
                        plates(R,'cuff_trial',('rest','attack','impact','side'),'Cuff trial')
                        attach('Cuff trial scan','trial_surface.json',R/'trial.json')
                elif k.startswith('giraffe'):
                    plates(Q,k,('details','move'),'Revised')
                    attach('Rejected drink trial','drink_trial.json',Q/k/'trial_report.json')
                else:
                    plates(B,k,('rest','living','legs','battle','loss','mix'),'Original')
                    plates(B,k,('check',),'Tuck')
                    attach('Bird sample metrics','bird_samples.json',B/(k+'.json'))
                    attach('Bird comparisons','bird_tuck.json',B/(k+'_check.json'))
        assert den['actions']==50
        summaries.append(dict(id=k,creature=title,status=status,direction=direction,actions=den['actions'],source_samples=count,
                         evaluated_times=evaluated,joints=den['joints'],minimum_z=den['min_z'],findings=errors,motion_reviews=nflags,
                         max_joint_step_degrees=angle,joint=joint,action_frame=at))
        review=f'{nflags} movement checks to review. Peak {angle:.1f}° at {at}, {joint}.' if k not in legacy else 'Separate playback method.'
        cards.append(f'<article id="{k}"><h3>{escape(title)}</h3><p class="small">{status} · {escape(direction)}</p>'
            f'<p>{evaluated:,} playback samples · {den["joints"]} joints</p><p>{escape(errors)}. {escape(review)}</p>'
            f'<div class="links">{"".join(links)}</div><div class="links">{"".join(visuals)}</div></article>')
    add('summary.csv',table(summaries))
    add('changes.csv',table(changes))
    add('review.csv',table(alerts))
    fast=sorted([r for r in alerts if r['metric']=='angle_step_deg'],key=lambda r:r['value'],reverse=True)
    issues=Counter(r['metric'] for r in alerts)
    n=sum(r['evaluated_times'] for r in summaries)
    nsource=sum(r['source_samples'] for r in summaries)
    totals=sum(r['status']=='Revised' and r['findings']=='No surface warnings' for r in summaries)
    assert totals==12
    links=''.join(link(file,title) for file,title in [('summary.csv','All 38 studies'),('changes.csv','12 comparisons'),
        ('choices/selected.csv','Chosen effects'),('review.csv','All movement flags'),('checks/movement.csv','Movement totals'),('checks/method.txt','Method')])
    html=f"""<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Jungle Rumble · Stage 5</title><style>
*{{box-sizing:border-box}}body{{background:#f3f2ec;color:#132d2c;font:16px/1.5 system-ui;margin:auto;padding:4vw;max-width:1300px}}
h1,h2,h3{{line-height:1.1;letter-spacing:-.025em}}h1{{font-size:clamp(2.4rem,5vw,4.7rem);margin:.25em 0}}h2{{margin-top:2em}}
a{{color:#00664d;text-underline-offset:3px}}.small{{font-weight:650;color:#744422;margin:0}}p{{max-width:85ch}}
.links{{display:flex;flex-wrap:wrap;gap:.3em 1em;margin-top:.6em;font-weight:600}}.scroll{{overflow-x:auto}}
table{{border-collapse:collapse;min-width:660px;width:100%;background:white}}td,th{{padding:.55em .9em;border-bottom:1px solid #dae0dc;text-align:left;font-variant-numeric:tabular-nums}}
th{{background:#173932;color:#fff}}.cards{{display:grid;gap:1em;grid-template-columns:repeat(auto-fit,minmax(min(325px,100%),1fr))}}
article{{background:white;padding:1.2em;border-top:4px solid #bd824c;font-size:.92rem;break-inside:avoid}}h3{{font-size:1.25rem;margin:0 0 .45em}}
</style><main><p class="small">JUNGLE RUMBLE &nbsp; / &nbsp; STAGE 5</p><h1>Creature motion review</h1>
<p>38 creatures · 1,900 actions · {nsource:,} source samples · {n:,} Blender evaluations</p>
<p>Extract the entire folder before using the links. Open the 13 revised files in Blender 5.2 at 24 fps. Select the controls armature and choose an action in the Action Editor. Set the playback range to that action’s saved frame range.</p>
<div class="links">{links.replace('12 comparisons','13 comparisons')}</div>
<h2>What changed</h2><p>All 12 newer revisions passed the surface warning threshold and reopened for full playback checks. Sun Lion passed a separate Sprint check. The 25 other entries contain reports only. Recorded effect choices are design notes. This bundle adds no new effects or live game changes.</p>
{grid(['Blender file','Initial weight edits','Edited actions','Peak leg fold area','Movement flags'],corrections)}
<p>The arrows compare the original and current results. Weight edits count vertices in the first fitting pass. Sahara Rhino also received a separate 1,197-row cuff adjustment. Peak leg fold area is the largest share of one leg region showing a reversed surface normal in a frame. Rounding can hide tiny values. Inspect the surface files for details.</p>
<h2>What to review</h2>
<p><b>Giraffes.</b> The muzzle still sits high in Drink. Lower-reaching experiments triggered new fold warnings and were excluded. Check the intended water height before using the clips at a pond. The detail sheets show the included version.</p>
<p><b>Flamingos.</b> Revised airborne legs keep more thickness through one-legged rest, waking and Heavy. Decorative cuffs still compress. Groom needs clearer beak-to-wing contact, Drink needs a water-height check, and the closed-eye defeat at frame 73 can read as sleep. The plain bird’s jaw has no weighted vertices. The tuck sheets compare earlier and trial leg poses. Frost also received a movement pass.</p>
<p><b>Rhinos.</b> Check Crystal Rhino’s front right leg in Lie 56 and the compressed front leg in pounce 13. Sahara’s cuffs retain their shape better in Wake 47, Rise 51 and sunfall 79. Raised toes can cover the front gems. Its resting and defeat poses remain quite upright. The cuff trial sheets isolate that fix before the separate timing changes.</p>
<p><b>Sun Lion.</b> Intermediate toe keys correct the Sprint in Blender. At frame 142 the lowest point went from −0.07457 to +0.02922 Blender units. All 15,361 Sprint checks stayed within 0.001 units of the floor limit. The original keyed values, weights and 49 other actions are unchanged. The staged file matches the checked trial byte for byte. The other three earlier studies are Hurricane Cheetah, Jackal and Elephant.</p>
<p><b>Review scope.</b> Blender evaluated all saved action samples. The earlier studies also include intermediate whole frames. Visual sheets show selected moments. The checks cannot establish how the animation blends against terrain, water or combat in Roblox. Legacy studies have no comparable movement count. A surface flag warrants inspection and can reflect intentional deformation.</p>
<h2>Fast joints</h2><p>The movement audit covered 34 newer rigs and 88 joins per rig. It flagged {len(alerts)} metric peaks, including {len(fast)} rotational steps over 30° across {len(set(r['id'] for r in fast))} creatures. Inspect these steps at playback speed, especially impact poses. The full list also includes sudden changes in foot movement and speed across transitions.</p>
{grid(['Creature','Clip','Frame','Joint','Rotation step'],[[link('#'+r['id'],r['creature']),r['action'],r['frame'],r['joint'],f"{r['value']:.2f}°"] for r in fast])}
<h2>Individual reports</h2><p>Use the links to open checks or pose sheets. The labels fl, fr, bl and br identify front left, front right, back left and back right. The category other covers surfaces outside the leg regions.</p>
<div class="cards">{''.join(cards)}</div></main></html>"""
    add('Start.html',html)
    add('Read me.txt',f"""Jungle Rumble | Stage 5

Extract the ZIP and open Start.html for the review and links.
The models folder holds thirteen corrected Blender files including the
verified Sun Lion Sprint revision. No game files are installed.

summary.csv lists 38 reviewed creatures. changes.csv compares the 13
revised studies. review.csv contains the individual movement flags.
The four earlier studies have distinct playback and provenance reports.

Selection codes in choices/roster.json use -1 for no new effect, 0 for A,
1 for B and 2 for C. Six null entries remain undecided and are excluded
from the reports. choices/revised.json identifies the 13 Blender files.

{len(alerts)} movement review items across 34 newer rigs
"""+'\n'.join(f'{key}   {value}' for key,value in issues.most_common())+'\n')
    assert not target.exists(),target
    with zipfile.ZipFile(target,'x') as archive:
        for name,obj in files.items():
            if isinstance(obj,Path):
                if obj.suffix in ('.png','.blend'):
                    archive.write(obj,name)
                    continue
                obj=obj.read_bytes()
            archive.writestr(name,obj,compress_type=zipfile.ZIP_DEFLATED,compresslevel=6)
    with zipfile.ZipFile(target) as archive:
        assert set(archive.namelist())==set(files)
        assert {n for n in archive.namelist() if '.blend' in n}=={f'models/{k}.blend' for k in published}
        assert archive.testzip() is None
        assert target.stat().st_size<450_000_000
    print(f'{target}  {target.stat().st_size:,} bytes, {len(files)} entries, {n:,} evaluated times, {nsource:,} source samples',flush=True)

if __name__=='__main__':build()
