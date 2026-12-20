extends Node3D
## Yemen Knife Hit — first real-time 3D gameplay slice.
## Authored OBJ hero meshes are imported with lightweight procedural fallbacks.

const TARGET_RADIUS := 1.18
const KNIFE_START_Z := 5.0
const KNIFE_END_Z := 0.56
const KNIFE_START_Y := -2.75
const KNIFE_END_Y := -1.98
const FLIGHT_TIME := 0.28
const MAX_DELTA := 0.05
const KNIVES_PER_STAGE := 8

enum Mode { READY, PLAYING, CLEAR, FAILED, PAUSED }

var mode: Mode = Mode.READY
var stage := 1
var score := 0
var best_score := 0
var knives_left := KNIVES_PER_STAGE
var boss_health := 0
var target_angle := 0.0
var spin_speed := 0.72
var spin_direction := 1.0
var planted_angles: Array[float] = []
var knife_node: Node3D
var knife_flying := false
var flight_time := 0.0
var elapsed := 0.0
var impact_time := 0.0
var shake_strength := 0.0
var target_root: Node3D
var hud: Label
var subhud: Label
var status_label: Label
var camera: Camera3D
var sfx_player: AudioStreamPlayer
var music_player: AudioStreamPlayer
var sfx_cache: Dictionary = {}
var boss_ring: MeshInstance3D
var pause_label: Label
var skin_label: Label
var skin_index := 0
var audio_muted := false
var mute_label: Label
var vibration_label: Label
var vibration_enabled := true
var environment_sets: Array[Node3D] = []
var pbr_texture_sets: Dictionary = {}

func _ready() -> void:
	_build_pbr_texture_sets()
	_build_world()
	_build_target()
	_build_hud()
	_load_progress()
	_start_music()
	_refresh_environment_for_stage()
	_update_hud()

func _process(delta: float) -> void:
	var dt := minf(delta, MAX_DELTA)
	if mode != Mode.PAUSED:
		elapsed += dt
		impact_time = maxf(0.0, impact_time - dt)
		shake_strength = maxf(0.0, shake_strength - dt * 2.8)
	if mode == Mode.PLAYING:
		var pulse := 1.0 + (0.13 * sin(elapsed * 2.8) if stage % 5 == 0 else 0.0)
		target_angle = fposmod(target_angle + spin_speed * spin_direction * pulse * dt, TAU)
		target_root.rotation.z = target_angle
		if knife_flying:
			flight_time = minf(FLIGHT_TIME, flight_time + dt)
			var t := clampf(flight_time / FLIGHT_TIME, 0.0, 1.0)
			var eased := 1.0 - pow(1.0 - t, 3.0)
			knife_node.position.z = lerpf(KNIFE_START_Z, KNIFE_END_Z, eased)
			knife_node.position.y = lerpf(KNIFE_START_Y, KNIFE_END_Y, eased)
			knife_node.rotation.z = sin(t * PI) * 0.08
			if t >= 1.0:
				_resolve_impact()
	if camera != null and shake_strength > 0.0:
		camera.position.x = sin(elapsed * 83.0) * shake_strength * 0.035
		camera.position.y = 2.35 + cos(elapsed * 71.0) * shake_strength * 0.025
	elif camera != null:
		camera.position.x = 0.0
		camera.position.y = 2.35
	if target_root != null and impact_time > 0.0:
		var pulse_scale := 1.0 + sin((0.42 - impact_time) * 38.0) * exp(-((0.42 - impact_time) * 7.0)) * 0.035
		target_root.scale = Vector3.ONE * pulse_scale
	elif target_root != null:
		target_root.scale = Vector3.ONE

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		if event.position.x >= 610.0 and event.position.y <= 170.0:
			_toggle_pause()
		elif event.position.x <= 78.0 and event.position.y <= 170.0:
			_toggle_audio()
		elif event.position.x <= 158.0 and event.position.y <= 170.0:
			_toggle_vibration()
		elif event.position.x <= 190.0 and event.position.y >= 1110.0:
			_cycle_skin()
		else:
			_primary_action()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.position.x >= 610.0 and event.position.y <= 170.0:
			_toggle_pause()
		elif event.position.x <= 78.0 and event.position.y <= 170.0:
			_toggle_audio()
		elif event.position.x <= 158.0 and event.position.y <= 170.0:
			_toggle_vibration()
		elif event.position.x <= 190.0 and event.position.y >= 1110.0:
			_cycle_skin()
		else:
			_primary_action()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_toggle_pause()
		elif event.keycode == KEY_M:
			_toggle_audio()
		elif event.keycode == KEY_V:
			_toggle_vibration()
		elif event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			_primary_action()

func _primary_action() -> void:
	match mode:
		Mode.READY:
			mode = Mode.PLAYING
			_throw_knife()
		Mode.PLAYING:
			if not knife_flying:
				_throw_knife()
		Mode.CLEAR:
			_next_stage()
		Mode.FAILED:
			_restart()
		Mode.PAUSED:
			_toggle_pause()
	_update_hud()

func _toggle_pause() -> void:
	if mode == Mode.PLAYING:
		mode = Mode.PAUSED
	elif mode == Mode.PAUSED:
		mode = Mode.PLAYING
	_update_hud()

