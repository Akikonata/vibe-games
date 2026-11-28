shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque;

// Sleek Distance-Adaptive NPR Outline (tuned to preserve fine anime eyes & bangs)
uniform vec3 outline_color : source_color = vec3(0.14, 0.08, 0.11);
uniform float outline_width_px : hint_range(0.0, 8.0) = 0.75;
uniform float min_world_thickness : hint_range(0.0, 0.02) = 0.00045;
uniform float max_world_thickness : hint_range(0.001, 0.05) = 0.0028;

void vertex() {
	vec4 clip_pos = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float cam_dist = max(0.35, abs(clip_pos.w));
	float world_offset = clamp(outline_width_px * 0.00055 * cam_dist, min_world_thickness, max_world_thickness);
	VERTEX += normalize(NORMAL) * world_offset;
}

void fragment() {
	ALBEDO = outline_color;
}
