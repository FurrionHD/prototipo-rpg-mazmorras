# ============================================================
# APUNTAR en el mapa: el primer clic, el segundo y cancelar
# (tema de combat_tactico.gd: combat.turno_mapa.apuntado; llega a el por _tm)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const Mod = preload("res://scripts/ui/combat_tactico.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


const CLAVE_RETIRADA := &"apuntando_retirada"
const CLAVE_RETIRADA_SITIO := &"apuntando_retirada_sitio"
const CLAVE_APUNTE := &"apuntando"
const CLAVE_APUNTE_ESCUDO := &"apuntando_escudazo"
var _hechizo_apuntado: Array = []       # [SpellData, aliado] mientras se apunta un hechizo


# ELEGIR A OTRO de los tuyos al soltarlo, porque al que iba ha huido de la pelea (30/10, el jefe). Se apunta como al
# elegirlo; al confirmar se lanza a ese (CombatMagia._disparar_hechizo con aliado).
var _reeligiendo: SpellData = null


# ELEGIR EL SITIO de un conjuro que entro en la pelea sin el (cargado sin apuntar, o interrumpido a media frase; 04/11,
# el jefe: "al entrar te deja apuntarla cuando llegue tu turno"). Se apunta como siempre y 'al_elegir' recibe el punto.
var _al_elegir_sitio: Callable = Callable()


# Pulsaste una habilidad con huella: a apuntar.
func apuntar(ab: AbilityData) -> void:
	if _pantalla._state != _pantalla.State.WAITING_PLAYER or not is_instance_valid(_tm._cuerpo):
		return
	_tm._apuntando = ab
	_tm._pillados_vistos = -1
	_tm._andando = false
	_pantalla.submenus._ocultar_cajas()
	_mostrar_volver()
	_refrescar_apunte(_raton_en_mundo())


# (10/11, tanda 4) LO QUE LA PROVOCACION DICE de lo que se apunta ahora: "" = vale, o la frase de por que no. Si a quien
# apunta le tiene provocado tu personaje florecido, lo que lance contra enemigos tiene que pillarle a EL (CombatPantalla.
# provocado_bloquea). Lo de los tuyos (curas, apoyos), lo que no toca a nadie y no es de daño (posturas) y el paso solo,
# libres. Los hechizos: los de ataque y los que debilitan.
var _sitio_hechizo: SpellData = null   # el conjuro recitado que se esta colocando (apuntar_sitio)

func _bloqueo_provocacion(ab: AbilityData) -> String:
	var sp: SpellData = _hechizo_apuntado[0] if not _hechizo_apuntado.is_empty() 		else (_sitio_hechizo if _al_elegir_sitio.is_valid() else null)
	return bloqueo_provocado(ab, _tm._quien, sp)


# Lo mismo sin la pantalla de apuntar, con el apunte que haya (el de tu clic, o el sellado que llega por red): la sala lo
# vuelve a mirar al recibir la accion (CombatEspejo). 'sp' = el hechizo, si es uno (su huella y si es de daño).
func bloqueo_provocado(ab: AbilityData, c: Combatant, sp: SpellData = null) -> String:
	if c == null or _pantalla.objetivos.provocador_mio(c) == null:
		return ""
	if sp != null:
		ab = _tm.hechizos_mapa.huella_hechizo(sp)
	if ab == null or ab.forma_a_aliados:
		return ""
	var ofensiva: bool = ab.dano_mult > 0.0
	if sp != null:
		ofensiva = sp.tipo == SpellData.TipoEfecto.ATAQUE or sp.tipo == SpellData.TipoEfecto.DEBUFF
		ab = _tm.hechizos_mapa.huella_hechizo(sp)
	# sin huella (un golpe a tu objetivo): tu objetivo ya es el (CombatPantalla._objetivo)
	if not _tm.formas_golpe.usa_huella(ab):
		return ""
	var rep: Array = _tm.formas_golpe.reparto_habilidad(ab, c).map(func(o): return o["c"])
	if rep.is_empty() and not ofensiva:
		return ""
	if ab.paso and int(_tm.deslices.plan_paso(ab, c)["modo"]) == Mod.Desliz.YA:
		return ""
	return _pantalla.provocado_bloquea(c, rep)


