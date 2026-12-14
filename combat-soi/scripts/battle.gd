extends Control

enum BattleState {
	WAITING_FOR_INTERVENTION,
	RESOLVING_PLAYER_ATTACK,
	ENEMY_TURN,
	BATTLE_WON,
	BATTLE_LOST
}

const ENCOUNTERS_PATH := "res://data/questions.json"
const KNOWN_BOSSES := ["IRONCLAD", "OVERSEER", "THE FRAGMENTER", "ARCHIVIST"]
const RESULT_DISPLAY_SECONDS := 10.0

@export var player_name := "Aventureiro"
@export var player_max_hp := 100
@export var player_base_damage := 10
@export var enemy_name := "Guardiao de Pedra"
@export var enemy_max_hp := 40
@export var enemy_attack_damage := 5

var player_hp: int
var enemy_hp: int
var battle_state := BattleState.WAITING_FOR_INTERVENTION
var encounters: Array = []
var encounter_cursor := 0
var current_encounter: Dictionary = {}

var enemy_hp_bar: ProgressBar
var enemy_hp_text: Label
var player_hp_bar: ProgressBar
var player_hp_text: Label
var enemy_name_text: Label
var enemy_sprite: TextureRect
var encounter_title_text: Label
var intro_text: Label
var boss_action_text: Label
var situation_text: Label
var status_text: Label
var concept_text: Label
var feedback_mark: Label
var skip_feedback_button: Button
var interventions_grid: GridContainer
var intervention_buttons: Array[Button] = []
var feedback_skip_requested := false


func _ready() -> void:
	player_hp = player_max_hp
	enemy_hp = enemy_max_hp
	get_window().min_size = Vector2i(960, 700)
	_build_interface()
	get_viewport().size_changed.connect(_update_intervention_columns)
	_update_intervention_columns()
	_update_health_bars()

	if not _load_encounters():
		_set_battle_state(BattleState.RESOLVING_PLAYER_ATTACK)
		status_text.text = "Falha ao carregar encontros. Consulte o erro no debugger."
		return

	_show_next_encounter()
	_set_battle_state(BattleState.WAITING_FOR_INTERVENTION)
	status_text.text = "Selecione uma intervenção."


