extends Node2D
class_name TubeView

## Glossy vial. Geometry constants here must match tube_glass.gdshader.

const SHADER := preload("res://shaders/tube_glass.gdshader")
const RADIAL := preload("res://shaders/radial_fx.gdshader")
const Icons := preload("res://scripts/icon_set.gd")

var tube_size := Vector2(190, 540)
var layers: Array = []
var selected := false
var complete := false
var patterns := false
var light_style := false
var lift := 0.0

var _surface_g := 0.0
var _geom_cache: Dictionary = {}
var _body: ColorRect
var _bound_key := ""
var _bound_val := Vector2.ZERO
var _visual_size := Vector2.ZERO


func sync(p_layers: Array, p_complete: bool, p_selected: bool, p_patterns: bool) -> void:
	var rebuild := _body == null or p_complete != complete or p_selected != selected or tube_size != _visual_size
	layers = p_layers
	patterns = p_patterns
	if rebuild:
		selected = p_selected
		complete = p_complete
		setup(p_layers, {
			"complete": p_complete,
			"selected": p_selected,
			"patterns": p_patterns,
			"size": tube_size,
			"light": light_style,
		})
		_visual_size = tube_size
		_body = _find_body()
		_bound_key = ""
	else:
		_refresh_liquid()


func _find_body() -> ColorRect:
	for child in get_children():
		if child is ColorRect and child.material is ShaderMaterial:
			var mat := child.material as ShaderMaterial
			if mat and mat.shader == SHADER:
				return child
	return null


func set_rain(amount: float, time_s: float) -> void:
	if _body == null:
		_body = _find_body()
	if _body == null or _body.material == null:
		return
	_body.material.set_shader_parameter("rain_drops", amount)
	_body.material.set_shader_parameter("rain_time", time_s)


func _refresh_liquid() -> void:
	if _body == null:
		_body = _find_body()
	if _body == null:
		return
	var g := _geom()
	var bounds := _bounds_cached(g)
	_apply_uniforms(_body.material, g, bounds, _gravity_local())


func _bounds_cached(g: Dictionary) -> Vector2:
	var key := "%.4f|%.1f|%.1f" % [rotation, tube_size.x, tube_size.y]
	if key == _bound_key:
		return _bound_val
	_bound_val = _measure(g)
	_bound_key = key
	return _bound_val


func setup(p_layers: Array, opts: Dictionary = {}) -> void:
	layers = p_layers
	selected = bool(opts.get("selected", false))
	complete = bool(opts.get("complete", false))
	patterns = bool(opts.get("patterns", false))
	light_style = bool(opts.get("light", false))
	lift = float(opts.get("lift", 58.0 if selected else 0.0))
	if opts.has("size"):
		tube_size = opts["size"]
	_build()


func mouth_local() -> Vector2:
	var g := _geom()
	return Vector2(g.cx, g.top) - tube_size * 0.5


func pour_lip_local() -> Vector2:
	var g := _geom()
	var grav := _gravity_local()
	var best := Vector2(g.cx, g.top)
	var best_d := -1.0e20
	for i in 41:
		var t := lerpf(-g.rin * 0.92, g.rin * 0.92, float(i) / 40.0)
		var p := Vector2(g.cx + t, g.top + g.wall * 0.2)
		var d := grav.dot(p)
		if d > best_d:
			best_d = d
			best = p
	return best - tube_size * 0.5


