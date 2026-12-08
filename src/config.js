// Every tuning number in the game lives here, so feel can be changed without
// touching game code. Units: metres, seconds, radians unless stated.

// ---- Kart physics (src/kart.js) ----
// Every speed and acceleration below is tuned against the size of the tracks: when MAP_SCALE (see Tracks) changes,
// multiply these by the same factor to keep the feel. They were last set for MAP_SCALE 1.3.
export const MAX_SPEED = 57; // top speed on the road with no boost (m/s)
export const ACCEL = 18; // forward acceleration from a standstill; it fades as the kart nears top speed (m/s^2)
export const ACCEL_MIN_SHARE = 0.2; // acceleration never fades below this share of ACCEL, so top speed is actually reached (0-1)
export const BOOST_ACCEL = 52; // acceleration while a boost is active, so boosts kick in at once (m/s^2)
export const BRAKE_DECEL = 39; // how fast holding Brake slows the kart (m/s^2)
export const DRAG_DECEL = 16; // how fast the kart sheds speed when above its current top speed (m/s^2)
export const REVERSE_SPEED = 10; // top speed when reversing with Brake held (m/s)
export const TURN_RATE = 1.6; // heading change at full steering lock (rad/s)
export const TURN_FULL_SPEED = 10; // below this speed steering is scaled down, so a parked kart cannot spin (m/s)
export const TURN_FADE_FROM = 16; // above this speed normal steering starts to weaken (m/s)
export const TURN_AT_TOP_SPEED = 0.5; // share of TURN_RATE left at MAX_SPEED; it keeps shrinking during a boost. Drifts are not weakened, so at speed a drift out-turns normal steering (0-1)
export const STEER_RESPONSE = 5; // how fast steering moves toward the pressed direction (full lock units per second)
export const OFFROAD_SPEED_MULT = 0.55; // top-speed multiplier while off the road
export const OFFROAD_MARGIN = 16; // how far past the road edge a kart can go before hitting the wall (m)
export const WALL_SPEED_CAP = 13; // speed is cut to this while scraping the wall (m/s)
export const GRIP = 7; // how fast the direction of travel catches up with where the kart points (per second); lower = more slide
export const DRIFT_GRIP = 2.2; // the same while drifting, so the tail swings out and the kart runs wide

// ---- Drift and boosts ----
export const DRIFT_MIN_SPEED = 16; // a drift cannot start, and ends, below this speed (m/s)
export const DRIFT_TURN_MULT = 0.7; // turn rate at full lock into a drift, as a share of normal full lock; below 1 so drifts are long sweeping arcs that fit this track's corners
export const DRIFT_BASE = 0.6; // share of the drift turn that happens with no steering held; the rest follows the steering (0-1)
export const DRIFT_CHARGE_TIMES = [0.8, 1.8]; // drift time needed for Purr Boost level 1 and level 2 (s)
export const PURR_BOOST_TIME = [0.7, 1.4]; // boost duration granted by level 1 and level 2 (s)
export const BOOST_SPEED_MULT = 1.35; // top-speed multiplier during any boost
export const PAD_BOOST_TIME = 1.0; // boost duration from driving over a Treat Strip (s)

// ---- Tracks (src/track.js) ----
export const BANK_MAX = 0.2; // steepest banking on the tightest turns: how far the road tilts, outside edge up (rad)
export const BANK_FROM = 1 / 125; // turns gentler than this are not banked at all (curvature, 1 / turn radius in m)
export const BANK_FULL = 1 / 85; // turns at least this tight get the full BANK_MAX
export const BANK_WINDOW = 12; // banking is worked out from the turn averaged over this many samples either side, so it eases in and out
export const BANK_GRIP = 0.8; // on a fully banked turn, this share of the usual weakening of steering at speed is taken away, so the turn can be held flat out without a drift (0-1)
export const SLOPE_SPEED = 0.5; // top speed changes by this share of the road's gradient: with 0.5, a 10% climb is 5% slower and a 10% descent 5% faster
export const MAP_SCALE = 1.3; // every track's layout, room and scenery below is written at its original size and enlarged by this
export const SAMPLE_SPACING = 3.8; // distance between the evenly spaced points a track is cut into for physics and meshes (m)

// Makes a closed loop of corner points from distances to the centre, one per equal slice of a circle.
// Loops built this way can never cross themselves.
//   radii            - distance from the centre for each corner point, going round (m)
//   stretchX, stretchZ - widen (above 1) or narrow (below 1) the whole loop along X and Z
function ring(radii, stretchX = 1, stretchZ = 1) {
  return radii.map((r, i) => {
    const angle = (i / radii.length) * Math.PI * 2;
    return [Math.round(Math.sin(angle) * r * stretchX), Math.round(-Math.cos(angle) * r * stretchZ)];
  });
}

// Makes corner points for a track drawn as straight edges with rounded corners.
// The lap starts halfway along the edge from the last corner to the first.
//   corners - the [x, z] corners, in driving order
//   cut     - how far before and after each corner the curve leaves the straight edge (m); bigger = gentler corner
function rounded(corners, cut = 55) {
  const toward = ([ax, az], [bx, bz], d) => { // the point d metres from a toward b
    const len = Math.hypot(bx - ax, bz - az);
    return [Math.round(ax + (bx - ax) * d / len), Math.round(az + (bz - az) * d / len)];
  };
  const last = corners.at(-1), first = corners[0];
  return [[Math.round((last[0] + first[0]) / 2), Math.round((last[1] + first[1]) / 2)],
    ...corners.flatMap((c, i) => [toward(c, corners.at(i - 1), cut), toward(c, corners[(i + 1) % corners.length], cut)])];
}

// Hazard builders. Every track has a "hazards" list made of these two kinds.
// A mover is an object on the road that affects a kart touching it. With along, sweep and
// rate left at 0 it just sits there.
//   model   - 3D model drawn for it (public/models/prop-<model>.glb)
//   size    - how big it is drawn, and (half of it plus 1 m) how close a kart must be to touch it (m)
//   effect  - what it does to the kart: 'stun' (spin out), 'slow', 'startle' (fright jump and slow),
//             'slip' (almost no grip for a moment) or 'bounce' (thrown high into the air)
//   at      - where it starts, as a fraction of one lap (0-1)
//   lateral - its middle position across the road, metres left of the centre line
//   along   - how fast it travels round the track, in track samples per second (negative = against the traffic)
//   sweep   - how far it swings either side of lateral (m)
//   rate    - how fast it swings (rad/s)
const mover = (model, size, effect, at, { lateral = 0, along = 0, sweep = 0, rate = 0 } = {}) =>
  ({ kind: 'mover', model, size, effect, at, lateral, along, sweep, rate });
// A zone is a stretch of road, the full width, that changes how karts in it drive.
//   at, length - where it starts (fraction of one lap) and how long it is (track samples)
//   color      - colour of the patch drawn on the road while the zone is on
//   period, on - a blinking zone is on for the first "on" seconds of every "period" seconds; leave out for always on
//   grip       - grip multiplier inside (below 1 = slippery)
//   speed      - top-speed multiplier inside
//   push       - sideways shove inside (m/s, + is to the left)
//   effect     - a mover-style effect applied to karts inside
//   model, size - 3D model stood at the roadside where the zone starts, and how big it is drawn (m)
const zone = (at, length, color, opts) => ({ kind: 'zone', at, length, color, ...opts });