func _toggle_audio() -> void:
	audio_muted = not audio_muted
	if sfx_player != null and sfx_player.playing:
		sfx_player.stop()
	if audio_muted:
		if music_player != null:
			music_player.stop()
	else:
		_start_music()
	_save_progress()
	_update_hud()

func _toggle_vibration() -> void:
	vibration_enabled = not vibration_enabled
	if not vibration_enabled and OS.has_feature("mobile"):
		Input.vibrate_handheld(0)
	_save_progress()
	_update_hud()

func _vibrate(duration_ms: int) -> void:
	if vibration_enabled and OS.has_feature("mobile"):
		Input.vibrate_handheld(duration_ms)

func _unlocked_skin_count() -> int:
	if best_score >= 600:
		return 4
	if best_score >= 300:
		return 3
	if best_score >= 100:
		return 2
	return 1

func _cycle_skin() -> void:
	var unlocked := _unlocked_skin_count()
	skin_index = (skin_index + 1) % unlocked
	_save_progress()
	_update_hud()

func _throw_knife() -> void:
	if knife_flying or mode != Mode.PLAYING:
		return
	knife_flying = true
	flight_time = 0.0
	knife_node = _make_knife()
	add_child(knife_node)
	knife_node.position = Vector3(0.0, KNIFE_START_Y, KNIFE_START_Z)
	_play_tone(760.0, 0.09)

func _resolve_impact() -> void:
	knife_flying = false
	var hit_angle := fposmod(PI - target_angle, TAU)
	for angle in planted_angles:
		if absf(wrapf(angle - hit_angle, -PI, PI)) < 0.24:
			mode = Mode.FAILED
			shake_strength = 0.32
			impact_time = 0.42
			_spawn_impact_burst(Vector3(0.0, -TARGET_RADIUS, 0.48), Color("#ef8a5b"))
			if is_instance_valid(knife_node):
				knife_node.queue_free()
			knife_node = null
			_play_tone(115.0, 0.28)
			_vibrate(110)
			_update_hud()
			return
	planted_angles.append(hit_angle)
	knives_left -= 1
	score += 10 * stage
	best_score = maxi(best_score, score)
	_save_progress()
	impact_time = 0.42
	_spawn_impact_burst(Vector3(0.0, -TARGET_RADIUS, 0.48), Color("#f3cf8a"))
	if is_instance_valid(knife_node):
		knife_node.queue_free()
	knife_node = null
	_play_tone(920.0, 0.12)
	_vibrate(28)
	if stage % 5 == 0:
		boss_health -= 1
		if boss_health <= 0:
			score += 100 * stage
			best_score = maxi(best_score, score)
			_save_progress()
			mode = Mode.CLEAR
	elif knives_left <= 0:
		mode = Mode.CLEAR
	_update_planted_visuals()
	_update_hud()

func _next_stage() -> void:
	_clear_transient_gameplay_state()
	stage += 1
	knives_left = KNIVES_PER_STAGE + mini(4, int((stage - 1) / 4))
	boss_health = 4 if stage % 5 == 0 else 0
	planted_angles.clear()
	for child in target_root.get_children():
		if child.name.begins_with("PlantedKnife"):
			child.queue_free()
	target_angle = 0.0
	spin_direction = -1.0 if stage % 2 == 0 else 1.0
	spin_speed = minf(2.1, 0.72 + float(stage - 1) * 0.085)
	target_root.rotation.z = 0.0
	boss_ring.visible = stage % 5 == 0
	_refresh_environment_for_stage()
	mode = Mode.PLAYING
	_save_progress()
	_update_hud()

func _restart() -> void:
	_clear_transient_gameplay_state()
	stage = 1
	score = 0
	knives_left = KNIVES_PER_STAGE
	boss_health = 0
	planted_angles.clear()
	for child in target_root.get_children():
		if child.name.begins_with("PlantedKnife"):
			child.queue_free()
	spin_speed = 0.72
	spin_direction = 1.0
	target_angle = 0.0
	target_root.rotation.z = 0.0
	boss_ring.visible = false
	_refresh_environment_for_stage()
	mode = Mode.READY
	_update_hud()

func _clear_transient_gameplay_state() -> void:
	# Keep stage transitions and retries deterministic even if invoked mid-animation.
	knife_flying = false
	if is_instance_valid(knife_node):
		knife_node.queue_free()
	knife_node = null
	flight_time = 0.0
	impact_time = 0.0
	shake_strength = 0.0
	if target_root != null:
		target_root.scale = Vector3.ONE
	if camera != null:
		camera.position = Vector3(0.0, 2.35, 9.2)


func _update_planted_visuals() -> void:
	var knife := _make_knife()
	knife.name = "PlantedKnife%02d" % planted_angles.size()
	var a: float = planted_angles.back()
	knife.position = Vector3(sin(a) * (TARGET_RADIUS + 0.04), cos(a) * (TARGET_RADIUS + 0.04), 0.12)
	knife.rotation.z = -a
	target_root.add_child(knife)

