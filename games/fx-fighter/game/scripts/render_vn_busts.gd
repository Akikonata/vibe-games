extends Node3D
## Native Zero-Background Transparent RGBA Multi-Emotion Anime VN Bust Renderer (v2.0).
## Renders 4 distinct native GPU-alpha emotional poses per character (16 total PNGs):
##   - vn_<cid>.png        (normal poised stance)
##   - vn_<cid>_angry.png  (fierce battle/attack pose + dramatic crimson-pink rim)
##   - vn_<cid>_happy.png  (celebration/smug victory pose + warm golden rim)
##   - vn_<cid>_panic.png  (margin-call hit recoil pose + dramatic cyan-blue crash rim)
## 100% pure SubViewport(transparent_bg=true) GPU alpha -> ZERO cutout, ZERO halo!

const NPR_SHADER := preload("res://shaders/npr_cel_fighter.gdshader")
const OUTLINE_SHADER := preload("res://shaders/npr_outline.gdshader")
const CHAR_LIST := ["kurumi", "mochiko", "mebuki", "yasuko"]

const EMOTIONS := [
	{"suffix": "", "anim": "idle", "seek": 0.0, "yaw_off": 0.0, "cam_z": 2.48, "y_off": -0.02, "rim_mult": 0.24, "rim_tint": Color(1, 1, 1, 0), "key_tint": Color(1.0, 0.98, 0.95), "face_idx": 0},
	{"suffix": "_angry", "anim": "punch", "seek": 0.06, "yaw_off": 8.0, "cam_z": 2.52, "y_off": -0.03, "rim_mult": 0.56, "rim_tint": Color(1.0, 0.30, 0.48, 1.0), "key_tint": Color(1.0, 0.92, 0.90), "face_idx": 2},
	{"suffix": "_happy", "anim": "victory", "seek": 0.34, "yaw_off": -6.0, "cam_z": 2.68, "y_off": 0.02, "rim_mult": 0.44, "rim_tint": Color(1.0, 0.86, 0.34, 1.0), "key_tint": Color(1.0, 0.99, 0.92), "face_idx": 1},
	{"suffix": "_panic", "anim": "guard", "seek": 0.04, "yaw_off": 6.0, "cam_z": 2.42, "y_off": -0.04, "rim_mult": 0.54, "rim_tint": Color(0.32, 0.74, 1.0, 1.0), "key_tint": Color(0.86, 0.92, 1.0), "face_idx": 4},
]


func _measure_alpha_bounds(img: Image) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var min_x := w
	var max_x := -1
	var min_y := h
	var max_y := -1
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			if img.get_pixel(x, y).a > 0.06:
				if x < min_x: min_x = x
				if x > max_x: max_x = x
				if y < min_y: min_y = y
				if y > max_y: max_y = y
	return {"min_x": min_x, "max_x": max_x, "min_y": min_y, "max_y": max_y}


