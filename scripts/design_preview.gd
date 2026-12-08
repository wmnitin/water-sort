extends Node2D

## Lumina Vials — visual design preview only.
## Posed screens (play, close-up, pour, win) in two styles.
## Keys: 1 play, 2 close-up, 3 pour, 4 win, S style, Q quit.

const SCREEN := Vector2(1080, 1920)
const BG_SHADER := preload("res://shaders/background.gdshader")
const FROST_SHADER := preload("res://shaders/frosted_panel.gdshader")
const RADIAL := preload("res://shaders/radial_fx.gdshader")
const TubeScript := preload("res://scripts/tube_view.gd")
const StreamScript := preload("res://scripts/stream_view.gd")
const Icons := preload("res://scripts/icon_set.gd")

var style_name := "twilight"
var mode := "play"
var style: Dictionary = {}
var _capturing := false


func _ready() -> void:
	_capturing = "--capture" in OS.get_cmdline_user_args()
	if _capturing:
		_force_phone_window()
		_capture_sequence()
	else:
		print("Lumina Vials preview — 1 play, 2 close-up, 3 pour, 4 win, S style, Q quit")
		_rebuild()


func _unhandled_input(event: InputEvent) -> void:
	if _capturing or not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			mode = "play"
		KEY_2:
			mode = "closeup"
		KEY_3:
			mode = "pour"
		KEY_4:
			mode = "win"
		KEY_S:
			style_name = "porcelain" if style_name == "twilight" else "twilight"
		KEY_Q, KEY_ESCAPE:
			get_tree().quit()
			return
		_:
			return
	_rebuild()


func _rebuild() -> void:
	for child in get_children():
		child.free()
	style = _make_style(style_name)
	_build_background()
	match mode:
		"closeup":
			_build_closeup()
		"pour":
			_build_pour()
			_add_backbuffer()
			_build_hud()
		"win":
			var card_rect := _build_win_scene()
			_add_backbuffer()
			_build_win_card(card_rect)
			_front_confetti(card_rect)
		_:
			_build_play()
			_add_backbuffer()
			_build_hud()


func _build_background() -> void:
	var bg := ColorRect.new()
	bg.position = Vector2.ZERO
	bg.size = SCREEN
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.z_index = 0
	var mat := ShaderMaterial.new()
	mat.shader = BG_SHADER
	mat.set_shader_parameter("top_col", style["bg_top"])
	mat.set_shader_parameter("mid_col", style["bg_mid"])
	mat.set_shader_parameter("bot_col", style["bg_bot"])
	mat.set_shader_parameter("orb_a", style["orb_a"])
	mat.set_shader_parameter("orb_b", style["orb_b"])
	mat.set_shader_parameter("orb_c", style["orb_c"])
	mat.set_shader_parameter("orb_a_pos", style["orb_a_pos"])
	mat.set_shader_parameter("orb_b_pos", style["orb_b_pos"])
	mat.set_shader_parameter("orb_c_pos", style["orb_c_pos"])
	mat.set_shader_parameter("spot_strength", style["spot"])
	mat.set_shader_parameter("vignette", style["vignette"])
	mat.set_shader_parameter("orb_mix", 1.0 if style["light"] else 0.0)
	bg.material = mat
	add_child(bg)


func _build_play() -> void:
	var size := Vector2(188, 540)
	var row1 := [219.0, 433.0, 647.0, 861.0]
	var row2 := [326.0, 540.0, 754.0]
	var y1 := 640.0
	var y2 := 1260.0
	_make_tube([_layer(0), _layer(5), _layer(3), _layer(1)], Vector2(row1[0], y1), {"size": size, "selected": true})
	_make_tube([_layer(6), _layer(2), _layer(4), _layer(0)], Vector2(row1[1], y1), {"size": size})
	_make_tube([], Vector2(row1[2], y1), {"size": size})
	_make_tube([_layer(5, 1.0)], Vector2(row1[3], y1), {"size": size, "complete": true})
	_make_tube([_layer(1), _layer(3), _layer(6), _layer(2)], Vector2(row2[0], y2), {"size": size})
	_make_tube([_layer(4), _layer(0), _layer(1), _layer(6)], Vector2(row2[1], y2), {"size": size})
	_make_tube([], Vector2(row2[2], y2), {"size": size})


func _build_closeup() -> void:
	var size := Vector2(280, 880)
	var y := 1000.0
	_make_tube([_layer(3, 0.46)], Vector2(224, y), {"size": size})
	_make_tube([_layer(0), _layer(2), _layer(5), _layer(6)], Vector2(540, y), {"size": size, "selected": true})
	_make_tube([_layer(4, 0.25), _layer(7, 0.25)], Vector2(856, y), {"size": size})


