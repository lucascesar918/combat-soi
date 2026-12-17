extends Control

const HUB_SCENE_PATH := "res://scenes/hub.tscn"
const NULL_SPRITE_PATH := "res://assets/sprites/bosses/null.png"

const SUBSYSTEM_STEPS := [
	{
		"boss": "ARCHIVIST",
		"label": "SISTEMA DE ARQUIVOS",
		"log": "> [01/04] DIRETÓRIOS E INODES: INTEGRIDADE VERIFICADA.",
		"purge": 75.0
	},
	{
		"boss": "OVERSEER",
		"label": "CONTROLE DE PROCESSOS",
		"log": "> [02/04] ESCALONADOR: FILAS E TROCA DE CONTEXTO NORMALIZADAS.",
		"purge": 50.0
	},
	{
		"boss": "THE FRAGMENTER",
		"label": "MEMÓRIA PRINCIPAL",
		"log": "> [03/04] PAGINAÇÃO E SEGMENTAÇÃO: FRAGMENTAÇÃO ELIMINADA.",
		"purge": 25.0
	},
	{
		"boss": "IRONCLAD",
		"label": "HARDWARE & BOOT",
		"log": "> [04/04] HARDWARE E INICIALIZAÇÃO: FIRMWARE E INTERRUPÇÕES ESTÁVEIS.",
		"purge": 0.0
	}
]

var terminal_font: SystemFont
var header_status_badge: Label
var sequence_view: VBoxContainer
var null_visual: Control
var null_material: ShaderMaterial
var null_status_label: Label
var null_integrity_bar: ProgressBar
var subsystem_cards: Array[Dictionary] = []
var terminal_log: Label
var skip_button: Button

var ending_content: VBoxContainer
var rank_badge_panel: PanelContainer
var rank_letter_label: Label
var rank_title_label: Label
var boss_cards_container: VBoxContainer
var telemetry_value_labels: Dictionary = {}
var narrative_text: Label
var recognition_text: Label
var continue_button: Button
var replay_button: Button
var reset_button: Button

var ending_ready := false
var sequence_running := false
var sequence_skip_requested := false
var sequence_run_id := 0
var reset_armed := false
var transition_started := false


func _ready() -> void:
	var progression := get_node("/root/GameProgress")
	if not progression.call("can_trigger_ending"):
		push_error("A sequência final não pode começar antes de todos os chefes obrigatórios.")
		call_deferred("_return_to_hub")
		return

	terminal_font = SystemFont.new()
	terminal_font.font_names = PackedStringArray(["monospace"])
	_build_interface()
	_run_recovery_sequence()


func _build_interface() -> void:
	var background := ColorRect.new()
	background.color = Color("#101820")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_bottom", 26)
	add_child(margin)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(center)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(900, 590)
	frame.add_theme_stylebox_override("panel", _make_panel_style(Color("#182630"), Color("#496273"), 2, 20))
	center.add_child(frame)

	var root_column := VBoxContainer.new()
	root_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_column.add_theme_constant_override("separation", 14)
	frame.add_child(root_column)

	root_column.add_child(_build_header_bar())
	_build_sequence_view(root_column)
	_build_dossier_view(root_column)

	var scanlines := ColorRect.new()
	scanlines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scanlines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scanlines.z_index = 1
	var scanline_shader := Shader.new()
	scanline_shader.code = """
shader_type canvas_item;

void fragment() {
	float line = step(0.92, fract(UV.y * 180.0));
	COLOR = vec4(0.68, 0.82, 0.70, line * 0.035);
}
"""
	var scanline_material := ShaderMaterial.new()
	scanline_material.shader = scanline_shader
	scanlines.material = scanline_material
	add_child(scanlines)

	var transition := ColorRect.new()
	transition.color = Color("#101820")
	transition.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	transition.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transition.z_index = 2
	add_child(transition)
	var fade := create_tween()
	fade.tween_property(transition, "modulate:a", 0.0, 0.45)
	fade.tween_callback(transition.queue_free)


