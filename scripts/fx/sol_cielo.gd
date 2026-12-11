# ============================================================
#  EL SOL DEL CIELO DEL ESTALLIDO SOLAR (11/12; memoria arboles-magia-estallido-solar): el SEGUNDO AMANECER (el sol que se
#  queda en el cielo, del tamaño de la luna del Cazador lunar) y el ECLIPSE con la LUNA DE MEDIODIA (nuestra luna, siempre
#  llena: la del Cazador, assets/sprites/efectos/acechador/luna_llena_a.png) que se le pone delante.
#  Versiones para el visto bueno (tools/lamina_sol_eclipse):
#   SOL      1 RAYOS     disco con rayos de pixel que giran despacio y laten
#            2 CORONA    disco con lenguas de fuego alrededor que bailan
#            3 ANILLOS   disco con anillos finos de luz que salen hacia fuera
#   ECLIPSE  1 ANILLO DE FUEGO  la luna lo tapa y queda un disco negro con un anillo dorado y rayos de oro y morado
#            2 DIAMANTE         disco negro con un anillo blanco fino y un destello en un borde (el anillo de diamante)
#            3 SOL NEGRO        disco morado oscuro con lenguas de oro y morado alternas, y el halo azul de la luna
#  eclipse(k): 0 = sin luna; 0..1 = la luna entrando y tapandolo; 1 = eclipse total.
#  Pixel (CapaPixel grueso), tonos MACIZOS.
# Sin class_name: se usa por preload.
# ============================================================
extends Node2D

const R := 18.0   # (como el disco de la luna del Cazador: se tapan del todo)
const ORO := Color(1.0, 0.78, 0.2)
const AMBAR := Color(0.95, 0.5, 0.1)
const CLARO := Color(1.0, 0.95, 0.6)
const BLANCO := Color(1.0, 1.0, 0.96)
const NEGRO := Color(0.06, 0.04, 0.1)
const MORADO := Color(0.55, 0.25, 0.8)
const MORADO_OSC := Color(0.22, 0.1, 0.35)
const LUNA_HOJA := "res://assets/sprites/efectos/acechador/luna_llena_a.png"
const LUNA_FOTOS := 16
# (11/12, el jefe: "la luna queda un poco mas arriba, no se tapan bien") el disco de la luna NO esta en el centro de su
# foto (66x64, recortada al hornear): esta en (30,26), 3 a la izquierda y 6 arriba del centro (33,32). Medido en la hoja.
const LUNA_CENTRO := Vector2(-3, -6)
const AZUL_LUNA := Color(0.62, 0.72, 1.0)

var version: int = 1
var version_eclipse: int = 1
var k_eclipse: float = 0.0
var _t: float = 0.0
var _luna: Sprite2D
# (11/12) EL SOL ELEGIDO (la 2 CORONA, con el estilo de la luna): una tira de fotos (por ahora la provisional de la lamina,
# tools/sprites_sdf/sol_estallido_pixel.py --tira); con ella el sol es un Sprite2D hermano (fuera de la capa de pixel, como
# la luna) y _draw solo pinta el eclipse total.
var tira_sol: String = ""
var solo_luna: bool = false   # (11/12) la Luna de mediodia SOLA (el sol ya se fue): solo la luna llena, en su sitio
var _sol_spr: Sprite2D
var tira_eclipse: String = ""   # el eclipse total con el estilo de la luna (tira provisional: sol_estallido_pixel --tiras-eclipse)
var _ecl_spr: Sprite2D
# (11/12, el jefe) EL NACIMIENTO: con el Segundo amanecer primero sale el Estallido de siempre; cuando acaba se COMPRIME en
# este sol (un anillo que se cierra sobre el sitio y el sol que aparece grande y se aprieta) y SUBE a su sitio del cielo.
# nacer(desde, espera): 'desde' = el sitio del estallido (relativo a este nodo); 'espera' = lo que tarda el Estallido.
const T_APRIETA_SOL := 0.3
const T_SUBE := 0.6
var _nace_desde := Vector2.ZERO
var _nace_espera: float = -1.0   # < 0: no nace (ya esta en su sitio)
const SOL_FOTOS := 16
const SOL_CENTRO := Vector2(0, -4)   # el centro del disco en la foto (48,44) frente al centro de la foto (48,48)


static func crear(padre: Node, sitio: Vector2, version_: int = 1, version_eclipse_: int = 1) -> Node2D:
	var s = load("res://scripts/fx/sol_cielo.gd").new()
	s.version = version_
	s.version_eclipse = version_eclipse_
	s.position = sitio
	s.z_as_relative = false
	s.z_index = Game.Z_ENCIMA_PERSONAJES + 80
	padre.add_child(s)
	CapaPixel.meter(s, true)
	return s


func eclipse(k: float) -> void:
	k_eclipse = clampf(k, 0.0, 1.0)


func _process(delta: float) -> void:
	_t += delta
	_mover_sol()
	_mover_eclipse()
	_mover_luna()
	queue_redraw()


