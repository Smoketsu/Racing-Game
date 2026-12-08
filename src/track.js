// Track maths. No rendering here, so it runs in the browser, in tests and on the server.
import { CatmullRomCurve3, Vector3 } from 'three';
import { LOCATE_WINDOW, SAMPLE_SPACING, RAMP_SAMPLES, WATER_SAMPLES, OFFROAD_MARGIN, BANK_MAX, BANK_FROM, BANK_FULL, BANK_WINDOW, JUMP_RISE, JUMP_APPROACH, JUMP_DESCENT, SKY_PAD_SAMPLES, SKY_GAP_SAMPLES, SKY_EXIT_SAMPLES, SKY_MARGIN, SKY_PAD_OUT } from './config.js';

// Finds the straightest stretches of a track, for placing jumps.
// Returns two lap fractions at least a third of a lap apart, clear of the start line and grid.
function straightestSpots(samples) {
  const n = samples.length;
  const before = 10, after = RAMP_SAMPLES + WATER_SAMPLES + 16; // samples of straight wanted on the approach, and through the flight and landing
  const bend = (i) => { // how much the track turns across the window around sample i (rad)
    let total = 0;
    for (let k = i - before; k < i + after; k++) {
      const a = samples[(k + n) % n], b = samples[(k + 1 + n) % n];
      total += Math.abs(Math.atan2(a.tx * b.tz - a.tz * b.tx, a.tx * b.tx + a.tz * b.tz));
    }
    return total;
  };
  const ranked = []; // candidate samples, straightest first
  for (let i = Math.floor(n * 0.12); i < n * 0.9; i++) ranked.push([bend(i), i]);
  ranked.sort((a, b) => a[0] - b[0]);
  const first = ranked[0][1];
  const second = ranked.find(([, i]) => Math.min(Math.abs(i - first), n - Math.abs(i - first)) > n / 3)[1];
  return [first, second].sort((a, b) => a - b).map((i) => i / n);
}

