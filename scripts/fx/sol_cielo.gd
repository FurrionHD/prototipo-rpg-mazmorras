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
# (11/12, el jefe: "no se ve bien como se convierte en el sol, tiene que apreciarse con detalle") EL NACIMIENTO POR FASES:
# la luz del estallido se JUNTA en espiral en el centro, el sol NACE de un destello (crece de mas y se asienta), se queda
# QUIETO latiendo en el suelo un momento y SUBE al cielo dejando una estela.
const T_JUNTA := 0.6
const T_NACE := 0.45
const T_QUIETO := 0.35
const T_SUBE := 0.9
const T_NACER_TODO := T_JUNTA + T_NACE + T_QUIETO + T_SUBE
# (11/12, el jefe: "la luna tiene que salir desde el personaje y viajar hacia el sol") LA LUNA VIAJA: sale pequeña de la
# mano de quien la lanza, vuela en arco hasta el sol creciendo y, si hay sol, lo va tapando hasta el eclipse.
const T_LUNA_VUELA := 1.3
const T_LUNA_TAPA := 1.4
var _luna_desde := Vector2.ZERO
var _luna_t0: float = -1.0
var _luna_con_sol: bool = false
var _luna_fin: float = -10.0   # cuando acabo de taparlo (el fogonazo del eclipse)
var hoja_luna: String = LUNA_HOJA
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
	_llevar_luna()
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
	return clampf(tn / T_NACER_TODO, 0.0, 1.0)


# La luna sale de 'desde' (coordenadas del padre: la mano de quien la lanza) y viaja hasta su sitio.
func salir_luna(desde: Vector2, con_sol: bool) -> void:
	_luna_desde = get_parent().to_global(desde) if get_parent() is Node2D else desde
	_luna_t0 = _t
	_luna_con_sol = con_sol


# Mientras la luna vuela y tapa, el eclipse lo lleva ella (manda sobre eclipse()).
func _llevar_luna() -> void:
	if _luna_t0 < 0.0:
		return
	var tl: float = _t - _luna_t0
	if tl >= T_LUNA_VUELA + T_LUNA_TAPA:
		_luna_t0 = -1.0
		k_eclipse = 1.0 if _luna_con_sol else 0.0
		if _luna_con_sol:
			_luna_fin = _t
		return
	k_eclipse = _luna_avance().y if _luna_con_sol else 0.0


# (11/12, el jefe: "se frena muy de golpe") UN SOLO MOVIMIENTO de la mano hasta tapar el sol: arranca lento, va rapido y
# frena POCO A POCO durante todo el solapado (sin pararse al llegar a su lado). x = cuanto lleva del vuelo, y = del tapado.
func _luna_avance() -> Vector2:
	var t: float = clampf((_t - _luna_t0) / (T_LUNA_VUELA + T_LUNA_TAPA), 0.0, 1.0)
	var f: float = 1.0 - pow(1.0 - pow(t, 1.6), 3.0)
	if not _luna_con_sol:
		return Vector2(f, 0.0)
	var d: float = _luna_rel_en(f).length()
	return Vector2(clampf(f / 0.75, 0.0, 1.0), clampf(1.0 - d / (2.0 * R + 4.0), 0.0, 1.0))


# (11/12, el jefe: "hace un pequeño movimiento" con escalon) UNA SOLA CURVA, sin subir y bajar: una curva suave de la mano
# al centro del sol que entra por su lado (la tangente final va hacia el sol), un poco por encima de la recta.
func _luna_rel_en(f: float) -> Vector2:
	var p0: Vector2 = _luna_desde - global_position
	var p1: Vector2 = (_luna_llega() - global_position) + Vector2(0, -10.0)
	return p0.lerp(p1, f).lerp(p1.lerp(Vector2.ZERO, f), f)


