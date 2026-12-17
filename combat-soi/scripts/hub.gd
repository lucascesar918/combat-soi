extends Node2D

const PLAYER_SCRIPT := preload("res://scripts/player_controller.gd")
const TOTEM_SCRIPT := preload("res://scripts/boss_totem.gd")
const ROOM_SIZE := Vector2(1280, 720)
const ENDING_SCENE_PATH := "res://scenes/ending.tscn"
const CONSOLE_POSITION := Vector2(640, 535)

var player: CharacterBody2D
var nearest_totem: Area2D
var ending_console_area: Area2D
var near_ending_console := false
var ending_available := false
var totems: Dictionary = {}
var interaction_label: Label
var progress_label: Label
var transition_started := false


func _ready() -> void:
	_configure_input_actions()
	_build_room_geometry()
	_build_hud()
	_spawn_totems()
	_spawn_ending_console()
	_spawn_player()
	_refresh_totem_states()


func _process(_delta: float) -> void:
	if transition_started or not is_inside_tree():
		return
	if is_instance_valid(nearest_totem):
		if Input.is_action_just_pressed("interact"):
			_activate_nearest_totem()
	elif near_ending_console and ending_available:
		if Input.is_action_just_pressed("interact"):
			_open_ending_screen()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, ROOM_SIZE), Color("#101820"), true)
	for tile_x in range(13):
		var x := 32 + tile_x * 96
		for tile_y in range(9):
			var y := 32 + tile_y * 72
			var tile_color := Color("#14212A") if (tile_x + tile_y) % 2 == 0 else Color("#17252E")
			draw_rect(Rect2(x, y, 95, 71), tile_color, true)
			draw_line(Vector2(x, y), Vector2(x + 95, y), Color("#243442"), 1.0)

	draw_rect(Rect2(24, 24, 1232, 672), Color("#496273"), false, 8.0)
	draw_rect(Rect2(34, 34, 1212, 652), Color("#243442"), false, 2.0)
	_draw_control_wall()
	_draw_wall_rack(Vector2(78, 398), Color("#83B692"))
	_draw_wall_rack(Vector2(1202, 398), Color("#D65B45"))
	_draw_console(Vector2(640, 535))
	_draw_cable(Vector2(285, 565), Vector2(478, 565))
	_draw_cable(Vector2(802, 565), Vector2(995, 565))


func _draw_control_wall() -> void:
	draw_rect(Rect2(40, 42, 1200, 78), Color("#182630"), true)
	draw_rect(Rect2(40, 42, 1200, 78), Color("#496273"), false, 3.0)
	for index in range(8):
		var x := 68.0 + index * 148.0
		var panel := Rect2(x, 54, 118, 52)
		draw_rect(panel, Color("#243442"), true)
		draw_rect(panel, Color("#496273"), false, 2.0)
		draw_rect(Rect2(x + 8, 61, 58, 24), Color("#101820"), true)
		var signal_color := Color("#83B692") if index % 3 != 1 else Color("#D65B45")
		draw_line(Vector2(x + 12, 78), Vector2(x + 28, 70), signal_color, 2.0)
		draw_line(Vector2(x + 28, 70), Vector2(x + 42, 80), signal_color, 2.0)
		draw_line(Vector2(x + 42, 80), Vector2(x + 60, 68), signal_color, 2.0)
		for lamp_index in range(3):
			var lamp_color := Color("#D7A84B") if lamp_index == 0 else Color("#83B692")
			draw_circle(Vector2(x + 79 + lamp_index * 12, 73), 3.0, lamp_color)
		draw_rect(Rect2(x + 75, 88, 34, 9), Color("#101820"), true)


func _draw_wall_rack(center: Vector2, light_color: Color) -> void:
	var bounds := Rect2(center - Vector2(42, 72), Vector2(84, 144))
	draw_rect(bounds, Color("#182630"), true)
	draw_rect(bounds, Color("#496273"), false, 3.0)
	for shelf in range(4):
		var y := bounds.position.y + 12 + shelf * 31
		draw_rect(Rect2(bounds.position.x + 8, y, 68, 23), Color("#243442"), true)
		draw_rect(Rect2(bounds.position.x + 8, y, 68, 23), Color("#496273"), false, 1.0)
		draw_rect(Rect2(bounds.position.x + 15, y + 6, 32, 4), light_color, true)
		draw_circle(Vector2(bounds.position.x + 65, y + 12), 3.0, Color("#D7A84B"))


