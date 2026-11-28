extends Node3D
## 《格斗！Fx战士！》 3D 三渲二角色 11 状态动作绑定 & 60Hz Hitbox/Hurtbox 交互预览 DEMO
## Launch:
##   godot --path games/fx-fighter/godot_preview

const LOGIC_FPS: float = 60.0
const NPR_SHADER := preload("res://shaders/npr_cel_fighter.gdshader")
const OUTLINE_SHADER := preload("res://shaders/npr_outline.gdshader")
const HITBOX_VIS_SCRIPT := preload("res://scripts/hitbox_visualizer.gd")

const ROSTER_ORDER := [
	{"id": "mochiko", "label": "小金 萌智子\n1.575m · 6.3头身", "x": -1.35},
	{"id": "kurumi",  "label": "福贺 久留美\n1.555m · 6.0头身", "x": -0.45},
	{"id": "mebuki",  "label": "山师 芽吹\n1.505m · 5.6头身", "x":  0.45},
	{"id": "yasuko",  "label": "高根 康子\n1.475m · 5.3头身", "x":  1.35},
]

const STATE_LIST := [
	{"clip": "idle",    "label": "待机 Idle"},
	{"clip": "walk",    "label": "步法 Walk"},
	{"clip": "jump",    "label": "跳跃 Jump"},
	{"clip": "guard",   "label": "防御 Guard"},
	{"clip": "hit",     "label": "受击 Hit"},
	{"clip": "ko",      "label": "爆仓 KO"},
	{"clip": "punch",   "label": "轻拳 Punch"},
	{"clip": "kick",    "label": "重踢 Kick"},
	{"clip": "special", "label": "特技 Special"},
	{"clip": "super",   "label": "奥义 Super"},
	{"clip": "victory", "label": "胜利 Victory"},
]

var _fighters_root: Node3D
var _ruler_root: Node3D
var _visualizer: Node3D
var _env: Environment
var _key_light: DirectionalLight3D
var _fill_light: DirectionalLight3D
var _rim_light_l: DirectionalLight3D
var _rim_light_r: DirectionalLight3D
var _floor_mat: StandardMaterial3D
var _lighting_preset: String = "studio_anime"

var _roster: Dictionary = {}
var _mode_lineup: bool = true
var _selected_id: String = "kurumi"
var _npr_enabled: bool = true

# Shared 60Hz deterministic playback state (works in BOTH Lineup & Single modes!)
var _active_state_clip: String = "idle"
var _active_move: Dictionary = {}
var _playing: bool = true
var _time_accum: float = 0.0
var _step_cadence_fps: int = 15
var _current_frame: int = 1
var _total_frames: int = 60

# Orbit camera
var _cam_pivot: Node3D
var _camera: Camera3D
var _yaw: float = 0.0
var _pitch: float = -0.05
var _distance: float = 5.15
var _target_y: float = 0.82
var _dragging: bool = false

# UI controls
var _lbl_info: Label
var _lbl_frame: Label
var _opt_mode: OptionButton
var _opt_char: OptionButton
var _opt_light: OptionButton
var _opt_move: OptionButton
var _opt_cadence: OptionButton
var _slider_frame: HSlider
var _single_box: VBoxContainer
var _ui_panel: PanelContainer
var _state_bar: PanelContainer
var _state_buttons: Dictionary = {}


func _ready() -> void:
	_setup_stage()
	_setup_camera()
	_setup_height_ruler()
	_setup_visualizer()
	_setup_ui()
	_load_all_fighters()
	_apply_lighting_preset("studio_anime")
	_set_mode(true)
	_select_state("idle")


func _setup_stage() -> void:
	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_env.tonemap_exposure = 1.0
	we.environment = _env
	add_child(we)

	_key_light = DirectionalLight3D.new()
	_key_light.shadow_enabled = true
	add_child(_key_light)
	_fill_light = DirectionalLight3D.new()
	add_child(_fill_light)
	_rim_light_l = DirectionalLight3D.new()
	add_child(_rim_light_l)
	_rim_light_r = DirectionalLight3D.new()
	add_child(_rim_light_r)

	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(14.0, 14.0)
	floor_mi.mesh = plane
	_floor_mat = StandardMaterial3D.new()
	_floor_mat.roughness = 0.88
	floor_mi.material_override = _floor_mat
	add_child(floor_mi)

	_fighters_root = Node3D.new()
	add_child(_fighters_root)


