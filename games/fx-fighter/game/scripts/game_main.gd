extends Node3D
## 《格斗！Fx战士！》 Mature True-3D Action Fighting Game Master Controller (v2.0 Complete Polish)
## Features:
##   - Persistent Settings & 1P/2P Custom Keybindings (`SettingsManager`)
##   - 6 Stage-Themed BGM Tracks + Surface Footsteps + Puddle Splashes + Wall Break Debris + Arcade Announcer
##   - High/Mid/Low Mixup + Juggle Air-Combos + 4 Materialized Passives + Hitstop Defender Micro-Shake
##   - PVE 24-Chapter Story (Single-Round Boss w/ Phase 2 + VN Typewriter/Emotions/Log/Auto) + Local PVP (BO1/3/5) + Training + Gallery!

const AudioMgrCls := preload("res://scripts/audio_manager.gd")
const InputBufCls := preload("res://scripts/input_buffer.gd")
const SettingsCls := preload("res://scripts/settings_manager.gd")
const PostFxCls := preload("res://scripts/combat_postfx.gd")
const LOGIC_FPS: float = 60.0

enum GameKind {
	STORY_PVE,
	LOCAL_PVP,
	TRAINING,
}

enum Mode {
	TITLE,
	STORY_SELECT,
	PVP_SELECT,
	TRAINING_SELECT,
	PRE_STORY,
	ROUND_INTRO,
	FIGHT,
	ROUND_FINISH,
	POST_STORY,
	MATCH_RESULT,
}

var _game_kind: GameKind = GameKind.STORY_PVE
var _mode: Mode = Mode.TITLE
var _paused: bool = false

var _stage: StageBuilder
var _vfx: VfxManager
var _postfx: PostFxCls
var _audio: AudioMgrCls
var _ui: UiManager
var _ai: AiController
var _camera: Camera3D

var _fighters_root: Node3D
var _p1: FighterActor
var _p2: FighterActor
var _p1_buf: InputBufCls
var _p2_buf: InputBufCls

# Match & Story state
var _cur_char_id: String = "kurumi"
var _cur_p2_id: String = "mochiko"
var _cur_ch_idx: int = 0
var _cur_ch: Dictionary = {}
var _cur_stage_idx: int = 0
var _p1_won_last: bool = false

# BO3 Rounds & Detailed Match Telemetry
var _rounds_to_win: int = 2
var _p1_wins: int = 0
var _p2_wins: int = 0
var _round_num: int = 1
var _match_elapsed: float = 0.0
var _max_p1_combo: int = 0
var _total_p1_dmg: float = 0.0
var _just_guards: int = 0
var _just_dodges: int = 0
var _throws_landed: int = 0
var _boss_phase2_triggered: bool = false
var _heartbeat_cd: float = 0.0
var _bpm_pulse_t: float = 0.0

# 60Hz Loop & Camera Rig
var _cam_style: String = "yakuza"
var _round_timer: float = 99.0
var _phase_timer: float = 0.0
var _logic_accum: float = 0.0
var _hitstop_frames: int = 0
var _hitstop_defender: FighterActor = null
var _slowmo_timer: float = 0.0
var _shake_amp: float = 0.0
var _cam_fov_offset: float = 0.0
var _cam_punch_vec: Vector3 = Vector3.ZERO
var _super_zoom_timer: float = 0.0
var _super_focus_pos: Vector3 = Vector3.ZERO
var _cam_yaw_offset: float = 0.42
var _cinematic_orbit: float = 0.0
var _dragging_cam: bool = false


func _ready() -> void:
	SettingsCls.load_settings()
	_cam_style = SettingsCls.cam_style

	_stage = StageBuilder.new()
	add_child(_stage)
	_stage.wall_break_occurred.connect(func(_bid: String):
		_shake_amp = maxf(_shake_amp, 0.36)
		_audio.play_sfx("wall_break", 0.04, 1.0)
		var b_pos := _p2.get_pos_3d() if _p2 != null else Vector3(4.5, 1.0, 0.0)
		var st_col: Color = FighterData.get_stage(_cur_stage_idx).get("accent_color", Color(0.58, 0.88, 1.0))
		_vfx.spawn_wall_break_debris(b_pos, st_col)
		if _postfx != null:
			_postfx.trigger_shockwave(_world_to_screen_uv(b_pos + Vector3(0.0, 1.0, 0.0)), 0.072)
			_postfx.trigger_chromatic(0.022, 0.18)
		_ui.show_banner("WALL BREAK!", "场景边界破碎 · 飞溅破片震撼冲击!", 0.95, true)
	)

	_vfx = VfxManager.new()
	add_child(_vfx)

	_postfx = PostFxCls.new()
	add_child(_postfx)

	_audio = AudioMgrCls.new()
	add_child(_audio)
	_audio.set_bgm_volume(SettingsCls.bgm_volume)
	_audio.set_sfx_volume(SettingsCls.sfx_volume)
	_audio.set_muted(SettingsCls.muted)

	_fighters_root = Node3D.new()
	add_child(_fighters_root)

	_camera = Camera3D.new()
	_camera.fov = 44.0
	_camera.far = 650.0
	_camera.cull_mask = 3
	_camera.position = Vector3(0.0, 2.2, 5.2)
	add_child(_camera)

	_ai = AiController.new()
	_p1_buf = InputBufCls.new()
	_p2_buf = InputBufCls.new()
	_p1_buf.reset()
	_p2_buf.reset()

	_ui = UiManager.new()
	add_child(_ui)
	_ui.bind_audio(_audio)
	_ui.open_story_select_requested.connect(_enter_story_select)
	_ui.open_pvp_select_requested.connect(_enter_pvp_select)
	_ui.open_training_select_requested.connect(_enter_training_select)
	_ui.start_story_chapter_requested.connect(_start_story_chapter)
	_ui.start_pvp_match_requested.connect(_start_pvp_match)
	_ui.start_training_requested.connect(_start_training)
	_ui.story_preview_changed.connect(_on_preview_changed)
	_ui.dialogue_finished_signal.connect(_on_vn_finished)
	_ui.retry_chapter_requested.connect(_on_retry_match)
	_ui.next_chapter_requested.connect(func(): _start_story_chapter(_cur_char_id, mini(5, _cur_ch_idx + 1)))
	_ui.back_to_story_select_requested.connect(_on_back_to_menu)
	_ui.pause_resume_requested.connect(func(): _set_paused(false))
	_ui.pause_restart_requested.connect(func():
		_set_paused(false)
		_on_retry_match()
	)
	_ui.pause_quit_requested.connect(func():
		_set_paused(false)
		_on_back_to_menu()
	)
	_ui.toggle_shader_requested.connect(func():
		var m := _stage.toggle_stage_shader()
		SettingsCls.stage_shader = m
		SettingsCls.save_settings()
		_ui.show_banner("STAGE SHADER", "切换场景渲染：%s" % ("GGST 三渲二 NPR" if m == "stylized_npr" else "次世代 PBR 混搭"), 0.85, false)
	)
	_ui.quality_preset_changed.connect(func(preset: String):
		SettingsCls.quality_preset = preset
		SettingsCls.save_settings()
		_stage.set_quality_preset(preset, _camera)
		_postfx.set_quality_preset(preset)
		var label := "次世代极致 (Ultra)" if preset == "ultra" else ("均衡流畅 (Balanced)" if preset == "balanced" else "竞技纯净 (Competitive)")
		_ui.show_banner("QUALITY PRESET", "画质档位已切换：%s" % label, 0.85, false)
	)
	_ui.camera_style_changed.connect(func(style_name: String):
		_cam_style = style_name
		SettingsCls.cam_style = style_name
		SettingsCls.save_settings()
	)
	_ui.training_dummy_mode_changed.connect(func(idx: int):
		_ai.dummy_mode = idx as AiController.DummyMode
	)
	_ui.training_reset_requested.connect(_reset_training_positions)

	_stage.load_stage(FighterData.get_stage(0))
	if SettingsCls.stage_shader != _stage.get_active_style():
		_stage.toggle_stage_shader()
	_stage.set_quality_preset(SettingsCls.quality_preset, _camera)
	_postfx.set_quality_preset(SettingsCls.quality_preset)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_spawn_actors("kurumi", {"boss_id": "mochiko", "boss_name": "小金 萌智子", "boss_title": "", "hp_mult": 1.0, "aura": Color.TRANSPARENT}, 0)
	_mode = Mode.TITLE
	_audio.play_bgm("title")


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if _ui == null or Time.get_ticks_msec() < 2500:
		return  # Ignore initial boot enumeration of already-plugged controllers so Title screen stays clean!
	var jname := Input.get_joy_name(device) if connected else "手柄"
	if connected:
		_rumble(device, 0.35, 0.25, 0.16)
		if _mode == Mode.FIGHT:
			_ui.show_banner("GAMEPAD READY", "已连接手柄 #%d (%s)" % [device + 1, jname], 1.1, false)
	elif _mode == Mode.FIGHT:
		_ui.show_banner("GAMEPAD OFF", "手柄 #%d 已断开" % [device + 1], 0.9, false)


