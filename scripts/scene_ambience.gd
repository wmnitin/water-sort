extends Node2D

## Subtle scene weather. Counts stay small so a phone can draw them.

const WASH := preload("res://shaders/ambience.gdshader")

var _wash: ColorRect
var _particles: Node2D
var _front: Node2D
var _dot: Texture2D
var _streak: Texture2D


func show_scene(def: Dictionary) -> void:
	_clear()
	var kind := str(def.get("ambience", ""))
	_add_wash(kind, def)
	match kind:
		"fire":
			_particles = _field(32, 5.5, Vector3(0, -1, 0), 18.0, 28.0, 70.0, Vector3(0, -12, 0), 0.12, 0.32, Color(1.0, 0.55, 0.18, 0.55), false)
		"water":
			_particles = _field(18, 6.5, Vector3(0, -1, 0), 8.0, 14.0, 28.0, Vector3(0, -6, 0), 0.18, 0.42, Color(0.75, 0.9, 1.0, 0.35), false)
		"sand":
			_particles = _field(42, 3.2, Vector3(1, 0.08, 0), 40.0, 40.0, 110.0, Vector3(0, 8, 0), 0.06, 0.16, Color(0.86, 0.7, 0.4, 0.45), false)
		"snow":
			_particles = _field(30, 8.0, Vector3(0.12, 1, 0), 10.0, 12.0, 28.0, Vector3(0, 6, 0), 0.12, 0.28, Color(0.94, 0.96, 1.0, 0.55), false)
		"rain":
			_particles = _field(52, 1.15, Vector3(0.18, 1, 0), 8.0, 280.0, 420.0, Vector3(0, 40, 0), 0.35, 0.55, Color(0.75, 0.82, 0.92, 0.35), true)
		"forest":
			_particles = _field(14, 7.0, Vector3(0.2, -0.15, 0), 25.0, 8.0, 18.0, Vector3(0, 0, 0), 0.22, 0.4, Color(0.85, 1.0, 0.45, 0.7), false)
		"autumn":
			_particles = _field(20, 6.0, Vector3(0.55, 1, 0), 28.0, 22.0, 48.0, Vector3(0, 12, 0), 0.28, 0.5, Color(0.9, 0.45, 0.15, 0.7), false)
		"blossom":
			_particles = _field(22, 7.5, Vector3(0.35, 1, 0), 22.0, 10.0, 26.0, Vector3(0, 8, 0), 0.22, 0.42, Color(1.0, 0.72, 0.84, 0.65), false)
		"galaxy":
			_particles = _field(40, 10.0, Vector3(0, 0, 0), 4.0, 0.0, 2.0, Vector3(0, 0, 0), 0.05, 0.12, Color(1, 1, 1, 0.8), false)
	_front = _front_field(kind)


func claim_front(parent: Node) -> void:
	if _front == null or not is_instance_valid(_front):
		return
	_front.reparent(parent)
	_front.z_index = 6


func clear_scene() -> void:
	_clear()


func _process(_delta: float) -> void:
	if _wash == null or _wash.material == null:
		return
	_wash.material.set_shader_parameter("time", Time.get_ticks_msec() / 1000.0)


func _add_wash(kind: String, def: Dictionary) -> void:
	var mode := 0
	match kind:
		"fire":
			mode = 1
		"water":
			mode = 2
		"sand":
			mode = 3
		"aurora":
			mode = 4
		"galaxy":
			mode = 5
		_:
			return
	_wash = ColorRect.new()
	_wash.position = Vector2.ZERO
	_wash.size = Vector2(1080, 1920)
	_wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = WASH
	mat.set_shader_parameter("mode", mode)
	mat.set_shader_parameter("tint_a", def.get("accent", Color.WHITE))
	mat.set_shader_parameter("tint_b", def.get("orb_a", Color.WHITE))
	_wash.material = mat
	add_child(_wash)


