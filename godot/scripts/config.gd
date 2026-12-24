extends RefCounted
## Tuning for the Godot courses and karts. Units are metres, seconds and radians unless stated.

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
const STEER_RESPONSE := 6.4  ## how fast steering moves toward the pressed direction (full lock units per second)
const OFFROAD_SPEED_MULT := 0.55  ## top-speed multiplier while off the road
const OFFROAD_MARGIN := 16.0  ## how far past the road edge a kart can go before hitting the wall (m)
const WALL_SPEED_CAP := 13.0  ## low-speed floor for an impact penalty (m/s)
const GRIP := 7.0  ## how fast the direction of travel catches up with where the kart points (per second)
const DRIFT_GRIP := 2.65  ## the same while drifting, so the tail swings out
const SLOPE_SPEED := 0.5  ## top speed changes by this share of the road's gradient

# ---- Drift and boosts ----
const DRIFT_MIN_SPEED := 16.0  ## a drift cannot start, and ends, below this speed (m/s)
const DRIFT_TURN_MULT := 0.81  ## turn rate at full lock into a drift, as a share of normal full lock
const DRIFT_BASE := 0.52  ## share of the drift turn that happens with no steering held (0-1)
const DRIFT_RECOVERY := .24  ## time to blend back to road grip
# Precision exits. The extra grip and reduced boost use the same fraction.
const EXIT_SECONDS := .20
const EXIT_COST := .25
const EXIT_GRIP := 3.4
const DRIFT_CHARGE_TIMES := [0.48, 1.06, 1.75]  ## seconds for blue, amber and violet sparks
const PURR_BOOST_TIME := [0.54, 0.98, 1.56]
const SPARK_COLORS := [Color("fff3d7"), Color("4de5ff"), Color("ffab20"), Color("f58cff")]
const TRICK_SECONDS := .74
const TRICK_REWARD := .55
const LANDING_WINDOW := .20
const DRAFT_SECONDS := .86
const DRAFT_BOOST := .89
const TOAST_JUMP := 19.0
const TOAST_HALF := 6.0
const SPRING_JUMP := 13.0  ## upward speed from a spring pad on the main road: about a second of air, enough for one trick (m/s)
const SPRING_SPEED := 42.0  ## a spring pad brings a slower kart up to this forward speed (m/s)
const SPRING_SAMPLES := 4  ## length of a spring pad, in track samples
const BOOST_SPEED_MULT := 1.35  ## top-speed multiplier during any boost

