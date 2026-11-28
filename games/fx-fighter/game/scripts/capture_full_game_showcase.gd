extends Node
## Live 6-Panel Complete Maturity Verification Showcase for 《格斗！Fx战士！》
## Captures:
##   1) Cute Anime Title Screen   2) Local PVP Dual Setup   3) VN Dialogue on v2.0 Dorm Room
##   4) Training Mode Telemetry   5) Super Anime Cut-In + Combat HUD   6) Pause Menu & Move List

const MAIN_SCENE := preload("res://scenes/main.tscn")


func _ready() -> void:
	var game := MAIN_SCENE.instantiate()
	add_child(game)

	var pw := 640
	var ph := 380
	var sheet := Image.create(pw * 3, ph * 2, false, Image.FORMAT_RGBA8)

	# 1. Cute Anime Title Screen
	await _wait_frames(8)
	_blit(sheet, await _grab(), 0, 0, pw, ph)

	# 2. Local PVP Setup Screen (with live v2.0 Shinjuku Street behind!)
	game._enter_pvp_select()
	await _wait_frames(10)
	_blit(sheet, await _grab(), pw, 0, pw, ph)

	# 3. Pre-Battle VN Story Dialogue on v2.0 Dorm Trading Room (Native Zero-Background Busts!)
	game._start_story_chapter("kurumi", 0)
	await _wait_frames(10)
	_blit(sheet, await _grab(), pw * 2, 0, pw, ph)

	# 4. Training Mode (v2.0 Campus Cafe + Live Input History + Frame Data + Combo Telemetry!)
	game._start_training("kurumi", "mebuki", 1)
	await _wait_frames(8)
	game._p1_buf.feed({"punch": true}, Vector2(1, 0))
	game._p1_buf.feed({"kick": true}, Vector2(1, 0))
	game._p1_buf.feed({"special": true}, Vector2(0, 1))
	game._p1.last_move_name = "V形反弹升龙拳"
	game._p1.last_startup = 6; game._p1.last_active = 10; game._p1.last_recovery = 20; game._p1.last_frame_adv = +14
	game._p2.combo_taken = 4; game._p2.combo_dmg_taken = 3120.0; game._max_p1_combo = 4
	game._ui.training_panel.update_telemetry(game._p1, game._p2, game._p1_buf, 4)
	await _wait_frames(6)
	_blit(sheet, await _grab(), 0, ph, pw, ph)

	# 5. Local PVP Tekken-8 Dual 3D Camera Combat + Floating Popups + Super Cut-In!
	game._start_pvp_match("kurumi", "yasuko", 5, 2)
	await _wait_frames(6)
	game._mode = game.Mode.FIGHT
	game._p1_wins = 1
	game._ui._banner_layer.visible = false
	game._ui.show_battle("kurumi", game._cur_ch, true, 2, 1, 0, false)
	game._ui.show_super_cutin("kurumi", "极 · 瑞郎黑天鹅一亿追证", true)
	game._ui.spawn_floating_popup(Vector2(760, 210), "COUNTER! -¥1340", Color(1.0, 0.88, 0.25), 26)
	game._ui.spawn_floating_popup(Vector2(480, 240), "★ JUST GUARD! +28气", Color(0.38, 0.96, 1.0), 22)
	await _wait_frames(8)
	_blit(sheet, await _grab(), pw, ph, pw, ph)

	# 6. Pause Menu + Full Move List + Audio/Camera/Shader Settings!
	game._ui._cutin_layer.visible = false
	game._set_paused(true)
	await _wait_frames(6)
	_blit(sheet, await _grab(), pw * 2, ph, pw, ph)

	var out_p := ProjectSettings.globalize_path("res://../../../output/fx-fighter/fx_mature_6panel_showcase.png")
	DirAccess.make_dir_recursive_absolute(out_p.get_base_dir())
	sheet.save_png(out_p)
	print("[capture_showcase] Saved 6-panel mature showcase -> ", out_p)
	get_tree().quit(0)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	return img


func _blit(dst: Image, src: Image, ox: int, oy: int, w: int, h: int) -> void:
	src.resize(w, h, Image.INTERPOLATE_BILINEAR)
	dst.blit_rect(src, Rect2i(0, 0, w, h), Vector2i(ox, oy))