func _spawn_impact_burst(world_position: Vector3, tint: Color) -> void:
	# Rendering effects are skipped in headless CI; gameplay resolution still runs.
	if DisplayServer.get_name() == "headless":
		return
	var burst := CPUParticles3D.new()
	burst.name = "ImpactBurst"
	burst.amount = 14
	burst.lifetime = 0.38
	burst.one_shot = true
	burst.explosiveness = 0.92
	burst.local_coords = false
	burst.position = world_position
	var process_material := ParticleProcessMaterial.new()
	process_material.direction = Vector3(0.0, 0.0, 1.0)
	process_material.spread = 180.0
	process_material.initial_velocity_min = 1.0
	process_material.initial_velocity_max = 3.2
	process_material.gravity = Vector3(0.0, -2.0, 0.0)
	process_material.scale_min = 0.025
	process_material.scale_max = 0.065
	process_material.color = tint
	burst.process_material = process_material
	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.045
	spark_mesh.height = 0.09
	var spark_material := StandardMaterial3D.new()
	spark_material.albedo_color = tint
	spark_material.emission_enabled = true
	spark_material.emission = tint
	spark_material.emission_energy_multiplier = 1.6
	spark_mesh.material = spark_material
	burst.draw_pass_1 = spark_mesh
	add_child(burst)
	burst.finished.connect(burst.queue_free)
	burst.emitting = true

func _build_world() -> void:
	var world := WorldEnvironment.new()
	world.name = "CinematicWorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#172936")
	sky_material.sky_horizon_color = Color("#c58b58")
	sky_material.ground_bottom_color = Color("#111c24")
	sky_material.ground_horizon_color = Color("#5b4538")
	sky.sky_material = sky_material
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#9eb4bd")
	env.ambient_light_energy = 0.62
	env.fog_enabled = true
	env.fog_light_color = Color("#87958d")
	env.fog_light_energy = 0.32
	env.fog_density = 0.006
	env.fog_sun_scatter = 0.08
	env.fog_aerial_perspective = 0.12
	env.fog_sky_affect = 0.08
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = env
	add_child(world)

	var key := DirectionalLight3D.new()
	key.name = "WarmKeyLight"
	key.rotation_degrees = Vector3(-32.0, -24.0, -18.0)
	key.light_color = Color("#ffd6a0")
	key.light_energy = 1.15
	key.shadow_enabled = true
	key.shadow_bias = 0.035
	key.shadow_normal_bias = 1.5
	key.light_size = 0.035
	add_child(key)

	camera = Camera3D.new()
	camera.position = Vector3(0.0, 2.35, 9.2)
	camera.rotation_degrees = Vector3(-9.0, 0.0, 0.0)
	camera.fov = 39.0
	camera.current = true
	add_child(camera)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(22.0, 22.0)
	ground.mesh = plane
	ground.position = Vector3(0.0, -3.1, -2.0)
	ground.material_override = _material(Color("#263b3c"), 0.0, 0.9)
	add_child(ground)

	_build_environment_sets()

	var fill := OmniLight3D.new()
	fill.position = Vector3(-3.2, 2.0, 3.0)
	fill.light_color = Color("#7ba5a0")
	fill.light_energy = 0.7
	fill.omni_range = 8.0
	add_child(fill)

	# Low-cost warm practical lights frame the arena.
	for lantern_x in [-3.0, 3.0]:
		var lantern := OmniLight3D.new()
		lantern.position = Vector3(lantern_x, 1.0, -0.2)
		lantern.light_color = Color("#f2b66d")
		lantern.light_energy = 0.32
		lantern.omni_range = 3.2
		add_child(lantern)

func _build_sanaa_facades(parent: Node3D) -> void:
	# Stepped mud-brick towers with recessed blue windows and pale roof crenellations.
	for side in [-1.0, 1.0]:
		for i in range(4):
			var height := 1.55 + float((i * 3) % 4) * 0.34
			var x: float = float(side) * (2.0 + float(i) * 0.72)
			var z: float = -1.3 - float(i % 2) * 0.6
			var facade := MeshInstance3D.new()
			var body := BoxMesh.new()
			body.size = Vector3(0.72, height, 0.55)
			facade.mesh = body
			facade.position = Vector3(x, -1.75 + height * 0.5, z)
			facade.material_override = _material(Color("#8a5943").darkened(float(i) * 0.07), 0.0, 0.94)
			parent.add_child(facade)
			for floor_index in range(2):
				var window_y := -1.75 + 0.42 + float(floor_index) * 0.48
				for window_side in [-1.0, 1.0]:
					var frame := MeshInstance3D.new()
					var frame_mesh := BoxMesh.new()
					frame_mesh.size = Vector3(0.16, 0.23, 0.045)
					frame.mesh = frame_mesh
					frame.position = Vector3(x + window_side * 0.19, window_y, z + 0.298)
					frame.material_override = _material(Color("#d6b27b"), 0.12, 0.72)
					parent.add_child(frame)
					var inset := MeshInstance3D.new()
					var inset_mesh := BoxMesh.new()
					inset_mesh.size = Vector3(0.105, 0.17, 0.018)
					inset.mesh = inset_mesh
					inset.position = Vector3(x + window_side * 0.19, window_y, z + 0.326)
					inset.material_override = _material(Color("#263b45"), 0.18, 0.38)
					parent.add_child(inset)
			var roof_band := MeshInstance3D.new()
			var band_mesh := BoxMesh.new()
			band_mesh.size = Vector3(0.78, 0.10, 0.60)
			roof_band.mesh = band_mesh
			roof_band.position = Vector3(x, -1.75 + height + 0.04, z)
			roof_band.material_override = _material(Color("#d0a878"), 0.08, 0.82)
			parent.add_child(roof_band)
			for crenel_index in range(3):
				var crenel := MeshInstance3D.new()
				var crenel_mesh := BoxMesh.new()
				crenel_mesh.size = Vector3(0.13, 0.16, 0.15)
				crenel.mesh = crenel_mesh
				crenel.position = Vector3(x - 0.24 + float(crenel_index) * 0.24, -1.75 + height + 0.16, z)
				crenel.material_override = _material(Color("#c99d70"), 0.0, 0.9)
				parent.add_child(crenel)

