// ============================================================
//  nube_tormenta.gdshader -- EL NUBARRON DE LA TORMENTA (13/12, el jefe: "la nube es fea de pelotas, hay que rehacer el efecto
//  completo"). Un monton de bultos (esferas) puestos en 3D que GIRAN alrededor del eje de la nube, fundidos unos con otros, con
//  luz de arriba, la panza oscura y deshilachada, y relampagos que la encienden por dentro. Los tonos, en 6 escalones.
//  Lo pinta tormenta.gd (_nube) en un rectangulo; luego pasa por CapaPixel como todas las magias.
// ============================================================
shader_type canvas_item;

const int N = 44;
uniform vec4 bultos[44];          // xyz = sitio (y hacia abajo, en radios de la nube), w = radio
uniform float giro = 0.0;
uniform float forma = 1.0;        // 0 = nada, 1 = hecha (los bultos llegan girando y crecen)
uniform float deshace = 0.0;      // 0 = entera, 1 = se ha deshecho a jirones
uniform float alfa = 1.0;
uniform float t = 0.0;
uniform vec3 relampago = vec3(0.0);   // xy = donde, z = fuerza
uniform vec3 relampago2 = vec3(0.0);

const vec3 TONO[6] = {vec3(0.10, 0.10, 0.19), vec3(0.19, 0.19, 0.37), vec3(0.29, 0.30, 0.39), vec3(0.43, 0.45, 0.58),
	vec3(0.60, 0.63, 0.79), vec3(0.86, 0.90, 0.98)};

float azar(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(azar(i), azar(i + vec2(1.0, 0.0)), f.x), mix(azar(i + vec2(0.0, 1.0)), azar(i + vec2(1.0, 1.0)), f.x), f.y);
}

float capas(vec2 p) { return ruido(p) * 0.55 + ruido(p * 2.1 + 7.3) * 0.3 + ruido(p * 4.3 + 1.7) * 0.15; }

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 2.8, UV.y * 2.2 - 1.6);
	float cg = cos(giro);
	float sg = sin(giro);
	vec3 n = vec3(0.0);
	float peso = 0.0;
	float z_max = -9.0;
	float w_max = 0.0;
	for (int i = 0; i < N; i++) {
		vec4 b = bultos[i];
		if (b.w <= 0.0) continue;
		float k = clamp(forma * 1.6 - 0.6 * float(i) / float(N), 0.0, 1.0);
		k = 1.0 - (1.0 - k) * (1.0 - k);
		if (k <= 0.0) continue;
		float lejos = 1.0 + (1.0 - k) * 0.55;
		float ag = (1.0 - k) * 1.2;
		float cx = cos(ag) * cg - sin(ag) * sg;
		float sx = sin(ag) * cg + cos(ag) * sg;
		vec3 c = vec3(b.x * cx + b.z * sx, b.y, b.z * cx - b.x * sx) * vec3(lejos, 1.0, lejos);
		float r = b.w * k * (1.0 - 0.35 * deshace);
		vec2 d = p - c.xy;
		// el canto de cada bulto, rugoso (gira con el)
		float ang = atan(d.y, d.x);
		r *= 0.93 + 0.17 * ruido(vec2(ang * 2.2 + float(i) * 3.1, float(i) + t * 0.35));
		float h = r * r - dot(d, d);
		if (h <= 0.0) continue;
		float s = sqrt(h);
		float z = c.z + s;
		float w = exp(15.0 * z);
		n += w * vec3(d / r, s / r);
		peso += w;
		w_max = max(w_max, w);
		z_max = max(z_max, z);
	}
	if (peso <= 0.0) discard;
	n = normalize(n);
	// la panza, cortada a ras y deshilachada
	float fleco = 0.10 + 0.20 * capas(vec2(p.x * 3.2 + giro * 1.3, t * 0.5)) - 0.12 * p.x * p.x;
	if (p.y > fleco) discard;
	if (deshace > 0.0 && capas(p * 3.4 + vec2(giro, t * 0.2)) < deshace * 1.05) discard;
	float luz = dot(n, normalize(vec3(-0.45, -0.80, 0.42)));
	// entre bulto y bulto, su surco en sombra
	float surco = 1.0 - w_max / peso;
	float v = 0.34 + 0.40 * luz - 0.30 * smoothstep(0.12, 0.6, surco);
	v += 0.10 * clamp(z_max - 0.35, -1.0, 1.0);
	v -= 0.36 * smoothstep(-0.55, 0.16, p.y);
	v += (capas(p * vec2(4.5, 6.5) + vec2(giro * 2.0, 0.0)) - 0.5) * 0.26;
	float f = relampago.z * exp(-dot((p - relampago.xy) * vec2(1.0, 1.35), (p - relampago.xy) * vec2(1.0, 1.35)) * 6.5)
		+ relampago2.z * exp(-dot((p - relampago2.xy) * vec2(1.0, 1.35), (p - relampago2.xy) * vec2(1.0, 1.35)) * 8.0);
	// el relampago la enciende POR DENTRO: aclara sin borrar los bultos ni sus surcos
	v = min(v, 0.80);
	v += f * (0.28 + 0.30 * n.z - 0.45 * surco);
	int q = clamp(int(floor(clamp(v, 0.0, 0.999) * 6.0)), 0, 5);
	vec3 col = TONO[q];
	if (f > 0.3 && q >= 4) col = mix(col, vec3(1.0, 0.95, 0.62), f > 0.75 ? 0.8 : 0.4);
	COLOR = vec4(col, alfa);
}