# ---- Tracks (track.gd) ----
const SAMPLE_SPACING := 3.8  ## distance between the evenly spaced points a track is cut into (m)
const LOCATE_WINDOW := 12  ## how many samples either side of the kart's last position are searched each frame
const BANK_MAX := 0.2  ## steepest banking on the tightest turns (rad)
const BANK_FROM := 1.0 / 125.0  ## turns gentler than this are not banked (curvature, 1 / turn radius in m)
const BANK_FULL := 1.0 / 85.0  ## turns at least this tight get the full BANK_MAX
const BANK_WINDOW := 12  ## banking is worked out from the turn averaged over this many samples either side
const BANK_GRIP := 0.8  ## on a fully banked turn, this share of the weakening of steering at speed is taken away (0-1)
const BERM_WIDTH := 30.0  ## where a road is above the floor, the ground slopes up to it over at most this distance beyond the wall (m)
const BERM_RUN := 1.7  ## that slope reaches out this many metres for every metre the road is above the floor
const BERM_LEAST := 4.0  ## and is never narrower than this (m)
const BASIN_RAMP := 30.0  ## length of the slope down into a basin, and of the one back out, in track samples
const BASIN_ROAD := 3.0  ## height of the road above the bottom of a basin (m)
const BASIN_FACETS := 6  ## flat faces that make up each rounded corner of a basin
const BASIN_LEAN := 0.35  ## how far a basin's sides lean, as a share of its depth
const PAD_WIDTH := 6.0  ## width of a Treat Strip (m)
const PAD_SAMPLES := 5  ## length of a Treat Strip, in track samples
const PAD_BOOST_TIME := 1.0  ## boost duration from driving over a Treat Strip (s)
const RAMP_SAMPLES := 5  ## length of a jump ramp, in track samples
const RUNWAY_SAMPLES := 18  ## raised landing straight beyond the launch strip
const JUMP_SPEED := 20.5  ## upward speed a ramp gives a kart going fast enough (m/s)
const JUMP_FULL_AT := 0.8  ## share of top speed at which a kart gets the full JUMP_SPEED (0-1)
const JUMP_RISE := 7.0  ## how far the road climbs to each jump (m)
const JUMP_APPROACH := 14  ## the climb to a jump starts this many samples before the ramp
const JUMP_DESCENT := 30  ## after the runway the road takes this many samples to come back down
const GRAVITY := 25.0  ## how fast airborne karts are pulled back down (m/s^2)
const LAND_BOOST_TIME := 0.6  ## boost given for landing a ramp jump on the runway (s)
const SKY_GUIDE := 4.0  ## how quickly the skyway launch centres a kart in the air (per second)
const TARGET_RADIUS := 5.2  ## aim the centre of the kart through this inner jump ring
const TARGET_HEIGHT := 13.6
const PERFECT_BOOST := 1.28  ## extra boost for hitting the inner ring, in place of the ordinary landing boost
const HOOP_RADIUS := 17.0  ## radius of the hoop over each runway (m)