func _setup_height_ruler() -> void:
	_ruler_root = Node3D.new()
	add_child(_ruler_root)
	var heights := [0.0, 0.5, 1.0, 1.4, 1.475, 1.505, 1.555, 1.575, 1.7]
	for h in heights:
		var bar := MeshInstance3D.new()
		var box := BoxMesh.new()
		var is_char_h: bool = (abs(h - 1.475) < 0.002 or abs(h - 1.505) < 0.002 or abs(h - 1.555) < 0.002 or abs(h - 1.575) < 0.002)
		box.size = Vector3(4.2, 0.006 if is_char_h else 0.003, 0.004)
		bar.mesh = box
		bar.position = Vector3(0.35, h, -0.55)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.95, 0.55, 0.65) if is_char_h else Color(0.32, 0.36, 0.48)
		bar.material_override = mat
		_ruler_root.add_child(bar)

	for item in ROSTER_ORDER:
		var lbl3d := Label3D.new()
		lbl3d.text = str(item["label"])
		lbl3d.font_size = 24
		lbl3d.pixel_size = 0.0026
		lbl3d.position = Vector3(float(item["x"]) + 0.35, 0.06, 0.55)
		lbl3d.rotation_degrees = Vector3(-42.0, 0.0, 0.0)
		lbl3d.modulate = Color(0.95, 0.96, 1.0)
		lbl3d.outline_size = 6
		_ruler_root.add_child(lbl3d)


func _setup_camera() -> void:
	_cam_pivot = Node3D.new()
	add_child(_cam_pivot)
	_camera = Camera3D.new()
	_camera.fov = 36.0
	_cam_pivot.add_child(_camera)
	_update_camera()


func _update_camera() -> void:
	_cam_pivot.position = Vector3(0.0, _target_y, 0.0)
	_cam_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
	_camera.position = Vector3(0.0, 0.0, _distance)


func _setup_visualizer() -> void:
	_visualizer = HITBOX_VIS_SCRIPT.new()
	add_child(_visualizer)


