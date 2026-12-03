# ============================================================
#  game.gd  (AUTOLOAD: se llama "Game" y esta disponible en todo el juego)
#  - Guarda las stats del JUGADOR (persisten entre combates, incluida la vida).
#  - Abre la pantalla de combate ENCIMA de la mazmorra (overlay) y pausa el
#    resto del juego mientras dura. Al terminar, reanuda y, si ganaste,
#    elimina al enemigo de la mazmorra.
# ============================================================

extends Node

# ============================================================
#  LOS TEMAS (03/12, memoria trocear-tras-ballesta): lo que antes iba todo aqui, cada cosa en su archivo de scripts/core/game/. Se usan
#  Game.<tema>.<funcion>. LO NUEVO VA EN SU TEMA (o en uno nuevo: const + var aqui), no en este archivo.
# ============================================================
# LO PRIMERO, la pantalla de combate: los temas se cargan unos a otros, y con otro orden dungeon_floor.gd pide vetas.tres con su script a
# medio cargar y no compila (lo canta prueba_cargar_todo).
const _COMBATE_ANTES = preload("res://scenes/ui/combat.tscn")
const _TDesarrollos = preload("res://scripts/core/game/desarrollos.gd")
var desarrollos: _TDesarrollos = _TDesarrollos.new()   # los desarrollos y sus rangos
const _TGacha = preload("res://scripts/core/game/gacha.gd")
var gacha: _TGacha = _TGacha.new()   # la meditacion (gacha)
const _TArenaMapa = preload("res://scripts/core/game/arena_mapa.gd")
var arena_mapa: _TArenaMapa = _TArenaMapa.new()   # las zonas de pelea y la arena tactica en el mapa
const _TEstadosMapa = preload("res://scripts/core/game/estados_mapa.gd")
var estados_mapa: _TEstadosMapa = _TEstadosMapa.new()   # estados, curas e imbuiciones fuera de la pelea
const _TMapaVisto = preload("res://scripts/core/game/mapa_visto.gd")
var mapa_visto: _TMapaVisto = _TMapaVisto.new()   # la libreta del mapa
const _TCaras = preload("res://scripts/core/game/caras.gd")
var caras: _TCaras = _TCaras.new()   # el aspecto
const _TPartidas = preload("res://scripts/core/game/partidas.gd")
var partidas: _TPartidas = _TPartidas.new()   # guardar y cargar la partida
const _TRelojJefes = preload("res://scripts/core/game/reloj_jefes.gd")
var reloj_jefes: _TRelojJefes = _TRelojJefes.new()   # los jefes y su reloj
const _TEncargosGrupo = preload("res://scripts/core/game/encargos_grupo.gd")
var encargos_grupo: _TEncargosGrupo = _TEncargosGrupo.new()   # los encargos
const _TUtiles = preload("res://scripts/core/game/utiles.gd")
var utiles: _TUtiles = _TUtiles.new()   # las herramientas y el farolillo
const _TDesgaste = preload("res://scripts/core/game/desgaste.gd")
var desgaste: _TDesgaste = _TDesgaste.new()   # el estado de cada pieza
const _TConjuros = preload("res://scripts/core/game/conjuros.gd")
var conjuros: _TConjuros = _TConjuros.new()   # el hechizo de entrada, el cargado y el que viaja
const _TConsumo = preload("res://scripts/core/game/consumo.gd")
var consumo: _TConsumo = _TConsumo.new()   # consumibles, cebos, pociones y municion
const _TSaber = preload("res://scripts/core/game/saber.gd")
var saber: _TSaber = _TSaber.new()   # hechizos y habilidades
const _TFicha = preload("res://scripts/core/game/ficha.gd")
var ficha: _TFicha = _TFicha.new()   # la ficha de combate
const _TPlantillasItem = preload("res://scripts/core/game/plantillas_item.gd")
var plantillas_item: _TPlantillasItem = _TPlantillasItem.new()   # las rutas de las plantillas
const _TEscaparate = preload("res://scripts/core/game/escaparate.gd")
var escaparate: _TEscaparate = _TEscaparate.new()   # pasar piezas y fichas por la red, y como se llaman y se ven
const _TTienda = preload("res://scripts/core/game/tienda.gd")
var tienda: _TTienda = _TTienda.new()   # la tienda
const _TMaterialesTaller = preload("res://scripts/core/game/materiales_taller.gd")
var materiales_taller: _TMaterialesTaller = _TMaterialesTaller.new()   # los materiales del taller
const _TForja = preload("res://scripts/core/game/forja.gd")
var forja: _TForja = _TForja.new()   # forjar armas, armaduras, mochilas y herramientas
const _TMejora = preload("res://scripts/core/game/mejora.gd")
var mejora: _TMejora = _TMejora.new()   # mejorar y fundir piezas, y contar lo del hogar
const _TBotica = preload("res://scripts/core/game/botica.gd")
var botica: _TBotica = _TBotica.new()   # pociones y cocina
const _TAlSuelo = preload("res://scripts/core/game/al_suelo.gd")
var al_suelo: _TAlSuelo = _TAlSuelo.new()   # soltar al suelo y recoger
const _TExcelia = preload("res://scripts/core/game/excelia.gd")
var excelia: _TExcelia = _TExcelia.new()   # la subida de habilidades (excelia), el nivel y las pasivas
const _TDev = preload("res://scripts/core/game/dev.gd")
var dev: _TDev = _TDev.new()   # herramientas de desarrollo
const _TEnPelea = preload("res://scripts/core/game/en_pelea.gd")
var en_pelea: _TEnPelea = _TEnPelea.new()   # la pelea
const _TRecolectar = preload("res://scripts/core/game/recolectar.gd")
var recolectar: _TRecolectar = _TRecolectar.new()   # recolectar
const _TContadores = preload("res://scripts/core/game/contadores.gd")
var contadores: _TContadores = _TContadores.new()   # los contadores de cada personaje
# <<< FIN DE LOS TEMAS >>>


# Los temas son hijos: asi tienen get_tree() y corren con el juego parado, como Game.
func _init() -> void:
	for p in get_script().get_script_property_list():
		var t = get(p["name"])
		if t is Node and t.get_script() != null and String(t.get_script().resource_path).begins_with("res://scripts/core/game/"):
			t.name = String(p["name"])
			add_child(t)

# VERSION del juego (SemVer, 0.x = pre-release). Se muestra en el menu principal.
#
# SALE DE project.godot (application/config/version): esa es la UNICA fuente. Antes esto era una
# constante escrita a mano AL LADO del ajuste del proyecto, o sea el mismo numero en dos sitios; al
# subir a 0.8.0 se cambio solo el project.godot y el menu siguio enseñando 0.7.1 durante un dia.
# Para subir de version se toca SOLO project.godot (Proyecto > Ajustes > Aplicacion > Config).
var VERSION: String = ProjectSettings.get_setting("application/config/version", "0.0.0")

# ============================================================
#  EL GRUPO (party)
#  El juego ya no tiene "un jugador": tiene un GRUPO de hasta PARTY_MAX personas, y la de la
#  posicion 0 es la que va EN CABEZA (la que mueves por el mapa, la que mina, la que gasta
#  aguante). Con las teclas 1/2/3 se cambia quien va delante.
#
#  Todo lo que era de "el jugador" (stats, equipo, hechizos, perks) vive ahora en un
#  PersonajeData por cabeza. Para no reescribir las 5000 lineas que ya usaban player_fuerza,
#  equipped_main y compania, esos nombres SIGUEN AQUI pero convertidos en PROPIEDADES que leen
#  y escriben en el LIDER. Es decir: el codigo viejo sigue funcionando palabra por palabra, y
#  ademas pasa a operar sobre quien lleves delante, que es justo lo que queremos (mina el que
#  va en cabeza, corre con SU agilidad, y su Excelia es la que sube).
#
#  Lo que es del GRUPO (dinero, baul, materiales, oficios, mapa) NO se muda: se queda tal cual
#  mas abajo en este mismo fichero.
#
#  Hay DOS listas y no una, y es a proposito:
#    - PLANTILLA: TODA la gente que tienes. No tiene tope. Nadie se despide nunca: a quien
#      contratas se queda para siempre, con su progreso, aunque hoy no lo bajes a la mazmorra.
#    - PARTY: los (como mucho PARTY_MAX) que BAJAN CONTIGO. Es una seleccion de la plantilla,
#      y se cambia en el Hogar. Asi se pueden tener varios equipos montados (uno de pelea, otro
#      de recoleccion) sin perder a nadie por el camino.
#  Los dos arrays guardan los MISMOS objetos: meter a alguien en el party no lo copia.
# ============================================================
const PARTY_MAX := 4

# LA ALTURA DE LOS PERSONAJES en el mundo (jugador, compañeros, otros jugadores, enemigos).
#
# El muñeco ordena sus capas con z que van de unos -600 (lo que cuelga por detras) a ~2560 (el arma
# por delante), y la PIEL de la cabeza cae cerca de 0. Los objetos del mundo (letreros, plantas,
# arboles, vetas) estan a z 0, asi que se pintaban ENTRE la piel y los ojos: el usuario veia "las letras
# dentro de la cara" y "las plantas y los arboles dentro de la cara". Subiendo al personaje entero por
# encima (la base se suma a todas sus capas, que son relativas al muñeco) lo del mundo queda detras.
#
# Los enemigos, los proyectiles, los globos de conjuro, las esquirlas de la faena y la mira de pesca
# llevan la MISMA base, para que entre ellos y el jugador todo quede como estaba.
# Techo: 1024 + 2560 = 3584, por debajo de los tejados del pueblo (PiezaPueblo.Z_ENCIMA) y del tope de
# Godot (4096).
const Z_PERSONAJES := 1024

# LOS PERSONAJES SE ORDENAN POR SU ALTURA (09/10, el 22 del playtest 08/10: "el arma y el casco del de detras se pintan
# encima del de delante"). Antes todas las capas de todos los muñecos compartian el mismo abanico de z (de -600 a 2560),
# asi que entre dos personajes se mezclaban capa a capa. Ahora cada muñeco numera sus capas de 2 en adelante (en el
# orden de siempre, ver MunecoJugador._compactar_z) y cada uno tiene SU BANDA: el de mas arriba en pantalla la mas baja.
# El de delante queda entero por delante. Lo reparte _ordenar_munecos cada fotograma.
const BANDA_MUNECO := 48
const MAX_BANDAS := 50
# Lo que va ENCIMA DE LOS PERSONAJES (los efectos de golpe, la sangre, los proyectiles): por encima de todas las bandas.
# Antes era 'Z_PERSONAJES + 80', que caia ENTRE capas: encima del torso pero debajo del pelo y la cara de todos.
const Z_ENCIMA_PERSONAJES := Z_PERSONAJES + BANDA_MUNECO * MAX_BANDAS

# UN ENEMIGO PEGADO A UN PERSONAJE. Con los dos a la misma base, el bicho empataba con la PIEL de la cabeza
# (z ~0 del muñeco) y un slime que estaba DETRAS se pintaba dentro de la cara (captura del usuario, 16/09).
# Asi que cuando esta cerca de alguien se aparta del abanico entero de capas del muñeco (-600..2560): por
# debajo si esta detras (mas arriba en pantalla) y por encima si esta delante. Lejos de todos, la base.
const Z_DETRAS_DE_PERSONAJES := -700
const Z_DELANTE_DE_PERSONAJES := 2600
const CERCA_DE_PERSONAJE := Vector2(56.0, 80.0)

# 'cerca': hasta donde cuenta como pegado. Un ARBOL (resource_node) pasa uno mas grande: mide 68x104 y
# quien esta detras mete el cuerpo entero en la copa aunque su origen quede lejos del tronco.
# 'margen': cuantos px mas al sur que el personaje tiene que estar para ir DELANTE. El arbol pasa uno: en
# la faena de talar el personaje se planta a su lado a la MISMA altura, y ahi tiene que verse el.
func z_frente_a_personajes(nodo: Node2D, cerca: Vector2 = CERCA_DE_PERSONAJE, margen: float = 0.0) -> int:
	var p: Vector2 = nodo.global_position
	var mejor: Node2D = null
	var mejor_d: float = INF
	for n in nodo.get_tree().get_nodes_in_group("aliado"):
		var a := n as Node2D
		if a == null or not a.visible:
			continue
		var d: Vector2 = (a.global_position - p).abs()
		if d.x < cerca.x and d.y < cerca.y and d.length() < mejor_d:
			mejor_d = d.length()
			mejor = a
	if mejor == null:
		return Z_PERSONAJES
	return Z_PERSONAJES + (Z_DETRAS_DE_PERSONAJES if p.y <= mejor.global_position.y + margen else Z_DELANTE_DE_PERSONAJES)

# Los LETREROS del mundo van justo encima del suelo y de los objetos, y DEBAJO de los personajes (lo
# pidio el usuario: que no se pinten por encima de ti).
const Z_LETRERO := 1


# Pone un letrero del mundo a su altura (ver Z_LETRERO) y, si es un Label, con CONTORNO NEGRO: letras
# blancas sin borde se perdian sobre la hierba clara y la piedra.
static func elevar_letrero(c: CanvasItem) -> void:
	c.z_as_relative = false
	c.z_index = Z_LETRERO
	if c is Label:
		var l := c as Label
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		if not l.has_theme_constant_override("outline_size"):
			l.add_theme_constant_override("outline_size", 4)
# Arrancan con una persona para que nadie tenga que comprobar si el array esta vacio: una partida
# siempre eres al menos tu. nueva_partida()/importar_partida() las reemplazan.
var plantilla: Array[PersonajeData] = []
var party: Array[PersonajeData] = []

# QUIEN va EN CABEZA, como INDICE dentro de party (no como la posicion 0). Antes el lider ERA
# party[0] y cambiar de lider REORDENABA el array; eso hacia que las barras y las teclas 1/2/3
# bailasen de sitio. Ahora la posicion de cada uno es FIJA (el orden en que entraron al equipo) y
# el lider es solo un puntero: la tecla 2 SIEMPRE es el segundo del equipo, y cambiar de lider solo
# mueve este indice (y la coronita del HUD), sin tocar el orden.
var lider_idx: int = 0

# El que va EN CABEZA. Es el "jugador" de toda la vida (todas las Game.player_* delegan en el).
#
# LA RED DE SEGURIDAD ES LA FUNCION. Desde que se puede dejar a CUALQUIERA en casa (el original ya no
# es intocable), el equipo se puede quedar vacio mientras tienes el Hogar abierto. Este relleno salta
# constantemente -- player._comprobar_grupo cada frame, el combate, el HUD -- asi que pelearse con el
# seria perder; en vez de eso RELLENA CON EL ORIGINAL, que es justo lo que se quiere que pase.
# Resultado: da igual quien lea al lider con el equipo vacio, siempre sale lo correcto. Lo que hace
# home_menu._cerrar es solo adelantarlo para que sea determinista y poder avisar.
func lider() -> PersonajeData:
	# LA SALA no es nadie: no tiene grupo y no se le puede inventar uno, o ese fantasma acabaria dentro
	# del save del mundo. Quien lea "al lider" alli (player_*, el aspecto al presentarse) recibe uno de
	# usar y tirar que no entra nunca en la plantilla.
	if sin_jugador and party.is_empty():
		if _lider_vacio == null:
			_lider_vacio = PersonajeData.new()
			_lider_vacio.nombre = "la sala"   # lo que leen los clientes al presentarse ("Conectado con...")
		return _lider_vacio
	if party.is_empty():
		var pj: PersonajeData = _original_crudo()
		if pj == null:
			# Ni original marcado ni nada: el primero que haya, y si no hay nadie se estrena uno.
			pj = plantilla[0] if not plantilla.is_empty() else PersonajeData.new()
		if not plantilla.has(pj):
			plantilla.append(pj)
		party.append(pj)
		lider_idx = 0
	return party[clampi(lider_idx, 0, party.size() - 1)]

# MI original, o null. Sin fallback a lider(): esta es la que llama lider() cuando el equipo esta
# vacio, asi que si cayera en original() se llamarian en circulo.
func _original_crudo() -> PersonajeData:
	for pj in plantilla:
		if pj.es_original and (not mundo_compartido or String(pj.dueno) == Identidad.id):
			return pj
	return null

# Los COMPANEROS: todos menos el lider, en su ORDEN FIJO de party (no reordenados por quien manda).
func companeros() -> Array[PersonajeData]:
	var out: Array[PersonajeData] = []
	var li: int = clampi(lider_idx, 0, party.size() - 1)
	for i in party.size():
		if i != li:
			out.append(party[i])
	return out

# Los de la plantilla que HOY no bajan (el banquillo del gestor de equipo del Hogar).
func en_el_banquillo() -> Array[PersonajeData]:
	var out: Array[PersonajeData] = []
	for pj in plantilla:
		if not party.has(pj):
			out.append(pj)
	return out

# Pone en cabeza al del hueco i (0 = el primero del equipo). Ya NO reordena: solo mueve el puntero,
# asi que las barras y las posiciones no se tocan. Devuelve true si de verdad cambio el lider.
# Quien llama (player.gd) se encarga de repintar el cuerpo y refrescar el aguante.
func cambiar_lider(i: int) -> bool:
	if i < 0 or i >= party.size() or i == lider_idx:
		return false
	lider_idx = i
	print("[grupo] ahora va en cabeza %s (hueco %d)" % [party[i].nombre, i + 1])
	return true


# AL HUIR, EL QUE HUYE VA EN CABEZA (12/10). La pantalla de pelea lo apunta (combat._accion_huir) y se aplica al
# cerrarla (_aplicar_huida): el grupo sale de donde estaba el que huyo, no salta a donde estaba el lider de antes.
# 'espejo': se pidio desde un espejo, donde el dado lo tira otro: solo cuenta si la pantalla se cierra sin que la pelea
# haya acabado (me he ido). Cada jugador, solo con SU grupo.
var _huida_pj: PersonajeData = null
var _huida_espejo := false

func apuntar_huida(pj: PersonajeData, espejo: bool) -> void:
	if pj == null or not party.has(pj):
		return
	_huida_pj = pj
	_huida_espejo = espejo


#
# EN EL ESPEJO cuenta si de verdad se ha ido: 'huyo' = el personaje salio huyendo (la pantalla lo tiene entre los huidos).
# Antes era "si la pantalla se cierra sin que la pelea haya acabado", y jugando solo por la sala (26/10) huir os saca a
# todos y la pelea acaba con vuestra huida: el que huia no pasaba nunca a ir en cabeza.
func _aplicar_huida(acabada: bool, huyo: bool = false) -> void:
	var pj: PersonajeData = _huida_pj
	var de_espejo: bool = _huida_espejo
	_huida_pj = null
	if pj == null or (de_espejo and acabada and not huyo) or not party.has(pj):
		return
	if cambiar_lider(party.find(pj)):
		var yo: Node = get_tree().get_first_node_in_group("player")
		if yo != null and yo.has_method("refrescar_lider"):
			yo.refrescar_lider()


# Mi personaje (de MI grupo) detras de un combatiente de la pelea, tambien en un espejo (alli las fichas son de
# quien ejecuta la pelea y se reconocen por el nombre).
func pj_mio_de(c) -> PersonajeData:
	var pj: PersonajeData = estados_mapa.pj_de_combatant(c)
	if pj != null and party.has(pj):
		return pj
	if c != null and c is Combatant:
		for p in party:
			if p.nombre == (c as Combatant).nombre:
				return p
	return null


# --- Gestion de la plantilla (taberna y Hogar) ---

