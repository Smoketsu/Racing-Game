"""Print matched comparisons from results.csv. Python 3, standard library only."""
import csv
from pathlib import Path
import random
from statistics import mean


def read_results():
    arms = {}
    with Path(__file__).with_name("results.csv").open() as handle:
        for row in csv.DictReader(handle):
            group = "tour" if row["course"] != "kitchen" else row["pace"]
            arm = arms.setdefault((group, int(row["mode"])), {})
            key = row["course"], row["seed"]
            assert key not in arm and row["finished"] == "True"
            arm[key] = {k: float(row[k]) for k in (
                "close", "gap", "spread", "clean", "late", "contacts",
                "off", "success", "attacks", "stale", "place",
            )}
            arm[key]["close"] *= 100
            arm[key]["off"] /= 8
    return arms


def compare(arms, group, mode):
    control = arms[group, 0]
    variant = arms[group, mode]
    assert control.keys() == variant.keys()
    keys = sorted(control)
    print(f"\n{group}, mode {mode}, {len(keys)} pairs")
    for rows in (control, variant):
        wins = sum(r["place"] == 1 for r in rows.values())
        hits = sum(r["success"] for r in rows.values())
        attacks = sum(r["attacks"] for r in rows.values())
        print(f"{wins} proxy wins, {hits:.0f}/{attacks:.0f} offensive uses reached an unprotected rival")
    # Resample entire races in pairs. The small rollout sample is descriptive only.
    rng = random.Random(91)
    draws = [rng.choices(keys, k=len(keys)) for _ in range(10000)] if group != "tour" else []
    for metric in ("close", "gap", "spread", "clean", "late", "contacts", "off", "stale", "place"):
        delta = {k: variant[k][metric] - control[k][metric] for k in keys}
        before = mean(r[metric] for r in control.values())
        after = mean(r[metric] for r in variant.values())
        line = f"{metric:<10} {before:6.2f} -> {after:6.2f}  change {after-before:+6.2f}"
        if draws:
            boot = sorted(sum(delta[k] for k in sample) / len(keys) for sample in draws)
            line += f"  95% interval [{boot[249]:+.2f}, {boot[9749]:+.2f}]"
        print(line)


if __name__ == "__main__":
    results = read_results()
    for group, mode in sorted(results):
        if mode:
            compare(results, group, mode)
