# ============================================================
# CONTROL: desplazar, aturdir, interrumpir y avisar de inmunes
# (tema de combat.gd; llega a la capa por _pantalla)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/ui/combat.gd")

var _pantalla   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_pantalla = capa


# Aturdir/retrasar (armas contundentes). Golpe NORMAL que aturde = retraso PARCIAL de
# barra ATB (stagger, franja de abajo). Golpe CRITICO que aturde = ESTADO Aturdido
# (pierde su proximo turno, lo gestiona el motor de estados). Ver _aplicar_aturdir.
const ATB_STUN_MIN := 0.30   # retraso parcial minimo (fraccion de barra)
const ATB_STUN_MAX := 0.60   # retraso parcial maximo


# Aplica el aturdir a un objetivo y devuelve el texto para el log. Dos niveles (KAN-58):
#  - CRITICO -> aplica el ESTADO Aturdido (pierde su proximo turno, via el motor de
#    estados; se ve el 💫 en su etiqueta y lo gestiona el tick del turno).
#  - normal  -> retraso PARCIAL de barra ATB (stagger; pierde tempo, no el turno).
# LOS DESPLAZAMIENTOS (30/09, decision del usuario; plan stateless-sniffing-bentley). Que te muevan a la fuerza (un
# tiron, un empujon, que te atraiga un pozo, que te arrolle una carga):
#   GRANDE (>= DESPLAZA_CORTA px): te CORTA lo que estes cargando o recitando. NO es un aturdido: tu turno sigue
#          siendo tuyo, pero el ataque que preparabas se ha ido (el maná no se cobra: se paga al soltar).
#   PEQUEÑO: te RETRASA en la barra de accion, en proporcion (hasta DESPLAZA_ATB_MAX de barra).
# Vale igual para los dos bandos (ramas espejo): lo que te interrumpe a ti les interrumpe a ellos.
const DESPLAZA_CORTA := 24.0
const DERRIBO_BARRA := 0.5   # (01/12, el jefe) lo que pierde de barra el que cae Derribado
const DESPLAZA_ATB_MAX := 0.3

func desplazado(c: Combatant, px: float, quien: Combatant = null) -> String:
	if c == null or not c.is_alive():
		return ""
	if c.firme_cargando():   # (02/12) Firme en la carga (Tajo del verdugo): ni le mueven ni le cortan la carga
		return ""
	if c.plantado_por_muro() or c.carne_plantado():   # (03/12) al que no pueden mover, tampoco le retrasa el empujon
		return ""
	# IMPARABLE (el coloso): ni le mueven ni le cortan nada. Y se ve (01/10): se clava en el suelo (COLOSO_CLAVADO).
	if c.imparable:
		if absf(px) > 0.5:
			var f_c: int = Engine.get_process_frames()
			if int(_inmune_dicho.get(c, -1)) != f_c:
				_inmune_dicho[c] = f_c
				_pantalla.efectos._fx_golpe(quien if quien != null else c, c, 0.0, false, false, Elementos.Elemento.NINGUNO,
					CombatFX.Estilo.COLOSO_CLAVADO, 1.0, true)
		return ""
	if absf(px) > 0.5 and _pantalla._enemies.has(c):
		_pantalla.habilidades.tiro.garfios(c)   # (03/12) MOVERSE VA A DOLER (Virote de clavo); si cae, lo remata la accion
		if not c.is_alive():
			_pantalla.habilidades.tiro._dar_por_caido(c)
			return ""
	if absf(px) > 0.5:
		c.frenar_carga()   # moverla tambien la retrasa: una carga menos
	if absf(px) >= DESPLAZA_CORTA:
		return interrumpir(c, quien)
	if _pantalla._gauge.has(c) and absf(px) > 0.5:
		_pantalla._gauge[c] -= Mod.UMBRAL * DESPLAZA_ATB_MAX * clampf(absf(px) / DESPLAZA_CORTA, 0.0, 1.0)
		# Se VE (30/09): arrastre y polvo en los pies, "RETRASADO" y la estela de su ficha en la barra. El peso lleva
		# cuanto y hacia donde (0,5 + px / 48; px > 0 = hacia quien tira), que asi viaja al espejo.
		_pantalla.efectos._fx_golpe(quien if quien != null else c, c, 0.0, false, false, Elementos.Elemento.NINGUNO,
			CombatFX.Estilo.AVISO_RETRASO, 0.5 + clampf(px / (DESPLAZA_CORTA * 2.0), -0.5, 0.5), true)
	return ""


