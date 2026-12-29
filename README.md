# Nardy Racing

Multiplayer cat kart racer for the phone browser. Design: [GDD.md](GDD.md).

The [Godot edition](godot/README.md) is the main game. Grand Tour rebuilds all twelve courses,
the eight drivers and the six karts. Open `godot/project.godot` and press F5 to try it.
The original Three.js game remains playable under `/classic/`. Its setup, tuning and asset notes follow below.

## Play it online (GitHub Pages)

`.github/workflows/pages.yml` publishes both versions on pushes to the configured release branches.
It runs every test first and publishes nothing if one fails.

- `https://smoketsu.github.io/Racing-Game/` — the Godot version
- `https://smoketsu.github.io/Racing-Game/classic/` — the original web version

One-time setup: on GitHub, open the repository's Settings > Pages and set Source to
"GitHub Actions". Pages only serves files, so solo races and the Godot version's
Wi-Fi rooms work there, but online friend rooms need a game server running somewhere
else (see "Multiplayer" below and in `godot/README.md`); the Godot version uses the one
named in `GAME_SERVER` in `godot/scripts/config.gd`, and hides online rooms while that is empty.

## Classic edition status

Playable start to finish:

- The menu shows your chosen cat and kart idling on the start line of the chosen
  track, live, beside the choices; hazards show as red dots on the minimap.
- Menu: pick a name, one of 8 cats, one of 6 karts (each with different Speed /
  Acceleration / Handling) and one of 12 tracks (Kitchen, Living Room, Cat Cafe, The Vet, Bathtub, Bedroom,
  Backyard, Laundry Room, Attic, Pet Store, Alley, Grooming Salon).
- Solo race against seven bot cats, or a friend room for up to 8 players with
  bots filling the empty seats.
- 3-lap races with a starting grid, countdown, live position, minimap, jumps,
  Treat Bags, all eight items, results and Race again.
- Synthesised sound and music: a looping tune in a different key per track that
  speeds up on the final lap, engine purr, drift screech, countdown, boost,
  hits, items, jumps and landings, falls, spring pads, lap chimes and finish.
- Lap and FINAL LAP! banners, a camera jolt on hits and landings, a white flash
  when you are put back after a fall, and a gradient sky.

- Every track is built as its room (see "Rooms" below): walls, floor, furniture,
  and where it fits a raised surface such as the kitchen counter, the bed or the
  rim of the bathtub. Each also has its own layout, road surface and hazard
  (see "Track hazards").
- Generated 3D models for every cat, kart, item and two themed trackside props
  per track (see "Models" below). Simple shapes show until a model has loaded.

## Run

```
npm install
npm start       # builds the game and starts the server on http://localhost:3000
npm test        # physics, race rules, items and multiplayer sync checks
npm run dev     # solo-only development server with live reload (no multiplayer)
```

## CrazyGames version

