// Screens (menu, lobby, race, results), the 3D scene, HUD, minimap, sound triggers,
// multiplayer glue and the game loop.
import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { MeshoptDecoder } from 'three/addons/libs/meshopt_decoder.module.js';
import * as C from './config.js';
import { buildTrack, locate, layoutRoom, groundAt } from './track.js';
import { chargeLevel } from './kart.js';
import { createRace, stepRace, soloDrivers, applySnapshot, PHYSICS_FIELDS, moverAt, zoneOn } from './race.js';
import { input } from './input.js';
import { openSocket } from './net.js';
import { startSound, setEngine, sfx, toggleMute, setScreech, playMusic } from './sound.js';

const $ = (id) => document.getElementById(id);

// ---- Renderer, scene, camera ----
const renderer = new THREE.WebGLRenderer({ antialias: true });
renderer.setPixelRatio(Math.min(devicePixelRatio, C.MAX_PIXEL_RATIO));
document.body.prepend(renderer.domElement);
const scene = new THREE.Scene();
scene.background = new THREE.Color(); // set per track in showTrack
scene.fog = new THREE.Fog('#fff', 180, 650); // hides the far edge of the ground; colour set per track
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

// A dome round the camera that gives the sky a soft gradient; coloured per track in showTrack.
const skyDome = new THREE.Mesh(new THREE.SphereGeometry(800, 24, 12),
  new THREE.MeshBasicMaterial({ vertexColors: true, side: THREE.BackSide, fog: false, depthWrite: false }));
skyDome.renderOrder = -10; // behind everything
skyDome.frustumCulled = false;
scene.add(skyDome);

// ---- Anime look: 3-band toon shading plus dark outlines ----
const bands = new THREE.DataTexture(new Uint8Array([110, 190, 255]), 3, 1, THREE.RedFormat); // dark, mid, light
bands.minFilter = bands.magFilter = THREE.NearestFilter;
bands.needsUpdate = true;
const outlineMat = new THREE.MeshBasicMaterial({ color: '#3a2a1a', side: THREE.BackSide });

// Makes a toon-shaded mesh. outline is the outline thickness as a scale factor (0 = none).
function toon(geometry, color, outline = 1.08) {
  const mesh = new THREE.Mesh(geometry, new THREE.MeshToonMaterial({ color, gradientMap: bands }));
  if (outline) {
    const hull = new THREE.Mesh(geometry, outlineMat); // slightly bigger copy drawn inside-out: shows as a dark rim round the shape
    hull.scale.setScalar(outline); // (this used to scale the shape itself by mistake, leaving no rim)
    mesh.add(hull);
  }
  return mesh;
}

// ---- 3D models ----
// Models are optional: everything is first drawn with simple shapes, and swapped for
// the model once (and if) its file has loaded.
// embedded: model id -> the .glb file as base64 text, when the models are built into the page
// (window.MODEL_DATA). Only used on hosts that cannot serve .glb files and block fetch; undefined otherwise.
const embedded = window.MODEL_DATA;
if (embedded) window.createImageBitmap = undefined; // makes the loader read textures through <img>, which such hosts allow, instead of fetch
const loader = new GLTFLoader().setMeshoptDecoder(MeshoptDecoder);
// templates: model id -> { object, size } once loaded, or null if the file is missing.
//   object - the model, turned to face +Z, centred, with its underside at height 0
//   size   - its width, height and length (a THREE.Vector3)
const templates = {};
const loading = {}; // model id -> promise that settles when that model has loaded or failed

// Starts loading a model if needed. The promise resolves when it is ready (or has failed).
function loadModel(id) {
  return loading[id] ??= (embedded ? loader.parseAsync(Uint8Array.from(atob(embedded[id] ?? ''), (c) => c.charCodeAt(0)).buffer, '') : loader.loadAsync(`./models/${id}.glb`)).then((gltf) => {
    const object = gltf.scene;
    object.rotation.y = C.MODEL_YAW[id] ?? C.MODEL_FACING;
    object.traverse((o) => {
      if (!o.isMesh) return;
      o.userData.shared = true; // geometry and material are reused by every copy, so clear() must not free them
      o.material = new THREE.MeshToonMaterial({ map: o.material.map, gradientMap: bands }); // same toon shading as everything else
    });
    const box = new THREE.Box3().setFromObject(object);
    const centre = box.getCenter(new THREE.Vector3());
    object.position.set(-centre.x, -box.min.y, -centre.z);
    templates[id] = { object, size: box.getSize(new THREE.Vector3()) };
  }).catch(() => { templates[id] = null; });
}

// Returns a copy of a loaded model scaled so its extent along axis ('x', 'y', 'z' or 'max') is target metres,
// or null if the model is not loaded.
function getModel(id, target, axis = 'y') {
  const template = templates[id];
  if (!template) return null;
  const copy = new THREE.Group();
  copy.add(template.object.clone());
  const extent = axis === 'max' ? Math.max(template.size.x, template.size.y, template.size.z) : template.size[axis]; // 'max' = the longest side, so flat or lying models do not come out huge
  copy.scale.setScalar(target / extent);
  return copy;
}

// Returns a group that shows a plain ball until the named model has loaded, then the model.
// The thing it stands for is usable straight away, and still visible if the model file is missing.
//   size - the longest side of the model, and the ball's diameter (m)
//   color - the ball's colour; null for no ball (scenery, which may simply appear late)
function slot(id, size, color = '#ff6f61') {
  const group = new THREE.Group();
  const ball = color ? toon(new THREE.SphereGeometry(size / 2, 12, 10), color) : new THREE.Group();
  ball.position.y = size / 2;
  group.add(ball);
  loadModel(id).then(() => {
    const model = getModel(id, size, 'max');
    if (!model) return;
    group.remove(ball);
    clear(ball);
    group.add(model);
  });
  return group;
}

// Empties a group and frees the graphics memory its meshes used.
function clear(group) {
  group.traverse((o) => {
    if (o.userData.shared) return;
    o.geometry?.dispose();
    o.material?.map?.dispose();
    o.material?.dispose(); // shared materials are rebuilt by three.js the next time they are drawn
  });
  group.clear();
}

// ---- Screen elements ----
const menu = $('menu'), lobby = $('lobby'), results = $('results'), notice = $('notice');
const hud = $('hud'); // place, lap and time, top left
const big = $('big'); // countdown numbers and GO!
const lines = $('lines'); // full-screen anime speed-line overlay
const itemButton = $('item'); // shows the held item's icon
const map = $('map'); // minimap canvas
const mapCtx = map.getContext('2d');

// ---- Patterns ----
// Makes a repeating two-colour texture for floors and walls.
//   kind             - 'checker' (tiles), 'planks' (boards), 'bricks', 'stripes' (wallpaper) or 'plain'
//   a, b             - main colour, and the colour of the second tile, seams, mortar or stripe
//   repeatX, repeatY - how many times the pattern repeats across the surface it is put on
function pattern(kind, a, b, repeatX, repeatY) {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = 64;
  const g = canvas.getContext('2d');
  g.fillStyle = a;
  g.fillRect(0, 0, 64, 64);
  g.fillStyle = b;
  if (kind === 'checker') { g.fillRect(0, 0, 32, 32); g.fillRect(32, 32, 32, 32); }
  if (kind === 'stripes') g.fillRect(0, 0, 32, 64);
  if (kind === 'planks' || kind === 'bricks') {
    const rows = kind === 'planks' ? 4 : 4, seam = kind === 'planks' ? 2 : 4; // rows per tile, and seam thickness (px)
    for (let r = 0; r < rows; r++) {
      g.fillRect(0, r * 16, 64, seam); // the seam along each row
      g.fillRect((r * 23 + 9) % 64, r * 16, seam, 16); // one joint per row, staggered
      if (kind === 'bricks') g.fillRect((r * 23 + 41) % 64, r * 16, seam, 16); // bricks are shorter: a second joint
    }
  }
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  texture.wrapS = texture.wrapT = THREE.RepeatWrapping;
  texture.repeat.set(repeatX, repeatY);
  return texture;
}

// Lays a mesh flat on the ground (its geometry is made in x/y) and adds it to the track.
function flat(geometry, material) {
  const mesh = new THREE.Mesh(geometry, material);
  mesh.rotation.x = -Math.PI / 2;
  trackGroup.add(mesh);
  return mesh;
}

// ---- Track scene ----
const trackGroup = new THREE.Group(); // every mesh belonging to the current track
scene.add(trackGroup);
const builtTracks = {}; // track id -> physics track, built once each
let track = null; // physics view of the track on screen
let trackId = null; // its id in C.TRACKS
let mapPath = null; // the track outline for the minimap, in minimap pixels
let ribbonRoad = null; // the road ribbon() draws along: { samples, open } - the main loop, or a branch (open = does not join up with itself)
let ribbonGap = null; // (sample, lateral of one edge, lateral of the other) => true where ribbon() should leave a gap: kerbs and walls that would block another road
let ribbonHole = null; // per-sample flags for the road being drawn: true where ribbon() leaves it out altogether (the gap after a jump)
let moving = []; // scenery of the current track that moves: { piece, y, turn, tilt, bob, spin, sway, pulse, phase } (see animateScenery)
let hazardLooks = []; // hazardLooks[i] draws track.hazards[i]: a mover's model, or a zone's patch on the road
let toMap = null; // converts a world position to minimap pixels: (x, z) -> [px, py]

// Builds a strip that follows the track. a and b are [offset, height] pairs:
// offset is metres left of the centre line, height is metres above ground.
// start and count pick which samples it covers (default: the whole lap).
// dash, if set, leaves gaps: dash samples drawn, dash samples skipped. Stripes
// flashing past are what make the ground look fast.
function ribbon(a, b, color, start = 0, count = undefined, dash = 0) {
  const { samples, open } = ribbonRoad;
  const n = samples.length;
  count ??= open ? n - 1 : n; // a branch stops at its last sample; the main loop joins up with its first
  const pos = [], idx = [];
  for (let i = 0; i <= count; i++) {
    const s = samples[(start + i) % n];
    // Heights are measured up from the road surface, which rises with hills and tilts with banking; a[2] or b[2] true = from the floor instead.
    // The second edge's lateral may be a function of the sample, for strips whose width varies along the road.
    const lb = typeof b[0] === 'function' ? b[0](s) : b[0];
    const ya = a[2] ? a[1] : a[1] + s.y - a[0] * s.slope, yb = b[2] ? b[1] : b[1] + s.y - lb * s.slope;
    pos.push(s.x + s.nx * a[0], ya, s.z + s.nz * a[0], s.x + s.nx * lb, yb, s.z + s.nz * lb);
    if (i < count && !(dash && Math.floor(i / dash) % 2) && !ribbonGap?.(s, a[0], b[0]) && !ribbonHole?.[(start + i) % n]) idx.push(2 * i, 2 * i + 1, 2 * i + 2, 2 * i + 1, 2 * i + 3, 2 * i + 2);
  }
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  geo.setIndex(idx);
  const mesh = new THREE.Mesh(geo, new THREE.MeshBasicMaterial({ color, side: THREE.DoubleSide }));
  trackGroup.add(mesh);
  return mesh;
}

