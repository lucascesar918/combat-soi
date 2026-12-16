extends Control

enum BattleState {
	WAITING_FOR_INTERVENTION,
	RESOLVING_PLAYER_ATTACK,
	SHOWING_FEEDBACK,
	ENEMY_TURN,
	SHOWING_DICE_ROLL,
	BATTLE_WON,
	BATTLE_LOST
}

const ENCOUNTERS_PATH := "res://data/questions.json"
const RESULT_DISPLAY_SECONDS := 10.0
const HUB_SCENE_PATH := "res://scenes/hub.tscn"
const ENDING_SCENE_PATH := "res://scenes/ending.tscn"
const BossHitAnimation = preload("res://scripts/boss_hit_animation.gd")

@export var player_name := "Aventureiro"
@export_range(1, 1000, 1) var player_max_hp := 100
@export_range(1, 100, 1) var boss_hp_per_question := 10
@export_range(0, 100, 1) var correct_answer_damage := 10
@export_range(0, 100, 1) var incorrect_answer_damage := 5
@export var enemy_name := "Guardião de Pedra"
@export_range(0, 100, 1) var enemy_attack_damage := 5

var player_hp: int
var enemy_hp: int
var enemy_max_hp: int
var questions_answered := 0
var correct_answers := 0
var incorrect_answers := 0
var battle_state := BattleState.WAITING_FOR_INTERVENTION
var encounters: Array = []
var encounter_cursor := 0
var current_encounter: Dictionary = {}
var return_started := false
var dice_resolution_started := false
var selected_intervention_index := -1
var selected_button_style: StyleBoxFlat
var normal_button_styles: Array[StyleBox] = []
var boss_hit_animation: BossHitAnimation
var health_tween: Tween

var enemy_hp_bar: ProgressBar
var enemy_hp_text: Label
var enemy_hp_label: Label
var player_hp_bar: ProgressBar
var player_hp_text: Label
var player_hp_label: Label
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
var return_button: Button
var achievement_notification: PanelContainer
var achievement_title_text: Label
var achievement_name_text: Label
var achievement_description_text: Label
var dice_overlay: PanelContainer
var dice_face_text: Label
var dice_result_text: Label
var interventions_grid: GridContainer
var intervention_buttons: Array[Button] = []
var feedback_skip_requested := false


