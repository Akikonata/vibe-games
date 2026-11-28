extends Node3D
class_name StageBuilder
## Next-Gen Godot 4.7 Forward+ True-3D Stage Runtime Wrapper (v3.0) for 《格斗！Fx战士！》
## Defaults to Hybrid Next-Gen PBR (`pbr_nextgen_stage.gdshader` + Live K-Line/Neon Screens + SSR/SSAO/SSIL/Volumetric Fog)
## while preserving instant F2 switching to GGST Stylized NPR and 3-tier Quality Presets (`ultra`/`balanced`/`competitive`)!

const StageLoader := preload("res://addons/fighting_stage_loader/stage_bundle_loader.gd")
const StageBridge := preload("res://addons/fighting_stage_loader/stage_combat_bridge.gd")
const PBR_SHADER := preload("res://shaders/pbr_nextgen_stage.gdshader")
const NPR_SHADER := preload("res://shaders/stylized_npr_stage.gdshader")

static var ARENA_HALF_X: float = 4.6
static var ARENA_HALF_Z: float = 3.6
static var ACTIVE_POLYGON: PackedVector2Array = PackedVector2Array()

var _stage_holder: Node3D
var _bridge: StageBridge
var _bundle: Dictionary = {}
var _active_style: String = "pbr_fighting"
var _quality_preset: String = "ultra"
var _loaded_stage_id: String = ""
var _super_flash_timer: float = 0.0
var _elapsed: float = 0.0

signal wall_break_occurred(boundary_id: String)


func _ready() -> void:
	_stage_holder = Node3D.new()
	_stage_holder.name = "LoadedStageHolder"
	add_child(_stage_holder)

	_bridge = StageBridge.new()
	_bridge.name = "StageCombatBridge"
	add_child(_bridge)
	_bridge.wall_break_triggered.connect(func(bid: String, _target: String):
		wall_break_occurred.emit(bid)
	)


func load_stage(stage_cfg: Dictionary) -> void:
	var sid := str(stage_cfg.get("id", "shibuya_rooftop"))
	var bundle_name := sid if sid.begins_with("fx_") else ("fx_" + sid)
	if bundle_name == _loaded_stage_id and _bundle.get("ok", false):
		_bridge.reset_destructibles()
		StageLoader.apply_quality_preset(_bundle, _quality_preset)
		return

	for c in _stage_holder.get_children():
		c.queue_free()
	_bundle = {}
	_loaded_stage_id = ""
	_super_flash_timer = 0.0

	var bundle_dir := ProjectSettings.globalize_path("res://../stages").path_join(bundle_name)
	var loaded: Dictionary = StageLoader.load_stage_bundle(bundle_dir, PBR_SHADER, NPR_SHADER, _active_style, _quality_preset)
	if not loaded.get("ok", false):
		push_error("[StageBuilder] Failed to load Stage Bundle '%s': %s" % [bundle_dir, str(loaded.get("error", ""))])
		return

	_bundle = loaded
	_loaded_stage_id = bundle_name
	_stage_holder.add_child(_bundle["root"])
	_bridge.bind_stage(_bundle)

	var poly: Array = _bundle.get("bounds", {}).get("playable_polygon_xz", [])
	var pts := PackedVector2Array()
	var max_x := 4.4
	var max_z := 3.4
	for pt in poly:
		if pt is Array and pt.size() >= 2:
			var px := float(pt[0])
			var pz := float(pt[1])
			var v := Vector2(px, pz)
			var len_v := v.length()
			if len_v > 0.6:
				v = v * ((len_v - 0.56) / len_v)
			pts.append(v)
			max_x = maxf(max_x, absf(v.x))
			max_z = maxf(max_z, absf(v.y))
	ACTIVE_POLYGON = pts
	ARENA_HALF_X = max_x
	ARENA_HALF_Z = max_z


