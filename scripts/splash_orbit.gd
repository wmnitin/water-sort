extends "res://scripts/splash_stage.gd"
## Launch splash. Droplets orbit, fall into glass tubes, then the home island rises.

const PaletteScript := preload("res://scripts/core/palette.gd")
const DURATION := 1.7

var allow_sound := true
var allow_haptics := true
var _island: Texture2D
var _logo_panel: ColorRect
var _chimed := {}
var _last_haptic := false


func _ready() -> void:
	super._ready()
	_island = load("res://assets/islands/island_fire.png")
	_logo_panel = _fx_rect(Rect2(70, 430, 940, 280), 3)


func _build_logo() -> void:
	_logo = SubViewport.new()
	_logo.size = Vector2i(940, 280)
	_logo.transparent_bg = true
	_logo.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_logo)
	var root := Control.new()
	root.size = Vector2(940, 280)
	_logo.add_child(root)
	var title := Label.new()
	title.text = "Lumina"
	title.position = Vector2(0, 10)
	title.size = Vector2(940, 200)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 150)
	title.add_theme_color_override("font_color", Color.WHITE)
	title.add_theme_constant_override("outline_size", 2)
	root.add_child(title)


func _apply_clock(t: float) -> void:
	var view := get_viewport().get_visible_rect().size
	if view.x < 2.0:
		view = Vector2(1080, 1920)
	_logo_panel.position = Vector2((view.x - 940.0) * 0.5, view.y * 0.16)
	_logo_panel.size = Vector2(940, 280)
	var sweep := lerpf(-0.25, 1.25, smoothstep(0.85, 1.35, t))
	_mat.set_shader_parameter("mask_tex", logo_texture())
	_mat.set_shader_parameter("sweep", sweep)
	_mat.set_shader_parameter("fade", smoothstep(0.08, 0.38, t) * (1.0 - smoothstep(1.42, 1.68, t)))
	_chimes(t)
	queue_redraw()


func _chimes(t: float) -> void:
	for i in 6:
		var filled := smoothstep(0.62 + float(i) * 0.08, 0.82 + float(i) * 0.08, t)
		if filled < 0.92 or _chimed.has(i):
			continue
		_chimed[i] = true
		if allow_sound:
			_play_tone(523.25 * pow(2.0, float(i) / 7.0))
		if i == 5 and allow_haptics and not _last_haptic:
			_last_haptic = true
			Input.vibrate_handheld(20)


func _play_tone(freq: float) -> void:
	var rate := 22050
	var duration := 0.18
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var time := float(i) / float(rate)
		var env := exp(-time * 8.0)
		var sample := sin(TAU * freq * time) * env * 0.22
		var value := int(clampf(sample, -1.0, 1.0) * 32767.0)
		data[i * 2] = value & 255
		data[i * 2 + 1] = (value >> 8) & 255
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = data
	var player := AudioStreamPlayer.new()
	player.stream = stream
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func _draw() -> void:
	var view := get_viewport().get_visible_rect().size
	if view.x < 2.0:
		view = Vector2(1080, 1920)
	_night(Rect2(Vector2.ZERO, view))
	_vignette(view)
	var t := clock()
	_bokeh(view, t)
	var colors: Array[Color] = [
		PaletteScript.COLORS[0], PaletteScript.COLORS[1], PaletteScript.COLORS[3],
		PaletteScript.COLORS[5], PaletteScript.COLORS[6], PaletteScript.COLORS[7],
	]
	var ground := view.y * 0.72
	var center := Vector2(view.x * 0.5, view.y * 0.40)
	var logo_fade := smoothstep(0.08, 0.4, t) * (1.0 - smoothstep(1.4, 1.68, t))
	if _mask != null and _logo_panel and logo_fade > 0.02:
		var glow := Rect2(_logo_panel.position.x, _logo_panel.position.y, 940, 280)
		for offset in [Vector2(-5, 0), Vector2(5, 0), Vector2(0, -4), Vector2(0, 4)]:
			draw_texture_rect(_mask, Rect2(glow.position + offset, glow.size), false, Color(0.35, 0.9, 0.85, 0.16 * logo_fade))
	_subtitle(view, t, logo_fade)
	for i in colors.size():
		var tube_x := view.x * 0.5 + (float(i) - 2.5) * 130.0
		var fall := smoothstep(0.5 + float(i) * 0.06, 0.78 + float(i) * 0.05, t)
		var ang := float(i) / 6.0 * TAU + t * 1.7
		var radius := lerpf(250.0, 70.0, smoothstep(0.42, 0.62, t))
		var orbit := center + Vector2(cos(ang) * radius, sin(ang) * radius * 0.42)
		var mouth := Vector2(tube_x, ground - 150.0)
		var pos := orbit.lerp(mouth, fall)
		_trail(orbit, mouth, fall, colors[i])
		_droplet(pos, colors[i], fall)
		var fill := smoothstep(0.62 + float(i) * 0.08, 0.9 + float(i) * 0.06, t)
		_glass_tube(Vector2(tube_x, ground), colors[i], fill, t)
	var arrive := smoothstep(1.28, 1.7, t)
	if _island != null and arrive > 0.01:
		var w := lerpf(120.0, minf(view.x * 0.72, 760.0), arrive)
		var h := w * float(_island.get_height()) / float(_island.get_width())
		var y := lerpf(view.y * 0.92, view.y * 0.56, arrive)
		draw_texture_rect(_island, Rect2(view.x * 0.5 - w * 0.5, y - h * 0.5, w, h), false, Color(1, 1, 1, arrive))


