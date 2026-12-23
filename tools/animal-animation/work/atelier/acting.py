"""Individual living poses for the animation review.
'Act' keys are percent time, gaze, chin, two anatomy controls, lateral weight
in percent of leg height, and lean down in percent of leg height.
'Watch' keys are percent time, gaze, chin and roll. Paces are in seconds.
Each note refers to the Habit clip. All gestures ease to and from neutral.
"""
from daily import Score
ACTS={}
NOTES={}
def part(k,title,seconds,act,watch,beats,note):
    ACTS[k]=(title,seconds,act,watch,beats)
    NOTES[k]=note

# Rhino. Neck pitch and horn bank follow the shoulder loading.
part('rhino','Rake the soil',6.4,
 [(9,4,-3,-2,1,-3,3),(21,8,-8,-6,3,-6,9),(32,5,-9,-8,1,-4,11),(46,0,-5,-3,-3,2,5),(61,-7,-7,-7,-4,5,10),(69,-8,-8,-6,-2,4,8),(76,-2,5,3,4,1,3),(89,0,2,0,1,-1,1)],
 [(12,4,1,2),(27,11,4,4),(51,12,2,1),(68,3,-3,0),(83,-7,-1,-2)],(5.8,23,62,1),
 'Scrapes with one foot, then the other, before lifting its horn.')
part('rhino_lava','Hot snort',4.8,
 [(12,-6,1,2,-2,2,3),(22,-4,-7,-6,-4,5,9),(31,0,7,6,2,0,2),(38,1,3,2,1,-1,5),(53,5,-6,-4,2,-3,8),(60,2,8,5,3,1,2),(72,-2,3,1,-1,0,4),(84,-5,2,0,-3,1,3)],
 [(10,-6,2,-2),(15,-10,4,-4),(34,-10,5,-2),(47,8,2,1),(63,13,5,4),(81,8,1,1)],(4.3,19,53,-1),
 'Builds pressure through the shoulders and releases two short snorts.')
part('rhino_earth','Horn furrow',7.6,
 [(11,-4,-3,-3,1,1,4),(28,-10,-7,-6,-4,-4,10),(38,-9,-8,-7,-3,-5,11),(59,9,-8,-7,5,5,11),(69,12,-4,-3,5,5,8),(79,8,4,1,1,2,4),(91,1,3,2,-2,0,1)],
 [(20,-4,-4,1),(42,-12,-2,-5),(54,-10,1,-5),(71,3,3,-1),(85,7,-4,3)],(6.6,31,73,-1),
 'Sweeps the horn low in a slow arc with a heavy weight transfer.')
part('rhino_sahara','Sand shake',6.9,
 [(14,8,-5,-2,3,2,4),(30,3,-7,-3,6,3,7),(38,-9,2,1,-6,-2,5),(45,9,1,1,5,2,5),(52,-7,1,0,-4,-2,4),(59,4,1,1,2,1,3),(76,6,5,3,1,1,2),(90,4,3,0,0,0,1)],
 [(12,3,4,1),(24,10,3,3),(41,12,-1,4),(50,9,-2,2),(74,-9,2,-2),(88,-9,2,-1)],(7.1,27,56,1),
 'Rolls sand from the brow and raises its muzzle into the breeze.')
part('rhino_crystal','Catch light',6.1,
 [(10,0,-3,-3,0,1,4),(24,6,3,1,4,2,2),(38,10,6,4,6,3,2),(51,10,4,5,3,2,2),(62,1,3,2,-1,0,4),(75,-9,6,4,-5,-4,2),(86,-7,5,2,-4,-2,2)],
 [(17,3,2,1),(25,4,5,4),(33,5,5,3),(51,-6,6,-3),(61,-10,3,-5),(79,-3,-1,0)],(5.9,36,72,1),
 'Tilts the crystal horn to catch light on alternate facets.')

# Giraffes. The base of the neck bends first, then the chin follows.
part('giraffe','Strip leaves',7.4,
 [(14,4,2,3,2,1,3),(31,11,8,7,6,3,1),(40,13,10,8,7,4,2),(45,11,5,5,6,3,4),(53,9,8,7,5,3,2),(64,3,1,1,2,1,4),(79,-3,-4,-3,-2,-1,4),(88,-6,-1,-2,-3,-1,2)],
 [(19,7,3,3),(36,16,1,4),(55,11,-3,2),(71,-5,4,-3),(84,-8,4,-1)],(7.1,34,66,1),
 'Nips twice at high branches and pulls a mouthful of leaves down.')
