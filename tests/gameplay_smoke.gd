extends SceneTree

func _initialize() -> void:
	call_deferred("_run_smoke_test")

func _run_smoke_test() -> void:
	var packed := load("res://Yemen3D.tscn") as PackedScene
	assert(packed != null, "Main 3D scene must load")
	var game := packed.instantiate()
	root.add_child(game)
	await process_frame
	assert(game.target_root != null, "3D rotating target must exist")
	assert(game.boss_ring != null, "Boss ring must be created")
	assert(game.mode == 0, "Game must start in READY state")
	game.call("_primary_action")
	assert(game.mode == 1, "Primary action must enter PLAYING")
	assert(game.knife_flying, "Primary action must spawn a flying knife")
	game.call("_toggle_pause")
	assert(game.mode == 4, "Pause must stop gameplay")
	game.call("_toggle_pause")
	assert(game.mode == 1, "Resume must restore gameplay")
	game.queue_free()
	print("Yemen3D smoke test passed: scene, target, knife launch, pause and resume.")
	quit(0)
