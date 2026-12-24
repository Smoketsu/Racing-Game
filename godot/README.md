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

## Driving and kart handling

Rush is standard on all twelve courses in Race, Time Trial and multiplayer.
The camera comes closer on fast straights and opens up while carrying a boost.
The tyres, wind and exhaust follow your speed and the surface under your wheels.
Every race starts from the grid.

- Stay in a rival's wake for 0.86 seconds. When the mint trails appear, steer
  out to trigger Slingshot. Staying in line gives a short push instead.
- Pass within 1.65 m of a rival or moving obstacle without contact, or skim
  the inside of an active hazard's safe lane. A near miss grants 0.35 extra
  seconds to link a boost. It adds no speed by itself.
- Tap Trick in the air and release. Turn and hold Drift on mint to start
  drifting at touchdown. Keep steering into a charged drift on release for
  extra grip, or centre the steering for the full boost.

All six approved kart profiles are standard in Race, Time Trial and multiplayer
on every course. Kart Lab has retired. Existing Time Trial bests remain saved.

| Kart | What to try |
|---|---|
| Sardine Can | Hold a long slide. Each spark tier adds 0.12 seconds of boost before the grip trade. |
| Scratcher Ramp | Try a later flip at the doughnut. A clean trick adds another 0.24 seconds of boost. Turn and hold Drift on mint. |
| Litter Box | Release on blue and start another drift. You have up to 1.24 seconds between boosts and a faster pickup on each link. |

## Opponents

Every course uses the same cast of rivals. The card below the map identifies a nearby
opponent and shows whether they are ahead, alongside or behind. Pick a different cat
to race against your usual driver.

| Cat | What to watch for |
|---|---|
| Nardy | Takes the open line and alternates routes by lap |
| Oreo | Pulls out early when closing fast and holds the passing line longer |
| Patches | Turns in early, skims the apex and uses tight drift exits |
| Smokey | Covers an open inside line when a rival closes before a bend |
| Miso | Holds the middle of the main road and saves drifts for sharper turns |
| Biscuit | Aims for every shortcut, including the elevated route |
| Mochi | Releases short charges, tricks over jumps and sets up landing drifts |
| Void | Stays in the wake longer and tries more shortcuts on the last lap |

The [driving proposal](DRIVING_PROPOSAL.md) covers tuning and test conditions.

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

| Pause | Tap II beside the minimap | Esc |

The pause menu has Resume, Restart and Menu. Friend-room races keep running behind it, and it
offers Leave room instead: a bot takes over your kart. An upright phone shows a "turn your phone"
screen, which also pauses a solo race.

The first countdown tap locks in the result. The last 0.42 seconds of the countdown
give a 0.92-second boost. Earlier during 1 gives 0.52 seconds. Skipping the tap or
pressing early gives an ordinary automatic start. In the air, use a fresh tap while
the trick prompt is lit. Landing on the tiles after a full rotation adds 0.55 seconds
to the landing boost, including on a perfect ring jump.

### Choosing a kart

The first number is the flat-road top speed in km/h without boosts, catch-up or
hazards. The second and third numbers are acceleration and handling ratings.

| Kart | Handling |
|---|---|
| Cardboard Box | Balanced baseline for comparing laps |
| Sardine Can | Carries a longer slide and charges slightly faster |
| Bathroom Sink | Turn in early and straighten out to carry boost speed |
| Scratcher Ramp | Most responsive in the air |
| Laundry Basket | Quick steering reversals and a tight grip through bends |
| Litter Box | Builds drift charge fastest, wider turning circle |

### Solo race catch-up