func _draw_console(center: Vector2) -> void:
	var bounds := Rect2(center - Vector2(123, 43), Vector2(246, 86))
	var border_color := (
		Color("#D7A84B")
		if ending_available and near_ending_console
		else Color("#83B692")
		if ending_available
		else Color("#496273")
	)
	draw_rect(bounds, Color("#182630"), true)
	draw_rect(bounds, border_color, false, 3.0)
	draw_rect(Rect2(center.x - 101, center.y - 31, 91, 48), Color("#101820"), true)
	draw_rect(Rect2(center.x - 101, center.y - 31, 91, 48), Color("#83B692"), false, 2.0)
	for row in range(3):
		draw_line(
			Vector2(center.x - 91, center.y - 20 + row * 12),
			Vector2(center.x - 40 + (row % 2) * 12, center.y - 20 + row * 12),
			Color("#83B692"),
			2.0
		)
	for button in range(5):
		var color := Color("#D65B45") if button == 4 else Color("#D7A84B")
		draw_rect(Rect2(center.x + 16 + button * 18, center.y - 27, 11, 11), color, true)
	draw_rect(Rect2(center.x + 15, center.y - 3, 92, 22), Color("#243442"), true)
	draw_rect(Rect2(center.x + 15, center.y - 3, 92, 22), Color("#496273"), false, 1.0)


func _draw_cable(start: Vector2, finish: Vector2) -> void:
	var middle := Vector2((start.x + finish.x) * 0.5, start.y + 18)
	draw_line(start, Vector2(start.x + 28, middle.y), Color("#101820"), 7.0)
	draw_line(
		Vector2(start.x + 28, middle.y), Vector2(finish.x - 28, middle.y), Color("#101820"), 7.0
	)
	draw_line(Vector2(finish.x - 28, middle.y), finish, Color("#101820"), 7.0)
	draw_line(start, Vector2(start.x + 28, middle.y), Color("#D7A84B"), 2.0)
	draw_line(
		Vector2(start.x + 28, middle.y), Vector2(finish.x - 28, middle.y), Color("#D7A84B"), 2.0
	)
	draw_line(Vector2(finish.x - 28, middle.y), finish, Color("#D7A84B"), 2.0)


func _build_room_geometry() -> void:
	_add_solid(Vector2(640, 12), Vector2(1280, 24))
	_add_solid(Vector2(640, 708), Vector2(1280, 24))
	_add_solid(Vector2(12, 360), Vector2(24, 720))
	_add_solid(Vector2(1268, 360), Vector2(24, 720))
	_add_solid(Vector2(78, 398), Vector2(84, 144))
	_add_solid(Vector2(1202, 398), Vector2(84, 144))
	_add_solid(Vector2(640, 535), Vector2(246, 86))


func _add_solid(center: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.position = center
	body.collision_layer = 1
	body.collision_mask = 1
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = size
	shape.shape = rectangle
	body.add_child(shape)
	add_child(body)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)

	var title := _make_hud_label("FCTarc13  //  SALA DE CONTROLE", 18, Color("#D9D8CC"))
	title.position = Vector2(28, 18)
	title.size = Vector2(440, 32)
	hud.add_child(title)

	var instructions := _make_hud_label(
		"WASD / SETAS  MOVER     E / ENTER  ACESSAR TOTEM", 13, Color("#A7B6B8")
	)
	instructions.position = Vector2(28, 49)
	instructions.size = Vector2(520, 24)
	hud.add_child(instructions)

	progress_label = _make_hud_label("", 12, Color("#83B692"))
	progress_label.position = Vector2(28, 82)
	progress_label.size = Vector2(500, 24)
	hud.add_child(progress_label)

	interaction_label = _make_hud_label("", 16, Color("#D7A84B"))
	interaction_label.anchor_left = 0.25
	interaction_label.anchor_right = 0.75
	interaction_label.anchor_top = 1.0
	interaction_label.anchor_bottom = 1.0
	interaction_label.offset_top = -76
	interaction_label.offset_bottom = -32
	interaction_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(interaction_label)


func _spawn_totems() -> void:
	var progression := get_node("/root/GameProgress")
	var boss_order: Array = progression.call("get_boss_order")
	var positions := [Vector2(224, 324), Vector2(502, 324), Vector2(780, 324), Vector2(1058, 324)]
	for index in range(boss_order.size()):
		var boss_id := str(boss_order[index])
		var totem := TOTEM_SCRIPT.new() as Area2D
		totem.call("configure", boss_id, progression.call("get_boss_info", boss_id))
		totem.position = positions[index]
		totem.connect("body_entered_totem", _on_totem_body_entered)
		totem.connect("body_exited_totem", _on_totem_body_exited)
		totems[boss_id] = totem
		add_child(totem)
		_add_solid(positions[index], Vector2(92, 70))


func _spawn_ending_console() -> void:
	ending_console_area = Area2D.new()
	ending_console_area.position = CONSOLE_POSITION
	ending_console_area.collision_layer = 0
	ending_console_area.collision_mask = 1
	ending_console_area.monitoring = true
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(300, 145)
	shape.shape = rect
	ending_console_area.add_child(shape)
	ending_console_area.body_entered.connect(_on_console_body_entered)
	ending_console_area.body_exited.connect(_on_console_body_exited)
	add_child(ending_console_area)