func _build_interface() -> void:
	var background := ColorRect.new()
	background.color = Color("#101820")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var margins := MarginContainer.new()
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margins.add_theme_constant_override("margin_left", 18)
	margins.add_theme_constant_override("margin_top", 14)
	margins.add_theme_constant_override("margin_right", 18)
	margins.add_theme_constant_override("margin_bottom", 14)
	add_child(margins)

	var layout := VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 12)
	margins.add_child(layout)

	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 12)
	layout.add_child(status_row)

	var boss_panel := PanelContainer.new()
	boss_panel.custom_minimum_size = Vector2(0, 122)
	boss_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#243442")))
	status_row.add_child(boss_panel)
	var boss_content := HBoxContainer.new()
	boss_content.add_theme_constant_override("separation", 14)
	boss_panel.add_child(boss_content)

	boss_content.add_child(_make_icon_badge("!", Color("#D7A84B"), 64))
	enemy_sprite = TextureRect.new()
	enemy_sprite.custom_minimum_size = Vector2(104, 104)
	enemy_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	enemy_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	enemy_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_content.add_child(enemy_sprite)
	var boss_details := VBoxContainer.new()
	boss_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_details.add_theme_constant_override("separation", 4)
	boss_content.add_child(boss_details)

	enemy_name_text = _make_label(enemy_name, 24)
	enemy_name_text.add_theme_color_override("font_color", Color("#D7A84B"))
	boss_details.add_child(enemy_name_text)

	encounter_title_text = _make_label("", 13)
	encounter_title_text.add_theme_color_override("font_color", Color("#A7B6B8"))
	boss_details.add_child(encounter_title_text)

	var enemy_health_row := HBoxContainer.new()
	enemy_health_row.add_theme_constant_override("separation", 10)
	boss_details.add_child(enemy_health_row)
	enemy_hp_bar = _make_progress_bar(Color("#D65B45"))
	enemy_hp_bar.custom_minimum_size.y = 20
	enemy_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enemy_health_row.add_child(enemy_hp_bar)
	enemy_hp_text = _make_label("", 13)
	enemy_hp_text.custom_minimum_size.x = 78
	enemy_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	enemy_health_row.add_child(enemy_hp_text)

	var player_panel := PanelContainer.new()
	player_panel.custom_minimum_size = Vector2(285, 0)
	player_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#243442")))
	status_row.add_child(player_panel)
	var player_content := HBoxContainer.new()
	player_content.add_theme_constant_override("separation", 10)
	player_panel.add_child(player_content)
	player_content.add_child(_make_icon_badge("OP", Color("#83B692"), 56))
	var player_details := VBoxContainer.new()
	player_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player_details.add_theme_constant_override("separation", 5)
	player_content.add_child(player_details)

	var player_label := _make_label(player_name, 17)
	player_details.add_child(player_label)
	var player_health_row := HBoxContainer.new()
	player_health_row.add_theme_constant_override("separation", 8)
	player_details.add_child(player_health_row)
	player_hp_bar = _make_progress_bar(Color("#83B692"))
	player_hp_bar.custom_minimum_size.y = 18
	player_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player_health_row.add_child(player_hp_bar)
	player_hp_text = _make_label("", 13)
	player_hp_text.custom_minimum_size.x = 68
	player_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	player_health_row.add_child(player_hp_text)

	var battle_row := HBoxContainer.new()
	battle_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	battle_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	battle_row.add_theme_constant_override("separation", 12)
	layout.add_child(battle_row)

	var situation_panel := PanelContainer.new()
	situation_panel.custom_minimum_size.x = 300
	situation_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	situation_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	situation_panel.size_flags_stretch_ratio = 1.0
	situation_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#243442")))
	battle_row.add_child(situation_panel)
	var situation_content := VBoxContainer.new()
	situation_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	situation_content.add_theme_constant_override("separation", 10)
	situation_panel.add_child(situation_content)

	situation_content.add_child(_make_section_heading("i", "REGISTRO", Color("#83B692")))
	intro_text = _make_label("", 15)
	intro_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	situation_content.add_child(intro_text)

	var threat_panel := PanelContainer.new()
	threat_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#18232C")))
	situation_content.add_child(threat_panel)
	var threat_content := HBoxContainer.new()
	threat_content.add_theme_constant_override("separation", 8)
	threat_panel.add_child(threat_content)
	threat_content.add_child(_make_icon_badge("!", Color("#D65B45"), 38))
	var threat_details := VBoxContainer.new()
	threat_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	threat_details.add_theme_constant_override("separation", 3)
	threat_content.add_child(threat_details)
	var threat_heading := _make_label("SINAL HOSTIL", 11)
	threat_heading.add_theme_color_override("font_color", Color("#D65B45"))
	threat_details.add_child(threat_heading)
	boss_action_text = _make_label("", 14)
	boss_action_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	boss_action_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_action_text.add_theme_color_override("font_color", Color("#D9D8CC"))
	threat_details.add_child(boss_action_text)

	var target_panel := PanelContainer.new()
	target_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	target_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#1C2A31")))
	situation_content.add_child(target_panel)
	var target_content := VBoxContainer.new()
	target_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	target_content.add_theme_constant_override("separation", 6)
	target_panel.add_child(target_content)
	target_content.add_child(_make_section_heading(">", "OBJETIVO", Color("#D7A84B")))
	situation_text = _make_label("", 19, true)
	situation_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	situation_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	situation_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	target_content.add_child(situation_text)

	var encounter_panel := PanelContainer.new()
	encounter_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	encounter_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	encounter_panel.size_flags_stretch_ratio = 1.3
	encounter_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#243442")))
	battle_row.add_child(encounter_panel)

	var encounter_content := VBoxContainer.new()
	encounter_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	encounter_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	encounter_content.add_theme_constant_override("separation", 10)
	encounter_panel.add_child(encounter_content)

	encounter_content.add_child(_make_section_heading(">>", "INTERVENÇÕES", Color("#83B692")))

	interventions_grid = GridContainer.new()
	interventions_grid.add_theme_constant_override("h_separation", 10)
	interventions_grid.add_theme_constant_override("v_separation", 10)
	interventions_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	encounter_content.add_child(interventions_grid)

	for intervention_index in range(4):
		var intervention_button := Button.new()
		intervention_button.custom_minimum_size = Vector2(0, 76)
		intervention_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		intervention_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		intervention_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		intervention_button.add_theme_font_size_override("font_size", 15)
		intervention_button.add_theme_stylebox_override("normal", _make_button_style(Color("#344B59")))
		intervention_button.add_theme_stylebox_override("hover", _make_button_style(Color("#496273")))
		intervention_button.add_theme_stylebox_override("disabled", _make_button_style(Color("#243442")))
		intervention_button.pressed.connect(_on_intervention_selected.bind(intervention_index))
		intervention_buttons.append(intervention_button)
		interventions_grid.add_child(intervention_button)

	var feedback_panel := PanelContainer.new()
	feedback_panel.custom_minimum_size.y = 112
	feedback_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feedback_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#18232C")))
	layout.add_child(feedback_panel)
	var feedback_content := HBoxContainer.new()
	feedback_content.add_theme_constant_override("separation", 12)
	feedback_panel.add_child(feedback_content)
	feedback_mark = _make_label("...", 22, true)
	feedback_mark.custom_minimum_size = Vector2(56, 56)
	feedback_mark.add_theme_color_override("font_color", Color("#A7B6B8"))
	feedback_content.add_child(feedback_mark)

	var feedback_details := VBoxContainer.new()
	feedback_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feedback_details.add_theme_constant_override("separation", 4)
	feedback_content.add_child(feedback_details)
	status_text = _make_label("Escolha uma intervenção.", 15)
	status_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feedback_details.add_child(status_text)

	concept_text = _make_label("", 13)
	concept_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	concept_text.add_theme_color_override("font_color", Color("#A7B6B8"))
	feedback_details.add_child(concept_text)

	skip_feedback_button = Button.new()
	skip_feedback_button.text = "..."
	skip_feedback_button.tooltip_text = "Pular espera do resultado"
	skip_feedback_button.custom_minimum_size = Vector2(56, 56)
	skip_feedback_button.add_theme_font_size_override("font_size", 20)
	skip_feedback_button.add_theme_stylebox_override("normal", _make_button_style(Color("#344B59")))
	skip_feedback_button.add_theme_stylebox_override("hover", _make_button_style(Color("#496273")))
	skip_feedback_button.add_theme_stylebox_override("disabled", _make_button_style(Color("#243442")))
	skip_feedback_button.disabled = true
	skip_feedback_button.pressed.connect(_skip_feedback)
	feedback_content.add_child(skip_feedback_button)


