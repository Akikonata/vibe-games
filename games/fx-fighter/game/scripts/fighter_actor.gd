extends Node3D
class_name FighterActor
## Next-Gen ZZZ-Fluid 60Hz True-3D Fighting Game Actor (v4.0) for 《格斗！Fx战士！》
## Complete Systems:
##   - Silky 60fps Smooth Variable-Speed Animations (19 Dedicated Clips incl. crouch_guard) + Crossfade Blending!
##   - Dynamic Movement Inertia Lean + Directional High/Mid/Low Hit Reaction + Spring-Damped Secondary Bone Overlap
##   - Real-Time Skeletal Bone Ribbon Trails on L_Hand / R_Hand / L_Foot / R_Foot (fist-to-ribbon lock!)
##   - True 3D Skinned Mesh Afterimage Ghosts on Dodge / Mebuki Leverage Rush / Super Burst
##   - 3-Stage Anticipation -> Active Impact -> Afterglow VFX Hooks + Exact Hitstop Freeze & Micro-Shake!

const StageLoader := preload("res://addons/fighting_stage_loader/stage_bundle_loader.gd")
const NPR_SHADER := preload("res://shaders/npr_cel_fighter.gdshader")
const OUTLINE_SHADER := preload("res://shaders/npr_outline.gdshader")
const BoneTrailCls := preload("res://scripts/bone_ribbon_trail.gd")
const GRAVITY: float = -18.5
const LOGIC_FPS: float = 60.0

enum State {
	IDLE,
	WALK,
	DODGE,
	JUMP,
	GUARD,
	GUARD_CRUSH,
	HITSTUN,
	WALL_SPLAT,
	KNOCKDOWN,
	WAKEUP_ROLL,
	THROW_LOCK,
	THROWN,
	KO,
	ATTACK,
	VICTORY,
	SHOWCASE,
}

var player_idx: int = 0
var char_id: String = "kurumi"
var char_cfg: Dictionary = {}
var display_name_override: String = ""
var boss_title: String = ""
var boss_aura_col: Color = Color.TRANSPARENT

# Full 3D Spatial Kinematics
var pos_x: float = 0.0
var pos_y: float = 0.0
var pos_z: float = 2.2
var vel: Vector3 = Vector3.ZERO
var _prev_vel: Vector3 = Vector3.ZERO
var yaw_rad: float = 0.0
var _prev_yaw: float = 0.0

# Combat vitals & Guard Gauge
var max_hp: float = 10000.0
var hp: float = 10000.0
var display_hp: float = 10000.0
var _trail_delay: float = 0.0
var gray_hp: float = 0.0
var max_guard: float = 100.0
var guard_hp: float = 100.0
var meter: float = 100.0
var passive_val: float = 0.0
var nanpin_debuff_timer: float = 0.0
var phase2_active: bool = false

# State machine, Mixup, Juggle & Feel
var state: State = State.IDLE
var state_frame: int = 1
var stun_frames: int = 0
var invuln_frames: int = 0
var dodge_frames: int = 0
var guard_press_frames: int = 99
var is_crouching_guard: bool = false
var just_dodge_checked: bool = false
var active_move_key: String = ""
var active_move: Dictionary = {}
var move_has_hit: bool = false
var move_hits_landed: Dictionary = {}
var move_vfx_fired: bool = false
var move_charge_fired: bool = false
var wall_splat_used_in_combo: bool = false
var juggle_count: int = 0
var combo_taken: int = 0
var combo_dmg_taken: float = 0.0
var hitflash_timer: float = 0.0
var _hitstop_shake_vec: Vector3 = Vector3.ZERO
var _hitstop_frozen: bool = false
var _mebuki_ghost_cd: int = 0
var _dodge_ghost_cd: int = 0

# Runtime Procedural Motion Juice (Inertia Lean + Hit-Direction Recoil + Spring Secondary Overlap)
var _lean_pitch: float = 0.0
var _lean_roll: float = 0.0
var _hit_react_pitch: float = 0.0
var _hit_react_roll: float = 0.0
var _impact_scale: Vector3 = Vector3.ONE
var _spring_pos: Vector2 = Vector2.ZERO
var _spring_vel: Vector2 = Vector2.ZERO
var _last_clip_played: String = ""
var _last_state_token: int = -1
var _walk_anim_dir: String = "walk"
var _walk_speed_scale: float = 1.0
var _hit_clip_override: String = "hit"
var _throw_partner: FighterActor = null
var _throw_move_cache: Dictionary = {}
var _throw_anchor_pos: Vector3 = Vector3.ZERO
var _throw_anchor_fwd: Vector3 = Vector3.RIGHT
var _throw_slam_fired: bool = false
var _kd_from_ground: bool = false
var _throw_exit_snap: bool = false

# Frame-Data Telemetry
var last_move_name: String = "-"
var last_startup: int = 0
var last_active: int = 0
var last_recovery: int = 0
var last_frame_adv: int = 0

# 3D Model, Skeleton, Blendshapes, Live Limb Trails & NPR Materials
var _model_root: Node3D
var _skeleton: Skeleton3D
var _anim_player: AnimationPlayer
var _cel_mats: Array[ShaderMaterial] = []
var _face_cel_mats: Array[ShaderMaterial] = []
var _face_meshes: Array[MeshInstance3D] = []
var _skinned_meshes: Array[MeshInstance3D] = []
var _face_atlas_tex: Texture2D = null
var _face_eye_idx: int = 0
var _face_mouth_idx: int = 0
var _vn_anim_base_rot: Dictionary = {}
var _vn_last_written_rot: Dictionary = {}
var _shadow_blob: MeshInstance3D
var _bone_ids: Dictionary = {}
var _secondary_bones: Array[int] = []
var _limb_trails: Dictionary = {}  # "L_Hand" | "R_Hand" | "L_Foot" | "R_Foot" -> BoneRibbonTrail


func get_pos_3d() -> Vector3:
	return Vector3(pos_x, pos_y, pos_z)


func get_fwd_3d() -> Vector3:
	return Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad)).normalized()


func get_bone_world_pos(bone_name: String, fallback_offset: Vector3 = Vector3(0.0, 1.0, 0.0)) -> Vector3:
	if _skeleton != null and _bone_ids.has(bone_name):
		var bid: int = int(_bone_ids[bone_name])
		if bid >= 0 and bid < _skeleton.get_bone_count():
			return _skeleton.global_transform * _skeleton.get_bone_global_pose(bid).origin
	return get_pos_3d() + fallback_offset


func capture_posed_mesh_snapshots() -> Array[Dictionary]:
	"""Snapshot current deformed 3D character meshes for authentic ZZZ Mesh Afterimage Ghosts!"""
	var out: Array[Dictionary] = []
	for mi in _skinned_meshes:
		if not is_instance_valid(mi) or mi.mesh == null:
			continue
		var baked: Mesh = null
		if mi.has_method("bake_mesh_from_current_skeleton_pose"):
			baked = mi.bake_mesh_from_current_skeleton_pose()
		if baked == null:
			baked = mi.mesh
		out.append({"mesh": baked, "transform": mi.global_transform})
	return out


func setup(p_idx: int, cid: String, stage_cfg: Dictionary, hp_mult: float = 1.0, b_name: String = "", b_title: String = "", b_aura: Color = Color.TRANSPARENT) -> void:
	player_idx = p_idx
	char_id = cid
	char_cfg = FighterData.get_char(cid)
	max_hp = float(char_cfg["max_hp"]) * hp_mult
	max_guard = float(char_cfg.get("guard_max", 100.0))
	display_name_override = b_name if b_name != "" else str(char_cfg["name"])
	boss_title = b_title
	boss_aura_col = b_aura

	_shadow_blob = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.44
	disc.bottom_radius = 0.44
	disc.height = 0.01
	_shadow_blob.mesh = disc
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.04, 0.04, 0.08, 0.24)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_blob.material_override = smat
	add_child(_shadow_blob)

	var glb_path := ProjectSettings.globalize_path("res://../fighters").path_join(cid).path_join("model.glb")
	var doc := GLTFDocument.new()
	var gltf_state := GLTFState.new()
	if doc.append_from_file(glb_path, gltf_state) == OK:
		_model_root = doc.generate_scene(gltf_state)
		add_child(_model_root)
		_anim_player = _find_anim_player(_model_root)
		_skeleton = _find_skeleton(_model_root)
		_cache_skeleton_bones()
		_setup_limb_trails()
		_apply_npr_cel(_model_root, stage_cfg)
		StageLoader.assign_fighter_render_layer(_model_root)
	_shadow_blob.layers = StageLoader.LAYER_STAGE
	process_priority = 100

	reset_for_round(Vector3(-1.4, 0.0, 1.4) if p_idx == 0 else Vector3(1.4, 0.0, -1.4), Vector3(1.4, 0.0, -1.4) if p_idx == 0 else Vector3(-1.4, 0.0, 1.4))


func _cache_skeleton_bones() -> void:
	_bone_ids.clear()
	_secondary_bones.clear()
	if _skeleton == null:
		return
	var targets := [
		"Hip", "Waist", "Spine01", "Spine02", "NeckTwist01", "NeckTwist02", "Head",
		"L_Clavicle", "R_Clavicle", "L_Upperarm", "R_Upperarm", "L_Forearm", "R_Forearm",
		"L_Hand", "R_Hand", "L_Foot", "R_Foot"
	]
	for bn in targets:
		var idx := _skeleton.find_bone(bn)
		if idx >= 0:
			_bone_ids[bn] = idx
	# Discover hair/ribbon/cloth/stole/head secondary bones for subtle spring-damped overlap!
	for i in range(_skeleton.get_bone_count()):
		var bname := _skeleton.get_bone_name(i).to_lower()
		if bname == "head" or "hair" in bname or "tail" in bname or "ribbon" in bname or "cape" in bname or "skirt" in bname or "stole" in bname or "scarf" in bname:
			_secondary_bones.append(i)


func _setup_limb_trails() -> void:
	for k in _limb_trails.keys():
		var tr: Node = _limb_trails[k]
		if is_instance_valid(tr):
			tr.queue_free()
	_limb_trails.clear()

	var brush_tex: Texture2D = null
	var tex_path := ProjectSettings.globalize_path("res://assets/vfx/vfx_slash_brush.png")
	if FileAccess.file_exists(tex_path):
		var img := Image.new()
		if img.load(tex_path) == OK:
			brush_tex = ImageTexture.create_from_image(img)

	var accent: Color = char_cfg.get("accent", Color(1.0, 0.45, 0.78))
	for bname in ["L_Hand", "R_Hand", "L_Foot", "R_Foot"]:
		var tr := BoneTrailCls.new()
		tr.name = "LimbTrail_" + bname
		add_child(tr)
		tr.setup(brush_tex, accent, Color(1.0, 0.98, 0.92))
		_limb_trails[bname] = tr


func activate_phase2(aura_col: Color = Color(1.0, 0.24, 0.46)) -> void:
	phase2_active = true
	boss_aura_col = aura_col
	guard_hp = max_guard
	meter = minf(300.0, meter + 120.0)
	for sm in _cel_mats:
		sm.set_shader_parameter("rim_color", aura_col)
		sm.set_shader_parameter("rim_intensity", 0.72)
		sm.set_shader_parameter("state_glow_color", aura_col)
		sm.set_shader_parameter("state_glow_strength", 0.62)


func trigger_impact_squash(sc: Vector3) -> void:
	_impact_scale = sc


