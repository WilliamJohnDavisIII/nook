# The bookcase

Everything in `src/room` is rendered from `scene.glsl`, a path tracer that runs in a headless browser, and packed by `pack.py`. It's slow: about six minutes a theme on an M2 Mac mini, so it isn't part of the build.

- `finishes.json`: the wood, paint, shade and blanket for each of Omarchy's themes. `src/room/finishes.json` is what Nook reads.
- `objects.glsl`: the smaller things on the shelves, 11 to 28; its first lines name them. Render them with `THING=<n>`, shelf 0 and the crop `.455,.30,.65,.71`.
- `render.mjs`: one render. Its light comes out as four layers (the room's own, the lamp, the window, the fire), which `src/shaders/room.frag` mixes by lamp and hour.
- `pack.py`: turns those layers into the pictures. Its first lines say how to call it.

It expects this folder inside another that has `fonts/`, `out/`, `src/spines` and `src/consoles` from here, the covers that `scene4.json` names, `puppeteer-core`, and the cat from [animaJS](https://maxliebscher.github.io/animaJS/) in `cats/`.

```sh
# A theme's light
SCREEN=8 node room/render.mjs gruvbox 44 1.2 gruvbox 0 0,0,1,1 tabby
python3 pack.py light gruvbox.raw.gz 2880 1200 src/room/gruvbox

# The lamp stands still while the bookcase goes by, so it's a picture of its own. This is what's
# behind it: the same corner again with LAMP=0, put into the pictures made above.
SCREEN=8 ALBEDO=1 node room/render.mjs basis-1 1 1.6 lamp 0 .078,0,.272,.405 tabby
python3 pack.py lampshape lamp.raw.gz src/room/kind1-fixed.webp src/room/lamp-shape.webp
SCREEN=8 LAMP=0 node room/render.mjs gruvbox 44 1.2 corner 0 .078,0,.272,.405 tabby
python3 pack.py unlamp corner.raw.gz src/room/lamp-shape.webp with-lamp/gruvbox src/room/gruvbox

# What colour each thing is, for one of the three kinds of bookcase
SCREEN=8 ALBEDO=1 node room/render.mjs basis-1 1 1.6 basis-1 0 0,0,1,1 tabby
SCREEN=8 ALBEDO=1 node room/render.mjs zero-1 1 1.6 zero-1 0 0,0,1,1 tabby
python3 pack.py albedo basis-1.raw.gz zero-1.raw.gz 3840 1600 src/room/kind1

# One thing, cut out: 1 the cat, 2 its blanket, 3 the plant, 4 the radio, 5 the controller,
# 6 the books, 7 the note, 8 the tray, 9 a letter, 10 the back of a case
SCREEN=9 THING=6 ALBEDO=1 node room/render.mjs things 1 1.6 books-a 1 .42,.35,.56,.72 tabby
SCREEN=9 THING=6 node room/render.mjs things 64 1.6 books-l 1 .42,.35,.56,.72 tabby
python3 pack.py thing books-l.raw.gz books-a.raw.gz 3840 1600 src/room/thing-books.webp
```
