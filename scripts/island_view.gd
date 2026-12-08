extends Control
class_name IslandView
## Original floating-island diorama for the home screen. Drawn in code.

const CampaignScript := preload("res://scripts/core/campaign.gd")

var scene_index := 0
var bob := 0.0
var t := 0.0

var _pal: Dictionary = {}
var _seed := 1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(delta: float) -> void:
	t += delta
	bob = sin(t * 1.15) * 10.0
	queue_redraw()


func show_scene(index: int) -> void:
	scene_index = clampi(index, 0, CampaignScript.SCENE_COUNT - 1)
	_pal = CampaignScript.scene_def(scene_index)
	_seed = 17 + scene_index * 97
	queue_redraw()


func _draw() -> void:
	if _pal.is_empty():
		return
	var c := size * 0.5 + Vector2(0, bob)
	_ground_shadow(c)
	match scene_index:
		0:
			_fire(c)
		1:
			_water(c)
		2:
			_sand(c)
		3:
			_snow(c)
		4:
			_rain(c)
		5:
			_forest(c)
		6:
			_autumn(c)
		7:
			_blossom(c)
		8:
			_aurora(c)
		_:
			_galaxy(c)


func _ground_shadow(c: Vector2) -> void:
	draw_set_transform(c + Vector2(0, 72), 0.0, Vector2(1.2, 0.22))
	draw_circle(Vector2.ZERO, 150.0, Color(0, 0, 0, 0.38))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _slab(c: Vector2, rock: Color, grass: Color, radius := 168.0) -> void:
	draw_set_transform(c + Vector2(0, 46), 0.0, Vector2(1.05, 0.42))
	draw_circle(Vector2.ZERO, radius, rock.darkened(0.25))
	draw_set_transform(c + Vector2(0, 8), 0.0, Vector2(1.0, 0.46))
	draw_circle(Vector2.ZERO, radius * 0.98, rock)
	draw_circle(Vector2(-18, -10), radius * 0.72, rock.lightened(0.08))
	draw_set_transform(c + Vector2(0, -18), 0.0, Vector2(1.0, 0.40))
	draw_circle(Vector2.ZERO, radius * 0.86, grass.darkened(0.08))
	draw_circle(Vector2(-30, -8), radius * 0.42, grass.lightened(0.12))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _pine(base: Vector2, h: float, leaf: Color, snowy := false) -> void:
	var trunk := Color(0.28, 0.18, 0.12)
	draw_rect(Rect2(base + Vector2(-5, -h * 0.28), Vector2(10, h * 0.32)), trunk)
	draw_colored_polygon(PackedVector2Array([
		base + Vector2(0, -h),
		base + Vector2(-h * 0.42, -h * 0.28),
		base + Vector2(h * 0.42, -h * 0.28),
	]), leaf)
	draw_colored_polygon(PackedVector2Array([
		base + Vector2(0, -h * 0.72),
		base + Vector2(-h * 0.34, -h * 0.12),
		base + Vector2(h * 0.34, -h * 0.12),
	]), leaf.lightened(0.08))
	if snowy:
		draw_colored_polygon(PackedVector2Array([
			base + Vector2(0, -h),
			base + Vector2(-16, -h + 22),
			base + Vector2(16, -h + 22),
		]), Color(0.9, 0.95, 1.0, 0.9))


func _round_tree(base: Vector2, h: float, leaf: Color) -> void:
	draw_rect(Rect2(base + Vector2(-6, -h * 0.45), Vector2(12, h * 0.5)), Color(0.32, 0.2, 0.12))
	draw_circle(base + Vector2(0, -h * 0.62), h * 0.38, leaf.darkened(0.06))
	draw_circle(base + Vector2(-h * 0.22, -h * 0.48), h * 0.26, leaf)
	draw_circle(base + Vector2(h * 0.2, -h * 0.5), h * 0.24, leaf.lightened(0.1))


func _cactus(base: Vector2, h: float, col: Color) -> void:
	draw_rect(Rect2(base + Vector2(-12, -h), Vector2(24, h)), col)
	draw_rect(Rect2(base + Vector2(-40, -h * 0.72), Vector2(28, 14)), col)
	draw_rect(Rect2(base + Vector2(-40, -h * 0.72), Vector2(14, 36)), col)
	draw_rect(Rect2(base + Vector2(12, -h * 0.5), Vector2(26, 14)), col)
	draw_rect(Rect2(base + Vector2(24, -h * 0.5), Vector2(14, -28)), col)


func _crystal(at: Vector2, h: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(0, -h),
		at + Vector2(h * 0.38, -h * 0.15),
		at + Vector2(0, h * 0.15),
		at + Vector2(-h * 0.38, -h * 0.15),
	]), col)
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(0, -h),
		at + Vector2(h * 0.38, -h * 0.15),
		at + Vector2(0, -h * 0.35),
	]), col.lightened(0.35))


