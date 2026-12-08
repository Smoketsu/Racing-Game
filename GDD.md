# Nardy Racing — Game Design Doc (v0.1 proposal)

## 1. Pitch

A 3D multiplayer kart racer in the phone browser. Every driver is a cat, every
kart is a household object a cat would sit in anyway. Open a link, share a room
code, race your friends in under 30 seconds. No install, no account.

- **Platform:** mobile web first (landscape), also playable on desktop.
- **Players:** 1–8 per room; empty seats are filled with bot cats.
- **Session length:** one race is 2–3 minutes (3 laps).
- **Tone:** cute, chaotic, slightly smug. House-scale world: you are tiny, the
  kitchen is huge.

## 2. Core loop

1. Open link → pick cat + kart → create or join a room (4-letter code).
2. Lobby: everyone taps Ready. Host picks the track.
3. 3-2-1 countdown → race 3 laps → podium screen.
4. "Rematch" keeps the same room, so the loop is one tap.

## 3. Driving

Arcade handling, not simulation. Karts stick to the track, there is no
flipping or damage, and falling off respawns you on the track.

| Mechanic | How it works |
|---|---|
| Accelerate | Automatic. The kart always drives forward. |
| Steer | Left thumb on the steering pad (left half of the screen): its left part steers left, its right part steers right, and the thumb can slide between them. |
| Brake / reverse | Hold the Brake button. |
| Drift | Hold the Drift button while steering: the kart slides sideways through a long sweeping arc. Steer into it to tighten the arc, against it to widen. |
| Purr Boost | Release a drift held long enough for a short speed boost. Two charge levels. |
| Treat Strips | Narrow boost pads painted on the track, a quarter of the road wide and placed left, right or centre, so racers have to pick a line to hit one. |
| Jumps | A ramp launches the kart over a strip of sink water. Launch height scales with speed, so a kart that was just hit falls short and splashes down, which slows it like off-road. No steering grip in the air. |
| Off-road | Carpet, grass, spilled litter: caps speed until back on track. |
| Catch-up | Racers further back get slightly higher top speed and better items. |

### Controls layout (phone, landscape)

```
+--------------------------------------------------+
| pos 3/8   lap 2/3                      [minimap] |
|                                                  |
|                    (game view)            [ITEM] |
|   steering pad                                   |
|   [ < ]  [ > ]                   [BRAKE] [DRIFT] |
+--------------------------------------------------+
```

Steering is on the left thumb only so the right thumb is always free for
Drift, whichever way you are turning.

Desktop: A/D or arrows steer, S or Down brakes, Space drifts, Shift/E uses the item.

## 4. Cats and karts

Cats are cosmetic only. Karts carry the stats, so the kart is the real choice.
Each stat is 1–5 and every kart totals 9 points to stay balanced.

| Kart | Speed | Accel | Handling | Feel |
|---|---|---|---|---|
| Sardine Can | 4 | 2 | 3 | Fast and slippery; lid flaps open as a spoiler. |
| Bathroom Sink | 5 | 1 | 3 | Heavy; hard to bump, tap drips at speed. |
| Scratcher Ramp | 2 | 4 | 3 | Light cardboard scratcher, quick off the line. |
| Cardboard Box | 3 | 3 | 3 | The all-rounder. If it fits, it sits. |
| Laundry Basket | 2 | 3 | 4 | Tight turns, socks fly out when hit. |
| Litter Box | 3 | 4 | 2 | Kicks up a litter trail when drifting. |

**Nardy** is the mascot and the default driver: an orange tabby with a white
bib and chin, white whiskers, amber eyes, and a permanently unimpressed stare.
He is modelled on the real Nardy, appears on the title screen and podium, and
his signature kart is the Cardboard Box. The cat model is built as Nardy first;
the other cats are colour/pattern swaps of it.

Other starter cats: Tuxedo, Calico, Grey, Siamese, Void (all black, only eyes
visible).

## 5. Items

Drive through a **Treat Bag** to get one random item. Hold one at a time.
Hits never fully stop a kart — they cost about a second, so nobody rage-quits.