func set_hitstop_freeze(frozen: bool) -> void:
	_hitstop_frozen = frozen
	if _anim_player != null:
		_anim_player.speed_scale = 0.0 if frozen else (_walk_speed_scale if state == State.WALK else 1.0)


func set_hitstop_vibration(active: bool, tick: int) -> void:
	if active:
		var side := 1.0 if (tick % 2 == 0) else -1.0
		_hitstop_shake_vec = Vector3(side * 0.032, 0.0, -side * 0.018)
	else:
		_hitstop_shake_vec = Vector3.ZERO
	_sync_transform()


func face_toward(target_pos: Vector3, snap: bool = false, rate: float = 14.0, dt: float = 0.016) -> void:
	var d := Vector3(target_pos.x - pos_x, 0.0, target_pos.z - pos_z)
	if d.length_squared() < 0.0004:
		return
	var desired := atan2(-d.z, d.x)
	if snap:
		yaw_rad = desired
	else:
		yaw_rad = lerp_angle(yaw_rad, desired, minf(1.0, rate * dt))


func reset_for_round(start_pos: Vector3, look_target: Vector3, keep_meter: bool = false) -> void:
	pos_x = start_pos.x
	pos_y = 0.0
	pos_z = start_pos.z
	vel = Vector3.ZERO
	_prev_vel = Vector3.ZERO
	face_toward(look_target, true)
	_prev_yaw = yaw_rad
	hp = max_hp
	display_hp = max_hp
	_trail_delay = 0.0
	gray_hp = 0.0
	guard_hp = max_guard
	if not keep_meter:
		meter = 100.0
	passive_val = 95.0 if char_id == "kurumi" else 0.0
	nanpin_debuff_timer = 0.0
	phase2_active = false
	state = State.IDLE
	state_frame = 1
	_walk_anim_dir = "walk"
	_walk_speed_scale = 1.0
	_hit_clip_override = "hit"
	_throw_partner = null
	_throw_move_cache = {}
	_throw_slam_fired = false
	_kd_from_ground = false
	_throw_exit_snap = false
	stun_frames = 0
	invuln_frames = 0
	dodge_frames = 0
	guard_press_frames = 99
	is_crouching_guard = false
	just_dodge_checked = false
	active_move_key = ""
	active_move = {}
	move_has_hit = false
	move_hits_landed.clear()
	move_vfx_fired = false
	move_charge_fired = false
	wall_splat_used_in_combo = false
	juggle_count = 0
	combo_taken = 0
	combo_dmg_taken = 0.0
	hitflash_timer = 0.0
	_hitstop_shake_vec = Vector3.ZERO
	_hitstop_frozen = false
	_lean_pitch = 0.0
	_lean_roll = 0.0
	_hit_react_pitch = 0.0
	_hit_react_roll = 0.0
	_impact_scale = Vector3.ONE
	_spring_pos = Vector2.ZERO
	_spring_vel = Vector2.ZERO
	_last_clip_played = ""
	_last_state_token = -1
	_vn_cur_pitch = 0.0
	_vn_cur_yaw = 0.0
	_vn_cur_roll = 0.0
	_vn_cur_spine = 0.0
	_vn_cur_shrug = 0.0
	_vn_cur_gest = 0.0
	_vn_cur_gest_sway = 0.0
	_vn_last_written_rot.clear()
	_vn_anim_base_rot.clear()
	_set_face_atlas_expr(0, 0, 1.0, 1.0)
	var is_dark_mat := (char_id == "yasuko" or char_id == "mochiko")
	for sm in _cel_mats:
		sm.set_shader_parameter("lit_brightness", 0.98 if is_dark_mat else 1.0)
		sm.set_shader_parameter("rim_intensity", 0.22 if is_dark_mat else 0.30)
	for tr in _limb_trails.values():
		if is_instance_valid(tr):
			tr.clear_trail()
	if _anim_player != null:
		_anim_player.speed_scale = 1.0
	_sync_transform()
	_play_anim_smooth("idle", true, 0.0, true)


func is_alive() -> bool:
	return hp > 0.0 and state != State.KO


func can_act() -> bool:
	return state == State.IDLE or state == State.WALK


func can_nanpin_cancel() -> bool:
	return false


func is_throw_startup_window() -> bool:
	return state == State.ATTACK and bool(active_move.get("is_throw", false)) and state_frame <= 10


func get_passive_label() -> String:
	var p2_tag := " [二阶段狂暴!]" if phase2_active else ""
	match char_id:
		"kurumi":
			var tag := " ★狂化!" if passive_val >= 140.0 else ""
			return "BPM %d%s%s" % [int(passive_val), tag, p2_tag]
		"mochiko":
			return "布林带 %d/3%s" % [int(passive_val), p2_tag]
		"mebuki":
			return "连环杠杆 Lv.%d%s" % [int(passive_val), p2_tag]
		_:
			return "流量陷阱 %d PV%s" % [int(passive_val), p2_tag]


func get_damage_mult() -> float:
	var m := 1.0
	if char_id == "kurumi" and passive_val >= 140.0:
		m = 1.25
	elif char_id == "mochiko" and passive_val >= 1.0:
		m = 1.0 + 0.09 * minf(3.0, passive_val)
	elif char_id == "mebuki" and passive_val >= 1.0:
		m = 1.0 + 0.11 * minf(3.0, passive_val)
	elif char_id == "yasuko" and passive_val >= 30.0:
		m = 1.14
	if phase2_active:
		m *= 1.15
	return m


func _get_speed_mult(vfx: VfxManager) -> float:
	var m := 1.08 if phase2_active else 1.0
	if char_id == "mebuki" and passive_val >= 1.0:
		m *= 1.0 + 0.07 * minf(3.0, passive_val)
	if vfx != null and vfx.is_inside_enemy_bollinger_zone(player_idx, get_pos_3d()):
		m *= 0.70  # Mochiko 3D Bollinger Band Slow Zone!
	return m


func _can_gatling_to(next_key: String) -> bool:
	if state != State.ATTACK or not move_has_hit:
		return false
	var list: Array = active_move.get("cancel_to", [])
	return next_key in list


func start_move(move_key: String, opponent: FighterActor) -> bool:
	var moves: Dictionary = char_cfg["moves"]
	if not moves.has(move_key):
		return false
	var mv: Dictionary = moves[move_key]
	var cost := float(mv.get("meter_cost", 0.0))
	if meter < cost:
		return false
	meter = maxf(0.0, meter - cost)
	face_toward(opponent.get_pos_3d(), true)
	state = State.ATTACK
	state_frame = 1
	active_move_key = move_key
	active_move = mv
	move_has_hit = false
	move_hits_landed.clear()
	move_vfx_fired = false
	move_charge_fired = false
	invuln_frames = int(mv.get("invuln_frames", 0))
	last_move_name = str(mv.get("name", move_key))
	last_startup = int(mv.get("startup", 6))
	last_active = int(mv.get("active", 5))
	last_recovery = int(mv.get("recovery", 12))
	var dash_spd := float(mv.get("dash_spd", 0.0)) * (1.12 if phase2_active else 1.0)
	if char_id == "mebuki" and passive_val >= 1.0:
		dash_spd *= (1.0 + 0.06 * minf(3.0, passive_val))
	var fwd := get_fwd_3d()
	vel.x = fwd.x * dash_spd
	vel.z = fwd.z * dash_spd
	_last_state_token = -1  # Force crisp attack animation restart on gatling cancel!
	return true


func start_dodge(move_vec: Vector3, opponent: FighterActor, vfx: VfxManager) -> bool:
	if not can_act() or pos_y > 0.05:
		return false
	var d := Vector3(move_vec.x, 0.0, move_vec.z)
	if d.length_squared() < 0.05:
		var to_opp := (opponent.get_pos_3d() - get_pos_3d())
		to_opp.y = 0.0
		if to_opp.length_squared() < 0.01:
			to_opp = Vector3.FORWARD
		d = to_opp.normalized().cross(Vector3.UP)
	d = d.normalized()
	state = State.DODGE
	state_frame = 1
	dodge_frames = 14
	invuln_frames = 11
	just_dodge_checked = false
	_dodge_ghost_cd = 0
	var spd := float(char_cfg.get("dodge_speed", 7.8)) * _get_speed_mult(vfx)
	vel.x = d.x * spd
	vel.z = d.z * spd
	if vfx != null:
		vfx.spawn_dodge_trail(get_pos_3d(), char_cfg["accent"])
		vfx.spawn_mesh_afterimage(capture_posed_mesh_snapshots(), char_cfg["accent"], 0.28)
		vfx.spawn_dust(get_pos_3d())
	return true


func trigger_nanpin_cancel(vfx: VfxManager) -> bool:
	if not can_nanpin_cancel():
		return false
	meter = maxf(0.0, meter - 100.0)
	nanpin_debuff_timer = 4.0
	var risk := minf(300.0, maxf(0.0, hp - 100.0))
	hp -= risk
	gray_hp = minf(max_hp * 0.25, gray_hp + risk)
	if char_id == "kurumi":
		passive_val = minf(190.0, passive_val + 30.0)
	elif char_id == "mebuki":
		passive_val = minf(3.0, passive_val + 1.0)
	state = State.IDLE
	state_frame = 1
	active_move_key = ""
	active_move = {}
	move_has_hit = false
	move_hits_landed.clear()
	var fwd := get_fwd_3d()
	vel.x = fwd.x * 2.5
	vel.z = fwd.z * 2.5
	if vfx != null:
		vfx.spawn_nanpin_flash(get_pos_3d())
		vfx.spawn_mesh_afterimage(capture_posed_mesh_snapshots(), Color(1.0, 0.84, 0.24), 0.34)
	return true


func start_paired_throw(defender: FighterActor, move: Dictionary) -> void:
	"""Launch synchronized 50F two-character Judo Ippon Seoi-Nage throw with full invulnerability frames!"""
	var to_def := Vector3(defender.pos_x - pos_x, 0.0, defender.pos_z - pos_z)
	if to_def.length_squared() > 0.001:
		yaw_rad = atan2(-to_def.z, to_def.x)
	var fwd := get_fwd_3d()
	_throw_anchor_pos = Vector3(pos_x, 0.0, pos_z)
	_throw_anchor_fwd = fwd
	_throw_partner = defender
	_throw_move_cache = move.duplicate()
	_throw_slam_fired = false

	state = State.THROW_LOCK
	state_frame = 1
	invuln_frames = 54  # Full i-frames during paired throw transition -> ZERO clipping or interruption!
	vel = Vector3.ZERO
	pos_y = 0.0
	active_move_key = "throw"
	active_move = move
	move_has_hit = true
	_last_state_token = -1

	# Lock defender into synchronized 50F thrown_paired animation facing attacker
	var d_pos := _throw_anchor_pos + fwd * 0.78
	var c_res := StageBuilder.constrain_xz(Vector2(d_pos.x, d_pos.z))
	var c_pos: Vector2 = c_res["pos"]
	defender.pos_x = c_pos.x
	defender.pos_z = c_pos.y
	defender.pos_y = 0.0
	defender.vel = Vector3.ZERO
	defender.yaw_rad = wrapf(yaw_rad + PI, -PI, PI)
	defender.state = State.THROWN
	defender.state_frame = 1
	defender.stun_frames = 50
	defender.invuln_frames = 54
	defender._throw_partner = self
	defender._last_state_token = -1
	defender._sync_transform()
	_sync_transform()