// Turns a track definition (see TRACKS in config.js) into evenly spaced samples.
// Returns:
//   samples - array of { x, z, tx, tz, nx, nz, y, grade, slope, bank }: position, unit tangent
//             (direction of travel) and unit normal (points to the left); height of the centre
//             line (m); gradient along the road (rise per metre forward); banking (drop per metre
//             to the left, so positive = left side low); and how banked it is as a share of
//             BANK_MAX (0-1).
//   width   - road width in metres.
//   length  - lap length in metres.
//   pads    - Treat Strips as { index, offset }: the sample each starts at, and
//             how far its middle sits from the centre line (m, + is left).
//   jumps   - sample index where each jump ramp starts.
//   bags    - sample index of each row of Treat Bags.
//   hazards - the track's hazards (see the builders in config.js), each with index added:
//             the sample it starts at.
//   tunnels - each { index, length }: the sample a tunnel starts at and how many samples long it is.
//   branches - shortcuts and alternate routes, each { from, to, width, samples, pad }:
//             the main-loop samples where it leaves and rejoins, its road width (m), its own
//             samples (like the main ones, plus main: the main-loop sample each counts as for
//             progress), and the sample its Treat Strip starts at (null = none). Also margin: the
//             run-off between its road edge and wall (m), and lift: above 0 for a skyway, whose
//             samples carry high (it is up in the air there) and air (no road there yet), and
//             side: which side of the main road a skyway's pad is on (1 left, -1 right).
export function buildTrack({ points, width, pads, jumps, bags, hazards = [], branches = [], hills = [], tunnels = [] }) {
  // Cuts a curve through the given [x, z] points into evenly spaced samples.
  const cut = (through, closed) => {
    const curve = new CatmullRomCurve3(through.map(([x, z]) => new Vector3(x, 0, z)), closed, 'centripetal');
    const count = Math.round(curve.getLength() / SAMPLE_SPACING);
    const pts = curve.getSpacedPoints(count); // count + 1 points; on a closed curve the last equals the first
    const out = [];
    for (let i = 0; i < count; i++) {
      const a = pts[i], b = pts[i + 1];
      const len = Math.hypot(b.x - a.x, b.z - a.z);
      const tx = (b.x - a.x) / len, tz = (b.z - a.z) / len;
      out.push({ x: a.x, z: a.z, tx, tz, nx: tz, nz: -tx });
    }
    return { samples: out, length: curve.getLength() };
  };
  // Gives every sample of a road its height, gradient and banking.
  //   road   - the samples; closed - whether the last joins the first; roadWidth - its width (m)
  //   baseAt - (sample index) => the road's height there before banking (m)
  const shape = (road, closed, roadWidth, baseAt) => {
    const count = road.length;
    const get = (i) => (closed ? road[((i % count) + count) % count] : road[Math.max(0, Math.min(count - 1, i))]);
    // How fast the heading turns at each sample (rad per metre; positive = turning left).
    const turn = road.map((a, i) => { const b = get(i + 1); return Math.atan2(b.tx * a.tz - b.tz * a.tx, a.tx * b.tx + a.tz * b.tz) / SAMPLE_SPACING; });
    // The average of a per-sample value over the samples around i.
    const smooth = (values, i) => {
      let total = 0;
      for (let j = -BANK_WINDOW; j <= BANK_WINDOW; j++) total += values[closed ? ((i + j) % count + count) % count : Math.max(0, Math.min(count - 1, i + j))];
      return total / (2 * BANK_WINDOW + 1);
    };
    // Banking wanted at each sample, as a signed share of BANK_MAX (-1 to 1; positive = left side low), from the averaged turn.
    const wanted = road.map((_, i) => {
      const average = smooth(turn, i);
      return Math.sign(average) * Math.max(0, Math.min(1, (Math.abs(average) - BANK_FROM) / (BANK_FULL - BANK_FROM)));
    });
    road.forEach((sample, i) => {
      const share = smooth(wanted, i); // averaged again, so the road twists gradually even where the turn flips
      sample.slope = Math.tan(BANK_MAX * share);
      sample.bank = Math.abs(share);
      sample.y = baseAt(i) + (roadWidth / 2 + OFFROAD_MARGIN) * Math.abs(sample.slope); // lifted so the inside wall stays at the base height
    });
    road.forEach((sample, i) => { sample.grade = (get(i + 1).y - sample.y) / SAMPLE_SPACING; });
  };
  // The height the hills give at a lap fraction: smooth between the listed points, level elsewhere.
  const hillAt = (fraction) => {
    if (!hills.length) return 0;
    const next = hills.findIndex(([at]) => at > fraction);
    if (next <= 0) return hills.at(next)[1]; // before the first point or after the last: level at the last height
    const [a, ha] = hills[next - 1], [b, hb] = hills[next], u = (fraction - a) / (b - a);
    return ha + (hb - ha) * u * u * (3 - 2 * u);
  };
  const { samples, length } = cut(points, true);
  const sampleCount = samples.length;
  if (!jumps) {
    // Not placed by hand: jumps go on the two straightest stretches, a row of Treat Bags
    // just before each jump and one between them, and Treat Strips after each jump and between.
    jumps = straightestSpots(samples);
    const [j1, j2] = jumps;
    const wrap = (f) => ((f % 1) + 1) % 1; // keeps a lap fraction within 0-1
    bags = [wrap(j1 - 0.06), wrap(j2 - 0.06), wrap((j2 + j1 + 1) / 2)];
    pads = [{ at: wrap(j1 + 0.1), offset: -7 }, { at: wrap(j2 + 0.1), offset: 7 }, { at: (j1 + j2) / 2, offset: 0 }];
  }
  const at = (fraction) => Math.floor(fraction * sampleCount); // lap fraction to sample index
  // Each jump sits on a rise: the road climbs to the ramp, the gap after it drops away to the
  // floor underneath, and the road comes back down after the landing.
  const gapEnd = RAMP_SAMPLES + WATER_SAMPLES; // samples from the foot of the ramp to the far side of the gap
  const riseAt = (i) => Math.max(0, ...jumps.map((f) => {
    const d = ((i - at(f)) % sampleCount + sampleCount) % sampleCount, before = sampleCount - d; // samples past the ramp's foot, and samples short of it
    const u = before <= JUMP_APPROACH ? 1 - before / JUMP_APPROACH : d <= gapEnd ? 1 : Math.max(0, 1 - (d - gapEnd) / JUMP_DESCENT);
    return JUMP_RISE * u * u * (3 - 2 * u);
  }));
  shape(samples, true, width, (i) => hillAt(i / sampleCount) + riseAt(i));
  const beside = (index, out) => { const s = samples[index]; return [s.x + s.nx * out, s.z + s.nz * out]; }; // a point out metres left of sample index
  return {
    samples, width, length,
    pads: pads.map((p) => ({ index: at(p.at), offset: p.offset })), jumps: jumps.map(at), bags: bags.map(at),
    hazards: hazards.map((h) => ({ ...h, index: at(h.at) })),
    tunnels: tunnels.map(([f, length]) => ({ index: at(f), length })),
    branches: branches.map((def) => {
      const from = at(def.from), to = at(def.to);
      // A skyway starts out in the run-off and runs parallel to the main road while karts are on its pad and in the air after it.
      const out = def.lift ? def.side * (width / 2 + SKY_PAD_OUT) : 0;
      const entry = def.lift ? [beside((from + SKY_PAD_SAMPLES + SKY_GAP_SAMPLES + 1) % sampleCount, out)] : [];
      const path = cut([beside(from, out), ...entry, ...def.via.map(([f, o]) => beside(at(f), o)), beside(to, 0)], false).samples;
      // Each branch sample counts as the main-loop sample the same share of the way from "from" to "to", so progress keeps counting.
      path.forEach((sample, i) => { sample.main = from + Math.floor((to - from) * i / path.length); });
      // Its height runs evenly from the main road's height where it leaves to the height where it rejoins.
      shape(path, false, def.width ?? width, (i) => samples[from].y + (samples[to].y - samples[from].y) * i / path.length);
      // Near each end, ease its surface into the main road's there, so the two meet without a step even on a banked turn.
      const blend = 12; // how many samples from each end the easing reaches
      path.forEach((sample, i) => {
        const fromEnd = Math.min(i, path.length - 1 - i);
        if (fromEnd >= blend) return;
        const anchor = i < blend ? from : to;
        let near = samples[anchor]; // the main-loop sample closest to this one, searched round the junction
        for (let j = anchor - blend; j <= anchor + blend; j++) {
          const m = samples[((j % sampleCount) + sampleCount) % sampleCount];
          if ((m.x - sample.x) ** 2 + (m.z - sample.z) ** 2 < (near.x - sample.x) ** 2 + (near.z - sample.z) ** 2) near = m;
        }
        const lateral = (sample.x - near.x) * near.nx + (sample.z - near.z) * near.nz, w = 1 - fromEnd / blend;
        sample.y += (near.y - lateral * near.slope - sample.y) * w;
        sample.slope += (near.slope - sample.slope) * w;
      });
      if (def.lift) {
        // A skyway: everything between the spring pad and the exit is lifted. high marks those samples,
        // air the ones just after the pad where there is no road yet.
        path.forEach((sample, i) => {
          if (i < SKY_PAD_SAMPLES || i >= path.length - SKY_EXIT_SAMPLES) return;
          sample.y += def.lift;
          sample.high = true;
          sample.air = i < SKY_PAD_SAMPLES + SKY_GAP_SAMPLES;
        });
      }
      path.forEach((sample, i) => {
        const next = path[Math.min(path.length - 1, i + 1)];
        sample.grade = next.high === sample.high ? (next.y - sample.y) / SAMPLE_SPACING : 0; // the step up to or down from a skyway is a cliff, not a slope
      });
      return { from, to, width: def.width ?? width, samples: path, pad: def.pad ? Math.floor(path.length / 2) : null,
        lift: def.lift ?? 0, side: def.side ?? 0, margin: def.lift ? SKY_MARGIN : OFFROAD_MARGIN };
    }),
  };
}