func _ready() -> void:
	var out_dir := ProjectSettings.globalize_path("res://assets/vn")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var vp := SubViewport.new()
	vp.size = Vector2i(768, 768)
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	add_child(vp)

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.background_color = Color(0.0, 0.0, 0.0, 0.0)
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
	key_light.shadow_enabled = false
	vp.add_child(key_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.light_color = Color(0.84, 0.90, 1.0)
	fill_light.light_energy = 0.40
	fill_light.rotation_degrees = Vector3(-12.0, -48.0, 0.0)
	vp.add_child(fill_light)

	var cam := Camera3D.new()
	cam.fov = 23.0
	cam.near = 0.05
	cam.far = 30.0
	vp.add_child(cam)
	cam.make_current()

	# 4x4 Emotion Verification Sheet (4 chars x 4 emotions, 384px each -> 1536x1536)
	var sheet := Image.create(384 * 4, 384 * 4, false, Image.FORMAT_RGBA8)
	_fill_checkerboard(sheet)

	for idx in range(CHAR_LIST.size()):
		var cid: String = CHAR_LIST[idx]
		var cfg: Dictionary = FighterData.get_char(cid)
		var glb_path := ProjectSettings.globalize_path("res://../fighters").path_join(cid).path_join("model.glb")
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(glb_path, st) != OK:
			push_error("Failed to load " + glb_path)
			continue
		var root := doc.generate_scene(st)
		vp.add_child(root)
		var mat_res := _apply_npr_portrait(root, cfg, cid)
		var cel_mats: Array = mat_res["all"]
		var face_mats: Array = mat_res["face"]
		var ap := _find_anim_player(root)
		var h: float = float(cfg.get("height_m", 1.54))
		var base_yaw := -76.0
		var head_center_y := h * (0.775 if cid == "yasuko" else 0.76)

		for e_idx in range(EMOTIONS.size()):
			var em: Dictionary = EMOTIONS[e_idx]
			var anim_name: String = str(em["anim"])
			var seek_t: float = float(em["seek"])
			# Mochiko's fighting idle raises her right hand directly in front of her face;
			# use poised victory frame at the exact same unified -76 deg camera yaw so her face is unobstructed!
			if e_idx == 0 and cid == "mochiko" and ap != null and ap.has_animation("victory"):
				anim_name = "victory"
				seek_t = 0.18
			root.rotation_degrees = Vector3(0.0, base_yaw + float(em["yaw_off"]), 0.0)
			key_light.light_color = em["key_tint"]
			var r_tint: Color = em["rim_tint"]
			var rim_col: Color = r_tint if r_tint.a > 0.1 else cfg["accent"]
			for sm in cel_mats:
				sm.set_shader_parameter("rim_color", rim_col)
				sm.set_shader_parameter("rim_intensity", float(em["rim_mult"]))
			var fidx: int = int(em.get("face_idx", 0))
			for fsm in face_mats:
				fsm.set_shader_parameter("face_eye_idx", fidx)
				fsm.set_shader_parameter("face_mouth_idx", fidx)

			if ap != null and ap.has_animation(anim_name):
				ap.play(anim_name)
				ap.seek(seek_t, true)
				ap.pause()

			var y_adj := float(em.get("y_off", 0.0))
			if e_idx == 2 and cid == "mebuki":
				y_adj += 0.22  # Mebuki leaps joyfully in her victory pose!

			# Auto-Framing Zero-Clip Guard: iteratively recenter X & pull camera back until hands/hair have >= 26px clean margin!
			var cur_z := float(em["cam_z"])
			var cur_x := 0.0
			var cur_y := head_center_y + y_adj
			var img: Image = null
			var pad_side := 26
			var pad_top := 22
			for _attempt in range(8):
				cam.global_position = Vector3(cur_x, cur_y + 0.03, cur_z)
				cam.look_at(Vector3(cur_x, cur_y - 0.03, 0.0), Vector3.UP)
				await get_tree().process_frame
				await get_tree().process_frame
				await RenderingServer.frame_post_draw

				img = vp.get_texture().get_image()
				if img.get_format() != Image.FORMAT_RGBA8:
					img.convert(Image.FORMAT_RGBA8)
				var b := _measure_alpha_bounds(img)
				var min_x: int = int(b["min_x"])
				var max_x: int = int(b["max_x"])
				var min_y: int = int(b["min_y"])
				var w_px := img.get_width()
				var left_ok := (min_x >= pad_side)
				var right_ok := (max_x <= w_px - 1 - pad_side)
				var top_ok := (min_y >= pad_top)
				if left_ok and right_ok and top_ok:
					break
				# Shift camera X toward the silhouette midpoint to minimize wasted empty space
				var half_w_world := cur_z * tan(deg_to_rad(cam.fov * 0.5))
				var mid_norm := ((float(min_x + max_x) * 0.5) / float(w_px) - 0.5) * 2.0
				if not left_ok or not right_ok:
					cur_x += mid_norm * half_w_world * 0.65
					cur_z += 0.24
				if not top_ok:
					cur_y += 0.04
					cur_z += 0.16

			var fb := _measure_alpha_bounds(img)
			print("[render_vn_busts] ", cid, str(em["suffix"]), " z=", snappedf(cur_z, 0.01), " x=", snappedf(cur_x, 0.01), " bounds=(L:", fb["min_x"], " R:", fb["max_x"], " T:", fb["min_y"], ")")
			var save_path := out_dir.path_join("vn_%s%s.png" % [cid, str(em["suffix"])])
			img.save_png(save_path)

			var thumb := img.duplicate()
			thumb.resize(384, 384, Image.INTERPOLATE_LANCZOS)
			sheet.blend_rect(thumb, Rect2i(0, 0, 384, 384), Vector2i(e_idx * 384, idx * 384))

		print("[render_vn_busts] Rendered 4 native RGBA emotion busts for ", cid)
		vp.remove_child(root)
		root.queue_free()
		await get_tree().process_frame

	var check_out := ProjectSettings.globalize_path("res://../../../output/fx-fighter/fx_vn_busts_emotions_4x4.png")
	DirAccess.make_dir_recursive_absolute(check_out.get_base_dir())
	sheet.save_png(check_out)
	print("[render_vn_busts] Saved 4x4 emotion verification sheet -> ", check_out)
	get_tree().quit(0)


func _fill_checkerboard(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var c1 := Color(0.14, 0.16, 0.22, 1.0)
	var c2 := Color(0.20, 0.23, 0.30, 1.0)
	for y in range(h):
		for x in range(w):
			var pick := ((x / 20) + (y / 20)) % 2 == 0
			img.set_pixel(x, y, c1 if pick else c2)


func _apply_npr_portrait(root_node: Node, cfg: Dictionary, cid: String) -> Dictionary:
	var mats: Array[ShaderMaterial] = []
	var face_mats: Array[ShaderMaterial] = []
	var face_tex: Texture2D = null
	var atlas_abs := ProjectSettings.globalize_path("res://assets/faces/face_atlas_%s.png" % cid)
	if FileAccess.file_exists(atlas_abs):
		var aimg := Image.new()
		if aimg.load(atlas_abs) == OK:
			aimg.generate_mipmaps()
			face_tex = ImageTexture.create_from_image(aimg)

	var outline_mat := ShaderMaterial.new()
	outline_mat.shader = OUTLINE_SHADER
	outline_mat.set_shader_parameter("outline_color", cfg["outline"])
	outline_mat.set_shader_parameter("outline_width_px", 0.95)

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root_node, meshes)
	for mi in meshes:
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var src_mat = mi.get_active_material(s)
			var sm := ShaderMaterial.new()
			sm.shader = NPR_SHADER
			sm.next_pass = outline_mat
			sm.set_shader_parameter("cel_bands", 3)
			sm.set_shader_parameter("shadow_threshold", 0.36)
			sm.set_shader_parameter("shadow_softness", 0.08)
			sm.set_shader_parameter("shadow_tint", Color(0.76, 0.72, 0.84))
			sm.set_shader_parameter("rim_color", cfg["accent"])
			sm.set_shader_parameter("rim_intensity", 0.24)
			sm.set_shader_parameter("tex_contrast", 1.0)
			sm.set_shader_parameter("tex_saturation", 1.02)
			sm.set_shader_parameter("lit_brightness", 1.02)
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
				sm.set_shader_parameter("face_eye_idx", 0)
				sm.set_shader_parameter("face_mouth_idx", 0)
				face_mats.append(sm)
			mi.set_surface_override_material(s, sm)
			mats.append(sm)
	return {"all": mats, "face": face_mats}


func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var f := _find_anim_player(c)
		if f:
			return f
	return null


func _collect_meshes(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_collect_meshes(c, out)