func _build_pour() -> void:
	var size := Vector2(210, 560)
	var target = _make_tube(
		[_layer(0, 0.25), _layer(6, 0.25), _layer(2, 0.12)],
		Vector2(690, 1160),
		{"size": size}
	)
	_make_tube(
		[_layer(5), _layer(3), _layer(1), _layer(7)],
		Vector2(250, 1340),
		{"size": size}
	)
	_make_tube([], Vector2(960, 1340), {"size": size})
	var pourer = _make_tube(
		[_layer(2, 0.34), _layer(3, 0.20), _layer(5, 0.16)],
		Vector2.ZERO,
		{"size": size},
		104.0
	)
	var mouth: Vector2 = target.to_global(target.mouth_local())
	var desired := mouth + Vector2(4, -110)
	var lip: Vector2 = pourer.pour_lip_local()
	pourer.position = desired - lip.rotated(pourer.rotation)
	var lip_world: Vector2 = pourer.to_global(pourer.pour_lip_local())
	var stream = StreamScript.new()
	stream.present(lip_world + Vector2(0, 6), mouth + Vector2(0, 26), style["liquids"][2])
	add_child(stream)


func _build_win_scene() -> Rect2:
	var size := Vector2(156, 430)
	var xs: Array[float] = [160, 350, 540, 730, 920]
	var colors: Array[int] = [0, 1, 3, 5, 6]
	for i in xs.size():
		_make_tube([_layer(colors[i], 1.0)], Vector2(xs[i], 500), {"size": size, "complete": true})
	var dim := ColorRect.new()
	dim.position = Vector2.ZERO
	dim.size = SCREEN
	dim.color = style["dim"]
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.z_index = 6
	add_child(dim)
	var card := Rect2(70, 700, 940, 980)
	_confetti(9, Rect2(), 64, 1407)
	return card


func _build_win_card(card: Rect2) -> void:
	var shadow := Panel.new()
	shadow.position = card.position + Vector2(0, 18)
	shadow.size = card.size
	shadow.z_index = 11
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.01)
	sb.set_corner_radius_all(52)
	sb.shadow_color = Color(0, 0, 0, 0.38 if not style["light"] else 0.18)
	sb.shadow_size = 36
	sb.shadow_offset = Vector2(0, 10)
	shadow.add_theme_stylebox_override("panel", sb)
	add_child(shadow)

	var panel := _frosted(card, 52.0, style["panel"])
	panel.z_index = 12
	_centered(panel, "Lumina Vials", 48, 26, style["accent"])
	_stars(panel, Vector2(card.size.x * 0.5, 168))
	_centered(panel, "Hue harmony", 230, 72, style["text"])
	_centered(panel, "Level 7 is complete", 330, 34, style["muted"])
	_centered(panel, "Every colour found its vial.", 392, 28, style["muted"])
	_solid_button(panel, Rect2(80, 500, 780, 128), "Next")
	_centered(panel, "Replay level", 680, 30, style["accent"])


func _build_hud() -> void:
	var chip := _frosted(Rect2(300, 56, 480, 112), 40.0, style["panel"])
	var mark := TextureRect.new()
	mark.texture = Icons.texture("vial")
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.size = Vector2(34, 52)
	mark.position = Vector2(92, 30)
	mark.modulate = style["accent"]
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(mark)
	var level := Label.new()
	level.text = "Level  7"
	level.position = Vector2(150, 24)
	level.size = Vector2(280, 64)
	level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	level.add_theme_font_size_override("font_size", 44)
	level.add_theme_color_override("font_color", style["text"])
	level.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(level)

	_centered_abs("12 moves", Rect2(300, 176, 480, 36), 22, style["muted"])

	var pill := _frosted(Rect2(820, 56, 220, 112), 40.0, style["panel"])
	var picon := TextureRect.new()
	picon.texture = Icons.texture("patterns")
	picon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picon.size = Vector2(36, 36)
	picon.position = Vector2(22, 38)
	picon.modulate = style["text"]
	picon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(picon)
	var pl := Label.new()
	pl.text = "Patterns"
	pl.position = Vector2(66, 22)
	pl.size = Vector2(140, 32)
	pl.add_theme_font_size_override("font_size", 18)
	pl.add_theme_color_override("font_color", style["muted"])
	pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(pl)
	var state := Label.new()
	state.text = "On" if mode == "closeup" else "Off"
	state.position = Vector2(66, 52)
	state.size = Vector2(140, 40)
	state.add_theme_font_size_override("font_size", 28)
	state.add_theme_color_override("font_color", style["text"])
	state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(state)

	var bar := _frosted(Rect2(36, 1696, 1008, 176), 42.0, style["panel"])
	_tool_button(bar, 0, "Undo", "undo", 4)
	_tool_button(bar, 1, "Extra tube", "extra", 1)
	_tool_button(bar, 2, "Restart", "restart", -1)
	_tool_button(bar, 3, "Hint", "hint", -1)


