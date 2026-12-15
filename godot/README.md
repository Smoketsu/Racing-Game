# Nardy Racing · Grand Tour

Pick a cat, a household kart and a course. The route card shows lap distance, jump locations,
the elevated route in pink and ground branches in cyan. All twelve courses keep their original
room, hazards and save IDs. The curves, elevation, branches and feature placement are new.

## How to race

- Take a gold strip for a fixed boost. Lead a moving cyan strip by steering towards its next position.
- Pink pads spring you up to the shelf. The drop at the far end puts you back on the lower road.
- The orange launch strip leads to a paved landing straight. Aim through the mint ring for a 1.28-second boost. An ordinary
  landing gives 0.6 seconds. Steering in flight allows a small correction.
- Follow the clear lane between the mint lines through a hazard zone. Blinking road paint
  warns you 0.8 seconds before a timed zone activates. Wind arrows point with the gust.
- The standard three laps, kart stats, drift charges, items, input mapping and friend rooms still apply.
  Use the same revision on the host and all clients so route data and item locations agree.

| Room | Course | What to watch for |
|---|---|---|
| Kitchen | Countertop Circuit | Timed burners, a climbing right turn and a late inside cut |
| Living | Sofa Slalom | Oncoming robot vacuums and a drop after the second jump |
| Bath | Bubble Bend | Soap slicks on the rim and a dry line through each patch |
| Backyard | Sprinkler Sprint | The longest course, with climbing sweepers and timed sprinklers |
| Bedroom | Pillow Peaks | A high crest and bouncing pillows that drift across the road |
| Attic | Rafter Run | Two lit tunnels and swinging webs |
| Cafe | Espresso Esses | A chain of tight corners and spilled coffee |
| Vet | Clinic Chicane | A high shelf over the crossing and moving obstacles |
| Laundry | Spin Cycle | Alternating blasts from the dryers and two late tunnels |
| Pet store | Aquarium Dash | Rolling hamster balls and a tight turn after the jump |
| Salon | Blowout Boulevard | Four timed crosswinds and a long climb through the middle |
| Alley | Midnight Alley | Two shortcuts, a wide alternate, a skyway and darting rats |

## Open it

1. Install Godot 4.4 or newer (the standard build, not .NET) from godotengine.org.
2. In Godot's project list choose Import and pick `godot/project.godot`.
3. The first open takes a minute while it imports the 83 models.
4. Press F5 to play.

Controls: A/D or arrow keys steer, Space drifts (hold while steering, release for a boost),
S or Down brakes, E or Shift uses your item. On a touch screen, slide a thumb on the left
half to steer; on the right are Drift, Brake and Item buttons.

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
  the road rise to the launch strip and stay solid through the ring. A Treat Strip sits where
  you put it across the road. A tunnel has a Length in the Inspector. To add one, duplicate
  a marker and set its Kind. The lap check expects every track to have two jumps.
- **A new track.** Duplicate a scene in `tracks/`, rename it, and reshape it. Every scene
  in that folder appears in the game's track list.

Run the lap check after editing, from the repository root:

```
godot --headless --path godot -s res://tests/lap_test.gd
godot --headless --path godot -s res://tests/overlap_check.gd
godot --headless --path godot -s res://tests/tour_test.gd
```

It drives a computer kart round every track and fails any track where it cannot complete
a lap or touches a wall, which usually means a bend is too tight for the speed.

## Files

| File | What it holds |
|---|---|
| `scripts/config.gd` | Driving and course tuning for Godot. |
| `scripts/track.gd` | Builds the road from the curve, works out banking, and tells the game where a kart is on the track. Runs in the editor too. |
| `scripts/kart.gd` | Kart physics (a port of `src/kart.js`) and the kart's model. |
| `scripts/models.gd` | Loads a model and fits it to a size. |
| `scripts/feature.gd` | The marker for a jump, Treat Strip or tunnel. |
| `scripts/branch.gd` | A shortcut, alternate route or skyway path. |
| `scripts/race.gd` | Race rules: grid, bots, items, Treat Bags, hazards, bumping, positions, multiplayer snapshots. |
| `scripts/net.gd` | Multiplayer: the server's rooms and the phone side. |
| `scripts/sound.gd` | Synthesised effects, engine, screech and music. |
| `scripts/sway.gd` | Motion for scenery. |
| `scripts/minimap.gd` | The minimap. |
| `scripts/item_icon.gd` | The drawn picture of each item. |
| `scripts/floor.gdshader` | The floor's pattern. |
| `scripts/main.gd` | The game: menu, race camera, controls, HUD, results. |
| `tracks/*.tscn` | The twelve editable courses. These scenes are the source of truth for Godot. |
| `scripts/circuit_art.gd` | Road deck, strip geometry, corner boards, start gate, flags and themed props. |
| `scripts/tarmac.gdshader`, `strip.gdshader`, `hazard.gdshader`, `toy.gdshader` | Track and model materials for the compatibility renderer. |
| `tests/surface_test.gd` | Checks the generated pavement triangles and tests launches at 20 and 60 frames per second. |
| `tests/tour_test.gd` | Checks moving strips, hazard lanes, ring contact, tunnel clearance, skyway landings and upper-level item snapshots. |
| `tests/lap_test.gd` | The lap check above, plus a full eight-kart race on every track in which bots must drive every branch. |
| `tests/overlap_check.gd` | Fails if two roads of a track pass through each other: where they overlap seen from above they must be level (a junction) or at least 7 m apart in height. Run it after moving a shortcut or skyway. |

