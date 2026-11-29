extends CanvasLayer
class_name UiManager
## Cute Japanese TV Anime Fighting Game UI System for 《格斗！Fx战士！》
## Powered by `game-ui-pipeline` (`ui_bundle_anime`, pastel sakura-pink / cream / mint / yen-gold)
## + Native Zero-Background RGBA 3D Anime Bust Portraits (ZERO cutout!)
## Screens: Title | PVE Story Select (with S/A/B/C Grades) | Local PVP Setup (BO1/3/5 + 6 Stages) |
##          Training Setup | VN Story Dialogue | Battle HUD (Trailing HP, Guard Bar, BO3 Orbs, Popups,
##          Super Anime Cut-In, Training Telemetry) | Pause + Move List + Settings | Result Modal

const UiLoader := preload("res://addons/game_ui_loader/ui_bundle_loader.gd")
const AudioMgrCls := preload("res://scripts/audio_manager.gd")
const TrainingPanelCls := preload("res://scripts/training_panel.gd")
const SettingsCls := preload("res://scripts/settings_manager.gd")
const SPEEDLINE_SHADER := preload("res://shaders/ui_speedlines.gdshader")

signal open_story_select_requested
signal open_pvp_select_requested
signal open_training_select_requested
signal start_story_chapter_requested(char_id: String, chapter_idx: int)
signal start_pvp_match_requested(p1_id: String, p2_id: String, stage_idx: int, rounds_to_win: int)
signal start_training_requested(p1_id: String, dummy_id: String, stage_idx: int)
signal story_preview_changed(char_id: String, stage_idx: int, opp_id: String)
signal dialogue_finished_signal
signal retry_chapter_requested
signal next_chapter_requested
signal back_to_story_select_requested
signal pause_resume_requested
signal pause_restart_requested
signal pause_quit_requested
signal toggle_shader_requested
signal quality_preset_changed(preset: String)
signal camera_style_changed(style_name: String)
signal training_dummy_mode_changed(idx: int)
signal training_reset_requested

var _tex_cache: Dictionary = {}
var _ui_bundle: UiLoader
var _audio: AudioMgrCls
var _ui_root: Control
var _display_font: Font
var _body_font: Font

# Screens
var _title_screen: Control
var _title_logo_tr: TextureRect
var _btn_title_story: Button
var _title_char_cards: Dictionary = {}
var _title_hover_char: String = ""
var _vn_next_icon: TextureRect
var _vn_auto_icon: TextureRect
var _vn_skip_icon: TextureRect
var _vn_log_icon: TextureRect
var _vn_anim_t: float = 0.0
var _gallery_overlay: Control
var _gal_char: String = "kurumi"
var _gal_emo: String = "normal"
var _gal_bust: TextureRect
var _gal_info_lbl: Label
var _gal_replay_box: VBoxContainer
var _story_screen: Control
var _pvp_screen: Control
var _hud_screen: Control
var _bpm_vignette: Control
var _bpm_pulse_t: float = 0.0
var _vn_overlay: Control
var _vn_log_modal: Control
var _vn_log_lbl: RichTextLabel
var _vn_auto_btn: Button
var _vn_auto_mode: bool = false
var _vn_auto_timer: float = 0.0
var _vn_full_text: String = ""
var _vn_char_idx: int = 0
var _vn_type_cd: float = 0.0
var _vn_history_lines: Array[String] = []
var _banner_layer: Control
var _cutin_layer: Control
var _popup_layer: Control
var _pause_overlay: Control
var _pause_resume_btn: Button
var _pause_mute_btn: Button
var _pause_right_mode_btn: Button
var _pause_rebind_box: VBoxContainer
var _pause_rebind_btns: Dictionary = {}
var _rebind_action: String = ""
var _result_overlay: Control
var _btn_result_retry: Button
var training_panel: TrainingPanelCls

# Story Select state
var _sel_char: String = "kurumi"
var _sel_chapter: int = 0
var _progress: Dictionary = {}
var _char_cards: Dictionary = {}
var _chapter_btns: Array[Button] = []
var _lbl_arc_title: Label
var _lbl_unlock_status: Label
var _lbl_chapter_desc: Label
var _btn_launch_story: Button

# PVP & Training Setup state (shared dual-purpose setup screen!)
var _setup_is_training: bool = false
var _pvp_p1: String = "kurumi"
var _pvp_p2: String = "mochiko"
var _pvp_stage: int = 2
var _pvp_rounds_to_win: int = 2
var _pvp_title_lbl: Label
var _pvp_p1_btns: Dictionary = {}
var _pvp_p2_btns: Dictionary = {}
var _pvp_stage_btns: Array[Button] = []
var _pvp_bo_row: Control
var _pvp_bo_btns: Array[Button] = []
var _pvp_launch_btn: Button

# VN Story Dialogue state
var _vn_lines: Array = []
var _vn_idx: int = 0
var _vn_p1_id: String = "kurumi"
var _vn_boss_id: String = "mochiko"
var _vn_active_side: String = "p1"
var _vn_active_emo: String = "normal"
var _vn_line_elapsed: float = 0.0
var _vn_p1_sprite: TextureRect
var _vn_boss_sprite: TextureRect
var _vn_ch_badge: Label
var _vn_nameplate: PanelContainer
var _vn_speaker_lbl: Label
var _vn_role_lbl: Label
var _vn_text_lbl: Label
var _vn_dlg_panel: PanelContainer

# Battle HUD widgets
var _p1_portrait: TextureRect
var _boss_portrait: TextureRect
var _p1_name: Label
var _boss_name: Label
var _boss_title_lbl: Label
var _p1_passive: Label
var _boss_passive: Label
var _p1_rounds_lbl: Label
var _p2_rounds_lbl: Label
var _p1_hp_text: Label
var _boss_hp_text: Label
var _p1_trail_fill: Panel
var _p1_gray_fill: Panel
var _p1_hp_fill: Panel
var _p1_hp_gloss: ColorRect
var _p1_hp_pct_lbl: Label
var _boss_trail_fill: Panel
var _boss_gray_fill: Panel
var _boss_hp_fill: Panel
var _boss_hp_gloss: ColorRect
var _boss_hp_pct_lbl: Label
var _p1_guard_fill: Panel
var _boss_guard_fill: Panel
var _p1_meter_fill: Panel
var _p1_meter_gloss: ColorRect
var _p1_meter_pct_lbl: Label
var _boss_meter_fill: Panel
var _boss_meter_gloss: ColorRect
var _boss_meter_pct_lbl: Label
var _p1_meter_lbl: Label
var _boss_meter_lbl: Label
var _chapter_hud_lbl: Label
var _timer_lbl: Label
var _timer_sprites_row: HBoxContainer
var _last_timer_str: String = ""
var _p1_combo_box: VBoxContainer
var _p1_combo_digits: HBoxContainer
var _p1_combo_dmg_lbl: Label
var _p2_combo_box: VBoxContainer
var _p2_combo_digits: HBoxContainer
var _p2_combo_dmg_lbl: Label
var _last_p1_combo: int = 0
var _last_p2_combo: int = 0
var _p1_combo_hold: float = 0.0
var _p2_combo_hold: float = 0.0
var _p1_combo_peak_dmg: float = 0.0
var _p2_combo_peak_dmg: float = 0.0
var _p1_callout_host: VBoxContainer
var _p2_callout_host: VBoxContainer
var _p1_callout_timer: float = 0.0
var _p2_callout_timer: float = 0.0
var _p1_skill_ribbon: Control
var _p1_skill_tag: Label
var _p1_skill_name: Label
var _p1_skill_timer: float = 0.0
var _p2_skill_ribbon: Control
var _p2_skill_tag: Label
var _p2_skill_name: Label
var _p2_skill_timer: float = 0.0
var _hud_controls_lbl: Label

# Banner, Cut-In, Popups
var _banner_bg: TextureRect
var _banner_content: VBoxContainer
var _banner_art_row: HBoxContainer
var _banner_title: Label
var _banner_sub_pill: PanelContainer
var _banner_sub: Label
var _banner_timer: float = 0.0
var _cutin_band: ColorRect
var _cutin_band_mat: ShaderMaterial
var _cutin_bar_top: ColorRect
var _cutin_bar_bot: ColorRect
var _cutin_trim_t: ColorRect
var _cutin_trim_b: ColorRect
var _cutin_flash_rect: ColorRect
var _cutin_bust_echo: TextureRect
var _cutin_bust: TextureRect
var _cutin_text_col: VBoxContainer
var _cutin_art_hdr: TextureRect
var _cutin_title: Label
var _cutin_sub: Label
var _cutin_timer: float = 0.0
var _popups: Array[Dictionary] = []

# Pause Menu widgets
var _pause_movelist_lbl: Label
var _pause_bgm_lbl: Label
var _pause_sfx_lbl: Label
var _pause_cam_btn: Button
var _pause_shader_btn: Button
var _pause_quality_btn: Button
var _cur_cam_style: String = "yakuza"
var _cur_quality_preset: String = "ultra"

# Result modal
var _result_title: Label
var _result_sub: Label
var _result_grade_lbl: Label
var _result_rank_tr: TextureRect
var _result_icon: TextureRect
var _btn_next_ch: Button


func _ready() -> void:
	layer = 10  # Always sits above CombatPostFX (layer = 1) so HUD / VN / Pause never warp or invert!
	_progress = StoryData.load_progress()
	# Prefer cute pastel anime UI bundle (`ui_bundle_anime`), fallback cleanly to `ui_bundle`
	var anime_dir := ProjectSettings.globalize_path("res://../ui_bundle_anime")
	if FileAccess.file_exists(anime_dir.path_join("exports/godot_theme_spec.json")):
		_ui_bundle = UiLoader.load_ui_bundle(anime_dir) as UiLoader
	else:
		_ui_bundle = UiLoader.load_ui_bundle(ProjectSettings.globalize_path("res://../ui_bundle")) as UiLoader

	_ui_root = Control.new()
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Build cute rounded-bold anime typography hierarchy (Arial Rounded Bold / SFNSRounded + emboldened STHeiti Medium CJK fallback!)
	var ui_theme := Theme.new()
	var cjk_base: Font = null
	for fp in ["/System/Library/Fonts/STHeiti Medium.ttc", "/System/Library/Fonts/Hiragino Sans GB.ttc", "/System/Library/Fonts/Supplemental/Songti.ttc"]:
		if FileAccess.file_exists(fp):
			var ff := FontFile.new()
			if ff.load_dynamic_font(fp) == OK:
				cjk_base = ff
				break
	if cjk_base == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["STHeiti", "Hiragino Sans GB", "PingFang SC", "Noto Sans CJK SC"])
		cjk_base = sf

	var latin_rounded: Font = null
	for lfp in ["/System/Library/Fonts/Supplemental/Arial Rounded Bold.ttf", "/System/Library/Fonts/SFNSRounded.ttf"]:
		if FileAccess.file_exists(lfp):
			var lf := FontFile.new()
			if lf.load_dynamic_font(lfp) == OK:
				latin_rounded = lf
				break

	var body_var := FontVariation.new()
	if latin_rounded != null:
		body_var.base_font = latin_rounded
		var cjk_fb := FontVariation.new()
		cjk_fb.base_font = cjk_base
		cjk_fb.variation_embolden = 0.14
		body_var.fallbacks = [cjk_fb]
	else:
		body_var.base_font = cjk_base
		body_var.variation_embolden = 0.14
	_body_font = body_var

	var disp_var := FontVariation.new()
	if latin_rounded != null:
		disp_var.base_font = latin_rounded
		disp_var.variation_embolden = 0.22
		disp_var.spacing_glyph = 1
		var cjk_disp := FontVariation.new()
		cjk_disp.base_font = cjk_base
		cjk_disp.variation_embolden = 0.34
		cjk_disp.spacing_glyph = 1
		disp_var.fallbacks = [cjk_disp]
	else:
		disp_var.base_font = cjk_base
		disp_var.variation_embolden = 0.34
		disp_var.spacing_glyph = 1
	_display_font = disp_var

	ui_theme.default_font = _body_font
	_ui_root.theme = ui_theme
	add_child(_ui_root)
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_title_screen()
	_build_gallery_overlay()
	_build_story_select_screen()
	_build_pvp_setup_screen()
	_build_battle_hud()
	_build_vn_overlay()
	_build_cutin_layer()
	_build_banner_layer()
	_build_popup_layer()
	_build_pause_overlay()
	_build_result_overlay()
	show_title()


func bind_audio(audio: AudioMgrCls) -> void:
	_audio = audio


func _sfx(name: String) -> void:
	if _audio != null:
		_audio.play_sfx(name, 0.04, 0.85)


func _load_tex(res_path: String) -> Texture2D:
	if _tex_cache.has(res_path):
		return _tex_cache[res_path]
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img := Image.new()
		if img.load(abs_p) == OK:
			var t := ImageTexture.create_from_image(img)
			_tex_cache[res_path] = t
			return t
	return null


func _vn_bust_tex(cid: String, emotion: String = "normal") -> Texture2D:
	if emotion != "" and emotion != "normal":
		var em_t := _load_tex("res://assets/vn/vn_%s_%s.png" % [cid, emotion])
		if em_t != null:
			return em_t
	return _load_tex("res://assets/vn/vn_%s.png" % cid)


func _combat_tex(sprite_name: String) -> Texture2D:
	return _load_tex("res://assets/ui/combat/%s.png" % sprite_name)


# Strict 1:1 native aspect-ratio TextureRect builder -> 0.0% scale distortion guaranteed!
func _make_aspect_sprite(tex: Texture2D, target_h: float, tint: Color = Color.WHITE) -> TextureRect:
	var tr := TextureRect.new()
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.modulate = tint
	if tex != null and tex.get_height() > 0:
		var ar := float(tex.get_width()) / float(tex.get_height())
		tr.custom_minimum_size = Vector2(roundf(target_h * ar), target_h)
	else:
		tr.custom_minimum_size = Vector2(target_h, target_h)
	tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return tr


func _populate_sprite_digits(row: HBoxContainer, text_str: String, digit_h: float, tint: Color = Color.WHITE) -> void:
	for c in row.get_children():
		c.queue_free()
	for i in range(text_str.length()):
		var ch := text_str.substr(i, 1)
		var tex: Texture2D = null
		if ch == "∞":
			tex = _combat_tex("txt_infinity")
		elif ch >= "0" and ch <= "9":
			tex = _combat_tex("digit_" + ch)
		if tex != null:
			var h_use := digit_h * (0.84 if ch == "∞" else 1.0)
			row.add_child(_make_aspect_sprite(tex, h_use, tint))


