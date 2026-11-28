extends Control
class_name TrainingPanel
## Phase 3 Training Mode Live Telemetry & Dummy Control Overlay for 《格斗！Fx战士！》
## Shows: Live Input History, Move Frame Data (Startup/Active/Recovery/±F Advantage),
## Combo Damage Stats, Auto-Heal, Full-Meter, Dummy Behavior selector, and F1 Position Reset!

const InputBufCls := preload("res://scripts/input_buffer.gd")

signal dummy_mode_changed(mode_idx: int)
signal reset_positions_requested

var auto_heal: bool = true
var infinite_meter: bool = true

var _history_lbl: Label
var _frame_lbl: Label
var _combo_lbl: Label
var _btn_dummy: Button
var _btn_heal: Button
var _btn_meter: Button
var _dummy_idx: int = 1  # Default STAND

const DUMMY_NAMES := ["实战 AI", "站桩练习", "全程防御", "受击后反击"]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	# Top-center compact Training Controls strip
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", _pill_box(Color(0.18, 0.11, 0.28, 0.90), Color(1.0, 0.60, 0.86)))
	add_child(bar)
	bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	bar.offset_left = -350
	bar.offset_right = 350
	bar.offset_top = 134
	bar.offset_bottom = 176

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 10)
	bar.add_child(hb)

	var tag := Label.new()
	tag.text = "★ 训练场"
	tag.add_theme_font_size_override("font_size", 14)
	tag.add_theme_color_override("font_color", Color(1.0, 0.85, 0.38))
	hb.add_child(tag)

	_btn_dummy = _make_toggle("假人: 站桩", func():
		_dummy_idx = (_dummy_idx + 1) % DUMMY_NAMES.size()
		_btn_dummy.text = "假人: " + DUMMY_NAMES[_dummy_idx]
		dummy_mode_changed.emit(_dummy_idx)
	)
	hb.add_child(_btn_dummy)

	_btn_heal = _make_toggle("回血: 开", func():
		auto_heal = not auto_heal
		_btn_heal.text = "回血: " + ("开" if auto_heal else "关")
	)
	hb.add_child(_btn_heal)

	_btn_meter = _make_toggle("满气: 开", func():
		infinite_meter = not infinite_meter
		_btn_meter.text = "满气: " + ("开" if infinite_meter else "关")
	)
	hb.add_child(_btn_meter)

	var btn_rst := _make_toggle("重置 [F1]", func():
		reset_positions_requested.emit()
	)
	hb.add_child(btn_rst)

	# Left Input History Stream
	var hist_box := PanelContainer.new()
	hist_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hist_box.add_theme_stylebox_override("panel", _pill_box(Color(0.14, 0.09, 0.22, 0.84), Color(0.42, 0.88, 0.96)))
	add_child(hist_box)
	hist_box.position = Vector2(18, 184)
	hist_box.custom_minimum_size = Vector2(198, 286)

	var hv := VBoxContainer.new()
	hv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hist_box.add_child(hv)
	var ht := Label.new()
	ht.text = "指令历史 (5F缓冲)"
	ht.add_theme_font_size_override("font_size", 13)
	ht.add_theme_color_override("font_color", Color(0.45, 0.94, 1.0))
	hv.add_child(ht)
	_history_lbl = Label.new()
	_history_lbl.add_theme_font_size_override("font_size", 13)
	_history_lbl.add_theme_color_override("font_color", Color(0.98, 0.96, 1.0))
	hv.add_child(_history_lbl)

	# Right Frame Data & Combo Telemetry
	var stat_box := PanelContainer.new()
	stat_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stat_box.add_theme_stylebox_override("panel", _pill_box(Color(0.14, 0.09, 0.22, 0.84), Color(1.0, 0.78, 0.36)))
	add_child(stat_box)
	stat_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	stat_box.offset_left = -286
	stat_box.offset_right = -18
	stat_box.offset_top = 184
	stat_box.offset_bottom = 368

	var sv := VBoxContainer.new()
	sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sv.add_theme_constant_override("separation", 6)
	stat_box.add_child(sv)
	var st := Label.new()
	st.text = "实时帧数据 & 连段统计"
	st.add_theme_font_size_override("font_size", 13)
	st.add_theme_color_override("font_color", Color(1.0, 0.86, 0.42))
	sv.add_child(st)
	_frame_lbl = Label.new()
	_frame_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_frame_lbl.add_theme_font_size_override("font_size", 13)
	sv.add_child(_frame_lbl)
	_combo_lbl = Label.new()
	_combo_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_combo_lbl.add_theme_font_size_override("font_size", 13)
	_combo_lbl.add_theme_color_override("font_color", Color(1.0, 0.68, 0.88))
	sv.add_child(_combo_lbl)


func update_telemetry(p1: FighterActor, dummy: FighterActor, buf: InputBufCls, max_combo: int) -> void:
	if not visible:
		return
	var lines: Array[String] = []
	for item in buf.history:
		lines.append(str(item.get("text", "")))
	_history_lbl.text = "\n".join(lines) if lines.size() > 0 else "等待输入..."

	var adv_str := ("+%dF 有利" % p1.last_frame_adv) if p1.last_frame_adv >= 0 else ("%dF 不利" % p1.last_frame_adv)
	_frame_lbl.text = "招式：%s\n发生 %dF | 持续 %dF | 收招 %dF\n帧差：%s\n假人防御槽：%d / %d" % [
		p1.last_move_name, p1.last_startup, p1.last_active, p1.last_recovery, adv_str,
		int(dummy.guard_hp), int(dummy.max_guard)
	]
	_combo_lbl.text = "当前连段：%d Hits\n连段总伤：¥%d\n最高连段：%d Hits" % [
		dummy.combo_taken, int(dummy.combo_dmg_taken), max_combo
	]


func _pill_box(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_left = 2
	s.border_width_right = 2
	s.border_width_top = 2
	s.border_width_bottom = 2
	s.corner_radius_top_left = 12
	s.corner_radius_top_right = 12
	s.corner_radius_bottom_left = 12
	s.corner_radius_bottom_right = 12
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


func _make_toggle(txt: String, on_click: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", Color(1.0, 0.98, 1.0))
	b.add_theme_stylebox_override("normal", _pill_box(Color(0.28, 0.16, 0.42, 0.95), Color(1.0, 0.56, 0.84)))
	b.add_theme_stylebox_override("hover", _pill_box(Color(0.42, 0.22, 0.56, 1.0), Color(1.0, 0.86, 0.36)))
	b.pressed.connect(on_click)
	return b
