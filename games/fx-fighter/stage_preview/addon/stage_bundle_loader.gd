class_name StageBundleLoader
extends RefCounted
## Cross-Project Godot 4 Runtime Loader for True 3D Fighting Game Stage Bundles.
##
## Features:
##   - Zero-hardcoding discovery & loading of Stage Bundles (stage_spec / arena_bounds / cameras / lighting_env / stage_main.glb)
##   - Dual-Track Lighting Isolation: Layer 1 (Stage Environment) vs Layer 2 (Fighter 3-Point Tracking Rig)
##   - Instant Shader Switching between PBR Fighting (wet rain/puddles/desat) and Stylized NPR (GGST cel)
##   - Automatic Zone 3 Foreground Camera Dither Fade & COL_*-colonly collision synthesis
##   - Rain / ambient weather particle generator

const LAYER_STAGE := 1
const LAYER_FIGHTER := 2


static func discover_stages(stages_root_dir: String) -> Array[Dictionary]:
	var stages: Array[Dictionary] = []
	var dir := DirAccess.open(stages_root_dir)
	if dir == null:
		return stages
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if dir.current_is_dir() and not entry.begins_with("."):
			var bdir := stages_root_dir.path_join(entry)
			var spec_path := bdir.path_join("stage_spec.json")
			if FileAccess.file_exists(spec_path):
				var spec = JSON.parse_string(FileAccess.get_file_as_string(spec_path))
				if spec is Dictionary:
					spec["_bundle_dir"] = bdir
					stages.append(spec)
		entry = dir.get_next()
	dir.list_dir_end()
	return stages


static func assign_fighter_render_layer(fighter_root: Node) -> void:
	"""Move all fighter VisualInstance3D nodes onto Layer 2 (Fighter Light Rig)."""
	if fighter_root is VisualInstance3D:
		fighter_root.layers = LAYER_FIGHTER
	for c in fighter_root.get_children():
		assign_fighter_render_layer(c)


static func load_stage_bundle(
	bundle_dir: String,
	pbr_shader: Shader = null,
	npr_shader: Shader = null,
	override_art_style: String = ""
) -> Dictionary:
	var result := {"ok": false}
	var spec_path := bundle_dir.path_join("stage_spec.json")
	if not FileAccess.file_exists(spec_path):
		result["error"] = "Missing stage_spec.json in " + bundle_dir
		return result

	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(spec_path))
	var bounds: Dictionary = _read_json_optional(bundle_dir.path_join("arena_bounds.json"))
	var cameras: Dictionary = _read_json_optional(bundle_dir.path_join("cameras.json"))
	var lighting: Dictionary = _read_json_optional(bundle_dir.path_join("lighting_env.json"))

	var glb_rel := str(spec.get("model", {}).get("glb_path", "stage_main.glb"))
	var glb_path := glb_rel if glb_rel.begins_with("/") else bundle_dir.path_join(glb_rel)
	if not FileAccess.file_exists(glb_path):
		result["error"] = "Missing stage GLB: " + glb_path
		return result

	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(glb_path, state)
	if err != OK:
		result["error"] = "GLTFDocument load error: %d" % err
		return result

	var glb_scene := doc.generate_scene(state)

	# Wrap in a clean StageRoot Node3D with dedicated sub-trees
	var stage_root := Node3D.new()
	stage_root.name = "Stage_" + str(spec.get("stage_id", "unnamed"))
	glb_scene.name = "StageGeometry"
	stage_root.add_child(glb_scene)

	# Classify nodes, convert COL_* meshes to invisible StaticBody3D colliders, assign Layer 1
	var zones := {}
	var anchors := {}
	var destructibles := {}
	var render_meshes: Array[MeshInstance3D] = []
	var collisions_root := Node3D.new()
	collisions_root.name = "StageCollisions"
	stage_root.add_child(collisions_root)

	_process_stage_hierarchy(glb_scene, "Unzoned", zones, anchors, destructibles, render_meshes, collisions_root)

	# Apply chosen fighting-stage shader (PBR Fighting or Stylized NPR)
	var active_style := override_art_style if override_art_style != "" else str(spec.get("art_style", "pbr_fighting"))
	apply_stage_shader(render_meshes, spec, cameras, pbr_shader, npr_shader, active_style)

	# Build WorldEnvironment + Layer 1 Stage Lights + Layer 2 Decoupled Fighter Light Rig
	var env_node := _build_world_environment(lighting)
	stage_root.add_child(env_node)

	var stage_lights_root := _build_stage_lights(lighting)
	stage_root.add_child(stage_lights_root)

	var fighter_rig_root := _build_fighter_light_rig(lighting)
	stage_root.add_child(fighter_rig_root)

	# Build weather VFX (Rain / Embers / Petals)
	var weather_node := _build_weather_vfx(spec)
	if weather_node != null:
		stage_root.add_child(weather_node)

	result["ok"] = true
	result["root"] = stage_root
	result["geometry_root"] = glb_scene
	result["spec"] = spec
	result["bounds"] = bounds
	result["cameras"] = cameras
	result["lighting"] = lighting
	result["zones"] = zones
	result["anchors"] = anchors
	result["destructibles"] = destructibles
	result["render_meshes"] = render_meshes
	result["world_env"] = env_node
	result["stage_lights_root"] = stage_lights_root
	result["fighter_rig_root"] = fighter_rig_root
	result["weather_node"] = weather_node
	result["active_style"] = active_style
	return result