func _avisar_bloqueo() -> void:
	_tm._pillados_vistos = -1
	_refrescar_apunte(_raton_en_mundo())


func esta_apuntando() -> bool:
	return _tm._apuntando != null


func _refrescar_apunte(raton: Vector2) -> void:
	if _tm._apuntando == null or not is_instance_valid(_tm._cuerpo):
		return
	if _tm._eligiendo_retirada:
		_refrescar_retirada(raton)
		return
	var f = _tm.formas_golpe.forma_de(_tm._apuntando, _tm._quien, raton)
	var arena: ArenaCombate = _tm._arena()
	# EL ESCUDAZO (Guardia rota): su linea, dentro de la huella del tajo.
	var f_esc = _tm.formas_golpe.forma_escudazo(_tm._apuntando, _tm._quien, raton) if _tm._apuntando.forma_escudo_largo > 0.0 else null
	if arena != null:
		arena.poner_huella(CLAVE_APUNTE, f, _tm._apuntando.forma_nucleo)
		if f_esc != null:
			arena.poner_huella(CLAVE_APUNTE_ESCUDO, f_esc, 0.0, Mod._THuellasRed.COLOR_ESCUDAZO, "escudazo")
	# Y a los demas: si llevo la pelea la apunto en la lista que reparto; si soy espejo, se la mando.
	_tm.huellas_red._anotar_huella_red(_tm._quien, Mod._THuellasRed.CLASE_APUNTANDO, f, _tm._apuntando.forma_nucleo)
	_tm.huellas_red._anotar_huella_red(_tm._quien, Mod._THuellasRed.CLASE_ESCUDAZO, f_esc, 0.0)
	_tm.huellas_red._enviar_mi_huella(f, _tm._apuntando.forma_nucleo, f_esc)
	# MIRA HACIA DONDE APUNTA (lo pidio el usuario), pero solo QUIETO: andando manda la pose de andar
	# (ver _tick_moviendo). Su cuerpo es el de esta maquina, y su cara viaja con el, por el canal del
	# jugador.
	if not _tm._andando:
		_tm.gestos._animar(_tm._cuerpo, raton - _tm._cuerpo.global_position, false)
	# Cuantos pilla, en un letrero junto al boton de volver y NO en el registro: el registro viaja a
	# los demas jugadores, y cada movimiento del raton seria una linea en su pantalla.
	_tm.apunte = raton
	_tm._hay_apunte = true
	var aliados: Array = _tm.formas_golpe.aliados_de_huella(_tm._apuntando, _tm._quien) if _tm._apuntando.forma_a_aliados else []
	var n: int = aliados.size() if _tm._apuntando.forma_a_aliados else _tm.formas_golpe.reparto_habilidad(_tm._apuntando, _tm._quien).size()
	# EL PASO dice en que orden: no es lo mismo pegar e irte que llegar y pegar.
	var modo_paso: int = int(_tm.deslices.plan_paso(_tm._apuntando, _tm._quien)["modo"]) if _tm._apuntando.paso else -1
	# Andando no se puede soltar (ver _confirmar_apunte): el letrero lo dice. -2 = "estoy andando".
	var visto: int = -2 if _tm._andando else n + (modo_paso + 1) * 1000
	if _tm._apuntando.forma_a_aliados and not aliados.is_empty():
		visto += 100000 * (_pantalla._aliados.find(aliados[0]) + 1)
	var bloqueo: String = _bloqueo_provocacion(_tm._apuntando)
	if bloqueo != "":
		visto += 100000000
	if visto != _tm._pillados_vistos and is_instance_valid(_letrero):
		_tm._pillados_vistos = visto
		var pilla: String = "no alcanza a nadie" if n == 0 else ("alcanza a 1" if n == 1 else "alcanza a %d" % n)
		if _tm._apuntando.forma_a_aliados:
			if _tm._apuntando.objetivo_aliado == AbilityData.Objetivo.ALIADO:
				pilla = "elige a uno de los tuyos" if n == 0 else "a %s" % (aliados[0] as Combatant).nombre
			else:
				pilla = "no llega a ninguno de los tuyos" if n == 0 \
					else ("llega a 1 de los tuyos" if n == 1 else "llega a %d de los tuyos" % n)
		match modo_paso:
			Mod.Desliz.TRAS: pilla = "estocada y te apartas"
			Mod.Desliz.ANTES: pilla = "te acercas y estocada"
			Mod.Desliz.YA: pilla = "solo el paso"
		if bloqueo != "":
			pilla = bloqueo + " 💢"
		_letrero.text = ("%s: párate para lanzarla" % _tm._apuntando.nombre) if _tm._andando \
			else ("%s: %s.  Clic para elegir el sitio" % [_tm._apuntando.nombre, pilla]) if _al_elegir_sitio.is_valid() \
			else "%s: %s.  Clic para lanzarla · clic derecho para volver" % [_tm._apuntando.nombre, pilla]


