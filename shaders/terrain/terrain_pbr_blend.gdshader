shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// COLOR RGBA stores normalized material weights. Current mapping:
// R = grass, G = dirt, B = path, A = reserved fourth biome layer.
uniform float blend_sharpness : hint_range(0.25, 8.0, 0.05) = 1.15;
uniform float terrain_ao_light_affect : hint_range(0.0, 1.0, 0.01) = 0.35;
uniform bool use_control_map = false;
uniform sampler2D control_map : repeat_disable, filter_linear_mipmap;

uniform sampler2D layer0_base_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D layer0_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D layer0_roughness : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D layer0_metallic : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D layer0_ao : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 layer0_tint : source_color = vec4(1.0);
uniform float layer0_uv_scale = 0.5;
uniform float layer0_normal_strength = 1.0;

uniform sampler2D layer1_base_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D layer1_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D layer1_roughness : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D layer1_metallic : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D layer1_ao : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 layer1_tint : source_color = vec4(1.0);
uniform float layer1_uv_scale = 0.5;
uniform float layer1_normal_strength = 1.0;

uniform sampler2D layer2_base_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D layer2_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D layer2_roughness : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D layer2_metallic : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D layer2_ao : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 layer2_tint : source_color = vec4(1.0);
uniform float layer2_uv_scale = 0.5;
uniform float layer2_normal_strength = 1.0;

uniform sampler2D layer3_base_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D layer3_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D layer3_roughness : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D layer3_metallic : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D layer3_ao : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 layer3_tint : source_color = vec4(1.0);
uniform float layer3_uv_scale = 0.5;
uniform float layer3_normal_strength = 1.0;


vec3 unpack_normal(vec3 encoded_normal, float strength) {
	vec3 normal = encoded_normal * 2.0 - 1.0;
	normal.xy *= strength;
	return normalize(normal);
}


void fragment() {
	vec4 raw_weights = use_control_map ? texture(control_map, UV2) : COLOR;
	vec4 weights = pow(max(raw_weights, vec4(0.0)), vec4(blend_sharpness));
	float weight_sum = dot(weights, vec4(1.0));
	if (weight_sum < 0.0001) {
		weights = vec4(1.0, 0.0, 0.0, 0.0);
		weight_sum = 1.0;
	}
	weights /= weight_sum;

	vec2 uv0 = UV * layer0_uv_scale;
	vec2 uv1 = UV * layer1_uv_scale;
	vec2 uv2 = UV * layer2_uv_scale;
	vec2 uv3 = UV * layer3_uv_scale;

	vec3 albedo = texture(layer0_base_color, uv0).rgb * layer0_tint.rgb * weights.r;
	albedo += texture(layer1_base_color, uv1).rgb * layer1_tint.rgb * weights.g;
	albedo += texture(layer2_base_color, uv2).rgb * layer2_tint.rgb * weights.b;
	albedo += texture(layer3_base_color, uv3).rgb * layer3_tint.rgb * weights.a;

	vec3 blended_normal = unpack_normal(texture(layer0_normal, uv0).rgb, layer0_normal_strength) * weights.r;
	blended_normal += unpack_normal(texture(layer1_normal, uv1).rgb, layer1_normal_strength) * weights.g;
	blended_normal += unpack_normal(texture(layer2_normal, uv2).rgb, layer2_normal_strength) * weights.b;
	blended_normal += unpack_normal(texture(layer3_normal, uv3).rgb, layer3_normal_strength) * weights.a;
	blended_normal = normalize(blended_normal);

	float roughness = texture(layer0_roughness, uv0).r * weights.r;
	roughness += texture(layer1_roughness, uv1).r * weights.g;
	roughness += texture(layer2_roughness, uv2).r * weights.b;
	roughness += texture(layer3_roughness, uv3).r * weights.a;

	float metallic = texture(layer0_metallic, uv0).r * weights.r;
	metallic += texture(layer1_metallic, uv1).r * weights.g;
	metallic += texture(layer2_metallic, uv2).r * weights.b;
	metallic += texture(layer3_metallic, uv3).r * weights.a;

	float ao = texture(layer0_ao, uv0).r * weights.r;
	ao += texture(layer1_ao, uv1).r * weights.g;
	ao += texture(layer2_ao, uv2).r * weights.b;
	ao += texture(layer3_ao, uv3).r * weights.a;

	ALBEDO = albedo;
	NORMAL_MAP = blended_normal * 0.5 + 0.5;
	ROUGHNESS = clamp(roughness, 0.02, 1.0);
	METALLIC = clamp(metallic, 0.0, 1.0);
	AO = clamp(ao, 0.0, 1.0);
	AO_LIGHT_AFFECT = terrain_ao_light_affect;
}