# ---- Race rules and bots (main.gd, kart.gd) ----
const START_WINDOW := 1.0
const PERFECT_WINDOW := .42
const START_BOOST := [.0, .52, .92]
const COUNTDOWN_TIME := 3.0  ## seconds of countdown before the start
## Solo races give players and bots the same assistance based on distance to first.
const SOLO_CATCHUP_MAX := 0.12
const CATCHUP_START_M := 10.0
const CATCHUP_FULL_M := 150.0
const PLACE_CATCHUP_MAX := 0.08  ## Multiplayer and flying starts use position.
const KART_RADIUS := 1.5  ## karts closer than twice this bump each other apart (m)
const GRID_FIRST_ROW := 4  ## how far behind the start line the front grid row sits, in track samples
const GRID_ROW_GAP := 3  ## gap between grid rows, in track samples
const GRID_SIDE_OFFSET := 4.0  ## how far left or right of the centre line each grid slot sits (m)
const MAX_PLAYERS := 8  ## karts per race, the player plus bots
const BOT_SKILLS := [0.8, 0.82, 0.84, 0.86, 0.88, 0.91, 0.94]  ## share of full top speed each bot drives at
const BOT_LOOK_AHEAD := 16  ## how many track samples ahead a bot aims
const BOT_STEER_GAIN := 4.0  ## how hard a bot steers per radian of heading error
const BOT_DRIFT_ANGLE := 0.15  ## heading error above which a bot starts a drift (rad)
const BOT_LANE_SPREAD := 8.0  ## bots' preferred lanes are spread this far either side of the centre line (m)
const BOT_EDGE_FROM := 0.4  ## a bot steers back toward its lane once this far from it, as a share of half the road width
const BOT_EDGE_GAIN := 2.0  ## how hard it steers back, per half road width beyond that
# ---- Items (race.gd) ----
## Each item: from/to = which part of the field can be given it, as a share of the running order (0 = first, 1 = last).
const ITEMS := {
	"catnip": { "from": 0.0, "to": 1.0 },  # short speed boost
	"yarn": { "from": 0.0, "to": 1.0 },  # rolls ahead, bounces off walls, spins out the first kart it hits
	"boxfort": { "from": 0.0, "to": 1.0 },  # shield that blocks the next hit
	"hairball": { "from": 0.0, "to": 0.5 },  # dropped behind; spins out a kart that drives over it
	"cucumber": { "from": 0.0, "to": 0.5 },  # dropped behind; a cat that reaches it jumps in fright and is slowed
	"laser": { "from": 0.5, "to": 1.0 },  # drags the steering of the kart one place ahead
	"spray": { "from": 0.5, "to": 1.0 },  # slows every kart ahead within range
	"zoomies": { "from": 0.8, "to": 1.0 },  # long boost, ignores off-road, spins out karts it touches
}
const BAG_LATERALS := [-7.5, -2.5, 2.5, 7.5]  ## where the Treat Bags in a row sit, metres left of the centre line
const BAG_RADIUS := 2.5  ## a kart this close to a Treat Bag collects it (m)
const ITEM_BOX_RESPAWN := 5.0  ## time before a collected Treat Bag reappears (s)
const BOT_ITEM_DELAY := [1.0, 4.0]  ## a bot uses its item after a random wait between these (s)
const CATNIP_TIME := 1.5  ## Catnip boost duration (s)
const ZOOMIES_TIME := 4.0  ## Zoomies duration (s)
const SHIELD_TIME := 8.0  ## how long a Box Fort lasts if nothing hits it (s)
const HIT_STUN_TIME := 1.0  ## how long a spun-out kart cannot steer and is slowed (s)
const STUN_SPEED_MULT := 0.35  ## top-speed multiplier while spun out
const SLOW_TIME := 1.5  ## how long Spray Bottle and Cucumber slow a kart (s)
const SLOW_SPEED_MULT := 0.6  ## top-speed multiplier while slowed
const LASER_TIME := 2.0  ## how long the Laser Pointer drags a kart's steering (s)
const LASER_PULL := 0.8  ## how much steering the Laser Pointer adds toward one side (0-1)
const SPRAY_RANGE := 104.0  ## Spray Bottle reaches karts ahead within this distance (m)
const YARN_SPEED := 85.0  ## Yarn Ball speed (m/s)
const YARN_LIFE := 6.0  ## Yarn Ball disappears after this long (s)
const TRAP_LIFE := 30.0  ## Hairballs and Cucumbers disappear after this long (s)
const HAZARD_RADIUS := 2.2  ## a kart this close to a Yarn Ball, Hairball or Cucumber is hit (m)
const DROP_DISTANCE := 4.0  ## how far in front of or behind the kart an item appears (m)
const STARTLE_JUMP := 6.0  ## upward speed of the fright jump a Cucumber causes (m/s)
const SLIP_TIME := 1.5  ## how long a kart has almost no grip after a 'slip' hazard (s)
const SLIP_GRIP_MULT := 0.12  ## grip multiplier during that time
const BOUNCE_JUMP := 14.0  ## upward speed a 'bounce' hazard gives a kart (m/s)
const SAFE_HALF := 3.6  ## half the width of the clear lane through a zone (m)
const HAZARD_SAFE_TIME := 1.5  ## after a track hazard affects a kart, track hazards leave it alone this long (s)
# ---- Shortcuts and skyways (track.gd, kart.gd) ----
const SKY_HEIGHT := 11.0  ## how far above the main road a skyway runs (m)
const SKY_PAD_SAMPLES := 5  ## length of a skyway's spring pad, in track samples
const SKY_GAP_SAMPLES := 12  ## after the pad there is open air for this many samples before the elevated road begins
const SKY_EXIT_SAMPLES := 2  ## the last samples of a skyway are back at ground level: karts fall off the end onto them
const SKY_JUMP := 27.0  ## upward speed the spring pad gives (m/s)
const SKY_LAUNCH_SPEED := 48.0  ## the spring pad also brings a slower kart up to this forward speed (m/s)
const CUT_MARGIN := 6.0
const SKY_MARGIN := 3.0  ## run-off between the edge of an elevated road and its guard rail (m)
const DROP_STEP := 1.5  ## a kart on the ground whose road drops away by more than this in one step is in the air (m)
const BOT_DODGE_AHEAD := 40.0  ## a bot swerves for a moving hazard this close in front of it (m)
const BOT_DODGE := 0.7  ## how hard it steers away (0-1 of full lock)
const SHELF_EXTRA := 10.0  ## a skyway's shelf is this much wider than its road on one side, to hold the track's props (m)
const OUTLINE := 0.012  ## thickness of the dark outline round models, in the model's own units (most models are about 1 unit across)
const BOT_PAD_AHEAD := 26  ## a bot heading for a skyway starts steering at its spring pad this many samples before it
const LAPS := 3  ## laps per race