// Puts a track on screen (and builds its minimap outline). Does nothing if it is already showing.
function showTrack(id) {
  if (id === trackId) return;
  trackId = id;
  track = builtTracks[id] ??= buildTrack(C.TRACKS[id]);
  const colors = C.TRACKS[id].colors;
  clear(trackGroup);
  moving = [];
  scene.background.set(colors.sky);
  // The sky dome: the track's sky colour at the horizon, paling toward the top.
  const low = new THREE.Color(colors.sky), high = low.clone().lerp(new THREE.Color('#ffffff'), 0.55), tint = [];
  const heights = skyDome.geometry.getAttribute('position');
  for (let v = 0; v < heights.count; v++) { const c = low.clone().lerp(high, Math.max(0, heights.getY(v) / 800) ** 0.6); tint.push(c.r, c.g, c.b); }
  skyDome.geometry.setAttribute('color', new THREE.Float32BufferAttribute(tint, 3));
  scene.fog.color.set(colors.sky);

  const half = track.width / 2; // main loop: centre line to road edge
  const wall = half + C.OFFROAD_MARGIN; // main loop: centre line to wall
  // Every road is drawn the same way: the main loop first, then each shortcut and alternate route.
  const [band, lineCount] = C.TRACKS[id].seams;
  const seam = new THREE.Color(colors.road).multiplyScalar(0.72); // the darker shade of the surface pattern
  const n = track.samples.length;
  const pit = track.samples.map((_, i) => track.jumps.some((j) => (i - j - C.RAMP_SAMPLES + n) % n < C.WATER_SAMPLES)); // true for samples in the gap after a jump
  // Each road: its samples and width; open (does not join up with itself); margin (road edge to wall);
  // hole (per sample: true where nothing is drawn - a jump's gap, or the open air at each end of a skyway's elevated part);
  // foot (the samples where it stands on the ground: all of them, except for a skyway, whose elevated part is on another level).
  const roads = [{ samples: track.samples, width: track.width, open: false, margin: C.OFFROAD_MARGIN, hole: pit, foot: track.samples },
    ...track.branches.map((b) => ({ ...b, open: true, foot: b.samples.filter((s) => !s.high),
      hole: b.samples.map((s, i) => { const next = b.samples[i + 1]; return !!(s.air || next?.air || (s.high && next && !next.high)); }) }))];
  for (const road of roads) {
    ribbonHole = road.hole;
    const edge = road.width / 2, side0 = edge + road.margin; // this road: centre line to road edge, and to wall
    ribbonRoad = road;
    // Kerbs and walls stop where they would stand on another road, which opens the junctions.
    // (Only strips that lie wholly on one side of the centre line: the road surface itself is never cut.)
    const gap = (s, lateral, far) => !s.high && lateral * far > 0 && Math.abs(lateral) > edge - 1.5 && roads.some((other) => {
      if (other === road) return false;
      const reach = other.width / 2 + (Math.abs(lateral) > edge ? other.margin : 0) - 0.3; // inside the other road (kerbs) or its walls (walls)
      const x = s.x + s.nx * lateral, z = s.z + s.nz * lateral;
      return other.foot.some((o) => (o.x - x) ** 2 + (o.z - z) ** 2 < reach * reach);
    });
    ribbonGap = null;
    ribbon([-edge, 0.02], [edge, 0.02], colors.road); // road
    // Surface pattern (tiles, planks, lino): bands of a darker shade across the road, and thin lines along it.
    if (band) ribbon([-edge + 1, 0.028], [edge - 1, 0.028], seam, 0, undefined, band);
    for (let i = 1; i <= lineCount; i++) {
      const x = -edge + road.width * i / (lineCount + 1); // this line's place across the road
      ribbon([x - 0.12, 0.034], [x + 0.12, 0.034], seam);
    }
    ribbon([-0.25, 0.04], [0.25, 0.04], '#ffffff', 0, undefined, 2); // dashed centre line
    for (const side of [-1, 1]) {
      // The strip between road and wall, which has to rise and tilt with the road. It may overlap another
      // road's strip, but is cut wherever any of it would lie on another road's tarmac.
      ribbonGap = (s, near, far) => !s.high && roads.some((other) => other !== road && [near, (near + far) / 2, far].some((lateral) => {
        const x = s.x + s.nx * lateral, z = s.z + s.nz * lateral;
        return other.foot.some((o) => (o.x - x) ** 2 + (o.z - z) ** 2 < (other.width / 2 + 0.5) ** 2);
      }));
      ribbon([side * edge, 0.012], [side * side0, 0.012], colors.groundB);
      ribbonGap = gap; // from here on: kerbs, walls and embankments, which open up at junctions
      ribbon([side * edge, 0.04], [side * (edge - 1), 0.04], '#ffffff'); // kerb
      ribbon([side * edge, 0.05], [side * (edge - 1), 0.05], '#ff6f61', 0, undefined, 1); // kerb stripes
      ribbon([side * (side0 - 0.05), 0.35], [side * (side0 - 0.05), 0.85], '#ff9d3c', 0, undefined, 2); // wall stripes
      ribbon([side * side0, 0], [side * side0, 1.2], '#fff4e0'); // wall
      const pool = C.TRACKS[id].room.pool;
      if (road.lift) {
        // A skyway stands on pillars (below), with nothing filled in underneath.
      } else if (pool) {
        ribbon([side * side0, 0], [side * side0, -pool.depth - 0.5, true], colors.groundB); // straight down: the tub's rim, and the side of the pool
      } else {
        // Wherever the road is above the floor, the ground slopes up to meet it, so it never looks like a floating slab.
        // The slope reaches out BERM_WIDTH, or less where another stretch of road is in the way.
        const reach = (s) => {
          // Walk outward from the wall and stop at the first point that would lie on another stretch of road, so the slope never crosses one.
          let clear = side0 + 0.5;
          for (let share = 0.125; share <= 1; share += 0.125) {
            const out = side0 + C.BERM_WIDTH * share, x = s.x + s.nx * side * out, z = s.z + s.nz * side * out;
            const blocked = roads.some((other) => other.foot.some((o) => o !== s && (o.x - x) ** 2 + (o.z - z) ** 2 < (other.width / 2 + C.OFFROAD_MARGIN + 1) ** 2
              && (other !== road || (o.x - s.x) ** 2 + (o.z - s.z) ** 2 > out * out * 1.5))); // on its own road, only stretches that are somewhere else
            if (blocked) break;
            clear = out;
          }
          return side * clear;
        };
        // Use the shortest reach among each sample's neighbours, so the slope narrows gradually and never swings across a road.
        const reaches = road.samples.map(reach), count = reaches.length;
        const eased = new Map(road.samples.map((s, i) => [s, side * Math.min(...[-2, -1, 0, 1, 2].map((d) => Math.abs(reaches[road.open ? Math.max(0, Math.min(count - 1, i + d)) : (i + d + count) % count])))]));
        ribbonGap = (s) => gap(s, side * side0, side * side0); // reach keeps its outer edge off other roads; this cuts it where the wall it starts from is cut, at junctions
        const slope = ribbon([side * side0, 0], [(s) => eased.get(s), -0.3, true], '#ffffff');
        // Give the slope the floor's own pattern, lined up with the floor it runs down into.
        const spots = slope.geometry.getAttribute('position'), uv = [];
        for (let v = 0; v < spots.count; v++) uv.push(spots.getX(v), -spots.getZ(v));
        slope.geometry.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
        const floorLook = C.TRACKS[id].room.ground;
        slope.material.map = pattern(floorLook.pattern, colors.groundA, colors.groundB, 1 / floorLook.tile, 1 / floorLook.tile);
        ribbonGap = gap;
      }
      ribbon([side * side0, 1.2], [side * (side0 + 0.5), 1.2], '#3a2a1a'); // wall top, reads as an outline
      ribbonGap = null;
    }
    if (road.pad != null) {
      ribbon([-C.PAD_WIDTH / 2, 0.05], [C.PAD_WIDTH / 2, 0.05], '#ffd23f', road.pad, C.PAD_SAMPLES); // a branch's Treat Strip
      ribbon([-C.PAD_WIDTH / 4, 0.056], [C.PAD_WIDTH / 4, 0.056], '#ff9d3c', road.pad, C.PAD_SAMPLES, 1); // its stripes
    }
    if (road.lift) {
      // The spring pad that throws karts up to it.
      ribbonHole = null;
      ribbon([-edge, 0.06], [edge, 0.06], '#ff4fa3', 0, C.SKY_PAD_SAMPLES - 1);
      ribbon([-edge + 2, 0.07], [edge - 2, 0.07], '#ffffff', 0, C.SKY_PAD_SAMPLES - 1, 1);
      // The shelf the elevated road runs along: a slab under it, wider on one side, on pairs of legs, with the track's props standing on it.
      ribbonHole = road.hole;
      const shelf = colors.shelf ?? colors.tunnel, shade = new THREE.Color(shelf).multiplyScalar(0.75);
      const far = road.side * (side0 + C.SHELF_EXTRA), near = -road.side * (side0 + 1.5); // the shelf's two edges: the wide side is the one away from the main road it left
      ribbon([near, -0.06], [far, -0.06], shelf); // top
      ribbon([near, -2], [far, -2], shade); // underside
      ribbon([near, -0.06], [near, -2], shade); // edges
      ribbon([far, -0.06], [far, -2], shade);
      ribbonHole = null;
      const onRoad = (x, z) => roads.some((other) => other.foot.some((o) => (o.x - x) ** 2 + (o.z - z) ** 2 < (other.width / 2 + 4) ** 2)); // would this spot be on a road below?
      road.samples.forEach((s, i) => {
        if (!s.high || s.air || road.hole[i]) return;
        if (i % 7 === 0) {
          for (const lateral of [near * 0.9, far * 0.9]) { // a leg under each edge
            const x = s.x + s.nx * lateral, z = s.z + s.nz * lateral;
            if (onRoad(x, z)) continue;
            const leg = toon(new THREE.BoxGeometry(4, s.y - 2, 4), shade, 1.02);
            leg.position.set(x, (s.y - 2) / 2 - 0.2, z);
            leg.rotation.y = Math.atan2(s.tx, s.tz);
            trackGroup.add(leg);
          }
        }
        if (i % C.SHELF_PROP_EVERY === 3) {
          const lateral = road.side * (side0 + C.SHELF_EXTRA / 2 + 0.5); // in the middle of the wide side
          const prop = slot(`prop-${C.TRACKS[id].props[Math.floor(i / C.SHELF_PROP_EVERY) % 2]}`, C.SHELF_PROP_SIZE, null);
          prop.position.set(s.x + s.nx * lateral, s.y, s.z + s.nz * lateral);
          prop.rotation.y = Math.atan2(-road.side * s.nx, -road.side * s.nz); // facing the road
          trackGroup.add(prop);
        }
      });
    }
  }
  ribbonRoad = roads[0]; // everything below is drawn along the main loop
  ribbonGap = null;
  ribbonHole = null;
  // Start / finish: a checkered line two squares deep, under a gantry with the game's name on it.
  const squares = Math.round(track.width / (C.SAMPLE_SPACING / 2)); // squares across the road, each half a sample long
  for (let c = 0; c < squares; c++) {
    const x0 = -half + track.width * c / squares, x1 = -half + track.width * (c + 1) / squares;
    for (const row of [0, 1]) ribbon([x0, 0.045], [x1, 0.045], (c + row) % 2 ? '#2b2b2b' : '#ffffff', (n - 1 + row) % n, 1);
  }
  const line = track.samples[0], along = Math.atan2(line.tx, line.tz);
  const sign = document.createElement('canvas');
  sign.width = 1024; sign.height = 128;
  const pen = sign.getContext('2d');
  pen.fillStyle = '#ff6f61'; pen.fillRect(0, 0, 1024, 128);
  for (let c = 0; c < 64; c++) for (const row of [0, 1]) { pen.fillStyle = (c + row) % 2 ? '#2b2b2b' : '#ffffff'; pen.fillRect(c * 16, row ? 112 : 0, 16, 16); } // checkered edges
  pen.fillStyle = '#ffffff'; pen.font = '900 76px system-ui, sans-serif'; pen.textAlign = 'center'; pen.textBaseline = 'middle';
  pen.fillText('NARDY RACING', 512, 66);
  const signLook = new THREE.CanvasTexture(sign);
  signLook.colorSpace = THREE.SRGBColorSpace;
  const span = 2 * wall + 4; // width of the gantry, wall to wall and a little over (m)
  const banner = new THREE.Mesh(new THREE.BoxGeometry(span, span / 8, 1.2), new THREE.MeshBasicMaterial({ map: signLook }));
  banner.position.set(line.x, line.y + C.GANTRY_HEIGHT, line.z);
  banner.rotation.y = along;
  trackGroup.add(banner);
  for (const side of [-1, 1]) {
    const post = toon(new THREE.CylinderGeometry(1, 1.2, C.GANTRY_HEIGHT, 10), '#fff4e0', 1.04);
    post.position.set(line.x + line.nx * side * (wall + 1.5), line.y + C.GANTRY_HEIGHT / 2, line.z + line.nz * side * (wall + 1.5));
    trackGroup.add(post);
  }
  for (const j of track.jumps) {
    // Ramp: one sloped panel across the road, from the ground up to rampTop.
    const a = track.samples[j], b = track.samples[(j + C.RAMP_SAMPLES) % track.samples.length]; // ramp foot and ramp lip
    const rampTop = C.RAMP_HEIGHT; // height of the ramp lip (m)
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.Float32BufferAttribute([
      a.x - a.nx * wall, a.y + 0.06, a.z - a.nz * wall, a.x + a.nx * wall, a.y + 0.06, a.z + a.nz * wall,
      b.x - b.nx * wall, b.y + rampTop, b.z - b.nz * wall, b.x + b.nx * wall, b.y + rampTop, b.z + b.nz * wall,
    ], 3));
    geo.setIndex([0, 1, 2, 1, 3, 2]);
    trackGroup.add(new THREE.Mesh(geo, new THREE.MeshBasicMaterial({ color: '#ff9d3c', side: THREE.DoubleSide })));
    // The gap: a pit as deep as the rise the jump sits on, with the track's "water" colour at the bottom.
    const gap = j + C.RAMP_SAMPLES; // first sample of the gap
    ribbon([-wall, 0.3 - C.JUMP_RISE], [wall, 0.3 - C.JUMP_RISE], colors.water, gap, C.WATER_SAMPLES);
    for (const side of [-1, 1]) ribbon([side * wall, 0], [side * wall, -C.JUMP_RISE], seam, gap, C.WATER_SAMPLES); // the pit's sides
    for (const end of [gap, gap + C.WATER_SAMPLES]) { // the cut faces of the road at each end of the gap
      const e = track.samples[end % n];
      const face = new THREE.BufferGeometry();
      face.setAttribute('position', new THREE.Float32BufferAttribute([
        e.x - e.nx * wall, e.y, e.z - e.nz * wall, e.x + e.nx * wall, e.y, e.z + e.nz * wall,
        e.x - e.nx * wall, e.y - C.JUMP_RISE, e.z - e.nz * wall, e.x + e.nx * wall, e.y - C.JUMP_RISE, e.z + e.nz * wall,
      ], 3));
      face.setIndex([0, 1, 2, 1, 3, 2]);
      trackGroup.add(new THREE.Mesh(face, new THREE.MeshBasicMaterial({ color: seam, side: THREE.DoubleSide })));
    }
    // A hoop over the middle of the gap, to fly through.
    const mid = track.samples[(gap + C.WATER_SAMPLES / 2) % n];
    const hoop = toon(new THREE.TorusGeometry(C.HOOP_RADIUS, 1.3, 8, 32), colors.props[1], 1.01);
    hoop.position.set(mid.x, mid.y + 4, mid.z);
    hoop.rotation.y = Math.atan2(mid.tx, mid.tz); // facing along the road
    trackGroup.add(hoop);
    moving.push({ piece: hoop, pulse: 0.06, phase: j });
  }
  for (const p of track.pads) {
    ribbon([p.offset - C.PAD_WIDTH / 2, 0.05], [p.offset + C.PAD_WIDTH / 2, 0.05], '#ffd23f', p.index, C.PAD_SAMPLES); // Treat Strip
    ribbon([p.offset - C.PAD_WIDTH / 4, 0.056], [p.offset + C.PAD_WIDTH / 4, 0.056], '#ff9d3c', p.index, C.PAD_SAMPLES, 1); // its stripes
  }

  // Tunnels: a round arch over the road, with darker ribs inside that flash past.
  const roofTop = C.TUNNEL_HEIGHT; // height of the top of the arch
  const tunnelColor = colors.tunnel ?? colors.props[2], rib = new THREE.Color(tunnelColor).multiplyScalar(0.7);
  for (const t of track.tunnels) {
    // A round arch, made of flat panels from one wall over to the other.
    const arch = (turn, grow = 1) => [-wall * grow * Math.cos(turn), 1.2 + (roofTop * grow - 1.2) * Math.sin(turn)]; // a point on it: [lateral, height]
    const steps = 10, panels = [];
    for (let k = 0; k < steps; k++) panels.push([arch(Math.PI * k / steps), arch(Math.PI * (k + 1) / steps)]);
    panels.unshift([[-wall, 0], [-wall, 1.2]]); panels.push([[wall, 1.2], [wall, 0]]);
    // A pale frame round each mouth.
    for (const end of [t.index, t.index + t.length - 1]) {
      for (let k = 0; k < steps; k++) ribbon(arch(Math.PI * k / steps, 1.07), arch(Math.PI * (k + 1) / steps, 1.07), '#fff4e0', end, 1);
    }
    for (const [a, b] of panels) {
      const panel = ribbon(a, b, tunnelColor, t.index, t.length);
      if (C.TRACKS[id].glassTunnel) Object.assign(panel.material, { transparent: true, opacity: 0.35, depthWrite: false });
      const shrink = ([lateral, y]) => [lateral * 0.995, y - 0.05]; // just inside the panel
      ribbon(shrink(a), shrink(b), rib, t.index, t.length, 2);
    }
  }

  // Hazards. Movers get a model that drawHazards moves each frame; zones get a patch on the
  // road that drawHazards brightens while the zone is on, and a model at the roadside.
  const beside = (index, lateral) => { // world position of a point beside sample index, lateral metres left of the centre line
    const s = track.samples[index % n];
    return [s.x + s.nx * lateral, s.y - lateral * s.slope, s.z + s.nz * lateral];
  };
  hazardLooks = track.hazards.map((h) => {
    if (h.kind === 'mover') return trackGroup.add(slot(`prop-${h.model}`, h.size)).children.at(-1);
    const patch = ribbon([-half, 0.055], [half, 0.055], h.color, h.index, h.length);
    patch.material.transparent = true;
    for (const side of h.push ? [-Math.sign(h.push)] : [-1, 1]) { // a wind zone's machine stands on the side the wind comes from
      const post = slot(`prop-${h.model}`, h.size);
      post.position.set(...beside(h.index + Math.floor(h.length / 2), side * (half + C.OFFROAD_MARGIN / 2)));
      const s = track.samples[h.index];
      post.rotation.y = Math.atan2(-side * s.nx, -side * s.nz); // facing the road
      trackGroup.add(post);
    }
    return patch;
  });
  drawHazards(0);

  // Gate posts: pairs of giant props either side of the road, so the track runs between them.
  for (let g = 0; g < C.GATE_COUNT; g++) {
    const index = Math.floor((g + 0.5) / C.GATE_COUNT * n);
    for (const side of [-1, 1]) {
      const out = wall + C.GATE_SIZE / 2 + 1; // centre line to the middle of the post
      const [x, , z] = beside(index, side * out);
      if (Math.abs(locate(track, x, z, null).lateral) < out - 1) continue; // another stretch of the track is in the way
      const post = slot(`prop-${C.TRACKS[id].props[g % 2]}`, C.GATE_SIZE, colors.props[g % colors.props.length]);
      post.position.set(x, 0, z);
      post.rotation.y = Math.atan2(-side * track.samples[index].nx, -side * track.samples[index].nz); // facing the road
      trackGroup.add(post);
    }
  }

  // The room: where its walls and scenery stand (see layoutRoom in track.js).
  const def = C.TRACKS[id].room;
  const { minX, maxX, minZ, maxZ, x0, z0, w, l, pieces } = layoutRoom(track, C.TRACKS[id]);
  const midX = x0 + w / 2, midZ = z0 + l / 2; // centre of the room
  const floorY = -(def.raised?.height ?? 0); // height of the room's floor; below 0 when the track is on a raised top

  // The surface the track lies on: the room's floor, or the top of a counter, bed or tub.
  // Drawn first with no depth, so the road just above it never flickers through.
  const edge = def.raised?.edge ?? def.margin; // how far that surface reaches beyond the track's bounding box (m)
  const top = new THREE.Shape([[minX - edge, minZ - edge], [maxX + edge, minZ - edge], [maxX + edge, maxZ + edge], [minX - edge, maxZ + edge]]
    .map(([x, z]) => new THREE.Vector2(x, -z))); // shapes are drawn in x/y, then laid flat, which turns y into -z
  if (def.pool) {
    // A sunken pool fills the inside of the loop: cut a hole in the surface along the inner wall, and put water below.
    const inner = Math.sign(locate(track, (minX + maxX) / 2, (minZ + maxZ) / 2, null).lateral) * wall; // the inner wall, as a lateral offset
    top.holes.push(new THREE.Path(track.samples.map((s) => new THREE.Vector2(s.x + s.nx * inner, -(s.z + s.nz * inner)))));
    const water = flat(new THREE.PlaneGeometry(maxX - minX, maxZ - minZ), new THREE.MeshBasicMaterial({ color: def.pool.color }));
    water.position.set((minX + maxX) / 2, -def.pool.depth, (minZ + maxZ) / 2);
    water.renderOrder = -2; // before the surface round it, which is drawn without depth and would otherwise be painted over
  }
  const ground = flat(new THREE.ShapeGeometry(top),
    new THREE.MeshBasicMaterial({ map: pattern(def.ground.pattern, colors.groundA, colors.groundB, 1 / def.ground.tile, 1 / def.ground.tile), depthWrite: false }));
  ground.renderOrder = -1;
  if (def.raised) {
    // The block under a raised top, and the room's real floor far below it.
    const blockTop = def.pool ? -def.pool.depth - 3 : -0.1; // just under the surface, or well under the water of a pool
    const block = toon(new THREE.BoxGeometry(maxX - minX + 2 * edge, blockTop - floorY, maxZ - minZ + 2 * edge), def.raised.side, 1.004);
    block.position.set((minX + maxX) / 2, (blockTop + floorY) / 2, (minZ + maxZ) / 2);
    block.traverse((o) => { o.renderOrder = -2; }); // before the top surface, which is drawn without depth and would otherwise be painted over
    trackGroup.add(block);
    const f = def.raised.floor;
    flat(new THREE.PlaneGeometry(w, l), new THREE.MeshBasicMaterial({ map: pattern(f.pattern, f.a, f.b, w / f.tile, l / f.tile) })).position.set(midX, floorY, midZ);
  }

  // Walls round the room, from the floor up.
  if (def.walls) {
    const { pattern: kind, a, b, tile, height } = def.walls;
    for (const [x, z, length, turn] of [[midX, z0, w, 0], [midX, z0 + l, w, Math.PI], [x0, midZ, l, Math.PI / 2], [x0 + w, midZ, l, -Math.PI / 2]]) {
      const side = new THREE.Mesh(new THREE.PlaneGeometry(length, height), new THREE.MeshBasicMaterial({ map: pattern(kind, a, b, length / tile, height / tile) }));
      side.position.set(x, floorY + height / 2, z);
      side.rotation.y = turn;
      trackGroup.add(side);
    }
  }

  // Scenery: furniture models, plain blocks, and tables the road can run under.
  for (const p of pieces) {
    const y = p.y ?? 0;
    let piece;
    if (p.kind === 'model') piece = slot(`prop-${p.id}`, p.size, null);
    else {
      const [bw, bh, bl] = p.size; // width, height, length (m)
      piece = new THREE.Group();
      const part = (pw, ph, pl, px, py, pz) => { // adds one block of the piece, centred at px, py, pz
        const mesh = toon(new THREE.BoxGeometry(pw, ph, pl), p.color, 1 + 0.6 / Math.max(pw, ph, pl));
        mesh.position.set(px, py, pz);
        piece.add(mesh);
      };
      if (p.kind === 'box') part(bw, bh, bl, 0, bh / 2, 0);
      else { // table: a top one tenth as thick as the table is tall, on four legs
        part(bw, bh / 10, bl, 0, bh * 0.95, 0);
        for (const sx of [-1, 1]) for (const sz of [-1, 1]) part(C.TABLE_LEG, bh * 0.9, C.TABLE_LEG, sx * (bw / 2 - C.TABLE_LEG), bh * 0.45, sz * (bl / 2 - C.TABLE_LEG));
      }
      piece.rotation.z = (p.tilt ?? 0) * Math.PI / 180;
    }
    piece.position.set(p.x, y, p.z);
    piece.rotation.y = p.turn;
    trackGroup.add(piece);
    // A soft shadow on the floor under anything standing on it, so furniture looks planted and not pasted on.
    if (y <= 1 && (p.kind !== 'box' || p.size[1] > 3)) {
      const [sw, sl] = p.kind === 'model' ? [p.size * 0.8, p.size * 0.8] : [p.size[0] * 1.1, p.size[2] * 1.1]; // the shadow's width and length (m)
      const shade = new THREE.Mesh(p.kind === 'model' ? new THREE.CircleGeometry(0.5, 24) : new THREE.PlaneGeometry(1, 1), shadowMat);
      shade.userData.shared = true; // (shares the karts' shadow material; its small geometry is left to the garbage collector)
      shade.scale.set(sw, sl, 1);
      shade.rotation.set(-Math.PI / 2, 0, p.turn);
      shade.position.set(p.x, y + 0.09, p.z);
      shade.renderOrder = -0.5; // over the floor, under everything else
      trackGroup.add(shade);
    }
    if (p.bob || p.spin || p.sway) moving.push({ piece, y, turn: p.turn, tilt: piece.rotation.z, ...p, phase: moving.length * 1.7 });
  }

  // Minimap outline. North (+Z) is up; X is flipped so left turns look like left turns.
  const pad = 14; // empty border inside the minimap canvas (px)
  const scale = (map.width - 2 * pad) / Math.max(maxX - minX, maxZ - minZ); // minimap pixels per metre
  toMap = (x, z) => [pad + (maxX - x) * scale, pad + (maxZ - z) * scale];
  mapPath = new Path2D();
  track.samples.forEach((s, i) => { const [px, py] = toMap(s.x, s.z); i ? mapPath.lineTo(px, py) : mapPath.moveTo(px, py); });
  mapPath.closePath();
  for (const b of track.branches) b.samples.forEach((s, i) => { const [px, py] = toMap(s.x, s.z); i ? mapPath.lineTo(px, py) : mapPath.moveTo(px, py); });
}

