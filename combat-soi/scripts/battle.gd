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
var encounter_title_text: Label
var intro_text: Label
var boss_action_text: Label
var situation_text: Label
var status_text: Label
var concept_text: Label
var skip_feedback_button: Button
var encounter_scroll: ScrollContainer
var interventions_grid: GridContainer
var intervention_buttons: Array[Button] = []
var feedback_skip_requested := false


func _ready() -> void:
	player_hp = player_max_hp
	enemy_hp = enemy_max_hp
	get_window().min_size = Vector2i(960, 600)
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
	margins.add_theme_constant_override("margin_left", 20)
	margins.add_theme_constant_override("margin_top", 16)
	margins.add_theme_constant_override("margin_right", 20)
	margins.add_theme_constant_override("margin_bottom", 16)
	add_child(margins)

	var layout := VBoxContainer.new()
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 10)
	margins.add_child(layout)

	var boss_panel := PanelContainer.new()
	boss_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#243442")))
	layout.add_child(boss_panel)
	var boss_content := VBoxContainer.new()
	boss_content.add_theme_constant_override("separation", 5)
	boss_panel.add_child(boss_content)

	enemy_name_text = _make_label(enemy_name, 22, true)
	enemy_name_text.add_theme_color_override("font_color", Color("#D7A84B"))
	boss_content.add_child(enemy_name_text)

	encounter_title_text = _make_label("", 14, true)
	encounter_title_text.add_theme_color_override("font_color", Color("#A7B6B8"))
	boss_content.add_child(encounter_title_text)

	enemy_hp_text = _make_label("INTEGRIDADE HOSTIL", 14, true)
	boss_content.add_child(enemy_hp_text)
	enemy_hp_bar = _make_progress_bar(Color("#D65B45"))
	boss_content.add_child(enemy_hp_bar)

	var encounter_panel := PanelContainer.new()
	encounter_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	encounter_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	encounter_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#243442")))
	layout.add_child(encounter_panel)

	encounter_scroll = ScrollContainer.new()
	encounter_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	encounter_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	encounter_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	encounter_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	encounter_panel.add_child(encounter_scroll)

	var encounter_content := VBoxContainer.new()
	encounter_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	encounter_content.add_theme_constant_override("separation", 8)
	encounter_scroll.add_child(encounter_content)

	var intro_heading := _make_label("RELATORIO DE CAMPO", 14, true)
	intro_heading.add_theme_color_override("font_color", Color("#83B692"))
	encounter_content.add_child(intro_heading)
	intro_text = _make_label("", 16)
	intro_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	encounter_content.add_child(intro_text)

	boss_action_text = _make_label("", 16)
	boss_action_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	boss_action_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_action_text.add_theme_color_override("font_color", Color("#D65B45"))
	encounter_content.add_child(boss_action_text)

	var situation_heading := _make_label("SITUACAO OPERACIONAL", 16, true)
	situation_heading.add_theme_color_override("font_color", Color("#D9D8CC"))
	encounter_content.add_child(situation_heading)
	situation_text = _make_label("", 20, true)
	situation_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	situation_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	encounter_content.add_child(situation_text)

	var intervention_heading := _make_label("INTERVENCOES DISPONIVEIS", 15, true)
	intervention_heading.add_theme_color_override("font_color", Color("#83B692"))
	encounter_content.add_child(intervention_heading)

	interventions_grid = GridContainer.new()
	interventions_grid.add_theme_constant_override("h_separation", 10)
	interventions_grid.add_theme_constant_override("v_separation", 8)
	interventions_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	encounter_content.add_child(interventions_grid)

	for intervention_index in range(4):
		var intervention_button := Button.new()
		intervention_button.custom_minimum_size = Vector2(0, 58)
		intervention_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		intervention_button.size_flags_vertical = Control.SIZE_EXPAND_FILL
		intervention_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		intervention_button.add_theme_font_size_override("font_size", 15)
		intervention_button.add_theme_stylebox_override("normal", _make_button_style(Color("#344B59")))
		intervention_button.add_theme_stylebox_override("hover", _make_button_style(Color("#496273")))
		intervention_button.add_theme_stylebox_override("disabled", _make_button_style(Color("#243442")))
		intervention_button.pressed.connect(_on_intervention_selected.bind(intervention_index))
		intervention_buttons.append(intervention_button)
		interventions_grid.add_child(intervention_button)

	status_text = _make_label("", 16, true)
	status_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	encounter_content.add_child(status_text)

	concept_text = _make_label("", 13)
	concept_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	concept_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	concept_text.add_theme_color_override("font_color", Color("#A7B6B8"))
	encounter_content.add_child(concept_text)

	skip_feedback_button = Button.new()
	skip_feedback_button.text = "PULAR ESPERA"
	skip_feedback_button.custom_minimum_size = Vector2(180, 40)
	skip_feedback_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	skip_feedback_button.add_theme_stylebox_override("normal", _make_button_style(Color("#344B59")))
	skip_feedback_button.add_theme_stylebox_override("hover", _make_button_style(Color("#496273")))
	skip_feedback_button.visible = false
	skip_feedback_button.pressed.connect(_skip_feedback)
	encounter_content.add_child(skip_feedback_button)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	layout.add_child(footer)

	var player_label := _make_label(player_name, 18)
	footer.add_child(player_label)

	player_hp_text = _make_label("", 16)
	player_hp_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	player_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	footer.add_child(player_hp_text)

	player_hp_bar = _make_progress_bar(Color("#83B692"))
	player_hp_bar.custom_minimum_size = Vector2(160, 18)
	footer.add_child(player_hp_bar)


