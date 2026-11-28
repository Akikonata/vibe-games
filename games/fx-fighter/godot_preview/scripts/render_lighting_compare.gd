extends SceneTree
## Renders a 2x2 Lighting Comparison Sheet of the 4 FX Fighter 3D models:
##   Top-Left:     1. Anime Studio Soft (清爽动漫棚拍 - AgX 色调映射)
##   Top-Right:    2. GGST Warm Dramatic Key (GGST 暖阳高反差三渲二)
##   Bottom-Left:  3. FX Neon Night Trading Room (深夜K线交易室红绿霓虹)
##   Bottom-Right: 4. Soft PBR Neutral (原PBR贴图柔和棚拍对照)

const PANEL_W := 960
const PANEL_H := 540
const ROSTER := [
	{"id": "mochiko", "x": -1.25},
	{"id": "kurumi",  "x": -0.42},
	{"id": "mebuki",  "x":  0.42},
	{"id": "yasuko",  "x":  1.25},
]

var _stage: Node3D
var _env: Environment
var _key_light: DirectionalLight3D
var _fill_light: DirectionalLight3D
var _rim_light_l: DirectionalLight3D
var _rim_light_r: DirectionalLight3D
var _floor_mat: StandardMaterial3D
var _roster_nodes: Array = []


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
	var out_path := str(args.get("out", ProjectSettings.globalize_path("res://../../../output/fx-fighter/fx_lighting_comparison.png")))

	_stage = Node3D.new()
	root.add_child(_stage)

	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 1.0
	we.environment = _env
	_stage.add_child(we)

	_key_light = DirectionalLight3D.new()
	_stage.add_child(_key_light)
	_fill_light = DirectionalLight3D.new()
	_stage.add_child(_fill_light)
	_rim_light_l = DirectionalLight3D.new()
	_stage.add_child(_rim_light_l)
	_rim_light_r = DirectionalLight3D.new()
	_stage.add_child(_rim_light_r)

	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(14.0, 14.0)
	floor_mi.mesh = plane
	_floor_mat = StandardMaterial3D.new()
	_floor_mat.roughness = 0.88
	floor_mi.material_override = _floor_mat
	_stage.add_child(floor_mi)

	var fighters_base := ProjectSettings.globalize_path("res://../fighters")
	for item in ROSTER:
		var cid := str(item["id"])
		var bdir := fighters_base.path_join(cid)
		var glb_path := bdir.path_join("model.glb")
		var spec_path := bdir.path_join("fighter_spec.json")
		if not FileAccess.file_exists(glb_path):
			continue
		var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(spec_path)) if FileAccess.file_exists(spec_path) else {}
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(glb_path, state) != OK:
			continue
		var node := doc.generate_scene(state)
		node.position = Vector3(float(item["x"]), 0.0, 0.0)
		node.rotation_degrees.y = -90.0
		_stage.add_child(node)
		_roster_nodes.append({"node": node, "spec": spec, "orig_mats": _capture_orig(node)})

	var cam_pivot := Node3D.new()
	cam_pivot.position = Vector3(0.0, 0.85, 0.0)
	_stage.add_child(cam_pivot)
	var cam := Camera3D.new()
	cam.fov = 32.0
	cam.position = Vector3(0.0, 0.0, 4.45)
	cam.current = true
	cam_pivot.add_child(cam)
	cam_pivot.rotation = Vector3(-0.04, 0.0, 0.0)

	root.size = Vector2i(PANEL_W, PANEL_H)
	var sheet := Image.create(PANEL_W * 2, PANEL_H * 2, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.05, 0.06, 0.08, 1.0))

	var cel_shader := load("res://shaders/npr_cel_fighter.gdshader") as Shader
	var out_shader := load("res://shaders/npr_outline.gdshader") as Shader

	var presets := [
		"studio_anime",
		"ggst_sunset",
		"fx_neon_night",
		"soft_pbr",
	]

	for idx in range(presets.size()):
		_apply_preset(presets[idx], cel_shader, out_shader)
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
		quit(2)
		return
	print("[render_lighting_compare] Saved 4-lighting comparison -> " + out_path)
	quit(0)


