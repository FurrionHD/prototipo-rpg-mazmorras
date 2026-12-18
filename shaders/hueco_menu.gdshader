// hueco_menu.gdshader -- EL HUECO DEL FONDO DEL MENU DEL ALTAR (18/12, scripts/ui/altar/hueco_altar.gd).
// Al actualizar el estado se abre un ovalo en el fondo, alrededor del muñeco, y por el se ve el pueblo (el circulo de
// runas). El jefe: "no un circulo en el suelo, que sea con un difuminado con efecto pixel, no un difuminado real": el
// borde se deshace a ESCALONES de transparencia (anillos de 25 %), en pixeles de 'p' px.
shader_type canvas_item;

uniform vec2 tam = vec2(1280.0, 720.0);   // lo que mide el fondo (px)
uniform vec2 centro = vec2(640.0, 360.0);  // el centro del ovalo (px del fondo)
uniform vec2 radio = vec2(160.0, 220.0);   // abierto del todo
uniform float abre = 0.0;                  // 0 cerrado .. 1 abierto
uniform float p = 4.0;                     // el pixel
uniform float borde = 0.35;                // lo que ocupan los escalones (del radio)

void fragment() {
	if (abre > 0.0) {
		vec2 celda = floor(UV * tam / p);
		vec2 px = celda * p + p * 0.5;
		vec2 r = max(radio * abre, vec2(1.0));
		float d = length((px - centro) / r);
		// 0 dentro (se ve el pueblo) .. 1 fuera (fondo); en medio, los escalones
		float lleno = clamp((d - (1.0 - borde)) / borde, 0.0, 1.0);
		// (18/12, el jefe: "prefiero diferentes tipos de transparencia en vez de ese tipo") anillos a escalones de
		// transparencia en vez del tramado: 0, 25, 50, 75 y 100 %
		COLOR.a *= ceil(lleno * 4.0) / 4.0;
	}
}
