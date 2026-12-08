// Run with: npm test
import test from 'node:test';
import assert from 'node:assert/strict';
import * as C from '../src/config.js';
import { buildTrack, locate, layoutRoom } from '../src/track.js';
import { createKart, stepKart } from '../src/kart.js';
import { createRace, stepRace, botInput, hit, useItem, rollItem, soloDrivers, fillWithBots, snapshot, applySnapshot, moverAt, zoneOn } from '../src/race.js';

const track = buildTrack(C.TRACKS.kitchen);
const DT = 1 / 60; // simulated frame time (s)
const idle = { steer: 0, brake: false, drift: false }; // no buttons pressed

test('track samples sit on the centre line', () => {
  const s = track.samples[100];
  const loc = locate(track, s.x, s.z, null);
  assert.equal(loc.index, 100);
  assert.ok(Math.abs(loc.lateral) < 1e-6);
});

for (const id of Object.keys(C.TRACKS)) test(`the bot driver can lap ${id} alone without hitting the wall`, () => {
  const track = buildTrack(C.TRACKS[id]);
  // The track must not run close to itself, or walls would overlap and karts could be placed on the wrong stretch.
  const wall = track.width / 2 + C.OFFROAD_MARGIN, count = track.samples.length;
  for (let i = 0; i < count; i++) {
    for (let j = i + 40; j < count; j++) {
      if (count - (j - i) < 40) continue; // neighbours across the start line
      const a = track.samples[i], b = track.samples[j];
      assert.ok(Math.hypot(a.x - b.x, a.z - b.z) > 2 * wall, `samples ${i} and ${j} are too close`);
    }
  }
  assert.equal(track.jumps.length, 2);
  const k = Object.assign(createKart(track), { lane: 0 }); // lane 0 = aim for the centre line
  const n = track.samples.length;
  let seconds = 0, lapped = false, maxLateral = 0, offroadTime = 0;
  while (seconds < 90 && !lapped) {
    const before = k.trackIndex;
    stepKart(k, botInput(k, track), track, DT);
    lapped = before > n * 0.9 && k.trackIndex < n * 0.1;
    if (k.offroad) offroadTime += DT;
    maxLateral = Math.max(maxLateral, Math.abs(k.lateral));
    seconds += DT;
  }
  assert.ok(lapped, 'completed a lap');
  assert.ok(maxLateral < track.width / 2 + C.OFFROAD_MARGIN, 'stayed off the wall');
  assert.ok(offroadTime < 3, `mostly on the road, so jumps clear their water (${offroadTime.toFixed(1)} s off-road)`);
  console.log(`${id}: ${track.length.toFixed(0)} m in ${seconds.toFixed(1)} s, max ${maxLateral.toFixed(1)} m from centre, ${offroadTime.toFixed(1)} s off-road, jumps at ${track.jumps.map((j) => (j / n).toFixed(2))}`);
});

