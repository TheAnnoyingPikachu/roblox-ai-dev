"""Animator's combat score. Units are degrees, seconds and fractions of leg length.

Every entry specifies a separate performance of all three powers, then the
victory salute. The row's leading side, attack cadence, recoil and head
amplitude govern the shorter acting beats. The base foot contacts, game
markers and durations stay intact. These are motion controls only.
"""
from math import isfinite

# Direction, lead (+1 left), attack preparation %, recoil %, gaze amplitude,
# then two directly keyed anatomical tracks per shot separated by '/'.
# Keys land at these zero-based film frames. The contact key is repeated
# through hit stop. Clips that end on a rest pose keep that final shape.
FRAMES={'pounce':(4,10,15,19,27,37),'flare':(8,17,27,34,49,67),
        'sunfall':(11,28,44,61,74,82,97,121),'win':(8,16,23,34,46,55)}
HOLD={'pounce':3,'flare':4,'sunfall':5}
SCORES={
'rhino':('He drops his right shoulder, sights down the horn and drives through in two head beats.',-1,97,89,7,
 'bend -2 -10 -6 5 9 -1 / neck -3 -9 -7 -3 4 -2',
 'nod -3 -7 0 9 13 -2 / tilt 1 5 3 0 -1 1',
 'neck -2 4 -7 3 -10 2 7 -3 / bend -4 7 -4 3 1 -3 -6 2',
 'neck -7 -2 11 5 8 0 / nod -1 4 9 -3 1 -2'),
'rhino_lava':('The horn scoops up. A short snort sets off a high toss and a plunging head strike.',-1,85,93,10,
 'neck -3 -11 -6 12 15 0 / bend -1 -9 -2 8 11 -4',
 'neck -5 -12 1 16 11 3 / jaw 1 3 6 13 9 0',
 'neck 5 11 -2 7 14 -9 -7 3 / nod 3 8 -5 3 6 -6 4 -2',
 'bend -6 9 -7 4 -3 0 / earL 5 12 -8 7 -3 1'),
'rhino_earth':('A low shovel lift becomes a stamp, then a slow double nod before the final blow.',-1,115,77,6,
 'neck -5 -14 -9 7 12 -1 / nod -1 -4 3 7 8 1',
 'neck 2 9 4 -7 -4 1 / tilt -2 -3 -6 2 6 -2',
 'neck 5 -4 9 -6 11 -8 -6 -2 / nod 2 -5 3 -3 6 -7 1 3',
 'neck -5 -7 5 11 7 1 / bend 3 7 2 -6 -7 1'),
'rhino_sahara':('He feints across the target, cuts back with the horn and skims the ground in a long sweep.',1,91,85,12,
 'look -5 7 4 -5 -10 4 / bend 4 -3 -7 3 9 2',
 'bend 4 13 -4 -10 5 2 / neck -2 -6 -1 4 7 -1',
 'bend 5 12 2 -10 -7 5 12 -4 / neck 0 -2 4 9 4 -6 -4 2',
 'tilt 3 8 2 -6 4 -1 / neck 3 5 12 8 2 1'),
'rhino_crystal':('He stamps the spires up, holds the horn level, then fractures the line with a sideways flick.',1,111,73,5,
 'neck 1 10 4 -7 1 6 / nod 4 8 0 -4 5 2',
 'nod 4 11 4 1 1 -3 / bend -4 -8 -2 0 0 3',
 'bend 3 -6 6 0 10 -6 -11 2 / neck -2 4 8 -3 6 -7 -2 5',
 'tilt -3 4 8 0 -8 -3 / nod -1 3 5 8 4 0'),

'giraffe':('The neck counterbalances the kick, then points skyward in a rising sequence of lance cues.',-1,107,77,9,
 'bend 2 7 9 6 3 -3 / nod 0 -3 1 6 9 -2',
 'neck -2 -9 -5 7 8 1 / nod 2 4 8 13 8 -2',
 'bend -4 8 -9 8 -2 -8 -9 3 / nod 3 -3 5 -2 6 13 7 1',
 'look -6 8 11 5 -4 -2 / neck -3 1 8 11 5 -2'),
'giraffe_amber':('A high hammer drop gives way to a fast chin flick and a broad, low scything arc.',1,96,84,7,
 'neck 4 11 2 -15 -13 2 / tilt 2 6 5 -5 -4 0',
 'nod -2 4 9 -7 5 0 / bend -3 -6 -1 5 8 1',
 'bend 2 -6 3 14 9 -10 -15 4 / neck -3 -9 -3 6 0 -11 -9 2',
 'bend -5 -7 4 10 -1 -4 / nod 4 7 5 -5 3 0'),
'giraffe_acacia':('The muzzle traces a thorn hook, bends low, then unfurls from the base of the neck.',-1,113,76,8,
 'bend -4 -13 -7 8 14 1 / tilt -2 -7 0 5 4 -1',
 'neck 0 -7 -11 3 8 2 / bend -5 8 11 -5 -8 1',
 'neck -3 -9 -12 -4 2 9 12 4 / nod -2 -6 3 7 12 8 4 0',
 'nod -2 -7 3 11 4 1 / tilt 2 -4 -6 -1 5 0'),
'giraffe_diamond':('She draws a diagonal lash, marks two corners with her nose, then cuts across the centre.',-1,88,69,6,
 'bend -3 -12 -5 8 11 -1 / neck 3 6 1 -9 -12 2',
 'bend -4 10 8 -9 -5 2 / look -6 3 -7 -4 6 0',
 'tilt -5 2 8 0 -7 6 8 0 / bend 4 -7 -5 9 13 -6 -12 3',
 'tilt 4 8 1 -8 -3 1 / look -2 -8 4 8 1 -1'),

'flamingo':('The raised leg is balanced by an open wing. The wings take turns leading a dancing finish.',-1,105,83,9,
 'flapL 7 22 37 43 24 13 / flapR 4 9 17 11 8 4',
 'flapL 6 23 48 27 17 6 / flapR 4 13 23 51 32 9',
 'flapL 10 40 11 33 12 50 36 14 / flapR 19 12 35 10 31 47 26 9',
 'bend -6 10 -11 8 -6 2 / flapL 4 12 43 21 32 8'),
'flamingo_frost':('A single wing draws a crescent before both wings fan out and hold a still, icy silhouette.',1,114,72,7,
 'flapL 8 13 32 51 33 12 / bend -2 -8 -4 6 10 2',
 'flapR 11 31 8 47 42 11 / flapL 6 20 5 52 37 10',
 'flapR 7 12 21 11 33 49 49 36 / flapL 6 13 21 11 32 49 49 36',
 'neck -3 6 9 7 3 -1 / crest 4 9 13 10 1 -3'),
'flamingo_peacock':('He bows the crest, displays each wing in turn, then lifts his head through the spread fan.',-1,109,75,11,
 'neck 3 9 -1 -11 -4 3 / crest 2 11 5 -9 7 2',
 'flapL 9 35 46 51 43 18 / flapR 5 8 19 49 45 21',
 'neck 2 6 -5 -13 -4 10 13 3 / crest 7 11 3 -5 9 12 10 1',
 'flapL 9 25 49 47 27 9 / flapR 3 11 31 48 35 11'),
'flamingo_phoenix':('The wings flick out like quills, fold tight, then burst open from a deep bow.',1,83,86,8,
 'flapL 5 11 29 54 18 10 / flapR 4 23 15 9 24 5',
 'neck -3 -10 -14 11 13 3 / flapL 10 36 7 53 26 9',
 'flapL 12 28 13 4 6 50 41 23 / flapR 4 22 18 6 4 48 45 17',
 'flapL 17 8 49 20 36 8 / neck -9 -6 10 14 7 2'),
'flamingo_thunderbird':('He calls over one shoulder, snaps the wings shut on the stomp and breaks into a diving fan.',-1,89,89,13,
 'bend -6 -12 -7 3 7 0 / jaw 0 3 12 18 11 0',
 'flapL 9 23 47 9 18 6 / flapR 14 32 43 8 11 4',
 'neck -5 8 2 -8 -12 8 12 1 / flapR 13 35 8 40 11 52 29 17',
 'crest 2 10 -4 13 6 1 / jaw 2 4 17 7 13 0'),

'meerkat':('A quick right jab leads into a two-paw lift and a low alternating dig before the uppercut.',-1,82,94,13,
 'reachR -5 -13 11 46 18 -4 / reachL 2 12 7 -11 -4 4',
 'reachL -2 9 28 49 31 12 / reachR 1 7 19 46 28 5',
 'reachL 17 -9 26 -12 18 -8 12 4 / reachR -6 21 -11 19 -9 47 12 3',
 'reachR 7 34 14 41 21 5 / look -8 10 5 -8 6 1'),
'meerkat_star':('A trailing paw whips past the shoulder. The second paw takes the lead on the comet strike.',1,76,92,14,
 'reachL 6 -17 4 48 9 -6 / tilt 1 -7 -4 10 5 0',
 'reachR 6 20 -8 49 23 4 / reachL -4 -6 28 17 5 -3',
 'reachL 4 29 -7 12 -15 51 24 5 / tilt -4 8 4 -7 -9 10 2 -3',
 'reachL -2 14 49 8 27 2 / reachR 3 25 9 31 12 4'),
'meerkat_storm':('He sights along one forearm, draws both paws to his chest and signals directly overhead.',-1,84,80,9,
 'reachR 9 19 34 50 29 6 / look -4 -10 3 0 0 4',
 'reachL 8 -5 11 45 38 15 / reachR 13 5 18 47 32 10',
 'reachL 7 22 18 -7 16 50 44 19 / nod 0 5 -4 6 9 14 13 -3',
 'tilt 6 11 -3 -8 5 1 / reachR 9 24 12 39 16 1'),
'meerkat_blackhole':('Both arms pull inward against an invisible weight, releasing it with a tiny delayed nod.',-1,118,68,6,
 'reachL 3 25 43 7 10 5 / reachR 8 15 37 11 5 3',
 'reachL 3 18 49 9 5 15 / reachR 2 28 43 14 3 11',
 'reachR 8 13 29 38 51 9 5 16 / nod -3 -8 3 -4 -7 -8 -13 3',
 'reachL 14 27 41 12 9 5 / reachR 4 15 40 18 7 1'),

'tortoise':('He tucks behind the shell, peeks out on the pulse and hides again for the cannonball.',-1,112,67,7,
 'retract .12 .46 .78 .98 .91 .34 / bend -2 -6 -4 3 5 -1',
 'retract .16 .51 .28 .03 .12 .26 / nod -1 -5 2 10 8 1',
 'retract .1 .38 .61 .72 .94 1 .96 .48 / tilt 3 6 2 -3 -6 -1 4 1',
 'retract .32 .45 .09 .01 .16 .04 / look -4 1 7 9 -5 1'),
'tortoise_mesa':('The shell rocks onto one edge, rises under the chin and settles in successive heavy beats.',-1,117,58,5,
 'roll -1 -2.2 -1.3 2 2.4 .2 / retract .11 .53 .84 .97 .85 .41',
 'neck -3 -8 -2 9 11 4 / nod -2 -4 3 6 8 -1',
 'pitch 1 -1 2 -1 2 0 -2 1 / retract .21 .45 .29 .66 .84 .97 .88 .46',
 'nod -1 7 2 8 1 -1 / neck -2 0 6 9 6 2'),
'tortoise_island':('A shallow ram becomes a rolling swell. The head disappears beneath the shell at the crest.',1,108,68,8,
 'retract .17 .34 .62 .88 .68 .27 / tilt 1 5 6 -3 -7 -1',
 'bend 4 9 4 -7 -9 3 / nod -1 -5 4 11 5 -3',
 'retract .16 .43 .12 .42 .76 .94 .81 .37 / roll .5 1.4 .6 -1.2 -1.9 .5 1.8 -.2',
 'bend 3 8 -3 -8 5 2 / neck -4 2 7 5 8 0'),
'tortoise_sahara':('He twists into the sand, lifts his muzzle above the rim and dips back under in stages.',1,98,74,9,
 'retract .18 .6 .81 .95 .73 .25 / tilt -3 -7 -2 4 7 1',
 'retract .16 .49 .31 .04 .14 .35 / neck -4 -6 2 9 7 2',
 'neck 3 7 3 8 1 -4 -5 1 / retract .22 .45 .24 .33 .75 .99 .93 .42',
 'tilt 3 8 -1 -6 4 1 / retract .26 .07 .03 .13 .07 .02'),
'tortoise_gemshell':('She squares the shell, aims the facets with a small tilt and folds into a compact impact.',-1,109,64,5,
 'retract .13 .34 .81 .92 .76 .38 / bend 4 6 2 0 0 -3',
 'tilt -4 -8 2 7 1 -3 / nod -2 -3 5 9 8 -2',
 'retract .24 .4 .31 .6 .85 .99 .89 .49 / nod -1 3 7 2 -1 -3 2 4',
 'nod 2 5 7 6 3 -1 / tilt -3 -6 2 7 5 1'),
'tortoise_woodland':('He sights along three branches, draws in and slowly lifts his neck to full height.',-1,103,72,11,
 'bend -5 -10 1 9 4 -6 / nod 1 -4 2 7 2 6',
 'retract .14 .53 .33 .04 .11 .06 / neck -3 -7 -2 9 8 3',
 'neck -3 -7 -4 0 6 10 11 6 / bend 5 8 -5 -3 4 1 -3 0',
 'look 5 9 -6 -9 5 2 / nod -3 6 2 8 2 -2'),

'lion':('A broad rake turns into a chest-led roar. His muzzle dips and locks at the end of the maul.',-1,102,87,8,
 'bend -2 -8 -4 5 9 0 / tilt 1 -6 1 6 3 -2',
 'neck -5 -11 4 19 13 4 / jaw 0 2 9 20 14 5',
 'neck 2 -6 4 -4 -8 3 -7 4 / jaw 3 6 3 8 20 2 4 1',
 'crest 6 2 -9 7 -4 2 / jaw 1 3 16 10 13 1'),
'lion_moon':('The muzzle follows a crescent over the paw, turns upward, then dips into eclipse.',-1,110,79,10,
 'bend -2 -12 -7 8 13 2 / tilt 4 8 1 -6 -4 3',
 'neck -3 -7 3 17 16 7 / look 3 7 1 -5 -2 4',
 'neck 4 9 1 -3 -8 -3 -10 6 / bend -3 6 9 3 -5 -8 4 7',
 'look 3 11 5 -7 -10 -2 / tilt -3 3 7 2 -4 -1'),
'lion_sahara':('He rakes from a low crouch, calls to one side and looks back across the dust after the bite.',1,95,85,12,
 'neck -3 -8 -9 -4 -6 1 / tilt -2 7 3 -4 -6 0',
 'bend -3 4 12 8 -7 -3 / jaw 0 5 13 18 10 3',
 'look -7 9 -8 3 8 -3 -11 7 / jaw 0 3 7 6 18 1 6 3',
 'bend 3 7 -3 -10 6 1 / earR 4 12 15 -4 8 1'),
'lion_shadow':('He bites without warning, crosses the paws and snaps his gaze from one flank to the other.',1,80,74,13,
 'jaw 0 3 19 1 4 0 / bend -1 -5 -2 6 -5 2',
 'neck -2 -8 -5 -2 -7 3 / tilt 1 -6 -2 7 -8 2',
 'look 5 -8 10 -7 -4 1 -10 6 / tilt -3 4 -7 4 1 -4 -6 2',
 'look -8 5 9 4 -10 1 / crest 4 7 -3 5 -7 1'),

'cheetah':('The eyes stay level through the leap, follow two cuts and lock ahead for the final dash.',-1,84,88,9,
 'nod 1 -2 3 4 6 -2 / tilt 2 -3 0 3 -1 0',
 'bend -4 -9 -3 9 -10 2 / look 3 6 0 -4 5 -1',
 'look -4 7 -5 2 0 0 2 -3 / neck -4 -8 -4 -11 -7 -1 -8 3',
 'tail 9 -12 19 -10 11 2 / look 4 10 -7 4 -3 1'),
'cheetah_thunder':('He swings in a low arc, throws his head up and dives with the tail following late.',-1,92,82,10,
 'bend -2 -8 -1 7 10 1 / neck -3 -6 -4 -1 -5 3',
 'neck -5 -10 -3 18 8 2 / jaw 0 3 11 16 13 3',
 'neck 4 -7 3 -6 -9 -2 -9 4 / tail -8 -16 14 -10 -24 0 23 -10',
 'crest 2 7 -7 9 6 -3 / jaw 2 8 14 4 8 1'),
'cheetah_lightning':('A sharp glance foreshadows each change of direction. The tail whips across on the final line.',1,74,89,14,
 'look 8 -11 10 -4 -6 3 / tilt -4 6 -5 3 5 -1',
 'look 7 -10 10 -7 9 -3 / bend 2 4 -3 6 -5 2',
 'tail -8 21 -19 16 20 -5 -22 7 / neck -2 -8 -3 -6 -8 -1 -7 4',
 'look 9 -11 7 -3 6 0 / tail -11 19 -14 15 -6 -1'),

'elephant_war':('He shields the trunk behind a tusk, unfurls it for the cry and folds it back as both feet land.',-1,111,69,6,
 'trunk 6 17 29 38 34 12 / sway -5 -16 -10 8 17 -4',
 'trunk 11 21 44 56 43 17 / earL 7 14 3 -14 -8 2',
 'trunk 9 18 31 47 40 24 17 12 / sway -3 8 6 -9 -6 0 4 -2',
 'trunk 12 21 48 51 33 12 / earR 6 13 -8 -12 5 0'),
'elephant_dino':('A guarded sweep sets up a jab of the trunk. The head follows a slow upward curl into the stomp.',-1,115,64,5,
 'trunk 6 13 22 32 27 8 / bend -2 -7 -5 6 8 -2',
 'trunk 9 23 36 31 19 8 / nod 1 4 6 -4 2 1',
 'trunk 7 13 24 34 40 23 18 10 / neck -2 1 3 7 5 -4 1 3',
 'trunk 8 16 34 27 39 11 / nod -2 4 7 1 6 -1'),
'elephant_frost':('The trunk sweeps like a pendulum, rises in one long breath and settles after the second footfall.',1,118,67,6,
 'sway 4 14 16 -6 -18 1 / trunk 8 14 23 33 37 16',
 'trunk 6 14 35 52 47 23 / sway 3 -7 -3 0 4 2',
 'trunk 7 14 23 42 37 26 16 17 / earR 5 9 2 -9 -6 5 10 -3',
 'trunk 9 18 38 49 41 14 / sway -2 -9 -6 6 12 1'),
'elephant_sahara':('He swings the tusks high, turns the trunk into a side wind and strikes after a slow coil.',1,104,72,8,
 'bend 2 9 6 -5 -9 1 / trunk 8 19 28 36 29 8',
 'sway 3 11 3 -13 -6 6 / trunk 7 18 23 38 29 13',
 'sway 5 12 -6 -12 5 8 1 -7 / trunk 8 15 29 40 37 23 22 11',
 'trunk 7 18 41 32 44 15 / sway 5 11 3 -10 -4 3'),

'jackal_odin':('He thrusts straight ahead, tracks a raven on either side and pounces after a measured pause.',-1,105,83,11,
 'neck -3 -7 6 3 -5 3 / nod 3 11 6 -9 -3 4',
 'look 7 -13 -5 13 -10 3 / earL 6 -5 13 -6 9 0',
 'neck 3 8 2 -8 -10 2 -6 1 / bend 6 -5 9 1 -5 4 7 -4',
 'earL 8 -5 12 3 9 -1 / look 6 12 3 -10 -5 1'),
'jackal_zeus':('The ears flatten into the bite. He raises the muzzle to cast and whips it low on the strike.',-1,79,91,12,
 'earR 4 14 24 19 7 -3 / jaw 3 9 21 0 6 1',
 'nod 4 12 14 -9 -3 3 / bend -2 -7 3 5 -3 1',
 'neck -4 4 8 -5 -8 1 -9 4 / nod 1 8 3 -5 6 -4 -8 2',
 'earR 5 17 -7 11 -4 2 / nod 3 7 12 4 8 0'),
'jackal_sphinx':('He closes the jaws precisely, turns a questioning glance into a feint and springs from stillness.',-1,114,73,7,
 'tilt 1 -4 -7 3 6 1 / jaw 1 4 15 1 4 1',
 'tilt -3 -8 -6 7 5 1 / look 3 8 2 -10 -7 4',
 'neck 1 1 1 -3 -7 2 -6 1 / look 2 2 -4 -6 0 0 5 2',
 'tilt -3 -7 -7 5 6 0 / nod 1 4 7 6 2 1'),
'jackal_pharaoh':('A compact snap precedes a high ceremonial call and a sweeping hunt that ends on a locked bite.',1,94,79,9,
 'bend -2 -7 -4 6 8 -1 / jaw 1 6 19 1 5 2',
 'neck -4 -9 5 18 16 7 / earR 4 9 14 3 -6 0',
 'bend 4 8 -6 -9 -4 5 9 -2 / jaw 2 6 8 3 19 0 3 1',
 'neck 1 7 13 14 7 2 / jaw 0 4 15 6 3 0'),
}
NOTES={k:v[0] for k,v in SCORES.items()}

