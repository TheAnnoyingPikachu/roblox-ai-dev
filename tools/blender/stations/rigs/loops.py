"""preview.py's frames as moving pictures: uv run --with pillow python loops.py <preview folder>
Writes <folder>/loops/<name>.webp; a clip that does not loop rests on its last pose before it plays again."""
import json
import os
import sys

from PIL import Image

folder = sys.argv[1]
info = json.load(open(os.path.join(folder, "preview.json")))
os.makedirs(os.path.join(folder, "loops"), exist_ok=True)
for name, c in info.items():
    frames = [Image.open(os.path.join(folder, "clips", name, f"f_{i:02d}.png")).convert("RGB") for i in range(c["frames"])]
    ms = [round(1000 / c["fps"])] * len(frames)
    if not c["loop"]:
        ms[-1] = 1200 if name == "die" else 600
    path = os.path.join(folder, "loops", f"{name}.webp")
    frames[0].save(path, save_all=True, append_images=frames[1:], duration=ms, loop=0, quality=82, method=4)
    print(name, len(frames), "frames", os.path.getsize(path) // 1024, "KB")
