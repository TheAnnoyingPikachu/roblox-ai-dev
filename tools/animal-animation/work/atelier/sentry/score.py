"""Sentry. Shoulder, elbow and hand bearings in the animal's chest space.
Keys are timed in percent, except for combat strikes which follow impact events.
"""
import numpy as np
from math import pi
def score(key,sg,t,g):
 # Three sagittal bearings, lateral spread at each joint, wrist twist
 hang=(19,55,10,7,-15,-8,0)
 quiet=(16,58,13,8,-16,-8,3)
 perk=(30,80,29,12,-21,-14,6)
 gather=(36,95,51,9,-28,-15,14)
 sleepy=(22,68,21,9,-20,-12,3)
 nest=(25,71,39,11,-21,-15,6)
 curl=(39,99,73,16,-30,-21,11)
 wide=(18,51,12,33,21,9,-11)
 flick=(33,74,26,18,-12,-5,3)
 reach=(77,102,83,12,-12,-4,-6)
 jab=(80,100,94,8,-10,-6,-4)
 raise1=(73,143,134,18,-19,-9,2)
 raise2=(90,146,172,13,-24,-24,6)
 paw=(77,149,163,19,-28,-16,1)
 wash=(79,156,168,16,-18,-9,10)
 openp=(62,110,99,37,20,9,-19)
 guard=(47,129,96,18,-24,-13,15)
 brace=(31,83,54,20,-13,-12,1)
 table={}
 def interp(points):
  a=np.array([v for r,v in points],float);u=np.array([r for r,v in points],float)
  assert (np.diff(u)>0).all(),(key,u)
  j=np.searchsorted(u,t,side='right').clip(1,len(u)-1)
  x=np.clip((t-u[j-1])/(u[j]-u[j-1]),0,1)[:,None]
  return a[j-1]+(a[j]-a[j-1])*x*x*(3-2*x)
 def seq(*pairs,start=hang,end=hang):return interp([(0,start),*pairs,(100,end)])
 if key in ['walk','Trot','Run','Sprint','Reverse','Accel','Brake']:
  freq={'walk':3,'Trot':3,'Run':4,'Sprint':4,'Reverse':2,'Accel':3,'Brake':3}[key]
  p=t*.01; ph=np.pi*2*freq*p
  amp={'walk':1.,'Trot':1.36,'Run':1.86,'Sprint':2.24,'Reverse':-.77,'Accel':1.74,'Brake':1.4}[key]
  if key=='Accel':ph*=.76+.24*p;amp*=p
  if key=='Brake':ph*=1.23-.23*p;amp*=(1-p)
  a=np.broadcast_to(hang,(len(t),7)).astype(float).copy()
  stride=-sg*np.cos(ph)*amp
  a[:,0]+=stride*10+np.abs(amp)*5
  a[:,1]+=-sg*np.cos(ph-.38)*amp*7+np.abs(amp)*9
  a[:,2]+=-sg*np.cos(ph-.78)*amp*9+np.abs(amp)*8
  a[:,3]+=np.abs(amp)*5-1.4*stride
  a[:,4]+=np.abs(amp)*1.3-2*stride
  a[:,6]+=sg*np.sin(ph-.33)*amp*4
  if key=='Accel':
   h=score('Run',sg,np.array([0.]),g)[0]
   x=np.clip((p-.8)*5,0,1)[:,None];a+=(h-a[-1])*x*x*(3-2*x)
  if key=='Brake':
   h=score('Sprint',sg,np.array([100.]),g)[0]
   x=np.clip((.20-p)*5,0,1)[:,None];a+=(h-a[0])*x*x*(3-2*x)
  return a
 if key=='idle':
  return seq((12,quiet),(16,perk if sg==1 else quiet),(24,sleepy),(36,hang),(51,quiet),(58,perk if sg<0 else sleepy),(65,sleepy),(82,quiet))
 if key in ['Left','Right','Turn','Sharp']:
  inner=(sg==1)==(key in ['Left','Turn'])
  return seq((13,quiet),(27,gather if inner else flick),(46,perk if inner else wide),(63,quiet if inner else flick),(83,flick if inner else quiet))
 if key=='Jump':return seq((18,quiet),(38,sleepy),(62,perk),(85,openp),end=wide)
 if key=='Land':return seq((16,openp),(32,brace),(49,gather),(76,quiet),start=wide)
 if key=='Stop':return seq((20,flick),(46,brace),(61,perk),(82,sleepy))
 if key=='Alert':return seq((14,quiet),(23,gather),(30,perk),(45,perk),(51,flick if sg==1 else gather),(76,perk))
 if key=='Watch':return seq((14,perk),(26,gather if sg==1 else quiet),(38,guard if sg==1 else quiet),(56,gather if sg==1 else perk),(80,sleepy))
 if key=='Drowsy':return seq((24,sleepy),(41,quiet),(57,nest),(69,perk),(82,quiet))
 if key=='Sniff':return seq((9,quiet),(17,perk),(27,gather if sg<0 else perk),(37,perk),(46,gather),(69,flick if sg==1 else quiet),(76,sleepy))
 if key=='Yawn':return seq((17,sleepy),(40,flick),(58,openp),(72,wide),(85,quiet))
 if key=='Shake':return seq((13,perk),(26,flick),(32,wide if sg<0 else brace),(39,wide if sg>0 else brace),(45,flick),(54,brace),(70,sleepy))
 if key=='Stretch':return seq((12,nest),(29,reach),(48,raise1),(62,(103,147,134,27,15,9,-9)),(73,openp),(84,wide))
 if key=='Habit':
  # A beetle changes direction. Track it, hover a paw then tap twice.
  if sg==1:return seq((12,perk),(24,brace),(35,(45,69,20,13,-13,-6,3)),(47,guard),(54,(45,59,34,12,-6,-2,0)),(61,brace),(66,(41,57,33,13,-6,-2,0)),(77,gather),(85,perk))
  return seq((16,quiet),(34,flick),(53,wide),(79,perk))
 if key=='Rest':return seq((23,nest),(54,sleepy),(78,quiet))
 if key in ['Lie','LieCurl']:return seq((11,perk),(29,brace),(44,flick),(61,quiet),(82,sleepy),end=nest if key=='Lie' else curl)
 if key in ['Sleep','SleepCurl']:
  h=nest if key=='Sleep' else curl
  return h+np.sin(t[:,None]*.04*pi)*[1,1.5,1.8,.65,.85,.4,.4]
 if key in ['Wake','Rise']:
  return seq((14,sleepy),(28,gather),(44,reach if sg==1 else brace),(60,wide),(79,flick),(91,perk),start=nest if key=='Wake' else curl)
 if key in ['Groom','Scratch']:
  # alternating palms brush out from muzzle to cheek
  if key=='Groom':
   if sg==1:return seq((10,perk),(21,raise1),(28,raise2),(38,wash),(44,raise2),(53,paw),(64,guard),(76,perk),(89,quiet))
   return seq((16,quiet),(31,gather),(43,guard),(52,raise1),(59,raise2),(69,wash),(76,raise2),(83,guard),(92,perk))
  if sg<0:return seq((13,gather),(28,paw),(34,raise2),(41,raise1),(50,paw),(58,raise2),(64,raise1),(80,gather))
  return seq((14,quiet),(37,perk),(64,brace),(82,quiet))
 if key in ['Drink','Sip']:return seq((12,perk),(32,(39,66,25,18,-12,-6,0)),(52,(37,65,25,19,-9,-6,0)),(69,brace),(86,quiet))
 if key in ['Chew','Eat']:
  nib=(78,144,151,10,-32,-11,6)
  return seq((11,perk),(23,guard),(35,nib),(43,(74,141,146,10,-31,-11,5)),(50,nib),(57,(72,139,144,11,-31,-14,7)),(65,nib),(80,guard if key=='Eat' else gather),(90,perk))
 if key in g['markers']:
  m=g['markers'][key];hit=100*m[3]/g['clips'][key][1]
  if key in ['attack','Claw','pounce']:
   main=(sg<0)==(key!='Claw')
   if main:return seq((hit*.36,brace),(hit*.69,(9,64,45,26,-9,-4,0)),(hit,jab),(hit+4,reach),(hit+16,guard),(hit+37,perk),(hit+49,quiet))
   if key=='pounce':return seq((13,gather),(hit,guard),(hit+10,jab),(hit+15,reach),(hit+26,gather),(hit+42,quiet))
   return seq((hit*.43,perk),(hit,guard),(hit+17,brace),(hit+43,quiet))
  if key=='Heavy':return seq((12,perk),(25,openp),(33,raise1),(hit,(60,80,69,10,-6,-9,0)),(hit+6,(35,55,45,14,-5,-7,0)),(70,brace),(86,quiet))
  if key=='magic':return seq((11,sleepy),(32,gather),(hit,openp),(63,reach),(84,perk))
  if key=='flare':return seq((12,gather),(21,guard),(31,(67,123,104,18,-25,-9,6)),(hit,(87,119,114,17,-6,0,-4)),(55,openp),(68,wide),(86,quiet))
  if key=='sunfall':
   scoop=(25,52,45,16,-3,-6,2)
   return seq((9,guard),(15,scoop if sg==1 else brace),(22,brace if sg==1 else scoop),(29,scoop if sg==1 else brace),(38,guard),(50,raise1),(hit,jab),(63,openp),(77,wide),(89,perk))
 if key=='Battle':return seq((13,guard),(35,brace if sg>0 else guard),(51,guard),(74,guard if sg>0 else brace),(86,perk))
 if key=='Guard':return seq((15,gather),(27,(58,131,126,11,-22,-14,8)),(54,guard),(66,gather),(84,perk))
 if key in ['hit','RecoilR']:return seq((11,perk),(26,wide if key=='hit' else openp),(48,flick),(67,guard if sg==1 else quiet),(81,perk))
 if key in ['die','Knockout']:return seq((15,perk),(26,openp if sg==1 else wide),(39,flick),(58,quiet),(73,sleepy),end=(13,47,8,14,2,0,4))
 if key=='win':return seq((13,gather),(32,raise1 if sg==1 else openp),(42,openp if sg==1 else raise1),(54,(107,151,162,35,20,15,7)),(72,openp),(88,flick))
 raise ValueError(key)