# LA LUNA: LA DE VERDAD, la llena del Cazador (luna_llena_a.png, 16 fotos). Va FUERA de la capa de pixel, como hermana del
# sol (dentro de CapaPixel su textura salia como un cuadrado blanco): entra desde la derecha y abajo, se pone justo delante
# y al taparlo se oscurece (en un eclipse la luna se ve negra delante del sol); tapado del todo la esconde y el disco del
# eclipse lo pinta _draw.
func nacer(desde: Vector2, espera: float) -> void:
	_nace_desde = desde
	_nace_espera = maxf(espera, 0.0)


# (11/12) DETRAS DE LA LUNA del Cazador lunar: el sol se va a su lado (asomando) y por debajo de ella, este donde este
# el ataque. Los dibujos (hermanos) pasan a ir relativos al padre, un escalon por debajo de la luna.
func detras_de(luna: Node2D) -> void:
	position = luna.position + Vector2(9, -6)
	_detras = luna


var _detras: Node2D = null


# 0 = en el suelo apretandose; 1 = en su sitio. -1 = aun no ha salido.
func _nace_k() -> float:
	if _nace_espera < 0.0:
		return 1.0
	var tn: float = _t - _nace_espera
	if tn < 0.0:
		return -1.0
	return clampf(tn / (T_APRIETA_SOL + T_SUBE), 0.0, 1.0)


func _colocar_dibujo(spr: Sprite2D) -> void:
	var tn: float = _t - _nace_espera
	var pos: Vector2 = global_position
	var esc: float = 1.0
	if _nace_espera >= 0.0 and tn < T_APRIETA_SOL + T_SUBE:
		var suelo: Vector2 = global_position + _nace_desde
		if tn < T_APRIETA_SOL:
			pos = suelo
			esc = lerpf(2.2, 1.0, tn / T_APRIETA_SOL)   # el estallido se aprieta hasta ser el sol
		else:
			var u: float = (tn - T_APRIETA_SOL) / T_SUBE
			pos = suelo.lerp(global_position, u * u * (3.0 - 2.0 * u))
	spr.global_position = pos - SOL_CENTRO * esc
	spr.scale = Vector2.ONE * esc
	if _detras != null and is_instance_valid(_detras):
		spr.z_as_relative = _detras.z_as_relative
		spr.z_index = _detras.z_index - 1


func _mover_sol() -> void:
	if tira_sol == "":
		return
	if _sol_spr == null or not is_instance_valid(_sol_spr):
		_sol_spr = Sprite2D.new()
		_sol_spr.texture = _textura(tira_sol)
		_sol_spr.hframes = SOL_FOTOS
		_sol_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sol_spr.z_as_relative = false
		_sol_spr.z_index = z_index
		CapaPixel.padre_real(self).add_child(_sol_spr)
	_colocar_dibujo(_sol_spr)
	_sol_spr.frame = int(_t * 10.0) % SOL_FOTOS
	_sol_spr.visible = k_eclipse < 0.999 and not solo_luna and _nace_k() >= 0.0


func _mover_eclipse() -> void:
	if tira_eclipse == "":
		return
	if _ecl_spr == null or not is_instance_valid(_ecl_spr):
		_ecl_spr = Sprite2D.new()
		_ecl_spr.texture = _textura(tira_eclipse)
		_ecl_spr.hframes = SOL_FOTOS
		_ecl_spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_ecl_spr.z_as_relative = false
		_ecl_spr.z_index = z_index + 2
		CapaPixel.padre_real(self).add_child(_ecl_spr)
	_colocar_dibujo(_ecl_spr)
	_ecl_spr.frame = int(_t * 10.0) % SOL_FOTOS
	_ecl_spr.visible = k_eclipse >= 0.999


func _mover_luna() -> void:
	if (k_eclipse <= 0.0 and not solo_luna) or not is_inside_tree():
		if _luna != null and is_instance_valid(_luna):
			_luna.visible = false
		return
	if _luna == null or not is_instance_valid(_luna):
		_luna = Sprite2D.new()
		_luna.texture = load(LUNA_HOJA)
		_luna.hframes = LUNA_FOTOS
		_luna.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_luna.z_as_relative = false
		_luna.z_index = z_index + 2
		CapaPixel.padre_real(self).add_child(_luna)
	var entra: float = clampf(k_eclipse / 0.8, 0.0, 1.0)
	var tapa: float = clampf((k_eclipse - 0.55) / 0.45, 0.0, 1.0)
	_luna.global_position = global_position - LUNA_CENTRO + Vector2(46, 18) * (1.0 - entra * entra * (3.0 - 2.0 * entra))
	_luna.frame = int(_t * 10.0) % LUNA_FOTOS
	_luna.modulate = Color(1, 1, 1).lerp(Color(0.12, 0.1, 0.2), tapa)
	_luna.visible = k_eclipse < 0.999
	if solo_luna:
		_luna.global_position = global_position - LUNA_CENTRO
		_luna.modulate = Color.WHITE
		_luna.visible = true


func _exit_tree() -> void:
	for n in [_luna, _sol_spr, _ecl_spr]:
		if n != null and is_instance_valid(n):
			n.queue_free()


