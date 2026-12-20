extends Node2D
## Yemen Knife Hit — portrait arcade prototype for Godot 4.
## All gameplay state is kept here so the first playable build has no external dependencies.

const VIEW_SIZE := Vector2(720.0, 1280.0)
const CENTER := Vector2(360.0, 470.0)
const BASE_RADIUS := 108.0
const KNIFE_START_Y := 1050.0
const KNIFE_SPEED := 1500.0
const KNIFE_FLIGHT_DURATION := 0.28
const MAX_SIMULATION_DELTA := 0.05
const KNIVES_PER_STAGE := 8
const SAVE_PATH := "user://yemen_knife_progress.cfg"
const GOLD := Color("#e8bd72")
const CREAM := Color("#fff0cf")
const INK := Color("#101923")
const RED := Color("#8f4334")
const PALETTE := [
	{"blade": Color("#e4edf0"), "handle": Color("#7b392a")},
	{"blade": Color("#f3d27e"), "handle": Color("#284d45")},
	{"blade": Color("#c7d8ed"), "handle": Color("#573f70")},
	{"blade": Color("#f0a66d"), "handle": Color("#343b54")}
]

enum GameState { READY, PLAYING, LEVEL_CLEAR, GAME_OVER, PAUSED }

var state: GameState = GameState.READY
var target_angle := 0.0
var target_speed := 0.72
var spin_direction := 1.0
var target_radius := BASE_RADIUS
var knives_left := KNIVES_PER_STAGE
var stage := 1
var score := 0
var best_score := 0
var planted_angles: Array[float] = []
var knife_flying := false
var knife_y := KNIFE_START_Y
var flight_elapsed := 0.0
var impact_flash := 0.0
var shake_time := 0.0
var elapsed := 0.0
var skin_index := 0
var last_hit_success := false
var impact_particles: Array[Dictionary] = []
var ambience_player: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []
var sfx_streams: Dictionary = {}
var sfx_player_cursor := 0
var boss_hits_left := 0
var audio_muted := false

func _ready() -> void:
	_load_progress()
	_setup_orchestral_ambience()
	_setup_sound_effects()
	queue_redraw()

