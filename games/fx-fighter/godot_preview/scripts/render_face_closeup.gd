extends SceneTree
## Renders a 4-character close-up face & upper-body clarity inspection sheet
## comparing the new energy-clamped NPR Cel Shader (top row) vs raw unshaded texture (bottom row)
## to verify eye, eyebrow, nose, mouth, and hair clarity.

const PANEL_W := 480
const PANEL_H := 520
const ROSTER := [
	{"id": "mochiko", "h": 1.575},
	{"id": "kurumi",  "h": 1.555},
	{"id": "mebuki",  "h": 1.505},
	{"id": "yasuko",  "h": 1.475},
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var out_path := ProjectSettings.globalize_path("res://../../../output/fx-fighter/fx_face_clarity_check.png")
	var stage := Node3D.new()
	root.add_child(stage)

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.24, 0.26, 0.31)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.95, 0.95, 0.98)
	env.ambient_light_energy = 0.30
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = env
	stage.add_child(we)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-18.0, 20.0, 0.0)
	key.light_color = Color(1.0, 0.99, 0.97)
	key.light_energy = 1.0
	stage.add_child(key)

	var cel_shader := load("res://shaders/npr_cel_fighter.gdshader") as Shader
	var out_shader := load("res://shaders/npr_outline.gdshader") as Shader
	var fighters_base := ProjectSettings.globalize_path("res://../fighters")

	var cam_pivot := Node3D.new()
	stage.add_child(cam_pivot)
	var cam := Camera3D.new()
	cam.fov = 28.0
	cam.position = Vector3(0.0, 0.0, 1.15)
	cam.current = true
	cam_pivot.add_child(cam)

	root.size = Vector2i(PANEL_W, PANEL_H)
	var sheet := Image.create(PANEL_W * 4, PANEL_H * 2, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.10, 0.11, 0.14, 1.0))

	for i in range(ROSTER.size()):
		var cid := str(ROSTER[i]["id"])
		var h_m := float(ROSTER[i]["h"])
		var bdir := fighters_base.path_join(cid)
		var glb_path := bdir.path_join("model.glb")
		var spec_path := bdir.path_join("fighter_spec.json")
		var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(spec_path)) if FileAccess.file_exists(spec_path) else {}

		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(glb_path, state) != OK:
			continue
		var node := doc.generate_scene(state)
		node.rotation_degrees.y = -90.0
		stage.add_child(node)
		var orig := _capture_orig(node)

		cam_pivot.position = Vector3(0.0, h_m - 0.24, 0.0)
		cam_pivot.rotation = Vector3(-0.02, 0.0, 0.0)

		# Top row: Energy-Clamped NPR Cel Shader
		_apply_npr(orig, spec, cel_shader, out_shader)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var img_top := root.get_texture().get_image()
		if img_top and not img_top.is_empty():
			img_top.convert(Image.FORMAT_RGBA8)
			if img_top.get_width() != PANEL_W or img_top.get_height() != PANEL_H:
				img_top.resize(PANEL_W, PANEL_H, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(img_top, Rect2i(0, 0, PANEL_W, PANEL_H), Vector2i(i * PANEL_W, 0))

		# Bottom row: Pure Unshaded Raw Texture (1:1 texture ground truth)
		_apply_unshaded(orig)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var img_bot := root.get_texture().get_image()
		if img_bot and not img_bot.is_empty():
			img_bot.convert(Image.FORMAT_RGBA8)
			if img_bot.get_width() != PANEL_W or img_bot.get_height() != PANEL_H:
				img_bot.resize(PANEL_W, PANEL_H, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(img_bot, Rect2i(0, 0, PANEL_W, PANEL_H), Vector2i(i * PANEL_W, PANEL_H))

		node.queue_free()
		await process_frame

	sheet.save_png(out_path)
	print("[render_face_closeup] Saved -> " + out_path)
	quit(0)


func _apply_npr(orig: Dictionary, spec: Dictionary, cel_shader: Shader, out_shader: Shader) -> void:
	var oc: Array = spec.get("npr_shading", {}).get("outline_color", [0.14, 0.08, 0.11])
	var outline_mat := ShaderMaterial.new()
	outline_mat.shader = out_shader
	outline_mat.set_shader_parameter("outline_color", Color(float(oc[0]), float(oc[1]), float(oc[2])))
	outline_mat.set_shader_parameter("outline_width_px", 0.75)
	for mi in orig.keys():
		var arr: Array = orig[mi]
		for s in range(arr.size()):
			var src_mat = arr[s]
			var sm := ShaderMaterial.new()
			sm.shader = cel_shader
			sm.next_pass = outline_mat
			sm.set_shader_parameter("cel_bands", 3)
			sm.set_shader_parameter("shadow_threshold", 0.42)
			sm.set_shader_parameter("shadow_softness", 0.06)
			sm.set_shader_parameter("shadow_tint", Color(0.76, 0.72, 0.80))
			sm.set_shader_parameter("rim_color", Color(1.0, 0.92, 0.88))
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


func _apply_unshaded(orig: Dictionary) -> void:
	for mi in orig.keys():
		var arr: Array = orig[mi]
		for s in range(arr.size()):
			var src_mat = arr[s]
			var um := StandardMaterial3D.new()
			um.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			if src_mat is BaseMaterial3D:
				um.albedo_texture = src_mat.albedo_texture
				um.albedo_color = src_mat.albedo_color
			mi.set_surface_override_material(s, um)


func _capture_orig(n: Node) -> Dictionary:
	var out := {}
	var meshes: Array = []
	_collect(n, meshes)
	for mi in meshes:
		if mi.mesh == null:
			continue
		var arr: Array = []
		for s in range(mi.mesh.get_surface_count()):
			arr.append(mi.get_active_material(s))
		out[mi] = arr
	return out


func _collect(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_collect(c, out)