func _rumble(p_idx: int, weak: float, strong: float, dur: float) -> void:
	var pads := Input.get_connected_joypads()
	if p_idx >= 0 and p_idx < pads.size():
		Input.start_joy_vibration(pads[p_idx], clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), dur)


func _set_paused(flag: bool) -> void:
	_paused = flag
	_ui.set_pause_visible(flag, _cur_char_id, _cam_style, _stage.get_active_style(), _stage.get_quality_preset())


func _enter_story_select() -> void:
	_paused = false
	_mode = Mode.STORY_SELECT
	_game_kind = GameKind.STORY_PVE
	_vfx.clear_all()
	_postfx.clear_all()
	_ui.show_story_select()
	_audio.play_bgm("title")


func _enter_pvp_select() -> void:
	_paused = false
	_mode = Mode.PVP_SELECT
	_game_kind = GameKind.LOCAL_PVP
	_vfx.clear_all()
	_postfx.clear_all()
	_ui.show_pvp_select()
	_audio.play_bgm("title")


func _enter_training_select() -> void:
	_paused = false
	_mode = Mode.TRAINING_SELECT
	_game_kind = GameKind.TRAINING
	_vfx.clear_all()
	_postfx.clear_all()
	_ui.show_training_select()
	_audio.play_bgm("title")


func _on_back_to_menu() -> void:
	if _game_kind == GameKind.STORY_PVE:
		_enter_story_select()
	elif _game_kind == GameKind.LOCAL_PVP:
		_enter_pvp_select()
	else:
		_enter_training_select()


func _on_retry_match() -> void:
	if _game_kind == GameKind.STORY_PVE:
		_start_story_chapter(_cur_char_id, _cur_ch_idx)
	elif _game_kind == GameKind.LOCAL_PVP:
		_start_pvp_match(_cur_char_id, _cur_p2_id, _cur_stage_idx, _rounds_to_win)
	else:
		_start_training(_cur_char_id, _cur_p2_id, _cur_stage_idx)


func _on_preview_changed(char_id: String, stage_idx: int, opp_id: String) -> void:
	if not (_mode in [Mode.STORY_SELECT, Mode.PVP_SELECT, Mode.TRAINING_SELECT]):
		return
	_cur_char_id = char_id
	_cur_p2_id = opp_id
	_cur_stage_idx = stage_idx
	_stage.load_stage(FighterData.get_stage(stage_idx))
	var dummy_ch := {"boss_id": opp_id, "boss_name": FighterData.get_char(opp_id)["name"], "boss_title": "", "hp_mult": 1.0, "aura": Color.TRANSPARENT}
	_spawn_actors(char_id, dummy_ch, stage_idx)


func _spawn_actors(p1_id: String, ch: Dictionary, stage_idx: int) -> void:
	var sc := FighterData.get_stage(stage_idx)
	for c in _fighters_root.get_children():
		c.queue_free()
	_p1 = FighterActor.new()
	_fighters_root.add_child(_p1)
	_p1.setup(0, p1_id, sc, 1.0)

	_p2 = FighterActor.new()
	_fighters_root.add_child(_p2)
	_p2.setup(
		1,
		str(ch["boss_id"]),
		sc,
		float(ch.get("hp_mult", 1.0)),
		str(ch.get("boss_name", "")),
		str(ch.get("boss_title", "")),
		ch.get("aura", Color.TRANSPARENT)
	)
	_p1.reset_for_round(Vector3(-1.4, 0.0, 0.9), Vector3(1.4, 0.0, -0.9))
	_p2.reset_for_round(Vector3(1.4, 0.0, -0.9), Vector3(-1.4, 0.0, 0.9))


func _reset_common_combat_vars() -> void:
	_vfx.clear_all()
	_postfx.clear_all()
	_p1_buf.reset()
	_p2_buf.reset()
	_round_timer = 99.0
	_hitstop_frames = 0
	_hitstop_defender = null
	_slowmo_timer = 0.0
	_shake_amp = 0.0
	_cam_fov_offset = 0.0
	_cam_punch_vec = Vector3.ZERO
	_super_zoom_timer = 0.0
	_cam_yaw_offset = 0.36
	_cinematic_orbit = 0.0
	_match_elapsed = 0.0
	_max_p1_combo = 0
	_total_p1_dmg = 0.0
	_just_guards = 0
	_just_dodges = 0
	_throws_landed = 0
	_boss_phase2_triggered = false
	_heartbeat_cd = 0.0


func _play_stage_bgm() -> void:
	var st := FighterData.get_stage(_cur_stage_idx)
	_audio.play_bgm(str(st.get("bgm_track", "battle")))


func _start_story_chapter(char_id: String, ch_idx: int) -> void:
	_game_kind = GameKind.STORY_PVE
	_cam_style = "yakuza"
	_cur_char_id = char_id
	_cur_ch_idx = clampi(ch_idx, 0, 5)
	_cur_ch = StoryData.get_chapter(char_id, _cur_ch_idx)
	_cur_p2_id = str(_cur_ch["boss_id"])
	_cur_stage_idx = int(_cur_ch["stage_idx"])
	_rounds_to_win = 1
	_p1_wins = 0
	_p2_wins = 0
	_round_num = 1
	_ai.difficulty = int(_cur_ch.get("ai_diff", 1))
	_ai.dummy_mode = AiController.DummyMode.CPU_FIGHT
	_ai.reset()

	_reset_common_combat_vars()
	_stage.load_stage(FighterData.get_stage(_cur_stage_idx))
	_spawn_actors(char_id, _cur_ch, _cur_stage_idx)
	_p1.meter = 100.0
	_p2.meter = 60.0

	var st_name := str(FighterData.get_stage(_cur_stage_idx)["name"])
	_ui.show_battle(char_id, _cur_ch, false, 1, 0, 0, false)
	_ui.update_hud(_p1, _p2, _round_timer, 0, 0, 0.0)
	_mode = Mode.PRE_STORY
	_audio.play_bgm("story")
	_ui.start_vn_dialogue(char_id, _cur_p2_id, "%s  |  %s" % [str(_cur_ch["title"]), st_name], _cur_ch["pre"])


func _start_pvp_match(p1_id: String, p2_id: String, stage_idx: int, rounds_to_win: int) -> void:
	_game_kind = GameKind.LOCAL_PVP
	_cam_style = "tekken_dual"
	_cur_char_id = p1_id
	_cur_p2_id = p2_id
	_cur_stage_idx = stage_idx
	_rounds_to_win = clampi(rounds_to_win, 1, 3)
	_p1_wins = 0
	_p2_wins = 0
	_round_num = 1
	_cur_ch = {
		"title": "LOCAL PVP · BO%d" % (_rounds_to_win * 2 - 1),
		"boss_id": p2_id,
		"boss_name": FighterData.get_char(p2_id)["name"],
		"boss_title": "2P 挑战者",
		"hp_mult": 1.0,
		"aura": Color.TRANSPARENT,
	}
	_reset_common_combat_vars()
	_stage.load_stage(FighterData.get_stage(stage_idx))
	_spawn_actors(p1_id, _cur_ch, stage_idx)
	_begin_pvp_round(false)


func _begin_pvp_round(keep_meter: bool) -> void:
	_vfx.clear_all()
	_p1_buf.reset()
	_p2_buf.reset()
	_round_timer = 99.0
	_hitstop_frames = 0
	_hitstop_defender = null
	_slowmo_timer = 0.0
	_p1.reset_for_round(Vector3(-1.8, 0.0, 0.0), Vector3(1.8, 0.0, 0.0), keep_meter)
	_p2.reset_for_round(Vector3(1.8, 0.0, 0.0), Vector3(-1.8, 0.0, 0.0), keep_meter)
	_ui.show_battle(_cur_char_id, _cur_ch, true, _rounds_to_win, _p1_wins, _p2_wins, false)
	_ui.update_hud(_p1, _p2, _round_timer, 0, 0, 0.0)
	_mode = Mode.ROUND_INTRO
	_phase_timer = 1.35
	_play_stage_bgm()
	_audio.play_sfx("announcer_round", 0.02, 0.92)
	var r_title := "FINAL ROUND" if (_p1_wins == _rounds_to_win - 1 and _p2_wins == _rounds_to_win - 1 and _rounds_to_win > 1) else ("ROUND %d" % _round_num)
	_ui.show_banner(r_title, "1P %s  VS  2P %s" % [FighterData.get_char(_cur_char_id)["name"], FighterData.get_char(_cur_p2_id)["name"]], 1.25, true)


func _start_training(p1_id: String, dummy_id: String, stage_idx: int) -> void:
	_game_kind = GameKind.TRAINING
	_cam_style = "yakuza"
	_cur_char_id = p1_id
	_cur_p2_id = dummy_id
	_cur_stage_idx = stage_idx
	_rounds_to_win = 1
	_ai.difficulty = 1
	_ai.dummy_mode = AiController.DummyMode.STAND
	_ai.reset()
	_cur_ch = {
		"title": "训练场 · TRAINING",
		"boss_id": dummy_id,
		"boss_name": FighterData.get_char(dummy_id)["name"],
		"boss_title": "练习假人",
		"hp_mult": 1.0,
		"aura": Color.TRANSPARENT,
	}
	_reset_common_combat_vars()
	_stage.load_stage(FighterData.get_stage(stage_idx))
	_spawn_actors(p1_id, _cur_ch, stage_idx)
	_p1.meter = 300.0
	_p2.meter = 300.0
	_ui.show_battle(p1_id, _cur_ch, false, 1, 0, 0, true)
	_ui.update_hud(_p1, _p2, 99.0, 0, 0, 0.0)
	_mode = Mode.FIGHT
	_play_stage_bgm()
	_ui.show_banner("TRAINING MODE", "自由练习连段 · 下段(↓+K) / 破蹲(↑+K) / 帧数据已开启", 1.1, false)


