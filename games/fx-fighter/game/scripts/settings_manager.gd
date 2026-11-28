extends RefCounted
class_name SettingsManager
## Persistent User Settings & 1P/2P Custom Keybindings (`user://fx_settings_v1.json`)
## Saves BGM/SFX volume, mute, default NPR/PBR shader mode, camera mode, and custom keys!

const SAVE_PATH := "user://fx_settings_v1.json"

const DEFAULT_P1_KEYS := {
	"punch": KEY_J,
	"kick": KEY_K,
	"special": KEY_L,
	"throw": KEY_H,
	"nanpin": KEY_U,
	"super": KEY_O,
	"dodge": KEY_SPACE,
	"guard": KEY_SHIFT,
	"jump": KEY_C,
}

const DEFAULT_P2_KEYS := {
	"punch": KEY_KP_1,
	"kick": KEY_KP_2,
	"special": KEY_KP_3,
	"throw": KEY_KP_4,
	"nanpin": KEY_KP_5,
	"super": KEY_KP_6,
	"dodge": KEY_KP_ENTER,
	"guard": KEY_KP_0,
	"jump": KEY_KP_8,
}

static var bgm_volume: float = 0.42
static var sfx_volume: float = 0.82
static var muted: bool = false
static var stage_shader: String = "pbr_fighting"
static var quality_preset: String = "ultra"
static var cam_style: String = "yakuza"
static var p1_keys: Dictionary = DEFAULT_P1_KEYS.duplicate()
static var p2_keys: Dictionary = DEFAULT_P2_KEYS.duplicate()
static var _loaded: bool = false


static func load_settings() -> void:
	_loaded = true
	p1_keys = DEFAULT_P1_KEYS.duplicate()
	p2_keys = DEFAULT_P2_KEYS.duplicate()
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	bgm_volume = clampf(float(parsed.get("bgm_volume", 0.42)), 0.0, 1.0)
	sfx_volume = clampf(float(parsed.get("sfx_volume", 0.82)), 0.0, 1.0)
	muted = bool(parsed.get("muted", false))
	stage_shader = str(parsed.get("stage_shader", "pbr_fighting"))
	quality_preset = str(parsed.get("quality_preset", "ultra"))
	cam_style = str(parsed.get("cam_style", "yakuza"))
	var saved_p1 = parsed.get("p1_keys", {})
	if typeof(saved_p1) == TYPE_DICTIONARY:
		for k in DEFAULT_P1_KEYS.keys():
			if saved_p1.has(k):
				p1_keys[k] = int(saved_p1[k])
	var saved_p2 = parsed.get("p2_keys", {})
	if typeof(saved_p2) == TYPE_DICTIONARY:
		for k in DEFAULT_P2_KEYS.keys():
			if saved_p2.has(k):
				p2_keys[k] = int(saved_p2[k])


static func save_settings() -> void:
	var payload := {
		"bgm_volume": bgm_volume,
		"sfx_volume": sfx_volume,
		"muted": muted,
		"stage_shader": stage_shader,
		"quality_preset": quality_preset,
		"cam_style": cam_style,
		"p1_keys": p1_keys,
		"p2_keys": p2_keys,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()


static func ensure_loaded() -> void:
	if not _loaded:
		load_settings()


static func get_key(p_idx: int, action: String) -> int:
	ensure_loaded()
	if p_idx == 0:
		return int(p1_keys.get(action, DEFAULT_P1_KEYS.get(action, KEY_NONE)))
	return int(p2_keys.get(action, DEFAULT_P2_KEYS.get(action, KEY_NONE)))


static func set_key(p_idx: int, action: String, keycode: int) -> void:
	ensure_loaded()
	if p_idx == 0:
		p1_keys[action] = keycode
	else:
		p2_keys[action] = keycode
	save_settings()


static func reset_keybinds() -> void:
	p1_keys = DEFAULT_P1_KEYS.duplicate()
	p2_keys = DEFAULT_P2_KEYS.duplicate()
	save_settings()


static func key_name(kc: int) -> String:
	return OS.get_keycode_string(kc)