// Puts every hazard of the track on screen where it is at the given race time.
function drawHazards(time) {
  track.hazards.forEach((h, i) => {
    const look = hazardLooks[i];
    if (h.kind === 'zone') { look.material.opacity = zoneOn(h, time) ? 0.75 : 0.12; return; } // a faint patch warns where a blinking zone is
    const p = moverAt(track, h, time);
    if (p.x !== look.position.x || p.z !== look.position.z) look.rotation.y = Math.atan2(p.x - look.position.x, p.z - look.position.z); // face the way it moves
    look.position.set(p.x, groundAt(track, p.x, p.z, null).y, p.z);
  });
}

// Moves the scenery that has motion (see bob, spin, sway in the scenery builders in config.js, and the hoops, which pulse).
//   time - seconds; each piece is given its own phase so they do not all move together
function animateScenery(time) {
  for (const m of moving) {
    const t = time + m.phase;
    if (m.bob) m.piece.position.y = m.y + Math.sin(t * 1.6) * m.bob;
    if (m.spin) m.piece.rotation.y = m.turn + t * m.spin;
    if (m.sway) m.piece.rotation.z = m.tilt + Math.sin(t * 1.3) * m.sway;
    if (m.pulse) m.piece.scale.setScalar(1 + Math.sin(t * 4) * m.pulse);
  }
}