func _reset_training_positions() -> void:
	if _p1 == null or _p2 == null:
		return
	_vfx.clear_all()
	_p1.reset_for_round(Vector3(-1.4, 0.0, 0.6), Vector3(1.4, 0.0, -0.6))
	_p2.reset_for_round(Vector3(1.4, 0.0, -0.6), Vector3(-1.4, 0.0, 0.6))
	_p1.meter = 300.0
	_p2.meter = 300.0
	_audio.play_sfx("ui_click")


func _on_vn_finished() -> void:
	if _mode == Mode.PRE_STORY:
		_p1_buf.reset()
		_p2_buf.reset()
		if _p1 != null and is_instance_valid(_p1):
			_p1.reset_for_round(Vector3(-1.4, 0.0, 0.9), Vector3(1.4, 0.0, -0.9), true)
		if _p2 != null and is_instance_valid(_p2):
			_p2.reset_for_round(Vector3(1.4, 0.0, -0.9), Vector3(-1.4, 0.0, 0.9), true)
		_ui.show_battle(_cur_char_id, _cur_ch, false, 1, 0, 0, false)
		_ui.update_hud(_p1, _p2, _round_timer, 0, 0, 0.0)
		_mode = Mode.ROUND_INTRO
		_phase_timer = 1.55
		_play_stage_bgm()
		_audio.play_sfx("announcer_round", 0.02, 0.92)
		_ui.show_banner(str(_cur_ch["boss_name"]), "%s  ·  BOSS 登场！" % str(_cur_ch["boss_title"]), 1.45, true)
	elif _mode == Mode.POST_STORY:
		_mode = Mode.MATCH_RESULT
		var story_cleared_now := (_cur_ch_idx == 5)
		var perfect_defs := _just_guards + _just_dodges
		var grade := StoryData.compute_rank(_p1.hp / _p1.max_hp, _max_p1_combo, perfect_defs, _match_elapsed)
		StoryData.save_chapter_clear(_cur_char_id, _cur_ch_idx, grade)
		_audio.play_sfx("announcer_victory", 0.02, 0.90)
		var stats := {
			"total_dmg": int(_total_p1_dmg),
			"max_combo": _max_p1_combo,
			"just_guards": _just_guards,
			"just_dodges": _just_dodges,
			"throws": _throws_landed,
			"elapsed": _match_elapsed,
		}
		_ui.show_chapter_result(true, _cur_ch_idx, str(_cur_ch["title"]), story_cleared_now, grade, stats)


func _unhandled_input(event: InputEvent) -> void:
	if _ui.handle_rebind_input(event):
		return
	if event is InputEventJoypadButton and event.pressed:
		# Global Gamepad Start/Options (Pause in battle, quick-start on Title)
		if event.button_index == JOY_BUTTON_START:
			if _ui.is_vn_active():
				_ui.skip_vn()
				return
			if _mode in [Mode.ROUND_INTRO, Mode.FIGHT, Mode.ROUND_FINISH]:
				_audio.play_sfx("ui_click")
				_set_paused(not _paused)
				return
			if _mode == Mode.TITLE and not _ui.is_gallery_open():
				_audio.play_sfx("ui_confirm")
				_enter_story_select()
				return
		# VN Dialogue dedicated gamepad icon controls (A=Next, Y=Auto, X=Log, RB=Skip, B=Close Log)
		if _ui.is_vn_active():
			if event.button_index == JOY_BUTTON_A:
				_ui.advance_vn()
				return
			elif event.button_index == JOY_BUTTON_Y:
				_ui.toggle_vn_auto()
				return
			elif event.button_index == JOY_BUTTON_X:
				_ui.toggle_vn_log()
				return
			elif event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
				_ui.skip_vn()
				return
			elif event.button_index == JOY_BUTTON_B:
				if _ui._vn_log_modal.visible:
					_ui._vn_log_modal.visible = false
				return
		# Select/Back toggles PBR <-> NPR stage shader; L3 resets Training positions
		if event.button_index == JOY_BUTTON_BACK and _mode == Mode.FIGHT and not _paused:
			var mode_str := _stage.toggle_stage_shader()
			SettingsCls.stage_shader = mode_str
			SettingsCls.save_settings()
			_audio.play_sfx("ui_click")
			_ui.show_banner("STAGE SHADER", "切换场景渲染：%s" % ("GGST 三渲二 NPR" if mode_str == "stylized_npr" else "次世代 PBR 混搭"), 0.85, false)
			return
		if event.button_index == JOY_BUTTON_LEFT_STICK and _game_kind == GameKind.TRAINING and _mode == Mode.FIGHT and not _paused:
			_reset_training_positions()
			return
		# Universal B / Circle back navigation across Pause, Gallery, Select, and Result screens
		if event.button_index == JOY_BUTTON_B:
			if _paused:
				_set_paused(false)
				return
			if _ui.is_gallery_open():
				_audio.play_sfx("ui_back")
				_ui._gallery_overlay.visible = false
				if _ui._btn_title_story:
					_ui._btn_title_story.grab_focus()
				return
			if _mode in [Mode.STORY_SELECT, Mode.PVP_SELECT, Mode.TRAINING_SELECT]:
				_audio.play_sfx("ui_back")
				_ui.show_title()
				_mode = Mode.TITLE
				return
			if _mode == Mode.MATCH_RESULT:
				_on_back_to_menu()
				return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_dragging_cam = event.pressed
	elif event is InputEventMouseMotion and _dragging_cam and _mode == Mode.FIGHT and not _paused:
		_cam_yaw_offset = clampf(_cam_yaw_offset - event.relative.x * 0.006, -1.25, 1.25)
	elif event is InputEventKey and event.pressed and not event.echo:
		if _ui.is_vn_active():
			if event.keycode in [KEY_ENTER, KEY_SPACE]:
				_ui.advance_vn()
			elif event.keycode == KEY_ESCAPE:
				_on_back_to_menu()
			return
		if event.keycode == KEY_F2:
			var mode_str := _stage.toggle_stage_shader()
			SettingsCls.stage_shader = mode_str
			SettingsCls.save_settings()
			_audio.play_sfx("ui_click")
			_ui.show_banner("STAGE SHADER", "切换场景渲染：%s" % ("GGST 三渲二 NPR" if mode_str == "stylized_npr" else "次世代 PBR 混搭"), 0.85, false)
			return
		if event.keycode == KEY_F1 and _game_kind == GameKind.TRAINING and _mode == Mode.FIGHT:
			_reset_training_positions()
			return
		if event.keycode == KEY_ESCAPE and _mode in [Mode.ROUND_INTRO, Mode.FIGHT, Mode.ROUND_FINISH]:
			_audio.play_sfx("ui_click")
			_set_paused(not _paused)
			return
		if event.keycode == KEY_ESCAPE and _mode == Mode.MATCH_RESULT:
			_on_back_to_menu()
		elif event.keycode == KEY_ENTER and _mode == Mode.TITLE and not _ui.is_gallery_open():
			_audio.play_sfx("ui_confirm")
			_enter_story_select()