func _build_header_bar() -> HBoxContainer:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	var eyebrow := _make_label("FCTarc13  //  TERMINAL DE RECUPERAÇÃO DO KERNEL", 14)
	eyebrow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eyebrow.add_theme_color_override("font_color", Color("#83B692"))
	header.add_child(eyebrow)

	header_status_badge = _make_label("PURGA EM ANDAMENTO", 12)
	header_status_badge.add_theme_color_override("font_color", Color("#D7A84B"))
	header.add_child(header_status_badge)
	return header


func _build_sequence_view(parent: VBoxContainer) -> void:
	sequence_view = VBoxContainer.new()
	sequence_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sequence_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sequence_view.add_theme_constant_override("separation", 14)
	parent.add_child(sequence_view)

	var top_panel := HBoxContainer.new()
	top_panel.add_theme_constant_override("separation", 14)
	sequence_view.add_child(top_panel)

	var null_box := PanelContainer.new()
	null_box.custom_minimum_size = Vector2(270, 0)
	null_box.add_theme_stylebox_override("panel", _make_panel_style(Color("#101820"), Color("#9876A8"), 2, 12))
	top_panel.add_child(null_box)

	var null_row := HBoxContainer.new()
	null_row.add_theme_constant_override("separation", 12)
	null_box.add_child(null_row)

	null_material = _make_null_glitch_material()
	if ResourceLoader.exists(NULL_SPRITE_PATH):
		var sprite := TextureRect.new()
		sprite.custom_minimum_size = Vector2(68, 68)
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.texture = load(NULL_SPRITE_PATH) as Texture2D
		null_visual = sprite
	else:
		var badge := PanelContainer.new()
		badge.custom_minimum_size = Vector2(68, 68)
		badge.add_theme_stylebox_override(
			"panel", _make_panel_style(Color("#18232C"), Color("#9876A8"), 2, 4)
		)
		var badge_label := _make_label("NULL", 17, true)
		badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		badge_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
		badge_label.add_theme_color_override("font_color", Color("#D65B45"))
		badge.add_child(badge_label)
		null_visual = badge
	null_visual.material = null_material
	null_row.add_child(null_visual)

	var null_details := VBoxContainer.new()
	null_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	null_details.add_theme_constant_override("separation", 6)
	null_row.add_child(null_details)

	var null_title := _make_label("ENTIDADE: NULL", 13)
	null_title.add_theme_color_override("font_color", Color("#9876A8"))
	null_details.add_child(null_title)

	null_status_label = _make_label("INTERFERÊNCIA: 100%", 12)
	null_status_label.add_theme_color_override("font_color", Color("#D65B45"))
	null_details.add_child(null_status_label)

	null_integrity_bar = ProgressBar.new()
	null_integrity_bar.custom_minimum_size = Vector2(0, 14)
	null_integrity_bar.max_value = 100.0
	null_integrity_bar.value = 100.0
	null_integrity_bar.show_percentage = false
	null_integrity_bar.add_theme_stylebox_override("background", _make_flat_box(Color("#243442")))
	null_integrity_bar.add_theme_stylebox_override("fill", _make_flat_box(Color("#9876A8")))
	null_details.add_child(null_integrity_bar)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	top_panel.add_child(grid)

	for step in SUBSYSTEM_STEPS:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card_style := _make_panel_style(Color("#1C2A31"), Color("#D65B45"), 1, 10)
		card.add_theme_stylebox_override("panel", card_style)
		var card_row := HBoxContainer.new()
		card_row.add_theme_constant_override("separation", 8)
		card.add_child(card_row)
		var name_label := _make_label(str(step["label"]), 12)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var state_label := _make_label("CORROMPIDO", 11)
		state_label.add_theme_color_override("font_color", Color("#D65B45"))
		card_row.add_child(name_label)
		card_row.add_child(state_label)
		grid.add_child(card)
		subsystem_cards.append({"panel": card, "style": card_style, "state": state_label})

	var log_panel := PanelContainer.new()
	log_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#101820"), Color("#243442"), 2, 14))
	sequence_view.add_child(log_panel)

	terminal_log = _make_label("", 14)
	terminal_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	terminal_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	terminal_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	terminal_log.add_theme_color_override("font_color", Color("#83B692"))
	log_panel.add_child(terminal_log)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	sequence_view.add_child(footer)

	skip_button = Button.new()
	skip_button.text = "Pular Sequência  [Enter]"
	skip_button.custom_minimum_size = Vector2(230, 42)
	_style_button(skip_button)
	skip_button.pressed.connect(_skip_sequence)
	footer.add_child(skip_button)


