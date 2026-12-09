# Lumina Vials

A portrait water-sort puzzle in ten elemental scenes. Godot 4.7, GDScript, 2D. Android first.

Working title: **Lumina Vials**. The look is **Twilight Glass**: near-black indigo and navy, jewel-tone liquid, gold controls.

## Play

Each level is a set of glass tubes. A tube holds up to four colour layers. Tap a tube to lift it, then tap another to pour.

- Liquid pours only into an empty tube or one whose top colour matches.
- Only the top run of that colour moves, and only as much as fits.
- A tube is complete when it is full of one colour. It locks and plays a short celebration.
- The level is won when every non-empty tube is a single full colour.

Helpers, along the bottom:

| Button | Action |
| --- | --- |
| Undo | Step back through pours and the extra tube. The badge is how many steps are stored. |
| Extra tube | Add one empty tube. One use per level. |
| Restart | Restore the level you were given. |
| Hint | Highlight a move from the solver. The source lifts and the target pulses. |

**Patterns**, top right, draws a different motif on each colour for colour-blind play. The choice is saved.

Keyboard, for desktop: `U` undo, `E` extra tube, `R` restart, `H` hint, `P` patterns.

The beta has ten scenes of 50 levels (500 in all): Fire, Water, Sand, Snow, Rain, Forest, Autumn, Blossom, Aurora, and Galaxy. Each keeps the dark Twilight Glass look and adds a quiet ambience. A scene unlocks when the previous one is finished. Inside a scene, levels unlock one by one; finished levels stay replayable with stars. Continue on the home screen opens the next unplayed level.

The first two levels of Fire are a short tutorial. Later boards are fully mixed: no two matching colours sit next to each other in a tube. Difficulty climbs through the scenes and levels off at twelve colours so the last worlds stay hard without adding new rules.

Progress, stars, the in-progress board, and the patterns toggle are stored in `user://luminavials.cfg`.

## Run

Install [Godot 4.7 standard](https://godotengine.org/download/archive/4.7-stable/) (GDScript, not .NET).

```bash
godot --path .
```

The window opens at 450×800 and scales a 1080×1920 layout. Resize it to see the art larger. The project locks the phone to portrait.

## Tests

```bash
godot --headless --path . --script res://tools/test_game.gd
```

The script checks pour rules, multi-step undo, the extra tube, win detection, hints, unlocks and stars, the difficulty ramp, and that all 500 scene levels are deterministic, mixed, and solvable. A good run ends with:

```
ALL CHECKS PASSED
```

## Android export

`export_presets.cfg` contains an **Android** preset:

- Package `com.wmnitin.luminavials`
- arm64-v8a
- Portrait, from the project display setting
- `VIBRATE` so the light haptic ticks can run

Install Godot 4.7’s export templates and the Android SDK, then either use **Project → Export** in the editor or:

```bash
godot --headless --path . --export-release "Android" build/luminavials.apk
```

Release signing uses the keystore fields in the preset. Fill those in before shipping a store build. Debug exports can use Godot’s default debug keystore.

Haptics call `Input.vibrate_handheld` on select, pour, complete, and win. On desktop that call does nothing.

## Layout

```
scenes/game.tscn          main scene
scripts/game_board.gd     input, animation, HUD, save
scripts/core/             pour rules, generator, solver, palette
scripts/audio/            original procedural sound effects
scripts/tube_view.gd      glass and liquid shader driver
shaders/                  background, glass, stream, frost
tools/test_game.gd
export_presets.cfg
docs/previews/            portrait screenshots
```

Screenshots of the darker theme: `docs/previews/twilight-early.png`, `twilight-hard.png`, `twilight-pour.png`, `twilight-win.png`.

Regenerate them with a display (or Xvfb):

```bash
godot --path . -- --shots
```