part('giraffe_amber','Inspect resin',8.1,
 [(13,-5,3,2,-3,0,2),(24,-11,5,3,-6,-3,2),(35,-13,2,2,-7,-3,3),(50,-10,-4,-2,-5,-2,5),(57,-6,1,0,-3,-1,3),(68,-10,-5,-4,-4,-2,5),(81,2,4,4,1,1,2),(92,3,3,2,2,1,1)],
 [(18,-5,3,-1),(32,-7,2,-4),(40,-13,-1,-5),(60,-11,-4,-3),(77,9,2,3)],(6.8,21,62,-1),
 'Traces a branch down, hesitates, and leans back in to investigate.')
part('giraffe_acacia','Canopy sweep',8.8,
 [(10,0,3,2,0,0,3),(22,12,6,6,7,3,2),(37,15,8,7,8,4,2),(51,4,7,7,4,2,1),(67,-11,7,5,-6,-3,2),(73,-13,4,4,-7,-4,3),(80,-9,7,6,-5,-3,2),(91,-1,1,2,-1,0,2)],
 [(17,6,4,2),(26,12,8,2),(44,14,5,1),(58,-3,2,-1),(71,-10,-2,-4),(86,-5,1,-2)],(7.8,27,74,1),
 'Browses both sides of the canopy in one broad sweep.')
part('giraffe_diamond','Turn the crown',6.8,
 [(12,-5,-2,-1,-3,-1,3),(23,-11,3,4,-7,-2,2),(36,-9,8,6,-5,-1,1),(48,1,9,8,0,0,1),(55,8,6,6,4,2,2),(72,11,7,5,6,3,2),(82,8,-1,1,3,1,3),(92,4,-3,-2,1,0,2)],
 [(11,-6,2,-1),(29,-15,5,-4),(39,-12,6,-2),(59,7,4,1),(72,10,2,4),(84,5,3,0)],(6.1,32,69,-1),
 'Lifts its crown into a poised turn and finishes with a small bow.')

# Flamingos. Separate wing controls preserve stagger between the folds.
part('flamingo','Wing balance',5.9,
 [(12,6,-2,8,4,2,4),(23,9,3,28,11,6,4),(35,3,5,39,24,9,3),(51,-7,3,24,20,9,3),(66,-10,-4,16,28,6,6),(75,-3,-2,9,22,1,5),(87,4,3,5,6,-2,1)],
 [(17,7,-2,5),(28,15,5,8),(36,18,3,7),(55,12,3,1),(67,-12,-3,-6),(79,-14,-3,-3)],(5.9,28,71,1),
 'Balances over one leg as the near wing leads the far wing.')
part('flamingo_frost','Snow mantle',7.0,
 [(11,-4,-4,6,8,0,4),(31,-8,-8,18,20,-2,7),(41,-7,-7,25,28,-2,7),(55,-1,6,42,40,0,2),(64,0,8,37,34,0,1),(72,6,3,16,20,2,4),(86,9,-4,7,11,3,4)],
 [(16,-8,3,-5),(30,-14,0,-8),(46,-16,-4,-5),(57,-8,-6,-2),(72,9,-3,5),(84,11,-1,4)],(6.8,25,57,-1),
 'Draws the neck under raised wings and slowly unfurls both sides.')
part('flamingo_peacock','Courtship fan',7.8,
 [(13,-6,-3,4,13,2,5),(25,-13,2,13,34,4,3),(34,-16,6,18,43,5,1),(46,0,5,39,41,0,1),(56,14,6,46,21,-5,2),(64,15,3,43,16,-4,3),(78,4,-8,33,31,-1,8),(90,0,-3,9,8,0,4)],
 [(14,-9,1,-5),(27,-11,4,-8),(36,-4,3,-4),(54,11,4,7),(68,15,2,8),(83,9,-4,4)],(6.1,35,73,-1),
 'Presents each wing in turn and bows with both wings open.')
part('flamingo_phoenix','Feather flare',5.4,
 [(13,1,-5,4,4,0,7),(24,3,-9,13,11,1,10),(35,6,7,45,43,2,2),(44,9,9,42,45,2,1),(52,8,0,17,21,2,6),(62,0,7,39,36,0,2),(75,-6,5,23,22,-1,3),(87,-5,-2,7,10,-2,4)],
 [(12,7,5,2),(22,12,8,5),(39,10,6,1),(51,-7,6,-3),(62,-13,4,-5),(82,-3,2,0)],(5.1,22,61,1),
 'Dips into two powerful wing lifts with a floating recovery.')
part('flamingo_thunderbird','Wing drum',4.7,
 [(12,-8,-1,5,8,2,3),(23,-11,4,15,37,4,2),(29,-7,-5,9,13,2,6),(38,5,4,39,18,-4,2),(45,7,-5,14,11,-3,6),(57,0,6,42,42,0,2),(68,0,-4,12,15,0,7),(80,-4,4,18,13,1,2),(89,-5,2,7,5,1,1)],
 [(13,-8,4,-4),(22,-16,5,-7),(38,-15,2,-1),(46,9,5,5),(65,13,3,6),(73,6,-4,2),(87,-5,1,-1)],(4.1,31,63,-1),
 'Answers two alternating wing beats with a heavier double beat.')

