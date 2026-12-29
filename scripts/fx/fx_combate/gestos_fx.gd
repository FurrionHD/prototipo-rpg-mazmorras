# ============================================================
# GESTOS: marcar, planear la animacion, saltos, encajar, aplicar y quien manda
# (tema de combat_fx.gd; llega a la capa por _fx)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/fx/combat_fx.gd")

var _fx   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_fx = capa


# EL VIAJE: cuanto ANTES del impacto sale el que va a por ti, y cuanto tarda en volver. Mas largo
# que la embestida de siempre (T_IDA) porque hay bastante mas camino que recorrer.
const T_VIAJE_IDA := 0.42
const T_VIAJE_VUELTA := 0.30
# Donde se planta: no encima de la victima, sino un poco antes. Pegarse del todo tapa a quien
# recibe el golpe, que es justo lo que hay que poder ver.
const VIAJE_MARGEN := 46.0
# Lo que ya avanza el bicho DENTRO de su propia animacion horneada (el jabali ~13 px de textura,
# que con el zoom del escenario son unos 40 en pantalla). Se descuenta del viaje o se pasa de largo.
const VIAJE_DESCUENTO := 40.0
# Por encima de la fila de enfrente mientras dura el viaje.
const Z_VIAJE := 5
# EL SALTO: lo que tarda en coger aire, en caer y en recogerse. Coger aire es lo mas largo a
# proposito -- es la parte que avisa de que viene el pepino, y un ataque asi tiene que verse venir.
const T_SALTO_AIRE := 0.55
const T_SALTO_CAIDA := 0.20
const T_SALTO_VUELTA := 0.32
# Hasta cuanto puede hincharse para cubrir a los suyos. Sin tope, cuatro objetivos separados de
# punta a punta lo convertirian en una mancha que ocupa la pantalla.
const INFLADO_MAX := 2.4
# Que parte de "coger aire" se le va en hincharse. El resto lo pasa quieto y ya gordo, a punto de
# saltar: es lo que separa el hincharse del saltar en vez de que parezcan la misma cosa.
const INFLADO_TRAMO := 0.62
# Lo alto que sube antes de dejarse caer.
const SALTO_ALTURA := 90.0
const T_ANIM_ADELANTO := 0.16


func _marcar_gestos() -> void:
	_fx._gestos.clear()
	if _fx._cola.is_empty():
		_fx._embisten.clear()
		return
	# UN PLAN POR ATACANTE, no uno por impacto: con reparto_por_golpe hay seis impactos con seis
	# victimas, y un plan por cada uno mandaria al bicho de una punta a otra de la fila.
	# Se queda el PRIMER impacto de cada atacante, que es el que marca cuando empieza la accion.
	var vistos: Dictionary = {}
	for i_ev in _fx._cola.size():
		var ev: Dictionary = _fx._cola[i_ev]
		var g: int = int(ev.get("gesto", -1))
		if g == AbilityData.Gesto.SALTO:
			_plan_salto(ev, vistos)
			continue
		if g != AbilityData.Gesto.VIAJE:
			_plan_animar(ev, vistos)
			continue
		var pa: Control = _fx._visual(ev["ba"])
		var pv: Control = _fx._visual(ev["bv"])
		if pa == null or pv == null or pa == pv or vistos.has(pa):
			continue
		vistos[pa] = true
		# ADONDE VA: hasta la victima, quedandose un poco antes para no taparla, y descontando lo
		# que el propio dibujo ya se desplaza.
		var desde: Vector2 = _fx._punto(ev["ba"])
		var hasta: Vector2 = _fx._punto(ev["bv"])
		var d: Vector2 = hasta - desde
		var largo: float = maxf(d.length() - VIAJE_MARGEN - VIAJE_DESCUENTO, 0.0)
		var t_imp: float = float(ev["t"])
		_fx._gestos.append({
			"actor": pa,
			"bloque": ev["ba"],
			"tipo": g,
			"t_ini": maxf(t_imp - T_VIAJE_IDA, 0.0),
			"t_imp": t_imp,
			"t_fin": t_imp + T_VIAJE_VUELTA,
			"destino": d.normalized() * largo,
			# La direccion a la que MIRA el sprite. Sale de la del viaje y no de un 0 a pelo: el dia
			# que un gesto vaya de lado (barrer la fila), el bicho mirara hacia donde va sin tocar
			# nada mas. Hacia abajo en pantalla = sur = mirando a camara.
			"dir8": SpritesEnemigo.dir8(d),
			"dir_v": d,
			"anim": ev.get("anim", &""),
			"ini_lanzado": false,
			"fin_lanzado": false,
		})