`python3 tools/portal/build.py` makes `build/crazygames/nardy-racing-crazygames.zip`, ready to upload at
[developer.crazygames.com](https://developer.crazygames.com/). It needs Godot 4.4.1 with the web export templates.
To try it, serve `build/crazygames/site` over HTTP and open it on localhost.

| File | What |
|---|---|
| `tools/portal/build.py` | Exports the game, adds the page below, shrinks scenery textures, leaves out unused scenery and gzips the big files. It fails above 20 MB, the most CrazyGames allows for a place on its phone home page. |
| `tools/portal/crazygames.html` | Loads the CrazyGames SDK and defines `window.nardyPortal`, which the game talks to. |
| `tools/portal/loading.jpg` | The picture shown while the game downloads. |
| `tools/portal/capture.gd` | Films computer-driven races for covers and preview videos. |
| `godot/scripts/portal.gd` | The game's side. Without `window.nardyPortal`, as on GitHub Pages, it does nothing. |

On CrazyGames, a new player starts in a kitchen race instead of the menu, Wi-Fi rooms are hidden, saves are copied to the
player's CrazyGames account, and an advert may show between races, never during one. CrazyGames keeps adverts off
until it promotes the game from its trial ("Basic Launch") to a full launch.

## Multiplayer hosting

Multiplayer needs `server.js` running somewhere your friends' phones can reach.
It is one Node.js process that serves the game page and runs the rooms over
WebSockets on the same port.

- Any host that runs Node.js and allows WebSockets works (Render, Railway,
  Fly.io, a home machine). Build command `npm install && npm run build`, start
  command `node server.js`. The `PORT` environment variable sets the port.
- Cloudflare: this server does not run on Cloudflare Workers as written. The
  simplest Cloudflare route is a Cloudflare Tunnel pointing at a machine running
  `npm start`. Moving the rooms to Workers + Durable Objects is possible because
  the race rules in `src/race.js` have no Node-specific code, but it is not done.
- To play: one person taps Create room and shares the 4-letter code. Friends
  type it and tap Join room, or open `https://your-host/?room=CODE`.

How it stays in sync: each phone simulates its own kart and reports it 20 times
a second. The server simulates the bots, owns the countdown, items, positions
and finishing order, and sends the whole race to every phone 15 times a second.
Positions are trusted as sent, so this is for friend rooms, not public play.

## Controls

| | Phone (landscape) | Keyboard |
|---|---|---|
| Steer | Touch anywhere on the left half and slide the thumb left or right; the further you slide, the harder it turns (full lock at `STEER_REACH` pixels) | A / D or arrow keys |
| Drift | DRIFT button, held while steering; release for a boost | Space |
| Brake / reverse | BRAKE button | S or Down |
| Use item | Item button (shows the held item) | E or Shift |

Drift sparks turn blue, then orange, as the boost charges.

## Files

| File | What it holds |
|---|---|
| `src/config.js` | Every tuning number, track, cat, kart and item, each with a comment. Change feel here. |
| `src/track.js` | Turns a track's corner points into samples; finds a kart's place on the track. |
| `src/kart.js` | Kart physics: steering, speed, drift, boosts, jumps, off-road, walls. |
| `src/race.js` | Race rules: grid, countdown, laps, positions, bots, bumping, catch-up, items, and multiplayer snapshots. Runs in the browser and on the server. |
| `src/input.js` | Touch and keyboard input merged into one object. |
| `src/net.js` | The phone's WebSocket connection to the server. |
| `src/sound.js` | Synthesised engine and sound effects. |
| `src/main.js` | Menu, lobby and results screens, 3D scene, HUD, minimap, game loop. |
| `tools/models.mjs` | Generates the 3D models with Tripo and shrinks them into `public/models/`. Not part of the game. |
| `public/models/` | The game's 3D models, one small `.glb` file each. |
| `server.js` | Game server: serves the built game and runs the rooms. |
| `test/kart.test.js` | Checks laps and a full bot race on every track, scenery placement, branches, hills and banking, set pieces, the hazard rules, drift boosts, walls, jumps, items, kart stats, a full 8-kart race, and that a phone following the server sees the same race. |

## Rooms

Each track is built as the place it is named after, not a road with props:

| Track | The place |
|---|---|
| Kitchen Counter | On a butcher-block counter high above a checkered floor, with a backsplash, wall cupboards, a fridge, a kettle and a tap over the sink jump |
| Living Room | On the floorboards round a rug, under the coffee table, between the sofa, TV, bookshelf and armchair |
| Cat Cafe | Under the cafe tables and between the chairs, past the serving counter and espresso machine |
| The Vet | A clinic floor, under steel examination tables, with a reception desk, medicine cabinets and doors |
| Bathtub Bend | Round the rim of a filled bathtub with ducks floating in it, a tap, and a toilet and bath mat on the floor below |
| Bedroom | On a patchwork quilt on top of the bed, with pillows, a teddy and headboard; nightstand, wardrobe and slippers below |
| Backyard | A mown lawn inside a wooden fence, with trees, a dog house and a shed |
| Laundry Room | A tiled floor with a row of washers and dryers, an ironing board and a washing line of socks overhead |
| Attic | Bare floorboards under a sloping roof, with stacked boxes, a trunk and a rocking horse |
| Pet Store | Aisles between stocked shelf units, fish tanks along the back wall, a cat tree and a bird cage |
| Alley Cat Alley | Cobbles between tall brick buildings with lit windows, dumpsters and street lamps |
| Grooming Salon | Checkered floor, dressing tables with mirrors, salon chair, pet tub, and grooming tables over the road |

Some scenery moves: the bathtub ducks bob and drift round, the laundry socks
swing on their line, the rocking horse rocks, trees sway, and the hoops over
the jumps pulse. Any piece can be given `bob`, `spin` or `sway`.

A room is two entries per track in `TRACKS` in `src/config.js`: `room` (floor and
wall patterns, how far out the walls stand, whether the track is raised on top
of something, a sunken pool) and `scenery` (furniture models, plain blocks, and
tables the road runs under, each placed by hand). Every field is documented
there. Open the game with `#view-<track id>` on the address (for example
`#view-kitchen`) to see a whole room from above. A test checks that no piece of
scenery stands on a road, outside its room, or off the edge of a raised top.

## Shortcuts and alternate routes

Every track has branches: roads that leave the main loop and rejoin it further on.

- A **shortcut** is shorter than the main road but only 14 m wide (the main road is
  24 to 34 m), so it is easy to clip a wall. Several skip a hazard or a jump: the
  bathtub's two cross the water on a narrow bridge past the soap slicks, and the
  kitchen's cuts past a stove burner.
- An **alternate route** is full width and a little longer, with a Treat Strip
  half way along.

- A **skyway** is a second level. A pink spring pad in the run-off beside the road
  throws you up onto a narrow elevated road, which can cross over the main
  track and has a Treat Strip on it; at its end you drop back down onto the
  main road. Each one is a shelf of its room, on legs, with that track's props
  standing along it: a wall shelf (Kitchen), a bookshelf plank (Living Room),
  a serving shelf (Cat Cafe), an instrument counter (The Vet), a towel shelf over the water (Bathtub), a
  headboard shelf (Bedroom), the top of a fence (Backyard), a shelf over the machines (Laundry Room), a roof beam (Attic), a shop shelf (Pet
  Store), a fire escape (Alley) and a glass shelf (Salon). On the Living Room,
  Bathtub, Bedroom and Pet Store it took the place of a shortcut or alternate
  lane. Written as `skyway(from, to, side)` in `TRACKS`; `colors.shelf` and
  the `SKY_*` and `SHELF_*` numbers set its look, height, pad and guard rails.
  The road underneath can never reach the elevated part: the game tracks which
  level each kart is on.

Bots take about half the branches, differently each lap. Branches are one line
each in `TRACKS` in `src/config.js` (`shortcut(from, to)` and
`alternate(from, to, via)`, positions given as fractions of a lap), and tests
check that each is a separate road, stays inside its room, misses the
furniture, and that shortcuts really are shorter.

**Map size.** Every track is written at its original size and enlarged by
`MAP_SCALE` (1.3) in `src/config.js`. Speeds, accelerations and road widths
were raised by about the same factor so driving feels the same; change them
together.

## Kart animation and effects

- **Wheels** roll with the kart's speed, and the front pair turns with the steering.
- **Drifting** swings the kart's tail out, pours smoke from the rear tyres (white,
  then blue and orange as the Purr Boost charges) and leaves tyre marks on the road.
