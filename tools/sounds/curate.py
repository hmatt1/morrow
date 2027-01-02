"""Apply physical gates, then choose and document the short list by CLAP margin."""
import sys
import csv
import hashlib
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from bench import *
import soundfile as sf
from judge import family,HERE
from compare import row,header
from chosen import plain

LABELS = {'food':'feed','rest':'call','rib':'rib','pet':'pip-pet','no':'pip-no','sleep':'pip-sleep'}


def take(path):
    return sf.read(HERE/'takes'/(path+'.wav'))[0]


def grade(rec):
    # The ear is vulnerable to steep/tall transients and excess brittle energy.
    # CLAP breaks ties only inside the safety envelope.
    pk,rise,hz,high = (float(rec[k]) for k in ('peak','rise','centroid','bright'))
    if pk>=-6.3 or rise<3 or high>-3.5 or hz>2650:
        return -99
    return (float(rec['margin']) - .002*max(0,5-rise) - .002*max(0,pk+11)
            - .0015*max(0,high+9) - .000009*max(0,hz-1260))


def names(key):
    n = 3 if family(key) in ('grass','water','snow','stone','rib','roll','chew','catch','bounce','fall','bite') else 2
    if family(key) in ('egg','eye','burst'):
        n = 1
    label = LABELS.get(key,key)
    if label.endswith('hello'):
        label = label.replace('hello','pip-hello')
    return [label if n==1 else f'{label}-{i+1}' for i in range(n)]


def choose():
    with (ROOT/'tools'/'scores.csv').open(encoding='utf8') as f:
        rows = list(csv.DictReader(f))
    ranked = {}
    for rec in rows:
        key = rec['file'].rsplit('_',1)[0]
        ranked.setdefault(key,[]).append(rec)
    result = {}
    log = ['# Blind screen · LAION CLAP','',
           'Numbers are cosine similarities, **not** probabilities or human ratings. Pos is the mean of three intended captions, avoid is the largest similarity to five confusers, Δ = pos − avoid. A negative result is a warning, not a listening verdict. The same captions and identical windowing were used within each family. `tools/scores.csv` includes every take, prompt, hash and measurement.','',
           'All candidates were rendered before ranking. Reject rise <3 ms, peak ≥−6.3 dBTP, centroid >2,650 Hz or >−3.5 dB of energy above 2 kHz; subtract small penalties for attacks under 5 ms, tall peaks and brightness, then keep the highest adjusted margins in each direction. See `grade`. Old rows are references, not ranked. Each row below averages the kept takes (all takes for references); last column shows the worst raw Δ from the entire pool.','',
           '| Cue | Kept / pool | Pos | Avoid | Δ | Top confuser of first | Worst Δ |',
           '|---|---:|---:|---:|---:|---|---:|']
    summary = {}
    for key in sorted(ranked):
        all_ = ranked[key]
        before = key.startswith(('first-','old-'))
        if before:
            keep = all_
        else:
            keep = sorted((r for r in all_ if grade(r)>-90),key=grade,reverse=True)[:len(names(key))]
            if len(keep)!=len(names(key)):
                raise ValueError((key,'Not enough eligible takes',[(r['file'],r['rise'],r['bright']) for r in all_]))
            for name,rec in zip(names(key),keep):
                result[name] = rec['file']
        title = LABELS.get(key,key)
        avg = lambda col: np.mean([float(r[col]) for r in keep])
        delta = avg('margin')
        worst = min(float(r['margin']) for r in all_)
        info = f"| {title} | {len(keep)}/{len(all_)} | {avg('intended'):.3f} | {avg('avoid'):.3f} | {delta:+.3f} | {keep[0]['best_negative']} | {worst:+.3f} |"
        log.append(info)
        group = key.split('-egg-')[0]+' egg' if '-egg-' in key else title
        summary.setdefault(group,[]).append(delta)
    for key,values in summary.items():
        print('%-18s %+.4f'%(key,np.mean(values)))
    assert len(result)>=90
    (ROOT/'LISTENER.md').write_text('\n'.join(log)+'\n',encoding='utf8')
    with (ROOT/'tools'/'cast.csv').open('w',newline='',encoding='utf8') as f:
        w = csv.writer(f)
        w.writerow(['stem','take'])
        w.writerows(result.items())
    return result


def publish(result):
    metrics = ['# Measurements · second round','',
               '48 kHz, mono PCM16. ITU-R BS.1770 K-weighted integrated LUFS with the standard absolute/relative gates and short files padded to one 400 ms block. Fourfold Kaiser interpolated true peak estimate. Rise = 10–90% of the initial 30 ms maximum of a trailing 1 ms RMS trace. Spectral energy centroid and fraction above 2 kHz (Welch, dB relative to all bands). Each CAF decoded identically to its WAV.','',header]
    with (ROOT/'tools'/'scores.csv').open(encoding='utf8') as f:
        checks = {r['file']:r['sha256'] for r in csv.DictReader(f)}
    for name,id_ in result.items():
        path = HERE/'takes'/(id_+'.wav')
        assert hashlib.sha256(path.read_bytes()).hexdigest()==checks[id_],id_
        x = take(id_)
        pcm = np.rint(x*32768).astype('int16')
        for folder,ext in [('masters','.wav'),('app','.caf')]:
            stem = name if folder=='masters' else plain(name)
            if not stem:
                continue
            file = ROOT/folder/(stem+ext)
            sf.write(file,pcm,S,subtype='PCM_16',endian='LITTLE')
            y,rate = sf.read(file)
            assert rate==S and np.array_equal(y,pcm/32768.)
        assert attack(y)>=3 and true_peak(y)<-6,name
        metrics.append(row(name,y,True))
    (ROOT/'MEASURES.md').write_text('\n'.join(metrics)+'\n',encoding='utf8')
    print(len(result),'pairs')


if __name__=='__main__':
    publish(choose())
