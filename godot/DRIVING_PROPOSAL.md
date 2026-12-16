# Nardy Racing · Driving proposal

**All twelve courses now use Precision, Slingshot, landing drifts, chained boosts and
momentum retention with Rush feedback.** The previous Kitchen comparisons
remain in the test suite. Kitchen Race is the benchmark for opponent behavior.

In the automated fork test, a blue drift at full steering put the Cardboard Box
1.33 m farther inside the bend than Classic after 0.4 seconds at 60 fps. At 20 fps
the difference was 1.36 m. The same steering inputs were used in both modes.
Use the sector times to judge whether the tighter line helps you go faster on each route.

## 1. Give the driver control over the drift exit

Each of the three spark colours gives the driver a choice on release.

| What you do | What the kart does | What you feel |
|---|---|---|
| Ease the steering towards centre and release Drift | Keep the current recovery and the full blue, amber or violet boost | A long, smooth exit onto a straight |
| Hold into the turn through release | Bring the rear tyres back in line faster for 0.20 seconds. Trade up to 25% of the boost duration for that grip | The kart bites into the bend, leaving room to slip inside a rival |

Blend between the two with steering pressure. Start the effect at half lock and reach full strength at 85%. Use the last 0.10 seconds of steering to smooth thumb jitter. Only a charged, grounded slide qualifies. Countersteering, ordinary turns and uncharged releases keep their current behavior. No automatic aim at a shortcut.

Keep the spark colours for charge. Draw the rear sparks inward as the tyres catch, give the suspension a small settling motion and play a short tyre chirp. Avoid camera snaps. The kart should tell you what happened even with sound off.

**Kitchen test.** Run the Cardboard Box through the first fork. Approach at the same speed and release at the same point with blue charge. Aim for 1–2 metres of separation between the two lines after 0.4 seconds, with no sudden change in heading. Repeat with the Basket and Sink. If the tight exit wins on the straight as well, increase its cost before adding more mechanics.

## 2. Turn drafting into a passing decision

In **Slingshot**, stay in the same rival’s wake for 0.86 seconds. The two mint
trails signal a 0.65-second window. Change lanes to fire the full 0.89-second boost.
Stay behind for a 0.22-second push. In **Instant**, the full boost fires on charge.

A small correction cannot trigger Slingshot. The kart must move sideways and have
a clear path past the rival. Contact, a route change, a jump or leaving the road
cancels the charge. Bots use the same checks. A clean pass requires clearing the
original rival by a kart length before the 2.25-second cooldown expires.

### Kitchen opening straight

Each pair of runs used the Cardboard Box, the same starting grid and the same
steering. Five reaction delays were tested to the left and right at each frame
rate. These scripted starts measure how forgiving this particular pass is.

| Frame rate | Mode | Charges | Clean passes | Rear contacts |
|---|---|---:|---:|---:|
| 20 fps | Instant | 10 | 4 | 2 |
| 20 fps | Slingshot | 10 | 10 | 0 |
| 60 fps | Instant | 10 | 4 | 6 |
| 60 fps | Slingshot | 10 | 10 | 0 |

## 3. Let the landing set up the next corner

In **Landing drifts**, tap Trick, release it and finish the rotation. When the
tyre marks appear, turn and hold Drift again within the final 0.20 seconds of
descent. The slide starts with zero charge at touchdown. The existing hoop,
trick and landing rewards still apply. **Basic** turns off the landing drift for comparison.

Releasing Drift, reversing steering, a stun or missing the pavement cancels
the slide. Holding Trick throughout the jump cannot queue a drift. Try a
straight landing and a right drift at Toast Express. Turning left points the
kart away from the exit and may require braking to recover.

## 4. Chain boosts and carry speed through the exit

In Kitchen, use the first jump to start the chain. Trigger a trick, release
the button, then steer right and hold Drift on mint. Release on blue sparks.
Charge another drift through the bend and release to fill the third segment.
A double and a triple each have a distinct sound and a visible cue.

A good launch, a full Slingshot, a landing, a charged drift exit or a Treat Strip can each
start or extend a chain. A perfect trick landing counts once. Crossing a strip
over multiple frames also counts once. A second boost adds 0.18 seconds to
the longer of the new boost and the time remaining. A third adds up to 0.30
seconds. Bonus time can never raise the remaining duration above 2.15 seconds.
Further boosts keep their normal value. Top speed and acceleration stay the same.

After the boost expires, a smooth line gives up to 1.05 seconds to link the next
one. While coasting above normal road speed, keeping the tyres aligned reduces
drag by up to 58%. Hard steering or sideways slip spends that window faster.
Hits, leaving the road, a spin or at least 0.15 seconds on the brake break the
chain. The backflip input still works in the air.

### Kitchen coasting check

The Cardboard Box entered the finish straight at boost speed. The table shows
speed in km/h 0.60 seconds after the boost ended. These measurements describe
one exit in a scripted run.

| Frame rate | Baseline straight | Chains straight | Chains full steering |
|---|---:|---:|---:|
| 20 fps | 244.2 | 264.3 | 246.1 |
| 60 fps | 244.2 | 264.3 | 246.6 |

