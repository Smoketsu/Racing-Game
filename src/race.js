// Race rules: starting grid, countdown, laps, positions, bot drivers, bumping, items,
// and the snapshots that keep phones in step in multiplayer.
// Plain data and maths only, so the same file runs in the browser, in tests and on the server.
import * as C from './config.js';
import { createKart, stepKart } from './kart.js';
import { locate } from './track.js';

// Builds the driver list for a solo race: the player plus seven bots with random cats and karts.
//   cat, kart - ids of the player's choices (see C.CATS and C.KARTS)
export function soloDrivers(name, cat, kart) {
  return fillWithBots([{ name, cat, kart, bot: false, remote: false, skill: 1 }]);
}

// Tops a driver list up to C.MAX_PLAYERS with bots. Bots take the cats nobody chose, in random order.
export function fillWithBots(drivers) {
  const free = C.CATS.filter((c) => !drivers.some((d) => d.cat === c.id)).sort(() => Math.random() - 0.5); // unused cats, shuffled
  const skills = [...C.BOT_SKILLS].sort(() => Math.random() - 0.5); // bot skill levels, shuffled
  const all = [...drivers];
  while (all.length < C.MAX_PLAYERS) {
    const cat = free[all.length % free.length] ?? C.CATS[all.length % C.CATS.length];
    const kart = C.KARTS[Math.floor(Math.random() * C.KARTS.length)];
    all.push({ name: cat.name, cat: cat.id, kart: kart.id, bot: true, remote: false, skill: skills[all.length % skills.length] });
  }
  return all;
}

// Creates a race.
//   drivers - one per kart: { name, cat, kart, bot, remote, skill }. cat and kart are ids;
//             bot = the computer drives it; remote = another machine simulates it
//             (in multiplayer: on a phone, everyone but you; on the server, the humans);
//             skill = share of full top speed (0-1).
//   me      - index of the kart this machine's player drives, or -1 on the server.
// Returns:
//   track     - the track being raced
//   me        - as above
//   authority - true if this machine decides shared things (items, places, finishing).
//               True in solo play and on the server; a phone in multiplayer sets it false.
//   karts     - one per driver. Each kart (see kart.js) also gets the driver's fields, and:
//                 lane        - where a bot likes to drive, metres left of the centre line
//                 prevIndex   - trackIndex at the last step, to measure progress
//                 progress    - track samples covered since the start line; negative on the grid
//                 finishTime  - race time when it finished (s), or null while still racing
//                 place       - current position, 1 = first
//                 item        - name of the held item (a key of C.ITEMS), or null
//                 itemTimer   - bots only: seconds until the held item is used
//                 stunTime    - seconds left spun out (no steering, slowed)
//                 slowTime    - seconds left slowed by Spray Bottle or Cucumber
//                 slipTime    - seconds left with almost no grip, after a 'slip' hazard
//                 safeTime    - seconds left during which track hazards leave this kart alone
//                 shieldTime  - seconds left on a Box Fort shield
//                 laserTime   - seconds left chasing a Laser Pointer
//                 laserDir    - which way the laser drags the steering: -1 left, +1 right
//                 zoomiesTime - seconds left of Zoomies
//                 nudges      - physics changes ([field, value] pairs) waiting to be sent to the
//                               machine that simulates this kart; only filled for remote karts
//   bags      - Treat Bags as { x, z, respawn }: position, and seconds until it reappears (0 = there now)
//   objects   - loose items on the track as { id, type, x, z, vx, vz, trackIndex, life, owner, age }:
//               type is 'yarn', 'hairball' or 'cucumber'; vx/vz is velocity (m/s); life is seconds
//               left; owner is the index of the kart that used it; age is seconds since it appeared
//   nextId    - id the next loose item will get
//   order     - the karts sorted first to last
//   phase     - 'countdown', then 'racing'
//   countdown - seconds left before the start
//   time      - seconds since the start
//   itemWasDown   - whether the player's Item button was held last step, to act once per press
//   itemRequested - set true when the player presses Item on a machine without authority;
//                   the network code sends the request to the server and clears it
export function createRace(track, drivers, me = 0) {
  const n = track.samples.length;
  const karts = drivers.map((driver, i) => {
    const row = drivers.length - 1 - i; // grid slot counted from the front; the first driver starts at the back
    const index = n - C.GRID_FIRST_ROW - Math.floor(row / 2) * C.GRID_ROW_GAP; // grid slot, as a track sample
    const side = row % 2 ? 1 : -1; // alternate left and right of the centre line
    const stats = C.KARTS.find((kt) => kt.id === driver.kart) ?? C.KARTS[0];
    return Object.assign(createKart(track, index, side * C.GRID_SIDE_OFFSET), driver, {
      lane: driver.bot ? ((i * 3) % drivers.length / (drivers.length - 1) - 0.5) * 2 * C.BOT_LANE_SPREAD : 0,
      skill: driver.skill * (1 + (stats.speed - 3) * C.SPEED_PER_STAT), // the kart's Speed stat folds into the driver's top speed
      accelMult: 1 + (stats.accel - 3) * C.ACCEL_PER_STAT,
      turnMult: 1 + (stats.handling - 3) * C.HANDLING_PER_STAT,
      prevIndex: index, progress: index - n, finishTime: null, place: row + 1,
      item: null, itemTimer: 0, stunTime: 0, slowTime: 0, slipTime: 0, safeTime: 0, shieldTime: 0, laserTime: 0, laserDir: 1, zoomiesTime: 0, nudges: [],
    });
  });
  const bags = track.bags.flatMap((index) => C.BAG_LATERALS.map((lateral) => {
    const s = track.samples[index];
    return { x: s.x + s.nx * lateral, z: s.z + s.nz * lateral, respawn: 0 };
  }));
  return {
    track, me, authority: true, karts, bags, objects: [], nextId: 1, order: [...karts].sort((a, b) => a.place - b.place),
    phase: 'countdown', countdown: C.COUNTDOWN_TIME, time: 0, itemWasDown: false, itemRequested: false,
  };
}

