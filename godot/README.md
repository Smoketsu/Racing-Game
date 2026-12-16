# Nardy Racing · Room Rally

Pick a cat, a household kart and a course. The route card shows lap distance, jump locations,
the elevated route in pink, a mint landmark shortcut and a gold hop shortcut. All twelve courses keep their original
room, hazards and save IDs. The curves, elevation, branches and feature placement are new.

## Shortcut junctions

Every ground shortcut uses the main road as the continuous surface at both ends.
The shortcut mesh stops at the road edge, matches its height and material coordinates,
and blends into its own pattern over the next 11 metres. Kerbs, lane paint and borders
open on the joining side. The opposite side stays marked. The skyway keeps its separate
launch, airborne section and landing.

When moving a fork, start and finish the ground route inside the main road. Run
`surface_test.gd` and inspect both directions from kart height. Check for crossing
stripes, doubled patterns, cracks and visible shoulder strips through the racing line.

## Precision drifting and Kitchen Drive Lab

Precision, landing drifts, boost chains and momentum management are standard
on all twelve courses in Race, Time Trial and multiplayer. Slingshot is standard wherever there are rivals to follow.
The standing start stays the same. The rolling start is for Kitchen practice only.
The tuning matches the original Kitchen Precision test. On a charged drift, keep
steering into the bend as you release Drift for a tighter line. Ease the steering
towards centre first for the full boost. The mint section of the bar shows how much
boost time you trade for grip, up to a quarter.

Choose **Kitchen → Drive Lab** to try one change at a time. **Retry** repeats
the same mode. **Try** switches to its comparison. Lab runs leave Time Trial
records unchanged. Reloading clears the practice comparisons.

- **Speed Lab** opens an eight-kart Kitchen race in **Rush**. Stay behind
  the leader until the mint arrows appear, move out, then straighten alongside.
  A close pass without contact gives 0.35 extra seconds to link your next boost.
  Clear the glowing edge of a burner inside its safe lane for the same reward.
  Listen for different tyre sounds on the tiles, toast, wood and draining board.
  **Try Normal** keeps the same grid and standard driving with the usual camera,
  sound and effects. Near-miss bonuses are exclusive to Rush.
- **Boost chains** is a solo practice run. At the first doughnut, tap
  Trick and release it. Turn right and hold Drift on mint. Landing lights the
  first segment. Release Drift on blue sparks to light the second. Start another
  drift through the bend and release on blue to reach three. The bar below
  the segments shows how long you have to link the next boost. Ease off
  steering as the bend opens to carry speed. **Try Baseline** disables
  chaining and momentum retention, keeping Precision and landing drifts.
- **Slingshot** starts eight karts at speed on the finish straight. Stay behind
  the leader for 0.86 seconds. When the mint trails appear, steer to either side
  to earn the full boost. Staying in line gives a short push after 0.65 seconds.
  **Try Instant** fires the full boost as soon as the draft charges.
  Results count charged drafts, clean passes and rear contacts.
- **Landing drifts** starts a solo practice run. Tap Trick in the air and let go.
  When the tyre marks light up, steer and hold Drift again (Space on a keyboard).
  The drift starts as the wheels meet the road. Try turning right off the toaster
  spring. **Try Basic** disables the landing drift for comparison.
- **Drift exits** compares Precision with Classic on the right bend by the mint
  arrows. Wait for blue sparks, then try both a tight exit and a long boost.

All solo tests time the first fork from approach through rejoin. Splits compare
the same kart and route with the best time in the paired mode this session.
A negative difference means you were quicker. See the [driving proposal](DRIVING_PROPOSAL.md)
for test conditions and results.

## Boost timing

Link a launch, full Slingshot, landing, Treat Strip or charged drift release.
The second boost adds 0.18 seconds and the third adds up to 0.30 seconds.
Straighten up after a boost for up to 1.05 seconds to link the next one.
A clean line carries extra speed out of a turn. Hard steering drains the timer
faster. Bumping, going off-road, unshielded hits and sustained braking break
the chain. The automatic draft push never adds a link. Catnip and Zoomies
clear the chain and use their own timers.

