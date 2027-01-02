"""Render two performances of each mark. The first follows the score;
the understudy is not a free optimisation over the listener."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from land import *
from far import COUNTRY,event
from throats import BODIES,LANG,voice
import soundfile as sf
import zlib

RAW = ROOT/'raw'/'world'
ANIMAL = dict(hello='a small creature greeting someone',pet='a gentle contented purr',no='a short animal protest',
              afraid='a frightened animal whimper',hurt='an animal yelping softly',hungry='an animal begging for food',
              play='a playful animal chirping',sleep='a sleepy animal yawning',far='an animal calling from a distance')
NATURE = dict(bird='birdsong',cry='a distant animal cry',owl='an owl hooting',frog='a frog croaking',buzz='a buzzing bee',
              cricket='a cricket chirping',feet='small feet scurrying',rattle='tiny grains rattling',clack='a little hollow clack',
              drum='a muffled drumming sound',fruit='a soft thud',settle='a brittle cracking sound',pop='bubbles popping',
              drop='a drop of water',gulp='a liquid gurgling',wash='a soft tumbling rush',wing='wings fluttering',
              vent='a short puff of steam',light='a soft ringing tone',ice='ice cracking',creak='a low creaking sound')


def marks():
    for name,values in COUNTRY.items():
        for i,(label,kind,*_) in enumerate(values):
            yield f'{name}-{label}',event,(name,i),NATURE[kind]
    for key in THINGS:
        for i in range(3):
            yield f'{key}-{i+1}',thing,(key,i),'a soft sound of '+key.replace('-',' ')
    for key in MAT:
        for i in range(3):
            yield f'{key}-{i+1}',material,(key,i),'a soft tap on '+key.replace('-',' ')
    for key in STEPS:
        for i in range(3):
            yield f'step-{key}-{i+1}',foot,(key,i),'a soft footstep on '+key
    for body in BODIES:
        for word in LANG:
            if body=='pip' and word in ('hello','pet','no','sleep'):
                continue
            yield f'{body}-{word}',voice,(body,word),ANIMAL[word]


def captions():
    return {stem:[text, 'a recording of '+text] for stem,func,params,text in marks()}


def perform(mark,j,stage):
    name,func,params,text=mark
    seed=zlib.crc32((name+':'+str(j)).encode('ascii'))
    x,target=func(*params,seed,stage)
    assert np.isfinite(x).all() and rms(x)>1e-7,name
    # Soft front, cut the silence after the physical release, not the release.
    for ms in [13,17,21,25,29]:
        y = level(fade(x,ms*.001,min(.053,len(x)/S*.22)),target)
        if attack(y)>=4.7:
            break
    if abs(y).max()>.295:
        y=level(.32*np.tanh(y/.32),target)
    return y*min(1.,.36/abs(y).max())


if __name__=='__main__':
    stage=Stage()
    RAW.mkdir(exist_ok=True,parents=True)
    for i,mark in enumerate(marks()):
        if sys.argv[1:] and mark[0] not in sys.argv[1:]:
            continue
        attacks=[]
        for j in range(2):
            y=perform(mark,j,stage)
            attacks.append(attack(y))
            sf.write(RAW/f'{mark[0]}_{j}.wav',y,S,subtype='PCM_24')
        if max(attacks)<3.5:
            print('Review',mark[0],attacks)
    print(i+1,'cues, two takes each')