| Item | Effect | Given to |
|---|---|---|
| Catnip | Instant 1.5 s speed boost. | Anyone |
| Yarn Ball | Rolls straight ahead, bounces off walls, spins out the first kart hit. | Anyone |
| Hairball | Dropped behind you; a kart that drives over it slides out. | Front half |
| Cucumber | Dropped trap; a cat that gets near it jumps in fright (short hop + slow). | Front half |
| Box Fort | Shield that blocks the next hit, lasts 8 s. | Anyone |
| Laser Pointer | The kart directly ahead chases the dot: steering pulled off-line for 2 s. | Back half |
| Spray Bottle | Squirts every kart ahead of you in range: brief slow. | Back half |
| Zoomies | 4 s of top speed, off-road immunity, knocks karts aside. | Last places |

## 6. Tracks

House-scale environments built from one reusable kit of props.

| Track | Setting | Signature feature |
|---|---|---|
| Kitchen Counter Circuit (MVP) | Countertops, stovetop, sink bridge | Jump over the sink; burners toggle on/off as hazards. |
| Living Room Loop | Sofa hills, rug off-road, bookshelf tunnel | Robot vacuum patrols the floor as a moving obstacle. |
| Bathtub Bend | Tub rim, soap slick, towel ramp | Slippery soap section with low grip. |
| Backyard Dash | Garden path, hose, flowerbeds | Sprinkler sweeps across the track. |
| Cat Cafe | Tables, coffee cups, cupcakes | |
| The Vet | Carriers, pill bottles, cold clinic colours | |
| Bedroom | Pillows, slippers | |
| Laundry Room | Socks, detergent | |
| Attic | Old trunks, lamps | |
| Pet Store | Fish bowls, kibble bags | |
| Alley Cat Alley | Trash cans, fish bones, night sky | |
| Grooming Salon | Hairbrushes, shampoo | |

**Built so far:** all 12 are playable, each with its own layout, road surface,
colours, giant trackside props and its own hazard: stove burners (Kitchen),
robot vacuums (Living Room), coffee spills (Cat Cafe), syringes (The Vet), soap
slicks (Bathtub), bouncy pillows (Bedroom), sprinklers (Backyard), dryer wind
(Laundry Room), cobwebs (Attic), hamster balls (Pet Store), rats (Alley) and
hair dryers (Grooming Salon). The README has what each one does. Every track
also has two jumps, three Treat Strips and three rows of Treat Bags. Tracks have
hills, and tight turns are banked. Each track is dressed as its room, with walls, floor and furniture
placed by hand; the kitchen, bedroom and bathtub tracks run on a raised top
(counter, bed, tub rim) above the room's floor. The README lists each room. Every track also has
at least one narrow shortcut and one wider, slightly longer alternate route
with a Treat Strip; bots use them too.

A track is a closed centre-line spline plus a width. Road mesh, walls,
checkpoints, minimap and bot racing line are all generated from that one
spline, so a new track is mostly a list of points and some props.

## 7. Multiplayer

- **Rooms:** 4-letter code or share link (`/?room=MEOW`). No accounts; you type a name.
- **Model:** each phone simulates its own kart and sends its state 15 times a
  second. The server relays states, and owns everything shared: countdown,
  item boxes, item hits, lap counts, finishing order. Other karts are
  smoothed between updates on your screen.
- **Why this model:** it feels instant on bad mobile connections and is far
  less code than full server-side physics. The cost is that a cheater could
  fake their position. Fine for friend rooms; revisit if public matchmaking
  is ever added.
- **Drop-outs:** a disconnected player's kart is taken over by a bot. Rejoining
  mid-race is not built; they join the room's next race.

## 8. Look and sound

- Cartoony anime style: toon shading in three flat light bands, dark outlines
  on characters and karts, chunky shapes, saturated colours, soft blob shadows.
- Big expressive eyes and exaggerated reactions on the cats; speed lines and
  star bursts for boosts and hits.
- Camera sits low behind the kart to sell the "tiny cat, giant house" scale.
- Cats bob, lean into turns, ears flatten at boost speed, puff up when hit.
- Audio: engine is a looping purr that rises in pitch with speed; meows for
  item use, hiss when hit, one upbeat music loop per track.

## 9. Tech plan

| Piece | Choice | Reason |
|---|---|---|
| Rendering | Three.js | Standard for 3D on the web, runs on every phone. |
| Build | Vite, plain JavaScript | Fast reload, no extra tooling. |
| Kart physics | Hand-written arcade model | A physics engine is overkill for karts glued to a spline. |
| Server | Node.js + `ws` WebSockets (`server.js`) | One small process serves the page and runs the rooms. The race rules have no Node-specific code, so a later move to Cloudflare Workers + Durable Objects stays open. |
| 3D models | Generated as GLB (Tripo), cleaned up by hand | Fast path to six karts and a cat. Primitive-shape placeholders until then. |
| Hosting | Any Node host with WebSockets, or a Cloudflare Tunnel to a machine running the server | See README, "Multiplayer hosting". |

