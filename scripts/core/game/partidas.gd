# ============================================================
# GUARDAR Y CARGAR LA PARTIDA: exportar, importar y el mundo compartido
# ============================================================
extends Node

const _PlanosMundo := preload("res://scripts/core/game/planos_mundo.gd")
const _MapaDif := preload("res://scripts/core/game/mapa_dif.gd")

# BASELINE de la NIEBLA (zonas_vistas) al empezar la expedicion, para revertirla al MORIR:
# zonas_vistas persiste entre expediciones (alimenta la captura), asi que al morir hay que
# devolverla a como estaba al entrar. El MAPA no necesita baseline: el permanente no se toca a
# media expedicion (solo se comete al pueblo). Ver iniciar_expedicion_mapa() y morir_jugador().
var _vistas_baseline: Dictionary = {}

# Al CARGAR una partida hecha dentro de la mazmorra: donde hay que plantar al jugador. El
# DungeonFloor lo lee al construir el piso en vez de mandarte a la entrada.
var pos_cargada: Vector2 = Vector2.INF
# Lo mismo en el PUEBLO (fase 4 de la BD): vuelves a la calle donde estabas, no a la plaza. Lo consume
# town._colocar_jugador; de un solo uso.
var pos_cargada_pueblo: Vector2 = Vector2.INF

# LA MAZMORRA VIVA DE UN MUNDO COMPARTIDO tal y como venia en el guardado (SaveData.sesion_*,
# posiciones). La sala la siembra en Net al abrir la sesion (Net.pisos.sembrar_sesion) y, mientras no
# hay sesion (antes de hostear), un guardado la vuelve a escribir tal cual: no se pierde por guardar
# antes de tiempo. Ver exportar_partida.
var sesion_guardada: Dictionary = {}

# Habias guardado DENTRO de un piso cuyo trazado ha cambiado con este build (ver el sello de
# SaveData.trazado): ese piso ya no es el que dejaste, asi que se sale al pueblo en vez de
# aparecer en mitad de un mapa nuevo. Lo pone cargar_datos y lo lee el menu principal al elegir
# escena. De un solo uso, y no se guarda: es un recado, no estado.
var forzar_pueblo_al_cargar: bool = false


# Empieza una partida DE CERO (menu -> Nueva partida). Mundo nuevo y personaje a estrenar,
# con el nombre, el color, el acabado y la imagen que haya elegido en la pantalla de creacion.
# EL ASPECTO VIAJA COMO UN DICT (ver PersonajeData.aspecto_completo) y no como cuatro argumentos
# sueltos: desde que cada pieza -- pelo, camisa, pantalon -- lleva su propio color y su propio
# acabado, la lista de argumentos crecia con cada cosa que se pudiera elegir, y con ella las siete
# firmas por las que pasa. Vacio = personaje por defecto.
func nueva_partida(nombre_: String = Game.grupo.NOMBRE_POR_DEFECTO, asp: Dictionary = {}) -> void:
	# Empiezas SOLO: una plantilla de una persona, a estrenar (los companeros se contratan en la
	# taberna). Va lo primero porque todo lo que viene despues escribe en el lider.
	var yo := PersonajeData.new()
	yo.es_original = true   # EL personaje de esta partida: a quien se recurre si no queda nadie
	Game.grupo.asegurar_uid(yo)        # no pasa por fichar(), asi que se le pone aqui
	Game.plantilla = [yo]
	Game.party = [yo]
	Game.lider_idx = 0
	# Una partida nueva nace SIENDO DE UN JUGADOR. Quien quiera un mundo compartido lo marca despues
	# (Mundos.estrenar): asi empezar una partida normal tras haber jugado en un mundo no se lleva el
	# reparto por humanos de la anterior.
	Game.grupo.mundo_compartido = false
	Game.grupo.jugadores_mundo.clear()
	preload("res://scripts/core/semilla_pruebas.gd").azar()   # (06/12) fija en las pruebas
	Game.semilla_mundo = randi()
	if Game.semilla_mundo == 0:
		Game.semilla_mundo = 1   # 0 = "sin semilla"; nunca puede ser el valor bueno
	Game.reloj_pisos.renovar_epoca()

	Game.player_nombre = nombre_.strip_edges()
	if Game.player_nombre == "":
		Game.player_nombre = Game.grupo.NOMBRE_POR_DEFECTO   # sin nombre te llamas Aventurero, no ""
	# El aspecto ENTERO de una vez: color, acabado, foto y las piezas que lleva puestas. Sin dict, el
	# personaje nace con el traje por defecto (que es lo que hace la partida de prueba de multi_menu).
	#
	# El traje por defecto se rehace con SU color antes de aplicar el dict: 'aspecto_nuevo' viste al
	# personaje de su propio color, y en el _init del Resource ese color todavia era blanco.
	yo.aspecto = PersonajeData.aspecto_nuevo(asp.get("color", yo.color))
	yo.aplicar_aspecto(asp)

	Game.player_level = 1
	Game.ability_internal = PersonajeData._cero_abilities()
	Game.ability_consolidado = PersonajeData._cero_abilities()
	# Estado de subida de nivel a cero (por si venias de otra partida en la misma sesion).
	Game.ability_base_nivel = PersonajeData._cero_abilities()
	Game.player_base_hp = 50.0
	Game.player_base_attack = 5.0
	Game.player_base_defense = 5.0
	Game.player_base_magic = 5.0
	Game.player_base_speed = 5.0
	Game.player_base_mp = 20.0
	Game.player_base_magia_factor = 1.0
	Game.player_base_crit = 0.0
	Game.player_base_eficacia = 0.0
	Game.player_base_resist_voluntad = 0.0
	Game.desarrollos_rango.clear()
	Game.pasivas_rng.clear()
	Game.guardianes_vencidos = {}
	habilidad_peleteria = false
	habilidad_herreria = false
	habilidad_mezcla = false
	Game.excelia.actualizar_estado()
	Game.player_current_hp = -1.0
	Game.grupo.lider().herida_vacio = 0.0
	Game.player_current_mp = -1.0
	Game.money = 0
	# Partida nueva: los artesanos se olvidan ANTES de poner los contadores a cero, o se los pondria a
	# los de la partida anterior (ver artesano()).
	Game.grupo.artesanos.clear()
	Game.mezcla_exp = 0.0
	Game.peleteria_exp = 0.0
	Game.herreria_exp = 0.0
	Game.carpinteria_exp = 0.0
	Game.cocina_exp = 0.0
	Game.esquivas_exp = 0.0
	Game.hechizos_exp = 0.0
	Game.recitado_exp = 0.0
	Game.dano_recibido_exp = 0.0
	Game.dano_infligido_exp = 0.0
	Game.dano_bloqueado_exp = 0.0
	Game.pack_inicial_reclamado = false
	Game.velocidad_combate = 1.0
	Game.bosses_derrotados.clear()
	Game.biblioteca.clear()
	Game.tiradas_novato = 0
	Game.gacha_historial.clear()
	Game.tienda.recompra.clear()

	Game.cristales.vaciar()
	Game.bolsa.vaciar()
	Game.carbonera.vaciar()
	# Y la llama, que ahora persiste: sin esto una partida nueva heredaria el trozo encendido de la
	# anterior (el farol del HUD arrancaria a medias sin un solo carbon en la carbonera).
	Game.lampara_llama = 0.0
	Game.lampara_llama_total = 0.0
	Game.baul.vaciar()
	Game.bote_dinero = 0
	Game.cofre_equipo.clear()
	Game.cofre_consumibles.clear()
	_cofre_next_id = 1
	Game.encargos.clear()
	Game.encargos_grupo._encargo_next_id = 1
	Game.owned_weapons.clear()
	Game.owned_armor.clear()
	Game.owned_mochilas.clear()
	Game.mochila_equipo = null
	Game.consumables.clear()
	Game.cebo_activo = null
	Game.equipped_spells.clear()
	Game.grupo.lider().hechizos_aprendidos.clear()
	Game.grupo.lider().habilidades_aprendidas.clear()
	Game.grupo.lider().loadout_habilidades.clear()
	Game.grupo.lider().nodos_elegidos.clear()
	Game.grupo.lider().dominio.clear()
	Game.grupo.lider().sin_mejoras.clear()
	Game.grupo.lider().basico_arbol.clear()
	Game.grupo.lider().basico_lineas.clear()
	Game.grupo.lider().piso_hondo = 1
	Game.grupo.lider().gacha_pity.clear()
	Game.grupo.lider().gacha_n50 = 0
	Game.grupo.lider().gacha_n200 = 0
	Game.grupo.lider().gacha_total = 0
	Game.objetos.item_meta.clear()

	Game.equipped_main = null
	Game.equipped_off = null
	Game.equipped_casco = null
	Game.equipped_pecho = null
	Game.equipped_manos = null
	Game.equipped_pantalones = null
	Game.equipped_botas = null

	# Bajas a la mazmorra con un pico, una hoz y un hacha de serie: recolectar no es una
	# habilidad que haya que desbloquear, es lo que hace cualquiera que entre ahi a buscarse
	# la vida. Van a NULL y no al .tres basico: los getters pico()/hoz()/hacha() ya caen a la
	# basica solos, y asignar aqui el .tres COMPARTIDO del proyecto es como acaba metiendose en
	# item_meta y en el save (ver es_herramienta_forjada).
	Game.owned_tools.clear()
	Game.equipped_pico = null
	Game.equipped_hoz = null
	Game.equipped_hacha = null
	Game.equipped_cana = null
	Game.equipped_cuchillo = null
	Game.registro_pesca.clear()
	# Empiezas sin conocer NINGUN metal: el herrero solo te enseñara los que te traigas.
	Game.materiales_vistos.clear()

	Game.current_floor = 1
	pos_cargada = Vector2.INF
	pos_cargada_pueblo = Vector2.INF
	sesion_guardada = {}
	Game.mapa_visto.olvidar_mazmorra()
	# Partida nueva SI reinicia lo persistente y el reloj (olvidar_mazmorra no los toca porque
	# tienen que durar entre expediciones; una partida nueva es otra cosa).
	Game.mazmorra_persistente.clear()
	Game.mapa_snapshot.clear()
	Game.mapa_trabajo.clear()
	_vistas_baseline.clear()
	Game.tiempo_mazmorra = 0.0
	Game.en_pelea.ability_cooldowns_persist.clear()
	print("[partida] mundo nuevo. Semilla: ", Game.semilla_mundo)