func _make_tube(layers: Array, base: Vector2, opts: Dictionary, rotation_deg: float = 0.0):
	var tube = TubeScript.new()
	tube.rotation = deg_to_rad(rotation_deg)
	if not opts.has("light"):
		opts["light"] = style["light"]
	if not opts.has("patterns"):
		opts["patterns"] = mode == "closeup"
	tube.setup(layers, opts)
	add_child(tube)
	tube.position = base
	if tube.selected:
		tube.position.y -= tube.lift
		tube.z_index = 4
	elif absf(tube.rotation) > 0.2:
		tube.z_index = 6
	else:
		tube.z_index = 1
	_add_shadow(base, tube)
	return tube


func _add_shadow(base: Vector2, tube) -> void:
	if absf(tube.rotation) > 0.25:
		return
	var w: float = tube.tube_size.x * 0.9
	var h: float = maxf(28.0, tube.tube_size.x * 0.26)
	var shadow := ColorRect.new()
	shadow.size = Vector2(w, h)
	shadow.position = base + Vector2(-w * 0.5, tube.tube_size.y * 0.5 - h * 0.45)
	if tube.selected:
		shadow.position.y += 14.0
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.z_index = 0
	var mat := ShaderMaterial.new()
	mat.shader = RADIAL
	mat.set_shader_parameter("tint", Color(0.02, 0.025, 0.05, 1))
	var strength: float = 0.50 if style["light"] else 0.38
	if tube.selected:
		strength = 0.26 if style["light"] else 0.20
	mat.set_shader_parameter("strength", strength)
	mat.set_shader_parameter("stretch", Vector2(1.02, 2.35))
	mat.set_shader_parameter("focus", Vector2(0.5, 0.32))
	shadow.material = mat
	add_child(shadow)


func _layer(index: int, amount: float = 0.25) -> Dictionary:
	return {
		"color": style["liquids"][index],
		"amount": amount,
		"pattern": index,
	}


func _add_backbuffer() -> void:
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	copy.z_index = 10
	add_child(copy)


func _frosted(rect: Rect2, radius: float, tint: Color) -> ColorRect:
	var panel := ColorRect.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = 12
	var mat := ShaderMaterial.new()
	mat.shader = FROST_SHADER
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("panel_size", rect.size)
	mat.set_shader_parameter("radius", radius)
	mat.set_shader_parameter("light_ui", 1.0 if style["light"] else 0.0)
	mat.set_shader_parameter("blur_mix", 0.26)
	mat.set_shader_parameter("blur_px", 7.0)
	panel.material = mat
	add_child(panel)
	return panel


func _tool_button(parent: Control, slot: int, text: String, icon: String, count: int) -> void:
	var pad := 16.0
	var gap := 12.0
	var bw := (parent.size.x - pad * 2.0 - gap * 3.0) / 4.0
	var bh := parent.size.y - pad * 2.0
	var root := Control.new()
	root.position = Vector2(pad + slot * (bw + gap), pad)
	root.size = Vector2(bw, bh)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(root)

	var plate := Panel.new()
	plate.size = root.size
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	if style["light"]:
		sb.bg_color = Color(1, 1, 1, 0.62)
		sb.border_color = Color(1, 1, 1, 0.85)
	else:
		sb.bg_color = Color(1, 1, 1, 0.08)
		sb.border_color = Color(1, 1, 1, 0.16)
	sb.set_corner_radius_all(28)
	sb.set_border_width_all(2)
	plate.add_theme_stylebox_override("panel", sb)
	root.add_child(plate)

	var icon_rect := TextureRect.new()
	icon_rect.texture = Icons.texture(icon)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.size = Vector2(48, 48)
	icon_rect.position = Vector2((bw - 48.0) * 0.5, 18)
	icon_rect.modulate = style["text"]
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(icon_rect)

	var label := Label.new()
	label.text = text
	label.position = Vector2(4, 74)
	label.size = Vector2(bw - 8.0, 42)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", style["text"])
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(label)

	if count >= 0:
		var badge := Panel.new()
		badge.position = Vector2(bw - 38.0, 8)
		badge.size = Vector2(28, 28)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bb := StyleBoxFlat.new()
		bb.bg_color = style["accent"]
		bb.set_corner_radius_all(14)
		badge.add_theme_stylebox_override("panel", bb)
		root.add_child(badge)
		var count_label := Label.new()
		count_label.text = str(count)
		count_label.size = badge.size
		count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		count_label.add_theme_font_size_override("font_size", 15)
		count_label.add_theme_color_override("font_color", style["accent_text"])
		count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(count_label)


