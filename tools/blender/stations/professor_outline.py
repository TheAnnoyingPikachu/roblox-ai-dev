# raw.png (professor.py) -> ui_professor.png: cropped to him, with the game's ink outline. python, Pillow.
from PIL import Image, ImageFilter

im = Image.open('raw.png').convert('RGBA')
box = im.getchannel('A').point(lambda a: 255 if a > 24 else 0).getbbox()
pad = 14
im = im.crop((max(box[0] - pad, 0), max(box[1] - pad, 0), min(box[2] + pad, im.width), im.height))
edge = im.getchannel('A').filter(ImageFilter.MaxFilter(11)).filter(ImageFilter.GaussianBlur(0.8))
ink = Image.new('RGBA', im.size, (45, 40, 55, 0))
ink.putalpha(edge)
ink.alpha_composite(im)
ink.save('ui_professor.png')
print(ink.size)