static func apply_stage_shader(
	render_meshes: Array[MeshInstance3D],
	spec: Dictionary,
	cameras: Dictionary,
	pbr_shader: Shader,
	npr_shader: Shader,
	art_style: String
) -> void:
	var target_shader := npr_shader if art_style == "stylized_npr" else pbr_shader
	if target_shader == null:
		return

	var sh_cfg: Dictionary = spec.get("shader_overrides", {})
	var weather_cfg: Dictionary = spec.get("weather_vfx", {})
	var fg_cfg: Dictionary = cameras.get("foreground_fade", {})

	var wetness := float(weather_cfg.get("wetness", sh_cfg.get("pbr_wetness", 0.65)))
	var puddles := float(weather_cfg.get("puddle_coverage", 0.45))
	var rain_int := float(weather_cfg.get("rain_intensity", 0.0))
	var fg_enabled := bool(fg_cfg.get("enabled", true))
	var fg_start := float(fg_cfg.get("fade_start_m", 6.0))
	var fg_end := float(fg_cfg.get("fade_end_m", 2.0))

	for mi in render_meshes:
		if mi.mesh == null:
			continue
		var zone_tag := str(mi.get_meta("stage_zone", "Unzoned"))
		var is_fg := (zone_tag == "Zone3_Foreground") and fg_enabled
		var is_floor := (zone_tag == "Zone0_Arena") and (mi.name.to_lower().find("floor") >= 0 or mi.name.to_lower().find("deck") >= 0 or mi.name.to_lower().find("helipad") >= 0)

		for s in range(mi.mesh.get_surface_count()):
			var src_mat = mi.mesh.surface_get_material(s)
			var sm := ShaderMaterial.new()
			sm.shader = target_shader

			var base_col := Color(0.35, 0.38, 0.44, 1.0)
			var em_col := Color(0.0, 0.0, 0.0, 1.0)
			var em_energy := 0.0
			var metal := 0.15
			var rough := 0.58

			if src_mat is BaseMaterial3D:
				base_col = src_mat.albedo_color
				metal = src_mat.metallic
				rough = src_mat.roughness
				if src_mat.emission_enabled:
					em_col = src_mat.emission
					em_energy = src_mat.emission_energy_multiplier
				if src_mat.albedo_texture != null:
					sm.set_shader_parameter("use_albedo_tex", true)
					sm.set_shader_parameter("albedo_tex", src_mat.albedo_texture)

			sm.set_shader_parameter("base_color", base_col)
			sm.set_shader_parameter("emission_color", Vector3(em_col.r, em_col.g, em_col.b))
			sm.set_shader_parameter("emission_energy", em_energy)
			sm.set_shader_parameter("wetness", wetness)
			sm.set_shader_parameter("is_arena_floor", is_floor)
			sm.set_shader_parameter("enable_foreground_dither", is_fg)
			sm.set_shader_parameter("dither_fade_start_m", fg_start)
			sm.set_shader_parameter("dither_fade_end_m", fg_end)

			if art_style == "stylized_npr":
				sm.set_shader_parameter("cel_bands", int(sh_cfg.get("npr_cel_bands", 3)))
				var st: Array = sh_cfg.get("npr_shadow_tint", [0.22, 0.25, 0.42])
				sm.set_shader_parameter("shadow_tint", Vector3(float(st[0]), float(st[1]), float(st[2])))
			else:
				sm.set_shader_parameter("metallic_value", metal)
				sm.set_shader_parameter("roughness_value", rough)
				sm.set_shader_parameter("puddle_coverage", puddles if is_floor else puddles * 0.45)
				sm.set_shader_parameter("rain_ripple_strength", rain_int if is_floor else 0.0)
				sm.set_shader_parameter("distance_desat", float(sh_cfg.get("pbr_distance_desat", 0.30)))
				sm.set_shader_parameter("desat_start_m", float(sh_cfg.get("pbr_desat_start_m", 14.0)))
				sm.set_shader_parameter("desat_end_m", float(sh_cfg.get("pbr_desat_end_m", 72.0)))

			mi.set_surface_override_material(s, sm)


