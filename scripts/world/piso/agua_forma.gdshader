// EL AGUA RECORTADA POR UN CONTORNO SUAVE (07/12; scripts/world/piso/agua_forma.gd). Las baldosas de agua de siempre (su
// dibujo y su animacion), y aqui solo se decide QUE PIXELES quedan: los de dentro de la curva del campo (a 0,5), cortado a
// pixeles gordos de 'grano'; la ORILLA, en la curva, con el tono claro del agua y a trazos (como la orilla de las baldosas).
shader_type canvas_item;

uniform sampler2D campo : filter_linear, repeat_disable;
uniform vec2 tam_px = vec2(3200.0, 1920.0);
uniform float grano = 2.0;
uniform vec4 orilla : source_color = vec4(0.8, 0.9, 1.0, 1.0);
// (07/12, el jefe: "es un corte directo entre suelo y agua, no esta mas bajo") LA PARED DE LA ORILLA: el agua esta mas baja
// que el suelo, asi que en la orilla de ARRIBA se ve la tierra bajando hasta el agua (filo claro, tierra en sombra, linea
// mojada); en los lados, una sombra fina. 'tierra' = los tonos del suelo, de oscuro a claro.
uniform vec4 tierra0 : source_color;
uniform vec4 tierra1 : source_color;
uniform vec4 tierra3 : source_color;
uniform float banco = 8.0;     // px de pared que se ven en la orilla de arriba
// (07/12) LA CORRIENTE: el fondo va quieto (las baldosas del lago) y lo que corre son RAYITAS claras que siguen el mapa
// 'flujo' (agua_forma.gd: rumbo, velocidad, cuanta corriente). Cada una nace, avanza un trecho y se apaga; van desfasadas.
uniform sampler2D flujo : filter_linear, repeat_disable;
uniform vec4 luz_agua : source_color = vec4(0.25, 0.45, 0.55, 1.0);
const float VEL = 34.0;       // px por segundo a toda corriente
const float CARRIL = 8.0;     // px entre carriles de rayitas
const float TRAMO = 30.0;     // px entre rayitas de un carril
const float LARGO = 6.0;      // px de largo de una rayita
const float VIDA = 1.4;       // s que vive una rayita

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

// (07/12, el jefe: "un patron repetido cada medio milimetro es horrible; ademas no se mueve, parece muerto") EL FONDO DEL
// AGUA, dibujado aqui y no con las baldosas: ruido en coordenadas del MUNDO (no se repite nunca), dos capas de manchas que
// derivan despacio en direcciones distintas, y en PIXEL: solo los tonos de la rampa del agua, a pixeles gordos y con TRAMADO
// entre tono y tono (como a mano), sin degradados. 'fondo' apagado = la capa usa su baldosa (el hondo del lago).
uniform bool fondo = true;
uniform sampler2D hondura : filter_linear, repeat_disable;   // 0 orilla .. 1 hondo (agua_forma.gd)
// (los tonos sueltos y no en lista: la lista de colores llegaba a ceros y el agua salia negra)
uniform vec4 tono0 : source_color;
uniform vec4 tono1 : source_color;
uniform vec4 tono2 : source_color;
uniform vec4 tono3 : source_color;
uniform vec4 tono4 : source_color;

float vruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

float manchas(vec2 p) {
	return vruido(p) * 0.65 + vruido(p * 2.3 + 17.0) * 0.35;
}

vec4 color_fondo(vec2 px) {
	float t = TIME;
	float a = manchas(px * 0.022 + vec2(t * 0.09, t * 0.036));
	float b = manchas(px * 0.041 + vec2(-t * 0.06, t * 0.1) + 31.0);
	float v = a * 0.6 + b * 0.4;
	// tramado 2x2 (Bayer) en la rejilla de pixeles gordos: el paso de un tono a otro se hace a pixeles sueltos
	vec2 g = floor(px / grano);
	float bayer = (mod(g.x, 2.0) * 2.0 + mod(g.y, 2.0) * 3.0 - mod(g.x, 2.0) * mod(g.y, 2.0) * 4.0) / 4.0 - 0.375;
	// (08/12, el jefe: "este, con mas movimiento y menos claros los colores") ORILLA, MEDIO y PROFUNDO por la distancia a la
	// orilla, un tono mas oscuros que la primera prueba; las manchas pesan mas (los limites entre zonas se mueven de verdad).
	float h = texture(hondura, px / tam_px).r;
	float z = h * 2.6 + (v - 0.5) * 1.5 + bayer * 0.35;
	// (08/12, el jefe: "mas movimiento y mas colores en estas zonas") DENTRO de cada zona, dos tonos mezclados por unas
	// manchas mas pequeñas y mas rapidas (con tramado): la zona ya no es un color plano
	float m = manchas(px * 0.07 + vec2(t * 0.16, -t * 0.11) + 77.0) + bayer * 0.3;
	if (z < 0.5) { return m > 0.78 ? tono3 : tono2; }      // la orilla (sin ondas: "fluctuaciones raras", el jefe)
	if (z < 1.35) { return m > 0.62 ? tono2 : tono1; }      // el medio
	return m > 0.66 ? tono1 : tono0;                          // lo profundo
}

