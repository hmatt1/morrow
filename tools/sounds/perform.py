"""Performance scores for heart.dsp. Python supplies event times and curves.
Every vibrating surface, pressure texture, vocal source and reflection is Faust."""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from bench import *
import dawdreamer as daw
import soundfile as sf

DIR = ROOT/'raw'/'takes'
SCALE = np.array([261.626,294.,327.03,392.44,436.05,523.252,588.,654.06,784.88,872.1,1046.504])


class Stage:
    def __init__(self):
        self.e = daw.RenderEngine(S,128)
        self.d = self.e.make_faust_processor('heart')
        self.d.auto_import = ''
        self.d.set_dsp_string((ROOT/'tools'/'heart.dsp').read_text())
        assert self.d.compile()
        self.src = self.e.make_playback_processor('curves',np.ones((17,512),dtype=np.float32))
        self.e.load_graph([(self.src,[]),(self.d,['curves'])])

    def render(self, data):
        self.src.set_data(np.ascontiguousarray(data,dtype=np.float32))
        self.e.render(data.shape[1]/S+.003)
        return self.e.get_audio()[0,:data.shape[1]].astype(float)


class Take:
    def __init__(self, duration, seed, cutoff=4100):
        self.r = np.random.default_rng(seed)
        self.u = self.r.uniform
        self.t = time(duration)
        self.b = np.empty((17,len(self.t)))
        self.b[:] = np.array([0,277,.018,1.7,2.65,.6,0,960,.31,0,0,440,.4,1,.38,0,cutoff*self.u(.9,1.08)])[:,None]

    def line(self, index, *points):
        self.b[index] = np.interp(self.t,*zip(*points))

    def puff(self,at,attack,decay,strength,hz,rough=.4):
        u = self.t-at
        p = step(u/attack)*np.exp(-np.maximum(u,0)/decay)
        self.b[6] += strength*p
        m = (u>=0)&(u<decay*4)
        self.b[7,m] = hz
        self.b[8,m] = rough

    def strike(self,at,hz,decay,weight,timbre=(1.58,2.71,.7),width=.00085):
        # Half raised-cosine mallet travel, integrated force fixed. The modal
        # bank remains free after release; exciter has no audible pitch.
        k = frames(at)
        n = min(len(self.t)-k,max(5,frames(width)))
        if n < 4:
            return
        self.b[1:6,k:] = np.array([hz,decay,*timbre])[:,None]
        self.b[0,k:k+n] += weight*4*np.hanning(n)/n

    def clump(self,at,span,count,hz,force,width=.00055):
        # Pressure packets in a stick/slip avalanche; sparse strong contacts
        # punctuate many softer ones. They all hit the same resonating body.
        for k in range(count):
            u = self.u(0,1)
            when = at+span*u
            j = frames(when)
            n = min(len(self.t)-j,max(5,frames(width*self.u(.36,1.67))))
            if n < 4:
                continue
            travel = np.hanning(n)*self.u(-1,1)**3*force*(1-.69*u)
            self.b[0,j:j+n] += travel*3/n
            end = min(len(self.t),j+n*6)
            self.b[6,j:end] += abs(travel.max()-travel.min())*np.hanning(end-j)*.32
            self.b[7,j:end] = hz*self.u(.72,1.31)

    def syllable(self,at,duration,shape,gain,channel=10,attack=.16,release=.4):
        v = (self.t-at)/duration
        self.b[channel] += gain*step(v/attack)*step((1-v)/release)
        k = (v>=0)&(v<=1)
        self.b[11,k] = np.interp(v[k],np.linspace(0,1,len(shape)),shape)

    def print(self,stage):
        # Randomise free-running excitation phase too, not just its envelope.
        pre = int(self.r.integers(90,2370))
        data = np.pad(self.b,((0,0),(pre,0)),mode='edge')
        data[[0,6,9,10],:pre] = 0
        return stage.render(data)[pre:]


