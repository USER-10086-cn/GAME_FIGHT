extends CharacterBody2D


@export var move_speed : float = 50
@export var gravity: float = 980.0
@export var jump_velocity: float = -350.0
@export_range(0.0, 1.0, 0.05) var jump_hold_gravity_scale: float = 0.35
@export var max_jump_hold_time: float = 0.2
@export var max_health: int = 6
@export var respawn_delay: float = 1.0
@export var animator : AnimatedSprite2D
@export var bullet_audio : AudioStreamPlayer
var current_health: int = 6
var is_game_over : bool = false
var jump_hold_time: float = 0.0
var _last_animation: StringName = &""
var _last_facing_left := false
var _fire_cooldown := 0.0
var spawn_position := Vector2.ZERO
var _is_local_player := false
var movement_locked := false
var _stun_landing_requested := false


func _enter_tree() -> void:
	if name.is_valid_int():
		configure_peer_authority(name.to_int())


func _ready() -> void:
	current_health = max_health
	if name.is_valid_int():
		configure_peer_authority(name.to_int())
	if _is_local_player:
		_last_facing_left = animator.flip_h


func configure_peer_authority(owner_peer_id: int) -> void:
	set_multiplayer_authority(owner_peer_id, true)
	$HealthSynchronizer.set_multiplayer_authority(1, true)
	_is_local_player = owner_peer_id == multiplayer.get_unique_id()
	if _is_local_player:
		spawn_position = global_position

func _process(_delta: float) -> void:
	if velocity.x == 0.0 or not is_on_floor() or is_game_over:
		$AudioStreamPlayer3.stop()
	elif not $AudioStreamPlayer3.playing:
		$AudioStreamPlayer3.play()


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	_fire_cooldown = maxf(_fire_cooldown - delta, 0.0)
	if not _is_local_player or is_game_over:
		return
	if movement_locked:
		velocity.y += gravity * delta
		move_and_slide()
		if is_on_floor() and not _stun_landing_requested:
			_stun_landing_requested = true
			if multiplayer.is_server():
				set_movement_locked.rpc(false)
			else:
				NetworkManager.request_stun_landed.rpc_id(1)
		if not multiplayer.get_peers().is_empty():
			sync_position.rpc(position)
		return

	var horizontal_direction := Input.get_axis("left", "right")
	velocity.x = horizontal_direction * move_speed

	if is_on_floor():
		jump_hold_time = 0.0
		_on_ground_jump()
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
			if Input.is_action_just_pressed("jump"):
				_try_extra_jump()

	_apply_special_movement(delta, horizontal_direction)

	var desired_animation: StringName = &"idle" if is_zero_approx(horizontal_direction) else &"run"
	var facing_left := horizontal_direction < 0.0 if not is_zero_approx(horizontal_direction) else _last_facing_left
	if desired_animation != _last_animation or facing_left != _last_facing_left:
		sync_visual_state.rpc(desired_animation, facing_left)
		_last_animation = desired_animation
		_last_facing_left = facing_left

	move_and_slide()
	if not multiplayer.get_peers().is_empty():
		sync_position.rpc(position)
	if Input.is_action_just_pressed("fire"):
		_handle_primary_attack()


func _handle_primary_attack() -> void:
	request_fire()


func _on_ground_jump() -> void:
	pass


func _try_extra_jump() -> bool:
	return false


func _apply_special_movement(_delta: float, _horizontal_direction: float) -> void:
	pass


func receive_hit_knockback(impulse: Vector2, lock_until_landing: bool) -> void:
	if not multiplayer.is_server():
		return
	apply_hit_knockback.rpc(impulse, lock_until_landing)


@rpc("any_peer", "call_local", "reliable")
func apply_hit_knockback(impulse: Vector2, lock_until_landing: bool) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	velocity = impulse
	movement_locked = lock_until_landing
	_stun_landing_requested = false


@rpc("any_peer", "call_local", "reliable")
func set_movement_locked(should_lock: bool) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	movement_locked = should_lock
	_stun_landing_requested = false


func release_movement_lock() -> void:
	if multiplayer.is_server():
		set_movement_locked.rpc(false)


func request_fire() -> void:
	if not _is_local_player or is_game_over or _fire_cooldown > 0.0:
		return

	var aim_direction := get_aim_direction()
	if aim_direction.is_zero_approx():
		return
	_fire_cooldown = 0.25
	if multiplayer.is_server():
		NetworkManager.fire_requested.emit(name.to_int(), aim_direction)
	else:
		NetworkManager.request_fire.rpc_id(1, aim_direction)
	bullet_audio.play()


func get_aim_direction() -> Vector2:
	var aim_vector := get_global_mouse_position() - global_position
	return aim_vector.normalized() if not aim_vector.is_zero_approx() else Vector2.ZERO


func apply_damage(amount: int) -> void:
	if not multiplayer.is_server() or is_game_over or amount <= 0:
		return
	current_health = maxi(current_health - amount, 0)
	if current_health == 0:
		is_game_over = true
		show_death.rpc()
		_respawn_after_delay()


func _respawn_after_delay() -> void:
	await get_tree().create_timer(respawn_delay).timeout
	if not is_inside_tree():
		return
	current_health = max_health
	velocity = Vector2.ZERO
	global_position = spawn_position
	is_game_over = false
	_reset_after_respawn.rpc(spawn_position, current_health)


@rpc("any_peer", "call_local", "reliable")
func show_death() -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	animator.play("over")
	$AudioStreamPlayer2.play()


@rpc("any_peer", "call_local", "reliable")
func _reset_after_respawn(position_to_restore: Vector2, health_to_restore: int) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	global_position = position_to_restore
	current_health = health_to_restore
	velocity = Vector2.ZERO
	is_game_over = false
	animator.play("idle")


@rpc("authority", "call_remote", "unreliable_ordered")
func sync_position(remote_position: Vector2) -> void:
	if not is_game_over and remote_position.is_finite():
		position = remote_position


@rpc("authority", "call_local", "reliable")
func sync_visual_state(animation_name: StringName, facing_left: bool) -> void:
	if animator.sprite_frames.has_animation(animation_name):
		animator.play(animation_name)
	animator.flip_h = facing_left
