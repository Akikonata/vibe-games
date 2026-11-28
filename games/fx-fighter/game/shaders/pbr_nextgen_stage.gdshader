shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Next-Gen Hybrid PBR Fighting Stage Shader (v3.0 — ZZZ / Granblue Fantasy Versus Standard)
// Procedural triplanar surface micro-relief, normal perturbation & physically-based roughness per material kind:
//   0 = plaster/wall, 1 = wood_plank, 2 = rug/fabric, 3 = polished_marble,
//   4 = wet_asphalt, 5 = brushed_metal, 6 = glass, 7 = foliage

uniform vec4 base_color : source_color = vec4(0.35, 0.38, 0.44, 1.0);
uniform bool use_albedo_tex = false;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float metallic_value : hint_range(0.0, 1.0) = 0.10;
uniform float roughness_value : hint_range(0.04, 1.0) = 0.55;
uniform vec3 emission_color : source_color = vec3(0.0, 0.0, 0.0);
uniform float emission_energy : hint_range(0.0, 16.0) = 0.0;
uniform float uv_scale = 1.0;
uniform int material_kind = 0;

// Rain & wetness
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform float puddle_coverage : hint_range(0.0, 1.0) = 0.45;
uniform float rain_ripple_strength : hint_range(0.0, 1.0) = 0.0;
uniform bool is_arena_floor = false;

// Figure-ground separation (subtle distance desaturation & contrast control)
uniform float distance_desat : hint_range(0.0, 0.85) = 0.16;
uniform float desat_start_m = 13.0;
uniform float desat_end_m = 68.0;

// Zone3 Foreground Camera Dither Fade
uniform bool enable_foreground_dither = false;
uniform float dither_fade_start_m = 5.2;
uniform float dither_fade_end_m = 1.9;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += amp * vnoise(p);
		p *= 2.07;
		amp *= 0.5;
	}
	return v;
}

float bayer4x4(vec2 frag_coord) {
	int x = int(mod(frag_coord.x, 4.0));
	int y = int(mod(frag_coord.y, 4.0));
	const float m[16] = float[16](
		0.0/16.0,  8.0/16.0,  2.0/16.0, 10.0/16.0,
		12.0/16.0, 4.0/16.0, 14.0/16.0,  6.0/16.0,
		3.0/16.0, 11.0/16.0,  1.0/16.0,  9.0/16.0,
		15.0/16.0, 7.0/16.0, 13.0/16.0,  5.0/16.0
	);
	return m[y * 4 + x];
}

vec3 rain_ripple_normal(vec2 wp, float t) {
	vec2 cell = floor(wp * 2.6);
	vec2 f = fract(wp * 2.6) - 0.5;
	float rnd = hash21(cell);
	float phase = fract(t * 0.92 + rnd);
	vec2 center = (vec2(hash21(cell + 17.3), hash21(cell + 41.9)) - 0.5) * 0.45;
	vec2 d = f - center;
	float dist = length(d);
	float ring = sin((dist - phase * 0.48) * 60.0) * exp(-dist * 10.5) * (1.0 - phase);
	float mask = smoothstep(0.46, 0.04, dist);
	vec2 grad = normalize(d + vec2(0.0001)) * ring * mask * 0.28;
	return normalize(vec3(grad.x, grad.y, 1.0));
}