func _colocar_dibujo(spr: Sprite2D) -> void:
	var tn: float = _t - _nace_espera
	var pos: Vector2 = global_position
	var esc: float = 1.0
	if _nace_espera >= 0.0 and tn < T_NACER_TODO:
		var suelo: Vector2 = global_position + _nace_desde
		pos = suelo
		if tn < T_JUNTA:
			esc = 0.0
		elif tn < T_JUNTA + T_NACE:
			var u: float = (tn - T_JUNTA) / T_NACE   # crece de mas (1,35) y se asienta
			esc = 1.35 * sin(u * PI * 0.5) if u < 0.6 else lerpf(1.35 * sin(0.3 * PI), 1.0, (u - 0.6) / 0.4)
		elif tn < T_JUNTA + T_NACE + T_QUIETO:
			esc = 1.0 + 0.06 * sin((tn - T_JUNTA - T_NACE) * 18.0)   # late en el suelo
		else:
			var u: float = (tn - T_JUNTA - T_NACE - T_QUIETO) / T_SUBE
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
	_sol_spr.visible = k_eclipse < 0.999 and not solo_luna and _nace_k() >= 0.0 and _sol_spr.scale.x > 0.01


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
	if (k_eclipse <= 0.0 and not solo_luna and _luna_t0 < 0.0) or not is_inside_tree():
		if _luna != null and is_instance_valid(_luna):
			_luna.visible = false
		return
	if _luna == null or not is_instance_valid(_luna):
		_luna = Sprite2D.new()
		_luna.texture = _textura(hoja_luna)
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
	_luna.scale = Vector2.ONE
	if _luna_t0 >= 0.0:   # vuela desde la mano: pequeña, en arco, creciendo
		var su: float = _luna_avance().x
		var esc: float = lerpf(0.3, 1.0, su)
		var centro: Vector2 = _luna_desde.lerp(_luna_llega(), su) + Vector2(0, -12.0 * sin(PI * su))   # arco bajo
		if _luna_con_sol:   # (el jefe: el efecto es MIENTRAS se solapan) llega a su lado y se desliza encima del sol
			centro = global_position + _luna_rel()
		_luna.scale = Vector2.ONE * esc
		_luna.global_position = centro - LUNA_CENTRO * esc
		_luna.modulate = Color(1, 1, 1).lerp(Color(0.12, 0.1, 0.2), clampf((k_eclipse - 0.3) / 0.7, 0.0, 1.0))
		_luna.visible = k_eclipse < 0.999


func _exit_tree() -> void:
	for n in [_luna, _sol_spr, _ecl_spr]:
		if n != null and is_instance_valid(n):
			n.queue_free()


func _draw() -> void:
	if _nace_espera >= 0.0:
		_dibujar_nacer(_t - _nace_espera)
	_dibujar_junta()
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


# EL NACIMIENTO (en la capa de pixel): JUNTA = 16 chispas en espiral hacia el centro con su cola, un anillo que se cierra y
# el nucleo que crece; NACE = destello blanco que se abre y se apaga; SUBE = estela de chispas bajo el sol.
func _dibujar_nacer(tn: float) -> void:
	if tn < 0.0 or tn >= T_NACER_TODO:
		return
	var c: Vector2 = _nace_desde
	if tn < T_JUNTA:
		var k: float = tn / T_JUNTA
		for i in 16:
			var fase: float = TAU * i / 16.0
			for cola in 4:
				var kk: float = clampf(k - cola * 0.035, 0.0, 1.0)
				var r: float = lerpf(58.0, 2.0, kk * kk)
				var ang: float = fase + kk * 2.4
				var col: Color = (CLARO if i % 2 == 0 else ORO)
				col.a = 1.0 - cola * 0.25
				var lado: float = 3.0 - cola * 0.6
				draw_rect(Rect2(c + Vector2(cos(ang), sin(ang) * 0.55) * r - Vector2.ONE * lado * 0.5, Vector2.ONE * lado), col)
		draw_arc(c, lerpf(50.0, 6.0, k), 0.0, TAU, 40, ORO, 3.0 * (1.0 - k) + 1.0)
		draw_circle(c, 2.0 + 10.0 * k * k, Color(CLARO, 0.5 + 0.5 * k))
		draw_circle(c, 1.0 + 5.0 * k * k, BLANCO)
		return
	tn -= T_JUNTA
	if tn < T_NACE:
		var u: float = tn / T_NACE
		draw_circle(c, lerpf(10.0, 44.0, u), Color(BLANCO, 0.9 * (1.0 - u)))
		draw_arc(c, lerpf(14.0, 60.0, u), 0.0, TAU, 40, Color(CLARO, 1.0 - u), 2.0)
		for i in 8:
			var ang: float = TAU * i / 8.0 + 0.2
			draw_line(c + Vector2.from_angle(ang) * lerpf(12.0, 30.0, u), c + Vector2.from_angle(ang) * lerpf(20.0, 58.0, u),
				Color(ORO, 1.0 - u), 2.0)
		return
	tn -= T_NACE + T_QUIETO
	if tn < 0.0:
		return
	var u: float = tn / T_SUBE
	var su: float = u * u * (3.0 - 2.0 * u)
	var arriba: Vector2 = c.lerp(Vector2.ZERO, su)
	for i in 10:
		var kk: float = float(i) / 10.0
		var p: Vector2 = c.lerp(arriba, kk) + Vector2(sin(_t * 9.0 + i * 1.7) * 3.0, 0)
		var col: Color = CLARO if i % 2 == 0 else ORO
		col.a = (1.0 - u) * kk
		draw_rect(Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3)), col)


# (11/12) AL JUNTARSE CON EL SOL: mientras la luna lo tapa, anillos de oro y de luna se cierran sobre el sol y chispas de
# los dos colores giran alrededor, cada vez mas cerca; al taparlo del todo, FOGONAZO: un doble anillo (oro y luna) que se
# abre y rayos cortos.
const T_FOGONAZO := 0.55


