// Every tuning number in the game lives here, so feel can be changed without
// touching game code. Units: metres, seconds, radians unless stated.

// ---- Kart physics (src/kart.js) ----
// Tuned against this track's size: if the track is scaled up, scale MAX_SPEED by the same factor to keep the feel.
export const MAX_SPEED = 44; // top speed on the road with no boost (m/s)
export const ACCEL = 14; // forward acceleration from a standstill; it fades as the kart nears top speed (m/s^2)
export const ACCEL_MIN_SHARE = 0.2; // acceleration never fades below this share of ACCEL, so top speed is actually reached (0-1)
export const BOOST_ACCEL = 40; // acceleration while a boost is active, so boosts kick in at once (m/s^2)
export const BRAKE_DECEL = 30; // how fast holding Brake slows the kart (m/s^2)
export const DRAG_DECEL = 12; // how fast the kart sheds speed when above its current top speed (m/s^2)
export const REVERSE_SPEED = 8; // top speed when reversing with Brake held (m/s)
export const TURN_RATE = 1.6; // heading change at full steering lock (rad/s)
export const TURN_FULL_SPEED = 8; // below this speed steering is scaled down, so a parked kart cannot spin (m/s)
export const TURN_FADE_FROM = 12; // above this speed normal steering starts to weaken (m/s)
export const TURN_AT_TOP_SPEED = 0.5; // share of TURN_RATE left at MAX_SPEED; it keeps shrinking during a boost. Drifts are not weakened, so at speed a drift out-turns normal steering (0-1)
export const STEER_RESPONSE = 5; // how fast steering moves toward the pressed direction (full lock units per second)
export const OFFROAD_SPEED_MULT = 0.55; // top-speed multiplier while off the road
export const OFFROAD_MARGIN = 9; // how far past the road edge a kart can go before hitting the wall (m)
export const WALL_SPEED_CAP = 10; // speed is cut to this while scraping the wall (m/s)
export const GRIP = 7; // how fast the direction of travel catches up with where the kart points (per second); lower = more slide
export const DRIFT_GRIP = 2.2; // the same while drifting, so the tail swings out and the kart runs wide

// ---- Drift and boosts ----
export const DRIFT_MIN_SPEED = 12; // a drift cannot start, and ends, below this speed (m/s)
export const DRIFT_TURN_MULT = 0.7; // turn rate at full lock into a drift, as a share of normal full lock; below 1 so drifts are long sweeping arcs that fit this track's corners
export const DRIFT_BASE = 0.6; // share of the drift turn that happens with no steering held; the rest follows the steering (0-1)
export const DRIFT_CHARGE_TIMES = [0.8, 1.8]; // drift time needed for Purr Boost level 1 and level 2 (s)
export const PURR_BOOST_TIME = [0.7, 1.4]; // boost duration granted by level 1 and level 2 (s)
export const BOOST_SPEED_MULT = 1.35; // top-speed multiplier during any boost
export const PAD_BOOST_TIME = 1.0; // boost duration from driving over a Treat Strip (s)

// ---- Tracks (src/track.js) ----
export const SAMPLE_SPACING = 2.92; // distance between the evenly spaced points a track is cut into for physics and meshes (m)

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

