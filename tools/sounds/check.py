"""Acceptance tests. Does not require the model, network or a game build."""
import sys
import csv
import re
import zipfile
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from bench import *
import soundfile as sf
from chosen import plain

rows = list(csv.DictReader((ROOT/'tools'/'cast.csv').open(encoding='utf8')))
first={plain(row['stem']) for row in rows}-{None}
world=list(csv.DictReader((ROOT/'tools'/'world.csv').open(encoding='utf8')))
ids = first | {r['stem'] for r in world}
assert len(first)==67 and len(world)==278 and len(ids)==345
assert not any(k.startswith(('A-','B-','C-','first-','old-')) for k in ids)
for body in 'pip umber winkle eddy trestle casement newborn'.split():
    for word in 'hello pet no afraid hurt hungry play sleep far'.split():
        suffix='-1' if body=='pip' and word in ('hello','pet','no','sleep') else ''
        assert body+'-'+word+suffix in ids
for country in 'field tide marsh canyon snow wood heath rain high bones'.split():
    assert sum(r['role']=='event' and r['stem'].startswith(country+'-') for r in world)==6
for role in ('thing','material','foot'):
    roots={r['stem'].rsplit('-',1)[0] for r in world if r['role']==role}
    assert all(f'{root}-{v}' in ids for root in roots for v in (1,2,3))
for folder,ext in [('masters','.wav'),('app','.caf')]:
    assert {p.name for p in (ROOT/folder).iterdir()}=={key+ext for key in ids}
levels,attacks,peaks = {},{},{}
for key in sorted(ids):
    pcm,rate = sf.read(ROOT/'masters'/(key+'.wav'))
    app,s = sf.read(ROOT/'app'/(key+'.caf'))
    assert rate==s==48000 and pcm.ndim==1 and np.array_equal(pcm,app),key
    attacks[key],peaks[key],levels[key] = attack(pcm),true_peak(pcm),loud(pcm)
    assert attacks[key]>=3 and peaks[key]<-6 and abs(pcm[0])+abs(pcm[-1])==0,key
    assert -42<levels[key]<-22,key
assert max(v for k,v in levels.items() if 'grass' in k)<-36
assert all(f'egg-{n:02d}' in first for n in range(1,13))
page = (ROOT/'LISTEN'/'index.html').read_text(encoding='utf8')
assert '<meta charset="utf-8">' in page[:256] and '—' in page
assert set(re.findall('<option value="([^"]+)"',page))==ids
files=set(re.findall('data-file="([^"]+)"',page))
assert len(files)==6 and files|{'index.html'}=={f.name for f in (ROOT/'LISTEN').iterdir()}
for file in files:
    y,s = sf.read(ROOT/'LISTEN'/file)
    assert s==S and true_peak(y)<-6,file
    assert y.shape==((20 if file=='hatch.flac' else 30)*S,2)
    if file!='hatch.flac':
        assert np.mean(np.all(y==0,axis=1))>.58,file
    print(file,round(loud(y),2),'LUFS',round(true_peak(y),2),'dBTP')
assert 'import(' not in (ROOT/'tools'/'heart.dsp').read_text(encoding='utf8')
print(len(levels),'PCM pairs. Min rise:',round(min(attacks.values()),2),'ms',min(attacks,key=attacks.get),
      'max dBTP:',round(max(peaks.values()),2),max(peaks,key=peaks.get))
print(len(files),'offline scenes,',len(ids),'cues')
total = 0
for folder in ('masters','app','LISTEN','tools'):
    size=sum(f.stat().st_size for f in (ROOT/folder).glob('*') if f.is_file())
    print(folder,size)
    total+=size
total+=sum(f.stat().st_size for f in ROOT.glob('*.md'))
print('Expanded bytes',total)
if '--pack' in sys.argv:
    path=ROOT/'Small Strange Beasts.zip'
    with zipfile.ZipFile(path,'w',compression=zipfile.ZIP_DEFLATED,compresslevel=9) as z:
        for folder in ('masters','app','LISTEN','tools','.'):
            for f in sorted((ROOT/folder).glob('*.md' if folder=='.' else '*')):
                if f.is_file():
                    item=zipfile.ZipInfo(f.relative_to(ROOT).as_posix())
                    z.writestr(item,f.read_bytes(),compress_type=zipfile.ZIP_DEFLATED,compresslevel=9)
    with zipfile.ZipFile(path) as z:
        assert z.testzip() is None and sum(i.file_size for i in z.infolist())==total
    print('Verified delivery ZIP bytes',path.stat().st_size)
    assert path.stat().st_size<25_000_000
