extends CharacterBody2D

const SPRITE_PATH := "res://assets/sprites/player/operator.png"
const TARGET_SPRITE_SIZE := 70.0
const BASE_SPRITE_OFFSET := Vector2(0, -24)

@export var move_speed := 220.0

var sprite: Sprite2D
var walk_phase := 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	_setup_sprite()
	queue_redraw()


func _setup_sprite() -> void:
	var texture := load(SPRITE_PATH) as Texture2D
	if texture == null:
		push_error("Falha ao carregar o sprite do jogador em %s." % SPRITE_PATH)
		return
	sprite = Sprite2D.new()
	sprite.texture = texture
	sprite.position = BASE_SPRITE_OFFSET
	var texture_size := texture.get_size()
	sprite.scale = Vector2.ONE * (TARGET_SPRITE_SIZE / maxf(texture_size.x, texture_size.y))
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)


func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * move_speed
	move_and_slide()
	_update_sprite_animation(direction, delta)


func _update_sprite_animation(direction: Vector2, delta: float) -> void:
	if not is_instance_valid(sprite):
		return
	if direction.x > 0.05:
		sprite.flip_h = true
	elif direction.x < -0.05:
		sprite.flip_h = false

	if direction.length_squared() > 0.01:
		walk_phase += delta * 12.0
		sprite.position.y = BASE_SPRITE_OFFSET.y - absf(sin(walk_phase)) * 3.0
		sprite.rotation = sin(walk_phase) * 0.04
	else:
		walk_phase = 0.0
		sprite.position.y = lerpf(sprite.position.y, BASE_SPRITE_OFFSET.y, minf(1.0, delta * 16.0))
		sprite.rotation = lerpf(sprite.rotation, 0.0, minf(1.0, delta * 16.0))


func _draw() -> void:
	draw_set_transform(Vector2(0, 4), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 15.0, Color(0.06, 0.09, 0.13, 0.72))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
