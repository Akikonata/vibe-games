shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// High-Craft Textured Anime VFX Shader (v4.0)
// Powers: Calligraphic Slash Fans, 4/8-Point Starbursts, Ground Impact Cracks, Hex Bollinger Runes, Warning Traps

uniform sampler2D vfx_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 edge_color : source_color = vec4(1.0, 0.38, 0.72, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.98, 0.94, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec2 uv_scroll = vec2(0.0, 0.0);
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform float dissolve_mode = 0.0; // 0 = alpha fade, 1 = sweep wipe along U, 2 = radial pop
uniform float energy_mult = 2.6;
uniform float alpha_mult : hint_range(0.0, 2.0) = 1.0;

void fragment() {
	vec2 uv = UV * uv_scale + uv_scroll * TIME;
	vec4 tex = texture(vfx_tex, uv);

	float mask = tex.a;
	if (dissolve_mode > 0.5 && dissolve_mode < 1.5) {
		// Sweep calligraphic wipe along UV.x (head advances, tail dissolves!)
		float head = smoothstep(0.0, 0.16, 1.0 - UV.x + progress * 0.45);
		float tail = smoothstep(progress * 0.92, progress * 0.92 + 0.24, UV.x);
		mask *= head * tail * (1.0 - progress * progress);
	} else if (dissolve_mode >= 1.5) {
		// Radial burst fade
		mask *= (1.0 - pow(progress, 1.5));
	} else {
		mask *= (1.0 - progress * progress);
	}

	float core_w = smoothstep(0.68, 0.96, tex.r * tex.a);
	vec3 col = mix(edge_color.rgb, core_color.rgb, core_w);
	ALBEDO = col * energy_mult;
	ALPHA = clamp(mask * edge_color.a * alpha_mult, 0.0, 1.0);
}