# Lo que lleva 'c' en la barra de accion (0..1): la barra de turnos lo usa para la estela del empujon.
func ratio_de(c: Combatant) -> float:
	return clampf(float(_pantalla._gauge.get(c, 0.0)) / Mod.UMBRAL, 0.0, 1.0)


# "INMUNE" sobre 'objetivo' (30/09): lo que le han echado no le prende por inmunidad (el chillon a la ceguera, el slime
# de fuego a la quemadura...). Una vez por fotograma y objetivo: un golpe con tres estados no lo dice tres veces.
var _inmune_dicho: Dictionary = {}

func aviso_inmune(objetivo: Combatant, lanzador: Combatant) -> void:
	if objetivo == null or not objetivo.is_alive():
		return
	var f: int = Engine.get_process_frames()
	if int(_inmune_dicho.get(objetivo, -1)) == f:
		return
	_inmune_dicho[objetivo] = f
	_pantalla.efectos._fx_golpe(lanzador if lanzador != null else objetivo, objetivo, 0.0, false, false, Elementos.Elemento.NINGUNO,
		CombatFX.Estilo.AVISO_INMUNE, 1.0, true)


# EL CONTROL CORTA AL INSTANTE (30/10, playtest: "en el instante en el que metes un cc deberia dejar de castear las
# habilidades y ataques de los enemigos, no cuando le llega el turno; incluso el miedo interrumpe los casteos aunque se
# limpie en su turno"). Antes la carga se cortaba al llegarle el turno al aturdido, y el miedo no la cortaba nunca. Ahora,
# en cuanto alguien que esta cargando, preparando (retraso) o conjurando tiene un control encima (StatusEffects.CONTROL:
# aturdido, miedo), lo pierde. Para los dos lados, enemigos y los tuyos. Se mira aqui y no en cada sitio que pone
# estados: por apply_status entran por muchas vias (golpes, habilidades, hechizos, contraataques, pasivas).
func _cortar_por_control() -> void:
	_pantalla.enemigos.rarezas.tick_escarabajo()
	for c in _pantalla._enemies + _pantalla._aliados:
		# (01/12, la maza) EL QUE CAE DERRIBADO pierde la mitad de su barra al caer (sin pasar del principio).
		if c != null and c.derribo_pendiente:
			c.derribo_pendiente = false
			if _pantalla._gauge.has(c):
				_pantalla._gauge[c] = maxf(0.0, float(_pantalla._gauge[c]) - Mod.UMBRAL * DERRIBO_BARRA)
				_pantalla.efectos._fx_golpe(c, c, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.AVISO_RETRASO, 0.5, true)
		# (01/12) y el Derribado tambien corta lo que preparaba, como el aturdido y el miedo (no le quita el turno).
		if c == null or not c.is_alive() or (c.charging == null and not _pantalla._casteos.has(c)) 				or not (c.aturdido() or c.has_status(StatusEffects.Id.DERRIBADO)):
			continue
		var linea: String = interrumpir(c, null, true)
		if linea != "":
			_pantalla._log_extra(linea)
			_pantalla._update_hp()


