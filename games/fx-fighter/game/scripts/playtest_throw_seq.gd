extends Node3D
const MainScript := preload("res://scripts/game_main.gd")
var _main: Node3D
var _out := "/Users/panzheng/Documents/vibe-games/output/fx-fighter/throw_seq"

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
		print("[THROW_SEQ] Saved ", fn)

func _run() -> void:
	await _wait(6)
	_main._audio.set_muted(true)
	_main._start_training("kurumi", "mochiko", 2)
	_main._paused = true
	_main._ui._pause_overlay.visible = false
	_main._ui._banner_layer.visible = false
	_main._ui.training_panel.visible = false
	_main._p1.reset_for_round(Vector3(-0.35, 0.0, 0.0), Vector3(0.45, 0.0, 0.0))
	_main._p2.reset_for_round(Vector3(0.45, 0.0, 0.0), Vector3(-0.35, 0.0, 0.0))
	_main._camera.position = Vector3(-0.25, 1.48, 3.35)
	_main._camera.look_at(Vector3(-0.25, 0.92, 0.0), Vector3.UP)
	_main._stage.update_camera_cutaway(_main._camera.global_position)

	var th_mv: Dictionary = _main._p1.char_cfg["moves"]["throw"]
	_main._p1.start_paired_throw(_main._p2, th_mv)

	var slam_events := 0
	var empty_in := {"move_vec": Vector3.ZERO}
	var captures := {
		9:  "01_f09_grab.png",
		15: "02_f15_entry.png",
		23: "03_f23_apex.png",
		29: "04_f29_drop.png",
		34: "05_f34_slam.png",
		52: "06_f52_grounded.png",
	}
	# Disable auto-process on AnimationPlayers so we drive them at exact 60Hz deterministic steps (advancing blend timers too!)
	if _main._p1._anim_player != null:
		_main._p1._anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if _main._p2._anim_player != null:
		_main._p2._anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

	for f in range(1, 56):
		_main._p1.step_logic(empty_in, _main._p2, _main._vfx, func(_a, _b, _c): pass, func(_a, _b): pass, func(a, ev, p):
			if ev == "throw_slam":
				slam_events += 1
				_main._on_fighter_event(a, ev, p)
				print("[THROW_SEQ] SLAM fired at f=", f, " p2.state=", _main._p2.state, " p2.anim=", _main._p2._anim_player.current_animation, " pos=", snappedf(_main._p2._anim_player.current_animation_position, 0.01))
		)
		_main._p2.step_logic(empty_in, _main._p1, _main._vfx, func(_a, _b, _c): pass, func(_a, _b): pass)
		if _main._p1._anim_player != null:
			_main._p1._anim_player.advance(1.0 / 60.0)
		if _main._p2._anim_player != null:
			_main._p2._anim_player.advance(1.0 / 60.0)
		if captures.has(f):
			await _wait(2)
			print("[THROW_SEQ] f=", f, " p1.state=", _main._p1.state, " p1.anim=", _main._p1._anim_player.current_animation, " t1=", snappedf(_main._p1._anim_player.current_animation_position, 0.02), " | p2.state=", _main._p2.state, " p2.anim=", _main._p2._anim_player.current_animation, " t2=", snappedf(_main._p2._anim_player.current_animation_position, 0.02))
			await _grab(str(captures[f]))

	print("[THROW_SEQ] DONE slam_events=", slam_events)
	get_tree().quit(0)
