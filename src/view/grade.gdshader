// Étalonnage : multiplie l'image par une lumière chaude, un vignettage et un grain léger.
shader_type canvas_item;
render_mode unshaded, blend_mul;

uniform vec2 area;
uniform float danger = 0.0; // 0..1 : le bord s'assombrit quand le roi va tomber

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 43.7);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float v = smoothstep(0.55, 1.65, length(q * vec2(1.0, 0.92)));
	vec3 c = mix(vec3(1.0, 0.965, 0.90), vec3(0.42, 0.30, 0.30), v);
	c = mix(c, c * vec3(0.85, 0.35, 0.32), danger * smoothstep(0.6, 1.3, length(q)));
	float g = hash(floor(UV * area * 0.5) + floor(TIME * 12.0) * 17.0);
	COLOR = vec4(c * (0.965 + 0.035 * g), 1.0);
}
