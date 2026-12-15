# Nardy Racing · Driving proposal

**Now playable in Kitchen → Drift Lab.** Precision and Classic are separate practice settings.
The first experiment changes how you can exit a drift. Drafting and landing drifts
remain proposals. Regular races and Time Trial still use Phase 1.5 handling.

In the automated fork test, a blue drift at full steering put the Cardboard Box
1.33 m farther inside the bend than Classic after 0.4 seconds at 60 fps. At 20 fps
the difference was 1.36 m. The same steering inputs were used in both modes.
Use the sector times to judge whether the tighter line helps you go faster on each route.
The decision to roll it out depends on how it feels on a phone.

## 1. Give the driver control over the drift exit

The standard drift has three charge levels. Countersteering opens the turn, but the kart uses the same recovery when you let go. Try two ways of spending the same charge.

| What you do | What the kart does | What you feel |
|---|---|---|
| Ease the steering towards centre and release Drift | Keep the current recovery and the full blue, amber or violet boost | A long, smooth exit onto a straight |
| Hold into the turn through release | Bring the rear tyres back in line faster for 0.20 seconds. Trade up to 25% of the boost duration for that grip | The kart bites into the bend, leaving room to slip inside a rival |

Blend between the two with steering pressure. Start the effect at half lock and reach full strength at 85%. Use the last 0.10 seconds of steering to smooth thumb jitter. Only a charged, grounded slide qualifies. Countersteering, ordinary turns and uncharged releases keep their current behavior. No automatic aim at a shortcut.

Keep the spark colours for charge. Draw the rear sparks inward as the tyres catch, give the suspension a small settling motion and play a short tyre chirp. Avoid camera snaps. The kart should tell you what happened even with sound off.

**Kitchen test.** Run the Cardboard Box through the first fork. Approach at the same speed and release at the same point with blue charge. Aim for 1–2 metres of separation between the two lines after 0.4 seconds, with no sudden change in heading. Repeat with the Basket and Sink. If the tight exit wins on the straight as well, increase its cost before adding more mechanics.

## 2. Turn drafting into a passing decision

Today a 0.86-second draft fires a 0.89-second boost immediately, sometimes straight into the kart ahead. Keep the current charge and payout. Once charged, show two short wind trails and let the driver choose the side to pass.

- Steer out of the wake within 0.65 seconds to fire the boost as the lane opens. Stay behind and get a gentler automatic push when the window closes.
- Ignore small steering corrections. Require actual lateral separation from the same rival. Cancel on a hit, a route change or leaving the road. Keep the existing cooldown and prevent stacking with another boost.
- Let bots follow the same rules. Check the final Kitchen straight in an eight-kart race. Count completed passes and rear-end contacts per ten charged drafts against the current version.

## 3. Let the landing set up the next corner

Keep the doughnut, trick and landing rewards. Test a buffered landing drift. After a trick, press and hold Drift again while steering in the last 0.20 seconds before touchdown. Start the slide as the tyres touch down. Start charge on contact, with no free boost or extra air rotation.

Show a tyre mark on the existing action button only when a fresh press can queue the slide. A trick tap, a held launch input or a short jump must never start one accidentally. Cancel the queue on release, stun or an off-road landing. Try a straight landing and a drift landing off the Toast Express spring. Both must leave the shortcut exit reachable.

## How to decide what ships

1. Test one change at a time behind a Kitchen playtest option. Keep the current version available for comparison and keep experimental times out of personal records.
2. Alternate three laps per version on a phone, then switch starting order. Compare the first fork, toaster exit and finish straight. Record missed turns, wall hits, clean passes, and which version makes you want another lap. A faster lap alone is inconclusive.
3. Repeat at 20 and 60 fps, with touch and keyboard. Preserve every existing launch and trick input. Reject changes that add a button, require a third finger or make one line consistently fastest.
4. After the Kitchen test, run all six karts and every course, including bot races and multiplayer input checks, before changing the default handling.

**First decision after the test** — can you deliberately take either line at the same fork, and is it fun to switch between them? If the answer is yes, move on to passing. Otherwise tune the grip and feedback first.
