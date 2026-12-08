extends "res://scripts/splash_stage.gd"
## Prototype C. Coloured droplets orbit, then drop into a row of tubes.

const PaletteScript := preload("res://scripts/core/palette.gd")

var _island: Texture2D


func _ready() -> void:
	super._ready()
	_island = load("res://assets/islands/island_fire.png")


func _apply_clock(_t: float) -> void:
	queue_redraw()


func _draw() -> void:
	_night(Rect2(Vector2.ZERO, Vector2(1080, 1920)))
	var t := clock()
	var center := Vector2(540, 860)
	var colors: Array[Color] = [
		PaletteScript.COLORS[0], PaletteScript.COLORS[3], PaletteScript.COLORS[4],
		PaletteScript.COLORS[5], PaletteScript.COLORS[6], PaletteScript.COLORS[7],
	]
	var drop := smoothstep(0.45, 0.7, t)
	for i in colors.size():
		var ang := float(i) / float(colors.size()) * TAU + t * 2.4
		var orbit := center + Vector2(cos(ang), sin(ang) * 0.55) * lerpf(220.0, 40.0, drop)
		var tube_x := 210.0 + float(i) * 130.0
		var fall := smoothstep(0.55 + float(i) * 0.06, 0.85 + float(i) * 0.05, t)
		var pos := orbit.lerp(Vector2(tube_x, 1040), fall)
		draw_circle(pos, lerpf(18.0, 8.0, fall), colors[i])
		_tube(Vector2(tube_x, 1180), colors[i], fall)
	var logo_a := 1.0 - smoothstep(1.15, 1.45, t)
	var tex := logo_texture()
	if tex != null and logo_a > 0.02:
		draw_texture_rect(tex, Rect2(50, 620, 980, 340), false, Color(1, 1, 1, logo_a))
	var arrive := smoothstep(1.12, 1.5, t)
	if _island != null and arrive > 0.01:
		var w := lerpf(80.0, 620.0, arrive)
		var h := w * float(_island.get_height()) / float(_island.get_width())
		draw_texture_rect(_island, Rect2(540.0 - w * 0.5, lerpf(1500.0, 980.0, arrive), w, h), false, Color(1, 1, 1, arrive))


func _tube(base: Vector2, col: Color, fill: float) -> void:
	var body := Rect2(base.x - 36, base.y - 150, 72, 170)
	draw_rect(body, Color(1, 1, 1, 0.08))
	draw_rect(body, Color(0.85, 0.93, 1.0, 0.7), false, 4.0)
	var h := 140.0 * clampf(fill, 0.0, 1.0)
	if h > 2.0:
		draw_rect(Rect2(body.position.x + 8, body.end.y - 8 - h, body.size.x - 16, h), col)