## Race and Time Trial

Choose **Race!** for the eight-kart grid or **Time Trial** for three solo laps.
Time Trial keeps the ramps, hazards and boosts. Traffic and item bags are removed.
Timing begins at the start line. **Retry** restarts the run. Each completed lap can
set a personal best for the selected course and kart. Records stay in the current
browser or device, including after a retry.

| Action | Phone | Keyboard |
|---|---|---|
| Starting boost | Tap Launch during 1 | Tap Space during 1 |
| Front flip | Tap Trick with steering centred | Tap Space in the air |
| Spin | Steer left or right and tap Spin | Steer and tap Space |
| Backflip | Pull the steering thumb down in the air and tap Backflip | Hold Down and tap Space |
| Landing drift | After a trick, turn and hold Drift again on mint | After a trick, turn and hold Space again on mint |
| Slingshot | Follow a rival and steer out on mint | Follow a rival and steer out on mint |
| Drift | Hold Drift while steering, release to boost | Hold Space while steering, release to boost |

The first countdown tap locks in the result. The last 0.42 seconds of the countdown
give a 0.92-second boost. Earlier during 1 gives 0.52 seconds. Skipping the tap or
pressing early gives an ordinary automatic start. In the air, use a fresh tap while
the trick prompt is lit. Landing on the tiles after a full rotation adds 0.55 seconds
to the landing boost, including on a perfect ring jump.

### Choosing a kart

| Kart | Handling |
|---|---|
| Cardboard Box | Balanced baseline for comparing laps |
| Sardine Can | Carries a longer slide and charges slightly faster |
| Bathroom Sink | Holds its line in contact, slower to steer in flight |
| Scratcher Ramp | Most responsive in the air |
| Laundry Basket | Light and quick to grip through a bend |
| Litter Box | Builds drift charge fastest, wider turning circle |

### Kitchen benchmark

Countertop Circuit keeps its 3.02 km layout, 32 m main road and three alternate routes.
No track geometry changed during Phase 1.5. The new driving mechanics apply to all courses.

1. Run a Time Trial in the Cardboard Box. Time the launch and aim through the first doughnut.
2. Hold the main line past the burners. Countersteer to open the slide. Release at blue, amber
   or violet for 0.54, 0.98 or 1.56 seconds of boost.
3. On another lap, follow Toast Express. Try a spin from the red spring plate and steer through
   the merge. The tiles to either side let you skip the spring.
4. Take the Draining Board, second doughnut and Cupboard Cut. Compare your lap times.
5. Start a race and tuck behind another kart for 0.86 seconds to draft. Compare side contact
   in the Basket and Sink. Multiplayer hosts and players should run the same revision.

## How to race

- Take a gold strip for a fixed boost. Lead a moving cyan strip by steering towards its next position.
- Pink pads spring you up to the shelf. The drop at the far end puts you back on the lower road.
- At the gold fork, line up with the short pad to hop and boost. The narrower road rewards an early turn.
- Drive up each orange ramp and aim through the mint ring for a 1.28-second boost. A lower paved lane catches a short jump. An ordinary
  landing gives 0.6 seconds. Steering in flight allows a small correction.
- Follow the clear lane between the mint lines through a hazard zone. Blinking road paint
  warns you 0.8 seconds before a timed zone activates. Wind arrows point with the gust.

