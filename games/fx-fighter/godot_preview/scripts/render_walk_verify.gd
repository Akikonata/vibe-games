extends SceneTree
## Renders a 4-phase Walk Cycle Strip (0%, 25%, 50%, 75%) of all 4 fighters in 3/4 view to verify arm & leg flow!

const W := 1280
const H := 360
const ROSTER := [
	{"id": "mochiko", "x": -1.35},
	{"id": "kurumi",  "x": -0.45},
	{"id": "mebuki",  "x":  0.45},
	{"id": "yasuko",  "x":  1.35},
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var out_path := ProjectSettings.globalize_path("res://../../../output/fx-fighter/fx_kick_verify.png")
	var stage := Node3D.new()
	root.add_child(stage)

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.22, 0.24, 0.29)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.92, 0.93, 0.98)
	env.ambient_light_energy = 0.30
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = env
	stage.add_child(we)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-18.0, 22.0, 0.0)
	key.light_color = Color(1.0, 0.99, 0.97)
	key.light_energy = 1.0
	stage.add_child(key)

	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(14.0, 14.0)
	floor_mi.mesh = plane
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.28, 0.30, 0.36)
	fmat.roughness = 0.88
	floor_mi.material_override = fmat
	stage.add_child(floor_mi)

	var cel_shader := load("res://shaders/npr_cel_fighter.gdshader") as Shader
	var out_shader := load("res://shaders/npr_outline.gdshader") as Shader
	var fighters_base := ProjectSettings.globalize_path("res://../fighters")

	var anim_players: Array[AnimationPlayer] = []
	for item in ROSTER:
		var cid := str(item["id"])
		var bdir := fighters_base.path_join(cid)
		var glb_path := bdir.path_join("model.glb")
		var spec_path := bdir.path_join("fighter_spec.json")
		var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(spec_path)) if FileAccess.file_exists(spec_path) else {}
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(glb_path, state) != OK:
			continue
		var node := doc.generate_scene(state)
		node.position = Vector3(float(item["x"]), 0.0, 0.0)
		node.rotation_degrees.y = -90.0
		stage.add_child(node)
		_apply_npr(node, spec, cel_shader, out_shader)
		var ap := _find_ap(node)
		if ap:
			anim_players.append(ap)

	var cam_pivot := Node3D.new()
	cam_pivot.position = Vector3(0.0, 0.88, 0.0)
	stage.add_child(cam_pivot)
	var cam := Camera3D.new()
	cam.fov = 34.0
	cam.position = Vector3(0.0, 0.0, 4.75)
	cam.current = true
	cam_pivot.add_child(cam)

	root.size = Vector2i(W, H)
	var out_img := Image.create(W, H * 4, false, Image.FORMAT_RGBA8)

	var phases := [
		{"ratio": 0.19, "yaw": 0.56}, # Chamber (F6)
		{"ratio": 0.40, "yaw": 0.00}, # Impact Front View (F13)
		{"ratio": 0.40, "yaw": 0.62}, # Impact 3/4 Side View (F13)
		{"ratio": 0.70, "yaw": 0.56}, # Snap Recoil (F22)
	]
	for idx in range(phases.size()):
		var p: Dictionary = phases[idx]
		cam_pivot.rotation = Vector3(-0.07, float(p["yaw"]), 0.0)
		for ap in anim_players:
			if ap.has_animation("kick"):
				var anim := ap.get_animation("kick")
				ap.current_animation = "kick"
				ap.seek(anim.length * float(p["ratio"]), true)
				ap.pause()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if img and not img.is_empty():
			img.convert(Image.FORMAT_RGBA8)
			if img.get_width() != W or img.get_height() != H:
				img.resize(W, H, Image.INTERPOLATE_BILINEAR)
			out_img.blit_rect(img, Rect2i(0, 0, W, H), Vector2i(0, idx * H))

	out_img.save_png(out_path)
	print("[render_walk_verify] Saved -> " + out_path)
	quit(0)


func _apply_npr(fighter: Node, spec: Dictionary, cel_shader: Shader, out_shader: Shader) -> void:
	var oc: Array = spec.get("npr_shading", {}).get("outline_color", [0.14, 0.08, 0.11])
	var outline_mat := ShaderMaterial.new()
	outline_mat.shader = out_shader
	outline_mat.set_shader_parameter("outline_color", Color(float(oc[0]), float(oc[1]), float(oc[2])))
	outline_mat.set_shader_parameter("outline_width_px", 0.75)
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
			sm.set_shader_parameter("cel_bands", 3)
			sm.set_shader_parameter("shadow_threshold", 0.42)
			sm.set_shader_parameter("shadow_softness", 0.06)
			sm.set_shader_parameter("shadow_tint", Color(0.76, 0.72, 0.80))
			sm.set_shader_parameter("rim_color", Color(1.0, 0.94, 0.90))
			sm.set_shader_parameter("rim_intensity", 0.30)
			sm.set_shader_parameter("tex_contrast", 1.0)
			sm.set_shader_parameter("tex_saturation", 1.0)
			sm.set_shader_parameter("lit_brightness", 0.96)
			sm.set_shader_parameter("use_normal_tex", false)
			if src_mat is BaseMaterial3D:
				if src_mat.albedo_texture:
					sm.set_shader_parameter("use_albedo_tex", true)
					sm.set_shader_parameter("albedo_tex", src_mat.albedo_texture)
				else:
					sm.set_shader_parameter("use_albedo_tex", false)
				sm.set_shader_parameter("base_color", src_mat.albedo_color)
			mi.set_surface_override_material(s, sm)


func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var f := _find_ap(c)
		if f:
			return f
	return null


func _collect_meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_collect_meshes(c, out)
