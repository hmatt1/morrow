"""Reference renders ONLY, never inputs to the instrument. No game build needed."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from bench import *
from compare import original_tap
import soundfile as sf
import shell
import touch


def white(n):
    x = 0x9e3779b97f4a7c15
    m = 2**64-1
    y = []
    for _ in range(n):
        x ^= (x << 13) & m
        x ^= x >> 7
        x ^= (x << 17) & m
        y.append((x >> 11)/2**52 - 1)
    return np.array(y)


def whistle():
    t = time(.50)
    a = np.where(t>=.17,t-.17,t)
    length = np.where(t>=.17,.30,.12)
    u = a/length
    f = np.where(t>=.17,2050+420*np.sin(np.pi*np.minimum(1,u*1.1))+26*np.sin(210*a),1720+200*u)
    phi = np.cumsum(f)*TAU/S
    k = TAU*2600/S
    e = np.maximum(0,np.minimum(1,a/.012)*np.minimum(1,(length-a)/.05))
    return (np.sin(phi)+.12*np.sin(phi*2)+.22*signal.lfilter([k],[1,k-1],white(len(t))))*e*.085


def thud():
    t = time(.24)
    k = TAU*700/S
    x = (.3*(np.sin(TAU*262*t)+.4*np.sin(TAU*262*1.52*t))*np.exp(-t/.05)
         +.45*signal.lfilter([k],[1,k-1],white(len(t)))*np.exp(-t/.02))
    x *= np.minimum(1,t/.001)*np.minimum(1,(.24-t)/.004)
    return x/(1+.6*abs(x))


if __name__=='__main__':
    dest = ROOT/'raw'/'takes'
    dest.mkdir(parents=True,exist_ok=True)
    def old(name,x):
        sf.write(dest/(name+'.wav'),x,S,subtype='PCM_24')
    old('old-grass_0',original_tap().mean(axis=1))
    old('old-whistle_0',whistle())
    old('old-bounce_0',thud())
    for name,x in shell.family():
        if name.startswith('stir'):
            continue
        if name.startswith('knock'):
            if name!='knock-1':
                continue
            name='knock'
        old(f'first-{name}_0',x)
    for name in ('grass','water','stone','snow','bone'):
        for j in range(4):
            old(f"first-{'rib' if name=='bone' else name}_{j}",touch.strike(name,j))
