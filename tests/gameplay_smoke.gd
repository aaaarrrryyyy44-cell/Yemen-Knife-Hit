extends SceneTree

func _initialize() -> void:
	var timeout := create_timer(30.0)
	timeout.timeout.connect(_on_timeout)
	call_deferred("_run_smoke_test")

func _on_timeout() -> void:
	push_error("Gameplay smoke test timed out.")
	quit(1)

func _expect(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
		return false
	return true

func _mesh_has_no_degenerate_triangles(mesh: Mesh) -> bool:
	for surface_index in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(surface_index)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if indices.size() > 0:
			if indices.size() % 3 != 0:
				return false
			for i in range(0, indices.size(), 3):
				var a: Vector3 = vertices[indices[i]]
				var b: Vector3 = vertices[indices[i + 1]]
				var c: Vector3 = vertices[indices[i + 2]]
				if (b - a).cross(c - a).length_squared() < 0.0000000001:
					return false
		else:
			if vertices.size() % 3 != 0:
				return false
			for i in range(0, vertices.size(), 3):
				if (vertices[i + 1] - vertices[i]).cross(vertices[i + 2] - vertices[i]).length_squared() < 0.0000000001:
					return false
	return true

func _mesh_has_valid_uvs(mesh: Mesh) -> bool:
	if mesh.get_surface_count() == 0:
		return false
	for surface_index in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(surface_index)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if uvs.size() != vertices.size() or uvs.is_empty():
			return false
		if normals.size() != vertices.size():
			return false
		for index in range(uvs.size()):
			var uv: Vector2 = uvs[index]
			var normal: Vector3 = normals[index]
			if not is_finite(uv.x) or not is_finite(uv.y):
				return false
			if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
				return false
			if not is_finite(normal.x) or not is_finite(normal.y) or not is_finite(normal.z):
				return false
			if normal.length_squared() < 0.5:
				return false
		if indices.size() > 0:
			if indices.size() % 3 != 0:
				return false
			for i in range(0, indices.size(), 3):
				var uv_a: Vector2 = uvs[indices[i]]
				var uv_b: Vector2 = uvs[indices[i + 1]]
				var uv_c: Vector2 = uvs[indices[i + 2]]
				if absf((uv_b - uv_a).cross(uv_c - uv_a)) < 0.000000000001:
					return false
		else:
			if uvs.size() % 3 != 0:
				return false
			for i in range(0, uvs.size(), 3):
				if absf((uvs[i + 1] - uvs[i]).cross(uvs[i + 2] - uvs[i])) < 0.000000000001:
					return false
	return true

func _run_smoke_test() -> void:
	var game_script := load("res://Yemen3D.gd") as GDScript
	if not _expect(game_script != null, "Yemen3D.gd must parse without script errors"):
		return

	var knife_asset := load("res://assets/models/yemeni_knife.obj") as Mesh
	if not _expect(knife_asset != null, "Authored Yemeni knife OBJ must import as a Mesh"):
		return
	if not _expect(knife_asset.get_surface_count() >= 4, "Knife asset must retain separate material surfaces"):
		return
	if not _expect(_mesh_has_no_degenerate_triangles(knife_asset), "Knife mesh must not contain zero-area triangles"):
		return
	if not _expect(_mesh_has_valid_uvs(knife_asset), "Knife mesh must have valid normalized UV coordinates"):
		return
	var target_asset := load("res://assets/models/yemeni_target_inlay.obj") as Mesh
	if not _expect(target_asset != null, "Carved target inlay OBJ must import as a Mesh"):
		return
	if not _expect(target_asset.get_surface_count() >= 2, "Target inlay must retain separate material surfaces"):
		return
	if not _expect(_mesh_has_no_degenerate_triangles(target_asset), "Target inlay must not contain zero-area triangles"):
		return
	if not _expect(_mesh_has_valid_uvs(target_asset), "Target inlay must have valid normalized UV coordinates"):
		return

	var environment_assets := [
		"res://assets/models/sanaa_tower_house.obj",
		"res://assets/models/shibam_tower.obj",
		"res://assets/models/socotra_dragon_tree.obj",
		"res://assets/models/aden_coastal_beacon.obj"
	]
	for asset_path in environment_assets:
		var environment_mesh := load(asset_path) as Mesh
		if not _expect(environment_mesh != null, "Environment asset must import: " + asset_path):
			return
		if not _expect(environment_mesh.get_surface_count() >= 2, "Environment asset must retain multiple material regions: " + asset_path):
			return
		if not _expect(_mesh_has_no_degenerate_triangles(environment_mesh), "Environment mesh must not contain zero-area triangles: " + asset_path):
			return
		if not _expect(_mesh_has_valid_uvs(environment_mesh), "Environment mesh must have valid normalized UV coordinates: " + asset_path):
			return

	var packed := load("res://Yemen3D.tscn") as PackedScene
	if not _expect(packed != null, "Main 3D scene must load"):
		return
	var game := packed.instantiate()
	root.add_child(game)
	await process_frame
	var procedural_shader := load("res://assets/shaders/yemeni_surface.gdshader") as Shader
	if not _expect(procedural_shader != null, "Procedural PBR shader must load"):
		return
	if not _expect(game.pbr_texture_sets.size() == 3, "Clay, wood, and brass PBR texture sets must be generated"):
		return
	var clay_maps: Dictionary = game.pbr_texture_sets["clay"]
	if not _expect((clay_maps["albedo"] as Texture2D).get_width() == 128, "Generated PBR maps must use the expected mobile texture resolution"):
		return
	if not _expect(clay_maps["normal"] is Texture2D and clay_maps["roughness"] is Texture2D, "Albedo, normal, and roughness maps must all be generated"):
		return
	var music_stream := game.call("_build_orchestral_music") as AudioStreamWAV
	if not _expect(music_stream != null and music_stream.mix_rate == 22050, "Original orchestral cue must be synthesized at 22.05 kHz"):
		return
	if not _expect(music_stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and music_stream.loop_end >= 176000, "Orchestral cue must provide a seamless eight-second loop"):
		return
	var cinematic_world := game.get_node_or_null("CinematicWorldEnvironment") as WorldEnvironment
	if not _expect(cinematic_world != null and cinematic_world.environment != null, "Cinematic world environment must be configured"):
		return
	if not _expect(cinematic_world.environment.fog_enabled, "Atmospheric depth fog must be enabled"):
		return
	if not _expect(cinematic_world.environment.tonemap_mode == Environment.TONE_MAPPER_FILMIC, "Cinematic filmic tonemapping must remain enabled"):
		return
	var key_light := game.get_node_or_null("WarmKeyLight") as DirectionalLight3D
	if not _expect(key_light != null and key_light.shadow_enabled, "Warm key light must provide dynamic shadows"):
		return
	var timber_material := game.call("_material", Color("#8a5943"), 0.0, 0.62) as StandardMaterial3D
	if not _expect(timber_material != null and timber_material.clearcoat_enabled, "Non-metallic materials must receive a restrained varnish response"):
		return
	if not _expect(is_equal_approx(timber_material.roughness, 0.62), "Material roughness must be preserved within valid bounds"):
		return
	var authored_knife := game.call("_make_knife") as Node3D
	if not _expect(authored_knife != null, "Knife factory must return a 3D node"):
		return
	if not _expect(authored_knife.get_child_count() == 1, "Imported knife asset must be used instead of primitive fallback"):
		return
	var knife_instance := authored_knife.get_child(0) as MeshInstance3D
	if not _expect(knife_instance != null and knife_instance.mesh == knife_asset, "Knife instance must use the imported authored mesh"):
		return
	if not _expect(game.target_root != null, "3D rotating target must exist"):
		return
	if not _expect(game.mute_label != null and game.vibration_label != null and game.pause_label != null, "Audio, haptic, and pause controls must be present"):
		return
	if not _expect(game.hud.position.x >= 145.0, "HUD title must not overlap left-side accessibility controls"):
		return
	if not _expect(game.hud.text_direction == Control.TEXT_DIRECTION_RTL and game.subhud.text_direction == Control.TEXT_DIRECTION_RTL, "Arabic HUD title and score must use right-to-left layout"):
		return
	if not _expect(game.status_label.text_direction == Control.TEXT_DIRECTION_RTL and game.skin_label.text_direction == Control.TEXT_DIRECTION_RTL, "Arabic status and skin labels must use right-to-left layout"):
		return
	if not _expect(game.environment_sets.size() == 4, "Four Yemeni environment chapters must be constructed"):
		return
	if not _expect(game.environment_sets[0].visible and not game.environment_sets[1].visible, "Sana'a environment must be active in the first chapter"):
		return
	game.stage = 6
	game.call("_refresh_environment_for_stage")
	if not _expect(game.environment_sets[1].visible and not game.environment_sets[0].visible, "Shibam environment must activate from stage six"):
		return
	game.stage = 11
	game.call("_refresh_environment_for_stage")
	if not _expect(game.environment_sets[2].visible, "Socotra environment must activate from stage eleven"):
		return
	game.stage = 16
	game.call("_refresh_environment_for_stage")
	if not _expect(game.environment_sets[3].visible, "Aden environment must activate from stage sixteen"):
		return
	game.stage = 1
	game.call("_refresh_environment_for_stage")
	if not _expect(game.boss_ring != null, "Boss ring must be created"):
		return
	var target_inlay := game.target_root.get_node_or_null("YemeniCarvedFaceInlay") as MeshInstance3D
	if not _expect(target_inlay != null, "Target must use the imported carved inlay asset"):
		return
	var target_pbr := target_inlay.get_surface_override_material(0) as ShaderMaterial
	if not _expect(target_pbr != null, "Carved target surfaces must use procedural PBR materials"):
		return
	if not _expect(target_pbr.get_shader_parameter("albedo_texture") is Texture2D and target_pbr.get_shader_parameter("normal_texture") is Texture2D and target_pbr.get_shader_parameter("roughness_texture") is Texture2D, "Target PBR material must bind all texture maps"):
		return
	var target_brass := target_inlay.get_surface_override_material(2) as ShaderMaterial
	if not _expect(target_brass != null and is_equal_approx(float(target_brass.get_shader_parameter("surface_metallic")), 0.82), "Target brass inlay must use a high metallic response"):
		return
	var shibam_landmark := game.environment_sets[1].get_node_or_null("ShibamTowerNear") as MeshInstance3D
	if not _expect(shibam_landmark != null, "Shibam landmark mesh must be instantiated"):
		return
	var landmark_pbr := shibam_landmark.get_surface_override_material(0) as ShaderMaterial
	if not _expect(landmark_pbr != null, "Yemeni environment surfaces must use procedural PBR materials"):
		return
	if not _expect(landmark_pbr.get_shader_parameter("normal_texture") is Texture2D, "Environment PBR material must bind a normal map"):
		return
	if not _expect(game.mode == 0, "Game must start in READY state"):
		return

	game.call("_primary_action")
	if not _expect(game.mode == 1, "Primary action must enter PLAYING"):
		return
	if not _expect(game.knife_flying, "Primary action must spawn a flying knife"):
		return
	if not _expect(absf(game.knife_node.position.y + 2.75) < 0.001, "Knife must start below the target"):
		return

	game.call("_toggle_pause")
	if not _expect(game.mode == 4, "Pause must stop gameplay"):
		return
	game.call("_toggle_pause")
	if not _expect(game.mode == 1, "Resume must restore gameplay"):
		return

	# A throw from the bottom must be planted at the bottom of the target.
	game.target_angle = 0.0
	game.call("_resolve_impact")
	if not _expect(game.planted_angles.size() == 1, "A clear impact must plant one knife"):
		return
	if not _expect(absf(wrapf(game.planted_angles[0] - PI, -PI, PI)) < 0.001, "Impact angle must match the bottom entry point"):
		return
	if not _expect(game.mode == 1, "A normal hit must keep the round active"):
		return

	# Repeating the same throw must collide with the planted knife.
	game.knife_flying = true
	game.knife_node = game.call("_make_knife")
	game.add_child(game.knife_node)
	game.call("_resolve_impact")
	if not _expect(game.mode == 3, "Overlapping planted knives must fail the round"):
		return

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
	if not _expect(boss_game.boss_health == 0, "Boss health must decrement on a hit"):
		return
	if not _expect(boss_game.mode == 2, "Defeating the boss must clear the stage"):
		return

	boss_game.best_score = 600
	boss_game.skin_index = 0
	boss_game.call("_cycle_skin")
	if not _expect(boss_game.skin_index == 1, "Unlocked knife skins must cycle and save"):
		return
	boss_game.call("_toggle_audio")
	if not _expect(boss_game.audio_muted, "Audio mute control must toggle the muted state"):
		return
	boss_game.call("_toggle_vibration")
	if not _expect(not boss_game.vibration_enabled, "Haptic feedback control must toggle the vibration state"):
		return

	var persisted_game := packed.instantiate()
	root.add_child(persisted_game)
	await process_frame
	if not _expect(persisted_game.best_score == 600, "Best score must persist across game instances"):
		return
	if not _expect(persisted_game.skin_index == 1, "Selected knife skin must persist across game instances"):
		return
	if not _expect(persisted_game.audio_muted, "Audio mute setting must persist across game instances"):
		return
	if not _expect(not persisted_game.vibration_enabled, "Haptic feedback setting must persist across game instances"):
		return

	# Retry must clear all transient flight and impact state.
	game.knife_flying = true
	game.knife_node = game.call("_make_knife")
	game.add_child(game.knife_node)
	game.flight_time = 0.17
	game.impact_time = 0.31
	game.shake_strength = 0.2
	game.target_root.scale = Vector3.ONE * 1.05
	game.call("_restart")
	if not _expect(game.mode == 0 and game.stage == 1, "Retry must restore the initial ready state"):
		return
	if not _expect(not game.knife_flying and game.knife_node == null, "Retry must clear the active flying knife"):
		return
	if not _expect(is_zero_approx(game.flight_time) and is_zero_approx(game.impact_time) and is_zero_approx(game.shake_strength), "Retry must clear transient animation and camera effects"):
		return
	if not _expect(game.target_root.scale.is_equal_approx(Vector3.ONE), "Retry must restore target scale"):
		return
	game.call("_next_stage")
	if not _expect(game.stage == 2 and game.knives_left == 8 and game.boss_health == 0, "Normal stage transition must reset round resources"):
		return
	if not _expect(game.spin_direction == -1.0, "Stage transition must alternate target direction"):
		return
	game.stage = 4
	game.call("_next_stage")
	if not _expect(game.stage == 5 and game.boss_health == 4 and game.boss_ring.visible, "Boss stage transition must initialize boss health and armor ring"):
		return

	game.queue_free()
	boss_game.queue_free()
	persisted_game.queue_free()
	print("Yemen3D smoke test passed: scene, knife flight setup, pause/resume, impact angle, collision, boss clear, skin unlock, audio/haptic settings, HUD controls, retry cleanup, stage transitions, boss initialization, and progress persistence.")
	quit(0)