func _attach_spring_tween(btn: Button) -> void:
	if btn.has_meta("spring_bound"):
		return
	btn.set_meta("spring_bound", true)
	btn.mouse_entered.connect(func():
		btn.pivot_offset = btn.size * 0.5
		var tw := create_tween()
		tw.tween_property(btn, "scale", Vector2(1.045, 1.045), 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)
	btn.mouse_exited.connect(func():
		btn.pivot_offset = btn.size * 0.5
		var tw := create_tween()
		tw.tween_property(btn, "scale", Vector2.ONE, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)
	btn.button_down.connect(func():
		btn.pivot_offset = btn.size * 0.5
		var tw := create_tween()
		tw.tween_property(btn, "scale", Vector2(0.955, 0.955), 0.06)
	)
	btn.button_up.connect(func():
		btn.pivot_offset = btn.size * 0.5
		var tw := create_tween()
		tw.tween_property(btn, "scale", Vector2(1.03, 1.03), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)


func _style_compact_pill_button(btn: Button, accent: Color = Color(0.42, 0.22, 0.56), font_sz: int = 13) -> void:
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", Color(1.0, 0.98, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.72))
	btn.add_theme_color_override("font_outline_color", Color(0.20, 0.06, 0.24))
	btn.add_theme_constant_override("outline_size", 3)
	btn.add_theme_stylebox_override("normal", _make_box(Color(accent.r * 0.75, accent.g * 0.75, accent.b * 0.78, 0.94), Color(1.0, 0.72, 0.90), 12, 2))
	btn.add_theme_stylebox_override("hover", _make_box(accent, Color(1.0, 0.88, 0.42), 12, 2))
	btn.add_theme_stylebox_override("pressed", _make_box(accent * 0.65, Color.WHITE, 12, 2))
	btn.add_theme_stylebox_override("focus", _make_box(accent, Color(0.48, 0.96, 1.0), 12, 3))
	_attach_spring_tween(btn)


func _make_refined_back_button(label_text: String = "‹  返回", min_sz: Vector2 = Vector2(112, 38)) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = min_sz
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_color_override("font_color", Color(0.98, 0.94, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.74))
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.88, 0.96))
	btn.add_theme_color_override("font_outline_color", Color(0.14, 0.05, 0.22, 0.92))
	btn.add_theme_constant_override("outline_size", 2)

	var make_glass_sb := func(bg: Color, border: Color, bw: int, sh_a: float) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = border
		sb.set_border_width_all(bw)
		sb.set_corner_radius_all(19)
		sb.content_margin_left = 16.0
		sb.content_margin_right = 18.0
		sb.content_margin_top = 6.0
		sb.content_margin_bottom = 6.0
		sb.shadow_color = Color(0.05, 0.02, 0.10, sh_a)
		sb.shadow_size = 6
		sb.shadow_offset = Vector2(0, 2)
		sb.anti_aliasing = true
		sb.anti_aliasing_size = 1.2
		return sb

	btn.add_theme_stylebox_override("normal", make_glass_sb.call(Color(0.21, 0.13, 0.34, 0.92), Color(0.96, 0.72, 0.88, 0.78), 2, 0.36))
	btn.add_theme_stylebox_override("hover", make_glass_sb.call(Color(0.42, 0.20, 0.54, 0.96), Color(1.0, 0.88, 0.54, 0.98), 2, 0.48))
	btn.add_theme_stylebox_override("pressed", make_glass_sb.call(Color(0.28, 0.14, 0.40, 0.96), Color(1.0, 0.96, 0.86, 0.95), 2, 0.22))
	btn.add_theme_stylebox_override("focus", make_glass_sb.call(Color(0.34, 0.18, 0.48, 0.96), Color(0.48, 0.96, 1.0, 0.95), 2, 0.42))

	# Subtle top glass sheen hairline for refined anime UI finish
	var sheen := Panel.new()
	sheen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheen.add_theme_stylebox_override("panel", _make_bar_style(Color(1.0, 0.96, 1.0, 0.14), 10))
	btn.add_child(sheen)
	sheen.anchor_left = 0.08; sheen.anchor_right = 0.92
	sheen.anchor_top = 0.0; sheen.anchor_bottom = 0.42
	sheen.offset_top = 2; sheen.offset_bottom = 0

	_attach_spring_tween(btn)
	return btn


func _ui_tex(asset_id: String) -> Texture2D:
	if _ui_bundle != null and _ui_bundle.is_valid():
		return _ui_bundle.get_asset_texture(asset_id)
	return null


func _ui_icon_tex(icon_name: String) -> Texture2D:
	if _ui_bundle != null and _ui_bundle.is_valid():
		return _ui_bundle.get_texture_by_rel_path("assets/icons/%s.png" % icon_name)
	return null


func _ui_panel_sb(stylebox_id: String, cm_h: float = 24.0, cm_v: float = 16.0, fallback_bg: Color = Color(0.16, 0.10, 0.25, 0.93), fallback_border: Color = Color(1.0, 0.56, 0.84)) -> StyleBox:
	if _ui_bundle != null and _ui_bundle.is_valid():
		var sb := _ui_bundle.create_stylebox_texture(stylebox_id)
		if sb != null:
			# Ornaments with centered sakura flowers (portrait frame, VN dialogue frame) scale cleanly without 9-slice distortion!
			if stylebox_id in ["hud_portrait_frame", "panel_vn_dialogue"]:
				sb.texture_margin_left = 0.0
				sb.texture_margin_right = 0.0
				sb.texture_margin_top = 0.0
				sb.texture_margin_bottom = 0.0
			sb.content_margin_left = cm_h
			sb.content_margin_right = cm_h
			sb.content_margin_top = cm_v
			sb.content_margin_bottom = cm_v
			return sb
	return _make_box(fallback_bg, fallback_border, 14, 3)


func _make_bar_style(bg: Color, radius: int = 7, border_col: Color = Color(0, 0, 0, 0), bw: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border_col
	s.border_width_left = bw
	s.border_width_right = bw
	s.border_width_top = bw
	s.border_width_bottom = bw
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	return s


func _make_hud_pill(bg: Color = Color(0.08, 0.04, 0.15, 0.78), border: Color = Color(1.0, 0.72, 0.92, 0.42)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_left = 1
	s.border_width_right = 1
	s.border_width_top = 1
	s.border_width_bottom = 1
	s.corner_radius_top_left = 8
	s.corner_radius_top_right = 8
	s.corner_radius_bottom_left = 8
	s.corner_radius_bottom_right = 8
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	return s


func _make_box(bg: Color, border: Color, radius: int = 12, bw: int = 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_left = bw
	s.border_width_right = bw
	s.border_width_top = bw
	s.border_width_bottom = bw
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


func _style_pipeline_button(btn: Button, primary: bool = true, font_sz: int = 16) -> void:
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", Color(1.0, 0.99, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.97, 0.72))
	btn.add_theme_color_override("font_pressed_color", Color(0.95, 0.92, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.66, 0.60, 0.74))
	btn.add_theme_color_override("font_outline_color", Color(0.24, 0.08, 0.28))
	btn.add_theme_constant_override("outline_size", 5)

	var base_id := "btn_primary" if primary else "btn_secondary"
	if _ui_bundle != null and _ui_bundle.is_valid():
		for pair in [
			["normal", base_id],
			["hover", base_id + "_hover"],
			["pressed", base_id + "_pressed"],
			["disabled", base_id + "_disabled"],
			["focus", base_id + "_hover"],
		]:
			var sb := _ui_bundle.create_stylebox_texture(pair[1])
			if sb != null:
				# Uniform scaling (zero 9-slice margins) keeps top/bottom centered sakura crowns 100% unstretched!
				# Asymmetric vertical content margins match the exact measured dark inner well (top 34%, bottom 23%)!
				sb.texture_margin_left = 0.0
				sb.texture_margin_right = 0.0
				sb.texture_margin_top = 0.0
				sb.texture_margin_bottom = 0.0
				sb.expand_margin_top = 0.0
				sb.expand_margin_bottom = 0.0
				sb.expand_margin_left = 0.0
				sb.expand_margin_right = 0.0
				sb.content_margin_left = 30.0
				sb.content_margin_right = 30.0
				sb.content_margin_top = 18.0
				sb.content_margin_bottom = 11.0
				btn.add_theme_stylebox_override(pair[0], sb)
		_attach_spring_tween(btn)
		return

	var acc := Color(1.0, 0.36, 0.66) if primary else Color(0.32, 0.68, 0.88)
	btn.add_theme_stylebox_override("normal", _make_box(acc * 0.85, Color(1.0, 0.92, 0.98), 14, 3))
	btn.add_theme_stylebox_override("hover", _make_box(acc, Color(1.0, 0.90, 0.42), 14, 3))
	btn.add_theme_stylebox_override("pressed", _make_box(acc * 0.65, Color.WHITE, 14, 3))
	_attach_spring_tween(btn)


# =============================================================================
# 1. CUTE ANIME TITLE SCREEN (Story PVE + Local PVP + Training Mode)
# =============================================================================
func _build_title_screen() -> void:
	_title_screen = Control.new()
	_ui_root.add_child(_title_screen)
	_title_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := TextureRect.new()
	var bg_t := _ui_tex("menu_backdrop")
	bg.texture = bg_t if bg_t != null else _load_tex("res://assets/ui/ui_title_bg.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_title_screen.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var veil := ColorRect.new()
	veil.color = Color(0.14, 0.08, 0.22, 0.28)
	_title_screen.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_title_char_cards.clear()

	# Centered Hero Title & Mode Selection Card (pure clean anime title: Hero Logo + 2x2 Mode Buttons, zero text clutter!)
	var center_panel := PanelContainer.new()
	var panel_sb := _make_box(Color(0.16, 0.09, 0.26, 0.84), Color(1.0, 0.62, 0.86, 0.96), 28, 4)
	panel_sb.content_margin_left = 44
	panel_sb.content_margin_right = 44
	panel_sb.content_margin_top = 34
	panel_sb.content_margin_bottom = 36
	center_panel.add_theme_stylebox_override("panel", panel_sb)
	_title_screen.add_child(center_panel)
	center_panel.set_anchors_preset(Control.PRESET_CENTER)
	center_panel.offset_left = -460
	center_panel.offset_right = 460
	center_panel.offset_top = -270
	center_panel.offset_bottom = 270

	var cv := VBoxContainer.new()
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_theme_constant_override("separation", 28)
	center_panel.add_child(cv)

	var title_box := Control.new()
	title_box.custom_minimum_size = Vector2(820, 232)
	cv.add_child(title_box)

	var logo_tex := _load_tex("res://assets/ui/art/logo_fx_fighter.png")
	if logo_tex != null:
		_title_logo_tr = TextureRect.new()
		_title_logo_tr.texture = logo_tex
		_title_logo_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_title_logo_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_title_logo_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_box.add_child(_title_logo_tr)
		_title_logo_tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		var ribbon := TextureRect.new()
		ribbon.texture = _ui_tex("banner_ko_title")
		ribbon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ribbon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		title_box.add_child(ribbon)
		ribbon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

		var main_t := Label.new()
		main_t.text = "《格斗！Fx战士！》"
		main_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		main_t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		main_t.add_theme_font_size_override("font_size", 58)
		main_t.add_theme_color_override("font_color", Color(1.0, 0.98, 1.0))
		main_t.add_theme_color_override("font_outline_color", Color(0.96, 0.24, 0.56))
		main_t.add_theme_constant_override("outline_size", 12)
		title_box.add_child(main_t)
		main_t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 2x2 Commanding Mode Button Grid — all 4 buttons locked to exact 352:112 (3.1429:1) native aspect ratio -> 0.0% distortion!
	var grid_wrap := CenterContainer.new()
	cv.add_child(grid_wrap)
	var btn_grid := GridContainer.new()
	btn_grid.columns = 2
	btn_grid.add_theme_constant_override("h_separation", 32)
	btn_grid.add_theme_constant_override("v_separation", 20)
	grid_wrap.add_child(btn_grid)

	var btn_story := _make_art_text_button("res://assets/ui/art/txt_btn_story.png", "PVE 剧情模式", Vector2(314, 100), true)
	btn_story.pressed.connect(func(): _sfx("ui_confirm"); open_story_select_requested.emit())
	btn_grid.add_child(btn_story)
	_btn_title_story = btn_story

	var btn_pvp := _make_art_text_button("res://assets/ui/art/txt_btn_pvp.png", "本地 PVP", Vector2(314, 100), false)
	btn_pvp.pressed.connect(func(): _sfx("ui_confirm"); open_pvp_select_requested.emit())
	btn_grid.add_child(btn_pvp)

	var btn_train := _make_art_text_button("res://assets/ui/art/txt_btn_train.png", "训练场", Vector2(314, 100), false)
	btn_train.pressed.connect(func(): _sfx("ui_confirm"); open_training_select_requested.emit())
	btn_grid.add_child(btn_train)

	var btn_gal := _make_art_text_button("res://assets/ui/art/txt_btn_gallery.png", "图鉴回放", Vector2(314, 100), false)
	btn_gal.pressed.connect(func(): _sfx("ui_confirm"); open_gallery())
	btn_grid.add_child(btn_gal)


func _refresh_title_char_cards() -> void:
	for k in _title_char_cards.keys():
		var cid: String = str(k)
		var d: Dictionary = _title_char_cards[cid]
		var is_sel: bool = (cid == _sel_char)
		var is_hov: bool = (cid == _title_hover_char)
		var host: Control = d["host"]
		var glow: Panel = d["glow"]
		var card: PanelContainer = d["card"]
		var badge: PanelContainer = d["badge"]
		var nm_pill: PanelContainer = d["nm_pill"]
		var nm_lbl: Label = d["nm_lbl"]
		var accent: Color = d["accent"]

		badge.visible = is_sel
		glow.visible = is_sel or is_hov
		var gsb := glow.get_theme_stylebox("panel") as StyleBoxFlat
		if gsb != null:
			if is_sel:
				gsb.bg_color = Color(1.0, 0.80, 0.36, 0.30)
				gsb.border_color = Color(1.0, 0.94, 0.44, 1.0)
				gsb.shadow_color = Color(1.0, 0.48, 0.84, 0.92)
				gsb.shadow_size = 20
			else:
				gsb.bg_color = Color(1.0, 0.66, 0.88, 0.18)
				gsb.border_color = Color(1.0, 0.78, 0.94, 0.88)
				gsb.shadow_color = Color(1.0, 0.64, 0.92, 0.55)
				gsb.shadow_size = 12

		var target_scale := Vector2(1.07, 1.07) if is_sel else (Vector2(1.04, 1.04) if is_hov else Vector2.ONE)
		host.pivot_offset = host.custom_minimum_size * 0.5
		var tw := create_tween()
		tw.tween_property(host, "scale", target_scale, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

		card.modulate = Color(1.04, 1.04, 1.06, 1.0) if is_sel else (Color(1.0, 1.0, 1.0, 1.0) if is_hov else Color(0.76, 0.72, 0.84, 0.92))
		if is_sel:
			nm_pill.add_theme_stylebox_override("panel", _make_hud_pill(Color(0.96, 0.32, 0.64, 0.95), Color(1.0, 0.94, 0.44, 1.0)))
			nm_lbl.add_theme_color_override("font_color", Color(1.0, 0.99, 0.84))
		elif is_hov:
			nm_pill.add_theme_stylebox_override("panel", _make_hud_pill(Color(0.32, 0.14, 0.46, 0.94), Color(1.0, 0.82, 0.94, 0.95)))
			nm_lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 1.0))
		else:
			nm_pill.add_theme_stylebox_override("panel", _make_hud_pill(Color(0.14, 0.07, 0.24, 0.84), accent))
			nm_lbl.add_theme_color_override("font_color", Color(0.86, 0.82, 0.94))


func _make_art_text_button(art_path: String, fallback_text: String, sz: Vector2, primary: bool) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = sz
	_style_pipeline_button(btn, primary, 15)
	var tex := _load_tex(art_path)
	if tex != null:
		btn.text = ""
		btn.tooltip_text = fallback_text
		var tr := TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		btn.add_child(tr)
		# Lock art typography strictly inside the measured dark purple glossy well (352x112 native trough T=0.34, B=0.77!)
		tr.anchor_left = 0.09
		tr.anchor_right = 0.91
		tr.anchor_top = 0.34
		tr.anchor_bottom = 0.77
		tr.offset_left = 0; tr.offset_right = 0; tr.offset_top = 0; tr.offset_bottom = 0
	else:
		btn.text = fallback_text
	return btn


func _build_gallery_overlay() -> void:
	_gallery_overlay = Control.new()
	_gallery_overlay.visible = false
	_ui_root.add_child(_gallery_overlay)
	_gallery_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new(); dim.color = Color(0.10, 0.05, 0.18, 0.80); _gallery_overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_box(Color(0.18, 0.10, 0.28, 0.96), Color(1.0, 0.64, 0.88), 22, 4))
	_gallery_overlay.add_child(card)
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -490; card.offset_right = 490; card.offset_top = -310; card.offset_bottom = 310

	var root_v := VBoxContainer.new(); root_v.add_theme_constant_override("separation", 10); card.add_child(root_v)
	var top_h := HBoxContainer.new(); root_v.add_child(top_h)
	var gt := Label.new(); gt.text = "✿ 角色图鉴 · 表情立绘欣赏 & 剧情章节回放"
	gt.size_flags_horizontal = Control.SIZE_EXPAND_FILL; gt.add_theme_font_size_override("font_size", 21)
	gt.add_theme_color_override("font_color", Color(1.0, 0.90, 0.52)); top_h.add_child(gt)

	var b_cls := Button.new(); b_cls.text = "✖ 关闭"; b_cls.custom_minimum_size = Vector2(96, 36)
	_style_compact_pill_button(b_cls, Color(0.68, 0.22, 0.44), 13)
	b_cls.pressed.connect(func(): _sfx("ui_back"); _gallery_overlay.visible = false; _btn_title_story.grab_focus())
	top_h.add_child(b_cls)

	# Character tabs
	var c_row := HBoxContainer.new(); c_row.add_theme_constant_override("separation", 10); root_v.add_child(c_row)
	for cid in FighterData.ROSTER_IDS:
		var cb := Button.new(); cb.text = str(FighterData.get_char(cid)["name"]); cb.custom_minimum_size = Vector2(142, 34)
		_style_compact_pill_button(cb, Color(0.42, 0.20, 0.54), 14)
		var cc := str(cid)
		cb.pressed.connect(func(): _sfx("ui_click"); _gal_char = cc; _refresh_gallery())
		c_row.add_child(cb)

	var body_h := HBoxContainer.new(); body_h.size_flags_vertical = Control.SIZE_EXPAND_FILL; body_h.add_theme_constant_override("separation", 16); root_v.add_child(body_h)

	# Left: Aspect-Locked 1:1 Sakura Frame (ZERO vertical stretch!) + Safe Inner Margins + 4 Emotion Buttons
	var left_v := VBoxContainer.new(); left_v.custom_minimum_size = Vector2(360, 0); left_v.alignment = BoxContainer.ALIGNMENT_CENTER; left_v.add_theme_constant_override("separation", 10); body_h.add_child(left_v)
	var gal_arc := AspectRatioContainer.new()
	gal_arc.ratio = 1.0
	gal_arc.stretch_mode = AspectRatioContainer.STRETCH_FIT
	gal_arc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gal_arc.custom_minimum_size = Vector2(356, 356)
	left_v.add_child(gal_arc)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _ui_panel_sb("hud_portrait_frame", 50.0, 68.0, Color(0.14, 0.08, 0.22, 0.92), Color(1.0, 0.62, 0.88)))
	gal_arc.add_child(frame)
	_gal_bust = TextureRect.new(); _gal_bust.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _gal_bust.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(_gal_bust)

	var emo_row := HBoxContainer.new(); emo_row.alignment = BoxContainer.ALIGNMENT_CENTER; emo_row.add_theme_constant_override("separation", 6); left_v.add_child(emo_row)
	for ep in [["normal", "普通"], ["angry", "战斗"], ["happy", "喜悦"], ["panic", "惊慌"]]:
		var eb := Button.new(); eb.text = str(ep[1]); eb.custom_minimum_size = Vector2(78, 32)
		_style_compact_pill_button(eb, Color(0.32, 0.22, 0.52), 12)
		var ek := str(ep[0])
		eb.pressed.connect(func(): _sfx("ui_click"); _gal_emo = ek; _refresh_gallery())
		emo_row.add_child(eb)

	# Right: Character Profile + Unlocked Chapter Replay List
	var right_v := VBoxContainer.new(); right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; right_v.add_theme_constant_override("separation", 8); body_h.add_child(right_v)
	var info_p := PanelContainer.new(); info_p.add_theme_stylebox_override("panel", _make_box(Color(0.12, 0.07, 0.20, 0.92), Color(0.46, 0.92, 0.98), 12, 2))
	right_v.add_child(info_p)
	_gal_info_lbl = Label.new(); _gal_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD; _gal_info_lbl.add_theme_font_size_override("font_size", 14)
	info_p.add_child(_gal_info_lbl)

	var rep_title := Label.new(); rep_title.text = "★ 剧情章节回放（点击已解锁话数直接重温剧情与 BOSS 战）"
	rep_title.add_theme_font_size_override("font_size", 13); rep_title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.92))
	right_v.add_child(rep_title)

	_gal_replay_box = VBoxContainer.new(); _gal_replay_box.add_theme_constant_override("separation", 5); right_v.add_child(_gal_replay_box)


func open_gallery() -> void:
	_progress = StoryData.load_progress()
	_gallery_overlay.visible = true
	_refresh_gallery()


func is_gallery_open() -> bool:
	return _gallery_overlay != null and _gallery_overlay.visible


func _refresh_gallery() -> void:
	var cfg := FighterData.get_char(_gal_char)
	var camp := StoryData.get_campaign(_gal_char)
	var prog: Dictionary = _progress.get(_gal_char, {"next_chapter": 0, "cleared": false, "grades": {}})
	_gal_bust.texture = _vn_bust_tex(_gal_char, _gal_emo)
	_gal_info_lbl.text = "【%s】%s\n流派：%s  |  被动机制：%s\n必杀技：%s\n究极奥义：%s\n物语篇章：%s（%s）" % [
		str(cfg["name"]), str(cfg["title"]), str(cfg["archetype_cn"]), str(cfg["passive_name"]),
		str(cfg["special_name"]), str(cfg["super_name"]), str(camp["arc_title"]),
		"★ 已全通" if bool(prog["cleared"]) else ("进度第 %d/6 话" % [int(prog["next_chapter"]) + 1])
	]
	for c in _gal_replay_box.get_children():
		c.queue_free()
	var chapters: Array = camp["chapters"]
	var grades: Dictionary = prog.get("grades", {})
	var cleared := bool(prog["cleared"])
	var next_ch := int(prog["next_chapter"])
	for i in range(chapters.size()):
		var ch: Dictionary = chapters[i]
		var unlocked := cleared or (i <= next_ch)
		var b := Button.new()
		var g_s := str(grades.get(str(i), ""))
		b.text = "%s%s · %s%s" % [
			"▶ " if unlocked else "🔒 ", str(ch["title"]).split("·")[0].strip_edges(), str(ch["boss_name"]),
			("  ★%s" % g_s) if g_s != "" else ""
		]
		b.custom_minimum_size = Vector2(0, 34)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not unlocked
		_style_compact_pill_button(b, Color(0.36, 0.16, 0.44) if unlocked else Color(0.18, 0.14, 0.24), 13)
		var idx := i
		var cid_now := _gal_char
		b.pressed.connect(func():
			_sfx("ui_confirm")
			_gallery_overlay.visible = false
			start_story_chapter_requested.emit(cid_now, idx)
		)
		_gal_replay_box.add_child(b)


# =============================================================================
# 2. PVE STORY SELECT SCREEN (with S/A/B/C Chapter Grade Badges!)
# =============================================================================
func _build_story_select_screen() -> void:
	_story_screen = Control.new()
	_ui_root.add_child(_story_screen)
	_story_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var hdr := PanelContainer.new()
	hdr.add_theme_stylebox_override("panel", _make_box(Color(0.18, 0.10, 0.28, 0.94), Color(1.0, 0.56, 0.84, 0.96), 14, 3))
	_story_screen.add_child(hdr)
	hdr.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hdr.offset_left = 18; hdr.offset_right = -18; hdr.offset_top = 10; hdr.offset_bottom = 68

	var hb := HBoxContainer.new()
	hdr.add_child(hb)
	var b_back := _make_refined_back_button("‹  返回", Vector2(108, 38))
	b_back.pressed.connect(func(): _sfx("ui_back"); show_title())
	hb.add_child(b_back)

	var hl := Label.new()
	hl.text = "PVE 剧情模式 · 选角与章节"
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hl.add_theme_font_size_override("font_size", 18)
	hl.add_theme_color_override("font_color", Color(1.0, 0.97, 1.0))
	hb.add_child(hl)

	var left := PanelContainer.new()
	left.add_theme_stylebox_override("panel", _make_box(Color(0.16, 0.10, 0.25, 0.92), Color(1.0, 0.60, 0.86), 16, 3))
	_story_screen.add_child(left)
	left.position = Vector2(18, 78)
	left.custom_minimum_size = Vector2(368, 560)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)

	var lt := Label.new()
	lt.text = "★ 选择剧情主角"
	lt.add_theme_font_size_override("font_size", 16)
	lt.add_theme_color_override("font_color", Color(1.0, 0.72, 0.90))
	lv.add_child(lt)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	lv.add_child(grid)

	for cid in FighterData.ROSTER_IDS:
		var b := _make_portrait_button(cid, func():
			_sfx("ui_click")
			_sel_char = cid
			_sync_default_chapter_for_char()
			_refresh_story_select_ui()
		)
		grid.add_child(b)
		_char_cards[cid] = b

	_lbl_arc_title = Label.new()
	_lbl_arc_title.autowrap_mode = TextServer.AUTOWRAP_WORD
	_lbl_arc_title.add_theme_font_size_override("font_size", 13)
	_lbl_arc_title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.56))
	lv.add_child(_lbl_arc_title)

	var right := PanelContainer.new()
	right.add_theme_stylebox_override("panel", _make_box(Color(0.16, 0.10, 0.25, 0.92), Color(0.46, 0.92, 0.98), 16, 3))
	_story_screen.add_child(right)
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.offset_left = -456; right.offset_right = -18; right.offset_top = 78; right.offset_bottom = 614

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 7)
	right.add_child(rv)

	_lbl_unlock_status = Label.new()
	_lbl_unlock_status.add_theme_font_size_override("font_size", 14)
	_lbl_unlock_status.add_theme_color_override("font_color", Color(0.48, 0.96, 1.0))
	rv.add_child(_lbl_unlock_status)

	for i in range(6):
		var cb := Button.new()
		cb.custom_minimum_size = Vector2(0, 46)
		cb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		cb.toggle_mode = true
		var idx := i
		cb.pressed.connect(func():
			_sfx("ui_click")
			_sel_chapter = idx
			_refresh_story_select_ui()
		)
		rv.add_child(cb)
		_chapter_btns.append(cb)

	_lbl_chapter_desc = Label.new()
	_lbl_chapter_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	_lbl_chapter_desc.add_theme_font_size_override("font_size", 12)
	_lbl_chapter_desc.add_theme_color_override("font_color", Color(0.95, 0.92, 1.0))
	rv.add_child(_lbl_chapter_desc)

	var bot := PanelContainer.new()
	bot.add_theme_stylebox_override("panel", _make_box(Color(0.18, 0.10, 0.28, 0.94), Color(1.0, 0.80, 0.36, 0.96), 14, 3))
	_story_screen.add_child(bot)
	bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot.offset_left = 18; bot.offset_right = -18; bot.offset_top = -92; bot.offset_bottom = -12

	var br := HBoxContainer.new()
	br.add_theme_constant_override("separation", 16)
	bot.add_child(br)
	var hint_l := Label.new()
	hint_l.text = "单局 BOSS 血条制（50%血进入二阶段暴走）· 通关全 6 话解锁自由选关"
	hint_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_l.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint_l.add_theme_font_size_override("font_size", 14)
	br.add_child(hint_l)

	_btn_launch_story = Button.new()
	_btn_launch_story.custom_minimum_size = Vector2(226, 72)
	_btn_launch_story.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_pipeline_button(_btn_launch_story, true, 16)
	_btn_launch_story.pressed.connect(func():
		_sfx("ui_confirm")
		start_story_chapter_requested.emit(_sel_char, _sel_chapter)
	)
	br.add_child(_btn_launch_story)


