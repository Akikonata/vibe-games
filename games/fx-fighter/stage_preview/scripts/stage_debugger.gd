extends Node3D
## 《格斗！Fx战士！》 6 座真 3D 场景管线交互式 360° 调试预览台
## Built on fighting-stage-pipeline (Dual-Track L1/L2 Lighting, PBR/NPR Switch, Wall-Break, Super Flash, 360° Orbit)

const StageLoader = preload("res://addon/stage_bundle_loader.gd")
const CombatBridge = preload("res://addon/stage_combat_bridge.gd")
const BoundsViz = preload("res://scripts/arena_bounds_visualizer.gd")

const PBR_SHADER = preload("res://shaders/pbr_fighting_stage.gdshader")
const NPR_SHADER = preload("res://shaders/stylized_npr_stage.gdshader")

const STAGE_LIST := [
	{"id": "fx_dorm_trading",    "label": "1. 久留美盯盘宿舍"},
	{"id": "fx_campus_cafe",     "label": "2. 大学校园咖啡厅"},
	{"id": "fx_shinjuku_street", "label": "3. 新宿歌舞伎町街"},
	{"id": "fx_tokyo_exchange",  "label": "4. 大手町外汇大厅"},
	{"id": "fx_karaoke_bar",     "label": "5. 涉谷卡拉OK酒馆"},
	{"id": "fx_shibuya_rooftop", "label": "6. 涉谷黑天鹅天台"},
]

var _camera: Camera3D
var _bridge: Node
var _bounds_viz: Node3D
var _stage_bundle: Dictionary = {}
var _fighters_root: Node3D
var _cur_stage_id: String = "fx_shinjuku_street"

var _art_style: String = "stylized_npr"
var _super_flash: bool = false
var _wall_broken: bool = false
var _show_bounds: bool = false
var _fighter_rig_enabled: bool = true
var _orbit_auto: bool = false

var _orbit_yaw: float = 0.0
var _orbit_pitch: float = -10.0
var _orbit_dist: float = 8.4
var _orbit_target: Vector3 = Vector3(0.0, 1.25, 0.0)
var _dragging: bool = false

var _hud_label: Label
var _status_label: Label
var _stage_btns: Dictionary = {}


func _ready() -> void:
	_setup_camera()
	_bridge = CombatBridge.new()
	add_child(_bridge)

	_bounds_viz = BoundsViz.new()
	add_child(_bounds_viz)

	_fighters_root = Node3D.new()
	_fighters_root.name = "QA_Fighters"
	add_child(_fighters_root)

	_build_hud()
	_select_stage("fx_shinjuku_street")


func _setup_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "StageDebugCamera"
	_camera.fov = 38.0
	_camera.near = 0.1
	_camera.far = 650.0
	_camera.cull_mask = 3
	add_child(_camera)
	_camera.make_current()
	_apply_orbit_camera()


func _select_stage(sid: String) -> void:
	_cur_stage_id = sid
	_super_flash = false
	_wall_broken = false
	for k in _stage_btns.keys():
		(_stage_btns[k] as Button).set_pressed_no_signal(k == sid)
	var stages_root := ProjectSettings.globalize_path("res://../stages")
	_load_stage(stages_root.path_join(sid))
	_spawn_qa_fighters()


func _load_stage(bundle_dir: String) -> void:
	if _stage_bundle.has("root") and is_instance_valid(_stage_bundle["root"]):
		_stage_bundle["root"].queue_free()

	_stage_bundle = StageLoader.load_stage_bundle(bundle_dir, PBR_SHADER, NPR_SHADER, _art_style)
	if not _stage_bundle.get("ok", false):
		_status_label.text = "ERROR: " + str(_stage_bundle.get("error", "Unknown error"))
		return

	add_child(_stage_bundle["root"])
	_bridge.bind_stage(_stage_bundle)
	_art_style = str(_stage_bundle.get("active_style", "stylized_npr"))
	_bounds_viz.rebuild_from_bounds(_stage_bundle.get("bounds", {}))
	_bounds_viz.visible = _show_bounds

	var cam_cfg: Dictionary = _stage_bundle.get("cameras", {}).get("combat_camera", {})
	_camera.fov = float(cam_cfg.get("fov_deg", 38.0))
	_orbit_dist = float(cam_cfg.get("min_distance_m", 6.2)) + 2.0
	_orbit_pitch = float(cam_cfg.get("pitch_deg", -10.0))
	_orbit_target = Vector3(0.0, float(cam_cfg.get("look_at_height_m", 1.2)), 0.0)
	_apply_orbit_camera()
	_update_status()


