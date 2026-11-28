extends RefCounted
class_name InputBuffer
## 60Hz 5-Frame Fighting Game Input Buffer + High/Low/Overhead Mixup + Live Input History Ring.

const BUFFER_FRAMES: int = 5
const MAX_HISTORY: int = 12
const ACTIONS := ["punch", "kick", "low_kick", "overhead", "special", "super", "throw", "dodge", "nanpin", "jump"]

var _prev_down: Dictionary = {}
var _timers: Dictionary = {}
var _frame_counter: int = 0
var history: Array[Dictionary] = []


func reset() -> void:
	_prev_down.clear()
	_timers.clear()
	for a in ACTIONS:
		_prev_down[a] = false
		_timers[a] = 0
	_frame_counter = 0
	history.clear()


func feed(raw_pressed: Dictionary, move_dir_2d: Vector2 = Vector2.ZERO) -> void:
	_frame_counter += 1
	var fired_now: Array[String] = []
	for a in ACTIONS:
		var now_v: bool = bool(raw_pressed.get(a, false))
		var was_v: bool = bool(_prev_down.get(a, false))
		_prev_down[a] = now_v
		if now_v and not was_v:
			_timers[a] = BUFFER_FRAMES
			fired_now.append(a)
		else:
			var cur: int = int(_timers.get(a, 0))
			if cur > 0:
				_timers[a] = cur - 1

	# Directional Mixup Auto-Mapping: Down+Kick -> Low Sweep (下段扫腿), Up+Kick -> Overhead (中段破蹲)!
	if int(_timers.get("kick", 0)) == BUFFER_FRAMES and move_dir_2d.y < -0.5:
		_timers["low_kick"] = BUFFER_FRAMES
		_timers["kick"] = 0
		fired_now.erase("kick")
		if not ("low_kick" in fired_now):
			fired_now.append("low_kick")
	elif int(_timers.get("kick", 0)) == BUFFER_FRAMES and move_dir_2d.y > 0.5:
		_timers["overhead"] = BUFFER_FRAMES
		_timers["kick"] = 0
		fired_now.erase("kick")
		if not ("overhead" in fired_now):
			fired_now.append("overhead")

	# J+K simultaneous press -> Throw shortcut!
	if int(_timers.get("punch", 0)) >= BUFFER_FRAMES - 1 and int(_timers.get("kick", 0)) >= BUFFER_FRAMES - 1:
		if int(_timers.get("throw", 0)) == 0:
			_timers["throw"] = BUFFER_FRAMES
			fired_now.append("throw")

	if fired_now.size() > 0:
		var dir_glyph := _dir_to_glyph(move_dir_2d)
		var labels: Array[String] = []
		for act in fired_now:
			labels.append(_action_label(act))
		history.push_front({
			"frame": _frame_counter,
			"dir": dir_glyph,
			"text": "%s %s" % [dir_glyph, "+".join(labels)],
		})
		if history.size() > MAX_HISTORY:
			history.resize(MAX_HISTORY)


func has_buffered(action: String) -> bool:
	return int(_timers.get(action, 0)) > 0


func consume(action: String) -> bool:
	if int(_timers.get(action, 0)) > 0:
		_timers[action] = 0
		if action == "throw":
			_timers["punch"] = 0
			_timers["kick"] = 0
		return true
	return false


func build_step_input(move_vec: Vector3, guard_held: bool, crouch_held: bool = false) -> Dictionary:
	return {
		"move_vec": move_vec,
		"guard": guard_held,
		"crouch_guard": guard_held and crouch_held,
		"jump": has_buffered("jump"),
		"dodge": has_buffered("dodge"),
		"punch": has_buffered("punch"),
		"kick": has_buffered("kick"),
		"low_kick": has_buffered("low_kick"),
		"overhead": has_buffered("overhead"),
		"special": has_buffered("special"),
		"super": has_buffered("super"),
		"throw": has_buffered("throw"),
		"nanpin": has_buffered("nanpin"),
		"buffer_ref": self,
	}


func _dir_to_glyph(v: Vector2) -> String:
	if v.length_squared() < 0.12:
		return "●"
	var ang := atan2(v.y, v.x)
	var sector := int(roundf(ang / (PI * 0.25)))
	match posmod(sector, 8):
		0: return "→"
		1: return "↗"
		2: return "↑"
		3: return "↖"
		4: return "←"
		5: return "↙"
		6: return "↓"
		_: return "↘"


func _action_label(a: String) -> String:
	match a:
		"punch": return "P 轻拳"
		"kick": return "K 重踢"
		"low_kick": return "↓K 下段扫腿"
		"overhead": return "↑K 中段破蹲"
		"special": return "S 特技"
		"super": return "★ 极奥义"
		"throw": return "T 投技"
		"dodge": return "D 闪避"
		"nanpin": return "N 摊平"
		"jump": return "J 跳跃"
		_: return a
