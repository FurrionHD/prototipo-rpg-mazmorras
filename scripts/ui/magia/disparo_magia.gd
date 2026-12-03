# ============================================================
# EL DISPARO: reapuntar, mostrar y disparar, conjuro listo y lanzar
# (tema de combat_magia.gd: combat.magia.disparo_magia; llega a el por _mag)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _mag:
	get: return _pantalla.magia


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# LO QUE SE CAMBIO AL LANZARLO (quien lleva la pelea): el punto arrastrado, RECORTADO al margen del conjuro desde donde
# se apunto (no se fia de lo que llega: turno_mapa.hechizos_mapa.punto_reapuntado), y otro de los tuyos si al que iba ha huido (solo
# entonces, y solo a uno que siga en la pelea). Si ha huido y nadie eligio (su dueño se cayo de la red), al primero
# de los tuyos que quede.
func aplicar_reapunte(punto_nuevo, aliado_nuevo: Combatant) -> void:
	if not _pantalla._casteos.has(_pantalla._player):
		return
	var k: Dictionary = _pantalla._casteos[_pantalla._player]
	var spell = k.get("spell")
	if not (spell is SpellData):
		return
	if punto_nuevo is Vector2 and k.get("punto") is Vector2:
		k["punto"] = _pantalla.turno_mapa.hechizos_mapa.punto_reapuntado(spell, _pantalla._player, k["punto"], punto_nuevo)
	elif punto_nuevo is Vector2 and _mag.canto._falta_sitio():
		# Entro sin sitio: es el primero que se elige. Hasta donde llega lo recorta su huella (forma_de), como siempre.
		k["punto"] = punto_nuevo
	if _aliado_huyo():
		var vivos: Array[Combatant] = _pantalla._aliados_vivos()
		if aliado_nuevo != null and vivos.has(aliado_nuevo):
			_pantalla._cast_aliado = aliado_nuevo
		elif not vivos.is_empty():
			_pantalla._cast_aliado = vivos[0]


# Turno de DISPARO: un unico boton para lanzar el hechizo ya recitado.
func _mostrar_disparo() -> void:
	# MULTI: el conjuro es de otro -> el boton va en SU pantalla (y alli puede reapuntar antes de
	# soltarlo, que para eso tiene los mismos bloques clicables).
	var dueno: int = int(_pantalla.salidas._dueno_aliado.get(_pantalla._player, 0))
	# Caido de la red: el conjuro ya recitado sale solo, sobre el objetivo de ahora (no se pierde).
	if dueno != 0 and Net.peleas.esta_caido(dueno):
		_mag._disparar_hechizo()
		return
	if dueno != 0 and not Net.peleas.esta_en_mi_pelea(dueno, _pantalla.pelea):
		_pantalla.salidas.sacar_a(dueno)   # ver _mostrar_test: se fue con el conjuro ya recitado
		return
	# CARGADO EN EL MAPA Y CON SU SITIO ELEGIDO (04/11, el jefe): "se tirara instant al llegar tu turno". Sin boton.
	var k_m: Dictionary = _pantalla._casteos.get(_pantalla._player, {})
	if bool(k_m.get("desde_mapa", false)) and k_m.get("punto") is Vector2:
		_mag._disparar_hechizo()
		return
	if dueno != 0:
		_pantalla.submenus._ocultar_cajas()
		_pantalla._set_log("%s tiene el conjuro listo. Esperando..." % _pantalla._player.nombre, "a")
		_pantalla.espejo.peticiones_red._pedir_a_remoto(dueno, {"tipo": "disparo", "nombre": _pantalla._cast_spell.nombre,
			"reelegir": _aliado_huyo(), "apuntar": _mag.canto._ruta_si_falta_sitio()})
		return
	if _mag.canto._falta_sitio():
		_mag.canto._pedir_sitio(_pantalla._cast_spell, func(p: Vector2) -> void: _disparar_en(p))
		return
	_pintar_disparo(_pantalla._cast_spell.nombre, _aliado_huyo())


# Lanza en 'p' el conjuro que entro sin sitio, en cuanto se elige.
func _disparar_en(p: Vector2) -> void:
	if _pantalla._espejo:
		_pantalla.espejo.volcado_red._responder_al_anfitrion({"tipo": "disparar", "obj": _pantalla._target_idx, "punto": [p.x, p.y]})
		return
	_pantalla._casteos[_pantalla._player]["punto"] = p
	_mag._disparar_hechizo()


