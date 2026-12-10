# ============================================================
# HERRAMIENTAS DE DESARROLLO: arena de pruebas, teclas y curvas
# ============================================================
extends Node

const _ArenaFoto := preload("res://scripts/core/arena_foto.gd")


# PRUEBAS: cambiar loadout en caliente (K = arma principal, L = mano secundaria).
# Es tambien el catalogo de la FORJA del panel de debug. Los PUÑOS no estan y no deben
# estar: no son un arma que se cree ni se mejore (para ir a puños, DESEQUIPA la principal).
var _dev_weapons: Array[String] = [
	"res://resources/weapons/daga.tres",
	"res://resources/weapons/estoque.tres",
	"res://resources/weapons/espada_corta.tres",
	"res://resources/weapons/espada_larga.tres",
	"res://resources/weapons/maza_peq.tres",
	"res://resources/weapons/mandobles.tres",
	"res://resources/weapons/hacha_grande.tres",
	"res://resources/weapons/martillo_grande.tres",
	"res://resources/weapons/baston.tres",
	# A distancia (02/10).
	"res://resources/weapons/arco.tres",
	"res://resources/weapons/ballesta.tres",
]
var _dev_offs: Array = [
	null,
	"res://resources/weapons/daga.tres",
	"res://resources/weapons/estoque.tres",
	"res://resources/weapons/espada_corta.tres",
	"res://resources/weapons/maza_peq.tres",
	"res://resources/shields/escudo_pequeno.tres",
	"res://resources/shields/escudo_normal.tres",
	"res://resources/shields/escudo_grande.tres",
	"res://resources/wands/varita.tres",
]
var _dev_main_idx: int = -1   # -1 = manos vacias (como arranca el jugador)
var _dev_off_idx: int = 0


# DEBUG: fija a mano las 5 habilidades VISIBLES (las de este nivel) y cura al 100% para el
# proximo combate. Lo usa el editor de stats del panel de debug.
#
# Ojo con el modelo: lo que se guarda es el INTERNO (el total acumulado), y lo visible se deriva
# restandole ability_base_nivel. Asi que para que se vea `f` hay que escribir base_nivel + f, NO
# `f` a pelo: eso solo funcionaba en el nivel 1 (base_nivel = 0). Del nivel 2 en adelante metia
# un interno POR DEBAJO de la base del nivel, y _visible_nivel lo cortaba a 0 (de ahi que las
# stats "volvieran a cero"); encima se cargaba el total acumulado, que es lo que alimenta la
# recoleccion y el reto.
# 'v' (Voluntad) es opcional y va al final: -1 = no la toques (los botones viejos pasan cinco).
func debug_set_abilities(f: int, r: int, d: int, a: int, m: int, v: int = -1) -> void:
	Game.grupo.lider().asegurar_stats()
	if v >= 0:
		_debug_set_visible("voluntad", v)
	_debug_set_visible("fuerza", f)
	_debug_set_visible("resistencia", r)
	_debug_set_visible("destreza", d)
	_debug_set_visible("agilidad", a)
	_debug_set_visible("magia", m)
	Game.excelia.actualizar_estado()          # sincroniza lo visible con lo interno
	Game.player_current_hp = -1.0     # vida llena en el proximo combate
	Game.player_current_mp = -1.0     # mana lleno en el proximo combate

# Deja el VISIBLE de `s` en `valor` moviendo el interno. El interno resultante puede pasar de
# ABILITY_CAP si ya llevas mucha base acumulada: es una herramienta de debug y manda lo que pides
# ver; ganar() lo aguanta (su factor tiene suelo, DIMINISH_FLOOR).
func _debug_set_visible(s: String, valor: int) -> void:
	if not Game.ability_internal.has(s):
		return
	Game.ability_internal[s] = float(Game.ability_base_nivel[s]) + float(clampi(valor, 0, 999))


# --- LO QUE HACIAN LAS TECLAS, ahora con nombre y desde el panel de dev -----------------------
# Estan sueltas (una funcion por accion) y no dentro de un match para que el panel pueda llamarlas
# una a una. Ver debug_panel._build_atajos.

# H: vida y mana llenos en el proximo combate.
func dev_curar() -> void:
	Game.player_current_hp = -1
	Game.player_current_mp = -1
	print("[dev] Vida y mana al 100%")

