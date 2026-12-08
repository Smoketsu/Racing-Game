// Arcade kart physics. Plain data and maths only, so it runs in tests.
import * as C from './config.js';
import { locate } from './track.js';

// A kart is a plain object:
//   x, z       - position on the ground plane (m)
//   heading    - direction faced (rad); forward is (sin heading, cos heading)
//   travel     - direction the kart is actually moving (rad); lags behind heading, which is the slide
//   speed      - signed forward speed (m/s); negative when reversing
//   steer      - smoothed steering, -1 (full left) to +1 (full right)
//   driftDir   - 0 when not drifting, -1 drifting left, +1 drifting right
//   driftTime  - how long the current drift has been held (s)
//   boostTime  - boost time remaining (s)
//   trackIndex - nearest track sample, also used as the next search hint
//   lateral    - signed distance from the track centre line (m, + is left)
//   offroad    - true while outside the road width
//   y, vy      - height above the ground (m) and upward speed (m/s); both 0 when driving
//   speedMult  - this kart's top-speed multiplier (kart stats, driver skill, catch-up, item effects); 1 = normal
//   accelMult  - acceleration multiplier from the kart's Accel stat; 1 = normal
//   turnMult   - turn-rate multiplier from the kart's Handling stat; 1 = normal
//   gripMult   - grip multiplier set by the race each step (soap, puddles); 1 = normal
//   branch     - which shortcut or alternate route the kart is on (index into track.branches), or -1 on the main loop
//   branchAt   - on a branch, the nearest branch sample
//   surface    - height of the road under the kart at the last step (m), to notice it rising or dropping away
//   rescued    - true from being put back after falling into a gap until it has landed beyond one
//   ramped     - true while in the air from a jump ramp, so a clean landing can be rewarded
//   grade      - gradient of the road under the kart (rise per metre forward)
//   bank       - how banked the road under the kart is, as a share of BANK_MAX (0-1)
// index and lateral place it on the track: which sample, and metres left of the centre line.
export function createKart(track, index = 0, lateral = 0) {
  const s = track.samples[index];
  return {
    x: s.x + s.nx * lateral, z: s.z + s.nz * lateral, heading: Math.atan2(s.tx, s.tz), travel: Math.atan2(s.tx, s.tz), speed: 0, steer: 0,
    driftDir: 0, driftTime: 0, boostTime: 0, trackIndex: index, lateral, offroad: false, y: 0, vy: 0, speedMult: 1, accelMult: 1, turnMult: 1, gripMult: 1, branch: -1, branchAt: 0, grade: 0, bank: 0, ramped: false, rescued: false,
  };
}

// Purr Boost level earned by a drift held for driftTime seconds: 0, 1 or 2.
export function chargeLevel(driftTime) {
  return C.DRIFT_CHARGE_TIMES.filter((t) => driftTime >= t).length;
}