PAIR={'rhino':'neck tilt','giraffe':'neck bend','flamingo':'flapL flapR','meerkat':'reachL reachR','tortoise':'retract tilt','lion':'crest tail','cheetah':'tail wag','jackal':'earL earR','elephant':'trunk sway'}
BREADTH={'rhino':7,'giraffe':10,'flamingo':4,'meerkat':7,'tortoise':3,'lion':18,'cheetah':25,'jackal':16,'elephant':7}
def _phrase(c,species,t,sign,gain=1):
    # The small trailing motion belongs to the free feature, never the stance.
    name={'flamingo':'crest','elephant':'earL' if sign>0 else 'earR','tortoise':'wag','meerkat':'tilt','lion':'earL' if sign>0 else 'earR','cheetah':'earR' if sign>0 else 'earL','jackal':'tilt','rhino':'earL' if sign>0 else 'earR','giraffe':'earR' if sign>0 else 'earL'}[species]
    h={'flamingo':8,'elephant':16,'tortoise':4,'meerkat':5*sign,'lion':8,'cheetah':11,'jackal':7*sign,'rhino':8,'giraffe':9}[species]*gain
    c.curve(name,t-.065,0,t,h,t+.055,-h*.27,t+.108,0)

def _habit(k,sp,clips):
    title,t,poses,_,(_,i,j,side)=ACTS[k]
    c=Score(t)
    for f,look,nod,a,b,shift,sink in poses:
        u=f*.01
        c.row('look nod '+PAIR[sp]+' L U yaw',(u,look,nod,a,b,shift*.01,-sink*.01,look*.095))
        if sp not in ('rhino','giraffe'):c.curve('neck',u,nod*(.72 if sp=='flamingo' else .44))
        if sp in ('lion','cheetah','jackal','rhino','elephant'):
            c.row('chestU arch F',(u,-sink*.0029,(-sink*.29+nod*.09),sink*.004))
        if sp=='flamingo':c.row('bend tilt',(u,look*.31,look*.34))
        if sp=='tortoise':c.curve('neck',u,nod*.47)
        if sp not in ('lion','cheetah'):c.curve('tail',min(.96,u+.03),-look*.36+shift*.52)
    c.breath()
    c.blink(i*.01,(j+4)*.01)
    _phrase(c,sp,i*.01,side)
    _phrase(c,sp,j*.01,-side,.72)
    if k=='rhino':
        for d,x in [('fl',.14),('fr',.5)]:
            c.row(d+'F '+d+'U '+d+'r',(x,0,0,0),(x+.065,.11,.085,-7),(x+.102,.14,.032,2),(x+.12,.13,0,0),(x+.188,-.044,0,-4),(x+.215,-.028,.03,-5),(x+.25,0,0,0))
    elif k=='rhino_lava':
        c.row('jaw breath',(.21,0,.92),(.31,8,.2),(.37,0,.08),(.52,0,1),(.6,6,.11),(.68,0,.05))
    elif k=='flamingo':
        c.row('brU brF brr',(.2,0,0,0),(.31,.19,.05,-9),(.38,.245,.09,-16),(.51,.245,.09,-16),(.63,.115,.05,-7),(.71,0,0,0))
    elif sp=='giraffe':
        for u in {'giraffe':(.391,.545,.718,.821),'giraffe_acacia':(.277,.356,.657,.752,.855),'giraffe_amber':(.343,.666),'giraffe_diamond':(.715,)}[k]:
            c.curve('jaw',u-.036,1,u,8,u+.036,0)
    elif sp=='cheetah':
        for d,a,b,start,end,l,f in {
            'cheetah':[('fl',.11,.28,.7,.84,.026,.18),('br',.32,.43,.52,.65,-.018,.11)],
            'cheetah_thunder':[('fr',.19,.31,.54,.69,-.026,.15)],
            'cheetah_lightning':[('fl',.24,.37,.58,.72,.024,.14)]
        }[k]:
            c.step(d,a,b,f,l,.066,4)
            c.step(d,start,end,f,l,.066,4,0,True)
    elif sp=='jackal':
        for d,u in {'jackal_odin':[('fl',.26)],'jackal_zeus':[('fr',.15),('fl',.34),('fr',.53)],'jackal_sphinx':[],'jackal_pharaoh':[('fl',.36)]}[k]:
            c.row(d+'F '+d+'U '+d+'r',(u,0,0,0),(u+.046,.085,.08,-4),(u+.078,.125,.021,3),(u+.09,.12,0,2),(u+.135,-.04,0,-3),(u+.159,-.03,.023,-4),(u+.184,0,0,0))
    elif sp=='lion':
        for u in {'lion':(.35,.535),'lion_moon':(.45,.69),'lion_shadow':(.38,),'lion_sahara':(.43,.64)}[k]:
            c.curve('jaw',u-.052,0,u,10,u+.078,0)
    c.finish(clips,'Habit',title)

