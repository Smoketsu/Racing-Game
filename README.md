# Nardy Racing

Multiplayer cat kart racer for the phone browser. Design: [GDD.md](GDD.md).

## Status

Playable start to finish:

- Menu: pick a name, one of 8 cats, one of 6 karts (each with different Speed /
  Acceleration / Handling) and one of 2 tracks.
- Solo race against seven bot cats, or a friend room for up to 8 players with
  bots filling the empty seats.
- 3-lap races with a starting grid, countdown, live position, minimap, jumps,
  Treat Bags, all eight items, results and Race again.
- Synthesised sound: engine purr, countdown, boost, hits, items, finish.

Not done: real 3D models. Cats and karts are still simple placeholder shapes
(see "What is left" below).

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
| `server.js` | Game server: serves the built game and runs the rooms. |
| `test/kart.test.js` | Checks laps on both tracks, drift boosts, walls, jumps, items, kart stats, a full 8-kart race, and that a phone following the server sees the same race. |

## What is left

- **Real 3D models** for the cats and karts. The plan was to generate them, but
  the model service's documentation could not be reached from the build
  environment, so its current API is unknown. `makeKart` in `src/main.js` is the
  one function to change when models exist.
- From the design doc and not built: music, meows, the robot vacuum and burner
  hazards, rejoining a race after a disconnect, tracks 3 and 4.
