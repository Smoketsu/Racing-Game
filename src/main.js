// Scene setup, the placeholder cat karts, the HUD and the game loop.
import * as THREE from 'three';
import * as C from './config.js';
import { buildTrack, locate } from './track.js';
import { chargeLevel } from './kart.js';
import { createRace, stepRace } from './race.js';
import { input } from './input.js';

const track = buildTrack(C.TRACK); // physics view of the track
let race = createRace(track); // the current race; replaced when the player taps Race again
window.__race = () => race; // exposed for debugging from the browser console

// ---- Renderer, scene, camera ----
const renderer = new THREE.WebGLRenderer({ antialias: true });
renderer.setPixelRatio(Math.min(devicePixelRatio, C.MAX_PIXEL_RATIO));
document.body.prepend(renderer.domElement);
const scene = new THREE.Scene();
scene.background = new THREE.Color('#ffe9c9'); // warm kitchen-wall cream
scene.fog = new THREE.Fog('#ffe9c9', 180, 650); // hides the far edge of the counter
const camera = new THREE.PerspectiveCamera(C.CAM_FOV, 1, 0.5, 900);
scene.add(new THREE.HemisphereLight('#ffffff', '#ffd9a8', 1.6));
const sun = new THREE.DirectionalLight('#ffffff', 2); // gives the toon shading its light side
sun.position.set(40, 80, 20);
scene.add(sun);

function resize() {
  renderer.setSize(innerWidth, innerHeight);
  camera.aspect = innerWidth / innerHeight;
  camera.updateProjectionMatrix();
}
addEventListener('resize', resize);
resize();

// ---- Anime look: 3-band toon shading plus black outlines ----
const bands = new THREE.DataTexture(new Uint8Array([110, 190, 255]), 3, 1, THREE.RedFormat); // dark, mid, light
bands.minFilter = bands.magFilter = THREE.NearestFilter;
bands.needsUpdate = true;
const outlineMat = new THREE.MeshBasicMaterial({ color: '#3a2a1a', side: THREE.BackSide });

// Makes a toon-shaded mesh. outline is the outline thickness as a scale factor (0 = none).
function toon(geometry, color, outline = 1.08) {
  const mesh = new THREE.Mesh(geometry, new THREE.MeshToonMaterial({ color, gradientMap: bands }));
  if (outline) mesh.add(new THREE.Mesh(geometry, outlineMat)).scale.setScalar(outline);
  return mesh;
}