func _ready() -> void:
	_configure_input_actions()
	player_hp = player_max_hp
	var progression := get_node("/root/GameProgress")
	enemy_max_hp = int(
		progression.call("get_boss_question_count", str(progression.get("active_boss")))
	) * boss_hp_per_question
	enemy_hp = enemy_max_hp
	get_window().min_size = Vector2i(960, 700)
	_build_interface()
	_set_battle_state(BattleState.RESOLVING_PLAYER_ATTACK)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	boss_hit_animation = BossHitAnimation.new()
	boss_hit_animation.configure(enemy_sprite)
	get_viewport().size_changed.connect(_update_intervention_columns)
	_update_intervention_columns()
	_update_health_bars()

	if not _load_encounters():
		_set_battle_state(BattleState.RESOLVING_PLAYER_ATTACK)
		status_text.text = "Falha ao carregar encontros. Consulte o erro no debugger."
		return

	enemy_max_hp = encounters.size() * boss_hp_per_question
	enemy_hp = enemy_max_hp
	_update_health_bars()
	_show_next_encounter()
	_set_battle_state(BattleState.WAITING_FOR_INTERVENTION)
	status_text.text = "Selecione uma intervenção."


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return

	for answer_index in range(4):
		if event.is_action_pressed("battle_answer_%d" % (answer_index + 1)):
			if battle_state == BattleState.WAITING_FOR_INTERVENTION:
				_select_intervention(answer_index)
			get_viewport().set_input_as_handled()
			return

	if not event.is_action_pressed("battle_confirm"):
		return
	match battle_state:
		BattleState.WAITING_FOR_INTERVENTION:
			if selected_intervention_index >= 0:
				_on_intervention_selected(selected_intervention_index)
		BattleState.SHOWING_FEEDBACK:
			_skip_feedback()
		BattleState.BATTLE_WON, BattleState.BATTLE_LOST:
			_return_to_hub()
	get_viewport().set_input_as_handled()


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
	enemy_hp_label = _make_label("INTEGRIDADE DO CHEFE", 11)
	enemy_hp_label.add_theme_color_override("font_color", Color("#D65B45"))
	enemy_health_row.add_child(enemy_hp_label)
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
	player_hp_label = _make_label("HP DO JOGADOR", 11)
	player_hp_label.add_theme_color_override("font_color", Color("#83B692"))
	player_details.add_child(player_hp_label)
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
		intervention_button.focus_mode = Control.FOCUS_NONE
		intervention_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		intervention_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		intervention_button.add_theme_font_size_override("font_size", 15)
		var normal_style := _make_button_style(Color("#344B59"))
		normal_button_styles.append(normal_style)
		intervention_button.add_theme_stylebox_override("normal", normal_style)
		intervention_button.add_theme_stylebox_override("hover", _make_button_style(Color("#496273")))
		intervention_button.add_theme_stylebox_override("disabled", _make_button_style(Color("#243442")))
		intervention_button.add_theme_stylebox_override(
			"focus",
			_make_button_style(Color("#83B692"))
		)
		intervention_button.pressed.connect(_on_intervention_selected.bind(intervention_index))
		intervention_buttons.append(intervention_button)
		interventions_grid.add_child(intervention_button)

	selected_button_style = _make_button_style(Color("#355E4A"))
	selected_button_style.border_color = Color("#83B692")
	selected_button_style.set_border_width_all(3)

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
	skip_feedback_button.tooltip_text = "Pressione Enter ou clique para continuar"
	skip_feedback_button.custom_minimum_size = Vector2(116, 56)
	skip_feedback_button.add_theme_font_size_override("font_size", 20)
	skip_feedback_button.add_theme_stylebox_override("normal", _make_button_style(Color("#344B59")))
	skip_feedback_button.add_theme_stylebox_override("hover", _make_button_style(Color("#496273")))
	skip_feedback_button.add_theme_stylebox_override("disabled", _make_button_style(Color("#243442")))
	skip_feedback_button.disabled = true
	skip_feedback_button.pressed.connect(_skip_feedback)
	feedback_content.add_child(skip_feedback_button)

	return_button = Button.new()
	return_button.text = "VOLTAR AO HUB"
	return_button.custom_minimum_size = Vector2(138, 56)
	return_button.visible = false
	return_button.add_theme_font_size_override("font_size", 13)
	return_button.add_theme_stylebox_override("normal", _make_button_style(Color("#344B59")))
	return_button.add_theme_stylebox_override("hover", _make_button_style(Color("#496273")))
	return_button.pressed.connect(_return_to_hub)
	feedback_content.add_child(return_button)

	dice_overlay = PanelContainer.new()
	dice_overlay.anchor_left = 0.5
	dice_overlay.anchor_top = 0.5
	dice_overlay.anchor_right = 0.5
	dice_overlay.anchor_bottom = 0.5
	dice_overlay.offset_left = -230
	dice_overlay.offset_top = -170
	dice_overlay.offset_right = 230
	dice_overlay.offset_bottom = 170
	dice_overlay.visible = false
	dice_overlay.z_index = 5
	dice_overlay.add_theme_stylebox_override("panel", _make_panel_style(Color("#182630")))
	var dice_content := VBoxContainer.new()
	dice_content.add_theme_constant_override("separation", 14)
	dice_overlay.add_child(dice_content)
	dice_content.add_child(_make_label("ÚLTIMA CHANCE // D20", 18, true))
	dice_face_text = _make_label("◇ 20 ◇", 64, true)
	dice_face_text.add_theme_color_override("font_color", Color("#D7A84B"))
	dice_content.add_child(dice_face_text)
	dice_result_text = _make_label("", 16, true)
	dice_result_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dice_content.add_child(dice_result_text)
	add_child(dice_overlay)

	achievement_notification = PanelContainer.new()
	achievement_notification.anchor_left = 0.25
	achievement_notification.anchor_right = 0.75
	achievement_notification.offset_top = 18
	achievement_notification.offset_bottom = 116
	achievement_notification.visible = false
	var achievement_style := _make_panel_style(Color("#302B1B"))
	achievement_style.border_color = Color("#D7A84B")
	achievement_style.set_border_width_all(3)
	achievement_notification.add_theme_stylebox_override("panel", achievement_style)
	var achievement_content := VBoxContainer.new()
	achievement_content.add_theme_constant_override("separation", 3)
	achievement_notification.add_child(achievement_content)
	achievement_title_text = _make_label("★ CONQUISTA DESBLOQUEADA ★", 14)
	achievement_title_text.add_theme_color_override("font_color", Color("#D7A84B"))
	achievement_title_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	achievement_content.add_child(achievement_title_text)
	achievement_name_text = _make_label("", 18)
	achievement_name_text.add_theme_color_override("font_color", Color("#D9D8CC"))
	achievement_name_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	achievement_content.add_child(achievement_name_text)
	achievement_description_text = _make_label("", 12)
	achievement_description_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	achievement_content.add_child(achievement_description_text)
	add_child(achievement_notification)


