from fit import *
for d in Q.glob('giraffe*'):
 if not d.is_dir() or not (d/'trial.npz').is_file():continue
 with np.load(d/'poses.npz') as z,np.load(d/'trial.npz') as n,np.load(d/'skin.npz') as mesh:
  g=json.load(open(d/'rig.json'));p={s:n[s] if s in n else z[s] for s in z.files}
  class bag(dict):
   @property
   def files(self):return list(self)
  r=check.check(d.name,g,bag(p),mesh,1);(d/'trial_report.json').write_text(json.dumps(r,indent=1));check.summary(r)