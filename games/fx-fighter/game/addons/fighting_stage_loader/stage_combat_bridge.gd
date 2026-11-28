class_name StageCombatBridge
extends Node
## Real-Time Combat Event Bridge for True 3D Fighting Game Stages.
## Connects any 3D/2.5D fighting controller to stage responses:
##   - Super Flash dramatic Layer-1 darken + Layer-2 fighter spotlight
##   - 3D Arena Polygon containment + Wall Splat / Wall Break detection
##   - Surface Material queries (wet_asphalt / water_puddle / metal_grate) for SFX & VFX
##   - Heavy hit / ground slam impact shake & local light burst

signal wall_splat_triggered(boundary_id: String, hit_pos: Vector3, normal: Vector3)
signal wall_break_triggered(boundary_id: String, target_area: String)

var stage_bundle: Dictionary = {}
var super_flash_active: bool = false
var broken_boundaries: Dictionary = {}
var _time: float = 0.0
var _shake_amp: float = 0.0


func bind_stage(loaded_bundle: Dictionary) -> void:
	stage_bundle = loaded_bundle
	broken_boundaries.clear()
	super_flash_active = false


func _process(delta: float) -> void:
	_time += delta
	if _shake_amp > 0.001:
		_shake_amp = max(0.0, _shake_amp - delta * 3.5)

	# Subtle neon flicker on stage lights with flicker_hz > 0
	var lights_root: Node3D = stage_bundle.get("stage_lights_root")
	if lights_root != null:
		var dim := 1.0
		if super_flash_active:
			dim = float(stage_bundle.get("lighting", {}).get("fighter_light_rig", {}).get("super_flash_stage_dim", 0.22))
		for c in lights_root.get_children():
			if c is Light3D:
				var base_e := float(c.get_meta("base_energy", c.light_energy))
				var fhz := float(c.get_meta("flicker_hz", 0.0))
				var flick := 1.0
				if fhz > 0.01:
					flick = 0.88 + 0.12 * sin(_time * fhz * TAU) * cos(_time * fhz * 2.7)
				c.light_energy = base_e * flick * dim


func trigger_super_flash(active: bool) -> void:
	super_flash_active = active
	var we: WorldEnvironment = stage_bundle.get("world_env")
	if we != null and we.environment != null:
		var base_amb := float(stage_bundle.get("lighting", {}).get("environment", {}).get("ambient_energy", 0.50))
		var dim := float(stage_bundle.get("lighting", {}).get("fighter_light_rig", {}).get("super_flash_stage_dim", 0.22))
		we.environment.ambient_light_energy = base_amb * (dim if active else 1.0)

	var rig: Node3D = stage_bundle.get("fighter_rig_root")
	if rig != null:
		for c in rig.get_children():
			if c is Light3D:
				var base_e := float(c.get_meta("base_energy", 1.2))
				c.light_energy = base_e * (1.45 if active else 1.0)


func trigger_heavy_hit(world_pos: Vector3, intensity: float = 1.0) -> void:
	_shake_amp = max(_shake_amp, clamp(intensity * 0.22, 0.05, 0.45))
	var root: Node3D = stage_bundle.get("root")
	if root == null:
		return
	var flash := OmniLight3D.new()
	flash.position = world_pos + Vector3(0.0, 0.6, 0.0)
	flash.light_color = Color(0.45, 0.92, 1.0)
	flash.light_energy = 4.5 * intensity
	flash.omni_range = 7.5
	flash.light_cull_mask = 3  # Layer 1 (Stage) + Layer 2 (Fighters)
	root.add_child(flash)
	var tw := create_tween()
	tw.tween_property(flash, "light_energy", 0.0, 0.16)
	tw.tween_callback(flash.queue_free)


func trigger_wall_break(boundary_id: String) -> bool:
	if broken_boundaries.get(boundary_id, false):
		return false
	broken_boundaries[boundary_id] = true

	var destructibles: Dictionary = stage_bundle.get("destructibles", {})
	for b in stage_bundle.get("bounds", {}).get("boundaries", []):
		if str(b.get("id", "")) == boundary_id:
			var node_name := str(b.get("destructible_node", ""))
			if node_name != "" and destructibles.has(node_name):
				var dn: Node3D = destructibles[node_name]
				dn.visible = false
			var target_area := str(b.get("transition_target_area", ""))
			wall_break_triggered.emit(boundary_id, target_area)
			trigger_heavy_hit(Vector3(float(b["p0_xz"][0]), 1.2, float(b["p0_xz"][1])), 1.6)
			return true
	return false


func reset_destructibles() -> void:
	broken_boundaries.clear()
	var destructibles: Dictionary = stage_bundle.get("destructibles", {})
	for dn in destructibles.values():
		if dn is Node3D:
			dn.visible = true


func query_surface_at(world_pos: Vector3) -> Dictionary:
	var default_surf := {"material_tag": "wet_asphalt", "footstep_sfx": "step_wet_asphalt", "impact_vfx": "vfx_rain_splash"}
	for sz in stage_bundle.get("bounds", {}).get("surface_zones", []):
		var shape := str(sz.get("shape", "box_xz"))
		var b: Dictionary = sz.get("bounds", {})
		if shape == "circle_xz":
			var c: Array = b.get("center", [0.0, 0.0])
			var r := float(b.get("radius", 1.0))
			if Vector2(world_pos.x - float(c[0]), world_pos.z - float(c[1])).length() <= r:
				return sz
		elif shape == "box_xz":
			var mn: Array = b.get("min", [-1.0, -1.0])
			var mx: Array = b.get("max", [1.0, 1.0])
			if world_pos.x >= float(mn[0]) and world_pos.x <= float(mx[0]) and world_pos.z >= float(mn[1]) and world_pos.z <= float(mx[1]):
				return sz
	return default_surf


func check_boundary_proximity(world_pos: Vector3, threshold_m: float = 0.75) -> Dictionary:
	var best := {"near_wall": false, "distance": 999.0, "boundary_id": "", "type": "", "normal": Vector3.ZERO}
	var p := Vector2(world_pos.x, world_pos.z)
	for b in stage_bundle.get("bounds", {}).get("boundaries", []):
		var bid := str(b.get("id", ""))
		if broken_boundaries.get(bid, false):
			continue
		var a := Vector2(float(b["p0_xz"][0]), float(b["p0_xz"][1]))
		var c := Vector2(float(b["p1_xz"][0]), float(b["p1_xz"][1]))
		var ab := c - a
		var t: float = clamp((p - a).dot(ab) / max(0.0001, ab.length_squared()), 0.0, 1.0)
		var closest := a + ab * t
		var d := p.distance_to(closest)
		if d < best["distance"]:
			var inward := (Vector2.ZERO - closest).normalized()
			best = {
				"near_wall": d <= threshold_m,
				"distance": d,
				"boundary_id": bid,
				"type": str(b.get("type", "wall_splat")),
				"normal": Vector3(inward.x, 0.0, inward.y),
			}
	return best


func get_camera_shake_offset() -> Vector3:
	if _shake_amp <= 0.001:
		return Vector3.ZERO
	return Vector3(
		sin(_time * 67.0) * _shake_amp,
		cos(_time * 83.0) * _shake_amp * 0.7,
		sin(_time * 53.0) * _shake_amp * 0.4
	)