# =============================================================================
# 3. LOCAL PVP & TRAINING SETUP SCREEN (Dual Character + 6 Stages + BO1/BO3/BO5)
# =============================================================================
func _build_pvp_setup_screen() -> void:
	_pvp_screen = Control.new()
	_pvp_screen.visible = false
	_ui_root.add_child(_pvp_screen)
	_pvp_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var hdr := PanelContainer.new()
	hdr.add_theme_stylebox_override("panel", _make_box(Color(0.18, 0.10, 0.28, 0.94), Color(0.46, 0.92, 0.98), 14, 3))
	_pvp_screen.add_child(hdr)
	hdr.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hdr.offset_left = 18; hdr.offset_right = -18; hdr.offset_top = 10; hdr.offset_bottom = 68

	var hb := HBoxContainer.new()
	hdr.add_child(hb)
	var b_back := _make_refined_back_button("‹  返回", Vector2(108, 38))
	b_back.pressed.connect(func(): _sfx("ui_back"); show_title())
	hb.add_child(b_back)

	_pvp_title_lbl = Label.new()
	_pvp_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pvp_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pvp_title_lbl.add_theme_font_size_override("font_size", 19)
	_pvp_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.97, 1.0))
	hb.add_child(_pvp_title_lbl)

	# Left 1P Select
	var p1_box := PanelContainer.new()
	p1_box.add_theme_stylebox_override("panel", _make_box(Color(0.16, 0.10, 0.25, 0.92), Color(1.0, 0.52, 0.80), 16, 3))
	_pvp_screen.add_child(p1_box)
	p1_box.position = Vector2(18, 76)
	p1_box.custom_minimum_size = Vector2(360, 424)
	var v1 := VBoxContainer.new()
	v1.add_theme_constant_override("separation", 6)
	p1_box.add_child(v1)
	var l1 := Label.new()
	l1.text = "★ 1P 角色"
	l1.add_theme_font_size_override("font_size", 14)
	l1.add_theme_color_override("font_color", Color(1.0, 0.72, 0.90))
	v1.add_child(l1)
	var g1 := GridContainer.new()
	g1.columns = 2; g1.add_theme_constant_override("h_separation", 8); g1.add_theme_constant_override("v_separation", 8)
	v1.add_child(g1)
	for cid in FighterData.ROSTER_IDS:
		var b := _make_portrait_button(cid, func():
			_sfx("ui_click")
			_pvp_p1 = cid
			_refresh_pvp_setup_ui()
		)
		g1.add_child(b)
		_pvp_p1_btns[cid] = b

	# Right 2P / Dummy Select
	var p2_box := PanelContainer.new()
	p2_box.add_theme_stylebox_override("panel", _make_box(Color(0.16, 0.10, 0.25, 0.92), Color(0.46, 0.92, 0.98), 16, 3))
	_pvp_screen.add_child(p2_box)
	p2_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	p2_box.offset_left = -378; p2_box.offset_right = -18; p2_box.offset_top = 76; p2_box.offset_bottom = 500
	var v2 := VBoxContainer.new()
	v2.add_theme_constant_override("separation", 6)
	p2_box.add_child(v2)
	var l2 := Label.new()
	l2.text = "★ 2P / 假人角色"
	l2.add_theme_font_size_override("font_size", 14)
	l2.add_theme_color_override("font_color", Color(0.48, 0.96, 1.0))
	v2.add_child(l2)
	var g2 := GridContainer.new()
	g2.columns = 2; g2.add_theme_constant_override("h_separation", 8); g2.add_theme_constant_override("v_separation", 8)
	v2.add_child(g2)
	for cid in FighterData.ROSTER_IDS:
		var b := _make_portrait_button(cid, func():
			_sfx("ui_click")
			_pvp_p2 = cid
			_refresh_pvp_setup_ui()
		)
		g2.add_child(b)
		_pvp_p2_btns[cid] = b

	# Bottom 6-Stage Picker + BO1/BO3/BO5 + Launch
	var bot := PanelContainer.new()
	bot.add_theme_stylebox_override("panel", _make_box(Color(0.16, 0.10, 0.26, 0.94), Color(1.0, 0.80, 0.36), 16, 3))
	_pvp_screen.add_child(bot)
	bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot.offset_left = 18; bot.offset_right = -18; bot.offset_top = -236; bot.offset_bottom = -14

	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 8)
	bot.add_child(bv)

	var st_lbl := Label.new()
	st_lbl.text = "选择复用真 3D 战场（6 座 v2.0 室内/街巷/天台场景实时预览）"
	st_lbl.add_theme_font_size_override("font_size", 14)
	st_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.52))
	bv.add_child(st_lbl)

	var sg := GridContainer.new()
	sg.columns = 3; sg.add_theme_constant_override("h_separation", 8); sg.add_theme_constant_override("v_separation", 6)
	bv.add_child(sg)
	for i in range(FighterData.STAGES.size()):
		var sb := Button.new()
		sb.text = "[%d] %s" % [i + 1, str(FighterData.STAGES[i]["name"]).split("·")[0]]
		sb.custom_minimum_size = Vector2(0, 38)
		var idx := i
		sb.pressed.connect(func():
			_sfx("ui_click")
			_pvp_stage = idx
			_refresh_pvp_setup_ui()
		)
		sg.add_child(sb)
		_pvp_stage_btns.append(sb)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 14)
	bv.add_child(act_row)

	_pvp_bo_row = HBoxContainer.new()
	_pvp_bo_row.add_theme_constant_override("separation", 8)
	act_row.add_child(_pvp_bo_row)
	var bo_l := Label.new()
	bo_l.text = "赛制："
	bo_l.add_theme_font_size_override("font_size", 14)
	_pvp_bo_row.add_child(bo_l)
	for pair in [[1, "BO1 一局"], [2, "BO3 三局"], [3, "BO5 五局"]]:
		var bb := Button.new()
		bb.text = str(pair[1])
		bb.custom_minimum_size = Vector2(114, 38)
		var rtw := int(pair[0])
		bb.pressed.connect(func():
			_sfx("ui_click")
			_pvp_rounds_to_win = rtw
			_refresh_pvp_setup_ui()
		)
		_pvp_bo_row.add_child(bb)
		_pvp_bo_btns.append(bb)

	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; act_row.add_child(sp)
	_pvp_launch_btn = Button.new()
	_pvp_launch_btn.custom_minimum_size = Vector2(226, 72)
	_pvp_launch_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_pipeline_button(_pvp_launch_btn, true, 17)
	_pvp_launch_btn.pressed.connect(func():
		_sfx("ui_confirm")
		if _setup_is_training:
			start_training_requested.emit(_pvp_p1, _pvp_p2, _pvp_stage)
		else:
			start_pvp_match_requested.emit(_pvp_p1, _pvp_p2, _pvp_stage, _pvp_rounds_to_win)
	)
	act_row.add_child(_pvp_launch_btn)


func _refresh_pvp_setup_ui() -> void:
	_pvp_title_lbl.text = "★ 训练场设置" if _setup_is_training else "⚔ 本地双人 PVP 对战"
	_pvp_bo_row.visible = not _setup_is_training
	_pvp_launch_btn.text = "▶ 进入训练" if _setup_is_training else "⚔ 开始对战"

	for cid in FighterData.ROSTER_IDS:
		_style_card_selected(_pvp_p1_btns[cid], str(cid) == _pvp_p1, FighterData.get_char(cid)["accent"])
		_style_card_selected(_pvp_p2_btns[cid], str(cid) == _pvp_p2, Color(0.42, 0.94, 1.0))

	for i in range(_pvp_stage_btns.size()):
		var sel := (i == _pvp_stage)
		var b := _pvp_stage_btns[i]
		b.add_theme_font_size_override("font_size", 13)
		b.add_theme_color_override("font_color", Color(1.0, 0.98, 0.78) if sel else Color(0.92, 0.90, 1.0))
		b.add_theme_stylebox_override("normal", _make_box(Color(0.42, 0.18, 0.48, 0.96) if sel else Color(0.14, 0.09, 0.22, 0.88), Color(1.0, 0.82, 0.34) if sel else Color(0.44, 0.34, 0.58), 10, 2))
		b.add_theme_stylebox_override("hover", _make_box(Color(0.50, 0.22, 0.56, 1.0), Color(1.0, 0.86, 0.42), 10, 2))

	for i in range(_pvp_bo_btns.size()):
		var sel := ((i + 1) == _pvp_rounds_to_win)
		var b := _pvp_bo_btns[i]
		b.add_theme_font_size_override("font_size", 13)
		b.add_theme_color_override("font_color", Color(1.0, 0.98, 0.78) if sel else Color(0.92, 0.90, 1.0))
		b.add_theme_stylebox_override("normal", _make_box(Color(0.38, 0.16, 0.44, 0.96) if sel else Color(0.14, 0.09, 0.22, 0.88), Color(0.46, 0.96, 1.0) if sel else Color(0.44, 0.34, 0.58), 10, 2))

	story_preview_changed.emit(_pvp_p1, _pvp_stage, _pvp_p2)


func _style_card_selected(btn: Button, selected: bool, border_col: Color) -> void:
	btn.set_pressed_no_signal(selected)
	btn.add_theme_stylebox_override("normal", _make_box(Color(0.24, 0.13, 0.36, 0.96) if selected else Color(0.12, 0.08, 0.20, 0.88), border_col if selected else Color(0.40, 0.32, 0.54), 12, 3 if selected else 1))
	btn.add_theme_stylebox_override("hover", _make_box(Color(0.28, 0.16, 0.42, 0.98), Color(1.0, 0.88, 0.44), 12, 3))
	btn.add_theme_stylebox_override("pressed", _make_box(Color(0.24, 0.13, 0.36, 0.96), border_col, 12, 3))
	if btn.has_meta("portrait_frame"):
		var pf: PanelContainer = btn.get_meta("portrait_frame")
		if is_instance_valid(pf):
			pf.modulate = Color(1.08, 1.04, 1.08, 1.0) if selected else Color(0.70, 0.66, 0.78, 0.92)


func _make_portrait_button(cid: String, on_click: Callable) -> Button:
	var cfg := FighterData.get_char(cid)
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(156, 174)
	btn.toggle_mode = true
	btn.pressed.connect(on_click)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 3)
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 6; vb.offset_right = -6; vb.offset_top = 6; vb.offset_bottom = -6
	btn.add_child(vb)

	# Exact 1:1 sakura portrait frame with safe inner inset -> ZERO distortion & ZERO text over sakura flowers!
	var pf := PanelContainer.new()
	pf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pf.custom_minimum_size = Vector2(132, 132)
	pf.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pf.add_theme_stylebox_override("panel", _ui_panel_sb("hud_portrait_frame", 18.0, 25.0, Color(0.18, 0.11, 0.28, 0.94), cfg["accent"]))
	vb.add_child(pf)
	btn.set_meta("portrait_frame", pf)

	var tr := TextureRect.new()
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.texture = _vn_bust_tex(cid)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pf.add_child(tr)

	var nm := Label.new()
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nm.text = str(cfg["name"])
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.add_theme_font_size_override("font_size", 13)
	nm.add_theme_color_override("font_color", Color(1.0, 0.98, 1.0))
	nm.add_theme_color_override("font_outline_color", Color(0.24, 0.08, 0.28))
	nm.add_theme_constant_override("outline_size", 3)
	vb.add_child(nm)
	return btn


func _sync_default_chapter_for_char() -> void:
	_progress = StoryData.load_progress()
	var p: Dictionary = _progress.get(_sel_char, {"next_chapter": 0, "cleared": false, "grades": {}})
	_sel_chapter = int(p["next_chapter"])


func _refresh_story_select_ui() -> void:
	_progress = StoryData.load_progress()
	var p: Dictionary = _progress.get(_sel_char, {"next_chapter": 0, "cleared": false, "grades": {}})
	var cleared: bool = bool(p["cleared"])
	var next_ch: int = int(p["next_chapter"])
	var grades: Dictionary = p.get("grades", {})
	if not cleared:
		_sel_chapter = next_ch

	for cid in FighterData.ROSTER_IDS:
		_style_card_selected(_char_cards[cid], str(cid) == _sel_char, FighterData.get_char(cid)["accent"])

	var camp := StoryData.get_campaign(_sel_char)
	var c_cfg := FighterData.get_char(_sel_char)
	_lbl_arc_title.text = "【%s】%s\n流派：%s | 特技：%s\n奥义：%s" % [
		c_cfg["name"], camp["arc_title"], c_cfg["archetype_cn"], c_cfg["special_name"], c_cfg["super_name"]
	]
	_lbl_unlock_status.text = "★ 已首通！全 6 话自由选关已解锁" if cleared else ("当前剧情进度：第 %d / 6 话（首通后解锁选关）" % [next_ch + 1])

	var chapters: Array = camp["chapters"]
	for i in range(6):
		var ch: Dictionary = chapters[i]
		var st := FighterData.get_stage(int(ch["stage_idx"]))
		var btn := _chapter_btns[i]
		var can_pick := cleared or (i == next_ch)
		btn.disabled = not can_pick
		btn.set_pressed_no_signal(i == _sel_chapter)
		var g_str := str(grades.get(str(i), ""))
		var g_badge := ("  ★%s" % g_str) if g_str != "" else ""
		var prefix := "★ " if cleared else ("▶ " if i == next_ch else ("✓ " if i < next_ch else "× "))
		btn.text = "%s%s%s" % [prefix, str(ch["title"]), g_badge]
		btn.add_theme_font_size_override("font_size", 13)
		btn.add_theme_color_override("font_color", Color(1.0, 0.98, 0.80) if i == _sel_chapter else Color(0.94, 0.90, 1.0))
		btn.add_theme_color_override("font_disabled_color", Color(0.54, 0.48, 0.62))
		btn.add_theme_stylebox_override("normal", _make_box(Color(0.38, 0.16, 0.44, 0.95) if i == _sel_chapter else Color(0.14, 0.09, 0.22, 0.88), Color(1.0, 0.62, 0.86) if i == _sel_chapter else Color(0.42, 0.32, 0.56), 10, 2))
		btn.add_theme_stylebox_override("hover", _make_box(Color(0.48, 0.20, 0.54, 0.98), Color(1.0, 0.86, 0.38), 10, 2))
		btn.add_theme_stylebox_override("disabled", _make_box(Color(0.10, 0.06, 0.16, 0.72), Color(0.24, 0.18, 0.34), 10, 1))

	var active_ch: Dictionary = chapters[clampi(_sel_chapter, 0, 5)]
	var active_st := FighterData.get_stage(int(active_ch["stage_idx"]))
	_lbl_chapter_desc.text = "本话战场：%s\n章节 BOSS：%s（%s）" % [
		active_st["name"], active_ch["boss_name"], active_ch["boss_title"]
	]
	_btn_launch_story.text = "▶ 出击 · 第%d话" % [clampi(_sel_chapter, 0, 5) + 1]
	story_preview_changed.emit(_sel_char, int(active_ch["stage_idx"]), str(active_ch["boss_id"]))


# =============================================================================
# 4. VN STORY DIALOGUE OVERLAY (Zero-Cutout Native Transparent Busts + Cute Anime Frame)
# =============================================================================
func _build_vn_overlay() -> void:
	_vn_overlay = Control.new()
	_vn_overlay.visible = false
	_vn_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_vn_overlay.gui_input.connect(_on_vn_overlay_gui_input)
	_ui_root.add_child(_vn_overlay)
	_vn_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var top_bar := PanelContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	var top_st := StyleBoxFlat.new()
	top_st.bg_color = Color(0.16, 0.09, 0.26, 0.90)
	top_st.border_color = Color(1.0, 0.58, 0.84, 0.95)
	top_st.border_width_bottom = 3
	top_st.content_margin_left = 24; top_st.content_margin_right = 24; top_st.content_margin_top = 10; top_st.content_margin_bottom = 10
	top_bar.add_theme_stylebox_override("panel", top_st)
	_vn_overlay.add_child(top_bar)
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_top = 0; top_bar.offset_bottom = 52

	var top_hb := HBoxContainer.new()
	top_hb.mouse_filter = Control.MOUSE_FILTER_PASS
	top_bar.add_child(top_hb)
	var story_tag := Label.new()
	story_tag.text = "★ STORY MODE · 剧情演出"
	story_tag.add_theme_font_size_override("font_size", 14)
	story_tag.add_theme_color_override("font_color", Color(1.0, 0.72, 0.90))
	top_hb.add_child(story_tag)
	var sp_top := Control.new(); sp_top.mouse_filter = Control.MOUSE_FILTER_IGNORE; sp_top.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top_hb.add_child(sp_top)
	_vn_ch_badge = Label.new()
	_vn_ch_badge.add_theme_font_size_override("font_size", 16)
	_vn_ch_badge.add_theme_color_override("font_color", Color(1.0, 0.98, 1.0))
	top_hb.add_child(_vn_ch_badge)

	var bot_veil := ColorRect.new()
	bot_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_veil.color = Color(0.10, 0.06, 0.18, 0.48)
	_vn_overlay.add_child(bot_veil)
	bot_veil.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_veil.offset_top = -230; bot_veil.offset_bottom = 0

	# Aspect-locked VN Dialogue Wrapper (exact 1120:240 = 4.6667 ratio -> ZERO distortion on 4:3, 16:10, 16:9, or 21:9 ultrawide!)
	var vn_arc := AspectRatioContainer.new()
	vn_arc.mouse_filter = Control.MOUSE_FILTER_PASS
	vn_arc.ratio = 1120.0 / 240.0
	vn_arc.stretch_mode = AspectRatioContainer.STRETCH_FIT
	vn_arc.alignment_horizontal = AspectRatioContainer.ALIGNMENT_CENTER
	vn_arc.alignment_vertical = AspectRatioContainer.ALIGNMENT_END
	_vn_overlay.add_child(vn_arc)
	vn_arc.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	vn_arc.offset_left = 24; vn_arc.offset_right = -24; vn_arc.offset_top = -242; vn_arc.offset_bottom = -8

	var vn_box_host := Control.new()
	vn_box_host.mouse_filter = Control.MOUSE_FILTER_PASS
	vn_arc.add_child(vn_box_host)

	# Anchor P1 & BOSS busts directly behind the centered aspect-locked dialogue box so waists NEVER float in ultrawide!
	# Legacy 2D static portrait nodes kept hidden (replaced by live 3D rigged models with real-time blendshapes & micro-acting!)
	_vn_p1_sprite = TextureRect.new()
	_vn_p1_sprite.visible = false
	_vn_p1_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vn_box_host.add_child(_vn_p1_sprite)

	_vn_boss_sprite = TextureRect.new()
	_vn_boss_sprite.visible = false
	_vn_boss_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vn_box_host.add_child(_vn_boss_sprite)

	_vn_dlg_panel = PanelContainer.new()
	_vn_dlg_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var vn_sb := _ui_panel_sb("panel_vn_dialogue", 64.0, 50.0, Color(0.15, 0.09, 0.24, 0.94), Color(1.0, 0.58, 0.84))
	if vn_sb is StyleBoxTexture:
		var vsb := vn_sb as StyleBoxTexture
		vsb.content_margin_top = 66.0
		vsb.content_margin_bottom = 52.0
		vsb.content_margin_left = 64.0
		vsb.content_margin_right = 66.0
	_vn_dlg_panel.add_theme_stylebox_override("panel", vn_sb)
	vn_box_host.add_child(_vn_dlg_panel)
	_vn_dlg_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dv := VBoxContainer.new()
	dv.mouse_filter = Control.MOUSE_FILTER_PASS
	dv.add_theme_constant_override("separation", 4)
	_vn_dlg_panel.add_child(dv)

	_vn_text_lbl = Label.new()
	_vn_text_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vn_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_vn_text_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_vn_text_lbl.add_theme_font_size_override("font_size", 21)
	_vn_text_lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 1.0))
	_vn_text_lbl.add_theme_color_override("font_outline_color", Color(0.18, 0.07, 0.24))
	_vn_text_lbl.add_theme_constant_override("outline_size", 4)
	dv.add_child(_vn_text_lbl)

	# Minimalist Refined Dark-Velvet & Gold-Hairline VN Action Bar (replaces overly flashy floral icons!)
	var btn_r := HBoxContainer.new()
	btn_r.mouse_filter = Control.MOUSE_FILTER_PASS
	btn_r.alignment = BoxContainer.ALIGNMENT_END
	btn_r.add_theme_constant_override("separation", 8)
	dv.add_child(btn_r)

	var b_log := _make_vn_clean_button("回顾", "对话回顾 (X)", Vector2(68, 30), false)
	_vn_log_icon = null
	b_log.pressed.connect(toggle_vn_log)
	btn_r.add_child(b_log)

	_vn_auto_btn = _make_vn_clean_button("自动", "切换自动播放 (Y)", Vector2(78, 30), false)
	_vn_auto_icon = null
	_vn_auto_btn.pressed.connect(toggle_vn_auto)
	btn_r.add_child(_vn_auto_btn)

	var b_skip := _make_vn_clean_button("跳过", "跳过本段剧情 (RB)", Vector2(68, 30), false)
	_vn_skip_icon = null
	b_skip.pressed.connect(skip_vn)
	btn_r.add_child(b_skip)

	var b_next := _make_vn_clean_button("继续 ▸", "下一句 (左键 / Enter / Space / A)", Vector2(88, 30), true)
	_vn_next_icon = null
	b_next.pressed.connect(advance_vn)
	btn_r.add_child(b_next)

	# Anchor speaker nameplate directly to the aspect-locked dialogue box top-left so it NEVER drifts on ultrawide!
	_vn_nameplate = PanelContainer.new()
	_vn_nameplate.mouse_filter = Control.MOUSE_FILTER_PASS
	vn_box_host.add_child(_vn_nameplate)
	_vn_nameplate.anchor_left = 0.035; _vn_nameplate.anchor_right = 0.035
	_vn_nameplate.anchor_top = 0.0; _vn_nameplate.anchor_bottom = 0.0
	_vn_nameplate.offset_left = 0; _vn_nameplate.offset_right = 290; _vn_nameplate.offset_top = -24; _vn_nameplate.offset_bottom = 22

	var np_hb := HBoxContainer.new()
	np_hb.mouse_filter = Control.MOUSE_FILTER_PASS
	np_hb.add_theme_constant_override("separation", 10)
	_vn_nameplate.add_child(np_hb)

	_vn_speaker_lbl = Label.new()
	_vn_speaker_lbl.add_theme_font_size_override("font_size", 20)
	_vn_speaker_lbl.add_theme_color_override("font_color", Color(1.0, 0.99, 1.0))
	_vn_speaker_lbl.add_theme_color_override("font_outline_color", Color(0.24, 0.07, 0.26))
	_vn_speaker_lbl.add_theme_constant_override("outline_size", 5)
	np_hb.add_child(_vn_speaker_lbl)

	_vn_role_lbl = Label.new()
	_vn_role_lbl.add_theme_font_size_override("font_size", 12)
	_vn_role_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62))
	np_hb.add_child(_vn_role_lbl)

	# VN Dialogue History Log Modal
	_vn_log_modal = PanelContainer.new()
	_vn_log_modal.visible = false
	_vn_log_modal.add_theme_stylebox_override("panel", _make_box(Color(0.14, 0.08, 0.24, 0.96), Color(1.0, 0.64, 0.88), 18, 3))
	_vn_overlay.add_child(_vn_log_modal)
	_vn_log_modal.set_anchors_preset(Control.PRESET_CENTER)
	_vn_log_modal.offset_left = -360; _vn_log_modal.offset_right = 360; _vn_log_modal.offset_top = -220; _vn_log_modal.offset_bottom = 140
	var lv_log := VBoxContainer.new(); lv_log.add_theme_constant_override("separation", 8); _vn_log_modal.add_child(lv_log)
	var lh := HBoxContainer.new(); lv_log.add_child(lh)
	var lt := Label.new(); lt.text = "✿ 剧情对话记录 (Dialogue Log)"; lt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lt.add_theme_font_size_override("font_size", 16); lt.add_theme_color_override("font_color", Color(1.0, 0.88, 0.50)); lh.add_child(lt)
	var lc := Button.new(); lc.text = "关闭"; lc.custom_minimum_size = Vector2(80, 30)
	_style_compact_pill_button(lc, Color(0.60, 0.22, 0.44), 12)
	lc.pressed.connect(func(): _vn_log_modal.visible = false)
	lh.add_child(lc)
	_vn_log_lbl = RichTextLabel.new()
	_vn_log_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_vn_log_lbl.add_theme_font_size_override("normal_font_size", 15)
	lv_log.add_child(_vn_log_lbl)