# TODO EL QUE ATACA HACE SU GESTO DE ATACAR, aunque su habilidad no pida nada especial. Este es el
# plan de los que solo necesitan eso: el cuerpo no va a ninguna parte (de moverlo, si toca, se
# encarga la embestida de siempre) pero el sprite deja de estar de brazos cruzados.
#
# Sin esto solo animaban los tres gestos con nombre, y el resto -el ataque basico de cualquier
# bicho, la Cornada, el Ramazo, los escupitajos- soltaba su efecto mientras el que lo lanzaba se
# quedaba en la pose de reposo, como si el golpe no fuera suyo.
#
# UNA VEZ POR GOLPE, no una por accion: el Frenesi son seis mordiscos y la rata tiene que morder
# seis veces. De ahi la lista de instantes en vez de un t_imp suelto.
func _plan_animar(ev: Dictionary, vistos: Dictionary) -> void:
	var pa: Control = _fx._visual(ev["ba"])
	if pa == null or vistos.has(pa):
		return
	# Un ataque a uno mismo (un aura, un buff) no es un golpe: ahi no hay gesto de atacar. SALVO en el mapa
	# si su estilo tiene cuerpo propio (ANIM_CUERPO_MAPA): la Sed de sangre no pega, y su mirada es todo
	# lo que hace el personaje.
	var embiste: float = _fx._embestida_de(ev["ba"])
	var propio: bool = _fx.rect_en_mapa.is_valid() and (String(ev.get("anim", "")) != "" or embiste > 0.0)
	if pa == _fx._visual(ev["bv"]) and not propio:
		return
	var cuando: Array[float] = []
	var manos: Array[int] = []   # la mano de cada golpe de 'cuando'
	var anims: Array = []        # (26/11) la animacion de cada golpe (el Avance cubierto: rodelazo y LUEGO la estocada)
	# UNO POR TANDA: un golpe que pilla a tres son tres impactos pero UN golpe (25/09, la espada corta: su
	# barrido se relanzaba por cada enemigo, con avisos de 0 s que reiniciaban la animacion a medias).
	var tandas_vistas: Dictionary = {}
	for i in _fx._cola.size():
		if _fx._cola[i]["ba"] != ev["ba"] or bool(_fx._cola[i].get("solo_dibujo", false)):
			continue
		# Solo los que se ven: de la 7ª tanda en adelante ya no se anima nadie, igual que la
		# embestida, o con una racha larga el bicho se convierte en un parpadeo.
		var pt: int = int(_fx._cola[i].get("pos_tanda", 0))
		if pt >= Mod.MAX_IMPACTOS_ANIMADOS or tandas_vistas.has(pt):
			continue
		tandas_vistas[pt] = true
		cuando.append(float(_fx._cola[i]["t"]))
		manos.append(int(_fx._cola[i].get("mano", -1)))
		anims.append(String(_fx._cola[i].get("anim", "")))
	if cuando.is_empty() and propio:
		cuando.append(float(ev["t"]))
	if cuando.is_empty():
		return
	cuando.sort()
	vistos[pa] = true
	# Empieza un poco ANTES del golpe: es el brazo que se echa atras. Y termina al ultimo impacto
	# mas lo que dure recogerse.
	var dir: Vector2 = _fx._direccion_golpe(ev, pa, _fx._visual(ev["bv"]))
	_fx._gestos.append({
		"actor": pa,
		"bloque": ev["ba"],
		"tipo": AbilityData.Gesto.EN_SITIO,
		# SIN recortar a cero todavia: si el arma tarda mas que el arranque, _adelanto_de_gestos lo ve y
		# retrasa toda la cola (el recorte se hace despues, al desplazar).
		"t_ini": cuando[0] - _adelanto_anim(ev),
		"t_imp": cuando[0],
		# LA EMBESTIDA: el gesto le dura hasta que acaba de cruzar su linea (y recogerse). Y LA HOJA ENTERA: hasta que acaba
		# (_hoja_del_cuerpo), o el siguiente le montaria su turno encima.
		"t_fin": maxf(maxf(cuando[cuando.size() - 1], cuando[0] + maxf(embiste, 0.0)) + Mod.T_ANIM_COLA,
			cuando[0] - _adelanto_anim(ev) + maxf(_hoja_del_cuerpo(ev).y, 0.0) * Mod.RITMO_BASE if embiste <= 0.0 else 0.0),
		"embiste": embiste,
		"golpes": cuando,
		"manos": manos,
		"anims": anims,
		"sig": 0,
		"dir8": SpritesEnemigo.dir8(dir),
		"dir_v": dir if ev["bv"] != ev["ba"] else Vector2.ZERO,
		"bv": ev["bv"],
		"anim": ev.get("anim", &""),
		"ini_lanzado": false,
		"fin_lanzado": false,
	})


