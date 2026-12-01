extends Area2D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.

@export var slime_speed : float = -100

var is_die : bool=false


func _enter_tree() -> void:
	set_multiplayer_authority(1, true)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return
	if not is_die:
		position += Vector2(slime_speed, 0.0) * delta
	if position.x < -267.0:
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	if is_multiplayer_authority() and body is CharacterBody2D and not is_die:
		body.call("apply_damage", 1)

@export var animator : AnimatedSprite2D
func _on_area_entered(area: Area2D) -> void:
	if is_multiplayer_authority() and area.is_in_group("bullet"):
		get_tree().current_scene.score += 1
		$AudioStreamPlayer.play()
		area.queue_free()
		is_die=true
		animator.play("die")
		await get_tree().create_timer(0.6).timeout
		queue_free()
