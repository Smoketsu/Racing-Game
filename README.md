# Nardy Racing

Multiplayer cat kart racer for the phone browser. Design: [GDD.md](GDD.md).

**Status:** milestones 1, 2 and 4 of 6 — a full 3-lap race on Kitchen Counter
Circuit: Nardy against seven bot cats, with a starting grid, countdown, live
position, finish results, two jumps over sink water, Treat Bags and all eight
items. Multiplayer (milestone 3) is not built yet.

## Run

```
npm install
npm run dev     # prints a Network URL; open it on a phone on the same Wi-Fi
npm test        # physics and track checks
npm run build   # static site in dist/, deployable to Cloudflare Pages
```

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
| `src/config.js` | Every tuning number, each with a comment. Change feel here. |
| `src/track.js` | Turns the track's corner points into samples; finds a kart's place on the track. |
| `src/kart.js` | Kart physics: steering, speed, drift, boosts, off-road, walls. |
| `src/race.js` | Race rules: grid, countdown, laps, positions, bot drivers, bumping, catch-up, Treat Bags and items. |
| `src/input.js` | Touch and keyboard input merged into one object. |
| `src/main.js` | 3D scene, placeholder cat karts, camera, HUD, game loop. |
| `test/kart.test.js` | Checks a kart can lap the track, drift boosts pay out, walls hold, jumps clear the water only at speed, items behave, and a full 8-kart race finishes in a consistent order. |
