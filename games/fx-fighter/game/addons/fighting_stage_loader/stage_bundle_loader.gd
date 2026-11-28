class_name StageBundleLoader
extends RefCounted
## Next-Gen Godot 4.7 Forward+ (Metal) True-3D Fighting Stage Runtime Loader (v3.0).
## Features:
##   - Hybrid Next-Gen PBR (`pbr_nextgen_stage.gdshader`) + Live Animated FX/Neon Screens (`screen_live_fx.gdshader`)
##   - Forward+ AGX Tonemap, Multi-Level Soft Bloom, SSAO, SSIL, SSR, ReflectionProbe & Volumetric Fog
##   - Localized Volumetric Light Shafts (Cafe Sunbeams / Karaoke Stage Beams) + 6 Stage-Specific Ambient GPU Particles
##   - Instant 3-Tier Quality Preset Switching (`ultra` / `balanced` / `competitive`) & F2 PBR <-> NPR Switch

const LAYER_STAGE := 1
const LAYER_FIGHTER := 2
const SCREEN_LIVE_SHADER := preload("res://shaders/screen_live_fx.gdshader")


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
	"""Move all fighter VisualInstance3D nodes onto Layer 2 (Fighter Light Rig) while casting real ground shadows."""
	if fighter_root is VisualInstance3D:
		fighter_root.layers = LAYER_FIGHTER
	if fighter_root is GeometryInstance3D:
		fighter_root.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for c in fighter_root.get_children():
		assign_fighter_render_layer(c)