// Scenery builders. Every track has a "scenery" list made of these three kinds of piece.
// where is either [x, z], a spot in the world (m), or { at, out }: beside the road at a
// fraction of one lap, out metres left of the centre line (negative = right, 0 = over the road).
// opts may give: y (height of its underside above the track, m; negative for things standing on the floor
// below a raised track), turn (degrees; left out, it faces into the room away from the nearest wall, or the road),
// and for box only tilt (degrees it leans over sideways).
// Motion, for any piece: bob (it floats up and down this many metres), spin (it turns steadily, rad/s),
// sway (it rocks from side to side by this many radians).
const place = (where) => (Array.isArray(where) ? { x: where[0], z: where[1] } : where);
// A furniture model (public/models/prop-<id>.glb), size metres along its longest side.
const model = (id, where, size, opts) => ({ kind: 'model', id, size, ...place(where), ...opts });
// A plain block: size is [width, height, length] in metres.
const box = (where, size, color, opts) => ({ kind: 'box', size, color, ...place(where), ...opts });
// A table on four legs that the road can run under: size is [width, height, length] of the whole table.
const table = (where, size, color, opts) => ({ kind: 'table', size, color, ...place(where), ...opts });
// Something to drive under: a stand over the road at lap fraction "at", with a furniture model on top.
//   id, size - the model and how big it is (m); color - the stand's colour
const over = (at, id, size, color) => [table({ at, out: 0 }, [72, 40, 80], color), model(id, { at, out: 0 }, size, { y: 40 })];
export const TABLE_LEG = 5; // thickness of a table leg (m)

// Branch builders. Every track has a "branches" list: roads that leave the main loop and rejoin it further on.
//   from, to - where it leaves and rejoins, as fractions of one lap (to must be the larger)
//   via      - points it passes through on the way, each [at, out]: beside the main loop at lap fraction
//              "at", out metres left of its centre line (negative = right). Empty = a straight line.
// A shortcut is shorter than the main road but narrow, so it is easy to clip a wall.
const shortcut = (from, to, via = []) => ({ from, to, via, width: SHORTCUT_WIDTH });
// An alternate route is as wide as the main road and a little longer, with a Treat Strip half way along.
const alternate = (from, to, via) => ({ from, to, via, pad: true });
// A skyway is a second level: a spring pad in the run-off beside the main road throws karts up onto a narrow
// elevated road that may cross over the main one, with a Treat Strip on it; at its end karts drop back down.
//   side - which side of the main road the pad is on: 1 = left, -1 = right
//   via  - as for other branches, for the elevated part; the pad and the open air after it always run parallel to the main road
const skyway = (from, to, side, via = []) => ({ from, to, via, width: SHORTCUT_WIDTH, pad: true, lift: SKY_HEIGHT, side });
export const SKY_HEIGHT = 11; // how far above the main road a skyway runs (m)
export const SKY_PAD_OUT = 9; // how far beyond the main road's edge the middle of a skyway's spring pad sits, out in the run-off (m)
export const SKY_PAD_SAMPLES = 5; // length of the spring pad, in track samples
export const SKY_GAP_SAMPLES = 12; // after the pad there is open air for this many samples before the elevated road begins
export const SKY_EXIT_SAMPLES = 2; // the last samples of a skyway are back at ground level: karts fall off the end onto them
export const SKY_JUMP = 27; // upward speed the spring pad gives (m/s); enough to rise SKY_HEIGHT while crossing the gap
export const SKY_LAUNCH_SPEED = 48; // the spring pad also brings a slower kart up to this forward speed (m/s)
export const SKY_GUIDE = 4; // how quickly a launched kart is drawn onto the line of the skyway while in the air (per second)
export const SHELF_EXTRA = 10; // a skyway's shelf is this much wider than its road on one side, to hold the track's props (m)
export const SHELF_PROP_EVERY = 8; // one prop stands on the shelf every this many samples
export const SHELF_PROP_SIZE = 7; // how big those props are (m)
export const SKY_MARGIN = 3; // run-off between the edge of an elevated road and its guard rail (m)
export const DROP_STEP = 1.5; // a kart on the ground whose road drops away by more than this in one step is in the air (m)
export const SHORTCUT_WIDTH = 14; // road width of a shortcut (m)