# 'para_volcado' = es para el GUARDADO CONTINUO (Profile._process -> BDFilas.Volcado): las metas de los objetos van
# VIVAS, sin copiar (optimizacion 1C, 16/10: 1.137 copias profundas en UN fotograma). El volcado las vuelve a copiar
# al pasarlas a valor, unos fotogramas despues (un valor un pelin mas nuevo, como el resto de su foto). Cualquier otro
# uso (ficheros, red, pruebas) necesita la copia: por defecto, false.
func exportar_partida(para_volcado: bool = false) -> SaveData:
	if Game.dev.en_foto_de_arena() and not Game.dev._sin_arena_en_curso:
		return Game.dev._sin_arena(exportar_partida)
	var d := SaveData.new()

	# El piso en el que estas AHORA aun no esta en memoria_pisos (un piso solo se vuelca al
	# ABANDONARLO). Si no le pidieramos el volcado, guardarias vacio el piso que estas pisando.
	#
	# EXCEPCION: si acabas de MORIR, el nodo de la mazmorra sigue existiendo (aun no ha dado
	# tiempo a cambiar de escena) pero tu ya no estas ahi: te rescatan al pueblo. Sin esta
	# salvedad, la partida se guardaria como "dentro de la mazmorra" y ademas volveria a
	# volcar el piso a la memoria que la muerte acaba de borrar -> cargarias muerto, abajo.
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	# En la arena se guarda como si estuvieras en el pueblo (ver _sin_arena).
	var en_mazmorra: bool = piso != null and not Game._muriendo and not Game.dev._sin_arena_en_curso
	if en_mazmorra and (piso.get("memoria_piso") != null):
		piso.memoria_piso.volcar_a_memoria()

	var player := get_tree().get_first_node_in_group("player")

	d.semilla_mundo = Game.semilla_mundo
	d.epoca_mazmorra = Game.reloj_pisos.epoca_mazmorra
	d.nombre = Game.player_nombre     # identidad: la eligio al crear la partida
	# El uid del LIDER va aparte porque el lider NO esta en d.plantilla: vive en estos campos planos,
	# y al cargar se reconstruye un PersonajeData nuevo. Sin esta linea estrenaria uid en cada carga y
	# un encargo mandado antes de guardar ya no sabria de quien era.
	d.player_uid = Game.grupo.lider().uid
	# Y si el que va en cabeza es el ORIGINAL o no. Antes se daba por hecho que si (se clavaba a
	# true al cargar) y por eso se duplicaba la marca. Ver SaveData.player_es_original.
	d.player_es_original = Game.grupo.lider().es_original
	d.color = Game.player_color
	d.metalico = Game.player_metalico
	d.imagen = Game.player_imagen_png
	d.color_alpha = Game.player_color_alpha
	# Las PIEZAS del lider (peinado, cara, ropa, barba, gorro). A mano, como todo lo suyo: no esta en
	# d.plantilla. Ver SaveData.player_aspecto -- hasta ahora no se guardaba ninguna.
	d.player_aspecto = Game.grupo.lider().aspecto.duplicate(true)
	d.ability_internal = Game.ability_internal.duplicate()
	d.ability_consolidado = Game.ability_consolidado.duplicate()
	d.player_level = Game.player_level
	d.ability_base_nivel = Game.ability_base_nivel.duplicate()
	d.player_base_hp = Game.player_base_hp
	d.player_base_attack = Game.player_base_attack
	d.player_base_defense = Game.player_base_defense
	d.player_base_magic = Game.player_base_magic
	d.player_base_speed = Game.player_base_speed
	d.player_base_mp = Game.player_base_mp
	d.player_base_magia_factor = Game.player_base_magia_factor
	d.player_base_crit = Game.player_base_crit
	d.player_base_eficacia = Game.player_base_eficacia
	d.player_base_resist_voluntad = Game.player_base_resist_voluntad
	d.desarrollos_rango = Game.desarrollos_rango.duplicate()
	d.pasivas_rng = Game.pasivas_rng.duplicate()
	d.pasivas_pendientes = Game.grupo.lider().pasivas_pendientes.duplicate()
	d.lider_municion_cargada = Game.grupo.lider().municion_cargada.duplicate(true)
	d.guardianes_vencidos = Game.guardianes_vencidos.duplicate()
	# El GRUPO, sin el lider (ese ya va en los campos planos de aqui arriba; ver el comentario de
	# SaveData.plantilla). Van SIN duplicar: son Resources y Godot los incrusta enteros en el .tres,
	# conservando tanto la identidad entre las dos listas como la de las armas que llevan puestas
	# con las del baul.
	# El lider se saca UNA VEZ, fuera del bucle: lider() rellena el equipo si esta vacio, asi que
	# llamarlo por elemento lo mutaba en la primera vuelta (y ademas eran N llamadas para nada).
	var jefe: PersonajeData = Game.grupo.lider()
	d.plantilla = []
	for pj in Game.plantilla:
		if pj != jefe:
			d.plantilla.append(pj)
	# El equipo que baja, SIN el lider (va en los campos planos) y en su orden fijo. lider_pos guarda
	# en que hueco del equipo estaba la cabeza, para reconstruir el orden EXACTO al cargar (si no,
	# el lider siempre volveria al hueco 1 y se perderia quien iba donde).
	d.equipo = Game.grupo.companeros()
	d.lider_pos = clampi(Game.lider_idx, 0, maxi(0, Game.party.size() - 1))
	# Los estados del LIDER van aparte porque el lider no viaja como PersonajeData (ver
	# SaveData.player_estados). duplicate(true) porque son dicts: sin el, el save y la partida viva
	# compartirian los mismos y seguir jugando reescribiria lo guardado.
	d.player_estados = Game.grupo.lider().estados.duplicate(true)
	d.player_estados_reloj = Game.grupo.lider().estados_reloj
	d.player_current_hp = Game.numeros_jugador.player_hp()
	d.player_herida_vacio = Game.grupo.lider().herida_vacio
	d.player_current_mp = Game.player_current_mp
	d.stamina = float(player.current_stamina) if player != null and "current_stamina" in player else -1.0
	d.money = Game.money
	d.mezcla_exp = Game.grupo.lider().mezcla_exp
	d.metalurgia_exp = 0.0   # fusionada en Herreria (ver _migrar_metalurgia): el campo solo se LEE
	d.peleteria_exp = Game.grupo.lider().peleteria_exp
	d.herreria_exp = Game.grupo.lider().herreria_exp
	d.carpinteria_exp = Game.grupo.lider().carpinteria_exp
	d.cocina_exp = Game.grupo.lider().cocina_exp
	d.esquivas_exp = Game.esquivas_exp
	d.hechizos_exp = Game.hechizos_exp
	d.recitado_exp = Game.recitado_exp
	d.dano_recibido_exp = Game.dano_recibido_exp
	d.dano_infligido_exp = Game.dano_infligido_exp
	d.dano_bloqueado_exp = Game.dano_bloqueado_exp
	d.pack_inicial = Game.pack_inicial_reclamado
	d.velocidad_combate = Game.velocidad_combate
	d.bosses_derrotados = Game.bosses_derrotados.duplicate()
	d.biblioteca = Game.biblioteca.duplicate()
	d.tiradas_novato = Game.tiradas_novato
	d.gacha_historial = Game.gacha_historial.duplicate(true)

	d.crystals = Game.cristales.a_lista()
	d.materiales = Game.bolsa.a_lista()
	d.carbon = Game.carbonera.a_lista()
	d.lampara_llama = Game.lampara_llama
	d.lampara_llama_total = Game.lampara_llama_total
	d.almacen_materiales = Game.baul.a_lista()
	d.bote_dinero = Game.bote_dinero
	d.cofre_equipo = Game.cofre_equipo.duplicate(true)
	d.cofre_consumibles = Game.cofre_consumibles.duplicate(true)
	d.encargos = Game.encargos.duplicate(true)
	d.encargo_next_id = Game.encargos_grupo._encargo_next_id
	d.owned_weapons = Game.owned_weapons.duplicate()
	d.owned_armor = Game.owned_armor.duplicate()
	d.owned_mochilas = Game.owned_mochilas.duplicate()
	d.equipped_mochila = Game.mochila_equipo   # del grupo; el campo del save siempre fue de nivel raiz

	d.equipped_main = Game.equipped_main
	d.equipped_off = Game.equipped_off
	d.equipped_casco = Game.equipped_casco
	d.equipped_pecho = Game.equipped_pecho
	d.equipped_manos = Game.equipped_manos
	d.equipped_pantalones = Game.equipped_pantalones
	d.equipped_botas = Game.equipped_botas
	d.equip_meta = Game.equip_meta.duplicate(true)

	# item_meta va indexado por el PROPIO objeto: se desmonta en dos arrays paralelos y se
	# rearma al cargar (no me fio de que un Resource sobreviva como CLAVE de diccionario).
	# Los materiales y cristales con la meta POR DEFECTO no se guardan: esa meta la crea meta_de()
	# al pintar su color y no significa nada (meta_de la vuelve a crear igual). Habia 755 en su
	# mundo, y en la BD (07/10) cada una ataba un material contado a una fila propia.
	d.meta_items = []
	d.meta_datos = []
	var por_defecto: Dictionary = Game.desgaste._meta_por_defecto()
	for item in Game.objetos.item_meta:
		if (item is MaterialItem or item is Cristal) and Game.objetos.item_meta[item] == por_defecto:
			continue
		d.meta_items.append(item)
		d.meta_datos.append(Game.objetos.item_meta[item] if para_volcado else (Game.objetos.item_meta[item] as Dictionary).duplicate(true))

	# Consumibles: la clave es el .tres de la pocion, o sea un fichero -> basta su ruta.
	d.consumibles = {}
	for c in Game.consumables:
		if c != null and c.resource_path != "":
			d.consumibles[c.resource_path] = int(Game.consumables[c])
	# El cebo puesto va por su ruta, como los demas. Es una eleccion, no una cantidad: si no se
	# guardase, cada partida empezaria pescando a pelo sin haberlo decidido nadie.
	d.cebo = Game.cebo_activo.resource_path if Game.cebo_activo != null else ""

	d.equipped_spells = Game.equipped_spells.duplicate()
	d.hechizos_aprendidos = Game.saber.hechizos_sabidos(Game.grupo.lider()).duplicate()
	d.habilidades_aprendidas = Game.grupo.lider().habilidades_aprendidas.duplicate()
	# El pity del LIDER, a mano: los compañeros lo llevan dentro de su Resource en d.plantilla, pero
	# el lider no esta ahi (ver el comentario del uid del lider mas arriba).
	# duplicate(true) y no a secas: dentro hay un dict por banner con su cuenta y su cola, y una copia
	# superficial dejaria esos de dentro COMPARTIDOS con el personaje vivo.
	d.player_gacha_pity = Game.grupo.lider().gacha_pity.duplicate(true)
	d.player_gacha_n50 = Game.grupo.lider().gacha_n50
	d.player_gacha_n200 = Game.grupo.lider().gacha_n200
	d.player_gacha_total = Game.grupo.lider().gacha_total
	d.loadout_habilidades = Game.grupo.lider().loadout_habilidades.duplicate(true)
	d.nodos_elegidos = Game.grupo.lider().nodos_elegidos.duplicate(true)
	d.dominio = Game.grupo.lider().dominio.duplicate(true)
	d.sin_mejoras = Game.grupo.lider().sin_mejoras.duplicate(true)
	d.basico_arbol = Game.grupo.lider().basico_arbol.duplicate(true)
	d.basico_lineas = Game.grupo.lider().basico_lineas.duplicate(true)
	d.piso_hondo = Game.grupo.lider().piso_hondo
	# HERRAMIENTAS: el baul y las tres equipadas, como instancias (llevan tier/rareza/banda en su
	# item_meta). Se guardan las VARIABLES y no los getters pico()/hoz()/hacha(): el getter devuelve
	# la basica cuando no llevas nada, y guardar eso metería el .tres COMPARTIDO del proyecto dentro
	# del save. Con null se recarga como "sin herramienta", que es lo mismo y no ensucia nada.
	# Los campos legacy (d.pico/hoz/hacha) ya no se escriben.
	d.owned_tools = Game.owned_tools.duplicate()
	d.tool_pico = Game.equipped_pico
	d.tool_hoz = Game.equipped_hoz
	d.tool_hacha = Game.equipped_hacha
	d.tool_cana = Game.equipped_cana
	d.tool_lampara = Game.equipped_lampara
	d.tool_cuchillo = Game.equipped_cuchillo
	d.materiales_vistos = Game.materiales_vistos.duplicate()
	d.registro_pesca = Game.registro_pesca.duplicate(true)

	d.en_mazmorra = en_mazmorra
	d.current_floor = Game.current_floor
	# Con que version del TRAZADO se recorrieron estos pisos (ver SaveData.TRAZADO_ACTUAL): es lo
	# que deja saber, al volver a cargar, si lo guardado de un piso sigue casando con su forma.
	d.trazado = SaveData.TRAZADO_ACTUAL
	# Y con que version de la COLOCACION de los recolectables (ver SaveData.RECOLECTABLES_ACTUAL):
	# el trazado no la cubre, y es la que decide si las marcas del mapa siguen valiendo.
	d.recolectables = SaveData.RECOLECTABLES_ACTUAL
	if player is Node2D:
		d.pos_jugador = (player as Node2D).global_position
	# Guardando desde la ARENA se guarda como si estuvieras en el pueblo: en su porton, no en las
	# coordenadas de la arena (que en el pueblo caerian en cualquier sitio).
	if Game.dev._sin_arena_en_curso:
		d.pos_jugador = PuebloPlano.vuelta_de_arena_px()
	d.memoria_pisos = Game.memoria_pisos.duplicate(true)
	d.mazmorra_persistente = Game.mazmorra_persistente.duplicate(true)
	d.mapa_snapshot = Game.mapa_snapshot.duplicate(true)
	# MULTIJUGADOR, HOST: la libreta de la sesion ES la de mi mundo (se juega en el mio), y durante la
	# sesion el mapa y la niebla viven ahi y no en mis campos (ver mapa_visible / vistas_de_piso). Sin
	# esto, guardar en sesion me dejaria el mapa como estaba antes de abrir la sala: perderia todo lo
	# que hubiera explorado jugando con mi compañero. Al invitado NO le toca esto, que su mundo es otro
	# (ver exportar_partida_invitado, que ademas devuelve estos campos a como estaban al conectar).
	if Net.activo and Net.es_host:
		d.mapa_snapshot = Net.mapa.mapa_sesion().duplicate(true)
		for p in Net.mapa.vistas_sesion_todas():
			var np: int = int(p)
			if not d.mazmorra_persistente.has(np):
				d.mazmorra_persistente[np] = {"agotados": {}, "zonas_vistas": {}}
			(d.mazmorra_persistente[np]["zonas_vistas"] as Dictionary).merge(
				Net.mapa.vistas_sesion(np), true)
	# Estado de la EXPEDICION en curso (para no cometer ni perder mapa por un guardar+recargar a
	# media bajada): el snapshot de trabajo y el baseline de la niebla.
	d.mapa_trabajo = _MapaDif.a_dif(Game.mapa_trabajo, d.mapa_snapshot)   # solo lo que no esta en la libreta
	d.vistas_baseline = _vistas_baseline.duplicate(true)
	d.tiempo_mazmorra = Game.tiempo_mazmorra
	# Y los sellos de los jefes, que desde que van con el reloj de pared tienen sentido fuera de la
	# sesion: si no se guardaran, cerrar el juego levantaria a todos los jefes al instante.
	d.bosses_sello = Game.reloj_jefes.bosses_sello.duplicate()
	_exportar_sesion(d)

	# Cabecera (lo que se ve en la lista de ranuras).
	d.fecha = Time.get_datetime_string_from_system(false, true)
	d.cab_nivel = Game.player_level
	d.cab_piso = Game.current_floor
	d.cab_dinero = Game.money
	d.cab_lugar = ("Mazmorra · piso %d" % Game.current_floor) if en_mazmorra else "Pueblo"

	# MUNDO COMPARTIDO: encima de todo lo de arriba (que sigue siendo lo del que juega AQUI) va el
	# reparto por humanos. Los campos planos se quedan como estan a proposito: sirven de cabecera
	# para la lista y de compatibilidad, pero en un mundo la verdad de cada persona es su JugadorData.
	if Game.grupo.mundo_compartido:
		d.mundo_compartido = true
		d.version_mundo = SaveData.VERSION_MUNDO
		# Los OTROS van tal cual, sin tocarles un pelo: son suyos y yo no los he jugado.
		d.jugadores = Game.grupo.jugadores_mundo.duplicate()
		if Game.grupo.sin_jugador:
			_cabecera_de_sala(d)   # la sala no es nadie: ni "yo" dentro, ni cabecera propia
		else:
			d.jugadores[Identidad.id] = _mi_jugador_data(en_mazmorra, player)
		_PlanosMundo.vaciar_personales(d)   # lo tuyo ya va en tu JugadorData: una sola copia
	return d


