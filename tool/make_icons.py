"""Makes every icon from assets/brand/logo-source.webp. Run: python tool/make_icons.py"""
import json
import os

from PIL import Image

TOP, BOTTOM = (4, 70, 45), (2, 50, 32)  # The green of the tile, at its two ends.
RES = 'android/app/src/main/res'
DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}

source = Image.open('assets/brand/logo-source.webp').convert('RGBA')
tile = source.crop((130, 97, 1147, 1108)).resize((1024, 1024), Image.LANCZOS)


def lift_glyph():
    """The book and the bars alone, cut off the green by how much green light they have."""
    out = Image.new('RGBA', tile.size)
    read, write = tile.load(), out.load()
    for y in range(tile.height):
        green = [a + (b - a) * y / 1023 for a, b in zip(TOP, BOTTOM)]
        for x in range(tile.width):
            r, g, b, a = read[x, y]
            share = min(1.0, max(0.0, (g - 82) / 96))
            alpha = share * a / 255
            if alpha <= 0:
                continue
            colour = [max(0, min(255, round((c - k * (1 - share)) / share))) for c, k in zip((r, g, b), green)]
            write[x, y] = (*colour, round(alpha * 255))
    return out


glyph = lift_glyph()
box = glyph.getchannel('A').point(lambda a: 255 if a > 128 else 0).getbbox()


def ground(size):
    strip = Image.new('RGB', (1, size))
    for y in range(size):
        strip.putpixel((0, y), tuple(round(a + (b - a) * y / (size - 1)) for a, b in zip(TOP, BOTTOM)))
    return strip.resize((size, size)).convert('RGBA')


def placed(size, scale, under=None, layer=None):
    """The glyph in the middle of a square, [scale] being how wide the whole tile would be."""
    layer = layer or glyph
    part = layer.crop(box)
    factor = size * scale / 1024
    part = part.resize((max(1, round(part.width * factor)), max(1, round(part.height * factor))), Image.LANCZOS)
    out = under or Image.new('RGBA', (size, size))
    out.alpha_composite(part, ((size - part.width) // 2, (size - part.height) // 2))
    return out


def rounded(size, inside=1.0):
    """The logo as it is, with its round corners."""
    out = Image.new('RGBA', (size, size))
    side = round(size * inside)
    out.alpha_composite(tile.resize((side, side), Image.LANCZOS), ((size - side) // 2,) * 2)
    return out


def save(image, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    image.save(path, optimize=True)


white = Image.new('RGBA', glyph.size, (255, 255, 255, 0))
white.putalpha(glyph.getchannel('A'))

for name, times in DENSITIES.items():
    # Android before 8 shows the picture as it is.
    save(rounded(round(48 * times), 0.92), f'{RES}/mipmap-{name}/ic_launcher.png')
    # Later it cuts its own shape out of 108 dp.
    side = round(108 * times)
    save(placed(side, 68 / 108), f'{RES}/mipmap-{name}/ic_launcher_foreground.png')
    save(placed(side, 68 / 108, layer=white), f'{RES}/mipmap-{name}/ic_launcher_monochrome.png')
    # The start screen: 88 dp in the middle of 288 dp, as AppCover draws it.
    save(rounded(round(288 * times), 88 / 288), f'{RES}/drawable-{name}/launch_mark.png')

save(tile.resize((384, 384), Image.LANCZOS), 'assets/brand/logo.png')

save(rounded(48), 'web/favicon.png')
for side in (192, 512):
    save(rounded(side), f'web/icons/Icon-{side}.png')
    save(placed(side, 0.82, under=ground(side)).convert('RGB'), f'web/icons/Icon-maskable-{side}.png')

# An iPhone rounds the corners itself and allows nothing to be see-through.
ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
full = placed(1024, 1.0, under=ground(1024)).convert('RGB')
with open(f'{ios}/Contents.json', encoding='utf-8') as file:
    for each in json.load(file)['images']:
        side = round(float(each['size'].split('x')[0]) * int(each['scale'][0]))
        save(full.resize((side, side), Image.LANCZOS), f"{ios}/{each['filename']}")
print('glyph', box)