func _build_dossier_view(parent: VBoxContainer) -> void:
	ending_content = VBoxContainer.new()
	ending_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ending_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ending_content.add_theme_constant_override("separation", 14)
	ending_content.visible = false
	parent.add_child(ending_content)

	var hero_row := HBoxContainer.new()
	hero_row.add_theme_constant_override("separation", 14)
	ending_content.add_child(hero_row)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 4)
	hero_row.add_child(title_box)

	var ending_title := _make_label("SISTEMA RESTAURADO", 28)
	ending_title.add_theme_color_override("font_color", Color("#83B692"))
	title_box.add_child(ending_title)

	var subtitle := _make_label("Todos os subsistemas da FCTarc13 operam sem interferência de NULL.", 13)
	subtitle.add_theme_color_override("font_color", Color("#A7B6B8"))
	title_box.add_child(subtitle)

	rank_badge_panel = PanelContainer.new()
	rank_badge_panel.custom_minimum_size = Vector2(290, 0)
	rank_badge_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#1C2A31"), Color("#D7A84B"), 2, 10))
	hero_row.add_child(rank_badge_panel)

	var rank_row := HBoxContainer.new()
	rank_row.add_theme_constant_override("separation", 12)
	rank_badge_panel.add_child(rank_row)

	rank_letter_label = _make_label("S+", 28, true)
	rank_letter_label.custom_minimum_size = Vector2(54, 0)
	rank_letter_label.add_theme_color_override("font_color", Color("#D7A84B"))
	rank_row.add_child(rank_letter_label)

	var rank_text_col := VBoxContainer.new()
	rank_text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rank_text_col.add_theme_constant_override("separation", 2)
	rank_row.add_child(rank_text_col)
	var rank_caption := _make_label("CLASSIFICAÇÃO DE OPERAÇÃO", 10)
	rank_caption.add_theme_color_override("font_color", Color("#A7B6B8"))
	rank_text_col.add_child(rank_caption)
	rank_title_label = _make_label("", 12)
	rank_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rank_text_col.add_child(rank_title_label)

	var body_columns := HBoxContainer.new()
	body_columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_columns.add_theme_constant_override("separation", 14)
	ending_content.add_child(body_columns)

	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.15
	left_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#1C2A31"), Color("#496273"), 1, 12))
	body_columns.add_child(left_panel)

	var left_col := VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 8)
	left_panel.add_child(left_col)
	var bosses_heading := _make_label("SUBSISTEMAS E CONQUISTAS", 12)
	bosses_heading.add_theme_color_override("font_color", Color("#83B692"))
	left_col.add_child(bosses_heading)

	boss_cards_container = VBoxContainer.new()
	boss_cards_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	boss_cards_container.add_theme_constant_override("separation", 8)
	left_col.add_child(boss_cards_container)

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 1.0
	right_col.add_theme_constant_override("separation", 12)
	body_columns.add_child(right_col)

	var stats_panel := PanelContainer.new()
	stats_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#1C2A31"), Color("#496273"), 1, 12))
	right_col.add_child(stats_panel)

	var stats_col := VBoxContainer.new()
	stats_col.add_theme_constant_override("separation", 6)
	stats_panel.add_child(stats_col)
	var stats_heading := _make_label("TELEMETRIA DA MISSÃO", 12)
	stats_heading.add_theme_color_override("font_color", Color("#83B692"))
	stats_col.add_child(stats_heading)

	for metric in [
		{"key": "bosses", "label": "CHEFES DERROTADOS"},
		{"key": "accuracy", "label": "PRECISÃO GERAL"},
		{"key": "questions", "label": "ACERTOS / QUESTÕES"},
		{"key": "perfect", "label": "VITÓRIAS PERFEITAS"},
		{"key": "achievements", "label": "CONQUISTAS PERFEITAS"}
	]:
		var row := HBoxContainer.new()
		var key_label := _make_label(str(metric["label"]), 12)
		key_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key_label.add_theme_color_override("font_color", Color("#A7B6B8"))
		var value_label := _make_label("-", 13)
		value_label.add_theme_color_override("font_color", Color("#D9D8CC"))
		row.add_child(key_label)
		row.add_child(value_label)
		stats_col.add_child(row)
		telemetry_value_labels[str(metric["key"])] = value_label

	var epilogue_panel := PanelContainer.new()
	epilogue_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	epilogue_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#101820"), Color("#496273"), 1, 12))
	right_col.add_child(epilogue_panel)

	var epilogue_col := VBoxContainer.new()
	epilogue_col.add_theme_constant_override("separation", 8)
	epilogue_panel.add_child(epilogue_col)

	narrative_text = _make_label("", 13)
	narrative_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	epilogue_col.add_child(narrative_text)

	recognition_text = _make_label("", 12)
	recognition_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	recognition_text.add_theme_color_override("font_color", Color("#D7A84B"))
	epilogue_col.add_child(recognition_text)

	var button_row := HBoxContainer.new()
	button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	button_row.add_theme_constant_override("separation", 12)
	ending_content.add_child(button_row)

	continue_button = Button.new()
	continue_button.text = "Voltar ao Hub"
	continue_button.custom_minimum_size = Vector2(210, 46)
	_style_button(continue_button)
	continue_button.pressed.connect(_return_to_hub)
	button_row.add_child(continue_button)

	replay_button = Button.new()
	replay_button.text = "Rever Sequência"
	replay_button.custom_minimum_size = Vector2(210, 46)
	_style_button(replay_button)
	replay_button.pressed.connect(_replay_sequence)
	button_row.add_child(replay_button)

	reset_button = Button.new()
	reset_button.text = "Nova Operação"
	reset_button.custom_minimum_size = Vector2(210, 46)
	_style_button(reset_button)
	reset_button.pressed.connect(_on_reset_pressed)
	button_row.add_child(reset_button)


