# ============================================================
# NUMEROS DE DAÑO: soltar, el texto encima, moverlos y cogerlos de la reserva
# (tema de combat_fx.gd; llega a la capa por _fx)
# ============================================================
extends RefCounted


var _fx   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_fx = capa


# --- numeros flotantes ---------------------------------------------------------------------
const MAX_NUMEROS := 32
const T_NUMERO := 0.65
const SUBIDA_NUMERO := 26.0
const RETRASO_CRIT := 0.05   # el critico entra un pelin tarde para que se lea antes el impacto
var _pool: Array[Label] = []            # Labels reciclados: nada de crear nodos por frame
const _TEstilo = preload("res://scripts/fx/fx_combate/estilo_numeros.gd")   # (13/12) el del Vacio y el del daño verdadero
const COLOR_CURA := Color(0.45, 1.0, 0.55)
const COLOR_FALLO := Color(1.0, 1.0, 1.0)   # el «FALLO» de un golpe que no entra (ver _soltar_numero_de)


# ============================================================
#  NUMEROS FLOTANTES
# ============================================================

func _soltar_numero_de(ev: Dictionary) -> void:
	if _fx.capa_numeros == null or not is_instance_valid(_fx.capa_numeros):
		return
	var pv: Control = _fx._visual(ev["bv"])
	if pv == null:
		return
	var crit: bool = bool(ev["crit"])
	var evadido: bool = bool(ev["evadido"])
	var lbl: Label = _coger_numero()
	var partes: Array = [0.0, 0.0, 0.0]   # [este, el elemental, el verdadero]
	if evadido:
		# EL GOLPE QUE NO ENTRA (15/10, lo pidio el usuario): «FALLO», en BLANCO y del tamaño de un golpe normal, como un
		# numero mas. Antes era «FALLA» gris azulado y mas pequeño, y entre el gesto de apartarse no se veia. Una sola
		# palabra para todo lo que no entra: la tirada es una (Agilidad contra Destreza, con la Ceguera y la guardia dentro).
		lbl.text = "FALLO"
		lbl.add_theme_color_override("font_color", COLOR_FALLO)
		lbl.add_theme_font_size_override("font_size", 19)
	elif float(ev["dmg"]) < 0.0:
		# UNA CURA: lo que cura el hechizo ENTERO, aunque pase del maximo (decision del usuario: que se
		# vea lo que hace el conjuro, no lo que le cabia a la barra). En verde y sin decimales.
		lbl.text = "+%d" % roundi(-float(ev["dmg"]))
		lbl.add_theme_color_override("font_color", COLOR_CURA)
		lbl.add_theme_font_size_override("font_size", 22)
	else:
		# (13/12) EN CUANTOS NUMEROS sale, lo elige cada uno (Preferencias.numeros_dano). Lo que va en el suyo, debajo, se le
		# quita a este: el verdadero y, si los quiere separados, lo que pone el elemento del arma (dano_verdadero.gd).
		partes = repartir(ev, Preferencias.numeros_dano)
		# Con DOS DECIMALES, igual que el log y que los numeros de dentro de las barras: si el
		# numero que vuela dice 134 y la barra dice 134.42, parecen dos cuentas distintas.
		lbl.text = Preferencias.fijo(partes[0], 2)   # con el ajuste de decimales
		if crit:
			lbl.text += "!"
		# LA DEBILIDAD ELEMENTAL, con flecha y no con otro "!": el "!" ya es del critico y dos
		# marcas iguales no se distinguen en vuelo. Arriba = le ha entrado mejor de lo normal,
		# abajo = lo ha resistido. El numero ya sale del color del elemento, asi que la flecha solo
		# tiene que decir en que direccion, y por eso no se escribe el x1.5 -- eso esta en el log,
		# que es donde se leen las cuentas.
		var mult: float = float(ev.get("mult_elem", 1.0))
		if mult > 1.01:
			lbl.text += " ▲"
		elif mult < 0.99:
			lbl.text += " ▼"
		# Y LAS MARCAS DE LAS PASIVAS (30/09): la ✱ de la Emboscada (le ha pillado en su tela). Lo dice la pantalla,
		# que es quien sabe de quien es cada bloque (marca_numero).
		if marca_numero.is_valid():
			lbl.text += String(marca_numero.call(ev))
		# Y SU COLOR, si la pantalla dice otro (31/10: GRIS el que se come la chatarra del frente blindado).
		var col_n: Color = color_numero.call(ev) if color_numero.is_valid() else Color(0, 0, 0, 0)
		lbl.add_theme_color_override("font_color", col_n if col_n.a > 0.0 else (_fx.ACERO if partes[1] > 0.0 else ev["color"]))   # separado del elemento, el golpe es acero
		lbl.add_theme_font_size_override("font_size", 28 if crit else 19)
		if int(ev.get("elem", 0)) == Elementos.Elemento.VACIO and col_n.a <= 0.0 and partes[1] <= 0.0:
			_TEstilo.vacio(lbl)

	# El sitio: SOBRE LA FIGURA que lo come, en su tercio alto, no pegado a su borde de arriba
	# (naciendo en el borde y subiendo 26 px, los de la fila de arriba se salian de la pantalla).
	var r: Rect2 = _fx._rect_mapa(ev["bv"])
	var de_tarjeta: bool = not r.has_area()
	if de_tarjeta:
		r = pv.get_global_rect()
	# EL SITIO DEL NUMERO, al log (10/10, para cazar el "se llevaba el golpe Daniel y salia en Agirato"): lo apunta la
	# pantalla (CombatTactico.anotar_numero), que sabe de quien es cada bloque y donde esta su cuerpo.
	if al_soltar_numero.is_valid():
		al_soltar_numero.call(ev["bv"], r, de_tarjeta, lbl.text)
	var base: Vector2 = r.get_center() - _fx.capa_numeros.global_position
	base.y = (r.position.y + r.size.y * 0.34) - _fx.capa_numeros.global_position.y

	# Que una racha no se lea como un borron: cada numero sobre la MISMA tarjeta baja un poco y
	# se aparta en zigzag, asi ocho golpes seguidos quedan en escalerilla y se pueden contar.
	var seq: int = int(ev["bv"].get("fx_num_seq", 0))
	ev["bv"]["fx_num_seq"] = seq + 1
	base.y += 12.0 * float(seq % 5)
	base.x += 14.0 * (1.0 if seq % 2 == 0 else -1.0) * float((seq % 4) / 2 + 1)
	# Y por si acaso: ninguno puede nacer tan arriba que al subir se salga de la pantalla. Es el
	# cinturon para las tarjetas cortas y para las resoluciones bajas.
	base.y = maxf(base.y, SUBIDA_NUMERO + 8.0)

	lbl.position = base - Vector2(60, 24)
	lbl.modulate.a = 1.0
	lbl.scale = Vector2.ONE
	lbl.visible = true
	_fx._numeros.append({"lbl": lbl, "t": -(RETRASO_CRIT if crit else 0.0),
		"x": lbl.position.x, "y": lbl.position.y, "crit": crit})
	var debajo: int = 0
	if partes[1] >= 0.005:
		_soltar_debajo(partes[1], crit, lbl.position, debajo, int(ev.get("elem", 0)), ev["color"])
		debajo += 1
	if partes[2] >= 0.005:
		_soltar_debajo(partes[2], crit, lbl.position, debajo)
	# Techo: si se pasa, el mas viejo se recicla en vez de dejar la pantalla llena.
	while _fx._numeros.size() > MAX_NUMEROS:
		_soltar_numero(_fx._numeros.pop_front())


