// LA ROCA CON CONTORNO SUAVE (07/12; scripts/world/piso/roca_suave.gd). 'campo' = el suelo (1) y la roca (0) del piso a
// varios puntos por celda, ya SUAVIZADO; aqui se le suma un ruido y se corta en 0,5: el borde es una curva entre las
// celdas, a escalones de UN pixel (se trabaja en pixeles enteros del mundo: sigue siendo pixel art). La roca se pinta como
// la de la cueva (terreno_sprites._pintar_muro_cueva): la cara SUR iluminada, el filo NORTE apagado, estratos suaves y el
// canto en negro, con los cinco tonos de la rampa del tramo.
shader_type canvas_item;

uniform sampler2D campo : filter_linear, repeat_disable;
uniform vec2 tam_px = vec2(3200.0, 1920.0);
uniform vec4 rampa[5];
uniform float semilla = 0.0;
uniform float ruido_amp = 0.06;
uniform float luz_alto = 14.0;
uniform float grano = 1.0;   // (07/12) pixeles de GRANO px del mundo: la mazmorra en pixel gordo (scripts/fx/terreno_grueso.gd)

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + semilla) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// (07/12, el jefe: "se notan las escalonaciones") El campo, leido en CUBICO (B-spline con 4 lecturas lineales): en lineal
// el contorno salia a tramos rectos de un punto del campo (16 px) y se veian los escalones de la rejilla.
float campo_cubico(vec2 uv) {
	vec2 tam = vec2(textureSize(campo, 0));
	vec2 p = uv * tam - 0.5;
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 f2 = f * f;
	vec2 f3 = f2 * f;
	vec2 w0 = (1.0 - 3.0 * f + 3.0 * f2 - f3) / 6.0;
	vec2 w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0;
	vec2 w2 = (1.0 + 3.0 * f + 3.0 * f2 - 3.0 * f3) / 6.0;
	vec2 w3 = f3 / 6.0;
	vec2 g0 = w0 + w1;
	vec2 g1 = w2 + w3;
	vec2 h0 = (i - 0.5 + w1 / g0) / tam;
	vec2 h1 = (i + 1.5 + w3 / g1) / tam;
	return g0.y * (g0.x * texture(campo, vec2(h0.x, h0.y)).r + g1.x * texture(campo, vec2(h1.x, h0.y)).r)
		+ g1.y * (g0.x * texture(campo, vec2(h0.x, h1.y)).r + g1.x * texture(campo, vec2(h1.x, h1.y)).r);
}

float suelo(vec2 px) {
	float f = campo_cubico(px / tam_px);
	return f + (vnoise(px * 0.035) - 0.5) * 2.0 * ruido_amp;
}

void fragment() {
	vec2 px = (floor(UV * tam_px / grano) + 0.5) * grano;   // (cada pixel del dibujo, de GRANO px)
	if (suelo(px) > 0.5) {
		COLOR = vec4(0.0);
	} else {
		bool canto = suelo(px + vec2(grano, 0.0)) > 0.5 || suelo(px - vec2(grano, 0.0)) > 0.5
			|| suelo(px + vec2(0.0, grano)) > 0.5 || suelo(px - vec2(0.0, grano)) > 0.5;
		float dsur = 99.0;
		for (int k = 1; k <= 16; k++) {
			if (float(k) * grano > luz_alto) { break; }
			if (suelo(px + vec2(0.0, float(k) * grano)) > 0.5) { dsur = float(k) * grano; break; }
		}
		float dnorte = 99.0;
		for (int k = 1; k <= 4; k++) {
			if (suelo(px - vec2(0.0, float(k) * grano)) > 0.5) { dnorte = float(k) * grano; break; }
		}
		float base = vnoise(px * 0.21);
		float luz = clamp(1.0 - dsur / luz_alto, 0.0, 1.0);
		float v = base * 0.5 * 0.5 + 0.16 + luz * 0.52;
		if (dnorte < 4.0 * grano) { v -= 0.30; }
		v += (vnoise(vec2(px.x * 0.03, px.y * 0.12)) - 0.5) * 0.26;
		int idx = clamp(int(v * 5.0), 0, 4);
		vec4 col = rampa[idx];
		if (canto) { col = vec4(0.02, 0.02, 0.03, 1.0); }
		COLOR = vec4(col.rgb, 1.0);
	}
}
