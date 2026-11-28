shader_type canvas_item;
// High-energy Japanese TV Anime Super Cut-In & Skill Cast diagonal speedline shader (0% stretching at any aspect!)
uniform vec4 bg_top : source_color = vec4(0.16, 0.04, 0.28, 0.94);
uniform vec4 bg_bot : source_color = vec4(0.38, 0.07, 0.34, 0.94);
uniform vec4 streak_color : source_color = vec4(1.0, 0.72, 0.92, 0.65);
uniform vec4 gold_color : source_color = vec4(1.0, 0.90, 0.36, 0.80);
uniform float speed : hint_range(0.5, 12.0) = 5.2;
uniform float density : hint_range(8.0, 80.0) = 38.0;
uniform float flash_mix : hint_range(0.0, 1.0) = 0.0;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	vec2 uv = UV;
	// Base rich anime magenta-plum gradient
	vec4 col = mix(bg_top, bg_bot, uv.y);

	// Diagonal anime manga speed streaks racing horizontally
	float row_id = floor(uv.y * density);
	float row_f = fract(uv.y * density);
	float rnd = hash11(row_id * 17.31 + 3.17);
	float thickness = mix(0.08, 0.34, rnd);
	float in_line = smoothstep(thickness, thickness * 0.35, abs(row_f - 0.5));

	// Travelling horizontal dash envelope
	float dash_x = fract(uv.x * mix(0.6, 2.2, hash11(row_id + 9.2)) - TIME * speed * mix(0.7, 1.5, rnd) + rnd * 10.0);
	float dash = smoothstep(0.0, 0.18, dash_x) * smoothstep(0.95, 0.52, dash_x);
	float mask = in_line * dash * step(0.32, rnd);

	vec4 line_c = mix(streak_color, gold_color, step(0.72, rnd));
	col.rgb += line_c.rgb * mask * line_c.a;

	// Subtle center luminous band highlight
	float center_glow = exp(-pow((uv.y - 0.5) * 3.0, 2.0));
	col.rgb += vec3(0.24, 0.06, 0.22) * center_glow;

	// Activation impact flash
	col.rgb = mix(col.rgb, vec3(1.0, 0.96, 0.88), flash_mix * 0.72);
	COLOR = col;
}