# R: recarga la sala (los bichos y los nodos vuelven a nacer).
func dev_respawn() -> void:
	# En la ARENA no se recarga la escena (en compañia la sala no es tuya: te sacaria de ella a ti solo).
	# Lo que se quiere ahi es empezar de cero, y eso es vaciarla, por quien la lleva.
	if Game.arena_mapa.es_arena():
		Net.pisos.pedir_limpiar_arena()
		return
	# (10/12, playtest) EL PISO LO LLEVA LA SALA: se le pide alli (bichos y nodos de nuevo) y tu no te mueves. Recargar la
	# escena aqui te devolvia a la llegada y en la sala no volvia a nacer nada.
	if Net.activo:
		Net.dev_piso.pedir()
		return
	print("[dev] Respawn: recargando la mazmorra")
	_dev_cambiar_escena("")

# LA ARENA DE PRUEBAS, por su porton del pueblo (scripts/town/porton_arena.gd). Es el piso PISO_ARENA:
# se entra como a cualquier piso (la lleva la sala y es COMPARTIDA).
func entrar_arena_de_pruebas() -> void:
	if Game.arena_mapa.es_arena():
		return
	# En mitad de una pelea no (23/10): cerraba la pantalla y te sacaba del piso con la pelea viva.
	if Game.en_pelea.hay_pelea_en_pantalla() or (Net.activo and Net.peleas.espejando()):
		print("[dev] Arena de pruebas: no en mitad de una pelea")
		return
	print("[dev] Arena de pruebas: una sala grande + spawner")
	Game.modales.limpiar_modales()
	if Net.pisos.mi_piso() > 0:
		Net.pisos.solicitar_piso(Game.reloj_pisos.PISO_ARENA, false)
	else:
		Net.pisos.solicitar_entrar(Game.reloj_pisos.PISO_ARENA)
var _foto_arena: Dictionary = {}
var _sin_arena_en_curso := false
var vuelta_de_arena := false   # recado para el pueblo (town._colocar_jugador): se consume al llegar

# Al entrar: la foto de lo tuyo. Solo la primera vez (si ya hay una, entrar otra vez no la pisa con el
# estado de dentro).
func entrar_en_arena() -> void:
	if _foto_arena.is_empty():
		_foto_arena = _ArenaFoto.sacar(Game)
		Net.cartera.arena(true)   # (04/12) la sala trabaja con una copia mientras estoy dentro


# Al salir (por la puerta o al caer): todo como estaba al entrar.
func salir_de_arena() -> void:
	if Game.reloj_pisos.arena_activa:
		vuelta_de_arena = true   # el pueblo te pone en el porton, no en la plaza
	if _foto_arena.is_empty():
		Game.reloj_pisos.arena_activa = false
		return
	_ArenaFoto.aplicar(Game, _foto_arena)
	Net.cartera.arena(false)
	_foto_arena = {}
	Game.reloj_pisos.arena_activa = false
	Game.bolsa_pesca.limpiar_curas_pendientes()
	print("[arena] fuera de la arena: todo como al entrar")


func en_foto_de_arena() -> bool:
	return not _foto_arena.is_empty()


# Lo que se GUARDA estando en la arena es lo de ANTES de entrar, y en el pueblo: se pone la foto, se
# hace 'f' y se vuelve a lo de dentro. Si el juego se cierra en la arena, al cargar no te has comido
# nada ni ganado nada.
func _sin_arena(f: Callable):
	if _foto_arena.is_empty() or _sin_arena_en_curso:
		return f.call()
	_sin_arena_en_curso = true
	var dentro: Dictionary = _ArenaFoto.sacar(Game)
	_ArenaFoto.aplicar(Game, _foto_arena)
	Game.reloj_pisos.arena_activa = false
	var r = f.call()
	Game.reloj_pisos.arena_activa = true
	_ArenaFoto.aplicar(Game, dentro)
	_sin_arena_en_curso = false
	return r


# Caer en la arena no cuesta nada: fuera, al pueblo, con todo como al entrar.
func _caer_en_arena() -> void:
	salir_de_arena()
	Game.muerte.mensaje_muerte = "Has caído en la arena de pruebas. Aquí no se pierde nada."
	Net.pisos.viajar_al_pueblo()

