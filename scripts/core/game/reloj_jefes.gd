# ============================================================
# LOS JEFES Y SU RELOJ: caidos, reaparicion y pisos abiertos
# ============================================================
extends Node


# Bajar un piso (lo llama la escalera). El mapa se REGENERA EN SITIO: nada de recargar
# la escena. Recargarla reinstanciaba al jugador en la sala de entrada -justo al lado de
# la puerta del pueblo- con la F aun pulsada, y te escupia al pueblo de rebote.
# Regenerar sin tocar el arbol conserva al jugador, su HUD y sus menus.
# Tu vida, tu bolsa y tus stats siguen donde estaban: bajar no cura ni descansa.
# ============================================================
#  BOSSES: los hitos de la mazmorra
#  Un boss guarda una sala (la central de su piso) y BLOQUEA la bajada. Matarlo la primera vez
#  es un HITO PERMANENTE de la partida: a partir de ahi ese piso tiene bajada, tiene salida al
#  pueblo, y se puede saltar a el desde la entrada de la mazmorra.
#
#  El boss SIGUE apareciendo despues (por su botin, que es el mejor del juego), pero ya no
#  bloquea nada: lo que se gana no se pierde. Por eso esto NO vive en memoria_pisos (que se
#  borra en cada expedicion) sino en la PARTIDA.
# ============================================================

# {piso: EnemyData} — que boss guarda cada piso. Rey Slime en el 6 (techo de T1), Minotauro en el
# 12 (techo/global de T2 y guardián que desbloquea el Nv2).
const BOSSES := {
	6: "res://scenes/actors/enemy/rey_slime.tres",
	12: "res://scenes/actors/enemy/guardian_rango.tres",
}

# --- RESPAWN de jefes POR RELOJ DE PARED ---
# El jefe volvia porque la mazmorra se olvidaba al pasar por el pueblo: matabas al rey slime, salias
# a vender y al bajar estaba de pie otra vez. Desde que la mazmorra NO se cierra (ver
# olvidar_mazmorra) ese respawn de rebote desaparecio, asi que ahora es EXPLICITO y por tiempo.
#
# VA CON EL RELOJ DE VERDAD (Encargos.ahora(), unix time), no con tiempo_mazmorra. Con aquel, en el
# playtest el Rey Slime tardo CASI MEDIA HORA en volver con estos mismos 600 s: tiempo_mazmorra se
# congela con cualquier menu abierto (ver _process: `if inventory_open: return`), y entre inventario,
# ficha, mapa y tienda se van los minutos que faltan. Un reloj que se para cuando abres una pantalla
# no es un reloj, es un cronometro de pasos.
#
# Diez minutos REALES para los dos. El Minotauro estaba en 900 y baja: la diferencia entre 10 y 15
# no la nota nadie salvo el que espera plantado, y ese ya se comio la pelea.
const BOSS_RESPAWN := {
	6: 600.0,    # Rey Slime: 10 min de reloj
	12: 600.0,   # Guardián/Minotauro: 10 min de reloj
}

# {piso: unix time en que cayo}. SE GUARDA en la partida: desde que el reloj es el de pared, un jefe
# muerto se sigue rehaciendo con el juego cerrado, y dejarlo en RAM haria que apagar y volver a
# entrar los resucitara a todos de golpe -- que es exactamente el atajo que este sistema quita.
# Sin entrada = el jefe esta de pie.
# En sesion la tabla que manda es la del HOST (ver Net.jefes.boss_disponible): aqui solo se lleva la del
# mundo propio.
var bosses_sello: Dictionary = {}

# Lo llama enemy.gd cuando cae un jefe (ademas de marcar_boss_derrotado, que es el hito permanente).
# Se apunta SIEMPRE, no solo la primera vez: es el arranque de su cuenta atras.
func sellar_boss_caido(piso: int) -> void:
	if not BOSSES.has(piso):
		return
	bosses_sello[piso] = Encargos.ahora()
	print("[mazmorra] jefe del piso %d abatido: vuelve en %d s de reloj de pared." % [
		piso, roundi(float(BOSS_RESPAWN.get(piso, 0.0)))])