var _vn_open_msec: int = 0


func _on_vn_overlay_gui_input(event: InputEvent) -> void:
	if not _vn_overlay.visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if Time.get_ticks_msec() - _vn_open_msec < 120:
			return
		_vn_overlay.accept_event()
		advance_vn()


func start_vn_dialogue(p1_id: String, boss_id: String, ch_title: String, lines: Array) -> void:
	_vn_p1_id = p1_id; _vn_boss_id = boss_id; _vn_lines = lines; _vn_idx = 0
	_vn_history_lines.clear()
	_vn_log_modal.visible = false
	_vn_auto_timer = 0.0
	_vn_open_msec = Time.get_ticks_msec()
	_vn_ch_badge.text = ch_title
	_hud_screen.visible = false
	_vn_p1_sprite.texture = _vn_bust_tex(p1_id, "normal")
	_vn_boss_sprite.texture = _vn_bust_tex(boss_id, "normal")
	_vn_overlay.visible = true
	_show_vn_line()


func is_vn_active() -> bool:
	return _vn_overlay.visible


func get_vn_acting_state() -> Dictionary:
	return {
		"active": _vn_overlay != null and _vn_overlay.visible,
		"side": _vn_active_side,
		"emotion": _vn_active_emo,
		"is_typing": _vn_char_idx < _vn_full_text.length(),
		"line_elapsed": _vn_line_elapsed,
		"text": _vn_full_text,
	}


func _make_vn_clean_button(label_text: String, tip: String, sz: Vector2, is_primary: bool = false) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = sz
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.tooltip_text = tip
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.92) if is_primary else Color(0.88, 0.84, 0.96))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.94, 0.72))
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_outline_color", Color(0.10, 0.04, 0.18, 0.85))
	btn.add_theme_constant_override("outline_size", 1)

	var make_sb := func(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = border
		sb.set_border_width_all(bw)
		sb.set_corner_radius_all(15)
		sb.content_margin_left = 12.0
		sb.content_margin_right = 12.0
		sb.content_margin_top = 3.0
		sb.content_margin_bottom = 3.0
		sb.anti_aliasing = true
		sb.anti_aliasing_size = 1.1
		return sb

	if is_primary:
		btn.add_theme_stylebox_override("normal", make_sb.call(Color(0.42, 0.16, 0.38, 0.92), Color(1.0, 0.84, 0.56, 0.88), 1))
		btn.add_theme_stylebox_override("hover", make_sb.call(Color(0.56, 0.22, 0.48, 0.98), Color(1.0, 0.92, 0.66, 1.0), 2))
		btn.add_theme_stylebox_override("pressed", make_sb.call(Color(0.32, 0.12, 0.30, 0.96), Color(1.0, 0.96, 0.82, 0.95), 1))
	else:
		btn.add_theme_stylebox_override("normal", make_sb.call(Color(0.15, 0.10, 0.26, 0.78), Color(0.74, 0.62, 0.90, 0.46), 1))
		btn.add_theme_stylebox_override("hover", make_sb.call(Color(0.28, 0.17, 0.42, 0.94), Color(1.0, 0.84, 0.64, 0.85), 1))
		btn.add_theme_stylebox_override("pressed", make_sb.call(Color(0.20, 0.12, 0.34, 0.94), Color(1.0, 0.94, 0.78, 0.90), 1))
	btn.add_theme_stylebox_override("focus", make_sb.call(Color(0.30, 0.18, 0.46, 0.92), Color(0.56, 0.92, 1.0, 0.88), 2))
	_attach_spring_tween(btn)
	return btn


func toggle_vn_log() -> void:
	if not _vn_overlay.visible:
		return
	_sfx("ui_click")
	_vn_log_lbl.text = "\n\n".join(_vn_history_lines)
	_vn_log_modal.visible = not _vn_log_modal.visible


func toggle_vn_auto() -> void:
	if not _vn_overlay.visible:
		return
	_sfx("ui_click")
	_vn_auto_mode = not _vn_auto_mode
	_vn_auto_timer = 0.0
	if _vn_auto_btn != null:
		_vn_auto_btn.text = "自动 · 开" if _vn_auto_mode else "自动"
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.38, 0.24, 0.18, 0.90) if _vn_auto_mode else Color(0.15, 0.10, 0.26, 0.78)
		sb.border_color = Color(1.0, 0.86, 0.48, 0.92) if _vn_auto_mode else Color(0.74, 0.62, 0.90, 0.46)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(15)
		sb.content_margin_left = 12.0; sb.content_margin_right = 12.0
		sb.content_margin_top = 3.0; sb.content_margin_bottom = 3.0
		sb.anti_aliasing = true
		_vn_auto_btn.add_theme_stylebox_override("normal", sb)
		_vn_auto_btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.66) if _vn_auto_mode else Color(0.88, 0.84, 0.96))


func skip_vn() -> void:
	if not _vn_overlay.visible:
		return
	_sfx("ui_click")
	_finish_vn()


func step_vn(dt: float) -> void:
	_vn_anim_t += dt
	# Subtle living breathing animation on the Title Logo art + Selected Protagonist Halo!
	if _title_screen != null and _title_screen.visible:
		if _title_logo_tr != null:
			_title_logo_tr.pivot_offset = _title_logo_tr.size * 0.5
			var s := 1.0 + sin(_vn_anim_t * 2.6) * 0.022
			_title_logo_tr.scale = Vector2(s, s)
			_title_logo_tr.position.y = sin(_vn_anim_t * 2.2) * 3.5
		if _title_char_cards.has(_sel_char):
			var glow: Panel = _title_char_cards[_sel_char]["glow"]
			glow.modulate.a = 0.78 + 0.22 * sin(_vn_anim_t * 4.4)

	if not _vn_overlay.visible:
		return
	_vn_line_elapsed += dt
	# Living icon animations on VN pure-image buttons (sakura arrow bounce + auto blossom spin + subtle skip pulse!)
	if _vn_next_icon != null:
		_vn_next_icon.pivot_offset = _vn_next_icon.size * 0.5
		var line_done := (_vn_char_idx >= _vn_full_text.length())
		var amp := 4.5 if line_done else 1.5
		_vn_next_icon.position.x = sin(_vn_anim_t * 5.8) * amp
		var ns := 1.0 + (sin(_vn_anim_t * 5.8) * 0.08 if line_done else 0.02 * sin(_vn_anim_t * 3.5))
		_vn_next_icon.scale = Vector2(ns, ns)
	if _vn_auto_icon != null:
		_vn_auto_icon.pivot_offset = _vn_auto_icon.size * 0.5
		if _vn_auto_mode:
			_vn_auto_icon.rotation = wrapf(_vn_auto_icon.rotation + dt * 2.4, 0.0, TAU)
			var g := 1.08 + 0.14 * sin(_vn_anim_t * 6.0)
			_vn_auto_icon.modulate = Color(g * 1.12, g * 1.02, g * 0.72, 1.0)
		else:
			_vn_auto_icon.rotation = lerpf(_vn_auto_icon.rotation, 0.0, minf(1.0, dt * 8.0))
	if _vn_skip_icon != null:
		_vn_skip_icon.pivot_offset = _vn_skip_icon.size * 0.5
		_vn_skip_icon.rotation = sin(_vn_anim_t * 2.8) * 0.045
	if _vn_log_icon != null:
		_vn_log_icon.pivot_offset = _vn_log_icon.size * 0.5
		_vn_log_icon.rotation = sin(_vn_anim_t * 2.2 + 1.1) * 0.04

	if _vn_log_modal.visible:
		return
	if _vn_char_idx < _vn_full_text.length():
		_vn_type_cd -= dt
		if _vn_type_cd <= 0.0:
			_vn_char_idx += 1
			_vn_text_lbl.text = _vn_full_text.substr(0, _vn_char_idx)
			var ch := _vn_full_text.substr(_vn_char_idx - 1, 1)
			_vn_type_cd = 0.14 if ch in ["，", "。", "！", "？", "…", "—"] else 0.028
			if _vn_char_idx % 3 == 0:
				_sfx("vn_blip")
	elif _vn_auto_mode:
		_vn_auto_timer += dt
		if _vn_auto_timer >= 1.35:
			_vn_auto_timer = 0.0
			advance_vn()


func advance_vn() -> void:
	if not _vn_overlay.visible:
		return
	if _vn_log_modal.visible:
		_vn_log_modal.visible = false
		return
	# First press while typewriter is still typing immediately reveals the full line!
	if _vn_char_idx < _vn_full_text.length():
		_vn_char_idx = _vn_full_text.length()
		_vn_text_lbl.text = _vn_full_text
		return
	_sfx("vn_blip")
	_vn_idx += 1
	if _vn_idx >= _vn_lines.size():
		_finish_vn()
	else:
		_show_vn_line()


