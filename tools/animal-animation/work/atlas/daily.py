"""Living scores for the ranch. Times below are fractions of each take.
Body distances and foot targets are relative to standing limb length. A
rest is a pose shared by three actions, including all toe and ear controls.
"""
from math import sin,pi

# tempo, eye-line range, head tilt, ear sweep, tail arc, front reach,
# hock extension, belly drop, kneel time, shake beats, signature
PROFILES = {
 'lion':      (1.14,22, 9,12,27, .57,.42,.49,4.7,3,'Mane toss'),
 'cheetah':   ( .88,26,10,15,32, .59,.46,.55,3.8,3,'Stalk'),
 'jackal':    ( .94,27,13,19,24, .53,.41,.52,4.1,3,'Dig'),
 'rhino':     (1.22,14, 6, 9,14, .38,.31,.34,5.4,2,'Paw earth'),
 'elephant':  (1.36,12, 5,17,13, .41,.34,.38,6.8,2,'Dust bath'),
 'giraffe':   (1.20,18, 6,12,18, .47,.40,.55,6.2,2,'Browse'),
 'flamingo':  (1.08,20,11, 6, 7, .30,.30,.30,4.3,3,'Display'),
 'meerkat':   ( .79,29,12,12,10, .18,.14,.39,3.2,4,'Sentry'),
 'tortoise':  (1.55,13, 7, 4, 6, .23,.19,.34,6.0,2,'Bask'),
}

# Accent timing and disposition for each coat. Signs determine the first
# side to attend, lead with, rest against, and scratch.
STYLE={
 '':(1,1.,1.), 'sun':(1,1.10,1.05), 'moon':(-1,1.18,.87),
 'shadow':(-1,.94,.86), 'sahara':(1,1.11,.77),'ocean':(-1,1.12,.94),
 'dino':(-1,1.08,.89),'lightning':(-1,.89,1.08),'thunder':(1,.94,1.10),
 'hurricane':(-1,.92,1.02),'frost':(-1,1.10,.88),'war':(1,1.18,.91),
 'phoenix':(1,1.06,1.11),'peacock':(-1,1.17,1.05),'thunderbird':(-1,.91,1.03),
 'acacia':(1,1.13,.94),'amber':(-1,1.16,.90),'diamond':(-1,1.07,1.03),
 'pharaoh':(1,1.10,.91),'sphinx':(-1,1.16,.78),'zeus':(-1,.91,1.09),
 'odin':(1,1.07,.89),'blackhole':(-1,1.12,.93),'star':(1,.95,1.07),
 'storm':(-1,.90,1.10),'earth':(-1,1.14,.90),'crystal':(1,1.08,.93),
 'lava':(-1,.96,1.08),'gemshell':(-1,1.13,.83),'island':(1,1.16,.89),
 'mesa':(-1,1.10,.88),'woodland':(1,.96,1.06)
}
DROPS={'lion_dino':.43,'jackal_odin':.35,'jackal_pharaoh':.44,
       'rhino_ocean':.29,'rhino_earth':.31,'elephant_sahara':.31,
       'elephant_ocean':.33,'flamingo_thunderbird':.26}

class Score:
    def __init__(self,seconds,start=None,end=None):
        self.seconds=round(seconds*24)/24.
        self.start=start or {}
        self.end=end or {}
        self.d={}
    def row(self,names,*keys):
        fields=names.split()
        for t,*values in keys:
            assert len(fields)==len(values) and 0<t<1,(names,t,values)
            for n,v in zip(fields,values):
                t=round(t,7)
                self.d.setdefault(n,{})[t]=float(v)
    def curve(self,n,*keys):
        assert not len(keys)%2
        self.row(n,*zip(keys[::2],keys[1::2]))
    def blink(self,*times):
        for t in times:
            w=.099/self.seconds
            self.curve('blink',t-w,0,t,1,t+.45*w,1,t+1.81*w,0)
    def breath(self):
        self.curve('breath',.075,.04,.215,.80,.45,.05,.52,.03,.713,.97,.95,.05)
    def step(self,d,a,b,forward,out,height,roll,yaw=0,reverse=False):
        # The foot always rolls first, clears the ground, then settles
        # toe-first. It remains planted until the next support change.
        f=(forward,out,0,roll,yaw); q=(0,0,0,0,0)
        if reverse:q,f=f,q
        names=' '.join(d+x for x in 'FLUry')
        swing=1 if f[0]>q[0] else -1
        self.row(names,(a,*q),(a+.26*(b-a),q[0]*.88+f[0]*.12,q[1]*.82+f[1]*.18,height*.68,q[3]*.85-6*swing,q[4]),
                 (a+.56*(b-a),q[0]*.48+f[0]*.52,q[1]*.48+f[1]*.52,height,4*swing,.6*f[4]+.4*q[4]),
                 (a+.85*(b-a),q[0]*.05+f[0]*.95,q[1]*.09+f[1]*.91,height*.34,f[3]+3*swing,f[4]),(b,*f))
    def finish(self,out,key,label):
        r={}
        for n in sorted(set(self.start)|set(self.end)|set(self.d)):
            pts=[(0.,float(self.start.get(n,0)))]
            pts.extend((t*self.seconds,v) for t,v in sorted(self.d.get(n,{}).items()))
            pts.append((self.seconds,float(self.end.get(n,0))))
            if any(v for t,v in pts):r[n]=pts
        out[key]=(self.seconds,r,label)

