extends Node2D

## Lumina Vials. Twilight Glass, portrait, tap to pour.

const Factory := preload("res://scripts/core/level_factory.gd")
const CampaignScript := preload("res://scripts/core/campaign.gd")
const WaterSortScript := preload("res://scripts/core/water_sort.gd")
const PaletteScript := preload("res://scripts/core/palette.gd")
const TubeScript := preload("res://scripts/tube_view.gd")
const StreamScript := preload("res://scripts/stream_view.gd")
const Icons := preload("res://scripts/icon_set.gd")
const SfxScript := preload("res://scripts/audio/procedural_sfx.gd")
const BG := preload("res://shaders/background.gdshader")
const FROST := preload("res://shaders/frosted_panel.gdshader")
const FLAT := preload("res://shaders/panel_flat.gdshader")
const RADIAL := preload("res://shaders/radial_fx.gdshader")
const TraceLog := preload("res://scripts/trace_log.gd")
const AmbienceScript := preload("res://scripts/scene_ambience.gd")
const IslandScript := preload("res://scripts/island_view.gd")
const SplashScript := preload("res://scripts/splash_fill.gd")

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
var _scene_index := 0
var _level := 1
var _moves := 0
var _par := 1
var _patterns := false
var _progress: Dictionary = {}
var _session: Dictionary = {}
var _mode := "home"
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
var _home_layer: CanvasLayer
var _grid_layer: CanvasLayer
var _chrome: Array = []
var _bg_mat: ShaderMaterial
var _bg: ColorRect
var _hud_home: Control
var _hud_chip: Control
var _hud_pill: Control
var _hud_bar: Control
var _ambience = null
var _ambience_kind := ""
var _capturing := false
var _shot_name := ""
var _sound := true
var _music := true
var _vibration := true
var _music_player: AudioStreamPlayer
var _splash_layer: CanvasLayer
var _splash_root: Control
var _splash_tween: Tween
var _settings_layer: CanvasLayer
var _preview_scene := -1
var _preview_level := 1
var _splash_id := "classic"
var _soak_ran := false
var _music_hold := false


func _ready() -> void:
	Input.emulate_mouse_from_touch = true
	_ambience = AmbienceScript.new()
	_ambience.z_index = -3
	add_child(_ambience)
	_sfx = SfxScript.new()
	_music_player = AudioStreamPlayer.new()
	_music_player.stream = _sfx.music_stream
	_music_player.volume_db = -22.0
	add_child(_music_player)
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
	_load_save()
	var driver := ""
	if RenderingServer.has_method("get_current_rendering_driver_name"):
		driver = RenderingServer.get_current_rendering_driver_name()
	TraceLog.line("boot method=%s driver=%s user=%s" % [
		RenderingServer.get_current_rendering_method(),
		driver,
		OS.get_user_data_dir(),
	])
	# Play chrome samples the screen. Keep it hidden until a level starts,
	# including through the splash, so that copy is not live when home loads.
	_set_mode("home")
	_show_splash()


func _unhandled_input(event: InputEvent) -> void:
	if _mode != "play" or _busy or _win_layer != null:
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


func _process(_delta: float) -> void:
	if _mode != "play" or _ambience_kind != "rain":
		return
	var now := Time.get_ticks_msec() / 1000.0
	for view in _views:
		view.set_rain(1.0, now)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if not _capturing:
			_on_system_back()
		return
	if _capturing:
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save()
	elif what == NOTIFICATION_WM_SIZE_CHANGED:
		_layout_play_chrome()
		if _mode == "play":
			_relayout()


func _on_system_back() -> void:
	if _splash_layer:
		_close_splash()
		_show_home()
		_sync_music()
		return
	if _settings_layer:
		_hide_settings()
		return
	if _win_layer:
		_hide_win()
		_show_home()
		return
	if _mode == "grid" or _mode == "play":
		_on_home()
		return
	get_tree().quit()


func _start_level(scene: int, level: int, keep_moves: bool) -> void:
	TraceLog.line("play scene=%d level=%d" % [scene, level])
	_scene_index = scene
	_level = level
	if not keep_moves:
		_moves = 0
	_selected = -1
	var built: Dictionary = Factory.make(scene, level)
	if built.is_empty():
		_show_level_error()
		return
	_par = int(built.get("solution_length", 8))
	_model.load_level(built["tubes"], int(built["capacity"]), 1)
	_apply_mood(scene)
	_hide_win()
	_set_mode("play")
	_relayout()
	_refresh_hud()
	_save()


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
	TraceLog.line("tube %d" % index)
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
	if not await _glide(src_view, final_pos, tilt, 0.34):
		_busy = false
		return

	var stream = StreamScript.new()
	add_child(stream)
	var duration := clampf(0.16 * float(amount) + 0.18, 0.34, 0.72)
	var elapsed := 0.0
	var grabbed := false
	while elapsed < duration:
		if _mode != "play" or not is_instance_valid(src_view) or not is_instance_valid(dst_view):
			stream.queue_free()
			_busy = false
			return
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
	if _mode != "play":
		_busy = false
		return
	_show_flow(src, dst, before, color, amount, 1.0)

	var landed: bool = _model.is_complete_index(dst)
	_views[dst].sync(_layers_for(dst), landed, false, _patterns)
	if landed:
		_play(_sfx.complete_stream)
		_buzz(36)
	if not await _glide(src_view, _slots[src], 0.0, 0.28):
		_busy = false
		return
	src_view.z_index = 1
	src_view.rotation = 0.0
	_selected = -1
	_views[src].sync(_layers_for(src), _model.is_complete_index(src), false, _patterns)
	_views[src].position = _slots[src]
	_refresh_hud()
	_save()
	if _model.is_win():
		await get_tree().create_timer(0.45).timeout
		if _mode != "play":
			_busy = false
			return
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


func _glide(view, target: Vector2, rotation_to: float, duration: float) -> bool:
	if not is_instance_valid(view) or _mode != "play":
		return false
	var from: Vector2 = view.position
	var rot_from: float = view.rotation
	var elapsed := 0.0
	while elapsed < duration:
		if not is_instance_valid(view) or _mode != "play":
			return false
		var e := _ease(elapsed / duration)
		view.position = from.lerp(target, e)
		view.rotation = lerpf(rot_from, rotation_to, e)
		view.sync(view.layers, view.complete, view.selected, _patterns)
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	if not is_instance_valid(view):
		return false
	view.position = target
	view.rotation = rotation_to
	return true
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
	var view := _screen()
	var pad := _pad()
	var rows := 1
	if count > 5:
		rows = 2
	if count > 10:
		rows = 3
	var per := int(ceil(float(count) / float(rows)))
	var margin := pad.z + 12.0
	var gap := 16.0
	var avail := view.x - margin - pad.w - 12.0
	var width := minf((avail - gap * float(per - 1)) / float(per), 210.0)
	var top := pad.x + 210.0
	var bottom := view.y - pad.y - 210.0
	var row_gap := 22.0
	var max_h := (bottom - top - row_gap * float(rows - 1)) / float(rows)
	var height := minf(clampf(width * 2.75, 240.0, 560.0), max_h)
	_tube_size = Vector2(width, height)
	_lift = clampf(height * 0.09, 22.0, 64.0)
	var total_h := float(rows) * height + float(rows - 1) * row_gap
	var y_start := top + maxf(0.0, (bottom - top - total_h) * 0.45) + height * 0.5
	var slots: Array[Vector2] = []
	var index := 0
	for row in rows:
		var n := mini(per, count - index)
		var row_w := float(n) * width + float(n - 1) * gap
		var x := (view.x - row_w) * 0.5 + width * 0.5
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
	_set_patterns(not _patterns)


