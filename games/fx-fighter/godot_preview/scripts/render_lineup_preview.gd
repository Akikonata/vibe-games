extends SceneTree
## Renders a 4-panel high-res NPR 3D lineup showcase (Front, 3/4 Left, 3/4 Right, Back)
## of all 4 FX Fighter protagonists standing side-by-side at their true normalized heights.
## Usage:
##   godot --path games/fx-fighter/godot_preview --script res://scripts/render_lineup_preview.gd -- --out /abs/path.png

const PANEL_W := 960
const PANEL_H := 540
const ROSTER := [
	{"id": "mochiko", "x": -1.35},
	{"id": "kurumi",  "x": -0.45},
	{"id": "mebuki",  "x":  0.45},
	{"id": "yasuko",  "x":  1.35},
]


func _init() -> void:
	call_deferred("_run")


func _parse_args() -> Dictionary:
	var out := {}
	var raw := OS.get_cmdline_user_args()
	var i := 0
	while i < raw.size():
		if raw[i].begins_with("--") and i + 1 < raw.size():
			out[raw[i].substr(2)] = raw[i + 1]
			i += 2
		else:
			i += 1
	return out


func _run() -> void:
	var args := _parse_args()
	var out_path := str(args.get("out", ProjectSettings.globalize_path("res://../../../output/fx-fighter/fx_3d_lineup_preview.png")))

	var stage := Node3D.new()
	root.add_child(stage)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.22, 0.24, 0.29)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.92, 0.93, 0.98)
	e.ambient_light_energy = 0.42
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.95
	env.environment = e
	stage.add_child(env)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-28.0, 22.0, 0.0)
	key_light.light_color = Color(1.0, 0.98, 0.96)
	key_light.light_energy = 0.92
	stage.add_child(key_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.rotation_degrees = Vector3(-16.0, -35.0, 0.0)
	fill_light.light_color = Color(0.84, 0.89, 1.0)
	fill_light.light_energy = 0.28
	stage.add_child(fill_light)

	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(14.0, 14.0)
	floor_mi.mesh = plane
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.16, 0.17, 0.22)
	fmat.roughness = 0.9
	floor_mi.material_override = fmat
	stage.add_child(floor_mi)

	# Height guide lines behind fighters
	for h in [1.0, 1.475, 1.505, 1.555, 1.575]:
		var bar := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(4.2, 0.006, 0.004)
		bar.mesh = box
		bar.position = Vector3(0.0, h, -0.55)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.95, 0.55, 0.65) if h > 1.2 else Color(0.35, 0.40, 0.52)
		bar.material_override = mat
		stage.add_child(bar)

	var fighters_base := ProjectSettings.globalize_path("res://../fighters")
	var cel_shader := load("res://shaders/npr_cel_fighter.gdshader") as Shader
	var out_shader := load("res://shaders/npr_outline.gdshader") as Shader

	for item in ROSTER:
		var cid := str(item["id"])
		var bdir := fighters_base.path_join(cid)
		var glb_path := bdir.path_join("model.glb")
		var spec_path := bdir.path_join("fighter_spec.json")
		if not FileAccess.file_exists(glb_path):
			push_warning("[render_lineup_preview] Missing GLB: " + glb_path)
			continue
		var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(spec_path)) if FileAccess.file_exists(spec_path) else {}
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(glb_path, state) != OK:
			continue
		var node := doc.generate_scene(state)
		node.position = Vector3(float(item["x"]), 0.0, 0.0)
		# Tripo Auto-Rig faces +X; rotate -90 deg Y so characters face +Z (camera)
		node.rotation_degrees.y = -90.0
		stage.add_child(node)
		_apply_npr(node, spec, cel_shader, out_shader)

	var cam_pivot := Node3D.new()
	cam_pivot.position = Vector3(0.0, 0.82, 0.0)
	stage.add_child(cam_pivot)
	var cam := Camera3D.new()
	cam.fov = 34.0
	cam.position = Vector3(0.0, 0.0, 4.75)
	cam.current = true
	cam_pivot.add_child(cam)

	root.size = Vector2i(PANEL_W, PANEL_H)
	var sheet := Image.create(PANEL_W * 2, PANEL_H * 2, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.08, 0.09, 0.12, 1.0))

	var shots := [
		{"yaw": 0.0,   "pitch": -0.04, "dist": 4.75},
		{"yaw": 0.42,  "pitch": -0.08, "dist": 4.95},
		{"yaw": -0.42, "pitch": -0.08, "dist": 4.95},
		{"yaw": PI,    "pitch": -0.04, "dist": 4.75},
	]

	for idx in range(shots.size()):
		var sh: Dictionary = shots[idx]
		cam_pivot.rotation = Vector3(float(sh["pitch"]), float(sh["yaw"]), 0.0)
		cam.position = Vector3(0.0, 0.0, float(sh["dist"]))
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if img and not img.is_empty():
			img.convert(Image.FORMAT_RGBA8)
			if img.get_width() != PANEL_W or img.get_height() != PANEL_H:
				img.resize(PANEL_W, PANEL_H, Image.INTERPOLATE_BILINEAR)
			var cx := (idx % 2) * PANEL_W
			var cy := (idx / 2) * PANEL_H
			sheet.blit_rect(img, Rect2i(0, 0, PANEL_W, PANEL_H), Vector2i(cx, cy))

	var err := sheet.save_png(out_path)
	if err != OK:
		push_error("[render_lineup_preview] Save failed: %d" % err)
		quit(2)
		return
	print("[render_lineup_preview] Saved 4-angle NPR lineup preview -> " + out_path)
	quit(0)