func _setup_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var ui_root := Control.new()
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui_root)
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	panel.custom_minimum_size = Vector2(280, 0)
	_ui_panel = panel
	ui_root.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 7)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "《格斗！Fx战士！》动作绑定预览 DEMO"
	title.add_theme_font_size_override("font_size", 16)
	vbox.add_child(title)

	_lbl_info = Label.new()
	_lbl_info.text = "正在加载..."
	_lbl_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	vbox.add_child(_lbl_info)

	# Mode selector
	var h_mode := HBoxContainer.new()
	var lmode := Label.new()
	lmode.text = "模式:"
	h_mode.add_child(lmode)
	_opt_mode = OptionButton.new()
	_opt_mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_opt_mode.add_item("全员同台齐演 (4人)", 0)
	_opt_mode.add_item("单角色 60Hz Hitbox", 1)
	_opt_mode.item_selected.connect(func(idx: int): _set_mode(idx == 0))
	h_mode.add_child(_opt_mode)
	vbox.add_child(h_mode)

	# Character selector
	var h_char := HBoxContainer.new()
	var lch := Label.new()
	lch.text = "主角:"
	h_char.add_child(lch)
	_opt_char = OptionButton.new()
	_opt_char.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for item in ROSTER_ORDER:
		_opt_char.add_item(str(item["id"]))
	_opt_char.item_selected.connect(func(idx: int):
		_selected_id = str(ROSTER_ORDER[idx]["id"])
		if _mode_lineup:
			_opt_mode.selected = 1
			_set_mode(false)
		else:
			_refresh_single_fighter()
	)
	h_char.add_child(_opt_char)
	vbox.add_child(h_char)

	# Lighting preset selector
	var h_light := HBoxContainer.new()
	var ll := Label.new()
	ll.text = "打光:"
	h_light.add_child(ll)
	_opt_light = OptionButton.new()
	_opt_light.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_opt_light.add_item("1. 清爽动漫棚拍 (NPR)", 0)
	_opt_light.add_item("2. GGST 暖阳高反差 (NPR)", 1)
	_opt_light.add_item("3. 深夜K线红绿霓虹 (NPR)", 2)
	_opt_light.add_item("4. 原 PBR 柔和棚拍对照", 3)
	_opt_light.item_selected.connect(func(idx: int):
		var keys := ["studio_anime", "ggst_sunset", "fx_neon_night", "soft_pbr"]
		_apply_lighting_preset(keys[clampi(idx, 0, 3)])
	)
	h_light.add_child(_opt_light)
	vbox.add_child(h_light)

	# Toggles
	var h_tog := HBoxContainer.new()
	var chk_npr := CheckButton.new()
	chk_npr.text = "NPR 三渲二"
	chk_npr.button_pressed = true
	chk_npr.toggled.connect(func(v: bool): _set_all_npr(v))
	h_tog.add_child(chk_npr)

	var chk_box := CheckButton.new()
	chk_box.text = "判定盒"
	chk_box.button_pressed = true
	chk_box.toggled.connect(func(v: bool):
		_visualizer.show_hitboxes = v
		_visualizer.show_hurtboxes = v
		_visualizer.show_pushbox = v
		_apply_current_frame()
	)
	h_tog.add_child(chk_box)
	vbox.add_child(h_tog)

	# Move selector (single mode)
	_single_box = VBoxContainer.new()
	_single_box.add_theme_constant_override("separation", 6)
	vbox.add_child(_single_box)

	var h_move := HBoxContainer.new()
	var lm := Label.new()
	lm.text = "招式判定:"
	h_move.add_child(lm)
	_opt_move = OptionButton.new()
	_opt_move.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_opt_move.item_selected.connect(_on_move_selected)
	h_move.add_child(_opt_move)
	_single_box.add_child(h_move)

	# Shared 60Hz Playback Controls (available in BOTH Lineup & Single modes!)
	var h_cad := HBoxContainer.new()
	var lc := Label.new()
	lc.text = "抽帧:"
	h_cad.add_child(lc)
	_opt_cadence = OptionButton.new()
	_opt_cadence.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_opt_cadence.add_item("60 FPS (平滑)", 60)
	_opt_cadence.add_item("24 FPS (电影)", 24)
	_opt_cadence.add_item("15 FPS (GGST 推荐)", 15)
	_opt_cadence.add_item("12 FPS (强限定)", 12)
	_opt_cadence.selected = 2
	_opt_cadence.item_selected.connect(func(idx: int): _step_cadence_fps = _opt_cadence.get_item_id(idx))
	h_cad.add_child(_opt_cadence)
	vbox.add_child(h_cad)

	var h_tr := HBoxContainer.new()
	var btn_prev := Button.new()
	btn_prev.text = "◀ -1F"
	btn_prev.pressed.connect(func(): _step_frame(-1))
	h_tr.add_child(btn_prev)
	var btn_play := Button.new()
	btn_play.text = "⏯ 播放/暂停"
	btn_play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_play.pressed.connect(func(): _playing = not _playing)
	h_tr.add_child(btn_play)
	var btn_next := Button.new()
	btn_next.text = "+1F ▶"
	btn_next.pressed.connect(func(): _step_frame(1))
	h_tr.add_child(btn_next)
	vbox.add_child(h_tr)

	_lbl_frame = Label.new()
	_lbl_frame.text = "State: idle | Frame: 1 / 60"
	vbox.add_child(_lbl_frame)

	_slider_frame = HSlider.new()
	_slider_frame.min_value = 1
	_slider_frame.max_value = 60
	_slider_frame.step = 1
	_slider_frame.value_changed.connect(func(val: float):
		_playing = false
		_current_frame = int(val)
		_apply_current_frame()
	)
	vbox.add_child(_slider_frame)

	var hint := Label.new()
	hint.text = "H隐藏UI | 1正 2格斗侧视 3背 | Tab同台/单人 | Space播停 | ←/→逐帧 | 右键旋转"
	hint.add_theme_font_size_override("font_size", 11)
	hint.modulate = Color(0.76, 0.80, 0.88)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	vbox.add_child(hint)

	# Bottom 11-State Switcher Bar (anchored AFTER adding to full-rect ui_root!)
	_state_bar = PanelContainer.new()
	ui_root.add_child(_state_bar)
	_state_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_state_bar.offset_left = 14
	_state_bar.offset_right = -14
	_state_bar.offset_top = -58
	_state_bar.offset_bottom = -10

	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = Color(0.10, 0.11, 0.15, 0.90)
	bar_style.corner_radius_top_left = 8
	bar_style.corner_radius_top_right = 8
	bar_style.corner_radius_bottom_left = 8
	bar_style.corner_radius_bottom_right = 8
	bar_style.content_margin_left = 8
	bar_style.content_margin_right = 8
	bar_style.content_margin_top = 6
	bar_style.content_margin_bottom = 6
	_state_bar.add_theme_stylebox_override("panel", bar_style)

	var h_states := HBoxContainer.new()
	h_states.add_theme_constant_override("separation", 5)
	h_states.alignment = BoxContainer.ALIGNMENT_CENTER
	_state_bar.add_child(h_states)

	for st in STATE_LIST:
		var clip_name := str(st["clip"])
		var btn := Button.new()
		btn.text = str(st["label"])
		btn.add_theme_font_size_override("font_size", 13)
		btn.toggle_mode = true
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func(): _select_state(clip_name))
		h_states.add_child(btn)
		_state_buttons[clip_name] = btn