# Lo que el gesto empieza antes de su primer golpe: el de siempre, o EN EL MAPA lo que tarda el arma de
# su animacion en tocar (IMPACTO_ANIM_MAPA, en segundos reales -> tiempo de animacion).
func _adelanto_anim(ev: Dictionary) -> float:
	var hoja: Vector2 = _hoja_del_cuerpo(ev)
	if hoja.x >= 0.0:
		return hoja.x * Mod.RITMO_BASE
	if _fx.rect_en_mapa.is_valid():
		var imp = Mod._TGestosSdf.impacto_o(String(ev.get("anim", "")), Mod.IMPACTO_ANIM_MAPA.get(String(ev.get("anim", ""))))
		if imp != null:
			return float(imp)
	return T_ANIM_ADELANTO


# EL GOLPE LLEGA CON LA ANIMACION, NO AL REVES (20/11, el jefe: "veo que algunas animaciones son demasiado rapidas, no da
# tiempo a verlas"; "lo suyo es hacer que el golpe llegue con la animacion"). Antes el cuerpo del bicho tenia el hueco del
# gesto (0,16 antes del golpe + 0,18 despues) y su hoja se APRETABA ahi (hasta x2,5 el micónido). Ahora el mapa la pone a SU
# ritmo y aqui se pregunta, para el que pega, CUANDO TOCA su hoja y CUANTO DURA (Vector2, segundos de la hoja a sus fps; -1 si
# no es un bicho del mapa con hoja): el gesto arranca eso antes del golpe y no se cierra hasta que la hoja acaba.
# Lo pone el mapa (CombatTactico.hoja_de_gesto). Segundos de la hoja -> tiempo de la pelea: x RITMO_BASE (a velocidad normal
# la pelea corre a 0,7 y el cuerpo, a ritmo/RITMO_BASE: a sus fps).
var hoja_cuerpo: Callable = Callable()

func _hoja_del_cuerpo(ev: Dictionary) -> Vector2:
	if not _fx.rect_en_mapa.is_valid() or not hoja_cuerpo.is_valid():
		return Vector2(-1.0, -1.0)
	return hoja_cuerpo.call(ev["ba"], String(ev.get("anim", "")))