def _watch(k,sp,clips):
    _,_,_,poses,(t,i,j,s)=ACTS[k]
    c=Score(t)
    for f,look,pitch,roll in poses:
        u=f*.01
        c.row('look nod tilt',(u,look,pitch,roll))
        c.row('neck bend L U yaw',(u+.023,pitch*.58,look*.25,look*.002,-.014-abs(roll)*.001,look*.11))
        c.curve('tail',u+.065,-BREADTH[sp]*look*.029)
        if sp=='meerkat':c.row('reachL reachR',(u+.031,11+roll,12-roll))
        if sp=='elephant':c.row('trunk sway',(u+.049,11+pitch,look*.87))
        if sp=='tortoise':c.curve('retract',u+.038,max(0.,.086-pitch*.033))
        if sp=='flamingo':c.row('flapL flapR',(u+.045,6+roll*.58,6-roll*.58))
    c.blink((i-4)*.01,(j+2)*.01)
    c.breath()
    if sp not in ('meerkat','jackal'):
        _phrase(c,sp,(i+4)*.01,s,.76)
        _phrase(c,sp,(j+5)*.01,-s,.5)
    else:
        c.row('earL earR',(.09,6,3),(i*.01,10+5*s,7-7*s),(.45,-3,0),(j*.01,9-8*s,12+6*s),(.87,3,-4))
    c.finish(clips,'Watch','Keep watch')

def _accents(k,sp,clips):
    # Retime the entire skeletal score together. Keys at the water surface,
    # exact toe positions, and both endpoints stay in phase.
    _,_,poses,_,(span,i,j,s)=ACTS[k]
    eye=i*.01
    ear=j*.01
    lead=poses[1][0]/100
    follow=poses[-2][0]/100
    move={'flamingo':'crest','meerkat':'earL','jackal':'earR','lion':'crest','cheetah':'earL','rhino':'earR','giraffe':'earL','elephant':'earR','tortoise':'wag'}[sp]
    height={'flamingo':5,'meerkat':7,'jackal':9,'lion':5,'cheetah':7,'rhino':5,'giraffe':5,'elephant':9,'tortoise':3}[sp]
    changes={
        'Alert':(eye*.58,1,'tail',-.31),'Drowsy':(ear-.13,.52,'wag',.25),
        'Sniff':(lead+.23,.72,'tail',-.42),'Yawn':(ear+.11,-.51,'wag',.49),
        'Shake':(follow+.06,.7,'wag',.65),'Stretch':(ear,.61,'tail',-.18),
        'Rest':(eye+.07,.66,'tail',.45),'Lie':(lead,.65,'tail',.24),
        'Sleep':(ear+.05,.34,'tail',.22),'Wake':(eye*.64,1.12,'tail',-.42),
        'LieCurl':(ear-.1,.45,'tail',-.26),'SleepCurl':(eye+.2,.43,'tail',-.27),
        'Rise':(ear,.78,'tail',.32),'Groom':(eye,.51,'tail',-.28),
        'Scratch':(ear-.04,.75,'wag',.43),'Drink':(eye+.12,.71,'wag',.33),
        'Sip':(ear+.1,.8,'tail',.26),'Eat':(lead+.2,-.67,'tail',.36),
        'Chew':(ear,.77,'wag',.36)}
    for take,(u,g,trail,amp) in changes.items():
        seconds,tracks,title=clips[take]
        middle=.42+eye*.3
        adjust=(lead-.22)*.23+(ear-.63)*.09
        if take in ('Drink','Sip','Eat'):adjust=0.
        def retime(x):
            delta=adjust*min(x/middle,(1.-x)/(1.-middle))
            return seconds*(x+delta)
        c={n: [(retime(t/seconds),v) for t,v in row] for n,row in tracks.items()}
        for n,h,flux in [(move,height*g,0.),(trail,amp*(BREADTH[sp] if trail=='tail' else 5)*s,.052)]:
            center=min(.86,max(.14,u+flux))
            start=center-.09
            end=center+.116
            row=c.get(n,[(0.,0.),(seconds,0.)])
            # Sample the pre-existing trajectory at each additional cue and
            # preserve the native values at the two joins.
            pts=[t for t,v in row]
            for a in [start,center,center+.054,end]:
                cue=retime(a)
                if min(abs(p-cue) for p in pts)>.021:pts.append(cue)
            pts.sort()
            def at(t):
                for (t0,x0),(t1,x1) in zip(row,row[1:]):
                    if t0<=t<=t1:
                        f=(t-t0)/(t1-t0)
                        return x0+(x1-x0)*f
                return 0.
            def flick(t):
                if t<retime(start) or t>retime(end):return 0.
                if t<retime(center):return h*(t-retime(start))/(retime(center)-retime(start))
                if t<retime(center+.054):return h*(1-1.22*(t-retime(center))/(retime(center+.054)-retime(center)))
                return -.22*h*(retime(end)-t)/(retime(end)-retime(center+.054))
            c[n]=[(t,at(t)+flick(t)) for t in pts]
        # Dampen the shortest shakes and let extra mass settle on the ear tips.
        if take=='Shake' and sp in ('meerkat','cheetah','jackal'):
            factors={'look':.69,'tilt':.67,'reachL':.81,'reachR':.81,'earL':.76,'earR':.76,'crest':.75}
            c={n:[(t,x*factors.get(n,1.)) for t,x in row] for n,row in c.items()}
        clips[take]=(seconds,c,title)