func _load_all_fighters() -> void:
	var fighters_base := ProjectSettings.globalize_path("res://../fighters")
	var loaded_cnt := 0
	var sample_clips := 0
	for item in ROSTER_ORDER:
		var cid := str(item["id"])
		var bdir := fighters_base.path_join(cid)
		var spec_path := bdir.path_join("fighter_spec.json")
		var moves_path := bdir.path_join("moves.json")
		var glb_path := bdir.path_join("model.glb")
		if not FileAccess.file_exists(glb_path):
			continue
		var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(spec_path)) if FileAccess.file_exists(spec_path) else {}
		var moves: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(moves_path)) if FileAccess.file_exists(moves_path) else {}

		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(glb_path, state) != OK:
			continue
		var root_node := doc.generate_scene(state)
		# Tripo Auto-Rig exports characters facing +X; rotate -90 deg Y so they face +Z
		root_node.rotation_degrees.y = -90.0
		_fighters_root.add_child(root_node)

		var skel := _find_node_of_type(root_node, "Skeleton3D") as Skeleton3D
		var anim_p := _find_node_of_type(root_node, "AnimationPlayer") as AnimationPlayer
		var orig_mats := _capture_original_materials(root_node)
		if anim_p:
			sample_clips = anim_p.get_animation_list().size()

		_roster[cid] = {
			"root": root_node,
			"skeleton": skel,
			"anim_player": anim_p,
			"spec": spec,
			"moves": moves,
			"orig_mats": orig_mats,
			"lineup_x": float(item["x"]),
		}
		loaded_cnt += 1

	_lbl_info.text = "已加载 %d 位主角 | 每人 %d 套内嵌 60Hz 状态动作" % [loaded_cnt, sample_clips]


func _select_state(clip_name: String) -> void:
	_active_state_clip = clip_name
	_active_move = {}
	if _opt_move and _opt_move.item_count > 0:
		_opt_move.selected = 0

	for k in _state_buttons.keys():
		var b: Button = _state_buttons[k]
		b.set_pressed_no_signal(k == clip_name)

	# Sync total frames from reference character's clip length
	var ref_id := _selected_id if _roster.has(_selected_id) else "kurumi"
	if _roster.has(ref_id):
		var anim_p: AnimationPlayer = _roster[ref_id]["anim_player"]
		if anim_p and anim_p.has_animation(clip_name):
			var anim := anim_p.get_animation(clip_name)
			_total_frames = maxi(1, int(round(anim.length * LOGIC_FPS)))
		else:
			_total_frames = 60
	_current_frame = 1
	_playing = true
	_slider_frame.max_value = _total_frames
	_apply_current_frame()


func _set_mode(lineup: bool) -> void:
	_mode_lineup = lineup
	_ruler_root.visible = lineup
	_single_box.visible = not lineup
	_visualizer.visible = not lineup

	if lineup:
		for cid in _roster.keys():
			var rec: Dictionary = _roster[cid]
			var r: Node3D = rec["root"]
			r.visible = true
			r.position = Vector3(float(rec["lineup_x"]) + 0.35, 0.0, 0.0)
		_yaw = 0.0
		_pitch = -0.05
		_distance = 5.15
		_target_y = 0.82
		_update_camera()
		_apply_current_frame()
	else:
		_refresh_single_fighter()