// Each track:
//   name   - shown in the menu
//   points - centre line as [x, z] corner points; a smooth closed curve is drawn through them
//   width  - road width (m)
//   pads   - Treat Strips. at = where it starts, as a fraction of one lap (0-1);
//            offset = how far its middle sits from the centre line (m, + is left)
//   jumps  - where each jump ramp starts, as a fraction of one lap; a strip of water follows each
//   bags   - where each row of Treat Bags sits, as a fraction of one lap
//            (pads, jumps and bags may be left out: buildTrack then places them on the straightest stretches)
//   colors - road, the two ground colours, sky/fog, the bottom of the gap after each jump, the trackside props, the tunnel,
//            and shelf: the colour of the shelf its skyway runs along
//   props  - the two 3D models scattered beside this track and stood as giant gate posts along it (public/models/prop-<id>.glb)
//   seams  - the road's surface pattern as [band, lines]: the road is shaded in alternating bands "band"
//            samples long (0 = none: carpet, tarmac), with "lines" thin lines running along it (tiles need both, planks only bands)
//   room   - the place the track is in:
//              margin - the room's walls stand this far outside the track's bounding box (m)
//              ground - { pattern, tile }: pattern of the surface the track lies on, in the two ground colours,
//                       repeating every tile metres. Patterns: 'checker', 'planks', 'bricks', 'stripes', 'plain'
//              walls  - { pattern, a, b, tile, height }: the room's walls (two colours; height in m). Left out = none
//              raised - the track is on top of something (a counter, a bed, a tub):
//                       { height, edge, side, floor }: how high above the room's floor (m), how far the top reaches
//                       beyond the track's bounding box (m), the colour of its sides, and the floor's { pattern, a, b, tile }
//              pool   - { color, depth }: the inside of the loop is sunk and filled with water
//   scenery - furniture and fittings placed by hand (see the builders above)
//   branches - shortcuts and alternate routes (see the builders above)
//   tunnels - tunnels over the road as [at, length] pairs: lap fraction where each starts, and its length in track samples.
//            colors.tunnel is their colour; glassTunnel: true makes them see-through (a hamster tube)
//   hills  - the road's height round the lap as [at, height] pairs: lap fraction and metres above the floor;
//            it rises and falls smoothly between them, and is flat at the last height round to the first.
//            Banking on tight turns is added automatically on top (see BANK_MAX).
//   hazards - this track's own hazard, as a list of movers and zones (see the builders above)
export const TRACKS = {
  kitchen: {
    name: 'Kitchen Counter',
    points: [
      [0, 0], [125, -20], [225, 40], [244, 163], [163, 244], [181, 344],
      [81, 406], [-40, 365], [-63, 244], [-163, 203], [-203, 81], [-121, 0],
    ],
    width: 28,
    pads: [{ at: 0.13, offset: -7 }, { at: 0.57, offset: 7 }, { at: 0.8, offset: 0 }],
    jumps: [0.47, 0.89], // on the only two straight stretches: a jump in a bend throws karts wide
    bags: [0.1, 0.43, 0.76],
    colors: { road: '#6b5b95', groundA: '#e3bd8b', groundB: '#c99a63', sky: '#fff3df', water: '#4fc3f7', props: ['#ff6f61', '#ffd23f', '#88b04b', '#92a8d1', '#f7cac9'], tunnel: '#ffca28', shelf: '#b98b5a' }, // shelf: its skyway is a wooden wall shelf
    props: ['mug', 'toaster'],
    room: {
      margin: 370, ground: { pattern: 'planks', tile: 28 }, // a butcher-block counter top
      walls: { pattern: 'checker', a: '#fff8e7', b: '#ffe9c4', tile: 50, height: 560 },
      raised: { height: 90, edge: 60, side: '#f4f1ea', floor: { pattern: 'checker', a: '#f5f5f5', b: '#4a4a4a', tile: 80 } },
    },
    scenery: [
      ...over(0.219, 'toaster', 60, '#c9995c'), // a bread board bridge with the toaster on it
      box([22, 481], [590, 330, 20], '#b3d4e0', { y: -90, turn: 180 }), // tiled backsplash behind the counter
      box([22, 448], [590, 90, 50], '#8d6e63', { y: 130, turn: 180 }), // wall cupboards above it
      model('fridge', [488, 188], 340, { y: -90 }),
      model('faucet', { at: 0.49, out: 39 }, 34), // the tap over the sink jump
      model('kettle', [38, 188], 70, { sway: 0.03, bob: 0.4 }),
      model('toaster', [-88, 88], 55),
      model('mug', [88, 300], 40),
    ],
    branches: [shortcut(0.36, 0.52), skyway(0.03, 0.17, -1, [[0.145, 0]])],
    tunnels: [[0.76, 22]], // a cereal box lying on its side
    hills: [[0.56, 0], [0.62, 6], [0.68, 6], [0.74, 0]],
    seams: [3, 3],
    hazards: [
      // Stove burners: they glow on and off; a cat that drives over a hot one jumps and is slowed.
      zone(0.37, 10, '#ff3d00', { period: 4, on: 2, effect: 'startle', model: 'burner', size: 6 }),
      zone(0.64, 10, '#ff3d00', { period: 4, on: 2, effect: 'startle', model: 'burner', size: 6 }),
    ],
  },
  living: {
    name: 'Living Room',
    points: [
      [0, 0], [130, 0], [230, 50], [250, 160], [170, 230], [60, 190],
      [-20, 250], [-120, 300], [-230, 240], [-250, 120], [-170, 30], [-80, 5],
    ],
    width: 28,
    pads: [{ at: 0.1, offset: 7 }, { at: 0.3, offset: -7 }, { at: 0.7, offset: 0 }],
    jumps: [0.49, 0.91],
    bags: [0.2, 0.44, 0.8],
    colors: { road: '#7a4b3a', groundA: '#d9a066', groundB: '#b97a45', sky: '#d9ecff', water: '#ff8a65', props: ['#c0392b', '#e6b89c', '#5d737e', '#f4d35e', '#8e7dbe'], tunnel: '#c9995c', shelf: '#8d5a3a' }, // shelf: its skyway is a bookshelf plank
    props: ['couch', 'yarnbasket'],
    room: {
      margin: 200, ground: { pattern: 'planks', tile: 36 }, // wooden floorboards
      walls: { pattern: 'stripes', a: '#cfe3c8', b: '#bcd6b4', tile: 40, height: 300 },
    },
    scenery: [
      ...over(0.84, 'couch', 95, '#8d5a3a'), // under the sofa
      table([0, 0], [150, 42, 110], '#8d5a3a', { turn: 0 }), // coffee table over the start straight
      box([0, 105], [300, 0.4, 100], '#c0392b', { turn: 0 }), // rug in the middle of the room
      box([0, 105], [270, 0.6, 76], '#e6b89c', { turn: 0 }),
      model('couch', [0, -115], 210),
      model('tv', [0, 420], 200),
      model('bookshelf', [-370, 150], 230),
      model('armchair', [340, 150], 120),
      model('yarnbasket', [-140, 105], 50, { sway: 0.05 }),
    ],
    branches: [skyway(0.08, 0.25, 1, [[0.225, 0]]), alternate(0.3, 0.46, [[0.348, 54], [0.412, 54]])],
    tunnels: [[0.62, 30]], // a cardboard box
    hills: [[0.36, 0], [0.44, 8], [0.52, 0]],
    seams: [2, 0],
    hazards: [
      // Robot vacuums: they trundle round the track against the traffic, weaving, and spin out karts they bump.
      mover('vacuum', 5, 'stun', 0.3, { along: -5, sweep: 7, rate: 0.8 }),
      mover('vacuum', 5, 'stun', 0.75, { along: -5, sweep: 7, rate: 0.8 }),
    ],
  },
  cafe: {
    name: 'Cat Cafe',
    points: ring([210, 165, 215, 170, 220, 165, 210, 170, 215, 165], 1.25, 0.95),
    width: 28,
    colors: { road: '#8d6e63', groundA: '#ffe0b2', groundB: '#ffcc80', sky: '#fff3e0', water: '#a1887f', props: ['#f48fb1', '#fff59d', '#bcaaa4', '#80cbc4', '#ffab91'], tunnel: '#6d4c41', shelf: '#8d6e63' }, // shelf: its skyway is a serving shelf
    props: ['coffeecup', 'cupcake'],
    room: {
      margin: 130, ground: { pattern: 'checker', tile: 44 }, // cafe floor tiles
      walls: { pattern: 'stripes', a: '#f8bbd0', b: '#fce4ec', tile: 50, height: 280 },
    },
    scenery: [
      // Cafe tables the road runs under, each with a chair either side.
      ...[0.12, 0.3, 0.55, 0.7, 0.95].flatMap((at) => [
        table({ at, out: 0 }, [96, 55, 96], '#6d4c41'),
        model('chair', { at, out: 78 }, 80), model('chair', { at, out: -78 }, 80),
      ]),
      table([0, -10], [130, 55, 130], '#6d4c41', { turn: 0 }), // the big table in the middle
      model('coffeecup', [-20, -20], 45, { y: 55 }), model('cupcake', [25, 10], 40, { y: 55, spin: 0.5 }),
      box([0, 270], [330, 60, 50], '#8d6e63'), // the serving counter
      model('espresso', [-80, 270], 80, { y: 60 }), model('cupcake', [40, 270], 45, { y: 60 }), model('coffeecup', [110, 270], 40, { y: 60 }),
    ],
    branches: [skyway(0.61, 0.76, -1, [[0.735, 0]]), alternate(0.37, 0.52, [[0.415, 54], [0.475, 54]])],
    tunnels: [[0.186, 20]], // under the counter
    hills: [[0.18, 0], [0.26, 7], [0.34, 0], [0.58, 0], [0.66, 7], [0.74, 0]],
    seams: [4, 3],
    hazards: [
      // Spilled coffee: puddles that take away a kart's grip for a moment.
      ...[[0.1, -5], [0.22, 6], [0.33, 0], [0.5, -7], [0.62, 5], [0.75, -3], [0.88, 7]].map(([at, lateral]) => mover('coffeespill', 5, 'slip', at, { lateral })),
    ],
  },
  vet: {
    name: 'The Vet',
    points: rounded([[290, 0], [290, 200], [100, 200], [30, 140], [-60, 140], [-130, 200], [-290, 200], [-290, 0]], 40),
    width: 28,
    colors: { road: '#607d8b', groundA: '#e0f7fa', groundB: '#b2ebf2', sky: '#e8f5e9', water: '#ef9a9a', props: ['#4dd0e1', '#ffffff', '#ef5350', '#a5d6a7', '#90caf9'], tunnel: '#42a5f5', shelf: '#b0bec5' }, // shelf: its skyway is a steel instrument counter
    props: ['carrier', 'pillbottle'],
    room: {
      margin: 130, ground: { pattern: 'checker', tile: 30 }, // clinic floor tiles
      walls: { pattern: 'plain', a: '#c8e6c9', b: '#c8e6c9', tile: 50, height: 220 },
    },
    scenery: [
      ...over(0.864, 'carrier', 60, '#b0bec5'),
      table({ at: 0.08, out: 0 }, [90, 50, 110], '#b0bec5'), // steel examination tables over the road
      table({ at: 0.6, out: 0 }, [90, 50, 110], '#b0bec5'),
      model('desk', [165, 95], 110),
      model('carrier', [-185, 95], 80, { sway: 0.05 }),
      model('cabinet', [-378, 100], 130), model('cabinet', [378, 100], 130),
      box([-150, 333], [70, 150, 5], '#80cbc4'), box([150, 333], [70, 150, 5], '#80cbc4'), // doors
      box([0, 333], [50, 16, 5], '#ef5350', { y: 120 }), box([0, 333], [16, 50, 5], '#ef5350', { y: 103 }), // red cross
    ],
    branches: [shortcut(0.12, 0.26), skyway(0.3, 0.49, -1, [[0.465, 0]])],
    tunnels: [[0.7, 26]], // a pet carrier
    hills: [[0.42, 0], [0.5, 9], [0.58, 0]],
    seams: [0, 3],
    hazards: [
      // Syringes: they slide back and forth across the corridor; a jab makes the cat drowsy (slowed).
      ...[0.2, 0.27, 0.56, 0.75].map((at) => mover('syringe', 5, 'slow', at, { sweep: 9, rate: 1.6 })),
    ],
  },
  bath: {
    name: 'Bathtub Bend',
    points: ring([200, 200, 200, 200, 200, 200, 200, 200, 200, 200, 200, 200], 1.5, 0.7),
    width: 28,
    colors: { road: '#5c8fbf', groundA: '#ffffff', groundB: '#b3e5fc', sky: '#e0f2f1', water: '#ffffff', props: ['#ffee58', '#f8bbd0', '#81d4fa', '#ffffff', '#ce93d8'], tunnel: '#f48fb1', shelf: '#eceff1' }, // shelf: its skyway is a towel shelf
    props: ['rubberduck', 'soap'],
    room: {
      margin: 230, ground: { pattern: 'checker', tile: 24 }, // the tiled deck round the tub
      walls: { pattern: 'checker', a: '#e1f5fe', b: '#ffffff', tile: 40, height: 460 },
      raised: { height: 70, edge: 74, side: '#ffffff', floor: { pattern: 'checker', a: '#81d4fa', b: '#ffffff', tile: 60 } },
      pool: { color: '#4fc3f7', depth: 5 },
    },
    scenery: [
      ...over(0.06, 'shampoo', 60, '#f8bbd0'), // a bath caddy
      model('faucet', [-295, -140], 110),
      model('rubberduck', [-90, 10], 80, { y: -5, turn: 60, bob: 1.5, spin: 0.15, sway: 0.06 }), model('rubberduck', [110, -30], 50, { y: -5, turn: -120, bob: 1.2, spin: -0.2, sway: 0.08 }),
      model('shampoo', [315, 165], 60), model('soap', [-315, 165], 50),
      model('toilet', [440, -250], 250, { y: -70 }),
      box([0, -290], [260, 1, 120], '#f8bbd0', { y: -70, turn: 0 }), // bath mat on the floor
    ],
    branches: [skyway(0.23, 0.39, -1, [[0.365, 0]]), shortcut(0.7, 0.86), alternate(0.34, 0.52, [[0.394, 54], [0.466, 54]])],
    tunnels: [[0.58, 26]], // a rolled-up towel
    hills: [[0.1, 0], [0.25, 8], [0.4, 0], [0.6, 0], [0.75, 8], [0.9, 0]],
    seams: [2, 5],
    hazards: [
      // Soap slicks: long stretches of the tub rim with almost no grip.
      zone(0.22, 35, '#f8bbd0', { grip: 0.25, model: 'soap', size: 7 }),
      zone(0.72, 35, '#f8bbd0', { grip: 0.25, model: 'soap', size: 7 }),
    ],
  },
  bedroom: {
    name: 'Bedroom',
    points: rounded([[220, 0], [220, 380], [40, 380], [40, 180], [-220, 180], [-220, 0]]),
    width: 28,
    colors: { road: '#7e57c2', groundA: '#d1c4e9', groundB: '#b39ddb', sky: '#1a237e', water: '#ffd54f', props: ['#f06292', '#9575cd', '#fff176', '#4fc3f7', '#ffb74d'], tunnel: '#f06292', shelf: '#6d4c41' }, // shelf: its skyway is a headboard shelf
    props: ['pillow', 'slipper'],
    room: {
      margin: 300, ground: { pattern: 'checker', tile: 90 }, // patchwork quilt
      walls: { pattern: 'stripes', a: '#303f9f', b: '#283593', tile: 50, height: 440 },
      raised: { height: 60, edge: 40, side: '#9575cd', floor: { pattern: 'planks', a: '#a1887f', b: '#795548', tile: 60 } },
    },
    scenery: [
      ...over(0.205, 'teddy', 70, '#f06292'), // a breakfast tray with teddy sitting on it
      box([5, 440], [560, 200, 24], '#6d4c41', { y: -60, turn: 180 }), // headboard
      model('pillow', [-165, 365], 110, { turn: 180 }), model('pillow', [-55, 365], 110, { turn: 180 }),
      model('teddy', [-110, 265], 120, { turn: 180, sway: 0.04 }),
      model('nightstand', [385, 420], 210, { y: -60, turn: 180 }),
      model('wardrobe', [-405, 120], 330, { y: -60 }),
      model('slipper', [360, -130], 110, { y: -60 }), model('slipper', [400, -40], 110, { y: -60 }),
      box([5, -150], [300, 1, 130], '#f06292', { y: -60, turn: 0 }), // bedside rug
    ],
    branches: [shortcut(0.28, 0.45), skyway(0.03, 0.16, -1, [[0.135, 0]])],
    tunnels: [[0.78, 28]], // under the blanket
    hills: [[0.08, 0], [0.16, 6], [0.24, 0], [0.46, 0], [0.54, 6], [0.62, 0], [0.74, 0], [0.82, 7], [0.9, 0]],
    seams: [0, 0],
    hazards: [
      // Pillows: drive into one and the kart is thrown high into the air.
      ...[[0.12, 4], [0.31, -5], [0.4, 0], [0.55, 6], [0.71, -4], [0.86, 3]].map(([at, lateral]) => mover('pillow', 5, 'bounce', at, { lateral })),
    ],
  },
  backyard: {
    name: 'Backyard',
    points: ring([260, 215, 240, 170, 250, 200, 165, 230, 190, 250, 175, 220], 1.2, 1),
    width: 34,
    colors: { road: '#8d6e63', groundA: '#aed581', groundB: '#9ccc65', sky: '#b3e5fc', water: '#4fc3f7', props: ['#ef5350', '#ffee58', '#ab47bc', '#ff7043', '#66bb6a'], tunnel: '#795548', shelf: '#a1887f' }, // shelf: its skyway is the top of a fence
    props: ['flowerpot', 'wateringcan'],
    room: {
      margin: 150, ground: { pattern: 'stripes', tile: 50 }, // mown lawn
      walls: { pattern: 'planks', a: '#a1887f', b: '#6d4c41', tile: 30, height: 50 }, // garden fence
    },
    scenery: [
      ...over(0.47, 'flowerpot', 60, '#8d6e63'), ...over(0.7, 'wateringcan', 60, '#8d6e63'), // garden benches
      model('doghouse', [-20, -30], 120),
      model('tree', [-350, 250], 230, { sway: 0.02 }), model('tree', [310, -310], 230, { sway: 0.02 }), model('tree', [80, 40], 150, { sway: 0.03 }),
      model('shed', [320, 255], 150),
      model('wateringcan', [-120, 40], 60), model('flowerpot', [-350, -310], 80),
    ],
    branches: [shortcut(0.26, 0.41), alternate(0.04, 0.18, [[0.082, 54], [0.138, 54]]), skyway(0.06, 0.29, -1, [[0.265, 0]])],
    tunnels: [[0.87, 22]], // a hollow log
    hills: [[0.08, 0], [0.22, 10], [0.36, 2], [0.56, 12], [0.76, 0]],
    seams: [5, 0],
    hazards: [
      // Sprinklers: they switch on and off; wet road is slippery and slow.
      ...[0.2, 0.52, 0.83].map((at) => zone(at, 16, '#4fc3f7', { period: 5, on: 2.5, grip: 0.2, speed: 0.75, model: 'sprinkler', size: 5 })),
    ],
  },
  laundry: {
    name: 'Laundry Room',
    points: ring([175, 175, 175, 175, 175, 175, 175, 175], 1.5, 0.85),
    width: 28,
    colors: { road: '#546e7a', groundA: '#f5f5f5', groundB: '#e0e0e0', sky: '#e3f2fd', water: '#81d4fa', props: ['#42a5f5', '#ffffff', '#ffca28', '#ec407a', '#26a69a'], tunnel: '#b0bec5', shelf: '#b0bec5' }, // shelf: its skyway is a shelf over the machines
    props: ['sock', 'detergent'],
    room: {
      margin: 125, ground: { pattern: 'checker', tile: 36 }, // utility-room floor tiles
      walls: { pattern: 'checker', a: '#e3f2fd', b: '#ffffff', tile: 30, height: 260 },
    },
    scenery: [
      box([0, 60], [640, 2, 2], '#eceff1', { y: 95, turn: 0 }), ...[-250, -160, -70, 20, 110, 200].map((x) => model('sock', [x, 60], 50, { y: 46, turn: 0, sway: 0.25 })), // a second washing line
      // A row of machines along the back wall.
      ...[-300, -150, 0, 150, 300].map((x, i) => model(i % 2 ? 'tumbledryer' : 'washer', [x, 222], 140)),
      model('ironingboard', [0, 0], 200, { turn: 90 }),
      model('detergent', [-150, 20], 70), model('detergent', [330, -215], 90),
      box([0, -60], [640, 2, 2], '#eceff1', { y: 95, turn: 0 }), // washing line across the room
      ...[-210, -120, -30, 60, 150].map((x) => model('sock', [x, -60], 50, { y: 46, turn: 0, sway: 0.25 })),
    ],
    branches: [skyway(0.03, 0.25, -1, [[0.225, 0]]), shortcut(0.7, 0.86), alternate(0.43, 0.57, [[0.472, -54], [0.528, -54]])],
    tunnels: [[0.6, 22]], // a steel air duct
    hills: [[0.22, 0], [0.38, 7], [0.54, 0]],
    seams: [4, 3],
    hazards: [
      // Tumble dryer vents: a steady wind blows karts across the road.
      zone(0.12, 22, '#b3e5fc', { push: 13, model: 'tumbledryer', size: 8 }),
      zone(0.32, 22, '#b3e5fc', { push: -13, model: 'tumbledryer', size: 8 }),
      zone(0.75, 22, '#b3e5fc', { push: 13, model: 'tumbledryer', size: 8 }),
    ],
  },
  attic: {
    name: 'Attic',
    points: rounded([[250, 0], [250, 150], [130, 300], [10, 150], [-110, 300], [-250, 150], [-250, 0]]),
    width: 24,
    colors: { road: '#6d4c41', groundA: '#bcaaa4', groundB: '#a1887f', sky: '#4e342e', water: '#ffe082', props: ['#8d6e63', '#ffcc80', '#90a4ae', '#a1887f', '#d7ccc8'], tunnel: '#c9995c', shelf: '#5d4037' }, // shelf: its skyway is a roof beam
    props: ['oldtrunk', 'lamp'],
    room: {
      margin: 90, ground: { pattern: 'planks', tile: 30 }, // bare floorboards
      walls: { pattern: 'planks', a: '#5d4037', b: '#3e2723', tile: 40, height: 265 },
    },
    scenery: [
      ...[30, 120, 210].map((z) => box([0, z], [430, 8, 8], '#4e342e', { y: 92, turn: 0 })), // roof beams across the room, over the track
      // The sloping roof: two big panels leaning together over the middle, and the post that holds the ridge up.
      box([-172, 129], [425, 6, 460], '#6d4c41', { y: 140, turn: 0, tilt: 35 }),
      box([172, 129], [425, 6, 460], '#6d4c41', { y: 140, turn: 0, tilt: -35 }),
      box([0, 75], [10, 258, 10], '#4e342e'),
      box([0, 353], [70, 70, 4], '#ffe082', { y: 120 }), // window in the end wall
      model('boxstack', [-120, 72], 85), model('boxstack', [300, 300], 110),
      model('rockinghorse', [110, 72], 85, { sway: 0.12 }),
      model('oldtrunk', [-300, 300], 90),
    ],
    branches: [shortcut(0.1, 0.3), skyway(0.36, 0.51, -1, [[0.485, 0]])],
    tunnels: [[0.6, 30]], // a cardboard box
    hills: [[0.05, 0], [0.3, 14], [0.62, 14], [0.88, 0]],
    seams: [1, 0],
    hazards: [
      // Cobwebs: sticky clumps that slow a kart that drives through one.
      ...[[0.11, 3], [0.16, -5], [0.42, 4], [0.5, -3], [0.63, 5], [0.72, -4], [0.78, 0]].map(([at, lateral]) => mover('cobweb', 5, 'slow', at, { lateral })),
    ],
  },
  petstore: {
    name: 'Pet Store',
    points: rounded([[220, 0], [220, 280], [110, 280], [110, 110], [0, 110], [0, 280], [-110, 280], [-110, 110], [-220, 110], [-220, 0]], 50),
    pads: [{ at: 0.23, offset: -7 }, { at: 0.97, offset: 7 }, { at: 0.54, offset: 0 }], // placed by hand: the automatic spot boosted karts straight into a hairpin
    jumps: [0.21, 0.87],
    bags: [0.15, 0.81, 0.54],
    width: 28,
    colors: { road: '#00897b', groundA: '#fff9c4', groundB: '#fff59d', sky: '#fce4ec', water: '#4dd0e1', props: ['#ff7043', '#42a5f5', '#66bb6a', '#ffca28', '#ab47bc'], tunnel: '#ff9800', shelf: '#ffa726' }, // shelf: its skyway is a shop shelf
    props: ['fishbowl', 'kibblebag'],
    room: {
      margin: 120, ground: { pattern: 'checker', tile: 30 }, // shop floor tiles
      walls: { pattern: 'stripes', a: '#b2dfdb', b: '#e0f2f1', tile: 50, height: 240 },
    },
    scenery: [
      ...[-130, 0, 130].map((x, i) => box([x, 0], [80, 26, 3], ['#ef5350', '#ffa726', '#42a5f5'][i], { y: 55, turn: 90 })), // sale banners hanging over the start straight
      // Shelf units between the aisles, stacked with stock.
      ...[[165, 135, '#ef5350'], [55, 255, '#42a5f5'], [-55, 150, '#66bb6a'], [-165, 255, '#ffa726']].flatMap(([x, z, color]) => [
        box([x, z], [32, 70, 130], color, { turn: 0 }),
        ...[18, 36, 54, 70].map((y) => box([x, z], [36, 2.5, 134], '#fff4e0', { y, turn: 0 })), // shelf boards
        model('kibblebag', [x, z - 35], 36, { y: 70 }), model('fishbowl', [x, z + 30], 30, { y: 70 }),
      ]),
      ...[-200, -60, 80, 220].map((x) => model('aquarium', [x, 345], 110)), // fish tanks along the back wall
      model('cattree', [-300, 50], 100), model('birdcage', [300, 330], 120, { sway: 0.07 }),
    ],
    branches: [skyway(0.64, 0.81, -1, [[0.785, 0]]), alternate(0.03, 0.13, [[0.06, -54], [0.1, -54]])],
    tunnels: [[0.29, 22]], // a see-through hamster tube
    glassTunnel: true,
    hills: [[0.28, 0], [0.35, 8], [0.42, 0], [0.57, 0], [0.64, 8], [0.71, 0]],
    seams: [3, 0],
    hazards: [
      // Hamster balls: escaped hamsters roll along the aisles, slower than the karts, weaving; bumping one spins the kart out.
      ...[0.2, 0.5, 0.8].map((at) => mover('hamsterball', 4.5, 'stun', at, { along: 6, sweep: 6, rate: 1.2 })),
    ],
  },
  alley: {
    name: 'Alley Cat Alley',
    points: rounded([[310, 0], [310, 130], [100, 130], [40, 180], [-40, 180], [-100, 130], [-310, 130], [-310, 0], [-80, 0], [-20, -50], [60, -50], [120, 0]], 40),
    width: 24,
    colors: { road: '#455a64', groundA: '#607d8b', groundB: '#455a64', sky: '#263238', water: '#ffd54f', props: ['#546e7a', '#8d6e63', '#ffb300', '#90a4ae', '#6d4c41'], tunnel: '#37474f', shelf: '#37474f' }, // shelf: its skyway is a fire escape
    props: ['trashcan', 'fishbone'],
    room: {
      margin: 60, ground: { pattern: 'bricks', tile: 14 }, // cobbles
      walls: { pattern: 'bricks', a: '#8d4a3a', b: '#5d2f25', tile: 22, height: 320 }, // the buildings either side
    },
    scenery: [
      ...over(0.935, 'trashcan', 50, '#5d4037'),
      // Lit windows in the buildings.
      ...[-300, -180, -60, 60, 180, 300].flatMap((x, i) => [
        box([x, -108], [34, 46, 3], i % 3 ? '#ffd54f' : '#37474f', { y: 80 }), box([x, -108], [34, 46, 3], i % 2 ? '#37474f' : '#ffd54f', { y: 190 }),
        box([x, 238], [34, 46, 3], i % 2 ? '#ffd54f' : '#37474f', { y: 80 }), box([x, 238], [34, 46, 3], i % 3 ? '#37474f' : '#ffd54f', { y: 190 }),
      ]),
      model('dumpster', [-200, 65], 64), model('dumpster', [170, 65], 64),
      model('streetlamp', [-30, 62], 110), model('streetlamp', [-205, 65], 90), model('streetlamp', [205, 65], 90),
      model('trashcan', [60, 70], 34), model('fishbone', [-110, 60], 26, { spin: 0.8, bob: 1, y: 3 }),
    ],
    branches: [shortcut(0.24, 0.45), shortcut(0.54, 0.65), alternate(0.65, 0.78, [[0.689, 54], [0.741, 54]]), skyway(0.11, 0.3, -1, [[0.275, 0]])],
    tunnels: [[0.83, 28]], // a drain pipe
    hills: [[0.28, 0], [0.35, 9], [0.42, 0], [0.78, 0], [0.85, 9], [0.92, 0]],
    seams: [0, 0],
    hazards: [
      // Rats: they dart across the alley, fast; hitting one spins the kart out.
      ...[0.08, 0.3, 0.48, 0.57, 0.84].map((at) => mover('rat', 3.5, 'stun', at, { sweep: 8, rate: 3 })),
    ],
  },
  salon: {
    name: 'Grooming Salon',
    points: ring([220, 160, 235, 180, 150, 230, 165, 240, 185, 155, 225], 1.1, 1.05),
    width: 28,
    colors: { road: '#ec407a', groundA: '#fce4ec', groundB: '#f8bbd0', sky: '#f3e5f5', water: '#ba68c8', props: ['#f06292', '#ba68c8', '#4dd0e1', '#fff176', '#ffffff'], tunnel: '#ce93d8', shelf: '#ce93d8' }, // shelf: its skyway is a glass shelf
    props: ['hairbrush', 'shampoo'],
    room: {
      margin: 130, ground: { pattern: 'checker', tile: 36 }, // salon floor tiles
      walls: { pattern: 'stripes', a: '#f8bbd0', b: '#f48fb1', tile: 44, height: 260 },
    },
    scenery: [
      ...over(0.59, 'pettub', 70, '#ce93d8'),
      ...[-130, 10, 150].map((z) => model('vanity', [-286, z], 110)), // dressing tables along one wall
      model('salonchair', [-50, -10], 110, { spin: 0.3 }),
      model('pettub', [75, 30], 120),
      table({ at: 0.5, out: 0 }, [112, 50, 96], '#ce93d8'), // grooming tables over the road
      table({ at: 0.03, out: 0 }, [112, 50, 96], '#ce93d8'),
      model('shampoo', [300, 300], 80), model('hairbrush', [300, -300], 80),
    ],
    branches: [shortcut(0.13, 0.28), alternate(0.72, 0.83, [[0.753, -54], [0.797, -54]]), skyway(0.64, 0.86, -1, [[0.835, 0]])],
    tunnels: [[0.31, 22]], // a salon hood dryer
    hills: [[0.3, 0], [0.4, 8], [0.5, 0]],
    seams: [2, 2],
    hazards: [
      // Hair dryers: they puff on and off, blasting karts sideways.
      ...[0.1, 0.38, 0.55, 0.85].map((at, i) => zone(at, 14, '#f8bbd0', { period: 3, on: 1.5, push: i % 2 ? -16 : 16, model: 'hairdryer', size: 7 })),
    ],
  },
};
// Enlarge every track by MAP_SCALE: its layout, room and scenery. Road width, hazards and
// anything measured in laps or track samples keep their written values.
for (const t of Object.values(TRACKS)) {
  const by = (v) => v * MAP_SCALE;
  t.points = t.points.map((p) => p.map(by));
  const { room } = t;
  room.margin = by(room.margin);
  room.ground.tile = by(room.ground.tile);
  if (room.walls) Object.assign(room.walls, { tile: by(room.walls.tile), height: by(room.walls.height) });
  if (room.raised) {
    Object.assign(room.raised, { height: by(room.raised.height), edge: by(room.raised.edge) });
    room.raised.floor.tile = by(room.raised.floor.tile);
  }
  for (const p of t.scenery) {
    for (const key of ['x', 'z', 'y', 'out', 'bob']) if (p[key] != null) p[key] = by(p[key]);
    p.size = p.kind === 'model' ? by(p.size) : p.size.map(by);
  }
}
export const PAD_WIDTH = 6; // width of a Treat Strip, a quarter of the road, so only one or two karts fit (m)
export const PAD_SAMPLES = 5; // length of a Treat Strip, in track samples
export const RAMP_SAMPLES = 3; // length of a jump ramp, in track samples
export const WATER_SAMPLES = 12; // length of the gap after a ramp, in track samples; karts that fall into it are put back before the jump
export const JUMP_SPEED = 17.5; // upward speed a ramp gives a kart going fast enough; slower karts get less, so they fall short (m/s)
export const JUMP_FULL_AT = 0.8; // share of top speed at which a kart gets the full JUMP_SPEED (0-1)
export const JUMP_RISE = 10; // how far the road climbs to each jump, which is also how deep the gap after the ramp is (m)
export const JUMP_APPROACH = 14; // the climb to a jump starts this many samples before the ramp
export const JUMP_DESCENT = 30; // after the gap the road takes this many samples to come back down
export const RAMP_HEIGHT = 3; // height of the kicker at the lip of each ramp (m)
export const LAND_BOOST_TIME = 0.6; // boost given for landing a ramp jump on the road beyond the gap (s)
export const RESPAWN_BACK = 30; // a kart that falls into a gap is put back on the road this many samples before the ramp
export const RESPAWN_DROP = 6; // it drops in from this height (m)
export const RESPAWN_SPEED = 0.9; // and is already moving at this share of top speed, enough for the ramp to launch it fully (0-1)
export const BERM_WIDTH = 45; // where a road is above the floor, the ground slopes up to it over this distance beyond the wall (m)
export const HOOP_RADIUS = 15; // radius of the hoop karts fly through over each gap (m)
export const TUNNEL_HEIGHT = 15; // height of the top of a tunnel's arch (m)
export const GANTRY_HEIGHT = 15; // height of the banner over the start / finish line (m)
export const GRAVITY = 25; // how fast airborne karts are pulled back down (m/s^2)
export const LOCATE_WINDOW = 12; // how many samples either side of the kart's last position are searched each frame