# Donde para la luna al volar: con sol, PEGADA a su lado (por donde viene); sin sol, en su sitio.
func _luna_llega() -> Vector2:
	if not _luna_con_sol:
		return global_position
	return global_position - (global_position - _luna_desde).normalized() * (2.0 * R + 4.0)


# El centro de la luna respecto al sol: vuela hasta su lado y luego SE DESLIZA encima (lento-rapido-lento).
func _luna_rel() -> Vector2:
	var t: float = clampf((_t - _luna_t0) / (T_LUNA_VUELA + T_LUNA_TAPA), 0.0, 1.0)
	return _luna_rel_en(1.0 - pow(1.0 - pow(t, 1.6), 3.0))


# MIENTRAS SE SOLAPAN: el filo del sol que queda sin tapar arde (un arco de oro que adelgaza), en los dos puntos donde se
# cortan los discos nacen perlas de luz que chisporrotean y saltan chispas, y unos rayos cortos salen del filo.
func _dibujar_junta() -> void:
	if _luna_t0 >= 0.0 and _luna_con_sol and k_eclipse > 0.0:
		var m: Vector2 = _luna_rel()
		var d: float = m.length()
		if d < 2.0 * R and d > 0.01:
			var phi: float = m.angle()
			var alfa: float = acos(clampf(d / (2.0 * R), 0.0, 1.0))
			var queda: float = d / (2.0 * R)   # 1 = recien se tocan, 0 = tapado
			# el filo que queda sin tapar
			draw_arc(Vector2.ZERO, R + 1.0, phi + alfa, phi + TAU - alfa, 36, Color(CLARO, 0.9), 1.0 + 3.0 * queda)
			draw_arc(Vector2.ZERO, R + 4.0, phi + alfa, phi + TAU - alfa, 36, Color(ORO, 0.45 * (1.0 - queda) + 0.2), 3.0)
			for i in 7:
				var ang: float = phi + PI + (i - 3) * (PI - alfa) / 3.5
				var largo: float = (6.0 + 10.0 * (1.0 - queda)) * (0.7 + 0.3 * sin(_t * 11.0 + i * 2.0))
				var a2: Vector2 = Vector2.from_angle(ang)
				draw_line(a2 * (R + 3.0), a2 * (R + 3.0 + largo), Color(ORO if i % 2 == 0 else CLARO, 0.8), 2.0)
			# las perlas donde se cortan
			var medio: Vector2 = m * 0.5
			var h: float = sqrt(maxf(R * R - medio.length_squared(), 0.0))
			var perp: Vector2 = m.normalized().orthogonal()
			for lado in [-1.0, 1.0]:
				var p: Vector2 = medio + perp * h * lado
				var late: float = 0.7 + 0.3 * sin(_t * 17.0 + lado)
				draw_circle(p, 3.5 * late + 2.0 * (1.0 - queda), Color(BLANCO, 0.9))
				draw_circle(p, 6.0 * late + 3.0 * (1.0 - queda), Color(AZUL_LUNA if lado > 0.0 else ORO, 0.35))
				for j in 4:
					var sem: float = float(j) * 1.9 + lado
					var vida: float = fmod(_t * 3.0 + j * 0.25, 1.0)
					var dirc: Vector2 = Vector2.from_angle(sem + _t * 0.5 + (p.angle()))
					var q: Vector2 = p + dirc * (2.0 + 14.0 * vida)
					draw_rect(Rect2(q - Vector2(1, 1), Vector2(2, 2)), Color(CLARO if j % 2 == 0 else AZUL_LUNA, 1.0 - vida))
	var tf: float = _t - _luna_fin
	if tf >= 0.0 and tf < T_FOGONAZO:
		var u: float = tf / T_FOGONAZO
		draw_circle(Vector2.ZERO, R + 4.0, Color(BLANCO, 0.6 * (1.0 - u) * (1.0 - u)))
		draw_arc(Vector2.ZERO, lerpf(R, R + 46.0, u), 0.0, TAU, 48, Color(ORO, 1.0 - u), 3.0 * (1.0 - u) + 1.0)
		draw_arc(Vector2.ZERO, lerpf(R, R + 30.0, u), 0.0, TAU, 48, Color(AZUL_LUNA, 1.0 - u), 2.0)
		for i in 12:
			var a: Vector2 = Vector2.from_angle(TAU * i / 12.0 + 0.13)
			draw_line(a * lerpf(R + 2.0, R + 20.0, u), a * lerpf(R + 8.0, R + 40.0, u),
				Color(CLARO if i % 2 == 0 else AZUL_LUNA, 1.0 - u), 2.0)