func _build_environment_sets() -> void:
	# Each five-stage chapter has its own imported Yemeni landmark set.
	var sanaa := _new_environment_set("SanaaOldCity")
	_build_sanaa_facades(sanaa)
	_add_environment_asset(sanaa, "res://assets/models/sanaa_tower_house.obj", "SanaaTowerHouse", Vector3(-3.45, -2.25, -2.6), Vector3(0.82, 0.82, 0.82))
	_add_environment_asset(sanaa, "res://assets/models/sanaa_tower_house.obj", "SanaaTowerHouseFar", Vector3(3.55, -2.35, -3.2), Vector3(0.64, 0.64, 0.64))

	var shibam := _new_environment_set("ShibamHadramout")
	_add_environment_asset(shibam, "res://assets/models/shibam_tower.obj", "ShibamTowerNear", Vector3(-3.65, -2.28, -2.7), Vector3(0.78, 0.78, 0.78))
	_add_environment_asset(shibam, "res://assets/models/shibam_tower.obj", "ShibamTowerFar", Vector3(3.55, -2.42, -3.4), Vector3(0.62, 0.62, 0.62))

	var socotra := _new_environment_set("SocotraDragonBloodCoast")
	_add_environment_asset(socotra, "res://assets/models/socotra_dragon_tree.obj", "DragonBloodTreeNear", Vector3(-3.65, -2.62, -2.6), Vector3(0.88, 0.88, 0.88))
	_add_environment_asset(socotra, "res://assets/models/socotra_dragon_tree.obj", "DragonBloodTreeFar", Vector3(3.65, -2.65, -3.5), Vector3(0.68, 0.68, 0.68))

	var aden := _new_environment_set("AdenCoastalHarbor")
	_add_environment_asset(aden, "res://assets/models/aden_coastal_beacon.obj", "AdenCoastalBeacon", Vector3(3.55, -2.55, -2.8), Vector3(0.78, 0.78, 0.78))
	_add_environment_asset(aden, "res://assets/models/aden_coastal_beacon.obj", "AdenHarborBeaconFar", Vector3(-3.65, -2.65, -3.7), Vector3(0.56, 0.56, 0.56))

func _new_environment_set(set_name: String) -> Node3D:
	var environment_set := Node3D.new()
	environment_set.name = set_name
	add_child(environment_set)
	environment_sets.append(environment_set)
	return environment_set

func _add_environment_asset(parent: Node3D, asset_path: String, asset_name: String, asset_position: Vector3, asset_scale: Vector3) -> void:
	var imported := load(asset_path) as Mesh
	if imported == null:
		push_error("Missing imported environment mesh: " + asset_path)
		return
	var instance := MeshInstance3D.new()
	instance.name = asset_name
	instance.mesh = imported
	instance.position = asset_position
	instance.scale = asset_scale
	var palette: Array[Color] = []
	if asset_path.contains("sanaa"):
		palette = [Color("#89563f"), Color("#d8b783"), Color("#304650"), Color("#c9a273"), Color("#74503d")]
	elif asset_path.contains("shibam"):
		palette = [Color("#87523b"), Color("#b77c55"), Color("#e0c39a"), Color("#594035"), Color("#9a6748")]
	elif asset_path.contains("socotra"):
		palette = [Color("#765039"), Color("#45613a"), Color("#91a95d"), Color("#c5a66d")]
	elif asset_path.contains("aden"):
		palette = [Color("#d4c19b"), Color("#287d83"), Color("#9e8a6d"), Color("#344b51"), Color("#e1d4b6")]
	if not palette.is_empty():
		_apply_procedural_pbr(instance, palette, 2.4, 0.82 if asset_path.contains("sanaa") or asset_path.contains("shibam") else 0.72, 0.0, 0.34, ["clay"])
	parent.add_child(instance)

func _refresh_environment_for_stage() -> void:
	if environment_sets.is_empty():
		return
	var active_index := posmod(int((stage - 1) / 5), environment_sets.size())
	for i in range(environment_sets.size()):
		environment_sets[i].visible = i == active_index