func _update_paired_throw_step(on_event: Callable) -> void:
	vel = Vector3.ZERO
	pos_y = 0.0
	state_frame += 1
	# Synchronize defender smoothly until slam frame 33, then release into constrained floor landing spot!
	if _throw_partner != null and is_instance_valid(_throw_partner):
		if state_frame == 33 and not _throw_slam_fired:
			_throw_slam_fired = true
			var slam_raw := _throw_anchor_pos - _throw_anchor_fwd * 0.96
			var c_res := StageBuilder.constrain_xz(Vector2(slam_raw.x, slam_raw.z))
			var sp: Vector2 = c_res["pos"]
			if on_event.is_valid():
				on_event.call(self, "throw_slam", Vector3(sp.x, 0.12, sp.y))
		if state_frame >= 50:
			# Match world Hip position seamlessly: td_slam ends at (A + 0.78F - 1.78F = A - 1.00F);
			# ko_flat has Hip offset -0.55m in defender local +X (+0.55F), so root at A - 1.55F places Hip at A - 1.00F (ZERO shift!)
			var land_raw := _throw_anchor_pos - _throw_anchor_fwd * 1.55
			var c_res2 := StageBuilder.constrain_xz(Vector2(land_raw.x, land_raw.z))
			var lp: Vector2 = c_res2["pos"]
			_throw_partner.pos_x = lp.x
			_throw_partner.pos_z = lp.y
			_throw_partner.pos_y = 0.0
			_throw_partner.vel = Vector3.ZERO
			_throw_partner._throw_partner = null
			_throw_partner._kd_from_ground = true  # Already lying flat on ground -> seek ko straight to grounded pose (ZERO standing-up pop!)
			if _throw_partner.hp <= 0.0:
				_throw_partner.state = State.KO
				_throw_partner.state_frame = 1
			else:
				_throw_partner.state = State.KNOCKDOWN
				_throw_partner.stun_frames = 18
				_throw_partner.invuln_frames = 20  # Wakeup protection so downed opponent cannot be immediately re-thrown
				_throw_partner.state_frame = 1
			_throw_partner._last_state_token = -1
			_throw_partner._sync_transform()
			# Seamless 180deg coordinate handoff: tp_rise ends with Hip=+172deg, root snaps +180deg -> idle Hip=-18deg with 0.0s blend (ZERO spin!)
			face_toward(_throw_partner.get_pos_3d(), true)
			_throw_partner = null
			_throw_exit_snap = true
			state = State.IDLE
			state_frame = 1
			active_move_key = ""
			active_move = {}
			_last_state_token = -1
	elif state_frame >= 50:
		state = State.IDLE
		state_frame = 1
		active_move_key = ""
		active_move = {}
		_last_state_token = -1


# Apply slam damage & stats at frame 33 WITHOUT resetting state, yaw, velocity, or re-triggering thrown_paired!
func apply_paired_throw_slam_damage(move: Dictionary, attacker: FighterActor) -> Dictionary:
	var base_dmg := float(move.get("damage", 1100.0)) * attacker.get_damage_mult()
	combo_taken += 1
	var scaling := maxf(0.35, 1.0 - float(combo_taken - 1) * 0.09)
	var hp_ratio := hp / max_hp
	var guts := 0.78 if hp_ratio < 0.15 else (0.85 if hp_ratio < 0.30 else (0.92 if hp_ratio < 0.50 else 1.0))
	var risk_mult := 1.20 if nanpin_debuff_timer > 0.0 else 1.0
	var final_dmg := base_dmg * scaling * guts * risk_mult
	gray_hp = minf(max_hp * 0.25, gray_hp + final_dmg * 0.35)
	hp = maxf(0.0, hp - final_dmg)
	_trail_delay = 0.32
	combo_dmg_taken += final_dmg
	meter = minf(300.0, meter + 18.0)
	hitflash_timer = 0.095
	if char_id == "kurumi":
		passive_val = minf(190.0, passive_val + 20.0)
	if attacker.char_id == "mochiko":
		attacker.passive_val = minf(3.0, attacker.passive_val + 1.0)
	elif attacker.char_id == "mebuki":
		attacker.passive_val = minf(3.0, attacker.passive_val + 1.0)
	elif attacker.char_id == "yasuko":
		attacker.passive_val = minf(100.0, attacker.passive_val + 20.0)
	return {"damage": final_dmg, "ko": hp <= 0.0}


func _consume_in(input: Dictionary, key: String) -> bool:
	if not bool(input.get(key, false)):
		return false
	var buf = input.get("buffer_ref")
	if buf != null and buf.has_method("consume"):
		return buf.consume(key)
	return true


