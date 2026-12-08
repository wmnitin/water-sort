extends "res://scripts/splash_stage.gd"
## Prototype A. A vial tilts and pours luminous liquid into the logo.

var _fill: ColorRect


func _ready() -> void:
	super._ready()
	_fill = _fx_rect(Rect2(50, 780, 980, 340), 0)
	_mat.set_shader_parameter("liquid", Color("3EE0D2"))


func _apply_clock(t: float) -> void:
	var pour := smoothstep(0.22, 1.15, t)
	_mat.set_shader_parameter("mask_tex", logo_texture())
	_mat.set_shader_parameter("fill_amount", pour)
	_mat.set_shader_parameter("time", t * 3.0)
	_mat.set_shader_parameter("fade", 1.0)
	queue_redraw()


func _draw() -> void:
	_night(Rect2(Vector2.ZERO, Vector2(1080, 1920)))
	var t := clock()
	var tilt := smoothstep(0.05, 0.45, t) * deg_to_rad(68.0)
	tilt -= smoothstep(1.15, 1.45, t) * deg_to_rad(18.0)
	var origin := Vector2(250, 620)
	draw_set_transform(origin, tilt, Vector2.ONE)
	_vial(Vector2(-70, -40))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if t > 0.28 and t < 1.25:
		var lip := origin + Vector2(46, 20).rotated(tilt)
		var end := Vector2(540, 800)
		var mid := (lip + end) * 0.5 + Vector2(30, -20)
		draw_polyline(PackedVector2Array([lip, mid, end]), Color(0.45, 0.95, 0.9, 0.85), 10.0)
		draw_circle(end, 8.0, Color(0.7, 1.0, 0.95, 0.7))


func _vial(at: Vector2) -> void:
	var body := Rect2(at, Vector2(150, 280))
	draw_rect(body, Color(0.7, 0.9, 1.0, 0.08))
	draw_rect(body, Color(0.85, 0.95, 1.0, 0.85), false, 6.0)
	var poured := smoothstep(0.22, 1.15, clock())
	var h := 180.0 * (1.0 - poured * 0.55)
	draw_rect(Rect2(at.x + 12, at.y + 260 - h, 126, h), Color("1ECFBE"))
	draw_rect(Rect2(at.x - 8, at.y - 16, 166, 22), Color(0.9, 0.96, 1.0, 0.9))