# EL SALTO: coger aire, hincharse hasta cubrir a todos los que va a golpear, y dejarse caer encima.
#
# El plan se monta con la HUELLA de la accion entera -no con la victima de este impacto-, que es
# justo lo que hace falta: el Rey Slime tiene que aterrizar en el CENTRO de lo que alcanza y ser lo
# bastante grande para taparlo. Como el cuerpo ES el golpe, sus impactos se marcan sin_dibujo: el
# efecto ya no se pinta, seria contar el mismo porrazo dos veces.
func _plan_salto(ev: Dictionary, vistos: Dictionary) -> void:
	var pa: Control = _fx._visual(ev["ba"])
	if pa == null or vistos.has(pa):
		return
	# TODOS los impactos de esta accion, que son los que definen la huella.
	var idx: Array = []
	for i in _fx._cola.size():
		if _fx._cola[i]["ba"] == ev["ba"] \
				and int(_fx._cola[i].get("gesto", -1)) == AbilityData.Gesto.SALTO:
			idx.append(i)
			# El cuerpo sustituye al dibujo (ver arriba).
			_fx._cola[i]["sin_dibujo"] = true
	if idx.is_empty():
		return
	vistos[pa] = true
	var h: Dictionary = _huella(idx)
	var desde: Vector2 = _fx._punto(ev["ba"])
	# ADONDE CAE: al centro de la huella, y a la altura de la fila que golpea.
	var alto_destino: float = _fx._punto(_fx._cola[idx[0]]["bv"]).y
	var destino := Vector2(float(h["centro"]) - desde.x, alto_destino - desde.y)
	# CUANTO SE HINCHA: lo que le falte para cubrir el ancho de lo que alcanza. Nunca encoge
	# (minimo 1.0) y tiene tope, o con cuatro objetivos separados saldria una mancha absurda.
	var mio: float = float((ev["ba"] as Dictionary).get("ancho_dibujo", 120.0))
	var crece: float = clampf(float(h["ancho"]) / maxf(mio, 1.0), 1.0, INFLADO_MAX)
	var t_imp: float = float(ev["t"])
	_fx._gestos.append({
		"actor": pa,
		"bloque": ev["ba"],
		"tipo": AbilityData.Gesto.SALTO,
		"t_ini": maxf(t_imp - T_SALTO_AIRE - T_SALTO_CAIDA, 0.0),
		"t_aire": maxf(t_imp - T_SALTO_CAIDA, 0.0),   # cuando deja de coger aire y despega
		"t_imp": t_imp,
		"t_fin": t_imp + T_SALTO_VUELTA,
		"destino": destino,
		"crece": crece,
		"dir8": 0,   # cae de frente, mirando a camara
		"anim": ev.get("anim", &""),
		"ini_lanzado": false,
		"fin_lanzado": false,
	})


# Cuanto ADELANTO necesita el gesto mas lento antes de su primer impacto. Es lo que hay que
# regalarle al principio del turno para que le de tiempo a salir: sin esto, un viaje de 0,42 s
# contra un arranque de 0,22 empezaria con el bicho ya a medio camino.
func _adelanto_de_gestos() -> float:
	var mas: float = 0.0
	for p in _fx._gestos:
		mas = maxf(mas, float(p["t_imp"]) - float(p["t_ini"]))
	return mas


# Lo que tarda en recogerse el gesto que acabe mas tarde. El turno no puede cerrarse antes: el
# bicho se quedaria plantado en la fila de enfrente y el siguiente le montaria su turno encima.
func _cola_de_gestos() -> float:
	var mas: float = 0.0
	for p in _fx._gestos:
		mas = maxf(mas, float(p["t_fin"]))
	return mas