# ¿El conjuro iba a uno de los tuyos que ha HUIDO de la pelea? (30/10, el jefe: "menos si se sale del combate al huir,
# que entonces te deja seleccionar a otro de los que esten dentro de la zona"). Solo quien lleva la pelea lo sabe.
func _aliado_huyo() -> bool:
	var spell: SpellData = _pantalla._cast_spell
	if not _pantalla.turno_mapa.hechizos_mapa.a_un_aliado(spell):
		return false
	# El guardado TAL CUAL: _cast_aliado ya devuelve al que lanza si el elegido huyo o cayo.
	var al = (_pantalla._casteos.get(_pantalla._player, {}) as Dictionary).get("aliado")
	return al is Combatant and (_pantalla._huidos.has(al) or not _pantalla._aliados.has(al))


# EL CONJURO LISTO de quien lo suelta en ESTA pantalla: [SpellData, punto apuntado o null]. Quien lleva la pelea lo
# tiene en _casteos; el espejo, en lo que le llega de los circulos (turno_mapa.circulos_magicos._casteos_red).
func _conjuro_listo() -> Array:
	if _pantalla._espejo:
		var v: Array = _pantalla.turno_mapa.circulos_magicos._casteos_red.get(_pantalla._player, [])
		return [v[0], v[2]] if v.size() >= 3 else [null, null]
	var k: Dictionary = _pantalla._casteos.get(_pantalla._player, {})
	return [k.get("spell"), k.get("punto")]


func _pintar_disparo(nombre: String, reelegir: bool = false) -> void:
	_pantalla.submenus._ocultar_cajas()
	# EN EL MAPA, al salir Lanzar: si iba a uno de los tuyos que huyo, a elegir a otro (y se lanza al elegirlo); si se
	# apunta en el suelo, su huella se puede ARRASTRAR un poco antes de lanzarla (turno_mapa.hechizos_mapa.empezar_recolocar).
	var listo: Array = _conjuro_listo()
	if reelegir and listo[0] is SpellData:
		var se_fue = (_pantalla._casteos.get(_pantalla._player, {}) as Dictionary).get("aliado")
		_pantalla._set_log("%s ya no está en la pelea: elige a otro de los tuyos para %s." % [
			(se_fue as Combatant).nombre if se_fue is Combatant else "Tu aliado", nombre], "a")
		_pantalla.turno_mapa.hechizos_mapa.reelegir_aliado(listo[0], _pantalla._player)
		return
	if listo[0] is SpellData and listo[1] is Vector2:
		_pantalla.turno_mapa.hechizos_mapa.empezar_recolocar(listo[0], _pantalla._player, listo[1])
	for c in _pantalla._cast_box.get_children():
		c.queue_free()
	var b := Button.new()
	b.text = "🔥 ¡Lanzar %s!" % nombre
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, _pantalla.submenus.ALTO_BOTON_ACCION)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(_mag._disparar_hechizo)
	_pantalla._cast_box.add_child(b)
	_pantalla.submenus._alto_panel(_pantalla.submenus.ALTO_BOTON_ACCION)
	_pantalla._cast_box.visible = true
	_pantalla._set_log("El conjuro está listo. ¡Lánzalo!%s" % (
		"  (Puedes arrastrar su huella un poco antes.)" if _pantalla.turno_mapa.hechizos_mapa.recolocando() else ""), "a")
	_pantalla.submenus._ocultar_log()   # el boton de disparo ocupa el sitio del historial


# ESPEJO: mi conjuro esta listo, el boton de lanzarlo va aqui.
func lanzar_conjuro(nombre: String, seq: int = 0, reelegir: bool = false, apuntar: String = "") -> void:
	if not _pantalla._espejo:
		return
	if seq != 0 and seq == _pantalla.espejo.volcado_red._seq_contestada:
		_pantalla._traza_add("me repiten el disparo #%d, que YA conteste: lo ignoro" % seq)
		return
	if seq != 0:
		_pantalla.espejo.volcado_red._seq_espejo = seq
	if _pantalla._state == _pantalla.State.WAITING_PLAYER and _pantalla._cast_box != null and _pantalla._cast_box.visible:
		return   # repeticion del anfitrion: ya tengo el boton delante
	if _pantalla._state == _pantalla.State.WAITING_PLAYER and _pantalla.turno_mapa.apuntado.esta_apuntando():
		return   # repeticion: ya estoy eligiendo el sitio
	_pantalla._traza_add("ME PIDEN EL DISPARO (#%d) de %s" % [seq, nombre])
	_pantalla._state = _pantalla.State.WAITING_PLAYER
	_pantalla.turno_mapa.enfocar(_pantalla._player)   # la camara, al que lo suelta
	var sp_a: SpellData = load(apuntar) as SpellData if apuntar != "" else null
	if sp_a != null:
		_mag.canto._pedir_sitio(sp_a, func(p: Vector2) -> void: _disparar_en(p))
		return
	_pintar_disparo(nombre, reelegir)
