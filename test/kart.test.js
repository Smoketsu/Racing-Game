// Run with: npm test
import test from 'node:test';
import assert from 'node:assert/strict';
import * as C from '../src/config.js';
import { buildTrack, locate, layoutRoom, groundAt } from '../src/track.js';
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
  assert.ok(offroadTime < 4, `mostly on the road, so jumps clear their water (${offroadTime.toFixed(1)} s off-road)`);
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

for (const id of Object.keys(C.TRACKS)) test(`eight bots finish a race on ${id} with its hazards`, (t) => {
  let seed = 1; // state of a repeatable random sequence (the "minimal standard" generator), so the bots make the same choices every run
  t.mock.method(Math, 'random', () => (seed = (seed * 48271) % 2147483647) / 2147483647); // put back when the test ends
  const course = buildTrack(C.TRACKS[id]);
  const race = createRace(course, soloDrivers('Nardy', 'nardy', 'box'));
  race.karts[0].bot = true;
  let hits = 0; // how many times a hazard affected a kart
  const used = new Set(); // which branches some kart drove on
  for (let time = 0; time < 400 && race.karts.some((k) => k.finishTime == null); time += DT) {
    stepRace(race, idle, DT);
    hits += race.karts.filter((k) => k.safeTime > C.HAZARD_SAFE_TIME - DT / 2).length;
    for (const k of race.karts) if (k.branch >= 0) used.add(k.branch);
  }
  assert.equal(used.size, course.branches.length, 'bots drove every branch at some point');
  assert.ok(race.karts.every((k) => k.finishTime != null), 'all karts finished');
  const times = race.order.map((k) => k.finishTime);
  console.log(`${id}: winner ${times[0].toFixed(0)} s, last ${times[7].toFixed(0)} s, ${hits} hazard hits`);
});

for (const id of Object.keys(C.TRACKS)) test(`scenery on ${id} stands clear of the road and on solid ground`, () => {
  const def = C.TRACKS[id], course = buildTrack(def), room = layoutRoom(course, def);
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
      // Clear of the main loop and of every branch, out to their walls.
      const blocked = [{ samples: course.samples, width: course.width }, ...course.branches]
        .some((road) => road.samples.some((c) => Math.hypot(c.x - x, c.z - z) <= road.width / 2 + C.OFFROAD_MARGIN));
      if (blocked) problems.add(`${label} is on the road`);
      if (!(x > room.x0 && x < room.x0 + room.w && z > room.z0 && z < room.z0 + room.l)) problems.add(`${label} is outside the room`);
      const high = y > -def.room.raised?.height; // standing on the raised top (or floating in its pool), not on the floor below
      if (edge != null && onTop(x, z) !== high) problems.add(`${label} is ${high ? 'off the edge of the raised top' : 'inside the raised block'}`);
    }
  });
  assert.deepEqual([...problems], []);
});

