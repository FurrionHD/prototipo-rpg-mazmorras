# ============================================================
# EL GRUPO EN LA PELEA: turno automatico, caidos de la red, cambiar de dueño, sacar y retirar aliados, pausas y DPS
# (tema de combat.gd; llega a la capa por _pantalla)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/ui/combat.gd")

var _pantalla   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_pantalla = capa


# Energia de combate (KAN-57): Defender y HABILIDADES gastan; el ataque basico regenera.
# Asi no puedes turtlear: hay que pegar para poder defender/soltar habilidades. PROVISIONAL.
const DEFEND_ENERGY_COST := 15.0
# De quien es cada aliado que NO es mio: Combatant -> peer_id. Solo lo llena el anfitrion. Cuando
# le toca el turno a uno de estos, no se enseñan los botones aqui: se le pide la accion a su dueño,
# que es quien tiene que decidir. Los mios no estan en este diccionario.
var _dueno_aliado: Dictionary = {}

# CUANTO DURA UN TURNO cuando ya se ha resuelto. Las barras ATB se congelan mientras tanto (ver
# _process). El combate corre con el arbol en pausa, pero esta escena tiene PROCESS_MODE_ALWAYS,
# asi que el tiempo (delta) sigue corriendo.
#
# MANDA LA ANIMACION: si la accion ha tenido golpes, el turno dura EXACTAMENTE lo que dure la
# embestida (0.55 s un golpe suelto, hasta 1.4 s una racha larga) y detras no queda tiempo muerto.
# Antes habia un segundo fijo de "para que te de tiempo a leer" que era eso: un segundo parado.
#
# La constante de abajo es solo para los turnos en los que NO hay nada que animar -- estas
# aturdido, el bicho invoca, o te mete un debuff sin quitarte vida. Ahi si hace falta un respiro,
# o el log pasa volando y no te enteras de lo que te acaban de hacer.
const PAUSA_SIN_GOLPE := 0.5   # segundos
var _dmg_dealt: Dictionary = {}       # fuente -> daño total infligido al enemigo
var _dmg_dealt_total: float = 0.0
var _dmg_taken_total: float = 0.0     # daño (que habrias) recibido (mide mitigacion)
var _dmg_taken_hits: int = 0
var _turnos_jugador: int = 0
var _turnos_enemigo: int = 0


# ============================================================
#  CAIDO DE LA RED (fase 5 de la BD, 07/10/2026): al que se le corta la conexion a mitad de pelea no
#  se le saca al momento. Sus personajes se quedan un rato (Net.peleas.CORTESIA) y en su turno
#  DEFIENDEN si les llega la energia y si no PASAN: nunca se quedan parados (la barra sigue). Si vuelve a
#  tiempo recupera el control (Net.peleas._vuelve); si no, salen y lo vivido se apunta en su ficha.
# ------------------------------------------------------------
func turno_automatico() -> void:
	_pantalla.submenus._ocultar_cajas()
	if _pantalla._player.current_energy >= DEFEND_ENERGY_COST:
		_pantalla.acciones._accion_defender()
	else:
		_pantalla.acciones._accion_esperar()


# Se le ha caido la conexion a 'peer' MIENTRAS le esperaba (su accion, una frase, el disparo, la carga):
# lo que le pedia se resuelve solo, sin esperar a nadie.
func caido_de_la_red(peer: int) -> void:
	if _pantalla._espejo or peer == 0 or _pantalla._esperando_a != peer or _pantalla._state != Mod.State.WAITING_PLAYER:
		return
	var tipo: String = String(_pantalla.espejo.peticiones_red._peticion_pendiente.get("tipo", ""))
	_pantalla.espejo.peticiones_red._fin_de_espera()
	match tipo:
		"frase":
			_pantalla.magia.canto._mostrar_test(_pantalla._cast_index)
		"disparo":
			_pantalla.magia.disparo_magia._mostrar_disparo()
		"soltar":
			if _pantalla._player.charging != null:
				_pantalla.habilidades.municion_hab._pedir_soltar_carga(_pantalla._player.charging)
			else:
				_pantalla.turno_jugador._pedir_accion_del_turno()
		_:
			_pantalla.turno_jugador._pedir_accion_del_turno()