# Alguien NUEVO. Entra en la plantilla y, si hay hueco, tambien al equipo que baja hoy.
func fichar(pj: PersonajeData) -> void:
	if pj == null or plantilla.has(pj):
		return
	asegurar_uid(pj)
	plantilla.append(pj)
	# En sesion multi el equipo tiene un CUPO menor que PARTY_MAX (Net.cupo_party; en solitario
	# devuelve PARTY_MAX y no cambia nada): el fichado espera en el hogar si no cabe.
	if party.size() < mini(PARTY_MAX, Net.cupo_party()):
		party.append(pj)
	print("[grupo] ficha %s (plantilla %d, equipo %d)" % [pj.nombre, plantilla.size(), party.size()])
	Net.hogar.marcar_hogar_sucio()   # uno mas en el hogar: entra en el selector de todos

# --- UID: el identificador estable de un personaje (ver personaje_data.gd) ---
# Formato "identidad-microsegundos-contador". Lleva la identidad delante para que dos personas que
# crean un personaje a la vez en maquinas distintas no puedan chocar aunque el reloj coincida, y el
# contador para el caso de crear varios en el mismo microsegundo (los packs iniciales).
var _uid_seq: int = 0

func nuevo_uid() -> String:
	_uid_seq += 1
	return "%s-%d-%d" % [Identidad.id, Time.get_ticks_usec(), _uid_seq]

func asegurar_uid(pj: PersonajeData) -> void:
	if pj != null and String(pj.uid).is_empty():
		pj.uid = nuevo_uid()

# Rellena los que vengan vacios. Es para los saves ANTERIORES al uid (donde el campo no existia) y
# para los personajes que llegan por red de una version vieja: nadie se queda sin identificador.
# Se llama al importar la partida y al adoptar un mundo, que son los dos sitios por los que entra
# gente que no ha pasado por fichar().
func asegurar_uids() -> void:
	for pj in plantilla:
		asegurar_uid(pj)
	for jd in jugadores_mundo.values():
		if jd is JugadorData:
			for pj in (jd as JugadorData).personajes:
				asegurar_uid(pj)

# EXACTAMENTE un `es_original` por dueño en la plantilla.
#
# Los saves anteriores a SaveData.player_es_original pueden traer:
#   - CERO marcados (el caso normal: el lider era el original y su flag no se guardaba) -> se marca
#     al lider, que es literalmente lo que hacia el codigo viejo.
#   - DOS marcados (guardaste llevando en cabeza a un contratado) -> se deja el primero de la
#     plantilla y se limpia el resto.
# Con saves nuevos no hace nada: el flag viaja bien y ya viene uno solo.
func _sanear_originales() -> void:
	var por_dueno: Dictionary = {}   # dueño -> [PersonajeData marcados]
	for pj in plantilla:
		if pj.es_original:
			var d: String = String(pj.dueno)
			if not por_dueno.has(d):
				por_dueno[d] = []
			(por_dueno[d] as Array).append(pj)
	for d in por_dueno:
		var lista: Array = por_dueno[d]
		for i in range(1, lista.size()):
			(lista[i] as PersonajeData).es_original = false
		if lista.size() > 1:
			print("[grupo] %d personajes venian marcados como original (dueño '%s'): se deja a %s." % [
				lista.size(), d, (lista[0] as PersonajeData).nombre])
	# Nadie marcado para MI: el lider lo es (es el caso de todos los saves de antes de este campo).
	if _original_crudo() == null:
		var l: PersonajeData = lider()
		l.es_original = true
		if mundo_compartido and String(l.dueno).is_empty():
			l.dueno = Identidad.id


# ¿Soy quien resuelve los encargos? En solitario si; en sesion, solo el host (la resolucion tira
# dados: si la corriera cada maquina, cada uno veria un botin distinto).
func es_host_de_encargos() -> bool:
	return not Net.activo or Net.es_host

# El personaje con ese uid dentro de los OTROS jugadores del mundo (los que viven aparcados en
# jugadores_mundo, no en mi plantilla).
func _pj_en_mundo(uid: String) -> PersonajeData:
	if uid.is_empty():
		return null
	for jd in jugadores_mundo.values():
		if jd == null:
			continue
		for pj in (jd as JugadorData).personajes:
			if pj is PersonajeData and String((pj as PersonajeData).uid) == uid:
				return pj
	return null


# ============================================================
#  EL ARTESANO: quien está trabajando en el oficio
#
#  Lo eliges tú en la pantalla del oficio, y NO tiene por qué ser el líder: puedes mandar a curtir a
#  cualquiera de tu plantilla, incluidos los que hoy se quedan en el Hogar (que es donde tiene
#  sentido: mientras tú bajas, alguien se queda trabajando).
#
#  Lo que cambia según quién sea:
#    - la EXPERIENCIA del oficio se le apunta A ÉL (peleteria_exp), que es lo que desbloquea su
#      desarrollo al subir de nivel;
#    - y el BONUS del oficio lo pone ÉL (peleteria_activa): mandar a uno que no lo tiene curte peor,
#      pero es así como ese personaje aprende. Elegir tiene peso a propósito.
#
#  Se guarda por UID y no por referencia: el objeto puede reconstruirse al cargar o al llegar del
#  mundo compartido. Si ese uid ya no está en la plantilla (lo mudaste, cargaste otra partida), cae
#  solo en el líder, que es lo que hacía siempre antes de que esto existiera.
#
#  UNO POR TALLER (decisión del usuario, 16/09): quien curte no tiene por qué ser quien cocina, así que
#  cada oficio recuerda el suyo, por el id de su desarrollo ("peleteria", "mezcla", "cocina").
#
#  Lo usan la PELETERÍA, la BOTICARIA (Mezcla) y la COCINA. La herrería y la carpintería siguen con el
#  líder hasta que sus pantallas tengan su propio selector.
# ============================================================
var artesanos: Dictionary = {}   # oficio -> uid

func artesano(oficio: String) -> PersonajeData:
	var pj: PersonajeData = pj_por_uid(String(artesanos.get(oficio, "")))
	# El que esta de encargo no esta en el taller: mientras vuelve, trabaja el lider (su eleccion se
	# guarda y vuelve a mandar en cuanto lo recojas).
	return pj if pj != null and not encargos_grupo.esta_de_encargo(pj) else lider()


# 'pj' = null o el líder -> se vuelve al comportamiento de siempre (manda quien vaya en cabeza).
func poner_artesano(oficio: String, pj: PersonajeData) -> void:
	if pj == null or pj == lider():
		artesanos.erase(oficio)
		return
	# El uid puede estar vacío: solo se pone al fichar, y los de un save viejo (o los que monta una
	# herramienta a mano) no han pasado por ahí. Sin esto, elegir a ese personaje guardaba "" y se
	# quedaba mandando el líder, en silencio.
	asegurar_uid(pj)
	artesanos[oficio] = String(pj.uid)


# El de la plantilla con ese uid, o null. Es como los encargos vuelven a encontrar a quien mandaron.
func pj_por_uid(uid: String) -> PersonajeData:
	if uid.is_empty():
		return null
	for pj in plantilla:
		if String(pj.uid) == uid:
			return pj
	return null

# Mete a alguien de la plantilla en el equipo que baja. false si no hay sitio o ya estaba.
func meter_en_equipo(pj: PersonajeData) -> bool:
	if pj == null or party.has(pj) or not plantilla.has(pj) \
			or party.size() >= mini(PARTY_MAX, Net.cupo_party()):
		return false
	party.append(pj)
	# EL HOGAR CAMBIA: hay que publicarlo YA, no dentro de 60 s. Si el compañero tenia a este marcado
	# en el selector de encargos, se le tiene que caer en el acto (ver Net.hogar.marcar_hogar_sucio).
	Net.hogar.marcar_hogar_sucio()
	return true

# CAMBIA EL EQUIPO ENTERO DE GOLPE: quienes van y en que orden, de una vez. Es lo que usa el editor de
# equipo del Hogar al Confirmar, y existe por un bug de multi: alli el arbol NO se pausa, asi que
# "enviar a casa" al ultimo dejaba el equipo vacio un frame, lider() metia solo al ORIGINAL y ese
# hueco ya contaba para el cupo -- no habia forma de quedarte solo con otro personaje. Aqui el equipo
# pasa del estado viejo al nuevo sin pisar nunca el vacio.
#
# 'uids' = los uids de la plantilla, en el orden de la formacion. Devuelve "" si se aplico, o el motivo
# por el que no (para enseñarlo tal cual).
func aplicar_equipo(uids: Array) -> String:
	if uids.is_empty():
		return "Tiene que ir al menos uno."
	var cupo: int = mini(PARTY_MAX, Net.cupo_party())
	if uids.size() > cupo:
		return "Solo caben %d en el equipo." % cupo
	var nuevo: Array[PersonajeData] = []
	for u in uids:
		var pj: PersonajeData = pj_por_uid(String(u))
		if pj == null:
			return "Ese personaje ya no está."
		if nuevo.has(pj):
			continue
		if encargos_grupo.esta_de_encargo(pj):
			return "%s está de encargo." % pj.nombre
		nuevo.append(pj)
	var lider_antes: PersonajeData = lider() if not party.is_empty() else null
	party.assign(nuevo)   # assign y no '=': ver arrays-tipados-por-clase
	var i: int = party.find(lider_antes) if lider_antes != null else -1
	lider_idx = i if i >= 0 else 0
	Net.hogar.marcar_hogar_sucio()
	return ""


# EN QUE PUESTO DE LA FORMACION va este personaje (0 = el primero por la izquierda), o -1 si no va. En
# solitario es su sitio en el equipo; en compañia, en la formacion comun que lleva el host (ver
# net_formacion.gd). Es lo que coloca a cada uno en la fila del combate.
func pos_formacion(uid: String) -> int:
	return Net.formacion.pos_de(uid)


# EL personaje creado al empezar la partida (es_original). Fallback al lider por si un save
# rarisimo no trajera marca: nunca devolver null.
#
# En un MUNDO COMPARTIDO `es_original` es UNO POR PERSONA (el intocable de cada humano), asi que hay
# que filtrar por dueño. Hoy la plantilla de cada maquina solo tiene los personajes de quien juega
# ahi -- los de los demas viven aparcados en jugadores_mundo -- asi que sin el filtro tampoco
# fallaria; pero es un cuchillo boca arriba: el dia que se mezclen, `_aplicar_cupo` metaria en el
# equipo el original de OTRO humano y lo pondria en cabeza (net.gd, el "original deslizado").
func original() -> PersonajeData:
	var pj: PersonajeData = _original_crudo()
	if pj != null:
		return pj
	# En un mundo, si no encuentro MI original, mejor el lider que el original de otro.
	return lider()

# Lo saca del equipo al banquillo (sigue en la plantilla: aqui NO se despide a nadie).
#
# CUALQUIERA puede quedarse en casa, el original incluido, y el equipo SI puede quedarse vacio: es un
# estado transitorio que solo existe con el Hogar abierto (ahi el arbol esta pausado y nadie mueve el
# cuerpo). Al cerrar el menu se rellena solo con el original -- ver lider() y home_menu._cerrar --,
# asi que nunca se guarda vacio ni se entra en combate vacio.
func sacar_del_equipo(pj: PersonajeData) -> bool:
	if pj == null or not party.has(pj):
		return false
	var idx: int = party.find(pj)
	party.erase(pj)
	# Mantener el puntero del lider apuntando a la persona correcta tras quitar un hueco: si el que
	# se va estaba ANTES del lider, todo se corre uno; si era el lider mismo, la cabeza pasa al que
	# ocupe ahora ese hueco (clamp). Sin esto, sacar a alguien podia dejar al lider descuadrado.
	if idx < lider_idx:
		lider_idx -= 1
	# maxi(...) porque con el equipo ya vacio el tope seria -1 y clampi devolveria -1, que es un
	# indice sucio que se acabaria serializando en lider_pos.
	lider_idx = clampi(lider_idx, 0, maxi(0, party.size() - 1))
	Net.hogar.marcar_hogar_sucio()   # vuelve a estar libre: que lo vean todos ya
	return true


# --- TABERNA: contratar ---
# PAGO UNICO: sueltas el dinero una vez y es tuyo para siempre. No hay cuota ni mantenimiento
# porque el grupo YA se paga solo por otro lado: reparar tres armaduras cuesta el triple que una,
# y hay que armar a tres desde cero. Meter encima una cuota por bajada seria cobrar dos veces.
#
# El precio DOBLA con cada persona que ya tengas en la plantilla (menos el primero, que es gratis).
# El segundo es un gasto que un novato puede plantearse; el cuarto es una decision seria. Y como llegan A CERO y desnudos, lo
# que pagas no es potencia: es la PLAZA (un cuerpo mas al que entrenar y equipar).
const PRECIO_FICHAR_BASE := 800
const PRECIO_FICHAR_MULT := 2.0

# EL PRIMER COMPAÑERO ES GRATIS (decision del usuario, 16/09/2026): el inicio se hacia cuesta arriba
# solo, y el primero es el que convierte la partida en un grupo. Y llega con un ARMA de regalo, para que
# no baje a puños (ver fichar_en_taberna). Los demas siguen la escalera de siempre: el segundo cuesta el
# doble de la base (1.600), el tercero el doble de eso... (decidido por el usuario: la escalera NO se corre).
#
# "Primero" = la plantilla solo te tiene a ti. No hace falta guardar nada: de la taberna no se despide
# a nadie, asi que una plantilla de uno es alguien que aun no ha fichado nunca.
func fichaje_gratis() -> bool:
	return plantilla.size() <= 1

func precio_fichar() -> int:
	if fichaje_gratis():
		return 0
	return int(round(PRECIO_FICHAR_BASE * pow(PRECIO_FICHAR_MULT, maxi(0, plantilla.size() - 1))))

# Contrata a alguien recien creado en la taberna. Llega A CERO: nivel 1, las cinco habilidades a
# 0 y sin nada equipado, igual que empezaste tu. Lo que valga saldra de bajarlo a la mazmorra.
# (En el futuro podra haber fichajes especiales que lleguen ya con nivel, stats o desarrollos
# propios; por eso esto solo construye el personaje y no asume que siempre sea un novato.)
# Devuelve el PersonajeData fichado, o null si no llega el dinero.
#
# 'arma_regalo' = la base del arma que trae el PRIMER compañero (una de PACK_ARMAS, las del pack de la
# tienda: la magia te la pagas tu). Llega T1 Comun y ya equipada. En los de pago se ignora.
func fichar_en_taberna(nombre_: String, asp: Dictionary, arma_regalo: Resource = null) -> PersonajeData:
	var gratis: bool = fichaje_gratis()
	var precio: int = precio_fichar()
	if precio > 0 and not tienda.gastar(precio):
		return null
	var pj := PersonajeData.new()
	pj.nombre = nombre_.strip_edges() if nombre_.strip_edges() != "" else NOMBRE_POR_DEFECTO
	# El aspecto entero de una vez (ver PersonajeData.aspecto_completo), y el traje por defecto con
	# SU color: en el _init del Resource el color todavia era blanco.
	pj.aspecto = PersonajeData.aspecto_nuevo(asp.get("color", pj.color))
	pj.aplicar_aspecto(asp)
	fichar(pj)
	if gratis and arma_regalo is WeaponData and PACK_ARMAS.has(arma_regalo.resource_path):
		var arma: Resource = crear_item(arma_regalo, 1, Upgrades.Rareza.COMUN, {})
		ficha.equipar_arma(arma as WeaponData, pj)
		print("[taberna] %s se une GRATIS y trae %s." % [pj.nombre, escaparate.item_display_name(arma)])
	else:
		print("[taberna] %s se une al grupo por %d monedas." % [pj.nombre, precio])
	return pj


# --- Stats del que va EN CABEZA (delegan en lider(); ver el bloque de arriba) ---
var player_level: int:
	get: return lider().level
	set(v): lider().level = v
# Habilidades VISIBLES (las que usa el combate/capacidad). Empiezan a 0 y solo se actualizan al
# DESCANSAR en el altar (actualizar_estado()). Se DERIVAN de ability_consolidado, no del interno:
# lo ganado desde el ultimo descanso esta pendiente hasta que vuelvas.
var player_fuerza: int:
	get: return lider().fuerza
	set(v): lider().fuerza = v
var player_resistencia: int:
	get: return lider().resistencia
	set(v): lider().resistencia = v
var player_destreza: int:
	get: return lider().destreza
	set(v): lider().destreza = v
var player_agilidad: int:
	get: return lider().agilidad
	set(v): lider().agilidad = v
var player_magia: int:
	get: return lider().magia
	set(v): lider().magia = v
var player_voluntad: int:
	get: return lider().voluntad
	set(v): lider().voluntad = v
var player_base_hp: float:
	get: return lider().base_hp
	set(v): lider().base_hp = v
var player_base_attack: float:
	get: return lider().base_attack
	set(v): lider().base_attack = v
var player_base_defense: float:
	get: return lider().base_defense
	set(v): lider().base_defense = v
# Defensa MAGICA base del jugador (espejo de la fisica). Hoy no la usa nadie porque los
# enemigos aun no lanzan hechizos, pero el dia que lo hagan no queremos que el jugador este
# desnudo ante la magia como lo estaban ellos. Ver StatsMath.resolve_spell.
var player_base_magic: float:
	get: return lider().base_magic
	set(v): lider().base_magic = v
var player_base_speed: float:
	get: return lider().base_speed
	set(v): lider().base_speed = v
# Bases que crecen al SUBIR DE NIVEL (bakeo de Magia y Destreza, que no escalaban con la base):
# player_base_mp = maná base (arranca en StatsMath.BASE_MP 20); player_base_magia_factor = factor
# de daño mágico congelado (1.0 neutro); player_base_crit = crítico plano acumulado (Destreza).
var player_base_mp: float:
	get: return lider().base_mp
	set(v): lider().base_mp = v
var player_base_magia_factor: float:
	get: return lider().base_magia_factor
	set(v): lider().base_magia_factor = v
var player_base_crit: float:
	get: return lider().base_crit
	set(v): lider().base_crit = v
var player_base_eficacia: float:
	get: return lider().base_eficacia
	set(v): lider().base_eficacia = v
var player_base_resist_voluntad: float:
	get: return lider().base_resist_voluntad
	set(v): lider().base_resist_voluntad = v
# Vida actual (persiste entre combates). -1 = aun no inicializada (= llena).
var player_current_hp: float:
	get: return lider().current_hp
	set(v): lider().current_hp = v
# Mana actual (persiste entre combates, como la vida). -1 = lleno. Se rellena en
# el altar (descansar) y regenera muy poco por turno en combate (KAN-56).
var player_current_mp: float:
	get: return lider().current_mp
	set(v): lider().current_mp = v

# --- Subida de habilidades (Excelia estilo DanMachi) ---
# Valor INTERNO (float) que sube con el uso. Lo visible (player_*) solo se
# sincroniza al "actualizar estado" (hogar). Rendimientos decrecientes segun
# el interno; dificultad relativa (enemigo/accion facil = sube poco).
var ability_internal: Dictionary:
	get: return lider().ability_internal
	set(v): lider().ability_internal = v
# Lo CONSOLIDADO: el valor que tenia ability_internal en el ultimo "actualizar estado" del altar.
# Lo VISIBLE se deriva de aqui (no del interno), asi que la excelia ganada desde entonces esta
# PENDIENTE: existe (cuenta para stat_total: reto y recoleccion) pero todavia no te la has puesto.
# Descansar en el altar es lo unico que la pasa de un sitio al otro. Ver actualizar_estado().
var ability_consolidado: Dictionary:
	get: return lider().ability_consolidado
	set(v): lider().ability_consolidado = v