// ---- Placeholder cats and karts (primitives; see README for the plan to swap in real models) ----
const SPARK_COLORS = ['#ffffff', '#4fc3f7', '#ff7043']; // drift spark colour for charge level 0, 1, 2
const eyeMat = new THREE.MeshBasicMaterial({ color: '#3a2a1a' });
const shadowMat = new THREE.MeshBasicMaterial({ color: '#000', transparent: true, opacity: 0.25 });
const shieldMat = new THREE.MeshBasicMaterial({ color: '#c9995c', transparent: true, opacity: 0.35, depthWrite: false });
const dotMat = new THREE.MeshBasicMaterial({ color: '#ff1744' });
const kartGroup = new THREE.Group(); // every kart model in the current race
scene.add(kartGroup);
let models = []; // models[i] draws race.karts[i]

// Builds one cat in its kart for a driver ({ cat, kart } ids). Returns:
//   group  - moves and turns with the kart; +Z is forward
//   body   - everything but the shadow; leans, hops, pitches and spins
//   sparks - the two drift sparks at the rear wheels
//   flame  - the boost flame
//   shadow - the blob shadow, kept on the ground during jumps
//   shield - Box Fort bubble, shown while shielded
//   dot    - Laser Pointer dot in front of the kart, shown while it is being lasered
//   hop    - time left in this kart's drift-start hop (s)
//   wasDrifting - whether it was drifting last frame, to spot a drift starting
function makeKart(driver) {
  const cat = C.CATS.find((c) => c.id === driver.cat) ?? C.CATS[0];
  const kart = C.KARTS.find((k) => k.id === driver.kart) ?? C.KARTS[0];
  const [w, h, l] = kart.size; // kart body width, height, length (m)
  const floor = 0.4; // height of the underside of the kart body (m)
  const top = floor + h; // height of the top of the kart body, where the cat sits (m)
  const group = new THREE.Group();
  group.rotation.order = 'YXZ'; // heading first, then the tilt of the road under it
  const body = new THREE.Group();
  group.add(body);
  const part = (mesh, x, y, z, parent = body) => { mesh.position.set(x, y, z); parent.add(mesh); return mesh; };
  const kartShape = part(new THREE.Group(), 0, 0, 0); // placeholder kart, shown until the kart model loads
  const rider = part(new THREE.Group(), 0, 0, 0); // the cat, whichever way it is drawn; this is what leans, bounces and cheers
  const catShape = part(new THREE.Group(), 0, 0, 0, rider); // placeholder cat, shown until the cat model loads
  part(toon(new THREE.BoxGeometry(w, h, l), kart.color), 0, floor + h / 2, 0, kartShape); // kart body
  // Wheels that spin and steer. They stay when the kart model loads, standing over the wheels moulded into it.
  //   wheels - one per wheel: { steer, spin, front }: the part that turns left and right, the part inside it that rolls, and whether it is a front wheel
  const wheels = [];
  for (const x of [-1, 1]) {
    for (const z of [1, -1]) {
      const steer = part(new THREE.Group(), x * (w / 2 + C.WHEEL_WIDTH / 2), C.WHEEL_RADIUS, z * (l / 2 - 0.1));
      const spin = part(new THREE.Group(), 0, 0, 0, steer);
      part(toon(new THREE.CylinderGeometry(C.WHEEL_RADIUS, C.WHEEL_RADIUS, C.WHEEL_WIDTH, 14), '#2b2b2b', 1.05), 0, 0, 0, spin).rotation.z = Math.PI / 2; // tyre
      part(toon(new THREE.CylinderGeometry(C.WHEEL_RADIUS * 0.55, C.WHEEL_RADIUS * 0.55, C.WHEEL_WIDTH + 0.06, 10), '#fff4e0', 0), 0, 0, 0, spin).rotation.z = Math.PI / 2; // hub
      part(toon(new THREE.BoxGeometry(C.WHEEL_WIDTH + 0.1, C.WHEEL_RADIUS * 1.7, 0.16), kart.color, 0), 0, 0, 0, spin); // a bar across the hub, so the spinning shows
      wheels.push({ steer, spin, front: z > 0 });
    }
  }
  part(toon(new THREE.SphereGeometry(0.75, 16, 12), cat.fur), 0, top + 0.2, -0.1, catShape).scale.set(1, 1.1, 1); // cat body
  part(toon(new THREE.SphereGeometry(0.45, 12, 10), '#ffffff', 0), 0, top + 0.15, 0.42, catShape); // white bib
  const head = part(toon(new THREE.SphereGeometry(0.6, 16, 12), cat.fur), 0, top + 1.2, 0.1, catShape);
  // Swap in the real models when they have loaded. The cat sits partly sunk into the kart.
  loadModel(`kart-${kart.id}`).then(() => {
    const model = getModel(`kart-${kart.id}`, l + C.KART_LENGTH_PAD, 'z');
    if (model) { model.position.y = C.KART_CLEARANCE; body.remove(kartShape); body.add(model); } // (the models have no wheels of their own: the body rides above the ground on the game's)
  });
  Promise.all([loadModel(`cat-${cat.id}`), loadModel(`kart-${kart.id}`)]).then(() => {
    const model = getModel(`cat-${cat.id}`, C.CAT_HEIGHT);
    if (!model) return;
    const kartModel = templates[`kart-${kart.id}`]; // null if only the cat loaded
    const kartHeight = kartModel ? kartModel.size.y * (l + C.KART_LENGTH_PAD) / kartModel.size.z : top; // height of the kart on screen (m)
    model.position.y = C.KART_CLEARANCE + Math.min(kartHeight * (1 - C.CAT_SINK), top + C.CAT_SEAT_MAX);
    rider.remove(catShape);
    rider.add(model);
  });
  for (const x of [-0.35, 0.35]) {
    part(toon(new THREE.ConeGeometry(0.22, 0.45, 4), cat.fur), x, 0.55, 0, head); // ear
    part(new THREE.Mesh(new THREE.SphereGeometry(0.08, 8, 6), eyeMat), x * 0.65, 0.08, 0.55, head); // eye
  }
  part(toon(new THREE.SphereGeometry(0.2, 8, 6), '#ffffff', 0), 0, -0.15, 0.5, head); // white chin
  const sparks = [-w / 2 - 0.1, w / 2 + 0.1].map((x) =>
    part(new THREE.Mesh(new THREE.SphereGeometry(0.3, 8, 6), new THREE.MeshBasicMaterial()), x, 0.3, -l / 2 - 0.1));
  const flame = part(new THREE.Mesh(new THREE.ConeGeometry(0.5, 1.8, 8), new THREE.MeshBasicMaterial({ color: '#ffd23f' })), 0, floor + h / 2, -l / 2 - 0.8);
  flame.rotation.x = -Math.PI / 2; // points backwards
  const shadow = part(new THREE.Mesh(new THREE.CircleGeometry(1.7, 16), shadowMat), 0, 0.06, 0, group); // blob shadow instead of real shadows, for phone performance
  shadow.rotation.x = -Math.PI / 2;
  const shield = part(new THREE.Mesh(new THREE.SphereGeometry(2.4, 16, 12), shieldMat), 0, 1.4, 0, group);
  const dot = part(new THREE.Mesh(new THREE.SphereGeometry(0.35, 8, 6), dotMat), 0, 0.3, 5, group);
  kartGroup.add(group);
  // Also kept per kart for animation: yaw (extra body swing in a drift), squash (1 just after landing, easing to 0),
  // wasAir (was it airborne last frame), puffTimer (seconds until its next puff), skidRun (metres since its last tyre marks).
  return { group, body, rider, sparks, flame, shadow, shield, dot, wheels, half: [w / 2, l / 2], hop: 0, wasDrifting: false, yaw: 0, squash: 0, wasAir: false, puffTimer: 0, skidRun: 0 };
}

