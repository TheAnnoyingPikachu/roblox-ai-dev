"""Individual motion direction for the ranch models, performed on locked footprints.

Scores below have three independent parts. The four numbers of a resting mark
are time (%), target heading (degrees), height of gaze (degrees) and weight on
the left side (-1 to 1). An optional named track is an independent action.
Each animal also has a running accent and a held action in a transition.
The first six numbers following each title are peak load and release (% of
support), spring, forward reach, turn weight and follow-through. None of
the rhythm controls retime the contacts. 's' is scapula/hind root slide.
"""
from math import pi, sin, cos
from bisect import bisect_right
import gait

# Hand-drawn shapes have horizontal tangents at their changes of direction.
# Clamp time for the transition keys, wrap around the step for the gait keys.
def _s(x):
    return 0. if x<0 else 1. if x>1 else x*x*(3.-2.*x)

def _gate(x,a,b,c,d):
    return _s((x-a)/(b-a))*_s((d-x)/(d-c))

def _at(x,keys):
    j=bisect_right(keys,(x,float("inf")))
    if j==0:return keys[0][1]
    if j==len(keys):return keys[-1][1]
    a,y=keys[j-1]; b,z=keys[j]
    return y+(z-y)*_s((x-a)/(b-a))

def _track(text):
    out={}
    for line in text.split(';'):
        name,*points=line.split()
        values=[float(n) for n in points]
        assert len(values)%2==0 and len(values)>=2,(name,text)
        keys=[(0.,0.),*zip(values[::2],values[1::2]),(100.,0.)]
        assert all(a[0]<b[0] for a,b in zip(keys,keys[1:])),text
        out[name]=keys
    return out

_SCORES={}
NOTES={}
def mark(k,title,note,timing,marks,gesture,cycle,action):
    marks=[(0,0,0,0),*marks,(100,0,0,0)]
    assert all(a[0]<b[0] for a,b in zip(marks,marks[1:])),k
    take,beat=action.split(':')
    _SCORES[k]=(title,timing,marks,_track(gesture),_track(cycle),take,_track(beat))
    NOTES[k]=note

# Rhinos
mark('rhino','Catch a scent','The horn dips to test the ground before a hard shoulder drive.',
 (32,74,1.09,1.03,.96,.78),
 [(14,2,-4,.33),(29,-4,-9,.63),(38,-5,-8,.63),(44,-3,-11,.55),(65,11,3,-.8),(78,9,3,-.73)],
 'earR 15 1 21 14 24 2 58 0 67 9 80 4; jaw 30 0 34 4 39 0 42 3 45 0; tail 58 -3 63 13 70 -4 85 -2',
 'neck 23 -3 42 -2 63 1.4 81 -1; nod 27 1 57 -1 72 -2; earL 44 5 73 -1',
 'Accel:neck 9 1 25 -6 44 -4 75 -2; earL 18 1 39 9 82 4')
mark('rhino_lava','Hot breath','A long jawed exhale and low, driving charge finish with a double head check.',
 (25,64,1.21,1.08,1.18,.86),
 [(13,-1,5,-.21),(28,-5,7,-.51),(45,-7,-6,-.7),(52,-6,-8,-.7),(67,5,-3,.54),(84,4,1,.47)],
 'jaw 16 1 29 8 37 8 48 2 55 0; earL 16 7 22 0 45 1 51 13 56 4; tail 21 -3 35 11 57 -16 66 -14 85 4',
 'neck 15 -2 43 -4 64 -1; jaw 24 3 40 2 63 7 76 3; tilt 14 2 54 -2',
 'Stop:neck 13 -3 34 3 44 -1 62 2 83 0; jaw 17 5 41 6 60 1')
mark('rhino_earth','Brace and listen','A planted stance shifts from heel to heel. The horn stays level through turns.',
 (42,83,.62,.63,.58,.38),
 [(21,-7,-2,-.7),(36,-7,-3,-.82),(53,-3,-6,.16),(70,6,-2,.87),(84,6,0,.83)],
 'earL 35 0 40 12 49 4 61 4 68 7 86 0; earR 23 9 31 5 50 9 64 0; jaw 56 2 85 2',
 'neck 25 1.2 58 1.5 87 -1; nod 30 -1.1 58 -1.3 84 1.4; tilt 27 -1 69 1',
 'Sharp:bend 12 1 25 -3 65 -3 80 1; nod 18 2 74 2')
mark('rhino_sahara','Sweep the dunes','Two quick wind checks follow a long stare. The horn swings wide on the cutback.',
 (39,68,.82,.84,1.13,.66),
 [(23,7,1,.6),(37,7,3,.62),(49,-9,6,-.86),(57,-9,5,-.8),(64,-3,1,-.38),(73,-8,2,-.6),(87,1,-4,.3)],
 'earL 17 6 48 4 54 14 59 0 72 8 77 1; tail 18 7 36 4 43 -11 56 6 64 -7 75 0',
 'earR 22 6 60 0 77 4; neck 17 -2 48 -.5 70 2; tilt 28 -2 74 1',
 'Sharp:look 13 -5 49 -6 75 1 84 3; neck 31 -3 63 -2 82 3')
