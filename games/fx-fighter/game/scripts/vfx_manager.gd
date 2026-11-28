extends Node3D
class_name VfxManager
## Commercial-Grade 3D Anime Fighting VFX Engine (v4.0 - ZZZ / GBVSR / Strive) for 《格斗！Fx战士！》
## Eliminates primitive Torus/Cylinder/Box look via:
##   - Procedural Custom 3D Meshes (`VfxMeshFactory`: Crescent Blade Fans, Spiral Vortex Cones, 3D Crossed Starbursts, Ground Crack Decals)
##   - 9 Bespoke Transparent RGBA Anime Textures (Calligraphic Brush, Starburst, Impact Cracks, Hex Bollinger Rune, Warning Trap, Needles, Sakura Petals, Yen Coins, K-Line Glyphs)
##   - True 3D Skinned Mesh Afterimage Ghosts (Fresnel Silhouette Dissipation)
##   - 3-Stage Choreography (Anticipation Charge Gather -> Impact Explosion + Ground Cracks + OmniLight -> Textured GPU Particle Afterglow)

const MeshFactory := preload("res://scripts/vfx_mesh_factory.gd")
const VFX_TEX_SHADER := preload("res://shaders/vfx_textured_add.gdshader")
const INK_SHADER := preload("res://shaders/vfx_ink_underlay.gdshader")
const AURA_SHADER := preload("res://shaders/vfx_energy_aura.gdshader")
const GHOST_SHADER := preload("res://shaders/vfx_afterimage_ghost.gdshader")

var _tex_cache: Dictionary = {}
var _effects: Array[Dictionary] = []
var _ghosts: Array[Dictionary] = []
var _debris: Array[Dictionary] = []
var _projectiles: Array[Dictionary] = []
var _zones: Array[Dictionary] = []
var _traps: Array[Dictionary] = []
var _lights: Array[Dictionary] = []
var _particles: Array[Dictionary] = []


func _get_vfx_tex(fname: String) -> Texture2D:
	if _tex_cache.has(fname):
		return _tex_cache[fname]
	var abs_p := ProjectSettings.globalize_path("res://assets/vfx").path_join(fname)
	if FileAccess.file_exists(abs_p):
		var img := Image.new()
		if img.load(abs_p) == OK:
			var t := ImageTexture.create_from_image(img)
			_tex_cache[fname] = t
			return t
	return null


func clear_all() -> void:
	for arr in [_effects, _ghosts, _debris, _projectiles, _zones, _traps, _lights, _particles]:
		for item in arr:
			var n: Node = item.get("node")
			if is_instance_valid(n):
				n.queue_free()
		arr.clear()


func _make_tex_mat(tex_name: String, edge_col: Color, core_col: Color = Color(1.0, 0.98, 0.94), dissolve_mode: float = 0.0, energy_mult: float = 2.6, uv_scroll: Vector2 = Vector2.ZERO, uv_scale: Vector2 = Vector2.ONE, alpha_mult: float = 1.0) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = VFX_TEX_SHADER
	var t := _get_vfx_tex(tex_name)
	if t != null:
		sm.set_shader_parameter("vfx_tex", t)
	sm.set_shader_parameter("edge_color", Color(edge_col.r, edge_col.g, edge_col.b, 0.96))
	sm.set_shader_parameter("core_color", Color(core_col.r, core_col.g, core_col.b, 1.0))
	sm.set_shader_parameter("progress", 0.0)
	sm.set_shader_parameter("uv_scroll", uv_scroll)
	sm.set_shader_parameter("uv_scale", uv_scale)
	sm.set_shader_parameter("dissolve_mode", dissolve_mode)
	sm.set_shader_parameter("energy_mult", energy_mult)
	sm.set_shader_parameter("alpha_mult", alpha_mult)
	return sm


func _make_ink_mat(tex_name: String, ink_col: Color = Color(0.08, 0.02, 0.16, 0.78), dissolve_mode: float = 1.0, uv_scroll: Vector2 = Vector2.ZERO) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = INK_SHADER
	var t := _get_vfx_tex(tex_name)
	if t != null:
		sm.set_shader_parameter("vfx_tex", t)
	sm.set_shader_parameter("ink_color", ink_col)
	sm.set_shader_parameter("progress", 0.0)
	sm.set_shader_parameter("uv_scroll", uv_scroll)
	sm.set_shader_parameter("dissolve_mode", dissolve_mode)
	return sm


func _make_aura_mat(primary_col: Color, secondary_col: Color, pulse_spd: float = 4.2, ring_freq: float = 14.0, energy_mult: float = 2.1, alpha: float = 0.84) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = AURA_SHADER
	sm.set_shader_parameter("primary_color", Color(primary_col.r, primary_col.g, primary_col.b, alpha))
	sm.set_shader_parameter("secondary_color", Color(secondary_col.r, secondary_col.g, secondary_col.b, 1.0))
	sm.set_shader_parameter("pulse_speed", pulse_spd)
	sm.set_shader_parameter("ring_freq", ring_freq)
	sm.set_shader_parameter("fade_alpha", 1.0)
	sm.set_shader_parameter("energy_mult", energy_mult)
	return sm


func _make_billboard_particle_mat(tex_name: String, col: Color, energy: float = 2.4, additive: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.albedo_color = Color(col.r, col.g, col.b, 0.96)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	var t := _get_vfx_tex(tex_name)
	if t != null:
		m.albedo_texture = t
	return m


func spawn_transient_light(pos: Vector3, col: Color, energy: float = 3.2, range_m: float = 4.8, life: float = 0.22) -> void:
	if _lights.size() >= 8:
		var old: Dictionary = _lights.pop_front()
		var old_n: Node = old.get("node")
		if is_instance_valid(old_n):
			old_n.queue_free()
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = range_m
	l.omni_attenuation = 1.55
	l.light_cull_mask = 3
	l.shadow_enabled = false
	add_child(l)
	_lights.append({"node": l, "age": 0.0, "life": life, "base_energy": energy})


func spawn_textured_gpu_burst(pos: Vector3, tex_name: String, col: Color, count: int = 22, speed: float = 5.8, quad_sz: Vector2 = Vector2(0.16, 0.34), life: float = 0.42, gravity_y: float = -7.5, spread: float = 165.0, additive: bool = true) -> void:
	if _particles.size() >= 12:
		var old: Dictionary = _particles.pop_front()
		var old_n: Node = old.get("node")
		if is_instance_valid(old_n):
			old_n.queue_free()
	var p := GPUParticles3D.new()
	p.position = pos
	p.amount = count
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.90
	p.emitting = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 0.45, 0.0)
	pm.spread = spread
	pm.initial_velocity_min = speed * 0.45
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0.0, gravity_y, 0.0)
	pm.damping_min = 1.8
	pm.damping_max = 4.2
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -240.0
	pm.angular_velocity_max = 240.0
	pm.scale_min = 0.55
	pm.scale_max = 1.35
	pm.color = Color(col.r, col.g, col.b, 1.0)
	p.process_material = pm

	var qm := QuadMesh.new()
	qm.size = quad_sz
	qm.material = _make_billboard_particle_mat(tex_name, col, 2.5 if additive else 1.15, additive)
	p.draw_pass_1 = qm

	add_child(p)
	_particles.append({"node": p, "age": 0.0, "life": life + 0.18})


