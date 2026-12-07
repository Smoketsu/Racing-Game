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

// ---- Track (src/track.js) ----
export const TRACK = {
  // Centre line of Kitchen Counter Circuit as [x, z] corner points; a smooth closed curve is drawn through them.
  points: [
    [0, 0], [100, -16], [180, 32], [195, 130], [130, 195], [145, 275],
    [65, 325], [-32, 292], [-50, 195], [-130, 162], [-162, 65], [-97, 0],
  ],
  width: 24, // road width (m)
  sampleCount: 400, // number of evenly spaced points the curve is cut into for physics and meshes
  // Treat Strips. at = where it starts, as a fraction of one lap (0-1);
  // offset = how far its middle sits from the centre line (m, + is left).
  pads: [{ at: 0.2, offset: -7 }, { at: 0.55, offset: 7 }, { at: 0.85, offset: 0 }],
  jumps: [0.275, 0.935], // where each jump ramp starts, as a fraction of one lap; a strip of sink water follows each
  bags: [0.1, 0.45, 0.76], // where each row of Treat Bags sits, as a fraction of one lap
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
// Drivers in grid order from the back: the first is the player. skill is the share of
// full top speed a bot drives at (0-1). fur and box are the cat and kart colours.
export const DRIVERS = [
  { name: 'Nardy', skill: 1, fur: '#f08a24', box: '#c9995c' },
  { name: 'Oreo', skill: 0.8, fur: '#2b2b2b', box: '#92a8d1' },
  { name: 'Patches', skill: 0.82, fur: '#d9a066', box: '#f7cac9' },
  { name: 'Smokey', skill: 0.84, fur: '#8d99a6', box: '#88b04b' },
  { name: 'Miso', skill: 0.86, fur: '#e8d8c3', box: '#6b9ac4' },
  { name: 'Biscuit', skill: 0.88, fur: '#9c6b3f', box: '#ffd23f' },
  { name: 'Mochi', skill: 0.91, fur: '#fafafa', box: '#ff6f61' },
  { name: 'Void', skill: 0.94, fur: '#111111', box: '#b39ddb' },
];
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
