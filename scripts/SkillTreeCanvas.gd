extends Control
## Draws the connecting edges and the central hub of the radial skill tree.
## Node buttons are added as children by SkillTree.gd; this only paints the
## lines behind them and the glowing core.

var edges: Array = []          # each: {from: Vector2, to: Vector2, color: Color, width: float}
var hub_pos: Vector2 = Vector2.ZERO
var hub_radius: float = 30.0
var t: float = 0.0

func _process(delta: float) -> void:
	# On Low graphics the core stops animating (static redraw only).
	if Settings.effects_enabled():
		t += delta
	queue_redraw()

func _draw() -> void:
	for e in edges:
		draw_line(e.from, e.to, e.color, e.width, true)
	if hub_pos == Vector2.ZERO:
		return
	# Soft glow rings for the reincarnation core.
	var pulse := 0.5 + 0.5 * sin(t * 2.0)
	draw_circle(hub_pos, hub_radius + 10.0, Color(0.35, 0.45, 0.8, 0.10 + 0.06 * pulse))
	draw_circle(hub_pos, hub_radius + 2.0, Color(0.10, 0.14, 0.26, 0.85))
	draw_arc(hub_pos, hub_radius, 0.0, TAU, 64, Color(0.55, 0.75, 1.0, 0.9), 2.5, true)
	draw_arc(hub_pos, hub_radius - 7.0, t * 0.6, t * 0.6 + TAU * 0.75, 48, Color(0.72, 0.55, 1.0, 0.8), 2.0, true)
	draw_circle(hub_pos, 7.0, Color(0.85, 0.92, 1.0))