func spawn_mesh_afterimage(snapshots: Array[Dictionary], col: Color, life: float = 0.26) -> void:
	"""Spawn authentic ZZZ translucent glowing 3D character mesh silhouette afterimages!"""
	if snapshots.is_empty():
		return
	if _ghosts.size() >= 10:
		var old: Dictionary = _ghosts.pop_front()
		var old_n: Node = old.get("node")
		if is_instance_valid(old_n):
			old_n.queue_free()

	var root := Node3D.new()
	add_child(root)
	var mats: Array[ShaderMaterial] = []
	for snap in snapshots:
		var m_res: Mesh = snap.get("mesh")
		if m_res == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = m_res
		mi.global_transform = snap.get("transform", Transform3D.IDENTITY)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var gm := ShaderMaterial.new()
		gm.shader = GHOST_SHADER
		gm.set_shader_parameter("ghost_color", Color(col.r, col.g, col.b, 0.72))
		gm.set_shader_parameter("rim_color", Color(1.0, 0.96, 0.88, 1.0))
		gm.set_shader_parameter("fade_alpha", 0.88)
		gm.set_shader_parameter("energy_mult", 1.85)
		mi.material_override = gm
		root.add_child(mi)
		mats.append(gm)
	_ghosts.append({"node": root, "mats": mats, "age": 0.0, "life": life})


func _orient_to_dir(node: Node3D, fwd: Vector3) -> void:
	var h := Vector3(fwd.x, 0.0, fwd.z)
	if h.length_squared() < 0.0001:
		h = Vector3.RIGHT
	h = h.normalized()
	node.rotation.y = atan2(-h.z, h.x)


func spawn_charge_gather(pos: Vector3, col: Color, is_super: bool = false) -> void:
	"""Stage 1 Anticipation: Imploding energy gather ring + crisp starburst flash before explosion!"""
	var root_fx := Node3D.new()
	root_fx.position = pos
	add_child(root_fx)

	var ring := MeshInstance3D.new()
	ring.mesh = MeshFactory.get_ground_disc(1.45 if is_super else 0.95)
	ring.rotation_degrees.x = 90.0
	ring.material_override = _make_tex_mat("vfx_shock_ring.png", col, Color(1.0, 0.98, 0.92), 0.0, 2.4)
	root_fx.add_child(ring)

	var glint := MeshInstance3D.new()
	glint.mesh = MeshFactory.get_crossed_starburst(0.85 if is_super else 0.52)
	glint.material_override = _make_tex_mat("vfx_starburst.png", col, Color(1.0, 1.0, 0.95), 0.0, 3.0)
	root_fx.add_child(glint)

	spawn_transient_light(pos, col, 2.8 if is_super else 1.8, 4.2, 0.18)
	_effects.append({
		"node": root_fx, "age": 0.0, "life": 0.22 if is_super else 0.15,
		"scale_from": 1.85 if is_super else 1.55, "scale_to": 0.22, "spin": 9.5, "vel": Vector3.ZERO,
	})


func spawn_ground_crack(pos: Vector3, col: Color, diameter: float = 2.0, life: float = 0.55) -> void:
	var root_fx := Node3D.new()
	root_fx.position = Vector3(pos.x, 0.032, pos.z)
	root_fx.rotation.y = randf_range(0.0, TAU)
	add_child(root_fx)

	var disc := MeshInstance3D.new()
	disc.mesh = MeshFactory.get_ground_disc(diameter)
	disc.material_override = _make_tex_mat("vfx_shock_ring.png", col, Color(1.0, 0.97, 0.90), 2.0, 2.2)
	root_fx.add_child(disc)

	_effects.append({
		"node": root_fx, "age": 0.0, "life": life,
		"scale_from": 0.45, "scale_to": 1.38, "spin": 0.0, "vel": Vector3.ZERO,
	})


func spawn_limb_trail(origin: Vector3, fwd: Vector3, col: Color, kind: String = "kick") -> void:
	"""Razor-sharp procedural Crescent Blade Fan + calligraphic brush stroke shader!"""
	var root_fx := Node3D.new()
	root_fx.position = origin
	_orient_to_dir(root_fx, fwd)
	add_child(root_fx)

	var is_big := (kind == "super" or kind == "special")
	var fan_mesh := MeshFactory.get_crescent_fan(215.0 if is_big else 195.0, 0.46, 1.32 if is_big else 1.06, 28, 0.16)

	var blade := MeshInstance3D.new()
	blade.mesh = fan_mesh
	if kind == "low_kick":
		blade.position = Vector3(0.32, 0.22, 0.0)
		blade.rotation_degrees = Vector3(6.0, 0.0, 8.0)
	elif kind == "overhead":
		blade.position = Vector3(0.45, 1.12, 0.0)
		blade.rotation_degrees = Vector3(88.0, 0.0, -28.0)
	elif kind == "punch2":
		blade.position = Vector3(0.38, 1.02, 0.0)
		blade.rotation_degrees = Vector3(-16.0, 0.0, 12.0)
	elif kind == "super":
		blade.position = Vector3(0.50, 1.06, 0.0)
		blade.rotation_degrees = Vector3(44.0, 0.0, -20.0)
	else:
		blade.position = Vector3(0.42, 0.98, 0.0)
		blade.rotation_degrees = Vector3(22.0, 0.0, 16.0)
	blade.material_override = _make_tex_mat("vfx_slash_brush.png", col, Color(1.0, 0.98, 0.92), 1.0, 3.0 if is_big else 2.5, Vector2(-1.4, 0.0))
	root_fx.add_child(blade)

	# ZZZ / Strive Dark-Ink Contrast Underlay behind the bright additive slash (pops razor-sharp even in bright daylight stages!)
	var ink_blade := MeshInstance3D.new()
	ink_blade.mesh = fan_mesh
	ink_blade.position = blade.position + Vector3(0.0, -0.022, 0.0)
	ink_blade.rotation_degrees = blade.rotation_degrees
	ink_blade.scale = Vector3(1.08, 1.08, 1.08)
	ink_blade.material_override = _make_ink_mat("vfx_slash_brush.png", Color(0.07, 0.02, 0.14, 0.72), 1.0, Vector2(-1.4, 0.0))
	root_fx.add_child(ink_blade)

	# Secondary inner razor-white highlight arc for authentic anime double-blade depth!
	var inner_blade := MeshInstance3D.new()
	inner_blade.mesh = MeshFactory.get_crescent_fan(185.0, 0.62, 1.16 if is_big else 0.96, 24, 0.08)
	inner_blade.position = blade.position
	inner_blade.rotation_degrees = blade.rotation_degrees + Vector3(8.0, 0.0, -6.0)
	inner_blade.material_override = _make_tex_mat("vfx_slash_brush.png", Color(1.0, 0.96, 0.90), col, 1.0, 2.8, Vector2(-2.2, 0.0), Vector2.ONE, 0.82)
	root_fx.add_child(inner_blade)

	if is_big:
		spawn_transient_light(origin + fwd.normalized() * 0.65 + Vector3(0.0, 1.0, 0.0), col, 3.2 if kind == "super" else 2.2, 4.8, 0.24)

	var hdir := Vector3(fwd.x, 0.0, fwd.z).normalized()
	_effects.append({
		"node": root_fx, "age": 0.0, "life": 0.28 if is_big else 0.22,
		"scale_from": 0.78, "scale_to": 1.30 if is_big else 1.22, "spin": 0.0,
		"vel": hdir * 1.4,
	})