func _update_intervention_columns() -> void:
	if is_instance_valid(interventions_grid):
		interventions_grid.columns = 1 if get_viewport_rect().size.x < 760 else 2


func _load_encounters() -> bool:
	var file := FileAccess.open(ENCOUNTERS_PATH, FileAccess.READ)
	if file == null:
		push_error(
			"Falha ao abrir %s (codigo %d)." % [ENCOUNTERS_PATH, FileAccess.get_open_error()]
		)
		return false

	var json := JSON.new()
	var parse_result := json.parse(file.get_as_text())
	if parse_result != OK:
		push_error(
			"JSON invalido em %s, linha %d: %s"
			% [ENCOUNTERS_PATH, json.get_error_line(), json.get_error_message()]
		)
		return false

	var parsed: Variant = json.data
	if typeof(parsed) != TYPE_ARRAY or parsed.is_empty():
		push_error("O arquivo de encontros deve conter uma lista JSON nao vazia.")
		return false

	for item in parsed:
		if typeof(item) != TYPE_DICTIONARY:
			push_error("Cada encontro deve ser um objeto JSON.")
			return false
		var required_fields := [
			"id",
			"boss",
			"title",
			"intro",
			"boss_action",
			"situation",
			"choices",
			"correct_choice",
			"explanation",
			"concept",
			"outcome"
		]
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
			if (
				not item["outcome"].has(outcome_key)
				or typeof(item["outcome"][outcome_key]) != TYPE_STRING
			):
				push_error("O outcome deve conter texto 'correct' e 'incorrect'.")
				return false

	parsed.sort_custom(func(a, b): return int(a["id"]) < int(b["id"]))
	if parsed.is_empty():
		push_error("O arquivo de encontros nao contem perguntas.")
		return false

	var progression := get_node("/root/GameProgress")
	var seen_ids: Dictionary = {}
	for index in range(parsed.size()):
		var item: Dictionary = parsed[index]
		var encounter_id := int(item["id"])
		if encounter_id != index + 1:
			push_error("Os encontros devem ter ids sequenciais, iniciando em 1.")
			return false
		if seen_ids.has(encounter_id):
			push_error("Id de encontro duplicado: %d." % encounter_id)
			return false
		seen_ids[encounter_id] = true
		var expected_boss := str(
			progression.call("get_expected_boss_for_question", encounter_id)
		)
		if expected_boss.is_empty():
			push_error("Nao ha um boss configurado para a pergunta %d." % encounter_id)
			return false
		if item["boss"] != expected_boss:
			push_error(
				"Boss inesperado no encontro %d: esperado %s, recebido %s."
				% [encounter_id, expected_boss, item["boss"]]
			)
			return false

	var active_boss := str(progression.get("active_boss"))
	if not progression.call("get_boss_order").has(active_boss):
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

	selected_intervention_index = -1
	_update_intervention_selection()
	current_encounter = encounters[encounter_cursor]
	encounter_cursor += 1

	var next_enemy_name := str(current_encounter["boss"])
	enemy_name = next_enemy_name
	enemy_name_text.text = enemy_name
	_update_enemy_sprite(enemy_name)
	encounter_title_text.text = "%s  |  ENCONTRO %02d / %02d  |  QUESTÃO %02d" % [
		str(current_encounter["title"]),
		encounter_cursor,
		encounters.size(),
		int(current_encounter["id"]),
	]
	intro_text.text = str(current_encounter["intro"])
	boss_action_text.text = str(current_encounter["boss_action"])
	situation_text.text = str(current_encounter["situation"])
	status_text.text = (
		"ALVO CRITICAMENTE ENFRAQUECIDO. Continue as intervenções."
		if enemy_hp <= 0
		else "Aguardando intervenção."
	)
	concept_text.text = ""
	feedback_mark.text = "..."
	feedback_mark.add_theme_color_override("font_color", Color("#A7B6B8"))
	skip_feedback_button.text = "..."
	skip_feedback_button.disabled = true

	for intervention_index in range(intervention_buttons.size()):
		intervention_buttons[intervention_index].text = "[%d]  %s" % [
			intervention_index + 1,
			str(current_encounter["choices"][intervention_index])
		]
	_update_health_bars()