def shell(key,j,seed,stage):
    style = 'ABC'.index(key[0])
    what = key[2:]
    tap = what.startswith('egg')
    num = int(what[-2:]) if tap else 0
    u = np.random.default_rng(seed).uniform
    length = .33 if tap else dict(flake=.34,eye=.34,burst=.91,knock=.24)[what]
    a = Take(length,seed,(3050,3630,4750)[style])
    b = Take(length,seed+1,(3210,3970,5020)[style])
    g = Take(length,seed+2,3900)
    d = num/12
    # Three constructions: turned wood, porcelain over skin, translucent
    # mineral plates. All retain the same C pentatonic cavity relationships.
    tint = [(1.54,2.73,.91),(1.91,2.48,.64),(2.67,4.08,.89)][style]
    root = SCALE[[3,5,7][style]] * u(.985,1.015)
    if tap:
        a.strike(.004,root*(1-.042*d),(.036,.054,.094)[style]*(1-.41*d),1.8,tint)
        a.puff(0,.009,.017,.41,760+320*style)
        a.clump(.004,.021,23,940,.102)
        # Pitch changes at structural failures, not a tune per tap.
        g.strike(.006,SCALE[(0,2,3)[style]],.041,.88 if style==1 else .5,(1.35,2.04,.42))
        g.puff(.003,.015,.024,.28,430)
        for i in range(1+int(6*d*d)):
            t = .028 if not i else .037+(.009*i+u(.002,.011))
            b.strike(t,root*u(1.84,3.1),u(.004,.013),(.11+.58*d)*u(.55,1),tint,.00032)
            b.puff(t,.002,.004,.15+.33*d,u(1320,2750))
        if num in (7,8):
            a.strike(.103,root*1.5,.034,.79,tint)
            b.clump(.086,.062,36,1200,.16)
        if num>=10:
            b.clump(.105,.032*(num-9),14*(num-9),1730,.156)
        target = -34.4+4.1*d
    elif what=='flake':
        for t,gain in [(.006,.88),(.095,.53),(.151,.34),(.187,.18),(.211,.08)]:
            a.strike(t,root*u(1.77,2.25),.012,gain,tint,.00042)
            a.puff(t,.005,.008,gain*.48,1850)
            b.strike(t+.003,root*.84,.013,gain*.38,tint)
            b.clump(t,.022,8,1960,gain*.14)
        target = -37.8
    elif what=='knock':
        a.strike(.004,root*.69,.046,1.42,(1.39,2.02,.52),.00146)
        b.puff(0,.011,.026,.46,570)
        b.clump(.009,.043,24,655,.1)
        target = -34.1
    elif what=='eye':
        a.puff(0,.022,.053,.265,645)
        a.strike(.008,330,.022,.6)
        b.syllable(.007,.051,[431,532,642],.19,9)
        g.syllable(.048,.166,[425,471,658,676,608],.26)
        g.line(12,(0,.18),(.14,.83),(.22,.36))
        g.b[14] = .86
        target = -33.8
    else:
        a.strike(.004,SCALE[0]*.74,.069,3.,(1.52,2.37,.84),.00125)
        a.puff(.002,.017,.058,.89,560)
        a.clump(.053,.11,63,740,.23)
        for i,t in enumerate([.007,.045,.105,.190,.310,.414,.492,.536]):
            force = .91**i
            b.strike(t,root*u(1.05,2.56),u(.016,.034),1.21*force,tint,.00042)
            b.clump(t,.039,18,1850,.38*force)
            b.puff(t,.004,.021,.56*force,u(1230,2100))
            g.strike(t+u(.011,.037),root*u(.72,1.66),.026,.64*force,tint)
            g.clump(t+.03,.1,35,1210,.2*force)
        target = -27.7
    if j>=4:
        # A second construction pass: put the body in front of the friction;
        # split up the fissure into dry edge impacts with nonuniform spacing.
        a.b[6] *= .39
        b.b[6] *= .37
        g.b[6] *= .31
        if tap:
            a.b[2] *= (.69,.62,.81)[style]
            a.b[5] *= 1.41
            a.b[1] *= 1+.12*np.exp(-a.t/.008)
            g.b[1] *= u(.971,1.043)
            g.b[2] *= .72
            b.b[0] *= 1.42
            for k in range(1+int(d*4)):
                at = .048+u(.008,.062)*(k+1)*.67
                b.strike(at,u(970,2220),u(.004,.014),(.12+.46*d)*u(.6,1.4),tint,.00029)
                b.puff(at,.0018,.004,.28*d,1720)
        elif what=='eye':
            g.b[14] *= .13
            g.b[11] *= (1.,1.18,1.41)[style]*u(.97,1.06)
            b.b[9] *= .45
        elif what=='burst':
            a.b[2] *= .72
            g.b[5] *= 1.5
            for k in range(15):
                at = u(.063,.668)
                h = u(818,2190)
                vol = u(.5,1.44)*np.exp(-at/.41)
                g.strike(at,h,u(.008,.032),vol,tint,.00032)
                g.puff(at,.002,.007,.32*vol,h*1.3)
            b.b[0] *= 1.72
        elif what=='knock':
            a.b[2] *= .74
            b.strike(.011,root*1.48,.014,.56)
    if j>=8:
        # Fine porcelain chatter: the edge strikes the ground and skips
        # in two or three rapidly converging hops, rather than one crash.
        b.b[6] *= .24
        g.b[6] *= .19
        if tap:
            a.b[2] *= (.84,.76,.98)[style]
            g.b[1] *= .92
            a.b[6] *= .26
            a.b[5] *= 1.31
            b.b[0] *= .5
            if num>=3:
                for q in range(1+int(3*d)):
                    h = u(1170,2310)
                    at = u(.039,.143)
                    gain = u(.22,.55)*(.36+d)
                    for dt in (.0,.031,.05):
                        b.strike(at+dt,h*u(.96,1.035),.008,gain,(1.72,2.27,.71),.00024)
                        gain *= .45
        elif what=='burst':
            a.b[0] *= .65
            a.b[6] *= .41
            b.b[0] *= 0
            g.b[0] *= 0
            for layer in [b,g]:
                for _ in range(23):
                    at = .014+.52*u(.01,1)**1.65
                    h = u(1050,2570)*(.93+.076*style)
                    gain = u(.36,1.21)*np.exp(-at/.355)
                    for skip in range(3):
                        layer.strike(at,h*u(.97,1.024),u(.004,.012),gain,tint,.00023)
                        layer.puff(at,.0013,.004,gain*.35,h)
                        at += u(.026,.068)*.54**skip
                        gain *= .56
        else:
            a.b[6] *= .17
            g.b[10] *= .31
            b.syllable(.095,.079,[840,1140,1230],.042,9)
    mix = a.print(stage)+b.print(stage)
    if what not in ('knock','flake'):
        mix += g.print(stage)
    return mix,target


