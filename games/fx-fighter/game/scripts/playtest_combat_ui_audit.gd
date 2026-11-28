extends Node3D
const MainScript := preload("res://scripts/game_main.gd")
var _main: Node3D
var _out := "/Users/panzheng/Documents/vibe-games/output/fx-fighter/combat_ui_audit"
var _distort_fails := 0

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	_main = Node3D.new()
	_main.set_script(MainScript)
	add_child(_main)
	call_deferred("_run")

func _wait(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _audit_no_stretch(tag: String) -> void:
	var stack: Array[Node] = [_main._ui._ui_root]
	var checked := 0
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for ch in cur.get_children():
			stack.append(ch)
		if cur is TextureRect and cur.is_visible_in_tree():
			var tr := cur as TextureRect
			if tr.texture == null or tr.size.x < 4.0 or tr.size.y < 4.0:
				continue
			if tr.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED or tr.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED or tr.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT:
				checked += 1
				continue
			var nat_ar := float(tr.texture.get_width()) / maxf(1.0, float(tr.texture.get_height()))
			var cur_ar := tr.size.x / maxf(1.0, tr.size.y)
			var ratio_err := absf(cur_ar / nat_ar - 1.0)
			checked += 1
			if ratio_err > 0.045:
				_distort_fails += 1
				print("[DISTORT_FAIL] ", tag, " node=", tr.name, " nat_ar=", snappedf(nat_ar, 0.001), " cur_ar=", snappedf(cur_ar, 0.001), " err=", snappedf(ratio_err * 100.0, 0.1), "%")
	print("[ASPECT_AUDIT] ", tag, " checked=", checked, " fails=", _distort_fails)

func _grab(fn: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(_out.path_join(fn))
		print("[COMBAT_UI] Saved ", fn, " (", img.get_width(), "x", img.get_height(), ")")

func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 760))
	await _wait(6)
	_main._audio.set_muted(true)
	_main._start_training("kurumi", "mochiko", 2)
	_main._paused = true
	_main._ui._pause_overlay.visible = false
	_main._ui._banner_layer.visible = false
	_main._ui.training_panel.visible = false
	_main._p1.hp = _main._p1.max_hp * 0.72
	_main._p1.display_hp = _main._p1.max_hp * 0.86
	_main._p1.gray_hp = _main._p1.max_hp * 0.12
	_main._p1.meter = 225.0
	_main._p2.hp = _main._p2.max_hp * 0.34
	_main._p2.display_hp = _main._p2.max_hp * 0.56
	_main._p2.gray_hp = _main._p2.max_hp * 0.14
	_main._p2.meter = 140.0
	_main._p2.combo_dmg_taken = 4280.0
	_main._p1.combo_dmg_taken = 1650.0

	# 1. Combo Counter (12 HITS! + 4 HITS!) + COUNTER! + JUST GUARD! + Sprite Timer 78 + Floating Arcade Damage!
	_main._ui.update_hud(_main._p1, _main._p2, 78.0, 12, 4, 0.016)
	_main._ui.show_combat_callout("counter", true, "打康追击! -¥1420")
	_main._ui.show_combat_callout("just_guard", false, "精准防御 +28气!")
	_main._ui.spawn_floating_popup(Vector2(640, 320), "-¥1420", Color(1.0, 0.88, 0.26), 28)
	await _wait(16)
	_audit_no_stretch("01_combo_counter")
	await _grab("01_combo_and_counter.png")

	# 2. Special Skill Cast Ribbon + SLAM! Callout + Training ∞ Sprite Timer!
	_main._ui.training_panel.visible = true
	_main._ui.update_hud(_main._p1, _main._p2, 99.0, 0, 0, 0.65)
	_main._ui._p1_combo_box.visible = false
	_main._ui._p2_combo_box.visible = false
	_main._ui.show_combat_callout("slam", true, "过肩背投 -¥1150")
	_main._ui.show_combat_callout("throw_tech", false, "同按拆投!")
	_main._ui.show_skill_cast("V形反弹升龙拳", true, false)
	_main._ui.show_skill_cast("摊平取消 · 强行续连!", false, true)
	await _wait(16)
	_audit_no_stretch("02_skill_and_slam")
	await _grab("02_skill_cast_and_slam.png")

	# 3. Super Cut-In (Speedlines + 极·奥义发动!! 1:1 Sprite + Angry Bust!)
	_main._ui.training_panel.visible = false
	_main._ui._p1_callout_host.visible = false
	_main._ui._p2_callout_host.visible = false
	_main._ui._p1_skill_ribbon.visible = false
	_main._ui._p2_skill_ribbon.visible = false
	_main._ui.show_super_cutin("kurumi", "极 · 瑞郎黑天鹅一亿追证", true)
	await _wait(18)
	_audit_no_stretch("03_super_cutin")
	await _grab("03_super_cutin.png")
	_main._ui._cutin_layer.visible = false

	# 4. ROUND 1 Banner (1:1 ROUND + digit_1 sprite!)
	_main._ui.update_hud(_main._p1, _main._p2, 99.0, 0, 0, 0.016)
	_main._ui.show_banner("ROUND 1", "1P 福贺 久留美  VS  2P 小金 萌智子", 2.0, true)
	await _wait(16)
	_audit_no_stretch("04_round_1")
	await _grab("04_round_1_banner.png")

	# 5. FIGHT!! Banner
	_main._ui.show_banner("FIGHT!", "满仓开战！", 2.0, false)
	await _wait(16)
	_audit_no_stretch("05_fight")
	await _grab("05_fight_banner.png")

	# 6. K.O.!! Banner
	_main._ui.show_banner("LOSSCUT! 强制平仓!", "1P 福贺 久留美 胜利！", 2.0, true)
	await _wait(16)
	_audit_no_stretch("06_ko")
	await _grab("06_ko_banner.png")

	# 7. PHASE 2 + GUARD CRUSH + JUST DODGE
	_main._ui.show_banner("PHASE 2 · 行情突变暴走!", "小金 萌智子 释放全仓怒气！", 2.0, true)
	_main._ui.show_combat_callout("guard_crush", true, "破防大硬直!")
	_main._ui.show_combat_callout("just_dodge", false, "极限闪避 +25气!")
	await _wait(16)
	_audit_no_stretch("07_phase2")
	await _grab("07_phase2_and_callouts.png")

	# 8. Result Screen with Jeweled 1:1 RANK S Medal!
	_main._ui._banner_layer.visible = false
	_main._ui._p1_callout_host.visible = false
	_main._ui._p2_callout_host.visible = false
	_main._ui.show_chapter_result(true, 1, "第2话 · 布林带下的冷水", false, "S", {
		"total_dmg": 15840, "max_combo": 12, "just_guards": 4, "just_dodges": 2, "throws": 2, "elapsed": 21.8,
	})
	await _wait(18)
	_audit_no_stretch("08_result_s")
	await _grab("08_result_rank_s.png")

	print("[COMBAT_UI] ALL_DONE total_distort_fails=", _distort_fails)
	get_tree().quit(0)
