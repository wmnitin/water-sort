extends Node2D
## Shared clock, dark field, and logo mask for the splash prototypes.

const FX := preload("res://shaders/splash_fx.gdshader")

var preview_clock := -1.0
var _logo: SubViewport
var _mat: ShaderMaterial
var _mask: Texture2D


func _ready() -> void:
	z_index = 2
	_build_logo()
	set_process(true)


func set_clock(t: float) -> void:
	preview_clock = t
	_apply_clock(t)
	queue_redraw()


func clock() -> float:
	return preview_clock if preview_clock >= 0.0 else 0.0


func logo_texture() -> Texture2D:
	if _mask != null:
		return _mask
	if _logo == null:
		return null
	return _logo.get_texture()


func _process(_delta: float) -> void:
	_capture_logo()
	if preview_clock < 0.0:
		return
	_apply_clock(preview_clock)


func _capture_logo() -> void:
	if _mask != null or _logo == null or _logo.get_texture() == null:
		return
	var image := _logo.get_texture().get_image()
	if image == null or image.is_empty():
		return
	var seen := false
	for y in range(0, image.get_height(), 6):
		for x in range(0, image.get_width(), 6):
			if image.get_pixel(x, y).a > 0.2:
				seen = true
				break
		if seen:
			break
	if not seen:
		return
	_mask = ImageTexture.create_from_image(image)
	_logo.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _apply_clock(_t: float) -> void:
	pass


func _build_logo() -> void:
	_logo = SubViewport.new()
	_logo.size = Vector2i(980, 340)
	_logo.transparent_bg = true
	_logo.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_logo)
	var root := Control.new()
	root.size = Vector2(980, 340)
	_logo.add_child(root)
	var title := Label.new()
	title.text = "Lumina"
	title.position = Vector2(0, 8)
	title.size = Vector2(980, 200)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 148)
	title.add_theme_color_override("font_color", Color.WHITE)
	root.add_child(title)
	var sub := Label.new()
	sub.text = "Vials"
	sub.position = Vector2(0, 210)
	sub.size = Vector2(980, 100)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 64)
	sub.add_theme_color_override("font_color", Color(0.78, 0.9, 0.95))
	root.add_child(sub)


func _night(rect: Rect2) -> void:
	draw_rect(rect, Color("070612"))
	draw_rect(rect, Color(0.05, 0.08, 0.16, 0.55))


func _fx_rect(rect: Rect2, mode: int) -> ColorRect:
	var panel := ColorRect.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = FX
	_mat.set_shader_parameter("mode", mode)
	panel.material = _mat
	add_child(panel)
	return panel