func _refresh_single_fighter() -> void:
	for cid in _roster.keys():
		var rec: Dictionary = _roster[cid]
		var r: Node3D = rec["root"]
		r.visible = (cid == _selected_id)
		r.position = Vector3.ZERO

	if not _roster.has(_selected_id):
		return
	var rec: Dictionary = _roster[_selected_id]
	var spec: Dictionary = rec["spec"]
	var moves_data: Dictionary = rec["moves"]
	var skel: Skeleton3D = rec["skeleton"]
	var anim_p: AnimationPlayer = rec["anim_player"]

	_opt_move.clear()
	_opt_move.add_item("-- 自由切换下方 11 种状态 --")
	for mv in moves_data.get("moves", []):
		_opt_move.add_item("%s [%dF]" % [mv.get("name", mv.get("id", "?")), int(mv.get("total_frames", 30))])

	var h_m := float(spec.get("dimensions", {}).get("height_m", 1.55))
	var jcount := skel.get_bone_count() if skel else 0
	var ccount := anim_p.get_animation_list().size() if anim_p else 0
	_lbl_info.text = "%s\n身高: %.3fm | 骨骼: %d | 状态动作: %d" % [
		str(spec.get("display_name", _selected_id)), h_m, jcount, ccount
	]

	_yaw = 0.55
	_pitch = -0.07
	_distance = 3.0
	_target_y = h_m * 0.52
	_update_camera()
	_apply_current_frame()


func _on_move_selected(idx: int) -> void:
	if not _roster.has(_selected_id):
		return
	var moves: Array = _roster[_selected_id]["moves"].get("moves", [])
	if idx <= 0 or idx - 1 >= moves.size():
		_active_move = {}
		_select_state(_active_state_clip)
		return
	_active_move = moves[idx - 1]
	var wanted := str(_active_move.get("anim_clip", "punch"))
	_active_state_clip = wanted
	for k in _state_buttons.keys():
		var b: Button = _state_buttons[k]
		b.set_pressed_no_signal(k == wanted)
	_total_frames = maxi(1, int(_active_move.get("total_frames", 30)))
	_current_frame = 1
	_playing = true
	_slider_frame.max_value = _total_frames
	_apply_current_frame()


func _step_frame(delta_f: int) -> void:
	_playing = false
	_current_frame = wrapi(_current_frame - 1 + delta_f, 0, _total_frames) + 1
	_apply_current_frame()


func _process(delta: float) -> void:
	if _playing:
		_time_accum += delta
		var step_dt := 1.0 / LOGIC_FPS
		while _time_accum >= step_dt:
			_time_accum -= step_dt
			_current_frame = (_current_frame % _total_frames) + 1
		_apply_current_frame()


func _apply_current_frame() -> void:
	_slider_frame.set_value_no_signal(_current_frame)
	var t_logic := float(_current_frame - 1) / LOGIC_FPS
	var t_visual := t_logic
	if _step_cadence_fps < 60:
		var q := 1.0 / float(_step_cadence_fps)
		t_visual = floor(t_logic / q) * q

	var targets: Array = _roster.keys() if _mode_lineup else ([_selected_id] if _roster.has(_selected_id) else [])
	for cid in targets:
		var rec: Dictionary = _roster[cid]
		var anim_p: AnimationPlayer = rec["anim_player"]
		if anim_p and anim_p.has_animation(_active_state_clip):
			var anim := anim_p.get_animation(_active_state_clip)
			var sample_t := fmod(t_visual, maxf(0.016, anim.length))
			if _active_state_clip == "ko" or _active_state_clip == "victory":
				sample_t = minf(t_visual, maxf(0.0, anim.length - 0.001))
			anim_p.current_animation = _active_state_clip
			anim_p.seek(sample_t, true)
			anim_p.pause()

	if not _mode_lineup and _roster.has(_selected_id):
		var rec: Dictionary = _roster[_selected_id]
		_visualizer.update_frame_volumes(rec["skeleton"], rec["root"], rec["moves"], _active_move, _current_frame)

	var phase := _active_state_clip.to_upper()
	if not _mode_lineup and not _active_move.is_empty():
		var s := int(_active_move.get("startup", 0))
		var a := int(_active_move.get("active", 0))
		if _current_frame <= s:
			phase = "STARTUP (起手)"
		elif _current_frame <= s + a:
			phase = "ACTIVE (判定生效!)"
		else:
			phase = "RECOVERY (收招)"
	_lbl_frame.text = "%s | F%d/%d | %d FPS" % [phase, _current_frame, _total_frames, _step_cadence_fps]


