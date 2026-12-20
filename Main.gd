extends Node2D

const CENTER := Vector2(360.0, 470.0)
const TARGET_RADIUS := 112.0
const KNIFE_SPEED := 1250.0

var target_angle := 0.0
var target_speed := 0.75
var knives_left := 8
var stuck_angles: Array[float] = []
var flying := false
var flying_y := 0.0
var game_over := false

func _ready() -> void:
	queue_redraw()

func _process(delta: float) -> void:
	if game_over:
		return
	target_angle += target_speed * delta
	if flying:
		flying_y -= KNIFE_SPEED * delta
		if flying_y <= CENTER.y + TARGET_RADIUS + 28.0:
			var impact_angle := PI / 2.0 - target_angle
			for angle in stuck_angles:
				if absf(wrapf(angle - impact_angle, -PI, PI)) < 0.24:
					game_over = true
					flying = false
					queue_redraw()
					return
			stuck_angles.append(impact_angle)
			knives_left -= 1
			flying = false
			if knives_left <= 0:
				knives_left = 8
				stuck_angles.clear()
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_throw_knife()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_throw_knife()
	elif game_over and event.is_action_pressed("ui_accept"):
		game_over = false
		knives_left = 8
		stuck_angles.clear()
	queue_redraw()

func _throw_knife() -> void:
	if game_over:
		game_over = false
		knives_left = 8
		stuck_angles.clear()
	elif not flying:
		flying = true
		flying_y = 1040.0

func _draw() -> void:
	# Background
	draw_rect(Rect2(Vector2.ZERO, Vector2(720, 1280)), Color("#101923"))
	# Decorative Yemeni-inspired geometric border
	for x in range(0, 720, 48):
		draw_line(Vector2(x, 0), Vector2(x + 24, 18), Color("#8d6b3f", 0.45), 2.0)
		draw_line(Vector2(x, 0), Vector2(x - 24, 18), Color("#8d6b3f", 0.45), 2.0)
	# Header
	draw_string(ThemeDB.fallback_font, Vector2(225, 90), "نصل اليمن", HORIZONTAL_ALIGNMENT_CENTER, 270, 42, Color("#f0d6a2"))
	draw_string(ThemeDB.fallback_font, Vector2(225, 132), "YEMEN KNIFE HIT", HORIZONTAL_ALIGNMENT_CENTER, 270, 16, Color("#b99a69"))
	# Target
	draw_circle(CENTER, TARGET_RADIUS + 12.0, Color("#d0a45f"))
	draw_circle(CENTER, TARGET_RADIUS, Color("#713d2b"))
	draw_circle(CENTER, TARGET_RADIUS - 10.0, Color("#9a5837"))
	draw_circle(CENTER, 22.0, Color("#e5bd78"))
	for i in range(12):
		var a := target_angle + TAU * float(i) / 12.0
		var p := CENTER + Vector2(cos(a), sin(a)) * (TARGET_RADIUS - 5.0)
		draw_circle(p, 5.0, Color("#edcf93"))
	for a in stuck_angles:
		var p := CENTER + Vector2(cos(a + target_angle), sin(a + target_angle)) * TARGET_RADIUS
		_draw_knife(p, a + target_angle + PI / 2.0)
	# Throwing knife
	if flying:
		_draw_knife(Vector2(360, flying_y), -PI / 2.0)
	else:
		_draw_knife(Vector2(360, 1040), -PI / 2.0)
	# HUD
	draw_string(ThemeDB.fallback_font, Vector2(80, 760), "السكاكين المتبقية: %d" % knives_left, HORIZONTAL_ALIGNMENT_CENTER, 560, 28, Color("#f0d6a2"))
	draw_string(ThemeDB.fallback_font, Vector2(110, 1160), "اضغط للرمي", HORIZONTAL_ALIGNMENT_CENTER, 500, 30, Color("#f0d6a2"))
	if game_over:
		draw_rect(Rect2(0, 0, 720, 1280), Color(0, 0, 0, 0.72))
		draw_string(ThemeDB.fallback_font, Vector2(180, 590), "انتهت الجولة", HORIZONTAL_ALIGNMENT_CENTER, 360, 44, Color("#f0d6a2"))
		draw_string(ThemeDB.fallback_font, Vector2(150, 660), "اضغط للبدء من جديد", HORIZONTAL_ALIGNMENT_CENTER, 420, 26, Color.WHITE)

func _draw_knife(pos: Vector2, angle: float) -> void:
	var transform := Transform2D(angle, pos)
	var blade := PackedVector2Array([Vector2(0, -34), Vector2(-7, 5), Vector2(7, 5)])
	var handle := PackedVector2Array([Vector2(-5, 5), Vector2(5, 5), Vector2(5, 27), Vector2(-5, 27)])
	draw_colored_polygon(transform * blade, Color("#dce3e5"))
	draw_colored_polygon(transform * handle, Color("#6f3927"))
	draw_line(transform * Vector2(-5, 8), transform * Vector2(5, 8), Color("#d6ad6b"), 2.0)