func _reset_sequence_visuals() -> void:
	ending_ready = false
	reset_armed = false
	reset_button.text = "Nova Operação"
	ending_content.visible = false
	sequence_view.visible = true
	terminal_log.text = ""
	header_status_badge.text = "PURGA EM ANDAMENTO"
	header_status_badge.add_theme_color_override("font_color", Color("#D7A84B"))
	null_visual.modulate = Color.WHITE
	null_visual.scale = Vector2.ONE
	null_material.set_shader_parameter("glitch_strength", 0.03)
	null_material.set_shader_parameter("fade_out", 0.0)
	null_status_label.text = "INTERFERÊNCIA: 100%"
	null_status_label.add_theme_color_override("font_color", Color("#D65B45"))
	null_integrity_bar.value = 100.0
	for card in subsystem_cards:
		var style := card["style"] as StyleBoxFlat
		style.border_color = Color("#D65B45")
		var state_label := card["state"] as Label
		state_label.text = "CORROMPIDO"
		state_label.add_theme_color_override("font_color", Color("#D65B45"))


func _run_recovery_sequence() -> void:
	sequence_run_id += 1
	var run_id := sequence_run_id
	sequence_running = true
	sequence_skip_requested = false
	_reset_sequence_visuals()

	var intro_lines := [
		"> INICIANDO DIAGNÓSTICO INTEGRADO DA FCTarc13...",
		"> ISOLANDO ASSINATURA RESIDUAL DE NULL..."
	]
	for line in intro_lines:
		if sequence_skip_requested or run_id != sequence_run_id:
			break
		terminal_log.text += line + "\n"
		await get_tree().create_timer(0.45).timeout
		if not is_inside_tree() or run_id != sequence_run_id:
			return

	for index in range(SUBSYSTEM_STEPS.size()):
		if sequence_skip_requested or run_id != sequence_run_id:
			break
		var step: Dictionary = SUBSYSTEM_STEPS[index]
		terminal_log.text += str(step["log"]) + "\n"
		_mark_subsystem_restored(index)
		var target_purge := float(step["purge"])
		null_status_label.text = "INTERFERÊNCIA: %d%%" % int(target_purge)
		var bar_tween := create_tween()
		bar_tween.tween_property(null_integrity_bar, "value", target_purge, 0.35)
		await get_tree().create_timer(0.55).timeout
		if not is_inside_tree() or run_id != sequence_run_id:
			return

	if not sequence_skip_requested and run_id == sequence_run_id:
		terminal_log.text += "> INTERFERÊNCIA DE NULL PURGADA. TODOS OS SISTEMAS FUNCIONANDO.\n"
		null_status_label.text = "CONTAINMENT: PURGADO"
		null_status_label.add_theme_color_override("font_color", Color("#83B692"))
		var purge_tween := create_tween().set_parallel()
		purge_tween.tween_property(null_material, "shader_parameter/fade_out", 1.0, 0.45)
		purge_tween.tween_property(null_visual, "modulate:a", 0.25, 0.45)
		await purge_tween.finished
		if not is_inside_tree() or run_id != sequence_run_id:
			return
		await get_tree().create_timer(0.35).timeout
		if not is_inside_tree() or run_id != sequence_run_id:
			return

	if run_id != sequence_run_id:
		return
	sequence_running = false
	_finish_ending()