def direct(k,clips):
    if k not in ACTS:return clips
    sp=k.split('_')[0]
    _habit(k,sp,clips)
    _watch(k,sp,clips)
    _accents(k,sp,clips)
    return clips

# Meerkats. Forearm sweeps lead the gaze on a reach and trail on a startle.
part('meerkat','Spot a beetle',4.6,
 [(9,6,-4,4,6,2,5),(18,14,-9,9,13,4,8),(27,16,-7,23,9,5,9),(34,13,-7,8,27,3,8),(46,-4,-5,17,12,-2,7),(57,-12,1,5,9,-3,3),(63,-16,8,18,16,-2,1),(78,6,7,13,12,1,1),(88,9,3,7,8,2,3)],
 [(11,9,-2,5),(20,19,3,8),(30,21,4,7),(41,-8,3,-5),(52,-19,1,-8),(73,-20,-2,-4),(84,9,5,4)],(3.8,21,66,1),
 'Tracks a beetle with its paws, then straightens on lookout.')
part('meerkat_star','Count stars',5.6,
 [(10,0,-3,4,4,0,5),(20,11,5,16,7,3,3),(29,14,7,28,11,4,2),(40,5,9,32,16,3,1),(52,-9,8,14,24,-1,1),(63,-17,5,6,28,-3,2),(70,-9,3,8,14,-3,4),(79,3,8,19,17,1,1),(90,6,3,7,8,1,2)],
 [(11,8,5,4),(28,15,7,8),(38,4,9,1),(49,-13,8,-8),(66,-16,4,-8),(80,3,7,5)],(4.8,31,72,1),
 'Points from star to star, crossing the hands just below its chin.')
part('meerkat_storm','Duck and peek',3.7,
 [(11,-5,2,7,7,-1,2),(18,-14,6,12,24,-3,2),(29,-5,-9,27,29,-2,12),(37,-3,-6,25,25,-1,10),(44,13,4,24,9,4,4),(57,16,6,22,3,4,1),(65,-2,-6,17,17,1,8),(78,-15,6,9,18,-3,2),(87,-10,3,8,11,-2,3)],
 [(12,-13,3,-4),(20,-18,3,-7),(29,8,7,5),(38,16,4,7),(53,-13,-2,-4),(62,-17,4,-8),(79,-5,3,-2)],(3.4,24,59,-1),
 'Ducks under an imagined clap, shields its eyes, then peeks out twice.')
part('meerkat_blackhole','Catch a mote',5.3,
 [(12,-14,-3,4,19,-4,4),(24,-11,2,8,29,-3,2),(35,-5,8,16,32,-2,1),(47,10,7,30,21,2,2),(58,16,1,29,7,4,3),(69,6,-6,23,18,2,7),(77,0,-8,27,27,0,8),(87,0,5,8,11,0,3)],
 [(13,-9,-2,-6),(26,-20,5,-7),(42,-12,7,-4),(52,3,8,1),(65,20,5,6),(77,9,-3,4),(87,-5,-1,-4)],(5.4,28,54,-1),
 'Tracks a looping speck, cups it in both paws, then checks above.')

# Tortoises. Extension and retreat use the sliding neck and a braced shell.
part('tortoise','Sun soak',9.0,
 [(11,3,-2,.23,1,1,5),(24,6,4,.08,4,2,10),(37,7,9,0,5,3,12),(52,4,11,0,2,2,13),(70,-5,8,.04,-4,-2,12),(80,-8,4,.12,-4,-3,9),(91,-4,1,.2,-2,-1,4)],
 [(16,4,1,2),(31,10,4,4),(48,11,4,3),(65,1,2,0),(80,-9,-2,-4)],(8.9,24,68,1),
 'Lowers its shell and basks with the chin tipped up.')