// ---- Smoke, dust and tyre marks ----
// Puffs are little balls that swell and fade; all of them are drawn in one go for speed.
const puffMesh = new THREE.InstancedMesh(new THREE.SphereGeometry(1, 7, 5), new THREE.MeshBasicMaterial({ transparent: true, opacity: 0.8 }), C.PUFF_COUNT);
puffMesh.frustumCulled = false;
scene.add(puffMesh);
// puffs[i] drives instance i: position, velocity (m/s), seconds left, and size at its biggest (m)
const puffs = Array.from({ length: C.PUFF_COUNT }, () => ({ x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0, life: 0, size: 0 }));
let nextPuff = 0; // which puff is reused next
const puffColor = new THREE.Color(), puffMatrix = new THREE.Matrix4();
function puff(x, y, z, color, size = 0.45, spread = 1.5) {
  Object.assign(puffs[nextPuff], { x, y, z, vx: (Math.random() - 0.5) * spread, vy: 0.8 + Math.random() * 1.2, vz: (Math.random() - 0.5) * spread, life: C.PUFF_LIFE, size: size * (0.7 + Math.random() * 0.6) });
  puffMesh.setColorAt(nextPuff, puffColor.set(color));
  puffMesh.instanceColor.needsUpdate = true;
  nextPuff = (nextPuff + 1) % C.PUFF_COUNT;
}
function drawPuffs(dt) {
  puffs.forEach((p, i) => {
    p.life = Math.max(0, p.life - dt);
    p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt;
    const age = 1 - p.life / C.PUFF_LIFE; // 0 = new, 1 = gone
    const scale = p.life ? p.size * (0.35 + age) * (1 - age * age) : 0; // swells, then shrinks away
    puffMesh.setMatrixAt(i, puffMatrix.makeScale(scale, scale, scale).setPosition(p.x, p.y, p.z));
  });
  puffMesh.instanceMatrix.needsUpdate = true;
}
// Tyre marks: dark strips left lying on the road.
const skidMesh = new THREE.InstancedMesh(new THREE.PlaneGeometry(0.5, 1.7).rotateX(-Math.PI / 2),
  new THREE.MeshBasicMaterial({ color: '#1c1410', transparent: true, opacity: 0.4, depthWrite: false }), C.SKID_COUNT);
skidMesh.frustumCulled = false;
scene.add(skidMesh);
let nextSkid = 0; // which mark is reused next
const skidPose = new THREE.Object3D(); // works out each mark's position and tilt
skidPose.rotation.order = 'YXZ';
function skid(x, y, z, heading, ground) {
  skidPose.position.set(x, y + 0.075, z);
  skidPose.rotation.set(-Math.atan(ground.grade), heading, -Math.atan(ground.slope));
  skidPose.updateMatrix();
  skidMesh.setMatrixAt(nextSkid, skidPose.matrix);
  skidMesh.instanceMatrix.needsUpdate = true;
  nextSkid = (nextSkid + 1) % C.SKID_COUNT;
}
// Removes every puff and tyre mark, for the start of a race.
function clearEffects() {
  for (const p of puffs) p.life = 0;
  for (let i = 0; i < C.SKID_COUNT; i++) skidMesh.setMatrixAt(i, puffMatrix.makeScale(0, 0, 0));
  skidMesh.instanceMatrix.needsUpdate = true;
  puff(0, -99, 0, '#fff'); // makes sure the colour table exists before the first frame
}
clearEffects();

// ---- Treat Bags and loose items ----
const itemGroup = new THREE.Group(); // Treat Bags and loose items of the current race
scene.add(itemGroup);
let bagModels = []; // bagModels[i] draws race.bags[i]
const objectModels = new Map(); // loose item id -> its mesh
// How each loose item looks: its shape and colour.
const OBJECT_LOOKS = {
  yarn: [new THREE.SphereGeometry(1, 12, 10), '#ff5d8f'],
  hairball: [new THREE.SphereGeometry(0.9, 10, 8), '#7a5c3a'],
  cucumber: [new THREE.CapsuleGeometry(0.45, 1.6, 4, 10), '#4caf50'],
};

