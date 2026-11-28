shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// ZZZ / Guilty Gear Strive "Dark-Ink Underlay" Contrast Shader (v5.0)
// Renders a razor-sharp cel-stepped dark ink silhouette slightly behind bright additive slashes & starbursts
// so every anime strike POPS with unmistakable contrast even against bright daylight stages (Campus Cafe / Dorm)!

uniform sampler2D vfx_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 ink_color : source_color = vec4(0.08, 0.02, 0.14, 0.78);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec2 uv_scroll = vec2(0.0, 0.0);
uniform float dissolve_mode = 1.0;

void fragment() {
	vec2 uv = UV + uv_scroll * TIME;
	vec4 tex = texture(vfx_tex, uv);

	float mask = tex.a;
	if (dissolve_mode > 0.5 && dissolve_mode < 1.5) {
		float head = smoothstep(0.0, 0.14, 1.0 - UV.x + progress * 0.45);
		float tail = smoothstep(progress * 0.90, progress * 0.90 + 0.22, UV.x);
		mask *= head * tail * (1.0 - progress * progress);
	} else {
		mask *= (1.0 - pow(progress, 1.5));
	}

	// Hard cel-stepped anime ink edge!
	float ink_cut = smoothstep(0.16, 0.36, mask);
	ALBEDO = ink_color.rgb;
	ALPHA = clamp(ink_cut * ink_color.a, 0.0, 0.85);
}