mark('rhino_crystal','Catch the light','Tilts the horn through the light, then drops it for a short, precise charge.',
 (28,71,.79,.73,.85,.69),
 [(19,4,3,.44),(33,8,7,.62),(41,8,7,.62),(56,-8,4,-.57),(75,-8,-2,-.45),(83,-4,0,-.33)],
 'tilt 11 1 28 5 39 4 58 -6 69 -5 81 -2; earL 3 0 9 12 16 3 61 4 66 10 75 0',
 'neck 32 -1 48 1.5 83 1; earR 32 5 69 1; tilt 34 1.5 80 -1',
 'Accel:neck 18 4 34 -5 55 -7 73 -3; nod 19 -2 45 1 71 3')

# Giraffes. Put most of the angle at the poll to keep the long neck stable.
mark('giraffe','Watch the horizon','A deliberate horizon scan leads into a long, even pacing stride.',
 (36,79,.93,.92,.76,.95),
 [(18,11,2,.55),(31,16,3,.63),(41,16,3,.62),(62,-11,-1,-.69),(80,-9,2,-.48)],
 'earL 8 12 18 3 33 0 55 9 59 1; earR 32 0 45 14 58 3; tail 35 2 47 17 56 -11 63 0 82 -4',
 'neck 26 -1.5 60 .9 76 .8; nod 22 1.2 57 -.8 73 0; earL 23 4 69 1',
 'Turn:look 11 6 29 5 71 -2 84 1; tilt 26 -2 62 2')
mark('giraffe_amber','Chew and consider','A slow chew ends in an ear flick. The neck follows rather than leads the stop.',
 (40,84,.81,.79,.72,1.08),
 [(14,-5,2,-.42),(32,-5,3,-.43),(49,-4,4,-.5),(62,9,0,.66),(81,11,-3,.54)],
 'jaw 7 0 11 6 16 1 22 7 27 1 32 6 38 0 43 5 48 0; earR 39 0 45 14 48 4 51 12 57 2; tilt 22 -3 49 -2 64 4 82 2',
 'neck 39 -1 78 2; nod 36 2 69 -1.5; jaw 16 1 66 3',
 'Stop:neck 19 -1 37 -3 66 2 89 -.5; nod 22 2 40 .5 61 -1')
mark('giraffe_acacia','Find a leaf','The muzzle tests two heights. A high carriage keeps the canopy steady.',
 (46,81,.54,.63,.53,.77),
 [(13,-6,2,-.5),(22,-8,5,-.72),(34,-7,2,-.54),(48,-4,7,-.28),(61,3,6,.24),(73,9,1,.67),(80,8,1,.57)],
 'jaw 21 0 25 6 32 0 44 0 48 4 55 0; earR 18 2 38 6 51 2 57 8 63 2; tail 11 8 27 -5 34 -13 41 5 63 1 78 -4',
 'neck 16 .8 44 1.4 80 -.9; nod 26 -1.1 54 -1 76 1; tilt 35 .6 82 -.6',
 'Jump:look 31 -6 51 -7 77 1; neck 27 2 56 2 79 -.4')
mark('giraffe_diamond','Prism turn','A crisp chin lift pauses at three angles. A small head turn checks the landing.',
 (29,73,.77,.68,.63,.55),
 [(13,9,0,.6),(26,9,0,.6),(37,2,5,.05),(52,2,5,.05),(67,-12,1,-.63),(81,-12,1,-.63)],
 'tilt 11 3 26 3 39 -1 51 -1 65 -3 80 -3; earL 5 4 29 1 33 10 40 1 69 0 74 5 79 2',
 'neck 25 -1 49 .5 64 1; earL 21 4 62 2; earR 34 2 76 5',
 'Land:bend 28 2 45 3 61 0; look 31 3 47 3 73 -3; nod 68 -2 84 1')

# Flamingos
mark('flamingo','Preen the air','One wing loosens first. A high stepping wade rolls into a two-beat lift.',
 (39,72,.87,.84,.87,.85),
 [(13,-7,-4,-.32),(29,-19,-10,-.68),(38,-17,-9,-.68),(52,1,3,.06),(70,11,-3,.56),(77,11,-1,.56)],
 'flapR 9 1 23 18 34 13 46 2; flapL 36 1 61 5 72 9 81 2; tilt 14 -3 33 -9 48 2 71 6',
 'flapL 15 5 35 3 65 -2 82 2; flapR 23 -1 56 4 76 6; neck 23 -1 55 1',
 'Jump:flapR 18 5 37 -1 62 5 83 2; flapL 24 7 42 0 71 4')
mark('flamingo_frost','Fold the primaries','Folds both wings in sequence and holds the beak still through the landing.',
 (43,81,.71,.67,.68,.8),
 [(12,8,1,.33),(27,4,3,.6),(46,-4,3,-.22),(54,-4,3,-.22),(68,-10,-6,-.47),(83,2,-2,.12)],
 'flapL 17 13 28 10 38 1 47 0; flapR 26 3 41 15 50 11 61 0; tilt 22 4 52 -1 66 -7 83 -1',
 'flapL 32 -2 51 4 70 3; flapR 33 -2 53 4 72 3; nod 22 1 53 -1 74 .5',
 'Land:neck 19 1 41 -2 62 -1; nod 21 -1 40 2 71 .5; flapR 30 4 72 1')