# La CABECERA del save de la sala (lo que pinta la lista de mundos) sale del jugador de quien la lanzo:
# el de la sala es un personaje de usar y tirar. Si ese no tiene personaje todavia, del primero que haya.
func _cabecera_de_sala(d: SaveData) -> void:
	var jd = Game.grupo.jugadores_mundo.get(sala_dueno)
	if not (jd is JugadorData):
		for k in Game.grupo.jugadores_mundo:
			if Game.grupo.jugadores_mundo[k] is JugadorData:
				jd = Game.grupo.jugadores_mundo[k]
				break
	if not (jd is JugadorData):
		d.nombre = "sin personajes"
		d.cab_nivel = 0
		d.cab_piso = 1
		d.cab_dinero = 0
		d.cab_lugar = "Pueblo"
		return
	var j := jd as JugadorData
	var l: PersonajeData = null
	if not j.equipo.is_empty():
		l = j.equipo[clampi(j.lider_pos, 0, j.equipo.size() - 1)] as PersonajeData
	if l == null and not j.personajes.is_empty():
		l = j.personajes[0] as PersonajeData
	d.nombre = l.nombre if l != null else j.nombre_visible
	d.cab_nivel = l.level if l != null else 0
	d.cab_piso = maxi(1, j.current_floor)
	d.cab_dinero = j.dinero
	d.cab_lugar = ("Mazmorra · piso %d" % d.cab_piso) if j.en_mazmorra else "Pueblo"
	d.en_mazmorra = false   # el mundo en si no esta en ninguna mazmorra: cada uno lleva su sitio
# De quien sale la CABECERA del save (nombre, nivel, piso y dinero de la lista de mundos): de quien
# lanzo la sala, que es a quien se le enseña el mundo en "Mis mundos".
var sala_dueno: String = ""


# Lo MIO, empaquetado. Ojo: aqui las listas de personajes SI llevan al lider (un JugadorData es
# autonomo; ver la cabecera de jugador_data.gd).
func _mi_jugador_data(en_mazmorra: bool, player: Node) -> JugadorData:
	var jd := JugadorData.new()
	jd.id = Identidad.id
	jd.nombre_visible = Identidad.nombre
	jd.personajes = []
	for pj in Game.plantilla:
		if pj is PersonajeData:
			(pj as PersonajeData).dueno = Identidad.id   # que el personaje sepa de quien es
			jd.personajes.append(pj)
	jd.equipo = Game.party.duplicate()
	jd.lider_pos = clampi(Game.lider_idx, 0, maxi(0, Game.party.size() - 1))
	jd.dinero = Game.money
	jd.crystals = Game.cristales.a_lista()
	jd.materiales = Game.bolsa.a_lista()
	jd.carbon = Game.carbonera.a_lista()
	jd.lampara_llama = Game.lampara_llama
	jd.lampara_llama_total = Game.lampara_llama_total
	jd.consumibles = {}
	for c in Game.consumables:
		if c != null and c.resource_path != "":
			jd.consumibles[c.resource_path] = int(Game.consumables[c])
	jd.cebo = Game.cebo_activo.resource_path if Game.cebo_activo != null else ""
	jd.owned_mochilas = Game.owned_mochilas.duplicate()
	jd.equipped_mochila = Game.mochila_equipo
	jd.owned_tools = Game.owned_tools.duplicate()
	jd.equipped_pico = Game.equipped_pico
	jd.equipped_hoz = Game.equipped_hoz
	jd.equipped_hacha = Game.equipped_hacha
	jd.equipped_cana = Game.equipped_cana
	jd.equipped_lampara = Game.equipped_lampara
	jd.equipped_cuchillo = Game.equipped_cuchillo
	jd.baul = _baul_sin_equipar()
	jd.velocidad_combate = Game.velocidad_combate
	jd.gacha_historial = Game.gacha_historial.duplicate(true)
	jd.registro_pesca = Game.registro_pesca.duplicate(true)
	jd.mezcla_exp = Game.grupo.lider().mezcla_exp
	jd.metalurgia_exp = 0.0   # fusionada en Herreria (ver _migrar_metalurgia): el campo solo se LEE
	jd.peleteria_exp = Game.grupo.lider().peleteria_exp
	jd.herreria_exp = Game.grupo.lider().herreria_exp
	jd.carpinteria_exp = Game.grupo.lider().carpinteria_exp
	jd.cocina_exp = Game.grupo.lider().cocina_exp
	jd.materiales_vistos = Game.materiales_vistos.duplicate()
	jd.pack_inicial = Game.pack_inicial_reclamado
	jd.en_mazmorra = en_mazmorra
	jd.current_floor = Game.current_floor
	if player is Node2D:
		jd.pos = (player as Node2D).global_position
	jd.fecha_visto = Time.get_datetime_string_from_system(false, true)
	return jd


# MI INVENTARIO: todo lo que tengo y NO lleva puesto nadie de mi grupo (ver JugadorData.baul). Lo
# equipado viaja con cada personaje; si fuera tambien aqui, al volver llegaria dos veces.
func _baul_sin_equipar() -> Array:
	var puesto: Array = [Game.mochila_equipo, Game.equipped_pico, Game.equipped_hoz, Game.equipped_hacha, Game.equipped_cana,
		Game.equipped_lampara, Game.equipped_cuchillo]
	for pj in Game.plantilla:
		if pj is PersonajeData:
			for r in Game.escaparate.RANURAS_A_LA_VISTA:
				puesto.append((pj as PersonajeData).get(r))
	var out: Array = []
	for lista in [Game.owned_weapons, Game.owned_armor, Game.owned_mochilas, Game.owned_tools]:
		for it in lista:
			if it != null and not puesto.has(it) and not out.has(it):
				out.append(it)
	return out


