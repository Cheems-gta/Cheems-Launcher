"""Sample the unoccluded picture in original Android captures. No file changes."""
from pathlib import Path
from PIL import Image
root = Path(__file__).resolve().parent
ids=('meadow','coast','sunrise')
presets={name:Image.open(root.parents[1]/'cheems_ui'/'assets'/'scenery'/(name+'.webp')).convert('RGB') for name in ids}
def measure(path,launcher):
    snap=Image.open(path).convert('RGB')
    w,h=snap.size
    # Flutter home has two panels leaving the center open. Forge has a central progress card.
    xs=range(int(.41*w),int(.64*w),7) if launcher else [*range(12,int(.25*w),7),*range(int(.75*w),w-12,7)]
    samples=[(x,y) for x in xs for y in range(int(.19*h),int(.78*h),7)]
    def distance(img):
        iw,ih=img.size
        scale=max(w/iw,h/ih)
        errors=[]
        for x,y in samples:
            orig=img.getpixel((int((x+.5-w/2)/scale+iw/2),int((y+.5-h/2)/scale+ih/2)))
            seen=snap.getpixel((x,y))
            errors.append(sum(abs(a-b) for a,b in zip(orig,seen))/3)
        return round(sum(errors)/len(errors),2)
    return {name:distance(im) for name,im in presets.items()}
for name in ids:
    for screen in ['theme-home','theme-restart','launch-1','launch-3']:
        launcher = screen.startswith('theme')
        file = root/(name+'-'+screen+'.png')
        result = measure(file,launcher)
        print(name,screen,result,flush=True)
        # Reject a flat or blank screen even when its closest match is the expected preset.
        if min(result,key=result.get) != name or result[name] > (4 if launcher else 2):
            raise SystemExit('Unexpected background in '+file.name)