func _on_intervention_selected(intervention_index: int) -> void:
	if battle_state != BattleState.WAITING_FOR_INTERVENTION:
		return
	if intervention_index < 0 or intervention_index >= intervention_buttons.size():
		push_error("A intervenção selecionada está fora do intervalo validado.")
		return

	_set_battle_state(BattleState.RESOLVING_PLAYER_ATTACK)
	selected_intervention_index = -1
	_update_intervention_selection()
	questions_answered += 1
	var correct := intervention_index == int(current_encounter["correct_choice"])
	if correct:
		correct_answers += 1
	else:
		incorrect_answers += 1
	get_node("/root/GameProgress").call("record_question_answer", correct)
	var damage := correct_answer_damage if correct else incorrect_answer_damage
	enemy_hp = clampi(enemy_hp - damage, 0, enemy_max_hp)
	_update_health_bars()
	if correct:
		await boss_hit_animation.play()
	if not is_inside_tree():
		return

	var result_heading := "ACERTO" if correct else "FALHA"
	var outcome_text := (
		str(current_encounter["outcome"]["correct"])
		if correct
		else str(current_encounter["outcome"]["incorrect"])
	)
	status_text.text = "%s  |  %d de dano\n%s\n%s" % [
		result_heading,
		damage,
		outcome_text,
		str(current_encounter["explanation"])
	]
	concept_text.text = "CONCEITO DO SISTEMA // " + str(current_encounter["concept"])
	feedback_mark.text = "OK" if correct else "!!"
	feedback_mark.add_theme_color_override(
		"font_color",
		Color("#83B692") if correct else Color("#D65B45")
	)

	await _wait_for_feedback()

	if not correct:
		_set_battle_state(BattleState.ENEMY_TURN)
		status_text.text += (
			"\n\n%s contra-ataca e causa %d de dano." % [enemy_name, enemy_attack_damage]
		)
		feedback_mark.text = "!!"
		feedback_mark.add_theme_color_override("font_color", Color("#D65B45"))
		await get_tree().create_timer(0.45).timeout
		player_hp = clampi(player_hp - enemy_attack_damage, 0, player_max_hp)
		_update_health_bars()
		status_text.text += "\nDano recebido: %d. HP: %d / %d." % [
			enemy_attack_damage,
			player_hp,
			player_max_hp
		]
		if player_hp <= 0:
			_finish_battle(false)
			return

	if questions_answered >= encounters.size():
		if correct_answers == encounters.size():
			_finish_battle(true)
		else:
			var progression := get_node("/root/GameProgress")
			var minimum_correct := int(
				progression.call("minimum_correct_for_dice", encounters.size())
			)
			if correct_answers >= minimum_correct:
				await _run_final_dice_roll()
			else:
				_finish_battle(false)
		return

	if enemy_hp <= 0:
		status_text.text += "\n\nALVO CRITICAMENTE ENFRAQUECIDO. Continue as intervenções."
	_show_next_encounter()
	_set_battle_state(BattleState.WAITING_FOR_INTERVENTION)