**Keep the track scenes under version control.** The legacy `tools/godot_export.mjs` writes
classic layouts over this directory. Edit Grand Tour in Godot. On a Treat Strip marker,
Sweep sets the sideways travel in metres and Rate sets the oscillation in radians per second.
A zero sweep creates a stationary pad. Nudge a marker to rebuild after changing these fields.

## Hazards, Treat Bags, shortcuts and skyways

- **Treat Bags and hazards** are more markers under `Features`. A Treat Bags marker is a row
  of four item pick-ups. A Mover is a hazard object on the road (it can sit still, travel
  round the lap, or swing from side to side); a Zone is a stretch of road that changes grip
  or speed, pushes karts sideways, or blinks on and off. Their settings are under "Hazard"
  in the Inspector, each with a description when you hover over it.
- **Shortcuts, alternate routes and skyways** are the paths under `Branches`. Draw the curve
  from a point on the main road to a later point on it. Width 14 makes a narrow shortcut;
  tick Treat Strip for a boost pad half way; tick Skyway to make it a second level (start
  its curve in the run-off beside the road, where the spring pad will be).
- **Scenery that moves:** attach `scripts/sway.gd` to any node and set Bob, Spin or Sway.
- **The floor:** Ground Pattern, Ground Color B and Ground Tile on the track node; Pool fills
  the inside of the loop with water.

## Multiplayer

Friend rooms, as in the web version. One machine runs the server:

```
godot --headless --path godot -- --server
```

It listens on port 8090. Each player types the server's address into the menu
(`ws://<address>:8090`), one presses Create room and tells the others the four-letter code,
the others Join, and the host presses Start race. Bots fill the empty seats.

## Building it for the web and for phones

- **Web:** `godot --headless --path godot --export-release "Web" export/web/index.html`
  (the Web preset is included; Godot's export templates must be installed, which the editor
  offers to do under Editor > Manage Export Templates). Put the `export/web` folder on any
  web host. The download is about 15 MB of game plus Godot's 44 MB engine file, which web
  hosts send compressed at about 10 MB.
- **Android and iOS:** add the preset in Project > Export. Android needs the Android SDK and a
  signing key; iOS needs a Mac with Xcode and an Apple developer account. Neither could be
  built or tried from the environment this port was written in.

## Models

The new cat, kart, wheel and Treat Bag meshes use vertex colors, with +Z forward and Y up.
Run `python tools/tour_models.py` from the repository root with NumPy installed to rebuild those GLBs.
The Tail node contains one tapered mesh. Its first UV coordinate goes from hip to tip and
controls how far the fur and outline move in `swish.gdshaderinc`. The seat is fitted to the
driver without the tail. Reimport after regenerating.
The other props continue to use their small WebP textures. The legacy prop importer skips the new models.

## What is ported

Everything in the web version except the items below: driving, drift boosts, hills and
banking, ring jumps with paved landings, Treat Strips, tunnels, shortcuts, alternate
routes and skyways, Treat Bags and all eight items, every track's hazard, seven bots that
use the branches, the starting grid, countdown, bumping, positions, lap and final-lap
announcements, the finish celebration and results, the menu with a live preview of your
cat, kart and track, kart stats, touch controls, synthesised sound and music, smoke, the
animated cats, floor patterns, moving scenery, the minimap, toon shading with outlines, and multiplayer friend rooms.

## Not ported, or different

- The slopes beside raised roads are a plain colour, not the floor's pattern.
- There is no player-name entry (players show as their cat's name).
- The music's final-lap speed-up also raises its pitch.
- Rejoining a race after a disconnect.

## Looking at a track without driving it

`main.gd` reads a few arguments after `--` that are handy when checking a track by eye:

| Argument | What it does |
|---|---|
| `--track=<id> --auto` | Start a race on that track with the computer driving your kart. |
| `--shot=<file.png> --frames=<n>` | Save a screenshot on frame n and quit. |
| `--every=<n>` | With `--shot`, also save a numbered screenshot every n frames: a filmed lap. |
| `--top=<height,x,z>` | Look straight down from that height above x,z. |
| `--cam=<x,y,z,tx,ty,tz>` | Fix the camera at x,y,z looking at tx,ty,tz. |
| `--item=<name>` | Start holding that item. |

Ground branches share a sloping plane with the main route through the junction. The approach
and exit blend into the surrounding hills. Skyways keep their own upper deck. Their launch pads
and landing areas use the uninterrupted main road underneath.
