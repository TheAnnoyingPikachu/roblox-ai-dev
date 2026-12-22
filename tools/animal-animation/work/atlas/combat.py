"""Combat study. The pose curves live in the animal's moving space.
The arena owns travel and hit resolution. Feet remain independent of the body.
Angles are in degrees and offsets use the fitted hip-to-ground measure.
"""
# Per-performer cues. Rows are: first strike, release, finisher.
# "Charge" is a grounded build and "rush" is a split-lead leg cycle.
CARD = {
'cheetah':('leap','fan','rush'),
'cheetah_dino':('leap','fan','rush'),
'cheetah_lightning':('dart','chain','flash'),
'cheetah_thunder':('rake','gather','crash'),
'cheetah_hurricane':('coil','gather','crash'),
'elephant':('sweep','cast','quake'),
'elephant_frost':('sweep','ice','quake'),
'elephant_war':('sweep','cry','quake'),
'elephant_dino':('sweep','spike','quake'),
'elephant_sahara':('sweep','gust','quake'),
'elephant_ocean':('sweep','wave','quake'),
'flamingo':('kick','dart','dance'),
'flamingo_dino':('kick','dart','dance'),
'flamingo_peacock':('crown','fan','regal'),
'flamingo_frost':('arc','pyre','freeze'),
'flamingo_phoenix':('quill','blaze','rebirth'),
'flamingo_thunderbird':('call','stomp','dive'),
'giraffe':('kick','lance','rain'),
'giraffe_dino':('kick','lance','rain'),
'giraffe_diamond':('lash','cage','cut'),
'giraffe_amber':('hammer','burst','scythe'),
'giraffe_acacia':('lash','grow','tree'),
'jackal':('snap','pack','ambush'),
'jackal_dino':('snap','leap','ambush'),
'jackal_pharaoh':('fang','judge','hunt'),
'jackal_odin':('spear','ravens','end'),
'jackal_zeus':('shock','bolt','storm'),
'jackal_ocean':('snap','wave','hunt'),
'jackal_sphinx':('fang','mist','ambush'),
'lion':('rake','roar','maul'),
'lion_dino':('rake','roar','maul'),
'lion_moon':('crescent','moon','eclipse'),
'lion_shadow':('snap','double','pride'),
'lion_sun':('leap','flare','fall'),
'lion_ocean':('rake','wave','crash'),
'lion_sahara':('rake','mist','pride'),
'meerkat':('jab','orb','burrow'),
'meerkat_dino':('jab','orb','burrow'),
'meerkat_blackhole':('dark','pull','horizon'),
'meerkat_star':('dash','cast','comet'),
'meerkat_storm':('ray','beam','ship'),
'rhino':('shoulder','lance','rush'),
'rhino_dino':('shoulder','club','rush'),
'rhino_crystal':('spires','beam','crash'),
'rhino_earth':('gore','quake','split'),
'rhino_lava':('gore','erupt','crater'),
'rhino_sahara':('shoulder','gust','split'),
'rhino_ocean':('shoulder','wave','crater'),
'tortoise':('spin','nova','shell'),
'tortoise_dino':('spin','nova','shell'),
'tortoise_woodland':('volley','grow','tree'),
'tortoise_mesa':('boulder','butte','slide'),
'tortoise_island':('ram','wave','breaker'),
'tortoise_sahara':('spin','butte','slide'),
'tortoise_gemshell':('ram','nova','shell'),
}
# Primary limb, load, head reach, weight, expressive accent.
BODY={
 'lion':('rake','maul','roar',1,.97,15),
 'cheetah':('rake','leap','fan',1.1,1.05,19),
 'jackal':('snap','leap','pack',1,1,25),
 'elephant':('sweep','thrust','cry',.78,.82,12),
 'rhino':('gore','shoulder','erupt',.77,.82,10),
 'tortoise':('nip','ram','nova',.62,.73,7),
 'flamingo':('wing','kick','call',.85,.9,9),
 'giraffe':('lash','kick','lance',.8,.9,14),
 'meerkat':('jab','double','orb',.88,.91,23),
}
# Kinematic tolerances and timing signature for heavier silhouettes, lighter
# variants, and sensitive head ornaments. Leading side, reach, head, lead timing.
FORM={
 'sahara':(1,.88,.82,.81),'ocean':(-1,.91,.85,1.13),
 'dino':(-1,.85,.79,1.18),'hurricane':(1,1.02,.91,.84),
 'thunder':(-1,.94,.89,.86),'lightning':(1,1.04,.95,.72),
 'war':(-1,.87,.79,.89),'frost':(1,.87,.86,1.16),
 'peacock':(-1,.94,.87,1.13),'phoenix':(1,1,.92,.88),
 'thunderbird':(-1,.91,.83,.78),'acacia':(-1,.86,.77,1.2),
 'amber':(1,.9,.88,.92),'diamond':(-1,.92,.8,.85),
 'odin':(-1,.91,.82,1.06),'pharaoh':(1,.95,.87,.86),
 'sphinx':(-1,.91,.87,1.13),'zeus':(-1,1,.94,.77),
 'moon':(-1,1,.86,1.11),'shadow':(1,1.02,.9,.77),'sun':(-1,.9,.85,1.09),
 'blackhole':(-1,.91,.84,1.18),'star':(1,.98,.94,.76),
 'storm':(-1,.95,.87,.84),'crystal':(1,.92,.8,1.13),
 'earth':(-1,.88,.79,1.2),'lava':(-1,.87,.88,.82),
 'gemshell':(-1,.93,.87,1.1),'island':(1,.84,.74,1.19),
 'mesa':(-1,.88,.77,.92),'woodland':(-1,.87,.81,1.13),
}
ATTACKS=('attack','Claw','Heavy','magic','pounce','flare','sunfall')
def markers(book):
    times={}
    for name,(d,h) in zip(ATTACKS,[(1.25,.42),(1.25,.42),(2.1,.92),(2,.92)]+[(x['duration'],x['hit']) for x in book]):
        times[name]=[0,.26*h,h-min(.35,h*.37),h,h+min(.24,(d-h)*.21),h+(d-h)*.47,h+(d-h)*.83]
    return times