func _fire(c: Vector2) -> void:
	_slab(c, Color(0.28, 0.16, 0.12), Color(0.22, 0.12, 0.1))
	var lava := Color(1.0, 0.42, 0.08, 0.95)
	draw_set_transform(c + Vector2(6, -6), 0.0, Vector2(0.7, 0.28))
	draw_circle(Vector2.ZERO, 70.0, lava.darkened(0.15))
	draw_circle(Vector2(-8, -6), 36.0, Color(1.0, 0.72, 0.2))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_cone(c + Vector2(-70, 10), 150.0, Color(0.22, 0.1, 0.08))
	_cone(c + Vector2(78, 24), 110.0, Color(0.18, 0.09, 0.08))
	var flick := 0.55 + 0.45 * sin(t * 7.0)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-8, -20),
		c + Vector2(-22, 16),
		c + Vector2(0, -70 - 16.0 * flick),
		c + Vector2(18, 10),
	]), Color(1.0, 0.55, 0.1, 0.85))
	_embers(c)


func _cone(base: Vector2, h: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		base + Vector2(0, -h),
		base + Vector2(-h * 0.55, 8),
		base + Vector2(h * 0.55, 8),
	]), col)
	draw_colored_polygon(PackedVector2Array([
		base + Vector2(0, -h),
		base + Vector2(h * 0.55, 8),
		base + Vector2(h * 0.12, 0),
	]), col.lightened(0.12))