// ---- Game state ----
let race = null; // the race being shown, or null on the menu and in the lobby
let socket = null; // connection to the game server while in a room, else null
let room = null; // latest room info from the server: { code, players, you, racing }
let sendTimer = 0; // seconds since this phone last sent its kart to the server
let heard = {}; // what the sound code saw last frame, so each effect plays once when something changes
let firstFrame = true; // snap the camera and models into place instead of gliding on a race's first frame
let shake = 0; // how hard the camera is shaking right now (0-1); dies away
let banner = ''; // announcement shown in big letters, such as FINAL LAP!
let bannerTime = 0; // seconds it stays up
let fadeTime = 0; // seconds left of the white flash shown when the player is put back on the road
let musicKey = 0; // key note of the current race's music (Hz)
let musicOff = false; // true once the music has been stopped for this race
const playMusicOnce = (key) => { if (!musicOff) { musicOff = true; playMusic(key); } }; // stops the music, once
const fade = $('fade'); // full-screen white overlay for that flash
let shownPlace = 0; // the position the big readout shows, so it only changes (and bounces) when the place does
let rouletteTime = 0; // seconds left of the item icon spinning after a pickup
const placeBox = $('place'); // the big position readout, bottom left
let shownItem; // item currently shown on the button, so it is only updated on change
let shownFinishers = -1; // how many finishers the results list currently shows, so it is only rebuilt when that changes
const ordinal = (place) => ['1st', '2nd', '3rd'][place - 1] ?? `${place}th`;

// ---- Saved choices ----
// choice.name/cat/kart/track - the player's menu selections, remembered between visits.
const choice = { name: 'Nardy', cat: C.CATS[0].id, kart: C.KARTS[0].id, track: Object.keys(C.TRACKS)[0] };
try {
  const saved = JSON.parse(localStorage.getItem('nardy-racing') ?? '{}');
  if (typeof saved.name === 'string') choice.name = saved.name.slice(0, C.NAME_MAX);
  if (C.CATS.some((c) => c.id === saved.cat)) choice.cat = saved.cat;
  if (C.KARTS.some((k) => k.id === saved.kart)) choice.kart = saved.kart;
  if (Object.hasOwn(C.TRACKS, saved.track)) choice.track = saved.track;
} catch { /* storage unavailable or corrupt: use the defaults */ }
const saveChoice = () => { try { localStorage.setItem('nardy-racing', JSON.stringify(choice)); } catch { /* not saved; harmless */ } };

// ---- Menu preview ----
let preview = null; // the kart model shown on the start line behind the menu, or null during a race
// Puts the player's chosen cat and kart on the start line of the chosen track.
function showPreview() {
  clear(kartGroup);
  preview = makeKart({ cat: choice.cat, kart: choice.kart });
  const s = track.samples[0];
  preview.group.position.set(s.x, s.y, s.z);
  for (const extra of [...preview.sparks, preview.flame, preview.shield, preview.dot]) extra.visible = false;
}

// ---- Screens ----
// Shows one screen: 'menu', 'lobby' or 'race'.
function show(screen) {
  menu.hidden = screen !== 'menu';
  lobby.hidden = screen !== 'lobby';
  if (screen !== 'race') results.hidden = true;
  document.body.classList.toggle('racing', screen === 'race');
  document.body.classList.remove('done');
}

// Fills a menu row with one button per option. key is the field of `choice` it sets;
// describe(option) returns what goes inside the button (a colour swatch, name, stats).
function choiceRow(rowId, options, key, describe) {
  const buttons = options.map((option) => {
    const button = document.createElement('button');
    button.className = 'choice';
    button.append(...describe(option));
    button.addEventListener('click', () => {
      choice[key] = option.id;
      saveChoice();
      refresh();
      if (key === 'track' && !race) showTrack(option.id); // preview behind the menu
      if (!race) showPreview();
    });
    $(rowId).append(button);
    return button;
  });
  const refresh = () => buttons.forEach((b, i) => {
    b.setAttribute('aria-pressed', options[i].id === choice[key]);
    if (options[i].id === choice[key]) b.scrollIntoView({ block: 'nearest', inline: 'nearest' }); // the rows scroll sideways: keep the chosen one in sight
  });
  refresh();
}
const el = (tag, text, className) => Object.assign(document.createElement(tag), { textContent: text, className: className ?? '' });
choiceRow('cats', C.CATS, 'cat', (cat) => {
  const swatch = el('span', '', 'swatch');
  swatch.style.background = cat.fur;
  return [swatch, cat.name];
});
choiceRow('karts', C.KARTS, 'kart', (kart) => [kart.name, el('small', `${kart.speed} / ${kart.accel} / ${kart.handling}`)]);
choiceRow('tracks', Object.keys(C.TRACKS).map((id) => ({ id, name: C.TRACKS[id].name })), 'track', (t) => [t.name]);

$('name').value = choice.name;
$('name').addEventListener('input', (e) => { choice.name = e.target.value; saveChoice(); });
$('code').value = (new URLSearchParams(location.search).get('room') ?? '').slice(0, 4); // a shared link can carry the room code
const player = () => ({ name: choice.name.trim() || 'Nardy', cat: choice.cat, kart: choice.kart }); // what the server is told about this player

// Starts showing a race.
//   drivers   - see createRace in race.js
//   me        - index of this player's kart
//   authority - true for solo play; false when a server runs the race
function startRace(id, drivers, me, authority) {
  showTrack(id);
  race = createRace(track, drivers, me);
  race.authority = authority;
  window.__race = race; // exposed for debugging from the browser console
  window.__scene = scene; // likewise
  clear(kartGroup);
  preview = null;
  camera.clearViewOffset();
  clearEffects();
  models = drivers.map(makeKart);
  clear(itemGroup);
  objectModels.clear();
  bagModels = race.bags.map((bag) => {
    const mesh = getModel('prop-treatbag', 2.4, 'max') ?? toon(new THREE.BoxGeometry(1.6, 1.6, 1.6), '#ffd23f');
    mesh.position.set(bag.x, 0.8 + groundAt(track, bag.x, bag.z, null).y, bag.z);
    itemGroup.add(mesh);
    return mesh;
  });
  heard = {};
  firstFrame = true;
  shownFinishers = -1;
  shake = bannerTime = fadeTime = rouletteTime = 0;
  shownPlace = 0;
  musicKey = C.MUSIC_KEYS[Object.keys(C.TRACKS).indexOf(id) % C.MUSIC_KEYS.length];
  musicOff = false;
  show('race');
}

// Leaves any race and room and returns to the menu, optionally with a message.
function toMenu(message = '') {
  socket?.send({ t: 'leave' });
  socket?.close();
  socket = room = race = null;
  setEngine(-1);
  setScreech(0);
  playMusic();
  fade.style.opacity = 0;
  clear(kartGroup);
  clear(itemGroup);
  notice.textContent = message;
  show('menu');
  showPreview();
}

// ---- Multiplayer ----
// Connects to the game server and sends a first message (create or join a room).
function connect(first) {
  notice.textContent = 'Connecting…';
  socket = openSocket(onServerMessage, () => {
    const wasInRoom = room != null;
    socket = null; // already closed
    toMenu(wasInRoom ? 'Lost the connection to the room.'
      : 'Could not reach the game server. Multiplayer works when the game is run from its own server (see the README).');
  });
  socket.send(first);
}

function onServerMessage(m) {
  if (m.t === 'error') return toMenu(m.text);
  if (m.t === 'room') {
    room = m;
    notice.textContent = '';
    const inRace = race != null && !race.authority; // is this phone in the room's current race?
    if (!inRace) show('lobby');
    $('roomcode').textContent = m.code;
    $('players').textContent = m.players.map((p, i) => `${i === 0 ? '★' : '•'} ${p.name}${i === m.you ? ' (you)' : ''}`).join('\n');
    const host = m.you === 0;
    $('start').hidden = !host || m.racing;
    $('wait').textContent = m.racing ? 'A race is running. You will be in the next one.' : host ? 'You are the host (★). Start when everyone is in.' : 'Waiting for the host (★) to start.';
    $('again').hidden = !host;
    $('resultswait').textContent = host ? '' : 'Waiting for the host to start the next race.';
    if (inRace && !m.racing) for (const k of race.karts) if (k.remote) k.speed = 0; // the server stopped the race: park the other karts
  }
  if (m.t === 'start') startRace(m.track, m.drivers.map((d, i) => ({ ...d, remote: i !== m.you })), m.you, false);
  if (m.t === 's' && race && !race.authority) applySnapshot(race, m);
  if (m.t === 'n' && race && !race.authority) {
    for (const [field, value] of m.n) if (field === 'boostTime' || field === 'vy') race.karts[race.me][field] = value; // item effects on this phone's own kart
  }
}

$('solo').addEventListener('click', () => {
  startSound();
  $('again').hidden = false;
  $('resultswait').textContent = '';
  startRace(choice.track, soloDrivers(player().name, choice.cat, choice.kart), 0, true);
});
$('create').addEventListener('click', () => { startSound(); connect({ t: 'create', ...player() }); });
$('join').addEventListener('click', () => {
  const code = $('code').value.trim().toUpperCase();
  if (!/^[A-Z]{4}$/.test(code)) { notice.textContent = 'Enter the 4-letter room code.'; return; }
  startSound();
  connect({ t: 'join', code, ...player() });
});
$('start').addEventListener('click', () => socket?.send({ t: 'start', track: choice.track }));
$('leave').addEventListener('click', () => toMenu());
$('tomenu').addEventListener('click', () => toMenu());
$('again').addEventListener('click', () => {
  if (race?.authority) startRace(trackId, soloDrivers(player().name, choice.cat, choice.kart), 0, true);
  else socket?.send({ t: 'start', track: choice.track });
});
$('mute').addEventListener('click', (e) => {
  const muted = toggleMute();
  e.currentTarget.textContent = muted ? '🔇' : '🔊';
  e.currentTarget.setAttribute('aria-pressed', muted);
  e.currentTarget.setAttribute('aria-label', muted ? 'Unmute sound' : 'Mute sound');
});

// ---- Game loop ----
const camTarget = new THREE.Vector3(); // where the camera wants to be this frame
const modelTarget = new THREE.Vector3(); // where a kart model wants to be this frame
let last = performance.now(); // time of the previous frame (ms)
let frameAverage = 1 / 60; // running average of the time each frame takes (s)
let lastDrop = 0; // when the drawing resolution was last lowered (ms)
let orbit = 0; // angle of the menu camera as it circles the start line (rad)

// Plays a sound when a watched value changes. name labels the value; play(before, now) is called on a change.
function hear(name, now, play) {
  if (name in heard && heard[name] !== now) play(heard[name], now);
  heard[name] = now;
}