func _front_field(kind: String) -> Node2D:
	var at := Vector2(540, 900)
	var box := Vector2(340, 240)
	match kind:
		"fire":
			return _field(14, 5.5, Vector3(0, -1, 0), 18.0, 18.0, 48.0, Vector3(0, -12, 0), 0.1, 0.24, Color(1.0, 0.62, 0.2, 0.75), false, at, box)
		"water":
			return _field(10, 6.5, Vector3(0, -1, 0), 10.0, 8.0, 18.0, Vector3(0, -6, 0), 0.14, 0.3, Color(0.8, 0.94, 1.0, 0.45), false, at, box)
		"sand":
			return _field(16, 3.2, Vector3(1, 0.08, 0), 30.0, 24.0, 70.0, Vector3(0, 8, 0), 0.05, 0.12, Color(0.9, 0.74, 0.42, 0.5), false, at, box)
		"snow":
			return _field(16, 8.0, Vector3(0.12, 1, 0), 12.0, 8.0, 20.0, Vector3(0, 6, 0), 0.1, 0.22, Color(0.96, 0.98, 1.0, 0.7), false, at, box)
		"rain":
			return _field(24, 1.15, Vector3(0.18, 1, 0), 8.0, 220.0, 360.0, Vector3(0, 40, 0), 0.3, 0.48, Color(0.8, 0.88, 1.0, 0.4), true, at, Vector2(380, 280))
		"forest":
			return _field(8, 7.0, Vector3(0.2, -0.15, 0), 25.0, 6.0, 14.0, Vector3(0, 0, 0), 0.18, 0.34, Color(0.85, 1.0, 0.5, 0.8), false, at, box)
		"autumn":
			return _field(10, 6.0, Vector3(0.55, 1, 0), 24.0, 14.0, 32.0, Vector3(0, 12, 0), 0.22, 0.4, Color(0.95, 0.5, 0.16, 0.75), false, at, box)
		"blossom":
			return _field(12, 7.5, Vector3(0.35, 1, 0), 20.0, 8.0, 18.0, Vector3(0, 8, 0), 0.18, 0.34, Color(1.0, 0.75, 0.86, 0.7), false, at, box)
		"aurora":
			return _field(14, 9.0, Vector3(0.2, -0.15, 0), 36.0, 4.0, 14.0, Vector3(0, -3, 0), 0.08, 0.18, Color(0.7, 1.0, 0.85, 0.55), false, at + Vector2(0, -30), box)
		"galaxy":
			return _field(18, 10.0, Vector3(0, 0, 0), 8.0, 0.0, 3.0, Vector3(0, 0, 0), 0.05, 0.12, Color(1, 1, 1, 0.85), false, at, box)
		_:
			return null


func _field(amount: int, life: float, direction: Vector3, spread: float, speed_min: float, speed_max: float, gravity: Vector3, scale_min: float, scale_max: float, color: Color, streak: bool, at: Vector2 = Vector2(540, 960), extents: Vector2 = Vector2(560, 980)) -> Node2D:
	# GPUParticles2D on the phone GLES driver is part of the home-screen load.
	# The counts are small, so the CPU particle node draws the same field.
	var particles = CPUParticles2D.new() if OS.has_feature("mobile") else GPUParticles2D.new()
	particles.amount = amount
	particles.lifetime = life
	particles.preprocess = 2.0
	# visibility_rect exists on GPUParticles2D only. CPU particles are the phone path.
	if particles is GPUParticles2D:
		particles.visibility_rect = Rect2(-200, -200, 1480, 2320)
	particles.position = at
	particles.texture = _streak_tex() if streak else _dot_tex()
	var material := ParticleProcessMaterial.new()
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material.emission_box_extents = Vector3(extents.x, extents.y, 1)
	material.direction = direction
	material.spread = spread
	material.initial_velocity_min = speed_min
	material.initial_velocity_max = speed_max
	material.gravity = gravity
	material.scale_min = scale_min
	material.scale_max = scale_max
	material.color = color
	particles.process_material = material
	add_child(particles)
	return particles


func _dot_tex() -> Texture2D:
	if _dot:
		return _dot
	var image := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	for y in 24:
		for x in 24:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(12, 12)) / 12.0
			var alpha := clampf(1.0 - d, 0.0, 1.0)
			image.set_pixel(x, y, Color(1, 1, 1, alpha * alpha))
	_dot = ImageTexture.create_from_image(image)
	return _dot


func _streak_tex() -> Texture2D:
	if _streak:
		return _streak
	var image := Image.create(6, 28, false, Image.FORMAT_RGBA8)
	for y in 28:
		var alpha := clampf(1.0 - absf(float(y) - 14.0) / 14.0, 0.0, 1.0)
		for x in 6:
			var edge := clampf(1.0 - absf(float(x) - 2.5) / 2.5, 0.0, 1.0)
			image.set_pixel(x, y, Color(1, 1, 1, alpha * edge))
	_streak = ImageTexture.create_from_image(image)
	return _streak


func _clear() -> void:
	if _front and is_instance_valid(_front):
		_front.queue_free()
	_front = null
	for child in get_children():
		child.queue_free()
	_wash = null
	_particles = null
