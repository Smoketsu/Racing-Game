extends RefCounted
## Every tuning number of the Godot port, with the same names and values as src/config.js in the
## web version, so the two drive the same. Units: metres, seconds, radians unless stated.

# ---- Kart physics (kart.gd) ----
const MAX_SPEED := 57.0  ## top speed on the road with no boost (m/s)
const ACCEL := 18.0  ## forward acceleration from a standstill; it fades as the kart nears top speed (m/s^2)
const ACCEL_MIN_SHARE := 0.2  ## acceleration never fades below this share of ACCEL (0-1)
const BOOST_ACCEL := 52.0  ## acceleration while a boost is active (m/s^2)
const BRAKE_DECEL := 39.0  ## how fast holding Brake slows the kart (m/s^2)
const DRAG_DECEL := 16.0  ## how fast the kart sheds speed when above its current top speed (m/s^2)
const REVERSE_SPEED := 10.0  ## top speed when reversing with Brake held (m/s)
const TURN_RATE := 1.6  ## heading change at full steering lock (rad/s)
const TURN_FULL_SPEED := 10.0  ## below this speed steering is scaled down, so a parked kart cannot spin (m/s)
const TURN_FADE_FROM := 16.0  ## above this speed normal steering starts to weaken (m/s)
const TURN_AT_TOP_SPEED := 0.5  ## share of TURN_RATE left at MAX_SPEED; drifts are not weakened (0-1)
const STEER_RESPONSE := 5.0  ## how fast steering moves toward the pressed direction (full lock units per second)
const OFFROAD_SPEED_MULT := 0.55  ## top-speed multiplier while off the road
const OFFROAD_MARGIN := 16.0  ## how far past the road edge a kart can go before hitting the wall (m)
const WALL_SPEED_CAP := 13.0  ## speed is cut to this while scraping the wall (m/s)
const GRIP := 7.0  ## how fast the direction of travel catches up with where the kart points (per second)
const DRIFT_GRIP := 2.2  ## the same while drifting, so the tail swings out
const SLOPE_SPEED := 0.5  ## top speed changes by this share of the road's gradient

# ---- Drift and boosts ----
const DRIFT_MIN_SPEED := 16.0  ## a drift cannot start, and ends, below this speed (m/s)
const DRIFT_TURN_MULT := 0.7  ## turn rate at full lock into a drift, as a share of normal full lock
const DRIFT_BASE := 0.6  ## share of the drift turn that happens with no steering held (0-1)
const DRIFT_CHARGE_TIMES := [0.8, 1.8]  ## drift time needed for Purr Boost level 1 and level 2 (s)
const PURR_BOOST_TIME := [0.7, 1.4]  ## boost duration granted by level 1 and level 2 (s)
const BOOST_SPEED_MULT := 1.35  ## top-speed multiplier during any boost

# ---- Tracks (track.gd) ----
const SAMPLE_SPACING := 3.8  ## distance between the evenly spaced points a track is cut into (m)
const LOCATE_WINDOW := 12  ## how many samples either side of the kart's last position are searched each frame
const BANK_MAX := 0.2  ## steepest banking on the tightest turns (rad)
const BANK_FROM := 1.0 / 125.0  ## turns gentler than this are not banked (curvature, 1 / turn radius in m)
const BANK_FULL := 1.0 / 85.0  ## turns at least this tight get the full BANK_MAX
const BANK_WINDOW := 12  ## banking is worked out from the turn averaged over this many samples either side
const BANK_GRIP := 0.8  ## on a fully banked turn, this share of the weakening of steering at speed is taken away (0-1)
const BERM_WIDTH := 30.0  ## where a road is above the floor, the ground slopes up to it over this distance beyond the wall (m)
const LAPS := 3  ## laps per race

# ---- Camera and kart look (main.gd, kart.gd) ----
const CAM_DISTANCE := 7.5  ## how far behind the kart the camera sits (m)
const CAM_HEIGHT := 3.2  ## how high above the road the camera sits (m)
const CAM_LOOK_AHEAD := 6.0  ## the camera aims at a point this far in front of the kart (m)
const CAM_FOLLOW := 8.0  ## how quickly the camera catches up with the kart (higher = stiffer)
const CAM_FOV := 58.0  ## field of view when standing still (degrees)
const CAM_SPEED_FOV := 70.0  ## field of view at top speed (degrees)
const CAM_BOOST_FOV := 80.0  ## field of view while boosting (degrees)
const CAT_HEIGHT := 2.1  ## how tall a cat model stands in its kart (m)
const KART_LENGTH := 3.5  ## how long a kart model is drawn (m)
const KART_CLEARANCE := 0.3  ## how far the kart body rides above the ground (m)
const CAT_SEAT := 1.5  ## height of the cat's underside above the ground (m)
const WHEEL_RADIUS := 0.62  ## radius of the kart wheels (m)
const WHEEL_WIDTH := 0.5  ## how wide they are (m)
const WHEEL_STEER := 0.5  ## how far the front wheels turn at full steering lock (rad)
const BODY_ROLL := 0.2  ## how far the kart body leans at full steering lock (rad)
const DRIFT_YAW := 0.3  ## extra angle the kart body swings into a drift (rad)
const STEER_REACH := 70.0  ## how far the thumb slides from where it landed for full steering lock (px)
const MAX_FRAME_TIME := 0.05  ## longest time step simulated in one frame (s)
const MODEL_FACING := -PI / 2.0  ## turn applied to every model: the generator makes them facing +X, the game wants +Z (rad)
## Turn for single models that came out facing some other way, by model id (rad); replaces MODEL_FACING.
const MODEL_YAW := { "kart-can": 0.0, "kart-basket": PI / 2.0 }
const CATS := ["nardy", "oreo", "patches", "smokey", "miso", "biscuit", "mochi", "void"]
const KARTS := ["box", "can", "sink", "scratcher", "basket", "litter"]