func _draw() -> void:
	# El anillo que se cierra sobre el sitio del estallido mientras se aprieta en el sol.
	if _nace_espera >= 0.0:
		var tn: float = _t - _nace_espera
		if tn >= 0.0 and tn < T_APRIETA_SOL:
			var k: float = tn / T_APRIETA_SOL
			draw_arc(_nace_desde, lerpf(46.0, 8.0, k), 0.0, TAU, 40, ORO, 3.0 * (1.0 - k) + 1.0)
			draw_arc(_nace_desde, lerpf(30.0, 4.0, k), 0.0, TAU, 32, CLARO, 1.5)
	if solo_luna:
		return
	var total: float = clampf((k_eclipse - 0.8) / 0.2, 0.0, 1.0)
	if total >= 0.999:
		if tira_eclipse == "":
			_eclipse()
		return
	if tira_sol == "":
		_sol(1.0 - total)


func _sol(k: float) -> void:
	var late: float = 1.0 + 0.08 * sin(_t * 5.0)
	match version:
		1:
			for i in 8:
				var a: float = _t * 0.6 + TAU * i / 8.0
				var largo: float = (6.0 if i % 2 == 0 else 4.0) * late
				var d := Vector2.from_angle(a)
				draw_line(d * (R + 1.0), d * (R + 1.0 + largo), AMBAR, 3.0)
				draw_line(d * (R + 1.0), d * (R + largo * 0.6), ORO, 1.5)
		2:
			var r := RandomNumberGenerator.new()
			for i in 12:
				r.seed = i * 31 + int(_t / 0.12)
				var a: float = TAU * i / 12.0 + _t * 0.3
				var d := Vector2.from_angle(a)
				var largo: float = r.randf_range(3.0, 7.0)
				var nor: Vector2 = d.orthogonal()
				draw_colored_polygon(PackedVector2Array([d * R + nor * 2.2, d * (R + largo), d * R - nor * 2.2]), AMBAR if i % 2 else ORO)
		3:
			for j in 2:
				var f: float = fmod(_t * 0.7 + j * 0.5, 1.0)
				var rr: float = R + 3.0 + f * 12.0
				if f < 0.85:
					draw_arc(Vector2.ZERO, rr, 0.0, TAU, 32, CLARO if f < 0.4 else ORO, 1.6 * (1.0 - f) + 0.6)
	draw_circle(Vector2.ZERO, R * late, AMBAR)
	draw_circle(Vector2.ZERO, (R - 2.0) * late, ORO)
	draw_circle(Vector2(-2, -2), (R - 5.0) * late, CLARO)
	draw_circle(Vector2(-3, -3), 1.8, BLANCO)


# El eclipse total: la luna delante del sol.
func _eclipse() -> void:
	match version_eclipse:
		1:
			for i in 10:
				var a: float = TAU * i / 10.0 + _t * 0.4
				var d := Vector2.from_angle(a)
				var largo: float = 5.0 + 3.0 * sin(_t * 4.0 + i)
				draw_line(d * (R + 1.0), d * (R + 1.0 + largo), ORO if i % 2 == 0 else MORADO, 2.5)
			draw_circle(Vector2.ZERO, R + 2.0, AMBAR)
			draw_circle(Vector2.ZERO, R + 0.6, ORO)
			draw_circle(Vector2.ZERO, R - 0.6, NEGRO)
		2:
			draw_arc(Vector2.ZERO, R + 1.0, 0.0, TAU, 40, BLANCO, 1.4)
			draw_circle(Vector2.ZERO, R, NEGRO)
			var brillo: float = 0.6 + 0.4 * sin(_t * 6.0)
			var p := Vector2.from_angle(-0.8) * (R + 1.0)
			draw_circle(p, 2.5 * brillo + 1.0, BLANCO)
			for d in [Vector2.RIGHT, Vector2.UP, Vector2.LEFT, Vector2.DOWN]:
				draw_line(p, p + d * (5.0 * brillo + 2.0), BLANCO, 1.2)
		3:
			draw_circle(Vector2.ZERO, R + 9.0, Color(AZUL_LUNA, 0.25))
			var r := RandomNumberGenerator.new()
			for i in 14:
				r.seed = i * 17 + int(_t / 0.12)
				var a: float = TAU * i / 14.0 - _t * 0.3
				var d := Vector2.from_angle(a)
				var nor: Vector2 = d.orthogonal()
				var largo: float = r.randf_range(4.0, 8.0)
				draw_colored_polygon(PackedVector2Array([d * R + nor * 2.0, d * (R + largo), d * R - nor * 2.0]), ORO if i % 2 else MORADO)
			draw_circle(Vector2.ZERO, R, MORADO_OSC)
			draw_circle(Vector2.ZERO, R - 3.0, NEGRO)


# La tira: la horneada del juego (res://, assets/sprites/efectos/estallido_solar) o una provisional de la lamina (ruta suelta).
static func _textura(ruta: String) -> Texture2D:
	if ruta.begins_with("res://"):
		return load(ruta)
	return ImageTexture.create_from_image(Image.load_from_file(ruta))