# Al cargar: aparcar a los demas y quedarme con lo mio. Si en este mundo todavia no tengo personaje
# (primera vez que entro), no se adopta nada y me quedo con el grupo de los campos planos -- el alta
# de un jugador nuevo la hace quien abre el mundo.
func _adoptar_mundo_compartido(d: SaveData) -> void:
	Game.grupo.mundo_compartido = d.mundo_compartido
	Game.grupo.jugadores_mundo.clear()
	if not d.mundo_compartido:
		return
	if Game.grupo.sin_jugador:
		# LA SALA: todos aparcados, nadie adoptado. El "yo" que importar_partida monto con los campos
		# planos (los del ultimo que guardo) se tira: no es nadie aqui.
		for k in d.jugadores:
			if d.jugadores[k] is JugadorData:
				Game.grupo.jugadores_mundo[String(k)] = d.jugadores[k]
		Game.plantilla.clear()
		Game.party.clear()
		Game.lider_idx = 0
		Game.grupo.asegurar_uids()
		print("[sala] mundo cargado sin jugador: %d jugadores aparcados" % Game.grupo.jugadores_mundo.size())
		return
	var yo_id: String = Identidad.id
	for k in d.jugadores:
		var jd = d.jugadores[k]
		if jd is JugadorData and String(k) != yo_id:
			Game.grupo.jugadores_mundo[String(k)] = jd
	var mio = d.jugadores.get(yo_id)
	if mio is JugadorData:
		_adoptar_jugador(mio as JugadorData)
	else:
		print("[mundo] no tengo personaje en este mundo todavia (identidad ", yo_id, ")")
	# BACKFILL de uids para los mundos ya guardados: pudieron entrar personajes sin uid antes de que
	# multi_menu lo pusiera. Sin esto seguirian siendo fantasmas para siempre (ver asegurar_uids).
	Game.grupo.asegurar_uids()


# EL INVITADO ADOPTA SU JUGADOR, el que le acaba de mandar el host (ver Net.partida._tu_jugador).
#
# Es el mismo mecanismo que al cargar un mundo del disco, pero la partida no viene de un fichero:
# viene por cable, y aqui NO hay `importar_partida` que haya montado el mundo antes. Lo unico que
# hace falta ademas de adoptar es la SEMILLA: sin ella `Game.hay_partida()` es falso y dungeon_floor
# echa al menu principal al pisar la mazmorra (ver dungeon_floor: "no hay partida cargada").
# El resto del mundo (baul, bote, cofres, mapa, tienda, atajos) le llega por los canales de sesion
# que ya existian, asi que aqui no se toca.
# MUDARSE: empaqueta el personaje de una de tus ranuras para llevarlo a un mundo compartido.
#
# Se lleva lo de LA PERSONA: el lider, sus acompañantes con el equipo que llevan PUESTO, la bolsa
# (materiales, cristales, consumibles), las mochilas, el dinero y los oficios. NO se lleva el baul de
# armas sueltas ni el almacen de casa: en un mundo compartido esas cosas son del MUNDO y son comunes,
# y volcarle a tu compañero tu almacen entero no es mudarse, es otra cosa. Lo que quieras llevarte de
# casa, recogelo antes a la bolsa (ver recoger_materiales_del_hogar).
#
# LA RANURA DE ORIGEN NO SE TOCA: esto es una COPIA. Sigues teniendo tu partida igual que estaba.
#
# El empaquetado NO remapea los cuarenta campos a mano, y es a proposito: reusa importar_partida()
# (que es quien sabe reconstruir al lider desde los campos planos del save, rearmar item_meta con las
# instancias buenas y realinear equip_meta) y luego _mi_jugador_data(), que es el mismo empaquetador
# que ya usa el guardado de los mundos compartidos. Copiar campo a campo aqui seria una segunda
# version de esa logica, condenada a quedarse atras en cuanto se toque la otra.
#
# OJO: importar_partida PISA el estado vivo de Game. Se llama justo antes de entrar en el mundo, con
# lo que no hay nada que conservar; y al entrar se limpia igual (ver limpiar_mundo_heredado).
# Devuelve null si esa ranura no se puede leer.
func jugador_data_desde_ranura(slot: int) -> JugadorData:
	var info: Dictionary = Perfil.inspeccionar(slot)
	# Solo una partida que este build entiende. Una ranura ILEGIBLE o de otra version NO es un hueco
	# vacio y tampoco es importable: mejor no ofrecerla que traer medio personaje.
	if int(info.get("estado", -1)) != Perfil.OK:
		push_warning("[mudanza] la ranura %d no se puede importar (%s)" % [
			slot, Perfil.motivo_texto(info)])
		return null
	var d: SaveData = info.get("datos") as SaveData
	if d == null:
		return null

	importar_partida(d)
	var jd: JugadorData = _mi_jugador_data(false, null)

	# AL PUEBLO. El piso en el que estaba es de SU mundo, con otra semilla: cargarlo alli seria
	# aparecer en una mazmorra que en ese mundo no existe.
	jd.en_mazmorra = false
	jd.current_floor = 1
	jd.pos = Vector2.ZERO
	# El baul de armas sueltas NO se muda (ver la cabecera): solo lo que llevan puesto.
	jd.baul = []
	print("[mudanza] empaquetado de la ranura %d: %s · %d personajes · %d materiales en la bolsa" % [
		slot, jd.resumen(), jd.personajes.size(), jd.materiales.size()])
	return jd


# BORRA EL MUNDO QUE VENIA DE ANTES, antes de entrar de invitado en el mundo de otro.
#
# El bug: Game es un AUTOLOAD y sobrevive a los cambios de escena. Si venias de pulsar "Continuar"
# en una de tus ranuras y desde ahi te ibas al menu de multijugador a entrar en el mundo de un
# compañero, todo lo que _adoptar_jugador NO toca se quedaba puesto: tu baul de armas, tu almacen,
# tu bote, tus cofres, tu mapa. Te creabas un personaje NUEVO en el mundo ajeno y te lo encontrabas
# con las armas de tu partida de un jugador en el inventario.
#
# Un invitado no pasa por nueva_partida() ni por importar_partida(), que son los dos unicos sitios
# que limpiaban esto, y _congelar_mi_mundo() se salta a proposito en compartido (ver net.gd). O sea
# que no habia NADIE limpiando: de ahi la fuga.
#
# Solo se va lo que es DEL MUNDO. Lo de la PERSONA (grupo, dinero, bolsa, oficios) no se toca aqui:
# eso llega en el JugadorData y lo pone _adoptar_jugador. El estado del mundo del host llega despues
# por los canales de sesion que ya existian (_set_almacen, _set_bote, _set_cofre...).
#
# OJO CON EL MOMENTO EN QUE SE LLAMA: tiene que ser ANTES de reconstruir el JugadorData que viene por
# cable. jd_de_dict -> ficha_de_dict -> deserializar_equipo(registrar=true) METE el equipo del
# personaje en owned_weapons/owned_armor/item_meta, asi que limpiar despues seria borrarle al recien
# llegado justo lo que acaba de traer puesto. Por eso lo llama net.gd al principio de _tu_jugador y
# no esta metido dentro de aplicar_jugador_mundo.
func limpiar_mundo_heredado() -> void:
	# El BAUL y la identidad de cada pieza (tier/rareza/mejoras/durabilidad).
	Game.owned_weapons.clear()
	Game.owned_armor.clear()
	Game.objetos.item_meta.clear()
	# La casa: almacen, hucha y cofres. En el mundo del host son COMUNES y me los va a mandar el.
	Game.baul.vaciar()
	Game.bote_dinero = 0
	Game.cofre_equipo.clear()
	Game.cofre_consumibles.clear()
	_cofre_next_id = 1
	# Los ENCARGOS son progreso DEL MUNDO, como el cofre: apuntan a gente y a herramientas que aqui no
	# existen. Sin esta linea, volver a mi ranura me traeria encargos de otro mundo apuntando al vacio
	# (la misma fuga que hubo con materiales_vistos).
	Game.encargos.clear()
	Game.encargos_grupo._encargo_next_id = 1
	Game.tienda.recompra.clear()
	# El progreso del mundo: los jefes y los guardianes que cayeron son los de MI mundo, no los de este.
	Game.bosses_derrotados.clear()
	Game.guardianes_vencidos.clear()
	# El CUPO del banner de novato es progreso del mundo, igual que los jefes: las 30 tiradas son de
	# ESTE mundo. El host me mandara las que queden en el suyo (_set_tiradas_novato), y las mias
	# vuelven intactas al salir (exportar_partida_invitado). Ojo: aqui SI se limpia, a diferencia de
	# la biblioteca, que es coleccion y no progreso.
	Game.tiradas_novato = 0
	# Lo que CONOCES de los materiales (que sub-tiers te ofrece el herrero / el carpintero). Faltaba
	# aqui, y era el bug de "al invitado le salen todos los sub-tiers del T1 de base": si venias de
	# tu propia partida con cobre veteado descubierto, te lo llevabas puesto al mundo ajeno aunque tu
	# personaje de alli acabara de nacer. Lo tuyo se borra y lo que sepa ESTE personaje llega en su
	# JugadorData (_adoptar_jugador lo repone); si no trae ninguno, empieza sabiendo solo el cobre en
	# bruto, igual que en nueva_partida.
	Game.materiales_vistos.clear()
	# El mapa y la mazmorra: este mundo tiene OTRA semilla, esos pisos no son estos.
	Game.mapa_visto.olvidar_mazmorra()
	Game.mazmorra_persistente.clear()
	Game.mapa_snapshot.clear()
	Game.mapa_trabajo.clear()
	_vistas_baseline.clear()
	Game.tiempo_mazmorra = 0.0
	# Las herramientas SI viajan en el JugadorData desde el 29/07 (las repone _adoptar_jugador), pero
	# aqui se limpian igual que el resto del mundo heredado: las que tengo puestas son de MI partida
	# y no de este mundo. Null = las basicas, que es con lo que cualquiera entra a la mazmorra.
	Game.owned_tools.clear()
	Game.equipped_pico = null
	Game.equipped_hoz = null
	Game.equipped_hacha = null
	Game.equipped_cana = null
	Game.equipped_cuchillo = null
	Game.equipped_lampara = null
	# La carbonera y la llama tambien son de MI partida: llegan en el JugadorData como la lampara.
	Game.carbonera.vaciar()
	Game.lampara_llama = 0.0
	Game.lampara_llama_total = 0.0
	# LA FOTO DE LA ARENA es de MI partida anterior, y es lo mas peligroso de todo lo que se hereda: el
	# pueblo la APLICA al llegar (town._ready -> salir_de_arena, la red de seguridad de la arena), asi
	# que si sigue puesta, pisa al personaje que me acaba de dar el mundo con el de mi partida suelta.
	# Paso el 23/09/2026: entro en la arena con un Aventurero nuevo de un jugador, abrio su mundo, el
	# pueblo le devolvio "todo como al entrar" = el Aventurero, y ESE fue el estado que se guardo en el
	# mundo y se subio a la nube: seis personajes y 109.000 monedas cambiados por un nivel 1 sin nada.
	# Mismo motivo que importar_partida, que ya la limpiaba.
	Game.dev._foto_arena = {}
	Game.reloj_pisos.arena_activa = false
	Game.dev.vuelta_de_arena = false
	# Y que ningun guardado despistado escriba en la ranura que tuviera abierta: aqui se juega en el
	# mundo del host y mi ranura no pinta nada (es la misma razon que en Mundos.abrir()).
	Perfil.ranura_actual = 0
	print("[mundo] limpiado lo que quedaba de mi partida anterior: entro de invitado")


func aplicar_jugador_mundo(jd: JugadorData, semilla: int) -> void:
	Game.grupo.mundo_compartido = true
	Game.grupo.jugadores_mundo.clear()   # los demas jugadores son cosa del host: yo solo tengo lo mio
	if semilla != 0:
		Game.semilla_mundo = semilla
	_adoptar_jugador(jd)
	# Nadie sin uid. Es la otra mitad del arreglo del personaje fantasma: si el que llega viene de una
	# version que no lo ponia (o de un mundo guardado de antes), aqui se le pone. Sin esto no se le
	# podia mandar de encargo ni cobrarle la excelia, y salia como "?" en la lista.
	Game.grupo.asegurar_uids()
	# El aguante del que arranca sale de SU ficha, como al cargar (ver el final de importar_partida).
	var l: PersonajeData = Game.grupo.lider()
	Game._stamina_cargada = l.stamina if l != null else -1.0
	Game.bolsa_pesca.limpiar_curas_pendientes()
	Game.menus_juego.cerrar_menu()