func _update_intervention_columns() -> void:
	if is_instance_valid(interventions_grid):
		interventions_grid.columns = 1 if get_viewport_rect().size.x < 760 else 2


func _load_encounters() -> bool:
	var file := FileAccess.open(ENCOUNTERS_PATH, FileAccess.READ)
	if file == null:
		push_error("Falha ao abrir %s (codigo %d)." % [ENCOUNTERS_PATH, FileAccess.get_open_error()])
		return false

	var json := JSON.new()
	var parse_result := json.parse(file.get_as_text())
	if parse_result != OK:
		push_error("JSON invalido em %s, linha %d: %s" % [ENCOUNTERS_PATH, json.get_error_line(), json.get_error_message()])
		return false

	var parsed: Variant = json.data
	if typeof(parsed) != TYPE_ARRAY or parsed.is_empty():
		push_error("O arquivo de encontros deve conter uma lista JSON nao vazia.")
		return false

	for item in parsed:
		if typeof(item) != TYPE_DICTIONARY:
			push_error("Cada encontro deve ser um objeto JSON.")
			return false
		var required_fields := ["id", "boss", "title", "intro", "boss_action", "situation", "choices", "correct_choice", "explanation", "concept", "outcome"]
		for required_field in required_fields:
			if not item.has(required_field):
				push_error("Encontro sem campo obrigatorio '%s'." % required_field)
				return false
		if not _is_integer_number(item["id"]):
			push_error("O id do encontro deve ser um inteiro.")
			return false
		if typeof(item["boss"]) != TYPE_STRING or typeof(item["title"]) != TYPE_STRING:
			push_error("boss e title devem ser textos.")
			return false
		if not KNOWN_BOSSES.has(item["boss"]):
			push_error("Identificador de boss inesperado: %s." % item["boss"])
			return false
		for text_field in ["intro", "boss_action", "situation", "explanation", "concept"]:
			if typeof(item[text_field]) != TYPE_STRING:
				push_error("O campo '%s' deve ser texto." % text_field)
				return false
		if typeof(item["choices"]) != TYPE_ARRAY or item["choices"].size() != 4:
			push_error("Cada encontro deve ter exatamente quatro choices.")
			return false
		for choice in item["choices"]:
			if typeof(choice) != TYPE_STRING:
				push_error("Todas as choices devem ser texto.")
				return false
		if not _is_integer_number(item["correct_choice"]):
			push_error("correct_choice deve ser um numero inteiro de 0 a 3.")
			return false
		var correct_choice := int(item["correct_choice"])
		if correct_choice < 0 or correct_choice > 3:
			push_error("correct_choice deve estar entre 0 e 3.")
			return false
		if typeof(item["outcome"]) != TYPE_DICTIONARY:
			push_error("O campo outcome deve ser um objeto JSON.")
			return false
		for outcome_key in ["correct", "incorrect"]:
			if not item["outcome"].has(outcome_key) or typeof(item["outcome"][outcome_key]) != TYPE_STRING:
				push_error("O outcome deve conter texto 'correct' e 'incorrect'.")
				return false

	parsed.sort_custom(func(a, b): return int(a["id"]) < int(b["id"]))
	if parsed.size() != 25:
		push_error("O arquivo deve conter exatamente 25 encontros; encontrados %d." % parsed.size())
		return false

	var seen_ids: Dictionary = {}
	for index in range(parsed.size()):
		var item: Dictionary = parsed[index]
		var encounter_id := int(item["id"])
		if encounter_id != index + 1:
			push_error("Os encontros devem ter ids sequenciais de 1 a 25.")
			return false
		if seen_ids.has(encounter_id):
			push_error("Id de encontro duplicado: %d." % encounter_id)
			return false
		seen_ids[encounter_id] = true
		var expected_boss := ""
		if encounter_id <= 11:
			expected_boss = "IRONCLAD"
		elif encounter_id <= 16:
			expected_boss = "OVERSEER"
		elif encounter_id <= 22:
			expected_boss = "THE FRAGMENTER"
		else:
			expected_boss = "ARCHIVIST"
		if item["boss"] != expected_boss:
			push_error("Boss inesperado no encontro %d: esperado %s, recebido %s." % [encounter_id, expected_boss, item["boss"]])
			return false

	var active_boss := str(get_node("/root/GameProgress").get("active_boss"))
	if not KNOWN_BOSSES.has(active_boss):
		push_error("Nenhum boss valido foi selecionado para este combate.")
		return false
	encounters = parsed.filter(func(item: Dictionary) -> bool: return str(item["boss"]) == active_boss)
	if encounters.is_empty():
		push_error("Nenhum encontro foi encontrado para o boss %s." % active_boss)
		return false
	return true