func _read_player_input(p_idx: int, buf: InputBufCls) -> Dictionary:
	var ix := 0.0
	var iz := 0.0
	var raw := {}
	var guard_held := false

	var pads := Input.get_connected_joypads()
	if p_idx == 0:
		if Input.is_key_pressed(KEY_A): ix -= 1.0
		if Input.is_key_pressed(KEY_D): ix += 1.0
		if Input.is_key_pressed(KEY_W): iz += 1.0
		if Input.is_key_pressed(KEY_S): iz -= 1.0
		if _game_kind != GameKind.LOCAL_PVP:
			if Input.is_key_pressed(KEY_LEFT): ix -= 1.0
			if Input.is_key_pressed(KEY_RIGHT): ix += 1.0
			if Input.is_key_pressed(KEY_UP): iz += 1.0
			if Input.is_key_pressed(KEY_DOWN): iz -= 1.0
		var pad0 := pads[0] if pads.size() > 0 else -1
		var p0_guard := false
		var p0_dodge := false
		var p0_punch := false
		var p0_kick := false
		var p0_spec := false
		var p0_throw := false
		var p0_nanpin := false
		var p0_super := false
		var p0_jump := false
		if pad0 >= 0:
			var gx := Input.get_joy_axis(pad0, JOY_AXIS_LEFT_X)
			var gy := -Input.get_joy_axis(pad0, JOY_AXIS_LEFT_Y)
			if absf(gx) > 0.22: ix += gx
			if absf(gy) > 0.22: iz += gy
			if Input.is_joy_button_pressed(pad0, JOY_BUTTON_DPAD_LEFT): ix -= 1.0
			if Input.is_joy_button_pressed(pad0, JOY_BUTTON_DPAD_RIGHT): ix += 1.0
			if Input.is_joy_button_pressed(pad0, JOY_BUTTON_DPAD_UP): iz += 1.0
			if Input.is_joy_button_pressed(pad0, JOY_BUTTON_DPAD_DOWN): iz -= 1.0
			p0_guard = Input.is_joy_button_pressed(pad0, JOY_BUTTON_LEFT_SHOULDER)
			p0_throw = Input.is_joy_button_pressed(pad0, JOY_BUTTON_RIGHT_SHOULDER)
			p0_dodge = Input.get_joy_axis(pad0, JOY_AXIS_TRIGGER_LEFT) > 0.42
			p0_super = Input.get_joy_axis(pad0, JOY_AXIS_TRIGGER_RIGHT) > 0.42
			p0_punch = Input.is_joy_button_pressed(pad0, JOY_BUTTON_X)
			p0_kick = Input.is_joy_button_pressed(pad0, JOY_BUTTON_Y)
			p0_spec = Input.is_joy_button_pressed(pad0, JOY_BUTTON_B)
			p0_jump = Input.is_joy_button_pressed(pad0, JOY_BUTTON_A)
			p0_nanpin = Input.is_joy_button_pressed(pad0, JOY_BUTTON_RIGHT_STICK) or (p0_punch and p0_spec)
		guard_held = Input.is_key_pressed(SettingsCls.get_key(0, "guard")) or p0_guard
		raw = {
			"dodge": Input.is_key_pressed(SettingsCls.get_key(0, "dodge")) or p0_dodge,
			"punch": Input.is_key_pressed(SettingsCls.get_key(0, "punch")) or p0_punch,
			"kick": Input.is_key_pressed(SettingsCls.get_key(0, "kick")) or p0_kick,
			"low_kick": Input.is_key_pressed(KEY_V),
			"overhead": Input.is_key_pressed(KEY_B),
			"special": Input.is_key_pressed(SettingsCls.get_key(0, "special")) or p0_spec,
			"throw": Input.is_key_pressed(SettingsCls.get_key(0, "throw")) or p0_throw,
			"nanpin": false,
			"super": Input.is_key_pressed(SettingsCls.get_key(0, "super")) or Input.is_key_pressed(KEY_I) or p0_super,
			"jump": Input.is_key_pressed(SettingsCls.get_key(0, "jump")) or p0_jump,
		}
	else:
		if Input.is_key_pressed(KEY_LEFT): ix -= 1.0
		if Input.is_key_pressed(KEY_RIGHT): ix += 1.0
		if Input.is_key_pressed(KEY_UP): iz += 1.0
		if Input.is_key_pressed(KEY_DOWN): iz -= 1.0
		var pad1 := pads[1] if pads.size() > 1 else -1
		var p1_guard := false
		var p1_dodge := false
		var p1_punch := false
		var p1_kick := false
		var p1_spec := false
		var p1_throw := false
		var p1_nanpin := false
		var p1_super := false
		var p1_jump := false
		if pad1 >= 0:
			var gx2 := Input.get_joy_axis(pad1, JOY_AXIS_LEFT_X)
			var gy2 := -Input.get_joy_axis(pad1, JOY_AXIS_LEFT_Y)
			if absf(gx2) > 0.22: ix += gx2
			if absf(gy2) > 0.22: iz += gy2
			if Input.is_joy_button_pressed(pad1, JOY_BUTTON_DPAD_LEFT): ix -= 1.0
			if Input.is_joy_button_pressed(pad1, JOY_BUTTON_DPAD_RIGHT): ix += 1.0
			if Input.is_joy_button_pressed(pad1, JOY_BUTTON_DPAD_UP): iz += 1.0
			if Input.is_joy_button_pressed(pad1, JOY_BUTTON_DPAD_DOWN): iz -= 1.0
			p1_guard = Input.is_joy_button_pressed(pad1, JOY_BUTTON_LEFT_SHOULDER)
			p1_throw = Input.is_joy_button_pressed(pad1, JOY_BUTTON_RIGHT_SHOULDER)
			p1_dodge = Input.get_joy_axis(pad1, JOY_AXIS_TRIGGER_LEFT) > 0.42
			p1_super = Input.get_joy_axis(pad1, JOY_AXIS_TRIGGER_RIGHT) > 0.42
			p1_punch = Input.is_joy_button_pressed(pad1, JOY_BUTTON_X)
			p1_kick = Input.is_joy_button_pressed(pad1, JOY_BUTTON_Y)
			p1_spec = Input.is_joy_button_pressed(pad1, JOY_BUTTON_B)
			p1_jump = Input.is_joy_button_pressed(pad1, JOY_BUTTON_A)
			p1_nanpin = Input.is_joy_button_pressed(pad1, JOY_BUTTON_RIGHT_STICK) or (p1_punch and p1_spec)
		guard_held = Input.is_key_pressed(SettingsCls.get_key(1, "guard")) or Input.is_key_pressed(KEY_SEMICOLON) or p1_guard
		raw = {
			"dodge": Input.is_key_pressed(SettingsCls.get_key(1, "dodge")) or Input.is_key_pressed(KEY_SLASH) or p1_dodge,
			"punch": Input.is_key_pressed(SettingsCls.get_key(1, "punch")) or Input.is_key_pressed(KEY_COMMA) or p1_punch,
			"kick": Input.is_key_pressed(SettingsCls.get_key(1, "kick")) or Input.is_key_pressed(KEY_PERIOD) or p1_kick,
			"low_kick": false,
			"overhead": false,
			"special": Input.is_key_pressed(SettingsCls.get_key(1, "special")) or Input.is_key_pressed(KEY_APOSTROPHE) or p1_spec,
			"throw": Input.is_key_pressed(SettingsCls.get_key(1, "throw")) or Input.is_key_pressed(KEY_BRACKETLEFT) or p1_throw,
			"nanpin": false,
			"super": Input.is_key_pressed(SettingsCls.get_key(1, "super")) or Input.is_key_pressed(KEY_BACKSLASH) or p1_super,
			"jump": Input.is_key_pressed(SettingsCls.get_key(1, "jump")) or p1_jump,
		}

	var cam_fwd := -_camera.global_transform.basis.z
	cam_fwd.y = 0.0
	cam_fwd = cam_fwd.normalized() if cam_fwd.length_squared() > 0.001 else Vector3.FORWARD
	var cam_right := _camera.global_transform.basis.x
	cam_right.y = 0.0
	cam_right = cam_right.normalized() if cam_right.length_squared() > 0.001 else Vector3.RIGHT

	var move_vec := cam_fwd * iz + cam_right * ix
	if move_vec.length_squared() > 1.0:
		move_vec = move_vec.normalized()

	buf.feed(raw, Vector2(ix, iz))
	return buf.build_step_input(move_vec, guard_held, iz < -0.5)