// Steering for a computer-driven kart: aim at a point further along its lane,
// and drift when the turn needed is sharp. Returns the same shape as player input.
export function botInput(k, track, time = null) {
  const n = track.samples.length, ahead = C.BOT_LOOK_AHEAD;
  const lap = Math.floor((k.progress ?? 0) / n);
  // Bots take about half the branches, differently each lap: decided from the kart's lane, the lap and the branch number.
  const takes = (i) => k.bot && (Math.abs(Math.round(k.lane * 10)) + lap + i) % 2 === 0; // (a finished player's kart, also driven from here, keeps to the main loop)
  const on = track.branches[k.branch]; // the branch the kart is on, if any
  const next = on ?? track.branches.find((b, i) => takes(i) && k.trackIndex < b.from && k.trackIndex + (b.lift ? C.BOT_PAD_AHEAD : ahead) >= b.from); // or the one it is about to enter
  let s = track.samples[(k.trackIndex + ahead) % n]; // sample being aimed at: on the main loop...
  if (next) {
    const j = on ? k.branchAt + ahead : k.trackIndex + ahead - next.from; // ...or this far along the branch...
    s = j < next.samples.length ? next.samples[j] : track.samples[(next.to + j - next.samples.length) % n]; // ...or back on the main loop past its end
  }
  if (next?.lift && !on) s = next.samples[1]; // a skyway is entered by its spring pad, off to one side: drive straight at it
  const lane = next?.lift ? 0 : k.lane * (next?.width ?? track.width) / track.width; // squeezed in on narrow roads; dead centre on a skyway
  let diff = Math.atan2(s.x + s.nx * lane - k.x, s.z + s.nz * lane - k.z) - k.heading; // heading error (rad)
  diff = Math.atan2(Math.sin(diff), Math.cos(diff)); // wrapped to -pi..pi
  // Aiming ahead cuts corners, so also steer away from whichever road edge the kart has drifted close to.
  const half = (next?.width ?? track.width) / 2;
  const off = (k.lateral - lane) / half; // how far from its lane, as a share of half the road (+ is left)
  const away = Math.sign(off) * Math.max(0, Math.abs(off) - C.BOT_EDGE_FROM) * C.BOT_EDGE_GAIN; // + steers right, back from the left edge
  // Swerve round a moving hazard that is close ahead and in the way (only when told the time, which says where they are).
  let dodge = 0;
  if (time != null && k.branch < 0) {
    const fx = Math.sin(k.heading), fz = Math.cos(k.heading); // the kart's forward direction; its right is (-fz, fx)
    for (const h of track.hazards) {
      if (h.kind !== 'mover') continue;
      const p = moverAt(track, h, time), ahead = (p.x - k.x) * fx + (p.z - k.z) * fz, right = -(p.x - k.x) * fz + (p.z - k.z) * fx;
      if (ahead > 0 && ahead < C.BOT_DODGE_AHEAD && Math.abs(right) < h.size / 2 + C.KART_RADIUS + 1) dodge = right >= 0 ? -C.BOT_DODGE : C.BOT_DODGE; // steer to the side it is not on
    }
  }
  const steer = Math.max(-1, Math.min(1, -diff * C.BOT_STEER_GAIN + away + dodge));
  // Keep an existing drift while still turning the same way; start one for a sharp turn.
  const drift = k.driftDir ? Math.sign(steer) === k.driftDir : Math.abs(diff) > C.BOT_DRIFT_ANGLE;
  return { steer, brake: false, drift };
}

