shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Next-Gen Fresnel + Pulsing Energy Aura / Bollinger Zone / Affiliate Trap / Shoryu Pillar Shader

uniform vec4 primary_color : source_color = vec4(0.68, 0.44, 1.0, 0.85);
uniform vec4 secondary_color : source_color = vec4(0.28, 0.96, 1.0, 1.0);
uniform float pulse_speed = 4.2;
uniform float ring_freq = 14.0;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float energy_mult = 2.2;

void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.1);
	float wave = 0.5 + 0.5 * sin(UV.y * ring_freq - TIME * pulse_speed + UV.x * 6.283);
	float bands = smoothstep(0.45, 0.95, wave);
	vec3 col = mix(primary_color.rgb, secondary_color.rgb, clamp(fres * 0.75 + bands * 0.45, 0.0, 1.0));
	float alpha = clamp((0.30 + fres * 0.75 + bands * 0.35) * primary_color.a * fade_alpha, 0.0, 1.0);
	ALBEDO = col * energy_mult;
	ALPHA = alpha;
}
