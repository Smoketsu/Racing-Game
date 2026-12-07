// Race rules: starting grid, countdown, laps, positions, bot drivers, bumping.
// Plain data and maths only, so it runs in tests and later on the server.
import * as C from './config.js';
import { createKart, stepKart } from './kart.js';

// Creates a race. Returns:
//   track     - the track being raced
//   karts     - all karts; karts[0] is the player. Each kart (see kart.js) also gets:
//                 name       - driver name shown in the results
//                 bot        - true if the computer drives it
//                 lane       - where a bot likes to drive, metres left of the centre line
//                 skill      - the driver's share of full top speed (0-1)
//                 progress   - track samples covered since the start line; negative on the grid
//                 finishTime - race time when it finished (s), or null while still racing
//                 place      - current position, 1 = first
//   order     - the same karts sorted first to last
//   phase     - 'countdown', then 'racing', then 'finished' once the player finishes
//   countdown - seconds left before the start
//   time      - seconds since the start
export function createRace(track) {
  const n = track.samples.length;
  const karts = C.DRIVERS.map((driver, i) => {
    const row = C.DRIVERS.length - 1 - i; // the player (i = 0) starts on the back row
    const index = n - C.GRID_FIRST_ROW - Math.floor(row / 2) * C.GRID_ROW_GAP; // grid slot, as a track sample
    const side = row % 2 ? 1 : -1; // alternate left and right of the centre line
    const lane = ((i * 3) % C.DRIVERS.length / (C.DRIVERS.length - 1) - 0.5) * 2 * C.BOT_LANE_SPREAD;
    return Object.assign(createKart(track, index, side * C.GRID_SIDE_OFFSET), {
      name: driver.name, bot: i > 0, lane: i ? lane : 0, skill: i ? driver.skill : 1,
      progress: index - n, finishTime: null, place: row + 1,
    });
  });
  return { track, karts, order: [...karts], phase: 'countdown', countdown: C.COUNTDOWN_TIME, time: 0 };
}

// Steering for a computer-driven kart: aim at a point further along its lane,
// and drift when the turn needed is sharp. Returns the same shape as player input.
export function botInput(k, track) {
  const s = track.samples[(k.trackIndex + C.BOT_LOOK_AHEAD) % track.samples.length]; // sample being aimed at
  let diff = Math.atan2(s.x + s.nx * k.lane - k.x, s.z + s.nz * k.lane - k.z) - k.heading; // heading error (rad)
  diff = Math.atan2(Math.sin(diff), Math.cos(diff)); // wrapped to -pi..pi
  const steer = Math.max(-1, Math.min(1, -diff * C.BOT_STEER_GAIN));
  // Keep an existing drift while still turning the same way; start one for a sharp turn.
  const drift = k.driftDir ? Math.sign(steer) === k.driftDir : Math.abs(diff) > C.BOT_DRIFT_ANGLE;
  return { steer, brake: false, drift };
}

// Advances the whole race by dt seconds. playerInput drives karts[0] until it finishes.
export function stepRace(race, playerInput, dt) {
  const { track, karts } = race;
  const n = track.samples.length;
  if (race.phase === 'countdown') {
    race.countdown -= dt;
    if (race.countdown <= 0) race.phase = 'racing';
    return;
  }
  race.time += dt;

  for (const k of karts) {
    // Catch-up: the further back a kart is, the higher its top speed.
    k.speedMult = k.skill + C.CATCHUP_MAX * (k.place - 1) / (karts.length - 1);
    const before = k.trackIndex;
    stepKart(k, k.bot || k.finishTime != null ? botInput(k, track) : playerInput, track, dt);
    let moved = k.trackIndex - before; // samples advanced this step; negative when going backwards
    if (moved > n / 2) moved -= n; // crossed the start line backwards
    if (moved < -n / 2) moved += n; // crossed the start line forwards
    k.progress += moved;
    if (k.finishTime == null && k.progress >= C.LAPS * n) k.finishTime = race.time;
  }

  // Bumping: karts that overlap are pushed apart equally.
  for (let i = 0; i < karts.length; i++) {
    for (let j = i + 1; j < karts.length; j++) {
      const a = karts[i], b = karts[j];
      const dx = b.x - a.x, dz = b.z - a.z, dist = Math.hypot(dx, dz);
      if (dist >= 2 * C.KART_RADIUS || dist === 0) continue;
      const push = (2 * C.KART_RADIUS - dist) / 2 / dist; // each kart's share of the overlap, as a fraction of dist
      a.x -= dx * push; a.z -= dz * push;
      b.x += dx * push; b.z += dz * push;
    }
  }

  // Positions: finishers by time, then everyone else by distance covered.
  race.order = [...karts].sort((a, b) => (a.finishTime ?? Infinity) - (b.finishTime ?? Infinity) || b.progress - a.progress);
  race.order.forEach((k, i) => { k.place = i + 1; });
  if (karts[0].finishTime != null) race.phase = 'finished';
}
