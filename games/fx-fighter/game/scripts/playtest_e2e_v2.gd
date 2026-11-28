extends Node3D
## Live Metal End-to-End Self-Playtest & Visual Verification Harness (v2.0)
## Drives the real `main.tscn` through EVERY new UI screen, canon stage, and combat mechanic,
## compositing two high-res 2x2 verification sheets for direct visual inspection!

const MAIN_SCENE := preload("res://scenes/main.tscn")


func _ready() -> void:
	var game = MAIN_SCENE.instantiate()
	add_child(game)
	await _wait_frames(8)

	var out_dir := ProjectSettings.globalize_path("res://../../../output/fx-fighter")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var ui_panels: Array[Image] = []
	var combat_panels: Array[Image] = []

	# === SHEET A: UI, GALLERY, VN EMOTIONS/TYPEWRITER, PAUSE REBIND, RESULT STATS ===
	# A1: Title + Gallery Modal (Kurumi angry emotion bust)
	game._ui.open_gallery()
	game._ui._gal_char = "kurumi"
	game._ui._gal_emo = "angry"
	game._ui._refresh_gallery()
	await _wait_frames(6)
	ui_panels.append(await _snap())
	game._ui._gallery_overlay.visible = false

	# A2: Story Ch.1 VN Dialogue in Kurumi's Dorm (with Typewriter completed + Panic/Angry emotion bust!)
	game._start_story_chapter("kurumi", 0)
	await _wait_frames(6)
	game._ui.advance_vn()  # finish line 0 typewriter
	game._ui.advance_vn()  # move to line 1 (Mebuki)
	game._ui.advance_vn()  # complete line 1
	game._ui.advance_vn()  # move to line 2 (Kurumi panic!)
	game._ui.advance_vn()  # complete line 2 full text
	await _wait_frames(6)
	ui_panels.append(await _snap())

	# A3: Pause Menu + 1P Custom Key Rebind Panel
	game._ui._finish_vn()
	game._phase_timer = 0.0
	game._mode = game.Mode.FIGHT
	await _wait_frames(4)
	game._set_paused(true)
	game._ui._pause_rebind_box.visible = true
	game._ui._pause_movelist_lbl.visible = false
	game._ui._pause_right_mode_btn.text = "📖 切换：角色出招表"
	game._ui._refresh_rebind_buttons()
	await _wait_frames(5)
	ui_panels.append(await _snap())
	game._set_paused(false)

	# A4: Expanded Result Screen (RANK S + Full Combat Stats Breakdown)
	game._ui.show_chapter_result(true, 0, "第1话 · 午夜第一张多单", false, "S", {
		"total_dmg": 14820, "max_combo": 7, "just_guards": 3, "just_dodges": 2, "throws": 2, "elapsed": 24.6
	})
	await _wait_frames(5)
	ui_panels.append(await _snap())

	# === SHEET B: 4 CANON-FAITHFUL STAGES + MATERIALIZED PASSIVES + NEW ANIMATIONS ===
	# B1: Campus Cafe (ZERO monitors!) + Mochiko Bollinger Slow Zone + Limb Trail
	game._start_pvp_match("mochiko", "kurumi", 1, 2)
	game._mode = game.Mode.FIGHT
	game._ui._banner_layer.visible = false
	game._p1.pos_x = -1.3; game._p1.pos_z = 0.2
	game._p2.pos_x = 1.1; game._p2.pos_z = -0.2
	game._vfx.spawn_bollinger_zone(0, Vector3(0.4, 0.0, 0.0))
	game._vfx.spawn_bollinger_projectile(0, Vector3(-0.3, 1.05, 0.0), Vector3(1, 0, 0), game._p1.char_cfg["moves"]["special"])
	game._p1.start_move("special", game._p2)
	game._p1.state_frame = 10
	game._p1._update_animation()
	await _wait_frames(8)
	combat_panels.append(await _snap())

	# B2: Tokyo Exchange (Giant K-Line Wall!) + Kurumi BPM>=140 Crimson Vignette + Shoryu Juggle!
	game._start_story_chapter("kurumi", 4)  # Stage 3 = Tokyo Exchange
	game._ui._finish_vn()
	game._mode = game.Mode.FIGHT
	game._ui._banner_layer.visible = false
	game._p1.passive_val = 165.0  # Triggers Crimson Heartbeat Vignette!
	game._p1.pos_x = -0.8; game._p1.pos_z = 0.3
	game._p2.pos_x = 0.5; game._p2.pos_z = -0.1; game._p2.pos_y = 0.95
	game._p1.start_move("special", game._p2)
	game._p1.state_frame = 9
	game._p1._update_animation()
	game._p2.state = FighterActor.State.HITSTUN; game._p2.juggle_count = 2; game._p2.combo_taken = 4
	game._p2._sync_transform(); game._p2._update_animation()
	game._vfx.spawn_signature_vfx("kurumi_shoryu", game._p1.get_pos_3d(), game._p1.get_fwd_3d())
	game._vfx.spawn_limb_trail(game._p1.get_pos_3d(), game._p1.get_fwd_3d(), Color(1.0, 0.48, 0.72), "special")
	await _wait_frames(8)
	combat_panels.append(await _snap())

	# B3: Shinjuku Rainy Street + Yasuko Affiliate Floor Trap + Wall Break Debris + Puddle Splash!
	game._start_pvp_match("yasuko", "mebuki", 2, 2)
	game._mode = game.Mode.FIGHT
	game._ui._banner_layer.visible = false
	game._p1.pos_x = -1.2; game._p1.pos_z = 0.1
	game._p2.pos_x = 1.2; game._p2.pos_z = -0.1
	game._vfx.spawn_affiliate_trap(0, Vector3(0.2, 0.0, 0.0), game._p1.char_cfg["moves"]["trap_blast"])
	game._vfx.spawn_wall_break_debris(Vector3(2.0, 1.0, -0.5), Color(1.0, 0.36, 0.66))
	game._vfx.spawn_puddle_splash(game._p1.get_pos_3d())
	game._p1.start_move("low_kick", game._p2)
	game._p1.state_frame = 9
	game._p1._update_animation()
	await _wait_frames(8)
	combat_panels.append(await _snap())

	# B4: Karaoke Bar (Disco Ball + Mic Stage!) + PVP BO3 Tekken Dual Camera + Mebuki Overhead + Afterimage!
	game._start_pvp_match("mebuki", "yasuko", 4, 2)
	game._p1_wins = 1
	game._begin_pvp_round(true)
	game._mode = game.Mode.FIGHT
	game._ui._banner_layer.visible = false
	game._p1.passive_val = 3.0
	game._p1.pos_x = -0.9; game._p1.pos_z = 0.2
	game._p2.pos_x = 0.9; game._p2.pos_z = -0.2
	game._vfx.spawn_speed_afterimage(Vector3(-1.5, 0.0, 0.2), Vector3(1, 0, 0), Color(1.0, 0.80, 0.22))
	game._vfx.spawn_limb_trail(game._p1.get_pos_3d(), game._p1.get_fwd_3d(), Color(1.0, 0.78, 0.24), "overhead")
	game._p1.start_move("overhead", game._p2)
	game._p1.state_frame = 14
	game._p1._update_animation()
	await _wait_frames(8)
	combat_panels.append(await _snap())

	_save_2x2(ui_panels, out_dir.path_join("fx_v2_playtest_ui_and_vn.png"))
	_save_2x2(combat_panels, out_dir.path_join("fx_v2_playtest_combat_and_stages.png"))
	print("[playtest_e2e_v2] ALL 8 LIVE METAL PLAYTEST FRAMES CAPTURED CLEANLY!")
	get_tree().quit(0)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _snap() -> Image:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img


func _save_2x2(imgs: Array[Image], out_path: String) -> void:
	if imgs.size() < 4:
		return
	var pw := 960
	var ph := 540
	var sheet := Image.create(pw * 2, ph * 2, false, Image.FORMAT_RGBA8)
	for i in range(4):
		var c := imgs[i].duplicate()
		c.resize(pw, ph, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(c, Rect2i(0, 0, pw, ph), Vector2i((i % 2) * pw, (i / 2) * ph))
	sheet.save_png(out_path)
	print("[playtest_e2e_v2] Saved -> ", out_path)