On every course, each kart receives a top speed bonus based on the gap to the leader.
The bonus starts beyond 10 m, reaches 6% at 80 m and caps at 12% from 150 m back.
The rule applies equally to players and bots. Time Trial has no assistance.
Multiplayer and flying-start practice retain their position-based 8% cap.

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
| Sofa Slalom | Sofa Fort | Library | Bookshelf |
| Bubble Bend | Drainpipe | Towel Rail | Tub Rim |
| Sprinkler Sprint | Dog Door | Greenhouse | Garden Fence |
| Pillow Peaks | Blanket Fort | Toy Box | Headboard |
| Rafter Run | Trunk Run | Wardrobe | Roof Beams |
| Espresso Esses | Espresso Bar | Cake Counter | Pastry Shelf |
| Clinic Chicane | Carrier Dash | Pharmacy | Exam Table |
| Spin Cycle | Spin Dry | Shirt Lane | Clothesline |
| Aquarium Dash | Reef Tunnel | Hamster Run | Catwalk |
| Blowout Boulevard | Roller Set | Polish Wall | Vanity Shelf |
| Midnight Alley | Fire Escape | Fish Market | Gutter Run |

## Set pieces

Every room follows the plan first built for the Kitchen. The main road is 32 m wide
(36 m in the Backyard, 30 m in the Attic and Alley). Mint shortcuts are 24 to 25 m wide and
gold hops 20 m, so two karts fit side by side with room to pass.

- **Jump rings.** A 22 m ring in the room's theme frames the gold hoop: yarn, a swim ring,
  a flower, the night sky, an alarm clock, a waffle, a capsule, a washer door, a hamster
  wheel, a vanity mirror or a tyre.
- **Launcher.** The red spring plate just past the mint shortcut's landmark throws you
  between two bouncing toys. Drive either side of the plate to stay on the ground.
- **Hop lane.** The gold shortcut runs through a dressed interior named on its sign.
- **Main tunnel and start straight** each have their own scenery.

| Course | Launcher | Hop lane | Start straight |
|---|---|---|---|
| Sofa Slalom | Yarn balls | Bookshelves | Hardbacks |
| Bubble Bend | Rubber ducks | Striped towels | Paper rolls |
| Sprinkler Sprint | Bones | Glasshouse and tomato vines | Clay pots |
| Pillow Peaks | Pillows | Blocks and balls | Toy blocks |
| Rafter Run | Ghosts | Winter coats | Travelling trunks |
| Espresso Esses | Sugar cubes | Layer cakes and cups | Macarons |
| Clinic Chicane | Capsules | Pill jars | Pill tins |
| Spin Cycle | Odd socks | Pegged-out shirts | Folded towels |
| Aquarium Dash | Goldfish | Clear tubing | Fish dinners |
| Blowout Boulevard | Hairspray | Nail polish | Hair rollers |
| Midnight Alley | Fish bones | Fish stalls and awnings | Old tyres |

### Each course is a real room

`scripts/house.gd` furnishes the rooms. Furniture is fitted along the walls, where it would be
in a real room, and each loop has one arrangement in the middle. Nothing else stands about.

The road also runs through each room's own things, not only between them:

| Course | Along the walls | The road goes |
|---|---|---|
| Kitchen | Worktops, cooker, fridge, plate racks | Down into the island sink and back out |
| Living room | Fireplace, bookcases, television, window seat | Under the sofa and the coffee table |
| Bathroom | Basins and mirror, toilet, shower rail, towels | Down into the bath, past the ducks |
| Bedroom | Bed, desk, wardrobe, toy shelves | Under the bed |
| Attic | Rafters, storage boxes, bookcase, old armchair | Through a hole in the floor, between the joists |
| Backyard | Fence, house, trees, flower beds | Through the shed and under the picnic table |
| Cafe | Counter, menu, shopfront, benches | Under two tables |
| Vet | Reception, pharmacy, kennels | Through a pet carrier and under the waiting seats |
| Laundry | Washers, vending machines | Through a washing machine drum and under the folding table |
| Pet store | Fish tanks, food shelves, bird cages, till | Through a fish tank and under a display table |
| Salon | Mirrors, basins, dryers, reception | Under the styling counter and the manicure table |
| Alley | Brick houses, shops, fire escapes, city skyline | Down the storm drain |

