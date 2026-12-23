# Nook

**A calm little drawer for your retro games.**

Fourteen systems in one bookcase, from the NES to the PSP, driven from the couch with a controller, painted by your Omarchy theme. Pick a box, press A, and the game slides out of it and into its console. Leave the game and the drawer is right where you left it.

![Going down the bookcase past a sleeping cat, along the PlayStation games, switching the lamp off and on, then pulling the wrap off Castlevania and putting its disc in](docs/tour.webp)

## What it's like

- **Real boxes on a real shelf.** Every game is a 3D box with its cover on the front and its title down the side. The sides are laid out the way each console's really were: the striped emblem on a SNES box, the N64 label at the foot, GameCube's logo on its black band, Genesis red. The title and colours come from the game and its cover, so every game you add gets one. SNES and N64 boxes are deep cardboard, Genesis games come in thick plastic clamshells, PS1 games are slim shiny jewel cases, PSP games come in tall slim UMD cases.
- **Load it like you mean it.** Press play and the game comes out of its box and goes into its own console, the way it really did. The PlayStation's lid swings up and the disc presses onto the spindle; the PS2 slides its tray out; a NES cartridge goes in flat, gets pushed down, and has the flap shut on it; a Game Boy's turns round in the air to go in the back. Then the power light comes on. Keep holding and you can blow the dust off first, or turn a disc over to look for scratches. Press again to skip it all.
- **Pick up a box.** Turn it over for a handwritten card with how long you've played it, when you last did, and its discs.
- **Sealed until you play it.** Games you've never opened are still in their shrink wrap, creased at the corners and catching the light. The first time you load one, you pull it off yourself with the stick, the arrow keys or the mouse: cardboard boxes tear open, cases unzip round a strip first. Press play again and it's done for you. Favourites get a tab above the box and a shelf of their own.
- **A lamplit corner.** The bookcase is a real one, in wood and paint, with a lamp over it. Switch the lamp off with `N`, or pull its chain, and the room goes to moonlight. What's under each game is written by hand on the card in the drawer, and the clock keeps time.
- **Your theme builds the bookcase.** Every theme that comes with Omarchy has its own finish: painted boards, pale wood against plaster, or dark knotty pine. Any other theme gets one worked out from its colours. It changes the moment you switch.
- **Lived in.** Every shelf has its own things on it: a teapot, a tin robot, a bear, a row of old books, a radio that glows when it's playing. And a cat asleep on a blanket, who isn't always on the shelf you left them on.
- **It knows what day it is.** The room warms at dawn and dusk and cools at night. December hangs lights along the shelf, and there's something on Halloween and at New Year.
- **Rain, if you like.** Very quietly on the window, or your own music, or nothing at all. A ring between games, a deeper one between shelves, and the small noises of handling a box go with it, all generated from scratch by `bin/make-sounds`.
- **Controller first.** Everything works from the pad, with a little rumble where something lands, and the keyboard works just as well. Paper tags along the bottom say what the buttons do, for whichever you touched last. Press `?`, or Start, for the full list, and again to put them all away. 8BitDo pads confirm with A, the way they're labelled.
- **A bookcase, not a menu.** Each console is a shelf. Left and right go along the games, up and down travel to the shelf above or below, which peek in so you always know what's next. The consoles live in cubbyholes down the left, with a light over the one you're on, and clicking one goes there. Recently played sits at the top. Only consoles you have games for get a shelf.
- **Search.** Press `/`, or Select on the controller, and the drawer opens on a tray of wooden letters. Type, and games from every console line up on one shelf, with a tag for each console that matches. `final fantasy 7` finds VII, and `gba` lists the GBA games.
- **Drop in and go.** Put a game in a folder and it appears. Box art finds itself.

![Metroid Prime standing on the Nook shelf, in the Tokyo Night theme](docs/hero.png)

| | |
|---|---|
| ![Castlevania: Symphony of the Night on the shelf, in Tokyo Night](docs/symphony.png) | ![Final Fantasy IX on the shelf, in Catppuccin Latte](docs/latte.png) |
| ![The PS1 shelf, in Gruvbox](docs/gruvbox.png) | ![Deus Ex on the PS2 shelf, in Catppuccin Latte](docs/ps2.png) |

![The Genesis shelf in Everforest: a bowl of apples, Shining Force II, and a tabby asleep on a blanket in front of a plant, with the consoles in their cubbyholes on the left](docs/bookcase.png)

![Searching for "metal": Metal Gear games from the PS1, Game Boy Color and PSP on one shelf, over a tray of wooden letters](docs/search.png)

![Castlevania: Symphony of the Night in the PlayStation under its open lid, with its case beside it on the shelf](docs/loading.png)