func _run_final_dice_roll() -> void:
	if dice_resolution_started or _is_battle_over():
		return
	dice_resolution_started = true
	_set_battle_state(BattleState.SHOWING_DICE_ROLL)
	var progression := get_node("/root/GameProgress")
	var required_roll := int(
		progression.call("required_dice_roll", incorrect_answers, encounters.size())
	)
	var dice_result := int(progression.call("roll_d20"))
	dice_overlay.visible = true
	dice_result_text.text = (
		"%s está enfraquecido, mas ainda resiste.\n"
		+ "A rolagem decide se você consegue concluir a restauração."
	) % enemy_name
	for step in range(12):
		dice_face_text.text = "◇ %02d ◇" % (((dice_result + step * 7 - 1) % 20) + 1)
		var spin := create_tween()
		spin.tween_property(
			dice_face_text,
			"rotation",
			dice_face_text.rotation + PI * 0.5,
			0.07
		)
		await spin.finished
	if not is_inside_tree():
		return
	dice_face_text.rotation = 0.0
	dice_face_text.text = "◇ %02d ◇" % dice_result
	var succeeded := dice_result >= required_roll
	dice_result_text.text = (
		"Resultado: %d  |  Necessário: %d\n%s"
		% [
			dice_result,
			required_roll,
			"Você supera a resistência do chefe!"
			if succeeded
			else "O chefe resistiu. A rolagem não foi suficiente."
		]
	)
	dice_result_text.add_theme_color_override(
		"font_color",
		Color("#83B692") if succeeded else Color("#D65B45")
	)
	await get_tree().create_timer(1.35).timeout
	if not is_inside_tree():
		return
	dice_overlay.visible = false
	_finish_battle(succeeded, dice_result, required_roll)


func _finish_battle(victory: bool, dice_result := 0, required_roll := 0) -> void:
	if _is_battle_over():
		return

	var progression := get_node("/root/GameProgress")
	var perfect := victory and correct_answers == encounters.size()
	if victory:
		_set_battle_state(BattleState.BATTLE_WON)
		if not progression.call("record_battle_result", true, perfect):
			push_error("Não foi possível registrar a conclusão do chefe atual.")
		var boss_info: Dictionary = progression.call("get_boss_info", enemy_name)
		status_text.text = (
			"VITÓRIA! %s perdeu o controle do subsistema após a intervenção final.\n"
			+ "SUBSISTEMA RESTAURADO: %s\n"
			+ "DESEMPENHO: %d/%d corretas, %d incorretas."
		) % [
			enemy_name,
			str(boss_info.get("subsystem", "SUBSISTEMA")),
			correct_answers,
			encounters.size(),
			incorrect_answers
		]
		feedback_mark.text = "OK"
		feedback_mark.add_theme_color_override("font_color", Color("#83B692"))
		if perfect:
			var achievement: Dictionary = progression.call("get_achievement_info", enemy_name)
			achievement_name_text.text = str(achievement.get("name", ""))
			achievement_description_text.text = str(achievement.get("description", ""))
			achievement_notification.visible = true
		if dice_result > 0:
			status_text.text += "\nROLAGEM FINAL: %d (necessário: %d)." % [
				dice_result,
				required_roll
			]
	else:
		_set_battle_state(BattleState.BATTLE_LOST)
		if not progression.call("record_battle_result", false, false):
			push_error("Não foi possível registrar a derrota do chefe atual.")
		status_text.text = (
			"DERROTA. %s manteve o controle do subsistema.\n"
			+ "DESEMPENHO: %d/%d corretas, %d incorretas."
		) % [enemy_name, correct_answers, encounters.size(), incorrect_answers]
		if dice_result > 0:
			status_text.text += "\nROLAGEM FINAL: %d (necessário: %d)." % [
				dice_result,
				required_roll
			]
		elif questions_answered >= encounters.size():
			var minimum_correct := int(
				progression.call("minimum_correct_for_dice", encounters.size())
			)
			status_text.text += (
				"\nMínimo para a rolagem final: %d acertos. Tente novamente no totem."
				% minimum_correct
			)
		feedback_mark.text = "!!"
		feedback_mark.add_theme_color_override("font_color", Color("#D65B45"))

	concept_text.text = ""
	return_button.visible = true
	return_button.text = (
		"INICIAR RESTAURAÇÃO"
		if victory and progression.call("can_trigger_ending")
		else "VOLTAR AO HUB"
	)