To change a room, edit its function, for example `_kitchen()`. `_face("N")` moves the frame to a
wall and `_spot(x, z, turn)` to the floor. In a frame, `x` runs along the wall from its middle,
`y` is up from the floor and `z` comes out into the room, all in metres. Every shape takes its
position first, then its size (`w` wide, `h` high, `d` deep), then `col`, its colour.

`_over(i)` moves the frame to road sample `i`, with `z` along the road. `_crest(i, reach)` is the
highest road within `reach` samples of it; stand furniture `HEAD` metres above that so karts fit
underneath. Pick a straight bit of road, and move the room's Tunnel marker there too: it shades the
road. See-through pieces (glass, water) are drawn with `_pane()` and `_water()`.

**Dives.** The track node's Basin settings dig a pit in the floor: `basin` is its rectangle seen
from above (x, z, width, depth, in metres), `basin_depth` how far down it goes, `basin_corner` how
round its corners are, `basin_color` its lining, and `plinth_color` the sides of a floor that stands
above the ground. The main road sinks into the pit by itself over `BASIN_RAMP` road samples at the rim, and
skyways cross it level. Keep spring pads and the starts of branches outside the rectangle.

### Things that move and change

- **Spring pads.** Two red pads, one on each side of the road, make a slalom on the main road.
  Every course has two slaloms. Each pad gives about a second of air: enough for one trick.
- **Final-lap treats.** Violet Treat Strips, in chains of three, open for each racer when
  they start their last lap. They stay closed in Time Trial so best laps stay comparable.
- **A second kind of hazard.** Courses that only had moving objects gained a blinking zone,
  and courses that only had zones gained a moving object.
- **Crowds.** Cats cheer behind the barriers at the start and beside both landings.

In the editor, spring pads and final-lap strips are markers under `Features` (kinds Spring and
Final Strip). Where a marker sits across the road is where the pad goes. The jump height, launch
speed and length are `SPRING_JUMP`, `SPRING_SPEED` and `SPRING_SAMPLES` in `config.gd`.

