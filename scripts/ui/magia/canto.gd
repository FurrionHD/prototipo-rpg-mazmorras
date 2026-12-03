# ============================================================
# EL CANTO: el test de frases, pedir sitio, recitar, responder y cancelar
# (tema de combat_magia.gd: combat.magia.canto; llega a el por _mag)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _mag:
	get: return _pantalla.magia


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# Magia (KAN-56): nº de opciones del test de recitado (a/b/c/d). El maná se recupera
# PEGANDO (_ganar_mana_golpe) y GANANDO el combate (_end): ya no hay goteo por turno,
# salvo el que aporte el arma magica (mp_regen_turno).
const N_OPCIONES_TEST := 4
# Las FRASES del recitado van a DOS columnas (las acciones y los submenus van a tres): lo que llevan
# dentro es una frase entera, no el nombre corto de un hechizo.
const COLUMNAS_FRASES := 2


# Muestra el test tipo examen para la frase idx del hechizo en curso.
func _mostrar_test(idx: int) -> void:
	var correcta: String = _pantalla._cast_spell.frases[idx]
	var opciones := SpellBook.opciones_test(correcta, _otras_frases_equipadas(), N_OPCIONES_TEST)
	# MULTI: si el que recita es el personaje de OTRO, el examen se le pone a EL. Las opciones se
	# sortean aqui (soy quien lleva la pelea) y el responde con el TEXTO que eligio; quien decide
	# si acerto sigo siendo yo, asi que la validacion no se va de esta maquina.
	var dueno: int = int(_pantalla.salidas._dueno_aliado.get(_pantalla._player, 0))
	# ¿SIGUE EN LA PELEA? Mismo guardia que en _pedir_accion_del_turno: pedirle la frase a quien ya
	# se fue es esperar para siempre. Aqui faltaba, y el que se iba A MEDIO RECITAR no entraba por
	# aquel camino (el conjuro en curso se atiende antes), asi que colgaba la pelea igual.
	# Caido de la red (en su rato de cortesia): no puede recitar, asi que el conjuro se deja y juega solo.
	if dueno != 0 and Net.peleas.esta_caido(dueno):
		_mag.estado_magia._limpiar_casteo()
		_pantalla._update_hp()
		_pantalla.salidas.turno_automatico()
		return
	if dueno != 0 and not Net.peleas.esta_en_mi_pelea(dueno, _pantalla.pelea):
		_pantalla.salidas.sacar_a(dueno)
		return
	if dueno != 0:
		_pantalla.submenus._ocultar_cajas()
		_pantalla._set_log("🔮 %s recita %s (%d/%d). Esperando..." % [
			_pantalla._player.nombre, _pantalla._cast_spell.nombre, idx + 1, _pantalla._cast_spell.longitud()], "a")
		_pantalla.espejo.peticiones_red._pedir_a_remoto(dueno, {"tipo": "frase", "idx": idx, "opciones": opciones,
			"nombre": _pantalla._cast_spell.nombre, "largo": _pantalla._cast_spell.longitud(),
			"apuntar": _ruta_si_falta_sitio()})
		return
	var sp: SpellData = _pantalla._cast_spell
	if _falta_sitio():
		_pedir_sitio(sp, func(p: Vector2) -> void:
			_pantalla._casteos[_pantalla._player]["punto"] = p
			_pintar_test(idx, opciones, sp.nombre, sp.longitud(), correcta))
		return
	_pintar_test(idx, opciones, sp.nombre, sp.longitud(), correcta)


# ¿ESTE CONJURO ENTRO EN LA PELEA SIN SITIO? (cargado sin apuntar o interrumpido a media frase, en el mapa; 04/11). Los
# de dentro se apuntan al elegirlos, asi que solo les pasa a estos. Los que van a uno de los tuyos no se apuntan al suelo.
func _falta_sitio() -> bool:
	var k: Dictionary = _pantalla._casteos.get(_pantalla._player, {})
	var spell = k.get("spell")
	return spell is SpellData and not (k.get("punto") is Vector2) \
		and _pantalla.turno_mapa.hechizos_mapa.usa_huella_hechizo(spell) and not (spell as SpellData).forma_a_aliados


