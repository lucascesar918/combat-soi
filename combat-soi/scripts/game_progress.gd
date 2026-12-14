extends Node

const BOSS_ORDER := ["IRONCLAD", "OVERSEER", "THE FRAGMENTER", "ARCHIVIST"]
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

var active_boss := ""
var completed_bosses: Array[String] = []


func get_boss_order() -> Array:
	return BOSS_ORDER.duplicate()


func get_boss_info(boss_id: String) -> Dictionary:
	if not BOSS_INFO.has(boss_id):
		push_error("Boss desconhecido: %s." % boss_id)
		return {}
	return BOSS_INFO[boss_id].duplicate()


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


func complete_active_boss() -> bool:
	if not BOSS_ORDER.has(active_boss):
		push_error("Nao ha um boss ativo para concluir.")
		return false
	if not completed_bosses.has(active_boss):
		completed_bosses.append(active_boss)
	active_boss = ""
	return true


func clear_active_boss() -> void:
	active_boss = ""