# EL SEGUNDO CLIC DE ESCABULLIRSE: la huella del golpe se queda donde se confirmo; alrededor, hasta donde llega
# (ab.se_mueve) y un circulito donde acabarias con el raton ahi.
func _refrescar_retirada(raton: Vector2) -> void:
	var arena: ArenaCombate = _tm._arena()
	if arena != null:
		var pies: Vector2 = _tm.pies_de(_tm._quien)
		arena.poner_huella(CLAVE_RETIRADA, CombatFormas.circulo(pies, _tm._apuntando.se_mueve), 0.0, Mod._THuellasRed.COLOR_APUNTE, "mapa")
		var sitio: Vector2 = _tm.deslices.sitio_escabullirse(_tm._apuntando, _tm._quien, raton) + _tm.deslices._bajo_de(_tm._quien)
		arena.poner_huella(CLAVE_RETIRADA_SITIO, CombatFormas.circulo(sitio, _tm.radio_pisa(_tm._quien) + 2.0), 0.0,
			Mod._THuellasRed.COLOR_CARGA, "mapa")
	if is_instance_valid(_letrero):
		_letrero.text = "%s: clic donde te retiras tras los golpes · clic derecho para volver" % _tm._apuntando.nombre


func _confirmar_apunte() -> void:
	# HAY QUE ESTAR QUIETO para lanzarla (lo pidio el usuario): asi el personaje ya se ha girado hacia
	# donde golpea. Andando, el clic no hace nada (el letrero lo avisa).
	if _tm._andando:
		return
	# EL SEGUNDO CLIC DE ESCABULLIRSE: el sitio, y se lanza con el apunte del primero.
	if _tm._eligiendo_retirada:
		var ab_r: AbilityData = _tm._apuntando
		var golpe: Vector2 = _tm.apunte
		_tm.deslices.apunte_mueve = _raton_en_mundo()
		_tm._hay_apunte_mueve = true
		_dejar_de_apuntar()
		_tm.apunte = golpe
		_tm._hay_apunte = true
		_pantalla.habilidades._usar_habilidad(ab_r)
		return
	if _al_elegir_sitio.is_valid():
		_tm.hechizos_mapa.confirmar_sitio(_raton_en_mundo())
		return
	var ab: AbilityData = _tm._apuntando
	# (03/12) PIE EN EL ESTRIBO (Virote pesado): al moverte cuesta mas; si ya no te llega, no sale.
	if ab.coste_quieto > 0.0 and _hechizo_apuntado.is_empty() and not _al_elegir_sitio.is_valid() \
			and not _tm._quien.has_energy(_tm._quien.coste_hab(ab, 1)):
		_pantalla._set_log("%s se ha movido y ya no le llega la energía para %s." % [_tm._quien.nombre, ab.nombre], "a")
		return
	# LAS DE UNO DE LOS TUYOS (Escolta, Muro) no se lanzan al aire: sin nadie debajo, el clic no hace nada.
	if ab.forma_a_aliados and ab.objetivo_aliado == AbilityData.Objetivo.ALIADO \
			and _tm.formas_golpe.aliados_de_huella(ab, _tm._quien).is_empty():
		return
	# (10/11) PROVOCADO: lo que lances contra enemigos tiene que pillar a quien te provoco. Si no, no sale (lo dice el letrero).
	_tm.apunte = _raton_en_mundo()
	_tm._hay_apunte = true
	if _bloqueo_provocacion(ab) != "":
		_avisar_bloqueo()
		return
	# OTRO DE LOS TUYOS para un conjuro ya recitado (el suyo huyo): al que quede bajo la huella, y se lanza.
	if _reeligiendo != null:
		var otros: Array = _tm.formas_golpe.aliados_de_huella(ab, _tm._quien)
		if otros.is_empty():
			return
		_reeligiendo = null
		_dejar_de_apuntar()
		_pantalla.magia._disparar_hechizo(otros[0])
		return
	# UN HECHIZO: el sitio se queda sellado con el conjuro y se empieza a recitar.
	if not _hechizo_apuntado.is_empty():
		var hz: Array = _hechizo_apuntado
		var aliado_hz = hz[1]
		# A UNO DE LOS TUYOS (el Vendaje): sin nadie debajo el clic no hace nada; con alguien, va a ese.
		if ab.forma_a_aliados and ab.objetivo_aliado == AbilityData.Objetivo.ALIADO:
			var bajo: Array = _tm.formas_golpe.aliados_de_huella(ab, _tm._quien)
			if bajo.is_empty():
				return
			aliado_hz = bajo[0]
		_hechizo_apuntado = []
		_dejar_de_apuntar()
		_pantalla.magia._elegir_hechizo(hz[0], aliado_hz, _raton_en_mundo())
		return
	# ESCABULLIRSE: el golpe ya esta elegido (se queda pintado); falta el sitio adonde retirarse (segundo clic).
	if ab.se_mueve > 0.0:
		_tm.apunte = _raton_en_mundo()
		_tm._hay_apunte = true
		_tm._eligiendo_retirada = true
		_refrescar_retirada(_tm.apunte)
		return
	_dejar_de_apuntar()
	_tm.apunte = _raton_en_mundo()
	_tm._hay_apunte = true
	_pantalla.habilidades._usar_habilidad(ab)