func _adoptar_jugador(jd: JugadorData) -> void:
	# Lo que se adopta ES lo tuyo desde ahora: una foto de la arena sacada antes (de otra partida) lo
	# pisaria al llegar al pueblo. Ver limpiar_mundo_heredado, que es donde paso.
	Game.dev._foto_arena = {}
	var eq: Array = []
	for pj in jd.equipo:
		if pj is PersonajeData and eq.size() < Game.grupo.PARTY_MAX:
			eq.append(pj)
	# OJO: antes esto hacia `return` con el equipo vacio, y ESO ERA PERDIDA DE DATOS. Se salia ANTES
	# de adoptar plantilla, dinero, bolsa y oficios, asi que te quedabas con el personaje y el dinero
	# del ULTIMO QUE GUARDO EL MUNDO. Mientras el equipo no podia vaciarse era inalcanzable; desde que
	# se puede dejar a cualquiera en casa, no. Ahora se adopta todo igual y solo se busca a alguien
	# que lleve el cuerpo, que es lo unico que de verdad faltaba.
	var sin_equipo: bool = eq.is_empty()

	Game.plantilla.clear()
	for pj in jd.personajes:
		if pj is PersonajeData and not Game.plantilla.has(pj):
			Game.plantilla.append(pj as PersonajeData)
	for pj in eq:
		if not Game.plantilla.has(pj):
			Game.plantilla.append(pj)   # por si el .tres viniera descuadrado
	if sin_equipo:
		# El original si lo hay; si no, el primero que haya. lider() no vale aqui: aun no se ha
		# escrito `party` y rellenaria contra la plantilla de la partida anterior.
		var alguien: PersonajeData = null
		for pj in Game.plantilla:
			if pj.es_original and String(pj.dueno) == jd.id:
				alguien = pj
				break
		if alguien == null and not Game.plantilla.is_empty():
			alguien = Game.plantilla[0]
		if alguien != null:
			eq.append(alguien)
			push_warning("[mundo] el JugadorData de %s venia sin equipo: baja %s" % [jd.id, alguien.nombre])
	# .assign() y NO `party = eq`: party es Array[PersonajeData] y eq es un Array pelado (viene de un
	# @export, que no puede llevar tipo de clase). Asignarlo directamente LANZA en Godot 4 y aborta
	# la funcion a media adopcion -- se queda el lider del que guardo, con el dinero del que guardo.
	Game.party.assign(eq)
	Game.lider_idx = clampi(jd.lider_pos, 0, maxi(0, eq.size() - 1))

	Game.money = jd.dinero
	# Vale la lista de antes (un objeto por unidad) y la contada (montones de la base de datos o de la red).
	Game.cristales.vaciar()
	Game.cristales.anadir_lista(jd.crystals)
	Game.bolsa.vaciar()
	Game.bolsa.anadir_lista(jd.materiales)
	Game.carbonera.vaciar()
	Game.carbonera.anadir_lista(jd.carbon)
	Game.bolsa_pesca._migrar_carbon()
	Game.utiles._restaurar_llama(jd.lampara_llama, jd.lampara_llama_total)
	Game.consumables.clear()
	for ruta in jd.consumibles:
		var c: Resource = load(ruta)
		if c != null:
			Game.consumables[c] = int(jd.consumibles[ruta])
	Game.consumo._cargar_cebo(jd.cebo)
	Game.owned_mochilas.assign(jd.owned_mochilas)
	Game.mochila_equipo = jd.equipped_mochila as BackpackData
	Game.owned_tools.assign(jd.owned_tools)
	Game.equipped_pico = jd.equipped_pico as ToolData
	Game.equipped_hoz = jd.equipped_hoz as ToolData
	Game.equipped_hacha = jd.equipped_hacha as ToolData
	Game.equipped_cana = jd.equipped_cana as ToolData
	Game.equipped_lampara = jd.equipped_lampara as ToolData
	Game.equipped_cuchillo = jd.equipped_cuchillo as ToolData
	Game.velocidad_combate = jd.velocidad_combate if jd.velocidad_combate > 0.0 else 1.0
	Game.gacha_historial = jd.gacha_historial.duplicate(true)
	# MI INVENTARIO (lo no equipado). Por red ya llega registrado (jd_de_dict con registrar=true); esto es
	# para el que viene del disco. has() por referencia: lo ya registrado no se duplica.
	for it in jd.baul:
		if it is ArmorData:
			Game.objetos.add_owned_armor(it as ArmorData)
		elif it is BackpackData:
			if not Game.owned_mochilas.has(it):
				Game.owned_mochilas.append(it as BackpackData)
		elif it is ToolData:
			if not Game.owned_tools.has(it):
				Game.owned_tools.append(it as ToolData)
		elif it is Resource:
			Game.objetos.add_owned_weapon(it)
	# El libro del Pescador viaja CON LA PERSONA (como las herramientas): tus records son tuyos,
	# no del mundo en el que los sacaste.
	Game.registro_pesca = (jd.registro_pesca as Dictionary).duplicate(true)
	Game.grupo.lider().mezcla_exp = jd.mezcla_exp
	Game.grupo.lider().metalurgia_exp = maxf(Game.grupo.lider().metalurgia_exp, jd.metalurgia_exp)
	Game.grupo.lider().peleteria_exp = jd.peleteria_exp
	Game.grupo.lider().herreria_exp = jd.herreria_exp
	Game.grupo.lider().carpinteria_exp = jd.carpinteria_exp
	Game.grupo.lider().cocina_exp = jd.cocina_exp
	Game.bolsa_pesca._migrar_metalurgia()
	Game.materiales_vistos = jd.materiales_vistos.duplicate()
	Game.pack_inicial_reclamado = jd.pack_inicial
	Game.objetos._devolver_farolillo_perdido()

	# DONDE SE QUEDO. La expedicion la resuelve quien carga la escena: si la mazmorra ya se cerro,
	# ese piso es de otro mapa (ver la nota de JugadorData.pos).
	Game.current_floor = maxi(1, jd.current_floor)
	pos_cargada = jd.pos if jd.en_mazmorra else Vector2.INF

	# Las player_* leen al lider, que ahora es otro: hay que rederivar las visibles.
	Game.excelia._derivar_visible()
	print("[mundo] adoptado ", jd.resumen())


# La partida del INVITADO en multijugador (hito 6 preventivo: el host guarda por los dos).
#
# No se puede volcar exportar_partida() tal cual: durante la sesion se juega en el mundo del HOST, asi
# que hay campos en Game que son SUYOS y no de mi partida. Se guarda lo del PERSONAJE (nivel, excelia,
# oficios, pasivas, dinero, bolsa, equipo, hechizos, el grupo entero) y se DEVUELVEN a lo que eran al
# entrar en la sesion los del MUNDO: baul y cofres comunes, bote, mapa, vetas agotadas y bosses. Eso
# ultimo es decision del usuario: el progreso del mundo se queda en el mundo del host, porque en el
# suyo no lo ha hecho.
#
# Y se fuerza el PUEBLO: el piso en el que estaba es del mundo del host (otra semilla) y cargar alli
# seria cargar en una mazmorra que no existe en su partida. La contrapartida (avisada) es que pierde
# el SITIO, no el personaje. Conservar el sitio es el hito 6 completo (ver docs/MULTIJUGADOR.md).
func exportar_partida_invitado() -> SaveData:
	var d: SaveData = exportar_partida()
	var mio: Dictionary = Net.partida.mundo_propio_congelado()
	if mio.is_empty():
		return d   # no estoy de invitado: nada que devolver

	# --- Lo del MUNDO, de vuelta a como era al entrar en la sesion ---
	d.almacen_materiales = (mio["almacen_materiales"] as Array).duplicate()
	d.bote_dinero = int(mio["bote_dinero"])
	d.cofre_equipo = (mio["cofre_equipo"] as Array).duplicate(true)
	d.cofre_consumibles = (mio["cofre_consumibles"] as Dictionary).duplicate(true)
	d.encargos = (mio["encargos"] as Array).duplicate(true)
	d.encargo_next_id = int(mio["encargo_next_id"])
	d.mazmorra_persistente = (mio["mazmorra_persistente"] as Dictionary).duplicate(true)
	d.mapa_snapshot = (mio["mapa_snapshot"] as Dictionary).duplicate(true)
	d.mapa_trabajo = (mio["mapa_trabajo"] as Dictionary).duplicate(true)
	d.bosses_derrotados = (mio["bosses_derrotados"] as Dictionary).duplicate()
	# Los materiales CONOCIDOS vuelven a los que sabia al entrar: los sub-tiers que haya descubierto
	# picando en el mundo del host son de ese mundo, no del mio (ver Net.partida._congelar_mi_mundo).
	d.materiales_vistos = (mio.get("materiales_vistos", {}) as Dictionary).duplicate()
	# La BIBLIOTECA vuelve a la que traje. En la sesion es comun -- lo que lea cualquiera cuenta para
	# todos --, pero lo leido en el mundo del host es de ESE mundo: quedandose, una tarde acompañado
	# te completaria media coleccion y el coleccionable dejaria de serlo.
	d.biblioteca = (mio.get("biblioteca", {}) as Dictionary).duplicate()
	# Y el cupo del novato vuelve a ser EL MIO. Lo que se gastara en el mundo del host es de ese
	# mundo: si me trajera el suyo, una tarde en casa ajena me dejaria sin mis tiradas.
	d.tiradas_novato = int(mio.get("tiradas_novato", 0))
	# vistas_baseline apunta a la niebla de la SESION (ver iniciar_expedicion_mapa): en mi save no
	# significa nada. Se deja vacio; la proxima expedicion en mi mundo lo rehace al entrar.
	d.vistas_baseline = {}

	# --- PUEBLO forzado: mi expedicion era en la mazmorra del host ---
	d.en_mazmorra = false
	d.current_floor = 1
	d.memoria_pisos = {}
	d.pos_jugador = Vector2.ZERO
	d.cab_piso = 1
	d.cab_lugar = "Pueblo"
	return d


# Guarda MI partida de invitado en MI ranura. Vive aqui y no en Net porque es Game quien habla con
# Perfil: llamar a Perfil desde net.gd cierra un ciclo net -> Perfil -> Game -> net y GDScript deja de
# poder inferir los tipos de Game.* dentro de net.gd. Lo llama Net.partida._guardar_ahora.
func guardar_partida_invitado() -> bool:
	return Perfil.guardar_actual_con(exportar_partida_invitado())