func _build_pbr_texture_sets() -> void:
	# Small seamless runtime-generated texture maps keep the mobile build self-contained.
	const texture_size := 128
	for material_name in ["clay", "wood", "brass"]:
		var heights := PackedFloat32Array()
		heights.resize(texture_size * texture_size)
		var albedo_image := Image.create(texture_size, texture_size, false, Image.FORMAT_RGBA8)
		var roughness_image := Image.create(texture_size, texture_size, false, Image.FORMAT_RGBA8)
		for y in range(texture_size):
			for x in range(texture_size):
				var u := float(x) / float(texture_size)
				var v := float(y) / float(texture_size)
				var broad := 0.5
				var fine := 0.5
				var grain := 0.5
				var height_value := 0.5
				var albedo_value := 0.85
				var roughness_value := 0.8
				match material_name:
					"wood":
						broad = 0.5 + 0.5 * sin(TAU * (v * 18.0 + sin(TAU * u * 3.0) * 0.035))
						fine = 0.5 + 0.5 * sin(TAU * (u * 31.0 + v * 7.0) + broad * 2.4)
						grain = 0.5 + 0.5 * sin(TAU * (v * 53.0 + u * 2.0) + fine * 1.8)
						height_value = broad * 0.55 + fine * 0.27 + grain * 0.18
						albedo_value = clampf(0.79 + (broad - 0.5) * 0.24 + (fine - 0.5) * 0.11, 0.0, 1.0)
						roughness_value = clampf(0.69 + (fine - 0.5) * 0.15 + (grain - 0.5) * 0.08, 0.0, 1.0)
					"brass":
						broad = 0.5 + 0.5 * sin(TAU * (u * 9.0 + v * 5.0))
						fine = 0.5 + 0.5 * sin(TAU * (u * 63.0 + v * 47.0) + broad * 2.0)
						grain = 0.5 + 0.5 * sin(TAU * (u * 127.0 + v * 113.0) + fine)
						height_value = broad * 0.48 + fine * 0.34 + grain * 0.18
						albedo_value = clampf(0.91 + (broad - 0.5) * 0.12 + (fine - 0.5) * 0.09, 0.0, 1.0)
						roughness_value = clampf(0.38 + (fine - 0.5) * 0.18 + (grain - 0.5) * 0.12, 0.08, 1.0)
					_:
						broad = 0.5 + 0.5 * sin(TAU * (u * 4.0 + v * 3.0))
						fine = 0.5 + 0.5 * sin(TAU * (u * 17.0 + v * 13.0) + broad * 2.0)
						grain = 0.5 + 0.5 * sin(TAU * (u * 53.0 + v * 41.0) + fine)
						height_value = broad * 0.52 + fine * 0.30 + grain * 0.18
						albedo_value = clampf(0.86 + (broad - 0.5) * 0.18 + (fine - 0.5) * 0.13, 0.0, 1.0)
						roughness_value = clampf(0.88 + (fine - 0.5) * 0.10 + (grain - 0.5) * 0.06, 0.08, 1.0)
				var pixel_index := y * texture_size + x
				heights[pixel_index] = height_value
				albedo_image.set_pixel(x, y, Color(albedo_value, albedo_value, albedo_value, 1.0))
				roughness_image.set_pixel(x, y, Color(roughness_value, roughness_value, roughness_value, 1.0))
		var normal_image := Image.create(texture_size, texture_size, false, Image.FORMAT_RGBA8)
		var normal_strength := 5.0 if material_name == "clay" else (3.0 if material_name == "wood" else 2.0)
		for y in range(texture_size):
			for x in range(texture_size):
				var left := y * texture_size + posmod(x - 1, texture_size)
				var right := y * texture_size + posmod(x + 1, texture_size)
				var up := posmod(y - 1, texture_size) * texture_size + x
				var down := posmod(y + 1, texture_size) * texture_size + x
				var normal := Vector3(
					-(heights[right] - heights[left]) * normal_strength,
					-(heights[down] - heights[up]) * normal_strength,
					1.0
				).normalized()
				normal_image.set_pixel(x, y, Color(normal.x * 0.5 + 0.5, normal.y * 0.5 + 0.5, normal.z * 0.5 + 0.5, 1.0))
		albedo_image.generate_mipmaps()
		normal_image.generate_mipmaps()
		roughness_image.generate_mipmaps()
		pbr_texture_sets[material_name] = {
			"albedo": ImageTexture.create_from_image(albedo_image),
			"normal": ImageTexture.create_from_image(normal_image),
			"roughness": ImageTexture.create_from_image(roughness_image)
		}

func _make_procedural_surface_material(color: Color, detail_scale: float, roughness: float, metallic: float, grain_amount: float, texture_set: String) -> ShaderMaterial:
	var surface_shader := load("res://assets/shaders/yemeni_surface.gdshader") as Shader
	var textures: Dictionary = pbr_texture_sets.get(texture_set, {})
	if surface_shader == null or textures.is_empty():
		push_error("Missing procedural PBR shader or texture set: " + texture_set)
		return null
	var material := ShaderMaterial.new()
	material.shader = surface_shader
	material.set_shader_parameter("base_color", color)
	material.set_shader_parameter("detail_scale", detail_scale)
	material.set_shader_parameter("surface_roughness", roughness)
	var tuned_metallic := metallic
	match texture_set:
		"wood":
			tuned_metallic = minf(metallic, 0.08)
		"clay":
			tuned_metallic = 0.0
		"brass":
			tuned_metallic = maxf(metallic, 0.82)
	material.set_shader_parameter("surface_metallic", tuned_metallic)
	material.set_shader_parameter("grain_amount", grain_amount)
	material.set_shader_parameter("detail_strength", 0.12)
	material.set_shader_parameter("albedo_texture", textures["albedo"])
	material.set_shader_parameter("normal_texture", textures["normal"])
	material.set_shader_parameter("roughness_texture", textures["roughness"])
	return material

func _apply_procedural_pbr(instance: MeshInstance3D, palette: Array[Color], detail_scale: float, roughness: float, metallic: float, grain_amount: float, texture_sets: Array) -> void:
	if instance.mesh == null or palette.is_empty() or texture_sets.is_empty():
		return
	for surface_index in range(instance.mesh.get_surface_count()):
		var color := palette[surface_index % palette.size()]
		var texture_set := str(texture_sets[surface_index % texture_sets.size()])
		var material := _make_procedural_surface_material(color, detail_scale, roughness, metallic, grain_amount, texture_set)
		if material != null:
			instance.set_surface_override_material(surface_index, material)

