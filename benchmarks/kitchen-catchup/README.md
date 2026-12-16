# Kitchen rubber banding test

**Try 12% first on a phone.** The distance-based rule brought the runner-up
within two seconds in 18 of 24 full-speed races, up from one. The mid-pack
driver spent over half of lap three near another kart. Moving from 12% to
16% delivered more overtakes and more contact. With the mid-pack driver,
all eight karts finished within 5.79 seconds on average at 16%.

This test branch is based on [the live game at 0d35997](https://github.com/Smoketsu/Racing-Game/commit/0d359979a95d0690d7baa0a5a0954ea11e02fc2e).
The extra modes run exclusively in the offline test. No changes to the live build.

![Distribution of first-to-second gaps across the 144 primary races](margins.svg)

## Results at 20 Hz

Each row averages 24 races. First-to-second gaps measure finish drama.
Time near a rival measures how much racing happens along the way.

### Full-speed driver

| Setting | Winning margin | Within 2 s | Time near a rival | Last lap near a rival | Clean passes | Contacts | Proxy wins |
|---|---:|---:|---:|---:|---:|---:|---:|
| Current 8% | 6.00 s | 1/24 | 12.4% | 1.1% | 47.8 | 18.8 | 24/24 |
| Moderate 12% | 1.64 s | 18/24 | 15.9% | 3.6% | 45.5 | 18.1 | 23/24 |
| Competitive 16% | 1.19 s | 21/24 | 18.5% | 11.3% | 54.9 | 21.3 | 24/24 |

The winning margin dropped by 4.36 seconds with 12%. A paired 95% bootstrap
interval puts the reduction between 3.44 and 5.27 seconds. One caveat for
fast players is that the smaller margin often still meant a solo final lap.
The 16% setting gave the driver more company and raised final-lap passes
across the field from 4.8 at 12% to 8.9.

The leader started lap three at least two seconds ahead in 21 current races,
eight at 12% and four at 16%. All of those leaders won. Stronger catch-up
made a big lead harder to build. There were too few big leads at 16% to
conclude that this rule will always preserve one.

### Mid-pack driver

| Setting | Winning margin | Within 2 s | Time near a rival | Last lap near a rival | Clean passes | Contacts | Proxy wins |
|---|---:|---:|---:|---:|---:|---:|---:|
| Current 8% | 3.44 s | 11/24 | 37.3% | 20.7% | 51.5 | 22.8 | 3/24 |
| Moderate 12% | 0.87 s | 24/24 | 59.0% | 53.1% | 58.2 | 26.3 | 3/24 |
| Competitive 16% | 0.65 s | 24/24 | 68.8% | 69.9% | 74.6 | 32.0 | 4/24 |

The 12% setting added 21.6 percentage points of time near another kart
versus the current rule (paired interval +13.9 to +29.7). At 16%, the
mid-pack driver was near another kart for roughly 70% of the final lap.
Going from 12% to 16% added 16.4 clean passes and 5.7 estimated contacts per
race across the field. It cut the winning margin by another 0.22 seconds.
The lap-three leader lost six times at 8% and nine times at each higher cap.

Off-road time rose by roughly half a second per kart in both experiments
compared with the current rule. The game ranks simultaneous finishers.
The 20 Hz tests had two such finishes with the fast driver at 16% and one
in the mid-pack control. A zero gap means the same 50 ms tick. The one
full-speed loss at 12% was by a single tick.

## Timing check at 60 Hz

Six matched grids per row produced the same broad pattern. Both distance
settings tightened finishes relative to the live rule. In traffic, 16% still
generated the most overtakes and contact, though its winning margin was
slightly larger than at 12%.

| Driver | Setting | Winning margin | Last lap near a rival | Clean passes | Contacts |
|---|---|---:|---:|---:|---:|
| Full speed | 8% | 6.17 s | 0.0% | 43.5 | 16.3 |
| Full speed | 12% | 1.94 s | 0.0% | 47.2 | 21.2 |
| Full speed | 16% | 1.30 s | 9.7% | 49.7 | 22.3 |
| Mid-pack | 8% | 2.96 s | 31.4% | 52.7 | 25.0 |
| Mid-pack | 12% | 0.63 s | 43.0% | 69.3 | 26.7 |
| Mid-pack | 16% | 0.70 s | 53.8% | 82.0 | 32.7 |

## What changed

| Mode | Who gets help | At 80 m behind | At 150 m behind |
|---|---|---:|---:|
| Current 8% | Last gets 8%, decreasing linearly to zero for first | By place | By place |
| Moderate 12% | Every trailing driver by distance | 6% | 12% |
| Competitive 16% | Every trailing driver by distance | 8% | 16% |

Both experiments use the same smooth curve. The first 10 m give no help.
The bonus then increases to the cap at 150 m, about 2.6 seconds at the
unboosted Box's top speed. It adds to the same top-speed multiplier as the
current rule. It never slows the leader or changes acceleration, steering,
item rolls, boost durations or the driver's position.

Each tick uses a shared snapshot of the leader's progress along the course.
The reference stops at the finish line when the winner finishes. Distances
use lap progress and the track's 3.8 m sample spacing, so shortcuts and lap
wraps use the same scoring system as race position. Comparing 8% with either
alternative changes both the formula and cap. Comparing 12% and 16% isolates
the effect of the higher cap.

## How to read the tests

- The primary comparison comprises 144 three-lap races. Each of 24 grids ran
  at both driver paces with all three settings at 20 physics ticks per second.
  The first six grids also ran at 60 ticks per second for 36 more races.
  These six are a timing check, not independent evidence from new grids.
- Nardy starts last with the usual test autopilot and automatic item delay.
  The full-speed driver uses the selected kart's normal rating. The mid-pack
  driver uses 91% of that rating. The test rotates through all six karts.
  The seven opponents use the current Kitchen AI. Matched runs start with
  identical seeds, karts, ratings and lineup. Item pickup order can diverge
  once the racers take different lines.
- Margins are elapsed time between first and second. Spread is first to last.
  A lead change compares the first driver over the lap-three line to the winner.
  Lead retention is conditional on having built the specified gap by that point.
- Proximity counts the share of driving time after the first 10 seconds with a
  rival within 25 m on the same route, excluding contact with that rival.
  Last-lap proximity restricts that calculation to the proxy's third lap.
- A clean pass requires a full kart-length advantage to reverse within 30 m on
  the same road without a detected touch. The counts cover all eight drivers.
  Contacts are estimated from separation after physics, grouping the same
  pair's touches within 0.5 seconds. Off-road time in the CSV sums all drivers.
- Intervals in the analysis script resample the 24 matched grids in pairs
  5,000 times. The smaller timing check is descriptive. These tests measure
  the simulated field. A player on a phone still has to judge fairness.

## Reproduce

[Raw race results](results.csv) · [Paired analysis](compare.py) · [Simulation](../../godot/tests/catchup_grid.gd) · [Rule checks](../../godot/tests/catchup_test.gd)

Run `python3 benchmarks/kitchen-catchup/compare.py` from the repository root
for the saved results. To regenerate with Godot 4.4.1, run the commands below
from that same directory. The two seed indices give an inclusive start and
exclusive end. Each log is independent.

```sh
godot --headless --path godot --import
godot --headless --path godot -s res://tests/catchup_test.gd
logs=$(mktemp -d)
for hz in 20 60; do
  count=24
  if [ "$hz" = 60 ]; then count=6; fi
  for pace in full pack; do
    for cap in 8 12 16; do
      godot --headless --path godot -s res://tests/catchup_grid.gd -- \
        "$cap" "$pace" 0 "$count" "$hz" >"$logs/$hz-$pace-$cap.log" 2>&1
    done
  done
done
python3 benchmarks/kitchen-catchup/compare.py "$logs"
```
