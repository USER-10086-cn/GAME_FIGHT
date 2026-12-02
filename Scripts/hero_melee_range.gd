extends Node2D

@export var radius: float = 48.0
@export_range(1.0, 180.0, 1.0) var arc_degrees: float = 110.0
@export var active_color := Color(1.0, 0.28, 0.16, 0.28)
@export var outline_color := Color(1.0, 0.55, 0.3, 0.9)

var aim_direction := Vector2.RIGHT
var is_showing := false
var show_full_circle := false
var _circle_radius := 0.0


func show_attack(direction: Vector2) -> void:
	aim_direction = direction.normalized()
	show_full_circle = false
	is_showing = true
	queue_redraw()
	await get_tree().create_timer(0.16).timeout
	is_showing = false
	queue_redraw()


func show_circle(circle_radius: float) -> void:
	_circle_radius = circle_radius
	show_full_circle = true
	is_showing = true
	queue_redraw()
	await get_tree().create_timer(0.22).timeout
	is_showing = false
	show_full_circle = false
	queue_redraw()


func _draw() -> void:
	if not is_showing or aim_direction.is_zero_approx():
		return
	if show_full_circle:
		draw_circle(Vector2.ZERO, _circle_radius, active_color)
		draw_arc(Vector2.ZERO, _circle_radius, 0.0, TAU, 48, outline_color, 2.0)
		return

	var center_angle := aim_direction.angle()
	var half_arc := deg_to_rad(arc_degrees * 0.5)
	var start_angle := center_angle - half_arc
	var points := PackedVector2Array([Vector2.ZERO])
	var segments := 24
	for index in range(segments + 1):
		var angle := start_angle + deg_to_rad(arc_degrees) * float(index) / segments
		points.append(Vector2.from_angle(angle) * radius)

	draw_colored_polygon(points, active_color)
	draw_line(Vector2.ZERO, Vector2.from_angle(start_angle) * radius, outline_color, 2.0)
	draw_line(Vector2.ZERO, Vector2.from_angle(start_angle + deg_to_rad(arc_degrees)) * radius, outline_color, 2.0)
	var arc_points := PackedVector2Array()
	for index in range(segments + 1):
		var angle := start_angle + deg_to_rad(arc_degrees) * float(index) / segments
		arc_points.append(Vector2.from_angle(angle) * radius)
	draw_polyline(arc_points, outline_color, 2.0)