# Lo que viaja al dueño del conjuro: la ruta del hechizo a apuntar ("" = ya tiene sitio). La ruta y no un si/no: en su
# espejo puede no haber llegado aun el circulo que le diria que hechizo es.
func _ruta_si_falta_sitio() -> String:
	return String(_pantalla._cast_spell.resource_path) if _falta_sitio() else ""


func _pedir_sitio(spell: SpellData, al_elegir: Callable) -> void:
	_pantalla.submenus._ocultar_cajas()
	_pantalla._set_log("🔮 Elige dónde cae %s." % spell.nombre, "a")
	_pantalla.turno_mapa.hechizos_mapa.apuntar_sitio(spell, _pantalla._player, al_elegir)


# Pinta el examen de UNA frase. Vale igual para la pantalla que lleva la pelea y para un espejo al
# que se lo han pedido: la unica diferencia es que en el espejo no se sabe cual es la correcta (la
# valida el anfitrion), asi que se le pasa "".
func _pintar_test(idx: int, opciones: Array, nombre: String, largo: int, correcta: String) -> void:
	_pantalla.submenus._ocultar_cajas()
	for c in _pantalla._cast_box.get_children():
		c.queue_free()
	# En REJILLA, como los hechizos y las habilidades, y del mismo alto que ellos: cuadradas y
	# pegadas unas a otras. Una por fila dejaba cuatro tiras largas y bajas que no se parecian a
	# nada de lo demas. DOS columnas y no tres (COLUMNAS_ACCION): aqui dentro va una FRASE entera,
	# no el nombre corto de un hechizo.
	_pantalla._cast_box.add_theme_constant_override("separation", 12)
	# (01/12, el jefe: "unas veces 4 filas y otras 2x2, full random") SIEMPRE A DOS: antes, si la frase mas larga no cabia a
	# dos columnas se pasaba a UNA, y como las frases salen al azar, la forma del examen tambien. Ahora la que no cabe en una
	# linea BAJA A DOS dentro de su boton (con la letra un poco mas pequeña), sin recortar: recortada no se puede leer y la
	# eliges a ciegas (ver SpellBook.columnas_para_frases, que ahora solo dice si hace falta partirlas).
	var cols: int = COLUMNAS_FRASES
	var largas: bool = SpellBook.columnas_para_frases(opciones, _pantalla.submenus._panel_acciones.size.x,
		_pantalla._cast_box.get_theme_default_font(), 17, COLUMNAS_FRASES) < COLUMNAS_FRASES
	var grid := _pantalla.submenus._rejilla_submenu(_pantalla._cast_box, cols)
	var letras := ["a", "b", "c", "d", "e", "f"]
	for i in opciones.size():
		var b := Button.new()
		b.text = "%s)  %s" % [letras[i], opciones[i]]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, _pantalla.submenus.ALTO_BOTON_ACCION)
		b.add_theme_font_size_override("font_size", 15 if largas else 17)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if largas else TextServer.AUTOWRAP_OFF
		b.clip_text = not largas
		b.pressed.connect(_responder_frase.bind(String(opciones[i]), correcta))
		grid.add_child(b)
	var filas: int = ceili(opciones.size() / float(cols))
	var alto: float = filas * _pantalla.submenus.ALTO_BOTON_ACCION + (filas - 1) * 10.0
	# ECHARSE ATRAS: solo en la PRIMERA frase. En cuanto has recitado una ya no se puede (el conjuro
	# esta en marcha), asi que el boton ni se pinta. Y aqui no se pierde nada: el maná se cobra al
	# soltar el hechizo o al fallar, nunca al empezar (ver _elegir_hechizo).
	if idx == 0:
		var volver := Button.new()
		volver.text = "◄ Volver (aún no has recitado nada)"
		volver.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		volver.custom_minimum_size = Vector2(0, _pantalla.submenus.ALTO_BOTON_VOLVER)
		volver.add_theme_font_size_override("font_size", 18)
		volver.pressed.connect(_cancelar_casteo)
		_pantalla._cast_box.add_child(volver)
		alto += 12.0 + _pantalla.submenus.ALTO_BOTON_VOLVER
	_pantalla.submenus._alto_panel(alto)
	_pantalla._cast_box.visible = true
	_pantalla._set_log("🔮 %s — recita la frase %d/%d:" % [nombre, idx + 1, largo], "a")
	_pantalla.submenus._ocultar_log()   # las frases ocupan el sitio del historial


