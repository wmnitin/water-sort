extends ColorRect
class_name StreamView

const SHADER := preload("res://shaders/stream.gdshader")


func present(from: Vector2, to: Vector2, juice: Color) -> void:
	var mid := (from + to) * 0.5 + Vector2(10, 0)
	var drop := _bezier(from, mid, to, 0.72) + Vector2(18, 10)
	var pad := 56.0
	var minp := from.min(to).min(mid).min(drop) - Vector2(pad, pad)
	var maxp := from.max(to).max(mid).max(drop) + Vector2(pad, pad)
	position = minp
	size = maxp - minp
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color.WHITE
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("panel_size", size)
	mat.set_shader_parameter("p0", from - minp)
	mat.set_shader_parameter("p1", mid - minp)
	mat.set_shader_parameter("p2", to - minp)
	mat.set_shader_parameter("juice", juice)
	mat.set_shader_parameter("w0", 18.0)
	mat.set_shader_parameter("w1", 12.0)
	mat.set_shader_parameter("drop_a", drop - minp)
	mat.set_shader_parameter("drop_r", 8.5)
	material = mat
	z_index = 7


func _bezier(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
	return a.lerp(b, t).lerp(b.lerp(c, t), t)
