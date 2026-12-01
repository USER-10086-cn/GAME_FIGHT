extends Control

const GAME_SCENE_PATH := "res://Scenes/Game.tscn"

@onready var map_selector: OptionButton = $CenterContainer/Panel/MarginContainer/MenuItems/MapSelector
@onready var address_input: LineEdit = $CenterContainer/Panel/MarginContainer/MenuItems/AddressInput
@onready var host_button: Button = $CenterContainer/Panel/MarginContainer/MenuItems/HostButton
@onready var join_button: Button = $CenterContainer/Panel/MarginContainer/MenuItems/JoinButton
@onready var status_label: Label = $CenterContainer/Panel/MarginContainer/MenuItems/StatusLabel


func _ready() -> void:
	map_selector.clear()
	map_selector.add_item("请选择地图")
	map_selector.add_item("Game")
	map_selector.set_item_metadata(1, GAME_SCENE_PATH)
	map_selector.select(0)
	NetworkManager.status_changed.connect(_on_network_status_changed)


func _on_host_button_pressed() -> void:
	if map_selector.selected <= 0:
		status_label.text = "请先选择地图，再创建房间。"
		return

	var map_path: String = map_selector.get_item_metadata(map_selector.selected)
	host_button.disabled = true
	join_button.disabled = true
	NetworkManager.start_host(map_path)


func _on_join_button_pressed() -> void:
	var address := address_input.text.strip_edges()
	if address.is_empty():
		status_label.text = "请输入房主的局域网 IP 地址。"
		return

	host_button.disabled = true
	join_button.disabled = true
	NetworkManager.start_client(address)


func _on_network_status_changed(message: String) -> void:
	status_label.text = message
	if message.contains("失败") or message.contains("不可用"):
		host_button.disabled = false
		join_button.disabled = false