func spawn_wall_break_debris(pos: Vector3, accent_col: Color = Color(0.58, 0.88, 1.0)) -> void:
	spawn_transient_light(pos + Vector3(0.0, 1.1, 0.0), accent_col, 4.8, 7.5, 0.38)
	spawn_ground_crack(pos, accent_col, 3.2, 0.75)
	spawn_textured_gpu_burst(pos + Vector3(0.0, 1.0, 0.0), "vfx_spark_streak.png", accent_col, 34, 7.6, Vector2(0.14, 0.38), 0.52)
	for i in range(18):
		var sh := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(randf_range(0.10, 0.26), randf_range(0.08, 0.22), randf_range(0.03, 0.07))
		sh.mesh = bx
		sh.position = pos + Vector3(randf_range(-0.6, 0.6), randf_range(0.5, 2.1), randf_range(-0.6, 0.6))
		sh.rotation = Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU))
		var m := StandardMaterial3D.new()
		m.albedo_color = accent_col if (i % 3 != 0) else Color(0.92, 0.86, 0.76)
		m.emission_enabled = (i % 2 == 0)
		m.emission = accent_col
		m.emission_energy_multiplier = 1.15
		m.roughness = 0.22
		sh.material_override = m
		add_child(sh)
		var out_v := Vector3(randf_range(-4.2, 4.2), randf_range(2.6, 6.2), randf_range(-4.2, 4.2))
		_debris.append({
			"node": sh,
			"vel": out_v,
			"rot_vel": Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0)),
			"age": 0.0,
			"life": randf_range(0.85, 1.35),
		})


func spawn_puddle_splash(pos: Vector3) -> void:
	var root_fx := Node3D.new()
	root_fx.position = Vector3(pos.x, 0.035, pos.z)
	add_child(root_fx)
	var disc := MeshInstance3D.new()
	disc.mesh = MeshFactory.get_ground_disc(0.62)
	disc.material_override = _make_tex_mat("vfx_shock_ring.png", Color(0.58, 0.88, 1.0), Color(0.92, 0.98, 1.0), 2.0, 1.8)
	root_fx.add_child(disc)
	_effects.append({
		"node": root_fx, "age": 0.0, "life": 0.28,
		"scale_from": 0.45, "scale_to": 1.65, "spin": 0.8, "vel": Vector3.ZERO,
	})


func spawn_speed_afterimage(pos: Vector3, fwd: Vector3, col: Color = Color(1.0, 0.82, 0.24)) -> void:
	# Fallback ribbon flare if called without full 3D mesh snapshot
	spawn_limb_trail(pos, fwd, col, "punch2")


func spawn_bollinger_zone(owner_idx: int, pos: Vector3) -> void:
	"""Mochiko Holographic Hexagonal Bollinger Slow Field (bespoke hex rune decal + Fresnel scan barrier)."""
	for i in range(_zones.size() - 1, -1, -1):
		if int(_zones[i]["owner_idx"]) == owner_idx:
			if is_instance_valid(_zones[i]["node"]):
				(_zones[i]["node"] as Node).queue_free()
			_zones.remove_at(i)

	var node := Node3D.new()
	node.position = Vector3(pos.x, 0.036, pos.z)
	add_child(node)

	# High-precision hexagonal Bollinger holographic rune floor projection!
	var rune := MeshInstance3D.new()
	rune.mesh = MeshFactory.get_ground_disc(3.35)
	rune.material_override = _make_tex_mat("vfx_hex_rune.png", Color(0.64, 0.42, 1.0), Color(0.32, 0.96, 1.0), 0.0, 2.3)
	node.add_child(rune)

	# Counter-rotating inner tech seal
	var inner_rune := MeshInstance3D.new()
	inner_rune.mesh = MeshFactory.get_ground_disc(2.10)
	inner_rune.position.y = 0.015
	inner_rune.material_override = _make_tex_mat("vfx_hex_rune.png", Color(0.28, 0.94, 1.0), Color(1.0, 0.98, 1.0), 0.0, 2.0, Vector2.ZERO, Vector2.ONE, 0.72)
	node.add_child(inner_rune)

	# Translucent Fresnel holographic cylinder perimeter
	var skirt := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.60
	cyl.bottom_radius = 1.60
	cyl.height = 0.50
	cyl.cap_top = false
	cyl.cap_bottom = false
	skirt.mesh = cyl
	skirt.position = Vector3(0.0, 0.25, 0.0)
	skirt.material_override = _make_aura_mat(Color(0.58, 0.36, 1.0), Color(0.24, 0.94, 1.0), 3.6, 14.0, 1.6, 0.42)
	node.add_child(skirt)

	var z_light := OmniLight3D.new()
	z_light.position = Vector3(0.0, 0.48, 0.0)
	z_light.light_color = Color(0.54, 0.44, 1.0)
	z_light.light_energy = 2.0
	z_light.omni_range = 4.5
	z_light.light_cull_mask = 3
	node.add_child(z_light)

	_zones.append({
		"owner_idx": owner_idx,
		"node": node,
		"inner": inner_rune,
		"pos": Vector3(pos.x, 0.0, pos.z),
		"radius": 1.65,
		"age": 0.0,
		"life": 4.8,
	})


func is_inside_enemy_bollinger_zone(actor_idx: int, world_pos: Vector3) -> bool:
	for z in _zones:
		if int(z["owner_idx"]) != actor_idx:
			var zp: Vector3 = z["pos"]
			if Vector2(world_pos.x - zp.x, world_pos.z - zp.z).length() <= float(z["radius"]):
				return true
	return false


func spawn_affiliate_trap(owner_idx: int, pos: Vector3, move_data: Dictionary) -> void:
	"""Yasuko Crimson Hazard Warning Floor Trap Rune!"""
	for i in range(_traps.size() - 1, -1, -1):
		if int(_traps[i]["owner_idx"]) == owner_idx:
			if is_instance_valid(_traps[i]["node"]):
				(_traps[i]["node"] as Node).queue_free()
			_traps.remove_at(i)

	var node := Node3D.new()
	node.position = Vector3(pos.x, 0.038, pos.z)
	add_child(node)

	var hazard := MeshInstance3D.new()
	hazard.mesh = MeshFactory.get_ground_disc(1.76)
	hazard.material_override = _make_tex_mat("vfx_warning_trap.png", Color(1.0, 0.20, 0.36), Color(1.0, 0.88, 0.26), 0.0, 2.5)
	node.add_child(hazard)

	var t_light := OmniLight3D.new()
	t_light.position = Vector3(0.0, 0.35, 0.0)
	t_light.light_color = Color(1.0, 0.24, 0.38)
	t_light.light_energy = 1.8
	t_light.omni_range = 3.2
	t_light.light_cull_mask = 3
	node.add_child(t_light)

	_traps.append({
		"owner_idx": owner_idx,
		"node": node,
		"pos": Vector3(pos.x, 0.0, pos.z),
		"radius": 0.96,
		"arm_time": 0.35,
		"age": 0.0,
		"life": 6.5,
		"move": move_data,
	})