def _track(values,frames,duration,stop=0):
    assert len(values)==len(frames)
    curve=[(0.,0.)]
    for f,v in zip(frames,values):
        curve.append((f/24,float(v)))
        if stop and f==frames[-3]:
            curve.append(((f+stop)/24,float(v)))
    return curve+[(duration,0.)]

def _accent(target,name,values,grid,duration,amount):
    # Blend at the supplied animator's keys. Both timelines are evaluated
    # independently in seconds, so a pause in one does not retime the other.
    from bisect import bisect_left
    base=target.get(name,[(0.,0.),(duration,0.)])
    times=[v[0] for v in base]
    out=[(0.,0.)]
    for t,v in zip(grid,values):
        i=min(len(base)-1,max(1,bisect_left(times,t)))
        a,x=base[i-1]; b,y=base[i]
        u=max(0.,min(1.,(t-a)/(b-a)))
        source=x+(y-x)*u*u*(3-2*u)
        out.append((t,source+(v-source)*amount))
    target[name]=out+[(duration,base[-1][1])]

def direct(k,clips):
    """Apply the shot list to the fitted contact solves, preserving action metadata."""
    if k not in SCORES:return clips
    note,lead,pace,load,amplitude,*directions=SCORES[k]
    rate=pace*.01
    force=load*.01
    family=k.partition('_')[0]
    bird=family=='flamingo'
    shell=family=='tortoise'
    cat=family in ('lion','cheetah')
    # Anticipation, impact, recoil and recovery of each short attack.
    # Each opponent reacts to the existing markers at .42 and .92 seconds.
    for key,side,contact,pattern in [
        ('attack',-1,.42,(.18,.55,.82,1.,-.41,-.19,.18)),
        ('Claw',1,.42,(.19,.61,.73,.86,-.56,-.21,.26)),
        ('Heavy',lead,.92,(.11,.86,1.,.74,-.69,-.31,.17)),
        ('magic',-lead,.92,(-.24,-.83,-.69,.53,.89,.26,-.19))]:
        d,tr,_=clips[key]
        cast=key=='magic'
        heavy=key=='Heavy'
        post=d-contact
        if key=='Claw':
            stagger=.035
        else:stagger=0.
        grid=(contact*.12,contact*(.49-.13*rate)+stagger,contact*(.87-.17*rate),contact,contact+.21*post,contact+.44*post,contact+.76*post)
        direction=[x*side*amplitude for x in pattern]
        _accent(tr,'bend',direction,grid,d,.54 if cat else .46)
        _accent(tr,'look',[-x*.63 for x in direction],grid,d,.68)
        _accent(tr,'tilt',[side*j*force for j in (1,5,8,-5,-8,2,1)],grid,d,.60)
        _accent(tr,'yaw',[side*q*force for q in (.5,2.8,3.9,-2.5,-3.1,1,.2)],grid,d,.39)
        _accent(tr,'arch',[-1,2,4 if heavy else 2.6,-2,-1,2,.5],grid,d,.43)
        # Follow-through by appendage. The time shift is built into the
        # tracks rather than delaying the key at which a jaw or foot lands.
        lag=.038 if cat else .076
        after=[v+lag for v in grid]
        if family=='elephant':
            _accent(tr,'sway',[side*j for j in (2,8,15,-3,-15,-7,5)],after,d,.49)
        elif bird:
            _accent(tr,'crest',[1,6,9,-7,-5,6,2],after,d,.78)
        elif family=='meerkat':
            _accent(tr,'wag',[2,6,12,8,3,7,1],after,d,.9)
        elif shell:
            _accent(tr,'tilt',[-x*.63 for x in direction],grid,d,.45)
        else:
            _accent(tr,'tail',[-side*j*force for j in (1,7,19,15,-11,-13,3)],after,d,.64)
        if not cast:
            for ear,offset in (('earL',.02 if lead<0 else 0.),('earR',0. if lead<0 else .02)):
                _accent(tr,ear,[q*force for q in (1,5,10,15,11,5,-3)],[t+offset for t in grid],d,.62)
    # A separate physical guard, startle, recovery and fall for each stance.
    d,tr,_=clips['Battle']
    g=(.29*rate,.84*rate,1.34,1.9,2.53,3.14,3.67,4.5,4.98)
    _accent(tr,'look',[amplitude*lead*q for q in (.1,.82,1.,.27,-.4,-.94,-.49,.13,.16)],g,d,.91)
    _accent(tr,'tilt',[lead*q*force for q in (-1,-3,-4,1,4,3,1,-2,-1)],g,d,.85)
    _accent(tr,'neck',[-1,-3,-6,-4,3,6,1,2,-1],g,d,.47)
    d,tr,_=clips['Guard']
    g=(.09,.26*rate,.5,.78,.91,1.13,1.59,1.83)
    _accent(tr,'tilt',[lead*q*force for q in (1,3,5,7,2,-3,-1,1)],g,d,.84)
    _accent(tr,'look',[lead*q*amplitude for q in (0,.4,.66,.62,-.3,-.56,.18,0)],g,d,.65)
    if cat or family=='jackal':
        _accent(tr,'crest',[1,3,6,8,11,4,1,-1],g,d,.78)
    for key in ('hit','RecoilR'):
        d,tr,_=clips[key]
        strong=key=='RecoilR'
        s=1 if strong else -1
        intensity=force*(1. if strong else .52)
        g=(.043,.114,.20*rate+.019,.331,.514,.721,.985)
        if family in ('elephant','rhino','giraffe'):
            g=(.056,.14,.258,.38,.61,.84,1.0)
        _accent(tr,'tilt',[s*intensity*v for v in (2,8,11,5,-5,-2,1)],g,d,.68)
        _accent(tr,'look',[s*intensity*v for v in (3,9,12,4,-4,-2,0)],g,d,.64)
        _accent(tr,'nod',[intensity*v for v in (1,6,9,-4,-2,1,0)],g,d,.56)
        _accent(tr,'neck',[intensity*v for v in (2,6,8,2,-4,-1,0)],g,d,.53)
        _accent(tr,'earL',[v*intensity for v in (2,8,15,10,3,-4,1)],g,d,.65)
        _accent(tr,'earR',[v*intensity for v in (3,10,13,8,1,-2,0)],g,d,.65)
    for key in ('Knockout','die'):
        d,tr,_=clips[key]
        sudden=key=='Knockout'
        side=1 if sudden else -1
        g=(.09,.24*rate,.42,.68,.93,1.16,1.64,2.23,2.85) if sudden else (.17,.41*rate,.67,1.04,1.39,1.77,2.08,2.53,2.9)
        _accent(tr,'tilt',[0,2*side,5*side,7*side,4*side,3*side,1*side,0,0],g,d,.78*force)
        _accent(tr,'tail',[v*lead*force for v in (1,11,16,8,-6,-4,-9,-8,-9)],g,d,.59)
        _accent(tr,'earL',[1,8,11,13,17,15,18,18,18],g,d,.64)
        _accent(tr,'earR',[1,6,14,16,13,17,18,18,18],g,d,.67)
        _accent(tr,'breath',[.16,.39,.69,.36,.1,.31,.44,.24,.1],g,d,.82*force)
    # The long attacks have full hand-keyed gestures in addition to the
    # fitted footfall and weight transfer tracks. Feet never share a curve
    # with independent neck, arm, wing and trunk articulations.
    for key,shot in zip(FRAMES,directions):
        d,tr,_=clips[key]
        frames=FRAMES[key]
        hold=HOLD.get(key,0)
        for row in shot.split('/'):
            name,*numbers=row.split()
            values=[float(v) for v in numbers]
            tr[name]=_track(values,frames,d,hold)
        if key=='sunfall':
            times=(.31,.69,1.13,1.68,2.01,2.41,2.79,3.09,82/24,87/24,4.15,4.73,5.38)
            breaths=(.15,.74,.52,.14,.41,.86,.54,.96,.12,.1,.16,.73,.32)
            _accent(tr,'breath',breaths,times,d,.92*force)
        elif key=='win':
            grid=(.21,.43*rate,.86,1.12,1.63,2.06,2.38)
            _accent(tr,'yaw',[lead*q*force for q in (.7,1.7,3,2,-1.4,-2,.8)],grid,d,.72)
            _accent(tr,'arch',[q*force for q in (1,2.4,-1,-2,1,1.5,0)],grid,d,.71)
    return clips
