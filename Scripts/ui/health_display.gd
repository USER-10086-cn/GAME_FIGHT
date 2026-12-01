extends HBoxContainer

const HEART_TEXTURE: Texture2D = preload("res://AssetBundle/UI/heart.svg")

@export var heart_size := Vector2(24.0, 24.0)
@export var full_heart_color := Color(1.0, 0.22, 0.32, 1.0)
@export var empty_heart_color := Color(0.28, 0.3, 0.34, 1.0)

var _hearts: Array[TextureRect] = []
var _health_text: Label
var _displayed_max_health := -1


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	_update_display(6, 6)


func set_health(current_health: int, max_health: int) -> void:
	_update_display(current_health, max_health)


func _update_display(current_health: int, max_health: int) -> void:
	max_health = maxi(max_health, 1)
	current_health = clampi(current_health, 0, max_health)
	if max_health != _displayed_max_health:
		_rebuild_hearts(max_health)

	for index in _hearts.size():
		_hearts[index].modulate = full_heart_color if index < current_health else empty_heart_color
	_health_text.text = "%d / %d" % [current_health, max_health]


func _rebuild_hearts(max_health: int) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_hearts.clear()
	for _index in max_health:
		var heart := TextureRect.new()
		heart.texture = HEART_TEXTURE
		heart.custom_minimum_size = heart_size
		heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		add_child(heart)
		_hearts.append(heart)

	_health_text = Label.new()
	_health_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_health_text)
	_displayed_max_health = max_health