# Sus personajes vuelven a ser de 'nuevo' (el mismo jugador, con otra conexion).
func cambiar_dueno(viejo: int, nuevo: int) -> void:
	for c in _dueno_aliado.keys():
		if int(_dueno_aliado[c]) == viejo:
			_dueno_aliado[c] = nuevo


# SE HA CAIDO un jugador que estaba en mi pelea. Sus personajes salen de ella igual que si hubieran
# huido: si no, la pelea se quedaria esperando eternamente un turno suyo que no va a llegar.
func sacar_a(peer: int, motivo: String = "Tu compañero se ha desconectado y sus personajes dejan la pelea.") -> void:
	if _pantalla._espejo or peer == 0 or _pantalla._state == Mod.State.FINISHED:
		return
	_pantalla._traza_add("SACO al peer %d de la pelea (ya no esta)" % peer)
	for c in _pantalla._aliados:
		if int(_dueno_aliado.get(c, 0)) == peer:
			_retirar_aliado(c)
	if _pantalla._aliados_vivos().is_empty():
		_pantalla.final_pelea._end(false, true)   # no queda nadie: la pelea se cierra
		return
	# EL TURNO NO PUEDE QUEDARSE CON EL QUE SE VA. Antes esto miraba solo si _player era de los
	# retirados, pero la espera es lo que cuelga la pelea: si le estaba pidiendo algo a EL (su accion,
	# la frase de un conjuro), hay que soltarla igual, o el ATB se queda congelado esperando una
	# respuesta de alguien que ya no tiene pantalla.
	if _pantalla._esperando_a == peer:
		_pantalla.espejo.peticiones_red._fin_de_espera()
		_pantalla._state = Mod.State.ADVANCING
	if _pantalla._huidos.has(_pantalla._player):
		# El turno lo tenia el que ya no esta: pasa a alguien en pie y que siga corriendo el ATB, o
		# la pelea se queda esperando eternamente una accion que no va a llegar.
		_pantalla._player = _pantalla._aliados_vivos()[0]
		_pantalla._state = Mod.State.ADVANCING
	_pantalla._set_log(motivo)
	_pantalla._update_hp()


# ¿QUEDA ALGUIEN DE ESE PEER peleando en mi pantalla? (sus personajes, sin contar a los que ya se
# retiraron). Lo pregunta la red antes de sacarle: la huida individual los retira ella misma, y sin
# esto se repetiria el aviso y se pisaria su mensaje ("escapa de la pelea") con otro.
func tiene_en_pie_a(peer: int) -> bool:
	if _pantalla._espejo or peer == 0:
		return false
	for c in _pantalla._aliados:
		if int(_dueno_aliado.get(c, 0)) == peer and not _pantalla._huidos.has(c):
			return true
	return false


# Aparta a un aliado de la pelea SIN matarlo: se va de los turnos y del marcador y su bloque queda
# en gris. Es _caer_aliado sin la derrota — y sin borrarlo de _aliados, que es intocable.
func _retirar_aliado(c: Combatant) -> void:
	if c == null or _pantalla._huidos.has(c):
		return
	_pantalla._huidos[c] = true
	_pantalla._gauge.erase(c)
	_pantalla._defendiendo.erase(c)
	_pantalla._casteos.erase(c)
	if _pantalla._timeline != null:
		_pantalla._timeline.quitar(c)
	var i: int = _pantalla._aliados.find(c)
	if i >= 0 and i < _pantalla._bloques_aliados.size():
		var b: Dictionary = _pantalla._bloques_aliados[i]
		b["panel"].modulate = Color(0.4, 0.4, 0.4)
		b["panel"].add_theme_stylebox_override("panel", _pantalla.figuras._sb_bloque(false))
		b["chips"].visible = false
		if _pantalla._fx != null:
			_pantalla._fx.estados_fx.pintar_estados(b, [], false)   # ver _apagar_bloque
		# Y se QUITA de la fila, no solo se apaga: la fila no hace wrap (216 px por bloque en un
		# viewport de 1152), asi que si el que huyo sigue ocupando sitio, el bloque del que vuelve a
		# entrar se saldria de la pantalla. Su entrada se queda en _bloques_aliados para no
		# descuadrar los indices, que se cruzan con _aliados.
		#
		# Se esconde LA COLUMNA y no el panel: la columna es quien ocupa el hueco en la banda (y
		# lleva dentro la tarjeta y el sprite), asi que ocultando solo el panel el sitio seguia
		# pillado y el sprite se quedaba plantado ahi.
		b["columna"].visible = false