# Le corta a 'c' la carga o el conjuro que lleve (si lleva). Devuelve la linea del log ("" si no llevaba nada).
# 'por_control': se lo corta un aturdido o un miedo (_cortar_por_control), no un empujon.
func interrumpir(c: Combatant, quien: Combatant = null, por_control: bool = false) -> String:
	if c == null:
		return ""
	var que: String = ""
	var era_conjuro: bool = false
	if c.charging != null:
		que = c.charging.nombre
		c.charging = null
		c.charge_left = 0
		c.retrasando = false   # la que esperaba (RETRASO_HABILIDAD) tambien se pierde
		_pantalla.turno_mapa.ataque_enemigo.olvidar_carga(c)
	elif _pantalla._casteos.has(c):
		var sp = (_pantalla._casteos[c] as Dictionary).get("spell")
		que = (sp as SpellData).nombre if sp is SpellData else "el conjuro"
		era_conjuro = true
		# Su circulo se ROMPE (no se apaga sin mas), en todas las maquinas (circulos_para_red).
		_pantalla.turno_mapa.circulos_magicos.circulo_acaba(c, false, sp as SpellData)
		_pantalla._casteos.erase(c)
		_pantalla._update_hp()   # se va el chip del conjuro de su bloque
	if que == "":
		return ""
	print("[%s] %s INTERRUMPIDO: pierde %s" % ["control" if por_control else "desplazamiento", c.nombre, que])
	# Se VE (30/09): lo que cargaba salta en esquirlas y sale "¡INTERRUMPIDO!". El peso dice que era (1 carga, 0,5 conjuro).
	_pantalla.efectos._fx_golpe(quien if quien != null else c, c, 0.0, false, false, Elementos.Elemento.NINGUNO,
		CombatFX.Estilo.AVISO_INTERRUMPIDO, 0.5 if era_conjuro else 1.0, true)
	# (06/11) Del conjuro, lo que llevaba recitado y que NO cuesta maná (se paga al soltarlo).
	var cola: String = ""
	if era_conjuro:
		var dichas: String = _pantalla.magia.estado_magia.frases_txt(c)
		_pantalla.magia.estado_magia.olvidar_frases(c)
		cola = " Sin coste de maná." + (("  Llevaba: " + dichas) if dichas != "" else "")
	if por_control:
		return "💫 %s pierde %s: no puede seguir así.%s" % [c.nombre, que, cola]
	return "💢 %s sale despedido%s y pierde %s.%s" % [c.nombre, (" por " + quien.nombre) if quien != null else "", que, cola]


# 'arrastre' (23/11, arbol del basico del martillo): cuanto MAS atras echa el retraso (0,1 = un 10 % mas).
func _aplicar_aturdir(objetivo: Combatant, es_crit: bool, arrastre: float = 0.0) -> String:
	if es_crit:
		objetivo.apply_status(StatusEffects.Id.ATURDIDO)
		if objetivo.ultimo_control_cargas:   # (01/12) solo ha llenado parte de su barra
			return "  %s se marea (%s). 💫" % [_pantalla._etq(objetivo), objetivo.texto_barra(StatusEffects.Id.ATURDIDO)]
		return "  %s queda Aturdido y pierde su próximo turno. 💫" % _pantalla._etq(objetivo)
	# (30/11) PLANTADO (escudo grande, boton Defender): defendiendo, no hay quien le retrase.
	if (objetivo.defiende_boton and objetivo.fac_e("plantado") > 0.0 and randf() < objetivo.fac_e("plantado")) \
			or objetivo.carne_plantado() or objetivo.plantado_por_muro():
		return "  %s se queda plantado: no le mueven de su sitio en la barra." % _pantalla._etq(objetivo)
	objetivo.frenar_carga()   # retrasada: una carga menos (la arañas mutantes; aturdida ya va por apply_status)
	var f: float = randf_range(ATB_STUN_MIN, ATB_STUN_MAX) * (1.0 + arrastre)
	# Sin recorte a 0: si la barra ya estaba baja, el retraso debe notarse igual
	# (recortar a 0 lo dejaba igual que si no hubiera aturdido nada).
	# El has() NO es defensivo de adorno: a un muerto se le ha hecho erase de _gauge, y tocar
	# una clave que no existe la CREARIA -> volveria al orden de turnos y su marcador
	# reaparecia en la barra de accion. Un mazazo al cadaver no lo devuelve a la pelea.
	if _pantalla._gauge.has(objetivo):
		_pantalla._gauge[objetivo] -= Mod.UMBRAL * f
	return "  Retrasa a %s en la barra de turno. 💫" % _pantalla._etq(objetivo)