| Course | Mint shortcut | Gold hop | Pink skyway |
|---|---|---|---|
| Countertop Circuit | Toast Express | Cupboard Cut | Draining Board |
| Sofa Slalom | Sofa Fort | Record Cut | Bookshelf |
| Bubble Bend | Drainpipe | Soap Slide | Tub Rim |
| Sprinkler Sprint | Dog Door | Potting Bench | Garden Fence |
| Pillow Peaks | Blanket Fort | Slipper Skip | Headboard |
| Rafter Run | Trunk Run | Toy Chest | Roof Beams |
| Espresso Esses | Espresso Bar | Saucer Sprint | Pastry Shelf |
| Clinic Chicane | Carrier Dash | Cabinet Cut | Exam Table |
| Spin Cycle | Spin Dry | Sock Drawer | Clothesline |
| Aquarium Dash | Reef Tunnel | Kibble Cut | Catwalk |
| Blowout Boulevard | Roller Set | Mirror Cut | Vanity Shelf |
| Midnight Alley | Fire Escape | Skip Street | Gutter Run |

## Racing music

Tap **Preview** to hear the selected course's theme. Choose another course to switch songs.
**Music** cycles through full, low and off. **Sound** mutes everything. Both settings are saved.
The score starts on GO, dips under the lap chime and speeds up by two semitones during the final lap.

| Theme | Courses | BPM |
|---|---|---|
| Countertop Rush | Kitchen, Café, Vet | 152 |
| Riptide Relay | Bath, Laundry, Pet Store | 168 |
| Sunbeam Sprint | Backyard, Living Room, Bedroom | 144 |
| Midnight Zoomies | Alley, Attic, Salon | 160 |

The four original 32-bar loops are in `godot/music/`. To regenerate them, run
`python tools/race_music.py` from the repository root with NumPy, SciPy and FFmpeg
with libvorbis installed. Godot imports the Ogg files with looping enabled.
If you edit a tempo, update its import setting too. Run the audio checks with
`godot --headless --path godot -s res://tests/music_test.gd`.

## Open it

1. Install Godot 4.4 or newer (the standard build, not .NET) from godotengine.org.
2. In Godot's project list choose Import and pick `godot/project.godot`.
3. The first open takes a minute while it imports the 83 models.
4. Press F5 to play.

Use A/D or the arrow keys to steer. Hold Space while turning to drift, release for a boost and tap
Space again in the air for a trick. S or Down brakes. E or Shift uses your item.