// Picks a random item a kart in this place is allowed to get.
export function rollItem(place, kartCount) {
  const rank = (place - 1) / Math.max(1, kartCount - 1); // 0 = first place, 1 = last
  const allowed = Object.keys(C.ITEMS).filter((name) => rank >= C.ITEMS[name].from && rank <= C.ITEMS[name].to);
  return allowed[Math.floor(Math.random() * allowed.length)];
}

// Changes a physics value on a kart. If another machine simulates that kart, the
// change is also queued in k.nudges so the network code can deliver it there.
function nudge(k, field, value) {
  k[field] = value;
  if (k.remote) k.nudges.push([field, value]);
}

// Applies an item's effect to a kart, unless Zoomies or a Box Fort protects it.
//   effect - 'stun' (spin out), 'slow', 'startle' (fright jump and slow), 'laser',
//            'slip' (almost no grip for a moment) or 'bounce' (thrown high into the air)
export function hit(k, effect) {
  if (k.zoomiesTime > 0) return;
  if (k.shieldTime > 0) { k.shieldTime = 0; return; } // the shield absorbs one hit
  if (effect === 'stun') k.stunTime = C.HIT_STUN_TIME;
  if (effect === 'slow' || effect === 'startle') k.slowTime = C.SLOW_TIME;
  if (effect === 'startle' && k.y === 0) nudge(k, 'vy', C.STARTLE_JUMP);
  if (effect === 'slip') k.slipTime = C.SLIP_TIME;
  if (effect === 'bounce' && k.y === 0) nudge(k, 'vy', C.BOUNCE_JUMP);
  if (effect === 'laser') { k.laserTime = C.LASER_TIME; k.laserDir = Math.random() < 0.5 ? -1 : 1; }
}

// Where a mover hazard is at a given race time, as { x, z }. Depends only on the time,
// so every machine in a multiplayer race agrees without sending anything.
export function moverAt(track, h, time) {
  const n = track.samples.length;
  const along = ((h.index + h.along * time) % n + n) % n; // position round the lap, in samples, with a fraction
  const a = track.samples[Math.floor(along)], b = track.samples[(Math.floor(along) + 1) % n], f = along % 1;
  const lateral = h.lateral + h.sweep * Math.sin(h.rate * time + h.index); // h.index puts each mover at a different point of its swing
  return { x: a.x + (b.x - a.x) * f + a.nx * lateral, z: a.z + (b.z - a.z) * f + a.nz * lateral };
}

