# Nardy Racing

Multiplayer cat kart racer for the phone browser. Design: [GDD.md](GDD.md).

**Status:** milestone 1 of 6 — one kart (Nardy in his Cardboard Box) drives,
drifts and boosts around Kitchen Counter Circuit. No laps, bots, multiplayer
or items yet.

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

Drift sparks turn blue, then orange, as the boost charges.

## Files

| File | What it holds |
|---|---|
| `src/config.js` | Every tuning number, each with a comment. Change feel here. |
| `src/track.js` | Turns the track's corner points into samples; finds a kart's place on the track. |
| `src/kart.js` | Kart physics: steering, speed, drift, boosts, off-road, walls. |
| `src/input.js` | Touch and keyboard input merged into one object. |
| `src/main.js` | 3D scene, placeholder Nardy model, camera, game loop. |
| `test/kart.test.js` | Checks an autopilot can lap the track, drift boosts pay out, walls hold. |