mark('flamingo_peacock','Show the fan','A sideways presentation holds the crest high and lets the wings settle separately.',
 (37,75,.73,.68,1.05,.66),
 [(15,16,2,.36),(31,23,5,.62),(45,23,5,.62),(57,4,5,.14),(71,-16,4,-.41),(86,-11,1,-.4)],
 'crest 14 10 26 14 47 13 59 4 73 9 88 3; flapL 15 3 34 18 47 18 66 4 81 6; flapR 18 7 29 4 53 10 69 16 75 14 84 3',
 'crest 31 4 68 2; neck 28 2 57 1 80 2; flapR 29 4 59 -2 88 1',
 'Right:flapL 11 8 35 10 57 3 82 6; crest 23 9 70 8; look 12 -5 50 -2 85 3')
mark('flamingo_phoenix','First updraft','Two rising wing beats carry the chest forward. The primaries trail on the dive.',
 (26,61,1.21,1.07,1.17,1.14),
 [(15,-7,-6,-.52),(27,-6,4,-.42),(37,2,-2,.2),(50,6,8,.47),(60,8,7,.52),(81,4,-3,.33)],
 'flapL 14 1 25 16 37 4 52 25 62 19 79 1; flapR 16 0 27 16 40 4 54 25 64 17 82 1; crest 20 -4 31 6 41 -2 60 12 80 -2',
 'flapL 24 6 43 4 69 -3 85 1; flapR 28 7 47 4 71 -3 86 1; crest 34 -3 68 4',
 'Land:flapL 16 9 36 7 52 -4 74 3; flapR 21 9 35 7 60 -4 79 3; crest 23 7 56 -3 83 3')
mark('flamingo_thunderbird','Lightning watch','Snaps the beak toward a sound and banks hard with one wing braced.',
 (21,62,1.15,.98,1.26,1.04),
 [(9,-14,2,-.43),(16,-14,2,-.43),(25,4,1,.27),(38,4,1,.27),(45,17,-5,.55),(62,17,-4,.6),(76,-3,4,-.11),(84,-3,4,-.11)],
 'flapL 13 9 26 4 45 9 69 2; flapR 16 3 34 0 44 15 50 12 60 14 69 1; crest 14 6 30 0 50 10 67 2',
 'flapL 18 5 33 2 57 -2 79 6; flapR 23 8 54 1 80 -2; tilt 23 -3 76 3',
 'Sharp:flapL 13 6 35 12 62 7 77 1; flapR 19 -2 54 -4 75 4; tilt 28 -4 60 -3 82 3')

# Meerkats
mark('meerkat','Check both ways','A short left check precedes a tall stretch. The forepaws tuck before the hop.',
 (28,65,.93,1.12,1.11,.87),
 [(8,21,3,.4),(16,21,3,.4),(24,-16,1,-.6),(40,-17,3,-.61),(55,2,8,0),(74,0,5,.22),(83,14,-4,.42)],
 'reachR 13 9 43 7 56 2 76 6; reachL 18 4 33 12 52 2 73 8; tail 16 -11 34 13 61 0 74 8 85 -4',
 'reachL 18 6 52 -3 79 1; reachR 34 -2 67 5; tilt 24 2 67 -2',
 'Jump:reachR 13 7 31 13 66 3; reachL 21 8 37 13 65 4; nod 30 4 67 -3')
mark('meerkat_star','Track a comet','The muzzle traces a long arc overhead. A reaching bound ends in a careful tiptoe.',
 (35,74,1.09,.89,.78,1.09),
 [(15,-19,1,-.57),(26,-16,9,-.57),(46,1,13,.13),(67,22,4,.71),(74,22,4,.71),(83,18,-3,.43)],
 'reachR 18 2 39 16 52 11 68 4; reachL 39 4 52 17 67 11 85 2; tilt 23 -6 48 0 71 6',
 'nod 27 3 62 1 79 3; wag 24 -4 57 7; reachR 24 3 76 8',
 'Land:reachL 29 6 55 2 84 3; reachR 17 6 41 1 76 5; tail 21 -6 47 12 76 -3')
mark('meerkat_storm','Tune the air','One paw rises as the head cocks. A twitchy double take launches a tight dash.',
 (19,57,1.19,1.13,1.26,.91),
 [(10,13,-3,.48),(16,13,-3,.48),(22,7,-2,.42),(28,19,7,.56),(47,19,7,.56),(54,-22,-2,-.62),(71,-17,-4,-.44),(83,-21,4,-.42)],
 'tilt 13 4 21 -3 32 8 43 7 56 -7 75 4; reachL 17 3 28 19 39 17 51 3; crest 25 -4 37 7 50 2 62 -4',
 'reachL 23 8 72 -5; reachR 19 -6 76 6; tail 28 -6 63 8',
 'Accel:look 12 -6 26 5 38 -2 64 0; reachR 19 9 42 2; reachL 21 -5 57 6')