func _cancelar_apunte() -> void:
	if _reeligiendo != null or _al_elegir_sitio.is_valid():
		return   # el conjuro ya esta en marcha: hay que elegir (no hay menu al que volver)
	# En el segundo clic de Escabullirse, el derecho vuelve al primero (a elegir el golpe), no al menu.
	if _tm._eligiendo_retirada:
		_quitar_retirada()
		_refrescar_apunte(_raton_en_mundo())
		return
	var era_hechizo: bool = not _hechizo_apuntado.is_empty()
	_hechizo_apuntado = []
	_dejar_de_apuntar()
	if era_hechizo:
		_pantalla.magia._accion_magia()   # de vuelta al menu de magia
	else:
		_pantalla.habilidades._accion_habilidad()   # de vuelta al menu de habilidades


# Quita lo pintado del segundo clic de Escabullirse (no el sitio ya elegido: ese viaja con la accion).
func _quitar_retirada() -> void:
	_tm._eligiendo_retirada = false
	var arena: ArenaCombate = _tm._arena()
	if arena != null:
		arena.quitar_huella(CLAVE_RETIRADA)
		arena.quitar_huella(CLAVE_RETIRADA_SITIO)


func _dejar_de_apuntar() -> void:
	if _tm._apuntando != null and _tm._quien != null:
		_tm.huellas_red._anotar_huella_red(_tm._quien, Mod._THuellasRed.CLASE_APUNTANDO, null, 0.0)
		_tm.huellas_red._anotar_huella_red(_tm._quien, Mod._THuellasRed.CLASE_ESCUDAZO, null, 0.0)
		_tm.huellas_red._enviar_mi_huella(null, 0.0)
	_tm._apuntando = null
	_quitar_retirada()
	var arena: ArenaCombate = _tm._arena()
	if arena != null:
		arena.quitar_huella(CLAVE_APUNTE)
		arena.quitar_huella(CLAVE_APUNTE_ESCUDO)
	if is_instance_valid(_boton_volver):
		_boton_volver.queue_free()
	_boton_volver = null
	if is_instance_valid(_letrero):
		_letrero.queue_free()
	_letrero = null