# Guarda MI partida, la que sea: la normal, o la de invitado si estoy jugando en el mundo de otro.
# ES EL PUNTO UNICO que debe usar cualquier guardado que no sea el boton del menu de pausa.
#
# Sin esto habia dos autoguardados -- al MORIR y al SUBIR DE NIVEL -- que llamaban a
# Perfil.guardar_actual() a pelo, o sea exportar_partida() entera. En un invitado eso volcaba en SU
# ranura el baul, el mapa, los bosses y el PISO del mundo del HOST: justo lo que
# exportar_partida_invitado existe para evitar.
func guardar_mi_partida() -> bool:
	if Net.ficha.en_accion:
		return true   # la sala esta con la ficha de alguien puesta: lo guarda su juego al recibir la respuesta
	# MUNDO COMPARTIDO: la partida no es de una ranura, es del mundo (user://mundos/<clave>.tres) y
	# lleva dentro a todos los jugadores. Va primero porque en un mundo abierto Perfil.ranura_actual
	# esta a 0 a proposito: cualquier camino que acabara en Perfil solo avisaria de que no hay ranura.
	if Mundos.abierto != "":
		return Mundos.guardar_actual()
	if Net.activo and not Net.es_host:
		# INVITADO EN UN MUNDO COMPARTIDO: mi personaje vive en el mundo del anfitrion, asi que aqui
		# no hay nada que escribir en MI disco. Se le pide a el, que es quien tiene el save (y de paso
		# esto cubre los dos autoguardados que llaman aqui a pelo: morir y subir de nivel).
		if Net.mundo_compartido:
			Net.partida.pedir_guardar_todos()
			return true
		return guardar_partida_invitado()
	return Perfil.guardar_actual()


# LO MIO, empaquetado para mandarselo al anfitrion de un mundo compartido (ver Net.partida._dame_tu_estado).
# Calcula igual que exportar_partida donde estoy: el piso solo cuenta si de verdad estoy en el.
func mi_jugador_data() -> JugadorData:
	if Game.dev.en_foto_de_arena() and not Game.dev._sin_arena_en_curso:
		return Game.dev._sin_arena(mi_jugador_data)
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	var en_mazmorra: bool = piso != null and not Game._muriendo and not Game.dev._sin_arena_en_curso
	return _mi_jugador_data(en_mazmorra, get_tree().get_first_node_in_group("player"))


# Recarga MI ranura tal y como esta en disco. La usa el invitado cuando el host guarda Y CIERRA: se
# vuelve a su mundo leyendo lo que se acaba de guardar, que es la unica forma de asegurar que no se
# lleva nada del mundo del host (baul, mapa, bosses, el piso en el que estaba).
func recargar_mi_partida() -> bool:
	return Perfil.cargar(Perfil.ranura_actual)