mark('meerkat_blackhole','Circle the point','Tracks an invisible point with its chin while the tail counters a slow, deep lean.',
 (43,80,.65,.73,1.14,1.22),
 [(13,1,-7,.18),(26,-16,-3,-.64),(45,-4,9,-.4),(64,18,4,.61),(79,12,-5,.52),(87,3,-7,.13)],
 'tail 21 19 37 11 61 -18 80 -8; reachL 32 8 64 10 82 1; reachR 15 12 42 9 72 4',
 'tail 35 9 70 -8; wag 31 4 73 8; nod 36 -2 77 2',
 'Sharp:tail 23 15 59 9 85 -7; look 19 -6 36 -7 74 3; reachR 21 12 61 7')

# Tortoises
mark('tortoise','Test the trail','Nose reaches ahead of a conservative first step. The shell rocks into each print.',
 (44,85,.77,.67,.73,.62),
 [(17,2,-3,.4),(32,9,-5,.69),(49,6,2,.48),(66,-9,5,-.62),(84,-8,3,-.67)],
 'retract 17 .14 35 .02 48 0 74 .07 81 .1; jaw 45 1 51 5 61 0',
 'neck 30 3 68 -1; nod 22 -2 72 1; wag 23 1 67 3',
 'Accel:retract 22 .14 48 .04; neck 16 -2 41 4 68 2')
mark('tortoise_mesa','Weigh the slope','Settles heavily on the left, then peers over the rim before climbing.',
 (49,87,.68,.58,.64,.49),
 [(18,7,-2,.79),(43,10,-1,.89),(57,8,7,.64),(77,-6,4,-.41),(86,-7,3,-.52)],
 'retract 29 .11 38 .13 59 0; tilt 23 4 45 2 61 -3 74 -2',
 'neck 19 1 57 -2 81 3; tilt 45 2 79 -1',
 'Jump:nod 16 1 31 6 65 3; neck 15 2 44 4 81 -2')
mark('tortoise_island','Ride the swell','Slow turns of the head accompany a broad rolling shift under the planted shell.',
 (41,82,.79,.74,.82,.88),
 [(21,-10,3,-.71),(41,-5,-1,-.5),(58,2,5,.27),(78,11,1,.71)],
 'crest 19 -4 37 2 59 4 79 -3; tail 24 7 44 -3 67 -6 85 2',
 'crest 26 -3 62 3; nod 35 2 78 -2; neck 30 -1 67 2',
 'Left:look 18 4 46 6 83 -2; tilt 21 -3 63 2')
mark('tortoise_sahara','Shield the face','Tucks into the shell against the wind, then carries the chin low on the rush.',
 (33,74,1.04,.74,.96,.57),
 [(14,-7,1,-.53),(28,-5,-5,-.73),(53,-4,-6,-.63),(68,1,2,.03),(84,7,3,.43)],
 'retract 15 .02 26 .31 53 .33 68 .03; tilt 19 -3 35 -4 59 1 76 4',
 'retract 22 .09 46 .1 73 .01; neck 32 -3 68 -1; tail 41 3 75 -3',
 'Brake:retract 19 .02 58 .18 82 .1; nod 54 -4 77 2')
mark('tortoise_gemshell','Check the rim','Two neat side glances punctuate a level, short stride.',
 (37,78,.63,.57,.59,.42),
 [(15,12,1,.53),(27,12,1,.53),(39,1,3,.04),(57,-11,1,-.57),(71,-11,1,-.57),(83,-1,-2,-.1)],
 'retract 20 0 38 .12 54 .01 73 .01 84 .16; jaw 34 0 39 4 44 0',
 'neck 32 2 50 -1 78 2; nod 28 -2 67 1',
 'Turn:look 11 6 33 6 53 0 82 -3; retract 44 .11 75 .04')
mark('tortoise_woodland','Forage','A searching nose dips twice at different heights and rises just before the shell stops.',
 (31,69,.89,.85,.89,.84),
 [(13,-9,-3,-.48),(24,-10,-6,-.55),(36,-7,-2,-.34),(46,7,-6,.42),(59,11,-7,.63),(71,8,3,.59),(85,2,6,.16)],
 'jaw 19 0 25 5 29 1 46 2 56 7 65 1; crest 21 4 43 -3 68 2',
 'neck 21 -2 63 3; bend 33 -2 80 2; wag 56 3',
 'Stop:neck 21 -2 43 6 74 4; jaw 14 2 38 5 54 1')

# Lions
mark('lion','Survey the pride','The gaze leads, then a deliberate change of weight rolls through the shoulders.',
 (35,77,.94,1.09,.9,1.08),
 [(21,12,4,.67),(42,14,5,.77),(57,5,2,.36),(74,-9,-2,-.52),(83,-7,-1,-.44)],
 'earL 15 3 43 0 51 13 57 4; crest 16 5 32 2 54 -4 76 -2; jaw 17 2 47 6 58 1',
 'crest 25 -4 57 4 83 1; earR 37 3 65 0; wag 31 -2 74 5',
 'Stop:crest 17 -6 42 7 72 -3; neck 25 -3 57 4; jaw 29 5 61 3')
