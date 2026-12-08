# Lumina Vials

Portrait design preview for an original water-sort puzzle. This branch is **visual only** — glass, liquid, background, HUD, and win screen — so the look can be approved before gameplay, generation, and helpers are built.

Working title: **Lumina Vials**. Two styles, same layout:

| Style | Mood |
| --- | --- |
| **Twilight Glass** | Deep indigo night, jewel-tone liquid, gold controls |
| **Morning Porcelain** | Warm daylight, the same hues slightly deepened, coral controls |

The close-up screen turns **patterns** on (stripes, dots, waves, and so on, one per colour) as an optional colour-blind aid. Other screens show plain colour. Counts on Undo (`4`) and Extra tube (`1`) are static preview values, not live rules.

## Screens

Rendered at 1080×1920:

- `docs/previews/twilight-play.png` — level layout, selected vial, one completed vial
- `docs/previews/twilight-closeup.png` — glass, meniscus, patterns
- `docs/previews/twilight-pour.png` — tilted vial and stream
- `docs/previews/twilight-win.png` — win card and confetti
- `docs/previews/porcelain-*.png` — the same four frames in the light style

## Run

Requires [Godot 4.7 standard](https://godotengine.org/download/archive/4.7-stable/) (GDScript, not .NET).

```bash
godot --path .
```

The project window opens at 450×800 and scales a 1080×1920 layout, so it fits on a desktop. Resize the window to judge the art larger.

| Key | Screen |
| --- | --- |
| 1 | Play |
| 2 | Close-up (patterns on) |
| 3 | Mid-pour pose |
| 4 | Win |
| S | Toggle Twilight / Porcelain |
| Q | Quit |

Nothing is playable yet: tubes do not pour, and the buttons do not fire.

## Screenshots

```bash
tools/capture_previews.sh
tools/capture_previews.sh --only=twilight-closeup
```

Set `GODOT` if the binary is not on `PATH`. With no display, the script uses Xvfb. Output is written to `docs/previews/` at 1080×1920.

## Layout

```
scenes/     design preview scene
scripts/    preview, vial shader driver, icons, stream
shaders/    background, glass, frost, stream
assets/     credits (art is procedural)
docs/previews/
tools/      screenshot capture
```

## Not in this preview

Held until a style is chosen:

- Solvable procedural levels, seed per level, save/load
- Real pour rules, undo, extra tube, restart, hint
- Audio, Android haptics, Android/iOS export presets
