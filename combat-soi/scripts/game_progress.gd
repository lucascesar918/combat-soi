extends Node

const SAVE_PATH := "user://progress.json"
const BOSS_ORDER := ["ARCHIVIST", "OVERSEER", "THE FRAGMENTER", "IRONCLAD"]
# Inclui os chefes jogáveis atuais; adicione "NULL" aqui e em BOSS_ORDER quando seu encontro for implementado.
const REQUIRED_BOSSES := ["ARCHIVIST", "OVERSEER", "THE FRAGMENTER", "IRONCLAD"]
const DICE_SIDES := 20
const DICE_MINIMUM_ACCURACY := 0.60
const DICE_BASE_REQUIRED_ROLL := 4
const DICE_ERROR_WEIGHT := 12
const QUESTIONS_PER_BOSS := {
	"IRONCLAD": Vector2i(1, 11),
	"OVERSEER": Vector2i(12, 16),
	"THE FRAGMENTER": Vector2i(17, 22),
	"ARCHIVIST": Vector2i(23, 25),
}
const BOSS_INFO := {
	"IRONCLAD":
	{
		"subsystem": "Hardware e inicialização",
		"sprite": "res://assets/sprites/bosses/ironclad.png",
		"color": "#D7A84B"
	},
	"OVERSEER":
	{
		"subsystem": "Controle de processos",
		"sprite": "res://assets/sprites/bosses/overseer.png",
		"color": "#83B692"
	},
	"THE FRAGMENTER":
	{
		"subsystem": "Gerenciamento de memória",
		"sprite": "res://assets/sprites/bosses/fragmenter.png",
		"color": "#9876A8"
	},
	"ARCHIVIST":
	{
		"subsystem": "Sistemas de arquivos",
		"sprite": "res://assets/sprites/bosses/archivist.png",
		"color": "#A7B6B8"
	}
}
const ACHIEVEMENTS := {
	"IRONCLAD":
	{
		"id": "ironclad_perfect",
		"name": "HARDWARE SEM FALHAS",
		"description": "Derrote IRONCLAD acertando todas as questões."
	},
	"OVERSEER":
	{
		"id": "overseer_perfect",
		"name": "ESCALONAMENTO PERFEITO",
		"description": "Derrote OVERSEER acertando todas as questões."
	},
	"THE FRAGMENTER":
	{
		"id": "fragmenter_perfect",
		"name": "INTEGRIDADE DA MEMÓRIA",
		"description": "Derrote THE FRAGMENTER acertando todas as questões."
	},
	"ARCHIVIST":
	{
		"id": "archivist_perfect",
		"name": "NENHUM DADO PERDIDO",
		"description": "Derrote ARCHIVIST acertando todas as questões."
	},
	"NULL":
	{
		"id": "null_perfect",
		"name": "SISTEMA SEM CORRUPÇÃO",
		"description": "Derrote NULL acertando todas as questões."
	}
}

var active_boss := ""
var completed_bosses: Array[String] = []
var unlocked_achievements: Array[String] = []
var total_questions_answered := 0
var total_correct_answers := 0
var perfect_victories := 0
var save_data_writable := true


func _ready() -> void:
	_load_progress()


func get_boss_order() -> Array:
	return BOSS_ORDER.duplicate()


func get_required_bosses() -> Array:
	return REQUIRED_BOSSES.duplicate()


func minimum_correct_for_dice(total_questions: int) -> int:
	if total_questions <= 0:
		return 0
	return ceili(total_questions * DICE_MINIMUM_ACCURACY)


func roll_d20() -> int:
	return randi_range(1, DICE_SIDES)


func required_dice_roll(incorrect_answers: int, total_questions: int) -> int:
	if total_questions <= 0:
		push_error("A rolagem de dados exige pelo menos uma questão.")
		return DICE_SIDES
	var error_ratio := clampf(float(incorrect_answers) / total_questions, 0.0, 1.0)
	return clampi(DICE_BASE_REQUIRED_ROLL + ceili(error_ratio * DICE_ERROR_WEIGHT), 1, DICE_SIDES)