# Lo llama la pantalla desde su _input, ANTES que nada. true = el evento era del apuntado.
func input_apuntando(event: InputEvent) -> bool:
	if _tm._apuntando == null:
		return false
	if event is InputEventMouseMotion:
		_refrescar_apunte(_raton_en_mundo())
		return false   # el movimiento no se come: la ficha del que tienes debajo sigue funcionando
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		# Un clic sobre un BOTON (el de volver) es del boton, no del suelo.
		var bajo: Control = _pantalla.get_viewport().gui_get_hovered_control()
		if bajo is BaseButton:
			return false
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_confirmar_apunte()
			return true
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_cancelar_apunte()
			return true
	if event.is_action_pressed(&"cancelar"):
		_cancelar_apunte()
		return true
	return false


# El boton de volver: en tactil no hay clic derecho. UI provisional, como la pregunta de huir.
var _boton_volver: Button = null
var _letrero: Label = null

func _mostrar_volver() -> void:
	if is_instance_valid(_boton_volver):
		return
	_boton_volver = Button.new()
	_boton_volver.text = "↩ Volver"
	_boton_volver.focus_mode = Control.FOCUS_NONE
	_boton_volver.pressed.connect(_cancelar_apunte)
	_pantalla.add_child(_boton_volver)
	var util: Rect2 = Game.arena_mapa._rect_util_tactico()
	_boton_volver.position = Vector2(util.get_center().x - 60.0, util.end.y - 56.0)
	_boton_volver.custom_minimum_size = Vector2(120, 44)
	_letrero = Label.new()
	_letrero.add_theme_font_size_override("font_size", 18)
	_letrero.add_theme_color_override("font_outline_color", Color.BLACK)
	_letrero.add_theme_constant_override("outline_size", 6)
	_letrero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letrero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_letrero.size = Vector2(util.size.x, 28)
	_letrero.position = Vector2(util.position.x, util.end.y - 88.0)
	_pantalla.add_child(_letrero)


# Donde esta el raton EN EL MUNDO: la pantalla va en una capa aparte, pero el suelo lo pinta la
# camara, asi que se deshace su transformacion.
# SOLO HERRAMIENTAS (tools/simulador_peleas.gd, 19/11): el piloto automatico apunta aqui en vez de con el raton, y el resto
# del apuntado va por su camino de siempre. En el juego es siempre null.
var raton_simulado = null

func _raton_en_mundo() -> Vector2:
	if raton_simulado != null:
		return raton_simulado
	var vp: Viewport = _pantalla.get_viewport()
	return vp.get_canvas_transform().affine_inverse() * vp.get_mouse_position()


# EN EL ESPEJO, al contestar una habilidad: el punto al que apunte. [] si no hay.
# Con el segundo clic de Escabullirse, cuatro: el golpe y el sitio adonde se retira.
func apunte_para_red() -> Array:
	if not _tm._hay_apunte:
		return []
	return [_tm.apunte.x, _tm.apunte.y, _tm.deslices.apunte_mueve.x, _tm.deslices.apunte_mueve.y] if _tm._hay_apunte_mueve else [_tm.apunte.x, _tm.apunte.y]
