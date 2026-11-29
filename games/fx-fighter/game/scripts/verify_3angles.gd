extends Node3D

const NPR_SHADER := preload("res://shaders/npr_cel_fighter.gdshader")
const OUTLINE_SHADER := preload("res://shaders/npr_outline.gdshader")

func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(640, 640)
	vp.transparent_bg = false
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	add_child(vp)

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.24, 0.26, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.95, 0.96, 1.0)
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	vp.add_child(we)

	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color(1.0, 0.98, 0.95)
	key_light.light_energy = 1.06
	key_light.rotation_degrees = Vector3(-24.0, 26.0, 0.0)
	vp.add_child(key_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.light_color = Color(0.84, 0.90, 1.0)
	fill_light.light_energy = 0.42
	fill_light.rotation_degrees = Vector3(-12.0, -48.0, 0.0)
	vp.add_child(fill_light)

	var cam := Camera3D.new()
	cam.fov = 22.0
	cam.near = 0.05
	cam.far = 30.0
	vp.add_child(cam)
	cam.make_current()

	# 4 rows (kurumi, mochiko, mebuki, yasuko) x 3 cols (Right-3/4 +55deg, Front 0deg, Left-3/4 -55deg) with active Face Atlas expressions!
	var chars := ["kurumi", "mochiko", "mebuki", "yasuko"]
	var test_expr := [1, 2, 1, 2]  # happy, angry, happy, angry
	var yaws := [55.0, 0.0, -55.0]
	var sheet := Image.create(512 * 3, 512 * 4, false, Image.FORMAT_RGBA8)
	vp.size = Vector2i(512, 512)

	for r in range(chars.size()):
		var cid: String = chars[r]
		var expr_idx: int = test_expr[r]
		var cfg: Dictionary = FighterData.get_char(cid)
		var glb_path := ProjectSettings.globalize_path("res://../fighters").path_join(cid).path_join("model.glb")
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(glb_path, st) != OK:
			push_error("Failed to load " + glb_path)
			continue
		var root := doc.generate_scene(st) as Node3D
		var holder := Node3D.new()
		holder.add_child(root)
		vp.add_child(holder)

		var face_tex: Texture2D = null
		var atlas_abs := ProjectSettings.globalize_path("res://assets/faces/face_atlas_%s.png" % cid)
		if FileAccess.file_exists(atlas_abs):
			var aimg := Image.new()
			if aimg.load(atlas_abs) == OK:
				aimg.generate_mipmaps()
				face_tex = ImageTexture.create_from_image(aimg)

		# Apply exact NPR shader + outline + UV2 Face Atlas just like fighter_actor.gd
		var outline_mat := ShaderMaterial.new()
		outline_mat.shader = OUTLINE_SHADER
		outline_mat.set_shader_parameter("outline_color", cfg["outline"])
		outline_mat.set_shader_parameter("outline_width_px", 0.78)
		var meshes: Array[MeshInstance3D] = []
		_collect_meshes(root, meshes)
		for mi in meshes:
			if mi.mesh == null:
				continue
			for s in range(mi.mesh.get_surface_count()):
				var src_mat = mi.get_active_material(s)
				var sm := ShaderMaterial.new()
				sm.shader = NPR_SHADER
				sm.next_pass = outline_mat
				sm.set_shader_parameter("cel_bands", 3)
				sm.set_shader_parameter("shadow_threshold", 0.34)
				sm.set_shader_parameter("shadow_softness", 0.08)
				sm.set_shader_parameter("shadow_tint", Color(0.72, 0.68, 0.82))
				sm.set_shader_parameter("rim_color", cfg["accent"])
				sm.set_shader_parameter("rim_intensity", 0.22 if cid in ["mochiko", "yasuko"] else 0.30)
				sm.set_shader_parameter("bounce_color", Color(0.45, 0.34, 0.58))
				sm.set_shader_parameter("bounce_strength", 0.18)
				sm.set_shader_parameter("specular_strength", 0.11 if cid in ["mochiko", "yasuko"] else 0.18)
				sm.set_shader_parameter("tex_contrast", 1.0)
				sm.set_shader_parameter("tex_saturation", 1.03)
				sm.set_shader_parameter("lit_brightness", 0.95 if cid in ["mochiko", "yasuko"] else 0.97)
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
				var surf_name: String = str(mi.mesh.surface_get_name(s)).to_lower()
				var mat_name: String = str(src_mat.resource_name).to_lower() if src_mat != null else ""
				if face_tex != null and (("faceexpr" in surf_name) or ("faceexpr" in mat_name) or (mi.get_blend_shape_count() > 0 and s == 1)):
					sm.set_shader_parameter("face_atlas_enable", true)
					sm.set_shader_parameter("face_atlas_tex", face_tex)
					sm.set_shader_parameter("face_eye_idx", expr_idx)
					sm.set_shader_parameter("face_mouth_idx", expr_idx)
				mi.set_surface_override_material(s, sm)

		var ap := _find_ap(root)
		if ap:
			for aname in ["vn_talk", "idle"]:
				if ap.has_animation(aname):
					ap.play(aname)
					ap.seek(0.25, true)
					ap.pause()
					break

		# Align model facing +Z toward camera (-90 deg brings Blender +X to Godot +Z!)
		root.rotation_degrees.y = -90.0
		var h: float = float(cfg.get("height_m", 1.54))

		for c in range(yaws.size()):
			holder.rotation_degrees.y = yaws[c]
			cam.position = Vector3(0.0, h * 0.82, 1.55)
			cam.look_at(Vector3(0.0, h * 0.78, 0.0), Vector3.UP)
			await get_tree().process_frame
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := vp.get_texture().get_image()
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(img, Rect2i(0, 0, 512, 512), Vector2i(c * 512, r * 512))

		holder.queue_free()
		await get_tree().process_frame

	var out_path := ProjectSettings.globalize_path("res://../../../output/fx-fighter/all4_3angle_expr_verify.png")
	sheet.save_png(out_path)
	print("[3ANGLE_VERIFY] Saved -> ", out_path)
	get_tree().quit()

func _collect_meshes(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for ch in n.get_children():
		_collect_meshes(ch, out)

func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for ch in n.get_children():
		var f := _find_ap(ch)
		if f:
			return f
	return null
