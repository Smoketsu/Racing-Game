// Run with: npm test
import test from 'node:test';
import assert from 'node:assert/strict';
import * as C from '../src/config.js';
import { buildTrack, locate } from '../src/track.js';
import { createKart, stepKart } from '../src/kart.js';
import { createRace, stepRace, botInput, hit, useItem, rollItem } from '../src/race.js';

const track = buildTrack(C.TRACK);
const DT = 1 / 60; // simulated frame time (s)
const idle = { steer: 0, brake: false, drift: false }; // no buttons pressed

test('track samples sit on the centre line', () => {
  const s = track.samples[100];
  const loc = locate(track, s.x, s.z, null);
  assert.equal(loc.index, 100);
  assert.ok(Math.abs(loc.lateral) < 1e-6);
});

test('the bot driver can lap the track alone without hitting the wall', () => {
  const k = Object.assign(createKart(track), { lane: 0 }); // lane 0 = aim for the centre line
  const n = track.samples.length;
  let seconds = 0, lapped = false, maxLateral = 0;
  while (seconds < 90 && !lapped) {
    const before = k.trackIndex;
    stepKart(k, botInput(k, track), track, DT);
    lapped = before > n * 0.9 && k.trackIndex < n * 0.1;
    maxLateral = Math.max(maxLateral, Math.abs(k.lateral));
    seconds += DT;
  }
  assert.ok(lapped, 'completed a lap');
  assert.ok(maxLateral < track.width / 2 + C.OFFROAD_MARGIN, 'stayed off the wall');
  console.log(`lap: ${track.length.toFixed(0)} m in ${seconds.toFixed(1)} s, max distance from centre ${maxLateral.toFixed(1)} m`);
});

test('a long drift pays out the level 2 Purr Boost on release', () => {
  const wide = buildTrack({ ...C.TRACK, width: 200 }); // room to circle without touching a wall
  const k = createKart(wide);
  k.speed = C.MAX_SPEED;
  const held = { steer: 1, brake: false, drift: true };
  for (let t = 0; t < C.DRIFT_CHARGE_TIMES[1] + 0.1; t += DT) stepKart(k, held, wide, DT);
  assert.equal(k.driftDir, 1);
  k.boostTime = 0; // ignore any Treat Strip crossed on the way
  stepKart(k, idle, wide, DT);
  assert.equal(k.driftDir, 0);
  assert.ok(Math.abs(k.boostTime - (C.PURR_BOOST_TIME[1] - DT)) < 1e-9);
});

test('a Treat Strip only boosts karts that drive over it', () => {
  const pad = track.pads[0];
  const s = track.samples[pad.index + 1]; // a track sample inside the strip
  const boostAt = (lateral) => { // boost time after one step at this distance from the centre line
    const k = createKart(track);
    Object.assign(k, { x: s.x + s.nx * lateral, z: s.z + s.nz * lateral, trackIndex: pad.index });
    stepKart(k, idle, track, DT);
    return k.boostTime;
  };
  assert.equal(boostAt(pad.offset), C.PAD_BOOST_TIME);
  assert.equal(boostAt(-pad.offset), 0);
});

test('off-road caps speed and the wall holds the kart in', () => {
  const k = createKart(track);
  k.heading += Math.PI / 2; // drive straight at the wall
  for (let t = 0; t < 5; t += DT) stepKart(k, idle, track, DT);
  assert.ok(k.offroad);
  assert.ok(Math.abs(k.lateral) <= track.width / 2 + C.OFFROAD_MARGIN + 1e-6);
  assert.ok(k.speed <= C.WALL_SPEED_CAP);
});

test('a full race: countdown holds the grid, every kart finishes, places are consistent', () => {
  const race = createRace(track);
  const start = race.karts.map((k) => k.x);
  for (let t = 0; t < C.COUNTDOWN_TIME - 0.1; t += DT) stepRace(race, idle, DT);
  assert.equal(race.phase, 'countdown');
  assert.equal(race.karts[0].place, 8, 'the player starts last');
  assert.deepEqual(race.karts.map((k) => k.x), start, 'nobody moves during the countdown');

  race.karts[0].bot = true; // let the computer drive the player's kart for this test
  let wallTime = 0; // total kart-seconds spent against the wall
  const limit = track.width / 2 + C.OFFROAD_MARGIN;
  for (let t = 0; t < 400 && race.karts.some((k) => k.finishTime == null); t += DT) {
    stepRace(race, idle, DT);
    for (const k of race.karts) if (Math.abs(k.lateral) > limit - 0.01) wallTime += DT;
  }
  assert.ok(race.karts.every((k) => k.finishTime != null), 'all karts finished');
  assert.equal(race.phase, 'finished');
  assert.deepEqual(race.order.map((k) => k.place), [1, 2, 3, 4, 5, 6, 7, 8]);
  const times = race.order.map((k) => k.finishTime);
  assert.deepEqual(times, [...times].sort((a, b) => a - b), 'order matches finish times');
  assert.ok(wallTime < 20, `bots mostly stay off the wall, even with items flying (${wallTime.toFixed(1)} kart-seconds)`);
  console.log(race.order.map((k) => `${k.place}. ${k.name} ${k.finishTime.toFixed(1)}s`).join(', ') + ` | wall ${wallTime.toFixed(1)}s`);
});

test('a ramp launches a fast kart clear of the water, and a slow kart lands in it', () => {
  const n = track.samples.length;
  const jump = track.jumps[0];
  const landing = (speed) => { // drives over the ramp at this speed; returns where it lands, in samples past the ramp start
    const k = createKart(track, (jump - 3 + n) % n);
    k.speed = speed;
    let flew = false;
    for (let t = 0; t < 5; t += DT) {
      stepKart(k, idle, track, DT);
      if (k.y > 0) flew = true;
      else if (flew) break;
    }
    assert.ok(flew, 'left the ground');
    return (k.trackIndex - jump + n) % n;
  };
  assert.ok(landing(C.MAX_SPEED) >= C.RAMP_SAMPLES + C.WATER_SAMPLES, 'top speed clears the water');
  assert.ok(landing(C.MAX_SPEED * 0.5) < C.RAMP_SAMPLES + C.WATER_SAMPLES, 'half speed falls short');
});

test('items: a shield blocks one hit, a hairball spins out the kart behind, strong items go to the back', () => {
  const race = createRace(track);
  race.phase = 'racing';
  const [a, b] = race.karts;

  a.shieldTime = C.SHIELD_TIME;
  hit(a, 'stun');
  assert.equal(a.stunTime, 0, 'shield absorbed the hit');
  assert.equal(a.shieldTime, 0, 'and was used up');
  hit(a, 'stun');
  assert.equal(a.stunTime, C.HIT_STUN_TIME);

  // b drops a hairball, a is placed just behind it and drives into it.
  a.stunTime = 0;
  b.item = 'hairball';
  useItem(race, b);
  assert.equal(race.objects.length, 1);
  const trap = race.objects[0];
  Object.assign(a, { x: trap.x, z: trap.z, trackIndex: b.trackIndex });
  stepRace(race, idle, DT);
  assert.ok(a.stunTime > 0, 'hairball spun out the kart');
  assert.equal(race.objects.length, 0, 'and was used up');

  for (let i = 0; i < 200; i++) {
    assert.notEqual(rollItem(1, 8), 'zoomies', 'first place never gets Zoomies');
    assert.ok(!['hairball', 'cucumber'].includes(rollItem(8, 8)), 'last place never gets a trap');
  }
});
