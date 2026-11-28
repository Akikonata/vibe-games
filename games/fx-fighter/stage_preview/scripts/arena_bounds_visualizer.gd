class_name ArenaBoundsVisualizer
extends Node3D
## 3D Wireframe Debug Overlay for Fighting Stage Arena Bounds, Boundaries,
## Surface Material Zones, and Fighter Spawn Anchors.

var _mesh_inst: MeshInstance3D


func _ready() -> void:
	_mesh_inst = MeshInstance3D.new()
	_mesh_inst.name = "BoundsWireMesh"
	_mesh_inst.layers = 3
	add_child(_mesh_inst)


func rebuild_from_bounds(bounds: Dictionary) -> void:
	if _mesh_inst == null:
		_ready()
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = false

	im.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	var fy := float(bounds.get("floor_y", 0.0)) + 0.04

	# 1. Playable polygon (bright green)
	var poly: Array = bounds.get("playable_polygon_xz", [])
	if poly.size() >= 3:
		for i in range(poly.size()):
			var a: Array = poly[i]
			var b: Array = poly[(i + 1) % poly.size()]
			_line(im, Vector3(a[0], fy, a[1]), Vector3(b[0], fy, b[1]), Color(0.15, 1.0, 0.45))

	# 2. Boundaries (color coded by Tekken/GGST mechanic type)
	for bnd in bounds.get("boundaries", []):
		var p0: Array = bnd["p0_xz"]
		var p1: Array = bnd["p1_xz"]
		var h := maxf(float(bnd.get("height_m", 1.5)), 0.4)
		var btype := str(bnd.get("type", "wall_splat"))
		var col := Color(1.0, 0.72, 0.15)  # wall_splat = amber
		if btype == "wall_break":
			col = Color(1.0, 0.22, 0.28)   # wall_break = crimson
		elif btype == "balcony_break":
			col = Color(0.95, 0.28, 1.0)   # balcony_break = magenta
		elif btype == "ring_out":
			col = Color(1.0, 0.1, 0.1)
		elif btype == "solid_wall":
			col = Color(0.45, 0.78, 1.0)

		var v0 := Vector3(p0[0], fy, p0[1])
		var v1 := Vector3(p1[0], fy, p1[1])
		var v0t := Vector3(p0[0], fy + h, p0[1])
		var v1t := Vector3(p1[0], fy + h, p1[1])
		_line(im, v0, v1, col)
		_line(im, v0t, v1t, col)
		_line(im, v0, v0t, col)
		_line(im, v1, v1t, col)
		# Diagonal X on destructible segments
		if btype == "wall_break" or btype == "balcony_break":
			_line(im, v0, v1t, col)
			_line(im, v1, v0t, col)

	# 3. Surface zones (water puddles = cyan, metal grate = yellow-white)
	for sz in bounds.get("surface_zones", []):
		var tag := str(sz.get("material_tag", ""))
		var col := Color(0.2, 0.85, 1.0) if tag == "water_puddle" else Color(0.85, 0.9, 0.4)
		var shape := str(sz.get("shape", "box_xz"))
		var sb: Dictionary = sz.get("bounds", {})
		if shape == "circle_xz":
			var c: Array = sb.get("center", [0.0, 0.0])
			var r := float(sb.get("radius", 1.5))
			_circle(im, Vector3(c[0], fy + 0.02, c[1]), r, 24, col)
		elif shape == "box_xz":
			var mn: Array = sb.get("min", [-1.0, -1.0])
			var mx: Array = sb.get("max", [1.0, 1.0])
			var y := fy + 0.02
			_line(im, Vector3(mn[0], y, mn[1]), Vector3(mx[0], y, mn[1]), col)
			_line(im, Vector3(mx[0], y, mn[1]), Vector3(mx[0], y, mx[1]), col)
			_line(im, Vector3(mx[0], y, mx[1]), Vector3(mn[0], y, mx[1]), col)
			_line(im, Vector3(mn[0], y, mx[1]), Vector3(mn[0], y, mn[1]), col)

	# 4. Floor break zones (red circles)
	for fb in bounds.get("floor_break_zones", []):
		var c: Array = fb.get("center_xz", [0.0, 0.0])
		var r := float(fb.get("radius_m", 2.0))
		_circle(im, Vector3(c[0], fy + 0.03, c[1]), r, 28, Color(1.0, 0.25, 0.15))

	# 5. Spawn points (P1 cyan cross, P2 pink cross)
	var sp: Dictionary = bounds.get("spawn_points", {})
	if sp.has("p1"):
		var p1: Array = sp["p1"]["pos"]
		_spawn_marker(im, Vector3(p1[0], fy, p1[2]), Color(0.15, 0.95, 1.0))
	if sp.has("p2"):
		var p2: Array = sp["p2"]["pos"]
		_spawn_marker(im, Vector3(p2[0], fy, p2[2]), Color(1.0, 0.35, 0.72))

	im.surface_end()
	_mesh_inst.mesh = im


func _line(im: ImmediateMesh, a: Vector3, b: Vector3, c: Color) -> void:
	im.surface_set_color(c)
	im.surface_add_vertex(a)
	im.surface_set_color(c)
	im.surface_add_vertex(b)


func _circle(im: ImmediateMesh, center: Vector3, radius: float, segs: int, c: Color) -> void:
	for i in range(segs):
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		_line(im, center + Vector3(cos(a0) * radius, 0.0, sin(a0) * radius), center + Vector3(cos(a1) * radius, 0.0, sin(a1) * radius), c)


func _spawn_marker(im: ImmediateMesh, pos: Vector3, c: Color) -> void:
	_circle(im, pos, 0.55, 16, c)
	_line(im, pos, pos + Vector3(0.0, 1.70, 0.0), c)
	_line(im, pos + Vector3(-0.35, 0.0, 0.0), pos + Vector3(0.35, 0.0, 0.0), c)
	_line(im, pos + Vector3(0.0, 0.0, -0.35), pos + Vector3(0.0, 0.0, 0.35), c)