func _process(delta: float) -> void:
	_ui.step_vn(minf(delta, 0.05))
	if _paused:
		return
	var raw_dt := minf(delta, 0.05)
	var dt := raw_dt
	if _slowmo_timer > 0.0:
		_slowmo_timer = maxf(0.0, _slowmo_timer - raw_dt)
		dt = raw_dt * 0.35

	_stage.step(dt)
	var bpm_hot := (_mode == Mode.FIGHT and _p1 != null and _p1.char_id == "kurumi" and _p1.passive_val >= 140.0)
	if bpm_hot:
		_bpm_pulse_t += raw_dt * 7.5
	_postfx.set_bpm_vignette(bpm_hot, _bpm_pulse_t)
	_postfx.step(raw_dt)

	if _mode == Mode.FIGHT and _cam_style == "yakuza":
		if Input.is_key_pressed(KEY_Q):
			_cam_yaw_offset = clampf(_cam_yaw_offset - dt * 1.4, -1.25, 1.25)
		if Input.is_key_pressed(KEY_E):
			_cam_yaw_offset = clampf(_cam_yaw_offset + dt * 1.4, -1.25, 1.25)
		var pads_cam := Input.get_connected_joypads()
		if pads_cam.size() > 0:
			var rx := Input.get_joy_axis(pads_cam[0], JOY_AXIS_RIGHT_X)
			if absf(rx) > 0.24:
				_cam_yaw_offset = clampf(_cam_yaw_offset + rx * dt * 1.8, -1.25, 1.25)

	if _mode in [Mode.TITLE, Mode.STORY_SELECT, Mode.PVP_SELECT, Mode.TRAINING_SELECT, Mode.PRE_STORY, Mode.POST_STORY]:
		_cinematic_orbit += dt * 0.26
		if _p1 and _p2:
			var is_vn := (_mode == Mode.PRE_STORY or _mode == Mode.POST_STORY) and _ui.is_vn_active()
			if is_vn:
				# Stage both live 3D characters at an intimate conversational distance, angled 3/4 open toward the cinema camera!
				var p1_tgt := Vector3(-0.78, 0.0, 0.08)
				var p2_tgt := Vector3(0.78, 0.0, -0.08)
				var p1_cur := _p1.get_pos_3d().lerp(p1_tgt, minf(1.0, dt * 10.0))
				var p2_cur := _p2.get_pos_3d().lerp(p2_tgt, minf(1.0, dt * 10.0))
				_p1.pos_x = p1_cur.x; _p1.pos_y = 0.0; _p1.pos_z = p1_cur.z; _p1.position = p1_cur
				_p2.pos_x = p2_cur.x; _p2.pos_y = 0.0; _p2.pos_z = p2_cur.z; _p2.position = p2_cur
				var vn_st: Dictionary = _ui.get_vn_acting_state()
				var p1_spk := str(vn_st.get("side", "p1")) == "p1"
				var vn_emo := str(vn_st.get("emotion", "normal"))
				var vn_typ := bool(vn_st.get("is_typing", false))
				var vn_el := float(vn_st.get("line_elapsed", 0.0))
				# Turn ~60 deg open toward camera (+Z) when speaking so face & micro-expressions shine!
				# Never rotate outer FighterActor node (yaw_rad is applied inside _sync_transform -> _model_root.basis!)
				_p1.rotation = Vector3.ZERO
				_p2.rotation = Vector3.ZERO
				_p1.yaw_rad = lerp_angle(_p1.yaw_rad, -1.08 if p1_spk else -0.68, minf(1.0, dt * 7.5))
				_p2.yaw_rad = lerp_angle(_p2.yaw_rad, -2.06 if not p1_spk else -2.46, minf(1.0, dt * 7.5))
				_p1._sync_transform()
				_p2._sync_transform()
				# Use PoseWear-referenced living showcase pose (vn_pose) during pre/post VN dialogue!
				_p1.state = FighterActor.State.SHOWCASE
				_p2.state = FighterActor.State.SHOWCASE
				_p1.state_frame += 1
				_p2.state_frame += 1
				_p1._update_animation()
				_p2._update_animation()
				_p1.step_vn_acting(dt, p1_spk, vn_emo, vn_typ, vn_el)
				_p2.step_vn_acting(dt, not p1_spk, vn_emo, vn_typ, vn_el)
			else:
				_p1.state = FighterActor.State.VICTORY if _mode == Mode.POST_STORY else FighterActor.State.SHOWCASE
				_p2.state = FighterActor.State.KO if _mode == Mode.POST_STORY else FighterActor.State.SHOWCASE
				_p1.state_frame += 1
				_p2.state_frame += 1
				_p1._update_animation()
				_p2._update_animation()
		_update_camera(dt)
		return

	if _mode == Mode.ROUND_INTRO:
		_phase_timer -= dt
		if _phase_timer <= 0.0:
			_mode = Mode.FIGHT
			_audio.play_sfx("announcer_fight", 0.02, 0.95)
			_ui.show_banner("FIGHT!", "满仓开战！" if _game_kind == GameKind.STORY_PVE else "双方开战！", 0.65, false)
	elif _mode == Mode.ROUND_FINISH:
		_phase_timer -= dt
		if _phase_timer <= 0.0:
			_handle_round_finish_transition()
	elif _mode == Mode.FIGHT:
		_match_elapsed += dt
		# Kurumi BPM >= 140 rhythmic heartbeat audio pulse!
		if _p1 != null and _p1.char_id == "kurumi" and _p1.passive_val >= 140.0:
			_heartbeat_cd -= dt
			if _heartbeat_cd <= 0.0:
				_heartbeat_cd = 0.55
				_audio.play_sfx("heartbeat", 0.03, 0.45)

		if _game_kind != GameKind.TRAINING:
			_round_timer = maxf(0.0, _round_timer - dt)
			if _round_timer <= 0.0:
				_finish_round(_p1.hp >= _p2.hp, "TIME OVER · 收盘结算!")
		else:
			if _ui.training_panel.auto_heal and _p2.combo_taken == 0 and _p2.state in [FighterActor.State.IDLE, FighterActor.State.WALK, FighterActor.State.GUARD]:
				_p2.hp = minf(_p2.max_hp, _p2.hp + _p2.max_hp * 0.55 * dt)
				_p1.hp = minf(_p1.max_hp, _p1.hp + _p1.max_hp * 0.55 * dt)
			if _ui.training_panel.infinite_meter:
				_p1.meter = 300.0
				_p2.meter = 300.0

	# Deterministic 60Hz 3D Combat Loop + Hitstop Defender Micro-Shake!
	_logic_accum += dt
	var step_dt := 1.0 / LOGIC_FPS
	while _logic_accum >= step_dt:
		_logic_accum -= step_dt
		if _hitstop_frames > 0:
			_hitstop_frames -= 1
			if _p1 != null and is_instance_valid(_p1):
				_p1.set_hitstop_freeze(_hitstop_frames > 0)
			if _p2 != null and is_instance_valid(_p2):
				_p2.set_hitstop_freeze(_hitstop_frames > 0)
			if _hitstop_defender != null and is_instance_valid(_hitstop_defender):
				_hitstop_defender.set_hitstop_vibration(_hitstop_frames > 0, _hitstop_frames)
			continue
		if _p1 != null and is_instance_valid(_p1):
			_p1.set_hitstop_freeze(false)
		if _p2 != null and is_instance_valid(_p2):
			_p2.set_hitstop_freeze(false)
		if _hitstop_defender != null and is_instance_valid(_hitstop_defender):
			_hitstop_defender.set_hitstop_vibration(false, 0)
			_hitstop_defender = null

		if _mode == Mode.FIGHT:
			var p1_in := _read_player_input(0, _p1_buf)
			var p2_in: Dictionary = _read_player_input(1, _p2_buf) if _game_kind == GameKind.LOCAL_PVP else _ai.compute_input(_p2, _p1)
			_p1.step_logic(p1_in, _p2, _vfx, _check_3d_melee_hit, _on_super_flash, _on_fighter_event)
			_p2.step_logic(p2_in, _p1, _vfx, _check_3d_melee_hit, _on_super_flash, _on_fighter_event)
			_resolve_3d_pushboxes()
			_vfx.step(step_dt, [_p1, _p2], _on_projectile_hit)
			_check_boss_phase2()
		elif _mode in [Mode.ROUND_INTRO, Mode.ROUND_FINISH, Mode.MATCH_RESULT]:
			var empty_in := {"move_vec": Vector3.ZERO}
			_p1.step_logic(empty_in, _p2, _vfx, func(_a, _b, _c): pass, func(_a, _b): pass)
			_p2.step_logic(empty_in, _p1, _vfx, func(_a, _b, _c): pass, func(_a, _b): pass)
			_vfx.step(step_dt, [_p1, _p2], func(_a, _b, _c, _d): pass)

	_update_camera(dt)
	_ui.update_hud(_p1, _p2, _round_timer, _p2.combo_taken, _p1.combo_taken, dt)
	if _game_kind == GameKind.TRAINING:
		_ui.training_panel.update_telemetry(_p1, _p2, _p1_buf, _max_p1_combo)


func _check_boss_phase2() -> void:
	if _game_kind != GameKind.STORY_PVE or _boss_phase2_triggered:
		return
	if _p2 != null and _p2.is_alive() and _p2.hp <= _p2.max_hp * 0.50:
		_boss_phase2_triggered = true
		var aura_c: Color = _cur_ch.get("aura", Color(1.0, 0.24, 0.52))
		if aura_c.a < 0.2:
			aura_c = Color(1.0, 0.24, 0.52)
		_p2.activate_phase2(aura_c)
		_vfx.spawn_phase2_surge(_p2.get_pos_3d(), aura_c)
		_audio.play_sfx("phase2", 0.02, 1.0)
		_audio.play_bgm("boss_phase2")
		_hitstop_frames = 14
		_shake_amp = 0.26
		_postfx.trigger_impact_frame(aura_c, 0.075)
		_postfx.trigger_shockwave(_world_to_screen_uv(_p2.get_pos_3d() + Vector3(0.0, 1.0, 0.0)), 0.075)
		_postfx.trigger_speedlines(aura_c, 0.55)
		_ui.show_banner("PHASE 2 · 行情突变暴走!", "%s 释放全仓怒气！防御槽恢复 · 攻速提升!" % _p2.display_name_override, 1.35, true)


