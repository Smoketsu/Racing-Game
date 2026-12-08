# Nardy Racing

Multiplayer cat kart racer for the phone browser. Design: [GDD.md](GDD.md).

## Status

Playable start to finish:

- Menu: pick a name, one of 8 cats, one of 6 karts (each with different Speed /
  Acceleration / Handling) and one of 12 tracks (Kitchen, Living Room, Cat Cafe, The Vet, Bathtub, Bedroom,
  Backyard, Laundry Room, Attic, Pet Store, Alley, Grooming Salon).
- Solo race against seven bot cats, or a friend room for up to 8 players with
  bots filling the empty seats.
- 3-lap races with a starting grid, countdown, live position, minimap, jumps,
  Treat Bags, all eight items, results and Race again.
- Synthesised sound: engine purr, countdown, boost, hits, items, finish.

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
| Steer | Left thumb on the left half of the screen | A / D or arrow keys |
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
| `test/kart.test.js` | Checks laps and a full bot race on every track, scenery placement, the hazard rules, drift boosts, walls, jumps, items, kart stats, a full 8-kart race, and that a phone following the server sees the same race. |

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

A room is two entries per track in `TRACKS` in `src/config.js`: `room` (floor and
wall patterns, how far out the walls stand, whether the track is raised on top
of something, a sunken pool) and `scenery` (furniture models, plain blocks, and
tables the road runs under, each placed by hand). Every field is documented
there. Open the game with `#view-<track id>` on the address (for example
`#view-kitchen`) to see a whole room from above. A test checks that no piece of
scenery stands on a road, outside its room, or off the edge of a raised top.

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
Bots do not avoid hazards.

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

- From the design doc and not built: music, meows,
  rejoining a race after a disconnect, hills (every track is flat), bots that
  dodge hazards, and hazards on the minimap.