def build(k,animal,book):
    a=animal
    tempo,h,tilt,ear,tail,fore,hind,drop,kneel,beats,special=PROFILES[a]
    coat=k.partition('_')[2]
    side,rate,gain=STYLE[coat]
    drop=DROPS.get(k,drop)
    h*=gain;ear*=gain;tail*=gain
    feline=a in ('cheetah','lion','jackal')
    tall=a=='giraffe';bird=a=='flamingo'; meer=a=='meerkat'
    hard=a=='tortoise';big=a=='elephant';tank=a=='rhino'
    biped=bird or meer
    out={}
    def take(t):return Score(t*tempo*rate)
    def leg(front,s):return ('f' if front else 'b')+('l' if s>0 else 'r')
    def shift(c,start,peak,end,s,amount):
        c.curve('L',start,0,peak,s*amount,end,0)
    def flinch(c,t,s):
        n='earL' if s>0 else 'earR'
        c.curve(n,t-.05,0,t,ear,t+.046,-.32*ear,t+.11,0)
        if bird:c.curve('crest',t-.05,0,t+.02,8,t+.12,0)
        if hard:c.curve('retract',t-.06,0,t+.025,.17,t+.16,.02)
    def breathe(c):
        c.breath()
        c.curve('chestU',.22,.003,.50,-.007,.72,.004,.92,-.004)
    def tailarc(c,s):
        c.curve('tail',.18,-.24*tail*s,.44,.59*tail*s,.63,.82*tail*s,.87,-.32*tail*s)
    # Weight shifts precede the sound; ear, jaw, head, then body.
    s=side
    c=take(3.9)
    c.row('neck nod look tilt',(.06,-2,-3,-3*s,0),(.15,5,7,h*s*.67,tilt*.44*s),
          (.25,4,3,h*s*.55,tilt*s),(.40,4,5,h*s*.68,.8*tilt*s),
          (.48,2,4,h*s*.32,0),(.55,5,3,-.4*h*s,-.4*tilt*s),(.81,3,4,-.31*h*s,0))
    c.row('U F breath',(.08,-.036,.012,.18),(.20,-.004,-.018,.87),(.43,-.005,-.018,.68),(.60,-.027,0,.14),(.84,-.013,.02,.49))
    flinch(c,.10,s);flinch(c,.43,-s);tailarc(c,s);c.blink(.69)
    if meer:c.row('reachL reachR',(.12,15,8),(.19,23,19),(.49,13,10),(.61,19,22),(.78,10,8))
    if big:c.row('trunk sway',(.18,22,7*s),(.43,18,12*s),(.68,10,-9*s))
    if bird:c.row('flapL flapR',(.14,11,9),(.37,5,4),(.58,8,11))
    c.finish(out,'Alert','Listen')
    c=take(6.9)
    c.row('U neck nod tilt blink',(.09,-.02,-1,-3,1,.25),(.26,-.04,-5,-7,3*s,.91),
          (.38,-.054,-8,-11,5*s,1),(.47,-.056,-9,-14,4*s,1),
          (.53,-.021,2,5,0,.06),(.62,-.024,-1,0,-1,0),(.81,-.041,-5,-8,-3*s,.83),(.88,-.039,-4,-6,-2*s,.68))
    shift(c,.07,.37,.8,s,.045);c.breath();flinch(c,.49,s)
    c.curve('tail',.44,tail*.43*s,.54,-tail*.25*s,.82,-tail*.14*s)
    if hard:c.curve('retract',.42,.75,.56,.22,.82,.58)
    if big:c.curve('trunk',.42,13,.55,24,.86,9)
    c.finish(out,'Drowsy','Nod off')
    c=take(5.7)
    # Smooth scanning in the grazers, several stops in the small sentries.
    c.row('look nod tilt bend',(.12,.46*h*s,4,2*s,3*s),(.24,.51*h*s,3,4*s,4*s),
          (.37,.95*h*s,6,tilt*s,6*s),(.52,.89*h*s,5,.5*tilt*s,6*s),
          (.57 if meer else .66,-.56*h*s,1,-.48*tilt*s,-4*s),
          (.77,-.62*h*s,-2,-.56*tilt*s,-4*s),(.89,-.37*h*s,0,-.33*tilt*s,-2*s))
    if meer or a=='jackal':c.row('look nod',(.31,.44*h*s,1),(.33,.80*h*s,4),(.80,-.64*h*s,-2),(.83,-.88*h*s,5))
    if tall:c.row('neck',(.24,4),(.42,7),(.62,0),(.8,-6))
    if big:c.row('sway trunk',(.37,16*s,11),(.74,-14*s,6))
    c.row('L yaw U',(.33,s*.04,s*2,-.02),(.5,s*.04,s*2,-.019),(.77,-s*.043,-s*2,-.03))
    tailarc(c,-s);flinch(c,.24,-s);flinch(c,.74,s);c.blink(.202,.584);breathe(c)
    c.finish(out,'Watch','Survey')
    c=take(4.8)
    c.row('neck nod look F U',(.13,-3,-6,-3*s,.02,-.034),(.22,-8,-10,.28*h*s,.061,-.061),(.39,-7,-9,.46*h*s,.064,-.062),
          (.59,-8,-11,-.39*h*s,.07,-.078),(.76,-6,-8,-.49*h*s,.065,-.063),(.87,3,4,0,-.03,-.02))
    # Sniff accents take over the nod between the entry and exit poses.
    c.d['nod']={t:v for t,v in c.d['nod'].items() if t<.17 or t>.79}
    for t in (.25,.345,.60,.708):
        c.curve('breath',t-.041,.02,t,.95,t+.038,.13)
        c.curve('nod',t-.035,-9,t,-13,t+.036,-8)
    if big:c.row('trunk sway',(.19,25,10*s),(.35,35,19*s),(.55,29,-9*s),(.74,32,-17*s),(.85,28,-8*s))
    if meer:c.row('reachL reachR',(.16,18,11),(.42,5,9),(.64,13,21),(.86,5,0))
    flinch(c,.78,s);c.blink(.48);tailarc(c,s)
    c.finish(out,'Sniff','Catch scent')
    c=take(4.5)
    c.row('neck nod jaw blink breath',(.12,-3,-6,1,.39,.14),(.24,3,2,5,.78,.31),
          (.46,8,11,22,1,1),(.57,9,12,24,1,.86),(.7,6,6,15,.91,.45),(.77,-1,-4,1,.71,.18),
          (.84,-2,-5,4,.3,.05),(.91,1,2,0,.03,.18))
    c.row('earL earR crest U',(.18,4,3,0,-.031),(.46,ear,ear*.90,8,-.009),(.69,ear*.7,ear,4,-.014),(.8,-3,-2,-5,-.042))
    if big:c.row('trunk sway',(.25,22,-7*s),(.53,36,-19*s),(.8,10,12*s))
    if bird:c.row('flapL flapR',(.29,11,8),(.53,21,26),(.68,15,16))
    tailarc(c,-s);c.finish(out,'Yawn','Yawn')
    c=take(3.6)
    c.row('neck blink U',(.1,-3,.12,-.042),(.23,3,.97,-.042),(.65,2,.97,-.068),(.81,-5,.38,-.046),(.9,2,0,-.018))
    for i in range(beats*2):
        t=.19+.46*i/(2*beats-1); z=(-1)**i*s*(1-.46*i/(2*beats-1))
        c.row('look tilt', (t,h*.69*z,tilt*1.35*z))
        c.row('yaw roll', (t+.038,z*2.25,z*1.6))
        c.row('earL earR crest tail', (t+.072,-ear*z,ear*z,-12*z,-tail*.49*z))
        if big:c.row('sway trunk',(t+.075,-14*z,17+7*z))
        if bird:c.row('flapL flapR',(t+.052,19+13*z,19-13*z))
        if meer:c.row('reachL reachR',(t+.044,12*z,-12*z))
        if hard:c.row('retract',(t+.031,.34+.21*z))
    c.breath();c.finish(out,'Shake', 'Ear fan' if big else 'Ruffle' if bird else 'Shake')

    # A low cat bow, extended wings, standing reach or long neck extension.
    c=take(5.5)
    reach=.36 if feline else .14 if hard else .19
    if not biped:
        for s0,t1,t2,t3,t4 in ((s,.09,.24,.60,.735),(-s,.25,.36,.74,.855)):
            d=leg(True,s0)
            c.step(d,t1,t2,reach,.035*s0,.081,8,4*s0)
            c.step(d,t3,t4,reach,.035*s0,.081,8,4*s0,True)
        depth=-.24 if feline else -.09 if tall else -.13
        c.row('chestU hipU F L arch',(.09,-.050,-.028,0,-s*.055,2),
              (.24,-.095,-.033,.049,s*.038,3),(.38,.83*depth,-.046,.072,.02,0),
              (.51,depth,-.041,.102,0,-4),(.62,.81*depth,-.067,.084,-s*.05,-3),
              (.76,-.093,-.105,.066,s*.038,4),(.88,-.029,-.073,-.033,0,6))
        c.row('nod neck blink',(.24,-4,-2,.2),(.51,5,11 if tall else -3,.84),(.78,10,6,.51),(.86,-4,-1,.03))
        if big:c.row('trunk sway earL earR',(.24,29,-4,3,2),(.48,56,-10,18,16),(.6,47,13,22,25),(.84,18,6,-4,-4))
        if hard:c.curve('retract',.13,.32,.45,0,.58,0,.83,.43)
    else:
        c.row('U L neck nod tilt',(.15,-.059,-s*.055,-3,-6,-1),(.36,-.027,s*.044,5,8,tilt*.76*s),(.54,-.004,s*.03,8,9,3*s),(.75,-.046,-s*.04,1,-5,-3*s),(.88,-.023,0,2,2,0))
        c.row('flapL flapR' if bird else 'reachL reachR',(.14,7,3),(.36,39,18),(.5,47,44),(.61,37,42),(.77,10,18),(.89,1,3))
        c.blink(.37,.63)
    c.row('tail wag',(.26,-tail*.3*s,5),(.48,-tail*.75*s,14),(.72,.36*tail*s,6),(.87,tail*.21*s,1))
    c.breath();c.finish(out,'Stretch','Stretch')

    c=take(6.2);c.breath()
    if a=='lion':
        # Lift the chin before each toss. Weight of the mane catches up later.
        c.row('look neck nod tilt U',(.12,-8*s,-4,-5,-4*s,-.042),(.24,12*s,6,10,7*s,-.018),(.35,18*s,3,4,5*s,-.037),
              (.48,9*s,-3,-4,2*s,-.042),(.58,-16*s,7,11,-6*s,-.013),(.71,-19*s,4,6,-3*s,-.02),(.86,-7*s,5,4,0,-.013))
        c.row('crest earL earR',(.16,-5,5,4),(.28,13,14,11),(.36,-4,-2,-1),(.52,-6,6,8),(.63,15,11,15),(.73,-4,0,2),(.86,5,2,2))
        c.blink(.219,.558);tailarc(c,-s)
    elif a=='cheetah':
        c.row('chestU hipU neck look F L',(.1,-.093,-.051,-4,8*s,.024,-.06*s),(.22,-.137,-.089,-7,11*s,.061,-.053*s),
              (.32,-.19,-.132,-8,7*s,.079,.02*s),(.48,-.22,-.17,-7,2*s,.117,.039*s),
              (.62,-.19,-.149,-7,4*s,.128,.028*s),(.69,-.131,-.11,-2,0,.095,.02*s),
              (.78,-.117,-.094,1,2*s,.059,-.041*s),(.87,-.081,-.041,4,-4*s,.024,-.021*s))
        for d,start,ret,s0 in [(leg(True,s),.12,.72,s),(leg(False,-s),.36,.58,-s)]:
            c.step(d,start,start+.16,.26,.041*s0,.099,4)
            c.step(d,ret,ret+.13,.26,.041*s0,.085,4,0,True)
        c.row('tail wag',(.15,12*s,2),(.39,-21*s,5),(.64,-23*s,1),(.78,17*s,4),(.93,5*s,1));flinch(c,.47,s);c.blink(.85)
    elif a=='jackal' or tank:
        c.row('chestU hipU F neck nod',(.1,-.081,-.029,.011,-4,-4),
              (.22,-.14,-.076,.05,-9,-8),(.64,-.14,-.062,.05,-7,-7),(.77,-.08,-.053,-.016,-2,-2),(.87,-.02,-.02,-.026,6,8))
        for i in range(4 if feline else 2):
            dt=.134 if feline else .268
            t=.136+dt*i;ss=s*(-1)**i if feline else s;d=leg(True,ss)
            r=.248 if feline else .218
            c.row(' '.join(d+x for x in 'FUr'),(t,0,0,0),(t+dt*.26,r*.64,.125,-7),
                  (t+dt*.43,r,.072,5),(t+dt*.57,r*.95,0,-2),
                  (t+dt*.83,-r*.46,0,-7),(t+dt*.99,0,0,0))
            c.row('L look jaw',(t+dt*.22,-ss*.052,ss*4,0),(t+dt*.76,-ss*.026,-ss*4,6))
        if tank:c.row('jaw breath',(.786,0,.12),(.846,8,1),(.88,2,.28),(.92,6,.57))
        flinch(c,.71,-s);c.blink(.77);tailarc(c,s)
    elif tall:
        c.row('neck bend look nod tilt',(.15,3,-3*s,-5*s,6,-4*s),(.28,7,6*s,12*s,10,6*s),(.49,6,7*s,15*s,6,4*s),
              (.58,2,4*s,11*s,3,3*s),(.66,7,7*s,13*s,11,4*s),(.72,4,5*s,9*s,6,3*s),(.84,-4,2*s,6*s,-1,2*s))
        for t in (.34,.42,.68,.78,.86):c.curve('jaw',t-.031,1,t,10,t+.032,0)
        c.row('F U L',(.29,.031,-.016,s*.032),(.52,.042,-.021,s*.039),(.67,.055,-.022,s*.031),(.79,0,-.037,s*.011))
        flinch(c,.6,-s);c.blink(.51,.81);tailarc(c,s)
    elif big:
        c.row('trunk sway neck nod',(.14,-22,3*s,-4,-4),(.29,-33,-5*s,-5,-6),(.41,12,-12*s,1,4),(.54,64,-6*s,7,8),(.64,43,11*s,4,6),(.81,17,16*s,0,-2))
        c.row('earL earR L U',(.26,5,6,-.05*s,-.07),(.48,-5,-3,-.022*s,-.03),(.58,23,18,.02*s,-.013),(.76,14,17,.043*s,-.04),(.89,-3,-1,.011*s,-.02))
        c.blink(.60,.72);tailarc(c,s)
    elif bird:
        c.row('flapL flapR crest',(.12,11,7,-3),(.24,38,32,7),(.36,45,47,13),
              (.44,24,22,5),(.55,47,43,15),(.68,36,39,9),(.78,13,17,3),(.9,5,3,-2))
        c.row('U look bend neck nod',(.19,-.073,8*s,3*s,-7,-5),(.32,-.026,18*s,8*s,4,8),
              (.45,-.085,0,2,-4,-3),(.57,-.008,-14*s,-7*s,7,6),(.73,-.043,-9*s,-3*s,2,5),(.85,-.016,6*s,1,2,1))
        c.blink(.41,.78);tailarc(c,s)
    elif meer:
        c.row('look nod tilt U reachL reachR',(.09,0,-8,1,-.089,-3,-6),(.19,21*s,7,3*s,-.006,23,17),(.39,23*s,4,7*s,-.013,18,16),
              (.45,-17*s,11,-4*s,-.035,11,15),(.54,-19*s,6,-6*s,-.017,12,21),(.61,-27*s,7,-8*s,-.017,13,23),(.79,-22*s,4,-5*s,-.023,10,17),(.83,4*s,-3,2*s,-.06,17,12))
        c.row('L wag',(.21,.063*s,-2),(.4,.054*s,-1),(.54,-.041*s,5),(.74,-.054*s,1))
        c.blink(.36,.71);flinch(c,.257,-s)
    elif hard:
        c.row('retract neck nod tilt U',(.10,.26,-4,-2,0,-.09),(.31,0,8,11,6*s,-.13),(.56,0,10,14,4*s,-.16),(.78,.09,6,9,-4*s,-.14),(.91,.25,-2,1,1,-.06))
        c.row('blink look',(.18,.28,5*s),(.32,.88,7*s),(.57,1,4*s),(.74,.82,-6*s),(.81,.16,-9*s))
        tailarc(c,s)
    # In addition to the silhouette, one shorter beat is unique to each rare.
    accents={
      'sun':('crest',.85,12),'moon':('nod',.83,12),'shadow':('chestU',.85,-.09),
      'lightning':('earL',.919,-13),'thunder':('crest',.87,9),'hurricane':('wag',.87,11),
      'war':('nod',.78,9),'phoenix':('crest',.825,15),'peacock':('flapL',.859,24),
      'thunderbird':('flapR',.857,28),'acacia':('bend',.88,7*s),'amber':('tilt',.82,-5*s),
      'diamond':('look',.90,-12*s),'pharaoh':('nod',.91,11),'sphinx':('earR',.84,14),
      'odin':('look',.849,21*s),'zeus':('crest',.876,14),'blackhole':('tilt',.9,-10*s),
      'star':('nod',.875,14),'storm':('reachL',.886,23),'earth':('neck',.915,-7),
      'lava':('nod',.931,-5),'crystal':('tilt',.854,6),'island':('look',.885,9*s),
      'mesa':('retract',.85,.41),'gemshell':('nod',.903,8),'woodland':('tilt',.9,6*s),
      'ocean':('tail',.905,tail*.74*s),'frost':('breath',.876,.91),
      'sahara':('look',.87,-h*.66*s),'dino':('jaw',.9,11)}
    if coat:
        field,t,v=accents[coat]
        # Splice rather than stack the coat accent onto the release. Leave
        # enough time for its anticipation and follow-through at 24 fps.
        t=min(t,.907)
        c.d[field]={u:x for u,x in c.d.get(field,{}).items() if abs(u-t)>.084}
        c.curve(field,t-.051,v*.19,t,v,t+.05,v*.19)
    c.finish(out,'Habit',special)

    c=take(5.4);breathe(c);tailarc(c,s);c.blink(.39,.79)
    d=leg(False,-s)
    c.row('L U neck nod tilt',(.19,.067*s,-.046,-1,-2,1),(.38,.081*s,-.066,-4,-6,3*s),(.68,.073*s,-.05,-5,-4,4*s),(.85,.023*s,-.025,1,1,2*s))
    if bird:
        c.row('L',(.28,.127*s),(.74,.124*s))
        c.row(d+'F '+d+'U '+d+'r',(.21,0,0,0),(.43,.13,.42,-22),(.69,.13,.42,-22),(.83,0,0,0))
    else:
        c.step(d,.19,.34,.082,-.017*s,.058,-9,-4*s)
        c.step(d,.68,.82,.082,-.017*s,.058,-9,-4*s,True)
    if big:c.row('sway trunk',(.3,13*s,5),(.59,4*s,14),(.72,-6*s,9))
    if hard:c.curve('retract',.41,.44,.67,.41)
    c.finish(out,'Rest','Rest')

    for alt in (False,True):
        hand=-s if alt else s
        z=drop*(.92 if alt else 1.)
        body=dict(U=-z,neck=-5,nod=-6,tilt=hand*(tilt*.68 if alt else 1.4),
                  look=hand*h*(.62 if alt else .16),bend=hand*(5 if alt else 1),
                  L=.022*hand,tail=-hand*tail*(.91 if alt else .49),
                  wag=8,blink=1,breath=.12,earL=ear*.26,earR=ear*.34)
        if tank:body.update(neck=0,nod=0,wag=14)
        if big:body.update(neck=0,nod=0,trunk=31,sway=-17*hand,earL=12,earR=14)
        if hard:body.update(retract=.81 if alt else .5,neck=0,nod=-2,look=2*hand,bend=0)
        if tall:body.update(neck=-17 if alt else -8,bend=9*hand,nod=-11)
        if meer:body.update(reachL=14,reachR=10,neck=-10,nod=-10)
        if bird:body.update(neck=-11,bend=12*hand,nod=-16,look=hand*22,flapL=5,flapR=4)
        poses=[]
        if bird and not alt:
            # Fold the unloaded ankle only after shifting over the support.
            body.update(U=-.072,L=-hand*.13,neck=-7,bend=hand*10)
            p=leg(False,hand)
            body.update({p+'U':.4,p+'F':.108,p+'r':-26,p+'L':.019*hand,p+'y':8*hand})
        else:
            limbs=[(True,hand),(True,-hand),(False,-hand),(False,hand)]
            if biped:limbs=limbs[2:]
            if alt:limbs=limbs[2:]+limbs[:2]
            for i,(front,sign) in enumerate(limbs):
                d=leg(front,sign)
                f=(fore if front else (-hind if not biped else hind))*(.83 if alt and sign==hand else 1.)
                pose=(f,sign*(.043 if biped else .075 if front else .063),
                      .075 if front else .066, (14 if feline else 8) if front else 4 if biped else -7,sign*(7 if front else 5))
                start=.158+i*(.22 if biped else .145)
                end=start+(.193 if biped else .136)
                poses.append((d,start,end,pose))
                body.update({d+name:v for name,v in zip('FLry',pose[:2]+pose[3:])})
        lie,rest,wake=('LieCurl','SleepCurl','Rise') if alt else ('Lie','Sleep','Wake')
        c=Score(kneel*rate*(1.103 if alt else 1.),end=body)
        c.row('blink look nod neck',(.1,.22,-hand*6,-4,-2),(.31,.04,hand*4,2,1),
              (.55,.13,hand*3,-3,-3),(.76,.5,body['look']*.75,body['nod']-1,body['neck']),
              (.91,1,body['look'],body['nod'],body['neck']))
        c.row('tail wag breath',(.17,.37*tail*hand,7,.56),(.38,-.43*tail*hand,14,.27),(.73,-.79*tail*hand,13,.86),(.87,body['tail']*.94,body['wag']+1,.32))
        if bird and not alt:
            c.row('L U',(.12,-.07*hand,-.037),(.24,-.134*hand,-.052),(.48,-.15*hand,-.069),(.81,-.132*hand,-.074))
            c.row(p+'U '+p+'F '+p+'r',(.25,0,0,0),(.36,.16,.05,-8),(.53,.42,.12,-27),(.61,.4,.108,-26))
        else:
            c.row('U F',(.08,-.091*z,-.033),(.225,-.32*z,-.015),(.41,-.56*z,.014),
                  (.66,-.847*z,.009),(.796,-z*1.012,-.007),(.89,-z*.984,0))
            if not biped and not hard:
                j='hipU chestU' if alt else 'chestU hipU'
                c.row(j,(.11,-.025,0),(.3,-.085,.046),(.48,-.073,.043),(.68,-.02,.012),(.8,0,0))
            for d,t1,t2,pose in poses:
                c.step(d,t1,t2,*pose)
                c.row('L',((t1+t2)*.5,.049 if d[-1]=='r' else -.049))
        if big:c.row('trunk sway',(.27,17,-7*hand),(.54,28,-15*hand),(.78,34,-20*hand))
        c.finish(out,lie,('Tuck in' if alt else 'One leg') if bird else 'Curl up' if alt else 'Lie down')
        c=Score((9.5 if alt else 8.5)*rate*tempo,body,body)
        for t,v in ((.035,0),(.199,.87),(.414,-.09),(.501,0),(.724,.76),(.915,-.09),(.965,0)):
            c.row('breath chestU neck nod',(t,.12+v,.012*v,body['neck']+.77*v,body['nod']+.54*v))
        def stir(n,t,v):
            v0=body.get(n,0)
            c.curve(n,t-.059,v0,t,v0+v,t+.04,v0-v*.27,t+.088,v0)
        stir('tail',.38,hand*tail*.19);stir('earR',.62,ear*.38);stir('earL',.81,ear*.25)
        if bird:stir('flapR',.56,4)
        if big:stir('sway',.32,3)
        if meer:stir('reachL',.33,4)
        if hard:stir('retract',.68,.075)
        c.finish(out,rest,'Deep sleep' if alt else 'Sleep')
        c=Score(kneel*rate*(1.067 if alt else .96),body)
        c.row('blink look neck nod breath',(.058,.87,body['look'],body['neck'],body['nod'],.38),
              (.149,.12,hand*6,1,3,.79),(.19,.63,hand*6,3,4,.85),(.27,0,3,3,5,.72),
              (.47,.08,-hand*5,0,-3,.21),(.68,0,-3,2,2,.41),(.84,.28,hand*4,5,7,.83),(.92,.04,2,1,-2,.23))
        c.row('tail wag',(.165,body['tail']*.72,10),(.41,hand*.29*tail,14),(.76,hand*.51*tail,8),(.9,-hand*.23*tail,3))
        if bird and not alt:
            c.row('L U',(.36,-.13*hand,-.082),(.52,-.138*hand,-.09),(.69,-.089*hand,-.057),(.82,.017*hand,-.031))
            c.row(p+'U '+p+'F '+p+'r',(.28,.4,.108,-26),(.44,.22,.07,-9),(.59,0,0,0))
            c.row('flapL flapR',(.32,11,12),(.58,18,16),(.75,7,9))
        else:
            c.row('U F',(.13,-.97*z,-.015),(.26,-.81*z,-.022),(.45,-.66*z,.018),
                  (.64,-.45*z,.021),(.796,-.28*z,.017),(.9,-.071*z,0))
            if not biped and not hard:
                c.row('chestU hipU',(.2,.053,-.04),(.35,.072,-.034),(.56,-.018,.029),(.78,-.04,.022),(.88,0,0))
            for d,a0,b0,pose in reversed(poses):
                t1=1.03-b0;t2=1.03-a0
                c.step(d,t1,t2,*pose,True)
                c.row('L',((t1+t2)*.5,.045 if d[-1]=='r' else -.045))
        if big:c.row('trunk sway',(.21,44,-13*hand),(.66,17,12*hand),(.83,13,5*hand))
        c.finish(out,wake,'Rise' if alt else 'Wake')

    for other in [False,True]:
        c=take(4.6 if other else 5.4)
        hand=-s if other else s
        breathe(c)
        c.row('blink tilt look',(.12,.14,tilt*.3*hand,h*.47*hand),(.27,.75,tilt*.82*hand,h*.86*hand),
              (.41,.41,tilt*.53*hand,h*.69*hand),(.59,.82,tilt*.86*hand,h*.89*hand),(.72,.37,tilt*.55*hand,h*.63*hand),(.85,.12,tilt*.31*hand,h*.35*hand))
        c.row('U F L',(.12,-.043,.005,-.033*hand),(.25,-.079,.028,-.051*hand),(.69,-.076,.033,-.05*hand),(.88,-.021,0,-.014*hand))
        if feline:
            # Clean a lifted front foot, or lick the shoulder. Do not pull
            # the leg all the way to the face with a planted elbow.
            if not other:
                d=leg(True,hand)
                c.row(d+'F '+d+'U '+d+'r '+d+'s',(.133,0,0,0,0),(.21,.089,.109,-7,.021),
                      (.31,.21,.235,13,.053),(.66,.21,.235,13,.047),(.76,.11,.121,3,.025),(.83,0,0,0,0))
                c.row('chestU bend',(.16,-.041,4*hand),(.28,-.108,6*hand),(.68,-.113,6*hand),(.86,-.03,3*hand))
            else:c.row('bend yaw',(.28,11*hand,3*hand),(.66,9*hand,3*hand))
        if hard:c.row('retract',(.15,.62),(.29,.21),(.46,.72),(.64,.13),(.81,.53))
        if big:c.row('trunk sway',(.14,17,10*hand),(.31,42,21*hand),(.48,29,14*hand),(.61,41,20*hand),(.79,17,9*hand))
        if bird:
            c.row('bend neck',(.15,9*hand,-7),(.28,14*hand,-14),(.71,12*hand,-13),(.82,6*hand,-4))
            c.row('flapL flapR' if hand>0 else 'flapR flapL',(.13,8,3),(.26,24,5),(.62,21,4),(.75,14,1))
        if meer:c.row('reachL reachR',(.18,13,15),(.26,36,29),(.41,23,35),(.6,31,28),(.72,15,21),(.79,11,7))
        if tank:c.row('roll yaw',(.25,-3*hand,3*hand),(.46,2*hand,-2*hand),(.62,-3*hand,3*hand),(.78,1*hand,-1*hand))
        if tall:c.row('bend neck',(.2,8*hand,-8),(.31,10*hand,-15),(.67,12*hand,-14),(.78,8*hand,-5))
        angle=-14 if feline else -8
        for t in ((.315,.48,.65) if not other else (.28,.41,.54,.67)):
            c.row('nod jaw',(t-.055,angle*.59,1),(t,angle,7 if not tank else 3),(t+.051,angle*.61,0))
        if feline:c.row('neck',(.24,-12),(.7,-11))
        flinch(c,.74,hand);tailarc(c,-hand)
        names={'lion':('Paw wash','Groom'), 'jackal':('Paw wash','Fur lick'),'cheetah':('Paw wash','Fur lick'),
               'flamingo':('Preen L','Preen R') if side>0 else ('Preen R','Preen L'),'giraffe':('Groom','Ear flick'),
               'rhino':('Mud rub','Shake off'),'tortoise':('Shell rub','Withdraw'),'elephant':('Mud splash','Trunk curl'),'meerkat':('Wash face','Wipe nose')}
        c.finish(out,'Scratch' if other else 'Groom',names[a][other])

    for mode,duration in [('Drink',6.9),('Sip',4.1),('Eat',6.2)]:
        c=take(duration);food=mode=='Eat'
        first,last=(.32,.61) if mode=='Sip' else (.186,.748)
        depth=-.088 if tank else -.14 if tall else -.101
        neck,nod=(-4,-5) if big else (-17,-14) if tall or bird else (-12,-13)
        c.row('U F look neck nod',(first*.42,depth*.47,.02,s*4,neck*.46,nod*.35),
              (first,depth,.062,0,neck,nod),(last,depth,.062,0,neck,nod),
              (last+.11,depth*.6,.034,0,-1,2),(.913,-.021,-.013,-4*s,4,5))
        if big:c.row('trunk sway',(first,-27,0),(last,-27,0),(last+.13,35,s*4),(.94,22,s*6))
        if tall and not food:
            # Place the wide feet in advance, return them after lifting.
            for d,sign,o in [('fl',1,0),('fr',-1,.066)]:
                f=.12*sign;left=.24*sign
                c.step(d,.017+o,.098+o,f,left,.07,0,8*sign)
                c.step(d,.813+o,.905+o,f,left,.07,0,8*sign,True)
        c.row('drink',(first*.44,0),(first,1),(last,1),(last+.128,0))
        if mode=='Drink':
            c.row('drink neck nod',(.394,1,neck,nod),(.463,.64,neck*.49,nod*.53),(.548,1,neck,nod))
            if big:c.row('trunk',(.392,-27),(.47,28),(.55,-27))
        if food:
            for t in (.25,.36,.47,.58,.69,.8,.89):
                c.curve('jaw',t-.034,1,t,11,t+.034,0)
        else:
            for t in ((.374,.68,.852) if mode=='Drink' else (.54,.786)):
                c.row('jaw breath',(t-.06,1,.19),(t,6,.61),(t+.05,0,.18))
        c.blink(.284,.792);flinch(c,.55,-s);tailarc(c,s)
        c.finish(out,mode,mode)
    c=take(4.85)
    for t,b in ((.154,8),(.301,10),(.419,7),(.575,11),(.694,9),(.824,6)):
        c.row('jaw nod tilt',(t-.05,1,0,0),(t,b,-4,2*s),(t+.05,0,1,-2*s))
    c.row('look neck',(.23,s*9,2),(.45,s*7,0),(.71,-s*5,2),(.897,-s*4,5))
    c.blink(.48,.83);tailarc(c,-s);breathe(c)
    if meer:c.row('reachL reachR',(.19,23,16),(.47,17,25),(.76,24,24))
    c.finish(out,'Chew','Chew')
    return out