func _on_fighter_event(actor: FighterActor, ev: String, pos: Vector3) -> void:
	match ev:
		"footstep", "land":
			var surf := _stage.query_surface_at(pos)
			var sfx_id := str(surf.get("footstep_sfx", "step_wood_soft"))
			_audio.play_sfx(sfx_id, 0.10, 0.55 if ev == "footstep" else 0.85)
			if str(surf.get("impact_vfx", "")) == "vfx_rain_splash" or _stage.is_rainy_stage():
				_vfx.spawn_puddle_splash(pos)
			elif ev == "land":
				_vfx.spawn_dust(pos)
		"dodge":
			_audio.play_sfx("dodge")
		"swing_light":
			_audio.play_sfx("swing_light", 0.10, 0.72)
		"swing_heavy":
			_audio.play_sfx("swing_heavy", 0.08, 0.88)
		"wakeup_roll":
			_audio.play_sfx("dodge", 0.08, 0.9)
			_spawn_popup(pos, "QUICK RISE!", Color(0.45, 0.94, 1.0), 17)
		"just_dodge":
			_audio.play_sfx("just_dodge", 0.03, 0.95)
			_slowmo_timer = 0.30
			if actor == _p1:
				_just_dodges += 1
			_ui.show_combat_callout("just_dodge", actor == _p1, "极限闪避 +25气!")
		"wall_splat":
			_audio.play_sfx("wall_splat", 0.04, 0.95)
			_vfx.spawn_wall_splat(pos)
			_shake_amp = maxf(_shake_amp, 0.20)
			_ui.show_combat_callout("wall_break", actor != _p1, "撞墙弹壁 · 浮空追击!")
		"nanpin":
			_audio.play_sfx("super_flash", 0.08, 0.72)
			_ui.show_skill_cast("摊平取消 · 强行续连!", actor == _p1, true)
		"special_cast":
			_ui.show_skill_cast(str(actor.active_move.get("name", "必杀技")), actor == _p1, false)
		"throw_start":
			_audio.play_sfx("throw_grab", 0.05, 0.85)
		"throw_slam":
			var target: FighterActor = actor._throw_partner
			if target != null and is_instance_valid(target):
				var t_mv: Dictionary = actor._throw_move_cache
				var res := target.apply_paired_throw_slam_damage(t_mv, actor)
				var dmg := float(res.get("damage", 1100.0))
				actor.meter = minf(300.0, actor.meter + float(t_mv.get("gain_meter", 24.0)))
				if actor == _p1:
					_max_p1_combo = maxi(_max_p1_combo, target.combo_taken)
					_total_p1_dmg += dmg
					_throws_landed += 1
				_audio.play_sfx("hit_heavy", 0.03, 1.0)
				_vfx.spawn_hit_spark(pos + Vector3(0.0, 0.25, 0.0), "hit_gold", false, true)
				_vfx.spawn_dust(pos)
				_stage.trigger_heavy_hit(pos, 1.15)
				_hitstop_frames = 8
				_shake_amp = 0.28
				_cam_fov_offset = minf(_cam_fov_offset, -4.0)
				_postfx.trigger_shockwave(_world_to_screen_uv(pos + Vector3(0.0, 0.35, 0.0)), 0.072)
				_postfx.trigger_chromatic(0.018, 0.16)
				_rumble(actor.player_idx, 0.80, 1.0, 0.26)
				_rumble(target.player_idx, 0.90, 1.0, 0.30)
				_ui.show_combat_callout("slam", actor == _p1, "过肩背投 -¥%d" % int(dmg))
				_spawn_popup(pos + Vector3(0.0, 0.55, 0.0), "-¥%d" % int(dmg), Color(1.0, 0.56, 0.82), 26)
				if bool(res.get("ko", false)):
					if _game_kind == GameKind.TRAINING:
						target.hp = target.max_hp
					else:
						_audio.play_sfx("ko", 0.02, 1.0)
						_audio.play_sfx("announcer_ko", 0.02, 0.92)
						_finish_round(actor == _p1, "LOSSCUT! 强制平仓!")


func _world_to_screen_uv(world_pos: Vector3) -> Vector2:
	if _camera == null or _camera.is_position_behind(world_pos):
		return Vector2(0.5, 0.5)
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return Vector2(0.5, 0.5)
	var sp := _camera.unproject_position(world_pos)
	return Vector2(clampf(sp.x / vp.x, 0.08, 0.92), clampf(sp.y / vp.y, 0.12, 0.88))


func _spawn_popup(world_pos: Vector3, text: String, col: Color, font_sz: int = 20) -> void:
	if _camera == null or _camera.is_position_behind(world_pos):
		return
	var sp := _camera.unproject_position(world_pos + Vector3(0.0, 1.45, 0.0))
	sp.y = maxf(126.0, sp.y)  # Never overlap top HUD HP/Guard bar!
	_ui.spawn_floating_popup(sp, text, col, font_sz)


func _resolve_3d_pushboxes() -> void:
	if _p1.state in [FighterActor.State.THROW_LOCK, FighterActor.State.THROWN] or _p2.state in [FighterActor.State.THROW_LOCK, FighterActor.State.THROWN]:
		return  # Paired two-character throw controls exact relative spacing!
	var min_sep := 0.76
	var d := Vector2(_p2.pos_x - _p1.pos_x, _p2.pos_z - _p1.pos_z)
	var dist := d.length()
	if dist < min_sep and absf(_p2.pos_y - _p1.pos_y) < 1.1:
		var n := d.normalized() if dist > 0.001 else Vector2(1.0, 0.0)
		var push := (min_sep - dist) * 0.5
		var c1 := StageBuilder.constrain_xz(Vector2(_p1.pos_x - n.x * push, _p1.pos_z - n.y * push))["pos"] as Vector2
		var c2 := StageBuilder.constrain_xz(Vector2(_p2.pos_x + n.x * push, _p2.pos_z + n.y * push))["pos"] as Vector2
		_p1.pos_x = c1.x; _p1.pos_z = c1.y
		_p2.pos_x = c2.x; _p2.pos_z = c2.y
		_p1._sync_transform()
		_p2._sync_transform()


func _check_3d_melee_hit(attacker: FighterActor, defender: FighterActor, move: Dictionary) -> void:
	if defender.invuln_frames > 0 or not defender.is_alive():
		return
	var to_def := Vector3(defender.pos_x - attacker.pos_x, 0.0, defender.pos_z - attacker.pos_z)
	var dist := to_def.length()
	var reach := float(move.get("range_3d", 1.55))
	var dy := absf((defender.pos_y + 0.85) - (attacker.pos_y + float(move.get("hit_y", 1.0))))
	if dist <= reach and dy <= 1.25:
		var fwd := attacker.get_fwd_3d()
		var align := 1.0 if dist < 0.35 else fwd.dot(to_def.normalized())
		if align > 0.35:
			if bool(move.get("is_throw", false)):
				if defender.state in [FighterActor.State.KNOCKDOWN, FighterActor.State.THROWN, FighterActor.State.THROW_LOCK, FighterActor.State.KO]:
					return
				if defender.is_throw_startup_window():
					attacker.move_has_hit = true
					defender.move_has_hit = true
					var mid := attacker.get_pos_3d().lerp(defender.get_pos_3d(), 0.5)
					var sep := to_def.normalized() if dist > 0.01 else Vector3.RIGHT
					attacker.vel = -sep * 4.5
					defender.vel = sep * 4.5
					attacker.state = FighterActor.State.IDLE
					defender.state = FighterActor.State.IDLE
					_hitstop_frames = 8
					_audio.play_sfx("throw_tech")
					_rumble(attacker.player_idx, 0.5, 0.4, 0.14)
					_rumble(defender.player_idx, 0.5, 0.4, 0.14)
					_vfx.spawn_just_guard_ring(mid)
					_ui.show_combat_callout("throw_tech", defender == _p1, "同按拆投!")
					return
				# Launch synchronized 50F two-character Judo Ippon Seoi-Nage paired throw with full i-frames!
				_p1_buf.reset()
				_p2_buf.reset()
				attacker.start_paired_throw(defender, move)
				_audio.play_sfx("throw_grab", 0.03, 1.0)
				_rumble(attacker.player_idx, 0.35, 0.25, 0.10)
				_rumble(defender.player_idx, 0.45, 0.35, 0.12)
				var mid_t := attacker.get_pos_3d().lerp(defender.get_pos_3d(), 0.5)
				_vfx.spawn_hit_spark(mid_t + Vector3(0.0, 1.0, 0.0), "hit_pink", false, false)
				_spawn_popup(mid_t, "GRAB! 锁仓背投!", Color(1.0, 0.74, 0.92), 23)
				return

			attacker.move_has_hit = true
			if move.has("_hit_slot"):
				attacker.move_hits_landed[int(move["_hit_slot"])] = true
			var hit_pos := attacker.get_pos_3d().lerp(defender.get_pos_3d(), 0.62) + Vector3(0.0, float(move.get("hit_y", 1.0)), 0.0)
			_apply_hit_outcome(attacker, defender, move, hit_pos)


func _on_projectile_hit(owner_idx: int, target_idx: int, move: Dictionary, hit_pos: Vector3) -> void:
	var attacker := _p1 if owner_idx == 0 else _p2
	var defender := _p1 if target_idx == 0 else _p2
	if defender.invuln_frames > 0 or not defender.is_alive():
		return
	if str(move.get("name", "")) == "返佣陷阱爆破":
		_audio.play_sfx("trap_blast", 0.04, 0.95)
		_spawn_popup(hit_pos, "★ 返佣陷阱触发!", Color(1.0, 0.34, 0.52), 23)
	_apply_hit_outcome(attacker, defender, move, hit_pos)


