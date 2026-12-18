extends SceneTree
func _initialize():
	call_deferred("run")

func run():
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	m.set_process(false)
	m.choice.track="kitchen"
	m.show_menu()
	m._ai_comparison.select(6)
	m._ai_flags=m._ai_comparison.get_item_id(6)
	m.start_race()
	assert(m.race._distance_catchup and m.race.karts[1].brain.experiment==7)
	assert(m.race.karts[0].brain==null)
	m.show_menu()
	m.start_race(true)
	assert(m.race.trial and not m.race._distance_catchup)
	m.queue_free()
	await process_frame
	print("Comparison UI smoke passed")
	quit()