- **Dust** in the track's ground colour kicks up off-road, **exhaust puffs** trail a
  boost, and a kart **squashes** and throws up a ring of dust when it lands a jump.
- **The cats** lean and look into turns, lean back under boost, flail when spun
  out, and after the finish bounce for joy on the podium places or droop.
- **The finish:** the camera swings round to circle your kart with confetti
  before the standings appear.
- **HUD:** a big position readout (gold, silver, bronze) that pops when your
  place changes, and a collected item's icon spins before it settles.
- All of it is tuned by the `WHEEL_*`, `DRIFT_YAW`, `LAND_SQUASH`, `PUFF_*` and
  `SKID_*` numbers in `src/config.js`. Puffs and tyre marks are each drawn as one
  batch and capped in number, to stay cheap on phones.

## Set pieces

- **Jumps over gaps.** The road climbs a steep 10 m to each ramp, and the road
  after it is missing for about 45 m: a pit down to the floor, coloured per
  track, with a hoop over the middle to fly through. Clear it and you get a
  short landing boost. Fall short and you are put back on the road before the
  jump, dropping in already at speed; that second attempt is carried over the
  gap, so nobody gets stuck. Ramps and gaps span the road from wall to wall.
  The numbers are `JUMP_*`, `RAMP_HEIGHT`, `WATER_SAMPLES`, `LAND_BOOST_TIME`
  and `RESPAWN_*` in `src/config.js`.