func _build_target() -> void:
	target_root = Node3D.new()
	target_root.name = "RotatingTarget"
	target_root.position = Vector3(0.0, 0.0, 0.0)
	add_child(target_root)

	_add_cylinder(target_root, TARGET_RADIUS + 0.16, 0.22, Color("#b9874c"), Vector3(0, 0, -0.12), true)
	_add_cylinder(target_root, TARGET_RADIUS + 0.08, 0.23, Color("#56352d"), Vector3(0, 0, 0.0), true)
	_add_cylinder(target_root, TARGET_RADIUS, 0.24, Color("#9b6041"), Vector3(0, 0, 0.10), true)
	_add_cylinder(target_root, TARGET_RADIUS - 0.17, 0.25, Color("#704332"), Vector3(0, 0, 0.20), true)
	_add_cylinder(target_root, 0.24, 0.27, Color("#e0b66d"), Vector3(0, 0, 0.30), true)
	_add_cylinder(target_root, 0.12, 0.28, Color("#62392d"), Vector3(0, 0, 0.34), true)

	# Imported low-poly carved inlay: separate mesh asset with wood, dark and brass material groups.
	var inlay_mesh := load("res://assets/models/yemeni_target_inlay.obj") as Mesh
	if inlay_mesh != null:
		var inlay := MeshInstance3D.new()
		inlay.name = "YemeniCarvedFaceInlay"
		inlay.mesh = inlay_mesh
		inlay.position.z = 0.315
		var inlay_palette: Array[Color] = [
			Color("#98613f"),
			Color("#38251f"),
			Color("#d2a45f")
		]
		_apply_procedural_pbr(inlay, inlay_palette, 3.2, 0.66, 0.12, 0.48, ["wood", "clay", "brass"])
		target_root.add_child(inlay)

	for i in range(12):
		var angle := TAU * float(i) / 12.0
		var stud := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.035
		sphere.height = 0.07
		stud.mesh = sphere
		stud.position = Vector3(cos(angle) * (TARGET_RADIUS + 0.09), sin(angle) * (TARGET_RADIUS + 0.09), 0.18)
		stud.material_override = _material(Color("#f2d18f"), 0.65, 0.28)
		target_root.add_child(stud)

	boss_ring = MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = TARGET_RADIUS + 0.22
	ring_mesh.outer_radius = TARGET_RADIUS + 0.29
	ring_mesh.rings = 8
	ring_mesh.ring_segments = 64
	boss_ring.mesh = ring_mesh
	boss_ring.rotation_degrees = Vector3.ZERO
	boss_ring.position.z = 0.34
	boss_ring.material_override = _material(Color("#e5a65c"), 0.72, 0.24)
	boss_ring.visible = false
	target_root.add_child(boss_ring)

func _add_cylinder(parent: Node3D, radius: float, height: float, color: Color, pos: Vector3, bevel: bool) -> void:
	var item := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 48
	mesh.rings = 2
	item.mesh = mesh
	item.rotation_degrees.x = 90.0
	item.position = pos
	item.material_override = _material(color, 0.28 if bevel else 0.55, 0.62)
	parent.add_child(item)

func _make_knife() -> Node3D:
	var root := Node3D.new()
	# Prefer the authored multi-material OBJ asset; keep the old primitive model as a safe fallback.
	var imported_mesh := load("res://assets/models/yemeni_knife.obj") as Mesh
	if imported_mesh != null:
		var authored_knife := MeshInstance3D.new()
		authored_knife.name = "YemeniKnifeAsset"
		authored_knife.mesh = imported_mesh
		var blade_color := Color("#dce5e5")
		var handle_color := Color("#70402f")
		var gem_color := Color("#247f79")
		match skin_index:
			1:
				blade_color = Color("#9de4df")
				handle_color = Color("#245d5a")
				gem_color = Color("#b8fff0")
			2:
				blade_color = Color("#f0a1a1")
				handle_color = Color("#6c2937")
				gem_color = Color("#ffd0bd")
			3:
				blade_color = Color("#b9df9e")
				handle_color = Color("#31563b")
				gem_color = Color("#efffc0")
		# OBJ material order: steel, engraving, gold, grip, wrap, gem.
		if imported_mesh.get_surface_count() > 0:
			authored_knife.set_surface_override_material(0, _material(blade_color, 0.82, 0.2))
		if imported_mesh.get_surface_count() > 3:
			authored_knife.set_surface_override_material(3, _material(handle_color, 0.18, 0.7))
		if imported_mesh.get_surface_count() > 5:
			authored_knife.set_surface_override_material(5, _material(gem_color, 0.5, 0.22))
		root.add_child(authored_knife)
		return root

	var blade := MeshInstance3D.new()
	var blade_mesh := BoxMesh.new()
	blade_mesh.size = Vector3(0.13, 0.82, 0.075)
	blade.mesh = blade_mesh
	blade.position.y = 0.22
	var blade_color := Color("#dce5e5")
	var tip_color := Color("#f1e5c8")
	var handle_color := Color("#70402f")
	var pommel_color := Color("#d7ad67")
	match skin_index:
		1:
			blade_color = Color("#9de4df")
			tip_color = Color("#d8fff0")
			handle_color = Color("#245d5a")
			pommel_color = Color("#e6c27d")
		2:
			blade_color = Color("#f0a1a1")
			tip_color = Color("#ffe0c8")
			handle_color = Color("#6c2937")
			pommel_color = Color("#f1c47c")
		3:
			blade_color = Color("#b9df9e")
			tip_color = Color("#f0f4c2")
			handle_color = Color("#31563b")
			pommel_color = Color("#d8bd72")
	blade.material_override = _material(blade_color, 0.82, 0.2)
	root.add_child(blade)
	var tip := MeshInstance3D.new()
	var tip_mesh := PrismMesh.new()
	tip_mesh.size = Vector3(0.13, 0.22, 0.075)
	tip.mesh = tip_mesh
	tip.position.y = 0.70
	tip.material_override = _material(tip_color, 0.75, 0.25)
	root.add_child(tip)
	var handle := MeshInstance3D.new()
	var handle_mesh := CylinderMesh.new()
	handle_mesh.top_radius = 0.075
	handle_mesh.bottom_radius = 0.085
	handle_mesh.height = 0.48
	handle.mesh = handle_mesh
	handle.position.y = -0.40
	handle.material_override = _material(handle_color, 0.18, 0.7)
	root.add_child(handle)
	var pommel := MeshInstance3D.new()
	var pommel_mesh := SphereMesh.new()
	pommel_mesh.radius = 0.10
	pommel_mesh.height = 0.12
	pommel.mesh = pommel_mesh
	pommel.position.y = -0.66
	pommel.material_override = _material(pommel_color, 0.72, 0.28)
	root.add_child(pommel)
	return root