func _show_vn_line() -> void:
	if _vn_idx < 0 or _vn_idx >= _vn_lines.size():
		return
	var row: Dictionary = _vn_lines[_vn_idx]
	var side := str(row.get("side", "p1"))
	var active_cid := _vn_p1_id if side == "p1" else _vn_boss_id
	var accent: Color = FighterData.get_char(active_cid)["accent"]
	var txt := str(row.get("text", ""))
	var emo := StoryData.infer_emotion(txt, str(row.get("emotion", "")))
	# Refine nuanced 3D micro-expressions ("surprised" head recoil vs "chin_up" proud/smug tilt!)
	if emo == "normal":
		if "？" in txt or "?" in txt or "什么" in txt or "居然" in txt or "难道" in txt or "止损？" in txt:
			emo = "surprised"
		elif "天真" in txt or "哼" in txt or "区区" in txt or "让我" in txt or "一课" in txt or "教训" in txt:
			emo = "chin_up"
	_vn_active_side = side
	_vn_active_emo = emo
	_vn_line_elapsed = 0.0

	_vn_speaker_lbl.text = str(row.get("name", ""))
	_vn_role_lbl.text = "1P 主角" if side == "p1" else "章节 BOSS"
	_vn_full_text = txt
	_vn_char_idx = 0
	_vn_type_cd = 0.02
	_vn_auto_timer = 0.0
	_vn_text_lbl.text = ""
	_vn_history_lines.append("【%s】%s" % [str(row.get("name", "")), txt])

	var np_st := _make_box(Color(accent.r * 0.85, accent.g * 0.52, accent.b * 0.78, 0.98), Color(1.0, 0.96, 0.98), 14, 3)
	np_st.content_margin_left = 18; np_st.content_margin_right = 18; np_st.content_margin_top = 6; np_st.content_margin_bottom = 6
	_vn_nameplate.add_theme_stylebox_override("panel", np_st)
	# Subtle pop animation on nameplate when speaker switches
	_vn_nameplate.scale = Vector2(0.92, 0.92)
	var tw_np := create_tween()
	tw_np.tween_property(_vn_nameplate, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _finish_vn() -> void:
	_vn_overlay.visible = false
	_vn_log_modal.visible = false
	var vp := get_viewport()
	if vp != null:
		vp.gui_release_focus()
	dialogue_finished_signal.emit()


# =============================================================================
# 5. BATTLE HUD (Trailing Red HP + Guard Bar + BO3 Orbs + Training Telemetry)
# =============================================================================
func _build_hp_gauge(is_p2: bool) -> Dictionary:
	# Exact 660x104 rebuilt native aspect ratio (6.3462:1) so the 1:1 round sakura bow & wings NEVER stretch!
	var arc := AspectRatioContainer.new()
	arc.ratio = 660.0 / 104.0
	arc.stretch_mode = AspectRatioContainer.STRETCH_FIT
	arc.alignment_horizontal = AspectRatioContainer.ALIGNMENT_END if is_p2 else AspectRatioContainer.ALIGNMENT_BEGIN
	arc.custom_minimum_size = Vector2(0, 68)
	arc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arc.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var fr := TextureRect.new()
	fr.texture = _ui_tex("hud_hp_bar_frame")
	fr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fr.stretch_mode = TextureRect.STRETCH_SCALE
	fr.flip_h = is_p2
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arc.add_child(fr)

	# Inner fill slot sits ON TOP of the opaque dark-purple recessed trough (exact measured bounds on 660x104!)
	var slot := Control.new()
	slot.clip_contents = true
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fr.add_child(slot)
	slot.anchor_left = 0.0591
	slot.anchor_right = 0.9394
	slot.anchor_top = 0.4712
	slot.anchor_bottom = 0.6827
	slot.offset_left = 2; slot.offset_right = -2; slot.offset_top = 1; slot.offset_bottom = -1

	var track := Panel.new()
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_theme_stylebox_override("panel", _make_bar_style(Color(0.08, 0.04, 0.14, 0.96), 6, Color(0.24, 0.12, 0.34, 0.9), 1))
	slot.add_child(track)
	track.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var trail := Panel.new()
	trail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trail.add_theme_stylebox_override("panel", _make_bar_style(Color(1.0, 0.20, 0.36, 0.95), 6))
	slot.add_child(trail)
	trail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var gray := Panel.new()
	gray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gray.add_theme_stylebox_override("panel", _make_bar_style(Color(1.0, 0.93, 0.66, 0.92), 6))
	slot.add_child(gray)
	gray.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var fill := Panel.new()
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base_col := Color(1.0, 0.38, 0.64, 1.0) if is_p2 else Color(0.22, 0.92, 0.64, 1.0)
	fill.add_theme_stylebox_override("panel", _make_bar_style(base_col, 6))
	slot.add_child(fill)
	fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var gloss := ColorRect.new()
	gloss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gloss.color = Color(1.0, 1.0, 1.0, 0.34)
	fill.add_child(gloss)
	gloss.anchor_left = 0.0; gloss.anchor_right = 1.0; gloss.anchor_top = 0.0; gloss.anchor_bottom = 0.42
	gloss.offset_left = 2; gloss.offset_right = -2; gloss.offset_top = 1; gloss.offset_bottom = 0

	# Crisp 25% / 50% / 75% percentage guide ticks so remaining HP is readable at a single glance!
	for frac in [0.25, 0.50, 0.75]:
		var tk := ColorRect.new()
		tk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var is_half := is_equal_approx(frac, 0.50)
		tk.color = Color(0.10, 0.03, 0.16, 0.72) if is_half else Color(0.10, 0.03, 0.16, 0.46)
		slot.add_child(tk)
		tk.anchor_left = frac; tk.anchor_right = frac; tk.anchor_top = 0.0; tk.anchor_bottom = 1.0
		tk.offset_left = -1 if is_half else 0
		tk.offset_right = 1

	var pct := Label.new()
	pct.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pct.text = "100%"
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pct.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pct.add_theme_font_size_override("font_size", 11)
	pct.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	pct.add_theme_color_override("font_outline_color", Color(0.14, 0.04, 0.18))
	pct.add_theme_constant_override("outline_size", 4)
	slot.add_child(pct)
	pct.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	return {"root": arc, "trail": trail, "gray": gray, "fill": fill, "gloss": gloss, "pct": pct}


func _build_super_gauge(is_p2: bool) -> Dictionary:
	# Exact 520x104 rebuilt native aspect ratio (5.0000:1) so the circular sakura medallion stays 100% ROUND!
	var arc := AspectRatioContainer.new()
	arc.ratio = 520.0 / 104.0
	arc.stretch_mode = AspectRatioContainer.STRETCH_FIT
	arc.alignment_horizontal = AspectRatioContainer.ALIGNMENT_END if is_p2 else AspectRatioContainer.ALIGNMENT_BEGIN
	arc.custom_minimum_size = Vector2(360, 72)
	arc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arc.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var fr := TextureRect.new()
	fr.texture = _ui_tex("hud_super_bar_frame")
	fr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fr.stretch_mode = TextureRect.STRETCH_SCALE
	fr.flip_h = is_p2
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arc.add_child(fr)

	# Inner trough anchors (exact measured bounds on rebuilt 520x104 hud_super_bar_frame.png, mirrored for P2!)
	var slot := Control.new()
	slot.clip_contents = true
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fr.add_child(slot)
	slot.anchor_left = (1.0 - 0.9481) if is_p2 else 0.1712
	slot.anchor_right = (1.0 - 0.1712) if is_p2 else 0.9481
	slot.anchor_top = 0.3558
	slot.anchor_bottom = 0.6442
	slot.offset_left = 2; slot.offset_right = -2; slot.offset_top = 1; slot.offset_bottom = -1

	var track := Panel.new()
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_theme_stylebox_override("panel", _make_bar_style(Color(0.08, 0.03, 0.15, 0.96), 7, Color(0.28, 0.12, 0.38, 0.9), 1))
	slot.add_child(track)
	track.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var fill := Panel.new()
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base_col := Color(0.26, 0.86, 1.0, 1.0) if is_p2 else Color(1.0, 0.42, 0.78, 1.0)
	fill.add_theme_stylebox_override("panel", _make_bar_style(base_col, 7))
	slot.add_child(fill)
	fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var gloss := ColorRect.new()
	gloss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gloss.color = Color(1.0, 1.0, 1.0, 0.38)
	fill.add_child(gloss)
	gloss.anchor_left = 0.0; gloss.anchor_right = 1.0; gloss.anchor_top = 0.0; gloss.anchor_bottom = 0.44
	gloss.offset_left = 2; gloss.offset_right = -2; gloss.offset_top = 1; gloss.offset_bottom = 0

	# Threshold marker: 150 (极奥义就绪 50% gold!)
	for pair in [[0.50, true]]:
		var raw_f := float(pair[0])
		var frac := (1.0 - raw_f) if is_p2 else raw_f
		var is_super_line := bool(pair[1])
		var tk := ColorRect.new()
		tk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tk.color = Color(1.0, 0.94, 0.38, 0.92) if is_super_line else Color(0.10, 0.03, 0.16, 0.65)
		slot.add_child(tk)
		tk.anchor_left = frac; tk.anchor_right = frac; tk.anchor_top = 0.0; tk.anchor_bottom = 1.0
		tk.offset_left = -1; tk.offset_right = 1

	var pct := Label.new()
	pct.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pct.text = "100%"
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pct.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pct.add_theme_font_size_override("font_size", 11)
	pct.add_theme_color_override("font_color", Color(1.0, 0.99, 0.94))
	pct.add_theme_color_override("font_outline_color", Color(0.14, 0.04, 0.18))
	pct.add_theme_constant_override("outline_size", 4)
	slot.add_child(pct)
	pct.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	return {"root": arc, "fill": fill, "gloss": gloss, "pct": pct}


func _build_battle_hud() -> void:
	_hud_screen = Control.new()
	_hud_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_hud_screen)
	_hud_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var top_bar := HBoxContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_theme_constant_override("separation", 8)
	_hud_screen.add_child(top_bar)
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 14; top_bar.offset_right = -14; top_bar.offset_top = 6; top_bar.offset_bottom = 128

	_p1_portrait = _make_hud_portrait()
	top_bar.add_child(_p1_portrait.get_parent())

	var p1_col := VBoxContainer.new()
	p1_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p1_col.add_theme_constant_override("separation", 1)
	top_bar.add_child(p1_col)

	var p1_hdr := HBoxContainer.new()
	_p1_name = Label.new()
	_p1_name.add_theme_font_size_override("font_size", 15)
	_p1_name.add_theme_color_override("font_color", Color(1.0, 0.98, 1.0))
	_p1_name.add_theme_color_override("font_outline_color", Color(0.20, 0.05, 0.24))
	_p1_name.add_theme_constant_override("outline_size", 5)
	p1_hdr.add_child(_p1_name)
	_p1_rounds_lbl = Label.new()
	_p1_rounds_lbl.add_theme_font_size_override("font_size", 15)
	_p1_rounds_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.28))
	_p1_rounds_lbl.add_theme_color_override("font_outline_color", Color(0.20, 0.05, 0.24))
	_p1_rounds_lbl.add_theme_constant_override("outline_size", 4)
	p1_hdr.add_child(_p1_rounds_lbl)
	var sp1 := Control.new(); sp1.size_flags_horizontal = Control.SIZE_EXPAND_FILL; p1_hdr.add_child(sp1)
	_chapter_hud_lbl = Label.new()
	_chapter_hud_lbl.add_theme_font_size_override("font_size", 12)
	_chapter_hud_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.50))
	_chapter_hud_lbl.add_theme_color_override("font_outline_color", Color(0.18, 0.05, 0.22))
	_chapter_hud_lbl.add_theme_constant_override("outline_size", 4)
	p1_hdr.add_child(_chapter_hud_lbl)
	p1_col.add_child(p1_hdr)

	# P1 HP Bar (Exact AspectRatioContainer + Glossy Multi-Layer Fill ON TOP of Dark Recessed Trough!)
	var p1_g := _build_hp_gauge(false)
	p1_col.add_child(p1_g["root"])
	_p1_trail_fill = p1_g["trail"]
	_p1_gray_fill = p1_g["gray"]
	_p1_hp_fill = p1_g["fill"]
	_p1_hp_gloss = p1_g["gloss"]
	_p1_hp_pct_lbl = p1_g["pct"]

	_p1_hp_text = Label.new()
	_p1_hp_text.add_theme_font_size_override("font_size", 12)
	_p1_hp_text.add_theme_color_override("font_color", Color(1.0, 0.98, 0.88))
	_p1_hp_text.add_theme_color_override("font_outline_color", Color(0.16, 0.04, 0.20))
	_p1_hp_text.add_theme_constant_override("outline_size", 3)
	var p1_sub_pill := PanelContainer.new()
	p1_sub_pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p1_sub_pill.add_theme_stylebox_override("panel", _make_hud_pill())
	p1_col.add_child(p1_sub_pill)
	var p1_sub := HBoxContainer.new()
	p1_sub.add_theme_constant_override("separation", 8)
	p1_sub_pill.add_child(p1_sub)
	var p1_g_bg := Panel.new(); p1_g_bg.custom_minimum_size = Vector2(96, 10); p1_g_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p1_g_bg.add_theme_stylebox_override("panel", _make_bar_style(Color(0.10, 0.05, 0.18, 0.96), 5, Color(0.42, 0.88, 1.0, 0.55), 1))
	p1_sub.add_child(p1_g_bg)
	_p1_guard_fill = Panel.new(); _p1_guard_fill.add_theme_stylebox_override("panel", _make_bar_style(Color(0.34, 0.94, 1.0), 4))
	p1_g_bg.add_child(_p1_guard_fill); _p1_guard_fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_p1_guard_fill.offset_left = 1; _p1_guard_fill.offset_right = -1; _p1_guard_fill.offset_top = 1; _p1_guard_fill.offset_bottom = -1
	p1_sub.add_child(_p1_hp_text)
	_p1_passive = Label.new(); _p1_passive.add_theme_font_size_override("font_size", 12); _p1_passive.add_theme_color_override("font_color", Color(1.0, 0.82, 0.96)); p1_sub.add_child(_p1_passive)

	# Center Sakura Round Timer (`hud_timer_frame` — exact 1:1 square + 1:1 anime sprite numerals!)
	var tbox := Control.new(); tbox.custom_minimum_size = Vector2(94, 94); tbox.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; top_bar.add_child(tbox)
	var t_bg := TextureRect.new(); t_bg.texture = _ui_tex("hud_timer_frame"); t_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tbox.add_child(t_bg); t_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_timer_sprites_row = HBoxContainer.new()
	_timer_sprites_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_sprites_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_timer_sprites_row.add_theme_constant_override("separation", -4)
	tbox.add_child(_timer_sprites_row)
	_timer_sprites_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_timer_lbl = Label.new(); _timer_lbl.visible = false; _timer_lbl.text = "99"; _timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _timer_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_timer_lbl.add_theme_font_override("font", _display_font)
	_timer_lbl.add_theme_font_size_override("font_size", 32); _timer_lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92))
	_timer_lbl.add_theme_color_override("font_outline_color", Color(0.34, 0.08, 0.30)); _timer_lbl.add_theme_constant_override("outline_size", 7)
	tbox.add_child(_timer_lbl); _timer_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# P2 / BOSS Column
	var boss_col := VBoxContainer.new()
	boss_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_col.add_theme_constant_override("separation", 1)
	top_bar.add_child(boss_col)

	var b_hdr := HBoxContainer.new()
	_boss_title_lbl = Label.new(); _boss_title_lbl.add_theme_font_size_override("font_size", 12); _boss_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.62, 0.78))
	_boss_title_lbl.add_theme_color_override("font_outline_color", Color(0.18, 0.05, 0.22)); _boss_title_lbl.add_theme_constant_override("outline_size", 4); b_hdr.add_child(_boss_title_lbl)
	var sp2 := Control.new(); sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b_hdr.add_child(sp2)
	_p2_rounds_lbl = Label.new(); _p2_rounds_lbl.add_theme_font_size_override("font_size", 15); _p2_rounds_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.28))
	_p2_rounds_lbl.add_theme_color_override("font_outline_color", Color(0.20, 0.05, 0.24)); _p2_rounds_lbl.add_theme_constant_override("outline_size", 4); b_hdr.add_child(_p2_rounds_lbl)
	_boss_name = Label.new(); _boss_name.add_theme_font_size_override("font_size", 15); _boss_name.add_theme_color_override("font_color", Color(1.0, 0.98, 1.0))
	_boss_name.add_theme_color_override("font_outline_color", Color(0.20, 0.05, 0.24)); _boss_name.add_theme_constant_override("outline_size", 5); b_hdr.add_child(_boss_name)
	boss_col.add_child(b_hdr)

	var b_g := _build_hp_gauge(true)
	boss_col.add_child(b_g["root"])
	_boss_trail_fill = b_g["trail"]
	_boss_gray_fill = b_g["gray"]
	_boss_hp_fill = b_g["fill"]
	_boss_hp_gloss = b_g["gloss"]
	_boss_hp_pct_lbl = b_g["pct"]

	_boss_hp_text = Label.new()
	_boss_hp_text.add_theme_font_size_override("font_size", 12); _boss_hp_text.add_theme_color_override("font_color", Color(1.0, 0.98, 0.88))
	_boss_hp_text.add_theme_color_override("font_outline_color", Color(0.16, 0.04, 0.20)); _boss_hp_text.add_theme_constant_override("outline_size", 3)

	var b_sub_pill := PanelContainer.new()
	b_sub_pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	b_sub_pill.add_theme_stylebox_override("panel", _make_hud_pill(Color(0.08, 0.04, 0.15, 0.78), Color(0.48, 0.92, 1.0, 0.42)))
	boss_col.add_child(b_sub_pill)
	var b_sub := HBoxContainer.new(); b_sub.alignment = BoxContainer.ALIGNMENT_END; b_sub.add_theme_constant_override("separation", 8); b_sub_pill.add_child(b_sub)
	_boss_passive = Label.new(); _boss_passive.add_theme_font_size_override("font_size", 12); _boss_passive.add_theme_color_override("font_color", Color(0.84, 0.94, 1.0)); b_sub.add_child(_boss_passive)
	b_sub.add_child(_boss_hp_text)
	var b_g_bg := Panel.new(); b_g_bg.custom_minimum_size = Vector2(96, 10); b_g_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b_g_bg.add_theme_stylebox_override("panel", _make_bar_style(Color(0.10, 0.05, 0.18, 0.96), 5, Color(0.42, 0.88, 1.0, 0.55), 1))
	b_sub.add_child(b_g_bg)
	_boss_guard_fill = Panel.new(); _boss_guard_fill.add_theme_stylebox_override("panel", _make_bar_style(Color(0.34, 0.94, 1.0), 4))
	b_g_bg.add_child(_boss_guard_fill); _boss_guard_fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_boss_guard_fill.offset_left = 1; _boss_guard_fill.offset_right = -1; _boss_guard_fill.offset_top = 1; _boss_guard_fill.offset_bottom = -1

	_boss_portrait = _make_hud_portrait(); _boss_portrait.flip_h = true; top_bar.add_child(_boss_portrait.get_parent())

	# Training Telemetry Overlay (added BEFORE combat callouts/combos so combat feedback ALWAYS stays above!)
	training_panel = TrainingPanelCls.new()
	training_panel.dummy_mode_changed.connect(func(idx: int): training_dummy_mode_changed.emit(idx))
	training_panel.reset_positions_requested.connect(func(): training_reset_requested.emit())
	_hud_screen.add_child(training_panel)

	# AAA Sprite-Driven Animated Combo Counters (1:1 aspect-locked anime digits + HITS! emblem + damage tier pill!)
	var p1_c := _build_combo_widget(false)
	_p1_combo_box = p1_c["box"]
	_p1_combo_digits = p1_c["digits"]
	_p1_combo_dmg_lbl = p1_c["dmg"]
	_hud_screen.add_child(_p1_combo_box)
	_p1_combo_box.anchor_left = 0.0; _p1_combo_box.anchor_right = 0.0; _p1_combo_box.anchor_top = 0.0; _p1_combo_box.anchor_bottom = 0.0
	_p1_combo_box.offset_left = 22.0; _p1_combo_box.offset_right = 340.0; _p1_combo_box.offset_top = 136.0; _p1_combo_box.offset_bottom = 226.0

	var p2_c := _build_combo_widget(true)
	_p2_combo_box = p2_c["box"]
	_p2_combo_digits = p2_c["digits"]
	_p2_combo_dmg_lbl = p2_c["dmg"]
	_hud_screen.add_child(_p2_combo_box)
	_p2_combo_box.anchor_left = 1.0; _p2_combo_box.anchor_right = 1.0; _p2_combo_box.anchor_top = 0.0; _p2_combo_box.anchor_bottom = 0.0
	_p2_combo_box.offset_left = -340.0; _p2_combo_box.offset_right = -22.0; _p2_combo_box.offset_top = 136.0; _p2_combo_box.offset_bottom = 226.0

	# Side-Edge Fighting-Game Callout Feed (COUNTER! / JUST GUARD! / JUST DODGE! / SLAM! / WALL BREAK! / THROW TECH!)
	_p1_callout_host = VBoxContainer.new()
	_p1_callout_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p1_callout_host.add_theme_constant_override("separation", 4)
	_p1_callout_host.visible = false
	_hud_screen.add_child(_p1_callout_host)
	_p1_callout_host.anchor_left = 0.0; _p1_callout_host.anchor_right = 0.0; _p1_callout_host.anchor_top = 0.0; _p1_callout_host.anchor_bottom = 0.0
	_p1_callout_host.offset_left = 22.0; _p1_callout_host.offset_right = 340.0; _p1_callout_host.offset_top = 226.0; _p1_callout_host.offset_bottom = 310.0

	_p2_callout_host = VBoxContainer.new()
	_p2_callout_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p2_callout_host.add_theme_constant_override("separation", 4)
	_p2_callout_host.visible = false
	_hud_screen.add_child(_p2_callout_host)
	_p2_callout_host.anchor_left = 1.0; _p2_callout_host.anchor_right = 1.0; _p2_callout_host.anchor_top = 0.0; _p2_callout_host.anchor_bottom = 0.0
	_p2_callout_host.offset_left = -340.0; _p2_callout_host.offset_right = -22.0; _p2_callout_host.offset_top = 226.0; _p2_callout_host.offset_bottom = 310.0

	# Special Skill / Nanpin Cancel Speedline Cast Ribbons (docked cleanly at screen edges!)
	var sr1 := _build_skill_cast_ribbon(false)
	_p1_skill_ribbon = sr1["root"]; _p1_skill_tag = sr1["tag"]; _p1_skill_name = sr1["name"]
	_hud_screen.add_child(_p1_skill_ribbon)
	_p1_skill_ribbon.anchor_left = 0.0; _p1_skill_ribbon.anchor_right = 0.0; _p1_skill_ribbon.anchor_top = 0.0; _p1_skill_ribbon.anchor_bottom = 0.0
	_p1_skill_ribbon.offset_left = 18.0; _p1_skill_ribbon.offset_right = 308.0; _p1_skill_ribbon.offset_top = 314.0; _p1_skill_ribbon.offset_bottom = 374.0

	var sr2 := _build_skill_cast_ribbon(true)
	_p2_skill_ribbon = sr2["root"]; _p2_skill_tag = sr2["tag"]; _p2_skill_name = sr2["name"]
	_hud_screen.add_child(_p2_skill_ribbon)
	_p2_skill_ribbon.anchor_left = 1.0; _p2_skill_ribbon.anchor_right = 1.0; _p2_skill_ribbon.anchor_top = 0.0; _p2_skill_ribbon.anchor_bottom = 0.0
	_p2_skill_ribbon.offset_left = -308.0; _p2_skill_ribbon.offset_right = -18.0; _p2_skill_ribbon.offset_top = 314.0; _p2_skill_ribbon.offset_bottom = 374.0

	# Bottom Super Gauges (Exact 6.19:1 AspectRatioContainer + Glowing Segmented Fill ON TOP) & Controls Strip
	var bot_hud := VBoxContainer.new(); bot_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; bot_hud.add_theme_constant_override("separation", 2)
	_hud_screen.add_child(bot_hud); bot_hud.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_hud.offset_left = 18; bot_hud.offset_right = -18; bot_hud.offset_top = -132; bot_hud.offset_bottom = -6

	var meter_lbl_row := HBoxContainer.new(); meter_lbl_row.add_theme_constant_override("separation", 24); bot_hud.add_child(meter_lbl_row)
	var m1_pill := PanelContainer.new(); m1_pill.add_theme_stylebox_override("panel", _make_hud_pill())
	meter_lbl_row.add_child(m1_pill)
	_p1_meter_lbl = Label.new(); _p1_meter_lbl.add_theme_font_size_override("font_size", 12)
	_p1_meter_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.80))
	_p1_meter_lbl.add_theme_color_override("font_outline_color", Color(0.18, 0.05, 0.22)); _p1_meter_lbl.add_theme_constant_override("outline_size", 3); m1_pill.add_child(_p1_meter_lbl)

	var m_sp := Control.new(); m_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; meter_lbl_row.add_child(m_sp)

	var m2_pill := PanelContainer.new(); m2_pill.add_theme_stylebox_override("panel", _make_hud_pill(Color(0.08, 0.04, 0.15, 0.78), Color(0.48, 0.92, 1.0, 0.42)))
	meter_lbl_row.add_child(m2_pill)
	_boss_meter_lbl = Label.new(); _boss_meter_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; _boss_meter_lbl.add_theme_font_size_override("font_size", 12)
	_boss_meter_lbl.add_theme_color_override("font_color", Color(0.76, 0.96, 1.0))
	_boss_meter_lbl.add_theme_color_override("font_outline_color", Color(0.18, 0.05, 0.22)); _boss_meter_lbl.add_theme_constant_override("outline_size", 3); m2_pill.add_child(_boss_meter_lbl)

	var meter_row := HBoxContainer.new(); meter_row.add_theme_constant_override("separation", 28); bot_hud.add_child(meter_row)

	var m1_g := _build_super_gauge(false)
	meter_row.add_child(m1_g["root"])
	_p1_meter_fill = m1_g["fill"]
	_p1_meter_gloss = m1_g["gloss"]
	_p1_meter_pct_lbl = m1_g["pct"]

	var m2_g := _build_super_gauge(true)
	meter_row.add_child(m2_g["root"])
	_boss_meter_fill = m2_g["fill"]
	_boss_meter_gloss = m2_g["gloss"]
	_boss_meter_pct_lbl = m2_g["pct"]

	var strip_p := PanelContainer.new()
	strip_p.add_theme_stylebox_override("panel", _make_box(Color(0.16, 0.09, 0.24, 0.86), Color(1.0, 0.58, 0.84, 0.72), 10, 2))
	bot_hud.add_child(strip_p)
	_hud_controls_lbl = Label.new()
	_hud_controls_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_controls_lbl.add_theme_font_size_override("font_size", 12)
	_hud_controls_lbl.add_theme_color_override("font_color", Color(0.98, 0.95, 1.0))
	strip_p.add_child(_hud_controls_lbl)

	# Kurumi BPM >= 140 Crimson Heartbeat Screen-Edge Vignette
	_bpm_vignette = Control.new()
	_bpm_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bpm_vignette.visible = false
	_hud_screen.add_child(_bpm_vignette)
	_bpm_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v_panel := Panel.new()
	v_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v_st := StyleBoxFlat.new()
	v_st.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	v_st.border_color = Color(1.0, 0.14, 0.34, 0.85)
	v_st.border_width_left = 14; v_st.border_width_right = 14
	v_st.border_width_top = 14; v_st.border_width_bottom = 14
	v_panel.add_theme_stylebox_override("panel", v_st)
	_bpm_vignette.add_child(v_panel)
	v_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _sync_combat_overlay_margins() -> void:
	if _p1_combo_box == null or training_panel == null:
		return
	var tr_vis := training_panel.visible
	var l_x := 224.0 if tr_vis else 22.0
	var r_x := -296.0 if tr_vis else -22.0
	_p1_combo_box.offset_left = l_x; _p1_combo_box.offset_right = l_x + 318.0
	_p2_combo_box.offset_left = r_x - 318.0; _p2_combo_box.offset_right = r_x
	_p1_callout_host.offset_left = l_x; _p1_callout_host.offset_right = l_x + 318.0
	_p2_callout_host.offset_left = r_x - 318.0; _p2_callout_host.offset_right = r_x
	_p1_skill_ribbon.offset_left = l_x; _p1_skill_ribbon.offset_right = l_x + 290.0
	_p2_skill_ribbon.offset_left = r_x - 290.0; _p2_skill_ribbon.offset_right = r_x


func _make_hud_portrait() -> TextureRect:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(96, 96)
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	frame.add_theme_stylebox_override("panel", _ui_panel_sb("hud_portrait_frame", 14.0, 18.0))
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(tr)
	return tr


