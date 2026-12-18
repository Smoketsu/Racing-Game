# Kitchen AI Phase 1C — experimental comparison only

Base: `f71b501fc0e736c857a9333dffbfdad2d6086721`. This branch is not a release and must not be merged or published to Pages without Nate's approval. The existing Pages workflow is unchanged. The preview workflow exports a downloadable Web artifact only.

Open the godot/ project in Godot 4.4.1 and press F6 on main.tscn or F5. Select Kitchen, then choose the desired comparison in the new menu row. Use the same cat, kart and matched grid across runs. Current AI is the unmodified steering policy, with the same matched grid initialization as the experiment. There is no experiment on other tracks, Time Trial or multiplayer. The fixed seed controls initial assignments, not every later random draw in a live rendering session.

## Comparison modes

- Current AI: flags 0. Original planner, handling and 12% distance assistance.
- Toast: 1. Bounded fork continuation, branch-centred target and curvature-aware braking.
- Cupboard: 2. Earlier lateral setup, controlled speed and a grip-focused entrance and merge exit.
- Both routes: 3. Both navigation variants, without merge traffic anticipation.
- Toast + merge: 5. Toast navigation with ETA-based main-road yielding.
- Cupboard + merge: 6. Cupboard navigation with ETA-based main-road yielding.
- Both + merge: 7.
- Advanced only: 8. Existing legal tricks, landing drift requests and active-chain release decisions.
- Both + merge + driving: 15. Combined research variant.

All modes are research configurations, not recommendations for permanent rollout. No kart stats, geometry, physics, item rules or catch-up settings have changed. Draining Board is not modified.

## Reproduction

From the repository root, with Godot 4.4.1 or newer:

```sh
godot --headless --path godot --import
godot --headless --path godot -s res://tests/phase1c_test.gd
godot --headless --path godot -s res://tests/phase1c_menu.gd
godot --headless --path godot -s res://tests/kitchen_forks.gd -- "$PWD/fork_baseline.csv" 0
godot --headless --path godot -s res://tests/kitchen_forks.gd -- "$PWD/fork_candidate.csv" 3
godot --headless --path godot -s res://tests/phase1c_merges.gd -- "$PWD/merges.csv"
mkdir -p results/current results/combined
printf '0 30 0 1 1 0\n' > baseline_jobs
printf '0 30 0 1 1 15\n' > candidate_jobs
godot --headless --path godot -s res://tests/kitchen_solo.gd -- "$PWD/baseline_jobs" "$PWD/results/current"
godot --headless --path godot -s res://tests/kitchen_solo.gd -- "$PWD/candidate_jobs" "$PWD/results/combined"
```

Job fields: grid id, Hz, player input tier, personality planner on/off, items on/off, experimental bit mask. All races use Race.setup(), not setup_drivers(). Telemetry test scripts never modify the human driver's physics or speed.

The Web preview workflow builds only an artifact, no deployment. After a successful run, download and extract the artifact, then use a static server in the extracted directory (Godot Web cannot reliably run from a file:// URL). For an iPhone on the same local network, use `python3 -m http.server 8000` and open the computer's local IP address on port 8000 in Safari. A real iPhone landscape session is still required before approval.