func _on_patterns_setting(on: bool) -> void:
	_set_patterns(on)


func _set_patterns(on: bool) -> void:
	_patterns = on
	if _pattern_state:
		_pattern_state.text = "On" if _patterns else "Off"
	for i in _views.size():
		_views[i].sync(_layers_for(i), _model.is_complete_index(i), i == _selected, _patterns)
	_save()


func _on_next() -> void:
	var scene := _scene_index
	var level := _level + 1
	if level > CampaignScript.LEVELS_PER_SCENE:
		scene += 1
		level = 1
	if scene >= CampaignScript.SCENE_COUNT:
		_show_home()
		return
	_start_level(scene, level, false)


func _on_home() -> void:
	_hide_win()
	_show_home()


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


func _screen() -> Vector2:
	var visible := get_viewport().get_visible_rect().size
	if visible.x < 2.0 or visible.y < 2.0:
		return SCREEN
	return visible


func _pad() -> Vector4:
	var view := _screen()
	var window := Vector2(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	var scale_x := view.x / maxf(window.x, 1.0)
	var scale_y := view.y / maxf(window.y, 1.0)
	var top := maxf(0.0, safe.position.y * scale_y)
	var left := maxf(0.0, safe.position.x * scale_x)
	var right := maxf(0.0, (window.x - safe.position.x - safe.size.x) * scale_x)
	var bottom := maxf(0.0, (window.y - safe.position.y - safe.size.y) * scale_y)
	return Vector4(maxf(top, 36.0), maxf(bottom, 28.0), maxf(left, 28.0), maxf(right, 28.0))


func _layout_play_chrome() -> void:
	var view := _screen()
	var pad := _pad()
	if _bg:
		_bg.size = view
	if _hud_home:
		_hud_home.position = Vector2(pad.z, pad.x)
	if _hud_pill:
		_hud_pill.position = Vector2(view.x - pad.w - _hud_pill.size.x, pad.x)
	if _hud_chip:
		_hud_chip.position = Vector2((view.x - _hud_chip.size.x) * 0.5, pad.x)
	if _moves_label:
		_moves_label.position = Vector2((view.x - _moves_label.size.x) * 0.5, pad.x + 118.0)
	if _hud_bar:
		_hud_bar.position = Vector2(pad.z, view.y - pad.y - _hud_bar.size.y)
		_hud_bar.size.x = maxf(320.0, view.x - pad.z - pad.w)
		_layout_tools(_hud_bar)


func _layout_tools(bar: Control) -> void:
	var buttons: Array[Button] = []
	for child in bar.get_children():
		if child is Button:
			buttons.append(child)
	if buttons.is_empty():
		return
	var pad := 14.0
	var gap := 12.0
	var bw := (bar.size.x - pad * 2.0 - gap * float(buttons.size() - 1)) / float(buttons.size())
	var bh := bar.size.y - pad * 2.0
	for i in buttons.size():
		buttons[i].position = Vector2(pad + float(i) * (bw + gap), pad)
		buttons[i].size = Vector2(bw, bh)


func _release_home_island() -> void:
	if _home_layer == null:
		return
	for child in _home_layer.get_children():
		if child is IslandView:
			child.release_texture()


func _show_level_error() -> void:
	_hide_win()
	_set_mode("home")
	var layer := CanvasLayer.new()
	layer.layer = 24
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.05, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var view := _screen()
	var card := _frosted_on(layer, Rect2(view.x * 0.5 - 420, view.y * 0.5 - 220, 840, 440), 36.0)
	var title := _label(card, "Level unavailable", Vector2(40, 48), Vector2(760, 80), 42, TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var body := _label(card, "This level could not be built. Head home and try another.", Vector2(60, 150), Vector2(720, 100), 26, MUTED)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var home := _gloss_button(card, Rect2(130, 280, 580, 110), "Home", "", ACCENT)
	home.pressed.connect(func() -> void:
		layer.queue_free()
		_show_home()
	)


func _build_background() -> void:
	var bg := ColorRect.new()
	bg.position = Vector2.ZERO
	bg.size = SCREEN
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.z_index = -5
	var mat := ShaderMaterial.new()
	mat.shader = BG
	_bg_mat = mat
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
	_bg = bg


func _build_hud() -> void:
	var chip := _frosted(Rect2(300, 52, 480, 108), 40.0)
	_hud_chip = chip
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
	_chrome.append(_moves_label)
	var home_pad := _frosted(Rect2(36, 52, 112, 108), 36.0)
	_hud_home = home_pad
	var home_icon := TextureRect.new()
	home_icon.texture = Icons.texture("home")
	home_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	home_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	home_icon.size = Vector2(48, 48)
	home_icon.position = Vector2(32, 30)
	home_icon.modulate = TEXT
	home_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home_pad.add_child(home_icon)
	var home_button := Button.new()
	home_button.position = Vector2.ZERO
	home_button.size = home_pad.size
	home_button.flat = true
	home_button.focus_mode = Control.FOCUS_NONE
	home_button.pressed.connect(_on_home)
	home_pad.add_child(home_button)

	var pill := _frosted(Rect2(820, 52, 220, 108), 40.0)
	_hud_pill = pill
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
	_hud_bar = bar
	_layout_play_chrome()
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
	badge.position = Vector2(button.size.x - 42, 6)
	badge.size = Vector2(34, 34)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = ACCENT
	box.set_corner_radius_all(17)
	badge.add_theme_stylebox_override("panel", box)
	button.add_child(badge)
	var label := _label(badge, count, Vector2.ZERO, badge.size, 18, ACCENT_INK)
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
	icon_rect.size = Vector2(58, 58)
	icon_rect.position = Vector2((bw - 58.0) * 0.5, 8)
	icon_rect.modulate = TEXT
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(icon_rect)
	var label := _label(button, text, Vector2(4, 72), Vector2(bw - 8.0, 40), 22, TEXT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if text == "Hint":
		button.pressed.connect(_on_hint)
	return button


func _refresh_hud() -> void:
	var scene_name: String = CampaignScript.scene_def(_scene_index)["name"]
	_level_label.text = "Level  %d" % _level
	var move_word := "move" if _moves == 1 else "moves"
	_moves_label.text = "%s   ·   %d %s" % [scene_name, _moves, move_word]
	if _undo_count:
		_undo_count.text = str(_model.undo_stack.size())
	if _extra_count:
		_extra_count.text = str(_model.extra_left)
	if _pattern_state:
		_pattern_state.text = "On" if _patterns else "Off"


func _show_win() -> void:
	var earned := CampaignScript.rate(_moves, _par)
	CampaignScript.record(_progress, _scene_index, _level, earned)
	if int(_session.get("scene", -2)) == _scene_index and int(_session.get("level", -2)) == _level:
		_session = {}
	_save()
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
	var view := _screen()
	var pad := _pad()
	var card_rect := Rect2((view.x - 940.0) * 0.5, clampf(view.y * 0.5 - 420.0, pad.x + 200.0, view.y - 980.0), 940, 860)
	_confetti(_win_layer, 48, Rect2(0, pad.x + 190.0, view.x, maxf(40.0, card_rect.position.y - pad.x - 200.0)))
	var card := _frosted_on(_win_layer, card_rect, 48.0)
	_label(card, "Lumina Vials", Vector2(0, 42), Vector2(card.size.x, 40), 24, ACCENT).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stars(card, Vector2(card.size.x * 0.5, 150), earned)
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


func _stars(parent: Control, at: Vector2, earned: int) -> void:
	var root := Node2D.new()
	root.position = at
	parent.add_child(root)
	for i in 3:
		var sc := 1.15 if i == 1 else 0.9
		var star := Polygon2D.new()
		star.polygon = _star(22.0 * sc, 9.0 * sc)
		star.position = Vector2((i - 1) * 84.0, -6.0 if i == 1 else 0.0)
		star.color = ACCENT if i < earned else Color(ACCENT, 0.28)
		root.add_child(star)


func _star(outer: float, inner: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var radius := outer if i % 2 == 0 else inner
		var ang := -PI * 0.5 + float(i) * TAU / 10.0
		pts.append(Vector2(cos(ang), sin(ang)) * radius)
	return pts


func _confetti(layer: CanvasLayer, count: int, band: Rect2) -> void:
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
		piece.position = Vector2(
			rng.randf_range(band.position.x + 16.0, band.end.x - 16.0),
			rng.randf_range(band.position.y, band.end.y)
		)
		piece.rotation = rng.randf() * TAU
		piece.color = PaletteScript.COLORS[i % PaletteScript.COLORS.size()]
		piece.z_index = 2
		layer.add_child(piece)


func _frosted(rect: Rect2, radius: float) -> ColorRect:
	return _frosted_on(self, rect, radius)


func _frosted_on(parent: Node, rect: Rect2, radius: float) -> ColorRect:
	var mobile := OS.has_feature("mobile")
	var copy: BackBufferCopy = null
	if not mobile:
		copy = BackBufferCopy.new()
		copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		copy.z_index = 15
		parent.add_child(copy)
	var panel := ColorRect.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.z_index = 16
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = FLAT if mobile else FROST
	mat.set_shader_parameter("tint", PANEL)
	mat.set_shader_parameter("panel_size", rect.size)
	mat.set_shader_parameter("radius", radius)
	if not mobile:
		mat.set_shader_parameter("light_ui", 0.0)
		mat.set_shader_parameter("blur_mix", 0.22)
		mat.set_shader_parameter("blur_px", 6.0)
	panel.material = mat
	parent.add_child(panel)
	if parent == self:
		if copy != null:
			_chrome.append(copy)
		_chrome.append(panel)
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
	if not _sound or stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func _buzz(ms: int) -> void:
	if not _vibration:
		return
	Input.vibrate_handheld(ms)


func _save() -> void:
	if _capturing or _model == null:
		return
	if _mode == "play" and CampaignScript.stars_of(_progress, _scene_index, _level) == 0:
		_session = {
			"scene": _scene_index,
			"level": _level,
			"moves": _moves,
			"par": _par,
			"patterns": _patterns,
			"capacity": _model.capacity,
			"tubes": _model.tubes,
			"initial": _model.initial_tubes,
			"extra": _model.extra_left,
			"initial_extra": _model.initial_extra,
			"undo": _model.undo_stack,
		}
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "patterns", _patterns)
	cfg.set_value("meta", "sound", _sound)
	cfg.set_value("meta", "music", _music)
	cfg.set_value("meta", "vibration", _vibration)
	for star_key in _progress.keys():
		cfg.set_value("stars", str(star_key), int(_progress[star_key]))
	if not _session.is_empty():
		cfg.set_value("session", "scene", int(_session["scene"]))
		cfg.set_value("session", "level", int(_session["level"]))
		cfg.set_value("session", "moves", int(_session["moves"]))
		cfg.set_value("session", "par", int(_session.get("par", 8)))
		cfg.set_value("session", "capacity", int(_session["capacity"]))
		cfg.set_value("session", "extra", int(_session["extra"]))
		cfg.set_value("session", "initial_extra", int(_session["initial_extra"]))
		cfg.set_value("session", "tubes", _session["tubes"])
		cfg.set_value("session", "initial", _session["initial"])
		cfg.set_value("session", "undo", _session["undo"])
	cfg.save(SAVE_PATH)


func _load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	_patterns = bool(cfg.get_value("meta", "patterns", false))
	_sound = bool(cfg.get_value("meta", "sound", true))
	_music = bool(cfg.get_value("meta", "music", true))
	_vibration = bool(cfg.get_value("meta", "vibration", true))
	_progress = {}
	if cfg.has_section("stars"):
		for star_key in cfg.get_section_keys("stars"):
			_progress[star_key] = int(cfg.get_value("stars", star_key))
	if not cfg.has_section("session"):
		return
	var tubes := _as_tubes(cfg.get_value("session", "tubes", []))
	var initial := _as_tubes(cfg.get_value("session", "initial", []))
	if tubes.is_empty():
		return
	var undo_raw = cfg.get_value("session", "undo", [])
	var undo: Array = []
	for snap in undo_raw:
		if snap is Dictionary and snap.has("tubes"):
			undo.append({
				"tubes": _as_tubes(snap["tubes"]),
				"extra_left": int(snap.get("extra_left", 1)),
			})
	_session = {
		"scene": int(cfg.get_value("session", "scene", 0)),
		"level": int(cfg.get_value("session", "level", 1)),
		"moves": int(cfg.get_value("session", "moves", 0)),
		"par": int(cfg.get_value("session", "par", 8)),
		"capacity": int(cfg.get_value("session", "capacity", 4)),
		"extra": int(cfg.get_value("session", "extra", 1)),
		"initial_extra": int(cfg.get_value("session", "initial_extra", 1)),
		"tubes": tubes,
		"initial": initial,
		"undo": undo,
	}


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


func _resume_session() -> void:
	_scene_index = int(_session["scene"])
	_level = int(_session["level"])
	_moves = int(_session["moves"])
	_par = int(_session.get("par", 8))
	_patterns = bool(_session.get("patterns", _patterns))
	_selected = -1
	_model.capacity = int(_session["capacity"])
	_model.tubes = _session["tubes"]
	_model.initial_tubes = _session["initial"]
	_model.extra_left = int(_session["extra"])
	_model.initial_extra = int(_session["initial_extra"])
	_model.undo_stack = _session["undo"]
	_apply_mood(_scene_index)
	_hide_win()
	_set_mode("play")
	_relayout()
	_refresh_hud()


func _on_continue() -> void:
	var nxt := CampaignScript.next_unplayed(_progress)
	if int(_session.get("scene", -1)) == nxt.x and int(_session.get("level", -1)) == nxt.y and _session.has("tubes"):
		_resume_session()
	else:
		_start_level(nxt.x, nxt.y, false)


func _set_mode(mode: String) -> void:
	_mode = mode
	var playing := mode == "play"
	for node in _chrome:
		if is_instance_valid(node):
			node.visible = playing
	for view in _views:
		view.visible = playing
	for shadow in _shadows:
		shadow.visible = playing
	if _home_layer and mode != "home":
		_home_layer.visible = false
		_release_home_island()
	if mode != "grid" and _grid_layer:
		_grid_layer.queue_free()
		_grid_layer = null


func _apply_neutral() -> void:
	_ambience_kind = ""
	if _ambience:
		_ambience.clear_scene()
	if _bg_mat == null:
		return
	_bg_mat.set_shader_parameter("top_col", BG_TOP)
	_bg_mat.set_shader_parameter("mid_col", BG_MID)
	_bg_mat.set_shader_parameter("bot_col", BG_BOT)
	_bg_mat.set_shader_parameter("orb_a", Color(0.10, 0.05, 0.20, 0.55))
	_bg_mat.set_shader_parameter("orb_b", Color(0.02, 0.06, 0.14, 0.45))
	_bg_mat.set_shader_parameter("orb_c", Color(0.07, 0.04, 0.02, 0.28))


func _apply_mood(scene: int) -> void:
	if _bg_mat == null:
		return
	var mood: Dictionary = CampaignScript.scene_def(scene)
	_bg_mat.set_shader_parameter("top_col", mood["bg_top"])
	_bg_mat.set_shader_parameter("mid_col", mood["bg_mid"])
	_bg_mat.set_shader_parameter("bot_col", mood["bg_bot"])
	_bg_mat.set_shader_parameter("orb_a", mood["orb_a"])
	_bg_mat.set_shader_parameter("orb_b", mood["orb_b"])
	_bg_mat.set_shader_parameter("orb_c", mood["orb_c"])
	_ambience_kind = str(mood.get("ambience", ""))
	if _ambience:
		_ambience.show_scene(mood)
	if _ambience_kind != "rain":
		for view in _views:
			view.set_rain(0.0, 0.0)


func _focus_scene() -> Vector2i:
	if _preview_scene >= 0:
		return Vector2i(_preview_scene, clampi(_preview_level, 1, CampaignScript.LEVELS_PER_SCENE))
	return CampaignScript.next_unplayed(_progress)


func _show_home() -> void:
	_hide_win()
	_hide_settings()
	_set_mode("home")
	var focus := _focus_scene()
	TraceLog.line("home scene=%d level=%d" % [focus.x, focus.y])
	_apply_mood(focus.x)
	if _home_layer:
		_home_layer.queue_free()
	_home_layer = CanvasLayer.new()
	_home_layer.layer = 12
	add_child(_home_layer)
	_build_home(_home_layer, focus)


func _show_grid(scene: int) -> void:
	_show_picker(scene)


func _show_picker(scene: int) -> void:
	TraceLog.line("picker scene=%d" % scene)
	if not CampaignScript.is_scene_unlocked(_progress, scene) and _preview_scene < 0:
		scene = _focus_scene().x
	_hide_settings()
	_hide_win()
	if _grid_layer:
		_grid_layer.queue_free()
		_grid_layer = null
	_set_mode("grid")
	_apply_mood(scene)
	_grid_layer = CanvasLayer.new()
	_grid_layer.layer = 14
	add_child(_grid_layer)
	_build_picker(_grid_layer, scene)


func _build_home(layer: CanvasLayer, focus: Vector2i) -> void:
	var view := _screen()
	var pad := _pad()
	var mood: Dictionary = CampaignScript.scene_def(focus.x)
	var done := focus.y - 1 if _preview_scene >= 0 else CampaignScript.scene_completed(_progress, focus.x)
	var gear := _round_button(layer, Rect2(pad.z, pad.x, 112, 112))
	_icon_on(gear, "gear", Vector2(24, 24), Vector2(64, 64), TEXT)
	gear.pressed.connect(_show_settings)
	_outlined(layer, "Level %d" % focus.y, Vector2(40, pad.x + 96), Vector2(view.x - 80, 96), 78, TEXT)
	var scene_name := _outlined(layer, str(mood["name"]), Vector2(40, pad.x + 192), Vector2(view.x - 80, 64), 46, mood["accent"])
	scene_name.modulate = Color(1, 1, 1, 1)
	var progress := _label(layer, "%d / %d" % [done, CampaignScript.LEVELS_PER_SCENE], Vector2(40, pad.x + 264), Vector2(view.x - 80, 40), 28, MUTED)
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var start_h := 200.0
	var start_y := view.y - pad.y - start_h - 12.0
	var island_y := pad.x + 320.0
	var island := IslandScript.new()
	island.position = Vector2(20, island_y)
	island.size = Vector2(view.x - 40.0, maxf(520.0, start_y - island_y - 28.0))
	island.z_index = 1
	island.show_scene(focus.x)
	layer.add_child(island)
	if _ambience:
		_ambience.claim_front(layer)
	var hit := Button.new()
	hit.position = island.position
	hit.size = island.size
	hit.z_index = 2
	hit.focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	hit.add_theme_stylebox_override("normal", empty)
	hit.add_theme_stylebox_override("hover", empty)
	hit.add_theme_stylebox_override("pressed", empty)
	hit.pressed.connect(_show_picker.bind(focus.x))
	layer.add_child(hit)
	var start_w := minf(860.0, view.x - 160.0)
	var start := _gloss_button(layer, Rect2((view.x - start_w) * 0.5, start_y, start_w, start_h), "START", str(mood["name"]), mood["accent"])
	start.z_index = 8
	start.pressed.connect(_on_continue)
	if "--soak" in OS.get_cmdline_user_args() and not _soak_ran:
		_soak_ran = true
		_run_soak()


func _run_soak() -> void:
	var started := Time.get_ticks_msec()
	TraceLog.line("soak begin")
	await get_tree().create_timer(0.6).timeout
	_start_level(0, 12, false)
	await get_tree().create_timer(0.4).timeout
	var pours := 0
	var guard := 0
	while pours < 3 and guard < 30:
		guard += 1
		var found := false
		for src in _model.tubes.size():
			for dst in _model.tubes.size():
				if src == dst or _busy or _model.can_pour(src, dst) <= 0:
					continue
				_on_tube(src)
				await get_tree().create_timer(0.15).timeout
				_on_tube(dst)
				while _busy:
					await get_tree().process_frame
				pours += 1
				found = true
				break
			if found:
				break
		if not found:
			break
	TraceLog.line("soak pours=%d" % pours)
	_on_undo()
	await get_tree().create_timer(0.3).timeout
	_on_hint()
	await get_tree().create_timer(0.4).timeout
	_show_home()
	await get_tree().create_timer(0.5).timeout
	_show_picker(1)
	await get_tree().create_timer(0.5).timeout
	_show_home()
	var left := 65.0 - float(Time.get_ticks_msec() - started) / 1000.0
	if left > 0.0:
		await get_tree().create_timer(left).timeout
	TraceLog.line("soak finished alive")
	get_tree().quit(0)


func _round_button(parent: Node, rect: Rect2) -> Button:
	var button := Button.new()
	button.position = rect.position
	button.size = rect.size
	button.focus_mode = Control.FOCUS_NONE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(1, 1, 1, 0.08)
	box.border_color = Color(1, 1, 1, 0.28)
	box.set_border_width_all(3)
	box.set_corner_radius_all(int(rect.size.x * 0.5))
	var pressed := box.duplicate()
	pressed.bg_color = Color(1, 1, 1, 0.16)
	button.add_theme_stylebox_override("normal", box)
	button.add_theme_stylebox_override("hover", box)
	button.add_theme_stylebox_override("pressed", pressed)
	parent.add_child(button)
	return button


func _icon_on(parent: Node, kind: String, pos: Vector2, icon_size: Vector2, tint: Color) -> void:
	var icon := TextureRect.new()
	icon.texture = Icons.texture(kind)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.position = pos
	icon.size = icon_size
	icon.modulate = tint
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)


func _outlined(parent: Node, text: String, pos: Vector2, box_size: Vector2, font_size: int, color: Color) -> Label:
	for offset in [Vector2(-3, 0), Vector2(3, 0), Vector2(0, -3), Vector2(0, 3), Vector2(-2, -2), Vector2(2, 2)]:
		var shadow := _label(parent, text, pos + offset, box_size, font_size, Color(0, 0, 0, 0.82))
		shadow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var label := _label(parent, text, pos, box_size, font_size, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _gloss_button(parent: Node, rect: Rect2, title: String, subtitle: String, accent: Color) -> Button:
	var base := accent
	var guard := 0
	while base.get_luminance() > 0.32 and guard < 10:
		base = base.darkened(0.08)
		guard += 1
	var button := Button.new()
	button.position = rect.position
	button.size = rect.size
	button.focus_mode = Control.FOCUS_NONE
	button.pivot_offset = rect.size * 0.5
	var normal := _gloss_style(int(rect.size.x), int(rect.size.y), base)
	var pressed := _gloss_style(int(rect.size.x), int(rect.size.y), base.darkened(0.14))
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", normal)
	button.add_theme_stylebox_override("pressed", pressed)
	parent.add_child(button)
	var heading := _outlined(button, title, Vector2(0, 18), Vector2(rect.size.x, 96), 68, Color.WHITE)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if subtitle != "":
		var sub := _label(button, subtitle, Vector2(0, 118), Vector2(rect.size.x, 42), 26, Color(1, 1, 1, 0.88))
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.button_down.connect(_press_gloss.bind(button, true))
	button.button_up.connect(_press_gloss.bind(button, false))
	return button


func _press_gloss(button: Button, down: bool) -> void:
	if button.has_meta("press_tween"):
		var old: Variant = button.get_meta("press_tween")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
	var tween := button.create_tween()
	button.set_meta("press_tween", tween)
	var target := Vector2(0.96, 0.96) if down else Vector2.ONE
	tween.tween_property(button, "scale", target, 0.08 if down else 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _gloss_style(width: int, height: int, base: Color) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = _gloss_texture(width, height, base)
	var radius := 56
	style.texture_margin_left = radius
	style.texture_margin_right = radius
	style.texture_margin_top = radius
	style.texture_margin_bottom = radius
	return style


func _gloss_texture(width: int, height: int, base: Color) -> Texture2D:
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	var top := base.lightened(0.22)
	var mid := base
	var bottom := base.darkened(0.28)
	var lip := base.darkened(0.48)
	var radius := 56.0
	var half := Vector2(width, height) * 0.5
	for y in height:
		var t := float(y) / float(maxi(height - 1, 1))
		var col := top.lerp(mid, clampf(t / 0.42, 0.0, 1.0))
		if t > 0.42:
			col = mid.lerp(bottom, (t - 0.42) / 0.58)
		if t > 0.82:
			col = col.lerp(lip, (t - 0.82) / 0.18)
		var shine := 0.0
		if t > 0.06 and t < 0.40:
			shine = 1.0 - clampf(absf(t - 0.2) / 0.18, 0.0, 1.0)
		for x in width:
			var px := Vector2(float(x) + 0.5, float(y) + 0.5)
			var q := (px - half).abs() - half + Vector2(radius, radius)
			var outside := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length()
			var sd := minf(maxf(q.x, q.y), 0.0) + outside - radius
			var alpha := 1.0
			if sd > 1.4:
				continue
			if sd > -1.4:
				alpha = clampf(1.0 - (sd + 1.4) / 2.8, 0.0, 1.0)
			var painted := col
			var band := 1.0 - clampf(absf((float(x) / float(width)) - 0.5) * 1.7, 0.0, 1.0)
			if shine > 0.0:
				painted = painted.lerp(Color.WHITE, shine * band * 0.55)
			painted.a = alpha
			image.set_pixel(x, y, painted)
	return ImageTexture.create_from_image(image)


func _show_splash() -> void:
	TraceLog.line("splash start")
	if _wants_classic_splash():
		_show_classic_splash()
		return
	_show_proto_splash("c")


func _wants_classic_splash() -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg == "--splash=classic":
			return true
	return false


func _show_classic_splash() -> void:
	_build_splash(0.04)
	var tube = _splash_root.get_node("Tube")
	_splash_tween = create_tween()
	_splash_tween.tween_method(func(value: float) -> void: tube.amount = value, 0.04, 1.0, 1.25)
	_splash_tween.tween_interval(0.15)
	_splash_tween.tween_property(_splash_root, "modulate:a", 0.0, 0.35)
	_splash_tween.finished.connect(_finish_splash)


func _show_proto_splash(id: String) -> void:
	_build_splash(0.0, false)
	var packed: PackedScene = load("res://scenes/splash_%s.tscn" % id)
	var node := packed.instantiate()
	node.allow_sound = _sound
	node.allow_haptics = _vibration
	_splash_root.add_child(node)
	_splash_tween = create_tween()
	_splash_tween.tween_method(func(t: float) -> void: node.set_clock(t), 0.0, 1.7, 1.7)
	_splash_tween.tween_property(_splash_root, "modulate:a", 0.0, 0.35)
	_splash_tween.finished.connect(_finish_splash)


func _build_splash(fill: float, with_mark: bool = true) -> void:
	if _splash_layer:
		_splash_layer.queue_free()
	_splash_layer = CanvasLayer.new()
	_splash_layer.layer = 30
	add_child(_splash_layer)
	_splash_root = Control.new()
	_splash_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_splash_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_splash_layer.add_child(_splash_root)
	var backdrop := ColorRect.new()
	backdrop.color = BG_TOP
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_splash_root.add_child(backdrop)
	if not with_mark:
		return
	var title := _outlined(_splash_root, "Lumina Vials", Vector2(40, 430), Vector2(1000, 100), 72, TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tube := SplashScript.new()
	tube.name = "Tube"
	tube.position = Vector2(390, 620)
	tube.size = Vector2(300, 560)
	tube.amount = fill
	tube.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_splash_root.add_child(tube)


func _finish_splash() -> void:
	TraceLog.line("splash end")
	if _splash_layer:
		_splash_layer.queue_free()
		_splash_layer = null
	_splash_root = null
	_show_home()
	_sync_music()


func _show_splash_still(fill: float) -> void:
	_build_splash(fill)


func _close_splash() -> void:
	if _splash_tween and _splash_tween.is_valid():
		_splash_tween.kill()
	_splash_tween = null
	if _splash_layer:
		_splash_layer.queue_free()
		_splash_layer = null
	_splash_root = null


func _show_settings() -> void:
	_hide_settings()
	_settings_layer = CanvasLayer.new()
	_settings_layer.layer = 18
	add_child(_settings_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_hide_settings()
	)
	_settings_layer.add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(110, 420)
	panel.size = Vector2(860, 900)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var card := StyleBoxFlat.new()
	card.bg_color = Color("121826")
	card.border_color = Color(1, 1, 1, 0.2)
	card.set_border_width_all(3)
	card.set_corner_radius_all(40)
	panel.add_theme_stylebox_override("panel", card)
	_settings_layer.add_child(panel)
	var title := _label(panel, "Settings", Vector2(0, 36), Vector2(860, 80), 48, TEXT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_setting_row(panel, 180, "Sound", _sound, _on_sound)
	_setting_row(panel, 320, "Music", _music, _on_music)
	_setting_row(panel, 460, "Vibration", _vibration, _on_vibration)
	_setting_row(panel, 600, "Patterns", _patterns, _on_patterns_setting)
	var close := _gloss_button(panel, Rect2(130, 720, 600, 120), "Close", "", ACCENT)
	close.pressed.connect(_hide_settings)


func _setting_row(parent: Node, y: float, caption: String, on: bool, handler: Callable) -> void:
	var name := _label(parent, caption, Vector2(56, y), Vector2(420, 88), 36, TEXT)
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var pill := Button.new()
	pill.position = Vector2(560, y + 8)
	pill.size = Vector2(220, 72)
	pill.focus_mode = Control.FOCUS_NONE
	pill.toggle_mode = true
	pill.set_pressed_no_signal(on)
	pill.text = "On" if on else "Off"
	pill.add_theme_font_size_override("font_size", 30)
	pill.add_theme_color_override("font_color", MUTED)
	pill.add_theme_color_override("font_pressed_color", ACCENT_INK)
	pill.add_theme_color_override("font_hover_color", TEXT)
	var off := StyleBoxFlat.new()
	off.bg_color = Color("1C2638")
	off.border_color = Color(1, 1, 1, 0.16)
	off.set_border_width_all(2)
	off.set_corner_radius_all(36)
	var on_box := off.duplicate()
	on_box.bg_color = ACCENT
	on_box.border_color = ACCENT
	pill.add_theme_stylebox_override("normal", off)
	pill.add_theme_stylebox_override("hover", off)
	pill.add_theme_stylebox_override("pressed", on_box)
	pill.add_theme_stylebox_override("hover_pressed", on_box)
	pill.toggled.connect(func(pressed: bool) -> void:
		pill.text = "On" if pressed else "Off"
		handler.call(pressed)
	)
	parent.add_child(pill)


func _splash_choice_row(parent: Node, y: float) -> void:
	var name := _label(parent, "Splash", Vector2(56, y), Vector2(280, 88), 36, TEXT)
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var button := Button.new()
	button.position = Vector2(360, y + 8)
	button.size = Vector2(420, 72)
	button.focus_mode = Control.FOCUS_NONE
	button.text = _splash_label(_splash_id)
	button.add_theme_font_size_override("font_size", 28)
	button.add_theme_color_override("font_color", TEXT)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("1C2638")
	box.border_color = Color(1, 1, 1, 0.16)
	box.set_border_width_all(2)
	box.set_corner_radius_all(36)
	button.add_theme_stylebox_override("normal", box)
	button.add_theme_stylebox_override("hover", box)
	button.add_theme_stylebox_override("pressed", box)
	button.pressed.connect(_cycle_splash.bind(button))
	parent.add_child(button)


func _splash_label(id: String) -> String:
	match id:
		"a":
			return "A  Pour"
		"b":
			return "B  Shatter"
		"c":
			return "C  Orbit"
		"d":
			return "D  Twilight"
		_:
			return "Classic"


func _cycle_splash(button: Button) -> void:
	var order: Array[String] = ["classic", "a", "b", "c", "d"]
	var index := order.find(_splash_id)
	_splash_id = order[(index + 1) % order.size()]
	button.text = _splash_label(_splash_id)
	_save()


func _on_sound(on: bool) -> void:
	_sound = on
	_save()


func _on_music(on: bool) -> void:
	_music = on
	_sync_music()
	_save()


func _on_vibration(on: bool) -> void:
	_vibration = on
	_save()


func _hide_settings() -> void:
	if _settings_layer:
		_settings_layer.queue_free()
		_settings_layer = null


func _sync_music() -> void:
	if _music_player == null:
		return
	if not _music_player.finished.is_connected(_replay_music):
		_music_player.finished.connect(_replay_music)
	if _music and not _capturing:
		_music_hold = false
		if not _music_player.playing:
			_music_player.play()
	else:
		_music_hold = true
		_music_player.stop()


func _replay_music() -> void:
	if _music_hold or not _music or _capturing or _music_player == null:
		return
	_music_player.play()


func _build_picker(layer: CanvasLayer, scene: int) -> void:
	var mood: Dictionary = CampaignScript.scene_def(scene)
	var view := _screen()
	var pad := _pad()
	var back := _round_button(layer, Rect2(pad.z, pad.x, 160, 84))
	var back_label := _label(back, "Home", Vector2(0, 0), back.size, 28, TEXT)
	back_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	back_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	back.pressed.connect(_show_home)
	var heading := _label(layer, mood["name"], Vector2(220, 36), Vector2(820, 56), 40, TEXT)
	var done := CampaignScript.scene_completed(_progress, scene)
	_label(layer, "%d / %d" % [done, CampaignScript.LEVELS_PER_SCENE], Vector2(220, 92), Vector2(820, 36), 22, mood["accent"])
	var chips := ScrollContainer.new()
	chips.position = Vector2(36, 160)
	chips.size = Vector2(1008, 112)
	chips.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layer.add_child(chips)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	chips.add_child(row)
	for index in CampaignScript.SCENE_COUNT:
		row.add_child(_scene_chip(index, index == scene))
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(48, 300)
	scroll.size = Vector2(minf(984.0, view.x - 96.0), view.y - 320.0 - pad.y)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layer.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	scroll.add_child(grid)
	var frontier := CampaignScript.next_unplayed(_progress)
	for level in CampaignScript.LEVELS_PER_SCENE:
		grid.add_child(_level_cell(scene, level + 1, frontier, mood))


func _scene_chip(scene: int, selected: bool) -> Button:
	var mood: Dictionary = CampaignScript.scene_def(scene)
	var unlocked := CampaignScript.is_scene_unlocked(_progress, scene)
	var button := Button.new()
	button.custom_minimum_size = Vector2(196, 88)
	button.focus_mode = Control.FOCUS_NONE
	button.text = mood["name"]
	button.disabled = not unlocked
	button.add_theme_font_size_override("font_size", 24)
	button.add_theme_color_override("font_color", TEXT if unlocked else MUTED)
	button.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.28))
	var box := StyleBoxFlat.new()
	box.bg_color = mood["bg_mid"] if unlocked else Color(0, 0, 0, 0.35)
	box.border_color = mood["accent"] if selected else Color(1, 1, 1, 0.12)
	box.set_border_width_all(4 if selected else 2)
	box.set_corner_radius_all(24)
	box.content_margin_left = 12
	box.content_margin_right = 12
	button.add_theme_stylebox_override("normal", box)
	button.add_theme_stylebox_override("hover", box)
	button.add_theme_stylebox_override("pressed", box)
	button.add_theme_stylebox_override("disabled", box)
	if unlocked:
		button.pressed.connect(_show_picker.bind(scene))
	return button


func _solid_button(parent: Node, rect: Rect2, title: String, subtitle: String) -> Button:
	var button := Button.new()
	button.position = rect.position
	button.size = rect.size
	button.focus_mode = Control.FOCUS_NONE
	var box := StyleBoxFlat.new()
	box.bg_color = ACCENT
	box.set_corner_radius_all(36)
	box.shadow_color = Color(ACCENT, 0.28)
	box.shadow_size = 18
	button.add_theme_stylebox_override("normal", box)
	button.add_theme_stylebox_override("hover", box)
	button.add_theme_stylebox_override("pressed", box)
	parent.add_child(button)
	var heading := _label(button, title, Vector2(0, 12), Vector2(rect.size.x, 52), 40, ACCENT_INK)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sub := _label(button, subtitle, Vector2(0, 64), Vector2(rect.size.x, 32), 20, Color("5C4816"))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return button


func _build_grid(layer: CanvasLayer, scene: int) -> void:
	var mood: Dictionary = CampaignScript.scene_def(scene)
	var back := Button.new()
	back.position = Vector2(36, 36)
	back.size = Vector2(160, 72)
	back.focus_mode = Control.FOCUS_NONE
	back.text = "Scenes"
	back.add_theme_font_size_override("font_size", 26)
	back.add_theme_color_override("font_color", TEXT)
	var back_box := StyleBoxFlat.new()
	back_box.bg_color = Color(1, 1, 1, 0.06)
	back_box.border_color = Color(1, 1, 1, 0.16)
	back_box.set_border_width_all(2)
	back_box.set_corner_radius_all(24)
	back.add_theme_stylebox_override("normal", back_box)
	back.add_theme_stylebox_override("hover", back_box)
	back.add_theme_stylebox_override("pressed", back_box)
	back.pressed.connect(_show_home)
	layer.add_child(back)
	var heading := _label(layer, mood["name"], Vector2(210, 28), Vector2(820, 56), 40, TEXT)
	var done := CampaignScript.scene_completed(_progress, scene)
	var sub := _label(layer, "%d / %d complete" % [done, CampaignScript.LEVELS_PER_SCENE], Vector2(210, 86), Vector2(820, 36), 22, mood["accent"])
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(48, 160)
	scroll.size = Vector2(984, 1700)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layer.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	scroll.add_child(grid)
	var frontier := CampaignScript.next_unplayed(_progress)
	for level in CampaignScript.LEVELS_PER_SCENE:
		var number := level + 1
		grid.add_child(_level_cell(scene, number, frontier, mood))


func _level_cell(scene: int, level: int, frontier: Vector2i, mood: Dictionary) -> Button:
	var unlocked := CampaignScript.is_level_unlocked(_progress, scene, level)
	var stars := CampaignScript.stars_of(_progress, scene, level)
	var current := unlocked and stars == 0 and frontier.x == scene and frontier.y == level
	var button := Button.new()
	button.custom_minimum_size = Vector2(176, 168)
	button.focus_mode = Control.FOCUS_NONE
	button.disabled = not unlocked
	var box := StyleBoxFlat.new()
	if current:
		box.bg_color = Color("24304A")
		box.border_color = ACCENT
		box.set_border_width_all(4)
	elif stars > 0:
		box.bg_color = Color("161E30")
		box.border_color = mood["accent"]
		box.set_border_width_all(2)
	else:
		box.bg_color = Color("0C1018")
		box.border_color = Color(1, 1, 1, 0.08)
		box.set_border_width_all(2)
	box.set_corner_radius_all(28)
	button.add_theme_stylebox_override("normal", box)
	button.add_theme_stylebox_override("hover", box)
	button.add_theme_stylebox_override("pressed", box)
	button.add_theme_stylebox_override("disabled", box)
	if unlocked:
		button.pressed.connect(_start_level.bind(scene, level, false))
	var number := _label(button, str(level), Vector2(0, 18), Vector2(176, 64), 36, TEXT if unlocked else Color(1, 1, 1, 0.28))
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if stars > 0:
		var row := _label(button, "★".repeat(stars), Vector2(0, 96), Vector2(176, 40), 22, ACCENT)
		row.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	elif not unlocked:
		var lock := TextureRect.new()
		lock.texture = Icons.texture("lock")
		lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lock.size = Vector2(36, 36)
		lock.position = Vector2(70, 100)
		lock.modulate = Color(1, 1, 1, 0.35)
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(lock)
	elif current:
		var tag := _label(button, "Play", Vector2(0, 100), Vector2(176, 36), 22, ACCENT)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return button


func _first_pour() -> Vector2i:
	for src in _model.tubes.size():
		for dst in _model.tubes.size():
			if _model.can_pour(src, dst) > 0:
				return Vector2i(src, dst)
	return Vector2i(-1, -1)


func _run_shots() -> void:
	await _frames(2)
	var names: Array[String] = ["fire", "water", "sand", "snow", "rain", "forest", "autumn", "blossom", "aurora", "galaxy"]
	if "--splash-lab" in OS.get_cmdline_user_args():
		await _splash_lab()
		return
	if "--aspect" in OS.get_cmdline_user_args():
		await _aspect_shots()
		return
	if "--play" in OS.get_cmdline_user_args():
		await _play_qa_shots(names)
		return
	if "--home" in OS.get_cmdline_user_args():
		_show_splash_still(0.55)
		await _frames(4)
		_grab("splash")
		_close_splash()
		var levels: Array[int] = [37, 8, 15, 18, 4, 22, 11, 9, 27, 7]
		for scene in names.size():
			_preview_scene = scene
			_preview_level = levels[scene]
			_show_home()
			await _frames(8)
			_grab("home-%s" % names[scene])
		_preview_scene = 0
		_preview_level = 37
		_show_home()
		await _frames(4)
		_show_settings()
		await _frames(3)
		_grab("home-settings")
		_hide_settings()
		_show_picker(0)
		await _frames(4)
		_grab("home-picker")
		print("SHOTS DONE")
		get_tree().quit()
		return
	if "--only=galaxy" in OS.get_cmdline_user_args():
		_start_level(9, 1, false)
		await _frames(8)
		_grab("scene-galaxy")
		print("SHOTS DONE")
		get_tree().quit()
		return
	for level in 12:
		CampaignScript.record(_progress, 0, level + 1, 1 + (level % 3))
	_show_home()
	await _frames(6)
	_grab("twilight-scenes")
	_show_grid(0)
	await _frames(6)
	_grab("twilight-grid")
	for scene in CampaignScript.SCENE_COUNT:
		var level := 36 if scene == 0 else 1
		_start_level(scene, level, false)
		await _frames(8)
		_grab("scene-%s" % names[scene])
	_start_level(0, 1, false)
	await _frames(6)
	_grab("twilight-early")
	print("SHOTS DONE")
	get_tree().quit()


func _splash_lab() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	var node := (load("res://scenes/splash_c.tscn") as PackedScene).instantiate()
	node.allow_sound = false
	node.allow_haptics = false
	layer.add_child(node)
	await _frames(4)
	var dir := "/tmp/splash-final"
	DirAccess.make_dir_recursive_absolute(dir)
	var frames := 40
	for i in frames:
		node.set_clock(float(i) / 23.0)
		await _frames(2)
		_save_frame(dir.path_join("frame_%02d.png" % i))
	layer.queue_free()
	print("SPLASH LAB DONE")
	get_tree().quit()


func _save_frame(path: String) -> void:
	var image := get_viewport().get_texture().get_image()
	if image == null:
		print("FRAME EMPTY ", path)
		return
	if image.get_width() != 1080 or image.get_height() != 1920:
		if image.get_width() >= 1080 and image.get_height() >= 1920:
			var x := (image.get_width() - 1080) >> 1
			var y := (image.get_height() - 1920) >> 1
			image = image.get_region(Rect2i(x, y, 1080, 1920))
		else:
			image.resize(1080, 1920, Image.INTERPOLATE_LANCZOS)
	var err := image.save_png(path)
	print("FRAME ", path, " err", err)


func _aspect_shots() -> void:
	_force_phone_window(1920)
	await _frames(3)
	_layout_play_chrome()
	_place_mid_puzzle(0, 12, 3)
	await _frames(4)
	_grab("play-fire-1080x1920", Vector2i(1080, 1920))
	_place_mid_puzzle(9, 12, 3)
	await _frames(4)
	_grab("play-galaxy-1080x1920", Vector2i(1080, 1920))
	_force_phone_window(2340)
	await _frames(4)
	_layout_play_chrome()
	_place_mid_puzzle(0, 12, 3)
	await _frames(4)
	_grab("play-fire-1080x2340", Vector2i(1080, 2340))
	_place_mid_puzzle(9, 12, 3)
	await _frames(4)
	_grab("play-galaxy-1080x2340", Vector2i(1080, 2340))
	print("SHOTS DONE")
	get_tree().quit()


func _play_qa_shots(names: Array[String]) -> void:
	_qa_rules()
	_start_level(0, 12, false)
	var opening := _first_pour()
	if opening.x < 0:
		print("QA FAIL no opening pour")
	else:
		_animate_pour(opening.x, opening.y)
		await _frames(4)
		_on_system_back()
		await _frames(10)
		print("QA pour-cancel busy=", _busy, " mode=", _mode)
	for scene in names.size():
		_place_mid_puzzle(scene, 12, 3)
		await _frames(6)
		_grab("play-%s" % names[scene])
	_start_level(0, 1, false)
	var tutorial: Dictionary = Factory.make(0, 1)
	for move in tutorial["known"]:
		_model.pour(int(move["src"]), int(move["dst"]))
		_moves += 1
	_relayout()
	_refresh_hud()
	_show_win()
	await _frames(4)
	_grab("play-win")
	for level in 8:
		CampaignScript.record(_progress, 0, level + 1, 3)
	_show_picker(0)
	await _frames(4)
	_grab("play-picker")
	print("SHOTS DONE")
	get_tree().quit()


func _qa_rules() -> void:
	_start_level(0, 10, false)
	var before := WaterSortScript.duplicate_tubes(_model.tubes)
	var bad := 0
	for src in _model.tubes.size():
		for dst in _model.tubes.size():
			if _model.can_pour(src, dst) == 0:
				bad += 1
				if _model.pour(src, dst)["ok"]:
					print("QA FAIL invalid pour applied")
					return
	if _model.tubes != before:
		print("QA FAIL invalid pour mutated")
		return
	var legal := _first_pour()
	if legal.x < 0 or not _model.pour(legal.x, legal.y)["ok"]:
		print("QA FAIL legal pour")
		return
	if not _model.undo() or _model.tubes != before:
		print("QA FAIL undo")
		return
	if not _model.add_extra_tube() or _model.tubes.size() != before.size() + 1 or _model.extra_left != 0:
		print("QA FAIL extra")
		return
	_model.restart()
	if _model.tubes != before or _model.extra_left != 1 or not _model.undo_stack.is_empty():
		print("QA FAIL restart")
		return
	var hint: Array = Factory.solve(_model.tubes, _model.capacity)
	if hint.is_empty():
		print("QA FAIL hint")
		return
	print("QA rules ok invalid_checks=", bad, " hint=", hint[0])


func _place_mid_puzzle(scene: int, level: int, steps: int) -> void:
	_start_level(scene, level, false)
	var built: Dictionary = Factory.make(scene, level)
	var known: Array = built["known"]
	var count := mini(steps, known.size())
	for i in count:
		var move: Dictionary = known[i]
		_model.pour(int(move["src"]), int(move["dst"]))
		_moves += 1
	_selected = -1
	_relayout()
	_refresh_hud()


func _frames(count: int) -> void:
	for _i in count:
		await RenderingServer.frame_post_draw


func _grab(shot: String, force_size: Vector2i = Vector2i(1080, 1920)) -> void:
	var image := get_viewport().get_texture().get_image()
	if image == null:
		print("SHOT EMPTY ", shot)
		return
	if image.get_width() != force_size.x or image.get_height() != force_size.y:
		if image.get_width() >= force_size.x and image.get_height() >= force_size.y:
			var x := (image.get_width() - force_size.x) >> 1
			var y := (image.get_height() - force_size.y) >> 1
			image = image.get_region(Rect2i(x, y, force_size.x, force_size.y))
		else:
			image.resize(force_size.x, force_size.y, Image.INTERPOLATE_LANCZOS)
	var dirs: Array[String] = [
		ProjectSettings.globalize_path("res://docs/previews"),
		"/opt/cursor/artifacts",
	]
	for dir_path in dirs:
		DirAccess.make_dir_recursive_absolute(dir_path)
		var path := dir_path.path_join(shot + ".png")
		var err := image.save_png(path)
		print("SHOT ", path, " ", image.get_width(), "x", image.get_height(), " err", err)


func _force_phone_window(height: int = 1920) -> void:
	var win := get_window()
	win.mode = Window.MODE_WINDOWED
	win.borderless = true
	win.content_scale_size = Vector2i(1080, 1920)
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	win.size = Vector2i(1080, height)
	win.position = Vector2i(0, 0)