func _is_battle_over() -> bool:
	return battle_state == BattleState.BATTLE_WON or battle_state == BattleState.BATTLE_LOST


func _wait_for_feedback() -> void:
	_set_battle_state(BattleState.SHOWING_FEEDBACK)
	feedback_skip_requested = false
	skip_feedback_button.disabled = false
	skip_feedback_button.text = "CONTINUAR"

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
	if battle_state != BattleState.SHOWING_FEEDBACK:
		return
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


func _select_intervention(intervention_index: int) -> void:
	if battle_state != BattleState.WAITING_FOR_INTERVENTION:
		return
	if intervention_index < 0 or intervention_index >= intervention_buttons.size():
		return
	selected_intervention_index = intervention_index
	_update_intervention_selection()


func _update_intervention_selection() -> void:
	for index in range(intervention_buttons.size()):
		intervention_buttons[index].modulate = (
			Color("#C0E8CC") if index == selected_intervention_index else Color.WHITE
		)
		intervention_buttons[index].add_theme_stylebox_override(
			"normal",
			selected_button_style if index == selected_intervention_index else normal_button_styles[index]
		)


func _configure_input_actions() -> void:
	for answer_index in range(4):
		var key_code := KEY_1 + answer_index
		var keypad_key_code := KEY_KP_1 + answer_index
		_add_key_action("battle_answer_%d" % (answer_index + 1), [key_code, keypad_key_code])
	_add_key_action("battle_confirm", [KEY_ENTER, KEY_KP_ENTER])


func _add_key_action(action_name: String, key_codes: Array[int]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for key_code in key_codes:
		var event := InputEventKey.new()
		event.keycode = key_code
		event.physical_keycode = key_code
		if not InputMap.action_has_event(action_name, event):
			InputMap.action_add_event(action_name, event)


func _return_to_hub() -> void:
	if return_started:
		return
	if not _is_battle_over():
		return
	var progression := get_node("/root/GameProgress")
	if not str(progression.get("active_boss")).is_empty():
		progression.call("clear_active_boss")
	var destination := (
		ENDING_SCENE_PATH
		if battle_state == BattleState.BATTLE_WON and progression.call("can_trigger_ending")
		else HUB_SCENE_PATH
	)
	if not ResourceLoader.exists(destination):
		push_error("A cena de destino não existe: %s." % destination)
		return
	var error := get_tree().change_scene_to_file(destination)
	if error != OK:
		push_error("Falha ao carregar %s (código %d)." % [destination, error])
		return
	return_started = true


func _set_battle_state(next_state: BattleState) -> void:
	battle_state = next_state
	var can_intervene := battle_state == BattleState.WAITING_FOR_INTERVENTION
	for intervention_button in intervention_buttons:
		intervention_button.disabled = not can_intervene
	skip_feedback_button.disabled = battle_state != BattleState.SHOWING_FEEDBACK
	return_button.disabled = not _is_battle_over()


func _update_health_bars() -> void:
	if is_instance_valid(enemy_hp_bar) and is_instance_valid(player_hp_bar):
		enemy_hp_bar.max_value = enemy_max_hp
		player_hp_bar.max_value = player_max_hp
		if health_tween != null and health_tween.is_running():
			health_tween.kill()
		health_tween = create_tween().set_parallel()
		health_tween.tween_property(enemy_hp_bar, "value", enemy_hp, 0.35)
		health_tween.tween_property(player_hp_bar, "value", player_hp, 0.35)
		enemy_hp_label.text = (
			"CRITICAMENTE ENFRAQUECIDO / ATIVO"
			if enemy_hp <= 0
			else "INTEGRIDADE DO CHEFE"
		)
		enemy_hp_label.add_theme_color_override(
			"font_color",
			Color("#D7A84B") if enemy_hp <= 0 else Color("#D65B45")
		)
		enemy_hp_text.text = "%d / %d" % [enemy_hp, enemy_max_hp]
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