part('tortoise_mesa','Rocking rest',9.8,
 [(11,-5,-2,.19,-2,-2,5),(27,-8,1,.15,-4,-5,11),(37,-6,3,.07,-1,-4,13),(48,0,5,.04,0,0,9),(62,7,1,.2,4,5,13),(75,5,-2,.38,2,4,11),(86,-1,1,.21,-1,1,6)],
 [(16,-4,-2,-2),(30,-8,-3,-4),(40,-9,1,-3),(56,-2,4,0),(74,6,3,4),(87,7,1,2)],(9.4,32,72,-1),
 'Settles one side of its heavy shell, then the other.')
part('tortoise_island','Feel the wind',10.1,
 [(13,4,2,.02,1,1,4),(25,8,7,0,5,2,6),(36,4,8,.02,2,1,7),(55,-7,8,.07,-4,-3,9),(66,-9,3,.16,-6,-4,10),(78,-4,-2,.27,-2,-2,11),(89,4,2,.08,2,1,5)],
 [(14,6,4,2),(32,8,6,5),(43,4,7,3),(59,-7,5,-2),(73,-10,4,-5),(86,-5,1,0)],(9.1,29,64,1),
 'Follows the breeze with a long neck sweep and a slow weight shift.')
part('tortoise_sahara','Shelter from sand',8.4,
 [(12,5,2,.04,2,2,3),(22,7,-1,.26,4,2,5),(33,3,-4,.59,1,1,9),(40,2,-5,.71,0,0,12),(59,0,-3,.69,-1,0,12),(72,-6,-1,.32,-4,-2,8),(84,-7,5,.03,-4,-3,4),(90,-3,4,.02,-1,-2,2)],
 [(16,4,0,1),(28,7,2,4),(46,3,-1,1),(64,-4,-2,-2),(78,-7,1,-3)],(7.9,20,57,1),
 'Pulls in behind the shell rim, waits, and cautiously tests the air.')
part('tortoise_gemshell','Mirror glint',8.7,
 [(12,-5,-3,.21,-2,-2,5),(27,-9,4,.08,-5,-3,8),(37,-8,7,.03,-6,-3,7),(43,-5,4,.18,-4,-2,7),(56,5,6,.01,3,2,6),(67,9,8,.02,6,4,5),(80,5,3,.17,4,2,7),(90,2,-2,.22,0,0,4)],
 [(18,-7,3,-4),(33,-11,2,-4),(45,-4,1,-3),(56,5,3,4),(70,8,6,5),(85,2,4,1)],(7.6,36,65,-1),
 'Leans from side to side to follow a glint along the ground.')
part('tortoise_woodland','Underleaf',7.4,
 [(9,4,-1,.1,1,1,4),(19,8,-4,.05,4,3,8),(28,10,-6,0,5,3,11),(35,8,-1,.34,2,2,9),(46,7,-4,.1,4,2,8),(55,6,-6,.03,3,3,10),(66,1,-2,.2,1,1,7),(74,-7,5,.04,-3,-2,4),(89,-9,3,.08,-4,-3,3)],
 [(14,5,-2,3),(25,9,-5,5),(43,8,-4,4),(53,-4,1,-2),(72,-10,3,-6),(83,-8,-2,-3)],(6.9,26,55,1),
 'Ducks under a leaf, nudges it twice and looks up from the far side.')

# Lions. Crest pitch is keyed separately from the skull to show the mane's drag.
part('lion','Mane sweep',6.7,
 [(10,-5,-4,2,8,1,4),(23,-11,-7,-5,14,3,7),(30,9,8,-4,8,1,2),(36,15,10,14,-13,-2,1),(47,10,2,-3,-19,-3,5),(56,-11,7,8,4,1,2),(64,-16,6,12,18,3,3),(77,-7,2,-4,16,2,4),(88,3,4,4,-5,0,2)],
 [(16,5,2,1),(27,13,5,5),(50,15,3,3),(61,7,-1,1),(78,-9,0,-3),(88,-7,3,-2)],(6.9,25,54,1),
 'Drops the chin before two broad mane sweeps with a loose tail counterbalance.')
part('lion_moon','Moon call',7.8,
 [(12,-4,-4,-3,4,2,4),(24,-10,1,0,12,3,3),(35,-12,8,5,17,3,1),(47,-6,11,9,12,2,1),(59,-3,7,4,4,1,3),(70,2,10,7,-8,-1,2),(78,5,5,1,-15,-2,3),(90,4,2,-3,-7,-1,2)],
 [(14,-5,4,-3),(27,-12,7,-6),(40,-9,8,-3),(54,-2,8,1),(71,9,7,4),(86,13,3,3)],(7.4,31,64,-1),
 'Raises the muzzle into a long call and follows with a softer second note.')
