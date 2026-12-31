// Tout le décor en un rectangle : falaise, sol, bord du précipice et mer. Repère : pixels de l'écran 1920x1080 + caméra.
shader_type canvas_item;
render_mode unshaded;

uniform float cam;
uniform vec2 origin;
uniform vec2 area;
uniform sampler2D cliff : filter_nearest, repeat_enable;
uniform sampler2D ground : filter_nearest, repeat_enable;
uniform sampler2D edge : filter_nearest, repeat_enable;
const float TOP = 300.0;
const float BOTTOM = 924.0;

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
	vec2 s = floor((UV * area + origin + vec2(cam, 0.0)) * 0.5); // pixels source du défilé
	float y = s.y * 2.0;
	vec3 c;
	float dither = (mod(s.x + s.y, 2.0) - 0.5) * 0.05;
	float n = vnoise(s / vec2(110.0, 60.0) + 7.0) * 0.6 + vnoise(s / vec2(38.0, 22.0) + 90.0) * 0.4 + dither;
	if (y < TOP) {
		vec2 size = vec2(textureSize(cliff, 0));
		// Calée sur le pied de la falaise, quelle que soit la hauteur de l'image.
		vec2 p = vec2(s.x, clamp(s.y - TOP * 0.5 + size.y, 0.0, size.y - 1.0));
		c = texture(cliff, (p + 0.5) / size).rgb;
		c *= 0.80 + 0.30 * smoothstep(0.35, 0.65, vnoise(vec2(s.x / 160.0, 3.0)));
		c *= mix(0.55, 1.05, smoothstep(0.0, TOP, y));
	} else if (y < BOTTOM) {
		vec2 size = vec2(textureSize(ground, 0));
		// Deux tirages décalés, choisis par plages : la tuile ne se voit plus.
		vec2 shift = vnoise(s / vec2(70.0, 40.0) + 31.0) + dither > 0.5 ? vec2(53.0, 29.0) : vec2(0.0);
		c = texture(ground, (s + shift + 0.5) / size).rgb;
		c = mix(vec3(dot(c, vec3(0.33))), c, 0.86);
		c *= n < 0.36 ? 0.80 : (n < 0.45 ? 0.89 : (n > 0.66 ? 1.10 : 0.98));
		// Piste foulée au milieu, ombre de la falaise en haut.
		float path = 1.0 - smoothstep(0.0, 0.36, abs((y - 620.0) / 624.0 + (vnoise(vec2(s.x / 90.0, 1.0)) - 0.5) * 0.3));
		c *= 1.0 + 0.09 * floor(path * 3.0) / 3.0;
		float shade = (y - TOP) / 90.0 + (vnoise(s / vec2(34.0, 40.0) + 9.0) - 0.5) * 0.5 + (vnoise(s / vec2(9.0, 7.0)) - 0.5) * 0.25 + dither;
		c *= shade < 0.18 ? 0.42 : (shade < 0.45 ? 0.62 : (shade < 0.8 ? 0.82 : 1.0));
	} else {
		vec2 size = vec2(textureSize(edge, 0));
		vec2 p = s - vec2(0.0, BOTTOM * 0.5);
		vec3 still = texture(edge, (vec2(p.x, min(p.y, size.y - 1.0)) + 0.5) / size).rgb;
		// La mer est la partie bleue de l'image : elle seule ondule.
		float sea = step(still.r * 1.03, still.b);
		float wave = floor(sin(TIME * 1.1 + p.y * 0.55 + p.x * 0.03) * 1.6 + sin(TIME * 0.6 + p.y * 1.3) * 1.2 + 0.5);
		vec3 moved = texture(edge, (vec2(p.x + wave, min(p.y, size.y - 1.0)) + 0.5) / size).rgb;
		c = mix(still, moved, sea * step(moved.r * 1.03, moved.b));
		float glint = step(0.86, vnoise(vec2(p.x / 9.0 + TIME * 0.5, p.y / 1.5 - TIME * 0.35)));
		c += sea * glint * vec3(0.20, 0.17, 0.12);
	}
	// Côté ennemi : le défilé s'enfonce dans une ombre froide.
	float far = smoothstep(2000.0, 3000.0, s.x * 2.0 + dither * 400.0);
	c = mix(c, c * vec3(0.60, 0.64, 0.80), far);
	COLOR = vec4(c, 1.0);
}