# LO QUE DICE CADA NUMERO de un golpe: [el de arriba, el elemental, el verdadero] (0 = no sale). Suman lo mismo en los tres modos.
static func repartir(ev: Dictionary, modo: int) -> Array:
	var todo: float = maxf(float(ev["dmg"]), 0.0)
	var aparte: float = float(ev.get("verdadero_aparte", 0.0))
	if modo == Preferencias.Numeros.JUNTO:
		return [todo + aparte, 0.0, 0.0]
	var dentro: float = minf(float(ev.get("verdadero_dentro", 0.0)), todo)
	var elem: float = minf(float(ev.get("parte_elemental", 0.0)), todo - dentro) if modo == Preferencias.Numeros.SEPARADO else 0.0
	return [todo - dentro - elem, elem, dentro + aparte]


# LOS DE DEBAJO (13/12, el jefe: "por separado y debajo"), pegados bajo el del golpe que los trae y subiendo con el: el del elemento
# del arma, en su color, y el DAÑO VERDADERO (sin 'color'), en plata arcoiris. 'fila' = cuantos tiene ya encima.
func _soltar_debajo(d: float, crit: bool, arriba: Vector2, fila: int, elem: int = -1, color: Color = Color.WHITE) -> void:
	var l: Label = _coger_numero()
	var tam: int = 28 if crit else 19
	l.text = Preferencias.fijo(d, 2)
	if elem < 0:
		_TEstilo.verdadero(l, tam)
	elif elem == Elementos.Elemento.VACIO:
		_TEstilo.vacio(l)
	else:
		l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", tam - _TEstilo.TAM_MENOS)
	l.position = arriba + Vector2(0.0, float(tam) + 2.0 + float(tam - 2) * float(fila))
	l.modulate.a = 1.0
	l.scale = Vector2.ONE
	l.visible = true
	_fx._numeros.append({"lbl": l, "t": -(RETRASO_CRIT if crit else 0.0), "x": l.position.x, "y": l.position.y, "crit": false})


