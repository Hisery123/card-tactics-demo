shader_type spatial;
// Soft additive pool of light on the ground under lanterns, fires and crystals.
// Cheap stand-in for many small real lights (the Compatibility renderer limits
// how many lights can touch one mesh).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 light_color : source_color = vec4(1.0, 0.7, 0.35, 1.0);
uniform float intensity : hint_range(0.0, 2.0) = 0.45;
// Set per scene (SceneLighting): faint in daylight, full strength underground.
global uniform float light_pool_strength;

void fragment() {
	float distance_from_centre = length(UV - vec2(0.5)) * 2.0;
	float falloff = pow(clamp(1.0 - distance_from_centre, 0.0, 1.0), 2.0);
	ALBEDO = light_color.rgb * intensity * light_pool_strength * falloff;
}
