shader_type spatial;
render_mode diffuse_toon, specular_toon, cull_disabled, ambient_light_disabled;

// Next-Gen ZZZ / Granblue Fantasy Versus Anime Cel Shader (v3.0)
// Strictly preserves canon face textures, pastel hair colors & outfits while fusing anime characters into PBR worlds:
//   1. Energy-clamped 3-band Cel Shading (zero overexposure on faces/white dresses)
//   2. Stylized Anisotropic Hair/Crown Silk Angel-Ring Highlight (subtle top-silhouette gloss!)
//   3. Stage-Matched Dynamic Floor Bounce & Environmental Rim Reflection (pink/cyan/emerald/warm sun!)
//   4. Pulsing Energy Rim for Super / Phase 2 / Kurumi BPM >= 140

uniform sampler2D albedo_tex : filter_linear_mipmap;
uniform bool use_albedo_tex = true;
uniform vec4 base_color : source_color = vec4(1.0);

uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform bool use_normal_tex = false;
uniform float normal_scale : hint_range(0.0, 2.0) = 0.25;

uniform float tex_contrast : hint_range(0.8, 1.5) = 1.02;
uniform float tex_saturation : hint_range(0.8, 1.5) = 1.03;
uniform float lit_brightness : hint_range(0.5, 1.2) = 0.98;

uniform int cel_bands : hint_range(2, 4) = 3;
uniform float shadow_threshold : hint_range(0.0, 1.0) = 0.36;
uniform float shadow_softness : hint_range(0.002, 0.25) = 0.07;
uniform vec3 shadow_tint : source_color = vec3(0.74, 0.70, 0.82);

uniform float specular_threshold : hint_range(0.5, 0.99) = 0.88;
uniform float specular_strength : hint_range(0.0, 1.5) = 0.24;

// Stage-Matched Environmental Rim & Floor Bounce Fusion!
uniform vec3 rim_color : source_color = vec3(1.0, 0.72, 0.86);
uniform float rim_intensity : hint_range(0.0, 3.0) = 0.42;
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;
uniform vec3 bounce_color : source_color = vec3(0.45, 0.32, 0.55);
uniform float bounce_strength : hint_range(0.0, 1.0) = 0.22;

// Combat state overlays
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 state_glow_color : source_color = vec3(1.0, 0.82, 0.25);
uniform float state_glow_strength : hint_range(0.0, 2.5) = 0.0;

// Professional UV2 3x2 Hand-Drawn Anime Face Expression Atlas (Material Slot 1: FaceExprMat)
// Layout (1536x1024, 512x512/cell):
//   0: neutral (samples original UV0 albedo_tex directly -> 100% original model fidelity)
//   1: happy   (^ ^ smiling eyes + rosy blush | cheerful D-smile)
//   2: angry   (furrowed V-brows + glare eyes | fierce shouting mouth)
//   3: surprised (wide sparkling eyes + high brows | cute round O mouth)
//   4: panic   (teary worried eyes + blush | wavy flustered mouth)
//   5: talk_blink (clean closed blink eyes | talking mouth; closed smile for Mebuki)
uniform bool face_atlas_enable = false;
uniform sampler2D face_atlas_tex : filter_linear_mipmap;
uniform int face_eye_idx = 0;
uniform int face_mouth_idx = 0;
uniform float face_eye_blend : hint_range(0.0, 1.0) = 1.0;
uniform float face_mouth_blend : hint_range(0.0, 1.0) = 1.0;

varying vec3 v_world_normal;
varying float v_local_y;

void vertex() {
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_local_y = VERTEX.y;
}

vec3 _sample_face_cell(int idx, vec2 fuv) {
	int clamped = clamp(idx, 0, 5);
	int c = clamped % 3;
	int r = clamped / 3;
	vec2 pad = clamp(fuv, vec2(0.005), vec2(0.995));
	vec2 auv = (vec2(float(c), float(r)) + pad) / vec2(3.0, 2.0);
	return texture(face_atlas_tex, auv).rgb;
}