# SUBIR DE NIVEL (estilo DanMachi): al subir NO se borra ability_internal (el total acumulado se
# queda OCULTO de fondo, y ademas se INFLA un NIVEL_SPIKE; sigue alimentando recoleccion y el reto
# contra contenido viejo). Lo que se resetea es el VISIBLE: ability_base_nivel guarda el valor de
# ability_internal en el ultimo subir-de-nivel, y el rango VISIBLE de este nivel =
# ability_internal - ability_base_nivel (vuelve a I al subir). El poder de combate se conserva
# porque el efecto de tus basicas se BAKEA en las stats base (ver subir_nivel).
#
# Esa resta (interno - base_nivel) es la unidad de medida de TODO lo que va por nivel: el rango que
# ves, la curva de rendimientos decrecientes de ganar(), y el denominador del reto contra contenido
# de tu nivel (poder_jugador_nivel). Cada nivel es su propia arena y arranca en cero.
var ability_base_nivel: Dictionary:
	get: return lider().ability_base_nivel
	set(v): lider().ability_base_nivel = v
const CRIT_BAKE_MAX := 0.08        # crítico plano que aporta al subir una Destreza MAXIMA (999). PROVISIONAL.
# Estado de la subida de nivel (persistidos, ver save_data):
# Cada NIVEL tiene su propio "guardián del rango": vencerlo desbloquea SU nivel. guardianes_vencidos
# = { nivel_objetivo: true }. Para subir a N hace falta haber vencido al guardián de N (+ rango).
var guardianes_vencidos: Dictionary:
	get: return lider().guardianes_vencidos
	set(v): lider().guardianes_vencidos = v
# {id: rango 1..10} de las habilidades de desarrollo (ver DESARROLLOS)
var desarrollos_rango: Dictionary:
	get: return lider().desarrollos_rango
	set(v): lider().desarrollos_rango = v
# {id: true} pasivas RNG binarias conseguidas (ver PASIVAS_RNG)
var pasivas_rng: Dictionary:
	get: return lider().pasivas_rng
	set(v): lider().pasivas_rng = v
# AGILIDAD por HUIR: no es "correr cerca de un bicho" (eso se farmeaba dandole vueltas alrededor),
# es ABRIR HUECO con uno que te esta persiguiendo. Solo paga el hueco NUEVO, o sea lo que supera la
# mayor distancia que has llegado a sacarle en esa misma persecucion (ver player.gd, marca de agua).
# Es un pago acotado por fuga (de la distancia de ataque a lose_range hay ~176 px), no un goteo
# continuo mientras haya un bicho al lado.
# 0.15, medido EN LIMPIO tras arreglar los dos bugs que mataban la huida (la embestida reseteaba la
# marca de agua, y solo contaba si el bicho perseguia al LIDER). A 0.25 una fuga daba ~1-1.5 por
# persona y tick (2-3 ticks por fuga), y la Agilidad NO se entrena solo huyendo: esquivar y clavar
# criticos la suben tambien en cada combate, asi que la fuga sumando encima la disparaba.
# OJO: el multiplicador de dificultad (hasta x2) y el reto (hasta x5) van ENCIMA de esto, asi que
# huir de algo rapido y de tu nivel paga bastante mas; de uno lento y flojo, casi nada.
#
# SUBIDA x1.5 y DESHECHA el mismo dia (29/07). Se subio porque la Agilidad se quedaba plantada
# frente a Fuerza, pero en la misma tanda se le taparon TRES agujeros —esquivar dentro de una
# habilidad enemiga, critear con una habilidad propia y huir del combate no pagaban NADA— y esos
# son eventos que pasan en cada pelea. Entre las dos cosas se pasaba de largo. Se vuelve a la base
# de siempre y el ajuste lo hacen los agujeros tapados, que es de donde tenia que haber venido.
const GAIN_AGILIDAD_HUIDA := 0.15
# Y lo que CUESTA la fuga multiplica lo que enseña: dejar atras a un bicho lento siendo un rayo no
# entrena nada, y despegarse de uno que te pisa los talones entrena mucho. Se mide con la velocidad
# de persecucion contra la TUYA REAL, con el peso y la armadura DENTRO a proposito: ir cargado te
# hace mas lento y por tanto la fuga vale mas.
#
# No hace falta blindarlo contra el que se cargue aposta para farmear: si te pasas de peso el bicho
# pasa a ser mas rapido que tu, el hueco no se abre y no cobras NADA (ver player._tick_huida, que
# solo paga lo que bate el record). El exploit se castiga solo.
#
# Esto va ENCIMA del reto por poder del enemigo, que es otra cosa: aquel dice CONTRA QUE huyes
# (un bicho del piso 13 multiplica hasta x5), y esto dice CUANTO TE COSTO.
const HUIDA_DIF_FACTOR := 2.0   # ratio de velocidades -> multiplicador
const HUIDA_DIF_MIN := 0.5      # fuga comoda: eres mucho mas rapido que el
const HUIDA_DIF_MAX := 2.0      # fuga agonica: te pisa los talones

func huida_dificultad_mult(vel_perseguidor: float, vel_propia: float) -> float:
	if vel_propia <= 0.0:
		return HUIDA_DIF_MAX
	return clampf(vel_perseguidor / vel_propia * HUIDA_DIF_FACTOR, HUIDA_DIF_MIN, HUIDA_DIF_MAX)
# RESISTENCIA por encajar un golpe. SUBIDA x1.5 (29/07): en el playtest el que hacia de TANQUE
# acababa con mas Fuerza que Resistencia pese a comerse casi todos los golpes de cada pelea, que es
# justo lo contrario de lo que tiene que pasar. El reparto por aggro (RESIS_*) ya estaba, pero
# repartia una tarta demasiado pequeña.
const GAIN_RESISTENCIA_GOLPE := 0.345   # (0.23 x1.5)
# Fuentes de COMBATE para las stats que se farmean mal (bases altas: son eventos
# raros, no ocurren cada turno como el ataque):
# Estas dos se quedan en su valor de siempre (ver GAIN_AGILIDAD_HUIDA sobre el x1.5 deshecho). Lo
# que SI cambio el 29/07 es CUANTAS VECES se cobran: antes solo contaban en el ataque BASICO, y ni
# esquivar dentro de una habilidad enemiga ni clavar un critico con una habilidad propia pagaban
# nada. Eso era media Agilidad de cada pelea perdida, y taparlo ya sube el ritmo sin tocar la base.
const GAIN_AGILIDAD_ESQUIVAR := 0.6   # esquivar un golpe entrena Agilidad (adios correr en circulos)
const GAIN_AGILIDAD_CRITICO := 0.3    # clavar un critico entrena Agilidad (encontrar el hueco)
# HUIR DEL COMBATE (no del mapa: eso es GAIN_AGILIDAD_HUIDA). Se paga por INTENTARLO, salga o no:
# fallar la fuga y comerte el turno tambien enseña, y si solo pagara al escapar el jugador aprenderia
# de la suerte del dado. Base ALTA porque es un evento raro (una vez por pelea como mucho) frente a
# esquivar, que puede pasar varias veces por turno. Lo cobra el GRUPO, mismo criterio que el mapa:
# huyendo corren todos. PROVISIONAL -> Excel/playtest.
const GAIN_AGILIDAD_HUIDA_COMBATE := 0.5
# TOPE del factor de PESO (motion_value) que escala esa ganancia. Al darle critico propio a las
# pesadas (hacha 0.05, mandoble 0.025) critean ~25% mas que antes, y sin tope la Agilidad que
# entrenan se disparaba. El tope les recorta ~20-25% por golpe y NO toca a las ligeras (MV < 1.2).
const GAIN_AGILIDAD_CRIT_MV_MAX := 1.2
# Bloquear con Defender entrena Resistencia EXTRA (KAN-81), aparte de la del golpe encajado.
# Subida x1.25 el 29/07 (menos que el x1.5 del golpe a proposito: lo que faltaba era Resistencia en
# general, no premiar mas todavia al que lleva escudo). Y se le tapo el agujero: la rama de HABILIDAD
# enemiga calculaba el bloqueo para el log pero no pagaba este extra.
const GAIN_RESISTENCIA_BLOQUEO := 0.375   # (0.3 x1.25)
const RESIS_APORTE_EXP := 0.6     # rendimientos decrecientes del desvio
const RESIS_COMPENSA_K := 0.657   # al que esquiva la atencion (grupo de 4: +25% / +50%)
const RESIS_TANQUE_K := 0.25      # al que la atrae (grupo de 4: +14% sin provocar, +19% provocando)
# Magia (KAN-56): entrena SOLO al LANZAR el hechizo (no por frase, para que sea
# predecible). Formula dedicada = GAIN_MAGIA_CAST × mana_factor × reto(enemigo),
# con tope de reto FISICO (5) y rendimientos decrecientes por la Magia interna.
# mana_factor = coste_mana / MAGIA_COSTE_REF -> hechizos caros entrenan mas (ya
# reflejan mas daño/potencia). Contra un slime: Chispa ~1.5, Bola ~3, Tormenta ~5.
#
# Recortado un 10% (era 0.4): en el playtest la Magia subia mas rapido que las demas stats.
#
# OJO al volver a tocarlo: la ganancia es GAIN x (coste_mana / MAGIA_COSTE_REF), asi que el COSTE
# de los hechizos la mueve tambien. Bajarlos todos 1 ya la habia recortado por su cuenta entre un
# 6% (Manto de centellas) y un 17% (Brasa), asi que el recorte TOTAL respecto a lo que se jugo no
# es este 10%: va del 15% al 25% segun el hechizo, y muerde MAS en los baratos -- que es lo que se
# queria, porque eran los que mas entrenaban por punto de maná gastado.
const GAIN_MAGIA_CAST := 0.36
const MAGIA_COSTE_REF := 4.0   # coste de referencia (Chispa) para el factor de mana

# NOTA: las stats base de los enemigos ya NO son globales. Cada EnemyData declara las
# SUYAS (base_hp/base_attack/base_defense/base_speed), porque un goblin y un minotauro no
# son variantes del mismo bicho. El baremo del enemigo comun son los valores por defecto
# de EnemyData (28/3/3/4). El factor de piso (enemy_floor_stat_factor) las escala encima.

# LOS ARBOLES de habilidades y magias (22/11): montar la habilidad con sus nodos (sin class_name: ver mejoras.gd).
const Mejoras = preload("res://scripts/core/mejoras.gd")
const BasicoArbol = preload("res://scripts/core/basico_arbol.gd")
var _drop_pickup_script: GDScript = preload("res://scripts/items/drop_pickup.gd")
# LA PELEA QUE EJECUTA ESTA MAQUINA (etapa 3, 22/10): su estado vive en una PeleaViva. Los nombres de siempre
# (_active_enemies, _active_layer, _cola_combate...) son propiedades que leen de ella: con una pelea, lo de antes.
var pelea: PeleaViva = PeleaViva.new()
var _active_enemies: Array[Node]:   # enemigos del combate en curso (1..4, en orden de setup)
	get: return pelea.enemigos
	set(v): pelea.enemigos = v
var _active_layer: CanvasLayer:   # capa donde vive la pantalla actual
	get: return pelea.capa
	set(v): pelea.capa = v
# Cuando empezo a montarse la pelea en curso (ms). Mientras dura, "hay enemigos apuntados pero no
# hay pantalla" es normal y no hay que destrabar nada. Ver _destrabar_combate.
var _montaje_ms: int:
	get: return pelea.montaje_ms
	set(v): pelea.montaje_ms = v


# ¿Hay una pantalla modal por encima del mapa (combate o extraccion)? Lo consulta el menu de
# PAUSA: ahi no se guarda. Guardar a mitad de un combate seria guardar un estado que luego no
# se puede reconstruir (media pelea, un bicho a medio matar).
func hay_pantalla_abierta() -> bool:
	return _active_layer != null and is_instance_valid(_active_layer)


# --- PILA MODAL: la UNICA duena de get_tree().paused -----------------------------------------
#
# Hoy TODO el que congela el mundo (menus, combate, extraccion, minijuegos) lo hacia con un
# get_tree().paused = true disperso por medio codigo. Aqui se centraliza en una pila: quien
# quiere congelar EMPUJA un modal (entrar_modal) y al cerrarse lo SACA (salir_modal); mientras
# quede algo en la pila, el arbol esta pausado. En UN JUGADOR el comportamiento es IDENTICO al
# de antes: cualquier modal = tiempo parado, como siempre.
#
# La ETIQUETA de tipo no cambia NADA hoy (todos pausan igual). Existe para el FUTURO
# multijugador: sera el metadato con el que se decida que pausas siguen siendo locales de cada
# jugador (MENU, PERSONAJE, SISTEMA) y cuales NO deben congelar el mundo compartido (COMBATE,
# EXTRACCION, RECOLECCION). Hasta que exista la red, es solo una anotacion dormida.
enum Modal { MENU, PERSONAJE, COMBATE, EXTRACCION, RECOLECCION, SISTEMA }

# Fuente comun de todos los menus que pasan por abrir_menu/cerrar_menu (ver mas abajo).
const MENU_TOKEN := "menu"

var _modal_stack: Array = []   # cada item: {"tipo": Modal, "fuente": Object}

func entrar_modal(tipo: int, fuente) -> void:
	# fuente sin tipar a proposito: puede ser un CanvasLayer (combate/extraccion) o el token de
	# texto MENU_TOKEN de los menus. Solo se usa como identidad para emparejar en salir_modal.
	_modal_stack.append({"tipo": tipo, "fuente": fuente})
	_refrescar_pausa()

func salir_modal(fuente) -> void:
	# Quita la entrada MAS RECIENTE de esa fuente. Como todos los modales pausan igual, lo que
	# importa para la pausa es cuantos quedan, no cual: si por lo que sea la fuente no esta,
	# no se toca nada (evita despausar de mas).
	for i in range(_modal_stack.size() - 1, -1, -1):
		# is_same (no ==): la pila mezcla tokens de texto (menus) y objetos (capas de combate);
		# comparar String con Object via == LANZA error en GDScript. is_same da false sin petar.
		if is_same(_modal_stack[i]["fuente"], fuente):
			_modal_stack.remove_at(i)
			break
	_refrescar_pausa()

func limpiar_modales() -> void:
	# Vacia la pila de golpe. Se usa al cambiar de escena (salir al menu principal): el arbol se
	# despausa y no queda ningun residuo en el singleton, que persiste entre escenas.
	_modal_stack.clear()
	_menus_abiertos.clear()   # sus nodos se van con la escena vieja
	_refrescar_pausa()

func hay_modal_de(tipo: int) -> bool:
	for m in _modal_stack:
		if m["tipo"] == tipo:
			return true
	return false

# Version IDEMPOTENTE para menus con _set_open(bool): garantiza que la fuente esta (activo=true)
# o no esta (activo=false) en la pila, sin duplicar ni dejar residuos si se llama dos veces con
# el mismo valor. Reproduce exactamente el viejo "get_tree().paused = abierto".
func fijar_modal(tipo: int, fuente, activo: bool) -> void:
	var presente := false
	for m in _modal_stack:
		if is_same(m["fuente"], fuente):
			presente = true
			break
	if activo and not presente:
		entrar_modal(tipo, fuente)
	elif not activo and presente:
		salir_modal(fuente)

# ¿Hay algun modal abierto? Lo consulta el Player en multi: con un menu delante no se camina ni
# se atacan cosas, aunque el arbol siga corriendo.
func hay_modal() -> bool:
	return not _modal_stack.is_empty()


# ¿Tiene el jugador un MENU delante (inventario, personaje, pausa, ayuda...)? Es lo que, jugando uno solo por la sala,
# para el mundo entero (Net.pausa_solo). No cuentan la pelea (para solo el mapa) ni la pantalla de carga de un piso:
# mientras viajas, la sala tiene que poder montar el piso nuevo.
func menu_de_jugador_abierto() -> bool:
	for m in _modal_stack:
		if m["tipo"] == Modal.COMBATE or m["tipo"] == Modal.EXTRACCION or m["tipo"] == Modal.RECOLECCION:
			continue
		if is_same(m["fuente"], Cargando._TOKEN_PISO):
			continue
		return true
	return false


# ¿El jugador esta ESCRIBIENDO en un campo de texto ahora mismo? Lo consulta todo el que escucha
# teclas de LETRA (las de dev, y las que abren menus): mientras escribes, una tecla es una letra y no
# un atajo. Escribir "Rodrigo" en el nombre de un compañero no puede recargar la escena (R) ni
# mandarte al sandbox (T) ni abrirte el mapa (M).
#
# La primera linea de defensa es escuchar en _unhandled_key_input (un LineEdit con el foco consume las
# teclas imprimibles y alli no llegan). Esto es el CINTURON explicito encima: deja la intencion escrita
# en el codigo en vez de depender de un detalle de despacho del motor.
func escribiendo() -> bool:
	var vp: Viewport = get_viewport()
	if vp == null:
		return false
	var foco: Control = vp.gui_get_focus_owner()
	return foco is LineEdit or foco is TextEdit


# El UNICO sitio que escribe get_tree().paused: asi la pila y el booleano nunca se descuadran.
# Un modal NO pausa el arbol (etapa 4: ya no hay juego sin red) — tu menu es asunto TUYO y el mundo
# compartido sigue vivo (ves a tu companero moverse mientras compras). Lo que no debes hacer tu
# mientras tanto (moverte, atacar) lo corta el Player consultando hay_modal(), no la pausa.
# Nota asumida: las pociones/colas SI tiquean con el menu abierto — inherente a que el tiempo no se
# pare. Net llama a esto al abrir/cerrar sesion para aplicar el regimen que toque.
func _refrescar_pausa() -> void:
	# Y en multi, si la sala se ha quedado sin nube (Net.pausa_red): todos quietos hasta que vuelva.
	# JUGANDO UNO SOLO POR LA SALA (Net.pausa_solo): como en solitario. El juego del humano se para solo con un menu (con
	# la pelea, sus enemigos del mapa se mueven por la red y tienen que verse).
	var solo: bool = Net.pausa_solo >= Net.PAUSA_SOLO_TODO and not Net.soy_sala
	get_tree().paused = Net.pausa_red or solo
	Net.avisar_modales()

# Profundidad actual de la mazmorra (para escalar dificultad). Aun sin pisos: 1.
var current_floor: int = 1

# LA ARENA DE PRUEBAS es, PARA LA RED, un piso mas con este numero ("piso:1000"): asi la lleva la sala
# como cualquier piso (dueña, enemigos por la red, peleas en la sala) sin un camino aparte. PARA EL JUEGO es el piso ARENA_PISO_JUEGO: current_floor lo leen 140 sitios (fuerza de
# los enemigos, botin, luz...) y con 1000 los enemigos saldrian con 1,10^999 de vida. Se construye como
# una sola sala grande (DungeonGenerator.generar_arena) y nada de lo tuyo sobrevive a salir de ella
# (ver entrar_en_arena / salir_de_arena).
const PISO_ARENA := 1000
const ARENA_PISO_JUEGO := 1
# EL PISO QUE SIMULA LA ARENA AHORA (el del boton Aplicar del panel, Net.pisos.pedir_piso_arena). Se guarda aunque no
# estes dentro: al volver a entrar (o al volver a montarla la sala) sigue siendo ese, no el 1 (playtest 09/10: el
# Minotauro del piso 12 volvio con stats del piso 1 al salir y entrar uno de los dos).
var arena_piso_juego: int = ARENA_PISO_JUEGO
var arena_activa := false


# Donde estan los que pelean en una pelea de FICHAS (la sala): lo pone abrir_pelea_de_fichas mientras abre.
var _puntos_arena_fichas: Array:
	get: return pelea.puntos_arena_fichas
	set(v): pelea.puntos_arena_fichas = v

# La arena viva de la pelea en curso, y lo que hay que devolver a su sitio al acabar.
var _arena_nodo: Node:
	get: return pelea.arena_nodo
	set(v): pelea.arena_nodo = v
# MI zona, para volver a anunciarla al que llegue a mi piso con la pelea ya empezada.
var _mi_zona: Dictionary:
	get: return pelea.zona
	set(v): pelea.zona = v

