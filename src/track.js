// Track maths. No rendering here, so it runs in the browser, in tests and on the server.
import { CatmullRomCurve3, Vector3 } from 'three';
import { LOCATE_WINDOW, SAMPLE_SPACING, RAMP_SAMPLES, WATER_SAMPLES } from './config.js';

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
//   samples - array of { x, z, tx, tz, nx, nz }: position, unit tangent
//             (direction of travel) and unit normal (points to the left).
//   width   - road width in metres.
//   length  - lap length in metres.
//   pads    - Treat Strips as { index, offset }: the sample each starts at, and
//             how far its middle sits from the centre line (m, + is left).
//   jumps   - sample index where each jump ramp starts.
//   bags    - sample index of each row of Treat Bags.
//   hazards - the track's hazards (see the builders in config.js), each with index added:
//             the sample it starts at.
export function buildTrack({ points, width, pads, jumps, bags, hazards = [] }) {
  const curve = new CatmullRomCurve3(points.map(([x, z]) => new Vector3(x, 0, z)), true, 'centripetal');
  const sampleCount = Math.round(curve.getLength() / SAMPLE_SPACING);
  const pts = curve.getSpacedPoints(sampleCount); // sampleCount + 1 points; last equals first
  const samples = [];
  for (let i = 0; i < sampleCount; i++) {
    const a = pts[i], b = pts[i + 1];
    const len = Math.hypot(b.x - a.x, b.z - a.z);
    const tx = (b.x - a.x) / len, tz = (b.z - a.z) / len;
    samples.push({ x: a.x, z: a.z, tx, tz, nx: tz, nz: -tx });
  }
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
  return {
    samples, width, length: curve.getLength(),
    pads: pads.map((p) => ({ index: at(p.at), offset: p.offset })), jumps: jumps.map(at), bags: bags.map(at),
    hazards: hazards.map((h) => ({ ...h, index: at(h.at) })),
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
//   hint - the sample index found last frame; only nearby samples are checked.
//          Pass null to search the whole track.
// Returns { index, lateral }: nearest sample, and signed distance from the
// centre line in metres (positive = left of the direction of travel).
export function locate(track, x, z, hint) {
  const n = track.samples.length;
  const from = hint == null ? 0 : hint - LOCATE_WINDOW;
  const count = hint == null ? n : 2 * LOCATE_WINDOW + 1;
  let index = 0, bestDist = Infinity;
  for (let j = 0; j < count; j++) {
    const i = (((from + j) % n) + n) % n;
    const s = track.samples[i];
    const dist = (x - s.x) ** 2 + (z - s.z) ** 2;
    if (dist < bestDist) { bestDist = dist; index = i; }
  }
  const s = track.samples[index];
  return { index, lateral: (x - s.x) * s.nx + (z - s.z) * s.nz };
}