// ---- Race rules and bots (src/race.js) ----
export const LAPS = 3; // laps per race
export const COUNTDOWN_TIME = 3; // seconds of countdown before the start
export const CATCHUP_MAX = 0.08; // extra top speed for the kart in last place (0.08 = 8%), scaled down to nothing for first place
export const KART_RADIUS = 1.5; // karts closer than twice this bump each other apart (m)
export const GRID_FIRST_ROW = 4; // how far behind the start line the front grid row sits, in track samples
export const GRID_ROW_GAP = 3; // gap between grid rows, in track samples
export const GRID_SIDE_OFFSET = 4; // how far left or right of the centre line each grid slot sits (m)
// Cats are cosmetic. id is used in saved choices and network messages; fur is the coat colour.
export const CATS = [
  { id: 'nardy', name: 'Nardy', fur: '#f08a24' },
  { id: 'oreo', name: 'Oreo', fur: '#2b2b2b' },
  { id: 'patches', name: 'Patches', fur: '#d9a066' },
  { id: 'smokey', name: 'Smokey', fur: '#8d99a6' },
  { id: 'miso', name: 'Miso', fur: '#e8d8c3' },
  { id: 'biscuit', name: 'Biscuit', fur: '#9c6b3f' },
  { id: 'mochi', name: 'Mochi', fur: '#fafafa' },
  { id: 'void', name: 'Void', fur: '#111111' },
];
// Karts carry the stats. speed, accel and handling are 1-5 and total 9 for every kart.
// color and size ([width, height, length] in metres) shape the placeholder body;
// model is the 3D model file used instead when it has loaded.
export const KARTS = [
  { id: 'box', name: 'Cardboard Box', speed: 3, accel: 3, handling: 3, color: '#c9995c', size: [2, 1, 2.6] },
  { id: 'can', name: 'Sardine Can', speed: 4, accel: 2, handling: 3, color: '#b8c4cc', size: [2.2, 0.7, 3] },
  { id: 'sink', name: 'Bathroom Sink', speed: 5, accel: 1, handling: 3, color: '#f4f7f9', size: [2.3, 1.3, 2.4] },
  { id: 'scratcher', name: 'Scratcher Ramp', speed: 2, accel: 4, handling: 3, color: '#b98b5a', size: [1.8, 0.8, 3] },
  { id: 'basket', name: 'Laundry Basket', speed: 2, accel: 3, handling: 4, color: '#6fb1e0', size: [2.2, 1.1, 2.2] },
  { id: 'litter', name: 'Litter Box', speed: 3, accel: 4, handling: 2, color: '#9aa3ab', size: [2.4, 0.8, 2.6] },
];
export const SPEED_PER_STAT = 0.04; // top speed gained or lost per Speed point above or below 3, as a share of MAX_SPEED
export const ACCEL_PER_STAT = 0.15; // acceleration gained or lost per Accel point above or below 3, as a share of ACCEL
export const HANDLING_PER_STAT = 0.1; // turn rate gained or lost per Handling point above or below 3, as a share of TURN_RATE
export const BOT_SKILLS = [0.8, 0.82, 0.84, 0.86, 0.88, 0.91, 0.94]; // share of full top speed each of the seven bots drives at (0-1)
export const MAX_PLAYERS = 8; // karts per race, humans plus bots
export const BOT_LOOK_AHEAD = 16; // how many track samples ahead a bot aims
export const BOT_STEER_GAIN = 4; // how hard a bot steers per radian of heading error
export const BOT_PAD_AHEAD = 26; // a bot heading for a skyway starts steering at its spring pad this many samples before it
export const BOT_DODGE_AHEAD = 40; // a bot swerves for a moving hazard this close in front of it (m)
export const BOT_DODGE = 0.7; // how hard it steers away (0-1 of full lock)
export const BOT_EDGE_FROM = 0.4; // a bot starts steering back toward its lane once it is this far from it, as a share of half the road width (0-1)
export const BOT_EDGE_GAIN = 2; // how hard it steers back, per half road width beyond that
export const BOT_DRIFT_ANGLE = 0.15; // heading error above which a bot starts a drift (rad)
export const BOT_LANE_SPREAD = 8; // bots' preferred lanes are spread this far either side of the centre line (m)

