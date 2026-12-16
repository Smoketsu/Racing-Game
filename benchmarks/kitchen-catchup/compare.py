"""Summarize paired Godot runs. Pass a directory of console logs to rebuild the CSV."""
import csv
import json
from pathlib import Path
import random
from statistics import mean, median
import sys

SAVED = Path(__file__).with_name("results.csv")
FIELDS = ("fps pace seed kart cap finished place gap winner player_time player_margin "
          "start_gap lead_lost spread near close last_close clean late player_passes contacts off").split()


def parse(directory):
    for path in sorted(directory.iterdir()):
        if not path.is_file():
            continue
        for line in path.read_text().splitlines():
            if "ERROR:" in line or "FAIL" in line:
                raise ValueError(f"{path}: {line}")
            if line.startswith("RESULT "):
                record = json.loads(line[7:])
                yield {k: round(v, 8) if isinstance(v, float) else v for k, v in record.items()}


def validate(data):
    groups = {}
    for row in data:
        key = row["fps"], row["pace"], row["seed"]
        assert row["finished"] and row["gap"] >= 0 and row["start_gap"] >= 0
        assert row["place"] in range(1, 9) and row["cap"] in (8, 12, 16)
        arms = groups.setdefault(key, {})
        assert row["cap"] not in arms, key
        arms[row["cap"]] = row
    for key, arms in groups.items():
        assert set(arms) == {8, 12, 16}, key
        assert len({r["kart"] for r in arms.values()}) == 1
    for fps, count in ((20, 24), (60, 6)):
        for pace in ("full", "pack"):
            assert sum(k[:2] == (fps, pace) for k in groups) == count
    assert len(groups) == 60
    return groups


def report(groups, fps, pace):
    rows = [groups[k] for k in sorted(groups) if k[:2] == (fps, pace)]
    print(f"\n{pace} at {fps} Hz, {len(rows)} matched grids")
    for cap in (8, 12, 16):
        arm = [r[cap] for r in rows]
        built = [r for r in arm if r["start_gap"] >= 2]
        print(f'{cap}%: {sum(r["place"]==1 for r in arm)} wins, '
              f'{sum(r["gap"]<=2 for r in arm)} finishes within 2 s, '
              f'{sum(r["lead_lost"] for r in arm)} changed winners on lap 3, '
              f'{sum(r["lead_lost"] for r in built)}/{len(built)} leads of at least 2 s lost, '
              f'median margin {median(r["gap"] for r in arm):.2f} s')
    # Preserve each matched grid as a unit. The six-grid frame-rate check is descriptive.
    rng = random.Random(342)
    draws = [rng.choices(range(len(rows)), k=len(rows)) for _ in range(5000)] if fps == 20 else []
    print("Metric            8%     12%     16%    Paired changes and 95% intervals")
    for key in ("gap", "spread", "place", "player_margin", "close", "last_close", "clean",
                "late", "player_passes", "contacts", "off"):
        scale = {"close":100, "last_close":100, "off":1/8}.get(key, 1)
        values = {c:[r[c][key]*scale for r in rows] for c in (8,12,16)}
        line = f"{key:<13}" + "".join(f"{mean(v):8.2f}" for v in values.values())
        for low, high in ((8,12), (8,16), (12,16)):
            if not draws:
                break
            diff = [b-a for a,b in zip(values[low], values[high])]
            boot = sorted(sum(diff[i] for i in sample)/len(rows) for sample in draws)
            line += f"   {high}-{low}: {mean(diff):+.2f} [{boot[124]:+.2f}, {boot[4874]:+.2f}]"
        print(line)


if __name__ == "__main__":
    if len(sys.argv) == 2:
        data = list(parse(Path(sys.argv[1])))
        matched = validate(data)
        with SAVED.open("w", newline="") as out:
            writer = csv.DictWriter(out, fieldnames=FIELDS, lineterminator="\n")
            writer.writeheader()
            for k in sorted(matched):
                writer.writerows(matched[k][c] for c in (8,12,16))
    else:
        with SAVED.open() as handle:
            matched = validate([{k:v if k in ("pace","kart") else json.loads(v.lower())
                                 for k,v in row.items()} for row in csv.DictReader(handle)])
    for hz in (20,60):
        for speed in ("full","pack"):
            report(matched, hz, speed)
