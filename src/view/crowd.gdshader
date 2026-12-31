// Découpe de l'atlas par instance. Couleur d'instance : teinte plate dans rgb, sa force dans a.
// INSTANCE_CUSTOM : x = planche + 64 * mode, y = colonne + variation (0..1), z = ligne + hauteur au-dessus du sol / 256 px,
// w = opacité (+ 2 si l'homme respire sur place).
shader_type canvas_item;
render_mode unshaded;

const int SHEETS = 48;
uniform sampler2D atlas : filter_nearest;
uniform vec4 frames[SHEETS]; // origine x, y, largeur, hauteur d'une image, en pixels de l'atlas
uniform vec4 info[SHEETS];   // ancre x, y, largeur de l'ombre (pixels source), 1 si spartiate
uniform vec2 atlas_size;
uniform vec4 king_outline : source_color = vec4(1.0, 0.86, 0.42, 1.0);
uniform vec4 ally_glow = vec4(0.0); // cri, rage, égide : liseré lumineux commun, force dans a
uniform bool shadows = false;       // même lot, dessiné en ombres portées
uniform float newest = -1.0;        // corps au sol : dernière case écrite (< 0 : lot ordinaire)
uniform float slots = 1.0;

varying flat vec4 v_rect;
varying flat vec4 v_tint;
varying flat vec4 v_mode; // mode, variation, opacité, spartiate

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1130));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 43.7);
}

void vertex() {
	float mode = floor((INSTANCE_CUSTOM.x + 0.25) / 64.0);
	int sheet = clamp(int(INSTANCE_CUSTOM.x + 0.25 - mode * 64.0), 0, SHEETS - 1);
	vec4 f = frames[sheet];
	vec4 g = info[sheet];
	float column = floor(INSTANCE_CUSTOM.y + 0.002);
	float row = floor(INSTANCE_CUSTOM.z + 0.0005);
	float variation = clamp(INSTANCE_CUSTOM.y - column, 0.0, 1.0);
	float alpha = INSTANCE_CUSTOM.w;
	bool breathes = alpha > 1.5;
	if (breathes) {
		alpha -= 2.0;
	}
	if (newest >= 0.0) {
		float age = mod(newest - float(INSTANCE_ID) + slots, slots) / slots;
		alpha *= 1.0 - smoothstep(0.65, 1.0, age);
	}
	v_rect = vec4(f.xy + vec2(column, row) * f.zw, f.zw);
	v_tint = COLOR;
	v_mode = vec4(mode, variation, alpha, g.w);
	if (shadows) {
		float hop = (INSTANCE_CUSTOM.z - row) * 128.0;
		float w = mode > 1.5 ? 0.0 : g.z * (1.0 - hop / 200.0);
		VERTEX = (g.xy + vec2(1.0, hop) + (UV - 0.5) * vec2(w, w * 0.46)) / f.zw;
	} else if (breathes) {
		// Le buste monte et descend d'un pixel, chacun à son rythme.
		VERTEX.y += (1.0 - UV.y) * step(0.1, sin(TIME * 2.6 + variation * 40.0)) / f.w;
	}
}

float solid(vec2 p) {
	if (p.x < 0.0 || p.y < 0.0 || p.x >= v_rect.z || p.y >= v_rect.w) {
		return 0.0;
	}
	return textureLod(atlas, (v_rect.xy + p) / atlas_size, 0.0).a;
}

void fragment() {
	if (shadows) {
		vec2 q = UV * 2.0 - 1.0;
		if (dot(q, q) > 1.0) {
			discard;
		}
		COLOR = vec4(0.06, 0.03, 0.03, 0.42 * min(v_mode.z, 1.0));
	} else {
		vec2 p = min(UV * v_rect.zw, v_rect.zw - 0.01);
		vec4 c = textureLod(atlas, (v_rect.xy + p) / atlas_size, 0.0);
		float mode = v_mode.x;
		float alpha = v_mode.z;
		if (c.a < 0.5) {
			if (mode == 0.0 && v_mode.w > 0.5 && ally_glow.a > 0.02 && newest < 0.0) {
				if (solid(p + vec2(1, 0)) + solid(p - vec2(1, 0)) + solid(p + vec2(0, 1)) + solid(p - vec2(0, 1)) < 0.5) {
					discard;
				}
				c = vec4(ally_glow.rgb, 1.0);
				alpha *= ally_glow.a;
			} else if (mode == 1.0) {
				// Le roi porte un second liseré, doré.
				float near_px = solid(p + vec2(1, 0)) + solid(p - vec2(1, 0)) + solid(p + vec2(0, 1)) + solid(p - vec2(0, 1));
				float far_px = solid(p + vec2(2, 0)) + solid(p - vec2(2, 0)) + solid(p + vec2(0, 2)) + solid(p - vec2(0, 2))
						+ solid(p + vec2(1, 1)) + solid(p - vec2(1, 1)) + solid(p + vec2(1, -1)) + solid(p + vec2(-1, 1));
				if (near_px + far_px < 0.5) {
					discard;
				}
				c = vec4(near_px > 0.5 ? king_outline.rgb : vec3(0.45, 0.24, 0.06), 1.0);
			} else {
				discard;
			}
		} else if (mode == 3.0) {
			// Construction : v = vie restante. Le tas s'affaisse par blocs et noircit.
			float v = v_mode.y;
			float n = hash(floor(p / 5.0));
			if (p.y < (1.0 - v) * v_rect.w * 0.55 + (n - 0.5) * 16.0 * (1.0 - v)) {
				discard;
			}
			c.rgb *= n > v + 0.15 ? 0.5 : 1.0;
		} else if (mode == 4.0) {
			// Chantier : v = avancement, le tas monte depuis le sol.
			float top = (1.0 - v_mode.y) * v_rect.w + (hash(floor(p.xx / 4.0)) - 0.5) * 12.0;
			if (p.y < top) {
				discard;
			}
			c.rgb = mix(c.rgb, vec3(0.95, 0.72, 0.36), p.y < top + 4.0 ? 0.6 : 0.12);
		} else if (mode < 1.5) {
			// Variation entre hommes : clarté et chaleur.
			float v = v_mode.y - 0.5;
			c.rgb *= vec3(1.0 + v * 0.26, 1.0 + v * 0.20, 1.0 + v * 0.10);
		}
		c.rgb = mix(c.rgb, v_tint.rgb, v_tint.a);
		if (v_mode.w > 0.5 && newest < 0.0) {
			c.rgb += ally_glow.rgb * ally_glow.a * 0.10;
		}
		COLOR = vec4(c.rgb, min(alpha, 1.0));
	}
}
