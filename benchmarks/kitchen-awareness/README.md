# Kitchen AI playtest • Phase 2.4

**Hold the rollout.** The complete experiment reduced passing and gave the
leader about as much breathing room as before. The test driver won all 12
full-pace Kitchen races with each setup. A follow-up rule prevented overlapping
speed items but made little difference to the chase.

The next useful test would change just the catch-up rule and measure whether
the runner-up stays in touch down the final straight. Keep the current driving
and item logic as controls. Human phone playtests still matter for perceived
fairness and whether players recognize individual rivals.

## Kitchen results

Each row averages the same twelve starting grids. The player proxy runs at
normal pace in the first table. The other seven drivers use the listed AI.

| Mode | Opponent behavior | Time near a rival | Winning margin | Clean passes | Final-lap passes | Contacts |
|---|---|---:|---:|---:|---:|---:|
| 0 | Current Kitchen | 11.4% | 7.03 s | 51.7 | 7.9 | 19.3 |
| 1 | Situational item timing | 16.5% | 7.25 s | 49.0 | 7.8 | 19.1 |
| 2 | Rival memory and final-lap tactics | 13.0% | 7.21 s | 50.5 | 6.8 | 20.5 |
| 3 | Both changes | 12.8% | 7.18 s | 42.8 | 5.4 | 17.1 |
| 5 | Delay overlapping speed items only | 11.5% | 6.58 s | 50.6 | 6.8 | 18.5 |

Mode 3 changed the average clean pass count by −8.9 per race. The 95% paired
bootstrap interval ran from −16.7 to −3.1. The corresponding interval for
time near a rival ran from −2.2 to +5.5 percentage points, so the small gain
in proximity is inconclusive. Mode 1 improved proximity on six of twelve grids.
It landed 137 of 262 offensive uses versus 130 of 252 in the control.
Mode 5 reduced flagged boost uses from 17 to zero. Its margin change had an
interval of −1.47 to +0.33 seconds.

The slower check puts the test driver in more traffic by multiplying its
skill by 0.91 in both arms. Each row uses the same twelve Kitchen seeds.

| Opponents | Time near a rival | Winning margin | Clean passes | Final-lap passes | Contacts | Proxy wins |
|---|---:|---:|---:|---:|---:|---:|
| Current Kitchen | 38.8% | 2.92 s | 55.8 | 10.3 | 24.8 | 2/12 |
| Both changes | 42.6% | 3.91 s | 54.3 | 8.5 | 25.9 | 1/12 |

That proximity difference is also uncertain. The paired interval runs from
−7.5 to +15.1 percentage points.

## Separate rollout check

These 33 pairs compare each course's current AI with the existing Phase 2.3
Kitchen AI. The new rivalry and item experiments are off. Estimated contacts
fell from 32.5 to 19.5 per race. Clean passes fell from 48.8 to 41.4, winning
margins widened from 4.11 to 5.31 seconds, and the proxy won 32 races versus
28. Living is a promising course to check individually. Three grids per
course only support a first look.

Values show current → Kitchen AI.

| Course | Margin (s) | Clean passes | Contacts | Off-road (s/kart) | Time near a rival (%) |
|---|---:|---:|---:|---:|---:|
| Alley | 3.1 → 7.3 | 54.7 → 53.7 | 27.7 → 20.7 | 8.8 → 6.5 | 15.1 → 15.0 |
| Attic | 4.0 → 4.4 | 53.7 → 31.0 | 27.0 → 22.3 | 6.9 → 5.6 | 13.4 → 30.5 |
| Backyard | 1.8 → 2.0 | 63.3 → 56.3 | 35.0 → 13.7 | 2.9 → 2.7 | 27.3 → 18.6 |
| Bath | 4.5 → 5.3 | 56.7 → 49.7 | 36.3 → 16.3 | 6.6 → 6.9 | 13.8 → 5.9 |
| Bedroom | 3.8 → 3.7 | 57.3 → 39.3 | 37.7 → 26.0 | 7.3 → 7.0 | 28.3 → 16.9 |
| Cafe | 3.6 → 6.3 | 49.0 → 45.7 | 37.3 → 16.0 | 4.5 → 5.2 | 24.2 → 22.0 |
| Laundry | 1.7 → 3.2 | 38.7 → 33.7 | 30.3 → 25.7 | 3.3 → 3.3 | 30.9 → 31.4 |
| Living | 4.8 → 5.4 | 38.3 → 53.7 | 31.3 → 20.7 | 9.2 → 8.8 | 12.7 → 21.9 |
| Petstore | 4.1 → 4.6 | 40.7 → 27.3 | 31.0 → 22.3 | 1.6 → 1.3 | 19.0 → 17.6 |
| Salon | 7.2 → 6.3 | 39.0 → 27.7 | 35.7 → 21.0 | 2.0 → 2.0 | 15.9 → 10.8 |
| Vet | 6.5 → 9.9 | 45.7 → 37.0 | 27.7 → 10.0 | 3.1 → 2.4 | 16.3 → 6.7 |

## Method and limits

Godot 4.4.1 simulated 150 three-lap, eight-kart races at 20 physics ticks per
second from commit `0d35997`. All karts finished. The existing catch-up
maximum stayed at 8%. Nardy uses the ordinary autopilot with automatic item
use in the player seat. Each Kitchen block rotates all six karts twice. The
rollout check uses the first three seeds and karts. Each pair starts with the
same lineup, skill levels and seed. As trajectories diverge the order of
pickups and random draws can change.

- **Time near a rival** counts the share of driving time after the opening
  ten seconds with a rival within 25 m on the same route, excluding contact.
- **Margin** measures first to second at the finish. Spread measures first
  to last. Clean passes and contacts cover the entire field.
- **Clean pass** requires a full kart-length lead to reverse within 30 m on
  a shared route. The estimate resets on a detected touch or route split.
  A final-lap pass requires both drivers to have begun lap three.
- **Contact** uses post-physics proximity on the same deck, grouping repeat
  touches within half a second. Off-road time in the CSV sums all eight karts.
- **Offensive success** counts a bot use that affected at least one unfinished
  opponent without a shield or Zoomies. Multiple spray hits count once per use.
  The stale column flags speed items used while stunned or with over 0.30 s
  of boost remaining. Some overlapping boosts can still be useful.
- The test harness feeds detected passes and touches into short-lived rival
  memory. Drivers look for an open flank or a tow before responding. The
  experiment lives in the test harness. Ordinary races cannot enable it.
- Intervals resample matched seed pairs 10,000 times. Treat the estimates
  as exploratory given the small samples and multiple comparisons.

## Reproduce

Run `python3 benchmarks/kitchen-awareness/compare.py` from the repository root
to analyze the [saved observations](results.csv). Run the following commands
from the same directory to replay the simulations. The final two integers
after each mode are the first seed index and exclusive end index.

```sh
godot --headless --path godot --import
cd godot
for mode in 0 1 2 3 5; do
  godot --headless -s tests/awareness_grid.gd -- "$mode" 0 12 kitchen
done
for mode in 0 3; do
  godot --headless -s tests/awareness_grid.gd -- "$mode" 0 12 kitchen --pack
done
for track in alley attic backyard bath bedroom cafe laundry living petstore salon vet; do
  for mode in 0 4; do
    godot --headless -s tests/awareness_grid.gd -- "$mode" 0 3 "$track"
  done
done
```