func _capture_original_materials(root_node: Node) -> Dictionary:
	var out := {}
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root_node, meshes)
	for mi in meshes:
		if mi.mesh == null:
			continue
		var arr: Array = []
		for s in range(mi.mesh.get_surface_count()):
			arr.append(mi.get_active_material(s))
		out[mi] = arr
	return out


func _apply_lighting_preset(preset: String) -> void:
	_lighting_preset = preset
	if preset == "studio_anime":
		_env.background_color = Color(0.22, 0.24, 0.29)
		_env.ambient_light_color = Color(0.92, 0.93, 0.98)
		_env.ambient_light_energy = 0.30
		_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		_env.tonemap_exposure = 1.0
		_floor_mat.albedo_color = Color(0.28, 0.30, 0.36)
		_key_light.rotation_degrees = Vector3(-18.0, 20.0, 0.0)
		_key_light.light_color = Color(1.0, 0.99, 0.97)
		_key_light.light_energy = 1.0
		_fill_light.light_energy = 0.0
		_rim_light_l.light_energy = 0.0
		_rim_light_r.light_energy = 0.0
		_set_all_npr_tuned(true, 0.42, 0.06, 0.30, 0.75, Color(0.76, 0.72, 0.80), Color(1.0, 0.94, 0.90))
	elif preset == "ggst_sunset":
		_env.background_color = Color(0.15, 0.11, 0.19)
		_env.ambient_light_color = Color(0.72, 0.60, 0.85)
		_env.ambient_light_energy = 0.28
		_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		_env.tonemap_exposure = 1.0
		_floor_mat.albedo_color = Color(0.20, 0.16, 0.24)
		_key_light.rotation_degrees = Vector3(-20.0, 48.0, 0.0)
		_key_light.light_color = Color(1.0, 0.89, 0.76)
		_key_light.light_energy = 1.05
		_fill_light.light_energy = 0.0
		_rim_light_l.light_energy = 0.0
		_rim_light_r.light_energy = 0.0
		_set_all_npr_tuned(true, 0.48, 0.03, 0.60, 0.85, Color(0.56, 0.50, 0.68), Color(1.0, 0.76, 0.46))
	elif preset == "fx_neon_night":
		_env.background_color = Color(0.06, 0.08, 0.13)
		_env.ambient_light_color = Color(0.48, 0.56, 0.78)
		_env.ambient_light_energy = 0.25
		_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		_env.tonemap_exposure = 1.0
		_floor_mat.albedo_color = Color(0.09, 0.11, 0.16)
		_key_light.rotation_degrees = Vector3(-24.0, 14.0, 0.0)
		_key_light.light_color = Color(0.90, 0.94, 1.0)
		_key_light.light_energy = 0.88
		_fill_light.light_energy = 0.0
		_rim_light_l.rotation_degrees = Vector3(-10.0, -110.0, 0.0)
		_rim_light_l.light_color = Color(1.0, 0.30, 0.42)
		_rim_light_l.light_energy = 0.55
		_rim_light_r.rotation_degrees = Vector3(-10.0, 110.0, 0.0)
		_rim_light_r.light_color = Color(0.24, 1.0, 0.64)
		_rim_light_r.light_energy = 0.55
		_set_all_npr_tuned(true, 0.46, 0.04, 0.55, 0.80, Color(0.48, 0.52, 0.66), Color(0.45, 0.95, 0.85))
	else:
		_env.background_color = Color(0.22, 0.24, 0.29)
		_env.ambient_light_color = Color(0.92, 0.94, 0.98)
		_env.ambient_light_energy = 0.42
		_env.tonemap_mode = Environment.TONE_MAPPER_ACES
		_env.tonemap_exposure = 0.92
		_floor_mat.albedo_color = Color(0.28, 0.30, 0.36)
		_key_light.rotation_degrees = Vector3(-22.0, 22.0, 0.0)
		_key_light.light_color = Color(1.0, 0.98, 0.96)
		_key_light.light_energy = 1.0
		_fill_light.rotation_degrees = Vector3(-16.0, -45.0, 0.0)
		_fill_light.light_color = Color(0.84, 0.88, 1.0)
		_fill_light.light_energy = 0.32
		_rim_light_l.light_energy = 0.0
		_rim_light_r.light_energy = 0.0
		_set_all_npr_tuned(false, 0.45, 0.05, 0.3, 0.75, Color.WHITE, Color.WHITE)


