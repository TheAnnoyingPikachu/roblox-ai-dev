"""Eclipse Hydra. Three independent intentions ride the same contact solve.
The right head is a low striking head. The left looks for trouble. The
middle calls the others to attention and initiates the breath attacks.
All keys are local to Blender. No gameplay actions are defined here.
"""
import numpy as np
import gait,daily,combat

NOTES="The right head snaps first. The left answers, then all three breathe in unison."
HABIT="The sentries argue over a scent until the middle head silences them."

def spines(g,follow,rot):
    # The heads begin at unequal distances and heights. Spread outwards
    # under load and keep lateral swings at the skull, away from the fork.
    for p,side in [('r',-1),('l',1)]:
        lag=.054 if p=='r' else .086
        for j,(amount,dist,delay) in enumerate(((.37,.23,0.),(.37,.39,.026),(.26,.38,.058))):
            pitch=g(p+'coil',delay)+g('pitch',lag)*-.44
            # Roll changes the head's height by moving its lateral lever.
            spread=g(p+'fan',delay)
            bank=spread*.38-pitch*.14
            yaw=spread*.51+g('bend',lag)*side*.15
            follow(p+'neck'+str(j+1),rot(amount*pitch,side*dist*bank,side*dist*yaw))
        follow(p+'head',rot(g(p+'chin')-.22*g(p+'coil'),g(p+'bank'),g(p+'gaze')))
        follow(p+'Jaw',rot(-.83*g(p+'bite')))
    # Distal follow-through and a small independently posed tip curl.
    # Curved rest tail already turns toward the left hip.
    for i in range(3):
        turn=g('tail',.158+.039*i)
        curl=g('tip',.035*i)
        rise=g('wag',.17+.04*i)
        follow('tail'+str(5+i),rot(-.105*rise,-.09*turn,-.17*turn-.19*curl))

