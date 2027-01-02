import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from bench import *
import soundfile as sf
from PIL import Image, ImageDraw


def picture(keys,path):
    w,h = 423,142
    im = Image.new('RGB',(w*3,((len(keys)+2)//3)*h),(12,20,31))
    d = ImageDraw.Draw(im)
    for i,key in enumerate(keys):
        x,_ = sf.read(ROOT/'masters'/(key+'.wav'))
        a,b = i%3*w,i//3*h
        f,t,z = signal.stft(x,S,nperseg=768,noverlap=720,nfft=1536)
        hz = np.geomspace(13500,110,h-42)
        v = np.clip((db(abs(z)[np.rint(hz/f[1]).astype(int)])+97)/67,0,1)
        rgb = np.stack([v**1.65,v**.88,.12+.8*np.sin(v*2.6)],axis=-1)
        im.paste(Image.fromarray(np.uint8(rgb*255)).resize((w-41,h-42)),(a+34,b+16))
        d.text((a+34,b),f'{key}   {len(x)/S:.3f} s',fill='white')
        for r in (200,500,1000,3000,8000):
            d.text((a,b+10+np.argmin(abs(hz-r))),str(r),fill='silver')
        for k,p in enumerate(np.array_split(x,w-41)):
            d.line((a+34+k,b+h-13,a+34+k,b+h-13-10*max(abs(p))/max(abs(x.max()),abs(x.min()))),fill='#98ddad')
    im.quantize(96,dither=Image.Dither.NONE).save(ROOT/'tools'/path)


if '--world' in sys.argv:
    picture([b+'-hello' for b in ('umber','trestle','winkle','eddy','casement','newborn')]+
            'umber-hungry field-cricket step-ice-2 ember-2 stroke-plate-2 breath-1'.split(),'world.png')
    sys.exit()
picture([f'{s}-{k}' for k in ('pip-hello-1','grass-1','egg-04','egg-12','burst') for s in 'ABC']+
        ['pip-pet-1','pip-no-1','pip-sleep-1'],'directions.png')
picture([n+'-1' for n in 'water snow stone rib catch bounce roll fall bite chew whistle call feed play A-flake'.split()]+
        ['A-eye','B-eye','C-eye'],'details.png')