// Whether a zone hazard is switched on at a given race time. Zones without a period are always on.
export const zoneOn = (h, time) => !h.period || (time + h.index) % h.period < h.on; // h.index staggers the zones so they do not all blink together

// Uses the kart's held item, if it has one.
export function useItem(race, k) {
  const item = k.item;
  if (!item) return;
  k.item = null;
  // Puts a loose item on the track in front of (side = 1) or behind (side = -1) the kart.
  const drop = (type, side, speed, life) => {
    const fx = Math.sin(k.heading), fz = Math.cos(k.heading); // the kart's forward direction
    race.objects.push({
      id: race.nextId++, type, x: k.x + fx * side * C.DROP_DISTANCE, z: k.z + fz * side * C.DROP_DISTANCE,
      vx: fx * speed, vz: fz * speed, trackIndex: k.trackIndex, life, owner: race.karts.indexOf(k), age: 0,
    });
  };
  if (item === 'catnip') nudge(k, 'boostTime', Math.max(k.boostTime, C.CATNIP_TIME));
  if (item === 'zoomies') { k.zoomiesTime = C.ZOOMIES_TIME; nudge(k, 'boostTime', C.ZOOMIES_TIME); }
  if (item === 'boxfort') k.shieldTime = C.SHIELD_TIME;
  if (item === 'yarn') drop('yarn', 1, C.YARN_SPEED, C.YARN_LIFE);
  if (item === 'hairball') drop('hairball', -1, 0, C.TRAP_LIFE);
  if (item === 'cucumber') drop('cucumber', -1, 0, C.TRAP_LIFE);
  if (item === 'laser' && k.place > 1) hit(race.order[k.place - 2], 'laser'); // the kart one place ahead
  if (item === 'spray') {
    for (const o of race.karts) {
      if (o.place < k.place && Math.hypot(o.x - k.x, o.z - k.z) < C.SPRAY_RANGE) hit(o, 'slow');
    }
  }
}

// The zone hazards a kart is in right now: switched on, and the kart on the ground within their stretch.
function zonesAround(race, k) {
  const n = race.track.samples.length;
  return race.track.hazards.filter((h) => h.kind === 'zone' && k.y === 0 && k.branch < 0 && zoneOn(h, race.time) && (k.trackIndex - h.index + n) % n < h.length);
}

