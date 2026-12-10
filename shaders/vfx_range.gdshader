shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(0.25, 0.8, 1.0, 1.0);
void fragment() {
 float r = length(UV * 2.0 - 1.0);
 float edge = smoothstep(0.975, 0.988, r);
 ALBEDO = tint.rgb;
 ALPHA = (0.045 + edge * 0.5) * (1.0 - smoothstep(0.993, 1.0, r)) * (0.9 + sin(TIME * 3.0) * 0.1);
}