func _spawn_player() -> void:
	player = PLAYER_SCRIPT.new() as CharacterBody2D
	player.position = Vector2(640, 626)
	player.set("move_speed", 220.0)
	var shape := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 11.0
	capsule.height = 32.0
	shape.shape = capsule
	player.add_child(shape)
	var camera := Camera2D.new()
	camera.name = "Camera2D"
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(ROOM_SIZE.x)
	camera.limit_bottom = int(ROOM_SIZE.y)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 6.0
	player.add_child(camera)
	add_child(player)


func _refresh_totem_states() -> void:
	if not is_inside_tree():
		return
	var progression := get_node("/root/GameProgress")
	var completed: Array = progression.get("completed_bosses")
	var completed_count := completed.size()
	var unlocked_achievements: Array = progression.get("unlocked_achievements")
	var perfect_count: int = unlocked_achievements.size()
	ending_available = bool(progression.call("can_trigger_ending"))
	progress_label.text = "SUBSISTEMAS RECUPERADOS  %d / %d   |   VITÓRIAS PERFEITAS  %d" % [
		completed_count,
		totems.size(),
		perfect_count
	]
	if ending_available:
		progress_label.text += "   |   TERMINAL CENTRAL LIBERADO"
	for boss_id in totems:
		var state := str(progression.call("get_boss_state", str(boss_id)))
		totems[boss_id].call("set_state", state)
		totems[boss_id].call(
			"set_achievement_unlocked",
			progression.call("has_perfect_achievement", str(boss_id))
		)
		if state == "DISPONIVEL":
			totems[boss_id].call("set_nearby", nearest_totem == totems[boss_id])
	if is_instance_valid(nearest_totem):
		var current_state := str(nearest_totem.get("state"))
		interaction_label.text = (
			"E / ENTER  -  ACESSAR %s" % str(nearest_totem.get("boss_id"))
			if current_state == "DISPONIVEL"
			else current_state
		)
	elif near_ending_console and ending_available:
		interaction_label.text = "E / ENTER  -  ACESSAR RELATÓRIO FINAL"
	else:
		interaction_label.text = ""
	queue_redraw()


func _activate_nearest_totem() -> void:
	if transition_started or not is_inside_tree() or not is_instance_valid(nearest_totem):
		return
	var boss_id := str(nearest_totem.get("boss_id"))
	var progression := get_node("/root/GameProgress")
	if not progression.call("start_boss", boss_id):
		var state := str(progression.call("get_boss_state", boss_id))
		interaction_label.text = (
			"SUBSISTEMA JÁ RECUPERADO"
			if state == "CONCLUIDO"
			else "TOTEM BLOQUEADO — RECUPERE O SUBSISTEMA ANTERIOR"
		)
		return
	transition_started = true
	var error := get_tree().change_scene_to_file("res://scenes/battle.tscn")
	if error != OK:
		transition_started = false
		progression.call("clear_active_boss")
		push_error("Falha ao iniciar o combate de %s (codigo %d)." % [boss_id, error])


func _on_totem_body_entered(totem: Area2D, body: Node2D) -> void:
	if not is_inside_tree() or body != player:
		return
	nearest_totem = totem
	_refresh_totem_states()


func _on_totem_body_exited(totem: Area2D, body: Node2D) -> void:
	if not is_inside_tree() or body != player or nearest_totem != totem:
		return
	nearest_totem = null
	totem.call("set_nearby", false)
	_refresh_totem_states()


func _on_console_body_entered(body: Node2D) -> void:
	if not is_inside_tree() or body != player:
		return
	near_ending_console = true
	_refresh_totem_states()


func _on_console_body_exited(body: Node2D) -> void:
	if not is_inside_tree() or body != player:
		return
	near_ending_console = false
	_refresh_totem_states()


func _open_ending_screen() -> void:
	if transition_started or not is_inside_tree() or not ending_available:
		return
	if not ResourceLoader.exists(ENDING_SCENE_PATH):
		push_error("A cena final não existe: %s." % ENDING_SCENE_PATH)
		return
	transition_started = true
	var error := get_tree().change_scene_to_file(ENDING_SCENE_PATH)
	if error != OK:
		transition_started = false
		push_error("Falha ao abrir a tela final (código %d)." % error)


func _configure_input_actions() -> void:
	_add_key_action("move_up", [KEY_W, KEY_UP])
	_add_key_action("move_down", [KEY_S, KEY_DOWN])
	_add_key_action("move_left", [KEY_A, KEY_LEFT])
	_add_key_action("move_right", [KEY_D, KEY_RIGHT])
	_add_key_action("interact", [KEY_E, KEY_ENTER, KEY_KP_ENTER])


func _add_key_action(action_name: String, key_codes: Array[int]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for key_code in key_codes:
		var event := InputEventKey.new()
		event.keycode = key_code
		if not InputMap.action_has_event(action_name, event):
			InputMap.action_add_event(action_name, event)


func _make_hud_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color("#101820"))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	return label