mark('lion_moon','Listen overhead','The chin tips toward a distant sound. A buoyant rise sends the tail up behind it.',
 (31,73,1.02,.98,.8,1.29),
 [(15,-5,2,-.26),(36,-12,9,-.68),(54,-11,9,-.63),(71,7,4,.43),(82,8,2,.44)],
 'earR 5 11 21 7 45 3 63 8 72 3; wag 24 6 51 14 74 4; tilt 19 -5 44 -3 66 3',
 'wag 24 2 55 9 84 6; nod 17 2 67 4; crest 41 -4 77 4',
 'Jump:neck 24 4 52 3 83 1; tail 26 6 67 -11; wag 57 3 77 9')
mark('lion_sahara','Guard the pass','A slow look over each shoulder sets up a square, restrained advance.',
 (40,82,.71,.73,.76,.57),
 [(19,16,2,.48),(38,15,3,.64),(50,2,4,.09),(71,-15,2,-.67),(85,-15,1,-.62)],
 'earR 23 4 32 12 38 6 68 2; earL 19 1 47 5 78 13 85 1; jaw 45 6 54 6 67 2',
 'crest 36 4 72 -2; neck 39 2 78 1; tilt 31 -2 73 2',
 'Brake:nod 27 -3 64 3 78 3; earL 38 7 73 2; earR 47 6 82 1')
mark('lion_shadow','Find cover','The shoulders sink under a fixed stare. A low turn whips the tail back into line.',
 (25,68,.72,1.05,1.08,1.15),
 [(12,-4,-2,-.28),(27,-11,-6,-.67),(57,-11,-6,-.67),(69,6,-3,.44),(83,5,-1,.35)],
 'earR 13 3 31 13 62 15 77 4; earL 25 9 47 11 56 1 66 9; tail 28 6 48 5 56 14 63 3 72 -12',
 'neck 23 -3 60 -4 76 -1; look 32 -2 82 1; earR 46 4 81 2',
 'Sharp:tail 28 12 55 15 72 -9 88 3; neck 34 -5 64 -3; look 11 -6 29 -4 78 3')

# Cheetahs
mark('cheetah','Pick a line','Starts with two short range checks and stretches forward as the hind legs gather.',
 (23,67,.92,1.14,1.08,1.16),
 [(11,14,-4,.49),(19,14,-4,.49),(27,4,-3,.18),(38,17,-6,.54),(55,15,-5,.5),(69,-9,1,-.42),(83,2,-1,.06)],
 'earL 5 9 17 2 33 11 48 7 74 1; tail 11 -6 35 -17 51 -9 69 14 78 -4 88 5',
 'neck 24 -3 54 -1 75 -3; arch 32 1 63 -1.2; wag 34 -3 82 6',
 'Accel:earL 18 5 34 11 76 6; earR 24 5 39 11 84 4; neck 17 -4 43 -5 71 -2')
mark('cheetah_thunder','Hold the start','A tense low pause breaks into a shoulder-led sprint with a sharp recoil on braking.',
 (29,64,1.06,.94,1.15,.77),
 [(14,7,3,.34),(26,-12,-4,-.63),(39,-12,-5,-.61),(45,-7,-2,-.41),(58,-8,-5,-.49),(73,6,1,.43)],
 'earR 15 2 24 16 36 8 56 12 69 1; tail 23 11 41 10 54 -8 63 11 77 -2; jaw 52 0 67 6 80 3',
 'arch 23 -1.2 58 .8; neck 29 -3 72 2; tail 34 7 70 -5',
 'Brake:neck 23 -1 56 -4 74 5; tail 47 -12 79 8; earR 31 7 67 4')
mark('cheetah_lightning','Sight the gap','The eyes flick between two targets. Quick extension and a long tail arc hold the turn.',
 (19,56,1.12,1.18,1.28,1.23),
 [(9,-14,1,-.34),(16,-14,1,-.34),(24,16,-3,.42),(35,16,-3,.42),(43,-2,1,-.16),(51,11,-6,.43),(73,11,-6,.52),(81,3,-2,.09)],
 'earR 8 10 23 3 42 13 49 5 77 2; earL 19 12 25 1 53 11 66 7; wag 13 3 36 11 59 3 75 9',
 'earL 27 4 56 -2; arch 19 1.6 55 -1 82 .6; tail 23 8 71 -8',
 'Left:look 12 7 36 4 58 0 77 -3; tail 28 -14 63 -11 83 8')

