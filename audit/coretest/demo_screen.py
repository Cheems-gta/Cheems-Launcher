"""Detect the official 1.21.1 demo welcome modal in the isolated CI fixture."""
from PIL import Image

def welcome_visible(path):
    with Image.open(path) as frame:
        if frame.size != (1920,1080):
            raise ValueError("Unexpected test display geometry")
        rgb = frame.convert("RGB")
        # Both GUI scales have a large grey text panel above two darker buttons.
        def grey(box, low, high):
            pixels = rgb.crop(box).resize((80,40), Image.Resampling.NEAREST)
            return sum(count for count, color in pixels.getcolors(3200)
                       if min(color) >= low and max(color) <= high) / 3200
        return (grey((570,310,1210,694),192,202) > 0.55
                and grey((1020,750,1390,800),40,165) > 0.35)
