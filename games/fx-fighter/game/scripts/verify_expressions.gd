extends Node3D
## Verifies all 4 fighters across 5 live anime facial expressions (talking, happy, angry, surprised, panic)
## AND verifies post-battle Mebuki head pose stability (120 frames after VICTORY!).

const FighterActorScene := preload("res://scripts/fighter_actor.gd")

func _ready() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(384, 384)
	vp.transparent_bg = false
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	add_child(vp)

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.18, 0.22, 0.30, 1.0)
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

	var chars := ["kurumi", "mochiko", "mebuki", "yasuko"]
	var emos := ["normal", "happy", "angry", "surprised", "panic", "blink"]
	var sheet := Image.create(384 * emos.size(), 384 * chars.size(), false, Image.FORMAT_RGBA8)

	for r in range(chars.size()):
		var cid: String = chars[r]
		var f := FighterActor.new()
		vp.add_child(f)
		f.setup(0, cid, {"rim_color": Color(1.0, 0.75, 0.88), "shadow_tint": Color(0.74, 0.70, 0.82)})
		print("[EXPR_VERIFY] ", cid, " face_mats=", f._face_cel_mats.size(), " atlas=", f._face_atlas_tex != null)
		f.pos_x = 0.0; f.pos_y = 0.0; f.pos_z = 0.0; f.position = Vector3.ZERO
		f.yaw_rad = -1.42  # Slightly angled 3/4 facing camera (+Z)
		f._sync_transform()
		var h: float = float(FighterData.get_char(cid).get("height_m", 1.54))

		for c in range(emos.size()):
			var emo: String = emos[c]
			f.state = FighterActor.State.IDLE
			f._vn_blink_cd = 9.0
			f._vn_blink_t = 0.0
			# Step 12 real frames so AnimationPlayer + step_vn_acting stay 100% in lockstep!
			for step_i in range(12):
				await get_tree().process_frame
				f.state_frame += 1
				f._update_animation()
				if emo == "blink":
					f.step_vn_acting(1.0 / 30.0, true, "normal", false, 0.25 + step_i * 0.03)
					var closed_m := 5 if cid == "mebuki" else 0
					f._set_face_atlas_expr(5, closed_m, 1.0, 1.0)
				elif emo == "normal":
					f.step_vn_acting(1.0 / 30.0, true, "normal", true, 0.25 + step_i * 0.03)
					var open_m := 0 if cid == "mebuki" else 5
					f._set_face_atlas_expr(0, open_m, 1.0, 1.0)
				else:
					# Freeze on iconic open emotion beat so full expression eyes + mouth are verified cleanly
					f.step_vn_acting(1.0 / 30.0, true, emo, false, 0.25 + step_i * 0.03)
			cam.position = Vector3(0.0, h * 0.84, 1.06)
			cam.look_at(Vector3(0.0, h * 0.82, 0.0), Vector3.UP)
			await RenderingServer.frame_post_draw
			var img := vp.get_texture().get_image()
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(img, Rect2i(0, 0, 384, 384), Vector2i(c * 384, r * 384))

		# Extra regression check on Mebuki: run 120 frames of step_vn_acting after VICTORY finishes!
		if cid == "mebuki":
			f.state = FighterActor.State.VICTORY
			for k in range(120):
				f.state_frame += 1
				f._update_animation()
				f.step_vn_acting(1.0 / 60.0, true, "happy", true, k / 60.0)
			var hid := f._skeleton.find_bone("Head")
			var h_euler := f._skeleton.get_bone_pose_rotation(hid).get_euler()
			print("[HEAD_STABILITY] Mebuki after 120 frames post-VICTORY Head euler deg=", Vector3(rad_to_deg(h_euler.x), rad_to_deg(h_euler.y), rad_to_deg(h_euler.z)))

		f.queue_free()
		await get_tree().process_frame

	var out_path := ProjectSettings.globalize_path("res://../../../output/fx-fighter/fx_facial_expressions_4x5.png")
	sheet.save_png(out_path)
	print("[EXPR_VERIFY] Saved -> ", out_path)
	get_tree().quit()
