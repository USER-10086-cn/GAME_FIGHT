extends Node2D

const PLAYER_SCENE := preload("res://Scenes/player.tscn")
const BULLET_SCENE := preload("res://Scenes/Bullet.tscn")

@export var slime_scene: PackedScene
@export var spawn_timer: Timer
@export var score: int = 0
@export var score_label: Label
@export var game_over_label: Label
@export var player_container: Node2D
@export var enemy_container: Node2D
@export var projectile_container: Node2D
@export var health_display: HBoxContainer

var _next_slime_id := 0
var _next_bullet_id := 0
var _spawn_positions: Dictionary = {}
var _spawn_request_retry_timer := 0.0


func _ready() -> void:
	if multiplayer.is_server():
		NetworkManager.peer_ready.connect(_on_peer_ready)
		NetworkManager.peer_left.connect(_on_peer_left)
		NetworkManager.fire_requested.connect(_spawn_bullet_for_peer)
		_spawn_player(1)
		for peer_id in multiplayer.get_peers():
			_spawn_player(peer_id)
	else:
		spawn_timer.stop()
		_request_spawn_after_scene_ready.call_deferred()
	_bind_camera_to_local_player.call_deferred()


func _process(_delta: float) -> void:
	if multiplayer.is_server():
		spawn_timer.wait_time = clampf(spawn_timer.wait_time - 0.2 * _delta, 1.0, 3.0)
	else:
		_spawn_request_retry_timer -= _delta
		if _find_local_player() == null and _spawn_request_retry_timer <= 0.0:
			_request_player_spawn()
	if score_label != null:
		score_label.text = "Score: " + str(score)
	_bind_camera_to_local_player()
	_update_health_label()


func _request_spawn_after_scene_ready() -> void:
	if multiplayer.multiplayer_peer != null and not multiplayer.is_server():
		_request_player_spawn()


func _request_player_spawn() -> void:
	if multiplayer.multiplayer_peer == null or multiplayer.is_server():
		return
	_spawn_request_retry_timer = 1.0
	NetworkManager.request_player_spawn.rpc_id(1)


func _bind_camera_to_local_player() -> void:
	var local_player := _find_local_player()
	var camera := get_node_or_null("Camera2D") as Camera2D
	if local_player != null and camera != null and camera.get("target") != local_player:
		camera.call("set_follow_target", local_player)


func _find_local_player() -> CharacterBody2D:
	var local_peer_id := multiplayer.get_unique_id()
	for child in player_container.get_children():
		if child is CharacterBody2D and child.get_multiplayer_authority() == local_peer_id:
			return child
	return null


func _on_peer_ready(peer_id: int) -> void:
	_spawn_player(peer_id)
	_broadcast_player_roster()


func _on_peer_left(peer_id: int) -> void:
	_remove_player.rpc(peer_id)


func _spawn_player(peer_id: int) -> void:
	if player_container.has_node(str(peer_id)):
		return

	_create_player_node(peer_id, _get_spawn_position(peer_id))


func _get_spawn_position(peer_id: int) -> Vector2:
	return Vector2(-249.0 if peer_id == 1 else -220.0, 40.0)


func _create_player_node(peer_id: int, spawn_position: Vector2) -> void:
	if player_container.has_node(str(peer_id)):
		return
	var player := PLAYER_SCENE.instantiate() as CharacterBody2D
	player.name = str(peer_id)
	player.set_multiplayer_authority(peer_id, true)
	_spawn_positions[peer_id] = spawn_position
	player.position = spawn_position
	player.set("spawn_position", spawn_position)
	player_container.add_child(player)


func _broadcast_player_roster() -> void:
	if not multiplayer.is_server():
		return
	for peer_id in multiplayer.get_peers():
		for player in player_container.get_children():
			_spawn_player_replica.rpc_id(peer_id, player.name.to_int(), player.global_position)


@rpc("authority", "call_remote", "reliable")
func _spawn_player_replica(peer_id: int, spawn_position: Vector2) -> void:
	if multiplayer.is_server():
		return
	_create_player_node(peer_id, spawn_position)


@rpc("authority", "call_local", "reliable")
func _remove_player(peer_id: int) -> void:
	var player := player_container.get_node_or_null(str(peer_id))
	if player != null:
		player.queue_free()


func _on_timer_slime() -> void:
	if not multiplayer.is_server():
		return

	var slime := slime_scene.instantiate() as Area2D
	slime.name = "Slime_%d" % _next_slime_id
	_next_slime_id += 1
	slime.position = Vector2(260.0, randf_range(50.0, 115.0))
	enemy_container.add_child(slime)


func _spawn_bullet_for_peer(peer_id: int, aim_direction: Vector2) -> void:
	var player := player_container.get_node_or_null(str(peer_id)) as CharacterBody2D
	if player == null or bool(player.get("is_game_over")):
		return
	if aim_direction.is_zero_approx():
		return

	var bullet := BULLET_SCENE.instantiate() as Area2D
	bullet.name = "Bullet_%d" % _next_bullet_id
	_next_bullet_id += 1
	bullet.set_multiplayer_authority(1, true)
	bullet.position = player.position + aim_direction.normalized() * 12.0
	bullet.rotation = aim_direction.angle()
	bullet.set("direction", aim_direction.normalized())
	bullet.set("owner_peer_id", peer_id)
	projectile_container.add_child(bullet)


func damage_player(peer_id: int, damage: int) -> void:
	if not multiplayer.is_server():
		return
	var player := player_container.get_node_or_null(str(peer_id))
	if player != null:
		player.call("apply_damage", damage)


func _update_health_label() -> void:
	if health_display == null:
		return
	var local_player := _find_local_player()
	if local_player == null:
		health_display.call("set_health", 0, 6)
		return
	health_display.call("set_health", int(local_player.get("current_health")), int(local_player.get("max_health")))


func show_game_over() -> void:
	game_over_label.visible = true