# LA MARCA de un golpe (ev -> " ✱" o ""). La pone la pantalla del combate.
var marca_numero: Callable = Callable()
# El color del numero si no es el de siempre (transparente = el de siempre): CombatTactico.color_numero.
var color_numero: Callable = Callable()
# (bloque, rect en pantalla donde sale el numero, si salio de la TARJETA por no encontrar el cuerpo, texto). Ver arriba.
var al_soltar_numero: Callable = Callable()


# UN AVISO que sube sobre la figura como un numero ("¡INTERRUMPIDO!", "RETRASADO", "INMUNE"), en el mismo pool.
func texto_sobre(bloque: Dictionary, texto: String, color: Color, tam: int = 16) -> void:
	if _fx.capa_numeros == null or not is_instance_valid(_fx.capa_numeros) or bloque.is_empty():
		return
	var r: Rect2 = _fx._rect_mapa(bloque)
	if not r.has_area():
		var pv: Control = _fx._visual(bloque)
		if pv == null:
			return
		r = pv.get_global_rect()
	var lbl: Label = _coger_numero()
	lbl.text = texto
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_font_size_override("font_size", tam)
	var base: Vector2 = Vector2(r.get_center().x, r.position.y) - _fx.capa_numeros.global_position
	base.y = maxf(base.y - 6.0, SUBIDA_NUMERO + 8.0)
	lbl.position = base - Vector2(60, 24)
	lbl.modulate.a = 1.0
	lbl.scale = Vector2.ONE
	lbl.visible = true
	_fx._numeros.append({"lbl": lbl, "t": 0.0, "x": lbl.position.x, "y": lbl.position.y, "crit": false})
	while _fx._numeros.size() > MAX_NUMEROS:
		_soltar_numero(_fx._numeros.pop_front())


func _mover_numeros(delta: float) -> void:
	var i: int = _fx._numeros.size() - 1
	while i >= 0:
		var n: Dictionary = _fx._numeros[i]
		n["t"] = float(n["t"]) + delta
		var t: float = n["t"]
		var lbl: Label = n["lbl"]
		if not is_instance_valid(lbl):
			_fx._numeros.remove_at(i)
			i -= 1
			continue
		if t < 0.0:
			lbl.visible = false   # el critico espera un pelin a que se lea el impacto
			i -= 1
			continue
		lbl.visible = true
		var u: float = t / T_NUMERO
		if u >= 1.0:
			_soltar_numero(n)
			_fx._numeros.remove_at(i)
			i -= 1
			continue
		# Sube frenando (1-(1-u)^2) y se apaga en el ultimo tercio.
		lbl.position = Vector2(n["x"], float(n["y"]) - SUBIDA_NUMERO * (1.0 - pow(1.0 - u, 2.0)))
		lbl.modulate.a = 1.0 if u < 0.65 else (1.0 - (u - 0.65) / 0.35)
		if bool(n["crit"]) and u < 0.18:
			var k: float = 1.0 - u / 0.18
			lbl.scale = Vector2.ONE * (1.0 + 0.3 * k)
		else:
			lbl.scale = Vector2.ONE
		i -= 1


# Los Labels se RECICLAN, nunca se liberan en caliente: en una racha de area se crearian y
# destruirian 25 nodos en medio segundo.
func _coger_numero() -> Label:
	if not _pool.is_empty():
		var l: Label = _pool.pop_back()
		if is_instance_valid(l):
			_TEstilo.limpio(l)
			return l
	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.process_mode = Node.PROCESS_MODE_ALWAYS
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.custom_minimum_size = Vector2(120, 0)
	lbl.size = Vector2(120, 48)
	lbl.pivot_offset = Vector2(60, 24)
	# Contorno negro: sin el, un numero claro sobre la tarjeta clara no se lee. Mismo apaño que
	# los numeros de dentro de las barras (_crear_label_barra).
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	lbl.add_theme_constant_override("outline_size", 4)
	_fx.capa_numeros.add_child(lbl)
	return lbl


func _soltar_numero(n: Dictionary) -> void:
	var lbl: Label = n.get("lbl")
	if lbl != null and is_instance_valid(lbl):
		lbl.visible = false
		_pool.append(lbl)
