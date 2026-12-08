extends Node2D

## Lumina Vials. Twilight Glass, portrait, tap to pour.

const Factory := preload("res://scripts/core/level_factory.gd")
const WaterSortScript := preload("res://scripts/core/water_sort.gd")
const PaletteScript := preload("res://scripts/core/palette.gd")
const TubeScript := preload("res://scripts/tube_view.gd")
const StreamScript := preload("res://scripts/stream_view.gd")
const Icons := preload("res://scripts/icon_set.gd")
const SfxScript := preload("res://scripts/audio/procedural_sfx.gd")
const BG := preload("res://shaders/background.gdshader")
const FROST := preload("res://shaders/frosted_panel.gdshader")
const RADIAL := preload("res://shaders/radial_fx.gdshader")

const SCREEN := Vector2(1080, 1920)
const SAVE_PATH := "user://luminavials.cfg"

const BG_TOP := Color("05040C")
const BG_MID := Color("070D16")
const BG_BOT := Color("04070C")
const PANEL := Color("0C1220")
const TEXT := Color("F7F4EE")
const MUTED := Color("A9B4C4")
const ACCENT := Color("F0C14D")
const ACCENT_INK := Color("2A2112")

var _model = null
var _level := 1
var _moves := 0
var _patterns := false
var _selected := -1
var _busy := false
var _views: Array = []
var _shadows: Array = []
var _slots: Array[Vector2] = []
var _tube_size := Vector2(188, 520)
var _lift := 46.0
var _sfx = null
var _level_label: Label
var _moves_label: Label
var _undo_count: Label
var _extra_count: Label
var _pattern_state: Label
var _win_layer: CanvasLayer
var _capturing := false
var _shot_name := ""


func _ready() -> void:
	Input.emulate_mouse_from_touch = true
	_sfx = SfxScript.new()
	_model = WaterSortScript.new()
	_build_background()
	_build_hud()
	_capturing = "--shots" in OS.get_cmdline_user_args()
	if _capturing:
		_force_phone_window()
		_run_shots()
	else:
		_boot()


func _boot() -> void:
	if not _load_save():
		_start_level(1, false)
	_refresh_hud()


func _unhandled_input(event: InputEvent) -> void:
	if _busy or _win_layer != null:
		return
	var pressed := false
	var at := Vector2.ZERO
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		pressed = mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT
		at = mouse.position
	elif event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_U:
				_on_undo()
			KEY_R:
				_on_restart()
			KEY_H:
				_on_hint()
			KEY_E:
				_on_extra()
			KEY_P:
				_on_patterns()
		return
	else:
		return
	if not pressed:
		return
	var hit := _hit_tube(at)
	if hit >= 0:
		_on_tube(hit)


func _notification(what: int) -> void:
	if _capturing:
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save()


func _start_level(level: int, keep_moves: bool) -> void:
	_level = level
	if not keep_moves:
		_moves = 0
	_selected = -1
	var built: Dictionary = Factory.make(level)
	_model.load_level(built["tubes"], int(built["capacity"]), 1)
	_hide_win()
	_relayout()
	_refresh_hud()


func _resume(data: Dictionary) -> void:
	_level = int(data["level"])
	_moves = int(data.get("moves", 0))
	_patterns = bool(data.get("patterns", false))
	_selected = -1
	_model.capacity = int(data["capacity"])
	_model.tubes = data["tubes"]
	_model.initial_tubes = data["initial"]
	_model.extra_left = int(data["extra"])
	_model.initial_extra = int(data["initial_extra"])
	_model.undo_stack = data["undo"]
	_hide_win()
	_relayout()
	_refresh_hud()


func _on_tube(index: int) -> void:
	if _model.is_complete_index(index):
		_play(_sfx.select_stream)
		return
	if _model.tubes[index].is_empty() and _selected < 0:
		return
	if _selected < 0:
		_set_selected(index)
		_play(_sfx.select_stream)
		_buzz(12)
		return
	if _selected == index:
		_set_selected(-1)
		_play(_sfx.select_stream)
		return
	if _model.can_pour(_selected, index) > 0:
		var src := _selected
		_animate_pour(src, index)
		return
	if _model.tubes[index].is_empty():
		_shake(index)
		return
	_set_selected(index)
	_play(_sfx.select_stream)
	_buzz(12)