// Advances one kart by dt seconds.
//   input - { steer: -1..1 (+ is right), brake: bool, drift: bool }
export function stepKart(k, input, track, dt) {
  const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));
  k.steer += clamp(input.steer - k.steer, -C.STEER_RESPONSE * dt, C.STEER_RESPONSE * dt);

  // Drift: starts when Drift is held while steering, pays out a boost on release.
  if (!k.driftDir && input.drift && Math.abs(input.steer) > 0.1 && k.speed > C.DRIFT_MIN_SPEED) {
    k.driftDir = Math.sign(input.steer);
    k.driftTime = 0;
  } else if (k.driftDir) {
    if (input.drift && k.speed > C.DRIFT_MIN_SPEED) {
      k.driftTime += dt;
    } else {
      const level = input.drift ? 0 : chargeLevel(k.driftTime); // no boost if the drift died from low speed
      if (level) k.boostTime = Math.max(k.boostTime, C.PURR_BOOST_TIME[level - 1]);
      k.driftDir = 0;
      k.driftTime = 0;
    }
  }

  // Turning. turn is the effective steering after drift is applied.
  const turn = k.driftDir
    ? (k.driftDir * C.DRIFT_BASE + k.steer * (1 - C.DRIFT_BASE)) * C.DRIFT_TURN_MULT
    : k.steer;
  const steerScale = clamp(k.speed / C.TURN_FULL_SPEED, -1, 1); // negative in reverse, so steering flips like a real car
  // Harder to turn the faster you go. Drifting is exempt: it is the way to corner at speed.
  const speedFade = k.driftDir ? 1
    : 1 - (1 - C.TURN_AT_TOP_SPEED) * Math.max(0, (Math.abs(k.speed) - C.TURN_FADE_FROM) / (C.MAX_SPEED - C.TURN_FADE_FROM))
      * (1 - k.bank * C.BANK_GRIP); // banking gives the steering its bite back, so a banked turn can be held without a drift
  k.heading -= turn * C.TURN_RATE * k.turnMult * steerScale * speedFade * dt;

  // Slide: the direction of travel chases the heading; slowly while drifting.
  const slip = Math.atan2(Math.sin(k.heading - k.travel), Math.cos(k.heading - k.travel)); // angle between pointing and moving, wrapped to -pi..pi
  if (k.y === 0) k.travel += slip * (1 - Math.exp(-(k.driftDir ? C.DRIFT_GRIP : C.GRIP) * k.gripMult * dt)); // no grip in the air

  // Speed. maxSpeed is the top speed allowed right now.
  const boosting = k.boostTime > 0;
  const maxSpeed = C.MAX_SPEED * k.speedMult * (boosting ? C.BOOST_SPEED_MULT : 1) * (k.offroad ? C.OFFROAD_SPEED_MULT : 1)
    * (1 - clamp(k.grade, -0.3, 0.3) * C.SLOPE_SPEED); // slower uphill, faster downhill
  if (input.brake) k.speed = Math.max(k.speed - C.BRAKE_DECEL * dt, -C.REVERSE_SPEED);
  else if (k.speed < maxSpeed) {
    // Quick off the line, then a long climb: acceleration shrinks as speed nears the top.
    const accel = boosting ? C.BOOST_ACCEL : C.ACCEL * k.accelMult * Math.max(C.ACCEL_MIN_SHARE, 1 - k.speed / maxSpeed);
    k.speed = Math.min(k.speed + accel * dt, maxSpeed);
  }
  else k.speed = Math.max(k.speed - C.DRAG_DECEL * dt, maxSpeed);
  k.boostTime = Math.max(0, k.boostTime - dt);

  k.x += Math.sin(k.travel) * k.speed * dt;
  k.z += Math.cos(k.travel) * k.speed * dt;

  // Where are we on the track?
  const loc = locate(track, k.x, k.z, k.trackIndex, k.branch);
  k.trackIndex = loc.index;
  k.lateral = loc.lateral;
  k.branch = loc.branch ? track.branches.indexOf(loc.branch) : -1;
  k.branchAt = loc.at ?? 0;
  // Keep the kart's real height when the surface under it changes: a kart in the air is measured from the
  // new surface, and a kart whose road drops away (the end of a skyway) is left in the air to fall.
  const surface = loc.sample.y + ((k.x - loc.sample.x) * loc.sample.tx + (k.z - loc.sample.z) * loc.sample.tz) * loc.sample.grade; // height of the road here
  const dropped = (k.surface ?? surface) - surface; // how far the surface fell since last step (negative = rose)
  // (Only for steps, such as the edge of a skyway: over gentle slopes height stays measured from the road, as jumps are tuned for.)
  if (Math.abs(dropped) > C.DROP_STEP && (k.y !== 0 || k.vy > 0)) k.y += dropped;
  else if (dropped > C.DROP_STEP) k.y = dropped;
  k.surface = surface;
  k.grade = loc.sample.grade;
  k.bank = loc.sample.bank;
  const half = (loc.branch?.width ?? track.width) / 2; // distance from centre line to the edge of the road the kart is on
  k.offroad = k.y === 0 && Math.abs(k.lateral) > half;

  // Wall: push the kart back inside and cut its speed.
  const limit = half + (loc.branch?.margin ?? C.OFFROAD_MARGIN); // distance from centre line to wall
  if (loc.sample.air || (k.rescued && k.ramped)) {
    // (Also a kart on its second try at a jump after falling in, which is carried over the gap the same way.)
    // The open air after a skyway's spring pad: nothing solid here, and the launch carries the kart along the
    // line of the road it is heading for, like being fired from a cannon, so it comes down in the middle of it.
    const pull = 1 - Math.exp(-C.SKY_GUIDE * dt);
    k.heading = k.travel = Math.atan2(loc.sample.tx, loc.sample.tz);
    k.x -= loc.sample.nx * k.lateral * pull;
    k.z -= loc.sample.nz * k.lateral * pull;
    k.lateral -= k.lateral * pull;
  } else if (Math.abs(k.lateral) > limit) {
    const s = loc.sample;
    const over = k.lateral - Math.sign(k.lateral) * limit; // how far past the wall, signed
    k.x -= s.nx * over;
    k.z -= s.nz * over;
    k.lateral -= over;
    if (k.y === 0) k.speed = clamp(k.speed, -C.WALL_SPEED_CAP, C.WALL_SPEED_CAP); // (a kart in the air is only kept inside the wall, not stopped by it)
  }

  const n = track.samples.length;
  const inZone = (start, length) => (k.trackIndex - start + n) % n < length; // is the kart within length samples after start?

  // Jumps: fly if airborne, otherwise a ramp launches the kart and the water after it slows it.
  if (k.y !== 0 || k.vy > 0) {
    // (y can be below 0 for a moment: a kart rising from a skyway's spring pad is still under the road it is heading for.)
    k.y += k.vy * dt;
    k.vy -= C.GRAVITY * dt;
    // Under an elevated road there is only something to land on where the road is actually drawn. Over the open air
    // at either end of it, or when coming at it from underneath, the kart falls on down to the ground below.
    const here = loc.sample, row = loc.branch?.samples, along = (k.x - here.x) * here.tx + (k.z - here.z) * here.tz; // (along: metres past this sample)
    const noRoad = here.high && (here.air || (along < 0 && row[loc.at - 1].air) || (along > 0 && !row[loc.at + 1].high) || k.y < -C.DROP_STEP);
    const floor = noRoad ? -loc.branch.lift : 0; // where it would land, measured from the surface height it is counted against
    if (k.y <= floor && k.vy <= 0) {
      if (noRoad) {
        // Down on the ground under the skyway: back on the lower level.
        k.branch = -1;
        k.surface -= loc.branch.lift;
      }
      k.y = k.vy = 0; // landed
      const inGap = !loc.branch && track.jumps.some((j) => inZone(j + C.RAMP_SAMPLES, C.WATER_SAMPLES));
      if (k.ramped && !inGap) k.boostTime = Math.max(k.boostTime, C.LAND_BOOST_TIME); // cleared the gap: landing boost
      if (k.ramped && !inGap) k.rescued = false;
      k.ramped = false;
    }
  } else if (loc.branch?.lift && loc.at < C.SKY_PAD_SAMPLES) {
    k.vy = C.SKY_JUMP; // a skyway's spring pad
    k.speed = Math.max(k.speed, C.SKY_LAUNCH_SPEED); // and a shove forward, so every kart clears the open air and comes down on the road
  } else if (loc.branch) {
    // Branches have no jumps: the main loop's ramps and water are somewhere else.
  } else if (track.jumps.some((j) => inZone(j, C.RAMP_SAMPLES))) { // (the ramp spans wall to wall, like the gap behind it)
    k.vy = C.JUMP_SPEED * Math.max(0, Math.min(1, k.speed / C.MAX_SPEED / C.JUMP_FULL_AT)); // slow karts barely leave the ground; anything near top speed gets the full launch, so fast karts do not overshoot the landing
    k.ramped = true;
    if (k.rescued) {
      // Second try after falling in: a full launch at a good speed whatever is slowing the kart, so nobody is stuck falling in for ever.
      k.vy = C.JUMP_SPEED;
      k.speed = Math.max(k.speed, C.MAX_SPEED * C.RESPAWN_SPEED);
    }
  } else if (track.jumps.some((j) => inZone(j + C.RAMP_SAMPLES, C.WATER_SAMPLES))) {
    // Fell into the gap: the kart is put back on the road before the jump, dropping in from above,
    // already rolling fast enough to clear it this time (but not boosting, which would make the run-up hard to steer).
    const jump = track.jumps.find((j) => inZone(j + C.RAMP_SAMPLES, C.WATER_SAMPLES));
    const back = track.samples[(jump - C.RESPAWN_BACK + n) % n];
    Object.assign(k, {
      x: back.x, z: back.z, heading: Math.atan2(back.tx, back.tz), travel: Math.atan2(back.tx, back.tz), trackIndex: (jump - C.RESPAWN_BACK + n) % n,
      lateral: 0, speed: C.MAX_SPEED * C.RESPAWN_SPEED, steer: 0, driftDir: 0, driftTime: 0, y: C.RESPAWN_DROP, vy: 0, surface: back.y, ramped: false, offroad: false, boostTime: 0, rescued: true,
    });
  }

  // Treat Strips.
  const onPad = loc.branch
    ? loc.branch.pad != null && loc.at >= loc.branch.pad && loc.at < loc.branch.pad + C.PAD_SAMPLES && Math.abs(k.lateral) < C.PAD_WIDTH / 2 // a branch's strip is on its centre line
    : track.pads.some((p) => inZone(p.index, C.PAD_SAMPLES) && Math.abs(k.lateral - p.offset) < C.PAD_WIDTH / 2);
  if (k.y === 0 && onPad) {
    k.boostTime = Math.max(k.boostTime, C.PAD_BOOST_TIME);
  }
}