// Advances the whole race by dt seconds. playerInput drives karts[race.me] until it finishes.
export function stepRace(race, playerInput, dt) {
  const { track, karts, authority } = race;
  const n = track.samples.length;
  if (race.phase === 'countdown') {
    race.countdown -= dt;
    if (race.countdown <= 0) race.phase = 'racing';
    return;
  }
  race.time += dt;
  const itemPressed = playerInput.item && !race.itemWasDown; // true only on the step the button goes down
  race.itemWasDown = playerInput.item;

  karts.forEach((k, i) => {
    for (const timer of ['stunTime', 'slowTime', 'slipTime', 'safeTime', 'shieldTime', 'laserTime', 'zoomiesTime']) k[timer] = Math.max(0, k[timer] - dt);
    const driven = k.bot || k.finishTime != null; // is the computer driving this kart?

    // Items: bots wait a moment then use theirs; the player uses theirs on a button press.
    if (authority && driven && !k.remote && k.item && (k.itemTimer -= dt) <= 0) useItem(race, k);
    if (i === race.me && !driven && itemPressed && k.item) {
      if (authority) useItem(race, k);
      else race.itemRequested = true; // the server owns items; ask it
    }

    if (k.remote) {
      // Another machine simulates this kart; glide it along its last known course until the next update.
      k.x += Math.sin(k.travel) * k.speed * dt;
      k.z += Math.cos(k.travel) * k.speed * dt;
    } else {
      // Top speed: driver skill and kart, plus catch-up for karts further back, minus any item effects.
      k.speedMult = (k.skill + C.CATCHUP_MAX * (k.place - 1) / Math.max(1, karts.length - 1))
        * (k.stunTime > 0 ? C.STUN_SPEED_MULT : 1) * (k.slowTime > 0 ? C.SLOW_SPEED_MULT : 1);
      if (k.zoomiesTime > 0) k.offroad = false; // Zoomies ignores off-road; cleared here because stepKart reads last step's value
      // Zones the kart is driving through change its grip and top speed, and may shove it sideways.
      k.gripMult = k.slipTime > 0 ? C.SLIP_GRIP_MULT : 1;
      let push = 0; // sideways shove from zones this step (m/s, + is left)
      for (const h of zonesAround(race, k)) {
        k.gripMult *= h.grip ?? 1;
        k.speedMult *= h.speed ?? 1;
        push += h.push ?? 0;
      }

      let control = driven ? botInput(k, track, race.time) : playerInput;
      if (k.stunTime > 0) control = { steer: 0, brake: false, drift: false }; // spun out: no control
      else if (k.laserTime > 0) control = { ...control, steer: Math.max(-1, Math.min(1, control.steer + k.laserDir * C.LASER_PULL)) };
      stepKart(k, control, track, dt);
      const s = track.samples[k.trackIndex];
      k.x += s.nx * push * dt;
      k.z += s.nz * push * dt;
    }

    if (!authority) return; // progress and finishing are decided by the server
    let moved = k.trackIndex - k.prevIndex; // samples advanced since last step; negative when going backwards
    k.prevIndex = k.trackIndex;
    if (moved > n / 2) moved -= n; // crossed the start line backwards
    if (moved < -n / 2) moved += n; // crossed the start line forwards
    k.progress += moved;
    if (k.finishTime == null && k.progress >= C.LAPS * n) k.finishTime = race.time;
  });

  // Track hazards: movers affect a kart that touches them, zones with an effect a kart inside them.
  // A kart that was just affected is left alone for a moment, so one hazard cannot hit it twice in a row.
  if (authority) {
    for (const k of karts) {
      if (k.safeTime > 0 || k.y > 0) continue;
      const touched = track.hazards.find((h) => {
        if (h.kind !== 'mover') return false;
        const p = moverAt(track, h, race.time);
        return Math.hypot(k.x - p.x, k.z - p.z) < h.size / 2 + 1;
      }) ?? zonesAround(race, k).find((h) => h.effect);
      if (!touched) continue;
      k.safeTime = C.HAZARD_SAFE_TIME;
      hit(k, touched.effect);
    }
  }

  // Treat Bags: a kart with no item that touches one gets a random item.
  for (const bag of race.bags) {
    bag.respawn = Math.max(0, bag.respawn - dt);
    if (!authority || bag.respawn > 0) continue;
    const taker = karts.find((k) => !k.item && k.y < 1 && Math.hypot(k.x - bag.x, k.z - bag.z) < C.BAG_RADIUS);
    if (!taker) continue;
    taker.item = rollItem(taker.place, karts.length);
    taker.itemTimer = C.BOT_ITEM_DELAY[0] + Math.random() * (C.BOT_ITEM_DELAY[1] - C.BOT_ITEM_DELAY[0]);
    bag.respawn = C.ITEM_BOX_RESPAWN;
  }

  // Loose items: move, bounce off walls, and hit the first kart they touch.
  race.objects = race.objects.filter((o) => {
    o.life -= dt;
    o.age += dt;
    o.x += o.vx * dt;
    o.z += o.vz * dt;
    const loc = locate(track, o.x, o.z, o.trackIndex);
    o.trackIndex = loc.index;
    if (Math.abs(loc.lateral) > (loc.branch?.width ?? track.width) / 2 + C.OFFROAD_MARGIN) {
      const s = loc.sample;
      const into = o.vx * s.nx + o.vz * s.nz; // speed toward the wall, along the track's sideways direction
      if (into * loc.lateral > 0) { o.vx -= 2 * into * s.nx; o.vz -= 2 * into * s.nz; } // reflect, only if still heading outward
    }
    if (!authority) return true; // the server decides hits and removal
    // A yarn ball cannot hit the kart that threw it for its first half second.
    const victim = karts.find((k, i) => k.y < 1 && !(i === o.owner && o.age < 0.5) && Math.hypot(k.x - o.x, k.z - o.z) < C.HAZARD_RADIUS);
    if (victim) hit(victim, o.type === 'cucumber' ? 'startle' : 'stun');
    return !victim && o.life > 0;
  });

  // Bumping: karts that overlap are pushed apart. Each machine only moves the karts it
  // simulates; the other machine moves its own. A kart with Zoomies spins out the other.
  for (let i = 0; i < karts.length; i++) {
    for (let j = i + 1; j < karts.length; j++) {
      const a = karts[i], b = karts[j];
      const dx = b.x - a.x, dz = b.z - a.z, dist = Math.hypot(dx, dz);
      if (dist >= 2 * C.KART_RADIUS || dist === 0) continue;
      const push = (2 * C.KART_RADIUS - dist) / 2 / dist; // each kart's share of the overlap, as a fraction of dist
      if (!a.remote) { a.x -= dx * push; a.z -= dz * push; }
      if (!b.remote) { b.x += dx * push; b.z += dz * push; }
      if (authority && a.zoomiesTime > 0 && b.stunTime === 0) hit(b, 'stun');
      if (authority && b.zoomiesTime > 0 && a.stunTime === 0) hit(a, 'stun');
    }
  }

  // Positions: finishers by time, then everyone else by distance covered.
  if (authority) {
    race.order = [...karts].sort((a, b) => (a.finishTime ?? Infinity) - (b.finishTime ?? Infinity) || b.progress - a.progress);
    race.order.forEach((k, i) => { k.place = i + 1; });
  }
}

