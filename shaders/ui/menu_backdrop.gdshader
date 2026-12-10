shader_type canvas_item;
// Procedural dusk landscape used behind the main menu: sky gradient, stars,
// moon, layered ridge silhouettes with drifting mist, and a vignette.
// Placeholder for painted key art; swap the ColorRect for a TextureRect later.

uniform vec3 sky_top : source_color = vec3(0.035, 0.045, 0.11);
uniform vec3 sky_mid : source_color = vec3(0.13, 0.12, 0.27);
uniform vec3 sky_horizon : source_color = vec3(0.86, 0.47, 0.25);
uniform vec3 mist_color : source_color = vec3(0.55, 0.42, 0.52);
uniform vec3 ridge_far : source_color = vec3(0.17, 0.15, 0.30);
uniform vec3 ridge_near : source_color = vec3(0.015, 0.02, 0.045);
uniform vec2 moon_position = vec2(0.76, 0.24);
uniform float moon_radius = 0.055;
uniform float drift_speed = 0.006;
uniform float aspect = 1.7778;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float value = 0.0;
	float amplitude = 0.5;
	for (int i = 0; i < 5; i++) {
		value += amplitude * noise(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		amplitude *= 0.5;
	}
	return value;
}

// Height (0..1 from the bottom) of a ridge line at horizontal position x.
float ridge(float x, float seed, float base, float height, float roughness) {
	float n = fbm(vec2(x * roughness + seed, seed * 1.7));
	float sharp = 1.0 - abs(2.0 * noise(vec2(x * roughness * 2.3 + seed, 4.0)) - 1.0);
	return base + height * (0.65 * n + 0.35 * sharp * n);
}

void fragment() {
	vec2 uv = UV;
	float up = 1.0 - uv.y;
	vec2 p = vec2(uv.x * aspect, uv.y);

	// Sky.
	vec3 color = mix(sky_mid, sky_top, smoothstep(0.35, 1.0, up));
	float glow = exp(-pow(max(up - 0.30, 0.0) * 4.2, 1.6));
	color = mix(color, sky_horizon, glow * 0.85);

	// Stars, fading towards the horizon.
	vec2 star_grid = p * 240.0;
	float star_seed = hash(floor(star_grid));
	float star = step(0.9965, star_seed) * smoothstep(0.5, 0.1, length(fract(star_grid) - 0.5));
	star *= 0.55 + 0.45 * sin(TIME * (1.0 + star_seed * 3.0) + star_seed * 40.0);
	color += vec3(0.9, 0.92, 1.0) * star * smoothstep(0.45, 0.85, up);

	// Moon with halo.
	float moon_distance = length((uv - moon_position) * vec2(aspect, 1.0));
	float moon = smoothstep(moon_radius, moon_radius - 0.004, moon_distance);
	float crater = fbm((uv - moon_position) * 38.0);
	color = mix(color, vec3(1.0, 0.95, 0.82) * (0.82 + 0.18 * crater), moon);
	color += vec3(1.0, 0.82, 0.55) * 0.34 * exp(-moon_distance * 6.0) * (1.0 - moon);

	// High thin clouds.
	float cloud = fbm(vec2(p.x * 1.6 + TIME * drift_speed * 2.0, uv.y * 7.0));
	color = mix(color, sky_horizon * 1.05, smoothstep(0.52, 0.85, cloud) * 0.22 * smoothstep(0.30, 0.55, up) * smoothstep(0.95, 0.6, up));

	// Ridge layers, far to near, each followed by a band of mist.
	for (int layer = 0; layer < 4; layer++) {
		float t = float(layer) / 3.0;
		float x = p.x + TIME * drift_speed * (0.4 + t * 1.6);
		float height = ridge(x, 13.0 + float(layer) * 7.3, 0.34 - t * 0.27, 0.20 + t * 0.06, 1.3 + t * 1.6);
		// Pine-like serration on the two nearest layers.
		if (layer >= 2) {
			float teeth = abs(fract(x * (38.0 + t * 30.0)) - 0.5) * 2.0;
			float jitter = noise(vec2(floor(x * (38.0 + t * 30.0)), float(layer)));
			height += (1.0 - teeth) * (0.012 + 0.03 * jitter) * t;
		}
		float mask = smoothstep(height + 0.0025, height - 0.0025, up);
		vec3 ridge_color = mix(ridge_far, ridge_near, pow(t, 0.8));
		ridge_color = mix(ridge_color, sky_horizon, 0.16 * (1.0 - t) * glow);
		color = mix(color, ridge_color, mask);
		float mist = fbm(vec2(p.x * 2.2 - TIME * drift_speed * (3.0 + t * 4.0), up * 9.0 + float(layer) * 3.1));
		float mist_band = smoothstep(height + 0.02, height - 0.16, up) * (1.0 - t * 0.85);
		color = mix(color, mist_color, mist_band * mist * 0.42);
	}

	// Vignette, and a darker left side so the menu column stays readable.
	vec2 centered = uv - 0.5;
	color *= 1.0 - 0.75 * dot(centered, centered);
	color *= mix(0.55, 1.0, smoothstep(0.0, 0.55, uv.x));

	COLOR = vec4(color, 1.0);
}
