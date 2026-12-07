// Every tuning number in the game lives here, so feel can be changed without
// touching game code. Units: metres, seconds, radians unless stated.

// ---- Kart physics (src/kart.js) ----
export const MAX_SPEED = 28; // top speed on the road with no boost (m/s)
export const ACCEL = 14; // forward acceleration up to top speed (m/s^2)
export const BOOST_ACCEL = 40; // acceleration while a boost is active, so boosts kick in at once (m/s^2)
export const BRAKE_DECEL = 30; // how fast holding Brake slows the kart (m/s^2)
export const DRAG_DECEL = 12; // how fast the kart sheds speed when above its current top speed (m/s^2)
export const REVERSE_SPEED = 8; // top speed when reversing with Brake held (m/s)
export const TURN_RATE = 1.8; // heading change at full steering lock (rad/s)
export const TURN_FULL_SPEED = 8; // below this speed steering is scaled down, so a parked kart cannot spin (m/s)
export const STEER_RESPONSE = 6; // how fast steering moves toward the pressed direction (full lock units per second)
export const OFFROAD_SPEED_MULT = 0.55; // top-speed multiplier while off the road
export const OFFROAD_MARGIN = 6; // how far past the road edge a kart can go before hitting the wall (m)
export const WALL_SPEED_CAP = 10; // speed is cut to this while scraping the wall (m/s)

// ---- Drift and boosts ----
export const DRIFT_MIN_SPEED = 12; // a drift cannot start, and ends, below this speed (m/s)
export const DRIFT_TURN_MULT = 1.4; // steering multiplier while drifting
export const DRIFT_BASE = 0.5; // share of the drift turn that happens with no steering held; the rest follows the steering (0-1)
export const DRIFT_CHARGE_TIMES = [0.8, 1.8]; // drift time needed for Purr Boost level 1 and level 2 (s)
export const PURR_BOOST_TIME = [0.7, 1.4]; // boost duration granted by level 1 and level 2 (s)
export const BOOST_SPEED_MULT = 1.35; // top-speed multiplier during any boost
export const PAD_BOOST_TIME = 1.0; // boost duration from driving over a Treat Strip (s)

// ---- Track (src/track.js) ----
export const TRACK = {
  // Centre line of Kitchen Counter Circuit as [x, z] corner points; a smooth closed curve is drawn through them.
  points: [
    [0, 0], [60, -10], [110, 20], [120, 80], [80, 120], [90, 170],
    [40, 200], [-20, 180], [-30, 120], [-80, 100], [-100, 40], [-60, 0],
  ],
  width: 14, // road width (m)
  sampleCount: 400, // number of evenly spaced points the curve is cut into for physics and meshes
  pads: [0.2, 0.55, 0.85], // where each Treat Strip starts, as a fraction of one lap (0-1)
};
export const PAD_SAMPLES = 5; // length of a Treat Strip, in track samples
export const LOCATE_WINDOW = 12; // how many samples either side of the kart's last position are searched each frame

// ---- Camera and visuals (src/main.js) ----
export const CAM_DISTANCE = 9; // how far behind the kart the camera sits (m)
export const CAM_HEIGHT = 4; // how high above the ground the camera sits (m)
export const CAM_LOOK_AHEAD = 6; // the camera aims at a point this far in front of the kart (m)
export const CAM_FOLLOW = 6; // how quickly the camera catches up with the kart (higher = stiffer)
export const CAM_FOV = 65; // normal field of view (degrees)
export const CAM_BOOST_FOV = 80; // field of view while boosting, for a sense of speed (degrees)
export const DRIFT_VISUAL_YAW = 0.45; // how far the kart body swings sideways while drifting (rad)
export const MAX_FRAME_TIME = 0.05; // longest time step simulated in one frame, so a stutter cannot fling the kart (s)
export const MAX_PIXEL_RATIO = 2; // cap on render resolution scale, to protect phone frame rate