static func load_stage_bundle(
	bundle_dir: String,
	pbr_shader: Shader = null,
	npr_shader: Shader = null,
	override_art_style: String = "",
	quality_preset: String = "ultra"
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

	var stage_root := Node3D.new()
	stage_root.name = "Stage_" + str(spec.get("stage_id", "unnamed"))
	glb_scene.name = "StageGeometry"
	stage_root.add_child(glb_scene)

	var zones := {}
	var anchors := {}
	var destructibles := {}
	var ceiling_nodes: Array[Node3D] = []
	var cutaway_walls: Array[MeshInstance3D] = []
	var render_meshes: Array[MeshInstance3D] = []
	var anim_props: Array[Node3D] = []
	var collisions_root := Node3D.new()
	collisions_root.name = "StageCollisions"
	stage_root.add_child(collisions_root)

	_process_stage_hierarchy(glb_scene, "Unzoned", zones, anchors, destructibles, ceiling_nodes, cutaway_walls, render_meshes, anim_props, collisions_root)

	var active_style := override_art_style if override_art_style != "" else str(spec.get("art_style", "pbr_fighting"))
	apply_stage_shader(render_meshes, spec, cameras, pbr_shader, npr_shader, active_style)

	var env_node := _build_world_environment(lighting, spec)
	stage_root.add_child(env_node)

	var stage_lights_root := _build_stage_lights(lighting)
	stage_root.add_child(stage_lights_root)

	var fighter_rig_root := _build_fighter_light_rig(lighting)
	stage_root.add_child(fighter_rig_root)

	var refl_probe := _build_reflection_probe(spec)
	stage_root.add_child(refl_probe)

	var shafts_node := _build_volumetric_light_shafts(spec)
	if shafts_node != null:
		stage_root.add_child(shafts_node)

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
	result["ceiling_nodes"] = ceiling_nodes
	result["cutaway_walls"] = cutaway_walls
	result["render_meshes"] = render_meshes
	result["anim_props"] = anim_props
	result["world_env"] = env_node
	result["stage_lights_root"] = stage_lights_root
	result["fighter_rig_root"] = fighter_rig_root
	result["refl_probe"] = refl_probe
	result["shafts_node"] = shafts_node
	result["weather_node"] = weather_node
	result["active_style"] = active_style

	apply_quality_preset(result, quality_preset)
	return result


static func apply_quality_preset(stage_bundle: Dictionary, preset: String) -> void:
	var we: WorldEnvironment = stage_bundle.get("world_env")
	if we == null or we.environment == null:
		return
	var env := we.environment
	var spec: Dictionary = stage_bundle.get("spec", {})
	var sid := str(spec.get("stage_id", ""))
	var is_ultra := (preset == "ultra")
	var is_balanced := (preset == "balanced")

	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.glow_hdr_threshold = 1.02 if is_ultra else 1.18
	env.glow_intensity = 0.56 if is_ultra else (0.42 if is_balanced else 0.25)
	env.glow_bloom = 0.14 if is_ultra else (0.08 if is_balanced else 0.04)
	env.set_glow_level(0, false)
	env.set_glow_level(1, true)
	env.set_glow_level(2, true)
	env.set_glow_level(3, is_ultra or is_balanced)
	env.set_glow_level(4, is_ultra)

	env.ssao_enabled = is_ultra or is_balanced
	env.ssao_radius = 1.15
	env.ssao_intensity = 1.45 if is_ultra else 1.05
	env.ssao_power = 1.6

	env.ssil_enabled = is_ultra
	env.ssil_radius = 3.8
	env.ssil_intensity = 0.85

	env.ssr_enabled = is_ultra
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.12
	env.ssr_fade_out = 1.8
	env.ssr_depth_tolerance = 0.22

	# Atmospheric Volumetric Fog (ultra only -> rich cafe sunbeams, neon alley haze, stage glow!)
	env.volumetric_fog_enabled = is_ultra
	if is_ultra:
		var fog_d := 0.007
		var fog_col := Color(0.28, 0.22, 0.40)
		var fog_emit := Color(0.05, 0.03, 0.09)
		if sid == "fx_campus_cafe":
			fog_d = 0.005
			fog_col = Color(1.0, 0.90, 0.72)
			fog_emit = Color(0.10, 0.07, 0.03)
		elif sid == "fx_shinjuku_street" or sid == "fx_shibuya_rooftop":
			fog_d = 0.011
			fog_col = Color(0.32, 0.16, 0.42)
			fog_emit = Color(0.06, 0.02, 0.10)
		elif sid == "fx_tokyo_exchange":
			fog_d = 0.006
			fog_col = Color(0.18, 0.36, 0.44)
			fog_emit = Color(0.03, 0.08, 0.10)
		elif sid == "fx_karaoke_bar":
			fog_d = 0.009
			fog_col = Color(0.42, 0.16, 0.48)
			fog_emit = Color(0.07, 0.02, 0.09)
		env.volumetric_fog_density = fog_d
		env.volumetric_fog_albedo = fog_col
		env.volumetric_fog_emission = fog_emit
		env.volumetric_fog_emission_energy = 0.22
		env.volumetric_fog_anisotropy = 0.45
		env.volumetric_fog_length = 42.0

	var rp: ReflectionProbe = stage_bundle.get("refl_probe")
	if rp != null and is_instance_valid(rp):
		rp.visible = is_ultra or is_balanced
	var shafts: Node3D = stage_bundle.get("shafts_node")
	if shafts != null and is_instance_valid(shafts):
		shafts.visible = is_ultra or is_balanced
	var weather: Node3D = stage_bundle.get("weather_node")
	if weather != null and is_instance_valid(weather):
		weather.visible = (preset != "competitive")


static func set_ceiling_visible(stage_bundle: Dictionary, visible_flag: bool) -> void:
	for n in stage_bundle.get("ceiling_nodes", []):
		if is_instance_valid(n):
			n.visible = visible_flag


static func update_indoor_wall_cutaway(stage_bundle: Dictionary, cam_pos: Vector3, arena_center: Vector3 = Vector3.ZERO) -> void:
	var walls: Array = stage_bundle.get("cutaway_walls", [])
	for item in walls:
		if not (item is MeshInstance3D) or not is_instance_valid(item):
			continue
		var mi: MeshInstance3D = item
		var nlow: String = mi.name.to_lower()
		var wpos: Vector3 = mi.global_transform * mi.get_aabb().get_center()
		if nlow.find("south") >= 0:
			mi.visible = cam_pos.z < wpos.z - 0.55
		elif nlow.find("north") >= 0:
			mi.visible = cam_pos.z > wpos.z + 0.55
		elif nlow.find("east") >= 0:
			mi.visible = cam_pos.x < wpos.x - 0.55
		elif nlow.find("west") >= 0:
			mi.visible = cam_pos.x > wpos.x + 0.55
		else:
			var to_cam: Vector3 = cam_pos - arena_center
			var to_wall: Vector3 = wpos - arena_center
			mi.visible = to_cam.dot(to_wall) < to_wall.length_squared() * 0.85


static func _classify_material_kind(mat_name: String, mesh_name: String) -> int:
	var n := (mat_name + " " + mesh_name).to_lower()
	if "wood" in n or "wainscot" in n:
		return 1
	if "rug" in n or "fabric" in n or "curtain" in n:
		return 2
	if "marble" in n:
		return 3
	if "asphalt" in n or "helipad" in n or "crosswalk" in n:
		return 4
	if "steel" in n or "metal" in n or "gold" in n or "brass" in n:
		return 5
	if "glass" in n:
		return 6
	if "foliage" in n or "plant" in n or "lawn" in n:
		return 7
	return 0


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

	var wetness := float(weather_cfg.get("wetness", sh_cfg.get("pbr_wetness", 0.0)))
	var puddles := float(weather_cfg.get("puddle_coverage", 0.40))
	var rain_int := float(weather_cfg.get("rain_intensity", 0.0))
	var fg_enabled := bool(fg_cfg.get("enabled", true))
	var fg_start := float(fg_cfg.get("fade_start_m", 5.2))
	var fg_end := float(fg_cfg.get("fade_end_m", 1.9))

	for mi in render_meshes:
		if mi.mesh == null:
			continue
		var zone_tag := str(mi.get_meta("stage_zone", "Unzoned"))
		var is_fg := (zone_tag == "Zone3_Foreground") and fg_enabled
		var m_low := mi.name.to_lower()
		var is_floor := (zone_tag == "Zone0_Arena") and ("floor" in m_low or "deck" in m_low or "helipad" in m_low)

		for s in range(mi.mesh.get_surface_count()):
			var src_mat = mi.mesh.surface_get_material(s)
			var mat_name := str(src_mat.resource_name) if src_mat != null else ""
			var mn_low := mat_name.to_lower()

			# 1. Live Animated FX Candlestick / Karaoke / Glowing Neon Signboard Shader!
			var is_live_fx := ("livescreen_fx" in mn_low) or ("live_kline" in m_low)
			var is_neon_tex := ("tex_shinjuku" in mn_low) or ("tex_exchangeticker" in mn_low) or ("tex_karaokescreen" in mn_low) or ("tex_rooftopbillboard" in mn_low)
			if (is_live_fx or is_neon_tex) and SCREEN_LIVE_SHADER != null:
				var lsm := ShaderMaterial.new()
				lsm.shader = SCREEN_LIVE_SHADER
				lsm.set_shader_parameter("screen_mode", 0 if is_live_fx else 2)
				lsm.set_shader_parameter("emission_boost", 1.25 if is_live_fx else 1.38)
				if src_mat is BaseMaterial3D and src_mat.albedo_texture != null:
					lsm.set_shader_parameter("use_albedo_tex", true)
					lsm.set_shader_parameter("albedo_tex", src_mat.albedo_texture)
				else:
					lsm.set_shader_parameter("use_albedo_tex", false)
				mi.set_surface_override_material(s, lsm)
				continue

			# 2. Next-Gen Procedural PBR or Stylized NPR Stage Shader
			var sm := ShaderMaterial.new()
			sm.shader = target_shader

			var base_col := Color(0.35, 0.38, 0.44, 1.0)
			var em_col := Color(0.0, 0.0, 0.0, 1.0)
			var em_energy := 0.0
			var metal := 0.12
			var rough := 0.55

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
				var st: Array = sh_cfg.get("npr_shadow_tint", [0.24, 0.24, 0.38])
				sm.set_shader_parameter("shadow_tint", Vector3(float(st[0]), float(st[1]), float(st[2])))
			else:
				var mkind := _classify_material_kind(mat_name, mi.name)
				sm.set_shader_parameter("material_kind", mkind)
				sm.set_shader_parameter("metallic_value", metal)
				sm.set_shader_parameter("roughness_value", rough)
				sm.set_shader_parameter("puddle_coverage", puddles if is_floor else puddles * 0.40)
				sm.set_shader_parameter("rain_ripple_strength", rain_int if is_floor else 0.0)
				sm.set_shader_parameter("distance_desat", float(sh_cfg.get("pbr_distance_desat", 0.18)))
				sm.set_shader_parameter("desat_start_m", float(sh_cfg.get("pbr_desat_start_m", 13.0)))
				sm.set_shader_parameter("desat_end_m", float(sh_cfg.get("pbr_desat_end_m", 64.0)))

			mi.set_surface_override_material(s, sm)


static func step_animated_props(stage_bundle: Dictionary, dt: float, elapsed: float) -> void:
	"""Animate living background details: Karaoke disco ball & spotlights, Shibuya HVAC exhaust fans, aviation beacons!"""
	var props: Array = stage_bundle.get("anim_props", [])
	for p_item in props:
		if not (p_item is Node3D) or not is_instance_valid(p_item):
			continue
		var n: Node3D = p_item
		var nm := n.name
		if nm.begins_with("Anim_DiscoBall"):
			n.rotation.y += dt * 1.15
		elif nm.begins_with("Anim_RoofFan"):
			n.rotation.z += dt * 5.2
		elif nm.begins_with("Anim_Beacon"):
			var pulse := 0.5 + 0.5 * sin(elapsed * 4.5 + (1.5 if nm.ends_with("1") else 0.0))
			n.scale = Vector3.ONE * (0.72 + 0.48 * pulse)
	var shafts: Node3D = stage_bundle.get("shafts_node")
	if shafts != null and is_instance_valid(shafts) and str(stage_bundle.get("spec", {}).get("stage_id", "")) == "fx_karaoke_bar":
		var ci := 0
		for child in shafts.get_children():
			if child is Node3D:
				child.rotation.z = sin(elapsed * (1.2 + float(ci) * 0.35) + float(ci) * 2.1) * 0.22
				ci += 1


static func _process_stage_hierarchy(
	node: Node,
	current_zone: String,
	zones: Dictionary,
	anchors: Dictionary,
	destructibles: Dictionary,
	ceiling_nodes: Array[Node3D],
	cutaway_walls: Array[MeshInstance3D],
	render_meshes: Array[MeshInstance3D],
	anim_props: Array[Node3D],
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
	if node is Node3D and node.name.begins_with("Anim_"):
		anim_props.append(node)
	if node is Node3D and (node.name.find("Destructible") >= 0 or node.name.find("WallBreak") >= 0 or node.name.find("Break_") >= 0):
		destructibles[node.name] = node
	if node is Node3D and (node.name.to_lower().find("ceiling") >= 0 or node.name.to_lower().find("roof_slab") >= 0):
		ceiling_nodes.append(node)

	if node is MeshInstance3D:
		var nname := node.name
		if nname.begins_with("COL_") or nname.ends_with("-colonly"):
			node.visible = false
			if node.mesh != null:
				var sb := StaticBody3D.new()
				sb.name = nname + "_Body"
				var cs := CollisionShape3D.new()
				cs.shape = node.mesh.create_trimesh_shape()
				sb.add_child(cs)
				sb.transform = _compute_relative_transform(node)
				collisions_root.add_child(sb)
		else:
			node.layers = LAYER_STAGE
			node.set_meta("stage_zone", zone)
			render_meshes.append(node)
			if nname.find("Cutaway") >= 0 or (zone == "Zone3_Foreground" and nname.to_lower().find("wall") >= 0):
				cutaway_walls.append(node)

	for c in node.get_children():
		_process_stage_hierarchy(c, zone, zones, anchors, destructibles, ceiling_nodes, cutaway_walls, render_meshes, anim_props, collisions_root)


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


static func _build_world_environment(lighting: Dictionary, _spec: Dictionary) -> WorldEnvironment:
	var we := WorldEnvironment.new()
	we.name = "StageWorldEnvironment"
	var env := Environment.new()

	var sky_cfg: Dictionary = lighting.get("sky", {})
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	var top_c: Array = sky_cfg.get("top_color", [0.06, 0.08, 0.20])
	var hor_c: Array = sky_cfg.get("horizon_color", [0.20, 0.16, 0.34])
	var grd_c: Array = sky_cfg.get("ground_color", [0.04, 0.04, 0.09])
	sky_mat.sky_top_color = Color(top_c[0], top_c[1], top_c[2])
	sky_mat.sky_horizon_color = Color(hor_c[0], hor_c[1], hor_c[2])
	sky_mat.ground_bottom_color = Color(grd_c[0], grd_c[1], grd_c[2])
	sky_mat.ground_horizon_color = Color(hor_c[0] * 0.7, hor_c[1] * 0.7, hor_c[2] * 0.8)
	sky_mat.sky_energy_multiplier = float(sky_cfg.get("sky_energy", 0.90))
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY

	var ec: Dictionary = lighting.get("environment", {})
	var amb: Array = ec.get("ambient_color", [0.22, 0.22, 0.34])
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(amb[0], amb[1], amb[2])
	env.ambient_light_energy = float(ec.get("ambient_energy", 0.40))

	env.fog_enabled = bool(ec.get("fog_enabled", true))
	var fc: Array = ec.get("fog_color", [0.12, 0.14, 0.24])
	env.fog_light_color = Color(fc[0], fc[1], fc[2])
	env.fog_density = float(ec.get("fog_density", 0.004))
	env.fog_height = float(ec.get("fog_height", -4.0))
	env.fog_height_density = float(ec.get("fog_height_density", 0.02))
	env.tonemap_mode = Environment.TONE_MAPPER_AGX

	we.environment = env
	return we


static func _build_reflection_probe(spec: Dictionary) -> ReflectionProbe:
	var rp := ReflectionProbe.new()
	rp.name = "StageReflectionProbe"
	var is_roof := (str(spec.get("enclosure_type", "")) == "outdoor_rooftop")
	rp.size = Vector3(24.0, 12.0, 22.0) if is_roof else Vector3(17.0, 8.0, 15.0)
	rp.position = Vector3(0.0, 2.4, 0.0)
	rp.intensity = 0.85
	rp.interior = not is_roof
	rp.box_projection = not is_roof
	rp.cull_mask = LAYER_STAGE
	rp.update_mode = ReflectionProbe.UPDATE_ONCE
	return rp


static func _build_volumetric_light_shafts(spec: Dictionary) -> Node3D:
	var sid := str(spec.get("stage_id", ""))
	if sid != "fx_campus_cafe" and sid != "fx_karaoke_bar":
		return null
	var root := Node3D.new()
	root.name = "StageVolumetricLightShafts"
	if sid == "fx_campus_cafe":
		# Warm afternoon sunlit window godray beams slanting across Campus Cafe!
		for sx in [-2.2, 0.4, 2.8]:
			var cone := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.65
			cyl.bottom_radius = 1.65
			cyl.height = 5.4
			cone.mesh = cyl
			cone.position = Vector3(sx, 2.2, -2.1)
			cone.rotation_degrees = Vector3(34.0, 0.0, -8.0)
			cone.layers = LAYER_STAGE
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(1.0, 0.90, 0.64, 0.036)
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			cone.material_override = m
			root.add_child(cone)
	elif sid == "fx_karaoke_bar":
		# Vibrant magenta/cyan stage spotlight cones descending from Karaoke ceiling!
		for pair in [[-2.0, Color(1.0, 0.32, 0.82, 0.060)], [0.0, Color(1.0, 0.84, 0.36, 0.048)], [2.0, Color(0.28, 0.88, 1.0, 0.060)]]:
			var cone := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.22
			cyl.bottom_radius = 1.45
			cyl.height = 4.2
			cone.mesh = cyl
			cone.position = Vector3(float(pair[0]), 2.0, -2.0)
			cone.rotation_degrees = Vector3(16.0, 0.0, float(pair[0]) * -6.0)
			cone.layers = LAYER_STAGE
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = pair[1]
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			cone.material_override = m
			root.add_child(cone)
	return root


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
	"""Layer 2 decoupled three-point light rig illuminating P1/P2 + casting soft real shadows onto Layer 1 floor!"""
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
		dl.shadow_blur = 2.2
		dl.light_cull_mask = LAYER_FIGHTER
		dl.set_meta("base_energy", dl.light_energy)
		root.add_child(dl)

	# Dedicated subtle ground-shadow caster so Layer-2 fighters cast soft realistic shadows onto Layer-1 PBR floors!
	var gshad := DirectionalLight3D.new()
	gshad.name = "FighterGroundShadowCaster"
	gshad.light_color = Color(1.0, 0.98, 0.96)
	gshad.light_energy = 0.22
	gshad.rotation_degrees = Vector3(-52.0, 24.0, 0.0)
	gshad.shadow_enabled = true
	gshad.shadow_blur = 3.0
	gshad.shadow_opacity = 0.52
	gshad.light_cull_mask = LAYER_STAGE | LAYER_FIGHTER
	root.add_child(gshad)
	return root


static func _build_weather_vfx(spec: Dictionary) -> Node3D:
	var sid := str(spec.get("stage_id", ""))
	var weather: Dictionary = spec.get("weather_vfx", {})
	var intensity := float(weather.get("rain_intensity", 0.0))

	var gp := GPUParticles3D.new()
	gp.layers = LAYER_STAGE
	gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gp.preprocess = 1.2
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX

	if intensity > 0.05:
		# Sleek Anime Driving Rain Streaks (Shinjuku Street / Shibuya Rooftop)
		gp.name = "Weather_RainParticles"
		gp.position = Vector3(0.0, 12.0, 0.0)
		gp.amount = int(clampf(1500.0 * intensity, 550.0, 2000.0))
		gp.lifetime = 0.78
		gp.visibility_aabb = AABB(Vector3(-18.0, -15.0, -18.0), Vector3(36.0, 18.0, 36.0))
		pm.emission_box_extents = Vector3(13.0, 1.2, 13.0)
		var wind: Array = weather.get("wind_direction", [0.16, -1.0, 0.05])
		pm.direction = Vector3(wind[0], wind[1], wind[2]).normalized()
		pm.spread = 2.5
		pm.initial_velocity_min = 21.0
		pm.initial_velocity_max = 28.0
		pm.gravity = Vector3(0.0, -9.8, 0.0)
		gp.process_material = pm

		var streak := BoxMesh.new()
		streak.size = Vector3(0.006, 0.34, 0.006)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.68, 0.88, 1.0, 0.24)
		streak.material = mat
		gp.draw_pass_1 = streak
		return gp

	# Delicate Indoor Atmospheric Floating Motes (Warm Dust / Sunlit Petals / Exchange Data / Disco Bokeh)
	gp.name = "Weather_AmbientMotes"
	gp.position = Vector3(0.0, 2.2, 0.0)
	gp.amount = 85
	gp.lifetime = 4.8
	gp.visibility_aabb = AABB(Vector3(-8.0, -3.0, -8.0), Vector3(16.0, 8.0, 16.0))
	pm.emission_box_extents = Vector3(5.6, 1.8, 4.4)
	pm.direction = Vector3(0.2, 0.6 if sid == "fx_tokyo_exchange" else -0.15, 0.1).normalized()
	pm.spread = 65.0
	pm.initial_velocity_min = 0.10
	pm.initial_velocity_max = 0.30
	pm.gravity = Vector3(0.0, 0.03 if sid == "fx_tokyo_exchange" else -0.015, 0.0)
	gp.process_material = pm

	var mote_col := Color(1.0, 0.84, 0.72, 0.26)
	var mote_sz := 0.015
	if sid == "fx_campus_cafe":
		mote_col = Color(1.0, 0.90, 0.78, 0.30)
		mote_sz = 0.018
	elif sid == "fx_tokyo_exchange":
		mote_col = Color(0.24, 0.96, 0.78, 0.30)
		mote_sz = 0.015
	elif sid == "fx_karaoke_bar":
		mote_col = Color(1.0, 0.48, 0.88, 0.30)
		mote_sz = 0.017

	var quad := SphereMesh.new()
	quad.radius = mote_sz
	quad.height = mote_sz * 2.0
	quad.radial_segments = 6
	quad.rings = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = mote_col
	quad.material = m
	gp.draw_pass_1 = quad
	return gp


static func _read_json_optional(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}