function drawRace(dt) {
  const kart = race.karts[race.me]; // this player's kart
  const ease = (rate) => 1 - Math.exp(-rate * dt); // frame-rate independent smoothing factor

  race.karts.forEach((k, i) => {
    const m = models[i];
    // Karts simulated elsewhere glide to their reported position, hiding network jitter.
    const ground = groundAt(track, k.x, k.z, k.trackIndex, k.branch); // the road surface under this kart
    m.group.position.lerp(modelTarget.set(k.x, k.y + ground.y, k.z), firstFrame || !k.remote ? 1 : ease(C.NET_SMOOTHING));
    m.group.rotation.y = k.heading;
    // Tilt with the road: nose up on a climb, leaning with the banking (assumes the kart points roughly along the road).
    m.group.rotation.x += (-Math.atan(ground.grade) - m.group.rotation.x) * ease(10);
    m.group.rotation.z += (-Math.atan(ground.slope) - m.group.rotation.z) * ease(10);
    m.shadow.position.y = 0.06 - Math.max(0, k.y); // stays on the ground while the kart jumps
    m.yaw += (-k.driftDir * C.DRIFT_YAW - m.yaw) * ease(8); // swing the tail out in a drift
    m.body.rotation.y = k.stunTime > 0 ? k.stunTime * 14 : m.yaw; // spin while spun out
    m.body.rotation.z = k.steer * C.BODY_ROLL;
    // The cat: leans and looks into turns, leans back under boost, jiggles with the road, flails when spun out,
    // and bounces for joy after finishing on the podium (or droops if it did not).
    const r = m.rider, done = k.finishTime != null, beat = race.time * 9 + i; // (beat: each cat keeps its own rhythm)
    const cheer = done && k.place <= 3 ? Math.abs(Math.sin(beat)) : 0;
    r.rotation.z += ((k.stunTime > 0 ? Math.sin(beat * 3) * 0.5 : -k.steer * C.CAT_LEAN) - r.rotation.z) * ease(10);
    r.rotation.y += (-k.steer * C.CAT_LOOK - r.rotation.y) * ease(8);
    r.rotation.x += ((k.boostTime > 0 ? -0.22 : done && k.place > 3 ? 0.3 : 0) - r.rotation.x) * ease(6);
    r.position.y = cheer * 0.9 + Math.sin(beat * 2) * 0.03 * Math.min(1, Math.abs(k.speed) / 20);
    r.scale.setScalar(1 + cheer * 0.12);
    // Wheels roll with the speed, and the front pair turns with the steering.
    for (const wheel of m.wheels) {
      wheel.spin.rotation.x += k.speed / C.WHEEL_RADIUS * dt;
      if (wheel.front) wheel.steer.rotation.y = -k.steer * C.WHEEL_STEER;
    }
    // Squash flat for a moment on landing.
    if (m.wasAir && k.y === 0) m.squash = 1;
    m.squash = Math.max(0, m.squash - dt * 5);
    const squash = Math.sin(m.squash * Math.PI) * C.LAND_SQUASH;
    m.body.scale.set(1 + squash * 0.6, 1 - squash, 1 + squash * 0.6);
    // Smoke, dust and tyre marks from the rear wheels.
    const fx = Math.sin(k.heading), fz = Math.cos(k.heading); // the kart's forward direction
    const rear = [-1, 1].map((side) => [k.x - fx * m.half[1] + fz * side * m.half[0], k.z - fz * m.half[1] - fx * side * m.half[0]]); // rear wheel positions
    const gy = ground.y;
    if (m.wasAir && k.y === 0 && !firstFrame) for (let n = 0; n < 12; n++) puff(k.x + (Math.random() - 0.5) * 3, gy + 0.3, k.z + (Math.random() - 0.5) * 3, '#fff4e0', 1.3, 7); // landing burst
    m.wasAir = k.y > 0;
    m.puffTimer -= dt;
    if (m.puffTimer <= 0 && k.y === 0 && Math.abs(k.speed) > 6) {
      m.puffTimer = C.PUFF_EVERY;
      if (k.driftDir) for (const [x, z] of rear) puff(x, gy + 0.3, z, chargeLevel(k.driftTime) ? SPARK_COLORS[chargeLevel(k.driftTime)] : '#ffffff'); // tyre smoke, coloured once a boost is charged
      else if (k.offroad) for (const [x, z] of rear) puff(x, gy + 0.3, z, C.TRACKS[trackId].colors.groundB, 1.1); // dust in the track's ground colour
      if (k.boostTime > 0) puff(k.x - fx * (m.half[1] + 1), gy + 1, k.z - fz * (m.half[1] + 1), Math.random() < 0.5 ? '#ffd23f' : '#ff7043', 0.8, 3); // exhaust
    }
    m.skidRun += Math.abs(k.speed) * dt;
    if (k.driftDir && k.y === 0 && m.skidRun > C.SKID_EVERY) {
      m.skidRun = 0;
      for (const [x, z] of rear) skid(x, gy, z, k.travel, ground);
    }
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
    m.shield.visible = k.shieldTime > 0;
    m.dot.visible = k.laserTime > 0;
  });

  drawPuffs(dt);
  drawHazards(race.time);
  race.bags.forEach((bag, i) => {
    bagModels[i].visible = bag.respawn === 0;
    bagModels[i].rotation.y += dt * 2;
  });
  for (const o of race.objects) {
    if (!objectModels.has(o.id)) {
      const model = getModel(`prop-${o.type}`, 2.2, 'max'); // the item's model, or null if it has not loaded
      const mesh = model ?? toon(...OBJECT_LOOKS[o.type]);
      if (!model && o.type === 'cucumber') mesh.rotation.z = Math.PI / 2; // lying on its side
      itemGroup.add(mesh);
      objectModels.set(o.id, mesh);
    }
    const mesh = objectModels.get(o.id);
    mesh.position.set(o.x, (mesh.isMesh ? 1 : 0) + groundAt(track, o.x, o.z, o.trackIndex).y, o.z); // placeholder shapes are centred on their middle, models on their underside
    if (o.type === 'yarn') mesh.rotation.y += dt * 8; // rolling
  }
  for (const [id, mesh] of objectModels) {
    if (!race.objects.some((o) => o.id === id)) { itemGroup.remove(mesh); objectModels.delete(id); }
  }

  const fx = Math.sin(kart.travel), fz = Math.cos(kart.travel); // unit direction of travel; the camera sits behind this, so slides show the kart's side
  const floor = groundAt(track, kart.x, kart.z, kart.trackIndex, kart.branch).y + Math.min(0, kart.y); // (below the road while rising from a skyway's spring pad) // height of the road under the player; the camera rides up and down with it
  camTarget.set(kart.x - fx * C.CAM_DISTANCE, C.CAM_HEIGHT + floor, kart.z - fz * C.CAM_DISTANCE);
  if (kart.finishTime != null) {
    // After the finish the camera swings round to the front of the kart and circles it, to show the cat.
    const turn = kart.heading + Math.PI + (race.time - kart.finishTime) * 0.5;
    camTarget.set(kart.x + Math.sin(turn) * C.CAM_DISTANCE, C.CAM_HEIGHT * 0.8 + floor, kart.z + Math.cos(turn) * C.CAM_DISTANCE);
  }
  camera.position.lerp(camTarget, firstFrame ? 1 : ease(C.CAM_FOLLOW));
  shake = Math.max(0, shake - dt * 3);
  camera.position.x += (Math.random() - 0.5) * shake * C.SHAKE * 2; // a jolt on hits and landings
  camera.position.y += (Math.random() - 0.5) * shake * C.SHAKE * 2;
  if (kart.finishTime != null) camera.lookAt(kart.x, 1.5 + floor, kart.z);
  else camera.lookAt(kart.x + fx * C.CAM_LOOK_AHEAD, 1.5 + floor, kart.z + fz * C.CAM_LOOK_AHEAD);
  const pace = Math.min(Math.abs(kart.speed) / C.MAX_SPEED, 1); // speed as a share of normal top speed (0-1)
  const boosting = kart.boostTime > 0;
  camera.fov += ((boosting ? C.CAM_BOOST_FOV : C.CAM_FOV + (C.CAM_SPEED_FOV - C.CAM_FOV) * pace) - camera.fov) * ease(5);
  lines.style.opacity = boosting ? C.SPEED_LINES_OPACITY[1]
    : Math.max(0, (pace - C.SPEED_LINES_FROM) / (1 - C.SPEED_LINES_FROM)) * C.SPEED_LINES_OPACITY[0];
  lines.style.transform = `rotate(${Math.random() * 360}deg)`; // new random angle each frame makes the lines flicker
  firstFrame = false;

  // HUD
  const lap = Math.max(1, Math.min(C.LAPS, Math.floor(kart.progress / track.samples.length) + 1)); // lap the player is on
  const icon = kart.item ? C.ITEMS[kart.item].icon : ''; // the held item's icon, or nothing
  hud.textContent = `Lap ${lap}/${C.LAPS} · ${race.time.toFixed(1)}s`;
  if (kart.place !== shownPlace) {
    shownPlace = kart.place;
    placeBox.textContent = ordinal(kart.place);
    placeBox.style.color = ['#ffd23f', '#e0e0e0', '#ffab91'][kart.place - 1] ?? '#ffffff'; // gold, silver, bronze, then white
    placeBox.classList.remove('pop'); void placeBox.offsetWidth; placeBox.classList.add('pop'); // restart the little bounce
  }
  // A freshly collected item spins through the icons for a moment before it settles (it can already be used).
  rouletteTime = Math.max(0, rouletteTime - dt);
  const icons = Object.values(C.ITEMS).map((it) => it.icon);
  const showing = kart.item && rouletteTime > 0 ? icons[Math.floor(race.time * 14) % icons.length] : icon;
  if (showing !== itemButton.textContent) itemButton.textContent = showing;
  if (kart.item !== shownItem) {
    if (kart.item) rouletteTime = C.ROULETTE_TIME;
    shownItem = kart.item;
    itemButton.setAttribute('aria-label', kart.item ? `Use item: ${kart.item}` : 'Item (none held)');
  }
  const count = race.phase === 'countdown' ? Math.max(1, Math.ceil(race.countdown)) : 0; // countdown number showing, 0 once racing
  bannerTime = Math.max(0, bannerTime - dt);
  big.textContent = count || (race.time < 1 ? 'GO!' : bannerTime > 0 ? banner : '');
  big.style.fontSize = count || race.time < 1 ? '' : '64px'; // announcements are smaller than the countdown
  big.style.alignItems = count || race.time < 1 ? '' : 'flex-start'; // and sit near the top, clear of the kart
  big.style.paddingTop = count || race.time < 1 ? '' : '48px';
  fade.style.opacity = Math.max(0, fadeTime -= dt) * 3; // the white flash when the player is put back on the road

  // Minimap: track outline, then a dot per kart with the player's on top.
  mapCtx.clearRect(0, 0, map.width, map.height);
  mapCtx.lineJoin = 'round';
  mapCtx.strokeStyle = '#3a2a1a'; mapCtx.lineWidth = 12; mapCtx.stroke(mapPath);
  mapCtx.strokeStyle = '#ffffff'; mapCtx.lineWidth = 7; mapCtx.stroke(mapPath);
  for (const h of track.hazards) { // moving hazards, as small red dots
    if (h.kind !== 'mover') continue;
    const at = moverAt(track, h, race.time), [hx, hy] = toMap(at.x, at.z);
    mapCtx.beginPath(); mapCtx.arc(hx, hy, 3, 0, Math.PI * 2); mapCtx.fillStyle = '#ff1744'; mapCtx.fill();
  }
  [...race.karts.keys()].sort((a, b) => (a === race.me) - (b === race.me)).forEach((i) => {
    const [px, py] = toMap(race.karts[i].x, race.karts[i].z);
    mapCtx.beginPath();
    mapCtx.arc(px, py, i === race.me ? 9 : 6, 0, Math.PI * 2);
    mapCtx.fillStyle = (C.CATS.find((c) => c.id === race.karts[i].cat) ?? C.CATS[0]).fur;
    mapCtx.fill();
    mapCtx.strokeStyle = i === race.me ? '#ffffff' : '#3a2a1a'; mapCtx.lineWidth = 3; mapCtx.stroke();
  });

  // Results panel, once this player has finished.
  const finished = kart.finishTime != null;
  const sinceFinish = finished ? race.time - kart.finishTime : 0; // seconds since the player crossed the line
  results.hidden = !(finished && sinceFinish > C.RESULTS_DELAY);
  document.body.classList.toggle('done', !results.hidden); // hides the touch buttons behind the standings // the standings wait a moment, so the celebration is seen first
  for (let burst = 0; finished && sinceFinish < C.RESULTS_DELAY + 2 && burst < 3; burst++) {
    // Confetti: bright puffs thrown up round the player's kart.
    puff(kart.x + (Math.random() - 0.5) * 8, groundAt(track, kart.x, kart.z, kart.trackIndex, kart.branch).y + 1 + Math.random() * 4, kart.z + (Math.random() - 0.5) * 8,
      ['#ff6f61', '#ffd23f', '#4fc3f7', '#88b04b', '#ce93d8'][Math.floor(Math.random() * 5)], 0.5, 9);
  }
  const finishers = race.karts.filter((k) => k.finishTime != null).length;
  if (finished && finishers !== shownFinishers) {
    shownFinishers = finishers;
    $('standings').textContent = race.order
      .map((k) => `${ordinal(k.place)}  ${k.name}${k === kart ? ' (you)' : ''}  ${k.finishTime != null ? k.finishTime.toFixed(1) + 's' : '...'}`).join('\n');
  }

  // Sound
  setEngine(race.phase === 'countdown' ? 0 : Math.abs(kart.speed) / C.MAX_SPEED);
  hear('count', count, (before, now) => (now ? sfx.count() : sfx.go()));
  hear('boost', boosting, (before, now) => now && sfx.boost());
  hear('stun', kart.stunTime > 0, (before, now) => now && sfx.hit());
  hear('item', kart.item, (before, now) => (now ? sfx.pickup() : sfx.use()));
  hear('air', kart.y > 0, (before, now) => now && sfx.jump());
  hear('finished', finished, (before, now) => now && sfx.finish());
  hear('airborne', kart.y !== 0, (before, now) => { if (before && !now) { sfx.land(); shake = 0.6; } });
  hear('stunShake', kart.stunTime > 0, (before, now) => { if (now) { shake = 1; sfx.meow(); } });
  hear('rescued', kart.rescued, (before, now) => { if (now) { sfx.fall(); fadeTime = 0.33; firstFrame = true; } }); // fell in a gap: flash, and snap the camera to the new spot
  hear('sky', kart.branch >= 0 && track.branches[kart.branch].lift > 0 && kart.vy > 0, (before, now) => now && sfx.launch());
  hear('lap', lap, (before, now) => {
    if (before == null || finished) return;
    if (now === C.LAPS) { sfx.finalLap(); banner = 'FINAL LAP!'; playMusic(musicKey, C.MUSIC_TEMPO[1]); } else { sfx.lap(); banner = `LAP ${now}`; }
    bannerTime = 1.6;
  });
  hear('music', race.phase, (before, now) => now === 'racing' && playMusic(musicKey, C.MUSIC_TEMPO[0]));
  if (finished) playMusicOnce(null);
  setScreech(kart.driftDir && kart.y === 0 && !finished ? 0.5 + 0.5 * Math.min(1, kart.driftTime) : 0);
}

