// Poussière dorée par-dessus la foule, par nappes lentes.
shader_type canvas_item;
render_mode unshaded;

uniform float cam;
uniform vec2 area;
uniform float amount = 1.0;

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 43.7);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 s = floor((UV * area + vec2(cam, 0.0)) / 4.0) * 4.0;
	float n = vnoise(s / vec2(420.0, 130.0) + vec2(-TIME * 0.10, 2.0)) * 0.6 + vnoise(s / vec2(150.0, 60.0) + vec2(-TIME * 0.22, 40.0)) * 0.4;
	float dither = (mod(floor(s.x / 4.0) + floor(s.y / 4.0), 2.0) - 0.5) * 0.06;
	float a = floor(clamp((n + dither - 0.50) * 3.0, 0.0, 1.0) * 5.0) / 5.0;
	float band = smoothstep(200.0, 420.0, s.y) * (1.0 - smoothstep(860.0, 960.0, s.y));
	COLOR = vec4(0.86, 0.62, 0.36, a * band * 0.13 * amount);
}
