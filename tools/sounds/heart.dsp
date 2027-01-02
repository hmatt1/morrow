// 48 kHz. Original graph, Faust primitives only, no library or architecture imports.
// Incoming channels are performance controls, never sample playback.
pi = 3.141592653589793;
turn = 2.0*pi/48000.0;
sat(x) = x/sqrt(1+x*x);
clip(x) = min(1,max(0,x));
lp(h,x) = x*(1-p) : + ~ *(p) with { p = exp(-turn*h); };
hp(h,x) = x-lp(h,x);
phase(h) = h/48000.0 : (+ : wrap) ~ _ with { wrap(u) = u-floor(u); };
wave(h) = sin(2*pi*phase(h));
// Constant peak gain complex pole pair; z^-1 cancellation removes the DC slope.
ring(h,life,x) = (x-x'')*(1-r) : + ~ (_ <: *(a), (mem : *(b)) : +)
with {
    r = exp(-1/(48000*max(.0003,life)));
    a = 2*r*cos(turn*min(h,14500));
    b = 0-r*r;
};
// Four non-coincident short paths. Diffuse return occupies the gap between
// blades and hillside, not the long wash of an indoor reverb.
space(x) = x + .14*(d@233) - .087*(d@409) + .064*(d@761) + .10*(bank@1217)
with {
    d = lp(3100,x);
    bank = d : (+ ~ (@(1318) : *(0.26))) : lp(1710);
};
// Dynamic sliding-surface resonances; roughness comes from clumped
// micro-contacts (pressure) and a short slip that excites each fibre.
skin(p,h,s,rand) = p*(.53*a + .34*b + .21*c + .13*d)
with {
    v = rand + .38*rand' - .23*rand'';
    a = ring(h,.00135,v);
    b = ring(h*1.37,.00074,v);
    c = ring(h*2.16,.00053,v);
    d = hp(h*.59,lp(h*1.6,v))*s;
};
// Bellows: shaped glottal cycle, soft double fold, moving mouth, nasal sac.
throat(pitch,aperture,colour,air,flutter,rand) = .35*g + 1.5*a + .8*b + .35*c + .23*n
with {
    f = pitch*(1+.006*wave(30.3)+.003*lp(86,rand)*15);
    u = phase(f);
    rise = .5-.5*cos(pi*clip(u/.38));
    fall = .5+.5*cos(pi*clip((u-.38)/.29));
    fold = hp(98,rise*fall);
    g = fold*(1-.63*flutter+.51*flutter*wave(f*.5))
        + air*.61*hp(390,lp(3200,rand)) + .11*wave(f*2.009);
    a = ring((585+510*aperture)*colour,.0024,g);
    b = ring((1990-515*aperture)*colour,.0015,g);
    c = ring((2830+380*aperture)*colour,.0012,g);
    n = ring(470*colour,.0036,g);
};
// Strike, pressure, pitch, decay, material modes, friction, open/closed
// oscillator, mouth and breath. 64-bit LCG unnecessary: Faust int wraps.
voice(hit,f,tau,r2,r3,dust,grit,rub,edge,whistle,reed,bend,mouth,size,air,purr,cut) =
    sat(.61*lp(cut,lp(cut,hp(99,space(body+friction+singer+pipe)))))
with {
    rand = float(+(12345) ~ *(1103515245))/2147483648.0;
    strike = hit + .16*hit' + .07*hit'';
    m(k,t) = ring(f*k,tau*t,strike)*tau*920;
    body = m(1,1)+dust*(.54*m(r2,.68)+.34*m(r3,.46)+.15*m(r3*1.66,.31));
    friction = skin(grit,rub,edge,rand);
    singer = reed*throat(bend,mouth,size,air,purr,rand);
    pipe = whistle*(wave(bend)+.095*wave(bend*2.013)+.032*wave(bend*3.01)
                    + air*ring(bend*1.09,.0018,rand));
};
process = voice;