part('lion_sahara','Heat pant',7.3,
 [(12,3,-2,0,-4,1,4),(24,7,-5,-3,-11,3,7),(35,6,-4,-2,-14,4,6),(43,4,-1,3,-9,3,5),(53,2,-3,1,3,1,6),(64,1,1,4,12,0,4),(72,-6,3,1,16,-2,3),(79,-11,5,-2,10,-3,2),(91,-7,3,1,3,-2,1)],
 [(16,5,-3,4),(28,10,-2,5),(40,11,3,2),(58,2,-1,0),(72,-7,-3,-4),(83,-10,2,-2)],(8.2,28,72,1),
 'Rests on one shoulder and pants before turning into the breeze.')
part('lion_shadow','Low warning',5.2,
 [(9,-7,-2,-1,8,2,3),(21,-14,-5,-4,14,4,8),(34,-16,-6,1,18,5,10),(43,-13,-3,4,2,4,8),(53,-12,-3,3,-15,3,7),(62,6,-4,1,-6,-2,8),(70,11,-3,-1,14,-4,7),(83,7,2,2,3,-2,4)],
 [(12,-8,-2,-3),(25,-17,-4,-5),(39,-18,1,-2),(48,-9,-3,-1),(59,9,-2,3),(71,15,1,4),(86,12,0,2)],(5.0,18,59,-1),
 'Freezes in a low warning pose while the tail gives away its next turn.')

# Cheetahs. Tail and tail lift continue to move during fixed points of attention.
part('cheetah','Grass stalk',5.6,
 [(8,6,-3,-8,2,-3,5),(19,10,-5,-13,2,-5,8),(28,6,-6,-3,4,-2,9),(37,4,-7,15,5,3,11),(47,1,-5,21,3,3,12),(57,2,-4,9,2,4,10),(67,0,-5,-7,3,1,9),(76,-3,-3,-16,8,-4,7),(89,-8,4,8,5,-1,3)],
 [(13,7,1,3),(26,15,-3,6),(33,17,-2,4),(46,4,1,0),(59,-14,-3,-4),(74,-13,3,-3),(84,-6,5,-1)],(4.6,31,65,1),
 'Places the left paw and opposite hind foot quietly, then eases back.')
part('cheetah_thunder','Test the air',4.8,
 [(10,-9,3,8,4,2,3),(21,-11,-4,17,1,5,8),(30,-6,-5,23,3,3,9),(41,0,6,11,9,0,4),(49,5,8,-9,10,-2,2),(58,2,4,-18,7,3,6),(68,-6,0,-2,3,4,5),(79,-12,3,16,5,2,3),(87,-8,2,9,2,1,2)],
 [(10,-8,4,-5),(20,-19,3,-6),(34,-13,6,-3),(42,8,7,2),(60,18,3,7),(71,8,2,4),(83,-7,-2,-2)],(4.2,23,69,-1),
 'Tests the ground with the right paw, then looks up as the tail rises.')
part('cheetah_lightning','False start',3.9,
 [(11,3,1,-7,5,1,4),(20,12,-4,-17,5,-4,8),(28,7,-6,-22,1,-5,10),(36,2,-3,-6,2,-2,8),(44,-8,2,15,8,1,4),(54,-3,-5,18,4,0,10),(62,4,-4,5,1,-4,8),(71,1,5,-14,8,-3,3),(83,-6,3,6,4,1,2)],
 [(12,15,0,6),(21,16,4,4),(33,-6,1,-2),(40,-18,3,-6),(58,-15,4,-1),(68,9,-3,4),(81,13,3,4)],(3.8,18,56,1),
 'Checks a sudden start on the front paw and recoils into another crouch.')

# Elephant trunk and tip sway. The solver staggers the four joint chain.
part('elephant_war','Check tusks',8.3,
 [(11,2,-3,-6,3,1,3),(25,6,-6,12,15,3,6),(38,7,1,42,18,3,4),(52,0,4,51,0,0,2),(63,-6,2,45,-17,-3,4),(76,-7,-3,17,-13,-3,6),(85,-4,3,25,-5,-2,2),(92,0,2,13,3,0,1)],
 [(16,4,0,2),(29,9,4,4),(43,8,2,1),(58,-4,1,-2),(72,-10,3,-4),(87,-6,1,-1)],(8.2,27,68,1),
 'Checks each tusk in turn with a high, deliberate trunk curl.')