test('a long drift pays out the level 2 Purr Boost on release', () => {
  const wide = buildTrack({ ...C.TRACKS.kitchen, width: 200 }); // room to circle without touching a wall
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
  const race = createRace(track, soloDrivers('Nardy', 'nardy', 'box'));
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
  const race = createRace(track, soloDrivers('Nardy', 'nardy', 'box'));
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

test('multiplayer: a phone following server snapshots sees the same race, and keeps its own kart', () => {
  // Server: seat 0 is a human on a phone (remote to the server), the rest are bots.
  const drivers = fillWithBots([{ name: 'Nate', cat: 'nardy', kart: 'can', bot: false, remote: true, skill: 1 }]);
  const server = createRace(track, drivers, -1);
  // Phone: simulates only seat 0; everyone else is remote.
  const phone = createRace(track, drivers.map((d, i) => ({ ...d, remote: i !== 0 })), 0);
  phone.authority = false;
  server.phase = phone.phase = 'racing';

  for (let step = 0; step < 600; step++) {
    stepRace(phone, idle, DT);
    for (const f of ['x', 'z', 'heading', 'travel', 'speed', 'trackIndex', 'y', 'boostTime']) server.karts[0][f] = phone.karts[0][f]; // the phone reports its kart
    stepRace(server, idle, DT);
    if (step % 4 === 0) applySnapshot(phone, JSON.parse(JSON.stringify(snapshot(server)))); // through JSON, like the network
  }
  assert.ok(server.karts[0].progress > -20, 'the server counted the phone kart\'s progress from its reports');
  assert.equal(phone.karts[0].place, server.karts[0].place);
  for (let i = 1; i < 8; i++) {
    assert.ok(Math.hypot(phone.karts[i].x - server.karts[i].x, phone.karts[i].z - server.karts[i].z) < 5, 'bots are where the server says');
  }

  // An item used on the server reaches the phone's kart as a nudge.
  server.karts[0].item = 'catnip';
  useItem(server, server.karts[0]);
  assert.deepEqual(server.karts[0].nudges, [['boostTime', C.CATNIP_TIME]]);
});

test('kart stats change top speed, acceleration and turning', () => {
  const race = createRace(track, [
    { name: 'a', cat: 'nardy', kart: 'sink', bot: false, remote: false, skill: 1 },
    { name: 'b', cat: 'oreo', kart: 'litter', bot: false, remote: false, skill: 1 },
  ]);
  const [sink, litter] = race.karts;
  assert.ok(sink.skill > litter.skill, 'the Sink has the higher top speed');
  assert.ok(sink.accelMult < litter.accelMult, 'the Litter Box accelerates harder');
  assert.ok(sink.turnMult > litter.turnMult, 'the Sink turns better than the Litter Box');
  for (const kart of C.KARTS) assert.equal(kart.speed + kart.accel + kart.handling, 9, `${kart.name} stats total 9`);
});

test('hazards: a mover affects a kart once, zones change grip, speed and push, and blink', () => {
  // One straight-ish track with one of each hazard kind, placed well apart.
  const course = buildTrack({ ...C.TRACKS.kitchen, width: 200, jumps: [], pads: [], bags: [], hazards: [
    { kind: 'mover', model: 'x', size: 4, effect: 'stun', at: 0.1, lateral: 0, along: 0, sweep: 0, rate: 0 },
    { kind: 'zone', at: 0.3, length: 10, color: '#fff', grip: 0.5, speed: 0.5, push: 10 },
    { kind: 'zone', at: 0.6, length: 10, color: '#fff', period: 4, on: 2, effect: 'bounce' },
  ] });
  const [mover, wind, blinker] = course.hazards;
  const race = createRace(course, soloDrivers('Nardy', 'nardy', 'box').slice(0, 1));
  const k = race.karts[0];
  race.phase = 'racing';
  const put = (index) => { const s = course.samples[index]; Object.assign(k, { x: s.x, z: s.z, trackIndex: index, speed: 0, stunTime: 0, safeTime: 0, y: 0, vy: 0 }); };

  put(mover.index);
  assert.deepEqual(moverAt(course, mover, 5), { x: k.x, z: k.z }, 'a mover with no speed stays put');
  stepRace(race, idle, DT);
  assert.ok(k.stunTime > 0, 'touching the mover spins the kart out');
  k.stunTime = 0;
  stepRace(race, idle, DT);
  assert.equal(k.stunTime, 0, 'it is not hit again straight away');

  put(wind.index + 2);
  const before = locate(course, k.x, k.z, k.trackIndex).lateral;
  stepRace(race, idle, DT);
  assert.equal(k.gripMult, 0.5);
  assert.ok(Math.abs(k.speedMult - 0.5 * k.skill) < 1e-9, 'top speed is halved');
  assert.ok(locate(course, k.x, k.z, k.trackIndex).lateral > before + 0.1, 'pushed to the left');

  const offAt = [0, 1, 2, 3].find((t) => !zoneOn(blinker, t)), onAt = [0, 1, 2, 3].find((t) => zoneOn(blinker, t));
  put(blinker.index + 2);
  race.time = offAt;
  stepRace(race, idle, DT);
  assert.equal(k.vy, 0, 'a blinking zone does nothing while off');
  race.time = onAt;
  stepRace(race, idle, DT);
  assert.equal(k.vy, C.BOUNCE_JUMP, 'and throws the kart into the air while on');
});

for (const id of Object.keys(C.TRACKS)) test(`eight bots finish a race on ${id} with its hazards`, () => {
  const course = buildTrack(C.TRACKS[id]);
  const race = createRace(course, soloDrivers('Nardy', 'nardy', 'box'));
  race.karts[0].bot = true;
  let hits = 0; // how many times a hazard affected a kart
  for (let t = 0; t < 400 && race.karts.some((k) => k.finishTime == null); t += DT) {
    stepRace(race, idle, DT);
    hits += race.karts.filter((k) => k.safeTime > C.HAZARD_SAFE_TIME - DT / 2).length;
  }
  assert.ok(race.karts.every((k) => k.finishTime != null), 'all karts finished');
  const times = race.order.map((k) => k.finishTime);
  console.log(`${id}: winner ${times[0].toFixed(0)} s, last ${times[7].toFixed(0)} s, ${hits} hazard hits`);
});

for (const id of Object.keys(C.TRACKS)) test(`scenery on ${id} stands clear of the road and on solid ground`, () => {
  const def = C.TRACKS[id], course = buildTrack(def), room = layoutRoom(course, def);
  const wall = course.width / 2 + C.OFFROAD_MARGIN; // centre line to wall
  const edge = def.room.raised?.edge; // how far a raised top reaches beyond the track's bounding box
  const onTop = (x, z) => x > room.minX - edge && x < room.maxX + edge && z > room.minZ - edge && z < room.maxZ + edge;
  const problems = new Set(); // everything wrong with this track's scenery, so one run lists it all
  room.pieces.forEach((p, i) => {
    const y = p.y ?? 0, label = `piece ${i} (${p.id ?? p.kind}) at ${p.x.toFixed(0)}, ${p.z.toFixed(0)}`;
    if (y >= 12) return; // overhead: karts pass underneath
    // The points of the piece that touch the ground, relative to its middle, before turning.
    let points;
    if (p.kind === 'model') {
      const r = p.size * 0.35; // models are roughly this wide round their middle
      points = [[0, 0], [r, 0], [-r, 0], [0, r], [0, -r]];
    } else {
      const [w, , l] = p.size, inset = p.kind === 'table' ? C.TABLE_LEG : 0;
      points = [];
      for (let fx = -1; fx <= 1; fx += p.kind === 'table' ? 2 : 0.25) for (let fz = -1; fz <= 1; fz += p.kind === 'table' ? 2 : 0.25) points.push([fx * (w / 2 - inset), fz * (l / 2 - inset)]);
    }
    for (const [dx, dz] of points) {
      const x = p.x + dx * Math.cos(p.turn) + dz * Math.sin(p.turn), z = p.z - dx * Math.sin(p.turn) + dz * Math.cos(p.turn);
      const gap = Math.min(...course.samples.map((c) => Math.hypot(c.x - x, c.z - z))); // distance to the centre line
      if (gap <= wall) problems.add(`${label} is on the road`);
      if (!(x > room.x0 && x < room.x0 + room.w && z > room.z0 && z < room.z0 + room.l)) problems.add(`${label} is outside the room`);
      const high = y > -def.room.raised?.height; // standing on the raised top (or floating in its pool), not on the floor below
      if (edge != null && onTop(x, z) !== high) problems.add(`${label} is ${high ? 'off the edge of the raised top' : 'inside the raised block'}`);
    }
  });
  assert.deepEqual([...problems], []);
});