func _set_selected(index: int) -> void:
	var previous := _selected
	_selected = index
	if previous >= 0 and previous < _views.size():
		_views[previous].sync(_layers_for(previous), _model.is_complete_index(previous), false, _patterns)
		_views[previous].z_index = 1
		_move_view(previous, _slots[previous], 0.16)
	if index >= 0:
		_views[index].sync(_layers_for(index), false, true, _patterns)
		_views[index].z_index = 4
		_move_view(index, _slots[index] + Vector2(0, -_lift), 0.16)


func _animate_pour(src: int, dst: int) -> void:
	_busy = true
	var amount: int = _model.can_pour(src, dst)
	var color: int = int(_model.tubes[src][_model.tubes[src].size() - 1])
	var before := WaterSortScript.duplicate_tubes(_model.tubes)
	_model.pour(src, dst)
	_moves += 1
	_play(_sfx.pour_stream)
	_buzz(22)
	_refresh_hud()

	var src_view = _views[src]
	var dst_view = _views[dst]
	var dir := 1.0 if _slots[dst].x >= _slots[src].x else -1.0
	var tilt := deg_to_rad(102.0) * dir
	src_view.rotation = tilt
	var lip: Vector2 = src_view.pour_lip_local()
	var mouth: Vector2 = dst_view.to_global(dst_view.mouth_local())
	var final_pos: Vector2 = mouth + Vector2(dir * 8.0, -62.0) - lip.rotated(tilt)
	src_view.rotation = 0.0
	src_view.z_index = 6
	await _glide(src_view, final_pos, tilt, 0.34)

	var stream = StreamScript.new()
	add_child(stream)
	var duration := clampf(0.16 * float(amount) + 0.18, 0.34, 0.72)
	var elapsed := 0.0
	var grabbed := false
	while elapsed < duration:
		var p := clampf(elapsed / duration, 0.0, 1.0)
		_show_flow(src, dst, before, color, amount, p)
		src_view.rotation = tilt
		var lip_now: Vector2 = src_view.to_global(src_view.pour_lip_local())
		var mouth_now: Vector2 = dst_view.to_global(dst_view.mouth_local())
		stream.present(lip_now + Vector2(0, 6), mouth_now + Vector2(0, 20), PaletteScript.color_of(color))
		if _shot_name != "" and p >= 0.46 and not grabbed:
			grabbed = true
			await _frames(2)
			_grab(_shot_name)
			_shot_name = ""
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	stream.queue_free()
	_show_flow(src, dst, before, color, amount, 1.0)

	var landed: bool = _model.is_complete_index(dst)
	_views[dst].sync(_layers_for(dst), landed, false, _patterns)
	if landed:
		_play(_sfx.complete_stream)
		_buzz(36)
	await _glide(src_view, _slots[src], 0.0, 0.28)
	src_view.z_index = 1
	src_view.rotation = 0.0
	_selected = -1
	_views[src].sync(_layers_for(src), _model.is_complete_index(src), false, _patterns)
	_views[src].position = _slots[src]
	_refresh_hud()
	_save()
	if _model.is_win():
		await get_tree().create_timer(0.45).timeout
		_play(_sfx.win_stream)
		_buzz(55)
		_show_win()
	_busy = false


func _show_flow(src: int, dst: int, before: Array, color: int, amount: int, p: float) -> void:
	var poured := float(amount) * p
	_views[src].sync(
		PaletteScript.layers_pouring_out(before[src], _model.capacity, poured),
		false, true, _patterns
	)
	_views[dst].sync(
		PaletteScript.layers_pouring_in(before[dst], _model.capacity, color, poured),
		false, false, _patterns
	)


func _glide(view, target: Vector2, rotation_to: float, duration: float) -> void:
	var from: Vector2 = view.position
	var rot_from: float = view.rotation
	var elapsed := 0.0
	while elapsed < duration:
		var e := _ease(elapsed / duration)
		view.position = from.lerp(target, e)
		view.rotation = lerpf(rot_from, rotation_to, e)
		view.sync(view.layers, view.complete, view.selected, _patterns)
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	view.position = target
	view.rotation = rotation_to
	view.sync(view.layers, view.complete, view.selected, _patterns)