// ---- Track meshes ----
// Builds a strip that follows the track. a and b are [offset, height] pairs:
// offset is metres left of the centre line, height is metres above ground.
// start and count pick which samples it covers (default: the whole lap).
// dash, if set, leaves gaps: dash samples drawn, dash samples skipped. Stripes
// flashing past are what make the ground look fast.
function ribbon(a, b, color, start = 0, count = track.samples.length, dash = 0) {
  const n = track.samples.length;
  const pos = [], idx = [];
  for (let i = 0; i <= count; i++) {
    const s = track.samples[(start + i) % n];
    pos.push(s.x + s.nx * a[0], a[1], s.z + s.nz * a[0], s.x + s.nx * b[0], b[1], s.z + s.nz * b[0]);
    if (i < count && !(dash && Math.floor(i / dash) % 2)) idx.push(2 * i, 2 * i + 1, 2 * i + 2, 2 * i + 1, 2 * i + 3, 2 * i + 2);
  }
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  geo.setIndex(idx);
  scene.add(new THREE.Mesh(geo, new THREE.MeshBasicMaterial({ color, side: THREE.DoubleSide })));
}
const half = track.width / 2; // centre line to road edge
const wall = half + C.OFFROAD_MARGIN; // centre line to wall
ribbon([-half, 0.02], [half, 0.02], '#6b5b95'); // road
ribbon([-0.25, 0.04], [0.25, 0.04], '#ffffff', 0, undefined, 2); // dashed centre line
for (const side of [-1, 1]) {
  ribbon([side * half, 0.04], [side * (half - 1), 0.04], '#ffffff'); // kerb
  ribbon([side * half, 0.05], [side * (half - 1), 0.05], '#ff6f61', 0, undefined, 1); // kerb stripes
  ribbon([side * (wall - 0.05), 0.35], [side * (wall - 0.05), 0.85], '#ff9d3c', 0, undefined, 2); // wall stripes
  ribbon([side * wall, 0], [side * wall, 1.2], '#fff4e0'); // wall
  ribbon([side * wall, 1.2], [side * (wall + 0.5), 1.2], '#3a2a1a'); // wall top, reads as an outline
}
ribbon([-half, 0.045], [half, 0.045], '#ffffff', 0, 1); // start / finish line
for (const j of track.jumps) {
  // Ramp: one sloped panel across the road, from the ground up to rampTop.
  const a = track.samples[j], b = track.samples[(j + C.RAMP_SAMPLES) % track.samples.length]; // ramp foot and ramp lip
  const rampTop = 1.2; // height of the ramp lip (m)
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.Float32BufferAttribute([
    a.x - a.nx * half, 0.06, a.z - a.nz * half, a.x + a.nx * half, 0.06, a.z + a.nz * half,
    b.x - b.nx * half, rampTop, b.z - b.nz * half, b.x + b.nx * half, rampTop, b.z + b.nz * half,
  ], 3));
  geo.setIndex([0, 1, 2, 1, 3, 2]);
  scene.add(new THREE.Mesh(geo, new THREE.MeshBasicMaterial({ color: '#ff9d3c', side: THREE.DoubleSide })));
  ribbon([-half, 0.05], [half, 0.05], '#4fc3f7', j + C.RAMP_SAMPLES, C.WATER_SAMPLES); // sink water to jump over
}
for (const p of track.pads) {
  ribbon([p.offset - C.PAD_WIDTH / 2, 0.05], [p.offset + C.PAD_WIDTH / 2, 0.05], '#ffd23f', p.index, C.PAD_SAMPLES); // Treat Strip
}

// Countertop: one big checkered plane.
const tile = document.createElement('canvas');
tile.width = tile.height = 2;
const tctx = tile.getContext('2d');
tctx.fillStyle = '#bfe3d0'; tctx.fillRect(0, 0, 2, 2);
tctx.fillStyle = '#a8d5be'; tctx.fillRect(0, 0, 1, 1); tctx.fillRect(1, 1, 1, 1);
const tiles = new THREE.CanvasTexture(tile);
tiles.magFilter = THREE.NearestFilter;
tiles.wrapS = tiles.wrapT = THREE.RepeatWrapping;
tiles.repeat.set(80, 80);
const counter = new THREE.Mesh(new THREE.PlaneGeometry(1600, 1600), new THREE.MeshBasicMaterial({ map: tiles, depthWrite: false })); // drawn first with no depth, so the road just above it never flickers through
counter.renderOrder = -1;
counter.rotation.x = -Math.PI / 2;
counter.position.set(16, 0, 150); // roughly the middle of the track
scene.add(counter);

// Giant kitchen props scattered beside the track, for scale. Decoration only.
const propColors = ['#ff6f61', '#ffd23f', '#88b04b', '#92a8d1', '#f7cac9'];
for (let i = 0; i < 60; i++) {
  const x = 16 + (Math.random() - 0.5) * 520, z = 150 + (Math.random() - 0.5) * 520;
  const size = 6 + Math.random() * 10; // prop width in metres
  if (Math.abs(locate(track, x, z, null).lateral) < wall + size) continue; // would block the road
  const shape = [
    new THREE.CylinderGeometry(size / 2, size / 2, size * 1.2, 16), // mug / tin
    new THREE.BoxGeometry(size, size * 0.8, size * 0.6), // toaster / carton
    new THREE.SphereGeometry(size / 2, 16, 12), // fruit
  ][i % 3];
  const prop = toon(shape, propColors[i % propColors.length], 1.03);
  prop.position.set(x, size * 0.4, z);
  prop.rotation.y = Math.random() * Math.PI;
  scene.add(prop);
}

