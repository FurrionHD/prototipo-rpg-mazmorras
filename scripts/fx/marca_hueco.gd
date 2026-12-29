# ============================================================
#  marca_hueco.gd -- LA MARCA DE SEÑALAR EL HUECO (espada corta, 22/12/2026). La X pequeña que el gesto deja en el aire, al
#  atravesarla la estocada, se queda puesta en el enemigo: aparece de golpe (un destello blanco y grande), se encoge a su
#  tamaño y se queda latiendo, del color del estado Hueco señalado. 'alto' = a que altura del suelo va (px de pantalla).
#  (22/12, el jefe: "con la perspectiva que debe, no siempre mirando hacia mi") la X va de PIE y de cara a quien la hizo, como
#  la del aire: un brazo de lado a lado (perpendicular a 'dir', por el suelo) y el otro hacia arriba; de perfil se estrecha.
# ============================================================
extends Node2D

const COLOR := Color(0.95, 0.5, 0.3)      # el de HUECO_SENALADO (tabla_estados.gd)
const T_ENTRA := 0.16                      # de grande y blanca a su tamaño
const LADO := 11.0                         # media X, en px (22/12, el jefe: con 6 casi no se veia)
const GRUESO := 2.6
const ANCHO_MIN := 0.6                    # de perfil se veria de canto (una raya): un poco de ancho siempre
const FONDO := 0.3
const CONTORNO := Color(0.16, 0.06, 0.04)   # el borde oscuro, UNA vez y por fuera, para que se lea sobre cualquier cosa

var alto: float = 0.0
var lado_suelo := Vector2(1.0, 0.0)        # el brazo de lado a lado, ya en pantalla
var _t: float = 0.0
# (27/12, el jefe: "que desaparezca y luego le aparezca al enemigo al terminar la animacion")
var fin: float = -1.0                      # la del AIRE: a este tiempo se apaga (T_SALE) y se va
var quien: Combatant = null                # la PEGADA al enemigo: se va cuando se le acaba el Hueco señalado
const T_SALE := 0.25
const META_PEGADA := &"marca_hueco"


static func poner(padre: Node, sitio: Vector2, a: float, dir: Vector2 = Vector2.DOWN) -> Node2D:
	var n: Node2D = new()
	n.position = sitio
	n.alto = a
	var u: Vector2 = dir.normalized().orthogonal()
	# lo hondo del suelo se ve achatado desde arriba (FONDO): si no, de perfil el brazo de lado se pone de pie y sale una +
	n.lado_suelo = Vector2(signf(u.x if absf(u.x) > 0.001 else 1.0) * maxf(absf(u.x), ANCHO_MIN), u.y * FONDO)
	n.z_as_relative = false
	n.z_index = Game.Z_ENCIMA_PERSONAJES + 80
	padre.add_child(n)
	CapaPixel.meter(n, true)
	return n


# LA X SOBRE EL ENEMIGO: sale a 'tras' segundos (al acabar el gesto), cuelga de su cuerpo (le sigue) y se queda
# mientras le dure el Hueco señalado. Una por enemigo: la nueva quita la vieja.
static func pegar(cuerpo: Node2D, c: Combatant, a: float, dir: Vector2, tras: float) -> Node2D:
	var vieja = cuerpo.get_meta(META_PEGADA) if cuerpo.has_meta(META_PEGADA) else null
	if vieja is Node and is_instance_valid(vieja):
		(vieja as Node).queue_free()
	var n: Node2D = poner(cuerpo, Vector2.ZERO, a, dir)
	n._t = -tras
	n.quien = c
	cuerpo.set_meta(META_PEGADA, n)
	return n


func _process(delta: float) -> void:
	_t += delta * maxf(BarridoAire.ritmo, 0.05)
	if fin >= 0.0 and _t > fin + T_SALE:
		queue_free()
		return
	if quien != null and _t >= 0.0:
		if not is_instance_valid(quien) or not quien.is_alive() or quien.get_status(StatusEffects.Id.HUECO_SENALADO) == null:
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	if _t < 0.0:
		return
	var e: float = clampf(_t / T_ENTRA, 0.0, 1.0)
	var c := Vector2(0.0, -alto)
	var lado: float = LADO * lerpf(2.2, 1.0, ease(e, 0.4)) * (1.0 + 0.08 * sin(_t * 9.0) * e)
	var col: Color = Color.WHITE.lerp(COLOR, e)
	var sale: float = clampf((_t - fin) / T_SALE, 0.0, 1.0) if fin >= 0.0 else 0.0
	if sale > 0.0:   # la del aire se apaga encogiendo
		lado *= 1.0 - 0.6 * sale
		col.a = 1.0 - sale
		e *= 1.0 - sale
	if e < 1.0:   # el golpe al atravesarla
		BarridoAire.destello(self, c, 16.0 * (1.0 - e) + 4.0, Color(Color.WHITE, 1.0 - e), 0.4)
	for pasada in 2:   # primero el contorno (mas gordo), luego la X encima
		var g: float = GRUESO + (1.4 if pasada == 0 else 0.0)
		var l: float = lado + (1.2 if pasada == 0 else 0.0)
		for s in [-1.0, 1.0]:
			var d: Vector2 = (lado_suelo * s + Vector2(0.0, -1.0)).normalized() * l
			var n: Vector2 = d.orthogonal().normalized() * g
			draw_colored_polygon(PackedVector2Array([c - d - n * 0.4, c - n, c + d - n * 0.4, c + d + n * 0.4, c + n, c - d + n * 0.4]),
				Color(CONTORNO, 0.9 * e) if pasada == 0 else Color(col, 0.95))
