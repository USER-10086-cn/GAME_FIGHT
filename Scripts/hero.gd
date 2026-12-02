extends "res://Scripts/player.gd"

@export_range(0.1, 3.0, 0.05) var melee_cooldown: float = 0.7
@export_range(0.1, 5.0, 0.05) var dart_volley_cooldown: float = 1.3
@export_range(0.1, 3.0, 0.05) var wall_climb_speed: float = 220.0
@export_range(0.0, 1.0, 0.05) var wall_slide_speed: float = 35.0
@export_range(0.0, 40.0, 1.0) var wall_climb_horizontal_drift: float = 14.0
@export var double_jump_velocity: float = -330.0
@export_range(0.1, 5.0, 0.1) var down_skill_cooldown: float = 2.0
@export_range(0.1, 3.0, 0.05) var dash_cooldown: float = 1.0
@export var dash_speed: float = 560.0
@export var dash_duration: float = 0.16

var _melee_cooldown_left := 0.0
var _dart_volley_cooldown_left := 0.0
var _down_skill_cooldown_left := 0.0
var _dash_cooldown_left := 0.0
var _dash_time_left := 0.0
var _dash_direction := Vector2.ZERO
var _jumps_used := 0


func _ready() -> void:
	super._ready()
	var melee_shape := $MeleeHitbox/CollisionShape2D.shape as CircleShape2D
	$MeleeRange.radius = melee_shape.radius


func _physics_process(delta: float) -> void:
	_melee_cooldown_left = maxf(_melee_cooldown_left - delta, 0.0)
	_dart_volley_cooldown_left = maxf(_dart_volley_cooldown_left - delta, 0.0)
	_down_skill_cooldown_left = maxf(_down_skill_cooldown_left - delta, 0.0)
	_dash_cooldown_left = maxf(_dash_cooldown_left - delta, 0.0)
	_dash_time_left = maxf(_dash_time_left - delta, 0.0)
	super._physics_process(delta)
	if _is_local_player and Input.is_action_just_pressed("down") and _down_skill_cooldown_left <= 0.0:
		_use_down_skill()


func _on_ground_jump() -> void:
	_jumps_used = 1


func _try_extra_jump() -> bool:
	if is_on_wall():
		return false
	if _jumps_used >= 2:
		return false
	_jumps_used += 1
	velocity.y = double_jump_velocity
	return true


func _apply_special_movement(_delta: float, horizontal_direction: float) -> void:
	if _dash_time_left > 0.0:
		velocity = _dash_direction * dash_speed
		return
	if is_on_floor() or not is_on_wall():
		return
	var wall_normal := get_wall_normal()
	var pressing_toward_wall := not is_zero_approx(horizontal_direction) and horizontal_direction * wall_normal.x < 0.0
	if pressing_toward_wall and Input.is_action_pressed("up"):
		velocity.y = -wall_climb_speed
		velocity.x = wall_normal.x * wall_climb_horizontal_drift
		return
	if Input.is_action_pressed("down"):
		velocity.y = wall_climb_speed
		return
	velocity.y = wall_slide_speed


func _handle_primary_attack() -> void:
	if Input.is_key_pressed(KEY_CTRL):
		_start_dash()
		return
	if Input.is_key_pressed(KEY_SHIFT):
		_throw_dart_volley()
		return
	if not _is_local_player or is_game_over or _melee_cooldown_left > 0.0:
		return
	var aim_direction := get_aim_direction()
	if aim_direction.is_zero_approx():
		return
	_melee_cooldown_left = melee_cooldown
	$MeleeRange.show_attack(aim_direction)
	if multiplayer.is_server():
		NetworkManager.melee_requested.emit(name.to_int(), aim_direction)
	else:
		NetworkManager.request_melee.rpc_id(1, aim_direction)


func _throw_dart_volley() -> void:
	if not _is_local_player or is_game_over or _dart_volley_cooldown_left > 0.0:
		return
	var aim_direction := get_aim_direction()
	if aim_direction.is_zero_approx():
		return
	_dart_volley_cooldown_left = dart_volley_cooldown
	if multiplayer.is_server():
		NetworkManager.dart_volley_requested.emit(name.to_int(), aim_direction)
	else:
		NetworkManager.request_dart_volley.rpc_id(1, aim_direction)
	bullet_audio.play()


func _use_down_skill() -> void:
	_down_skill_cooldown_left = down_skill_cooldown
	$MeleeRange.show_circle(64.0)
	if multiplayer.is_server():
		NetworkManager.down_skill_requested.emit(name.to_int())
	else:
		NetworkManager.request_down_skill.rpc_id(1)


func _start_dash() -> void:
	if not _is_local_player or is_game_over or _dash_cooldown_left > 0.0:
		return
	_dash_direction = get_aim_direction()
	if _dash_direction.is_zero_approx():
		return
	_dash_cooldown_left = dash_cooldown
	_dash_time_left = dash_duration