func _spawn_qa_fighters() -> void:
	for c in _fighters_root.get_children():
		c.queue_free()

	var sp: Dictionary = _stage_bundle.get("bounds", {}).get("spawn_points", {})
	var p1_pos := Vector3(-2.0, 0.0, 0.0)
	var p2_pos := Vector3(2.0, 0.0, 0.0)
	if sp.has("p1"):
		var a: Array = sp["p1"]["pos"]
		p1_pos = Vector3(a[0], a[1], a[2])
	if sp.has("p2"):
		var b: Array = sp["p2"]["pos"]
		p2_pos = Vector3(b[0], b[1], b[2])

	var f_root := ProjectSettings.globalize_path("res://../fighters")
	var pair := [
		{"glb": f_root.path_join("kurumi/model.glb"), "pos": p1_pos, "yaw": 0.0, "name": "P1_Kurumi"},
		{"glb": f_root.path_join("mochiko/model.glb"), "pos": p2_pos, "yaw": 180.0, "name": "P2_Mochiko"},
	]
	for item in pair:
		var glb_path := str(item["glb"])
		if FileAccess.file_exists(glb_path):
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			if doc.append_from_file(glb_path, state) == OK:
				var sc := doc.generate_scene(state)
				sc.name = str(item["name"])
				sc.position = item["pos"]
				sc.rotation_degrees.y = float(item["yaw"])
				StageLoader.assign_fighter_render_layer(sc)
				_fighters_root.add_child(sc)
				var ap := _find_ap(sc)
				if ap and ap.has_animation("idle"):
					ap.play("idle")


func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var f := _find_ap(c)
		if f:
			return f
	return null


func _apply_orbit_camera() -> void:
	var yaw_r := deg_to_rad(_orbit_yaw)
	var pitch_r := deg_to_rad(_orbit_pitch)
	var offset := Vector3(
		sin(yaw_r) * cos(pitch_r),
		-sin(pitch_r),
		cos(yaw_r) * cos(pitch_r)
	) * _orbit_dist
	var shake: Vector3 = _bridge.get_camera_shake_offset() if _bridge != null else Vector3.ZERO
	_camera.global_position = _orbit_target + offset + shake
	_camera.look_at(_orbit_target, Vector3.UP)


