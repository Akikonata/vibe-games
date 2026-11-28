shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Next-Gen ZZZ / Strive Energy Slash & Limb Trail Shader (UV Scrolling + Noise Dissolve + White-Hot Core)

uniform vec4 edge_color : source_color = vec4(1.0, 0.42, 0.76, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.98, 0.92, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float scroll_speed = 4.5;
uniform float energy_mult = 2.4;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void fragment() {
	vec2 uv = UV;
	float streak = noise(vec2(uv.x * 6.0 - TIME * scroll_speed, uv.y * 14.0)) * 0.65
	             + noise(vec2(uv.x * 12.0 - TIME * scroll_speed * 1.4, uv.y * 24.0)) * 0.35;

	// Taper into a razor-sharp ~200-degree calligraphic anime crescent slash (never a full bubble ring!)
	float arc_taper = smoothstep(0.06, 0.24, uv.x) * smoothstep(0.68, 0.44, uv.x);
	float edge_fade = arc_taper * pow(sin(uv.y * 3.14159), 1.4);
	float dissolve = smoothstep(progress * 0.92, progress * 0.92 + 0.28, streak * 0.62 + edge_fade * 0.82);
	float core_mask = smoothstep(0.55, 0.90, edge_fade * (0.65 + 0.55 * streak));

	vec3 col = mix(edge_color.rgb, core_color.rgb, core_mask);
	float alpha = dissolve * edge_fade * (1.0 - progress * progress);

	ALBEDO = col * energy_mult;
	ALPHA = clamp(alpha * edge_color.a, 0.0, 1.0);
}