for (const id of Object.keys(C.TRACKS)) test(`branches on ${id} are real separate roads inside the room, and shortcuts are shorter`, () => {
  const def = C.TRACKS[id], course = buildTrack(def), room = layoutRoom(course, def);
  const edge = def.room.raised?.edge;
  assert.ok(course.branches.length >= 1, 'has at least one branch');
  course.branches.forEach((b, i) => {
    const label = `branch ${i} (${def.branches[i].from}-${def.branches[i].to})`;
    const apart = (b.width + course.width) / 2 + 10; // centre lines this far apart leave a clear strip of ground between the two roads (their run-off may be shared, with no wall between)
    // Its middle third must be clear of the main loop, so it is a road of its own and not a wide patch of the main one.
    const third = Math.floor(b.samples.length / 3);
    for (const s of b.lift ? [] : b.samples.slice(third, 2 * third)) { // (a skyway is on another level, and may cross over the main loop)
      assert.ok(course.samples.every((m) => Math.hypot(m.x - s.x, m.z - s.z) > apart), `${label} runs into the main loop`);
    }
    for (const s of b.samples) {
      const reach = b.width / 2 + C.OFFROAD_MARGIN; // its walls must fit too
      assert.ok(s.x - reach > room.x0 && s.x + reach < room.x0 + room.w && s.z - reach > room.z0 && s.z + reach < room.z0 + room.l, `${label} leaves the room`);
      if (edge != null) assert.ok(s.x - reach > room.minX - edge && s.x + reach < room.maxX + edge && s.z - reach > room.minZ - edge && s.z + reach < room.maxZ + edge, `${label} runs off the raised top`);
    }
    const mainLength = (b.to - b.from) * C.SAMPLE_SPACING, length = b.samples.length * C.SAMPLE_SPACING;
    if (b.lift) assert.ok(length < mainLength * 1.08, `${label} is a skyway but is much longer than the road below`); // (about level is fine: it has a Treat Strip and no hazards)
    else if (b.width < course.width) assert.ok(length < mainLength * 0.95, `${label} is a shortcut but saves nothing (${length.toFixed(0)} m against ${mainLength.toFixed(0)} m)`);
    else assert.ok(length > mainLength && length < mainLength * 1.25, `${label} is an alternate route but is ${length.toFixed(0)} m against ${mainLength.toFixed(0)} m`);
    console.log(`${id} ${label}: ${length.toFixed(0)} m against ${mainLength.toFixed(0)} m on the main road`);
  });
});

test('branches: a kart can drive a branch without the main wall stopping it, and progress keeps counting', () => {
  const course = buildTrack(C.TRACKS.alley), b = course.branches[0];
  const k = createKart(course, b.from - 2);
  // Follow the branch's centre line by steering at its samples.
  let onBranch = 0, seconds = 0;
  while (k.trackIndex < b.to + 3 && seconds < 30) {
    const target = b.samples[Math.min(b.samples.length - 1, k.branchAt + 6)] ?? b.samples[0];
    const aim = k.branch < 0 && k.trackIndex >= b.to ? course.samples[k.trackIndex + 6] : target;
    let diff = Math.atan2(aim.x - k.x, aim.z - k.z) - k.heading;
    diff = Math.atan2(Math.sin(diff), Math.cos(diff));
    stepKart(k, { steer: Math.max(-1, Math.min(1, -diff * 4)), brake: false, drift: false }, course, DT);
    if (k.branch === 0) onBranch += DT;
    assert.ok(Math.abs(k.lateral) < b.width / 2 + C.OFFROAD_MARGIN + 0.01, 'never pushed back by a wall');
    seconds += DT;
  }
  assert.ok(onBranch > 1, `spent time on the branch (${onBranch.toFixed(1)} s)`);
  assert.ok(k.trackIndex >= b.to, 'came out past where the branch rejoins');
});

test('elevation: tight turns are banked, hills slow the climb, and the surface has no steps', () => {
  for (const id of Object.keys(C.TRACKS)) {
    const course = buildTrack(C.TRACKS[id]), n = course.samples.length;
    // No sudden steps along any road, and branches meet the main road at its height.
    for (const road of [course.samples, ...course.branches.filter((b) => !b.lift).map((b) => b.samples)]) { // (skyways have a step up and a drop by design)
      road.forEach((s, i) => { if (i + 1 < road.length) assert.ok(Math.abs(road[i + 1].y - s.y) < 1.5, `${id}: a ${Math.abs(road[i + 1].y - s.y).toFixed(1)} m step in the road`); });
    }
    assert.ok(Math.abs(course.samples[0].y - course.samples[n - 1].y) < 1.5, `${id}: the lap closes at the same height`);
    for (const b of course.branches.filter((b) => !b.lift)) {
      for (const [end, s] of [[b.from, b.samples[0]], [b.to, b.samples.at(-1)]]) {
        const main = { ...course, branches: [] };
        assert.ok(Math.abs(groundAt(main, s.x, s.z, end).y - s.y) < 1.5, `${id}: a branch meets the main road at a different height`);
      }
    }
    assert.ok(course.samples.every((s) => s.y >= -0.01), `${id}: the road never dips under the floor`);
  }
  // The alley's hairpin ends are banked, inside edge low; its long straights are flat.
  const alley = buildTrack(C.TRACKS.alley);
  assert.ok(Math.max(...alley.samples.map((s) => s.bank)) > 0.5);
  assert.ok(alley.samples.filter((s) => s.bank < 0.1).length > alley.samples.length / 4);
  const banked = alley.samples.find((s) => s.bank > 0.5);
  const here = alley.samples.indexOf(banked), next = alley.samples[here + 1];
  const turningLeft = (next.tx - banked.tx) * banked.nx + (next.tz - banked.tz) * banked.nz > 0;
  assert.equal(banked.slope > 0, turningLeft, 'the inside of the turn is the low side');
  // Banking gives steering its bite back at top speed; a climb lowers top speed and a descent raises it.
  const turnOf = (bank) => { const k = Object.assign(createKart(track), { speed: C.MAX_SPEED, bank, steer: 1 }); const before = k.heading; stepKart(k, { steer: 1, brake: false, drift: false }, track, DT); return Math.abs(k.heading - before); };
  assert.ok(turnOf(1) > turnOf(0) * 1.5);
  const topSpeedOn = (grade) => { const k = Object.assign(createKart(track), { speed: C.MAX_SPEED, grade }); stepKart(k, idle, track, DT); return k.speed; }; // one step from top speed: drags down on a climb, speeds up on a descent
  assert.ok(topSpeedOn(0.2) < topSpeedOn(0) && topSpeedOn(0) < topSpeedOn(-0.2));
});