func step_logic(input: Dictionary, opponent: FighterActor, vfx: VfxManager, on_attack_check: Callable, on_super_flash: Callable, on_event: Callable = Callable()) -> void:
	var dt := 1.0 / LOGIC_FPS
	if state == State.SHOWCASE:
		state = State.IDLE
		state_frame = 1
		_last_state_token = -1
	if invuln_frames > 0:
		invuln_frames -= 1
	if nanpin_debuff_timer > 0.0:
		nanpin_debuff_timer = maxf(0.0, nanpin_debuff_timer - dt)
	if hitflash_timer > 0.0:
		hitflash_timer = maxf(0.0, hitflash_timer - dt)

	if _trail_delay > 0.0:
		_trail_delay = maxf(0.0, _trail_delay - dt)
	elif display_hp > hp:
		display_hp = maxf(hp, display_hp - max_hp * 0.42 * dt)
	else:
		display_hp = hp

	if char_id == "kurumi" and passive_val > 95.0:
		passive_val = maxf(95.0, passive_val - dt * 3.5)
	if state in [State.IDLE, State.WALK] and guard_hp < max_guard:
		guard_hp = minf(max_guard, guard_hp + 14.0 * dt)

	# True 3D Mesh Afterimage Ghosts during Mebuki Leverage speed rush, Dodge, and Super burst!
	if vfx != null:
		if char_id == "mebuki" and passive_val >= 1.0 and state in [State.WALK, State.DODGE, State.ATTACK] and Vector2(vel.x, vel.z).length() > 3.0:
			_mebuki_ghost_cd -= 1
			if _mebuki_ghost_cd <= 0:
				_mebuki_ghost_cd = 6
				vfx.spawn_mesh_afterimage(capture_posed_mesh_snapshots(), char_cfg["accent"], 0.24)
		elif state in [State.DODGE, State.WAKEUP_ROLL] and dodge_frames > 3:
			_dodge_ghost_cd -= 1
			if _dodge_ghost_cd <= 0:
				_dodge_ghost_cd = 5
				vfx.spawn_mesh_afterimage(capture_posed_mesh_snapshots(), char_cfg["accent"], 0.22)
		elif state == State.ATTACK and active_move_key == "super" and state_frame in [3, 6, 9, 12, 16, 20]:
			vfx.spawn_mesh_afterimage(capture_posed_mesh_snapshots(), char_cfg["accent"], 0.42)

	var move_vec: Vector3 = input.get("move_vec", Vector3.ZERO)
	var want_guard: bool = bool(input.get("guard", false))
	var want_crouch_guard: bool = bool(input.get("crouch_guard", false))
	if want_guard:
		guard_press_frames = mini(999, guard_press_frames + 1)
		is_crouching_guard = want_crouch_guard
	else:
		guard_press_frames = 0
		is_crouching_guard = false

	# 1. Nanpin Roman Cancel
	if bool(input.get("nanpin", false)) and can_nanpin_cancel():
		if _consume_in(input, "nanpin"):
			trigger_nanpin_cancel(vfx)
			if on_event.is_valid():
				on_event.call(self, "nanpin", get_pos_3d())
			return

	# 2. Wakeup Quick Roll out of Knockdown
	if state == State.KNOCKDOWN and pos_y <= 0.01 and stun_frames <= 18 and bool(input.get("dodge", false)):
		if _consume_in(input, "dodge"):
			state = State.WAKEUP_ROLL
			state_frame = 1
			dodge_frames = 14
			invuln_frames = 14
			combo_taken = 0
			combo_dmg_taken = 0.0
			juggle_count = 0
			wall_splat_used_in_combo = false
			var rdir := Vector3(move_vec.x, 0.0, move_vec.z)
			if rdir.length_squared() < 0.05:
				rdir = (get_pos_3d() - opponent.get_pos_3d())
				rdir.y = 0.0
			rdir = rdir.normalized() if rdir.length_squared() > 0.01 else Vector3.RIGHT
			vel.x = rdir.x * 6.8
			vel.z = rdir.z * 6.8
			if vfx != null:
				vfx.spawn_dodge_trail(get_pos_3d(), Color(0.35, 0.94, 1.0))
				vfx.spawn_mesh_afterimage(capture_posed_mesh_snapshots(), Color(0.35, 0.94, 1.0), 0.26)
			if on_event.is_valid():
				on_event.call(self, "wakeup_roll", get_pos_3d())
			return

	# 3. Actionable or Gatling-Cancelable Combat Inputs (with High/Low/Overhead!)
	if can_act() or (state == State.ATTACK and move_has_hit):
		if bool(input.get("super", false)) and (can_act() or _can_gatling_to("super")) and meter >= 150.0:
			if _consume_in(input, "super") and start_move("super", opponent):
				on_super_flash.call(self, str(active_move["name"]))
				return
		elif bool(input.get("special", false)) and (can_act() or _can_gatling_to("special")):
			if _consume_in(input, "special") and start_move("special", opponent):
				return
		elif bool(input.get("throw", false)) and can_act():
			if _consume_in(input, "throw") and start_move("throw", opponent):
				if on_event.is_valid():
					on_event.call(self, "throw_start", get_pos_3d())
				return
		elif bool(input.get("dodge", false)) and can_act():
			if _consume_in(input, "dodge") and start_dodge(move_vec, opponent, vfx):
				if on_event.is_valid():
					on_event.call(self, "dodge", get_pos_3d())
				return
		elif bool(input.get("low_kick", false)) and (can_act() or _can_gatling_to("low_kick")):
			if _consume_in(input, "low_kick") and start_move("low_kick", opponent):
				return
		elif bool(input.get("overhead", false)) and (can_act() or _can_gatling_to("overhead")):
			if _consume_in(input, "overhead") and start_move("overhead", opponent):
				return
		elif bool(input.get("kick", false)) and (can_act() or _can_gatling_to("kick")):
			if _consume_in(input, "kick") and start_move("kick", opponent):
				return
		elif bool(input.get("punch", false)):
			if _can_gatling_to("punch2"):
				if _consume_in(input, "punch") and start_move("punch2", opponent):
					return
			elif can_act():
				if _consume_in(input, "punch") and start_move("punch", opponent):
					return

	match state:
		State.KO:
			vel.x = lerpf(vel.x, 0.0, dt * 6.0)
			vel.z = lerpf(vel.z, 0.0, dt * 6.0)
			state_frame += 1
		State.VICTORY:
			vel.x = 0.0
			vel.z = 0.0
			face_toward(opponent.get_pos_3d(), false, 6.0, dt)
			state_frame += 1
		State.THROW_LOCK:
			_update_paired_throw_step(on_event)
		State.THROWN:
			vel = Vector3.ZERO
			pos_y = 0.0
			state_frame += 1
			if stun_frames > 0:
				stun_frames -= 1
			if _throw_partner == null and stun_frames <= 0:
				state = State.KNOCKDOWN
				stun_frames = 16
				state_frame = 1
		State.HITSTUN:
			vel.x = lerpf(vel.x, 0.0, dt * 7.5)
			vel.z = lerpf(vel.z, 0.0, dt * 7.5)
			stun_frames -= 1
			state_frame += 1
			if stun_frames <= 0 and pos_y <= 0.001:
				state = State.IDLE
				state_frame = 1
				combo_taken = 0
				combo_dmg_taken = 0.0
				juggle_count = 0
				wall_splat_used_in_combo = false
		State.GUARD_CRUSH:
			vel.x = lerpf(vel.x, 0.0, dt * 7.0)
			vel.z = lerpf(vel.z, 0.0, dt * 7.0)
			stun_frames -= 1
			state_frame += 1
			if stun_frames <= 0:
				guard_hp = max_guard * 0.65
				state = State.IDLE
				state_frame = 1
		State.WALL_SPLAT:
			vel.x = lerpf(vel.x, 0.0, dt * 9.0)
			vel.z = lerpf(vel.z, 0.0, dt * 9.0)
			stun_frames -= 1
			state_frame += 1
			if stun_frames <= 0 and pos_y <= 0.001:
				state = State.KNOCKDOWN
				stun_frames = 22
				state_frame = 1
		State.KNOCKDOWN:
			vel.x = lerpf(vel.x, 0.0, dt * 5.0)
			vel.z = lerpf(vel.z, 0.0, dt * 5.0)
			stun_frames -= 1
			state_frame += 1
			if stun_frames <= 0 and pos_y <= 0.001:
				state = State.IDLE
				state_frame = 1
				invuln_frames = 16
				combo_taken = 0
				combo_dmg_taken = 0.0
				juggle_count = 0
				wall_splat_used_in_combo = false
		State.GUARD:
			vel.x = lerpf(vel.x, 0.0, dt * 10.0)
			vel.z = lerpf(vel.z, 0.0, dt * 10.0)
			face_toward(opponent.get_pos_3d(), false, 16.0, dt)
			state_frame += 1
			if stun_frames > 0:
				stun_frames -= 1
			elif not want_guard:
				state = State.IDLE
				state_frame = 1
		State.DODGE, State.WAKEUP_ROLL:
			vel.x = lerpf(vel.x, 0.0, dt * 6.5)
			vel.z = lerpf(vel.z, 0.0, dt * 6.5)
			face_toward(opponent.get_pos_3d(), false, 16.0, dt)
			if state == State.DODGE and not just_dodge_checked and invuln_frames > 2 and opponent.state == State.ATTACK:
				var os := int(opponent.active_move.get("startup", 6))
				var oa := int(opponent.active_move.get("active", 5))
				if opponent.state_frame >= os - 1 and opponent.state_frame <= os + oa:
					var dist_o := Vector2(pos_x - opponent.pos_x, pos_z - opponent.pos_z).length()
					if dist_o <= float(opponent.active_move.get("range_3d", 1.8)) + 0.55:
						just_dodge_checked = true
						meter = minf(300.0, meter + 25.0)
						if on_event.is_valid():
							on_event.call(self, "just_dodge", get_pos_3d())
			dodge_frames -= 1
			state_frame += 1
			if dodge_frames <= 0:
				state = State.IDLE
				state_frame = 1
		State.ATTACK:
			vel.x = lerpf(vel.x, 0.0, dt * 7.2)
			vel.z = lerpf(vel.z, 0.0, dt * 7.2)
			var s := int(active_move.get("startup", 6))
			var a := int(active_move.get("active", 5))
			var r := int(active_move.get("recovery", 12))
			if state_frame < s:
				face_toward(opponent.get_pos_3d(), false, 10.0, dt)
			# Stage 1 Anticipation Charge Gather Ring on Special / Super / Overhead!
			if state_frame == 2 and not move_charge_fired and vfx != null:
				var c_clip := str(active_move.get("clip", ""))
				if c_clip in ["special", "super", "overhead"]:
					move_charge_fired = true
					var gather_pos := get_bone_world_pos("R_Hand", Vector3(0.0, 1.0, 0.0))
					vfx.spawn_charge_gather(gather_pos, char_cfg["accent"], c_clip == "super")
					if c_clip == "special" and on_event.is_valid():
						on_event.call(self, "special_cast", get_pos_3d())

			if state_frame == s and not move_vfx_fired:
				move_vfx_fired = true
				var fwd := get_fwd_3d()
				var vfx_name := str(active_move.get("vfx", ""))
				var clip_name := str(active_move.get("clip", ""))
				if on_event.is_valid():
					var is_hv := clip_name in ["kick", "low_kick", "overhead", "special", "super", "punch2"]
					on_event.call(self, "swing_heavy" if is_hv else "swing_light", get_pos_3d())
				# Bespoke Curved Anime Crescent Blade Fan for kicks, mixups & specials!
				if vfx != null and clip_name in ["kick", "low_kick", "overhead", "special", "super", "punch2"]:
					vfx.spawn_limb_trail(get_pos_3d(), fwd, char_cfg["accent"], clip_name)

				if bool(active_move.get("projectile", false)):
					if vfx != null:
						var cast_pos := get_bone_world_pos("R_Hand", fwd * 0.65 + Vector3(0.0, 1.05, 0.0))
						vfx.spawn_bollinger_projectile(player_idx, cast_pos + fwd * 0.25, fwd, active_move)
						if bool(active_move.get("deploy_zone", false)):
							vfx.spawn_bollinger_zone(player_idx, get_pos_3d() + fwd * 1.45)
				elif vfx_name.begins_with("kurumi_") or vfx_name.begins_with("mebuki_") or vfx_name.begins_with("yasuko_") or vfx_name.begins_with("super_"):
					if vfx != null:
						vfx.spawn_signature_vfx(vfx_name, get_pos_3d(), fwd)
						if bool(active_move.get("deploy_trap", false)):
							var trap_mv: Dictionary = char_cfg["moves"].get("trap_blast", active_move)
							vfx.spawn_affiliate_trap(player_idx, get_pos_3d() + fwd * 1.15, trap_mv)
					if clip_name == "special" and char_id == "kurumi":
						vel.y = 4.6 if passive_val >= 140.0 else 4.0

			if not bool(active_move.get("projectile", false)):
				var hit_frames: Array = active_move.get("hit_frames", [])
				if hit_frames.size() > 0:
					for hi in range(hit_frames.size()):
						var hf := int(hit_frames[hi])
						if state_frame >= hf and state_frame < hf + 3 and not move_hits_landed.has(hi):
							var is_last := (hi == hit_frames.size() - 1)
							var sub_mv := active_move.duplicate()
							sub_mv["knockdown"] = bool(active_move.get("knockdown", false)) if is_last else false
							sub_mv["wall_splat"] = bool(active_move.get("wall_splat", false)) if is_last else false
							sub_mv["_hit_slot"] = hi
							on_attack_check.call(self, opponent, sub_mv)
				elif not move_has_hit and state_frame >= s and state_frame < s + a:
					on_attack_check.call(self, opponent, active_move)

			state_frame += 1
			if state_frame > s + a + r:
				state = State.IDLE
				state_frame = 1
				active_move_key = ""
				active_move = {}
				move_has_hit = false
				move_hits_landed.clear()
		State.JUMP:
			state_frame += 1
			if bool(input.get("punch", false)) or bool(input.get("kick", false)):
				var _c := _consume_in(input, "kick") or _consume_in(input, "punch")
				start_move("air_kick", opponent)
		State.IDLE, State.WALK:
			face_toward(opponent.get_pos_3d(), false, 12.0, dt)
			if want_guard:
				state = State.GUARD
				state_frame = 1
				vel.x = 0.0
				vel.z = 0.0
			elif bool(input.get("jump", false)) and _consume_in(input, "jump"):
				state = State.JUMP
				state_frame = 1
				vel.y = float(char_cfg["jump_vy"])
				vel.x = move_vec.x * float(char_cfg["walk_speed"]) * 0.85
				vel.z = move_vec.z * float(char_cfg["walk_speed"]) * 0.85
				if vfx != null:
					vfx.spawn_dust(get_pos_3d())
			elif move_vec.length_squared() > 0.04:
				state = State.WALK
				var fwd_l := get_fwd_3d()
				var right_l := Vector3(-fwd_l.z, 0.0, fwd_l.x)
				var dir_n := move_vec.normalized()
				var fwd_dot := dir_n.x * fwd_l.x + dir_n.z * fwd_l.z
				var side_dot := dir_n.x * right_l.x + dir_n.z * right_l.z
				# Authentic fighting-game directional speed scaling (Forward 1.0x | Lateral Strafe 0.85x | Guarded Backstep 0.78x)
				var dir_mult := 1.0
				if fwd_dot < -0.45:
					dir_mult = 0.78
				elif absf(side_dot) > absf(fwd_dot) * 1.12:
					dir_mult = 0.85
				var target_spd := float(char_cfg["walk_speed"]) * dir_mult * _get_speed_mult(vfx)
				var target_vx := move_vec.x * target_spd
				var target_vz := move_vec.z * target_spd
				# Crisp ground-traction acceleration (zero instant teleport, zero ice drift!)
				vel.x = lerpf(vel.x, target_vx, minf(1.0, dt * 16.0))
				vel.z = lerpf(vel.z, target_vz, minf(1.0, dt * 16.0))
				state_frame += 1
				if state_frame % 16 == 4 and on_event.is_valid():
					on_event.call(self, "footstep", get_pos_3d())
			else:
				state = State.IDLE
				# Crisp planted braking (stops solidly in ~3 frames without slippery coasting!)
				vel.x = lerpf(vel.x, 0.0, minf(1.0, dt * 22.0))
				vel.z = lerpf(vel.z, 0.0, minf(1.0, dt * 22.0))
				if Vector2(vel.x, vel.z).length_squared() < 0.02:
					vel.x = 0.0
					vel.z = 0.0
				state_frame += 1

	# True Convex Polygon Arena Containment + Wall Splat Bounce!
	var next_xz := Vector2(pos_x + vel.x * dt, pos_z + vel.z * dt)
	var c_res := StageBuilder.constrain_xz(next_xz)
	var clamped_xz: Vector2 = c_res["pos"]
	pos_x = clamped_xz.x
	pos_z = clamped_xz.y
	if bool(c_res["hit_wall"]) and not wall_splat_used_in_combo and state in [State.HITSTUN, State.KNOCKDOWN] and Vector2(vel.x, vel.z).length() > 3.2:
		wall_splat_used_in_combo = true
		state = State.WALL_SPLAT
		stun_frames = 30
		state_frame = 1
		var in_n: Vector2 = c_res["inward_normal"]
		vel = Vector3(in_n.x * 1.9, 2.5, in_n.y * 1.9)
		if on_event.is_valid():
			on_event.call(self, "wall_splat", get_pos_3d())

	# Dedicated Juggle Gravity Curve
	if pos_y > 0.0 or vel.y > 0.0:
		var eff_grav := GRAVITY
		if state in [State.HITSTUN, State.WALL_SPLAT] and juggle_count > 0:
			eff_grav = GRAVITY * (0.76 if juggle_count <= 4 else 1.48)
		vel.y += eff_grav * dt
		pos_y += vel.y * dt
		if pos_y <= 0.0:
			pos_y = 0.0
			vel.y = 0.0
			if on_event.is_valid():
				on_event.call(self, "land", get_pos_3d())
			elif vfx != null:
				vfx.spawn_dust(get_pos_3d())
			if state == State.JUMP:
				state = State.IDLE
				state_frame = 1
			elif state == State.HITSTUN and juggle_count > 0:
				state = State.KNOCKDOWN
				stun_frames = 24
				state_frame = 1

	if gray_hp > 0.0 and (state == State.IDLE or state == State.WALK):
		var rec := minf(gray_hp, 95.0 * dt)
		gray_hp -= rec
		hp = minf(max_hp, hp + rec * 0.65)

	_update_procedural_physics(dt)
	_sync_transform()
	_update_animation()
	_update_secondary_bone_spring(dt)
	_update_limb_trails(dt)
	_update_facial_expression()
	_update_hitflash()


