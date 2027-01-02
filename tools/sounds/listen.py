"""Owner audition: short comparison reels and one scene, all locally playable."""
import sys
import json
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from bench import *
from compare import row,header,original_tap
from curate import take
import soundfile as sf

OUT = ROOT/'LISTEN'
index = {}
rows = [header]


def sound(key):
    if key=='old-grass_0':
        # Keep the mono reel's energy equivalent to the original stereo tap.
        return level(take(key),loud(original_tap()))
    if key.startswith(('first-','old-')):
        return take(key)
    return sf.read(ROOT/'masters'/(key+'.wav'))[0]


def export(name,x):
    assert true_peak(x)<-6,(name,true_peak(x))
    path = OUT/(name+'.wav')
    sf.write(path,np.rint(x*32768).astype('int16'),S)
    y,rate = sf.read(path)
    assert rate==S
    rows.append(row(name,y))


def reel(name,groups):
    start = .0
    parts = []
    for id_,sequence in groups:
        mark = start
        for label,pause in sequence:
            x = sound(label)
            parts.append((start+.08,x))
            start += len(x)/S+.08+pause
        index[id_] = [name+'.wav',mark,start-.035]
    x = np.zeros(frames(start+.08))
    for at,y in parts:
        add(x,at,y)
    export(name,x)


def hatch(style):
    x = np.zeros(frames(9.44))
    old = style=='first'
    def play(at,key,g=1):
        add(x,at,g*sound(f'{style}-{key}'+('_0' if old else '')))
    for i,at in enumerate([.19,1.16,1.66,2.12,2.65,3.72,4.25,4.91,5.86,6.41,6.99,7.58]):
        play(at,f'egg-{i+1:02d}')
        if not old and i+1 in (3,6,8,10,11):
            play(at+.139,f'flake-{1+i%2}',.84)
    for i,at in enumerate([.86,3.26,3.47]):
        play(at,'knock' if old else f'knock-{1+i%2}',.84)
    play(5.21,'eye')
    play(8.33,'burst')
    name = '1 egg '+style
    export(name,x)
    index['egg-'+style]=[name+'.wav',0,len(x)/S]


def scene(egg,grass,hello):
    x = np.zeros((20*S,2))
    def play(t,key,at=0,g=1):
        add(x,t,pan(sound(key),at)*g)
    # Compact hatch. The pause after #3 earns one answer from inside.
    for i,t in enumerate([.32,.76,1.23,2.34,2.74,3.15,3.61,4.14,5.05,5.42,5.86,6.38]):
        play(t,f'{egg}-egg-{i+1:02d}',-.09)
        if i in (2,6,7,10):
            play(t+.129,f'{egg}-flake-{1+i%2}',.23,.8)
    play(1.88,egg+'-knock-1',-.09,.83)
    play(4.44,egg+'-eye',-.04)
    play(7.13,egg+'-burst')
    play(8.22,hello+'-pip-hello-1',.09)
    play(9.19,grass+'-grass-2',.26)
    play(9.54,'play-1',.08,.8)
    play(9.96,'bounce-1',-.34)
    play(10.37,'bounce-2',-.14,.68)
    play(10.61,'roll-1',.04,.91)
    play(11.58,'catch-2',.31)
    play(12.03,'pip-no-1',.28)
    play(12.88,'feed-1',0,.87)
    play(13.26,'fall-1',.23)
    play(13.87,'bite-1',.2)
    play(14.33,'chew-2',.14)
    play(15.21,'call-1',0,.7)
    play(15.56,'whistle-1',-.13,.88)
    play(16.48,grass+'-grass-1',.12)
    play(16.83,'pip-pet-1',.03)
    play(18.16,'pip-sleep-1')
    export('8 twenty seconds',x)
    index['scene']=['8 twenty seconds.wav',0,20]


def render(egg,grass,hello):
    for direction in ['first','A','B','C']:
        hatch(direction)
    reel('2 grass',[('grass-old',[('old-grass_0',.09)]*2),
                    ('grass-first',[(f'first-grass_{j}',.25) for j in range(3)])]+
        [(s+'-grass',[(f'{s}-grass-{j}',.20) for j in (1,2,3)]) for s in 'ABC'])
    reel('3 hello',[(s+'-hello',[(s+'-pip-hello-1',.16),(s+'-pip-hello-2',.17)]) for s in 'ABC'])
    reel('4 underfoot',[(key,[(key,.22)]) for name in ('water','snow','stone','rib')
                        for key in ('first-'+name+'_0',name+'-1')])
    reel('5 ball and apple',[(key,[(key,.16)]) for key in
            ('old-bounce_0','bounce-1','catch-1','roll-1','fall-1','bite-1','chew-1')])
    reel('6 call feed play',[(key,[(key,.22)]) for key in
            ('old-whistle_0','whistle-1','call-1','feed-1','play-1')])
    reel('7 how Pip feels',[(key,[(key,.25)]) for key in ('pip-pet-1','pip-no-1','pip-sleep-1')])
    scene(egg,grass,hello)
    page = (ROOT/'tools'/'player.html').read_text(encoding='utf8')
    page = page.replace('/*INDEX*/{}',json.dumps(index,indent=1))
    page = page.replace('CHOICES',f'egg {egg}, grass {grass}, hello {hello}')
    (OUT/'index.html').write_text(page,encoding='utf8')
    file = ROOT/'MEASURES.md'
    content = file.read_text(encoding='utf8').split('## Comparison reels')[0].rstrip()
    file.write_text(content+'\n\n## Comparison reels\n\n'+'\n'.join(rows)+'\n',encoding='utf8')
    print('Reels:',len(rows)-1,'cue buttons:',len(index))
    print(rows[-1].encode('ascii','replace').decode())


if __name__=='__main__':
    render(*sys.argv[1:])