# ESPEJO: me toca recitar una frase de MI personaje. El examen lo ha sorteado el anfitrion.
func recitar_frase(idx: int, opciones: Array, nombre: String, largo: int, seq: int = 0, apuntar: String = "") -> void:
	if not _pantalla._espejo:
		return
	if seq != 0 and seq == _pantalla.espejo.volcado_red._seq_contestada:
		_pantalla._traza_add("me repiten la frase #%d, que YA conteste: la ignoro" % seq)
		return
	if seq != 0:
		_pantalla.espejo.volcado_red._seq_espejo = seq
	# Repeticion del anfitrion: si ya tengo el examen delante, no se re-sortea (ver turno_mio).
	if _pantalla._state == _pantalla.State.WAITING_PLAYER and _pantalla._cast_box != null and _pantalla._cast_box.visible:
		return
	if _pantalla._state == _pantalla.State.WAITING_PLAYER and _pantalla.turno_mapa.apuntado.esta_apuntando():
		return   # repeticion: ya estoy eligiendo el sitio
	_pantalla._traza_add("ME PIDEN LA FRASE %d (#%d) de %s" % [idx + 1, seq, nombre])
	_pantalla._state = _pantalla.State.WAITING_PLAYER
	if idx >= 0 and idx < _pantalla._aliados.size():
		_pantalla.turno_mapa.enfocar(_pantalla._aliados[idx])   # la camara, al que recita
	# Se quedo sin sitio al entrar en la pelea: primero el sitio y luego sigue por su frase. Viaja con la respuesta.
	var sp_a: SpellData = load(apuntar) as SpellData if apuntar != "" else null
	if sp_a != null:
		_pedir_sitio(sp_a, func(p: Vector2) -> void:
			_punto_canto = p
			_pintar_test(idx, opciones, nombre, largo, ""))
		return
	_pintar_test(idx, opciones, nombre, largo, "")


# (20/11) La luna llena del set Noche de luna ya dio su frase de mas en este turno (Combatant -> su turnos_luna).
var _luna_extra: Dictionary = {}

# ESPEJO: el sitio elegido antes de seguir recitando, hasta que salga con la respuesta a la frase.
var _punto_canto: Variant = null


# Frases de los OTROS hechizos equipados (para nutrir los distractores del test).
func _otras_frases_equipadas() -> Array:
	var pool: Array = []
	for spell in _pantalla._player.spells:
		if spell != _pantalla._cast_spell:
			for f in spell.frases:
				pool.append(f)
	return pool