func _set_all_npr(enabled: bool) -> void:
	if enabled:
		_apply_lighting_preset("studio_anime" if _lighting_preset == "soft_pbr" else _lighting_preset)
	else:
		_set_all_npr_tuned(false, 0.45, 0.05, 0.3, 0.75, Color.WHITE, Color.WHITE)


func _set_all_npr_tuned(enabled: bool, thresh: float, soft: float, rim_i: float, out_w: float, shadow_tint: Color, rim_col: Color) -> void:
	_npr_enabled = enabled
	for cid in _roster.keys():
		var rec: Dictionary = _roster[cid]
		var spec: Dictionary = rec["spec"]
		var orig_mats: Dictionary = rec["orig_mats"]
		var npr_cfg: Dictionary = spec.get("npr_shading", {})
		var oc: Array = npr_cfg.get("outline_color", [0.10, 0.05, 0.08])

		var outline_mat := ShaderMaterial.new()
		outline_mat.shader = OUTLINE_SHADER
		outline_mat.set_shader_parameter("outline_color", Color(float(oc[0]), float(oc[1]), float(oc[2])))
		outline_mat.set_shader_parameter("outline_width_px", out_w)

		for mi in orig_mats.keys():
			var orig_arr: Array = orig_mats[mi]
			for s in range(orig_arr.size()):
				if not enabled:
					mi.set_surface_override_material(s, null)
				else:
					var src_mat = orig_arr[s]
					var sm := ShaderMaterial.new()
					sm.shader = NPR_SHADER
					sm.next_pass = outline_mat
					sm.set_shader_parameter("cel_bands", int(npr_cfg.get("cel_bands", 3)))
					sm.set_shader_parameter("shadow_threshold", thresh)
					sm.set_shader_parameter("shadow_softness", soft)
					sm.set_shader_parameter("shadow_tint", shadow_tint)
					sm.set_shader_parameter("rim_color", rim_col)
					sm.set_shader_parameter("rim_intensity", rim_i)
					sm.set_shader_parameter("tex_contrast", 1.0)
					sm.set_shader_parameter("tex_saturation", 1.0)
					sm.set_shader_parameter("lit_brightness", 0.96)
					sm.set_shader_parameter("use_normal_tex", false)
					if src_mat is BaseMaterial3D:
						if src_mat.albedo_texture:
							sm.set_shader_parameter("use_albedo_tex", true)
							sm.set_shader_parameter("albedo_tex", src_mat.albedo_texture)
						else:
							sm.set_shader_parameter("use_albedo_tex", false)
						sm.set_shader_parameter("base_color", src_mat.albedo_color)
					mi.set_surface_override_material(s, sm)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = max(1.2, _distance - 0.30)
			_update_camera()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = min(10.0, _distance + 0.30)
			_update_camera()
	elif event is InputEventMouseMotion and _dragging:
		_yaw -= event.relative.x * 0.008
		_pitch = clamp(_pitch - event.relative.y * 0.008, -1.0, 0.5)
		_update_camera()
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_H:
				if _ui_panel:
					_ui_panel.visible = not _ui_panel.visible
				if _state_bar:
					_state_bar.visible = not _state_bar.visible
			KEY_TAB:
				_opt_mode.selected = 1 if _mode_lineup else 0
				_set_mode(not _mode_lineup)
			KEY_SPACE:
				_playing = not _playing
			KEY_LEFT, KEY_COMMA:
				_step_frame(-1)
			KEY_RIGHT, KEY_PERIOD:
				_step_frame(1)
			KEY_1:
				_yaw = 0.0; _pitch = -0.05; _update_camera()
			KEY_2:
				_yaw = PI * 0.45; _pitch = -0.05; _update_camera()
			KEY_3:
				_yaw = PI; _pitch = -0.05; _update_camera()


func _find_node_of_type(root_node: Node, type_name: String) -> Node:
	if root_node.is_class(type_name):
		return root_node
	for c in root_node.get_children():
		var found := _find_node_of_type(c, type_name)
		if found != null:
			return found
	return null


func _collect_meshes(root_node: Node, out: Array[MeshInstance3D]) -> void:
	if root_node is MeshInstance3D:
		out.append(root_node)
	for c in root_node.get_children():
		_collect_meshes(c, out)
