shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(1.0);
uniform float progress = 0.0;
uniform float arc = 0.0;
uniform float burst = 0.0;
void fragment() {
 vec2 p = UV * 2.0 - 1.0;
 float r = length(p);
 float ring = smoothstep(0.65, 0.76, r) * (1.0 - smoothstep(0.82, 0.98, r));
 float core = pow(max(0.0, 1.0-r), 4.0) * (1.0-progress);
 float angle_mask = mix(1.0, smoothstep(-0.3, 0.45, p.y), arc);
 float crescent = (1.0 - smoothstep(0.87, 0.98, r)) * smoothstep(0.65, 0.78, length(p - vec2(0.0, -0.24)));
 float rays = pow(max(0.0, 1.0 - abs(p.x * p.y) * 32.0), 3.0) * pow(max(0.0, 1.0-r), 0.8);
 float shape = mix(ring * 0.7 + core, crescent, arc);
 shape = mix(shape, core * 1.8 + rays * 0.9 + ring * 0.25, burst);
 ALBEDO = tint.rgb;
 EMISSION = tint.rgb * 0.65;
 ALPHA = shape * angle_mask * tint.a * pow(1.0-progress, 0.65);
}
