# ============================================================
# ALIADOS Y PREPARACIONES: elegir aliado, empezar cargas y retrasos
# (tema de combat_habilidades.gd: combat.habilidades.aliados_hab; llega a el por _hab)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _hab:
	get: return _pantalla.habilidades


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


func _aliados_hab(ab: AbilityData) -> Array[Combatant]:
	var vivos: Array[Combatant] = _pantalla._aliados_vivos()
	if ab.excluye_al_lanzador():
		vivos.erase(_pantalla._player)
	return vivos


# Segundo paso de las habilidades que caen sobre UN ALIADO (Purificar, Égida menor): a quien.
# Mismo patron que el de los hechizos (_elegir_objetivo_aliado), pero en la caja de habilidades.
# Con un solo aliado en pie no se pregunta nada: va directa a el.
func _elegir_aliado_habilidad(ab: AbilityData) -> void:
	var vivos: Array[Combatant] = _aliados_hab(ab)
	if vivos.is_empty():
		return   # el boton ya sale apagado en este caso (ver el menu de habilidades)
	if vivos.size() == 1:
		_pantalla._hab_aliado = vivos[0]
		_hab._usar_habilidad(ab)
		return
	for c in _pantalla._ability_box.get_children():
		c.queue_free()
	var grid := _pantalla.submenus._rejilla_submenu(_pantalla._ability_box)
	for al in vivos:
		var b := TooltipButton.new()
		var estados: String = al.status_summary()
		b.text = "%s  (%.0f/%.0f ♥)" % [al.nombre, al.current_hp, al.max_hp]
		b.tooltip_text = "%s usa %s sobre %s.%s" % [_pantalla._player.nombre, ab.nombre, al.nombre,
			"\n\nAhora lleva: %s" % estados if estados != "" else "\n\nNo tiene ningún estado encima."]
		b.pressed.connect(func():
			_pantalla._hab_aliado = al
			_hab._usar_habilidad(ab))
		_pantalla.submenus._celda_submenu(b)
		grid.add_child(b)
	_pantalla.submenus._cerrar_submenu(_pantalla._ability_box, vivos.size(), _hab._accion_habilidad)
	_pantalla.submenus._ocultar_log()


# EL JUGADOR EMPIEZA A CARGAR. El turno se va en anunciarlo, y aturdirte te la interrumpe (ver
# _begin_player_turn).
#
# El OBJETIVO no se guarda, y ahora eso es literal: al llegar el turno de soltarla se le PREGUNTA a
# su dueño a quien (boton "Soltar X" + clic en el bloque, ver _pedir_soltar_carga). Dos turnos son
# muchos en una pelea y el bicho al que apuntabas puede estar muerto, asi que apuntar al empezar no
# valdria de nada; y en multi el _target_idx de esta pantalla no es el suyo.
func _empezar_carga_jugador(ab: AbilityData) -> void:
	_pantalla._player.charging = ab
	_pantalla._player.charge_left = ab.carga_turnos
	_pantalla._player.carga_golpes = 0   # (02/12) Rabia contenida: cuenta desde aqui
	# (02/12) LO VEN VENIR (Tajo del verdugo): los de su huella, al verle cargar, pierden barra.
	if ab.carga_retrasa > 0.0:
		var n_v: int = 0
		for o in _pantalla.turno_mapa.charcos.reparto_de_carga(_pantalla._player):
			var c: Combatant = o["c"]
			if c.is_alive() and _pantalla._gauge.has(c) and not c.plantado_por_muro() and not c.carne_plantado():
				_pantalla._gauge[c] = float(_pantalla._gauge[c]) - _pantalla.UMBRAL * ab.carga_retrasa
				n_v += 1
		if n_v > 0:
			print("[habilidad] lo ven venir: %d enemigo%s pierde%s barra" % [n_v, "" if n_v == 1 else "s", "" if n_v == 1 else "n"])
	var dicho_s: String = _hab.tiro.senalar(ab, _pantalla._player)   # (03/12) TODOS LO VEN (Disparo cargado)
	print("[habilidad] %s empieza a cargar %s (%d turno%s)" % [
		_pantalla._player.nombre, ab.nombre, ab.carga_turnos, "" if ab.carga_turnos == 1 else "s"])
	_pantalla._set_log(("⚡ %s se prepara para %s. Si queda Aturdido, se interrumpe. %s" % [_pantalla._player.nombre, ab.nombre,
		dicho_s]).strip_edges())
	# CON ARCO O BALLESTA, en el mapa se ve TENSAR: el aire se aprieta hacia el que carga (DistanciaAire.TENSA).
	if _pantalla._player.a_distancia:
		_pantalla.efectos._fx_golpe(_pantalla._player, _pantalla._player, 0.0, false, false, Elementos.Elemento.NINGUNO,
			CombatFX.Estilo.TENSA_ARCO, 1.3, true)
	_pantalla.turno_jugador._fin_de_eleccion()   # cierra la accion: oculta las cajas y repinta (aqui sale el chip ⚡)
	_pantalla.final_pelea._tras_accion_jugador_varios([])   # pasa el turno sin rematar a nadie: no ha habido golpe


# EL JUGADOR ELIGE UNA HABILIDAD Y SE LE ECHA ATRAS LA BARRA: sale al volver a llegar (_begin_player_turn ->
# _llega_retrasada). Con la huella pintada en el suelo, como las cargas, para que los demas la vean venir.
func _empezar_retraso_jugador(ab: AbilityData) -> void:
	_pantalla._player.charging = ab
	_pantalla._player.charge_left = 0
	_pantalla._player.retrasando = true
	_pantalla.echar_atras(_pantalla._player)
	print("[habilidad] %s prepara %s: sale al volver a llegar a la barra" % [_pantalla._player.nombre, ab.nombre])
	_pantalla._set_log("⏳ %s prepara %s. Si queda Aturdido, se interrumpe." % [_pantalla._player.nombre, ab.nombre])
	_pantalla.turno_jugador._fin_de_eleccion()   # cierra la accion: oculta las cajas y repinta (aqui sale el chip ⏳)
	_pantalla.final_pelea._tras_accion_jugador_varios([])