# Responde una frase del test: acierto -> avanza; fallo -> backfire.
func _responder_frase(elegida: String, correcta: String) -> void:
	if _pantalla._state != _pantalla.State.WAITING_PLAYER:
		return
	# ESPEJO: no se si he acertado (la frase correcta no viaja: la comprueba el anfitrion).
	if _pantalla._espejo:
		var resp_f: Dictionary = {"tipo": "frase", "texto": elegida}
		if _punto_canto is Vector2:
			resp_f["punto"] = [(_punto_canto as Vector2).x, (_punto_canto as Vector2).y]
			_punto_canto = null
		_pantalla.espejo.volcado_red._responder_al_anfitrion(resp_f)
		return
	if elegida == correcta:
		# LA FRASE QUE SE HA DICHO, al registro: en el de todos, porque esto corre en quien lleva la pelea
		# (tambien cuando la eligio otro desde su espejo) y le llega a los demas con la instantanea.
		_pantalla._set_log("🗣️ %s recita: «%s» ✓" % [_pantalla._player.nombre, elegida])
		# (06/11) Y se guarda: la ficha del registro de cuando se lance (o se pierda) dice las frases que dijo.
		_mag.estado_magia._dichas[_pantalla._player] = (_mag.estado_magia._dichas.get(_pantalla._player, []) as Array) + [elegida]
		# (12/11) EL SET CONCENTRACION: una carga mas por cada frase bien dicha (hasta su tope).
		_mag.estado_magia.concentrar(_pantalla._player)
		# La Magia NO se entrena por frase (solo al LANZAR, en _disparar_hechizo), para
		# que la ganancia sea predecible y no se cuente doble.
		_pantalla._cast_index += 1
		# oculto de Encantamiento rapido. La ficha se saca AQUI y no dentro: el que recita es quien
		# tiene el turno en este instante, y _player se presta y se devuelve en otras ramas.
		Game.contadores.contar_frase_recitada(_pantalla._pj_de_magia(_pantalla._player, "recitar " + _pantalla._cast_spell.nombre))
		if _pantalla._cast_index < _pantalla._cast_spell.longitud():
			_pantalla._set_log("✓ Frase correcta. Sigue en el próximo turno.", "x")
		else:
			_pantalla._set_log("✓ ¡Conjuro completo! Se puede lanzar en el próximo turno.", "x")
		_pantalla._player.regen_energy(_pantalla.acciones.ATTACK_ENERGY_REGEN)   # recitar es un turno basico: regenera energia (KAN-57)
		# Repinta el bloque: sin esto el chip del conjuro (ver _chips_de) se quedaba una frase
		# atrasado, porque los chips solo se rehacen desde aqui.
		_pantalla._update_hp()
		_pantalla.turno_jugador._fin_de_eleccion()
		# EL RETRASO DE LA MAGIA (06/10, su correccion: "no al elegirla, al decir la primera frase; asi no te comes el
		# medio turno por la cara"): elegirla y echarse atras no cuesta nada; al decir BIEN la primera frase se le echa
		# atras media barra (la siguiente tarda turno y medio), el mismo medio turno que pagan las habilidades. Una vez.
		if _pantalla._cast_index == 1 and _pantalla.retrasa_hechizo(_pantalla._cast_spell):
			_pantalla.retrasar_tras_frase(_pantalla._player)
		# (20/11) LA LUNA LLENA del set Noche de luna: ese turno recita DOS frases (una vez por turno). Si el hechizo es de
		# una sola frase, se lanza ese mismo turno. Por _mostrar_test/_mostrar_disparo: si es de otro jugador, se le pide a el.
		var yo: Combatant = _pantalla._player
		if yo.luna_dos_frases() and int(_luna_extra.get(yo, -1)) != yo.turnos_luna:
			_luna_extra[yo] = yo.turnos_luna
			if _pantalla._cast_index < _pantalla._cast_spell.longitud():
				_pantalla._set_log("🌕 La luna llena: %s recita otra frase este turno." % yo.nombre, "x")
				_pantalla._state = _pantalla.State.WAITING_PLAYER
				_mostrar_test(_pantalla._cast_index)
				return
			if _pantalla._cast_spell.longitud() == 1:
				_pantalla._set_log("🌕 La luna llena: %s lo lanza este mismo turno." % yo.nombre, "x")
				_pantalla._state = _pantalla.State.WAITING_PLAYER
				_mag.disparo_magia._mostrar_disparo()
				return
		_pantalla._state = _pantalla.State.ADVANCING
	else:
		_mag.estado_magia._backfire(elegida, correcta)


# ECHARSE ATRAS con el conjuro recien elegido, ANTES de recitar la primera frase. No cuesta maná (se
# cobra al soltarlo o al fallar, ver _elegir_hechizo) y NO gasta el turno: te devuelve al submenu de
# magia, por si el hechizo que has tocado no era el que querias.
#
# Con una frase ya recitada esto no se puede llamar: el boton solo se pinta con idx == 0
# (_pintar_test), y aun asi el anfitrion lo vuelve a comprobar antes de aplicarlo.
func _cancelar_casteo() -> void:
	if _pantalla._state != _pantalla.State.WAITING_PLAYER:
		return
	# ESPEJO: la decision es mia, pero el conjuro lo lleva el anfitrion. Se ocultan las cajas ANTES de
	# contestar: el menu de acciones que me devolvera viene por el mismo camino que una repeticion, y
	# los guardias de turno_mio / recitar_frase lo descartarian si aun tuviera los botones delante.
	if _pantalla._espejo:
		_punto_canto = null
		_pantalla.submenus._ocultar_cajas()
		_pantalla._set_log("Cancelando el conjuro...")
		_pantalla.espejo.volcado_red._responder_al_anfitrion({"tipo": "cancelar"})
		return
	if _pantalla._cast_spell == null or _pantalla._cast_index > 0:
		return
	_mag.estado_magia._limpiar_casteo()
	_pantalla._update_hp()   # se va el chip 🔮 del bloque: los chips solo se rehacen desde aqui
	_mag._accion_magia()
