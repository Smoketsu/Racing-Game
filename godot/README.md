# Nardy Racing — Godot port

A rebuild of the game in Godot 4, so tracks can be edited by hand in the Godot editor.
The web version in the rest of this repository still works and is still the complete game;
this port is being brought up to it in stages.

## Open it

1. Install Godot 4.4 or newer (the standard build, not .NET) from godotengine.org.
2. In Godot's project list choose Import and pick `godot/project.godot`.
3. The first open takes a minute while it imports the 82 models.
4. Press F5 to play. Pick a track from the list at the top left.

Controls: A/D or arrow keys steer, Space drifts (hold while steering, release for a boost),
S or Down brakes. On a touch screen, slide a thumb on the left half to steer and hold the
right half to drift.

## Edit a track

Open a scene in `tracks/`, for example `tracks/kitchen.tscn`.

- **The road.** Click the top node (a Path3D). Its curve appears as a line with points.
  Drag a point and the road, kerbs, walls and start line rebuild as you move it. Drag a
  point **up** to make a hill. Use the curve tools in the toolbar above the 3D view to add
  or delete points and to adjust the handles that shape each bend. The first point is the
  start line, and the track runs in the order of the points.
- **Width and colours.** With the top node selected, the Inspector shows Width, Road
  Color, Shoulder Color, Ground Color, Sky Color and Ground Margin (how far the floor
  reaches past the track).
- **Banking** is automatic: any tight, sustained turn tilts, outside edge up.
- **Furniture.** Everything under `Scenery` is an ordinary node: select it and move,
  turn or scale it. To add a model, drag a `.glb` from `models/` into the 3D view.
  The room's walls are under `Room`.
- **Jumps, Treat Strips and tunnels** are the markers under `Features`. Drag one along
  the road and it snaps to the nearest point of the track; the road rebuilds. A jump makes
  the road climb to it by itself and leaves a gap after the ramp. A Treat Strip sits where
  you put it across the road. A tunnel has a Length in the Inspector. To add one, duplicate
  a marker and set its Kind. The lap check expects every track to have two jumps.
- **A new track.** Duplicate a scene in `tracks/`, rename it, and reshape it. Every scene
  in that folder appears in the game's track list.

Run the lap check after editing, from the repository root:

```
godot --headless --path godot -s res://tests/lap_test.gd
```

It drives a computer kart round every track and fails any track where it cannot complete
a lap or touches a wall, which usually means a bend is too tight for the speed.

## Files

| File | What it holds |
|---|---|
| `scripts/config.gd` | Every tuning number, each with a comment; same names and values as the web version's `src/config.js`. |
| `scripts/track.gd` | Builds the road from the curve, works out banking, and tells the game where a kart is on the track. Runs in the editor too. |
| `scripts/kart.gd` | Kart physics (a port of `src/kart.js`) and the kart's model. |
| `scripts/models.gd` | Loads a model and fits it to a size. |
| `scripts/feature.gd` | The marker for a jump, Treat Strip or tunnel. |
| `scripts/main.gd` | The game: track loading, the race and its bots, controls, camera, HUD. |
| `tracks/*.tscn` | The twelve tracks, converted from the web version by `tools/godot_export.mjs`. |
| `tests/lap_test.gd` | The lap check above. |

`node tools/godot_export.mjs` regenerates the track scenes from the web version's data.
It overwrites `tracks/`, so do not run it after editing tracks in Godot.

## What is ported so far

Driving with the same feel (same numbers), drift boosts, hills, banking, off-road and
walls, the chase camera, all twelve layouts with their room walls and furniture, kart
and cat models with spinning wheels, jumps over gaps (with the put-back when you fall
in), Treat Strips, tunnels, and a full race: seven bot cats, a starting grid, countdown,
bumping, positions and a finish.

## Not ported yet

Items and Treat Bags, shortcuts and skyways, hazards, the menu (cat and kart choice), sound and music, smoke and other effects, floor
and wall patterns, the bathtub's water, moving scenery, touch buttons for brake and item,
multiplayer, and web or phone export presets.