# CIERRA a la fuerza los gestos que quedaran a medias. Hace falta porque los avisos salen desde
# _process, y _process deja de mirarlos en cuanto la cola termina o se corta (tecla P, fin de la
# pelea): sin esto, ese bicho se quedaria congelado en el ultimo frame de su animacion de ataque
# -- que ademas es 'loop = false', asi que ahi se queda para siempre.
# Avisa de que el cuerpo hace su gesto, con la animacion que pida y el tiempo que tiene para ella.
# En SEGUNDOS REALES: quien la reproduce corre con el reloj del motor, no con el nuestro.
# 'siguiente' = no es el arranque sino uno de los golpes de despues: si su animacion sigue con otra
# (ANIM_SIGUIENTE_MAPA: la finta con pinchazos), se avisa con esa.
# 'golpe' = el indice del golpe que se avisa, para sacar su mano.
# LA ANIMACION DE UN GOLPE DE DESPUES: la que siga a la del gesto (ANIM_SIGUIENTE_MAPA: la finta con pinchazos) o, si
# ese golpe trae OTRA propia (26/11, el Avance cubierto: el rodelazo con el escudo y la estocada con el estoque), esa.
func _anim_golpe(p: Dictionary, golpe: int) -> String:
	var anim: String = String(p.get("anim", ""))
	var anims: Array = p.get("anims", [])
	if golpe >= 0 and golpe < anims.size() and String(anims[golpe]) != "" and String(anims[golpe]) != anim:
		return String(anims[golpe])
	return String(Mod.ANIM_SIGUIENTE_MAPA.get(anim, anim))


func _avisar_gesto(p: Dictionary, dur_anim: float, siguiente: bool = false, golpe: int = 0) -> void:
	var anim: String = _anim_golpe(p, golpe) if siguiente else String(p.get("anim", ""))
	var manos: Array = p.get("manos", [])
	var mano: int = int(manos[golpe]) if golpe >= 0 and golpe < manos.size() else -1
	# HACIA DONDE PEGA, para que el cuerpo se gire antes (12/10, ver dir_del_gesto). ZERO = no se sabe (sin victima).
	# (26/11, el jefe: "el Oportunista no se queda mirando al enemigo") EN EL MAPA, de donde estan AHORA: la de cuando se
	# planeo el golpe era de antes de moverse (el salto a la espalda, el paso, la carga) y le giraba al lado contrario.
	var dir_v: Vector2 = p.get("dir_v", Vector2.ZERO)
	if dir_v != Vector2.ZERO and p.has("bv"):
		var ra: Rect2 = _fx._rect_mapa(p["bloque"])
		var rv: Rect2 = _fx._rect_mapa(p["bv"])
		if ra.has_area() and rv.has_area() and (rv.get_center() - ra.get_center()).length() >= 1.0:
			dir_v = (rv.get_center() - ra.get_center()).normalized()
	_fx._dir_gesto[p["bloque"]] = dir_v
	_fx.gesto_iniciado.emit(p["bloque"], int(p["dir8"]),
		dur_anim / maxf(_fx.escala_tiempo, 0.01), StringName(anim), mano)


# ============================================================
#  ENCAJAR EL GOLPE
# ------------------------------------------------------------
# Lo que dura la sacudida del que recibe, en tiempo de animacion. Es la duracion NATURAL de la
# animacion 'encaje' de los generadores (4 marcos a 18 fps); ponerla aqui tambien es lo que permite
# que un bicho cuyo horneado no la traiga no cambie de ritmo.
const T_ENCAJE := 0.22
# Dos golpes a la misma victima mas juntos que esto cuentan como uno. Sin esto, una habilidad de
# area que reparte ocho impactos en el MISMO frame reiniciaria la animacion ocho veces y lo que se
# veria es el primer fotograma congelado. Una racha del Frenesi va muy por encima de este hueco, asi
# que sus seis mordiscos siguen siendo seis sacudidas -- que es justo lo que hay que poder leer.
const ENCAJE_HUECO_MIN := 0.06