function frame(now) {
  // Slow phone? Drop the drawing resolution a step whenever frames have been slow for a while.
  frameAverage += ((now - last) / 1000 - frameAverage) * 0.03;
  if (frameAverage > C.SLOW_FRAME && now - lastDrop > 3000 && renderer.getPixelRatio() > C.MIN_PIXEL_RATIO) {
    renderer.setPixelRatio(Math.max(C.MIN_PIXEL_RATIO, renderer.getPixelRatio() - 0.25));
    lastDrop = now;
    frameAverage = 1 / 60; // start measuring afresh at the new resolution
  }
  const dt = Math.min((now - last) / 1000, C.MAX_FRAME_TIME); // seconds since last frame, capped
  last = now;
  animateScenery(now / 1000);
  skyDome.position.copy(camera.position);
  if (race) {
    stepRace(race, input, dt);
    if (socket && !race.authority) {
      // Report this phone's kart to the server a few times a second, and any item request at once.
      sendTimer += dt;
      if (sendTimer >= 1 / C.NET_SEND_RATE) {
        sendTimer = 0;
        socket.send({ t: 'state', k: Object.fromEntries(PHYSICS_FIELDS.map((f) => [f, race.karts[race.me][f]])) });
      }
      if (race.itemRequested) { race.itemRequested = false; socket.send({ t: 'item' }); }
    }
    drawRace(dt);
  } else {
    // Menu and lobby: the camera slowly circles the chosen cat and kart on the start line of the chosen track.
    orbit += dt * 0.25;
    const s = track.samples[0];
    camera.position.set(s.x + Math.cos(orbit) * 11, s.y + 4.5, s.z + Math.sin(orbit) * 11);
    camera.lookAt(s.x, s.y + 1.6, s.z);
    camera.fov = C.CAM_FOV;
    // On a wide screen the menu sits on the left, so the picture is shifted to put the kart in the space on the right.
    const wide = innerWidth >= 700 && !menu.hidden;
    if (wide) camera.setViewOffset(innerWidth, innerHeight, -innerWidth * C.MENU_SHIFT, 0, innerWidth, innerHeight);
    else camera.clearViewOffset();
    if (preview) {
      // The preview kart idles: wheels turning, cat bobbing and looking about.
      for (const wheel of preview.wheels) wheel.spin.rotation.x += dt * 6;
      preview.rider.position.y = Math.abs(Math.sin(now / 300)) * 0.25;
      preview.rider.rotation.y = Math.sin(now / 900) * 0.4;
    }
  }
  camera.updateProjectionMatrix();
  renderer.render(scene, camera);
  requestAnimationFrame(frame);
}

for (const id of ['treatbag', 'yarn', 'hairball', 'cucumber']) loadModel(`prop-${id}`); // item models, fetched early so they are ready for the first race

// Developer view: open the page with #models to see every model on a grid, each with a red
// cone at its front, for checking sizes and facing after running tools/models.mjs.
if (location.hash === '#models') {
  const ids = [...C.CATS.map((c) => `cat-${c.id}`), ...C.KARTS.map((k) => `kart-${k.id}`),
    ...new Set(Object.values(C.TRACKS).flatMap((t) => [...t.props, ...t.hazards.map((h) => h.model)])), 'treatbag', 'yarn', 'hairball', 'cucumber']
    .map((id) => (id.includes('-') ? id : `prop-${id}`));
  const sheet = new THREE.Group(); // holds the grid of models
  scene.add(sheet);
  ids.forEach((id, i) => loadModel(id).then(() => {
    const model = getModel(id, 3, 'max') ?? toon(new THREE.BoxGeometry(1, 1, 1), '#ff00ff'); // magenta cube = missing model
    model.position.set((i % 9 - 4) * 5, 0, Math.floor(i / 9) * 6);
    const front = new THREE.Mesh(new THREE.ConeGeometry(0.3, 0.8, 8), dotMat);
    front.position.set(model.position.x, 0.3, model.position.z + 2.4);
    front.rotation.x = Math.PI / 2;
    sheet.add(model, front);
  }));
  menu.hidden = true;
  trackGroup.visible = false;
  scene.background.set('#dfe7ee');
  scene.fog.far = 9000;
  camera.fov = 40;
  camera.position.set(0, 40, 54);
  camera.lookAt(0, 0, 15);
  camera.updateProjectionMatrix();
  window.__camera = camera; // debug handle, so a test script can move the view
  renderer.setAnimationLoop(() => renderer.render(scene, camera));
  throw new Error('model sheet shown; the game is not started'); // stops the game loop from starting
}

// Developer view: open the page with #view-<track id> (for example #view-kitchen) to see that
// track's whole room from above, for checking scenery placed in TRACKS.
if (location.hash.startsWith('#view-') && C.TRACKS[location.hash.slice(6)]) {
  showTrack(location.hash.slice(6));
  const { x0, z0, w, l } = layoutRoom(track, C.TRACKS[trackId]);
  menu.hidden = true;
  scene.fog.far = 9000;
  camera.far = 5000;
  camera.fov = 50;
  camera.updateProjectionMatrix();
  camera.position.set(x0 + w * 0.3, Math.max(w, l) * 0.55, z0 - l * 0.25);
  camera.lookAt(x0 + w / 2, 0, z0 + l * 0.45);
  window.__camera = camera; // debug handles, so a test script can move the view
  window.__view = { x0, z0, w, l, track };
  renderer.setAnimationLoop(() => renderer.render(scene, camera));
  throw new Error('track overview shown; the game is not started'); // stops the game loop from starting
}

showTrack(choice.track);
show('menu');
showPreview();
requestAnimationFrame(frame);
