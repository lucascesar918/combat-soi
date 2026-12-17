extends RefCounted

var boss_sprite: TextureRect
var background: ColorRect
var phase_wash: ColorRect
var battle_content: Control
var boss_health_bar: ProgressBar
var boss_health_label: Label
var boss_name_label: Label

var original_material: Material
var original_background_color: Color
var original_boss_health_style: StyleBox
var original_health_label_color: Color
var original_boss_name_color: Color
var original_content_position := Vector2.ZERO
var phase_material: ShaderMaterial
var transition_tween: Tween
var shake_tween: Tween
var warning_tween: Tween
var phase_active := false


func configure(
	sprite: TextureRect,
	background_rect: ColorRect,
	wash: ColorRect,
	content: Control,
	health_bar: ProgressBar,
	health_label: Label,
	name_label: Label
) -> void:
	boss_sprite = sprite
	background = background_rect
	phase_wash = wash
	battle_content = content
	boss_health_bar = health_bar
	boss_health_label = health_label
	boss_name_label = name_label
	original_material = boss_sprite.material
	original_background_color = background.color
	original_boss_health_style = boss_health_bar.get_theme_stylebox("fill")
	original_health_label_color = boss_health_label.get_theme_color("font_color")
	original_boss_name_color = boss_name_label.get_theme_color("font_color")
	original_content_position = battle_content.position

	var phase_shader := Shader.new()
	phase_shader.code = """
shader_type canvas_item;
uniform float glitch_strength = 0.0;
uniform float warning_tint = 0.0;

void fragment() {
	float band = step(0.94, fract(UV.y * 28.0 + TIME * 2.2));
	float shift = sin(TIME * 31.0 + UV.y * 71.0) * glitch_strength * band;
	vec2 sample_uv = clamp(UV + vec2(shift, 0.0), vec2(0.0), vec2(1.0));
	vec4 source = texture(TEXTURE, sample_uv);
	vec3 critical = mix(source.rgb, vec3(0.84, 0.25, 0.31), warning_tint);
	COLOR = vec4(critical, source.a) * COLOR;
}
"""
	phase_material = ShaderMaterial.new()
	phase_material.shader = phase_shader


func activate() -> void:
	if phase_active or not is_instance_valid(boss_sprite) or not boss_sprite.is_inside_tree():
		return
	phase_active = true
	boss_sprite.material = phase_material
	phase_material.set_shader_parameter("glitch_strength", 0.025)
	phase_material.set_shader_parameter("warning_tint", 0.36)
	background.color = Color("#211820")
	phase_wash.modulate.a = 0.0
	boss_health_bar.add_theme_stylebox_override("fill", _make_critical_health_style())
	boss_health_label.add_theme_color_override("font_color", Color("#D65B45"))
	boss_name_label.add_theme_color_override("font_color", Color("#D65B45"))

	transition_tween = boss_sprite.create_tween().set_parallel()
	transition_tween.tween_property(background, "color", Color("#2A1820"), 0.45)
	transition_tween.tween_property(phase_wash, "modulate:a", 0.1, 0.35)

	warning_tween = boss_sprite.create_tween()
	warning_tween.set_loops()
	warning_tween.tween_property(phase_material, "shader_parameter/warning_tint", 0.62, 0.25)
	warning_tween.tween_property(phase_material, "shader_parameter/warning_tint", 0.28, 0.35)

	shake_tween = battle_content.create_tween()
	for offset in [
		Vector2(6.0, 0.0), Vector2(-5.0, 1.0), Vector2(4.0, -1.0), Vector2(-2.0, 0.0), Vector2.ZERO
	]:
		shake_tween.tween_property(
			battle_content, "position", original_content_position + offset, 0.055
		)
	await boss_sprite.get_tree().create_timer(1.65).timeout
	if is_instance_valid(boss_sprite) and boss_sprite.is_inside_tree() and is_instance_valid(battle_content):
		battle_content.position = original_content_position


func stop() -> void:
	if transition_tween != null and transition_tween.is_running():
		transition_tween.kill()
	if shake_tween != null and shake_tween.is_running():
		shake_tween.kill()
	if warning_tween != null and warning_tween.is_running():
		warning_tween.kill()
	if not is_instance_valid(boss_sprite):
		return
	boss_sprite.material = original_material
	background.color = original_background_color
	phase_wash.modulate.a = 0.0
	battle_content.position = original_content_position
	boss_health_bar.add_theme_stylebox_override("fill", original_boss_health_style)
	boss_health_label.add_theme_color_override("font_color", original_health_label_color)
	boss_name_label.add_theme_color_override("font_color", original_boss_name_color)
	phase_active = false


func _make_critical_health_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#9876A8")
	style.set_corner_radius_all(3)
	style.set_content_margin_all(12)
	return style
