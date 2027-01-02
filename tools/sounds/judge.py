"""Text/audio retrieval for audition triage. No model generates audio.
This process gets only rendered candidates. The app never imports it."""
import os
import sys
import csv
import hashlib
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from bench import *
import soundfile as sf

HERE = ROOT/'raw'
MODEL = HERE/'clap'
os.environ.update(HF_HOME=str(HERE/'hf'), HF_HUB_OFFLINE='1', HF_HUB_DISABLE_TELEMETRY='1',
                  TOKENIZERS_PARALLELISM='false', OPENBLAS_NUM_THREADS='1', MKL_NUM_THREADS='4')
PROMPTS = {
    'egg': ('a finger knocking on a hollow eggshell','gentle tapping on a ceramic shell','a small egg cracking softly'),
    'flake': ('little pieces of eggshell falling','a small shard bouncing on the ground','small hard fragments tinkling'),
    'eye': ('a tiny wet pop and a squeak','a baby animal taking a little breath','a soft cute surprised chirp'),
    'knock': ('a quiet knock from inside a hollow object','a muffled tapping sound','a small hollow knock'),
    'burst': ('an eggshell breaking open','shell fragments scattering and falling','a thin brittle shell cracking apart'),
    'grass': ('a finger brushing soft grass','soft rustling of leaves and grass','a hand lightly pressing into grass'),
    'water': ('a drop plopping into water','a small water splash','bubbles in shallow water'),
    'snow': ('a foot softly crunching in snow','the sound of snow being compressed','a gentle powdery crunch'),
    'stone': ('a small stone being tapped','two small rocks knocking together','a soft clack on stone'),
    'rib': ('a hollow wooden percussion note','a mellow marimba note ringing out','a hollow bone being tapped'),
    'catch': ('a soft ball caught in hands','a muffled thump','two hands cupping a ball'),
    'bounce': ('a rubber ball bouncing','a soft ball bouncing in grass','a hollow bouncing thump'),
    'roll': ('a ball rolling on the ground','a soft uneven rolling sound','a ball rolling through grass'),
    'fall': ('an apple falling to the ground','a fruit dropping on grass','a small dull thud'),
    'bite': ('a bite of a crunchy apple','someone biting into crisp fruit','a wet crunchy bite'),
    'chew': ('a small animal chewing food','chewing an apple','wet mouth chewing sounds'),
    'whistle': ('a person whistling for their pet','a soft whistle call','a human whistle'),
    'button': ('a soft wooden button press','a mellow plucked note','a short rounded interface sound'),
    'hello': ('a cute baby animal chirping hello','a tiny friendly creature squeaking','a small creature making a playful call'),
    'pet': ('a kitten purring softly','a content animal being stroked','a gentle happy purring sound'),
    'no': ('a small animal protesting','a little creature grumbling','a small animal grunting twice'),
    'sleep': ('a small animal yawning','a sleepy creature breathing out slowly','a soft animal sigh'),
}
BAD = ('white noise','a sharp digital click','radio static','a loud explosion','a harsh electronic alarm')


def family(key):
    s = key.removeprefix('old-').removeprefix('first-')
    if s[:2] in ('A-','B-','C-'):
        s = s[2:]
    if s.startswith('egg'):
        return 'egg'
    if s in ('play','rest','food'):
        return 'button'
    return s


def example(x):
    # Fixed quiet gaps, not a gapless repetition that turns impacts into buzz.
    # Uniform test level keeps the model out of mastering decisions.
    a = np.zeros(S*10,dtype=np.float32)
    gap = max(1.,len(x)/S+.44)
    for t in np.arange(.21,10-len(x)/S,gap):
        add(a,t,x)
    return a*(.27/np.max(abs(a)))