func _build() -> void:
	for c in get_children():
		c.free()
	var g := _geom()
	_geom_cache = g
	var bounds := _measure(g)
	var grav := _gravity_local()
	_surface_g = _surface_from(bounds)

	if complete or selected:
		var glow := ColorRect.new()
		var gs := tube_size * Vector2(1.55, 1.12)
		glow.size = gs
		glow.position = -gs * 0.5 + Vector2(0, tube_size.y * 0.04)
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glow.z_index = -1
		var gm := ShaderMaterial.new()
		gm.shader = RADIAL
		var tint: Color = layers[0]["color"] if complete and layers.size() > 0 else Color(1, 0.86, 0.45, 1)
		if not complete:
			tint = Color(0.95, 0.97, 1.0, 1)
		gm.set_shader_parameter("tint", tint)
		gm.set_shader_parameter("strength", 0.62 if complete else 0.48)
		gm.set_shader_parameter("stretch", Vector2(0.85, 1.15))
		gm.set_shader_parameter("focus", Vector2(0.5, 0.5))
		glow.material = gm
		add_child(glow)

	var body := ColorRect.new()
	body.size = tube_size
	body.position = -tube_size * 0.5
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.color = Color.WHITE
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	_apply_uniforms(mat, g, bounds, grav)
	body.material = mat
	add_child(body)

	if complete:
		_add_sparkles(layers[0]["color"] if layers.size() else Color.GOLD)
		var badge := TextureRect.new()
		badge.texture = Icons.badge(Color("F0C14D"))
		badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.custom_minimum_size = Vector2(44, 44)
		badge.size = Vector2(44, 44)
		badge.position = Vector2(tube_size.x * 0.22, -tube_size.y * 0.46)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.z_index = 3
		add_child(badge)


func _apply_uniforms(mat: ShaderMaterial, g: Dictionary, bounds: Vector2, grav: Vector2) -> void:
	mat.set_shader_parameter("u_size", tube_size)
	mat.set_shader_parameter("u_cx", g.cx)
	mat.set_shader_parameter("u_R", g.R)
	mat.set_shader_parameter("u_wall", g.wall)
	mat.set_shader_parameter("u_bottom", g.bottom)
	mat.set_shader_parameter("u_top", g.top)
	mat.set_shader_parameter("grav", grav)
	mat.set_shader_parameter("g_min", bounds.x)
	mat.set_shader_parameter("g_max", bounds.y)
	var cols: Array[Color] = [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]
	var am := Vector4.ZERO
	var pids := Vector4.ZERO
	var n := mini(layers.size(), 4)
	for i in n:
		cols[i] = layers[i]["color"]
		match i:
			0:
				am.x = float(layers[i]["amount"])
				pids.x = float(layers[i].get("pattern", i))
			1:
				am.y = float(layers[i]["amount"])
				pids.y = float(layers[i].get("pattern", i))
			2:
				am.z = float(layers[i]["amount"])
				pids.z = float(layers[i].get("pattern", i))
			3:
				am.w = float(layers[i]["amount"])
				pids.w = float(layers[i].get("pattern", i))
	mat.set_shader_parameter("color0", cols[0])
	mat.set_shader_parameter("color1", cols[1])
	mat.set_shader_parameter("color2", cols[2])
	mat.set_shader_parameter("color3", cols[3])
	mat.set_shader_parameter("amounts", am)
	mat.set_shader_parameter("pattern_ids", pids)
	mat.set_shader_parameter("count", n)
	mat.set_shader_parameter("patterns_on", 1 if patterns else 0)
	mat.set_shader_parameter("liquid_alpha", 0.96 if light_style else 0.93)
	mat.set_shader_parameter("backdrop", 1.0 if light_style else 0.0)
	mat.set_shader_parameter("complete", 1.0 if complete else 0.0)
	var light_from := Vector2(-0.48, -0.78).normalized()
	mat.set_shader_parameter("light_dir", light_from.rotated(-rotation))
	var bubble := _bubble(g, grav, bounds)
	mat.set_shader_parameter("bubble_on", bubble.x)
	mat.set_shader_parameter("bubble_px", Vector2(bubble.y, bubble.z))
	mat.set_shader_parameter("bubble_r", bubble.w)


