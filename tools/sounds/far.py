"""Six little inhabitants per place. One sound is one event, never a bed."""
from land import *

# Each triplet: foreground (1), middle distance (2), far (3).
# Type of moving body, centre Hz, duration, number of gestures.
COUNTRY = {
 'field': [
  ('seed-fall','rattle',902,.36,6),('butterfly','wing',583,.48,5),('meadow-call','bird',1480,.67,3),
  ('berry-drop','fruit',276,.41,2),('cricket','cricket',1640,.65,3),('hedge-reply','owl',408,.72,2)],
 'tide': [
  ('crab','feet',926,.45,7),('mussel','clack',702,.34,2),('gull','cry',905,.74,2),
  ('rock-pool','drop',714,.53,4),('shell-drain','gulp',491,.55,4),('breaker','wash',632,.91,3)],
 'marsh':[
  ('reed-dew','drop',564,.38,2),('stilt-bird','bird',917,.64,3),('bog-call','frog',346,.71,2),
  ('lantern','light',785,.63,2),('marsh-frog','frog',469,.67,3),('rushes','cricket',1270,.82,4)],
 'canyon':[
  ('lizard','feet',657,.37,5),('ledge','rattle',741,.62,7),('ridge-call','cry',782,.66,1),
  ('thorn','clack',661,.33,3),('dry-crack','settle',402,.46,3),('red-reply','owl',305,.81,2)],
 'snow':[
  ('fir-shed','wash',803,.56,2),('snow-bird','bird',1230,.48,2),('river-ice','ice',437,.69,2),
  ('frost','clack',1154,.31,2),('lake-bend','ice',283,.77,3),('sky-lights','light',523,.85,2)],
 'wood':[
  ('fern','wing',494,.36,3),('woodpecker','clack',517,.51,6),('canopy','bird',1097,.71,4),
  ('tree-drop','drop',774,.37,2),('old-trunk','creak',228,.79,2),('owl','owl',386,.85,2)],
 'heath':[
  ('cinder','rattle',1295,.32,4),('vent','vent',757,.49,2),('lava-bowl','gulp',298,.71,4),
  ('lava-pop','pop',395,.34,3),('cooling-rock','settle',508,.54,4),('deep-heave','creak',185,.77,2)],
 'rain':[
  ('leaf-tip','drop',564,.43,2),('terrace','drum',343,.56,4),('rain-bird','bird',1290,.74,4),
  ('leaf-cup','gulp',729,.41,3),('pond','frog',389,.64,2),('spill','wash',1031,.73,4)],
 'high':[
  ('bee','buzz',246,.49,2),('pollen','wing',1052,.37,3),('lark','bird',1320,.75,5),
  ('bent-stem','clack',729,.33,2),('hill-cricket','cricket',1450,.52,2),('below-cloud','cry',476,.85,1)],
 'bones':[
  ('sand-slide','rattle',996,.38,12),('desert-lizard','feet',491,.44,8),('rib-answer','light',327,.69,2),
  ('dry-pod','clack',745,.31,3),('rib-cools','settle',333,.58,3),('dry-thunder','drum',177,.86,3)]
}