func _process(delta: float) -> void:
	# Clamp unusually large frame deltas (for example after app resume) to avoid visual jumps.
	var frame_delta := minf(delta, MAX_SIMULATION_DELTA)
	if state != GameState.PAUSED:
		elapsed += frame_delta
		if impact_flash > 0.0:
			impact_flash = maxf(0.0, impact_flash - frame_delta * 2.8)
		if shake_time > 0.0:
			shake_time = maxf(0.0, shake_time - frame_delta)
		_update_impact_particles(frame_delta)
	if state == GameState.PLAYING:
		var speed_factor := 1.0 + (0.16 * sin(elapsed * 2.4) if stage % 5 == 0 else 0.0)
		target_angle = fposmod(target_angle + target_speed * speed_factor * spin_direction * frame_delta, TAU)
		if knife_flying:
			flight_elapsed = minf(KNIFE_FLIGHT_DURATION, flight_elapsed + frame_delta)
			var flight_progress := clampf(flight_elapsed / KNIFE_FLIGHT_DURATION, 0.0, 1.0)
			var eased_progress := 1.0 - pow(1.0 - flight_progress, 3.0)
			knife_y = lerpf(KNIFE_START_Y, CENTER.y + target_radius + 22.0, eased_progress)
			if flight_progress >= 1.0:
				_resolve_impact()
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_handle_primary_action(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_primary_action(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if state == GameState.PLAYING:
				state = GameState.PAUSED
				if ambience_player != null:
					ambience_player.stream_paused = true
			elif state == GameState.PAUSED:
				state = GameState.PLAYING
				if ambience_player != null:
					ambience_player.stream_paused = false
		elif event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			_handle_primary_action()

func _handle_primary_action(input_position: Vector2 = Vector2(-1, -1)) -> void:
	if input_position.x >= 0.0:
		if input_position.x < 95.0 and input_position.y < 150.0:
			audio_muted = not audio_muted
			if ambience_player != null:
				ambience_player.volume_db = -80.0 if audio_muted else -19.0
			for player in sfx_players:
				player.volume_db = -80.0 if audio_muted else -2.0
			return
		if input_position.x > 625.0 and input_position.y < 150.0:
			if state == GameState.PLAYING:
				state = GameState.PAUSED
				if ambience_player != null:
					ambience_player.stream_paused = true
			elif state == GameState.PAUSED:
				state = GameState.PLAYING
				if ambience_player != null:
					ambience_player.stream_paused = false
			return
		if input_position.x < 175.0 and input_position.y > 1110.0:
			_cycle_skin()
			return
	match state:
		GameState.READY:
			state = GameState.PLAYING
			_throw_knife()
		GameState.PLAYING:
			if not knife_flying:
				_throw_knife()
		GameState.LEVEL_CLEAR:
			_start_next_stage()
		GameState.GAME_OVER:
			_restart_run()
		GameState.PAUSED:
			state = GameState.PLAYING
			if ambience_player != null:
				ambience_player.stream_paused = false

func _throw_knife() -> void:
	if knife_flying or state != GameState.PLAYING:
		return
	knife_flying = true
	flight_elapsed = 0.0
	knife_y = KNIFE_START_Y
	_play_sfx("throw")

func _resolve_impact() -> void:
	knife_flying = false
	var hit_angle := fposmod(PI * 0.5 - target_angle, TAU)
	for existing_angle in planted_angles:
		if _angle_distance(existing_angle, hit_angle) < 0.235:
			last_hit_success = false
			state = GameState.GAME_OVER
			shake_time = 0.28
			impact_flash = 1.0
			_spawn_impact_particles(CENTER, 30, Color("#ef8a5b"))
			_play_sfx("fail")
			return
	planted_angles.append(hit_angle)
	knives_left -= 1
	score += 10 * stage
	best_score = maxi(best_score, score)
	_save_progress()
	impact_flash = 0.75
	last_hit_success = true
	var impact_position := CENTER + Vector2.from_angle(hit_angle + target_angle) * target_radius
	_spawn_impact_particles(impact_position, 18, Color("#f3cf8a"))
	_play_sfx("hit")
	if stage % 5 == 0:
		boss_hits_left -= 1
		if boss_hits_left <= 0:
			score += 100 * stage
			_complete_stage()
	elif knives_left <= 0:
		_complete_stage()

func _complete_stage() -> void:
	state = GameState.LEVEL_CLEAR
	best_score = maxi(best_score, score)
	_play_sfx("clear")
	_save_progress()

func _cycle_skin() -> void:
	var unlocked_count := 1
	if best_score >= 100:
		unlocked_count = 2
	if best_score >= 300:
		unlocked_count = 3
	if best_score >= 600:
		unlocked_count = 4
	skin_index = (skin_index + 1) % unlocked_count
	_save_progress()
	_play_sfx("stage")

func _angle_distance(a: float, b: float) -> float:
	return absf(wrapf(a - b, -PI, PI))

func _start_next_stage() -> void:
	_play_sfx("stage")
	stage += 1
	knives_left = KNIVES_PER_STAGE + mini(4, int((stage - 1) / 4))
	boss_hits_left = 4 if stage % 5 == 0 else 0
	planted_angles.clear()
	knife_flying = false
	target_angle = 0.0
	spin_direction = -1.0 if stage % 2 == 0 else 1.0
	target_speed = minf(2.15, 0.72 + float(stage - 1) * 0.085)
	target_radius = BASE_RADIUS + (10.0 if stage % 5 == 0 else 0.0)
	state = GameState.PLAYING
	_save_progress()

func _restart_run() -> void:
	stage = 1
	score = 0
	knives_left = KNIVES_PER_STAGE
	boss_hits_left = 0
	planted_angles.clear()
	knife_flying = false
	target_angle = 0.0
	target_speed = 0.72
	target_radius = BASE_RADIUS
	spin_direction = 1.0
	state = GameState.READY

func _load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		best_score = int(config.get_value("progress", "best_score", 0))
		skin_index = int(config.get_value("progress", "skin_index", 0)) % PALETTE.size()

func _save_progress() -> void:
	var config := ConfigFile.new()
	config.set_value("progress", "best_score", best_score)
	config.set_value("progress", "skin_index", skin_index)
	config.save(SAVE_PATH)

func _draw() -> void:
	var shake_offset := Vector2.ZERO
	if shake_time > 0.0:
		shake_offset = Vector2(sin(elapsed * 91.0), cos(elapsed * 77.0)) * shake_time * 15.0
	draw_set_transform(shake_offset, 0.0, Vector2.ONE)
	_draw_backdrop()
	_draw_header()
	var target_pulse_progress := 0.75 - impact_flash
	var target_pulse := sin(target_pulse_progress * PI * 3.0) * exp(-target_pulse_progress * 4.0) * 0.045 if impact_flash > 0.0 else 0.0
	var target_scale := 1.0 + target_pulse
	draw_set_transform(shake_offset + CENTER * (1.0 - target_scale), 0.0, Vector2.ONE * target_scale)
	_draw_target()
	draw_set_transform(shake_offset, 0.0, Vector2.ONE)
	_draw_impact_particles()
	_draw_knife_row()
	_draw_bottom_hint()
	if state == GameState.READY:
		_draw_overlay("استعد للتحدي", "المس الشاشة لرمي أول نصل", "ابدأ")
	elif state == GameState.LEVEL_CLEAR:
		_draw_overlay("أحسنت!", "اجتزت المرحلة  •  %d نقطة" % score, "المرحلة التالية")
	elif state == GameState.GAME_OVER:
		_draw_overlay("انتهت الجولة", "نتيجتك %d   •   أفضل نتيجة %d" % [score, best_score], "حاول مجدداً")
	elif state == GameState.PAUSED:
		_draw_overlay("اللعبة متوقفة", "استرح قليلاً ثم أكمل التحدي", "متابعة")
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_atmospheric_lighting() -> void:
	# Layered warm/cool light pools create a stylized, cinematic Yemeni dusk.
	for layer in range(7):
		var radius := 105.0 + float(layer) * 34.0
		var alpha := 0.035 - float(layer) * 0.004
		draw_circle(Vector2(570, 300), radius, Color(1.0, 0.66, 0.34, alpha))
	for layer in range(5):
		var radius := 90.0 + float(layer) * 42.0
		draw_circle(Vector2(110, 870), radius, Color(0.22, 0.48, 0.53, 0.018))

func _spawn_impact_particles(origin: Vector2, amount: int, tint: Color) -> void:
	for index in range(amount):
		var angle := randf_range(0.0, TAU)
		var speed := randf_range(95.0, 510.0)
		var particle := {
			"position": origin,
			"velocity": Vector2.from_angle(angle) * speed,
			"life": randf_range(0.24, 0.62),
			"max_life": 0.62,
			"color": tint.lerp(GOLD, randf() * 0.65),
			"size": randf_range(2.0, 5.5)
		}
		impact_particles.append(particle)
	while impact_particles.size() > 72:
		impact_particles.pop_front()

func _update_impact_particles(delta: float) -> void:
	for index in range(impact_particles.size() - 1, -1, -1):
		var particle: Dictionary = impact_particles[index]
		var life := float(particle["life"]) - delta
		if life <= 0.0:
			impact_particles.remove_at(index)
			continue
		var velocity: Vector2 = particle["velocity"]
		velocity.y += 420.0 * delta
		particle["velocity"] = velocity
		var particle_position: Vector2 = particle["position"]
		particle["position"] = particle_position + velocity * delta
		particle["life"] = life
		impact_particles[index] = particle

func _draw_impact_particles() -> void:
	for particle in impact_particles:
		var life_ratio := clampf(float(particle["life"]) / float(particle["max_life"]), 0.0, 1.0)
		var color: Color = particle["color"]
		color.a *= life_ratio
		var position: Vector2 = particle["position"]
		var size := float(particle["size"]) * (0.55 + life_ratio * 0.65)
		draw_circle(position, size, color)
		var velocity: Vector2 = particle["velocity"]
		draw_line(position, position - velocity.normalized() * size * 3.2, Color(color, color.a * 0.55), maxf(1.0, size * 0.55))

func _setup_orchestral_ambience() -> void:
	# Procedural orchestral-inspired ambient bed; no external copyrighted recording.
	ambience_player = AudioStreamPlayer.new()
	ambience_player.name = "OrchestralAmbience"
	ambience_player.volume_db = -19.0
	add_child(ambience_player)
	ambience_player.stream = _build_ambient_score()
	ambience_player.play()

func _setup_sound_effects() -> void:
	# Short original synthesized cues; a small player pool allows overlapping feedback.
	var sound_specs := {
		"throw": [720.0, 260.0, 0.16, 0.42, 0.10],
		"hit": [980.0, 520.0, 0.22, 0.48, 0.16],
		"fail": [190.0, 72.0, 0.48, 0.52, 0.24],
		"clear": [520.0, 1040.0, 0.62, 0.38, 0.04],
		"stage": [390.0, 780.0, 0.30, 0.28, 0.02]
	}
	for sound_name in sound_specs:
		var spec: Array = sound_specs[sound_name]
		sfx_streams[sound_name] = _build_sfx(float(spec[0]), float(spec[1]), float(spec[2]), float(spec[3]), float(spec[4]))
	for player_index in range(4):
		var player := AudioStreamPlayer.new()
		player.name = "SFXPlayer%d" % player_index
		player.volume_db = -2.0
		add_child(player)
		sfx_players.append(player)

func _play_sfx(sound_name: String) -> void:
	if not sfx_streams.has(sound_name) or sfx_players.is_empty():
		return
	var player: AudioStreamPlayer = sfx_players[sfx_player_cursor]
	sfx_player_cursor = (sfx_player_cursor + 1) % sfx_players.size()
	player.stop()
	player.stream = sfx_streams[sound_name]
	player.play()

func _build_sfx(start_frequency: float, end_frequency: float, duration: float, volume: float, noise_mix: float) -> AudioStreamWAV:
	const SAMPLE_RATE := 22050
	var sample_count := maxi(1, int(SAMPLE_RATE * duration))
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	for sample_index in range(sample_count):
		var t := float(sample_index) / SAMPLE_RATE
		var progress := float(sample_index) / float(sample_count)
		var phase := TAU * (start_frequency * t + (end_frequency - start_frequency) * t * t / (2.0 * duration))
		var tone := sin(phase) * 0.78 + sin(phase * 2.01) * 0.18 + sin(phase * 3.97) * 0.07
		var attack := minf(1.0, t / 0.006)
		var decay := pow(1.0 - progress, 1.65)
		var noise := randf_range(-1.0, 1.0) * noise_mix * decay
		var sample_value := clampf((tone + noise) * attack * decay * volume, -0.95, 0.95)
		pcm.encode_s16(sample_index * 2, int(sample_value * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = pcm
	stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return stream

func _build_ambient_score() -> AudioStreamWAV:
	const SAMPLE_RATE := 22050
	const CHORD_SECONDS := 1.5
	var chord_notes := [
		[110.0, 164.81, 220.0, 329.63],
		[87.31, 130.81, 174.61, 261.63],
		[98.0, 146.83, 196.0, 293.66],
		[73.42, 110.0, 146.83, 220.0]
	]
	var samples_per_chord := int(SAMPLE_RATE * CHORD_SECONDS)
	var sample_count := samples_per_chord * chord_notes.size()
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	for sample_index in range(sample_count):
		var chord_index := mini(int(sample_index / samples_per_chord), chord_notes.size() - 1)
		var local_time := float(sample_index % samples_per_chord) / SAMPLE_RATE
		var time_seconds := float(sample_index) / SAMPLE_RATE
		var envelope := minf(1.0, local_time / 0.32) * minf(1.0, (CHORD_SECONDS - local_time) / 0.28)
		var mix := 0.0
		for voice_index in range(4):
			var frequency: float = chord_notes[chord_index][voice_index]
			var phase := TAU * frequency * time_seconds
			mix += sin(phase) * 0.115
			mix += sin(phase * 2.0 + 0.3) * 0.025
		mix *= envelope * (0.82 + 0.18 * sin(TAU * 0.22 * time_seconds))
		var value := int(clampf(mix, -0.95, 0.95) * 32767.0)
		pcm.encode_s16(sample_index * 2, value)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = pcm
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = sample_count
	return stream

func _draw_backdrop() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW_SIZE), INK)
	# Warm dusk glow and distant Yemeni mountain silhouettes.
	draw_circle(Vector2(570, 300), 210, Color("#25333a"))
	draw_circle(Vector2(570, 300), 150, Color("#2d3b3e"))
	_draw_atmospheric_lighting()
	var far_mountains := PackedVector2Array([
		Vector2(0, 610), Vector2(115, 470), Vector2(220, 585), Vector2(350, 440),
		Vector2(490, 590), Vector2(610, 455), Vector2(720, 560), Vector2(720, 1280), Vector2(0, 1280)
	])
	draw_colored_polygon(far_mountains, Color("#192a31"))
	var near_mountains := PackedVector2Array([
		Vector2(0, 720), Vector2(130, 600), Vector2(270, 700), Vector2(430, 575),
		Vector2(570, 700), Vector2(720, 610), Vector2(720, 1280), Vector2(0, 1280)
	])
	draw_colored_polygon(near_mountains, Color("#14232b"))
	_draw_yemeni_skyline()
	_draw_hanging_lanterns()
	# Subtle geometric border inspired by traditional Yemeni ornament.
	for x in range(18, 720, 48):
		draw_line(Vector2(x, 18), Vector2(x + 22, 38), Color(GOLD, 0.34), 2.0)
		draw_line(Vector2(x + 22, 38), Vector2(x + 44, 18), Color(GOLD, 0.34), 2.0)
		draw_line(Vector2(x, 1260), Vector2(x + 22, 1240), Color(GOLD, 0.24), 2.0)
		draw_line(Vector2(x + 22, 1240), Vector2(x + 44, 1260), Color(GOLD, 0.24), 2.0)

func _draw_header() -> void:
	_draw_centered("نَصْلُ اليَمَن", 76, 42, GOLD)
	_draw_centered("Y E M E N   K N I F E   H I T", 112, 15, Color("#c4a779"))
	_draw_centered("المرحلة %d%s" % [stage, "  •  تحدي الزعيم" if stage % 5 == 0 else ""], 178, 24, CREAM)
	_draw_centered("النقاط  %d" % score, 218, 20, GOLD)
	_draw_centered("أفضل نتيجة  %d" % best_score, 248, 15, Color("#b8b0a0"))
	if stage % 5 == 0:
		_draw_centered("طاقة الزعيم  %d / 4" % boss_hits_left, 282, 17, Color("#efaa68"))
	draw_round_rect(Rect2(28, 48, 54, 54), 14, Color("#b27b45", 0.9))
	_draw_centered("×" if audio_muted else "♪", 88, 25, Color("#1c2527"))
	if state == GameState.PLAYING:
		draw_round_rect(Rect2(638, 48, 54, 54), 14, Color("#b27b45", 0.9))
		_draw_centered("Ⅱ", 88, 25, Color("#1c2527"))

func _draw_target() -> void:
	# Ground shadow, layered timber target and ornamental inlay.
	draw_ellipse(CENTER + Vector2(0, 18), Vector2(target_radius + 30, 24), Color(0, 0, 0, 0.22))
	draw_circle(CENTER, target_radius + 22, Color("#b58a50"))
	draw_circle(CENTER, target_radius + 15, Color("#e2bd78"))
	draw_circle(CENTER, target_radius + 7, Color("#653b2d"))
	draw_circle(CENTER, target_radius, Color("#9a5b3c"))
	draw_circle(CENTER, target_radius - 12, Color("#75412f"))
	draw_circle(CENTER, target_radius - 19, Color("#b9784b"))
	# Carved timber grain and brass studs.
	for grain in range(7):
		var gy := -float(target_radius - 28) + float(grain) * float(target_radius - 22) / 3.0
		var half_width := sqrt(maxf(0.0, pow(target_radius - 25.0, 2.0) - pow(gy, 2.0)))
		draw_line(CENTER + Vector2(-half_width, gy), CENTER + Vector2(half_width, gy), Color("#542f28", 0.16), 2.0)
	for stud in range(12):
		var stud_angle := TAU * float(stud) / 12.0
		var p := CENTER + Vector2.from_angle(stud_angle) * (target_radius + 14.0)
		draw_circle(p, 3.5, Color("#f1d18d"))
		draw_circle(p, 1.4, Color("#8d633d"))
	for i in range(16):
		var a := target_angle + TAU * float(i) / 16.0
		var inner := CENTER + Vector2.from_angle(a) * (target_radius - 17)
		var outer := CENTER + Vector2.from_angle(a) * (target_radius + 9)
		draw_line(inner, outer, Color("#e4bd7a", 0.75), 3.0)
	draw_circle(CENTER, 28, Color("#e8bd72"))
	draw_circle(CENTER, 17, Color("#71412f"))
	draw_circle(CENTER, 7, Color("#f6d89c"))
	if impact_flash > 0.0:
		draw_arc(CENTER, target_radius + 35.0 + (1.0 - impact_flash) * 34.0, 0.0, TAU, 64, Color(1.0, 0.78, 0.43, impact_flash * 0.22), 5.0, true)
	if stage % 5 == 0:
		draw_arc(CENTER, target_radius + 29, 0.0, TAU, 72, Color("#e9a65f", 0.8), 4.0, true)
		for shield_index in range(4):
			var shield_angle := target_angle + TAU * float(shield_index) / 4.0
			draw_arc(CENTER, target_radius + 35.0, shield_angle + 0.12, shield_angle + 1.18, 18, Color("#e6a45b", 0.72), 7.0, true)
		_draw_boss_crown()
	for angle in planted_angles:
		var radial_angle := angle + target_angle
		var position := CENTER + Vector2.from_angle(radial_angle) * (target_radius + 4)
		_draw_knife(position, radial_angle - PI * 0.5, false)
	if knife_flying:
		_draw_knife(Vector2(360, knife_y), 0.0, true)
	elif state == GameState.READY or state == GameState.PLAYING:
		_draw_knife(Vector2(360, KNIFE_START_Y), 0.0, true)

func _draw_knife(position: Vector2, rotation: float, is_player_knife: bool) -> void:
	var transform := Transform2D(rotation, position)
	if is_player_knife and knife_flying:
		draw_line(transform * Vector2(0, 40), transform * Vector2(0, 112), Color(1.0, 0.72, 0.38, 0.10), 15.0)
		draw_line(transform * Vector2(0, 42), transform * Vector2(0, 96), Color(1.0, 0.86, 0.62, 0.24), 5.0)
	var blade := PackedVector2Array([Vector2(0, -43), Vector2(-8, 5), Vector2(0, 10), Vector2(8, 5)])
	var grip := PackedVector2Array([Vector2(-5, 9), Vector2(5, 9), Vector2(6, 34), Vector2(-6, 34)])
	var colors: Dictionary = PALETTE[skin_index]
	draw_colored_polygon(_transform_polygon(blade, transform), colors["blade"])
	draw_colored_polygon(_transform_polygon(grip, transform), colors["handle"])
	draw_line(transform * Vector2(-5, 13), transform * Vector2(5, 13), GOLD, 2.0)
	draw_circle(transform * Vector2(0, 29), 2.5, Color("#e6c17d"))
	if is_player_knife:
		draw_line(transform * Vector2(-1, -35), transform * Vector2(-1, 2), Color(1, 1, 1, 0.45), 1.5)

func _transform_polygon(points: PackedVector2Array, transform: Transform2D) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in points:
		result.append(transform * point)
	return result


func _draw_yemeni_skyline() -> void:
	# Regional scenery rotates through Sana'a, Shibam, Socotra and Aden.
	var region := int((stage - 1) / 5) % 4
	var wall_colors := [Color("#8b5940"), Color("#9b6546"), Color("#6d7964"), Color("#a45e43")]
	var wall_color: Color = wall_colors[region]
	for side in range(2):
		var base_x := -18.0 if side == 0 else 565.0
		for building in range(3):
			var x := base_x + float(building) * 62.0
			var width := 54.0 if region != 1 else 48.0
			var height := 150.0 + float((building * 37 + stage * 11) % 95)
			var top := 1010.0 - height
			draw_rect(Rect2(x, top, width, height), wall_color.darkened(float(building) * 0.09))
			draw_rect(Rect2(x + 5, top + 8, width - 10, height - 8), wall_color.lightened(0.08))
			var roof := PackedVector2Array([
				Vector2(x - 3, top + 8), Vector2(x + 5, top - 3),
				Vector2(x + width * 0.5, top + 5), Vector2(x + width - 5, top - 3),
				Vector2(x + width + 3, top + 8)
			])
			draw_colored_polygon(roof, Color("#d8b98a"))
			for floor_index in range(2, int(height / 35.0)):
				var wy := top + float(floor_index) * 31.0
				for window_index in range(2):
					var wx := x + 10.0 + float(window_index) * 23.0
					draw_rect(Rect2(wx, wy, 12, 19), Color("#352d2a"))
					draw_rect(Rect2(wx - 2, wy - 2, 16, 3), Color("#e4d0a8"))
					draw_line(Vector2(wx + 6, wy), Vector2(wx + 6, wy + 18), Color("#c8a77b"), 1.5)
			if region == 0:
				draw_arc(Vector2(x + width * 0.5, top + 47), 13, PI, TAU, 18, Color("#f0d8ad"), 3.0)
			elif region == 1:
				for band in range(1, 4):
					var by := top + height * float(band) / 4.0
					draw_line(Vector2(x, by), Vector2(x + width, by), Color("#d2a174", 0.55), 3.0)
	if region == 2:
		for tree_x in [75.0, 635.0]:
			draw_line(Vector2(tree_x, 1000), Vector2(tree_x, 875), Color("#554a35"), 8.0)
			draw_line(Vector2(tree_x, 900), Vector2(tree_x - 30, 860), Color("#554a35"), 5.0)
			draw_line(Vector2(tree_x, 900), Vector2(tree_x + 30, 860), Color("#554a35"), 5.0)
			draw_circle(Vector2(tree_x - 32, 855), 17, Color("#64704b"))
			draw_circle(Vector2(tree_x + 32, 855), 17, Color("#64704b"))
			draw_circle(Vector2(tree_x, 842), 20, Color("#778257"))
	elif region == 3:
		draw_line(Vector2(0, 1000), Vector2(720, 1000), Color("#537b7c", 0.35), 3.0)
		for palm_x in [85.0, 625.0]:
			draw_line(Vector2(palm_x, 1005), Vector2(palm_x + 8, 880), Color("#73513a"), 7.0)
			for frond in range(6):
				var a := -PI * 0.95 + float(frond) * PI * 0.19
				draw_line(Vector2(palm_x + 8, 880), Vector2(palm_x + 8, 880) + Vector2.from_angle(a) * 42.0, Color("#657b4c"), 5.0)

func _draw_hanging_lanterns() -> void:
	for lantern_x in [92.0, 628.0]:
		var sway := sin(elapsed * 1.1 + lantern_x) * 4.0
		var top := Vector2(lantern_x + sway, 290)
		draw_line(top + Vector2(0, -80), top, Color("#c8a36a", 0.55), 2.0)
		draw_colored_polygon(PackedVector2Array([
			top + Vector2(-13, 0), top + Vector2(13, 0),
			top + Vector2(10, 34), top + Vector2(0, 42),
			top + Vector2(-10, 34)
		]), Color("#9d693e"))
		draw_rect(Rect2(top + Vector2(-8, 7), Vector2(16, 22)), Color("#f4bd68", 0.7))
		draw_line(top + Vector2(-8, 7), top + Vector2(8, 7), GOLD, 2.0)
		draw_circle(top + Vector2(0, 24), 17, Color("#f2b75b", 0.08))

func _draw_boss_crown() -> void:
	var crown_y := CENTER.y - target_radius - 47.0
	var crown := PackedVector2Array([
		Vector2(CENTER.x - 34, crown_y + 25), Vector2(CENTER.x - 29, crown_y - 4),
		Vector2(CENTER.x - 10, crown_y + 12), Vector2(CENTER.x, crown_y - 18),
		Vector2(CENTER.x + 10, crown_y + 12), Vector2(CENTER.x + 29, crown_y - 4),
		Vector2(CENTER.x + 34, crown_y + 25)
	])
	draw_colored_polygon(crown, Color("#e5b75f"))
	draw_polyline(crown, Color("#fff0c4"), 2.0, true)
	draw_circle(Vector2(CENTER.x, crown_y + 10), 5, Color("#8f4334"))

func _draw_knife_row() -> void:
	var spacing := 42.0
	var total_width := float(knives_left) * spacing
	var start_x := (VIEW_SIZE.x - total_width) * 0.5
	for i in range(knives_left):
		var x := start_x + float(i) * spacing + 12.0
		var p := Vector2(x, 760)
		draw_line(p + Vector2(0, 10), p + Vector2(0, -10), GOLD, 3.0)
		draw_circle(p, 3.0, CREAM)
	_draw_centered("السكاكين المتبقية", 815, 18, Color("#d8c6a6"))

func _draw_bottom_hint() -> void:
	if state == GameState.PLAYING:
		_draw_centered("المس للرمي  •  تجنب ملامسة الأنصال", 1165, 19, Color("#d9c39d"))
	_draw_centered("المظهر %d  •  المس هنا للتبديل" % (skin_index + 1), 1215, 15, Color("#d6b77f"))
	else:
		_draw_centered("مغامرة مستوحاة من تراث اليمن", 1165, 17, Color("#b9a17a"))

func _draw_overlay(title: String, subtitle: String, action: String) -> void:
	draw_rect(Rect2(0, 0, 720, 1280), Color(0.025, 0.045, 0.06, 0.62))
	draw_round_rect(Rect2(62, 500, 596, 290), 28, Color("#1b2a31"))
	draw_round_rect(Rect2(68, 506, 584, 278), 24, Color("#26383d"))
	draw_centered(title, 590, 38, GOLD)
	draw_centered(subtitle, 650, 20, CREAM)
	draw_round_rect(Rect2(155, 700, 410, 62), 18, Color("#b27b45"))
	_draw_centered(action, 741, 23, Color("#1c2527"))

func _draw_centered(text_value: String, y: float, font_size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	if font == null:
		return
	draw_string(font, Vector2(30, y), text_value, HORIZONTAL_ALIGNMENT_CENTER, 660, font_size, color)

func draw_ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in range(48):
		var a := TAU * float(i) / 48.0
		points.append(center + Vector2(cos(a) * radii.x, sin(a) * radii.y))
	draw_colored_polygon(points, color)

func draw_round_rect(rect: Rect2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	var corners := [
		{"center": rect.position + Vector2(radius, radius), "start": PI},
		{"center": rect.position + Vector2(rect.size.x - radius, radius), "start": -PI * 0.5},
		{"center": rect.position + rect.size - Vector2(radius, radius), "start": 0.0},
		{"center": rect.position + Vector2(radius, rect.size.y - radius), "start": PI * 0.5}
	]
	for corner in corners:
		for step in range(9):
			var a: float = corner["start"] + (PI * 0.5) * float(step) / 8.0
			points.append(corner["center"] + Vector2.from_angle(a) * radius)
	draw_colored_polygon(points, color)
