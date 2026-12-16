// ============================================================
//  oscuridad.gdshader
//  La niebla de la mazmorra. Se pinta en un ColorRect a pantalla completa, por encima del mundo y
//  por debajo del HUD, y lo unico que hace es leer la mascara que calcula vision.gd (una textura
//  R8 diminuta, del tamaño del piso en subceldas) y devolver negro con la transparencia al reves.
//
//  EL DIFUMINADO SALE GRATIS. La mascara es de subceldas (16 px de mundo por texel), asi que al
//  estirarla a pantalla el filtro lineal ya interpola: el borde del corro de luz sale degradado
//  sin que haya que emborronar nada a mano. Por eso se muestrea con 'filter_linear' y no nearest,
//  que es justo lo contrario de lo que quiere el resto del juego.
//
//  Compatible con gl_compatibility (el renderer del proyecto): aqui no hay luces, ni sombras, ni
//  buffers -- una textura y una resta.
// ============================================================
shader_type canvas_item;
render_mode unshaded;

// La mascara de visibilidad. 0 = a oscuras, 1 = a plena luz.
uniform sampler2D mascara : filter_linear, repeat_disable;

// Rectangulo del MUNDO que cubre la mascara (posicion y tamaño en px). Con esto se pasa de
// coordenada de pantalla a coordenada de la mascara.
uniform vec2 mapa_origen = vec2(0.0);
uniform vec2 mapa_tam = vec2(1.0);

// La camara: donde mira y cuanto zoom tiene. Hace falta para deshacer la proyeccion.
uniform vec2 cam_centro = vec2(0.0);
uniform vec2 cam_zoom = vec2(1.0);
uniform vec2 pantalla = vec2(1280.0, 720.0);

// Cuanto se ve en lo que NO esta iluminado. 0.0 = negro absoluto.
uniform float negro : hint_range(0.0, 1.0) = 1.0;

// CUANTA de la luz de cada sitio viene de una FLOR luminiscente (misma rejilla que la mascara).
// Donde manda la flor, el velo deja de ser negro puro y pasa a ser un azul oscuro: lo que hay
// debajo se sigue viendo a medias, pero teñido. Es la diferencia entre "esta a oscuras" y "esta
// iluminado por algo azul".
uniform sampler2D tinte : filter_linear, repeat_disable;
uniform vec3 color_flor = vec3(0.20, 0.55, 0.85);
uniform float fuerza_flor : hint_range(0.0, 2.0) = 0.9;

// (16/12, playtest 0.16: "las sombras siguen cuadradas con las paredes organicas") EL CAMPO DE LA ROCA: el mismo con el que se
// dibuja su contorno (roca_suave.gd: 1 suelo, 0 roca, 0,5 el borde). La mascara va por celdas, y encima de la roca se veia la
// escalera. Sobre la roca la luz es la del SUELO QUE TIENE DELANTE y se apaga hacia dentro siguiendo la misma curva.
uniform sampler2D campo : filter_linear, repeat_disable;
uniform bool con_campo = false;
const float ROCA_LUZ = 0.36;      // hasta aqui (valor del campo) la roca se ve entera...
const float ROCA_NEGRA = 0.14;    // ...y aqui ya es negra: algo mas de una celda dentro
const float PASO = 16.0;          // px de mundo entre puntos del campo

// La niebla respira: un temblor lento en el borde para que no parezca un recorte de carton.
uniform float ruido_fuerza : hint_range(0.0, 0.5) = 0.06;


float ruido(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float ruido_suave(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = ruido(i);
	float b = ruido(i + vec2(1.0, 0.0));
	float c = ruido(i + vec2(0.0, 1.0));
	float d = ruido(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}


// En cubico (B-spline con 4 lecturas lineales, como roca_suave.gdshader): en lineal se notan los puntos de la rejilla.
float cubico(sampler2D t, vec2 uv) {
	vec2 tam = vec2(textureSize(t, 0));
	vec2 p = uv * tam - 0.5;
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 f2 = f * f;
	vec2 f3 = f2 * f;
	vec2 w0 = (1.0 - 3.0 * f + 3.0 * f2 - f3) / 6.0;
	vec2 w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0;
	vec2 w3 = f3 / 6.0;
	vec2 g0 = w0 + w1;
	vec2 g1 = 1.0 - g0;
	vec2 h0 = (i - 0.5 + w1 / g0) / tam;
	vec2 h1 = (i + 1.5 + w3 / g1) / tam;
	return g0.y * (g0.x * texture(t, h0).r + g1.x * texture(t, vec2(h1.x, h0.y)).r)
		+ g1.y * (g0.x * texture(t, vec2(h0.x, h1.y)).r + g1.x * texture(t, h1).r);
}


// x = la luz, y = la de las flores, en ese punto del piso.
vec2 luces(vec2 uv) {
	vec2 aqui = vec2(cubico(mascara, uv), cubico(tinte, uv));
	if (!con_campo) {
		return aqui;
	}
	float f = cubico(campo, uv);
	float roca = 1.0 - smoothstep(0.5, 0.66, f);
	if (roca <= 0.0) {
		return aqui;
	}
	vec2 d = vec2(PASO) / mapa_tam;
	vec2 g = vec2(texture(campo, uv + vec2(d.x, 0.0)).r - texture(campo, uv - vec2(d.x, 0.0)).r,
		texture(campo, uv + vec2(0.0, d.y)).r - texture(campo, uv - vec2(0.0, d.y)).r);
	float l = length(g);
	if (l < 0.002) {
		return aqui * smoothstep(ROCA_NEGRA, ROCA_LUZ, f);
	}
	g = g / l * d;   // hacia el suelo, un punto del campo
	vec2 a = uv + g * 1.5;
	vec2 b = uv + g * 2.75;
	vec2 delante = max(vec2(cubico(mascara, a), cubico(tinte, a)), vec2(cubico(mascara, b), cubico(tinte, b)));
	return mix(aqui, delante, roca) * smoothstep(ROCA_NEGRA, ROCA_LUZ, f);
}


void fragment() {
	// pantalla -> mundo. SCREEN_UV va de 0 a 1; el centro de la pantalla es cam_centro.
	vec2 mundo = cam_centro + (SCREEN_UV - vec2(0.5)) * pantalla / cam_zoom;
	// mundo -> uv de la mascara
	vec2 uv = (mundo - mapa_origen) / mapa_tam;

	float luz = 0.0;
	float flor = 0.0;
	// Fuera del piso no hay nada que enseñar: se queda negro.
	if (uv.x >= 0.0 && uv.y >= 0.0 && uv.x <= 1.0 && uv.y <= 1.0) {
		vec2 ll = luces(uv);
		luz = ll.x;
		flor = ll.y;
	}

	// El temblor solo muerde en el BORDE (donde luz esta a medias), no en el corro iluminado ni
	// en la oscuridad de dentro: si no, el suelo bien iluminado parpadearia.
	float borde = luz * (1.0 - luz) * 4.0;
	luz += (ruido_suave(mundo * 0.05 + vec2(TIME * 0.25, TIME * -0.19)) - 0.5)
		* ruido_fuerza * borde;

	// El velo: negro donde no llega nada, azul donde lo que llega es de una flor. La ALFA no la
	// toca el tinte, asi que bajo el farolillo (luz 1, alfa 0) no hay tinte que valga: se comporta
	// exactamente igual que antes.
	vec3 velo = color_flor * (flor * fuerza_flor);
	COLOR = vec4(velo, clamp((1.0 - luz) * negro, 0.0, 1.0));
}
