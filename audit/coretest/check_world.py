"""Reject the specific flat-sky regression. This does not certify correct terrain."""
from pathlib import Path
import hashlib
import json
import sys
from PIL import Image

def inspect(path):
    data=path.read_bytes()
    with Image.open(path) as im:
        if im.size!=(1920,1080) or im.format!="PNG":
            raise ValueError(f"Check fixture resolution before reviewing {path.name}")
        # Two patches below the horizon away from the crosshair, hotbar,
        # joystick, right-hand controls and player's hand. Ignore a sky gradient.
        patches=[]
        for x in (560,955):
            patch=im.crop((x,595,x+270,755)).convert("L")
            samples=list(patch.getdata()) if not hasattr(patch,"get_flattened_data") else patch.get_flattened_data()
            edges=sum(abs(samples[i]-samples[i-4])>=12 for i in range(4,len(samples)) if i%270>=4)
            patches.append(round(edges/(266*160),6))
    return dict(frame=path.name,sha256=hashlib.sha256(data).hexdigest(),edge_fractions=patches)

def check(folder):
    frames=[inspect(folder/f"world-{i}.png") for i in range(3)]
    flat=[max(frame['edge_fractions'])<0.01 for frame in frames]
    result="flat-world-regression" if all(flat) else "manual-review-required"
    print(json.dumps(dict(result=result,frames=frames),indent=2))
    return 1 if all(flat) else 0

if __name__ == "__main__":
    sys.exit(check(Path(sys.argv[1])))