// ---- Items (src/race.js) ----
// Each item: icon shown on the Item button, and from/to = which part of the field can
// be given it, as a share of the running order (0 = first place, 1 = last place).
export const ITEMS = {
  catnip: { icon: '🌿', from: 0, to: 1 }, // short speed boost
  yarn: { icon: '🧶', from: 0, to: 1 }, // rolls ahead, bounces off walls, spins out the first kart it hits
  boxfort: { icon: '📦', from: 0, to: 1 }, // shield that blocks the next hit
  hairball: { icon: '🤢', from: 0, to: 0.5 }, // dropped behind; spins out a kart that drives over it
  cucumber: { icon: '🥒', from: 0, to: 0.5 }, // dropped behind; a cat that reaches it jumps in fright and is slowed
  laser: { icon: '🔦', from: 0.5, to: 1 }, // drags the steering of the kart one place ahead
  spray: { icon: '💦', from: 0.5, to: 1 }, // slows every kart ahead within range
  zoomies: { icon: '⚡', from: 0.8, to: 1 }, // long boost, ignores off-road, spins out karts it touches
};
export const BAG_LATERALS = [-7.5, -2.5, 2.5, 7.5]; // where the Treat Bags in a row sit, metres left of the centre line
export const BAG_RADIUS = 2.5; // a kart this close to a Treat Bag collects it (m)
export const ITEM_BOX_RESPAWN = 5; // time before a collected Treat Bag reappears (s)
export const BOT_ITEM_DELAY = [1, 4]; // a bot uses its item after a random wait between these (s)
export const CATNIP_TIME = 1.5; // Catnip boost duration (s)
export const ZOOMIES_TIME = 4; // Zoomies duration (s)
export const SHIELD_TIME = 8; // how long a Box Fort lasts if nothing hits it (s)
export const HIT_STUN_TIME = 1.0; // how long a spun-out kart cannot steer and is slowed (s)
export const STUN_SPEED_MULT = 0.35; // top-speed multiplier while spun out
export const SLOW_TIME = 1.5; // how long Spray Bottle and Cucumber slow a kart (s)
export const SLOW_SPEED_MULT = 0.6; // top-speed multiplier while slowed
export const LASER_TIME = 2; // how long the Laser Pointer drags a kart's steering (s)
export const LASER_PULL = 0.8; // how much steering the Laser Pointer adds toward one side (0-1)
export const SPRAY_RANGE = 104; // Spray Bottle reaches karts ahead within this distance (m)
export const YARN_SPEED = 85; // Yarn Ball speed, faster than a boosting kart (m/s)
export const YARN_LIFE = 6; // Yarn Ball disappears after this long (s)
export const TRAP_LIFE = 30; // Hairballs and Cucumbers disappear after this long (s)
export const SLIP_TIME = 1.5; // how long a kart has almost no grip after a 'slip' hazard (s)
export const SLIP_GRIP_MULT = 0.12; // grip multiplier during that time
export const BOUNCE_JUMP = 14; // upward speed a 'bounce' hazard gives a kart (m/s)
export const HAZARD_SAFE_TIME = 1.5; // after a track hazard affects a kart, track hazards leave it alone for this long (s)
export const HAZARD_RADIUS = 2.2; // a kart this close to a Yarn Ball, Hairball or Cucumber is hit (m)
export const DROP_DISTANCE = 4; // how far in front of or behind the kart an item appears (m)
export const STARTLE_JUMP = 6; // upward speed of the fright jump a Cucumber causes (m/s)

