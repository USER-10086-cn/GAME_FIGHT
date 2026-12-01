extends Area2D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if is_multiplayer_authority():
		await get_tree().create_timer(3).timeout
		queue_free()

@export var bullet_speed: float = 300.0
var direction: float = 1.0


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return
	position += Vector2(bullet_speed * direction, 0.0) * delta
	