def score(P):
    book=[dict(title=n,hit=f/24,duration=t/24) for n,f,t in [
        ('Triple Fang',19,48),('Eclipse Breath',34,84),('Night Without End',82,144)]]
    clips=gait.build('rhino','rhino',book,P)|daily.build('rhino','rhino',book)|combat.build('rhino','rhino',book)
    # Weight-bearing tracks retain their measured contact intervals. Reduce
    # lateral motion of the central head and restrain the long tail's base.
    for key,(d,tr,label) in clips.items():
        for ch,m in [('tail',.48),('wag',.43),('bend',.46),('look',.76),('tilt',.53),('earL',.32),('earR',.34),('neck',.82)]:
            if ch in tr:tr[ch]=[(t,x*m) for t,x in tr[ch]]
        for p,s in [('r',-1),('l',1)]:
            for ch,src,m in [('coil','neck',.45 if p=='r' else .58),('gaze','look',.32),('bank','tilt',-.3),('chin','nod',.52)]:
                if src in tr:tr[p+ch]=[(t,m*x) for t,x in tr[src]]
    def label(key,title):
        d,tr,_=clips[key]
        clips[key]=(d,tr,title)
    def cue(key,times,finish=None,start=None,**poses):
        d,tr,_=clips[key]
        for ch,values in poses.items():
            assert len(values)==len(times),(key,ch)
            tr[ch]=[(0.,(start or {}).get(ch,0.))]+[(d*t,float(x)) for t,x in zip(times,values)]+[(d,(finish or {}).get(ch,0.))]
    # Movement. Independent vigilance cycles. The three necks counter
    # each other rather than travelling in a single rigid fan.
    label('idle','Three sentries')
    for k,r,l in [
        ('idle',(-16,-9,5,8,-6),(-3,8,15,-4,2)),
        ('walk',(-8,-3,5,2,-4),(4,9,3,-6,-4)),
        ('Trot',(-5,3,6,-3,-5),(4,6,-1,-5,2)),
        ('Run',(-3,-4,-2,3,2),(5,2,-4,-2,1)),
        ('Sprint',(-2,1,2,1,-2),(2,1,-3,-1,2)),
        ('Reverse',(-9,-19,-13,-6,5),(6,2,12,19,8)),
        ('Accel',(-8,-13,-4,2,1),(3,11,8,2,-2)),
        ('Brake',(-3,2,4,-5,-9),(2,6,-5,2,8)),
        ('Stop',(4,-6,-13,-4,2),(-4,5,11,4,-2)),
        ('Turn',(3,6,9,2,-4),(9,17,11,5,-2)),
        ('Left',(-5,2,8,12,3),(13,16,9,4,-3)),
        ('Right',(-11,-16,-9,-6,3),(6,1,-4,-11,-4)),
        ('Sharp',(6,-4,-11,-6,3),(-6,-15,-7,5,8)),
        ('Jump',(-4,-8,-3,4,2),(3,7,1,-4,-1)),
        ('Land',(3,-3,-6,-1,3),(-4,1,8,4,-2))]:
        cue(k,(.14,.33,.49,.69,.85),rgaze=r,lgaze=l,tip=(4,-8,6,11,-4))
    cue('idle',(.1,.31,.39,.54,.7,.82,.94),rcoil=(-3,-6,0,5,-2,1,3),lcoil=(2,6,4,-3,1,4,-2),
        rbite=(1,4,1,0,0,3,0),lbite=(0,0,1,4,0,0,1))
    # Scent, head shakes and mirrored vigilance. Each head has an independent
    # lower jaw rather than a delayed copy of the central mouth.
    for key,r,l,mouth,reply in [
        ('Alert',(5,8,4,1,-2),(2,5,9,5,-1),(1,7,3,0,0),(0,0,5,1,0)),
        ('Drowsy',(-3,-9,-7,-15,-6),(3,-2,-10,-7,-12),(0,3,0,4,1),(1,1,3,0,1)),
        ('Watch',(-7,2,7,-3,4),(4,8,-6,2,6),(5,1,0,4,0),(0,5,2,0,3)),
        ('Sniff',(-6,-17,-14,-6,1),(-3,-5,-11,-14,4),(1,6,3,1,0),(0,1,2,6,0)),
        ('Yawn',(2,8,5,-5,-2),(-3,-4,6,9,2),(8,23,12,0,0),(0,0,7,21,5)),
        ('Shake',(6,-4,5,-6,2),(-5,7,-3,4,-4),(4,6,3,5,1),(2,3,7,3,1)),
        ('Stretch',(4,9,6,-9,-2),(-4,5,11,3,-4),(1,5,9,2,0),(0,2,7,9,0)),
        ('Rest',(-5,-13,-11,-14,-6),(2,-5,-8,-11,-4),(0,1,3,1,0),(1,1,3,1,0)),
        ('Groom',(-1,6,5,2,-3),(-3,-16,-9,-14,-2),(0,3,2,1,0),(1,5,1,7,0)),
        ('Scratch',(-6,-12,-7,-14,2),(5,7,-3,4,3),(1,6,1,7,1),(2,2,4,1,0)),
        ('Drink',(-5,-4,4,-2,3),(1,6,4,2,-1),(2,5,1,0,0),(0,1,0,4,2)),
        ('Sip',(1,3,5,-3,2),(-3,-4,3,2,4),(0,1,3,0,0),(0,5,2,1,0)),
        ('Eat',(-1,6,4,3,-4),(-4,-8,0,4,1),(1,4,2,5,0),(2,4,1,7,1)),
        ('Chew',(0,-2,3,2,0),(-3,1,3,-4,1),(6,1,7,1,5),(1,5,1,6,1))]:
        cue(key,(.13,.29,.49,.68,.87),rcoil=r,lcoil=l,rbite=mouth,lbite=reply,
            rfan=(2,6,2,7,3),lfan=(3,2,7,3,4),tip=(3,-4,3,7,-1))
    label('Groom','Preen scales')
    label('Scratch','Loosen scales')
    cue('Groom',(.15,.34,.45,.61,.79),lgaze=(6,19,12,21,5),lchin=(2,-10,-4,-9,1))
    cue('Scratch',(.17,.31,.44,.59,.76),rgaze=(-6,-20,-9,-17,-5),rchin=(2,-7,1,-9,0))
    cue('Watch',(.14,.3,.53,.66,.81),rgaze=(-7,-17,-12,-3,6),lgaze=(2,5,13,19,6))
    # The arguing sentries briefly turn to the centre. One sharp call
    # from above interrupts them and both turn outward again.
    clips['Habit']=(6.75,{},'A disagreement')
    cue('Habit',(.08,.19,.28,.36,.43,.52,.62,.69,.74,.85,.94),
        rgaze=(-5,9,16,11,7,14,13,-5,-14,-8,-3),lgaze=(5,2,-6,-15,-13,-10,-15,3,12,18,9),
        rcoil=(-4,4,9,-3,-4,7,3,-9,-5,3,1),lcoil=(2,-4,-3,6,7,2,6,-7,-8,1,3),
        rbite=(0,3,15,0,1,11,1,0,0,2,0),lbite=(0,0,1,4,14,1,11,0,0,0,1),
        look=(0,-7,-9,0,8,3,0,1,0,2,-3),neck=(-1,-4,-5,-1,-3,-7,6,-6,-4,3,1),
        jaw=(0,0,0,1,0,1,19,4,0,2,0),U=(-.01,-.026,-.052,-.023,-.041,-.07,-.03,-.085,-.045,-.022,-.01),
        L=(-.01,-.03,-.045,.02,.043,0,0,0,.02,-.015,0),tail=(-2,4,6,0,-7,2,9,-8,-1,4,1),
        breath=(.15,.66,.47,.21,.68,.99,.36,.13,.24,.64,.2))
    for down,asleep,rise,depth in [('Lie','Sleep','Wake',-19),('LieCurl','SleepCurl','Rise',-25)]:
        rest={'neck':depth,'rcoil':depth*.84,'lcoil':depth*.98,'rgaze':-8,'lgaze':9,'nod':-8}
        cue(down,(.22,.46,.68,.87),finish=rest,neck=(-3,-6,depth*.48,depth*.9),nod=(3,1,-4,-7),
            rcoil=(-1,-8,depth*.74,depth*.86),lcoil=(2,-3,depth*.52,depth*.88),rgaze=(-2,-8,-11,-9),lgaze=(4,10,14,9))
        cue(asleep,(.14,.33,.53,.69,.86),start=rest,finish=rest,
            **{n:[x+y for y in ((.3,1.,.1,.6,.1) if n in ('neck','lcoil','rcoil') else (0,0,1,0,0))] for n,x in rest.items()})
        cue(rise,(.12,.27,.53,.78),start=rest,neck=(depth*.95,depth*.69,-4,4),nod=(-6,-2,3,6),
            rcoil=(depth*.81,depth*.7,-3,5),lcoil=(depth*.75,-5,6,1),rgaze=(-11,-8,-5,4),lgaze=(12,17,8,-2))

    # Separate side bites, central snap and sustained breath. The jaw of a
    # biting head shuts on the impact frame while breath jaws stay open.
    for key,name,lead in [('attack','Right bite','r'),('Claw','Left bite','l'),('Heavy','Crushing bite',''),('magic','Night breath','')]:
        label(key,name)
        d,tr,_=clips[key]
        h=(.42 if lead else .92)/d
        tm=(.28*h,.57*h,.84*h,h,h+.09,h+.26,h+.47)
        cue(key,tm,neck=(1,6,1,-4,-1,3,1),jaw=(0,2,4,3,1,3,0),bend=(0,1,0,-2,1,0,0),
            rcoil=(-2,4,-1,4,6,-3,2),lcoil=(2,-2,2,5,4,-1,3),
            rfan=(1,3,6,8,6,4,1),lfan=(3,5,3,7,8,3,2))
        neck,jaw=(lead+'coil',lead+'bite') if lead else ('neck','jaw')
        cue(key,tm,**{neck:(1,9,0,-16,-15,-4,3) if key!='magic' else (2,9,4,-6,-5,-4,2),
                      jaw:(1,9,22,1,0,5,1) if key!='magic' else (0,2,14,22,22,14,4)})
    # Impact windows 19-22, 34-38 and 82-87 are in the source film's 24-Hz clock.
    cue('pounce',tuple(t/48 for t in (4,9,14,19,22,27,33,40)),
        neck=(0,4,8,-15,-15,-5,2,1),jaw=(1,7,22,1,0,6,3,0),
        rcoil=(7,1,-17,-7,-1,4,1,-1),rbite=(4,20,1,3,2,0,0,0),
        lcoil=(1,4,5,8,0,-15,-3,4),lbite=(1,0,1,9,21,0,3,1),
        rgaze=(-6,2,9,3,-4,-8,-1,2),lgaze=(4,8,4,1,-2,-10,-4,3))
    cue('flare',tuple(t/84 for t in (7,15,25,34,38,46,55,63,74)),
        neck=(1,6,11,-8,-8,-6,-3,1,3),jaw=(1,4,12,21,21,19,14,4,0),
        rcoil=(4,8,1,-8,-8,-6,0,3,-1),lcoil=(-2,4,7,-5,-5,-7,-4,3,1),
        rbite=(1,5,16,21,21,17,6,1,0),lbite=(0,1,9,20,20,21,17,7,1),
        rgaze=(-9,-12,-4,5,5,10,-4,-9,1),lgaze=(4,13,8,-5,-5,2,9,7,-2),
        bend=(-2,-3,-2,-5,-5,2,6,4,-2))
    cue('sunfall',tuple(t/144 for t in (10,21,32,42,56,68,76,82,87,99,110,123,135)),
        rcoil=(-4,7,-8,-1,7,-11,8,-13,-13,-8,0,4,-1),
        lcoil=(1,-4,5,-9,7,-8,5,-10,-10,-7,-3,5,1),
        neck=(4,0,-3,6,10,-5,9,-14,-14,-9,-5,4,2),
        rbite=(1,19,2,1,1,3,14,23,23,19,3,1,0),
        lbite=(0,1,18,1,1,1,10,22,22,17,8,1,0),
        jaw=(0,0,1,8,19,1,12,24,24,21,14,2,0),
        rfan=(2,6,8,4,7,9,6,2,2,6,8,2,1),
        lfan=(1,4,8,9,6,7,4,2,2,8,7,3,1),
        tail=(3,-7,6,-5,-10,4,11,-3,-3,-11,4,8,-2),
        tip=(2,6,-4,8,8,-5,-9,4,4,8,-6,2,1))
    cue('Battle',(.12,.26,.39,.54,.72,.88),rgaze=(-4,-15,3,5,-7,0),lgaze=(9,4,2,12,6,-2),
        rbite=(1,8,0,3,0,1),lbite=(0,2,1,9,2,1),rfan=(4,7,3,1,4,2),lfan=(2,4,1,6,5,1))
    cue('Guard',(.16,.31,.46,.61,.79),rcoil=(-6,-14,-16,-11,-3),lcoil=(-3,-10,-13,-8,-4),
        rgaze=(-4,4,11,8,1),lgaze=(3,-6,-10,-9,-1))
    for key,a,b in [('hit',-4,8),('RecoilR',(11),-8)]:
        cue(key,(.07,.17,.25,.39,.62,.83),rcoil=(a,a,b,3,-3,2),lcoil=(2,b,b,a,2,1),
            rbite=(2,9,5,1,3,1),lbite=(1,3,8,4,1,0))
    for key,times in [('die',(.1,.23,.37,.54,.68,.82)),('Knockout',(.06,.12,.19,.31,.45,.61))]:
        cue(key,times,finish={'rcoil':-21,'lcoil':-18,'neck':-26,'nod':-7,'jaw':2,'rbite':3,'lbite':1},
            rcoil=(5,1,-11,-21,-19,-21),lcoil=(2,4,-2,-8,-16,-18),neck=(3,6,-4,-9,-20,-26),
            nod=(0,5,-4,-2,-9,-7),rbite=(4,12,7,2,4,3),lbite=(1,4,9,4,2,1),jaw=(2,8,9,4,1,2))
    cue('win',(.11,.22,.33,.46,.58,.72,.86),neck=(-4,2,4,11,9,3,-1),
        rcoil=(0,8,4,-4,5,2,-2),lcoil=(-2,-3,8,4,6,5,2),jaw=(1,2,6,21,17,7,1),
        rbite=(4,18,4,3,13,3,0),lbite=(0,5,18,2,12,8,2))
    return book,clips