func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = clampf(metallic, 0.0, 1.0)
	material.roughness = clampf(roughness, 0.08, 1.0)
	material.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	material.metallic_specular = 0.55
	# Subtle varnish response for non-metallic timber, leather, and masonry.
	if metallic < 0.4 and roughness < 0.9:
		material.clearcoat_enabled = true
		material.clearcoat = 0.18
		material.clearcoat_roughness = 0.42
	return material

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := ColorRect.new()
	panel.color = Color(0.035, 0.055, 0.065, 0.76)
	panel.position = Vector2(20, 24)
	panel.size = Vector2(680, 150)
	layer.add_child(panel)
	hud = Label.new()
	hud.position = Vector2(150, 34)
	hud.size = Vector2(470, 55)
	hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.text_direction = Control.TEXT_DIRECTION_RTL
	hud.add_theme_font_size_override("font_size", 27)
	hud.add_theme_color_override("font_color", Color("#f0cd8b"))
	layer.add_child(hud)
	subhud = Label.new()
	subhud.position = Vector2(38, 88)
	subhud.size = Vector2(640, 42)
	subhud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subhud.text_direction = Control.TEXT_DIRECTION_RTL
	subhud.add_theme_font_size_override("font_size", 20)
	subhud.add_theme_color_override("font_color", Color("#fff0cf"))
	layer.add_child(subhud)
	status_label = Label.new()
	status_label.position = Vector2(40, 900)
	status_label.size = Vector2(640, 170)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.text_direction = Control.TEXT_DIRECTION_RTL
	status_label.add_theme_font_size_override("font_size", 28)
	status_label.add_theme_color_override("font_color", Color("#ffe1a8"))
	layer.add_child(status_label)
	mute_label = Label.new()
	mute_label.position = Vector2(20, 34)
	mute_label.size = Vector2(54, 55)
	mute_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mute_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mute_label.add_theme_font_size_override("font_size", 27)
	mute_label.add_theme_color_override("font_color", Color("#f0cd8b"))
	layer.add_child(mute_label)
	vibration_label = Label.new()
	vibration_label.position = Vector2(86, 34)
	vibration_label.size = Vector2(54, 55)
	vibration_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vibration_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vibration_label.add_theme_font_size_override("font_size", 27)
	vibration_label.add_theme_color_override("font_color", Color("#f0cd8b"))
	layer.add_child(vibration_label)
	pause_label = Label.new()
	pause_label.position = Vector2(625, 34)
	pause_label.size = Vector2(54, 55)
	pause_label.text = "Ⅱ"
	pause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pause_label.add_theme_font_size_override("font_size", 30)
	pause_label.add_theme_color_override("font_color", Color("#f0cd8b"))
	layer.add_child(pause_label)
	skin_label = Label.new()
	skin_label.position = Vector2(28, 1160)
	skin_label.size = Vector2(220, 82)
	skin_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	skin_label.text_direction = Control.TEXT_DIRECTION_RTL
	skin_label.add_theme_font_size_override("font_size", 18)
	skin_label.add_theme_color_override("font_color", Color("#f0cd8b"))
	layer.add_child(skin_label)

