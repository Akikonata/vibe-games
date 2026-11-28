shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Fighting Game Optimized True-3D PBR Stage Shader (Tekken 8 / SF6 / Cyber Rainy Rooftop)
// Features:
//  1. Wetness & procedural animated rain puddles + concentric raindrop ripples on top surfaces
//  2. Distance-based saturation/contrast pullback (Zone 2/4 recede behind P1/P2 silhouettes)
//  3. Zone 3 Foreground Camera Dither Fade (screen-space Bayer discard prevents camera occlusion)
//  4. Full Albedo / Metallic / Roughness / Emission preservation

uniform vec4 base_color : source_color = vec4(0.35, 0.38, 0.44, 1.0);
uniform bool use_albedo_tex = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float metallic_value : hint_range(0.0, 1.0) = 0.15;
uniform float roughness_value : hint_range(0.04, 1.0) = 0.58;
uniform vec3 emission_color : source_color = vec3(0.0, 0.0, 0.0);
uniform float emission_energy : hint_range(0.0, 16.0) = 0.0;
uniform float uv_scale = 1.0;

// Rain & wetness
uniform float wetness : hint_range(0.0, 1.0) = 0.72;
uniform float puddle_coverage : hint_range(0.0, 1.0) = 0.52;
uniform float rain_ripple_strength : hint_range(0.0, 1.0) = 0.65;
uniform bool is_arena_floor = false;

// Figure-ground separation (distance desaturation & slight contrast pull)
uniform float distance_desat : hint_range(0.0, 0.85) = 0.30;
uniform float desat_start_m = 14.0;
uniform float desat_end_m = 72.0;

// Foreground anti-occlusion dither fade (Zone3_Foreground)
uniform bool enable_foreground_dither = false;
uniform float dither_fade_start_m = 6.0;
uniform float dither_fade_end_m = 2.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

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

vec3 rain_ripple_normal(vec2 wp, float t) {
	vec2 cell = floor(wp * 2.4);
	vec2 f = fract(wp * 2.4) - 0.5;
	float rnd = hash21(cell);
	float phase = fract(t * 0.85 + rnd);
	vec2 center = (vec2(hash21(cell + 17.3), hash21(cell + 41.9)) - 0.5) * 0.45;
	vec2 d = f - center;
	float dist = length(d);
	float ring = sin((dist - phase * 0.48) * 58.0) * exp(-dist * 10.0) * (1.0 - phase);
	float mask = smoothstep(0.45, 0.05, dist);
	vec2 grad = normalize(d + vec2(0.0001)) * ring * mask * 0.24;
	return normalize(vec3(grad.x, grad.y, 1.0));
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Foreground occlusion dither discard when camera approaches Zone3 props
	float cam_dist = distance(CAMERA_POSITION_WORLD, v_world_pos);
	if (enable_foreground_dither && cam_dist < dither_fade_start_m) {
		float alpha_keep = clamp((cam_dist - dither_fade_end_m) / max(0.01, dither_fade_start_m - dither_fade_end_m), 0.0, 1.0);
		if (alpha_keep < bayer4x4(FRAGCOORD.xy)) {
			discard;
		}
	}

	vec2 uv_scaled = UV * uv_scale;
	vec3 col = base_color.rgb;
	if (use_albedo_tex) {
		col *= texture(albedo_tex, uv_scaled).rgb;
	}

	// Subtle procedural micro-detail for clean non-flat 3D surfaces
	float micro = value_noise(v_world_pos.xz * 3.5 + v_world_pos.xy * 1.5);
	col *= mix(0.92, 1.06, micro);

	// Distance desaturation (keeps Zone 2 / Zone 4 behind fighters visually calm)
	float arena_dist = length(v_world_pos.xz);
	float desat_t = smoothstep(desat_start_m, desat_end_m, arena_dist) * distance_desat;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(luma * 0.92, luma * 0.96, luma * 1.08), desat_t);

	// Wetness & puddles on upward surfaces
	float up_mask = smoothstep(0.62, 0.92, v_world_normal.y);
	float puddle_n = value_noise(v_world_pos.xz * 0.38) * 0.65 + value_noise(v_world_pos.xz * 1.15) * 0.35;
	float puddle_mask = smoothstep(1.0 - puddle_coverage, 1.0 - puddle_coverage + 0.18, puddle_n) * up_mask * wetness;

	// Darken wet asphalt/concrete slightly while dropping roughness to glossy mirror puddles
	float wet_darken = mix(1.0, 0.72, wetness * up_mask * 0.7 + puddle_mask * 0.3);
	col *= wet_darken;

	float final_rough = roughness_value;
	final_rough = mix(final_rough, final_rough * 0.55, wetness * up_mask);
	final_rough = mix(final_rough, 0.06, puddle_mask);

	// Arena floor distance-grid cadence marks (subtle pro fighting distance cues)
	if (is_arena_floor) {
		vec2 grid = abs(fract(v_world_pos.xz * 0.5 - 0.5) - 0.5) / 0.5;
		float seam = 1.0 - smoothstep(0.0, 0.045, min(grid.x, grid.y));
		col = mix(col, col * 0.68, seam * 0.45);
	}

	if (puddle_mask > 0.08 && rain_ripple_strength > 0.01) {
		vec3 rip = rain_ripple_normal(v_world_pos.xz, TIME);
		NORMAL_MAP = rip * 0.5 + 0.5;
		NORMAL_MAP_DEPTH = puddle_mask * rain_ripple_strength * 0.85;
	}

	ALBEDO = col;
	METALLIC = mix(metallic_value, 0.25, puddle_mask * 0.4);
	ROUGHNESS = clamp(final_rough, 0.04, 1.0);
	SPECULAR = mix(0.5, 0.85, puddle_mask);
	EMISSION = emission_color * emission_energy;
}