func _is_integer_number(value: Variant) -> bool:
	var value_type := typeof(value)
	if value_type == TYPE_INT:
		return true
	if value_type != TYPE_FLOAT:
		return false
	return floor(float(value)) == float(value)


func _show_next_encounter() -> void:
	if encounter_cursor >= encounters.size():
		return

	current_encounter = encounters[encounter_cursor]
	encounter_cursor += 1

	var next_enemy_name := str(current_encounter["boss"])
	if next_enemy_name != enemy_name or enemy_hp <= 0:
		enemy_name = next_enemy_name
		enemy_hp = enemy_max_hp
	enemy_name_text.text = enemy_name
	_update_enemy_sprite(enemy_name)
	encounter_title_text.text = "%s  |  ENCONTRO %02d / %02d  |  QUESTAO %02d" % [
		str(current_encounter["title"]),
		encounter_cursor,
		encounters.size(),
		int(current_encounter["id"]),
	]
	intro_text.text = str(current_encounter["intro"])
	boss_action_text.text = str(current_encounter["boss_action"])
	situation_text.text = str(current_encounter["situation"])
	status_text.text = "Aguardando intervenção."
	concept_text.text = ""
	feedback_mark.text = "..."
	feedback_mark.add_theme_color_override("font_color", Color("#A7B6B8"))
	skip_feedback_button.text = "..."
	skip_feedback_button.disabled = true

	for intervention_index in range(intervention_buttons.size()):
		intervention_buttons[intervention_index].text = "[%02d]  %s" % [
			intervention_index + 1,
			str(current_encounter["choices"][intervention_index])
		]
	_update_health_bars()