func _mark_subsystem_restored(index: int) -> void:
	if index < 0 or index >= subsystem_cards.size():
		return
	var card: Dictionary = subsystem_cards[index]
	var style := card["style"] as StyleBoxFlat
	style.border_color = Color("#83B692")
	var state_label := card["state"] as Label
	state_label.text = "RESTAURADO"
	state_label.add_theme_color_override("font_color", Color("#83B692"))


func _skip_sequence() -> void:
	if not sequence_running:
		return
	sequence_skip_requested = true
	sequence_running = false
	sequence_run_id += 1
	_finish_ending()


func _replay_sequence() -> void:
	if transition_started or sequence_running:
		return
	_run_recovery_sequence()


func _finish_ending() -> void:
	var progression := get_node("/root/GameProgress")
	var statistics: Dictionary = progression.call("get_ending_statistics")
	var accuracy := float(statistics.get("accuracy", 0.0))
	var all_perfect := bool(statistics.get("all_perfect_achievements", false))

	sequence_view.visible = false
	ending_content.visible = true
	header_status_badge.text = "SISTEMA OPERACIONAL"
	header_status_badge.add_theme_color_override("font_color", Color("#83B692"))

	_apply_rank_badge(accuracy, all_perfect)
	_populate_boss_cards(progression)

	var answered := int(statistics.get("questions_answered", 0))
	var correct := int(statistics.get("correct_answers", 0))
	var bosses_defeated := int(statistics.get("bosses_defeated", 0))
	var bosses_required := int(statistics.get("bosses_required", 0))
	var perfect_victories := int(statistics.get("perfect_victories", 0))
	var achievements_unlocked := int(statistics.get("achievements_unlocked", 0))
	var achievements_total := int(statistics.get("achievements_total", bosses_required))

	(telemetry_value_labels["bosses"] as Label).text = "%d / %d" % [bosses_defeated, bosses_required]
	(telemetry_value_labels["accuracy"] as Label).text = "%.1f%%" % accuracy
	(telemetry_value_labels["questions"] as Label).text = "%d / %d" % [correct, answered]
	(telemetry_value_labels["perfect"] as Label).text = "%d / %d" % [perfect_victories, bosses_required]
	(telemetry_value_labels["achievements"] as Label).text = "%d / %d" % [achievements_unlocked, achievements_total]

	narrative_text.text = (
		"Da inicialização do hardware aos índices de arquivos, cada camada da FCTarc13 foi "
		+ "estabilizada. Os painéis de controle respondem normalmente e a interferência de NULL "
		+ "foi isolada fora do núcleo."
	)
	if all_perfect:
		recognition_text.text = (
			"DISTINÇÃO MÁXIMA // Todas as conquistas perfeitas foram desbloqueadas. "
			+ "Nenhum erro comprometeu a recuperação."
		)
		recognition_text.add_theme_color_override("font_color", Color("#D7A84B"))
	elif accuracy >= 90.0:
		recognition_text.text = (
			"DESEMPENHO EXCEPCIONAL // Sua precisão manteve a instalação íntegra sob pressão."
		)
		recognition_text.add_theme_color_override("font_color", Color("#83B692"))
	elif accuracy >= 60.0:
		recognition_text.text = (
			"RECUPERAÇÃO CONCLUÍDA // Seu domínio operacional devolveu a estabilidade ao sistema."
		)
		recognition_text.add_theme_color_override("font_color", Color("#83B692"))
	else:
		recognition_text.text = (
			"SISTEMA ESTÁVEL // Persistência e correções contínuas garantiram o retorno dos serviços."
		)
		recognition_text.add_theme_color_override("font_color", Color("#A7B6B8"))

	ending_content.modulate.a = 0.0
	var reveal := create_tween()
	reveal.tween_property(ending_content, "modulate:a", 1.0, 0.3)

	ending_ready = true
	continue_button.grab_focus()