// Works out where a track's room and scenery stand in the world (see room and scenery in TRACKS, config.js).
// Returns:
//   minX, maxX, minZ, maxZ - the track's bounding box (m)
//   x0, z0, w, l           - the room: its corner with the smallest x and z, and its size along x and z (m)
//   pieces                 - the scenery, each with x and z (world position) and turn (rad) filled in.
//                            A piece with no turn of its own faces into the room, away from the nearest
//                            wall, or faces the road if it was placed with at/out.
export function layoutRoom(track, { room, scenery = [] }) {
  const xs = track.samples.map((s) => s.x), zs = track.samples.map((s) => s.z);
  const minX = Math.min(...xs), maxX = Math.max(...xs), minZ = Math.min(...zs), maxZ = Math.max(...zs);
  const x0 = minX - room.margin, z0 = minZ - room.margin, w = maxX - minX + 2 * room.margin, l = maxZ - minZ + 2 * room.margin;
  const n = track.samples.length;
  const pieces = scenery.map((p) => {
    if (p.at != null) {
      // Placed beside (or, with out 0, over) the road; faces the road, or along it when over it.
      const s = track.samples[Math.floor(p.at * n) % n];
      const facing = p.out ? Math.atan2(-Math.sign(p.out) * s.nx, -Math.sign(p.out) * s.nz) : Math.atan2(s.tx, s.tz);
      return { ...p, x: s.x + s.nx * p.out, z: s.z + s.nz * p.out, turn: p.turn == null ? facing : p.turn * Math.PI / 180 };
    }
    // Facing into the room, away from the nearest wall.
    const walls = [[p.z - z0, 0], [z0 + l - p.z, Math.PI], [p.x - x0, Math.PI / 2], [x0 + w - p.x, -Math.PI / 2]]; // [distance to the wall, turn that faces away from it]
    const inward = walls.sort((a, b) => a[0] - b[0])[0][1];
    return { ...p, turn: p.turn == null ? inward : p.turn * Math.PI / 180 };
  });
  return { minX, maxX, minZ, maxZ, x0, z0, w, l, pieces };
}

