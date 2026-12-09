extends Control
class_name IslandView
## One illustrated island for the home screen. Only the current scene is loaded.

const NAMES: Array[String] = [
	"fire", "water", "sand", "snow", "rain",
	"forest", "autumn", "blossom", "aurora", "galaxy",
]
const TraceLog := preload("res://scripts/trace_log.gd")

var scene_index := 0
var bob := 0.0
var t := 0.0
var _tex: Texture2D
var _path := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(delta: float) -> void:
	t += delta
	bob = sin(t * 1.15) * 12.0
	queue_redraw()


func release_texture() -> void:
	_tex = null
	_path = ""
	queue_redraw()


func show_scene(index: int) -> void:
	var next := clampi(index, 0, NAMES.size() - 1)
	var path := "res://assets/islands/island_%s.png" % NAMES[next]
	if _tex != null and _path == path:
		scene_index = next
		return
	scene_index = next
	# Drop the previous image before the next decode so two islands are never resident.
	_tex = null
	_path = ""
	if not ResourceLoader.exists(path):
		TraceLog.line("island missing %s" % path)
		queue_redraw()
		return
	var loaded: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if loaded is Texture2D:
		_tex = loaded
		_path = path
		TraceLog.line("island %s %sx%s" % [NAMES[next], _tex.get_width(), _tex.get_height()])
	else:
		TraceLog.line("island load failed %s" % path)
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
	if tex_size.x < 1.0 or tex_size.y < 1.0:
		return
	var fit := minf(size.x * 0.98 / tex_size.x, size.y * 0.90 / tex_size.y)
	var drawn := tex_size * fit
	var rect := Rect2(center.x - drawn.x * 0.5, center.y - drawn.y * 0.52 + lift, drawn.x, drawn.y)
	draw_texture_rect(_tex, rect, false)
