// LA PIEZA EN EL YUNQUE (anim_forja.gd, 15/12): al rojo mientras se forja y negra al templarla. El dibujo viene en grises de
// indice, asi que su luz reparte los tonos del fuego. Nunca enseña su color: eso es la sorpresa.
shader_type canvas_item;

uniform float calor : hint_range(0.0, 1.0) = 1.0;
// El color de la rareza del ultimo martillazo, y cuanto manda sobre el fuego.
uniform vec4 tinte : source_color = vec4(1.0);
uniform float tintada : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.5) {
		discard;
	}
	float l = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 frio = vec3(0.09, 0.09, 0.13);
	vec3 rojo = vec3(0.45, 0.07, 0.04);
	vec3 naranja = vec3(0.92, 0.33, 0.07);
	vec3 amarillo = vec3(1.0, 0.75, 0.28);
	vec3 blanco = vec3(1.0, 0.96, 0.78);
	rojo = mix(rojo, tinte.rgb * 0.35, tintada);
	naranja = mix(naranja, tinte.rgb * 0.8, tintada);
	amarillo = mix(amarillo, mix(tinte.rgb, vec3(1.0), 0.3), tintada);
	blanco = mix(blanco, mix(tinte.rgb, vec3(1.0), 0.8), tintada);
	// por ESCALONES, como todo el pixel
	float q = floor((l * 0.8 + calor * 0.75 - 0.25) * 6.0) / 6.0;
	vec3 c = q < 0.17 ? rojo : (q < 0.5 ? naranja : (q < 0.83 ? amarillo : blanco));
	COLOR = vec4(mix(frio, c, floor(smoothstep(0.0, 0.5, calor) * 4.0) / 4.0), 1.0);
}
