# ============================================================
# DE DESARROLLO: proporciones, brote y forzar el jefe
# (tema de dungeon_floor.gd; llega a la capa por _piso)
# ============================================================
extends RefCounted


var _piso   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_piso = capa


# ------------------------------------------------------------
#  DEV: comprobar las proporciones de la tabla sin jugar una hora.
# ------------------------------------------------------------
func test_proporciones(tiradas: int = 200) -> void:
	if _piso.spawn_table == null:
		return
	var cuenta: Dictionary = {}
	for _i in range(tiradas):
		var d: EnemyData = _piso.spawn_table.elegir(_piso._numero())
		var nombre: String = d.enemy_name if d != null else "(nada)"
		cuenta[nombre] = int(cuenta.get(nombre, 0)) + 1
	print("[dev] ", tiradas, " tiradas de la tabla en el piso ", _piso._numero(), ":")
	for nombre in cuenta:
		var n: int = cuenta[nombre]
		print("   ", nombre, ": ", n, "  (", snappedf(100.0 * float(n) / float(tiradas), 0.1), "%)")
	print("[dev] esperado -> ", _piso.spawn_table.resumen(_piso._numero()))


# A que distancia del jugador puede reventar la pared de un brote. Ni encima (no naces dentro de
# el) ni tan lejos que no lo veas: un brote que no ves no es un susto, es poblacion de mas.
const BROTE_VISTA_MIN := 120.0
const BROTE_VISTA_MAX := 460.0


# Provoca un BROTE en la mejor pared a la vista del jugador. Lo usa la tecla de dev (B) y, cuando
# se llene, el medidor de alboroto.
#
# No basta con la celda mas cercana: puede ser un saliente suelto de roca que solo pare uno, y el
# brote se queda en nada. Se busca la mas cercana (dentro del rango de vista) que ademas de para un
# TRAMO GORDO -al menos el tamaño del brote-; si ninguna llega, la que mas de. Asi la pared que
# revienta siempre suelta el grupo entero, no un bicho triste.
#
# 'centro' = a la vista de QUIEN (lo pasa el alboroto: el jugador que hizo el ruido). Sin el, mi jugador;
# y en la sala no hay jugador que valga.
func provocar_brote(centro: Vector2 = Vector2.INF) -> bool:
	if _piso._zonas == null:
		return false
	var pj: Vector2 = centro
	if pj == Vector2.INF:
		var player := PisoVivo.primero_de(_piso, &"player")
		if not (player is Node2D):
			return false
		pj = (player as Node2D).global_position

	var mejor_zona = null
	var mejor_celda: Dictionary = {}
	var mejor_score: float = -1.0
	for hijo in _piso._zonas.get_children():
		var zona = hijo   # sin tipar: asi GDScript deja llamar a lo suyo (partos, brotar_en...)
		var objetivo: int = zona.brote_tamano()
		for p in zona.partos:
			var d: float = pj.distance_to(_piso.gen.centro_px(p["suelo"]))
			if d < BROTE_VISTA_MIN or d > BROTE_VISTA_MAX:
				continue
			# Score: prima el tramo (que quepa el brote entero) y, a igualdad, la cercania. El
			# tramo se capa al objetivo -mas celdas no dan mas bichos- y la distancia va como un
			# desempate pequeño (negativo: mas cerca, mejor).
			var tramo: int = mini(objetivo, zona._tramo_de_pared(p, objetivo).size())
			var score: float = float(tramo) * 1000.0 - d
			if score > mejor_score:
				mejor_score = score
				mejor_zona = zona
				mejor_celda = p
	if mejor_zona == null:
		print("[brote] no hay pared a la vista para reventar (acercate a un muro)")
		return false
	print("[brote] revienta la pared de la zona ", mejor_zona.zona_idx,
		" a ", roundi(pj.distance_to(_piso.gen.centro_px(mejor_celda["suelo"]))), " px")
	return mejor_zona.brotar_en(mejor_celda)



# DEV: planta al jefe de este piso AHORA, sin esperar sus diez minutos de reloj.
#
# Pasa por el mismo camino que el respawn normal (_hacer_sitio_al_jefe + _anunciar_boss), no por un
# atajo propio: asi se prueba lo que de verdad ocurre en la partida -- el temblor del suelo, el
# boquete, la salida del agujero -- y no una version de laboratorio. Lo UNICO que se salta es el
# reloj, que es justo lo que estorba para probar.
#
# Devuelve el motivo cuando no se puede, para que el boton lo cante en pantalla: sin esto, pulsar y
# que no pase nada era indistinguible de un bug.
func dev_forzar_jefe() -> String:
	if not Net.pisos.simulo_el_piso_de(_piso):
		return "este piso lo simula el otro: que lo fuerce quien lo lleve"
	if _piso._boss_pos == Vector2.INF:
		return "el piso %d no tiene jefe" % _piso._piso_construido
	if _piso._boss_naciendo:
		return "el jefe ya viene de camino"
	# El mismo criterio que _repoblar_boss: los cadaveres estan en "corpse", asi que un boss en
	# "enemy" es un boss DE PIE.
	for n in PisoVivo.nodos_de(_piso, "enemy"):
		if is_instance_valid(n) and n.es_boss:
			return "el jefe ya está de pie"
	var data: EnemyData = Game.reloj_jefes.boss_del_piso(_piso._piso_construido)
	if data == null:
		return "el piso %d no tiene jefe" % _piso._piso_construido
	_piso.salon_jefe._hacer_sitio_al_jefe()
	_piso.salon_jefe._anunciar_boss(data)
	return ""