func _update_intervention_columns() -> void:
	if is_instance_valid(interventions_grid):
		interventions_grid.columns = 1 if get_viewport_rect().size.x < 900 else 2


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

	encounters = parsed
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
	encounter_title_text.text = "%s  |  ENCONTRO %02d / %02d" % [
		str(current_encounter["title"]),
		int(current_encounter["id"]),
		encounters.size()
	]
	intro_text.text = str(current_encounter["intro"])
	boss_action_text.text = "TRANSMISSAO // " + str(current_encounter["boss_action"])
	situation_text.text = str(current_encounter["situation"])
	status_text.text = ""
	concept_text.text = ""
	encounter_scroll.scroll_vertical = 0

	for intervention_index in range(intervention_buttons.size()):
		intervention_buttons[intervention_index].text = str(current_encounter["choices"][intervention_index])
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

	var result_heading := "INTERVENCAO BEM-SUCEDIDA" if correct else "INTERVENCAO FALHOU"
	var outcome_text := str(current_encounter["outcome"]["correct"]) if correct else str(current_encounter["outcome"]["incorrect"])
	status_text.text = "%s - causou %d de dano.\n%s\n%s" % [
		result_heading,
		damage,
		outcome_text,
		str(current_encounter["explanation"])
	]
	concept_text.text = "CONCEITO DO SISTEMA // " + str(current_encounter["concept"])

	await _wait_for_feedback()
	if enemy_hp <= 0:
		if encounter_cursor >= encounters.size():
			_set_battle_state(BattleState.BATTLE_WON)
			status_text.text += "\n\nVitoria! %s foi derrotado." % enemy_name
			return
		status_text.text += "\n\n%s foi neutralizado neste encontro." % enemy_name
		_show_next_encounter()
		_set_battle_state(BattleState.WAITING_FOR_INTERVENTION)
		return

	_set_battle_state(BattleState.ENEMY_TURN)
	status_text.text += "\n\n%s contra-ataca e causa %d de dano." % [enemy_name, enemy_attack_damage]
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
		await _wait_for_feedback()
		return
	if encounter_cursor >= encounters.size():
		_set_battle_state(BattleState.BATTLE_WON)
		status_text.text += "\n\nVitoria! Os 25 encontros foram concluidos."
		await _wait_for_feedback()
		return

	await _wait_for_feedback()
	_show_next_encounter()
	_set_battle_state(BattleState.WAITING_FOR_INTERVENTION)


func _wait_for_feedback() -> void:
	feedback_skip_requested = false
	skip_feedback_button.visible = true
	skip_feedback_button.disabled = false

	await get_tree().process_frame
	var vertical_scrollbar := encounter_scroll.get_v_scroll_bar()
	if vertical_scrollbar.visible:
		encounter_scroll.scroll_vertical = int(vertical_scrollbar.max_value)

	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = RESULT_DISPLAY_SECONDS
	add_child(timer)
	timer.start()
	while timer.time_left > 0.0 and not feedback_skip_requested:
		await get_tree().process_frame
	timer.queue_free()

	skip_feedback_button.visible = false


func _skip_feedback() -> void:
	feedback_skip_requested = true
	skip_feedback_button.disabled = true


func _set_battle_state(next_state: BattleState) -> void:
	battle_state = next_state
	var can_intervene := battle_state == BattleState.WAITING_FOR_INTERVENTION
	for intervention_button in intervention_buttons:
		intervention_button.disabled = not can_intervene


func _update_health_bars() -> void:
	if is_instance_valid(enemy_hp_bar):
		enemy_hp_bar.max_value = enemy_max_hp
		enemy_hp_bar.value = enemy_hp
		enemy_hp_text.text = "INTEGRIDADE DO SUBSISTEMA: %d / %d" % [enemy_hp, enemy_max_hp]
	if is_instance_valid(player_hp_bar):
		player_hp_bar.max_value = player_max_hp
		player_hp_bar.value = player_hp
		player_hp_text.text = "HP: %d / %d" % [player_hp, player_max_hp]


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