func _solid_button(parent: Control, rect: Rect2, text: String) -> void:
	var button := Panel.new()
	button.position = rect.position
	button.size = rect.size
	button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = style["accent"]
	sb.set_corner_radius_all(36)
	sb.shadow_color = Color(style["accent"], 0.35)
	sb.shadow_size = 18
	sb.shadow_offset = Vector2(0, 6)
	button.add_theme_stylebox_override("panel", sb)
	parent.add_child(button)
	var label := Label.new()
	label.text = text
	label.size = rect.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 40)
	label.add_theme_color_override("font_color", style["accent_text"])
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(label)


func _centered(parent: Control, text: String, y: float, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.position = Vector2(0, y)
	label.size = Vector2(parent.size.x, font_size + 16)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)


func _centered_abs(text: String, rect: Rect2, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 12
	add_child(label)


func _stars(parent: Control, at: Vector2) -> void:
	var root := Node2D.new()
	root.position = at
	parent.add_child(root)
	for i in 3:
		var scale := 1.18 if i == 1 else 0.92
		var y := -8.0 if i == 1 else 0.0
		var glow := Polygon2D.new()
		glow.polygon = _star(30.0 * scale, 13.0 * scale)
		glow.position = Vector2((i - 1) * 86.0, y)
		glow.color = Color(style["accent"], 0.28)
		root.add_child(glow)
		var star := Polygon2D.new()
		star.polygon = _star(22.0 * scale, 9.2 * scale)
		star.position = glow.position
		star.color = style["accent"]
		root.add_child(star)


func _confetti(z: int, avoid: Rect2, count: int, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var colors: Array = style["liquids"].duplicate()
	colors.append(style["accent"])
	colors.append(Color(1, 1, 1, 1))
	var made := 0
	var guard := 0
	while made < count and guard < count * 30:
		guard += 1
		var p := Vector2(rng.randf_range(20, 1060), rng.randf_range(30, 1880))
		if avoid.size != Vector2.ZERO and avoid.has_point(p):
			continue
		add_child(_confetti_piece(p, rng, colors, z))
		made += 1


func _front_confetti(card: Rect2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var colors: Array = style["liquids"].duplicate()
	colors.append(style["accent"])
	colors.append(Color.WHITE)
	var safe := card.grow(-56)
	var made := 0
	var guard := 0
	while made < 26 and guard < 400:
		guard += 1
		var p := Vector2(rng.randf_range(12, 1068), rng.randf_range(24, 1890))
		if safe.has_point(p):
			continue
		# Keep the lower corners lively without covering the button.
		add_child(_confetti_piece(p, rng, colors, 14))
		made += 1


func _confetti_piece(p: Vector2, rng: RandomNumberGenerator, colors: Array, z: int) -> Polygon2D:
	var piece := Polygon2D.new()
	var roll := rng.randi() % 3
	if roll == 0:
		var w := rng.randf_range(7.0, 13.0)
		var h := rng.randf_range(14.0, 26.0)
		piece.polygon = PackedVector2Array([
			Vector2(-w, -h * 0.5), Vector2(w, -h * 0.5), Vector2(w, h * 0.5), Vector2(-w, h * 0.5)
		])
	elif roll == 1:
		piece.polygon = _ngon(rng.randf_range(6.0, 11.0), 9)
	else:
		piece.polygon = _star(rng.randf_range(7.0, 12.0), rng.randf_range(3.0, 5.0))
	piece.position = p
	piece.rotation = rng.randf() * TAU
	var col: Color = colors[rng.randi() % colors.size()]
	col.a = rng.randf_range(0.88, 1.0)
	piece.color = col
	piece.z_index = z
	return piece


func _star(outer: float, inner: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var radius := outer if i % 2 == 0 else inner
		var ang := -PI * 0.5 + float(i) * TAU / 10.0
		pts.append(Vector2(cos(ang), sin(ang)) * radius)
	return pts


func _ngon(radius: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var ang := TAU * float(i) / float(n)
		pts.append(Vector2(cos(ang), sin(ang)) * radius)
	return pts


func _make_style(id: String) -> Dictionary:
	if id == "porcelain":
		return {
			"id": "porcelain",
			"light": true,
			"bg_top": Color("F3D9C6"),
			"bg_mid": Color("E7D0E6"),
			"bg_bot": Color("C9E0F0"),
			"orb_a": Color("E8896A"),
			"orb_b": Color("7EB0E0"),
			"orb_c": Color("C49AD4"),
			"orb_a_pos": Vector2(0.02, 0.12),
			"orb_b_pos": Vector2(1.02, 0.08),
			"orb_c_pos": Vector2(0.72, 0.92),
			"spot": 0.05,
			"vignette": 0.10,
			"panel": Color("FFF9F4"),
			"text": Color("243044"),
			"muted": Color("5C6B7A"),
			"accent": Color("E36A4F"),
			"accent_text": Color("FFFFFF"),
			"dim": Color(0.20, 0.14, 0.12, 0.28),
			"liquids": [
				Color("F04444"),
				Color("F07818"),
				Color("E6B422"),
				Color("14B86A"),
				Color("12C4B8"),
				Color("3A74F0"),
				Color("8B5CF6"),
				Color("F04B9A"),
			],
		}
	return {
		"id": "twilight",
		"light": false,
		"bg_top": Color("141028"),
		"bg_mid": Color("1B2A4A"),
		"bg_bot": Color("102838"),
		"orb_a": Color(0.48, 0.30, 0.75, 0.62),
		"orb_b": Color(0.12, 0.62, 0.58, 0.48),
		"orb_c": Color(0.78, 0.48, 0.22, 0.28),
		"orb_a_pos": Vector2(0.10, 0.14),
		"orb_b_pos": Vector2(0.92, 0.70),
		"orb_c_pos": Vector2(0.42, 1.04),
		"spot": 0.07,
		"vignette": 0.32,
		"panel": Color("161E34"),
		"text": Color("F7F4EE"),
		"muted": Color("C5CEDA"),
		"accent": Color("F0C14D"),
		"accent_text": Color("2A2112"),
		"dim": Color(0.03, 0.04, 0.08, 0.28),
		"liquids": [
			Color("FF4D4D"),
			Color("FF8A1E"),
			Color("FFE14A"),
			Color("22D37A"),
			Color("1FE0D0"),
			Color("4C86FF"),
			Color("A06BFF"),
			Color("FF5CAD"),
		],
	}


func _force_phone_window() -> void:
	var win := get_window()
	win.mode = Window.MODE_WINDOWED
	win.borderless = true
	win.content_scale_size = Vector2i(1080, 1920)
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	win.size = Vector2i(1080, 1920)
	win.position = Vector2i(0, 0)


func _capture_sequence() -> void:
	_capturing = true
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var jobs: Array[Array] = [
		["twilight", "play"],
		["twilight", "closeup"],
		["twilight", "pour"],
		["twilight", "win"],
		["porcelain", "play"],
		["porcelain", "closeup"],
		["porcelain", "pour"],
		["porcelain", "win"],
	]
	var out_dirs: Array[String] = [
		ProjectSettings.globalize_path("res://docs/previews"),
		"/opt/cursor/artifacts",
	]
	for dir_path in out_dirs:
		DirAccess.make_dir_recursive_absolute(dir_path)
	print("window ", get_window().size, " visible ", get_viewport().get_visible_rect().size)
	for job in jobs:
		var shot := "%s-%s" % [job[0], job[1]]
		if only != "" and shot != only:
			continue
		style_name = job[0]
		mode = job[1]
		_rebuild()
		for _i in 8:
			await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		if image == null or image.get_width() == 0:
			print("CAPTURE EMPTY ", shot)
			continue
		image = _fit_phone(image)
		var sample := image.get_pixel(mini(540, image.get_width() - 1), mini(400, image.get_height() - 1))
		for dir_path in out_dirs:
			var path := dir_path.path_join(shot + ".png")
			var err := image.save_png(path)
			print("CAPTURE ", path, " ", image.get_width(), "x", image.get_height(), " err", err, " px", sample)
	print("CAPTURES DONE")
	get_tree().quit()


func _fit_phone(image: Image) -> Image:
	if image.get_width() == 1080 and image.get_height() == 1920:
		return image
	print("resizing framebuffer ", image.get_width(), "x", image.get_height())
	if image.get_width() >= 1080 and image.get_height() >= 1920:
		var x := (image.get_width() - 1080) >> 1
		var y := (image.get_height() - 1920) >> 1
		return image.get_region(Rect2i(x, y, 1080, 1920))
	image.resize(1080, 1920, Image.INTERPOLATE_LANCZOS)
	return image