func spawn_hit_spark(pos: Vector3, style: String, is_block: bool, is_counter: bool = false) -> void:
	"""Stage 2 Impact Explosion: 3D Crossed Anime Starburst + Shockwave Ring + Ground Crack + Textured GPU Particles!"""
	var root_fx := Node3D.new()
	root_fx.position = pos
	add_child(root_fx)

	var col_main := Color(1.0, 0.44, 0.76)
	var col_core := Color(1.0, 0.98, 0.92)
	var extra_tex := ""
	if is_block:
		col_main = Color(0.28, 0.84, 1.0)
		col_core = Color(0.88, 0.98, 1.0)
	elif is_counter:
		col_main = Color(1.0, 0.20, 0.32)
		col_core = Color(1.0, 0.94, 0.36)
	elif style == "hit_violet" or style == "mochiko_bollinger":
		col_main = Color(0.68, 0.42, 1.0)
	elif style == "hit_gold" or style == "mebuki_flurry":
		col_main = Color(1.0, 0.80, 0.18)
		extra_tex = "vfx_coin_yen.png"
	elif style == "hit_crimson" or style == "yasuko_chop":
		col_main = Color(1.0, 0.20, 0.34)
	elif style == "hit_heavy":
		col_main = Color(1.0, 0.42, 0.22)
	elif style == "hit_pink" or style == "kurumi_shoryu":
		extra_tex = "vfx_petal.png"

	# Dynamic colored hit flash reflecting off Layer-1 PBR floor & walls!
	spawn_transient_light(
		pos,
		col_main,
		4.6 if is_counter else (2.4 if is_block else 3.4),
		5.8 if is_counter else 4.4,
		0.24 if is_counter else 0.18
	)

	if is_block:
		# High-tech Hexagonal Guard Barrier Wall!
		var shield := MeshInstance3D.new()
		shield.mesh = MeshFactory.get_ground_disc(1.25)
		shield.rotation_degrees = Vector3(90.0, randf_range(-20.0, 20.0), 0.0)
		shield.material_override = _make_tex_mat("vfx_hex_rune.png", col_main, col_core, 2.0, 2.6)
		root_fx.add_child(shield)
		spawn_textured_gpu_burst(pos, "vfx_spark_streak.png", col_main, 14, 4.6, Vector2(0.10, 0.28), 0.28)
	else:
		# Dark-Ink Anime Impact Backing (makes bright starbursts POP on both dark neon & bright cafe stages!)
		var ink_star := MeshInstance3D.new()
		ink_star.mesh = MeshFactory.get_crossed_starburst(1.68 if is_counter else 1.22)
		ink_star.material_override = _make_ink_mat("vfx_starburst.png", Color(0.06, 0.01, 0.12, 0.68), 2.0)
		root_fx.add_child(ink_star)

		# 3D Crossed Anime Impact Starburst (crisp 4/8-point cross flash from EVERY angle!)
		var star := MeshInstance3D.new()
		star.mesh = MeshFactory.get_crossed_starburst(1.55 if is_counter else 1.12)
		star.rotation = Vector3(randf_range(-0.3, 0.3), randf_range(0.0, TAU), randf_range(-0.3, 0.3))
		star.material_override = _make_tex_mat("vfx_starburst.png", col_main, col_core, 2.0, 3.3 if is_counter else 2.8)
		root_fx.add_child(star)

		# Tilted kinetic air-pressure shock ring
		var ring := MeshInstance3D.new()
		ring.mesh = MeshFactory.get_ground_disc(1.48 if is_counter else 1.08)
		ring.rotation_degrees = Vector3(randf_range(65.0, 105.0), randf_range(0.0, 180.0), 0.0)
		ring.material_override = _make_tex_mat("vfx_shock_ring.png", col_main, col_core, 2.0, 2.5)
		root_fx.add_child(ring)

		# Textured razor needle GPU spark burst + theme particles (Sakura Petals / Yen Coins)!
		spawn_textured_gpu_burst(pos, "vfx_spark_streak.png", col_core if is_counter else col_main, 26 if is_counter else 18, 7.2 if is_counter else 5.6, Vector2(0.11, 0.34), 0.36)
		if extra_tex != "":
			spawn_textured_gpu_burst(pos, extra_tex, col_main, 10 if is_counter else 6, 4.2, Vector2(0.15, 0.15), 0.56, -4.2, 160.0, extra_tex != "vfx_coin_yen.png")
		if is_counter or style == "hit_heavy":
			spawn_ground_crack(pos, col_main, 2.2 if is_counter else 1.55, 0.48)

	_effects.append({
		"node": root_fx,
		"age": 0.0,
		"life": 0.24 if is_block else (0.34 if is_counter else 0.26),
		"scale_from": 0.42,
		"scale_to": 1.62 if is_counter else (1.32 if is_block else 1.40),
		"spin": 2.4 if not is_block else 1.4,
		"vel": Vector3.ZERO,
	})