![Skies of Arcadia on the Dreamcast shelf, with its two discs peeking out, in Tokyo Night](docs/dreamcast.png)

![The sides of fourteen boxes, one for each console, each in that console's own layout](docs/sides.png)

![All fourteen consoles Nook plays, rendered from 3D models made for it](docs/consoles.png)

Nothing here yet? The cat's still in, every console Nook plays is in its cubbyhole, and the card says where your games go.

## Getting started

Nook is built for [Omarchy](https://omarchy.org) on Arch Linux, and needs Qt 6 and SDL3, with `qt6-shadertools` to build it.

```sh
git clone https://github.com/WilliamJohnDavisIII/nook
cd nook
bin/install
```

It's then in your app launcher. For a shortcut, add this to `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + N", "Game drawer", { launch = "nook" })
```

To stop the layout resizing as it opens, and keep ARMSX2 fullscreen with the screen awake, add these to `~/.config/hypr/hyprland.lua`:

```lua
o.window("^nook$", { fullscreen = true })
o.window({ class = "(?i)^(armsx2|pcsx2).*" }, { fullscreen = true, idle_inhibit = "fullscreen" })
```

Nook doesn't come with any games or BIOS files. Bring your own:

```text
~/Games/
├── roms/
│   ├── nes/       .nes .fds .unf .unif .zip .7z
│   ├── snes/      .sfc .smc .swc .fig .bs .st .zip .7z
│   ├── n64/       .z64 .n64 .v64 .zip .7z
│   ├── gc/        .rvz .gcz .gcm .iso .ciso .wia .tgc .m3u
│   ├── wii/       .rvz .wbfs .iso .wia .gcz .ciso .wad .m3u
│   ├── gb/        .gb .zip .7z
│   ├── gbc/       .gbc .zip .7z
│   ├── gba/       .gba .zip .7z
│   ├── nds/       .nds .zip .7z
│   ├── genesis/   .md .gen .smd .68k .bin .zip .7z
│   ├── dreamcast/ .gdi .chd .cdi .cue .m3u
│   ├── ps1/       .cue .chd .m3u .pbp .ccd .toc
│   ├── ps2/       .iso .chd .cso .zso .cue .bin .mdf .nrg .gz
│   └── psp/       .iso .cso .pbp .chd
├── bios/
│   ├── scph5501.bin     PS1 (or scph5500, scph5502)
│   ├── ps2/             any PS2 BIOS, unzipped
│   ├── PPSSPP/          PSP: a link to /usr/share/ppsspp/assets (see below)
│   ├── dc/              Dreamcast: dc_boot.bin (optional), and its memory cards
│   └── disksys.rom      Famicom Disk System games only (optional)
├── art/<system>/        your own covers (optional)
└── music/               ambient music (optional)
```

A game with its discs in a `.m3u`, or its tracks in a `.cue`, shows up once. So do games on disc systems with loose files named `(Disc 1)`, `(Disc 2)` in one folder, or each in a folder of its own with the same name. Cartridge systems never group files, so the two sides of a Famicom Disk System game stay as they are.

DS, GBA, Genesis and Dreamcast games need no BIOS. For Dreamcast, a real `dc_boot.bin` plays a few more games than Flycast's stand-in.

### Games on more than one disc

The discs peek out from behind the case when you land on the game. Press Play to carry on, or turn the case over with the left button or `D` to boot straight into any disc.

![Choosing disc 3 of Final Fantasy IX, with the discs fanned out from behind its card](docs/discs.png)

| System | When the game asks for the next disc | Saves across discs |
|---|---|---|
| GameCube | Dolphin changes it for you | Shared |
| PS1 | Change it in RetroArch's menu: Home, then Disc Control | Shared, one memory card per game |
| Dreamcast | The same: Home, then Disc Control | Shared, on one memory card for every game |
| PS2 | ARMSX2 can't swap from here: save, leave, and boot the next disc | Shared |
| PSP | Leave, then boot the next disc from the case | Shared |

Nook keeps playlists for loose discs in `~/.local/state/nook/`. To boot a PS1 or Dreamcast game on a chosen disc, it updates RetroArch's own last-disc note, the `.ldci` file beside your saves. It never touches the saves themselves.

## The emulators

Nook runs on Linux only. "Apple Silicon Linux" below means a Mac with an M-series chip running Linux through [Asahi](https://asahilinux.org), such as Omarchy on an M1 MacBook. On any other PC, skip those notes.

| System | Runs on | Install | Status on an Apple M1 running Linux |
|---|---|---|---|
| SNES | RetroArch, `snes9x` | `omarchy-install-gaming-retroarch` | Working |
| PS1 | RetroArch, `mednafen_psx_hw` | The same | Working |
| PS2 | [ARMSX2](https://github.com/ARMSX2/ARMSX2) on ARM | AppImage in `~/.local/opt/armsx2/` | Runs like a dream |
| GameCube | Standalone Dolphin if installed, else RetroArch's `dolphin` core | `yay -S dolphin-emu-git` | Boots with standalone Dolphin |
| Wii | Standalone Dolphin only | The same | Boots |
| NES | RetroArch, `mesen` | `pacman -S libretro-mesen` | Working |
| N64 | RetroArch, `parallel_n64` | `pacman -S libretro-parallel-n64` | Boots |
| Game Boy, Game Boy Color | RetroArch, `gambatte` | `pacman -S libretro-gambatte` | Working |
| GBA | RetroArch, `mgba` | `pacman -S libretro-mgba` | Working |
| DS | RetroArch, `melonds` | `pacman -S libretro-melonds` | Boots |
| Genesis | RetroArch, `genesis_plus_gx` | `pacman -S libretro-genesis-plus-gx` | Working |
| Dreamcast | RetroArch, `flycast` | `pacman -S libretro-flycast`, or `bin/build-flycast` on 16K pages (see below) | Working, with the build made here |
| PSP | RetroArch, `ppsspp` | `pacman -S libretro-ppsspp` | Boots |

**GameCube on Apple Silicon Linux:** RetroArch's Dolphin core crashes at startup here because its Vulkan renderer fails, and this RetroArch build has no desktop OpenGL to fall back on, so install standalone Dolphin, which Nook prefers when it's there. On other machines, the core needs Dolphin's `Sys` folder at `~/Games/bios/dolphin-emu/Sys`.

**N64 on Apple Silicon Linux:** the usual N64 drawing asks for desktop OpenGL, which RetroArch on ARM Linux doesn't have, and the N64 CPU recompiler crashes on Asahi's 16K memory pages. So before an N64 game, Nook sets three options in `~/.config/retroarch/config/ParaLLEl N64/ParaLLEl N64.opt`: Vulkan drawing (ParaLLEl) for graphics and RSP, and the cached interpreter for the CPU on 16K pages. It only changes options that are unset or still on the core's defaults, and keeps the original file as `.before-nook`.

**Dreamcast on Apple Silicon Linux:** the packaged Flycast is built for 4K memory pages and crashes as a game boots on Asahi's 16K ones. `bin/build-flycast` builds the same emulator for your machine and puts it in `~/.local/share/nook/cores/`. Nook uses a core from that folder before the system's, whichever system it's for.

**PSP:** the PPSSPP core needs its own files in `~/Games/bios/PPSSPP`. The `ppsspp-assets` package installs them in `/usr/share/ppsspp/assets`, so link them in once:

```sh
ln -s /usr/share/ppsspp/assets ~/Games/bios/PPSSPP
```

For ARMSX2, use the build for your memory page size: `16K-pages` on Asahi Linux, `4K-pages` on most other ARM systems. Nook picks the matching one, and the newest if you have several.

If something's missing when you try to play, Nook tells you what.

## Controls

| Action | Controller | Keyboard |
|---|---|---|
| Choose a game | D-pad or left stick | `←` `→` or `H` `L` |
| Play | A on 8BitDo pads, the bottom button on others | `Enter` or `Space` |
| Blow on the cartridge, or look the disc over | Hold Play | Hold `Enter` |
| Skip the loading | Play again | `Enter` again |
| Change your mind, until it's in the console | Back | `Esc` |
| Turn the box over, or put it back | Left button | `D`, or right-click |
| Choose a disc | Left and right, with the box turned over | `←` `→` |
| Favourite | Top button, with the box turned over | `F` anywhere |
| Change console (the shelf above or below) | Up and down | `↑` `↓` or `K` `J`, or the mouse wheel |
| Jump to the next family of consoles | Shoulders | `Tab`, `Shift+Tab` |
| Search | Select | `/` or `Ctrl+F` |
| Rain, your music, or quiet | Top button, on the shelf | `M` |
| The lamp | Press the right stick | `N`, or click it |
| Button hints: show them, then the full list, then put them away | Start | `?` or `F1`, or click the tag |
| Close the drawer | B on 8BitDo pads, the right button on others, then confirm | `Q` |
| Leave a game | Hold Select + Start for a second | |

### Searching

With a keyboard, just type. With a controller, pick letters from the tray: move along the two rows, confirm to type a letter, and the left button deletes. Down goes to the games that match, and down again to the consoles that match.

| While searching | Controller | Keyboard |
|---|---|---|
| Play the game you're on | Confirm | `Enter` |
| Go to that game on its own shelf | Shoulders | `Tab` |
| Open a console that matches | Down to it, then confirm | `↓`, then `Enter` |
| Close the search | Back, or Select | `Esc` |

### GameCube and Wii controls

Dolphin starts with its controllers on the keyboard and mouse. Before a GameCube or Wii game, Nook maps your pad in its place, but only while Dolphin's first controller is still on the keyboard: once anything else is mapped there, by you or by Nook, it's left alone. The first time, your original files are kept as `GCPadNew.ini.before-nook` and `WiimoteNew.ini.before-nook` in `~/.config/dolphin-emu/`. The same mappings are saved as a Dolphin profile named "Nook", to load from Dolphin's controller window after a change of pad.

| Wii Remote + Nunchuk | Pad |
|---|---|
| Nunchuk stick | Left stick |
| Pointer | Right stick (click it to recenter) |
| A | Bottom button |
| B | Right trigger |
| Nunchuk Z, C | Left trigger, left shoulder |
| Shake | Right shoulder |
| 1, 2 | Left button, top button |
| −, +, Home | Select, Start, Home |

GameCube buttons go by where they sit: the bottom button is A, the left one B.

### 8BitDo Pro 2

Use X mode, with the switch on the back. RetroArch can load this pad as an "8BitDo M30", which scrambles the shoulders and triggers, because the M30's profile claims the same device ID. To fix it, point `joypad_autoconfig_dir` at your own copy of the profiles, leave out `8BitDo_M30_BT_X.cfg`, and uncomment `input_product_id` in `8BitDo_Pro2_BT_X.cfg`.

## Box art

Art comes from libretro's thumbnails: [their copy on GitHub](https://github.com/libretro-thumbnails) first, then [their own server](https://thumbnails.libretro.com) if GitHub doesn't have it, so each game's file name is sent there the first time Nook sees it. Nook tries the likely names first. If those miss, it reads the list of covers for that system and picks the closest match, ignoring naming style: `final_fantasy_7` finds `Final Fantasy VII`. It matches whole words only, so `Dragon Quest V` can't become `VI`.

Covers are cached in `~/.cache/nook/`, and each system's list of covers is kept there for a week. A game only counts as having no art when that list says so; then it gets a drawn cover and tries again after a week, or sooner if a new list turns up. If the servers are down, nothing is marked missing: Nook asks again after 2, 10 and then every 30 minutes, and as soon as the network comes back. `nook check` shows how many covers are in. Your own picture at `~/Games/art/<system>/<file name>.png` (or `.jpg`, `.jpeg`, `.webp`) always wins.

## Rain and music

It's quiet to begin with. `M`, or the top button, goes round rain, your own music and quiet, and Nook remembers which you chose. For music, put an audio file in `~/Games/music/`; without one, it's left out. All of it fades away before a game opens.

## Command line

```sh
nook                # open the drawer
nook --windowed     # open in a window
nook check          # list every game and whether it can start
nook check --json   # the same, for a script
```

Set `NOOK_GAMES_DIR` to use a folder other than `~/Games`. If your desktop has animations turned off, Nook stills its motion too and starts games at once, or set `NOOK_REDUCED_MOTION=1`. To feel no rumble, put `rumble=false` under `[pad]` in `~/.local/state/nook/settings.ini`. `NOOK_DATE=2026-12-31T23:30:00` shows the room as it will be then.

Nook never changes your game files. Recently played games come first, and that history is kept in `~/.local/state/nook/`, with your favourites and how long you've played. For games you played in RetroArch before Nook, it starts from RetroArch's own count, which it only reads.

## Building

```sh
bin/build         # build/nook
bin/test          # tests, offscreen
bin/install       # builds the package and installs it
bin/make-sounds   # regenerates the sounds in src/sounds/
bin/build-flycast   # builds the Dreamcast emulator for this machine's memory pages
bin/render-consoles   # renders the consoles in src/consoles/ again from their 3D models
bin/render-show   # renders the lids, trays and cartridges in src/show/ again, for loading a game
bin/render-spines   # draws the logos on the sides of the boxes in src/spines/ again
```

## License

Nook's code is [MIT](LICENSE). The sounds, the bookcase and what's on it, the 3D models of the consoles and cartridges and the little games on their screens are original to this project, apart from two things. The cat is from [animaJS](https://maxliebscher.github.io/animaJS/), under the [MIT licence](src/room/LICENSE-animaJS), and the handwriting is Reenie Beanie by James Grieshaber, under the [SIL Open Font License](src/fonts/OFL.txt). The logos on the consoles and boxes are trademarks of Nintendo, Sega and Sony, taken from Wikimedia Commons, and Nook isn't connected with any of them. The games, box art and console names shown in the screenshots belong to their owners.
