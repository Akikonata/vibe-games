extends Node3D
const MainScript := preload("res://scripts/game_main.gd")
var _main: Node3D
var _out := "/Users/panzheng/Documents/vibe-games/output/fx-fighter/ui_audit"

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
		print("[AUDIT] Saved ", fn, " (", img.get_width(), "x", img.get_height(), ")")

func _run() -> void:
	await _wait(6)
	_main._audio.set_muted(true)

	# 01. Title Screen
	_main._ui.show_title()
	await _wait(4)
	await _grab("01_title.png")

	# 02. Gallery Overlay
	_main._ui.open_gallery()
	await _wait(4)
	await _grab("02_gallery.png")
	_main._ui._gallery_overlay.visible = false

	# 03. PVE Story Select Screen
	_main._enter_story_select()
	await _wait(4)
	await _grab("03_story_select.png")

	# 04. Local PVP Setup Screen
	_main._enter_pvp_select()
	await _wait(4)
	await _grab("04_pvp_setup.png")

	# 05. Training Setup Screen
	_main._enter_training_select()
	await _wait(4)
	await _grab("05_training_setup.png")

	# 06. Battle HUD + Training Panel (partial HP & meter)
	_main._start_training("kurumi", "mochiko", 2)
	_main._paused = true
	_main._ui._pause_overlay.visible = false
	_main._ui._banner_layer.visible = false
	_main._p1.hp = _main._p1.max_hp * 0.68
	_main._p1.gray_hp = _main._p1.max_hp * 0.12
	_main._p1.display_hp = _main._p1.max_hp * 0.88
	_main._p1.meter = 186.0
	_main._p2.hp = _main._p2.max_hp * 0.36
	_main._p2.gray_hp = _main._p2.max_hp * 0.10
	_main._p2.display_hp = _main._p2.max_hp * 0.54
	_main._p2.meter = 120.0
	_main._ui.update_hud(_main._p1, _main._p2, 78.0, 6, 0, 0.016)
	await _wait(4)
	await _grab("06_battle_hud.png")

	# 07. Pause Menu (Move List)
	_main._ui.set_pause_visible(true, "kurumi", "yakuza", "pbr_fighting", "ultra")
	await _wait(4)
	await _grab("07_pause_movelist.png")

	# 08. Pause Menu (Rebind View)
	_main._ui._pause_right_mode_btn.pressed.emit()
	await _wait(4)
	await _grab("08_pause_rebind.png")
	_main._ui._pause_overlay.visible = false

	# 09. Banner & Super Cut-In
	_main._ui.training_panel.visible = false
	_main._ui.show_banner("ROUND 1", "1P 福贺 久留美  VS  2P 小金 萌智子", 2.0, true)
	await _wait(3)
	await _grab("09_banner.png")
	_main._ui._banner_layer.visible = false
	_main._ui.show_super_cutin("kurumi", "极 · 瑞郎黑天鹅一亿追证", true)
	await _wait(3)
	await _grab("10_super_cutin.png")
	_main._ui._cutin_layer.visible = false

	# 11. Result Overlay (Victory with S Rank + Next Ch)
	_main._ui.show_chapter_result(true, 1, "第2话 · 布林带下的冷水", false, "S", {
		"total_dmg": 15200, "max_combo": 9, "just_guards": 3, "just_dodges": 2, "throws": 2, "elapsed": 24.5
	})
	await _wait(4)
	await _grab("11_result_victory.png")
	_main._ui._result_overlay.visible = false

	# 12. VN Dialogue + Ultrawide (1680x720) Distortion Test!
	get_window().size = Vector2i(1680, 720)
	await _wait(5)
	_main._ui.start_vn_dialogue("kurumi", "mochiko", "第2话 · 布林带下的冷水", [
		{"side": "boss", "name": "小金 萌智子", "emotion": "normal", "text": "……天真。没有纪律的交易者，在 ±2σ 之外只会被市场无情吞噬。让我替市场给你上一课吧。"}
	])
	for _i in range(60):
		_main._ui.step_vn(0.05)
	await _wait(4)
	await _grab("12_vn_ultrawide.png")

	# 13. Battle HUD in Ultrawide (1680x720)
	_main._ui._vn_overlay.visible = false
	_main._ui._hud_screen.visible = true
	_main._ui.update_hud(_main._p1, _main._p2, 78.0, 6, 0, 0.016)
	await _wait(4)
	await _grab("13_hud_ultrawide.png")

	get_tree().quit(0)