func importar_partida(d: SaveData) -> void:
	# GRUPO a estrenar: un lider vacio en el que van cayendo los campos planos de la partida (que
	# es lo que hace todo el cuerpo de esta funcion, via las propiedades que delegan en el). Si no
	# se reemplaza aqui, se cargaria encima del personaje de la partida ANTERIOR de esta sesion.
	Game.dev._foto_arena = {}   # la foto de la arena era de la partida anterior
	Game.reloj_pisos.arena_activa = false
	var yo := PersonajeData.new()
	# ¿Era EL original? Se lee del save, NO se da por hecho. Clavarlo a true era lo que duplicaba la
	# marca cuando guardabas llevando en cabeza a un contratado (ver SaveData.player_es_original).
	yo.es_original = d.player_es_original
	# Su uid es el GUARDADO, no uno nuevo: es la misma persona que cerro el juego. Si el save es
	# anterior al uid viene vacio y se lo pone asegurar_uids() al final de esta funcion.
	yo.uid = d.player_uid
	Game.plantilla = [yo]
	Game.party = [yo]
	Game.lider_idx = 0
	Game.semilla_mundo = d.semilla_mundo
	# Un 0 = partida anterior a la epoca: estrena una (si no, todas las guardadas de antes seguirian
	# viendo el mismo reparto de siempre y pareceria que el cambio no hace nada).
	Game.reloj_pisos.epoca_mazmorra = d.epoca_mazmorra
	if Game.reloj_pisos.epoca_mazmorra == 0:
		Game.reloj_pisos.renovar_epoca()
	Game.player_nombre = d.nombre if d.nombre.strip_edges() != "" else Game.grupo.NOMBRE_POR_DEFECTO
	Game.player_color = d.color
	Game.player_metalico = d.metalico
	Game.player_color_alpha = d.color_alpha
	Game.caras.set_imagen_cuerpo(d.imagen)   # por el setter: hay que tirar la textura cacheada de la anterior
	# LAS PIEZAS DEL LIDER. Vacio = partida anterior a que esto se guardara: se deja el traje de serie
	# que ya trae el personaje, que es exactamente lo que se veia antes.
	if not d.player_aspecto.is_empty():
		Game.grupo.lider().aspecto = d.player_aspecto.duplicate(true)

	Game.ability_internal = d.ability_internal.duplicate()
	# VACIO = partida guardada antes de que existiera el campo: se iguala al interno, o sea, se
	# carga con todo consolidado, que es exactamente como se comportaba. No pierde nada.
	Game.ability_consolidado = d.ability_consolidado.duplicate() if d.ability_consolidado else Game.ability_internal.duplicate()
	Game.player_level = d.player_level
	Game.ability_base_nivel = d.ability_base_nivel.duplicate() if d.ability_base_nivel \
		else PersonajeData._cero_abilities()
	Game.grupo.lider().asegurar_stats()   # una partida de antes de la Voluntad no trae su clave
	Game.player_base_hp = d.player_base_hp
	Game.player_base_attack = d.player_base_attack
	Game.player_base_defense = d.player_base_defense
	Game.player_base_magic = d.player_base_magic
	Game.player_base_speed = d.player_base_speed
	Game.player_base_mp = d.player_base_mp
	Game.player_base_magia_factor = d.player_base_magia_factor
	Game.player_base_crit = d.player_base_crit
	Game.player_base_eficacia = d.player_base_eficacia
	Game.player_base_resist_voluntad = d.player_base_resist_voluntad
	Game.desarrollos_rango = d.desarrollos_rango.duplicate()
	Game.pasivas_rng = (d.pasivas_rng as Dictionary).duplicate() if d.pasivas_rng != null else {}
	Game.grupo.lider().pasivas_pendientes = (d.pasivas_pendientes as Dictionary).duplicate() \
		if d.pasivas_pendientes != null else {}
	Game.grupo.lider().municion_cargada = (d.lider_municion_cargada as Dictionary).duplicate(true) \
		if d.lider_municion_cargada != null else {}
	Game.guardianes_vencidos = d.guardianes_vencidos.duplicate()
	# Los efectos de los desarrollos se leen del RANGO en vivo (no hay interruptores que re-encender).
	Game.player_current_hp = d.player_current_hp
	Game.grupo.lider().herida_vacio = d.player_herida_vacio
	Game.player_current_mp = d.player_current_mp
	Game.money = d.money
	Game.grupo.lider().mezcla_exp = d.mezcla_exp
	Game.grupo.lider().metalurgia_exp = maxf(Game.grupo.lider().metalurgia_exp, d.metalurgia_exp)
	Game.grupo.lider().peleteria_exp = d.peleteria_exp
	Game.grupo.lider().herreria_exp = d.herreria_exp
	Game.grupo.lider().carpinteria_exp = d.carpinteria_exp
	Game.grupo.lider().cocina_exp = d.cocina_exp
	Game.bolsa_pesca._migrar_metalurgia()
	Game.esquivas_exp = d.esquivas_exp
	Game.hechizos_exp = d.hechizos_exp
	Game.recitado_exp = d.recitado_exp
	Game.dano_recibido_exp = d.dano_recibido_exp
	Game.dano_infligido_exp = d.dano_infligido_exp
	Game.dano_bloqueado_exp = d.dano_bloqueado_exp
	# DERIVAR y no actualizar_estado(): cargar la partida NO es descansar. Si esto consolidara,
	# guardar y volver a entrar seria un altar gratis desde cualquier sitio (y era justo lo que
	# pasaba: al llegar al altar ya tenias los numeros nuevos puestos y el boton no sumaba nada).
	Game.excelia._derivar_visible()
	Game.pack_inicial_reclamado = d.pack_inicial
	Game.velocidad_combate = d.velocidad_combate
	Game.bosses_derrotados = d.bosses_derrotados.duplicate()
	# VACIO = partida de antes de que existiera la biblioteca. No hay nada que migrar: se arranca sin
	# ningun tomo leido, que es exactamente lo que era cierto en esa partida.
	Game.biblioteca = d.biblioteca.duplicate() if d.biblioteca else {}
	# 0 = partida anterior al banner de novato: sus 30 tiradas estan intactas, que es lo justo.
	Game.tiradas_novato = d.tiradas_novato
	# Igual que la biblioteca: vacio es una partida anterior al gacha, y empezar sin historial es la
	# verdad de esa partida.
	Game.gacha_historial = d.gacha_historial.duplicate(true) if d.gacha_historial else []
	# El historial de recompra es de SESION: cargar partida no te devuelve el mostrador del
	# tendero tal y como lo dejaste hace tres dias.
	Game.tienda.recompra.clear()

	# Vale la lista de antes (un objeto por unidad) y la contada (montones de la base de datos o de la red).
	Game.cristales.vaciar()
	Game.cristales.anadir_lista(d.crystals)
	Game.bolsa.vaciar()
	Game.bolsa.anadir_lista(d.materiales)
	Game.carbonera.vaciar()
	Game.carbonera.anadir_lista(d.carbon)
	Game.bolsa_pesca._migrar_carbon()
	Game.utiles._restaurar_llama(d.lampara_llama, d.lampara_llama_total)
	Game.baul.vaciar()
	Game.baul.anadir_lista(d.almacen_materiales)
	Game.bote_dinero = d.bote_dinero
	Game.cofre_equipo = d.cofre_equipo.duplicate(true)
	Game.cofre_consumibles = d.cofre_consumibles.duplicate(true)
	# El siguiente id del cofre, por encima del mayor guardado (evita colisiones al meter mas).
	_cofre_next_id = 1
	for e in Game.cofre_equipo:
		_cofre_next_id = maxi(_cofre_next_id, int(e.get("id", 0)) + 1)
	# Los encargos, con el mismo cuidado del contador (los saves viejos traen la lista vacia).
	Game.encargos = d.encargos.duplicate(true)
	Game.encargos_grupo._encargo_next_id = maxi(1, d.encargo_next_id)
	for e in Game.encargos:
		Game.encargos_grupo._encargo_next_id = maxi(Game.encargos_grupo._encargo_next_id, int((e as Dictionary).get("id", 0)) + 1)
		# Los de antes del rework guardaban `tipos` de otro enum: se pasan a grupos aqui, una vez.
		Encargos.migrar(e as Dictionary)
	Game.owned_weapons.assign(d.owned_weapons)
	Game.owned_armor.assign(d.owned_armor)
	Game.owned_mochilas.assign(d.owned_mochilas)

	Game.equipped_main = d.equipped_main
	Game.equipped_off = d.equipped_off
	Game.equipped_casco = d.equipped_casco
	Game.equipped_pecho = d.equipped_pecho
	Game.equipped_manos = d.equipped_manos
	Game.equipped_pantalones = d.equipped_pantalones
	Game.equipped_botas = d.equipped_botas
	Game.equip_meta = d.equip_meta.duplicate(true)
	# La mochila del GRUPO. En los saves de antes este campo llevaba la del lider, que era la que
	# marcaba la capacidad, asi que una partida vieja carga con la mochila correcta y sin migracion.
	# El equipped_mochila que quedara dentro de los PersonajeData guardados lo ignora Godot solo (el
	# @export ya no existe).
	Game.mochila_equipo = d.equipped_mochila as BackpackData

	# Rearmamos item_meta con los MISMOS objetos que hay en el baul/equipo: Godot ha
	# conservado la identidad, asi que la espada equipada y la del baul siguen siendo una.
	Game.objetos.item_meta.clear()
	for i in range(mini(d.meta_items.size(), d.meta_datos.size())):
		Game.objetos.item_meta[d.meta_items[i]] = (d.meta_datos[i] as Dictionary).duplicate(true)

	# MIGRACION de la capacidad base de las mochilas. crear_item() hace base.duplicate(), asi que
	# cada mochila fabricada lleva su 'capacidad' CONGELADA dentro y se serializa asi al save: sin
	# esto, las mochilas de una partida vieja se quedarian con el valor con el que nacieron por
	# mucho que subamos el del .tres. Se les re-clava el de fabrica (el tier y la rareza siguen
	# saliendo de item_meta, que no se toca).
	var mo_base: BackpackData = Game.forja.mochila_base()
	if mo_base != null:
		for m in Game.owned_mochilas:
			if m is BackpackData:
				(m as BackpackData).capacidad = mo_base.capacidad
		# La equipada deberia ser una de owned_mochilas (Godot conserva la identidad al cargar),
		# pero si alguna vez no lo fuera se quedaria con la capacidad vieja justo en la unica
		# mochila que se nota. Un renglon mas y deja de importar.
		if Game.mochila_equipo != null:
			Game.mochila_equipo.capacidad = mo_base.capacidad

	# MISMA MIGRACION PARA LO MAGICO de bastones y varitas: su amplificacion y su velocidad de recitado van
	# congeladas en cada copia, asi que un cambio de balance en baston.tres / varita.tres (15/09/2026: recitado
	# del baston 1.05 -> 0.85) no llegaria a las armas que ya tienes. Se re-clavan las de
	# su plantilla; tier, rareza y mejoras siguen en item_meta y no se tocan.
	# Y LA DEFENSA DE LAS ARMADURAS, por lo mismo (15/09/2026: defensa base 0.5 -> 1.1 y la escalera de
	# materiales cuero 1.0 / hierro 1.4 / hierro completo 1.8 / placas 2.2), y su durabilidad_mult (misma
	# escalera, 15/09/2026).
	# Y EL ATAQUE BASE DE LAS ARMAS cuerpo a cuerpo (15/09/2026: 3.0 -> 3.15, un +5%).
	for it in Game.objetos.item_meta.keys():
		if it is WeaponData and not (it as WeaponData).es_magica:
			var ruta_w: String = Game.plantillas_item.ruta_base_de(it)
			var plantilla_w: Resource = load(ruta_w) if ruta_w != "" and ResourceLoader.exists(ruta_w) else null
			if plantilla_w is WeaponData:
				(it as WeaponData).ataque_base = (plantilla_w as WeaponData).ataque_base
			continue
		if it is ArmorData:
			var ruta_a: String = Game.plantillas_item.ruta_base_de(it)
			var plantilla_a: Resource = load(ruta_a) if ruta_a != "" and ResourceLoader.exists(ruta_a) else null
			if plantilla_a is ArmorData:
				(it as ArmorData).defensa_base = (plantilla_a as ArmorData).defensa_base
				(it as ArmorData).motion_def = (plantilla_a as ArmorData).motion_def
				(it as ArmorData).durabilidad_mult = (plantilla_a as ArmorData).durabilidad_mult
			continue
		if not ((it is WeaponData and (it as WeaponData).es_magica) or it is WandData):
			continue
		if it is WeaponData:
			Game.mejora._devolver_mejoras_melee_de_baston(it)
		var ruta_b: String = Game.plantillas_item.ruta_base_de(it)   # repara la ruta si la meta vieja no la trae
		var plantilla_m: Resource = load(ruta_b) if ruta_b != "" and ResourceLoader.exists(ruta_b) else null
		if plantilla_m != null and plantilla_m.get_script() == it.get_script():
			it.set("magic_amp", plantilla_m.get("magic_amp"))
			it.set("cast_vel_mult", plantilla_m.get("cast_vel_mult"))

	Game.consumables.clear()
	for ruta in d.consumibles:
		var c: Resource = load(ruta)
		if c != null:
			Game.consumables[c] = int(d.consumibles[ruta])
	Game.consumo._cargar_cebo(d.cebo)

	Game.equipped_spells.assign(d.equipped_spells)
	# Los SABIDOS. Una partida anterior al reparto llega con esto vacio, y entonces hechizos_sabidos()
	# los reconstruye desde los equipados la primera vez que alguien pregunta (que es lo correcto:
	# antes esa lista era la unica y por tanto era la de "lo que sabe").
	Game.grupo.lider().hechizos_aprendidos.assign(d.hechizos_aprendidos)
	# Habilidades del lider. Una partida anterior al maestro no trae estos campos y llega con los
	# defaults ([] / {}): eso es exactamente lo que queremos, porque habilidades_equipadas()
	# autorrellena el set con las `inicial` del arma que lleve puesta.
	Game.grupo.lider().habilidades_aprendidas.assign(d.habilidades_aprendidas)
	Game.grupo.lider().loadout_habilidades = d.loadout_habilidades.duplicate(true)
	# Los arboles (22/11). Una partida de antes llega sin ellos: vacios, que es no haber cogido nada.
	Game.grupo.lider().nodos_elegidos = (d.nodos_elegidos as Dictionary).duplicate(true) if d.nodos_elegidos != null else {}
	Game.grupo.lider().dominio = (d.dominio as Dictionary).duplicate(true) if d.dominio != null else {}
	Game.grupo.lider().sin_mejoras = (d.sin_mejoras as Dictionary).duplicate(true) if d.sin_mejoras != null else {}
	Game.grupo.lider().basico_arbol = (d.basico_arbol as Dictionary).duplicate(true) if d.basico_arbol != null else {}
	Game.grupo.lider().basico_lineas = (d.basico_lineas as Dictionary).duplicate(true) if d.basico_lineas != null else {}
	Game.grupo.lider().piso_hondo = maxi(1, int(d.piso_hondo))
	# El pity del lider, la otra punta de lo que se escribe a mano al guardar. Una partida anterior
	# al gacha llega con los tres a 0, que es empezar el pity de cero: correcto.
	Game.grupo.lider().gacha_pity = d.player_gacha_pity.duplicate(true) if d.player_gacha_pity else {}
	Game.grupo.lider().gacha_n50 = d.player_gacha_n50
	Game.grupo.lider().gacha_n200 = d.player_gacha_n200
	Game.grupo.lider().gacha_total = d.player_gacha_total
	# Si venia de una partida sin banners, sus contadores viejos se vuelcan AQUI, al cargar, y no la
	# primera vez que abra el maestro: asi el informe y cualquier otro que mire el pity ya lo ven bien.
	Game.gacha.gacha_migrar_pity(Game.grupo.lider())
	# HERRAMIENTAS. Baul + las tres equipadas, como instancias con su meta.
	#
	# MIGRACION de las partidas anteriores al 29/07: traen d.pico/hoz/hacha (rutas) y los campos
	# nuevos vacios. Se DESCARTAN a proposito, y no se pierde nada: la unica ruta que podian
	# contener era la de una de las tres basicas, porque en el juego no habia forma de conseguir
	# ninguna otra herramienta (ni tienda, ni forja, ni loot). Al quedarse en null, los getters
	# pico()/hoz()/hacha() devuelven esas mismas basicas.
	Game.owned_tools.assign(d.owned_tools)
	Game.equipped_pico = d.tool_pico as ToolData
	Game.equipped_hoz = d.tool_hoz as ToolData
	Game.equipped_hacha = d.tool_hacha as ToolData
	Game.equipped_cana = d.tool_cana as ToolData
	Game.equipped_lampara = d.tool_lampara as ToolData
	Game.equipped_cuchillo = d.tool_cuchillo as ToolData
	Game.registro_pesca = (d.registro_pesca as Dictionary).duplicate(true)
	# Una equipada que NO este en el baul es una herramienta huerfana: no se puede cambiar desde el
	# inventario (que lista owned_tools) y ademas se quedaria fuera del baul para siempre. Godot
	# conserva la identidad al cargar, asi que no deberia pasar; si pasa, se adopta.
	for eq in [Game.equipped_pico, Game.equipped_hoz, Game.equipped_hacha, Game.equipped_cana, Game.equipped_lampara,
			Game.equipped_cuchillo]:
		if eq != null and not Game.owned_tools.has(eq):
			Game.owned_tools.append(eq as ToolData)

	# Lo descubierto. Las partidas de antes de esto lo traen vacio, asi que se reconstruye de lo
	# que tengas encima o en el baul: si no, un veterano con el baul lleno de hierro abriria la
	# forja y no veria ni el hierro.
	Game.materiales_vistos = d.materiales_vistos.duplicate()
	for lista in [Game.bolsa.montones(), Game.baul.montones()]:
		for it in lista:
			if it != null:
				Game.materiales_taller.descubrir((it as MaterialItem).data)

	Game.current_floor = d.current_floor
	# CERRAR EL JUEGO YA NO CIERRA LA MAZMORRA (fase 4 de la BD, 07/10/2026, lo decidio el): vuelven
	# TODOS los pisos como los dejaste, con sus bichos y lo tirado, tambien si guardaste en el pueblo.
	# Antes solo volvia el piso que pisabas. Lo unico que la reinicia es MORIR (Game.muerte.morir_jugador).
	Game.memoria_pisos = d.memoria_pisos.duplicate(true)
	Game.mazmorra_persistente = d.mazmorra_persistente.duplicate(true)
	Game.reloj_pisos._migrar_sellos_a_reloj_de_pared()
	Game.mapa_snapshot = d.mapa_snapshot.duplicate(true)
	Game.mapa_trabajo = _MapaDif.de_dif(d.mapa_trabajo, d.mapa_snapshot)
	_vistas_baseline = d.vistas_baseline.duplicate(true)
	Game.tiempo_mazmorra = d.tiempo_mazmorra
	Game.reloj_jefes.bosses_sello = d.bosses_sello.duplicate()
	pos_cargada = d.pos_jugador if d.en_mazmorra else Vector2.INF
	# En el pueblo tambien (las partidas de antes de esto traen 0,0: esas a la plaza).
	pos_cargada_pueblo = d.pos_jugador if not d.en_mazmorra and d.pos_jugador != Vector2.ZERO else Vector2.INF
	sesion_guardada = {"fotos": d.sesion_fotos_piso.duplicate(true), "suelo": d.sesion_suelo.duplicate(true),
		"suelo_id": d.sesion_suelo_id, "bosses": d.sesion_bosses.duplicate(), "nonces": d.sesion_nonces.duplicate(),
		"posiciones": d.posiciones.duplicate(true), "peleas": d.sesion_peleas.duplicate(true)}
	_rehacer_pisos_de_otro_trazado(d)
	_olvidar_marcas_de_otra_colocacion(d)

	# La PLANTILLA (todos los contratados) y, de entre ellos, el EQUIPO que baja hoy. El equipo se
	# reconstruye con los companeros en su orden guardado y el LIDER (yo, ya en party[0]) insertado
	# en su hueco (lider_pos), para que las posiciones fijas y las teclas 1/2/3 vuelvan igual que las
	# dejaste. Una partida de antes del grupo trae las listas vacias: te quedas solo, como estabas.
	for pj in d.plantilla:
		if pj is PersonajeData and not Game.plantilla.has(pj):
			Game.plantilla.append(pj as PersonajeData)
	# Rearmar party = companeros (en orden, sin el lider) + el lider metido en su hueco. yo ya esta
	# en party[0]: se vacia y se rellena con los companeros, cuidando dejar sitio para el lider.
	Game.party.clear()
	for pj in d.equipo:
		if pj is PersonajeData and not Game.party.has(pj) and Game.party.size() < Game.grupo.PARTY_MAX - 1:
			Game.party.append(pj as PersonajeData)
			if not Game.plantilla.has(pj):
				Game.plantilla.append(pj as PersonajeData)   # por si el .tres viniera descuadrado
	var pos: int = clampi(d.lider_pos, 0, Game.party.size())
	Game.party.insert(pos, yo)
	Game.lider_idx = pos
	# MUNDO COMPARTIDO: hasta aqui se ha cargado la partida "como siempre", o sea con los campos
	# planos del ULTIMO que guardo. Ahora es cuando cada uno se queda con LO SUYO: yo adopto mi
	# JugadorData (y el `yo` de arriba se descarta) y los demas se quedan aparcados intactos.
	# Va justo aqui, ANTES de _realinear_equip_meta(), a proposito: si se hiciera despues, el
	# equip_meta de los personajes adoptados quedaria desatado de item_meta y reparar una pieza no
	# se veria en la ficha (el bug que avisa el comentario de abajo).
	_adoptar_mundo_compartido(d)
	# Con el grupo ya montado y item_meta reconstruido, volver a atar equip_meta a item_meta: sin
	# esto, reparar una pieza no se refleja en inventario/ficha tras cargar (dos copias divergentes).
	Game.desgaste._realinear_equip_meta()
	# El aguante del lider viaja en SU ficha (como el de los companeros), no en una variable aparte:
	# asi cambiar de piso o de escena no le rellena la barra. Aqui se le clava el guardado.
	yo.stamina = d.stamina
	# Los estados del LIDER: los compañeros ya los traen dentro de su PersonajeData (@export), pero
	# el que va en cabeza viaja en los campos planos. Va DESPUES de _adoptar_mundo_compartido, que es
	# quien decide quien es el lider de verdad en un mundo compartido.
	var l_est: PersonajeData = Game.grupo.lider()
	if l_est != null:
		l_est.estados = d.player_estados.duplicate(true)
		l_est.estados_reloj = d.player_estados_reloj

	# Colas de poción a medias: fuera. Los ESTADOS se quedan (false): los platos de cocina duran 20
	# minutos reales y se guardan a proposito, asi que cargar no puede ser una forma de perderlos —
	# ni, del mismo modo, de curarse un veneno gratis.
	Game.bolsa_pesca.limpiar_curas_pendientes(false)
	Game.menus_juego.cerrar_menu()   # sin menus abiertos Y con el arbol despausado: la escena nueva tiene que correr
	debug_panel_open = false
	# El aguante del que arranca. En un MUNDO COMPARTIDO el lider puede ser otro (el que se acaba de
	# adoptar), y el suyo viaja en SU ficha, como el de los acompañantes: el campo plano del save es
	# del ultimo que guardo y no tiene por que ser el mio. En una partida de un jugador lider() ES
	# `yo`, asi que esto vale exactamente lo mismo que antes.
	Game._stamina_cargada = Game.grupo.lider().stamina if Game.grupo.mundo_compartido else d.stamina
	# Los saves anteriores al uid traen el campo vacio (default del @export). Se rellena AQUI, con el
	# grupo y los jugadores del mundo ya montados, para que nadie se quede sin identificador estable.
	Game.grupo.asegurar_uids()
	# Que haya EXACTAMENTE un original por dueño (los saves anteriores a player_es_original traen
	# cero o dos, ver la nota de ese campo). La sala no tiene plantilla que sanear: no se toca a nadie.
	if not Game.grupo.sin_jugador:
		Game.grupo._sanear_originales()
	# Un ENCARGO que apunte a una pieza del cofre que ya no existe la dejaria bloqueada PARA SIEMPRE
	# (un cierre sucio basta). El barrido es barato y se hace en cada carga.
	Game.encargos_grupo._barrer_encargos_huerfanos()
	# Y lo que venciera con el juego CERRADO: corren por reloj real, asi que al volver puede haber
	# varios esperando. Se resuelven aqui, antes de que el jugador pise el pueblo.
	var listos: int = Game.encargos_grupo.repasar_encargos()
	if listos > 0:
		print("[encargos] %d encargo(s) habian vuelto mientras no estabas." % listos)


