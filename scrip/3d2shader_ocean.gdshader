shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
//drender_mode ambient_light_disabled;
/* ========== 深度 ========== */
uniform sampler2D DEPTH_TEXTURE : hint_depth_texture, filter_linear_mipmap;
uniform float near = 0.3;
uniform float far  = 120.0;

float linear_depth(float d) {
	d = 1.0 - 2.0 * d;
	return near * far / (far + d * (near - far));
}

/* ========== 泡沫 ========== */
uniform sampler2D foam_noise : repeat_enable;
uniform float shore_threshold : hint_range(0.05, 5.0) = 0.9;
uniform vec3 shore_color : source_color = vec3(1.0);

/* ========== 颜色 ========== */
uniform vec3 deep_color : source_color = vec3(0.01, 0.05, 0.1);
uniform vec3 shallow_color : source_color = vec3(0.3, 0.6, 0.8);

/* ========== 波浪 ========== */
uniform sampler2D wave_noise : repeat_enable;
uniform float amplitude = 12.0;
uniform float speed = 1.0;

/* ========== 法线 ========== */
uniform sampler2D normal_map : repeat_enable;
uniform float normal_strength = 0.8;
uniform float normal_scale : hint_range(0.01, 40.0) = 4.0;

/* ========== 光照 ========== */
uniform vec3 light_dir = vec3(0.6, 0.8, 0.4);

/* ========== Toon ========== */
uniform vec4 _Shadow : source_color;
uniform vec4 _Mid : source_color;
uniform vec4 _Highlight : source_color;
uniform float _step1 : hint_range(0.0, 1.0) = 0.3;
uniform float _step2 : hint_range(0.0, 1.0) = 0.7;

uniform float _RimThreshould : hint_range(0.0, 1.0) = 0.7;
uniform float _RimStrength : hint_range(0.0, 1.0) = 0.25;

uniform float _SpecularSize : hint_range(0.0, 1.0) = 0.5;
uniform float _SpecularStrengthen : hint_range(0.0, 1.0) = 0.3;
uniform float _SpecularPower = 64.0;

uniform sampler2D _MainTex : source_color;
varying vec3 base_color;

/* ================== 工具 ================== */
float blinn_phong(vec3 v, vec3 l, vec3 n, float m) {
	vec3 h = normalize(l + v);
	float s = pow(max(0.0, dot(n, h)), m);
	s *= step(0.0, dot(n, l));
	return s;
}

/* ================== 顶点 ================== */
void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 uv = world_pos.xz * 0.002;
	float t = TIME * speed;

	float h =
		texture(wave_noise, uv + t * 0.05).r * 1.0 +
		texture(wave_noise, uv * 2.0 + t * 0.08).r * 0.6 +
		texture(wave_noise, uv * 4.0 + t * 0.12).r * 0.4 +
		texture(wave_noise, uv * 8.0 + t * 0.18).r * 0.25;

	VERTEX.y += h * amplitude;
}

/* ================== 片元 ================== */
void fragment() {
	/* ---- 法线 ---- */
	vec3 n = texture(normal_map, UV * normal_scale + TIME * 0.04).rgb;
	NORMAL = mix(NORMAL, normalize(NORMAL + (n * 2.0 - 1.0) * normal_strength), 0.5);

	/* ---- 水体颜色 ---- */
	float fresnel = pow(1.0 - dot(NORMAL, light_dir), 5.0);
	float back_light = clamp(dot(NORMAL, -light_dir), 0.0, 1.0);
	vec3 water = mix(deep_color, shallow_color, fresnel);
	water *= mix(0.5, 1.0, back_light);

	METALLIC = 0.0;
	ROUGHNESS = 0.05 + fresnel * 0.1;

	/* ======================================
	   泡沫接触线（发光）
	   ====================================== */
	vec2 screen_uv = SCREEN_UV;

	float scene_z = texture(DEPTH_TEXTURE, screen_uv).r;
	float water_z = FRAGCOORD.z;
	float dz = abs(linear_depth(scene_z) - linear_depth(water_z)) + 0.03;

	/* ---- 多层泡沫噪声 ---- */
	vec2 foam_uv = UV * 5.0 + TIME * 0.35;
	float foam =
		texture(foam_noise, foam_uv).r * 0.6 +
		texture(foam_noise, foam_uv * 2.0 + TIME * 0.2).r * 0.3 +
		texture(foam_noise, foam_uv * 4.0).r * 0.1;

	float foam_mask = smoothstep(shore_threshold, shore_threshold * 0.25, dz);
	foam_mask *= smoothstep(0.25, 0.75, foam);

	/* ---- 泡沫发光 ---- */
	float foam_glow = foam_mask * 2.0; // 发光强度
	EMISSION = shore_color * foam_glow;

	/* ---- 最终颜色 ---- */
	ALBEDO = mix(shore_color, water, foam_mask);

	base_color = ALBEDO;
}

/* ================== 光照 ================== */
void light() {
	float ndl = max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION;

	float band1 = step(_step1, ndl);
	float band2 = step(_step2, ndl);

	vec3 toon = mix(_Shadow.rgb, _Mid.rgb, band1);
	toon = mix(toon, _Highlight.rgb, band2);

	float rim = 1.0 - clamp(dot(normalize(NORMAL), normalize(light_dir)), 0.0, 1.0);
	rim = step(_RimThreshould, rim) * ndl;

	float spec = blinn_phong(VIEW, LIGHT, NORMAL, _SpecularPower);
	spec = step(_SpecularSize, spec);

	DIFFUSE_LIGHT += base_color * toon * ATTENUATION;
	SPECULAR_LIGHT += rim * _RimStrength * LIGHT_COLOR;
	SPECULAR_LIGHT += spec * _SpecularStrengthen * LIGHT_COLOR;
}