# El UNICO sitio que traduce "voy al piso N" a current_floor (y enciende o apaga la arena).
func fijar_piso(p: int) -> void:
	# LA FOTO DE LA ARENA se saca AL LLEGAR (23/10), no al pedirla: en multi la sala puede no dar el viaje (te pilla una
	# pelea justo entonces) y la foto puesta te habria quitado al salir lo ganado en esa pelea.
	if p == PISO_ARENA and not Net.soy_sala:
		dev.entrar_en_arena()
	arena_activa = p == PISO_ARENA
	current_floor = arena_piso_juego if arena_activa else maxi(1, p)
	# EL PISO MAS HONDO de cada uno del grupo (23/11, lo pide el arbol del basico). La arena no cuenta.
	if not arena_activa:
		for pj in [lider()] + companeros():
			if pj != null and current_floor > int(pj.piso_hondo):
				pj.piso_hondo = current_floor

# El numero de piso PARA LA RED y la memoria del piso: 1000 en la arena, current_floor fuera.
func piso_de_red() -> int:
	return PISO_ARENA if arena_activa else current_floor

# MEMORIA DE LA MAZMORRA: piso -> {"enemigos": [...], "suelo": [...]}. Guarda lo que dejaste
# en cada piso (bichos vivos, cadaveres sin extraer y cosas por el suelo) para que al volver
# este todo donde estaba: una mazmorra es un SITIO, no un decorado que se rehace a tu espalda.
# La FORMA del piso no se guarda: sale sola de la semilla (ver DungeonFloor).
# Dura lo que dura la EXPEDICION: al entrar desde el pueblo se olvida (ver door.gd), o los
# pisos se irian vaciando para siempre y no se podria volver a farmear.
var memoria_pisos: Dictionary = {}

# ESTADO PERSISTENTE de la mazmorra (piso -> {agotados, zonas_vistas}). A diferencia de
# memoria_pisos, esto SOBREVIVE a volver al pueblo: es lo que hace que picar un nodo no se
# resetee al salir y reentrar (era un farmeo hacker: entrabas, picabas, salias, todo nuevo).
#   - agotados: { celda: tiempo_mazmorra en que se pico }. El nodo reaparece cuando pasa su
#     RESPAWN (ver dungeon_floor). Antes era { celda: true } y se borraba con la expedicion.
#   - zonas_vistas: { zona_idx: true }. La niebla del mapa (tecla M).
# Va SEPARADO de memoria_pisos A PROPOSITO: la bandera 'recordado' del piso es
# memoria_pisos.has(piso), y si dejara aqui la entrada del piso, dejaria de POBLARSE de bichos.
var mazmorra_persistente: Dictionary = {}

# Reloj de EXPEDICION: corre mientras estas dentro de la mazmorra, INCLUIDO el tiempo de combate
# y extraccion. Solo lo para un menu abierto. Lo tiquea Game._process (ver mas abajo).
#
# ⚠️ NO LO USES PARA ESPERAS QUE EL JUGADOR CUENTA EN MINUTOS. Se para con cualquier menu abierto y
# no existe con el juego cerrado, asi que "5 minutos" se convierten en doce entre inventarios y
# fichas. Fue el bug del respawn del Rey Slime (media hora para 600 s). Para eso esta reloj_mundo().
# Este sigue valiendo para lo que de verdad es tiempo DE JUEGO -- lo que dura una expedicion.
var tiempo_mazmorra: float = 0.0

# EL RELOJ DE PARED, en segundos. Es el que gobierna todo lo que el jugador espera mirando el reloj:
# los jefes, las vetas picadas y el banco de peces. Sale de Encargos.ahora() (unix time con su
# desfase de pruebas) para que haya UNA sola fuente de hora real en el juego y las pruebas puedan
# adelantarla desde un solo sitio.
func reloj_mundo() -> float:
	return float(Encargos.ahora())

# PARTIDAS DE ANTES DEL RELOJ DE PARED. Los sellos de los nodos agotados se guardaban contra
# tiempo_mazmorra, que arranca en 0 y llega a unos pocos miles; el reloj de pared anda por los
# 1.7e9. Comparar los dos da una resta absurda y, aunque el resultado sea el bueno (todo ha
# cumplido su tiempo, todo vuelve a nacer), dejar numeros de otra escala en el save es la clase de
# cosa que muerde tres versiones despues. Se tiran: perder el sello solo significa que esa veta ya
# esta de pie, que es justo lo que queremos al cargar una partida vieja.
const _SELLO_UNIX_MIN := 1_000_000_000.0   # ~2001; por debajo de esto, es un sello de la escala vieja

func _migrar_sellos_a_reloj_de_pared() -> void:
	var limpiados: int = 0
	for piso in mazmorra_persistente:
		var d: Dictionary = mazmorra_persistente[piso]
		var ag: Dictionary = d.get("agotados", {})
		for celda in ag.keys():
			if float(ag[celda]) < _SELLO_UNIX_MIN:
				ag.erase(celda)
				limpiados += 1
	if limpiados > 0:
		print("[mazmorra] %d sellos de la escala vieja: esos nodos vuelven a estar de pie." % limpiados)

# ============================================================
#  MEDIDOR DE ALBOROTO (dispara los BROTES de pared)
#  La mazmorra te "oye". Todo lo ruidoso -correr, pelear, picar- llena un medidor oculto; ir en
#  sigilo o parado lo baja. Cuando se llena, revienta un cacho de pared cerca de ti y salen varios
#  bichos EMBISTIENDO (ver DungeonFloor.provocar_brote). Es una MECANICA, no un dado: puedes
#  provocarlo (armar escandalo para forzar la pelea gorda) o esquivarlo (ir de puntillas).
#
#  Es estado de EXPEDICION: no va al save, se reinicia al morir o volver al pueblo. Los numeros son
#  de PLAYTEST -> Excel. Solo corre en la mazmorra (en el pueblo no hay paredes que paran).
# ============================================================
# El medidor lo lleva la SALA, uno por piso (PisoVivo.alboroto): ver _sumar_alboroto_piso.
const ALBOROTO_MAX := 150.0         # subido de 100: cuesta mas cebar un brote (correr ~25 s, no ~17)
const ALBOROTO_CORRER := 6.0        # por segundo corriendo
const ALBOROTO_SIGILO := -3.0       # por segundo en sigilo o parado (baja)
const ALBOROTO_ANDAR := 0.0         # andar normal no suma ni resta
# Tras un brote, el medidor no puede volver a dispararse en este tiempo (evita encadenarlos).
const ALBOROTO_ENFRIAMIENTO := 120.0   # subido de 60: el doble de respiro entre brotes


# El movimiento del jugador llama a esto cada frame con su modo (0 sigilo, 1 andar, 2 correr).
# Sube o baja el medidor segun el ruido y, si se llena, dispara el brote.
func tick_alboroto(delta: float, movement_mode: int) -> void:
	if en_pueblo():
		return
	var ritmo: float = ALBOROTO_ANDAR
	if movement_mode == 2:
		ritmo = ALBOROTO_CORRER
	elif movement_mode == 0:
		ritmo = ALBOROTO_SIGILO
	sumar_alboroto(ritmo * delta)


# Suma (o resta) ruido al medidor y dispara el brote si se llena. Publico: lo llaman el combate y
# los minijuegos, no solo el movimiento.
#
# 'causante' = el peer que hizo el ruido (0 = yo): lo pone la red al entregarle al dueño el ruido de otro.
func sumar_alboroto(cuanto: float, causante: int = 0, lugar: String = "") -> void:
	# EN LA SALA (etapa 2) cada piso lleva su medidor: 'lugar' dice de cual es el ruido.
	if lugar != "" and not PisoVivo.un_sitio():
		var pv: PisoVivo = PisoVivo.del_lugar(lugar)
		if pv != null and pv.soy_dueno:
			_sumar_alboroto_piso(pv, cuanto, causante)
		return
	if en_pueblo():
		return
	# El alboroto es del PISO y lo lleva quien lo SIMULA, la sala (es la unica que puede engendrar bichos por la
	# pared: ver dungeon_floor.hay_sitio): mi ruido SE LE MANDA.
	Net.pisos.aportar_alboroto(cuanto, causante)


# Lo mismo, con el medidor de UN piso de la sala. El brote revienta la pared de ESE piso a la vista de quien hizo el
# ruido (o del primer humano que haya en el, si ese ya no esta).
func _sumar_alboroto_piso(pv: PisoVivo, cuanto: float, causante: int) -> void:
	pv.alboroto = clampf(pv.alboroto + cuanto, 0.0, ALBOROTO_MAX)
	if cuanto > 0.0:
		pv.alboroto_causante = causante
	if pv.alboroto < ALBOROTO_MAX or _segundos_motor() < pv.alboroto_enfriando:
		return
	var suelo: Node = pv.primero(&"dungeon_floor")
	if suelo == null or not suelo.has_method("provocar_brote"):
		return
	var donde: Vector2 = Net.posicion_de_peer(pv.alboroto_causante)
	if donde == Vector2.INF or PisoVivo.de(Net._avatares.get(pv.alboroto_causante)) != pv:
		donde = Vector2.INF
		for a in pv.nodos(&"aliado"):
			if is_instance_valid(a) and a.has_meta("peer_id"):
				donde = (a as Node2D).global_position
				break
	if donde != Vector2.INF and suelo.provocar_brote(donde):
		pv.alboroto = 0.0
		pv.alboroto_enfriando = _segundos_motor() + ALBOROTO_ENFRIAMIENTO
		print("[alboroto] ¡el jaleo ha llamado a algo en %s! Brote disparado." % pv.lugar)


func _segundos_motor() -> float:
	return float(Time.get_ticks_msec()) / 1000.0
# Los Combatant del GRUPO en el combate en curso, y la ficha de cada uno, en el MISMO orden en que
# se le pasaron a la pantalla de combate. Sirven para dos cosas: leer sus cooldowns al salir y
# traducir Combatant -> PersonajeData mientras se pelea (excelia y desgaste de cada uno).
var _active_player_cs: Array:
	get: return pelea.aliados_cs
	set(v): pelea.aliados_cs = v
var _active_player_pjs: Array:
	get: return pelea.aliados_pjs
	set(v): pelea.aliados_pjs = v


# MAPA = una LIBRETA (piso -> snapshot congelado) que se pone al dia al ABANDONAR un piso (bajar,
# subir o salir al pueblo). Es a proposito: nada de GPS en vivo. La libreta es AUTONOMA: hornea la
# geometria (las celdas de suelo exploradas), asi el mapa se puede mirar EN EL PUEBLO o de OTRO
# piso, sin el piso vivo delante. Solo aparecen en la libreta los pisos REALMENTE explorados.
#   { "ancho", "alto", "suelo":[cell...], "vivos":[{cell,color}...], "agotados":{cell:tiempo} }
# zonas_vistas SIGUE acumulandose en vivo por debajo (la niebla en vivo); aqui se hornea al salir.
var mapa_snapshot: Dictionary = {}

# SNAPSHOT DE TRABAJO: lo cartografiado en la EXPEDICION en curso. capturar_mapa() escribe AQUI
# (no en el permanente); solo se COMETE a mapa_snapshot al volver al pueblo CON VIDA (ver
# comprometer_mapa). Morir lo descarta -> lo de la bajada se pierde SIN tocar el permanente. Se
# persiste para que guardar/recargar a media expedicion no cometa ni pierda nada por error.
var mapa_trabajo: Dictionary = {}


# ============================================================
#  GUARDAR / CARGAR PARTIDA  (el fichero lo escribe Perfil; aqui se arma el SaveData)
# ============================================================

# Semilla del MUNDO de esta partida: de ella salen todos los mapas (ver DungeonFloor).
# Cada partida nueva estrena la suya, asi que dos ranuras tienen mazmorras distintas.
var semilla_mundo: int = 0

# ÉPOCA de la mazmorra: el numero que distingue ESTA expedicion de la siguiente.
#
# La semilla del piso decide la FORMA (trazado, salas, donde hay charco y donde hay sitios de
# recoleccion) y esa no se mueve nunca: el piso 3 es siempre el mismo piso 3. Lo que decide la
# epoca es el CONTENIDO: que material y que sub-tier sale en cada veta, y que especie y que talla
# de pez hay en el charco. Antes eso tambien colgaba de la semilla a secas, asi que una partida
# entera veia SIEMPRE los mismos peces y los mismos tiers en los mismos sitios.
#
# Cambia solo cuando se CIERRA la mazmorra (ver olvidar_mazmorra): morir, salir por la puerta del
# jefe o cerrar el juego. Dentro de una expedicion es constante, asi que subir al pueblo y volver a
# bajar NO rebaraja nada. Lo que si rebaraja es el respawn de una celda concreta, que lleva su
# propio nonce (ver DungeonFloor._material_del_sitio).
#
# MULTIJUGADOR: manda la del host y viaja con el resto del estado de expedicion (Net.pisos._entrar_ok).
var epoca_mazmorra: int = 0


# La epoca que rige AHORA. En sesion es la del host: si cada maquina usara la suya, el invitado
# veria otra especie de pez y otro sub-tier en la misma veta.
func epoca_actual() -> int:
	if Net.activo and Net.epoca_sesion != 0:
		return Net.epoca_sesion
	if epoca_mazmorra == 0:
		renovar_epoca()   # partida anterior a la epoca (o recien creada): estrena una al vuelo
	return epoca_mazmorra


# Estrena epoca. El 0 esta reservado para "no hay", asi que nunca puede salir.
func renovar_epoca() -> void:
	epoca_mazmorra = randi()
	if epoca_mazmorra == 0:
		epoca_mazmorra = 1


# LA SEMILLA DEL PUEBLO: decide lo que se coloca al azar en el pueblo (hoy, las cañas de pescar del
# muelle). Lo pidio el usuario asi: que cambie al cerrar el juego o al bajar a la mazmorra y volver, pero
# que en multijugador lo veais TODOS igual.
#   - En solitario es esta: nace al azar al arrancar (no se guarda) y la renueva el pueblo al irte de el
#     (town.gd _exit_tree), que es bajar a la mazmorra.
#   - En sesion manda la del HOST (Net.semilla_pueblo), que la renueva cada vez que alguien baja.
var semilla_pueblo: int = randi() | 1


func semilla_pueblo_actual() -> int:
	if Net.activo and Net.semilla_pueblo != 0:
		return Net.semilla_pueblo
	return semilla_pueblo


# ¿Hay una partida en marcha? La semilla es el testigo: nueva_partida() se asegura de que NUNCA
# valga 0, asi que un 0 solo puede significar que nadie ha creado ni cargado nada. Lo pregunta la
# mazmorra para no montarse sin personaje si alguien lanza su escena a pelo desde el editor.
func hay_partida() -> bool:
	return semilla_mundo != 0

# Entras por el ATAJO del selector de pisos (no por la boca de la mazmorra). El acceso directo a un
# piso de boss ES su puerta al pueblo, que esta en el FONDO: apareces ahi, junto a la bajada, no en
# la boca. Si te dejara en la boca tendrias que cruzar el piso entero, que es justo lo que el
# premio del boss te ahorra. De UN SOLO USO: lo consume DungeonFloor._colocar_actores al construir
# el piso, y por eso NO se guarda en la partida (no es estado, es un recado).
var entrada_por_atajo: bool = false


# --- IDENTIDAD del personaje (la elige el jugador al crear la partida, ver main_menu.gd) ---
# Van en el SaveData: cada ranura es un personaje distinto, no una preferencia del perfil.
const NOMBRE_POR_DEFECTO := "Aventurero"
var player_nombre: String:
	get: return lider().nombre
	set(v): lider().nombre = v
var player_color: Color:                   # tiñe su cuerpo por el mapa (player.tscn)
	get: return lider().color
	set(v): lider().color = v
var player_metalico: float:                # acabado metalico del cuerpo (shaders/metal.gdshader)
	get: return lider().metalico
	set(v): lider().metalico = v

# IMAGEN propia del cuerpo, guardada como los BYTES de un PNG (vacio = sin imagen, cuerpo de
# color plano). Se guardan los bytes y NO la ruta al fichero del jugador a proposito: una ruta se
# rompe en cuanto mueve, renombra o borra el original, y la partida se quedaria sin cara. Asi el
# .tres de la ranura es autonomo: se puede copiar de PC y sigue entero, y Perfil.borrar no tiene
# que ir a limpiar ficheros sueltos por ahi. Entra ya encogida y CUADRADA (ver png_cuadrado).
var player_imagen_png: PackedByteArray:
	get: return lider().imagen
	set(v): lider().set_imagen(v)
# Cuanto TIÑE el color por encima de la imagen (0 = imagen limpia, 1 = solo color). Sin imagen da
# igual: la base ya es el color.
var player_color_alpha: float:
	get: return lider().color_alpha
	set(v): lider().color_alpha = v

const SHADER_METAL: Shader = preload("res://shaders/metal.gdshader")


# ============================================================
#  MUNDO COMPARTIDO: varios humanos en UN save
#  Un mundo lleva dentro a todos los que han jugado en el, cada uno con SUS personajes, SU dinero,
#  SU bolsa, SUS oficios y SU sitio, indexados por su identidad (Identidad.id). Como el mundo lo
#  puede abrir cualquiera, al cargar hay que quedarse con lo de uno y APARCAR lo de los demas.
#
#  La regla que mantiene todo lo viejo intacto: si `mundo_compartido` es false -- las 3 ranuras de
#  un jugador y cualquier partida que ya existiera -- nada de esto se ejecuta.
#
#  Y la que hace que sea barato: Game.player_* NO son variables, son propiedades que leen al LIDER.
#  Asi que "adoptar mi personaje" es cambiar el grupo, no copiar cuarenta numeros de sitio.
# ------------------------------------------------------------
var mundo_compartido := false
# Los JugadorData de los OTROS humanos, tal y como estaban en el save. El mio NO esta aqui: el mio
# soy yo (mi grupo, mi dinero, mi bolsa). Se vuelcan verbatim al exportar.
var jugadores_mundo: Dictionary = {}

# SOY LA SALA (fase 3): el Godot sin ventana que tiene el mundo abierto. No es ningun jugador: TODOS
# los JugadorData se quedan aparcados en jugadores_mundo (tambien el de quien la lanzo, que entra como
# un cliente mas) y al guardar se vuelcan tal cual, sin un "yo" encima. Ver scripts/net/sala.gd.
var sin_jugador := false
var _lider_vacio: PersonajeData = null


# Aguante con el que hay que arrancar al jugador tras cargar (-1 = al maximo). Lo lee el
# jugador en su _ready: el nodo aun no existe cuando se importa la partida.
var _stamina_cargada: float = -1.0

func stamina_cargada() -> float:
	var s: float = _stamina_cargada
	_stamina_cargada = -1.0   # de un solo uso: al recargar la escena vuelve a su maximo normal
	return s


# --- MUERTE ---
# Que fraccion de la BOLSA se queda en la mazmorra al caer. Sigue siendo alto: es lo que hace que
# "¿subo a vender o bajo un piso mas?" sea una decision y no un tramite. Bajado del 0.8 al 0.7
# tras el playtest: perder cuatro de cada cinco cosas borraba la expedicion entera y desanimaba a
# bajar, que es justo lo contrario de lo que tiene que provocar.
const MUERTE_PERDIDA := 0.7

# Aviso pendiente de enseñar al aparecer en el pueblo (el jugador acaba de pulsar
# "Continuar" para salir del combate: nada que se pinte en esa pantalla lo va a leer).
var mensaje_muerte: String = ""

# True mientras se resuelve la muerte: le dice a exportar_partida que, aunque el nodo de la
# mazmorra siga vivo, tu ya no estas en ella (te despiertas en el pueblo).
var _muriendo: bool = false


