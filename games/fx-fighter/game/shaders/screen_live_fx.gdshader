shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Real-Time Animated OLED/LED FX Trading K-Line, Karaoke MV & Neon Signboard Shader!
// screen_mode: 0 = Live USD/JPY Candlestick K-Line, 1 = Karaoke Neon Equalizer TV, 2 = Breathing Neon Sign

uniform int screen_mode = 0;
uniform vec3 primary_color : source_color = vec3(0.14, 0.92, 0.62);
uniform vec3 secondary_color : source_color = vec3(1.0, 0.30, 0.58);
uniform vec3 bg_color : source_color = vec3(0.04, 0.07, 0.14);
uniform float emission_boost : hint_range(0.2, 4.0) = 1.35;
uniform bool use_albedo_tex = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	vec2 uv = fract(UV);
	float scan = 0.90 + 0.10 * sin(uv.y * 180.0 + TIME * 4.0);
	vec3 col = bg_color;

	if (use_albedo_tex) {
		vec3 tex_c = texture(albedo_tex, UV).rgb;
		float pulse = 0.90 + 0.10 * sin(TIME * 3.2 + uv.x * 4.0);
		col = tex_c * pulse * scan;
	} else if (screen_mode == 0) {
		// Live scrolling USD/JPY FX Candlestick Chart + Bollinger Moving Average!
		float scroll_x = uv.x * 16.0 + TIME * 0.45;
		float col_id = floor(scroll_x);
		float lx = fract(scroll_x);

		// Subtle trading grid
		float gx = smoothstep(0.93, 1.0, fract(uv.x * 12.0));
		float gy = smoothstep(0.93, 1.0, fract(uv.y * 6.0));
		col += vec3(0.05, 0.12, 0.18) * max(gx, gy);

		// Procedural candlestick height & bull/bear direction
		float h0 = 0.22 + 0.52 * hash11(col_id * 1.37);
		float h1 = 0.22 + 0.52 * hash11((col_id + 1.0) * 1.37);
		float lo = min(h0, h1);
		float hi = max(h0, h1) + 0.04;
		float is_bull = step(h0, h1);
		vec3 candle_col = mix(secondary_color, primary_color, is_bull);

		float body = step(0.22, lx) * step(lx, 0.78) * step(lo, uv.y) * step(uv.y, hi);
		float wick = step(0.46, lx) * step(lx, 0.54) * step(lo - 0.10, uv.y) * step(uv.y, hi + 0.10);
		col = mix(col, candle_col * 0.85, wick);
		col = mix(col, candle_col * 1.25, body);

		// Cyan glowing Bollinger trend wave
		float wave_y = 0.50 + 0.18 * sin(scroll_x * 0.55) + 0.08 * cos(scroll_x * 1.1);
		float band = smoothstep(0.025, 0.0, abs(uv.y - wave_y));
		col += vec3(0.24, 0.90, 1.0) * band * 1.1;
		col *= scan;
	} else if (screen_mode == 1) {
		// Karaoke Neon Audio Visualizer + Shimmering Lyrics Wave!
		float bar_id = floor(uv.x * 20.0);
		float bx = fract(uv.x * 20.0);
		float amp = 0.18 + 0.55 * abs(sin(TIME * 3.8 + bar_id * 0.72) * cos(TIME * 2.1 - bar_id * 0.35));
		float bar = step(0.16, bx) * step(bx, 0.84) * step(uv.y, amp);
		vec3 bar_col = mix(primary_color, secondary_color, uv.y * 1.3);
		col = mix(bg_color * 1.2, bar_col, bar);
		// Glowing lyrics highlight stripe near bottom
		float lyr = smoothstep(0.05, 0.0, abs(uv.y - 0.78)) * (0.65 + 0.35 * sin(TIME * 2.4 + uv.x * 5.0));
		col += vec3(1.0, 0.94, 0.72) * lyr * 0.85;
		col *= scan;
	} else {
		// Breathing Neon Sign Accent
		float flick = 0.88 + 0.12 * sin(TIME * 5.5 + uv.y * 6.0);
		col = mix(primary_color, secondary_color, uv.y) * flick * scan;
	}

	// Screen glass Fresnel glare
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.2);
	ALBEDO = col * 0.35;
	ROUGHNESS = 0.10;
	METALLIC = 0.05;
	EMISSION = (col + vec3(0.18, 0.28, 0.36) * fres * 0.45) * emission_boost;
}
