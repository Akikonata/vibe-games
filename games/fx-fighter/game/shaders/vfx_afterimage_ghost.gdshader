shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;

// Next-Gen ZZZ 3D Mesh Afterimage Ghost Shader (Fresnel Silhouette + Vertical Scan Dissolve)
uniform vec4 ghost_color : source_color = vec4(1.0, 0.78, 0.24, 0.75);
uniform vec4 rim_color : source_color = vec4(1.0, 0.96, 0.82, 1.0);
uniform float fade_alpha : hint_range(0.0, 1.0) = 0.85;
uniform float energy_mult = 1.8;

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 col = mix(ghost_color.rgb * 0.55, rim_color.rgb, clamp(fres * 1.15, 0.0, 1.0));
	float alpha = (0.14 + fres * 0.82) * ghost_color.a * fade_alpha;
	ALBEDO = col * energy_mult;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
