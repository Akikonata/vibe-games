shader_type spatial;
render_mode diffuse_toon, specular_toon, cull_back, ambient_light_disabled;

// Energy-Clamped Anime Fighting Game Cel Shader (Zero Overexposure, Crisp Facial Features)
// Note: GLTFDocument ImageTexture is already sRGB-decoded by Metal/Vulkan sampler; omit source_color to avoid double-gamma darkening of pastel hair & clothes.
uniform sampler2D albedo_tex : filter_linear_mipmap;
uniform bool use_albedo_tex = true;
uniform vec4 base_color : source_color = vec4(1.0);

uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform bool use_normal_tex = false;
uniform float normal_scale : hint_range(0.0, 2.0) = 0.25;

// Texture clarity tuning for anime faces & eyes
uniform float tex_contrast : hint_range(0.8, 1.5) = 1.0;
uniform float tex_saturation : hint_range(0.8, 1.5) = 1.0;
uniform float lit_brightness : hint_range(0.5, 1.1) = 0.96;

uniform int cel_bands : hint_range(2, 4) = 3;
uniform float shadow_threshold : hint_range(0.0, 1.0) = 0.42;
uniform float shadow_softness : hint_range(0.002, 0.25) = 0.06;
uniform vec3 shadow_tint : source_color = vec3(0.76, 0.72, 0.80);

uniform float specular_threshold : hint_range(0.5, 0.99) = 0.90;
uniform float specular_strength : hint_range(0.0, 1.5) = 0.16;

uniform vec3 rim_color : source_color = vec3(1.0, 0.90, 0.85);
uniform float rim_intensity : hint_range(0.0, 3.0) = 0.35;
uniform float rim_power : hint_range(1.0, 8.0) = 3.8;

// Combat state overlays
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 state_glow_color : source_color = vec3(1.0, 0.82, 0.25);
uniform float state_glow_strength : hint_range(0.0, 2.0) = 0.0;

void fragment() {
	vec4 tex = use_albedo_tex ? texture(albedo_tex, UV) : vec4(1.0);
	vec3 col = tex.rgb * base_color.rgb;

	// Subtle contrast & saturation lift so painted anime eyes, lashes, nose & mouth stay crisp
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(vec3(luma), col, tex_saturation);
	col = clamp((col - 0.5) * tex_contrast + 0.5, vec3(0.0), vec3(1.0));

	ALBEDO = mix(col, vec3(1.0), hit_flash * 0.85);
	ROUGHNESS = 0.90;
	METALLIC = 0.0;

	if (use_normal_tex) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_scale;
	}

	// Keep base emission minimal so bright skin & white clothes never blow out
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	vec3 rim_emit = rim_color * smoothstep(0.62, 0.80, fresnel) * rim_intensity * 0.08;
	vec3 state_emit = state_glow_color * fresnel * state_glow_strength;
	EMISSION = rim_emit + state_emit + vec3(hit_flash * 0.45);
}

void light() {
	float ndotl = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	// Soften harsh self-shadowing across bangs/eyes so anime faces stay clean
	float atten = mix(0.65, 1.0, ATTENUATION);
	float lit_val = ndotl * atten;

	float band_main = smoothstep(shadow_threshold - shadow_softness, shadow_threshold + shadow_softness, lit_val);
	float cel = band_main;
	if (cel_bands >= 3) {
		float mid_t = shadow_threshold * 0.55;
		float band_mid = smoothstep(mid_t - shadow_softness, mid_t + shadow_softness, lit_val);
		cel = mix(0.35, 0.72, band_mid);
		cel = mix(cel, 1.0, band_main);
	}

	// Energy-clamped cel shading: LIGHT_COLOR is 1.0 at energy=1.0; clamp strictly <= lit_brightness * ALBEDO
	vec3 light_norm = LIGHT_COLOR;
	vec3 tinted_light = mix(shadow_tint, vec3(lit_brightness), clamp(cel, 0.0, 1.0));
	vec3 contrib = ALBEDO * light_norm * tinted_light;
	DIFFUSE_LIGHT = min(DIFFUSE_LIGHT + contrib, ALBEDO * lit_brightness);

	// Subtle anime specular highlight (never washes out skin)
	vec3 half_vec = normalize(LIGHT + VIEW);
	float ndoth = max(dot(NORMAL, half_vec), 0.0);
	float spec = smoothstep(specular_threshold, specular_threshold + 0.03, ndoth) * band_main;
	SPECULAR_LIGHT += light_norm * spec * specular_strength * 0.25;

	// Subtle directional rim light
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	float dir_rim = smoothstep(0.55, 0.72, fresnel * (0.25 + 0.75 * band_main));
	SPECULAR_LIGHT += rim_color * light_norm * dir_rim * rim_intensity * 0.28;
}