void fragment() {
	// FaceExprMat is strictly front-facing so recessed eye/mouth back-walls NEVER poke through closed/happy eyes!
	if (face_atlas_enable && !FRONT_FACING) {
		discard;
	}
	vec4 tex = use_albedo_tex ? texture(albedo_tex, UV) : vec4(1.0);
	vec3 col = tex.rgb * base_color.rgb;

	// UV2 3x2 Hand-Drawn Anime Face Atlas Swap (Strictly isolated to Material Slot 1 -> 100% True 3D Bangs Occlusion!)
	if (face_atlas_enable && (face_eye_idx > 0 || face_mouth_idx > 0)) {
		vec2 fuv = UV2;
		// Perimeter feather so FaceExprMat transitions invisibly into BodyMat (Slot 0) at chin/cheeks/forehead
		float edge_fade = smoothstep(0.004, 0.055, fuv.x)
			* smoothstep(0.004, 0.055, 1.0 - fuv.x)
			* smoothstep(0.004, 0.055, fuv.y)
			* smoothstep(0.004, 0.055, 1.0 - fuv.y);
		// Independent upper face (eyes/brows/blush) and lower face (mouth), split cleanly across nose bridge
		float lower_mask = smoothstep(0.585, 0.665, fuv.y);
		float upper_mask = 1.0 - lower_mask;

		vec3 upper_col = col;
		if (face_eye_idx > 0 && face_eye_blend > 0.001) {
			vec3 eye_tex = _sample_face_cell(face_eye_idx, fuv) * base_color.rgb;
			upper_col = mix(col, eye_tex, face_eye_blend * edge_fade);
		}

		vec3 lower_col = col;
		if (face_mouth_idx > 0 && face_mouth_blend > 0.001) {
			vec3 mouth_tex = _sample_face_cell(face_mouth_idx, fuv) * base_color.rgb;
			lower_col = mix(col, mouth_tex, face_mouth_blend * edge_fade);
		}

		col = upper_col * upper_mask + lower_col * lower_mask;
	}

	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(vec3(luma), col, tex_saturation);
	col = clamp((col - 0.5) * tex_contrast + 0.5, vec3(0.0), vec3(1.0));

	// Double-sided cloth safety: inner faces of open sleeves/skirts render softly shaded cloth instead of exposing black cull_front outline voids!
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		col *= 0.84;
	}

	ALBEDO = mix(col, vec3(1.0), hit_flash * 0.85);
	ROUGHNESS = 0.86;
	METALLIC = 0.0;

	if (use_normal_tex) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_scale;
	}

	// Stage-colored floor bounce light (upward-facing downward normals pick up neon/floor color!)
	float down_mask = smoothstep(0.15, -0.75, v_world_normal.y) * smoothstep(1.35, 0.05, v_local_y);
	vec3 floor_bounce = bounce_color * down_mask * bounce_strength * col;

	// Crisp environmental rim + dynamic Super/Phase-2 energy pulse (damped on dark hair/cloth to avoid plastic glare)
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	vec3 rim_emit = rim_color * smoothstep(0.62, 0.84, fresnel) * rim_intensity * 0.08 * mix(0.42, 1.0, smoothstep(0.06, 0.55, luma));
	float pulse = 0.78 + 0.22 * sin(TIME * 8.0);
	vec3 state_emit = state_glow_color * smoothstep(0.42, 0.82, fresnel) * state_glow_strength * pulse;
	EMISSION = floor_bounce + rim_emit + state_emit + vec3(hit_flash * 0.45);
}

void light() {
	float ndotl = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float atten = mix(0.68, 1.0, ATTENUATION);
	float lit_val = ndotl * atten;

	// Anime-standard soft face lighting on FaceExprMat: prevents tiny 3D eyelid/socket creases from casting harsh curved shadow lines under closed/happy eyes!
	float eff_soft = face_atlas_enable ? max(shadow_softness, 0.20) : shadow_softness;
	float eff_thresh = face_atlas_enable ? (shadow_threshold * 0.72) : shadow_threshold;
	float band_main = smoothstep(eff_thresh - eff_soft, eff_thresh + eff_soft, lit_val);
	float cel = band_main;
	if (face_atlas_enable) {
		cel = mix(0.76, 1.0, band_main);
	} else if (cel_bands >= 3) {
		float mid_t = shadow_threshold * 0.55;
		float band_mid = smoothstep(mid_t - shadow_softness, mid_t + shadow_softness, lit_val);
		cel = mix(0.36, 0.74, band_mid);
		cel = mix(cel, 1.0, band_main);
	}

	vec3 light_norm = LIGHT_COLOR;
	vec3 tinted_light = mix(shadow_tint, vec3(lit_brightness), clamp(cel, 0.0, 1.0));
	vec3 contrib = ALBEDO * light_norm * tinted_light;
	DIFFUSE_LIGHT = min(DIFFUSE_LIGHT + contrib, ALBEDO * lit_brightness);

	// Energy-clamped, albedo-aware anime cel highlight (prevents multi-light plastic glare on dark hair/shawl/gloves)
	float albedo_luma = dot(ALBEDO, vec3(0.2126, 0.7152, 0.0722));
	float dark_damp = mix(0.28, 0.85, smoothstep(0.06, 0.55, albedo_luma));
	vec3 light_att = min(LIGHT_COLOR, vec3(1.15)) * ATTENUATION;

	vec3 half_vec = normalize(LIGHT + VIEW);
	float ndoth = max(dot(NORMAL, half_vec), 0.0);
	float crown_mask = smoothstep(1.22, 1.48, v_local_y) * smoothstep(0.25, 0.82, v_world_normal.y);
	float angel_ring = smoothstep(0.87, 0.93, ndoth) * crown_mask * 0.22;
	float spec = smoothstep(specular_threshold, specular_threshold + 0.04, ndoth) * band_main;
	vec3 spec_tint = mix(ALBEDO * 1.15 + vec3(0.06), vec3(1.0), 0.32);
	vec3 spec_contrib = light_att * spec_tint * (spec * specular_strength * 0.15 + angel_ring * 0.16) * dark_damp;

	// Subtle attenuated directional rim highlight (strictly capped across all stage lights)
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	float dir_rim = smoothstep(0.58, 0.80, fresnel * (0.25 + 0.75 * band_main));
	vec3 rim_contrib = rim_color * light_att * dir_rim * rim_intensity * 0.16 * mix(0.40, 1.0, dark_damp);

	vec3 spec_cap = mix(vec3(0.09), vec3(0.18), smoothstep(0.08, 0.65, albedo_luma));
	SPECULAR_LIGHT = min(SPECULAR_LIGHT + spec_contrib + rim_contrib, spec_cap);
}