def touch(key,j,seed,stage):
    u = np.random.default_rng(seed).uniform
    style = 'ABC'.index(key[0]) if key.endswith('grass') else -1
    kind = 'grass' if style>=0 else key
    seconds = dict(grass=.236,water=.312,snow=.258,stone=.239,rib=.58,catch=.31,bounce=.342,
                   roll=1.07,fall=.412,bite=.355,chew=.526,whistle=.65,food=.21,play=.237,rest=.28)[kind]
    a = Take(seconds,seed,3650)
    b = Take(seconds,seed+1,4360)
    u0 = u(.91,1.09)
    target = -34.8
    if kind=='grass':
        i = style
        # A: pressure deep into turf. B: thumb drawn across two opposing
        # fans. C: a taut stem unwinds and three tiny seeds skip away.
        a.strike(.005,(208,275,321)[i]*u0,.023,(1.35,.53,.71)[i],(1.48,2.06,.43),.00165)
        a.puff(.001,.014,.029,(.72,.45,.33)[i],(429,688,511)[i]*u0)
        b.b[1:4] = np.array([(523,840,1060)[i]*u0,.0031,1.46])[:,None]
        for k,(t,vol) in enumerate([(.001,1),(.032,.66),(.071,.39),(.122,.14)]):
            t *= u(.89,1.23)
            h = (710,1130,916)[i]*u(.82,1.22)
            b.puff(t,.009+u(0,.014),(.017,.025,.017)[i],vol*(.44,.87,.51)[i],h,.28)
            b.clump(t,.052,65,h,vol*(.11,.17,.16)[i])
        if i==2:
            for n in range(3):
                a.strike(.038+n*.029,u(639,1060),.009,.26/(1+n*.5),(1.66,2.95,.33))
        target = -36.8
    elif kind=='water':
        a.puff(0,.013,.034,.46,690*u0)
        a.strike(.004,249*u0,.025,.68)
        for t,h,d,gain in [(0,445,.075,.28),(.074,742,.055,.16),(.141,1110,.037,.07)]:
            b.syllable(t,d,np.array([h,h*1.29,h*1.39,h*1.41])*u0,gain,9,.14,.81)
            b.puff(t,.004,d*.22,.32,1320)
        a.clump(.036,.11,53,1590,.14)
    elif kind=='snow':
        a.strike(.004,197*u0,.03,.65)
        a.puff(0,.013,.036,.43,391)
        for k in range(7):
            start = .003+k*.018*u(.83,1.14)
            b.strike(start,u(710,1370),.0042,.12,(1.27,2.07,.64))
            b.clump(start,.022,37,1390,.24*(1-k*.092))
            b.puff(start,.007,.008,.42*(1-k*.09),u(730,1580))
    elif kind in ('stone','rib'):
        bone = kind=='rib'
        base = SCALE[0] if bone else 545*u0
        a.strike(.004,base,.111 if bone else .028,1.61,(2.69,5.12,.9) if bone else (1.41,2.35,.82))
        b.strike(.003,318*u0,.017,.71)
        b.puff(.001,.007,.016,.49,1120*u0)
        b.clump(.008,.026,25,1080,.21)
        if not bone:
            a.strike(.067,base*1.82,.012,.21)
    elif kind in ('catch','bounce','fall','roll'):
        apple = kind=='fall'
        target = -36 if kind=='roll' else -32.4
        if kind=='roll':
            t = .004
            while t < .91:
                g = 1-.64*t
                a.strike(t,269*u0,.022,.44*g,(1.64,2.53,.58))
                a.puff(t,.011,.026,.47*g,u(439,716))
                b.clump(t,.047,40,901,.18*g)
                t += u(.032,.064)*(1+t)
        else:
            hz = (344 if apple else 238)*u0
            a.strike(.003,hz,.024 if kind=='catch' else .046,1.72,(1.38,2.41,.77))
            a.puff(0,.01,.027,.49,512)
            b.strike(.006,(172 if apple else 155)*u0,.052,1.05)
            b.clump(.009,.092,71,900,.28)
            b.puff(.008,.018,.034,.48,765)
            if kind=='catch':
                a.puff(.074,.024,.047,.36,692)
                b.clump(.064,.111,74,611,.16)
            elif apple:
                a.strike(.147,hz*1.54,.018,.55)
                b.puff(.141,.012,.032,.39,814)
            else:
                b.syllable(.012,.096,[314,250,229,245],.125,9,.11,.8)
    elif kind in ('bite','chew'):
        target = -30.5 if kind=='bite' else -33
        bite = kind=='bite'
        for k,at in enumerate((.004,.034,.069,.098,.147) if bite else (.007,.063,.195,.238,.32)):
            gain = u(.63,1.1) * (.89**k if bite else .86)
            a.strike(at,u(470,950) if bite else u(230,519),.012,gain*.63,(1.56,2.38,.82))
            a.puff(at,.005,.017,gain*.81,u(1100,2420) if bite else u(410,1080))
            a.clump(at,.036,33,1920 if bite else 935,.42*gain,.00032)
            b.strike(at+.002,u(180,312),.025,gain*.63)
            b.syllable(at,.033,[498,654,718],.048*gain,9)
            b.clump(at,.032,14,576,.26*gain)
        b.puff(.123,.031,.062,.28,478)
    elif kind=='whistle':
        target = -29.6
        a.puff(0,.034,.062,.18,1220)
        b.b[14] = .93
        for t,h,d in [(0,SCALE[8],.155),(.208,SCALE[10],.319)]:
            a.puff(t,.046,.064,.16,1410)
            b.syllable(t,d*u(.94,1.04),np.array([.87,.997,1.008,.994,1,.974,.871])*h*u(.992,1.008),.25,9,.21,.38)
    else:
        index = ('food','play','rest').index(kind)
        h = SCALE[(5,7,3)[index]]
        target = -35.1
        a.strike(.003,h,.034,.96,(2.02,2.97,.46))
        b.puff(.002,.01,.019,.32,763*u0)
        b.strike(.005,262*u0,.017,.59)
        a.strike((.047,.061,.085)[index]*u(.93,1.1),SCALE[(7,8,2)[index]],.035,.55,(2.02,3.11,.51))
    if j>=8 and kind in ('water','stone','snow','rib','catch','chew','bite','bounce','fall','grass'):
        a.b[6] *= .43
        b.b[6] *= .56
        if kind=='water':
            b.b[9] *= .76
            a.puff(.003,.01,.03,.23,830)
            a.syllable(.057,.068,[736,1032,1094],.14,9,.1,.83)
            a.syllable(.157,.083,[536,632,753],.08,9,.16,.84)
        elif kind in ('snow','grass'):
            # Grains move in little fans, interrupted by audible gaps when
            # the stem slips. No static floor underneath the movement.
            b.b[7] *= .74
            b.b[8] *= .41
            b.b[0] *= 1.59
            for group in range(5):
                at = u(.014,.03)+group*u(.018,.028)
                h = u(390,940)
                b.strike(at,h,.0038,u(.09,.22),(1.26,1.57,.92))
                b.clump(at,.012,11,h,.19)
            a.b[1] *= 1+.19*np.exp(-a.t/.012)
        elif kind=='stone':
            b.strike(.021,u(813,1160),.023,.64,(1.38,1.78,1.1))
            b.strike(.089,u(674,912),.011,.14)
        elif kind=='rib':
            b.b[0] *= .61
            a.b[1] *= 1+.018*np.exp(-a.t/.021)
        elif kind in ('catch','fall','bounce'):
            a.b[1] *= 1+.32*np.exp(-a.t/.014)
            b.b[1] *= 1+.24*np.exp(-b.t/.018)
            b.clump(.045,.068,31,560,.2)
        else:
            for group in range(20):
                at = u(.007,.169 if kind=='bite' else .38)
                h = u(751,1870) if kind=='bite' else u(310,960)
                a.strike(at,h,.004,u(.11,.44),(1.64,2.54,1.21),.00037)
                a.puff(at,.002,.005,u(.11,.43),h)
            b.b[9] *= 1.7
    if j>=16:
        if kind in ('bite','chew'):
            # Peel fractures before the wet core. Tiny pressure collapses
            # and a few louder separating fibres, not a sustained hiss.
            bite = kind=='bite'
            a.b[0] *= .26
            a.b[6] *= .36
            b.b[6] *= .38
            b.b[9] *= .43
            for i in range(74 if bite else 46):
                centre = u(.014,.153) if bite else u(.015,.132)+(.203 if i%2 else 0)
                h = u(620,2700) if bite else u(364,1510)
                a.strike(centre,h,u(.0016,.0048),u(.18,1.26),(1.49,1.82,.84),.00024)
                a.puff(centre,.0008,.0024,u(.051,.22),h)
            for at in ([.074,.139,.178] if bite else [.066,.119,.265,.32]):
                f = u(332,683)
                b.syllable(at,.039,[f,f*1.19,f*1.51],u(.036,.1),9,.1,.86)
        elif kind=='catch':
            a.b[0] *= .53
            a.b[6] *= .18
            b.b[6] *= .24
            b.strike(.029,217*u0,.024,.7,(1.45,2.49,.68))
            a.strike(.052,378*u0,.016,.47,(1.92,3.2,.5))
            a.puff(.082,.031,.046,.19,540)
        elif kind=='stone':
            b.b[6] *= .26
            a.b[2] *= .52
            b.b[0] *= .63
            a.strike(.032,1170*u0,.013,.58,(1.39,2.6,.64),.00043)
        elif kind=='grass':
            # Two overdamped groups of leaf tips bend and slip. A speed
            # change during this run is audible as a little falling breath.
            b.b[0] *= .44
            b.b[6] *= .42
            b.b[7] *= .87
            for i in range(6):
                at = .003+u(.013,.022)*i
                h = (659,1107,882)[style]*u(.85,1.14)
                b.puff(at,.011,.013,.24*(1-i*.065),h,.19)
                b.clump(at,.024,22,h,.095)
            b.b[7] *= np.interp(a.t,[0,.033,.14,.23],[.68,1.27,.74,.56])
            if style==2:
                a.strike(.118,980*u0,.009,.21,(1.7,2.04,.3))
    return a.print(stage)+b.print(stage),target


