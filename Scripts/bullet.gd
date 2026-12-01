extends Area2D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if is_multiplayer_authority():
		await get_tree().create_timer(3).timeout
		queue_free()

@export var bullet_speed: float = 300.0
@export var damage: int = 1
var direction := Vector2.RIGHT
var owner_peer_id := 0


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return
	position += direction * bullet_speed * delta


func _on_body_entered(body: Node2D) -> void:
	if not multiplayer.is_server():
		return
	if not body.name.is_valid_int():
		queue_free()
		return
	var target_peer_id := body.name.to_int()
	if target_peer_id == owner_peer_id:
		return
	get_tree().current_scene.call("damage_player", target_peer_id, damage)
	queue_free()
	