# Elephants
mark('elephant_war','Take the load','The trunk curls clear of the feet. The shoulders take the load before the march.',
 (39,81,.69,.61,.62,.66),
 [(17,3,-3,.32),(33,6,-5,.56),(48,2,1,.24),(67,-8,4,-.63),(84,-5,2,-.5)],
 'trunk 14 4 35 17 48 18 68 13 85 6; sway 17 -4 32 -6 51 2 74 8; earL 34 4 47 13 61 7 76 0; earR 37 5 49 12 66 4',
 'trunk 36 5 57 3 84 6; sway 22 -2 72 3; neck 25 -2 76 1',
 'Accel:trunk 23 12 42 11 74 3; neck 16 -4 38 -5 62 -1; earR 34 8 61 5')
mark('elephant_dino','Counterbalance','Head and trunk pull in opposite arcs, settling with a short, weighty double dip.',
 (31,70,1.09,.88,.91,.63),
 [(17,-7,-5,-.51),(31,-9,-4,-.57),(52,6,3,.52),(64,6,3,.53),(73,2,-3,.34),(82,2,0,.3)],
 'trunk 17 6 28 11 41 14 61 2 74 9 87 3; sway 19 9 34 12 54 -6 74 -4; crest 24 4 40 -2 63 6 78 -3',
 'neck 26 -3 58 1 81 -1; trunk 22 4 50 -2 78 6; tilt 27 2 76 -2',
 'Stop:nod 19 -4 31 1 54 -2 76 1; trunk 21 8 49 1 72 5; sway 38 5 69 -3')
mark('elephant_frost','Breathe into the cold','The trunk folds inward on a long exhale. The forequarters rise slowly over a step.',
 (44,79,.82,.71,.69,.88),
 [(18,5,3,.46),(37,7,4,.65),(57,3,-4,.32),(69,-6,-3,-.42),(83,-7,1,-.53)],
 'trunk 12 5 37 18 49 19 65 3 81 7; earR 17 2 38 8 55 -4 71 1; earL 21 2 44 7 61 -4 76 1; jaw 37 2 51 6 68 0',
 'trunk 30 5 48 3 81 8; neck 33 2 61 -1 76 2; earL 28 2 67 5',
 'Jump:neck 23 2 41 4 84 1; trunk 16 3 44 9 72 6; sway 33 6 76 -3')
mark('elephant_sahara','Listen across the sand','Unfurls one ear, then the other. A broad sweep of the trunk counters the turn.',
 (36,75,.86,.77,.93,1.12),
 [(12,-6,1,-.47),(29,-10,3,-.63),(47,2,1,.18),(65,8,5,.49),(80,6,-2,.32)],
 'earR 9 12 18 19 33 7 51 3; earL 21 1 36 17 42 19 62 2; sway 16 -8 32 -9 62 12 85 2; trunk 24 8 52 4 75 14',
 'sway 25 6 73 -6; trunk 29 3 72 7; earL 23 5 74 1',
 'Right:sway 21 12 56 9 84 -6; earL 12 4 39 11 77 4; look 26 -4 57 -1 78 2')

# Jackals
mark('jackal_odin','Hear the scouts','An ear finds the signal before the head follows. The next step starts with a low nod.',
 (37,75,.87,.88,.83,.91),
 [(19,-10,3,-.47),(31,-13,4,-.62),(44,-13,4,-.62),(57,4,-4,.32),(73,12,2,.54),(82,11,1,.46)],
 'earR 5 19 11 -4 34 2 51 9 73 4; earL 21 6 46 17 52 -5 69 0 79 5; tilt 17 -7 43 -5 55 2 79 4',
 'neck 17 -3 52 1 72 -1; earR 21 -4 53 4 79 1; wag 25 3 68 -5',
 'Accel:nod 14 -5 31 2 59 1; earL 27 12 53 2; earR 36 8 69 1')
mark('jackal_zeus','Catch the spark','A rapid head check sends a pulse down the tail. Both ears fold back on takeoff.',
 (21,62,1.08,1.14,1.22,1.28),
 [(9,16,-2,.38),(19,17,-2,.5),(28,-8,5,-.28),(42,-10,6,-.44),(48,-18,2,-.64),(58,-18,2,-.64),(71,5,-1,.25),(85,1,4,.1)],
 'earL 5 14 18 3 37 8 49 1 65 14 73 -1; tail 21 -6 32 -17 41 11 50 19 59 3 74 -11 81 -2; wag 17 1 39 13 68 7',
 'tail 24 8 59 -9 82 -3; earR 34 6 80 1; arch 27 -1 65 1',
 'Jump:earL 19 11 45 13 75 2; earR 23 10 49 14 78 1; neck 26 -4 62 2')
mark('jackal_sphinx','Watch the gate','A precise turn interrupts a statue-still gaze. The ears stay upright on the approach.',
 (43,83,.57,.59,.67,.37),
 [(16,0,3,.09),(31,0,3,.09),(41,13,3,.38),(61,13,3,.38),(73,-5,1,-.2),(83,-5,1,-.2)],
 'earL 23 0 29 9 33 2 57 1 75 4; earR 41 3 61 3 69 12 74 1; tail 26 1 47 -3 68 -2 81 1',
 'earL 23 -8 74 -7; earR 22 -7 78 -8; nod 32 2 75 1; wag 41 -6 74 -3',
 'Turn:look 9 6 31 5 63 4 83 -2; tilt 12 1 71 1; neck 24 2 74 2')