static func _process_stage_hierarchy(
	node: Node,
	current_zone: String,
	zones: Dictionary,
	anchors: Dictionary,
	destructibles: Dictionary,
	render_meshes: Array[MeshInstance3D],
	collisions_root: Node3D
) -> void:
	var zone := current_zone
	for z in ["Zone0_Arena", "Zone1_Boundary", "Zone2_Midground", "Zone3_Foreground", "Zone4_Vista"]:
		if node.name == z or node.name.begins_with(z):
			zone = z
			if not zones.has(z):
				zones[z] = node
			break

	if node is Node3D and node.name.begins_with("Anchor_"):
		anchors[node.name] = node
	if node is Node3D and (node.name.find("Destructible") >= 0 or node.name.find("WallBreak") >= 0 or node.name.find("Break_") >= 0):
		destructibles[node.name] = node

	if node is MeshInstance3D:
		var nname := node.name
		if nname.begins_with("COL_") or nname.ends_with("-colonly"):
			# Hide collision helper mesh and build real StaticBody3D
			node.visible = false
			if node.mesh != null:
				var sb := StaticBody3D.new()
				sb.name = nname + "_Body"
				var cs := CollisionShape3D.new()
				cs.shape = node.mesh.create_trimesh_shape()
				sb.add_child(cs)
				# Defer transform sync after scene tree or copy local chain
				sb.transform = _compute_relative_transform(node)
				collisions_root.add_child(sb)
		else:
			node.layers = LAYER_STAGE
			node.set_meta("stage_zone", zone)
			render_meshes.append(node)

	for c in node.get_children():
		_process_stage_hierarchy(c, zone, zones, anchors, destructibles, render_meshes, collisions_root)


static func _compute_relative_transform(n: Node3D) -> Transform3D:
	var chain: Array[Node3D] = []
	var cur: Node = n
	while cur != null and cur is Node3D and cur.name != "StageGeometry":
		chain.append(cur)
		cur = cur.get_parent()
	var t := Transform3D.IDENTITY
	for i in range(chain.size() - 1, -1, -1):
		t = t * chain[i].transform
	return t


static func _build_world_environment(lighting: Dictionary) -> WorldEnvironment:
	var we := WorldEnvironment.new()
	we.name = "StageWorldEnvironment"
	var env := Environment.new()

	var sky_cfg: Dictionary = lighting.get("sky", {})
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	var top_c: Array = sky_cfg.get("top_color", [0.02, 0.03, 0.09])
	var hor_c: Array = sky_cfg.get("horizon_color", [0.07, 0.12, 0.24])
	var grd_c: Array = sky_cfg.get("ground_color", [0.02, 0.02, 0.05])
	sky_mat.sky_top_color = Color(top_c[0], top_c[1], top_c[2])
	sky_mat.sky_horizon_color = Color(hor_c[0], hor_c[1], hor_c[2])
	sky_mat.ground_bottom_color = Color(grd_c[0], grd_c[1], grd_c[2])
	sky_mat.ground_horizon_color = Color(hor_c[0] * 0.7, hor_c[1] * 0.7, hor_c[2] * 0.8)
	sky_mat.sky_energy_multiplier = float(sky_cfg.get("sky_energy", 0.85))
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY

	var ec: Dictionary = lighting.get("environment", {})
	var amb: Array = ec.get("ambient_color", [0.14, 0.20, 0.34])
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(amb[0], amb[1], amb[2])
	env.ambient_light_energy = float(ec.get("ambient_energy", 0.50))

	env.fog_enabled = bool(ec.get("fog_enabled", true))
	var fc: Array = ec.get("fog_color", [0.06, 0.10, 0.20])
	env.fog_light_color = Color(fc[0], fc[1], fc[2])
	env.fog_density = float(ec.get("fog_density", 0.010))
	env.fog_height = float(ec.get("fog_height", -6.0))
	env.fog_height_density = float(ec.get("fog_height_density", 0.05))

	env.glow_enabled = bool(ec.get("glow_enabled", true))
	env.glow_intensity = float(ec.get("glow_intensity", 0.45))
	env.glow_bloom = float(ec.get("glow_bloom", 0.08))
	env.glow_hdr_threshold = 1.25

	var tm := str(ec.get("tonemap_mode", "aces"))
	if tm == "agx":
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
	elif tm == "filmic":
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	else:
		env.tonemap_mode = Environment.TONE_MAPPER_ACES

	we.environment = env
	return we