The soft draft push gives no link. Catnip and Zoomies interrupt the chain, including
on the phone that owns a multiplayer kart. A Box Fort absorbs one item hit without
dropping the chain. Bumper contact still interrupts a chain.

## 5. Rush on all courses

Rush gives you a closer, lower view on fast straights. The camera rises
for bends and jumps. Each boost link briefly widens the view, then the lens
follows actual speed through the coast. Peripheral streaks follow distance
travelled. Pairs of pale inlays pass every two tiles and the tyre rhythm
matches the tile seams. The chassis responds to steering load and touchdown.
The wheels stay on the road. Exhaust changes from mint through gold to violet
with each link. The engine gains a rising harmonic under boost. Tyres sound
different on the tiles, toast, cupboard wood, draining board and shoulder.
Sound and extra particle systems are local to the driver.

- Clear a kart on the same route by at most 1.65 m beyond the collision
  radius. Start behind and move a full kart length ahead. Contact cancels
  the attempt, even if the two positions fall between simulation ticks.
- Enter the burner's moving safe lane, pass within 0.85 m of an active edge
  and clear the exit without touching the heat. Skipping it in the air,
  crossing cold tiles or taking a hit under a shield earns nothing.
- At speed, a near miss opens a chain or adds 0.35 seconds to the link
  window. It cannot directly accelerate the kart. The same rule applies in ordinary races.

## How to decide what ships

1. Test one change at a time behind a Kitchen playtest option. Keep the current version available for comparison and keep experimental times out of personal records.
2. Alternate three laps per version on a phone, then switch starting order. Compare the first fork, toaster exit and finish straight. Record missed turns, wall hits, clean passes, and which version makes you want another lap. A faster lap alone is inconclusive.
3. Repeat at 20 and 60 fps, with touch and keyboard. Preserve every existing launch and trick input. Reject changes that add a button, require a third finger or make one line consistently fastest.
4. After the Kitchen test, run all six karts and every course, including bot races and multiplayer input checks, before changing the default handling.

## 6. Approved handling on all tracks

The Box is unchanged. The Sink steers at 72% of the usual response rate.
It sheds up to 44% less speed during a clean boost coast. The Basket responds
at 158% with 12% more road grip and 9% more drift grip than its stock version.
Both use 32% of their original top-speed difference from the Box. The tuning
is shared by local drivers, network players and bots across all courses.

| Three-lap Kitchen bot time | Box | Sink | Basket |
|---|---:|---:|---:|
| 20 fps | 143.10 s | 142.70 s | 144.60 s |
| 60 fps | 142.70 s | 142.72 s | 146.63 s |

## 7. Production specialists

All three profiles graduated from Kart Lab. Compare the same launch timing and
route in Time Trial. Each course and kart combination has its own saved best.

- **Sardine Can** takes longer to regain grip during a drift. Countersteering
  responds at 72% of the normal rate during the slide. Blue, amber and
  violet releases grant 0.66, 1.22 and 1.92 seconds before the precision
  grip adjustment. The usual chain cap still applies.
- **Scratcher Ramp** has more air control and can finish a rotation in
  about 0.60 seconds. Initiate a landing drift in the last 0.27 seconds
  of flight. A completed trick adds 0.79 seconds to the landing boost.
- **Litter Box** builds drift charge about 21% faster than its original
  version. The link window grows from 1.05 to 1.24 seconds. A skill boost
  accelerates 29% harder without raising the boost speed limit. Catnip
  and Zoomies retain their standard acceleration and timing.

| Three-lap Kitchen bot time | Sardine Can | Scratcher Ramp | Litter Box |
|---|---:|---:|---:|
| 20 fps | 146.00 s | 142.45 s | 142.25 s |
| 60 fps | 142.83 s | 142.10 s | 142.52 s |

These runs check for large balance gaps. Test the Can on long slides at
lower frame rates, where the bot took longer to finish. Compare whether
the Scratcher's extra time makes late tricks easier to land and whether
the Litter Box can chain too easily on short turns.

## 8. Kitchen racecraft

The solo game and room server plan for locally controlled bots against the
same pre-movement grid. A bot looks roughly 38 and 80 metres ahead to judge
the next bend. It projects nearby traffic half a second ahead, checks the
space to either side and commits to a line while it remains clear. A spin
or slow exit can trigger an early pass. When boxed in, a bot can brake.

The driver still has to steer out of the wake to earn a full Slingshot.
Driver skill, catch-up and item rules stay at their previous values.
The first phone test should check whether Smokey leaves room, whether
Oreo commits soon enough and whether Void gets a clean run past the player.

Run `tests/kitchen_grid.gd` with and without `-- --baseline` for the same
eight-driver grids and seeds. Append `--shuffle` after the separator for
three more seeds with different grid orders. The control keeps all approved
kart tuning. Clean passes measure a full kart length ahead reversing to
a full kart length behind within 30 m, on the same road, without a touch.
Draft passes count only when the driver clears the tracked rival by a kart
length after a draft release, including the soft assist. Contact estimates
group touches of the same pair within 0.5 seconds. Offroad ticks count
each kart at 30 Hz. Use these diagnostics alongside phone playtests.