func receive_hit(move: Dictionary, attacker: FighterActor, is_blocking: bool) -> Dictionary:
	var knock_dir := Vector3(pos_x - attacker.pos_x, 0.0, pos_z - attacker.pos_z)
	if knock_dir.length_squared() < 0.001:
		knock_dir = attacker.get_fwd_3d()
	knock_dir = knock_dir.normalized()

	var is_throw := bool(move.get("is_throw", false))
	var hit_level := str(move.get("hit_level", "mid"))
	var base_dmg := float(move.get("damage", 600.0)) * attacker.get_damage_mult()

	var mixup_opened := ""
	var effective_block := is_blocking and not is_throw
	if effective_block:
		if hit_level == "low" and not is_crouching_guard:
			effective_block = false
			mixup_opened = "LOW HIT! 下段破站防!"
		elif hit_level == "overhead" and is_crouching_guard:
			effective_block = false
			mixup_opened = "OVERHEAD! 中段破蹲防!"

	if effective_block:
		var is_just_guard := (guard_press_frames > 0 and guard_press_frames <= 5)
		_hit_react_pitch = -0.10
		if is_just_guard:
			state = State.GUARD
			stun_frames = maxi(4, int(move.get("blockstun", 12)) - 5)
			state_frame = 1
			guard_hp = minf(max_guard, guard_hp + 15.0)
			meter = minf(300.0, meter + 28.0)
			vel.x = knock_dir.x * 1.4
			vel.z = knock_dir.z * 1.4
			attacker.last_frame_adv = -8
			return {"blocked": true, "just_guard": true, "guard_crush": false, "damage": 0.0, "counter": false, "gray_burst": 0.0, "ko": false, "mixup": ""}

		var chip := float(move.get("chip", 50.0))
		hp = maxf(1.0, hp - chip)
		_trail_delay = 0.25
		var gdmg := float(move.get("guard_dmg", 16.0))
		guard_hp = maxf(0.0, guard_hp - gdmg)
		meter = minf(300.0, meter + 12.0)

		if guard_hp <= 0.0:
			state = State.GUARD_CRUSH
			stun_frames = 42
			state_frame = 1
			_hit_react_pitch = -0.32
			_hit_react_roll = 0.18
			vel.x = knock_dir.x * 3.8
			vel.z = knock_dir.z * 3.8
			attacker.last_frame_adv = +26
			return {"blocked": false, "just_guard": false, "guard_crush": true, "damage": chip, "counter": false, "gray_burst": 0.0, "ko": false, "mixup": ""}

		state = State.GUARD
		var bstun := int(move.get("blockstun", 12))
		stun_frames = bstun
		state_frame = 1
		var pb := float(move.get("pushback", 0.55)) * 3.8
		vel.x = knock_dir.x * pb
		vel.z = knock_dir.z * pb
		attacker.last_frame_adv = bstun - int(move.get("recovery", 12))
		return {"blocked": true, "just_guard": false, "guard_crush": false, "damage": chip, "counter": false, "gray_burst": 0.0, "ko": false, "mixup": ""}

	var is_counter := (not is_throw and state == State.ATTACK and not move_has_hit)
	combo_taken += 1
	var scaling := maxf(0.28, 1.0 - float(combo_taken - 1) * 0.09)
	if str(move.get("clip", "")) == "super":
		scaling = maxf(0.45, scaling)
	if is_counter:
		base_dmg *= 1.18
	if state == State.GUARD_CRUSH:
		base_dmg *= 1.25

	var hp_ratio := hp / max_hp
	var guts := 0.78 if hp_ratio < 0.15 else (0.85 if hp_ratio < 0.30 else (0.92 if hp_ratio < 0.50 else 1.0))
	var risk_mult := 1.20 if nanpin_debuff_timer > 0.0 else 1.0
	var final_dmg := base_dmg * scaling * guts * risk_mult

	var gray_burst := 0.0
	if (is_counter or str(move.get("clip", "")) == "super") and gray_hp > 10.0:
		gray_burst = minf(900.0, gray_hp * 0.60)
		gray_hp = maxf(0.0, gray_hp - gray_burst)
		final_dmg += gray_burst
	else:
		gray_hp = minf(max_hp * 0.25, gray_hp + final_dmg * 0.35)

	hp = maxf(0.0, hp - final_dmg)
	_trail_delay = 0.32
	combo_dmg_taken += final_dmg
	meter = minf(300.0, meter + 16.0)
	hitflash_timer = 0.085
	face_toward(attacker.get_pos_3d(), true)

	# Directional High/Mid/Low + Slap Interactive Hit Reaction!
	var mv_clip := str(move.get("clip", ""))
	if mv_clip == "punch":
		_hit_clip_override = "hit_slap_l"
		_hit_react_pitch = -0.14
		_hit_react_roll = -0.22
	elif mv_clip == "punch2":
		_hit_clip_override = "hit_slap_r"
		_hit_react_pitch = -0.14
		_hit_react_roll = 0.22
	else:
		_hit_clip_override = "hit"
		if hit_level == "low":
			_hit_react_pitch = 0.26  # Buckled forward from low sweep!
			_hit_react_roll = randf_range(-0.14, 0.14)
		elif hit_level == "overhead":
			_hit_react_pitch = 0.30  # Crushed downward!
			_hit_react_roll = 0.14
		else:
			_hit_react_pitch = -0.28 if is_counter else -0.18  # Snapped backward!
			_hit_react_roll = randf_range(-0.16, 0.16)

	if char_id == "kurumi":
		passive_val = minf(190.0, passive_val + 18.0)
	if attacker.char_id == "mochiko":
		attacker.passive_val = minf(3.0, attacker.passive_val + 1.0)
	elif attacker.char_id == "mebuki":
		attacker.passive_val = minf(3.0, attacker.passive_val + 1.0)
	elif attacker.char_id == "yasuko":
		attacker.passive_val = minf(100.0, attacker.passive_val + 18.0)

	if str(move.get("clip", "")) in ["special", "super"] and attacker.gray_hp > 0.0:
		var heal := attacker.gray_hp * 0.45
		attacker.gray_hp -= heal
		attacker.hp = minf(attacker.max_hp, attacker.hp + heal)

	var hstun := int(move.get("hitstun", 16))
	attacker.last_frame_adv = hstun - int(move.get("recovery", 12))

	var is_ko := (hp <= 0.0)
	var is_juggle_hit := (bool(move.get("juggle_launch", false)) or pos_y > 0.14 or state == State.WALL_SPLAT)
	_last_state_token = -1
	if is_ko:
		state = State.KO
		state_frame = 1
		vel = knock_dir * 4.4 + Vector3(0.0, 3.3, 0.0)
	elif is_throw:
		state = State.KNOCKDOWN
		stun_frames = 36
		state_frame = 1
		vel = knock_dir * 4.8 + Vector3(0.0, 3.0, 0.0)
	elif is_juggle_hit and not bool(move.get("knockdown", false)):
		juggle_count += 1
		state = State.HITSTUN
		stun_frames = maxi(hstun, 26)
		state_frame = 1
		var lift := maxf(2.4, 5.2 - float(juggle_count - 1) * 0.72)
		vel = knock_dir * float(move.get("pushback", 0.55)) * 2.8 + Vector3(0.0, lift, 0.0)
	elif bool(move.get("knockdown", false)):
		state = State.KNOCKDOWN
		stun_frames = 38
		state_frame = 1
		vel = knock_dir * float(move.get("pushback", 0.9)) * 4.5 + Vector3(0.0, 3.4, 0.0)
	else:
		state = State.HITSTUN
		stun_frames = hstun
		state_frame = 1
		vel = knock_dir * float(move.get("pushback", 0.55)) * 4.6

	return {
		"blocked": false, "just_guard": false, "guard_crush": false, "is_throw": is_throw,
		"damage": final_dmg, "counter": is_counter, "gray_burst": gray_burst, "ko": is_ko,
		"mixup": mixup_opened, "juggle": juggle_count > 0,
	}


func _update_procedural_physics(dt: float) -> void:
	# Smooth locomotion inertia lean + subtle acceleration anticipation & turn-lead!
	var fwd := get_fwd_3d()
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var fwd_v := vel.x * fwd.x + vel.z * fwd.z
	var side_v := vel.x * right.x + vel.z * right.z
	var target_pitch := 0.0
	var target_roll := 0.0
	if state in [State.WALK, State.DODGE, State.WAKEUP_ROLL]:
		var lean_lim := 0.095 if state == State.WALK else 0.15
		target_pitch = clampf(fwd_v * 0.019, -lean_lim, lean_lim)
		target_roll = clampf(-side_v * 0.022, -lean_lim, lean_lim)
	elif state == State.HITSTUN and juggle_count > 0 and pos_y > 0.15:
		target_pitch = -0.35

	_lean_pitch = lerpf(_lean_pitch, target_pitch, minf(1.0, dt * 10.5))
	_lean_roll = lerpf(_lean_roll, target_roll, minf(1.0, dt * 10.5))
	_hit_react_pitch = lerpf(_hit_react_pitch, 0.0, minf(1.0, dt * 12.0))
	_hit_react_roll = lerpf(_hit_react_roll, 0.0, minf(1.0, dt * 12.0))
	_impact_scale = _impact_scale.lerp(Vector3.ONE, minf(1.0, dt * 15.0))

	# 2. Second-order Spring-Damper driven by acceleration & turn rate for living torso/head inertia!
	var accel := (vel - _prev_vel) / maxf(0.008, dt)
	var yaw_delta := wrapf(yaw_rad - _prev_yaw, -PI, PI) / maxf(0.008, dt)
	var local_ax := clampf(accel.x * fwd.x + accel.z * fwd.z, -24.0, 24.0)
	var local_az := clampf(accel.x * right.x + accel.z * right.z + yaw_delta * 1.6, -24.0, 24.0)
	var force := Vector2(-local_ax * 0.013, -local_az * 0.013)
	var stiffness := 64.0
	var damping := 10.0
	_spring_vel += (force - _spring_pos * stiffness - _spring_vel * damping) * dt
	_spring_pos += _spring_vel * dt
	_spring_pos.x = clampf(_spring_pos.x, -0.22, 0.22)
	_spring_pos.y = clampf(_spring_pos.y, -0.22, 0.22)
	_prev_vel = vel
	_prev_yaw = yaw_rad