# CIERRA la accion del enemigo y congela el ATB mientras se ve. Es el unico sitio que decide
# cuanto dura un turno enemigo, y por eso los 16 puntos que lo llaman no han tenido que cambiar:
# los que traen golpes se llevan la animacion, y los que no (aturdido, invocacion, un debuff a
# secas) se llevan su pausa corta de lectura.
func _pausa_lectura() -> void:
	# LOS CONTRAATAQUES, LOS ULTIMOS. Se encolan aqui, con todos los golpes del bicho ya dentro, para
	# que se vean DESPUES de su ataque y no encima. Ver _soltar_contraataques.
	_pantalla.enemigos.defensa_jugador._soltar_contraataques()
	# La cola se suelta ANTES del _update_hp: asi lo primero que se ve es la embestida, y la vida
	# baja detras, mientras la tarjeta vuelve a su sitio.
	var dur: float = _pantalla._fx.arrancar_cola() if _pantalla._fx != null else 0.0
	_pantalla.espejo.impactos_red._soltar_impactos_red()
	# Espejo de _fin_de_eleccion, para el otro bando: por aqui pasan TODAS las acciones enemigas, asi
	# que es donde se repintan sus chips. Sin esto, un bicho que solo te pone un debuff (sin quitarte
	# vida) no actualizaba nada y el estado no aparecia hasta el siguiente golpe.
	_pantalla._update_hp()
	_pantalla._pause_left = dur if dur > 0.0 else PAUSA_SIN_GOLPE
	_pantalla._state = Mod.State.PAUSED


# Acumula daño INFLIGIDO al muñeco por FUENTE y loguea el DPS en vivo (solo modo prueba).
func _dps_add(fuente: String, dmg: float) -> void:
	if not _pantalla._dps_on or dmg <= 0.0:
		return
	_dmg_dealt[fuente] = float(_dmg_dealt.get(fuente, 0.0)) + dmg
	_dmg_dealt_total += dmg
	var tj: int = maxi(1, _turnos_jugador)
	var te: int = maxi(1, _turnos_enemigo)
	print("[dps] +%.2f (%s) | total %.2f | turnos %d tuyos / %d enemigo | DPS %.2f/tuyo · %.2f/enemigo" % [
		dmg, fuente, _dmg_dealt_total, _turnos_jugador, _turnos_enemigo,
		_dmg_dealt_total / tj, _dmg_dealt_total / te])


# Resumen final de la prueba: DPS medio + desglose por fuente + daño recibido medio.
func _dps_resumen() -> void:
	if not _pantalla._dps_on:
		return
	var tj: int = maxi(1, _turnos_jugador)
	var te: int = maxi(1, _turnos_enemigo)
	# El modo prueba YA NO es 1v1 (se entra en grupo como en cualquier pelea), asi que el titulo va
	# con el primero y, si habia mas, se dice: el DPS por turno enemigo se reparte entre todos los
	# que peguen, y sin este aviso el numero se lee mal.
	var contra: String = _pantalla._enemies[0].nombre if not _pantalla._enemies.is_empty() else "?"
	if _pantalla._enemies.size() > 1:
		contra += " (+%d mas: el DPS por turno enemigo va repartido)" % (_pantalla._enemies.size() - 1)
	print("[dps] ===== RESUMEN DE PRUEBA vs %s =====" % contra)
	print("[dps] INFLIGIDO: %.2f total | %d turnos tuyos, %d del enemigo | DPS %.2f/tuyo · %.2f/enemigo" % [
		_dmg_dealt_total, _turnos_jugador, _turnos_enemigo, _dmg_dealt_total / tj, _dmg_dealt_total / te])
	var fuentes: Array = _dmg_dealt.keys()
	fuentes.sort_custom(func(a, b): return float(_dmg_dealt[a]) > float(_dmg_dealt[b]))
	for f in fuentes:
		var d: float = float(_dmg_dealt[f])
		print("[dps]    · %s: %.2f (%.1f%%)" % [f, d, 100.0 * d / maxf(1.0, _dmg_dealt_total)])
	if _dmg_taken_hits > 0:
		print("[dps] RECIBIDO: %.2f total en %d golpes | media %.2f/golpe (mitigacion de tu armadura)" % [
			_dmg_taken_total, _dmg_taken_hits, _dmg_taken_total / float(_dmg_taken_hits)])
