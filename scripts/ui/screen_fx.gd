class_name ScreenFx
extends CanvasLayer
## Effets plein écran : vignette chaude, braises qui montent, flash d'ultime, alerte PV bas.

var vignette: ColorRect
var flash: ColorRect
var embers: CPUParticles2D
var low_hp := 0.0
var _t := 0.0

const VIGNETTE_SHADER := """
shader_type canvas_item;
uniform vec4 tint : source_color = vec4(0.08, 0.03, 0.0, 1.0);
uniform float strength = 0.75;
uniform float danger = 0.0;
void fragment() {
	vec2 uv = UV - 0.5;
	uv.x *= 1.6;
	float d = length(uv);
	float v = smoothstep(0.45, 1.05, d) * strength;
	vec3 col = mix(tint.rgb, vec3(0.6, 0.0, 0.0), danger);
	COLOR = vec4(col, clamp(v + danger * smoothstep(0.3, 0.9, d) * 0.6, 0.0, 1.0));
}
"""


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	vignette = ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = VIGNETTE_SHADER
	var sm := ShaderMaterial.new()
	sm.shader = sh
	vignette.material = sm
	add_child(vignette)
	embers = CPUParticles2D.new()
	embers.amount = 26
	embers.lifetime = 6.0
	embers.preprocess = 6.0
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.direction = Vector2(0.2, -1)
	embers.spread = 25.0
	embers.gravity = Vector2(0, -8)
	embers.initial_velocity_min = 25.0
	embers.initial_velocity_max = 60.0
	embers.scale_amount_min = 1.5
	embers.scale_amount_max = 4.0
	embers.texture = load("res://assets/vfx/soft.png")
	embers.scale_amount_min = 0.08
	embers.scale_amount_max = 0.22
	var g := Gradient.new()
	g.set_color(0, Color(1, 0.6, 0.2, 0.0))
	g.add_point(0.2, Color(1, 0.55, 0.15, 0.8))
	g.set_color(g.get_point_count() - 1, Color(1, 0.3, 0.05, 0.0))
	embers.color_ramp = g
	var cm := CanvasItemMaterial.new()
	cm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	embers.material = cm
	add_child(embers)
	flash = ColorRect.new()
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.color = Color(1, 0.6, 0.2, 0.0)
	add_child(flash)
	Events.screen_flash.connect(do_flash)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	embers.position = Vector2(vp.x * 0.5, vp.y + 20)
	embers.emission_rect_extents = Vector2(vp.x * 0.55, 10)


func do_flash(c: Color) -> void:
	flash.color = Color(c.r, c.g, c.b, minf(c.a, 0.35))
	var tw := flash.create_tween()
	tw.tween_property(flash, "color:a", 0.0, 0.3 if c.a < 0.35 else 0.45)


func set_ambient(enabled_embers: bool, strength := 0.75) -> void:
	embers.emitting = enabled_embers
	(vignette.material as ShaderMaterial).set_shader_parameter("strength", strength)


func _process(delta: float) -> void:
	_t += delta
	var danger := 0.0
	if low_hp > 0.0:
		danger = low_hp * (0.6 + 0.4 * sin(_t * 6.0))
	(vignette.material as ShaderMaterial).set_shader_parameter("danger", danger)