func _update_secondary_bone_spring(_dt: float) -> void:
	if _skeleton == null or state == State.SHOWCASE:
		return
	# Non-compounding procedural spine/neck/head follow-through during combat movement & sudden stops!
	var side_lead := clampf(-_lean_roll * 0.75, -0.10, 0.10)
	var bone_deltas := {
		"Spine02": Quaternion.from_euler(Vector3(_spring_pos.x * 0.22, side_lead * 0.55, _spring_pos.y * 0.20)),
		"NeckTwist01": Quaternion.from_euler(Vector3(_spring_pos.x * 0.18, side_lead * 0.45, _spring_pos.y * 0.18)),
		"Head": Quaternion.from_euler(Vector3(_spring_pos.x * 0.28, -side_lead * 0.35, _spring_pos.y * 0.25)),
	}
	for bname in bone_deltas.keys():
		if not _bone_ids.has(bname):
			continue
		var bid: int = int(_bone_ids[bname])
		if bid < 0 or bid >= _skeleton.get_bone_count():
			continue
		var cur_q := _skeleton.get_bone_pose_rotation(bid)
		var base_q: Quaternion
		if _vn_last_written_rot.has(bname) and cur_q.is_equal_approx(_vn_last_written_rot[bname]):
			base_q = _vn_anim_base_rot[bname]
		else:
			base_q = cur_q
			_vn_anim_base_rot[bname] = base_q
		var dq: Quaternion = bone_deltas[bname]
		var out_q := (base_q * dq).normalized()
		_skeleton.set_bone_pose_rotation(bid, out_q)
		_vn_last_written_rot[bname] = out_q


func _update_limb_trails(dt: float) -> void:
	if _limb_trails.is_empty():
		return
	var active_limbs: Array = []
	var trail_w := 0.14
	var trail_life := 0.16
	if state == State.ATTACK:
		var s := int(active_move.get("startup", 6))
		var a := int(active_move.get("active", 5))
		var clip_n := str(active_move.get("clip", "punch"))
		if state_frame >= maxi(1, s - 2) and state_frame <= s + a + 4:
			match clip_n:
				"punch":
					active_limbs = ["R_Hand"]
					trail_w = 0.13
				"punch2":
					active_limbs = ["L_Hand"]
					trail_w = 0.15
				"kick", "low_kick", "air_kick":
					active_limbs = ["R_Foot"]
					trail_w = 0.18
					trail_life = 0.20
				"overhead", "throw":
					active_limbs = ["R_Hand", "L_Hand"]
					trail_w = 0.17
					trail_life = 0.20
				"special":
					active_limbs = ["R_Hand", "R_Foot"] if char_id == "mebuki" else ["R_Hand", "L_Hand"]
					trail_w = 0.21
					trail_life = 0.24
				"super":
					active_limbs = ["R_Hand", "L_Hand", "R_Foot"]
					trail_w = 0.25
					trail_life = 0.28
				_:
					active_limbs = ["R_Hand"]

	var ref_up := Vector3.UP
	for bname_k in _limb_trails.keys():
		var bname: String = str(bname_k)
		var tr: BoneTrailCls = _limb_trails[bname]
		if not is_instance_valid(tr):
			continue
		var emit_now: bool = (bname in active_limbs)
		tr.set_emitting(emit_now, trail_w, trail_life)
		var bpos := get_bone_world_pos(bname, Vector3(0.0, 1.0, 0.0))
		tr.step_sample(bpos, ref_up, dt)


func _sync_transform() -> void:
	position = Vector3(pos_x, pos_y, pos_z)
	if _model_root:
		# Rotate into facing yaw, then apply dynamic locomotion inertia lean + directional hit recoil!
		var base_b := Basis(Vector3.UP, yaw_rad)
		var tilt_b := Basis(Vector3.FORWARD, _lean_pitch + _hit_react_pitch) * Basis(Vector3.RIGHT, _lean_roll + _hit_react_roll)
		_model_root.basis = base_b * tilt_b
		_model_root.scale = _impact_scale
		var crouch_y := -0.06 if (state == State.GUARD and is_crouching_guard and not (_anim_player != null and _anim_player.has_animation("crouch_guard"))) else 0.0
		_model_root.position = Vector3(_hitstop_shake_vec.x, crouch_y, _hitstop_shake_vec.z)
	if _shadow_blob:
		_shadow_blob.position = Vector3(0.0, -pos_y + 0.01, 0.0)
		var sc := clampf(1.0 - pos_y * 0.28, 0.45, 1.0)
		_shadow_blob.scale = Vector3(sc, 1.0, sc)


func _update_animation() -> void:
	var clip := "idle"
	var loop := true
	var blend_sec := 0.11
	match state:
		State.IDLE:
			clip = "idle"; loop = true; blend_sec = 0.16
		State.WALK:
			var wf := get_fwd_3d()
			var wr := Vector3(-wf.z, 0.0, wf.x)
			var hvel := Vector2(vel.x, vel.z)
			var hspd := hvel.length()
			if hspd > 0.15:
				var vx := vel.x / hspd
				var vz := vel.z / hspd
				var fdot := vx * wf.x + vz * wf.z
				var sdot := vx * wr.x + vz * wr.z
				# 4-Quadrant directional locomotion selector with hysteresis (prevents diagonal flickering!)
				var want_dir := _walk_anim_dir
				if fdot >= 0.48:
					want_dir = "walk"
				elif fdot <= -0.48:
					want_dir = "walk_back"
				elif sdot <= -0.48:
					want_dir = "strafe_left"
				elif sdot >= 0.48:
					want_dir = "strafe_right"
				elif absf(fdot) >= absf(sdot):
					want_dir = "walk" if fdot >= 0.0 else "walk_back"
				else:
					want_dir = "strafe_right" if sdot >= 0.0 else "strafe_left"
				_walk_anim_dir = want_dir
			clip = _walk_anim_dir
			if _anim_player != null and not _anim_player.has_animation(clip):
				clip = "walk"
			# Lock foot cadence 1:1 to real ground speed (ZERO ice-skating / foot-sliding!)
			var nat_spd := 2.68 if clip == "walk" else (2.08 if clip == "walk_back" else 2.24)
			_walk_speed_scale = clampf(hspd / nat_spd, 0.72, 1.42)
			loop = true; blend_sec = 0.15
		State.DODGE, State.WAKEUP_ROLL:
			clip = "dodge"; loop = false; blend_sec = 0.055
		State.JUMP:
			clip = "jump"; loop = false; blend_sec = 0.08
		State.GUARD:
			clip = "crouch_guard" if is_crouching_guard else "guard"
			loop = true; blend_sec = 0.11
		State.WALL_SPLAT:
			clip = "wall_splat"; loop = false; blend_sec = 0.05
		State.THROW_LOCK:
			clip = "throw_paired"; loop = false; blend_sec = 0.04
		State.THROWN:
			clip = "thrown_paired"; loop = false; blend_sec = 0.04
		State.HITSTUN:
			clip = _hit_clip_override if _hit_clip_override != "" else "hit"
			loop = false; blend_sec = 0.035
		State.GUARD_CRUSH:
			clip = "hit"; loop = false; blend_sec = 0.04
		State.KNOCKDOWN, State.KO:
			clip = "ko"; loop = false; blend_sec = 0.07
		State.VICTORY:
			clip = "victory"; loop = false; blend_sec = 0.20
		State.SHOWCASE:
			clip = "vn_pose" if (_anim_player != null and _anim_player.has_animation("vn_pose")) else "idle"
			loop = true; blend_sec = 0.24
		State.ATTACK:
			clip = str(active_move.get("clip", "punch"))
			loop = false; blend_sec = 0.045

	var token := int(state) * 100 + (1 if is_crouching_guard else 0)
	var force_restart := (token != _last_state_token) or (clip != _last_clip_played)
	if force_restart:
		var loco_clips := ["walk", "walk_back", "strafe_left", "strafe_right"]
		var phase_sync := (_last_clip_played in loco_clips) and (clip in loco_clips) and (_last_clip_played != clip)
		_last_state_token = token
		_play_anim_smooth(clip, loop, blend_sec, not phase_sync, phase_sync)
	elif _anim_player != null and not _hitstop_frozen:
		_anim_player.speed_scale = _walk_speed_scale if state == State.WALK else 1.0


func _play_anim_smooth(clip_name: String, loop: bool, blend_sec: float, restart: bool, phase_sync: bool = false) -> void:
	if _anim_player == null:
		return
	var pick := clip_name
	if not _anim_player.has_animation(pick):
		if clip_name == "crouch_guard":
			pick = "guard"
		elif clip_name in ["hit_slap_l", "hit_slap_r", "thrown_paired"]:
			pick = "hit"
		elif clip_name == "throw_paired":
			pick = "throw"
		else:
			pick = "punch" if clip_name in ["punch2", "throw", "overhead"] else ("kick" if clip_name in ["air_kick", "low_kick"] else ("walk" if clip_name == "dodge" else "hit"))
	if not _anim_player.has_animation(pick):
		return
	var prev_phase := 0.0
	if phase_sync and _anim_player.current_animation != "":
		var cur_len := _anim_player.current_animation_length
		if cur_len > 0.01:
			prev_phase = clampf(fposmod(_anim_player.current_animation_position, cur_len) / cur_len, 0.0, 0.999)
	var anim := _anim_player.get_animation(pick)
	anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	_last_clip_played = clip_name
	if restart or phase_sync or _anim_player.current_animation != pick:
		var use_blend := blend_sec
		if (pick == "ko" and _kd_from_ground) or (pick == "idle" and _throw_exit_snap):
			use_blend = 0.0
		_anim_player.play(pick, use_blend)
		if pick == "idle" and _throw_exit_snap:
			_throw_exit_snap = false
		if phase_sync and anim.length > 0.01:
			# Preserve foot stride phase when gliding between walk/strafe/backstep -> ZERO leg snap!
			_anim_player.seek(prev_phase * anim.length, false)
		elif not loop:
			if pick == "ko" and _kd_from_ground:
				_anim_player.seek(0.76, true)  # Stay flat on ground after paired throw (ZERO pop-up replay!)
				_kd_from_ground = false
			else:
				_anim_player.seek(0.0, true)
	_anim_player.speed_scale = 0.0 if _hitstop_frozen else (_walk_speed_scale if state == State.WALK else 1.0)


var _vn_act_t: float = 0.0
var _vn_blink_cd: float = 2.1
var _vn_blink_t: float = 0.0
var _vn_cur_pitch: float = 0.0
var _vn_cur_yaw: float = 0.0
var _vn_cur_roll: float = 0.0
var _vn_cur_spine: float = 0.0
var _vn_cur_shrug: float = 0.0
var _vn_cur_gest: float = 0.0
var _vn_cur_gest_sway: float = 0.0
var _vn_bs_weights: Dictionary = {}


