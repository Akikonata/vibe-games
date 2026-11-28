extends CanvasLayer
class_name CombatPostFX
## Next-Gen Screen-Space Combat Post-FX Controller (v3.0) for 《格斗！Fx战士！》
## Sits at CanvasLayer = 1 (between 3D Viewport and UiManager at Layer = 10) so
## Shockwaves, Chromatic Aberration, Anime Impact Frames, and Radial Manga Speed Lines
## NEVER blur, warp, or invert the HUD / VN Dialogue / Pause Menu!

const POSTFX_SHADER := preload("res://shaders/combat_postfx.gdshader")

var _rect: ColorRect
var _mat: ShaderMaterial
var _preset: String = "ultra"
var _enabled: bool = true
var _scale: float = 1.0
var _base_vignette: float = 0.14

# Shockwave ripple state
var _shock_center: Vector2 = Vector2(0.5, 0.5)
var _shock_radius: float = 0.0
var _shock_strength: float = 0.0
var _shock_speed: float = 2.6

# Radial chromatic aberration state
var _chrom_strength: float = 0.0
var _chrom_peak: float = 0.0
var _chrom_timer: float = 0.0
var _chrom_dur: float = 0.12

# High-contrast anime impact frame state (2-4 frames on Counter / Super / KO!)
var _impact_timer: float = 0.0
var _impact_dur: float = 0.065
var _impact_accent: Color = Color(1.0, 0.28, 0.56)

# Radial manga speed lines state
var _speed_timer: float = 0.0
var _speed_dur: float = 0.45
var _speed_color: Color = Color(1.0, 0.92, 0.65)

# Kurumi BPM >= 140 crimson heartbeat vignette
var _bpm_active: bool = false
var _bpm_pulse_t: float = 0.0


func _ready() -> void:
	layer = 1
	_rect = ColorRect.new()
	_rect.name = "CombatPostFXRect"
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.color = Color.WHITE
	_mat = ShaderMaterial.new()
	_mat.shader = POSTFX_SHADER
	_rect.material = _mat
	add_child(_rect)
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_apply_uniforms()


func set_quality_preset(preset: String) -> void:
	_preset = preset
	if preset == "competitive":
		_enabled = false
		_scale = 0.0
		_base_vignette = 0.0
		clear_all()
	elif preset == "balanced":
		_enabled = true
		_scale = 0.72
		_base_vignette = 0.08
		_apply_uniforms()
	else:
		_enabled = true
		_scale = 1.0
		_base_vignette = 0.14
		_apply_uniforms()


func clear_all() -> void:
	_shock_radius = 0.0
	_shock_strength = 0.0
	_chrom_strength = 0.0
	_chrom_timer = 0.0
	_impact_timer = 0.0
	_speed_timer = 0.0
	_bpm_active = false
	_apply_uniforms()


func trigger_shockwave(screen_uv: Vector2, strength: float = 0.055, speed: float = 2.6) -> void:
	if not _enabled:
		return
	_shock_center = Vector2(clampf(screen_uv.x, 0.08, 0.92), clampf(screen_uv.y, 0.12, 0.88))
	_shock_radius = 0.03
	_shock_strength = maxf(_shock_strength, strength * _scale)
	_shock_speed = speed
	_apply_uniforms()


func trigger_chromatic(strength: float = 0.014, duration: float = 0.12) -> void:
	if not _enabled:
		return
	_chrom_peak = maxf(_chrom_peak, strength * _scale)
	_chrom_strength = _chrom_peak
	_chrom_dur = maxf(0.04, duration)
	_chrom_timer = maxf(_chrom_timer, _chrom_dur)
	_apply_uniforms()


func trigger_impact_frame(accent_col: Color = Color(1.0, 0.28, 0.56), duration: float = 0.065) -> void:
	if not _enabled:
		return
	_impact_accent = accent_col
	_impact_dur = maxf(0.03, duration)
	_impact_timer = maxf(_impact_timer, _impact_dur)
	_apply_uniforms()


func trigger_speedlines(col: Color = Color(1.0, 0.92, 0.65), duration: float = 0.45) -> void:
	if not _enabled:
		return
	_speed_color = col
	_speed_dur = maxf(0.10, duration)
	_speed_timer = maxf(_speed_timer, _speed_dur)
	_apply_uniforms()


func set_bpm_vignette(active: bool, pulse_t: float) -> void:
	_bpm_active = active and _enabled
	_bpm_pulse_t = pulse_t


func step(dt: float) -> void:
	if not _enabled:
		if _rect != null and _rect.visible:
			_rect.visible = false
		return

	if _shock_strength > 0.0004:
		_shock_radius += _shock_speed * dt
		_shock_strength = maxf(0.0, _shock_strength - dt * 0.22)
		if _shock_radius > 1.35:
			_shock_strength = 0.0

	if _chrom_timer > 0.0:
		_chrom_timer = maxf(0.0, _chrom_timer - dt)
		var r := _chrom_timer / maxf(0.01, _chrom_dur)
		_chrom_strength = _chrom_peak * r * r
		if _chrom_timer <= 0.0:
			_chrom_peak = 0.0
			_chrom_strength = 0.0

	if _impact_timer > 0.0:
		_impact_timer = maxf(0.0, _impact_timer - dt)

	if _speed_timer > 0.0:
		_speed_timer = maxf(0.0, _speed_timer - dt)

	_apply_uniforms()


func _apply_uniforms() -> void:
	if _mat == null or _rect == null:
		return
	if not _enabled:
		_rect.visible = false
		return

	var impact_str := 0.0
	if _impact_timer > 0.0:
		var ir := clampf(_impact_timer / maxf(0.01, _impact_dur), 0.0, 1.0)
		impact_str = clampf(ir * 1.15, 0.0, 0.92) * _scale

	var speed_str := 0.0
	if _speed_timer > 0.0:
		var sr := clampf(_speed_timer / maxf(0.01, _speed_dur), 0.0, 1.0)
		speed_str = clampf(pow(sr, 0.65), 0.0, 1.0) * _scale

	var vig_str := _base_vignette
	var vig_col := Color(0.05, 0.02, 0.10)
	if _bpm_active:
		var p := 0.5 + 0.5 * absf(sin(_bpm_pulse_t))
		vig_str = maxf(vig_str, (0.20 + 0.20 * p) * _scale)
		vig_col = Color(0.45, 0.04, 0.16)

	var any_active := (
		_shock_strength > 0.0004
		or _chrom_strength > 0.0002
		or impact_str > 0.01
		or speed_str > 0.01
		or vig_str > 0.005
	)
	_rect.visible = any_active
	if not any_active:
		return

	_mat.set_shader_parameter("shock_center", _shock_center)
	_mat.set_shader_parameter("shock_radius", _shock_radius)
	_mat.set_shader_parameter("shock_strength", _shock_strength)
	_mat.set_shader_parameter("chromatic_strength", _chrom_strength)
	_mat.set_shader_parameter("impact_frame_strength", impact_str)
	_mat.set_shader_parameter("impact_accent", _impact_accent)
	_mat.set_shader_parameter("speedline_strength", speed_str)
	_mat.set_shader_parameter("speedline_color", _speed_color)
	_mat.set_shader_parameter("vignette_strength", vig_str)
	_mat.set_shader_parameter("vignette_color", vig_col)
