shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grass_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 tile_scale = vec2(4.0, 3.0);
uniform float clearing_inner = 0.48;
uniform float clearing_outer = 0.88;
uniform float transition_noise = 0.14;
uniform float surface_roughness = 0.92;

varying vec3 local_vertex;


void vertex() {
	local_vertex = VERTEX;
}


void fragment() {
	vec2 tiled_uv = UV * tile_scale;
	vec3 grass = texture(grass_albedo, tiled_uv).rgb;
	vec3 dirt = texture(dirt_albedo, tiled_uv * 1.07 + vec2(0.19, 0.31)).rgb;

	// Elliptical open clearing: dirt remains dominant through the readable
	// combat center, while low-frequency texture variation softens its edge.
	vec2 arena_position = vec2(local_vertex.x / 12.0, local_vertex.z / 8.0);
	float radial_distance = length(arena_position);
	float variation = (grass.g - grass.r) * transition_noise;
	float grass_amount = smoothstep(
		clearing_inner,
		clearing_outer,
		radial_distance + variation
	);

	ALBEDO = mix(dirt, grass, grass_amount);
	ROUGHNESS = surface_roughness;
	METALLIC = 0.0;
}
