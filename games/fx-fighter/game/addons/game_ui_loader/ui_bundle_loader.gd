class_name UiBundleLoader
extends RefCounted
## Zero-hardcoding runtime loader for `game-ui-pipeline` UI Bundles in Godot 4.
##
## Loads `exports/godot_theme_spec.json`, caches ImageTextures from disk or res://,
## builds configured `StyleBoxTexture` / `NinePatchRect` widgets, and constructs a
## ready-to-apply `Theme` from design tokens.

var bundle_dir: String = ""
var spec: Dictionary = {}
var _texture_cache: Dictionary = {}


static func discover_ui_kits(root_dir: String) -> Array[String]:
	var kits: Array[String] = []
	var dir := DirAccess.open(root_dir)
	if dir == null:
		return kits
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if dir.current_is_dir() and not entry.begins_with("."):
			var candidate := root_dir.path_join(entry)
			if FileAccess.file_exists(candidate.path_join("exports/godot_theme_spec.json")):
				kits.append(candidate)
		entry = dir.get_next()
	dir.list_dir_end()
	return kits


static func load_ui_bundle(dir_path: String) -> RefCounted:
	var loader := new()
	loader.bundle_dir = dir_path
	var spec_path := dir_path.path_join("exports/godot_theme_spec.json")
	if not FileAccess.file_exists(spec_path):
		push_error("[UiBundleLoader] Missing exports/godot_theme_spec.json at: %s" % spec_path)
		return loader
	var raw_text := FileAccess.get_file_as_string(spec_path)
	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) == TYPE_DICTIONARY:
		loader.spec = parsed
	else:
		push_error("[UiBundleLoader] Failed to parse JSON: %s" % spec_path)
	return loader


func is_valid() -> bool:
	return not spec.is_empty() and spec.has("kit_id")


func get_color(token_name: String, fallback: Color = Color.WHITE) -> Color:
	var colors: Dictionary = spec.get("colors", {})
	if colors.has(token_name):
		return Color.html(str(colors[token_name]))
	return fallback


func get_font_size(scale_name: String, fallback: int = 16) -> int:
	var sizes: Dictionary = spec.get("font_sizes", {})
	if sizes.has(scale_name):
		return int(sizes[scale_name])
	return fallback


func get_texture_by_rel_path(rel_path: String) -> Texture2D:
	if _texture_cache.has(rel_path):
		return _texture_cache[rel_path]
	var full_path := bundle_dir.path_join(rel_path)
	var tex: Texture2D = null
	if full_path.begins_with("res://") and ResourceLoader.exists(full_path):
		tex = load(full_path) as Texture2D
	elif FileAccess.file_exists(full_path):
		var img := Image.load_from_file(full_path)
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	if tex != null:
		_texture_cache[rel_path] = tex
	else:
		push_warning("[UiBundleLoader] Could not load UI texture: %s" % full_path)
	return tex


func get_asset_texture(asset_id: String) -> Texture2D:
	var textures: Dictionary = spec.get("textures", {})
	if not textures.has(asset_id):
		push_warning("[UiBundleLoader] Unknown asset_id: %s" % asset_id)
		return null
	var entry: Dictionary = textures[asset_id]
	return get_texture_by_rel_path(str(entry.get("path", "")))


func create_stylebox_texture(stylebox_id: String) -> StyleBoxTexture:
	var boxes: Dictionary = spec.get("styleboxes", {})
	if not boxes.has(stylebox_id):
		push_warning("[UiBundleLoader] Unknown stylebox_id: %s" % stylebox_id)
		return null
	var cfg: Dictionary = boxes[stylebox_id]
	var tex := get_texture_by_rel_path(str(cfg.get("texture", "")))
	if tex == null:
		return null
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = float(cfg.get("texture_margin_left", 16))
	sb.texture_margin_top = float(cfg.get("texture_margin_top", 16))
	sb.texture_margin_right = float(cfg.get("texture_margin_right", 16))
	sb.texture_margin_bottom = float(cfg.get("texture_margin_bottom", 16))
	sb.content_margin_left = float(cfg.get("content_margin_left", 12))
	sb.content_margin_top = float(cfg.get("content_margin_top", 8))
	sb.content_margin_right = float(cfg.get("content_margin_right", 12))
	sb.content_margin_bottom = float(cfg.get("content_margin_bottom", 8))
	return sb


func create_nine_patch(asset_id: String) -> NinePatchRect:
	var boxes: Dictionary = spec.get("styleboxes", {})
	var rect := NinePatchRect.new()
	rect.texture = get_asset_texture(asset_id)
	if boxes.has(asset_id):
		var cfg: Dictionary = boxes[asset_id]
		rect.patch_margin_left = int(cfg.get("texture_margin_left", 16))
		rect.patch_margin_top = int(cfg.get("texture_margin_top", 16))
		rect.patch_margin_right = int(cfg.get("texture_margin_right", 16))
		rect.patch_margin_bottom = int(cfg.get("texture_margin_bottom", 16))
	return rect


func build_theme() -> Theme:
	var theme := Theme.new()
	var text_primary := get_color("text_primary", Color.WHITE)
	var text_on_accent := get_color("text_on_accent", Color.BLACK)
	var text_secondary := get_color("text_secondary", Color(0.75, 0.8, 0.9))

	theme.set_color("font_color", "Label", text_primary)
	theme.set_font_size("font_size", "Label", get_font_size("body", 16))

	var panel_sb := create_stylebox_texture("panel_main_frame")
	if panel_sb != null:
		theme.set_stylebox("panel", "PanelContainer", panel_sb)
		theme.set_stylebox("panel", "Panel", panel_sb)

	var btn_normal := create_stylebox_texture("btn_primary")
	if btn_normal != null:
		theme.set_stylebox("normal", "Button", btn_normal)
		theme.set_color("font_color", "Button", text_on_accent)
		theme.set_color("font_hover_color", "Button", text_on_accent)
		theme.set_color("font_pressed_color", "Button", text_on_accent)
		theme.set_color("font_disabled_color", "Button", text_secondary)
		theme.set_font_size("font_size", "Button", get_font_size("h2", 22))
		var btn_hover := create_stylebox_texture("btn_primary_hover")
		if btn_hover != null:
			theme.set_stylebox("hover", "Button", btn_hover)
		var btn_pressed := create_stylebox_texture("btn_primary_pressed")
		if btn_pressed != null:
			theme.set_stylebox("pressed", "Button", btn_pressed)
		var btn_disabled := create_stylebox_texture("btn_primary_disabled")
		if btn_disabled != null:
			theme.set_stylebox("disabled", "Button", btn_disabled)

	return theme