func _build_combo_widget(is_p2: bool) -> Dictionary:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 3)
	box.visible = false

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_END if is_p2 else BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation", 4)
	box.add_child(row)

	var digits := HBoxContainer.new()
	digits.mouse_filter = Control.MOUSE_FILTER_IGNORE
	digits.add_theme_constant_override("separation", -5)
	row.add_child(digits)

	var hits_tex := _combat_tex("txt_hits")
	if hits_tex != null:
		var htr := _make_aspect_sprite(hits_tex, 38.0, Color(0.82, 0.96, 1.0) if is_p2 else Color.WHITE)
		htr.size_flags_vertical = Control.SIZE_SHRINK_END
		row.add_child(htr)

	var dmg_pill := PanelContainer.new()
	dmg_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dmg_pill.size_flags_horizontal = Control.SIZE_SHRINK_END if is_p2 else Control.SIZE_SHRINK_BEGIN
	dmg_pill.add_theme_stylebox_override("panel", _make_hud_pill(Color(0.14, 0.05, 0.24, 0.90), Color(0.42, 0.92, 1.0, 0.88) if is_p2 else Color(1.0, 0.82, 0.34, 0.94)))
	box.add_child(dmg_pill)

	var dmg_lbl := Label.new()
	dmg_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dmg_lbl.add_theme_font_override("font", _display_font)
	dmg_lbl.add_theme_font_size_override("font_size", 13)
	dmg_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72) if not is_p2 else Color(0.76, 0.98, 1.0))
	dmg_lbl.add_theme_color_override("font_outline_color", Color(0.22, 0.04, 0.24))
	dmg_lbl.add_theme_constant_override("outline_size", 4)
	dmg_pill.add_child(dmg_lbl)

	return {"box": box, "digits": digits, "dmg": dmg_lbl}


func _build_skill_cast_ribbon(is_p2: bool) -> Dictionary:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.visible = false

	var bg := ColorRect.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = SPEEDLINE_SHADER
	mat.set_shader_parameter("bg_top", Color(0.14, 0.08, 0.34, 0.92) if is_p2 else Color(0.32, 0.06, 0.28, 0.92))
	mat.set_shader_parameter("bg_bot", Color(0.24, 0.14, 0.48, 0.92) if is_p2 else Color(0.56, 0.12, 0.38, 0.92))
	mat.set_shader_parameter("streak_color", Color(0.42, 0.92, 1.0, 0.72) if is_p2 else Color(1.0, 0.72, 0.90, 0.75))
	mat.set_shader_parameter("speed", 6.4)
	bg.material = mat
	root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bdr := Panel.new()
	bdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bdr.add_theme_stylebox_override("panel", _make_bar_style(Color(0, 0, 0, 0), 8, Color(0.46, 0.94, 1.0, 0.95) if is_p2 else Color(1.0, 0.86, 0.38, 0.96), 2))
	root.add_child(bdr)
	bdr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 0)
	root.add_child(vb)
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 12; vb.offset_right = -12; vb.offset_top = 4; vb.offset_bottom = -4

	var tag := Label.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if is_p2 else HORIZONTAL_ALIGNMENT_LEFT
	tag.add_theme_font_override("font", _display_font)
	tag.add_theme_font_size_override("font_size", 11)
	tag.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42))
	tag.add_theme_color_override("font_outline_color", Color(0.18, 0.04, 0.22))
	tag.add_theme_constant_override("outline_size", 3)
	vb.add_child(tag)

	var nm := Label.new()
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if is_p2 else HORIZONTAL_ALIGNMENT_LEFT
	nm.add_theme_font_override("font", _display_font)
	nm.add_theme_font_size_override("font_size", 19)
	nm.add_theme_color_override("font_color", Color(1.0, 0.99, 1.0))
	nm.add_theme_color_override("font_outline_color", Color(0.46, 0.06, 0.32) if not is_p2 else Color(0.10, 0.16, 0.48))
	nm.add_theme_constant_override("outline_size", 6)
	vb.add_child(nm)

	return {"root": root, "tag": tag, "name": nm}


func show_combat_callout(callout_id: String, is_p1: bool, sub_text: String = "") -> void:
	if _p1_callout_host == null or _p2_callout_host == null:
		return
	var host: VBoxContainer = _p1_callout_host if is_p1 else _p2_callout_host
	for c in host.get_children():
		c.queue_free()

	var tex := _combat_tex("callout_" + callout_id)
	if tex != null:
		var tr := _make_aspect_sprite(tex, 50.0)
		tr.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if is_p1 else Control.SIZE_SHRINK_END
		host.add_child(tr)
	else:
		var fb := Label.new()
		fb.text = callout_id.to_upper()
		fb.add_theme_font_override("font", _display_font)
		fb.add_theme_font_size_override("font_size", 26)
		fb.add_theme_color_override("font_color", Color(1.0, 0.88, 0.28))
		fb.add_theme_color_override("font_outline_color", Color(0.24, 0.04, 0.28))
		fb.add_theme_constant_override("outline_size", 6)
		host.add_child(fb)

	if sub_text != "":
		var pill := PanelContainer.new()
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if is_p1 else Control.SIZE_SHRINK_END
		pill.add_theme_stylebox_override("panel", _make_hud_pill(Color(0.14, 0.05, 0.24, 0.90), Color(1.0, 0.72, 0.90, 0.92)))
		var sl := Label.new()
		sl.text = sub_text
		sl.add_theme_font_override("font", _display_font)
		sl.add_theme_font_size_override("font_size", 13)
		sl.add_theme_color_override("font_color", Color(1.0, 0.97, 0.86))
		sl.add_theme_color_override("font_outline_color", Color(0.18, 0.04, 0.22))
		sl.add_theme_constant_override("outline_size", 3)
		pill.add_child(sl)
		host.add_child(pill)

	host.visible = true
	host.modulate = Color(1.18, 1.18, 1.18, 1.0)
	host.pivot_offset = Vector2(0.0 if is_p1 else 300.0, 32.0)
	host.scale = Vector2(1.36, 1.36)
	var tw := create_tween()
	tw.tween_property(host, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(host, "modulate", Color.WHITE, 0.18)
	if is_p1:
		_p1_callout_timer = 1.05
	else:
		_p2_callout_timer = 1.05


func show_skill_cast(skill_name: String, is_p1: bool, is_nanpin: bool = false) -> void:
	var rib := _p1_skill_ribbon if is_p1 else _p2_skill_ribbon
	var tag := _p1_skill_tag if is_p1 else _p2_skill_tag
	var nm := _p1_skill_name if is_p1 else _p2_skill_name
	if rib == null:
		return
	tag.text = "⚡ NANPIN CANCEL · 摊平取消" if is_nanpin else "✦ SPECIAL SKILL · 必杀技发动"
	nm.text = skill_name
	rib.visible = true
	rib.modulate = Color(1.2, 1.16, 1.12, 1.0)
	rib.pivot_offset = Vector2(0.0 if is_p1 else 290.0, 30.0)
	rib.scale = Vector2(1.22, 0.88)
	var tw := create_tween()
	tw.tween_property(rib, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(rib, "modulate", Color.WHITE, 0.18)
	if is_p1:
		_p1_skill_timer = 0.92
	else:
		_p2_skill_timer = 0.92


# =============================================================================
# 6. ANIME SUPER CUT-IN, BANNER & FLOATING DAMAGE POPUPS
# =============================================================================
func _build_cutin_layer() -> void:
	_cutin_layer = Control.new()
	_cutin_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_layer.visible = false
	_ui_root.add_child(_cutin_layer)
	_cutin_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Cinema Letterbox Bars (Top & Bottom sleek obsidian frame -> instant anime movie feel!)
	_cutin_bar_top = ColorRect.new()
	_cutin_bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_bar_top.color = Color(0.03, 0.01, 0.06, 0.94)
	_cutin_layer.add_child(_cutin_bar_top)
	_cutin_bar_top.anchor_left = 0.0; _cutin_bar_top.anchor_right = 1.0
	_cutin_bar_top.anchor_top = 0.0; _cutin_bar_top.anchor_bottom = 0.0
	_cutin_bar_top.offset_top = 0.0; _cutin_bar_top.offset_bottom = 68.0

	_cutin_bar_bot = ColorRect.new()
	_cutin_bar_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_bar_bot.color = Color(0.03, 0.01, 0.06, 0.94)
	_cutin_layer.add_child(_cutin_bar_bot)
	_cutin_bar_bot.anchor_left = 0.0; _cutin_bar_bot.anchor_right = 1.0
	_cutin_bar_bot.anchor_top = 1.0; _cutin_bar_bot.anchor_bottom = 1.0
	_cutin_bar_bot.offset_top = -68.0; _cutin_bar_bot.offset_bottom = 0.0

	_cutin_band = ColorRect.new()
	_cutin_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_band.clip_contents = true
	_cutin_band.color = Color(0.18, 0.06, 0.28, 0.95)
	_cutin_band_mat = ShaderMaterial.new()
	_cutin_band_mat.shader = SPEEDLINE_SHADER
	_cutin_band_mat.set_shader_parameter("speed", 9.6)
	_cutin_band_mat.set_shader_parameter("density", 56.0)
	_cutin_band.material = _cutin_band_mat
	_cutin_layer.add_child(_cutin_band)
	_cutin_band.anchor_left = 0.0; _cutin_band.anchor_right = 1.0
	_cutin_band.anchor_top = 0.5; _cutin_band.anchor_bottom = 0.5
	_cutin_band.offset_left = 0.0; _cutin_band.offset_right = 0.0
	_cutin_band.offset_top = -148.0; _cutin_band.offset_bottom = 148.0

	_cutin_trim_t = ColorRect.new(); _cutin_trim_t.mouse_filter = Control.MOUSE_FILTER_IGNORE; _cutin_trim_t.color = Color(1.0, 0.90, 0.36); _cutin_band.add_child(_cutin_trim_t)
	_cutin_trim_t.anchor_left = 0.0; _cutin_trim_t.anchor_right = 1.0; _cutin_trim_t.anchor_top = 0.0; _cutin_trim_t.anchor_bottom = 0.0
	_cutin_trim_t.offset_left = 0.0; _cutin_trim_t.offset_right = 0.0; _cutin_trim_t.offset_top = 0.0; _cutin_trim_t.offset_bottom = 8.0
	_cutin_trim_b = ColorRect.new(); _cutin_trim_b.mouse_filter = Control.MOUSE_FILTER_IGNORE; _cutin_trim_b.color = Color(1.0, 0.46, 0.80); _cutin_band.add_child(_cutin_trim_b)
	_cutin_trim_b.anchor_left = 0.0; _cutin_trim_b.anchor_right = 1.0; _cutin_trim_b.anchor_top = 1.0; _cutin_trim_b.anchor_bottom = 1.0
	_cutin_trim_b.offset_left = 0.0; _cutin_trim_b.offset_right = 0.0; _cutin_trim_b.offset_top = -8.0; _cutin_trim_b.offset_bottom = 0.0

	# Glowing Echo Afterimage Portrait + HUGE Unclipped Burst-Out Heroine Bust (breaks above & below the band!)
	_cutin_bust_echo = TextureRect.new()
	_cutin_bust_echo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_bust_echo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cutin_bust_echo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cutin_layer.add_child(_cutin_bust_echo)
	_cutin_bust_echo.anchor_left = 0.0; _cutin_bust_echo.anchor_right = 0.0
	_cutin_bust_echo.anchor_top = 0.5; _cutin_bust_echo.anchor_bottom = 0.5
	_cutin_bust_echo.offset_left = 20.0; _cutin_bust_echo.offset_right = 520.0; _cutin_bust_echo.offset_top = -255.0; _cutin_bust_echo.offset_bottom = 265.0

	_cutin_bust = TextureRect.new()
	_cutin_bust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_bust.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cutin_bust.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cutin_layer.add_child(_cutin_bust)
	_cutin_bust.anchor_left = 0.0; _cutin_bust.anchor_right = 0.0
	_cutin_bust.anchor_top = 0.5; _cutin_bust.anchor_bottom = 0.5
	_cutin_bust.offset_left = 10.0; _cutin_bust.offset_right = 470.0; _cutin_bust.offset_top = -235.0; _cutin_bust.offset_bottom = 250.0

	_cutin_text_col = VBoxContainer.new()
	_cutin_text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_text_col.alignment = BoxContainer.ALIGNMENT_CENTER
	_cutin_text_col.add_theme_constant_override("separation", 8)
	_cutin_band.add_child(_cutin_text_col)
	_cutin_text_col.anchor_left = 0.0; _cutin_text_col.anchor_right = 1.0
	_cutin_text_col.anchor_top = 0.0; _cutin_text_col.anchor_bottom = 1.0
	_cutin_text_col.offset_left = 440.0; _cutin_text_col.offset_right = -44.0; _cutin_text_col.offset_top = 12.0; _cutin_text_col.offset_bottom = -12.0

	# 1:1 Native-Aspect Anime Art Header ("极·奥义发动!!") — ZERO scale distortion!
	var sup_tex := _combat_tex("txt_super_art")
	_cutin_art_hdr = _make_aspect_sprite(sup_tex, 108.0)
	_cutin_text_col.add_child(_cutin_art_hdr)

	var skill_pill := PanelContainer.new()
	skill_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	skill_pill.add_theme_stylebox_override("panel", _make_box(Color(0.10, 0.03, 0.20, 0.92), Color(1.0, 0.88, 0.38, 0.98), 16, 3))
	_cutin_text_col.add_child(skill_pill)

	_cutin_title = Label.new()
	_cutin_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cutin_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cutin_title.add_theme_font_override("font", _display_font)
	_cutin_title.add_theme_font_size_override("font_size", 36)
	_cutin_title.add_theme_color_override("font_color", Color(1.0, 0.99, 0.86))
	_cutin_title.add_theme_color_override("font_outline_color", Color(0.88, 0.14, 0.48))
	_cutin_title.add_theme_constant_override("outline_size", 10)
	skill_pill.add_child(_cutin_title)

	_cutin_sub = Label.new()
	_cutin_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cutin_sub.add_theme_font_override("font", _display_font)
	_cutin_sub.add_theme_font_size_override("font_size", 19)
	_cutin_sub.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62))
	_cutin_sub.add_theme_color_override("font_outline_color", Color(0.10, 0.02, 0.18))
	_cutin_sub.add_theme_constant_override("outline_size", 6)
	_cutin_text_col.add_child(_cutin_sub)

	# Full-screen blinding activation sheen flash (decays cleanly in 0.22s!)
	_cutin_flash_rect = ColorRect.new()
	_cutin_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_flash_rect.color = Color(1.0, 0.98, 0.92, 0.0)
	_cutin_layer.add_child(_cutin_flash_rect)
	_cutin_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _clear_floating_popups() -> void:
	for p in _popups:
		var n: Node = p.get("node")
		if is_instance_valid(n):
			n.queue_free()
	_popups.clear()


