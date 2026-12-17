extends RefCounted

var sprite: TextureRect
var base_position := Vector2.ZERO
var material_to_restore: Material
var shader_material: ShaderMaterial
var hit_tween: Tween
var flash_tween: Tween


func configure(target: TextureRect) -> void:
	sprite = target
	base_position = sprite.position
	material_to_restore = sprite.material

	var hit_shader := Shader.new()
	hit_shader.code = """
shader_type canvas_item;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 source = texture(TEXTURE, UV);
	COLOR = vec4(mix(source.rgb, vec3(1.0), flash_amount), source.a) * COLOR;
}
"""
	shader_material = ShaderMaterial.new()
	shader_material.shader = hit_shader


func play() -> void:
	if not is_instance_valid(sprite) or not sprite.is_inside_tree():
		return
	if hit_tween != null and hit_tween.is_running():
		hit_tween.kill()
		sprite.position = base_position
		sprite.material = material_to_restore
	else:
		base_position = sprite.position
		material_to_restore = sprite.material
	if flash_tween != null and flash_tween.is_running():
		flash_tween.kill()
	sprite.position = base_position
	shader_material.set_shader_parameter("flash_amount", 1.0)
	sprite.material = shader_material

	hit_tween = sprite.create_tween()
	for horizontal_offset in [10.0, -8.0, 5.0, -3.0, 1.0, 0.0]:
		hit_tween.tween_property(
			sprite, "position", base_position + Vector2(horizontal_offset, 0.0), 0.045
		)
	flash_tween = sprite.create_tween()
	flash_tween.tween_method(_set_flash_amount, 1.0, 0.0, 0.27)
	await hit_tween.finished
	if not is_instance_valid(sprite):
		return
	sprite.position = base_position
	sprite.material = material_to_restore
	shader_material.set_shader_parameter("flash_amount", 0.0)


func _set_flash_amount(amount: float) -> void:
	shader_material.set_shader_parameter("flash_amount", amount)