// Each track:
//   name   - shown in the menu
//   points - centre line as [x, z] corner points; a smooth closed curve is drawn through them
//   width  - road width (m)
//   pads   - Treat Strips. at = where it starts, as a fraction of one lap (0-1);
//            offset = how far its middle sits from the centre line (m, + is left)
//   jumps  - where each jump ramp starts, as a fraction of one lap; a strip of water follows each
//   bags   - where each row of Treat Bags sits, as a fraction of one lap
//            (pads, jumps and bags may be left out: buildTrack then places them on the straightest stretches)
//   colors - road, the two ground checker colours, sky/fog, the strip after jumps, and the trackside props
//   props  - ids from PROP_MODELS: the 3D models scattered beside this track
export const TRACKS = {
  kitchen: {
    name: 'Kitchen Counter',
    points: [
      [0, 0], [100, -16], [180, 32], [195, 130], [130, 195], [145, 275],
      [65, 325], [-32, 292], [-50, 195], [-130, 162], [-162, 65], [-97, 0],
    ],
    width: 24,
    pads: [{ at: 0.2, offset: -7 }, { at: 0.55, offset: 7 }, { at: 0.85, offset: 0 }],
    jumps: [0.275, 0.935],
    bags: [0.1, 0.45, 0.76],
    colors: { road: '#6b5b95', groundA: '#bfe3d0', groundB: '#a8d5be', sky: '#ffe9c9', water: '#4fc3f7', props: ['#ff6f61', '#ffd23f', '#88b04b', '#92a8d1', '#f7cac9'] },
    props: ['mug', 'toaster'],
  },
  living: {
    name: 'Living Room',
    points: [
      [0, 0], [130, 0], [230, 50], [250, 160], [170, 230], [60, 190],
      [-20, 250], [-120, 300], [-230, 240], [-250, 120], [-170, 30], [-80, 5],
    ],
    width: 24,
    pads: [{ at: 0.1, offset: 7 }, { at: 0.3, offset: -7 }, { at: 0.7, offset: 0 }],
    jumps: [0.49, 0.91],
    bags: [0.2, 0.44, 0.8],
    colors: { road: '#7a4b3a', groundA: '#e8c9a0', groundB: '#dbb98c', sky: '#d9ecff', water: '#ff8a65', props: ['#c0392b', '#e6b89c', '#5d737e', '#f4d35e', '#8e7dbe'] },
    props: ['sofa', 'yarnbasket'],
  },
  cafe: {
    name: 'Cat Cafe',
    points: ring([210, 165, 215, 170, 220, 165, 210, 170, 215, 165], 1.25, 0.95),
    width: 24,
    colors: { road: '#8d6e63', groundA: '#ffe0b2', groundB: '#ffcc80', sky: '#fff3e0', water: '#a1887f', props: ['#f48fb1', '#fff59d', '#bcaaa4', '#80cbc4', '#ffab91'] },
    props: ['coffeecup', 'cupcake'],
  },
  vet: {
    name: 'The Vet',
    points: ring([240, 235, 150, 235, 240, 150, 235, 240, 150], 1.1, 1),
    width: 24,
    colors: { road: '#607d8b', groundA: '#e0f7fa', groundB: '#b2ebf2', sky: '#e8f5e9', water: '#ef9a9a', props: ['#4dd0e1', '#ffffff', '#ef5350', '#a5d6a7', '#90caf9'] },
    props: ['carrier', 'pillbottle'],
  },
  bath: {
    name: 'Bathtub Bend',
    points: ring([270, 200, 150, 200, 270, 200, 150, 200], 1, 1.05),
    width: 24,
    colors: { road: '#5c8fbf', groundA: '#e1f5fe', groundB: '#b3e5fc', sky: '#e0f2f1', water: '#ffffff', props: ['#ffee58', '#f8bbd0', '#81d4fa', '#ffffff', '#ce93d8'] },
    props: ['rubberduck', 'soap'],
  },
  bedroom: {
    name: 'Bedroom',
    points: ring([190, 245, 190, 150, 190, 245, 190, 150, 210, 165], 1.15, 1),
    width: 24,
    colors: { road: '#7e57c2', groundA: '#ede7f6', groundB: '#d1c4e9', sky: '#1a237e', water: '#ffd54f', props: ['#f06292', '#9575cd', '#fff176', '#4fc3f7', '#ffb74d'] },
    props: ['pillow', 'slipper'],
  },
  backyard: {
    name: 'Backyard',
    points: ring([260, 215, 240, 170, 250, 200, 165, 230, 190, 250, 175, 220], 1.2, 1),
    width: 24,
    colors: { road: '#8d6e63', groundA: '#aed581', groundB: '#9ccc65', sky: '#b3e5fc', water: '#4fc3f7', props: ['#ef5350', '#ffee58', '#ab47bc', '#ff7043', '#66bb6a'] },
    props: ['flowerpot', 'wateringcan'],
  },
  laundry: {
    name: 'Laundry Room',
    points: ring([175, 175, 175, 175, 175, 175, 175, 175], 1.5, 0.85),
    width: 24,
    colors: { road: '#546e7a', groundA: '#f5f5f5', groundB: '#e0e0e0', sky: '#e3f2fd', water: '#81d4fa', props: ['#42a5f5', '#ffffff', '#ffca28', '#ec407a', '#26a69a'] },
    props: ['sock', 'detergent'],
  },
  attic: {
    name: 'Attic',
    points: ring([170, 240, 170, 240, 170, 240], 1.15, 1),
    width: 24,
    colors: { road: '#6d4c41', groundA: '#bcaaa4', groundB: '#a1887f', sky: '#4e342e', water: '#ffe082', props: ['#8d6e63', '#ffcc80', '#90a4ae', '#a1887f', '#d7ccc8'] },
    props: ['oldtrunk', 'lamp'],
  },
  petstore: {
    name: 'Pet Store',
    points: ring([240, 190, 240, 190, 215, 215, 190, 240, 190, 240, 215, 215], 1.15, 1),
    width: 24,
    colors: { road: '#00897b', groundA: '#fff9c4', groundB: '#fff59d', sky: '#fce4ec', water: '#4dd0e1', props: ['#ff7043', '#42a5f5', '#66bb6a', '#ffca28', '#ab47bc'] },
    props: ['fishbowl', 'kibblebag'],
  },
  alley: {
    name: 'Alley Cat Alley',
    points: ring([190, 170, 190, 170, 190, 170, 190, 170, 190, 170], 1.55, 0.85),
    width: 24,
    colors: { road: '#455a64', groundA: '#78909c', groundB: '#607d8b', sky: '#263238', water: '#ffd54f', props: ['#546e7a', '#8d6e63', '#ffb300', '#90a4ae', '#6d4c41'] },
    props: ['trashcan', 'fishbone'],
  },
  salon: {
    name: 'Grooming Salon',
    points: ring([220, 160, 235, 180, 150, 230, 165, 240, 185, 155, 225], 1.1, 1.05),
    width: 24,
    colors: { road: '#ec407a', groundA: '#fce4ec', groundB: '#f8bbd0', sky: '#f3e5f5', water: '#ba68c8', props: ['#f06292', '#ba68c8', '#4dd0e1', '#fff176', '#ffffff'] },
    props: ['hairbrush', 'shampoo'],
  },
};
export const PAD_WIDTH = 6; // width of a Treat Strip, a quarter of the road, so only one or two karts fit (m)
export const PAD_SAMPLES = 5; // length of a Treat Strip, in track samples
export const RAMP_SAMPLES = 2; // length of a jump ramp, in track samples
export const WATER_SAMPLES = 6; // length of the water after a ramp, in track samples; karts that land in it are slowed like off-road
export const JUMP_SPEED = 9; // upward speed a ramp gives a kart at top speed; slower karts get less, so they fall short (m/s)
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
export const BOT_DRIFT_ANGLE = 0.15; // heading error above which a bot starts a drift (rad)
export const BOT_LANE_SPREAD = 7; // bots' preferred lanes are spread this far either side of the centre line (m)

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
export const SPRAY_RANGE = 80; // Spray Bottle reaches karts ahead within this distance (m)
export const YARN_SPEED = 65; // Yarn Ball speed, faster than a boosting kart (m/s)
export const YARN_LIFE = 6; // Yarn Ball disappears after this long (s)
export const TRAP_LIFE = 30; // Hairballs and Cucumbers disappear after this long (s)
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
export const CAT_SINK = 0.45; // how far the cat sits down into the kart, as a share of the kart model's height (0-1)
export const KART_LENGTH_PAD = 0.9; // a kart model is this much longer than its physics body, so wheels and trim stick out (m)
export const PROP_SCALE = 1.4; // trackside prop models are this many times the size of the placeholder shapes they replace
export const MODEL_FACING = -Math.PI / 2; // turn applied to every model: the generator makes them facing +X, the game wants +Z (rad)
// Turn for single models that came out facing some other way, by model id (rad); replaces MODEL_FACING for that model.
export const MODEL_YAW = {
  'kart-can': 0, // generated lengthwise along +X with the lid at +X; this puts the open lid at the back
  'kart-sink': 0, // generated lengthwise along X; this puts the tap at the back
};