def event(key,index,seed,stage):
    label,kind,h,d,n = COUNTRY[key][index]
    distance=index%3
    a,b = recipe(seed,d,[4020,3290,2520][distance])
    u = a.u
    h *= u(.988,1.012) if kind=='light' else u(.936,1.071)
    length = (d-.075)/n
    a.b[13] = u(.76,1.18)
    a.b[14] = .118
    a.b[15] = .1
    # Tiny physical onset, also for the long distant gestures.
    b.puff(0,.012,.021,.10 if distance==0 else .036,min(1110,h*1.41),.21)
    for i in range(n):
        t = i*length + (u(-.082,.082)*length if i else 0)
        vol = (.95-i*.39/n)*u(.77,1.09)
        dt = length*u(.68,.92)
        if kind in ('bird','cry','owl','frog','buzz'):
            if kind=='bird':
                k=h*u(.86,1.14)
                contour = [k*.83,k*1.15,k*1.09,k*1.18,k*.91] if i%2 else [k,k*1.28,k*1.31,k*1.19]
                a.syllable(t,dt,contour,vol*.21,9,.23,.45)
                b.puff(t,.016,.025,.053,h,.19)
            elif kind=='cry':
                a.syllable(t,dt,[h*.86,h*1.15,h*1.09,h*.8,h*.65],vol*.34,10,.22,.4)
                a.b[15] = .31
                b.syllable(t,dt,[h*1.78,h*2.32,h*2.19,h*1.6,h*1.3],vol*.035,9)
            elif kind=='owl':
                k = h*(1.22 if i==0 else .84)
                a.syllable(t,dt,[k*.87,k,k*1.02,k*.96,k*.89],vol*.32,9,.33,.46)
                b.syllable(t,dt,[k*.42,k*.49,k*.51,k*.48,k*.43],vol*.13,10,.26,.4)
                b.b[14] = .081
            elif kind=='frog':
                k = h*(1 if i==0 else .83)
                a.syllable(t,dt,[k*.73,k*1.12,k*.94,k*.68],vol*.44,10,.18,.45)
                a.b[15]=.91
                a.b[12]=.72
                for strike in np.arange(t,t+dt*.88,.024):
                    b.strike(strike,k*1.66,.007,.163)
            else:
                a.syllable(t,dt,[h,h*1.12,h*1.08,h*.97],.23,10,.2,.23)
                a.b[15]=.56
                b.syllable(t,dt,[h*2.03,h*2.29,h*2.19,h*1.98],.063,9)
        elif kind=='cricket':
            # A wing case rubs once with four uneven teeth, not a pure alarm.
            path(b,t,dt,h*.62,.22*vol,38,.18)
            for j,offset in enumerate((0,.27,.51,.71)):
                k=h*u(.953,1.039)
                a.syllable(t+offset*dt,dt*.18,[k*.94,k,k*1.028],.048*vol*.85**j,9,.25,.41)
                b.strike(t+offset*dt,k*.53,.009,.12*vol)
        elif kind in ('clack','feet','rattle','drum','fruit','settle'):
            life={'clack':.023,'feet':.011,'rattle':.007,'drum':.042,'fruit':.031,'settle':.024}[kind]
            k = h*u(.61,1.48) if kind in ('rattle','settle') else h*u(.975,1.05)
            if kind=='rattle':
                t = (d-.097)*(1-(1-i/n)**1.76)
            a.strike(t+.003,k,life,vol*1.3,(1.67,2.59,.84))
            a.puff(t,.007,life*.71,vol*.28,1.42*k,.2)
            b.strike(t+.006,k*.57,life*.92,vol*.53,(1.46,2.08,.48))
            b.clump(t,.033,12,k*1.54,.17*vol)
            if kind=='settle':
                b.strike(t+.033,k*2.3,.009,vol*.64)
            if kind=='drum':
                b.puff(t,.024,.055,.41*vol,1.11*k)
        elif kind in ('drop','pop','gulp'):
            k = h*u(.73,1.37)
            bubble(a,t,k,.19*vol,dt*.69)
            b.strike(t+.005,k*.49,.023,.55*vol)
            if kind!='drop':
                bubble(b,t+.027,k*1.41,.094*vol,.039)
                a.clump(t,.056,20,k*2.11,.24*vol)
            if kind=='pop':
                a.puff(t,.007,.021,.42*vol,1140)
        elif kind in ('wing','wash','vent'):
            path(a,t,length*.89,h*u(.77,1.28),.39*vol,73,.21)
            b.strike(t+.006,h*.42,.016,.38*vol)
            if kind=='wash':
                path(b,t,length*1.18,h*.59,.42*vol,121,.27)
                for _ in range(8):
                    a.strike(t+u(.003,dt),u(527,1421),.004,u(.08,.29))
            if kind=='vent':
                bubble(b,t+.037,h*.55,.057,.12)
        elif kind in ('light','ice','creak'):
            if kind=='light':
                k = h*(1 if i==0 else 1.5)
                a.syllable(t,dt,[k*.981,k,k*1.005,k*.988],.104*vol,9,.47,.47)
                b.strike(t+.01,k*.5,.063,.41*vol,(1.49,2.011,.56))
            elif kind=='ice':
                a.strike(t+.005,h,.055,.72*vol,(1.56,2.16,.82))
                b.syllable(t,dt,[2.67*h,1.52*h,1.04*h,h*.82,h*.71],.081*vol,9,.08,.73)
                b.clump(t,.043,22,1371,.19)
            else:
                a.syllable(t,dt,[h*.91,h*1.09,h*1.21,h*.95],vol*.26,10,.32,.38)
                a.b[15]=.88
                for j,when in enumerate(np.arange(t,t+dt*.86,.027)):
                    b.strike(when,h*u(1.1,1.49),.012,.31*vol)
    x = a.print(stage)+b.print(stage)
    if distance==2:
        # Reflection from the remote surface, not a second event.
        add(x,.098,band(x,171,1530)*.16)
    return x,(-36.8,-38.7,-40.2)[distance]