func _apply_npr(fighter: Node, spec: Dictionary, cel_shader: Shader, out_shader: Shader) -> void:
	var npr_cfg: Dictionary = spec.get("npr_shading", {})
	var st: Array = npr_cfg.get("shadow_tint", [0.58, 0.46, 0.56])
	var rc: Array = npr_cfg.get("rim_color", [1.0, 0.72, 0.52])
	var oc: Array = npr_cfg.get("outline_color", [0.10, 0.05, 0.08])

	var outline_mat := ShaderMaterial.new()
	outline_mat.shader = out_shader
	outline_mat.set_shader_parameter("outline_color", Color(float(oc[0]), float(oc[1]), float(oc[2])))
	outline_mat.set_shader_parameter("outline_width_px", 1.15)

	var meshes: Array = []
	_collect_meshes(fighter, meshes)
	for mi in meshes:
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var src_mat = mi.get_active_material(s)
			var sm := ShaderMaterial.new()
			sm.shader = cel_shader
			sm.next_pass = outline_mat
			sm.set_shader_parameter("cel_bands", int(npr_cfg.get("cel_bands", 3)))
			sm.set_shader_parameter("shadow_threshold", 0.36)
			sm.set_shader_parameter("shadow_softness", 0.05)
			sm.set_shader_parameter("shadow_tint", Color(float(st[0]) + 0.14, float(st[1]) + 0.14, float(st[2]) + 0.14))
			sm.set_shader_parameter("rim_color", Color(float(rc[0]), float(rc[1]), float(rc[2])))
			sm.set_shader_parameter("rim_intensity", 0.55)
			if src_mat is BaseMaterial3D:
				if src_mat.albedo_texture:
					sm.set_shader_parameter("use_albedo_tex", true)
					sm.set_shader_parameter("albedo_tex", src_mat.albedo_texture)
				else:
					sm.set_shader_parameter("use_albedo_tex", false)
				sm.set_shader_parameter("base_color", src_mat.albedo_color)
				if src_mat.normal_texture:
					sm.set_shader_parameter("use_normal_tex", true)
					sm.set_shader_parameter("normal_tex", src_mat.normal_texture)
			mi.set_surface_override_material(s, sm)


func _collect_meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_collect_meshes(c, out)