func step_vn_acting(dt: float, is_speaker: bool, emotion: String, is_typing: bool, line_elapsed: float) -> void:
	## Live 3D Story Dialogue Acting (Dedicated FaceExprMat UV2 3x2 Hand-Drawn Atlas):
	## - Independent Upper-Face (eyes/brows/blush) & Lower-Face (mouth visemes) atlas swap
	## - Crisp anime syllable lip-sync while typing + natural periodic eye blinking
	## - Non-compounding skeletal Head/Neck/Spine micro-acting (nods, chin-up, recoil, attentive listen)
	var is_p2 := (player_idx != 0)
	_vn_act_t += dt

	# 1. Natural periodic anime eye blink (independent phase per character!)
	_vn_blink_cd -= dt
	if _vn_blink_cd <= 0.0:
		_vn_blink_t = 0.11
		_vn_blink_cd = 2.6 + fmod(absf(sin(_vn_act_t * 3.7 + (1.4 if is_p2 else 0.0))) * 2.2, 2.2)
	var is_blinking := false
	if _vn_blink_t > 0.0:
		_vn_blink_t = maxf(0.0, _vn_blink_t - dt)
		is_blinking = (_vn_blink_t > 0.01)

	# 2. Independent Eye & Mouth 3x2 Atlas Indices:
	#   0: neutral (original Tripo3D face; note Mebuki's cell 0 has open smile & cell 5 has closed smile!)
	#   1: happy   (^ ^ smiling eyes + rosy blush | joyful D-smile)
	#   2: angry   (V-brows + glare eyes | fierce shouting mouth)
	#   3: surprised (wide sparkling eyes | cute round O mouth)
	#   4: panic   (teary worried eyes + blush | wavy flustered mouth)
	#   5: talk_blink (clean closed blink eyes | open talking mouth; closed smile for Mebuki)
	var base_closed_mouth := 5 if char_id == "mebuki" else 0
	var base_open_mouth := 0 if char_id == "mebuki" else 5
	# Crisp 2-beat anime syllable cadence (~7.8Hz) while text is typing out
	var syl_open := is_typing and (sin(_vn_act_t * 24.5) > -0.15)
	var eye_idx := 0
	var mouth_idx := base_closed_mouth

	if is_speaker:
		match emotion:
			"happy":
				eye_idx = 1
				mouth_idx = (1 if syl_open else base_closed_mouth) if is_typing else 1
			"chin_up":
				eye_idx = 5 if is_blinking else 0
				mouth_idx = (1 if syl_open else base_closed_mouth) if is_typing else 0
			"angry":
				eye_idx = 5 if is_blinking else 2
				mouth_idx = (2 if syl_open else base_closed_mouth) if is_typing else 2
			"surprised":
				eye_idx = 3  # Wide open eyes, never blink during surprise!
				mouth_idx = (3 if syl_open else base_closed_mouth) if is_typing else 3
			"panic":
				eye_idx = 5 if is_blinking else 4
				mouth_idx = (4 if syl_open else base_closed_mouth) if is_typing else 4
			_:
				eye_idx = 5 if is_blinking else 0
				mouth_idx = (base_open_mouth if syl_open else base_closed_mouth) if is_typing else 0
	else:
		# Attentive listener reacts cleanly to speaker's emotion with natural periodic blinking!
		match emotion:
			"angry":
				eye_idx = 5 if is_blinking else 4
				mouth_idx = base_closed_mouth
			"happy":
				eye_idx = 5 if is_blinking else 0
				mouth_idx = 0
			"surprised", "panic":
				eye_idx = 5 if is_blinking else 3
				mouth_idx = base_closed_mouth
			_:
				eye_idx = 5 if is_blinking else 0
				mouth_idx = 0

	# Keep mesh blendshapes at 0.0 so geometry never pinches/distorts the crisp hand-drawn UV2 face art!
	for mi in _face_meshes:
		var bc := mi.get_blend_shape_count()
		for i in range(bc):
			if absf(mi.get_blend_shape_value(i)) > 0.001:
				mi.set_blend_shape_value(i, 0.0)

	_set_face_atlas_expr(eye_idx, mouth_idx, 1.0, 1.0)

	# 3. Full expressive upper-body VN acting: Waist + Spine02 + Clavicles + Free Gesturing Arm + Neck/Head!
	var t_pitch := 0.0
	var t_yaw := 0.0
	var t_roll := 0.0
	var t_spine := 0.0
	var t_shrug := 0.0
	var t_gest := 0.0
	var t_gest_sway := 0.0
	var react_pop := exp(-line_elapsed * 3.4)  # Crisp opening acting impulse when line starts!
	var phase_off := 1.75 if is_p2 else 0.0    # Independent non-synced breathing phase for P1 vs P2!

	if is_speaker:
		var talk_nod := sin(_vn_act_t * 5.8 + phase_off) * 0.052 if is_typing else sin(_vn_act_t * 1.8 + phase_off) * 0.022
		var talk_beat := sin(_vn_act_t * 5.2 + phase_off) * 0.11 if is_typing else sin(_vn_act_t * 1.5 + phase_off) * 0.04
		match emotion:
			"surprised":
				t_pitch = -0.16 - 0.06 * react_pop + talk_nod * 0.4
				t_roll = 0.09 * (1.0 if is_p2 else -1.0)
				t_spine = -0.10 - 0.05 * react_pop
				t_shrug = 0.14 + 0.08 * react_pop
				t_gest = 0.24 + 0.10 * react_pop
				t_gest_sway = 0.12
			"chin_up":
				t_pitch = -0.15 + sin(_vn_act_t * 2.1 + phase_off) * 0.025 + talk_nod * 0.35
				t_roll = -0.13 if is_p2 else 0.13
				t_yaw = 0.07 if is_p2 else -0.07
				t_spine = -0.08
				t_shrug = -0.05
				t_gest = 0.16 + talk_beat * 0.55
				t_gest_sway = -0.08
			"happy":
				t_pitch = -0.04 + sin(_vn_act_t * 4.4 + phase_off) * 0.065
				t_roll = (0.13 if is_p2 else -0.13) + sin(_vn_act_t * 2.3 + phase_off) * 0.045
				t_spine = -0.02 + sin(_vn_act_t * 4.4 + phase_off) * 0.035
				t_shrug = 0.07 + sin(_vn_act_t * 4.4 + phase_off) * 0.045
				t_gest = 0.20 + talk_beat * 0.85
				t_gest_sway = sin(_vn_act_t * 2.4 + phase_off) * 0.14
			"angry":
				t_pitch = 0.11 + 0.06 * react_pop + talk_nod * 1.0
				t_roll = (-0.06 if is_p2 else 0.06) + sin(_vn_act_t * 9.5) * 0.015 * react_pop
				t_spine = 0.12 + 0.05 * react_pop
				t_shrug = 0.08 + 0.05 * react_pop
				t_gest = 0.26 + 0.08 * react_pop + talk_beat * 0.70
				t_gest_sway = -0.10 + sin(_vn_act_t * 14.0) * 0.025 * react_pop
			"panic":
				t_pitch = -0.10 + sin(_vn_act_t * 8.5 + phase_off) * 0.038
				t_yaw = sin(_vn_act_t * 10.5) * 0.12 * maxf(0.35, react_pop)
				t_roll = sin(_vn_act_t * 7.0) * 0.075
				t_spine = -0.08 + sin(_vn_act_t * 7.0) * 0.025
				t_shrug = 0.15 + sin(_vn_act_t * 11.0) * 0.04
				t_gest = 0.18 + sin(_vn_act_t * 10.0) * 0.08
				t_gest_sway = sin(_vn_act_t * 9.0) * 0.10
			_:
				t_pitch = -0.02 + talk_nod + 0.04 * react_pop
				t_roll = (0.07 if is_p2 else -0.07) * sin(_vn_act_t * 1.25 + phase_off)
				t_spine = 0.03 + sin(_vn_act_t * 1.7 + phase_off) * 0.022
				t_shrug = sin(_vn_act_t * 1.7 + phase_off) * 0.03
				t_gest = 0.12 + talk_beat * 0.85
				t_gest_sway = sin(_vn_act_t * 1.9 + phase_off) * 0.09
	else:
		# Attentive living listener with independent breathing & subtle empathetic posture shifts!
		var listen_b := sin(_vn_act_t * 1.45 + phase_off)
		t_pitch = 0.02 + listen_b * 0.032 + (0.04 if emotion == "angry" else (-0.04 if emotion == "surprised" else 0.0))
		t_yaw = (-0.07 if is_p2 else 0.07) + sin(_vn_act_t * 0.85 + phase_off) * 0.03
		t_roll = (0.05 if is_p2 else -0.05) * sin(_vn_act_t * 1.05 + phase_off)
		t_spine = listen_b * 0.022 + (-0.03 if emotion in ["angry", "surprised"] else 0.0)
		t_shrug = listen_b * 0.025 + (0.05 if emotion in ["surprised", "panic"] else 0.0)
		t_gest = listen_b * 0.04
		t_gest_sway = sin(_vn_act_t * 0.95 + phase_off) * 0.04

	var sm_rate := minf(1.0, dt * 7.8)
	_vn_cur_pitch = clampf(lerpf(_vn_cur_pitch, t_pitch, sm_rate), -0.22, 0.20)
	_vn_cur_yaw = clampf(lerpf(_vn_cur_yaw, t_yaw, sm_rate), -0.24, 0.24)
	_vn_cur_roll = clampf(lerpf(_vn_cur_roll, t_roll, sm_rate), -0.20, 0.20)
	_vn_cur_spine = clampf(lerpf(_vn_cur_spine, t_spine, sm_rate), -0.16, 0.16)
	_vn_cur_shrug = clampf(lerpf(_vn_cur_shrug, t_shrug, sm_rate), -0.12, 0.22)
	_vn_cur_gest = clampf(lerpf(_vn_cur_gest, t_gest, sm_rate), -0.12, 0.34)
	_vn_cur_gest_sway = clampf(lerpf(_vn_cur_gest_sway, t_gest_sway, sm_rate), -0.20, 0.20)

	if _skeleton != null:
		# CRITICAL: NEVER compound onto get_bone_pose_rotation() across frames!
		var micro_bones := {
			"Waist": Quaternion.from_euler(Vector3(_vn_cur_spine * 0.45, _vn_cur_yaw * 0.18, _vn_cur_roll * 0.22)),
			"Spine02": Quaternion.from_euler(Vector3(_vn_cur_spine * 0.72, _vn_cur_yaw * 0.22, _vn_cur_roll * 0.28)),
			"NeckTwist01": Quaternion.from_euler(Vector3(_vn_cur_pitch * 0.42, _vn_cur_yaw * 0.40, _vn_cur_roll * 0.36)),
			"Head": Quaternion.from_euler(Vector3(_vn_cur_pitch * 0.65, _vn_cur_yaw * 0.65, _vn_cur_roll * 0.68)),
			"L_Clavicle": Quaternion.from_euler(Vector3(0.0, 0.0, _vn_cur_shrug * 0.55)),
			"R_Clavicle": Quaternion.from_euler(Vector3(0.0, 0.0, -_vn_cur_shrug * 0.55)),
		}
		# Per-character anatomically safe gesturing arm (NEVER pushes hip-anchored hands into torso/waist!):
		if char_id == "kurumi":
			# Kurumi: R hand anchored on hip -> animate FREE Left arm/forearm/hand expressively!
			micro_bones["L_Upperarm"] = Quaternion.from_euler(Vector3(-_vn_cur_gest * 0.55, _vn_cur_gest_sway * 0.35, _vn_cur_gest * 0.30))
			micro_bones["L_Forearm"] = Quaternion.from_euler(Vector3(-_vn_cur_gest * 0.75, 0.0, _vn_cur_gest_sway * 0.55))
			micro_bones["L_Hand"] = Quaternion.from_euler(Vector3(_vn_cur_gest * 0.40, _vn_cur_gest_sway * 0.60, 0.0))
		elif char_id == "mochiko":
			# Mochiko: R hand gracefully poised near chest -> subtle expressive R forearm/hand + relaxed L wrist!
			micro_bones["R_Forearm"] = Quaternion.from_euler(Vector3(-_vn_cur_gest * 0.52, _vn_cur_gest_sway * 0.38, 0.0))
			micro_bones["R_Hand"] = Quaternion.from_euler(Vector3(_vn_cur_gest * 0.35, _vn_cur_gest_sway * 0.50, 0.0))
			micro_bones["L_Hand"] = Quaternion.from_euler(Vector3(_vn_cur_gest * 0.22, -_vn_cur_gest_sway * 0.30, 0.0))
		elif char_id == "yasuko":
			# Yasuko: L hand on hip -> animate FREE Right arm/forearm/hand cheekily!
			micro_bones["R_Upperarm"] = Quaternion.from_euler(Vector3(-_vn_cur_gest * 0.55, -_vn_cur_gest_sway * 0.35, -_vn_cur_gest * 0.28))
			micro_bones["R_Forearm"] = Quaternion.from_euler(Vector3(-_vn_cur_gest * 0.70, 0.0, -_vn_cur_gest_sway * 0.50))
			micro_bones["R_Hand"] = Quaternion.from_euler(Vector3(_vn_cur_gest * 0.38, -_vn_cur_gest_sway * 0.55, 0.0))
		else:
			# Mebuki: Both hands anchored on hips -> lively Clavicle bounce + subtle outward elbow flair (keeps hands locked on hips!)
			micro_bones["L_Clavicle"] = Quaternion.from_euler(Vector3(-_vn_cur_gest * 0.22, 0.0, _vn_cur_shrug * 0.85))
			micro_bones["R_Clavicle"] = Quaternion.from_euler(Vector3(-_vn_cur_gest * 0.22, 0.0, -_vn_cur_shrug * 0.85))

		for bname in micro_bones.keys():
			if not _bone_ids.has(bname):
				continue
			var bid: int = int(_bone_ids[bname])
			var cur_q := _skeleton.get_bone_pose_rotation(bid)
			var base_q: Quaternion
			if _vn_last_written_rot.has(bname) and cur_q.is_equal_approx(_vn_last_written_rot[bname]):
				base_q = _vn_anim_base_rot[bname]
			else:
				base_q = cur_q
				_vn_anim_base_rot[bname] = base_q
			var dq: Quaternion = micro_bones[bname]
			var out_q := (base_q * dq).normalized()
			_skeleton.set_bone_pose_rotation(bid, out_q)
			_vn_last_written_rot[bname] = out_q

	# 4. Subtle speaker spotlight emphasis on NPR cel shader (gentle brightness separation without specular blowout)
	var is_dark_mat := (char_id == "yasuko" or char_id == "mochiko")
	var lit_b := (0.98 if is_dark_mat else 1.01) if is_speaker else 0.88
	var rim_i := ((0.26 if emotion in ["angry", "surprised"] else 0.20) if is_dark_mat else (0.38 if emotion in ["angry", "surprised"] else 0.30)) if is_speaker else 0.14
	for sm in _cel_mats:
		sm.set_shader_parameter("lit_brightness", lit_b)
		sm.set_shader_parameter("rim_intensity", rim_i)