func _on_intervention_selected(intervention_index: int) -> void:
	if battle_state != BattleState.WAITING_FOR_INTERVENTION:
		return
	if intervention_index < 0 or intervention_index >= intervention_buttons.size():
		push_error("Selected intervention index is outside the validated choice range.")
		return

	_set_battle_state(BattleState.RESOLVING_PLAYER_ATTACK)
	var correct := intervention_index == int(current_encounter["correct_choice"])
	var damage := player_base_damage * 2 if correct else int(player_base_damage * 0.5)
	enemy_hp = maxi(0, enemy_hp - damage)
	_update_health_bars()

	var result_heading := "ACERTO" if correct else "FALHA"
	var outcome_text := str(current_encounter["outcome"]["correct"]) if correct else str(current_encounter["outcome"]["incorrect"])
	status_text.text = "%s  |  %d de dano\n%s\n%s" % [
		result_heading,
		damage,
		outcome_text,
		str(current_encounter["explanation"])
	]
	concept_text.text = "CONCEITO DO SISTEMA // " + str(current_encounter["concept"])
	feedback_mark.text = "OK" if correct else "!!"
	feedback_mark.add_theme_color_override("font_color", Color("#83B692") if correct else Color("#D65B45"))

	await _wait_for_feedback()
	if enemy_hp <= 0:
		if encounter_cursor >= encounters.size():
			_set_battle_state(BattleState.BATTLE_WON)
			status_text.text += "\n\nVitoria! %s foi derrotado." % enemy_name
			feedback_mark.text = "OK"
			await _return_to_hub(true)
			return
		status_text.text += "\n\n%s foi neutralizado neste encontro." % enemy_name
		_show_next_encounter()
		_set_battle_state(BattleState.WAITING_FOR_INTERVENTION)
		return

	_set_battle_state(BattleState.ENEMY_TURN)
	status_text.text += "\n\n%s contra-ataca e causa %d de dano." % [enemy_name, enemy_attack_damage]
	feedback_mark.text = "!!"
	feedback_mark.add_theme_color_override("font_color", Color("#D65B45"))
	await get_tree().create_timer(0.45).timeout
	player_hp = maxi(0, player_hp - enemy_attack_damage)
	_update_health_bars()
	status_text.text += "\nDano recebido: %d. HP: %d / %d." % [
		enemy_attack_damage,
		player_hp,
		player_max_hp
	]
	if player_hp <= 0:
		_set_battle_state(BattleState.BATTLE_LOST)
		status_text.text += "\nDerrota. %s venceu a batalha." % enemy_name
		feedback_mark.text = "!!"
		await _wait_for_feedback()
		await _return_to_hub(false)
		return
	if encounter_cursor >= encounters.size():
		_set_battle_state(BattleState.BATTLE_WON)
		status_text.text += "\n\nVitoria! Os encontros deste subsistema foram concluidos."
		feedback_mark.text = "OK"
		await _wait_for_feedback()
		await _return_to_hub(true)
		return

	await _wait_for_feedback()
	_show_next_encounter()
	_set_battle_state(BattleState.WAITING_FOR_INTERVENTION)