static func constrain_xz(pos_xz: Vector2) -> Dictionary:
	var pts := ACTIVE_POLYGON
	if pts.size() < 3:
		var cx := clampf(pos_xz.x, -ARENA_HALF_X, ARENA_HALF_X)
		var cz := clampf(pos_xz.y, -ARENA_HALF_Z, ARENA_HALF_Z)
		var hit := (absf(cx - pos_xz.x) > 0.001 or absf(cz - pos_xz.y) > 0.001)
		var n := (-Vector2(cx, cz)).normalized() if hit else Vector2.ZERO
		return {"pos": Vector2(cx, cz), "hit_wall": hit, "inward_normal": n}

	var cur := pos_xz
	var hit_wall := false
	var last_norm := Vector2.ZERO
	var count := pts.size()
	for i in range(count):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % count]
		var edge := b - a
		var elen := edge.length()
		if elen < 0.0001:
			continue
		var n := Vector2(-edge.y, edge.x) / elen
		if n.dot(-a) < 0.0:
			n = -n
		var signed_dist := (cur - a).dot(n)
		if signed_dist < 0.0:
			cur -= n * signed_dist
			hit_wall = true
			last_norm = n
	return {"pos": cur, "hit_wall": hit_wall, "inward_normal": last_norm}


func update_camera_cutaway(cam_pos: Vector3) -> void:
	if _bundle.get("ok", false):
		StageLoader.update_indoor_wall_cutaway(_bundle, cam_pos, Vector3.ZERO)


func set_quality_preset(preset: String, cam: Camera3D = null) -> void:
	_quality_preset = preset
	if _bundle.get("ok", false):
		StageLoader.apply_quality_preset(_bundle, _quality_preset)
	if cam != null:
		configure_camera_dof(cam, preset)


func get_quality_preset() -> String:
	return _quality_preset


static func configure_camera_dof(cam: Camera3D, preset: String) -> void:
	if cam == null:
		return
	if preset == "ultra":
		var attrs := CameraAttributesPractical.new()
		attrs.dof_blur_far_enabled = true
		attrs.dof_blur_far_distance = 14.5
		attrs.dof_blur_far_transition = 9.0
		attrs.dof_blur_amount = 0.06
		attrs.dof_blur_near_enabled = false
		cam.attributes = attrs
	else:
		cam.attributes = null


func set_stage_shader_mode(style: String) -> void:
	_active_style = style
	if _bundle.get("ok", false):
		StageLoader.apply_stage_shader(
			_bundle.get("render_meshes", []),
			_bundle.get("spec", {}),
			_bundle.get("cameras", {}),
			PBR_SHADER,
			NPR_SHADER,
			_active_style
		)


func toggle_stage_shader() -> String:
	var next_s := "stylized_npr" if _active_style == "pbr_fighting" else "pbr_fighting"
	set_stage_shader_mode(next_s)
	return _active_style


func get_active_style() -> String:
	return _active_style


func is_indoor_stage() -> bool:
	var enc := str(_bundle.get("spec", {}).get("enclosure_type", "outdoor_rooftop"))
	return enc == "indoor_room" or enc == "indoor_hall" or enc == "semi_indoor_street"


func trigger_super_flash(duration: float = 0.85) -> void:
	_super_flash_timer = duration
	_bridge.trigger_super_flash(true)


func trigger_heavy_hit(world_pos: Vector3, intensity: float = 1.0) -> void:
	_bridge.trigger_heavy_hit(world_pos, intensity)


func check_and_trigger_wall_break(world_pos: Vector3) -> bool:
	var prox: Dictionary = _bridge.check_boundary_proximity(world_pos, 1.35)
	if bool(prox.get("near_wall", false)):
		var btype := str(prox.get("type", ""))
		if btype == "wall_break" or btype == "balcony_break":
			return _bridge.trigger_wall_break(str(prox.get("boundary_id", "")))
	return false


func get_bridge_shake() -> Vector3:
	return _bridge.get_camera_shake_offset()


func query_surface_at(world_pos: Vector3) -> Dictionary:
	if _bridge == null:
		return {"material_tag": "wood", "footstep_sfx": "step_wood_soft", "impact_vfx": "vfx_dust_puff"}
	return _bridge.query_surface_at(world_pos)


func is_rainy_stage() -> bool:
	return float(_bundle.get("spec", {}).get("weather_vfx", {}).get("rain_intensity", 0.0)) > 0.05


func step(dt: float) -> void:
	_elapsed += dt
	if _bundle.get("ok", false):
		StageLoader.step_animated_props(_bundle, dt, _elapsed)
	if _super_flash_timer > 0.0:
		_super_flash_timer = maxf(0.0, _super_flash_timer - dt)
		if _super_flash_timer <= 0.0:
			_bridge.trigger_super_flash(false)
