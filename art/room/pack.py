#!/usr/bin/env python3
# pack.py albedo <basis.raw.gz> <zero.raw.gz> <width> <height> <out prefix>
# pack.py light <light.raw.gz> <width> <height> <out prefix>
# pack.py thing <light.raw.gz> <albedo.raw.gz> <width> <height> <out.webp> [top]
#   One thing, cut out: its four lights and then its outline, one under the other. Prints where it stands, in units.
# pack.py lampshape <lamp albedo.raw.gz> <kind-fixed.webp> <out.webp>
#   The lamp's colour and outline, from a render of the corner it's in.
# pack.py unlampkind <basis.raw.gz> <zero.raw.gz> <prefix in> <prefix out>
# pack.py unlamp <light.raw.gz> <lamp-shape.webp> <prefix in> <prefix out>
#   Those were rendered with LAMP=0. What was behind the lamp goes into the room's pictures, and
#   the lamp's own light into <prefix out>-shade.webp. The pictures it reads must still have their lamp.
#   Turns the renderer's raw layers into the pictures Nook carries. src/shaders/room.frag undoes the encoding.
import gzip
import sys
import numpy as np
from PIL import Image


def layers(path, w, h):
    d = np.frombuffer(gzip.open(path).read(), np.uint16).reshape(4, h, w, 3).astype(np.float32) / 65535
    return d * d * 20

def save(a, path, quality):
    Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(path, quality=quality, method=6)

# Where the lamp is, in units, as src/shaders/room.frag has it: left, top, width, height.
LAMP = (200, 0, 440, 390)

def corner(w):
    k = w / 2400
    x, y, across, down = (round(v * k) for v in LAMP)
    return slice(y, y + down), slice(x, x + across)

def picture(path):
    return np.asarray(Image.open(path).convert('RGB')).astype(np.float32)

def behind(whole, patch, k):
    # Whatever the lamp or its edge touched comes from the new picture, and it eases into the old.
    h, w = patch.shape[:2]
    x, y = np.arange(w)[None, :], np.arange(h)[:, None]
    ease = np.clip(np.minimum(np.minimum(x, w - 1 - x), h - 1 - y) / (8 * k), 0, 1)[..., None]
    return whole * (1 - ease) + patch * ease

def spread(a, inside, steps):
    # Carries what's inside the outline out past it, so its edge has none of the wall in it.
    a, have = a.copy(), inside.copy()
    for _ in range(steps):
        total, count = np.zeros_like(a), np.zeros(have.shape, np.float32)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            near = np.roll(have, (dy, dx), (0, 1))
            total += np.roll(a, (dy, dx), (0, 1)) * near[..., None]
            count += near
        new = ~have & (count > 0)
        a[new] = total[new] / count[new][:, None]
        have |= new
    return a

if sys.argv[1] == 'lampshape':
    mask = np.clip(layers(sys.argv[2], 3840, 1600)[3, :, :, 0], 0, 1)[corner(3840)]
    mask = np.clip((mask - .15) / .7, 0, 1)
    own = spread(picture(sys.argv[3])[corner(3840)], mask > .95, 6)
    Image.fromarray(np.dstack([own, mask * 255]).round().astype(np.uint8), 'RGBA').save(sys.argv[4], quality=92, method=6, exact=True)
elif sys.argv[1] == 'unlampkind':
    basis, zero, before, after = *(layers(p, 3840, 1600) for p in sys.argv[2:4]), *sys.argv[4:6]
    at, fixed = corner(3840), zero[0]
    new = {'parts': np.sqrt(np.maximum(basis[0] - fixed, 0) / 1.6), 'fixed': np.sqrt(np.clip(fixed, 0, 1)), 'front': basis[3]}
    for name, quality in ('parts', 94), ('fixed', 92), ('front', 95):
        whole = picture(f'{before}-{name}.webp')
        whole[at] = behind(whole[at], np.clip(new[name][at], 0, 1) * 255, 1.6)
        save(whole / 255, f'{after}-{name}.webp', quality)
elif sys.argv[1] == 'unlamp':
    light = np.frombuffer(gzip.open(sys.argv[2]).read(), np.uint8).reshape(4, 1200, 2880, 3).astype(np.float32)
    at, before, after = corner(2880), *sys.argv[4:6]
    outline = Image.open(sys.argv[3]).getchannel('A')
    h, w = light[0][at].shape[:2]
    inside = np.asarray(outline.resize((w, h), Image.LANCZOS)) > 235
    shade = []
    for i, name in enumerate(['ambient', 'lamp', 'window', 'fire']):
        whole = picture(f'{before}-{name}.webp')
        shade.append(spread(whole[at], inside, 8) * (1 if inside.any() else 0))
        whole[at] = behind(whole[at], light[i][at], 1.2)
        # No light gets behind the plate the lamp's arm is screwed to: carried over from above and below it.
        x, top, foot = slice(round(213 * 1.2), round(248 * 1.2)), round(5 * 1.2), round(119 * 1.2)
        down = np.linspace(0, 1, foot - top)[:, None, None]
        whole[top:foot, x] = whole[top - 4:top, x].mean(0) * (1 - down) + whole[foot:foot + 6, x].mean(0) * down
        save(whole / 255, f'{after}-{name}.webp', 90)
    save(np.concatenate(shade) / 255, f'{after}-shade.webp', 90)
elif sys.argv[1] == 'albedo':
    w, h, out = int(sys.argv[4]), int(sys.argv[5]), sys.argv[6]
    basis, zero = layers(sys.argv[2], w, h), layers(sys.argv[3], w, h)
    fixed = zero[0]
    # Red and green: the pale and the dark of the wood. Blue: the paint.
    save(np.sqrt(np.maximum(basis[0] - fixed, 0) / 1.6), out + '-parts.webp', 93)
    save(np.sqrt(np.clip(fixed, 0, 1)), out + '-fixed.webp', 90)
    # Red: the lamp. Green: what stands to the left of the shelf. Both are in front of the games.
    save(basis[3], out + '-front.webp', 95)
elif sys.argv[1] == 'thing':
    w, h, out = int(sys.argv[4]), int(sys.argv[5]), sys.argv[6]
    light = np.frombuffer(gzip.open(sys.argv[2]).read(), np.uint8).reshape(4, h, w, 3)
    mask = np.clip(layers(sys.argv[3], w, h)[3, :, :, 0], 0, 1)
    # The tray's back wall is behind the shelf. Nobody sees it from here.
    if len(sys.argv) > 7:
        mask[:round(float(sys.argv[7]) * w / 2400)] = 0
    ys, xs = np.where(mask > .02)
    x0, x1, y0, y1 = max(0, xs.min() - 2), min(w, xs.max() + 3), max(0, ys.min() - 2), min(h, ys.max() + 3)
    shape = np.repeat((mask[y0:y1, x0:x1, None] * 255 + .5).astype(np.uint8), 3, 2)
    Image.fromarray(np.concatenate([*light[:, y0:y1, x0:x1], shape])).save(out, quality=90, method=6)
    k = 2400 / w
    print(out.split('/')[-1], [round(float(v) * k, 2) for v in (x0, y0, x1 - x0, y1 - y0)])
else:
    w, h, out = int(sys.argv[3]), int(sys.argv[4]), sys.argv[5]
    light = np.frombuffer(gzip.open(sys.argv[2]).read(), np.uint8).reshape(4, h, w, 3)
    for i, name in enumerate(['ambient', 'lamp', 'window', 'fire']):
        Image.fromarray(light[i]).save(f'{out}-{name}.webp', quality=88, method=6)