func _wait_for_feedback() -> void:
	feedback_skip_requested = false
	skip_feedback_button.disabled = false
	skip_feedback_button.text = ">>"

	await get_tree().process_frame

	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = RESULT_DISPLAY_SECONDS
	add_child(timer)
	timer.start()
	while timer.time_left > 0.0 and not feedback_skip_requested:
		await get_tree().process_frame
	timer.queue_free()
	skip_feedback_button.disabled = true
	skip_feedback_button.text = "..."


func _skip_feedback() -> void:
	feedback_skip_requested = true
	skip_feedback_button.disabled = true


func _update_enemy_sprite(boss_name: String) -> void:
	var boss_info: Dictionary = get_node("/root/GameProgress").call("get_boss_info", boss_name)
	var sprite_path := str(boss_info.get("sprite", ""))
	if sprite_path.is_empty():
		push_error("Sprite nao configurado para o boss %s." % boss_name)
		return
	var texture := load(sprite_path) as Texture2D
	if texture == null:
		push_error("Falha ao carregar o sprite do boss em %s." % sprite_path)
		return
	enemy_sprite.texture = texture


func _return_to_hub(victory: bool) -> void:
	var progression := get_node("/root/GameProgress")
	if victory:
		if not progression.call("complete_active_boss"):
			push_error("Nao foi possivel registrar a conclusao do boss atual.")
	else:
		progression.call("clear_active_boss")
		status_text.text += "\nRetornando ao hub. O boss continua disponivel para uma nova tentativa."
	await get_tree().create_timer(1.0).timeout
	var error := get_tree().change_scene_to_file("res://scenes/hub.tscn")
	if error != OK:
		push_error("Falha ao retornar ao hub (codigo %d)." % error)


func _set_battle_state(next_state: BattleState) -> void:
	battle_state = next_state
	var can_intervene := battle_state == BattleState.WAITING_FOR_INTERVENTION
	for intervention_button in intervention_buttons:
		intervention_button.disabled = not can_intervene


func _update_health_bars() -> void:
	if is_instance_valid(enemy_hp_bar):
		enemy_hp_bar.max_value = enemy_max_hp
		enemy_hp_bar.value = enemy_hp
		enemy_hp_text.text = "%d / %d" % [enemy_hp, enemy_max_hp]
	if is_instance_valid(player_hp_bar):
		player_hp_bar.max_value = player_max_hp
		player_hp_bar.value = player_hp
		player_hp_text.text = "%d / %d" % [player_hp, player_max_hp]


func _make_section_heading(icon: String, text: String, tint: Color) -> HBoxContainer:
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 8)
	heading.add_child(_make_icon_badge(icon, tint, 32))
	var title := _make_label(text, 14)
	title.add_theme_color_override("font_color", tint)
	heading.add_child(title)
	return heading


func _make_icon_badge(icon: String, tint: Color, size: int) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(size, size)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := _make_panel_style(Color("#101820"))
	style.border_color = tint
	style.set_border_width_all(2)
	style.set_content_margin_all(0)
	badge.add_theme_stylebox_override("panel", style)

	var center := CenterContainer.new()
	badge.add_child(center)
	var mark := _make_label(icon, 19, true)
	mark.add_theme_color_override("font_color", tint)
	center.add_child(mark)
	return badge


func _make_label(text: String, font_size: int, centered := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("#D9D8CC"))
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _make_progress_bar(fill_color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 18)
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", _make_panel_style(Color("#496273")))
	bar.add_theme_stylebox_override("fill", _make_panel_style(fill_color))
	return bar


func _make_panel_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(3)
	style.set_content_margin_all(12)
	return style


func _make_button_style(color: Color) -> StyleBoxFlat:
	var style := _make_panel_style(color)
	style.set_content_margin_all(8)
	return style