vec2 triplanar_uv(vec3 wp, vec3 wn) {
	vec3 an = abs(wn);
	if (an.y >= an.x && an.y >= an.z) {
		return wp.xz;
	} else if (an.x >= an.y && an.x >= an.z) {
		return wp.zy;
	}
	return wp.xy;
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

	vec2 tp = triplanar_uv(v_world_pos, v_world_normal);
	vec3 col = base_color.rgb;
	if (use_albedo_tex) {
		vec3 tex_c = texture(albedo_tex, UV * uv_scale).rgb;
		col = tex_c * mix(vec3(1.0), base_color.rgb, 0.25);
	}

	float final_rough = roughness_value;
	float final_metal = metallic_value;
	vec3 nrm_ts = vec3(0.0, 0.0, 1.0);
	float nrm_depth = 0.0;

	// Material-semantic procedural PBR micro-surface detail!
	if (!use_albedo_tex) {
		if (material_kind == 1) {
			// Hardwood Planks: staggered plank joints + organic grain + satin varnish sheen!
			float row = floor(tp.y * 4.5);
			float stagger = hash21(vec2(row, 3.1));
			float plank_x = fract(tp.x * 0.85 + stagger);
			float plank_y = fract(tp.y * 4.5);
			float joint = smoothstep(0.0, 0.025, plank_y) * smoothstep(0.0, 0.025, 1.0 - plank_y)
			            * smoothstep(0.0, 0.012, plank_x) * smoothstep(0.0, 0.012, 1.0 - plank_x);
			float plank_tone = mix(0.88, 1.12, hash21(vec2(floor(tp.x * 0.85 + stagger), row)));
			float grain = fbm(vec2(tp.x * 3.0, tp.y * 26.0));
			col *= plank_tone * mix(0.88, 1.08, grain) * mix(0.58, 1.0, joint);
			final_rough = mix(0.24, 0.44, grain) + (1.0 - joint) * 0.35;
			nrm_ts = normalize(vec3((grain - 0.5) * 0.16, (1.0 - joint) * 0.35, 1.0));
			nrm_depth = 0.55;
		} else if (material_kind == 2) {
			// Woven Rug / Velvet Fabric: tactile weave micro-bump + soft matte roughness
			float weave = sin(tp.x * 85.0) * sin(tp.y * 85.0) * 0.5 + 0.5;
			float cloth_n = fbm(tp * 6.5);
			col *= mix(0.90, 1.06, cloth_n * 0.7 + weave * 0.3);
			final_rough = mix(0.84, 0.96, cloth_n);
			nrm_ts = normalize(vec3((weave - 0.5) * 0.22, (cloth_n - 0.5) * 0.18, 1.0));
			nrm_depth = 0.48;
		} else if (material_kind == 3) {
			// Polished Marble / Institutional Exchange Floor: veined polish + crisp SSR reflection!
			float vein = abs(sin((tp.x * 1.4 + tp.y * 0.9 + fbm(tp * 1.6) * 3.2) * 3.14));
			float vein_mask = smoothstep(0.86, 0.99, vein);
			vec2 tile = fract(tp * 0.75);
			float grout = smoothstep(0.0, 0.015, tile.x) * smoothstep(0.0, 0.015, 1.0 - tile.x)
			            * smoothstep(0.0, 0.015, tile.y) * smoothstep(0.0, 0.015, 1.0 - tile.y);
			col = mix(col * mix(0.92, 1.08, fbm(tp * 2.2)), col * 1.28 + vec3(0.06), vein_mask * 0.45);
			col *= mix(0.68, 1.0, grout);
			final_rough = mix(0.09, 0.20, vein_mask) + (1.0 - grout) * 0.42;
			nrm_depth = 0.25;
		} else if (material_kind == 4) {
			// Wet Asphalt / Urban Street: darker wet mineral grain + glossy neon-reflecting puddle pockets
			float grit = fbm(tp * 14.0);
			col *= mix(0.72, 1.02, grit);
			final_rough = mix(0.28, 0.54, grit);
			nrm_ts = normalize(vec3((grit - 0.5) * 0.26, (vnoise(tp * 24.0) - 0.5) * 0.26, 1.0));
			nrm_depth = 0.52;
		} else if (material_kind == 5) {
			// Brushed Steel / Gold Brass: linear brushed streaks
			float brush = vnoise(vec2(tp.x * 48.0, tp.y * 4.0));
			col *= mix(0.90, 1.10, brush);
			final_metal = max(final_metal, 0.78);
			final_rough = mix(0.18, 0.34, brush);
			nrm_ts = normalize(vec3((brush - 0.5) * 0.14, 0.0, 1.0));
			nrm_depth = 0.35;
		} else if (material_kind == 6) {
			// Architectural Glass: clear Fresnel specular sheen
			float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
			col = mix(col, col + vec3(0.24, 0.42, 0.55), fres * 0.55);
			final_rough = 0.06;
			final_metal = 0.15;
		} else {
			// Plaster / Stucco Interior Wall: gentle organic micro-texture + soft vertical AO gradient
			float plaster = fbm(tp * 5.2);
			float wall_grad = smoothstep(0.0, 3.8, v_world_pos.y);
			col *= mix(0.92, 1.05, plaster) * mix(0.90, 1.04, wall_grad);
			final_rough = mix(0.68, 0.86, plaster);
			nrm_ts = normalize(vec3((plaster - 0.5) * 0.10, (vnoise(tp * 11.0) - 0.5) * 0.10, 1.0));
			nrm_depth = 0.28;
		}
	}

	// Distance atmospheric pullback so far vistas recede calmly behind anime fighters
	float arena_dist = length(v_world_pos.xz);
	float desat_t = smoothstep(desat_start_m, desat_end_m, arena_dist) * distance_desat;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(luma * 0.90, luma * 0.95, luma * 1.08), desat_t);

	// Wetness, mirror puddles & live concentric raindrop ripples on upward faces!
	float up_mask = smoothstep(0.62, 0.92, v_world_normal.y);
	float puddle_n = vnoise(v_world_pos.xz * 0.36) * 0.65 + vnoise(v_world_pos.xz * 1.15) * 0.35;
	float puddle_mask = smoothstep(1.0 - puddle_coverage, 1.0 - puddle_coverage + 0.18, puddle_n) * up_mask * wetness;

	if (wetness > 0.02) {
		float wet_darken = mix(1.0, 0.70, wetness * up_mask * 0.65 + puddle_mask * 0.35);
		col *= wet_darken;
		final_rough = mix(final_rough, final_rough * 0.45, wetness * up_mask);
		final_rough = mix(final_rough, 0.04, puddle_mask);
		final_metal = mix(final_metal, 0.28, puddle_mask * 0.45);
		if (puddle_mask > 0.08 && rain_ripple_strength > 0.01) {
			vec3 rip = rain_ripple_normal(v_world_pos.xz, TIME);
			nrm_ts = normalize(mix(nrm_ts, rip, puddle_mask));
			nrm_depth = max(nrm_depth, puddle_mask * rain_ripple_strength * 0.90);
		}
	}

	if (nrm_depth > 0.01) {
		NORMAL_MAP = nrm_ts * 0.5 + 0.5;
		NORMAL_MAP_DEPTH = nrm_depth;
	}

	ALBEDO = col;
	METALLIC = clamp(final_metal, 0.0, 1.0);
	ROUGHNESS = clamp(final_rough, 0.04, 1.0);
	SPECULAR = mix(0.52, 0.92, max(puddle_mask, material_kind == 3 ? 0.55 : 0.0));
	EMISSION = emission_color * emission_energy;
}
