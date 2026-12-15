# Nardy Racing · Driving proposal

**Precision, Slingshot and landing drifts are standard across all twelve courses.**
The original Kitchen tuning is unchanged. Solo time trials have no rival to draft.
The Kitchen Drive Lab keeps the earlier comparisons and adds a solo **Boost chains**
test with momentum management. Use **Try Baseline** to run the same line with
standard boost duration and coasting. Both modes keep Precision and landing drifts.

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

A good launch, a jump landing, a charged drift exit or a Treat Strip can each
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
one exit in a scripted run. The fork splits in Drive Lab compare whole sections.

| Frame rate | Baseline straight | Chains straight | Chains full steering |
|---|---:|---:|---:|
| 20 fps | 244.2 | 264.3 | 246.1 |
| 60 fps | 244.2 | 264.3 | 246.6 |

## How to decide what ships

1. Test one change at a time behind a Kitchen playtest option. Keep the current version available for comparison and keep experimental times out of personal records.
2. Alternate three laps per version on a phone, then switch starting order. Compare the first fork, toaster exit and finish straight. Record missed turns, wall hits, clean passes, and which version makes you want another lap. A faster lap alone is inconclusive.
3. Repeat at 20 and 60 fps, with touch and keyboard. Preserve every existing launch and trick input. Reject changes that add a button, require a third finger or make one line consistently fastest.
4. After the Kitchen test, run all six karts and every course, including bot races and multiplayer input checks, before changing the default handling.

**Next decision** — can you carry a triple boost around the first bend and still
choose either route? Compare a pair of early blue releases with one longer drift.
Watch whether the extra speed makes it harder to line up the toaster.
