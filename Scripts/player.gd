extends CharacterBody2D


@export var move_speed : float = 50
@export var gravity: float = 980.0
@export var jump_velocity: float = -350.0
@export_range(0.0, 1.0, 0.05) var jump_hold_gravity_scale: float = 0.35
@export var max_jump_hold_time: float = 0.2
@export var animator : AnimatedSprite2D
var is_game_over : bool = false
var jump_hold_time: float = 0.0
@export var bullet_audio : AudioStreamPlayer
var _last_animation: StringName = &""
var _last_facing_left := false


func _enter_tree() -> void:
	if name.is_valid_int():
		set_multiplayer_authority(name.to_int(), true)


func _ready() -> void:
	if is_multiplayer_authority():
		_last_facing_left = animator.flip_h

func _process(delta: float) -> void:
	if velocity.x == 0.0 or not is_on_floor() or is_game_over:
		$AudioStreamPlayer3.stop()
	elif not $AudioStreamPlayer3.playing:
		$AudioStreamPlayer3.play()


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority() or is_game_over:
		return

	var horizontal_direction := Input.get_axis("left", "right")
	velocity.x = horizontal_direction * move_speed

	if is_on_floor():
		jump_hold_time = 0.0
		if Input.is_action_just_pressed("jump"):
			velocity.y = jump_velocity
			jump_hold_time = 0.0
	else:
		if velocity.y < 0.0 and Input.is_action_pressed("jump") and jump_hold_time < max_jump_hold_time:
			var hold_delta := minf(delta, max_jump_hold_time - jump_hold_time)
			velocity.y += gravity * jump_hold_gravity_scale * hold_delta
			jump_hold_time += hold_delta
			velocity.y += gravity * (delta - hold_delta)
		else:
			velocity.y += gravity * delta
			if Input.is_action_just_released("jump") and velocity.y < 0.0 and jump_hold_time < max_jump_hold_time:
				velocity.y *= 0.5

	var desired_animation: StringName = &"idle" if is_zero_approx(horizontal_direction) else &"run"
	var facing_left := horizontal_direction < 0.0 if not is_zero_approx(horizontal_direction) else _last_facing_left
	if desired_animation != _last_animation or facing_left != _last_facing_left:
		sync_visual_state.rpc(desired_animation, facing_left)
		_last_animation = desired_animation
		_last_facing_left = facing_left

	move_and_slide()
	
		
	
@rpc("any_peer", "call_local", "reliable")
func game_over() -> void:
	if not is_game_over:
		
		is_game_over=true
		
		$AudioStreamPlayer2.play()
		
		animator.play("over")
		
		get_tree().current_scene.show_game_over()
		
		await get_tree().create_timer(3).timeout
		get_tree().reload_current_scene()


func _on_fire() -> void:
	if not is_multiplayer_authority() or velocity.x != 0.0 or is_game_over:
		return

	if multiplayer.is_server():
		NetworkManager.fire_requested.emit(name.to_int(), -1.0 if animator.flip_h else 1.0)
	else:
		NetworkManager.request_fire.rpc_id(1, -1.0 if animator.flip_h else 1.0)
	bullet_audio.play()


@rpc("authority", "call_local", "reliable")
func sync_visual_state(animation_name: StringName, facing_left: bool) -> void:
	if animator.sprite_frames.has_animation(animation_name):
		animator.play(animation_name)
	animator.flip_h = facing_left
