shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.55, 0.34, 0.23, 1.0);
uniform float detail_scale : hint_range(0.2, 12.0) = 2.4;
uniform float surface_roughness : hint_range(0.08, 1.0) = 0.78;
uniform float surface_metallic : hint_range(0.0, 1.0) = 0.0;
uniform float grain_amount : hint_range(0.0, 1.0) = 0.35;
uniform float detail_strength : hint_range(0.0, 0.35) = 0.12;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D roughness_texture : filter_linear_mipmap, repeat_enable;

varying vec3 world_position;
varying vec2 surface_uv;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	surface_uv = UV;
}

void fragment() {
	float broad = 0.5 + 0.5 * sin(dot(world_position, vec3(7.1, 11.7, 5.3)) * detail_scale);
	float fine = 0.5 + 0.5 * sin(dot(world_position, vec3(29.0, 17.0, 31.0)) * detail_scale + broad * 4.2);
	float grain = 0.5 + 0.5 * sin((world_position.x + world_position.z * 0.43) * detail_scale * 18.0 + fine * 3.0);
	float variation = mix(broad * 0.65 + fine * 0.35, grain, grain_amount);
	float albedo_factor = 1.0 + (variation - 0.5) * detail_strength * 2.0;
	vec3 albedo_sample = texture(albedo_texture, surface_uv).rgb;
	vec3 normal_sample = texture(normal_texture, surface_uv).rgb;
	float roughness_sample = texture(roughness_texture, surface_uv).r;
	ALBEDO = base_color.rgb * albedo_sample * albedo_factor;
	NORMAL_MAP = normal_sample;
	NORMAL_MAP_DEPTH = 0.85;
	ROUGHNESS = clamp(roughness_sample * surface_roughness + (fine - 0.5) * 0.06, 0.08, 1.0);
	METALLIC = surface_metallic;
}
