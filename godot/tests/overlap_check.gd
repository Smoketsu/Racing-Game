extends SceneTree
## Checks every track scene for roads that pass through each other: wherever two roads overlap seen from above,
## they must either be at the same level (a junction) or have room for a kart and its camera between them.
## Run from the repository root with:  godot --headless --path godot -s res://tests/overlap_check.gd

const C = preload("res://scripts/config.gd")
const Main = preload("res://scripts/main.gd")

const LEVEL := 2.0  ## two roads within this height of each other count as the same level (m): a banked road and one joining it differ a little
const CLEAR := 7.0  ## a road above another must be at least this far above it (m)


func _init() -> void:
	var failed := 0
	for id in Main.track_ids():
		var track = load("res://tracks/%s.tscn" % id).instantiate()
		root.add_child(track)
		track.build()
		# roads: every road as { name, samples, half }, where half is half its width plus its run-off
		var roads: Array = [{ "name": "main", "samples": track.samples, "half": track.width / 2.0 + C.OFFROAD_MARGIN }]
		for b in track.branches:
			roads.append({ "name": "branch%d%s" % [roads.size(), " (skyway)" if b.lift > 0.0 else ""], "samples": b.samples, "half": b.width / 2.0 + b.margin })
		for a in roads.size():
			for b in range(a + 1, roads.size()):
				var bad := 0  # samples of road b that clash with road a
				var worst := 999.0  # smallest height difference among the clashes (m)
				var most := 0.0  # largest height difference among the clashes (m)
				var where := Vector2.ZERO  # where that is
				for sb in roads[b].samples:
					if sb.get("air", false):
						continue
					var sa: Dictionary = roads[a].samples[0]  # the sample of road a nearest this one
					var best := INF  # its distance, squared
					for c in roads[a].samples:
						var d2: float = (c.x - sb.x) * (c.x - sb.x) + (c.z - sb.z) * (c.z - sb.z)
						if d2 < best and not c.get("air", false):
							best = d2
							sa = c
					var lateral: float = (sb.x - sa.x) * sa.nx + (sb.z - sa.z) * sa.nz
					var along: float = (sb.x - sa.x) * sa.tx + (sb.z - sa.z) * sa.tz
					if absf(lateral) > roads[a].half + roads[b].half * 0.5 or absf(along) > C.SAMPLE_SPACING:
						continue  # not over (or under) road a here
					var gap: float = absf(sa.y + along * sa.grade - lateral * sa.slope - sb.y)  # between b's centre line and a's surface there
					if gap > LEVEL and gap < CLEAR:
						bad += 1
						if gap < worst:
							worst = gap
						if gap > most:
							most = gap
							where = Vector2(sb.x, sb.z)
				if bad > 0:
					failed += 1
					print("FAIL %s: %s passes through %s at %d samples, %.1f to %.1f m apart in height, worst near (%d, %d)" % [id, roads[b].name, roads[a].name, bad, worst, most, where.x, where.y])
		track.free()
	print("%d clashes" % failed)
	quit(1 if failed > 0 else 0)
