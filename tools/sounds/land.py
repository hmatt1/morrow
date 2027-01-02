"""Short, touchable surfaces. Each performance drives the same Faust instrument."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from perform import Take,Stage,SCALE
from bench import *

# Body Hz, amplitude time constant ms, first two modes, contact brightness,
# friction share, length s. Different materials release stored energy differently.
MAT = {
 'trunk':(244,43,1.61,2.39,691,.22,.23),
 'branch':(481,33,2.24,3.65,979,.24,.21),
 'boulder':(204,49,1.42,2.51,763,.24,.26),
 'pebble':(781,18,1.35,2.29,1290,.26,.16),
 'scree':(614,14,1.47,2.32,1130,.32,.28),
 'leaf':(349,22,1.53,1.91,933,.69,.21),
 'flower':(523,25,1.52,2.02,1210,.35,.23),
 'reed':(392,41,2.91,4.81,822,.29,.27),
 'mushroom':(273,30,1.47,1.95,518,.35,.21),
 'shell':(652,43,1.71,2.64,1102,.23,.28),
 'ice':(588,40,1.52,2.7,1320,.25,.24),
 'icicle':(873,69,2.67,4.85,1108,.13,.35),
 'ember':(439,21,1.41,2.07,1180,.37,.24),
 'steam':(347,16,1.39,1.94,864,.78,.32),
 'bone':(327,47,2.69,5.12,882,.16,.27),
 'bird-flush':(356,15,1.59,2.08,949,.74,.39),
 'cloud':(263,36,1.34,2.1,472,.64,.35),
 'star':(785,69,2.01,3.08,1250,.11,.37),
 'aurora':(523,79,1.505,2.04,743,.16,.43),
 'sun':(436,55,2.03,2.97,755,.14,.31),
 'moon':(327,78,1.49,2.006,626,.11,.41),
 'seed':(430,24,1.58,2.37,890,.58,.25),
 'bush':(321,23,1.65,2.08,963,.72,.25),
 'sand':(223,17,1.59,2.43,1170,.64,.17),
 'moss':(208,22,1.37,2.29,468,.39,.18),
}
STEPS = {
 'grass':(236,827,.25,.144),'moss':(190,493,.16,.152),
 'snow':(226,1080,.33,.173),'sand':(229,987,.31,.152),
 'stone':(353,883,.14,.148),'ember':(302,1100,.25,.16),
 'water':(284,938,.27,.185),'leaf':(247,987,.34,.168),
 'wood':(277,704,.18,.164),'ice':(383,1078,.16,.179),
 'bone':(353,773,.16,.173)
}
THINGS = {
 'blanket-take':(.29,-35),'blanket-draw':(.46,-36),'blanket-lay':(.35,-35),
 'blanket-shake':(.49,-33),'nest-straw':(.36,-35),'nest-close':(.39,-34),
 'box':(.3,-33),'cheese':(.26,-33),'broth':(.39,-33.5),'bandage':(.38,-35),
 'brush':(.32,-35),'stroke-fur':(.28,-37),'stroke-feather':(.32,-37),
 'stroke-plate':(.255,-37),'stroke-skin':(.26,-37),'splash':(.43,-32.8),
 'breath':(.89,-37.6)
}
TUNED={'reed','flower','shell','icicle','bone','star','sun','moon','aurora'}


def recipe(seed,length,cut=3820):
    return Take(length,seed,cut),Take(length,seed+1000003,cut*1.08)


def path(layer,start,duration,hz,volume,contacts=52,soft=.52):
    """Friction follows a moving wrinkle; it never has a DC sustain."""
    u = layer.u
    for k in range(5):
        t = start+duration*(k/6+u(0,.037))
        force = volume*(.37,.79,1,.72,.28)[k]*u(.76,1.12)
        h = hz*(.76,1,1.21,1.08,.83)[k]*u(.91,1.1)
        layer.puff(t,duration*.092,duration*.089,force,h,soft)
        layer.clump(t,.17*duration,int(contacts/5),h,force*.47,.00064)


def bubble(layer,at,hz,weight,d=.037):
    layer.syllable(at,d,[hz,hz*1.29,hz*1.41,hz*1.44],weight,9,.13,.84)
    layer.puff(at,.003,d*.32,weight*.82,hz*1.46,.26)


def material(key,var,seed,stage):
    hz,dec,r2,r3,colour,texture,long = MAT[key]
    a,b = recipe(seed,long,3270 if texture>.5 else 4320)
    u = a.u
    hz *= ((.991,1,1.008) if key in TUNED else (.923,1,1.09))[var]*u(.99,1.01)
    colour *= u(.89,1.13)
    life = dec*.001*u(.86,1.09)
    # The finger's pad stays in the same register across the country.
    b.strike(.004,u(207,275),.017,.64,(1.48,2.19,.36),.00159)
    b.puff(.001,.011,.017,.21,543,.17)
    a.strike(.003,hz,life,1.59-texture,(r2,r3,.87),.00073)
    a.puff(.001,.008,.018,texture,colour,.28)
    a.clump(.006,.017,21,colour,.08)
    if key in ('trunk','branch','boulder','pebble','bone'):
        b.strike(u(.013,.022),hz*(1.018 if key=='bone' else u(.66,.86)),life*.74,.47,(1.56,2.25,.89))
        if key=='branch':
            b.clump(.045,.037,11,colour,.15)
        if key=='boulder':
            a.strike(.048,hz*1.91,.035,.39)
        if key=='pebble':
            b.strike(.05,hz*1.07,.009,.24)
    elif key in ('sand','moss','bush','seed','leaf','flower','steam','cloud','bird-flush'):
        a.b[0] *= .48
        b.b[1,frames(.02):] = colour*.73
        b.b[2,frames(.02):] = .0037
        if key=='bird-flush':
            for t,g in [(.0,1),(.081,.79),(.158,.54),(.24,.23)]:
                path(b,t,.056,colour,g*.57,30,.22)
                a.strike(t+.004,u(214,299),.012,g*.42)
        else:
            path(b,.008,long*.68,colour,texture*.72,85 if key=='sand' else 34,.28)
        if key in ('bush','leaf','seed'):
            for _ in range(4 if key=='leaf' else 10):
                a.strike(u(.031,long*.73),u(613,1548),u(.002,.006),u(.06,.24))
        if key=='flower':
            b.b[6] *= .47
            b.syllable(.027,.118,[hz*.82,hz,hz*1.12],.081,9)
        if key=='cloud':
            a.syllable(.034,.247,[259,283,294,257,218],.038,9,.33,.63)
        if key=='steam':
            a.b[7] *= np.interp(a.t,[0,.038,.26],[.63,1.19,.68])
    elif key=='mushroom':
        a.b[1] *= 1+.5*np.exp(-a.t/.016)
        bubble(b,.035,hz*1.29,.07,.06)
    elif key in ('icicle','ice','shell','reed'):
        b.strike(.009,hz*u(.985,1.016),life*.78,.5,(r2+.05,r3,.61))
        if key=='ice':
            for t in (.036,.058,.072):
                b.strike(t,hz*u(1.62,2.26),.006,.33)
            a.b[1] *= 1+.4*np.exp(-a.t/.026)
        if key=='reed':
            b.syllable(.034,.14,[hz*.87,hz,hz*1.03,hz*.9],.082,9)
        if key=='shell':
            a.clump(.082,.081,17,1610,.18)
    elif key in ('scree','ember'):
        # Separate a couple of bright flecks from a slower tumbling core.
        a.b[6] *= .45
        for i in range(4):
            t = .023+(.025 if key=='ember' else .037)*i+u(0,.013)
            b.strike(t,u(526,1290),.012,.72*.69**i,(1.63,2.21,.73),.00062)
            b.puff(t,.003,.008,.095*.74**i,colour)
            if key=='ember':
                bubble(a,t,hz*u(.87,1.56),.064,.025)
    else:
        # Sky lights are heard through a widening slit, not a notification chime.
        a.b[0] *= .56
        b.b[0] *= .43
        drift = {'star':2.002,'moon':.75,'sun':1.5,'aurora':1.251}[key]
        b.syllable(.016,long*.78,[hz*drift*.981,hz*drift,hz*drift*1.009],.058,9,.26,.6)
        a.b[1] *= 1-.039*np.exp(-a.t/.065)
    return a.print(stage)+b.print(stage),-36.4 if key in ('star','moon','cloud','sun','aurora') else -35.5


def foot(ground,var,seed,stage):
    h,c,s,d = STEPS[ground]
    a,b = recipe(seed,d,3150)
    u = a.u
    f = h*u(.95,1.05)*(.92,1.,1.075)[var]
    toe = u(.023,.046)
    a.strike(.003,f,.021,.98,(1.42,2.19,.46),.00163)
    a.b[1] *= 1+.22*np.exp(-a.t/.012)
    b.strike(toe,f*u(1.25,1.48),.013,.44,(1.66,2.33,.67))
    a.puff(.001,.012,.022,s,c,.19)
    path(b,.003,d*.51,c,s*.73,40,.16)
    if ground in ('stone','bone','wood','ice'):
        b.strike(toe+.008,f*1.83,.016,.49,(2.19,3.41,.81))
    if ground in ('sand','snow','leaf','ember'):
        a.clump(.017,.044,70 if ground=='sand' else 27,c,s*.57)
    if ground=='water':
        bubble(a,.024,u(492,766),.115)
        bubble(b,.059,u(788,1210),.076)
    return a.print(stage)+b.print(stage),-39


def thing(key,var,seed,stage):
    d,target=THINGS[key]
    a,b = recipe(seed,d,3200)
    u = a.u
    v = (.94,1,1.07)[var]*u(.965,1.035)
    a.strike(.004,213*v,.026,.48,(1.53,2.29,.44),.00161)
    b.b[1:4]=np.array([572*v,.0034,1.29])[:,None]
    a.puff(.001,.012,.023,.16,496)
    if key.startswith('blanket-'):
        # Separated fingers, weave dragged, pillow of air squeezed, two folds released.
        folds = {'blanket-take':[(0,.17,680,.38),(.112,.093,920,.24)],
                 'blanket-draw':[(0,.31,619,.36),(.209,.154,798,.25)],
                 'blanket-lay':[(0,.226,397,.32),(.159,.086,628,.23)],
                 'blanket-shake':[(0,.129,1040,.48),(.145,.16,745,.39),(.311,.097,556,.24)]}[key]
        for at,span,h,vol in folds:
            path(b,at,span,h*v,vol,86,.19)
            a.strike(at+span*.46,u(160,233),.022,vol*1.29,(1.53,2.38,.39),.002)
        if key=='blanket-lay':
            a.puff(.123,.046,.043,.44,339,.22)
    elif key.startswith('nest-'):
        close = key=='nest-close'
        path(b,0,.236,1040*v,.37,132)
        for _ in range(24):
            at = u(.016,.22)
            b.strike(at,u(519,1440),.004,u(.04,.21),(1.79,2.12,.62))
        if close:
            a.strike(.14,269*v,.041,1.26,(1.46,2.18,.49),.00128)
            a.puff(.123,.024,.043,.36,493)
    elif key=='box':
        a.strike(.009,244*v,.038,1.35,(1.34,2.37,.83))
        path(b,.029,.138,865,.29,47)
        b.strike(.103,389*v,.023,.76,(1.71,2.53,.71))
    elif key in ('cheese','broth','splash'):
        if key=='cheese':
            a.strike(.004,264*v,.033,1.36,(1.33,1.96,.34),.00185)
            a.b[1] *= 1+.36*np.exp(-a.t/.018)
            b.strike(.071,352*v,.017,.51)
            path(b,.008,.113,504,.21)
        else:
            splash = key=='splash'
            path(b,.001,.24,937 if splash else 712,.48 if splash else .29,100,.32)
            a.strike(.008,(218 if splash else 434)*v,.043,.97)
            for i in range(13 if splash else 6):
                t = u(.004,.22)
                bubble((a,b)[i%2],t,u(351,1460),u(.062,.178),u(.026,.056))
            if not splash:
                b.strike(.185,647*v,.03,.39,(2.29,2.81,.67))
    elif key=='breath':
        a.b[0] *= .12
        a.b[6] *= .32
        b.puff(0,.131,.12,.093,534*v,.07)
        b.puff(.34,.164,.15,.088,421*v,.06)
        a.syllable(.397,.37,[249*v,242*v,217*v,188*v],.068,10,.32,.48)
        a.b[14]=.12
    else:
        h,vol,contacts = {'bandage':(841,.29,97),'brush':(975,.38,79),'stroke-fur':(543,.28,111),
                          'stroke-feather':(901,.29,53),'stroke-plate':(758,.22,24),'stroke-skin':(378,.23,39)}[key]
        a.b[0] *= .41
        path(b,0,d*.76,h*v,vol,contacts,.19)
        if key=='bandage':
            a.strike(.206,283*v,.024,.49)
            a.puff(.197,.015,.032,.26,733)
        if key in ('brush','stroke-plate','stroke-feather'):
            n = {'brush':14,'stroke-plate':4,'stroke-feather':8}[key]
            for i in range(n):
                at = .018+i*d*.57/n
                a.strike(at,h*u(.68,1.2),.012 if n==4 else .004,.24 if n==4 else .084)
        if key=='stroke-skin':
            bubble(a,.069,292*v,.026,.074)
    return a.print(stage)+b.print(stage),target
