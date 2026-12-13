// ============================================================
//  realidad_rota.gdshader -- EL GOLPE CON VACIO PARTE LA REALIDAD (13/12, el jefe: "que cuando golpee fragmente la realidad").
//  No es un dibujo encima: coge LO QUE HAY EN PANTALLA (suelo, enemigo, todo) y lo rompe; por los huecos se ve el Vacio con sus
//  estrellas. Todo por celdas de pixel (celda), sin nada liso. Lo lleva scripts/fx/vacio/realidad_rota.gd.
//   version 0 CRISTAL: se raja en cristales, se separan, los del centro saltan y luego vuelven a su sitio
//   version 1 TAJO: una raja en la direccion del golpe; la imagen se desliza a cada lado, como papel mal cortado
//   version 2 AGUJERO: la imagen se retuerce hacia un punto negro, que se cierra de golpe
// ============================================================
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D pantalla : hint_screen_texture, filter_nearest, repeat_disable;
uniform float celda = 1.15;
uniform float u = 0.0;          // 0..1 de su vida
uniform float radio = 24.0;     // en celdas
uniform vec2 dir = vec2(1.0, 0.0);
uniform float semilla = 1.0;
uniform int version = 0;
uniform vec3 negro = vec3(0.03, 0.01, 0.06);
uniform vec3 noche = vec3(0.09, 0.03, 0.17);
uniform vec3 violeta = vec3(0.5, 0.22, 0.88);
uniform vec3 vivo = vec3(0.42, 0.52, 1.0);
uniform vec3 lila = vec3(0.82, 0.72, 1.0);

varying vec2 loc;
varying vec2 mundo;

const int N = 16;

