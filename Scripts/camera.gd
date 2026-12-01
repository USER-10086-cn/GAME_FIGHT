extends Camera2D

## Target whose position controls the camera.
@export var target_path: NodePath
## World-space size of the rectangle in which the target can move without moving the camera.
@export var dead_zone_size: Vector2 = Vector2(40.0, 20.0)
## Higher values make the camera catch up faster after the target leaves the dead zone.
@export_range(0.1, 20.0, 0.1) var follow_speed: float = 6.0

var target: Node2D


func _ready() -> void:
	if not target_path.is_empty():
		set_follow_target(get_node_or_null(target_path) as Node2D)


func set_follow_target(new_target: Node2D) -> void:
	target = new_target
	if target != null:
		global_position = target.global_position
		enabled = true
		make_current()


func _process(_delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return

	var target_offset := target.global_position - global_position
	var half_zone := dead_zone_size * 0.5
	var camera_shift := Vector2.ZERO

	if absf(target_offset.x) > half_zone.x:
		camera_shift.x = target_offset.x - signf(target_offset.x) * half_zone.x
	if absf(target_offset.y) > half_zone.y:
		camera_shift.y = target_offset.y - signf(target_offset.y) * half_zone.y

	if camera_shift != Vector2.ZERO:
		var weight := 1.0 - exp(-follow_speed * _delta)
		global_position += camera_shift * weight