// ---- Multiplayer snapshots ----
// Values the machine simulating a kart owns and reports to the server.
export const PHYSICS_FIELDS = ['x', 'z', 'heading', 'travel', 'speed', 'steer', 'driftDir', 'driftTime', 'boostTime', 'y', 'trackIndex', 'branch'];
// Values only the server decides.
export const RULE_FIELDS = ['place', 'progress', 'finishTime', 'item', 'stunTime', 'slowTime', 'slipTime', 'shieldTime', 'laserTime', 'laserDir', 'zoomiesTime', 'bot'];
const OBJECT_FIELDS = ['id', 'type', 'x', 'z', 'vx', 'vz', 'trackIndex', 'life', 'owner', 'age'];

// Copies the named fields into a new object, rounding numbers to 3 decimals to keep messages small.
const pick = (from, fields) => Object.fromEntries(fields.map((f) => [f, typeof from[f] === 'number' ? Math.round(from[f] * 1000) / 1000 : from[f]]));

// Server side: everything a phone needs to draw the race right now.
// shortcut: full state as JSON about 2 KB per send, fine for 8-player friend rooms; switch to deltas or binary if rooms grow.
export function snapshot(race) {
  return {
    phase: race.phase, countdown: race.countdown, time: race.time,
    karts: race.karts.map((k) => pick(k, [...PHYSICS_FIELDS, ...RULE_FIELDS])),
    bags: race.bags.map((b) => Math.round(b.respawn * 100) / 100),
    objects: race.objects.map((o) => pick(o, OBJECT_FIELDS)),
  };
}

// Phone side: brings a local race up to date with a server snapshot. The player's own
// kart keeps its own physics and takes only the values the server decides.
export function applySnapshot(race, snap) {
  race.phase = snap.phase;
  race.countdown = snap.countdown;
  race.time = snap.time;
  snap.karts.forEach((from, i) => {
    const k = race.karts[i];
    if (!k) return;
    for (const f of i === race.me ? RULE_FIELDS : [...PHYSICS_FIELDS, ...RULE_FIELDS]) k[f] = from[f];
  });
  snap.bags.forEach((respawn, i) => { if (race.bags[i]) race.bags[i].respawn = respawn; });
  const known = new Map(race.objects.map((o) => [o.id, o])); // loose items already on this phone, by id
  race.objects = snap.objects.map((o) => Object.assign(known.get(o.id) ?? {}, o)); // reuse objects so their 3D models persist
  race.order = [...race.karts].sort((a, b) => a.place - b.place);
}