func _process(delta: float) -> void:
	if _orbit_auto:
		_orbit_yaw = fmod(_orbit_yaw + delta * 24.0, 360.0)
	_apply_orbit_camera()

	if _hud_label != null:
		var fps := Engine.get_frames_per_second()
		var ms := 1000.0 / maxf(float(fps), 1.0)
		var dc := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var prims := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		_hud_label.text = (
			"FPS: %d (%.1f ms) | DrawCalls: %d | Primitives: %d\n" % [fps, ms, int(dc), int(prims)]
			+ "[1-6] 机位预设(主战/180°反打/破墙/俯视) | 右键拖拽360°旋转 | [S] PBR/NPR切换 | [F] 奥义暗场 | [B] 破墙测试 | [G] 边界线框 | [L] 角色光轨 | [O] 自动环绕"
		)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_orbit_dist = clampf(_orbit_dist - 0.8, 2.5, 42.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_orbit_dist = clampf(_orbit_dist + 0.8, 2.5, 42.0)
	elif event is InputEventMouseMotion and _dragging:
		_orbit_auto = false
		_orbit_yaw -= event.relative.x * 0.35
		_orbit_pitch = clampf(_orbit_pitch - event.relative.y * 0.25, -75.0, 22.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1:
				_orbit_auto = false; _orbit_yaw = 0.0; _orbit_pitch = -10.0; _orbit_dist = 8.4; _orbit_target = Vector3(0, 1.25, 0)
			KEY_2:
				_orbit_auto = false; _orbit_yaw = 180.0; _orbit_pitch = -11.0; _orbit_dist = 8.8; _orbit_target = Vector3(0, 1.25, 0)
			KEY_3:
				_orbit_auto = false; _orbit_yaw = -68.0; _orbit_pitch = -9.0; _orbit_dist = 8.0; _orbit_target = Vector3(-3.0, 1.2, 0)
			KEY_4:
				_orbit_auto = false; _orbit_yaw = 68.0; _orbit_pitch = -9.0; _orbit_dist = 8.0; _orbit_target = Vector3(3.0, 1.2, 0)
			KEY_5:
				_orbit_auto = true; _orbit_pitch = -14.0; _orbit_dist = 9.5; _orbit_target = Vector3(0, 1.3, 0)
			KEY_6:
				_orbit_auto = false; _orbit_yaw = 0.0; _orbit_pitch = -72.0; _orbit_dist = 24.0; _orbit_target = Vector3(0, 0.0, 0)
			KEY_O:
				_orbit_auto = not _orbit_auto
			KEY_S:
				_toggle_shader()
			KEY_F:
				_super_flash = not _super_flash
				_bridge.trigger_super_flash(_super_flash)
				_update_status()
			KEY_B:
				_toggle_wall_break()
			KEY_G:
				_show_bounds = not _show_bounds
				_bounds_viz.visible = _show_bounds
				_update_status()
			KEY_L:
				_fighter_rig_enabled = not _fighter_rig_enabled
				var rig: Node3D = _stage_bundle.get("fighter_rig_root")
				if rig != null:
					rig.visible = _fighter_rig_enabled
				_update_status()


func _toggle_shader() -> void:
	_art_style = "stylized_npr" if _art_style == "pbr_fighting" else "pbr_fighting"
	StageLoader.apply_stage_shader(
		_stage_bundle.get("render_meshes", []),
		_stage_bundle.get("spec", {}),
		_stage_bundle.get("cameras", {}),
		PBR_SHADER,
		NPR_SHADER,
		_art_style
	)
	_update_status()


func _toggle_wall_break() -> void:
	_wall_broken = not _wall_broken
	if _wall_broken:
		for b in _stage_bundle.get("bounds", {}).get("boundaries", []):
			if str(b.get("type", "")) in ["wall_break", "balcony_break"]:
				_bridge.trigger_wall_break(str(b.get("id", "")))
	else:
		_bridge.reset_destructibles()
	_update_status()


func _update_status() -> void:
	var spec: Dictionary = _stage_bundle.get("spec", {})
	_status_label.text = (
		"场景: %s (%s) | Shader: %s | 角色光轨(L2): %s | 奥义暗场: %s | 破墙: %s | 边界线框: %s"
		% [
			str(spec.get("display_name", "Unknown")),
			str(spec.get("topology_mode", "3d_arena")),
			_art_style,
			"ON" if _fighter_rig_enabled else "OFF",
			"ON" if _super_flash else "OFF",
			"BROKEN" if _wall_broken else "INTACT",
			"ON" if _show_bounds else "OFF",
		]
	)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var ui_root := Control.new()
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui_root)
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	ui_root.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	panel.offset_left = 14
	panel.offset_right = -14
	panel.offset_top = 10
	panel.offset_bottom = 78

	var vbox := VBoxContainer.new()
	panel.add_child(vbox)
	_status_label = Label.new()
	_status_label.text = "正在加载真 3D 场景..."
	vbox.add_child(_status_label)
	_hud_label = Label.new()
	_hud_label.add_theme_font_size_override("font_size", 12)
	vbox.add_child(_hud_label)

	# Bottom 6-Stage Switcher Bar!
	var bot := PanelContainer.new()
	ui_root.add_child(bot)
	bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot.offset_left = 14
	bot.offset_right = -14
	bot.offset_top = -58
	bot.offset_bottom = -10

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	bot.add_child(hb)
	for item in STAGE_LIST:
		var sid := str(item["id"])
		var btn := Button.new()
		btn.text = str(item["label"])
		btn.toggle_mode = true
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func(): _select_stage(sid))
		hb.add_child(btn)
		_stage_btns[sid] = btn
