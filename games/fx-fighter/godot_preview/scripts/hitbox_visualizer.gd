class_name FightingHitboxVisualizer
extends Node3D
## Reusable 3D Fighting Game Hitbox / Hurtbox / Pushbox / Socket Overlay.
## Drop this node into any Godot 4 fighting game to inspect 60Hz frame-data volumes.

var show_hitboxes: bool = true
var show_hurtboxes: bool = true
var show_pushbox: bool = true
var show_sockets: bool = true

var _container: Node3D
var _mat_hitbox: StandardMaterial3D
var _mat_hurtbox: StandardMaterial3D
var _mat_invuln: StandardMaterial3D
var _mat_pushbox: StandardMaterial3D
var _mat_socket: StandardMaterial3D


func _ready() -> void:
	_container = Node3D.new()
	_container.name = "BoxVolumes"
	add_child(_container)

	_mat_hitbox = _make_box_mat(Color(1.0, 0.14, 0.18, 0.42))
	_mat_hurtbox = _make_box_mat(Color(0.16, 0.72, 1.0, 0.26))
	_mat_invuln = _make_box_mat(Color(1.0, 0.88, 0.22, 0.34))
	_mat_pushbox = _make_box_mat(Color(0.22, 0.95, 0.42, 0.22))
	_mat_socket = _make_box_mat(Color(1.0, 0.92, 0.15, 0.90))


func _make_box_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = true
	m.render_priority = 10
	return m


func clear_volumes() -> void:
	for c in _container.get_children():
		c.queue_free()


func update_frame_volumes(
	skeleton: Skeleton3D,
	fighter_root: Node3D,
	moves_data: Dictionary,
	active_move: Dictionary,
	current_frame: int
) -> void:
	clear_volumes()
	if fighter_root == null:
		return

	# 1. Pushbox (Green)
	if show_pushbox and moves_data.has("pushbox"):
		var pb: Dictionary = moves_data["pushbox"]
		var radius: float = float(pb.get("radius", 0.3))
		var height: float = float(pb.get("height", 1.5))
		var off: Array = pb.get("offset", [0.0, 0.75, 0.0])
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius
		cyl.bottom_radius = radius
		cyl.height = height
		var pos := fighter_root.global_position + Vector3(float(off[0]), float(off[1]), float(off[2]))
		_spawn_mesh(cyl, Transform3D(Basis.IDENTITY, pos), _mat_pushbox)

	# Determine invulnerability at current_frame
	var is_invuln := false
	for iv in active_move.get("invuln_windows", []):
		if current_frame >= int(iv.get("start_frame", 0)) and current_frame <= int(iv.get("end_frame", -1)):
			is_invuln = true
			break

	# 2. Hurtboxes (Blue, or Gold if invuln)
	if show_hurtboxes:
		var hurt_list: Array = moves_data.get("default_hurtboxes", [])
		var mat := _mat_invuln if is_invuln else _mat_hurtbox
		for hb in hurt_list:
			_spawn_volume_on_bone(skeleton, fighter_root, hb, mat)

	# 3. Active Hitboxes (Red)
	if show_hitboxes and not active_move.is_empty():
		for h in active_move.get("hitboxes", []):
			var sf := int(h.get("start_frame", 1))
			var ef := int(h.get("end_frame", 1))
			if current_frame >= sf and current_frame <= ef:
				_spawn_volume_on_bone(skeleton, fighter_root, h, _mat_hitbox)

	# 4. Combat Sockets / Key Strike Bones (Yellow markers)
	if show_sockets and skeleton != null:
		var key_keywords := ["hand", "foot", "head", "socket_"]
		for i in range(skeleton.get_bone_count()):
			var bname := skeleton.get_bone_name(i).to_lower()
			var matched := false
			for kw in key_keywords:
				if bname.contains(kw) and not bname.contains("thumb") and not bname.contains("index") and not bname.contains("middle") and not bname.contains("ring") and not bname.contains("pinky") and not bname.contains("end"):
					matched = true
					break
			if matched:
				var xform := skeleton.global_transform * skeleton.get_bone_global_pose(i)
				var s := SphereMesh.new()
				s.radius = 0.035
				s.height = 0.07
				_spawn_mesh(s, Transform3D(Basis.IDENTITY, xform.origin), _mat_socket)


func _resolve_bone_transform(skeleton: Skeleton3D, fighter_root: Node3D, bone_name: String) -> Transform3D:
	if skeleton == null or bone_name == "ROOT" or bone_name.is_empty():
		return fighter_root.global_transform

	var idx := skeleton.find_bone(bone_name)
	if idx == -1:
		var target_low := bone_name.to_lower().replace("mixamorig:", "")
		for i in range(skeleton.get_bone_count()):
			var bn := skeleton.get_bone_name(i).to_lower().replace("mixamorig:", "")
			if bn == target_low or bn.ends_with(target_low):
				idx = i
				break
	if idx == -1:
		return fighter_root.global_transform
	return skeleton.global_transform * skeleton.get_bone_global_pose(idx)


func _spawn_volume_on_bone(skeleton: Skeleton3D, fighter_root: Node3D, vol: Dictionary, mat: Material) -> void:
	var bone_xf := _resolve_bone_transform(skeleton, fighter_root, str(vol.get("bone", "ROOT")))
	var off: Array = vol.get("offset", [0.0, 0.0, 0.0])
	var world_pos := bone_xf.origin + Vector3(float(off[0]), float(off[1]), float(off[2]))
	var shape := str(vol.get("shape", "sphere"))
	var sz: Array = vol.get("size", [0.2])

	var mesh: Mesh
	if shape == "capsule":
		var cap := CapsuleMesh.new()
		cap.radius = float(sz[0]) if sz.size() >= 1 else 0.2
		cap.height = float(sz[1]) if sz.size() >= 2 else cap.radius * 3.0
		mesh = cap
	elif shape == "box":
		var bx := BoxMesh.new()
		bx.size = Vector3(
			float(sz[0]) if sz.size() >= 1 else 0.3,
			float(sz[1]) if sz.size() >= 2 else 0.3,
			float(sz[2]) if sz.size() >= 3 else 0.3
		)
		mesh = bx
	else:
		var sp := SphereMesh.new()
		sp.radius = float(sz[0]) if sz.size() >= 1 else 0.2
		sp.height = sp.radius * 2.0
		mesh = sp

	_spawn_mesh(mesh, Transform3D(Basis.IDENTITY, world_pos), mat)


func _spawn_mesh(mesh: Mesh, xf: Transform3D, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.global_transform = xf
	_container.add_child(mi)