# N: salta el reloj 10 min de juego, para probar el respawn de recursos sin esperar.
func dev_saltar_reloj() -> void:
	# (10/12) Los nodos los lleva la sala: se le pide alli (net_respawn_dev.gd). Antes sumaba a un reloj de tu juego.
	if Net.activo:
		Net.dev_piso.pedir_reloj()
		return
	Game.tiempo_mazmorra += 600.0
	print("[dev] +10 min de reloj de mazmorra (total %.0fs). Recarga el piso para ver el respawn."
		% Game.tiempo_mazmorra)


# Cambio de escena del boton de DEV Respawn. Ruta vacia = recargar.
#
# Va por aqui y no a pelo por un motivo concreto: la PILA MODAL sobrevive al cambio de escena
# (Game es autoload) pero los menus NO. Si se recarga con un menu delante su nodo muere con la escena
# vieja sin llamar nunca a su salir_modal, y su entrada se queda en la pila PARA SIEMPRE. A partir de ahi:
#   - en un jugador, el arbol se queda pausado;
#   - en MULTI el arbol no se pausa, pero Player._physics_process consulta hay_modal() y te deja
#     plantado sin ningun menu a la vista que cerrar.
# Es exactamente el mismo saneamiento que ya se hacia al salir al menu principal.
func _dev_cambiar_escena(ruta: String) -> void:
	Game.modales.limpiar_modales()
	if ruta.is_empty():
		get_tree().reload_current_scene()
		return
	get_tree().change_scene_to_file(ruta)


# Ñ: el INFORME de la partida entera al log y a un fichero (ver Informe). Es la herramienta de
# diagnostico: ante un "he jugado dos horas y no me sube nada", se pulsa antes y despues y se
# comparan los dos ficheros, en vez de deducir los numeros leyendo codigo.
func dev_informe() -> void:
	var ruta: String = Informe.volcar()
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("mostrar_toast"):
		hud.mostrar_toast("Informe volcado al log%s" % ("" if ruta.is_empty() else ":\n" + ruta))


# --- PRUEBAS del sistema de spawns ---
# P: tira 200 veces la tabla del piso y cuenta que sale. Valida en un segundo que el
# venenoso cae ~1/10 y el de fuego ~1/50, sin jugarte una hora esperando partos.
func dev_test_spawns() -> void:
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	if piso != null and (piso.get("depurar_piso") != null):
		piso.depurar_piso.test_proporciones(200)


# B: fuerza un BROTE en la zona donde estas (el sistema esta apagado en juego; esto es
# para poder verlo). Sale por la pared mas cercana que no tengas encima.
func dev_brote() -> void:
	# Solo quien SIMULA el piso puede parir bichos, y el piso lo lleva la sala: se le pide (10/12, net_respawn_dev.gd).
	Net.dev_piso.pedir_brote()


# DEV: el jefe de este piso, YA. Sin esto, reprobar una pelea de jefe costaba diez minutos de reloj
# de pared por intento (ver BOSS_RESPAWN), y ese es justo el rato en el que no se puede probar nada.
#
# Le LEVANTA EL SELLO ademas de plantarlo: si no, el cartel de su sala seguiria contando hacia atras
# con el jefe delante ("vuelve en 7:31" mientras te pega), y el respawn normal intentaria plantar un
# segundo cuando cumpliera el reloj del primero.
#
# Devuelve "" si se ha plantado, o el motivo por el que no. En sesion NO toca la tabla del host: el
# jefe sale en la maquina que simula el piso -- que es la unica que puede parirlo -- y los demas lo
# ven por red como cualquier otro.
func dev_forzar_jefe(lugar: String = "") -> String:
	# EN LA SALA (etapa 2) se lo piden para un piso concreto, que es suyo: se planta alli y ya.
	if lugar != "" and not PisoVivo.un_sitio():
		var suelo: Node = Net.pisos._suelo_de(lugar)
		if suelo == null or not (suelo.get("depurar_piso") != null):
			return "la sala no lleva %s" % lugar
		return suelo.depurar_piso.dev_forzar_jefe()
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	if piso == null or not (piso.get("depurar_piso") != null):
		return "no estás en la mazmorra"
	# EL PISO LO LLEVA LA SALA: el jefe tiene que salir alli, que es donde se simulan los bichos. Se le
	# pide por la red y ya (playtest del 20/09/2026: con el piso en otra maquina, el boton decia que no y no
	# habia forma de traerlo).
	Net.pisos.pedir_forzar_jefe()
	print("[dev] jefe del piso %d pedido a quien lleva el piso" % Game.current_floor)
	return ""


