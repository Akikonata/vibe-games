extends Node3D
## Live Metal 4.0 Visual Showcase (v4.0) for 《格斗！Fx战士！》
## Captures 6 frames proving ZZZ 60fps Fluid Motion, Live Bone Ribbon Trails,
## True 3D Mesh Afterimages, and all 4 Heroines' Bespoke Anime VFX (zero primitive Torus/Box look!)

const MainScript := preload("res://scripts/game_main.gd")

var _main: Node3D
var _out_dir := "/Users/panzheng/Documents/vibe-games/output/fx-fighter/v4_anim_vfx_frames"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_main = Node3D.new()
	_main.set_script(MainScript)
	add_child(_main)
	call_deferred("_run_capture")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _grab(fname: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(_out_dir.path_join(fname))
		print("[V4_CAP] Saved ", fname, " (", img.get_width(), "x", img.get_height(), ")")


func _prep_stage(p1_id: String, p2_id: String, stage_idx: int, p1_pos: Vector3, p2_pos: Vector3) -> void:
	_main._start_training(p1_id, p2_id, stage_idx)
	_main._ui.training_panel.visible = false
	_main._ui._banner_layer.visible = false
	_main._stage.set_stage_shader_mode("pbr_fighting")
	_main._stage.set_quality_preset("ultra", _main._camera)
	_main._postfx.set_quality_preset("ultra")
	_main._p1.reset_for_round(p1_pos, p2_pos)
	_main._p2.reset_for_round(p2_pos, p1_pos)
	_main._mode = _main.Mode.ROUND_INTRO
	_main._phase_timer = 99.0


func _set_cam(pos: Vector3, look: Vector3) -> void:
	_main._camera.position = pos
	_main._camera.look_at(look, Vector3.UP)
	_main._stage.update_camera_cutaway(_main._camera.global_position)


func _run_capture() -> void:
	await _wait_frames(6)
	_main._audio.set_muted(true)

	# 1. KURUMI: Spiral Vortex Shoryu + K-Line Glyphs + Sakura Petals + Ground Crack + Bone Hand Ribbon Trail!
	_prep_stage("kurumi", "yasuko", 2, Vector3(-0.70, 0.0, 0.25), Vector3(0.85, 0.0, -0.25))
	_set_cam(Vector3(0.25, 1.85, 4.15), Vector3(0.10, 1.25, 0.0))
	_main._p1.start_move("special", _main._p2)
	for _f in range(10):
		_main._p1.step_logic({"move_vec": Vector3.ZERO}, _main._p2, _main._vfx, func(_a, _b, _c): pass, func(_a, _b): pass)
		_main._vfx.step(1.0 / 60.0, [_main._p1, _main._p2], func(_a, _b, _c, _d): pass)
		await _wait_frames(1)
	_main._vfx.spawn_hit_spark(Vector3(0.35, 1.15, 0.0), "kurumi_shoryu", false, true)
	await _wait_frames(3)
	await _grab("01_kurumi_vortex_shoryu.png")

	# 2. MOCHIKO: Holographic Hex Bollinger Rune Field + 3D Starburst Orb + Spiral Railgun!
	_prep_stage("mochiko", "yasuko", 3, Vector3(-1.45, 0.0, 0.30), Vector3(1.55, 0.0, -0.30))
	_set_cam(Vector3(0.0, 2.05, 4.65), Vector3(0.0, 1.15, -0.5))
	var mfwd: Vector3 = _main._p1.get_fwd_3d()
	_main._p1.meter = 300.0
	_main._p1.start_move("super", _main._p2)
	_main._vfx.spawn_bollinger_zone(0, Vector3(0.20, 0.0, 0.0))
	_main._vfx.spawn_bollinger_projectile(0, Vector3(-0.20, 1.10, 0.15), mfwd, {"proj_speed": 0.0})
	_main._vfx.spawn_signature_vfx("super_mochiko", _main._p1.get_pos_3d(), mfwd)
	for _f in range(14):
		_main._p1.step_logic({"move_vec": Vector3.ZERO}, _main._p2, _main._vfx, func(_a, _b, _c): pass, func(_a, _b): pass)
		await _wait_frames(1)
	await _grab("02_mochiko_hex_railgun.png")

	# 3. MEBUKI: Golden Multi-Angle Crescent Flurry + Yen Coins + True 3D Skinned Mesh Afterimages!
	_prep_stage("mebuki", "kurumi", 4, Vector3(-1.25, 0.0, 0.35), Vector3(1.05, 0.0, -0.30))
	_set_cam(Vector3(0.15, 1.88, 4.10), Vector3(0.0, 1.10, 0.0))
	_main._p1.passive_val = 3.0
	_main._p1.start_move("special", _main._p2)
	for f in range(14):
		_main._p1.step_logic({"move_vec": Vector3.ZERO}, _main._p2, _main._vfx, func(_a, _b, _c): pass, func(_a, _b): pass)
		if f in [3, 7, 11]:
			_main._vfx.spawn_mesh_afterimage(_main._p1.capture_posed_mesh_snapshots(), Color(1.0, 0.82, 0.22), 0.55)
		await _wait_frames(1)
	_main._vfx.spawn_signature_vfx("super_mebuki", _main._p1.get_pos_3d(), _main._p1.get_fwd_3d())
	await _wait_frames(3)
	await _grab("03_mebuki_gold_afterimages.png")

	# 4. YASUKO: Wicked Crimson Ink-Brush X-Slashes + Warning Hazard Floor Trap + Starburst Impact!
	_prep_stage("yasuko", "mochiko", 5, Vector3(-0.85, 0.0, 0.25), Vector3(0.95, 0.0, -0.25))
	_set_cam(Vector3(0.20, 1.95, 4.35), Vector3(0.05, 1.12, 0.0))
	_main._p1.start_move("special", _main._p2)
	var yfwd: Vector3 = _main._p1.get_fwd_3d()
	_main._vfx.spawn_affiliate_trap(0, Vector3(0.55, 0.0, 0.45), {})
	_main._vfx.spawn_signature_vfx("super_yasuko", _main._p1.get_pos_3d(), yfwd)
	for _f in range(11):
		_main._p1.step_logic({"move_vec": Vector3.ZERO}, _main._p2, _main._vfx, func(_a, _b, _c): pass, func(_a, _b): pass)
		await _wait_frames(1)
	await _grab("04_yasuko_crimson_trap.png")

	# 5. COMBAT JUICE: 3D Crossed Starburst Hit + Hexagonal Just Guard Barrier + Ground Cracks!
	_prep_stage("kurumi", "mebuki", 1, Vector3(-0.70, 0.0, 0.25), Vector3(0.70, 0.0, -0.25))
	_set_cam(Vector3(0.15, 1.80, 3.85), Vector3(0.0, 1.05, 0.0))
	_main._p1.start_move("kick", _main._p2)
	_main._p2.state = FighterActor.State.GUARD
	_main._p2.is_crouching_guard = false
	for _f in range(10):
		_main._p1.step_logic({"move_vec": Vector3.ZERO}, _main._p2, _main._vfx, func(_a, _b, _c): pass, func(_a, _b): pass)
		_main._p2.step_logic({"move_vec": Vector3.ZERO, "guard": true}, _main._p1, _main._vfx, func(_a, _b, _c): pass, func(_a, _b): pass)
		await _wait_frames(1)
	_main._vfx.spawn_just_guard_ring(Vector3(0.38, 0.0, -0.05))
	_main._vfx.spawn_hit_spark(Vector3(0.20, 1.05, 0.0), "hit_pink", false, true)
	await _wait_frames(3)
	await _grab("05_starburst_justguard_kick.png")

	# 6. FLUID 60FPS MOTION: Low-Kick Sweep Crescent + Crouch Guard + 3D Mesh Dodge Afterimages!
	_prep_stage("kurumi", "mochiko", 0, Vector3(-0.95, 0.0, 0.35), Vector3(0.85, 0.0, -0.20))
	_set_cam(Vector3(0.25, 1.72, 3.95), Vector3(0.0, 0.90, 0.0))
	_main._p1.start_dodge(Vector3(1.0, 0.0, -0.3), _main._p2, _main._vfx)
	for f in range(8):
		_main._p1.step_logic({"move_vec": Vector3.ZERO}, _main._p2, _main._vfx, func(_a, _b, _c): pass, func(_a, _b): pass)
		if f == 4:
			_main._vfx.spawn_mesh_afterimage(_main._p1.capture_posed_mesh_snapshots(), Color(1.0, 0.45, 0.78), 0.55)
		await _wait_frames(1)
	_main._p1.state = FighterActor.State.IDLE
	_main._p1.start_move("low_kick", _main._p2)
	_main._p2.state = FighterActor.State.GUARD
	_main._p2.is_crouching_guard = true
	for _f in range(9):
		_main._p1.step_logic({"move_vec": Vector3.ZERO}, _main._p2, _main._vfx, func(_a, _b, _c): pass, func(_a, _b): pass)
		_main._p2.step_logic({"move_vec": Vector3.ZERO, "guard": true, "crouch_guard": true}, _main._p1, _main._vfx, func(_a, _b, _c): pass, func(_a, _b): pass)
		await _wait_frames(1)
	await _wait_frames(2)
	await _grab("06_dodge_ghosts_lowkick_crouchguard.png")

	print("[V4_CAP] ALL 6 V4 ACTION & VFX SHOWCASE FRAMES CAPTURED!")
	get_tree().quit(0)
