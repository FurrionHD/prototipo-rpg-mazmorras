# ============================================================
# MORIR: morir el jugador y perder el botin
# ============================================================
extends Node


# --- MUERTE ---
# Que fraccion de la BOLSA se queda en la mazmorra al caer. Sigue siendo alto: es lo que hace que
# "¿subo a vender o bajo un piso mas?" sea una decision y no un tramite. Bajado del 0.8 al 0.7
# tras el playtest: perder cuatro de cada cinco cosas borraba la expedicion entera y desanimaba a
# bajar, que es justo lo contrario de lo que tiene que provocar.
const MUERTE_PERDIDA := 0.7
# (09/12, el jefe) CAER DENTRO DE LAS RUINAS (por lo que sea): se pierde TODO lo de la expedicion. Riesgo/recompensa.
# Quien estaba dentro lo dice la sala (net_ruinas.fraccion_de); su juego solo lo usa para contarte cuanto.
const RUINAS_PERDIDA := 1.0

# Aviso pendiente de enseñar al aparecer en el pueblo (el jugador acaba de pulsar
# "Continuar" para salir del combate: nada que se pinte en esa pantalla lo va a leer).
var mensaje_muerte: String = ""


# Has caido en la mazmorra: pierdes MUERTE_PERDIDA de lo que llevabas encima, despiertas en el pueblo
# curado y la expedicion se acaba (la mazmorra se repuebla). El DINERO, el EQUIPO y lo que ya
# tuvieras guardado en el Hogar no se tocan: el castigo es el botin de ESTA bajada.
func morir_jugador() -> void:
	Game.conjuros.olvidar_conjuro_cargado()
	if Game.arena_mapa.es_arena():
		Game.dev._caer_en_arena()
		return
	Game._muriendo = true
	# (04/12, SALA DUENA) El botin lo quita la SALA al saber que has caido (net_pisos._pedir_muerte). Cuantos son se sabe
	# ya (la cuenta es fija); cuales, lo sortea ella.
	var ruinas: bool = Net.ruinas != null and Net.ruinas.yo_dentro()
	var fr: float = RUINAS_PERDIDA if ruinas else MUERTE_PERDIDA
	var perdido: Array = [cuantos_se_pierden(Game.cristales, fr), cuantos_se_pierden(Game.bolsa, fr)] if Net.activo \
		else perder_botin_por_muerte(fr)
	var perdidos_c: int = int(perdido[0])
	var perdidos_d: int = int(perdido[1])

	# Despertais ENTEROS, todo el grupo: ya habeis pagado con el botin, no hace falta ademas un
	# paseo al altar con tres fichas a 1 de vida.
	for pj in Game.party:
		pj.current_hp = -1   # -1 = "a tope" (se rellena al vuelo)
		pj.herida_vacio = 0.0   # (13/12) en casa
		pj.current_mp = -1
		pj.stamina = -1
		pj.set_meta("sin_fuelle", false)
	Game.bolsa_pesca.limpiar_curas_pendientes()
	# (06/12) El Escudo de luz y la magia pagada los borra tambien la sala al caer (net_ficha.ha_caido): no hay que contarselo.
	if Net.activo:
		for pj in Game.party:
			Net.ficha.ya_lo_sabe(pj)

	# MULTIJUGADOR: caer es SALIR del piso, y hay que decirlo antes de desmontar la escena. Si no, te
	# vas siendo aun el dueño del piso y cada bicho, al morir con la escena, difunde su propia baja
	# (_exit_tree -> Net.enemigos.baja_enemigo): al compañero que se queda dentro se le vacia el piso entero
	# delante de las narices. Y ademas nadie recoge el relevo de la simulacion.
	#
	# La mazmorra COMPARTIDA no se olvida por que caiga uno: eso pasa cuando habeis caido TODOS (ver
	# Net.pisos._registrar_muerte). Va ANTES de olvidar_mazmorra, que es quien vacia la memoria local de la
	# que sale la foto que se le pasa al que sigue dentro.
	Net.pisos.morir_en_la_mazmorra()

	# Tu expedicion se acaba: vuelves al piso 1 y la mazmorra se olvida de lo que dejaste. En sesion
	# esto solo tira TU cache local (la mazmorra de verdad la lleva el host).
	Game.current_floor = 1
	Game.mapa_visto.olvidar_mazmorra()
	# Y PIERDES lo que cartografiaste esta expedicion: el mapa vuelve al baseline de cuando entraste.
	Game.mapa_visto.revertir_mapa_expedicion()

	mensaje_muerte = ("Has caído dentro de las ruinas. Te rescatan, pero allí no se salva nada: pierdes %d cristal%s y %d material%s." if ruinas
		else "Has caído en la mazmorra. Te rescatan, pero el botín se queda abajo: pierdes %d cristal%s y %d material%s.") % [
		perdidos_c, "" if perdidos_c == 1 else "es",
		perdidos_d, "" if perdidos_d == 1 else "es"]
	print("[muerte] ", mensaje_muerte, " | te quedan ", Game.cristales.total(), " cristales y ",
		Game.bolsa.total(), " materiales")

	# La muerte se GUARDA SOLA: no vale morir y recargar la partida de hace un rato. Si se
	# pudiera deshacer, el castigo por caer seria decorativo y la decision de "¿subo a vender
	# o bajo un piso mas?" dejaria de tener peso.
	# Por guardar_mi_partida y no por Perfil a pelo: un INVITADO que muere en la mazmorra del host
	# se guardaba con el baul, el mapa y el piso del host metidos en SU partida.
	Game.partidas.guardar_mi_partida()
	Game._muriendo = false

	get_tree().change_scene_to_file("res://scenes/levels/town.tscn")


# Descarta MUERTE_PERDIDA de una lista de la bolsa: la CANTIDAD es fija (round(n * la fraccion),
# asi es predecible y se puede contar), pero CUALES se pierden es al azar. Devuelve cuantos cayeron.
# Lo que te quitan al caer: MUERTE_PERDIDA de los cristales y de los materiales de la bolsa, al azar (el carbon
# no: es la luz, y sin ella no se vuelve a bajar). Devuelve [cristales perdidos, materiales perdidos].
# Prueba: unitarias/test_bolsa_juego
func perder_botin_por_muerte(fr: float = MUERTE_PERDIDA) -> Array:
	return [_perder_de(Game.cristales, fr), _perder_de(Game.bolsa, fr)]


func _perder_de(m: Monton, fr: float) -> int:
	return m.quitar_al_azar(cuantos_se_pierden(m, fr))


func cuantos_se_pierden(m: Monton, fr: float = MUERTE_PERDIDA) -> int:
	return mini(m.total(), int(round(float(m.total()) * fr)))