**Performance budget (mid-range phone, 60 fps target, 30 fps floor):**
under 100 draw calls, under 150k triangles on screen, one directional light,
no real-time shadows, total download under 5 MB for the first race.

## 10. Tuning variables

Starting values; all live in one config file so they can be tuned without
touching game code.

| Variable | Start value | Meaning |
|---|---|---|
| `MAX_SPEED` | 44 m/s | Top speed of a Speed-3 kart on road. Tuned against the track's size: if a track is scaled up, top speed scales by the same factor to keep this feel. |
| `SPEED_PER_STAT` | 1.5 m/s | Top speed added or removed per Speed point above/below 3. |
| `ACCEL` | 14 m/s² | Acceleration of an Accel-3 kart from a standstill. It fades toward top speed, down to a floor of `ACCEL_MIN_SHARE` (0.2), so launch is quick but top speed takes about 8 s. |
| `TURN_RATE` | 1.6 rad/s | Steering rate of a Handling-3 kart at full lock. |
| `TURN_AT_TOP_SPEED` | 0.5 | Share of `TURN_RATE` left at top speed. Normal steering weakens from 12 m/s upward; drifts are exempt, so drifting is how you corner at speed. |
| `GRIP` / `DRIFT_GRIP` | 7 / 2.2 per s | How fast the direction of travel catches up with where the kart points, normally and while drifting. Lower = more slide. |
| `DRIFT_TURN_MULT` | 0.7 | Turn rate at full lock into a drift, as a share of normal full lock. Below 1: drifts are sweeping arcs, not tight spins. |
| `DRIFT_CHARGE_TIMES` | 0.8 s, 1.8 s | Drift time needed for Purr Boost level 1 and 2. |
| `PURR_BOOST_TIME` | 0.7 s, 1.4 s | Boost duration for level 1 and 2. |
| `BOOST_SPEED_MULT` | 1.35 | Top-speed multiplier during any boost. |
| `OFFROAD_SPEED_MULT` | 0.55 | Top-speed multiplier while off the road. |
| `HIT_STUN_TIME` | 1.0 s | How long a kart is slowed/spun after an item hit. |
| `CATCHUP_MAX` | 0.08 | Extra top speed (8%) given to last place, scaled down toward first. |
| `ITEM_BOX_RESPAWN` | 5 s | Time before a collected Treat Bag reappears. |
| `LAPS` | 3 | Laps per race. |
| `MAX_PLAYERS` | 8 | Karts per room, humans plus bots. |
| `NET_SEND_RATE` | 15 Hz | How often each phone sends its kart state. |
| `NET_INTERP_DELAY` | 120 ms | How far in the past other karts are drawn, to smooth their motion. |

## 11. Build order

| # | Milestone | Done when |
|---|---|---|
| 1 | Drive | One box kart drives, drifts and boosts around the Kitchen track on a phone at 60 fps. |
| 2 | Race | Laps, checkpoints, position, countdown, finish screen, 7 bot cats. |
| 3 | Multiplayer (built after milestone 4) | Two phones in one room see each other and finish a race together. |
| 4 | Items | Treat Bags and all 8 items, synced across players. |
| 5 | Cats and karts | Real models for 6 karts and the cat, selection screen. |
| 6 | Juice | Sound, particles, animations, minimap, second track. |

Every milestone is playable on its own, so we can stop and adjust after each.

**Status:** all six milestones are built, with 12 tracks. Models are generated
with Tripo (`tools/models.mjs`). Still open from milestone 6: music and particles. See README, "What is left".

## 12. Not in v1

Accounts, public matchmaking, unlocks or currency, voice or text chat, battle
mode, track editor, replays, native app wrappers. Tracks 3 and 4 come after v1.

## 13. Decisions made

| Question | Decision |
|---|---|
| Accelerate | Automatic. |
| Matchmaking | Friend rooms only for now. |
| Art style | Cartoony anime (section 8). |
| Hosting | A Node host, or a Cloudflare Tunnel to one (see README). |
| Mascot | Nardy, the real cat (section 4). |