test('set pieces: every jump sits on a rise over a gap, and every tunnel is clear of jumps and branches', () => {
  for (const id of Object.keys(C.TRACKS)) {
    const course = buildTrack(C.TRACKS[id]), n = course.samples.length;
    for (const j of course.jumps) {
      const lip = course.samples[(j + C.RAMP_SAMPLES) % n];
      assert.ok(lip.y >= C.JUMP_RISE - 0.01, `${id}: the road is up on its rise at the jump at ${(j / n).toFixed(2)}`);
      assert.ok(lip.bank < 0.3, `${id}: the jump at ${(j / n).toFixed(2)} is not in a banked turn`);
    }
    assert.ok(course.tunnels.length >= 1, `${id} has a tunnel`);
    for (const t of course.tunnels) {
      for (let i = t.index; i < t.index + t.length; i++) {
        assert.ok(!course.jumps.some((j) => (i - j + n) % n < C.RAMP_SAMPLES + C.WATER_SAMPLES + 4 || (j - i + n) % n < 6), `${id}: a tunnel covers a jump`);
        assert.ok(!course.branches.some((b) => i % n >= b.from - 4 && i % n <= b.to + 4), `${id}: a branch joins inside a tunnel`);
      }
    }
  }
});

test('skyway: the spring pad lifts a kart onto the elevated road, the road below cannot reach it, and the end drops back down', () => {
  const course = buildTrack(C.TRACKS.alley), number = course.branches.findIndex((b) => b.lift), sky = course.branches[number];
  const k = createKart(course, sky.from - 3);
  Object.assign(k, { x: sky.samples[0].x, z: sky.samples[0].z, speed: 45 }); // on the pad, already moving
  let top = 0, rode = 0, fell = false, seconds = 0;
  while (seconds < 30 && !(k.branch < 0 && k.trackIndex > sky.to + 6 && k.y === 0)) {
    const aim = k.branch === number ? sky.samples[Math.min(sky.samples.length - 1, k.branchAt + 6)] : course.samples[(k.trackIndex + 6) % course.samples.length];
    let diff = Math.atan2(aim.x - k.x, aim.z - k.z) - k.heading;
    diff = Math.atan2(Math.sin(diff), Math.cos(diff));
    stepKart(k, { steer: Math.max(-1, Math.min(1, -diff * 4)), brake: false, drift: false }, course, DT);
    if (k.branch === number && sky.samples[k.branchAt].high && k.y === 0) { rode += DT; top = Math.max(top, k.surface); }
    if (k.branch < 0 && k.y > 3) fell = true; // in the air over the main road after the end
    seconds += DT;
  }
  assert.ok(rode > 1.5, `drove along the elevated road (${rode.toFixed(1)} s)`);
  assert.ok(top > course.samples[sky.from].y + C.SKY_HEIGHT - 4, 'which is a level above the main road');
  assert.ok(fell, 'and dropped off its end');
  assert.ok(seconds < 30, 'and landed back on the main road');
  // There is nothing to land on where no road is drawn: a kart that comes down in the open air after the pad falls to the ground below.
  const gap = sky.samples.findIndex((sample) => sample.air) + 4, spot = sky.samples[gap];
  const low = Object.assign(createKart(course, spot.main), { x: spot.x, z: spot.z, heading: Math.atan2(spot.tx, spot.tz), travel: Math.atan2(spot.tx, spot.tz), branch: number, branchAt: gap, y: -3, vy: -1, speed: 20, surface: spot.y });
  for (let t = 0; t < 3 && (low.y !== 0 || low.vy !== 0); t += DT) stepKart(low, idle, course, DT);
  assert.equal(low.branch, -1, 'it ends up on the lower level');
  assert.ok(low.surface < spot.y - C.SKY_HEIGHT + 3, 'on the ground');
  // A slow kart on the pad is still thrown far enough to land on the drawn road.
  const slow = createKart(course, sky.from);
  Object.assign(slow, { x: sky.samples[0].x, z: sky.samples[0].z, speed: 12 });
  for (let t = 0; t < 4 && !(slow.branch === number && slow.y === 0 && slow.vy === 0 && sky.samples[slow.branchAt].high); t += DT) stepKart(slow, idle, course, DT);
  assert.ok(sky.samples[slow.branchAt].high && !sky.samples[slow.branchAt].air, 'a slow kart lands on the elevated road');
  // A kart on the main road directly under the skyway stays on the main road.
  const under = sky.samples.find((s, i) => s.high && i > 30 && Math.hypot(s.x - course.samples[s.main].x, s.z - course.samples[s.main].z) < 6);
  if (under) assert.equal(locate(course, under.x, under.z, under.main).branch, null);
});