def build(k,animal,book):
    clips={}
    basic,heavy,cast,weight,head,ears=BODY[animal]
    side,reach,flex,tempo=FORM.get(k.partition('_')[2],(-1,1,1,1))
    head*=flex
    weight*=reach
    bird=animal=='flamingo'; sentry=animal=='meerkat'
    shell=animal=='tortoise'; tusk=animal=='elephant'; horn=animal=='rhino'
    high=animal=='giraffe'; feline=animal in ('cheetah','lion')
    biped=bird or sentry
    limits={'F':.24,'L':.175,'U':.50,'chestF':.09,'hipF':.09,'chestU':.14,'hipU':.14,
            'pitch':4.5,'roll':4,'yaw':5,'neck':24,'bend':21,'nod':27,'tilt':15,'look':24,
            'tail':32,'crest':16,'wag':15,'blink':1,'retract':1,'jaw':24,'arch':7,'breath':1,
            'earL':28,'earR':28,'flapL':57,'flapR':57,'reachL':54,'reachR':54,'trunk':61,'sway':26}
    masks='neck bend nod tilt look jaw'.split()
    def begin(key,duration,label):
        nonlocal d,ch
        d=duration
        ch={}
        clips[key]=(d,ch,label)
    def line(channel,points,hold=False):
        data={0.:0.,d:0.}
        scale=head if channel in masks else (weight if channel in ('F','L','pitch','yaw','roll','arch','chestF','hipF','chestU','hipU') else 1.)
        for t,v in points:
            if 0<t<d:
                limit=limits.get(channel,1e6)
                value=max(-limit,min(limit,v*scale))
                if channel in ('breath','blink','jaw','retract','flapL','flapR'):value=max(value,0.)
                data[t]=float(value)
        if hold:data[d]=data[sorted(data)[-2]]
        if any(data.values()):ch[channel]=sorted(data.items())
        elif channel in ch:del ch[channel]
    def keypose(channel,values,lag=0,hold=False):
        assert len(values)==len(grid),(channel,key,grid,values)
        line(channel,[(t+lag,v) for t,v in zip(grid,values)],hold)
    def pose(hold=False,**kwargs):
        for c,values in kwargs.items():keypose(c,values,hold=hold)
    def eyes(t,width=.14,amount=1):
        line('blink',[(t-width*.45,0),(t,amount),(t+width*.29,amount),(t+width*.7,0)])
    def stride(lead,start,mid,down,release,home,length,height,angle,out=.045):
        sign=1 if lead.endswith('l') else -1
        step=(start,mid,down,release,(release+home)*.5,home)
        for suffix,values in [
             ('F',(0,-.16*length,length,length,.5*length,0)),
             ('L',(0,.6*out*sign,out*sign,out*sign,.66*out*sign,0)),
             ('r',(0,-angle,0,0,angle*.65,0)),('U',(0,height,0,0,height*.64,0)),
             ('s',(0,-.023,.042,.042,.016,0))]:
            line(lead+suffix,zip(step,values))
    ch={};d=0.;grid=()
    for idx,key in enumerate(ATTACKS):
        if idx<4:
            act=(basic,basic,heavy,cast)[idx]
            d,h=[(1.25,.42),(1.25,.42),(2.1,.92),(2,.92)][idx]
            label=({'lion':'Claw','cheetah':'Rake','jackal':'Bite','tortoise':'Snap','flamingo':'Wing',
                    'giraffe':'Lash','elephant':'Sweep','rhino':'Gore','meerkat':'Jab'}[animal]
                   +(' R' if idx==0 else ' L')) if idx<2 else ('Heavy' if idx==2 else 'Cast')
        else:
            card=book[idx-4];act=CARD[k][idx-4]
            d,h,label=card['duration'],card['hit'],card['title']
        begin(key,d,label)
        s=(-1 if idx==0 else 1) if idx<2 else side
        lead=('b' if biped else 'f')+('l' if s==1 else 'r')
        other=lead[0]+('r' if s==1 else 'l')
        a=min(.40,h*(.40 if idx==1 else .45))*tempo
        # Five sequential beats before and including the exact hit.
        # Extend the accent into the original film's hit-stop, then unwind.
        b=(.085 if idx<2 else .115) if idx<4 else (3,4,5)[idx-4]/24
        z=d-h
        pre=h-a
        grid=(h*.18,min(h*.42,pre*.74),pre,h-a*.42,h,h+b,h+z*.36,h+z*.64,h+z*.84)
        assert all(u<v for u,v in zip(grid,grid[1:])),(k,key,grid)
        def beat(name,*values,lag=0,sign=1):
            keypose(name,[v*sign for v in values],lag)
        def sweep(name,*v,lag=0):beat(name,*v,sign=s,lag=lag)
        f=(.78,.82,1.,.82,1.,.83,1.11)[idx]
        ranged=idx in (3,5)
        leap=act in ('leap','rush','maul','ambush','eclipse','pride','fall','hunt','flash','dart','dash','comet','dance','dive','shell','slide','breaker','end','crash','crater','rebirth')
        push=.082 if ranged else .177
        pose(F=[-.028,-.096*f,-.164*f,-.03,push*f,push*f,.086*f,-.04,.012],
             U=[-.028,-.061*f,-.146*f,-.102*f,-.082*f,-.086*f,-.135*f,-.046,-.016],
             pitch=[-1,-1.6,-3,-.4,1.6,1.4,-1.4,.65,0],
             hipF=[-.012,.018,.05,.023,-.034,-.036,-.01,.017,0],
             arch=[1,2,4,0,-2,-2,2,1,0],breath=[.15,.51,.94,.42,.08,.06,.29,.64,.24])
        sweep('L',-.014,-.044,-.086,-.058,-.012,-.01,.036,.012,-.014)
        sweep('yaw',1,2,4,1,-3,-3,-3.8,1,.2)
        sweep('roll',0,.8,1.6,.5,-1.3,-1.4,-1.74,.5,0)
        sweep('look',2,5,7,2,-5,-6,-8,3,1)
        beat('neck',-1,3,8,-3,-6,-6,-9,3,1)
        beat('nod',0,3,6,0,-4,-4,-6,3,0)
        beat('jaw',1,3,10,14,7,5,2,0,0)
        sweep('tail',0,-6,-15,-21,6,12,22,-9,3,lag=.064)
        beat('wag',0,-1,-5,4,8,11,6,-2,1,lag=.035)
        beat('crest',0,3,8,9,-4,-7,3,4,0,lag=.06)
        for l,j in (('L',1),('R',-1)):
            beat('ear'+l,0,ears*.24,ears*.65,ears,ears*.84,ears*.62,ears*.43,-6,2,lag=.018*(2+s*j))
        eyes(h+z*.42,.128,.72)
        if not sentry and not bird:
            stride(lead,h-.94*a,h-.54*a,h+.05,h+z*.35,h+z*.79,.225*weight*f,.127*weight,11*weight)

        if feline or animal=='jackal':
            if act in ('snap','fang','shock','maul','hunt','ambush','pride'):
                beat('neck',0,-3,-6,2,3,1,-9,4,1)
                beat('jaw',0,5,14,24,1,1,7,3,0)
                sweep('tilt',0,3,8,5,-6,-8,-9,2,0)
                sweep('bend',0,-3,-7,1,7,7,-6,2,0)
                beat('chestF',0,-.02,-.044,.048,.086,.078,.023,-.02,0)
            elif act in ('rake','crescent','double','fan','leap','dart','coil'):
                def rake(l,start,dt,side,amt):
                    # Sweep across the chest then catch the weight on a flat pad.
                    times=[start+dt*t for t in (0,.28,.64,1,1.21,1.52,1.93,2.23,2.65)]
                    for suffix,values in {
                      'U':[0,.136,.34,.28,.16,0,0,.102,0],
                      'L':[0,.064,.16,-.07,-.103,.015,.015,.047,0],
                      'F':[0,-.074,.139,.57,.47,.22,.22,.14,0],
                      'r':[0,-13,-21,13,6,0,0,-7,0],
                      's':[0,-.036,-.02,.105,.088,.045,.045,.016,0]}.items():
                        line(l+suffix,zip(times,[v*amt*(side if suffix=='L' else 1) for v in values]))
                span=min(max(.203,a),z*.47)
                rake(lead,h-span,span,s,weight*(.86 if idx<2 else 1))
                if act in ('double','fan','leap'):
                    rake(other,h+span*.19,span*.8,-s,.78*weight)
                sweep('tilt',0,2,7,3,-5,-6,-4,3,1)
                if act=='crescent':sweep('bend',-1,6,14,6,-11,-13,-16,4,1)
                if act=='coil':sweep('tail',-4,-22,-26,7,31,26,15,-9,1)
            elif act in ('rush','flash','storm','crash','fall','end','eclipse'):
                beat('neck',-5,-9,-12,-6,-2,-2,-11,4,0)
                beat('jaw',0,6,8,19,20,15,6,1,0)
                beat('arch',1,2,6,-2,-4,-4,3,2,0)
                sweep('bend',-4,7,2,-4,-7,-7,-9,4,1)
            else:
                # The cast travels from the ribs through the throat.
                ceiling=23 if act in ('roar','gather','moon','ravens','pack','judge') else 13
                beat('neck',-5,-9,-12,6,ceiling,ceiling*.92,12,5,-4)
                beat('jaw',0,0,4,13,23,21,16,5,1)
                beat('nod',-3,1,8,12,7,6,9,-3,1)
                beat('crest',0,2,5,-7,-9,6,11,-2,1,lag=.073)
                if act in ('chain','ravens','mist'):sweep('look',-3,8,-16,-2,12,14,-8,3,1)
                if act in ('spear','bolt','flare','wave'):beat('nod',3,9,18,4,-11,-12,-2,6,1)
            if k=='cheetah_lightning':sweep('L',.02,-.11,.103,-.074,-.068,-.061,.09,-.04,0)
        elif horn:
            drive=act in ('shoulder','rush','lance','beam','gust','wave')
            down=act in ('spires','quake','split','club','crater','crash')
            if drive:
                beat('neck',-3,-6,-8,-6,-2,-2,5,-2,0)
                beat('nod',2,-3,-5,0,6,7,12,-1,0)
                beat('chestF',0,-.017,-.049,.049,.085,.084,.021,-.02,0)
                if act=='shoulder':sweep('yaw',0,-1,-3,-2,5,5,3,-1,0)
                if act=='beam':beat('nod',0,4,13,7,2,2,2,6,0)
            elif down:
                beat('neck',-2,5,15,3,-10,-10,-6,2,0)
                beat('nod',0,4,10,-1,-5,-4,3,6,0)
                beat('pitch',-1,1,2,-1,-2,-2,-.5,1,0)
                stride(lead,h-1.15*a,h-.52*a,h,h+z*.43,h+.83*z,.23*weight,.32*weight,12)
                if act=='club':sweep('tail',0,-16,-27,0,28,31,17,-8,1)
            else:
                beat('neck',-2,-7,-12,-4,13,14,17,4,-2)
                beat('nod',1,-3,-5,1,8,9,12,-1,0)
                sweep('bend',2,6,11,5,-8,-10,-11,3,1)
                if act=='erupt':beat('pitch',0,-1,-3,1,4,4,1,-1,0)
            beat('jaw',0,1,1,2,5,5,2,0,0)
        elif tusk:
            beat('jaw',0,2,4,6,9,8,5,0,0)
            if act=='sweep':
                sweep('bend',2,5,11,4,-7,-8,-10,4,1)
                sweep('sway',0,7,16,14,-9,-11,-18,7,1,lag=.035)
                beat('trunk',3,11,19,29,37,38,31,9,1)
                beat('nod',-1,-3,-6,-2,6,7,8,-2,0)
            elif act=='quake':
                stride(other,h-.91,h-.64,h-.42,h+z*.32,h+.61*z,.133,.17,12)
                stride(lead,h-.51,h-.25,h,h+z*.56,h+.83*z,.168,.24,13)
                beat('trunk',2,14,46,40,23,17,22,12,2)
                beat('neck',-1,4,9,4,-4,-4,-1,3,1)
                line('U',[(.6,-.045),(1.23,-.09),(2.66,-.033),(h-.42,-.129),(h-.22,-.052),(h,-.147),(h+.27,-.095),(4.87,-.03)])
            elif act=='thrust':
                beat('trunk',0,9,19,33,38,36,28,11,2)
                beat('neck',-1,-4,-6,-3,5,6,9,-3,0)
            else:
                q={'ice':55,'cry':59,'wave':44,'spike':38,'cast':50,'gust':41}[act]
                beat('trunk',7,17,25,q*.69,q,q*.97,q*.66,14,3)
                beat('neck',-1,-3,-4,5,9,9,7,-1,0)
                beat('nod',0,3,7,8,6,4,1,-3,1)
                sweep('sway',0,-3,-7,-4,0,1,6,-2,0)
                if act=='cry':beat('earL',0,5,11,4,-17,-13,-6,3,0)
        elif high:
            if act=='kick':
                for suffix,vals in {
                    'U':[0,.04,.18,.38,.33,.29,.11,0,0],
                    'F':[0,-.035,-.087,.14,.53,.51,.26,.02,0],
                    's':[0,0,-.021,.033,.092,.081,.041,.005,0],
                    'r':[0,-2,-11,-17,11,9,-3,0,0]}.items():keypose(lead+suffix,vals)
                beat('neck',0,3,6,1,-6,-7,-4,2,1)
                sweep('L',-.03,-.075,-.126,-.135,-.124,-.1,-.07,-.03,0)
            elif act in ('lash','cut','scythe','hammer'):
                sweep('bend',2,7,17,7,-11,-13,-17,5,1)
                sweep('look',3,6,4,-3,-9,-10,-2,1,0,lag=.038)
                beat('neck',0,2,5,-5,-16,-17,-13,-2,2)
                if act=='hammer':beat('neck',0,4,12,3,-21,-22,-15,0,1)
                if act=='scythe':sweep('tilt',2,5,11,3,-7,-10,-6,3,0)
            else:
                beat('neck',-3,-9,-11,-4,8,9,4,-1,0)
                beat('nod',0,3,7,12,16,14,6,3,-1)
                if act in ('rain','cage','grow','tree'):sweep('bend',-2,6,11,4,-4,-6,-9,4,1)
                if act=='burst':beat('nod',-2,2,10,3,-6,-7,6,2,-1)
            beat('jaw',0,1,3,6,8,7,4,1,0)
        elif bird:
            rhythm=act in ('dance','regal','rebirth','freeze','dive')
            strike=act in ('wing','quill','arc','dart','crown')
            beat('neck',0,4,9,0,-13,-14,-7,4,1)
            beat('nod',2,3,4,-3,-7,-8,-3,1,0)
            beat('flapL',5,14,32,42,13,9,21,10,4)
            beat('flapR',3,11,28,39,14,10,23,12,4,lag=.027)
            if strike:
                beat('flap'+lead[-1].upper(),4,12,15,36,53,49,33,14,3)
                sweep('roll',0,-1,-3,1,4,4,3,-1,0)
                sweep('bend',0,-4,-7,-2,5,7,9,-3,0)
                if act=='crown':beat('crest',0,4,12,8,-6,-9,6,-2,0)
            if act in ('kick','stomp'):
                beat(lead+'U',0,.03,.16,.36,.27,.25,.16,.05,0)
                beat(lead+'F',0,-.04,-.1,.09,.47,.44,.18,-.012,0)
                beat(lead+'r',0,-3,-9,-19,9,11,-12,-2,0)
                if act=='stomp':stride(lead,pre-.26,h-.22,h,h+.44,h+1.14,.19,.29,17)
                sweep('L',-.02,-.08,-.12,-.132,-.125,-.12,-.09,-.04,0)
            if rhythm or act in ('fan','pyre','blaze','call'):
                beat('flapL',9,25,7,31,56,55,35,13,6)
                beat('flapR',8,22,6,29,55,53,33,11,6,lag=.024)
                beat('neck',-2,-6,-10,3,13,12,8,1,-2)
                beat('nod',0,-6,-12,8,15,15,7,1,0)
                if act in ('rebirth','blaze','dive'):
                    beat('U',-.08,-.145,-.216,-.12,-.057,-.065,-.123,-.043,-.024)
                    beat('neck',-8,-15,-19,-1,12,14,8,1,-3)
                if act=='dance':sweep('bend',-8,12,-15,4,13,14,-11,6,-2)
                if act=='freeze':beat('crest',2,4,9,11,15,15,15,6,0)
        elif sentry:
            if act in ('jab','double','dash','comet','burrow'):
                beat('reach'+lead[-1].upper(),2,-8,-18,19,53,45,16,-5,1)
                beat('reach'+other[-1].upper(),1,5,12,6,-10,-12,-6,3,0)
                if act=='double':
                    beat('reach'+other[-1].upper(),0,5,7,-12,-19,6,52,13,1)
                if act=='burrow':
                    beat('U',-.07,-.15,-.245,-.19,-.092,-.09,-.146,-.05,-.021)
                    beat('neck',-3,-8,-14,-7,18,15,7,-2,1)
                if act in ('comet','dash'):sweep('tilt',-1,-4,-10,1,12,12,8,-3,1)
            else:
                pull=act in ('pull','horizon','dark')
                highcast=act in ('ship','beam','cast')
                for j,n in enumerate(('reachL','reachR')):
                    beat(n,2,11,32,49,11,7,14,7,1,lag=j*.042) if pull else beat(n,-2,-5,6,34,52,50,32,13,4,lag=j*.028)
                beat('neck',0,3,7,11,16,14,7,-1,0) if highcast else beat('neck',0,-3,-8,2,6,7,3,1,0)
                if act=='ray':sweep('look',2,9,16,4,-6,-7,-12,3,0)
                if act=='horizon':beat('nod',0,-3,-12,-7,-9,-10,-12,5,1)
            beat('wag',4,8,12,9,4,2,7,2,1)
        elif shell:
            pull=act in ('spin','shell','slide','breaker','ram','boulder')
            beat('retract',.04,.28,.61,.84,.96,.95,.79,.32,.11) if pull else beat('retract',.08,.28,.58,.24,.03,.02,.11,.23,.03)
            beat('neck',0,-1,-2,1,4,4,5,1,0)
            beat('nod',0,1,2,3,7,6,3,1,0)
            if act=='nip':beat('jaw',0,6,16,22,0,0,5,1,0)
            elif act in ('volley','tree','grow','butte'):
                beat('neck',-2,-5,-6,2,13,14,8,-2,1)
                sweep('bend',-2,4,8,3,-6,-7,-4,2,0)
            elif act in ('nova','wave'):beat('nod',-1,-4,-7,3,14,13,11,4,0)
            else:
                for l in ('fl','fr','bl','br'):
                    beat(l+'U',0,.017,.065,.083,.094,.082,.053,.019,0)
                    beat(l+'F',0,-.023,-.044,-.064,-.09,-.07,-.03,-.013,0,sign=1 if l[0]=='f' else -1)
                    beat(l+'L',0,-.04,-.115,-.14,-.17,-.15,-.079,-.021,0,sign=1 if l[-1]=='l' else -1)
                    beat(l+'r',0,-2,-5,-8,-9,-8,-3,0,0)
                    line(l+'s',[])
                if act=='spin':sweep('yaw',0,-2,-4,0,5,5,4,-1,0)
                beat('jaw',0,1,2,1,0,0,0,1,0)
        # The heavy finish starts from a visible signal, not a prolonged hold.
        if idx==6:
            if leap and not shell and not biped:
                for l,offset in ((lead,0),(other,.21),('bl',.12),('br',.32)):
                    if tusk:continue
                    times=[.38+offset, .72+offset,1.08+offset,1.45+offset,1.76+offset,2.03+offset,2.41+offset,2.67+offset]
                    for suffix,values in {
                        'U':[0,.092,0,0,.111,0,0,0],
                        'F':[0,.036,.113,.113,.061,0,0,0],
                        'r':[0,-9,0,0,6,0,0,0]}.items():
                        key2=l+suffix
                        if key2 in ch:continue
                        line(key2,zip(times,[weight*v for v in values]))
            if act in ('rebirth','dance','dive'):
                for j,n in enumerate(('flapL','flapR')):
                    preflight=[(.38,12),(.83,33),(1.23,8),(1.75,36),(2.19,5),(2.53,3)]
                    line(n,[(t+.04*j,v) for t,v in preflight]+[(t,v) for t,v in ch[n] if t>2.65])
            line('blink',[(.31,0),(.45,.88),(.52,0),(1.68,0),(1.76,.93),(1.87,0),(h+.42,0),(h+.53,.68),(h+.61,0)])

    # Anchored challenge: look across the opponent, test distance, transfer weight.
    begin('Battle',5.5,'Face off')
    grid=(.38,.83,1.25,1.78,2.42,2.94,3.59,4.18,4.96)
    pose(F=[-.03,.04,.066,.095,.065,-.012,-.073,-.028,.035],
         U=[-.019,-.044,-.061,-.073,-.033,-.056,-.057,-.041,-.026],
         breath=[.22,.57,.44,.13,.72,.83,.22,.49,.24],
         neck=[1,-1,-5,-3,-1,2,5,2,-1],
         nod=[2,0,-2,1,3,2,-4,2,1])
    sweep('L',-.02,-.073,-.051,.02,.055,.079,.041,-.017,-.03)
    sweep('look',4,10,5,-2,-8,-11,-6,2,1)
    sweep('tail',-4,-8,-5,6,13,7,1,-9,-3,lag=.08)
    beat('earL',2,7,13,6,1,5,14,-4,1)
    beat('earR',1,4,6,4,2,15,6,3,1)
    stride(lead,.49,.88,1.31,3.24,4.19,.164*weight,.075*weight,7*weight)
    if horn:
        line(lead+'F',[(.49,0),(.88,.13),(1.31,.21),(1.57,.18),(1.9,-.078),(2.13,.03),(2.44,.157),(2.75,-.05),(3.24,-.05),(3.86,.055),(4.19,0)])
        line(lead+'U',[(.49,0),(.88,.083),(1.31,0),(1.9,0),(2.14,.059),(2.44,0),(3.24,0),(3.86,.051),(4.19,0)])
    elif bird:
        beat('flapL',3,7,13,5,3,11,17,6,1)
        beat('flapR',2,11,14,7,4,6,12,3,1)
    elif sentry:
        beat('reachL',-4,7,15,10,6,11,17,9,2)
        beat('reachR',3,10,16,9,4,17,19,6,1)
    elif tusk:
        beat('trunk',3,8,17,19,13,8,14,7,2)
        sweep('sway',4,12,9,3,-5,-12,-8,2,4)
    elif shell:beat('retract',.14,.17,.11,.04,.06,.16,.23,.12,.05)
    elif high:sweep('bend',3,6,5,3,-1,-5,-2,1,0)
    else:beat('jaw',1,3,7,4,1,0,5,3,0)
    eyes(3.21)
    begin('Guard',2,'Brace')
    grid=(.11,.32,.49,.76,.91,1.18,1.55,1.8)
    pose(U=[-.024,-.123,-.154,-.14,-.181,-.128,-.058,-.023],
         F=[-.01,-.047,-.033,.032,-.061,-.045,.039,.014],
         pitch=[-1,-2,-3,-2,-3,-2,1,0],neck=[-1,-4,-7,-4,-8,-4,-2,1],
         breath=[.12,.69,.87,.91,.24,.14,.51,.17],
         earL=[1,5,12,14,18,9,2,-1],earR=[1,6,10,15,17,8,1,0])
    if shell:beat('retract',.15,.75,.93,.9,1,.94,.36,.1)
    elif tusk:beat('trunk',3,13,29,35,31,26,19,4)
    elif high:beat('nod',1,5,7,3,6,5,-3,1)
    elif biped:
        for j,n in enumerate(('flap' if bird else 'reach')+s for s in ('L','R')):
            beat(n,4,17,24,25,31,22,12,4,lag=.028*j)
    else:beat('jaw',0,2,4,2,8,4,0,0)
    eyes(.916,.188)
    # The struck side recoils first, the far forefoot moves to save balance.
    for strong in (False,True):
        begin('RecoilR' if strong else 'hit',1.1,'Heavy recoil' if strong else 'Light hit')
        s=1 if strong else -1
        grid=(.046,.122,.209,.307,.425,.606,.81,.97) if strong else (.032,.083,.138,.214,.303,.436,.623,.831)
        force=1 if strong else .56
        def recoil(n,*values,mirror=False,lag=0):beat(n,*values,sign=(s if mirror else 1)*force,lag=lag)
        recoil('F',-.041,-.122,-.2,-.187,-.094,.052,.021,-.013)
        recoil('L',.026,.084,.131,.113,.037,-.041,-.014,.007,mirror=True)
        recoil('U',-.025,-.065,-.129,-.156,-.102,-.042,-.033,-.012)
        recoil('roll',1,3,4,3,1,-2,-1,0,mirror=True)
        recoil('neck',3,9,13,10,-3,-7,1,0)
        recoil('nod',4,11,14,6,-7,-4,3,0)
        recoil('tilt',3,11,13,7,-2,-5,1,0,mirror=True)
        recoil('look',5,13,16,4,-6,-3,1,0,mirror=True)
        recoil('tail',-2,-7,-14,-18,2,15,-5,1,mirror=True,lag=.057)
        recoil('earL',4,13,21,14,11,2,-4,0,lag=.032)
        recoil('earR',6,14,17,15,7,3,-1,1,lag=.02)
        recoil('jaw',1,6,11,6,4,1,0,0)
        if strong:stride('bl' if biped else 'fl',.06,.175,.309,.546,.88,-.18*weight,.105*weight,9)
        if bird:
            recoil('flapL',3,16,29,34,21,8,4,0)
            recoil('flapR',4,12,32,19,13,6,2,0)
        elif sentry:
            recoil('reachL',-6,-18,-23,-10,7,11,4,0)
            recoil('reachR',5,14,17,9,12,3,0,0)
        elif tusk:
            recoil('trunk',3,5,17,26,31,19,4,1)
            recoil('sway',0,5,9,13,8,-7,-3,1,mirror=True)
        elif shell:recoil('retract',.2,.79,.94,.91,.59,.18,.03,0)
        eyes(.107 if strong else .077,.202 if strong else .131)
    # Knockout starts with an abrupt buckling step. Defeat lowers the chest
    # first and waits for a second spent breath before the hips descend.
    for sudden in (False,True):
        begin('Knockout' if sudden else 'die',3,'Knockout' if sudden else 'Defeat')
        s=1 if sudden else -1
        grid=(.11,.248,.469,.716,.94,1.17,1.54,2.2,2.85) if sudden else (.19,.407,.71,1.14,1.46,1.66,2.03,2.41,2.92)
        depth=dict(lion=.39,jackal=.38,cheetah=.4,giraffe=.35,flamingo=.31,elephant=.31,meerkat=.24,tortoise=.145,rhino=.245)[animal]*reach
        pose(hold=True,U=[-depth*x for x in (.14,.25,.42,.77,1.,.94,1.,.976,.99)],
          F=[-.035,-.104,-.13,-.093,-.025,-.04,-.023,-.017,-.017],
          L=[s*x for x in (.021,.069,.097,.109,.101,.078,.079,.077,.077)],
          roll=[s*x for x in (1,2,3,3.2,3.7,3,3,3,3)],
          pitch=[1,2,0,-1.7,-1.4,-1,-1,-1,-1],neck=[3,2,-3,-6,-8,-6,-8,-8,-8],
          nod=[4,1,-2,-5,-7,-5,-7,-6,-7],look=[s*x for x in (2,5,7,11,15,14,14,14,14)],
          jaw=[2,8,4,3,2,1,2,1,1],blink=[0,.48,.16,.73,1,1,1,1,1],
          breath=[.1,.46,.71,.31,.11,.17,.36,.24,.1],tail=[s*x for x in (2,11,14,6,-7,-4,-8,-9,-9)],
          earL=[1,8,14,17,21,19,18,18,18],earR=[2,10,13,18,19,17,17,17,17])
        for n,leg in enumerate(('bl','br') if biped else ('fl','fr','bl','br')):
            sign=1 if leg.endswith('l') else -1
            spread=.69 if biped else (1 if leg[0]=='f' else -.68)
            step=grid[1]+.116*n
            dist=(.43 if sign*s>0 else .32)*spread*weight
            for suffix,values in [('F',[0,.4*dist,dist,dist]),('U',[0,.09*weight,0,0]),
                                  ('L',[0,.038*sign,.073*sign,.073*sign]),('r',[0,-4,4,9 if spread>0 else -4])]:
                line(leg+suffix,zip((step,step+.175,step+.36,step+.58),values),True)
        if shell:keypose('retract',[.1,.18,.56,.82,.97,.99,.96,.97,.97],hold=True)
        if tusk:keypose('trunk',[4,9,16,28,32,36,34,34,34],hold=True)
        if bird or sentry:
            for end,j in (('L',1),('R',-1)):
                keypose(('flap' if bird else 'reach')+end,[2,14,26,16,10,6,5,5,5],lag=.044*j,hold=True)
    begin('win',2.65,'Victory')
    grid=(.237,.479,.694,.96,1.19,1.44,1.77,2.06,2.41)
    s=side
    pose(U=[-.041,-.098,-.037,-.016,-.049,-.062,-.024,-.033,-.019],
         F=[.028,-.051,-.073,-.046,.043,.065,.022,-.027,.012],
         neck=[-3,-6,6,15,12,6,10,5,1],nod=[1,2,8,13,6,2,7,1,-2],
         jaw=[1,4,12,17,8,4,9,4,0],breath=[.21,.71,.99,.51,.13,.46,.72,.31,.13])
    sweep('look',-3,-7,-4,3,10,7,-6,-8,1)
    sweep('tail',-5,-12,-3,8,16,3,-9,9,-1,lag=.073)
    if bird:
        beat('flapL',5,12,34,52,31,16,36,17,4)
        beat('flapR',6,14,26,49,34,19,28,14,3,lag=.051)
    elif sentry:
        beat('reachL',4,-3,18,47,32,23,37,14,2)
        beat('reachR',1,4,22,35,28,17,44,9,3)
    elif tusk:beat('trunk',9,17,29,55,48,43,51,22,8)
    elif shell:
        beat('retract',.2,.44,.16,.02,.01,.09,.04,.01,0)
        beat('nod',1,2,6,9,4,-2,6,2,1)
    elif high:sweep('bend',-1,-7,-5,3,9,7,-4,-6,1)
    elif horn:stride(lead,.19,.54,.85,1.44,2.12,.19,.183,12)
    else:beat('crest',1,7,3,-8,7,4,-5,5,0,lag=.054)
    eyes(1.31)
    return clips
