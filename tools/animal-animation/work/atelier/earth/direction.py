"""Earth Rhino. Authored adjustments expressed in percent of each take.
Angular tracks in degrees, body translations in hip-height units.
The pinned soles, clips, events, world paths and split recoveries stay on the original clock.
"""
import numpy as np
def perform(ch,regions,curve):
 touched=set()
 def xy(k):
  return np.linspace(0,100,regions[k].stop-regions[k].start)
 def track(k,n):
  touched.add(k)
  return ch.setdefault(n,np.zeros_like(ch['U']))[regions[k]]
 def lay(k,n,pts,scale=1):
  x=track(k,n)
  p=np.asarray(pts,dtype=float).reshape(-1,2)
  if p[0,0]!=0:p=np.vstack(([0,0],p))
  if p[-1,0]!=100:p=np.vstack((p,[100,0]))
  assert np.all(np.diff(p[:,0])>0),(k,n,pts)
  x+=scale*curve(xy(k),p)
 def key(k,**tracks):
  for n,p in tracks.items():lay(k,n,p)
 # Slow listening pause and a small double twitch. Stay planted.
 key('idle',earL=[13,0,17,12,20,-6,24,5,27,0,66,0,71,6,75,0],
     earR=[17,0,21,6,25,-3,29,0,70,0,75,-7,83,0],tilt=[11,0,19,2,36,.9,48,0,72,-1.6,89,0],
     chestTilt=[24,-.6,37,-.6,62,.42,80,.47],wag=[28,0,41,-4,52,2,67,0])
 # Shoulder and pelvis counterrotation around contact. A soft rise just after push-off.
 for k,width,rise,bank,lag,ear in [('walk',1.78,.5,.64,3,4.0),('Trot',1.2,.77,.42,2.1,4.7),
                        ('Run',1.06,1.2,.52,2.4,6),('Sprint',.79,1.6,.35,2,7.5),('Reverse',-1.49,.52,.56,3.4,3.5)]:
  n=len(xy(k));t=np.arange(n)
  def norm(z):return z/max(1e-7,np.max(np.abs(z)))
  def cyclic(z,lag=0):
   seq=np.interp((t-lag)%(n-1),t,z)
   return norm(seq-seq[0])
  fl=track(k,'flF');fr=track(k,'frF')
  support=fl-fr
  compression=track(k,'chestU')+track(k,'U')
  track(k,'chestSwing')[:]+=width*cyclic(support)
  track(k,'hipSwing')[:]-=.71*width*cyclic(support,lag)
  track(k,'chestTilt')[:]-=bank*cyclic(track(k,'flU')-track(k,'frU'),1)
  track(k,'nod')[:]-=rise*cyclic(compression,lag)
  for s,offset in [('L',1.1),('R',2.55)]:track(k,'ear'+s)[:]+=ear*cyclic(compression,offset)
 key('Accel',neck=[10,1,23,-4,36,-2,50,1,61,-2,83,.4],earL=[12,7,25,-12,37,-8,59,-5,80,-3],earR=[20,5,31,-10,48,-8,83,-4],arch=[17,2,33,-1,42,.8,76,0])
 key('Brake',nod=[12,-1,27,-3,39,4,57,-2,69,.5,87,0],hipTilt=[15,-.7,34,1.2,48,-.7,61,.3],earL=[19,-6,39,7,56,-2,66,0])
 key('Stop',chestU=[15,-.009,32,.003,50,-.004,79,0],nod=[15,-1.7,42,.9,60,-.4,86,0],earR=[40,0,49,8,56,-4,62,0])
 for k,sg,l in [('Turn',1,1.6),('Left',1,2.5),('Right',-1,2.45),('Sharp',1,3.2)]:
  track(k,'look')[:]*=.53;track(k,'bend')[:]*=.66
  lay(k,'earL' if sg==1 else 'earR',[5,13,15,7,31,1,73,1,84,-6,92,3])
  lay(k,'look',[5,1.7,13,1.3,27,0,66,-1.1,86,.8],sg)
  lay(k,'nod',[9,1,26,-.55,73,-.42,85,-1.85,93,.57])
  lay(k,'chestSwing',[10,.86,19,.8,36,.14,65,.24,84,-.45,95,0],l*sg)
  lay(k,'hipSwing',[12,-.57,22,.12,39,.55,68,.29,82,-.23,94,.12],l*sg)
  lay(k,'chestTilt',[10,-.95,27,-.29,55,-.64,71,-.16,85,.25],sg)
 key('Jump',nod=[21,-2.6,42,3,58,1.3,75,-2.4,91,-.75],wag=[28,3,49,-5,74,2,91,0],earR=[33,-8,61,-10,76,3,90,6])
 key('Land',chestU=[15,-.016,31,-.009,48,.003,67,-.004,80,0],nod=[13,-3.6,24,-2,40,1,66,0],earL=[17,11,31,-5,50,2,67,0])
 # Two related settling poses with exactly matching breathing-loop and wake keys.
 for down,rest,up,m,d in [('Lie','Sleep','Wake',1,1),('LieCurl','SleepCurl','Rise',.86,-1)]:
  lay(down,'neck',[22,1.7,42,-1.7,58,-.8,69,-3.6,82,-8.7,92,-7.9,100,-8],m)
  lay(down,'nod',[17,1,43,-2.3,69,-1,86,-4.2,95,-3.6,100,-3.75],m)
  lay(down,'chestTilt',[19,1.25,35,-1,55,.3,77,-.5,91,.65,100,.55],d)
  lay(down,'earR',[15,5,25,-6,43,-1,70,0,78,9,87,-3,97,0])
  lay(rest,'neck',[0,-8,18,-7.65,40,-8.2,52,-8.07,71,-7.8,94,-8.19,100,-8],m)
  lay(rest,'nod',[0,-3.75,25,-3.55,48,-4,71,-3.58,90,-3.98,100,-3.75],m)
  lay(rest,'chestTilt',[0,.55,16,1,31,.84,45,.42,61,.73,74,.96,89,.5,100,.55],d)
  lay(rest,'earL',[27,0,31,9,33,-3,38,0,77,0,80,4,84,0])
  lay(rest,'earR',[30,0,34,4,37,-3,40,0,82,0,85,10,89,-4,93,0])
  lay(rest,'breath',[18,.6,39,-.13,56,0,71,.69,90,-.05])
  lay(up,'neck',[0,-8,6,-7.6,17,1.3,23,2.8,31,2.5,49,-2,68,-1.5,82,1.75,94,-.62],m)
  lay(up,'nod',[0,-3.75,6,-3,18,.8,28,1.25,43,-1,60,-.37,71,1.31,85,-.5],m)
  lay(up,'chestTilt',[0,.55,13,.84,29,.24,50,-.54,73,1.11,87,-.44],d)
  lay(up,'earL',[6,8,11,-4,19,10,27,9,46,-3,70,-2,91,3])
  lay(up,'earR',[10,8,21,2,27,-5,36,3,49,0,78,5,92,0])
  # Avoid a second dip of the rump. The initial hip shift is a load rather than another kneel.
  lay(up,'hipU',[8,.019,17,.034,25,.03,34,.011,48,-.008,65,-.008,82,0],m)
  lay(up,'chestU',[12,-.01,28,-.019,48,-.006,63,.009,75,.027,81,.028,93,-.005],m)
 key('Rest',neck=[16,.3,32,-4,54,-5,72,-4,87,1],earL=[44,0,51,7,55,-5,61,0])
 key('Groom',tilt=[9,-1,23,4,36,-1,48,2,62,-3.2,76,2.3,90,-1],chestSwing=[13,-.7,31,1.6,43,.67,58,-1.72,71,-.91,89,.5],earR=[21,0,31,-8,50,-3,69,-11,82,1])
 key('Scratch',chestTilt=[14,.8,29,-1.1,42,1.3,54,-1.7,71,.55,82,-.31],earL=[17,6,32,-8,63,9,79,-7,94,1])
 key('Habit',chestSwing=[13,-1.5,27,-2,38,-1.36,62,2.5,71,1,84,-.6],neck=[19,-1,32,-4,48,-3.5,58,-4.4,76,1,85,-.8],earR=[24,-8,48,-4,69,-6,87,5])
 # Interrupted graze, rolling swallow, low rumble, and two different ear-led attention checks.
 key('Drink',jaw=[18,0,26,1,33,0,42,2,50,0,58,1.6,64,0,74,2,82,0],nod=[17,0,26,-.8,36,-.46,47,1.75,54,-.7,71,-.45,84,1.1,92,.2],earR=[27,0,32,12,35,-5,41,0,68,0,71,6,78,0])
 key('Sip',jaw=[22,.6,33,2,47,0,55,1.4,63,0],nod=[24,-.5,35,-.5,46,1.3,69,-.8,78,1.46])
 key('Eat',bend=[18,-3.5,27,-2.7,51,1,63,3.8,82,1],jaw=[26,1.4,33,0,40,2.6,47,0,59,1.8,64,0,70,1,76,0])
 key('Chew',tilt=[11,2,25,-.6,42,2.1,59,-1,74,1,88,-.65],earL=[33,0,38,8,43,-5,48,0])
 key('Alert',earL=[5,11,13,2,27,7,55,3,73,-5,85,1],earR=[10,14,21,8,43,1,55,7,76,-3],chestU=[13,.012,34,.008,72,.005])
 key('Watch',earR=[11,-6,22,7,32,-1,46,12,50,5,63,6,78,-5],tilt=[22,-2.5,37,-2,54,1.6,68,1.8,87,-.85])
 key('Drowsy',nod=[13,1,28,-2,36,-3,48,.8,61,-1.2,75,-3.4,85,1,94,-.25],earR=[19,-4,37,-7,44,2,62,-5,74,-8,83,5])
 key('Sniff',nod=[11,1.8,19,-.6,28,2.6,38,-1.5,58,1,67,-2,78,1.75],earL=[22,7,41,-5,72,4])
 key('Yawn',neck=[23,-2,41,3.3,58,2.4,68,-2,84,1.3],earL=[29,-4,46,-10,65,-3,78,8,86,-2])
 key('Stretch',hipTilt=[20,.4,40,.97,55,.64,72,-.91,90,.22],wag=[17,-1.4,31,4.2,59,2.65,80,-1.75])
 key('Shake',earL=[15,-3,29,9,37,-9,45,8,59,-9,66,5,73,-2,88,3],earR=[19,-5,35,10,42,-9,53,7,67,-7,72,5,83,-2])
 # Each horn arc gets a shoulder lead, a distinct stop and an offset tail counterweight.
 key('Battle',neck=[16,-2,38,-1.6,58,.7,74,-2.8,89,-1],earL=[8,8,18,-8,39,-4,72,5,84,-3])
 key('Guard',chestU=[18,-.01,28,-.016,40,-.008,56,-.018,71,-.009,88,0],tilt=[17,1,43,-1.5,75,-.75])
 key('attack',chestSwing=[12,-1.5,23,-1.3,33,2.75,45,1,67,-.8,86,0],tilt=[11,2.1,22,2,35,-3.4,52,-1.6,76,.9],earR=[12,-7,24,-10,41,5,64,-3,78,0])
 key('Claw',chestSwing=[13,1.65,21,1.22,34,-2.55,43,-1.25,64,1.1,81,-.13],tilt=[17,-1.5,33,3.95,53,1,76,-1.2],earL=[14,-6,26,-8,47,5,70,-2])
 key('Heavy',nod=[11,-2,24,-4,35,-3,44,3.5,54,1.52,70,-1,86,.47],chestU=[19,-.011,31,-.015,44,.013,58,-.005,71,0],earR=[20,-8,45,-11,54,8,79,-2])
 key('magic',chestTilt=[22,1,37,-1,68,-.54],earL=[23,-6,38,-11,49,4,63,-3,81,1],wag=[33,-2,47,5,76,-1])
 key('pounce',neck=[10,-2,23,-3.3,29,-3.5,40,3.4,47,3.8,62,-2.5,81,.9],hipTilt=[18,-1,29,.71,42,1.54,56,-.5,71,-.55],earL=[21,-8,40,-10,56,6,73,-2])
 key('flare',tilt=[8,1.5,17,2.3,29,-1.1,41,-3.5,57,-1.2,76,1,89,0],chestSwing=[8,-.4,20,-1.57,31,-2.31,41,2.19,54,1.17,68,-.4],earR=[14,-3,32,-10,46,-6,60,8,76,-4])
 key('sunfall',chestU=[12,-.01,20,.011,30,-.005,37,.007,46,.015,54,.013,57,-.018,63,-.008,74,.007,89,-.002],
     nod=[13,-2,21,2.2,28,-1.7,35,2.7,44,1,50,3,57,-3.8,63,-1.15,78,2,90,-.46],
     earL=[14,8,31,-6,51,-11,57,-7,62,8,69,-3,83,2],earR=[18,5,29,-5,47,-7,56,-10,66,7,77,-2])
 key('hit',earR=[12,-9,24,8,35,-2,61,1],nod=[10,-1,23,1.55,43,-.8])
 key('RecoilR',earL=[10,-6,21,-11,39,4,55,-2],earR=[13,9,27,-5,45,4,62,-2],hipTilt=[11,.3,24,1.3,44,-.77,69,.34])
 for n in list(ch):
  t=track('RecoilR',n)
  t[:4]=np.interp([0,.62,1.67,2.83],np.arange(len(t)),t)
 key('Knockout',neck=[15,2.7,30,1.6,46,-3.8,65,-2.62,82,-.56],earR=[15,-8,32,5,52,-6,74,-3])
 key('die',neck=[12,2.5,31,-1,45,-2.4,64,-5.6,73,-4,87,-6,100,-5.5],tilt=[18,-2,45,3.6,61,4.1,76,2.3,100,3],earL=[29,6,57,-6,74,-2,100,-5])
 key('win',neck=[12,-2.2,29,3.7,46,1.8,59,-2.6,70,3.1,87,-1],earL=[11,-6,20,12,38,4,59,-4,71,7,89,-2],chestTilt=[12,-.51,38,1.5,61,-1,79,.71])
 assert touched==set(regions),(set(regions)-touched)