func can_trigger_ending() -> bool:
	for boss_id in REQUIRED_BOSSES:
		if not completed_bosses.has(boss_id):
			return false
	return true


func all_required_perfect_achievements_unlocked() -> bool:
	for boss_id in REQUIRED_BOSSES:
		var achievement := get_achievement_info(boss_id)
		if achievement.is_empty() or not unlocked_achievements.has(str(achievement["id"])):
			return false
	return true


func get_ending_statistics() -> Dictionary:
	return {
		"bosses_defeated": completed_bosses.size(),
		"bosses_required": REQUIRED_BOSSES.size(),
		"questions_answered": total_questions_answered,
		"correct_answers": total_correct_answers,
		"accuracy":
		(
			100.0 * total_correct_answers / total_questions_answered
			if total_questions_answered > 0
			else 0.0
		),
		"perfect_victories": perfect_victories,
		"achievements_unlocked": unlocked_achievements.size(),
		"achievements_total": REQUIRED_BOSSES.size(),
		"all_perfect_achievements": all_required_perfect_achievements_unlocked()
	}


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
	if not _complete_active_boss(perfect):
		return false
	_save_progress()
	return true


func record_question_answer(correct: bool) -> void:
	total_questions_answered += 1
	if correct:
		total_correct_answers += 1
	_save_progress()


func record_battle_result(victory: bool, perfect: bool) -> bool:
	if not BOSS_ORDER.has(active_boss):
		push_error("Nao ha um boss ativo para registrar o resultado.")
		return false
	if victory:
		if not _complete_active_boss(perfect):
			return false
		if perfect:
			perfect_victories += 1
	else:
		active_boss = ""
	_save_progress()
	return true


func _complete_active_boss(perfect: bool) -> bool:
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
	return true


func clear_active_boss() -> void:
	active_boss = ""


func reset_progress() -> void:
	active_boss = ""
	completed_bosses.clear()
	unlocked_achievements.clear()
	total_questions_answered = 0
	total_correct_answers = 0
	perfect_victories = 0
	save_data_writable = true
	_save_progress()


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
			(
				"Arquivo de progresso invalido na linha %d: %s"
				% [json.get_error_line(), json.get_error_message()]
			)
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

	total_questions_answered = _read_nonnegative_stat(saved, "total_questions_answered")
	total_correct_answers = mini(
		_read_nonnegative_stat(saved, "total_correct_answers"), total_questions_answered
	)
	perfect_victories = mini(
		_read_nonnegative_stat(saved, "perfect_victories"), completed_bosses.size()
	)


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
				"unlocked_achievements": unlocked_achievements,
				"total_questions_answered": total_questions_answered,
				"total_correct_answers": total_correct_answers,
				"perfect_victories": perfect_victories
			},
			"\t"
		)
	)
	if file.get_error() != OK:
		push_error("Falha ao gravar o arquivo de progresso (codigo %d)." % file.get_error())


func _read_nonnegative_stat(saved: Dictionary, key: String) -> int:
	if not saved.has(key):
		return 0
	var value: Variant = saved[key]
	if typeof(value) == TYPE_INT and int(value) >= 0:
		return int(value)
	if typeof(value) == TYPE_FLOAT:
		var numeric_value := float(value)
		if (
			is_finite(numeric_value)
			and numeric_value >= 0.0
			and numeric_value <= 9007199254740991.0
			and floor(numeric_value) == numeric_value
		):
			return int(numeric_value)
	push_error("Estatística '%s' inválida no arquivo de progresso." % key)
	return 0


func _is_known_achievement(achievement_id: String) -> bool:
	return not _boss_for_achievement(achievement_id).is_empty()


func _boss_for_achievement(achievement_id: String) -> String:
	for boss_id in ACHIEVEMENTS:
		if str(ACHIEVEMENTS[boss_id]["id"]) == achievement_id:
			return str(boss_id)
	return ""
