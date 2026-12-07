// Track maths. No rendering here, so it runs in tests and later on the server.
import { CatmullRomCurve3, Vector3 } from 'three';
import { LOCATE_WINDOW } from './config.js';

// Turns a track definition (see TRACK in config.js) into evenly spaced samples.
// Returns:
//   samples - array of { x, z, tx, tz, nx, nz }: position, unit tangent
//             (direction of travel) and unit normal (points to the left).
//   width   - road width in metres.
//   length  - lap length in metres.
//   pads    - Treat Strips as { index, offset }: the sample each starts at, and
//             how far its middle sits from the centre line (m, + is left).
//   jumps   - sample index where each jump ramp starts.
//   bags    - sample index of each row of Treat Bags.
export function buildTrack({ points, width, sampleCount, pads, jumps = [], bags = [] }) {
  const curve = new CatmullRomCurve3(points.map(([x, z]) => new Vector3(x, 0, z)), true, 'centripetal');
  const pts = curve.getSpacedPoints(sampleCount); // sampleCount + 1 points; last equals first
  const samples = [];
  for (let i = 0; i < sampleCount; i++) {
    const a = pts[i], b = pts[i + 1];
    const len = Math.hypot(b.x - a.x, b.z - a.z);
    const tx = (b.x - a.x) / len, tz = (b.z - a.z) / len;
    samples.push({ x: a.x, z: a.z, tx, tz, nx: tz, nz: -tx });
  }
  const at = (fraction) => Math.floor(fraction * sampleCount); // lap fraction to sample index
  return {
    samples, width, length: curve.getLength(),
    pads: pads.map((p) => ({ index: at(p.at), offset: p.offset })), jumps: jumps.map(at), bags: bags.map(at),
  };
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