def pip(key,j,seed,stage):
    u = np.random.default_rng(seed).uniform
    hello = key.endswith('hello')
    kind = 'hello' if hello else key
    style = 'ABC'.index(key[0]) if hello else 1
    a = Take(dict(hello=.78,pet=1.12,no=.69,sleep=1.59)[kind],seed,3970)
    b = Take(a.t[-1]+1/S,seed+1,3020)
    h = (644,489,387)[style]*u(.954,1.047)
    a.b[13] = (1.22,1.01,.89)[style]*u(.964,1.042)
    a.b[14] = (.34,.72,.52)[style]
    a.b[15] = (.07,.16,.44)[style]
    if hello:
        # Shared upward enquiry, very different articulations.
        calls = [
          [(0,.107,[.78,1.12,1.01,.94],.47),(.156,.145,[.88,1.23,1.36,1.2],.55),(.337,.091,[1.13,1.27,1.03],.29)],
          [(0,.211,[.72,.84,1.04,.98,.77],.54),(.258,.322,[.96,1.06,1.34,1.38,1.27,1.08],.48)],
          [(0,.297,[.91,.76,.79,.87,1.09,1.16],.53),(.318,.218,[1.11,1.41,1.64,1.35],.44),(.586,.082,[.82,.96,.79],.21)]
        ][style]
        target = -25.6
    elif kind=='pet':
        calls = [(0,.44,[.75,.82,.9,.78],.38),(.47,.49,[.79,.81,.74,.65],.31)]
        a.b[15] = .84
        target = -29.4
    elif kind=='no':
        calls = [(0,.145,[1.08,.97,.68],.54),(.207,.282,[.96,.9,.67,.62,.56],.5)]
        a.b[15] = .68
        target = -26.5
    else:
        calls = [(0,.32,[.71,.82,.89,.91],.22),(.445,.91,[.89,1.02,.96,.79,.67,.62,.53],.34)]
        a.b[14] = 1.23
        target = -30.4
    for at,d,contour,amp_ in calls:
        at *= u(.98,1.036)
        d *= u(.93,1.05)
        a.syllable(at,d,np.array(contour)*h,amp_,10,.16 if hello else .22,.36)
        v = (a.t-at)/d
        region = (v>=0)&(v<=1)
        a.b[12,region] = np.interp(v[region],[0,.26,.53,1],[.07,.36,.93 if hello else .53,.08])
        b.puff(at,.021,.048,.21 if kind!='sleep' else .32,921)
        b.puff(at+d*.71,.026,.046,.16 if hello else .24,666)
        b.strike(at+.008,369*u(.91,1.08),.017,.126,(1.28,2.11,.38))
        if kind=='pet':
            for tick in np.arange(at,at+d,.042):
                b.strike(tick,255,.012,.21)
                b.puff(tick,.008,.017,.16,445)
    if j>=8:
        # Back away from the hiss that CLAP confused with radio static.
        # Retain air only at the edges of syllables. Introduce a slight catch
        # between close folds, and a soft gated trill in the purr.
        a.b[14] *= u(.08,.24)
        b.b[6] *= .28
        b.b[0] *= .41
        a.b[15] *= .47
        if hello:
            a.b[11] *= (1.,1.13,1.19)[style]
            a.b[10] *= .76
            if style==2:
                a.b[12] = .27+.48*a.b[12]
        elif kind=='no':
            a.b[11] *= 1.24
            a.b[10] *= 1-.67*step((a.t-.248)/.069)*step((.416-a.t)/.11)
        elif kind=='pet':
            a.b[11] *= 1.17
            phase = np.mod(23*a.t+1.3*a.t**2,1.)
            a.b[10] *= .31+.69*step(phase/.19)*step((1-phase)/.5)
            b.b[0] *= 1.3
        else:
            a.b[11] *= 1.17
    if j>=16:
        if kind=='pet':
            a.b[11] *= .63
            a.b[15] *= 1.47
            a.b[14] *= .57
            a.b[12] *= .59
            b.b[0] *= .62
        if kind=='no':
            a.b[15] *= .25
            a.b[11] *= 1.17
            a.b[12] *= 1.27
            a.b[14] *= .5
    return a.print(stage)+b.print(stage), target