On a phone, drag anywhere on the steering half. The opposite half handles drift, tricks, braking and items.
Drift shows the available trick while there is enough airtime. In the menu, cycle steering sensitivity, swap sides or
raise both controls. These settings persist locally. Use `-- --touch` to preview the layout on desktop.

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
godot --headless --path godot -s res://tests/drive_test.gd
godot --headless --path godot -s res://tests/refinement_test.gd
godot --headless --path godot -s res://tests/drift_lab_test.gd
godot --headless --path godot -s res://tests/kitchen_moves_test.gd
godot --headless --path godot -s res://tests/boost_chain_test.gd
godot --headless --path godot -s res://tests/speed_feedback_test.gd
godot --headless --path godot -s res://tests/lap_test.gd
godot --headless --path godot -s res://tests/overlap_check.gd
godot --headless --path godot -s res://tests/tour_test.gd
godot --headless --path godot -s res://tests/surface_test.gd
```

It drives a computer kart round every track and fails any track where it cannot complete
a lap or touches a wall. The other checks cover road overlap, ring and pad contact,
triangle continuity and low-speed landings.

## Files

| File | What it holds |
|---|---|
| `scripts/config.gd` | Driving and course tuning for Godot. |
| `scripts/track.gd` | Builds the road from the curve, works out banking, and tells the game where a kart is on the track. Runs in the editor too. |
| `scripts/kart.gd` | Kart physics (a port of `src/kart.js`) and the kart's model. |
| `scripts/models.gd` | Loads a model and fits it to a size. |
| `scripts/room_art.gd` | The landmark, fork signs, main road gallery and jump edges for each room. |
| `scripts/feature.gd` | The marker for a jump, Treat Strip or tunnel. |
| `scripts/branch.gd` | A shortcut, alternate route or skyway path. |
| `scripts/race.gd` | Race rules: grid, bots, items, Treat Bags, hazards, bumping, positions, multiplayer snapshots. |
| `scripts/net.gd` | Multiplayer: the server's rooms and the phone side. |
| `scripts/sound.gd` | Engine, effects, music selection and final-lap transition. |
| `scripts/sway.gd` | Motion for scenery. |
| `scripts/minimap.gd` | The minimap. |
| `scripts/item_icon.gd` | The drawn picture of each item. |
| `scripts/floor.gdshader` | The floor's pattern. |
| `scripts/main.gd` | The game: menu, race camera, controls, HUD, results. |
| `tracks/*.tscn` | The twelve editable courses. These scenes are the source of truth for Godot. |
| `scripts/circuit_art.gd` | Road deck, strip geometry, corner boards, start gate, flags and themed props. |
| `scripts/tarmac.gdshader`, `strip.gdshader`, `hazard.gdshader`, `toy.gdshader` | Track and model materials for the compatibility renderer. |
| `scripts/kitchen_art.gd` | Kitchen appliances, crockery, doughnut jumps and animated toast. |
| `scripts/launch_meter.gd` | Countdown timing and launch feedback. |
| `scripts/drive_meter.gd` | Speed, charge, airtime and landing feedback. |
| `scripts/passing.gd` | Drafting, lane changes and clean passes for players and bots. |
| `scripts/boost_chain.gd` | Boost links, timing, rewards and coasting on every course. |
| `scripts/speed_feedback.gd` | Kitchen Rush camera inputs, near misses, surfaces, and exhaust effects. |
| `tests/speed_feedback_test.gd` | Tests passing clearance, burners, items and network effects. |
| `tests/boost_chain_test.gd` | Checks coasting, bonus limits, all six karts on the opening bend and local drafting in a simulated friend room. |
| `tests/kitchen_moves_test.gd` | Checks course defaults, passes, landing inputs and the Toast Express rejoin at 20 and 60 fps. |
| `tests/drift_lab_test.gd` | Compares drift exits at the Kitchen fork, boost cost, and three practice laps with every kart. |
| `tests/refinement_test.gd` | Exercises launch timing, backflips, steering, impacts and all six karts in Kitchen Time Trial. |
| `tests/drive_test.gd` | Checks drift payouts, tricks, the toaster, drafting, impacts and remote spins. |
| `tests/surface_test.gd` | Checks pavement coverage, shortcut texture alignment, open borders and launches at 20 and 60 frames per second. |
| `tests/tour_test.gd` | Checks moving strips, hazard lanes, ring contact, tunnel clearance, skyway landings and upper-level item snapshots. |
| `tests/lap_test.gd` | The lap check above, plus a full eight-kart race on every track in which bots must drive every branch. |
| `tests/overlap_check.gd` | Fails if two roads of a track pass through each other: where they overlap seen from above they must be level (a junction) or at least 7 m apart in height. Run it after moving a shortcut or skyway. |

**Keep the track scenes under version control.** The legacy `tools/godot_export.mjs` writes
classic layouts over this directory. Edit Room Rally in Godot. On a Treat Strip marker,
Sweep sets the sideways travel in metres and Rate sets the oscillation in radians per second.
A zero sweep creates a stationary pad. Nudge a marker to rebuild after changing these fields.

## Hazards, Treat Bags, shortcuts and skyways

- **Treat Bags and hazards** are more markers under `Features`. A Treat Bags marker is a row
  of four item pick-ups. A Mover is a hazard object on the road (it can sit still, travel
  round the lap, or swing from side to side); a Zone is a stretch of road that changes grip
  or speed, pushes karts sideways, or blinks on and off. Their settings are under "Hazard"
  in the Inspector, each with a description when you hover over it.
- **Shortcuts, alternate routes and skyways** are the paths under `Branches`. Draw the curve
  from the main road to a point later in the lap. Keep the landmark cut first, the hop cut
  with Treat Strip enabled second, and the Skyway last. Start the skyway in the run-off.
  The branch node name appears on the sign and HUD. Keep each shortcut midpoint clear of
  the main road so the landmark and hop have space. The room_id selects the stage artwork.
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
