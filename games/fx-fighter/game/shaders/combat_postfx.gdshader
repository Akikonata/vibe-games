shader_type canvas_item;

// Next-Gen Full-Screen Fighting Combat Post-FX Shader (ZZZ / Guilty Gear Strive Impact Engine)
// Combines:
//   1. Refracting Shockwave Ripple radiating from impact screen UV
//   2. Heavy Hit / Counter Radial Chromatic Aberration
//   3. High-Contrast Anime Impact Frame Flash (Monochrome Ink + Accent Pop!)
//   4. Animated Radial Manga Speed Lines around screen perimeter
//   5. Subtle Cinematic Vignette + Kurumi BPM >= 140 Crimson Heartbeat Edge Glow

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform vec2 shock_center = vec2(0.5, 0.5);
uniform float shock_radius : hint_range(0.0, 1.5) = 0.0;
uniform float shock_strength : hint_range(0.0, 0.15) = 0.0;
uniform float chromatic_strength : hint_range(0.0, 0.04) = 0.0;

uniform float impact_frame_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 impact_accent : source_color = vec3(1.0, 0.28, 0.56);

uniform float speedline_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 speedline_color : source_color = vec3(1.0, 0.92, 0.65);

uniform float vignette_strength : hint_range(0.0, 0.85) = 0.18;
uniform vec3 vignette_color : source_color = vec3(0.05, 0.02, 0.10);

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 delta = uv - shock_center;
	float aspect = SCREEN_PIXEL_SIZE.y / max(SCREEN_PIXEL_SIZE.x, 0.0001);
	vec2 delta_corr = vec2(delta.x * aspect, delta.y);
	float dist = length(delta_corr);

	// 1. Refractive Shockwave Ring
	vec2 sample_uv = uv;
	if (shock_strength > 0.0005 && dist > 0.001) {
		float ring = exp(-pow((dist - shock_radius) * 14.0, 2.0));
		vec2 dir = normalize(delta_corr);
		sample_uv -= vec2(dir.x / aspect, dir.y) * ring * shock_strength;
	}

	// 2. Radial Chromatic Aberration
	vec3 col;
	if (chromatic_strength > 0.0002) {
		vec2 c_off = (uv - vec2(0.5)) * chromatic_strength;
		col.r = texture(screen_tex, clamp(sample_uv + c_off, vec2(0.001), vec2(0.999))).r;
		col.g = texture(screen_tex, clamp(sample_uv, vec2(0.001), vec2(0.999))).g;
		col.b = texture(screen_tex, clamp(sample_uv - c_off, vec2(0.001), vec2(0.999))).b;
	} else {
		col = texture(screen_tex, clamp(sample_uv, vec2(0.001), vec2(0.999))).rgb;
	}

	// 3. Anime High-Contrast Impact Frame Flash (2-4 frames on Counter / Super / KO!)
	if (impact_frame_strength > 0.01) {
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		float bw = smoothstep(0.32, 0.56, luma);
		vec3 ink_col = mix(vec3(0.05, 0.02, 0.10), vec3(1.0, 0.98, 0.95), bw);
		float edge_pop = smoothstep(0.55, 0.95, luma);
		ink_col = mix(ink_col, impact_accent * 1.4, edge_pop * 0.45);
		col = mix(col, ink_col, impact_frame_strength);
	}

	// 4. Radial Manga Speed Lines (outer rim only -> center characters stay 100% clear!)
	if (speedline_strength > 0.01) {
		vec2 c_d = uv - vec2(0.5);
		float r = length(vec2(c_d.x * aspect, c_d.y));
		float ang = atan(c_d.y, c_d.x);
		float ray_id = floor((ang + 3.14159) * 34.0 + floor(TIME * 24.0) * 1.7);
		float ray_n = hash11(ray_id);
		float ray_mask = smoothstep(0.62, 0.96, ray_n) * smoothstep(0.36, 0.78, r);
		col = mix(col, speedline_color, ray_mask * speedline_strength * 0.72);
	}

	// 5. Subtle Cinematic Vignette / BPM Crimson Pulse
	if (vignette_strength > 0.005) {
		float vr = length((uv - vec2(0.5)) * vec2(1.15, 1.0));
		float vig = smoothstep(0.46, 0.96, vr) * vignette_strength;
		col = mix(col, vignette_color, vig);
	}

	COLOR = vec4(col, 1.0);
}