// ---- Camera and visuals (src/main.js) ----
export const CAM_DISTANCE = 9; // how far behind the kart the camera sits (m)
export const CAM_HEIGHT = 3.2; // how high above the ground the camera sits (m)
export const CAM_LOOK_AHEAD = 6; // the camera aims at a point this far in front of the kart (m)
export const CAM_FOLLOW = 4.5; // how quickly the camera catches up with the kart (higher = stiffer)
export const CAM_FOV = 58; // field of view when standing still (degrees)
export const CAM_SPEED_FOV = 78; // field of view at top speed; the view widens as the kart speeds up, which is most of the sense of speed (degrees)
export const CAM_BOOST_FOV = 92; // field of view while boosting (degrees)
export const SPEED_LINES_FROM = 0.8; // share of top speed at which anime speed lines start to fade in (0-1)
export const SPEED_LINES_OPACITY = [0.25, 0.8]; // speed-line strength at top speed, and while boosting (0-1)
export const BODY_ROLL = 0.2; // how far the kart body leans at full steering lock (rad)
export const BOOST_PITCH = 0.15; // how far the nose lifts while boosting (rad)
export const HOP_TIME = 0.25; // length of the little hop when a drift starts (s)
export const HOP_HEIGHT = 0.5; // peak height of that hop (m)
export const MAX_FRAME_TIME = 0.05; // longest time step simulated in one frame, so a stutter cannot fling the kart (s)
export const MAX_PIXEL_RATIO = 2; // cap on render resolution scale, to protect phone frame rate