# Has caido en la mazmorra: pierdes MUERTE_PERDIDA de lo que llevabas encima, despiertas en el pueblo
# curado y la expedicion se acaba (la mazmorra se repuebla). El DINERO, el EQUIPO y lo que ya
# tuvieras guardado en el Hogar no se tocan: el castigo es el botin de ESTA bajada.
func morir_jugador() -> void:
	conjuros.olvidar_conjuro_cargado()
	if arena_mapa.es_arena():
		dev._caer_en_arena()
		return
	_muriendo = true
	var perdido: Array = perder_botin_por_muerte()
	var perdidos_c: int = int(perdido[0])
	var perdidos_d: int = int(perdido[1])

	# Despertais ENTEROS, todo el grupo: ya habeis pagado con el botin, no hace falta ademas un
	# paseo al altar con tres fichas a 1 de vida.
	for pj in party:
		pj.current_hp = -1   # -1 = "a tope" (se rellena al vuelo)
		pj.current_mp = -1
		pj.stamina = -1
		pj.set_meta("sin_fuelle", false)
	limpiar_curas_pendientes()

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
	current_floor = 1
	mapa_visto.olvidar_mazmorra()
	# Y PIERDES lo que cartografiaste esta expedicion: el mapa vuelve al baseline de cuando entraste.
	mapa_visto.revertir_mapa_expedicion()

	mensaje_muerte = "Has caído en la mazmorra. Te rescatan, pero el botín se queda abajo: pierdes %d cristal%s y %d material%s." % [
		perdidos_c, "" if perdidos_c == 1 else "es",
		perdidos_d, "" if perdidos_d == 1 else "es"]
	print("[muerte] ", mensaje_muerte, " | te quedan ", cristales.total(), " cristales y ",
		bolsa.total(), " materiales")

	# La muerte se GUARDA SOLA: no vale morir y recargar la partida de hace un rato. Si se
	# pudiera deshacer, el castigo por caer seria decorativo y la decision de "¿subo a vender
	# o bajo un piso mas?" dejaria de tener peso.
	# Por guardar_mi_partida y no por Perfil a pelo: un INVITADO que muere en la mazmorra del host
	# se guardaba con el baul, el mapa y el piso del host metidos en SU partida.
	partidas.guardar_mi_partida()
	_muriendo = false

	get_tree().change_scene_to_file("res://scenes/levels/town.tscn")


# Descarta MUERTE_PERDIDA de una lista de la bolsa: la CANTIDAD es fija (round(n * la fraccion),
# asi es predecible y se puede contar), pero CUALES se pierden es al azar. Devuelve cuantos cayeron.
# Lo que te quitan al caer: MUERTE_PERDIDA de los cristales y de los materiales de la bolsa, al azar (el carbon
# no: es la luz, y sin ella no se vuelve a bajar). Devuelve [cristales perdidos, materiales perdidos].
# Prueba: unitarias/test_bolsa_juego
func perder_botin_por_muerte() -> Array:
	return [_perder_de(cristales), _perder_de(bolsa)]


func _perder_de(m: Monton) -> int:
	var n: int = m.total()
	if n == 0:
		return 0
	return m.quitar_al_azar(mini(n, int(round(float(n) * MUERTE_PERDIDA))))

# --- Escalado del ENEMIGO por PROFUNDIDAD (piso) ---
# NIVEL 1 = pisos 1..13. Dos ejes distintos:
#  - STAT BASE (hp/ataque): GEOMETRICO y SIN techo. Es lo que obliga a subir el RAW
#    del arma (tier) y la DEF de la armadura (tier). Reescalado suave: 1.10^12 ~= 3.19
#    = 1.18^7, o sea el piso 13 tiene la dureza base que antes tenia el piso 8.
#  - HABILIDADES: NO por multiplicador plano, sino por FRANJA de SUMA por piso (ver
#    enemy_ability_sum_band); cada arquetipo ocupa un sub-tramo y reparte por sus pesos.
const FLOOR_STAT_GROWTH := 1.10     # +10%/piso a hp/ataque base (piso13 ~= piso8 de antes)

func enemy_floor_stat_factor(piso: int = -1) -> float:
	return pow(FLOOR_STAT_GROWTH, float((current_floor if piso < 0 else piso) - 1))

# Franja [min, max] de la SUMA de habilidades del enemigo segun el piso. Cada
# arquetipo ocupa un sub-tramo (franja_low/high en EnemyData) y reparte esa suma por
# sus pesos. Constantes PROVISIONALES (ejemplos del usuario): piso1 [80,200],
# piso2 [175,450] ... piso13 [2100,3200]. Afinar con Excel.
#
# OJO al ×1.12: al dar peso de MAGIA a los enemigos (defensa magica), la suma se reparte
# ahora entre 5 stats y no 4, asi que las fisicas se habrian encogido ~11% de rebote (los
# pesos del slime pasan de sumar 125 a 140). Subimos la franja en esa misma proporcion
# (140/125 = 1.12) para que las 4 fisicas queden EXACTAMENTE como estaban y la Magia se
# añada ENCIMA, en vez de robarles presupuesto. El techo de 999 no se mueve: la stat alta
# del slime al piso 13 sigue saliendo igual (40/140 × 1.12 = 40/125).
const SUM_MAX_F1 := 224.0    # techo de la franja en el piso 1   (era 200)
const SUM_MIN_STEP := 196.0  # cuanto sube el suelo por piso     (era 175)
const SUM_MAX_STEP := 280.0  # cuanto sube el techo por piso     (era 250)
# Suelo MINIMO de la SUMA de habilidades: en el piso 1 el suelo teorico seria 0 y
# los enemigos salian casi vacios (slime ocupa el sub-tramo bajo). Forzamos >=90.
# Solo muerde en el piso 1: del piso 2 en adelante el suelo ya es >=196.
const SUM_MIN_FLOOR := 90.0

func enemy_ability_sum_band(floor: int) -> Vector2:
	var f: float = float(maxi(1, floor) - 1)
	var low: float = maxf(SUM_MIN_STEP * f, SUM_MIN_FLOOR)
	return Vector2(low, SUM_MAX_F1 + SUM_MAX_STEP * f)

# {piso: true} de los bosses YA derrotados alguna vez en esta partida. Se guarda en SaveData.
var bosses_derrotados: Dictionary = {}

# ============================================================
#  LA BIBLIOTECA: los tochos que ya se han leido en esta partida.
#
#  {tomo_id: true}. Va en SaveData y NO en JugadorData —al reves que el libro del Pescador— porque
#  el texto lo lees TU, no el personaje: un chiste no se lee dos veces por cambiar de muñeco, y el
#  grupo entero comparte la coleccion. Un tocho leido no se borra nunca (salvo partida nueva).
#
#  Se apunta al LEER, no al conseguir: el libro se gasta y su entrada queda para releerla desde el
#  menu de Meditacion. Venderlo sin abrirlo pierde la entrada, y esa es toda la tension del objeto.
var biblioteca: Dictionary = {}

# TIRADAS GASTADAS EN EL BANNER DE NOVATO. Es DEL MUNDO, no del personaje ni del jugador: las 30 son
# 30 para todo el mundo entero, las gaste quien las gaste. Por eso vive aqui suelto y no en
# PersonajeData, y por eso se limpia en limpiar_mundo_heredado igual que bosses_derrotados -- entrar
# de invitado en un mundo ajeno no te regala otras 30.
#
# EN MULTIJUGADOR NO SE LEE DE AQUI. Manda el host y la pantalla pregunta a Net.hogar.tiradas_novato_visibles
# (ver el patron del bote del hogar): un cliente que mirase su propia copia podria tirar treinta veces
# mas de las que quedan.
var tiradas_novato: int = 0

# EXCELIA MAGICA del "tomo de sabiduria" cuando el .tres no dice otra cosa. Es un valor BASE que
# pasa por ganar(), o sea que los rendimientos decrecientes lo moderan solos segun tu nivel.
#
# SIN CUADRAR: esta puesto a ojo para que la mecanica se pueda probar. El numero bueno sale de mirar
# la curva entera (cuanta excelia magica da un piso, cada cuanto cae un tomo del 25%), no de tocarlo
# aqui a pelo. No lo des por bueno porque este escrito.
#
# ⚠️ Esta constante NO la lee nadie: el numero que cuenta es el excelia_magia de cada .tres (y el de
# tools/generar_tochos.gd, que los escribe). Se deja como referencia. 14/09/2026: bajado a un TERCIO
# (18 -> 6, y el del archimago 22 -> 7) tras el playtest: daban una barbaridad.
const TOMO_EXCELIA_BASE := 6.0

const BANNER_NOVATO := 0
const BANNER_IMBUICIONES := 2

# Lo ultimo que ha salido, LO MAS NUEVO PRIMERO. Ver SaveData.gacha_historial para la forma de cada
# entrada y para por que es una lista suelta y no una por personaje.
var gacha_historial: Array = []


# Ignora la tecla de actuar (ESPACIO/F) hasta que el jugador la suelte. Se llama al VOLVER
# al mapa desde una pantalla que se cierra con esa misma tecla (combate, extraccion).
func _bloquear_interaccion_jugador() -> void:
	var p: Node = get_tree().get_first_node_in_group("player")
	if p != null and p.has_method("bloquear_interaccion"):
		p.bloquear_interaccion()


func _cambiar_piso(nuevo: int, por_la_bajada: bool) -> void:
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	if piso == null or not piso.has_method("regenerar"):
		push_warning("[mazmorra] no hay piso que regenerar (¿escalera fuera de la mazmorra?)")
		return
	# LA PANTALLA DE CARGA (08/10), sin esperar a que se vea: Net.pisos._viaje_ok anuncia el piso nuevo justo despues
	# de llamarme y no se le cambia el orden.
	Cargando.cubrir_piso("Piso %d" % nuevo)
	# Cartografia el piso que ABANDONAS antes de cambiar de piso: current_floor y el gen vivo aun
	# son los viejos aqui. Sin esto, la libreta solo se actualizaba al volver al pueblo (piso 1) y
	# el mapa salia "sin cartografiar" del piso 2 en adelante.
	mapa_visto.capturar_mapa()
	fijar_piso(nuevo)
	# EL REMATE DE PISO NUEVO. Suena encima de la musica de mazmorra, que sigue como estaba: bajar
	# no cambia de sitio, solo lo hace mas hondo.
	Musica.remate("piso")
	var band: Vector2 = enemy_ability_sum_band(current_floor)
	print("[mazmorra] piso ", current_floor,
		" | stat base x", snappedf(enemy_floor_stat_factor(), 0.01),
		" | franja de habilidades ", roundi(band.x), "-", roundi(band.y))
	piso.regenerar(por_la_bajada)

# True mientras hay un MENU abierto: lo leen los que necesitan saberlo sin mirar el arbol (el
# jugador, el menu de personaje, el overlay de FPS).
var inventory_open: bool = false

# --- ABRIR / CERRAR un menu ---
# Un menu abierto PARA EL MUNDO ENTERO, no solo a ti. Antes solo se congelaba al jugador
# (inventory_open, que unicamente lee player._physics_process) y la IA de los bichos seguia a lo
# suyo: abrir la mochila era invitar a que te emboscaran. De paso, el reloj de expedicion deja de
# correr mientras hurgas, que es justo lo que el comentario de DungeonFloor._process lleva todo
# este tiempo prometiendo.
#
# El precio, asumido: con el arbol parado NO tiquean las pociones ni se recupera el aguante. Mejor
# asi: quedarse en la mochila para regenerar gratis era una cheesada.
#
# OJO: quien llame a esto DEBE llevar process_mode = PROCESS_MODE_ALWAYS en su _ready, o con el
# arbol parado su _input no corre y el menu se queda colgado sin poder cerrarse.
func abrir_menu(nodo: Node = null) -> void:
	inventory_open = true
	# QUIEN esta abierto, para poder cerrarlo a la fuerza si te embisten (ver cerrar_menus_abiertos).
	# Es opcional a proposito: quien no lo pase se comporta como siempre.
	# Pasandolo se vuelve ademas IDEMPOTENTE: abrir dos veces el mismo menu apilaba DOS modales y
	# luego un solo cierre no despausaba el arbol (el juego se quedaba clavado).
	if nodo != null:
		if _menus_abiertos.has(nodo):
			return
		_menus_abiertos.append(nodo)
	# El menu empuja su modal en la pila. Fuente = "menu" (token comun): los menus se abren y
	# cierran balanceados, y como todos pausan igual, no hace falta distinguir cual es cual.
	entrar_modal(Modal.MENU, MENU_TOKEN)

func cerrar_menu(nodo: Node = null) -> void:
	inventory_open = false
	if nodo != null:
		if not _menus_abiertos.has(nodo):
			return   # no estaba abierto: no sacar un modal que no es suyo
		_menus_abiertos.erase(nodo)
	# Saca SOLO el modal del menu. Si hay una pantalla modal por debajo (combate/extraccion), su
	# entrada sigue en la pila y _refrescar_pausa mantiene el arbol pausado: esa pausa es SUYA.
	salir_modal(MENU_TOKEN)


# Menus que estan abiertos AHORA (los que se registran al abrirse). Ver cerrar_menus_abiertos.
var _menus_abiertos: Array = []


# CIERRA a la fuerza todo menu abierto. Regla del usuario para el multijugador: como el mundo NO
# se para, un bicho puede embestirte mientras miras el inventario — y no se pelea con un menu
# tapando la pantalla. Se llama ANTES de montar el combate, nunca despues.
# Cada menu se cierra por SU propio camino (_cerrar / _set_open), asi deshace lo suyo (su modal
# sale de la pila, su UI se oculta) sin que Game tenga que saber como esta hecho por dentro.
func cerrar_menus_abiertos() -> void:
	if _menus_abiertos.is_empty():
		return
	# Copia: cerrar un menu modifica la lista mientras se recorre.
	for m in _menus_abiertos.duplicate():
		if not is_instance_valid(m):
			continue
		if m.has_method("_cerrar"):
			m._cerrar()
		elif m.has_method("_set_open"):
			m._set_open(false)
	_menus_abiertos.clear()

# --- BOLSA: lo que llevas ENCIMA de la expedicion. Es lo unico que PESA (peso_actual).
# Los cristales solo salen de la bolsa vendiendolos en la tienda; los materiales se pueden
# guardar en el HOGAR (ver guardar_materiales_en_hogar).
# CONTADOS, igual que el baul (plan de optimizacion, fase 1A): una entrada por clase con su cantidad (ver Monton).
var cristales := Monton.new()
# MATERIALES: lo que sueltan los bichos (baba, nucleo) y lo que recolectas (mineral, planta).
# Todos son MaterialItem = plantilla (MaterialData) + calidad. Las dos FAMILIAS (corriente /
# nucleo) conviven en la misma bolsa: quien las separa es el que las usa (pociones vs forja).
var bolsa := Monton.new()

# --- BAUL DEL HOGAR: materiales ya guardados en casa. No pesan.
# CONTADO (plan de optimizacion, fase 1A): una entrada por material + calidad + talla con su cantidad, no un
# objeto por unidad (el baul real tenia 19.000). Ver Monton. Se guarda con baul.a_lista() y la base de datos lo
# cuenta igual que antes: las filas no cambian.
var baul := Monton.new()

# --- CARBONERA: el combustible del farolillo, APARTE de la bolsa.
#
# Es un MaterialItem como cualquier otro (con su calidad, que estira la llama), pero NO vive en
# 'materiales', y esa separacion es deliberada por dos motivos:
#   1. En la bolsa se colaria en 'guardar materiales en el hogar' y acabaria mezclado en el almacen
#      con el mineral de forjar. El carbon no es material de oficio: es el consumible de VER.
#   2. No pesa. Estando fuera de 'materiales' eso sale solo, sin excepciones repartidas por el
#      calculo de carga.
# Va con el FAROLILLO en la interfaz (misma pestaña), porque juntos son una sola cosa: la luz.
#
# Todo lo que se recolecte de tipo COMBUSTIBLE aterriza aqui, y de eso se encarga guardar_material()
# -- que es el UNICO sitio que decide a que contenedor va cada cosa. Contada, como la bolsa (ver Monton).
var carbonera := Monton.new()


# EL EMBUDO. Todo lo que entra en tus manos recolectando pasa por aqui, y aqui se decide en que
# contenedor cae. Antes cada minijuego hacia su propio materiales.append(), asi que un tipo de
# material con otro destino obligaba a acordarse de los cuatro sitios.
# MIGRACION de las partidas anteriores a la carbonera. Antes el carbon vivia en la bolsa (y desde
# ahi se colaba en el almacen al guardar materiales en casa), asi que al cargar hay que recogerlo
# de los dos sitios y traerlo aqui. Sin esto te encuentras el carbon en la bolsa, el farolillo
# diciendo "0 trozos" y ninguna forma de relacionar una cosa con la otra.
# METALURGIA FUSIONADA EN HERRERIA (16/09/2026, decision del usuario): cada taller tiene un solo
# oficio, como la Carpinteria, que ya hacia las dos cosas en la madera. Quien la tuviera se queda con
# el MEJOR de los dos rangos y con la SUMA de la experiencia. Idempotente: tras migrar, la metalurgia
# queda a cero y no vuelve a sumar nada.
func _migrar_metalurgia() -> void:
	for pj in plantilla:
		var p: PersonajeData = pj as PersonajeData
		if p == null:
			continue
		var rango_m: int = int(p.desarrollos_rango.get("metalurgia", 0))
		if rango_m <= 0 and p.metalurgia_exp <= 0.0:
			continue
		if rango_m > 0:
			p.desarrollos_rango["herreria"] = maxi(rango_m, int(p.desarrollos_rango.get("herreria", 0)))
		p.desarrollos_rango.erase("metalurgia")
		p.herreria_exp += p.metalurgia_exp
		print("[oficio] %s: la Metalurgia pasa a Herreria (rango %d, %.1f de experiencia)." % [
			p.nombre, int(p.desarrollos_rango.get("herreria", 0)), p.herreria_exp])
		p.metalurgia_exp = 0.0


func _migrar_carbon() -> void:
	var movidos: int = 0
	for origen in [bolsa, baul]:
		for e in (origen as Monton).montones().duplicate():
			if e == null or e.data == null or int(e.data.tipo) != MaterialData.Tipo.COMBUSTIBLE:
				continue
			var cuantos: int = (origen as Monton).quitar(e, int(e.n))
			carbonera.anadir(e, cuantos)
			movidos += cuantos
	if movidos > 0:
		print("[carbonera] %d de carbon recogidos de la bolsa/almacen de una partida anterior." % movidos)


# LECTORES de lo que hay en la bolsa y en el baul del hogar, en UNIDADES (piezas), de un material de una calidad
# (o de todas con calidad < 0). Existen para que las pruebas y las pantallas pregunten sin saber como se guarda
# por dentro (plan de optimizacion, fase 1A: las listas pasan a ir contadas). Prueba: unitarias/test_baul_juego
func en_bolsa(mat: MaterialData, calidad: int = -1) -> int:
	return bolsa.cantidad(mat, calidad) + carbonera.cantidad(mat, calidad)

func en_hogar(mat: MaterialData, calidad: int = -1) -> int:
	return baul.cantidad(mat, calidad)

# Cristales que llevas: de una categoria y calidad, o de todas (< 0).
func cristales_en_bolsa(categoria: int = -1, calidad: int = -1) -> int:
	var n: int = 0
	for c in cristales.montones():
		if (categoria < 0 or c.categoria == categoria) and (calidad < 0 or int(c.calidad) == calidad):
			n += int(c.n)
	return n

func total_en_bolsa() -> int:
	return bolsa.total() + carbonera.total()

func total_en_hogar() -> int:
	return baul.total()

