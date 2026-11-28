extends Node3D
## Live Metal Next-Gen Rendering Showcase Capture (v3.0) for 《格斗！Fx战士！》
## Captures:
##   1. 6 Stages in Next-Gen Hybrid PBR (`ultra`) with live fighters, ground shadows, live K-Line/neon screens & graphics
##   2. 4 Combat VFX & Post-FX shots:
##      - Energy Slash + GPU Sparks + Dynamic OmniLight PBR Floor Reflection
##      - Mochiko Bollinger Energy Aura Zone + Moving Orb Light
##      - Super Flash with Anime Impact Frame + Radial Speed Lines + Shockwave (verifying HUD is crisp & un-inverted!)
##      - Pause Menu showing Next-Gen Quality Preset toggle (`次世代极致 (Ultra)`)

const MainScript := preload("res://scripts/game_main.gd")

var _main: Node3D
var _out_dir := "/Users/panzheng/Documents/vibe-games/output/fx-fighter/nextgen_v3_frames"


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
		print("[NEXTGEN_CAP] Saved ", fname, " (", img.get_width(), "x", img.get_height(), ")")


func _run_capture() -> void:
	await _wait_frames(8)
	_main._audio.set_muted(true)
	# Force Next-Gen Hybrid PBR + Ultra Quality
	_main._stage.set_stage_shader_mode("pbr_fighting")
	_main._stage.set_quality_preset("ultra", _main._camera)
	_main._postfx.set_quality_preset("ultra")

	# --- PART 1: Capture all 6 stages in Next-Gen Hybrid PBR ---
	var stage_setups := [
		[0, "kurumi", "mochiko", "01_dorm.png", Vector3(-1.35, 0.0, 0.55), Vector3(1.35, 0.0, -0.55), Vector3(2.35, 1.92, 4.15), Vector3(-1.2, 1.38, -2.0)],
		[1, "kurumi", "mebuki", "02_cafe.png", Vector3(-1.35, 0.0, 0.45), Vector3(1.35, 0.0, -0.45), Vector3(1.45, 1.92, 4.45), Vector3(-0.8, 1.38, -2.4)],
		[2, "yasuko", "kurumi", "03_shinjuku.png", Vector3(-1.4, 0.0, 0.4), Vector3(1.4, 0.0, -0.4), Vector3(0.45, 2.05, 5.25), Vector3(0.0, 1.85, -2.6)],
		[3, "mochiko", "yasuko", "04_exchange.png", Vector3(-1.5, 0.0, 0.4), Vector3(1.5, 0.0, -0.4), Vector3(0.0, 2.02, 4.75), Vector3(0.0, 1.55, -2.4)],
		[4, "mebuki", "kurumi", "05_karaoke.png", Vector3(-1.3, 0.0, 0.5), Vector3(1.3, 0.0, -0.5), Vector3(0.2, 1.90, 4.25), Vector3(0.0, 1.25, -1.8)],
		[5, "kurumi", "yasuko", "06_rooftop.png", Vector3(-1.45, 0.0, 0.4), Vector3(1.45, 0.0, -0.4), Vector3(0.45, 2.05, 4.55), Vector3(0.0, 1.25, -1.2)],
	]

	for cfg in stage_setups:
		var sidx: int = int(cfg[0])
		var p1_id: String = str(cfg[1])
		var p2_id: String = str(cfg[2])
		var fname: String = str(cfg[3])
		_main._start_training(p1_id, p2_id, sidx)
		_main._ui.training_panel.visible = false
		_main._ui._banner_layer.visible = false
		_main._stage.set_stage_shader_mode("pbr_fighting")
		_main._stage.set_quality_preset("ultra", _main._camera)
		_main._p1.reset_for_round(cfg[4], cfg[5])
		_main._p2.reset_for_round(cfg[5], cfg[4])
		_main._p1._sync_transform()
		_main._p2._sync_transform()
		_main._mode = _main.Mode.ROUND_INTRO
		_main._phase_timer = 99.0
		await _wait_frames(6)
		_main._camera.position = cfg[6]
		_main._camera.look_at(cfg[7], Vector3.UP)
		_main._stage.update_camera_cutaway(_main._camera.global_position)
		await _wait_frames(8)
		await _grab(fname)

	# --- PART 2: 4 Combat VFX & Next-Gen Post-FX Showcase Shots ---
	# Shot 7: Shinjuku Rainy Street — Energy Slash + GPU Sparks + Dynamic OmniLight PBR Floor Reflection!
	_main._start_training("kurumi", "yasuko", 2)
	_main._ui.training_panel.visible = false
	_main._ui._banner_layer.visible = false
	_main._p1.reset_for_round(Vector3(-0.75, 0.0, 0.25), Vector3(0.75, 0.0, -0.25))
	_main._p2.reset_for_round(Vector3(0.75, 0.0, -0.25), Vector3(-0.75, 0.0, 0.25))
	_main._p1.passive_val = 165.0
	_main._p1.start_move("special", _main._p2)
	_main._p1.state_frame = 8
	_main._p1._update_animation()
	_main._p1._update_hitflash()
	_main._p2.state = FighterActor.State.HITSTUN
	_main._p2.hitflash_timer = 0.14
	_main._p2._update_animation()
	_main._p2._update_hitflash()
	var fwd: Vector3 = _main._p1.get_fwd_3d()
	_main._vfx.spawn_limb_trail(_main._p1.get_pos_3d(), fwd, Color(1.0, 0.42, 0.78), "super")
	_main._vfx.spawn_signature_vfx("kurumi_shoryu", _main._p1.get_pos_3d(), fwd)
	_main._vfx.spawn_hit_spark(Vector3(0.35, 1.08, 0.0), "hit_crimson", false, true)
	_main._mode = _main.Mode.ROUND_INTRO
	_main._phase_timer = 99.0
	_main._camera.position = Vector3(0.25, 1.85, 3.85)
	_main._camera.look_at(Vector3(0.1, 1.15, 0.0), Vector3.UP)
	_main._stage.update_camera_cutaway(_main._camera.global_position)
	await _wait_frames(4)
	await _grab("07_vfx_slash_sparks_light.png")

	# Shot 8: Tokyo Exchange Marble SSR — Mochiko Bollinger Energy Aura Zone + Moving Orb + Yasuko Trap!
	_main._start_training("mochiko", "yasuko", 3)
	_main._ui.training_panel.visible = false
	_main._ui._banner_layer.visible = false
	_main._p1.reset_for_round(Vector3(-1.35, 0.0, 0.35), Vector3(1.35, 0.0, -0.35))
	_main._p2.reset_for_round(Vector3(1.35, 0.0, -0.35), Vector3(-1.35, 0.0, 0.35))
	var mfwd: Vector3 = _main._p1.get_fwd_3d()
	_main._vfx.spawn_bollinger_zone(0, Vector3(0.25, 0.0, 0.0))
	_main._vfx.spawn_bollinger_projectile(0, Vector3(-0.35, 1.08, 0.12), mfwd, {"proj_speed": 0.0})
	_main._vfx.spawn_affiliate_trap(1, Vector3(1.05, 0.0, 0.85), {})
	_main._mode = _main.Mode.ROUND_INTRO
	_main._phase_timer = 99.0
	_main._camera.position = Vector3(0.0, 2.05, 4.45)
	_main._camera.look_at(Vector3(0.0, 1.15, -0.6), Vector3.UP)
	_main._stage.update_camera_cutaway(_main._camera.global_position)
	await _wait_frames(6)
	await _grab("08_vfx_bollinger_aura_ssr.png")

	# Shot 9: Super Flash with Anime Impact Frame + Radial Speed Lines + Shockwave (verify HUD stays 100% crisp!)
	_main._postfx.trigger_impact_frame(Color(1.0, 0.36, 0.72), 0.50)
	_main._postfx.trigger_speedlines(Color(1.0, 0.92, 0.65), 0.90)
	_main._postfx.trigger_shockwave(Vector2(0.48, 0.52), 0.075, 0.25)
	_main._postfx._shock_radius = 0.28
	_main._postfx._apply_uniforms()
	_main._ui.show_super_cutin("kurumi", "全仓止损·破釜沉舟", true)
	await _wait_frames(3)
	await _grab("09_postfx_impact_speedlines.png")

	# Shot 10: Pause Menu with Next-Gen Quality Preset Toggle!
	_main._postfx.clear_all()
	_main._ui._cutin_layer.visible = false
	_main._set_paused(true)
	await _wait_frames(4)
	await _grab("10_pause_quality_preset.png")

	print("[NEXTGEN_CAP] ALL 10 NEXT-GEN SHOTS CAPTURED!")
	get_tree().quit(0)
