extends MeshInstance3D
class_name BoneRibbonTrail
## Live Skeletal Bone-Tracked Anime Weapon/Fist/Foot Ribbon Trail (v4.0)
## Samples real-time Skeleton3D bone world positions every frame and extrudes a smooth,
## calligraphic textured light-ribbon directly off punches, kicks, specials & supers!

const VFX_TEX_SHADER := preload("res://shaders/vfx_textured_add.gdshader")

var _imm: ImmediateMesh
var _mat: ShaderMaterial
var _points: Array[Dictionary] = []  # {"pos": Vector3, "side": Vector3, "age": float}
var _emitting: bool = false
var _max_life: float = 0.19
var _half_width: float = 0.16
var _last_pos: Vector3 = Vector3.ZERO
var _has_last: bool = false


func setup(brush_tex: Texture2D, edge_col: Color, core_col: Color = Color(1.0, 0.98, 0.92)) -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_imm = ImmediateMesh.new()
	mesh = _imm
	_mat = ShaderMaterial.new()
	_mat.shader = VFX_TEX_SHADER
	if brush_tex != null:
		_mat.set_shader_parameter("vfx_tex", brush_tex)
	_mat.set_shader_parameter("edge_color", Color(edge_col.r, edge_col.g, edge_col.b, 0.95))
	_mat.set_shader_parameter("core_color", Color(core_col.r, core_col.g, core_col.b, 1.0))
	_mat.set_shader_parameter("progress", 0.0)
	_mat.set_shader_parameter("dissolve_mode", 0.0)
	_mat.set_shader_parameter("energy_mult", 2.8)
	_mat.set_shader_parameter("alpha_mult", 1.0)
	material_override = _mat


func set_color(edge_col: Color, core_col: Color = Color(1.0, 0.98, 0.92), energy: float = 2.8) -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("edge_color", Color(edge_col.r, edge_col.g, edge_col.b, 0.95))
	_mat.set_shader_parameter("core_color", Color(core_col.r, core_col.g, core_col.b, 1.0))
	_mat.set_shader_parameter("energy_mult", energy)


func set_emitting(flag: bool, width: float = 0.16, trail_life: float = 0.19) -> void:
	if flag and not _emitting:
		_has_last = false
	_emitting = flag
	_half_width = width
	_max_life = trail_life


func clear_trail() -> void:
	_points.clear()
	_emitting = false
	_has_last = false
	if _imm != null:
		_imm.clear_surfaces()


func step_sample(world_pos: Vector3, ref_up: Vector3, dt: float) -> void:
	for i in range(_points.size() - 1, -1, -1):
		var pt: Dictionary = _points[i]
		pt["age"] = float(pt["age"]) + dt
		if float(pt["age"]) >= _max_life:
			_points.remove_at(i)

	if _emitting:
		var dist := world_pos.distance_to(_last_pos) if _has_last else 99.0
		if dist > 0.025:
			var vel_dir := (world_pos - _last_pos).normalized() if (_has_last and dist > 0.005) else Vector3.RIGHT
			var side := vel_dir.cross(ref_up)
			if side.length_squared() < 0.01:
				side = vel_dir.cross(Vector3.FORWARD)
			side = side.normalized() if side.length_squared() > 0.001 else Vector3.UP
			_points.append({"pos": world_pos, "side": side, "age": 0.0, "hw": _half_width})
			_last_pos = world_pos
			_has_last = true
			if _points.size() > 24:
				_points.pop_front()

	_rebuild_mesh()


func _rebuild_mesh() -> void:
	if _imm == null:
		return
	_imm.clear_surfaces()
	var n := _points.size()
	if n < 2:
		return

	_imm.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _mat)
	for i in range(n):
		var pt: Dictionary = _points[i]
		var u := float(i) / float(n - 1)
		var age_ratio := clampf(float(pt["age"]) / maxf(0.02, _max_life), 0.0, 1.0)
		var taper := sin(u * PI) * (1.0 - age_ratio * 0.85)
		var hw := float(pt["hw"]) * clampf(taper + 0.12 * u, 0.02, 1.15)
		var p: Vector3 = pt["pos"]
		var s: Vector3 = pt["side"]
		_imm.surface_set_uv(Vector2(u, 0.0))
		_imm.surface_add_vertex(p - s * hw)
		_imm.surface_set_uv(Vector2(u, 1.0))
		_imm.surface_add_vertex(p + s * hw)
	_imm.surface_end()