The scenery is drawn in code by `showpiece_art.gd`. Its `ROOMS` table holds each room's
sign text and colours, with a comment for every field. After moving a road or a set piece run
`clearance_test.gd`. Name one or more courses after `--` to check only those.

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
- **Furniture.** `scripts/house.gd` places each room's furniture against the walls under `Room`,
  so it follows a wall you move. To add a model by hand, drag a `.glb` from `models/` onto
  `Scenery`, then move, turn or scale it.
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
godot --headless --path godot -s res://tests/catchup_test.gd
godot --headless --path godot -s res://tests/boost_chain_test.gd
godot --headless --path godot -s res://tests/speed_feedback_test.gd
godot --headless --path godot -s res://tests/kart_profiles_test.gd
godot --headless --path godot -s res://tests/racecraft_test.gd
godot --headless --path godot -s res://tests/kitchen_grid.gd -- --baseline
godot --headless --path godot -s res://tests/kitchen_grid.gd
godot --headless --path godot -s res://tests/lap_test.gd
godot --headless --path godot -s res://tests/pause_test.gd
godot --headless --path godot -s res://tests/overlap_check.gd
godot --headless --path godot -s res://tests/tour_test.gd
godot --headless --path godot -s res://tests/surface_test.gd
godot --headless --path godot -s res://tests/clearance_test.gd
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
| `scripts/net.gd` | Multiplayer: the rooms on the server or a Wi-Fi host's phone, and the phone side. |
| `scripts/wifi.gd` | Wi-Fi rooms: connects the phones to each other. |
| `Dockerfile` | Packs the friend-room server for a container host. |
| `scripts/sound.gd` | Engine, effects, music selection and final-lap transition. |
| `scripts/sway.gd` | Motion for scenery. |
| `scripts/minimap.gd` | The minimap. |
| `scripts/item_icon.gd` | The drawn picture of each item. |
| `scripts/floor.gdshader` | The floor's pattern. |
| `scripts/main.gd` | The game: menu, race camera, controls, HUD, results. |
| `tracks/*.tscn` | The twelve editable courses. These scenes are the source of truth for Godot. |
| `scripts/circuit_art.gd` | Road deck, strip geometry, corner boards, start gate and flags. |
| `scripts/house.gd` | The furniture of every room. |
| `scripts/crowd.gdshader` | Makes each cat in the crowd hop at its own moment. |
| `scripts/tarmac.gdshader`, `strip.gdshader`, `hazard.gdshader`, `toy.gdshader` | Track and model materials for the compatibility renderer. |
| `scripts/kitchen_art.gd` | Kitchen appliances, crockery, doughnut jumps and animated toast. |
| `scripts/showpiece_art.gd` | Jump rings, launchers, hop lanes and start stacks for the other eleven rooms. |
| `scripts/launch_meter.gd` | Countdown timing and launch feedback. |
| `scripts/drive_meter.gd` | Speed, charge, airtime and landing feedback. |
| `scripts/passing.gd` | Drafting, lane changes and clean passes for players and bots. |
| `scripts/boost_chain.gd` | Boost links, timing, rewards and coasting on every course. |
| `scripts/racecraft.gd` | Rival personalities and traffic decisions. |
| `tests/racecraft_test.gd` | Verifies passing, yielding and defense, and that every course has rivals. |
| `tests/kitchen_grid.gd` | Compares three seeded Kitchen races with and without the planner. |
| `tests/kart_profiles_test.gd` | Checks Rush defaults, specialist handling, boost timing and network seat. |
| `scripts/speed_feedback.gd` | Rush camera inputs, near misses, surfaces, and exhaust effects. |
| `tests/speed_feedback_test.gd` | Tests passing clearance, burners, items and network effects. |
| `tests/rooms_test.gd` | Runs a server and three phones: codes, the room limit, cat changes, two full races, a player who never finishes and one who leaves. Then a room run by a player's own phone. |
| `tests/boost_chain_test.gd` | Checks coasting, bonus limits, all six karts on the opening bend and local drafting in a simulated friend room. |
| `tests/kitchen_moves_test.gd` | Checks course defaults, passes, landing inputs and the Toast Express rejoin at 20 and 60 fps. |
| `tests/drift_lab_test.gd` | Compares drift exits at the Kitchen fork, boost cost, and three practice laps with every kart. |
| `tests/refinement_test.gd` | Exercises launch timing, backflips, steering, impacts and all six karts in Kitchen Time Trial. |
| `tests/drive_test.gd` | Checks drift payouts, tricks, the toaster, drafting, impacts and remote spins. |
| `tests/surface_test.gd` | Checks pavement coverage, shortcut texture alignment, open borders and launches at 20 and 60 frames per second. |
| `tests/clearance_test.gd` | Fails if any scenery stands in the space karts drive through. |
| `tests/tour_test.gd` | Checks spring-plate launches and rejoins, spring pads, final-lap strips, moving strips, hazard lanes, ring contact, tunnel clearance, skyway landings and upper-level item snapshots. |
| `tests/lap_test.gd` | The lap check above, plus a full eight-kart race on every track in which bots must drive every branch. |
| `tests/pause_test.gd` | Checks pausing, resuming, restarting and leaving a race, and the upright-phone screen. |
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

There are two kinds of friend room. In both, one player creates the room and tells the others its
four-letter code, the others press Join room and tap it in, and the host presses Start race. Bots
fill the empty seats, and everyone can change cat and kart between races.

A race ends when every kart is in, 20 seconds after the last player, 60 seconds after the
first player, or after 10 minutes, whichever comes first. Everyone then sees the final standings.

### Wi-Fi rooms (web version only, no game server)