func _vignette(view: Vector2) -> void:
	draw_rect(Rect2(0, 0, view.x, 180), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(0, view.y - 220, view.x, 220), Color(0, 0, 0, 0.4))


func _bokeh(view: Vector2, t: float) -> void:
	for i in 16:
		var x := fmod(float(i) * 73.0 + t * 18.0, view.x)
		var y := fmod(float(i) * 131.0 - t * 12.0, view.y)
		if y < 0.0:
			y += view.y
		var a := 0.04 + 0.05 * absf(sin(t * 0.7 + float(i)))
		draw_circle(Vector2(x, y), 8.0 + float(i % 4) * 3.0, Color(0.65, 0.8, 1.0, a))


func _subtitle(view: Vector2, t: float, fade: float) -> void:
	var font := ThemeDB.fallback_font
	var text := "VIALS"
	var font_size := 36
	var gap := 16.0
	var total := 0.0
	for index in text.length():
		total += font.get_char_size(text.unicode_at(index), font_size).x + gap
	var x := view.x * 0.5 - total * 0.5
	var y := view.y * 0.16 + 250.0
	var alpha := fade * smoothstep(0.25, 0.6, t)
	for index in text.length():
		var code := text.unicode_at(index)
		font.draw_char(get_canvas_item(), Vector2(x, y), code, font_size, Color(0.78, 0.9, 0.95, alpha))
		x += font.get_char_size(code, font_size).x + gap


func _trail(start: Vector2, end: Vector2, fall: float, col: Color) -> void:
	for step in 4:
		var u := clampf(fall - float(step) * 0.08, 0.0, 1.0)
		var p := start.lerp(end, u)
		draw_circle(p, 10.0 - float(step), Color(col.r, col.g, col.b, 0.16 - float(step) * 0.03))


func _droplet(at: Vector2, col: Color, fall: float) -> void:
	var stretch := lerpf(1.0, 1.8, fall)
	draw_set_transform(at, 0.0, Vector2(1.0, stretch))
	draw_circle(Vector2.ZERO, 16.0, Color(col.r, col.g, col.b, 0.35))
	draw_circle(Vector2.ZERO, 11.0, col)
	draw_circle(Vector2(-3, -4), 3.2, Color(1, 1, 1, 0.85))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if fall > 0.92:
		var splash := (fall - 0.92) / 0.08
		draw_arc(at + Vector2(0, 14), 8.0 + splash * 14.0, PI, TAU, 12, Color(1, 1, 1, 0.45 * (1.0 - splash)), 2.0)


func _glass_tube(base: Vector2, col: Color, fill: float, t: float) -> void:
	var body := Rect2(base.x - 34, base.y - 168, 68, 176)
	draw_rect(body, Color(0.02, 0.04, 0.08, 0.55))
	draw_rect(body, Color(0.82, 0.92, 1.0, 0.72), false, 3.5)
	draw_line(Vector2(body.position.x + 10, body.position.y + 12), Vector2(body.position.x + 10, body.end.y - 14), Color(1, 1, 1, 0.28), 3.0)
	var h := 148.0 * clampf(fill, 0.0, 1.0)
	if h > 3.0:
		var top := body.end.y - 10.0 - h
		var wobble := sin(t * 9.0 + base.x) * 2.5 * (1.0 - fill)
		draw_rect(Rect2(body.position.x + 7, top + 6, body.size.x - 14, h - 6), col)
		draw_set_transform(Vector2(base.x, top + wobble), 0.0, Vector2(1.0, 0.35))
		draw_circle(Vector2.ZERO, 24.0, col.lightened(0.18))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_line(Vector2(body.position.x + 10, top + wobble), Vector2(body.end.x - 10, top + wobble), Color(1, 1, 1, 0.8), 2.0)
	if fill > 0.95:
		draw_rect(body, Color(col.r, col.g, col.b, 0.18), false, 6.0)
