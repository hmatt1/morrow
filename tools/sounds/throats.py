"""One throat with five continuous anatomical controls; no sampled voices."""
from land import *

# Size in world units, then unit neck length, opening, maturity, arousal.
# These are audition landmarks, not dependencies on the game's sample names.
BODIES = {
 'pip':(.30,.19,.52,.52,.82),
 'umber':(1.67,.35,.93,.88,.32),
 'winkle':(.53,.05,.21,.64,.18),
 'eddy':(.42,.95,.27,.45,.70),
 'trestle':(.96,.79,.58,.65,.49),
 'casement':(.66,.32,.14,.76,.91),
 'newborn':(.22,.11,.41,.04,.44)
}
# duration, LUFS; syllables (start, length, pitch ratios, strength)
LANG = {
 'hello':(.58,-25.6,[(0,.29,[.78,1.05,.97,.84],.92),(.34,.47,[.91,1.17,1.33,1.12],1)]),
 'pet':(.74,-29.4,[(0,.44,[.65,.75,.82,.72],.75),(.46,.41,[.71,.81,.73,.64],.65)]),
 'no':(.49,-26.5,[(0,.29,[1.06,.91,.72],1),(.36,.46,[.89,.84,.67,.61],.84)]),
 'afraid':(.52,-28,[(0,.21,[.93,1.31,1.18],.77),(.29,.16,[1.19,1.37,1.22],.55),(.51,.32,[1.11,1.28,1.06,.87],.74)]),
 'hurt':(.43,-27.9,[(0,.44,[1.04,1.38,1.21,.85,.68],1),(.51,.21,[.76,.67,.59],.36)]),
 'hungry':(.61,-27,[(0,.45,[.69,.76,.91,1.22],.89),(.56,.25,[.93,1.16,1.28],.67)]),
 'play':(.51,-26.6,[(0,.23,[1.05,1.32,1.18],.93),(.28,.19,[.91,1.11,.98],.74),(.56,.26,[1.07,1.34,1.16,.96],.84)]),
 'sleep':(.94,-30.4,[(0,.23,[.74,.82,.91],.37),(.29,.59,[.81,.94,.85,.67,.57],.64)]),
 'far':(.84,-34,[(0,.32,[.84,1.15,1.23,1.16],.89),(.35,.48,[1.16,1.34,1.26,.98,.79],1)])
}


def voice(body,word,seed,stage):
    s,n,m,y,q = BODIES[body] if isinstance(body,str) else body
    d,g,notes = LANG[word]
    r = np.random.default_rng(seed)
    u=r.uniform
    p = np.clip(578*(s/.30)**(-.72)*(1+.18*(.53-y)+.21*(q-.4)),128,894)
    colour = np.clip(1.48/(.88+.74*n+.31*m+.18*s),.59,1.51)
    pace = np.clip(.86+.21*s+.28*(.71-q)+.11*y,.83,1.39)
    duration = d*pace
    a,b = recipe(seed,duration,2380 if word=='far' else 3990)
    a.b[13] = colour
    a.b[14] = .052+.084*(1-y)+.088*n+(.18 if word=='sleep' else .0)
    a.b[15] = np.clip(.025+.24*m+.24*y+.17*s+(.22 if word in ('no','pet') else 0),0,.92)
    pitch = p*u(.979,1.021)
    # Arc length, nasal ring and how long the folds keep their lock vary
    # independently. Infant lungs cannot support the end of an adult call.
    for i,(start,length,contour,force) in enumerate(notes):
        t = duration*start
        length *= duration*u(.97,1.02)*(.76+.24*min(1,3*y))
        k = pitch*(1+(q-.5)*.16*(1 if i else -1))
        z = (a.t-t)/length
        active = (z>=0)&(z<=1)
        arc = np.array(contour)**(.77+.59*q)
        a.syllable(t,length,k*arc,.49*force,10,.12+.13*(1-q),.29+.17*n)
        zv = z[active]
        envelope = 4*zv*(1-zv)
        a.b[12,active] = .06+(.3+.59*m)*envelope
        # Long neck: a slow scoop as the head comes forward. A wide
        # throat slips into a subharmonic under pressure.
        a.b[11,active] *= 1-.17*n*(1-zv)**2+.071*n*envelope
        a.b[15,active] *= .55+.45*envelope
        if word in ('pet','afraid','play'):
            rate = {'pet':22,'afraid':14,'play':10}[word]
            phase = np.mod((a.t[active]-t)*(rate+3*q+s)+zv*zv*.62,1.)
            depth = {'pet':.62,'afraid':.45,'play':.22}[word]
            a.b[10,active] *= 1-depth+depth*step(phase/.27)*step((1-phase)/.44)
        if word=='afraid':
            a.b[11,active] *= 1+.044*(1-abs(phase*2-1))
        if word=='hungry' and s>.8:
            # Heavy bellies run out of pressure on the upward bend, then gulp.
            sag = step((zv-.35)/.12)*step((.68-zv)/.16)
            a.b[10,active] *= 1-.77*sag
            a.b[11,active] *= 1-.22*sag
            b.puff(t+.52*length,.015,.024,.16,425*colour,.12)
        if y<.25:
            a.b[10,active] *= 1-.59*zv**2
        b.puff(t,.018,.031,.039+.044*(1-y),782*colour,.11)
        b.puff(t+.7*length,.018,.03,.032,552*colour,.16)
        b.strike(t+.005,244*colour,.012,.061)
        # Small aperture holds a ringing edge; large bodies excite a
        # second, low bone cavity. Both are driven by their current call.
        if m<.43:
            b.syllable(t+.008,length*.93,k*arc*(1.98+.07*n),.087*(1-m),9,.33,.44)
            b.strike(t+length*.68,k*(1.54+.38*(1-n)),.028+.031*(1-m),.186)
        if s>.8:
            b.syllable(t,length,2*k*arc,(.019 if word=='hungry' else .058)*s,9,.24,.42)
            b.strike(t+length*.66,k*2.68,.054,.23*s,(1.42,2.09,.51))
    x = a.print(stage)+b.print(stage)
    if word=='far':
        x = band(x,248,2060)
        add(x,.074,band(x,274,1710)*.22)
    return x,g