func _apply_hit_outcome(attacker: FighterActor, defender: FighterActor, move: Dictionary, hit_pos: Vector3) -> void:
	var is_blocking := (defender.state == FighterActor.State.GUARD)
	var res := defender.receive_hit(move, attacker, is_blocking)
	attacker.meter = minf(300.0, attacker.meter + float(move.get("gain_meter", 18.0)))

	var blocked: bool = bool(res.get("blocked", false))
	var just_guard: bool = bool(res.get("just_guard", false))
	var guard_crush: bool = bool(res.get("guard_crush", false))
	var is_counter: bool = bool(res.get("counter", false))
	var is_throw: bool = bool(res.get("is_throw", false))
	var mixup_msg: String = str(res.get("mixup", ""))
	var gray_burst: float = float(res.get("gray_burst", 0.0))
	var dmg: float = float(res.get("damage", 0.0))

	if attacker == _p1 and not blocked:
		_max_p1_combo = maxi(_max_p1_combo, defender.combo_taken)
		_total_p1_dmg += dmg
		if is_throw:
			_throws_landed += 1

	if just_guard:
		if defender == _p1:
			_just_guards += 1
		_vfx.spawn_just_guard_ring(hit_pos)
		_audio.play_sfx("just_guard")
		_hitstop_frames = 7
		_ui.show_combat_callout("just_guard", defender == _p1, "精准防御 +28气!")
		return

	if guard_crush:
		_vfx.spawn_guard_crush(hit_pos)
		_audio.play_sfx("guard_crush")
		_hitstop_frames = 14
		_hitstop_defender = defender
		_shake_amp = 0.24
		_postfx.trigger_shockwave(_world_to_screen_uv(hit_pos), 0.068)
		_postfx.trigger_chromatic(0.022, 0.18)
		_ui.show_combat_callout("guard_crush", attacker == _p1, "破防大硬直!")
		_ui.show_banner("GUARD CRUSH!", "防御崩溃 · 破防大硬直!", 0.85, false)
		return

	_vfx.spawn_hit_spark(hit_pos, str(move.get("vfx", "hit_pink")), blocked, is_counter)

	var is_heavy := str(move.get("clip", "")) in ["kick", "low_kick", "overhead", "special", "super"] or is_throw
	if blocked:
		_audio.play_sfx("block")
		_spawn_popup(hit_pos, "GUARD -¥%d" % int(dmg), Color(0.55, 0.88, 1.0), 16)
	elif mixup_msg != "":
		_audio.play_sfx("hit_counter")
		_postfx.trigger_chromatic(0.014, 0.12)
		_ui.show_combat_callout("counter", attacker == _p1, "%s -¥%d" % [mixup_msg, int(dmg)])
		_spawn_popup(hit_pos, "-¥%d" % int(dmg), Color(1.0, 0.72, 0.26), 24)
	elif is_counter:
		_audio.play_sfx("hit_counter")
		_postfx.trigger_impact_frame(Color(1.0, 0.84, 0.25), 0.055)
		_postfx.trigger_shockwave(_world_to_screen_uv(hit_pos), 0.050)
		_postfx.trigger_chromatic(0.018, 0.14)
		_ui.show_combat_callout("counter", attacker == _p1, "打康追击! -¥%d" % int(dmg))
		_spawn_popup(hit_pos, "-¥%d" % int(dmg), Color(1.0, 0.88, 0.26), 26)
	elif is_throw:
		_audio.play_sfx("hit_heavy")
		_postfx.trigger_chromatic(0.012, 0.11)
		_spawn_popup(hit_pos, "THROW! -¥%d" % int(dmg), Color(1.0, 0.52, 0.78), 24)
	elif is_heavy:
		_audio.play_sfx("hit_heavy")
		_postfx.trigger_chromatic(0.010, 0.10)
		_spawn_popup(hit_pos, "-¥%d" % int(dmg), Color(1.0, 0.78, 0.36), 22)
	else:
		_audio.play_sfx("hit_light")
		_spawn_popup(hit_pos, "-¥%d" % int(dmg), Color(1.0, 0.98, 1.0), 18)

	var is_super_hit := (str(move.get("clip", "")) == "super")
	var is_super_finisher := is_super_hit and bool(move.get("knockdown", false))
	_hitstop_frames = 4 if blocked else (16 if is_super_finisher else (11 if is_super_hit else (8 if is_counter else (7 if is_heavy else 4))))
	_hitstop_defender = null if blocked else defender
	_shake_amp = 0.05 if blocked else (0.36 if is_super_finisher else (0.28 if is_super_hit else (0.20 if is_counter else (0.14 if is_heavy else 0.06))))
	# ZZZ / Strive Dynamic Impact Squash & Stretch + Translational Camera Punch + FOV Micro-Zoom!
	if not blocked:
		var strike_dir := (defender.get_pos_3d() - attacker.get_pos_3d())
		strike_dir.y = 0.0
		strike_dir = strike_dir.normalized() if strike_dir.length_squared() > 0.01 else Vector3.RIGHT
		if is_super_hit or is_counter:
			_cam_fov_offset = minf(_cam_fov_offset, -6.4 if is_super_finisher else -4.8)
			_cam_punch_vec = strike_dir * (0.32 if is_super_finisher else 0.24) + Vector3(0.0, -0.08, 0.0)
			attacker.trigger_impact_squash(Vector3(1.09, 0.94, 1.09))
			defender.trigger_impact_squash(Vector3(0.86, 1.14, 0.86))
			_vfx.spawn_dust(defender.get_pos_3d())
			if is_super_hit:
				_postfx.trigger_shockwave(_world_to_screen_uv(hit_pos), 0.092 if is_super_finisher else 0.058, 2.5)
				_postfx.trigger_chromatic(0.030 if is_super_finisher else 0.020, 0.22 if is_super_finisher else 0.14)
				if is_super_finisher:
					_postfx.trigger_impact_frame(attacker.char_cfg["accent"], 0.080)
					_postfx.trigger_speedlines(Color(1.0, 0.92, 0.48), 0.58)
					_vfx.spawn_ground_crack(defender.get_pos_3d(), attacker.char_cfg["accent"], 3.6, 0.85)
					_rumble(attacker.player_idx, 0.85, 0.95, 0.26)
					_rumble(defender.player_idx, 0.95, 1.0, 0.30)
		elif is_heavy:
			_cam_fov_offset = minf(_cam_fov_offset, -2.4)
			_cam_punch_vec = strike_dir * 0.15
			attacker.trigger_impact_squash(Vector3(1.05, 0.97, 1.05))
			defender.trigger_impact_squash(Vector3(0.93, 1.06, 0.93))
			_vfx.spawn_dust(defender.get_pos_3d())
			_rumble(attacker.player_idx, 0.45, 0.55, 0.14)
			_rumble(defender.player_idx, 0.55, 0.68, 0.16)
		else:
			_cam_fov_offset = minf(_cam_fov_offset, -0.9)
			defender.trigger_impact_squash(Vector3(0.96, 1.03, 0.96))
			_rumble(attacker.player_idx, 0.25, 0.12, 0.07)
			_rumble(defender.player_idx, 0.30, 0.16, 0.08)
	if not blocked and is_heavy:
		_stage.trigger_heavy_hit(hit_pos, 1.4 if str(move.get("clip", "")) == "super" else 0.85)
		_stage.check_and_trigger_wall_break(defender.get_pos_3d())

	if gray_burst > 10.0:
		_ui.show_banner("含亏实损爆破!", "+¥%d 追加穿仓伤害!" % int(gray_burst), 0.72, false)

	if bool(res.get("ko", false)):
		if _game_kind == GameKind.TRAINING:
			defender.hp = defender.max_hp
			defender.state = FighterActor.State.KNOCKDOWN
			return
		_hitstop_frames = 20
		_hitstop_defender = defender
		_shake_amp = 0.38
		_postfx.trigger_impact_frame(Color(1.0, 0.22, 0.48), 0.10)
		_postfx.trigger_shockwave(_world_to_screen_uv(hit_pos), 0.085)
		_postfx.trigger_speedlines(Color(1.0, 0.48, 0.72), 0.65)
		_audio.play_sfx("ko", 0.02, 1.0)
		_audio.play_sfx("announcer_ko", 0.02, 0.92)
		_finish_round(attacker == _p1, "LOSSCUT! 强制平仓!")


func _on_super_flash(attacker: FighterActor, super_name: String) -> void:
	_hitstop_frames = 28
	_super_zoom_timer = 1.24
	_super_focus_pos = attacker.get_pos_3d()
	_shake_amp = 0.32
	_audio.play_sfx("super_flash", 0.02, 1.0)
	_stage.trigger_super_flash(1.42)
	_vfx.spawn_super_charge_aura(attacker.get_pos_3d(), attacker.char_id)
	_vfx.spawn_nanpin_flash(attacker.get_pos_3d())
	_vfx.spawn_mesh_afterimage(attacker.capture_posed_mesh_snapshots(), attacker.char_cfg["accent"], 0.42)
	_postfx.trigger_impact_frame(attacker.char_cfg["accent"], 0.088)
	_postfx.trigger_shockwave(_world_to_screen_uv(attacker.get_pos_3d() + Vector3(0.0, 1.08, 0.0)), 0.096, 2.2)
	_postfx.trigger_chromatic(0.030, 0.28)
	_postfx.trigger_speedlines(attacker.char_cfg["accent"], 0.95)
	_rumble(attacker.player_idx, 0.80, 0.92, 0.26)
	_ui.show_super_cutin(attacker.char_id, super_name, attacker == _p1)