Create Wi-Fi room makes a room run by the host's own phone, for up to 8 phones on the same Wi-Fi.
Its code starts with W. The phones connect straight to each other (WebRTC), so:

- The race stays on the Wi-Fi. The internet is used to open the website and, for a moment, to
  let the phones find each other through [PeerJS](https://peerjs.com), a free public service.
  It sees the room code and the phones' network addresses, not the race.
- If the host closes the game, locks the phone or leaves, the race stops for everyone.
- The host's Race again and Menu buttons wait until everyone's race is over.
- Guest and public Wi-Fi often stop phones from reaching each other. A home Wi-Fi or a phone's
  hotspot is the way round it.

| Setting in `scripts/config.gd` | Meaning |
|---|---|
| `INTRO_SERVER` | The service that introduces the phones. Any [PeerServer](https://github.com/peers/peerjs-server) works, if PeerJS's own is ever down or too busy. |
| `STUN_SERVER` | Tells a phone its outside address, a second way to connect if the Wi-Fi hides phones from each other. |

### Online rooms (need a game server)

One machine runs the server:

```
godot --headless --path godot -- --server
```

Settings:

| Setting | Where | Meaning |
|---|---|---|
| `GAME_SERVER` | `scripts/config.gd` | The server the published web game uses, as `wss://<address>`. While it is empty, the menu offers only Wi-Fi rooms. |
| `--address=ws://<address>:8090` | command line | The server a desktop copy uses instead of its own computer (`ws://localhost:8090`). |
| `PORT` | server's environment | Port to listen on; 8090 if not set. |
| `MAX_ROOMS` | server's environment | Most rooms open at once; 8 if not set. A running race uses about 5% of a processor core. |

`Dockerfile` packs the server for any host that runs containers, and `render.yaml` in the
repository root sets it up on Render from
<https://render.com/deploy?repo=https://github.com/smoketsu/racing-game>. The host must provide
a secure (`wss://`) address, because the website is served over https. Each player
downloads about 40 kB a second, or 7 MB in a three-minute race.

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

The cat, kart, wheel and Treat Bag models are built by two scripts, with +Z forward and Y up. Run
`python tools/tour_models.py` from the repository root, with NumPy and Pillow installed, to rebuild
the GLBs and their pictures. Reopen the project, or run Godot with `--import`, afterwards.

- `tools/tour_models.py` makes the shapes. `cats` holds each cat's colours (coat, markings, bib, eyes,
  team colour) and the last loop builds each kart from its body and trim colour. `slab()` is a block
  with soft edges, `ball()`, `tube()` and `ring()` are what they say, and `plate()` sticks a decal on a
  surface. `sides()` does that for the front (`f`), back (`b`), left (`l`) and right (`r`) of a body.
  The team colour shows on the scarf, strap, headphones or bow.
- `tools/racer_paint.py` paints. `paint_cat()` draws a cat's head on `models/skin-<cat>.png`: coat,
  markings, eyes, mouth and blush. `FACES` sets each cat's expression, with a comment for every
  field. `paint_decals()` draws the 16 kart decals (paw, fish, label, hubcap and so on) on
  `models/decals.png`, one square each, in the order of `DECALS`.

A detail that only needs to be drawn on belongs in the pictures, not in the shapes. In a mesh, a UV of
-1 means plain vertex colour; anything else is a place on the picture. The colours in `decals.png` are
already multiplied by their opacity, so its import settings keep it lossless with Fix Alpha Border off.
`toy.gdshader` draws colour and picture, and `toy_rim.gdshader` the soft outline in a deep shade of
the same colour. The Tail node's first UV coordinate goes from hip to tip and controls how far the fur
and outline move in `swish.gdshaderinc`. The seat is fitted to the driver without the tail.
Edges on screen are smoothed by `anti_aliasing/quality/msaa_3d` in `project.godot` (1 is 2x).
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
