extends "res://scripts/splash_stage.gd"
## Prototype D. The logo fades up through a glass lens under a slow light sweep.

var _lens: ColorRect


func _ready() -> void:
	super._ready()
	_lens = _fx_rect(Rect2(50, 760, 980, 360), 1)


func _apply_clock(t: float) -> void:
	var fade := smoothstep(0.25, 0.85, t)
	_mat.set_shader_parameter("mask_tex", logo_texture())
	_mat.set_shader_parameter("time", t)
	_mat.set_shader_parameter("fade", fade)
	_mat.set_shader_parameter("lens_strength", smoothstep(0.15, 0.7, t) * (1.0 - smoothstep(1.15, 1.45, t) * 0.4))
	_mat.set_shader_parameter("lens_center", Vector2(0.5 + sin(t * 1.4) * 0.04, 0.42))
	queue_redraw()


func _draw() -> void:
	_night(Rect2(Vector2.ZERO, Vector2(1080, 1920)))
	var t := clock()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 48:
		var x := fmod(rng.randf() * 1080.0 + t * rng.randf_range(8.0, 28.0), 1080.0)
		var y := fmod(rng.randf() * 1920.0 - t * rng.randf_range(12.0, 40.0), 1920.0)
		if y < 0.0:
			y += 1920.0
		var tw := 0.35 + 0.65 * absf(sin(t * 2.0 + float(i)))
		draw_circle(Vector2(x, y), rng.randf_range(1.2, 2.6), Color(0.75, 0.85, 1.0, 0.35 * tw))
	var sweep := lerpf(-0.2, 1.2, smoothstep(0.55, 1.45, t))
	var x := sweep * 1080.0
	draw_line(Vector2(x, 740), Vector2(x, 1160), Color(0.75, 0.88, 1.0, 0.55), 22.0)
	draw_circle(Vector2(540, 940), 220.0, Color(0.4, 0.7, 1.0, 0.04 + 0.05 * smoothstep(0.2, 0.8, t)))