func _finish_round(p1_won: bool, headline: String) -> void:
	if _mode != Mode.FIGHT:
		return
	_mode = Mode.ROUND_FINISH
	_p1_won_last = p1_won
	_phase_timer = 2.0
	if p1_won:
		_p1_wins += 1
		_p1.state = FighterActor.State.VICTORY
		_p1.state_frame = 1
	else:
		_p2_wins += 1
		_p2.state = FighterActor.State.VICTORY
		_p2.state_frame = 1
	var sub := "胜利！进入战后剧情..." if (_game_kind == GameKind.STORY_PVE and p1_won) else ("1P 拿下一局！" if p1_won else ("保证金归零..." if _game_kind == GameKind.STORY_PVE else "2P 拿下一局！"))
	_ui.show_banner(headline, sub, 1.9, true)


func _handle_round_finish_transition() -> void:
	var stats := {
		"total_dmg": int(_total_p1_dmg),
		"max_combo": _max_p1_combo,
		"just_guards": _just_guards,
		"just_dodges": _just_dodges,
		"throws": _throws_landed,
		"elapsed": _match_elapsed,
	}
	if _game_kind == GameKind.STORY_PVE:
		if _p1_won_last:
			_mode = Mode.POST_STORY
			_audio.play_bgm("story")
			_ui.start_vn_dialogue(_cur_char_id, _cur_p2_id, "%s · 战后余韵" % str(_cur_ch["title"]), _cur_ch["post"])
		else:
			_mode = Mode.MATCH_RESULT
			_ui.show_chapter_result(false, _cur_ch_idx, str(_cur_ch["title"]), false, "C", stats)
	elif _game_kind == GameKind.LOCAL_PVP:
		if _p1_wins >= _rounds_to_win or _p2_wins >= _rounds_to_win:
			_mode = Mode.MATCH_RESULT
			_audio.play_sfx("announcer_victory", 0.02, 0.90)
			var winner_name: String = str(FighterData.get_char(_cur_char_id)["name"]) if _p1_wins >= _rounds_to_win else str(FighterData.get_char(_cur_p2_id)["name"])
			_ui.show_pvp_result(_p1_wins >= _rounds_to_win, winner_name, _p1_wins, _p2_wins, stats)
		else:
			_round_num += 1
			_begin_pvp_round(true)


func _update_camera(dt: float) -> void:
	if _p1 == null or _p2 == null:
		return

	var p1_p := _p1.get_pos_3d()
	var p2_p := _p2.get_pos_3d()
	var mid := p1_p.lerp(p2_p, 0.48)

	var desired_pos: Vector3
	var look_pt: Vector3

	var desired_fov := 44.0
	if _mode in [Mode.PRE_STORY, Mode.POST_STORY] and _ui.is_vn_active():
		# AAA Live 3D Dialogue Cinema Camera: flattering 36-deg portrait lens gliding smoothly to active speaker's face & upper body!
		var vn_st: Dictionary = _ui.get_vn_acting_state()
		var p1_spk := str(vn_st.get("side", "p1")) == "p1"
		var spk_p := p1_p if p1_spk else p2_p
		var oth_p := p2_p if p1_spk else p1_p
		var head_h := float((_p1 if p1_spk else _p2).char_cfg.get("height_m", 1.54)) * 0.78
		var side_bias := -0.36 if p1_spk else 0.36
		var breath_x := sin(_cinematic_orbit * 1.4) * 0.045
		var breath_y := cos(_cinematic_orbit * 1.1) * 0.022
		desired_pos = Vector3(spk_p.x + side_bias + breath_x, head_h + 0.14 + breath_y, spk_p.z + 2.02)
		# Aim slightly below eye-line so the upper-body & face frame cleanly ABOVE the bottom dialogue box!
		var focus_xz := spk_p.lerp(oth_p, 0.20)
		look_pt = Vector3(focus_xz.x, head_h - 0.16, focus_xz.z)
		desired_fov = 36.0
	elif _mode in [Mode.TITLE, Mode.STORY_SELECT, Mode.PVP_SELECT, Mode.TRAINING_SELECT, Mode.PRE_STORY, Mode.POST_STORY]:
		var ang := sin(_cinematic_orbit) * 0.44 + 0.35
		desired_pos = mid + Vector3(sin(ang) * 4.5, 1.95, cos(ang) * 4.5)
		look_pt = mid + Vector3(0.0, 1.05, 0.0)
	elif _super_zoom_timer > 0.0:
		_super_zoom_timer = maxf(0.0, _super_zoom_timer - dt)
		var sup_prog := clampf(1.0 - _super_zoom_timer / 1.24, 0.0, 1.0)
		var duel_n := (p2_p - p1_p)
		duel_n.y = 0.0
		duel_n = duel_n.normalized() if duel_n.length_squared() > 0.01 else Vector3.RIGHT
		if sup_prog < 0.36:
			# Phase 1 (Super Flash Freeze): Heroic low-angle orbiting close-up around caster & blazing sky pillar!
			var p1_t := sup_prog / 0.36
			var orbit_a := lerpf(0.52, 0.96, p1_t)
			var side_v := duel_n.rotated(Vector3.UP, orbit_a)
			desired_pos = _super_focus_pos - side_v * 2.10 + Vector3(0.0, 1.18, 0.0)
			look_pt = _super_focus_pos + Vector3(0.0, 1.16, 0.0)
			desired_fov = 31.0
		else:
			# Phase 2 (Ultimate Unleash): Wide kinetic pan showcasing colossal 3D arena VFX & target detonation!
			var p2_t := (sup_prog - 0.36) / 0.64
			var orbit_b := lerpf(0.96, 1.42, p2_t)
			var side_v2 := duel_n.rotated(Vector3.UP, orbit_b)
			var track_pt := _super_focus_pos.lerp(mid, clampf(p2_t * 1.4, 0.0, 1.0))
			desired_pos = track_pt - side_v2 * lerpf(2.85, 4.15, p2_t) + Vector3(0.0, lerpf(1.42, 1.92, p2_t), 0.0)
			look_pt = track_pt + Vector3(0.0, 1.08, 0.0)
			desired_fov = lerpf(49.0, 44.0, p2_t)
	elif _p1.state == FighterActor.State.THROW_LOCK or _p2.state == FighterActor.State.THROW_LOCK:
		var thrower := _p1 if _p1.state == FighterActor.State.THROW_LOCK else _p2
		var t_pos := thrower.get_pos_3d()
		var t_fwd := thrower._throw_anchor_fwd
		var t_side := Vector3(-t_fwd.z, 0.0, t_fwd.x)
		desired_pos = t_pos + t_side * 2.95 - t_fwd * 0.45 + Vector3(0.0, 1.48, 0.0)
		look_pt = t_pos + Vector3(0.0, 0.96, 0.0)
	elif _cam_style == "tekken_dual":
		var duel_dir := Vector3(p2_p.x - p1_p.x, 0.0, p2_p.z - p1_p.z)
		var dist := duel_dir.length()
		duel_dir = duel_dir.normalized() if dist > 0.05 else Vector3.RIGHT
		var perp := Vector3(-duel_dir.z, 0.0, duel_dir.x)
		if perp.z < 0.0:
			perp = -perp
		var cam_dist := clampf(3.75 + dist * 0.65, 4.2, 6.8)
		desired_pos = mid + perp * cam_dist + Vector3(0.0, 2.05, 0.0)
		look_pt = mid + Vector3(0.0, 1.02, 0.0)
	else:
		var duel_dir := Vector3(p2_p.x - p1_p.x, 0.0, p2_p.z - p1_p.z)
		var dist := duel_dir.length()
		duel_dir = duel_dir.normalized() if dist > 0.05 else Vector3.FORWARD
		var back_dir := (-duel_dir).rotated(Vector3.UP, _cam_yaw_offset)
		var cam_dist := clampf(3.30 + dist * 0.40, 3.60, 5.45)
		desired_pos = p1_p + back_dir * cam_dist + Vector3(0.0, 1.95, 0.0)
		look_pt = mid + Vector3(0.0, 1.02, 0.0)

	var lim_x := StageBuilder.ARENA_HALF_X + 1.15
	var lim_z := StageBuilder.ARENA_HALF_Z + 1.15
	desired_pos.x = clampf(desired_pos.x, -lim_x, lim_x)
	desired_pos.z = clampf(desired_pos.z, -lim_z, lim_z)

	_shake_amp = lerpf(_shake_amp, 0.0, dt * 11.0)
	_cam_fov_offset = lerpf(_cam_fov_offset, 0.0, minf(1.0, dt * 12.0))
	_cam_punch_vec = _cam_punch_vec.lerp(Vector3.ZERO, minf(1.0, dt * 13.0))
	_camera.fov = lerpf(_camera.fov, desired_fov + _cam_fov_offset, minf(1.0, dt * 7.5))
	var shake := Vector3(randf_range(-_shake_amp, _shake_amp), randf_range(-_shake_amp, _shake_amp) * 0.65, 0.0) + _cam_punch_vec + _stage.get_bridge_shake()

	_camera.position = _camera.position.lerp(desired_pos, minf(1.0, dt * 8.0)) + shake
	_camera.look_at(look_pt, Vector3.UP)
	_stage.update_camera_cutaway(_camera.global_position)
