// EL NUMERO DEL DAÑO VERDADERO (13/12, el jefe: "por separado y de color arcoiris con brillos metalicos", "en pixel art"). Va en
// el material del Label del numero (numeros_fx.gd): el relleno (blanco) pasa a un ARCOIRIS EN PIXEL (siete colores por bloques,
// sin degradados) que corre de lado, con el brillo del metal por escalones (franja clara arriba, oscura abajo) y un destello
// blanco duro que lo cruza en diagonal. El contorno negro se queda como esta.
shader_type canvas_item;

uniform float px = 2.0;          // el tamaño del pixel del dibujo
uniform float vel = 0.8;         // bloques por segundo que corre el arcoiris (13/12, el jefe: "que no se mueva tan rapido")
uniform float bloque = 3.0;      // pixeles de cada color
uniform float brillo_cada = 1.6; // segundos entre destellos
uniform float color = 0.4;       // cuanto arcoiris (13/12, el jefe: "colores mas apagados, solo un poco de efecto arcoiris")

const vec3 COL[7] = vec3[7](vec3(1.0, 0.25, 0.3), vec3(1.0, 0.6, 0.15), vec3(1.0, 0.92, 0.25), vec3(0.35, 0.95, 0.35),
	vec3(0.25, 0.85, 1.0), vec3(0.35, 0.45, 1.0), vec3(0.8, 0.4, 1.0));

varying vec2 sitio;   // la rejilla va pegada al numero: sube con el y no depende del tamaño de la ventana

void vertex() {
	sitio = VERTEX;
}

void fragment() {
	float lum = max(COLOR.r, max(COLOR.g, COLOR.b));
	vec2 g = floor(sitio / px);              // la rejilla del pixel art
	int i = int(mod(floor((g.x + g.y) / bloque - TIME * vel), 7.0));
	vec3 c = mix(vec3(0.82, 0.82, 0.86), COL[i], color);   // plata con un toque de cada color
	// el metal, por escalones: cada 6 pixeles una fila clara arriba y una oscura abajo
	float fila = mod(g.y, 6.0);
	c *= fila < 1.0 ? 1.35 : (fila > 4.0 ? 0.62 : 1.0);
	// el destello: una diagonal de 2 pixeles en blanco que pasa cada tanto
	float d = mod(g.x - g.y * 0.5 - floor(TIME / brillo_cada * 60.0) * 1.0, 90.0);
	if (d < 2.0) {
		c = vec3(1.0);
	}
	COLOR.rgb = mix(COLOR.rgb, min(c, vec3(1.0)), step(0.45, lum));
}
