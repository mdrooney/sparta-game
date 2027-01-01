// Signes au sol et effets : une forme par instance, pixelisée par pas de 2 px.
// INSTANCE_CUSTOM = (forme, avancement 0..1, graine, paramètre). Couleur d'instance : couleur et opacité.
shader_type canvas_item;
render_mode unshaded;

varying flat vec4 v_c;
varying flat vec4 v_color;
varying flat vec2 v_size;

float hash(float p) {
	return fract(sin(p * 127.1 + 11.7) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i.x + i.y * 57.0), b = hash(i.x + 1.0 + i.y * 57.0);
	float c = hash(i.x + (i.y + 1.0) * 57.0), d = hash(i.x + 1.0 + (i.y + 1.0) * 57.0);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_c = INSTANCE_CUSTOM;
	v_color = COLOR;
	v_size = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy));
}

void fragment() {
	int shape = int(v_c.x + 0.5);
	float k = v_c.y;
	float seed = v_c.z;
	float extra = v_c.w;
	vec2 size = max(v_size, vec2(2.0));
	vec2 uv = (floor(UV * size * 0.5) + 0.5) * 2.0 / size;
	vec2 q = uv * 2.0 - 1.0;
	vec2 pix = uv * size;
	float d = length(q);
	float px = 4.0 / max(size.x, size.y); // 2 px dans le repère de q
	vec3 c = v_color.rgb;
	float a = 0.0;
	if (shape == 0) { // zone annoncée, au sol
		if (d < 1.0) {
			a = d < k ? 0.34 : 0.16;
			a += 0.10 * step(fract((pix.x + pix.y * 1.5) / 26.0 - TIME * 0.7), 0.38);
			a = abs(d - k) < px * 1.2 ? 0.85 : a;
		}
	} else if (shape == 1) { // son contour, par-dessus la foule
		float ring = step(1.0 - px * 2.4, d) * step(d, 1.0);
		float dash = step(fract(atan(q.y, q.x) / TAU * 24.0 + TIME * 0.5), 0.66);
		a = ring * mix(0.45, 1.0, dash);
		// Un voile sur la troupe : on voit qui est dessous, et le compte à rebours.
		a = max(a, d < 1.0 ? (d < k ? 0.24 : 0.09) : 0.0);
		a = abs(d - k) < px && d < 1.0 ? 0.8 : a;
	} else if (shape == 2) { // couloir de charge
		float border = step(size.y * 0.5 - 5.0, abs(pix.y - size.y * 0.5));
		float chevron = step(fract(pix.x / 56.0 - abs(q.y) * 0.45 - TIME * 1.6), 0.34);
		a = 0.14 + 0.24 * chevron + (uv.x < k ? 0.20 : 0.0);
		a = max(a, border * 0.95);
		a = abs(pix.x - k * size.x) < 3.0 ? 0.95 : a;
		if (extra > 0.5) { // passage par-dessus la troupe
			a = max(border * 0.9, uv.x < k ? 0.20 : 0.07);
		}
	} else if (shape == 3) { // halo du roi
		float ring = step(0.80, d) * step(d, 0.92);
		float ticks = step(0.92, d) * step(d, 1.0) * step(fract(atan(q.y, q.x) / TAU * 12.0 + TIME * 0.12), 0.30);
		a = max(max(ring, ticks) * 0.95, d < 0.80 ? 0.10 + 0.22 * d * d : 0.0);
	} else if (shape == 4) { // lueur ronde
		a = floor(pow(max(1.0 - d, 0.0), 1.5) * 7.0 + 0.5) / 7.0;
	} else if (shape == 5) { // onde
		float w = 0.05 + 0.10 * (1.0 - k);
		float r = d - k;
		a = r > 0.0 ? 0.0 : (r > -w * 0.45 ? 1.0 : (r > -w * 2.2 ? 0.35 * (1.0 + r / (w * 2.2)) : 0.0));
		a *= step(d, 1.0) * (1.0 - k * k);
	} else if (shape == 6) { // taille en arc ; extra = demi-angle
		float ang = atan(q.y, q.x);
		float head = mix(-extra, extra, min(k * 2.0, 1.0));
		float t = (ang + extra) / (2.0 * extra);
		float inner = 1.0 - 0.46 * sin(PI * clamp(t, 0.0, 1.0));
		if (ang > -extra && ang < head && d < 1.0 && d > inner) {
			float depth = (d - inner) / (1.0 - inner);
			a = (0.55 + 0.45 * depth) * (1.0 - smoothstep(0.6, 1.0, k)) * (0.5 + 0.5 * t);
			c = depth > 0.78 ? vec3(1.0, 0.98, 0.90) : c;
		}
	} else if (shape == 7) { // estocade
		float head = min(k * 3.0, 1.0);
		float t = uv.x / head;
		if (t < 1.0) {
			float w = t < 0.82 ? t / 0.82 * 0.7 : (1.0 - t) / 0.18;
			float y = abs(q.y);
			if (y < w) {
				a = (0.25 + 0.75 * t) * (1.0 - smoothstep(0.4, 1.0, k));
				c = y < w * 0.4 ? vec3(1.0, 0.98, 0.90) : c;
			}
		}
	} else if (shape == 8) { // ligne de front
		float y = pix.y + TIME * 0.0;
		float line = step(abs(pix.x - size.x * 0.5), 3.0);
		float dash = step(fract(y / 26.0), 0.62);
		float arrow = step(abs(fract(y / 52.0) - 0.5) * 52.0 + (pix.x - size.x * 0.5) - 5.0, 18.0) * step(12.0, abs(fract(y / 52.0) - 0.5) * 52.0 + (pix.x - size.x * 0.5) - 5.0)
				* step(size.x * 0.5 + 4.0, pix.x);
		float grown = step(abs(q.y), min(k * 5.0, 1.0));
		a = max(line * dash, arrow) * grown * (1.0 - smoothstep(0.7, 1.0, k));
	} else if (shape == 9) { // emprise d'une construction ; extra = 1 si interdite
		vec2 e = min(pix, size - pix);
		float edge = step(min(e.x, e.y), 4.0) * step(fract((pix.x + pix.y) / 20.0 - TIME), 0.6);
		float hatch = extra > 0.5 ? step(fract((pix.x + pix.y) / 18.0), 0.35) * 0.45 : 0.16;
		a = max(edge, hatch);
	} else if (shape == 10) { // colonne de lumière
		a = floor(uv.y * uv.y * (1.0 - abs(q.x)) * 6.0 + 0.5) / 6.0 * (1.0 - k);
	} else if (shape == 11) { // étoile de parade
		float r = sqrt(abs(q.x)) + sqrt(abs(q.y));
		vec2 g = vec2(q.x + q.y, q.x - q.y) * 1.1;
		float r2 = sqrt(abs(g.x)) + sqrt(abs(g.y));
		float s = 1.0 - k * 0.7;
		a = step(min(r, r2 + 0.25), s) * (1.0 - k * k);
		c = min(r, r2 + 0.25) < s * 0.72 ? vec3(1.0, 1.0, 0.96) : c;
	} else if (shape == 12) { // flammes
		vec2 g = floor(pix / 4.0) * 4.0;
		float n = vnoise(vec2(g.x / 18.0 + seed * 9.0, g.y / 24.0 + TIME * 5.0 + seed * 7.0)) * 0.62
				+ vnoise(vec2(g.x / 8.0 + seed * 3.0, g.y / 12.0 + TIME * 8.0)) * 0.38;
		// Goutte : large au tiers bas, pincée au pied.
		float wide = abs(q.x) / (uv.y < 0.78 ? 1.0 : max(sqrt(max(1.0 - (uv.y - 0.78) / 0.22, 0.0)), 0.05));
		float body = min(uv.y, 0.85) * 1.25 - wide * wide * 0.75 - 0.10;
		float v = n * 0.85 + body - 0.78 - k;
		if (v > 0.0) {
			a = v < 0.08 ? 0.65 : 0.92;
			c = v > 0.34 ? vec3(1.0, 0.93, 0.66) : (v > 0.17 ? vec3(1.0, 0.68, 0.24) : (v > 0.07 ? vec3(0.90, 0.38, 0.12) : vec3(0.42, 0.14, 0.10)));
		}
	} else if (shape == 13) { // éclair
		float s = pix.y / 34.0;
		float x0 = (hash(floor(s) + seed * 31.0) - 0.5) * 1.1 * (1.0 - uv.y * uv.y);
		float x1 = (hash(floor(s) + 1.0 + seed * 31.0) - 0.5) * 1.1 * (1.0 - uv.y * uv.y);
		float dist = abs(q.x - mix(x0, x1, fract(s))) * size.x * 0.5;
		float w = 4.0 * (1.0 - k) + 1.0;
		a = dist < w ? 1.0 : (dist < w * 3.5 ? 0.32 : 0.0);
		a *= 1.0 - k * k;
		c = dist < w ? vec3(1.0, 1.0, 0.94) : c;
	} else if (shape == 14) { // trace de brûlure
		float n = vnoise(q * 3.5 + seed * 20.0);
		a = floor((1.0 - smoothstep(0.35, 0.95, d + (n - 0.5) * 0.6)) * 4.0 + 0.5) / 4.0;
	} else if (shape == 15) { // traînée horizontale
		a = uv.x * (1.0 - abs(q.y)) * (1.0 - k);
		a = floor(a * 5.0 + 0.5) / 5.0;
	}
	if (shape == 16) { // souffle en cône ; extra = demi-angle
		float ang = abs(atan(q.y, q.x));
		if (d < 1.0 && ang < extra) {
			float head = 1.0 - (1.0 - k) * (1.0 - k);
			float wave = fract(d * 3.2 - head * 3.0);
			float front = step(abs(d - head), 0.07);
			a = d < head ? max(0.16 + 0.55 * step(0.68, wave) * step(0.25, d), front) : 0.0;
			a = max(a, step(extra - ang, 0.035 / max(d, 0.1)) * step(d, head) * 0.8);
			a *= 1.0 - k * k;
			c = front > 0.5 ? vec3(1.0, 0.99, 0.92) : c;
		}
	} else if (shape == 17) { // jauge de charge au pied du roi : k = remplissage, extra = 1 si pleine
		float turn = fract(atan(q.x, -q.y) / TAU + 1.0);
		float ring = step(0.78, d) * step(d, 0.97);
		float rim = step(0.72, d) * step(d, 1.0) - ring;
		a = ring * (turn < k ? 1.0 : 0.30) + rim * 0.85;
		c = rim > 0.5 ? vec3(0.06, 0.03, 0.02) : (turn < k ? c : vec3(0.20, 0.12, 0.08));
		if (extra > 0.5 && ring > 0.5) {
			c = fract(turn * 12.0 - TIME * 3.0) < 0.35 ? vec3(1.0, 1.0, 0.94) : c;
		}
	} else if (shape == 18) { // zone tenue : garde royale, étendard ; frise qui tourne, extra = sens
		float turn = fract(atan(q.y, q.x) / TAU + 1.0);
		float ring = step(1.0 - px * 2.0, d) * step(d, 1.0);
		float t = fract(turn * floor(size.x / 22.0) + TIME * 0.5 * extra);
		float band = step(1.0 - px * 7.0, d) * step(d, 1.0 - px * 3.0) * step(t, 0.55);
		a = d < 1.0 ? max(max(ring * 0.95, band * 0.75), 0.05 + 0.12 * d * d) : 0.0;
	} else if (shape == 19) { // tourbillon : deux lames qui tournent
		float ang = atan(q.y, q.x) / TAU;
		float arm = fract((ang + TIME * 2.6) * 2.0);
		if (d < 1.0 && d > 0.38) {
			float edge = smoothstep(0.38, 0.7, d);
			a = arm > 0.45 ? (arm - 0.45) / 0.55 * edge : 0.0;
			a = floor(a * 5.0 + 0.5) / 5.0;
			c = d > 0.86 && arm > 0.7 ? vec3(1.0, 0.98, 0.90) : c;
			a *= d > 0.86 ? 1.0 : 0.7;
		}
	} else if (shape == 20) { // sol fendu par la massue
		float ang = atan(q.y, q.x) / TAU + 0.5;
		float n = floor(ang * 11.0);
		float mid = (n + 0.5) / 11.0 + (hash(n + floor(d * 7.0) + seed * 40.0) - 0.5) * 0.045;
		float w = 0.11 * (1.0 - d) / max(d, 0.12) * 0.12 + 0.004;
		float far = 0.55 + 0.45 * hash(n * 3.0 + seed * 9.0);
		a = d < far * min(k * 6.0, 1.0) && abs(ang - mid) < w ? 1.0 - smoothstep(0.5, 1.0, k) : 0.0;
	} else if (shape == 21) { // impact de bouclier : disque plein qui s'ouvre
		float hole = k * 1.05;
		a = d < 1.0 && d > hole ? 1.0 - k * k : 0.0;
		a = floor(a * 6.0 + 0.5) / 6.0;
	}
	if (a <= 0.01) {
		discard;
	}
	COLOR = vec4(c, min(a, 1.0) * v_color.a);
}
