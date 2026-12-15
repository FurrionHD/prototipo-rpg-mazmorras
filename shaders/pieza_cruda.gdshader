// LA PIEZA A MEDIO HACER (anim_carpinteria.gd y anim_costura.gd, 15/12): en el color del material en bruto (madera, cuero). Cada
// golpe de rareza la tiñe de su color y al cargarse se va al blanco. El dibujo viene en grises de indice: su luz reparte los
// cuatro tonos. Nunca enseña su color de verdad: es la sorpresa.
shader_type canvas_item;

uniform vec4 tono0 : source_color = vec4(0.23, 0.14, 0.10, 1.0);
uniform vec4 tono1 : source_color = vec4(0.46, 0.30, 0.19, 1.0);
uniform vec4 tono2 : source_color = vec4(0.66, 0.46, 0.29, 1.0);
uniform vec4 tono3 : source_color = vec4(0.84, 0.65, 0.44, 1.0);
// El color de la rareza del ultimo golpe, cuanto manda sobre el material, y lo encendida que esta.
uniform vec4 tinte : source_color = vec4(1.0);
uniform float tintada : hint_range(0.0, 1.0) = 0.0;
uniform float luz : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.5) {
		discard;
	}
	float l = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 c = l < 0.16 ? tono0.rgb : (l < 0.38 ? tono1.rgb : (l < 0.62 ? tono2.rgb : tono3.rgb));
	vec3 t = l < 0.16 ? tinte.rgb * 0.3 : (l < 0.38 ? tinte.rgb * 0.62 : (l < 0.62 ? tinte.rgb : mix(tinte.rgb, vec3(1.0), 0.5)));
	c = mix(c, t, tintada * 0.8);
	COLOR = vec4(mix(c, mix(tinte.rgb, vec3(1.0), 0.75), floor(luz * 5.0) / 5.0), 1.0);
}
