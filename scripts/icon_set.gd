extends RefCounted
class_name IconSet

## Original line icons rasterised at runtime. No external art.

static var _cache: Dictionary = {}


static func texture(kind: String) -> Texture2D:
	if _cache.has(kind):
		return _cache[kind]
	var tex := _raster(kind, Color.WHITE)
	_cache[kind] = tex
	return tex


static func badge(fill: Color) -> Texture2D:
	var key := "badge_%s" % fill.to_html(false)
	if _cache.has(key):
		return _cache[key]
	var tex := _raster("badge", fill)
	_cache[key] = tex
	return tex


static func _raster(kind: String, tint: Color) -> ImageTexture:
	var size := 128
	var ss := 2
	var big := size * ss
	var img := Image.create(big, big, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in big:
		for x in big:
			var p := Vector2(float(x) + 0.5, float(y) + 0.5) / float(ss)
			var a := _alpha(kind, p)
			if a > 0.004:
				var col := tint
				col.a = clampf(a, 0.0, 1.0)
				if kind == "badge":
					# White check sitting on the tinted disc.
					var mark := _check_mark(p)
					col = tint.lerp(Color.WHITE, mark)
					col.a = clampf(maxf(a, mark), 0.0, 1.0)
				img.set_pixel(x, y, col)
	img.resize(size, size, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)


static func _alpha(kind: String, p: Vector2) -> float:
	match kind:
		"undo":
			return _undo(p)
		"restart":
			return _restart(p)
		"hint":
			return _hint(p)
		"extra":
			return maxf(_vial(p, Vector2(46, 70), 22.0), _plus(p, Vector2(100, 96), 18.0, 6.5))
		"vial":
			return _vial(p, Vector2(64, 70), 22.0)
		"patterns":
			return _patterns(p)
		"home":
			return _home(p)
		"lock":
			return _lock(p)
		"gear":
			return _gear(p)
		"badge":
			return _fill_circle(p, Vector2(64, 64), 54.0)
		_:
			return 0.0


static func _undo(p: Vector2) -> float:
	# A hooked arrow pointing left. Not a circle, so it doesn't read as restart.
	var pts: Array[Vector2] = [
		Vector2(100, 86), Vector2(100, 46), Vector2(34, 46),
	]
	var stroke := _stroke(p, pts, 16.0)
	var tip := Vector2(34, 46)
	var head := _triangle(p, tip + Vector2(-4, 0), tip + Vector2(22, -16), tip + Vector2(22, 16))
	return maxf(stroke, head)


static func _restart(p: Vector2) -> float:
	# A near-complete ring with an arrowhead: a reload loop, not a left hook.
	var pts: Array[Vector2] = []
	for i in 28:
		var a := lerpf(0.7, 5.5, float(i) / 27.0)
		pts.append(Vector2(64, 66) + Vector2(cos(a), sin(a)) * 36.0)
	var stroke := _stroke(p, pts, 16.0)
	return maxf(stroke, _arrow_head(p, pts))


static func _hint(p: Vector2) -> float:
	var bulb := _fill_circle(p, Vector2(64, 50), 26.0)
	var neck := 0.0
	if p.x > 52.0 and p.x < 76.0 and p.y > 70.0 and p.y < 86.0:
		neck = 1.0
	if p.x > 56.0 and p.x < 72.0 and p.y > 86.0 and p.y < 96.0:
		neck = 1.0
	var rays := 0.0
	var tips: Array[Vector2] = [
		Vector2(64, 14), Vector2(28, 30), Vector2(100, 30), Vector2(22, 58), Vector2(106, 58)
	]
	var roots: Array[Vector2] = [
		Vector2(64, 28), Vector2(40, 40), Vector2(88, 40), Vector2(38, 58), Vector2(90, 58)
	]
	for i in tips.size():
		rays = maxf(rays, _band(_dist_seg(p, roots[i], tips[i]), 5.0))
	return maxf(bulb, maxf(neck, rays))


static func _patterns(p: Vector2) -> float:
	var inside := _fill_circle(p, Vector2(64, 64), 40.0)
	var stripe := _band(absf(fmod(p.x + p.y + 80.0, 18.0) - 9.0), 4.2)
	return inside * stripe


static func _vial(p: Vector2, c: Vector2, radius: float) -> float:
	# Tall filled test tube. A short squat shape was reading as a bell.
	var top := c.y - radius * 2.7
	var d := p - c
	var sd: float = absf(d.x) - radius if d.y <= 0.0 else d.length() - radius
	sd = maxf(sd, top - p.y)
	var body := _cover(sd)
	var lip := _cover(_ellipse_sd(p, Vector2(c.x, top), radius * 1.22, maxf(3.2, radius * 0.28)))
	var mouth := _cover(_ellipse_sd(p, Vector2(c.x, top - 0.4), radius * 0.46, maxf(1.6, radius * 0.12)))
	return clampf(maxf(body, lip) - mouth, 0.0, 1.0)


static func _plus(p: Vector2, c: Vector2, arm: float, thick: float) -> float:
	var h := 0.0
	if absf(p.x - c.x) <= arm and absf(p.y - c.y) <= thick:
		h = 1.0
	if absf(p.y - c.y) <= arm and absf(p.x - c.x) <= thick:
		h = 1.0
	return h


static func _home(p: Vector2) -> float:
	var roof := _triangle(p, Vector2(64, 18), Vector2(18, 62), Vector2(110, 62))
	var body := 0.0
	if p.x > 40.0 and p.x < 88.0 and p.y > 58.0 and p.y < 108.0:
		body = 1.0
	var door := 0.0
	if p.x > 54.0 and p.x < 74.0 and p.y > 78.0 and p.y < 108.0:
		door = 1.0
	return clampf(maxf(roof, body) - door, 0.0, 1.0)


static func _gear(p: Vector2) -> float:
	var center := Vector2(64, 64)
	var dist := p.distance_to(center)
	var teeth := 0.0
	if dist > 34.0 and dist < 54.0:
		var ang := fposmod(atan2(p.y - center.y, p.x - center.x), TAU)
		if fposmod(ang, TAU / 8.0) < TAU / 16.0:
			teeth = 1.0
	var ring := _band(absf(dist - 30.0), 8.0)
	var hub := _fill_circle(p, center, 12.0)
	if _fill_circle(p, center, 5.5) > 0.5:
		return 0.0
	return maxf(teeth, maxf(ring, hub))


static func _lock(p: Vector2) -> float:
	var body := 0.0
	if p.x > 34.0 and p.x < 94.0 and p.y > 58.0 and p.y < 108.0:
		body = 1.0
	var shackle := _ring_arc(p, Vector2(64, 58), 22.0, 8.0)
	# Keep only the upper half of the shackle.
	if p.y > 60.0:
		shackle = 0.0
	return maxf(body, shackle)


static func _ring_arc(p: Vector2, c: Vector2, radius: float, thick: float) -> float:
	return _band(absf(p.distance_to(c) - radius), thick * 0.5)


static func _check_mark(p: Vector2) -> float:
	var a := _band(_dist_seg(p, Vector2(40, 66), Vector2(56, 84)), 5.5)
	var b := _band(_dist_seg(p, Vector2(56, 84), Vector2(92, 46)), 5.5)
	return maxf(a, b)


static func _arrow_head(p: Vector2, pts: Array[Vector2]) -> float:
	if pts.size() < 4:
		return 0.0
	var tip: Vector2 = pts[pts.size() - 1]
	var prev: Vector2 = pts[pts.size() - 4]
	var dir := (tip - prev).normalized()
	var n := Vector2(-dir.y, dir.x)
	var base := tip - dir * 16.0
	return _triangle(p, tip + dir * 2.0, base + n * 11.0, base - n * 11.0)


static func _stroke(p: Vector2, pts: Array[Vector2], width: float) -> float:
	var d := 10000.0
	for i in range(pts.size() - 1):
		d = minf(d, _dist_seg(p, pts[i], pts[i + 1]))
	return _band(d, width * 0.5)


static func _triangle(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> float:
	var v0 := c - a
	var v1 := b - a
	var v2 := p - a
	var dot00 := v0.dot(v0)
	var dot01 := v0.dot(v1)
	var dot02 := v0.dot(v2)
	var dot11 := v1.dot(v1)
	var dot12 := v1.dot(v2)
	var den := dot00 * dot11 - dot01 * dot01
	if absf(den) < 0.0001:
		return 0.0
	var inv := 1.0 / den
	var u := (dot11 * dot02 - dot01 * dot12) * inv
	var v := (dot00 * dot12 - dot01 * dot02) * inv
	if u >= -0.02 and v >= -0.02 and u + v <= 1.04:
		return 1.0
	return 0.0


static func _dist_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _band(dist_to_center: float, half_width: float) -> float:
	var edge := half_width
	if dist_to_center <= edge - 0.8:
		return 1.0
	if dist_to_center >= edge + 1.1:
		return 0.0
	var t := (dist_to_center - (edge - 0.8)) / 1.9
	t = t * t * (3.0 - 2.0 * t)
	return 1.0 - t


static func _fill_circle(p: Vector2, c: Vector2, r: float) -> float:
	return _cover(p.distance_to(c) - r)


static func _cover(sd: float) -> float:
	if sd <= -1.1:
		return 1.0
	if sd >= 1.1:
		return 0.0
	var t := (sd + 1.1) / 2.2
	t = t * t * (3.0 - 2.0 * t)
	return 1.0 - t


static func _ellipse_sd(p: Vector2, c: Vector2, rx: float, ry: float) -> float:
	var d := Vector2((p.x - c.x) / rx, (p.y - c.y) / maxf(ry, 0.001))
	return d.length() - 1.0