// ---- Placeholder cats in Cardboard Boxes (primitives until real models in milestone 5) ----
const SPARK_COLORS = ['#ffffff', '#4fc3f7', '#ff7043']; // drift spark colour for charge level 0, 1, 2
const eyeMat = new THREE.MeshBasicMaterial({ color: '#3a2a1a' });
const shadowMat = new THREE.MeshBasicMaterial({ color: '#000', transparent: true, opacity: 0.25 });
const shieldMat = new THREE.MeshBasicMaterial({ color: '#c9995c', transparent: true, opacity: 0.35, depthWrite: false });
const dotMat = new THREE.MeshBasicMaterial({ color: '#ff1744' });

// Builds one cat-in-a-box for a driver from C.DRIVERS. Returns:
//   group  - moves and turns with the kart; +Z is forward
//   body   - everything but the shadow; leans, hops and pitches
//   sparks - the two drift sparks at the rear wheels
//   flame  - the boost flame
//   shadow - the blob shadow, kept on the ground during jumps
//   shield - Box Fort bubble, shown while shielded
//   dot    - Laser Pointer dot in front of the kart, shown while it is being lasered
//   hop    - time left in this kart's drift-start hop (s)
//   wasDrifting - whether it was drifting last frame, to spot a drift starting
function makeKart(driver) {
  const group = new THREE.Group();
  const body = new THREE.Group();
  group.add(body);
  const part = (mesh, x, y, z, parent = body) => { mesh.position.set(x, y, z); parent.add(mesh); return mesh; };
  part(toon(new THREE.BoxGeometry(2, 1, 2.6), driver.box), 0, 0.9, 0); // cardboard box
  for (const [x, z] of [[-1.1, 0.9], [1.1, 0.9], [-1.1, -0.9], [1.1, -0.9]]) {
    part(toon(new THREE.CylinderGeometry(0.45, 0.45, 0.35, 12), '#3a2a1a', 0), x, 0.45, z).rotation.z = Math.PI / 2; // wheel
  }
  part(toon(new THREE.SphereGeometry(0.75, 16, 12), driver.fur), 0, 1.6, -0.1).scale.set(1, 1.1, 1); // cat body
  part(toon(new THREE.SphereGeometry(0.45, 12, 10), '#ffffff', 0), 0, 1.55, 0.42); // white bib
  const head = part(toon(new THREE.SphereGeometry(0.6, 16, 12), driver.fur), 0, 2.6, 0.1);
  for (const x of [-0.35, 0.35]) {
    part(toon(new THREE.ConeGeometry(0.22, 0.45, 4), driver.fur), x, 0.55, 0, head); // ear
    part(new THREE.Mesh(new THREE.SphereGeometry(0.08, 8, 6), eyeMat), x * 0.65, 0.08, 0.55, head); // eye
  }
  part(toon(new THREE.SphereGeometry(0.2, 8, 6), '#ffffff', 0), 0, -0.15, 0.5, head); // white chin
  const sparks = [-1.1, 1.1].map((x) =>
    part(new THREE.Mesh(new THREE.SphereGeometry(0.3, 8, 6), new THREE.MeshBasicMaterial()), x, 0.3, -1.4));
  const flame = part(new THREE.Mesh(new THREE.ConeGeometry(0.5, 1.8, 8), new THREE.MeshBasicMaterial({ color: '#ffd23f' })), 0, 0.9, -2.1);
  flame.rotation.x = -Math.PI / 2; // points backwards
  const shadow = part(new THREE.Mesh(new THREE.CircleGeometry(1.7, 16), shadowMat), 0, 0.06, 0, group); // blob shadow instead of real shadows, for phone performance
  shadow.rotation.x = -Math.PI / 2;
  const shield = part(new THREE.Mesh(new THREE.SphereGeometry(2.3, 16, 12), shieldMat), 0, 1.4, 0, group);
  const dot = part(new THREE.Mesh(new THREE.SphereGeometry(0.35, 8, 6), dotMat), 0, 0.3, 5, group);
  scene.add(group);
  return { group, body, sparks, flame, shadow, shield, dot, hop: 0, wasDrifting: false };
}
const models = C.DRIVERS.map(makeKart); // models[i] draws race.karts[i]

