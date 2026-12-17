extends Node

@export_range(10.0, 120.0, 1.0) var characters_per_second := 48.0

var active_label: Label
var is_typing := false
var elapsed_characters := 0.0


func type_text(label: Label, message: String) -> void:
	active_label = label
	active_label.text = message
	active_label.visible_characters = 0
	elapsed_characters = 0.0
	is_typing = not message.is_empty()
	if not is_typing:
		active_label.visible_characters = -1


func reveal_current() -> bool:
	if not is_typing or not is_instance_valid(active_label):
		return false
	active_label.visible_characters = -1
	is_typing = false
	return true


func _process(delta: float) -> void:
	if not is_typing:
		return
	if not is_instance_valid(active_label):
		is_typing = false
		return
	elapsed_characters += delta * characters_per_second
	var total_characters := active_label.get_total_character_count()
	active_label.visible_characters = mini(int(elapsed_characters), total_characters)
	if active_label.visible_characters >= total_characters:
		active_label.visible_characters = -1
		is_typing = false
