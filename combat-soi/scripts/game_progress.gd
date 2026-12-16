extends Node

const SAVE_PATH := "user://progress.json"
const BOSS_ORDER := ["IRONCLAD", "OVERSEER", "THE FRAGMENTER", "ARCHIVIST"]
const QUESTIONS_PER_BOSS := {
	"IRONCLAD": Vector2i(1, 11),
	"OVERSEER": Vector2i(12, 16),
	"THE FRAGMENTER": Vector2i(17, 22),
	"ARCHIVIST": Vector2i(23, 25),
}
const BOSS_INFO := {
	"IRONCLAD":
	{
		"subsystem": "HARDWARE AND BOOT",
		"sprite": "res://assets/sprites/bosses/ironclad.png",
		"color": "#D7A84B"
	},
	"OVERSEER":
	{
		"subsystem": "PROCESS CONTROL",
		"sprite": "res://assets/sprites/bosses/overseer.png",
		"color": "#83B692"
	},
	"THE FRAGMENTER":
	{
		"subsystem": "MEMORY MANAGEMENT",
		"sprite": "res://assets/sprites/bosses/fragmenter.png",
		"color": "#9876A8"
	},
	"ARCHIVIST":
	{
		"subsystem": "FILE SYSTEMS",
		"sprite": "res://assets/sprites/bosses/archivist.png",
		"color": "#A7B6B8"
	}
}
const ACHIEVEMENTS := {
	"IRONCLAD": {
		"id": "ironclad_perfect",
		"name": "ZERO HARDWARE FAULTS",
		"description": "Derrote IRONCLAD acertando todas as questoes."
	},
	"OVERSEER": {
		"id": "overseer_perfect",
		"name": "PERFECT SCHEDULING",
		"description": "Derrote OVERSEER acertando todas as questoes."
	},
	"THE FRAGMENTER": {
		"id": "fragmenter_perfect",
		"name": "MEMORY INTEGRITY",
		"description": "Derrote THE FRAGMENTER acertando todas as questoes."
	},
	"ARCHIVIST": {
		"id": "archivist_perfect",
		"name": "NO DATA LOST",
		"description": "Derrote ARCHIVIST acertando todas as questoes."
	},
	"NULL": {
		"id": "null_perfect",
		"name": "SYSTEM UNCORRUPTED",
		"description": "Derrote NULL acertando todas as questoes."
	}
}

var active_boss := ""
var completed_bosses: Array[String] = []
var unlocked_achievements: Array[String] = []
var save_data_writable := true


func _ready() -> void:
	_load_progress()


func get_boss_order() -> Array:
	return BOSS_ORDER.duplicate()


func get_boss_info(boss_id: String) -> Dictionary:
	if not BOSS_INFO.has(boss_id):
		push_error("Boss desconhecido: %s." % boss_id)
		return {}
	return BOSS_INFO[boss_id].duplicate()


func get_boss_question_count(boss_id: String) -> int:
	if not QUESTIONS_PER_BOSS.has(boss_id):
		return 0
	var question_range: Vector2i = QUESTIONS_PER_BOSS[boss_id]
	return question_range.y - question_range.x + 1


func get_expected_boss_for_question(question_id: int) -> String:
	for boss_id in QUESTIONS_PER_BOSS:
		var question_range: Vector2i = QUESTIONS_PER_BOSS[boss_id]
		if question_id >= question_range.x and question_id <= question_range.y:
			return str(boss_id)
	return ""


func get_achievement_info(boss_id: String) -> Dictionary:
	if not ACHIEVEMENTS.has(boss_id):
		return {}
	return ACHIEVEMENTS[boss_id].duplicate()


func has_perfect_achievement(boss_id: String) -> bool:
	var achievement := get_achievement_info(boss_id)
	return not achievement.is_empty() and unlocked_achievements.has(str(achievement["id"]))


func get_boss_state(boss_id: String) -> String:
	if completed_bosses.has(boss_id):
		return "CONCLUIDO"
	if can_start_boss(boss_id):
		return "DISPONIVEL"
	return "BLOQUEADO"


func can_start_boss(boss_id: String) -> bool:
	var boss_index := BOSS_ORDER.find(boss_id)
	if boss_index < 0 or completed_bosses.has(boss_id):
		return false
	if boss_index == 0:
		return true
	return completed_bosses.has(BOSS_ORDER[boss_index - 1])


func start_boss(boss_id: String) -> bool:
	if not can_start_boss(boss_id):
		return false
	active_boss = boss_id
	return true


func complete_active_boss(perfect := false) -> bool:
	if not BOSS_ORDER.has(active_boss):
		push_error("Nao ha um boss ativo para concluir.")
		return false
	if not completed_bosses.has(active_boss):
		completed_bosses.append(active_boss)
	if perfect:
		var achievement := get_achievement_info(active_boss)
		var achievement_id := str(achievement.get("id", ""))
		if not achievement_id.is_empty() and not unlocked_achievements.has(achievement_id):
			unlocked_achievements.append(achievement_id)
	active_boss = ""
	_save_progress()
	return true


func clear_active_boss() -> void:
	active_boss = ""


func _load_progress() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return

	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_error("Falha ao abrir o progresso salvo (codigo %d)." % FileAccess.get_open_error())
		return

	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		push_error(
			"Arquivo de progresso invalido na linha %d: %s"
			% [json.get_error_line(), json.get_error_message()]
		)
		save_data_writable = false
		return
	if typeof(json.data) != TYPE_DICTIONARY:
		push_error("O arquivo de progresso deve conter um objeto JSON.")
		save_data_writable = false
		return

	var saved: Dictionary = json.data
	if saved.has("completed_bosses"):
		if typeof(saved["completed_bosses"]) != TYPE_ARRAY:
			push_error("completed_bosses invalido no arquivo de progresso.")
		else:
			for boss_id in saved["completed_bosses"]:
				if typeof(boss_id) == TYPE_STRING and BOSS_ORDER.has(boss_id):
					if not completed_bosses.has(boss_id):
						completed_bosses.append(boss_id)

	if saved.has("unlocked_achievements"):
		if typeof(saved["unlocked_achievements"]) != TYPE_ARRAY:
			push_error("unlocked_achievements invalido no arquivo de progresso.")
		else:
			for achievement_id in saved["unlocked_achievements"]:
				if typeof(achievement_id) == TYPE_STRING and _is_known_achievement(achievement_id):
					var boss_id := _boss_for_achievement(achievement_id)
					if not BOSS_ORDER.has(boss_id):
						continue
					if not completed_bosses.has(boss_id):
						completed_bosses.append(boss_id)
					if not unlocked_achievements.has(achievement_id):
						unlocked_achievements.append(achievement_id)


func _save_progress() -> void:
	if not save_data_writable:
		push_error("Progresso nao salvo para preservar o arquivo existente, que esta malformado.")
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Falha ao salvar o progresso (codigo %d)." % FileAccess.get_open_error())
		return
	file.store_string(
		JSON.stringify(
			{
				"completed_bosses": completed_bosses,
				"unlocked_achievements": unlocked_achievements
			},
			"\t"
		)
	)
	if file.get_error() != OK:
		push_error("Falha ao gravar o arquivo de progresso (codigo %d)." % file.get_error())


func _is_known_achievement(achievement_id: String) -> bool:
	return not _boss_for_achievement(achievement_id).is_empty()


func _boss_for_achievement(achievement_id: String) -> String:
	for boss_id in ACHIEVEMENTS:
		if str(ACHIEVEMENTS[boss_id]["id"]) == achievement_id:
			return str(boss_id)
	return ""
