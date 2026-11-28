extends Node3D
const MainScript := preload("res://scripts/game_main.gd")
var _main: Node3D
var _out := "/Users/panzheng/Documents/vibe-games/output/fx-fighter/locomotion_verify"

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
		print("[LOCO] Saved ", fn)

func _run() -> void:
	await _wait(6)
	_main._audio.set_muted(true)
	_main._start_training("kurumi", "mochiko", 0)
	_main._ui.training_panel.visible = false
	_main._ui._banner_layer.visible = false
	_main._paused = true
	_main._ui._pause_overlay.visible = false
	_main._camera.position = Vector3(0.0, 1.48, 3.35)
	_main._camera.look_at(Vector3(-0.35, 0.85, 0.0), Vector3.UP)
	_main._stage.update_camera_cutaway(_main._camera.global_position)

	var fwd: Vector3 = Vector3(1.0, 0.0, 0.0)
	var right: Vector3 = Vector3(0.0, 0.0, 1.0)
	var dirs := [
		["01_walk_fwd.png", fwd, 0.28],
		["02_walk_back.png", -fwd, 0.30],
		["03_strafe_left.png", -right, 0.43],
		["04_strafe_right.png", right, 0.43],
	]
	for d in dirs:
		_main._p1.reset_for_round(Vector3(-0.5, 0.0, 0.0), Vector3(1.8, 0.0, 0.0))
		_main._p2.reset_for_round(Vector3(1.8, 0.0, 0.0), Vector3(-0.5, 0.0, 0.0))
		var mv: Vector3 = d[1]
		var target_t: float = float(d[2])
		for _f in range(16):
			_main._p1.step_logic({"move_vec": mv}, _main._p2, _main._vfx, func(_a, _b, _c): pass, func(_a, _b): pass)
		if _main._p1._anim_player != null:
			_main._p1._anim_player.seek(target_t, true)
		await _wait(2)
		print("[LOCO] ", d[0], " clip=", _main._p1._last_clip_played, " speed_scale=", snappedf(_main._p1._walk_speed_scale, 0.01), " spd=", snappedf(Vector2(_main._p1.vel.x, _main._p1.vel.z).length(), 0.01))
		await _grab(str(d[0]))
	get_tree().quit(0)