test('falling into a gap puts the kart back before the jump, and from there it clears it', () => {
  const course = buildTrack(C.TRACKS.laundry), n = course.samples.length, jump = course.jumps[0];
  const gapStart = jump + C.RAMP_SAMPLES, spot = course.samples[(gapStart + 3) % n];
  const k = Object.assign(createKart(course, (gapStart + 3) % n), { lane: 0, speed: 5 }); // on the ground in the gap: it fell short
  stepKart(k, idle, course, DT);
  const behind = (jump - k.trackIndex + n) % n;
  assert.ok(behind > C.RESPAWN_BACK - 3 && behind < C.RESPAWN_BACK + 3, `put back before the ramp (${behind} samples)`);
  assert.ok(k.y > 0 && k.speed > C.MAX_SPEED * 0.8, 'dropping in, already at speed');
  let respawns = 0, past = false;
  for (let t = 0; t < 12 && !past; t += DT) {
    const before = k.trackIndex;
    stepKart(k, botInput(k, course), course, DT);
    if ((before - k.trackIndex + n) % n > 10 && (before - k.trackIndex + n) % n < n / 2) respawns++; // thrown backwards again
    past = k.y === 0 && (k.trackIndex - gapStart - C.WATER_SAMPLES + n) % n < 20;
  }
  assert.ok(past && respawns === 0, 'the second attempt clears the gap');
});

test('bots swerve round a moving hazard that is in the way', () => {
  const blocker = { kind: 'mover', model: 'x', size: 5, effect: 'stun', at: 0.05, lateral: 0, along: 0, sweep: 0, rate: 0 };
  const course = buildTrack({ ...C.TRACKS.laundry, hazards: [blocker], branches: [] });
  const k = Object.assign(createKart(course, course.hazards[0].index - 8), { lane: 0, speed: 40 });
  assert.equal(botInput(k, course).steer, botInput(k, course, null).steer);
  assert.ok(Math.abs(botInput(k, course, 0).steer - botInput(k, course).steer) > 0.5, 'steers differently when it knows the hazard is there');
});