func _bubble(g: Dictionary, grav: Vector2, bounds: Vector2) -> Vector4:
	if layers.is_empty() or grav.dot(Vector2.DOWN) < 0.98:
		return Vector4.ZERO
	var fill := 0.0
	for layer in layers:
		fill += float(layer["amount"])
	if fill < 0.08:
		return Vector4.ZERO
	var surface := lerpf(bounds.y, bounds.x, clampf(fill, 0.0, 1.0))
	var px := Vector2(g.cx - g.rin * 0.30, surface + maxf(16.0, g.R * 0.18))
	if _sd_inner(px, g) > -4.0:
		return Vector4.ZERO
	return Vector4(1.0, px.x, px.y, maxf(4.0, g.rin * 0.085))


func _surface_from(bounds: Vector2) -> float:
	var fill := 0.0
	for layer in layers:
		fill += float(layer["amount"])
	return lerpf(bounds.y, bounds.x, clampf(fill, 0.0, 1.0))


func _measure(g: Dictionary) -> Vector2:
	var grav := _gravity_local()
	var gmin := INF
	var gmax := -INF
	var step := 2
	var y := 0
	while y < int(tube_size.y):
		var x := 0
		while x < int(tube_size.x):
			var p := Vector2(x, y)
			if _sd_inner(p, g) < 0.0:
				var d := grav.dot(p)
				gmin = minf(gmin, d)
				gmax = maxf(gmax, d)
			x += step
		y += step
	var extra: Array[Vector2] = [
		Vector2(g.cx, g.bottom + g.rin - 1.6),
		Vector2(g.cx, g.top + g.wall * 0.40 + 1.2),
		Vector2(g.cx - g.rin + 1.5, g.bottom),
		Vector2(g.cx + g.rin - 1.5, g.bottom),
	]
	for p in extra:
		if _sd_inner(p, g) < 1.0:
			var d := grav.dot(p)
			gmin = minf(gmin, d)
			gmax = maxf(gmax, d)
	if gmin > gmax:
		return Vector2(0, 1)
	return Vector2(gmin - 1.0, gmax + 1.0)


func _gravity_local() -> Vector2:
	return Vector2.DOWN.rotated(-rotation)


func _geom() -> Dictionary:
	var w := tube_size.x
	var h := tube_size.y
	var radius := w * 0.40
	var wall := clampf(w * 0.090, 8.0, 30.0)
	var cx := w * 0.5
	var bottom := h - radius - w * 0.06
	var top := maxf(w * 0.14, 16.0)
	return {
		"R": radius,
		"wall": wall,
		"cx": cx,
		"bottom": bottom,
		"top": top,
		"rin": radius - wall,
	}


func _sd_inner(px: Vector2, g: Dictionary) -> float:
	return _sd_tube(px, g.rin, g.top + g.wall * 0.40, g)


func _sd_tube(px: Vector2, rad: float, top_cut: float, g: Dictionary) -> float:
	var d := px - Vector2(g.cx, g.bottom)
	var sd: float = absf(d.x) - rad if d.y <= 0.0 else d.length() - rad
	return maxf(sd, top_cut - px.y)


func _add_sparkles(col: Color) -> void:
	for i in 6:
		var ang := -PI * 0.5 + float(i) * TAU / 6.0
		var s := Polygon2D.new()
		var arm := 8.0 if i % 2 == 0 else 5.5
		s.polygon = PackedVector2Array([
			Vector2(0, -arm), Vector2(arm * 0.28, -arm * 0.28),
			Vector2(arm, 0), Vector2(arm * 0.28, arm * 0.28),
			Vector2(0, arm), Vector2(-arm * 0.28, arm * 0.28),
			Vector2(-arm, 0), Vector2(-arm * 0.28, -arm * 0.28),
		])
		s.position = Vector2(cos(ang), sin(ang)) * tube_size.x * 0.62 + Vector2(0, -tube_size.y * 0.22)
		s.color = Color(1, 1, 1, 0.95) if i % 2 == 0 else col.lightened(0.35)
		s.z_index = 4
		s.rotation = ang
		add_child(s)