func _load_face_atlas_texture(cid: String) -> Texture2D:
	var res_path := "res://assets/faces/face_atlas_%s.png" % cid
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.new()
		if img.load(abs_path) == OK:
			img.generate_mipmaps()
			return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(res_path):
		var loaded := load(res_path)
		if loaded is Texture2D:
			return loaded
	return null


func _init_face_atlas_rig() -> void:
	_face_atlas_tex = _load_face_atlas_texture(char_id)
	if _face_atlas_tex == null or _face_cel_mats.is_empty():
		return
	for sm in _face_cel_mats:
		sm.set_shader_parameter("face_atlas_enable", true)
		sm.set_shader_parameter("face_atlas_tex", _face_atlas_tex)
		sm.set_shader_parameter("face_eye_idx", 0)
		sm.set_shader_parameter("face_mouth_idx", 0)
		sm.set_shader_parameter("face_eye_blend", 1.0)
		sm.set_shader_parameter("face_mouth_blend", 1.0)


func _set_face_atlas_expr(eye_idx: int, mouth_idx: int, eye_blend: float = 1.0, mouth_blend: float = 1.0) -> void:
	_face_eye_idx = clampi(eye_idx, 0, 5)
	_face_mouth_idx = clampi(mouth_idx, 0, 5)
	if _face_cel_mats.is_empty() or _face_atlas_tex == null:
		return
	for sm in _face_cel_mats:
		sm.set_shader_parameter("face_eye_idx", _face_eye_idx)
		sm.set_shader_parameter("face_mouth_idx", _face_mouth_idx)
		sm.set_shader_parameter("face_eye_blend", eye_blend)
		sm.set_shader_parameter("face_mouth_blend", mouth_blend)


func _update_facial_expression() -> void:
	if _face_cel_mats.is_empty():
		return
	var eye_idx := 0
	var mouth_idx := 0
	if state == State.KO:
		eye_idx = 5  # Clean closed eyes on KO
		mouth_idx = 4
	elif state in [State.HITSTUN, State.KNOCKDOWN, State.WALL_SPLAT, State.GUARD_CRUSH]:
		eye_idx = 4  # Teary/flustered pain wince
		mouth_idx = 4
	elif state == State.VICTORY:
		eye_idx = 1  # Joyful ^ ^ victory smile
		mouth_idx = 1
	elif state == State.ATTACK and active_move_key in ["special", "super"]:
		eye_idx = 2  # Fierce battle glare + battle shout
		mouth_idx = 2
	elif state == State.ATTACK and active_move_key in ["overhead", "kick", "throw"]:
		eye_idx = 2  # Focused battle glare
		mouth_idx = 0 if char_id == "mebuki" else 5
	else:
		# Subtle natural combat idle eye blink!
		_vn_act_t += 1.0 / 60.0
		_vn_blink_cd -= 1.0 / 60.0
		if _vn_blink_cd <= 0.0:
			_vn_blink_t = 0.11
			_vn_blink_cd = 3.0 + fmod(absf(sin(_vn_act_t * 2.9)), 2.2)
		if _vn_blink_t > 0.0:
			_vn_blink_t = maxf(0.0, _vn_blink_t - 1.0 / 60.0)
			if _vn_blink_t > 0.01:
				eye_idx = 5
	for mi in _face_meshes:
		var bc := mi.get_blend_shape_count()
		for i in range(bc):
			if absf(mi.get_blend_shape_value(i)) > 0.001:
				mi.set_blend_shape_value(i, 0.0)
	_set_face_atlas_expr(eye_idx, mouth_idx, 1.0, 1.0)


func _update_hitflash() -> void:
	var flash := hitflash_timer > 0.0
	var is_dark_mat := (char_id == "yasuko" or char_id == "mochiko")
	var base_rim := (0.48 if is_dark_mat else 0.60) if phase2_active else ((0.34 if boss_aura_col.a > 0.1 else 0.22) if is_dark_mat else (0.44 if boss_aura_col.a > 0.1 else 0.30))
	var base_lit := 0.95 if is_dark_mat else 0.97
	var glow_col := Color(1.0, 0.86, 0.32)
	var glow_str := 0.0
	if state == State.ATTACK and active_move_key == "super":
		glow_col = Color(1.0, 0.88, 0.34)
		glow_str = 0.72
	elif phase2_active:
		glow_col = boss_aura_col if boss_aura_col.a > 0.1 else Color(1.0, 0.24, 0.46)
		glow_str = 0.50
	elif char_id == "kurumi" and passive_val >= 140.0:
		base_rim = maxf(base_rim, 0.56)
		glow_col = Color(1.0, 0.22, 0.42)
		glow_str = 0.46
	for sm in _cel_mats:
		sm.set_shader_parameter("hit_flash", 0.28 if flash else 0.0)
		sm.set_shader_parameter("lit_brightness", 1.04 if flash else base_lit)
		sm.set_shader_parameter("rim_intensity", 0.88 if flash else base_rim)
		sm.set_shader_parameter("state_glow_color", glow_col)
		sm.set_shader_parameter("state_glow_strength", glow_str)


func _apply_npr_cel(root_node: Node, stage_cfg: Dictionary) -> void:
	var outline_mat := ShaderMaterial.new()
	outline_mat.shader = OUTLINE_SHADER
	outline_mat.set_shader_parameter("outline_color", char_cfg["outline"])
	outline_mat.set_shader_parameter("outline_width_px", 0.78)

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root_node, meshes)
	_cel_mats.clear()
	_face_cel_mats.clear()
	_face_meshes.clear()
	_skinned_meshes.clear()

	var rim_c: Color = boss_aura_col if boss_aura_col.a > 0.1 else stage_cfg.get("rim_color", char_cfg["accent"])
	var sh_tint: Color = stage_cfg.get("shadow_tint", Color(0.72, 0.68, 0.82))
	var bounce_c: Color = stage_cfg.get("accent_color", stage_cfg.get("rim_color", Color(0.45, 0.34, 0.58)))

	for mi in meshes:
		if mi.mesh == null:
			continue
		_skinned_meshes.append(mi)
		if mi.get_blend_shape_count() > 0:
			_face_meshes.append(mi)
		var mi_name_l := mi.name.to_lower()
		# Only skip outline on Mochiko's fully sleeve-enclosed inner arms (Kurumi's bare forearms are exposed and need crisp anime outlines!)
		var is_inner_arm_proxy := ("mochiko_innerarm" in mi_name_l)
		for s in range(mi.mesh.get_surface_count()):
			var src_mat = mi.get_active_material(s)
			var surf_name: String = str(mi.mesh.surface_get_name(s)).to_lower()
			var mat_name: String = str(src_mat.resource_name).to_lower() if src_mat != null else ""
			var is_face_slot: bool = ("faceexpr" in surf_name) or ("faceexpr" in mat_name) or (mi.get_blend_shape_count() > 0 and s == 1)
			var sm := ShaderMaterial.new()
			sm.shader = NPR_SHADER
			# Never extrude dark inverted-hull outline on hidden inner-arm proxies OR interior FaceExprMat (prevents dark eye-socket rings on closed/happy eyes!)
			sm.next_pass = null if (is_inner_arm_proxy or is_face_slot) else outline_mat
			sm.set_shader_parameter("cel_bands", 3)
			sm.set_shader_parameter("shadow_threshold", 0.34)
			sm.set_shader_parameter("shadow_softness", 0.08)
			sm.set_shader_parameter("shadow_tint", sh_tint)
			var is_dark_mat := (char_id == "yasuko" or char_id == "mochiko")
			sm.set_shader_parameter("rim_color", rim_c)
			sm.set_shader_parameter("rim_intensity", (0.34 if boss_aura_col.a > 0.1 else 0.22) if is_dark_mat else (0.44 if boss_aura_col.a > 0.1 else 0.30))
			sm.set_shader_parameter("bounce_color", bounce_c)
			sm.set_shader_parameter("bounce_strength", 0.18 if is_dark_mat else 0.22)
			sm.set_shader_parameter("specular_strength", 0.11 if is_dark_mat else 0.18)
			sm.set_shader_parameter("tex_contrast", 1.0)
			sm.set_shader_parameter("tex_saturation", 1.03)
			sm.set_shader_parameter("lit_brightness", 0.95 if is_dark_mat else 0.97)
			sm.set_shader_parameter("hit_flash", 0.0)
			sm.set_shader_parameter("state_glow_strength", 0.0)
			sm.set_shader_parameter("use_normal_tex", false)
			sm.set_shader_parameter("face_atlas_enable", false)
			if src_mat is BaseMaterial3D:
				if src_mat.albedo_texture:
					sm.set_shader_parameter("use_albedo_tex", true)
					sm.set_shader_parameter("albedo_tex", src_mat.albedo_texture)
				else:
					sm.set_shader_parameter("use_albedo_tex", false)
				sm.set_shader_parameter("base_color", src_mat.albedo_color)
			mi.set_surface_override_material(s, sm)
			_cel_mats.append(sm)
			if is_face_slot:
				_face_cel_mats.append(sm)
	_init_face_atlas_rig()


func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var f := _find_anim_player(c)
		if f:
			return f
	return null


func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var f := _find_skeleton(c)
		if f:
			return f
	return null


func _collect_meshes(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_collect_meshes(c, out)
