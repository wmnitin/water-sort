extends Control
class_name IslandView
## Illustrated floating island for the home screen. Art is in assets/islands.

const NAMES: Array[String] = [
	"fire", "water", "sand", "snow", "rain",
	"forest", "autumn", "blossom", "aurora", "galaxy",
]

var scene_index := 0
var bob := 0.0
var t := 0.0
var _tex: Texture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(delta: float) -> void:
	t += delta
	bob = sin(t * 1.15) * 12.0
	queue_redraw()


func release_texture() -> void:
	_tex = null
	queue_redraw()


func show_scene(index: int) -> void:
	scene_index = clampi(index, 0, NAMES.size() - 1)
	_tex = load("res://assets/islands/island_%s.png" % NAMES[scene_index])
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var shadow_at := Vector2(center.x, center.y + size.y * 0.36)
	var lift := bob
	var shadow_scale := 1.0 - lift * 0.006
	draw_set_transform(shadow_at, 0.0, Vector2(shadow_scale * 1.05, shadow_scale * 0.22))
	draw_circle(Vector2.ZERO, size.x * 0.30, Color(0, 0, 0, 0.28))
	draw_set_transform(shadow_at + Vector2(0, 6), 0.0, Vector2(shadow_scale * 0.82, shadow_scale * 0.16))
	draw_circle(Vector2.ZERO, size.x * 0.30, Color(0, 0, 0, 0.40))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _tex == null:
		return
	var tex_size := Vector2(_tex.get_width(), _tex.get_height())
	var fit := minf(size.x * 0.98 / tex_size.x, size.y * 0.90 / tex_size.y)
	var drawn := tex_size * fit
	var rect := Rect2(center.x - drawn.x * 0.5, center.y - drawn.y * 0.52 + lift, drawn.x, drawn.y)
	draw_texture_rect(_tex, rect, false)
