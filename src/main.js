// Scene setup, the placeholder Nardy kart, and the game loop.
import * as THREE from 'three';
import * as C from './config.js';
import { buildTrack, locate } from './track.js';
import { createKart, stepKart, chargeLevel } from './kart.js';
import { input } from './input.js';

const track = buildTrack(C.TRACK); // physics view of the track
const kart = createKart(track); // the player's kart state
window.__kart = kart; // exposed for debugging from the browser console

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

// ---- Placeholder Nardy in his Cardboard Box (primitives until real models in milestone 5) ----
const kartMesh = new THREE.Group(); // moves with the kart; +Z is forward
const body = new THREE.Group(); // the part that swings sideways in a drift
kartMesh.add(body);
const part = (mesh, x, y, z, parent = body) => { mesh.position.set(x, y, z); parent.add(mesh); return mesh; };
part(toon(new THREE.BoxGeometry(2, 1, 2.6), '#c9995c'), 0, 0.9, 0); // cardboard box
for (const [x, z] of [[-1.1, 0.9], [1.1, 0.9], [-1.1, -0.9], [1.1, -0.9]]) {
  part(toon(new THREE.CylinderGeometry(0.45, 0.45, 0.35, 12), '#3a2a1a', 0), x, 0.45, z).rotation.z = Math.PI / 2; // wheel
}
part(toon(new THREE.SphereGeometry(0.75, 16, 12), '#f08a24'), 0, 1.6, -0.1).scale.set(1, 1.1, 1); // Nardy's body
part(toon(new THREE.SphereGeometry(0.45, 12, 10), '#ffffff', 0), 0, 1.55, 0.42); // white bib
const head = part(toon(new THREE.SphereGeometry(0.6, 16, 12), '#f08a24'), 0, 2.6, 0.1);
for (const x of [-0.35, 0.35]) {
  part(toon(new THREE.ConeGeometry(0.22, 0.45, 4), '#f08a24'), x, 0.55, 0, head); // ear
  part(new THREE.Mesh(new THREE.SphereGeometry(0.08, 8, 6), outlineMat), x * 0.65, 0.08, 0.55, head).material =
    new THREE.MeshBasicMaterial({ color: '#3a2a1a' }); // eye
}
part(toon(new THREE.SphereGeometry(0.2, 8, 6), '#ffffff', 0), 0, -0.15, 0.5, head); // white chin
const sparks = [-1.1, 1.1].map((x) =>
  part(new THREE.Mesh(new THREE.SphereGeometry(0.3, 8, 6), new THREE.MeshBasicMaterial()), x, 0.3, -1.4)); // drift sparks at the rear wheels
const flame = part(new THREE.Mesh(new THREE.ConeGeometry(0.5, 1.8, 8), new THREE.MeshBasicMaterial({ color: '#ffd23f' })), 0, 0.9, -2.1);
flame.rotation.x = -Math.PI / 2; // points backwards; shown while boosting
const shadow = part(new THREE.Mesh(new THREE.CircleGeometry(1.7, 16),
  new THREE.MeshBasicMaterial({ color: '#000', transparent: true, opacity: 0.25 })), 0, 0.06, 0, kartMesh);
shadow.rotation.x = -Math.PI / 2; // blob shadow instead of real shadows, for phone performance
scene.add(kartMesh);
const SPARK_COLORS = ['#ffffff', '#4fc3f7', '#ff7043']; // drift spark colour for charge level 0, 1, 2

// ---- Game loop ----
const hud = document.getElementById('hud');
const lines = document.getElementById('lines'); // full-screen anime speed-line overlay
const camTarget = new THREE.Vector3(); // where the camera wants to be this frame
let last = performance.now(); // time of the previous frame (ms)
let hop = 0; // time left in the drift-start hop (s)
let wasDrifting = false; // whether the kart was drifting last frame, to spot a drift starting
let firstFrame = true; // snap the camera into place instead of gliding on frame one

function frame(now) {
  const dt = Math.min((now - last) / 1000, C.MAX_FRAME_TIME); // seconds since last frame, capped
  last = now;
  stepKart(kart, input, track, dt);

  const fx = Math.sin(kart.travel), fz = Math.cos(kart.travel); // unit direction of travel; the camera sits behind this, so slides show the kart's side
  const ease = (rate) => 1 - Math.exp(-rate * dt); // frame-rate independent smoothing factor
  kartMesh.position.set(kart.x, 0, kart.z);
  kartMesh.rotation.y = kart.heading;
  body.rotation.z = kart.steer * C.BODY_ROLL;
  body.rotation.x += ((kart.boostTime > 0 ? -C.BOOST_PITCH : 0) - body.rotation.x) * ease(8);
  if (kart.driftDir && !wasDrifting) hop = C.HOP_TIME;
  wasDrifting = kart.driftDir !== 0;
  hop = Math.max(0, hop - dt);
  body.position.y = Math.sin(Math.PI * hop / C.HOP_TIME) * C.HOP_HEIGHT;
  for (const s of sparks) {
    s.visible = kart.driftDir !== 0;
    s.material.color.set(SPARK_COLORS[chargeLevel(kart.driftTime)]);
    s.scale.setScalar(0.6 + Math.random() * 0.8); // flicker
  }
  flame.visible = kart.boostTime > 0;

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

  hud.textContent = `${Math.round(Math.abs(kart.speed) * 3.6)} km/h`;
  renderer.render(scene, camera);
  requestAnimationFrame(frame);
}
requestAnimationFrame(frame);
