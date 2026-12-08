extends "res://scripts/splash_stage.gd"
## Prototype B. Glass shards fly in and lock into the logo, then a light sweeps the edges.

var _shards: Array = []
var _ready_shards := false


func _ready() -> void:
	super._ready()


func _apply_clock(t: float) -> void:
	if not _ready_shards:
		_slice()
	queue_redraw()


func _slice() -> void:
	var tex := logo_texture()
	if tex == null:
		return
	var image := tex.get_image()
	if image == null or image.get_width() < 8 or not image.get_used_rect().has_area():
		return
	_shards.clear()
	var cols := 12
	var rows := 4
	var cw := image.get_width() / cols
	var ch := image.get_height() / rows
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for row in rows:
		for col in cols:
			var region := Rect2i(col * cw, row * ch, cw, ch)
			var cell := image.get_region(region)
			if not _has_ink(cell):
				continue
			var sprite := ImageTexture.create_from_image(cell)
			_shards.append({
				"tex": sprite,
				"home": Vector2(50 + col * cw, 780 + row * ch),
				"from": Vector2(rng.randf_range(-200, 1280), rng.randf_range(200, 1700)),
				"spin": rng.randf_range(-2.4, 2.4),
				"delay": float(col + row) * 0.035,
			})
	_ready_shards = true


func _has_ink(cell: Image) -> bool:
	for y in range(0, cell.get_height(), 4):
		for x in range(0, cell.get_width(), 4):
			if cell.get_pixel(x, y).a > 0.15:
				return true
	return false


func _draw() -> void:
	_night(Rect2(Vector2.ZERO, Vector2(1080, 1920)))
	var t := clock()
	for shard in _shards:
		var u := clampf((t - float(shard["delay"])) / 0.72, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - u, 3.0)
		if u > 0.82:
			e += sin((u - 0.82) * 18.0) * 0.03 * (1.0 - u)
		var pos: Vector2 = (shard["from"] as Vector2).lerp(shard["home"], e)
		var tex: Texture2D = shard["tex"]
		draw_set_transform(pos + tex.get_size() * 0.5, float(shard["spin"]) * (1.0 - e), Vector2.ONE)
		draw_texture(tex, -tex.get_size() * 0.5, Color(0.9, 0.96, 1.0, clampf(u * 2.0, 0.0, 1.0)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var sweep := lerpf(-0.15, 1.15, smoothstep(0.95, 1.45, t))
	var x := sweep * 1080.0
	draw_line(Vector2(x, 760), Vector2(x, 1140), Color(0.8, 0.94, 1.0, 0.85 * smoothstep(0.9, 1.05, t)), 18.0)
	draw_line(Vector2(x - 14, 760), Vector2(x - 14, 1140), Color(0.5, 0.8, 1.0, 0.35), 36.0)