// ---- Treat Bags and loose items ----
const bagModels = race.bags.map((bag) => { // bagModels[i] draws race.bags[i]; bags sit in the same places every race
  const mesh = toon(new THREE.BoxGeometry(1.6, 1.6, 1.6), '#ffd23f');
  mesh.position.set(bag.x, 1.5, bag.z);
  scene.add(mesh);
  return mesh;
});
// How each loose item looks: its shape and colour.
const OBJECT_LOOKS = {
  yarn: [new THREE.SphereGeometry(1, 12, 10), '#ff5d8f'],
  hairball: [new THREE.SphereGeometry(0.9, 10, 8), '#7a5c3a'],
  cucumber: [new THREE.CapsuleGeometry(0.45, 1.6, 4, 10), '#4caf50'],
};
const objectModels = new Map(); // loose item (from race.objects) -> its mesh

// ---- HUD ----
const hud = document.getElementById('hud'); // place, lap and time, top left
const big = document.getElementById('big'); // countdown numbers and GO!
const results = document.getElementById('results'); // finish panel
const standings = document.getElementById('standings'); // the list inside the finish panel
const lines = document.getElementById('lines'); // full-screen anime speed-line overlay
const itemButton = document.getElementById('item'); // shows the held item's icon
let shownItem = null; // item currently shown on the button, so it is only updated on change
const ordinal = (place) => ['1st', '2nd', '3rd'][place - 1] ?? `${place}th`;
let shownFinishers = -1; // how many finishers the results list currently shows, so it is only rebuilt when that changes

document.getElementById('again').addEventListener('click', () => {
  race = createRace(track);
  firstFrame = true;
});

// ---- Game loop ----
const camTarget = new THREE.Vector3(); // where the camera wants to be this frame
let last = performance.now(); // time of the previous frame (ms)
let firstFrame = true; // snap the camera into place instead of gliding on frame one