def jobs():
    for style in 'ABC':
        for what in [f'egg-{i:02d}' for i in range(1,13)]+['flake','eye','knock','burst']:
            yield f'{style}-{what}',shell,8 if what in ('flake','knock') else 13
        yield f'{style}-grass',touch,23
        yield f'{style}-hello',pip,16
    for key in 'water snow stone rib catch bounce roll fall bite chew whistle food play rest'.split():
        yield key,touch,24 if key in ('stone','catch','chew','bite') else 15 if key in ('water','snow','rib','bounce','fall') else 8
    for key in ('pet','no','sleep'):
        yield key,pip,16 if key=='sleep' else 24


def make(stage,key,func,j):
    seed = 21137 + sum((i+1)*ord(c)*137 for i,c in enumerate(key)) + 47*j
    x,target = func(key,j,seed,stage)
    assert np.isfinite(x).all() and rms(x)>1e-6,key
    # Shape leading pressure rather than hiding a click under silence.
    for ms in (14,19,24,29):
        y = level(fade(x,.001*ms,.049),target)
        if attack(y)>=3.6:
            break
    peak = abs(y).max()
    if peak>.31:
        y = level(.32*np.tanh(y/.32),target)
    y *= min(1.,.39/abs(y).max())
    return y


if __name__=='__main__':
    stage = Stage()
    DIR.mkdir(exist_ok=True,parents=True)
    for key,func,n in jobs():
        if len(sys.argv)>1 and key not in sys.argv[1:]:
            continue
        for j in range(n):
            y = make(stage,key,func,j)
            sf.write(DIR/f'{key}_{j}.wav',y,S,subtype='PCM_24')
        print(key,round(loud(y),2),round(attack(y),2),round(spectrum(y)[0]))
