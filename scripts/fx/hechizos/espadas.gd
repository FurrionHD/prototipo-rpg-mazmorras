# ============================================================
# ESPADA CORTA Y LARGA: tajos, quebrantador, hueco, tendones, desarmante
# (tema de capa_hechizos.gd; llega a la capa por _c)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/capa_hechizos.gd")

var _c   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_c = capa


const _HUESO := Color(0.96, 0.94, 0.87)
const _SANGRE := Color(0.72, 0.06, 0.08)


# EL TAJO DE ESPADA. Lo comparten el basico, el Doble tajo y el Cambio de ritmo: los tres son el
# mismo corte con distinto tempo. Devuelve [avance, alfa, centro, angulo, sentido] para que las
# habilidades le puedan añadir lo suyo encima sin recalcularlo.
func _espada_tajo_base(e: Dictionary, coleta: float, largo_mult: float = 1.0) -> Array:
	var r0: Array = _c.bestias._golpe_cuerpo(e, coleta, 0.09)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return [-1.0, 0.0, Vector2.ZERO, 0.0, 1.0]
	var alfa: float = r0[1]
	var b: Vector2 = r0[2]
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var sentido: float = 1.0 if sin(g * 5.7) > 0.0 else -1.0
	var ang: float = (-PI * 0.28 + sin(g * 3.3) * 0.30) * sentido
	var largo: float = caja * 1.55 * largo_mult
	var k: float = 1.0 - pow(1.0 - v, 2.0)
	_c.piezas_arma._tajo(b, ang, largo, 0.05 * sentido, k, col, alfa, caja * 0.095, int(e.get("elem", 0)), float(e["semilla"]))
	return [v, alfa, b, ang, sentido]


func _pintar_espada_tajo(e: Dictionary) -> void:
	var estilo: int = int(e["estilo"])
	var coleta: float = Mod.COLETA_ESPADA
	var largo_mult: float = 1.0
	if estilo == CombatFX.Estilo.DOBLE_TAJO or estilo == CombatFX.Estilo.CAMBIO_RITMO:
		coleta = Mod.COLETA_ESPADA_RAPIDA
		largo_mult = 0.88
	var r: Array = _espada_tajo_base(e, coleta, largo_mult)
	var v: float = r[0]
	if v < 0.0:
		return
	# CAMBIO DE RITMO: el compas que se rompe. Cuatro marcas en fila que se van juntando -- la
	# cadencia acelerando-- y la ultima adelantada del todo. No hace daño de verdad; lo que cuenta
	# es que se lea "he cambiado el tempo".
	if estilo != CombatFX.Estilo.CAMBIO_RITMO:
		return
	var alfa: float = r[1]
	var b: Vector2 = r[2]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var f: Color = _c.piezas_arma._filo_col(e["col"])
	var w2: float = clampf(v / 0.55, 0.0, 1.0)
	for i in 4:
		# Las marcas se acercan entre si segun avanza: empiezan repartidas y acaban apretadas.
		var sep: float = lerpf(0.30, 0.13, w2)
		var x: float = (float(i) - 1.5) * caja * sep
		var alt: float = caja * (0.16 + 0.06 * float(i % 2))
		var y: float = -caja * 0.62
		var a2: float = alfa * clampf((w2 - float(i) * 0.12) / 0.3, 0.0, 1.0)
		if a2 <= 0.0:
			continue
		_c.draw_line(b + Vector2(x, y - alt * 0.5), b + Vector2(x, y + alt * 0.5),
			Color(f.r, f.g, f.b, 0.8 * a2), maxf(1.5, caja * 0.022), true)