static func _build_stage_lights(lighting: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Layer1_StageLights"
	for cfg in lighting.get("stage_lights", []):
		var ltype := str(cfg.get("type", "omni"))
		var light: Light3D
		if ltype == "directional":
			var dl := DirectionalLight3D.new()
			dl.shadow_enabled = bool(cfg.get("cast_shadow", true))
			light = dl
		elif ltype == "spot":
			var sl := SpotLight3D.new()
			sl.spot_range = float(cfg.get("range_m", 18.0))
			sl.spot_angle = float(cfg.get("spot_angle_deg", 45.0))
			sl.shadow_enabled = bool(cfg.get("cast_shadow", false))
			light = sl
		else:
			var ol := OmniLight3D.new()
			ol.omni_range = float(cfg.get("range_m", 16.0))
			ol.shadow_enabled = bool(cfg.get("cast_shadow", false))
			light = ol

		light.name = str(cfg.get("name", "StageLight"))
		var c: Array = cfg.get("color", [1.0, 1.0, 1.0])
		light.light_color = Color(c[0], c[1], c[2])
		light.light_energy = float(cfg.get("energy", 1.0))
		light.light_cull_mask = LAYER_STAGE
		light.set_meta("base_energy", light.light_energy)
		light.set_meta("flicker_hz", float(cfg.get("flicker_hz", 0.0)))

		if cfg.has("pos"):
			var p: Array = cfg["pos"]
			light.position = Vector3(p[0], p[1], p[2])
		if cfg.has("rot_deg"):
			var r: Array = cfg["rot_deg"]
			light.rotation_degrees = Vector3(r[0], r[1], r[2])
		root.add_child(light)
	return root


static func _build_fighter_light_rig(lighting: Dictionary) -> Node3D:
	"""Layer 2 decoupled three-point light rig exclusively illuminating P1/P2 fighters."""
	var root := Node3D.new()
	root.name = "Layer2_FighterLightRig"
	var rig: Dictionary = lighting.get("fighter_light_rig", {})

	var specs := [
		["FighterKeyLight", rig.get("key_light", {"color": [1.0, 0.96, 0.92], "energy": 1.45, "rot_deg": [-38.0, 28.0, 0.0]}), true],
		["FighterFillLight", rig.get("fill_light", {"color": [0.42, 0.72, 1.0], "energy": 0.60, "rot_deg": [-15.0, -55.0, 0.0]}), false],
		["FighterRimLight", rig.get("rim_light", {"color": [1.0, 0.35, 0.72], "energy": 1.35, "rot_deg": [-22.0, 155.0, 0.0]}), false],
	]
	for item in specs:
		var dl := DirectionalLight3D.new()
		dl.name = item[0]
		var cfg: Dictionary = item[1]
		var c: Array = cfg.get("color", [1.0, 1.0, 1.0])
		dl.light_color = Color(c[0], c[1], c[2])
		dl.light_energy = float(cfg.get("energy", 1.0))
		var r: Array = cfg.get("rot_deg", [-35.0, 30.0, 0.0])
		dl.rotation_degrees = Vector3(r[0], r[1], r[2])
		dl.shadow_enabled = bool(item[2])
		dl.light_cull_mask = LAYER_FIGHTER
		dl.set_meta("base_energy", dl.light_energy)
		root.add_child(dl)
	return root


static func _build_weather_vfx(spec: Dictionary) -> Node3D:
	var weather: Dictionary = spec.get("weather_vfx", {})
	var ptype := str(weather.get("ambient_particles", "none"))
	var intensity := float(weather.get("rain_intensity", 0.0))
	if ptype != "rain" or intensity <= 0.01:
		return null

	var gp := GPUParticles3D.new()
	gp.name = "Weather_RainParticles"
	gp.position = Vector3(0.0, 14.0, 0.0)
	gp.amount = int(clamp(1600.0 * intensity, 400.0, 2400.0))
	gp.lifetime = 0.85
	gp.preprocess = 1.0
	gp.visibility_aabb = AABB(Vector3(-18.0, -16.0, -18.0), Vector3(36.0, 20.0, 36.0))
	gp.layers = LAYER_STAGE

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(16.0, 1.5, 16.0)
	var wind: Array = weather.get("wind_direction", [0.18, -1.0, 0.06])
	pm.direction = Vector3(wind[0], wind[1], wind[2]).normalized()
	pm.spread = 3.0
	pm.initial_velocity_min = 19.0
	pm.initial_velocity_max = 26.0
	pm.gravity = Vector3(0.0, -9.8, 0.0)
	gp.process_material = pm

	var streak := BoxMesh.new()
	streak.size = Vector3(0.014, 0.62, 0.014)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.68, 0.84, 1.0, 0.34)
	streak.material = mat
	gp.draw_pass_1 = streak
	return gp


static func _read_json_optional(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}