def run(extra=False):
    import torch
    from transformers import ClapModel, ClapProcessor
    assert hashlib.sha256((MODEL/'model.safetensors').read_bytes()).hexdigest() == '3f648de6d030e17494be455d323b8d191233fbae0c7ce0ba745fd21a926a63a6'
    torch.set_num_threads(4)
    torch.set_num_interop_threads(1)
    torch.manual_seed(344)
    np.random.seed(344)
    processor = ClapProcessor.from_pretrained(MODEL,local_files_only=True)
    model = ClapModel.from_pretrained(MODEL,local_files_only=True,use_safetensors=True).eval()
    if extra:
        from cast_world import captions
        prompts = captions()
    else:
        prompts = PROMPTS
    texts = list(dict.fromkeys([q for qs in prompts.values() for q in qs]+list(BAD)))
    with torch.inference_mode():
        tokens = processor.tokenizer(texts, padding=True, return_tensors='pt')
        protos = torch.nn.functional.normalize(model.get_text_features(**tokens),dim=-1)
        files = sorted((HERE/('world' if extra else 'takes')).glob('*.wav'))
        print('CLAP CPU',len(files),'takes',len(texts),'captions',flush=True)
        out = ROOT/'tools'/('screen.csv' if extra else 'scores.csv')
        rows = {}
        if out.exists() and '--fresh' not in sys.argv:
            with out.open(encoding='utf8') as f:
                rows = {row['file']:row for row in csv.DictReader(f)}
        todo = [f for f in files if f.stem not in rows or rows[f.stem]['sha256']!=hashlib.sha256(f.read_bytes()).hexdigest()]
        labels = ['file','sha256','intended','avoid','margin','best_negative','LUFS','peak','rise','centroid','bright']
        if not extra:
            labels.extend(texts)
        for a in range(0,len(todo),8):
            batch = todo[a:a+8]
            sound = [sf.read(p)[0] for p in batch]
            seq = [example(x) for x in sound]
            features = processor.feature_extractor(seq,sampling_rate=S,return_tensors='pt')
            features['is_longer'] = torch.zeros((len(seq),1),dtype=torch.bool)
            emb = torch.nn.functional.normalize(model.get_audio_features(**features),dim=-1)
            cosines = (emb @ protos.T).numpy()
            for p,x,similarity in zip(batch,sound,cosines):
                key = p.stem.rsplit('_',1)[0]
                cat = key if extra else family(key)
                score = dict(zip(texts,similarity))
                pos = np.mean([score[q] for q in prompts[cat]])
                worst = max(BAD,key=score.get)
                hz,high = spectrum(x)
                vals = [p.stem,hashlib.sha256(p.read_bytes()).hexdigest(),pos,score[worst],pos-score[worst],worst,
                        loud(x),true_peak(x),attack(x),hz,high,*similarity]
                rows[p.stem] = dict(zip(labels,[v if isinstance(v,str) else f'{v:.7f}' for v in vals]))
            with out.open('w',newline='',encoding='utf8') as f:
                w = csv.DictWriter(f,fieldnames=labels)
                w.writeheader()
                w.writerows(rows[k] for k in sorted(rows))
            if a%40==0:
                print(a+len(batch),batch[-1].stem,flush=True)
    print('Scored',len(rows))
    if extra:
        return
    # Optional second screen: the complete hatch, once, no repetition.
    # Keep this result independent of the per-take selection.
    eggs = [ROOT/'LISTEN'/f'1 egg {v}.wav' for v in ('first','A','B','C')]
    if all(p.exists() for p in eggs):
        with torch.inference_mode():
            seq = []
            for path in eggs:
                x = sf.read(path)[0]
                seq.append(np.pad(x*.27/np.max(abs(x)),(0,10*S-len(x))).astype('float32'))
            features = processor.feature_extractor(seq,sampling_rate=S,return_tensors='pt')
            features['is_longer'] = torch.zeros((4,1),dtype=torch.bool)
            emb = torch.nn.functional.normalize(model.get_audio_features(**features),dim=-1)
            cosines = (emb @ protos.T).numpy()
            with (ROOT/'tools'/'hatch.csv').open('w',newline='',encoding='utf8') as f:
                w = csv.writer(f)
                w.writerow(['episode','positive','strongest_confuser','avoid','margin',*texts])
                for file,values in zip(eggs,cosines):
                    scores = dict(zip(texts,values))
                    pos = np.mean([scores[q] for q in PROMPTS['egg']+PROMPTS['burst']])
                    avoid = max(BAD,key=scores.get)
                    result = [file.stem,pos,avoid,scores[avoid],pos-scores[avoid]]
                    w.writerow([*result,*values])
                    print(*result)


if __name__=='__main__':
    run('--world' in sys.argv)