mark('jackal_pharaoh','Inspect the ranks','Carries the chin high, turns with the outside ear cocked and settles tail last.',
 (32,74,.86,.91,.89,.92),
 [(15,9,4,.44),(34,13,6,.64),(44,11,5,.58),(62,-13,5,-.57),(78,-16,3,-.6),(88,-4,2,-.07)],
 'earR 13 8 35 9 47 1 51 12 57 4; earL 37 2 58 9 76 7 83 3; wag 21 9 34 10 61 4 81 8',
 'neck 27 3 54 2 81 3; wag 26 3 71 7; earL 23 -3 69 2',
 'Left:earR 14 14 41 8 69 10 84 4; nod 29 3 67 1; tail 25 -6 65 -10 89 5')


def _put(tracks,time,poses,retain=False):
    for name in sorted(set().union(*(p.keys() for p in poses))):
        orig=tracks.get(name)
        vals=[]
        for i,(t,p) in enumerate(zip(time,poses)):
            y=p.get(name,0.)
            if retain and orig:y+=orig[i][1]
            if name in ('flapL','flapR','jaw','retract'):y=max(0.,y)
            vals.append((t,y))
        tracks[name]=vals

# The chest takes the air first. Head motion follows the eye target, then
# shoulders and pelvis shift as needed. All weight changes end in neutral.
def _idle(k,sp,clip,score):
    title,(_,_,spring,reach,bank,trail),marks,gesture,*_=score
    length,tracks,_=clip
    times=[t for t,_ in tracks['look']]
    curves=[tuple((pt[0],pt[i]) for pt in marks) for i in [1,2,3]]
    bird=sp=='flamingo'; kat=sp=='meerkat'; shell=sp=='tortoise'
    long=bird or sp=='giraffe'
    upright=bird or kat
    ear=not (bird or shell)
    # Blink at the larger gaze change and near the final release.
    turn=max(range(2,len(marks)-1),key=lambda i:abs(marks[i-1][1]-marks[i][1]))
    blinks=[.01*length*(marks[turn][0]*.53+marks[turn-1][0]*.47)]
    if length>7:blinks.append(.905*length if blinks[0]<.6*length else .161*length)
    def value(t):
        x=t/length*100
        heading,pitch,weight=curves
        gaze=_at(x,heading)
        above=_at(x,pitch)
        lag=100/length*_gate(x,0,7,89,100)
        load=_at(x-.12*lag,weight)
        neck=_at(x-.085*lag,pitch)
        trailing=_at(x-.18*lag,heading)
        # One long and one short breath, with an easy pause between them.
        air=.84*_gate(x,0,17,19,45)+.68*_gate(x,48,64,67,99)
        blink=max(_gate(t,b-.092,b+.008,b+.044,b+.204) for b in blinks)
        lean=load*(.043 if kat else .035 if bird else .019 if long or shell else .027)
        p=dict(look=gaze*.68,bend=.32*trailing,neck=(.43 if long else .53)*neck,
               nod=above*(.57 if long else .47)+air*.98,tilt=.163*gaze-.31*load,
               L=lean,roll=.72*load*bank,chestL=.28*lean,hipL=-.37*lean,
               hipU=-.006*abs(load),chestU=.009*air,U=-.008*air-.008*abs(load),
               chestF=-.0014*neck*reach,yaw=.047*trailing,breath=air,blink=blink,
               tail=-trailing*.54*trail, wag=.94*air)
        if ear:
            p['earL']=max(gaze-trailing,0)*.59+.22*max(-gaze,0)
            p['earR']=max(trailing-gaze,0)*.59+.22*max(gaze,0)
        if sp=='elephant':p.update(trunk=air*5.4,sway=-trailing*.48)
        if sp=='lion':p.update(crest=air*3-neck*.38)
        if kat:p.update(reachL=3*air-2*load,reachR=3*air+2*load)
        if bird:p.update(flapL=3*air,flapR=3*air)
        if shell:p.update(retract=.06*air)
        for n,v in gesture.items():p[n]=_at(x,v)
        return p
    _put(tracks,times,[value(t) for t in times])
    return length,tracks,title

