// EL NUMERO DEL DAÑO DE VACIO (13/12, el jefe: "el daño de vacio no puede ser morado, tenemos que darle algo especial"). Al reves
// que los demas: el relleno es NEGRO, como el vacio de la grieta, con estrellitas que parpadean, y el contorno (font_outline_color)
// es el violeta azulado del Vacio. En pixel: estrellas de 1 pixel de la rejilla.
shader_type canvas_item;

uniform float px = 2.0;
uniform vec3 fondo = vec3(0.04, 0.015, 0.09);
uniform vec3 estrella = vec3(0.62, 0.72, 1.0);

float azar(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

varying vec2 sitio;   // la rejilla va pegada al numero: sube con el y no depende del tamaño de la ventana

void vertex() {
	sitio = VERTEX;
}

void fragment() {
	float lum = max(COLOR.r, max(COLOR.g, COLOR.b));
	vec2 g = floor(sitio / px);
	vec3 c = fondo;
	float r = azar(g);
	if (r > 0.9) {   // una de cada diez celdas puede ser estrella; cada una parpadea a su ritmo
		float tw = sin(TIME * (3.0 + r * 9.0) + r * 40.0);
		if (tw > 0.4) {
			c = estrella;
		}
	}
	// solo el relleno (lo blanco); el contorno viene ya en su color
	float relleno = step(0.92, min(COLOR.r, min(COLOR.g, COLOR.b)));
	COLOR.rgb = mix(COLOR.rgb, c, relleno * step(0.45, lum));
}