# UN GOLPE ATERRIZA sobre alguien. Se llama desde el bucle de la cola, en el instante exacto en que
# sale el numero -- o sea el mismo que ya usan el flash y la sacudida de la figura.
func _encajar(ev: Dictionary) -> void:
	# Un golpe esquivado no se encaja: no le ha dado. Es la misma condicion que ya se salta la
	# sacudida y el flash mas abajo.
	if bool(ev["evadido"]):
		_fx.esquiva_vista.emit(ev)
		return
	_fx.impacto_visto.emit(ev)
	var pv: Control = _fx._visual(ev["bv"])
	if pv == null:
		return
	if _fx._ult_encaje.has(pv) and _fx._t - float(_fx._ult_encaje[pv]) < ENCAJE_HUECO_MIN:
		return
	_fx._ult_encaje[pv] = _fx._t
	# EN SEGUNDOS REALES, igual que los gestos: quien reproduce la animacion corre con el reloj del
	# motor y no con el nuestro. A velocidad x2 la pelea va al doble y la sacudida tambien.
	_fx.golpe_encajado.emit(ev["bv"], T_ENCAJE / maxf(_fx.escala_tiempo, 0.01))


# LO QUE LE FALTA AL PRIMER GOLPE del gesto de 'bloque', en SEGUNDOS REALES (-1 si no tiene gesto en curso). Lo pide el
# salto del mapa (CombatTactico._on_gesto_desliz) para CAER justo cuando pega: la duracion del aviso no le vale (en el
# Reventon es solo el coger aire antes de despegar; en el Frenesi de la rata, toda su animacion). 07/10, su aviso: "primero
# aparece el efecto y el daño y luego saltan".
func t_al_impacto(bloque: Dictionary) -> float:
	for p in _fx._gestos:
		if is_same(p["bloque"], bloque):
			return maxf(float(p["t_imp"]) - _fx._t, 0.0) / maxf(_fx.escala_tiempo, 0.01)
	return -1.0


# Y LO QUE LE FALTA AL ULTIMO (la vuelta del Picado tiene que esperar a su ultimo mordisco, no salir tras el segundo).
func t_al_ultimo_golpe(bloque: Dictionary) -> float:
	for p in _fx._gestos:
		if is_same(p["bloque"], bloque):
			var golpes: Array = p.get("golpes", [])
			var t_ult: float = float(golpes.back()) if not golpes.is_empty() else float(p["t_imp"])
			return maxf(t_ult - _fx._t, 0.0) / maxf(_fx.escala_tiempo, 0.01)
	return -1.0


func _cerrar_gestos() -> void:
	for p in _fx._gestos:
		if not bool(p["fin_lanzado"]):
			p["fin_lanzado"] = true
			_fx.gesto_terminado.emit(p["bloque"])
	_fx._gestos.clear()