func guardar_material(m: MaterialItem) -> void:
	if m == null:
		return
	if int(m.data.tipo) == MaterialData.Tipo.COMBUSTIBLE:
		carbonera.anadir(m)
		return
	bolsa.anadir(m)

# ============================================================
#  REGISTRO DE PESCA: el libro del Pescador
# ============================================================
#  La TABLA de peces vive aqui (y no solo en el @export de DungeonFloor) porque el libro se lee en
#  el PUEBLO, donde no hay piso del que sacarla. Es la misma tabla: una sola fuente para lo que
#  nada en el charco y para lo que sale en la ficha.
const TABLA_PECES := preload("res://resources/world/peces.tres")

func peces() -> Array:
	var out: Array = []
	for e in (TABLA_PECES as MaterialTable).entradas:
		if e != null and e.material != null:
			out.append(e.material)
	return out


# RAREZA de una especie: se deriva del PESO en la tabla, nunca de un campo escrito a mano. Asi el
# libro no puede mentir el dia que se retoquen los pesos. Devuelve un peldaño 0..4 de la misma
# escala que MaterialData.Rango (gris..amarillo), para que un "raro" signifique lo mismo aqui que
# en una veta o en una espada.
func rareza_pez(data: MaterialData) -> int:
	if data == null:
		return 0
	var mayor: float = 0.0
	var menor: float = INF
	var mio: float = 0.0
	for e in (TABLA_PECES as MaterialTable).entradas:
		if e == null or e.material == null or e.peso <= 0.0:
			continue
		mayor = maxf(mayor, e.peso)
		menor = minf(menor, e.peso)
		if e.material == data:
			mio = e.peso
	if mayor <= 0.0 or mio <= 0.0 or menor >= mayor:
		return 0
	# La escala se ESTIRA sobre la tabla de verdad: el pez mas comun es 0 (Común) y el MAS RARO DE
	# TODOS es 4 (Legendario), con los demas repartidos por su orden de magnitud. Va en logaritmos
	# porque los pesos se mueven en ordenes de magnitud, no linealmente.
	#
	# Antes eran pasos FIJOS de x4 (x4, x16, x64, x256) y el resultado era absurdo: el espejo abisal
	# —el trofeo, el pez que no se cocina y se cuelga en la pared— sale x240 veces menos que el gobio
	# y se quedaba en "Épico" por no llegar al x256, empatado con la anguila. Con la escala estirada,
	# el mejor pez de la tabla es siempre el Legendario, y si algun dia se retocan los pesos o entra
	# una especie nueva, la etiqueta se recoloca sola en vez de mentir.
	var veces: float = log(mayor / mio)
	var span: float = log(mayor / menor)
	return clampi(roundi(4.0 * veces / span), 0, 4)

#  id del MaterialData del pez -> {"capturas": int, "cm_min": float, "cm_max": float}
#
#  Es la UNICA fuente del libro (fishing_book_menu) y de la corona del inventario. NO se recalcula
#  desde la bolsa a proposito: el pez se vende, se cocina y se pierde, y el record tiene que
#  sobrevivir a todo eso. Un pez pescado se apunta aqui en el momento de COBRARLO y ya nunca se
#  borra (salvo partida nueva).
var registro_pesca: Dictionary = {}


# Apunta una captura. Devuelve true si esta pieza es tu MAYOR de la especie (para cantarlo).
# 'coronas' guarda, en una mascara de bits, que premios de talla has conseguido ya de esta especie:
# el libro los enseña como una coleccion aparte y NO se pierden al sacar otro pez.
func apuntar_pesca(id: StringName, cm: float) -> bool:
	if id == &"" or cm <= 0.0:
		return false
	var r: Dictionary = registro_pesca.get(id, {}) as Dictionary
	var primera: bool = r.is_empty()
	var record: bool = primera or cm > float(r.get("cm_max", 0.0))
	registro_pesca[id] = {
		"capturas": int(r.get("capturas", 0)) + 1,
		"cm_min": cm if primera else minf(float(r["cm_min"]), cm),
		"cm_max": cm if primera else maxf(float(r["cm_max"]), cm),
		"coronas": int(r.get("coronas", 0)),
	}
	return record


# Marca una corona como conseguida en esta especie. Se llama aparte de apuntar_pesca porque la
# corona la decide el MaterialData (la talla contra la horquilla) y no el registro.
func apuntar_corona(id: StringName, corona: int) -> void:
	if id == &"" or corona == MaterialData.Corona.NINGUNA:
		return
	var r: Dictionary = registro_pesca.get(id, {}) as Dictionary
	if r.is_empty():
		return
	r["coronas"] = int(r.get("coronas", 0)) | (1 << corona)
	registro_pesca[id] = r


func tiene_corona(id: StringName, corona: int) -> bool:
	var r: Dictionary = registro_pesca.get(id, {}) as Dictionary
	return (int(r.get("coronas", 0)) & (1 << corona)) != 0


# Lo apuntado de una especie, siempre con las claves puestas (vacio = aun no has pescado ninguno).
func ficha_pesca(id: StringName) -> Dictionary:
	var r: Dictionary = registro_pesca.get(id, {}) as Dictionary
	return {
		"capturas": int(r.get("capturas", 0)),
		"cm_min": float(r.get("cm_min", 0.0)),
		"cm_max": float(r.get("cm_max", 0.0)),
		"coronas": int(r.get("coronas", 0)),
	}

# --- ALMACEN del hogar: un BAUL de equipo/consumibles y una HUCHA de dinero. Persisten SIEMPRE
# (se guardan en la partida). En un jugador son tu almacen personal; en multi pasan a ser los del
# HOST (compartidos con el grupo). El movimiento en red lo orquesta Net (host-autoritativo).
var bote_dinero: int = 0
var cofre_equipo: Array = []            # entradas {id, dict serializado, clase, desc}
var cofre_consumibles: Dictionary = {}  # ruta -> cantidad

# --- ENCARGOS: la gente del hogar mandada a recolectar por RELOJ REAL (ver encargos.gd) ---
# Viven aqui, en la raiz del mundo, y no dentro de un JugadorData: un encargo puede llevar gente de
# dos jugadores y bloquea piezas del cofre COMUN. Son diccionarios de primitivos a proposito (ver
# SaveData.encargos): asi viajan por RPC tal cual y no incrustan Resources en el .tres.
var encargos: Array = []

# --- BAUL DE EQUIPO: lo que POSEES (aunque no lo lleves puesto). De momento se llena
# desde el panel de debug; en el futuro, comprando/crafteando. El menu de personaje solo
# deja equipar lo que este aqui. owned_weapons mezcla WeaponData / ShieldData / WandData.
var owned_weapons: Array[Resource] = []
var owned_armor: Array[ArmorData] = []
# Mochilas poseidas (van aparte: no son equipo de combate, tienen su propio slot).
var owned_mochilas: Array[BackpackData] = []
# Herramientas poseidas (pico/hoz/hacha forjadas). Mismo caso que las mochilas: no son equipo de
# combate y viven en sus propios slots. Las tres BASICAS no estan aqui — son los .tres compartidos
# del proyecto y siempre estan disponibles como respaldo (ver pico()/hoz()/hacha()).
var owned_tools: Array[ToolData] = []

# OBJETOS consumibles (pociones): ConsumableData -> cantidad. Por ahora se consiguen
# desde el panel de debug (KAN-57). Curan por el tiempo (ver ConsumableData).
var consumables: Dictionary = {}
# EL CEBO QUE LLEVAS EN EL ANZUELO (null = pescas a pelo). No es una cantidad: es una ELECCION, y
# por eso vive aparte del inventario aunque el cebo sea un consumible mas. Se pone desde el menu del
# estanque (fishing_menu.gd) y lo lee FishingSpot._nadar para atraer a los peces.
#
# Sigue puesto de una pesca a otra y se guarda con la partida: cambiar de cebo cada vez que echas el
# sedal seria un peaje de menus, no una decision.
var cebo_activo: ConsumableData = null
# DEV: TODOS los materiales, para sembrar el baul en pruebas. No solo los de pociones (babas
# y hierbas): tambien nucleos, cuero y mineral, para poder probar luego las mejoras y el
# crafteo de armas/armaduras.
var _dev_materiales: Array[String] = [
	# Babas (pociones)
	"res://resources/materials/baba_slime.tres",
	"res://resources/materials/baba_venenosa.tres",
	"res://resources/materials/baba_fuego.tres",
	# Hierbas (pociones)
	"res://resources/materials/hierba_palida.tres",
	"res://resources/materials/raiz_amarga.tres",
	# Minerales
	"res://resources/materials/cobre.tres",
	"res://resources/materials/hierro.tres",
	"res://resources/materials/acero.tres",
	# Cuero
	"res://resources/materials/cuero_simple.tres",
	# Nucleos de ARMA (slime +3 / venenoso +5 / fuego +7)
	"res://resources/materials/nucleo_slime.tres",
	"res://resources/materials/nucleo_venenoso.tres",
	"res://resources/materials/nucleo_fuego.tres",
	# Nucleos de ARMADURA (rata +3 / rey rata +5 / jabali +7): la misma escalera, en la otra rama
	"res://resources/materials/nucleo_rata.tres",
	"res://resources/materials/nucleo_rey_rata.tres",
	"res://resources/materials/nucleo_jabali.tres",
]
# CURA FUERA DE COMBATE (heal-over-time por tiempo real). player.gd la tiquea cada
# frame con tick_heal(). player_heal_left = vida que queda por curar; _rate = vida/seg.
# La cola es de CADA PERSONAJE (PersonajeData.heal_left...): estas cuatro son la vista del
# LIDER, como el resto de player_*. Antes eran variables sueltas del autoload y cambiar de
# lider le robaba la poción al que se la habia bebido.
var player_heal_left: float:
	get: return lider().heal_left
	set(v): lider().heal_left = v
var player_heal_rate: float:
	get: return lider().heal_rate
	set(v): lider().heal_rate = v
# Igual pero para el MANÁ (pociones de maná fuera de combate).
var player_mana_heal_left: float:
	get: return lider().mana_heal_left
	set(v): lider().mana_heal_left = v
var player_mana_heal_rate: float:
	get: return lider().mana_heal_rate
	set(v): lider().mana_heal_rate = v

# Borra las curas a medias de TODO el grupo (cargar partida, morir): nadie arrastra el goteo
# de la sesion/expedicion anterior. Y con ellas, todo lo demas que es "lo que llevas encima ahora
# mismo" y no parte de la persona: los estados alterados, las cargas de Foco y la imbuicion.
# Morir te limpia el veneno; cargar una partida te devuelve entero.
# 'estados' = tambien borrar los estados alterados. Por defecto SI (morir o entrar a un mundo te
# deja limpio), pero al CARGAR una partida va en false: desde que existen los platos de cocina los
# estados se guardan (ver SaveData.player_estados) y limpiarlos aqui se cargaria de un plumazo un
# buff de 20 minutos que costo ingredientes. Las colas de poción se borran siempre: esas si son de
# sesion, y arrastrar un goteo a medias entre partidas no significa nada.
func limpiar_curas_pendientes(estados: bool = true) -> void:
	for pj in party:
		pj.heal_left = 0.0
		pj.heal_rate = 0.0
		pj.heal_turnos = 0.0
		pj.mana_heal_left = 0.0
		pj.mana_heal_rate = 0.0
		pj.mana_heal_turnos = 0.0
		pj.foco_cargas = 0
		pj.imbue = {}
		if estados:
			pj.estados = []
			pj.estados_reloj = 0.0
		estados_mapa.refrescar_cache_estados(pj)   # deja las caches (spd/chips/mochila) acordes a lo que quede

# Dinero (obtenido por vender cristales en la tienda).
var money: int = 0

# MEZCLA (調合): parametro OCULTO que sube cada vez que CRAFTEAS pociones (no al comprarlas).
# Semilla de una futura habilidad de desarrollo estilo DanMachi: "Mezcla" mejora la calidad
# al crear objetos. De momento solo se acumula y se guarda; el efecto se ajustara despues.
# DEL PERSONAJE que la prepara, no del grupo (ver herreria_exp para el porque): el ARTESANO que
# elijas en la boticaria (ver artesano()).
var mezcla_exp: float:
	get: return artesano("mezcla").mezcla_exp
	set(v): artesano("mezcla").mezcla_exp = v
# Lo mismo para el COCINERO. Contador propio y no compartido con Mezcla: son dos oficios, dos NPCs y
# dos desarrollos, y hasta el 05/08 los platos alimentaban el de la boticaria. Va por el artesano que
# elijas en la cocina.
var cocina_exp: float:
	get: return artesano("cocina").cocina_exp
	set(v): artesano("cocina").cocina_exp = v

# PRUEBAS: peso inicial como % de la capacidad al arrancar (0 = nada).
var dev_start_weight_ratio: float = 0.0

# PRUEBAS: arrancar con este valor en TODAS las habilidades (interno+visible).
# 0 = empezar a 0 (normal). Util para revisar el escalado de la subida.
var dev_start_abilities: int = 0

# --- PANEL DE DEBUG (herramienta de desarrollo, ver scripts/ui/debug_panel.gd) ---
# Override de las habilidades del ENEMIGO, POR STAT: { "fuerza": 500, "magia": 0, ... }.
# Vacio = Base (el reparto normal por pesos y piso). Una stat que NO este en el diccionario
# se queda en su valor natural, asi se puede aislar UNA sola (p.ej. subir solo la Magia para
# ver cuanto frena de verdad la defensa magica) sin deformar el resto del bicho.
var debug_enemy_override: Dictionary = {}

# VER LAS CAJAS por encima del mapa (ver visor_hitboxes.gd). Lo enciende el panel de debug.
#
# Vive AQUI y no en el visor porque el visor muere con la escena -- lo crea el jugador, igual que el
# panel de debug --, asi que guardado en el se apagaria solo cada vez que bajas un piso o entras al
# pueblo. Lo que hay que recordar entre escenas es el interruptor, no quien dibuja.
#
# NO SE GUARDA EN LA PARTIDA a proposito: es un instrumento de una sesion, y dejarselo encendido a
# alguien que abre su save mañana seria un fallo que parece un fallo del juego.
var dev_hitboxes: bool = false

# La ayuda (F1) se abre SOLA la primera vez que arrancas el juego, para que un tester que
# no ha visto nunca esto sepa que teclas tiene. Solo la primera: vive aqui (en el autoload)
# y no en el panel porque el panel lo crea el jugador y se reconstruye en CADA escena; si
# no, la ayuda se te volveria a abrir cada vez que cruzas una puerta.
var ayuda_mostrada: bool = false


func _ready() -> void:
	# El reloj de expedicion (ver _process) tiene que seguir corriendo con el arbol PARADO: el
	# combate y la extraccion pausan el arbol, y ese tiempo SI cuenta. Sin esto, un autoload
	# hereda "pausable" y se congelaria igual que el resto.
	process_mode = Node.PROCESS_MODE_ALWAYS
	pelea.name = "Pelea"
	add_child(pelea)
	# Al cambiar de escena se sueltan las hojas que nadie lleva (ver _soltar_hojas_sin_usar). Diferido: que la escena
	# nueva haya montado ya sus muñecos y se quede con las suyas.
	get_tree().scene_changed.connect(func() -> void: call_deferred("_soltar_hojas_sin_usar"))

	# EL TEMA DE LA INTERFAZ (el borde de los botones, ver MenuScaffold.tema).
	#
	# Ponerlo en la ventana raiz NO basta, y esto costo una captura de pantalla descubrirlo: un
	# CanvasLayer CORTA la cadena del tema, asi que los Control que cuelgan de una capa se quedan con
	# el tema por DEFECTO de Godot (medido: el boton resolvia un StyleBox de borde 0 y radio 3). Y en
	# este juego TODAS las pantallas viven en su propia capa.
	#
	# Asi que se les pone segun nacen. Es una linea en un sitio en vez de una por pantalla, y sobre
	# todo: lo coge tambien la pantalla que se escriba mañana, sin que nadie tenga que acordarse.
	get_tree().root.theme = MenuScaffold.tema()
	get_tree().node_added.connect(_tema_de_capa)

	# Contador de FPS / frame time (F3). Vive AQUI y no en el HUD porque el HUD lo crea el
	# jugador y desaparece en los menus, y porque tiene que verse por encima del combate y de
	# los minijuegos, que es justo donde hay que medir.
	add_child(preload("res://scripts/ui/fps_overlay.gd").new())

	# El baul NO arranca con nada: empiezas a manos vacias. Los puños no son un objeto que
	# poseas (no se compran, ni se forjan, ni se mejoran), son la AUSENCIA de arma.
	equip_meta["main"] = desgaste._meta_por_defecto()

	# TEMPORAL: arrancar con las habilidades a un valor para revisar el escalado.
	if dev_start_abilities > 0:
		for k in ability_internal:
			ability_internal[k] = float(dev_start_abilities)
		excelia.actualizar_estado()  # sincroniza lo visible con lo interno

	# TEMPORAL: relleno de cristales hasta ~X% de la capacidad para probar peso.
	if dev_start_weight_ratio > 0.0:
		var objetivo: float = dev_start_weight_ratio * ficha.capacidad_carga()
		while ficha.peso_actual() < objetivo and cristales.total() < 200:
			var c := Cristal.new()
			c.categoria = randi_range(1, 3)
			c.calidad = Cristal.Calidad.INTACTO
			cristales.anadir(c)


# Le pone el tema a la raiz de cada pantalla nueva (ver _ready). Solo actua sobre el Control que
# cuelga DIRECTAMENTE de un CanvasLayer -- que es donde se corta la cadena -- y nunca pisa a quien
# traiga tema propio. De ahi para abajo ya lo heredan sus hijos.
#
# Y DE PASO: NINGUN BOTON SE QUEDA CON EL FOCO. Un Button enfocado se vuelve a disparar con
# ESPACIO, porque ui_accept y ui_select son ESPACIO en Godot -- la misma tecla que "atacar". El
# sintoma era de los buenos: pulsabas un boton de un panel de dev (el "Colocar: ON" del spawner) y
# a partir de ahi el espacio ya no atacaba, solo re-alternaba ese boton. Y podia salir en
# cualquier otro sitio, porque el foco es de Godot, no del panel.
#
# Un Theme NO puede fijar focus_mode, asi que va aqui: este enganche ya existia para el tema y es
# el unico sitio por el que pasan TODOS los nodos que nacen. El juego es raton y tactil; no se
# navegan menus con el teclado, asi que no se pierde nada.
func _tema_de_capa(n: Node) -> void:
	if n is BaseButton:
		(n as BaseButton).focus_mode = Control.FOCUS_NONE
	if n is Control and n.get_parent() is CanvasLayer and (n as Control).theme == null:
		(n as Control).theme = MenuScaffold.tema()


# RELOJ DE EXPEDICION. Corre mientras estas DENTRO de la mazmorra, y cuenta tambien el tiempo de
# los COMBATES y las EXTRACCIONES (son juego, no pausa). Lo unico que lo para es un MENU abierto
# (inventario, mapa, forja...): ahi el jugador no esta jugando, y dejarlo correr convertiria
# "abrir el inventario y esperar" en una forma de farmear respawns.
#   - Vivia en DungeonFloor._process, que se congela con el arbol: por eso 5 min de reloj eran
#     casi 10 de reloj de pared (todo el rato de pelea no contaba).
#   - No se puede trampear cerrando el juego (se congela) ni tocando el reloj del PC (no mira la
#     hora real). Persiste en el save.
# LAS HOJAS HORNEADAS QUE YA NO LLEVA NADIE se sueltan AL CAMBIAR DE ESCENA (SpriteLienzo.soltar_sin_usar): es un
# momento de carga, asi que recargar una si vuelve a hacer falta no se nota. No a mitad de juego: recargar la del
# cuerpo cuesta ~125 ms, y empezar una faena tras soltar su herramienta daria un tiron.
func _soltar_hojas_sin_usar() -> void:
	# Fuera de la mazmorra no hacen falta las hojas del ultimo piso (ver SpritesEnemigo._del_piso).
	if get_tree().get_first_node_in_group("dungeon_floor") == null:
		SpritesEnemigo._del_piso.clear()
	var n: int = SpriteLienzo.soltar_sin_usar(CapaJugador._horneado) + SpriteLienzo.soltar_sin_usar(SpritesEnemigo._horneado)
	if n > 0:
		print("[hojas] sueltas %d hojas que no llevaba nadie" % n)