// ---- Multiplayer (server.js, src/net.js) ----
export const NET_SEND_RATE = 20; // how many times a second each phone sends its kart's state
export const NET_SNAPSHOT_RATE = 15; // how many times a second the server sends the whole race to every phone
export const NET_SMOOTHING = 14; // how quickly other karts glide to their latest known position (higher = snappier)
export const NAME_MAX = 12; // longest player name, in characters
export const ROOM_CODE_LETTERS = 'ABCDEFGHJKLMNPQRSTUVWXYZ'; // letters used in 4-letter room codes; no I or O, which look like 1 and 0
export const FINISH_GRACE = 20; // seconds the server keeps a race running after the last human finishes, so bots can finish

// ---- 3D models (src/main.js; files are made by tools/models.mjs) ----
export const CAT_HEIGHT = 2.1; // how tall a cat model stands in its kart (m)
export const CAT_SINK = 0.3; // how far the cat sits down into the kart, as a share of the kart model's height (0-1)
export const CAT_SEAT_MAX = 0.5; // the cat never sits higher than this above the top of the kart's physics body, so tall trim (a tap, a lid) does not lift it (m)
export const KART_CLEARANCE = 0.3; // how far the kart body rides above the ground, on its wheels (m)
export const KART_LENGTH_PAD = 0.9; // a kart model is this much longer than its physics body, so wheels and trim stick out (m)
export const GATE_COUNT = 5; // pairs of giant props standing either side of the road, spread round the lap
export const GATE_SIZE = 16; // how big those giant props are (m)
export const MODEL_FACING = -Math.PI / 2; // turn applied to every model: the generator makes them facing +X, the game wants +Z (rad)
// Turn for single models that came out facing some other way, by model id (rad); replaces MODEL_FACING for that model.
export const MODEL_YAW = {
  'kart-can': 0, // generated lengthwise along X; this puts its peeled-back lid at the back
  'kart-basket': Math.PI / 2, // it came out as a little van facing backwards; this points its bonnet forward
};

