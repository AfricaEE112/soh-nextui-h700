# Original pak art: a stylised ocarina with three notes. No game assets used.
import math, sys
from PIL import Image, ImageDraw, ImageFilter

S = 4  # supersample
W = 480 * S
img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
d = ImageDraw.Draw(img)

def P(x, y):
    return (x * S, y * S)

# soft glow disc
glow = Image.new("RGBA", (W, W), (0, 0, 0, 0))
gd = ImageDraw.Draw(glow)
gd.ellipse([P(40, 40), P(440, 440)], fill=(40, 170, 140, 90))
glow = glow.filter(ImageFilter.GaussianBlur(30 * S))
img.alpha_composite(glow)

# ocarina body: an egg rotated slightly, with a mouthpiece
body = Image.new("RGBA", (W, W), (0, 0, 0, 0))
bd = ImageDraw.Draw(body)
bd.ellipse([P(95, 170), P(355, 370)], fill=(58, 112, 196, 255), outline=(220, 235, 255, 255), width=8 * S)
bd.rounded_rectangle([P(330, 225), P(420, 275)], radius=22 * S, fill=(58, 112, 196, 255),
                     outline=(220, 235, 255, 255), width=8 * S)
bd.ellipse([P(99, 174), P(351, 366)], fill=(58, 112, 196, 255))
# highlight
bd.ellipse([P(135, 195), P(255, 245)], fill=(140, 185, 245, 160))
# finger holes
for (x, y, r) in [(170, 285, 17), (225, 300, 17), (280, 290, 17), (205, 245, 13), (265, 245, 13)]:
    bd.ellipse([P(x - r, y - r), P(x + r, y + r)], fill=(18, 34, 70, 255))
body = body.rotate(-18, resample=Image.BICUBIC, center=(W / 2, W / 2))
img.alpha_composite(body)

# music notes
def note(x, y, s, col):
    d.ellipse([P(x, y), P(x + 34 * s, y + 24 * s)], fill=col)
    d.rectangle([P(x + 28 * s, y - 70 * s), P(x + 34 * s, y + 10 * s)], fill=col)
    d.polygon([P(x + 28 * s, y - 70 * s), P(x + 62 * s, y - 50 * s), P(x + 62 * s, y - 36 * s),
               P(x + 34 * s, y - 54 * s)], fill=col)

note(330, 140, 1.0, (250, 220, 90, 255))
note(385, 95, 0.8, (120, 230, 190, 255))
note(105, 120, 0.9, (250, 160, 200, 255))

out = img.resize((480, 480), Image.LANCZOS)
out.save(sys.argv[1])