# Cada fotograma (tambien con menus y peleas, que pausan el arbol): la banda de cada muñeco de ESTA pantalla, por su
# altura. Solo los que estan a la vista (y un margen): fuera de pantalla da igual quien tape a quien, y asi caben en las
# MAX_BANDAS aunque el pueblo tenga cien vecinos. Los de otras ventanas (el creador, el menu de personaje) ni se tocan.
const MARGEN_BANDAS := 200.0

# LAS PIEZAS DEL PUEBLO NO SE MUEVEN (optimizacion 1E, 19/10/2026): su linea de suelo y su rectangulo se apuntan UNA
# vez y cada fotograma solo se mira cuales caen en la vista. Antes eran ~185 piezas con cuatro preguntas cada una en
# cada fotograma (visible, viewport, capa, rectangulo). Se rehace si cambia la escena o cuantas hay (las cañas del
# muelle se recolocan con la semilla). OJO: si algun dia una pieza se mueve despues de nacer, que lo diga aqui.
var _piezas_cache: Array = []   # [linea_suelo, pieza, orden, rect_global]
var _piezas_firma: Array = [0, -1]   # [escena, cuantas]

func _piezas_ordenables(vp: Viewport) -> Array:
	var escena: Node = get_tree().current_scene
	var firma: Array = [escena.get_instance_id() if escena != null else 0,
		get_tree().get_node_count_in_group(PiezaPueblo.GRUPO)]
	if firma == _piezas_firma:
		return _piezas_cache
	_piezas_firma = firma
	_piezas_cache = []
	for n in get_tree().get_nodes_in_group(PiezaPueblo.GRUPO):
		var p := n as PiezaPueblo
		if p == null or p.get_viewport() != vp or p.get_canvas_layer_node() != null:
			continue
		_piezas_cache.append([p.linea_suelo(), p, p.orden, p.rect_global()])
	return _piezas_cache


func _ordenar_munecos() -> void:
	var vp: Viewport = get_viewport()
	var vista: Rect2 = vp.get_canvas_transform().affine_inverse() * vp.get_visible_rect()
	vista = vista.grow(MARGEN_BANDAS)
	# Cada uno con su ALTURA EN EL SUELO: los muñecos, sus pies; los enemigos, el centro de lo que pisan.
	var lista: Array = []
	for n in get_tree().get_nodes_in_group(&"munecos_jugador"):
		var m := n as Node2D
		# Solo los del MUNDO: los de los menus (personaje, hogar) viven en su capa de interfaz con sus propias z.
		if m == null or not m.is_visible_in_tree() or m.get_viewport() != vp or m.get_canvas_layer_node() != null:
			continue
		if vista.has_point(m.global_position):
			lista.append([m.global_position.y + PoseJugador.PIES_BAJO_NODO, m, m.get_instance_id()])
	# LOS ENEMIGOS EN LAS MISMAS BANDAS (10/10, el 5 del playtest 09/10): antes iban ENTEROS delante o detras de todos
	# los personajes segun el aliado mas cercano (z_frente_a_personajes), y como cada maquina tiene sus aliados, en una
	# el minotauro tapaba a todos y en la otra todos a el. Ahora cada uno en su sitio por su altura, igual en todas.
	# Los cadaveres no: ya no estan en el grupo y se quedan en el suelo, por debajo.
	for n in get_tree().get_nodes_in_group(&"enemy"):
		var e := n as Node2D
		if e == null or not e.is_visible_in_tree() or e.get_viewport() != vp or e.get_canvas_layer_node() != null:
			continue
		if vista.has_point(e.global_position):
			lista.append([Cuerpos.caja_de(e).get_center().y, e, e.get_instance_id()])
	# LAS PIEZAS DEL PUEBLO TAMBIEN (12/10, C2 del playtest 11/10): la farola, el puesto, la casa... por la linea de
	# su suelo. Antes tenian una sola z para todos y con uno delante y otro detras tapaban al de delante.
	for e in _piezas_ordenables(vp):
		var p: PiezaPueblo = e[1]
		if vista.intersects(e[3]) and is_instance_valid(p) and p.is_visible_in_tree():
			lista.append([e[0], p, e[2]])
	# A la misma altura desempata algo fijo (si no, el orden bailaria de un fotograma a otro y parpadearian). Las
	# piezas, por el orden en que se crearon (el frente del puesto encima del vendedor y este encima del puesto).
	lista.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] < b[0] or (a[0] == b[0] and int(a[2]) < int(b[2])))
	# Las z se van sumando: un muñeco o un enemigo gasta su banda entera (sus capas) y una pieza solo PASO_Z.
	var z: int = Z_PERSONAJES
	var tope: int = Z_PERSONAJES + (MAX_BANDAS - 1) * BANDA_MUNECO
	for k in lista.size():
		var nodo: Node2D = lista[k][1]
		var zk: int = mini(z, tope)
		if nodo is PiezaPueblo:
			(nodo as PiezaPueblo).poner_z(zk)
			z += PiezaPueblo.PASO_Z
		else:
			if nodo.z_index != zk:
				nodo.z_index = zk
			z += BANDA_MUNECO


func _process(delta: float) -> void:
	_ordenar_munecos()
	# El tick de los ENCARGOS va ANTES del return por menu abierto, a proposito: corren por RELOJ
	# REAL y tienen que vencer aunque estes con el Hogar abierto, que es justo cuando los miras.
	encargos_grupo._tick_encargos(delta)
	if inventory_open:
		return
	# Corre en la mazmorra Y en el pueblo: la cuenta atras del respawn baja aunque subas a vender,
	# asi que puedes ir a la tienda y al volver el nodo ya ha reaparecido. Lo unico que lo para es
	# un menu abierto (arriba) y no tener partida delante (menu principal / creacion).
	# OJO: los nodos no BROTAN en el pueblo (el chequeo vive en DungeonFloor, que no existe ahi);
	# solo corre el reloj, y al reentrar a la mazmorra el que ya cumplio su tiempo aparece. Da igual:
	# los nodos no se ven desde el pueblo de todas formas.
	if get_tree().get_first_node_in_group("dungeon_floor") == null and not en_pueblo():
		return
	tiempo_mazmorra += delta


# --- HERRAMIENTAS DE RECOLECCION: pico (vetas), hoz (plantas) y hacha (madera) ---
# Slots APARTE: no ocupan mano, no pesan y no entran en el combate. Una herramienta mejor
# no te entrena mas rapido: hace el minijuego menos hostil y te deja sacar mas material por rato
# (ver ToolData y Upgrades.tool_mods). Se arranca con las basicas; las buenas las forja el herrero.
const PICO_BASICO := preload("res://resources/tools/pico_basico.tres")
const HOZ_BASICA := preload("res://resources/tools/hoz_basica.tres")
const HACHA_BASICA := preload("res://resources/tools/hacha_basica.tres")
const CUCHILLO_BASICO := preload("res://resources/tools/cuchillo_basico.tres")

var equipped_pico: ToolData = null
var equipped_hoz: ToolData = null
var equipped_hacha: ToolData = null
var equipped_cana: ToolData = null
var equipped_lampara: ToolData = null
var equipped_cuchillo: ToolData = null

# ============================================================
#  EL FAROLILLO: LA LLAMA Y EL CARBON
# ============================================================
# Segundos que le quedan de arder al trozo que hay puesto AHORA. No se guarda QUE trozo es (ni el
# material ni la calidad): solo los segundos, que es lo unico que le importa ya a nadie una vez
# encendido. Eso SI se guarda -- ver _restaurar_llama.
var lampara_llama: float = 0.0
# Lo que duraba ENTERO ese mismo trozo. Solo sirve para pintar: el farol del HUD necesita una
# FRACCION (cuanto le queda de lo que tenia) y con los segundos sueltos no se puede saber -- un
# carbon vegetal a 60 s va por la mitad y una antracita a 60 s esta agonizando. Se guarda con
# lampara_llama, por eso mismo.
var lampara_llama_total: float = 0.0

# --- Equipamiento: loadout de DOS manos (arma principal + secundaria) ---
# La secundaria puede ser otra WeaponData (dual-wield), un ShieldData o null.
# Un arma a dos manos (dos_manos) obliga a secundaria = null.
# AMBAS manos admiten null: null en la principal = MANOS VACIAS (peleas a puños).
#
# Los PUÑOS no son un arma: son la LINEA BASE de pelear sin nada. Sus numeros (motion value,
# aturdir, contundente) viven en un .tres para no hardcodearlos, pero el objeto NO se posee,
# ni se forja, ni se mejora, ni sale en el baul. Solo lo usa arma_main() como respaldo.
const PUNOS_BASE := preload("res://resources/weapons/punos.tres")

var equipped_main: WeaponData:      # null = manos vacias (puños)
	get: return lider().equipped_main as WeaponData
	set(v): lider().equipped_main = v
var equipped_off: Resource:         # WeaponData | ShieldData | null
	get: return lider().equipped_off
	set(v): lider().equipped_off = v


# El arma con la que peleas DE VERDAD: la equipada, o los puños si no llevas nada. Punto
# unico por el que pasa todo el combate, para que "sin arma" no sea un caso especial en
# cada formula. Ojo: para saber si llevas algo EQUIPADO, mira equipped_main, no esto.
#
# El parametro `pj` (null = el que va en cabeza) es el patron que siguen TODAS las funciones de
# equipo desde que hay grupo: el codigo de siempre las llama sin argumentos y sigue hablando del
# lider, y el menu de personaje les pasa el companero al que le estas mirando la ficha.
func arma_main(pj: PersonajeData = null) -> WeaponData:
	var p: PersonajeData = pj if pj != null else lider()
	return p.equipped_main as WeaponData if p.equipped_main != null else (PUNOS_BASE as WeaponData)

# --- Armadura: loadout de 5 piezas (ArmorData o null en cada slot) ---
# Cada pieza aporta DEF plana (aditiva) + % de reduccion (se PROMEDIA) + peso.
# Ver armor_mods(). Se equipa desde la ficha de personaje (CharacterMenu, pestaña Armadura), que es
# el UNICO sitio que llama a equipar_armadura. La tecla J de DEV que decia esta nota ya no existe.
var equipped_casco: ArmorData:
	get: return lider().equipped_casco as ArmorData
	set(v): lider().equipped_casco = v
var equipped_pecho: ArmorData:
	get: return lider().equipped_pecho as ArmorData
	set(v): lider().equipped_pecho = v
var equipped_manos: ArmorData:
	get: return lider().equipped_manos as ArmorData
	set(v): lider().equipped_manos = v
var equipped_pantalones: ArmorData:
	get: return lider().equipped_pantalones as ArmorData
	set(v): lider().equipped_pantalones = v
var equipped_botas: ArmorData:
	get: return lider().equipped_botas as ArmorData
	set(v): lider().equipped_botas = v

# --- Estado POR ITEM equipado: tier + rareza + mejoras (no van en el .tres
# compartido). keyed por slot: "main","off","casco","pecho","manos","pantalones",
# "botas". mejoras = {categoria: nº}. Ver upgrades.gd. ---
var equip_meta: Dictionary:
	get: return lider().equip_meta
	set(v): lider().equip_meta = v

# --- Estado POR OBJETO POSEIDO (baul): el mismo dict que acaba en equip_meta al
# equiparlo, POR REFERENCIA. Asi mejorar el item equipado mejora el item del baul,
# y desequiparlo no pierde sus mejoras. keyed por instancia de Resource. ---
var item_meta: Dictionary = {}

# La meta de una pieza que NO es tuya va pegada al propio objeto con esta clave (ver crear_item).
const META_AJENA := &"_meta_ajena"

# --- HECHIZOS equipados (KAN-56) ---
# Array[SpellData]. VACIO por defecto: no todos los personajes tienen magia. Se
# equipan desde el panel de debug (la obtencion aleatoria se vera mas adelante).
var equipped_spells: Array:
	get: return lider().equipped_spells
	set(v): lider().equipped_spells = v
# TODOS los hechizos, para el panel de debug (equipar/quitar).
#
# SALE DEL MANIFIESTO, no de una lista escrita aqui. Antes era una lista a mano de diecisiete rutas,
# y paso lo que tenia que pasar: el primer hechizo que se creo despues (el Shock termico) no se podia
# ni equipar para probarlo, porque nadie se acordo de apuntarlo. Una herramienta de pruebas que no
# ve el contenido nuevo es justo la que no sirve el dia que la necesitas.
#
# El manifiesto lo genera tools/generar_tochos.gd escaneando la carpeta, asi que un hechizo nuevo
# aparece aqui solo con volver a pasar la herramienta. Por PRELOAD y no por su class_name: un
# class_name generado no esta en la cache de clases hasta que se abre el editor.
const _Libros = preload("res://scripts/core/libros.gd")

var _dev_spells: Array[String]:
	get: return _Libros.HECHIZOS

