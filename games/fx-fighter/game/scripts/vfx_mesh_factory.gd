extends RefCounted
class_name VfxMeshFactory
## Procedural Custom 3D Anime VFX Mesh Generator (v4.0)
## Replaces primitive Torus/Cylinder/Box meshes with razor-sharp anime geometry:
##   - Crescent Blade Fan (curved variable-width tapered slash arc)
##   - Twisted Spiral Vortex Cone (Kurumi Shoryu / Phase-2 rising tornado)
##   - Crossed 3D Starburst Quads (volumetric anime impact flash readable from every 3D camera angle!)
##   - Ground Impact Decal Disc (crisp flat UV-mapped quad for cracks / runes / traps)

static var _cache: Dictionary = {}


static func get_crescent_fan(arc_deg: float = 205.0, inner_r: float = 0.52, outer_r: float = 1.18, segs: int = 28, cup_height: float = 0.14) -> ArrayMesh:
	var key := "fan_%d_%.2f_%.2f_%.2f" % [int(arc_deg), inner_r, outer_r, cup_height]
	if _cache.has(key):
		return _cache[key]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_rad := deg_to_rad(arc_deg * 0.5)

	for i in range(segs):
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var a0 := lerpf(-half_rad, half_rad, u0)
		var a1 := lerpf(-half_rad, half_rad, u1)

		# Taper blade width to needle points at both tips (u=0 and u=1), widest near sweeping head (u=0.68)!
		var w0 := pow(sin(u0 * PI), 0.72) * lerpf(0.55, 1.15, u0)
		var w1 := pow(sin(u1 * PI), 0.72) * lerpf(0.55, 1.15, u1)
		var r_out0 := lerpf(inner_r + 0.04, outer_r, w0)
		var r_out1 := lerpf(inner_r + 0.04, outer_r, w1)
		var r_in0 := lerpf(outer_r * 0.82, inner_r, pow(sin(u0 * PI), 0.55))
		var r_in1 := lerpf(outer_r * 0.82, inner_r, pow(sin(u1 * PI), 0.55))

		# Subtle 3D airfoil cup curve along the arc
		var y_in0 := -cup_height * sin(u0 * PI) * 0.35
		var y_in1 := -cup_height * sin(u1 * PI) * 0.35
		var y_out0 := cup_height * sin(u0 * PI)
		var y_out1 := cup_height * sin(u1 * PI)

		var p00 := Vector3(cos(a0) * r_in0, y_in0, sin(a0) * r_in0)
		var p01 := Vector3(cos(a0) * r_out0, y_out0, sin(a0) * r_out0)
		var p10 := Vector3(cos(a1) * r_in1, y_in1, sin(a1) * r_in1)
		var p11 := Vector3(cos(a1) * r_out1, y_out1, sin(a1) * r_out1)

		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p00)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(p01)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p11)

		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p00)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p11)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(p10)

	st.generate_normals()
	var mesh := st.commit()
	_cache[key] = mesh
	return mesh


static func get_spiral_vortex(height: float = 2.4, bottom_r: float = 0.24, top_r: float = 0.86, twists: float = 1.6, rings: int = 16, segs: int = 24) -> ArrayMesh:
	var key := "vortex_%.2f_%.2f_%.2f_%.2f" % [height, bottom_r, top_r, twists]
	if _cache.has(key):
		return _cache[key]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for r in range(rings):
		var v0 := float(r) / float(rings)
		var v1 := float(r + 1) / float(rings)
		var y0 := v0 * height
		var y1 := v1 * height
		# Flared tornado silhouette
		var rad0 := lerpf(bottom_r, top_r, pow(v0, 0.78))
		var rad1 := lerpf(bottom_r, top_r, pow(v1, 0.78))
		var tw0 := v0 * twists * TAU
		var tw1 := v1 * twists * TAU

		for s in range(segs):
			var u0 := float(s) / float(segs)
			var u1 := float(s + 1) / float(segs)
			var a00 := u0 * TAU + tw0
			var a10 := u1 * TAU + tw0
			var a01 := u0 * TAU + tw1
			var a11 := u1 * TAU + tw1

			var p00 := Vector3(cos(a00) * rad0, y0, sin(a00) * rad0)
			var p10 := Vector3(cos(a10) * rad0, y0, sin(a10) * rad0)
			var p01 := Vector3(cos(a01) * rad1, y1, sin(a01) * rad1)
			var p11 := Vector3(cos(a11) * rad1, y1, sin(a11) * rad1)

			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)

			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)

	st.generate_normals()
	var mesh := st.commit()
	_cache[key] = mesh
	return mesh


static func get_crossed_starburst(size: float = 1.0) -> ArrayMesh:
	"""Three mutually-angled quads intersecting at origin -> lush 3D anime flash from ANY camera angle!"""
	var key := "star_%.2f" % size
	if _cache.has(key):
		return _cache[key]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := size * 0.5
	var bases := [
		Basis.IDENTITY,
		Basis(Vector3.UP, deg_to_rad(60.0)) * Basis(Vector3.RIGHT, deg_to_rad(25.0)),
		Basis(Vector3.UP, deg_to_rad(-60.0)) * Basis(Vector3.RIGHT, deg_to_rad(-25.0)),
	]
	for b_item in bases:
		var b: Basis = b_item
		var p0: Vector3 = b * Vector3(-h, -h, 0.0)
		var p1: Vector3 = b * Vector3(h, -h, 0.0)
		var p2: Vector3 = b * Vector3(h, h, 0.0)
		var p3: Vector3 = b * Vector3(-h, h, 0.0)
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p0)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p1)
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p2)
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p0)
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p2)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p3)

	st.generate_normals()
	var mesh := st.commit()
	_cache[key] = mesh
	return mesh


static func get_ground_disc(diameter: float = 1.0) -> ArrayMesh:
	var key := "disc_%.2f" % diameter
	if _cache.has(key):
		return _cache[key]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := diameter * 0.5
	var p0 := Vector3(-h, 0.0, -h)
	var p1 := Vector3(h, 0.0, -h)
	var p2 := Vector3(h, 0.0, h)
	var p3 := Vector3(-h, 0.0, h)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p0)
	st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p1)
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p2)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p0)
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p2)
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p3)
	st.generate_normals()
	var mesh := st.commit()
	_cache[key] = mesh
	return mesh