func _embers(c: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	for i in 14:
		var p := c + Vector2(rng.randf_range(-120, 120), rng.randf_range(-40, 40))
		var y := fmod(t * rng.randf_range(18, 40) + i * 17.0, 90.0)
		draw_circle(p + Vector2(sin(t + i) * 6.0, -y), rng.randf_range(1.5, 3.2), Color(1.0, 0.62, 0.18, 0.75))


func _water(c: Vector2) -> void:
	_slab(c, Color(0.16, 0.28, 0.3), Color(0.12, 0.38, 0.32))
	var cliff := c + Vector2(-40, -10)
	draw_colored_polygon(PackedVector2Array([
		cliff + Vector2(-50, 20),
		cliff + Vector2(-10, -130),
		cliff + Vector2(36, 20),
	]), Color(0.28, 0.4, 0.42))
	var fall := 0.5 + 0.5 * sin(t * 4.0)
	draw_rect(Rect2(cliff + Vector2(-6, -110), Vector2(14, 120)), Color(0.75, 0.92, 1.0, 0.55 + fall * 0.2))
	draw_set_transform(c + Vector2(48, 0), 0.0, Vector2(0.85, 0.32))
	draw_circle(Vector2.ZERO, 78.0, Color(0.15, 0.55, 0.72, 0.9))
	draw_circle(Vector2(-10, -8), 28.0, Color(0.7, 0.92, 1.0, 0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _sand(c: Vector2) -> void:
	_slab(c, Color(0.42, 0.3, 0.16), Color(0.72, 0.55, 0.28))
	draw_set_transform(c + Vector2(-20, -30), 0.0, Vector2(1.1, 0.45))
	draw_circle(Vector2.ZERO, 90.0, Color(0.84, 0.66, 0.34))
	draw_circle(Vector2(30, 8), 50.0, Color(0.9, 0.74, 0.4))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_cactus(c + Vector2(70, 8), 92.0, Color(0.25, 0.48, 0.28))
	_cactus(c + Vector2(-78, 20), 64.0, Color(0.2, 0.4, 0.24))


func _snow(c: Vector2) -> void:
	_slab(c, Color(0.45, 0.55, 0.68), Color(0.82, 0.9, 0.98))
	_pine(c + Vector2(-50, 16), 150.0, Color(0.16, 0.32, 0.34), true)
	_pine(c + Vector2(46, 24), 112.0, Color(0.14, 0.28, 0.32), true)
	_pine(c + Vector2(8, 30), 78.0, Color(0.18, 0.34, 0.36), true)
	_flakes(c)


func _flakes(c: Vector2) -> void:
	for i in 16:
		var x := fmod(i * 47.0 + t * 18.0, 280.0) - 140.0
		var y := fmod(i * 31.0 + t * 28.0, 220.0) - 160.0
		draw_circle(c + Vector2(x, y), 2.2, Color(0.95, 0.98, 1.0, 0.8))


func _rain(c: Vector2) -> void:
	_slab(c, Color(0.2, 0.24, 0.32), Color(0.22, 0.32, 0.28))
	_round_tree(c + Vector2(-36, 20), 110.0, Color(0.16, 0.32, 0.28))
	_round_tree(c + Vector2(48, 28), 80.0, Color(0.14, 0.28, 0.26))
	draw_set_transform(c + Vector2(10, -150), 0.0, Vector2(1.3, 0.55))
	draw_circle(Vector2.ZERO, 78.0, Color(0.35, 0.4, 0.5, 0.9))
	draw_circle(Vector2(30, 6), 48.0, Color(0.28, 0.32, 0.42, 0.95))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for i in 18:
		var x := fmod(i * 29.0, 240.0) - 120.0
		var y := fmod(i * 17.0 + t * 220.0, 180.0) - 80.0
		draw_line(c + Vector2(x, y), c + Vector2(x - 4, y + 16), Color(0.7, 0.82, 1.0, 0.45), 2.0)


func _forest(c: Vector2) -> void:
	_slab(c, Color(0.16, 0.22, 0.14), Color(0.14, 0.36, 0.2))
	_round_tree(c + Vector2(-55, 18), 130.0, Color(0.1, 0.38, 0.2))
	_round_tree(c + Vector2(10, 8), 160.0, Color(0.12, 0.46, 0.24))
	_round_tree(c + Vector2(62, 24), 100.0, Color(0.16, 0.4, 0.18))
	_fireflies(c)


func _fireflies(c: Vector2) -> void:
	for i in 8:
		var a := t * 0.6 + i
		var p := c + Vector2(cos(a * 1.3 + i) * 90.0, sin(a) * 36.0 - 40.0)
		draw_circle(p, 3.0, Color(0.8, 1.0, 0.45, 0.35 + 0.4 * sin(t * 3.0 + i)))


func _autumn(c: Vector2) -> void:
	_slab(c, Color(0.32, 0.2, 0.12), Color(0.4, 0.26, 0.12))
	_round_tree(c + Vector2(-20, 12), 150.0, Color(0.78, 0.38, 0.1))
	_round_tree(c + Vector2(55, 26), 96.0, Color(0.7, 0.28, 0.1))
	for i in 8:
		var y := fmod(t * 30.0 + i * 24.0, 120.0)
		draw_circle(c + Vector2(-40.0 + i * 16.0 + sin(t + i) * 8.0, -80.0 + y), 3.5, Color(0.9, 0.45, 0.12, 0.8))


func _blossom(c: Vector2) -> void:
	_slab(c, Color(0.32, 0.2, 0.26), Color(0.4, 0.24, 0.32))
	draw_rect(Rect2(c + Vector2(-8, -70), Vector2(16, 100)), Color(0.36, 0.2, 0.22))
	draw_circle(c + Vector2(0, -110), 54.0, Color(0.95, 0.62, 0.74))
	draw_circle(c + Vector2(-40, -78), 36.0, Color(0.98, 0.72, 0.8))
	draw_circle(c + Vector2(42, -84), 32.0, Color(0.92, 0.5, 0.68))
	for i in 10:
		var y := fmod(t * 26.0 + i * 20.0, 140.0)
		draw_circle(c + Vector2(-50.0 + i * 12.0, -100.0 + y), 3.0, Color(1.0, 0.75, 0.84, 0.75))


func _aurora(c: Vector2) -> void:
	_slab(c, Color(0.28, 0.4, 0.48), Color(0.78, 0.9, 0.98))
	var pts := PackedVector2Array()
	for i in 16:
		var x := -150.0 + i * 20.0
		pts.append(c + Vector2(x, -150.0 + sin(t * 0.8 + i * 0.45) * 18.0))
	draw_polyline(pts, Color(0.3, 0.95, 0.7, 0.55), 10.0)
	pts = PackedVector2Array()
	for i in 16:
		var x := -140.0 + i * 19.0
		pts.append(c + Vector2(x, -120.0 + sin(t * 0.6 + i * 0.4 + 1.2) * 14.0))
	draw_polyline(pts, Color(0.45, 0.4, 0.95, 0.4), 8.0)
	_pine(c + Vector2(20, 24), 90.0, Color(0.12, 0.28, 0.32), true)


func _galaxy(c: Vector2) -> void:
	draw_set_transform(c + Vector2(0, 30), 0.0, Vector2(1.05, 0.48))
	draw_circle(Vector2.ZERO, 120.0, Color(0.12, 0.08, 0.2))
	draw_circle(Vector2(-16, -8), 70.0, Color(0.2, 0.12, 0.32))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_crystal(c + Vector2(-10, -10), 150.0, Color(0.55, 0.4, 0.95))
	_crystal(c + Vector2(48, 16), 80.0, Color(0.35, 0.75, 0.95))
	_crystal(c + Vector2(-62, 20), 64.0, Color(0.85, 0.45, 0.75))
	for i in 18:
		var a := i * 0.9 + t * 0.15
		var p := c + Vector2(cos(a) * (70.0 + (i % 5) * 18.0), sin(a * 1.3) * 40.0 - 20.0)
		var tw := 0.35 + 0.65 * absf(sin(t * 2.2 + i))
		draw_circle(p, 1.6, Color(0.9, 0.92, 1.0, tw))