# ¿SABE alguno? Por los DISPONIBLES y no por los equipados: quien se sabe tres y hoy no lleva
# ninguno puesto sigue siendo un mago, y su pantalla de magias tiene que aparecer para que pueda
# ponerselos. Y por disponibles y no por sabidos para que al que solo tiene la varita (sin ningun
# grimorio leido) tambien le salga la pantalla: si no, no podria lanzar lo que el arma le presta.
func tiene_hechizos(pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else lider()
	return saber.hechizos_disponibles(p).size() > 0

# Mana maximo del jugador segun su Magia (para el HUD; en combate lo lleva el Combatant).
# Con los ESTADOS puestos (abilities_eff_de): un plato de Magia sube el maná maximo de verdad.
func player_max_mp(pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else lider()
	return StatsMath.max_mp_jugador(ficha.abilities_eff_de(p), p.base_mp)   # misma formula que en combate

# Vida MAXIMA de un personaje con sus stats actuales (para la barra de HP fuera de combate
# y el tope de la cura). Mismo calculo que crear_player_combatant, estados incluidos: comer un plato
# de Resistencia sube la vida maxima, y al caducar la vida se recorta (ver recortar_a_los_maximos).
func player_max_hp(pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else lider()
	# + la Vida % de las runas (09/10: en la pelea si estaba y aqui no; la barra del mapa y el tope de las curas se
	# quedaban en la vida sin runas).
	return StatsMath.max_hp_jugador(ficha.abilities_eff_de(p), p.base_hp) * Runas.vida_mult(p)   # misma formula que en combate

# Vida ACTUAL concreta (current_hp puede ser -1 = "llena"). La usan las barras.
func player_hp(pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else lider()
	return p.current_hp if p.current_hp >= 0.0 else player_max_hp(p)

# Mana ACTUAL concreto (hermano de player_hp).
func player_mp(pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else lider()
	return p.current_mp if p.current_mp >= 0.0 else player_max_mp(p)


# GASTAR maná FUERA del combate (recitar un hechizo en la mazmorra). Dentro de la pelea manda el
# Combatant (spend_mana); aqui la verdad esta en la ficha. Devuelve false si no llegaba: quien lo
# llama no debe hacer nada mas.
func gastar_mana(pj: PersonajeData, cuanto: float) -> bool:
	var p: PersonajeData = pj if pj != null else lider()
	var actual: float = player_mp(p)
	if actual < cuanto:
		return false
	p.current_mp = maxf(0.0, actual - cuanto)
	return true


# Lo que cuesta DE VERDAD un hechizo con el equipo puesto: su coste menos la Eficiencia del bastón /
# la varita (loadout_mods, que ya viene capada al 25%). Con suelo, para que ninguna combinación de
# mejoras deje los conjuros gratis.
#
# El combate hace esta MISMA cuenta en combat._coste_efectivo, pero desde el Combatant (que lleva la
# reducción ya bakeada) y multiplicando además por los estados que tenga encima en ese momento. Si
# tocas una, mira la otra.
func coste_mana_efectivo(spell: SpellData, pj: PersonajeData = null) -> float:
	if spell == null:
		return 0.0
	var p: PersonajeData = pj if pj != null else lider()
	return maxf(0.5, float(spell.coste_mana) * (1.0 - float(ficha.loadout_mods(p)["mana_reduccion"])))


# ¿Lleva encima un arma MAGICA (bastón en la principal o varita en la secundaria)? Es lo que permite
# recitar en el mapa. El criterio no se repite: es el mismo _es_arma_magica que usa la forja.
# LA HABILIDAD CARGAR: va siempre con el arco y la ballesta, fuera de los cuatro huecos (ver _aplicar_loadout).
const HAB_CARGAR: AbilityData = preload("res://resources/abilities/cargar.tres")
const HAB_UNTAR: AbilityData = preload("res://resources/abilities/untar.tres")

# True si la escena actual es el PUEBLO (donde se puede cambiar de equipo). Lo consulta
# el menu de personaje para habilitar/bloquear los cambios de armas/armadura.
func en_pueblo() -> bool:
	var s: Node = get_tree().current_scene
	return s != null and s.scene_file_path.ends_with("town.tscn")

# --- MOCHILA (del GRUPO; no es equipo de combate ni de nadie en particular) ---
# La UNICA cosa que sube la capacidad de carga. La basica suma +25 sobre los 25 del zurron;
# el TIER y la RAREZA la escalan. No se mejora con nucleos: los nucleos son para matar y
# aguantar, no para llevar mas trastos.
#
# Es del GRUPO y no de un personaje porque la BOLSA es una sola: el peso (crystals, materiales) ya
# se lleva en comun, asi que una mochila por cabeza no significaba nada y solo descuadraba la carga.
# Antes vivia en PersonajeData y la capacidad la marcaba la del LIDER, con lo que cambiar de cabeza
# con las teclas 1/2/3 te cambiaba la capacidad (y encima se quedaba pegada a la del lider anterior,
# porque era una cache que solo se recalculaba al equipar).
var mochila_equipo: BackpackData = null
# Sobrecarga GRADUAL: por encima del umbral, la penalizacion de velocidad crece por una CURVA
# (ver OVERLOAD_CURVA abajo) hasta un maximo. Ej: 90% -> 0%, 100% -> ~32%, 110% -> el tope.
#
# UMBRAL SUBIDO DEL 80% AL 90% (29/07). El problema no era la penalizacion, era LA BANDA QUE NO
# PUEDES USAR: como es un PORCENTAJE, cuanto mas capacidad tienes mas kilos te sobran a la vista sin
# poder tocarlos. Y la capacidad crece por dos sitios a la vez (la mochila y el tamaño del grupo, ver
# CARGA_POR_ACOMPANANTE), asi que justo cuando te ganas una bolsa mejor es cuando mas se nota: con 65
# de capacidad empezabas a arrastrarte en el 52, o sea 13 puntos de bolsa que ves y no puedes llenar.
# Mejorar la mochila tiene que sentirse como espacio de verdad, no como una cifra mas grande con la
# misma parte util.
#
# OJO AL EFECTO SECUNDARIO, que no es menor: la penalizacion se mide sobre (ratio - umbral), asi que
# subir el umbral SUAVIZA ademas el castigo a bolsa llena. Al 100% se pasa de x0.34 a x0.67. Es
# deliberado y va en la direccion que hacia falta: desde que el recitado esta exento del sobrepeso
# (ver combat.gd), un guerrero al x0.34 contra un mago al x1.00 era una diferencia de 3x en turnos.
# Con esto son 1.5x. Si algun dia se quiere el umbral tardio PERO el castigo duro de antes a bolsa
# llena, la palanca es el RANGO (a 0.10 el 100% vuelve a valer x0.20), no devolver el umbral al 80%.
var overload_threshold: float = 0.9    # % a partir del cual empiezas a ir lento
# CURVA, no recta (29/07). La penalizacion era LINEAL: cada punto de bolsa por encima del umbral
# costaba lo mismo, asi que rozar el limite y pasarte de largo se sentian igual de mal. Ahora crece
# con un exponente: los primeros puntos apenas se notan (llenar la bolsa del todo tiene que poder
# hacerse) y a partir del 100% se desploma, que es cuando de verdad vas cargado como una mula.
#
#   bolsa    90%   95%   100%   105%   110%
#   antes   x1.00 x0.84  x0.67  x0.50  x0.34
#   ahora   x1.00 x0.87  x0.68  x0.45  x0.20   <- el suelo llega en el 110%, no en el 114%
#
# El 100% se deja CLAVADO donde estaba (x0.67): ese punto ya estaba donde tenia que estar y lo unico
# que se queria cambiar era la forma de llegar y de seguir. Para mover el codo, OVERLOAD_CURVA (mas
# alto = mas perdon al principio y mas castigo al final); para mover donde toca fondo, el rango.
const OVERLOAD_CURVA := 1.3            # exponente de la curva (1.0 = la recta de antes)
var overload_rango: float = 0.20       # cuanta bolsa por encima del umbral hasta tocar el suelo
var overload_max_penalty: float = 0.8  # penalizacion maxima (0.8 = -80% velocidad)


# ============================================================
#  BAUL DE EQUIPO (armas/armaduras poseidas) y ALMACEN DEL HOGAR (materiales)
# ============================================================

# Añade un arma/escudo/varita al baul (sin duplicados).
func add_owned_weapon(item: Resource) -> void:
	if item != null and not owned_weapons.has(item):
		owned_weapons.append(item)

# Añade una pieza de armadura al baul (sin duplicados).
func add_owned_armor(pieza: ArmorData) -> void:
	if pieza != null and not owned_armor.has(pieza):
		owned_armor.append(pieza)


# --- FORJA: crear una INSTANCIA propia de un item, con su tier/rareza/mejoras ---
# 'base' es el .tres compartido (plantilla). Se duplica para que cada copia tenga
# su propia identidad: asi puedes tener dos espadas cortas distintas, y llevar una
# en cada mano. Devuelve la instancia creada, ya metida en el baul.
# 'registrar' (por defecto true) mete la pieza en TU baul (owned_*). Se pone a FALSE para el DOBLE
# de otro humano en una pelea de red: ese arma no es tuya, y registrarla te llenaba el inventario de
# copias del compañero (una por cada vez que se unia a tu pelea). Ver ficha_de_dict.
# 'banda' va la ULTIMA y con default a proposito: es el sub-tier del mineral y solo lo usan las
# herramientas, asi que los llamadores de siempre (armas, armaduras, escudos, mochilas) no se tocan.
func crear_item(base: Resource, tier: int, rareza: int, mejoras: Dictionary,
		registrar: bool = true, banda: int = 0) -> Resource:
	if base == null:
		return null
	var copia: Resource = base.duplicate()
	var meta: Dictionary = {
		"tier": maxi(1, tier),
		"rareza": clampi(rareza, 0, Upgrades.RAREZA_SLOTS.size() - 1),
		"mejoras": mejoras.duplicate(),
		"banda": maxi(0, banda),
		# Ruta de la PLANTILLA base. La copia duplicada pierde su resource_path, asi que sin esto
		# no habria forma de reconstruir la pieza en otra maquina (cofre compartido, multi).
		"ruta_base": str(base.resource_path),
	}
	if not registrar:
		# PIEZA AJENA (el doble de un compañero, un muñeco del roster, una vitrina): su meta va PEGADA al
		# objeto y no a item_meta, que es TU baul. Antes entraba en item_meta con el propio objeto de clave:
		# no se liberaba nunca y acababa en tu guardado (50 repintados del roster = 50 piezas fantasma).
		# meta_de y tiene_meta la encuentran igual. Prueba: tools/unitarias/test_item_meta.gd
		copia.set_meta(META_AJENA, meta)
		return copia
	item_meta[copia] = meta
	if copia is ArmorData:
		add_owned_armor(copia as ArmorData)
	elif copia is BackpackData:
		if not owned_mochilas.has(copia):
			owned_mochilas.append(copia as BackpackData)
	elif copia is ToolData:
		# Sin esta rama una herramienta caeria en add_owned_weapon y acabaria en el baul de ARMAS.
		if not owned_tools.has(copia):
			owned_tools.append(copia as ToolData)
	else:
		add_owned_weapon(copia)
	return copia


# --- PACK INICIAL ---
# Regalo de bienvenida, UNA vez por partida: un arma a elegir (ni bastón ni varita: la magia
# te la pagas tu) y tres pociones menores. Es la red de seguridad de que nadie baje a la
# mazmorra a puños; a partir de ahi, la tienda cobra.
var pack_inicial_reclamado: bool = false

# VELOCIDAD DE COMBATE elegida: 1.0 (normal) o 2.0 (doble). Acelera la pelea ENTERA -- barra de
# accion, animaciones y pausas-, no solo los dibujos.
#
# En MULTIJUGADOR manda la del DUEÑO de la pelea, no la de cada uno: si te unes a la pelea de un
# compañero que juega a x2, la ves a x2 (para ir a su ritmo), y cuando el se une a la tuya la ve a
# la tuya. Ver combat.gd (_vel_pelea), que es quien resuelve cual toca.
var velocidad_combate: float = 1.0

const PACK_ARMAS: Array[String] = [
	"res://resources/weapons/daga.tres",
	"res://resources/weapons/estoque.tres",
	"res://resources/weapons/espada_corta.tres",
	"res://resources/weapons/espada_larga.tres",
	"res://resources/weapons/maza_peq.tres",
	"res://resources/weapons/mandobles.tres",
	"res://resources/weapons/hacha_grande.tres",
	"res://resources/weapons/martillo_grande.tres",
]
const PACK_POCION := "res://resources/consumables/pocion_menor.tres"
const PACK_POCIONES_N := 3

# Y EL FAROLILLO, que desde que la mazmorra esta a oscuras es tan red de seguridad como el arma:
# sin el no se ve, y sin carbon el farolillo no alumbra. Va el mas rancio que hay (T1 Comun, sin
# mejoras) y tres carbones vegetales -- unos 15 minutos de luz, que dan para los primeros pisos y
# se acaban. A partir de ahi, o picas carbon o lo haces en la carpinteria.
const PACK_LAMPARA := "res://resources/tools/farolillo_basico.tres"
const PACK_CARBON := "res://resources/materials/carbon_vegetal.tres"
const PACK_CARBON_N := 3

func reclamar_pack_inicial(base_arma: Resource) -> bool:
	if pack_inicial_reclamado or base_arma == null:
		return false
	var arma: Resource = crear_item(base_arma, 1, Upgrades.Rareza.COMUN, {})
	var pocion: Resource = load(PACK_POCION)
	if pocion != null:
		consumo.add_consumable(pocion as ConsumableData, PACK_POCIONES_N)
	# El farolillo pasa por crear_item como cualquier pieza forjada: asi tiene su entrada en
	# item_meta (T1, Comun, banda 0) y radio_lampara puede leerla. Sin meta seria "no forjada" y
	# no alumbraria mas que el suelo duro.
	var base_lampara: Resource = load(PACK_LAMPARA)
	if base_lampara != null:
		var farol: Resource = crear_item(base_lampara, 1, Upgrades.Rareza.COMUN, {})
		utiles.equipar_herramienta(farol as ToolData)
	var brasa: Resource = load(PACK_CARBON)
	if brasa != null:
		for i in PACK_CARBON_N:
			guardar_material(MaterialItem.crear(brasa as MaterialData,
				MaterialItem.Calidad.NORMAL))
	pack_inicial_reclamado = true
	print("[tienda] Reclamas el pack inicial: %s + %d pociones + farolillo y %d carbones." % [
		escaparate.item_display_name(arma), PACK_POCIONES_N, PACK_CARBON_N])
	return true


# REPARACION de los invitados de un mundo compartido que perdieron el farolillo: hasta el 14/09/2026
# la lampara no viajaba en el JugadorData (ver Net.partida.jd_a_dict) y cada autoguardado se la borraba. Como
# ya habian reclamado el pack, no habia forma de recuperarla. Solo se devuelve la del pack, y solo a
# quien lo reclamo y no tiene NINGUNA lampara: a nadie se le regala una segunda.
func _devolver_farolillo_perdido() -> void:
	if not pack_inicial_reclamado or equipped_lampara != null:
		return
	for t in owned_tools:
		if t is ToolData and int((t as ToolData).tipo) == ToolData.Tipo.LAMPARA:
			return
	var base_lampara: Resource = load(PACK_LAMPARA)
	if base_lampara == null:
		return
	var farol: Resource = crear_item(base_lampara, 1, Upgrades.Rareza.COMUN, {})
	utiles.equipar_herramienta(farol as ToolData)
	print("[mundo] se devuelve el farolillo del pack a un jugador que lo habia perdido")


# ============================================================
#  OFICIOS: REFINAR (herrero: fundir/batir · peletero: curtir), FORJAR y MEJORAR
#  La math vive en forge.gd; aqui solo el estado (que hay en el baul, que se consume).
#  Igual que la boticaria: todo sale del HOGAR, no de la bolsa.
#
#  La cadena:
#    mineral --fundir--> LINGOTE --batir--> CHAPA        (herrero)
#    cuero   --curtir--> CUERO CURTIDO                   (peletero)
#    ARMA     = lingote + cuero curtido
#    ARMADURA = chapa   + cuero curtido  (un paso mas: por eso es mas trabajo)
# ============================================================

# Las TRES habilidades de oficio, hermanas de la Mezcla de la boticaria. HOY NO EXISTEN COMO
# HABILIDAD: lo unico que hay es el CONTADOR OCULTO, que sube solo con el oficio y que sera lo
# que desbloquee la habilidad al subir de nivel. Hasta entonces los efectos estan ESCRITOS
# pero APAGADOS (ver habilidad_*): asi el dia que se desbloqueen, el que lleve mil lingotes
# fundidos ya se los ha ganado.
#   - Herreria: al refinar metal, tira por subir UN escalon la calidad (y con oficio de sobra, un
#     intacto puede salir PURO, que es una calidad que no se recolecta); y al forjar, empuja la
#     tirada de rareza a tu favor. Hasta el 16/09/2026 lo primero era otro oficio, la METALURGIA
#     (ver _migrar_metalurgia).
#   - Peleteria: lo mismo, con la piel.
#
# SON DEL PERSONAJE, no del grupo. Estaban aqui como variables sueltas, o sea compartidas por todos:
# el rango del desarrollo ya era individual (PersonajeData.desarrollos_rango) pero el contador que lo
# desbloquea era comun, asi que un personaje se ganaba la Metalurgia con lo que habia fundido otro.
# Ahora delegan en el lider, igual que los de combate: se lo lleva quien esta delante del yunque.
# Van por EL ARTESANO que elijas en la pantalla de cada taller (ver artesano()), no por el lider: lo
# que se curte o se forja lo hace alguien, y es ese alguien quien aprende el oficio.
var peleteria_exp: float:
	get: return artesano("peleteria").peleteria_exp
	set(v): artesano("peleteria").peleteria_exp = v
# HERRERIA sube al fundir/batir/hacer hebillas Y al forjar (ver _migrar_metalurgia).
var herreria_exp: float:
	get: return artesano("herreria").herreria_exp
	set(v): artesano("herreria").herreria_exp = v
# CARPINTERIA es la hermana de la Herreria en la madera: empuja la calidad al ASERRAR tablones y la
# rareza al FORJAR armas magicas. Un unico contador, que sube con ambas acciones.
var carpinteria_exp: float:
	get: return artesano("carpinteria").carpinteria_exp
	set(v): artesano("carpinteria").carpinteria_exp = v

# Los contadores ocultos de los perks de COMBATE. Misma idea que los de oficio: suben SOLOS
# haciendo lo suyo, y son lo que decide si el perk te sale al subir de nivel (ver DESARROLLOS y
# _req_cumplido). A diferencia de los de oficio, estos no encienden ningun interruptor: el perk
# se consulta en vivo desde desarrollos_elegidos. El CAZADOR no tiene contador (solo sale en el
# primer ascenso). No se enseñan en ninguna UI: solo en el panel de debug.
# Son del PERSONAJE (cada uno se gana los suyos peleando), asi que delegan en el lider.
var esquivas_exp: float:             # Reflejos: cada ataque que esquivas
	get: return lider().esquivas_exp
	set(v): lider().esquivas_exp = v
var hechizos_exp: float:             # Erudito: cada hechizo que lanzas
	get: return lider().hechizos_exp
	set(v): lider().hechizos_exp = v
var recitado_exp: float:             # Encantamiento rapido: cada frase de recitado acertada
	get: return lider().recitado_exp
	set(v): lider().recitado_exp = v
var dano_recibido_exp: float:        # el daño que encajas. YA NO lo usa ningun desarrollo (ver abajo)
	get: return lider().dano_recibido_exp
	set(v): lider().dano_recibido_exp = v
var dano_infligido_exp: float:       # Cazador: el daño que HACES (acumula el daño; solo nivel 1)
	get: return lider().dano_infligido_exp
	set(v): lider().dano_infligido_exp = v
# AUTORREGENERACION: el daño que PARAS levantando la guardia. Antes iba por dano_recibido_exp, y eso
# castigaba justo a quien la quiere: el tanque encaja poco PORQUE se defiende bien, asi que cuanto
# mejor hacia su trabajo mas tardaba en ganarse el perk de su trabajo. Con el bloqueo se invierte el
# signo. dano_recibido_exp se queda vivo porque sale en el informe, pero ya no gatea nada.
var dano_bloqueado_exp: float:
	get: return lider().dano_bloqueado_exp
	set(v): lider().dano_bloqueado_exp = v

# --- LO QUE YA HAS VISTO (id -> true) ---
# El menu del herrero listaba los tres metales desde el minuto uno. Eso es abrumador y ademas
# te enseña cosas que no puedes hacer: te pasas la partida mirando una fila de acero que no vas
# a tocar hasta el piso 11. Un metal solo aparece en la forja cuando te has traido algo de el.
#
# Se apunta el ID, no el item: gastarte el ultimo lingote no te des-enseña que el hierro existe.
var materiales_vistos: Dictionary = {}

# Multiplicador de velocidad por sobrecarga (1.0 = normal). Baja cuanto mas te pasas del umbral,
# hasta un suelo (1 - overload_max_penalty). NO es lineal: ver OVERLOAD_CURVA arriba, con la tabla.
func overload_speed_factor() -> float:
	var over: float = ficha.ratio_carga() - overload_threshold
	if over <= 0.0:
		return 1.0
	var t: float = clampf(over / maxf(0.001, overload_rango), 0.0, 1.0)
	return 1.0 - overload_max_penalty * pow(t, OVERLOAD_CURVA)


# LA UNICA TECLA DE DEV QUE QUEDA: la Ñ (informe). Las otras siete -U/H/R/T/P/B/N- vivian aqui y
# estaban VIVAS en la build normal, y eso ha costado caro: en el playtest del 16/08 el hermano le dio
# a la U sin querer a media mazmorra, que CONSOLIDA desde cualquier sitio, y a partir de ahi toda la
# medicion de la sesion era mentira ("solo he subido 3" cuando habia subido 31). Ahora estan en el
# panel de dev (debug_panel._build_atajos), donde hay que ir a buscarlas a proposito.
#
# La Ñ se queda porque solo LEE (vuelca el informe) y es justo el instrumento con el que se
# diagnostica: tiene que poder pulsarse sin abrir nada. La P de DENTRO del combate (desatascar) vive
# en combat.gd y tambien se queda: es la salida cuando el turno se cuelga y no se puede abrir un menu.
#
# OJO, va en _unhandled_key_input Y NO EN _input A PROPOSITO: _input corre ANTES que la GUI,
# asi que estas teclas se comian lo que escribias en cualquier campo de texto (el nombre de la
# creacion de personaje: la R recargaba la escena, la T te mandaba al sandbox...).
# No lo devuelvas a _input.
#
# Un control con el foco (LineEdit) CONSUME las teclas imprimibles, y lo "unhandled" solo recibe las
# que nadie ha consumido: asi se escribe tranquilo y las teclas de dev siguen funcionando por el mapa.
# La consulta a escribiendo() es un CINTURON explicito encima de eso: deja la intencion escrita y no
# hace que el comportamiento dependa de un orden de despacho del motor que es facil de romper sin
# darse cuenta (p.ej. si algun dia una de estas teclas deja de ser una letra imprimible).
func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if escribiendo():
		return
	# En el MENU todavia no hay partida: aqui una T (sandbox) o una R (recargar) no llevan a
	# ningun sitio bueno, porque no hay personaje que meter en el mundo.
	var esc: Node = get_tree().current_scene
	if esc != null and esc.scene_file_path.ends_with("main_menu.tscn"):
		return
	# LA Ñ: no tiene constante propia en Godot. En un teclado español ocupa la posicion fisica del
	# KEY_SEMICOLON, pero eso depende de la distribucion, asi que se mira TAMBIEN el caracter que ha
	# producido (241 = ñ). Con las dos vias funciona la tecla se llame como se llame en cada maquina.
	var tecla := event as InputEventKey
	if tecla.keycode == KEY_SEMICOLON or tecla.unicode == 241 or tecla.unicode == 209:
		dev.dev_informe()


# ============================================================
#  LA ARENA NO DEJA HUELLA (ver arena_foto.gd)
# ============================================================
const _ArenaFoto := preload("res://scripts/core/arena_foto.gd")


# Mete un enemigo del mapa en el combate EN CURSO (hito 5.4): un bicho que te alcanza mientras
# peleas se une en vez de rebotar. Devuelve false si no cabe -> el que llama lo pone en cola.
# Mantiene el cruce por INDICE entre combat._enemies y _active_enemies, que es como vuelven los
# muertos al cerrar: si el refuerzo reutiliza el hueco de un cadaver, el nodo desplazado se mata
# aqui mismo y el nuevo ocupa su puesto en la lista.
# LA COLA DE LA PELEA (idea del usuario tras el playtest del 11/09/2026). La pantalla solo pinta
# MAX_ENEMIGOS; el que llega con la pelea llena entra igual, como el sexto, septimo..., congelado y
# sin tarjeta, y sale en cuanto cae uno (meter_de_la_cola, desde combat._morir_enemigo). Antes se
# quedaba en el MAPA reintentando con su IA a medias: embestia en bucle, sonaba su golpe sin parar y
# podia arrastrar a otro jugador a una pelea aparte. Siendo parte de la pelea no hace nada de eso, y
# las lineas rojas y el "atacarle te une" le salen solos (esta congelado y reservado a esta pelea).
var _cola_combate: Array:
	get: return pelea.cola
	set(v): pelea.cola = v


# LO QUE LA PRIMERA PELEA DE LA SESION PAGABA AL ABRIRSE, adelantado a la carga del piso (optimizacion 1E, 19/10/2026),
# que va tapada por la pantalla de carga: la musica de pelea y de jefe (~37 ms) y las caras del grupo en la barra de
# turnos (~45 ms, ver RetratoCombate.precalentar). Si ya esta hecho, no cuesta nada.
const _RETRATO_COMBATE := preload("res://scripts/ui/retrato_combate.gd")
const _TURN_TIMELINE := preload("res://scripts/ui/turn_timeline.gd")
const _FAENA_SCRIPT := preload("res://scripts/world/faena.gd")