func _apply_rank_badge(accuracy: float, all_perfect: bool) -> void:
	var rank_info := _compute_rank(accuracy, all_perfect)
	var rank_color := Color(str(rank_info["color"]))
	rank_letter_label.text = str(rank_info["letter"])
	rank_letter_label.add_theme_color_override("font_color", rank_color)
	rank_title_label.text = str(rank_info["title"])
	rank_title_label.add_theme_color_override("font_color", rank_color)
	rank_badge_panel.add_theme_stylebox_override(
		"panel", _make_panel_style(Color("#1C2A31"), rank_color, 2, 10)
	)


func _compute_rank(accuracy: float, all_perfect: bool) -> Dictionary:
	if all_perfect:
		return {
			"letter": "S+",
			"title": "ARQUITETO DE KERNEL // PERFEIÇÃO",
			"color": "#D7A84B"
		}
	if accuracy >= 90.0:
		return {
			"letter": "S",
			"title": "ENGENHEIRO DE SISTEMAS",
			"color": "#83B692"
		}
	if accuracy >= 75.0:
		return {
			"letter": "A",
			"title": "OPERADOR SÊNIOR",
			"color": "#83B692"
		}
	if accuracy >= 60.0:
		return {
			"letter": "B",
			"title": "OPERADOR DE CAMPO",
			"color": "#D7A84B"
		}
	return {
		"letter": "C",
		"title": "RECUPERAÇÃO CONCLUÍDA",
		"color": "#A7B6B8"
	}