- **Driving through the room.** Roads run under furniture: the sofa and coffee
  table (Living Room), cafe and grooming tables, exam tables and a pet carrier
  stand (Vet), a bread board with the toaster (Kitchen), a bath caddy, a
  breakfast tray with teddy (Bedroom), garden benches (Backyard), roof beams
  (Attic), a second washing line (Laundry) and sale banners (Pet Store).
- **Tunnels.** Each track has one, themed by colour: a cereal box (Kitchen), a
  cardboard box (Living Room, Attic), under the counter (Cat Cafe), a pet
  carrier (The Vet), a rolled towel (Bathtub), under the blanket (Bedroom), a
  hollow log (Backyard), an air duct (Laundry), a see-through hamster tube
  round a hairpin (Pet Store), a drain pipe (Alley) and a hood dryer (Salon).
  They are one line per track (`tunnels` in `TRACKS`, `src/config.js`).

## Hills and banking

- **Hills.** Each track has a `hills` line in `TRACKS` (`src/config.js`): the road's
  height at a few points round the lap, with smooth rises and falls between
  them. Climbs lower top speed a little and descents raise it (`SLOPE_SPEED`).
- **Banking.** Tight turns are banked automatically, outside edge up, like an
  oval speedway. On a banked turn steering keeps its bite at top speed, so the
  turn can be held flat out without a drift. How tight a turn must be, how
  steep the banking gets and how much it helps are `BANK_FROM`, `BANK_FULL`,
  `BANK_MAX` and `BANK_GRIP` in `src/config.js`.
- Karts tilt with the road and the camera rides up and down with it.
- Wherever a road is above the floor, the ground slopes up to meet it over
  `BERM_WIDTH` metres (less where another road is close), so raised roads and
  shortcuts read as hills, not floating slabs.

## Track hazards

| Track | Hazard | What it does |
|---|---|---|
| Kitchen Counter | Stove burners that glow on and off | A hot one makes the cat jump and slows it |
| Living Room | Robot vacuums driving against the traffic | Spin out |
| Cat Cafe | Spilled coffee puddles | Almost no grip for a moment |
| The Vet | Syringes sliding across the corridor | Drowsy: slowed |
| Bathtub Bend | Soap slicks | Low grip for a long stretch |
| Bedroom | Pillows | Thrown high into the air |
| Backyard | Sprinklers that switch on and off | Wet road: slippery and slow |
| Laundry Room | Tumble dryer vents | A steady wind pushes karts across the road |
| Attic | Cobwebs | Slowed |
| Pet Store | Escaped hamster balls rolling along the aisles | Spin out |
| Alley Cat Alley | Rats darting across | Spin out |
| Grooming Salon | Hair dryers puffing on and off | Blasted sideways |

All of them are built from two pieces, set per track in `TRACKS` in
`src/config.js`: a **mover** (an object on the road that can sit still, travel
round the lap or swing from side to side) and a **zone** (a stretch of road
that changes grip, top speed or pushes sideways, optionally blinking on and
off). Hazard positions depend only on the race clock, so every phone in a
multiplayer race sees them in the same place without extra network traffic.
Bots swerve round moving hazards that are close ahead, but drive straight through zones.

## Models

`public/models/<id>.glb` holds one model per cat (`cat-<id>`), kart
(`kart-<id>`) and prop (`prop-<id>`). The ids match `CATS`, `KARTS` and each
track's `props` list in `src/config.js`. A missing file is not an error: the
game keeps the placeholder shape.

To make or remake models you need a Tripo API key (each model costs about
$0.20):

```
TRIPO_API_KEY=... node tools/models.mjs            # every model that has no file yet
TRIPO_API_KEY=... node tools/models.mjs cat-nardy  # just these, replacing the files
```

The prompts are the `MODELS` list at the top of that script. Open the game with
`#models` on the end of the address to see every model on a grid, each with a
red cone at its front. If one faces the wrong way, give it a turn in
`MODEL_YAW` in `src/config.js`.

## What is left

- From the design doc and not built: meows,
  rejoining a race after a disconnect, bots that avoid zone hazards (they swerve round moving ones), and jumps or hazards on the branches.