// ---- Camera and visuals (src/main.js) ----
export const CAM_DISTANCE = 7.5; // how far behind the kart the camera sits (m)
export const CAM_HEIGHT = 3.2; // how high above the ground the camera sits (m)
export const CAM_LOOK_AHEAD = 6; // the camera aims at a point this far in front of the kart (m)
export const CAM_FOLLOW = 8; // how quickly the camera catches up with the kart (higher = stiffer)
export const CAM_FOV = 58; // field of view when standing still (degrees)
export const CAM_SPEED_FOV = 70; // field of view at top speed; the view widens as the kart speeds up, which is most of the sense of speed (degrees)
export const CAM_BOOST_FOV = 80; // field of view while boosting (degrees)
export const SPEED_LINES_FROM = 0.8; // share of top speed at which anime speed lines start to fade in (0-1)
export const SPEED_LINES_OPACITY = [0.25, 0.8]; // speed-line strength at top speed, and while boosting (0-1)
export const BODY_ROLL = 0.2; // how far the kart body leans at full steering lock (rad)
export const BOOST_PITCH = 0.15; // how far the nose lifts while boosting (rad)
export const WHEEL_RADIUS = 0.62; // radius of the kart wheels that spin and steer (m)
export const WHEEL_WIDTH = 0.5; // how wide those wheels are (m)
export const WHEEL_STEER = 0.5; // how far the front wheels turn at full steering lock (rad)
export const DRIFT_YAW = 0.3; // extra angle the kart body swings into a drift, on top of the real slide (rad)
export const LAND_SQUASH = 0.3; // how much the kart squashes flat when it lands from a jump, as a share of its height (0-1)
export const PUFF_COUNT = 260; // most smoke and dust puffs on screen at once; the oldest are reused
export const PUFF_LIFE = 0.4; // how long a puff lasts (s)
export const PUFF_EVERY = 0.05; // a drifting, boosting or off-road kart makes puffs this often (s)
export const SKID_COUNT = 500; // most tyre marks on the road at once; the oldest are reused
export const SKID_EVERY = 1.3; // a drifting kart leaves a pair of tyre marks every this many metres
export const HOP_TIME = 0.25; // length of the little hop when a drift starts (s)
export const HOP_HEIGHT = 0.5; // peak height of that hop (m)
export const CAT_LEAN = 0.3; // how far the cat leans into a turn at full steering lock (rad)
export const CAT_LOOK = 0.35; // how far it turns to look into the turn (rad)
export const RESULTS_DELAY = 2.5; // after the player finishes, the standings wait this long while the camera circles the kart (s)
export const ROULETTE_TIME = 0.8; // how long a collected item's icon spins before it settles (s)
export const MENU_SHIFT = 0.3; // on wide screens the menu's 3D picture is shifted right by this share of the screen, into the space beside the menu panel (0-0.5)
export const STEER_REACH = 70; // how far the thumb slides from where it landed for full steering lock (px); the slider drawn on screen is twice this wide
export const SHAKE = 0.5; // how far the camera jolts when the player is hit or lands a jump (m); it dies away in about a third of a second
export const MUSIC_KEYS = [262, 294, 330, 349, 392, 440]; // key notes the music is played in (Hz); each track takes one in turn
export const MUSIC_TEMPO = [132, 168]; // the music's speed at the start of a race, and on the final lap (beats per minute)
export const MAX_FRAME_TIME = 0.05; // longest time step simulated in one frame, so a stutter cannot fling the kart (s)
export const SLOW_FRAME = 1 / 40; // if frames take longer than this on average, the picture is drawn at a lower resolution to keep the game smooth (s)
export const MIN_PIXEL_RATIO = 0.75; // the lowest resolution scale it will drop to
export const MAX_PIXEL_RATIO = 2; // cap on render resolution scale, to protect phone frame rate