func spawn_signature_vfx(style: String, origin: Vector3, fwd: Vector3) -> void:
	"""4 Bespoke Heroine Signature VFX Themes (Zero Primitive Torus/Cylinder Look!)."""
	var root_fx := Node3D.new()
	root_fx.position = origin
	_orient_to_dir(root_fx, fwd)
	add_child(root_fx)

	var hdir := Vector3(fwd.x, 0.0, fwd.z).normalized()

	if style == "kurumi_shoryu" or style == "super_kurumi":
		# KURUMI: Sakura-Electric Rising Spiral Tornado + Sweeping K-Line Crescent Blades + Sakura Petals & K-Line Glyphs!
		var is_sup := (style == "super_kurumi")
		var c1 := Color(1.0, 0.32, 0.64) if is_sup else Color(0.18, 0.98, 0.62)
		var c2 := Color(0.24, 1.0, 0.72) if is_sup else Color(1.0, 0.44, 0.76)
		spawn_transient_light(origin + hdir * 0.5 + Vector3(0.0, 1.2, 0.0), c1, 4.8 if is_sup else 3.4, 6.8, 0.44)
		spawn_ground_crack(origin + hdir * 0.45, c1, 2.8 if is_sup else 2.0, 0.60)
		spawn_textured_gpu_burst(origin + hdir * 0.45 + Vector3(0.0, 0.9, 0.0), "vfx_kline_glyph.png", c1, 24 if is_sup else 14, 5.4, Vector2(0.16, 0.32), 0.62, 2.4, 85.0)
		spawn_textured_gpu_burst(origin + hdir * 0.45 + Vector3(0.0, 1.1, 0.0), "vfx_petal.png", Color(1.0, 0.64, 0.84), 28 if is_sup else 16, 4.8, Vector2(0.14, 0.14), 0.72, -2.6, 140.0, true)

		var vortex := MeshInstance3D.new()
		vortex.mesh = MeshFactory.get_spiral_vortex(3.1 if is_sup else 2.2, 0.22, 1.12 if is_sup else 0.78, 2.0)
		vortex.position = Vector3(0.45, 0.08, 0.0)
		vortex.material_override = _make_tex_mat("vfx_slash_brush.png", c1, Color(1.0, 0.98, 0.94), 0.0, 2.8 if is_sup else 2.4, Vector2(1.4, -2.6), Vector2(2.0, 1.5))
		root_fx.add_child(vortex)

		for k in range(3 if is_sup else 2):
			var fan := MeshInstance3D.new()
			fan.mesh = MeshFactory.get_crescent_fan(220.0, 0.36 + float(k) * 0.14, 1.24 + float(k) * 0.18, 26, 0.22)
			fan.position = Vector3(0.45, 0.55 + float(k) * 0.68, 0.0)
			fan.rotation_degrees = Vector3(24.0, float(k) * 120.0, 16.0)
			fan.material_override = _make_tex_mat("vfx_slash_brush.png", c1 if k % 2 == 0 else c2, Color(1.0, 0.98, 0.94), 1.0, 3.0, Vector2(-2.0, 0.0))
			root_fx.add_child(fan)

		_effects.append({
			"node": root_fx, "age": 0.0, "life": 0.52 if is_sup else 0.38,
			"scale_from": 0.68, "scale_to": 1.32 if is_sup else 1.16, "spin": 6.5,
			"vel": hdir * 0.65 + Vector3(0.0, 0.85, 0.0),
		})

	elif style == "mebuki_flurry" or style == "super_mebuki":
		# MEBUKI: Golden High-Leverage Multi-Angle Crossed Crescent Blade Barrage + Yen Coin Burst + Starbursts!
		var is_sup := (style == "super_mebuki")
		var cnt := 5 if is_sup else 3
		spawn_transient_light(origin + hdir * 0.8 + Vector3(0.0, 1.0, 0.0), Color(1.0, 0.82, 0.22), 4.6 if is_sup else 3.0, 6.2, 0.38)
		spawn_ground_crack(origin + hdir * 0.75, Color(1.0, 0.82, 0.24), 2.5 if is_sup else 1.8, 0.50)
		spawn_textured_gpu_burst(origin + hdir * 0.7 + Vector3(0.0, 1.0, 0.0), "vfx_coin_yen.png", Color(1.0, 0.86, 0.26), 28 if is_sup else 16, 6.4, Vector2(0.18, 0.18), 0.64, -7.8, 130.0, false)
		spawn_textured_gpu_burst(origin + hdir * 0.7 + Vector3(0.0, 1.0, 0.0), "vfx_spark_streak.png", Color(1.0, 0.92, 0.42), 26 if is_sup else 16, 7.6, Vector2(0.12, 0.36), 0.38)

		for i in range(cnt):
			var fan := MeshInstance3D.new()
			fan.mesh = MeshFactory.get_crescent_fan(205.0, 0.38, 1.36 if is_sup else 1.08, 26, 0.14)
			fan.position = Vector3(0.45 + float(i) * 0.22, 0.72 + float(i % 3) * 0.26, 0.0)
			fan.rotation_degrees = Vector3(-40.0 + float(i) * 28.0, float(i) * 18.0, -24.0 + float(i) * 16.0)
			var col_s := Color(1.0, 0.84, 0.20) if i % 2 == 0 else Color(1.0, 0.46, 0.16)
			fan.material_override = _make_tex_mat("vfx_slash_brush.png", col_s, Color(1.0, 0.99, 0.92), 1.0, 3.0, Vector2(-2.4, 0.0))
			root_fx.add_child(fan)

		var star := MeshInstance3D.new()
		star.mesh = MeshFactory.get_crossed_starburst(1.55 if is_sup else 1.05)
		star.position = Vector3(0.95, 1.02, 0.0)
		star.material_override = _make_tex_mat("vfx_starburst.png", Color(1.0, 0.84, 0.24), Color(1.0, 1.0, 0.94), 2.0, 3.2)
		root_fx.add_child(star)

		_effects.append({
			"node": root_fx, "age": 0.0, "life": 0.44 if is_sup else 0.32,
			"scale_from": 0.78, "scale_to": 1.32, "spin": 0.0,
			"vel": hdir * (3.4 if is_sup else 2.2),
		})

	elif style == "yasuko_chop" or style == "super_yasuko":
		# YASUKO: Wicked Crimson Ink-Brush X-Crossed Crescent Slashes + Warning Ground Crack + Sparks!
		var is_sup := (style == "super_yasuko")
		spawn_transient_light(origin + hdir * 0.75 + Vector3(0.0, 1.05, 0.0), Color(1.0, 0.18, 0.34), 4.8 if is_sup else 3.2, 6.2, 0.38)
		spawn_ground_crack(origin + hdir * 0.78, Color(1.0, 0.20, 0.36), 2.6 if is_sup else 1.8, 0.56)
		spawn_textured_gpu_burst(origin + hdir * 0.75 + Vector3(0.0, 1.0, 0.0), "vfx_spark_streak.png", Color(1.0, 0.22, 0.38), 30 if is_sup else 18, 7.0, Vector2(0.13, 0.38), 0.42)

		var angles := [Vector3(82.0, 0.0, -34.0), Vector3(-76.0, 0.0, 34.0)] if is_sup else [Vector3(84.0, 0.0, -30.0)]
		for a_deg in angles:
			var blade := MeshInstance3D.new()
			blade.mesh = MeshFactory.get_crescent_fan(220.0 if is_sup else 195.0, 0.42, 1.45 if is_sup else 1.15, 28, 0.18)
			blade.position = Vector3(0.62, 1.06, 0.0)
			blade.rotation_degrees = a_deg
			blade.material_override = _make_tex_mat("vfx_slash_brush.png", Color(1.0, 0.16, 0.32), Color(1.0, 0.92, 0.94), 1.0, 3.2, Vector2(-2.2, 0.0))
			root_fx.add_child(blade)

		var star := MeshInstance3D.new()
		star.mesh = MeshFactory.get_crossed_starburst(1.65 if is_sup else 1.10)
		star.position = Vector3(0.86, 1.02, 0.0)
		star.material_override = _make_tex_mat("vfx_starburst.png", Color(1.0, 0.20, 0.38), Color(1.0, 0.96, 0.92), 2.0, 3.2)
		root_fx.add_child(star)

		_effects.append({
			"node": root_fx, "age": 0.0, "life": 0.44 if is_sup else 0.30,
			"scale_from": 0.68, "scale_to": 1.38 if is_sup else 1.16, "spin": 0.0,
			"vel": hdir * 1.8 + Vector3(0.0, -0.22, 0.0),
		})

	elif style == "super_mochiko":
		# MOCHIKO: Triple-Rail Holographic Bollinger Railgun + Hexagonal Muzzle Portal + Spiral Energy Sheath!
		spawn_transient_light(origin + hdir * 1.8 + Vector3(0.0, 1.1, 0.0), Color(0.64, 0.44, 1.0), 5.4, 8.0, 0.50)
		spawn_textured_gpu_burst(origin + hdir * 1.4 + Vector3(0.0, 1.1, 0.0), "vfx_spark_streak.png", Color(0.30, 0.96, 1.0), 36, 7.6, Vector2(0.13, 0.40), 0.48)

		# Holographic Hex Portal Muzzle in front of Mochiko's palms
		var portal := MeshInstance3D.new()
		portal.mesh = MeshFactory.get_ground_disc(1.75)
		portal.position = Vector3(0.75, 1.08, 0.0)
		portal.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		portal.material_override = _make_tex_mat("vfx_hex_rune.png", Color(0.68, 0.42, 1.0), Color(0.32, 0.98, 1.0), 0.0, 3.0)
		root_fx.add_child(portal)

		# Horizontal Spiral Vortex Cannon Sheath!
		var cannon := MeshInstance3D.new()
		cannon.mesh = MeshFactory.get_spiral_vortex(4.2, 0.16, 0.58, 3.0)
		cannon.position = Vector3(0.75, 1.08, 0.0)
		cannon.rotation_degrees = Vector3(0.0, 0.0, -90.0)
		cannon.material_override = _make_tex_mat("vfx_slash_brush.png", Color(0.66, 0.42, 1.0), Color(0.32, 0.98, 1.0), 0.0, 3.0, Vector2(1.5, -3.5), Vector2(2.0, 2.0))
		root_fx.add_child(cannon)

		# Core blinding beam
		var core_b := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.11; cyl.bottom_radius = 0.11; cyl.height = 4.2
		core_b.mesh = cyl
		core_b.position = Vector3(2.85, 1.08, 0.0)
		core_b.rotation_degrees.z = 90.0
		core_b.material_override = _make_aura_mat(Color(0.32, 0.96, 1.0), Color(1.0, 1.0, 1.0), 10.0, 22.0, 3.0, 0.92)
		root_fx.add_child(core_b)

		_effects.append({
			"node": root_fx, "age": 0.0, "life": 0.52,
			"scale_from": 0.85, "scale_to": 1.18, "spin": 0.0, "vel": Vector3.ZERO,
		})


