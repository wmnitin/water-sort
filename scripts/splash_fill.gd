extends Control
class_name SplashFill
## Glass tube that fills from the bottom. Used on the launch splash.

var amount := 0.0


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var cx := size.x * 0.5
	var top := 28.0
	var bot := size.y - 24.0
	var radius := 74.0
	var fill := clampf(amount, 0.0, 1.0)
	var inner_top := top + radius
	var inner_bot := bot - radius
	var surface := lerpf(inner_bot, inner_top, fill)
	var liquid := Color("3EC6C0")
	if fill > 0.02:
		draw_rect(Rect2(cx - radius + 10.0, surface, (radius - 10.0) * 2.0, inner_bot - surface), liquid)
		draw_circle(Vector2(cx, inner_bot), radius - 10.0, liquid)
		if surface < inner_bot - 4.0:
			draw_set_transform(Vector2(cx, surface), 0.0, Vector2(1.0, 0.28))
			draw_circle(Vector2.ZERO, radius - 12.0, liquid.lightened(0.18))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Glass shell.
	draw_rect(Rect2(cx - radius, inner_top, radius * 2.0, inner_bot - inner_top), Color(1, 1, 1, 0.05))
	var rim := Color(0.9, 0.94, 1.0, 0.72)
	draw_arc(Vector2(cx, inner_top), radius, PI, TAU, 32, rim, 7.0, true)
	draw_arc(Vector2(cx, inner_bot), radius, 0.0, PI, 32, rim, 7.0, true)
	draw_line(Vector2(cx - radius, inner_top), Vector2(cx - radius, inner_bot), rim, 7.0)
	draw_line(Vector2(cx + radius, inner_top), Vector2(cx + radius, inner_bot), rim, 7.0)
	draw_line(Vector2(cx - 22.0, inner_top + 18.0), Vector2(cx - 22.0, inner_bot - 18.0), Color(1, 1, 1, 0.28), 8.0)
	draw_set_transform(Vector2(cx, inner_top), 0.0, Vector2(1.15, 0.28))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, rim, 7.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