func _ease(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


func _layers_for(index: int) -> Array:
	return PaletteScript.layers_for(_model.tubes[index], _model.capacity)


func _relayout() -> void:
	var count: int = _model.tubes.size()
	_slots = _layout_slots(count)
	while _views.size() < count:
		var view = TubeScript.new()
		add_child(view)
		_views.append(view)
	while _views.size() > count:
		var extra = _views.pop_back()
		extra.queue_free()
	for shadow in _shadows:
		shadow.queue_free()
	_shadows.clear()
	for i in count:
		var view = _views[i]
		view.tube_size = _tube_size
		view.rotation = 0.0
		view.scale = Vector2.ONE
		view.z_index = 1
		view.position = _slots[i]
		view.sync(_layers_for(i), _model.is_complete_index(i), false, _patterns)
		_shadows.append(_make_shadow(_slots[i]))


func _layout_slots(count: int) -> Array[Vector2]:
	var rows := 1
	if count > 5:
		rows = 2
	if count > 10:
		rows = 3
	var per := int(ceil(float(count) / float(rows)))
	var margin := 40.0
	var gap := 16.0
	var avail := SCREEN.x - margin * 2.0
	var width := minf((avail - gap * float(per - 1)) / float(per), 210.0)
	var height := clampf(width * 2.75, 300.0, 560.0)
	_tube_size = Vector2(width, height)
	_lift = clampf(height * 0.09, 28.0, 64.0)
	var row_gap := 28.0
	var total_h := float(rows) * height + float(rows - 1) * row_gap
	var top := 250.0
	var bottom := 1660.0
	var y_start := top + maxf(0.0, (bottom - top - total_h) * 0.45) + height * 0.5
	var slots: Array[Vector2] = []
	var index := 0
	for row in rows:
		var n := mini(per, count - index)
		var row_w := float(n) * width + float(n - 1) * gap
		var x := (SCREEN.x - row_w) * 0.5 + width * 0.5
		var y := y_start + float(row) * (height + row_gap)
		for _i in n:
			slots.append(Vector2(x, y))
			x += width + gap
			index += 1
	return slots


func _make_shadow(slot: Vector2) -> ColorRect:
	var w := _tube_size.x * 0.86
	var h := maxf(22.0, _tube_size.x * 0.22)
	var shadow := ColorRect.new()
	shadow.size = Vector2(w, h)
	shadow.position = slot + Vector2(-w * 0.5, _tube_size.y * 0.46)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.z_index = 0
	var mat := ShaderMaterial.new()
	mat.shader = RADIAL
	mat.set_shader_parameter("tint", Color(0, 0, 0, 1))
	mat.set_shader_parameter("strength", 0.45)
	mat.set_shader_parameter("stretch", Vector2(1.0, 2.4))
	mat.set_shader_parameter("focus", Vector2(0.5, 0.35))
	shadow.material = mat
	add_child(shadow)
	return shadow


func _move_view(index: int, target: Vector2, duration: float) -> void:
	var view = _views[index]
	var tween := create_tween()
	tween.tween_property(view, "position", target, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _shake(index: int) -> void:
	var view = _views[index]
	var home: Vector2 = view.position
	var tween := create_tween()
	tween.tween_property(view, "position:x", home.x + 10, 0.05)
	tween.tween_property(view, "position:x", home.x - 8, 0.05)
	tween.tween_property(view, "position:x", home.x, 0.05)


func _hit_tube(at: Vector2) -> int:
	for i in range(_views.size() - 1, -1, -1):
		var view = _views[i]
		var half: Vector2 = view.tube_size * 0.5
		var rect := Rect2(view.global_position - half, view.tube_size)
		if rect.grow(8).has_point(at):
			return i
	return -1


func _on_undo() -> void:
	if _busy or _win_layer != null or not _model.undo():
		return
	_selected = -1
	_moves = maxi(0, _moves - 1)
	_play(_sfx.select_stream)
	_buzz(10)
	_relayout()
	_refresh_hud()
	_save()


func _on_extra() -> void:
	if _busy or _win_layer != null or not _model.add_extra_tube():
		return
	_selected = -1
	_play(_sfx.select_stream)
	_buzz(16)
	_relayout()
	_refresh_hud()
	_save()


func _on_restart() -> void:
	if _busy or _win_layer != null:
		return
	_model.restart()
	_selected = -1
	_moves = 0
	_play(_sfx.select_stream)
	_relayout()
	_refresh_hud()
	_save()


func _on_hint() -> void:
	if _busy or _win_layer != null or _model.is_win():
		return
	var hint: Array = Factory.solve(_model.tubes, _model.capacity, 22)
	if hint.is_empty():
		_shake_button(_hint_button)
		return
	var move: Dictionary = hint[0]
	_set_selected(int(move["src"]))
	_pulse(_views[int(move["dst"])])
	_play(_sfx.select_stream)
	_buzz(14)


var _hint_button: Button


func _on_patterns() -> void:
	_patterns = not _patterns
	_pattern_state.text = "On" if _patterns else "Off"
	for i in _views.size():
		_views[i].sync(_layers_for(i), _model.is_complete_index(i), i == _selected, _patterns)
	_save()


func _on_next() -> void:
	_level += 1
	_moves = 0
	_start_level(_level, false)
	_save()


func _on_replay() -> void:
	_hide_win()
	_on_restart()


func _pulse(view) -> void:
	view.scale = Vector2.ONE
	var tween := create_tween()
	tween.tween_property(view, "scale", Vector2(1.07, 1.07), 0.14)
	tween.tween_property(view, "scale", Vector2.ONE, 0.16)


func _shake_button(button: Button) -> void:
	if button == null:
		return
	var home := button.position
	var tween := create_tween()
	tween.tween_property(button, "position:x", home.x + 8, 0.04)
	tween.tween_property(button, "position:x", home.x - 6, 0.04)
	tween.tween_property(button, "position:x", home.x, 0.04)


func _build_background() -> void:
	var bg := ColorRect.new()
	bg.position = Vector2.ZERO
	bg.size = SCREEN
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.z_index = -5
	var mat := ShaderMaterial.new()
	mat.shader = BG
	mat.set_shader_parameter("top_col", BG_TOP)
	mat.set_shader_parameter("mid_col", BG_MID)
	mat.set_shader_parameter("bot_col", BG_BOT)
	mat.set_shader_parameter("orb_a", Color(0.10, 0.05, 0.20, 0.7))
	mat.set_shader_parameter("orb_b", Color(0.02, 0.06, 0.14, 0.65))
	mat.set_shader_parameter("orb_c", Color(0.07, 0.04, 0.02, 0.4))
	mat.set_shader_parameter("orb_a_pos", Vector2(0.15, 0.12))
	mat.set_shader_parameter("orb_b_pos", Vector2(0.9, 0.78))
	mat.set_shader_parameter("orb_c_pos", Vector2(0.4, 1.05))
	mat.set_shader_parameter("spot_strength", 0.018)
	mat.set_shader_parameter("vignette", 0.62)
	mat.set_shader_parameter("orb_mix", 0.0)
	bg.material = mat
	add_child(bg)


func _build_hud() -> void:
	var chip := _frosted(Rect2(300, 52, 480, 108), 40.0)
	var mark := TextureRect.new()
	mark.texture = Icons.texture("vial")
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.size = Vector2(30, 48)
	mark.position = Vector2(108, 30)
	mark.modulate = ACCENT
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(mark)
	_level_label = _label(chip, "Level  1", Vector2(150, 22), Vector2(280, 64), 42, TEXT)

	_moves_label = _label(self, "0 moves", Vector2(300, 168), Vector2(480, 36), 22, MUTED)
	_moves_label.z_index = 20
	_moves_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var pill := _frosted(Rect2(820, 52, 220, 108), 40.0)
	var picon := TextureRect.new()
	picon.texture = Icons.texture("patterns")
	picon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picon.size = Vector2(34, 34)
	picon.position = Vector2(18, 37)
	picon.modulate = TEXT
	picon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(picon)
	_label(pill, "Patterns", Vector2(60, 16), Vector2(140, 30), 16, MUTED)
	_pattern_state = _label(pill, "Off", Vector2(60, 46), Vector2(140, 42), 28, TEXT)
	var pattern_button := Button.new()
	pattern_button.position = Vector2.ZERO
	pattern_button.size = pill.size
	pattern_button.flat = true
	pattern_button.pressed.connect(_on_patterns)
	pill.add_child(pattern_button)

	var bar := _frosted(Rect2(36, 1700, 1008, 172), 40.0)
	_undo_count = _tool(bar, 0, "Undo", "undo", "0")
	_extra_count = _tool(bar, 1, "Extra tube", "extra", "1")
	_tool(bar, 2, "Restart", "restart", "")
	_hint_button = _tool_button_only(bar, 3, "Hint", "hint")


func _tool(parent: Control, slot: int, text: String, icon: String, count: String) -> Label:
	var button := _tool_button_only(parent, slot, text, icon)
	if slot == 0:
		button.pressed.connect(_on_undo)
	elif slot == 1:
		button.pressed.connect(_on_extra)
	elif slot == 2:
		button.pressed.connect(_on_restart)
	if count == "":
		return null
	var badge := Panel.new()
	badge.position = Vector2(button.size.x - 36, 8)
	badge.size = Vector2(28, 28)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = ACCENT
	box.set_corner_radius_all(14)
	badge.add_theme_stylebox_override("panel", box)
	button.add_child(badge)
	var label := _label(badge, count, Vector2.ZERO, badge.size, 15, ACCENT_INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _tool_button_only(parent: Control, slot: int, text: String, icon: String) -> Button:
	var pad := 14.0
	var gap := 12.0
	var bw := (parent.size.x - pad * 2.0 - gap * 3.0) / 4.0
	var bh := parent.size.y - pad * 2.0
	var button := Button.new()
	button.position = Vector2(pad + float(slot) * (bw + gap), pad)
	button.size = Vector2(bw, bh)
	button.focus_mode = Control.FOCUS_NONE
	button.text = ""
	var box := StyleBoxFlat.new()
	box.bg_color = Color(1, 1, 1, 0.06)
	box.border_color = Color(1, 1, 1, 0.14)
	box.set_border_width_all(2)
	box.set_corner_radius_all(26)
	button.add_theme_stylebox_override("normal", box)
	var down := box.duplicate()
	down.bg_color = Color(1, 1, 1, 0.14)
	button.add_theme_stylebox_override("pressed", down)
	button.add_theme_stylebox_override("hover", box)
	parent.add_child(button)
	var icon_rect := TextureRect.new()
	icon_rect.texture = Icons.texture(icon)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.size = Vector2(46, 46)
	icon_rect.position = Vector2((bw - 46.0) * 0.5, 14)
	icon_rect.modulate = TEXT
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(icon_rect)
	var label := _label(button, text, Vector2(4, 68), Vector2(bw - 8.0, 40), 20, TEXT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if text == "Hint":
		button.pressed.connect(_on_hint)
	return button


func _refresh_hud() -> void:
	_level_label.text = "Level  %d" % _level
	_moves_label.text = "%d move" % _moves if _moves == 1 else "%d moves" % _moves
	if _undo_count:
		_undo_count.text = str(_model.undo_stack.size())
	if _extra_count:
		_extra_count.text = str(_model.extra_left)
	if _pattern_state:
		_pattern_state.text = "On" if _patterns else "Off"


func _show_win() -> void:
	_hide_win()
	_win_layer = CanvasLayer.new()
	_win_layer.layer = 20
	add_child(_win_layer)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.35)
	dim.position = Vector2.ZERO
	dim.size = SCREEN
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_win_layer.add_child(dim)
	_confetti(_win_layer, 70)
	var card := _frosted_on(_win_layer, Rect2(70, 700, 940, 900), 48.0)
	_label(card, "Lumina Vials", Vector2(0, 42), Vector2(card.size.x, 40), 24, ACCENT).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stars(card, Vector2(card.size.x * 0.5, 150))
	var title := _label(card, "Hue harmony", Vector2(0, 210), Vector2(card.size.x, 90), 68, TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := _label(card, "Level %d is complete" % _level, Vector2(0, 310), Vector2(card.size.x, 44), 32, MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var flavor := _label(card, "Every colour found its vial.", Vector2(0, 362), Vector2(card.size.x, 40), 26, MUTED)
	flavor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var next := Button.new()
	next.position = Vector2(80, 460)
	next.size = Vector2(780, 124)
	next.text = "Next"
	next.focus_mode = Control.FOCUS_NONE
	next.add_theme_font_size_override("font_size", 40)
	next.add_theme_color_override("font_color", ACCENT_INK)
	var nb := StyleBoxFlat.new()
	nb.bg_color = ACCENT
	nb.set_corner_radius_all(36)
	nb.shadow_color = Color(ACCENT, 0.35)
	nb.shadow_size = 16
	next.add_theme_stylebox_override("normal", nb)
	next.add_theme_stylebox_override("hover", nb)
	next.add_theme_stylebox_override("pressed", nb)
	next.pressed.connect(_on_next)
	card.add_child(next)
	var replay := Button.new()
	replay.position = Vector2(80, 620)
	replay.size = Vector2(780, 70)
	replay.text = "Replay level"
	replay.flat = true
	replay.focus_mode = Control.FOCUS_NONE
	replay.add_theme_font_size_override("font_size", 28)
	replay.add_theme_color_override("font_color", ACCENT)
	replay.pressed.connect(_on_replay)
	card.add_child(replay)


func _hide_win() -> void:
	if _win_layer:
		_win_layer.queue_free()
		_win_layer = null


func _stars(parent: Control, at: Vector2) -> void:
	var root := Node2D.new()
	root.position = at
	parent.add_child(root)
	for i in 3:
		var sc := 1.15 if i == 1 else 0.9
		var star := Polygon2D.new()
		star.polygon = _star(22.0 * sc, 9.0 * sc)
		star.position = Vector2((i - 1) * 84.0, -6.0 if i == 1 else 0.0)
		star.color = ACCENT
		root.add_child(star)


func _star(outer: float, inner: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var radius := outer if i % 2 == 0 else inner
		var ang := -PI * 0.5 + float(i) * TAU / 10.0
		pts.append(Vector2(cos(ang), sin(ang)) * radius)
	return pts


func _confetti(layer: CanvasLayer, count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _level * 17 + 3
	for i in count:
		var piece := Polygon2D.new()
		var w := rng.randf_range(7.0, 13.0)
		var h := rng.randf_range(12.0, 24.0)
		if i % 3 == 1:
			piece.polygon = _star(rng.randf_range(6.0, 11.0), rng.randf_range(3.0, 5.0))
		else:
			piece.polygon = PackedVector2Array([
				Vector2(-w, -h * 0.5), Vector2(w, -h * 0.5), Vector2(w, h * 0.5), Vector2(-w, h * 0.5)
			])
		piece.position = Vector2(rng.randf_range(20, 1060), rng.randf_range(24, 1560))
		piece.rotation = rng.randf() * TAU
		piece.color = PaletteScript.COLORS[i % PaletteScript.COLORS.size()]
		piece.z_index = 2
		layer.add_child(piece)


func _frosted(rect: Rect2, radius: float) -> ColorRect:
	return _frosted_on(self, rect, radius)


func _frosted_on(parent: Node, rect: Rect2, radius: float) -> ColorRect:
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	copy.z_index = 15
	parent.add_child(copy)
	var panel := ColorRect.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.z_index = 16
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = FROST
	mat.set_shader_parameter("tint", PANEL)
	mat.set_shader_parameter("panel_size", rect.size)
	mat.set_shader_parameter("radius", radius)
	mat.set_shader_parameter("light_ui", 0.0)
	mat.set_shader_parameter("blur_mix", 0.22)
	mat.set_shader_parameter("blur_px", 6.0)
	panel.material = mat
	parent.add_child(panel)
	return panel


func _label(parent: Node, text: String, pos: Vector2, size: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.position = pos
	label.size = size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _play(stream: AudioStreamWAV) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func _buzz(ms: int) -> void:
	Input.vibrate_handheld(ms)


func _save() -> void:
	if _capturing or _model == null:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("game", "level", _level)
	cfg.set_value("game", "moves", _moves)
	cfg.set_value("game", "patterns", _patterns)
	cfg.set_value("game", "capacity", _model.capacity)
	cfg.set_value("game", "tubes", _model.tubes)
	cfg.set_value("game", "initial", _model.initial_tubes)
	cfg.set_value("game", "extra", _model.extra_left)
	cfg.set_value("game", "initial_extra", _model.initial_extra)
	cfg.set_value("game", "undo", _model.undo_stack)
	cfg.save(SAVE_PATH)


func _load_save() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return false
	var tubes = _as_tubes(cfg.get_value("game", "tubes", []))
	var initial = _as_tubes(cfg.get_value("game", "initial", []))
	if tubes.is_empty() or initial.is_empty():
		return false
	var undo_raw = cfg.get_value("game", "undo", [])
	var undo: Array = []
	for snap in undo_raw:
		if snap is Dictionary and snap.has("tubes"):
			undo.append({
				"tubes": _as_tubes(snap["tubes"]),
				"extra_left": int(snap.get("extra_left", 1)),
			})
	_resume({
		"level": int(cfg.get_value("game", "level", 1)),
		"moves": int(cfg.get_value("game", "moves", 0)),
		"patterns": bool(cfg.get_value("game", "patterns", false)),
		"capacity": int(cfg.get_value("game", "capacity", 4)),
		"tubes": tubes,
		"initial": initial,
		"extra": int(cfg.get_value("game", "extra", 1)),
		"initial_extra": int(cfg.get_value("game", "initial_extra", 1)),
		"undo": undo,
	})
	return true


func _as_tubes(raw) -> Array:
	var out: Array = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for tube in raw:
		var copy: Array = []
		if typeof(tube) == TYPE_ARRAY:
			for color in tube:
				copy.append(int(color))
		out.append(copy)
	return out


func _present_solved(level: int) -> void:
	var built: Dictionary = Factory.make(level)
	_level = level
	_model.load_level(built["tubes"], int(built["capacity"]), 1)
	for move in built["known"]:
		WaterSortScript.apply_pour(_model.tubes, _model.capacity, int(move["src"]), int(move["dst"]))
	_moves = built["known"].size()
	_selected = -1
	_relayout()
	_refresh_hud()
	_show_win()


func _first_pour() -> Vector2i:
	for src in _model.tubes.size():
		for dst in _model.tubes.size():
			if _model.can_pour(src, dst) > 0:
				return Vector2i(src, dst)
	return Vector2i(-1, -1)


func _run_shots() -> void:
	await _frames(2)
	_start_level(1, false)
	await _frames(8)
	_grab("twilight-early")
	_start_level(36, false)
	await _frames(8)
	_grab("twilight-hard")
	_start_level(3, false)
	await _frames(4)
	var pour := _first_pour()
	_shot_name = "twilight-pour"
	if pour.x >= 0:
		await _animate_pour(pour.x, pour.y)
	if _shot_name != "":
		_grab("twilight-pour")
		_shot_name = ""
	_present_solved(5)
	await _frames(8)
	_grab("twilight-win")
	print("SHOTS DONE")
	get_tree().quit()


func _frames(count: int) -> void:
	for _i in count:
		await RenderingServer.frame_post_draw


func _grab(shot: String) -> void:
	var image := get_viewport().get_texture().get_image()
	if image == null:
		print("SHOT EMPTY ", shot)
		return
	if image.get_width() != 1080 or image.get_height() != 1920:
		if image.get_width() >= 1080 and image.get_height() >= 1920:
			var x := (image.get_width() - 1080) >> 1
			var y := (image.get_height() - 1920) >> 1
			image = image.get_region(Rect2i(x, y, 1080, 1920))
		else:
			image.resize(1080, 1920, Image.INTERPOLATE_LANCZOS)
	var dirs: Array[String] = [
		ProjectSettings.globalize_path("res://docs/previews"),
		"/opt/cursor/artifacts",
	]
	for dir_path in dirs:
		DirAccess.make_dir_recursive_absolute(dir_path)
		var path := dir_path.path_join(shot + ".png")
		var err := image.save_png(path)
		print("SHOT ", path, " ", image.get_width(), "x", image.get_height(), " err", err)


func _force_phone_window() -> void:
	var win := get_window()
	win.mode = Window.MODE_WINDOWED
	win.borderless = true
	win.content_scale_size = Vector2i(1080, 1920)
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	win.size = Vector2i(1080, 1920)
	win.position = Vector2i(0, 0)