func spawn_nanpin_flash(pos: Vector3) -> void:
	spawn_transient_light(pos + Vector3(0.0, 1.0, 0.0), Color(1.0, 0.84, 0.24), 4.4, 6.8, 0.34)
	spawn_ground_crack(pos, Color(1.0, 0.84, 0.24), 2.5, 0.52)
	spawn_textured_gpu_burst(pos + Vector3(0.0, 1.0, 0.0), "vfx_spark_streak.png", Color(1.0, 0.88, 0.32), 26, 6.6, Vector2(0.12, 0.34), 0.38)
	var root_fx := Node3D.new()
	root_fx.position = pos + Vector3(0.0, 0.98, 0.0)
	add_child(root_fx)

	var star := MeshInstance3D.new()
	star.mesh = MeshFactory.get_crossed_starburst(1.85)
	star.material_override = _make_tex_mat("vfx_starburst.png", Color(1.0, 0.82, 0.22), Color(1.0, 0.99, 0.92), 2.0, 3.2)
	root_fx.add_child(star)

	var ring := MeshInstance3D.new()
	ring.mesh = MeshFactory.get_ground_disc(1.95)
	ring.material_override = _make_tex_mat("vfx_shock_ring.png", Color(1.0, 0.82, 0.22), Color(1.0, 0.98, 0.88), 2.0, 2.8)
	root_fx.add_child(ring)

	_effects.append({
		"node": root_fx, "age": 0.0, "life": 0.34,
		"scale_from": 0.45, "scale_to": 1.85, "spin": 4.8, "vel": Vector3.ZERO,
	})


func spawn_dodge_trail(pos: Vector3, col: Color) -> void:
	var root_fx := Node3D.new()
	root_fx.position = Vector3(pos.x, 0.05, pos.z)
	add_child(root_fx)
	var ring := MeshInstance3D.new()
	ring.mesh = MeshFactory.get_ground_disc(1.15)
	ring.material_override = _make_tex_mat("vfx_shock_ring.png", col, Color(0.95, 0.98, 1.0), 2.0, 2.2)
	root_fx.add_child(ring)
	_effects.append({
		"node": root_fx, "age": 0.0, "life": 0.24,
		"scale_from": 0.55, "scale_to": 1.48, "spin": 2.2, "vel": Vector3.ZERO,
	})


func spawn_just_guard_ring(pos: Vector3) -> void:
	spawn_transient_light(pos + Vector3(0.0, 1.0, 0.0), Color(0.32, 0.96, 1.0), 4.2, 6.0, 0.30)
	spawn_textured_gpu_burst(pos + Vector3(0.0, 1.0, 0.0), "vfx_spark_streak.png", Color(0.36, 0.98, 1.0), 24, 6.2, Vector2(0.11, 0.34), 0.36)
	var root_fx := Node3D.new()
	root_fx.position = pos + Vector3(0.0, 1.0, 0.0)
	add_child(root_fx)

	var hex := MeshInstance3D.new()
	hex.mesh = MeshFactory.get_ground_disc(1.65)
	hex.rotation_degrees.x = 90.0
	hex.material_override = _make_tex_mat("vfx_hex_rune.png", Color(0.28, 0.96, 1.0), Color(1.0, 1.0, 1.0), 2.0, 3.0)
	root_fx.add_child(hex)

	var star := MeshInstance3D.new()
	star.mesh = MeshFactory.get_crossed_starburst(1.40)
	star.material_override = _make_tex_mat("vfx_starburst.png", Color(0.30, 0.96, 1.0), Color(1.0, 1.0, 1.0), 2.0, 3.2)
	root_fx.add_child(star)

	_effects.append({
		"node": root_fx, "age": 0.0, "life": 0.36,
		"scale_from": 0.45, "scale_to": 1.85, "spin": 4.2, "vel": Vector3.ZERO,
	})


func spawn_guard_crush(pos: Vector3) -> void:
	spawn_transient_light(pos + Vector3(0.0, 1.0, 0.0), Color(1.0, 0.24, 0.46), 5.0, 6.8, 0.38)
	spawn_ground_crack(pos, Color(1.0, 0.26, 0.48), 2.4, 0.58)
	spawn_textured_gpu_burst(pos + Vector3(0.0, 1.0, 0.0), "vfx_spark_streak.png", Color(1.0, 0.36, 0.52), 34, 7.2, Vector2(0.14, 0.38), 0.46)
	var root_fx := Node3D.new()
	root_fx.position = pos + Vector3(0.0, 1.0, 0.0)
	add_child(root_fx)

	var star := MeshInstance3D.new()
	star.mesh = MeshFactory.get_crossed_starburst(2.1)
	star.material_override = _make_tex_mat("vfx_starburst.png", Color(1.0, 0.22, 0.44), Color(1.0, 0.92, 0.42), 2.0, 3.4)
	root_fx.add_child(star)

	var ring := MeshInstance3D.new()
	ring.mesh = MeshFactory.get_ground_disc(2.2)
	ring.rotation_degrees.x = 90.0
	ring.material_override = _make_tex_mat("vfx_shock_ring.png", Color(1.0, 0.26, 0.48), Color(1.0, 0.94, 0.52), 2.0, 3.0)
	root_fx.add_child(ring)

	_effects.append({
		"node": root_fx, "age": 0.0, "life": 0.44,
		"scale_from": 0.55, "scale_to": 2.05, "spin": 3.5, "vel": Vector3.ZERO,
	})


