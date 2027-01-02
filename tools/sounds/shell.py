"""The same little shell, progressively less of it joined together."""
from bench import *
from touch import drop, pad


def plate(t, fundamental, decay, attack, point, aspect, damage):
    # Simply-supported patch, frequency proportional to squared wave number.
    # Break circular symmetry with the long axis and split the cracked modes.
    x = np.zeros_like(t)
    for m, n in ((1,1),(1,2),(2,1),(2,2),(1,3),(3,1),(3,2),(2,3)):
        rho = (m*m + (n/aspect)**2) / (1+aspect**-2)
        f = fundamental * rho
        if f > 6900:
            continue
        a = np.sin(np.pi*m*point)*np.sin(np.pi*n*.37)/rho**.87
        tau = decay / rho**.55
        x += a * mode(t, f, attack, tau, .035)
        x += damage*.43*a * mode(t, f*(1+.041*damage), attack, tau*.61, -.028)
    return x


def shard(r, f, hard):
    t = time(.083)
    x = plate(t, f, r.uniform(.006,.012), .0011, r.uniform(.22,.48), 1.28, .95)
    x += .22*grains(r,t,134,f,.00039)*env(t,.0011,.005)
    return fade(x*hard,.0007,.012)


def tap(n):
    r = np.random.default_rng(4500+n)
    t = time(.48 if n != 7 else .56)
    d = n/12
    # The whole cavity lowers as stiffness is lost, then the opening
    # grows, eliminating the body ring and exposing loose patches.
    body = 564*(1-.24*d) * r.uniform(.968,1.032)
    x = .66*pad(r,t,body*.61,.027)
    x += plate(t,body,.053-.029*d,.007,r.uniform(.23,.41),1.22,d)
    x += .21*grains(r,t,356,881,.0015)*env(t,.008,.02)
    # The first hairline is almost under the knock; the first piece falls at 3.
    for j in range(1+int(6*d*d)):
        at = .028 if j == 0 else .028+r.uniform(.007,.043+.057*d)
        add(x,at,shard(r,r.uniform(1180,2560),(.12+.67*d)*r.uniform(.6,1)))
    if n >= 3:
        for _ in range(1+int(n>=7)):
            at = r.uniform(.096,.22)
            f = r.uniform(1030,1920)
            for j in range(3):
                add(x,at,shard(r,f,.27*(.55**j)*(.37+d)))
                at += r.uniform(.04,.07)*(.6**j)
    if n in (7,8):
        # The lid lifts, scrapes its lip, then is flung away at eight.
        add(x,.068,.62*plate(time(.28),754 if n==7 else 820,.037,.008,.35,1.56,.92))
        add(x,.089,.17*grains(r,t,504,723,.0016)*env(t,.022,.056))
    if n >= 10:
        for j in range((n-9)*3):
            add(x,.089+j*.013,shard(r,r.uniform(840,1480),r.uniform(.24,.51)))
    return level(fade(band(x,155,4690),.013,.064), -34.6 + 4.6*d)


def eye():
    # Wet unseal, then a tiny suck of air through the hole. No notification ping.
    r = np.random.default_rng(991)
    t = time(.264)
    x = .51*drop(t,6.5,.022,.36)
    x += .28*grains(r,t,612,682,.0022)*env(t,.043,.052)
    phi = TAU*np.cumsum(502+287*step(t/.091)-132*step((t-.088)/.115))/S
    x += (.47*np.sin(phi)+.14*np.sin(2.02*phi))*env(t,.079,.07)
    return level(fade(band(x,182,2350),.012,.058),-34)


def burst():
    r = np.random.default_rng(581)
    t = time(1.04)
    x = 1.25*pad(r,t,183,.062)
    x += .55*plate(t,403,.046,.005,.33,1.26,1)
    x += .39*grains(r,t,2240,507,.0024)*env(t,.028,.088)
    for j, at in enumerate([.006,.045,.105,.190,.310]):
        for k in range(5):
            f = r.uniform(720,2310)
            when = at + (0 if k==0 else r.uniform(.003,.038))
            a = r.uniform(.42,.86)*(.81**j)
            add(x,when,shard(r,f,a))
            # The same fleck tumbles to earth. Later hits are closer together.
            when += r.uniform(.16,.31)
            for bounce in range(3):
                add(x,when,shard(r,f,a*.44*.52**bounce))
                when += r.uniform(.067,.108)*(.57**bounce)
    # Blunt the foremost pressure pulse; keep the late tumbling flecks clear.
    return level(fade(band(np.tanh(x*1.48),118,4590),.012,.092),-28)


def family():
    for n in range(1,13):
        yield f'egg-{n:02d}', tap(n)
    yield 'eye', eye()
    yield 'burst', burst()
    for j in range(3):
        r = np.random.default_rng(9200+j)
        t = time(.215)
        x = .7*pad(r,t,253+12*j,.043) + plate(t,422+11*j,.034,.011,.36,1.12,.2)
        yield f'knock-{j+1}', level(fade(band(x,132,1100),.012,.036),-34.5)
        t = time(.374)
        x = grains(r,t,832,381,.0038)*env(t,.055,.073)
        x += .37*grains(r,t,270,815,.0018)*env(t,.109,.091)
        yield f'stir-{j+1}', level(fade(band(x,140,1260),.033,.064),-39)