# UN FRAME de los gestos en curso. Escribe en los MISMOS diccionarios que el bucle de la cola y con
# la MISMA clave (el Control que devuelve _visual), porque quien los consume es el mismo _aplicar.
func _aplicar_gestos(mov: Dictionary, esc: Dictionary, zorden: Dictionary) -> void:
	for p in _fx._gestos:
		var v: Control = p["actor"]
		if v == null or not is_instance_valid(v):
			continue
		var t_ini: float = float(p["t_ini"])
		var t_imp: float = float(p["t_imp"])
		var t_fin: float = float(p["t_fin"])
		# EL AVISO AL SPRITE, en los dos flancos. En segundos REALES: quien reproduce la animacion
		# corre con el reloj del motor, no con el nuestro (ver escala_tiempo).
		if not bool(p["ini_lanzado"]) and _fx._t >= t_ini:
			p["ini_lanzado"] = true
			# El SALTO solo anima hasta que despega: a partir de ahi lo que se ve es el cuerpo
			# hinchado volando, y ya no hay nada que deformar.
			var hasta: float = float(p.get("t_aire", t_fin))
			_avisar_gesto(p, hasta - t_ini)
		# UNA VEZ POR GOLPE. La rata muerde seis veces en un Frenesi, asi que su gesto se repite
		# seis veces; sin esto atacaba una y se quedaba quieta mientras caian los otros cinco.
		var golpes: Array = p.get("golpes", [])
		var sig: int = int(p.get("sig", 0))
		# EN EL MAPA el aviso de cada golpe sale lo que tarda el arma en tocar ANTES del golpe (la daga
		# repite su tajo en cada puñalada: avisado en el golpe, el tajo llegaba tarde).
		var adel: float = 0.0
		if _fx.rect_en_mapa.is_valid() and sig > 0 or bool(p.get("tras_suelo", false)):
			adel = float(Mod._TGestosSdf.impacto_o(_anim_golpe(p, sig), Mod.IMPACTO_ANIM_MAPA.get(_anim_golpe(p, sig), 0.0)))
		if sig < golpes.size() and _fx._t >= float(golpes[sig]) - adel:
			p["sig"] = sig + 1
			# El primero ya lo lanzo el arranque de arriba (salvo la bomba: su arranque fue tirarla).
			if sig > 0 or bool(p.get("tras_suelo", false)):
				var hueco: float = float(golpes[sig]) - float(golpes[sig - 1]) if sig > 0 else 0.3
				_avisar_gesto(p, hueco, true, sig)
		if not bool(p["fin_lanzado"]) and _fx._t >= t_fin:
			p["fin_lanzado"] = true
			_fx.gesto_terminado.emit(p["bloque"])
		if _fx._t < t_ini or _fx._t > t_fin:
			continue
		match int(p["tipo"]):
			AbilityData.Gesto.VIAJE:
				var d: Vector2 = p["destino"]
				var u: float = 0.0
				if _fx._t < t_imp:
					# YENDO: arranca despacio y llega lanzado (u*u), igual que la embestida corta.
					u = (_fx._t - t_ini) / maxf(t_imp - t_ini, 0.001)
					u = u * u
				else:
					# VOLVIENDO a su sitio, sin prisa: el golpe ya esta dado.
					var w: float = (_fx._t - t_imp) / maxf(t_fin - t_imp, 0.001)
					u = 1.0 - w * w
				mov[v] = d * u
				# Mientras esta fuera de su fila se dibuja por delante de todo el mundo, o pasaria
				# por DEBAJO de las figuras de enfrente (su banda esta antes en el arbol).
				if u > 0.02:
					zorden[v] = Z_VIAJE

			AbilityData.Gesto.SALTO:
				var dd: Vector2 = p["destino"]
				var t_aire: float = float(p["t_aire"])
				var crece: float = float(p["crece"])
				if _fx._t < t_aire:
					# COGIENDO AIRE, en su sitio: no se mueve y va hinchandose. Lo que se ve
					# deformarse es la animacion 'inflar'; esto es el tamaño.
					#
					# TERMINA DE HINCHARSE ANTES DE DESPEGAR: el inflado se completa en la primera
					# parte (INFLADO_TRAMO) y el resto se queda quieto y ya gordo, cogiendo impulso.
					# Repartido por toda la fase -y encima con una curva que acelera al final- lo
					# que se veia era al bicho hinchandose MIENTRAS saltaba, que no es la idea:
					# primero se hincha en su sitio, y luego salta.
					var a: float = (_fx._t - t_ini) / maxf(t_aire - t_ini, 0.001)
					var k: float = clampf(a / INFLADO_TRAMO, 0.0, 1.0)
					k = 1.0 - (1.0 - k) * (1.0 - k)   # rapido al principio y asentandose al final
					esc[v] = Vector2.ONE.lerp(Vector2.ONE * crece, k)
				elif _fx._t < t_imp:
					# EN EL AIRE: sube y cruza a la vez, cayendo sobre el centro de lo que alcanza.
					var c: float = (_fx._t - t_aire) / maxf(t_imp - t_aire, 0.001)
					# Parabola: sube al principio y baja de golpe al final, que es lo que hace que
					# se lea "se ha dejado caer" y no "ha planeado".
					var salto: float = SALTO_ALTURA * sin(PI * c) * -1.0
					mov[v] = Vector2(dd.x * c, dd.y * c * c + salto)
					esc[v] = Vector2.ONE * crece
					zorden[v] = Z_VIAJE
				else:
					# APLASTADO encima y volviendo. Se queda hinchado mientras aplasta y se recoge.
					var w2: float = (_fx._t - t_imp) / maxf(t_fin - t_imp, 0.001)
					mov[v] = dd * (1.0 - w2 * w2)
					esc[v] = Vector2.ONE.lerp(Vector2.ONE * crece, 1.0 - w2)
					zorden[v] = Z_VIAJE


