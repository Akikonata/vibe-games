extends Node3D
const MainScript := preload("res://scripts/game_main.gd")
var _main: Node3D
var _out := "/Users/panzheng/Documents/vibe-games/output/fx-fighter/ui_fix_verify"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	_main = Node3D.new()
	_main.set_script(MainScript)
	add_child(_main)
	call_deferred("_run")

func _wait(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _grab(fn: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(_out.path_join(fn))
		print("[UI_VERIFY] Saved ", fn)

func _run() -> void:
	await _wait(6)
	_main._audio.set_muted(true)
	# 1. Title screen
	_main._ui.show_title()
	await _wait(4)
	await _grab("01_title.png")

	# 2. Battle HUD with realistic partial HP, gray HP, trailing damage, and mid-level super meters
	_main._start_training("kurumi", "mochiko", 2)
	_main._paused = true
	_main._ui._pause_overlay.visible = false
	_main._ui._banner_layer.visible = false
	await _wait(3)
	_main._p1.hp = _main._p1.max_hp * 0.66
	_main._p1.gray_hp = _main._p1.max_hp * 0.12
	_main._p1.display_hp = _main._p1.max_hp * 0.86
	_main._p1.meter = 186.0
	_main._p2.hp = _main._p2.max_hp * 0.34
	_main._p2.gray_hp = _main._p2.max_hp * 0.10
	_main._p2.display_hp = _main._p2.max_hp * 0.56
	_main._p2.meter = 114.0
	_main._ui.update_hud(_main._p1, _main._p2, 82.0, 5, 0, 0.016)
	await _wait(3)
	await _grab("02_battle_hud_mid.png")

	# 3. Pause Menu overlay
	_main._ui.set_pause_visible(true, "kurumi", "yakuza", "pbr_nextgen", "ultra")
	await _wait(3)
	await _grab("03_pause_menu.png")
	_main._ui._pause_overlay.visible = false

	# 4. Live 3D VN Dialogue (real 3D rigged fighters with live micro-expressions, lip-sync & portrait cinema camera!)
	_main._paused = false
	_main._mode = _main.Mode.PRE_STORY
	_main._ui.start_vn_dialogue("kurumi", "mochiko", "第2话 · 布林带下的冷水", [
		{"side": "p1", "name": "福贺 久留美", "emotion": "surprised", "text": "止损？只要浮亏扛过去，汇率总会反弹回来的吧！"},
		{"side": "boss", "name": "小金 萌智子", "emotion": "chin_up", "text": "……天真。没有纪律的交易者，在 ±2σ 之外只会被市场无情吞噬。让我替市场给你上一课吧。"},
	])
	for _i in range(28):
		await _wait(1)
	await _grab("04_vn_dialogue.png")
	# Switch to Mochiko speaking with proud chin-up micro-expression + cinema reverse-shot glide!
	_main._ui.advance_vn()  # finish typing line 1
	_main._ui.advance_vn()  # advance to Mochiko line 2
	for _i in range(36):
		await _wait(1)
	await _grab("04b_vn_dialogue_mochiko.png")
	_main._paused = true
	_main._ui._vn_overlay.visible = false
	_main._ui._hud_screen.visible = true
	_main._ui.training_panel.visible = false

	# 5. Interactive Slap Hit (Kurumi forehand slap -> Mochiko cheek-whip reaction!)
	_main._p1.reset_for_round(Vector3(-0.48, 0.0, 0.0), Vector3(0.48, 0.0, 0.0))
	_main._p2.reset_for_round(Vector3(0.48, 0.0, 0.0), Vector3(-0.48, 0.0, 0.0))
	_main._camera.position = Vector3(0.0, 1.38, 2.75)
	_main._camera.look_at(Vector3(0.0, 0.96, 0.0), Vector3.UP)
	_main._stage.update_camera_cutaway(_main._camera.global_position)
	_main._p1.start_move("punch", _main._p2)
	var slap_mv: Dictionary = _main._p1.char_cfg["moves"]["punch"]
	_main._p2.receive_hit(slap_mv, _main._p1, false)
	_main._p1._update_animation()
	_main._p2._update_animation()
	if _main._p1._anim_player != null:
		_main._p1._anim_player.seek(0.115, true)
	if _main._p2._anim_player != null:
		_main._p2._anim_player.seek(0.10, true)
	await _wait(2)
	await _grab("05_slap_interaction.png")

	# 6. Paired Two-Character Judo Shoulder Throw (Apex over shoulder!)
	_main._p1.reset_for_round(Vector3(-0.35, 0.0, 0.0), Vector3(0.45, 0.0, 0.0))
	_main._p2.reset_for_round(Vector3(0.45, 0.0, 0.0), Vector3(-0.35, 0.0, 0.0))
	var th_mv: Dictionary = _main._p1.char_cfg["moves"]["throw"]
	_main._p1.start_paired_throw(_main._p2, th_mv)
	_main._p1._update_animation()
	_main._p2._update_animation()
	if _main._p1._anim_player != null:
		_main._p1._anim_player.seek(24.0 / 60.0, true)
	if _main._p2._anim_player != null:
		_main._p2._anim_player.seek(24.0 / 60.0, true)
	_main._camera.position = Vector3(-0.1, 1.48, 3.05)
	_main._camera.look_at(Vector3(0.0, 1.05, 0.0), Vector3.UP)
	await _wait(2)
	await _grab("06_paired_throw_apex.png")

	get_tree().quit(0)