# ---- Camera and kart look (main.gd, kart.gd) ----
const CAM_DISTANCE := 6.5  ## how far behind the kart the camera sits (m)
const CAM_HEIGHT := 4.2  ## how high above the road the camera sits (m)
const CAM_LOOK_AHEAD := 6.0  ## the camera aims at a point this far in front of the kart (m)
const CAM_FOLLOW := 8.0  ## how quickly the camera catches up with the kart (higher = stiffer)
const SKID_COUNT := 400  ## most tyre marks on the road at once; the oldest are reused
const SKID_EVERY := 1.3  ## a drifting kart lays a new length of tyre mark once it has driven this far (m)
const SPEED_LINES_FROM := 0.8  ## share of top speed at which the speed lines start to fade in (0-1)
const CAM_AIR_FOLLOW := 0.7  ## share of a kart's height above the road that the camera rises with it (0-1), so a jump is seen from above its ramp
const CAM_HIDE_WITHIN := 4.0  ## other karts closer to the camera than this are not drawn (m)
const CAM_FOV := 58.0  ## field of view when standing still (degrees)
const CAM_SPEED_FOV := 66.0  ## field of view at top speed (degrees)
const CAM_BOOST_FOV := 76.0  ## field of view while boosting (degrees)
const CAT_HEIGHT := 2.35  ## how tall a cat model stands in its kart (m)
const KART_LENGTH := 3.5  ## how long a kart model is drawn (m)
const KART_CLEARANCE := 0.3  ## how far the kart body rides above the ground (m)
const CAT_SEAT := 1.27  ## height of the cat's underside above the ground (m)
const WHEEL_RADIUS := 0.62  ## radius of the kart wheels (m)
const WHEEL_STEER := 0.5  ## how far the front wheels turn at full steering lock (rad)
const BODY_ROLL := 0.105  ## how far the kart body leans at full steering lock (rad)
const DRIFT_YAW := 0.3  ## extra angle the kart body swings into a drift (rad)
const STEER_REACH := 70.0  ## how far the thumb slides from where it landed for full steering lock (px)
const MAX_FRAME_TIME := 0.05  ## longest time step simulated in one frame (s)
const MODEL_FACING := -PI / 2.0  ## turn applied to every model: the generator makes them facing +X, the game wants +Z (rad)
## Turn for single models that came out facing some other way, by model id (rad); replaces MODEL_FACING.
const MODEL_YAW := { "prop-treatbag": 0.0 }
const CATS := ["nardy", "oreo", "patches", "smokey", "miso", "biscuit", "mochi", "void"]
const KARTS := ["box", "can", "sink", "scratcher", "basket", "litter"]
## Each kart's name and stats. speed, accel and handling are 1-5 and total 9 for every kart.
## Relative mass controls contact. Grip and slide scale tyre response on the road and in drifts.
const KART_INFO := {
	"box": { "name": "Cardboard Box", "speed": 3, "accel": 3, "handling": 3,
		"style": "Balanced", "mass": 1.00, "grip": 1.00, "slide": 1.00, "air": 1.00, "charge": 1.00 },
	"can": { "name": "Sardine Can", "speed": 4, "accel": 2, "handling": 3,
		"style": "Long slides", "mass": 0.91, "grip": 0.97, "slide": .69, "air": 1.02, "charge": 1.04,
		"counter_response":.72, "exit_bonus":.12, "spring":.80, "roll":1.26, "voice":.86,
		"jet_width":1.28, "jet_length":1.14, "lock":1.12, "speed_scale":.80, "engine":"can" },
	"sink": { "name": "Bathroom Sink", "speed": 5, "accel": 1, "handling": 3,
		"style": "Heavyweight", "mass": 1.43, "grip": 1.12, "slide": 0.95, "air": 0.91, "charge": 1.00,
		"speed_scale": .32, "response": .72, "coast": .56, "spring": .70, "roll": .76,
		"voice": .72, "jet_width": 1.38, "jet_length": .82, "lock": .8 },
	"scratcher": { "name": "Scratcher Ramp", "speed": 2, "accel": 4, "handling": 3,
		"style": "Air control", "mass": 0.87, "grip": 1.06, "slide": 1.04, "air": 1.52, "charge": 1.00,
		"trick_rate":1.24, "landing_window":.27, "trick_bonus":.24, "spring":.68, "roll":1.10,
		"voice":1.34, "jet_width":.82, "jet_length":1.50, "lock":1.10, "speed_scale":.32, "engine":"scratcher" },
	"basket": { "name": "Laundry Basket", "speed": 2, "accel": 3, "handling": 4,
		"style": "Quick turns", "mass": 0.82, "grip": 1.18*1.12, "slide": 1.19*1.09, "air": 1.05, "charge": 0.98,
		"speed_scale": .32, "response": 1.58, "spring": 1.38, "roll": 1.32,
		"voice": 1.27, "jet_width": .74, "jet_length": 1.32, "lock": 1.22 },
	"litter": { "name": "Litter Box", "speed": 3, "accel": 4, "handling": 2,
		"style": "Fast charge", "mass": 1.13, "grip": 0.99, "slide": 0.94, "air": 0.96, "charge": 1.43,
		"boost_pickup":1.29, "link_extra":.19, "spring":1.36, "roll":.81, "voice":1.09,
		"jet_width":1.46, "jet_length":.81, "lock":.94, "engine":"litter" },
}
const SPEED_PER_STAT := 0.04  ## top speed gained or lost per Speed point above or below 3, as a share of MAX_SPEED
const ACCEL_PER_STAT := 0.15  ## acceleration gained or lost per Accel point above or below 3, as a share of ACCEL
const HANDLING_PER_STAT := 0.1  ## turn rate gained or lost per Handling point above or below 3, as a share of TURN_RATE
const ROULETTE_TIME := 0.8  ## how long a collected item's name spins through the items before it settles (s)
const GAME_SERVER := ""  ## address the published web game uses for online friend rooms, e.g. "wss://name.example.com"; empty hides them (Wi-Fi rooms do not need it)
const INTRO_SERVER := "wss://0.peerjs.com/peerjs?key=peerjs&version=1.5.5"  ## the free public PeerJS service that introduces phones in Wi-Fi rooms to each other: see wifi.gd
const STUN_SERVER := "stun:stun.l.google.com:19302"  ## tells a phone its outside address: a second way to connect when a Wi-Fi network hides phones from each other
const RESULTS_DELAY := 2.5  ## after the player finishes, the standings wait this long while the camera circles the kart (s)
const SHAKE := 0.5  ## how far the camera jolts when the player is hit or lands a jump (m)
const GANTRY_HEIGHT := 15.0  ## height of the banner over the start / finish line (m)
const MUSIC_FAST := 1.122462  ## up two semitones on the final lap


## Apply kart tuning to the speed rating before bot skill or catch-up.
static func speed_factor(stats: Dictionary) -> float:
	return 1.0 + (stats.speed - 3) * SPEED_PER_STAT * stats.get("speed_scale",1.0)
