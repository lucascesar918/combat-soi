extends CharacterBody2D

@export var move_speed := 220.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	queue_redraw()


func _physics_process(_delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * move_speed
	move_and_slide()


func _draw() -> void:
	draw_circle(Vector2(0, -1), 15, Color("#101820"))
	draw_rect(Rect2(-11, -25, 22, 23), Color("#496273"))
	draw_rect(Rect2(-9, -8, 18, 11), Color("#243442"))
	draw_rect(Rect2(-9, -31, 18, 13), Color("#D9D8CC"))
	draw_rect(Rect2(-7, -28, 14, 6), Color("#D7A84B"))
	draw_rect(Rect2(-5, -24, 10, 4), Color("#243442"))
	draw_rect(Rect2(10, -20, 7, 13), Color("#83B692"))
	draw_rect(Rect2(-10, 2, 8, 4), Color("#101820"))
	draw_rect(Rect2(2, 2, 8, 4), Color("#101820"))
