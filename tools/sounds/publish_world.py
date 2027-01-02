"""Keep the authored performance unless a physical gate or a strong warning intervenes."""
import csv
import hashlib
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from cast_world import RAW,marks
from chosen import plain
from compare import header,row
from bench import *
import soundfile as sf


def records(name):
    with (ROOT/'tools'/name).open(encoding='utf8') as f:
        return list(csv.DictReader(f))


def select(pair):
    def safe(r):
        return float(r['rise'])>=3.3 and float(r['peak'])<-7
    a,b=pair
    if not safe(a):
        assert safe(b),a['file']
        return b,'attack or peak'
    if safe(b):
        if float(a['bright'])>-5 and float(b['bright'])<float(a['bright'])-2:
            return b,'softer edge'
        if float(a['margin'])<-.17 and float(b['margin'])>float(a['margin'])+.075:
            return b,'strong listener warning'
    return a,'as scored'


def deliver():
    scores={r['file']:r for r in records('screen.csv')}
    cast=[]
    for stem,func,_,_ in marks():
        r,why=select([scores[stem+'_'+str(i)] for i in range(2)])
        path=RAW/(r['file']+'.wav')
        assert hashlib.sha256(path.read_bytes()).hexdigest()==r['sha256'],stem
        x,s=sf.read(path)
        y=np.rint(x*32768).astype('int16')
        assert s==S and attack(y/32768.)>=3 and true_peak(y/32768.)<-6,stem
        sf.write(ROOT/'masters'/(stem+'.wav'),y,S,subtype='PCM_16')
        sf.write(ROOT/'app'/(stem+'.caf'),y,S,subtype='PCM_16',endian='LITTLE')
        cast.append((stem,func.__name__,r['file'],why,r['margin'],r['best_negative']))
    with (ROOT/'tools'/'world.csv').open('w',encoding='utf8',newline='') as f:
        w=csv.writer(f)
        w.writerow(['stem','role','take','choice','margin','confuser'])
        w.writerows(cast)
    print(len(cast),'new cues;',len(scores),'screened')
    for why in sorted({r[3] for r in cast}):
        print(why,sum(r[3]==why for r in cast))
    for role in sorted({r[1] for r in cast}):
        rows=[r for r in cast if r[1]==role]
        print(role,len(rows),'lowest',min(rows,key=lambda r:float(r[4])))


def finalise():
    # Verify the locked bank against its audition masters before retiring alternate files.
    masters=ROOT/'masters'
    for rec in records('cast.csv'):
        key=rec['stem']
        stem=plain(key)
        if not stem:
            continue
        path=masters/(key+'.wav')
        target=masters/(stem+'.wav')
        if path.exists() and path!=target:
            assert np.array_equal(sf.read(path)[0],sf.read(ROOT/'app'/(stem+'.caf'))[0]),key
            path.replace(target)
    for rec in records('cast.csv'):
        if not plain(rec['stem']):
            (masters/(rec['stem']+'.wav')).unlink(missing_ok=True)
    title=['# Measurements · final bank','',
           'Mono 48 kHz PCM16. BS.1770 K-weighting and gating; short events padded to 400 ms. '
           'True peak estimated by 4× Kaiser interpolation; rise is 10–90% of the first 30 ms maximum '
           'on a trailing 1 ms RMS trace. Last columns: Welch centroid and energy above 2 kHz relative to all bands. '
           'Every WAV must decode identically to its CAF.','',header]
    for file in sorted(masters.glob('*.wav')):
        x,s=sf.read(file)
        title.append(row(file.stem,x,True))
    (ROOT/'MEASURES.md').write_text('\n'.join(title)+'\n',encoding='utf8')


if __name__=='__main__':
    deliver()
    finalise()