func spawn_wall_splat(pos: Vector3) -> void:
	spawn_transient_light(pos + Vector3(0.0, 1.0, 0.0), Color(1.0, 0.62, 0.22), 3.8, 5.6, 0.30)
	spawn_ground_crack(pos, Color(1.0, 0.62, 0.22), 2.2, 0.52)
	spawn_textured_gpu_burst(pos + Vector3(0.0, 1.0, 0.0), "vfx_spark_streak.png", Color(1.0, 0.72, 0.28), 24, 6.2, Vector2(0.12, 0.34), 0.36)
	var root_fx := Node3D.new()
	root_fx.position = pos + Vector3(0.0, 1.0, 0.0)
	add_child(root_fx)
	var ring := MeshInstance3D.new()
	ring.mesh = MeshFactory.get_ground_disc(1.85)
	ring.rotation_degrees.x = 90.0
	ring.material_override = _make_tex_mat("vfx_shock_ring.png", Color(1.0, 0.62, 0.22), Color(1.0, 0.96, 0.74), 2.0, 2.8)
	root_fx.add_child(ring)
	_effects.append({
		"node": root_fx, "age": 0.0, "life": 0.36,
		"scale_from": 0.45, "scale_to": 1.95, "spin": 2.5, "vel": Vector3.ZERO,
	})


func spawn_phase2_surge(pos: Vector3, col: Color) -> void:
	spawn_transient_light(pos + Vector3(0.0, 1.4, 0.0), col, 5.6, 8.5, 0.58)
	spawn_ground_crack(pos, col, 3.6, 0.80)
	spawn_textured_gpu_burst(pos + Vector3(0.0, 1.1, 0.0), "vfx_spark_streak.png", col, 40, 8.0, Vector2(0.14, 0.42), 0.60)
	var root_fx := Node3D.new()
	root_fx.position = pos
	add_child(root_fx)

	var vortex := MeshInstance3D.new()
	vortex.mesh = MeshFactory.get_spiral_vortex(3.6, 0.42, 1.45, 2.2)
	vortex.material_override = _make_tex_mat("vfx_slash_brush.png", col, Color(1.0, 0.92, 0.46), 0.0, 2.8, Vector2(1.2, -2.4), Vector2(2.0, 1.5))
	root_fx.add_child(vortex)

	var star := MeshInstance3D.new()
	star.mesh = MeshFactory.get_crossed_starburst(2.4)
	star.position = Vector3(0.0, 1.25, 0.0)
	star.material_override = _make_tex_mat("vfx_starburst.png", col, Color(1.0, 0.98, 0.88), 2.0, 3.2)
	root_fx.add_child(star)

	_effects.append({
		"node": root_fx, "age": 0.0, "life": 0.68,
		"scale_from": 0.55, "scale_to": 1.65, "spin": 5.5, "vel": Vector3(0.0, 0.35, 0.0),
	})


func spawn_dust(pos: Vector3) -> void:
	var root_fx := Node3D.new()
	root_fx.position = Vector3(pos.x, 0.036, pos.z)
	add_child(root_fx)
	var disc := MeshInstance3D.new()
	disc.mesh = MeshFactory.get_ground_disc(0.88)
	disc.material_override = _make_tex_mat("vfx_shock_ring.png", Color(0.85, 0.86, 0.94), Color(1.0, 1.0, 1.0), 2.0, 1.2, Vector2.ZERO, Vector2.ONE, 0.55)
	root_fx.add_child(disc)
	_effects.append({
		"node": root_fx, "age": 0.0, "life": 0.24,
		"scale_from": 0.45, "scale_to": 1.45, "spin": 0.6, "vel": Vector3.ZERO,
	})


func spawn_bollinger_projectile(owner_idx: int, pos: Vector3, dir_3d: Vector3, move_data: Dictionary) -> void:
	"""Mochiko Holographic Bollinger Energy Orb (3D Starburst Core + Orbiting Crescent Energy Arcs + Dynamic Floor Light!)."""
	var node := Node3D.new()
	node.position = pos
	add_child(node)

	var core := MeshInstance3D.new()
	core.mesh = MeshFactory.get_crossed_starburst(0.76)
	core.material_override = _make_tex_mat("vfx_starburst.png", Color(0.70, 0.42, 1.0), Color(0.32, 0.98, 1.0), 0.0, 3.0)
	node.add_child(core)

	var hex_ring := MeshInstance3D.new()
	hex_ring.mesh = MeshFactory.get_ground_disc(0.84)
	hex_ring.rotation_degrees = Vector3(65.0, 0.0, 20.0)
	hex_ring.material_override = _make_tex_mat("vfx_hex_rune.png", Color(0.28, 0.94, 1.0), Color(1.0, 0.98, 1.0), 0.0, 2.6)
	node.add_child(hex_ring)

	for tilt in [-42.0, 42.0]:
		var arc := MeshInstance3D.new()
		arc.mesh = MeshFactory.get_crescent_fan(240.0, 0.26, 0.46, 20, 0.06)
		arc.rotation_degrees = Vector3(tilt, 0.0, tilt * 0.5)
		arc.material_override = _make_tex_mat("vfx_slash_brush.png", Color(0.72, 0.44, 1.0), Color(0.32, 0.98, 1.0), 0.0, 2.6, Vector2(-2.2, 0.0))
		node.add_child(arc)

	var pl := OmniLight3D.new()
	pl.light_color = Color(0.58, 0.50, 1.0)
	pl.light_energy = 2.6
	pl.omni_range = 4.0
	pl.light_cull_mask = 3
	node.add_child(pl)

	var hdir := Vector3(dir_3d.x, 0.0, dir_3d.z).normalized()
	_projectiles.append({
		"owner_idx": owner_idx,
		"node": node,
		"pos": pos,
		"vel": hdir * float(move_data.get("proj_speed", 7.4)),
		"move": move_data,
		"age": 0.0,
		"life": 1.45,
	})


