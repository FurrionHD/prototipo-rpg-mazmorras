# ============================================================
#  anim_forja.gd  --  LA HERRERIA (ver anim_crear.gd y anim_rareza.gd): la pieza al rojo sobre el yunque, TRES martillazos de
#  siempre y uno mas por cada rareza. (Hubo un temple con agua: la tapaba y el jefe lo quito.)
# ============================================================
extends "res://scripts/ui/taller/anim_rareza.gd"

const SHADER_CANDENTE: Shader = preload("res://shaders/forja_candente.gdshader")
const YUNQUE: Texture2D = preload("res://assets/sprites/taller/yunque.png")
const MARTILLO: Texture2D = preload("res://assets/sprites/taller/martillo.png")

const MESA := 6                      # fila del yunque donde se apoya la pieza
const PIVOTE := Vector2(62, 12)      # por donde se agarra el martillo
const CARA := Vector2(9, 24)         # la cara que golpea
const FUEGO := [Color(1.0, 0.97, 0.8), Color(1.0, 0.8, 0.3), Color(0.98, 0.5, 0.12), Color(0.65, 0.16, 0.08)]


func _preparar() -> void:
	_destello_base = true
	_poner_golpes([0.50, 0.95, 1.45], [16, 20, 34])


func _tonos_base() -> Array:
	return FUEGO


func _material_crudo() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_CANDENTE
	return m


# Cada martillazo la calienta de golpe y luego se apaga un poco.
func _poner_luz(m: ShaderMaterial, d: float, _e: int, g: float) -> void:
	m.set_shader_parameter("calor", maxf(maxf(0.62, 1.0 - d * 1.3), lerpf(0.62, 1.25, g)))


func _sonar_golpe(_e: int) -> void:
	Sonido.menus.pedir("taller_forjar")


func _yunque_en() -> Vector2:   # esquina de arriba a la izquierda
	return Vector2(_centro().x - 50, _centro().y + 4)


func _sitio() -> Vector2:
	return _yunque_en() + Vector2(52, MESA - (3 if _tumbada else 13))


func _toca(_i: int) -> Vector2:   # lo de arriba de la pieza
	return _sitio() + Vector2(2, -2 if _tumbada else -11)


func _dibujar_mesa(tinte: Color) -> void:
	_dibujar_halo(tinte.a)
	_lienzo.draw_texture(YUNQUE, _yunque_en() + _temblor(), _tinte_mesa(tinte))


func _dibujar_trabajo() -> void:
	_dibujar_resplandor()
	_dibujar_golpeador(MARTILLO, PIVOTE, CARA, 0.0)
	_dibujar_chispas()
	_dibujar_brillos()
	_dibujar_carga()