# --- PRUEBAS: ciclar el loadout con el teclado ---
# El ciclo pasa por SIN ARMA (indice -1, manos vacias) antes de volver a la primera: asi se
# pueden probar los puños sin que sean un objeto del baul.
func _dev_cycle_weapon() -> void:
	_dev_main_idx += 1
	if _dev_main_idx >= _dev_weapons.size():
		_dev_main_idx = -1   # una vuelta a manos vacias
	if _dev_main_idx < 0:
		Game.ficha.equipar_arma(null)
	else:
		var w: WeaponData = load(_dev_weapons[_dev_main_idx])
		Game.objetos.add_owned_weapon(w)   # que aparezca tambien en el baul / menu de personaje
		Game.ficha.equipar_arma(w)
	if Game.equipped_off == null:   # la nueva principal pudo invalidar la secundaria
		_dev_off_idx = 0
	_dev_print_loadout()

func _dev_cycle_off() -> void:
	if Game.numeros_jugador.arma_main().dos_manos and Game.equipped_main != null:
		print("[dev] ", Game.equipped_main.nombre, " es a dos manos: sin mano secundaria")
		return
	# Busca la SIGUIENTE secundaria valida para la principal actual (salta las que
	# no admite, p.ej. espada larga + otra arma pesada).
	for _i in range(_dev_offs.size()):
		_dev_off_idx = wrapi(_dev_off_idx + 1, 0, _dev_offs.size())
		var p: Variant = _dev_offs[_dev_off_idx]
		var item: Resource = null if p == null else load(p)
		if Game.ficha.equipar_secundaria(item):
			Game.objetos.add_owned_weapon(item)   # que aparezca tambien en el baul
			_dev_print_loadout()
			return

func _dev_print_loadout() -> void:
	var off_name: String = "—"
	if Game.equipped_off is WeaponData:
		off_name = (Game.equipped_off as WeaponData).nombre + " (dual)"
	elif Game.equipped_off is ShieldData:
		off_name = (Game.equipped_off as ShieldData).nombre
	var m := Game.ficha.loadout_mods()
	var main_name: String = Game.equipped_main.nombre if Game.equipped_main != null else "— (sin arma)"
	print("[dev] Loadout: ", main_name, " + ", off_name,
		"  | vel×:", m["velocidad_mult"], " bloqueo:", m["defend_block"],
		" esq-:", m["evasion_penal"], "  (manos alternan por golpe)")
	for h in m["hands"]:
		print("        mano ", h["nombre"], ": ATK ", h["ataque_arma"], " MV ", h["motion_value"],
			" crit+ ", h["crit_bonus"], " aturdir ", h["aturdir_base"])


# --- PRUEBAS: ciclar el SET de armadura con la tecla J (ninguna/ligera/media/pesada) ---


# ============================================================
#  DEV: la curva de las tres actividades sin tener que jugar una hora.
#  Imprime, para un piso, que dificultad tiene cada minijuego CON TUS STATS DE AHORA y
#  cuanta stat te daria. Sirve para afinar el reparto de la Destreza (cristal vs planta)
#  con datos y no a ojo: mira la curva ENTERA (piso 1, 5, 13), no un piso suelto.
# ============================================================


# ============================================================
#  DEV: la curva de DROPS por profundidad, sin farmear 200 bichos.
#  Imprime, para cada enemigo, la probabilidad EFECTIVA de material y de nucleo en cada piso en
#  el que aparece (ya con el factor de EnemyData.drop_factor_piso aplicado). Es la forma de ver
#  la curva entera de un vistazo y pegarla en el Excel; contar drops a mano con tiradas del 10%
#  no distingue un balance malo de una mala racha.
#  Las probabilidades son POR CADAVER EXTRAIDO: si no haces la extraccion, no cae nada.
# ============================================================