float h1(float n) { return fract(sin(n * 127.1 + semilla * 3.7) * 43758.5453); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	loc = VERTEX;
	mundo = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// los centros de los cristales: 3 dentro, 5 en medio, 8 fuera (cada vez mas grandes hacia fuera)
vec2 centro(int i) {
	float f = float(i);
	float a; float r;
	if (i < 3) { a = f / 3.0; r = 0.17; }
	else if (i < 8) { a = (f - 3.0) / 5.0 + 0.07; r = 0.5; }
	else { a = (f - 8.0) / 8.0; r = 0.86; }
	a = (a + (h1(f) - 0.5) * 0.09) * 6.28318;
	r *= radio * (0.82 + 0.36 * h1(f + 40.0));
	return vec2(cos(a), sin(a) * 0.85) * r;
}

// el cristal mas cercano (x), y cuanto falta para su borde (y)
vec2 cual(vec2 p) {
	float d1 = 1e6; float d2 = 1e6; float quien = 0.0;
	for (int i = 0; i < N; i++) {
		float d = length(p - centro(i));
		if (d < d1) { d2 = d1; d1 = d; quien = float(i); } else if (d < d2) { d2 = d; }
	}
	return vec2(quien, d2 - d1);
}

vec3 vacio(vec2 celm) {
	// estrellas clavadas al mundo: es una ventana, no un dibujo que se mueve con el golpe
	float s = h2(celm);
	vec3 c = mix(negro, noche, step(0.5, h2(floor(celm / 5.0))));
	if (s > 0.955) {
		c = (s > 0.985 && sin(TIME * 9.0 + s * 900.0) > -0.2) ? lila : (s > 0.97 ? vivo : violeta);
	}
	return c;
}

void fragment() {
	vec2 p = floor(loc / celda) + 0.5;
	vec2 celm = floor(mundo / celda);
	// cuanto vale una celda en la pantalla
	vec2 paso = vec2(dFdx(SCREEN_UV).x / dFdx(loc).x, dFdy(SCREEN_UV).y / dFdy(loc).y) * celda;
	vec2 aqui = SCREEN_UV + (p - loc / celda) * paso;   // el centro de mi celda
	float abre = smoothstep(0.04, 0.16, u) * (1.0 - smoothstep(0.58, 0.86, u));
	float rebota = 1.0 + 0.25 * sin(clamp((u - 0.16) * 9.0, 0.0, 3.1416));
	vec4 res = vec4(0.0);
	if (version == 0) {
		float e = abre * 0.26 * rebota;
		float crece = radio * smoothstep(0.0, 0.07, u) * 1.12;
		vec2 c = cual(p / (1.0 + e));
		vec2 s = centro(int(c.x));
		vec2 q = p - s * e;
		vec2 c2 = cual(q);
		float borde = radio * (0.94 + 0.16 * h1(c2.x + 7.0));
		bool esta = abs(c2.x - c.x) < 0.5;
		bool salta = c.x < 2.5 || (c.x < 7.5 && h1(c.x + 90.0) > 0.6);   // los del centro salen volando (realidad_rota.gd los pinta)
		float lejos = length(p * vec2(1.0, 1.15));
		if (length(q * vec2(1.0, 1.15)) < borde && esta && !(salta && abre > 0.15)) {
			vec2 tuerce = floor((vec2(h1(c.x + 11.0), h1(c.x + 23.0)) - 0.5) * 9.0 * abre + 0.5);
			vec3 f = texture(pantalla, aqui + (q - p + tuerce) * paso).rgb;
			f = mix(f, f * vec3(0.78, 0.7, 1.25) + vec3(0.03, 0.0, 0.08), abre);
			// un cristal de cada tantos coge la luz
			if (h1(c.x + 61.0) > 0.7) { f += vec3(0.16, 0.12, 0.28) * abre; }
			res = vec4(f, step(0.02, abre));
			if (c2.y < (abre > 0.3 ? 0.9 : 1.3) && lejos < crece) {   // la raja entre cristales
				float apaga = 1.0 - smoothstep(0.86, 1.0, u);
				res = vec4(c2.y < 0.75 ? (u < 0.16 ? lila : vivo) : violeta, step(h2(p + floor(u * 14.0)), apaga * 1.1));
			}
		} else if (lejos < borde && abre > 0.02) {
			res = vec4(vacio(celm), 1.0);
		}
	} else if (version == 1) {
		vec2 d = normalize(dir);
		vec2 n = vec2(-d.y, d.x);
		float a = dot(p, d);
		float b = dot(p, n);
		float L = radio * 1.5;
		float trozo = floor(a / 4.0);
		float quiebro = mix(h1(trozo), h1(trozo + 1.0), fract(a / 4.0)) * 5.0 - 2.5;
		b -= quiebro;
		float huso = max(0.0, 1.0 - (a / L) * (a / L));
		float llega = smoothstep(-L, L, a);
		float corre_ab = smoothstep(llega * 0.12, llega * 0.12 + 0.07, u) * (1.0 - smoothstep(0.58, 0.86, u));
		float w = huso * radio * 0.3 * corre_ab * rebota;
		float campo = huso * (1.0 - smoothstep(radio * 0.35, radio * 0.75, abs(b)));
		if (abs(b) < w) {
			res = vec4(vacio(celm), 1.0);
			if (abs(b) > w - 1.3) { res.rgb = vivo; } else if (abs(b) > w - 2.6) { res.rgb = violeta; }
		} else if (huso > 0.0 && campo * corre_ab > 0.03) {
			float lado = sign(b);
			// a escalones: la imagen se va en tiras, no de goma
			float banda = floor(abs(b) / 5.0);
			float desliza = lado * floor((7.0 - banda * 1.6) * corre_ab * step(0.2, campo) + 0.5);
			float aparta = lado * floor(w * 0.7 * campo + 0.5);
			vec3 f = texture(pantalla, aqui - (d * desliza + n * aparta) * paso).rgb;
			res = vec4(mix(f, f * vec3(0.8, 0.72, 1.22) + vec3(0.02, 0.0, 0.06), campo * corre_ab), 1.0);
			float lb = abs(fract(abs(b) / 5.0) * 5.0);
			if (lb < 1.0 && h1(floor(a / 5.0) + banda * 17.0) > 0.62 && campo > 0.25) { res.rgb = violeta; }
		}
	} else {
		float r = length(p * vec2(1.0, 1.12));
		float R = radio * 1.25;
		float chupa = smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(0.52, 0.64, u));
		float r0 = radio * 0.42 * chupa * (0.94 + 0.06 * sin(TIME * 22.0));
		float ang = atan(p.y, p.x);
		if (r < r0) {
			res = vec4(vacio(celm), 1.0);
			if (r > r0 - 1.4) { res.rgb = lila; } else if (r > r0 - 2.8) { res.rgb = vivo; }
		} else if (r < R && chupa > 0.02) {
			float k = 1.0 - (r - r0) / (R - r0);
			float giro = k * k * 2.4 * chupa;
			float lejos2 = mix(r, r + (R - r) * 0.55 * k, chupa);
			float a2 = ang + giro;
			vec2 q = floor(vec2(cos(a2), sin(a2)) * lejos2 / vec2(1.0, 1.12)) + 0.5;
			vec3 f = texture(pantalla, aqui + (q - p) * paso).rgb;
			res = vec4(mix(f, f * vec3(0.62, 0.5, 1.2), k * chupa), 1.0);
			float brazo = fract((ang + giro * 1.6 + r * 0.11 + TIME * 3.0) / 6.28318 * 3.0);
			if (brazo < 0.13 * k + 0.02 && k > 0.15) { res.rgb = k > 0.6 ? vivo : violeta; }
		}
		float onda = (u - 0.6) / 0.28;   // se cierra y suelta el golpe
		if (onda > 0.0 && onda < 1.0) {
			float ro = R * 1.15 * (1.0 - pow(1.0 - onda, 2.0));
			float dist = abs(r - ro);
			if (dist < 4.0 * (1.0 - onda) + 0.5) {
				vec3 f2 = texture(pantalla, aqui - floor(normalize(p) * 5.0 * (1.0 - onda) + 0.5) * paso).rgb;
				res = vec4(dist < 1.2 ? mix(violeta, lila, 1.0 - onda) : f2 * vec3(0.8, 0.7, 1.3), 1.0);
			}
		}
	}
	COLOR = res;
}