func _update_hud() -> void:
	if hud == null:
		return
	if pause_label != null:
		pause_label.text = "▶" if mode == Mode.PAUSED else "Ⅱ"
	if mute_label != null:
		mute_label.text = "×" if audio_muted else "♫"
	if vibration_label != null:
		vibration_label.text = "⌁" if vibration_enabled else "·"
	if skin_label != null:
		skin_label.text = "المظهر %d/%d\nالمس للتبديل" % [skin_index + 1, _unlocked_skin_count()]
	hud.text = "نَصْلُ اليَمَن  •  المرحلة %d" % stage
	subhud.text = "النقاط %d     الأفضل %d     الأنصال %d" % [score, best_score, knives_left]
	if stage % 5 == 0 and boss_health > 0:
		subhud.text += "     طاقة الزعيم %d/4" % boss_health
	match mode:
		Mode.READY:
			status_label.text = "المس لبدء التحدي\nأطلق النصل وتجنب الأنصال المغروسة"
		Mode.PLAYING:
			status_label.text = "المس للرمي"
		Mode.CLEAR:
			status_label.text = "أحسنت! اجتزت المرحلة\nالمس للمتابعة"
		Mode.FAILED:
			status_label.text = "انتهت الجولة\nالمس لإعادة المحاولة"
		Mode.PAUSED:
			status_label.text = "اللعبة متوقفة\nاضغط متابعة أو Escape"

func _build_orchestral_music() -> AudioStreamWAV:
	# Original synthesized cinematic bed: sustained strings, low brass, plucked accents and soft timpani.
	const sample_rate := 22050
	const duration := 8.0
	var sample_count := int(sample_rate * duration)
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	var chords := [
		[146.83, 174.61, 220.0],
		[116.54, 146.83, 233.08],
		[130.81, 164.81, 196.0],
		[110.0, 138.59, 164.81]
	]
	var melody := [293.66, 349.23, 440.0, 392.0, 349.23, 293.66, 261.63, 293.66, 329.63, 392.0, 349.23, 329.63, 293.66, 261.63, 220.0, 293.66]
	for i in range(sample_count):
		var t := float(i) / float(sample_rate)
		var chord_index := mini(3, int(t / 2.0))
		var vibrato := sin(TAU * 5.0 * t) * 0.018
		var strings := 0.0
		for frequency in chords[chord_index]:
			var phase := TAU * float(frequency) * t + vibrato
			strings += sin(phase) * 0.040 + sin(phase * 2.0) * 0.010 + sin(phase * 3.0) * 0.003
		var bass_frequency: float = float(chords[chord_index][0]) * 0.5
		var brass_phase := TAU * bass_frequency * t
		var brass := sin(brass_phase) * 0.055 + sin(brass_phase * 2.0) * 0.014
		var melody_index := posmod(int(t / 0.5), melody.size())
		var melody_frequency: float = melody[melody_index]
		var melody_age := fposmod(t, 0.5)
		var pluck_envelope := exp(-melody_age * 5.5) * minf(1.0, melody_age * 45.0)
		var pluck := sin(TAU * melody_frequency * t) * pluck_envelope * 0.018
		var beat_age := fposmod(t, 2.0)
		var timpani_envelope := exp(-beat_age * 3.2) * minf(1.0, beat_age * 35.0)
		var timpani := sin(TAU * (58.0 + 24.0 * exp(-beat_age * 2.0)) * t) * timpani_envelope * 0.045
		var segment_fade := minf(1.0, fposmod(t, 2.0) / 0.18)
		var sample := (strings + brass + pluck + timpani) * (0.78 + segment_fade * 0.22)
		sample = clampf(sample, -0.85, 0.85)
		pcm.encode_s16(i * 2, int(sample * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = sample_count
	stream.data = pcm
	return stream

func _start_music() -> void:
	if audio_muted:
		return
	if music_player == null:
		music_player = AudioStreamPlayer.new()
		music_player.name = "OriginalOrchestralMusic"
		music_player.volume_db = -13.0
		music_player.stream = _build_orchestral_music()
		add_child(music_player)
	if DisplayServer.get_name() != "headless" and not music_player.playing:
		music_player.play()

func _play_tone(frequency: float, duration: float) -> void:
	# Cache synthesized cues so repeated throws do not allocate PCM buffers every time.
	if audio_muted:
		return
	if sfx_player == null:
		sfx_player = AudioStreamPlayer.new()
		add_child(sfx_player)
	var cache_key := "%d_%.3f" % [int(frequency), duration]
	if not sfx_cache.has(cache_key):
		var rate := 11025
		var count := maxi(1, int(rate * duration))
		var bytes := PackedByteArray()
		bytes.resize(count * 2)
		for i in range(count):
			var t := float(i) / rate
			var value := sin(TAU * frequency * t) * (1.0 - float(i) / count) * 0.12
			bytes.encode_s16(i * 2, int(value * 32767.0))
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = rate
		wav.data = bytes
		sfx_cache[cache_key] = wav
	sfx_player.stream = sfx_cache[cache_key]
	sfx_player.play()

func _load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://yemen_knife_progress.cfg") == OK:
		best_score = int(cfg.get_value("progress", "best_score", 0))
		skin_index = int(cfg.get_value("progress", "skin_index", 0))
		audio_muted = bool(cfg.get_value("progress", "audio_muted", false))
		vibration_enabled = bool(cfg.get_value("progress", "vibration_enabled", true))
	skin_index = clampi(skin_index, 0, _unlocked_skin_count() - 1)

func _save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "best_score", best_score)
	cfg.set_value("progress", "skin_index", skin_index)
	cfg.set_value("progress", "audio_muted", audio_muted)
	cfg.set_value("progress", "vibration_enabled", vibration_enabled)
	cfg.save("user://yemen_knife_progress.cfg")