# ¿Toca que el jefe de ese piso este de pie? Sin sello = si (nunca ha caido en esta expedicion).
# Con sello = solo cuando su reloj ha cumplido.
func boss_disponible(piso: int) -> bool:
	if not BOSSES.has(piso):
		return false
	# EN SESION decide el host: si cada maquina llevara su propia cuenta, el dueño del piso plantaria
	# el jefe cuando le tocara A EL y los demas verian aparecer uno que para ellos seguia muerto.
	return Net.jefes.boss_disponible(piso)

# SEGUNDOS que le faltan al jefe de ese piso para volver a estar de pie. 0 = ya toca (o nunca ha
# caido). -1 = ese piso no tiene jefe.
#
# Lo pinta el contador de su sala (dungeon_floor). Es una comodidad de lectura, no una fuente de
# verdad: quien decide si se planta sigue siendo boss_disponible.
func boss_restante(piso: int) -> float:
	if not BOSSES.has(piso):
		return -1.0
	if boss_disponible(piso):
		return 0.0
	return Net.jefes.boss_restante(piso)


func boss_del_piso(piso: int) -> EnemyData:
	if not BOSSES.has(piso):
		return null
	return load(BOSSES[piso]) as EnemyData

func boss_derrotado(piso: int) -> bool:
	return bool(Game.bosses_derrotados.get(piso, false))

# ¿Ha caido el jefe de ese piso EN ESTE MUNDO? No es lo mismo que boss_derrotado, que pregunta por
# TU historial: en sesion juegas en el mundo del HOST, y ahi sus jefes ya estan muertos aunque tu no
# los hayas visto nunca. Las PUERTAS son del mundo, no tuyas.
#
# Sin esto, el invitado que baja por el atajo al piso 6 aparece en un piso CERRADO: sin escalera de
# bajada y sin salida al pueblo, mientras el host las ve las dos. El atajo ya se abria con la lista
# del host (ver pisos_desbloqueados) y las puertas se quedaron mirando solo el save propio, asi que
# te dejaba entrar a un callejon sin salida.
#
# Lo que NO se contagia es el CREDITO: tu bosses_derrotados sigue intacto, y tus atajos en solitario
# siguen siendo los que te has ganado tu. Mismo reparto que la tienda T2.
func boss_caido_en_el_mundo(piso: int) -> bool:
	return boss_derrotado(piso) or (Net.activo and Net.pisos_host.has(piso))

# El piso esta CERRADO si tiene boss y no ha caido nunca en este mundo: sin bajada y sin salida.
func piso_bloqueado(piso: int) -> bool:
	return BOSSES.has(piso) and not boss_caido_en_el_mundo(piso)

# Lo llama el enemigo al morir (enemy.gd) si era el boss de su piso.
func marcar_boss_derrotado(piso: int) -> void:
	if boss_derrotado(piso):
		return
	Game.bosses_derrotados[piso] = true
	print("[mazmorra] ¡Boss del piso %d derrotado! Se abren la bajada y la salida al pueblo." % piso)

# Pisos a los que se puede SALTAR desde la entrada de la mazmorra: el 1 siempre, y cada piso
# cuyo boss hayas matado (ese es el premio del boss: no volver a caminar lo ya caminado).
#
# EN SESION se UNEN los del mundo del HOST (Net.pisos_host, llegan en el handshake): juegas en su
# mundo, asi que sus accesos abiertos estan ahi. Misma regla que la tienda T2, y hermana de
# Net.jefes._boss_caido, que abre el atajo para todos los de la sesion cuando cae un jefe.
func pisos_desbloqueados() -> Array:
	var out: Array = [1]
	for piso in BOSSES:
		# La MISMA pregunta que abre las puertas de ese piso (ver piso_bloqueado): si el atajo te
		# lleva alli, alli tiene que haber por donde salir.
		if boss_caido_en_el_mundo(piso) and not out.has(piso):
			out.append(piso)
	out.sort()
	return out
