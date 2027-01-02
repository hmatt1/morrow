"""Five scenes, played on the final files alone. Times are seconds, pans are equal power."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from bench import *
from compare import header,row
import soundfile as sf

OUT=ROOT/'LISTEN'
SCENES={
 'tide':[
    (.73,'tide-crab',-.53),(3.1,'step-sand-1',-.28),(3.59,'step-sand-3',-.2),
    (4.13,'step-sand-2',-.12),(5.2,'shell-1',.26),(6.06,'shell-3',.26,.78),
    (7.42,'winkle-hello',-.09),(10.32,'step-water-1',.09),(11.0,'splash-1',.19,.78),
    (12.45,'winkle-no',.12),(15.6,'box-2',-.31),(16.77,'brush-1',-.15),
    (17.48,'stroke-plate-2',-.09),(18.08,'winkle-pet',-.05),
    (22.2,'tide-gull',.66),(25.04,'sand-2',.22),(26.36,'shell-2',.27),
    (27.74,'winkle-play',.1)],
 'marsh':[
    (.89,'marsh-lantern',.39),(3.78,'reed-1',-.21),(4.52,'water-2',-.26),
    (5.87,'eddy-far',-.56),(8.88,'step-water-3',-.31),(9.28,'step-water-2',-.25),
    (9.82,'step-moss-1',-.19),(10.44,'eddy-hello',-.15),
    (13.5,'flower-3',.23),(14.17,'water-1',.17,.56),(16.28,'eddy-hungry',-.03),
    (18.01,'broth-2',.12),(19.53,'broth-1',.09,.68),(21.78,'marsh-marsh-frog',-.46),
    (24.92,'stroke-feather-3',.01),(25.76,'eddy-pet',.02),(28.39,'star-2',-.3)],
 'wood':[
    (.54,'wood-woodpecker',-.59),(3.53,'trunk-2',.16),(4.35,'branch-3',.27),
    (5.11,'bush-2',.18),(5.71,'bird-flush-1',.31),(7.07,'pip-afraid',-.06),
    (10.34,'step-leaf-3',-.32),(10.85,'step-leaf-2',-.26),(11.42,'step-wood-1',-.13),
    (12.56,'casement-hello',-.1),(14.62,'pip-hello-1',.11),(16.15,'play-2',0),
    (16.72,'bounce-1',.26),(17.22,'bounce-3',.01,.72),(17.56,'roll-1',-.14),
    (18.67,'catch-2',-.24),(19.61,'casement-play',-.12),
    (22.56,'wood-canopy',.56),(25.34,'stroke-fur-2',.09),(26.08,'pip-pet-1',.07)],
 'bones':[
    (.83,'bones-desert-lizard',.42),(3.21,'step-sand-3',-.22),(3.92,'step-sand-2',-.12),
    (4.71,'step-bone-1',-.04),(5.83,'rib-1',-.24),(6.71,'bone-2',-.14),
    (7.04,'rib-2',.01),(8.76,'trestle-hello',.01),(11.73,'scree-3',.23),
    (12.85,'trestle-no',.08),(15.52,'pebble-2',.21),(16.58,'boulder-1',.28),
    (18.19,'flower-1',.18),(19.04,'trestle-play',.08),(22.33,'bones-rib-answer',-.58),
    (25.12,'bone-3',.24),(26.5,'trestle-far',.49)],
 'snow':[
    (.54,'snow-lake-bend',.56),(3.42,'step-snow-2',.25,1.23),(4.17,'step-snow-1',.16,1.23),
    (4.96,'step-snow-3',.06,1.23),(6.35,'umber-hello',.05),(8.51,'newborn-hello',-.13),
    (10.62,'ice-2',.25),(11.66,'icicle-1',.26),(12.8,'newborn-afraid',-.14),
    (15.1,'blanket-take-2',.19),(15.8,'blanket-draw-1',.06),(16.72,'blanket-lay-3',-.12),
    (17.58,'stroke-fur-3',-.12),(18.24,'umber-pet',.01),(21.6,'snow-sky-lights',-.44),
    (23.84,'newborn-sleep',-.09),(25.36,'umber-sleep',.02),(28.12,'breath-1',-.05)]
}


def write(stem,x):
    file=OUT/(stem+'.flac')
    sf.write(file,x,S,subtype='PCM_16')
    y,s=sf.read(file)
    assert s==S and true_peak(y)<-6
    print(stem,len(x)/S,'s, digital silence',round(100*np.mean(np.all(y==0,axis=1)),1),'%')
    return row(stem,y)


def render():
    measurements=[header]
    for key,events in SCENES.items():
        x=np.zeros((30*S,2))
        end=0
        for t,stem,p,*gain in events:
            y,s=sf.read(ROOT/'app'/(stem+'.caf'))
            assert s==S and t>=end-.16 and t+len(y)/s<=30,(stem,t,end)
            end=t+len(y)/s
            add(x,t,pan(y,p)*(gain[0] if gain else 1))
        measurements.append(write(key,x))
    y,s=sf.read(OUT/'8 twenty seconds.wav')
    assert s==S and y.shape==(20*S,2)
    measurements.append(write('hatch',y))
    page=(ROOT/'tools'/'atlas.html').read_text(encoding='utf8')
    stems=sorted(f.stem for f in (ROOT/'masters').glob('*.wav'))
    options=''.join(f'<option value="{name}">{name.replace("-"," ")}</option>' for name in stems)
    (OUT/'index.html').write_text(page.replace('<!--STEMS-->',options),encoding='utf8')
    for name in ['1 egg A','1 egg B','1 egg C','1 egg first','2 grass','3 hello','4 underfoot',
                 '5 ball and apple','6 call feed play','7 how Pip feels','8 twenty seconds']:
        (OUT/(name+'.wav')).unlink(missing_ok=True)
    report=ROOT/'MEASURES.md'
    report.write_text(report.read_text(encoding='utf8').split('## Scenes')[0].rstrip()+
                      '\n\n## Scenes · stereo, lossless\n\n'+'\n'.join(measurements)+'\n',encoding='utf8')


if __name__=='__main__':
    render()