// Finds where a point is relative to the track.
//   on   - the branch the point was on last frame (index into track.branches), or -1. Only matters for skyways:
//          their elevated part can only be reached from the skyway itself, never from the road underneath.
//   hint - the main-loop sample index found last frame; only nearby main samples, and
//          branches that run past there, are checked. Pass null to search everything.
// Returns { index, lateral, branch, at, sample }:
//   index   - nearest main-loop sample; on a branch, the main sample that spot counts as
//   lateral - signed distance from the centre line of the road it is on (m, positive = left)
//   branch  - the branch it is on (an entry of track.branches), or null on the main loop
//   at      - on a branch, the index of the nearest branch sample
//   sample  - the nearest sample itself
export function locate(track, x, z, hint, on = -1) {
  const n = track.samples.length;
  const from = hint == null ? 0 : hint - LOCATE_WINDOW;
  const count = hint == null ? n : 2 * LOCATE_WINDOW + 1;
  let best = { dist: Infinity };
  const consider = (sample, index, branch, at) => {
    const dist = (x - sample.x) ** 2 + (z - sample.z) ** 2;
    if (dist < best.dist) best = { dist, sample, index, branch, at };
  };
  const sky = track.branches?.[on]?.lift ? track.branches[on] : null; // the skyway the point is on, if any
  if (sky) {
    sky.samples.forEach((sample, at) => consider(sample, sample.main, sky, at));
    if (!best.sample.high) best = { dist: Infinity }; // at its pad or its exit: the roads below count too
  }
  if (best.dist === Infinity) {
    for (let j = 0; j < count; j++) {
      const i = (((from + j) % n) + n) % n;
      consider(track.samples[i], i, null, null);
    }
    track.branches?.forEach((b, number) => {
      if (hint != null && (hint < b.from - LOCATE_WINDOW || hint > b.to + LOCATE_WINDOW)) return; // this branch is elsewhere on the lap
      b.samples.forEach((sample, at) => {
        if (b.lift) {
          if (sample.high) return; // only reachable from the skyway itself
          const exit = at >= SKY_PAD_SAMPLES;
          if (exit && number !== on) return; // its exit is where it lands on the main road: only karts coming off it are there
          if (!exit && Math.abs((x - sample.x) * sample.nx + (z - sample.z) * sample.nz) > b.width / 2) return; // only on the pad itself, not beside it
        }
        consider(sample, sample.main, b, at);
      });
    });
  }
  const { sample, index, branch, at } = best;
  return { index, lateral: (x - sample.x) * sample.nx + (z - sample.z) * sample.nz, branch, at, sample };
}

// The road surface under a point: { y, grade, slope } - its height (m), and the gradient and
// banking of the road there (see samples in buildTrack). hint and on are as for locate.
export function groundAt(track, x, z, hint, on = -1) {
  const { sample: s, lateral, branch } = locate(track, x, z, hint, on);
  const reach = (branch?.width ?? track.width) / 2 + (branch?.margin ?? OFFROAD_MARGIN);
  const along = (x - s.x) * s.tx + (z - s.z) * s.tz; // how far past the sample the point is, along the road
  return { y: s.y + along * s.grade - Math.max(-reach, Math.min(reach, lateral)) * s.slope, grade: s.grade, slope: s.slope };
}