# EL TRAZADO DE LA PARTIDA ES DE OTRO BUILD. La forma de un piso no se guarda (sale de su semilla,
# o sea del codigo del generador), asi que al cambiar la generacion un piso ya visitado se rehace
# distinto y lo que la partida guardaba de el apunta a sitios que ya no existen: bichos y botin
# dentro de la roca, niebla levantada en salas equivocadas, sellos de vetas en celdas que ahora son
# pared. Se tira todo lo de ESOS pisos y se rehacen de cero (hay que volver a explorarlos).
#
# De momento solo cambian los pisos con JEFE (ver DungeonFloor.SALA_JEFE_MULT): a los demas no se
# les toca ni una celda, asi que se les respeta lo suyo. El dia que cambie el trazado general, esta
# lista es lo unico que hay que ampliar.
#
# Y si habias guardado DENTRO de uno de esos pisos, sales al PUEBLO: aparecer en mitad de un mapa
# que ya no es el que dejaste (dentro de un muro, en el peor caso) es peor que el viaje de vuelta.
# LA MAZMORRA VIVA DEL MUNDO al guardado: con sesion abierta (la sala, o el host de un mundo) sale de
# Net, que es donde vive; sin sesion se vuelve a escribir la que vino al cargar (sesion_guardada).
func _exportar_sesion(d: SaveData) -> void:
	var s: Dictionary = sesion_guardada
	if Net.activo and Net.es_host and Net.mundo_compartido:
		s = Net.pisos.sesion_para_guardar()
	d.sesion_fotos_piso = (s.get("fotos", {}) as Dictionary).duplicate(true)
	d.sesion_suelo = (s.get("suelo", {}) as Dictionary).duplicate(true)
	d.sesion_suelo_id = int(s.get("suelo_id", 1))
	d.sesion_bosses = (s.get("bosses", {}) as Dictionary).duplicate()
	d.sesion_nonces = (s.get("nonces", {}) as Dictionary).duplicate()
	d.posiciones = (s.get("posiciones", {}) as Dictionary).duplicate(true)
	d.sesion_peleas = (s.get("peleas", []) as Array).duplicate(true)


func _rehacer_pisos_de_otro_trazado(d: SaveData) -> void:
	# En limpio SIEMPRE: es un recado de ESTA carga, y una partida al dia no puede heredar el
	# "sales al pueblo" de la que se cargo antes en la misma sesion.
	forzar_pueblo_al_cargar = false
	if d.trazado == SaveData.TRAZADO_ACTUAL:
		return
	var afectados: Array = Game.reloj_jefes.BOSSES.keys()
	# v2 (pasillos mas anchos, 09/10), v3 (la cueva, 08/12) y v4 (las ruinas, 09/12: la cueva se desplaza) cambian la forma
	# de TODOS los pisos. (10/12, playtest: con "< 3" el v4 no entraba y aparecias en tu sitio viejo, dentro de la roca.)
	if d.trazado < SaveData.TRAZADO_ACTUAL:
		for dic in [Game.memoria_pisos, Game.mazmorra_persistente, Game.mapa_snapshot, Game.mapa_trabajo, _vistas_baseline]:
			for piso in (dic as Dictionary).keys():
				if not afectados.has(piso):
					afectados.append(piso)
		if d.en_mazmorra and not afectados.has(Game.current_floor):
			afectados.append(Game.current_floor)
	for piso in afectados:
		Game.memoria_pisos.erase(piso)
		Game.mazmorra_persistente.erase(piso)
		Game.mapa_snapshot.erase(piso)
		Game.mapa_trabajo.erase(piso)
		_vistas_baseline.erase(piso)
	if d.en_mazmorra and afectados.has(Game.current_floor):
		print("[mazmorra] el piso ", Game.current_floor, " se rehace con este build: sales al pueblo")
		forzar_pueblo_al_cargar = true
		Game.current_floor = 1
		pos_cargada = Vector2.INF
	print("[mazmorra] trazado v%d -> v%d: rehechos los pisos %s" % [
		d.trazado, SaveData.TRAZADO_ACTUAL, str(afectados)])


# LA COLOCACION DE LOS RECOLECTABLES ES DE OTRO BUILD (ver SaveData.RECOLECTABLES_ACTUAL). El
# trazado no ha cambiado —los pisos siguen teniendo la misma forma— pero los sitios de recoleccion
# estan en otras celdas, asi que las marcas congeladas de la libreta señalan sitios vacios y los
# sellos de agotado corren el reloj de celdas que ya no son sitio.
#
# No se rehace ningun piso: se borran SOLO las marcas de nodos, y la exploracion (el suelo, las
# escaleras, las salidas, los charcos) se queda. Vuelven a marcarse al volver a pasar por alli.
func _olvidar_marcas_de_otra_colocacion(d: SaveData) -> void:
	if d.recolectables == SaveData.RECOLECTABLES_ACTUAL:
		return
	var pisos: int = _borrar_marcas_de_nodos(Game.mapa_snapshot) + _borrar_marcas_de_nodos(Game.mapa_trabajo)
	for p in Game.mazmorra_persistente:
		var per: Dictionary = Game.mazmorra_persistente[p]
		per["agotados"] = {}
		per["nonces"] = {}
	print("[mazmorra] recolectables v%d -> v%d: borradas las marcas de %d piso(s) del mapa" % [
		d.recolectables, SaveData.RECOLECTABLES_ACTUAL, pisos])


# Quita de una libreta las marcas de NODOS (los vivos y los agotados con su reloj) dejando intacto
# todo lo demas. Devuelve cuantos pisos tenian alguna. Lo usan las dos cosas que invalidan una marca
# sin invalidar el piso: cambiar la COLOCACION (build nuevo) y cerrar la mazmorra (epoca nueva).
func _borrar_marcas_de_nodos(libreta: Dictionary) -> int:
	var n: int = 0
	for p in libreta:
		var s = libreta[p]
		if not (s is Dictionary):
			continue
		var tenia: bool = not (s.get("vivos", []) as Array).is_empty() \
			or not (s.get("agotados", {}) as Dictionary).is_empty()
		if tenia:
			n += 1
		(s as Dictionary)["vivos"] = []
		(s as Dictionary)["agotados"] = {}
	return n
var _cofre_next_id: int = 1
# True mientras el panel de debug esta abierto: congela al jugador (para poder
# escribir en los campos sin que WASD lo muevan). Lo consulta player.gd.
var debug_panel_open: bool = false
# Interruptores (los pondra a true el sistema de habilidades de desarrollo cuando exista).
# Con esto en false, el oficio solo ACUMULA.
var habilidad_peleteria: bool = false
var habilidad_herreria: bool = false
var habilidad_mezcla: bool = false   # Mezcla (boticaria): sube la prob. de doble poción. Ver mezcla_activa().