function frame(now) {
  const dt = Math.min((now - last) / 1000, C.MAX_FRAME_TIME); // seconds since last frame, capped
  last = now;
  stepRace(race, input, dt);
  const kart = race.karts[0]; // the player's kart
  const ease = (rate) => 1 - Math.exp(-rate * dt); // frame-rate independent smoothing factor

  race.karts.forEach((k, i) => {
    const m = models[i];
    m.group.position.set(k.x, k.y, k.z);
    m.shadow.position.y = 0.06 - k.y; // stays on the ground while the kart jumps
    m.body.rotation.y = k.stunTime > 0 ? k.stunTime * 14 : 0; // spin while spun out
    m.shield.visible = k.shieldTime > 0;
    m.dot.visible = k.laserTime > 0;
    m.group.rotation.y = k.heading;
    m.body.rotation.z = k.steer * C.BODY_ROLL;
    m.body.rotation.x += ((k.boostTime > 0 ? -C.BOOST_PITCH : 0) - m.body.rotation.x) * ease(8);
    if (k.driftDir && !m.wasDrifting) m.hop = C.HOP_TIME;
    m.wasDrifting = k.driftDir !== 0;
    m.hop = Math.max(0, m.hop - dt);
    m.body.position.y = Math.sin(Math.PI * m.hop / C.HOP_TIME) * C.HOP_HEIGHT;
    for (const s of m.sparks) {
      s.visible = k.driftDir !== 0;
      s.material.color.set(SPARK_COLORS[chargeLevel(k.driftTime)]);
      s.scale.setScalar(0.6 + Math.random() * 0.8); // flicker
    }
    m.flame.visible = k.boostTime > 0;
  });

  race.bags.forEach((bag, i) => {
    bagModels[i].visible = bag.respawn === 0;
    bagModels[i].rotation.y += dt * 2;
  });
  for (const o of race.objects) {
    if (!objectModels.has(o)) {
      const mesh = toon(...OBJECT_LOOKS[o.type]);
      if (o.type === 'cucumber') mesh.rotation.z = Math.PI / 2; // lying on its side
      scene.add(mesh);
      objectModels.set(o, mesh);
    }
    objectModels.get(o).position.set(o.x, 1, o.z);
  }
  for (const [o, mesh] of objectModels) {
    if (!race.objects.includes(o)) { scene.remove(mesh); objectModels.delete(o); }
  }

  const fx = Math.sin(kart.travel), fz = Math.cos(kart.travel); // unit direction of travel; the camera sits behind this, so slides show the kart's side
  camTarget.set(kart.x - fx * C.CAM_DISTANCE, C.CAM_HEIGHT, kart.z - fz * C.CAM_DISTANCE);
  camera.position.lerp(camTarget, firstFrame ? 1 : ease(C.CAM_FOLLOW));
  camera.lookAt(kart.x + fx * C.CAM_LOOK_AHEAD, 1.5, kart.z + fz * C.CAM_LOOK_AHEAD);
  const pace = Math.min(Math.abs(kart.speed) / C.MAX_SPEED, 1); // speed as a share of normal top speed (0-1)
  const boosting = kart.boostTime > 0;
  camera.fov += ((boosting ? C.CAM_BOOST_FOV : C.CAM_FOV + (C.CAM_SPEED_FOV - C.CAM_FOV) * pace) - camera.fov) * ease(5);
  lines.style.opacity = boosting ? C.SPEED_LINES_OPACITY[1]
    : Math.max(0, (pace - C.SPEED_LINES_FROM) / (1 - C.SPEED_LINES_FROM)) * C.SPEED_LINES_OPACITY[0];
  lines.style.transform = `rotate(${Math.random() * 360}deg)`; // new random angle each frame makes the lines flicker
  camera.updateProjectionMatrix();
  firstFrame = false;

  const lap = Math.max(1, Math.min(C.LAPS, Math.floor(kart.progress / track.samples.length) + 1)); // lap the player is on
  const icon = kart.item ? C.ITEMS[kart.item].icon : ''; // the held item's icon, or nothing
  hud.textContent = `${ordinal(kart.place)} / ${race.karts.length} · Lap ${lap}/${C.LAPS} · ${race.time.toFixed(1)}s ${icon}`;
  if (kart.item !== shownItem) {
    shownItem = kart.item;
    itemButton.textContent = icon;
    itemButton.setAttribute('aria-label', kart.item ? `Use item: ${kart.item}` : 'Item (none held)');
  }
  big.textContent = race.phase === 'countdown' ? Math.ceil(race.countdown) : race.time < 1 ? 'GO!' : '';

  results.hidden = race.phase !== 'finished';
  const finishers = race.karts.filter((k) => k.finishTime != null).length;
  if (race.phase !== 'finished') shownFinishers = -1;
  else if (finishers !== shownFinishers) {
    shownFinishers = finishers;
    standings.textContent = race.order
      .map((k) => `${ordinal(k.place)}  ${k.name}  ${k.finishTime != null ? k.finishTime.toFixed(1) + 's' : '...'}`).join('\n');
  }

  renderer.render(scene, camera);
  requestAnimationFrame(frame);
}
requestAnimationFrame(frame);
