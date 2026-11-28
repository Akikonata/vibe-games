shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Stylized NPR True-3D Fighting Stage Shader (GGST / ArcSys Anime Background Standard)
// Designed to pair natively with fighting-character-pipeline's npr_cel_fighter.gdshader.
// Features:
//  1. Quantized cel-shading bands with warm/cool painted shadow tint
//  2. Aerial perspective color-grading so far 3D vistas sit softly behind fighters
//  3. Subtle wet specular highlight step + full neon emission support
//  4. Zone 3 Foreground Camera Dither Fade

uniform vec4 base_color : source_color = vec4(0.32, 0.36, 0.46, 1.0);
uniform bool use_albedo_tex = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 emission_color : source_color = vec3(0.0, 0.0, 0.0);
uniform float emission_energy : hint_range(0.0, 16.0) = 0.0;
uniform float uv_scale = 1.0;

uniform int cel_bands : hint_range(2, 5) = 3;
uniform float shadow_threshold : hint_range(0.1, 0.85) = 0.45;
uniform float shadow_softness : hint_range(0.005, 0.2) = 0.06;
uniform vec3 shadow_tint : source_color = vec3(0.24, 0.26, 0.42);
uniform float wetness : hint_range(0.0, 1.0) = 0.55;
uniform bool is_arena_floor = false;

uniform vec3 vista_fog_tint : source_color = vec3(0.10, 0.14, 0.26);
uniform float vista_fade_start_m = 18.0;
uniform float vista_fade_end_m = 95.0;

uniform bool enable_foreground_dither = false;
uniform float dither_fade_start_m = 6.0;
uniform float dither_fade_end_m = 2.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float bayer4x4(vec2 frag_coord) {
	int x = int(mod(frag_coord.x, 4.0));
	int y = int(mod(frag_coord.y, 4.0));
	int idx = y * 4 + x;
	const float m[16] = float[16](
		0.0/16.0,  8.0/16.0,  2.0/16.0, 10.0/16.0,
		12.0/16.0, 4.0/16.0, 14.0/16.0,  6.0/16.0,
		3.0/16.0, 11.0/16.0,  1.0/16.0,  9.0/16.0,
		15.0/16.0, 7.0/16.0, 13.0/16.0,  5.0/16.0
	);
	return m[idx];
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float cam_dist = distance(CAMERA_POSITION_WORLD, v_world_pos);
	if (enable_foreground_dither && cam_dist < dither_fade_start_m) {
		float alpha_keep = clamp((cam_dist - dither_fade_end_m) / max(0.01, dither_fade_start_m - dither_fade_end_m), 0.0, 1.0);
		if (alpha_keep < bayer4x4(FRAGCOORD.xy)) {
			discard;
		}
	}

	vec3 col = base_color.rgb;
	if (use_albedo_tex) {
		col *= texture(albedo_tex, UV * uv_scale).rgb;
	}

	if (is_arena_floor) {
		vec2 grid = abs(fract(v_world_pos.xz * 0.5 - 0.5) - 0.5) / 0.5;
		float seam = 1.0 - smoothstep(0.0, 0.04, min(grid.x, grid.y));
		col = mix(col, col * 0.72, seam * 0.5);
	}

	float vista_t = smoothstep(vista_fade_start_m, vista_fade_end_m, length(v_world_pos.xz)) * 0.52;
	col = mix(col, vista_fog_tint, vista_t);

	ALBEDO = col;
	ROUGHNESS = mix(0.75, 0.25, wetness * smoothstep(0.6, 0.9, v_world_normal.y));
	EMISSION = emission_color * emission_energy;
}

void light() {
	float ndl = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float atten = ATTENUATION;
	float lit_val = ndl * atten;

	float bands = float(max(cel_bands, 2));
	float stepped = floor(lit_val * bands) / (bands - 1.0);
	float main_cut = smoothstep(shadow_threshold - shadow_softness, shadow_threshold + shadow_softness, lit_val);
	float cel = mix(stepped * 0.55, 1.0, main_cut);

	vec3 lit_color = mix(ALBEDO * shadow_tint, ALBEDO, cel);
	DIFFUSE_LIGHT += lit_color * LIGHT_COLOR / PI;

	// Crisp stylized wet highlight band
	vec3 h = normalize(LIGHT + VIEW);
	float ndh = max(dot(NORMAL, h), 0.0);
	float spec_step = smoothstep(0.92, 0.96, pow(ndh, 16.0)) * wetness * 0.35;
	SPECULAR_LIGHT += LIGHT_COLOR * spec_step * atten;
}