func show_super_cutin(char_id: String, super_name: String, is_p1: bool) -> void:
	_clear_floating_popups()
	if _banner_layer != null:
		_banner_layer.visible = false
		_banner_timer = 0.0
	var themes := {
		"kurumi": {
			"top": Color(0.24, 0.03, 0.18, 0.95), "bot": Color(0.58, 0.06, 0.34, 0.95),
			"streak": Color(1.0, 0.68, 0.92, 0.78), "gold": Color(0.22, 1.0, 0.72, 0.90),
			"outline": Color(0.92, 0.14, 0.48), "echo": Color(1.0, 0.36, 0.74, 0.58),
			"quote": "「全仓 25 倍 · 瑞郎黑天鹅降临!!」",
		},
		"mochiko": {
			"top": Color(0.10, 0.04, 0.28, 0.95), "bot": Color(0.28, 0.08, 0.56, 0.95),
			"streak": Color(0.76, 0.56, 1.0, 0.78), "gold": Color(0.26, 0.98, 1.0, 0.92),
			"outline": Color(0.42, 0.14, 0.88), "echo": Color(0.32, 0.94, 1.0, 0.56),
			"quote": "「正态分布 ±3σ · 绝对均值回归!!」",
		},
		"mebuki": {
			"top": Color(0.30, 0.10, 0.02, 0.95), "bot": Color(0.62, 0.24, 0.04, 0.95),
			"streak": Color(1.0, 0.90, 0.36, 0.82), "gold": Color(1.0, 0.50, 0.16, 0.92),
			"outline": Color(0.86, 0.32, 0.04), "echo": Color(1.0, 0.84, 0.22, 0.58),
			"quote": "「黑田火箭筒全开 · 爆益直冲云霄!!」",
		},
		"yasuko": {
			"top": Color(0.24, 0.02, 0.06, 0.96), "bot": Color(0.56, 0.04, 0.16, 0.96),
			"streak": Color(1.0, 0.24, 0.42, 0.82), "gold": Color(1.0, 0.84, 0.32, 0.90),
			"outline": Color(0.86, 0.06, 0.22), "echo": Color(1.0, 0.16, 0.36, 0.60),
			"quote": "「全网流量炎上 · 强制停牌休市!!」",
		},
	}
	var th: Dictionary = themes.get(char_id, themes["kurumi"])
	var bust_tex := _vn_bust_tex(char_id, "angry")
	_cutin_bust.texture = bust_tex
	_cutin_bust_echo.texture = bust_tex
	_cutin_bust.flip_h = not is_p1
	_cutin_bust_echo.flip_h = not is_p1
	_cutin_bust_echo.modulate = th["echo"]
	_cutin_title.text = super_name
	_cutin_title.add_theme_color_override("font_outline_color", th["outline"])
	_cutin_sub.text = str(th["quote"])
	_cutin_trim_t.color = th["gold"]
	_cutin_trim_b.color = th["streak"]
	_cutin_layer.visible = true
	_cutin_layer.modulate.a = 1.0
	_cutin_timer = 1.08

	if _cutin_band_mat != null:
		_cutin_band_mat.set_shader_parameter("bg_top", th["top"])
		_cutin_band_mat.set_shader_parameter("bg_bot", th["bot"])
		_cutin_band_mat.set_shader_parameter("streak_color", th["streak"])
		_cutin_band_mat.set_shader_parameter("gold_color", th["gold"])
		_cutin_band_mat.set_shader_parameter("flash_mix", 1.0)
		var ftw := create_tween()
		ftw.tween_method(func(v: float): _cutin_band_mat.set_shader_parameter("flash_mix", v), 1.0, 0.0, 0.26)

	# Full-screen white-gold activation sheen flash!
	_cutin_flash_rect.color = Color(1.0, 0.98, 0.92, 0.58)
	var fl_tw := create_tween()
	fl_tw.tween_property(_cutin_flash_rect, "color:a", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	# Letterbox bars slam in from screen edges!
	_cutin_bar_top.offset_top = -68.0; _cutin_bar_top.offset_bottom = 0.0
	_cutin_bar_bot.offset_top = 0.0; _cutin_bar_bot.offset_bottom = 68.0
	# Band vertical slit opens explosively!
	_cutin_band.offset_top = -22.0; _cutin_band.offset_bottom = 22.0

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_cutin_bar_top, "offset_top", 0.0, 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(_cutin_bar_top, "offset_bottom", 68.0, 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(_cutin_bar_bot, "offset_top", -68.0, 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(_cutin_bar_bot, "offset_bottom", 0.0, 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(_cutin_band, "offset_top", -148.0, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(_cutin_band, "offset_bottom", 148.0, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

	# Side-matched heroic bust + glowing echo slam-in (left for 1P, right for 2P!)
	if is_p1:
		_cutin_bust.anchor_left = 0.0; _cutin_bust.anchor_right = 0.0
		_cutin_bust_echo.anchor_left = 0.0; _cutin_bust_echo.anchor_right = 0.0
		_cutin_text_col.offset_left = 440.0; _cutin_text_col.offset_right = -40.0
		_cutin_bust.offset_left = -280.0; _cutin_bust.offset_right = 180.0
		_cutin_bust_echo.offset_left = -360.0; _cutin_bust_echo.offset_right = 140.0
		tw.tween_property(_cutin_bust, "offset_left", 16.0, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(_cutin_bust, "offset_right", 476.0, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(_cutin_bust_echo, "offset_left", 52.0, 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(_cutin_bust_echo, "offset_right", 552.0, 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	else:
		_cutin_bust.anchor_left = 1.0; _cutin_bust.anchor_right = 1.0
		_cutin_bust_echo.anchor_left = 1.0; _cutin_bust_echo.anchor_right = 1.0
		_cutin_text_col.offset_left = 40.0; _cutin_text_col.offset_right = -440.0
		_cutin_bust.offset_left = -180.0; _cutin_bust.offset_right = 280.0
		_cutin_bust_echo.offset_left = -140.0; _cutin_bust_echo.offset_right = 360.0
		tw.tween_property(_cutin_bust, "offset_left", -476.0, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(_cutin_bust, "offset_right", -16.0, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(_cutin_bust_echo, "offset_left", -552.0, 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(_cutin_bust_echo, "offset_right", -52.0, 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

	if _cutin_art_hdr != null:
		_cutin_art_hdr.pivot_offset = _cutin_art_hdr.custom_minimum_size * 0.5
		_cutin_art_hdr.scale = Vector2(1.56, 1.56)
		tw.tween_property(_cutin_art_hdr, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build_banner_layer() -> void:
	_banner_layer = Control.new()
	_banner_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_layer.visible = false
	_ui_root.add_child(_banner_layer)
	_banner_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_banner_bg = TextureRect.new()
	var rib := _ui_tex("banner_ko_title")
	_banner_bg.texture = rib if rib != null else _load_tex("res://assets/ui/ui_clash_bg.png")
	_banner_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_banner_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_banner_layer.add_child(_banner_bg)
	_banner_bg.set_anchors_preset(Control.PRESET_CENTER)
	_banner_bg.offset_left = -460; _banner_bg.offset_right = 460; _banner_bg.offset_top = -124; _banner_bg.offset_bottom = 124

	_banner_content = VBoxContainer.new()
	_banner_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_content.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner_content.add_theme_constant_override("separation", 10)
	_banner_layer.add_child(_banner_content)
	_banner_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_banner_art_row = HBoxContainer.new()
	_banner_art_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_art_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner_art_row.add_theme_constant_override("separation", 10)
	_banner_content.add_child(_banner_art_row)

	_banner_title = Label.new(); _banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_title.add_theme_font_override("font", _display_font)
	_banner_title.add_theme_font_size_override("font_size", 42)
	_banner_title.add_theme_color_override("font_color", Color(1.0, 0.98, 0.94))
	_banner_title.add_theme_color_override("font_outline_color", Color(0.94, 0.18, 0.50))
	_banner_title.add_theme_constant_override("outline_size", 11)
	_banner_content.add_child(_banner_title)

	_banner_sub_pill = PanelContainer.new()
	_banner_sub_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_sub_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_banner_sub_pill.add_theme_stylebox_override("panel", _make_hud_pill(Color(0.14, 0.05, 0.24, 0.90), Color(1.0, 0.84, 0.42, 0.92)))
	_banner_content.add_child(_banner_sub_pill)

	_banner_sub = Label.new(); _banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.add_theme_font_override("font", _display_font)
	_banner_sub.add_theme_font_size_override("font_size", 16)
	_banner_sub.add_theme_color_override("font_color", Color(1.0, 0.98, 0.86))
	_banner_sub.add_theme_color_override("font_outline_color", Color(0.28, 0.05, 0.26))
	_banner_sub.add_theme_constant_override("outline_size", 4)
	_banner_sub_pill.add_child(_banner_sub)


func _build_popup_layer() -> void:
	_popup_layer = Control.new()
	_popup_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(_popup_layer)
	_popup_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func spawn_floating_popup(screen_pos: Vector2, text: String, col: Color, font_sz: int = 20) -> void:
	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = text
	lbl.add_theme_font_override("font", _display_font)
	lbl.add_theme_font_size_override("font_size", font_sz + 2)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.20, 0.03, 0.24))
	lbl.add_theme_constant_override("outline_size", 7)
	lbl.position = screen_pos + Vector2(randf_range(-34.0, 34.0), randf_range(-16.0, 8.0))
	lbl.scale = Vector2(1.45, 1.45)
	_popup_layer.add_child(lbl)
	var tw := create_tween()
	tw.tween_property(lbl, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_popups.append({"node": lbl, "age": 0.0, "life": 0.72, "vy": -92.0})


# =============================================================================
# 7. PAUSE MENU + IN-GAME MOVE LIST + LIVE SETTINGS
# =============================================================================
func _build_pause_overlay() -> void:
	_pause_overlay = Control.new()
	_pause_overlay.visible = false
	_ui_root.add_child(_pause_overlay)
	_pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new(); dim.color = Color(0.10, 0.05, 0.18, 0.76); _pause_overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_box(Color(0.17, 0.10, 0.27, 0.96), Color(1.0, 0.62, 0.88), 20, 4))
	_pause_overlay.add_child(card)
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -430; card.offset_right = 430; card.offset_top = -300; card.offset_bottom = 300

	var main_h := HBoxContainer.new()
	main_h.add_theme_constant_override("separation", 20)
	card.add_child(main_h)

	# Left: Actions & Settings
	var lv := VBoxContainer.new()
	lv.custom_minimum_size = Vector2(310, 0)
	lv.add_theme_constant_override("separation", 10)
	main_h.add_child(lv)

	var pt := Label.new(); pt.text = "⏸ 游戏暂停 · 设置与出招表"; pt.add_theme_font_size_override("font_size", 22)
	pt.add_theme_color_override("font_color", Color(1.0, 0.88, 0.46)); lv.add_child(pt)

	var b_res := Button.new(); b_res.text = "▶ 继续战斗"; b_res.custom_minimum_size = Vector2(220, 70); b_res.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_style_pipeline_button(b_res, true, 16); b_res.pressed.connect(func(): _sfx("ui_confirm"); pause_resume_requested.emit()); lv.add_child(b_res)
	_pause_resume_btn = b_res

	var b_rst := Button.new(); b_rst.text = "↻ 重新开始"; b_rst.custom_minimum_size = Vector2(0, 38)
	_style_compact_pill_button(b_rst, Color(0.32, 0.26, 0.56), 14); b_rst.pressed.connect(func(): _sfx("ui_click"); pause_restart_requested.emit()); lv.add_child(b_rst)

	# Persistent Audio Volume & Mute Controls
	var bgm_r := HBoxContainer.new(); bgm_r.add_theme_constant_override("separation", 6); lv.add_child(bgm_r)
	_pause_bgm_lbl = Label.new(); _pause_bgm_lbl.text = "BGM 音量: 42%"; _pause_bgm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bgm_r.add_child(_pause_bgm_lbl)
	for pair in [[-0.15, "-"], [0.15, "+"]]:
		var vb := Button.new(); vb.text = str(pair[1]); vb.custom_minimum_size = Vector2(38, 30)
		_style_compact_pill_button(vb, Color(0.36, 0.20, 0.52), 13)
		var dv := float(pair[0])
		vb.pressed.connect(func():
			if _audio != null:
				_audio.set_bgm_volume(_audio.bgm_volume + dv)
				SettingsCls.bgm_volume = _audio.bgm_volume
				SettingsCls.save_settings()
				_pause_bgm_lbl.text = "BGM 音量: %d%%" % int(roundf(_audio.bgm_volume * 100.0))
				_sfx("ui_click")
		)
		bgm_r.add_child(vb)

	var sfx_r := HBoxContainer.new(); sfx_r.add_theme_constant_override("separation", 6); lv.add_child(sfx_r)
	_pause_sfx_lbl = Label.new(); _pause_sfx_lbl.text = "SFX 音量: 82%"; _pause_sfx_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sfx_r.add_child(_pause_sfx_lbl)
	for pair in [[-0.15, "-"], [0.15, "+"]]:
		var vb := Button.new(); vb.text = str(pair[1]); vb.custom_minimum_size = Vector2(38, 30)
		_style_compact_pill_button(vb, Color(0.36, 0.20, 0.52), 13)
		var dv := float(pair[0])
		vb.pressed.connect(func():
			if _audio != null:
				_audio.set_sfx_volume(_audio.sfx_volume + dv)
				SettingsCls.sfx_volume = _audio.sfx_volume
				SettingsCls.save_settings()
				_pause_sfx_lbl.text = "SFX 音量: %d%%" % int(roundf(_audio.sfx_volume * 100.0))
				_sfx("ui_click")
		)
		sfx_r.add_child(vb)

	_pause_mute_btn = Button.new(); _pause_mute_btn.custom_minimum_size = Vector2(0, 34)
	_style_compact_pill_button(_pause_mute_btn, Color(0.34, 0.24, 0.50), 13)
	_pause_mute_btn.pressed.connect(func():
		if _audio != null:
			_audio.set_muted(not _audio.muted)
			SettingsCls.muted = _audio.muted
			SettingsCls.save_settings()
			_pause_mute_btn.text = "声音：" + ("静音" if _audio.muted else "开启")
	)
	lv.add_child(_pause_mute_btn)

	_pause_cam_btn = Button.new(); _pause_cam_btn.custom_minimum_size = Vector2(0, 36)
	_style_compact_pill_button(_pause_cam_btn, Color(0.28, 0.34, 0.58), 13)
	_pause_cam_btn.pressed.connect(func():
		_cur_cam_style = "tekken_dual" if _cur_cam_style == "yakuza" else "yakuza"
		_pause_cam_btn.text = "镜头：" + ("双人侧斜 3D" if _cur_cam_style == "tekken_dual" else "越肩锁定 3D")
		_sfx("ui_click")
		camera_style_changed.emit(_cur_cam_style)
	)
	lv.add_child(_pause_cam_btn)

	_pause_shader_btn = Button.new(); _pause_shader_btn.custom_minimum_size = Vector2(0, 34)
	_style_compact_pill_button(_pause_shader_btn, Color(0.28, 0.34, 0.58), 13)
	_pause_shader_btn.pressed.connect(func(): _sfx("ui_click"); toggle_shader_requested.emit())
	lv.add_child(_pause_shader_btn)

	_pause_quality_btn = Button.new(); _pause_quality_btn.custom_minimum_size = Vector2(0, 34)
	_style_compact_pill_button(_pause_quality_btn, Color(0.32, 0.28, 0.62), 13)
	_pause_quality_btn.pressed.connect(func():
		var order := ["ultra", "balanced", "competitive"]
		var next_idx := (order.find(_cur_quality_preset) + 1) % order.size()
		_cur_quality_preset = order[next_idx]
		_pause_quality_btn.text = _quality_preset_label(_cur_quality_preset)
		_sfx("ui_click")
		quality_preset_changed.emit(_cur_quality_preset)
	)
	lv.add_child(_pause_quality_btn)

	_pause_right_mode_btn = Button.new(); _pause_right_mode_btn.text = "⌨ 键位设置"; _pause_right_mode_btn.custom_minimum_size = Vector2(0, 36)
	_style_compact_pill_button(_pause_right_mode_btn, Color(0.56, 0.24, 0.50), 13)
	_pause_right_mode_btn.pressed.connect(func():
		_sfx("ui_click")
		_rebind_action = ""
		var show_rb := not _pause_rebind_box.visible
		_pause_rebind_box.visible = show_rb
		_pause_movelist_lbl.visible = not show_rb
		_pause_right_mode_btn.text = "📖 查看出招表" if show_rb else "⌨ 键位设置"
		if show_rb:
			_refresh_rebind_buttons()
	)
	lv.add_child(_pause_right_mode_btn)

	var b_quit := _make_refined_back_button("‹  返回主界面", Vector2(0, 38))
	b_quit.pressed.connect(func(): _sfx("ui_back"); pause_quit_requested.emit()); lv.add_child(b_quit)

	# Right: Switchable Character Move List / 1P Custom Key Rebind Panel
	var r_panel := PanelContainer.new()
	r_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_panel.add_theme_stylebox_override("panel", _make_box(Color(0.12, 0.07, 0.20, 0.92), Color(0.46, 0.92, 0.98), 14, 2))
	main_h.add_child(r_panel)

	var rv_wrap := VBoxContainer.new(); r_panel.add_child(rv_wrap)
	_pause_movelist_lbl = Label.new()
	_pause_movelist_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_pause_movelist_lbl.add_theme_font_size_override("font_size", 13)
	_pause_movelist_lbl.add_theme_color_override("font_color", Color(0.98, 0.95, 1.0))
	rv_wrap.add_child(_pause_movelist_lbl)

	_pause_rebind_box = VBoxContainer.new()
	_pause_rebind_box.visible = false
	_pause_rebind_box.add_theme_constant_override("separation", 6)
	rv_wrap.add_child(_pause_rebind_box)
	var rb_hdr := Label.new(); rb_hdr.text = "⌨ 1P 自定义改键（点击后按任意键保存至本地）"
	rb_hdr.add_theme_font_size_override("font_size", 15); rb_hdr.add_theme_color_override("font_color", Color(1.0, 0.88, 0.44))
	_pause_rebind_box.add_child(rb_hdr)
	for pair in [["punch", "轻拳 (二段)"], ["kick", "重踢 / 择招"], ["special", "必杀特技"], ["throw", "投技破防"], ["super", "究极奥义"], ["dodge", "闪避 / 受身"], ["guard", "防御 / 精准防"], ["jump", "跳跃"]]:
		var row_h := HBoxContainer.new(); _pause_rebind_box.add_child(row_h)
		var l := Label.new(); l.text = str(pair[1]); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.add_theme_font_size_override("font_size", 13); row_h.add_child(l)
		var b := Button.new(); b.custom_minimum_size = Vector2(148, 30)
		_style_compact_pill_button(b, Color(0.30, 0.22, 0.48), 12)
		var act_k := str(pair[0])
		b.pressed.connect(func():
			_sfx("ui_click")
			_rebind_action = act_k
			_refresh_rebind_buttons()
		)
		row_h.add_child(b)
		_pause_rebind_btns[act_k] = b
	var b_rst_k := Button.new(); b_rst_k.text = "恢复默认键位"; b_rst_k.custom_minimum_size = Vector2(0, 34)
	_style_compact_pill_button(b_rst_k, Color(0.58, 0.22, 0.40), 13)
	b_rst_k.pressed.connect(func(): _sfx("ui_click"); SettingsCls.reset_keybinds(); _rebind_action = ""; _refresh_rebind_buttons())
	_pause_rebind_box.add_child(b_rst_k)


func _refresh_rebind_buttons() -> void:
	for act_k in _pause_rebind_btns.keys():
		var b: Button = _pause_rebind_btns[act_k]
		if str(act_k) == _rebind_action:
			b.text = ">>> 请按下新按键 <<<"
		else:
			b.text = "[ %s ]" % SettingsCls.key_name(SettingsCls.get_key(0, str(act_k)))


func handle_rebind_input(event: InputEvent) -> bool:
	if _rebind_action == "" or not _pause_overlay.visible:
		return false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_rebind_action = ""
		else:
			SettingsCls.set_key(0, _rebind_action, event.keycode)
			_rebind_action = ""
			_sfx("ui_confirm")
		_refresh_rebind_buttons()
		return true
	return false


func _quality_preset_label(preset: String) -> String:
	match preset:
		"balanced":
			return "画质：均衡流畅"
		"competitive":
			return "画质：竞技纯净"
		_:
			return "画质：极致 Ultra"


func set_pause_visible(flag: bool, active_char_id: String, cam_style: String, shader_style: String, quality_preset: String = "ultra") -> void:
	_pause_overlay.visible = flag
	_rebind_action = ""
	if not flag:
		return
	_pause_rebind_box.visible = false
	_pause_movelist_lbl.visible = true
	_pause_right_mode_btn.text = "⌨ 键位设置"
	_cur_cam_style = cam_style
	_cur_quality_preset = quality_preset
	_pause_cam_btn.text = "镜头：" + ("双人侧斜 3D" if cam_style == "tekken_dual" else "越肩锁定 3D")
	_pause_shader_btn.text = "渲染：" + ("三渲二 NPR" if shader_style == "stylized_npr" else "次世代 PBR")
	if _pause_quality_btn != null:
		_pause_quality_btn.text = _quality_preset_label(quality_preset)
	if _audio != null:
		_pause_bgm_lbl.text = "BGM 音量: %d%%" % int(roundf(_audio.bgm_volume * 100.0))
		_pause_sfx_lbl.text = "SFX 音量: %d%%" % int(roundf(_audio.sfx_volume * 100.0))
		_pause_mute_btn.text = "声音：" + ("静音" if _audio.muted else "开启")
	var cfg := FighterData.get_char(active_char_id)
	var mvs: Dictionary = cfg["moves"]
	_pause_movelist_lbl.text = """【%s】出招表 & 手柄操控（被动：%s）

■ 连段派生链（5帧缓冲 + 浮空连击）
  [J / X] 正手扇耳光 → [J / X] 反手二连巴掌 → [K / Y] %s
  → [L / B] %s → [O / RT] %s

■ 双人互动 & 攻防投三角
  • [H / RB] 过肩背投：双人同步摔技（全程无敌帧，7F同按拆投）
  • [↓+K / V] 下段扫腿：%s（必须蹲防）
  • [↑+K / B] 中段破蹲：%s（破除蹲防并浮空）
  • [Shift / LB] 精准防(前5F)：0磨血 +28气
  • [Space / LT] 闪避/受身：极限闪避子弹时间 +25气
  • [C / A] 跳跃 | 右摇杆旋转视角""" % [
		str(cfg["name"]), str(cfg["passive_name"]),
		str(mvs["kick"]["name"]),
		str(mvs["special"]["name"]), str(mvs["super"]["name"]),
		str(mvs["low_kick"]["name"]), str(mvs["overhead"]["name"])
	]
	_pause_resume_btn.grab_focus()


# =============================================================================
# 8. RESULT OVERLAY (with S/A/B/C Rank Display!)
# =============================================================================
func _build_result_overlay() -> void:
	_result_overlay = Control.new()
	_result_overlay.visible = false
	_ui_root.add_child(_result_overlay)
	_result_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new(); dim.color = Color(0.08, 0.04, 0.16, 0.74); _result_overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_box(Color(0.18, 0.10, 0.28, 0.96), Color(1.0, 0.64, 0.88), 22, 4))
	_result_overlay.add_child(card)
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -360; card.offset_right = 360; card.offset_top = -200; card.offset_bottom = 200

	var vb := VBoxContainer.new(); vb.alignment = BoxContainer.ALIGNMENT_CENTER; vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var top_h := HBoxContainer.new(); top_h.alignment = BoxContainer.ALIGNMENT_CENTER; top_h.add_theme_constant_override("separation", 18); vb.add_child(top_h)
	_result_icon = TextureRect.new(); _result_icon.texture = _ui_icon_tex("icon_victory")
	_result_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _result_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_result_icon.custom_minimum_size = Vector2(72, 72); top_h.add_child(_result_icon)
	_result_rank_tr = _make_aspect_sprite(_combat_tex("rank_s"), 114.0)
	_result_rank_tr.visible = false
	top_h.add_child(_result_rank_tr)
	_result_grade_lbl = Label.new(); _result_grade_lbl.add_theme_font_override("font", _display_font); _result_grade_lbl.add_theme_font_size_override("font_size", 50)
	_result_grade_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.24))
	_result_grade_lbl.add_theme_color_override("font_outline_color", Color(0.90, 0.16, 0.48))
	_result_grade_lbl.add_theme_constant_override("outline_size", 10)
	top_h.add_child(_result_grade_lbl)

	_result_title = Label.new(); _result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_title.add_theme_font_override("font", _display_font)
	_result_title.add_theme_font_size_override("font_size", 28); _result_title.add_theme_color_override("font_color", Color(1.0, 0.94, 0.56))
	vb.add_child(_result_title)

	_result_sub = Label.new(); _result_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_sub.autowrap_mode = TextServer.AUTOWRAP_WORD; _result_sub.add_theme_font_size_override("font_size", 15)
	vb.add_child(_result_sub)

	var h := HBoxContainer.new(); h.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_theme_constant_override("separation", 12); vb.add_child(h)
	_btn_next_ch = Button.new(); _btn_next_ch.text = "▶ 下一话"; _btn_next_ch.custom_minimum_size = Vector2(195, 62); _btn_next_ch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_pipeline_button(_btn_next_ch, true, 15); _btn_next_ch.pressed.connect(func(): _sfx("ui_confirm"); next_chapter_requested.emit()); h.add_child(_btn_next_ch)

	var b_re := Button.new(); b_re.text = "再来一局"; b_re.custom_minimum_size = Vector2(182, 58); b_re.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_pipeline_button(b_re, false, 14); b_re.pressed.connect(func(): _sfx("ui_click"); retry_chapter_requested.emit()); h.add_child(b_re)
	_btn_result_retry = b_re

	var b_sel := Button.new(); b_sel.text = "返回菜单"; b_sel.custom_minimum_size = Vector2(182, 58); b_sel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_pipeline_button(b_sel, false, 14); b_sel.pressed.connect(func(): _sfx("ui_back"); back_to_story_select_requested.emit()); h.add_child(b_sel)


# =============================================================================
# 9. PUBLIC SCREEN SWITCHING & HUD UPDATE
# =============================================================================
func show_title() -> void:
	_title_screen.visible = true; _story_screen.visible = false; _pvp_screen.visible = false
	_hud_screen.visible = false; _vn_overlay.visible = false; _pause_overlay.visible = false; _result_overlay.visible = false
	_gallery_overlay.visible = false
	_refresh_title_char_cards()
	if _btn_title_story:
		_btn_title_story.grab_focus()


func show_story_select() -> void:
	_title_screen.visible = false; _story_screen.visible = true; _pvp_screen.visible = false
	_hud_screen.visible = false; _vn_overlay.visible = false; _pause_overlay.visible = false; _result_overlay.visible = false
	_gallery_overlay.visible = false
	_sync_default_chapter_for_char()
	_refresh_story_select_ui()
	if _btn_launch_story:
		_btn_launch_story.grab_focus()


func show_pvp_select() -> void:
	_setup_is_training = false
	_title_screen.visible = false; _story_screen.visible = false; _pvp_screen.visible = true
	_hud_screen.visible = false; _vn_overlay.visible = false; _pause_overlay.visible = false; _result_overlay.visible = false
	_gallery_overlay.visible = false
	_refresh_pvp_setup_ui()
	if _pvp_launch_btn:
		_pvp_launch_btn.grab_focus()


func show_training_select() -> void:
	_setup_is_training = true
	_title_screen.visible = false; _story_screen.visible = false; _pvp_screen.visible = true
	_hud_screen.visible = false; _vn_overlay.visible = false; _pause_overlay.visible = false; _result_overlay.visible = false
	_gallery_overlay.visible = false
	_refresh_pvp_setup_ui()
	if _pvp_launch_btn:
		_pvp_launch_btn.grab_focus()


func show_battle(p1_id: String, ch: Dictionary, is_pvp: bool = false, rounds_to_win: int = 1, p1_wins: int = 0, p2_wins: int = 0, is_training: bool = false) -> void:
	_title_screen.visible = false; _story_screen.visible = false; _pvp_screen.visible = false
	_vn_overlay.visible = false; _hud_screen.visible = true; _pause_overlay.visible = false; _result_overlay.visible = false
	_gallery_overlay.visible = false
	_last_timer_str = ""
	_last_p1_combo = 0; _last_p2_combo = 0
	_p1_combo_hold = 0.0; _p2_combo_hold = 0.0
	_p1_combo_peak_dmg = 0.0; _p2_combo_peak_dmg = 0.0
	if _p1_combo_box: _p1_combo_box.visible = false
	if _p2_combo_box: _p2_combo_box.visible = false
	if _p1_callout_host: _p1_callout_host.visible = false
	if _p2_callout_host: _p2_callout_host.visible = false
	if _p1_skill_ribbon: _p1_skill_ribbon.visible = false
	if _p2_skill_ribbon: _p2_skill_ribbon.visible = false
	training_panel.visible = is_training
	var c1 := FighterData.get_char(p1_id)
	var p2_id := str(ch["boss_id"])
	_p1_portrait.texture = _vn_bust_tex(p1_id)
	_boss_portrait.texture = _vn_bust_tex(p2_id)
	_p1_name.text = "1P  %s" % str(c1["name"])
	_boss_name.text = ("%s  %s" % ["2P" if is_pvp else ("假人" if is_training else "BOSS"), str(ch["boss_name"])])
	_boss_title_lbl.text = str(ch.get("boss_title", ""))
	_chapter_hud_lbl.text = str(ch.get("title", ""))

	if is_pvp and rounds_to_win > 1:
		var o1 := ""; var o2 := ""
		for i in range(rounds_to_win):
			o1 += " ●" if i < p1_wins else " ○"
			o2 += "● " if i < p2_wins else "○ "
		_p1_rounds_lbl.text = o1
		_p2_rounds_lbl.text = o2
	else:
		_p1_rounds_lbl.text = ""
		_p2_rounds_lbl.text = ""

	if is_pvp:
		_hud_controls_lbl.text = "1P: WASD+J扇耳光/K重踢/L特技/H背投/O奥义  |  2P: 方向键+小键盘1-6  |  🎮双柄全支持(X/Y/B/A/LB/RB/LT/RT)  |  Esc/Start 暂停"
	else:
		_hud_controls_lbl.text = "键盘: WASD · J扇耳光 · K重踢(↓/↑) · L特技 · H背投 · O奥义 · Space闪 · Shift防  |  🎮手柄: X/Y/B/A · LB防 · RB背投 · LT闪 · RT奥义"


func show_banner(title_txt: String, sub_txt: String, duration: float = 1.25, show_plate: bool = true) -> void:
	if _cutin_layer != null and _cutin_layer.visible and not show_plate:
		return  # Never let minor callouts overlap dramatic Super Cut-In!
	if show_plate:
		_clear_floating_popups()
	for c in _banner_art_row.get_children():
		c.queue_free()

	var upper := title_txt.to_upper()
	var used_art := false
	if upper.begins_with("ROUND") or upper == "FINAL ROUND":
		var r_tex := _combat_tex("banner_round")
		if r_tex != null:
			_banner_art_row.add_child(_make_aspect_sprite(r_tex, 74.0))
			for ch_i in range(upper.length()):
				var ch := upper.substr(ch_i, 1)
				if ch >= "0" and ch <= "9":
					var d_tex := _combat_tex("digit_" + ch)
					if d_tex != null:
						_banner_art_row.add_child(_make_aspect_sprite(d_tex, 70.0))
			used_art = true
	elif upper.begins_with("FIGHT"):
		var f_tex := _combat_tex("banner_fight")
		if f_tex != null:
			_banner_art_row.add_child(_make_aspect_sprite(f_tex, 114.0))
			used_art = true
	elif "K.O" in upper or "LOSSCUT" in upper:
		var k_tex := _combat_tex("banner_ko")
		if k_tex != null:
			_banner_art_row.add_child(_make_aspect_sprite(k_tex, 116.0))
			used_art = true
	elif upper.begins_with("PHASE 2"):
		var p2_tex := _combat_tex("banner_phase2")
		if p2_tex != null:
			_banner_art_row.add_child(_make_aspect_sprite(p2_tex, 96.0))
			used_art = true
	elif "WALL BREAK" in upper:
		var wb_tex := _combat_tex("callout_wall_break")
		if wb_tex != null:
			_banner_art_row.add_child(_make_aspect_sprite(wb_tex, 88.0))
			used_art = true
	elif "GUARD CRUSH" in upper:
		var gc_tex := _combat_tex("callout_guard_crush")
		if gc_tex != null:
			_banner_art_row.add_child(_make_aspect_sprite(gc_tex, 86.0))
			used_art = true
	elif upper.begins_with("COUNTER"):
		var ct_tex := _combat_tex("callout_counter")
		if ct_tex != null:
			_banner_art_row.add_child(_make_aspect_sprite(ct_tex, 82.0))
			used_art = true

	_banner_art_row.visible = used_art
	_banner_title.visible = not used_art
	_banner_title.text = title_txt
	_banner_sub.text = sub_txt
	_banner_sub_pill.visible = (sub_txt != "")
	_banner_bg.visible = show_plate
	_banner_content.offset_top = 12.0 if show_plate else 0.0
	_banner_layer.visible = true
	_banner_timer = duration

	# Punchy Japanese arcade slam-in animation!
	_banner_content.pivot_offset = _banner_layer.size * 0.5
	_banner_content.scale = Vector2(1.42, 1.42)
	var tw := create_tween()
	tw.tween_property(_banner_content, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func show_chapter_result(p1_won: bool, ch_idx: int, ch_title: String, story_cleared_now: bool, grade: String = "A", stats: Dictionary = {}) -> void:
	var tot_dmg := int(stats.get("total_dmg", 0))
	var max_c := int(stats.get("max_combo", 0))
	var jg := int(stats.get("just_guards", 0))
	var jd := int(stats.get("just_dodges", 0))
	var th := int(stats.get("throws", 0))
	var elap := float(stats.get("elapsed", 0.0))
	var stat_line := "总伤害 ¥%d · 最高连段 %d Hits · 精准防 %d · 极限闪 %d · 投技 %d · 用时 %.1fs" % [tot_dmg, max_c, jg, jd, th, elap]
	if p1_won:
		_result_icon.texture = _ui_icon_tex("icon_victory")
		var rk_tex := _combat_tex("rank_" + grade.to_lower())
		if rk_tex != null:
			_result_rank_tr.texture = rk_tex
			var ar := float(rk_tex.get_width()) / float(rk_tex.get_height())
			_result_rank_tr.custom_minimum_size = Vector2(roundf(114.0 * ar), 114.0)
			_result_rank_tr.visible = true
			_result_grade_lbl.visible = false
			_result_rank_tr.pivot_offset = _result_rank_tr.custom_minimum_size * 0.5
			_result_rank_tr.scale = Vector2(1.5, 1.5)
			var tw := create_tween()
			tw.tween_property(_result_rank_tr, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			_result_rank_tr.visible = false
			_result_grade_lbl.visible = true
			_result_grade_lbl.text = "RANK " + grade
		_result_title.text = "★ 全 6 话剧情通关！ ★" if story_cleared_now else "★ 章节突破 · STAGE CLEAR! ★"
		_result_sub.text = "%s 胜利通关！\n%s%s" % [
			ch_title, stat_line, "\n该主角全 6 话自由选关现已永久解锁！" if story_cleared_now else ""
		]
		_btn_next_ch.visible = (ch_idx < 5)
	else:
		_result_icon.texture = _ui_icon_tex("icon_guard")
		_result_rank_tr.visible = false
		_result_grade_lbl.visible = false
		_result_title.text = "✖ LOSSCUT · 强制平仓 ✖"
		_result_sub.text = "在 %s 中保证金归零……\n%s\n提示：善用 [↓+K] 下段扫腿、[Shift] 精准防与 [H] 投技破防！" % [ch_title, stat_line]
		_btn_next_ch.visible = false
	_result_overlay.visible = true
	if _btn_next_ch.visible:
		_btn_next_ch.grab_focus()
	elif _btn_result_retry:
		_btn_result_retry.grab_focus()


func show_pvp_result(p1_won: bool, winner_name: String, p1_wins: int, p2_wins: int, stats: Dictionary = {}) -> void:
	_result_icon.texture = _ui_icon_tex("icon_victory")
	_result_rank_tr.visible = false
	_result_grade_lbl.visible = true
	_result_grade_lbl.text = "%d : %d" % [p1_wins, p2_wins]
	_result_title.text = "★ %s 获胜！ ★" % ("1P " + winner_name if p1_won else "2P " + winner_name)
	_result_sub.text = "本地双人 PVP 对决结束！\n1P最高连段 %d Hits · 精准防 %d · 极限闪 %d · 用时 %.1fs" % [
		int(stats.get("max_combo", 0)), int(stats.get("just_guards", 0)), int(stats.get("just_dodges", 0)), float(stats.get("elapsed", 0.0))
	]
	_btn_next_ch.visible = false
	_result_overlay.visible = true
	if _btn_result_retry:
		_btn_result_retry.grab_focus()


func _combo_tier_label(hits: int) -> String:
	if hits >= 10:
		return "★ 爆益 MAX!"
	if hits >= 7:
		return "★ EXCELLENT!"
	if hits >= 4:
		return "★ GREAT!"
	return "NICE!"


func _update_combo_side(is_p2: bool, hits: int, dmg: float, dt: float) -> void:
	var box := _p2_combo_box if is_p2 else _p1_combo_box
	var digits := _p2_combo_digits if is_p2 else _p1_combo_digits
	var dmg_lbl := _p2_combo_dmg_lbl if is_p2 else _p1_combo_dmg_lbl
	var prev_hits := _last_p2_combo if is_p2 else _last_p1_combo
	var hold := _p2_combo_hold if is_p2 else _p1_combo_hold

	if hits >= 2:
		if hits != prev_hits or not box.visible:
			_populate_sprite_digits(digits, str(hits), 54.0, Color(0.82, 0.96, 1.0) if is_p2 else Color.WHITE)
			box.visible = true
			box.modulate = Color(1.22, 1.18, 1.12, 1.0)
			box.pivot_offset = Vector2(300.0 if is_p2 else 0.0, 32.0)
			box.scale = Vector2(1.42, 1.42)
			var tw := create_tween()
			tw.tween_property(box, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(box, "modulate", Color.WHITE, 0.16)
		var peak_d := maxf(dmg, _p2_combo_peak_dmg if is_p2 else _p1_combo_peak_dmg)
		if is_p2:
			_p2_combo_peak_dmg = peak_d
			_last_p2_combo = hits
			_p2_combo_hold = 0.58
		else:
			_p1_combo_peak_dmg = peak_d
			_last_p1_combo = hits
			_p1_combo_hold = 0.58
		dmg_lbl.text = "¥%d DMG · %s" % [int(peak_d), _combo_tier_label(hits)] if peak_d >= 1.0 else _combo_tier_label(hits)
	else:
		if is_p2:
			_last_p2_combo = 0
		else:
			_last_p1_combo = 0
		if hold > 0.0:
			hold -= dt
			if is_p2:
				_p2_combo_hold = hold
			else:
				_p1_combo_hold = hold
			if hold <= 0.0:
				box.visible = false
				if is_p2:
					_p2_combo_peak_dmg = 0.0
				else:
					_p1_combo_peak_dmg = 0.0
			else:
				box.modulate.a = clampf(hold / 0.25, 0.0, 1.0)
		else:
			box.visible = false


func update_hud(p1: FighterActor, p2: FighterActor, timer_sec: float, p1_combo: int, p2_combo: int, dt: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= dt
		if _banner_timer <= 0.0:
			_banner_layer.visible = false
	if _cutin_timer > 0.0:
		_cutin_timer -= dt
		if _cutin_timer < 0.20:
			_cutin_layer.modulate.a = clampf(_cutin_timer / 0.20, 0.0, 1.0)
		if _cutin_timer <= 0.0:
			_cutin_layer.visible = false
			_cutin_layer.modulate.a = 1.0
	if _p1_callout_timer > 0.0:
		_p1_callout_timer -= dt
		if _p1_callout_timer <= 0.0:
			_p1_callout_host.visible = false
		elif _p1_callout_timer < 0.24:
			_p1_callout_host.modulate.a = clampf(_p1_callout_timer / 0.24, 0.0, 1.0)
	if _p2_callout_timer > 0.0:
		_p2_callout_timer -= dt
		if _p2_callout_timer <= 0.0:
			_p2_callout_host.visible = false
		elif _p2_callout_timer < 0.24:
			_p2_callout_host.modulate.a = clampf(_p2_callout_timer / 0.24, 0.0, 1.0)
	if _p1_skill_timer > 0.0:
		_p1_skill_timer -= dt
		if _p1_skill_timer <= 0.0:
			_p1_skill_ribbon.visible = false
		elif _p1_skill_timer < 0.22:
			_p1_skill_ribbon.modulate.a = clampf(_p1_skill_timer / 0.22, 0.0, 1.0)
	if _p2_skill_timer > 0.0:
		_p2_skill_timer -= dt
		if _p2_skill_timer <= 0.0:
			_p2_skill_ribbon.visible = false
		elif _p2_skill_timer < 0.22:
			_p2_skill_ribbon.modulate.a = clampf(_p2_skill_timer / 0.22, 0.0, 1.0)

	for i in range(_popups.size() - 1, -1, -1):
		var p: Dictionary = _popups[i]
		p["age"] = float(p["age"]) + dt
		var n: Label = p["node"]
		if not is_instance_valid(n) or float(p["age"]) >= float(p["life"]):
			if is_instance_valid(n):
				n.queue_free()
			_popups.remove_at(i)
			continue
		var t: float = float(p["age"]) / float(p["life"])
		var vy: float = float(p.get("vy", -80.0)) * (1.0 - t * 0.72)
		n.position.y += vy * dt
		n.modulate.a = clampf(1.0 - t * t * t, 0.0, 1.0)

	if not _hud_screen.visible:
		return
	_sync_combat_overlay_margins()

	# Kurumi BPM >= 140 Crimson Heartbeat Screen-Edge Vignette!
	var bpm_hot := (p1 != null and p1.char_id == "kurumi" and p1.passive_val >= 140.0)
	if _bpm_vignette != null:
		_bpm_vignette.visible = bpm_hot
		if bpm_hot:
			_bpm_pulse_t += dt * 7.5
			_bpm_vignette.modulate.a = 0.35 + 0.45 * absf(sin(_bpm_pulse_t))

	var t_str := "∞" if training_panel.visible else ("%02d" % clampi(int(ceilf(timer_sec)), 0, 99))
	if t_str != _last_timer_str:
		_last_timer_str = t_str
		var urgent := (not training_panel.visible and timer_sec <= 15.0)
		_populate_sprite_digits(_timer_sprites_row, t_str, 36.0, Color(1.0, 0.54, 0.56) if urgent else Color.WHITE)
		_timer_lbl.text = t_str

	var r1 := clampf(p1.hp / p1.max_hp, 0.0, 1.0)
	var tr1 := clampf(p1.display_hp / p1.max_hp, 0.0, 1.0)
	var g1 := clampf((p1.hp + p1.gray_hp) / p1.max_hp, 0.0, 1.0)
	_p1_hp_fill.anchor_right = r1
	_p1_hp_fill.visible = r1 > 0.002
	_p1_gray_fill.anchor_right = g1
	_p1_gray_fill.visible = g1 > 0.002
	_p1_trail_fill.anchor_right = maxf(tr1, g1)
	_p1_trail_fill.visible = maxf(tr1, g1) > 0.002
	var p1_hp_sb := _p1_hp_fill.get_theme_stylebox("panel") as StyleBoxFlat
	if p1_hp_sb != null:
		p1_hp_sb.bg_color = Color(1.0, 0.28, 0.42) if r1 < 0.25 else (Color(1.0, 0.78, 0.22) if r1 < 0.50 else Color(0.24, 0.92, 0.64))
	_p1_hp_pct_lbl.text = "%d%%" % int(roundf(r1 * 100.0))
	_p1_guard_fill.anchor_right = clampf(p1.guard_hp / p1.max_guard, 0.0, 1.0)
	var p1_gsb := _p1_guard_fill.get_theme_stylebox("panel") as StyleBoxFlat
	if p1_gsb != null:
		p1_gsb.bg_color = Color(1.0, 0.30, 0.45) if p1.guard_hp < 30.0 else Color(0.36, 0.94, 1.0)
	_p1_hp_text.text = "保证金 ¥%d (含亏 +%d)" % [int(p1.hp), int(p1.gray_hp)]
	_p1_passive.text = "%s%s" % [p1.get_passive_label(), " [易伤+20%!]" if p1.nanpin_debuff_timer > 0.0 else ""]

	var r2 := clampf(p2.hp / p2.max_hp, 0.0, 1.0)
	var tr2 := clampf(p2.display_hp / p2.max_hp, 0.0, 1.0)
	var g2 := clampf((p2.hp + p2.gray_hp) / p2.max_hp, 0.0, 1.0)
	_boss_hp_fill.anchor_left = 1.0 - r2
	_boss_hp_fill.visible = r2 > 0.002
	_boss_gray_fill.anchor_left = 1.0 - g2
	_boss_gray_fill.visible = g2 > 0.002
	_boss_trail_fill.anchor_left = 1.0 - maxf(tr2, g2)
	_boss_trail_fill.visible = maxf(tr2, g2) > 0.002
	var p2_hp_sb := _boss_hp_fill.get_theme_stylebox("panel") as StyleBoxFlat
	if p2_hp_sb != null:
		p2_hp_sb.bg_color = Color(1.0, 0.24, 0.36) if r2 < 0.25 else (Color(1.0, 0.56, 0.24) if p2.phase2_active else Color(1.0, 0.38, 0.66))
	_boss_hp_pct_lbl.text = "%d%%" % int(roundf(r2 * 100.0))
	_boss_guard_fill.anchor_left = 1.0 - clampf(p2.guard_hp / p2.max_guard, 0.0, 1.0)
	var p2_gsb := _boss_guard_fill.get_theme_stylebox("panel") as StyleBoxFlat
	if p2_gsb != null:
		p2_gsb.bg_color = Color(1.0, 0.30, 0.45) if p2.guard_hp < 30.0 else Color(0.36, 0.94, 1.0)
	_boss_hp_text.text = "保证金 ¥%d (含亏 +%d)" % [int(p2.hp), int(p2.gray_hp)]
	_boss_passive.text = "%s%s" % [p2.get_passive_label(), " [易伤+20%!]" if p2.nanpin_debuff_timer > 0.0 else ""]

	var pulse_gold := 0.90 + 0.14 * sin(_vn_anim_t * 7.5)
	var mr1 := clampf(p1.meter / 300.0, 0.0, 1.0)
	_p1_meter_fill.anchor_right = mr1
	_p1_meter_fill.visible = mr1 > 0.003
	var m1_sb := _p1_meter_fill.get_theme_stylebox("panel") as StyleBoxFlat
	if m1_sb != null:
		m1_sb.bg_color = Color(1.0 * pulse_gold, 0.84 * pulse_gold, 0.24) if p1.meter >= 150.0 else (Color(0.84, 0.44, 1.0) if p1.meter >= 100.0 else Color(1.0, 0.44, 0.78))
	_p1_meter_pct_lbl.text = "MAX 100%" if p1.meter >= 299.0 else ("%d%%" % int(roundf(mr1 * 100.0)))
	var ready_tag := " [O 极奥义就绪!]" if p1.meter >= 150.0 else ""
	_p1_meter_lbl.text = "杠杆槽 %d / 300%s" % [int(p1.meter), ready_tag]

	var mr2 := clampf(p2.meter / 300.0, 0.0, 1.0)
	_boss_meter_fill.anchor_left = 1.0 - mr2
	_boss_meter_fill.visible = mr2 > 0.003
	var m2_sb := _boss_meter_fill.get_theme_stylebox("panel") as StyleBoxFlat
	if m2_sb != null:
		m2_sb.bg_color = Color(1.0 * pulse_gold, 0.84 * pulse_gold, 0.24) if p2.meter >= 150.0 else (Color(0.56, 0.62, 1.0) if p2.meter >= 100.0 else Color(0.28, 0.86, 1.0))
	_boss_meter_pct_lbl.text = "MAX 100%" if p2.meter >= 299.0 else ("%d%%" % int(roundf(mr2 * 100.0)))
	_boss_meter_lbl.text = "杠杆槽 %d / 300" % [int(p2.meter)]

	_update_combo_side(false, p1_combo, p2.combo_dmg_taken if p2 != null else 0.0, dt)
	_update_combo_side(true, p2_combo, p1.combo_dmg_taken if p1 != null else 0.0, dt)