func _apply_preset(name: String, cel_shader: Shader, out_shader: Shader) -> void:
	if name == "studio_anime":
		_env.background_color = Color(0.22, 0.24, 0.29)
		_env.ambient_light_color = Color(0.92, 0.93, 0.98)
		_env.ambient_light_energy = 0.42
		_env.tonemap_exposure = 0.95
		_floor_mat.albedo_color = Color(0.28, 0.30, 0.36)
		_key_light.rotation_degrees = Vector3(-28.0, 22.0, 0.0)
		_key_light.light_color = Color(1.0, 0.98, 0.96)
		_key_light.light_energy = 0.92
		_fill_light.rotation_degrees = Vector3(-16.0, -35.0, 0.0)
		_fill_light.light_color = Color(0.84, 0.89, 1.0)
		_fill_light.light_energy = 0.28
		_rim_light_l.light_energy = 0.0
		_rim_light_r.light_energy = 0.0
		_apply_materials(true, cel_shader, out_shader, 0.44, 0.06, 0.55, 1.0, Color(0.68, 0.64, 0.72), Color(1.0, 0.95, 0.90))
	elif name == "ggst_sunset":
		_env.background_color = Color(0.15, 0.11, 0.19)
		_env.ambient_light_color = Color(0.72, 0.60, 0.85)
		_env.ambient_light_energy = 0.32
		_env.tonemap_exposure = 0.98
		_floor_mat.albedo_color = Color(0.20, 0.16, 0.24)
		_key_light.rotation_degrees = Vector3(-22.0, 52.0, 0.0)
		_key_light.light_color = Color(1.0, 0.86, 0.70)
		_key_light.light_energy = 1.08
		_fill_light.rotation_degrees = Vector3(-12.0, -125.0, 0.0)
		_fill_light.light_color = Color(0.56, 0.62, 1.0)
		_fill_light.light_energy = 0.34
		_rim_light_l.light_energy = 0.0
		_rim_light_r.light_energy = 0.0
		_apply_materials(true, cel_shader, out_shader, 0.52, 0.025, 0.90, 1.25, Color(0.48, 0.42, 0.62), Color(1.0, 0.74, 0.42))
	elif name == "fx_neon_night":
		_env.background_color = Color(0.06, 0.08, 0.13)
		_env.ambient_light_color = Color(0.48, 0.56, 0.78)
		_env.ambient_light_energy = 0.30
		_env.tonemap_exposure = 0.95
		_floor_mat.albedo_color = Color(0.09, 0.11, 0.16)
		_key_light.rotation_degrees = Vector3(-34.0, 14.0, 0.0)
		_key_light.light_color = Color(0.86, 0.92, 1.0)
		_key_light.light_energy = 0.76
		_fill_light.light_energy = 0.0
		_rim_light_l.rotation_degrees = Vector3(-10.0, -110.0, 0.0)
		_rim_light_l.light_color = Color(1.0, 0.28, 0.40)
		_rim_light_l.light_energy = 0.65
		_rim_light_r.rotation_degrees = Vector3(-10.0, 110.0, 0.0)
		_rim_light_r.light_color = Color(0.22, 1.0, 0.62)
		_rim_light_r.light_energy = 0.65
		_apply_materials(true, cel_shader, out_shader, 0.48, 0.04, 0.85, 1.15, Color(0.38, 0.42, 0.58), Color(0.45, 0.95, 0.85))
	else:
		# soft_pbr
		_env.background_color = Color(0.22, 0.24, 0.29)
		_env.ambient_light_color = Color(0.92, 0.94, 0.98)
		_env.ambient_light_energy = 0.45
		_env.tonemap_exposure = 0.95
		_floor_mat.albedo_color = Color(0.28, 0.30, 0.36)
		_key_light.rotation_degrees = Vector3(-28.0, 26.0, 0.0)
		_key_light.light_color = Color(1.0, 0.98, 0.96)
		_key_light.light_energy = 1.10
		_fill_light.rotation_degrees = Vector3(-18.0, -45.0, 0.0)
		_fill_light.light_color = Color(0.82, 0.88, 1.0)
		_fill_light.light_energy = 0.38
		_rim_light_l.rotation_degrees = Vector3(-15.0, 160.0, 0.0)
		_rim_light_l.light_color = Color(1.0, 0.96, 0.92)
		_rim_light_l.light_energy = 0.45
		_rim_light_r.light_energy = 0.0
		_apply_materials(false, cel_shader, out_shader, 0.45, 0.05, 0.5, 1.0, Color.WHITE, Color.WHITE)


func _apply_materials(npr: bool, cel_shader: Shader, out_shader: Shader, thresh: float, soft: float, rim_i: float, out_w: float, shadow_tint: Color, rim_col: Color) -> void:
	for rec in _roster_nodes:
		var orig_mats: Dictionary = rec["orig_mats"]
		var spec: Dictionary = rec["spec"]
		var oc: Array = spec.get("npr_shading", {}).get("outline_color", [0.10, 0.06, 0.09])
		var outline_mat := ShaderMaterial.new()
		outline_mat.shader = out_shader
		outline_mat.set_shader_parameter("outline_color", Color(float(oc[0]), float(oc[1]), float(oc[2])))
		outline_mat.set_shader_parameter("outline_width_px", out_w)
		for mi in orig_mats.keys():
			var arr: Array = orig_mats[mi]
			for s in range(arr.size()):
				if not npr:
					mi.set_surface_override_material(s, null)
				else:
					var src_mat = arr[s]
					var sm := ShaderMaterial.new()
					sm.shader = cel_shader
					sm.next_pass = outline_mat
					sm.set_shader_parameter("cel_bands", 3)
					sm.set_shader_parameter("shadow_threshold", thresh)
					sm.set_shader_parameter("shadow_softness", soft)
					sm.set_shader_parameter("shadow_tint", shadow_tint)
					sm.set_shader_parameter("rim_color", rim_col)
					sm.set_shader_parameter("rim_intensity", rim_i)
					if src_mat is BaseMaterial3D:
						if src_mat.albedo_texture:
							sm.set_shader_parameter("use_albedo_tex", true)
							sm.set_shader_parameter("albedo_tex", src_mat.albedo_texture)
						else:
							sm.set_shader_parameter("use_albedo_tex", false)
						sm.set_shader_parameter("base_color", src_mat.albedo_color)
					mi.set_surface_override_material(s, sm)


func _capture_orig(root_node: Node) -> Dictionary:
	var out := {}
	var meshes: Array = []
	_collect_meshes(root_node, meshes)
	for mi in meshes:
		if mi.mesh == null:
			continue
		var arr: Array = []
		for s in range(mi.mesh.get_surface_count()):
			arr.append(mi.get_active_material(s))
		out[mi] = arr
	return out


func _collect_meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_collect_meshes(c, out)