# LA HUELLA de un puñado de impactos: de donde a donde llega lo que alcanzan, en X. 'idx' son
# posiciones dentro de la cola.
#
# Sale de aqui y no de dos cuentas parecidas porque lo miran DOS cosas que tienen que coincidir: lo
# ancho que se pinta un efecto de area (una ola, un chillido) y lo que tiene que hincharse el que se
# deja caer encima. Con dos cuentas por separado, el cuerpo del Rey Slime y su salpicadura acabarian
# midiendo distinto el dia que alguna de las dos cambie.
#
# Se mide el HUECO reservado de cada objetivo y no su figura: la figura es mas estrecha que su
# sitio, y con ella el area se quedaba corta por los lados.
func _huella(idx: Array) -> Dictionary:
	var izq: float = INF
	var der: float = -INF
	for i in idx:
		var b: Dictionary = _fx._cola[i]["bv"]
		if _fx._visual(b) == null:
			continue
		var c: Vector2 = _fx._punto(b)
		var w: float = _fx._ancho_tarjeta(b)
		izq = minf(izq, c.x - w * 0.5)
		der = maxf(der, c.x + w * 0.5)
	if izq > der:
		return {"izq": 0.0, "der": 0.0, "centro": 0.0, "ancho": 1.0}
	return {"izq": izq, "der": der, "centro": (izq + der) * 0.5,
		"ancho": maxf(der - izq, 1.0)}


# ¿Este impacto lleva un gesto propio que sustituya a la embestida de siempre? AUTO (-1) y PASO
# dejan que mande la regla de _CUERPO_A_CUERPO; los demas se hacen cargo ellos.
func _gesto_manda(ev: Dictionary) -> bool:
	var g: int = int(ev.get("gesto", -1))
	return g >= 0 and g != AbilityData.Gesto.PASO

func _marcar_efectos_de_grupo() -> void:
	var por_tanda: Dictionary = {}   # "tanda:estilo" -> [indices de la cola]
	for i in _fx._cola.size():
		var es: int = int(_fx._cola[i].get("estilo", Mod.Estilo.MELEE))
		if not Mod._ESTILOS_DE_GRUPO.has(es):
			continue
		# La clave lleva el ESTILO: si en una misma tanda cayeran una ola y un splat, cada uno tiene
		# que quedarse con su propia portadora.
		var k: String = "%d:%d" % [int(_fx._cola[i].get("tanda", 0)), es]
		if not por_tanda.has(k):
			por_tanda[k] = []
		(por_tanda[k] as Array).append(i)
	for k in por_tanda:
		var idx: Array = por_tanda[k]
		var izq: float = INF
		var der: float = -INF
		var portadora: int = -1
		for i in idx:
			var b: Dictionary = _fx._cola[i]["bv"]
			if _fx._visual(b) == null:
				continue
			# La portadora es la de MAS A LA IZQUIERDA: da igual cual sea mientras sea estable, pero
			# asi el centro cae donde tiene que caer aunque solo haya una.
			if portadora < 0 or _fx._punto(b).x < _fx._punto(_fx._cola[portadora]["bv"]).x:
				portadora = i
		if portadora < 0:
			continue
		for i in idx:
			if i != portadora:
				_fx._cola[i]["sin_dibujo"] = true
		var h: Dictionary = _huella(idx)
		_fx._cola[portadora]["ancho_grupo"] = h["ancho"]
		_fx._cola[portadora]["centro_grupo"] = h["centro"]
