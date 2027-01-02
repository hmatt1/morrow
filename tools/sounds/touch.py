"""One finger, thirteen materials. Numbers follow Turf.Kind."""
from bench import *

KINDS = ('grass','moss','snow','sand','stone','ember','water','puff','rock','leaf','light','cloud','bone')
DURATION = (.185,.17,.214,.18,.156,.23,.256,.318,.284,.345,.46,.42,.54)


def pad(r, t, f, decay):
    # Elastic compression of the pad under a yielding surface.
    return (.75*mode(t, f, .009, decay, .29)
            + .38*mode(t, 1.57*f, .012, decay*.61, .15)
            + .31*grains(r, t, 450, f*1.6, .0027)*env(t, .011, decay*.73))


def drop(t, radius, decay, lift=.25):
    # Minnaert, ambient pressure, radius in millimetres. The first partial
    # tightens as the cavity closes; surface ripples are much shorter.
    f = 3260/radius
    phase = TAU*f*((1+lift)*t - lift*.016*(1-np.exp(-t/.016)))
    return (np.sin(phase) + .16*np.sin(2.04*phase)*np.exp(-t/.01))*env(t, .006, decay)


def shower(r, t, count, size):
    x = np.zeros(len(t))
    for _ in range(count):
        at = r.uniform(.024, t[-1]*.71)
        rad = r.uniform(1.3, 4.7)*size
        add(x, at, drop(time(.10), rad, .0027*rad, .4)*r.uniform(.15, .8)*np.exp(-at/.14))
    return x


def rib(j, note=1.):
    """Live, no resampled pitches. Keep the pad and release time fixed."""
    t = time(.54)
    f = 262 * note
    x = np.zeros_like(t)
    for k, (ratio, gain, tau) in enumerate(((1,1,.105),(2.69,.41,.055),(5.12,.13,.029),(8.41,.06,.014))):
        hz = f * ratio
        if hz < 8500:
            a = gain * (1 if k == 0 else 1/(1+(hz/1920)**2))
            x += a * mode(t, hz, .009+.001*j, tau*(1+.04*j), .013*(j+1))
    x += .32*mode(t, 344+14*j, .007, .016, .18)
    x += .17*mode(t, 1010-40*j, .008, .012, .12)
    # Make high ribs *softer*, even at equal meter readings.
    return level(fade(x, .009, .055), -34.8 - 3.6*step((f-880)/2200))


def strike(kind, j):
    if kind == 'bone':
        return rib(j)
    k = KINDS.index(kind)
    r = np.random.default_rng(93900 + k*10 + j)
    t = time(DURATION[k])
    f = r.uniform(.91, 1.09)
    u = r.uniform
    if kind == 'grass':
        # Soft bent stems part in two fans. The small return sound is
        # disproportionately long, as a blade slips off the fingertip.
        x = .67*pad(r, t, 236*f, .025)
        x += .49*grains(r, t, 196, 715*f, .00175, .42)*env(t, .015, .039)
        x += .22*grains(r, t, 362, 1470*f, .00084)*env(t, .021, .043)
        for _ in range(9+j):
            d = u(.031,.097)
            add(x, d, .13*mode(time(.072), u(475,1290), .003, u(.004,.009), -.24))
    elif kind == 'moss':
        x = pad(r, t, 206*f, .030) + .33*grains(r,t,360,462,.0028)*env(t,.015,.029)
        add(x, .034, .11*drop(time(.125), 5.3*f, .014))
    elif kind == 'snow':
        x = .54*pad(r,t,222*f,.033)
        for at, vol, pitch in [(0,.53,760),(.022,.34,1210),(.061,.19,1820)]:
            v = grains(r,t,360,pitch*f,.001,.24,.34)
            # Crystal groups shear, jam, and shear again.
            beat = .6 + .4*np.cos(TAU*t*(49+j*4+270*t))
            add(x, at, vol*v*env(t,.016,.034)*beat)
    elif kind == 'sand':
        x = .52*pad(r,t,216*f,.019)
        x += .42*grains(r,t,984,970*f,.00056,.53)*env(t,.012,.033)
        x += .16*grains(r,t,119,1810*f,.00043)*env(t,.034,.044)
    elif kind in ('stone','rock','ember'):
        low = kind == 'rock'
        hot = kind == 'ember'
        base = (384 if low else 488 if hot else 673)*f
        decay = .052 if low else .024
        x = .8*pad(r,t,251*f,.021)
        for ratio, g in [(1,.68),(1.47,.43),(2.36,.21),(3.73,.092)]:
            x += g*mode(t, base*ratio*u(.982,1.018), .008, decay/ratio**.61,.032)
        x += .27*grains(r,t,115,918*f,.0012)*env(t,.009,.018)
        if hot:
            for _ in range(8):
                add(x,u(.032,.159),.25*mode(time(.055), u(760,2190), .003, .008, .38))
    elif kind == 'water':
        x = .47*pad(r,t,223*f,.028) + .66*drop(t,6.8*f,.031,.50)
        x += .31*grains(r,t,342,697,.0014)*env(t,.02,.038)
        x += .47*shower(r,t,14,1.)
        add(x, u(.062,.112), .38*drop(time(.135), u(3.5,4.7), .019,.38))
    elif kind == 'puff':
        x = .47*pad(r,t,296*f,.023)
        x += .41*grains(r,t,510,770*f,.0018)*env(t,.041,.078)
        for _ in range(26):
            at = u(.018,.246)
            add(x,at,mode(time(.058),u(720,2370),.003,.006,-.25)*.21*np.exp(-at/.16))
    elif kind == 'leaf':
        x = .82*pad(r,t,198*f,.047)
        x += mode(t,325*f,.013,.041,.58)*.52
        x += .34*grains(r,t,660,856,.0014)*env(t,.023,.063)
        x += .55*shower(r,t,19,1.17)
        add(x,u(.104,.156),.31*drop(time(.152),5.3*f,.022))
    elif kind == 'light':
        x = mode(t,696*f,.035,.113,-.07) + .38*mode(t,700*f,.052,.107,-.08)
        x += .19*mode(t,1654*f,.072,.078,.08)
    elif kind == 'cloud':
        x = .26*pad(r,t,214*f,.061)
        x += .48*grains(r,t,1296,423*f,.0037,.44)*env(t,.046,.095)
        x += .22*grains(r,t,361,841*f,.0026)*env(t,.084,.074)
    else:
        raise ValueError(kind)
    return level(fade(band(x, 127, 3080 if kind != 'grass' else 2320), .014, min(.065,t[-1]*.21)),
                 -36.5 if kind == 'grass' else -35.5)
