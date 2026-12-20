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
	assert(is_equal_approx(game.knife_node.position.y, game.KNIFE_START_Y), "Knife must start below the target")

	game.call("_toggle_pause")
	assert(game.mode == 4, "Pause must stop gameplay")
	game.call("_toggle_pause")
	assert(game.mode == 1, "Resume must restore gameplay")

	# A throw from the bottom must be planted at the bottom of the target.
	game.target_angle = 0.0
	game.call("_resolve_impact")
	assert(game.planted_angles.size() == 1, "A clear impact must plant one knife")
	assert(absf(wrapf(game.planted_angles[0] - PI, -PI, PI)) < 0.001, "Impact angle must match the bottom entry point")
	assert(game.mode == 1, "A normal hit must keep the round active")

	# Repeating the same throw must collide with the planted knife.
	game.knife_flying = true
	game.knife_node = game.call("_make_knife")
	game.add_child(game.knife_node)
	game.call("_resolve_impact")
	assert(game.mode == 3, "Overlapping planted knives must fail the round")

	# Boss health must finish the stage at zero and award the clear state.
	var boss_game := packed.instantiate()
	root.add_child(boss_game)
	await process_frame
	boss_game.stage = 5
	boss_game.boss_health = 1
	boss_game.mode = 1
	boss_game.knife_flying = true
	boss_game.knife_node = boss_game.call("_make_knife")
	boss_game.add_child(boss_game.knife_node)
	boss_game.call("_resolve_impact")
	assert(boss_game.boss_health == 0, "Boss health must decrement on a hit")
	assert(boss_game.mode == 2, "Defeating the boss must clear the stage")

	game.queue_free()
	boss_game.queue_free()
	print("Yemen3D smoke test passed: scene, knife trajectory, pause/resume, impact angle, collision and boss clear.")
	quit(0)
