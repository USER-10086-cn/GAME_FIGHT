extends Node

signal status_changed(message: String)
signal peer_ready(peer_id: int)
signal peer_left(peer_id: int)
signal fire_requested(peer_id: int, aim_direction: Vector2)
signal melee_requested(peer_id: int, aim_direction: Vector2)
signal dart_volley_requested(peer_id: int, aim_direction: Vector2)
signal down_skill_requested(peer_id: int)
signal stun_landed_requested(peer_id: int)

const DEFAULT_PORT := 7000
const MAX_CLIENTS := 1
const MENU_SCENE_PATH := "res://Scenes/main_menu.tscn"
const AVAILABLE_MAPS := ["res://Scenes/Game.tscn"]

var is_host := false
var selected_map_path := ""


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func start_host(map_path: String) -> void:
	if not AVAILABLE_MAPS.has(map_path):
		status_changed.emit("所选地图不可用。")
		return

	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(DEFAULT_PORT, MAX_CLIENTS)
	if error != OK:
		status_changed.emit("创建房间失败，错误码：%s" % error)
		return

	selected_map_path = map_path
	is_host = true
	multiplayer.multiplayer_peer = peer
	status_changed.emit("房间已创建，等待玩家加入。")
	get_tree().change_scene_to_file(selected_map_path)


func start_client(address: String) -> void:
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, DEFAULT_PORT)
	if error != OK:
		status_changed.emit("连接失败，错误码：%s" % error)
		return

	is_host = false
	selected_map_path = ""
	multiplayer.multiplayer_peer = peer
	status_changed.emit("正在连接房主 %s..." % address)


func _on_peer_connected(peer_id: int) -> void:
	if not is_host:
		return

	if selected_map_path.is_empty():
		multiplayer.multiplayer_peer.disconnect_peer(peer_id)
		return

	_send_game_scene.rpc_id(peer_id, selected_map_path)


func _on_peer_disconnected(peer_id: int) -> void:
	if is_host:
		peer_left.emit(peer_id)


func _on_connected_to_server() -> void:
	status_changed.emit("已连接，正在载入房主选择的地图。")


func _on_connection_failed() -> void:
	status_changed.emit("连接房主失败，请检查 IP 地址和网络。")
	_reset_session()


func _on_server_disconnected() -> void:
	_reset_session()
	status_changed.emit("与房主的连接已断开。")
	get_tree().change_scene_to_file(MENU_SCENE_PATH)


@rpc("authority", "call_remote", "reliable")
func _send_game_scene(map_path: String) -> void:
	if is_host or not AVAILABLE_MAPS.has(map_path):
		return

	selected_map_path = map_path
	get_tree().change_scene_to_file(map_path)


@rpc("any_peer", "call_remote", "reliable")
func request_player_spawn() -> void:
	if not is_host:
		return

	var peer_id := multiplayer.get_remote_sender_id()
	if multiplayer.get_peers().has(peer_id):
		peer_ready.emit(peer_id)


@rpc("any_peer", "call_remote", "reliable")
func request_fire(aim_direction: Vector2) -> void:
	if not is_host:
		return

	var peer_id := multiplayer.get_remote_sender_id()
	if multiplayer.get_peers().has(peer_id):
		fire_requested.emit(peer_id, aim_direction.normalized())


@rpc("any_peer", "call_remote", "reliable")
func request_melee(aim_direction: Vector2) -> void:
	if not is_host or aim_direction.is_zero_approx():
		return

	var peer_id := multiplayer.get_remote_sender_id()
	if multiplayer.get_peers().has(peer_id):
		melee_requested.emit(peer_id, aim_direction.normalized())


@rpc("any_peer", "call_remote", "reliable")
func request_dart_volley(aim_direction: Vector2) -> void:
	if not is_host or aim_direction.is_zero_approx():
		return

	var peer_id := multiplayer.get_remote_sender_id()
	if multiplayer.get_peers().has(peer_id):
		dart_volley_requested.emit(peer_id, aim_direction.normalized())


@rpc("any_peer", "call_remote", "reliable")
func request_down_skill() -> void:
	if not is_host:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if multiplayer.get_peers().has(peer_id):
		down_skill_requested.emit(peer_id)


@rpc("any_peer", "call_remote", "reliable")
func request_stun_landed() -> void:
	if not is_host:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if multiplayer.get_peers().has(peer_id):
		stun_landed_requested.emit(peer_id)


func _reset_session() -> void:
	multiplayer.multiplayer_peer = null
	is_host = false
	selected_map_path = ""