def direct(k,clips):
    """Layer individual motion onto the solved-contact score in place."""
    if k not in _SCORES:return clips
    sp=k.partition('_')[0]
    profile=_SCORES[k]
    title,(peak,release,spring,reach,bank,trail),marks,_,accent,choice,beats=profile
    heavy=sp in ('elephant','rhino','tortoise','giraffe')
    upright=sp in ('meerkat','flamingo')
    shell=sp=='tortoise'
    side=1 if marks[1][1]>=0 else -1
    spec=gait.specs(k)
    def stride(name,f):
        n,m,d,h,starts=spec[name]
        speed=dict(walk=.33,Trot=.6,Run=.82,Sprint=1.,Reverse=.29)[name]
        # Touchdown, acceptance, heel drive, release. A slight asymmetry
        # distinguishes the leading leg, even in a standard four-beat walk.
        p={}
        load={}; push={}
        for leg,start in zip(gait.FEET,starts):
            if upright and leg[0]=='f':continue
            sign=1 if leg[1]=='l' else -1
            phase=((f-start)%n)/m
            stamp=_gate(phase,0,peak*.01,peak*.01+.037,.008*release)
            drive=_gate(phase,peak*.01,release*.01,release*.01+.023,1)
            load[leg]=stamp*(1+sign*side*.078)
            push[leg]=drive
            # Slide the blade over a locked front paw. Hindquarters drive
            # through the hip, with little translation for column legs.
            scale=.60 if heavy else .82 if upright else 1.
            p[leg+'s']=(drive*.013-stamp*.008)*reach*scale*(.58+speed*.61)*(1 if leg[0]=='f' else .54)
        fore=load.get('fl',0)+load.get('fr',0)
        back=load['bl']+load['br']
        cross=load['bl']-load['br']
        drive=push['bl']+push['br']
        front=load.get('fl',0)-load.get('fr',0)
        stress=fore if not upright else back
        zscale=.52 if shell else .76 if heavy else 1.
        p.update(chestU=-.009*stress*spring*zscale,hipU=.006*(drive-back)*spring*zscale,
                 hipL=.006*cross*bank,chestL=.008*(front if not upright else cross)*bank,
                 yaw=(cross-front)*.33*reach,roll=(cross+front)*.24*bank,
                 pitch=(drive-stress)*.36*reach,nod=(stress-drive)*.46*reach,
                 breath=.044*stress)
        # Counter the step at low speed and commit the eyes to the line at
        # speed. Preserve two separate beats in a diagonal trot.
        phase=(100*f/n)%100
        p['look']=.058*(1-speed)*_at(phase,[(a,b) for a,b,c,d in marks])
        if name=='Reverse':
            p['look']+=side*(4.5 if not heavy else 2.5)*_gate(phase,0,28,60,100)
            p['tilt']=side*1.8*_gate(phase,12,45,57,94)
        for key,line in accent.items():
            p[key]=p.get(key,0)+_at(phase,line)*(.48+speed*.52)
        return p

    clips['idle']=_idle(k,sp,clips['idle'],profile)
    for name in (*gait.KEYS,'Accel','Brake','Stop','Left','Right','Sharp','Turn','Jump','Land'):
        length,tracks,label=clips[name]
        times=[t for t,v in tracks['neck']]
        def sample(t):
            x=t/length
            if name in gait.KEYS:
                p=stride(name,t*24)
            elif name in ('Brake','Accel'):
                brake=name=='Brake'
                u=1-x if brake else x
                # This is the same stride integral as the root trajectory.
                f=(u*u-1)*length*12*(-1 if brake else 1)
                p={c:y*_s(u/.65) for c,y in stride('Sprint' if brake else 'Run',f).items()}
                pulse=_gate(u,0,.22,.37,.72)
                follow=_gate(x,.13,.47,.54,.92)
                p['neck']=p.get('neck',0)+pulse*(-2 if not brake else 1.48)*reach
                p['hipU']-=.009*pulse*spring
                p['chestU']-=.008*pulse*spring
                p['tail']=p.get('tail',0)+side*5*trail*(pulse-.86*follow)
            elif name=='Stop':
                soak=_gate(x,0,.17,.26,.47)
                lift=_gate(x,.21,.46,.54,.83)
                p=dict(neck=reach*(2.45*lift-1.9*soak),chestU=-.007*spring*soak,
                       tail=side*trail*(6*soak-4*lift),tilt=side*1.4*lift,
                       look=_at(x*100,[(a,b*.32) for a,b,c,d in marks]))
            elif name in ('Left','Right','Turn','Sharp'):
                sign=1 if tracks['turn'][-1][1]>0 else -1
                load=_gate(x,.025,.21,.65,.94)
                find=_gate(x,0,.11,.171,.44)
                settle=_gate(x,.64,.84,.872,1)
                p=dict(look=sign*bank*(4.2*find-2.78*settle),roll=sign*bank*.6*load,
                       hipL=.004*sign*load,chestL=.006*sign*load,
                       neck=-1.4*load*spring,tilt=sign*1.6*settle,
                       tail=sign*trail*(-4.2*load+4.2*settle))
                if sp=='elephant':p['sway']=sign*trail*(-3*load+5*settle)
                if sp=='flamingo':p['flapR' if sign==1 else 'flapL']=5*bank*load
            else:
                up=name=='Jump'
                compress=_gate(x,.05,.35 if up else .44,.53,.91)
                glance=_gate(x,0,.2,.23,.53) if up else _gate(x,.53,.76,.82,1)
                p=dict(neck=-2*compress*reach,nod=glance*(1 if up else 2),
                       tail=(1 if up else -1)*side*6*compress*trail,
                       look=side*glance*3.2,chestU=-.006*compress*spring)
            if choice==name:
                for channel,curve in beats.items():
                    p[channel]=p.get(channel,0)+_at(x*100,curve)
            return p
        _put(tracks,times,[sample(t) for t in times],retain=True)
    return clips