func _populate_boss_cards(progression: Node) -> void:
	for child in boss_cards_container.get_children():
		child.queue_free()

	var boss_order: Array = progression.call("get_boss_order")
	for boss_id_var in boss_order:
		var boss_id := str(boss_id_var)
		var info: Dictionary = progression.call("get_boss_info", boss_id)
		var achievement: Dictionary = progression.call("get_achievement_info", boss_id)
		var is_perfect := bool(progression.call("has_perfect_achievement", boss_id))

		var card := PanelContainer.new()
		var border_color := Color("#D7A84B") if is_perfect else Color("#496273")
		card.add_theme_stylebox_override(
			"panel", _make_panel_style(Color("#182630"), border_color, 1, 8)
		)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var sprite_rect := TextureRect.new()
		sprite_rect.custom_minimum_size = Vector2(38, 38)
		sprite_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sprite_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var sprite_path := str(info.get("sprite", ""))
		if not sprite_path.is_empty():
			sprite_rect.texture = load(sprite_path) as Texture2D
		row.add_child(sprite_rect)

		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		details.add_theme_constant_override("separation", 2)
		row.add_child(details)

		var boss_name := _make_label(
			"%s — %s" % [boss_id, str(info.get("subsystem", ""))], 12
		)
		boss_name.add_theme_color_override("font_color", Color("#D9D8CC"))
		details.add_child(boss_name)

		var status_text := (
			"★ %s" % str(achievement.get("name", "CONQUISTA PERFEITA"))
			if is_perfect
			else "○ SUBSISTEMA RESTAURADO"
		)
		var status_label := _make_label(status_text, 11)
		status_label.add_theme_color_override(
			"font_color", Color("#D7A84B") if is_perfect else Color("#83B692")
		)
		details.add_child(status_label)

		boss_cards_container.add_child(card)


func _on_reset_pressed() -> void:
	if transition_started:
		return
	if not reset_armed:
		reset_armed = true
		reset_button.text = "Confirmar Reinício?"
		return
	get_node("/root/GameProgress").call("reset_progress")
	_return_to_hub()


func _unhandled_input(event: InputEvent) -> void:
	if not is_inside_tree() or transition_started:
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE:
		var viewport := get_viewport()
		if sequence_running:
			if viewport != null:
				viewport.set_input_as_handled()
			_skip_sequence()
			return
		if ending_ready:
			if viewport != null:
				viewport.set_input_as_handled()
			if is_instance_valid(replay_button) and replay_button.has_focus():
				_replay_sequence()
			elif is_instance_valid(reset_button) and reset_button.has_focus():
				_on_reset_pressed()
			else:
				_return_to_hub()


func _return_to_hub() -> void:
	if transition_started or not is_inside_tree():
		return
	transition_started = true
	if not ResourceLoader.exists(HUB_SCENE_PATH):
		push_error("A cena do hub não existe: %s." % HUB_SCENE_PATH)
		transition_started = false
		return
	var error := get_tree().change_scene_to_file(HUB_SCENE_PATH)
	if error != OK:
		push_error("Falha ao carregar o hub (código %d)." % error)
		transition_started = false


func _make_null_glitch_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform float glitch_strength = 0.03;
uniform float fade_out = 0.0;

void fragment() {
	float band = step(0.9, fract(UV.y * 24.0 + TIME * 2.5));
	float shift = sin(TIME * 29.0 + UV.y * 65.0) * glitch_strength * band;
	vec2 sample_uv = clamp(UV + vec2(shift, 0.0), vec2(0.0), vec2(1.0));
	vec4 source = texture(TEXTURE, sample_uv);
	vec3 purged = mix(source.rgb, vec3(0.51, 0.71, 0.57), fade_out);
	COLOR = vec4(purged, source.a * (1.0 - fade_out * 0.6)) * COLOR;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


func _make_label(text: String, font_size: int, centered := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", terminal_font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("#D9D8CC"))
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _style_button(button: Button) -> void:
	button.add_theme_font_override("font", terminal_font)
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_stylebox_override("normal", _make_panel_style(Color("#344B59"), Color("#496273"), 2, 10))
	button.add_theme_stylebox_override("hover", _make_panel_style(Color("#496273"), Color("#83B692"), 2, 10))
	button.add_theme_stylebox_override("focus", _make_panel_style(Color("#496273"), Color("#D7A84B"), 2, 10))


func _make_flat_box(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(2)
	return style


func _make_panel_style(
	bg_color: Color, border_color := Color("#496273"), border_width := 2, padding := 18
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(3)
	style.set_content_margin_all(padding)
	return style