func step(dt: float, fighters: Array, on_proj_hit: Callable) -> void:
	for i in range(_effects.size() - 1, -1, -1):
		var e: Dictionary = _effects[i]
		e["age"] = float(e["age"]) + dt
		var n: Node3D = e["node"]
		if not is_instance_valid(n) or float(e["age"]) >= float(e["life"]):
			if is_instance_valid(n):
				n.queue_free()
			_effects.remove_at(i)
			continue
		var t: float = clampf(float(e["age"]) / float(e["life"]), 0.0, 1.0)
		var sc: float = lerpf(float(e["scale_from"]), float(e["scale_to"]), 1.0 - pow(1.0 - t, 2.4))
		n.scale = Vector3.ONE * sc
		n.position += (e["vel"] as Vector3) * dt
		if absf(float(e["spin"])) > 0.01:
			n.rotation.y += float(e["spin"]) * dt
		var fade := 1.0 - t * t
		for child in n.get_children():
			if child is MeshInstance3D and child.material_override is ShaderMaterial:
				var sm := child.material_override as ShaderMaterial
				if sm.shader == VFX_TEX_SHADER or sm.shader == INK_SHADER:
					sm.set_shader_parameter("progress", t)
				elif sm.shader == AURA_SHADER:
					sm.set_shader_parameter("fade_alpha", fade)

	# True 3D Mesh Afterimage Ghosts fade-out
	for i in range(_ghosts.size() - 1, -1, -1):
		var g: Dictionary = _ghosts[i]
		g["age"] = float(g["age"]) + dt
		var gn: Node = g["node"]
		if not is_instance_valid(gn) or float(g["age"]) >= float(g["life"]):
			if is_instance_valid(gn):
				gn.queue_free()
			_ghosts.remove_at(i)
			continue
		var gt := clampf(float(g["age"]) / float(g["life"]), 0.0, 1.0)
		var ga := pow(1.0 - gt, 1.6) * 0.88
		for gm in g["mats"]:
			if gm is ShaderMaterial:
				(gm as ShaderMaterial).set_shader_parameter("fade_alpha", ga)

	# Transient dynamic OmniLight3D fade-out
	for i in range(_lights.size() - 1, -1, -1):
		var ld: Dictionary = _lights[i]
		ld["age"] = float(ld["age"]) + dt
		var l: OmniLight3D = ld["node"]
		if not is_instance_valid(l) or float(ld["age"]) >= float(ld["life"]):
			if is_instance_valid(l):
				l.queue_free()
			_lights.remove_at(i)
			continue
		var lt := clampf(float(ld["age"]) / float(ld["life"]), 0.0, 1.0)
		l.light_energy = float(ld["base_energy"]) * pow(1.0 - lt, 1.8)

	# One-shot Textured GPUParticles3D auto-cleanup
	for i in range(_particles.size() - 1, -1, -1):
		var pd: Dictionary = _particles[i]
		pd["age"] = float(pd["age"]) + dt
		var pn: Node = pd["node"]
		if not is_instance_valid(pn) or float(pd["age"]) >= float(pd["life"]):
			if is_instance_valid(pn):
				pn.queue_free()
			_particles.remove_at(i)

	# Physical wall-break debris
	for i in range(_debris.size() - 1, -1, -1):
		var d: Dictionary = _debris[i]
		d["age"] = float(d["age"]) + dt
		var n: Node3D = d["node"]
		if not is_instance_valid(n) or float(d["age"]) >= float(d["life"]):
			if is_instance_valid(n):
				n.queue_free()
			_debris.remove_at(i)
			continue
		var v: Vector3 = d["vel"]
		v.y -= 16.5 * dt
		n.position += v * dt
		if n.position.y < 0.05:
			n.position.y = 0.05
			v.y = absf(v.y) * 0.35
			v.x *= 0.65
			v.z *= 0.65
		d["vel"] = v
		n.rotation += (d["rot_vel"] as Vector3) * dt
		var t_fade: float = clampf((float(d["age"]) - float(d["life"]) * 0.65) / maxf(0.05, float(d["life"]) * 0.35), 0.0, 1.0)
		n.scale = Vector3.ONE * (1.0 - t_fade)

	# Mochiko Holographic Bollinger Slow Zones
	for i in range(_zones.size() - 1, -1, -1):
		var z: Dictionary = _zones[i]
		z["age"] = float(z["age"]) + dt
		var n: Node3D = z["node"]
		if not is_instance_valid(n) or float(z["age"]) >= float(z["life"]):
			if is_instance_valid(n):
				n.queue_free()
			_zones.remove_at(i)
			continue
		n.rotation.y += dt * 1.15
		var inner_n: Node3D = z.get("inner")
		if is_instance_valid(inner_n):
			inner_n.rotation.y -= dt * 2.4
		var pulse := 1.0 + 0.035 * sin(float(z["age"]) * 5.5)
		n.scale = Vector3(pulse, 1.0, pulse)

	# Yasuko Crimson Warning Floor Traps
	for i in range(_traps.size() - 1, -1, -1):
		var tr: Dictionary = _traps[i]
		tr["age"] = float(tr["age"]) + dt
		var n: Node3D = tr["node"]
		if not is_instance_valid(n) or float(tr["age"]) >= float(tr["life"]):
			if is_instance_valid(n):
				n.queue_free()
			_traps.remove_at(i)
			continue
		n.rotation.y -= dt * 2.4
		var p_sc := 1.0 + 0.06 * sin(float(tr["age"]) * 9.0)
		n.scale = Vector3(p_sc, 1.0, p_sc)
		var owner_idx: int = int(tr["owner_idx"])
		var target_idx := 1 - owner_idx
		if float(tr["age"]) >= float(tr["arm_time"]) and target_idx >= 0 and target_idx < fighters.size():
			var defender = fighters[target_idx]
			if defender != null and defender.is_alive() and defender.pos_y < 0.75:
				var tp: Vector3 = tr["pos"]
				if Vector2(defender.pos_x - tp.x, defender.pos_z - tp.z).length() <= float(tr["radius"]):
					spawn_phase2_surge(tp, Color(1.0, 0.20, 0.36))
					spawn_guard_crush(tp + Vector3(0.0, 0.6, 0.0))
					on_proj_hit.call(owner_idx, target_idx, tr["move"], tp + Vector3(0.0, 0.85, 0.0))
					n.queue_free()
					_traps.remove_at(i)
					continue

	for i in range(_projectiles.size() - 1, -1, -1):
		var p: Dictionary = _projectiles[i]
		p["age"] = float(p["age"]) + dt
		var n: Node3D = p["node"]
		if not is_instance_valid(n) or float(p["age"]) >= float(p["life"]):
			if is_instance_valid(n):
				n.queue_free()
			_projectiles.remove_at(i)
			continue
		var pos: Vector3 = p["pos"]
		pos += (p["vel"] as Vector3) * dt
		p["pos"] = pos
		n.position = pos
		n.rotation.x += dt * 7.5
		n.rotation.y += dt * 5.5

		if absf(pos.x) > 6.8 or absf(pos.z) > 5.8:
			n.queue_free()
			_projectiles.remove_at(i)
			continue

		var owner_idx: int = int(p["owner_idx"])
		var target_idx := 1 - owner_idx
		if target_idx >= 0 and target_idx < fighters.size():
			var defender = fighters[target_idx]
			if defender != null and defender.is_alive():
				var d_xz := Vector2(pos.x - defender.pos_x, pos.z - defender.pos_z).length()
				var dy: float = absf(pos.y - (defender.pos_y + 0.95))
				if d_xz < 0.62 and dy < 0.78:
					on_proj_hit.call(owner_idx, target_idx, p["move"], pos)
					n.queue_free()
					_projectiles.remove_at(i)