// (07/12) LOS BRILLOS del agua tranquila: rayas cortas horizontales (1-3 pixeles gordos), sueltas, que aparecen, brillan y
// se apagan cada una a su ritmo. El agua de fondo va quieta.
float brillo(vec2 px) {
	vec2 rej = vec2(18.0, 10.0);
	vec2 celda = floor(px / rej);
	if (hash2(celda) < 0.78) { return 0.0; }
	vec2 en = celda * rej + vec2(floor(hash2(celda + 3.1) * 10.0 / grano) * grano, floor(hash2(celda + 7.7) * 6.0 / grano) * grano);
	float largo = (1.0 + floor(hash2(celda + 1.3) * 3.0)) * grano;
	if (floor(px.y / grano) != floor(en.y / grano) || px.x < en.x || px.x >= en.x + largo) { return 0.0; }
	float t = fract(TIME / (2.2 + hash2(celda + 5.5) * 1.8) + hash2(celda + 9.9));
	return t < 0.3 ? (1.0 - abs(t - 0.15) / 0.15) : 0.0;
}

// ¿Hay rayita en el pixel 'px'? Devuelve su fuerza (0 = no).
float rayita(vec2 px) {
	vec4 fl = texture(flujo, px / tam_px);
	if (fl.a < 0.05) { return 0.0; }
	vec2 dir = normalize(fl.rg * 2.0 - 1.0);
	vec2 per = vec2(-dir.y, dir.x);
	float u = dot(px, dir);
	float v = dot(px, per);
	if (mod(v, CARRIL) >= grano) { return 0.0; }   // una linea de un pixel (gordo) por carril
	float carril = floor(v / CARRIL);
	float vel = fl.b * VEL;
	float mejor = 0.0;
	for (int dk = -1; dk <= 0; dk++) {
		float k = floor(u / TRAMO) + float(dk);
		float t = TIME / VIDA + hash2(vec2(carril, k));
		float vez = floor(t);
		float tau = fract(t);
		if (hash2(vec2(carril * 3.1 + k, vez)) < 0.45) { continue; }   // no todas a la vez
		float ini = k * TRAMO + hash2(vec2(k, carril + vez)) * TRAMO * 0.5 + tau * vel * VIDA;
		if (u >= ini && u < ini + LARGO) {
			// nace y se apaga: a pleno en el medio de su vida
			mejor = max(mejor, (1.0 - abs(tau - 0.5) * 2.0) * fl.a);
		}
	}
	return mejor;
}

varying vec2 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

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

float agua(vec2 px) {
	return campo_cubico(px / tam_px);
}

void fragment() {
	vec2 px = (floor(mundo / grano) + 0.5) * grano;
	vec4 c = COLOR;   // (en Godot 4 COLOR ya trae la baldosa: multiplicarla otra vez la oscurecia)
	if (fondo && c.a > 0.0) {
		c = vec4(color_fondo(px).rgb, 1.0);
	}
	if (agua(px) < 0.5) {
		c.a = 0.0;
	} else {
		bool borde = agua(px + vec2(grano, 0.0)) < 0.5 || agua(px - vec2(grano, 0.0)) < 0.5
			|| agua(px + vec2(0.0, grano)) < 0.5 || agua(px - vec2(0.0, grano)) < 0.5;
		// (07/12, el jefe: "la linea blanca del borde no me mola nada") sin espuma pintada.
		// LA PARED: cuantos pixeles (del dibujo) hay hasta el seco subiendo.
		float arriba = 99.0;
		for (int k = 1; k <= 8; k++) {
			if (float(k) * grano > banco) { break; }
			if (agua(px - vec2(0.0, float(k) * grano)) < 0.5) { arriba = float(k); break; }
		}
		float hondo_n = banco / grano;
		if (arriba <= hondo_n) {
			if (arriba < 1.5) {
				c = tierra3;                 // el filo de arriba, a la luz
			} else if (arriba >= hondo_n) {
				c = vec4(0.03, 0.05, 0.08, 1.0);   // la linea mojada, donde toca el agua
			} else {
				c = arriba < hondo_n * 0.5 ? tierra1 : tierra0;   // la tierra en sombra, mas oscura hacia abajo
			}
		} else if (borde) {
			c = vec4(c.rgb * 0.62, c.a);   // los lados y abajo: sombra fina
		} else {
			float r = max(rayita(px), brillo(px) * 0.9);
			if (r > 0.55) {
				c = vec4(luz_agua.rgb, c.a);
			} else if (r > 0.2) {
				c = vec4(mix(c.rgb, luz_agua.rgb, 0.5), c.a);
			}
		}
	}
	COLOR = c;
}