part('elephant_dino','Probe trail',7.1,
 [(11,-4,-3,-8,-4,-1,4),(23,-8,-5,-16,-14,-4,8),(34,-5,-4,14,-8,-2,6),(42,3,-6,-13,7,1,8),(51,6,-5,-15,14,3,8),(61,4,1,23,9,2,5),(73,1,6,49,-4,0,2),(82,-3,4,35,-12,-1,3),(91,-4,0,14,-6,-2,2)],
 [(12,-7,-3,-3),(28,-10,-4,-4),(37,-6,1,-2),(52,2,2,0),(60,10,4,3),(78,6,1,4),(87,2,-2,1)],(6.4,33,61,-1),
 'Samples two scents close to the ground and curls its trunk to compare them.')
part('elephant_frost','Warm the trunk',9.6,
 [(14,-4,-3,13,-7,-2,4),(27,-6,0,38,-14,-3,5),(43,-1,4,53,-5,-1,4),(52,1,3,56,3,0,4),(61,5,4,49,15,3,4),(70,6,2,39,13,3,5),(81,3,-3,12,9,2,7),(90,-3,0,7,-3,-1,3)],
 [(15,-6,2,-2),(32,-9,3,-3),(48,-7,-2,-4),(65,5,-1,2),(76,9,4,3),(87,4,5,1)],(8.8,34,72,-1),
 'Folds the trunk close between the tusks, holds it there and lets it uncoil.')
part('elephant_sahara','Dust toss',8.9,
 [(11,4,-2,-7,5,2,4),(29,7,-6,-21,13,4,8),(39,4,-5,-14,14,3,7),(50,-2,0,22,-6,0,4),(59,-6,6,55,-17,-3,2),(68,-8,4,41,-16,-4,3),(78,-1,-1,19,-4,-2,5),(88,5,0,8,9,1,3)],
 [(17,5,-1,2),(26,9,1,4),(45,8,5,3),(56,2,3,0),(74,-8,1,-3),(86,-7,-1,-2)],(8.6,21,63,1),
 'Scoops dust from one side and swings the trunk across the shoulders.')

# Jackals. The two ears have independent aims and recovery times.
part('jackal_odin','Listen below',5.2,
 [(10,8,0,15,-3,-2,4),(24,12,-6,16,6,-4,8),(36,7,-8,7,12,-5,10),(44,5,-7,-2,14,-2,8),(55,-6,1,7,15,2,4),(62,-15,6,16,-4,3,2),(78,-13,3,9,-1,3,2),(88,-4,1,5,2,1,2)],
 [(14,14,3,7),(21,17,5,8),(34,15,4,1),(51,-5,2,-4),(61,-15,-2,-7),(70,-18,4,-3),(85,-7,3,1)],(5.2,20,64,1),
 'Scratches once, listens close to the ground and turns a single ear back.')
part('jackal_zeus','Rapid dig',4.9,
 [(9,-5,-2,5,8,1,4),(19,-9,-6,13,10,5,8),(27,-4,-8,10,15,2,9),(36,4,-7,14,8,-4,9),(45,7,-8,8,15,-3,9),(56,-5,-6,13,7,4,8),(64,-9,-8,10,11,3,10),(73,-3,3,14,15,1,4),(81,8,7,-3,8,-2,2),(90,4,2,7,4,-1,2)],
 [(10,-11,3,-4),(19,-19,2,-7),(34,6,5,2),(42,18,3,8),(57,13,-3,6),(70,-11,-1,-4),(82,-7,4,-2)],(3.9,27,72,-1),
 'Rakes in three brisk alternating strokes and snaps upright to listen.')
part('jackal_sphinx','Stone sentinel',7.2,
 [(13,-5,-3,8,-2,-1,4),(30,-9,0,12,-4,-2,3),(42,-9,0,11,4,-2,3),(52,-9,0,12,-3,-2,3),(63,0,2,2,12,0,2),(74,9,5,-4,14,2,1),(85,8,4,4,10,2,2)],
 [(16,-7,0,-3),(30,-11,1,-4),(47,-11,1,-4),(61,-4,0,-1),(74,9,3,4),(87,9,2,3)],(6.3,32,58,-1),
 'Holds a statue-still gaze as one ear swivels towards a sound behind it.')
part('jackal_pharaoh','Survey tracks',6.3,
 [(12,9,4,-4,7,2,2),(22,16,4,4,13,3,2),(34,11,-4,11,12,-3,6),(45,7,-8,16,9,-5,9),(55,1,-6,8,15,-2,7),(68,-10,-3,6,11,2,5),(77,-13,5,-2,17,3,2),(87,-6,3,7,8,1,2)],
 [(14,6,1,3),(29,16,5,7),(42,13,4,3),(56,-7,2,-2),(69,-16,3,-7),(79,-13,-3,-4),(88,-5,1,-2)],(5.8,24,73,1),
 'Checks the horizon before brushing a track clear with one precise paw.')