# TAJO QUEBRANTADOR. El tajo entra y REVIENTA LA GUARDIA: delante del bicho hay un arco -- su
# defensa-- que se raja y salta en pedazos. Es lo que cuenta que ha quedado expuesto.
func _pintar_quebrantador(e: Dictionary) -> void:
	var r: Array = _espada_tajo_base(e, Mod.COLETA_QUEBRANTADOR, 1.12)
	var v: float = r[0]
	if v < 0.0:
		return
	var alfa: float = r[1]
	var b: Vector2 = r[2]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	# LA GUARDIA REVENTANDO. El dibujo vive en _guardia_rompiendose (mas abajo, con la maza): esta y
	# el Aplastamiento hacen LA MISMA jugada -- abrirle la defensa -- y tienen que verse igual.
	_c.maza._guardia_rompiendose(b, caja * 0.62, _c.piezas_arma._filo_col(e["col"]), alfa,
		clampf((v - 0.18) / 0.45, 0.0, 1.0), g, caja)


# SEÑALAR EL HUECO. Dos cortes EN EL MISMO SITIO -- no repartidos, insistiendo en el mismo punto -- y
# una diana que se queda puesta encima: es una MARCA para los tuyos, no un golpe mas.
#
# UN CORTE POR GOLPE, como el Doble tajo: la habilidad pega dos veces y cada vez traza uno. Pintar
# los dos en cada golpe sacaba cuatro cortes y dos dianas.
func _pintar_senalar_hueco(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	if t < dur:
		return
	var v: float = clampf((t - dur) / Mod.COLETA_SENALAR, 0.0, 1.0)
	var alfa: float = 1.0 if v < 0.62 else 1.0 - (v - 0.62) / 0.38
	if alfa <= 0.0:
		return
	# El punto EXACTO donde se insiste: siempre el mismo para los dos cortes.
	var p: Vector2 = e["b"] + Vector2(cos(g * 2.1), sin(g * 1.7)) * caja * 0.14
	var f: Color = _c.piezas_arma._filo_col(col)
	# EL CORTE QUE LE TOCA A ESTE GOLPE. El segundo cruza al primero sobre el mismo punto.
	var segundo: bool = int(e.get("golpe", 0)) > 0
	var k: float = clampf(v / 0.34, 0.0, 1.0)
	var ang: float = -PI * 0.25 + (PI * 0.5 if segundo else 0.0)
	_c.piezas_arma._tajo(p, ang, caja * 0.85, 0.03, k, col, alfa, caja * 0.075,
		int(e.get("elem", 0)), float(e["semilla"]))
	# LA DIANA: dos anillos y una cruz sobre el punto. La pone el SEGUNDO corte, cuando ya se ha
	# insistido -- es lo que ven los tuyos, y va una, no una por golpe.
	if not segundo or v <= 0.45:
		return
	var w: float = clampf((v - 0.45) / 0.35, 0.0, 1.0)
	var rr: float = caja * 0.30 * (1.4 - 0.4 * w)   # se cierra sobre el punto
	_c.piezas_arma._anillo(p, rr, rr * 0.9, Color(f.r, f.g, f.b, 0.9 * alfa * w), maxf(1.5, caja * 0.026))
	_c.piezas_arma._anillo(p, rr * 0.55, rr * 0.5, Color(f.r, f.g, f.b, 0.7 * alfa * w), maxf(1.5, caja * 0.020))
	for i in 4:
		var a: float = TAU * float(i) / 4.0
		var u := Vector2(cos(a), sin(a))
		_c.draw_line(p + u * rr * 1.05, p + u * rr * 1.45,
			Color(f.r, f.g, f.b, 0.85 * alfa * w), maxf(1.5, caja * 0.022), true)


# CORTE DE TENDONES. No busca el pecho: busca lo que lo sostiene. El corte va ABAJO, corto y seco, y
# de el cuelgan los tendones cortados.
func _pintar_corte_tendones(e: Dictionary) -> void:
	var t: float = float(e["t"])
	var dur: float = float(e["dur"])
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	if t < dur:
		return
	var v: float = clampf((t - dur) / Mod.COLETA_TENDONES, 0.0, 1.0)
	var alfa: float = 1.0 if v < 0.58 else 1.0 - (v - 0.58) / 0.42
	if alfa <= 0.0:
		return
	# ABAJO del todo de la tarjeta: a la altura de las piernas, no del pecho.
	var b: Vector2 = e["b"] + Vector2(sin(g) * caja * 0.10, caja * 0.52)
	var f: Color = _c.piezas_arma._filo_col(col) if _c.piezas_arma._imbuido(col) else _HUESO
	# El corte: casi horizontal y corto, de un lado al otro.
	var k: float = 1.0 - pow(1.0 - v, 2.0)
	_c.piezas_arma._tajo(b, 0.12 + sin(g * 2.3) * 0.10, caja * 0.95, 0.03, k, col, alfa, caja * 0.070, int(e.get("elem", 0)), float(e["semilla"]))
	if v <= 0.40:
		return
	# LOS TENDONES: tres hilos que se sueltan y se enrollan hacia abajo. Es lo que dice que lo que se
	# ha cortado es lo que lo sostenia.
	var w: float = (v - 0.40) / 0.60
	for i in 3:
		var x: float = (float(i) - 1.0) * caja * 0.20 + sin(g + float(i) * 2.7) * caja * 0.04
		var largo: float = caja * (0.16 + 0.14 * w)
		var hilo := PackedVector2Array()
		for j in 6:
			var s: float = float(j) / 5.0
			# Se riza al soltarse: la punta se va para un lado.
			hilo.append(b + Vector2(x + sin(g + float(i) + s * 4.5) * caja * 0.05 * s * w,
				largo * s))
		_c.draw_polyline(hilo, Color(f.r, f.g, f.b, 0.85 * alfa), maxf(1.5, caja * 0.020), true)
		_c.draw_circle(hilo[hilo.size() - 1], caja * 0.018,
			Color(_SANGRE.r, _SANGRE.g, _SANGRE.b, 0.7 * alfa))


# EL TAJO QUE CAE. Base del basico, del Tajo pesado y del Desarmante: los tres son la misma hoja
# cayendo con distinta fuerza. 'alto' = desde donde arranca (1.0 = por encima de la tarjeta).
# Devuelve [avance, alfa, centro] o avance < 0 si aun no toca.
func _tajo_que_cae(e: Dictionary, coleta: float, largo_mult: float, alto: float) -> Array:
	var r0: Array = _c.bestias._golpe_cuerpo(e, coleta, 0.08)
	var v: float = r0[0]
	if v < 0.0 or float(r0[1]) <= 0.0:
		return [-1.0, 0.0, Vector2.ZERO]
	var alfa: float = r0[1]
	var b: Vector2 = r0[2]
	var col: Color = e["col"]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	# Cae casi vertical, con un poco de inclinacion segun la semilla (a veces de un lado, a veces
	# del otro): un mandoble no barre de lado a lado, se deja caer.
	var inclina: float = sin(g * 3.3) * 0.35
	# LA HOJA APUNTA HACIA DONDE CAE. Se calculaba el angulo por un lado (PI/2 + inclina) y la
	# trayectoria por otro (sin(inclina), 1), y los dos NO COINCIDIAN: la X salia con el signo
	# cambiado, asi que la espada apuntaba en diagonal hacia un lado mientras se desplazaba hacia el
	# otro. Se veia rarisimo, y con razon. Ahora hay UNA sola direccion y de ella salen las dos cosas.
	var dir_caida := Vector2(sin(inclina), 1.0).normalized()
	var ang: float = dir_caida.angle()
	var largo: float = caja * 1.30 * largo_mult
	# La caida se come el primer tercio y frena de golpe al llegar: es un impacto, no un barrido.
	var k: float = clampf(v / 0.34, 0.0, 1.0)
	var caida: float = 1.0 - pow(1.0 - k, 2.6)
	var arriba: Vector2 = b - dir_caida * caja * alto
	var p: Vector2 = arriba.lerp(b, caida)
	# EL TRAZO DEL FILO CAYENDO. Es el MISMO lenguaje que los tajos de arco: lo que se ve es por
	# donde ha pasado el filo, no la espada flotando en el aire. Antes se dibujaba la hoja entera
	# bajando y se leia como una cuchilla suspendida; ademas la estela quedaba tan floja que no
	# contaba nada.
	#
	# Se reusa _tajo con la comba a cero: una caida es un tajo recto. El centro va a mitad de camino
	# para que el trazo arranque arriba y su cabeza llegue justo al objetivo.
	var recorrido: float = arriba.distance_to(b)
	_c.piezas_arma._tajo(arriba.lerp(b, 0.5), ang, recorrido, 0.0, caida, col, alfa,
		caja * 0.10 * largo_mult, int(e.get("elem", 0)), float(e["semilla"]))
	return [v, alfa, b]


func _pintar_espada_larga(e: Dictionary) -> void:
	var estilo: int = int(e["estilo"])
	var coleta: float = Mod.COLETA_LARGA
	var largo_mult: float = 1.0
	var alto: float = 0.95
	if estilo == CombatFX.Estilo.TAJO_PESADO:
		coleta = Mod.COLETA_PESADO
		largo_mult = 1.15
		alto = 1.35        # arranca MUY arriba: es lo que le da el peso
	elif estilo == CombatFX.Estilo.GUARDIA_ROTA:
		coleta = Mod.COLETA_GUARDIA_ROTA
		largo_mult = 0.95
	var r: Array = _tajo_que_cae(e, coleta, largo_mult, alto)
	var v: float = r[0]
	if v < 0.0 or estilo != CombatFX.Estilo.TAJO_PESADO:
		return
	# EL TAJO PESADO levanta polvo al llegar: una onda baja a ras, como la del pisoton. Es lo que
	# cuenta que ha caido con todo el peso y no es un tajo mas.
	#
	# EMPIEZA EN 0.36 y no antes: la caida termina en 0.34 (ver _tajo_que_cae), asi que con el 0.30
	# el polvo se levantaba ANTES de que la hoja llegara al suelo.
	if v <= 0.36:
		return
	var alfa: float = r[1]
	var b: Vector2 = r[2]
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var w: float = (v - 0.36) / 0.64
	var rr: float = caja * (0.25 + 0.85 * w)
	_c.piezas_arma._anillo(b + Vector2(0.0, caja * 0.20), rr, rr * 0.26,
		Color(0.72, 0.68, 0.62, 0.55 * alfa * (1.0 - w)), maxf(1.5, caja * 0.030 * (1.0 - w * 0.6)))


# TAJO DESARMANTE. El corte va ALTO, al brazo con el que sujeta el arma, y del golpe sale despedida
# el arma del bicho: eso es lo que dice "ahora pega menos".
func _pintar_desarmante(e: Dictionary) -> void:
	var r: Array = _tajo_que_cae(e, Mod.COLETA_DESARMANTE, 0.95, 0.85)
	var v: float = r[0]
	if v < 0.0 or v <= 0.32:
		return
	var alfa: float = r[1]
	var b: Vector2 = r[2]
	var g: float = float(e["semilla"])
	var caja: float = clampf(float(e["ancho"]) * 0.72, 38.0, 118.0)
	var col: Color = e["col"]
	# EL ARMA QUE SALTA: una hoja pequeña girando y cayendo hacia un lado.
	var w: float = (v - 0.32) / 0.68
	var lado: float = 1.0 if sin(g * 5.7) > 0.0 else -1.0
	# Parabola: sale hacia arriba y se cae.
	var p: Vector2 = b + Vector2(lado * caja * 0.85 * w,
		-caja * 0.55 * sin(w * PI) + caja * 0.20 * w)
	var giro: float = w * 7.0 * lado
	# SIN ELEMENTO, y no por descuido: esta hoja es la DEL ENEMIGO saliendo despedida, no la tuya. Si
	# tu veneno chorreara por el arma que le acabas de arrancar, se leeria como que la imbuida es ella.
	_c.piezas_arma._hoja(p, Vector2(cos(giro), sin(giro)), caja * 0.42, caja * 0.075,
		col, alfa * (1.0 - w * 0.6), 0.15)
