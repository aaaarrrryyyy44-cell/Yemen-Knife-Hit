shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.55, 0.34, 0.23, 1.0);
uniform float detail_scale : hint_range(0.2, 12.0) = 2.4;
uniform float surface_roughness : hint_range(0.08, 1.0) = 0.78;
uniform float surface_metallic : hint_range(0.0, 1.0) = 0.0;
uniform float grain_amount : hint_range(0.0, 1.0) = 0.35;
uniform float detail_strength : hint_range(0.0, 0.35) = 0.12;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float broad = 0.5 + 0.5 * sin(dot(world_position, vec3(7.1, 11.7, 5.3)) * detail_scale);
	float fine = 0.5 + 0.5 * sin(dot(world_position, vec3(29.0, 17.0, 31.0)) * detail_scale + broad * 4.2);
	float grain = 0.5 + 0.5 * sin((world_position.x + world_position.z * 0.43) * detail_scale * 18.0 + fine * 3.0);
	float variation = mix(broad * 0.65 + fine * 0.35, grain, grain_amount);
	float albedo_factor = 1.0 + (variation - 0.5) * detail_strength * 2.0;
	ALBEDO = base_color.rgb * albedo_factor;
	ROUGHNESS = clamp(surface_roughness + (fine - 0.5) * 0.12, 0.08, 1.0);
	METALLIC = surface_metallic;
}
