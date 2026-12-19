# Nook

**A calm little drawer for your retro games.**

Twelve systems on one shelf, from the NES to the PS2, driven from the couch with a controller, wearing your Omarchy theme. Pick a box, press A, play. Leave the game and the drawer is right where you left it.

![Metroid Prime standing on the Nook shelf, in the Tokyo Night theme](docs/hero.png)

## What it's like

- **Real boxes on a real shelf.** Every game is a 3D box with a spine cut from its own cover. SNES and N64 boxes are deep cardboard, PS1 games are slim shiny jewel cases, PSP games come in tall slim UMD cases.
- **A room that follows the game.** The background is the cover blurred down to pure colour. Scroll fast and it melts through every game you pass, then settles on the one you stop at.
- **Your theme, live.** Light or dark, it follows Omarchy's colours and changes the moment you switch themes.
- **Soft sounds.** A quiet metallic ring between games and a deeper one between shelves, all generated from scratch by `bin/make-sounds`. Optional ambient music too.
- **Controller first.** Everything works from the pad, and the keyboard works just as well. 8BitDo pads confirm with A, the way they're labelled.
- **Shelves by family.** Nintendo, Game Boy & DS, and PlayStation along the top, each system under its family. Only systems you have games for show up.
- **Drop in and go.** Put a game in a folder and it appears. Box art finds itself.

| | |
|---|---|
| ![Castlevania: Symphony of the Night on the shelf, in Tokyo Night](docs/symphony.png) | ![Final Fantasy IX on the shelf, in Catppuccin Latte](docs/latte.png) |
| ![The PS1 shelf, in Gruvbox](docs/gruvbox.png) | ![Deus Ex on the PS2 shelf, in Catppuccin Latte](docs/ps2.png) |

![The Game Boy & DS shelf, with a row for each system under the family tabs](docs/families.png)

Nothing here yet? Every console Nook plays waits on its family's shelf, and each one links to its own shelf.

## Getting started

Nook is built for [Omarchy](https://omarchy.org) on Arch Linux, and needs Qt 6 and SDL3.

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
│   ├── ps1/       .cue .chd .m3u .pbp .ccd .toc
│   ├── ps2/       .iso .chd .cso .zso .cue .bin .mdf .nrg .gz
│   └── psp/       .iso .cso .pbp .chd
├── bios/
│   ├── scph5501.bin     PS1 (or scph5500, scph5502)
│   ├── ps2/             any PS2 BIOS, unzipped
│   ├── PPSSPP/          PSP: a link to /usr/share/ppsspp/assets (see below)
│   └── disksys.rom      Famicom Disk System games only (optional)
├── art/<system>/        your own covers (optional)
└── music/               ambient music (optional)
```

A game with its discs in a `.m3u`, or its tracks in a `.cue`, shows up once. So do games on disc systems with loose files named `(Disc 1)`, `(Disc 2)` in one folder. Cartridge systems never group files, so the two sides of a Famicom Disk System game stay as they are.

DS and GBA games need no BIOS: melonDS and mGBA bring their own.

### Games on more than one disc

The discs fan out from behind the case when you land on the game. Press Play to carry on, or open the case with the left button or `D` to boot straight into any disc.

![Choosing disc 3 of Final Fantasy IX, with the discs fanned out from behind the case](docs/discs.png)

| System | When the game asks for the next disc | Saves across discs |
|---|---|---|
| GameCube | Dolphin changes it for you | Shared |
| PS1 | Change it in RetroArch's menu: Home, then Disc Control | Shared, one memory card per game |
| PS2 | ARMSX2 can't swap from here: save, leave, and boot the next disc | Shared |
| PSP | Leave, then boot the next disc from the case | Shared |

Nook keeps playlists for loose discs in `~/.local/state/nook/`. To boot a PS1 game on a chosen disc, it updates RetroArch's own last-disc note, the `.ldci` file beside your saves. It never touches the saves themselves.

## The emulators

| System | Runs on | Install | Status on an Apple M1 |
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
| PSP | RetroArch, `ppsspp` | `pacman -S libretro-ppsspp` | Boots |

**GameCube on Apple Silicon:** RetroArch's Dolphin core crashes at startup here because its Vulkan renderer fails, and this RetroArch build has no desktop OpenGL to fall back on, so install standalone Dolphin, which Nook prefers when it's there. On other machines, the core needs Dolphin's `Sys` folder at `~/Games/bios/dolphin-emu/Sys`.

**N64 on Apple Silicon:** the usual N64 drawing asks for desktop OpenGL, which RetroArch on ARM Linux doesn't have, and the N64 CPU recompiler crashes on Asahi's 16K memory pages. So before an N64 game, Nook sets three options in `~/.config/retroarch/config/ParaLLEl N64/ParaLLEl N64.opt`: Vulkan drawing (ParaLLEl) for graphics and RSP, and the cached interpreter for the CPU on 16K pages. It only changes options that are unset or still on the core's defaults, and keeps the original file as `.before-nook`.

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
| Choose a disc | Left button | `D` |
| Change family | Shoulders | `Tab`, `Shift+Tab` |
| Change system, within a family | Up and down | `↑` `↓` or `K` `J` |
| Music on or off | Top button | `M` |
| Help | Start | `F1` or `?` |
| Close the drawer | B on 8BitDo pads, the right button on others, then confirm | `Q` |
| Leave a game | Hold Select + Start for a second | |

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

Art comes from [libretro's thumbnail server](https://thumbnails.libretro.com), so each game's file name is sent there the first time Nook sees it. Nook tries the likely names first. If those miss, it reads the server's list for that system and picks the closest match, ignoring naming style: `final_fantasy_7` finds `Final Fantasy VII`. It matches whole words only, so `Dragon Quest V` can't become `VI`.

Covers are cached in `~/.cache/nook/`. A game with no match gets a drawn cover and tries again after a week. Your own picture at `~/Games/art/<system>/<file name>.png` (or `.jpg`, `.jpeg`, `.webp`) always wins.

## Music

Off by default. Put an audio file in `~/Games/music/` and press `M` or the top button. It fades out when a game opens.

## Command line

```sh
nook                # open the drawer
nook --windowed     # open in a window
nook check          # list every game and whether it can start
nook check --json   # the same, for a script
```

Set `NOOK_GAMES_DIR` to use a folder other than `~/Games`. If your desktop has animations turned off, Nook stills its motion too, or set `NOOK_REDUCED_MOTION=1`.

Nook never changes your game files. Recently played games come first, and that history is kept in `~/.local/state/nook/`.

## Building

```sh
bin/build         # build/nook
bin/test          # tests, offscreen
bin/install       # builds the package and installs it
bin/make-sounds   # regenerates the sounds in src/sounds/
```

## License

Nook's code is [MIT](LICENSE). The console drawings and sounds are original to this project. The games, box art and console names shown in the screenshots belong to their owners.
