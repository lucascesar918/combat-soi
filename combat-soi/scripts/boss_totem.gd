extends Area2D

signal body_entered_totem(totem: Area2D, body: Node2D)
signal body_exited_totem(totem: Area2D, body: Node2D)

var boss_id := ""
var boss_info: Dictionary = {}
var state := "BLOQUEADO"
var nearby := false
var achievement_unlocked := false
var boss_texture: Texture2D
var boss_sprite: Sprite2D
var name_label: Label
var subsystem_label: Label
var state_label: Label
var prompt_label: Label
var achievement_label: Label


func configure(new_boss_id: String, new_boss_info: Dictionary) -> void:
	boss_id = new_boss_id
	boss_info = new_boss_info


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	var proximity := CollisionShape2D.new()
	var proximity_shape := CircleShape2D.new()
	proximity_shape.radius = 78.0
	proximity.shape = proximity_shape
	add_child(proximity)

	var sprite_path := str(boss_info.get("sprite", ""))
	boss_texture = load(sprite_path) as Texture2D if not sprite_path.is_empty() else null
	if boss_texture == null:
		push_error("Falha ao carregar o sprite do totem %s." % boss_id)
	else:
		boss_sprite = Sprite2D.new()
		boss_sprite.texture = boss_texture
		boss_sprite.position = Vector2(0, -34)
		var texture_size := boss_texture.get_size()
		boss_sprite.scale = Vector2.ONE * (82.0 / maxf(texture_size.x, texture_size.y))
		boss_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(boss_sprite)

	name_label = _make_label(boss_id, 12, Color("#D9D8CC"))
	name_label.position = Vector2(-85, 23)
	name_label.size = Vector2(170, 20)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(name_label)

	subsystem_label = _make_label(str(boss_info.get("subsystem", "")), 9, Color("#A7B6B8"))
	subsystem_label.position = Vector2(-94, 41)
	subsystem_label.size = Vector2(188, 18)
	subsystem_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(subsystem_label)

	state_label = _make_label(state, 10, Color("#D7A84B"))
	state_label.position = Vector2(-85, 58)
	state_label.size = Vector2(170, 18)
	state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(state_label)

	achievement_label = _make_label("★ PERFEITO", 10, Color("#D7A84B"))
	achievement_label.position = Vector2(-85, 76)
	achievement_label.size = Vector2(170, 18)
	achievement_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	achievement_label.visible = achievement_unlocked
	add_child(achievement_label)

	prompt_label = _make_label("E / ENTER", 11, Color("#D9D8CC"))
	prompt_label.position = Vector2(-60, 94)
	prompt_label.size = Vector2(120, 20)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.visible = false
	add_child(prompt_label)
	queue_redraw()


func set_state(new_state: String) -> void:
	state = new_state
	if is_instance_valid(state_label):
		state_label.text = "OK  RECUPERADO" if state == "CONCLUIDO" else _localized_state()
		state_label.add_theme_color_override("font_color", _state_color())
	if is_instance_valid(boss_sprite):
		boss_sprite.modulate = (
			Color("#60736B")
			if state == "CONCLUIDO"
			else Color("#59646A")
			if state == "BLOQUEADO"
			else Color.WHITE
		)
	queue_redraw()


func set_achievement_unlocked(value: bool) -> void:
	achievement_unlocked = value
	if is_instance_valid(achievement_label):
		achievement_label.visible = achievement_unlocked
	queue_redraw()


func set_nearby(value: bool) -> void:
	nearby = value
	if is_instance_valid(prompt_label):
		prompt_label.visible = nearby and state != "CONCLUIDO"
	queue_redraw()


func _draw() -> void:
	var tint := Color(str(boss_info.get("color", "#496273")))
	var frame_color := (
		Color("#83B692")
		if state == "CONCLUIDO" or nearby and state == "DISPONIVEL"
		else Color("#34434A")
		if state == "BLOQUEADO"
		else tint
	)
	var base := Color("#30434C") if state != "BLOQUEADO" else Color("#202B31")
	draw_rect(Rect2(-48, -11, 96, 58), base, true)
	draw_rect(Rect2(-48, -11, 96, 58), frame_color, false, 3.0)
	draw_rect(Rect2(-38, -4, 76, 43), Color("#101820"), true)
	draw_rect(Rect2(-38, -4, 76, 43), tint, false, 2.0)
	draw_rect(Rect2(-60, 46, 120, 10), Color("#496273"), true)
	draw_rect(Rect2(-66, 56, 132, 8), Color("#243442"), true)
	draw_rect(Rect2(-66, 56, 132, 8), tint, false, 2.0)
	draw_circle(Vector2(-38, -2), 3, tint)
	draw_circle(Vector2(38, -2), 3, tint)
	if achievement_unlocked:
		draw_circle(Vector2(43, -39), 11, Color("#D7A84B"))
		draw_circle(Vector2(43, -39), 7, Color("#302B1B"))
	if nearby and state == "DISPONIVEL":
		draw_rect(Rect2(-52, -15, 104, 66), Color("#83B692"), false, 2.0)


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color("#101820"))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	return label


func _state_color() -> Color:
	match state:
		"DISPONIVEL":
			return Color("#83B692")
		"CONCLUIDO":
			return Color("#83B692")
		_:
			return Color("#D65B45")


func _localized_state() -> String:
	match state:
		"DISPONIVEL":
			return "DISPONÍVEL"
		"BLOQUEADO":
			return "BLOQUEADO"
		_:
			return state


func _on_body_entered(body: Node2D) -> void:
	body_entered_totem.emit(self, body)


func _on_body_exited(body: Node2D) -> void:
	body_exited_totem.emit(self, body)
