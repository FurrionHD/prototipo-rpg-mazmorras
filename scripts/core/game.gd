# ============================================================
#  game.gd  (AUTOLOAD: se llama "Game" y esta disponible en todo el juego)
#  - Guarda las stats del JUGADOR (persisten entre combates, incluida la vida).
#  - Abre la pantalla de combate ENCIMA de la mazmorra (overlay) y pausa el
#    resto del juego mientras dura. Al terminar, reanuda y, si ganaste,
#    elimina al enemigo de la mazmorra.
# ============================================================

extends Node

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
	var pj: PersonajeData = pj_de_combatant(c)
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
	return pj if pj != null and not esta_de_encargo(pj) else lider()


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
		if esta_de_encargo(pj):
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
	if precio > 0 and not gastar(precio):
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
		equipar_arma(arma as WeaponData, pj)
		print("[taberna] %s se une GRATIS y trae %s." % [pj.nombre, item_display_name(arma)])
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
# Rendimientos decrecientes RELATIVOS AL TOPE, medidos SOBRE EL PROGRESO DE ESTE NIVEL
# (interno - base_nivel), NO sobre el total de por vida:
#   factor = max(FLOOR, (1 - progreso_del_nivel/999)^POWER)
#
# CADA NIVEL ES SU PROPIA ARENA. Al ascender el rango VISIBLE vuelve a I, asi que la curva de
# aprendizaje tiene que volver a empezar con el: si midiera el total de por vida, arrancarias el
# nivel 2 viendo rango I pero ganando ya al 48% de ritmo (interno 600), camino del suelo del 15%.
# La barra diria "empiezas de cero" y la formula diria "estas casi tope".
#
# Y NO, esto no regala excelia con bichos viejos: quien decide si algo es un reto es reto(), que
# contra contenido de niveles ANTERIORES divide por el acumulado oculto (ver mas abajo). Son dos
# frenos SEPARADOS a proposito y se multiplican:
#   - el factor dice "cuanto me queda por aprender de esta habilidad EN ESTE NIVEL"
#   - el reto dice   "esto es un reto para mi poder REAL"
# Un slime de piso 1 a nivel 2 sale a ~125 golpes por punto de Fuerza aunque el factor sea 1.0.
#
# La escala sigue siendo 999 (ABILITY_CAP) porque es la misma que usan las letras de rango I-S:
# el tramo 0->600 (el que juegas cada nivel) recorre factor 1.00 -> 0.48, y exprimir un nivel mas
# alla de C sigue decayendo hasta DIMINISH_FLOOR.
const ABILITY_CAP := 999.0
const DIMINISH_POWER := 0.8        # <1 = curva mas suave (aguanta mas arriba)
const DIMINISH_FLOOR := 0.15       # suelo de la zona media-alta
# Y EL ULTIMO TRAMO, EL DE RANGO S, ES OTRA HISTORIA. El suelo de arriba era PLANO hasta el infinito:
# a partir del punto en que la curva lo tocaba (~906) el ritmo se quedaba clavado en el 15% y ya no
# bajaba nunca mas. Resultado: el tramo 900-999 costaba lo mismo que cualquier otro tramo de 99
# puntos, y ademas nada frenaba al pasarse del tope -- el usuario se planto en 1024 de Resistencia
# "sin hacer tantisimo".
#
# Ahora, desde ese mismo punto, el factor baja EN LINEA RECTA hasta DIMINISH_FIN al llegar a 999.
# Dos propiedades que importan:
#   - EL TRAMO 0-906 NO CAMBIA NI UN DECIMAL. El punto de corte no es un numero a ojo: se calcula
#     como el sitio exacto donde la curva vale DIMINISH_FLOOR, asi que las dos mitades empalman sin
#     escalon y toda la calibracion anterior sigue en pie (ver la memoria del ajuste holistico).
#   - No llega a cero: rematar una habilidad tiene que ser duro, no imposible.
# Cuesta unas 2,7 veces mas que antes recorrer el ultimo tramo.
const DIMINISH_FIN := 0.02

# --- SUBIR DE NIVEL ---
const NIVEL_SPIKE := 0.10          # +10% al bakear las stats en la base (para que el salto se note)
const RANGO_C_MIN := 600           # rango C (Abilities.rank_letter: 600-699 = C). Umbral para poder subir.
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
const RETO_MAX := 8.0              # tope de dificultad relativa (enemigo muy superior = mas ganancia)
# Tope de reto SOLO para las stats FISICAS (Fuerza/Resistencia/Agilidad): mas
# bajo que el de Destreza (8) para que no se disparen contra enemigos superiores.
const RETO_MAX_FISICO := 5.0
# Suelo de PODER del jugador (solo lo usa reto() -> stats fisicas). A nivel 0 tu
# poder real es ~0; este suelo evita que CUALQUIER bicho te parezca amenaza
# maxima al arrancar (con 40, el slime por defecto de 125 da reto ~3, graduado).
# OJO: el minijuego de Destreza usa OTRO piso (EXTRACTION_DESTREZA_FLOOR), aparte.
const PODER_JUGADOR_SUELO := 40.0
# Ganancias base por fuente (ajustables).
const GAIN_FUERZA_ATAQUE := 0.15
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
# SUBIDA DE PRUEBA (20/07): la RECOLECCION rendia demasiado poca stat por pieza — un material base
# daba ~0.6, y farmear se hacia largo. Se multiplica x2.5 la ganancia de los TRES minijuegos de
# recoleccion (mineria, herboristeria, talado), SIN tocar su dificultad (curva_reto y las formulas
# de reto se quedan igual): el minijuego cuesta lo mismo, solo paga mas. La extraccion del cristal
# sube solo x1.5, porque cae de CADA bicho que matas y a x2.5 dispararia la Destreza sobre todo lo
# demas. Numeros a revisar en el playtest -> Excel.
#
# DESTREZA: se entrena en DOS sitios (extraccion del cristal + herboristeria). La planta pesa mas
# POR PIEZA porque es mas escasa y menos perdonable (una pasada por tallo); el cristal cae de cada
# bicho, por eso su multiplicador es el mas bajo.
# Recortadas un 35% (x0.65): la Destreza subia mas que el resto de stats en el playtest, asi
# que se baja la recompensa de sus DOS fuentes por igual (la dificultad del minijuego no se toca).
const GAIN_DESTREZA_MINIJUEGO := 0.88  # extraccion del cristal (era 1.35, x0.65)
const GAIN_DESTREZA_PLANTA := 1.79     # herboristeria, hoz (era 2.75, x0.65)
# FUERZA: la mineria es la primera fuente de Fuerza que no es pegarse con algo.
const GAIN_FUERZA_MINERIA := 2.25      # (0.9 x2.5)
# AGILIDAD: el talado. Talar NO va de fuerza bruta (si fuese Fuerza, entre la mina y la madera
# la Fuerza se dispararia y las demas se quedarian atras): va de COMPAS, o sea de Agilidad. Y
# de paso le da a la Agilidad una fuente fuera del combate, que le faltaba.
const GAIN_AGILIDAD_TALA := 2.5        # (1.0 x2.5; ver GAIN_AGILIDAD_HUIDA sobre el x1.5 deshecho)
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
# REPARTO DE LA RESISTENCIA EN GRUPO. El aggro (escudo x2, Provocar x4) desviaba casi todos los
# golpes al tanque, y sin querer congelaba la Resistencia del grupo entero: los demas apenas
# encajaban golpes, y el tanque los encajaba MUY reducidos. Asi que la ganancia por golpe se
# multiplica segun lo lejos que este tu cuota REAL de aggro de tu cuota JUSTA (1 / nº de aliados):
#   deficit = 1 - cuota/justa   (te pegan MENOS de lo que te tocaria: el mago)
#   exceso  = 1 - justa/cuota   (te pegan MAS de lo que te tocaria: el del escudo)
#   mult    = 1 + K * pow(desvio, RESIS_APORTE_EXP)
# Ambos desvios estan normalizados a 0..1, asi que el bono esta acotado por su K y la curva queda
# ANCLADA: sin escudo ni Provocar todos van a cuota justa, desvio 0, mult 1.0 (nada cambia).
# K y el exponente estan calibrados para dar, en grupo de 4 con un escudero, +25% a los otros tres
# sin provocar y +50% provocando (los dos numeros pedidos en el playtest). Al tanque se le da un
# empujon MUCHO menor a proposito: ya entrena mas por FRECUENCIA (se come casi todos los golpes),
# esto solo compensa que le lleguen mermados. Ver combat.gd._mult_resistencia_aggro.
# SUELO de resistencia a estados de todo personaje, vaya como vaya vestido. Sin esto, ir sin
# armadura significaba tragarse TODOS los estados que te tirasen: cada veneno prendia, siempre, y no
# habia nada que jugarse. No salva de nada por si solo, solo abre la puerta a que a veces no te
# pegue. El tope sigue siendo RESISTENCIA_CAP.
#
# BAJADO DE 0.15 A 0.05 al hacer que la armadura aporte siempre (ver Upgrades.resist_de_armadura).
# Con el suelo en 0.15 y la armadura en 0, ir desnudo daba EXACTAMENTE la misma resistencia que una
# armadura T2 epica a +9 completa: el suelo era toda la resistencia que existia, o sea que vestirse
# no protegia de un veneno lo mas minimo. Ahora el grueso lo pone lo que llevas puesto y esto vuelve
# a ser lo que dice ser: un suelo.
const RESIST_ESTADOS_BASE := 0.05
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
# Cuanto mas mana dan las armas magicas de lo que dice su ficha. Sube a la vez el goteo por turno y
# el mana por victoria (ver loadout_mods). Vive AQUI y no en los .tres porque las armas ya forjadas
# son copias congeladas en la partida y no verian el cambio.
const MAGIA_REGEN_BONUS := 1.25
const MAGIA_COSTE_REF := 4.0   # coste de referencia (Chispa) para el factor de mana
# --- Dificultad de la extraccion ---
# La exigencia sale del TIER (categoria) del cristal, NO del enemigo ni del piso: un cristal de
# tier alto es dificil de sacar lo consigas donde lo consigas. Dificultad relativa =
# exigencia_del_tier / (tu Destreza x PESO + SUELO). ~1 = a la par (comodo, sacas intacto); >1
# mas dificil (zona mas pequeña + mas pulsaciones + marcador mas rapido).
#
# EXTRACTION_REQ_POR_TIER[tier] = exigencia de ese tier. Curva elegida por el usuario: suave abajo
# (t1-t3) y subiendo parejo hasta el techo t6 = 420 de Destreza. La Destreza a la que cada tier
# queda "al punto" (dificultad 1.0) es (req - SUELO) / PESO: t1~10, t2~60, t3~120, t4~220, t5~320,
# t6~420. Indice 0 = reserva. PROVISIONAL.
# Categorias 7-10 (t2/t3 profundo y jefes: el minotauro es cat 10) siguen la misma pendiente;
# PROVISIONALES hasta que exista la escalera de enemigos de pisos 7-12. Por ENCIMA de la tabla la
# exigencia se EXTRAPOLA con EXTRACTION_REQ_STEP (ver _extraction_req): escala a cualquier categoria
# sin tener que escribir cientos de entradas a mano.
const EXTRACTION_REQ_POR_TIER: Array = [35.0, 35.0, 70.0, 130.0, 220.0, 320.0, 420.0, 520.0, 620.0, 720.0, 820.0]
const EXTRACTION_REQ_STEP := 100.0   # exigencia extra por cada categoria por encima de la tabla
const EXTRACTION_BASE_ZONE := 0.16      # tamaño de zona a dificultad 1
const EXTRACTION_HITS_MIN := 2          # por bien que se te de, dos toques (uno seria "y listo")
const EXTRACTION_DESTREZA_FLOOR := 30.0 # suelo de skill (subido de 20 al aplicar RECOLECCION_STAT_PESO: mantiene la dificultad del novato)
const EXTRACTION_BASE_MARKER := 0.75    # velocidad del marcador a dificultad 1
# TECHO de la velocidad del marcador (recorridos de la barra por segundo).
#
# Es el minijuego mas VIEJO y el unico que no tenia tope: la dificultad lo aceleraba, el piso
# lo aceleraba, y ademas CADA ACIERTO lo acelera otra vez (speed_step). Con la barra midiendo
# ~1150 px, a 0.8 ya iban ~920 px/s, y tras un par de aciertos se ponia en el doble: a esas
# velocidades el marcador salta decenas de pixeles por frame y se ve BORROSO por muchos FPS
# que haya (a 144 estables seguia sin verse nitido). Lo dificil tiene que ser acertar en una
# zona ESTRECHA, no perseguir con la vista algo que ya no se puede seguir.
const EXTRACTION_MARKER_MAX := 1.3

# SUELO del reto A EFECTOS DE VELOCIDAD, comun a los tres minijuegos. La dificultad relativa
# tambien ensancha o estrecha la ventana, y ahi si tiene sentido que baje de 1 (si eres muy
# superior al material, aciertas mas facil). Pero dejarla bajar por debajo de 1 en la VELOCIDAD
# era un error: hacia que el marcador de un veterano fuese al 60-70% de su velocidad base, o
# sea que cuanto mejor eras, mas LENTO y mas aburrido se volvia el minijuego. Justo al reves de
# lo que tiene que pasar. Con el suelo a 1.0, la velocidad base es el MINIMO: lo que la pericia
# te regala es la ventana, no el tedio.
const RECOLECCION_VEL_RETO_MIN := 1.0
const RECOLECCION_VEL_RETO_MAX := 2.5
# PESO de la stat en la DIFICULTAD de la recoleccion (los 4 minijuegos: dificultad =
# exigencia / (stat × PESO + suelo)). Antes la stat entraba 1:1 y la recoleccion se volvia
# trivial en cuanto subias un poco -> "se facilita demasiado rapido". Con un peso < 1, mejorar
# la stat sigue ayudando pero MUCHO mas despacio (tardas en notarlo). Los suelos se subieron a
# la par (20 -> 30) para que el NOVATO conserve su dificultad de arranque; lo que cambia es la
# PENDIENTE de mejora, no el punto de partida. PROVISIONAL (afinar con pruebas/Excel).
const RECOLECCION_STAT_PESO := 0.5
# Pivote para la GANANCIA de Destreza: solo aprendes de verdad si la extraccion
# fue dura PARA TI. Por debajo de este reto la ganancia cae en picado (curva ^2);
# por encima se mantiene. Sube el pivote para castigar mas las extracciones
# faciles (experto sacando de bichos flojos ~0); bajalo para lo contrario.
const EXTRACTION_DESTREZA_PIVOTE := 1.5
# Por ENCIMA del pivote la Destreza SIGUE subiendo con el reto (extraccion
# durisima = novato vs bicho superior = mucha mas Destreza), pero COMPRIMIDA por
# esta pendiente para no dispararse, y con un tope PROPIO mas alto que el global
# RETO_MAX (una extraccion brutal enseña mucho mas que una "solo dificil").
const EXTRACTION_DESTREZA_SLOPE := 0.65
const EXTRACTION_DESTREZA_RETO_MAX := 8.0

# --- RECOLECCION: dificultad de los dos minijuegos ---
# Misma idea que la extraccion (dificultad RELATIVA: lo que exige el material contra la
# stat que lo trabaja), pero cada actividad mira SU stat: la veta pide FUERZA, la planta
# pide DESTREZA.
#
# APAGADO (era 1.10, o sea +10% COMPUESTO por piso). Existia porque solo habia TRES minerales
# para quince pisos: sin el, picar en el piso 12 era igual de facil que en el 1. Con los
# sub-tiers el propio material ya codifica la profundidad (cobre -> veteado -> profundo ->
# hierro -> templado -> negro), asi que el factor pasaba a contar lo mismo DOS VECES.
#
# Y se le iba de las manos: al piso 12 multiplicaba por 2.85 y al 13 por 3.14, con lo que el acero
# pedia una Fuerza de ~2500. Ojo con la lectura facil de ese numero: 999 (ABILITY_CAP) es el tope
# del RANGO VISIBLE de un nivel, NO del total de por vida — el total (stat_total), que es lo que
# mira la recoleccion, no se resetea nunca y encima crece un NIVEL_SPIKE extra en cada ascenso, asi
# que pasar de 999 acumulado es normal. Aun asi 2500 no era "imposible", era peor: como la ganancia
# la frena la curva de ESE nivel, era farmear eternamente para picar la veta de tu propio piso.
#
# Si algun dia vuelve a hacer falta, la pregunta correcta es "¿le falta un sub-tier a este tramo?"
# antes que subir esto.
const RECOLECCION_PISO_FACTOR := 1.0

# MINERIA (pico, Fuerza). La Fuerza ensancha la franja optima Y la baja: un brazo fuerte
# rompe la veta sin tener que cargar el pico hasta arriba.
const MINERIA_FUERZA_FLOOR := 30.0      # suelo de skill (subido de 20 al aplicar RECOLECCION_STAT_PESO)
const MINERIA_BASE_VENTANA := 0.22      # ancho de la franja optima a dificultad 1
const MINERIA_BASE_CARGA := 1.15        # velocidad de la barra de carga a dificultad 1 (subida: no dar tanto margen para clavar la banda a stat baja)
const MINERIA_CARGA_MIN := 0.8          # suelo duro: por debajo de esto cargar es esperar
# TECHO de la barra de carga: por encima de esto la barra deja de ser un reto y pasa a ser un
# borron (ver EXTRACTION_MARKER_MAX, que es donde se noto el problema).
const MINERIA_CARGA_MAX := 2.2
const MINERIA_GOLPES_BASE := 3.0        # golpes necesarios a dificultad 1
const MINERIA_PIVOTE := 1.5             # por debajo de este reto, la Fuerza casi no sube
const MINERIA_SLOPE := 0.65
const MINERIA_RETO_MAX := 5.0           # tope FISICO (como el resto de la Fuerza)

# HERBORISTERIA (hoz, Destreza). El nucleo del corte limpio es FINO: aqui no se machaca,
# se acierta. La Destreza lo ensancha y frena la pasada.
const HERB_DESTREZA_FLOOR := 30.0       # suelo de skill (subido de 20 al aplicar RECOLECCION_STAT_PESO)
const HERB_BASE_NUCLEO := 0.06          # semiancho del corte limpio a dificultad 1
const HERB_BORDE_MULT := 2.2            # el borde (corte sucio) es este multiplo del nucleo
const HERB_BASE_VEL := 0.9              # pasadas/seg a dificultad 1
# TECHO de la pasada (mismo motivo que MINERIA_CARGA_MAX): lo que hace dificil un tallo es que
# el NUCLEO sea fino, no que el marcador sea imposible de seguir con la vista. Bajado de 1.6:
# con Destreza insuficiente para un material de tier alto la pasada se disparaba y, al ser UNA
# pasada por tallo sin repesca, era literalmente inacertable. Ahora se compensa con mas cortes
# (ver start_herboristeria): el reto se mantiene, pero cada pasada se puede seguir. PROVISIONAL.
const HERB_VEL_MAX := 1.1
const HERB_PIVOTE := 1.5
const HERB_SLOPE := 0.65
const HERB_RETO_MAX := 8.0              # mismo tope que la extraccion: las dos son Destreza

# TALADO (hacha, Agilidad). Aqui no hay punteria: hay COMPAS. La Agilidad ensancha la ventana
# del hachazo y frena el tempo; el resto lo pones tu no perdiendo el ritmo (ver talado.gd).
const TALA_AGILIDAD_FLOOR := 30.0       # suelo de skill (subido de 20 al aplicar RECOLECCION_STAT_PESO)
const TALA_BASE_VENTANA := 0.14         # ancho de la ventana a dificultad 1 (bajado de 0.20: a stat baja era demasiado ancha)
const TALA_BASE_TEMPO := 0.75           # vueltas/seg a dificultad 1 (subido de 0.55: el barrido base era muy lento)
# TECHO del tempo: por el mismo motivo que en los otros dos (una ventana que cruza la banda
# tres veces por segundo no es dificil, es ilegible). Y ojo, que los aciertos ACELERAN encima.
const TALA_TEMPO_MAX := 1.2
const TALA_HACHAZOS_BASE := 4.0         # hachazos limpios necesarios a dificultad 1
const TALA_PIVOTE := 1.5
const TALA_SLOPE := 0.65
const TALA_RETO_MAX := 5.0              # tope FISICO (la Agilidad es fisica, como la Fuerza)

# PESCA (caña, RESISTENCIA). La cuarta profesion, y la unica que no se mide en aciertos: se mide en
# AGUANTE. No hay golpes que clavar ni ventanas que acertar; hay que mantener al pez dentro de tu
# tramo mientras el forcejea, y eso dura lo que dure. Por eso paga Resistencia y no Destreza: es la
# stat de sostener el pulso, y hasta ahora solo se entrenaba comiendo golpes en combate.
const PESCA_RESISTENCIA_FLOOR := 30.0   # suelo de skill, como en las otras tres
# Alto del TRAMO VERDE (el que arrastra el pez) a dificultad 1, en fraccion de la barra.
#
# DOS playtests, y el segundo corrigio al primero. Primero se bajo de 0.30 a 0.17 porque el pez de
# inicio no se podia fallar; con eso, un pez de exigencia 150 a Resistencia 150 (o sea CUMPLIENDO su
# requisito) se quedaba en un tramo del 12% de la barra y era incapturable. El error fue recortar el
# ANCHO y la SUBIDA de tension a la vez: son las dos palancas y se movieron en el mismo sentido.
#
# El reparto correcto es este: el ANCHO manda si algo es POSIBLE, y `sube` manda cuanto DURA. Lo que
# hacia trivial al pez de inicio era que se sacaba en 1.9 s, no que el tramo fuera comodo. Asi que el
# ancho vuelve a ser generoso (0.28) y la dureza se la queda `sube`, que se queda en 0.20.
#
# Calibrado para que al cumplir el requisito de un pez el tramo ronde el 0.20 de la barra:
# exigencia 150 con Resistencia 150 -> reto 1.43 -> tramo 0.196.
const PESCA_BASE_TRAMO := 0.28
# El MINIMO sube de 0.06 a 0.10: por debajo de un decimo de barra la linea no se puede pilotar (tiene
# inercia), asi que era un "imposible" disfrazado de dificil.
const PESCA_TRAMO_MIN := 0.10
const PESCA_TRAMO_MAX := 0.30
const PESCA_BASE_VEL := 0.42            # lo que recorre el pez por segundo a dificultad 1
const PESCA_VEL_MAX := 1.15             # techo: un pez que cruza la barra 3 veces/seg no es dificil, es ilegible
const PESCA_BASE_ERRATICO := 0.85       # cada cuanto cambia de idea a dificultad 1
const PESCA_ERRATICO_MAX := 2.4
# Ritmo de la barra de TENSION. Sube despacio y baja mas despacio todavia: la pelea tiene que durar
# lo bastante para que se note el pulso, pero un despiste no puede costarte el pez de golpe.
#
# SUBE: el knob de "cuanto dura la pelea". Fue 0.34 (un pez se sacaba en un parpadeo), luego 0.20
# (demasiado lento: la barra no avanzaba) y se queda en 0.30.
#
# El numero de abajo es el tiempo IDEAL, con la linea clavada dentro del tramo todo el rato, y en la
# practica se tarda bastante mas: para no perder terreno hay que estar dentro entre el 45% y el 60%
# del tiempo segun el reto, asi que la pelea real es facil que dure dos o tres veces eso. Por eso el
# ideal tiene que quedarse CORTO — si el ideal ya son 5 s, la pelea de verdad se hace eterna, que es
# justo lo que paso con 0.20.
const PESCA_SUBE_BASE := 0.30
# Y el SUELO sube de 0.09 a 0.14: contra un pez muy por encima de ti la barra iba tan despacio que
# la pelea no se perdia, se abandonaba.
const PESCA_SUBE_MIN := 0.14
# BAJA: lo que se DESTENSA con la linea fuera del tramo. Contra `sube`, estas dos deciden EL RATIO
# que de verdad manda: la fraccion de tiempo que hay que estar dentro solo para no perder terreno,
# que es `baja / (sube + baja)`.
#
# Bajado de 0.20/0.42 a 0.10/0.16 en dos pasos del mismo playtest. Con 0.24 de techo, un pez con el
# requisito CUMPLIDO exigia estar dentro el 53% del tiempo y uno duro el 63%: a esos niveles no
# estas siguiendo al pez, es que no puedes fallar ni una vez, y la pesca se volvia imposible aunque
# tuvieras la Resistencia que pedia.
#
# Ahora: requisito cumplido -> ~40% dentro; pez muy por encima de ti -> ~53%. La DIFICULTAD no se ha
# tocado y sigue donde debe estar —el tramo, lo rapido que se mueve el pez y lo erratico que es—,
# o sea en SEGUIRLO. Lo que cambia es que seguirlo bien ahora gana, que antes no.
const PESCA_BAJA_BASE := 0.10
const PESCA_BAJA_MAX := 0.16
const PESCA_PIVOTE := 1.5
const PESCA_SLOPE := 0.65
const PESCA_RETO_MAX := 5.0             # tope FISICO (la Resistencia es fisica)
# A UN TERCIO desde el 16/08/2026. Estaba a 2.25 (a la par que la mineria, mismo esfuerzo por nodo),
# pero medido contra el combate salia disparatado: en el tramo del log del playtest, DOS peces daban
# ~2,4 de Resistencia y 23 GOLPES ENCAJADOS daban ~0,5. Un pez valia once golpes, o sea que el tanque
# entrenaba mas echando el sedal que haciendo de tanque. Con 0.75 esos dos peces dan ~0,8 y el
# combate (ya con el daño sin mitigar) ~1,7: pelear pasa a rendir mas que pescar, que es lo suyo.
const GAIN_RESISTENCIA_PESCA := 0.75

# ============================================================
#  VOLUNTAD (08/10/2026): de donde sale su excelia. Las cuatro fuentes las eligio el usuario:
#   1) ENCAJAR DAÑO MAGICO. Sube la Resistencia como cualquier golpe Y ADEMAS la Voluntad: estas
#      recibiendo daño, asi que la Resistencia no puede subir menos que antes. (Se engancha en la
#      fase 3, cuando los slimes peguen magico: ganar_voluntad_golpe_magico.)
#   2) AGUANTAR ESTADOS: cada intento de un enemigo de meterte uno. Resistirlo enseña mas que
#      comertelo. Todos los estados valen lo mismo.
#   3) CADA TICK de daño en el tiempo (veneno, quemadura, sangrado...) que encajas.
#   4) LA OSCURIDAD: andar por la mazmorra con poca luz. Cuanto menos alumbra tu farolillo, mas; con
#      el corro al maximo, nada. Jugar sin farolillo es muy duro y esto es lo que te llevas.
# TODOS PROVISIONALES: se afinan con la tabla de antes/despues y el playtest.
# ============================================================
const GAIN_VOLUNTAD_GOLPE_MAGICO := 0.345   # = GAIN_RESISTENCIA_GOLPE: un golpe es un golpe
const GAIN_VOLUNTAD_BLOQUEO := 0.375        # = GAIN_RESISTENCIA_BLOQUEO (17/11): parar magia con el escudo entrena Voluntad
const GAIN_VOLUNTAD_ESTADO := 0.3           # por intento RESISTIDO
const VOLUNTAD_ESTADO_ENTRA := 0.5          # x si te entra (aguantarlo dentro enseña menos)
const GAIN_VOLUNTAD_DOT := 0.1              # por tick de daño en el tiempo (x el peso del tick)
const GAIN_VOLUNTAD_OSCURIDAD := 0.12       # por tramo andado a oscuras del todo (ver player._tick_oscuridad)

# Dificultad CRUDA del ultimo minijuego de extraccion (para la ganancia de Destreza). Es el mismo
# numero que _last_reco_reto en las otras tres profesiones: exigencia / (stat*peso + suelo).
#
# Antes se guardaban la ZONA y las PULSACIONES con que se abrio la pantalla y el reto se reconstruia
# de ahi. Eso era medir el aprendizaje con la REGLA DE LA PRESENTACION, y la presentacion esta
# topada por jugabilidad (la zona no pasa de 0.35 de la barra y las pulsaciones tienen minimo):
# en cuanto superabas al bicho, los dos topes se activaban y el reto se CONGELABA en 0.139 para
# siempre. Un cadaver de rata seguia enseñando lo mismo con Destreza 100 que con 2000, y ademas
# daba igual el tier: los topes borraban la diferencia. Ahora se mide la dificultad de verdad y
# baja hasta cero como las plantas, la mineria y la tala.
var _last_extraction_reto: float = 1.0
# MULTIJUGADOR: net_id del cuerpo que estoy extrayendo (0 = ninguno o partida en solitario). Hace
# falta para DEVOLVER el candado si la extraccion se auto-cancela: en ese caso el nodo del cadaver ya
# esta liberado y no se le puede preguntar su id (ver _on_extraction_finished).
var _extraccion_net_id: int = 0
# Cuanto multiplica el CUCHILLO el botin del cuerpo que estoy extrayendo (1.0 = nada). Se fija al
# abrir (start_extraction, que es donde se sabe la exigencia del cristal) y lo lee _tirar_drop.
var _extraccion_drop_mult: float = 1.0

# NOTA: las stats base de los enemigos ya NO son globales. Cada EnemyData declara las
# SUYAS (base_hp/base_attack/base_defense/base_speed), porque un goblin y un minotauro no
# son variantes del mismo bicho. El baremo del enemigo comun son los valores por defecto
# de EnemyData (28/3/3/4). El factor de piso (enemy_floor_stat_factor) las escala encima.

# LOS ARBOLES de habilidades y magias (22/11): montar la habilidad con sus nodos (sin class_name: ver mejoras.gd).
const Mejoras = preload("res://scripts/core/mejoras.gd")
const BasicoArbol = preload("res://scripts/core/basico_arbol.gd")
var _combat_scene: PackedScene = preload("res://scenes/ui/combat.tscn")
# Los DOS de arriba se cargan solo por sus medidas: son las que dicen cuanto sitio de la pantalla se
# queda el HUD de la pelea, y con eso se encuadra la camara del combate en el mapa (ver
# _rect_util_tactico). La escena de combate ya los arrastraba de todas formas.
var _combat_script: GDScript = preload("res://scripts/ui/combat.gd")
var _combat_montaje_script: GDScript = preload("res://scripts/ui/combat_montaje.gd")
var _extraction_script: GDScript = preload("res://scripts/ui/extraction.gd")
var _mining_script: GDScript = preload("res://scripts/ui/mining.gd")
var _harvest_script: GDScript = preload("res://scripts/ui/harvest.gd")
var _talado_script: GDScript = preload("res://scripts/ui/talado.gd")
var _fishing_script: GDScript = preload("res://scripts/ui/fishing.gd")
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

func es_arena() -> bool:
	return arena_activa


# ============================================================
#  COMBATE TACTICO EN EL MAPA (en obras)
#  La misma pelea de siempre -- mismo motor, mismo daño, misma red -- puesta en escena SOBRE el
#  mapa en vez de en dos filas de tarjetas, con una arena delimitada alrededor del encuentro.
#
#  En la arena de pruebas desde el principio; EN LA MAZMORRA desde el 03/10/2026, con la arena que
#  coge la forma del sitio (ArenaCalculo.forma_de_arena). Las banderas estan para poder apagarlo en
#  un commit si algo se tuerce.
# ============================================================
const TACTICO_EN_ARENA := true
const TACTICO_EN_MAZMORRA := true

func _tactico_aqui() -> bool:
	return TACTICO_EN_ARENA if es_arena() else TACTICO_EN_MAZMORRA


# ¿ESTA pelea se juega en el mapa? Si el trozo de suelo que hay alrededor no da ni para la arena mas
# pequeña (un piso roto), se abre la pantalla de siempre.
func combate_tactico(enemy_nodes: Array) -> bool:
	if not _tactico_aqui():
		return false
	return (_forma_de_arena(enemy_nodes)["rect"] as Rect2i).has_area()


# DONDE se pelearia: {"rect": Rect2i en CELDAS, "mascara": PackedByteArray} (ver
# ArenaCalculo.forma_de_arena; mascara vacia = el rectangulo entero). rect vacio = aqui no cabe.
# Lo calcula SIEMPRE esta maquina y, en multi, viaja al espejo: que cada uno lo recalcule por su
# cuenta es un desincronizado que solo se nota cuando alguien se atasca contra una pared invisible.
func _forma_de_arena(enemy_nodes: Array, con_log: bool = false, pe: PeleaViva = null) -> Dictionary:
	if pe == null:
		pe = pelea
	var nada: Dictionary = {"rect": Rect2i(), "mascara": PackedByteArray()}
	# EL SUELO Y LOS ALIADOS SON LOS DEL PISO DE LA PELEA (etapa 3): en la sala hay varios. Con uno, los de siempre.
	var ref: Node = null
	for n in enemy_nodes:
		if is_instance_valid(n):
			ref = n
			break
	var piso: Node = PisoVivo.primero_de(ref, &"dungeon_floor") if ref != null 		else get_tree().get_first_node_in_group("dungeon_floor")
	if piso == null or piso.get("gen") == null:
		return nada
	# LA SEMILLA: el centro de gravedad de los que empiezan la pelea, los suyos y los mios.
	var puntos: Array = []
	var quien: Array = []   # para el log: quien es cada punto (mismo orden que 'dentro')
	var enemigos: int = 0
	for n in enemy_nodes:
		if is_instance_valid(n) and n is Node2D:
			puntos.append((n as Node2D).global_position)
			quien.append("enemigo %s" % n.name)
			enemigos += 1
	# EL "JUGADOR" DE QUIEN EJECUTA UNA PELEA DE FICHAS NO CUENTA (08/10, log del playtest: casi todas las peleas del
	# piso 6 salian con "TROZOS SEPARADOS"). El Godot de pelea (entonces un trabajador) tenia su nodo "player", quieto donde nace el piso (la sala del
	# baul y la vuelta al pueblo), y se le añadia esa sala entera a la zona. Alli los que pelean son las fichas.
	var yo: Node = get_tree().get_first_node_in_group("player") if pe.puntos_arena_fichas.is_empty() else null
	if yo != null and yo is Node2D:
		puntos.append((yo as Node2D).global_position)
		quien.append("jugador")
	# LA SALA no tiene jugador ni grupo: los que pelean son los cuerpos de red de los
	# humanos que le mandan sus fichas (ver abrir_pelea_de_fichas), y cuentan como el grupo.
	for q in pe.puntos_arena_fichas:
		puntos.append(q)
		quien.append("ficha")
	if puntos.is_empty():
		return nada
	var deseado: Vector2i = ArenaCalculo.tam_deseado(enemigos)
	# LA PELEA ES DONDE PEGAS (05/10, playtest: "pego a un enemigo que esta arriba y se me abre en la sala de abajo"): se
	# ancla en el PRIMER enemigo de la pelea, que es al que se ha pegado (o el que ha embestido). El punto medio de todos
	# solo si ese no esta en suelo: con enemigos a los dos lados de un muro, el punto medio caia en la otra sala (o en la
	# roca, y "el suelo mas cercano" podia ser el de la sala de al lado).
	var semilla: Vector2 = ArenaCalculo.semilla_de(puntos)
	if not enemy_nodes.is_empty() and is_instance_valid(enemy_nodes[0]) and enemy_nodes[0] is Node2D:
		var ancla: Vector2 = (enemy_nodes[0] as Node2D).global_position
		if piso.gen.es_suelo(ArenaCalculo.celda_de_px(ancla)):
			semilla = ancla
	# Y QUE QUEPAN TODOS LOS QUE EMPIEZAN (ver ArenaCalculo.forma_de_arena): los de la pelea y los tuyos de al lado.
	var dentro: Array = puntos.duplicate()
	for a in (PisoVivo.nodos_de(ref, &"aliado") if ref != null else get_tree().get_nodes_in_group("aliado")):
		if not pe.puntos_arena_fichas.is_empty() and is_instance_valid(a) and a.is_in_group("player"):
			continue   # el "jugador" de quien ejecuta (ver arriba): tambien esta en "aliado"
		if is_instance_valid(a) and a is Node2D and (a as Node2D).global_position.distance_to(semilla) <= ALIADOS_EN_ZONA:
			# EL DE OTRO JUGADOR (su avatar o sus compañeros, con 'peer_id'), SOLO SI SE LE VE desde donde empieza
			# la pelea (11/10): ahora estar dentro de la zona le mete en la pelea, y el de la sala de al lado,
			# tras el muro, no puede acabar dentro por estar a menos de 320 px.
			if a.has_meta("peer_id") and not ArenaCalculo.linea_por_suelo(piso.gen, semilla, (a as Node2D).global_position):
				continue
			dentro.append((a as Node2D).global_position)
			quien.append("aliado %s" % a.name)
	# La sala se RECORTA a lo pedido, en la arena de pruebas y en la mazmorra (08/10: la sala entera llegaba a 27x18). Y
	# en las dos se estira hasta los que empiezan la pelea: en la arena no se hacia (su sala de 44x30 se habria metido
	# entera), y con la zona de 11x9 los tuyos se quedaban fuera, sin poder ser empujados ni apartados.
	var forma: Dictionary = ArenaCalculo.forma_de_arena(piso.gen, semilla, deseado, false, dentro)
	if con_log:
		_log_forma_arena(piso.gen, forma, dentro, quien)
	return forma


# EL LOG DE LA ZONA DE PELEA (07/10, playtest: a veces salen DOS cuadrados separados, uno en la sala de arriba sin
# pasillo entre medias). Una vez por pelea, en el godot.log: la traza de ArenaCalculo (de donde sale cada trozo,
# quien estaba FUERA y que se añadio por el), los trozos que han salido y el dibujo con quien esta donde.
# Buscar "[zona]" en el log; "TROZOS SEPARADOS" marca el caso malo.
func _log_forma_arena(gen: DungeonGenerator, forma: Dictionary, dentro: Array, quien: Array) -> void:
	var rect: Rect2i = forma["rect"]
	var mascara: PackedByteArray = forma["mascara"]
	var piezas: Array = ArenaCalculo.trozos(rect, mascara)
	print("[zona] ---- pelea en el piso %d: rect %s, %d celdas, %d trozo(s)%s" % [current_floor, rect,
			ArenaCalculo.celdas_de(rect, mascara), piezas.size(), "  <<< TROZOS SEPARADOS" if piezas.size() > 1 else ""])
	# EL DETALLE (la traza, quien es cada punto y el dibujo, ~40 lineas) SOLO EN EL CASO MALO (optimizacion 1E, 19/10/2026):
	# escribirlo en cada pelea eran 8-11 ms de los ~40 que cuesta abrirla. Lo que se buscaba son los trozos separados.
	if piezas.size() <= 1:
		return
	for k in dentro.size():
		print("[zona] punto %d = %s" % [k, quien[k] if k < quien.size() else "?"])
	for l in ArenaCalculo.traza:
		print("[zona] ", l)
	for k in piezas.size():
		print("[zona] trozo %d: %d celdas en %s" % [k, int(piezas[k]["celdas"]), piezas[k]["rect"]])
	if not rect.has_area():
		return
	# Letras: E enemigo, J jugador, A aliado, F ficha (si dos caen en la misma celda, la primera: el jugador tambien
	# esta en el grupo "aliado" y no se le tapa la J).
	var marcas: Dictionary = {}
	for k in dentro.size():
		var q: String = String(quien[k]) if k < quien.size() else "?"
		var c: Vector2i = ArenaCalculo.celda_de_px(dentro[k] as Vector2)
		if not marcas.has(c):
			marcas[c] = q.substr(0, 1).to_upper()
	print("[zona] dibujo: # roca  . suelo  o zona  E enemigo  J jugador  A aliado")
	for fila in ArenaCalculo.dibujo(gen, rect, mascara, marcas):
		print("[zona] ", fila)


# LA MISMA FOTO EN EL LADO DEL JUGADOR (07/10): la zona la calcula la sala (su log es el
# sala_*.log) con las posiciones que ELLA tiene de cada uno. Aqui se escribe la zona que llega y donde estan de
# verdad, en ESTA maquina, el jugador y los enemigos de alrededor: si no casa con el dibujo de la sala, la zona se
# calculo con posiciones viejas.
func _log_zona_recibida(rect: Rect2i, mascara: PackedByteArray) -> void:
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	var piezas: Array = ArenaCalculo.trozos(rect, mascara)
	print("[zona] ---- zona RECIBIDA en el piso %d: rect %s, %d celdas, %d trozo(s)%s" % [current_floor, rect,
			ArenaCalculo.celdas_de(rect, mascara), piezas.size(), "  <<< TROZOS SEPARADOS" if piezas.size() > 1 else ""])
	# EL DETALLE SOLO EN EL CASO MALO (etapa 5, 28/10), como en _log_forma_arena: escribirlo en cada pelea eran 6-8 ms
	# de los ~35 que cuesta abrir el espejo, y lo que se buscaba son los trozos separados.
	if piezas.size() <= 1:
		return
	for k in piezas.size():
		print("[zona] trozo %d: %d celdas en %s" % [k, int(piezas[k]["celdas"]), piezas[k]["rect"]])
	var marcas: Dictionary = {}
	var yo: Node = get_tree().get_first_node_in_group("player")
	if yo is Node2D:
		var c: Vector2i = ArenaCalculo.celda_de_px((yo as Node2D).global_position)
		marcas[c] = "J"
		print("[zona] yo (aqui): %s -> celda %s" % [(yo as Node2D).global_position, c])
	var zona_px: Rect2 = ArenaCalculo.rect_px(rect.grow(3))
	for e in get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e is Node2D and zona_px.has_point((e as Node2D).global_position):
			var c: Vector2i = ArenaCalculo.celda_de_px((e as Node2D).global_position)
			print("[zona] enemigo (aqui) %s: %s -> celda %s" % [e.name, (e as Node2D).global_position, c])
			if not marcas.has(c):
				marcas[c] = "E"
	if piso == null or piso.get("gen") == null:
		return
	print("[zona] dibujo: # roca  . suelo  o zona  E enemigo  J jugador")
	for fila in ArenaCalculo.dibujo(piso.gen, rect, mascara, marcas):
		print("[zona] ", fila)


# Hasta donde cuentan los tuyos como "los que empiezan la pelea" (ver _forma_de_arena): el grupo que va en fila detras.
const ALIADOS_EN_ZONA := 320.0


# Donde estan los que pelean en una pelea de FICHAS (la sala): lo pone abrir_pelea_de_fichas mientras abre.
var _puntos_arena_fichas: Array:
	get: return pelea.puntos_arena_fichas
	set(v): pelea.puntos_arena_fichas = v

# La arena viva de la pelea en curso, y lo que hay que devolver a su sitio al acabar.
var _arena_nodo: Node:
	get: return pelea.arena_nodo
	set(v): pelea.arena_nodo = v
var _camara_guardada := {}


# ¿Hay una pelea TACTICA en curso en esta maquina? Mientras la hay, los cuerpos de la pelea los mueve
# el turno (combat_tactico) y nadie mas: en MULTI el arbol no se pausa, y sin preguntar esto el
# rastro del grupo seguia arrastrando a los compañeros detras del lider cada vez que este andaba.
func pelea_tactica_en_curso(pe: PeleaViva = null) -> bool:
	if pe == null:
		pe = pelea
	return is_instance_valid(pe.arena_nodo)


# ============================================================
#  LAS PELEAS DE LOS DEMAS, VISTAS DESDE FUERA (multi, 11/10/2026, lo pidio el usuario)
#
#  1) AL IMPACTO: cuando a un compañero le pega un enemigo (o pega el), el que este cerca y a la vista se
#     queda QUIETO en ese mismo momento (impacto_ajeno). Cuando llega la zona de esa pelea: si le pilla
#     DENTRO, entra solo, con su grupo (Net.peleas.solicitar_unirse, el camino de unirse de siempre); si
#     no, se le suelta.
#  2) DESDE FUERA: la zona se pinta en su suelo (ArenaCombate.ajena) y la linea le FRENA. Al chocar se le
#     pregunta si entra: con Si entra por ahi; con No sigue frenado, y se le vuelve a preguntar si se
#     despega y vuelve a chocar.
#  Es una EXCEPCION a "a una pelea ajena se entra pulsando" (14/09), pedida por el: entrar sin querer
#  sigue sin pasar -- o te pilla dentro al empezar, o dices que si.
# ============================================================

# {anfitrion: {"rect": Rect2i, "mascara": PackedByteArray, "de": {emisor: true}, "nodo": ArenaCombate}}.
# 'anfitrion' es quien EJECUTA la pelea (a quien se le pide entrar) y 'de' los jugadores que la anuncian:
# se borra cuando ya no la anuncia ninguno. El nodo se monta cuando hay piso (puede llegar antes que el).
var _zonas_ajenas: Dictionary = {}
# El jugador cuyo IMPACTO me ha dejado quieto (0 = ninguno): su zona dira si entro o me suelto.
var _impacto_de: int = 0
# MI zona, para volver a anunciarla al que llegue a mi piso con la pelea ya empezada.
var _mi_zona: Dictionary:
	get: return pelea.zona
	set(v): pelea.zona = v
var _pregunta_pelea: Node = null
# LAS PELEAS EN LAS QUE YO ESTABA Y YA HAN ACABADO (12/10, playtest 11/10: "aun habiendo iniciado yo la pelea me sale
# luego el ¿quieres entrar? al terminarla"). Mi compañero sigue anunciando esa zona hasta que pulsa Continuar, y aqui
# se volvia a pintar como AJENA: me frenaba y me preguntaba si entraba en la pelea de la que acababa de salir.
# {anfitrion: {"rect": Rect2i, "hasta": msec}}: sus anuncios rezagados (la misma zona, o una que la pise) no cuentan.
var _zonas_acabadas: Dictionary = {}
# A que pelea he entrado SOLO por pillarme dentro su zona (0 = ninguna). Lo mira prueba_zona_ajena (sin red no hay union).
var _entrada_por_zona: int = 0
const ZONA_ACABADA_MS := 30000


func avisar_impacto(pos: Vector2) -> void:
	if Net.activo:
		Net.jugadores.avisar_impacto(pos)


func impacto_ajeno(emisor: int, pos: Vector2) -> void:
	if _active_layer != null or combate_activo() or Net.peleas.ocupado_en_pelea() or entrando_en_pelea():
		return
	Medidor.empezar("pelea_compa", "impacto_ajeno")
	var yo: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	if yo == null or piso == null or piso.get("gen") == null:
		return
	# La misma vara que estira la zona hasta los que empiezan la pelea (ver _forma_de_arena).
	if yo.global_position.distance_to(pos) > ALIADOS_EN_ZONA \
			or not ArenaCalculo.linea_por_suelo(piso.gen, yo.global_position, pos):
		return
	marcar_entrando_en_pelea()
	_impacto_de = emisor
	print("[zona ajena] el golpe de %d me deja quieto: espero su zona" % emisor)


func zona_ajena(emisor: int, anfitrion: int, rect: Rect2i, mascara: PackedByteArray) -> void:
	# 'anfitrion' es el ID DE LA PELEA desde la etapa 3 (todas las de la sala las ejecuta el mismo peer).
	if anfitrion == Net.peleas.mi_pelea() or not rect.has_area():
		return
	if _zona_ya_acabada(anfitrion, rect):
		return
	# Cada jugador esta en UNA pelea: si antes anunciaba otra, ya no.
	_quitar_de_zonas(emisor, anfitrion)
	var z: Dictionary = _zonas_ajenas.get(anfitrion, {})
	var nueva: bool = z.is_empty()
	if z.is_empty() or z["rect"] != rect or z["mascara"] != mascara:
		if not z.is_empty():
			_quitar_nodo_zona(z)
		z = {"rect": rect, "mascara": mascara, "de": z.get("de", {}), "nodo": null}
		_zonas_ajenas[anfitrion] = z
	(z["de"] as Dictionary)[emisor] = true
	_montar_zonas_ajenas()
	if _impacto_de != emisor:
		# ME PILLA DENTRO AUNQUE NO ME HAYA QUEDADO QUIETO (12/10, a mi hermano "a veces no le entraba directo, le
		# proponia entrar"): el aviso del impacto no siempre llega (lejos, sin linea de vista, o tarde por la red), y
		# entonces una zona que le caia ENCIMA solo se apuntaba y luego le frenaba y le preguntaba. La regla es "o te
		# pilla dentro al empezar, o dices que si": si la zona es NUEVA y estoy dentro, entro con mi grupo.
		if nueva and _active_layer == null and not combate_activo() and not entrando_en_pelea() \
				and not Net.peleas.ocupado_en_pelea():
			var yo2: Node2D = get_tree().get_first_node_in_group("player") as Node2D
			if yo2 != null and ArenaCalculo.en_forma(rect, mascara, ArenaCalculo.celda_de_px(yo2.global_position)):
				print("[zona ajena] la pelea de %d empieza conmigo dentro: entro con mi grupo" % anfitrion)
				_entrada_por_zona = anfitrion
				Net.peleas.solicitar_unirse(anfitrion)
		return
	_impacto_de = 0
	var yo: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	if yo != null and entrando_en_pelea() \
			and ArenaCalculo.en_forma(rect, mascara, ArenaCalculo.celda_de_px(yo.global_position)):
		print("[zona ajena] me pilla dentro de la pelea de %d: entro con mi grupo" % anfitrion)
		Net.peleas.solicitar_unirse(anfitrion)
	elif _active_layer == null:
		soltar_entrando_en_pelea()


func _zona_ya_acabada(anfitrion: int, rect: Rect2i) -> bool:
	var a: Dictionary = _zonas_acabadas.get(anfitrion, {})
	if a.is_empty():
		return false
	if Time.get_ticks_msec() >= int(a["hasta"]) or not (a["rect"] as Rect2i).intersects(rect):
		_zonas_acabadas.erase(anfitrion)   # ya es otra pelea de ese anfitrion
		return false
	return true


# Se cierra MI pantalla de pelea. Si la pelea ha ACABADO (no me he ido huyendo de una que sigue), su zona deja de
# ser algo a lo que entrar: fuera la que me anunciaba el compañero y sus anuncios rezagados (ver _zonas_acabadas).
func _olvidar_zona_de_mi_pelea(acabada: bool) -> void:
	if not acabada or _mi_zona.is_empty():
		return
	var a: int = int(_mi_zona.get("anfitrion", 0))
	if a == 0:
		return
	_zonas_acabadas[a] = {"rect": _mi_zona["rect"], "hasta": Time.get_ticks_msec() + ZONA_ACABADA_MS}
	if _zonas_ajenas.has(a):
		_quitar_nodo_zona(_zonas_ajenas[a])
		_zonas_ajenas.erase(a)


# ¿La pelea que tengo en pantalla ha acabado? (false si no hay, o si sigue: me estoy yendo huyendo)
# ¿Ese personaje mio ha salido huyendo de la pelea en pantalla? (el espejo lo sabe por las instantaneas de la sala)
func _huyo_en_pantalla(pj: PersonajeData) -> bool:
	if pj == null or _active_layer == null or _active_layer.get_child_count() == 0:
		return false
	if bool(_active_layer.get_child(0).get("_acabo_huyendo")):
		return true   # la pelea acabo porque os fuisteis: el ultimo en irse erais vosotros
	var huidos = _active_layer.get_child(0).get("_huidos")
	if not huidos is Dictionary:
		return false
	for c in huidos:
		if pj_mio_de(c) == pj:
			return true
	return false


func _pelea_en_pantalla_acabada() -> bool:
	if _active_layer == null or _active_layer.get_child_count() == 0:
		return false
	var c: Node = _active_layer.get_child(0)
	return c.has_method("acabada") and bool(c.acabada())


func zona_ajena_cerrada(emisor: int) -> void:
	_quitar_de_zonas(emisor, 0)
	if _impacto_de == emisor:
		_impacto_de = 0
		if _active_layer == null:
			soltar_entrando_en_pelea()


func _quitar_de_zonas(emisor: int, salvo: int) -> void:
	for a in _zonas_ajenas.keys():
		if a == salvo:
			continue
		var z: Dictionary = _zonas_ajenas[a]
		(z["de"] as Dictionary).erase(emisor)
		if (z["de"] as Dictionary).is_empty():
			_quitar_nodo_zona(z)
			_zonas_ajenas.erase(a)


func _quitar_nodo_zona(z: Dictionary) -> void:
	var n = z.get("nodo")   # SIN tipar: puede estar ya liberado (cambio de piso)
	if n != null and is_instance_valid(n):
		n.queue_free()
	z["nodo"] = null


# Al viajar: las zonas eran del piso de antes. Las del piso nuevo me las vuelven a anunciar al llegar
# (ver reanunciar_mi_zona, desde Net._cambiar_lugar).
func olvidar_zonas_ajenas() -> void:
	for a in _zonas_ajenas:
		_quitar_nodo_zona(_zonas_ajenas[a])
	_zonas_ajenas.clear()
	_zonas_acabadas.clear()
	_impacto_de = 0


# Cuelga del piso las zonas que aun no tengan nodo, y las esconde mientras peleo yo (ya tengo la mia).
func _montar_zonas_ajenas() -> void:
	if _zonas_ajenas.is_empty():
		return
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	var mia: bool = pelea_tactica_en_curso()
	for a in _zonas_ajenas:
		var z: Dictionary = _zonas_ajenas[a]
		var n = z.get("nodo")
		if n == null or not is_instance_valid(n):
			if piso == null:
				continue
			var arena: ArenaCombate = ArenaCombate.montar(piso, z["rect"], z["mascara"])
			if arena == null:
				continue
			arena.ajena = true
			arena.jugador_pregunta.connect(_preguntar_entrar.bind(int(a)))
			z["nodo"] = arena
			n = arena
		n.visible = not mia


# EL FRENO DE LA LINEA, cada paso del jugador (player._physics_process, despues de moverse): si el paso
# le ha metido en la zona de una pelea ajena, vuelve atras (o resbala a lo largo); y si toca el borde,
# la zona emite la pregunta.
func frenar_en_zonas_ajenas(cuerpo: Node2D, antes: Vector2) -> void:
	if _zonas_ajenas.is_empty() or cuerpo == null or _active_layer != null:
		return
	_montar_zonas_ajenas()
	for a in _zonas_ajenas:
		var n = _zonas_ajenas[a].get("nodo")
		if n == null or not is_instance_valid(n):
			continue
		cuerpo.global_position = (n as ArenaCombate).frenar(antes, cuerpo.global_position)
		(n as ArenaCombate).vigilar([cuerpo])


func hay_zona_ajena(anfitrion: int) -> bool:
	return _zonas_ajenas.has(anfitrion)


func _preguntar_entrar(_cuerpo: Node2D, anfitrion: int) -> void:
	if (_pregunta_pelea != null and is_instance_valid(_pregunta_pelea)) or _active_layer != null or hay_modal():
		return
	var quien: String = "un compañero"
	for e in (_zonas_ajenas.get(anfitrion, {}).get("de", {}) as Dictionary):
		quien = str(Net._peers.get(e, {}).get("nombre", quien))
		break
	_pregunta_pelea = preload("res://scripts/ui/pregunta_pelea.gd").new()
	_pregunta_pelea.preparar(quien, anfitrion)
	get_tree().root.add_child(_pregunta_pelea)


# Dijo que SI: quieto mientras le contestan y por el camino de unirse de siempre. Entra por donde esta (al
# borde): la pelea mete andando hasta dentro a los que empiezan fuera (combat_tactico._entrar_andando).
func entrar_en_pelea_ajena(anfitrion: int) -> void:
	if not _zonas_ajenas.has(anfitrion):
		return
	marcar_entrando_en_pelea()
	Net.peleas.solicitar_unirse(anfitrion)


# MI zona, a los de mi piso. 'anfitrion' = quien ejecuta mi pelea (la sala, cuyo
# espejo veo): es a quien le pediran entrar.
func anunciar_mi_zona(anfitrion: int, pe: PeleaViva = null) -> void:
	if pe == null:
		pe = pelea
	if not Net.activo or not pelea_tactica_en_curso(pe) or pe.capa == null or pe.capa.get_child_count() == 0:
		return
	var combat: Node = pe.capa.get_child(0)
	var rect: Rect2i = combat.get("arena_celdas")
	if not rect.has_area():
		return
	pe.zona = {"anfitrion": anfitrion, "rect": rect, "mascara": combat.get("arena_mascara")}
	Net.jugadores.anunciar_zona(anfitrion, rect, pe.zona["mascara"])


func reanunciar_mi_zona(pe: PeleaViva = null) -> void:
	if pe == null:
		pe = pelea
	if not pe.zona.is_empty() and pelea_tactica_en_curso(pe):
		Net.jugadores.anunciar_zona(int(pe.zona["anfitrion"]), pe.zona["rect"], pe.zona["mascara"])


# QUE CUERPO DEL MAPA LLEVA A ESTE PERSONAJE MIO: 0 = el lider (el jugador), k = el compañero k-1 en
# el orden de companeros(), que es el orden en que viajan las posiciones del sequito por la red.
# -1 = no va en el grupo. Es la "direccion" con la que los demas encuentran su cuerpo (ver
# cuerpo_de_red): los PersonajeData no viajan, y el doble de otra maquina es otro objeto.
func indice_de_cuerpo(pj: PersonajeData) -> int:
	if pj == null:
		return -1
	if pj == lider():
		return 0
	var i: int = companeros().find(pj)
	return i + 1 if i >= 0 else -1


# EL CUERPO del personaje 'k' del jugador 'peer', en ESTA maquina. Si el peer soy yo (o 0), es mi
# cuerpo de verdad; si es otro, su avatar o el cuerpo de su compañero que me pinta la red. null si
# aqui no existe (esta en otro piso, o todavia no ha llegado su primer paquete).
func cuerpo_de_red(peer: int, k: int) -> Node2D:
	if k < 0:
		return null
	var yo_id: int = Net.multiplayer.get_unique_id() \
		if Net.activo and Net.multiplayer.multiplayer_peer != null else 0
	if peer == 0 or peer == yo_id:
		if k == 0:
			return get_tree().get_first_node_in_group("player") as Node2D
		var comps: Array[PersonajeData] = companeros()
		return cuerpo_de(comps[k - 1]) if k - 1 < comps.size() else null
	var n = Net._avatares.get(peer) if k == 0 else null   # SIN tipar: puede estar liberado
	if k > 0:
		var lista: Array = Net._avatares_comp.get(peer, [])
		n = lista[k - 1] if k - 1 < lista.size() else null
	return n as Node2D if n != null and is_instance_valid(n) else null
# EL AIRE alrededor de la arena al encuadrarla, en pixeles de MUNDO. UNA CELDA, y no mas.
#
# ERA 160 -- cinco celdas por lado -- y ES LO QUE DEJABA EL TABLERO PEQUEÑO EN MEDIO DE LA PANTALLA.
# Medido en la pelea tipica, de ocho combatientes: la arena pide 17x15 celdas = 544x480 px, y con
# 160 de aire el zoom sale 0.967, o sea que ocupa el 77% x 75% del hueco libre. Con 32 sube a 1.19 y
# ocupa el 94% x 92%, que es llenarlo.
#
# El aire va en pixeles de mundo y la arena tambien, asi que cuanto MAS PEQUEÑA es la pelea mas le
# pesa: en una arena minima, 160 de aire era mas ancho que media arena.
const AIRE_ARENA := 32.0
# Hasta donde se puede acercar y alejar el encuadre. El MINIMO es para que los sprites no acaben
# siendo hormigas en una pelea multitudinaria. El MAXIMO solo lo tocan las arenas pequeñas: estaba
# en 1.8 y ahi frenaba de verdad (una arena minima pide 2.67), pero en una pelea normal el zoom no
# llega ni a 1.2 -- subirlo NO era lo que hacia falta para llenar el hueco. Eso era el aire.
const ZOOM_ARENA_MIN := 0.75
const ZOOM_ARENA_MAX := 3.0


# LA CAMARA EN LA PELEA (24/09/2026, lo pidio el jefe): SIGUE A TU PERSONAJE con el zoom de siempre, como
# explorando. La fija que encuadraba la arena entera se veia "muy lejos". Se queda detras de este
# interruptor por si se quiere volver a ella.
const CAMARA_FIJA_EN_PELEA := false

# Cuelga la arena del piso y coloca la camara (ver CAMARA_FIJA_EN_PELEA).
func _montar_arena_tactica(rect_celdas: Rect2i, mascara: PackedByteArray = PackedByteArray(), pe: PeleaViva = null) -> void:
	if pe == null:
		pe = pelea
	var piso: Node = pe.suelo()
	if piso == null:
		return
	pe.arena_nodo = ArenaCombate.montar(piso, rect_celdas, mascara)
	if pe.arena_nodo != null:
		# La arena tiene que seguir viva y pintando con el arbol en pausa, igual que la pantalla.
		pe.arena_nodo.process_mode = Node.PROCESS_MODE_ALWAYS
	if Net.soy_sala:
		return   # en la sala no hay mesa que despejar, ni zonas ajenas, ni camara
	_montar_zonas_ajenas()   # las de los demas se esconden mientras peleo

	# Y SE DESPEJA LA MESA: mientras peleas en el mapa, lo unico que se mira es el tablero.
	_despejar_para_tactico(true)

	var yo: Node = get_tree().get_first_node_in_group("player")
	if yo == null:
		return
	var cam: Camera2D = yo.get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		return
	# NO se reparenta la camara: con el suavizado a 8.0 puesto, cambiarla de padre a media pelea da
	# un latigazo. Se la hace TOP LEVEL, que la suelta de la transformada del jugador sin sacarla de
	# su sitio en el arbol: asi se queda clavada sobre la arena aunque el jugador ANDE en su turno
	# (con el offset de antes, la camara se iba detras de el). Se deshace al acabar.
	_camara_guardada = {
		"cam": cam, "pos": cam.position, "zoom": cam.zoom,
		"suave": cam.position_smoothing_enabled, "top": cam.top_level, "offset": cam.offset,
		"proc": cam.process_mode,
	}
	if not CAMARA_FIJA_EN_PELEA:
		# Te sigue, pero con TU PERSONAJE en el centro del hueco libre y no de la pantalla: sin esto
		# quedabas debajo de la barra de acciones y del registro. El desvio va en pixeles de pantalla
		# y se divide por el zoom porque el offset de la camara es de mundo.
		var util_s: Rect2 = _rect_util_tactico()
		var v_s: Vector2 = get_viewport().get_visible_rect().size
		cam.offset = (v_s * 0.5 - util_s.get_center()) / maxf(cam.zoom.x, 0.01)
		# SUELTA del jugador (top_level): no sigue a tu personaje sino AL QUE TIENE EL TURNO, que puede ser
		# un compañero o un enemigo (ver camara_tactica_sigue). Empieza donde estaba.
		var donde: Vector2 = cam.global_position
		cam.top_level = true
		cam.global_position = donde
		# La pelea PAUSA el arbol, y una camara pausada no sigue a nadie (su suavizado corre en su proceso).
		cam.process_mode = Node.PROCESS_MODE_ALWAYS
		return
	var r: Rect2 = ArenaCalculo.rect_px(rect_celdas)
	# EL HUECO LIBRE, no la pantalla entera. La pantalla mide 1280, pero de esos el HUD se queda casi
	# 600 fijos: la barra de acciones y el registro por la derecha, la linea de turnos por la
	# izquierda, la fila del grupo por arriba. Encuadrando contra la pantalla, la arena salia centrada
	# DEBAJO de los paneles -- medio tablero tapado y una banda muerta abajo.
	var util: Rect2 = _rect_util_tactico()
	# El zoom que hace que quepa la arena entera EN ESE HUECO, con un poco de aire y sin pasarse de
	# lejos: los sprites no pueden acabar siendo hormigas.
	var z: float = minf(util.size.x / (r.size.x + AIRE_ARENA), util.size.y / (r.size.y + AIRE_ARENA))
	z = clampf(z, ZOOM_ARENA_MIN, ZOOM_ARENA_MAX)
	cam.zoom = Vector2.ONE * z
	# Y el centro, al centro DEL HUECO. El desvio se mide en pixeles de pantalla y se divide por el
	# zoom porque la camara se coloca en pixeles de MUNDO: con el zoom a 1.5, moverla 300 px de
	# pantalla son 200 de mundo.
	var v: Vector2 = get_viewport().get_visible_rect().size
	var desvio: Vector2 = (v * 0.5 - util.get_center()) / z
	cam.top_level = true
	cam.global_position = r.get_center() + desvio
	cam.position_smoothing_enabled = false
	cam.reset_smoothing()


# LA CAMARA VA CON EL QUE TIENE EL TURNO (24/09, lo pidio el jefe: "tenia que estar sobre este y seguirle
# a el"). Lo llama CombatTactico cada fotograma con el cuerpo que anda; el suavizado de la camara hace el
# viaje de uno a otro al cambiar de turno.
# ¿La camara ya enseña 'p' (casi en el centro del hueco libre)? La pelea espera a que llegue antes de un golpe (ver
# CombatTactico._tras_camara). Sin camara o con la camara fija, si.
# LA CAMARA GUARDADA, o null si ya no existe (28/10): 'as Camera2D' sobre una camara liberada (cambio de escena a mitad
# de pelea) no da null, lanza "Trying to cast a freed object" en cada fotograma (camara_tactica_sigue va en el tick).
func _cam_guardada() -> Camera2D:
	var cam = _camara_guardada.get("cam")
	return cam as Camera2D if is_instance_valid(cam) else null


func camara_tactica_cerca(p: Vector2, umbral: float = 40.0) -> bool:
	if CAMARA_FIJA_EN_PELEA:
		return true
	var cam: Camera2D = _cam_guardada()
	if not is_instance_valid(cam) or not cam.top_level:
		return true
	return cam.get_screen_center_position().distance_to(p + cam.offset) <= umbral


func camara_tactica_sigue(p: Vector2) -> void:
	if CAMARA_FIJA_EN_PELEA:
		return
	var cam: Camera2D = _cam_guardada()
	if is_instance_valid(cam) and cam.top_level:
		cam.global_position = p


# QUITA DE EN MEDIO LO QUE NO PINTA NADA EN UNA PELEA, y lo devuelve al acabar.
#
# En el combate de siempre esto no hacia falta: la pantalla es opaca y los tapa todos. En el mapa no
# hay pantalla que tape, asi que la botonera del HUD, las ayudas de tecla y los tres paneles de dev
# se quedaban encima del tablero -- y ninguno de ellos se puede ni tocar mientras peleas, porque el
# combate esta en la capa 100 y se come los clics.
#
# LAS BARRAS DEL GRUPO NO SE VAN: cuelgan del JUGADOR y no del HUD (ver player._barras_layer), que
# es justo lo que permite apagar el HUD entero de un golpe sin llevarselas por delante. Ahi es donde
# se leen las vidas de los tuyos mientras peleas.
#
# Se apunta QUE estaba visible, y no se enciende todo al volver: un panel de dev que tenias cerrado
# tiene que seguir cerrado al acabar la pelea.
var _despejado: Array = []

func _despejar_para_tactico(despejar: bool) -> void:
	if despejar:
		# Por si una pelea anterior no llego a devolverlos (cambio de escena a media pelea): primero
		# se devuelve lo que quedara apuntado, y asi la lista nunca guarda dos peleas a la vez.
		_despejar_para_tactico(false)
		var nodos: Array = get_tree().get_nodes_in_group("hud") \
			+ get_tree().get_nodes_in_group("panel_dev")
		for n in nodos:
			if n is CanvasLayer and (n as CanvasLayer).visible:
				_despejado.append(n)
				(n as CanvasLayer).visible = false
		_refila_barras()
		return
	for n in _despejado:
		if is_instance_valid(n) and n is CanvasLayer:
			(n as CanvasLayer).visible = true
	_despejado.clear()
	_refila_barras()


# La fila de barras deja sitio a la columna del registro mientras dura la pelea tactica (player.escala_fila).
func _refila_barras() -> void:
	var yo: Node = get_tree().get_first_node_in_group("player")
	if yo != null and yo.has_method("_ajustar_escala_fila"):
		yo._ajustar_escala_fila()


# EL HUECO QUE LE QUEDA A LA PELEA: la pantalla menos lo que tapa el HUD. En pixeles de PANTALLA.
#
# Los numeros no se escriben aqui: se leen de quien los pone, que es el montaje del combate
# (combat_montaje) y la fila del grupo (player). Copiarlos seria firmar que el dia que alguien
# ensanche la barra de acciones, la camara siga encuadrando contra el ancho viejo.
func _rect_util_tactico() -> Rect2:
	var v: Vector2 = get_viewport().get_visible_rect().size
	# Derecha: el registro y la barra de acciones comparten columna (ver combat_montaje._montar_log y
	# _crear_acciones). Izquierda: la linea de turnos.
	var der: float = _combat_montaje_script.ANCHO_COL_DER \
		+ _combat_script.MARGEN_UI * 2.0 + Tactil.borde.x
	var izq: float = _combat_montaje_script.ANCHO_TIMELINE \
		+ _combat_script.MARGEN_UI + Tactil.borde.x
	# Arriba: la fila del grupo, que se ENCOGE sola cuando no cabe, asi que su alto hay que
	# preguntarlo, no suponerlo (ver player.escala_fila).
	var arriba: float = Tactil.borde.y
	# Se lee igual que lo lee hud.recolocar() para bajar la caja de teclas: alto por escala.
	var yo: Node = get_tree().get_first_node_in_group("player")
	if yo != null and yo.has_method("escala_fila"):
		arriba += float(yo.ALTO_BLOQUE) * float(yo.escala_fila()) + _combat_script.MARGEN_UI
	# Abajo no se descuenta nada: ahi ya no hay HUD.
	return Rect2(izq, arriba, maxf(v.x - izq - der, 100.0), maxf(v.y - arriba - Tactil.borde.y, 100.0))


# Deshace lo anterior. Se llama SIEMPRE que se cierra una pelea, sea como sea que acabe: si la
# camara se quedara con el encuadre de la arena, seguirias jugando la mazmorra desde lejos.
func _desmontar_arena_tactica(acabada: bool = false, pe: PeleaViva = null) -> void:
	if pe == null:
		pe = pelea
	if is_instance_valid(pe.arena_nodo):
		pe.arena_nodo.queue_free()
	pe.arena_nodo = null
	if Net.soy_sala:
		pe.zona = {}
		return
	_olvidar_zona_de_mi_pelea(acabada)
	pe.zona = {}
	_montar_zonas_ajenas()   # y vuelven a verse (si me he ido de una que sigue, la veo desde fuera)
	_despejar_para_tactico(false)
	var cam: Camera2D = _cam_guardada()
	if is_instance_valid(cam):
		# Primero vuelve a colgar del jugador, y DESPUES se le devuelve su sitio: la posicion guardada
		# es relativa a el, y con top_level puesto se leeria como coordenada de mundo.
		cam.top_level = bool(_camara_guardada.get("top", false))
		cam.position = _camara_guardada.get("pos", Vector2.ZERO)
		cam.zoom = _camara_guardada.get("zoom", Vector2.ONE)
		cam.offset = _camara_guardada.get("offset", Vector2.ZERO)
		cam.process_mode = int(_camara_guardada.get("proc", Node.PROCESS_MODE_INHERIT))
		cam.position_smoothing_enabled = bool(_camara_guardada.get("suave", true))
		cam.reset_smoothing()
	_camara_guardada = {}

# El UNICO sitio que traduce "voy al piso N" a current_floor (y enciende o apaga la arena).
func fijar_piso(p: int) -> void:
	# LA FOTO DE LA ARENA se saca AL LLEGAR (23/10), no al pedirla: en multi la sala puede no dar el viaje (te pilla una
	# pelea justo entonces) y la foto puesta te habria quitado al salir lo ganado en esa pelea.
	if p == PISO_ARENA and not Net.soy_sala:
		entrar_en_arena()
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

# Tiempo de JUEGO que tarda un nodo de recoleccion picado en reaparecer (~5 min). Vive AQUI y no
# en DungeonFloor porque el mapa (tecla M) tambien lo necesita, y el mapa se abre en el PUEBLO,
# donde no hay piso vivo del que leerlo. PROVISIONAL -> Excel.
const RESPAWN_SEGUNDOS := 300.0

# La DESPENSA (sal y silvestres) tarda el DOBLE. Es el freno de la comida: son pocos por piso
# (1-2 y 2-3) y encima lentos, asi que llenar la despensa es bajar, no plantarse en un pasillo a
# dar vueltas. PROVISIONAL -> Excel, junto con el de arriba.
#
# COMO se aplica, que no es obvio: la cuenta atras se comprueba en CUATRO sitios que solo tienen la
# celda a mano y no saben de que tipo es el nodo (dungeon_floor al construir y al barrer, Net en el
# barrido del host, y el contador del mapa). En vez de cambiar la forma del sello —que viaja por RPC,
# vive en el save y lo lee el plano—, se DESPLAZA el sello: al agotar un nodo lento se guarda
# 'tiempo_mazmorra + RESPAWN_RETRASO_DESPENSA', y todas esas restas contra RESPAWN_SEGUNDOS dan
# entonces los 10 minutos sin tocar ni una. El precio es que el valor guardado ya NO es literalmente
# "cuando lo picaste": es "cuando lo habrias picado si fuera una veta normal".
const RESPAWN_LENTO_SEGUNDOS := 600.0
const RESPAWN_RETRASO_DESPENSA := RESPAWN_LENTO_SEGUNDOS - RESPAWN_SEGUNDOS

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
const ALBOROTO_COMBATE := 25.0      # terminar un combate
const ALBOROTO_KILL := 5.0          # por cada bicho abatido
const ALBOROTO_RECOLECTAR := 12.0   # picar / talar / recolectar (al cerrar el minijuego)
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


# COOLDOWNS de habilidades que VIAJAN entre combates (KAN-57 rebalance): un nuke usado en una
# pelea sigue en cooldown en la siguiente, no se resetea al empezar cada combate. { AbilityData:
# turnos_restantes }. Baja 1 por cada combate que EMPIEZAS (ademas de por turno dentro). Se pone
# a cero en partida nueva; es estado de runtime, no va al save (los CD son cortos y efimeros).
# Es POR PERSONA ({PersonajeData: {AbilityData: turnos}}): cada uno gasta sus propias habilidades,
# y un nuke que soltó la guerrera no puede dejar en cooldown el de la maga.
var ability_cooldowns_persist: Dictionary = {}
# Los Combatant del GRUPO en el combate en curso, y la ficha de cada uno, en el MISMO orden en que
# se le pasaron a la pantalla de combate. Sirven para dos cosas: leer sus cooldowns al salir y
# traducir Combatant -> PersonajeData mientras se pelea (excelia y desgaste de cada uno).
var _active_player_cs: Array:
	get: return pelea.aliados_cs
	set(v): pelea.aliados_cs = v
var _active_player_pjs: Array:
	get: return pelea.aliados_pjs
	set(v): pelea.aliados_pjs = v


# De quien es este combatiente. null si no es de los tuyos (un enemigo) o si el combate se abrio
# suelto para probar (F6), que no tiene fichas detras.
#
# EN UN ESPEJO no hay _active_player_cs (los personajes de verdad los lleva la maquina que ejecuta
# la pelea), asi que la busqueda de arriba siempre fallaba y TODO lo que depende de la ficha se
# degradaba: el color, el material y sobre todo el muñeco, que no se pintaba en absoluto. Por eso el
# que se unia a una pelea veia cuadrados de color en vez de a sus compañeros. La ficha de escaparate
# la trae el roster y vale para pintar (aspecto + equipo); NO para nada de simulacion, que alli no
# se tira ni un dado.
func pj_de_combatant(c) -> PersonajeData:
	var pe: PeleaViva = PeleaViva.de_combatiente(c)   # su pelea, sea cual sea (etapa 3)
	var i: int = pe.aliados_cs.find(c) if pe != null else -1
	if i >= 0 and i < pe.aliados_pjs.size():
		return pe.aliados_pjs[i]
	if c != null and c is Combatant and c.pj_escaparate is PersonajeData:
		return c.pj_escaparate
	return null


# El inverso: que combatiente de la pelea corresponde a esa ficha. Lo usa el multijugador para
# saber cual de los que pelean es el personaje de otro humano (y pedirle a EL sus acciones).
func combatant_de_pj(pj: PersonajeData) -> Combatant:
	var pe: PeleaViva = PeleaViva.de_ficha(pj)
	var i: int = pe.aliados_pjs.find(pj) if pe != null else -1
	return pe.aliados_cs[i] if i >= 0 and i < pe.aliados_cs.size() else null


# Vuelca en la FICHA lo que su combatiente lleva vivido: vida, maná y aguante. Durante la pelea eso
# vive en el Combatant y solo baja a la ficha AL CERRAR (_on_combat_finished); pero un humano que
# HUYE se lleva las suyas a mitad, y sin esto se le devolverian con las que entro. Mismas reglas
# que el cierre: el que cae se levanta con 1 (queda KO, no muerto).
func volcar_desgaste_en_ficha(pj: PersonajeData) -> void:
	var c: Combatant = combatant_de_pj(pj)
	if c == null:
		return
	c.deshacer_escalados_hp()   # con la Guardia de carne puesta, su vida esta al doble
	pj.current_hp = maxf(1.0, c.current_hp)
	if c.max_mp > 0.0:
		pj.current_mp = c.current_mp
	if c.max_energy > 0.0:
		pj.stamina = c.current_energy
	guardar_imbue_en_ficha(c, pj)
	guardar_estados_en_ficha(c, pj)
	# Y la POCION que le quedara goteando, igual que al pulsar Continuar (combat._on_continue_pressed). Quien
	# sale por aqui (huye, o cierra su espejo antes que quien ejecuta la pelea -en la de la sala,
	# siempre-) no pasa por aquel, y la cura a medias se perdia. Los estados de curacion no se guardan
	# arriba (StatusEffects.estados_que_salen), asi que no cuenta dos veces.
	if c.is_alive():
		arrastrar_regen(c.regen_pendiente(), pj, c.regen_turnos_pendientes())
		arrastrar_regen_mana(c.regen_mana_pendiente(), pj, c.regen_mana_turnos_pendientes())


# La IMBUICION que quede al salir de la pelea se queda en la ficha: dura ENTRE combates. Se llama
# desde los dos caminos de salida -- el cierre normal (_on_combat_finished) y la huida individual
# (volcar_desgaste_en_ficha) -- porque si solo estuviera en uno, escapar te la borraria.
# IMBUIR A ALGUIEN DESDE EL MAPA (fuera de combate). Devuelve el elemento que se le ha puesto.
#
# Las cargas viven en el Combatant, que es de la pelea, pero la imbuicion PERSISTE entre combates por
# diseño (ver guardar_imbue_en_ficha) y la ficha tiene su hueco. Asi que se monta un Combatant de usar
# y tirar que sabe aplicarla y de ahi a la ficha: sin una segunda implementacion que se desincronice
# con la de combat._aplicar_imbuicion, que es la que manda.
#
# Vive aqui y no en el player porque la usan DOS maquinas: la del que la lanza a los suyos, y en multi
# la del dueño del personaje cuando se la pone otro jugador (ver Net.jugadores._apoyarte).
func imbuir_desde_mapa(spell: SpellData, pj: PersonajeData, lanzador: String) -> int:
	var cuerpo: bool = spell.imbue_tipo == 2
	# UNA sola pregunta por el elemento, como en combat._aplicar_imbuicion: los que van al azar dan
	# uno distinto cada vez que se les pregunta, y el aviso tiene que decir el que se ha puesto.
	var elem_id: int = spell.elemento_imbuido()
	var c := Combatant.new(pj.nombre, 1, Abilities.new(), 1.0, 0.0, 0.0, 0.0)
	c.aplicar_imbue(elem_id, spell.imbue_pct, spell.imbue_usos, cuerpo,
		spell.imbue_estado, spell.imbue_prob, spell.imbue_intensidad,
		0.0, false, spell.imbue_spd_mult, spell.imbue_prisma)
	guardar_imbue_en_ficha(c, pj)
	print("[imbuicion] %s imbuye %s de %s a %s desde el mapa: +%d%% durante %d cargas" % [
		lanzador, ("el CUERPO" if cuerpo else "el ARMA"), Elementos.nombre(elem_id), pj.nombre,
		roundi(spell.imbue_pct * 100.0), spell.imbue_usos])
	# Y que se le vea el rastro a los demas: la imbuicion tiene su propio canal de red, y sin esto en
	# la pantalla del compañero seguiria sin teñir hasta el siguiente combate.
	Net.jugadores.anunciar_imbue()
	return elem_id


# APOYO DESDE EL MAPA a UN personaje: imbuir, curar o poner un buff. Devuelve lo que le ha hecho, en
# corto ("" = nada, p.ej. porque estaba KO). Como imbuir_desde_mapa, la usan las dos maquinas: la del
# que la lanza a los suyos y la del dueño del personaje cuando se la echa otro jugador.
#
# 'cura_magica' es la parte de la cura que sale del PODER DEL QUE LANZA (StatsMath.resolve_heal): se
# calcula en su maquina, que es donde estan su Magia y su baston, y viaja ya hecha.
#
# La cura y el buff pasan por un Combatant montado con la fabrica de siempre y vuelven a la ficha: asi
# la Herida profunda sigue recortando la cura (Combatant.heal) y el buff queda en pj.estados, que es
# donde lo recoge la siguiente pelea. Sin una segunda implementacion.
#
# 'entre' = a cuantos se reparte la cura (la de grupo divide entre todos los que alcanza el area). La vida
# NO entra de golpe: sube lo que dura la espiral (CuraEnCurso), sobre el cuerpo de ese personaje.
func apoyo_desde_mapa(spell: SpellData, pj: PersonajeData, lanzador: String, cura_magica: float,
		entre: int = 1) -> String:
	if spell == null or pj == null:
		return ""
	if spell.es_imbuicion():
		if int(spell.imbue_tipo) == 1 and pj.equipped_main == null:
			return ""   # a manos vacias no hay acero que teñir
		var elem: int = imbuir_desde_mapa(spell, pj, lanzador)
		return "%s de %s" % [spell.imbue_texto(), Elementos.nombre(elem)]
	if player_hp(pj) <= 0.0:
		return ""
	var c: Combatant = crear_player_combatant(pj)
	var partes: PackedStringArray = []
	if spell.tipo == SpellData.TipoEfecto.CURACION:
		var antes: float = c.current_hp
		var pedida: float = spell.cura_de(c.max_hp, cura_magica, entre) * c.status_heal_recv_mult()
		c.heal(spell.cura_de(c.max_hp, cura_magica, entre))
		var real: float = c.current_hp - antes
		# Sin cuerpo en el mundo (en un menu, sin escena de mapa) entra de golpe, como antes.
		if CuraEnCurso.lanzar(cuerpo_de(pj), pj, real, pedida) == null:
			pj.current_hp = c.current_hp
		partes.append("+%.0f de vida" % pedida)
	var con_estado := false
	for a in spell.efectos:
		if a == null or a.estado < 0 or a.en_objetivo:
			continue
		if c.es_inmune(a.estado):
			continue
		c.apply_status(a.estado, a.turns, a.magnitud, 1, false, a.cap)
		partes.append(str(StatusEffects.def(a.estado).get("nombre", "?")))
		con_estado = true
	if con_estado:
		guardar_estados_en_ficha(c, pj)
	print("[apoyo] %s echa %s a %s desde el mapa: %s" % [lanzador, spell.nombre, pj.nombre, ", ".join(partes)])
	return ", ".join(partes)


# EL CUERPO DEL MUNDO de uno de mis personajes: el jugador si va en cabeza, o su hueco en el sequito.
# null si no hay mapa (menus, pantalla de carga) o no va en el grupo.
func cuerpo_de(pj: PersonajeData) -> Node2D:
	var yo: Node = get_tree().get_first_node_in_group("player")
	if yo == null or not yo.has_method("cuerpo_de"):
		return null
	return yo.cuerpo_de(pj)


# La parte de la cura que pone EL QUE LANZA (su Magia y su baston). 0 si el hechizo no cura.
func cura_magica_de(spell: SpellData, lanzador: PersonajeData) -> float:
	if spell == null or spell.tipo != SpellData.TipoEfecto.CURACION:
		return 0.0
	return StatsMath.resolve_heal(crear_player_combatant(lanzador), spell)


func guardar_imbue_en_ficha(c: Combatant, pj: PersonajeData) -> void:
	if c == null or pj == null:
		return
	# "No lleva nada" = ni bonus elemental ni estado. Preguntar SOLO por el elemento dejaba fuera
	# las imbuiciones que no son elementales (el veneno que pone la daga tiene elemento NINGUNO y
	# solo mete estado): se guardaban como vacias y se perdian al cambiar de combate.
	if c.imbue_usos <= 0 or (c.imbue_elemento == Elementos.Elemento.NINGUNO and c.imbue_estado < 0):
		pj.imbue = {}
		return
	pj.imbue = {"elem": c.imbue_elemento, "pct": c.imbue_pct, "usos": c.imbue_usos,
		"cuerpo": c.imbue_cuerpo, "estado": c.imbue_estado, "prob": c.imbue_prob,
		"intensidad": c.elemento_intensidad,
		"prob_doble": c.imbue_prob_doble, "destreza": c.imbue_por_destreza,
		# La VELOCIDAD viaja con lo demas: si no, el manto mitico duraria 25 ataques pero solo
		# ligerearia en el combate donde se lanzo, y al siguiente volveria mudo sin decir por que.
		"spd": c.imbue_spd_mult, "prisma": c.imbue_prisma,
		# El TOPE de acumulaciones: si no viajara, el veneno de la daga volveria sin tope a la pelea siguiente.
		"tope": c.imbue_tope, "reparto": c.imbue_reparto,
		"extra": c.imbue_extra_estado, "extra_prob": c.imbue_extra_prob}


# Y la vuelta: se la devuelve al Combatant recien creado. Va por aplicar_imbue y no asignando los
# campos a mano porque es quien fija 'elemento'/'elemento_intensidad' cuando es de CUERPO -- sin
# eso volveria el bonus de daño pero NO las resistencias ni las inmunidades, que es medio manto.
# La cola de POCION del mapa se convierte en Regeneracion dentro del combate (repartida en turnos)
# y se consume el pendiente. Simetrico a arrastrar_regen, que la lleva de vuelta al mapa.
# CADA UNO arrastra la suya: la poción se la bebio una persona, no el grupo.
#
# Vive aparte y NO dentro de _abrir_pelea porque hay DOS caminos de entrada a una pelea, y tenerlo
# escrito solo en uno es lo que hacia que al que se UNE a mitad se le malgastara la poción: entraba
# sin la Regeneración, y su cola seguia goteando al vacio en su propia maquina.
func cola_pocion_a_estado(pj: PersonajeData, c: Combatant) -> void:
	if pj == null or c == null:
		return
	if pj.heal_left > 0.0:
		var t: int = _turnos_de_cola(pj.heal_turnos)
		c.apply_status(StatusEffects.Id.REGENERACION, t, pj.heal_left / float(t))
		print("[objeto] %s entra con %.1f de cura pendiente: %.1f/turno x %d turnos" % [
			pj.nombre, pj.heal_left, pj.heal_left / float(t), t])
		pj.heal_left = 0.0
		pj.heal_rate = 0.0
		pj.heal_turnos = 0.0
	if pj.mana_heal_left > 0.0:
		var tm: int = _turnos_de_cola(pj.mana_heal_turnos)
		c.apply_status(StatusEffects.Id.REGEN_MANA, tm, pj.mana_heal_left / float(tm))
		print("[objeto] %s entra con %.1f de maná pendiente: %.1f/turno x %d turnos" % [
			pj.nombre, pj.mana_heal_left, pj.mana_heal_left / float(tm), tm])
		pj.mana_heal_left = 0.0
		pj.mana_heal_rate = 0.0
		pj.mana_heal_turnos = 0.0


# ============================================================
#  ESTADOS QUE SOBREVIVEN A LA PELEA
# ------------------------------------------------------------
# Los estados vivian y morian con el Combatant: cerrabas la pantalla y el veneno, el Pegajoso y la
# Fortaleza que acababas de echarte se evaporaban. Ahora salen contigo y siguen corriendo por el mapa
# (ver tick_estados). Mismo patron y MISMOS TRES SITIOS que la imbuicion -- el cierre normal, la
# huida individual y la fabrica del combatiente --, porque hay dos caminos de entrada a una pelea y
# escribirlo solo en uno se lo pierde para el que se une a mitad.
#
# QUE sale y que se queda en la pelea lo decide StatusEffects.estados_que_salen, que es la misma
# regla que usan los enemigos (ver combat.gd): no hay dos versiones de lo que sobrevive.
# ============================================================
#  A OSCURAS FUERA DE LA PELEA (18/11, los mutantes del chillon; su regla: "para que no puedas hacer trampa cambiando a un
#  personaje que no tenga el debuff para poder ver bien")
# ------------------------------------------------------------
# Dentro de la pelea es un estado como cualquiera, en el combatiente. Al salir NO se queda en la ficha de cada uno: pasa a
# un RELOJ DEL GRUPO (a_oscuras_seg), con 'seg_fuera' s (30) por cada turno que le quedaba al que MAS le quedaba, asi que
# cambiar de lider no te devuelve la luz. Se saca de la ficha en refrescar_cache_estados, que es el paso por el que pasan
# TODAS las escrituras de pj.estados (el cierre, la huida y lo que llega por la red). Si entras en otra pelea con el reloj
# en marcha, vuelve a ser el estado en los tuyos (restaurar_estados_de_ficha), con los turnos que le queden.
var a_oscuras_seg: float = 0.0
var _oscuras_turnos_pelea: int = 0   # lo que se convirtio al entrar en ESTA pelea (lo comparten todos los tuyos)


func a_oscuras() -> bool:
	var p: Node = Net.peleas._pantalla_combate() if Net.peleas != null else null
	if p != null and is_instance_valid(p) and p.get("_aliados") is Array:
		var mios: Dictionary = {}
		for pj in party:
			mios[String(pj.uid)] = true
		for c in p._aliados:
			if mios.has(String(c.uid_formacion)) and c.has_status(StatusEffects.Id.A_OSCURAS):
				return true
		return false
	return a_oscuras_seg > 0.0


func _sacar_oscuras(pj: PersonajeData) -> void:
	var seg: float = float(StatusEffects.def(StatusEffects.Id.A_OSCURAS).get("seg_fuera", 30.0))
	var quedan: Array = []
	var antes: float = a_oscuras_seg
	for d in pj.estados:
		if int(d.get("id", -1)) == StatusEffects.Id.A_OSCURAS:
			a_oscuras_seg = maxf(a_oscuras_seg, float(d.get("turns", 0)) * seg)
		else:
			quedan.append(d)
	if quedan.size() == pj.estados.size():
		return
	pj.estados = quedan
	if a_oscuras_seg > antes:
		print("[estado] A oscuras fuera de la pelea: todo el grupo, %.0f s" % a_oscuras_seg)


func guardar_estados_en_ficha(c: Combatant, pj: PersonajeData) -> void:
	if c == null or pj == null:
		return
	var out: Array = StatusEffects.estados_que_salen(c.statuses)
	pj.estados = out
	pj.foco_cargas = c.foco_cargas
	refrescar_cache_estados(pj)
	# (Se guarda en el cierre y otra vez al cerrar la pelea quien la lleva: se dice una vez por combatiente.)
	if not out.is_empty() and not c.has_meta(&"estados_dichos"):
		c.set_meta(&"estados_dichos", true)
		print("[estado] %s sale de la pelea con %d estado(s) encima" % [pj.nombre, out.size()])


# Y la vuelta: se los devuelve al Combatant recien creado, junto con sus cargas de Foco (que son
# munición y no caducan: canalizas, sales de la pelea y siguen ahi).
func restaurar_estados_de_ficha(c: Combatant, pj: PersonajeData) -> void:
	if c == null or pj == null:
		return
	c.foco_cargas = pj.foco_cargas
	# (18/11) A OSCURAS: el reloj del grupo vuelve a ser el estado en cada uno de los tuyos (con los turnos que le queden)
	if a_oscuras_seg > 0.0:
		_oscuras_turnos_pelea = ceili(a_oscuras_seg / float(StatusEffects.def(StatusEffects.Id.A_OSCURAS).get("seg_fuera", 30.0)))
		a_oscuras_seg = 0.0
	if _oscuras_turnos_pelea > 0:
		c.apply_status(StatusEffects.Id.A_OSCURAS, _oscuras_turnos_pelea)
	if pj.estados.is_empty():
		return
	StatusEffects.aplicar_a(c, pj.estados)
	# La ficha NO se vacia aqui: el cierre de la pelea la reescribe con lo que quede
	# (guardar_estados_en_ficha). Vaciarla seria un agujero por dos sitios -- si la pelea se
	# abandona sin cerrarse pierdes los estados, y el espejo llama a esta fabrica UNA VEZ POR TURNO
	# sobre un combatiente de usar y tirar (ver combat.gd, _me_toca): al invitado se le limpiaba la
	# ficha en su primer turno.


# Le devuelve a un combatiente ENEMIGO los estados que su nodo se llevo de la pelea anterior. Existe
# aparte (y no dentro de _abrir_pelea) por lo mismo que restaurar_estados_de_ficha: hay DOS caminos
# por los que un bicho entra a una pelea -- el arranque y unir_enemigo_al_combate --, y escribirlo
# solo en uno se lo perderia para el que llega a mitad.
func aplicar_estados_a_enemigo(c: Combatant, nodo) -> void:
	if c == null or nodo == null or not ("estados_restantes" in nodo):
		return
	var est: Array = nodo.estados_restantes
	if est.is_empty():
		return
	StatusEffects.aplicar_a(c, est)
	print("[estado] %s entra a la pelea con %d estado(s) de antes" % [c.nombre, est.size()])


func restaurar_imbue_de_ficha(c: Combatant, pj: PersonajeData) -> void:
	if c == null or pj == null or pj.imbue.is_empty():
		return
	var d: Dictionary = pj.imbue
	if int(d.get("usos", 0)) <= 0:
		pj.imbue = {}
		return
	c.aplicar_imbue(int(d["elem"]), float(d["pct"]), int(d["usos"]), bool(d["cuerpo"]),
		int(d.get("estado", -1)), float(d.get("prob", 0.0)),
		float(d.get("intensidad", Elementos.INTENSIDAD_IMBUIDO)),
		float(d.get("prob_doble", 0.0)), bool(d.get("destreza", false)),
		# 1.0 por defecto: las fichas guardadas ANTES de que existiera el mitico no llevan la clave,
		# y sin el default entrarian a velocidad 0.
		float(d.get("spd", 1.0)), bool(d.get("prisma", false)), int(d.get("tope", -1)),
		Array(d.get("reparto", [])), int(d.get("extra", -1)), float(d.get("extra_prob", 0.0)))


# CIERRA la mazmorra: se olvida como quedaron los pisos y todo vuelve a nacer poblado.
#
# OJO con QUIEN llama a esto, que es la mitad del sistema: la mazmorra ya NO se cierra al volver al
# pueblo (bajar a recoger lo que te dejaste es el punto), asi que solo la cierran MORIR
# (morir_jugador), SALIR POR LA PUERTA DEL JEFE (dungeon_exit) y cerrar el juego (al cargar solo
# vuelve el piso que estabas pisando, ver cargar_datos). Meter esto otra vez en door.gd o en el menu
# de atajos deshace la funcion entera.
func olvidar_mazmorra() -> void:
	memoria_pisos.clear()
	# Los sellos de los jefes son de la expedicion, como la memoria: cerrada la mazmorra, el jefe
	# vuelve a estar de pie sin esperar su reloj (ver BOSS_RESPAWN).
	bosses_sello.clear()
	# EPOCA NUEVA: la mazmorra vuelve a nacer, asi que se rebaraja QUE hay en ella (tiers de los
	# materiales, especies del charco). Las UBICACIONES no se mueven: eso lo decide la semilla, que
	# no se toca. Ver epoca_mazmorra.
	renovar_epoca()
	# Y los nonces de los sitios de recoleccion, que son de la expedicion que se cierra: con la
	# epoca nueva ya no significan nada, y dejarlos ahi congelaria el sub-tier de las celdas que se
	# picaron en la bajada anterior.
	for p in mazmorra_persistente:
		(mazmorra_persistente[p] as Dictionary)["nonces"] = {}
	# mazmorra_persistente NO se toca por lo demas: los nodos agotados y las zonas vistas duran mas
	# que una expedicion (esa es justo la gracia). El reloj tampoco se reinicia.
	#
	# LAS MARCAS DEL MAPA SI se borran, que son otra cosa: la libreta guarda el color y el tipo
	# CONGELADOS de lo que habia en cada celda, y con la epoca nueva lo que sale ahi ya es otro
	# material. Dejarlas era pintar un plano que miente (y el agotado al que le vence el respawn se
	# repinta como vivo con el material viejo). El suelo explorado, las escaleras, las salidas y los
	# charcos se quedan: eso no lo rebaraja la epoca.
	_borrar_marcas_de_nodos(mapa_snapshot)
	_borrar_marcas_de_nodos(mapa_trabajo)


# La NIEBLA de un piso (zona_idx -> true): las zonas que ya has pisado. Es lo que escribe el piso
# vivo al andar y lo que lee la captura de la libreta.
#
# MULTIJUGADOR: vive en la SESION, no en mazmorra_persistente. Estas en el mundo del HOST, asi que
# apuntarla en tu save le metia niebla de un mundo ajeno (y el mapa del invitado dibujaba su propia
# mazmorra, que es otra semilla). Mismo criterio que marcar_agotado, que ya tenia su guardia de red.
func vistas_de_piso(piso: int) -> Dictionary:
	return Net.mapa.vistas_sesion(piso)


# Lo que DIBUJA el mapa (tecla M): en sesion, la libreta del mundo del host; en solitario, la tuya.
func mapa_visible() -> Dictionary:
	return Net.mapa.mapa_sesion()


# El estado persistente del piso (agotados + zonas_vistas), creandolo vacio si no existe.
func persistente_piso(piso: int) -> Dictionary:
	if not mazmorra_persistente.has(piso):
		mazmorra_persistente[piso] = {"agotados": {}, "zonas_vistas": {}, "nonces": {}}
	# 'nonces' llego despues: las partidas guardadas antes no traen la clave (celda -> nonce del
	# nacimiento vivo de ese sitio; ver DungeonFloor._material_del_sitio).
	var d: Dictionary = mazmorra_persistente[piso]
	if not d.has("nonces"):
		d["nonces"] = {}
	return d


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

# BASELINE de la NIEBLA (zonas_vistas) al empezar la expedicion, para revertirla al MORIR:
# zonas_vistas persiste entre expediciones (alimenta la captura), asi que al morir hay que
# devolverla a como estaba al entrar. El MAPA no necesita baseline: el permanente no se toca a
# media expedicion (solo se comete al pueblo). Ver iniciar_expedicion_mapa() y morir_jugador().
var _vistas_baseline: Dictionary = {}

# NOTA: el mapa (tecla M) dibuja SOLO mapa_snapshot (lo comprometido). mapa_trabajo es un buffer
# invisible que acumula la bajada en curso y solo se hace visible al cometerse (comprometer_mapa)
# al volver al pueblo con vida. Asi bajar/subir de piso NO pinta nada nuevo en el mapa.

# Copia la geometria + estado explorado del piso vivo al snapshot de TRABAJO. La llaman las salidas
# del piso (al bajar/subir en _cambiar_piso, y las salidas al pueblo door.gd/dungeon_exit.gd) ANTES
# de irse: en ese momento el DungeonFloor aun esta vivo y current_floor es el piso que abandonas.
func capturar_mapa() -> void:
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	if piso == null or piso.gen == null:
		return
	var gen = piso.gen
	var vistas: Dictionary = vistas_de_piso(current_floor)
	# Los AGOTADOS salen del piso VIVO y no de mazmorra_persistente: en sesion ese diccionario es del
	# mundo PROPIO del invitado (marcar_agotado no lo toca en multi), asi que leerlo pintaba en el mapa
	# del mundo del host las vetas picadas de otro mundo.
	var agotados: Dictionary = piso.agotados_vivos() if piso.has_method("agotados_vivos") \
		else (persistente_piso(current_floor)["agotados"] as Dictionary)
	if vistas.is_empty():
		return   # nada explorado en este piso: no se cartografia (no aparece en el selector de pisos)
	# SUELO: todas las celdas de las zonas EXPLORADAS. Se hornea la geometria en la libreta (antes se
	# leia del piso vivo al dibujar; asi el mapa funciona tambien en el pueblo o mirando otro piso).
	var suelo: Array = []
	for i in range(gen.zonas.size()):
		if not vistas.has(i):
			continue
		for c in (gen.zonas[i]["celdas"] as Array):
			suelo.append(c)
	# SOLO los nodos de las zonas que has EXPLORADO. Si no, el mapa marca vetas y plantas en
	# salas por las que no has pasado (te chiva materiales que no has descubierto).
	var vivos: Array = []
	for nodo in get_tree().get_nodes_in_group("recolectable"):
		if not is_instance_valid(nodo):
			continue
		# Por get() y no por nodo.material_data: en "recolectable" no solo hay vetas y plantas. El
		# CHARCO de pesca tambien esta (se recolecta con la caña) y NO tiene material_data, porque su
		# material se sortea en cada captura y no antes. Leerselo a pelo petaba al bajar de piso.
		var mat_nodo = nodo.get("material_data")
		if mat_nodo == null:
			continue
		if not vistas.has(gen.zona_en(nodo.celda)):
			continue
		# El 'tipo' es lo que le deja al mapa dibujar una marca distinta por veta/planta/madera.
		vivos.append({"cell": nodo.celda, "color": (mat_nodo as MaterialData).color, "tipo": nodo.tipo})
	# AGOTADOS: no basta con el sello de tiempo. Cuando a una celda le vence el respawn, el mapa
	# tiene que poder pintarla como nodo VIVO — pero el nodo no existia al cartografiar, asi que
	# no esta en 'vivos'. Sin color ni tipo la celda se quedaba sin dibujar de ninguna forma:
	# material listo para picar que no aparecia en el plano. Se los sacamos al piso vivo.
	var agotados_snap: Dictionary = {}
	for celda in agotados:
		if not vistas.has(gen.zona_en(celda)):
			continue
		var e: Dictionary = {"t": float(agotados[celda])}
		# El sitio guarda solo el TIPO (el material se re-tira en cada brote), asi que el color se
		# pide aparte. Antes esto leia sitio["material"], una clave que el sitio NUNCA tuvo: petaba
		# al salir de la mazmorra con un nodo picado en una zona ya explorada.
		var sitio: Dictionary = piso.sitio_de(celda)
		var mat: MaterialData = piso.material_de_sitio(celda)
		if mat != null:
			e["color"] = mat.color
			e["tipo"] = int(sitio.get("tipo", -1))
		agotados_snap[celda] = e
	# ESCALERAS y SALIDAS al pueblo. Misma regla de niebla que los nodos: solo las de zonas
	# EXPLORADAS (si no, el mapa te chiva donde esta la bajada de un piso que no has recorrido).
	# Ninguna guarda su celda: se plantan por pixeles, asi que se convierte aqui (centro_px es la
	# ida; _celda_de es la vuelta).
	var escaleras: Array = []
	for nodo in get_tree().get_nodes_in_group("escalera"):
		if not is_instance_valid(nodo):
			continue
		var celda: Vector2i = _celda_de(nodo.global_position)
		if not vistas.has(gen.zona_en(celda)):
			continue
		escaleras.append({"cell": celda, "sube": bool(nodo.sube)})
	# La vuelta al pueblo son DOS nodos distintos: la puerta de la boca en el piso 1 (door.gd) y la
	# que abre el boss en su piso (dungeon_exit.gd). Para el plano son lo mismo: por ahi se sale.
	# En los pisos 2+ la puerta esta apartada fuera del mapa -> zona_en da -1 y se cae sola aqui.
	var salidas: Array = []
	for nodo in get_tree().get_nodes_in_group("salida_pueblo"):
		if not is_instance_valid(nodo) or not (nodo is Node2D):
			continue
		var celda: Vector2i = _celda_de((nodo as Node2D).global_position)
		if not vistas.has(gen.zona_en(celda)):
			continue
		salidas.append(celda)
	# EL ESTANQUE es un HITO, no un nodo de recoleccion: ocupa 4x3 celdas, no se agota y vuelves a el
	# a proposito. Por eso va en su propia lista y con su TAMAÑO — en el plano se pinta la balsa
	# entera, no un puntito. Va aparte de 'vivos' porque el charco no tiene material_data (su pez se
	# sortea en cada captura) y el filtro de arriba lo descartaba: el sitio al que mas quieres volver
	# era el unico que no salia dibujado.
	var estanques: Array = []
	for nodo in get_tree().get_nodes_in_group("estanque"):
		if not is_instance_valid(nodo):
			continue
		if not vistas.has(gen.zona_en(nodo.celda)):
			continue
		# LAS CELDAS y no solo el rectangulo: el charco tiene forma, y en el plano hay que reconocer
		# la balsa por su mancha. El "tam" se sigue guardando porque es de lo que tiran los mapas ya
		# cartografiados antes de esto (ver MapMenu._estanque).
		estanques.append({"cell": nodo.celda, "tam": nodo.tam_celdas,
			"celdas": PackedVector2Array(nodo.celdas.keys())})
	mapa_trabajo[current_floor] = {
		"ancho": gen.ancho, "alto": gen.alto,
		"suelo": suelo,
		"vivos": vivos,
		"escaleras": escaleras,
		"salidas": salidas,
		"estanques": estanques,
		"agotados": agotados_snap,
	}
	print("[mapa] trabajo al dia: piso ", current_floor, " (", vivos.size(), " nodos, ",
		escaleras.size(), " escaleras, ", salidas.size(), " salidas, ", estanques.size(),
		" estanques, ", suelo.size(), " celdas)")


# De pixeles del mundo a celda del mapa: la vuelta de DungeonGenerator.centro_px.
func _celda_de(pos: Vector2) -> Vector2i:
	return Vector2i((pos / float(DungeonGenerator.CELDA)).floor())


# Al EMPEZAR una expedicion desde el pueblo: estrena el snapshot de TRABAJO (vacio) y guarda el
# baseline de la NIEBLA para poder revertirla si mueres. Lo que cartografies a partir de aqui va al
# trabajo y solo se comete al volver vivo. La llaman door.gd (entrar) y floor_select_menu (atajo).
func iniciar_expedicion_mapa() -> void:
	mapa_trabajo.clear()
	_vistas_baseline = {}
	# MULTIJUGADOR: la niebla es de la SESION, no de mi save. Morir revierte MI copia de la libreta de
	# sesion a como estaba al bajar (lo que ya estuviera comprometido en el host no se pierde: alli
	# sigue, y me llega entero la proxima vez que suba al pueblo con vida).
	for p in Net.mapa.vistas_sesion_todas():
		_vistas_baseline[p] = (Net.mapa.vistas_sesion(int(p))).duplicate()


# COMETE el snapshot de trabajo al permanente (al volver al pueblo CON VIDA). Cada piso tocado esta
# bajada sobrescribe su entrada en el permanente: como la captura rebakea el piso ENTERO explorado
# (zonas_vistas es persistente), no se pierde nada de lo ya comprometido. Luego vacia el trabajo.
func comprometer_mapa() -> void:
	# MULTIJUGADOR: la libreta es del mundo del HOST, asi que no se comete en MI save (seria mapa de
	# otra semilla): se le manda al host, que la fusiona y me devuelve la libreta entera de la sesion.
	# Este es el UNICO momento en que mi copia se refresca -- y por eso lo que descubra mi compañero no
	# me aparece cuando sube EL, sino cuando subo YO (decision del usuario).
	Net.mapa.comprometer_mapa_sesion(mapa_trabajo)
	mapa_trabajo.clear()


# Descarta lo cartografiado esta expedicion (al MORIR): tira el snapshot de trabajo (el permanente
# ni se toca, no habia nada comprometido de esta bajada) y devuelve la niebla al baseline de inicio.
# NO toca 'agotados' (el anti-farmeo de nodos dura mas que la expedicion).
func revertir_mapa_expedicion() -> void:
	mapa_trabajo.clear()
	Net.mapa.revertir_vistas_sesion(_vistas_baseline)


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

# El cuerpo son 32 px en pantalla: guardar el fotardo de 4000x4000 del movil solo engordaria el
# save (el .tres es TEXTO, asi que los bytes van en base64 y abultan ~1/3 mas).
#
# CUADRADO a proposito: el cuerpo del mapa es un ColorRect de 32x32 y el shader estira la imagen
# al rect via UV. Guardando ya un cuadrado, la proporcion no se toca en ningun sitio y lo que se
# ve en el editor es literalmente lo que se ve en el mapa. Lo que se recorta lo elige el jugador.
const IMAGEN_CUERPO_MAX := 128
# La FUENTE que se edita en el creador se queda mas grande que el resultado: al ampliar (zoom) se
# recorta un trozo pequeño del original, y si la fuente fuera ya de 128 ese trozo se veria a
# bloques. Esta imagen no se guarda: solo vive mientras la pantalla del editor esta abierta.
const IMAGEN_FUENTE_MAX := 512
# Cuanto se puede alejar y acercar el encuadre de la cara. El minimo baja de 1 para que quepa una
# foto entera (con transparencia alrededor) y el maximo sube para poder quedarse con una cara suelta
# de una foto de grupo.
const ZOOM_CARA_MIN := 0.35
const ZOOM_CARA_MAX := 6.0

const SHADER_METAL: Shader = preload("res://shaders/metal.gdshader")

func set_imagen_cuerpo(png: PackedByteArray) -> void:
	lider().set_imagen(png)   # invalida su cache de textura

func tiene_imagen_cuerpo() -> bool:
	return not player_imagen_png.is_empty()

# Una textura a partir de unos bytes PNG. La usa tambien la MUESTRA del creador, que tiene que
# enseñar una imagen que todavia no esta guardada en ninguna partida. null si el PNG no se lee.
static func textura_de_png(png: PackedByteArray) -> Texture2D:
	if png.is_empty():
		return null
	var img := Image.new()
	if img.load_png_from_buffer(png) != OK:
		return null
	return ImageTexture.create_from_image(img)

# La textura del cuerpo, o null si no hay imagen (o si el PNG guardado esta corrupto: mejor un
# cuerpo de color plano que una partida que no arranca).
func textura_cuerpo() -> Texture2D:
	return lider().textura()

# Lee una imagen del disco del jugador (PNG/JPG/WEBP) y la encoge a IMAGEN_FUENTE_MAX conservando
# la proporcion. null = no se pudo leer. NO recorta: esto es la FUENTE que el jugador encuadra en
# el editor; el recorte lo hace png_cuadrado con el zoom y el centro que él elija.
static func imagen_de_archivo(ruta: String) -> Image:
	var img: Image = Image.load_from_file(ruta)
	if img == null or img.is_empty():
		return null
	var lado: int = maxi(img.get_width(), img.get_height())
	if lado > IMAGEN_FUENTE_MAX:
		var f: float = float(IMAGEN_FUENTE_MAX) / float(lado)
		img.resize(maxi(1, int(img.get_width() * f)), maxi(1, int(img.get_height() * f)),
			Image.INTERPOLATE_LANCZOS)
	return img

# Recorta un CUADRADO de src y devuelve el PNG final de IMAGEN_CUERPO_MAX x IMAGEN_CUERPO_MAX.
# Vacio si src no vale.
#   zoom   1 = el cuadrado mas grande que quepa; 2 = la mitad de lado (el doble de cerca).
#          POR DEBAJO DE 1 se aleja: el recorte es mas grande que la foto y lo que sobra queda
#          TRANSPARENTE. Es lo que deja meter una foto vertical entera sin cortarle la cabeza ni
#          los hombros -- antes el suelo era 1 y de una foto alargada siempre se perdia la mitad.
#   centro normalizado (0..1) sobre la imagen. (0,5, 0,5) = centrada.
#   giro   cuartos de vuelta en sentido horario (0..3).
#   espejo voltea de izquierda a derecha.
#
# Ya NO se clampea el rect al interior de la foto: se recorta la parte que existe y el resto se
# queda transparente, que es lo que hace falta para poder alejar y para poder sacar la cara de la
# esquina de una foto. Lo transparente no molesta: la imagen se pinta DEBAJO del pelo, sobre la piel
# de la cabeza (ver MunecoJugador.poner_cara).
#
# Es la MISMA funcion que alimenta la muestra del editor y el guardado, y eso es a proposito: si
# el preview se pintara por otra via, cualquier dia dejarian de coincidir.
#
# Se reencoda a PNG SIEMPRE aunque entre un JPG: asi lo guardado es un unico formato y
# load_png_from_buffer no tiene sorpresas.
static func png_cuadrado(src: Image, zoom: float = 1.0, centro: Vector2 = Vector2(0.5, 0.5),
		giro: int = 0, espejo: bool = false) -> PackedByteArray:
	if src == null or src.is_empty():
		return PackedByteArray()
	var w: int = src.get_width()
	var h: int = src.get_height()
	var lado: int = maxi(1, int(float(mini(w, h)) / clampf(zoom, ZOOM_CARA_MIN, ZOOM_CARA_MAX)))
	var x: int = int(centro.x * float(w)) - lado / 2
	var y: int = int(centro.y * float(h)) - lado / 2
	var img := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	# El trozo de foto que de verdad cae dentro del recorte. Si no toca nada (te has ido del todo)
	# sale un cuadrado transparente, que es lo honesto: no hay nada ahi.
	var dentro: Rect2i = Rect2i(x, y, lado, lado).intersection(Rect2i(0, 0, w, h))
	if dentro.size.x > 0 and dentro.size.y > 0:
		var trozo: Image = src.get_region(dentro)
		trozo.convert(Image.FORMAT_RGBA8)   # un JPG entra sin canal alfa y blit_rect exige el mismo formato
		img.blit_rect(trozo, Rect2i(Vector2i.ZERO, dentro.size), dentro.position - Vector2i(x, y))
	if espejo:
		img.flip_x()
	var vueltas: int = posmod(giro, 4)
	if vueltas == 2:
		img.rotate_180()
	elif vueltas == 1:
		img.rotate_90(CLOCKWISE)
	elif vueltas == 3:
		img.rotate_90(COUNTERCLOCKWISE)
	img.resize(IMAGEN_CUERPO_MAX, IMAGEN_CUERPO_MAX, Image.INTERPOLATE_LANCZOS)
	return img.save_png_to_buffer()

# Material del CUERPO del personaje con el aspecto que toque. Lo usan el jugador del mapa
# (player.gd) y la muestra de la pantalla de creacion (main_menu.gd), asi que lo que ves al
# elegir es exactamente lo que luego te llevas. El COLOR no va aqui: lo pone el nodo.
#
# Los tres argumentos son para la MUESTRA del creador, que enseña lo que estas toqueteando y aun
# no esta guardado. Sin ellos (los defaults) usa lo de la partida.
# Mate y sin imagen -> null: ni shader ni nada, el ColorRect ya pinta el color el solo.
# Aqui el null de `imagen` SIGUE queriendo decir "la del lider" (lo usan el cuerpo del jugador y
# quien llama sin argumentos). Para pintar a UNO concreto esta material_de(), que no hereda nada.
func material_cuerpo(metalico: float = -1.0, imagen: Texture2D = null, tinte: float = -1.0) -> ShaderMaterial:
	return material_aspecto(
		player_metalico if metalico < 0.0 else metalico,
		textura_cuerpo() if imagen == null else imagen,
		player_color_alpha if tinte < 0.0 else tinte)


# Monta el material con los valores YA resueltos, SIN heredar nada de nadie. Aqui un `tex` null
# significa "sin imagen" de verdad, no "coge la de otro": esa era la ambiguedad de material_cuerpo()
# y la que hacia que los companeros (y la vista previa del creador) salieran con la cara del lider.
#
# Es PUBLICA a proposito: la necesita cualquiera que pinte a alguien que todavia NO es un
# PersonajeData — el ejemplo es la muestra del creador, que pinta lo que estas montando ahora.
func material_aspecto(metal: float, tex: Texture2D, alpha: float) -> ShaderMaterial:
	if metal <= 0.0 and tex == null:
		return null   # mate y sin imagen: no hace falta shader
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_METAL
	mat.set_shader_parameter("metal", clampf(metal, 0.0, 1.0))
	mat.set_shader_parameter("tiene_imagen", tex != null)
	mat.set_shader_parameter("color_alpha", clampf(alpha, 0.0, 1.0))
	if tex != null:
		mat.set_shader_parameter("imagen", tex)
	return mat


# El material del cuerpo de UN personaje cualquiera del grupo (lo usa el sequito que te sigue
# por el mapa: cada companero se pinta con SU acabado y SU imagen, no con los del lider).
func material_de(pj: PersonajeData) -> ShaderMaterial:
	if pj == null:
		return material_cuerpo()
	# Su imagen TAL CUAL, sin pasar por material_cuerpo(): alli un null quiere decir "usa la del
	# lider", y por eso un companero SIN imagen propia salia con la cara del que va en cabeza.
	# Aqui null significa lo que tiene que significar: no tiene imagen, va a color plano.
	return material_aspecto(pj.metalico, pj.textura(), pj.color_alpha)


# Empieza una partida DE CERO (menu -> Nueva partida). Mundo nuevo y personaje a estrenar,
# con el nombre, el color, el acabado y la imagen que haya elegido en la pantalla de creacion.
# EL ASPECTO VIAJA COMO UN DICT (ver PersonajeData.aspecto_completo) y no como cuatro argumentos
# sueltos: desde que cada pieza -- pelo, camisa, pantalon -- lleva su propio color y su propio
# acabado, la lista de argumentos crecia con cada cosa que se pudiera elegir, y con ella las siete
# firmas por las que pasa. Vacio = personaje por defecto.
func nueva_partida(nombre_: String = NOMBRE_POR_DEFECTO, asp: Dictionary = {}) -> void:
	# Empiezas SOLO: una plantilla de una persona, a estrenar (los companeros se contratan en la
	# taberna). Va lo primero porque todo lo que viene despues escribe en el lider.
	var yo := PersonajeData.new()
	yo.es_original = true   # EL personaje de esta partida: a quien se recurre si no queda nadie
	asegurar_uid(yo)        # no pasa por fichar(), asi que se le pone aqui
	plantilla = [yo]
	party = [yo]
	lider_idx = 0
	# Una partida nueva nace SIENDO DE UN JUGADOR. Quien quiera un mundo compartido lo marca despues
	# (Mundos.estrenar): asi empezar una partida normal tras haber jugado en un mundo no se lleva el
	# reparto por humanos de la anterior.
	mundo_compartido = false
	jugadores_mundo.clear()
	randomize()
	semilla_mundo = randi()
	if semilla_mundo == 0:
		semilla_mundo = 1   # 0 = "sin semilla"; nunca puede ser el valor bueno
	renovar_epoca()

	player_nombre = nombre_.strip_edges()
	if player_nombre == "":
		player_nombre = NOMBRE_POR_DEFECTO   # sin nombre te llamas Aventurero, no ""
	# El aspecto ENTERO de una vez: color, acabado, foto y las piezas que lleva puestas. Sin dict, el
	# personaje nace con el traje por defecto (que es lo que hace la partida de prueba de multi_menu).
	#
	# El traje por defecto se rehace con SU color antes de aplicar el dict: 'aspecto_nuevo' viste al
	# personaje de su propio color, y en el _init del Resource ese color todavia era blanco.
	yo.aspecto = PersonajeData.aspecto_nuevo(asp.get("color", yo.color))
	yo.aplicar_aspecto(asp)

	player_level = 1
	ability_internal = PersonajeData._cero_abilities()
	ability_consolidado = PersonajeData._cero_abilities()
	# Estado de subida de nivel a cero (por si venias de otra partida en la misma sesion).
	ability_base_nivel = PersonajeData._cero_abilities()
	player_base_hp = 50.0
	player_base_attack = 5.0
	player_base_defense = 5.0
	player_base_magic = 5.0
	player_base_speed = 5.0
	player_base_mp = 20.0
	player_base_magia_factor = 1.0
	player_base_crit = 0.0
	player_base_eficacia = 0.0
	player_base_resist_voluntad = 0.0
	desarrollos_rango.clear()
	pasivas_rng.clear()
	guardianes_vencidos = {}
	habilidad_peleteria = false
	habilidad_herreria = false
	habilidad_mezcla = false
	actualizar_estado()
	player_current_hp = -1.0
	player_current_mp = -1.0
	money = 0
	# Partida nueva: los artesanos se olvidan ANTES de poner los contadores a cero, o se los pondria a
	# los de la partida anterior (ver artesano()).
	artesanos.clear()
	mezcla_exp = 0.0
	peleteria_exp = 0.0
	herreria_exp = 0.0
	carpinteria_exp = 0.0
	cocina_exp = 0.0
	esquivas_exp = 0.0
	hechizos_exp = 0.0
	recitado_exp = 0.0
	dano_recibido_exp = 0.0
	dano_infligido_exp = 0.0
	dano_bloqueado_exp = 0.0
	pack_inicial_reclamado = false
	velocidad_combate = 1.0
	bosses_derrotados.clear()
	biblioteca.clear()
	tiradas_novato = 0
	gacha_historial.clear()
	recompra.clear()

	cristales.vaciar()
	bolsa.vaciar()
	carbonera.vaciar()
	# Y la llama, que ahora persiste: sin esto una partida nueva heredaria el trozo encendido de la
	# anterior (el farol del HUD arrancaria a medias sin un solo carbon en la carbonera).
	lampara_llama = 0.0
	lampara_llama_total = 0.0
	baul.vaciar()
	bote_dinero = 0
	cofre_equipo.clear()
	cofre_consumibles.clear()
	_cofre_next_id = 1
	encargos.clear()
	_encargo_next_id = 1
	owned_weapons.clear()
	owned_armor.clear()
	owned_mochilas.clear()
	mochila_equipo = null
	consumables.clear()
	cebo_activo = null
	equipped_spells.clear()
	lider().hechizos_aprendidos.clear()
	lider().habilidades_aprendidas.clear()
	lider().loadout_habilidades.clear()
	lider().nodos_elegidos.clear()
	lider().dominio.clear()
	lider().sin_mejoras.clear()
	lider().basico_arbol.clear()
	lider().basico_lineas.clear()
	lider().piso_hondo = 1
	lider().gacha_pity.clear()
	lider().gacha_n50 = 0
	lider().gacha_n200 = 0
	lider().gacha_total = 0
	item_meta.clear()

	equipped_main = null
	equipped_off = null
	equipped_casco = null
	equipped_pecho = null
	equipped_manos = null
	equipped_pantalones = null
	equipped_botas = null

	# Bajas a la mazmorra con un pico, una hoz y un hacha de serie: recolectar no es una
	# habilidad que haya que desbloquear, es lo que hace cualquiera que entre ahi a buscarse
	# la vida. Van a NULL y no al .tres basico: los getters pico()/hoz()/hacha() ya caen a la
	# basica solos, y asignar aqui el .tres COMPARTIDO del proyecto es como acaba metiendose en
	# item_meta y en el save (ver es_herramienta_forjada).
	owned_tools.clear()
	equipped_pico = null
	equipped_hoz = null
	equipped_hacha = null
	equipped_cana = null
	equipped_cuchillo = null
	registro_pesca.clear()
	# Empiezas sin conocer NINGUN metal: el herrero solo te enseñara los que te traigas.
	materiales_vistos.clear()

	current_floor = 1
	pos_cargada = Vector2.INF
	pos_cargada_pueblo = Vector2.INF
	sesion_guardada = {}
	olvidar_mazmorra()
	# Partida nueva SI reinicia lo persistente y el reloj (olvidar_mazmorra no los toca porque
	# tienen que durar entre expediciones; una partida nueva es otra cosa).
	mazmorra_persistente.clear()
	mapa_snapshot.clear()
	mapa_trabajo.clear()
	_vistas_baseline.clear()
	tiempo_mazmorra = 0.0
	ability_cooldowns_persist.clear()
	print("[partida] mundo nuevo. Semilla: ", semilla_mundo)


# 'para_volcado' = es para el GUARDADO CONTINUO (Profile._process -> BDFilas.Volcado): las metas de los objetos van
# VIVAS, sin copiar (optimizacion 1C, 16/10: 1.137 copias profundas en UN fotograma). El volcado las vuelve a copiar
# al pasarlas a valor, unos fotogramas despues (un valor un pelin mas nuevo, como el resto de su foto). Cualquier otro
# uso (ficheros, red, pruebas) necesita la copia: por defecto, false.
func exportar_partida(para_volcado: bool = false) -> SaveData:
	if en_foto_de_arena() and not _sin_arena_en_curso:
		return _sin_arena(exportar_partida)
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
	var en_mazmorra: bool = piso != null and not _muriendo and not _sin_arena_en_curso
	if en_mazmorra and piso.has_method("volcar_a_memoria"):
		piso.volcar_a_memoria()

	var player := get_tree().get_first_node_in_group("player")

	d.semilla_mundo = semilla_mundo
	d.epoca_mazmorra = epoca_mazmorra
	d.nombre = player_nombre     # identidad: la eligio al crear la partida
	# El uid del LIDER va aparte porque el lider NO esta en d.plantilla: vive en estos campos planos,
	# y al cargar se reconstruye un PersonajeData nuevo. Sin esta linea estrenaria uid en cada carga y
	# un encargo mandado antes de guardar ya no sabria de quien era.
	d.player_uid = lider().uid
	# Y si el que va en cabeza es el ORIGINAL o no. Antes se daba por hecho que si (se clavaba a
	# true al cargar) y por eso se duplicaba la marca. Ver SaveData.player_es_original.
	d.player_es_original = lider().es_original
	d.color = player_color
	d.metalico = player_metalico
	d.imagen = player_imagen_png
	d.color_alpha = player_color_alpha
	# Las PIEZAS del lider (peinado, cara, ropa, barba, gorro). A mano, como todo lo suyo: no esta en
	# d.plantilla. Ver SaveData.player_aspecto -- hasta ahora no se guardaba ninguna.
	d.player_aspecto = lider().aspecto.duplicate(true)
	d.ability_internal = ability_internal.duplicate()
	d.ability_consolidado = ability_consolidado.duplicate()
	d.player_level = player_level
	d.ability_base_nivel = ability_base_nivel.duplicate()
	d.player_base_hp = player_base_hp
	d.player_base_attack = player_base_attack
	d.player_base_defense = player_base_defense
	d.player_base_magic = player_base_magic
	d.player_base_speed = player_base_speed
	d.player_base_mp = player_base_mp
	d.player_base_magia_factor = player_base_magia_factor
	d.player_base_crit = player_base_crit
	d.player_base_eficacia = player_base_eficacia
	d.player_base_resist_voluntad = player_base_resist_voluntad
	d.desarrollos_rango = desarrollos_rango.duplicate()
	d.pasivas_rng = pasivas_rng.duplicate()
	d.pasivas_pendientes = lider().pasivas_pendientes.duplicate()
	d.lider_municion_cargada = lider().municion_cargada.duplicate(true)
	d.guardianes_vencidos = guardianes_vencidos.duplicate()
	# El GRUPO, sin el lider (ese ya va en los campos planos de aqui arriba; ver el comentario de
	# SaveData.plantilla). Van SIN duplicar: son Resources y Godot los incrusta enteros en el .tres,
	# conservando tanto la identidad entre las dos listas como la de las armas que llevan puestas
	# con las del baul.
	# El lider se saca UNA VEZ, fuera del bucle: lider() rellena el equipo si esta vacio, asi que
	# llamarlo por elemento lo mutaba en la primera vuelta (y ademas eran N llamadas para nada).
	var jefe: PersonajeData = lider()
	d.plantilla = []
	for pj in plantilla:
		if pj != jefe:
			d.plantilla.append(pj)
	# El equipo que baja, SIN el lider (va en los campos planos) y en su orden fijo. lider_pos guarda
	# en que hueco del equipo estaba la cabeza, para reconstruir el orden EXACTO al cargar (si no,
	# el lider siempre volveria al hueco 1 y se perderia quien iba donde).
	d.equipo = companeros()
	d.lider_pos = clampi(lider_idx, 0, maxi(0, party.size() - 1))
	# Los estados del LIDER van aparte porque el lider no viaja como PersonajeData (ver
	# SaveData.player_estados). duplicate(true) porque son dicts: sin el, el save y la partida viva
	# compartirian los mismos y seguir jugando reescribiria lo guardado.
	d.player_estados = lider().estados.duplicate(true)
	d.player_estados_reloj = lider().estados_reloj
	d.player_current_hp = player_hp()
	d.player_current_mp = player_current_mp
	d.stamina = float(player.current_stamina) if player != null and "current_stamina" in player else -1.0
	d.money = money
	d.mezcla_exp = lider().mezcla_exp
	d.metalurgia_exp = 0.0   # fusionada en Herreria (ver _migrar_metalurgia): el campo solo se LEE
	d.peleteria_exp = lider().peleteria_exp
	d.herreria_exp = lider().herreria_exp
	d.carpinteria_exp = lider().carpinteria_exp
	d.cocina_exp = lider().cocina_exp
	d.esquivas_exp = esquivas_exp
	d.hechizos_exp = hechizos_exp
	d.recitado_exp = recitado_exp
	d.dano_recibido_exp = dano_recibido_exp
	d.dano_infligido_exp = dano_infligido_exp
	d.dano_bloqueado_exp = dano_bloqueado_exp
	d.pack_inicial = pack_inicial_reclamado
	d.velocidad_combate = velocidad_combate
	d.bosses_derrotados = bosses_derrotados.duplicate()
	d.biblioteca = biblioteca.duplicate()
	d.tiradas_novato = tiradas_novato
	d.gacha_historial = gacha_historial.duplicate(true)

	d.crystals = cristales.a_lista()
	d.materiales = bolsa.a_lista()
	d.carbon = carbonera.a_lista()
	d.lampara_llama = lampara_llama
	d.lampara_llama_total = lampara_llama_total
	d.almacen_materiales = baul.a_lista()
	d.bote_dinero = bote_dinero
	d.cofre_equipo = cofre_equipo.duplicate(true)
	d.cofre_consumibles = cofre_consumibles.duplicate(true)
	d.encargos = encargos.duplicate(true)
	d.encargo_next_id = _encargo_next_id
	d.owned_weapons = owned_weapons.duplicate()
	d.owned_armor = owned_armor.duplicate()
	d.owned_mochilas = owned_mochilas.duplicate()
	d.equipped_mochila = mochila_equipo   # del grupo; el campo del save siempre fue de nivel raiz

	d.equipped_main = equipped_main
	d.equipped_off = equipped_off
	d.equipped_casco = equipped_casco
	d.equipped_pecho = equipped_pecho
	d.equipped_manos = equipped_manos
	d.equipped_pantalones = equipped_pantalones
	d.equipped_botas = equipped_botas
	d.equip_meta = equip_meta.duplicate(true)

	# item_meta va indexado por el PROPIO objeto: se desmonta en dos arrays paralelos y se
	# rearma al cargar (no me fio de que un Resource sobreviva como CLAVE de diccionario).
	# Los materiales y cristales con la meta POR DEFECTO no se guardan: esa meta la crea meta_de()
	# al pintar su color y no significa nada (meta_de la vuelve a crear igual). Habia 755 en su
	# mundo, y en la BD (07/10) cada una ataba un material contado a una fila propia.
	d.meta_items = []
	d.meta_datos = []
	var por_defecto: Dictionary = _meta_por_defecto()
	for item in item_meta:
		if (item is MaterialItem or item is Cristal) and item_meta[item] == por_defecto:
			continue
		d.meta_items.append(item)
		d.meta_datos.append(item_meta[item] if para_volcado else (item_meta[item] as Dictionary).duplicate(true))

	# Consumibles: la clave es el .tres de la pocion, o sea un fichero -> basta su ruta.
	d.consumibles = {}
	for c in consumables:
		if c != null and c.resource_path != "":
			d.consumibles[c.resource_path] = int(consumables[c])
	# El cebo puesto va por su ruta, como los demas. Es una eleccion, no una cantidad: si no se
	# guardase, cada partida empezaria pescando a pelo sin haberlo decidido nadie.
	d.cebo = cebo_activo.resource_path if cebo_activo != null else ""

	d.equipped_spells = equipped_spells.duplicate()
	d.hechizos_aprendidos = hechizos_sabidos(lider()).duplicate()
	d.habilidades_aprendidas = lider().habilidades_aprendidas.duplicate()
	# El pity del LIDER, a mano: los compañeros lo llevan dentro de su Resource en d.plantilla, pero
	# el lider no esta ahi (ver el comentario del uid del lider mas arriba).
	# duplicate(true) y no a secas: dentro hay un dict por banner con su cuenta y su cola, y una copia
	# superficial dejaria esos de dentro COMPARTIDOS con el personaje vivo.
	d.player_gacha_pity = lider().gacha_pity.duplicate(true)
	d.player_gacha_n50 = lider().gacha_n50
	d.player_gacha_n200 = lider().gacha_n200
	d.player_gacha_total = lider().gacha_total
	d.loadout_habilidades = lider().loadout_habilidades.duplicate(true)
	d.nodos_elegidos = lider().nodos_elegidos.duplicate(true)
	d.dominio = lider().dominio.duplicate(true)
	d.sin_mejoras = lider().sin_mejoras.duplicate(true)
	d.basico_arbol = lider().basico_arbol.duplicate(true)
	d.basico_lineas = lider().basico_lineas.duplicate(true)
	d.piso_hondo = lider().piso_hondo
	# HERRAMIENTAS: el baul y las tres equipadas, como instancias (llevan tier/rareza/banda en su
	# item_meta). Se guardan las VARIABLES y no los getters pico()/hoz()/hacha(): el getter devuelve
	# la basica cuando no llevas nada, y guardar eso metería el .tres COMPARTIDO del proyecto dentro
	# del save. Con null se recarga como "sin herramienta", que es lo mismo y no ensucia nada.
	# Los campos legacy (d.pico/hoz/hacha) ya no se escriben.
	d.owned_tools = owned_tools.duplicate()
	d.tool_pico = equipped_pico
	d.tool_hoz = equipped_hoz
	d.tool_hacha = equipped_hacha
	d.tool_cana = equipped_cana
	d.tool_lampara = equipped_lampara
	d.tool_cuchillo = equipped_cuchillo
	d.materiales_vistos = materiales_vistos.duplicate()
	d.registro_pesca = registro_pesca.duplicate(true)

	d.en_mazmorra = en_mazmorra
	d.current_floor = current_floor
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
	if _sin_arena_en_curso:
		d.pos_jugador = PuebloPlano.vuelta_de_arena_px()
	d.memoria_pisos = memoria_pisos.duplicate(true)
	d.mazmorra_persistente = mazmorra_persistente.duplicate(true)
	d.mapa_snapshot = mapa_snapshot.duplicate(true)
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
	d.mapa_trabajo = mapa_trabajo.duplicate(true)
	d.vistas_baseline = _vistas_baseline.duplicate(true)
	d.tiempo_mazmorra = tiempo_mazmorra
	# Y los sellos de los jefes, que desde que van con el reloj de pared tienen sentido fuera de la
	# sesion: si no se guardaran, cerrar el juego levantaria a todos los jefes al instante.
	d.bosses_sello = bosses_sello.duplicate()
	_exportar_sesion(d)

	# Cabecera (lo que se ve en la lista de ranuras).
	d.fecha = Time.get_datetime_string_from_system(false, true)
	d.cab_nivel = player_level
	d.cab_piso = current_floor
	d.cab_dinero = money
	d.cab_lugar = ("Mazmorra · piso %d" % current_floor) if en_mazmorra else "Pueblo"

	# MUNDO COMPARTIDO: encima de todo lo de arriba (que sigue siendo lo del que juega AQUI) va el
	# reparto por humanos. Los campos planos se quedan como estan a proposito: sirven de cabecera
	# para la lista y de compatibilidad, pero en un mundo la verdad de cada persona es su JugadorData.
	if mundo_compartido:
		d.mundo_compartido = true
		d.version_mundo = SaveData.VERSION_MUNDO
		# Los OTROS van tal cual, sin tocarles un pelo: son suyos y yo no los he jugado.
		d.jugadores = jugadores_mundo.duplicate()
		if sin_jugador:
			_cabecera_de_sala(d)   # la sala no es nadie: ni "yo" dentro, ni cabecera propia
		else:
			d.jugadores[Identidad.id] = _mi_jugador_data(en_mazmorra, player)
	return d


# La CABECERA del save de la sala (lo que pinta la lista de mundos) sale del jugador de quien la lanzo:
# el de la sala es un personaje de usar y tirar. Si ese no tiene personaje todavia, del primero que haya.
func _cabecera_de_sala(d: SaveData) -> void:
	var jd = jugadores_mundo.get(sala_dueno)
	if not (jd is JugadorData):
		for k in jugadores_mundo:
			if jugadores_mundo[k] is JugadorData:
				jd = jugadores_mundo[k]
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
	for pj in plantilla:
		if pj is PersonajeData:
			(pj as PersonajeData).dueno = Identidad.id   # que el personaje sepa de quien es
			jd.personajes.append(pj)
	jd.equipo = party.duplicate()
	jd.lider_pos = clampi(lider_idx, 0, maxi(0, party.size() - 1))
	jd.dinero = money
	jd.crystals = cristales.a_lista()
	jd.materiales = bolsa.a_lista()
	jd.carbon = carbonera.a_lista()
	jd.lampara_llama = lampara_llama
	jd.lampara_llama_total = lampara_llama_total
	jd.consumibles = {}
	for c in consumables:
		if c != null and c.resource_path != "":
			jd.consumibles[c.resource_path] = int(consumables[c])
	jd.cebo = cebo_activo.resource_path if cebo_activo != null else ""
	jd.owned_mochilas = owned_mochilas.duplicate()
	jd.equipped_mochila = mochila_equipo
	jd.owned_tools = owned_tools.duplicate()
	jd.equipped_pico = equipped_pico
	jd.equipped_hoz = equipped_hoz
	jd.equipped_hacha = equipped_hacha
	jd.equipped_cana = equipped_cana
	jd.equipped_lampara = equipped_lampara
	jd.equipped_cuchillo = equipped_cuchillo
	jd.baul = _baul_sin_equipar()
	jd.velocidad_combate = velocidad_combate
	jd.gacha_historial = gacha_historial.duplicate(true)
	jd.registro_pesca = registro_pesca.duplicate(true)
	jd.mezcla_exp = lider().mezcla_exp
	jd.metalurgia_exp = 0.0   # fusionada en Herreria (ver _migrar_metalurgia): el campo solo se LEE
	jd.peleteria_exp = lider().peleteria_exp
	jd.herreria_exp = lider().herreria_exp
	jd.carpinteria_exp = lider().carpinteria_exp
	jd.cocina_exp = lider().cocina_exp
	jd.materiales_vistos = materiales_vistos.duplicate()
	jd.pack_inicial = pack_inicial_reclamado
	jd.en_mazmorra = en_mazmorra
	jd.current_floor = current_floor
	if player is Node2D:
		jd.pos = (player as Node2D).global_position
	jd.fecha_visto = Time.get_datetime_string_from_system(false, true)
	return jd


# MI INVENTARIO: todo lo que tengo y NO lleva puesto nadie de mi grupo (ver JugadorData.baul). Lo
# equipado viaja con cada personaje; si fuera tambien aqui, al volver llegaria dos veces.
func _baul_sin_equipar() -> Array:
	var puesto: Array = [mochila_equipo, equipped_pico, equipped_hoz, equipped_hacha, equipped_cana,
		equipped_lampara, equipped_cuchillo]
	for pj in plantilla:
		if pj is PersonajeData:
			for r in RANURAS_A_LA_VISTA:
				puesto.append((pj as PersonajeData).get(r))
	var out: Array = []
	for lista in [owned_weapons, owned_armor, owned_mochilas, owned_tools]:
		for it in lista:
			if it != null and not puesto.has(it) and not out.has(it):
				out.append(it)
	return out


# Al cargar: aparcar a los demas y quedarme con lo mio. Si en este mundo todavia no tengo personaje
# (primera vez que entro), no se adopta nada y me quedo con el grupo de los campos planos -- el alta
# de un jugador nuevo la hace quien abre el mundo.
func _adoptar_mundo_compartido(d: SaveData) -> void:
	mundo_compartido = d.mundo_compartido
	jugadores_mundo.clear()
	if not d.mundo_compartido:
		return
	if sin_jugador:
		# LA SALA: todos aparcados, nadie adoptado. El "yo" que importar_partida monto con los campos
		# planos (los del ultimo que guardo) se tira: no es nadie aqui.
		for k in d.jugadores:
			if d.jugadores[k] is JugadorData:
				jugadores_mundo[String(k)] = d.jugadores[k]
		plantilla.clear()
		party.clear()
		lider_idx = 0
		asegurar_uids()
		print("[sala] mundo cargado sin jugador: %d jugadores aparcados" % jugadores_mundo.size())
		return
	var yo_id: String = Identidad.id
	for k in d.jugadores:
		var jd = d.jugadores[k]
		if jd is JugadorData and String(k) != yo_id:
			jugadores_mundo[String(k)] = jd
	var mio = d.jugadores.get(yo_id)
	if mio is JugadorData:
		_adoptar_jugador(mio as JugadorData)
	else:
		print("[mundo] no tengo personaje en este mundo todavia (identidad ", yo_id, ")")
	# BACKFILL de uids para los mundos ya guardados: pudieron entrar personajes sin uid antes de que
	# multi_menu lo pusiera. Sin esto seguirian siendo fantasmas para siempre (ver asegurar_uids).
	asegurar_uids()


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
	owned_weapons.clear()
	owned_armor.clear()
	item_meta.clear()
	# La casa: almacen, hucha y cofres. En el mundo del host son COMUNES y me los va a mandar el.
	baul.vaciar()
	bote_dinero = 0
	cofre_equipo.clear()
	cofre_consumibles.clear()
	_cofre_next_id = 1
	# Los ENCARGOS son progreso DEL MUNDO, como el cofre: apuntan a gente y a herramientas que aqui no
	# existen. Sin esta linea, volver a mi ranura me traeria encargos de otro mundo apuntando al vacio
	# (la misma fuga que hubo con materiales_vistos).
	encargos.clear()
	_encargo_next_id = 1
	recompra.clear()
	# El progreso del mundo: los jefes y los guardianes que cayeron son los de MI mundo, no los de este.
	bosses_derrotados.clear()
	guardianes_vencidos.clear()
	# El CUPO del banner de novato es progreso del mundo, igual que los jefes: las 30 tiradas son de
	# ESTE mundo. El host me mandara las que queden en el suyo (_set_tiradas_novato), y las mias
	# vuelven intactas al salir (exportar_partida_invitado). Ojo: aqui SI se limpia, a diferencia de
	# la biblioteca, que es coleccion y no progreso.
	tiradas_novato = 0
	# Lo que CONOCES de los materiales (que sub-tiers te ofrece el herrero / el carpintero). Faltaba
	# aqui, y era el bug de "al invitado le salen todos los sub-tiers del T1 de base": si venias de
	# tu propia partida con cobre veteado descubierto, te lo llevabas puesto al mundo ajeno aunque tu
	# personaje de alli acabara de nacer. Lo tuyo se borra y lo que sepa ESTE personaje llega en su
	# JugadorData (_adoptar_jugador lo repone); si no trae ninguno, empieza sabiendo solo el cobre en
	# bruto, igual que en nueva_partida.
	materiales_vistos.clear()
	# El mapa y la mazmorra: este mundo tiene OTRA semilla, esos pisos no son estos.
	olvidar_mazmorra()
	mazmorra_persistente.clear()
	mapa_snapshot.clear()
	mapa_trabajo.clear()
	_vistas_baseline.clear()
	tiempo_mazmorra = 0.0
	# Las herramientas SI viajan en el JugadorData desde el 29/07 (las repone _adoptar_jugador), pero
	# aqui se limpian igual que el resto del mundo heredado: las que tengo puestas son de MI partida
	# y no de este mundo. Null = las basicas, que es con lo que cualquiera entra a la mazmorra.
	owned_tools.clear()
	equipped_pico = null
	equipped_hoz = null
	equipped_hacha = null
	equipped_cana = null
	equipped_cuchillo = null
	equipped_lampara = null
	# La carbonera y la llama tambien son de MI partida: llegan en el JugadorData como la lampara.
	carbonera.vaciar()
	lampara_llama = 0.0
	lampara_llama_total = 0.0
	# LA FOTO DE LA ARENA es de MI partida anterior, y es lo mas peligroso de todo lo que se hereda: el
	# pueblo la APLICA al llegar (town._ready -> salir_de_arena, la red de seguridad de la arena), asi
	# que si sigue puesta, pisa al personaje que me acaba de dar el mundo con el de mi partida suelta.
	# Paso el 23/09/2026: entro en la arena con un Aventurero nuevo de un jugador, abrio su mundo, el
	# pueblo le devolvio "todo como al entrar" = el Aventurero, y ESE fue el estado que se guardo en el
	# mundo y se subio a la nube: seis personajes y 109.000 monedas cambiados por un nivel 1 sin nada.
	# Mismo motivo que importar_partida, que ya la limpiaba.
	_foto_arena = {}
	arena_activa = false
	vuelta_de_arena = false
	# Y que ningun guardado despistado escriba en la ranura que tuviera abierta: aqui se juega en el
	# mundo del host y mi ranura no pinta nada (es la misma razon que en Mundos.abrir()).
	Perfil.ranura_actual = 0
	print("[mundo] limpiado lo que quedaba de mi partida anterior: entro de invitado")


func aplicar_jugador_mundo(jd: JugadorData, semilla: int) -> void:
	mundo_compartido = true
	jugadores_mundo.clear()   # los demas jugadores son cosa del host: yo solo tengo lo mio
	if semilla != 0:
		semilla_mundo = semilla
	_adoptar_jugador(jd)
	# Nadie sin uid. Es la otra mitad del arreglo del personaje fantasma: si el que llega viene de una
	# version que no lo ponia (o de un mundo guardado de antes), aqui se le pone. Sin esto no se le
	# podia mandar de encargo ni cobrarle la excelia, y salia como "?" en la lista.
	asegurar_uids()
	# El aguante del que arranca sale de SU ficha, como al cargar (ver el final de importar_partida).
	var l: PersonajeData = lider()
	_stamina_cargada = l.stamina if l != null else -1.0
	limpiar_curas_pendientes()
	cerrar_menu()


func _adoptar_jugador(jd: JugadorData) -> void:
	# Lo que se adopta ES lo tuyo desde ahora: una foto de la arena sacada antes (de otra partida) lo
	# pisaria al llegar al pueblo. Ver limpiar_mundo_heredado, que es donde paso.
	_foto_arena = {}
	var eq: Array = []
	for pj in jd.equipo:
		if pj is PersonajeData and eq.size() < PARTY_MAX:
			eq.append(pj)
	# OJO: antes esto hacia `return` con el equipo vacio, y ESO ERA PERDIDA DE DATOS. Se salia ANTES
	# de adoptar plantilla, dinero, bolsa y oficios, asi que te quedabas con el personaje y el dinero
	# del ULTIMO QUE GUARDO EL MUNDO. Mientras el equipo no podia vaciarse era inalcanzable; desde que
	# se puede dejar a cualquiera en casa, no. Ahora se adopta todo igual y solo se busca a alguien
	# que lleve el cuerpo, que es lo unico que de verdad faltaba.
	var sin_equipo: bool = eq.is_empty()

	plantilla.clear()
	for pj in jd.personajes:
		if pj is PersonajeData and not plantilla.has(pj):
			plantilla.append(pj as PersonajeData)
	for pj in eq:
		if not plantilla.has(pj):
			plantilla.append(pj)   # por si el .tres viniera descuadrado
	if sin_equipo:
		# El original si lo hay; si no, el primero que haya. lider() no vale aqui: aun no se ha
		# escrito `party` y rellenaria contra la plantilla de la partida anterior.
		var alguien: PersonajeData = null
		for pj in plantilla:
			if pj.es_original and String(pj.dueno) == jd.id:
				alguien = pj
				break
		if alguien == null and not plantilla.is_empty():
			alguien = plantilla[0]
		if alguien != null:
			eq.append(alguien)
			push_warning("[mundo] el JugadorData de %s venia sin equipo: baja %s" % [jd.id, alguien.nombre])
	# .assign() y NO `party = eq`: party es Array[PersonajeData] y eq es un Array pelado (viene de un
	# @export, que no puede llevar tipo de clase). Asignarlo directamente LANZA en Godot 4 y aborta
	# la funcion a media adopcion -- se queda el lider del que guardo, con el dinero del que guardo.
	party.assign(eq)
	lider_idx = clampi(jd.lider_pos, 0, maxi(0, eq.size() - 1))

	money = jd.dinero
	# Vale la lista de antes (un objeto por unidad) y la contada (montones de la base de datos o de la red).
	cristales.vaciar()
	cristales.anadir_lista(jd.crystals)
	bolsa.vaciar()
	bolsa.anadir_lista(jd.materiales)
	carbonera.vaciar()
	carbonera.anadir_lista(jd.carbon)
	_migrar_carbon()
	_restaurar_llama(jd.lampara_llama, jd.lampara_llama_total)
	consumables.clear()
	for ruta in jd.consumibles:
		var c: Resource = load(ruta)
		if c != null:
			consumables[c] = int(jd.consumibles[ruta])
	_cargar_cebo(jd.cebo)
	owned_mochilas.assign(jd.owned_mochilas)
	mochila_equipo = jd.equipped_mochila as BackpackData
	owned_tools.assign(jd.owned_tools)
	equipped_pico = jd.equipped_pico as ToolData
	equipped_hoz = jd.equipped_hoz as ToolData
	equipped_hacha = jd.equipped_hacha as ToolData
	equipped_cana = jd.equipped_cana as ToolData
	equipped_lampara = jd.equipped_lampara as ToolData
	equipped_cuchillo = jd.equipped_cuchillo as ToolData
	velocidad_combate = jd.velocidad_combate if jd.velocidad_combate > 0.0 else 1.0
	gacha_historial = jd.gacha_historial.duplicate(true)
	# MI INVENTARIO (lo no equipado). Por red ya llega registrado (jd_de_dict con registrar=true); esto es
	# para el que viene del disco. has() por referencia: lo ya registrado no se duplica.
	for it in jd.baul:
		if it is ArmorData:
			add_owned_armor(it as ArmorData)
		elif it is BackpackData:
			if not owned_mochilas.has(it):
				owned_mochilas.append(it as BackpackData)
		elif it is ToolData:
			if not owned_tools.has(it):
				owned_tools.append(it as ToolData)
		elif it is Resource:
			add_owned_weapon(it)
	# El libro del Pescador viaja CON LA PERSONA (como las herramientas): tus records son tuyos,
	# no del mundo en el que los sacaste.
	registro_pesca = (jd.registro_pesca as Dictionary).duplicate(true)
	lider().mezcla_exp = jd.mezcla_exp
	lider().metalurgia_exp = maxf(lider().metalurgia_exp, jd.metalurgia_exp)
	lider().peleteria_exp = jd.peleteria_exp
	lider().herreria_exp = jd.herreria_exp
	lider().carpinteria_exp = jd.carpinteria_exp
	lider().cocina_exp = jd.cocina_exp
	_migrar_metalurgia()
	materiales_vistos = jd.materiales_vistos.duplicate()
	pack_inicial_reclamado = jd.pack_inicial
	_devolver_farolillo_perdido()

	# DONDE SE QUEDO. La expedicion la resuelve quien carga la escena: si la mazmorra ya se cerro,
	# ese piso es de otro mapa (ver la nota de JugadorData.pos).
	current_floor = maxi(1, jd.current_floor)
	pos_cargada = jd.pos if jd.en_mazmorra else Vector2.INF

	# Las player_* leen al lider, que ahora es otro: hay que rederivar las visibles.
	_derivar_visible()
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
	if en_foto_de_arena() and not _sin_arena_en_curso:
		return _sin_arena(mi_jugador_data)
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	var en_mazmorra: bool = piso != null and not _muriendo and not _sin_arena_en_curso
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
	_foto_arena = {}   # la foto de la arena era de la partida anterior
	arena_activa = false
	var yo := PersonajeData.new()
	# ¿Era EL original? Se lee del save, NO se da por hecho. Clavarlo a true era lo que duplicaba la
	# marca cuando guardabas llevando en cabeza a un contratado (ver SaveData.player_es_original).
	yo.es_original = d.player_es_original
	# Su uid es el GUARDADO, no uno nuevo: es la misma persona que cerro el juego. Si el save es
	# anterior al uid viene vacio y se lo pone asegurar_uids() al final de esta funcion.
	yo.uid = d.player_uid
	plantilla = [yo]
	party = [yo]
	lider_idx = 0
	semilla_mundo = d.semilla_mundo
	# Un 0 = partida anterior a la epoca: estrena una (si no, todas las guardadas de antes seguirian
	# viendo el mismo reparto de siempre y pareceria que el cambio no hace nada).
	epoca_mazmorra = d.epoca_mazmorra
	if epoca_mazmorra == 0:
		renovar_epoca()
	player_nombre = d.nombre if d.nombre.strip_edges() != "" else NOMBRE_POR_DEFECTO
	player_color = d.color
	player_metalico = d.metalico
	player_color_alpha = d.color_alpha
	set_imagen_cuerpo(d.imagen)   # por el setter: hay que tirar la textura cacheada de la anterior
	# LAS PIEZAS DEL LIDER. Vacio = partida anterior a que esto se guardara: se deja el traje de serie
	# que ya trae el personaje, que es exactamente lo que se veia antes.
	if not d.player_aspecto.is_empty():
		lider().aspecto = d.player_aspecto.duplicate(true)

	ability_internal = d.ability_internal.duplicate()
	# VACIO = partida guardada antes de que existiera el campo: se iguala al interno, o sea, se
	# carga con todo consolidado, que es exactamente como se comportaba. No pierde nada.
	ability_consolidado = d.ability_consolidado.duplicate() if d.ability_consolidado else ability_internal.duplicate()
	player_level = d.player_level
	ability_base_nivel = d.ability_base_nivel.duplicate() if d.ability_base_nivel \
		else PersonajeData._cero_abilities()
	lider().asegurar_stats()   # una partida de antes de la Voluntad no trae su clave
	player_base_hp = d.player_base_hp
	player_base_attack = d.player_base_attack
	player_base_defense = d.player_base_defense
	player_base_magic = d.player_base_magic
	player_base_speed = d.player_base_speed
	player_base_mp = d.player_base_mp
	player_base_magia_factor = d.player_base_magia_factor
	player_base_crit = d.player_base_crit
	player_base_eficacia = d.player_base_eficacia
	player_base_resist_voluntad = d.player_base_resist_voluntad
	desarrollos_rango = d.desarrollos_rango.duplicate()
	pasivas_rng = (d.pasivas_rng as Dictionary).duplicate() if d.pasivas_rng != null else {}
	lider().pasivas_pendientes = (d.pasivas_pendientes as Dictionary).duplicate() \
		if d.pasivas_pendientes != null else {}
	lider().municion_cargada = (d.lider_municion_cargada as Dictionary).duplicate(true) \
		if d.lider_municion_cargada != null else {}
	guardianes_vencidos = d.guardianes_vencidos.duplicate()
	# Los efectos de los desarrollos se leen del RANGO en vivo (no hay interruptores que re-encender).
	player_current_hp = d.player_current_hp
	player_current_mp = d.player_current_mp
	money = d.money
	lider().mezcla_exp = d.mezcla_exp
	lider().metalurgia_exp = maxf(lider().metalurgia_exp, d.metalurgia_exp)
	lider().peleteria_exp = d.peleteria_exp
	lider().herreria_exp = d.herreria_exp
	lider().carpinteria_exp = d.carpinteria_exp
	lider().cocina_exp = d.cocina_exp
	_migrar_metalurgia()
	esquivas_exp = d.esquivas_exp
	hechizos_exp = d.hechizos_exp
	recitado_exp = d.recitado_exp
	dano_recibido_exp = d.dano_recibido_exp
	dano_infligido_exp = d.dano_infligido_exp
	dano_bloqueado_exp = d.dano_bloqueado_exp
	# DERIVAR y no actualizar_estado(): cargar la partida NO es descansar. Si esto consolidara,
	# guardar y volver a entrar seria un altar gratis desde cualquier sitio (y era justo lo que
	# pasaba: al llegar al altar ya tenias los numeros nuevos puestos y el boton no sumaba nada).
	_derivar_visible()
	pack_inicial_reclamado = d.pack_inicial
	velocidad_combate = d.velocidad_combate
	bosses_derrotados = d.bosses_derrotados.duplicate()
	# VACIO = partida de antes de que existiera la biblioteca. No hay nada que migrar: se arranca sin
	# ningun tomo leido, que es exactamente lo que era cierto en esa partida.
	biblioteca = d.biblioteca.duplicate() if d.biblioteca else {}
	# 0 = partida anterior al banner de novato: sus 30 tiradas estan intactas, que es lo justo.
	tiradas_novato = d.tiradas_novato
	# Igual que la biblioteca: vacio es una partida anterior al gacha, y empezar sin historial es la
	# verdad de esa partida.
	gacha_historial = d.gacha_historial.duplicate(true) if d.gacha_historial else []
	# El historial de recompra es de SESION: cargar partida no te devuelve el mostrador del
	# tendero tal y como lo dejaste hace tres dias.
	recompra.clear()

	# Vale la lista de antes (un objeto por unidad) y la contada (montones de la base de datos o de la red).
	cristales.vaciar()
	cristales.anadir_lista(d.crystals)
	bolsa.vaciar()
	bolsa.anadir_lista(d.materiales)
	carbonera.vaciar()
	carbonera.anadir_lista(d.carbon)
	_migrar_carbon()
	_restaurar_llama(d.lampara_llama, d.lampara_llama_total)
	baul.vaciar()
	baul.anadir_lista(d.almacen_materiales)
	bote_dinero = d.bote_dinero
	cofre_equipo = d.cofre_equipo.duplicate(true)
	cofre_consumibles = d.cofre_consumibles.duplicate(true)
	# El siguiente id del cofre, por encima del mayor guardado (evita colisiones al meter mas).
	_cofre_next_id = 1
	for e in cofre_equipo:
		_cofre_next_id = maxi(_cofre_next_id, int(e.get("id", 0)) + 1)
	# Los encargos, con el mismo cuidado del contador (los saves viejos traen la lista vacia).
	encargos = d.encargos.duplicate(true)
	_encargo_next_id = maxi(1, d.encargo_next_id)
	for e in encargos:
		_encargo_next_id = maxi(_encargo_next_id, int((e as Dictionary).get("id", 0)) + 1)
		# Los de antes del rework guardaban `tipos` de otro enum: se pasan a grupos aqui, una vez.
		Encargos.migrar(e as Dictionary)
	owned_weapons.assign(d.owned_weapons)
	owned_armor.assign(d.owned_armor)
	owned_mochilas.assign(d.owned_mochilas)

	equipped_main = d.equipped_main
	equipped_off = d.equipped_off
	equipped_casco = d.equipped_casco
	equipped_pecho = d.equipped_pecho
	equipped_manos = d.equipped_manos
	equipped_pantalones = d.equipped_pantalones
	equipped_botas = d.equipped_botas
	equip_meta = d.equip_meta.duplicate(true)
	# La mochila del GRUPO. En los saves de antes este campo llevaba la del lider, que era la que
	# marcaba la capacidad, asi que una partida vieja carga con la mochila correcta y sin migracion.
	# El equipped_mochila que quedara dentro de los PersonajeData guardados lo ignora Godot solo (el
	# @export ya no existe).
	mochila_equipo = d.equipped_mochila as BackpackData

	# Rearmamos item_meta con los MISMOS objetos que hay en el baul/equipo: Godot ha
	# conservado la identidad, asi que la espada equipada y la del baul siguen siendo una.
	item_meta.clear()
	for i in range(mini(d.meta_items.size(), d.meta_datos.size())):
		item_meta[d.meta_items[i]] = (d.meta_datos[i] as Dictionary).duplicate(true)

	# MIGRACION de la capacidad base de las mochilas. crear_item() hace base.duplicate(), asi que
	# cada mochila fabricada lleva su 'capacidad' CONGELADA dentro y se serializa asi al save: sin
	# esto, las mochilas de una partida vieja se quedarian con el valor con el que nacieron por
	# mucho que subamos el del .tres. Se les re-clava el de fabrica (el tier y la rareza siguen
	# saliendo de item_meta, que no se toca).
	var mo_base: BackpackData = mochila_base()
	if mo_base != null:
		for m in owned_mochilas:
			if m is BackpackData:
				(m as BackpackData).capacidad = mo_base.capacidad
		# La equipada deberia ser una de owned_mochilas (Godot conserva la identidad al cargar),
		# pero si alguna vez no lo fuera se quedaria con la capacidad vieja justo en la unica
		# mochila que se nota. Un renglon mas y deja de importar.
		if mochila_equipo != null:
			mochila_equipo.capacidad = mo_base.capacidad

	# MISMA MIGRACION PARA LO MAGICO de bastones y varitas: su amplificacion y su velocidad de recitado van
	# congeladas en cada copia, asi que un cambio de balance en baston.tres / varita.tres (15/09/2026: recitado
	# del baston 1.05 -> 0.85) no llegaria a las armas que ya tienes. Se re-clavan las de
	# su plantilla; tier, rareza y mejoras siguen en item_meta y no se tocan.
	# Y LA DEFENSA DE LAS ARMADURAS, por lo mismo (15/09/2026: defensa base 0.5 -> 1.1 y la escalera de
	# materiales cuero 1.0 / hierro 1.4 / hierro completo 1.8 / placas 2.2), y su durabilidad_mult (misma
	# escalera, 15/09/2026).
	# Y EL ATAQUE BASE DE LAS ARMAS cuerpo a cuerpo (15/09/2026: 3.0 -> 3.15, un +5%).
	for it in item_meta.keys():
		if it is WeaponData and not (it as WeaponData).es_magica:
			var ruta_w: String = ruta_base_de(it)
			var plantilla_w: Resource = load(ruta_w) if ruta_w != "" and ResourceLoader.exists(ruta_w) else null
			if plantilla_w is WeaponData:
				(it as WeaponData).ataque_base = (plantilla_w as WeaponData).ataque_base
			continue
		if it is ArmorData:
			var ruta_a: String = ruta_base_de(it)
			var plantilla_a: Resource = load(ruta_a) if ruta_a != "" and ResourceLoader.exists(ruta_a) else null
			if plantilla_a is ArmorData:
				(it as ArmorData).defensa_base = (plantilla_a as ArmorData).defensa_base
				(it as ArmorData).motion_def = (plantilla_a as ArmorData).motion_def
				(it as ArmorData).durabilidad_mult = (plantilla_a as ArmorData).durabilidad_mult
			continue
		if not ((it is WeaponData and (it as WeaponData).es_magica) or it is WandData):
			continue
		if it is WeaponData:
			_devolver_mejoras_melee_de_baston(it)
		var ruta_b: String = ruta_base_de(it)   # repara la ruta si la meta vieja no la trae
		var plantilla_m: Resource = load(ruta_b) if ruta_b != "" and ResourceLoader.exists(ruta_b) else null
		if plantilla_m != null and plantilla_m.get_script() == it.get_script():
			it.set("magic_amp", plantilla_m.get("magic_amp"))
			it.set("cast_vel_mult", plantilla_m.get("cast_vel_mult"))

	consumables.clear()
	for ruta in d.consumibles:
		var c: Resource = load(ruta)
		if c != null:
			consumables[c] = int(d.consumibles[ruta])
	_cargar_cebo(d.cebo)

	equipped_spells.assign(d.equipped_spells)
	# Los SABIDOS. Una partida anterior al reparto llega con esto vacio, y entonces hechizos_sabidos()
	# los reconstruye desde los equipados la primera vez que alguien pregunta (que es lo correcto:
	# antes esa lista era la unica y por tanto era la de "lo que sabe").
	lider().hechizos_aprendidos.assign(d.hechizos_aprendidos)
	# Habilidades del lider. Una partida anterior al maestro no trae estos campos y llega con los
	# defaults ([] / {}): eso es exactamente lo que queremos, porque habilidades_equipadas()
	# autorrellena el set con las `inicial` del arma que lleve puesta.
	lider().habilidades_aprendidas.assign(d.habilidades_aprendidas)
	lider().loadout_habilidades = d.loadout_habilidades.duplicate(true)
	# Los arboles (22/11). Una partida de antes llega sin ellos: vacios, que es no haber cogido nada.
	lider().nodos_elegidos = (d.nodos_elegidos as Dictionary).duplicate(true) if d.nodos_elegidos != null else {}
	lider().dominio = (d.dominio as Dictionary).duplicate(true) if d.dominio != null else {}
	lider().sin_mejoras = (d.sin_mejoras as Dictionary).duplicate(true) if d.sin_mejoras != null else {}
	lider().basico_arbol = (d.basico_arbol as Dictionary).duplicate(true) if d.basico_arbol != null else {}
	lider().basico_lineas = (d.basico_lineas as Dictionary).duplicate(true) if d.basico_lineas != null else {}
	lider().piso_hondo = maxi(1, int(d.piso_hondo))
	# El pity del lider, la otra punta de lo que se escribe a mano al guardar. Una partida anterior
	# al gacha llega con los tres a 0, que es empezar el pity de cero: correcto.
	lider().gacha_pity = d.player_gacha_pity.duplicate(true) if d.player_gacha_pity else {}
	lider().gacha_n50 = d.player_gacha_n50
	lider().gacha_n200 = d.player_gacha_n200
	lider().gacha_total = d.player_gacha_total
	# Si venia de una partida sin banners, sus contadores viejos se vuelcan AQUI, al cargar, y no la
	# primera vez que abra el maestro: asi el informe y cualquier otro que mire el pity ya lo ven bien.
	gacha_migrar_pity(lider())
	# HERRAMIENTAS. Baul + las tres equipadas, como instancias con su meta.
	#
	# MIGRACION de las partidas anteriores al 29/07: traen d.pico/hoz/hacha (rutas) y los campos
	# nuevos vacios. Se DESCARTAN a proposito, y no se pierde nada: la unica ruta que podian
	# contener era la de una de las tres basicas, porque en el juego no habia forma de conseguir
	# ninguna otra herramienta (ni tienda, ni forja, ni loot). Al quedarse en null, los getters
	# pico()/hoz()/hacha() devuelven esas mismas basicas.
	owned_tools.assign(d.owned_tools)
	equipped_pico = d.tool_pico as ToolData
	equipped_hoz = d.tool_hoz as ToolData
	equipped_hacha = d.tool_hacha as ToolData
	equipped_cana = d.tool_cana as ToolData
	equipped_lampara = d.tool_lampara as ToolData
	equipped_cuchillo = d.tool_cuchillo as ToolData
	registro_pesca = (d.registro_pesca as Dictionary).duplicate(true)
	# Una equipada que NO este en el baul es una herramienta huerfana: no se puede cambiar desde el
	# inventario (que lista owned_tools) y ademas se quedaria fuera del baul para siempre. Godot
	# conserva la identidad al cargar, asi que no deberia pasar; si pasa, se adopta.
	for eq in [equipped_pico, equipped_hoz, equipped_hacha, equipped_cana, equipped_lampara,
			equipped_cuchillo]:
		if eq != null and not owned_tools.has(eq):
			owned_tools.append(eq as ToolData)

	# Lo descubierto. Las partidas de antes de esto lo traen vacio, asi que se reconstruye de lo
	# que tengas encima o en el baul: si no, un veterano con el baul lleno de hierro abriria la
	# forja y no veria ni el hierro.
	materiales_vistos = d.materiales_vistos.duplicate()
	for lista in [bolsa.montones(), baul.montones()]:
		for it in lista:
			if it != null:
				descubrir((it as MaterialItem).data)

	current_floor = d.current_floor
	# CERRAR EL JUEGO YA NO CIERRA LA MAZMORRA (fase 4 de la BD, 07/10/2026, lo decidio el): vuelven
	# TODOS los pisos como los dejaste, con sus bichos y lo tirado, tambien si guardaste en el pueblo.
	# Antes solo volvia el piso que pisabas. Lo unico que la reinicia es MORIR (Game.morir_jugador).
	memoria_pisos = d.memoria_pisos.duplicate(true)
	mazmorra_persistente = d.mazmorra_persistente.duplicate(true)
	_migrar_sellos_a_reloj_de_pared()
	mapa_snapshot = d.mapa_snapshot.duplicate(true)
	mapa_trabajo = d.mapa_trabajo.duplicate(true)
	_vistas_baseline = d.vistas_baseline.duplicate(true)
	tiempo_mazmorra = d.tiempo_mazmorra
	bosses_sello = d.bosses_sello.duplicate()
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
		if pj is PersonajeData and not plantilla.has(pj):
			plantilla.append(pj as PersonajeData)
	# Rearmar party = companeros (en orden, sin el lider) + el lider metido en su hueco. yo ya esta
	# en party[0]: se vacia y se rellena con los companeros, cuidando dejar sitio para el lider.
	party.clear()
	for pj in d.equipo:
		if pj is PersonajeData and not party.has(pj) and party.size() < PARTY_MAX - 1:
			party.append(pj as PersonajeData)
			if not plantilla.has(pj):
				plantilla.append(pj as PersonajeData)   # por si el .tres viniera descuadrado
	var pos: int = clampi(d.lider_pos, 0, party.size())
	party.insert(pos, yo)
	lider_idx = pos
	# MUNDO COMPARTIDO: hasta aqui se ha cargado la partida "como siempre", o sea con los campos
	# planos del ULTIMO que guardo. Ahora es cuando cada uno se queda con LO SUYO: yo adopto mi
	# JugadorData (y el `yo` de arriba se descarta) y los demas se quedan aparcados intactos.
	# Va justo aqui, ANTES de _realinear_equip_meta(), a proposito: si se hiciera despues, el
	# equip_meta de los personajes adoptados quedaria desatado de item_meta y reparar una pieza no
	# se veria en la ficha (el bug que avisa el comentario de abajo).
	_adoptar_mundo_compartido(d)
	# Con el grupo ya montado y item_meta reconstruido, volver a atar equip_meta a item_meta: sin
	# esto, reparar una pieza no se refleja en inventario/ficha tras cargar (dos copias divergentes).
	_realinear_equip_meta()
	# El aguante del lider viaja en SU ficha (como el de los companeros), no en una variable aparte:
	# asi cambiar de piso o de escena no le rellena la barra. Aqui se le clava el guardado.
	yo.stamina = d.stamina
	# Los estados del LIDER: los compañeros ya los traen dentro de su PersonajeData (@export), pero
	# el que va en cabeza viaja en los campos planos. Va DESPUES de _adoptar_mundo_compartido, que es
	# quien decide quien es el lider de verdad en un mundo compartido.
	var l_est: PersonajeData = lider()
	if l_est != null:
		l_est.estados = d.player_estados.duplicate(true)
		l_est.estados_reloj = d.player_estados_reloj

	# Colas de poción a medias: fuera. Los ESTADOS se quedan (false): los platos de cocina duran 20
	# minutos reales y se guardan a proposito, asi que cargar no puede ser una forma de perderlos —
	# ni, del mismo modo, de curarse un veneno gratis.
	limpiar_curas_pendientes(false)
	cerrar_menu()   # sin menus abiertos Y con el arbol despausado: la escena nueva tiene que correr
	debug_panel_open = false
	# El aguante del que arranca. En un MUNDO COMPARTIDO el lider puede ser otro (el que se acaba de
	# adoptar), y el suyo viaja en SU ficha, como el de los acompañantes: el campo plano del save es
	# del ultimo que guardo y no tiene por que ser el mio. En una partida de un jugador lider() ES
	# `yo`, asi que esto vale exactamente lo mismo que antes.
	_stamina_cargada = lider().stamina if mundo_compartido else d.stamina
	# Los saves anteriores al uid traen el campo vacio (default del @export). Se rellena AQUI, con el
	# grupo y los jugadores del mundo ya montados, para que nadie se quede sin identificador estable.
	asegurar_uids()
	# Que haya EXACTAMENTE un original por dueño (los saves anteriores a player_es_original traen
	# cero o dos, ver la nota de ese campo). La sala no tiene plantilla que sanear: no se toca a nadie.
	if not sin_jugador:
		_sanear_originales()
	# Un ENCARGO que apunte a una pieza del cofre que ya no existe la dejaria bloqueada PARA SIEMPRE
	# (un cierre sucio basta). El barrido es barato y se hace en cada carga.
	_barrer_encargos_huerfanos()
	# Y lo que venciera con el juego CERRADO: corren por reloj real, asi que al volver puede haber
	# varios esperando. Se resuelven aqui, antes de que el jugador pise el pueblo.
	var listos: int = repasar_encargos()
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
	var afectados: Array = BOSSES.keys()
	# v2 (pasillos mas anchos, 09/10) cambia la forma de TODOS los pisos, no solo los de jefe.
	if d.trazado < 2:
		for dic in [memoria_pisos, mazmorra_persistente, mapa_snapshot, mapa_trabajo, _vistas_baseline]:
			for piso in (dic as Dictionary).keys():
				if not afectados.has(piso):
					afectados.append(piso)
		if d.en_mazmorra and not afectados.has(current_floor):
			afectados.append(current_floor)
	for piso in afectados:
		memoria_pisos.erase(piso)
		mazmorra_persistente.erase(piso)
		mapa_snapshot.erase(piso)
		mapa_trabajo.erase(piso)
		_vistas_baseline.erase(piso)
	if d.en_mazmorra and afectados.has(current_floor):
		print("[mazmorra] el piso ", current_floor, " se rehace con este build: sales al pueblo")
		forzar_pueblo_al_cargar = true
		current_floor = 1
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
	var pisos: int = _borrar_marcas_de_nodos(mapa_snapshot) + _borrar_marcas_de_nodos(mapa_trabajo)
	for p in mazmorra_persistente:
		var per: Dictionary = mazmorra_persistente[p]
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
	olvidar_conjuro_cargado()
	if es_arena():
		_caer_en_arena()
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
	olvidar_mazmorra()
	# Y PIERDES lo que cartografiaste esta expedicion: el mapa vuelve al baseline de cuando entraste.
	revertir_mapa_expedicion()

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
	guardar_mi_partida()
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

# ============================================================
#  EL REPARTO DE GRIMORIOS DEL GACHA
#
#  Cuando la Meditacion saca "grimorio de verdad" (el 10%), ESE 10% es el nuevo 100% y se reparte
#  aqui. Dos escalones, y el orden importa:
#
#    1) LA BANDA: cada rareza tiene su peso. Es lo que hace que Tormenta sea Tormenta.
#    2) DENTRO DE LA BANDA: a partes iguales entre los hechizos que haya.
#
#  Lo segundo es lo que hace que añadir un hechizo NO toque codigo: entra en su banda y el reparto
#  se recoloca solo. El dia que exista el segundo legendario, cada uno sale la mitad, sin tocar nada.
#
#  LEER LA TABLA CON CUIDADO: el peso es DE LA BANDA, no de cada hechizo. Una banda gorda con
#  muchos miembros da hechizos individuales mas raros que una banda flaca con uno solo. Para saber
#  lo que sale UN hechizo hay que dividir por cuantos son — es justo la cuenta que se hace mal a ojo
#  y por la que un legendario acaba sin sentirse legendario. El visor la hace por ti.
#
#  PROVISIONALES: estos cinco numeros estan puestos para que la mecanica se pueda probar y mirar.
#  Los buenos salen de la curva entera (cada cuanto meditas, cuanto cuesta), no de retocarlos aqui.
#  LA REGLA QUE NO SE PUEDE ROMPER: un hechizo de banda mas alta tiene que salir MENOS que uno de
#  banda mas baja. Suena obvio y no lo es, porque el peso es de la banda y hay que dividirlo entre
#  sus miembros: el primer reparto que se escribio aqui (raro 12 entre 5, epico 16 entre 3) hacia
#  que un RARO saliera la mitad que un EPICO. Con estos numeros, cada hechizo sale:
#
#    comun 15%  ·  poco comun 6,5%  ·  raro 3,6%  ·  epico 3%  ·  legendario 2%
#
#  El visor comprueba esa monotonia en cada pasada, asi que si tocas un peso y rompes el orden, te
#  enteras ahi y no tres semanas despues jugando.
const PESO_RAREZA_GRIMORIO := {
	Upgrades.Rareza.COMUN: 45.0,
	Upgrades.Rareza.POCO_COMUN: 26.0,
	Upgrades.Rareza.RARO: 18.0,
	Upgrades.Rareza.EPICO: 9.0,
	Upgrades.Rareza.LEGENDARIO: 2.0,
	# MITICO: el techo por encima del legendario.
	#
	# HAY DOS FORMAS DE LEER ESTA TABLA Y CONVIENE NO MEZCLARLAS:
	#   POR BANDA    - cada cuanto sale un mitico DE LOS QUE SEA. Es 0,6 contra los 2,0 de la banda
	#                  legendaria: tres veces mas raro. Es lo que se SIENTE al tirar ("me ha salido
	#                  un mitico"), y por eso es la que manda para el gacha.
	#   POR HECHIZO  - cuanto cuesta ESTE mitico contra ESTE legendario. Depende de entre cuantos se
	#                  reparte cada banda, asi que se mueve sola cada vez que se añade un hechizo.
	#
	# Se bajo a 0.33 mirando solo la segunda —al entrar el tercer legendario, 0,66 por legendario
	# contra 0,60 el mitico parecia un empate— y fue una sobrecorreccion: por banda seguia siendo
	# tres veces mas raro y ya estaba bien. Vuelve a 0.6.
	#
	# LA LECCION: al tocar estos pesos, mira LAS DOS COLUMNAS de la tabla del visor. Comparar la de
	# uno con la del otro lleva a arreglar algo que no estaba roto.
	Upgrades.Rareza.MITICO: 0.6,
}

# LO QUE SE MULTIPLICA EL PESO DE UN HECHIZO QUE EL LECTOR YA SE SABE.
#
# Baja, pero NUNCA a cero: en un gacha se pierde, y un gacha que nunca repite deja de ser un gacha.
# Ademas un repetido no es basura — se guarda en el baul y se lo estudia otro del grupo.
#
# VA POR PERSONAJE, no por grupo, y eso NO es un detalle: si contara lo que sabe el grupo, un
# personaje NUEVO no podria conseguir magias nunca. El grupo ya se las sabe todas, todo estaria
# penalizado, y el recien llegado se quedaria pelado justo cuando no sabe nada. Por personaje, el
# que acaba de entrar medita con la tabla limpia.
#
# PROVISIONAL, como los pesos de arriba.
const GRIMORIO_SABIDO_MULT := 0.25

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


# EL PESO DE CADA HECHIZO en el sorteo del grimorio, ya con el sesgo del que lo va a leer aplicado.
# Devuelve {SpellData: peso}; quien sortee solo tiene que tirar una ruleta con estos pesos.
#
# 'pool' son los hechizos que PUEDEN salir (los que tienen grimorio). Se pasa como parametro y no se
# lee de una lista de aqui dentro a proposito: asi esta cuenta —que es la que se equivoca en
# silencio— se puede probar con un pool de mentira, y de donde salen los libros de verdad es
# problema de quien llame.
#
# LA CUENTA, en el orden que importa:
#   1) el peso de la BANDA se reparte a partes iguales entre los de esa banda que esten en el pool
#   2) y DESPUES se le aplica el sesgo al que el lector ya se sabe
#
# El orden no es cosmetico. Al reves —sesgar primero y repartir despues— un comun sabido acabaria
# saliendo mas que un epico nuevo, porque el reparto le devolveria el peso que el sesgo le quito.
#
# Una banda VACIA no reparte nada: su peso no se regala a las demas, simplemente ese trozo de la
# ruleta no existe y todo lo demas sube en proporcion al normalizar. Es lo que hace que meter el
# primer legendario cambie el reparto sin tocar ningun numero.
func pesos_grimorio(pool: Array, pj: PersonajeData = null) -> Dictionary:
	var p: PersonajeData = pj if pj != null else lider()
	# Cuantos hay en cada banda: hace falta ANTES de repartir, porque el peso de uno es el de su
	# banda partido por cuantos la comparten.
	var por_banda := {}
	for s in pool:
		if s == null:
			continue
		var r: int = int(s.rareza)
		por_banda[r] = int(por_banda.get(r, 0)) + 1
	var sabidos: Array = hechizos_sabidos(p) if p != null else []
	var out := {}
	for s in pool:
		if s == null:
			continue
		var r2: int = int(s.rareza)
		var peso_banda: float = float(PESO_RAREZA_GRIMORIO.get(r2, 0.0))
		var cuantos: int = int(por_banda.get(r2, 1))
		var w: float = peso_banda / float(maxi(1, cuantos))
		if sabidos.has(s):
			w *= GRIMORIO_SABIDO_MULT
		out[s] = w
	return out


# Lo mismo pero en PROBABILIDAD (suman 1.0). Es lo que hay que mirar para juzgar la tabla: los pesos
# crudos no se pueden comparar entre si sin normalizar, y es justo ahi donde se cuela el error de
# creer que una banda gorda da hechizos raros.
func probs_grimorio(pool: Array, pj: PersonajeData = null) -> Dictionary:
	var pesos: Dictionary = pesos_grimorio(pool, pj)
	var total: float = 0.0
	for s in pesos:
		total += float(pesos[s])
	var out := {}
	if total <= 0.0:
		return out
	for s in pesos:
		out[s] = float(pesos[s]) / total
	return out


# Saca UN hechizo del pool con esos pesos. El rng se pasa de fuera para que el sorteo sea
# reproducible (y para que en multijugador lo pueda tirar el host con su semilla).
func sortear_grimorio(pool: Array, rng: RandomNumberGenerator,
		pj: PersonajeData = null) -> SpellData:
	var pesos: Dictionary = pesos_grimorio(pool, pj)
	var total: float = 0.0
	for s in pesos:
		total += float(pesos[s])
	if total <= 0.0:
		return null
	var t: float = rng.randf() * total
	# El ultimo se devuelve por descarte si los redondeos dejan a t justo en el borde: sin esto,
	# una de cada muchisimas tiradas se caia por el final del bucle y devolvia null.
	var ultimo: SpellData = null
	for s in pesos:
		ultimo = s
		t -= float(pesos[s])
		if t <= 0.0:
			return s
	return ultimo


# ¿Se ha leido ya este tocho en esta partida?
func tomo_leido(id: StringName) -> bool:
	return id != &"" and bool(biblioteca.get(id, false))


# Cuantos tochos distintos llevas leidos (para el "12 de 30" de la biblioteca).
func tomos_leidos() -> int:
	return biblioteca.size()


# ¿Este tocho te aporta ALGO todavia? Lo usa el GACHA de la Meditacion para no entregar relleno que
# ya te has leido: si el texto ya lo tienes, el libro no es un premio, es basura que ocupa sitio —
# asi que ni se te da, y el gacha vuelve a tirar.
#
# El de SABIDURIA siempre aporta, aunque lo tengas: lo que da es la excelia, no el texto.
#
# Vive aqui, y no dentro del gacha, porque lo miran DOS sitios (el reparto y el boton de leer del
# inventario) y el dia que dejaran de decir lo mismo tendrias un libro que se te entrega y que
# luego no se deja abrir.
# SOLO el relleno se descarta. Los otros dos SIEMPRE valen, y por motivos distintos, asi que van
# escritos uno a uno en vez de en una condicion apretada:
#   - GRIMORIO: aunque tu personaje se sepa el hechizo, el libro sirve para que se lo estudie OTRO
#     del grupo. Por eso no se gasta al intentarlo dos veces: se guarda en el baul.
#   - SABIDURIA: lo que da es la excelia, y esa se cobra cada vez que se lee.
#   - RELLENO: todo lo que tenia era el texto. Leido una vez, ya no es un premio.
# APUNTAR UN TOMO EN LA BIBLIOTECA, y avisar a la sesion EN EL MOMENTO si hay partida en red.
#
# LA BIBLIOTECA ES COMUN MIENTRAS JUGAIS JUNTOS: lo que lea cualquiera queda leido para todos. Es una
# estanteria compartida -- si tu hermano ya se ha leido el del kebab, el texto esta desbloqueado y no
# tiene sentido que a ti te lo siga dando el gacha.
#
# EL AVISO VA AL INSTANTE, no al guardar: en una sesion de dos horas, esperar al guardado significa
# que los dos os pasais la tarde recibiendo los mismos libros que el otro ya leyo.
#
# Es la UNICA puerta para escribir en la biblioteca. Escribir 'biblioteca[id] = true' a pelo por ahi
# funciona en solitario y falla SOLO en multi -- que es la clase de fallo que no se ve hasta que
# alguien juega acompañado (ver snapshot-mapa-campo-a-campo: lo mismo, otro campo).
func apuntar_en_biblioteca(id: StringName) -> void:
	if id == &"":
		return
	biblioteca[id] = true
	if Net.activo:
		Net.hogar.apuntar_tomo_en_la_sesion(id)


func tocho_aporta_algo(c: ConsumableData) -> bool:
	if c == null:
		return false
	if not c.en_biblioteca():
		return true          # ni tocho ni grimorio: esta regla no va con el
	if c.es_grimorio() or c.es_tomo_sabio():
		return true
	return not tomo_leido(c.tomo_id)


# ============================================================
#  EL GACHA DE LA MEDITACION
#
#  Pagas y el azar decide: la magia se GANA, no se compra. Por eso los grimorios salieron de la
#  tienda — poder elegir el hechizo que te falta con dinero vaciaba de sentido todo esto.
#
#  UNA TIRADA ES DOS SORTEOS ENCADENADOS, y conviene no mezclarlos:
#    1) QUE CLASE de libro cae -- grimorio / tomo de sabiduria / relleno, con el reparto de abajo.
#    2) SI ES GRIMORIO, cual: eso ya lo sabe hacer sortear_grimorio() con el sesgo del que medita.
#  El pity solo toca el PRIMERO: fuerza que salga grimorio, y ademas de una banda minima.
# ============================================================

# Lo que cuesta meditar. La x10 lleva descuento: PAGAS 9 Y LLEVAS 10. No es solo comodidad como en
# los gachas de los que copiamos la pantalla, es un empujon a ahorrar y tirar de golpe.
const GACHA_PRECIO := 2000
const GACHA_PRECIO_X10 := 18000


# ============================================================
#  LOS BANNERS
#
#  Tres ruletas con temas distintos, y la tabla de abajo es TODO lo que las separa: no hay un solo
#  `if banner == ...` en el sorteo. El dia que entre el cuarto es una fila mas aqui.
#
#  EL REPARTO DEL CATALOGO NO ESTA ESCRITO A MANO, y eso es lo mejor que tiene: sale de preguntarle
#  a cada hechizo si es una imbuicion (imbue_tipo > 0). Con esa sola regla cuadra el reparto entero
#  que se pidio -- 1 mitico, 2+ legendarios y 4+ epicos por banner -- sin una lista de nombres que
#  se quede desfasada en cuanto alguien añada un hechizo:
#
#    RARO Y POR DEBAJO  van a los DOS banners grandes (son el fondo comun: los filos elementales,
#                       Fortaleza, Debilidad y todo el ataque de entrada).
#    EPICO Y POR ENCIMA se parte: las imbuiciones a su banner y el resto al de ataque.
#
#  Y EL DE NOVATO es el mismo catalogo con un techo: nada por encima de epico.
# ============================================================

# Hasta que rareza reparte el fondo COMUN a los dos banners grandes. Por debajo de epico no hay
# suficientes hechizos de cada familia como para llenar dos ruletas, y ademas los hechizos de
# entrada no son "de un tema": los quiere el que va a por magia igual que el que va a por mantos.
const BANNER_CORTE_TEMA := Upgrades.Rareza.EPICO

const BANNER_NOVATO := 0
const BANNER_ATAQUE := 1
const BANNER_IMBUICIONES := 2

# 'imbuiciones': null = le da igual (entra todo) | true = solo imbuiciones | false = todo menos.
# 'tope': rareza maxima que puede salir (-1 = sin tope).
# 'cupo': tiradas MAXIMAS en todo el mundo (0 = sin limite). Ver Game.tiradas_novato.
# 'pity': {rareza_garantizada: cada cuantas tiradas}. El novato no lleva: su unico garantizado es el
#         de la ultima tirada del cupo, que no es un contador que se reinicia sino un final.
# 'gratis': las N PRIMERAS tiradas DEL MUNDO no se cobran (0 = ninguna).
# 'gratis_garantiza': y ademas aseguran grimorio de esa rareza O MEJOR (-1 = no aseguran nada).
#         COMUN (0) es "un grimorio, el que sea": es justo lo que se quiere en la de bienvenida --
#         que salga MAGIA y no un tocho de relleno --, sin prometer banda ninguna.
const BANNERS := [
	{
		"id": &"novato", "nombre": "El primer umbral",
		"precio": 500, "precio_x10": 4500,
		"imbuiciones": null, "tope": Upgrades.Rareza.EPICO,
		"cupo": 30, "cupo_garantiza": Upgrades.Rareza.RARO,
		"gratis": 1, "gratis_garantiza": Upgrades.Rareza.COMUN,
		"pity": {},
	},
	{
		"id": &"ataque", "nombre": "La hora del eclipse",
		"precio": GACHA_PRECIO, "precio_x10": GACHA_PRECIO_X10,
		"imbuiciones": false, "tope": -1,
		"cupo": 0, "cupo_garantiza": -1,
		"pity": {Upgrades.Rareza.EPICO: 50, Upgrades.Rareza.LEGENDARIO: 100,
			Upgrades.Rareza.MITICO: 200},
	},
	{
		"id": &"imbuiciones", "nombre": "El prisma roto",
		"precio": GACHA_PRECIO, "precio_x10": GACHA_PRECIO_X10,
		"imbuiciones": true, "tope": -1,
		"cupo": 0, "cupo_garantiza": -1,
		"pity": {Upgrades.Rareza.EPICO: 50, Upgrades.Rareza.LEGENDARIO: 100,
			Upgrades.Rareza.MITICO: 200},
	},
]


# La ficha de un banner por su indice, con el de ataque de red de seguridad: un indice fuera de
# rango tiene que devolver una ruleta que funcione, no petar la pantalla del maestro.
func banner(i: int) -> Dictionary:
	return BANNERS[i] if i >= 0 and i < BANNERS.size() else BANNERS[BANNER_ATAQUE]


# ------------------------------------------------------------
#  LAS TIRADAS GRATIS (la de bienvenida)
#
#  Las N primeras tiradas del banner de novato no se cobran, y ademas garantizan grimorio. Es el
#  anzuelo: el que entra por primera vez ve MAGIA cayendo antes de gastar una moneda.
#
#  SON DEL MUNDO, no del personaje ni de la sesion, y por el mismo motivo que el cupo: se cuentan con
#  el MISMO contador (tiradas_novato). Si fueran por personaje, cuatro compañeros darian cuatro
#  bienvenidas y en un mundo compartido se repartiria la gente el regalo. La primera tirada del mundo
#  es gratis; punto.
#
#  Y POR ESO ESTAS DOS CUENTAS RECIBEN 'ya' -- las tiradas ya gastadas del cupo ANTES de la tanda --
#  en vez de mirarlo por su cuenta: quien tira es el unico que sabe si el host se las acaba de
#  conceder o no (ver maestro_menu._cupo_concedido), igual que pasa con el garantizado de despedida.
# ------------------------------------------------------------

# Cuantas de las 'cuantas' tiradas de una tanda caen dentro de las gratis.
func gacha_gratis_en_tanda(i: int, ya: int, cuantas: int) -> int:
	var n: int = int(banner(i).get("gratis", 0))
	if n <= 0:
		return 0
	return clampi(n - ya, 0, cuantas)


# LO QUE CUESTA UNA TANDA, con las gratis ya descontadas. Es el unico sitio donde se calcula un
# precio de meditacion: la pantalla lo usa para el texto del boton Y para cobrar, asi que el numero
# que se lee y el que se paga no pueden separarse.
#
# EL DESCUENTO DEL PACK SOLO SI SE PAGAN LAS DIEZ. Con el cupo corto (quedan 3) o con una gratis
# dentro se cobra a precio suelto: el "pagas 9 y llevas 10" es por llevarse las diez.
func gacha_precio_tanda(i: int, ya: int, cuantas: int) -> int:
	var b: Dictionary = banner(i)
	var pagan: int = cuantas - gacha_gratis_en_tanda(i, ya, cuantas)
	if pagan <= 0:
		return 0
	if pagan >= 10:
		return int(b["precio_x10"])
	return int(b["precio"]) * pagan


# EL GARANTIZADO SUELTO de la tirada numero 'num' DEL MUNDO en este banner, o -1 si esa no lleva.
# Son dos: la de bienvenida (las primeras) y la de despedida (la que cierra el cupo). Si una tirada
# fuera las dos cosas -- un banner de una sola tirada --, manda la mejor.
func gacha_garantia_suelta(i: int, num: int) -> int:
	var b: Dictionary = banner(i)
	var out: int = -1
	var cupo: int = int(b.get("cupo", 0))
	if cupo > 0 and num >= cupo:
		out = int(b.get("cupo_garantiza", -1))
	var gratis: int = int(b.get("gratis", 0))
	if gratis > 0 and num >= 1 and num <= gratis:
		out = maxi(out, int(b.get("gratis_garantiza", -1)))
	return out


# QUE HECHIZOS ENTRAN en un banner. 'todos' es el catalogo entero (los que tienen grimorio); lo pasa
# la pantalla, igual que hace pesos_grimorio, para que esta cuenta se pueda probar con un pool de
# mentira.
func pool_banner(todos: Array, i: int) -> Array:
	var b: Dictionary = banner(i)
	var tope: int = int(b.get("tope", -1))
	var quiere = b.get("imbuiciones", null)
	var out: Array = []
	for s in todos:
		if s == null:
			continue
		var r: int = int(s.rareza)
		if tope >= 0 and r > tope:
			continue
		# Por debajo del corte no hay tema que valga: el fondo comun es de los dos.
		if quiere != null and r >= BANNER_CORTE_TEMA and (int(s.imbue_tipo) > 0) != bool(quiere):
			continue
		out.append(s)
	return out

# EL REPARTO de que clase de libro cae. Suman 1.0; el relleno es lo que sobra y por eso no tiene
# constante propia (una tercera constante se quedaria descuadrada el dia que se toque otra).
const GACHA_P_GRIMORIO := 0.10
const GACHA_P_TOMO_SABIO := 0.25

# ------------------------------------------------------------
#  EL PITY. LEE ESTO ENTERO ANTES DE TOCARLO.
#
#  TRES escalones por banner, cada uno con SU contador (ver BANNERS[i].pity):
#     50 tiradas -> grimorio EPICO O MEJOR
#    100 tiradas -> grimorio LEGENDARIO O MEJOR
#    200 tiradas -> grimorio MITICO
#
#  Con esos tres, el que llega a 200 tiradas en un banner tiene ya TODOS sus epicos y legendarios:
#  esa es la promesa de la que salen los numeros, y no al reves.
#
#  LA REGLA QUE SE IMPLEMENTA MAL POR DEFECTO, y es deliberada:
#
#      EL CONTADOR CUENTA TIRADAS, NO "TIRADAS DESDE EL ULTIMO EPICO".
#
#  Que te salga un epico por suerte en la tirada 30 NO cancela ni retrasa el garantizado de la 50:
#  te llevas los dos. El contador se reinicia UNICAMENTE cuando el pity dispara, nunca por un golpe
#  de suerte. Casi todos los gachas hacen lo contrario (resetean al acertar), asi que este es
#  exactamente el sitio donde alguien "arreglaria" el codigo de memoria y lo rompería sin que
#  saltase ningun test: seguiria dando epicos, solo que menos.
#
#  Y LA SEGUNDA REGLA, que es la que faltaba y se vio jugando:
#
#      CUANDO VENCEN VARIOS A LA VEZ, SE COBRAN TODOS. NINGUNO SE PIERDE.
#
#  En la tirada 200 vencen los tres de golpe. El codigo viejo era un if/elif: se quedaba con el mas
#  alto y tiraba los demas. Se llego a la 200 con una x10 y cayo la legendaria sola, sin la epica que
#  tambien tocaba, y desde fuera parecia mala suerte. Ahora el mejor se resuelve en esta tirada y los
#  otros se APUNTAN EN LA COLA (PersonajeData.gacha_pity[banner].cola), que se cobra en las tiradas
#  siguientes -- las del mismo x10 si las hay, y si tiraste de x1, las de mañana. Se guarda con la
#  partida a proposito: un garantizado ganado no caduca al cerrar el juego.
# ------------------------------------------------------------

# El orden en que se cobran los escalones cuando vencen varios: SIEMPRE lo mejor primero. Aqui no se
# ordena por el numero de tiradas (100, 200...) sino por la RAREZA, que es lo que le importa al que
# mira la carta. Si algun dia un banner pusiera el mitico a menos tiradas que el legendario, esto
# seguiria dando primero el mitico, que es lo correcto.
func _pity_por_rareza(pity: Dictionary) -> Array:
	var rs: Array = pity.keys()
	rs.sort()
	rs.reverse()
	return rs

# Cuantas entradas del historial se guardan. Se corta por arriba porque el historial va en el
# SaveData: sin tope, una partida de mil tiradas se lleva mil diccionarios en cada guardado.
const GACHA_HISTORIAL_MAX := 200

# Lo ultimo que ha salido, LO MAS NUEVO PRIMERO. Ver SaveData.gacha_historial para la forma de cada
# entrada y para por que es una lista suelta y no una por personaje.
var gacha_historial: Array = []


# EL ESTADO DEL PITY de un personaje en un banner, creandolo si es su primera vez. Devuelve el
# diccionario DE DENTRO (por referencia), asi que quien lo pida puede escribir en el.
#
# La clave del contador es la RAREZA garantizada y no el numero de tiradas ("n50"): asi cambiar un
# escalon de 50 a 40 en la tabla de BANNERS no deja huerfano el contador de nadie.
func gacha_estado(p: PersonajeData, i: int) -> Dictionary:
	var id: StringName = StringName(banner(i).get("id", &"ataque"))
	if not p.gacha_pity.has(id):
		p.gacha_pity[id] = {"n": {}, "cola": []}
	var d: Dictionary = p.gacha_pity[id]
	# Los saves viejos pueden traer el dict sin alguna de las dos claves.
	if not d.has("n"):
		d["n"] = {}
	if not d.has("cola"):
		d["cola"] = []
	return d


# MIGRACION de las partidas anteriores a los banners: los dos contadores planos que habia se vuelcan
# al banner de ATAQUE, que es el que era. Se hace una sola vez (en cuanto hay entrada, ya no vuelve a
# entrar) y deja los viejos a cero para que no se pueda cobrar dos veces.
#
# El de 200 tiradas era de LEGENDARIO y ahora ese escalon esta en 100, asi que lo que llevara
# acumulado puede pasarse de la raya: no se recorta a proposito, y el que venia con 180 tiradas
# encima cobra su legendario en la siguiente. Le debiamos una.
func gacha_migrar_pity(p: PersonajeData) -> void:
	if p == null or p.gacha_pity.has(&"ataque"):
		return
	if p.gacha_n50 <= 0 and p.gacha_n200 <= 0:
		return
	var d: Dictionary = gacha_estado(p, BANNER_ATAQUE)
	d["n"][Upgrades.Rareza.EPICO] = p.gacha_n50
	d["n"][Upgrades.Rareza.LEGENDARIO] = p.gacha_n200
	print("[gacha] pity migrado a banners: %s traia %d/%d" % [p.nombre, p.gacha_n50, p.gacha_n200])
	p.gacha_n50 = 0
	p.gacha_n200 = 0


# Cuantas tiradas le faltan a este personaje para cada garantizado DE ESTE BANNER. Devuelve
# {rareza: tiradas_que_faltan}: es lo que pinta la pantalla, y sale de aqui para que el numero de la
# UI no pueda desviarse del que usa el sorteo.
#
# Lo que hay en la COLA cuenta como "la siguiente" (0 tiradas): ya esta ganado y cae en cuanto tires.
func gacha_pity_restante(pj: PersonajeData = null, i: int = BANNER_ATAQUE) -> Dictionary:
	var p: PersonajeData = pj if pj != null else lider()
	gacha_migrar_pity(p)
	var d: Dictionary = gacha_estado(p, i)
	var cola: Array = d["cola"]
	var out := {}
	for r in banner(i).get("pity", {}):
		var cada: int = int(banner(i)["pity"][r])
		out[r] = 0 if cola.has(r) else maxi(0, cada - int((d["n"] as Dictionary).get(r, 0)))
	return out


# El pool de grimorios de una rareza minima. Es lo unico que hace falta para aplicar el pity:
# sortear_grimorio() ya recibe el pool por parametro, asi que un garantizado no es un camino aparte
# del sorteo —con su propio bug esperando— sino el MISMO sorteo con menos candidatos.
func _pool_desde_rareza(pool: Array, minimo: int) -> Array:
	var out: Array = []
	for s in pool:
		if s != null and int(s.rareza) >= minimo:
			out.append(s)
	return out


# UNA TIRADA. Devuelve un diccionario con lo que ha caido, o {} si no habia nada que dar.
#   {"item": ConsumableData, "spell": SpellData|null, "pity": int}
# 'pity' es 0 (tirada normal), GACHA_PITY_EPICO o GACHA_PITY_LEGENDARIO: la pantalla lo usa para
# marcar la carta como garantizada.
#
# NO COBRA Y NO ENTREGA NADA: solo decide. Cobrar es de quien llama (asi la x10 cobra una vez), y
# entregar tambien, para que esto se pueda tirar diez mil veces en un visor sin tocar la partida.
func tirar_meditacion(pj: PersonajeData, rng: RandomNumberGenerator,
		pool_grimorios: Array, pool_tochos: Array, i: int = BANNER_ATAQUE,
		garantiza_min: int = -1) -> Dictionary:
	var p: PersonajeData = pj if pj != null else lider()
	gacha_migrar_pity(p)
	var b: Dictionary = banner(i)
	var d: Dictionary = gacha_estado(p, i)
	var cuenta: Dictionary = d["n"]
	var cola: Array = d["cola"]

	# 1) SE CUENTA LA TIRADA ANTES DE NADA. TODOS los contadores suben SIEMPRE, pase lo que pase
	# despues: es lo que hace que el pity sea un suelo por tiradas y no por sequia.
	p.gacha_total += 1
	for r in b.get("pity", {}):
		cuenta[r] = int(cuenta.get(r, 0)) + 1

	# 2) ¿QUE GARANTIZADOS VENCEN? Pueden vencer VARIOS en la misma tirada (en la 200 vencen los
	# tres), y aqui esta la diferencia con la version vieja: los que vencen se apuntan TODOS en la
	# cola. Reiniciar el contador de un escalon que vence es correcto aunque su premio se cobre tres
	# tiradas mas tarde -- lo que cuenta es que la deuda ya esta anotada.
	for r in _pity_por_rareza(b.get("pity", {})):
		if int(cuenta.get(r, 0)) >= int(b["pity"][r]):
			cuenta[r] = 0
			cola.append(r)

	# 3) UN GARANTIZADO SUELTO que pone quien llama. Es como entra el de la ULTIMA tirada del cupo del
	# novato: esa no es un contador que se reinicie, es un final, y ademas depende de un numero DEL
	# MUNDO (tiradas_novato) que aqui no se puede mirar. Si esta funcion lo consultara, en una x10
	# valdria lo mismo en las diez llamadas y regalaria diez garantizados en vez de uno. Quien tira
	# sabe cual de sus diez es la del final; esta funcion no tiene por que.
	if garantiza_min >= 0:
		cola.append(garantiza_min)

	# 4) EL PREMIO. Si hay algo en la cola se cobra LO MEJOR (la cola no esta ordenada: en la misma
	# tirada se apuntan de mejor a peor, pero una de x1 deja mezclas de tandas distintas).
	var pity: int = -1
	var c: ConsumableData = null
	if not cola.is_empty():
		var mejor: int = cola[0]
		for r in cola:
			if int(r) > mejor:
				mejor = int(r)
		cola.erase(mejor)
		pity = mejor
		c = _gacha_grimorio(rng, pool_grimorios, p, mejor)
		# Si no existe ni un grimorio de esa banda (un pool a medio montar, o un banner con techo),
		# el garantizado no se pierde: baja a lo mejor que haya. Antes que tragarse la tirada, dar de
		# menos.
		if c == null:
			c = _gacha_grimorio(rng, pool_grimorios, p, -1)
	else:
		c = _gacha_normal(rng, pool_grimorios, pool_tochos, p)
	if c == null:
		return {}
	# 'pity' es la RAREZA garantizada, no el numero de tiradas: es lo que la pantalla necesita para
	# marcar la carta y decir DE QUE era el garantizado. -1 (y no 0) significa "tirada limpia",
	# porque 0 es COMUN y algun dia un banner podria garantizar justo eso.
	return {"item": c, "spell": c.spell, "pity": pity}


# El sorteo de una tirada CORRIENTE: primero que clase de libro, y si toca grimorio, cual.
func _gacha_normal(rng: RandomNumberGenerator, pool_grimorios: Array, pool_tochos: Array,
		p: PersonajeData) -> ConsumableData:
	var t: float = rng.randf()
	if t < GACHA_P_GRIMORIO:
		var g: ConsumableData = _gacha_grimorio(rng, pool_grimorios, p, -1)
		if g != null:
			return g
	elif t < GACHA_P_GRIMORIO + GACHA_P_TOMO_SABIO:
		var s: ConsumableData = _gacha_tocho(rng, pool_tochos, true)
		if s != null:
			return s
	# EL RELLENO, y el de por descarte si lo de arriba se quedo sin candidatos.
	#
	# ESTE DESCARTE YA CASI NO SE USA, y conviene saber por que estaba ahi: cuando el gacha filtraba
	# los libros ya leidos, un jugador con todas las curiosidades leidas no tenia NINGUNA que recibir
	# y la tirada se caia aqui, al tomo de sabiduria. O sea que el 65% de curiosidades se convertia en
	# sabiduria en silencio, con la tabla de probabilidades prometiendo otra cosa al lado. Ese filtro
	# se quito (ver _gacha_tocho); esto solo salta ya si el pool no trae curiosidades siquiera.
	var r: ConsumableData = _gacha_tocho(rng, pool_tochos, false)
	return r if r != null else _gacha_tocho(rng, pool_tochos, true)


# Saca el CONSUMIBLE del grimorio de un hechizo sorteado. La rareza minima es para el pity.
func _gacha_grimorio(rng: RandomNumberGenerator, pool: Array, p: PersonajeData,
		minimo: int) -> ConsumableData:
	var candidatos: Array = pool if minimo < 0 else _pool_desde_rareza(pool, minimo)
	if candidatos.is_empty():
		return null
	var s: SpellData = sortear_grimorio(candidatos, rng, p)
	if s == null:
		return null
	# Por _Libros (preload) y NO por el class_name Libros: libros.gd lo GENERA
	# tools/generar_tochos.gd, y un class_name recien generado no esta en la cache de clases de
	# Godot hasta que se abre el editor -- o sea que por linea de comandos, que es como corren los
	# visores, esto reventaria.
	for ruta in _Libros.GRIMORIOS:
		var c: ConsumableData = load(ruta) as ConsumableData
		if c != null and c.spell == s:
			return c
	return null


# Un tocho al azar entre los que valen. 'sabio' elige la familia: los de sabiduria (los que sueltan
# excelia magica) o los de relleno. Los de relleno YA LEIDOS no entran, que es la regla de
# tocho_aporta_algo: un texto que ya tienes no es un premio.
#
# AQUI NO SE FILTRA POR "YA LEIDO", Y ESO ES UN ARREGLO, NO UN OLVIDO.
#
# Antes se saltaba los que no aportaban nada (tocho_aporta_algo), y el efecto era demoledor en cuanto
# el jugador se leia las curiosidades: como no quedaba ninguna que dar, la tirada se caia al tomo de
# sabiduria por descarte. Resultado, EL 65% DE CURIOSIDADES SE CONVERTIA EN SABIDURIA -- en una
# partida real salieron trece paginas de historial casi sin una sola curiosidad, con el reparto que
# la pantalla de probabilidades seguia prometiendo al lado.
#
# Ya no hace falta filtrar: un libro que ya te has leido NO ENTRA EN LA BOLSA, se convierte en
# monedas al recogerlo (ver add_consumable). Asi que el gacha reparte con sus pesos de verdad y lo
# repetido se paga solo, que es lo que se pidio -- devolver dinero, no desaparecer del reparto.
func _gacha_tocho(rng: RandomNumberGenerator, pool: Array, sabio: bool) -> ConsumableData:
	var candidatos: Array = []
	for c in pool:
		var cd: ConsumableData = c as ConsumableData
		if cd == null or cd.es_tomo_sabio() != sabio:
			continue
		candidatos.append(cd)
	if candidatos.is_empty():
		return null
	return candidatos[rng.randi() % candidatos.size()]


# Apunta lo que ha salido. Se llama DESPUES de entregar, y solo desde la pantalla: el visor tira
# diez mil veces y no tiene por que ensuciar el historial de la partida.
func gacha_apuntar(p: PersonajeData, c: ConsumableData, pity: int) -> void:
	if c == null:
		return
	gacha_historial.push_front({
		"quien": p.nombre if p != null else "",
		"nombre": c.nombre,
		"seccion": c.seccion_biblioteca(),
		# La rareza es la DEL HECHIZO: un tocho no tiene, y por eso va a -1 en vez de a 0 (que seria
		# "comun" y lo pintaria de color de rareza en la tabla del historial).
		"rareza": int(c.spell.rareza) if c.spell != null else -1,
		"pity": pity,
		"cuando": int(Time.get_unix_time_from_system()),
	})
	while gacha_historial.size() > GACHA_HISTORIAL_MAX:
		gacha_historial.pop_back()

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
	return bool(bosses_derrotados.get(piso, false))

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
	bosses_derrotados[piso] = true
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
	capturar_mapa()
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
var _cofre_next_id: int = 1

# --- ENCARGOS: la gente del hogar mandada a recolectar por RELOJ REAL (ver encargos.gd) ---
# Viven aqui, en la raiz del mundo, y no dentro de un JugadorData: un encargo puede llevar gente de
# dos jugadores y bloquea piezas del cofre COMUN. Son diccionarios de primitivos a proposito (ver
# SaveData.encargos): asi viajan por RPC tal cual y no incrustan Resources en el .tres.
var encargos: Array = []
var _encargo_next_id: int = 1

# --- MATERIALES DE BICHO de un piso (para los encargos de caza) ---
# NO es una tabla nueva: se deriva de la spawn table que ya decide que sale de las paredes. Por cada
# bicho del piso y su probabilidad absoluta, sus TRES punteros de botin con su chance real. Asi, el
# dia que se retoque un peso de spawn o un drop_chance, esto se entera solo.
#
# Los BOSSES quedan fuera a proposito: viven en BOSSES, no en la spawn table. Un encargo no te trae
# baba de Rey Slime; eso hay que ir a ganarselo.
const TABLA_SPAWNS := "res://resources/spawns/piso_comun.tres"

# Las FAMILIAS de bicho que salen en ese piso, con su peso. Lo usan los encargos para saber por que
# slayer tirar cuando abaten algo ahi abajo: la pelea de un encargo no tiene enemigos concretos, solo
# el piso al que los mandaste.
func familias_de_bichos_en(piso: int) -> Array:
	var tabla: SpawnTable = load(TABLA_SPAWNS) as SpawnTable
	if tabla == null:
		return []
	var pesos: Dictionary = {}
	for fila in tabla.aplanar(piso):
		var data: EnemyData = fila["data"]
		var fam: int = int(data.familia)
		if fam <= 0:
			continue
		pesos[fam] = float(pesos.get(fam, 0.0)) + float(fila["prob"])
	var out: Array = []
	for f in pesos:
		out.append({"familia": int(f), "peso": float(pesos[f])})
	return out


func materiales_de_bicho_en(piso: int) -> Array:
	var tabla: SpawnTable = load(TABLA_SPAWNS) as SpawnTable
	if tabla == null:
		return []
	# {MaterialData: peso}: un mismo material puede venir de dos bichos distintos y hay que sumarlo.
	var pesos: Dictionary = {}
	for fila in tabla.aplanar(piso):
		var data: EnemyData = fila["data"]
		var p: float = float(fila["prob"])
		var f: float = data.drop_factor_piso(piso)
		if data.drop_material != null:
			var n: float = float(maxi(1, data.drop_cantidad_min) + maxi(1, data.drop_cantidad_max)) * 0.5
			pesos[data.drop_material] = float(pesos.get(data.drop_material, 0.0)) \
				+ p * data.drop_chance * f * n
		if data.nucleo != null:
			pesos[data.nucleo] = float(pesos.get(data.nucleo, 0.0)) + p * data.nucleo_chance * f
		if data.drop_extra != null:
			# La carne NO lleva factor de piso (asi esta en _tirar_drop): se respeta.
			var nx: float = float(maxi(1, data.drop_extra_min) + maxi(1, data.drop_extra_max)) * 0.5
			pesos[data.drop_extra] = float(pesos.get(data.drop_extra, 0.0)) \
				+ p * data.drop_extra_chance * nx
	var out: Array = []
	for m in pesos:
		if float(pesos[m]) > 0.0:
			out.append({"material": m, "peso": float(pesos[m])})
	return out


# El encargo con ese id, o un dict vacio.
func encargo_por_id(id: int) -> Dictionary:
	for e in encargos:
		if int((e as Dictionary).get("id", 0)) == id:
			return e as Dictionary
	return {}

# ¿Esta persona esta ahora mismo fuera, en un encargo? Se pregunta por uid porque el PersonajeData
# de un compañero de otro jugador ni siquiera vive en esta maquina.
# Se mira la lista VISIBLE, no Game.encargos: en un cliente esa es la suya apartada y la de verdad es
# el espejo que difunde el host. Con la SALA todos son clientes, y mirando Game.encargos esto daba
# siempre "no" (se podia equipar, craftear y entrenar con alguien que estaba fuera).
func uid_de_encargo(uid: String) -> int:
	if uid.is_empty():
		return 0
	for e in Net.hogar.encargos_visibles():
		for m in ((e as Dictionary).get("miembros", []) as Array):
			if String((m as Dictionary).get("uid", "")) == uid:
				return int((e as Dictionary).get("id", 0))
	return 0

func esta_de_encargo(pj: PersonajeData) -> bool:
	return pj != null and uid_de_encargo(String(pj.uid)) != 0

# Las entradas del cofre que tiene reservadas un encargo.
func _entradas_de_encargo(e: Dictionary) -> Array:
	var out: Array = []
	for id in (e.get("cofre_ids", []) as Array):
		for entrada in cofre_equipo:
			if int((entrada as Dictionary).get("id", -1)) == int(id):
				out.append(entrada)
				break
	return out

# Los PersonajeData de los miembros. En solitario todos estan en la plantilla; en un mundo
# compartido los del compañero viven en jugadores_mundo (los busca tambien ahi).
func pjs_de_encargo(e: Dictionary) -> Array:
	var out: Array = []
	for m in (e.get("miembros", []) as Array):
		var uid: String = String((m as Dictionary).get("uid", ""))
		var pj: PersonajeData = pj_por_uid(uid)
		if pj == null:
			for jd in jugadores_mundo.values():
				for otro in (jd as JugadorData).personajes:
					if otro is PersonajeData and String((otro as PersonajeData).uid) == uid:
						pj = otro
						break
				if pj != null:
					break
		if pj != null:
			out.append(pj)
	return out


# POR QUE no salio el ultimo encargo, o "" si salio. Antes enviar_encargo devolvia 0 a secas y la
# pantalla ya habia dicho "En marcha": el jugador veia la lista vacia sin saber que habia pasado.
var motivo_encargo: String = ""

func _no_encargo(motivo: String) -> int:
	motivo_encargo = motivo
	print("[encargos] no sale: ", motivo)
	return 0

func _nombre_de_uid(uid: String) -> String:
	var pj: PersonajeData = pj_por_uid(uid)
	if pj == null:
		pj = _pj_en_mundo(uid)
	return pj.nombre if pj != null else "Alguien"


# --- MANDAR un encargo. Devuelve el id, o 0 si no se pudo (y el motivo en motivo_encargo). ---
# 'grupos' es el OBJETIVO: {Encargos.Grupo: porcentaje}. 'faenas' es {uid: [grupos]} y 'clases'
# {uid: int}: a que va cada uno y con que clase pelea. Pueden venir vacios, y en multi vienen de la
# maquina del INVITADO, asi que todo se recomprueba aqui: un cliente puede mandar lo que quiera.
func enviar_encargo(piso: int, grupos: Dictionary, duracion: int, uids: Array, cofre_ids: Array,
		faenas: Dictionary = {}, clases: Dictionary = {}) -> int:
	var tt: Dictionary = Encargos.grupos_validos(grupos)
	motivo_encargo = ""
	if uids.is_empty() or uids.size() > Encargos.MIEMBROS_MAX:
		return _no_encargo("Elige entre una y %d personas." % Encargos.MIEMBROS_MAX)
	# Nadie puede ir a dos sitios a la vez, ni estar bajando contigo.
	for uid in uids:
		if uid_de_encargo(String(uid)) != 0:
			return _no_encargo("%s ya está de encargo." % _nombre_de_uid(String(uid)))
		# 'party' es la del HOST, asi que esto solo caza a los suyos. La disponibilidad de verdad —la
		# del equipo de CADA dueño, en vivo— la comprueba Net.hogar._motivo_no_disponible antes de llegar
		# aqui; esto queda como la valla de casa.
		var pj: PersonajeData = pj_por_uid(String(uid))
		if pj != null and party.has(pj):
			return _no_encargo("%s va en el equipo: mándalo a casa antes." % pj.nombre)
	# Y los utiles tienen que estar libres en el cofre.
	var reserva: Array = []
	for id in cofre_ids:
		for entrada in cofre_equipo:
			var d := entrada as Dictionary
			if int(d.get("id", -1)) == int(id):
				if int(d.get("encargo", 0)) != 0:
					return _no_encargo("Uno de los útiles ya está en otro encargo.")
				reserva.append(d)
				break
	# A pescar no se va sin caña, una mochila por persona y una herramienta de cada tipo.
	var pega: String = Encargos.motivo_no_puede(tt, reserva, uids.size())
	if not pega.is_empty():
		return _no_encargo(pega)

	var miembros: Array = []
	for uid in uids:
		# pj_por_uid solo mira MI plantilla. Para un personaje del compañero devolvia null, y entonces
		# el miembro se apuntaba con dueño "" y nombre "?" -- y con el dueño vacio, Encargos._dueno_de
		# no encuentra a quien mandarle la excelia al volver: OCHO HORAS DE TRABAJO PERDIDAS EN
		# SILENCIO. Con el fallback a jugadores_mundo, el dueño y el nombre salen bien.
		var pj: PersonajeData = pj_por_uid(String(uid))
		if pj == null:
			pj = _pj_en_mundo(String(uid))
		miembros.append({
			"dueno": String(pj.dueno) if pj != null else "",
			"uid": String(uid),
			"nombre": pj.nombre if pj != null else "?",
			# Puede ir a VARIOS grupos (pescado y cuero, por ejemplo). Vacia = a lo que haga falta.
			"faenas": Encargos.faenas_validas(faenas.get(String(uid), []), tt),
			"clase": Encargos.clase_valida(pj, int(clases.get(String(uid), Encargos.Clase.GUERRERO))),
		})

	# EL PISO LO CIERRA EL ANFITRION. El selector del menu ya lo topa a lo explorado, pero esa era
	# la UNICA valla del sistema: por Net.hogar.solicitar_encargo un cliente podia pedir la profundidad
	# que le diera la gana. Mismo tope que la UI: la libreta de pisos traidos a salvo al pueblo.
	var tope_piso: int = 1
	for p in mapa_visible().keys():
		tope_piso = maxi(tope_piso, int(p))
	var e: Dictionary = {
		"id": _encargo_next_id,
		"quien_manda": Identidad.id,
		"piso": clampi(piso, 1, tope_piso),
		"grupos": tt,
		"t_inicio": Encargos.ahora(),
		"duracion": maxi(60, duracion),
		"miembros": miembros,
		"cofre_ids": cofre_ids.duplicate(),
		"estado": Encargos.ESTADO_EN_CURSO,
		"semilla": randi(),
		# `partes` es el parte de trabajo por persona: lo que hizo cada uno ahi abajo, para las
		# pasivas RNG y los contadores de desarrollo. Lo rellena Encargos.resolver, como el botin.
		"botin": [], "cristales": [], "dinero": 0, "excelia": [], "partes": [], "desenlace": 0,
		"ratio": 0.0, "trabajadas": 0, "rotos": 0, "perdido": 0, "perdido_desenlace": 0,
		"bichos": 0, "peleas": 0, "kg": 0.0,
	}
	_encargo_next_id += 1
	encargos.append(e)
	for d in reserva:
		d["encargo"] = int(e["id"])
	# Si alguno estaba en el equipo no deberia llegar aqui, pero por si acaso: el encargo manda.
	for m in miembros:
		var pj: PersonajeData = pj_por_uid(String(m["uid"]))
		if pj != null and party.has(pj):
			sacar_del_equipo(pj)
	print("[encargos] #%d: %d persona(s) al piso %d durante %d h." % [
		e["id"], miembros.size(), e["piso"], int(e["duracion"]) / 3600])
	return int(e["id"])


# --- TRAER DE VUELTA antes de tiempo. Vuelven con LO QUE YA LLEVAN. ---
# No es cancelar: el trabajo hecho es suyo. Se resuelve como un encargo de la duracion que de verdad
# han estado fuera, asi que a media faena traen la mitad. Como todo sale de las horas (las unidades,
# la excelia y hasta el desgaste), no hace falta ninguna regla nueva: basta con acortar el encargo.
func traer_encargo(id: int) -> bool:
	var e: Dictionary = encargo_por_id(id)
	if e.is_empty() or int(e.get("estado", 0)) != Encargos.ESTADO_EN_CURSO:
		return false
	var transcurrido: int = clampi(Encargos.ahora() - int(e.get("t_inicio", 0)), 0,
		int(e.get("duracion", 0)))
	e["duracion"] = maxi(60, transcurrido)   # el minimo evita un encargo de duracion 0
	_resolver_encargo(e)
	return true


# --- CANCELAR: libera gente y utiles, y NO trae nada. Lo usa la resolucion cuando algo va mal; el
# jugador tiene "Traer de vuelta", que es lo mismo pero honrado con lo que ya han currado. ---
func cancelar_encargo(id: int) -> bool:
	var e: Dictionary = encargo_por_id(id)
	if e.is_empty():
		return false
	_soltar_utiles(e)
	encargos.erase(e)
	return true


# --- DEV: como si hubiera pasado el tiempo entero. Para poder probar sin esperar 8 horas. ---
#
# OJO A LA DIFERENCIA CON traer_encargo(): aquel ACORTA la duracion (vuelven con lo proporcional a
# lo que han estado fuera, que es una mecanica de verdad); este RETRASA EL INICIO, asi que el
# encargo cuenta como completo y el resultado es EXACTAMENTE el mismo que si hubieras esperado.
# Por eso sirve para mirar el balance y no solo la UI.
func dev_terminar_encargo(id: int) -> bool:
	var e: Dictionary = encargo_por_id(id)
	if e.is_empty() or int(e.get("estado", 0)) != Encargos.ESTADO_EN_CURSO:
		return false
	e["t_inicio"] = Encargos.ahora() - int(e.get("duracion", 0))
	_resolver_encargo(e)
	return true


# --- DEV: ¿traerlos a la mitad paga la mitad? ---
#
# Existe por el playtest: "los mande 8 horas, los devolvi a las 4 y me dio 1 en Fuerza". Leyendo el
# codigo la proporcionalidad esta bien (traer_encargo ACORTA la duracion, y de las horas salen las
# unidades, las peleas y la excelia), pero "esta bien" leyendo no es lo mismo que medido, y el
# numero que se ve desde el mando es el de despues de la curva de aprendizaje, no la base.
#
# Esto resuelve EL MISMO encargo -misma semilla, misma gente- a su duracion entera y a la mitad, y
# enseña las dos excelias al lado. Si la segunda es ~la mitad, no hay bug y lo que hay que mover son
# las palancas de balance; si no lo es, el fallo esta ahi y se ve en una linea.
#
# NO aplica nada: solo llama a Encargos.resolver, que no toca Game.
func dev_comparar_traer(id: int) -> void:
	var e: Dictionary = encargo_por_id(id)
	if e.is_empty():
		print("[encargos] no hay encargo #%d" % id)
		return
	var pjs: Array = pjs_de_encargo(e)
	var utiles: Array = _entradas_de_encargo(e)
	var entera: int = int(e.get("duracion", 3600))
	for parte in [entera, maxi(60, entera / 2)]:
		var copia: Dictionary = e.duplicate(true)
		copia["duracion"] = parte
		var inf: Dictionary = Encargos.resolver(copia, pjs, utiles)
		var total: Dictionary = {}
		for g in (inf.get("excelia", []) as Array):
			var d := g as Dictionary
			var clave: String = "%s·%s" % [String(d.get("uid", "")), String(d.get("abil", ""))]
			total[clave] = float(total.get(clave, 0.0)) + float(d.get("base", 0.0))
		var suma: float = 0.0
		for k in total:
			suma += float(total[k])
		print("[encargos] #%d a %d h: %s, %d recogidas, %d bichos, base de excelia TOTAL %.2f" % [
			id, parte / 3600, Encargos.NOMBRE_DESENLACE[int(inf.get("desenlace", 0))],
			int(inf.get("trabajadas", 0)), int(inf.get("bichos", 0)), suma])


func dev_terminar_encargos() -> int:
	var n: int = 0
	for e_ in encargos.duplicate():
		var e := e_ as Dictionary
		if int(e.get("estado", 0)) != Encargos.ESTADO_EN_CURSO:
			continue
		if dev_terminar_encargo(int(e.get("id", 0))):
			n += 1
	return n


func _soltar_utiles(e: Dictionary) -> void:
	for entrada in _entradas_de_encargo(e):
		(entrada as Dictionary)["encargo"] = 0


# --- REPASAR: resuelve los que ya han vencido. Devuelve cuantos. ---
# Se llama al cargar la partida, al abrir el Hogar y por el tick del reloj.
func repasar_encargos() -> int:
	var n: int = 0
	for e_ in encargos:
		var e := e_ as Dictionary
		if int(e.get("estado", 0)) != Encargos.ESTADO_EN_CURSO:
			continue
		# El reloj del sistema ha ido HACIA ATRAS: la cuenta vuelve a empezar. Atrasarlo penaliza,
		# nunca acelera. Adelantarlo si acelera y no hay defensa honesta offline: se asume.
		if Encargos.ahora() < int(e.get("t_inicio", 0)):
			e["t_inicio"] = Encargos.ahora()
			continue
		if not Encargos.vencido(e):
			continue
		_resolver_encargo(e)
		n += 1
	return n


func _resolver_encargo(e: Dictionary) -> void:
	var pjs: Array = pjs_de_encargo(e)
	if pjs.is_empty():
		# No queda ni uno (¿un save descuadrado?): se cierra sin premio en vez de dejarlo colgado
		# bloqueando utiles del cofre para siempre.
		push_warning("[encargos] #%d no encuentra a sus miembros: se cierra en vacio" % int(e["id"]))
		_soltar_utiles(e)
		encargos.erase(e)
		return
	var informe: Dictionary = Encargos.resolver(e, pjs, _entradas_de_encargo(e))
	for clave in informe:
		e[clave] = informe[clave]
	e["estado"] = Encargos.ESTADO_LISTO
	print("[encargos] #%d de vuelta: %s, %d recogidas, %d bichos, %d rotos, -%d por el desenlace, -%d por peso, %d monedas en cristales." % [
		int(e["id"]), Encargos.NOMBRE_DESENLACE[int(e["desenlace"])], int(e["trabajadas"]),
		int(e["bichos"]), int(e["rotos"]), int(e["perdido_desenlace"]), int(e["perdido"]),
		int(e["dinero"])])


# --- RECOGER: el material al almacen del hogar, la excelia a cada uno. Devuelve el informe. ---
func recoger_encargo(id: int) -> Dictionary:
	var e: Dictionary = encargo_por_id(id)
	if e.is_empty() or int(e.get("estado", 0)) != Encargos.ESTADO_LISTO:
		return {}
	# En mundo compartido el almacen es COMUN, asi que escribir en el sin el candado del taller lo
	# desincroniza (Net.hogar._set_almacen se niega a pisar el baul de quien lo tiene prestado, y
	# saltarselo es peor). Si esta ocupado NO se fuerza: el encargo se queda en LISTO y se recoge
	# luego, que no caduca.
	if Net.activo and Net.es_host and Net.hogar.taller_ocupado():
		return {"ocupado": true}

	var n_mat: int = 0
	# El material entra en el baul COMUN: en multi, como una accion de taller mas (solo viaja lo que llega).
	var en_red: bool = Net.hogar.abrir_taller_host_ya()
	for b in (e.get("botin", []) as Array):
		var data: MaterialData = load(String((b as Dictionary)["ruta"])) as MaterialData
		if data == null:
			continue
		# Entra CONTADO: antes se creaba un objeto por unidad (de aqui salian casi todos los 19.000).
		# Los peces llevan su talla: de ella salen el valor y la corona (ver MaterialItem.cm).
		var cuantos_b: int = int((b as Dictionary)["n"])
		baul.anadir_de(data, int((b as Dictionary)["calidad"]), cuantos_b, float((b as Dictionary).get("cm", 0.0)))
		n_mat += maxi(0, cuantos_b)
		descubrir(data)
	if en_red:
		Net.hogar.cerrar_taller()

	# LOS CRISTALES SE VENDEN AL RECOGER, al precio de la tienda, y el dinero va a la HUCHA del hogar:
	# es de la casa, no de ningun jugador (asi no hay que repartir por quien mando a quien). Solo lo
	# ingresa el host, que es quien guarda el bote.
	var dinero: int = int(e.get("dinero", 0))
	var n_cristales: int = 0
	for c in (e.get("cristales", []) as Array):
		n_cristales += int((c as Dictionary).get("n", 0))
	if dinero > 0:
		bote_dinero += dinero
		Net.hogar._difundir_bote()

	# La excelia, a cada uno por su uid. ganar() escribe en ability_internal y NO consolida: hay que
	# pasar por el altar, igual que con todo lo demas.
	#
	# EN MULTI HAY DOS VIAS Y SOLO SE TOMA UNA, nunca las dos:
	#   - el dueño esta CONECTADO -> se le manda por RPC y la aplica EL en su maquina. Escribirla
	#     tambien aqui, sobre jugadores_mundo, seria trabajo tirado: Net.partida._mi_estado sobrescribe ese
	#     snapshot entero en el siguiente autoguardado. O peor, doble contabilidad si llega antes.
	#   - el dueño NO esta -> su JugadorData en jugadores_mundo ES la copia buena, y se aplica aqui.
	var para_otros: Dictionary = {}   # identidad -> [entradas]
	for g in (e.get("excelia", []) as Array):
		var d := g as Dictionary
		if bool(d.get("aplicada", false)):
			continue
		var pj: PersonajeData = pj_por_uid(String(d.get("uid", "")))
		if pj != null:
			ganar(String(d["abil"]), float(d["reto"]), float(d["base"]), float(d["max_reto"]), pj)
			d["aplicada"] = true
			continue
		# No esta en MI plantilla: es de otro humano.
		var dueno: String = String(d.get("dueno", ""))
		if Net.activo and es_host_de_encargos() and Net.peer_de_identidad(dueno) != 0:
			if not para_otros.has(dueno):
				para_otros[dueno] = []
			(para_otros[dueno] as Array).append(d)
			d["aplicada"] = true
		else:
			# Desconectado (o sin red): su JugadorData es la copia autoritativa ahora mismo.
			var otro: PersonajeData = _pj_en_mundo(String(d.get("uid", "")))
			if otro != null:
				ganar(String(d["abil"]), float(d["reto"]), float(d["base"]), float(d["max_reto"]), otro)
				d["aplicada"] = true
			else:
				# NI EN MI PLANTILLA, NI CONECTADO, NI APARCADO EN EL MUNDO: esa excelia se pierde. Antes
				# esto era un `else` vacio y ahi se fue el premio de ocho horas sin una sola linea de log
				# (playtest del 23/09). Si esto salta, el encargo pago a alguien que no existe.
				push_warning("[encargos] excelia perdida: %s de %s no tiene dueño (%s)" % [
					String(d.get("abil", "?")), String(d.get("uid", "?")),
					"sin dueño apuntado" if dueno == "" else "dueño %s no encontrado" % dueno])
	for dueno in para_otros:
		Net.hogar.mandar_excelia(String(dueno), para_otros[dueno])

	# EL PARTE DE TRABAJO (pasivas RNG y contadores de desarrollo) va por LAS MISMAS DOS VIAS que la
	# excelia y por el mismo motivo: solo la maquina del dueño tiene su PersonajeData. Se manda junto
	# a la excelia para que no puedan llegar por separado.
	var partes_otros: Dictionary = {}
	for p_ in (e.get("partes", []) as Array):
		var parte := p_ as Dictionary
		if bool(parte.get("aplicada", false)):
			continue
		var piso_e: int = int(e.get("piso", 1))
		var mio: PersonajeData = pj_por_uid(String(parte.get("uid", "")))
		if mio != null:
			aplicar_parte_encargo(parte, piso_e, mio)
			parte["aplicada"] = true
			continue
		var dueno2: String = String(parte.get("dueno", ""))
		if Net.activo and es_host_de_encargos() and Net.peer_de_identidad(dueno2) != 0:
			parte["piso"] = piso_e
			if not partes_otros.has(dueno2):
				partes_otros[dueno2] = []
			(partes_otros[dueno2] as Array).append(parte)
			parte["aplicada"] = true
		else:
			var otro2: PersonajeData = _pj_en_mundo(String(parte.get("uid", "")))
			if otro2 != null:
				aplicar_parte_encargo(parte, piso_e, otro2)
				parte["aplicada"] = true
	for dueno in partes_otros:
		Net.hogar.mandar_partes_encargo(String(dueno), partes_otros[dueno])

	_soltar_utiles(e)
	var informe: Dictionary = {
		"desenlace": int(e.get("desenlace", 0)),
		"materiales": n_mat,
		"cristales": n_cristales,
		"dinero": dinero,
		"rotos": int(e.get("rotos", 0)),
		"perdido": int(e.get("perdido", 0)),
		"perdido_desenlace": int(e.get("perdido_desenlace", 0)),
		"miembros": (e.get("miembros", []) as Array).duplicate(true),
	}
	encargos.erase(e)
	return informe


# Aplica a UN personaje lo que hizo en la expedicion, mas alla de la excelia: las tiradas de pasiva
# RNG y los contadores ocultos de los desarrollos.
#
# Las pasivas se tiran UNA VEZ POR UNIDAD TRABAJADA, con la misma PASIVA_PROB de siempre: currar
# ocho horas de encargo cuenta como currar, no como un caso aparte con su propia loteria. Y el
# slayer, una vez por bicho abatido, contra una familia sacada de la tabla de spawns del piso.
#
# La llaman las DOS vias del reparto (aqui y Net.hogar._set_partes_encargo), como la excelia.
func aplicar_parte_encargo(parte: Dictionary, piso: int, pj: PersonajeData) -> void:
	if pj == null:
		return
	for grupo in (parte.get("unidades", {}) as Dictionary):
		var id: String = String(PASIVA_POR_FAENA.get(int(grupo), ""))
		if id == "":
			continue
		for i in int((parte["unidades"] as Dictionary)[grupo]):
			rodar_pasiva(id, pj)
	# Cada cristal que saca es una extraccion, igual que jugando.
	for i in int(parte.get("extracciones", 0)):
		rodar_pasiva("reco_extraccion", pj)
	# Slayer. Desde el rework los encargos pelean contra bichos DE VERDAD y el parte trae sus familias;
	# los partes de antes solo traen el numero y se sortea la familia con los pesos del piso.
	var suyas: Dictionary = parte.get("familias", {})
	for fam in suyas:
		for i in int(suyas[fam]):
			rodar_slayer_por_familia(int(fam), pj)
	var fams: Array = familias_de_bichos_en(piso) if suyas.is_empty() else []
	if not fams.is_empty():
		var total: float = 0.0
		for f in fams:
			total += float((f as Dictionary)["peso"])
		for i in int(parte.get("bichos", 0)):
			var t: float = randf() * total
			for f in fams:
				t -= float((f as Dictionary)["peso"])
				if t <= 0.0:
					rodar_slayer_por_familia(int((f as Dictionary)["familia"]), pj)
					break
	# Contadores ocultos de los desarrollos. Los de magia solo si de verdad lleva con que lanzar.
	contar_dano_infligido(float(parte.get("dano_dado", 0.0)), pj)
	contar_dano_recibido(float(parte.get("dano_recibido", 0.0)), pj)
	# El bloqueo ya viene calculado del parte (alli no hay golpes, solo un total por pelea), asi que
	# entra como 'bruto' con 'aplicado' a 0 y la resta lo deja tal cual.
	contar_dano_bloqueado(float(parte.get("dano_bloqueado", 0.0)), 0.0, pj)
	for i in int(round(float(parte.get("esquivas", 0.0)))):
		contar_esquiva(pj)
	if tiene_hechizos(pj):
		for i in int(round(float(parte.get("hechizos", 0.0)))):
			contar_hechizo(pj)
			contar_frase_recitada(pj)
	# EL DESGASTE: lo que gastan peleando ahi abajo, con las mismas constantes que el combate. Va de una
	# vez y no golpe a golpe (serian cientos de avisos de durabilidad), y respeta las mismas reglas:
	# los puños no se gastan y cada pieza de armadura puesta pierde lo suyo por golpe encajado.
	var dados: float = float(parte.get("golpes_dados", 0.0))
	if dados > 0.0 and pj.equipped_main != null:
		_desgastar_slot("main", DESGASTE_ARMA * dados, pj)
	# Y LA SECUNDARIA, que no estaba en ninguna de las dos listas y volvia INTACTA del encargo.
	#
	# Aqui se gasta tambien SI ES UN ESCUDO o una VARITA (decision del usuario, 20/09). Peleando tu, desde
	# el 09/10, tambien: el escudo al parar un golpe (desgastar_escudo) y la varita al soltar un conjuro
	# (desgastar_por_magia); y los dos se reparan en el herrero.
	if dados > 0.0 and pj.equipped_off != null:
		_desgastar_slot("off", DESGASTE_ARMA * dados, pj)
	var recibidos: float = float(parte.get("golpes_recibidos", 0.0))
	if recibidos > 0.0:
		for slot in ["casco", "pecho", "manos", "pantalones", "botas"]:
			if _pieza_equipada(slot, pj) != null:
				_desgastar_slot(slot, DESGASTE_ARMOR * recibidos, pj)


# Repaso periodico. Se mira UNA VEZ POR MINUTO y no cada frame: comparar unos pocos enteros es
# barato, pero resolver no lo es y no hace falta la precision del frame para algo que dura horas.
# En un mundo compartido manda el HOST: si lo resolviera cada maquina, cada uno veria un botin
# distinto (la resolucion tira dados).
const SEG_TICK_ENCARGOS := 60.0
var _acum_encargos: float = 0.0

func _tick_encargos(delta: float) -> void:
	if encargos.is_empty():
		return
	if Net.activo and not Net.es_host:
		return
	_acum_encargos += delta
	if _acum_encargos < SEG_TICK_ENCARGOS:
		return
	_acum_encargos = 0.0
	if repasar_encargos() > 0:
		_avisar_encargos_listos()


func _avisar_encargos_listos() -> void:
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("mostrar_toast"):
		hud.mostrar_toast("Han vuelto de un encargo: pásate por el hogar a recoger lo que traen.")

# Suelta las piezas del cofre marcadas para un encargo que ya no existe. Un cierre sucio (o un save
# de una version anterior) dejaria un pico bloqueado PARA SIEMPRE, sin forma de que el jugador lo
# desatasque. Se llama en cada carga: es barato y no hay excusa para no hacerlo.
func _barrer_encargos_huerfanos() -> void:
	var vivos := {}
	for e in encargos:
		vivos[int((e as Dictionary).get("id", 0))] = true
	var sueltas: int = 0
	for entrada in cofre_equipo:
		var d := entrada as Dictionary
		var id_e: int = int(d.get("encargo", 0))
		if id_e != 0 and not vivos.has(id_e):
			d["encargo"] = 0
			sueltas += 1
	if sueltas > 0:
		print("[encargos] %d pieza(s) del cofre estaban marcadas para encargos que ya no existen: liberadas." % sueltas)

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
# Probabilidad de que el cebo SE GASTE al cobrar una pieza. Un cebo aguanta ~3 piezas.
#
# Estaba en 0.80 (o sea: 1,25 peces por cebo) de cuando pescar era bajar al charco, sacar UNO y
# volverte al mundo. Con el bucle de ahora -cobras y vuelves directo a la mira- eso son cuatro o
# cinco piezas en un minuto seguido: comprabas cuatro cebos y se te iban en lo que dura un rato de
# pesca, sin tiempo de notar que los estabas gastando. Un cebo tiene que durar lo que dura trabajar
# un sitio del agua, no una mordida.
const CEBO_GASTO := 0.30
# Lista para el panel de debug (añadir pociones al inventario).
var _dev_consumables: Array[String] = [
	"res://resources/consumables/pocion_menor.tres",
	"res://resources/consumables/pocion_menor_1.tres",
	"res://resources/consumables/pocion_menor_2.tres",
	"res://resources/consumables/pocion_mana_menor.tres",
	"res://resources/consumables/pocion_mana_menor_1.tres",
	"res://resources/consumables/pocion_mana_menor_2.tres",
]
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
		refrescar_cache_estados(pj)   # deja las caches (spd/chips/mochila) acordes a lo que quede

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
const MEZCLA_EXP_POR_POCION := 1.0
# Lo mismo para el COCINERO. Contador propio y no compartido con Mezcla: son dos oficios, dos NPCs y
# dos desarrollos, y hasta el 05/08 los platos alimentaban el de la boticaria. Va por el artesano que
# elijas en la cocina.
var cocina_exp: float:
	get: return artesano("cocina").cocina_exp
	set(v): artesano("cocina").cocina_exp = v
const COCINA_EXP_POR_PLATO := 1.0
# Lo que suma el rango de Cocina a la POTENCIA del plato (a rango S). Es el segundo efecto del
# desarrollo, el hermano de la subida de escalon de la Mezcla: no se puede copiar esa porque los
# platos T1 y T2 no forman cadena en los .tres (no hay `pocion_base` entre ellos).
const COCINA_POTENCIA_MAX := 0.25   # PROVISIONAL: cuanto sube por poción fabricada

# PRUEBAS: fuerza el drop al 100%. Poner en false para usar drop_chance real.
var dev_force_drop: bool = false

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
# MODO PRUEBA (muñeco): 0 = off, 1 = Saco (mucha vida, no pega, sin esquiva -> mide tu DPS),
# 2 = Pegador (aguanta y te pega -> mide la mitigacion de tu armadura). Ambos: velocidad
# estandar (cadencia regular) y el jugador es invulnerable (tests largos sin morir).
#
# Lo ponen los botones del SPAWNER (no el panel de debug), que solo existe en la arena y lo apaga
# al salir: antes esto te seguia a la mazmorra de verdad y peleabas invulnerable sin saberlo.
# Se aplica a TODOS los de la pelea, tambien a los refuerzos que llegan tarde (ver volver_muneco);
# ya no se fuerza el 1v1, en la arena se entra en grupo como en cualquier combate normal.
var debug_dummy_mode: int = 0
var debug_dummy_hp: float = 500.0
# True mientras el panel de debug esta abierto: congela al jugador (para poder
# escribir en los campos sin que WASD lo muevan). Lo consulta player.gd.
var debug_panel_open: bool = false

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
	equip_meta["main"] = _meta_por_defecto()

	# TEMPORAL: arrancar con las habilidades a un valor para revisar el escalado.
	if dev_start_abilities > 0:
		for k in ability_internal:
			ability_internal[k] = float(dev_start_abilities)
		actualizar_estado()  # sincroniza lo visible con lo interno

	# TEMPORAL: relleno de cristales hasta ~X% de la capacidad para probar peso.
	if dev_start_weight_ratio > 0.0:
		var objetivo: float = dev_start_weight_ratio * capacidad_carga()
		while peso_actual() < objetivo and cristales.total() < 200:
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
	_tick_encargos(delta)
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

func pico() -> ToolData:
	return equipped_pico if equipped_pico != null else (PICO_BASICO as ToolData)

func hoz() -> ToolData:
	return equipped_hoz if equipped_hoz != null else (HOZ_BASICA as ToolData)

func hacha() -> ToolData:
	return equipped_hacha if equipped_hacha != null else (HACHA_BASICA as ToolData)

# El CUCHILLO de desollar (la extraccion del cristal) SI tiene respaldo, como el pico: sacar un
# cristal se ha hecho siempre con lo puesto y asi se queda. El basico no aporta nada (no esta en
# item_meta, ver es_herramienta_forjada): quien no lo forja extrae exactamente igual que antes.
func cuchillo() -> ToolData:
	return equipped_cuchillo if equipped_cuchillo != null else (CUCHILLO_BASICO as ToolData)

# La CAÑA es la unica SIN respaldo a la basica, y es la regla del oficio: a picar, cortar y talar se
# puede ir con lo puesto, pero a pescar NO se va sin caña. Devuelve null si no llevas ninguna, y el
# estanque te lo dice a la cara (ver fishing_spot.interactuar). El .tres basico existe solo como
# PLANTILLA de forja (HERRAMIENTA_BASE), no como regalo de salida.
func cana() -> ToolData:
	return equipped_cana

# El FAROLILLO tampoco tiene respaldo automatico, por la misma razon que la caña: si sin llevarlo
# alumbraras igual, el sistema entero sobra. Sin farolillo te quedas en Vision.RADIO_MINIMO, que
# es el suelo duro. El .tres basico SI se regala, pero en el pack inicial de la tienda (ver
# reclamar_pack_inicial) y no aqui: asi es un objeto que TIENES, con su ranura y su ficha, y no
# una excepcion escondida en un getter.
func lampara() -> ToolData:
	return equipped_lampara

# ¿Esta herramienta salio de la FORJA? Las tres basicas son los .tres COMPARTIDOS del proyecto
# (preload de arriba) y nunca pasan por crear_item, asi que nunca tienen entrada en item_meta.
#
# OJO, y es la trampa principal de todo este sistema: aqui NO se puede usar meta_de(), porque
# meta_de CREA la meta por defecto la primera vez que le preguntas. Con la basica eso la
# convertiria en "T1 Comun forjada" (afinidad gratis para todo el mundo) y ademas metaria el .tres
# COMPARTIDO dentro de item_meta, que se serializa al save. tiene_meta() solo pregunta.
func es_herramienta_forjada(t: ToolData) -> bool:
	return tiene_meta(t)

# Lo que aporta la herramienta al minijuego: {"afinidad", "golpes_menos"}. Fuente UNICA, la usan
# los tres start_* y tambien la ficha del inventario (MenuScaffold.filas_herramienta), asi que lo
# que lees es exactamente lo que juegas. Una basica (o null) no aporta nada: es la linea base.
func tool_mods(t: ToolData) -> Dictionary:
	if not es_herramienta_forjada(t):
		return {"afinidad": 0.0, "golpes_menos": 0, "perdona": 0}
	var m: Dictionary = meta_de(t)
	return Upgrades.tool_mods(int(t.tipo), int(m.get("tier", 1)),
		int(m.get("rareza", Upgrades.Rareza.COMUN)), int(m.get("banda", 0)))

# La equipada de un TIPO (ToolData.Tipo), ya con el respaldo a la basica aplicado.
func herramienta_de_tipo(tipo: int) -> ToolData:
	match tipo:
		ToolData.Tipo.PICO: return pico()
		ToolData.Tipo.HOZ: return hoz()
		ToolData.Tipo.CANA: return cana()
		ToolData.Tipo.LAMPARA: return lampara()
		ToolData.Tipo.CUCHILLO: return cuchillo()
		_: return hacha()

# Equipar / quitar. Trivial como equipar_mochila: no tiene dueño (es del GRUPO, no de un
# personaje), no pasa por _quitar_a_los_demas y no toca equip_meta. Con null se vuelve a la basica.
func equipar_herramienta(t: ToolData) -> void:
	if t == null:
		return
	match int(t.tipo):
		ToolData.Tipo.PICO: equipped_pico = t
		ToolData.Tipo.HOZ: equipped_hoz = t
		ToolData.Tipo.CANA: equipped_cana = t
		ToolData.Tipo.LAMPARA: equipped_lampara = t
		ToolData.Tipo.CUCHILLO: equipped_cuchillo = t
		_: equipped_hacha = t

func desequipar_herramienta(tipo: int) -> void:
	match tipo:
		ToolData.Tipo.PICO: equipped_pico = null
		ToolData.Tipo.HOZ: equipped_hoz = null
		ToolData.Tipo.CANA: equipped_cana = null
		ToolData.Tipo.LAMPARA: equipped_lampara = null
		ToolData.Tipo.CUCHILLO: equipped_cuchillo = null
		_: equipped_hacha = null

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


# Devuelve la llama a como estaba al guardar. Lo llaman las DOS cargas (partida y JugadorData),
# SIEMPRE despues de rellenar la carbonera.
#
# EL BUG QUE ARREGLA: la llama no se guardaba. Si salias del juego dentro de la mazmorra, al volver
# lampara_llama valia 0, y lo primero que preguntaba cualquiera (el HUD, la vision) era
# lampara_encendida(), que sin llama PRENDE UN TROZO NUEVO de la carbonera. Resultado: el trozo a
# medias desaparecia y ademas te encontrabas un carbon menos, o sea que el farolillo parecia gastar
# con el juego cerrado. Y el guardado dentro de la mazmorra es normal (la mazmorra persiste), asi
# que se pagaba el peaje en cada sesion.
func _restaurar_llama(seg: float, total: float) -> void:
	lampara_llama = maxf(0.0, seg)
	# Un save viejo no trae total (0.0) pero si puede traer llama, y con total a 0 el farol del HUD
	# se pinta vacio con el carbon ardiendo. Se toma la propia llama como trozo entero: no es el
	# numero exacto, pero la fraccion queda coherente (llena y bajando) en vez de mentir a cero.
	lampara_llama_total = maxf(total, lampara_llama)

# El carbon SOLO arde en la mazmorra. En el pueblo apagas y punto: si consumiera ahi, cada rato
# muerto en la tienda o en la forja te costaria luz, que es cobrar por no jugar.
#
# OJO CON LOS MENUS: quien llama a esto tiene que hacerlo desde un _process NORMAL, sin
# process_mode = ALWAYS. Los menus paran el arbol a proposito (ver abrir_menu/cerrar_menu), asi
# que con ALWAYS revisar el inventario te quemaria el carbon.
func gastar_llama(delta: float) -> void:
	if current_floor <= 0 or equipped_lampara == null:
		return
	lampara_llama -= delta
	if lampara_llama > 0.0:
		return
	lampara_llama = 0.0
	_prender_siguiente_carbon()


# Enciende el siguiente trozo. Coge EL DE MENOS DURACION primero: asi la antracita se te queda
# para lo hondo, que es donde hace falta, sin que tengas que administrarla a mano.
func _prender_siguiente_carbon() -> bool:
	var mejor: MaterialItem = null
	var mejor_dur: float = INF
	for m in carbonera.montones():
		var d: float = Lampara.duracion(m)
		if d < mejor_dur:
			mejor_dur = d
			mejor = m
	if mejor == null:
		return false
	carbonera.quitar(mejor, 1)
	lampara_llama = mejor_dur
	lampara_llama_total = mejor_dur
	return true


# ¿Esta dando luz ahora mismo? Necesita farolillo Y llama. Si se te acaba el carbon te quedas con
# el suelo duro de Vision: ves tu corro y nada mas.
func lampara_encendida() -> bool:
	if equipped_lampara == null:
		return false
	if lampara_llama > 0.0:
		return true
	# Sin llama pero con carbon en la bolsa: se prende solo. Se hace aqui y no solo en gastar_llama
	# para que al ENTRAR a la mazmorra ya vayas alumbrando, sin esperar al primer tic.
	return _prender_siguiente_carbon()


# Cuantos trozos te quedan en la carbonera (sin contar el que esta ardiendo).
func carbon_restante() -> int:
	return carbonera.total()


# LO QUE QUEDA DE LUZ EN TOTAL, en segundos: lo que le queda al trozo encendido mas lo que dura toda
# la carbonera. Es EL numero que hay que saber para decidir si bajas otro piso o te vuelves, y hasta
# ahora no estaba en ningun sitio: la pestaña del farolillo enseñaba la llama actual y el numero de
# trozos por separado, y sumarlos era cosa tuya.
# Lo de la carbonera va guardado hasta que la carbonera CAMBIE (su version; y si es otra, al cargar partida): el HUD lo
# pregunta en cada fotograma (optimizacion 1B, 16/10). La llama en curso se suma siempre, que baja sola.
var _luz_carbonera: float = 0.0
var _luz_carbonera_ver: int = -1
var _luz_carbonera_de: Monton = null

func luz_total_restante() -> float:
	if carbonera != _luz_carbonera_de or carbonera.version != _luz_carbonera_ver:
		_luz_carbonera_de = carbonera
		_luz_carbonera_ver = carbonera.version
		_luz_carbonera = 0.0
		for m in carbonera.montones():
			_luz_carbonera += Lampara.duracion(m) * int(m.n)
	return maxf(lampara_llama, 0.0) + _luz_carbonera


# Y lo mismo en fraccion, para el farol del HUD: cuanto le queda al trozo EN CURSO. 0 = sin llama.
func llama_fraccion() -> float:
	if lampara_llama <= 0.0 or lampara_llama_total <= 0.0:
		return 0.0
	return clampf(lampara_llama / lampara_llama_total, 0.0, 1.0)


# EL RADIO DE VISION, en celdas, para un piso dado. Es la union de las tres piezas: el objeto
# (tier/rareza/banda/mejoras), el combustible y la profundidad.
#
# 'piso' entra como parametro para que la ficha pueda enseñar "en el piso 9 tendrias X" sin que
# estes en el 9, igual que hace la recoleccion con la exigencia del material.
func radio_lampara(piso: int = -1) -> float:
	var p: int = current_floor if piso < 0 else piso
	if not lampara_encendida():
		return Vision.RADIO_MINIMO
	# (18/11) A OSCURAS (el Chillido de oscuridad del chillon): el corro minimo, aunque lleves la mejor lampara. Solo el de
	# ahora: la ficha que enseña "en el piso X tendrias" (piso pedido) no se ve afectada.
	if piso < 0 and a_oscuras():
		return Vision.RADIO_MINIMO
	# (20/11) LA LUNA DEL CIELO del Cazador lunar: los farolillos se apagan y alumbra ella (LunaCielo, Niebla._focos).
	if piso < 0 and LunaCielo.hay(get_tree()):
		return Vision.RADIO_MINIMO
	var m: Dictionary = item_meta.get(equipped_lampara, {})
	var mejoras: int = int((m.get("mejoras", {}) as Dictionary).get(Upgrades.LUMINOSIDAD, 0))
	var pot: float = Lampara.potencia(int(m.get("tier", 1)),
		int(m.get("rareza", Upgrades.Rareza.COMUN)), int(m.get("banda", 0)), mejoras)
	return Lampara.radio(pot, maxi(1, p))


# ¿La llevas puesta? Lo consultan la UI (para el boton Equipar/Quitar) y la venta.
func herramienta_equipada(t: ToolData) -> bool:
	return t != null and (t == equipped_pico or t == equipped_hoz or t == equipped_hacha
		or t == equipped_cana or t == equipped_lampara or t == equipped_cuchillo)

# --- Equipamiento: loadout de DOS manos (arma principal + secundaria) ---
# La secundaria puede ser otra WeaponData (dual-wield), un ShieldData o null.
# Un arma a dos manos (dos_manos) obliga a secundaria = null.
# AMBAS manos admiten null: null en la principal = MANOS VACIAS (peleas a puños).
#
# Los PUÑOS no son un arma: son la LINEA BASE de pelear sin nada. Sus numeros (motion value,
# aturdir, contundente) viven en un .tres para no hardcodearlos, pero el objeto NO se posee,
# ni se forja, ni se mejora, ni sale en el baul. Solo lo usa arma_main() como respaldo.
const PUNOS_BASE := preload("res://resources/weapons/punos.tres")

# Los 7 slots de equipo de UNA persona, en el orden en que se recorren. La MOCHILA no esta: es del
# GRUPO (ver mochila_equipo), no de nadie.
const EQUIP_SLOTS := ["main", "off", "casco", "pecho", "manos", "pantalones", "botas"]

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
# Dual-wield: llevar arma en la secundaria acelera el ataque (mas turnos). La
# velocidad final tiene DOS componentes (ver loadout_mods):
#  1) Un bonus fijo por llevar dos armas, DECRECIENTE segun lo rapida que ya sea
#     la principal (a la daga, ya en el tope de 1 mano, se le da menos empujon
#     extra que a un arma lenta) para no desbordar frente a las armas a 2 manos.
#  2) Un extra que suma la PROPIA velocidad de la secundaria por encima de la
#     linea base (ONE_HAND_VEL_MIN): una daga de secundaria aporta velocidad de
#     verdad; una maza (vel base, ONE_HAND_VEL_MIN) no aporta nada extra, ni
#     tampoco resta - solo dejar de restar/promediar ya evita que te frene.
#
# La rampa entera se BAJO (0.30/0.10/0.5 -> 0.20/0.05/0.35) porque el dual se comia a las armas a
# dos manos: doble espada corta rendia 1.20 de MV×velocidad y un mandoble 1.04, o sea el mismo daño
# pegando el triple de veces. Y un turno vale MAS que su daño: son mas criticos, mas aturdires y mas
# veces que puedes usar una habilidad o una pocion, y eso el MV×velocidad no lo mide. Asi que el dual
# tiene que quedar POR DEBAJO de las 2 manos en daño bruto (~1.00-1.11 contra ~1.16), no empatado.
const DUAL_BONUS_SLOW := 0.20      # bonus (1) cuando la principal = ONE_HAND_VEL_MIN
const DUAL_BONUS_FAST := 0.05      # bonus (1) cuando la principal = ONE_HAND_VEL_MAX
const ONE_HAND_VEL_MIN := 1.0      # velocidad_mult del arma a 1 mano mas lenta (maza/espada larga)
const ONE_HAND_VEL_MAX := 1.35     # velocidad_mult del arma a 1 mano mas rapida (daga)
const OFF_HAND_SPEED_WEIGHT := 0.35 # cuanto de la velocidad "extra" de la secundaria se suma (2)
# Cuanto cuenta la mejora de RAPIDEZ de la mano SECUNDARIA. La de la principal cuenta ENTERA; esta,
# la mitad. Es una mano, no un adorno: antes se ignoraba del todo (se leia el velocidad_mult crudo
# del .tres para el punto (2) y el vel_mult resuelto solo se cogia de la principal), asi que mejorar
# en Rapidez el arma de la izquierda era tirar el dinero... mientras la ficha te pintaba el numero
# mejorado en las dos manos.
const OFF_HAND_RAPIDEZ_PESO := 0.5
# Bloqueo base al Defender (sin secundaria); la secundaria/escudo suma encima.
const DEFEND_BLOCK_BASE := 0.20   # (30/11) la CAPA de Defender (antes 0.30 sumado): ver StatsMath.capa

# --- TIER de equipo: multiplicador del RAW (sin duplicar .tres) ---
# Mejorar la MISMA arma/armadura = subir su tier. GEOMETRICO: tier^(t-1). Solo
# escala NUMEROS (raw del arma, DEF de la armadura), SIN techo; NO toca la
# reduccion % (acotada por tipo) ni la identidad (motion_value/velocidad). Deja
# listo el enganche para la tienda/crafteo futuros. Provisional; se afina con Excel.
const TIER_GROWTH := 2.2   # t1 x1, t2 x2.2, t3 x4.84

func tier_mult(tier: int) -> float:
	return pow(TIER_GROWTH, float(maxi(tier, 1) - 1))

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

# ¿Tiene meta propia (pieza forjada, tuya o ajena)? Pregunta sin crearla, a diferencia de meta_de.
func tiene_meta(item: Resource) -> bool:
	return item != null and (item_meta.has(item) or item.has_meta(META_AJENA))

# La meta si la tiene (tuya o ajena), o {} si no: LEER sin crear. Para quien pregunta por cualquier objeto
# (runas, fichas, celdas) y no debe dejar metas por defecto colgando como haria meta_de.
func meta_si_hay(item: Resource) -> Dictionary:
	if item == null:
		return {}
	if item.has_meta(META_AJENA):
		return item.get_meta(META_AJENA)
	return item_meta.get(item, {})

# Meta de un item, creandola por defecto (T1/Comun/sin mejoras) la primera vez.
func meta_de(item: Resource) -> Dictionary:
	if item == null:
		return _meta_por_defecto()
	if item.has_meta(META_AJENA):
		return item.get_meta(META_AJENA)
	if not item_meta.has(item):
		item_meta[item] = _meta_por_defecto()
	return item_meta[item]

# 'banda' = el sub-tier del MINERAL con el que se hizo (su mejora_min: 0 en bruto, 3 veteado,
# 9 profundo). Hoy solo lo usan las HERRAMIENTAS, donde decide cuantos golpes te ahorras
# (Upgrades.TOOL_GOLPES_MENOS); en armas y armaduras se queda en 0 y no lo lee nadie.
#
# Todo el que lo lea tiene que hacerlo con int(m.get("banda", 0)) y NUNCA con m["banda"]: las metas
# de las partidas guardadas antes del 29/07 no lo traen. Por eso tampoco hace falta migracion ni
# subir VERSION_ACTUAL — meta_datos se guarda como Array de dicts duplicados, no como lista de
# campos, asi que una clave nueva viaja sola.
func _meta_por_defecto() -> Dictionary:
	return {"tier": 1, "rareza": Upgrades.Rareza.COMUN, "mejoras": {}, "durabilidad": 1.0, "banda": 0}


func _meta(slot: String, pj: PersonajeData = null) -> Dictionary:
	var p: PersonajeData = pj if pj != null else lider()
	if not p.equip_meta.has(slot):
		p.equip_meta[slot] = _meta_por_defecto()   # personaje recien contratado / slot nuevo
	return p.equip_meta[slot]


# El objeto equipado en un slot de un personaje (o null). Directo sobre el pj y no via las
# propiedades equipped_*, que delegan en el LIDER: aqui hace falta el de cualquier miembro.
func _item_equipado_de(slot: String, pj: PersonajeData) -> Resource:
	if pj == null:
		return null
	match slot:
		"main": return pj.equipped_main
		"off":  return pj.equipped_off
		_:      return pj.get("equipped_" + slot) as Resource


# RE-ALIASA equip_meta con item_meta tras cargar la partida. Al equipar, equip_meta[slot] y
# item_meta[objeto] son EL MISMO dict (ver equipar_arma/armadura), pero al cargar se reconstruyen
# como copias profundas SEPARADAS: a partir de ahi divergen, y reparar/desgastar (que escriben en
# equip_meta) no se veian en inventario/ficha (que leen item_meta). Aqui se re-apunta cada slot
# equipado de CADA miembro del grupo al mismo dict de su objeto en item_meta, restaurando la
# invariante que el resto del codigo da por hecha. item_meta es del baul compartido, asi que el
# objeto que lleve cualquiera esta en el.
func _realinear_equip_meta() -> void:
	for pj in party:
		if pj == null:
			continue
		for slot in EQUIP_SLOTS:
			var item: Resource = _item_equipado_de(slot, pj)
			if item != null and item_meta.has(item):
				pj.equip_meta[slot] = item_meta[item]   # misma instancia: vuelven a ir a la par
func equip_tier(slot: String, pj: PersonajeData = null) -> int:
	return int(_meta(slot, pj)["tier"])
func equip_rareza(slot: String, pj: PersonajeData = null) -> int:
	return int(_meta(slot, pj)["rareza"])
func equip_mejoras(slot: String, pj: PersonajeData = null) -> Dictionary:
	return _meta(slot, pj)["mejoras"]

# ============================================================
#  DURABILIDAD / MANTENIMIENTO
#  El equipo se gasta al usarlo (arma por golpe dado, armadura por golpe recibido), penaliza
#  en combate segun lo gastado (con TOPE) y se ROMPE al llegar a 0 (penalizacion en acantilado).
#  Se repara pagando en el Herrero. La durabilidad vive en la meta por instancia (fraccion
#  0..1, 1.0 = llena), asi persiste sola y la comparten el item equipado y su copia del baul.
#  Guardamos FRACCION (no puntos): la mejora de Durabilidad sube el MAXIMO y hace que cada
#  golpe reste MENOS fraccion (dura mas), sin que reparar por % cueste mas por tener mas maximo.
# ============================================================
# El MAXIMO se monta TODO por PORCENTAJES sobre una base pequeña (ver max_durabilidad):
#   base × (tier) × (mejoras de Durabilidad) × (rareza)
# Por porcentajes A PROPOSITO: con bonos FLAT, un +30 se notaba cada vez menos segun crecia la
# base (sobre 100 es +30%, sobre una t2 de 140 ya solo +21%). Multiplicando, una mejora de
# Durabilidad rinde SIEMPRE lo mismo (+30%) la metas en una t1 comun o en una t3 obra maestra.
const DURABILIDAD_BASE := 10.0         # puntos de aguante de un item T1 COMUN sin mejoras
const DURABILIDAD_TIER_PCT := 0.40     # +40% de aguante por cada tier por encima de T1
const DURABILIDAD_MEJORA_PCT := 0.30   # +30% de aguante por cada mejora de Durabilidad
# Desgaste en PUNTOS (se convierte a fraccion dividiendo por el maximo, asi mas maximo = dura
# mas). A escala de la base de 10: un arma T1 comun aguanta 10/0.08 = 125 golpes (~1 expedicion).
# DUPLICADO (playtest): el equipo apenas se gastaba y reparar no llegaba a ser una decision.
const DESGASTE_ARMA := 0.08            # puntos que pierde el arma por golpe DADO (era 0.04)
const DESGASTE_ARMOR := 0.16           # puntos que pierde CADA pieza por golpe RECIBIDO (era 0.08)
const PENAL_MAX := 0.25                # tope de penalizacion mientras esta gastada (no rota)
const PENAL_ROTO := 0.75               # penalizacion al estar ROTA (acantilado): rinde el 25%
# Precio de reparar = coste_full × (% roto). Reparar por fraccion hace que mas maximo NO encarezca.
#
# El TIER va GEOMETRICO, no lineal. Antes era (1 + tier × 0.5), o sea que reparar un T2 costaba
# solo un x1.33 de un T1 (68 -> 90) mientras los ingresos de su zona se multiplicaban por ~7: en el
# piso 7 reparar la pieza entera valia menos de medio cristal y el mantenimiento dejaba de existir.
#
# El 3.3 NO es a ojo: es la misma escala que T2_PRECIO_MULT, que el juego ya deriva de la capacidad
# adquisitiva de los pisos 7-12 (cristales de categoria 8-9 = 256-324 frente a los 100-144 de la
# zona T1). Reparar es un servicio que te cobra el herrero, asi que sigue la escala de lo que cobra
# un tendero por tier y no la de la potencia (TIER_GROWTH 2.2). Con esto reparar cuesta ~1 cristal
# de la zona en los tres tiers, que es la proporcion que el T1 ya tenia.
#
# Es constante APARTE de T2_PRECIO_MULT a proposito, por lo mismo que aquella lo es de TIER_GROWTH:
# hablan de cosas distintas (una es el recargo del mostrador T2, esta el escalon por tier del
# herrero) y unificarlas ata dos balances que hay que poder mover por separado.
const REPARA_BASE := 67.5              # coste de reparar un T1 entero (era 45 x el factor lineal)
const REPARA_TIER_MULT := 3.3          # x3.3 por cada tier: T1 68, T2 223, T3 735
const REPARA_K_MEJ := 0.12

# Maximo de durabilidad (en puntos) de un slot equipado (arma o pieza de armadura, mismo modelo).
# TODO multiplicativo: el TIER, las mejoras de Durabilidad y la RAREZA son porcentajes sobre la
# base, asi cada uno rinde lo mismo en proporcion sin importar lo alto que este ya el maximo.
# Mas maximo = dura mas y cada golpe resta menos fraccion; NO encarece reparar (el precio es por
# % roto), asi que tier/rareza ademas abaratan el mantenimiento (reparas menos veces).
func max_durabilidad(slot: String, pj: PersonajeData = null) -> float:
	var tier: int = maxi(equip_tier(slot, pj), 1)
	var n: int = int((equip_mejoras(slot, pj) as Dictionary).get(Upgrades.DURABILIDAD, 0))
	var pieza: ArmorData = _pieza_equipada(slot, pj)
	return DURABILIDAD_BASE \
		* (1.0 + float(tier - 1) * DURABILIDAD_TIER_PCT) \
		* (1.0 + float(n) * DURABILIDAD_MEJORA_PCT) \
		* Upgrades.rareza_mult(equip_rareza(slot, pj)) \
		* (pieza.durabilidad_mult if pieza != null else 1.0)

# Maximo de durabilidad (en puntos) de un OBJETO del baul, de su propia meta. Espejo de
# max_durabilidad(slot, pj) pero por objeto: sirve para el menu de Mejora, donde la pieza puede no
# estar equipada y hay que enseñar cuanto sube el aguante una mejora de Durabilidad.
func max_durabilidad_item(item: Resource) -> float:
	if item == null:
		return 0.0
	var m: Dictionary = meta_de(item)
	var tier: int = maxi(int(m.get("tier", 1)), 1)
	var n: int = int((m.get("mejoras", {}) as Dictionary).get(Upgrades.DURABILIDAD, 0))
	return DURABILIDAD_BASE \
		* (1.0 + float(tier - 1) * DURABILIDAD_TIER_PCT) \
		* (1.0 + float(n) * DURABILIDAD_MEJORA_PCT) \
		* Upgrades.rareza_mult(int(m.get("rareza", 0))) \
		* ((item as ArmorData).durabilidad_mult if item is ArmorData else 1.0)

# Fraccion de durabilidad de un slot (1.0 llena, 0.0 rota). Retrocompat: sin la clave = llena.
func durabilidad_slot(slot: String, pj: PersonajeData = null) -> float:
	return clampf(float(_meta(slot, pj).get("durabilidad", 1.0)), 0.0, 1.0)

# Fraccion de durabilidad de un OBJETO (baul o equipado), de su propia meta. Para la UI.
func durabilidad_item(item: Resource) -> float:
	return clampf(float(meta_de(item).get("durabilidad", 1.0)), 0.0, 1.0)

# Texto de durabilidad de un item para las fichas/inventario/herrero: "87%" o "ROTO".
func durabilidad_txt_item(item: Resource) -> String:
	if item == null:
		return "—"
	var frac: float = durabilidad_item(item)
	return "ROTO" if frac <= 0.0 else "%d%%" % int(round(frac * 100.0))

# Color para el texto de durabilidad segun lo gastada (verde llena -> ambar -> rojo casi rota).
func durabilidad_color(item: Resource) -> Color:
	var f: float = durabilidad_item(item)
	if f <= 0.30:
		return Color(0.90, 0.35, 0.30)   # rojo: casi rota / rota
	if f <= 0.60:
		return Color(0.95, 0.75, 0.30)   # ambar: gastada
	return Color(0.55, 0.80, 0.55)       # verde: bien

# --- LAS DOS ESCALERAS DE COLOR DEL HUD -------------------------------------------------------
# Las dos cuentan lo mismo -"como de mal vas"- y por eso acaban las dos en rojo, pero recorren el
# camino al reves: la mochila se LLENA (blanco vacio -> rojo a tope) y el equipo se GASTA (blanco
# nuevo -> rojo roto). Van juntas aqui para que nadie las separe.
#
# Son APARTE de durabilidad_color (arriba) a proposito: aquella tiñe TEXTO en los menus, donde
# verde/ambar/rojo es la convencion de toda la vida y un texto blanco no diria nada. Estas tiñen un
# DIBUJO, y ahi el blanco es justo lo que lee como "metal sano".

# Interpola entre paradas [[x, Color], ...] ORDENADAS por x. Fuera de rango, se queda en el extremo.
func _rampa(paradas: Array, x: float) -> Color:
	if paradas.is_empty():
		return Color.WHITE
	if x <= float(paradas[0][0]):
		return paradas[0][1]
	for i in range(1, paradas.size()):
		var x0: float = float(paradas[i - 1][0])
		var x1: float = float(paradas[i][0])
		if x <= x1:
			var t: float = 0.0 if x1 <= x0 else (x - x0) / (x1 - x0)
			return (paradas[i - 1][1] as Color).lerp(paradas[i][1] as Color, t)
	return paradas[paradas.size() - 1][1]

# CARGA de la mochila: blanco vacio -> amarillo a media -> naranja oscuro al empezar a ir lento ->
# rojo a tope -> rojo oscuro cuando ya vas al minimo de velocidad.
#
# Los dos ultimos escalones NO son numeros inventados: son overload_threshold (donde empiezas a ir
# lento) y overload_threshold + overload_rango (donde tocas el suelo de velocidad, ver
# overload_speed_factor). Se leen de ahi para que tocar el balance mueva tambien el color.
func color_carga(ratio: float) -> Color:
	return _rampa([
		[0.0, Color(0.95, 0.95, 0.95)],                      # vacio: blanco
		[0.5, Color(0.95, 0.85, 0.20)],                      # medio: amarillo
		[overload_threshold, Color(0.90, 0.45, 0.10)],       # 90%: naranja oscuro (ya vas lento)
		[1.0, Color(0.85, 0.15, 0.15)],                      # lleno: rojo
		[overload_threshold + overload_rango, Color(0.45, 0.05, 0.05)],   # 110%: rojo oscuro
	], ratio)

# DESGASTE de una pieza: entera es blanca y rota es roja (justo al reves que la mochila).
func color_desgaste(frac: float) -> Color:
	return _rampa([
		[0.0, Color(0.85, 0.15, 0.15)],     # rota: rojo
		[0.25, Color(0.90, 0.45, 0.10)],    # naranja
		[0.5, Color(0.95, 0.85, 0.20)],     # amarillo
		[1.0, Color(0.95, 0.95, 0.95)],     # entera: blanco
	], clampf(frac, 0.0, 1.0))


# Multiplicador de rendimiento por desgaste (daño del arma / proteccion de la pieza).
# Gastada: rampa lineal con TOPE PENAL_MAX. Rota (frac<=0): acantilado a 1-PENAL_ROTO.
func durabilidad_mult(frac: float) -> float:
	if frac <= 0.0:
		return 1.0 - PENAL_ROTO
	return 1.0 - PENAL_MAX * (1.0 - clampf(frac, 0.0, 1.0))

# Resta desgaste a un slot (arma/pieza), en fraccion = puntos/max. No baja de 0 (roto).
# 'pj' = de quien es el equipo (null = el lider): en el combate en grupo cada uno gasta LO SUYO,
# y quien encaja el golpe no siempre es el que llevas delante.
func _desgastar_slot(slot: String, puntos: float, pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else lider()
	if not p.equip_meta.has(slot):
		return
	var maxd: float = max_durabilidad(slot, p)
	if maxd <= 0.0:
		return
	var antes: float = durabilidad_slot(slot, p)
	var frac: float = clampf(antes - puntos / maxd, 0.0, 1.0)
	p.equip_meta[slot]["durabilidad"] = frac
	_avisar_durabilidad(slot, p, antes, frac)


# --- AVISO DE DURABILIDAD --------------------------------------------------------------------
# En el playtest, un tanque jugo MEDIA EXPEDICION con cuatro piezas ROTAS y las grebas al 2%, sin
# manera de enterarse: la durabilidad solo se veia entrando pieza a pieza en el menu. Y le pasa al
# tanque antes que a nadie, porque encajar un golpe desgasta armadura (ver desgastar_armadura), o
# sea justo al que mas le duele quedarse sin ella.
#
# UNA VEZ POR PIEZA Y UMBRAL sin guardar nada: se mira si el golpe CRUZA el liston (antes por
# encima, ahora por debajo). Como reparar deja la pieza a 1.0, el siguiente desgaste vuelve a
# cruzarlo y vuelve a avisar, que es lo que se quiere.
const DUR_AVISO_GASTADA := 0.25   # pildora discreta en la esquina
# Con su "de" + articulo, para "Durabilidad del peto de Dasui" (el % tiene que decir de que es).
const DUR_DE := {
	"main": "del arma", "off": "de la mano secundaria", "casco": "del casco", "pecho": "del peto",
	"manos": "de los guanteletes", "pantalones": "de las grebas", "botas": "de las botas"}

func _avisar_durabilidad(slot: String, p: PersonajeData, antes: float, ahora: float) -> void:
	if ahora >= antes:
		return
	# EN MULTI la pelea la resuelve UNA maquina para todos, asi que aqui pasa tambien el equipo del
	# personaje de otro humano: sus avisos son suyos, no mios. El desgaste le vuelve en el lote
	# (desgaste_a_dict, "dur") y el aviso le sale al aplicarlo (Net.partida.aplicar_desgaste).
	if not plantilla.has(p):
		return
	var hud: Node = get_tree().get_first_node_in_group("hud") if is_inside_tree() else null
	if hud == null:
		return
	var pieza: String = String(DUR_DE.get(slot, "de " + slot))
	if ahora <= 0.0 and antes > 0.0:
		# Sin articulos ni participios concordados: por aqui pasan el peto, las grebas y el arma, y
		# "ROTA" quedaba mal en la mitad. El 0% ya lo dice todo.
		if hud.has_method("mostrar_toast"):
			hud.mostrar_toast("💥 Durabilidad %s de %s: 0 %%. Rinde un %d %% menos hasta que se repare." % [
				pieza, p.nombre, roundi(PENAL_ROTO * 100.0)])
		print("[durabilidad] ROTA: %s de %s" % [pieza, p.nombre])
	elif ahora <= DUR_AVISO_GASTADA and antes > DUR_AVISO_GASTADA:
		if hud.has_method("mostrar_aviso_esquina"):
			hud.mostrar_aviso_esquina("Durabilidad %s de %s: %d %%" % [
				pieza, p.nombre, roundi(ahora * 100.0)], 3.0)
		print("[durabilidad] %s de %s al %d%%" % [pieza, p.nombre, roundi(ahora * 100.0)])

# Desgasta el ARMA de la mano indicada ("main"/"off") por un golpe dado. Los puños (sin arma)
# no se gastan (no hay pieza equipada de verdad).
func desgastar_arma(slot: String, pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else lider()
	if slot == "main" and p.equipped_main == null:
		return
	if slot == "off" and not (p.equipped_off is WeaponData):
		return
	_desgastar_slot(slot, DESGASTE_ARMA, p)

# EL ESCUDO se gasta al PARAR un golpe con la guardia levantada (Defender), como el arma al darlo (09/10, el
# jefe: "cuando te defiendes y paras el golpe se gasta el escudo"). Sin guardia no lo toca: no lo has usado.
func desgastar_escudo(pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else lider()
	if p != null and p.equipped_off is ShieldData:
		_desgastar_slot("off", DESGASTE_ARMA, p)

# LA MAGIA gasta lo que la canaliza: la VARITA de la secundaria y el arma magica de la principal (baston),
# un golpe de arma por conjuro soltado (09/10, el jefe: "cuando tiras magias con una varita se gasta").
func desgastar_por_magia(pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else lider()
	if p == null:
		return
	if p.equipped_off is WandData:
		_desgastar_slot("off", DESGASTE_ARMA, p)
	if p.equipped_main is WeaponData and (p.equipped_main as WeaponData).es_magica:
		_desgastar_slot("main", DESGASTE_ARMA, p)

# Desgasta TODAS las piezas de armadura equipadas por un golpe recibido (un poco cada una).
func desgastar_armadura(pj: PersonajeData = null) -> void:
	for slot in ["casco", "pecho", "manos", "pantalones", "botas"]:
		if _pieza_equipada(slot, pj) != null:
			_desgastar_slot(slot, DESGASTE_ARMOR, pj)

func _pieza_equipada(slot: String, pj: PersonajeData = null) -> ArmorData:
	var p: PersonajeData = pj if pj != null else lider()
	match slot:
		"casco": return p.equipped_casco as ArmorData
		"pecho": return p.equipped_pecho as ArmorData
		"manos": return p.equipped_manos as ArmorData
		"pantalones": return p.equipped_pantalones as ArmorData
		"botas": return p.equipped_botas as ArmorData
	return null

# Precio de reparar un slot al 100%: coste_full × fraccion rota (0 si esta llena).
func precio_reparar(slot: String, pj: PersonajeData = null) -> int:
	var frac: float = durabilidad_slot(slot, pj)
	if frac >= 1.0:
		return 0
	var tier: int = equip_tier(slot, pj)
	var n: int = Upgrades.total_mejoras(equip_mejoras(slot, pj))
	var coste_full: float = REPARA_BASE * pow(REPARA_TIER_MULT, float(maxi(tier, 1) - 1)) \
		* (1.0 + float(n) * REPARA_K_MEJ)
	return maxi(1, int(round(coste_full * (1.0 - frac))))

# Repara un slot al 100% cobrando su precio. false si ya esta lleno o no puedes pagar.
func reparar_slot(slot: String, pj: PersonajeData = null) -> bool:
	var precio: int = precio_reparar(slot, pj)
	if precio <= 0:
		return false
	if not gastar(precio):
		return false
	_meta(slot, pj)["durabilidad"] = 1.0
	return true

# Slots reparables (equipados y dañados). El puño (main vacio) no cuenta.
func _slots_reparables(pj: PersonajeData = null) -> Array:
	var out: Array = []
	for slot in EQUIP_SLOTS:
		if _slot_es_equipo(slot, pj) and precio_reparar(slot, pj) > 0:
			out.append(slot)
	return out

# True si el slot tiene una pieza reparable equipada: arma, ESCUDO, VARITA o armadura (los puños no).
# Escudo y varita entran el 09/10 (playtest: "la reparacion no detecta los escudos"): los encargos ya los
# gastaban desde el 20/09 y no habia donde arreglarlos; y desde el 09/10 se gastan tambien peleando.
func _slot_es_equipo(slot: String, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else lider()
	match slot:
		"main": return p.equipped_main != null
		"off": return p.equipped_off != null
		_: return _pieza_equipada(slot, p) != null

# Coste total de reparar todo el equipo dañado. Sin argumento, el del GRUPO ENTERO: el herrero
# repara lo de los tres de una tacada, que es lo que espera cualquiera al pulsar "REPARAR TODO".
func precio_reparar_todo(pj: PersonajeData = null) -> int:
	var total: int = 0
	for p in ([pj] if pj != null else party):
		for slot in _slots_reparables(p):
			total += precio_reparar(slot, p)
	return total

# Repara TODO el equipo dañado si puedes pagar la suma. Devuelve lo gastado (0 si no llega/nada).
func reparar_todo(pj: PersonajeData = null) -> int:
	var total: int = precio_reparar_todo(pj)
	if total <= 0 or not gastar(total):
		return 0
	for p in ([pj] if pj != null else party):
		for slot in _slots_reparables(p):
			_meta(slot, p)["durabilidad"] = 1.0
	return total

# --- Setters (los usa el panel de debug / futura tienda) ---
func set_equip_tier(slot: String, t: int) -> void:
	equip_meta[slot]["tier"] = maxi(1, t)
func set_equip_rareza(slot: String, r: int) -> void:
	equip_meta[slot]["rareza"] = clampi(r, 0, Upgrades.RAREZA_SLOTS.size() - 1)
	_recortar_mejoras(slot)  # la nueva rareza puede admitir menos mejoras
# Suma delta (+/-) a una categoria de mejora, respetando el maximo de la rareza.
func add_mejora(slot: String, cat: String, delta: int) -> void:
	var mj: Dictionary = equip_meta[slot]["mejoras"]
	var actual: int = int(mj.get(cat, 0))
	var nuevo: int = maxi(0, actual + delta)
	if delta > 0 and Upgrades.total_mejoras(mj) >= Upgrades.rareza_slots(equip_rareza(slot)):
		return  # sin slots libres
	if nuevo == 0:
		mj.erase(cat)
	else:
		mj[cat] = nuevo
# Recorta el total de mejoras al maximo de la rareza (quita de las ultimas categorias).
func _recortar_mejoras(slot: String) -> void:
	var mj: Dictionary = equip_meta[slot]["mejoras"]
	var maxm: int = Upgrades.rareza_slots(equip_rareza(slot))
	while Upgrades.total_mejoras(mj) > maxm:
		var claves: Array = mj.keys()
		var k: String = claves[claves.size() - 1]
		mj[k] = int(mj[k]) - 1
		if int(mj[k]) <= 0:
			mj.erase(k)
# Cobertura de cada slot para la MEDIA PONDERADA de la reduccion (suma 1.0). El
# pecho cubre lo mas; manos/botas lo menos. Un slot VACIO aporta 0 -> baja la media
# (premia el set completo pero permite mezclar/ir sin armadura).
const COBERTURA_CASCO := 0.20
const COBERTURA_PECHO := 0.35
const COBERTURA_MANOS := 0.125
const COBERTURA_PANTALONES := 0.20
const COBERTURA_BOTAS := 0.125

# La cobertura POR NOMBRE DE SLOT, en un solo sitio. Existe porque la ficha de una pieza tiene que
# poder decir lo que esa pieza aporta DE VERDAD a la reduccion (su % x su cobertura), y hasta ahora
# las coberturas solo vivian dentro de la tabla de armor_mods: la ficha ensenaba "Reduccion 11%" y
# el jugador leia que llevar SOLO el peto le daba un 11%, cuando le da un 3.85%.
# El orden del diccionario es el mismo que el de ArmorData.Slot (ver cobertura_de_pieza).
const COBERTURA_SLOT := {
	"casco": COBERTURA_CASCO, "pecho": COBERTURA_PECHO, "manos": COBERTURA_MANOS,
	"pantalones": COBERTURA_PANTALONES, "botas": COBERTURA_BOTAS,
}


func cobertura_slot(slot: String) -> float:
	return float(COBERTURA_SLOT.get(slot, 0.0))


# La cobertura de una PIEZA, que sabe su propio slot (ArmorData.Slot). Las claves de COBERTURA_SLOT
# van en el mismo orden que el enum, asi que basta con indexar.
func cobertura_de_pieza(a: ArmorData) -> float:
	if a == null:
		return 0.0
	var nombres: Array = COBERTURA_SLOT.keys()
	var i: int = int(a.slot)
	return float(COBERTURA_SLOT[nombres[i]]) if i >= 0 and i < nombres.size() else 0.0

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
	return hechizos_disponibles(p).size() > 0

# Mana maximo del jugador segun su Magia (para el HUD; en combate lo lleva el Combatant).
# Con los ESTADOS puestos (abilities_eff_de): un plato de Magia sube el maná maximo de verdad.
func player_max_mp(pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else lider()
	return StatsMath.max_mp_jugador(abilities_eff_de(p), p.base_mp)   # misma formula que en combate

# Vida MAXIMA de un personaje con sus stats actuales (para la barra de HP fuera de combate
# y el tope de la cura). Mismo calculo que crear_player_combatant, estados incluidos: comer un plato
# de Resistencia sube la vida maxima, y al caducar la vida se recorta (ver recortar_a_los_maximos).
func player_max_hp(pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else lider()
	# + la Vida % de las runas (09/10: en la pelea si estaba y aqui no; la barra del mapa y el tope de las curas se
	# quedaban en la vida sin runas).
	return StatsMath.max_hp_jugador(abilities_eff_de(p), p.base_hp) * Runas.vida_mult(p)   # misma formula que en combate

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
	return maxf(0.5, float(spell.coste_mana) * (1.0 - float(loadout_mods(p)["mana_reduccion"])))


# --- EL HECHIZO CON EL QUE ABRES LA PELEA (recitado en el mapa) -------------------------------
# Cuando el conjuro que has cantado fuera IMPACTA, no se resuelve ahi: se APUNTA aquí y lo cobra la
# pantalla de combate en cuanto se monta, por el camino normal de un hechizo. Así el daño, los
# estados, el área, los rebotes, la muerte y la excelia de Magia salen exactamente igual que si lo
# hubieras lanzado dentro, sin una segunda implementación que se desincronice con la primera.
#
# Es una nota de UN SOLO USO y de un solo hueco: se pone justo antes de abrir la pelea y se consume
# al montarla. Si la pelea no llega a abrirse, quien lo apuntó lo borra.
var _hechizo_entrada: Dictionary = {}
# Cuanto se espera a que la pelea se monte antes de dar el conjuro por perdido. En solitario es
# inmediato; en multi, pedir pelea es una vuelta por la red (y el dueño del piso puede decir que no,
# o mandarte a UNIRTE a la pelea de otro, que ya se ejecuta en su maquina y no en la tuya).
const HECHIZO_ENTRADA_ESPERA := 5.0
var _hechizo_entrada_t: float = 0.0

# 'apoyo' = si es una magia de apoyo echada a alguien que estaba PELEANDO: {peer, nombre, grupo}. Viaja
# con la ficha al unirte a esa pelea y el anfitrion la dirige a ese aliado (combat.aplicar_casteo_entrante).
func apuntar_hechizo_de_entrada(spell: SpellData, enemigo: Node, pj: PersonajeData,
		apoyo: Dictionary = {}) -> void:
	_hechizo_entrada = {"spell": spell, "enemigo": enemigo, "pj": pj, "apoyo": apoyo}
	_hechizo_entrada_t = HECHIZO_ENTRADA_ESPERA


func olvidar_hechizo_de_entrada() -> void:
	_hechizo_entrada = {}
	_hechizo_entrada_t = 0.0


# EL CANTO QUE TE INTERRUMPIERON. Estabas recitando en el mapa y te ha caido encima una pelea: el
# conjuro no se tira, se sigue DENTRO por la frase que llevabas. Es la hermana de arriba, y viaja por
# los mismos dos caminos de entrada; la diferencia es que aqui no hay nada que cobrar ni que
# devolver (el maná se paga al soltarlo), asi que si la pelea no se monta aqui, no se pierde nada.
var _canto_a_medias: Dictionary = {}

func apuntar_canto_a_medias(spell: SpellData, frase: int, pj: PersonajeData) -> void:
	if spell == null:
		return
	_canto_a_medias = {"spell": spell, "frase": frase, "pj": pj}


func _soltar_canto_a_medias(combat: Node, pj: PersonajeData, pe: PeleaViva = null) -> void:
	if pe == null:
		pe = pelea
	if _canto_a_medias.is_empty() or combat == null:
		return
	if _canto_a_medias.get("pj") != pj:
		return   # el canto era de otro: no es el que entra ahora
	var nota := _canto_a_medias
	_canto_a_medias = {}
	var idx: int = pe.aliados_pjs.find(pj)
	if idx < 0 or not combat.has_method("retomar_canto"):
		return
	combat.retomar_canto(nota.get("spell"), int(nota.get("frase", 0)), idx)


# El conjuro apuntado CADUCA si la pelea no llega a abrirse aqui. Pasa en multi: el bicho era de
# otro y la pelea acaba ejecutandose en SU maquina (te unes como espejo), asi que este hechizo no
# tiene donde soltarse. En ese caso se DEVUELVE el maná: lo has recitado bien, no es culpa tuya.
# Lo tickea el jugador (ver player._physics_process).
func tick_hechizo_de_entrada(delta: float) -> void:
	if _hechizo_entrada.is_empty():
		return
	_hechizo_entrada_t -= delta
	if _hechizo_entrada_t > 0.0:
		return
	var pj: PersonajeData = _hechizo_entrada.get("pj")
	var spell: SpellData = _hechizo_entrada.get("spell")
	_hechizo_entrada = {}
	if pj == null or spell == null:
		return
	var devuelto: float = coste_mana_efectivo(spell, pj)
	pj.current_mp = minf(player_max_mp(pj), player_mp(pj) + devuelto)
	print("[casteo] la pelea no se abrio aqui: %s se pierde y se devuelven %.2f MP" % [
		spell.nombre, devuelto])
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("mostrar_toast"):
		hud.mostrar_toast("El conjuro se disipa sin llegar a ninguna pelea. Se te devuelve el maná.")


# Se lo pasa a la pantalla de combate y lo borra. El bicho viaja como INDICE dentro de los enemigos
# de la pelea: es lo único que significa lo mismo dentro de ella (el nodo del mapa no le sirve).
func _soltar_hechizo_de_entrada(combat: Node, pj: PersonajeData, pe: PeleaViva = null) -> void:
	if pe == null:
		pe = pelea
	if _hechizo_entrada.is_empty() or combat == null:
		return
	var nota := _hechizo_entrada
	_hechizo_entrada = {}
	# Solo lo cobra QUIEN lo lanzó: si te unes a una pelea y el conjuro apuntado era de otro, no es
	# tuyo. (Hoy solo puede haber uno, pero esto lo deja atado si mañana hay más.)
	if nota.get("pj") != pj:
		return
	var idx: int = pe.enemigos.find(nota.get("enemigo"))
	var idx_lanza: int = pe.aliados_pjs.find(pj)
	if idx < 0 or idx_lanza < 0 or not combat.has_method("hechizo_de_entrada"):
		return
	combat.hechizo_de_entrada(nota.get("spell"), idx, idx_lanza)


# --- EL CONJURO CARGADO (04/11, el jefe) -------------------------------------------------------
#
# Recitado entero en el mapa (y ya pagado), pero sin soltar: andas con el y eliges donde cae
# (conjuro_cargado.gd). Viaja con la ficha a cualquier pelea en la que entres: con 'punto' sale solo en tu
# turno; sin el, te deja apuntarlo (combat_magia._mostrar_disparo). No caduca: el precio ya lo has pagado.
var _conjuro_cargado: Dictionary = {}

func cargar_conjuro(spell: SpellData, pj: PersonajeData) -> void:
	_conjuro_cargado = {"spell": spell, "pj": pj}


# El del lider (null = ninguno). De otro personaje no cuenta: lo lleva el que lo recito.
func conjuro_cargado() -> SpellData:
	return _conjuro_cargado.get("spell") if _conjuro_cargado.get("pj") == lider() else null


func sitio_de_conjuro(punto: Variant) -> void:
	if _conjuro_cargado.is_empty():
		return
	if punto is Vector2:
		_conjuro_cargado["punto"] = punto
	else:
		_conjuro_cargado.erase("punto")


func conjuro_con_sitio() -> bool:
	return _conjuro_cargado.get("punto") is Vector2


func olvidar_conjuro_cargado() -> void:
	_conjuro_cargado = {}


# --- EL CONJURO QUE TE LLEVAS A LA PELEA DE OTRO ----------------------------------------------
#
# Las dos notas de arriba solo saben soltarse en una pelea QUE SE EJECUTA AQUI. Cuando te UNES a la
# de un compañero, la pelea corre en SU maquina y tu abres un espejo, asi que no habia donde
# soltarlas: el conjuro que acababas de cantar se disipaba a los 5 s (con el maná devuelto) y el
# canto a medias se quedaba colgado. Recitabas, te metias a ayudar, y el trabajo se perdia.
#
# Ahora la nota VIAJA con la ficha y el anfitrion la siembra en el doble (combat.aplicar_casteo_
# entrante). El flujo de turnos de siempre hace el resto: al llegar tu turno te saldra el disparo
# (o la frase por la que ibas), pedido a TU pantalla porque el doble es tuyo.
var _casteo_en_vuelo: Dictionary = {}

# Lo que se lleva ese personaje, si lleva algo. CONSUME la nota: dejarla apuntada haria que
# tick_hechizo_de_entrada devolviera el maná de un conjuro que SI ha entrado en la pelea.
#   {"ruta": String, "frase": int, "pagado": bool}
#   pagado=true  -> venia YA TERMINADO del mapa, y su maná se gasto en casteo_mapa
#   pagado=false -> canto a medias: el maná se cobra al soltarlo, como siempre
# OJO: NO limpia _casteo_en_vuelo al entrar. Se llama en bucle, una vez por personaje del grupo, y
# solo UNO puede traer nota; si limpiara aqui, la llamada del segundo (que devuelve {}) borraria la
# del primero y ya no habria nada que devolver si la union se deniega. Lo limpia quien abre el
# viaje: Net.peleas.solicitar_unirse (ver soltar_casteo_en_vuelo).
func casteo_para_viajar(pj: PersonajeData) -> Dictionary:
	if not _conjuro_cargado.is_empty() and _conjuro_cargado.get("pj") == pj:
		var sp0: SpellData = _conjuro_cargado.get("spell")
		var nota0 := _conjuro_cargado
		_conjuro_cargado = {}
		_casteo_en_vuelo = {"nota": "cargado", "datos": nota0}
		var d0: Dictionary = {"ruta": sp0.resource_path, "frase": sp0.longitud(), "pagado": true}
		if nota0.get("punto") is Vector2:
			d0["punto"] = [(nota0["punto"] as Vector2).x, (nota0["punto"] as Vector2).y]
		return d0
	if not _hechizo_entrada.is_empty() and _hechizo_entrada.get("pj") == pj:
		var sp: SpellData = _hechizo_entrada.get("spell")
		if sp != null:
			_casteo_en_vuelo = {"nota": "entrada", "datos": _hechizo_entrada}
			_hechizo_entrada = {}
			_hechizo_entrada_t = 0.0
			# La frase es la ULTIMA + 1 = "ya esta terminado": es lo que mira combat._begin_player_turn
			# para ir al disparo en vez de al examen.
			return {"ruta": sp.resource_path, "frase": sp.longitud(), "pagado": true,
				"apoyo": (_casteo_en_vuelo["datos"] as Dictionary).get("apoyo", {})}
	if not _canto_a_medias.is_empty() and _canto_a_medias.get("pj") == pj:
		var sp2: SpellData = _canto_a_medias.get("spell")
		if sp2 != null:
			var fr: int = int(_canto_a_medias.get("frase", 0))
			_casteo_en_vuelo = {"nota": "medias", "datos": _canto_a_medias}
			_canto_a_medias = {}
			return {"ruta": sp2.resource_path, "frase": fr, "pagado": false}
	return {}


# La union se denegó: la nota vuelve a su sitio. NO es opcional — para mandarla ya se le corto el
# canto al jugador, asi que sin esto el conjuro (y su maná) se pierden sin que nadie lo cuente. Con
# la nota de vuelta, tick_hechizo_de_entrada hace lo de siempre y devuelve el maná a los 5 s.
func devolver_casteo_en_vuelo() -> void:
	if _casteo_en_vuelo.is_empty():
		return
	var v := _casteo_en_vuelo
	_casteo_en_vuelo = {}
	if String(v.get("nota", "")) == "cargado":
		# Sigue cargado, pero el sitio era para la pelea que no ha sido: lo eliges otra vez.
		_conjuro_cargado = v["datos"]
		_conjuro_cargado.erase("punto")
	elif String(v.get("nota", "")) == "entrada":
		_hechizo_entrada = v["datos"]
		_hechizo_entrada_t = HECHIZO_ENTRADA_ESPERA
	else:
		_canto_a_medias = v["datos"]


# La union salio bien (o se empieza otra): lo que estuviera en vuelo ya no vuelve. Sin esto, una
# nota vieja de una union denegada podria resucitar en la SIGUIENTE.
func soltar_casteo_en_vuelo() -> void:
	_casteo_en_vuelo = {}


# ¿Lleva encima un arma MAGICA (bastón en la principal o varita en la secundaria)? Es lo que permite
# recitar en el mapa. El criterio no se repite: es el mismo _es_arma_magica que usa la forja.
# LA HABILIDAD CARGAR: va siempre con el arco y la ballesta, fuera de los cuatro huecos (ver _aplicar_loadout).
const HAB_CARGAR: AbilityData = preload("res://resources/abilities/cargar.tres")
const HAB_UNTAR: AbilityData = preload("res://resources/abilities/untar.tres")

# La municion de material que hay en la BOLSA para esta arma (WeaponData.Tipo): [{md, n}], de la que pega
# mas a la que menos.
func municion_en_bolsa(arma: int) -> Array:
	var cuenta: Dictionary = {}
	for it in bolsa.montones():
		var md: MunicionData = it.data as MunicionData
		if md != null and md.arma == arma:
			cuenta[md] = int(cuenta.get(md, 0)) + int(it.n)
	var out: Array = []
	for md in cuenta:
		out.append({"md": md, "n": int(cuenta[md])})
	out.sort_custom(func(a, b): return float(a["md"].dano_bonus) > float(b["md"].dano_bonus))
	return out

# SACA de la bolsa hasta 'n' de 'md', de la MEJOR calidad a la peor, y devuelve sus calidades en ese orden.
func sacar_municion_de_bolsa(md: MunicionData, n: int) -> Array:
	# El enum de calidad NO va en orden (INTACTO es 0 y PURO 4): se recorre por su rango de verdad.
	var cals: Array = []
	for cal in [MaterialItem.Calidad.PURO, MaterialItem.Calidad.INTACTO, MaterialItem.Calidad.NORMAL,
			MaterialItem.Calidad.DANADO, MaterialItem.Calidad.ROTO]:
		var q: int = bolsa.quitar_material(md, int(cal), n - cals.size())
		for k in q:
			cals.append(int(cal))
		if cals.size() >= n:
			break
	return cals

# Devuelve a la BOLSA municion [[MunicionData, calidad]] (lo que se cargo y no se disparo).
func devolver_municion_a_bolsa(lista: Array) -> void:
	for par in lista:
		var md: MunicionData = par[0] as MunicionData
		if md != null:
			bolsa.anadir_de(md, int(par[1]))

# ¿Lleva un ARCO o una BALLESTA en la principal? Es lo que hace que el ataque del mapa dispare de lejos.
# Devuelve a la bolsa la municion cargada que el arma de ahora no dispara (cambiar de arco a ballesta o a otra).
func _soltar_municion_que_no_encaja(p: PersonajeData) -> void:
	if p.municion_cargada.is_empty():
		return
	var md: MunicionData = load(String(p.municion_cargada.get("ruta", ""))) as MunicionData
	var w: WeaponData = p.equipped_main as WeaponData
	if md != null and w != null and int(w.tipo) == md.arma:
		return
	var lista: Array = []
	if md != null:
		for cal in (p.municion_cargada.get("cals", []) as Array):
			lista.append([md, int(cal)])
	devolver_municion_a_bolsa(lista)
	p.municion_cargada = {}

func lleva_arma_distancia(pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else lider()
	return p != null and Forge.es_de_distancia(p.equipped_main)

func lleva_arma_magica(pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else lider()
	return _es_arma_magica(p.equipped_main) or _es_arma_magica(p.equipped_off)

# True si la escena actual es el PUEBLO (donde se puede cambiar de equipo). Lo consulta
# el menu de personaje para habilitar/bloquear los cambios de armas/armadura.
func en_pueblo() -> bool:
	var s: Node = get_tree().current_scene
	return s != null and s.scene_file_path.ends_with("town.tscn")

# --- OBJETOS / pociones ---
# UN LIBRO QUE YA TE HAS LEIDO NO ENTRA EN LA BOLSA: se convierte en monedas al vuelo y se avisa.
#
# El problema que resuelve es de sitio, no de dinero: las curiosidades del gacha son el 65% de lo que
# cae, se leen UNA vez y despues no valen para nada, asi que la bolsa se llenaba de libros muertos que
# habia que ir vendiendo a mano de uno en uno. Sin esto, media pestaña de consumibles eran tomos ya
# leidos.
#
# DOS MOTIVOS PARA QUE UN LIBRO SE VENDA SOLO, y no son el mismo:
#
#   1. YA ESTA LEIDO. Criterio: 'tocho_aporta_algo'. Un grimorio y un tomo de sabiduria SIEMPRE
#      entran aunque los tengas leidos, y cada uno por su motivo -- el grimorio se lo puede estudiar
#      OTRO del grupo, y el sabio suelta excelia CADA VEZ que se lee.
#
#   2. YA TIENES UNO EN LA BOLSA, y es una CURIOSIDAD. Ahi el tope es UNA copia: leerla la mete en la
#      biblioteca y a partir de eso la segunda no sirve para nada, ni siquiera para otro personaje
#      (la biblioteca es de la partida, no de nadie -- ver Game.biblioteca).
#
#      Y ESTE TOPE ES SOLO PARA LAS CURIOSIDADES, a proposito. Un grimorio repetido se acumula porque
#      es la unica forma de enseñar el mismo hechizo a varios compañeros; un tomo de sabiduria se
#      acumula porque cada lectura vale excelia. Poner el tope a los tres se cargaria las dos cosas.
#
# Va aqui, en el embudo por el que entra TODO consumible, y no en el gacha ni en la recogida: si se
# pusiera en cada sitio, el dia que alguien añada una via nueva (un cofre, un encargo, un regalo por
# red) se olvidaria de ponerlo y la bolsa volveria a llenarse por ahi.
#
# Devuelve las MONEDAS pagadas (0 si entro todo). Si llegan varios de golpe y solo cabe uno, entra
# ese y se venden los demas.
func add_consumable(c: ConsumableData, n: int = 1) -> int:
	if c == null or n <= 0:
		return 0
	var caben: int = n
	var motivo: String = ""
	if not tocho_aporta_algo(c):
		caben = 0
		motivo = "ya leído"
	elif _tope_una_copia(c):
		caben = maxi(0, 1 - int(consumables.get(c, 0)))
		motivo = "ya tienes uno"
	var sobran: int = n - caben
	if caben > 0:
		consumables[c] = int(consumables.get(c, 0)) + caben
	if sobran <= 0:
		return 0
	var pago: int = precio_venta_consumible(c) * sobran
	ingresar(pago)
	print("[libro] '%s' (%s): se venden %d por %d." % [c.nombre, motivo, sobran, pago])
	_aviso_recogida("%s (%s)  +%d monedas" % [c.nombre, motivo, pago], sobran, "")
	return pago


# ¿Este libro esta limitado a UNA copia en la bolsa? Solo las curiosidades: ver el motivo 2 de
# add_consumable. Un grimorio (lleva hechizo) y un tomo de sabiduria (da excelia) no lo estan.
func _tope_una_copia(c: ConsumableData) -> bool:
	return c != null and c.es_tocho() and not c.es_tomo_sabio()

# Quita hasta n unidades de un consumible; devuelve cuantas quito de verdad (para el cofre multi).
func quitar_consumible(c: Resource, n: int) -> int:
	if c == null:
		return 0
	var tengo: int = int(consumables.get(c, 0))
	var quita: int = mini(tengo, maxi(0, n))
	if quita <= 0:
		return 0
	if tengo - quita <= 0:
		consumables.erase(c)
		_soltar_cebo_si_era(c)
	else:
		consumables[c] = tengo - quita
	return quita

# Si se acaba el cebo que llevas en el anzuelo, fuera del anzuelo tambien: dejarlo puesto seguia
# atrayendo peces con un cebo que ya no tienes. Va AQUI, en los dos sitios por donde sale un consumible
# (quitar y gastar), porque el cebo se iba por caminos que no lo miraban: venderlo en la tienda o
# meterlo en el cofre del hogar.
func _soltar_cebo_si_era(c: Resource) -> void:
	if c != null and cebo_activo == c:
		cebo_activo = null

# Total de pociones en el inventario (para el contador del HUD).
func consumibles_total() -> int:
	var t: int = 0
	for c in consumables:
		t += int(consumables[c])
	return t

# Quita 1 unidad de una poción (true si habia). Limpia la clave al llegar a 0.
func gastar_consumible(c: ConsumableData) -> bool:
	var n: int = int(consumables.get(c, 0))
	if n <= 0:
		return false
	n -= 1
	if n <= 0:
		consumables.erase(c)
		_soltar_cebo_si_era(c)
	else:
		consumables[c] = n
	return true

# --- CEBOS DE PESCA ---
# Recupera el cebo puesto al cargar una partida. Se llama DESPUES de rellenar `consumables`, porque
# solo se restaura si de verdad te quedan unidades: una partida vieja (sin el campo) o un .tres que
# ya no exista se quedan en null y pescas a pelo, sin un solo error por consola.
func _cargar_cebo(ruta: String) -> void:
	cebo_activo = null
	# El exists() no sobra: load() de una ruta que ya no esta escupe un ERROR por consola aunque
	# luego devuelvas null, y una partida vieja que apunte a un .tres retirado no es un fallo.
	if ruta == "" or not ResourceLoader.exists(ruta):
		return
	var c: Resource = load(ruta)
	if c is ConsumableData and (c as ConsumableData).es_cebo() and int(consumables.get(c, 0)) > 0:
		cebo_activo = c


# Los cebos del inventario, ordenados de menos a mas radio: es lo que pinta el menu del estanque.
func cebos() -> Array:
	var lista: Array = []
	for c in consumables:
		if c != null and int(consumables[c]) > 0 and (c as ConsumableData).es_cebo():
			lista.append(c)
	lista.sort_custom(func(a, b): return a.cebo_radio < b.cebo_radio)
	return lista


# Poner (o quitar, con null) el cebo del anzuelo. No gasta nada: ponerlo y quitarlo es gratis, lo
# que cuesta es PESCAR con el.
func poner_cebo(c: ConsumableData) -> void:
	if c != null and (not c.es_cebo() or int(consumables.get(c, 0)) <= 0):
		return
	cebo_activo = c


# Radio de atraccion efectivo del anzuelo ahora mismo, en px. 0 = sin cebo, o sea sin atraccion.
func cebo_radio() -> float:
	return cebo_activo.cebo_radio if cebo_activo != null else 0.0


# Tirar el dado del cebo AL COBRAR una pieza. Devuelve el aviso para el toast ("" si no hay nada que
# decir). Se llama SOLO desde FishingSpot._cobrar: si el pez se escapa o recoges el sedal no se
# gasta, que es lo que impide que fallar el tiron te cueste dos veces.
func gastar_cebo_al_cobrar() -> String:
	if cebo_activo == null:
		return ""
	if randf() >= CEBO_GASTO:
		return ""   # se ha aguantado en el anzuelo
	var c: ConsumableData = cebo_activo
	gastar_consumible(c)
	if int(consumables.get(c, 0)) > 0:
		return ""
	cebo_activo = null
	return "Se te ha acabado el cebo (%s)." % c.nombre


# USAR un consumible del inventario (lo que hace el boton "Usar"): una poción se BEBE, un
# grimorio se ESTUDIA y una piedra de retorno te SACA al pueblo. Punto unico para que la UI no
# tenga que saber cual es cual.
# 'pj' = a QUIEN se le da (null = el lider). Una poción se le puede dar a cualquiera del grupo;
# un grimorio lo estudia ese mismo personaje; la piedra de retorno saca a todos igual.
func usar_consumible(c: ConsumableData, pj: PersonajeData = null) -> bool:
	if c == null:
		return false
	if c.es_vuelta_pueblo():
		return volver_al_pueblo_con_objeto(c)
	# Un cebo no se "usa": se PONE, y solo hay un sitio donde eso significa algo (el estanque). Aqui
	# se planta para que el boton de Usar del inventario no se lo trague sin hacer nada.
	if c.es_cebo():
		return false
	if c.es_grimorio():
		return aprender_de_grimorio(c, pj)
	# El TOCHO va ANTES que el plato y la poción y DESPUES del grimorio: un tocho no lleva hechizo
	# (si lo llevara seria un grimorio de verdad) y tiene los campos de poción a 0, asi que si cayera
	# al final se lo tragaria beber_pocion_fuera y no pasaria nada al pulsar Leer.
	if c.es_tocho():
		return leer_tocho(c, pj)
	# El ANTIDOTO va por la misma puerta que el plato aunque se beba: los dos ponen un estado y ya,
	# y beber_pocion_fuera lo rechazaria de plano -- su primer filtro es "¿te hace falta vida o
	# mana?", y un antidoto no da ni lo uno ni lo otro.
	if c.es_plato() or c.es_brebaje_de_estado():
		return comer_plato(c, pj)
	return beber_pocion_fuera(c, pj)


# COMERSE UN PLATO (cocina). Le pone su estado largo (20 min) al que elijas del grupo, y solo a el:
# cada uno come lo suyo. Va por la ficha (PersonajeData.estados) y no por un Combatant porque esto
# pasa POR EL MAPA; al entrar en combate, restaurar_estados_de_ficha se lo lleva a la pelea solo.
#
# Solo se puede llevar UN plato puesto: comer otro sustituye al anterior. La exclusion NO se hace
# aqui —se hace en Combatant.apply_status por la "familia" del estado— para que valga igual comiendo
# en el mapa que comiendo en mitad de una pelea.
func comer_plato(c: ConsumableData, pj: PersonajeData = null) -> bool:
	if c == null or not (c.es_plato() or c.es_brebaje_de_estado()):
		return false
	var p: PersonajeData = pj if pj != null else lider()
	if p == null:
		return false
	if not gastar_consumible(c):
		return false
	# Se monta un Combatant de usar y tirar SOLO para reutilizar apply_status: es quien sabe de
	# inmunidades, de familias excluyentes y de stack_modes. Duplicar esa logica aqui seria pedir que
	# comer por el mapa y comer en combate acabaran comportandose distinto.
	var c_tmp := Combatant.new(p.nombre, 1, abilities_de(p), 1.0, 1.0, 1.0, 1.0)
	StatusEffects.aplicar_a(c_tmp, p.estados)
	# COCINA: el segundo efecto del desarrollo del cocinero. Se aplica AQUI y no al cocinar porque el
	# inventario apila por instancia de ConsumableData: sellar la potencia en el plato obligaria a
	# duplicar el recurso por cada rango y cada plato dejaria de apilar con los demas. La lectura es
	# "sabes cocinar, tu comida alimenta mas", y sube con el rango como todo lo demas.
	#
	# El bono del cocinero solo vale para la COMIDA: saber guisar no te hace mejor el antidoto.
	var escala: float = c.escala_efecto
	if c.es_plato():
		escala *= 1.0 + COCINA_POTENCIA_MAX * cocina_activa()
	for ap in c.efectos:
		if ap == null:
			continue
		c_tmp.apply_status(int(ap.estado), int(ap.turns), float(ap.magnitud),
			maxi(1, int(ap.stacks)), false, int(ap.cap), float(ap.mult), escala)
	p.estados = StatusEffects.estados_que_salen(c_tmp.statuses)
	refrescar_cache_estados(p)
	if c.es_plato():
		print("[cocina] %s se come %s" % [p.nombre, c.nombre])
	else:
		print("[objeto] %s se bebe %s" % [p.nombre, c.nombre])
	return true


# NOMBRE del plato que lleva puesto 'p', o "" si va sin comer. Para que el inventario avise de a
# quien le vas a tirar el plato que ya tenia (solo cabe uno).
func plato_puesto(p: PersonajeData) -> String:
	if p == null:
		return ""
	for d in p.estados:
		var def_: Dictionary = StatusEffects.def(int(d.get("id", -1)))
		if String(def_.get("familia", "")) == "plato":
			return String(def_.get("nombre", "?"))
	return ""


# VOLVER AL PUEBLO con un objeto (piedra de retorno): la comodidad que antes solo daba la puerta
# del piso del boss (dungeon_exit.gd), ahora comprada en la tienda. Solo DENTRO de la mazmorra y
# solo hasta el piso de alcance del objeto: mas hondo no te saca. Si no vale, NO se gasta (un
# objeto caro no se quema por un clic tonto, igual que el grimorio).
func volver_al_pueblo_con_objeto(c: ConsumableData) -> bool:
	if c == null or not c.es_vuelta_pueblo():
		return false
	# En combate/extraccion no: escaparse de una pelea con un clic seria un exploit. Hoy el
	# inventario ya no abre con un layer activo, pero esto no depende de que eso siga asi.
	if _active_layer != null:
		print("[retorno] No en mitad de un combate.")
		return false
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	if piso == null:
		print("[retorno] Ya estas en el pueblo.")
		return false
	if current_floor > c.piso_max_vuelta:
		print("[retorno] %s no llega tan hondo: alcanza hasta el piso %d y estas en el %d." % [
			c.nombre, c.piso_max_vuelta, current_floor])
		return false
	if not gastar_consumible(c):
		return false
	var desde: int = current_floor
	cerrar_menu()   # lo usas DESDE el inventario: sin esto llegas al pueblo congelado y en pausa
	print("[retorno] Usas %s y vuelves al pueblo desde el piso %d." % [c.nombre, desde])
	# MULTIJUGADOR: la piedra tiene que salir POR DONDE SALEN LAS DEMAS. Esta funcion cambiaba de
	# escena por su cuenta sin avisar a Net, y en sesion eso te dejaba fichado como DENTRO: seguias
	# siendo el dueño de tu piso (nadie mas lo simulaba), no entregabas su foto de bichos, no se
	# liberaban tus vetas, tu lugar seguia siendo "piso:N" y los demas veian tu avatar ahi abajo
	# mientras tu estabas en el pueblo. Y la expedicion no se cerraba jamas por esta via.
	# El VIAJE COMPARTIDO: los que estan dentro y a los que la piedra alcanza reciben la oferta
	# de subirse. Va ANTES de viajar, que despues ya estamos en otra escena.
	Net.jugadores.anunciar_retorno(c.piso_max_vuelta, player_nombre)
	# Vuelves VIVO, asi que lo cartografiado esta bajada SE COMETE al mapa permanente (como por la puerta del piso
	# del boss), y la mazmorra NO se olvida: la piedra es un atajo a casa, no un reinicio.
	capturar_mapa()
	comprometer_mapa()
	Net.pisos.viajar_al_pueblo()   # se lleva la foto, suelta el piso, avisa al host y anuncia el lugar
	return true


# ============================================================
#  VIAJE COMPARTIDO DE LA PIEDRA (multijugador)
#  El que la gasta se va al instante; a los demas se les OFRECE subirse, gratis. La oferta se
#  guarda aqui y nada mas: quien decide cuando enseñarla es la UI (ver retorno_menu.gd), porque
#  hay que esperar a que el jugador este libre -- un modal encima de un combate es injugable.
# ============================================================

# {"quien": nombre del que la uso, "piso_max": hasta donde alcanza} o {} si no hay ninguna.
var oferta_retorno: Dictionary = {}

# Corre en el RECEPTOR (lo llama Net). Solo apunta la oferta. Si ya habia una, la nueva la pisa:
# dos piedras seguidas son un solo viaje, y el reloj vuelve a empezar.
func recibir_oferta_retorno(quien: String, piso_max: int) -> void:
	oferta_retorno = {"quien": quien, "piso_max": maxi(1, piso_max)}
	print("[retorno] %s ha usado una piedra de retorno (alcanza al piso %d)." % [quien, piso_max])


func hay_oferta_retorno() -> bool:
	return not oferta_retorno.is_empty()


func descartar_oferta_retorno() -> void:
	oferta_retorno = {}


# Subirse al viaje de otro: no cuesta piedra, pero SIGUE MANDANDO EL ALCANCE de la suya. Si has
# bajado por debajo de el desde que llego la oferta, esa piedra ya no te llega. Devuelve si viajas.
func aceptar_oferta_retorno() -> bool:
	if oferta_retorno.is_empty() or not Net.activo:
		return false
	var piso_max: int = int(oferta_retorno.get("piso_max", 1))
	if current_floor > piso_max:
		print("[retorno] Esa piedra alcanza hasta el piso %d y estas en el %d." % [piso_max, current_floor])
		descartar_oferta_retorno()
		return false
	if get_tree().get_first_node_in_group("dungeon_floor") == null:
		descartar_oferta_retorno()   # ya estas en el pueblo: la oferta sobra
		return false
	descartar_oferta_retorno()
	# Exactamente el mismo camino que el que gasto la piedra (y que la puerta del pueblo).
	capturar_mapa()
	comprometer_mapa()
	Net.pisos.viajar_al_pueblo()
	return true

# Estudia un grimorio: aprendes su hechizo y el libro se gasta. Si YA te lo sabias no se gasta: un
# libro caro no se quema por un clic tonto.
#
# LA CABEZA LLENA YA NO LO IMPIDE. Antes aprender y llevar puesto eran la misma lista, asi que con
# seis hechizos el libro no se podia ni abrir; ahora se aprende siempre (sin tope) y el tope es solo
# de lo que LLEVAS -- si no hay hueco, se queda aprendido y lo colocas cuando quieras desde la ficha
# del personaje.
func aprender_de_grimorio(c: ConsumableData, pj: PersonajeData = null) -> bool:
	if c == null or not c.es_grimorio():
		return false
	var p: PersonajeData = pj if pj != null else lider()
	if hechizos_sabidos(p).has(c.spell):
		print("[grimorio] %s ya se sabe %s: no abre el libro." % [p.nombre, c.spell.nombre])
		return false
	if not gastar_consumible(c):
		return false
	# Un grimorio tambien es un LIBRO: su texto queda en la biblioteca igual que el de un tocho. Va
	# aqui y no en leer_tocho porque el grimorio nunca pasa por ahi (usar_consumible lo desvia antes),
	# y si no se apuntara, la unica seccion que de verdad te has ganado seria la unica que no sale.
	if c.en_biblioteca():
		apuntar_en_biblioteca(c.tomo_id)
	var hueco: bool = not hechizos_llenos(p)
	aprender_hechizo(c.spell, p)
	if hueco:
		print("[grimorio] %s estudia %s y aprende %s (lleva %d/%d)." % [
			p.nombre, c.nombre, c.spell.nombre, hechizos_equipados(p).size(), MAX_HECHIZOS])
	else:
		print("[grimorio] %s aprende %s, pero ya lleva %d puestos: se queda sin equipar." % [
			p.nombre, c.spell.nombre, MAX_HECHIZOS])
	return true

# LEER UN TOCHO. Se gasta, su entrada queda apuntada en la biblioteca de la partida, y si es un
# "tomo de sabiduria" ademas suelta un pellizco de excelia MAGICA sobre quien lo lee.
#
# LOS REPETIDOS, que es donde los dos sabores dejan de comportarse igual:
#
#   - RELLENO ya leido: no pasa nada y NO SE GASTA. Su unico contenido era el texto, y el texto ya
#     lo tienes en la biblioteca; quemar el ejemplar no te daria nada a cambio. Se queda en la
#     bolsa y se vende por calderilla, que es para lo que sirve.
#   - SABIDURIA ya leido: SI se relee y SI se gasta, porque lo que da no es el texto sino la
#     excelia, y esa se cobra cada vez. Lo que no se repite es la entrada de la biblioteca: ya
#     estaba, y "lo tienes" no es una cantidad.
#
# EL GACHA NO REPARTE RELLENO REPETIDO (ver tocho_aporta_algo), asi que lo normal es que este caso
# no se de nunca. Pero se da por un camino que si es real: te tocan DOS ejemplares del mismo antes
# de leer ninguno —entonces los dos eran nuevos— y al leer el primero el segundo se queda sin uso.
# Para ese es este guardia. Sin el, el segundo se evaporaba sin dar nada.
#
# La excelia pasa por ganar() y no se escribe en ability_internal a pelo: ahi viven los rendimientos
# decrecientes y el multiplicador de desarrollo, que son los que hacen que esto no sea plano.
func leer_tocho(c: ConsumableData, pj: PersonajeData = null) -> bool:
	if c == null or not c.es_tocho():
		return false
	var p: PersonajeData = pj if pj != null else lider()
	if p == null:
		return false
	# El repetido de relleno se para ANTES de gastar_consumible: el orden importa, porque al reves
	# el libro desaparecia y encima no hacia nada.
	if not c.es_tomo_sabio() and tomo_leido(c.tomo_id):
		print("[tocho] %s ya está en la biblioteca: no se abre otra vez." % c.nombre)
		return false
	if not gastar_consumible(c):
		return false
	var nuevo: bool = not tomo_leido(c.tomo_id)
	apuntar_en_biblioteca(c.tomo_id)
	if c.es_tomo_sabio():
		# reto = 1.0: no hay enemigo contra el que medirse leyendo un libro. Lo que modera el
		# empujon es diminish_factor dentro de ganar(), que mira lo lejos que estas de tu nivel.
		ganar("magia", 1.0, c.excelia_magia, 1.0, p)
		print("[tocho] %s lee %s y saca algo en claro (magia +%.0f base)." % [
			p.nombre, c.nombre, c.excelia_magia])
	else:
		print("[tocho] %s lee %s. No aprende nada." % [p.nombre, c.nombre])
	if nuevo:
		print("[tocho] biblioteca: %d tomos distintos." % biblioteca.size())
	return true


# BEBER una poción FUERA de combate: arranca la cura/maná-por-tiempo (heal-over-time) de QUIEN
# se la bebe ('pj', null = el lider). La cola vive en su ficha, asi que cambiar de lider a mitad
# del goteo no se la lleva a otro. No hace nada si su efecto no sirve (vida llena en una de
# vida, maná lleno en una de maná). Devuelve true si bebio.
func beber_pocion_fuera(c: ConsumableData, pj: PersonajeData = null) -> bool:
	if c == null:
		return false
	var p: PersonajeData = pj if pj != null else lider()
	var maxhp: float = player_max_hp(p)
	var maxmp: float = player_max_mp(p)
	if p.current_hp < 0.0:
		p.current_hp = maxhp   # concreta la vida "llena"
	if p.current_mp < 0.0:
		p.current_mp = maxmp   # concreta el maná "lleno"
	# ¿Sirve de algo? La cura que YA VIENE DE CAMINO (heal_left) cuenta como vida: si el goteo
	# pendiente ya te va a llenar, otra poción no aporta nada y no se gasta. Sin esto, machacar
	# la tecla de recuperación óptima repartia otra ronda entera al grupo mientras la anterior
	# seguia cayendo (el goteo tarda sus segundos), y eso son pociones a la basura.
	var util_hp: bool = c.cura_hp() and (p.current_hp + p.heal_left < maxhp - 0.01)
	var util_mp: bool = c.da_mana() and (p.current_mp + p.mana_heal_left < maxmp - 0.01)
	if not util_hp and not util_mp:
		print("[objeto] A %s no le hace falta (o ya tiene cura en camino): no bebe la %s" % [
			p.nombre, c.nombre])
		return false
	if not gastar_consumible(c):
		return false
	var partes: Array = []
	# CURACION RECIBIDA por estados (plato de Remedios / Herida profunda). Dentro del combate esto lo
	# hace Combatant.heal(), que es el paso unico de toda la cura; fuera no hay Combatant, asi que se
	# aplica AQUI, UNA vez, al encolar el goteo — y no en tick_heal, que corre en cada frame.
	var mult_cura: float = estados_mult_fuera(p, "heal_recv_mult")
	if c.cura_hp():
		var total: float = c.cura_efectiva(maxhp) * mult_cura
		p.heal_left += total
		p.heal_rate = maxf(p.heal_rate, c.cura_por_segundo(maxhp))
		p.heal_turnos += float(c.turnos)   # los turnos se SUMAN: dos de 3 turnos = 6
		partes.append("+%.0f vida" % total)
	if c.da_mana():
		var total_mp: float = c.mana_efectivo(maxmp)
		p.mana_heal_left += total_mp
		p.mana_heal_rate = maxf(p.mana_heal_rate, c.mana_por_segundo(maxmp))
		p.mana_heal_turnos += float(c.turnos)
		partes.append("+%.0f maná" % total_mp)
	print("[objeto] %s bebe %s: %s en el tiempo" % [p.nombre, c.nombre, ", ".join(partes)])
	return true

# RECUPERACIÓN ÓPTIMA (fuera de combate): atiende a TODO EL GRUPO de una pulsada, no solo al que
# va en cabeza (a nadie le apetece cambiar de lider tres veces para curar al equipo). A cada
# miembro al que le falte algo se le da la poción de VIDA de menor efecto que tengas y/o la de
# MANÁ de menor efecto: la que menos desperdicia. A quien no le falte nada no se le gasta nada.
# Pulsa otra vez para seguir rellenando. Devuelve true si bebio alguien.
func beber_optima() -> bool:
	var atendidos: Array = []
	for p in party:
		var bebio_pj: bool = false
		var pv: ConsumableData = _pocion_menor_util(true, p)
		if pv != null and beber_pocion_fuera(pv, p):
			bebio_pj = true
		var pm: ConsumableData = _pocion_menor_util(false, p)
		if pm != null and beber_pocion_fuera(pm, p):
			bebio_pj = true
		if bebio_pj:
			atendidos.append(p.nombre)
	if atendidos.is_empty():
		print("[objeto] Recuperación óptima: nada que recuperar o sin pociones útiles.")
		return false
	print("[objeto] Recuperación óptima: %s" % ", ".join(atendidos))
	return true

# La poción de VIDA (es_vida=true) o de MANÁ (false) de MENOR efecto que tengas en stock
# (menos desperdicio); null si no tienes de ese tipo. El efecto se mide contra los maximos de
# 'pj' (null = el lider): la misma poción desperdicia distinto segun a quien se la des.
func _pocion_menor_util(es_vida: bool, pj: PersonajeData = null) -> ConsumableData:
	var p: PersonajeData = pj if pj != null else lider()
	var mejor: ConsumableData = null
	var mejor_val: float = INF
	for c in consumables.keys():
		if int(consumables[c]) <= 0:
			continue
		if es_vida and not c.cura_hp():
			continue
		if not es_vida and not c.da_mana():
			continue
		var val: float = c.cura_efectiva(player_max_hp(p)) if es_vida else c.mana_efectivo(player_max_mp(p))
		if val < mejor_val:
			mejor_val = val
			mejor = c
	return mejor

# Ritmo (vida/seg) al que se cura por el mapa la Regeneración ARRASTRADA de un combate
# (no cae de golpe, coherente con el HoT de las pociones). PROVISIONAL.
const CARRY_HEAL_RATE := 6.0

# RESPALDO: en cuantos turnos se reparte una cola de la que no sabemos los turnos (una partida
# vieja, o cura llegada por una via que no lleva la cuenta). Lo normal es NO usarlo: la cola sabe
# sus turnos (PersonajeData.heal_turnos) y se arrastra con ellos. PROVISIONAL.
const POCION_ARRASTRE_TURNOS := 3

# En cuantos TURNOS entra al combate una cola de cura pendiente. Los turnos de las pociones se
# suman y se gastan con la cura, asi que esto es "lo que le quedaba": dos pociones de 3 turnos con
# el 80% sin gotear entran en 5 turnos (0.8 x 6), no en 3. Antes eran 3 FIJOS, y eso convertia
# beber fuera y entrar en un curaton al doble de ritmo que beber dentro: prebeber salia gratis y
# ademas mejor, justo lo contrario de lo que se busca (beber en combate te cuesta el turno).
func _turnos_de_cola(turnos_pendientes: float) -> int:
	if turnos_pendientes <= 0.0:
		return POCION_ARRASTRE_TURNOS
	return maxi(1, roundi(turnos_pendientes))

# Arrastra a la cura FUERA de combate la Regeneración que le quedaba pendiente a 'pj' (null = el
# lider) al terminar el combate (la llama combat.gd por cada superviviente). Asi una poción a
# medias no se pierde, y la de cada uno vuelve a SU cola.
# 'turnos' = los que le quedaban a la Regeneración dentro (Combatant.regen_turnos_pendientes).
# Viajan con la cura para que, si vuelves a entrar en combate, la cola no se recomprima.
func arrastrar_regen(total: float, pj: PersonajeData = null, turnos: int = 0) -> void:
	if total <= 0.0:
		return
	var p: PersonajeData = pj if pj != null else lider()
	p.heal_left += total
	p.heal_rate = maxf(p.heal_rate, CARRY_HEAL_RATE)
	p.heal_turnos += float(turnos if turnos > 0 else POCION_ARRASTRE_TURNOS)
	print("[objeto] %s arrastra %.1f de cura pendiente al salir del combate (%.1f/s)" % [
		p.nombre, total, CARRY_HEAL_RATE])

# Igual que arrastrar_regen pero para el MANÁ pendiente de una poción de maná (KAN-56/57).
func arrastrar_regen_mana(total: float, pj: PersonajeData = null, turnos: int = 0) -> void:
	if total <= 0.0:
		return
	var p: PersonajeData = pj if pj != null else lider()
	p.mana_heal_left += total
	p.mana_heal_rate = maxf(p.mana_heal_rate, CARRY_HEAL_RATE)
	p.mana_heal_turnos += float(turnos if turnos > 0 else POCION_ARRASTRE_TURNOS)
	print("[objeto] %s arrastra %.1f de maná pendiente al salir del combate (%.1f/s)" % [
		p.nombre, total, CARRY_HEAL_RATE])

# NO hay regen PASIVA de maná por el mapa (antes: "lo de un turno" por segundo). Se quito a
# proposito: el jugador se plantaba quieto mirando la barra, y eso no es una decision, es una
# espera. El maná se recupera JUGANDO — pegando y ganando combates (ver combat.gd) —, bebiendo
# pociones de maná (tick_mana_pocion) o descansando en el altar del pueblo.

# Tiquea la cura fuera de combate de TODO EL GRUPO (la llama player.gd cada frame). Cada uno
# gasta SU cola contra SU maximo: el que se bebio la poción se cura aunque no vaya en cabeza.
func tick_heal(delta: float) -> void:
	for p in party:
		if p.heal_left <= 0.0:
			continue
		var maxhp: float = player_max_hp(p)
		if p.current_hp < 0.0:
			p.current_hp = maxhp
		var sube: float = minf(p.heal_rate * delta, p.heal_left)
		sube = minf(sube, maxhp - p.current_hp)   # no pasar del maximo
		p.current_hp = minf(maxhp, p.current_hp + sube)
		var antes: float = p.heal_left
		p.heal_left -= maxf(0.0, sube)
		# Los turnos pendientes bajan en la MISMA proporcion que la cura: goteado el 20%, quedan
		# el 80% de los turnos. Asi el ritmo por turno de la cola no cambia al gotear.
		p.heal_turnos *= (p.heal_left / antes) if antes > 0.0 else 0.0
		if p.current_hp >= maxhp - 0.01 or p.heal_left <= 0.01:
			p.heal_left = 0.0
			p.heal_rate = 0.0
			p.heal_turnos = 0.0
		# El chip de "poción en el cuerpo" lleva la cifra que queda, y esa baja sola: hay que rehacer
		# la cache mientras gotea. Se refresca solo cuando cambia el ENTERO que se ve, no en cada
		# frame — el chip pone "✚27" y no hay nada que repintar hasta que sea "✚26".
		# Y SIEMPRE al vaciarse: con 0.4 pendientes la cifra no cambia (0 -> 0) y el "✚0" se quedaba.
		if roundi(p.heal_left) != roundi(antes) or p.heal_left <= 0.0:
			refrescar_cache_estados(p)

# ============================================================
#  EL RELOJ DE LOS ESTADOS FUERA DEL COMBATE
# ------------------------------------------------------------
# Dentro de la pelea los estados van por TURNOS; fuera no hay turnos, asi que hace falta un cambio
# de moneda: un turno son SEG_POR_TURNO_FUERA segundos de mapa. Los turnos que ves en el chip son
# los mismos dentro y fuera -- lo unico que cambia es a que ritmo se gastan.
#
# El tick lo llama player.gd en su _process, junto a las colas de pocion, asi que se congela solo con
# la pausa de los menus y del combate: mirar el inventario no te cura el veneno, y una pelea larga no
# te lo gasta por detras.
const SEG_POR_TURNO_FUERA := 5.0

func tick_estados(delta: float) -> void:
	# (18/11) el reloj del grupo de A oscuras corre por el mapa (ver a_oscuras_seg)
	if a_oscuras_seg > 0.0:
		a_oscuras_seg = maxf(0.0, a_oscuras_seg - delta)
	_oscuras_turnos_pelea = 0
	for p in party:
		# Ni con la lista vacia ni con TODO congelado (buffs que no se gastan andando, ver
		# StatusEffects.corre_fuera): en los dos casos no hay nada que tiquear y el reloj se para.
		# Si no, un personaje con solo Fortaleza encima estaria contando turnos que no bajan nada.
		if not _algo_corre_fuera(p):
			p.estados_reloj = 0.0
			continue
		p.estados_reloj += delta
		if p.estados_reloj < SEG_POR_TURNO_FUERA:
			continue
		p.estados_reloj -= SEG_POR_TURNO_FUERA
		_turno_de_estados_fuera(p)


# ¿Le queda a 'p' algun estado al que le corra el reloj por el mapa?
func _algo_corre_fuera(p: PersonajeData) -> bool:
	for d in p.estados:
		if StatusEffects.corre_fuera(StatusEffects.def(int(d.get("id", -1)))):
			return true
	return false


# UN turno de estados fuera de combate para 'p'. Rehidrata las instancias (una vez, no por frame),
		# cobra el daño, baja las duraciones y vuelve a serializar lo que sigue vivo.
func _turno_de_estados_fuera(p: PersonajeData) -> void:
	var dano: float = 0.0
	var dot_mult: float = 1.0
	var quedan: Array = []
	var expirados: Array = []
	var insts: Array = []
	for d in p.estados:
		insts.append(StatusEffects.instancia_de_dict(d))
	var arde: Dictionary = StatusEffects.brasas_que_arden(insts)
	for inst in insts:
		if inst == null:
			continue   # estado retirado del catalogo: se cae solo
		if not (arde.has(inst.id()) and arde[inst.id()] != inst):   # de las quemaduras, solo arde la mas fuerte
			dano += inst.dot_damage()
		dot_mult *= inst.mult_de("dot_taken_mult")
		# LOS BUFFS NO SE GASTAN ANDANDO: solo corren los estorbos, lo que te cura y los platos
		# (ver StatusEffects.corre_fuera). Un buff se queda ENTERO para el siguiente combate.
		if not StatusEffects.corre_fuera(inst.d):
			quedan.append(StatusEffects.dict_de_instancia(inst))
			continue
		inst.turns -= 1
		if inst.turns <= 0:
			expirados.append(str(inst.d.get("nombre", "?")))
		else:
			quedan.append(StatusEffects.dict_de_instancia(inst))
	p.estados = quedan
	refrescar_cache_estados(p)
	# Lo que aguanta el estomago (plato de Encurtidos), igual que dentro del combate: sobre el DoT ya
	# sumado. Se lee de la lista de ANTES de expirar, que es la que estaba puesta durante el turno.
	dano *= dot_mult
	if dano > 0.0:
		# NO MATA: te deja al borde (1 de vida) y la muerte tiene que venir de un golpe. Es la misma
		# regla que el KO del combate, y evita morir mirando el mapa sin nada que puedas hacer.
		var antes: float = p.current_hp if p.current_hp >= 0.0 else player_max_hp(p)
		p.current_hp = maxf(1.0, antes - dano)
		print("[estado] %s sufre %.1f fuera del combate | HP %.1f" % [p.nombre, dano, p.current_hp])
	for nom in expirados:
		print("[estado] %s: se le pasa el %s" % [p.nombre, nom])


# Cuanto le FRENAN los estados que lleva puestos, para la velocidad de movimiento por el mapa
# (Lento, Pegajoso... y tambien Presteza, que acelera). 1.0 = nada.
#
# Con un SUELO: cuatro capas de baba te dejan luchando dentro de un tarro, pero no clavado en un
# pasillo sin poder salir de la pantalla del bicho que te las puso.
#
# Va CACHEADO en la ficha (estados_spd) y no se calcula al leerlo: lo pregunta player.gd en CADA
# frame para montar su velocidad, y rehidratar las instancias ahi seria tirar objetos a la basura
# sesenta veces por segundo. Se recalcula solo cuando los estados cambian, que es cada 5 s como
# mucho.
const ESTADOS_SPEED_MIN := 0.55

func estados_speed_mult(pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else lider()
	return p.estados_spd if p != null else 1.0


# El PEOR del grupo: bajais en fila, asi que la baba del que va detras os frena a todos (mismo
# criterio que el que se queda sin fuelle, ver player._pj_agotado). Es la que usa el movimiento.
func estados_speed_mult_grupo() -> float:
	var peor: float = 1.0
	for p in party:
		peor = minf(peor, p.estados_spd)
	return peor


# LOS CHIPS de lo que lleva puesto, para la linea del HUD ("" si no lleva nada). Ya calculados
# (ver refrescar_cache_estados): el HUD los pide en cada frame.
func etiqueta_estados(pj: PersonajeData = null) -> String:
	var p: PersonajeData = pj if pj != null else lider()
	return p.estados_chip if p != null else ""


# LOS CHIPS, uno por estado, ya montados: [etiqueta, tooltip, icono, color]. Es lo mismo que
# etiqueta_estados pero SIN aplastar a un String, para poder pintar cada estado con su color (ver
# scripts/ui/status_chip.gd). Tambien cacheado: lo pide el HUD del mapa.
func chips_estados(pj: PersonajeData = null) -> Array:
	var p: PersonajeData = pj if pj != null else lider()
	return p.estados_chips if p != null else []


# Rehidrata los estados de 'p' UNA vez y de ahi saca las dos cosas que el mapa pregunta a sesenta
# frames por segundo: cuanto le frenan y como se pintan sus chips. Se llama cada vez que `estados`
# cambia (al salir de una pelea y en cada turno del reloj), no al leerlos.
func refrescar_cache_estados(p: PersonajeData) -> void:
	if p == null:
		return
	_sacar_oscuras(p)   # (18/11) A oscuras no se queda en la ficha: pasa al reloj del grupo
	var mult: float = 1.0
	var mochila: float = 0.0
	var partes: PackedStringArray = []
	var chips: Array = []
	# TODO lo que lleva puesto se pinta, sin excepciones: los estados del catalogo, la IMBUICION, las
	# cargas de FOCO y la cura/maná de poción que aun le esta goteando. Si algo te esta afectando por
	# el mapa tiene que verse por el mapa — no vale que solo salga dentro de la pelea, que es donde
	# menos falta hace acordarse.
	if p.foco_cargas > 0:
		# Munición, no estado: no lleva turnos ni caduca (ver PersonajeData.foco_cargas).
		partes.append("🔮×%d" % p.foco_cargas)
		chips.append(["🔮×%d" % p.foco_cargas,
			"Foco arcano: %d carga%s\nCada hechizo de ataque gasta una e inflige más daño.\nNo caduca con el tiempo." % [
				p.foco_cargas, "" if p.foco_cargas == 1 else "s"],
			"🔮", Color(0.55, 0.7, 1.0)])
	# IMBUICION. Aguanta ENTRE combates (se gasta por ataques, no por turnos), asi que por el mapa la
	# llevas puesta y hasta ahora no habia forma de saberlo. El texto sale del MISMO sitio que en la
	# pelea —Combatant.imbue_etiqueta/imbue_resumen— montando un combatiente de usar y tirar: si se
	# escribiera aparte, la ficha del arma envenenada acabaria diciendo dos cosas distintas.
	if not p.imbue.is_empty():
		var c_imb := Combatant.new(p.nombre, 1, abilities_de(p), 1.0, 1.0, 1.0, 1.0)
		restaurar_imbue_de_ficha(c_imb, p)
		var etq_imb: String = c_imb.imbue_etiqueta()
		if etq_imb != "":
			partes.append(etq_imb)
			chips.append([etq_imb, c_imb.imbue_resumen(), "🗡", Color(0.85, 0.6, 0.95)])
	# POCION EN CAMINO: la cura y el maná no caen de golpe, gotean por segundos (heal_left). Es un
	# efecto activo como cualquier otro y se ve igual: sin esto, la vida sube sola y no sabes por que.
	if p.heal_left > 0.01:
		var e_hp: String = "✚%.0f" % p.heal_left
		partes.append(e_hp)
		chips.append([e_hp, "Poción en el cuerpo\nTe quedan %.0f de vida por recuperar, poco a poco." % p.heal_left,
			"✚", Color(0.5, 0.9, 0.5)])
	if p.mana_heal_left > 0.01:
		var e_mp: String = "🔷%.0f" % p.mana_heal_left
		partes.append(e_mp)
		chips.append([e_mp, "Poción de maná en el cuerpo\nTe quedan %.0f de maná por recuperar, poco a poco." % p.mana_heal_left,
			"🔷", Color(0.4, 0.7, 1.0)])
	var por_id: Dictionary = {}
	var habs: Dictionary = {}
	var drop_mult: float = 1.0
	var drop_doble: float = 0.0
	for d in p.estados:
		var inst = StatusEffects.instancia_de_dict(d)
		if inst == null:
			continue
		mult *= inst.spd_mult()
		mochila += inst.flat_de("mochila_extra")
		# HABILIDADES: el 10% del plato. Se acumula MULTIPLICANDO, igual que lo hace
		# Combatant._hab_mult, para que dos fuentes de la misma stat compongan igual dentro y fuera
		# de la pelea. Solo se apuntan las claves que alguien toca: un diccionario vacio (el caso
		# normal) es lo que le deja a abilities_eff_de devolver las stats crudas sin copiar nada.
		for clave in StatusEffects.NOMBRE_HABILIDAD:
			var m: float = inst.hab_mult(str(clave))
			if not is_equal_approx(m, 1.0):
				habs[clave] = float(habs.get(clave, 1.0)) * m
		drop_mult *= inst.mult_de("drop_mult")
		drop_doble += inst.flat_de("drop_doble_flat")
		if not por_id.has(inst.id()):
			por_id[inst.id()] = []
		(por_id[inst.id()] as Array).append(inst)
	# UN chip por estado aunque tenga varias instancias: cuatro capas de Pegajoso son "🕸x4·3t" y no
	# cuatro iconos iguales en fila (mismo formato y mismo codigo que en el combate).
	for id_est in por_id:
		var chip: Array = StatusEffects.chip_de_grupo(por_id[id_est])
		partes.append(str(chip[0]))
		chips.append(chip)
	p.estados_spd = maxf(ESTADOS_SPEED_MIN, mult)
	p.estados_chip = " ".join(partes)
	p.estados_chips = chips
	p.estados_mochila = mochila
	p.estados_hab = habs
	p.estados_drop_mult = drop_mult
	p.estados_drop_doble = drop_doble
	# Y LO ULTIMO: recortar la vida al maximo nuevo. Va aqui porque este es el unico sitio por el que
	# pasan TODOS los caminos que cambian estados (comer, el turno del reloj, salir de una pelea,
	# cargar partida, el espejo de red).
	recortar_a_los_maximos(p)


# La vida y el maná no pueden pasarse del maximo de AHORA. Hace falta desde que el plato sube la
# Resistencia: comes, te curas hasta el tope nuevo, y al caducar el maximo baja de golpe — sin esto
# te quedabas con 130/75 y una barra desbordada.
#
# NUNCA MATA: el suelo es 1 de vida. Un plato que caduca es que se te pasa el efecto, no una
# puñalada; morir por no haber vuelto a comer a tiempo seria una trampa, no una decision.
func recortar_a_los_maximos(p: PersonajeData) -> void:
	if p == null:
		return
	# > 0.0 y no >= 0.0: el -1 es "lleno" (ver player_hp/player_mp), una señal y no un numero que
	# recortar, y el 0 es que esta MUERTO. Con >= el suelo de 1 resucitaba a los caidos cada vez que
	# les caducaba un estado.
	if p.current_hp > 0.0:
		p.current_hp = clampf(p.current_hp, 1.0, player_max_hp(p))
	if p.current_mp >= 0.0:
		p.current_mp = clampf(p.current_mp, 0.0, player_max_mp(p))


# Multiplicador ACUMULADO de una clave del catalogo para los estados que lleva puestos por el MAPA
# (fuera de combate no hay Combatant, asi que los agregadores de alli no valen). Rehidrata al
# vuelo: solo lo llaman caminos ocasionales (beber una poción, el turno del reloj de estados), NUNCA
# algo por frame — para eso estan las caches de refrescar_cache_estados.
func estados_mult_fuera(p: PersonajeData, clave: String) -> float:
	if p == null:
		return 1.0
	var m: float = 1.0
	for d in p.estados:
		var inst = StatusEffects.instancia_de_dict(d)
		if inst != null:
			m *= inst.mult_de(clave)
	return m


# Tiquea el MANÁ de poción fuera de combate de todo el grupo (la llama player.gd). Es la UNICA
# via de recuperar maná fuera de combate (ya no hay regen pasiva), junto al altar del pueblo.
func tick_mana_pocion(delta: float) -> void:
	for p in party:
		if p.mana_heal_left <= 0.0:
			continue
		var maxmp: float = player_max_mp(p)
		if p.current_mp < 0.0:
			p.current_mp = maxmp
		var sube: float = minf(p.mana_heal_rate * delta, p.mana_heal_left)
		sube = minf(sube, maxmp - p.current_mp)
		p.current_mp = minf(maxmp, p.current_mp + sube)
		var antes: float = p.mana_heal_left
		p.mana_heal_left -= maxf(0.0, sube)
		p.mana_heal_turnos *= (p.mana_heal_left / antes) if antes > 0.0 else 0.0
		if p.current_mp >= maxmp - 0.01 or p.mana_heal_left <= 0.01:
			p.mana_heal_left = 0.0
			p.mana_heal_rate = 0.0
			p.mana_heal_turnos = 0.0
		# Mismo motivo que en tick_heal: el chip lleva la cifra que queda y se rehace solo cuando
		# cambia el entero que se ve. Y SIEMPRE al vaciarse: va DESPUES de poner a cero, porque antes
		# iba delante y con el maná ya lleno (no sube nada, la cifra no cambia) la cola se vaciaba sin
		# repintar, y el chip "🔷0" se quedaba colgado para siempre.
		if roundi(p.mana_heal_left) != roundi(antes) or p.mana_heal_left <= 0.0:
			refrescar_cache_estados(p)

# Cuantos hechizos caben en la cabeza a la vez. Aprender no es gratis: al llegar al tope hay
# que OLVIDAR uno para meter otro (el objeto que devuelve un hechizo a su libro vendra luego,
# caro o dificil de fabricar a proposito: cambiar de repertorio tiene que doler).
#
# SEIS Y NO SIETE, y el motivo es de PANTALLA: los submenus de magia se pintan a 3 columnas (en
# combate y en el mapa), asi que 6 son dos filas exactas y 7 dejan una tercera fila con un solo
# boton suelto. Con 6 el panel es siempre igual de alto y siempre cabe, se mire donde se mire.
const MAX_HECHIZOS := 6

# EL SET DE MAGIAS, saneado y CON LOS HUECOS: MAX_HECHIZOS posiciones, cada una con un hechizo o
# con null. Es el gemelo de _set_guardado (habilidades) y existe por el mismo motivo: la ranura la
# eliges TU al arrastrar, asi que la posicion es parte del guardado y no un detalle de pintado.
# Con la lista compacta que habia antes, soltar en la ranura 4 con tres vacias delante caia en un
# append() y el hechizo aparecia en la 1 -- y "colocar en la 2" pisaba a quien no era.
#
# Devuelve el array VIVO (el que cuelga del personaje): quien lo escriba, escribe el equipo. Para
# leer estan hechizos_con_huecos (copia, con huecos) y hechizos_equipados (copia, compacta).
#
# A diferencia de las habilidades NO autorrellena: un hueco vacio es siempre tuyo y se respeta.
#
# OJO, QUE ESTO YA NO ES DEL TODO CIERTO: desde el hechizo de serie del arma (WeaponData.hechizo_base)
# SI hay una magia que depende del equipo. Lo que sigue siendo verdad es que no se autorrellena: el
# prestado entra UNA vez, al equipar el arma (_equipar_hechizo_del_arma), y si lo quitas de la ranura
# no vuelve. Lo que si pasa por aqui es lo contrario: al SOLTAR el arma el prestado deja de estar
# disponible y el saneado de abajo vacia su ranura solo, sin codigo de desequipar en ningun sitio.
#
# Y una lista vieja (compacta, de 3) se convierte
# en [a,b,c,null,null,null] al primer paso por aqui: mismo contenido, mismas posiciones, sin paso
# de carga aparte.
func _set_hechizos(p: PersonajeData) -> Array:
	var crudo: Array = p.equipped_spells
	if crudo.size() != MAX_HECHIZOS:
		crudo.resize(MAX_HECHIZOS)
	var sabidos: Array = hechizos_disponibles(p)
	for i in MAX_HECHIZOS:
		var s = crudo[i]
		if s == null:
			continue
		# Lo que ya no se sabe (o esta repetido por una ficha a medio migrar) deja el hueco VACIO,
		# no se compacta: las demas no se mueven de su sitio por eso.
		if not sabidos.has(s) or crudo.find(s) != i:
			crudo[i] = null
	p.equipped_spells = crudo
	return crudo


# El set con los huecos, en COPIA. Para quien necesita el indice de la ranura: el gestor donde se
# arrastra y cualquier pantalla que numere "1. / 2. / 3.".
func hechizos_con_huecos(pj: PersonajeData = null) -> Array:
	var p: PersonajeData = pj if pj != null else lider()
	return _set_hechizos(p).duplicate()


# LO QUE LLEVA PUESTO de verdad, sin los huecos. Para quien solo quiere saber CUALES lleva y le da
# igual donde (contar, listar en combate, validar). Si te importa el ORDEN, usa hechizos_con_huecos.
func hechizos_equipados(pj: PersonajeData = null) -> Array:
	var p: PersonajeData = pj if pj != null else lider()
	var out: Array = []
	for s in _set_hechizos(p):
		if s != null:
			out.append(s)
	return out


func hechizos_llenos(pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else lider()
	return not _set_hechizos(p).has(null)


# TODO lo que este personaje SABE lanzar, lleve puesto lo que lleve. Sin tope: aprender es para
# siempre y un grimorio caro no se puede quedar sin abrir por no tener hueco.
#
# Migra al vuelo las partidas anteriores al reparto (ver PersonajeData.hechizos_aprendidos): antes
# 'equipped_spells' era la lista UNICA, asi que lo que hubiera ahi es justo lo que se sabia. Se
# repara aqui y no en un paso de carga aparte porque por aqui pasan TODOS los caminos -- el save
# propio, la ficha que llega por red y el personaje reclutado -- y con un solo sitio no hay forma
# de que a alguno se le olvide.
func hechizos_sabidos(pj: PersonajeData = null) -> Array:
	var p: PersonajeData = pj if pj != null else lider()
	# EL HECHIZO DEL ARMA SE SALTA LAS DOS MIGRACIONES DE ABAJO, y es la parte delicada de todo el
	# asunto: va EQUIPADO SIN ESTAR APRENDIDO, que es un estado que antes no existia. Las dos
	# migraciones dan por hecho lo contrario ("si lo llevas puesto, es que te lo sabes") y apuntarian
	# el prestado como sabido en la primera lectura. A partir de ahi ya no se perderia al soltar el
	# baston -- lo contrario de lo que tiene que pasar -- y como 'sabidos' es lo UNICO que se guarda
	# (ver d.hechizos_aprendidos en el volcado del save), se quedaria ahi para siempre.
	# Son DOS bucles y hay que saltarlo en LOS DOS: saltarlo solo en el segundo no sirve de nada,
	# porque el primero se dispara justo en el caso que importa (mago recien hecho, sin nada
	# aprendido todavia).
	var prestado: SpellData = hechizo_del_arma(p)
	if p.hechizos_aprendidos.is_empty() and not p.equipped_spells.is_empty():
		# Sin los huecos: desde que el set de magias los guarda (ver _set_hechizos), copiarlo tal cual
		# metia nulls en la lista de SABIDOS, y eso es una magia fantasma en todas las pantallas.
		for s0 in p.equipped_spells:
			if s0 != null and s0 != prestado:
				p.hechizos_aprendidos.append(s0)
	# Y al reves: un equipado que no figure como sabido (una ficha a medio migrar) se apunta. Un
	# hechizo que puedes lanzar y que la pantalla no lista es peor que uno de mas.
	for s in p.equipped_spells:
		if s != null and s != prestado and not p.hechizos_aprendidos.has(s):
			p.hechizos_aprendidos.append(s)
	return p.hechizos_aprendidos


# EL HECHIZO QUE TE PRESTA EL ARMA, o null. El baston lo lleva en la principal y la varita en la
# secundaria; no pueden coincidir (el baston es de dos manos), pero si alguna vez coincidieran manda
# la principal.
func hechizo_del_arma(pj: PersonajeData = null) -> SpellData:
	var p: PersonajeData = pj if pj != null else lider()
	var main = p.equipped_main
	if main is WeaponData and main.hechizo_base != null:
		return main.hechizo_base
	var off = p.equipped_off
	if off is WandData and off.hechizo_base != null:
		return off.hechizo_base
	return null


# LO QUE PUEDES LANZAR AHORA MISMO: lo aprendido MAS lo que te presta el arma. Es lo que hay que
# mirar para equipar, para colocar y para pintar la lista; 'hechizos_sabidos' es lo que has
# aprendido DE VERDAD y es lo unico que se guarda.
#
# Estan separadas justo por eso: mezclarlas hacia que el prestado acabara en el save.
func hechizos_disponibles(pj: PersonajeData = null) -> Array:
	var p: PersonajeData = pj if pj != null else lider()
	var out: Array = hechizos_sabidos(p).duplicate()
	var prestado: SpellData = hechizo_del_arma(p)
	if prestado != null and not out.has(prestado):
		out.append(prestado)
	return out


# Ajusta el kit de magias al CAMBIAR DE ARMA. Recibe el hechizo que se prestaba ANTES del cambio
# porque hacen falta los dos lados y, una vez cambiada el arma, el de antes ya no hay quien lo sepa.
#
#   - EL DE ANTES SALE de su ranura, si ya no lo presta nadie y no lo has aprendido. Y tiene que
#     salir AQUI, no en el saneado de _set_hechizos: para cuando llega alli, el arma ya no lo presta
#     y un hechizo puesto-pero-no-sabido es indistinguible de una ficha a medio migrar, asi que la
#     reparacion de hechizos_sabidos lo "arregla" APRENDIENDOLO -- y entonces ya no se pierde nunca
#     y ademas se cuela en el save. Es exactamente el fallo que cazo dev_magia_arma.
#   - EL DE AHORA ENTRA en el primer hueco libre, y solo por aqui: metido en _set_hechizos se
#     reinyectaria en cada lectura y no habria forma de quitarlo a mano.
func _sincronizar_hechizo_del_arma(p: PersonajeData, antes: SpellData) -> void:
	var ahora: SpellData = hechizo_del_arma(p)
	if antes != null and antes != ahora and not p.hechizos_aprendidos.has(antes):
		var i: int = p.equipped_spells.find(antes)
		if i >= 0:
			p.equipped_spells[i] = null   # deja el hueco en su sitio; las demas no se mueven
	if ahora == null:
		return
	var crudo: Array = _set_hechizos(p)
	if crudo.has(ahora):
		return
	var hueco: int = crudo.find(null)
	if hueco >= 0:
		crudo[hueco] = ahora


# APRENDER: entra en la lista de sabidos y, si hay hueco, se equipa solo. Lo segundo es para que
# leer un grimorio siga sintiendose igual que siempre mientras te caben; con la cabeza llena se
# aprende igual y ya lo colocaras tu.
# Devuelve false solo si ya te lo sabias.
func aprender_hechizo(spell: SpellData, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else lider()
	if spell == null or hechizos_sabidos(p).has(spell):
		return false
	p.hechizos_aprendidos.append(spell)
	equipar_hechizo(spell, p)   # si hay hueco entra solo; si no, se queda sabido y ya lo colocara
	return true


# EQUIPAR uno que ya te sabes, en el PRIMER hueco libre (igual que equipar_habilidad: el boton
# "Poner" no elige sitio; para eso esta el arrastre, que llama a colocar_hechizo).
# false si no te lo sabes, si ya lo llevas o si no te queda ningun hueco.
func equipar_hechizo(spell: SpellData, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else lider()
	if spell == null:
		return false
	if not hechizos_disponibles(p).has(spell):
		return false
	var crudo: Array = _set_hechizos(p)
	if crudo.has(spell):
		return false
	var hueco: int = crudo.find(null)
	if hueco < 0:
		return false
	crudo[hueco] = spell
	return true


# CONCEDER UN HECHIZO Y PONERSELO, que es lo que hace la casilla del panel de DEBUG. Devuelve si
# ha acabado PUESTO.
#
# Vive aqui y no dentro del panel porque lo llaman dos sitios (el panel y su visor), y una copia por
# sitio es la receta para que la prueba siga pasando mientras el panel se rompe.
#
# Las dos cosas que hace falta saber para escribirlo bien:
#   - equipar_hechizo corta en seco si el hechizo no esta entre los DISPONIBLES. Marcar la casilla de
#     uno sin aprender no hacia NADA; solo se dejaban poner y quitar los que ya te sabias.
#   - aprender_hechizo YA LO COLOCA si habia hueco, y entonces equipar_hechizo devuelve false por
#     "ya lo llevas". Por eso se mira el ESTADO FINAL y no lo que devuelve nadie: fiarse de ese
#     false desmarcaba la casilla de un hechizo que si habia entrado.
func conceder_y_equipar_hechizo(spell: SpellData, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else lider()
	if spell == null:
		return false
	if not hechizos_sabidos(p).has(spell):
		aprender_hechizo(spell, p)
	if not hechizos_con_huecos(p).has(spell):
		equipar_hechizo(spell, p)
	return hechizos_con_huecos(p).has(spell)


# QUITARLO DE LAS MANOS, que no es olvidarlo: sigue en la lista de sabidos y se puede volver a
# poner cuando quieras. Deja el hueco VACIO en su sitio: las otras magias no se mueven por esto
# (antes el erase() las corria todas una posicion hacia delante).
func quitar_hechizo(spell: SpellData, pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else lider()
	var crudo: Array = _set_hechizos(p)
	var i: int = crudo.find(spell)
	if i >= 0:
		crudo[i] = null


# ============================================================
#  HABILIDADES de arma: saber, equipar y el tope de 4
# ------------------------------------------------------------
# El arma sigue siendo la fuente de verdad del POOL (WeaponData/ShieldData/WandData.habilidades):
# es lo que tu equipo te DEJA hacer. Encima van dos filtros que son la parte de juego:
#   1. lo que SABES  -> ab.inicial o esta en pj.habilidades_aprendidas (te lo enseña el maestro)
#   2. lo que LLEVAS -> como mucho MAX_HABILIDADES, guardado POR TIPO DE ARMA
# Sin el tope, un arma con 6 habilidades te las daba las 6 y no habia nada que elegir.
# ============================================================

# Cuantas caben en la barra a la vez. Bajo a proposito: con 4 huecos, meter la utilitaria de
# turno (Provocacion, En guardia) te cuesta un hueco de daño. Ese es todo el juego.
const MAX_HABILIDADES := 4

# LAS HABILIDADES QUE APORTA UNA PIEZA, leidas de su PLANTILLA y no de la copia.
#
# Un item equipado es base.duplicate() (ver crear_item), y al guardar la partida esa copia se graba
# DENTRO del .tres del save como sub-recurso: con su lista `habilidades` congelada tal y como estaba
# el dia que se compro el arma. Cuando se le cuelgan habilidades NUEVAS a una plantilla, las armas
# que ya existian en los guardados no se enteran: el lider veia DOS tecnicas de bastón mientras la
# pestaña Aprender le enseñaba las cinco (esa lee las plantillas de CatalogoEquipo, no la copia), y
# el arma recien comprada de un compañero si las traia todas. No era un bug de multi ni de lider:
# era arma vieja contra arma nueva.
#
# La plantilla se resuelve con ruta_base_de, que ademas REPARA la meta de las piezas antiguas por
# nombre. Si no hay forma de saber de que plantilla salio, se cae a la lista de la copia: peor que
# nada no es.
var _cache_habs_plantilla: Dictionary = {}   # ruta -> Array de AbilityData

func habilidades_de_item(it: Resource) -> Array:
	if it == null:
		return []
	var ruta: String = ruta_base_de(it)
	if ruta == "":
		return it.get("habilidades") if "habilidades" in it else []
	if not _cache_habs_plantilla.has(ruta):
		var base: Resource = load(ruta)
		_cache_habs_plantilla[ruta] = base.get("habilidades") if base != null and "habilidades" in base \
			else (it.get("habilidades") if "habilidades" in it else [])
	return _cache_habs_plantilla[ruta]


# El POOL: todo lo que aporta el equipo que lleva puesto, sepa usarlo o no. Es el bucle que
# antes vivia dentro de _aplicar_loadout; se saco aqui porque ahora lo miran tambien el menu
# del maestro y habilidades_equipadas.
func pool_habilidades(pj: PersonajeData = null) -> Array:
	var p: PersonajeData = pj if pj != null else lider()
	var pool: Array = []
	var tiene_escudo: bool = p.equipped_off is ShieldData
	# Mano secundaria LIBRE = vacia o con varita (WandData no pesa ni estorba el movimiento).
	var off_libre: bool = p.equipped_off == null or p.equipped_off is WandData
	for it in [p.equipped_main, p.equipped_off]:
		if it is WeaponData or it is ShieldData or it is WandData:
			for ab in habilidades_de_item(it):
				if ab == null or pool.has(ab):
					continue
				# Tecnicas de arma+escudo: solo si llevas escudo (ej: Guardia rota), y de los tamaños que pida
				# (26/11: el Avance cubierto del estoque, solo con rodela; ver AbilityData.escudos_tamanos).
				if ab.requiere_escudo and not (tiene_escudo and ab.vale_con_escudo(p.equipped_off)):
					continue
				# Tecnicas de una mano libre: solo con la otra mano vacia o con varita
				# (ej: el estoque, "En guardia" / contraataque de duelo), o con el escudo que admita (En guardia, rodela).
				if ab.requiere_off_libre and not off_libre and not (tiene_escudo and ab.vale_con_escudo(p.equipped_off)):
					continue
				pool.append(ab)
	# LAS QUE SE TAPAN (26/11): si sale una que sustituye a otra, esa otra no (En guardia con rodela -> sin Postura de rodela).
	var tapadas: Array = []
	for ab in pool:
		for s in (ab as AbilityData).sustituye:
			if s != null:
				tapadas.append(s)
	if not tapadas.is_empty():
		pool = pool.filter(func(ab): return not tapadas.has(ab))
	return pool


# Con cuantas MANOS la usaria este personaje: 2 solo si las DOS armas la traen (daga+daga), que es
# como el dual sube golpes y coste. Es la version FUERA de combate de Combatant.ability_manos, para
# que el menu del maestro pueda enseñar el mismo resumen() que veras luego en la pelea.
func manos_de(ab: AbilityData, pj: PersonajeData = null) -> int:
	var p: PersonajeData = pj if pj != null else lider()
	if ab == null:
		return 1
	# Por la PLANTILLA de cada arma, no por la copia guardada (ver habilidades_de_item): con la copia,
	# una habilidad nueva a dos dagas no se detectaba como dual y salia con los numeros de una mano.
	if p.equipped_main is WeaponData and habilidades_de_item(p.equipped_main).has(ab) \
			and p.equipped_off is WeaponData and habilidades_de_item(p.equipped_off).has(ab):
		return 2
	return 1


# ¿Sabe usarla? Las `inicial` vienen con el arma; el resto hay que pagarlas.
func habilidad_desbloqueada(ab: AbilityData, pj: PersonajeData = null) -> bool:
	if ab == null:
		return false
	if ab.inicial:
		return true
	var p: PersonajeData = pj if pj != null else lider()
	return p.habilidades_aprendidas.has(ab)


# Se la enseña el maestro del pueblo. Cobra AQUI (mismo patron que fichar_en_taberna): si no
# llega el dinero no se cobra nada y no se aprende nada.
#
# Y SE LA PONE SOLA si lleva el arma que la da y le queda hueco. Es lo mismo que hace un grimorio
# con las magias, y hace falta desde que el maestro dejo de tener pestaña de equipar: pagar 320
# monedas por una tecnica y que no aparezca en ningun sitio se lee como que se ha perdido. Si no
# cabe (los cuatro huecos llenos) o no lleva esa arma, se queda sabida y la coloca en su ficha:
# el tope es lo que obliga a elegir, y eso no se toca.
func aprender_habilidad(ab: AbilityData, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else lider()
	if ab == null or habilidad_desbloqueada(ab, p):
		return false
	if not gastar(ab.precio):
		return false
	p.habilidades_aprendidas.append(ab)
	equipar_habilidad(ab, p)   # solo entra si su equipo la da y hay hueco; si no, no hace nada
	print("[maestro] %s aprende %s por %d monedas." % [p.nombre, ab.nombre, ab.precio])
	return true


# LOS ARBOLES (22/11, memoria rangos-magias-y-habilidades): COGER UN NODO del arbol de una habilidad o magia. Pide lo
# que diga el nodo (Mejoras.motivo_no: los anteriores, la rama que cierra, nivel, dominio y oro) y cobra el oro.
# Devuelve "" si lo coge, o por que no (para la pantalla). Lo de antes no se pierde: el nodo se SUMA.
func coger_nodo(base: Resource, id: StringName, pj: PersonajeData = null) -> String:
	var p: PersonajeData = pj if pj != null else lider()
	if base == null:
		return "no hay habilidad"
	var motivo: String = Mejoras.motivo_no(p, base, id, int(p.level), money)
	if motivo != "":
		return motivo
	var n: Resource = Mejoras.nodo(base, id)
	if not gastar(int(n.oro)):
		return "pide %d de oro" % int(n.oro)
	var ruta: String = String(base.resource_path)
	var cogidos: Array = (p.nodos_elegidos.get(ruta, []) as Array).duplicate()
	cogidos.append(String(id))
	p.nodos_elegidos[ruta] = cogidos
	print("[arbol] %s coge '%s' en %s por %d monedas." % [p.nombre, n.nombre, base.get("nombre"), int(n.oro)])
	return ""


# EL INTERRUPTOR que pidio el jefe: llevar una habilidad o magia a la pelea SIN sus mejoras (la ficha tal cual).
func poner_sin_mejoras(base: Resource, sin: bool, pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else lider()
	if base == null:
		return
	if sin:
		p.sin_mejoras[String(base.resource_path)] = true
	else:
		p.sin_mejoras.erase(String(base.resource_path))


# ------------------------------------------------------------------------------------------------
# EL ARBOL DEL BASICO (23/11, ver basico_arbol.gd y PersonajeData.basico_arbol)
# ------------------------------------------------------------------------------------------------
# Lo que lleva un personaje en el basico de un TIPO de arma: {"pasos": n, "fac": {id: rango}} (vacio = nada).
func basico_de(tipo: int, pj: PersonajeData = null) -> Dictionary:
	var p: PersonajeData = pj if pj != null else lider()
	var d = (p.basico_arbol as Dictionary).get(str(tipo))
	return d if d is Dictionary else {"pasos": 0, "fac": {}}


# COMPRAR EL PASO SIGUIENTE de la linea del basico de ese tipo de arma. "" si lo compra; si no, por que.
func comprar_paso_basico(tipo: int, pj: PersonajeData = null) -> String:
	var p: PersonajeData = pj if pj != null else lider()
	if tipo == WeaponData.Tipo.PUNOS:
		return "los puños no tienen árbol"
	var d: Dictionary = basico_de(tipo, p).duplicate(true)
	var pasos: int = int(d.get("pasos", 0))
	# El del piso 12 no se compra aqui: es el nodo de facultad que se elige en el arbol (comprar_nodo_basico).
	if pasos % 3 == 2:
		return "el del piso 12 se elige en el árbol"
	var motivo: String = BasicoArbol.motivo_no_paso(pasos, int(p.level), int(p.piso_hondo), money)
	if motivo != "":
		return motivo
	var oro: int = BasicoArbol.oro_paso(pasos)
	if not gastar(oro):
		return "pide %d de oro" % oro
	d["pasos"] = pasos + 1
	if not d.has("fac"):
		d["fac"] = {}
	p.basico_arbol[str(tipo)] = d
	print("[arbol] %s compra el paso %d del basico (%s) por %d monedas." % [p.nombre, pasos + 1, str(tipo), oro])
	return ""


# COGER UN NODO DEL ARBOL DEL BASICO: el paso del piso 12 de ese nivel con su facultad (nueva o +1 rango). "" si lo coge.
func comprar_nodo_basico(tipo: int, col: int, id: String, pj: PersonajeData = null) -> String:
	var p: PersonajeData = pj if pj != null else lider()
	var d: Dictionary = basico_de(tipo, p)
	var motivo: String = BasicoArbol.motivo_no_nodo(tipo, d, col, id, int(p.level), int(p.piso_hondo), money)
	if motivo != "":
		return motivo
	var oro: int = BasicoArbol.oro_paso(col * 3 + 2)
	if not gastar(oro):
		return "pide %d de oro" % oro
	p.basico_arbol[str(tipo)] = BasicoArbol.con_nodo(d, id, BasicoArbol.es_escudo(tipo))
	print("[arbol] %s coge %s en el nivel %d del basico (%s) por %d monedas." % [p.nombre, id, col + 2, str(tipo), oro])
	return ""


# PONER UN PUNTO DE FACULTAD (una nueva al rango 1, o +1 rango). "" si lo pone; si no, por que. No cuesta oro: el
# punto ya lo pago el paso del piso 12.
func poner_facultad_basico(tipo: int, id: String, pj: PersonajeData = null) -> String:
	var p: PersonajeData = pj if pj != null else lider()
	var d: Dictionary = basico_de(tipo, p).duplicate(true)
	var motivo: String = BasicoArbol.motivo_no_facultad(tipo, d, id)
	if motivo != "":
		return motivo
	var fac: Dictionary = d.get("fac", {})
	fac[id] = int(fac.get(id, 0)) + 1
	d["fac"] = fac
	p.basico_arbol[str(tipo)] = d
	print("[arbol] %s pone un punto en %s (rango %d)." % [p.nombre, id, int(fac[id])])
	return ""


# LA LINEA SIN FACULTADES de la varita ("varita") o de un escudo ("escudo_<tamaño>"): un paso por nivel, en su piso 12.
func linea_extra(clave: String, pj: PersonajeData = null) -> int:
	var p: PersonajeData = pj if pj != null else lider()
	return int((p.basico_lineas as Dictionary).get(clave, 0))


func comprar_linea_extra(clave: String, pj: PersonajeData = null) -> String:
	var p: PersonajeData = pj if pj != null else lider()
	var n: int = linea_extra(clave, p)
	# El paso 'n' de esta linea es el del piso 12 del nivel n+1: el mismo requisito que un paso de piso 12.
	var motivo: String = BasicoArbol.motivo_no_paso(n * 3 + 2, int(p.level), int(p.piso_hondo), money)
	if motivo != "":
		return motivo
	var oro: int = BasicoArbol.oro_paso(n * 3 + 2)
	if not gastar(oro):
		return "pide %d de oro" % oro
	p.basico_lineas[clave] = n + 1
	return ""


# La clave del set: el TIPO del arma principal (los puños incluidos, que tambien son un tipo).
# Deliberadamente NO es el arma concreta: por eso la misma espada a otro tier o mejorada te
# conserva el set, y cambiar a un arma distinta te pone el de esa.
func clave_loadout(pj: PersonajeData = null) -> int:
	var p: PersonajeData = pj if pj != null else lider()
	return int(arma_main(p).tipo)


# El set GUARDADO de la clave actual, saneado y con los huecos explicitos. MAX_HABILIDADES
# posiciones, cada una con una habilidad o con null. Lo llama todo lo demas; el de fuera es
# habilidades_equipadas(), que devuelve lo mismo sin los huecos.
#
# El null es lo que distingue los dos tipos de hueco, y sin esa distincion el sistema no funciona:
#   - el que haces TU al quitar una habilidad -> se queda vacio y NO se rellena. Si se rellenara,
#     quitar algo no serviria de nada (la siguiente lectura te la volvia a meter).
#   - el que aparece SOLO porque lo que habia ahi ya no vale (soltaste el escudo, o cambiaste de
#     escudo pequeño a grande, que traen habilidades distintas) -> se rellena con lo primero del
#     pool que no lleves, para no dejarte un hueco muerto que tu no has pedido.
# Y una clave que aun NO EXISTE (arma que no habias tocado) llega vacia y se llena entera: eso es
# lo que hace que cambiar de arma "te ponga las suyas" sin escribir ni una linea de reseteo.
func _set_guardado(p: PersonajeData) -> Array:
	var pool: Array = pool_habilidades(p)
	var clave: int = clave_loadout(p)
	# El array guardado mide SIEMPRE MAX_HABILIDADES, huecos incluidos. Que midiera lo que llevas
	# puesto parece mas limpio pero rompe el sistema: si te quitas la ultima, el hueco desaparece
	# del array en vez de quedarse, y al releer no hay forma de saber que estaba vacio a proposito
	# -> se autorrellenaba con la que acababas de quitar.
	var crudo: Array = []
	crudo.resize(MAX_HABILIDADES)
	if not p.loadout_habilidades.has(clave):
		# Arma que este personaje no habia tocado nunca: se le ponen las suyas y listo. Este es
		# TODO el "cambiar de arma te cambia las habilidades": no hay codigo de reseteo.
		var i: int = 0
		for ab in pool:
			if i >= MAX_HABILIDADES:
				break
			if habilidad_desbloqueada(ab, p):
				crudo[i] = ab
				i += 1
		p.loadout_habilidades[clave] = crudo
		return crudo

	var guardado: Array = p.loadout_habilidades[clave]
	# Primero, lo que sigue valiendo se queda donde estaba.
	for i in mini(guardado.size(), MAX_HABILIDADES):
		var ab = guardado[i]
		if ab != null and pool.has(ab) and not crudo.has(ab) and habilidad_desbloqueada(ab, p):
			crudo[i] = ab
	# Y ahora los huecos, que NO son todos iguales:
	#   - lo que habia ahi y ya no vale (soltaste el escudo, cambiaste de escudo pequeño a grande,
	#     vendiste el arma) -> se sustituye por lo primero del pool que no lleves, para no dejarte
	#     un hueco muerto que tu no has pedido.
	#   - un null que estaba GUARDADO es un hueco TUYO y se respeta: si se rellenara, quitar una
	#     habilidad no serviria de nada.
	for i in MAX_HABILIDADES:
		if crudo[i] != null:
			continue
		if i < guardado.size() and guardado[i] == null:
			continue
		for ab in pool:
			if not crudo.has(ab) and habilidad_desbloqueada(ab, p):
				crudo[i] = ab
				break
	p.loadout_habilidades[clave] = crudo
	return crudo


# EL SET CON LOS HUECOS: MAX_HABILIDADES posiciones, con null donde no llevas nada. Es lo mismo que
# _set_guardado, expuesto para quien SI necesita el indice del hueco.
#
# Lo necesitan los tres sitios donde el orden es el producto, no un detalle: el gestor (donde
# arrastras), el menu del maestro y el submenu de habilidades del combate. Todos leian
# habilidades_equipadas(), que compacta, y entonces el hueco 2 se pintaba en el 1 -- con el agravante
# de que el gestor usa la posicion VISUAL como indice al soltar, asi que arrastrar apuntaba mal.
#
# Se devuelve una copia: el array de dentro es el que vive en loadout_habilidades y lo tocan
# equipar/desequipar/colocar_habilidad. Que un lector lo modifique sin querer seria un cambio de
# equipo fantasma.
func habilidades_con_huecos(pj: PersonajeData = null) -> Array:
	var p: PersonajeData = pj if pj != null else lider()
	return _set_guardado(p).duplicate()


# LO QUE LLEVA PUESTO de verdad, sin los huecos. Para quien solo quiere saber QUE llevas y le da
# igual donde (contar, buscar, validar). Si te importa el ORDEN, usa habilidades_con_huecos.
func habilidades_equipadas(pj: PersonajeData = null) -> Array:
	var p: PersonajeData = pj if pj != null else lider()
	var out: Array = []
	for ab in _set_guardado(p):
		if ab != null:
			out.append(ab)
	return out


func habilidades_llenas(pj: PersonajeData = null) -> bool:
	return habilidades_equipadas(pj).size() >= MAX_HABILIDADES


# Mete una en el primer hueco libre. false si no la sabe, si su arma no la da, si ya la lleva
# o si no hay hueco (hay que quitar otra antes: el tope es el que obliga a elegir).
func equipar_habilidad(ab: AbilityData, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else lider()
	var crudo: Array = _set_guardado(p)   # sanea y deja el dict al dia
	if ab == null or crudo.has(ab):
		return false
	if not habilidad_desbloqueada(ab, p) or not pool_habilidades(p).has(ab):
		return false
	var hueco: int = crudo.find(null)
	if hueco < 0:
		return false   # sin huecos: hay que quitar una antes
	crudo[hueco] = ab
	p.loadout_habilidades[clave_loadout(p)] = crudo
	return true


# La saca de la barra dejando el hueco VACIO (null), que es lo que impide que se autorrellene.
func desequipar_habilidad(ab: AbilityData, pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else lider()
	var crudo: Array = _set_guardado(p)
	var i: int = crudo.find(ab)
	if i >= 0:
		crudo[i] = null
	p.loadout_habilidades[clave_loadout(p)] = crudo


# ============================================================
#  COLOCAR EN UN HUECO CONCRETO (arrastrar y soltar)
#  equipar_habilidad() mete en el PRIMER hueco libre, que es lo que quiere un boton "Poner". Al
#  arrastrar, en cambio, el jugador esta eligiendo EL SITIO: el orden de los cuatro es suyo y es
#  parte de como se juega (el hueco 1 es el que tienes mas a mano en combate).
# ============================================================

# Deja 'ab' en el hueco 'hueco'. Lo que hubiera ahi se va (se queda sabido, pero sin poner), y si
# 'ab' ya estaba en OTRO hueco, los dos se INTERCAMBIAN -- que es lo que espera quien arrastra una
# encima de otra: cambiarlas de sitio, no perder una.
func colocar_habilidad(ab: AbilityData, hueco: int, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else lider()
	if ab == null or hueco < 0 or hueco >= MAX_HABILIDADES:
		return false
	if not habilidad_desbloqueada(ab, p) or not pool_habilidades(p).has(ab):
		return false
	var crudo: Array = _set_guardado(p)
	var antes: int = crudo.find(ab)
	var desplazada = crudo[hueco]
	crudo[hueco] = ab
	if antes >= 0 and antes != hueco:
		crudo[antes] = desplazada   # venia de otro hueco: se cruzan
	p.loadout_habilidades[clave_loadout(p)] = crudo
	return true


# Deja 's' en la ranura 'pos'. Es el gemelo exacto de colocar_habilidad, y por el mismo motivo:
# quien arrastra esta eligiendo EL SITIO. Lo que hubiera ahi se va (se queda sabido, sin poner), y
# si 's' ya estaba en OTRA ranura, las dos se INTERCAMBIAN.
#
# Antes esto no podia cumplirse: equipped_spells era compacta, asi que "ponlo en la 4" con tres
# ranuras vacias delante acababa en un append() y el hechizo salia en la 1.
func colocar_hechizo(s: SpellData, pos: int, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else lider()
	if s == null or pos < 0 or pos >= MAX_HECHIZOS:
		return false
	if not hechizos_disponibles(p).has(s):
		return false
	var crudo: Array = _set_hechizos(p)
	var antes: int = crudo.find(s)
	var desplazado = crudo[pos]
	crudo[pos] = s
	if antes >= 0 and antes != pos:
		crudo[antes] = desplazado   # venia de otra ranura: se cruzan
	return true

# --- Peso / capacidad de carga ---
# De serie llevas un ZURRON pequeño (base_capacity). La Fuerza sube la capacidad.
var base_capacity: float = 25.0        # zurron de serie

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

# Cuanto suma ESTA mochila, con su tier y su rareza. El TIER es el eje gordo (bajar a por metal
# mejor tiene que notarse), y el salto se ACELERA: sobre la basica de +25, un T2 da +42 y un T3
# +67. Es una tabla y no una formula a proposito: los saltos son una decision de diseño (25/42/67),
# no el resultado de una curva que haya que adivinar. Nada de tier_mult del combate, que es
# geometrico y dispararia la carga.
# El PRIMER valor tiene que ser el mismo que la 'capacidad' de mochila_basica.tres: de ahi salen
# los factores de tier (T1 = x1 por definicion), y si se descuadran, todas las mochilas mienten.
const MOCHILA_CAPACIDAD_TIER := [25.0, 42.0, 67.0]

# Factor del tier respecto a la mochila base: sale de la tabla de arriba, nunca a mano.
func mochila_tier_factor(tier: int) -> float:
	var t: int = clampi(tier, 1, MOCHILA_CAPACIDAD_TIER.size())
	return float(MOCHILA_CAPACIDAD_TIER[t - 1]) / float(MOCHILA_CAPACIDAD_TIER[0])

# HASTA QUE FUERZA te premia cada mochila. El multiplicador de Fuerza tiene un tope duro (+50%,
# fuerza_capacity_bonus_max) y esta tabla dice a que Fuerza MEDIA se toca ese tope: pasado ese
# punto, ser mas fuerte no te hace cargar mas.
#
# Es del TIER DE LA MOCHILA y no un 999 global a proposito. Con el 999 fijo, un guerrero llegaba
# al tope antes del nivel 3 (el interno acumula el nivel 1: ~1200 de Fuerza) y a partir de ahi
# toda la Fuerza que ganase no le daba ni un gramo mas de carga — pero tampoco queremos que
# escale infinito. Asi que el limite se COMPRA: una mochila mejor vuelve a poner tu Fuerza a
# contar. T1 y T2 son las de los pisos de nivel 1 y saturan en 999; la T3 (pisos 13+) aguanta
# hasta 1700, que es un nivel 2 bien jugado (subes con ~700 y acumulas otros 999) sin llegar al
# maximo teorico de 1998.
# El TECHO no cambia por tier (siempre +50%): lo que compras es DONDE saturas, no cuanto.
#
# LA REGLA para los tiers que vengan (DOS tiers de mochila por NIVEL de jugador). OJO: NO es
# lineal, porque subir de nivel INFLA el acumulado oculto un NIVEL_SPIKE (x1.10) y eso se COMPONE
# (ver subir_nivel). El interno con el que empiezas cada nivel y lo que llegas a tener:
#     B(1) = 0                          sat(N) = B(N) + 999   <- exprimir el nivel entero
#     B(N+1) = (B(N) + subida) * 1.10   subida = con cuanto asciendes de verdad
#
# Y 'subida' NO es RANGO_C_MIN (600): ese es solo el requisito para PODER subir. Renta mas
# acumular antes de ascender, asi que la gente sube con bastante mas. Los dos extremos:
#     sube pronto (~700)          sube exprimido (999)
#     Nv.1 ->  999                Nv.1 ->  999
#     Nv.2 -> 1769                Nv.2 -> 2098
#     Nv.3 -> 2616                Nv.3 -> 3307
#     Nv.4 -> 3548                Nv.4 -> 4636
#
# La tabla se queda A PROPOSITO por DEBAJO de esa horquilla (Nv.2 -> 1700 y no 1769-2098): asi al
# final de cada nivel siempre sobra algo de Fuerza que no da carga, y eso es lo que empuja a
# comprar la mochila del tier siguiente. Si se igualara al maximo, la mochila nueva no se
# necesitaria nunca. Para los tiers futuros, mismo criterio: un pelin por debajo de B(N) + 999.
#
# Al añadir un tier hay que alargar ESTA tabla Y MOCHILA_CAPACIDAD_TIER a la vez: si una es mas
# corta que la otra, el clampi sujeta el indice y la mochila nueva se comporta como la ultima que
# exista (no peta, pero miente).
const MOCHILA_FUERZA_SATURACION := [999.0, 999.0, 1700.0]

# Sin mochila (zurron pelado) saturas como una T1: el zurron no es una mejora.
const SATURACION_SIN_MOCHILA := 999.0

# La Fuerza a la que satura la mochila que lleva HOY el grupo.
func mochila_fuerza_saturacion(m: BackpackData = null) -> float:
	var mo: BackpackData = m if m != null else mochila_equipo
	if mo == null:
		return SATURACION_SIN_MOCHILA
	var t: int = clampi(int(meta_de(mo)["tier"]), 1, MOCHILA_FUERZA_SATURACION.size())
	return float(MOCHILA_FUERZA_SATURACION[t - 1])

func capacidad_mochila(m: BackpackData = null) -> float:
	var mo: BackpackData = m if m != null else mochila_equipo
	if mo == null:
		return 0.0
	var meta: Dictionary = meta_de(mo)
	return mo.capacidad * mochila_tier_factor(int(meta["tier"])) \
		* Upgrades.rareza_mult_capacidad(int(meta["rareza"]))

# Equipar la mochila del grupo (null = quitarla y quedarse con el zurron de serie). Sin dueño: no
# hay que quitarsela a nadie porque no es de nadie.
func equipar_mochila(m: BackpackData) -> void:
	mochila_equipo = m

# Lo que llevarias CON esta mochila puesta (para comparar en el menu antes de equiparla). No es
# una suma a pelo: la Fuerza multiplica el contenedor entero, mochila incluida.
func capacidad_con_mochila(m: BackpackData) -> float:
	return _capacidad_con(base_capacity + capacidad_mochila(m), mochila_fuerza_saturacion(m))
# La Fuerza MULTIPLICA la capacidad del contenedor (zurron+mochila) hasta un
# maximo (a Fuerza 999 = +50%). Asi no puedes llevar de todo con un zurron.
var fuerza_capacity_bonus_max: float = 0.5  # +50% a Fuerza maxima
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

# Velocidad al ir SIN una pieza de armadura (slot vacio): ir ligero da un pelin de
# ventaja de velocidad, sin flipar. Se pondera por cobertura de slot (ir del todo
# desnudo = este valor). Ver armor_mods().
const SIN_ARMADURA_VEL_MULT := 1.08


# Las cinco habilidades de una ficha, en un Abilities. PersonajeData NO tiene un campo 'abilities':
# las guarda por separado (ability_consolidado y compañia) y las expone sueltas, asi que hay que
# montarlo. Existe como funcion propia porque hay varios sitios que necesitan un Combatant de usar y
# tirar (comer un plato, leer la imbuicion para el HUD) y ahi es facil escribir 'p.abilities' de
# memoria — que no existe y revienta EN EJECUCION, no al compilar.
func abilities_de(p: PersonajeData) -> Abilities:
	var a := Abilities.new()
	if p == null:
		return a
	a.fuerza = p.fuerza
	a.resistencia = p.resistencia
	a.destreza = p.destreza
	a.agilidad = p.agilidad
	a.magia = p.magia
	a.voluntad = p.voluntad
	return a


# Las MISMAS habilidades, pero con los estados encima (el 10% del plato). Un plato no es un bonus a
# una cosa concreta: son puntos de esa habilidad, temporales. Todo lo que cuelgue de ella tiene que
# notarlo — la Resistencia sube la vida maxima Y la defensa, la Agilidad la velocidad Y el critico.
# Antes esto solo pasaba DENTRO de la pelea (Combatant.abilities_eff), asi que comer un plato de
# Resistencia no te subia ni un punto de vida y parecia que la comida no hacia nada.
#
# Lee de la cache p.estados_hab (la llena refrescar_cache_estados): sin estados que toquen
# habilidades devuelve el objeto de abilities_de tal cual, sin copias ni trabajo.
func abilities_eff_de(p: PersonajeData) -> Abilities:
	var a := abilities_de(p)
	if p == null or p.estados_hab.is_empty():
		return a
	for clave in p.estados_hab:
		a.set(clave, int(round(float(a.get(clave)) * float(p.estados_hab[clave]))))
	return a


# Crea el Combatant de UN personaje del grupo con sus stats actuales (manteniendo la vida).
# Sin argumento = el que va en cabeza, que es el que pelea mientras el combate sea 1vN.
func crear_player_combatant(pj: PersonajeData = null) -> Combatant:
	var p: PersonajeData = pj if pj != null else lider()
	# CRUDAS: los estados se le restauran al Combatant unas lineas mas abajo (restaurar_estados_de_ficha)
	# y a partir de ahi es EL quien aplica el hab_mult, en abilities_eff(). Metersélas ya multiplicadas
	# aqui contaria el plato dos veces.
	var a := abilities_de(p)
	var c := Combatant.new(p.nombre, p.level, a,
		p.base_hp, p.base_attack, p.base_defense, p.base_speed)
	c.uid_formacion = String(p.uid)   # su sitio en la fila del combate sale de la formacion (ver pos_formacion)
	c.base_magic = p.base_magic
	# Bakeos de nivel: crítico plano (Destreza), factor de daño mágico y maná base (Magia).
	c.crit_flat = p.base_crit
	c.eficacia_bake = p.base_eficacia
	c.resist_voluntad_bake = p.base_resist_voluntad
	c.magia_base_factor = p.base_magia_factor
	c.base_attack_des = p.base_ataque_destreza()   # la base de las armas de Destreza (arco, ballesta)
	# El JUGADOR usa las formulas MULTIPLICATIVAS (la stat multiplica su base): es lo que hace que
	# el bakeo de subir de nivel se note (un punto nuevo multiplica una base mayor). Vida y maná se
	# recalculan aqui porque el Combatant los computo en su _init con las aditivas.
	c.stats_multiplicativas = true
	# ...pero la VIDA y el MANA MAXIMOS si van con los estados puestos, y aqui no hay doble conteo:
	# Combatant los congela en este momento y nunca los recalcula (por eso abilities_eff no los toca).
	# Sin esto, comer un plato de Resistencia te subia la defensa y no un solo punto de vida.
	var a_eff := abilities_eff_de(p)
	c.max_hp = StatsMath.max_hp_jugador(a_eff, p.base_hp) * Runas.vida_mult(p)   # + la Vida % de las runas
	c.max_mp = StatsMath.max_mp_jugador(a_eff, p.base_mp)
	if p.current_hp < 0.0:
		p.current_hp = float(c.max_hp)  # primera vez: vida llena
	c.current_hp = clampf(p.current_hp, 0.0, float(c.max_hp))

	# Mana y hechizos (KAN-56). El mana persiste como la vida (-1 = lleno).
	if p.current_mp < 0.0:
		p.current_mp = float(c.max_mp)
	c.current_mp = clampf(p.current_mp, 0.0, float(c.max_mp))
	# SIN los huecos: el combatiente solo quiere saber QUE puede lanzar. Los submenus de magia se
	# pintan seguidos (a 3 columnas), asi que un null aqui saldria como un boton fantasma.
	c.spells = hechizos_equipados(p).map(func(s): return Mejoras.para_combate(p, s))

	_aplicar_loadout(c, p)
	# El ESCUDO DE AGUA del set Marea: se monta con la pelea (esta fabrica es la de los dos caminos de entrada).
	c.runa_escudo_agua = float(c.max_hp) * c.runa_marea
	c.runa_escudo_max = c.runa_escudo_agua
	# Y LA CAPA DE AMBAR del set Ambar (03/11): es la costra del Tocon ambarino (se la come antes que la vida, viaja al
	# espejo, su tramo en la barra); rota, vuelve a los runa_ambar_turnos turnos suyos (CombatEnemigos.costra_vuelve).
	c.costra_max = float(c.max_hp) * c.runa_ambar
	c.costra = c.costra_max
	c.costra_turnos = c.runa_ambar_turnos
	_aplicar_pasivas_slayer(c, p)   # multiplicadores de daño por familia (pasivas RNG)
	# La IMBUICION que traia puesta del combate anterior. Va aqui, en la fabrica del combatiente, y
	# no en _abrir_pelea, porque asi la recuperan TAMBIEN los que se unen a mitad de pelea
	# (unir_aliado_al_combate pasa por esta misma funcion).
	restaurar_imbue_de_ficha(c, p)
	# La MUNICION que quedo cargada en la anterior (como la imbuicion), si es de esta arma.
	if lleva_arma_distancia(p):
		c.poner_municion_de_ficha(p.municion_cargada, int((p.equipped_main as WeaponData).tipo))
	# Y los ESTADOS con los que salio de la anterior: el veneno sigue corriendo, el buff sigue
	# puesto. Aqui por lo mismo que la imbuicion: es la fabrica por la que pasan los dos caminos de
	# entrada a una pelea (_abrir_pelea y unir_aliado_al_combate).
	restaurar_estados_de_ficha(c, p)
	return c


# Aplica al Combatant los modificadores del LOADOUT actual (armas + armadura):
# habilidades de combate, manos, bloqueo/evasion, velocidad, defensa de armadura y
# magia del equipo. Se usa al CREAR el combatiente y tambien para REAPLICAR el loadout
# en caliente cuando cambias de arma DURANTE el combate (dev, teclas K/L). No toca
# vida/mana/energia ni las stats base, solo lo que depende del equipo.
func _aplicar_loadout(c: Combatant, pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else lider()
	# Habilidades del loadout (KAN-57): NO todo lo que dan las armas, sino las que este
	# personaje SABE y lleva EQUIPADAS (como mucho MAX_HABILIDADES). El pool crudo del equipo
	# y el saneo del set viven en habilidades_equipadas(); aqui solo se recogen.
	# CON LOS HUECOS (los null incluidos): el orden en que las arrastraste es el orden en que salen en
	# el submenu de combate, y eso solo se sostiene si el indice del hueco llega hasta aqui. Quien
	# recorra abilities_combate tiene que saltarse los null.
	# (22/11) Con los nodos de su arbol (Mejoras): la copia montada solo vive en la pelea.
	var abils: Array = habilidades_con_huecos(p).map(func(ab): return Mejoras.para_combate(p, ab))
	# CARGAR, con arco o ballesta: siempre, detras de las cuatro (no ocupa hueco).
	if lleva_arma_distancia(p):
		abils = abils.duplicate()
		abils.append(HAB_CARGAR)
		abils.append(HAB_UNTAR)
	c.abilities_combate = abils
	# Mapa habilidad -> indices de MANO (arma) que la aportan. El dual de una habilidad
	# SOLO se activa si AMBAS armas la traen (daga+daga), no daga+estoque: cada arma tiene
	# SUS habilidades. Mano 0 = principal, 1 = secundaria (solo si es arma). Las de
	# escudo/varita no cuelgan de una mano -> mano principal (0). Ver Combatant/_usar_habilidad.
	var ability_hands: Dictionary = {}
	for ab in abils:
		if ab == null:
			continue
		var idxs: Array = []
		# Por la PLANTILLA (habilidades_de_item): con la lista de la copia guardada, una habilidad
		# nueva no aparecia en NINGUNA mano y caia siempre a la principal, perdiendo el dual.
		if p.equipped_main is WeaponData and habilidades_de_item(p.equipped_main).has(ab):
			idxs.append(0)
		if p.equipped_off is WeaponData and habilidades_de_item(p.equipped_off).has(ab):
			idxs.append(1)
		if idxs.is_empty():
			idxs.append(0)
		ability_hands[ab] = idxs
	c.ability_hands = ability_hands

	# Aplicar los modificadores del loadout. Las MANOS (1 o 2) se alternan por
	# golpe en combate; set_hands activa la primera. El resto son del loadout entero.
	var m := loadout_mods(p)
	c.set_hands(m["hands"])
	c.defend_block = m["defend_block"]
	c.fac_escudo = (m.get("fac_escudo", {}) as Dictionary).duplicate()
	c.fac_escudo_rangos = (m.get("fac_escudo_rangos", {}) as Dictionary).duplicate()
	c.fac_escudo_tipo = BasicoArbol.tipo_escudo(int((p.equipped_off as ShieldData).tamano)) if p.equipped_off is ShieldData else -1
	c.evasion_penal = m["evasion_penal"]
	c.defend_defense = m["defend_defense"]   # la del escudo: solo cuenta el turno que Defiendes
	c.defend_mdef = m["defend_mdef"]         # y su defensa MAGICA, igual (17/11)
	c.defend_bloqueo_magia = m["bloqueo_magia_frac"]   # y cuanto de su bloqueo vale contra la magia
	# AGGRO PASIVO: llevar ESCUDO ya te hace mas apetecible como objetivo, sin gastar turno (el que
	# va tapado y plantado delante se come mas golpes). defend_defense > 0 <=> hay escudo en la off.
	# La Provocacion multiplica esto durante unos turnos. Ver combat.gd._elegir_objetivo_enemigo.
	# El x2 es la BASE de llevar escudo; el aggro_mult del TAMAÑO lo inclina (0.6/1.0/1.6 -> 1.2/2.0/
	# 3.2). La rodela te deja escurrirte y la torre se planta delante: es lo que separa al duelista
	# del defensor definitivo. Ver ShieldData.aggro_mult.
	c.aggro_base = Combatant.AGGRO_ESCUDO * float(m["aggro_mult"]) if float(m["defend_defense"]) > 0.0 else 1.0
	# LA AMENAZA QUE GENERA (30/09): la del escudo que lleve (ShieldData.amenaza_mult), 1 sin escudo.
	c.amenaza_gen = float(m["amenaza_mult"]) if float(m["defend_defense"]) > 0.0 else 1.0
	# RIPOSTE AL BLOQUEAR: la rodela devuelve el golpe que para, por probabilidad y solo con la
	# guardia arriba. Ver combat.gd (las DOS ramas del golpe enemigo: basico y habilidad).
	c.escudo_contra_prob = float(m["contra_prob"])
	c.escudo_contra_mult = float(m["contra_mult"])
	# QUE ESCUDO SE LE DIBUJA. Sale del objeto y no de los mods porque es el TAMAÑO, que no lo toca
	# ni el tier ni la rareza (ver ShieldData.Tamano): un escudo pequeño mejorado sigue siendo
	# pequeño, y tiene que seguir viendose redondo.
	c.fx_escudo = int((p.equipped_off as ShieldData).tamano) if p.equipped_off is ShieldData else -1

	# Armadura: DEF plana aditiva + % de reduccion (media ponderada, acotada) +
	# velocidad + esquiva (Evasion) + resist. criticos (ResistCrit).
	var am := armor_mods(p)
	c.extra_defense = am["def_bonus"]
	c.extra_magic_def = am["mdef_bonus"]
	c.armor_reduction = am["reduction"]
	c.armor_reduction_magica = am["reduction_magica"]
	c.velocidad_mult = float(m["velocidad_mult"]) * float(am["velocidad_mult"])
	c.crit_resist = float(am["crit_resist"])
	# Resist. a estados: un SUELO propio de la carne (RESIST_ESTADOS_BASE) mas la de la armadura
	# (mejora Resistencia, KAN-58) mas la del escudo, todo bajo el mismo tope global.
	# El suelo va aqui y NO en Combatant: es del jugador y sus companeros, no de los bichos (ellos
	# tienen su EnemyData.status_resist, que es un rasgo de diseño de cada uno).
	#
	# SIN TOPE. Lo tenia porque la formula era una resta y el 100% era inmunidad literal; con el
	# cociente de StatusEffects.prob_final la resistencia es ilimitada y nunca hace inmune, que es lo
	# que deja la escalera abierta hasta las armaduras de tier alto sin romper nada.
	c.status_resist = RESIST_ESTADOS_BASE + float(am["resist_estados"]) + float(m["resist_estados"])
	# Y su espejo ofensivo: la EFICACIA que aporta el arma (rareza + nivel de mejora + la mejora
	# dedicada). Ver Upgrades.eficacia_de_arma.
	c.eficacia = float(m.get("eficacia", 0.0))
	# La esquiva de armadura BAJA el evasion_penal (negativo = bonus de esquiva).
	c.evasion_penal = float(m["evasion_penal"]) - float(am["evasion_bonus"])
	# Magia del equipo (KAN-95): amplificador, regen extra, eficiencia y velocidad de
	# casteo. Ni la armadura ni el SOBREPESO frenan el RECITADO (a diferencia del ataque): recitas al
	# mismo ritmo lleves lo que lleves puesto y cargues lo que cargues, porque no hablas mas despacio
	# por pesar mas. Solo el arma mágica (varita/bastón) cambia la velocidad de casteo, vía
	# m["cast_velocidad_mult"]. Ojo: la penalización de armadura (am["velocidad_mult"]) SIGUE
	# aplicando al ataque normal (c.velocidad_mult, arriba), y el sobrepeso también — pero ese vive
	# en el bucle de ATB (ver combat.gd, Combatant.overload_factor), no aquí.
	c.magic_amp = float(m["magic_amp"])
	c.amp_cura_corr = float(m.get("amp_cura_corr", 1.0))
	c.mp_regen_turno = float(m["mp_regen_turno"])
	c.mana_golpe_pct = float(m.get("mana_golpe_pct", 0.0))
	c.marca_varita = float(m.get("marca_varita", 0.0))
	c.mana_reduccion = float(m["mana_reduccion"])
	c.cast_velocidad_mult = float(m["cast_velocidad_mult"])
	# CRITICO MAGICO: va del loadout entero y no por mano (recitar no se hace con una mano), por eso
	# se pone aqui y no en _hand_from. Ver StatsMath.resolve_spell.
	c.crit_magico = float(m["crit_magico"])
	c.crit_dmg_magico = float(m["crit_dmg_magico"])

	# PERKS de combate (habilidades de desarrollo). Van los ULTIMOS, encima de lo que dan el equipo
	# y la armadura: son tuyos, no del loadout, asi que no dependen de lo que lleves puesto. Se leen
	# en vivo del RANGO de cada desarrollo (factor 0 = no lo tienes; escala hasta rango S).
	c.evasion_penal -= REFLEJOS_EVASION * factor_desarrollo("reflejos", p)   # esquiva como PENAL: negativo = esquivas mas
	c.magic_amp *= 1.0 + ERUDITO_MAGIA * factor_desarrollo("erudito", p)
	c.cast_velocidad_mult *= 1.0 + ENCANT_RAPIDO * factor_desarrollo("encantamiento_rapido", p)
	# LAS RUNAS (08/10/2026): sub-stats y sets de lo que lleva puesto. Las ultimas, encima de todo.
	Runas.aplicar(c, p)


# Combina la mano principal + la secundaria en los modificadores finales de
# combate. La secundaria aporta VELOCIDAD (dual) o BLOQUEO/penalizacion (escudo).
func loadout_mods(pj: PersonajeData = null) -> Dictionary:
	var p: PersonajeData = pj if pj != null else lider()
	var main: WeaponData = arma_main(p)   # sin arma equipada -> los puños
	# Mods del arma principal ya RESUELTOS (base × rareza + mejoras): de aqui salen la evasion y
	# el bloqueo escalados por rareza, en vez de los campos crudos del .tres. Antes la rareza no
	# tocaba la esquiva ni el bloqueo (una daga obra maestra esquivaba igual que una comun).
	var main_wm := Upgrades.weapon_mods(main, tier_mult(equip_tier("main", p)),
		equip_rareza("main", p), equip_mejoras("main", p))
	# Mods COMPARTIDOS (del loadout entero) + lista de MANOS (armas que alternan).
	var m := {
		"velocidad_mult": main.velocidad_mult,
		"defend_block": DEFEND_BLOCK_BASE,
		# DEFENSA del escudo: solo la del escudo, y solo al Defender (ver Combatant.defend_defense).
		# 0 = sin escudo (un arma no te tapa).
		"defend_defense": 0.0,
		"defend_mdef": 0.0,   # la MAGICA del escudo (17/11), igual: solo al Defender
		"bloqueo_magia_frac": StatsMath.DEFEND_BLOQUEO_MAGIA,   # sin escudo, la mitad del bloqueo contra la magia
		"resist_estados": 0.0,
		# PERSONALIDAD DEL ESCUDO (ver shield_data.gd). Los defaults viven AQUI y no solo en la rama
		# del escudo: sin escudo (dos manos, dual, mano libre) estas claves tienen que existir igual,
		# o el que las lee revienta. 1.0 = aggro normal, 0.0 = no ripostas al bloquear.
		"aggro_mult": 1.0,
		"amenaza_mult": 1.0,   # sin escudo, la amenaza de lo que haces a secas
		"contra_prob": 0.0,
		"contra_mult": 0.0,
		"fac_escudo": {},   # (30/11) las facultades del boton Defender (arbol del basico del escudo): id -> valor
		# EFICACIA del loadout: la mayor de las dos manos, NO la suma. Es una propiedad del golpe
		# (con que fuerza empujas los estados), no algo que se acumule por llevar dos armas: sumandola
		# el dual metia estados el doble de bien solo por serlo.
		"eficacia": float(main_wm.get("eficacia", 0.0)),
		# El arma principal define lo escurridizo que eres (daga = +esquiva). Un
		# evasion_penal NEGATIVO = bonus de esquiva (los escudos suman penal, encima).
		"evasion_penal": -float(main_wm["evasion"]),
		"hands": [_hand_from(main, "main", p)],   # mano principal siempre
	}
	# Lo que aporta la mejora de RAPIDEZ de la mano secundaria (1.0 = nada / sin arma en la off).
	var off_rapidez: float = 1.0
	if main.dos_manos:
		# Arma grande a dos manos: sin secundaria, pero bloquea decente por su tamaño.
		m["defend_block"] = StatsMath.capa(float(m["defend_block"]), float(main_wm["bloqueo"]))
	elif p.equipped_off is ShieldData:
		var sh: ShieldData = p.equipped_off
		# Por Upgrades, como las otras dos ramas: aqui se leian los campos crudos del .tres y por
		# eso el tier y la rareza del escudo no hacian NADA (mientras la tienda te cobraba el tier).
		var sh_m := Upgrades.shield_mods(sh, tier_mult(equip_tier("off", p)),
			equip_rareza("off", p), equip_mejoras("off", p))
		m["velocidad_mult"] *= float(sh_m["vel_mult"])   # el escudo te frena algo
		m["defend_block"] = StatsMath.capa(float(m["defend_block"]), float(sh_m["bloqueo"]))   # pero bloquea mucho (su capa)
		m["evasion_penal"] += float(sh_m["evasion_penal"])
		m["defend_defense"] = float(sh_m["def"])         # lo que de verdad distingue a un escudo
		m["defend_mdef"] = float(sh_m["mdef"])           # y lo que para de la magia (17/11)
		m["bloqueo_magia_frac"] = float(sh_m["bloqueo_magia_frac"])
		m["resist_estados"] = float(sh_m["resist_estados"])
		# Lo que hace que este escudo no sea otro con otros numeros: cuanto atrae los golpes y si
		# devuelve los que para. Se ASIGNAN (no se acumulan): solo cabe un escudo en la off.
		m["aggro_mult"] = float(sh_m["aggro_mult"])
		m["amenaza_mult"] = float(sh_m["amenaza_mult"])
		m["contra_prob"] = float(sh_m["contra_prob"])
		m["contra_mult"] = float(sh_m["contra_mult"])
		# LA LINEA DEL ESCUDO (23/11, arbol del basico): un paso por nivel, cada tamaño lo suyo (nunca el bloqueo).
		# (30/11) el arbol del boton Defender: cada nivel cogido es un paso de su linea, y sus facultades van a la pelea.
		var tipo_e: int = BasicoArbol.tipo_escudo(int(sh.tamano))
		var arbol_e: Dictionary = basico_de(tipo_e, p)
		var lin_e: int = maxi(linea_extra("escudo_%d" % int(sh.tamano), p), (arbol_e.get("elec", []) as Array).size())
		m["fac_escudo"] = BasicoArbol.de_mano(arbol_e, tipo_e)["fac"]
		m["fac_escudo_rangos"] = (arbol_e.get("fac", {}) as Dictionary).duplicate()
		var por_e: Dictionary = BasicoArbol.ESCUDO_POR_NIVEL.get(int(sh.tamano), {})
		if lin_e > 0 and not por_e.is_empty():
			var campo_e: String = String(por_e["campo"])
			if por_e.has("suma"):
				m[campo_e] = float(m[campo_e]) + float(por_e["suma"]) * lin_e
			else:
				m[campo_e] = float(m[campo_e]) * (1.0 + float(por_e["mult"]) * lin_e)
	elif p.equipped_off is WeaponData:
		var off: WeaponData = p.equipped_off
		# Mods de la secundaria ya resueltos: de aqui salen su bloqueo y su RAPIDEZ (mas abajo).
		var off_wm := Upgrades.weapon_mods(off, tier_mult(equip_tier("off", p)),
			equip_rareza("off", p), equip_mejoras("off", p))
		# Base: la velocidad de la PRINCIPAL con el bonus fijo de dual (decreciente
		# si la principal ya es rapida) + lo que aporte de mas la SECUNDARIA sobre
		# la linea base (una maza de secundaria no resta ni suma; una daga si suma).
		# Ese extra va con el velocidad_mult CRUDO a proposito: es la velocidad por TAMAÑO del arma
		# (daga 1.35 / maza 1.00), que es cosa del tipo. Lo que aporte su MEJORA de Rapidez se aplica
		# aparte, al final, para que la de la principal y la de la off no pesen lo mismo.
		var frac := clampf((main.velocidad_mult - ONE_HAND_VEL_MIN) / (ONE_HAND_VEL_MAX - ONE_HAND_VEL_MIN), 0.0, 1.0)
		var dual_bonus := lerpf(DUAL_BONUS_SLOW, DUAL_BONUS_FAST, frac)
		var off_extra := maxf(0.0, off.velocidad_mult - ONE_HAND_VEL_MIN) * OFF_HAND_SPEED_WEIGHT
		m["velocidad_mult"] = main.velocidad_mult * (1.0 + dual_bonus) + off_extra
		# RAPIDEZ de la secundaria, a mitad de peso (ver OFF_HAND_RAPIDEZ_PESO). Se guarda para
		# aplicarlo abajo junto con el de la principal.
		off_rapidez = 1.0 + (float(off_wm["vel_mult"]) - 1.0) * OFF_HAND_RAPIDEZ_PESO
		# La eficacia del dual = la MEJOR de las dos manos (ver la nota de arriba).
		m["eficacia"] = maxf(float(m["eficacia"]), float(off_wm.get("eficacia", 0.0)))
		m["defend_block"] = StatsMath.capa(float(m["defend_block"]), float(off_wm["bloqueo"]))   # bloqueo mediocre con arma
		# Dual: la secundaria es la 2ª mano -> se alterna con la principal golpe a
		# golpe. Cada arma conserva su MV/crit/aturdir propios (no se promedian).
		(m["hands"] as Array).append(_hand_from(off, "off", p))
	elif p.equipped_off == null and main.agarre_motion > 0.0:
		# (27/11) EL AGARRE A DOS MANOS (espada larga): la otra mano vacia coge tambien la empuñadura. Pega mas y algo mas
		# lento; sin escudo, sin su bloqueo (el del arma de una mano no cuenta, como siempre). Las habilidades de "mano libre"
		# salen y las de escudo no (Game.pool_habilidades).
		m["velocidad_mult"] = float(m["velocidad_mult"]) * main.agarre_velocidad
		((m["hands"] as Array)[0] as Dictionary)["motion_value"] = main.agarre_motion
		m["a_dos_manos"] = true
	# else: mano secundaria vacia -> una sola mano (la principal).
	# RAPIDEZ: la de la principal cuenta entera; la de la secundaria, la mitad (y antes, nada).
	m["velocidad_mult"] = float(m["velocidad_mult"]) * float(main_wm["vel_mult"]) * off_rapidez

	# --- MAGIA (KAN-95): magic_amp, regen de maná, eficiencia y velocidad de CASTEO ---
	# El baston (main.es_magica) y/o la varita (off = WandData) aportan estos mods.
	# La varita no añade mano de ataque (bloqueo/evasion ~0) -> se ignora en lo fisico.
	var magic_amp := 1.0
	var amp_cura_corr := 1.0   # (22/11) ver Upgrades.magic_mods
	var mp_regen_turno := 0.0
	var mana_reduccion := 0.0
	var cast_vel_add := 0.0
	# CRITICO MAGICO (29/07): lo aporta la mejora de Precision del baston y/o la varita. Se SUMAN los
	# dos (llevar las dos cosas no es posible hoy —el baston ocupa las dos manos— pero si algun dia
	# lo fuera, sumar es lo coherente con el resto de mods magicos).
	var crit_magico := 0.0
	var crit_dmg_magico := 0.0
	# Recitar un encantamiento no se hace con el arma: por defecto va a velocidad NORMAL (1.0).
	# Solo las armas MAGICAS (baston / varita) la tocan, y con su campo PROPIO cast_vel_mult:
	# lo rapido que RECITAS con un arma no tiene por que ser lo rapido que la BLANDES.
	var cast_base := 1.0
	if main.es_magica:
		cast_base = main.cast_vel_mult
		var mm := Upgrades.magic_mods(main.magic_amp, tier_mult(equip_tier("main", p)), equip_rareza("main", p), equip_mejoras("main", p))
		magic_amp *= float(mm["magic_amp"])
		amp_cura_corr *= float(mm.get("amp_cura_corr", 1.0))
		mp_regen_turno += main.mp_regen_turno * float(mm["regen_mult"])
		mana_reduccion += float(mm["mana_reduccion"])
		cast_vel_add += float(mm["cast_vel_add"])
		crit_magico += main.crit_bonus + float(mm["crit_magico"])
		crit_dmg_magico += float(mm["crit_dmg_magico"])
	if p.equipped_off is WandData:
		var wand: WandData = p.equipped_off
		var mo := Upgrades.magic_mods(wand.magic_amp, tier_mult(equip_tier("off", p)), equip_rareza("off", p), equip_mejoras("off", p))
		magic_amp *= float(mo["magic_amp"])
		amp_cura_corr *= float(mo.get("amp_cura_corr", 1.0))
		mp_regen_turno += wand.mp_regen_turno * float(mo["regen_mult"])
		mana_reduccion += float(mo["mana_reduccion"])
		cast_vel_add += float(mo["cast_vel_add"])
		crit_magico += wand.crit_bonus + float(mo["crit_magico"])
		crit_dmg_magico += float(mo["crit_dmg_magico"])
		cast_base = wand.cast_vel_mult   # al castear, la barra usa la velocidad de la varita
	m["magic_amp"] = magic_amp
	m["amp_cura_corr"] = amp_cura_corr
	# El BONO va aqui, en la MECANICA, y no en el mp_regen_turno de baston.tres/varita.tres: los
	# items son COPIAS (crear_item hace base.duplicate() y la copia se guarda en la partida), asi
	# que tocar el .tres solo afectaria a los que se forjaran a partir de ahora. Puesto aqui vale
	# tambien para el baston que ya llevas encima, porque esto se recalcula en cada
	# crear_player_combatant.
	# Un solo numero sube los DOS momentos en que el arma magica da mana: el goteo por turno en
	# combate y el mana al ganarlo, porque StatsMath.mp_por_kill se calcula desde este mismo valor.
	m["mp_regen_turno"] = mp_regen_turno * MAGIA_REGEN_BONUS
	# Mana al acertar el basico, de la FICHA BASE (ver mana_golpe_pct_de).
	m["mana_golpe_pct"] = (mana_golpe_pct_de(main) if main.es_magica else 0.0) 		+ (mana_golpe_pct_de(p.equipped_off) if p.equipped_off is WandData else 0.0)
	# LA MARCA DEL BASICO (23/11): la del baston va en su mano (arbol); con VARITA, el basico del arma principal deja la
	# marca a la mitad desde su primer paso (piso 12 del nivel 1, al subir a nivel 2).
	m["marca_varita"] = BasicoArbol.MARCA_VARITA if p.equipped_off is WandData and linea_extra("varita", p) > 0 else 0.0
	m["mana_reduccion"] = minf(0.25, mana_reduccion)
	m["cast_velocidad_mult"] = cast_base * (1.0 + cast_vel_add)
	m["crit_magico"] = crit_magico
	m["crit_dmg_magico"] = crit_dmg_magico
	return m


# PODER MAGICO de un personaje: lo que MULTIPLICA el daño de un hechizo, igual que fuerza_factor
# multiplica el raw de un golpe. = su Magia × el bakeo de nivel × la amplificacion del arma
# (baston en la main y/o varita en la off). 1.0 = ni Magia ni arma magica.
#
# NO incluye StatsMath.SPELL_DAMAGE_MULT: ese es un multiplicador GLOBAL de todos los hechizos de
# todo el mundo, no dice nada de ESTE personaje, y vive en SpellData.dano_mostrado(). Mezclarlos
# hacia que un tio sin magia leyera "poder ×1.50" en su ficha.
#
# Vive aqui (y no en el menu, que es donde nacio) porque lo necesitan DOS pantallas: la ficha de
# Estadisticas y la de cada hechizo. Con la cuenta duplicada, tarde o temprano dirian cosas distintas.
func poder_magico(pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else lider()
	# + el Daño magico % de las runas (09/10): en la pelea va en magic_amp (Runas.aplicar) y aqui no salia.
	return StatsMath.magia_factor(float(p.magia)) * p.base_magia_factor \
		* float(loadout_mods(p)["magic_amp"]) * (1.0 + float(Runas.totales(p).get("dano_magico_pct", 0.0)))


# Extrae los datos POR MANO de un arma (lo que cambia golpe a golpe en dual). Todo sale ya
# RESUELTO de Upgrades.weapon_mods (base × rareza + mejoras × tier del slot): el crit y el
# aturdir ya llevan dentro el campo base del arma, no se le suman aparte (antes se cogian en
# crudo del .tres y la rareza no los tocaba -> obra maestra daba el mismo critico que comun).
func _hand_from(w: WeaponData, slot: String, pj: PersonajeData = null) -> Dictionary:
	var wm := Upgrades.weapon_mods(w, tier_mult(equip_tier(slot, pj)),
		equip_rareza(slot, pj), equip_mejoras(slot, pj))
	# DURABILIDAD: un arma gastada pega menos (con tope), y rota se va a los suelos. Solo toca
	# el raw (su daño); no altera motion_value/crit/identidad. Los puños (main null) no se gastan.
	var dur_mult: float = durabilidad_mult(durabilidad_slot(slot, pj)) if w != null else 1.0
	return {
		"nombre": w.nombre,
		"slot": slot,   # para saber que arma desgastar al golpear (main/off)
		"motion_value": w.motion_value,
		"ataque_arma": float(wm["raw"]) * dur_mult,
		# Con que stat escala (0 Fuerza, 1 Destreza): por mano, como todo lo del arma.
		"escala_des": w.escala_destreza,
		# Si DISPARA (arco, ballesta) y si el virote atraviesa (ballesta): ver CombatTactico.blancos_del_disparo.
		"distancia": Forge.es_de_distancia(w),
		"perfora": int(w.tipo) == WeaponData.Tipo.BALLESTA,
		# Defensa que ignora. Por mano: en dual cada arma trae la suya.
		"penetracion": Upgrades.penetracion_arma(w),
		"crit_bonus": float(wm["crit"]),
		"crit_dmg": float(wm["crit_dmg"]),
		"precision": wm["precision"],
		"dano_tipo": int(w.dano_tipo),
		"aturdir_base": float(wm["aturdir"]),
		# Energia que repone el basico con esta arma (0 = default global de combate). Las pesadas
		# la suben (pegan menos veces). No la escala tier/rareza: es identidad del arma, no potencia.
		"energia_regen": w.energia_ataque,
		# QUE GESTO hace al pegar. Va POR MANO y no en el Combatant a secas porque en dual cada mano
		# lleva su arma: con una daga y una espada corta, cada golpe tiene que verse el suyo. Lo
		# reparte _apply_hand cuando toca esa mano (ver Combatant.advance_hand).
		"fx": int(CombatFX.FX_ARMA.get(int(w.tipo), CombatFX.Estilo.MELEE)),
		# Hasta donde llega en la pelea del mapa. Por mano: en dual cada golpe llega lo que su arma.
		"alcance": w.alcance_real(),
		# EL ARBOL DEL BASICO de este TIPO de arma (23/11): por mano, cada golpe con las mejoras de SU arma.
		"arbol": BasicoArbol.de_mano(basico_de(int(w.tipo), pj), int(w.tipo)) if int(w.tipo) != WeaponData.Tipo.PUNOS else {},
	}


# True si ESTE loadout (con 'main' de principal) admite 'item' en la secundaria.
# Escudo o vacio: siempre (si la principal no es a 2 manos). Arma: debe permitir
# dual y, si la principal solo admite off-hand ligera (espada larga), ser ligera.
# Ademas, no puedes llevar en las dos manos el MISMO objeto: para ir a dual
# necesitas dos armas distintas en el baul.
# 'main' puede ser null (MANOS VACIAS): entonces solo se admite escudo, varita o nada. Un
# arma en la secundaria con la principal vacia seria un descuido, no una jugada: si quieres
# esa espada, va en la PRINCIPAL.
func _secundaria_valida(main: WeaponData, item: Resource) -> bool:
	if main == null:
		return item == null or item is ShieldData or item is WandData
	if main.dos_manos:
		return false
	if item != null and item == main:
		return false   # la misma arma fisica no puede ocupar las dos manos
	if item is WandData:
		# La varita (soporte) va con armas LIGERAS (daga / espada corta / maza peq / estoque)
		# Y con la ESPADA LARGA (que si no solo admite escudo): buena combinacion de soporte.
		# Y a PUÑOS (26/09, lo dijo el: "tiene poca utilidad, pero se puede"), como con las manos vacias.
		return int(main.tipo) in [WeaponData.Tipo.DAGA, WeaponData.Tipo.ESPADA_CORTA,
			WeaponData.Tipo.MAZA_PEQ, WeaponData.Tipo.ESPADA_LARGA, WeaponData.Tipo.ESTOQUE, WeaponData.Tipo.PUNOS]
	if item is WeaponData:
		var w: WeaponData = item
		if not w.puede_dual:
			return false
		if main.off_hand_solo_escudo:
			return false   # este main (espada larga) no admite NINGUN arma en off
	return true   # ShieldData o null

# Equipa un arma en la mano principal; null = DESEQUIPAR (manos vacias, peleas a puños).
# Revalida la secundaria: si la nueva principal no la admite (2 manos, solo-ligera, o manos
# vacias con un arma en la off), la quita.
func equipar_arma(w: WeaponData, pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else lider()
	if equipo_bloqueado_por_encargo(w, p):
		return
	var prestado_antes: SpellData = hechizo_del_arma(p)   # hay que leerlo ANTES de cambiar de manos
	_quitar_a_los_demas(w, p)
	p.equipped_main = w
	p.equip_meta["main"] = meta_de(w)   # null -> meta por defecto: el puño no se mejora
	# La municion que llevaba cargada, si la nueva arma no la dispara, vuelve a la bolsa.
	_soltar_municion_que_no_encaja(p)
	if not _secundaria_valida(w, p.equipped_off):
		p.equipped_off = null
		p.equip_meta["off"] = _meta_por_defecto()
	# El baston trae su hechizo de serie puesto -- y al soltarlo se lo lleva. Ojo: esta llamada va
	# DESPUES de revalidar la secundaria, porque un main de dos manos tira la varita y con ella su
	# hechizo prestado.
	_sincronizar_hechizo_del_arma(p, prestado_antes)

# Equipa la mano secundaria (arma dual o escudo); null = vacia.
func equipar_secundaria(item: Resource, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else lider()
	if not _secundaria_valida(p.equipped_main as WeaponData, item) or equipo_bloqueado_por_encargo(item, p):
		return false
	var prestado_antes: SpellData = hechizo_del_arma(p)
	_quitar_a_los_demas(item, p)
	p.equipped_off = item
	p.equip_meta["off"] = meta_de(item)
	_sincronizar_hechizo_del_arma(p, prestado_antes)   # la varita trae su hechizo de serie
	return true

# Equipa una pieza de armadura en su slot ("casco", "pecho", ...); null = vacio.
func equipar_armadura(slot: String, pieza: ArmorData, pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else lider()
	if equipo_bloqueado_por_encargo(pieza, p):
		return
	_quitar_a_los_demas(pieza, p)
	p.set("equipped_" + slot, pieza)
	p.equip_meta[slot] = meta_de(pieza)


# EL QUE ESTA DE ENCARGO SE LLEVA SU EQUIPO: ni se le cambia, ni se le quita una pieza para ponersela
# a otro (el _quitar_a_los_demas de arriba lo haria en silencio). Lo miran las funciones de equipar
# como red de seguridad; la UI ya desactiva los botones antes.
func equipo_bloqueado_por_encargo(item: Resource, p: PersonajeData) -> bool:
	if esta_de_encargo(p):
		return true
	var quien: PersonajeData = quien_lleva(item)
	return quien != null and quien != p and esta_de_encargo(quien)


# UN objeto, UNA persona. El baul es comun a todo el grupo, asi que al ponerle a alguien una
# espada hay que quitarsela a quien la llevara antes: si no, dos personajes irian con LA MISMA
# instancia y compartirian mejoras, durabilidad y desgaste (pegar con una gastaria la de la otra).
# Se le quita al otro en silencio, que es lo que espera cualquiera al mover una pieza de sitio.
func _quitar_a_los_demas(item: Resource, dueno: PersonajeData) -> void:
	if item == null:
		return
	for otro in plantilla:
		if otro == dueno:
			continue
		for slot in EQUIP_SLOTS:
			if otro.get("equipped_" + slot) == item:
				otro.set("equipped_" + slot, null)
				if otro.equip_meta.has(slot):
					otro.equip_meta[slot] = _meta_por_defecto()
				print("[equipo] %s le cede %s a %s" % [otro.nombre, item_display_name(item), dueno.nombre])


# Recorre los 5 slots de armadura y combina:
#  - def_bonus: DEF plana SUMADA (defensa_base × motion_def × tier). SIN techo.
#  - reduction: % de reduccion como MEDIA PONDERADA por cobertura (slot vacio = 0),
#    acotada por StatsMath.ARMOR_REDUCTION_MAX.
#  - velocidad_mult: velocidad combinada por cobertura (como las armas). Un slot
#    VACIO aporta el bonus de "sin armadura" (ir ligero); set completo de una
#    categoria = su velocidad; mezclar interpola. Afecta a combate Y mapa.
func armor_mods(pj: PersonajeData = null) -> Dictionary:
	var p: PersonajeData = pj if pj != null else lider()
	var def_bonus := 0.0
	var mdef_bonus := 0.0    # DEF MAGICA de la armadura (08/10/2026), como la fisica
	var reduction := 0.0
	var reduction_magica := 0.0   # % contra la magia, al reves que la fisica (ver ArmorData)
	var vel_delta := 0.0     # suma ponderada de (velocidad_mult - 1)
	var evasion := 0.0       # esquiva de armadura (mejora Evasion, ligeras/medias)
	var crit_resist := 0.0   # resist. criticos (mejora ResistCrit, pesadas)
	var resist_estados := 0.0  # resist. a estados alterados (mejora Resistencia, KAN-58)
	var rareza_max := 0        # la mejor rareza entre las piezas: escala los topes agregados
	# Tope de esquiva, ponderado por cobertura segun la CLASE de cada pieza (ver EVASION_CAP_TIPO).
	# Un slot vacio no aporta tope: ir sin peto no te hace mas escurridizo que llevar cuero.
	var cap_evasion := 0.0
	var slots := [
		[p.equipped_casco, "casco"], [p.equipped_pecho, "pecho"], [p.equipped_manos, "manos"],
		[p.equipped_pantalones, "pantalones"], [p.equipped_botas, "botas"],
	]
	for s in slots:
		var pieza: ArmorData = s[0]
		# La cobertura sale de cobertura_slot y no de una constante escrita aqui: la ficha de la
		# pieza usa esa misma funcion para decir lo que aporta, y con dos copias podrian discrepar.
		var cob: float = cobertura_slot(str(s[1]))
		if pieza == null:
			# Slot vacio: bonus de ir ligero (ponderado por cobertura).
			vel_delta += cob * (SIN_ARMADURA_VEL_MULT - 1.0)
			continue
		var slot: String = str(s[1])
		var meta: Dictionary = _meta(slot, p)   # tier, rareza y mejoras de una vez (antes, 5 lecturas por pieza)
		var tier: int = int(meta["tier"])
		var rareza: int = int(meta["rareza"])
		rareza_max = maxi(rareza_max, rareza)
		var pm := Upgrades.armor_piece_mods(pieza, tier_mult(tier), rareza, meta["mejoras"], tier)
		# DURABILIDAD: una pieza gastada protege menos (con tope), y rota se va a los suelos.
		# Solo toca lo defensivo (DEF y reduccion), no la esquiva/velocidad/identidad.
		var dur_mult: float = durabilidad_mult(durabilidad_slot(slot, p))
		def_bonus += float(pm["def"]) * dur_mult             # DEF (tier×rareza×mejoras), sin techo
		mdef_bonus += float(pm["mdef"]) * dur_mult           # DEF magica, igual
		reduction += cob * float(pm["reduccion"]) * dur_mult # media ponderada (cobertura suma 1.0)
		reduction_magica += cob * float(pm["reduccion_magica"]) * dur_mult
		vel_delta += cob * (float(pm["vel_mult"]) - 1.0)     # velocidad ponderada
		evasion += float(pm["evasion"])
		cap_evasion += cob * Upgrades.cap_evasion_tipo(int(pieza.tipo))
		crit_resist += float(pm["crit_resist"])
		# PONDERADA POR COBERTURA, como la reduccion: es lo que hace que la armadura completa valga
		# mas que dos piezas sueltas. Sin esto, unos guanteletes rendian lo mismo que un peto y
		# vestirse entero no se notaba en absoluto (ver Upgrades.resist_de_armadura).
		resist_estados += cob * float(pm["resist_estados"])
	# Los topes agregados suben con la MEJOR rareza equipada (la reduccion NO: es de tipo, y su
	# techo es de balance, no de calidad).
	reduction = clampf(reduction, 0.0, StatsMath.ARMOR_REDUCTION_MAX)
	reduction_magica = clampf(reduction_magica, 0.0, StatsMath.ARMOR_REDUCTION_MAX)
	# El tope de esquiva depende de la CLASE de lo que llevas puesto (ver Upgrades.EVASION_CAP_TIPO),
	# ponderado por cobertura: mezclar cuero y hierro da un tope intermedio en vez de regalarte el de
	# la ligera por llevar un guantelete.
	evasion = clampf(evasion, 0.0, Upgrades.cap_rareza(cap_evasion, rareza_max))
	crit_resist = clampf(crit_resist, 0.0, Upgrades.cap_rareza(Upgrades.RESIST_CRIT_CAP, rareza_max))
	# La resist. a ESTADOS NO SE CAPA, y es la excepcion de las cinco: con el cociente de
	# StatusEffects.prob_final no hay ningun valor que haga inmune, asi que un techo solo serviria
	# para que a partir de cierto punto mejorar la armadura dejara de hacer nada. Cada punto rinde
	# menos que el anterior por la propia formula (1/(1+r)), que es el freno bueno.
	resist_estados = maxf(resist_estados, 0.0)
	return {"def_bonus": def_bonus, "mdef_bonus": mdef_bonus, "reduction": reduction,
		"reduction_magica": reduction_magica, "velocidad_mult": 1.0 + vel_delta,
		"evasion_bonus": evasion, "crit_resist": crit_resist, "resist_estados": resist_estados}


# Multiplicador de velocidad de la armadura (para el movimiento en mapa; en combate
# ya va dentro de Combatant.velocidad_mult). 1.0 = neutro.
func armor_speed_mult(pj: PersonajeData = null) -> float:
	return float(armor_mods(pj)["velocidad_mult"])


# --- Peso / capacidad ---
# Cuanto MAS carga el grupo por cada acompañante. Son manos de mas para repartirse los sacos, no un
# zurron entero por cabeza: bajar de tres tiene que dar algo, pero si cada uno sumara su contenedor
# la carga se iria al triple y el peso dejaria de significar nada.
const CARGA_POR_ACOMPANANTE := 0.15

# La capacidad de un contenedor (zurron + mochila) para el GRUPO que baja hoy.
# La Fuerza que lo multiplica es la MEDIA del equipo, no la del que va en cabeza: asi el numero no
# BAILA al cambiar de lider con las teclas 1/2/3 (que es lo que pasaba antes, y encima con una cache
# que ni se recalculaba). Media y no SUMA a proposito: sumando, tres personajes a 333 ya tocarian el
# tope de 999 y a partir de ahi subir Fuerza no daria ni un kilo mas.
# 'saturacion' = la Fuerza media a la que se toca el tope del multiplicador. La pone la MOCHILA
# (ver MOCHILA_FUERZA_SATURACION), asi que el mismo grupo con la misma Fuerza rinde distinto segun
# lo que lleve a la espalda.
# 'grupo' = quienes cargan. Por defecto el equipo que baja hoy, que es el caso de siempre; los
# ENCARGOS pasan su propia cuadrilla, que no tiene por que solaparse con el party.
func _capacidad_con(contenedor: float, saturacion: float, grupo: Array = []) -> float:
	var quienes: Array = party if grupo.is_empty() else grupo
	var suma: float = 0.0
	var n: int = 0
	for pj in quienes:
		# Fuerza CONSOLIDADA, no la visible: si no, al subir de nivel perderias capacidad de carga (el
		# visible vuelve a 0). La consolidada tampoco se desploma al ascender, asi que cumple igual —
		# y ademas espera al altar, como todos los efectos. Mismo criterio que el aguante y la
		# recoleccion (antes esto leia la INTERNA y la carga te subia sin haber descansado).
		#
		# Y con los ESTADOS puestos (_eff). El plato de Fuerza entra por DOS vias distintas y es a
		# proposito: aqui multiplica -eres mas fuerte, luego cargas mas- y ademas suma su mochila_extra
		# plana mas abajo. Antes solo llegaba la plana, y por eso parecia que la Fuerza del plato no
		# hacia nada mas que un saco de regalo.
		suma += stat_consolidado_eff("fuerza", pj)
		n += 1
	var media: float = suma / float(maxi(1, n))
	var mult: float = 1.0 + clampf(media / maxf(1.0, saturacion), 0.0, 1.0) * fuerza_capacity_bonus_max
	var manos: float = 1.0 + CARGA_POR_ACOMPANANTE * float(maxi(0, n - 1))
	# CARGA EXTRA por ir comido (plato de Fuerza). Va PLANA y al FINAL, fuera de los multiplicadores:
	# es un "cargo un saco mas", no un aumento de lo fuerte que eres, asi que ni la escala la Fuerza
	# ni la multiplica el numero de manos. Y SUMA por persona (cada uno carga lo suyo), por eso sale
	# de la cache estados_mochila de cada ficha y no del lider.
	var extra: float = 0.0
	for pj in quienes:
		extra += pj.estados_mochila
	return contenedor * mult * manos + extra

func capacidad_carga() -> float:
	return _capacidad_con(base_capacity + capacidad_mochila(), mochila_fuerza_saturacion())

func peso_actual() -> float:
	# EL CARBON NO PESA: vive en la carbonera, que no entra en la cuenta (la luz no es equipo opcional sino el
	# requisito para ver, asi que cobrar carga por llevar con que ver seria cobrar dos veces). Cada Monton guarda
	# su peso en cache y solo lo rehace cuando cambia: antes esto recorria la bolsa entera varias veces por frame.
	return cristales.peso() + bolsa.peso()

func ratio_carga() -> float:
	var cap: float = capacidad_carga()
	return 0.0 if cap <= 0.0 else peso_actual() / cap

func esta_sobrecargado() -> bool:
	return ratio_carga() >= overload_threshold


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


# --- LA RUTA DE LA PLANTILLA de una pieza -----------------------------------------------------
#
# Un item es base.duplicate(), y la copia PIERDE su resource_path: por eso crear_item apunta la ruta
# de su plantilla en meta["ruta_base"]. Pero eso se añadio con el cofre compartido (hito 4), asi que
# TODO el equipo forjado o comprado antes se quedo sin ella — y sin ruta no se puede reconstruir en
# otra maquina: el que se unia a una pelea entraba DESNUDO y peleaba con los puños.
#
# Se recupera atando la pieza a su plantilla por el NOMBRE (la copia conserva todos sus campos), y
# se apunta en la meta: asi la pieza queda reparada para siempre (se guarda en el save) y no hay que
# volver a buscarla.
const _CARPETAS_PLANTILLAS := ["res://resources/weapons", "res://resources/shields",
	"res://resources/wands", "res://resources/backpacks", "res://resources/armor",
	"res://resources/tools"]

# MANIFIESTO de plantillas: la lista EXPLICITA de todas las piezas base del juego. Es la fuente de
# verdad en el .exe EXPORTADO, donde DirAccess NO enumera los recursos del .pck (devolvia "indice: 0"
# y por eso el arma de un compañero no viajaba y peleaba con los puños). load() por ruta SI funciona
# en el .pck, asi que basta con tener las rutas. En el EDITOR se contrasta con un escaneo real y se
# avisa si el manifiesto se ha quedado corto (al añadir una plantilla nueva hay que apuntarla aqui).
const _MANIFIESTO_PLANTILLAS := [
	"res://resources/weapons/baston.tres", "res://resources/weapons/daga.tres",
	"res://resources/weapons/espada_corta.tres", "res://resources/weapons/espada_larga.tres",
	"res://resources/weapons/estoque.tres", "res://resources/weapons/hacha_grande.tres",
	"res://resources/weapons/mandobles.tres", "res://resources/weapons/martillo_grande.tres",
	"res://resources/weapons/maza_peq.tres", "res://resources/weapons/punos.tres",
	"res://resources/weapons/arco.tres", "res://resources/weapons/ballesta.tres",
	"res://resources/shields/escudo_grande.tres", "res://resources/shields/escudo_normal.tres",
	"res://resources/shields/escudo_pequeno.tres",
	"res://resources/wands/varita.tres",
	"res://resources/backpacks/mochila_basica.tres",
	"res://resources/tools/pico_basico.tres", "res://resources/tools/hoz_basica.tres",
	"res://resources/tools/hacha_basica.tres",
	"res://resources/tools/cana_basica.tres", "res://resources/tools/cuchillo_basico.tres",
	"res://resources/tools/farolillo_basico.tres",
	"res://resources/armor/cuero_botas.tres", "res://resources/armor/cuero_casco.tres",
	"res://resources/armor/cuero_manos.tres", "res://resources/armor/cuero_pantalones.tres",
	"res://resources/armor/cuero_pecho.tres",
	"res://resources/armor/hierro_botas.tres", "res://resources/armor/hierro_casco.tres",
	"res://resources/armor/hierro_manos.tres", "res://resources/armor/hierro_pantalones.tres",
	"res://resources/armor/hierro_pecho.tres",
	"res://resources/armor/hierro_completo_botas.tres", "res://resources/armor/hierro_completo_casco.tres",
	"res://resources/armor/hierro_completo_manos.tres", "res://resources/armor/hierro_completo_pantalones.tres",
	"res://resources/armor/hierro_completo_pecho.tres",
	"res://resources/armor/placas_botas.tres", "res://resources/armor/placas_casco.tres",
	"res://resources/armor/placas_manos.tres", "res://resources/armor/placas_pantalones.tres",
	"res://resources/armor/placas_pecho.tres",
	# La TELA (08/10, fase 2 de los planes tras el playtest): sin apuntar no viajaba en el .exe.
	"res://resources/armor/tela_botas.tres", "res://resources/armor/tela_casco.tres",
	"res://resources/armor/tela_manos.tres", "res://resources/armor/tela_pantalones.tres",
	"res://resources/armor/tela_pecho.tres",
]
var _indice_plantillas: Dictionary = {}   # "clase|nombre" -> ruta (perezoso, ver _plantillas)


func _clave_plantilla(item: Resource) -> String:
	if item == null:
		return ""
	var clase: String = "ArmorData" if item is ArmorData else \
		("BackpackData" if item is BackpackData else \
		("ToolData" if item is ToolData else "WeaponData"))
	return "%s|%s" % [clase, str(item.get("nombre"))]


# Indice nombre -> ruta de TODAS las plantillas. Se monta una vez desde el MANIFIESTO (funciona en el
# .exe; ver arriba) y se cachea. En el editor, ademas, se contrasta con un escaneo real para cazar
# plantillas nuevas sin apuntar.
func _plantillas() -> Dictionary:
	if not _indice_plantillas.is_empty():
		return _indice_plantillas
	_indice_plantillas = _indexar_rutas(_MANIFIESTO_PLANTILLAS)
	print("[equipo] indice de plantillas: %d" % _indice_plantillas.size())
	if OS.has_feature("editor"):
		_avisar_manifiesto_corto()
	return _indice_plantillas


# Construye el indice "clase|nombre" -> ruta cargando cada ruta de la lista. Los nombres repetidos se
# descartan (dos plantillas con el mismo nombre: no hay forma de adivinar cual). .tres o .res (al
# exportar "convertir texto a binario" cambia la extension).
func _indexar_rutas(rutas: Array) -> Dictionary:
	var out: Dictionary = {}
	var repetidas: Dictionary = {}
	for ruta in rutas:
		var res: Resource = load(ruta)
		if res == null:
			continue
		var clave: String = _clave_plantilla(res)
		if clave.ends_with("|"):
			continue   # sin nombre: no hay por donde atarla
		if out.has(clave):
			repetidas[clave] = true
			continue
		out[clave] = ruta
	for clave in repetidas:
		out.erase(clave)
	return out


# SOLO EDITOR: compara el manifiesto con un escaneo real de las carpetas y avisa de las plantillas
# que existen pero no estan en la lista (habria que apuntarlas, o en el .exe no viajarian).
func _avisar_manifiesto_corto() -> void:
	var faltan: Array = []
	for carpeta in _CARPETAS_PLANTILLAS:
		var dir := DirAccess.open(carpeta)
		if dir == null:
			continue
		for f in dir.get_files():
			if not (f.ends_with(".tres") or f.ends_with(".res")):
				continue
			var ruta: String = carpeta + "/" + f
			if not _MANIFIESTO_PLANTILLAS.has(ruta):
				faltan.append(ruta)
	if not faltan.is_empty():
		push_warning("[equipo] plantillas SIN apuntar en _MANIFIESTO_PLANTILLAS (no viajaran en el .exe): %s" % ", ".join(faltan))


# ¿Esa ruta apunta a una PLANTILLA de verdad? Tiene que ser un fichero propio del juego:
#   - bajo res:// (una pieza guardada en user:// es de una PARTIDA, no una plantilla);
#   - y SIN "::", que marca un SUB-RECURSO dentro de otro fichero.
# Esta comprobacion es el corazon del arreglo: una pieza equipada que viene de un save es un
# sub-recurso suyo, asi que Godot le pone resource_path = "user://saves/slot_N.tres::Resource_xxx".
# Dar eso por bueno mandaba por la red la ruta DEL GUARDADO: al otro lado no cargaba nada, el doble
# entraba sin arma y peleaba con los puños... sin un solo error por consola.
func _ruta_plantilla_valida(r: String) -> bool:
	return r != "" and r.begins_with("res://") and not r.contains("::")


# ============================================================
#  MANIFIESTOS de contenido escaneable (mismo problema y misma solucion que
#  _MANIFIESTO_PLANTILLAS, ver arriba): DirAccess NO enumera los recursos del .pck, asi que en el
#  .exe EXPORTADO cualquier lista construida escaneando una carpeta de res:// sale VACIA. Y aunque
#  enumerase, al exportar los .tres se convierten a binario y aparecen como .res + .tres.remap, con
#  lo que el filtro por extension fallaria igual. load() por ruta SI funciona en el .pck.
#
#  Lo sufrian tres herramientas de dev: el colocador de materiales de la arena (en el .exe no salia
#  NINGUNO), el panel de debug y dev_curva_drops. Y el colocador de ENEMIGOS ni siquiera escaneaba:
#  tenia 4 bichos escritos a mano de los 20 que hay.
#
#  Al añadir un material o un enemigo nuevo hay que apuntarlo aqui. En el EDITOR se contrasta con un
#  escaneo real y se avisa por consola si la lista se ha quedado corta.
# ------------------------------------------------------------
const _CARPETA_MATERIALES := "res://resources/materials"
const _MANIFIESTO_MATERIALES := [
	"res://resources/materials/aceite.tres", "res://resources/materials/acero.tres",
	"res://resources/materials/acero_espejo.tres", "res://resources/materials/acero_plegado.tres",
	"res://resources/materials/ajo.tres", "res://resources/materials/anguila_pozo.tres",
	"res://resources/materials/baba_abisal.tres",
	"res://resources/materials/baba_fuego.tres", "res://resources/materials/baba_profunda.tres",
	"res://resources/materials/baba_rey_slime.tres", "res://resources/materials/baba_slime.tres",
	"res://resources/materials/baba_venenosa.tres", "res://resources/materials/bagre_legamo.tres",
	"res://resources/materials/carbon_anillado.tres", "res://resources/materials/carbon_calcinada.tres",
	"res://resources/materials/carbon_duro.tres", "res://resources/materials/carbon_ferreo.tres",
	"res://resources/materials/carbon_latente.tres", "res://resources/materials/carbon_mineral.tres",
	"res://resources/materials/carbon_negro.tres", "res://resources/materials/carbon_petrificado.tres",
	"res://resources/materials/carbon_vegetal.tres", "res://resources/materials/carbon_veta.tres",
	"res://resources/materials/carne_bestia.tres", "res://resources/materials/carne_insecto.tres",
	"res://resources/materials/carne_jabali.tres", "res://resources/materials/carne_rata.tres",
	"res://resources/materials/cebolla.tres",
	"res://resources/materials/chapa_acero.tres",
	"res://resources/materials/chapa_acero_espejo.tres", "res://resources/materials/chapa_acero_plegado.tres",
	"res://resources/materials/chapa_cobre.tres", "res://resources/materials/chapa_cobre_profundo.tres",
	"res://resources/materials/chapa_cobre_veteado.tres", "res://resources/materials/chapa_hierro.tres",
	"res://resources/materials/chapa_hierro_negro.tres", "res://resources/materials/chapa_hierro_templado.tres",
	"res://resources/materials/cobre.tres", "res://resources/materials/cobre_profundo.tres",
	"res://resources/materials/cobre_veteado.tres", "res://resources/materials/correa_cuero.tres",
	"res://resources/materials/correa_reforzada.tres", "res://resources/materials/cuero_brunido.tres",
	"res://resources/materials/cuerda_cuero.tres", "res://resources/materials/cuerda_curada.tres",
	"res://resources/materials/cuerda_brunida.tres", "res://resources/materials/cuerda_reforzada.tres",
	"res://resources/materials/cuerda_endurecida.tres", "res://resources/materials/cuerda_placada.tres",
	"res://resources/materials/flecha_cobre.tres", "res://resources/materials/flecha_cobre_veteado.tres",
	"res://resources/materials/flecha_cobre_profundo.tres", "res://resources/materials/flecha_hierro.tres",
	"res://resources/materials/flecha_hierro_templado.tres", "res://resources/materials/flecha_hierro_negro.tres",
	"res://resources/materials/flecha_acero.tres", "res://resources/materials/flecha_acero_plegado.tres",
	"res://resources/materials/flecha_acero_espejo.tres", "res://resources/materials/virote_cobre.tres",
	"res://resources/materials/virote_cobre_veteado.tres", "res://resources/materials/virote_cobre_profundo.tres",
	"res://resources/materials/virote_hierro.tres", "res://resources/materials/virote_hierro_templado.tres",
	"res://resources/materials/virote_hierro_negro.tres", "res://resources/materials/virote_acero.tres",
	"res://resources/materials/virote_acero_plegado.tres", "res://resources/materials/virote_acero_espejo.tres",
	"res://resources/materials/cuero_curado.tres", "res://resources/materials/cuero_curtido.tres",
	"res://resources/materials/cuero_endurecido.tres", "res://resources/materials/cuero_placado.tres",
	"res://resources/materials/cuero_reforzado.tres", "res://resources/materials/cuero_simple.tres",
	"res://resources/materials/cuero_t3.tres", "res://resources/materials/curtido_brunido.tres",
	"res://resources/materials/curtido_curado.tres", "res://resources/materials/curtido_endurecido.tres",
	"res://resources/materials/curtido_placado.tres", "res://resources/materials/curtido_reforzado.tres",
	"res://resources/materials/espejo_abisal.tres",
	"res://resources/materials/esquirla_basalto.tres",
	"res://resources/materials/flor_de_sima.tres", "res://resources/materials/gobio_palido.tres",
	"res://resources/materials/hebillas_acero.tres",
	"res://resources/materials/hebillas_cobre.tres", "res://resources/materials/hebillas_hierro.tres",
	"res://resources/materials/hierba_palida.tres", "res://resources/materials/hierro.tres",
	"res://resources/materials/hierro_negro.tres", "res://resources/materials/hierro_templado.tres",
	"res://resources/materials/hongo_azufre.tres",
	"res://resources/materials/icor.tres", "res://resources/materials/lechuga.tres",
	"res://resources/materials/lingote_acero.tres",
	"res://resources/materials/lingote_acero_espejo.tres", "res://resources/materials/lingote_acero_plegado.tres",
	"res://resources/materials/lingote_cobre.tres", "res://resources/materials/lingote_cobre_profundo.tres",
	"res://resources/materials/lingote_cobre_veteado.tres", "res://resources/materials/lingote_hierro.tres",
	"res://resources/materials/lingote_hierro_negro.tres", "res://resources/materials/lingote_hierro_templado.tres",
	"res://resources/materials/liquen_abisal.tres", "res://resources/materials/lubina_mazmorra.tres",
	"res://resources/materials/madera_anillada.tres",
	"res://resources/materials/madera_calcinada.tres",
	"res://resources/materials/madera_comun.tres", "res://resources/materials/madera_de_veta.tres",
	"res://resources/materials/madera_dura.tres", "res://resources/materials/madera_ferrea.tres",
	"res://resources/materials/madera_latente.tres",
	"res://resources/materials/madera_negra.tres", "res://resources/materials/madera_petrificada.tres",
	"res://resources/materials/moho_simas.tres", "res://resources/materials/musgo_ciego.tres",
	"res://resources/materials/nucleo_aberracion.tres",
	"res://resources/materials/nucleo_arana.tres", "res://resources/materials/nucleo_bestia.tres",
	"res://resources/materials/nucleo_ciempies.tres", "res://resources/materials/nucleo_coloso.tres",
	"res://resources/materials/nucleo_escarabajo.tres", "res://resources/materials/nucleo_fuego.tres",
	"res://resources/materials/nucleo_gargola.tres", "res://resources/materials/nucleo_golem.tres",
	"res://resources/materials/nucleo_jabali.tres", "res://resources/materials/nucleo_minotauro.tres",
	"res://resources/materials/nucleo_rata.tres", "res://resources/materials/nucleo_rey_rata.tres",
	"res://resources/materials/nucleo_rey_slime.tres", "res://resources/materials/nucleo_slime.tres",
	"res://resources/materials/nucleo_slime_abisal.tres", "res://resources/materials/nucleo_trent.tres",
	"res://resources/materials/nucleo_venenoso.tres", "res://resources/materials/pan.tres",
	"res://resources/materials/patata.tres", "res://resources/materials/piedra_sal.tres",
	"res://resources/materials/pimiento.tres", "res://resources/materials/placa_antigua.tres",
	"res://resources/materials/puerro_gruta.tres", "res://resources/materials/queso.tres",
	"res://resources/materials/quitina.tres",
	# El bloque T2 rehecho: los cuatro bichos nuevos de los pisos 7-12 y sus nucleos, mas los tres
	# equivalentes que le dan destino a lo que antes solo se vendia.
	"res://resources/materials/cuero_acorazado.tres",
	"res://resources/materials/esporas_densas.tres",
	"res://resources/materials/humor_ciego.tres",
	"res://resources/materials/polvo_de_alas.tres",
	"res://resources/materials/quitina_segada.tres",
	"res://resources/materials/nucleo_acechador.tres",
	"res://resources/materials/nucleo_chillon.tres",
	"res://resources/materials/nucleo_miconido.tres",
	"res://resources/materials/nucleo_polilla.tres",
	"res://resources/materials/nucleo_profundo.tres",
	"res://resources/materials/nucleo_sanguijuela.tres",
	"res://resources/materials/nucleo_segadora.tres",
	"res://resources/materials/raiz_amarga.tres",
	"res://resources/materials/raiz_umbria.tres", "res://resources/materials/runa_arcilla.tres",
	# Las RUNAS de los mutantes (08/10/2026, fase 5): para el Taller de runas.
	"res://resources/materials/runa_slime.tres", "res://resources/materials/runa_venenosa.tres",
	"res://resources/materials/runa_fuego.tres", "res://resources/materials/runa_abisal.tres",
	"res://resources/materials/runa_profunda.tres", "res://resources/materials/runa_real.tres",
	"res://resources/materials/runa_rata.tres",
	"res://resources/materials/runa_rey_rata.tres",
	"res://resources/materials/runa_jabali.tres",
	"res://resources/materials/runa_trent.tres",
	"res://resources/materials/runa_escarabajo.tres",
	"res://resources/materials/runa_arana.tres",
	"res://resources/materials/runa_ciempies.tres",
	"res://resources/materials/runa_segadora.tres",
	"res://resources/materials/runa_miconido.tres",
	"res://resources/materials/runa_polilla.tres",
	"res://resources/materials/runa_aberracion.tres",   # (13/11) la del set Jaula de Faraday
	"res://resources/materials/runa_chupasimas.tres",   # (18/11) la del set Boca de las simas
	"res://resources/materials/runa_chillon.tres",   # (18/11) la del set Ecolocalizacion
	"res://resources/materials/runa_acechador.tres",   # (20/11) la del set Noche de luna
	"res://resources/materials/sanguinaria.tres", "res://resources/materials/seta_simas.tres",
	"res://resources/materials/tablon_anillada.tres",
	"res://resources/materials/tablon_calcinada.tres",
	# Las TELAS (08/10/2026, fase 2): se hilan en la peleteria. Faltaban aqui y no habrian salido en el .exe.
	"res://resources/materials/tela_hierba.tres", "res://resources/materials/tela_liquen.tres",
	"res://resources/materials/tela_moho.tres", "res://resources/materials/tela_raiz.tres",
	"res://resources/materials/tela_sanguina.tres", "res://resources/materials/tela_umbria.tres",
	"res://resources/materials/tablon_comun.tres", "res://resources/materials/tablon_de_veta.tres",
	"res://resources/materials/tablon_duro.tres", "res://resources/materials/tablon_ferrea.tres",
	"res://resources/materials/tablon_latente.tres",
	"res://resources/materials/tablon_negro.tres", "res://resources/materials/tablon_petrificada.tres",
	"res://resources/materials/tomate.tres", "res://resources/materials/tuberculo_palido.tres",
	"res://resources/materials/veneno_insecto.tres", "res://resources/materials/zanahoria.tres",
	"res://resources/materials/zarza_retorcida.tres",
	# LA FRUTA (22/09/2026): la vende el puesto de fruta del mercadillo (VendedoresPlan).
	"res://resources/materials/manzana.tres", "res://resources/materials/naranja.tres",
	"res://resources/materials/limon.tres", "res://resources/materials/uvas.tres",
]
const _CARPETA_ENEMIGOS := "res://scenes/actors/enemy"
const _MANIFIESTO_ENEMIGOS := [
	"res://scenes/actors/enemy/aberracion.tres", "res://scenes/actors/enemy/acechador.tres",
	"res://scenes/actors/enemy/arana.tres", "res://scenes/actors/enemy/bestia_acorazada.tres",
	"res://scenes/actors/enemy/ciempies.tres", "res://scenes/actors/enemy/coloso.tres",
	"res://scenes/actors/enemy/escarabajo.tres", "res://scenes/actors/enemy/gargola.tres",
	"res://scenes/actors/enemy/golem_arcilla.tres", "res://scenes/actors/enemy/guardian_rango.tres",
	"res://scenes/actors/enemy/jabali.tres", "res://scenes/actors/enemy/rata.tres",
	"res://scenes/actors/enemy/rey_rata.tres", "res://scenes/actors/enemy/rey_slime.tres",
	"res://scenes/actors/enemy/slime.tres", "res://scenes/actors/enemy/slime_abisal.tres",
	"res://scenes/actors/enemy/slime_fuego.tres", "res://scenes/actors/enemy/slime_profundo.tres",
	"res://scenes/actors/enemy/slime_veneno.tres", "res://scenes/actors/enemy/trent.tres",
	# Los seis de las simas (pisos 7-12; la Polilla de luto, 12/11).
	"res://scenes/actors/enemy/chillon.tres", "res://scenes/actors/enemy/chupasimas.tres",
	"res://scenes/actors/enemy/miconido.tres", "res://scenes/actors/enemy/polilla.tres",
	"res://scenes/actors/enemy/polilla_luto.tres", "res://scenes/actors/enemy/segadora.tres",
]


# Todas las rutas de MaterialData del juego. Las consumen material_spawner, debug_panel y
# dev_curva_drops, que antes hacian su propio DirAccess cada uno.
func rutas_materiales() -> Array:
	return _rutas_de(_CARPETA_MATERIALES, _MANIFIESTO_MATERIALES, "materiales")


# Todos los CONSUMIBLES del juego (pociones, grimorios, tochos, platos, cebos, piedras), para el panel
# de debug. Salen de las carpetas, como los materiales: antes el panel tenia seis pociones escritas a
# mano (_dev_consumables) y todo lo demas no se podia añadir para probar. La lista vieja queda de
# respaldo por si el listado saliera vacio.
func rutas_consumibles() -> Array:
	var out: Array = []
	for carpeta in ["res://resources/consumables", "res://resources/consumables/tochos"]:
		for f in ResourceLoader.list_directory(carpeta):
			if f.ends_with(".tres") or f.ends_with(".res"):
				out.append(carpeta + "/" + f)
	if out.is_empty():
		return Array(_dev_consumables)
	out.sort()
	return out


# Todas las rutas de EnemyData del juego (el spawner de la arena y dev_curva_drops).
func rutas_enemigos() -> Array:
	return _rutas_de(_CARPETA_ENEMIGOS, _MANIFIESTO_ENEMIGOS, "enemigos")


# EL MANIFIESTO MAS LO QUE HAYA EN LA CARPETA, y esa suma es el arreglo de un problema real: la lista
# se queda corta SOLA. Al meter los cinco bichos de las simas nadie la toco, asi que la arena de
# pruebas (la tecla T) no los colocaba -- y no fallaba, simplemente no estaban, que es la forma mas
# facil de no enterarte.
#
# En el EDITOR se escanea la carpeta de verdad y se usa TODO lo que aparezca: un bicho nuevo sale en
# la arena desde el minuto cero, sin tener que acordarse de apuntarlo. En el .EXE se devuelve el
# manifiesto tal cual, porque ahi no queda otra: DirAccess no enumera los recursos del .pck y un
# escaneo saldria VACIO (ver la cabecera de los manifiestos).
#
# El aviso por consola se queda: apuntar el bicho en la lista SIGUE siendo obligatorio para que
# viaje en el .exe. Lo que cambia es que olvidarlo ya no te rompe las pruebas en el editor, solo te
# canta que lo apuntes.
#
# Y AHORA TAMBIEN EN EL .EXE: ResourceLoader.list_directory (Godot 4.4+) SI enumera los recursos del
# .pck, con sus nombres de antes de exportar (sin el .remap). Con eso la carpeta manda en los dos
# sitios y un material nuevo sale en el menu de debug sin tocar la lista (lo pidio el jefe: probar
# sin editar codigo cada vez). El manifiesto se queda de RESPALDO, por si el listado saliera vacio.
func _rutas_de(carpeta: String, manifiesto: Array, que: String) -> Array:
	if OS.has_feature("editor"):
		_avisar_manifiesto_corto_de(carpeta, manifiesto, que)
	var nombres: PackedStringArray = ResourceLoader.list_directory(carpeta)
	if nombres.is_empty():
		return manifiesto
	var fuera: Array = []
	for f in nombres:
		if not (f.ends_with(".tres") or f.ends_with(".res")):
			continue
		var ruta: String = carpeta + "/" + f
		if not manifiesto.has(ruta):
			fuera.append(ruta)
	# Ordenadas, para que la arena no cambie de orden entre arranques segun como liste el disco.
	fuera.sort()
	return manifiesto + fuera if not fuera.is_empty() else manifiesto


# SOLO EDITOR: escanea la carpeta de verdad y canta lo que no este en la lista. Es el mismo servicio
# que _avisar_manifiesto_corto le hace a las plantillas, pero parametrizado.
func _avisar_manifiesto_corto_de(carpeta: String, manifiesto: Array, que: String) -> void:
	var dir := DirAccess.open(carpeta)
	if dir == null:
		return
	var faltan: Array = []
	for f in dir.get_files():
		if not (f.ends_with(".tres") or f.ends_with(".res")):
			continue
		var ruta: String = carpeta + "/" + f
		if not manifiesto.has(ruta):
			faltan.append(ruta)
	if not faltan.is_empty():
		push_warning("[dev] %s SIN apuntar en su manifiesto (no saldran en el .exe): %s" % [que, ", ".join(faltan)])


# La ruta de la plantilla de 'item' ("" si no hay forma de saberla). REPARA la meta si la encuentra.
# EL % DE MANA AL ACERTAR EL BASICO (WeaponData / WandData.mana_golpe_pct) DE LA FICHA BASE, no de la copia guardada
# en la partida (crear_item duplica el .tres): asi un numero nuevo en la ficha llega tambien a los bastones y varitas
# que ya tiene la gente.
func mana_golpe_pct_de(item: Resource) -> float:
	if item == null or not ("mana_golpe_pct" in item):
		return 0.0
	var ruta: String = ruta_base_de(item)
	if ruta != "" and ResourceLoader.exists(ruta):
		var base: Resource = load(ruta)
		if base != null and "mana_golpe_pct" in base:
			return float(base.mana_golpe_pct)
	return float(item.mana_golpe_pct)


func ruta_base_de(item: Resource) -> String:
	if item == null:
		return ""
	var m: Dictionary = meta_de(item)
	var ruta: String = str(m.get("ruta_base", ""))
	if _ruta_plantilla_valida(ruta):
		return ruta
	# Si la guardada NO es valida se ignora a proposito (y se sustituye abajo): una version anterior
	# llego a grabar aqui rutas "user://...::..." y hay que limpiarlas.
	# ¿No es una copia? Entonces su propia ruta vale (piezas asignadas directas del .tres).
	if _ruta_plantilla_valida(str(item.resource_path)):
		m["ruta_base"] = str(item.resource_path)
		return str(item.resource_path)
	ruta = str(_plantillas().get(_clave_plantilla(item), ""))
	if ruta != "":
		m["ruta_base"] = ruta   # reparada: se persiste en el proximo guardado
		print("[equipo] recuperada la plantilla de '%s' -> %s" % [str(item.get("nombre")), ruta])
	return ruta


# --- COFRE COMPARTIDO (multi): serializar una pieza para mandarla por red y reconstruirla ---
# No basta la ruta: la identidad de gameplay (tier/rareza/mejoras/durabilidad/capacidad) vive en
# item_meta por instancia. Se empaqueta todo. {} solo si NI SIQUIERA se puede averiguar de que
# plantilla salio la pieza (ver ruta_base_de, que ademas repara las viejas).
func serializar_equipo(item: Resource) -> Dictionary:
	if item == null:
		return {}
	var m: Dictionary = meta_de(item)
	var ruta: String = ruta_base_de(item)
	if ruta == "":
		return {}
	var clase: String = "armadura" if item is ArmorData else \
		("mochila" if item is BackpackData else ("herramienta" if item is ToolData else "arma"))
	var cap: int = int(item.get("capacidad")) if item is BackpackData else 0
	return {
		"ruta": ruta,
		"tier": int(m.get("tier", 1)),
		"rareza": int(m.get("rareza", 0)),
		"mejoras": (m.get("mejoras", {}) as Dictionary).duplicate(),
		"durabilidad": float(m.get("durabilidad", 1.0)),
		# Sub-tier del metal: hoy solo lo llevan las herramientas, el resto manda 0 y nadie lo lee.
		"banda": int(m.get("banda", 0)),
		# LAS RUNAS (08/10): set y sub-stats. Sin esto el doble de un compañero peleaba sin ellas.
		"runas": (m.get("runas", {}) as Dictionary).duplicate(true),
		"capacidad": cap,
		"clase": clase,
		"desc": item_display_name(item),
	}


# Reconstruye una pieza serializada, con su meta. null si la ruta ya no vale. 'registrar' (por
# defecto true) la mete en TU baul (cofre compartido); FALSE para el doble de otro humano en una
# pelea de red, que no es tuyo (ver crear_item y ficha_de_dict).
func deserializar_equipo(d: Dictionary, registrar: bool = true) -> Resource:
	# Ranura VACIA: serializar_equipo devuelve {} para lo que no existe (y para lo que no tiene
	# ruta_base), asi que aqui llegan diccionarios sin ruta de forma normal — no es un error. Sin
	# este corte, load("") escupe un "Resource file not found: res://" por cada ranura vacia de cada
	# ficha que viaja por la red, y en una pelea compartida eso son decenas de lineas rojas.
	var ruta: String = str(d.get("ruta", ""))
	if ruta == "":
		return null
	var base: Resource = load(ruta)
	if base == null:
		# Esto NO es normal: alguien mando una ruta que aqui no existe. Callarlo fue justo lo que
		# tapo que viajara la ruta del guardado del otro (ver _ruta_plantilla_valida).
		push_warning("[equipo] no se pudo reconstruir '%s': la ruta '%s' no carga" % [
			str(d.get("desc", "?")), ruta])
		return null
	var item: Resource = crear_item(base, int(d.get("tier", 1)), int(d.get("rareza", 0)),
		d.get("mejoras", {}), registrar, int(d.get("banda", 0)))
	if item == null:
		return null
	meta_de(item)["durabilidad"] = float(d.get("durabilidad", 1.0))
	if not (d.get("runas", {}) as Dictionary).is_empty():
		meta_de(item)["runas"] = (d["runas"] as Dictionary).duplicate(true)
	if item is BackpackData and int(d.get("capacidad", 0)) > 0:
		item.set("capacidad", int(d["capacidad"]))
	return item


# ============================================================
#  LA FICHA DE ESCAPARATE: como se manda a UNA PERSONA para DIBUJARLA
# ============================================================
# Aspecto (cara, color, ropa, pelo) + LO QUE LLEVA PUESTO, y nada mas. Es el tercer serializador de
# personaje del proyecto y tiene su motivo:
#   - ficha_a_dict (net.gd) manda el DOBLE que va a PELEAR: stats, hechizos, cooldowns, colas de
#     pocion... muchisimo mas de lo que hace falta para pintar un muñeco.
#   - jd_a_dict manda a una PERSONA a VIVIR en otro mundo: mas todavia.
#   - esto manda lo que se VE, y va a dos sitios donde antes no viajaba NADA de equipo: el roster de
#     un combate espejado (el aliado salia de cuadrado de color) y el saludo de red (el otro jugador
#     se veia siempre sin armadura, sin arma y sin escudo por el mapa).
#
# El equipo va por serializar_equipo, o sea IDENTIDAD (ruta de la plantilla + tier/rareza/mejoras) y
# no la copia del objeto: eso es lo que evita el problema de las listas congeladas, y ademas es lo
# que JugadorSprites necesita para elegir la paleta (familia, tier y numero de mejoras).
# Y de la FOTO, su huella ("imagen_huella", ver Net.fotos): el roster de una pelea viaja con cada alta.
const RANURAS_A_LA_VISTA := ["equipped_main", "equipped_off", "equipped_casco", "equipped_pecho",
	"equipped_manos", "equipped_pantalones", "equipped_botas"]


func pj_a_dict(pj: PersonajeData) -> Dictionary:
	if pj == null:
		return {}
	var d: Dictionary = pj.aspecto_completo()
	d.erase("imagen")
	d["imagen_huella"] = Net.fotos.huella_de_pj(pj)
	var eq: Dictionary = {}
	for r in RANURAS_A_LA_VISTA:
		var pieza: Resource = pj.get(r)
		if pieza == null:
			continue   # ranura vacia: no se manda un {} por cada hueco
		eq[r] = serializar_equipo(pieza)
	d["equipo"] = eq
	d["nombre"] = pj.nombre
	return d


# Lo contrario: una ficha SOLO PARA PINTAR. No es la persona -- no tiene stats, ni inventario, ni
# uid, ni dueño -- y no debe usarse para nada que no sea dibujarla.
#
# 'registrar = false' en el equipo NO es opcional: esto reconstruye piezas de OTRA persona en cada
# roster y en cada saludo, y registrarlas las metia en tu baul. Es el mismo cuidado que ficha_de_dict.
func pj_de_dict(d: Dictionary) -> PersonajeData:
	var pj := PersonajeData.new()
	if d.is_empty():
		return pj
	pj.nombre = String(d.get("nombre", ""))
	pj.aplicar_aspecto(d)
	Net.fotos.poner_en(pj, int(d.get("imagen_huella", 0)))   # ya, o en cuanto llegue
	var eq: Dictionary = d.get("equipo", {})
	for r in RANURAS_A_LA_VISTA:
		if not eq.has(r):
			continue
		var item: Resource = deserializar_equipo(eq[r], false)
		if item == null:
			continue
		pj.set(r, item)
		# Y su meta EQUIPADA apuntando al MISMO dict que la del objeto: el tier y las mejoras -- que
		# es de donde salen la paleta y el brillo de la pieza -- se leen por equip_meta[slot], no del
		# objeto. Misma invariante que ficha_de_dict y _realinear_equip_meta.
		pj.equip_meta[r.replace("equipped_", "")] = meta_de(item)
	return pj


# Saca una pieza de MI baul (owned_*) y olvida su meta. La usa el cofre al depositar. false si la
# lleva alguien puesta (no se deposita equipo en uso).
func sacar_de_baul(item: Resource) -> bool:
	# item_equipado y NO quien_lleva: la MOCHILA es del GRUPO (mochila_equipo), no de un equipped_*,
	# asi que quien_lleva devuelve null para ella y la mochila que llevabas puesta se podia meter en
	# el cofre del hogar (via Net.hogar.meter_en_cofre, que pasa por aqui) sin quitartela.
	if item == null or item_equipado(item):
		return false
	# OJO: Array.erase() devuelve void en GDScript; se comprueba la pertenencia ANTES.
	var fuera := false
	if item is ArmorData:
		fuera = owned_armor.has(item)
		owned_armor.erase(item)
	elif item is BackpackData:
		fuera = owned_mochilas.has(item)
		owned_mochilas.erase(item)
	elif item is ToolData:
		fuera = owned_tools.has(item)
		owned_tools.erase(item)
	else:
		fuera = owned_weapons.has(item)
		owned_weapons.erase(item)
	if fuera:
		item_meta.erase(item)
	return fuera


# Nombre para mostrar: "Espada corta +3  ·  T2 Epico". Como ahora puedes tener
# varias copias de la misma plantilla, el nombre a secas ya no las distingue.
func item_plus(item: Resource) -> String:
	if item == null:
		return ""
	var n: int = Upgrades.total_mejoras(meta_de(item)["mejoras"])
	return "" if n == 0 else " +%d" % n

func item_display_name(item: Resource) -> String:
	if item == null:
		return "(nada)"
	# Lo de bolsa (cristal, material, consumible) no tiene mejoras, tier de pieza ni rareza: su nombre
	# de siempre. Antes un cristal en el suelo decia "Recoger Resource(MaterialItem)::nombre · T1 Comun".
	if item is Cristal or item is MaterialItem or item is ConsumableData:
		return _nombre_item(item)
	var m: Dictionary = meta_de(item)
	var n: int = Upgrades.total_mejoras(m["mejoras"])
	var txt: String = str(item.get("nombre"))
	if n > 0:
		txt += " +%d" % n
	return "%s  ·  T%d %s" % [txt, int(m["tier"]), Upgrades.rareza_nombre(int(m["rareza"]))]

# El COLOR de la rareza de una pieza, y lo alto que esta en la escala (para el brillo de los
# destellos). Van aqui porque quien sabe la rareza de un item es meta_de, y los piden los SEIS menus
# donde aparece una pieza: sin esto, cada uno repetiria int(Game.meta_de(item)["rareza"]) a mano.
func color_rareza_de(item: Resource) -> Color:
	return Upgrades.rareza_color(int(meta_de(item)["rareza"]))

func intensidad_rareza_de(item: Resource) -> float:
	return Upgrades.rareza_intensidad(int(meta_de(item)["rareza"]))

# Piezas del baul que encajan en un slot concreto ("casco", "pecho", ...).
func owned_armor_de_slot(slot: String) -> Array:
	var idx: int = ARMOR_SLOT_ORDEN.find(slot)
	var res: Array = []
	for p in owned_armor:
		if int(p.slot) == idx:
			res.append(p)
	return res

# Orden de ArmorData.Slot (CASCO, PECHO, MANOS, PANTALONES, BOTAS).
const ARMOR_SLOT_ORDEN := ["casco", "pecho", "manos", "pantalones", "botas"]


# HOGAR: guarda en el baul los MATERIALES de la bolsa. Los CRISTALES no: esos hay que
# venderlos en la tienda si o si. Devuelve cuantos materiales guardo.
func guardar_materiales_en_hogar() -> int:
	# MULTIJUGADOR: mover al baul compartido exige tener el candado del taller (la UI lo coge
	# antes). Sin el, se bloquea para no desincronizar el baul del host.
	if not Net.hogar.tengo_taller():
		return 0
	var n: int = bolsa.total()
	if n == 0:
		return 0
	for m in bolsa.montones():
		baul.anadir(m)   # con su n
	bolsa.vaciar()
	print("[hogar] Guardas %d materiales. Total en casa: %d" % [n, baul.total()])
	return n


# HOGAR, EL CAMINO DE VUELTA: saca materiales del baul y los mete en la bolsa. Hasta ahora esto no
# existia — del almacen solo se salia VENDIENDO (_sacar_del_hogar) o crafteando —, y hace falta para
# poder llevarte tus materiales a un mundo compartido: al entrar en el mundo de otro solo viaja la
# BOLSA, asi que lo que tengas guardado en casa hay que recogerlo antes.
#
# 'todo' = true se lo lleva ENTERO aunque te sobrecargue, que es justo lo que se quiere para mudarse:
# la sobrecarga en este juego no es un muro, solo enciende el aviso y te frena gradualmente (ver
# esta_sobrecargado y el multiplicador de velocidad). Cortar por capacidad haria imposible vaciar un
# baul grande. Con 'todo' = false se coge solo lo que no te ralentice, que es lo normal del dia a dia.
#
# OJO con el tope del modo prudente: NO es la capacidad, es overload_threshold (hoy el 90%). Empiezas
# a ir lento AHI, no al llenarla del todo, asi que llenar hasta el 100% dejaba al jugador
# arrastrandose con el boton que precisamente sirve para no ir lento. Se lee de la variable, asi que
# mover el umbral mueve tambien este tope solo: no hay ningun 0.8 escrito a mano por ahi.
#
# Devuelve cuantos se recogieron.
func recoger_materiales_del_hogar(todo: bool = true) -> int:
	# El mismo candado que para depositar: en multi el baul es del host y no se toca sin el taller.
	if not Net.hogar.tengo_taller():
		return 0
	if baul.esta_vacio():
		return 0
	var cogidos: int = 0
	if todo:
		for m in baul.montones():
			bolsa.anadir(m)   # con su n
		cogidos = baul.total()
		baul.vaciar()
	else:
		# Solo hasta el umbral de sobrecarga, monton a monton: de cada uno, los que quepan.
		var libre: float = (capacidad_carga() * overload_threshold) - peso_actual()
		for e in baul.montones().duplicate():
			var w: float = e.peso()
			var caben: int = int(e.n) if w <= 0.0 else mini(int(e.n), int(floor(libre / w)))
			if caben <= 0:
				continue   # este no cabe, pero puede que uno mas ligero de mas adelante si
			bolsa.anadir(e, caben)
			baul.quitar(e, caben)
			libre -= w * caben
			cogidos += caben
	print("[hogar] Recoges %d materiales%s. Quedan en casa: %d. Carga: %.1f/%.1f%s" % [
		cogidos, " (todo)" if todo else " (hasta el umbral de sobrecarga)",
		baul.total(), peso_actual(), capacidad_carga(),
		"  SOBRECARGADO" if esta_sobrecargado() else ""])
	return cogidos


# HOGAR, DE MONTON EN MONTON: mueve los materiales IGUALES a 'modelo' (mismo material, calidad y talla,
# que es lo que apila la rejilla) de la bolsa a casa (a_casa = true) o al reves. 'cuantos' < 0 = todo
# el monton. Como llevarse el monton lo decides tu mirando la rejilla, al sacar NO se corta por peso
# (igual que recoger 'todo'): la sobrecarga solo frena. Mismo candado del taller que las de arriba.
# Devuelve cuantos se movieron.
func mover_monton_material(modelo: MaterialItem, a_casa: bool, cuantos: int = -1) -> int:
	if modelo == null or not Net.hogar.tengo_taller():
		return 0
	var movidos: int = 0
	var origen: Monton = bolsa if a_casa else baul
	var destino: Monton = baul if a_casa else bolsa
	var hay: int = origen.cantidad_de(modelo)
	movidos = origen.quitar(modelo, hay if cuantos < 0 else mini(hay, cuantos))
	destino.anadir(modelo, movidos)
	return movidos


# La clave con la que se APILAN los materiales en una rejilla. El TAMAÑO entra: dos peces de la misma
# especie con tallas distintas no son el mismo objeto (ver inventory_menu._clave_item, que es la misma
# cuenta y tiene que seguir siendolo).
func clave_monton(m: MaterialItem) -> String:
	return Monton.clave_de(m)   # la misma que el baul contado (talla a 0,1 cm): rejilla, venta y baul cuentan igual


# ============================================================
#  TIENDA: dinero, venta (bolsa/hogar/equipo), recompra, compra y PACK INICIAL
#  Toda la math vive aqui; shop_menu.gd solo pinta.
# ============================================================

func puede_pagar(precio: int) -> bool:
	return money >= precio

func ingresar(n: int) -> void:
	money += maxi(0, n)

# Cobra `precio` (false y no cobra nada si no llegas).
func gastar(precio: int) -> bool:
	if precio < 0 or not puede_pagar(precio):
		return false
	money -= precio
	return true

# Precio de COMPRA de una plantilla (arma/escudo/varita/armadura/poción/grimorio) a T1/Comun.
func precio_compra(base: Resource) -> int:
	if base == null:
		return 0
	return maxi(0, int(base.get("valor_base")))

# Recargo del mostrador T2 (el que se abre al matar al Rey Slime): todo cuesta esto por su precio
# T1. Sale de la capacidad adquisitiva de los pisos 7-12 (cristales de categoria 8-9 = 256-324
# frente a los 100-144 de la zona T1) y encaja con la escala que ya usan las pociones (la "media"
# vale 3.8x la "menor").
#
# OJO: es una constante APARTE de TIER_GROWTH (2.2) A PROPOSITO, aunque las dos hablen de "T2".
# TIER_GROWTH es cuanto SUBE LA POTENCIA por tier; esto es cuanto COBRA EL TENDERO. Estan
# desacopladas para que el equipo T2 de tienda cueste (x3.3) mas de lo que rinde (x2.2): la tienda
# es la via comoda y cara, la forja sigue siendo la barata. No las unifiques.
const T2_PRECIO_MULT := 3.3

# El mostrador T2 lo abre el REY SLIME (piso 6): hasta que no cae, ni se enseña. El hito ya vive en
# `bosses_derrotados`, que se guarda y se carga con la partida, asi que esto NO necesita ningun flag
# nuevo en SaveData: preguntarlo aqui es suficiente y no se puede desincronizar.
const PISO_TIENDA_T2 := 6

func tienda_t2_abierta() -> bool:
	# MULTIJUGADOR: el surtido de partida lo manda el mundo del HOST (flag del handshake), PERO
	# desde el hito 5.3 el jefe puede caer EN SESION y entonces se abre para todos (decision del
	# usuario: el atajo y la tienda son de todos; lo que NO se comparte es el credito de nivel, que
	# va por personaje en guardianes_vencidos). Net.jefes._boss_caido apunta el hito en cada maquina, asi
	# que basta con mirar tambien el progreso propio.
	if Net.activo and not Net.es_host:
		return Net.tienda_t2_host or boss_derrotado(PISO_TIENDA_T2)
	return boss_derrotado(PISO_TIENDA_T2)

# Precio de compra de una plantilla al TIER en el que la vende ese mostrador.
func precio_compra_tier(base: Resource, tier: int) -> int:
	var p: int = precio_compra(base)
	if tier <= 1:
		return p
	return maxi(0, int(round(float(p) * T2_PRECIO_MULT)))

# Lo que el tendero PAGA por tu equipo usado: una fraccion del precio de tienda. Ese mismo
# importe es el que costara RECOMPRARLO (no hay margen: el tendero te lo guarda, no te lo
# revende con recargo).
const REVENTA_EQUIPO := 0.4

func precio_venta_equipo(item: Resource) -> int:
	if item == null:
		return 0
	# El tier y las mejoras suben el valor: no es lo mismo una daga recien comprada que una
	# daga T3 +4. La rareza no toca aqui (solo abre huecos de mejora, ya contados en `n`).
	var m: Dictionary = meta_de(item)
	var mult: float = tier_mult(int(m["tier"])) * (1.0 + 0.25 * float(Upgrades.total_mejoras(m["mejoras"])))
	return maxi(1, int(round(precio_compra(item) * mult * REVENTA_EQUIPO)))

# Precio de venta de un item de bolsa/hogar (cristal o material). Es su valor_estimado tal
# cual: lo que el inventario ya te enseña es lo que te pagan, sin sorpresas.
func precio_venta_item(item: Resource) -> int:
	if item == null:
		return 0
	return maxi(0, int(item.call("valor_estimado")))


# --- VENDER cristales/materiales ---
# Vende `cantidad` unidades equivalentes a `modelo`, sacandolas de la BOLSA o del baul del
# HOGAR (desde_hogar). Devuelve lo cobrado.
func vender_item(modelo: Resource, cantidad: int, desde_hogar: bool = false) -> int:
	if modelo == null or cantidad <= 0:
		return 0
	# MULTIJUGADOR: vender del baul compartido exige tener el candado del taller (si no, se
	# operaria sobre un mirror desfasado). Vender de la BOLSA (personal) va siempre.
	if desde_hogar and not Net.hogar.tengo_taller():
		return 0
	var total: int = 0
	var vendidos: int = 0
	while vendidos < cantidad:
		var item: Resource = _sacar_del_hogar(modelo) if desde_hogar else _sacar_de_bolsa(modelo)
		if item == null:
			break
		total += precio_venta_item(item)
		vendidos += 1
	if vendidos > 0:
		ingresar(total)
		print("[tienda] Vendes %d x %s por %d. Dinero: %d" % [
			vendidos, _nombre_item(modelo), total, money])
	return total

# Saca del baul del hogar UNA unidad equivalente al modelo (gemelo de _sacar_de_bolsa).
func _sacar_del_hogar(modelo: Resource) -> Resource:
	if not (modelo is MaterialItem):
		return null
	return baul.sacar_uno(modelo)

# Dos unidades de material son la MISMA a efectos de vender/soltar: misma especie, calidad y TALLA. La
# talla faltaba: los menus agrupan los peces por talla (valen distinto, ver MaterialItem.valor_estimado)
# pero aqui se sacaba cualquiera de la especie, asi que vendiendo el monton de 12 cm podia irse el trofeo
# de 30 y cobrar otra cosa de lo anunciado. roundi, igual que la clave de los montones.
func _mismo_material(a: MaterialItem, b: MaterialItem) -> bool:
	return Monton.clave_de(a) == Monton.clave_de(b)

# Lo que te pagan por una poción/grimorio: la misma fraccion que por el equipo. No van al
# mostrador de recompra (son apilables y el tendero los vende de serie: si te arrepientes,
# vuelves a comprarlos en la pestaña Tienda).
func precio_venta_consumible(c: ConsumableData) -> int:
	if c == null:
		return 0
	return maxi(1, int(round(precio_compra(c) * REVENTA_EQUIPO)))

# Vende n unidades de una poción/grimorio del inventario. Devuelve lo cobrado.
func vender_consumible(c: ConsumableData, n: int) -> int:
	if c == null or n <= 0:
		return 0
	var vendidos: int = 0
	while vendidos < n and gastar_consumible(c):
		vendidos += 1
	if vendidos <= 0:
		return 0
	var total: int = precio_venta_consumible(c) * vendidos
	ingresar(total)
	print("[tienda] Vendes %d x %s por %d. Dinero: %d" % [vendidos, c.nombre, total, money])
	return total


# Vacia la bolsa de cristales de un clic (lo que hacia la tienda vieja).
func vender_todos_cristales() -> int:
	if cristales.esta_vacio():
		return 0
	var total: int = 0
	for c in cristales.montones():
		for k in int(c.n):
			total += precio_venta_item(c)   # una a una: cada cristal tira su precio
	var n: int = cristales.total()
	cristales.vaciar()
	ingresar(total)
	print("[tienda] Vendes %d cristales por %d. Dinero: %d" % [n, total, money])
	return total


# --- VENDER equipo, con derecho a RECOMPRA ---
# Historial de lo que le has vendido al tendero: {item, precio}, el mas reciente al final.
# Es de SESION (no se guarda): el tendero no te guarda el trasto entre partidas. Al pasarse
# de RECOMPRA_MAX, lo mas viejo se pierde de verdad.
const RECOMPRA_MAX := 7
var recompra: Array = []

func vender_equipo(item: Resource) -> int:
	if item == null:
		return 0
	# item_equipado es EL predicado bueno: mira a la plantilla ENTERA (no solo al lider) y conoce la
	# mochila. Aqui habia una comprobacion propia -- equipped_main/off + los slots de armadura del
	# lider -- que no sabia de mochilas, asi que se podia vender la que llevabas puesta, y tampoco
	# veia lo que llevaba encima un compañero. Es el mismo predicado que usa puede_fundir.
	if item_equipado(item):
		print("[tienda] No vendes lo que lleva puesto alguien del grupo: quitaselo antes.")
		return 0
	var precio: int = precio_venta_equipo(item)
	# Cada array esta TIPADO, asi que erase() con el objeto equivocado revienta: cada clase al suyo.
	# La mochila vive en owned_mochilas, y por no tener rama aqui no se podia vender.
	if item is ArmorData:
		owned_armor.erase(item)
	elif item is BackpackData:
		owned_mochilas.erase(item)
	elif item is ToolData:
		owned_tools.erase(item)
	else:
		owned_weapons.erase(item)
	recompra.append({"item": item, "precio": precio})
	while recompra.size() > RECOMPRA_MAX:
		recompra.pop_front()
	ingresar(precio)
	print("[tienda] Vendes %s por %d. Dinero: %d" % [item_display_name(item), precio, money])
	return precio

# Recompra la entrada `idx` del historial por lo mismo que te pagaron. El objeto vuelve TAL
# CUAL (misma instancia, misma item_meta): sigue siendo tu espada +3, no una copia nueva.
func recomprar(idx: int) -> bool:
	if idx < 0 or idx >= recompra.size():
		return false
	var e: Dictionary = recompra[idx]
	if not gastar(int(e["precio"])):
		return false
	var item: Resource = e["item"]
	if item is ArmorData:
		add_owned_armor(item as ArmorData)
	elif item is BackpackData:
		if not owned_mochilas.has(item):
			owned_mochilas.append(item)
	elif item is ToolData:
		if not owned_tools.has(item):
			owned_tools.append(item as ToolData)
	else:
		add_owned_weapon(item)
	recompra.remove_at(idx)
	print("[tienda] Recompras %s por %d. Dinero: %d" % [
		item_display_name(item), int(e["precio"]), money])
	return true


# --- COMPRAR ---
# Compra una pieza de equipo en el mostrador de un TIER concreto (el de siempre vende a T1; el que
# abre el Rey Slime, a T2). Sale con identidad propia, sin mejoras y siempre COMUN: la rareza no se
# compra, sale de la forja.
func comprar_equipo_tier(base: Resource, tier: int) -> Resource:
	var precio: int = precio_compra_tier(base, tier)
	if not gastar(precio):
		return null
	var item: Resource = crear_item(base, tier, Upgrades.Rareza.COMUN, {})
	print("[tienda] Compras %s por %d. Dinero: %d" % [item_display_name(item), precio, money])
	return item

func comprar_consumible(base: ConsumableData, n: int = 1) -> bool:
	if base == null or n <= 0:
		return false
	var precio: int = precio_compra(base) * n
	if not gastar(precio):
		return false
	add_consumable(base, n)
	print("[tienda] Compras %d x %s por %d. Dinero: %d" % [n, base.nombre, precio, money])
	return true


# --- COMPRAR COMIDA (la despensa del tendero) ---
# Lo que se compra en la seccion de Comida NO es un consumible: es un MATERIAL de bolsa, igual que
# la carne o el pescado, porque su destino es una RECETA. Por eso hace falta esta funcion y no vale
# comprar_consumible: hay que fabricar unidades de verdad (MaterialItem), no sumar a un contador.
#
# El MARGEN es lo que impide el lavado: al revenderlo el tendero paga valor_estimado, que a calidad
# normal es el valor_base pelado. Sin margen, comprar y vender saldria gratis y la tienda seria un
# armario infinito. Con el, cada viaje de ida y vuelta te cuesta la mitad.
const COMIDA_MARGEN := 2.0

func precio_comida(base: MaterialData) -> int:
	if base == null:
		return 0
	return maxi(1, int(round(float(base.valor_base) * COMIDA_MARGEN)))


func comprar_material(base: MaterialData, n: int = 1) -> bool:
	if base == null or n <= 0:
		return false
	var precio: int = precio_comida(base) * n
	if not gastar(precio):
		return false
	# NO se mira la sobrecarga a proposito: recolectar tampoco la mira. Pasarte de peso te FRENA
	# (esta_sobrecargado), no te impide coger cosas.
	guardar_material(MaterialItem.crear(base, MaterialItem.Calidad.NORMAL))   # una, por el embudo (carbon aparte)
	if n > 1:
		(carbonera if int(base.tipo) == MaterialData.Tipo.COMBUSTIBLE else bolsa).anadir_de(
			base, MaterialItem.Calidad.NORMAL, n - 1)
	descubrir(base)
	print("[tienda] Compras %d x %s por %d. Dinero: %d" % [n, base.nombre, precio, money])
	return true


# Precio de UNA unidad de lo que hay en un mostrador de un TIER. Al EQUIPO le pone el recargo del tier
# (el tier no vive en el .tres); a las pociones NO, porque las T2 ya son recursos aparte con su propio
# valor_base y multiplicarlas otra vez las cobraria dos veces. La comida lleva su margen y no escala.
func precio_mostrador(base: Resource, tier: int) -> int:
	if base is ConsumableData:
		return precio_compra(base)
	if base is MaterialData:
		return precio_comida(base as MaterialData)
	return precio_compra_tier(base, tier)


# LA CESTA DE LA COMPRA: [{base, tier, n}]. O se compra ENTERA o nada: si al tendero le pagas la mitad
# de la cesta y te quedas sin dinero a medias, no sabes que te has llevado. Devuelve lo cobrado (0 = no
# llegaba o no habia nada).
func comprar_lote(entradas: Array) -> int:
	var total: int = 0
	for e in entradas:
		total += precio_mostrador(e["base"], int(e["tier"])) * maxi(0, int(e["n"]))
	if total <= 0 or not puede_pagar(total):
		return 0
	var antes: int = money
	for e in entradas:
		var base: Resource = e["base"]
		var n: int = maxi(0, int(e["n"]))
		if base is ConsumableData:
			comprar_consumible(base as ConsumableData, n)
		elif base is MaterialData:
			comprar_material(base as MaterialData, n)
		else:
			for _i in range(n):
				comprar_equipo_tier(base, int(e["tier"]))
	return antes - money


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
		add_consumable(pocion as ConsumableData, PACK_POCIONES_N)
	# El farolillo pasa por crear_item como cualquier pieza forjada: asi tiene su entrada en
	# item_meta (T1, Comun, banda 0) y radio_lampara puede leerla. Sin meta seria "no forjada" y
	# no alumbraria mas que el suelo duro.
	var base_lampara: Resource = load(PACK_LAMPARA)
	if base_lampara != null:
		var farol: Resource = crear_item(base_lampara, 1, Upgrades.Rareza.COMUN, {})
		equipar_herramienta(farol as ToolData)
	var brasa: Resource = load(PACK_CARBON)
	if brasa != null:
		for i in PACK_CARBON_N:
			guardar_material(MaterialItem.crear(brasa as MaterialData,
				MaterialItem.Calidad.NORMAL))
	pack_inicial_reclamado = true
	print("[tienda] Reclamas el pack inicial: %s + %d pociones + farolillo y %d carbones." % [
		item_display_name(arma), PACK_POCIONES_N, PACK_CARBON_N])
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
	equipar_herramienta(farol as ToolData)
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

# Lo que sube cada contador por cada cosa que haces. Los tres primeros van por VECES (1 por
# esquiva/hechizo/frase); el de la autorregeneracion va por DAÑO, asi que su umbral esta en otra
# escala. PROVISIONAL -> Excel. Combat.gd llama a estos, no toca los campos a pelo.
const ESQUIVA_POR_ESQUIVAR := 1.0
const HECHIZO_POR_LANZAR := 1.0
const RECITADO_POR_FRASE := 1.0

# Todas llevan `pj`: los contadores son DEL PERSONAJE, asi que tienen que apuntarse a quien hizo la
# accion. Sin el parametro caian siempre en el lider por las propiedades de arriba, y eso ya dejaba
# cosas imposibles a la vista -- en el playtest habia un personaje con 44.435 de daño infligido y 0
# de excelia, porque el daño lo repartia otro y el contador se lo llevaba el que iba en cabeza.
#
# Y SI EL 'pj' LLEGA NULL, NO SE CUENTA. Antes caia en lider() en silencio, que es la peor de las
# tres salidas posibles: no es "un dato de menos", es un dato FALSO apuntado a otra persona. De ahi
# salio el tanque con hechizos_exp = 140 sin haber llevado un conjuro en su vida (iba en cabeza
# mientras el mago del grupo lanzaba). Hoy NINGUNA llamada se apoya en el valor por defecto —las 12
# pasan su personaje—, asi que un null aqui es siempre un bug de quien llama, y el aviso lo dice.
func _pj_contador(pj: PersonajeData, que: String) -> PersonajeData:
	if pj != null:
		return pj
	push_warning("[contador] '%s' sin personaje: NO se cuenta a nadie" % que)
	print("[contador] AVISO: '%s' ha llegado sin personaje. No se apunta (antes se lo quedaba %s)."
		% [que, lider().nombre])
	return null

func contar_esquiva(pj: PersonajeData = null) -> void:
	var p: PersonajeData = _pj_contador(pj, "esquiva")
	if p == null:
		return
	p.esquivas_exp += ESQUIVA_POR_ESQUIVAR

func contar_hechizo(pj: PersonajeData = null) -> void:
	var p: PersonajeData = _pj_contador(pj, "hechizo")
	if p == null:
		return
	p.hechizos_exp += HECHIZO_POR_LANZAR

func contar_frase_recitada(pj: PersonajeData = null) -> void:
	var p: PersonajeData = _pj_contador(pj, "frase recitada")
	if p == null:
		return
	p.recitado_exp += RECITADO_POR_FRASE

func contar_dano_recibido(dmg: float, pj: PersonajeData = null) -> void:
	var p: PersonajeData = _pj_contador(pj, "daño recibido")
	if p == null:
		return
	p.dano_recibido_exp += maxf(0.0, dmg)

func contar_dano_infligido(dmg: float, pj: PersonajeData = null) -> void:
	var p: PersonajeData = _pj_contador(pj, "daño infligido")
	if p == null:
		return
	p.dano_infligido_exp += maxf(0.0, dmg)

# AUTORREGENERACION: lo que te has comido tu y no tu vida, pero SOLO cuando has levantado la guardia.
#   'bruto'    = el golpe SIN defensa, armadura ni bloqueo (result.dmg_sin_mitigar)
#   'aplicado' = el que de verdad te entro
# La diferencia es lo que has parado. Quien llama decide si estabas defendiendo: AQUI NO SE COMPRUEBA
# (el Combatant no sabe si su dueño pulso Defender; eso vive en combat.gd, ver _defendiendo/en_guardia).
#
# Los dos brutos tienen que venir con los MISMOS multiplicadores que el aplicado —dano_mult, escala y
# sobre todo dummy_dmg_out_mult—, o el Saco de entrenamiento (que pega 0) regala bloqueo infinito.
#
# El camino de los ENCARGOS pasa el bloqueo ya calculado como 'bruto' con 'aplicado' a 0: alli no hay
# golpes, solo un total estimado por pelea (ver Encargos.DANO_BLOQUEADO_POR_PELEA).
func contar_dano_bloqueado(bruto: float, aplicado: float, pj: PersonajeData = null) -> void:
	var p: PersonajeData = _pj_contador(pj, "daño bloqueado")
	if p == null:
		return
	p.dano_bloqueado_exp += maxf(0.0, bruto - aplicado)
# Interruptores (los pondra a true el sistema de habilidades de desarrollo cuando exista).
# Con esto en false, el oficio solo ACUMULA.
var habilidad_peleteria: bool = false
var habilidad_herreria: bool = false
var habilidad_mezcla: bool = false   # Mezcla (boticaria): sube la prob. de doble poción. Ver mezcla_activa().

# FACTOR de rango del oficio (0..1): 0 si no lo tienes, 0.2 en rango I, 1.0 en rango S. Es lo que
# escala el bonus (ver Forge.bonus_herreria y cía, que ahora hacen MAX × factor).
# PELETERIA la pone EL ARTESANO que esté al mando en la peletería, no el líder: ver artesano().
func peleteria_activa() -> float:
	return factor_desarrollo("peleteria", artesano("peleteria"))

# HERRERIA y CARPINTERIA: UN factor que vale para refinar (subir la calidad) y para forjar (empujar la
# rareza). Los pone el artesano de su taller. Ver refinar() y forjar_tanda.
func herreria_activa() -> float:
	return factor_desarrollo("herreria", artesano("herreria"))

func carpinteria_activa() -> float:
	return factor_desarrollo("carpinteria", artesano("carpinteria"))

# Cocina: el oficio del COCINERO. Hermano de Mezcla, y por los mismos dos efectos (racion doble y
# platos mas potentes). Va aparte a proposito: hasta el 05/08 cocinar sumaba a mezcla_exp, o sea que
# hacer platos te desbloqueaba el desarrollo de la Boticaria.
# La pone EL ARTESANO de la cocina, tambien al COMER (comer_plato): "el cocinero de la casa" es quien
# hace que lo que se come alimente mas, no el que se lo come (decision del usuario, 16/09).
func cocina_activa() -> float:
	return factor_desarrollo("cocina", artesano("cocina"))

# El oficio de taller que empuja ESTA receta: Cocina si es un plato, Mezcla si es una poción. Es el
# hermano de _oficio_forja_activo (Carpinteria en armas magicas, Herreria en el resto), y existe por
# lo mismo: un solo craftear_con sirve para la boticaria y para el cocinero.
func _oficio_taller_activo(receta: RecipeData) -> float:
	return cocina_activa() if _es_receta_cocina(receta) else mezcla_activa()

func _es_receta_cocina(receta: RecipeData) -> bool:
	return receta != null and recetas_cocina().has(receta)

# La pone EL ARTESANO de la boticaria (ver artesano()).
func mezcla_activa() -> float:
	return factor_desarrollo("mezcla", artesano("mezcla"))

# Cada metal, su cadena: el TIER se conserva de la veta a la hebilla.
#   mineral -> lingote -> chapa (armaduras) / hebillas (mochilas)
#
# Cada TIER tiene ahora tres SUB-TIERS, y el sub-tier dice hasta que +N puedes llevar la pieza
# (via mejora_min/mejora_max del MaterialData; ver Game._material_de). Ya no vale con el tier para
# encontrar la fila: hacen falta los dos ejes. La lista sigue siendo plana a proposito — quien
# busca, busca por (tier, banda), no por posicion.
#   T1 cobre:  en bruto (+0..3) · veteado (+3..9) · profundo (+9..15)
#   T2 hierro: en bruto (+0..3) · templado (+3..9) · negro (+9..15)
#   T3 acero:  SIN sub-tiers todavia (sin banda = sirve para cualquier nivel).
const _FORJA_METALES: Array = [
	["res://resources/materials/cobre.tres",
		"res://resources/materials/lingote_cobre.tres",
		"res://resources/materials/chapa_cobre.tres",
		"res://resources/materials/hebillas_cobre.tres"],                    # T1 base
	["res://resources/materials/cobre_veteado.tres",
		"res://resources/materials/lingote_cobre_veteado.tres",
		"res://resources/materials/chapa_cobre_veteado.tres",
		"res://resources/materials/hebillas_cobre.tres"],            # T1 +1
	["res://resources/materials/cobre_profundo.tres",
		"res://resources/materials/lingote_cobre_profundo.tres",
		"res://resources/materials/chapa_cobre_profundo.tres",
		"res://resources/materials/hebillas_cobre.tres"],           # T1 +2
	["res://resources/materials/hierro.tres",
		"res://resources/materials/lingote_hierro.tres",
		"res://resources/materials/chapa_hierro.tres",
		"res://resources/materials/hebillas_hierro.tres"],                   # T2 base
	["res://resources/materials/hierro_templado.tres",
		"res://resources/materials/lingote_hierro_templado.tres",
		"res://resources/materials/chapa_hierro_templado.tres",
		"res://resources/materials/hebillas_hierro.tres"],          # T2 +1
	["res://resources/materials/hierro_negro.tres",
		"res://resources/materials/lingote_hierro_negro.tres",
		"res://resources/materials/chapa_hierro_negro.tres",
		"res://resources/materials/hebillas_hierro.tres"],             # T2 +2
	["res://resources/materials/acero.tres",
		"res://resources/materials/lingote_acero.tres",
		"res://resources/materials/chapa_acero.tres",
		"res://resources/materials/hebillas_acero.tres"],                    # T3 base
	["res://resources/materials/acero_plegado.tres",
		"res://resources/materials/lingote_acero_plegado.tres",
		"res://resources/materials/chapa_acero_plegado.tres",
		"res://resources/materials/hebillas_acero.tres"],            # T3 +1
	["res://resources/materials/acero_espejo.tres",
		"res://resources/materials/lingote_acero_espejo.tres",
		"res://resources/materials/chapa_acero_espejo.tres",
		"res://resources/materials/hebillas_acero.tres"],           # T3 +2
]
const _CUERO_CRUDO := "res://resources/materials/cuero_simple.tres"
const _CUERO_CURTIDO := "res://resources/materials/cuero_curtido.tres"
# Las PIELES que se curten, en el mismo orden que _CUEROS (su curtido). Cada bicho suelta la suya:
# rata / rey rata / jabali en el T1, y araña / bestia acorazada / (el de los pisos hondos) en el T2.
#
# HAY MAS DE UNA PIEL POR CASILLA, y no es un descuido. curtido_de() empareja por TIER y BANDA, no
# por posicion en esta lista, asi que dos pieles distintas de la misma casilla curten al MISMO
# cuero. Eso es lo que deja que cada bicho suelte lo suyo -- quitina el escarabajo, cuero el
# chupasimas -- sin que ninguno se quede con un drop que no sirve para nada y sin duplicar la
# cadena del peletero. Para meter otra equivalencia basta con el .tres y esta linea.
const _CUEROS_CRUDOS: Array = [
	"res://resources/materials/cuero_simple.tres",       # T1 base  <- rata
	"res://resources/materials/cuero_curado.tres",       # T1 +1    <- rey rata
	"res://resources/materials/cuero_brunido.tres",      # T1 +2    <- jabali
	"res://resources/materials/cuero_reforzado.tres",    # T2 base  <- araña
	"res://resources/materials/quitina.tres",            # T2 base  <- escarabajo (equivalente)
	"res://resources/materials/cuero_endurecido.tres",   # T2 +1    <- chupasimas
	"res://resources/materials/cuero_placado.tres",      # T2 +2    <- acechador
	"res://resources/materials/quitina_segada.tres",     # T2 +2    <- segadora (equivalente)
	# T3: existen las PIELES pero todavia no sus curtidos, asi que curtido_de() devuelve null y el
	# peletero no las ofrece. Se declaran ya para que el dia que entren los curtidos T3 se emparejen
	# solos por tier+banda, que es justo lo que hace esta tabla.
	"res://resources/materials/cuero_t3.tres",           # T3 base  <- minotauro
	"res://resources/materials/cuero_acorazado.tres",    # T3 +1    <- bestia acorazada
]
# Las CORREAS, por TIER, indexadas como _CUEROS: son los tirantes de la mochila, y cada tier se cose
# con las suyas. Una correa sale del CURTIDO BASE de su mismo tier (ver correa_de_tier), asi que la
# cadena entera de una mochila T2 es de T2: hebillas T2 + correa T2 + curtido base T2.
#
# Antes habia UNA sola correa y era T1, con lo que una mochila T2 se cosia con correa y cuero de T1 y
# el tier lo ponia solo la hebilla. Eso hacia que subir de tier saliera casi gratis por dos de los
# tres ingredientes.
#
# NO hay sub-tiers dentro de un tier a proposito: la mochila no tiene banda de mejora, asi que un
# "+1" de correa no tendria donde notarse (mismo criterio que las hebillas). T3 entrara cuando exista
# su curtido.
const _CORREAS: Array = [
	"res://resources/materials/correa_cuero.tres",        # T1  <- cuero curtido
	"res://resources/materials/correa_reforzada.tres",    # T2  <- cuero reforzado (el curtido T2)
]
# Las CUERDAS (02/10, armas a distancia), indexadas igual que _CUEROS: cada una sale de SU curtido (mismo
# tier y misma banda), asi que hay sub-tiers como en el cuero. Con la base se FABRICA el arco o la ballesta;
# las de banda (+1, +2: la del rey rata, la del jabali...) son las que piden las MEJORAS. T3 entrara con
# sus curtidos.
const _CUERDAS: Array = [
	"res://resources/materials/cuerda_cuero.tres",         # T1 base
	"res://resources/materials/cuerda_curada.tres",        # T1 +1
	"res://resources/materials/cuerda_brunida.tres",       # T1 +2
	"res://resources/materials/cuerda_reforzada.tres",     # T2 base
	"res://resources/materials/cuerda_endurecida.tres",    # T2 +1
	"res://resources/materials/cuerda_placada.tres",       # T2 +2
]
# LA MUNICION DE MATERIAL (02/10): flechas y virotes, uno por metal, en el orden de _FORJA_METALES. Se empareja
# con su lingote por TIER y BANDA (ver municion_de), como el tablon con su madera.
const _MUNICION: Array = [
	"res://resources/materials/flecha_cobre.tres",
	"res://resources/materials/flecha_cobre_veteado.tres",
	"res://resources/materials/flecha_cobre_profundo.tres",
	"res://resources/materials/flecha_hierro.tres",
	"res://resources/materials/flecha_hierro_templado.tres",
	"res://resources/materials/flecha_hierro_negro.tres",
	"res://resources/materials/flecha_acero.tres",
	"res://resources/materials/flecha_acero_plegado.tres",
	"res://resources/materials/flecha_acero_espejo.tres",
	"res://resources/materials/virote_cobre.tres",
	"res://resources/materials/virote_cobre_veteado.tres",
	"res://resources/materials/virote_cobre_profundo.tres",
	"res://resources/materials/virote_hierro.tres",
	"res://resources/materials/virote_hierro_templado.tres",
	"res://resources/materials/virote_hierro_negro.tres",
	"res://resources/materials/virote_acero.tres",
	"res://resources/materials/virote_acero_plegado.tres",
	"res://resources/materials/virote_acero_espejo.tres",
]
# CUEROS de forja por TIER (la fibra que acompaña a la CHAPA en la armadura, como la madera al
# lingote en el arma). T1 = cuero curtido (sale del peletero); T2 = cuero reforzado (viene ya
# curtido de los bichos hondos). Sin cuero a la altura del metal, la armadura de ese tier NO se
# forja (freno a proposito, ver fibra_de_forja). T3 se añadira cuando toque.
# Ahora TODOS pasan por el peletero, tambien los de T2: antes el cuero reforzado entraba directo
# a la forja (venia "ya curtido" del bicho), y eso dejaba a la Peleteria sin nada que hacer de los
# pisos 7 en adelante, justo cuando el oficio deberia estar en su mejor momento.
const _CUEROS: Array = [
	"res://resources/materials/cuero_curtido.tres",         # T1 base
	"res://resources/materials/curtido_curado.tres",        # T1 +1
	"res://resources/materials/curtido_brunido.tres",       # T1 +2
	"res://resources/materials/curtido_reforzado.tres",     # T2 base
	"res://resources/materials/curtido_endurecido.tres",    # T2 +1
	"res://resources/materials/curtido_placado.tres",       # T2 +2
]
# LA TELA (08/10/2026, fase 2 del plan de mecanicas): las PLANTAS de herboristeria se HILAN en la
# peleteria y salen telas, que es la fibra de la armadura de TELA (la de los magos: poca defensa
# fisica y mucha magica). Mismo molde que _CUEROS_CRUDOS -> _CUEROS: se empareja por TIER y BANDA
# (tela_de), asi que dos plantas de la misma casilla hilan la MISMA tela. T3 entrara con sus telas.
const _TELAS_CRUDAS: Array = [
	"res://resources/materials/hierba_palida.tres",     # T1 base
	"res://resources/materials/raiz_amarga.tres",       # T1 +1
	"res://resources/materials/sanguinaria.tres",       # T1 +2
	"res://resources/materials/moho_simas.tres",        # T2 base
	"res://resources/materials/esporas_densas.tres",    # T2 base (equivalente)
	"res://resources/materials/raiz_umbria.tres",       # T2 +1
	"res://resources/materials/polvo_de_alas.tres",     # T2 +1 (equivalente)
	"res://resources/materials/liquen_abisal.tres",     # T2 +2
]
const _TELAS: Array = [
	"res://resources/materials/tela_hierba.tres",       # T1 base
	"res://resources/materials/tela_raiz.tres",         # T1 +1
	"res://resources/materials/tela_sanguina.tres",     # T1 +2
	"res://resources/materials/tela_moho.tres",         # T2 base
	"res://resources/materials/tela_umbria.tres",       # T2 +1
	"res://resources/materials/tela_liquen.tres",       # T2 +2
]
# Las MADERAS, por tier. Son el MANGO del arma, y van indexadas igual que _FORJA_METALES: el
# mango tiene que estar a la altura del metal (ver Forge.madera_vale_para).
const _MADERAS: Array = [
	"res://resources/materials/madera_comun.tres",         # T1 base
	"res://resources/materials/madera_de_veta.tres",       # T1 +1
	"res://resources/materials/madera_anillada.tres",      # T1 +2
	"res://resources/materials/madera_dura.tres",          # T2 base
	"res://resources/materials/madera_ferrea.tres",        # T2 +1
	"res://resources/materials/madera_petrificada.tres",   # T2 +2
	"res://resources/materials/madera_negra.tres",         # T3 base
	"res://resources/materials/madera_calcinada.tres",     # T3 +1
	"res://resources/materials/madera_latente.tres",       # T3 +2
]
# Los TABLONES, por tier, indexados igual que _MADERAS: la madera CRUDA se recolecta y se asierra
# (carpintero) en el tablon del MISMO tier, que es lo que va de verdad al mango del arma.
const _TABLONES: Array = [
	"res://resources/materials/tablon_comun.tres",          # T1 base
	"res://resources/materials/tablon_de_veta.tres",        # T1 +1
	"res://resources/materials/tablon_anillada.tres",       # T1 +2
	"res://resources/materials/tablon_duro.tres",           # T2 base
	"res://resources/materials/tablon_ferrea.tres",         # T2 +1
	"res://resources/materials/tablon_petrificada.tres",    # T2 +2
	"res://resources/materials/tablon_negro.tres",          # T3 base
	"res://resources/materials/tablon_calcinada.tres",      # T3 +1
	"res://resources/materials/tablon_latente.tres",        # T3 +2
]

# {mineral, lingote, chapa, hebillas} de cada metal (para los menus del herrero).
func metales_forja() -> Array:
	var out: Array = []
	for t in _FORJA_METALES:
		var mineral: Resource = load(t[0])
		var lingote: Resource = load(t[1])
		var chapa: Resource = load(t[2])
		var hebillas: Resource = load(t[3])
		if mineral != null and lingote != null and chapa != null and hebillas != null:
			out.append({"mineral": mineral, "lingote": lingote, "chapa": chapa, "hebillas": hebillas})
	return out

# Las HEBILLAS que existen: UNA por tier, la del metal BASE (cobre / hierro / acero).
#
# NO hay hebillas de sub-tier, y no es un olvido: la mochila no tiene banda de mejora, asi que el
# sub-tier no tendria donde notarse -- fabricar_mochila solo mira Forge.tier_de_metal(hebillas), y
# bonus_metal tambien va por tier. Unas hebillas de cobre veteado costaban mejor metal para dar
# EXACTAMENTE el mismo resultado que las de cobre en bruto, asi que eran una trampa para el jugador.
func hebillas_forja() -> Array:
	var out: Array = []
	var tiers_puestos: Dictionary = {}
	for m in metales_forja():
		var h: MaterialData = m["hebillas"] as MaterialData
		if h == null or tiers_puestos.has(int(h.tier)):
			continue
		tiers_puestos[int(h.tier)] = true
		out.append(h)
	return out

# Las CORREAS que existen, por tier (espejo de cueros_forja).
func correas_forja() -> Array:
	var out: Array = []
	for ruta in _CORREAS:
		var c: Resource = load(ruta)
		if c != null:
			out.append(c)
	return out


# La correa de un TIER. null = no hay correa a esa altura, y entonces la mochila de ese tier NO se
# cose: mismo freno que la armadura sin cuero a la altura del metal (ver fibra_de_forja).
func correa_de_tier(tier: int) -> MaterialData:
	for c in correas_forja():
		if int((c as MaterialData).tier) == maxi(1, tier):
			return c as MaterialData
	return null


# La correa de T1. Se deja para quien solo quiera "la correa de siempre"; lo que decide de verdad es
# correa_de_tier, porque cada mochila pide la de SU tier.
func correa() -> MaterialData:
	return correa_de_tier(1)

# Las CUERDAS que existen (espejo de correas_forja).
func cuerdas_forja() -> Array:
	var out: Array = []
	for ruta in _CUERDAS:
		var c: Resource = load(ruta)
		if c != null:
			out.append(c)
	return out

# La cuerda de un TIER (y de la banda de 'nivel' al MEJORAR; -1 = la base, para fabricar). null = no hay
# a esa altura, y es el mismo freno que el cuero.
func cuerda_de_tier(tier: int, nivel: int = -1) -> MaterialData:
	return _material_de(cuerdas_forja(), tier, nivel)

# La cuerda que sale de ESTE curtido: mismo tier y misma banda (espejo de curtido_de).
func cuerda_de(curtido: MaterialData) -> MaterialData:
	if curtido == null:
		return null
	for c in cuerdas_forja():
		var md: MaterialData = c as MaterialData
		if md != null and int(md.tier) == int(curtido.tier) and int(md.mejora_min) == int(curtido.mejora_min):
			return md
	return null

# Los curtidos de los que el peletero te ENSEÑA a sacar cuerda: el T1 base siempre, el resto cuando has
# visto alguno (misma regla que las pieles).
func curtidos_para_cuerda() -> Array:
	var out: Array = []
	for c in cueros_forja():
		var md: MaterialData = c as MaterialData
		if cuerda_de(md) != null and ((int(md.tier) == 1 and int(md.mejora_min) == 0) or material_visto(md)):
			out.append(md)
	return out

func lingotes_forja() -> Array:
	var out: Array = []
	for m in metales_forja():
		out.append(m["lingote"])
	return out

func chapas_forja() -> Array:
	var out: Array = []
	for m in metales_forja():
		out.append(m["chapa"])
	return out

func cuero_crudo() -> MaterialData:
	return load(_CUERO_CRUDO) as MaterialData

# Todas las pieles curtibles.
func cueros_crudos() -> Array:
	var out: Array = []
	for ruta in _CUEROS_CRUDOS:
		var c: Resource = load(ruta)
		if c != null:
			out.append(c)
	return out

# Las pieles que el peletero te ENSEÑA. Misma regla que el metal y la madera: la T1 de la banda
# base siempre, el resto solo cuando has traido alguna.
func cueros_crudos_conocidos() -> Array:
	var out: Array = []
	for c in cueros_crudos():
		var md: MaterialData = c as MaterialData
		if (int(md.tier) == 1 and int(md.mejora_min) == 0) or material_visto(md):
			out.append(md)
	return out

# El curtido que sale de esta piel: mismo tier Y misma banda. Espejo de tablon_de.
func curtido_de(crudo: MaterialData) -> MaterialData:
	if crudo == null:
		return null
	for c in cueros_forja():
		var md: MaterialData = c as MaterialData
		if md != null and int(md.tier) == int(crudo.tier) and int(md.mejora_min) == int(crudo.mejora_min):
			return md
	return null

# El cuero que pide la FORJA es el curtido: el crudo se queda en el peletero. Este es el T1 base, y
# solo se usa como RESPALDO cuando algo no sabe de que tier tira; el cuero de cada pieza lo da
# cuero_de_tier a la altura de su metal.
func cuero_forja() -> MaterialData:
	return load(_CUERO_CURTIDO) as MaterialData

# Los CUEROS de forja que existen (curtidos, por tier). Espejo de maderas_forja.
func cueros_forja() -> Array:
	var out: Array = []
	for ruta in _CUEROS:
		var c: Resource = load(ruta)
		if c != null:
			out.append(c)
	return out

# --- BUSCAR EL MATERIAL DE REFUERZO QUE TOCA ---
# Un material de refuerzo (metal, madera, cuero) se identifica por DOS ejes:
#   - TIER: la gama del equipo (cobre T1 / hierro T2 / acero T3). Es lo de siempre.
#   - BANDA de mejora: hasta que +N sirve, via MaterialData.mejora_min/mejora_max. Es el eje NUEVO
#     (sub-tiers), y hoy todavia no lo usa ningun material: todos van sin banda y valen para todo.
#
# `nivel` = mejoras que YA tiene la pieza (llevarla a nivel+1 es lo que se paga). -1 = no filtrar
# por banda, que es lo que quiere la FORJA: el sub-tier gatea MEJORAR, no fabricar la pieza.
func _material_de(lista: Array, tier: int, nivel: int) -> MaterialData:
	for m in lista:
		var md: MaterialData = m as MaterialData
		if md == null or int(md.tier) != tier:
			continue
		if nivel >= 0 and not md.cubre_mejora(nivel):
			continue
		return md
	return null


# El cuero de un TIER dado (la fibra de la armadura de ese metal). null si no existe a esa altura:
# ese null es el FRENO (una armadura de acero T3 no se forja hasta que haya cuero T3). Espejo de
# madera_de_tier.
func cuero_de_tier(tier: int, nivel: int = -1) -> MaterialData:
	return _material_de(cueros_forja(), tier, nivel)


# --- LA TELA (ver _TELAS) ---
func telas_forja() -> Array:
	var out: Array = []
	for ruta in _TELAS:
		var c: Resource = load(ruta)
		if c != null:
			out.append(c)
	return out

func tela_de_tier(tier: int, nivel: int = -1) -> MaterialData:
	return _material_de(telas_forja(), tier, nivel)

# La tela que sale de esta planta: mismo tier Y misma banda (espejo de curtido_de).
func tela_de(planta: MaterialData) -> MaterialData:
	if planta == null:
		return null
	for c in telas_forja():
		var md: MaterialData = c as MaterialData
		if md != null and int(md.tier) == int(planta.tier) and int(md.mejora_min) == int(planta.mejora_min):
			return md
	return null

# Las plantas que el peletero te deja HILAR: la T1 base siempre, el resto cuando has traido alguna
# (misma regla que las pieles en cueros_crudos_conocidos).
func plantas_hilables_conocidas() -> Array:
	var out: Array = []
	for ruta in _TELAS_CRUDAS:
		var md: MaterialData = load(ruta) as MaterialData
		if md == null:
			continue
		if (int(md.tier) == 1 and int(md.mejora_min) == 0) or material_visto(md):
			out.append(md)
	return out

# LA FIBRA de una armadura: TELA si es de tela, CUERO si es cualquier otra. Es la que piden forjarla,
# mejorarla y lo que devuelve deshacerla: las tres tienen que decir lo mismo (ver fibra_de_forja).
func fibra_armadura_de_tier(base: Resource, tier: int, nivel: int = -1) -> MaterialData:
	if es_armadura_tela(base):
		return tela_de_tier(tier, nivel)
	return cuero_de_tier(tier, nivel)

# --- LO QUE YA HAS VISTO (id -> true) ---
# El menu del herrero listaba los tres metales desde el minuto uno. Eso es abrumador y ademas
# te enseña cosas que no puedes hacer: te pasas la partida mirando una fila de acero que no vas
# a tocar hasta el piso 11. Un metal solo aparece en la forja cuando te has traido algo de el.
#
# Se apunta el ID, no el item: gastarte el ultimo lingote no te des-enseña que el hierro existe.
var materiales_vistos: Dictionary = {}

func descubrir(mat: MaterialData) -> void:
	if mat == null:
		return
	var id := String(mat.id)
	if materiales_vistos.has(id):
		return
	materiales_vistos[id] = true
	# En sesion, lo que descubre uno se enseña a todos (ver Net.hogar._set_vistos_mundo).
	if not vistos_mundo.has(id):
		Net.hogar.apuntar_visto_en_la_sesion(id)

# LO QUE HAN DESCUBIERTO LOS DEMAS en esta sesion (id -> true). No se guarda: lo tuyo va en
# materiales_vistos; esto solo hace que el crafteo te enseñe lo que ya conoce el mundo.
var vistos_mundo: Dictionary = {}

func material_visto(mat: MaterialData) -> bool:
	if mat == null:
		return false
	var id := String(mat.id)
	if materiales_vistos.has(id) or vistos_mundo.has(id):
		return true
	# En un MUNDO COMPARTIDO tambien cuenta lo que sepa cualquiera que haya jugado en el, aunque hoy no
	# este: el host entrando solo sigue viendo lo que descubrio su hermano.
	if mundo_compartido:
		for ident in jugadores_mundo:
			var jd = jugadores_mundo[ident]
			if jd is JugadorData and (jd as JugadorData).materiales_vistos.has(id):
				return true
	return false


# Los metales que el herrero te va a ENSEÑAR. El TIER 1 (cobre) SIEMPRE se enseña, lo hayas
# visto o no: es donde el jugador aprende a forjar, y pedirle que pique primero para descubrir
# ni el crafteo base es pura friccion. El T2/T3 si se descubren (ya sabes como va la forja;
# ahora aprende el material nuevo). Un metal entra si es T1 o si has traido alguna de sus cuatro
# formas (mineral, lingote, chapa o hebillas). Los menus tiran de esta, no de metales_forja().
func metales_forja_conocidos() -> Array:
	var out: Array = []
	for fila in metales_forja():
		var min_mat: MaterialData = fila["mineral"] as MaterialData
		# Regalado solo el T1 de la BANDA BASE (el cobre en bruto). Los sub-tiers se descubren como
		# el T2 y el T3: enseñar de entrada los tres cobres seria chivar la progresion entera del
		# tier antes de que el jugador haya picado nada.
		var conocido: bool = int(min_mat.tier) == 1 and int(min_mat.mejora_min) == 0
		if not conocido:
			for clave in ["mineral", "lingote", "chapa", "hebillas"]:
				if material_visto(fila[clave] as MaterialData):
					conocido = true
					break
		if conocido:
			out.append(fila)
	return out

# Las tres formas con las que se FABRICA una pieza nueva (forjar un arma, batir una armadura,
# coser una mochila). Filtradas por lo que conoces Y por la BANDA BASE.
#
# Lo de la banda es la regla de diseño: los sub-tiers son para MEJORAR, no para fabricar. Un
# lingote de cobre profundo no hace una espada distinta — hace la misma espada T1, porque el tier
# es el mismo. Dejarlo en la lista solo servia para que el jugador quemase el material caro sin
# ganar nada. Asi que fabricar pide siempre la banda base, y el material hondo se guarda para lo
# unico que hace de verdad: llevar la pieza mas alla del +3.
#
# OJO: esto es solo la FABRICACION. Fundir, batir, aserrar y curtir siguen aceptandolos todos
# (ver metales_forja_conocidos), que si no no habria manera de refinar el material bueno.
# La math sigue usando las listas COMPLETAS: buscar el lingote de una banda no depende de si lo
# has visto. Los indices de la UI van contra ESTAS, asi que metal_de_forja tira de aqui.
func lingotes_conocidos() -> Array:
	return _formas_base("lingote")

func chapas_conocidas() -> Array:
	return _formas_base("chapa")

# Los metales CONOCIDOS con los que se hace `base`, por la forma que pide (ver Forge.coste): lingotes
# para armas, chapas para armaduras y hebillas para la armadura de cuero.
func metales_conocidos_de(base: Resource) -> Array:
	match String(Forge.coste(base)["forma"]):
		"chapa": return chapas_conocidas()
		"hebillas": return hebillas_conocidas()
		_: return lingotes_conocidos()

# Todos los de esa forma (no solo los conocidos), con sus bandas: lo que mira mejorar y deshacer.
func metales_forja_de(item: Resource) -> Array:
	# ARCO y BALLESTA (02/10, lo pidio el jefe): se mejoran con MADERA y cuerda, no con metal. El
	# TABLON ocupa el hueco del "metal" de la mejora (el material principal, con su banda), y la cuerda
	# el de la fibra (ver fibra_de_forja).
	if Forge.es_de_distancia(item):
		return tablones_forja()
	match String(Forge.coste(item)["forma"]):
		"chapa": return chapas_forja()
		"hebillas": return hebillas_forja()
		_: return lingotes_forja()

func hebillas_conocidas() -> Array:
	return _formas_base("hebillas")

# LA EXCEPCION A LA REGLA DE ARRIBA, y la unica: las HERRAMIENTAS si se forjan con la banda honda.
# El argumento de "el sub-tier no fabrica" era que no cambiaba nada (la misma espada T1); en una
# herramienta SI cambia: la banda decide desde que rareza empiezas a ahorrarte golpes
# (Upgrades.TOOL_GOLPES_MENOS). Un pico de cobre profundo no es un pico T1 mejor de tier, es un pico
# T1 que perdona mas. Asi el material hondo tiene un uso que no es solo mejorar armas.
#
# El gate de descubrimiento sigue funcionando solo: metales_forja_conocidos solo regala el T1 de la
# banda base, y el veteado o el profundo no aparecen aqui hasta que los hayas picado.
func lingotes_herramienta() -> Array:
	var out: Array = []
	for m in metales_forja_conocidos():
		var lingote: MaterialData = m["lingote"] as MaterialData
		if lingote != null:
			out.append(lingote)
	return out

# El lingote de un (tier, banda) concreto. Lo usa fundir_devuelve para que deshacer una herramienta
# devuelva el metal de su MISMA banda y no el de la base. Va contra la tabla COMPLETA (metales_forja)
# y no contra la de conocidos: el material que sale de deshacer no depende de lo que hayas visto.
func _lingote_de_banda(tier: int, banda: int) -> MaterialData:
	var respaldo: MaterialData = null
	for fila in metales_forja():
		var mineral: MaterialData = fila["mineral"] as MaterialData
		var lingote: MaterialData = fila["lingote"] as MaterialData
		if mineral == null or lingote == null or int(mineral.tier) != tier:
			continue
		if int(mineral.mejora_min) == banda:
			return lingote
		if respaldo == null or int(mineral.mejora_min) == 0:
			respaldo = lingote   # esa banda ya no existe: al menos devolvemos metal de su tier
	return respaldo

func _formas_base(clave: String) -> Array:
	var out: Array = []
	for m in metales_forja_conocidos():
		if int((m["mineral"] as MaterialData).mejora_min) == 0:   # banda base
			out.append(m[clave])
	return out


func maderas_forja() -> Array:
	var out: Array = []
	for ruta in _MADERAS:
		var m: Resource = load(ruta)
		if m != null:
			out.append(m)
	return out

func madera_de_tier(tier: int, nivel: int = -1) -> MaterialData:
	return _material_de(maderas_forja(), tier, nivel)


# Las maderas que el carpintero te ENSEÑA. Como el metal (ver metales_forja_conocidos): la T1
# (madera comun) SIEMPRE se enseña; la T2/T3 solo cuando has traido alguna (material_visto). Asi el
# menu del carpintero no canta las maderas que aun no has descubierto.
func maderas_conocidas() -> Array:
	var out: Array = []
	for m in maderas_forja():
		var md: MaterialData = m as MaterialData
		# Misma regla que el metal: regalada solo la T1 de la banda base; los sub-tiers se descubren.
		if (int(md.tier) == 1 and int(md.mejora_min) == 0) or material_visto(md):
			out.append(md)
	return out


func tablones_forja() -> Array:
	var out: Array = []
	for ruta in _TABLONES:
		var m: Resource = load(ruta)
		if m != null:
			out.append(m)
	return out

func tablon_de_tier(tier: int, nivel: int = -1) -> MaterialData:
	return _material_de(tablones_forja(), tier, nivel)

# El tablon que sale de aserrar esta madera: mismo tier Y misma banda. Lo de la banda importa
# cuando haya sub-tiers: aserrar una madera +1 tiene que dar el tablon +1, no el base. Se empareja
# por mejora_min porque es lo que define donde empieza la banda; mientras nadie tenga banda
# (mejora_min = 0 en todos), esto es exactamente el comportamiento de siempre.
func tablon_de(madera: MaterialData) -> MaterialData:
	if madera == null:
		return null
	for m in tablones_forja():
		var md: MaterialData = m as MaterialData
		if md != null and int(md.tier) == int(madera.tier) and int(md.mejora_min) == int(madera.mejora_min):
			return md
	return null


# Los INGREDIENTES de forjar `base` con `metal`: una lista [{material, uds}]. Es la fuente unica
# de la que tiran forja_valida / score_forja / forjar y la UI, asi que 2 o 3 materiales se tratan
# igual (no hay casos especiales repartidos). Siempre METAL; luego, segun la pieza:
#   - MADERA del mango (armas), del MISMO tier que el metal (una espada de acero no lleva el palo
#     que se cae de la pared del piso 1).
#   - CUERO, del MISMO tier que el metal en las TRES piezas. En la armadura es estructural y eso
#     nunca se discutio; en el arma (recubrimiento del mango) y en el escudo (las correas) iba
#     clavado a T1 "porque forrar un agarre lo hace cualquier piel", y el resultado era que una
#     espada de acero T3 se forjaba con cuero de rata. Es el mismo agujero que ya se tapo en la
#     MOCHILA (ver _CORREAS): subir de tier salia casi gratis por uno de los ingredientes.
# Un material null en la lista = no forjable (lo frenan la UI y forja_valida).
func ingredientes_forja(base: Resource, metal: MaterialData) -> Array:
	var c: Dictionary = Forge.coste(base)
	var out: Array = [{"material": metal, "uds": int(c["metal"])}]
	if int(c["madera"]) > 0:
		# El mango va de TABLON (madera aserrada en el carpintero), no de madera cruda: asi la madera
		# suelta deja de ir directa a la forja y no sobra a espuertas. Del mismo tier que el metal.
		out.append({"material": tablon_de_tier(Forge.tier_de_metal(metal)), "uds": int(c["madera"])})
	if int(c["cuero"]) > 0:
		# A la altura del metal, sea arma, escudo o armadura. null = no hay cuero a ese tier, y eso
		# es el FRENO, no un error. Tiene que decir lo mismo que fibra_de_forja.
		# El ARCO y la BALLESTA no forran el mango: llevan CUERDA (del peletero) en su lugar.
		var fibra: MaterialData = cuerda_de_tier(Forge.tier_de_metal(metal)) if Forge.es_de_distancia(base) \
			else fibra_armadura_de_tier(base, Forge.tier_de_metal(metal))
		out.append({"material": fibra, "uds": int(c["cuero"])})
	return out


# La FIBRA que acompaña al metal en esta pieza: MADERA si es un arma (el mango), CUERO si es una
# armadura (estructural) o un escudo (las correas). SIEMPRE de la ALTURA del metal: una espada de
# acero no lleva el palo que se cae de la pared del primer piso, y un escudo de acero no se ata con
# la piel de una rata (eso ultimo era lo que pasaba: las correas iban clavadas a T1).
#
# Devuelve null cuando no existe fibra a esa altura, y eso NO es un error: es el freno (ver
# Forge.cuero_vale_para). Hoy hay cuero hasta T2, asi que lo que frena es el T3.
#
# Tiene que decir LO MISMO que ingredientes_forja, que es de donde sale el coste de forjar: si no,
# mejorar una pieza te pide un material con el que no se fabrico. Es lo que pasaba con el ESCUDO:
# como no es ArmorData caia en la rama de las armas y pedia MADERA, cuando MIX_ESCUDO es metal +
# cuero y no lleva madera ninguna. No se notaba solo porque el escudo no admitia mejoras.
#
# `nivel` = mejoras que ya tiene la pieza. -1 (por defecto) = FORJAR, sin filtro de banda. Con un
# nivel >= 0 se pide ademas la fibra de la banda que cubre ese nivel: es lo que hace que subir del
# +3 al +4 exija el sub-tier siguiente y no valga el material del principio.
func fibra_de_forja(base: Resource, metal: MaterialData, nivel: int = -1) -> MaterialData:
	if base == null or metal == null:
		return null
	var tier: int = Forge.tier_de_metal(metal)
	if base is ArmorData:
		# Cuero (o TELA, la de los magos) del tier del metal; null = no hay a esa altura (freno).
		return fibra_armadura_de_tier(base, tier, nivel)
	if base is ShieldData:
		# Correas: cuero del tier del metal, igual que al forjarlo. Y con banda, como la armadura: un
		# escudo muy reforzado no se re-ata con la piel del primer piso.
		return cuero_de_tier(tier, nivel)
	# El ARCO y la BALLESTA se mejoran tensando mejor: la CUERDA de la banda (lo pidio el jefe, para que
	# las cuerdas de los cueros intermedios sirvan de algo).
	if Forge.es_de_distancia(base):
		return cuerda_de_tier(tier, nivel)
	# El MANGO del arma es un TABLON (madera aserrada), IGUAL que al forjarla: la madera cruda ya no
	# va directa a la pieza, ni al hacerla ni al reforzarla. Del mismo tier que el metal.
	return tablon_de_tier(tier, nivel)


# --- REFINAR (una sola operacion para fundir, batir y curtir) ---
# Cuantas piezas refinadas puedes sacar de ESTA calidad (hacen falta `por_uno` items de la
# MISMA calidad: juntar tres dañados NO da un normal).
func refinados_posibles(origen: MaterialData, cal: int, por_uno: int) -> int:
	return items_calidad_en_hogar(origen, cal) / maxi(1, por_uno)

# Refina `veces` piezas: consume `por_uno` items de `origen` (todos de la calidad `cal`) y
# devuelve `destino` de esa MISMA calidad... salvo que la habilidad del oficio tire a tu favor
# y la suba un escalon (y con oficio de sobra, un intacto puede salir PURO). El oficio ademas
# tira por RECUPERAR una de las piezas gastadas (desperdicias menos cuanto mejor sabes).
# `oficio` dice cual de los contadores sube ("herreria", "peleteria" o "carpinteria"). Devuelve cuantas refino.
func refinar(origen: MaterialData, destino: MaterialData, cal: int, veces: int, por_uno: int, oficio: String) -> int:
	if origen == null or destino == null or veces <= 0:
		return 0
	var n: int = mini(veces, refinados_posibles(origen, cal, por_uno))
	if n <= 0:
		return 0
	var exp_oficio: float
	match oficio:
		"peleteria": exp_oficio = peleteria_activa()
		"carpinteria": exp_oficio = carpinteria_activa()   # el carpintero refina Y forja con la misma habilidad
		_: exp_oficio = herreria_activa()
	var prob: float = Forge.prob_subir_calidad(exp_oficio)
	# El oficio tambien DESPERDICIA menos: tira por devolverte una de las piezas que se comio el
	# refinado, en su misma calidad (ver Forge.prob_devolver_material).
	var prob_dev: float = Forge.prob_devolver_material(exp_oficio)
	var subidos: int = 0
	var devueltos: int = 0
	for _k in range(n):
		_consumir_items_calidad(origen, cal, por_uno)
		var cal_final: int = cal
		if randf() < prob:
			cal_final = MaterialItem.subir_calidad(cal)
			if cal_final != cal:
				subidos += 1
		# EL COMBUSTIBLE VA A LA CARBONERA, no al almacen: el carbon no es material de oficio y no
		# tiene que aparecer entre los lingotes y los tablones (ver Game.carbon). Es la misma
		# regla que aplica guardar_material a lo que recolectas, aqui a lo que fabricas.
		var salida: MaterialItem = MaterialItem.crear(destino, cal_final)
		if int(destino.tipo) == MaterialData.Tipo.COMBUSTIBLE:
			carbonera.anadir(salida)
		else:
			baul.anadir(salida)
		descubrir(destino)
		if randf() < prob_dev:
			baul.anadir_de(origen, cal)
			devueltos += 1
		match oficio:
			"peleteria": peleteria_exp += _puntos_oficio("peleteria", origen.tier)
			"carpinteria": carpinteria_exp += _puntos_oficio("carpinteria", origen.tier)
			_: herreria_exp += _puntos_oficio("herreria", origen.tier)
	print("[oficio] %d x %s -> %d x %s  (%d salieron mejor de lo que entraron; %d x %s recuperados)" % [
		n * por_uno, origen.nombre, n, destino.nombre, subidos, devueltos, origen.nombre])
	return n

# Atajos para los tres refinados (cada uno sabe su coste y su oficio).
func fundir(mineral: MaterialData, cal: int, veces: int) -> int:
	return refinar(mineral, lingote_de(mineral), cal, veces, Forge.MINERAL_POR_LINGOTE, "herreria")

func batir_chapa(lingote: MaterialData, cal: int, veces: int) -> int:
	return refinar(lingote, chapa_de(lingote), cal, veces, Forge.LINGOTE_POR_CHAPA, "herreria")

# `crudo` = que piel se curte. null = la base (T1), que es como se llamaba antes de que hubiera
# sub-tiers de cuero.
# HILAR: N plantas de la misma calidad -> 1 tela de esa calidad (y de su tier y banda). Lo entrena la
# Peleteria, como curtir.
func hilar(cal: int, veces: int, planta: MaterialData) -> int:
	return refinar(planta, tela_de(planta), cal, veces, Forge.PLANTA_POR_TELA, "peleteria")


func curtir(cal: int, veces: int, crudo: MaterialData = null) -> int:
	var origen: MaterialData = crudo if crudo != null else cuero_crudo()
	return refinar(origen, curtido_de(origen), cal, veces, Forge.CUERO_POR_CURTIDO, "peleteria")

# Aserrar: N maderas -> 1 tablon (mismo tier, misma calidad). Oficio del CARPINTERO.
func aserrar(madera: MaterialData, cal: int, veces: int) -> int:
	return refinar(madera, tablon_de(madera), cal, veces, Forge.MADERA_POR_TABLON, "carpinteria")

# --- LA CARBONERA: madera -> carbon vegetal. El otro destino de la madera, y el barato. ---
# Hermana de _TABLONES y en el mismo orden que _MADERAS: cada madera tiene SU carbon, emparejado
# por tier y banda igual que su tablon. El carbon MINERAL no esta en esta lista a proposito -- se
# pica, no se fabrica, y ademas comparte tier y banda con el vegetal (los emparejaria mal).
const _CARBONES: Array = [
	"res://resources/materials/carbon_vegetal.tres",        # T1 base   (madera comun)
	"res://resources/materials/carbon_veta.tres",           # T1 +1     (madera de veta)
	"res://resources/materials/carbon_anillado.tres",       # T1 +2     (madera anillada)
	"res://resources/materials/carbon_duro.tres",           # T2 base   (madera dura)
	"res://resources/materials/carbon_ferreo.tres",         # T2 +1     (madera ferrea)
	"res://resources/materials/carbon_petrificado.tres",    # T2 +2     (madera petrificada)
	"res://resources/materials/carbon_negro.tres",          # T3 base   (madera negra)
	"res://resources/materials/carbon_calcinada.tres",      # T3 +1     (madera calcinada)
	"res://resources/materials/carbon_latente.tres",        # T3 +2     (madera latente)
]

func carbones_forja() -> Array:
	var out: Array = []
	for r in _CARBONES:
		var m: MaterialData = load(r) as MaterialData
		if m != null:
			out.append(m)
	return out

# El carbon que sale de ESTA madera. Mismo emparejado que tablon_de: tier y banda.
func carbon_de(madera: MaterialData) -> MaterialData:
	if madera == null:
		return null
	for c in carbones_forja():
		var cd: MaterialData = c as MaterialData
		if cd != null and int(cd.tier) == int(madera.tier) 				and int(cd.mejora_min) == int(madera.mejora_min):
			return cd
	return null

# Carbonizar: N maderas -> 1 carbon (mismo tier, misma banda, misma calidad). Oficio del CARPINTERO,
# el mismo que el aserrado: es la misma habilidad trabajando la misma madera.
func carbonizar(madera: MaterialData, cal: int, veces: int) -> int:
	return refinar(madera, carbon_de(madera), cal, veces, Forge.MADERA_POR_CARBON, "carpinteria")

# Las dos piezas de la MOCHILA: el metal las hace el herrero, la piel el peletero.
func hacer_hebillas(lingote: MaterialData, cal: int, veces: int) -> int:
	return refinar(lingote, hebillas_de(lingote), cal, veces, Forge.LINGOTE_POR_HEBILLAS, "herreria")

# Cose correas del TIER pedido, gastando el curtido BASE de ese mismo tier. Sin correa (o sin curtido)
# a esa altura no sale nada: es lo que hace que el T2 haya que ganarselo con cuero de T2.
func hacer_correa(cal: int, veces: int, tier: int = 1) -> int:
	var origen: MaterialData = cuero_de_tier(tier)
	var destino: MaterialData = correa_de_tier(tier)
	if origen == null or destino == null:
		return 0
	return refinar(origen, destino, cal, veces, Forge.CUERO_POR_CORREA, "peleteria")

# Las flechas y virotes que existen (MunicionData).
func municiones() -> Array:
	var out: Array = []
	for ruta in _MUNICION:
		var m: Resource = load(ruta)
		if m != null:
			out.append(m)
	return out

# La flecha (arma = ARCO) o el virote (BALLESTA) que sale de ESTE lingote: mismo tier y misma banda.
func municion_de(lingote: MaterialData, arma: int) -> MunicionData:
	if lingote == null:
		return null
	for m in municiones():
		var md: MunicionData = m as MunicionData
		if md != null and md.arma == arma and int(md.tier) == int(lingote.tier) \
				and int(md.mejora_min) == int(lingote.mejora_min):
			return md
	return null

# EL TABLON DE LOS ASTILES de la municion de este lingote: el de su MISMO tier y su MISMA banda (lo pidio el jefe,
# 02/10: la flecha de cobre veteado lleva tablon de veta, no el comun). Mismo emparejamiento que tablon_de.
func tablon_para_municion(lingote: MaterialData) -> MaterialData:
	if lingote == null:
		return null
	for t in tablones_forja():
		var md: MaterialData = t as MaterialData
		if md != null and int(md.tier) == int(lingote.tier) and int(md.mejora_min) == int(lingote.mejora_min):
			return md
	return null

# Cuantos de esos tablones hay en el hogar (de cualquier calidad: el astil no necesita madera buena).
func tablones_para_municion(lingote: MaterialData) -> int:
	var md: MaterialData = tablon_para_municion(lingote)
	if md == null:
		return 0
	var n: int = 0
	for cal in [MaterialItem.Calidad.PURO, MaterialItem.Calidad.INTACTO, MaterialItem.Calidad.NORMAL,
			MaterialItem.Calidad.DANADO]:
		n += items_calidad_en_hogar(md, int(cal))
	return n

# Gasta UNO de esos tablones: el de PEOR calidad que haya.
func _gastar_tablon_municion(lingote: MaterialData) -> bool:
	var md: MaterialData = tablon_para_municion(lingote)
	if md == null:
		return false
	for cal in [MaterialItem.Calidad.DANADO, MaterialItem.Calidad.NORMAL, MaterialItem.Calidad.INTACTO,
			MaterialItem.Calidad.PURO]:
		if items_calidad_en_hogar(md, int(cal)) > 0:
			_consumir_items_calidad(md, int(cal), 1)
			return true
	return false

# FABRICAR MUNICION en el carpintero: cada tanda gasta 1 lingote de esta calidad y 1 tablon de su banda, y da
# Forge.MUNICION_POR_TANDA flechas (o virotes) de la calidad del lingote. La Carpinteria puede subirles un
# escalon, como en cualquier refinado. Devuelve las TANDAS hechas.
func fabricar_municion(lingote: MaterialData, cal: int, veces: int, arma: int) -> int:
	var destino: MunicionData = municion_de(lingote, arma)
	if destino == null or veces <= 0:
		return 0
	var n: int = mini(veces, mini(items_calidad_en_hogar(lingote, cal), tablones_para_municion(lingote)))
	var prob: float = Forge.prob_subir_calidad(carpinteria_activa())
	var por_tanda: int = int(Forge.MUNICION_POR_TANDA.get(arma, 10))
	for _k in range(n):
		_consumir_items_calidad(lingote, cal, 1)
		_gastar_tablon_municion(lingote)
		var cal_final: int = MaterialItem.subir_calidad(cal) if randf() < prob else cal
		baul.anadir_de(destino, cal_final, por_tanda)
		carpinteria_exp += _puntos_oficio("carpinteria", lingote.tier)
	if n > 0:
		descubrir(destino)
	var tab: MaterialData = tablon_para_municion(lingote)
	print("[carpintero] %d x %s + %d x %s -> %d x %s" % [n, lingote.nombre, n, tab.nombre if tab else "?",
		n * por_tanda, destino.nombre])
	return n

# Trenza cuerdas de ESTE curtido (cualquier banda: de un curtido +1 sale la cuerda +1).
func hacer_cuerda(curtido: MaterialData, cal: int, veces: int) -> int:
	var destino: MaterialData = cuerda_de(curtido)
	if curtido == null or destino == null:
		return 0
	return refinar(curtido, destino, cal, veces, Forge.CUERO_POR_CUERDA, "peleteria")

func hebillas_de(lingote: MaterialData) -> MaterialData:
	return _mismo_metal(lingote, 1, 3)

# El lingote que sale de este mineral, y la chapa que sale de este lingote (mismo metal, mismo
# tier: el metal no cambia al refinarlo, solo la forma).
func lingote_de(mineral: MaterialData) -> MaterialData:
	return _mismo_metal(mineral, 0, 1)

func chapa_de(lingote: MaterialData) -> MaterialData:
	return _mismo_metal(lingote, 1, 2)

# Busca `mat` en la columna `col` de la cadena de metales y devuelve la de la columna `destino`.
func _mismo_metal(mat: MaterialData, col: int, destino: int) -> MaterialData:
	if mat == null:
		return null
	for t in _FORJA_METALES:
		var m: Resource = load(t[col])
		if m != null and (m as MaterialData).id == mat.id:
			return load(t[destino]) as MaterialData
	return null

# Quita n items de un material Y calidad concretos del hogar.
func _consumir_items_calidad(mat: MaterialData, cal: int, n: int) -> void:
	baul.quitar_material(mat, cal, n)

# Todos los NUCLEOS que tienes en el hogar y sirven para mejorar esta pieza (arma o armadura).
func nucleos_para(item: Resource) -> Array:
	var vistos: Array = []
	for it in baul.montones():
		if it == null or it.data == null:
			continue
		if not Forge.nucleo_vale(it.data, item, int(meta_de(item)["tier"])):
			continue
		if not vistos.has(it.data):
			vistos.append(it.data)
	return vistos


# El nucleo que TOCA para la proxima mejora de esta pieza: el unico cuya banda cubre el +N actual
# (bandas contiguas y no solapadas, ver MaterialData.cubre_mejora). Lo devuelve AUNQUE no lo
# tengas, para que la UI pueda decir cual te falta. null solo si la pieza ya esta al techo del
# sistema o no hay escalera para su tier. Sustituye a la seleccion manual de nucleos.
func nucleo_auto(item: Resource) -> MaterialData:
	if item == null:
		return null
	var tier: int = int(meta_de(item)["tier"])
	var nivel: int = mejoras_actuales(item)
	for ruta in _NUCLEOS:
		var n: MaterialData = load(ruta) as MaterialData
		if n != null and Forge.nucleo_vale(n, item, tier) and n.cubre_mejora(nivel):
			return n
	return null


# TODOS los nucleos que existen. nucleos_para() solo mira los que TIENES, y para FUNDIR hace
# falta la escalera entera: hay que saber que nucleo se comio cada mejora aunque ya no te quede
# ninguno de ese tipo.
const _NUCLEOS: Array = [
	"res://resources/materials/nucleo_slime.tres",
	"res://resources/materials/nucleo_rata.tres",
	"res://resources/materials/nucleo_venenoso.tres",
	"res://resources/materials/nucleo_rey_rata.tres",
	"res://resources/materials/nucleo_fuego.tres",
	"res://resources/materials/nucleo_jabali.tres",
	"res://resources/materials/nucleo_slime_abisal.tres",
	"res://resources/materials/nucleo_trent.tres",
	"res://resources/materials/nucleo_rey_slime.tres",
	# T2 armas: 0..3, 3..6, 6..9, 9..12
	"res://resources/materials/nucleo_arana.tres",
	"res://resources/materials/nucleo_profundo.tres",     # equivalente del de araña
	"res://resources/materials/nucleo_ciempies.tres",
	"res://resources/materials/nucleo_chillon.tres",      # equivalente del de ciempiés
	"res://resources/materials/nucleo_aberracion.tres",
	"res://resources/materials/nucleo_polilla.tres",
	# T2 armadura: 0..3, 3..6, 6..9, 9..12
	"res://resources/materials/nucleo_escarabajo.tres",
	"res://resources/materials/nucleo_miconido.tres",
	"res://resources/materials/nucleo_sanguijuela.tres",
	"res://resources/materials/nucleo_segadora.tres",
	"res://resources/materials/nucleo_acechador.tres",    # equivalente del de segadora
	# T2 techo global
	"res://resources/materials/nucleo_minotauro.tres",
	# T3+ APARCADOS. Sus bichos se fueron a los pisos hondos (ver constructos.tres) y estos se
	# fueron con ellos: siguen en la lista porque una partida vieja puede tener uno en el baul y
	# escalera_nucleos tiene que saber reconocerlo, pero su tier_equipo ya no es 2 y por eso
	# nucleo_vale los descarta contra cualquier pieza de las que hay hoy.
	"res://resources/materials/nucleo_golem.tres",        # T3 armadura
	"res://resources/materials/nucleo_bestia.tres",       # T3 armadura
	"res://resources/materials/nucleo_gargola.tres",      # T5 arma
	"res://resources/materials/nucleo_coloso.tres",       # T6 armadura
]

# La escalera de nucleos de ESTA pieza (arma o armadura), ordenada por la banda que cubre cada
# uno. Es lo que le pasa el fundido a Forge para reconstruir lo que costo subirla.
func escalera_nucleos(item: Resource) -> Array:
	var out: Array = []
	for ruta in _NUCLEOS:
		var n: MaterialData = load(ruta) as MaterialData
		if n != null and Forge.nucleo_vale(n, item, int(meta_de(item)["tier"])):
			out.append(n)
	out.sort_custom(func(a: MaterialData, b: MaterialData): return a.mejora_min < b.mejora_min)
	return out


# La escalera de METALES de esta pieza: los de SU tier ordenados por banda (cobre, veteado,
# profundo). Hermana de escalera_nucleos y para lo mismo: FUNDIR necesita saber en que banda caia
# cada escalon de mejora para reconstruir lo que costo (ver Forge.fundir_material). El de mejorar
# no la usa -- ahi basta con el material de la banda actual, que ya da materiales_mejora.
func escalera_metal(item: Resource) -> Array:
	if item == null:
		return []
	var tier: int = int(meta_de(item)["tier"])
	var out: Array = []
	for m in metales_forja_de(item):
		var md: MaterialData = m as MaterialData
		if md != null and int(md.tier) == tier:
			out.append(md)
	out.sort_custom(func(a: MaterialData, b: MaterialData): return a.mejora_min < b.mejora_min)
	return out


# --- FORJAR ---
# Unidades que aporta una seleccion {calidad: cantidad}: dice si LLEGAS al coste.
func uds_seleccion(dict: Dictionary) -> int:
	return _uds_de_seleccion(dict)

# Score de calidad MEDIO de lo que metes (ponderado por unidades). Es lo que tira la rareza:
# 0 = todo dañado, 0.5 = normal, 1 = intacto, 1.5 = lingote PURO. Al forjar SI se mezclan
# calidades (a diferencia de fundir): meter un puro entre normales sube la media.
func score_seleccion(dicts: Array) -> float:
	var suma: float = 0.0
	var uds: float = 0.0
	for d in dicts:
		for cal in d:
			var u: float = float(_uds_calidad(int(cal)) * int(d[cal]))
			suma += _score_calidad(int(cal)) * u
			uds += u
	return 0.0 if uds <= 0.0 else suma / uds

# El score con el que se va a tirar DE VERDAD: la calidad media de lo que se GASTA (de todos los
# ingredientes) + lo que aporta tu Herreria + lo que aporta el METAL (el acero ya viene medio
# hecho). La UI pinta ESTE, no el otro: lo que ves es lo que se tira. `selecciones` va en paralelo
# a ingredientes_forja(base, metal).
# ¿Esta pieza es un arma MAGICA (baston/varita)? Mismo criterio que Forge.coste (MIX_ARMA_MAGICA).
# Las forja el CARPINTERO con su habilidad Carpinteria, no el herrero con Herreria.
func _es_arma_magica(base: Resource) -> bool:
	return base is WandData or (base is WeaponData and (base as WeaponData).es_magica)

# ¿La forja el CARPINTERO? Las magicas y las de distancia (arco y ballesta: son de madera).
func es_de_carpintero(base: Resource) -> bool:
	return Forge.es_de_carpintero(base)

# El FACTOR de oficio que empuja la rareza/devolucion al forjar ESTA pieza: Carpinteria si la hace el
# carpintero, Herreria en el resto. Asi el mismo forjar() sirve para el herrero y el carpintero.
func _oficio_forja_activo(base: Resource) -> float:
	if es_de_carpintero(base):
		return carpinteria_activa()
	return peleteria_activa() if es_armadura_cosida(base) else herreria_activa()

# LA ARMADURA DE CUERO se cose en la PELETERIA y la empuja la Peleteria, no la Herreria (decision del
# usuario, 16/09/2026): no se golpea metal, se cose piel. Lleva hebillas en vez de chapa (Forge.coste).
# La de TELA (08/10/2026) igual: se cose en la peleteria, con hebillas y tela.
func es_armadura_cosida(base: Resource) -> bool:
	return base is ArmorData and int((base as ArmorData).tipo) in [ArmorData.Tipo.CUERO, ArmorData.Tipo.TELA]

func es_armadura_tela(base: Resource) -> bool:
	return base is ArmorData and int((base as ArmorData).tipo) == ArmorData.Tipo.TELA

func score_forja(base: Resource, metal: MaterialData, selecciones: Array) -> float:
	return Forge.score_final(score_material_forja(base, metal, selecciones),
		Forge.bonus_herreria(_oficio_forja_activo(base)), Forge.bonus_metal(metal))


# El score SOLO del material que se va a gastar (sin oficio ni metal), 0..1.5. Lo pinta el menu:
# hay que sacarlo de aqui y no restandoselo al score final, porque score_final ya no es una suma
# (el metal se capa en el techo del recolectado).
func score_material_forja(base: Resource, metal: MaterialData, selecciones: Array) -> float:
	var ings: Array = ingredientes_forja(base, metal)
	var recortadas: Array = []
	for i in mini(ings.size(), selecciones.size()):
		recortadas.append(recortar_seleccion(selecciones[i], int(ings[i]["uds"])))
	return score_seleccion(recortadas)


# Lo que se va a GASTAR de verdad de una seleccion que cubre `necesita` unidades. Si te pasas,
# el sobrante NO se quema: se devuelve al baul. Lo que se descarta es lo PEOR que hayas metido
# (mientras el resto siga cubriendo el coste), asi que pasarse nunca te perjudica: te quedas el
# material bueno Y forjas con la mejor media de calidad posible.
func recortar_seleccion(sel: Dictionary, necesita: int) -> Dictionary:
	var out: Dictionary = sel.duplicate()
	var uds: int = _uds_de_seleccion(out)
	# De peor a mejor: dañado, normal, intacto, puro.
	for cal in [MaterialItem.Calidad.DANADO, MaterialItem.Calidad.NORMAL,
			MaterialItem.Calidad.INTACTO, MaterialItem.Calidad.PURO]:
		var n: int = int(out.get(cal, 0))
		var u: int = _uds_calidad(int(cal))
		while n > 0 and uds - u >= necesita:
			n -= 1
			uds -= u
		if n <= 0:
			out.erase(cal)
		else:
			out[cal] = n
	return out


# De MEJOR a peor. Es el mismo orden que ya usan recortar_seleccion y _peor_calidad_de al reves:
# el enum no sirve para comparar calidades, asi que el orden se escribe una vez y se comparte.
const CAL_MEJOR_A_PEOR: Array = [MaterialItem.Calidad.PURO, MaterialItem.Calidad.INTACTO,
	MaterialItem.Calidad.NORMAL, MaterialItem.Calidad.DANADO]


# Parte lo que se va a gastar (Array paralelo a los ingredientes, {calidad: cantidad} con el TOTAL
# de la tanda) en `n` LOTES, uno por pieza, para saber CON QUE CALIDAD sale cada una. Cada lote se
# llena de mejor a peor tirando de un fondo comun, asi que las PRIMERAS piezas se llevan lo bueno.
#
# Existe porque la calidad se resolvia como una media de todo lo que metias: con intactos para 3
# armaduras y mezcla para otras 4, las 7 salian con la media aguada y las 3 buenas pagaban el
# material malo de las otras. Repartiendo en lotes, cada pieza tira con SU material.
#
# Reparte UNIDADES, no piezas de material: un tablon intacto son 3 unidades y un mango cuesta 1, asi
# que ese tablon da para tres mangos. Repartiendo piezas enteras, la primera se quedaba el tablon
# entero y las otras dos salian sin madera ninguna.
#
# Los lotes son SOLO para la calidad: lo que se consume del baul sigue saliendo del total
# (recortar_seleccion / gasto_crafteo), como siempre.
# `uds_por_ingrediente` va en paralelo (lo que cuesta UNA pieza de cada ingrediente).
func lotes_de_seleccion(seleccion: Array, uds_por_ingrediente: Array, n: int) -> Array:
	var lotes: Array = []
	if n <= 0:
		return lotes
	# Fondo comun en UNIDADES, del que van tirando las piezas una detras de otra.
	var fondo: Array = []
	for d in seleccion:
		var uds_cal: Dictionary = {}
		for cal in (d as Dictionary):
			uds_cal[cal] = int(d[cal]) * _uds_calidad(int(cal))
		fondo.append(uds_cal)
	for _k in range(n):
		var lote: Array = []
		for i in fondo.size():
			var necesita: int = int(uds_por_ingrediente[i]) if i < uds_por_ingrediente.size() else 0
			lote.append(_coger_del_fondo(fondo[i], necesita))
		lotes.append(lote)
	return lotes


# Saca del `fondo` (que se MODIFICA) `necesita` unidades, de mejor a peor. Los dos van en UNIDADES:
# {calidad: unidades}.
func _coger_del_fondo(fondo: Dictionary, necesita: int) -> Dictionary:
	var out: Dictionary = {}
	var restante: int = necesita
	for cal in CAL_MEJOR_A_PEOR:
		if restante <= 0:
			break
		var hay: int = int(fondo.get(cal, 0))
		if hay <= 0:
			continue
		var usar: int = mini(restante, hay)
		out[cal] = usar
		fondo[cal] = hay - usar
		restante -= usar
	return out


# La calidad media de un lote {calidad: UNIDADES} (o de una lista de ellos, un lote de varios
# ingredientes): 0 = todo dañado, 0.5 = normal, 1 = intacto, 1.5 = puro. Hermana de
# score_seleccion, pero contando unidades ya repartidas en vez de piezas de material.
func score_uds(lote) -> float:
	var suma: float = 0.0
	var uds: float = 0.0
	var dicts: Array = lote if lote is Array else [lote]
	for d in dicts:
		for cal in (d as Dictionary):
			var u: float = float(int(d[cal]))
			suma += _score_calidad(int(cal)) * u
			uds += u
	return 0.0 if uds <= 0.0 else suma / uds


# El METAL que pide esta pieza: la CHAPA si es armadura, el LINGOTE si es arma. La UI le pide
# a Game el material concreto en vez de decidirlo ella.
func metal_de_forja(base: Resource, idx: int) -> MaterialData:
	# CONOCIDOS: el indice viene de los botones del menu, y el menu solo pinta los que conoces.
	var lista: Array = metales_conocidos_de(base)
	if lista.is_empty():
		return null
	return lista[clampi(idx, 0, lista.size() - 1)]


# ¿Cubren estas selecciones el coste de forjar `base`? (y no piden mas de lo que hay en el baul)
# Si algun ingrediente no existe a la altura del metal (material null), esta pieza no se forja:
# es lo que frena la armadura T2/T3 (no hay cuero que no sea el de rata). Ver ingredientes_forja.
func forja_valida(base: Resource, metal: MaterialData, selecciones: Array) -> bool:
	if base == null or metal == null:
		return false
	var ings: Array = ingredientes_forja(base, metal)
	if selecciones.size() != ings.size():
		return false
	for i in ings.size():
		var mat: MaterialData = ings[i]["material"]
		if mat == null:
			return false
		if not _sel_disponible(mat, selecciones[i]):
			return false
		if uds_seleccion(selecciones[i]) < int(ings[i]["uds"]):
			return false
	return true

# ¿Tienes en el baul lo que dice la seleccion? (la UI ya lo acota, pero la math no se fia)
func _sel_disponible(mat: MaterialData, dict: Dictionary) -> bool:
	for cal in dict:
		if int(dict[cal]) > items_calidad_en_hogar(mat, int(cal)):
			return false
	return true


# ¿Para CUANTAS piezas llega esta seleccion? Hermana de pociones_de_seleccion: el minimo, por
# ingrediente, de (unidades elegidas / unidades que cuesta una pieza). Es el tope de la tanda.
func piezas_de_seleccion_forja(base: Resource, metal: MaterialData, selecciones: Array) -> int:
	if base == null or metal == null:
		return 0
	var ings: Array = ingredientes_forja(base, metal)
	if ings.is_empty() or selecciones.size() != ings.size():
		return 0
	var n: int = -1
	for i in ings.size():
		var mat: MaterialData = ings[i]["material"]
		if mat == null or not _sel_disponible(mat, selecciones[i]):
			return 0
		var uds: int = int(ings[i]["uds"])
		if uds <= 0:
			continue
		var cabe: int = uds_seleccion(selecciones[i]) / uds
		n = cabe if n < 0 else mini(n, cabe)
	return maxi(0, n)


# FORJA una pieza: el METAL (lingote si es arma, chapa si es armadura) fija el tier, y la
# calidad media de lo que metes (mas tu Herreria) tira la rareza. Solo se gasta lo NECESARIO:
# si te pasas de unidades, el sobrante se queda en el baul (ver recortar_seleccion). Devuelve
# el item nuevo, ya en el baul; null si la seleccion no llega.
func forjar(base: Resource, metal: MaterialData, selecciones: Array) -> Resource:
	var items: Array = forjar_tanda(base, metal, selecciones, 1)
	return null if items.is_empty() else items[0] as Resource


# FORJA hasta `n` piezas de una tacada. Cada una tira SU rareza con SU lote de material (ver
# lotes_de_seleccion): con material para 3 piezas buenas y 4 mezcladas salen 3 buenas y 4 mezcladas,
# no 7 medianias. Devuelve los items creados, ya en el baul (vacio si la seleccion no llega ni a una).
func forjar_tanda(base: Resource, metal: MaterialData, selecciones: Array, n: int) -> Array:
	var piezas: int = mini(maxi(0, n), piezas_de_seleccion_forja(base, metal, selecciones))
	if piezas < 1:
		return []
	var ings: Array = ingredientes_forja(base, metal)
	var uds_pieza: Array = []
	var nombres: PackedStringArray = []
	for ing in ings:
		uds_pieza.append(int(ing["uds"]))
		nombres.append((ing["material"] as MaterialData).nombre)
	var tier: int = Forge.tier_de_metal(metal)
	# La HERRERIA hace dos cosas: empuja la rareza (ya va dentro de score_forja) y tira por
	# devolverte material de cada ingrediente.
	var prob_dev: float = Forge.prob_devolver_forja(_oficio_forja_activo(base))
	# Lo que se GASTA de verdad, por ingrediente: el total de la tanda recortado a lo justo, igual
	# que cuando se forjaba de una en una. Los lotes de abajo solo reparten CALIDAD, no consumo.
	var gastos: Array = []
	for i in ings.size():
		gastos.append(recortar_seleccion(selecciones[i], int(ings[i]["uds"]) * piezas))
	var herr: float = Forge.bonus_herreria(_oficio_forja_activo(base))
	var bono_metal: float = Forge.bonus_metal(metal)
	var out: Array = []
	var devueltos: int = 0
	var rarezas: PackedStringArray = []
	for lote in lotes_de_seleccion(gastos, uds_pieza, piezas):
		# La rareza de ESTA pieza, con la calidad de las unidades que le han tocado.
		var rareza: int = Forge.tirar_rareza(Forge.score_final(score_uds(lote), herr, bono_metal))
		out.append(crear_item(base, tier, rareza, {}))
		rarezas.append(Upgrades.rareza_nombre(rareza))
	for i in ings.size():
		var mat: MaterialData = ings[i]["material"]
		var gasto: Dictionary = gastos[i]
		_consumir_seleccion_material(mat, gasto)
		# Aprovechamiento: lo que sobra del ultimo trozo puede volver al baul (ver Forge).
		_tirar_devolucion(mat, gasto, int(ings[i]["uds"]) * piezas)
		# Y encima, la Herreria puede rescatar una pieza entera de lo que se ha gastado, POR pieza
		# forjada. Se devuelve la PEOR de las calidades que metiste: el recorte ya guardo las buenas.
		var peor: int = _peor_calidad_de(gasto)
		if peor >= 0:
			for _p in range(piezas):
				if randf() < prob_dev:
					baul.anadir_de(mat, peor)
					devueltos += 1
	# El arma magica entrena CARPINTERIA; el resto, Herreria (misma tirada, distinto oficio). Los
	# puntos van POR PIEZA: forjar tres de golpe entrena como forjarlas de una en una.
	if es_armadura_cosida(base):
		peleteria_exp += _puntos_oficio("peleteria", tier) * float(piezas)
		print("[peletero] Coses %d x %s con %s -> T%d %s.  (%d pieza(s) recuperadas)  Peleteria %s" % [
			piezas, str(base.get("nombre")), ", ".join(nombres), tier,
			", ".join(rarezas), devueltos, snappedf(peleteria_exp, 0.1)])
	elif es_de_carpintero(base):
		carpinteria_exp += _puntos_oficio("carpinteria", tier) * float(piezas)
		print("[carpintero] Forjas %d x %s con %s -> T%d %s.  (%d pieza(s) recuperadas)  Carpinteria %s" % [
			piezas, str(base.get("nombre")), ", ".join(nombres), tier,
			", ".join(rarezas), devueltos, snappedf(carpinteria_exp, 0.1)])
	else:
		herreria_exp += _puntos_oficio("herreria", tier) * float(piezas)
		print("[herrero] Forjas %d x %s con %s -> T%d %s.  (%d pieza(s) recuperadas)  Herreria %s" % [
			piezas, str(base.get("nombre")), ", ".join(nombres), tier,
			", ".join(rarezas), devueltos, snappedf(herreria_exp, 0.1)])
	return out


# La PEOR calidad de una seleccion {calidad: cantidad}, o -1 si esta vacia. Mismo orden que usa
# recortar_seleccion (dañado < normal < intacto < puro): el enum no vale para comparar.
func _peor_calidad_de(dict: Dictionary) -> int:
	for cal in [MaterialItem.Calidad.DANADO, MaterialItem.Calidad.NORMAL,
			MaterialItem.Calidad.INTACTO, MaterialItem.Calidad.PURO]:
		if int(dict.get(cal, 0)) > 0:
			return int(cal)
	return -1


# Tira por devolver al baul UNA pieza del material, segun las unidades que hayan SOBRADO del
# gasto (un lingote intacto vale 3 uds; si la pieza pedia 4, gastas 2 lingotes = 6 y sobran 2).
# Devuelve la PEOR calidad de las que gastaste: el recorte ya te guardo las buenas.
# Lo que SOBRA del recorte (unidades gastadas de mas, por meter piezas indivisibles) vuelve al
# baul como material DAÑADO, sin tirada: 1 unidad sobrante = 1 dañado. Antes era una PROBABILIDAD
# de recuperar una pieza; ahora es deterministico y no se desperdicia nada. El dañado (1 ud) es la
# "chatarra" del recorte: te lo devuelven, pero como material de descarte, no de primera.
func _tirar_devolucion(mat: MaterialData, gasto: Dictionary, necesita: int) -> void:
	var sobra: int = _uds_de_seleccion(gasto) - necesita
	if mat == null or sobra <= 0:
		return
	baul.anadir_de(mat, MaterialItem.Calidad.DANADO, sobra)
	print("[recorte] Sobran %d uds de %s: vuelven como %d dañado(s)" % [sobra, mat.nombre, sobra])


# --- FABRICAR una MOCHILA (peletero) ---
# Misma idea que la forja, pero con las piezas de la mochila: las HEBILLAS ponen el metal (y con
# el, el TIER) y las CORREAS + el CUERO CURTIDO ponen la tela. La RAREZA se tira con la calidad
# media de todo lo que metes (mas la Peleteria, cuando exista): es lo unico que diferencia una
# mochila de otra, asi que aqui la tirada importa mas que en ningun sitio.
const MOCHILA_BASE := "res://resources/backpacks/mochila_basica.tres"
# Coste, en unidades (mismas que el resto del crafteo: puro 4 / intacto 3 / normal 2 / dañado 1).
# Las hebillas eran 3 y cada juego costaba 3 lingotes; al bajar la hebilla a 1 lingote se suben a
# 6 para que la mochila siga pidiendo metal de verdad (6 lingotes, algo menos que los 9 de antes).
const MOCHILA_COSTE := {"hebillas": 6, "correa": 3, "cuero": 6}

func mochila_base() -> BackpackData:
	return load(MOCHILA_BASE) as BackpackData

func score_mochila(hebillas: MaterialData, sel_heb: Dictionary, sel_cor: Dictionary, sel_cue: Dictionary) -> float:
	return Forge.score_final(score_seleccion([sel_heb, sel_cor, sel_cue]),
		Forge.bonus_herreria(peleteria_activa()), Forge.bonus_metal(hebillas))

# La CORREA y el CUERO que pide una mochila salen del TIER de sus hebillas: la cadena entera de una
# mochila T2 es de T2. Devuelven null si a ese tier todavia no le existe la pieza, y entonces esa
# mochila no se puede coser (mismo freno que la armadura sin cuero a la altura del metal).
func correa_de_mochila(hebillas: MaterialData) -> MaterialData:
	return correa_de_tier(Forge.tier_de_metal(hebillas))

func cuero_de_mochila(hebillas: MaterialData) -> MaterialData:
	return cuero_de_tier(Forge.tier_de_metal(hebillas))


func mochila_valida(hebillas: MaterialData, sel_heb: Dictionary, sel_cor: Dictionary, sel_cue: Dictionary) -> bool:
	if hebillas == null:
		return false
	var cor: MaterialData = correa_de_mochila(hebillas)
	var cue: MaterialData = cuero_de_mochila(hebillas)
	if cor == null or cue == null:
		return false   # a ese tier aun no le existe su correa (o su curtido)
	if not _sel_disponible(hebillas, sel_heb) or not _sel_disponible(cor, sel_cor) \
			or not _sel_disponible(cue, sel_cue):
		return false
	return uds_seleccion(sel_heb) >= int(MOCHILA_COSTE["hebillas"]) \
		and uds_seleccion(sel_cor) >= int(MOCHILA_COSTE["correa"]) \
		and uds_seleccion(sel_cue) >= int(MOCHILA_COSTE["cuero"])

func fabricar_mochila(hebillas: MaterialData, sel_heb: Dictionary, sel_cor: Dictionary, sel_cue: Dictionary) -> Resource:
	var out: Array = fabricar_mochila_tanda(hebillas, sel_heb, sel_cor, sel_cue, 1)
	return null if out.is_empty() else out[0] as Resource


# ¿Para CUANTAS piezas llegan estas selecciones en una receta de coste FIJO (mochila, herramienta)?
# Hermana de piezas_de_seleccion_forja, pero con los materiales y el coste dados a mano: estas dos
# recetas no salen de Forge.coste (ver HERRAMIENTA_COSTE / MOCHILA_COSTE).
func piezas_de_coste(mats: Array, selecciones: Array, uds: Array) -> int:
	var n: int = -1
	for i in mats.size():
		var mat: MaterialData = mats[i]
		if mat == null or not _sel_disponible(mat, selecciones[i]):
			return 0
		var cuesta: int = int(uds[i])
		if cuesta <= 0:
			continue
		var cabe: int = uds_seleccion(selecciones[i]) / cuesta
		n = cabe if n < 0 else mini(n, cabe)
	return maxi(0, n)


# COSE hasta `n` mochilas de una tacada. Como forjar_tanda: el consumo sale del total recortado y
# cada mochila tira SU rareza con el lote de calidad que le toca (ver lotes_de_seleccion).
func fabricar_mochila_tanda(hebillas: MaterialData, sel_heb: Dictionary, sel_cor: Dictionary,
		sel_cue: Dictionary, n: int) -> Array:
	if hebillas == null:
		return []
	var cor: MaterialData = correa_de_mochila(hebillas)
	var cue: MaterialData = cuero_de_mochila(hebillas)
	if cor == null or cue == null:
		return []   # a ese tier aun no le existe su correa (o su curtido)
	var mats: Array = [hebillas, cor, cue]
	var sels: Array = [sel_heb, sel_cor, sel_cue]
	var uds: Array = [int(MOCHILA_COSTE["hebillas"]), int(MOCHILA_COSTE["correa"]),
		int(MOCHILA_COSTE["cuero"])]
	var piezas: int = mini(maxi(0, n), piezas_de_coste(mats, sels, uds))
	if piezas < 1:
		return []
	var tier: int = Forge.tier_de_metal(hebillas)
	var bono: float = Forge.bonus_herreria(peleteria_activa())
	var bono_metal: float = Forge.bonus_metal(hebillas)
	var gastos: Array = []
	for i in mats.size():
		gastos.append(recortar_seleccion(sels[i], int(uds[i]) * piezas))
	var out: Array = []
	var rarezas: PackedStringArray = []
	for lote in lotes_de_seleccion(gastos, uds, piezas):
		var rareza: int = Forge.tirar_rareza(Forge.score_final(score_uds(lote), bono, bono_metal))
		out.append(crear_item(mochila_base(), tier, rareza, {}))
		rarezas.append(Upgrades.rareza_nombre(rareza))
	for i in mats.size():
		_consumir_seleccion_material(mats[i], gastos[i])
		_tirar_devolucion(mats[i], gastos[i], int(uds[i]) * piezas)
	peleteria_exp += _puntos_oficio("peleteria", tier) * float(piezas)
	print("[peletero] Coses %d mochila(s) con %s -> T%d %s.  Peleteria %s" % [
		piezas, hebillas.nombre, tier, ", ".join(rarezas), snappedf(peleteria_exp, 0.1)])
	return out


# --- FORJAR una HERRAMIENTA (herrero) ---
# Hermana de la mochila: coste FIJO escrito aqui y no derivado de Forge.coste, que deduce la receta
# de la CLASE y a una herramienta la tomaria por un arma (le pediria cuero y le sacaria la receta de
# un valor_base de 40).
#
# LA EXCEPCION DEL SUB-TIER. Es lo unico del juego que se fabrica con la banda honda del metal
# (cobre veteado / profundo, ver lingotes_herramienta): en armas y armaduras el sub-tier solo sirve
# para gatear mejoras. Aqui la banda no cambia el TIER —eso lo sigue poniendo el metal— sino cuantos
# golpes te ahorra cada escalon de rareza (Upgrades.TOOL_GOLPES_MENOS). Asi el sub-tier deja de ser
# material muerto que se acumula en el almacen y pasa a decidir algo.
const HERRAMIENTA_BASE := {
	ToolData.Tipo.PICO: "res://resources/tools/pico_basico.tres",
	ToolData.Tipo.HOZ: "res://resources/tools/hoz_basica.tres",
	ToolData.Tipo.HACHA: "res://resources/tools/hacha_basica.tres",
	ToolData.Tipo.CANA: "res://resources/tools/cana_basica.tres",
	ToolData.Tipo.LAMPARA: "res://resources/tools/farolillo_basico.tres",
	ToolData.Tipo.CUCHILLO: "res://resources/tools/cuchillo_basico.tres",
}
# En unidades (puro 4 / intacto 3 / normal 2 / dañado 1), como el resto del crafteo. 6 en total
# frente a las 15 de la mochila: es lo primero que se craftea y no puede pedir una expedicion entera.
#
# El FAROLILLO lleva HEBILLAS en vez de tablon. Cuando cada hebilla costaba 3 lingotes se le bajaba
# el metal a 3 para no cobrarselo dos veces; con la hebilla a 1 lingote vuelve al 4 + 2 de las demas.
const HERRAMIENTA_COSTE := {"metal": 4, "tablon": 2}
const LAMPARA_COSTE := {"metal": 4, "tablon": 2}

# El coste de ESTE tipo de herramienta. La clave sigue llamandose "tablon" para no tocar a los
# ocho sitios que la leen; lo que cambia es QUE material es (ver complemento_de_herramienta).
func coste_herramienta(tipo: int) -> Dictionary:
	return LAMPARA_COSTE if tipo == ToolData.Tipo.LAMPARA else HERRAMIENTA_COSTE

func herramienta_base(tipo: int) -> ToolData:
	var ruta: String = str(HERRAMIENTA_BASE.get(tipo, ""))
	return load(ruta) as ToolData if ruta != "" else null

# El MANGO va A JUEGO con la cabeza: mismo tier Y MISMA BANDA que el metal. Una herramienta de
# cobre en bruto se monta con tablon comun, una de cobre veteado con tablon de veta y una de cobre
# profundo con tablon anillado. No se elige: lo pide la receta, igual que la correa de una mochila
# sale del tier de sus hebillas.
#
# Antes esto devolvia siempre la banda BASE, y era arbitrario: la madera tiene exactamente la misma
# escalera de tres bandas que el metal (comun/veta/anillado, duro/ferreo/petrificado), asi que
# clavarla a la base tiraba a la basura la mitad de la progresion de la carpinteria.
#
# La escalera cuadra 1:1 en los tres tiers, asi que la pareja SIEMPRE existe; si algun dia se mete
# un metal sin su madera, esto devuelve null y herramienta_valida lo corta con un aviso, que es el
# mismo freno que ya tienen la armadura sin cuero y la mochila sin correa.
# LA SEGUNDA PIEZA de la herramienta, que no es la misma para todas:
#   pico / hoz / hacha / caña -> TABLON, y a juego con la cabeza (mismo tier Y misma banda).
#   farolillo                 -> HEBILLAS del mismo tier.
#
# El farolillo no lleva mango: lleva armazon y un asa. Y las hebillas NO tienen sub-tier a
# proposito (ver hebillas_forja), asi que emparejan solo por tier -- lo cual encaja: la banda
# del metal ya decide la potencia de la luz, no hace falta que la pida dos veces.
func complemento_de_herramienta(tipo: int, lingote: MaterialData) -> MaterialData:
	if lingote == null:
		return null
	if tipo == ToolData.Tipo.LAMPARA:
		for h in hebillas_forja():
			var hd: MaterialData = h as MaterialData
			if hd != null and int(hd.tier) == Forge.tier_de_metal(lingote):
				return hd
		return null
	return tablon_de_herramienta(lingote)


func tablon_de_herramienta(lingote: MaterialData) -> MaterialData:
	if lingote == null:
		return null
	for m in tablones_forja():
		var md: MaterialData = m as MaterialData
		if md != null and int(md.tier) == Forge.tier_de_metal(lingote) \
				and int(md.mejora_min) == int(lingote.mejora_min):
			return md
	return null

# El empujon del metal cuenta AQUI con la veta (bonus_metal_veta): la herramienta es lo unico que se
# fabrica con sub-tier, asi que forjar con cobre profundo tiene que notarse tambien en la tirada, no
# solo en los golpes que ahorra.
func score_herramienta(lingote: MaterialData, sel_met: Dictionary, sel_tab: Dictionary) -> float:
	return Forge.score_final(score_seleccion([sel_met, sel_tab]),
		Forge.bonus_herreria(herreria_activa()), Forge.bonus_metal_veta(lingote))

func herramienta_valida(tipo: int, lingote: MaterialData, sel_met: Dictionary,
		sel_tab: Dictionary) -> bool:
	if lingote == null:
		return false
	var tab: MaterialData = complemento_de_herramienta(tipo, lingote)
	if tab == null:
		return false   # a ese tier aun no le existe su tablon (o sus hebillas)
	if not _sel_disponible(lingote, sel_met) or not _sel_disponible(tab, sel_tab):
		return false
	var c: Dictionary = coste_herramienta(tipo)
	return uds_seleccion(sel_met) >= int(c["metal"]) \
		and uds_seleccion(sel_tab) >= int(c["tablon"])

func fabricar_herramienta(tipo: int, lingote: MaterialData, sel_met: Dictionary,
		sel_tab: Dictionary) -> Resource:
	var out: Array = fabricar_herramienta_tanda(tipo, lingote, sel_met, sel_tab, 1)
	return null if out.is_empty() else out[0] as Resource


# ¿Para cuantas herramientas llega lo elegido? (ver piezas_de_coste)
func piezas_de_seleccion_herramienta(tipo: int, lingote: MaterialData, sel_met: Dictionary,
		sel_tab: Dictionary) -> int:
	var tab: MaterialData = complemento_de_herramienta(tipo, lingote)
	if lingote == null or tab == null:
		return 0
	var c: Dictionary = coste_herramienta(tipo)
	return piezas_de_coste([lingote, tab], [sel_met, sel_tab],
		[int(c["metal"]), int(c["tablon"])])


# FORJA hasta `n` herramientas de una tacada. Como forjar_tanda: el consumo sale del total recortado
# y cada una tira SU rareza con el lote de calidad que le toca.
func fabricar_herramienta_tanda(tipo: int, lingote: MaterialData, sel_met: Dictionary,
		sel_tab: Dictionary, n: int) -> Array:
	var base: ToolData = herramienta_base(tipo)
	var tab: MaterialData = complemento_de_herramienta(tipo, lingote)
	if base == null or lingote == null or tab == null:
		return []
	var mats: Array = [lingote, tab]
	var sels: Array = [sel_met, sel_tab]
	var cst: Dictionary = coste_herramienta(tipo)
	var uds: Array = [int(cst["metal"]), int(cst["tablon"])]
	var piezas: int = mini(maxi(0, n), piezas_de_coste(mats, sels, uds))
	if piezas < 1:
		return []
	var tier: int = Forge.tier_de_metal(lingote)
	# La BANDA es el sub-tier del mineral del que salio este lingote (su mejora_min).
	var banda: int = int(lingote.mejora_min)
	var bono: float = Forge.bonus_herreria(herreria_activa())
	# Aqui SI cuenta la veta, que es lo unico que se fabrica con ella (ver Forge.bonus_metal_veta).
	var bono_metal: float = Forge.bonus_metal_veta(lingote)
	var gastos: Array = []
	for i in mats.size():
		gastos.append(recortar_seleccion(sels[i], int(uds[i]) * piezas))
	var out: Array = []
	var detalle: PackedStringArray = []
	for lote in lotes_de_seleccion(gastos, uds, piezas):
		var rareza: int = Forge.tirar_rareza(Forge.score_final(score_uds(lote), bono, bono_metal))
		var t: Resource = crear_item(base, tier, rareza, {}, true, banda)
		# La plantilla es la herramienta DE SERIE ("Hacha desafilada", "pesa mas de lo que corta"), y
		# su nombre y su descripcion describen justo lo contrario de lo que acabas de forjar: sin
		# esto, una prístina de cobre profundo se anunciaba como "Hacha desafilada · T1 Pristino". La
		# copia estrena nombre neutro (el tier, la rareza y la veta ya los pone la ficha) y se queda
		# sin el sabor de la de serie, que sigue siendo suyo.
		t.set("nombre", base.tipo_texto())
		t.set("descripcion", "")
		out.append(t)
		var mods: Dictionary = tool_mods(t as ToolData)
		detalle.append("%s (afinidad +%.0f, -%d %s)" % [Upgrades.rareza_nombre(rareza),
			float(mods["afinidad"]), int(mods["golpes_menos"]),
			base.unidad_golpes(int(mods["golpes_menos"]))])
	for i in mats.size():
		_consumir_seleccion_material(mats[i], gastos[i])
		_tirar_devolucion(mats[i], gastos[i], int(uds[i]) * piezas)
	herreria_exp += _puntos_oficio("herreria", tier) * float(piezas)
	print("[herrero] Forjas %d x %s con %s -> T%d (banda %d): %s.  Herreria %s" % [
		piezas, base.tipo_texto().to_lower(), lingote.nombre, tier, banda,
		", ".join(detalle), snappedf(herreria_exp, 0.1)])
	return out


# --- MEJORAR una pieza con NUCLEOS ---
# Tope de mejoras de la pieza: lo MENOR entre lo que admite su rareza (huecos) y hasta donde
# deja llegar el nucleo que uses. Un nucleo de slime no te sube una legendaria mas alla de +3
# por muchos huecos que tenga: para eso hay que bajar a por bichos mas hondos.
func tope_mejoras(item: Resource, nucleo: MaterialData) -> int:
	if item == null:
		return 0
	var por_rareza: int = Upgrades.rareza_slots(int(meta_de(item)["rareza"]))
	if nucleo == null:
		return por_rareza
	return mini(por_rareza, maxi(0, nucleo.mejora_max))

# EL +N DE CUALQUIER COSA, que es lo que pinta la celda en su esquina. En el equipo son las mejoras
# que le han puesto (viven en su meta, por instancia); en una POCION es su nivel, que viaja en el
# nombre porque cada nivel es un .tres distinto (ver ConsumableData.plus). Se pregunta aqui y no en
# cada pantalla para que las dos clases de "+N" se pinten igual sin que nadie tenga que saber de
# donde sale cada una.
# EL BASTON YA NO ADMITE MEJORAS CUERPO A CUERPO (15/09/2026: "molestan y lo hacen confuso"; ahora tiene las
# mismas que la varita). Los que ya llevaran Agudeza o Peso las pierden y se les DEVUELVE lo que costaron
# -nucleos y material- y quedan esos huecos libres (decision del usuario).
#
# De UNA EN UNA DESDE ARRIBA: el coste de una mejora depende de que numero de mejora es (y el material, de la
# banda de ese nivel), no de su categoria, y el orden en que se pusieron no se apunta. Quitando la de mas
# arriba, la pieza queda exactamente como estaba antes de comprarla, y la forja dice lo que costo con sus
# mismas cuentas (nucleo_auto, materiales_mejora, Forge). Volver a subirla cuesta justo lo devuelto.
func _devolver_mejoras_melee_de_baston(it: WeaponData) -> void:
	var mj: Dictionary = meta_de(it)["mejoras"]
	var quitar: int = int(mj.get(Upgrades.AGUDEZA, 0)) + int(mj.get(Upgrades.PESO, 0))
	if quitar <= 0:
		return
	var nucleos_dev: int = 0
	var partes: PackedStringArray = []
	for _i in quitar:
		var cat: String = Upgrades.AGUDEZA if int(mj.get(Upgrades.AGUDEZA, 0)) > 0 else Upgrades.PESO
		mj[cat] = int(mj[cat]) - 1
		if int(mj[cat]) <= 0:
			mj.erase(cat)
		var nivel: int = mejoras_actuales(it)   # el nivel en el que se compro la que acabamos de quitar
		var nucleo: MaterialData = nucleo_auto(it)
		var n: int = 0
		if nucleo != null:
			n = Forge.nucleos_para_mejora(nivel, nucleo, it)
			baul.anadir_de(nucleo, MaterialItem.Calidad.NORMAL, n)
			nucleos_dev += n
		var mats: Dictionary = materiales_mejora(it)
		var c: Dictionary = Forge.material_para_mejora(nivel, it, mats["metal"], mats["fibra"])
		_devolver_unidades(mats["metal"], int(c["metal"]))
		_devolver_unidades(mats["fibra"], int(c["fibra"]))
		partes.append("+%d: %d nucleo(s), %d metal, %d fibra" % [nivel + 1, n, int(c["metal"]), int(c["fibra"])])
	print("[herrero] %s pierde %d mejora(s) cuerpo a cuerpo y se devuelve lo que costaron: %d nucleo(s) (%s)" % [
		item_display_name(it), quitar, nucleos_dev, "; ".join(partes)])


func mejoras_actuales(item: Resource) -> int:
	if item is ConsumableData:
		return (item as ConsumableData).plus()
	# SIN META NO HAY MEJORAS, y no se le crea una para averiguarlo: meta_de() CREA la entrada si
	# falta, y la celda pregunta esto por CADA objeto de la rejilla -- materiales y cristales
	# incluidos --, asi que abrir el baul lleno metia cientos de entradas inutiles en item_meta.
	if not tiene_meta(item):
		return 0
	return Upgrades.total_mejoras(meta_de(item)["mejoras"])

# Nucleos (items, no unidades) que hay en el hogar de ese tipo.
func nucleos_en_hogar(nucleo: MaterialData) -> int:
	# Con un menu repintando, del recuento (ver abrir_recuento_hogar): Mejorar lo pregunta por pieza.
	if _recuento_abierto > 0 and nucleo != null:
		var suma: int = 0
		for cal in [MaterialItem.Calidad.PURO, MaterialItem.Calidad.INTACTO, MaterialItem.Calidad.NORMAL,
				MaterialItem.Calidad.DANADO, MaterialItem.Calidad.ROTO]:
			suma += items_calidad_en_hogar(nucleo, int(cal))
		return suma
	return baul.cantidad(nucleo)

# El MATERIAL que pide mejorar esta pieza: el mismo con el que se forjo y del MISMO tier, o sea
# {metal (lingote/chapa), fibra (madera/cuero)}. Cualquiera de los dos puede venir null si a ese
# tier no existe (la fibra de una armadura T2, hoy), y entonces la pieza no se puede mejorar.
func materiales_mejora(item: Resource) -> Dictionary:
	if item == null:
		return {"metal": null, "fibra": null}
	var tier: int = int(meta_de(item)["tier"])
	# AQUI es donde muerde el gate de banda (sub-tiers): mejorar pide el material de la banda que
	# cubre el nivel actual, no el mismo del principio. Forjar la pieza NO lo pide (ver
	# ingredientes_forja): el sub-tier es un peaje para SUBIRLA, no para fabricarla.
	var nivel: int = mejoras_actuales(item)
	var metales: Array = metales_forja_de(item)
	var metal: MaterialData = _material_de(metales, tier, nivel)
	# EL FAROLILLO NO LLEVA FIBRA. Un arma pide madera y una armadura cuero porque tienen mango o
	# forro; un farolillo es hojalata y cristal. Pedirle madera seria inventarle una pieza que no
	# tiene solo para que encajara en el molde.
	if item is ToolData and (item as ToolData).es_lampara():
		return {"metal": metal, "fibra": null}
	# La fibra se busca con el metal de la MISMA banda; si no hay metal a esa altura tampoco hay
	# pieza que mejorar, y el null se propaga solo (puede_mejorar lo corta).
	return {"metal": metal, "fibra": fibra_de_forja(item, metal, nivel)}


# Lo que cuesta de METAL cada mejora del farolillo, en unidades. Plano: el nivel no lo sube.
const LAMPARA_MEJORA_METAL := 2

func es_lampara_item(item: Resource) -> bool:
	return item is ToolData and (item as ToolData).es_lampara()

# Todos los nucleos del juego, cargados. Hermana de escalera_nucleos pero SIN filtrar por pieza:
# la pareja se busca por BANDA, no por si el nucleo vale para lo que estas mejorando.
func todos_los_nucleos() -> Array:
	var out: Array = []
	for ruta in _NUCLEOS:
		var n: MaterialData = load(ruta) as MaterialData
		if n != null:
			out.append(n)
	return out

# La pareja del nucleo en la OTRA rama (slime<->rata, venenoso<->rey rata...). La pide el
# farolillo, que es la unica pieza que gasta una de cada.
func pareja_de_nucleo(nucleo: MaterialData) -> MaterialData:
	return Forge.pareja_nucleo(nucleo, todos_los_nucleos())


func puede_mejorar(item: Resource, nucleo: MaterialData) -> bool:
	if item == null or not Forge.nucleo_vale(nucleo, item, int(meta_de(item)["tier"])):
		return false
	# CANDADO de banda: cada nucleo solo vale para SU tramo de mejoras. nucleo_vale filtra por tier
	# y arma/armadura, pero NO por banda, asi que sin esto un nucleo superior (fuego, +6..+9) podia
	# financiar una mejora baja (+1) y encima barata. cubre_mejora corta ese abuso.
	if not nucleo.cubre_mejora(mejoras_actuales(item)):
		return false
	if mejoras_actuales(item) >= tope_mejoras(item, nucleo):
		return false
	if nucleos_en_hogar(nucleo) < Forge.nucleos_para_mejora(mejoras_actuales(item), nucleo, item):
		return false
	# Y el material de refuerzo (ver materiales_mejora). Los materiales van A Forge, no solo salen de
	# el: el coste se reparte dentro de la BANDA de ese material (sub-tier), y sin ellos no la sabe.
	var mats: Dictionary = materiales_mejora(item)
	if mats["metal"] == null:
		return false
	# EL FAROLILLO: uno de CADA rama y un poco de metal, plano. La pareja tiene que estar tambien
	# en el baul, y ese es el freno de verdad -- obliga a matar de las dos familias, no a farmear
	# la misma cien veces.
	if es_lampara_item(item):
		var otro: MaterialData = pareja_de_nucleo(nucleo)
		if otro == null:
			return false
		# Si la pareja es EL MISMO nucleo, es un comodin haciendo los dos papeles: cuenta como uno
		# y basta con tener ese. Pedir dos de un nucleo de jefe seria otro precio, no este.
		if otro != nucleo and nucleos_en_hogar(otro) < 1:
			return false
		return unidades_material_en_hogar(mats["metal"]) >= LAMPARA_MEJORA_METAL
	if mats["fibra"] == null:
		return false
	var c: Dictionary = Forge.material_para_mejora(mejoras_actuales(item), item,
		mats["metal"], mats["fibra"])
	return unidades_material_en_hogar(mats["metal"]) >= int(c["metal"]) \
		and unidades_material_en_hogar(mats["fibra"]) >= int(c["fibra"])

# Mete UNA mejora de la categoria `cat` en la pieza, gastando nucleos Y material. La meta va POR
# OBJETO (item_meta), y equip_meta apunta al MISMO dict: mejorar el arma que llevas puesta la
# mejora de verdad, sin tener que desequiparla.
func mejorar_item(item: Resource, cat: String, nucleo: MaterialData) -> bool:
	if not puede_mejorar(item, nucleo):
		return false
	var nivel: int = mejoras_actuales(item)
	var mats: Dictionary = materiales_mejora(item)
	if es_lampara_item(item):
		var otro: MaterialData = pareja_de_nucleo(nucleo)
		_consumir_nucleos(nucleo, 1)
		if otro != nucleo:
			_consumir_nucleos(otro, 1)
		_consumir_unidades(mats["metal"], LAMPARA_MEJORA_METAL)
		var mjf: Dictionary = meta_de(item)["mejoras"]
		mjf[Upgrades.LUMINOSIDAD] = int(mjf.get(Upgrades.LUMINOSIDAD, 0)) + 1
		print("[herrero] Mejoras %s con 1 x %s + 1 x %s + %d uds de %s -> luz +%d" % [
			str(item.get("nombre")), nucleo.nombre, otro.nombre, LAMPARA_MEJORA_METAL,
			(mats["metal"] as MaterialData).nombre, int(mjf[Upgrades.LUMINOSIDAD])])
		return true
	var cuesta: int = Forge.nucleos_para_mejora(nivel, nucleo, item)
	var c: Dictionary = Forge.material_para_mejora(nivel, item, mats["metal"], mats["fibra"])
	_consumir_nucleos(nucleo, cuesta)
	_consumir_unidades(mats["metal"], int(c["metal"]))
	_consumir_unidades(mats["fibra"], int(c["fibra"]))
	var mj: Dictionary = meta_de(item)["mejoras"]
	mj[cat] = int(mj.get(cat, 0)) + 1
	print("[herrero] Mejoras %s con %d x %s + %d uds de %s + %d uds de %s -> %s +%d" % [
		str(item.get("nombre")), cuesta, nucleo.nombre,
		int(c["metal"]), (mats["metal"] as MaterialData).nombre,
		int(c["fibra"]), (mats["fibra"] as MaterialData).nombre,
		Upgrades.cat_nombre(cat), int(mj[cat])])
	return true

# ============================================================
#  FUNDIR EQUIPO: deshacer una pieza y recuperar la mitad del material
#  Hasta ahora la unica salida para el equipo que no querias era venderlo. Fundirlo le da una
#  segunda vida al material, nucleos incluidos si la habias mejorado. La math vive en Forge.
# ============================================================

# ¿Lo lleva puesto ALGUIEN? No se funde ni se vende lo que alguien tiene encima: primero se lo quita.
# Mira a la PLANTILLA entera, no solo al lider: el baul es comun, y hasta que hubo grupo esto solo
# preguntaba por el que iba en cabeza, asi que la armadura que llevaba puesta un compañero salia como
# libre en la tienda y en el herrero. Se la vendias y seguia peleando con ella.
# Las HERRAMIENTAS entran por su propia via (herramienta_equipada) y no por quien_lleva: como la
# mochila, no son de una PERSONA sino del grupo, asi que no estan en el equip_meta de nadie.
func item_equipado(item: Resource) -> bool:
	if item == null:
		return false
	if item is ToolData:
		return herramienta_equipada(item as ToolData)
	return item == mochila_equipo or quien_lleva(item) != null


# Le quita TODO lo que lleva puesto y lo devuelve al baul comun (donde ya estaba: el equipo son
# referencias, no copias). Devuelve cuantas piezas se le han quitado.
#
# Hace falta porque guardar a alguien en el Hogar NO le desequipa (lo suyo sigue siendo suyo, que es
# lo que se quiere: al volver a bajarlo sigue vestido). Pero entonces su equipo se queda bloqueado
# para el resto -no se vende, no se funde, no se le pone a otro sin robarselo- y no habia forma de
# recuperarlo sin volver a meterlo en el equipo.
func desequipar_todo(pj: PersonajeData) -> int:
	if pj == null or esta_de_encargo(pj):
		return 0   # quien esta fuera se lleva su equipo puesto
	var n: int = 0
	for slot in EQUIP_SLOTS:
		if pj.get("equipped_" + slot) != null:
			pj.set("equipped_" + slot, null)
			pj.equip_meta[slot] = _meta_por_defecto()
			n += 1
	if n > 0:
		print("[equipo] %s deja %d pieza%s en el baul" % [pj.nombre, n, "" if n == 1 else "s"])
	return n


# QUIEN lo lleva puesto (null = nadie). Lo usan los avisos de la UI para poder decir el nombre en vez
# de un "esta equipado" a secas, que con un grupo no dice nada.
func quien_lleva(item: Resource) -> PersonajeData:
	if item == null:
		return null
	for pj in plantilla:
		for slot in EQUIP_SLOTS:
			if pj.get("equipped_" + slot) == item:
				return pj
	return null


func puede_fundir(item: Resource) -> bool:
	if item == null or item_equipado(item):
		return false
	# Se pregunta al array de SU clase. Los tres estan TIPADOS, y un .has() con un objeto que no
	# hereda del tipo del array no devuelve false: escupe un error del motor por cada llamada.
	if item is ArmorData:
		return owned_armor.has(item)
	if item is BackpackData:
		return owned_mochilas.has(item)
	if item is ToolData:
		return owned_tools.has(item)
	return owned_weapons.has(item)


# Lo que SACARIAS de fundirla, sin fundirla (la UI pinta esto antes de que le des al boton).
# {"materiales": [{material, uds}...], "nucleos": {mat: n}}. Los materiales son los mismos con los
# que se forja (metal del tier, madera del tier, cuero base), cada uno a la mitad.
func fundir_devuelve(item: Resource) -> Dictionary:
	# MOCHILA: no pasa por Forge.coste (que deduce la receta de la CLASE y a una mochila la tomaria
	# por un arma, devolviendo metal que no lleva). Su receta es MOCHILA_COSTE, y se descose con la
	# misma tasa de recuperacion que todo lo demas.
	#
	# Lo que sale son LINGOTES y CUERO, no las piezas intermedias: descoser una mochila te deja la
	# materia prima, no un puñado de hebillas y correas sueltas que solo valen para volver a coser
	# otra. Asi lo recuperado sirve para cualquier cosa. Las hebillas vuelven al lingote de su tier
	# (materiales_mejora da el LINGOTE para todo lo que no es armadura) y la correa vuelve a cuero,
	# que es de lo que esta hecha. Tampoco lleva nucleos: no se mejora, no hay escalera que rehacer.
	if item is BackpackData:
		var mats: Array = []
		var lingote: MaterialData = materiales_mejora(item)["metal"]
		var uds_metal: int = int(floor(float(MOCHILA_COSTE["hebillas"]) * Forge.RECUPERACION))
		if lingote != null and uds_metal > 0:
			mats.append({"material": lingote, "uds": uds_metal})
		var uds_cuero: int = int(floor(
			float(int(MOCHILA_COSTE["correa"]) + int(MOCHILA_COSTE["cuero"])) * Forge.RECUPERACION))
		# El cuero que sale es el de SU tier, no el de T1: una mochila T2 se cose con curtido de T2 y
		# descoserla tiene que devolver eso mismo. Si ese tier no tiene curtido propio, cae al de T1.
		var cue_dev: MaterialData = cuero_de_tier(int(meta_de(item)["tier"]))
		if cue_dev == null:
			cue_dev = cuero_forja()
		if uds_cuero > 0 and cue_dev != null:
			mats.append({"material": cue_dev, "uds": uds_cuero})
		return {"materiales": mats, "nucleos": {}}
	# HERRAMIENTA: mismo caso que la mochila (coste propio, sin nucleos porque no se mejora). Lo que
	# vuelve es el lingote de SU BANDA, no el de la banda base: si forjaste el pico con cobre
	# profundo, deshacerlo tiene que devolver cobre profundo o seria una forma de degradar material
	# caro a base. La banda vive en la meta desde que se fabrico.
	if item is ToolData:
		var mats_t: Array = []
		var met_t: MaterialData = _lingote_de_banda(int(meta_de(item)["tier"]),
			int(meta_de(item).get("banda", 0)))
		var uds_met: int = int(floor(float(HERRAMIENTA_COSTE["metal"]) * Forge.RECUPERACION))
		if met_t != null and uds_met > 0:
			mats_t.append({"material": met_t, "uds": uds_met})
		var uds_tab: int = int(floor(float(HERRAMIENTA_COSTE["tablon"]) * Forge.RECUPERACION))
		var tab_t: MaterialData = tablon_de_tier(int(meta_de(item)["tier"]))
		if tab_t != null and uds_tab > 0:
			mats_t.append({"material": tab_t, "uds": uds_tab})
		return {"materiales": mats_t, "nucleos": {}}
	var mejoras: int = mejoras_actuales(item)
	# La escalera de metales va DENTRO: el coste de cada mejora se reparte en la banda de su
	# sub-tier, asi que sin ella fundir devolveria de mas en las bandas hondas (material infinito).
	var f: Dictionary = Forge.fundir_material(item, mejoras, escalera_metal(item))
	var tier: int = int(meta_de(item)["tier"])
	var metal_mat: MaterialData = materiales_mejora(item)["metal"]   # el metal de SU tier
	# En el arco y la ballesta el "metal" de la mejora es el tablon: el metal de su RECETA es el lingote.
	if Forge.es_de_distancia(item):
		metal_mat = _material_de(lingotes_forja(), tier, -1)
	var materiales: Array = []
	if int(f["metal"]) > 0 and metal_mat != null:
		materiales.append({"material": metal_mat, "uds": int(f["metal"])})
	if int(f["madera"]) > 0:
		var mad: MaterialData = madera_de_tier(tier)
		if mad != null:
			materiales.append({"material": mad, "uds": int(f["madera"])})
	if int(f["cuero"]) > 0:
		# El curtido de SU tier, como el metal y la madera de arriba (antes salia siempre el de T1).
		var cue: MaterialData = cuerda_de_tier(tier) if Forge.es_de_distancia(item) \
			else fibra_armadura_de_tier(item, tier)
		if cue == null:
			cue = cuero_forja()
		if cue != null:
			materiales.append({"material": cue, "uds": int(f["cuero"])})
	return {
		"materiales": materiales,
		"nucleos": Forge.fundir_nucleos(escalera_nucleos(item), mejoras),
	}


# Funde la pieza: se va del baul y el material vuelve al hogar. Devuelve false si no se podia.
func fundir_item(item: Resource) -> bool:
	if not puede_fundir(item):
		return false
	var d: Dictionary = fundir_devuelve(item)
	# El nombre, ANTES de borrar la meta: item_display_name la lee para el tier y la rareza, y
	# sin ella la pieza que acabas de deshacer sale en el log como una comun T1 cualquiera.
	var nombre: String = item_display_name(item)

	# Cada array esta TIPADO (owned_armor es Array[ArmorData]), asi que pasarle un arma a erase()
	# no es un no-op: revienta con un error de TypedArray. Se borra del que le toca.
	if item is ArmorData:
		owned_armor.erase(item)
	elif item is BackpackData:
		owned_mochilas.erase(item)
	elif item is ToolData:
		owned_tools.erase(item)
	else:
		owned_weapons.erase(item)
	item_meta.erase(item)

	var partes: PackedStringArray = []
	for m in (d["materiales"] as Array):
		_devolver_unidades(m["material"], int(m["uds"]))
		partes.append("%d uds de %s" % [int(m["uds"]), (m["material"] as MaterialData).nombre])
	var nucleos: Dictionary = d["nucleos"]
	for n in nucleos:
		baul.anadir_de(n, MaterialItem.Calidad.NORMAL, int(nucleos[n]))

	print("[herrero] Fundes %s -> %s, %d núcleo(s)" % [
		nombre, ", ".join(partes) if partes.size() > 0 else "nada", _total_nucleos(nucleos)])
	return true


func _total_nucleos(nucleos: Dictionary) -> int:
	var n: int = 0
	for k in nucleos:
		n += int(nucleos[k])
	return n


# Mete `uds` unidades de un material en el baul, en el MENOR numero de piezas posible: piezas
# normales (2 uds) y, si sobra una unidad suelta, una dañada. No se devuelven intactas: lo que
# sale de una pieza fundida es chatarra reaprovechable, no material de primera.
func _devolver_unidades(mat: MaterialData, uds: int) -> void:
	if mat == null or uds <= 0:
		return
	baul.anadir_de(mat, MaterialItem.Calidad.NORMAL, uds / 2)
	if uds % 2 == 1:
		baul.anadir_de(mat, MaterialItem.Calidad.DANADO)
	descubrir(mat)


# Quita n nucleos del hogar, los PEORES primero (dañado antes que intacto): un nucleo es un
# permiso, no un ingrediente de calidad, asi que no tiene sentido quemar los buenos.
func _consumir_nucleos(nucleo: MaterialData, n: int) -> void:
	var orden: Array = [MaterialItem.Calidad.DANADO, MaterialItem.Calidad.NORMAL, MaterialItem.Calidad.INTACTO]
	var restan: int = n
	for cal in orden:
		if restan <= 0:
			break
		restan -= baul.quitar_material(nucleo, int(cal), restan)


# Quita `uds` UNIDADES de un material del hogar, gastando lo PEOR primero. Es lo que usa la
# MEJORA, y por eso no hay selector de calidades como en la forja: ahi la calidad decide la
# rareza y tienes que poder elegir, pero la rareza de una pieza ya forjada no se toca, asi que
# meter material bueno a reforzarla no te daria nada. Se gasta la morralla y punto.
func _consumir_unidades(mat: MaterialData, uds: int) -> void:
	if mat == null or uds <= 0:
		return
	var orden: Array = [MaterialItem.Calidad.DANADO, MaterialItem.Calidad.NORMAL,
		MaterialItem.Calidad.INTACTO, MaterialItem.Calidad.PURO]
	var restan: int = uds
	for cal in orden:
		var por_pieza: int = MaterialItem.crear(null, int(cal)).unidades_crafteo()
		while restan > 0 and baul.quitar_material(mat, int(cal), 1) == 1:
			restan -= por_pieza


# ============================================================
#  CRAFTEO (boticaria): pociones a partir de materiales del HOGAR
#  Los materiales salen del baul (Game.baul), no de la bolsa: craftear es una
#  actividad de pueblo. La CALIDAD no cambia la receta, cambia cuantos items hacen falta
#  (un intacto = 3 unidades, normal = 2, dañado = 1; ver MaterialItem.unidades_crafteo).
# ============================================================

# Unidades DISPONIBLES de un material en el baul del Hogar (suma de calidades).
func unidades_material_en_hogar(mat: MaterialData) -> int:
	if mat == null:
		return 0
	return baul.unidades(mat)


# EL RECUENTO DEL BAUL, mientras un menu repinta. Contar recorre el baul ENTERO, y un menu de oficio
# pregunta cientos de veces por repintado (cada receta, cada ingrediente, cada calidad): con el mundo
# compartido del usuario (19.000 materiales) la cocina tardaba 1,25 s en cambiar de tier y 1 s en
# elegir una receta. Con esto se cuenta UNA vez y se responde del diccionario.
#
# Solo vale mientras nada toca el baul, por eso va ACOTADO: el menu lo abre al empezar a repintar y lo
# cierra al acabar (pintar solo lee). Fabricar, curtir... pasan fuera, con el recuento cerrado. Se
# anida (un repintado dentro de otro) con el contador. Y por si algo llegara a tocar el baul con el
# recuento abierto, se rehace solo si el baul ha cambiado de tamaño (ver items_calidad_en_hogar).
var _recuento_hogar: Dictionary = {}   # mat_id -> {calidad: n}
var _recuento_abierto: int = 0
var _recuento_tam: int = -1            # la version del baul al contar (Monton.version)

func abrir_recuento_hogar() -> void:
	_recuento_abierto += 1
	# PEREZOSO: no se cuenta hasta la primera pregunta (el -1 no coincide nunca con el tamaño). Muchas
	# pestañas no preguntan nada, y contar diecinueve mil para nada eran 11 ms por repintado.
	if _recuento_abierto == 1:
		_recuento_tam = -1


func _contar_hogar() -> void:
	_recuento_hogar.clear()
	_recuento_tam = baul.version
	for it in baul.montones():
		if it == null or it.data == null:
			continue
		var por_cal: Dictionary = _recuento_hogar.get(it.data.id, {})
		if por_cal.is_empty():
			_recuento_hogar[it.data.id] = por_cal
		por_cal[int(it.calidad)] = int(por_cal.get(int(it.calidad), 0)) + int(it.n)


func cerrar_recuento_hogar() -> void:
	_recuento_abierto = maxi(0, _recuento_abierto - 1)
	if _recuento_abierto == 0:
		_recuento_hogar.clear()


# Cuantos ITEMS de un material Y calidad concreta hay en el baul (tope del contador de la UI).
func items_calidad_en_hogar(mat: MaterialData, cal: int) -> int:
	if mat == null:
		return 0
	if _recuento_abierto > 0:
		if baul.version != _recuento_tam:
			_contar_hogar()
		return int((_recuento_hogar.get(mat.id, {}) as Dictionary).get(int(cal), 0))
	return baul.cantidad(mat, int(cal))


# DISPONIBLE para MI: lo que hay en el baul menos lo que otros humanos tienen RESERVADO ahora mismo
# (profesiones concurrentes, ver Net.hogar.reservado_por_otros). Es lo que la UI enseña y el tope de los
# steppers; el consumo real sigue viendo el baul entero bajo el candado. En solitario == items_*.
func disponible_calidad_en_hogar(mat: MaterialData, cal: int) -> int:
	if mat == null:
		return 0
	return maxi(0, items_calidad_en_hogar(mat, cal) - Net.hogar.reservado_por_otros(str(mat.id), int(cal)))


# Gemelo en UNIDADES DE FORJA (puro 4 / intacto 3...): resta lo reservado por otros calidad a calidad.
func disponible_unidades_material_en_hogar(mat: MaterialData) -> int:
	if mat == null:
		return 0
	var total: int = 0
	for cal in [MaterialItem.Calidad.PURO, MaterialItem.Calidad.INTACTO,
			MaterialItem.Calidad.NORMAL, MaterialItem.Calidad.DANADO]:
		var libres: int = disponible_calidad_en_hogar(mat, int(cal))
		if libres > 0:
			total += libres * MaterialItem.crear(null, int(cal)).unidades_crafteo()
	return total


# Unidades que aporta un item segun su calidad (puro 4 / intacto 3 / normal 2 / dañado 1).
# Es la MISMA tabla que MaterialItem.unidades_crafteo(), y tiene que seguir siendolo: aqui se
# olvidaba el PURO y devolvia 0, asi que un lingote puro (el que saca la Metalurgia alta, el
# mejor material del juego) contaba como NADA al forjar. El premio del oficio no valia nada.
func _uds_calidad(cal: int) -> int:
	match cal:
		MaterialItem.Calidad.PURO: return 4
		MaterialItem.Calidad.INTACTO: return 3
		MaterialItem.Calidad.NORMAL: return 2
		MaterialItem.Calidad.DANADO: return 1
		_: return 0


# Unidades sumadas por una entrada de seleccion {calidad: cantidad}.
func _uds_de_seleccion(dict: Dictionary) -> int:
	var u: int = 0
	for cal in dict:
		u += int(dict[cal]) * _uds_calidad(int(cal))
	return u


# ¿Es valida ESTA seleccion para fabricar `veces` pociones? La 'seleccion' es un Array
# paralelo a receta.ingredientes; cada entrada un {calidad: cantidad} POR POCION. Vale si:
# hay `veces` pociones base (si es mejora), cada ingrediente llega a sus unidades (se permite
# pasarse) y hay stock para `veces` × lo elegido de cada calidad.
# Cuantas POCIONES completas cubre esta seleccion = min por ingrediente de (unidades
# elegidas / unidades por poción). Meter 6 uds en una receta de 3 -> 2 pociones. Acotado por
# el stock (no puedes elegir mas de lo que tienes) y, si es mejora, por las pociones base.
func pociones_de_seleccion(receta: RecipeData, seleccion: Array) -> int:
	if receta == null or receta.resultado == null:
		return 0
	if seleccion.size() < receta.ingredientes.size():
		return 0
	var n: int = 1000000
	var hubo: bool = false
	for i in receta.ingredientes.size():
		var ing = receta.ingredientes[i]
		if ing == null or ing.material == null or ing.unidades <= 0:
			continue
		hubo = true
		var dict: Dictionary = seleccion[i]
		for cal in dict:
			if int(dict[cal]) > items_calidad_en_hogar(ing.material, int(cal)):
				return 0   # pides mas de lo que tienes
		n = mini(n, _uds_de_seleccion(dict) / ing.unidades)
	if not hubo:
		return 0
	if receta.es_mejora():
		n = mini(n, int(consumables.get(receta.pocion_base, 0)))
	return maxi(0, n)


# ¿Se puede fabricar al menos UNA poción con esta seleccion?
func seleccion_valida(receta: RecipeData, seleccion: Array) -> bool:
	return pociones_de_seleccion(receta, seleccion) >= 1


# Lo que se va a gastar DE VERDAD de cada ingrediente (array paralelo a receta.ingredientes).
# Es la seleccion recortada a lo justo para las n pociones que salen: el resto se queda en el
# baul. Lo usa el crafteo y lo pinta el menu, para que lo que ves sea lo que se gasta.
func gasto_crafteo(receta: RecipeData, seleccion: Array) -> Array:
	var out: Array = []
	var n: int = pociones_de_seleccion(receta, seleccion)
	for i in receta.ingredientes.size():
		var ing = receta.ingredientes[i]
		if ing == null or ing.material == null or i >= seleccion.size():
			out.append({})
			continue
		out.append(recortar_seleccion(seleccion[i], n * ing.unidades))
	return out


# BONUS DE DOBLE: probabilidad de que la receta rinda 2 pociones en vez de 1, segun la
# calidad MEDIA (ponderada por unidades) de los materiales que ELIGES. Premia meter buen
# material: todo intacto -> MAX_PROB_DOBLE; baja con calidades peores; todo dañado -> 0%.
# No cuenta la poción base de una mejora (no es un material).
const MAX_PROB_DOBLE := 0.25   # tope: usando SOLO intactos

func prob_doble_desde_seleccion(receta: RecipeData, seleccion: Array) -> float:
	if receta == null:
		return 0.0
	var suma_score: float = 0.0
	var suma_uds: float = 0.0
	for i in mini(seleccion.size(), receta.ingredientes.size()):
		var dict: Dictionary = seleccion[i]
		for cal in dict:
			var cant: int = int(dict[cal])
			if cant <= 0:
				continue
			var u: float = float(_uds_calidad(int(cal))) * float(cant)
			suma_score += _score_calidad(int(cal)) * u
			suma_uds += u
	if suma_uds <= 0.0:
		return 0.0
	# El OFICIO (Mezcla en la boticaria, Cocina en el cocinero) suma un bonus por su rango a la
	# prob. de doble (misma curva exp->bonus que la Herrería). Sin la habilidad, el factor es 0.
	return clampf(MAX_PROB_DOBLE * (suma_score / suma_uds)
		+ Forge.bonus_herreria(_oficio_taller_activo(receta)), 0.0, 1.0)


# La prob. de doble de CADA una de las `n` piezas que salen, repartiendo lo que se gasta en lotes
# (ver lotes_de_seleccion). Lo usan el crafteo y el menu, para que lo que ves sea lo que se tira:
# antes se pintaba y se tiraba UNA media de toda la tanda, y las piezas hechas con el material bueno
# pagaban el malo de las demas.
func probs_doble_por_pieza(receta: RecipeData, gasto: Array, n: int) -> Array:
	var out: Array = []
	if receta == null or n <= 0:
		return out
	var uds_pieza: Array = []
	for ing in receta.ingredientes:
		uds_pieza.append(0 if ing == null else int(ing.unidades))
	# El oficio suma igual a todas: lo que cambia por pieza es la calidad del material.
	var bono: float = Forge.bonus_herreria(_oficio_taller_activo(receta))
	for lote in lotes_de_seleccion(gasto, uds_pieza, n):
		out.append(clampf(MAX_PROB_DOBLE * score_uds(lote) + bono, 0.0, 1.0))
	return out


# Los LOTES de una tanda de forja (uno por pieza), para que el menu pinte la rareza de cada una con
# el mismo reparto con el que se va a forjar. Hermana de probs_doble_por_pieza: parte de lo que se
# va a GASTAR (el total recortado a la tanda), igual que forjar_tanda.
func lotes_forja(base: Resource, metal: MaterialData, selecciones: Array, n: int) -> Array:
	var ings: Array = ingredientes_forja(base, metal)
	if ings.is_empty() or selecciones.size() != ings.size() or n <= 0:
		return []
	var uds_pieza: Array = []
	var gastos: Array = []
	for i in ings.size():
		uds_pieza.append(int(ings[i]["uds"]))
		gastos.append(recortar_seleccion(selecciones[i], int(ings[i]["uds"]) * n))
	return lotes_de_seleccion(gastos, uds_pieza, n)


# La poción del SIGUIENTE escalon de la cadena de esta receta (lo que puede regalarte la Mezcla),
# o null si ya es la tope. NO hace falta ningun dato nuevo en los .tres: la cadena ya esta escrita
# en las propias recetas de MEJORA (la que consume esta poción como 'pocion_base' es, por
# definicion, la que da el escalon de arriba). Ver RecipeData.es_mejora().
func pocion_siguiente(receta: RecipeData) -> ConsumableData:
	if receta == null or receta.resultado == null:
		return null
	for r in recetas_boticaria():
		var rec: RecipeData = r as RecipeData
		if rec != null and rec.pocion_base == receta.resultado:
			return rec.resultado
	return null


# Puntuacion de calidad del material para las tiradas que dependen de él (RAREZA al forjar y DOBLE
# en la boticaria). MISMA escala que MaterialItem.score_calidad, y tiene que seguir siéndolo: aquí
# se OLVIDABA el PURO y devolvia 0, asi que forjar/mezclar con material puro (el mejor del juego, el
# que saca la Metalurgia alta) no subia la rareza NADA. El PURO se sale del 0..1 a proposito: es lo
# que deja pasar del techo del material recolectado.
func _score_calidad(cal: int) -> float:
	match cal:
		MaterialItem.Calidad.PURO: return 1.5
		MaterialItem.Calidad.INTACTO: return 1.0
		MaterialItem.Calidad.NORMAL: return 0.5
		_: return 0.0   # DAÑADO / ROTO


# Fabrica CUANTAS pociones cubra la seleccion (pociones_de_seleccion) y, si es mejora, gasta una
# poción base por cada una; el bonus de doble se tira POR SEPARADO en cada poción (cada una
# puede salir doble). Devuelve true si fabricó algo.
#
# Solo se gasta lo NECESARIO: si metes de mas, el sobrante se queda en el baul, y lo que sobra
# del ultimo trozo puede volver (mismo trato que en la forja; ver crafting.gd).
# Devuelve el TOTAL de pociones fabricadas (contando los dobles); 0 = no se pudo. Antes devolvia
# bool; el menu lo usa con un 'if' y en GDScript if 0 = falso, if N>0 = verdadero, asi que sigue
# valiendo, pero ahora la botanica puede decir CUANTAS salieron (como la forja dice que forja).
func craftear_con(receta: RecipeData, seleccion: Array) -> int:
	var n: int = pociones_de_seleccion(receta, seleccion)
	if n < 1:
		return 0
	# Lo que se gasta DE VERDAD, por ingrediente. La prob. de doble se calcula con esto y no con
	# lo elegido: un dañado que ni se llega a usar no tiene por que bajarte la media.
	var gasto: Array = gasto_crafteo(receta, seleccion)
	# Y una prob. de doble POR PIEZA, con el material que le toca a cada una: las que se llevan lo
	# bueno no tienen por que pagar el dañado que entra en las ultimas (ver lotes_de_seleccion).
	var probs: Array = probs_doble_por_pieza(receta, gasto, n)
	# MEZCLA: cada poción tira TAMBIEN por salir del escalon de arriba. Sin la habilidad,
	# mezcla_activa() = 0 -> prob 0, y el tally se queda todo en receta.resultado (como antes).
	var prob_subir: float = Forge.prob_subir_pocion(mezcla_activa())
	var mejor: ConsumableData = pocion_siguiente(receta)
	# Que sale de la tanda: {ConsumableData: cuantas}. Ya no es un solo add_consumable, porque
	# una misma tanda puede escupir dos pociones DISTINTAS (la normal y la que subio de escalon).
	var salida: Dictionary = {}
	var total: int = 0
	var subidas: int = 0
	for _k in range(n):
		if receta.es_mejora():
			gastar_consumible(receta.pocion_base)
		# El doble se tira por UNIDAD fabricada, con la calidad de SU lote; la subida, por cada
		# poción que sale de ella.
		var prob: float = float(probs[_k]) if _k < probs.size() else 0.0
		var cuantas: int = 2 if randf() < prob else 1
		# Lo que RINDE una hornada. 1 en las pociones (como siempre); los platos de cocina rinden 2,
		# porque cocinar obliga a subir al pueblo con los ingredientes a cuestas.
		cuantas *= maxi(1, receta.unidades_resultado)
		for _p in range(cuantas):
			var sale: ConsumableData = receta.resultado
			if mejor != null and randf() < prob_subir:
				sale = mejor
				subidas += 1
			salida[sale] = int(salida.get(sale, 0)) + 1
			total += 1
	for i in receta.ingredientes.size():
		var ing = receta.ingredientes[i]
		if ing == null or ing.material == null:
			continue
		_consumir_seleccion_material(ing.material, gasto[i])
		_tirar_devolucion(ing.material, gasto[i], n * ing.unidades)
	for cons in salida:
		add_consumable(cons as ConsumableData, int(salida[cons]))
	# MEZCLA: crear pociones (no comprarlas) alimenta el parametro oculto. Cuenta por poción
	# fabricada (incluidas las que salen dobles). El tier de la poción = el mayor tier de sus
	# ingredientes (una T2 usa baba profunda/rey slime = tier 2), y da mas puntos si ya tienes Mezcla.
	var pocion_tier: int = 1
	for ing in receta.ingredientes:
		if ing != null and ing.material != null:
			pocion_tier = maxi(pocion_tier, int(ing.material.tier))
	# Y va al oficio QUE TOCA. Hasta el 05/08 esto sumaba siempre a mezcla_exp, asi que cocinar
	# engordaba el desarrollo de la Boticaria: hacer platos te desbloqueaba la Mezcla.
	if _es_receta_cocina(receta):
		cocina_exp += _puntos_oficio("cocina", pocion_tier) * COCINA_EXP_POR_PLATO * float(total)
	else:
		mezcla_exp += _puntos_oficio("mezcla", pocion_tier) * MEZCLA_EXP_POR_POCION * float(total)
	var detalle: PackedStringArray = []
	for cons in salida:
		detalle.append("%d x %s" % [int(salida[cons]), (cons as ConsumableData).nombre])
	# La prob. de doble ya no es una sola: se dice el RANGO de la tanda (la mejor pieza y la peor).
	var p_min: float = 1.0
	var p_max: float = 0.0
	for p in probs:
		p_min = minf(p_min, float(p))
		p_max = maxf(p_max, float(p))
	if probs.is_empty():
		p_min = 0.0
	print("[boticaria] Fabricas ", n, " poción(es) -> ", ", ".join(detalle),
		"  (prob. doble ", roundi(p_min * 100.0), "-", roundi(p_max * 100.0),
		"% por poción; subir de escalón ",
		roundi(prob_subir * 100.0), "% -> ", subidas, " subida(s))  ·  Mezcla ", snappedf(mezcla_exp, 0.1))
	return total


# Quita del baul `cantidad` items de cada (material, calidad) de la seleccion.
func _consumir_seleccion_material(mat: MaterialData, dict: Dictionary) -> void:
	for cal in dict:
		baul.quitar_material(mat, int(cal), int(dict[cal]))


# Seleccion AUTO que cubre las unidades de `veces` piezas de cada ingrediente. La usan los dos
# botones "Auto" del menu para rellenar de un clic; luego el jugador la retoca a mano.
#
# `mejor_primero` = por que punta de la escalera empieza a gastar (puro..dañado o al reves). El PURO
# entra en las dos: "mejor primero" significa lo mejor que tengas, sin excepciones.
#
# Si no llega para las `veces` que pides, rellena lo que salga: el menu ya recalcula cuantas piezas
# cubre eso y el boton de fabricar lo dice. Lee DISPONIBLE (no el stock a secas) para no pedir en
# multijugador lo que el compañero ya tiene reservado.
func seleccion_auto(receta: RecipeData, veces: int, mejor_primero: bool) -> Array:
	var sel: Array = []
	if receta == null:
		return sel
	var orden: Array = CAL_MEJOR_A_PEOR.duplicate()
	if not mejor_primero:
		orden.reverse()
	for ing in receta.ingredientes:
		var dict: Dictionary = {}
		if ing != null and ing.material != null:
			var restante: int = ing.unidades * maxi(1, veces)
			for cal in orden:
				if restante <= 0:
					break
				var disp: int = disponible_calidad_en_hogar(ing.material, int(cal))
				var uds: int = _uds_calidad(int(cal))
				if disp <= 0 or uds <= 0:
					continue
				var quiero: int = int(ceil(float(restante) / float(uds)))
				var usar: int = mini(quiero, disp)
				if usar > 0:
					dict[cal] = usar
					restante -= usar * uds
		sel.append(dict)
	return sel


# Recetas de la boticaria, partidas por TIER: MENORES (T1) y MEDIANAS (T2). El menu las agrupa en
# submenus (tier -> tipo vida/maná). Dentro de cada tier, primero vida y luego maná.
const _RECIPE_PATHS_MENORES: Array[String] = [
	"res://resources/recipes/pocion_vida_base.tres",
	"res://resources/recipes/pocion_vida_1.tres",
	"res://resources/recipes/pocion_vida_2.tres",
	"res://resources/recipes/pocion_vida_3.tres",
	"res://resources/recipes/pocion_mana_base.tres",
	"res://resources/recipes/pocion_mana_1.tres",
	"res://resources/recipes/pocion_mana_2.tres",
	"res://resources/recipes/pocion_mana_3.tres",
	# LAS UNTURAS (03/10) del arco y la ballesta: una por enemigo, hacen lo que hace el.
	"res://resources/recipes/untura_venenosa.tres",
	"res://resources/recipes/untura_ignea.tres",
	"res://resources/recipes/untura_umbria.tres",
]
const _RECIPE_PATHS_MEDIANAS: Array[String] = [
	"res://resources/recipes/pocion_vida_t2_base.tres",
	"res://resources/recipes/pocion_vida_t2_1.tres",
	"res://resources/recipes/pocion_vida_t2_2.tres",
	"res://resources/recipes/pocion_vida_t2_3.tres",
	"res://resources/recipes/pocion_mana_t2_base.tres",
	"res://resources/recipes/pocion_mana_t2_1.tres",
	"res://resources/recipes/pocion_mana_t2_2.tres",
	"res://resources/recipes/pocion_mana_t2_3.tres",
	# EL ANTIDOTO. No cura ni da mana: corta el veneno que llevas y te deja inmune un rato (estado
	# Resguardo). Es el destino de las tres cosas que sueltan los bichos nuevos de los pisos 7-12 y
	# que si no se quedarian en mercancia -- y cada una va acompañada de su PLANTA, como el resto de
	# la boticaria.
	"res://resources/recipes/antidoto_base.tres",
	"res://resources/recipes/antidoto_1.tres",
	"res://resources/recipes/ponzona_ciempies.tres",
	"res://resources/recipes/ponzona_polilla.tres",
	"res://resources/recipes/untura_esporas.tres",
	"res://resources/recipes/untura_marea.tres",
	"res://resources/recipes/untura_icor.tres",
]

# RECETAS DE COCINA (el Cocinero del pueblo), por tiers como las de la boticaria. Ocho platos, uno
# por eje de juego, cada uno con su version T1 y T2.
#
# El T2 no se DESBLOQUEA con nada: pide carne/pescado/planta de los pisos 7+, asi que la receta se ve
# desde el primer dia y sencillamente no se puede cocinar hasta que bajas. Por eso no hay aqui un
# equivalente de medianas_desbloqueadas(): el gate es el ingrediente, y ademas asi el jugador ve a
# donde va la cosa.
const _RECIPE_PATHS_PLATOS_T1: Array[String] = [
	"res://resources/recipes/plato_kebab_rata.tres",
	"res://resources/recipes/plato_parrillada_jabali.tres",
	"res://resources/recipes/plato_gobio_sal.tres",
	"res://resources/recipes/plato_lubina_horno.tres",
	"res://resources/recipes/plato_sopa_setas.tres",
	"res://resources/recipes/plato_caldo_puerro.tres",
	"res://resources/recipes/plato_encurtidos_sal.tres",
	# EL DE LA SUERTE (🍀). No toca ninguna stat: toca lo que sueltan los bichos. Es el unico plato
	# que se nota FUERA de tu ficha, y por eso pide las dos setas (el que las junta ya ha rebuscado).
	"res://resources/recipes/plato_revuelto_setas.tres",
	# LOS DE FRUTA (22/09/2026): todo lo que piden se COMPRA en el mercadillo, y por eso duran la MITAD
	# (10 min; su 'turns' en el .tres): lo decidio el usuario, "no me puedes dar lo mismo por algo que he
	# tenido que recoger con mi esfuerzo que por algo que compro". El efecto es el de siempre; lo que se
	# paga es el rato.
	"res://resources/recipes/plato_macedonia.tres",
	"res://resources/recipes/plato_compota.tres",
	"res://resources/recipes/plato_tarta_manzana.tres",
]
const _RECIPE_PATHS_PLATOS_T2: Array[String] = [
	"res://resources/recipes/plato_kebab_bestia.tres",
	"res://resources/recipes/plato_parrillada_insecto.tres",
	"res://resources/recipes/plato_anguila_ajillo.tres",
	"res://resources/recipes/plato_bagre_guisado.tres",
	"res://resources/recipes/plato_crema_hongo.tres",
	"res://resources/recipes/plato_pure_tuberculo.tres",
	"res://resources/recipes/plato_encurtidos_hongo.tres",
	# El T2 de la suerte pide el ESPEJO ABISAL, el pez trofeo: la version buena de la fortuna te la
	# tienes que ganar con un golpe de fortuna. Es el gate mas duro de la cocina, a proposito.
	"res://resources/recipes/plato_espejo_sal.tres",
]

func recetas_cocina() -> Array:
	return _cargar_recetas(_RECIPE_PATHS_PLATOS_T1) + _cargar_recetas(_RECIPE_PATHS_PLATOS_T2)

func recetas_cocina_tier(tier: int) -> Array:
	return _cargar_recetas(_RECIPE_PATHS_PLATOS_T2 if tier >= 2 else _RECIPE_PATHS_PLATOS_T1)


# Las recetas se RECUERDAN por ruta: son plantillas fijas y un load() por receta en cada pregunta se notaba (la ficha
# de la boticaria preguntaba decenas de veces por repintado: ~15 ms). La lista que se devuelve es nueva cada vez.
var _recetas_cargadas: Dictionary = {}   # ruta -> Resource

func _cargar_recetas(rutas: Array) -> Array:
	var out: Array = []
	for ruta in rutas:
		var r: Resource = _recetas_cargadas.get(ruta)
		if r == null:
			r = load(ruta)
			if r != null:
				_recetas_cargadas[ruta] = r
		if r != null:
			out.append(r)
	return out

# Todas las recetas (compatibilidad): menores + medianas.
func recetas_boticaria() -> Array:
	return _cargar_recetas(_RECIPE_PATHS_MENORES) + _cargar_recetas(_RECIPE_PATHS_MEDIANAS)

# Las recetas de un TIER (1 = menores, 2 = medianas). Es lo que pinta el submenu.
func recetas_boticaria_tier(tier: int) -> Array:
	return _cargar_recetas(_RECIPE_PATHS_MEDIANAS if tier >= 2 else _RECIPE_PATHS_MENORES)

# ¿Se puede ver ya la categoria MEDIANAS (T2)? Se desbloquea al CONSEGUIR (haber visto) alguno de
# los materiales que piden sus recetas (baba profunda, moho de las simas...). Hasta entonces, ni
# aparece la pestaña: no tiene sentido enseñar recetas que no puedes ni empezar.
func medianas_desbloqueadas() -> bool:
	for r in _cargar_recetas(_RECIPE_PATHS_MEDIANAS):
		for ing in (r as RecipeData).ingredientes:
			if ing != null and ing.material != null and material_visto(ing.material as MaterialData):
				return true
	return false


# ============================================================
#  SOLTAR items de la bolsa al SUELO (se pueden recoger con F)
# ============================================================

# Suelta `cantidad` unidades EQUIVALENTES a `modelo` (mismo tipo/categoria/calidad) de la
# bolsa, dejandolas en el suelo junto al jugador. Devuelve cuantas solto.
const SOLTAR_DELANTE := 30.0   # px por delante de los pies
# delante = true: cae DELANTE de ti, a donde miras (la ruedita de cristales: es para cebar a un enemigo).
func soltar_item(modelo: Resource, cantidad: int, delante: bool = false) -> int:
	if modelo == null or cantidad <= 0:
		return 0
	var pnode := get_tree().get_first_node_in_group("player")
	if pnode == null:
		return 0
	var parent: Node = pnode.get_parent()
	if parent == null:
		return 0

	# UN SOLO MONTON EN EL SUELO (optimizacion 1A, 16/10): soltar 40 de cobre eran 40 nodos y, en multi, 40 viajes
	# al host; ahora es un drop con su cantidad (DropPickup.cantidad, el "x40" que pinta). Los CRISTALES no: siguen
	# cayendo de uno en uno, porque son cebo -- el slime se come UNO (ComerCristales) y un monton entero se lo
	# tragaria de golpe.
	var de_uno: bool = modelo is Cristal
	var soltados: int = 0
	while soltados < cantidad:
		var item: Resource = _sacar_de_bolsa(modelo)
		if item == null:
			break
		var n: int = 1
		if not de_uno:
			while soltados + n < cantidad and _sacar_de_bolsa(modelo) != null:
				n += 1
		# Pequeño offset aleatorio para que no queden todos apilados en el mismo pixel. Se
		# calcula AQUI (quien suelta) tambien en multi: la posicion viaja ya resuelta y ambas
		# maquinas ven el drop en el MISMO sitio.
		var pos: Vector2 = pnode.global_position + Vector2(
			randf_range(-18.0, 18.0), randf_range(-18.0, 18.0))
		if delante:
			var mira: Vector2 = pnode.get("_facing") if pnode.get("_facing") is Vector2 else Vector2.DOWN
			pos = pnode.global_position + mira.normalized() * SOLTAR_DELANTE + Vector2(
				randf_range(-6.0, 6.0), randf_range(-6.0, 6.0))
		# El suelo es de la sala. El drop lo planta Net en TODOS los mundos (el mio incluido) con su id de
		# red; aqui solo se saca de la bolsa.
		Net.suelo.solicitar_soltar(item, pos, n)
		soltados += n
	if soltados > 0:
		print("[bolsa] Sueltas %d x %s al suelo" % [soltados, _nombre_item(modelo)])
	return soltados


# Planta en el SUELO 'item' (n unidades iguales en un solo monton) en 'pos'. Sin sacarlo de ninguna bolsa: lo
# usa lo que sale de una pelea (las flechas que se recuperan). En multi lo reparte Net, como todo el suelo.
# 'lugar': el sitio donde cae, si no es el de esta maquina (en la sala: el piso de quien lo suelta, ver Net.suelo).
func soltar_en_suelo(item: Resource, pos: Vector2, n: int = 1, lugar: String = "") -> void:
	if item == null or n <= 0:
		return
	Net.suelo.solicitar_soltar(item, pos, n, lugar)


# Mete un item recogido del suelo en la bolsa, con su descubrimiento, su log y su aviso del
# HUD. Lo comparten la recogida local (player.gd, tecla F) y la concedida por red (Net): como
# solo corre en el proceso de QUIEN recoge, el aviso sale solo en su pantalla.
# n = cuantas iguales (un monton del suelo, DropPickup.cantidad): entran de golpe, sin un objeto por unidad.
# El n que traiga el propio item NO cuenta: manda el del monton del suelo.
func embolsar(item: Resource, n: int = 1) -> void:
	n = maxi(1, n)
	if item is MaterialItem:
		var m := item as MaterialItem
		m.n = n
		# POR EL EMBUDO, no a 'materiales' a pelo: el COMBUSTIBLE va a la carbonera. Ahora que el
		# carbon se puede soltar para pasarselo a un compañero, recogerlo por aqui lo metia en la
		# bolsa -donde pesa, se guarda en el almacen y el farolillo no lo encuentra-, o sea que darle
		# carbon a alguien se lo convertia en otra cosa.
		guardar_material(m)
		descubrir(m.data)
		print("Recoges: ", n, " x ", m.nombre(), " (", m.calidad_texto(), "). Total materiales: ",
			bolsa.total())
		_aviso_recogida(m.nombre(), n, m.calidad_texto())
	elif item is Cristal:
		var c := item as Cristal
		cristales.anadir(c, n)
		print("Recoges: ", n, " x Cristal Cat ", c.categoria, " (", c.calidad_texto(),
			"). Total cristales: ", cristales.total())
		_aviso_recogida("Cristal T%d" % c.categoria, n, c.calidad_texto())
	elif item is ConsumableData:
		# Por el mismo embudo que las compra la tienda: es un contador, no una lista.
		var cd := item as ConsumableData
		# Si era un libro ya leido, add_consumable lo ha vendido y YA ha avisado el: aqui no se vuelve
		# a avisar, o saldrian dos carteles seguidos diciendo cosas distintas del mismo objeto.
		if add_consumable(cd, n) > 0:
			return
		print("Recoges: ", n, " x ", cd.nombre, ". Total consumibles: ", consumibles_total())
		_aviso_recogida(cd.nombre, n, "")


# Saca de la bolsa UNA unidad equivalente al modelo (y la devuelve). null si no queda.
func _sacar_de_bolsa(modelo: Resource) -> Resource:
	if modelo is Cristal:
		var c: Resource = cristales.sacar_uno(modelo)
		if c != null:
			return c
	elif modelo is MaterialItem:
		var mm := modelo as MaterialItem
		var m: Resource = bolsa.sacar_uno(mm)
		if m != null:
			return m
		# Y LA CARBONERA, que es otro saco. El carbon vive fuera de 'materiales' (no pesa, no va al
		# almacen: ver la nota de Game.carbon), asi que mirando solo ahi arriba soltar un carbon
		# devolvia 0 EN SILENCIO -- no habia ningun filtro que lo prohibiera, simplemente no se le
		# buscaba donde esta. Al recogerlo, guardar_material() ya lo devuelve solo a la carbonera.
		var c2: Resource = carbonera.sacar_uno(mm)
		if c2 != null:
			return c2
	elif modelo is ConsumableData:
		# LAS POCIONES NO SON ITEMS: la bolsa las lleva como un contador por .tres
		# (Game.consumables), asi que aqui no hay nada que "sacar" de un array -- se resta una y se
		# devuelve el PROPIO recurso, que es lo unico que hace falta para saber que hay en el suelo.
		# Como el .tres es compartido, el pickup no puede guardar estado por unidad; tampoco lo
		# necesita.
		var cd := modelo as ConsumableData
		# Si era el ultimo cebo puesto, quitar_consumible ya lo saca del anzuelo.
		if quitar_consumible(cd, 1) <= 0:
			return null
		return cd
	return null


# Nombre legible de un item de bolsa (para logs / UI).
func _nombre_item(item: Resource) -> String:
	if item is Cristal:
		var c := item as Cristal
		return "Cristal de categoría %d (%s)" % [c.categoria, c.calidad_texto()]
	if item is MaterialItem:
		var m := item as MaterialItem
		return "%s (%s)" % [m.nombre(), m.calidad_texto()]
	if item is ConsumableData:
		return (item as ConsumableData).nombre
	return "?"

# Multiplicador de velocidad por sobrecarga (1.0 = normal). Baja cuanto mas te pasas del umbral,
# hasta un suelo (1 - overload_max_penalty). NO es lineal: ver OVERLOAD_CURVA arriba, con la tabla.
func overload_speed_factor() -> float:
	var over: float = ratio_carga() - overload_threshold
	if over <= 0.0:
		return 1.0
	var t: float = clampf(over / maxf(0.001, overload_rango), 0.0, 1.0)
	return 1.0 - overload_max_penalty * pow(t, OVERLOAD_CURVA)


# Cuanto acelera (o frena) el andar la AGILIDAD del que va en cabeza. El grupo se mueve al paso del
# que lleva delante, asi que cambiar de lider (teclas 1/2/3) tambien se nota fuera del combate:
# mandar delante al agil es ir mas rapido, y al tanque acorazado es ir mas lento (eso ya lo hace
# armor_speed_mult por su lado).
#
# Va sobre el TOTAL acumulado (oculto) y no sobre el visible, por lo mismo que el aguante y la
# carga: el visible vuelve a 0 al subir de nivel y te quedarias mas lento por ascender.
#
# CADA PISO PIDE MAS. Antes esto era un +20% fijo medido contra 999, o sea que se corria igual en el
# piso 1 que en el 20 y bajar salia gratis. Ahora la profundidad mueve DOS listones:
#
#   mult = 1.00 + AGILIDAD_VEL_MAX  * min(agi / alto(piso), 1)          <- el BONUS
#               - AGILIDAD_VEL_PENAL * (1 - min(agi / esperada(piso), 1)) <- la PENALIZACION
#
# Las dos curvas son INDEPENDIENTES a proposito. Si compartieran escala (un solo liston donde abajo
# es -20% y arriba +50%), con Agilidad 0 estarias penalizado hasta en el piso 1, y ahi todavia no
# has tenido ocasion de entrenar nada. Separadas, 'esperada' es lo que se da por hecho que llevas a
# ese piso (30 en el primero: se consigue corriendo un rato) y 'alto' es la meta que da la punta.
#
# El multiplicador queda entre x0.80 y x1.30. Corriendo eso es 136 - 221 px/s, y los que persiguen
# van a 56-220: por debajo del liston te cazan, cumpliendolo no te alcanza ninguno. Ese es el
# punto — la Agilidad decide si puedes huir, y para quien la ignore esta el sigilo (Ctrl).
#
# El techo del bonus bajo de +50% a +30% (y walk_speed de 120 a 100) porque la banda de arriba se
# habia desbocado: a 306-330 px/s no habia bicho que te rozara y huir era gratis, asi que la
# dificultad de la fuga (huida_dificultad_mult) se quedaba siempre en su suelo.
#
# EXCEPCION DELIBERADA: el ACECHADOR (176-220). Contra su tirada alta el margen es de 1 px/s, o sea
# que aunque cumplas el liston no lo sueltas corriendo en ningun tiempo util. Es a proposito: es el
# bicho que TIENE que ponerte en apuros, y la respuesta a el no es correr mas, es el sigilo (Ctrl)
# o pelear. Si algun dia se quiere que vuelva a ser esquivable, su move_speed_max es el mando.
const AGILIDAD_VEL_MAX := 0.30    # techo del bonus (Agilidad >= alto(piso))
const AGILIDAD_VEL_PENAL := 0.20  # suelo del castigo (Agilidad 0 frente a esperada(piso))

# El liston ESPERADO, lineal por piso como la franja de habilidades de los enemigos
# (enemy_ability_sum_band): constantes nombradas, no una curva que haya que adivinar.
const AGI_ESPERADA_F1 := 30.0     # lo que se da por hecho en el piso 1
const AGI_ESPERADA_STEP := 57.0   # ~660 al piso 12, el ultimo antes de la franja T3

# ...mas un ESCALON al cambiar de nivel. Cada guardian de nivel (el del piso 12 desbloquea el Nv2,
# el del 24 el Nv3, el del 36 el Nv4) te da un ascenso, y ascender INFLA tus stats internas un
# NIVEL_SPIKE (ver subir_nivel): si el liston no lo acusara, el primer piso de cada franja seria de
# golpe mas facil que el anterior. Se reutiliza NIVEL_SPIKE a proposito: si algun dia se toca, esto
# se mueve solo.
#
# El escalon se SUMA una vez y la pendiente vuelve a AGI_ESPERADA_STEP. NO se multiplica la recta
# entera por 1.10^ascensos: eso encarecia tambien la pendiente (57 -> 63 -> 69 por piso) y el liston
# se despegaba del jugador piso a piso, cuando lo unico que hay que compensar es el salto puntual
# del ascenso. El corte cae DESPUES del guardian: el 12 va sin escalon (aun no lo has matado) y el
# 13 ya lo lleva; el 24 tampoco y el 25 si.
const PISOS_POR_NIVEL := 12

func _ascensos_del_piso(piso: int) -> int:
	return (maxi(1, piso) - 1) / PISOS_POR_NIVEL

# Los dos DELTAS: cuantos PUNTOS de Agilidad por encima del liston hay que ir para el +50%, y
# cuantos por debajo para comerse el -20% entero. Son distancias en puntos, no porcentajes, asi que
# valen igual en el piso 1 que en el 36.
#
# Deltas DISTINTOS a proposito: el castigo esta cerca (150) y el premio lejos (250). Asi cada punto
# de Agilidad que subes cunde — te aleja del castigo antes de acercarte al premio — y la velocidad
# maxima cuesta de verdad. Con los dos a 150 el tope se tocaba demasiado facil.
#
# El liston alto NO es una recta propia: con su propia pendiente pedia ~1500 de Agilidad al piso 12,
# que es de otro planeta (la Agilidad solo sube corriendo cerca de bichos y nadie la entrena en
# exclusiva). Como delta sobre lo esperado, la punta es ir unos pisos por delante: se gana
# entrenando y se pierde si dejas de hacerlo al bajar.
const AGI_ALTO_DELTA := 250.0    # +250 sobre lo esperado = +30% (el techo, AGILIDAD_VEL_MAX)
const AGI_PENAL_DELTA := 150.0   # -150 por debajo = -20%

# 'piso' < 0 = el actual. current_floor vuelve a 1 al salir al pueblo, asi que alli se usa el
# liston del piso 1 sin tener que mirar en que escena estamos.
func agilidad_alto_piso(piso: int = -1) -> float:
	return agilidad_esperada_piso(piso) + AGI_ALTO_DELTA

func agilidad_esperada_piso(piso: int = -1) -> float:
	var f: int = maxi(1, current_floor if piso < 0 else piso)
	# Un escalon por cada guardian de nivel ya superado: el NIVEL_SPIKE de lo que pedia el liston
	# EN EL PISO DE ESE GUARDIAN. Se acumulan (el del 24 se calcula ya con el del 12 encima), pero
	# entre escalon y escalon la recta sube su AGI_ESPERADA_STEP de siempre.
	var extra: float = 0.0
	for i in _ascensos_del_piso(f):
		var pg: int = (i + 1) * PISOS_POR_NIVEL   # piso donde estaba ese guardian
		extra += NIVEL_SPIKE * (AGI_ESPERADA_F1 + AGI_ESPERADA_STEP * float(pg - 1) + extra)
	return AGI_ESPERADA_F1 + AGI_ESPERADA_STEP * float(f - 1) + extra

# 'pj' = de QUIEN sale el paso (null = el lider, que es quien manda cuando el grupo va entero). Si
# alguien va sin fuelle, player.gd pasa a ESE: el que se arrastra impone su ritmo, no el de cabeza.
func agilidad_speed_mult(pj: PersonajeData = null, piso: int = -1) -> float:
	# La CONSOLIDADA, con el plato de Agilidad puesto: andar mas rapido es un efecto, y los efectos
	# esperan al altar (ver stat_consolidado_eff). Iba con la interna, asi que la excelia sin
	# consolidar ya te aceleraba.
	var agi: float = stat_consolidado_eff("agilidad", pj)
	var esperada: float = agilidad_esperada_piso(piso)
	# Todo se mide en PUNTOS de distancia al liston, nunca en porcentaje: 150 por encima es el
	# +50%, 150 por debajo es el -20%, y da igual el piso en el que estes. En porcentaje pasaba lo
	# de siempre con los numeros grandes — faltarte 272 puntos en el piso 36 costaba lo mismo que
	# faltarte 34 en el piso 6 (un -2%), asi que ir cada vez mas justo no se notaba en nada.
	var bonus: float = AGILIDAD_VEL_MAX * clampf((agi - esperada) / AGI_ALTO_DELTA, 0.0, 1.0)
	var penal: float = AGILIDAD_VEL_PENAL * clampf((esperada - agi) / AGI_PENAL_DELTA, 0.0, 1.0)
	return 1.0 + bonus - penal


# --- Subida de habilidades ---

# Suma una ganancia al INTERNO de una habilidad, con rendimientos decrecientes.
# max_reto = tope del reto para ESTA ganancia. Por defecto RETO_MAX (8, el de
# Destreza); las stats fisicas pasan RETO_MAX_FISICO (5) para no dispararse.
#
# El factor decreciente mira el PROGRESO DE ESTE NIVEL (interno - base_nivel), no el total de por
# vida: cada nivel vuelve a empezar su curva de aprendizaje igual que vuelve a empezar el rango
# visible. Ver el bloque de ABILITY_CAP arriba para el porque completo. Lo que SE SUMA sigue siendo
# el interno de por vida: esa es la fuente de verdad (la leen reto(), stat_total() y la recoleccion).
# 'pj' = QUIEN entrena (null = el lider). En el combate en grupo cada uno entrena LO SUYO: el que
# pega sube su Fuerza y el que encaja el golpe su Resistencia, aunque no sea el que llevas delante.
# Sin el parametro, todo lo que hicieran los companeros engordaria la ficha del lider.
# EL RITMO AL QUE SE APRENDE, segun lo que llevas avanzado EN ESTE NIVEL. Publica y en su propia
# funcion porque la usan dos sitios que tienen que decir LO MISMO: ganar() (que es quien la aplica) y
# cualquier herramienta que quiera dibujar la curva para calibrarla.
#
# Dos tramos que empalman sin escalon (ver DIMINISH_FIN):
#   0 .. x_suelo   la curva de siempre, (1 - x)^POWER, de 1.00 hasta DIMINISH_FLOOR
#   x_suelo .. 1   recta desde DIMINISH_FLOOR hasta DIMINISH_FIN: el tramo de rango S se gana
func diminish_factor(del_nivel: float) -> float:
	var x: float = clampf(del_nivel / ABILITY_CAP, 0.0, 1.0)
	# DONDE EMPALMAN, calculado y no a ojo: el punto en que (1 - x)^POWER vale exactamente el suelo.
	# Sacandolo de las propias constantes, tocar FLOOR o POWER no puede abrir un escalon por descuido.
	var x_suelo: float = 1.0 - pow(DIMINISH_FLOOR, 1.0 / DIMINISH_POWER)
	if x <= x_suelo:
		return pow(1.0 - x, DIMINISH_POWER)
	return lerpf(DIMINISH_FLOOR, DIMINISH_FIN, (x - x_suelo) / maxf(1.0 - x_suelo, 0.0001))


# EL PODER DEL PISO: la mitad de la franja de habilidades de sus enemigos. Es el "contra que" de lo que
# no tiene un enemigo delante (la oscuridad, un veneno que sigue mordiendo): un piso hondo enseña mas.
func poder_piso(piso: int = -1) -> float:
	var b: Vector2 = enemy_ability_sum_band(current_floor if piso < 0 else piso)
	return (b.x + b.y) * 0.5


# (1) Un golpe MAGICO encajado. dmg_bruto = SIN mitigar, como la Resistencia: lo que enseña es la
# fuerza de lo que paras. Mismo peso del golpe que ella (dmg_mult entre x0,5 y x2).
func ganar_voluntad_golpe_magico(reto_val: float, dmg_bruto: float, vida_max: float, pj: PersonajeData) -> void:
	var dmg_mult: float = clampf(dmg_bruto / maxf(1.0, vida_max * 0.1), 0.5, 2.0)
	ganar("voluntad", reto_val * dmg_mult, GAIN_VOLUNTAD_GOLPE_MAGICO, RETO_MAX_FISICO, pj)


# (1b) PARAR MAGIA DEFENDIENDO (17/11, su decision: «bloquear magia deberia subir voluntad»). El espejo de la Resistencia
# por bloquear un golpe fisico: el reto por lo que bloqueas, que contra la magia es la parte de tu bloqueo que vale
# (Combatant.defend_bloqueo_magia). 'aggro_mult' = el mismo reparto por aggro que la Resistencia.
func ganar_voluntad_bloqueo_magico(reto_val: float, c: Combatant, aggro_mult: float, pj: PersonajeData) -> void:
	ganar("voluntad", reto_val * c.defend_block * c.defend_bloqueo_magia, GAIN_VOLUNTAD_BLOQUEO * aggro_mult,
		RETO_MAX_FISICO, pj)


# (2) Un estado que un enemigo intenta meterte (ver Combatant.anotar_intento_estado).
func ganar_voluntad_estado(poder_enemigo: float, nivel_enemigo: int, id: int, entro: bool,
		pj: PersonajeData) -> void:
	var base: float = GAIN_VOLUNTAD_ESTADO * (VOLUNTAD_ESTADO_ENTRA if entro else 1.0)
	ganar("voluntad", reto(poder_enemigo, nivel_enemigo, pj), base, RETO_MAX_FISICO, pj)


# (3) Un tick de daño en el tiempo. Pesa como un golpe (x0,5 a x2 segun lo que muerde contra tu vida)
# y el reto es el del PISO: el veneno ya no sabe quien te lo puso.
func ganar_voluntad_dot(dmg: float, vida_max: float, pj: PersonajeData) -> void:
	var peso: float = clampf(dmg / maxf(1.0, vida_max * 0.1), 0.5, 2.0)
	ganar("voluntad", reto(poder_piso(), 1, pj) * peso, GAIN_VOLUNTAD_DOT, RETO_MAX_FISICO, pj)


# (4) Un tramo andado a oscuras. 'oscuridad' 0..1 = lo que le falta a tu luz para el corro maximo.
func ganar_voluntad_oscuridad(oscuridad: float, pj: PersonajeData) -> void:
	if oscuridad <= 0.0:
		return
	ganar("voluntad", reto(poder_piso(), 1, pj), GAIN_VOLUNTAD_OSCURIDAD * oscuridad, RETO_MAX_FISICO, pj)


# Lo que te falta de luz, de 0 (corro al maximo) a 1 (el suelo duro: sin farolillo o sin llama).
func oscuridad_actual() -> float:
	var minimo: float = Vision.RADIO_MINIMO
	var tope: float = Lampara.RADIO_TOPE
	return clampf(1.0 - (radio_lampara() - minimo) / maxf(tope - minimo, 0.001), 0.0, 1.0)


func ganar(abil: String, reto_val: float, base: float, max_reto: float = RETO_MAX,
		pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else lider()
	p.asegurar_stats()
	if not p.ability_internal.has(abil):
		return
	var interno: float = p.ability_internal[abil]
	var del_nivel: float = maxf(0.0, interno - float(p.ability_base_nivel[abil]))
	var factor: float = diminish_factor(del_nivel)
	var gain: float = base * clampf(reto_val, 0.0, max_reto) * factor * desarrollo_gain_mult(abil, p)
	p.ability_internal[abil] = interno + gain
	if desglose_excelia:
		# LOS TRES FACTORES POR SEPARADO, que es lo unico que deja distinguir "esto es un bug" de
		# "esto es la curva". Un encargo de 8 horas que paga +1 de Fuerza puede ser cualquiera de las
		# dos cosas, y desde fuera se ven igual: la base es la que es, pero el reto la multiplica por
		# 0.3 y los rendimientos decrecientes por otro 0.1, y el resultado son 20 puntos convertidos
		# en uno. Sin verlo escrito no hay forma de saber cual de los dos numeros hay que mover.
		print("[excelia] %s · %s: base %.2f × reto %.2f × dimin %.2f × desarrollo %.2f = +%.3f" % [
			p.nombre, abil, base, clampf(reto_val, 0.0, max_reto), factor,
			desarrollo_gain_mult(abil, p), gain])

# La excelia de UN GOLPE DE ARMA: entrena la stat con la que escala esa arma (WeaponData.escala_destreza).
# Cuerpo a cuerpo, toda a la Fuerza como siempre; el arco, a la Destreza; la ballesta, mitad y mitad. Se
# reparte la BASE y no el reto, para que el tope del reto pese igual en las dos.
func ganar_golpe(reto_val: float, pj: PersonajeData, c: Combatant) -> void:
	var w: float = c.escala_des if c != null else 0.0
	if w < 1.0:
		ganar("fuerza", reto_val, GAIN_FUERZA_ATAQUE * (1.0 - w), RETO_MAX_FISICO, pj)
	if w > 0.0:
		ganar("destreza", reto_val, GAIN_FUERZA_ATAQUE * w, RETO_MAX_FISICO, pj)

# ¿Se imprime el desglose de cada ganancia de excelia? Lo enciende la tecla de dev del panel (y las
# herramientas de balance). Apagado por defecto: en combate esto son varias lineas por golpe.
var desglose_excelia: bool = false


# Fraccion de la excelia de un MINIJUEGO DE RECOLECCION que se llevan los que NO lo estan jugando.
# Ver ganar_recoleccion.
const RECO_REPARTO_GRUPO := 0.4

# Excelia de los CUATRO minijuegos de recoleccion (extraccion, mineria, herboristeria, talado).
# Es la unica ganancia del juego que se dispara fuera del combate, y hasta el 29/07 se la quedaba
# ENTERA el lider, porque es el que maneja el pico: en el playtest eso hacia que el que llevabas
# delante se despegara del resto sin remedio (una tala vale como ~16 fugas, y el de detras no veia
# ni una). Cambiar de lider a mano para repartirlo no es jugar, es contabilidad.
#
# Ahora lo cobra el GRUPO, pero NO por igual: el que trabaja se lleva la parte entera y los demas
# una fraccion (RECO_REPARTO_GRUPO). Es la version honesta del reparto: mirar como talan enseña
# algo —vas con ellos, cargas la madera, haces el relevo— pero no lo mismo que dar los hachazos.
# El reto y los rendimientos decrecientes se calculan por persona dentro de ganar(), asi que al mas
# flojo del grupo la misma veta le sigue enseñando mas.
#
# 'progreso' = cuanto de la tarea llegaste a completar (0..1: aciertos / los que hacian falta), y
# 'logrado' = si te llevaste la pieza. Hasta el 29/07 la ganancia NO miraba tus aciertos en absoluto:
#   - talado, mineria y herboristeria pagaban el 100% pasara lo que pasara, asi que plantarse en un
#     arbol duro y fallar los tres tiempos a proposito rendia lo mismo que talarlo entero. Farmeo
#     gratis, y ademas hacia que jugar bien el minijuego no valiera nada en excelia.
#   - la extraccion hacia lo contrario y no pagaba NADA al fallar, asi que un cristal de tier alto
#     que se te rompia en la ultima pulsacion no enseñaba nada pese a ser lo mas dificil que habias
#     hecho en toda la partida.
# Ahora las cuatro van igual: si lo LOGRAS cobras entero, y si fallas cobras la parte que hiciste.
# Nueve hachazos y clavas siete = el 78%, aunque el tronco se raje. Fallar de entrada = nada.
func ganar_recoleccion(abil: String, reto_val: float, base: float, max_reto: float = RETO_MAX,
		progreso: float = 1.0, logrado: bool = true) -> void:
	var parte: float = 1.0 if logrado else clampf(progreso, 0.0, 1.0)
	if parte <= 0.0:
		return
	var quien: PersonajeData = lider()   # el que juega el minijuego es siempre el que va delante
	for pj in party:
		var suyo: float = base if pj == quien else base * RECO_REPARTO_GRUPO
		ganar(abil, reto_val, suyo * parte, max_reto, pj)

# Poder del jugador DE POR VIDA (suma de los totales ocultos) con un suelo para no dividir por 0.
# Es el baremo contra el contenido de niveles ANTERIORES: no se resetea al ascender y ademas crece
# un NIVEL_SPIKE extra en cada ascenso (ver subir_nivel), asi que lo viejo se hunde mas con cada
# nivel que subes. Sin exploit de farmear piso 1.
func poder_jugador_eff(pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else lider()
	var suma: float = float(stat_total("fuerza", p) + stat_total("resistencia", p)
		+ stat_total("destreza", p) + stat_total("agilidad", p) + stat_total("magia", p))
	return maxf(suma, PODER_JUGADOR_SUELO)

# Poder del jugador PUESTO: lo mismo, pero sobre lo CONSOLIDADO en el altar. Es "lo fuerte que es
# hoy", que es otra magnitud que "lo que ha vivido" y por eso son dos funciones y no un flag —el
# mismo motivo por el que stat_total y stat_consolidado van separadas.
#
# Quien mide DIFICULTAD (reto, excelia, recoleccion) tiene que seguir usando poder_jugador_eff: ahi
# cuenta todo lo vivido y da igual que hayas descansado. Quien mide FUERZA (el Poder de la ficha, el
# desenlace de un encargo) tiene que usar esta: la excelia sin consolidar NO pelea, porque las stats
# que pelean salen de ability_consolidado (ver _derivar_visible).
#
# Sin esto se colaba por partida doble: cuatro personajes de nivel 1 con las stats visibles a 0 y el
# mismo equipo salian con Poder 33 y 68 segun quien volviera de un encargo, y esa excelia pendiente
# ademas les ganaba el encargo siguiente sin haber pasado por el altar.
func poder_jugador_puesto(pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else lider()
	var suma: float = float(stat_consolidado("fuerza", p) + stat_consolidado("resistencia", p)
		+ stat_consolidado("destreza", p) + stat_consolidado("agilidad", p)
		+ stat_consolidado("magia", p))
	return maxf(suma, PODER_JUGADOR_SUELO)

# Poder del jugador EN ESTE NIVEL: suma del progreso desde el ultimo ascenso. Es el baremo contra el
# contenido de TU nivel o superior — cada nivel es su propia arena y arranca en cero, asi que recien
# ascendido el contenido nuevo te mide como a un novato (y te entrena como a uno).
func poder_jugador_nivel(pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else lider()
	var suma: float = 0.0
	for s in Abilities.NOMBRES_PODER:
		suma += maxf(0.0, float(p.ability_internal.get(s, 0.0)) - float(p.ability_base_nivel.get(s, 0.0)))
	return maxf(suma, PODER_JUGADOR_SUELO)

# Dificultad relativa: enemigo/accion facil respecto a ti = poco.
#
# El DENOMINADOR depende del TIER del bicho (EnemyData.level, que ya existia y viaja al Combatant;
# hoy todos los enemigos son de nivel 1):
#   - nivel_enemigo >= tu nivel -> te mides por lo que llevas andado EN ESTE NIVEL.
#   - nivel_enemigo <  tu nivel -> te mides por el acumulado de por vida, que es enorme: el
#     contenido que ya superaste deja de entrenarte, y cada ascenso lo hunde un poco mas.
#
# A NIVEL 1 los dos denominadores son IDENTICOS por construccion (ability_base_nivel vale 0), asi
# que esto no rebalancea nada de la partida actual: solo despierta al ascender.
func reto(poder_enemigo: float, nivel_enemigo: int = 1, pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else lider()
	var denom: float = poder_jugador_nivel(p) if nivel_enemigo >= p.level else poder_jugador_eff(p)
	return clampf(poder_enemigo / denom, 0.0, RETO_MAX)

# Reto RELATIVO A UNA STAT concreta (no al poder TOTAL): deja subir una habilidad rezagada aunque
# el resto ya sean altas. Lo usa la MAGIA: el primer grimorio llega tarde (ya no se compra; lo dan
# el maestro y los cofres), cuando ya tienes cuerpo, asi que con el reto por poder total la magia
# arrancaba a 0 y nunca despegaba. Con esto,
# una magia baja entrena rapido hasta ponerse a la altura del piso que farmeas y se frena sola
# despues (para subir mas hacen falta pisos mas profundos: mismo techo por piso que cualquier stat,
# no es exploit). Mismo criterio de denominador que reto(), pero con la stat suelta.
func reto_stat(poder_enemigo: float, stat: String, nivel_enemigo: int = 1,
		pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else lider()
	p.asegurar_stats()
	var s: float = float(stat_total(stat, p))
	if nivel_enemigo >= p.level:
		s = maxf(0.0, float(p.ability_internal[stat]) - float(p.ability_base_nivel[stat]))
	return clampf(poder_enemigo / maxf(s, PODER_JUGADOR_SUELO), 0.0, RETO_MAX)


# FORMA DE LA CURVA de aprendizaje de los MINIJUEGOS (extraccion, mineria, herboristeria).
# La comparten las tres para que compararlas sea honesto: si una diera mas por la forma de
# su curva y no por su ganancia base, tunear el reparto seria imposible.
#   - reto <= pivote: curva ^2 que HUNDE lo facil (un experto sacando de una veta de piso 1
#     no aprende nada; es trabajo, no entrenamiento).
#   - reto  > pivote: SIGUE subiendo (lineal, comprimido por slope) hasta el tope. Meterte
#     con algo muy por encima de ti enseña de verdad, y no se queda capado.
func curva_reto(reto_bruto: float, pivote: float, slope: float, tope: float) -> float:
	var d: float
	if reto_bruto <= pivote:
		d = reto_bruto * reto_bruto / pivote
	else:
		d = pivote + (reto_bruto - pivote) * slope
	return clampf(d, 0.0, tope)

# "Actualizar estado" (altar / tu dios): CONSOLIDA lo interno y lo aplica a lo VISIBLE. El VISIBLE
# es el progreso de ESTE nivel = consolidado - base_nivel (tras subir de nivel arranca en 0/rango I
# aunque el total oculto siga alto). Recoleccion y reto NO usan esto: usan el total (stat_total()).
#
# Consolidar es lo que HACE el altar, y por eso vive en su propia funcion aparte de derivar: cargar
# la partida tiene que derivar (poner las player_* a partir de lo que ya estaba consolidado) SIN
# consolidar, o descansar seria gratis con solo guardar y volver a entrar.
# Devuelve lo que ha SALIDO A LA LUZ al actualizar, para que el altar pueda cantarlo:
#   {"pasivas": [dict de PASIVAS_RNG...], "desarrollos": [[nombre, rango_antes, rango_despues]...]}
# Las dos cosas ya pasaban aqui dentro; lo unico nuevo es que se cuentan. Actualizar el estado es
# EL momento en que te enteras de lo que ha cambiado en ti, asi que todo lo que cambia se lista.
func actualizar_estado(pj: PersonajeData = null) -> Dictionary:
	var p: PersonajeData = pj if pj != null else lider()
	var rangos_antes: Dictionary = p.desarrollos_rango.duplicate()
	p.asegurar_stats()
	for s in p.ability_internal:
		p.ability_consolidado[s] = p.ability_internal[s]
	_derivar_visible(p)   # de paso sube el rango de los desarrollos cuyo contador ya llega
	var pasivas: Array = consolidar_pasivas(p)
	print("=== ESTADO ACTUALIZADO: ", p.nombre, " (Nv ", p.level, ") ===  F:", p.fuerza,
		" R:", p.resistencia, " D:", p.destreza, " A:", p.agilidad, " M:", p.magia, " V:", p.voluntad)
	return {"pasivas": pasivas, "desarrollos": _desarrollos_subidos(p, rangos_antes)}


# Que desarrollos han subido de rango en esta consolidacion. Va por el CATALOGO y no por las claves
# del dict para que el orden sea siempre el mismo (el de DESARROLLOS), no el de insercion.
func _desarrollos_subidos(p: PersonajeData, antes: Dictionary) -> Array:
	var out: Array = []
	for d in DESARROLLOS:
		var id: String = str(d["id"])
		var r_antes: int = int(antes.get(id, 0))
		var r_hoy: int = int(p.desarrollos_rango.get(id, 0))
		if r_hoy > r_antes:
			out.append([str(d["nombre"]), r_antes, r_hoy])
	return out

# DESCANSAR de verdad: en el altar consolida TODO EL GRUPO, no solo al que va delante. Los tres
# bajan y los tres se cansan, asi que los tres descansan: si solo consolidara el lider, tendrias
# que ir cambiando de cabeza y volver a pulsar para no dejarte a nadie la excelia colgando.
func actualizar_estado_grupo() -> void:
	actualizar_estado_de(party)

# Consolida a QUIEN LE DIGAS. Existe aparte de actualizar_estado_grupo porque los ENCARGOS dan
# excelia a gente que NO baja contigo, y hasta que no se consolida no se ve en ningun sitio: el
# altar tiene que poder llegar tambien al banquillo.
func actualizar_estado_de(grupo: Array) -> void:
	for pj in grupo:
		if pj is PersonajeData:
			actualizar_estado(pj as PersonajeData)

# ¿Tiene algo SIN CONSOLIDAR? Es lo que decide la marca ambar de la pestaña del altar: si no, la
# excelia de un encargo se queda invisible y el jugador no sabe ni que tiene que pasarse por aqui.
func tiene_pendiente(pj: PersonajeData) -> bool:
	if pj == null:
		return false
	for s in pj.ability_internal:
		if float(pj.ability_internal[s]) - float(pj.ability_consolidado.get(s, 0.0)) > 0.005:
			return true
	return false

# Pone las stats visibles a partir de lo CONSOLIDADO. No consolida nada: es solo la lectura.
func _derivar_visible(pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else lider()
	p.asegurar_stats()
	p.fuerza = _visible_nivel("fuerza", p)
	p.resistencia = _visible_nivel("resistencia", p)
	p.destreza = _visible_nivel("destreza", p)
	p.agilidad = _visible_nivel("agilidad", p)
	p.magia = _visible_nivel("magia", p)
	p.voluntad = _visible_nivel("voluntad", p)
	_subir_rangos_desarrollo(p)   # los desarrollos elegidos suben de rango si su contador ya llega

# Progreso VISIBLE de este nivel para una habilidad (consolidado - base del nivel, minimo 0).
# Lee lo CONSOLIDADO y no el interno a proposito: la excelia ganada desde el ultimo altar esta
# pendiente hasta que descanses.
func _visible_nivel(s: String, pj: PersonajeData = null) -> int:
	var p: PersonajeData = pj if pj != null else lider()
	# CAPADO A 999, que es el tope de verdad y no una forma de hablar: la escala visible ES la de las
	# letras (900-999 = S, ver Abilities.rango), asi que un 1024 no tiene rango que enseñar -- salia
	# como S igualmente porque rango() capa por su cuenta, y la ficha cantaba un numero imposible.
	#
	# Aqui solo se capa lo VISIBLE. El interno sigue creciendo sin tope a proposito: es el total de
	# por vida y es la fuente de verdad del reto y de la excelia (ver stat_total), asi que capar ahi
	# haria que al llegar al tope de un nivel dejaras de "saber mas" para lo que viene despues.
	return clampi(floori(float(p.ability_consolidado[s]) - float(p.ability_base_nivel[s])),
		0, int(ABILITY_CAP))

# TOTAL acumulado (oculto) de una habilidad: el interno, lo ganado hasta el ultimo golpe, este o no
# consolidado. Es la de RETO y EXCELIA, y SOLO esa — lo que mide cuanto te queda por aprender.
#
# Va SIN los estados a proposito, y por eso no tiene gemela con plato: si la comida entrara aqui, un
# plato te bajaria el reto (menos excelia) o te subiria el poder del numerador. Comer tiene que
# facilitarte la accion, no cambiar lo que aprendes de ella. Mismo aviso en Combatant (_hab_mult).
# Para armar un minijuego o cualquier otro EFECTO, la que toca es stat_consolidado_eff.
func stat_total(s: String, pj: PersonajeData = null) -> int:
	var p: PersonajeData = pj if pj != null else lider()
	return floori(float(p.ability_internal.get(s, 0.0)))

# CONSOLIDADO de una habilidad: lo que quedo fijado en el ULTIMO altar. A diferencia de
# stat_total (el interno oculto, que crece con cada golpe), esto solo cambia al descansar. Y a
# diferencia del VISIBLE (consolidado - base_nivel, que cae a 0 al subir de nivel), NO se resetea:
# por eso sirve para magnitudes que deben crecer solo al consolidar pero sin desplomarse al ascender.
# EL AGUANTE MAXIMO (= la energia maxima con la que entras a pelear), de lo CONSOLIDADO (ver player._calc_max_aguante).
# UNA SOLA COPIA (23/11): antes las constantes vivian en el jugador y el simulador las copiaba; y como sus personajes no
# tenian consolidado, entraban siempre con 100 (en el juego ~175 al final del nivel 1).
const AGUANTE_BASE := 100.0
const AGUANTE_POR_RESISTENCIA := 0.075   # (bajado: la energia ya la gastan habilidades)
const AGUANTE_POR_AGILIDAD := 0.025

func max_aguante_de(pj: PersonajeData = null) -> float:
	return AGUANTE_BASE + stat_consolidado("resistencia", pj) * AGUANTE_POR_RESISTENCIA \
		+ stat_consolidado("agilidad", pj) * AGUANTE_POR_AGILIDAD


func stat_consolidado(s: String, pj: PersonajeData = null) -> int:
	var p: PersonajeData = pj if pj != null else lider()
	return floori(float(p.ability_consolidado.get(s, 0.0)))

# LA STAT DE EFECTO FUERA DE COMBATE: el consolidado con los estados encima (el 10% del plato).
# Es la que arma los minijuegos, los oficios, cuanto cargas, cuanto aguantas y como de rapido andas
# — todo lo que se hace CON el cuerpo. Hermana de abilities_eff_de, que es la de DENTRO del combate
# (esa va por el visible, que se resetea al ascender; aqui no puede, la recoleccion no se endurece
# al subir de nivel).
#
# LEE LO CONSOLIDADO A PROPOSITO. Antes todos estos sitios llamaban a stat_total_eff, que va sobre
# el INTERNO, asi que la excelia sin consolidar ya te facilitaba los minijuegos y te subia la carga
# sin haber pasado por el altar. Descansar es lo que hace tuyo lo aprendido: hasta entonces no
# cuenta para nada mas que para tu propio progreso.
func stat_consolidado_eff(s: String, pj: PersonajeData = null) -> float:
	var p: PersonajeData = pj if pj != null else lider()
	return float(stat_consolidado(s, p)) * float(p.estados_hab.get(s, 1.0))


# ============================================================
#  SUBIR DE NIVEL (estilo DanMachi)
#  Al subir: se BAKEA el efecto derivado de tus basicas visibles en las stats base (×1.10) y el
#  VISIBLE se resetea a 0 (rango I) SIN borrar el total oculto. Asi el poder de combate se conserva
#  (base grande) y ademas cada punto nuevo pega mas (multiplica sobre esa base). Recoleccion/reto
#  usan el total oculto (stat_total), asi no se rompen.
# ============================================================

# ¿Puedes subir de nivel? Haber vencido al enemigo disparador Y tener rango C (600) en alguna
# habilidad. El orden no importa: si lo venciste antes de tener el rango, cuenta.
#
# El rango se mira en lo VISIBLE (lo consolidado de ESTE nivel, lo que enseña la ficha) y NO en el
# total oculto. Hasta el 15/09 iba por stat_total, y eso fallaba por los dos lados:
#   - te salia "Subir de nivel" con un 300 en la ficha solo porque por dentro ya llevabas 600: sin
#     haber actualizado el estado, aun no los tienes (lo pidio asi el usuario).
#   - a partir del nivel 2 el total oculto ya pasa de 600 PARA SIEMPRE (arrastra lo de los niveles de
#     antes), asi que el rango C dejaba de pedirse y bastaba con el guardian. La curva (ver
#     MOCHILA_FUERZA_SATURACION) cuenta con que en cada nivel se vuelve a llegar a C.
func puede_subir_nivel() -> bool:
	if not guardianes_vencidos.get(player_level + 1, false):
		return false   # aún no has vencido al guardián de tu SIGUIENTE nivel
	return tiene_rango_c(lider())


# ¿Alguna basica VISIBLE en rango C? La comparten la regla de arriba y la lista del altar, para que
# el ✓ y el boton no puedan decir cosas distintas.
func tiene_rango_c(pj: PersonajeData) -> bool:
	for s in Abilities.NOMBRES:
		if int(pj.get(s)) >= RANGO_C_MIN:
			return true
	return false

# Sube de nivel: consolida, bakea las stats derivadas en la base (×1.10), resetea el visible,
# sube el nivel y aplica la habilidad de desarrollo elegida. desarrollo_id es OBLIGATORIO.
func subir_nivel(desarrollo_id: String) -> bool:
	if not puede_subir_nivel():
		return false
	actualizar_estado()   # consolida lo pendiente en el visible antes de bakear
	# Abilities con las basicas VISIBLES actuales, para derivar las stats intrinsecas.
	var a := Abilities.new()
	a.fuerza = player_fuerza
	a.resistencia = player_resistencia
	a.destreza = player_destreza
	a.agilidad = player_agilidad
	a.magia = player_magia
	a.voluntad = player_voluntad
	# (21/11, apagado de serie) lo guardado cuenta a medias por encima de StatsMath.bakeo_suave (ver alli).
	if StatsMath.bakeo_suave >= 0.0:
		for s in Abilities.NOMBRES:
			a.set(s, int(StatsMath.stat_para_bakeo(float(a.get(s)))))
	# BAKEAR ×(1+NIVEL_SPIKE): el efecto de tus basicas se congela en la base del nivel nuevo.
	var spike: float = 1.0 + NIVEL_SPIKE
	# Lo que se congela en las bases: UNA sola copia, la comparte el simulador (PersonajeData.bakear_subida).
	lider().bakear_subida(a, spike)
	# Resetear el VISIBLE sin borrar el total oculto: la marca del nivel sube al total actual.
	#
	# Y antes de marcarla, INFLAR el total oculto por el mismo spike (x1.10). Ese total ya no toca
	# ataque ni vida —se acaban de congelar arriba en las bases—, asi que subirlo no te hace pegar
	# mas: solo alimenta la RECOLECCION (su dificultad es exigencia/(stat_total x PESO + suelo)) y el
	# denominador del contenido VIEJO. O sea que hace dos cosas buenas de una: tu oficio se nota
	# mejorado por haber ascendido, y los bichos de niveles anteriores se hunden un escalon mas.
	#
	# Al aplicarse en CADA ascenso se compone solo (x1.10 al Nv2, x1.21 al Nv3...) encima del
	# crecimiento normal del acumulado: ese es el nerfeo escalable del contenido viejo, y por eso NO
	# hace falta ninguna constante aparte que lo replique.
	#
	# SIN clamp a 999 a proposito: 999 es el tope del RANGO VISIBLE, no del total de por vida.
	#
	# El consolidado se sincroniza tambien porque _visible_nivel() calcula consolidado - base_nivel:
	# si se quedara sin inflar, esa resta saldria negativa hasta la siguiente visita al altar.
	lider().inflar_total_al_subir(spike)
	player_fuerza = 0; player_resistencia = 0; player_destreza = 0; player_agilidad = 0; player_magia = 0
	player_voluntad = 0
	player_level += 1
	aplicar_desarrollo(desarrollo_id)
	# RESET selectivo: los contadores de los desarrollos que NO tienes vuelven a 0 (hay que ganarse
	# cada desbloqueo dentro de un nivel). Los YA elegidos NO se resetean (acumulan para subir de rango).
	# Solo los TUYOS: el que asciende es el líder (subir_nivel va por sus stats), y borrarle el
	# contador a otro por haber subido tú no tiene sentido ninguno.
	_reset_contadores_no_elegidos(lider())
	player_current_hp = -1.0; player_current_mp = -1.0   # despiertas a tope tras el ascenso
	print("[nivel] ¡Subes a nivel ", player_level, "! Base -> atk %.1f def %.1f hp %.1f spd %.1f mag %.1f" % [
		player_base_attack, player_base_defense, player_base_hp, player_base_speed, player_base_magic])
	guardar_mi_partida()   # variante de invitado si toca (ver guardar_mi_partida)
	return true


# ============================================================
#  PASIVAS RNG (binarias): recompensas ULTRA-raras que caen haciendo cosas. La tienes o no la
#  tienes (sin rangos, a diferencia de los desarrollos). Prob 1/500.000 por accion: casi nadie las
#  ve, y como hay muchas, no se acaban consiguiendo todas. Se guardan en pasivas_rng (save_data).
#    - SLAYER de familia: +25% de daño a esa familia de bichos, -10% del que te hacen. Rueda al
#      matar un bicho de la familia (ver EnemyData.Familia).
#    - RECOLECCION: +1 al botin de esa recoleccion. Rueda al terminar el minijuego.
#  BESTIA y HUMANOIDE existen como familia pero aun no tienen slayer (reservadas a futuro).
# ============================================================
const PASIVA_PROB := 0.000002   # 1 entre 500.000

const PASIVAS_RNG: Array = [
	# Slayer (familia = EnemyData.Familia). dmg_vs = daño que HACES; dmg_from = daño que ENCAJAS.
	{"id": "slayer_slime", "nombre": "Cazador de slimes", "tipo": "slayer", "familia": 1,
		"dmg_vs": 1.25, "dmg_from": 0.90,
		"contra": "a los slimes", "desc": ""},
	{"id": "slayer_roedor", "nombre": "Cazador de alimañas", "tipo": "slayer", "familia": 2,
		"dmg_vs": 1.25, "dmg_from": 0.90,
		"contra": "a los roedores", "desc": ""},
	{"id": "slayer_insecto", "nombre": "Exterminador", "tipo": "slayer", "familia": 3,
		"dmg_vs": 1.25, "dmg_from": 0.90,
		"contra": "a los insectos", "desc": ""},
	{"id": "slayer_piedra", "nombre": "Rompepiedras", "tipo": "slayer", "familia": 4,
		"dmg_vs": 1.25, "dmg_from": 0.90,
		"contra": "a las criaturas de piedra", "desc": ""},
	# Recoleccion (reco = qué minijuego). Cada una da +1 pieza al botin de LO SUYO. Las tres de
	# MATERIAL llevan ademas "puro": ver PASIVA_RECO_PURO. La de extraccion no, y no es un olvido —
	# un Cristal no tiene escalon PURO en su calidad (ver cristal.gd), asi que no hay a que subirlo.
	{"id": "reco_mineria", "nombre": "Buen ojo para el mineral", "tipo": "reco", "reco": "mineria",
		"puro": true, "desc": "Quien la tiene saca una pieza de más de cada veta que pica."},
	{"id": "reco_herboristeria", "nombre": "Mano de herbolario", "tipo": "reco", "reco": "herboristeria",
		"puro": true, "desc": "Quien la tiene recoge una planta de más cada vez que cosecha."},
	{"id": "reco_talado", "nombre": "Leñador nato", "tipo": "reco", "reco": "talado",
		"puro": true, "desc": "Quien la tiene saca una madera de más cada vez que tala."},
	# La de PESCA no lleva "puro" y no es un olvido: un pez no tiene calidad que subir (sale siempre
	# NORMAL), su eje es el TAMAÑO. Por eso su pieza extra no pasa por _botin_extra_reco sino por
	# cobrar_pesca, que le sortea su propia talla — y esa talla puede batirte el record.
	{"id": "reco_pesca", "nombre": "Muñeca de pescador", "tipo": "reco", "reco": "pesca",
		"desc": "Quien la tiene saca un pez de más cada vez que cobra una pieza."},
	{"id": "reco_extraccion", "nombre": "Pulso de joyero", "tipo": "reco", "reco": "extraccion",
		"joyero": true, "desc": "Quien la tiene extrae un cristal de más de cada cadáver."},
]

# La pieza EXTRA de una pasiva de recoleccion puede salir PURA, pero solo si la recogida ha salido
# PERFECTA (INTACTO: cero grietas en la veta, cero fallos en la pasada). Es la segunda via a un
# material puro que existe en el juego — la otra es fundir bien — y por tanto al escalon PRISTINO
# del oficio, que hasta ahora solo abrian el metal bien fundido o la Herreria.
#
# Las dos condiciones son a proposito: la pasiva es 1 entre 500.000, pero una vez la tienes lo que
# decide es tu mano. Recoger regular no da puros ni con la pasiva puesta.
const PASIVA_RECO_PURO := 0.25

# PULSO DE JOYERO ("joyero"), sobre lo que suelta el CUERPO al extraerle el cristal. Van SUMADOS a
# la probabilidad del bicho, no multiplicados: el nucleo de un bicho corriente anda por el 5%, y un
# ×1.05 sobre eso (un 5.25%) no lo notaria nadie. Sumando, ese mismo nucleo pasa al 10% -- el doble.
# Por eso el numero del nucleo es la MITAD que el del material: sumar pesa mucho mas donde la
# probabilidad de partida es pequeña, y con +10 en los dos el nucleo raro dejaba de ser raro.
const PASIVA_JOYERO_DROP := 0.10     # material corriente (babas, pieles)
const PASIVA_JOYERO_NUCLEO := 0.05   # nucleo

# La descripcion de una pasiva, con lo que le añadan sus CAMPOS. El texto del catalogo es solo el
# sabor; los porcentajes salen de las constantes, para que cambiar una constante cambie lo que lee
# el jugador y no queden dos numeros distintos diciendo lo mismo.
func pasiva_desc(d: Dictionary) -> String:
	var t: String = str(d.get("desc", ""))
	# SLAYER: la frase entera sale de dmg_vs/dmg_from, que son los que de verdad aplica el combate.
	if str(d.get("tipo", "")) == "slayer":
		t = "Quien la tiene inflige un %d %% más de daño %s y recibe un %d %% menos de daño de ellos." % [
			roundi((float(d.get("dmg_vs", 1.0)) - 1.0) * 100.0), str(d.get("contra", "")),
			roundi((1.0 - float(d.get("dmg_from", 1.0))) * 100.0)]
	if bool(d.get("puro", false)):
		t += " Si la recogida sale perfecta, esa pieza de más tiene un %d %% de probabilidad de salir pura." % roundi(PASIVA_RECO_PURO * 100.0)
	if bool(d.get("joyero", false)):
		# SUMA (no multiplica): ver la tirada de extraccion, `mas` y `mas_n`.
		t += " Suma un %d %% a la probabilidad de que el cuerpo suelte su material y un %d %% a la de que suelte su núcleo. Con una extracción perfecta, cada pieza que suelte tiene un %d %% de probabilidad de salir pura." % [
			roundi(PASIVA_JOYERO_DROP * 100.0), roundi(PASIVA_JOYERO_NUCLEO * 100.0),
			roundi(PASIVA_RECO_PURO * 100.0)]
	return t

func tiene_pasiva(id: String, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else lider()
	return bool(p.pasivas_rng.get(id, false))

# ¿Le ha tocado ya, pero aun no lo sabe? Solo lo consulta rodar_pasiva, para no volver a tirar por
# algo que ya esta esperando en el altar. NO se enseña en ninguna UI: enseñarlo seria contarlo antes
# de tiempo y cargarse el momento de la actualizacion de estado.
func pasiva_pendiente(id: String, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else lider()
	return bool(p.pasivas_pendientes.get(id, false))

func pasiva_por_id(id: String) -> Dictionary:
	for p in PASIVAS_RNG:
		if str(p["id"]) == id:
			return p
	return {}

# Tira por la pasiva `id` (si no la tienes ni la tienes pendiente). true = te ha tocado.
# Ultra-raro (PASIVA_PROB).
#
# Que te toque NO te la da todavia: la deja PENDIENTE y en silencio. Una pasiva es un cambio en tu
# estado, y tu estado no lo lees tu picando piedra -- se lee en el ALTAR, al actualizarlo, igual
# que la excelia. Hasta entonces no hace efecto, no sale en la ficha y no hay aviso ninguno: la
# gracia es encontrartela ahi. Ver consolidar_pasivas.
#
# Tira EL QUE HACE LA ACCION, no el que va en cabeza. Hasta el 05/08 esto escribia siempre en
# lider(), asi que un compañero no podia sacar una pasiva NUNCA -- ni matando el bicho, ni de
# expedicion. Por eso lleva `pj`: quien pica la veta sigue siendo el lider (es quien juega el
# minijuego), pero quien mata al bicho y quien se pasa ocho horas de encargo son otros.
func rodar_pasiva(id: String, pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else lider()
	if tiene_pasiva(id, p) or pasiva_pendiente(id, p):
		return false
	if randf() >= PASIVA_PROB:
		return false
	p.pasivas_pendientes[id] = true
	print("[pasiva] %s gana la tirada de '%s': PENDIENTE hasta su proxima actualizacion de estado."
		% [p.nombre, id])
	return true


# Pasa a REALES las pasivas que este personaje tenia pendientes. Devuelve la lista de las que se
# han revelado (sus dicts de PASIVAS_RNG), en el orden del catalogo, para que el altar las cante.
# Solo la llama actualizar_estado: no hay otra forma de enterarte de que tienes una.
func consolidar_pasivas(pj: PersonajeData = null) -> Array:
	var p: PersonajeData = pj if pj != null else lider()
	if p.pasivas_pendientes.is_empty():
		return []
	var nuevas: Array = []
	for d in PASIVAS_RNG:
		var id: String = str(d["id"])
		if not bool(p.pasivas_pendientes.get(id, false)):
			continue
		p.pasivas_pendientes.erase(id)
		if bool(p.pasivas_rng.get(id, false)):
			continue   # ya la tenia por otra via: no se anuncia dos veces
		p.pasivas_rng[id] = true
		nuevas.append(d)
		print("[pasiva] ¡%s consigue la pasiva '%s'!" % [p.nombre, str(d.get("nombre", id))])
	return nuevas

# Al matar un bicho de familia `fam`, tira por su slayer (si esa familia tiene uno). Tira QUIEN LO
# MATO: un slayer se gana matando, y el que va en cabeza no tiene por que ser el que remata.
func rodar_slayer_por_familia(fam: int, pj: PersonajeData = null) -> void:
	if fam <= 0:
		return
	for p in PASIVAS_RNG:
		if str(p.get("tipo", "")) == "slayer" and int(p.get("familia", 0)) == fam:
			rodar_pasiva(str(p["id"]), pj)
			return

# La pasiva de recoleccion que le toca a cada grupo que se RECOGE en un encargo. Lo de caza tira por
# la de extraccion una vez por cristal sacado (ver aplicar_parte_encargo).
const PASIVA_POR_FAENA := {
	Encargos.Grupo.MINERAL: "reco_mineria",
	Encargos.Grupo.PLANTA: "reco_herboristeria",
	Encargos.Grupo.COMIDA: "reco_herboristeria",   # la despensa se recoge con la hoz
	Encargos.Grupo.MADERA: "reco_talado",
	Encargos.Grupo.PESCADO: "reco_pesca",
}

# Pasiva de una RECOLECCION: tira por conseguirla y, si ya la tienes, mete UNA pieza extra en la
# bolsa. Lo llaman las finales de mineria/herboristeria/talado.
#
# La extra sale con la MISMA calidad que la que acabas de recoger, salvo cuando la recogida ha sido
# PERFECTA (INTACTO): ahi tira por PASIVA_RECO_PURO y puede salir PURA. Sube SOLO la extra y nunca
# la original: la pieza que te has ganado con la mano es tuya tal cual, y lo que regala la pasiva se
# ve aparte. Devuelve la calidad de la extra para que quien llama pueda cantarla.
func _botin_extra_reco(pasiva_id: String, data: MaterialData, calidad: int) -> int:
	rodar_pasiva(pasiva_id)
	if not tiene_pasiva(pasiva_id) or data == null:
		return -1
	var d: Dictionary = pasiva_por_id(pasiva_id)
	var cal: int = calidad
	if bool(d.get("puro", false)) and calidad == int(MaterialItem.Calidad.INTACTO) \
			and randf() < PASIVA_RECO_PURO:
		cal = int(MaterialItem.Calidad.PURO)
	guardar_material(MaterialItem.crear(data, cal as MaterialItem.Calidad))
	if cal == int(MaterialItem.Calidad.PURO):
		print("[pasiva] ¡%s sale PURO por '%s'!" % [data.nombre, str(d.get("nombre", pasiva_id))])
	else:
		print("[pasiva] +1 %s por '%s'." % [data.nombre, str(d.get("nombre", pasiva_id))])
	return cal

# Sella en el Combatant del JUGADOR los multiplicadores de daño de sus slayer (vs/from familia).
# Los enemigos NO llaman a esto: sus dicts quedan vacios (mult 1.0). Ver Combatant.mult_vs/from.
func _aplicar_pasivas_slayer(c: Combatant, pj: PersonajeData = null) -> void:
	c.mult_vs_familia = {}
	c.mult_from_familia = {}
	for p in PASIVAS_RNG:
		if str(p.get("tipo", "")) != "slayer" or not tiene_pasiva(str(p["id"]), pj):
			continue
		var fam: int = int(p["familia"])
		c.mult_vs_familia[fam] = float(p["dmg_vs"])
		c.mult_from_familia[fam] = float(p["dmg_from"])


# --- ESCALERA DE RANGOS de los desarrollos (I..S, 10). Va ANTES del catalogo porque DESARROLLOS
# usa RANGO_MULT_COMBATE dentro de la propia constante, y GDScript resuelve las constantes en orden.
const RANGO_MULT := 2.5              # cada rango pide × esto sobre el anterior (base × 2.5^(rango-1))
# Los desarrollos que llevan `rango_mult` usan el suyo en vez del de arriba. Hoy solo los de VECES
# (esquivas/hechizos/frases): ver la nota de las DOS ESCALERAS en el catalogo.
const RANGO_MULT_COMBATE := 1.6
const RANGO_MAX := 10                # I..S
const LETRAS_RANGO := ["I", "H", "G", "F", "E", "D", "C", "B", "A", "S"]

# --- HABILIDADES DE DESARROLLO (eliges 1 al subir de nivel) ---
# Catalogo: 4 OFICIOS (encienden los interruptores ya sembrados: mejoran lo que crafteas) + 5
# perks de COMBATE, cada uno con un efecto DISTINTO (antes eran tres veces el mismo +30%).
#
# Ninguno sale "porque si": cada uno tiene un REQUISITO (`req`) y hay que habertelo ganado
# HACIENDO lo suyo. El progreso vive en un contador OCULTO (mezcla_exp, esquivas_exp...) que sube
# solo y que no se enseña en ninguna UI: el que lleve mil lingotes fundidos ya se ha ganado la
# Metalurgia sin saberlo, y el dia que suba de nivel le aparecera. Ver _req_cumplido.
#   "exp"            -> el contador `contador` tiene que llegar a `umbral`.
#   "primer_ascenso" -> solo en la PRIMERA subida (nivel 1 -> 2), y nunca mas.
#
# UMBRALES: PROVISIONALES -> Excel. Los de oficio van en "veces" (cada refinado/forja/poción suma
# 1.0; ver Forge.OFICIO_POR_REFINADO / HERRERIA_POR_PIEZA / MEZCLA_EXP_POR_POCION). Los de combate
# tambien, salvo Cazador y Autorregeneracion, que van en DAÑO (hecho / parado) y por eso sus numeros
# son tan grandes.
# UMBRAL = requisito del RANGO I (primer desbloqueo). Los rangos siguientes piden base × mult^(rango-1)
# (ver req_de_rango). solo_nivel_1 = solo se puede DESBLOQUEAR a nivel 1 (Cazador/Autorregen: sus
# contadores van por DAÑO y a nivel 2+ se llenan solos, así que su base dejaría de significar nada).
#
# DOS ESCALERAS (`rango_mult`, ver RANGO_MULT_COMBATE): los contadores que van por VECES (esquivas,
# hechizos, frases) suben a ritmo casi constante toda la partida, asi que con el ×2.5 de los oficios
# el rango S pedia 1.144.409 esquivas y los rangos altos sencillamente no existian. Esos bajan a
# ×1.6. Los que van por DAÑO se quedan en ×2.5 porque ya llevan un escalado implicito encima: un
# golpe del piso 13 vale muchisimo mas que uno del 1, asi que su contador se acelera solo.
const DESARROLLOS: Array = [
	{"id": "peleteria", "nombre": "Peletería", "tipo": "oficio",
		"desc": "Al curtir piel, quien la tiene puede subirle la calidad un escalón.",
		"req": "exp", "contador": "peleteria_exp", "umbral": 100.0},
	{"id": "herreria", "nombre": "Herrería", "tipo": "oficio",
		"desc": "Al fundir y batir metal, quien la tiene le sube la calidad; al forjar, tiene más probabilidad de sacar una rareza mejor.",
		"req": "exp", "contador": "herreria_exp", "umbral": 60.0},
	{"id": "carpinteria", "nombre": "Carpintería", "tipo": "oficio",
		"desc": "Al aserrar tablones, quien la tiene les sube la calidad; al forjar armas mágicas, tiene más probabilidad de sacar una rareza mejor.",
		"req": "exp", "contador": "carpinteria_exp", "umbral": 120.0},
	{"id": "mezcla", "nombre": "Mezcla", "tipo": "oficio",
		"desc": "Al fabricar pociones, quien la tiene puede sacarlas dobles y subirlas de escalón.",
		"req": "exp", "contador": "mezcla_exp", "umbral": 500.0},
	# COCINA: el hermano de Mezcla en el otro fogón. Umbral mas bajo que el de la boticaria porque un
	# plato se hace de uno en uno y rinde dos raciones, mientras que las pociones salen a tandas.
	{"id": "cocina", "nombre": "Cocina", "tipo": "oficio",
		"desc": "Al cocinar, quien la tiene puede sacar ración doble, y lo que prepara alimenta más.",
		"req": "exp", "contador": "cocina_exp", "umbral": 250.0},
	# CAZADOR y AUTORREGEN: solo se DESBLOQUEAN a nivel 1 (solo_nivel_1). Su contador va por DAÑO
	# (hecho / encajado); una vez tuyos, suben de rango con el daño acumulado como los demas.
	{"id": "cazador", "nombre": "Cazador", "tipo": "combate", "solo_nivel_1": true,
		"desc": "Todo lo que entrena quien la tiene cunde un poco más.",
		"req": "exp", "contador": "dano_infligido_exp", "umbral": 150000.0},
	{"id": "reflejos", "nombre": "Reflejos", "tipo": "combate",
		"desc": "Quien la tiene esquiva mejor en combate.",
		"req": "exp", "contador": "esquivas_exp", "umbral": 1000.0,
		"rango_mult": RANGO_MULT_COMBATE},
	{"id": "erudito", "nombre": "Erudito", "tipo": "combate",
		"desc": "Los hechizos de quien la tiene infligen más daño.",
		"req": "exp", "contador": "hechizos_exp", "umbral": 1000.0,
		"rango_mult": RANGO_MULT_COMBATE},
	# El de recitado va mas alto que el de hechizos porque su contador corre MUCHO mas rapido: cada
	# conjuro lanzado suma 1 a hechizos_exp y UNA POR FRASE a recitado_exp (ver contar_frase_recitada),
	# asi que con conjuros de 3-4 lineas sube 3-4 veces mas deprisa. Con el mismo umbral, este perk
	# saldria siempre antes que Erudito.
	{"id": "encantamiento_rapido", "nombre": "Encantamiento rápido", "tipo": "combate",
		"desc": "Quien la tiene recita los conjuros más rápido.",
		"req": "exp", "contador": "recitado_exp", "umbral": 1500.0,
		"rango_mult": RANGO_MULT_COMBATE},
	# Va por daño BLOQUEADO (lo que paras defendiendo), no por daño encajado: es el perk del tanque y
	# tiene que ganarselo levantando la guardia. Ver contar_dano_bloqueado.
	{"id": "autorregeneracion", "nombre": "Autorregeneración", "tipo": "combate", "solo_nivel_1": true,
		"desc": "Quien la tiene recupera algo de vida al principio de cada turno.",
		"req": "exp", "contador": "dano_bloqueado_exp", "umbral": 20000.0},
]

# --- RANGOS de los desarrollos: SISTEMA PROPIO, nada que ver con el de las stats (0-999). Las
# constantes (RANGO_MULT y cia) estan arriba, justo antes del catalogo.
# Puntos que suma un material/pieza segun su TIER, SOLO cuando ya tienes el desarrollo (para subir de
# rango). T1=1, T2=1.5, T3=2.25. Para DESBLOQUEAR (rango I) siempre suma 1 (ver los incrementos).
func tier_puntos(tier: int) -> float:
	return pow(1.5, float(maxi(1, tier) - 1))

# Puntos que suma UNA acción de oficio a su contador: 1 para DESBLOQUEAR (si aún no tienes el
# desarrollo, cualquier tier da 1), o tier_puntos(tier) una vez lo tienes (para subir de rango).
#
# El "tienes" es DEL ARTESANO, no del líder: el id del desarrollo es también la clave del artesano
# (ver artesano()), que es justo a quien se le va a sumar el contador. Con tiene_desarrollo() a pelo
# se miraba el desarrollo del que va en cabeza, así que un artesano con Herrería B cobraba puntos de
# tier como si no la tuviera —y, al revés, el trabajo de uno sin oficio cobraba por el rango ajeno.
func _puntos_oficio(id: String, tier: int) -> float:
	return tier_puntos(tier) if desarrollo_rango(id, artesano(id)) > 0 else 1.0

# Requisito (valor del contador) para alcanzar `rango` de un desarrollo de base `umbral`. `mult` es
# lo que pide cada escalon sobre el anterior: por defecto RANGO_MULT, o el `rango_mult` propio del
# desarrollo si lo trae (ver _mult_de_rango y la nota de las DOS ESCALERAS en el catalogo).
func req_de_rango(umbral: float, rango: int, mult: float = RANGO_MULT) -> float:
	return umbral * pow(mult, float(maxi(1, rango) - 1))

# El multiplicador de escalera de UN desarrollo, sacado de su ficha del catalogo.
func _mult_de_rango(d: Dictionary) -> float:
	return float(d.get("rango_mult", RANGO_MULT))

# Rango actual de un desarrollo (0 = no adquirido) y helpers.
func desarrollo_rango(id: String, pj: PersonajeData = null) -> int:
	var p: PersonajeData = pj if pj != null else lider()
	return int(p.desarrollos_rango.get(id, 0))

func tiene_desarrollo(id: String) -> bool:
	return desarrollos_rango.has(id)

# Letra I..S de un rango 1..10 ("" si 0).
func letra_rango(rango: int) -> String:
	if rango < 1 or rango > RANGO_MAX:
		return ""
	return LETRAS_RANGO[rango - 1]

# Factor 0..1 del efecto segun el rango: rango I = 0.2 del maximo, rango S = 1.0. 0 si no adquirido.
func factor_rango(rango: int) -> float:
	if rango < 1:
		return 0.0
	return 0.2 + 0.8 * float(mini(rango, RANGO_MAX) - 1) / float(RANGO_MAX - 1)

func factor_desarrollo(id: String, pj: PersonajeData = null) -> float:
	return factor_rango(desarrollo_rango(id, pj))

# CAZADOR: +% a TODA la excelia que ganas (no a una stat suelta). Es el unico perk que toca el
# entreno, y por eso es flojo en numero pero se aplica a todo. Los otros tres se aplican en
# _aplicar_loadout: hacen cosas DISTINTAS en vez de ser el mismo +% con tres nombres.
const CAZADOR_GAIN_BONUS := 0.05
const REFLEJOS_EVASION := 0.05    # Reflejos: +esquiva (baja el evasion_penal)
const ERUDITO_MAGIA := 0.10       # Erudito: +% al amplificador de daño magico
const ENCANT_RAPIDO := 0.15       # Encantamiento rapido: +% de velocidad de casteo

# Ficha del catalogo por id ({} si no existe).
func desarrollo_por_id(id: String) -> Dictionary:
	for d in DESARROLLOS:
		if d["id"] == id:
			return d
	return {}

# Los que AUN puedes DESBLOQUEAR (rango I): no los tienes ya y su contador llega a la base. Se
# ofrecen al SUBIR DE NIVEL. solo_nivel_1 (cazador/autorregen) exige estar en el nivel 1.
func desarrollos_disponibles() -> Array:
	var out: Array = []
	for d in DESARROLLOS:
		if not tiene_desarrollo(str(d["id"])) and _req_cumplido(d):
			out.append(d)
	return out

# ¿Te has ganado el DESBLOQUEO (rango I) de este desarrollo? El contador llega a la base y, si es
# solo_nivel_1, estas en el nivel 1. El progreso vive en un contador OCULTO (ver DESARROLLOS).
func _req_cumplido(d: Dictionary, pj: PersonajeData = null) -> bool:
	if bool(d.get("solo_nivel_1", false)) and player_level != 1:
		return false
	# El contador se lee DE LA PERSONA a la que se le va a ofrecer, igual que en el rank-up (ver
	# _subir_rangos_desarrollo). Leerlo por Game no vale desde que existe el ARTESANO: peleteria_exp
	# devuelve el del que esté curtiendo, así que al líder se le habría ofrecido la Peletería por el
	# trabajo de otro. El respaldo por Game se queda para un contador que no viva en la ficha.
	var p: PersonajeData = pj if pj != null else lider()
	var nombre_cont: String = str(d.get("contador", ""))
	var cont: float = float(p.get(nombre_cont)) if nombre_cont in p else float(get(nombre_cont))
	return cont >= float(d.get("umbral", 0.0))

# RANK-UP automatico: sube el rango de cada desarrollo YA elegido mientras su contador cruce el
# umbral del rango siguiente (base × 2.5^(rango-1)). Lo llama actualizar_estado: no hay que subir de
# nivel para subir de rango. El contador de un desarrollo elegido NO se resetea (ver subir_nivel).
func _subir_rangos_desarrollo(pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else lider()
	for id in p.desarrollos_rango.keys():
		var d: Dictionary = desarrollo_por_id(str(id))
		if d.is_empty():
			continue
		var umbral: float = float(d.get("umbral", 0.0))
		# TODOS los contadores son de la persona y viven en su PersonajeData, los de oficio incluidos
		# (antes esos eran del grupo: ver herreria_exp). El respaldo por Game se queda para un
		# contador que algun dia no este en la ficha, pero hoy no lo usa ninguno.
		var nombre_cont: String = str(d.get("contador", ""))
		var cont: float = float(p.get(nombre_cont)) if nombre_cont in p else float(get(nombre_cont))
		var rango: int = int(p.desarrollos_rango[id])
		var nuevo: int = rango
		var mult: float = _mult_de_rango(d)
		while nuevo < RANGO_MAX and cont >= req_de_rango(umbral, nuevo + 1, mult):
			nuevo += 1
		if nuevo != rango:
			p.desarrollos_rango[id] = nuevo
			print("[desarrollo] %s sube a rango %s" % [d.get("nombre", id), letra_rango(nuevo)])

# EL CONTADOR DE UN DESARROLLO, LEÍDO DE UNA PERSONA. Todos viven hoy en su PersonajeData (los de
# oficio también, ver herreria_exp), así que se lee de la ficha; el respaldo por Game se queda para
# un contador que algún día no esté ahí.
#
# Hay que pedirlo así y no por Game: las propiedades puente de Game NO apuntan todas al mismo sitio.
# Las de combate van al LÍDER y las de oficio al ARTESANO elegido, o sea que leyendo por Game salen
# los números de dos personas distintas mezclados en la misma lista.
func contador_de(pj: PersonajeData, nombre: String) -> float:
	if nombre == "" or pj == null:
		return 0.0
	return float(pj.get(nombre)) if nombre in pj else float(get(nombre))


func poner_contador(pj: PersonajeData, nombre: String, v: float) -> void:
	if nombre == "" or pj == null:
		return
	if nombre in pj:
		pj.set(nombre, v)
	else:
		set(nombre, v)


# Progreso hacia el SIGUIENTE rango (o el desbloqueo si no lo tienes), DE UNA PERSONA (por defecto,
# el líder). Lo usa el panel de DEBUG.
func desarrollo_progreso(d: Dictionary, pj: PersonajeData = null) -> Dictionary:
	var p: PersonajeData = pj if pj != null else lider()
	var cont: String = str(d.get("contador", ""))
	var umbral: float = float(d.get("umbral", 0.0))
	var rango: int = desarrollo_rango(str(d.get("id", "")), p)
	var objetivo: float = umbral if rango < 1 else req_de_rango(umbral, rango + 1, _mult_de_rango(d))
	var valor: float = contador_de(p, cont)
	return {
		"contador": cont,
		"umbral": objetivo,
		"valor": valor,
		"rango": rango,
		"letra": letra_rango(rango),
		"cumplido": rango < RANGO_MAX and valor >= objetivo,
	}

# Desbloquea un desarrollo al subir de nivel: lo pone a rango I. El rank-up posterior es automatico
# (ver _subir_rangos_desarrollo). Los efectos se leen del RANGO en vivo (no hay interruptores).
func aplicar_desarrollo(id: String) -> void:
	if id == "" or tiene_desarrollo(id):
		return
	desarrollos_rango[id] = 1
	_subir_rangos_desarrollo()   # por si el contador ya da para varios rangos de golpe
	print("[desarrollo] Adquieres: ", desarrollo_por_id(id).get("nombre", id), " (rango ", letra_rango(desarrollo_rango(id)), ")")

# Multiplicador de ganancia de excelia por el CAZADOR (escala con su rango; 1.0 si no lo tienes).
func desarrollo_gain_mult(_abil: String, pj: PersonajeData = null) -> float:
	return 1.0 + CAZADOR_GAIN_BONUS * factor_desarrollo("cazador", pj)

# Pone a 0 el contador de cada desarrollo que NO tiene ESA PERSONA (lo llama subir_nivel, con el que
# asciende). Los ya elegidos conservan su contador (acumulativo → siguen subiendo de rango).
#
# TODO de una misma ficha, lectura y escritura. Antes decidía con los desarrollos del líder y
# escribía con set(), o sea por las propiedades puente de Game: las de oficio caen en el ARTESANO,
# así que subir de nivel el líder le borraba al herrero de la cuadrilla lo que llevaba fundido.
func _reset_contadores_no_elegidos(pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else lider()
	for d in DESARROLLOS:
		if desarrollo_rango(str(d["id"]), p) > 0:
			continue
		var cont: String = str(d.get("contador", ""))
		if cont != "":
			poner_contador(p, cont, 0.0)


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
	lider().asegurar_stats()
	if v >= 0:
		_debug_set_visible("voluntad", v)
	_debug_set_visible("fuerza", f)
	_debug_set_visible("resistencia", r)
	_debug_set_visible("destreza", d)
	_debug_set_visible("agilidad", a)
	_debug_set_visible("magia", m)
	actualizar_estado()          # sincroniza lo visible con lo interno
	player_current_hp = -1.0     # vida llena en el proximo combate
	player_current_mp = -1.0     # mana lleno en el proximo combate

# Deja el VISIBLE de `s` en `valor` moviendo el interno. El interno resultante puede pasar de
# ABILITY_CAP si ya llevas mucha base acumulada: es una herramienta de debug y manda lo que pides
# ver; ganar() lo aguanta (su factor tiene suelo, DIMINISH_FLOOR).
func _debug_set_visible(s: String, valor: int) -> void:
	if not ability_internal.has(s):
		return
	ability_internal[s] = float(ability_base_nivel[s]) + float(clampi(valor, 0, 999))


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
		dev_informe()


# --- LO QUE HACIAN LAS TECLAS, ahora con nombre y desde el panel de dev -----------------------
# Estan sueltas (una funcion por accion) y no dentro de un match para que el panel pueda llamarlas
# una a una. Ver debug_panel._build_atajos.

# H: vida y mana llenos en el proximo combate.
func dev_curar() -> void:
	player_current_hp = -1
	player_current_mp = -1
	print("[dev] Vida y mana al 100%")

# R: recarga la sala (los bichos y los nodos vuelven a nacer).
func dev_respawn() -> void:
	# En la ARENA no se recarga la escena (en compañia la sala no es tuya: te sacaria de ella a ti solo).
	# Lo que se quiere ahi es empezar de cero, y eso es vaciarla, por quien la lleva.
	if es_arena():
		Net.pisos.pedir_limpiar_arena()
		return
	print("[dev] Respawn: recargando la mazmorra")
	_dev_cambiar_escena("")

# LA ARENA DE PRUEBAS, por su porton del pueblo (scripts/town/porton_arena.gd). Es el piso PISO_ARENA:
# se entra como a cualquier piso (la lleva la sala y es COMPARTIDA).
func entrar_arena_de_pruebas() -> void:
	if es_arena():
		return
	# En mitad de una pelea no (23/10): cerraba la pantalla y te sacaba del piso con la pelea viva.
	if hay_pelea_en_pantalla() or (Net.activo and Net.peleas.espejando()):
		print("[dev] Arena de pruebas: no en mitad de una pelea")
		return
	print("[dev] Arena de pruebas: una sala grande + spawner")
	limpiar_modales()
	if Net.pisos.mi_piso() > 0:
		Net.pisos.solicitar_piso(PISO_ARENA, false)
	else:
		Net.pisos.solicitar_entrar(PISO_ARENA)


# ============================================================
#  LA ARENA NO DEJA HUELLA (ver arena_foto.gd)
# ============================================================
const _ArenaFoto := preload("res://scripts/core/arena_foto.gd")
var _foto_arena: Dictionary = {}
var _sin_arena_en_curso := false
var vuelta_de_arena := false   # recado para el pueblo (town._colocar_jugador): se consume al llegar

# Al entrar: la foto de lo tuyo. Solo la primera vez (si ya hay una, entrar otra vez no la pisa con el
# estado de dentro).
func entrar_en_arena() -> void:
	if _foto_arena.is_empty():
		_foto_arena = _ArenaFoto.sacar(self)


# Al salir (por la puerta o al caer): todo como estaba al entrar.
func salir_de_arena() -> void:
	if arena_activa:
		vuelta_de_arena = true   # el pueblo te pone en el porton, no en la plaza
	if _foto_arena.is_empty():
		arena_activa = false
		return
	_ArenaFoto.aplicar(self, _foto_arena)
	_foto_arena = {}
	arena_activa = false
	limpiar_curas_pendientes()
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
	var dentro: Dictionary = _ArenaFoto.sacar(self)
	_ArenaFoto.aplicar(self, _foto_arena)
	arena_activa = false
	var r = f.call()
	arena_activa = true
	_ArenaFoto.aplicar(self, dentro)
	_sin_arena_en_curso = false
	return r


# Caer en la arena no cuesta nada: fuera, al pueblo, con todo como al entrar.
func _caer_en_arena() -> void:
	salir_de_arena()
	mensaje_muerte = "Has caído en la arena de pruebas. Aquí no se pierde nada."
	Net.pisos.viajar_al_pueblo()

# N: salta el reloj 10 min de juego, para probar el respawn de recursos sin esperar.
func dev_saltar_reloj() -> void:
	tiempo_mazmorra += 600.0
	print("[dev] +10 min de reloj de mazmorra (total %.0fs). Recarga el piso para ver el respawn."
		% tiempo_mazmorra)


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
	limpiar_modales()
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
	if piso != null and piso.has_method("test_proporciones"):
		piso.test_proporciones(200)


# B: fuerza un BROTE en la zona donde estas (el sistema esta apagado en juego; esto es
# para poder verlo). Sale por la pared mas cercana que no tengas encima.
func dev_brote() -> void:
	# Solo quien SIMULA el piso puede parir bichos, y el piso lo lleva la sala (etapa 4): desde aqui no nace nada.
	# PENDIENTE: pedirselo a la sala, como el jefe (Net.pisos.pedir_forzar_jefe).
	print("[dev] el piso lo lleva la sala: el brote a mano aun no se le puede pedir")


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
		if suelo == null or not suelo.has_method("dev_forzar_jefe"):
			return "la sala no lleva %s" % lugar
		return suelo.dev_forzar_jefe()
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	if piso == null or not piso.has_method("dev_forzar_jefe"):
		return "no estás en la mazmorra"
	# EL PISO LO LLEVA LA SALA: el jefe tiene que salir alli, que es donde se simulan los bichos. Se le
	# pide por la red y ya (playtest del 20/09/2026: con el piso en otra maquina, el boton decia que no y no
	# habia forma de traerlo).
	Net.pisos.pedir_forzar_jefe()
	print("[dev] jefe del piso %d pedido a quien lleva el piso" % current_floor)
	return ""


# --- PRUEBAS: ciclar el loadout con el teclado ---
# El ciclo pasa por SIN ARMA (indice -1, manos vacias) antes de volver a la primera: asi se
# pueden probar los puños sin que sean un objeto del baul.
func _dev_cycle_weapon() -> void:
	_dev_main_idx += 1
	if _dev_main_idx >= _dev_weapons.size():
		_dev_main_idx = -1   # una vuelta a manos vacias
	if _dev_main_idx < 0:
		equipar_arma(null)
	else:
		var w: WeaponData = load(_dev_weapons[_dev_main_idx])
		add_owned_weapon(w)   # que aparezca tambien en el baul / menu de personaje
		equipar_arma(w)
	if equipped_off == null:   # la nueva principal pudo invalidar la secundaria
		_dev_off_idx = 0
	_dev_print_loadout()

func _dev_cycle_off() -> void:
	if arma_main().dos_manos and equipped_main != null:
		print("[dev] ", equipped_main.nombre, " es a dos manos: sin mano secundaria")
		return
	# Busca la SIGUIENTE secundaria valida para la principal actual (salta las que
	# no admite, p.ej. espada larga + otra arma pesada).
	for _i in range(_dev_offs.size()):
		_dev_off_idx = wrapi(_dev_off_idx + 1, 0, _dev_offs.size())
		var p: Variant = _dev_offs[_dev_off_idx]
		var item: Resource = null if p == null else load(p)
		if equipar_secundaria(item):
			add_owned_weapon(item)   # que aparezca tambien en el baul
			_dev_print_loadout()
			return

func _dev_print_loadout() -> void:
	var off_name: String = "—"
	if equipped_off is WeaponData:
		off_name = (equipped_off as WeaponData).nombre + " (dual)"
	elif equipped_off is ShieldData:
		off_name = (equipped_off as ShieldData).nombre
	var m := loadout_mods()
	var main_name: String = equipped_main.nombre if equipped_main != null else "— (sin arma)"
	print("[dev] Loadout: ", main_name, " + ", off_name,
		"  | vel×:", m["velocidad_mult"], " bloqueo:", m["defend_block"],
		" esq-:", m["evasion_penal"], "  (manos alternan por golpe)")
	for h in m["hands"]:
		print("        mano ", h["nombre"], ": ATK ", h["ataque_arma"], " MV ", h["motion_value"],
			" crit+ ", h["crit_bonus"], " aturdir ", h["aturdir_base"])


# --- PRUEBAS: ciclar el SET de armadura con la tecla J (ninguna/ligera/media/pesada) ---
var _dev_armor_sets: Array[String] = ["", "cuero", "hierro", "hierro_completo", "placas"]
var _dev_armor_idx: int = 0

func _dev_cycle_armor() -> void:
	_dev_armor_idx = wrapi(_dev_armor_idx + 1, 0, _dev_armor_sets.size())
	var pref: String = _dev_armor_sets[_dev_armor_idx]
	if pref == "":
		equipped_casco = null
		equipped_pecho = null
		equipped_manos = null
		equipped_pantalones = null
		equipped_botas = null
	else:
		equipped_casco = load("res://resources/armor/%s_casco.tres" % pref)
		equipped_pecho = load("res://resources/armor/%s_pecho.tres" % pref)
		equipped_manos = load("res://resources/armor/%s_manos.tres" % pref)
		equipped_pantalones = load("res://resources/armor/%s_pantalones.tres" % pref)
		equipped_botas = load("res://resources/armor/%s_botas.tres" % pref)
	_dev_print_armor()

func _dev_print_armor() -> void:
	var am := armor_mods()
	var nombre_set: String = "SIN ARMADURA" if _dev_armor_sets[_dev_armor_idx] == "" \
		else _dev_armor_sets[_dev_armor_idx]
	print("[dev] Armadura: ", nombre_set, "  | DEF+:", am["def_bonus"],
		" reduccion:", snappedf(float(am["reduction"]) * 100.0, 0.1), "%",
		"  vel armadura ×", snappedf(float(am["velocidad_mult"]), 0.01))


# ¿Hay un combate en marcha en ESTA maquina? Solo cabe uno a la vez (_active_enemies, _active_layer
# y _active_player_cs son singulares). Lo consulta el enemigo ANTES de congelar a su grupo: sin la
# pausa global (multi) el mundo sigue vivo y otro bicho puede alcanzarte a mitad de pelea; si se
# congelara sin que la pelea llegue a arrancar, se quedaria de estatua para siempre.
# ENTRANDO EN UNA PELEA (playtest 08/10): desde que te pegan (o pegas) hasta que la pantalla se abre pasan varios
# saltos de red en multi, y mientras tanto podias seguir andando; la pelea te pillaba luego fuera de su zona. En ese
# rato el jugador se queda QUIETO (player._physics_process). Con tope por si la respuesta no llega nunca.
const ENTRANDO_EN_PELEA_MAX_MS := 4000
var _entrando_pelea_hasta_ms: int = 0

func marcar_entrando_en_pelea() -> void:
	_entrando_pelea_hasta_ms = Time.get_ticks_msec() + ENTRANDO_EN_PELEA_MAX_MS

func soltar_entrando_en_pelea() -> void:
	_entrando_pelea_hasta_ms = 0

func entrando_en_pelea() -> bool:
	if _entrando_pelea_hasta_ms == 0:
		return false
	if not _active_enemies.is_empty() or Time.get_ticks_msec() >= _entrando_pelea_hasta_ms:
		_entrando_pelea_hasta_ms = 0
		return false
	return true

func combate_activo(pe: PeleaViva = null) -> bool:
	if pe == null:
		pe = pelea
	_destrabar_combate(pe)
	return not pe.enemigos.is_empty()


# EL COMBATE ENCASQUILLADO. Hay DOS formas de preguntar "¿hay pelea?" y se pueden separar:
# combate_activo() mira _active_enemies y hay_pelea_en_pantalla() mira _active_layer. El array se
# llena AL PRINCIPIO de _abrir_pelea y solo se vacia AL CERRAR la pelea, asi que cualquier cosa que
# se lleve los nodos o la pantalla por en medio lo deja lleno de basura para siempre:
#   * el boton Limpiar del spawner liberaba bichos que estaban en la lista,
#   * un cambio de escena,
#   * o un error a media construccion, entre llenar el array y montar la pantalla.
#
# Y a partir de ahi el juego se rompe ENTERO, en silencio y en cualquier sala: el bicho te toca,
# combate_activo() dice que si, unir_enemigo_al_combate falla porque no hay pantalla a la que
# unirse, se queda _esperando_hueco, al frame siguiente ve que no hay pantalla y se suelta, te
# vuelve a tocar... y asi para siempre. Pegado a ti, atacandote, sin que se abra una sola pelea.
#
# Aqui se cierra por los dos lados: fuera los nodos que ya no existen, y si queda gente apuntada
# pero NO hay pantalla, es que la pelea nunca llego a montarse. Se avisa (esto no puede volver a
# fallar mudo) y se limpia, que es lo unico que permite que la siguiente pelea arranque.
func _destrabar_combate(pe: PeleaViva = null) -> void:
	if pe == null:
		pe = pelea
	# MIENTRAS SE MONTA LA PELEA esto no puede opinar: entre que se apuntan los enemigos y se cuelga
	# la pantalla hay medio _abrir_pelea de por medio, y ahi el estado "lista llena, capa nula" es
	# NORMAL. Sin el pestillo, cualquier cosa que preguntara combate_activo() en ese hueco borraba
	# la pelea que se estaba montando.
	#
	# El pestillo es una MARCA DE TIEMPO y no un booleano a proposito: montar la pelea es sincrono
	# (pasa entero en un frame), asi que si al llegar aqui la marca tiene mas de un segundo es que
	# el montaje se quedo a medias -- y precisamente ese es el caso que hay que destrabar. Con un
	# booleano, un error a mitad de _abrir_pelea dejaba el pestillo echado para siempre y esto no
	# volvia a mirar nunca: el mismo cuelgue de antes, pero ahora tapado por la propia red.
	if Time.get_ticks_msec() - pe.montaje_ms < 1000 or pe.enemigos.is_empty():
		return
	# CON PANTALLA NO SE TOCA: la lista va POR INDICE con combat._enemies, y quitarle un hueco vacio
	# (la cria del Brote cuyo cuerpo aun viene por red, o un nodo liberado a media pelea) corria a todos
	# los de detras un puesto -- cada tarjeta acababa con el cuerpo de otro (28/09).
	if is_instance_valid(pe.capa):
		return
	var vivos: Array[Node] = []   # TIPADO: pe.enemigos es Array[Node] y no traga un Array pelado
	for n in pe.enemigos:
		if is_instance_valid(n):
			vivos.append(n)
	pe.enemigos = vivos
	if pe.enemigos.is_empty():
		return
	if not is_instance_valid(pe.capa):
		push_warning("[combate] Habia %d enemigos apuntados sin pantalla de combate: pelea a medio montar. Se sueltan." % pe.enemigos.size())
		pe.enemigos.clear()
		_soltar_cola_combate(pe)


# ¿Tengo una pantalla de combate delante? Es distinto de combate_activo(): un ESPEJO (la pelea de
# otro humano) no tiene _active_enemies —los bichos los lleva la maquina que la ejecuta— pero estas
# igual de metido en una pelea. Preguntar por combate_activo() para "¿le abro una pelea?" dejaba
# que a alguien que estaba espejando le montaran OTRA pelea local encima: se le robaba la pantalla y
# el anfitrion se quedaba esperando para siempre un turno suyo que ya no iba a llegar.
# El modo de muñeco que lleva un enemigo del mapa ({} si ninguno). Lo pone el spawner de la arena.
func muneco_de(nodo) -> Dictionary:
	if is_instance_valid(nodo) and nodo is Node and (nodo as Node).has_meta("muneco"):
		return (nodo as Node).get_meta("muneco")
	return {}


# Convierte UN combatiente en muñeco de pruebas. Sacado a funcion porque hay DOS caminos de
# entrada al combate y el segundo se olvida siempre: el del setup (_abrir_pelea) y el del refuerzo
# que se une a mitad (unir_enemigo_al_combate). Sin esto, un bicho que llegaba tarde entraba con
# sus stats de verdad y ensuciaba la medida sin que nada lo dijera.
#   modo 1 (Saco):    DPS limpio -- ni defensa, ni esquiva, y no pega.
#   modo 2 (Pegador): conserva sus stats y te pega, para medir la mitigacion de tu armadura.
#   'muneco' = el modo que lleva el ENEMIGO ({modo, hp}, lo pone el spawner de la arena y viaja con su
#   alta, asi que vale en la sala). Vacio = el modo global de esta maquina, como antes.
func volver_muneco(enemy_c: Combatant, player_c: Combatant, muneco: Dictionary = {}) -> void:
	var modo: int = int(muneco.get("modo", debug_dummy_mode))
	var hp: float = float(muneco.get("hp", debug_dummy_hp))
	if enemy_c == null or modo <= 0:
		return
	enemy_c.es_dummy = true
	enemy_c.max_hp = hp
	enemy_c.current_hp = hp
	if player_c != null:
		enemy_c.dummy_speed_override = player_c.spd()   # velocidad estandar (cadencia ~1:1)
	if modo == 1:
		enemy_c.dummy_dmg_out_mult = 0.0
		enemy_c.abilities.resistencia = 0
		enemy_c.abilities.agilidad = 0


# ¿Este nodo concreto esta metido en la pelea en curso? Lo pregunta enemy.gd tras arrancar un
# combate: congela a todo el grupo ANTES de pedirlo, y _abrir_pelea puede quedarse con solo una
# parte (descarta a los que no traigan EnemyData). Al que se quedo fuera hay que descongelarlo.
func esta_en_combate(nodo: Node) -> bool:
	return is_instance_valid(nodo) and PeleaViva.de_enemigo(nodo) != null


# is_instance_valid y no '!= null': una capa LIBERADA pero sin nular cumple el != null y falla el
# is_instance_valid que usa unir_enemigo_al_combate, y esa diferencia sola basta para trabar el
# combate igual que arriba (uno cree que hay pantalla, el otro no la encuentra).
func hay_pelea_en_pantalla(pe: PeleaViva = null) -> bool:
	if pe == null:
		pe = pelea
	return is_instance_valid(pe.capa)


# Mata a UN enemigo del combate: le apunta el credito de guardian (si lo era) y lo convierte en
# cadaver. Extraido del cierre del combate porque ahora tambien se usa a MITAD de pelea: cuando un
# refuerzo reutiliza el hueco de un cadaver (hito 5.4), el nodo al que desplaza ya esta muerto y hay
# que procesarlo EN ESE MOMENTO, o se quedaria congelado para siempre sin morir ni reanudarse.
# OJO con el parametro SIN TIPAR: a esto le pueden llegar nodos YA LIBERADOS (un bicho reciclado o
# desvanecido a mitad de pelea), y pasar una instancia liberada a un parametro TIPADO lanza error en
# Godot 4. Misma trampa que en los diccionarios de red (ver la cabecera de net.gd).
# LOS CADAVERES QUE SE DESVANECEN EN LA PELEA NO VUELVEN A VERSE HASTA QUE ACABA (09/10, playtest 08/10: "en combate a
# veces los cadaveres no desaparecen"). Un muerto se desvanece en el mapa (CombatTactico.morir_en_mapa) y al volverse
# cadaver de verdad (morir / marcar_cadaver) se le volvia a enseñar para recogerlo... pero eso pasa tambien A MITAD de
# pelea: cuando un refuerzo o una cria reestrena su hueco (unir_enemigo_al_combate / dar_cuerpo_a_cria lo rematan) y,
# en las demas maquinas, cuando llega su aviso de muerte por red. Ahora, si hay pelea, se apunta y se enseña al acabar.
var _cadaveres_ocultos: Array = []

#
# LA PELEA EN LA QUE CAYO, no la de esta maquina (26/10): en la sala cada pelea va colgada de su piso (Game.pelea no es
# ninguna de ellas) y el muerto se volvia a ver en mitad de la pelea. La apunta combat_tactico.morir_en_mapa.
func quitar_muerto_o_aplazar(n) -> void:
	if not is_instance_valid(n):
		return
	# SIN tipar: puede estar liberada. Y con has_meta: get_meta(x, null) se queja si no esta (null = sin defecto, 28/10).
	var pe = n.get_meta("muerto_en_pelea_pe") if n.has_meta("muerto_en_pelea_pe") else null
	if not (pe is PeleaViva and is_instance_valid(pe)):
		pe = pelea
	if n.has_meta("muerto_en_pelea") and (combate_activo(pe) or hay_pelea_en_pantalla(pe)):
		if not _cadaveres_ocultos.has(n):
			_cadaveres_ocultos.append(n)
			_soltar_cadaver_al_acabar(n, pe)
		return
	n.quitar_muerto_en_pelea()


func _soltar_cadaver_al_acabar(n, pe: PeleaViva) -> void:
	while is_instance_valid(pe) and (combate_activo(pe) or hay_pelea_en_pantalla(pe)):
		await get_tree().process_frame   # la señal del arbol salta cada fotograma, tambien en pausa
	_cadaveres_ocultos.erase(n)
	if is_instance_valid(n) and n.has_method("quitar_muerto_en_pelea"):
		n.quitar_muerto_en_pelea()


func matar_enemigo_de_combate(n) -> void:
	if not is_instance_valid(n):
		return
	# ¿Era un "guardián del rango"? Vencerlo desbloquea SU nivel objetivo (persistente).
	if "data" in n and n.data != null and n.data.nivel_que_otorga > 0:
		var nv: int = n.data.nivel_que_otorga
		guardianes_vencidos[nv] = true
		print("[nivel] Vencido el guardián del nivel ", nv, ": podrás ascender si tienes rango C.")
	if n.has_method("morir"):
		n.morir()


# Mete un PERSONAJE en el combate EN CURSO (hito 5.4-C): el compañero de otro humano que se une a
# tu pelea. Devuelve false si no cabe o la pelea ya se cierra.
#
# Lo delicado son los DOS arrays paralelos: _active_player_cs (Combatants) y _active_player_pjs
# (fichas). pj_de_combatant cruza el uno con el otro, y de el cuelgan la excelia, la regeneracion y
# el volcado de HP/MP al cerrar. Si se añade a uno y no al otro, ese personaje pelea pero no gana
# nada y sale de la pelea sin guardar su vida.
func unir_aliado_al_combate(pj: PersonajeData, overload: float = 1.0, pe: PeleaViva = null) -> bool:
	if pe == null:
		pe = pelea
	if not combate_activo(pe) or pj == null or pe.aliados_pjs.has(pj):
		return false
	var combat: Node = pe.capa.get_child(0) if is_instance_valid(pe.capa) \
		and pe.capa.get_child_count() > 0 else null
	if combat == null or not combat.has_method("anadir_aliado"):
		return false
	var c: Combatant = crear_player_combatant(pj)
	if c == null:
		return false
	# Su SOBREPESO (el del humano al que pertenece este doble): va lento EL, no todo el grupo.
	c.overload_factor = overload
	# TRAMPA para el bug de "pelea con PUÑOS llevando arma": si la ficha trae arma pero el
	# combatiente sale con las manos vacias, algo se perdio por el camino y hay que saberlo AQUI,
	# no descubrirlo en mitad de la pelea por el log de un golpe.
	if pj.equipped_main != null and c.current_hand_name() == "Puños":
		push_warning("[multi] %s entra con PUÑOS y su ficha lleva '%s' (ruta_base='%s')" % [
			pj.nombre, str(pj.equipped_main.get("nombre")), ruta_base_de(pj.equipped_main)])
	# Y LA MANO SECUNDARIA, por lo mismo: una off-hand que no viaje no dejaba al doble con los puños,
	# lo dejaba peleando A UNA MANO en silencio (Rafaga a 48 EN y 2 golpes en vez de 70 y 4). Es
	# justo el sintoma que no avisaba de nada. Solo cuentan las ARMAS: un escudo no hace dual.
	if pj.equipped_off is WeaponData and c.hands.size() < 2:
		push_warning("[multi] %s entra a UNA mano y su ficha lleva de secundaria '%s' (ruta_base='%s')" % [
			pj.nombre, str(pj.equipped_off.get("nombre")), ruta_base_de(pj.equipped_off)])
	# ENERGIA DE COMBATE. No la calcula crear_player_combatant: se la inyecta _abrir_pelea leyendo
	# el aguante del mapa. Un aliado que se une A MITAD no pasa por ahi, asi que entraba con la
	# barra a CERO y sin poder usar habilidades ni Defender. aguante_de_grupo tira de la ficha para
	# quien no es el lider, asi que sirve igual para el personaje de otro humano (su stamina viaja
	# con la ficha; y si la trae medida por su dueño, esa manda: ver aguante_para_combate).
	var ag: Vector2 = aguante_para_combate(pj)
	if ag.y >= 0.0:
		c.max_energy = maxf(1.0, ag.y)
		c.current_energy = clampf(ag.x if ag.x >= 0.0 else ag.y, 0.0, c.max_energy)
	# Y su POCION a medias, por el mismo motivo que la energia: quien se une a mitad no pasa por
	# _abrir_pelea, asi que entraba sin la Regeneracion y la cura se le quedaba goteando fuera de la
	# pelea, al vacio. Es EL MISMO olvido que ya tenia la energia, dos lineas mas arriba.
	cola_pocion_a_estado(pj, c)
	# COOLDOWNS que viajan entre combates, con el mismo -1 por ENTRAR que hace _abrir_pelea. Sin
	# esto, unirse a mitad de pelea te los reseteaba: soltabas el nuke, salias, te unias a la pelea
	# del compañero y lo volvias a tener listo. Para el doble de otro humano no valia mirar
	# ability_cooldowns_persist (es un PersonajeData recien creado, no ha estado nunca ahi): sus CD
	# llegan con la ficha, en la meta 'cds' que pone Net.partida.ficha_de_dict ({ruta: turnos}).
	var cd_carry: Dictionary = {}
	var suyos: Dictionary = ability_cooldowns_persist.get(pj, _cds_de_meta(pj))
	for ab in suyos:
		var left: int = int(suyos[ab]) - 1
		if left > 0:
			cd_carry[ab] = left
	ability_cooldowns_persist[pj] = cd_carry
	c.ability_cooldowns = cd_carry.duplicate()
	# ¿VUELVE UNO QUE HUYO de esta misma pelea? Entonces no entra por el final: recupera SU hueco.
	#
	# Huir no saca a nadie de la fila de aliados (se cruza por INDICE con _active_player_pjs), asi que
	# reentrar por append dejaba DOS entradas del mismo personaje: en el anfitrion se veia por el
	# "(2)" que le pone _desambiguar, y en la pantalla del compañero directamente duplicado. La guarda
	# de arriba no lo pilla porque compara identidad de objeto y el que reentra llega con un
	# PersonajeData recien creado por Net.partida.ficha_de_dict; la llave buena es el uid, que si viaja.
	var hueco: int = -1
	if combat.has_method("hueco_huido_de"):
		hueco = int(combat.hueco_huido_de(pj.uid))
	if hueco >= 0 and hueco < pe.aliados_cs.size() and hueco < pe.aliados_pjs.size():
		var cs_viejo: Combatant = pe.aliados_cs[hueco]
		var pj_viejo: PersonajeData = pe.aliados_pjs[hueco]
		pe.aliados_cs[hueco] = c
		pe.aliados_pjs[hueco] = pj
		if combat.readmitir_aliado(hueco, c, bool(pj.get_meta("sin_fuelle", false))):
			_soltar_hechizo_de_entrada(combat, pj, pe)
			_soltar_canto_a_medias(combat, pj, pe)
			return true
		# No ha colado: se deshace, que dejar la fila apuntando a un combatiente que la pantalla no
		# conoce es peor que no dejarle volver.
		pe.aliados_cs[hueco] = cs_viejo
		pe.aliados_pjs[hueco] = pj_viejo
		return false
	# A los DOS arrays y en el mismo orden ANTES de avisar al combate: anadir_aliado ya consulta
	# pj_de_combatant para pintar su color en el marcador de turnos.
	pe.aliados_cs.append(c)
	pe.aliados_pjs.append(pj)
	# El AGOTAMIENTO de correr por el mapa: quien llega sin fuelle pelea lento tambien si se une a
	# mitad (_abrir_pelea ya lo pasaba por 'exhausted'; este camino se lo saltaba). La meta viaja en
	# la ficha para los dobles de otros humanos, igual que el sobrepeso.
	if combat.anadir_aliado(c, bool(pj.get_meta("sin_fuelle", false))):
		# El OTRO camino de entrada: te unes a una pelea que ya estaba abierta lanzando tu conjuro
		# desde el mapa. Lo que solo se escribe en _abrir_pelea no existe para el que se une.
		_soltar_hechizo_de_entrada(combat, pj, pe)
		_soltar_canto_a_medias(combat, pj, pe)
		return true
	# No cabia: deshacer para no dejar los arrays desparejados.
	pe.aliados_cs.pop_back()
	pe.aliados_pjs.pop_back()
	return false


# --- COOLDOWNS QUE VIAJAN POR LA RED --------------------------------------------------------
# ability_cooldowns_persist va con AbilityData de clave y es un dict de Game, no un campo de la
# ficha, asi que no cabe ni en _VUELVE ni en un RPC. Por la red van sus RUTAS; estas dos funciones
# son la traduccion, y viven aqui (no en Net) porque es Game quien manda sobre los cooldowns.

# {AbilityData: turnos} -> {ruta: turnos}, para meterlo en un dict que se manda por la red.
func cds_a_rutas(cds: Dictionary) -> Dictionary:
	var d: Dictionary = {}
	for ab in cds:
		if ab is AbilityData and String(ab.resource_path) != "":
			d[String(ab.resource_path)] = int(cds[ab])
	return d

# {ruta: turnos} -> {AbilityData: turnos}. Una ruta que ya no carga (habilidad renombrada o
# borrada entre versiones) se ignora en silencio: perder un cooldown no puede tumbar una union.
func cds_de_rutas(rutas: Dictionary) -> Dictionary:
	var d: Dictionary = {}
	for ruta in rutas:
		# Por la red llegan por ID (IdsRed: el lote del desgaste); de una ficha guardada, por ruta.
		var ab = IdsRed.cargar(int(ruta)) if ruta is int \
			else Mejoras.cargar(String(ruta))   # (22/11) tambien la montada con sus nodos
		if ab is AbilityData:
			d[ab] = int(rutas[ruta])
	return d

# Los cooldowns que trae la ficha de un doble (los deja Net.partida.ficha_de_dict al reconstruirla).
func _cds_de_meta(pj: PersonajeData) -> Dictionary:
	return cds_de_rutas(pj.get_meta("cds", {}) as Dictionary)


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

# Lo mas lejos de la zona (por fuera de su borde) desde donde un enemigo puede entrar en una pelea tactica ya empezada.
const ENTRAR_DESDE_FUERA := 40.0

# ¿Es ya un cadaver? (el bicho de esta maquina o su espejo de red; las fichas de la sala no tienen el metodo)
func _muerto(nodo: Node) -> bool:
	return is_instance_valid(nodo) and nodo.has_method("esta_muerto") and bool(nodo.esta_muerto())


func unir_enemigo_al_combate(nodo: Node, hueco: int = -1, pe: PeleaViva = null) -> bool:
	if pe == null:
		pe = pelea
	if not combate_activo(pe) or not is_instance_valid(nodo):
		return false
	if not ("data" in nodo) or nodo.data == null or pe.enemigos.has(nodo):
		return false
	if _muerto(nodo):
		return false   # (09/10) un cadaver no entra en ninguna pelea (rutas de red con el aviso de muerte en camino)
	if pe.cola.has(nodo):
		return true   # ya esta dentro, esperando turno
	var combat: Node = pe.capa.get_child(0) if is_instance_valid(pe.capa) \
		and pe.capa.get_child_count() > 0 else null
	if combat == null or not combat.has_method("anadir_enemigo"):
		return false
	if combat.has_method("acabada") and combat.acabada():
		return false   # se esta cerrando: ni entra ni se encola
	# EN UNA PELEA TACTICA, SOLO DESDE LA ZONA (05/10, playtest: "ese salio de la nada; esta fuera del area y bastante
	# lejos"). Ningun camino de entrada a mitad de pelea miraba donde estaba el que entraba: uno lejos, o al otro lado de
	# una pared, quedaba metido en la pelea sin poder llegar a nadie. Dentro de la zona, o pegado a su borde (el que
	# entra por el, ver ArenaCombate.punto_de_entrada). Si no, no entra y sigue esperando: si se acerca, entra.
	if bool(combat.get("tactico")) and is_instance_valid(pe.arena_nodo) and nodo is Node2D:
		var ar: ArenaCombate = pe.arena_nodo as ArenaCombate
		if ar != null and ar.distancia_al_borde((nodo as Node2D).global_position) < -ENTRAR_DESDE_FUERA:
			return false
	var t: float = float(nodo.current_t) if "current_t" in nodo else 0.5
	var hp: float = float(nodo.hp_restante) if "hp_restante" in nodo else -1.0
	# Los estados que traiga puestos entran con el (el veneno del que huiste y te ha vuelto a pillar).
	var est: Array = nodo.estados_restantes if "estados_restantes" in nodo else []
	var slot: int = combat.anadir_enemigo(nodo.data, t, hp, est, bool(nodo.get("es_boss")),
		bool(nodo.get("mutante")), hueco, muneco_de(nodo),
		StringName(nodo.get("mutacion")) if nodo.get("mutacion") != null else &"")
	if slot < 0:
		# Pelea llena: A LA COLA, dentro de la pelea.
		pe.cola.append(nodo)
		if nodo.has_method("congelar_en_cola"):
			nodo.congelar_en_cola()
		elif nodo.has_method("entrar_en_pelea"):
			nodo.entrar_en_pelea()   # un espejo: el de verdad ya lo congelo su dueño al reservarlo
		_pintar_cola(combat, pe)
		print("[cola] %s espera hueco en la pelea (%d en cola)" % [String(nodo.data.resource_path).get_file(), pe.cola.size()])
		return true
	if slot < pe.enemigos.size():
		matar_enemigo_de_combate(pe.enemigos[slot])   # el cadaver al que releva
		Net.peleas.soltar_reserva_del_cadaver(pe.enemigos[slot])
		pe.enemigos[slot] = nodo
	else:
		pe.enemigos.append(nodo)
	# EN EL MAPA, el roster OTRA VEZ. La pantalla ya lo mando al darle de alta (_alta_de_combatiente),
	# pero eso fue DENTRO de anadir_enemigo, antes de que el nodo estuviera aqui arriba: su direccion de
	# red (el net_id con el que el espejo encuentra su cuerpo) salio a 0 y el compañero veia al refuerzo
	# en la pelea sin cuerpo en el mapa. Ahora ya esta.
	if bool(combat.get("tactico")):
		combat.altas._alta_de_combatiente()
	# UN JEFE QUE ENTRA A MITAD cambia la musica. Pasa de verdad: los refuerzos y el traspaso meten
	# bichos en una pelea ya abierta, y el jefe podia aparecer con la pista de combate normal puesta.
	if bool(nodo.get("es_boss")):
		Musica.cambiar_cima("jefe")
	return true


# LAS CRIAS DEL BROTE CON CUERPO (28/09). Antes el Rey metia slimes en la pelea SIN nodo en el mapa: no se
# les veia, no andaban y no dejaban cadaver (y si reestrenaban el hueco de un muerto, heredaban SU cuerpo).
# Ahora nacen como enemigos DE VERDAD en el piso, en 'pos', y ocupan el hueco 'slot' del cruce por indice
# con combat._enemies. Los crea aqui mismo quien lleva la pelea, que es quien simula el piso: la sala (sin sesion, en
# las pruebas, esta misma maquina). Los demas los ven llegar como cualquier enemigo (Net.enemigos).
# 'mutacion' (09/11, los florecidos del micónido): el cuerpo nace con esa mutacion (el mismo sprite que el que cayo).
func dar_cuerpo_a_cria(slot: int, data: EnemyData, pos: Vector2, t: float, pe: PeleaViva = null,
		mutacion: StringName = &"") -> void:
	if pe == null:
		pe = pelea
	if not combate_activo(pe) or data == null or slot < 0:
		return
	# El hueco YA, aunque el cuerpo llegue luego por red: el cruce por indice no puede esperar.
	while pe.enemigos.size() <= slot:
		pe.enemigos.append(null)
	if pe.enemigos[slot] != null:
		matar_enemigo_de_combate(pe.enemigos[slot])   # el cadaver al que releva (como un refuerzo)
		Net.peleas.soltar_reserva_del_cadaver(pe.enemigos[slot])
	pe.enemigos[slot] = null
	var lugar_cria: String = pe.piso.lugar if Net.soy_sala and is_instance_valid(pe.piso) else ""
	_poner_cuerpo_de_cria(slot, nacer_cria_aqui(data, pos, t, multiplayer.get_unique_id(), lugar_cria, mutacion), pe)


# SOLO quien simula el piso: la cria, congelada y reservada para la pelea de 'para' (0 = la mia, en solitario).
func nacer_cria_aqui(data: EnemyData, pos: Vector2, t: float, para: int, lugar: String = "",
		mutacion: StringName = &"") -> Node:
	var piso: Node = Net.pisos._suelo_de(lugar)   # en la sala, el de ESE piso
	if piso == null or not piso.has_method("crear_enemigo"):
		return null
	var n = piso.crear_enemigo(data, pos, 0.0, t, 1 if mutacion != &"" else 0, false, {}, mutacion)   # una cria no muta (salvo un florecido: la suya)
	if n == null:
		return null
	n.set_meta("cria_brote", true)   # si sobrevive a la pelea se deshace (enemy.reanudar_tras_combate)
	n._combat_triggered = true
	n.velocity = Vector2.ZERO
	if Net.activo and para != 0 and n.has_meta("net_id"):
		Net.peleas._enem_ocupados[int(n.get_meta("net_id"))] = para
	return n


# El cuerpo recien nacido (nacer_cria_aqui), a su hueco de la pelea.
func _poner_cuerpo_de_cria(slot: int, n, pe: PeleaViva = null) -> void:
	if pe == null:
		pe = pelea
	if n == null or not is_instance_valid(n) or not combate_activo(pe) or slot >= pe.enemigos.size():
		return
	if pe.enemigos[slot] != null:
		return   # el hueco se lo ha quedado otro mientras llegaba (no deberia)
	pe.enemigos[slot] = n
	var combat: Node = pe.capa.get_child(0) if is_instance_valid(pe.capa) \
		and pe.capa.get_child_count() > 0 else null
	if combat != null and bool(combat.get("tactico")):
		combat.turno_mapa.cria_con_cuerpo(slot)
		combat.altas._alta_de_combatiente()   # que los espejos le encuentren el cuerpo (su net_id)


# Ha caido uno en la pelea: el primero de la cola entra en SU hueco. En ese hueco y no en "el primer
# cadaver": con un golpe de area caen varios a la vez y el siguiente todavia no se ha procesado, asi
# que meterlo encima de ese le quitaria la tarjeta a un muerto a medio rematar.
func meter_de_la_cola(hueco: int, pe: PeleaViva = null) -> void:
	if pe == null:
		pe = pelea
	while not pe.cola.is_empty():
		var n = pe.cola.pop_front()   # sin tipar: puede estar liberado
		if not is_instance_valid(n) or (n.has_method("esta_muerto") and n.esta_muerto()):
			continue
		if not unir_enemigo_al_combate(n, hueco, pe):
			pe.cola.push_front(n)   # la pelea se cierra: se queda para que la suelte el cierre
			break
		# Si ha vuelto a la cola es que no cabia (el hueco ya no estaba libre): se deja para el siguiente.
		if pe.cola.has(n):
			pe.cola.erase(n)
			pe.cola.push_front(n)
		break
	var combat: Node = pe.capa.get_child(0) if is_instance_valid(pe.capa) \
		and pe.capa.get_child_count() > 0 else null
	_pintar_cola(combat, pe)


func _pintar_cola(combat: Node, pe: PeleaViva = null) -> void:
	if pe == null:
		pe = pelea
	if combat != null and combat.has_method("fijar_cola"):
		combat.fijar_cola(pe.cola.size())


# Se cierra la pelea con gente en la cola: salen como los supervivientes (quietos un rato y con sus
# heridas). En multi un espejo avisa a su dueño desde su propio reanudar_tras_combate.
func _soltar_cola_combate(pe: PeleaViva = null) -> void:
	if pe == null:
		pe = pelea
	for n in pe.cola:
		if is_instance_valid(n) and n.has_method("reanudar_tras_combate"):
			var hp: float = float(n.hp_restante) if "hp_restante" in n else -1.0
			var est: Array = n.estados_restantes if "estados_restantes" in n else []
			n.reanudar_tras_combate(hp, est)
	pe.cola.clear()


# LA PELEA SIN GRUPO PROPIO (el combate lo ejecuta la sala, sin ventana). Aqui no hay
# jugador ni equipo: TODOS los aliados son DOBLES montados con las fichas que mandan los humanos, y
# cada uno queda marcado con su dueño, asi que sus turnos se les piden a ellos y al cerrar a cada uno
# le vuelve lo suyo (Net.peleas.cerrar_pelea). No es un combate nuevo: el primer grupo entra por el
# mismo _abrir_pelea que la pelea de siempre (con la iniciativa) y los demas por el camino de unirse.
#
# 'grupos' = [{"peer": id, "fichas": [Net.partida.ficha_a_dict...]}], el primero el que la abre.
# Devuelve {peer: [huecos en la fila de aliados]} de los que han entrado; {} si no se ha montado.
func abrir_pelea_de_fichas(enemy_nodes: Array, enemy_initiated: bool, grupos: Array, pe: PeleaViva = null) -> Dictionary:
	if pe == null:
		pe = pelea
	if grupos.is_empty():
		return {}
	var peer0: int = int((grupos[0] as Dictionary).get("peer", 0))
	var fichas0: Array = (grupos[0] as Dictionary).get("fichas", [])
	var dobles0: Array = []
	for f in fichas0:
		dobles0.append(Net.partida.ficha_de_dict(f))
	# LA ARENA (combate tactico, 27/09): se calcula con los cuerpos de los que pelean en ESTA maquina (su avatar
	# y el de sus compañeros), que aqui no hay jugador.
	pe.puntos_arena_fichas.clear()
	for k in fichas0.size():
		var cu: Node2D = cuerpo_de_red(peer0, int((fichas0[k] as Dictionary).get("cuerpo", k)))
		if cu != null:
			pe.puntos_arena_fichas.append(cu.global_position)
	var abierta: bool = not dobles0.is_empty() and _abrir_pelea(enemy_nodes, enemy_initiated, dobles0, pe)
	pe.puntos_arena_fichas.clear()
	if not abierta:
		return {}
	var combat: Node = pe.capa.get_child(0)
	var huecos: Dictionary = {peer0: []}
	var dobles_por_peer: Dictionary = {peer0: dobles0}
	for i in dobles0.size():
		var f: Dictionary = fichas0[i]
		var c: Combatant = pe.aliados_cs[i]
		# setup le puso a todos el sobrepeso de ESTA maquina (que no tiene mochila): va el de su dueño.
		c.overload_factor = float(f.get("overload", 1.0))
		combat.marcar_dueno(c, peer0)
		var idx: int = combat.indice_de_aliado(c)
		huecos[peer0].append(idx)
		var cast: Dictionary = f.get("casteo", {})
		if not cast.is_empty():
			combat.aplicar_casteo_entrante(idx, cast)
	for g in grupos.slice(1):
		var peer: int = int((g as Dictionary).get("peer", 0))
		var r: Dictionary = Net.peleas.meter_dobles(combat, peer, (g as Dictionary).get("fichas", []), pe)
		if (r["dobles"] as Array).is_empty():
			continue
		dobles_por_peer[peer] = r["dobles"]
		huecos[peer] = r["idxs"]
	Net.peleas.adoptar_pelea(dobles_por_peer, pe)
	# LOS NUMEROS CON LOS QUE PELEA CADA DOBLE, al registro de quien ejecuta la pelea. Es lo unico que dice, sin
	# ventana, si un personaje entro con menos defensa de la que tiene en casa (lo miran las pruebas de la sala).
	for i in pe.aliados_cs.size():
		var cc: Combatant = pe.aliados_cs[i]
		var pp: PersonajeData = pe.aliados_pjs[i] if i < pe.aliados_pjs.size() else null
		if cc != null and pp != null:
			print("[pelea] doble %s def=%.3f red=%.4f spd=%.3f cast=%.3f amp=%.3f hpmax=%.2f" % [
				String(pp.uid), cc.def_value(), cc.armor_reduction, cc.spd(), cc.cast_spd(), cc.magic_amp, cc.max_hp])
	# Y los de cada ENEMIGO: se montan desde el nodo (espejo) con su tirada, mutacion y piso; si algo no viaja,
	# aqui se ve que pega o aguanta distinto que en casa del jugador.
	var pantalla_e: Array = combat.get("_enemies")
	for i in mini(pe.enemigos.size(), pantalla_e.size()):
		var ne = pe.enemigos[i]
		var ce: Combatant = pantalla_e[i]
		if is_instance_valid(ne) and ne.has_meta("net_id") and ce != null:
			print("[pelea] enemigo %d atk=%.3f def=%.3f spd=%.3f hpmax=%.2f piso=%d" % [
				int(ne.get_meta("net_id")), ce.atk(), ce.def_value(), ce.spd(), ce.max_hp, PisoVivo.numero_de(ne)])
	return huecos


# EL AGUANTE con el que entra un personaje a pelear, como Vector2(actual, maximo); (-1, -1) = no se
# sabe (y entonces no se toca la energia). Manda el que trae la FICHA (lo midio su dueño, con su cuerpo
# delante, ver Net.partida.ficha_a_dict); si no lo trae, el del jugador de esta maquina.
func aguante_para_combate(pj: PersonajeData) -> Vector2:
	# has_meta y no get_meta(..., null): con null de valor por defecto Godot lo da por "sin defecto" y protesta.
	var ag = pj.get_meta("aguante") if pj != null and pj.has_meta("aguante") else null
	if ag is Array and (ag as Array).size() == 2:
		return Vector2(float(ag[0]), float(ag[1]))
	var pnode := get_tree().get_first_node_in_group("player")
	if pnode != null and pnode.has_method("aguante_de_grupo"):
		return pnode.aguante_de_grupo(pj)
	return Vector2(-1.0, -1.0)


# LO QUE LA PRIMERA PELEA DE LA SESION PAGABA AL ABRIRSE, adelantado a la carga del piso (optimizacion 1E, 19/10/2026),
# que va tapada por la pantalla de carga: la musica de pelea y de jefe (~37 ms) y las caras del grupo en la barra de
# turnos (~45 ms, ver RetratoCombate.precalentar). Si ya esta hecho, no cuesta nada.
const _RETRATO_COMBATE := preload("res://scripts/ui/retrato_combate.gd")
const _TURN_TIMELINE := preload("res://scripts/ui/turn_timeline.gd")

func precalentar_pelea() -> void:
	Musica.precargar(["combate", "jefe"])
	for pj in party:
		_RETRATO_COMBATE.precalentar(pj, _TURN_TIMELINE.RADIO * 2.0)


func _abrir_pelea(enemy_nodes: Array, enemy_initiated: bool, pjs: Array, pe: PeleaViva = null) -> bool:
	if pe == null:
		pe = pelea
	if not pe.enemigos.is_empty() or enemy_nodes.is_empty():
		return false  # ya hay un combate o faltan datos
	# UNA PANTALLA POR MAQUINA, sin excepciones. Sin esto, alguien que estuviera espejando la pelea
	# de otro (donde _active_enemies esta vacio) podia recibir OTRA pelea encima: dos pantallas
	# apiladas, y el anfitrion esperando eternamente una accion suya.
	# Aqui cae tambien el caso del PLAYTEST: estas trabajando (mineria/tala/herboristeria/extraccion
	# ponen _active_layer) y te alcanza un bicho. En multi el mundo NO se pausa, asi que pasa a
	# menudo. No se le abre la pelea encima del minijuego: se le devuelve un false y quien lo pidio
	# lo suelta para que siga rondando y vuelva a intentarlo.
	if pe.capa != null:
		return false
	# Y NUNCA se pelea con un menu tapando la pantalla: en multi el mundo no se para, asi que te
	# pueden embestir mirando el inventario. Se cierra a la fuerza ANTES de montar nada.
	cerrar_menus_abiertos()

	# Se filtran aqui los que no traigan EnemyData: abajo se les pide crear_combatant() y sin
	# data reventaria a media construccion, con medio combate ya montado.
	# PESTILLO: a partir de aqui y hasta que la pantalla esta colgada, la lista de enemigos esta
	# llena pero la capa todavia no existe. Ese estado es normal AQUI y es justo el que
	# _destrabar_combate considera una pelea rota, asi que se le pide que no mire.
	pe.montaje_ms = Time.get_ticks_msec()
	pe.enemigos.clear()
	for n in enemy_nodes:
		if is_instance_valid(n) and "data" in n and n.data != null and not _muerto(n):
			pe.enemigos.append(n)
	if pe.enemigos.is_empty():
		pe.montaje_ms = 0
		return false
	pe.piso = PisoVivo.de(pe.enemigos[0])   # el piso donde se pelea: su suelo, su arena (etapa 3)

	# 'pjs' = quienes bajan a la pelea, el primero con la iniciativa.
	var player_cs: Array = []
	for pj in pjs:
		player_cs.append(crear_player_combatant(pj))
	# UNA COPIA, no la lista que me pasan. unir_aliado_al_combate le hace append a _active_player_pjs,
	# y abrir_pelea_de_fichas se guarda ESA MISMA lista como "los dobles del primer humano": cada uno
	# que se unia pasaba tambien por suyo, y al cerrar se le mandaba su desgaste al que abrio la pelea
	# (el "desgaste sin dueño" del playtest del 15/09).
	pe.aliados_pjs = pjs.duplicate()
	pe.aliados_cs = player_cs
	var player_c: Combatant = player_cs[0]   # el lider (el modo prueba de dev se calibra con el)

	# CURA DE POCIÓN pendiente del MAPA: si alguien bebio una poción fuera de combate y aún le
	# quedaba cura por gotear al entrar, NO se pierde con la pausa del árbol: se convierte en
	# Regeneración dentro del combate (repartida en turnos) y se consume el pendiente.
	# Simétrico a arrastrar_regen (que lleva la regen de combate de vuelta al mapa).
	# CADA UNO arrastra la suya: la poción se la bebio una persona, no el grupo.
	for i in pjs.size():
		cola_pocion_a_estado(pjs[i], player_cs[i])

	# Un Combatant por nodo, en el mismo orden.
	var enemy_cs: Array[Combatant] = []
	for n in pe.enemigos:
		var t: float = 0.5
		if "current_t" in n:
			t = n.current_t
		# La MUTACION, como la 't', es del NODO: el mismo .tres pare bichos normales y mini-jefes.
		# La bandera de jefe va con ella porque un jefe mutante lleva multiplicadores mas suaves.
		var ec: Combatant = n.data.crear_combatant(t, bool(n.get("mutante")),
			bool(n.get("es_boss")), StringName(n.get("mutacion")) if n.get("mutacion") != null else &"",
			PisoVivo.numero_de(n))
		# VIDA ARRASTRADA: si huiste de este bicho, sigue con las heridas que le dejaste. El
		# Combatant nace siempre a tope (crear_combatant), asi que la vida guardada se aplica
		# aqui encima. hp_restante < 0 = intacto (nunca ha peleado o ya se curo).
		if "hp_restante" in n and n.hp_restante >= 0.0:
			ec.current_hp = clampf(n.hp_restante, 1.0, ec.max_hp)
		# Y LOS ESTADOS que se llevo de la ultima pelea, con lo que les quede de duracion: si huiste
		# dejandolo envenenado, vuelve a la pelea envenenado. Igual que el grupo, por apply_status.
		aplicar_estados_a_enemigo(ec, n)
		# La bandera de jefe es del NODO (la reparte dungeon_floor), no del EnemyData: se copia aqui
		# para que viaje en el roster y el espejo sepa que musica poner. Ver Combatant.es_jefe.
		ec.es_jefe = bool(n.get("es_boss"))
		enemy_cs.append(ec)

	# MODO PRUEBA (dev): convierte en muñeco a TODOS los de la pelea, no solo al primero. Antes se
	# forzaba 1v1 (enemy.gd no reclutaba vecinos) para que el DPS por turno se midiera contra UNA
	# cadencia; ahora en la arena se entra en grupo como en cualquier pelea normal, asi que para
	# medir DPS limpio basta con poner un solo bicho.
	var algun_muneco := false
	for i in enemy_cs.size():
		var mun: Dictionary = muneco_de(pe.enemigos[i])
		if int(mun.get("modo", debug_dummy_mode)) > 0:
			volver_muneco(enemy_cs[i], player_c, mun)
			algun_muneco = true
	if algun_muneco:
		player_c.invulnerable = true                    # no mueres durante la prueba

	# ENERGIA de combate (KAN-57) = la stamina de exploracion con la que ENTRA CADA UNO (correr por
	# la mazmorra lo pagan todos, ver player.gd), y quien llegue sin fuelle empieza lento. El
	# aguante del que va en cabeza vive en el nodo del jugador; el de los demas, en su ficha. Un DOBLE
	# lo trae medido por su dueño (ver aguante_para_combate).
	var exhausted: Array = []
	for i in pjs.size():
		var pj_i: PersonajeData = pjs[i]
		var c_i: Combatant = player_cs[i]
		var ag: Vector2 = aguante_para_combate(pj_i)
		if ag.y >= 0.0:
			c_i.max_energy = ag.y
			c_i.current_energy = clampf(ag.x, 0.0, ag.y)
		exhausted.append(bool(pj_i.get_meta("sin_fuelle", false)))

	# COOLDOWNS que viajan entre combates: bajan 1 por ENTRAR a este combate (ademas de por turno
	# dentro), y se cargan en el combatiente para que un nuke usado en la pelea anterior siga
	# cociendo. Sin esto, el Combatant nace con los CD a cero cada combate y podias repetir el
	# mazazo en cada pelea. Van POR PERSONA: son SUS habilidades. Los de un DOBLE llegan con su ficha.
	for i in pjs.size():
		var cd_carry: Dictionary = {}
		var suyos: Dictionary = ability_cooldowns_persist.get(pjs[i], _cds_de_meta(pjs[i]))
		for ab in suyos:
			var left: int = int(suyos[ab]) - 1
			if left > 0:
				cd_carry[ab] = left
		ability_cooldowns_persist[pjs[i]] = cd_carry
		player_cs[i].ability_cooldowns = cd_carry.duplicate()

	var combat := _combat_scene.instantiate()
	combat.pelea = pe   # la pantalla habla con SU pelea (etapa 3)
	# PROCESS_MODE_ALWAYS = el combate sigue funcionando aunque el arbol este en pausa.
	combat.process_mode = Node.PROCESS_MODE_ALWAYS
	# ¿ESTA pelea se juega en el mapa? Se decide ANTES de setup: la pantalla monta una puesta en
	# escena u otra segun esto, y a partir de _ready ya es tarde para cambiarlo. El rectangulo se
	# calcula una sola vez y se guarda: preguntarlo dos veces podria dar dos arenas distintas si
	# alguien se ha movido entre medias.
	var forma: Dictionary = _forma_de_arena(pe.enemigos, true, pe)
	var rect_arena: Rect2i = forma["rect"]
	var es_tactico: bool = _tactico_aqui() and rect_arena.has_area()
	combat.tactico = es_tactico
	combat.arena_celdas = rect_arena if es_tactico else Rect2i()   # viaja al espejo en el roster
	combat.arena_mascara = forma["mascara"] if es_tactico else PackedByteArray()
	combat.setup(player_cs, enemy_cs, enemy_initiated, exhausted, overload_speed_factor())
	combat.combat_finished.connect(_on_combat_finished.bind(pe))
	# MULTI: esta pelea pasa a EXISTIR en la red, para que un compañero pueda unirse a ella.
	Net.peleas.registrar_pelea(pe)

	_montar_pantalla_combate(combat, -1, pe)
	# LA ARENA, despues de colgar la pantalla: se dibuja en el suelo del piso, no en la pantalla.
	if es_tactico:
		_montar_arena_tactica(rect_arena, combat.arena_mascara, pe)
		# Y a los de mi piso: la ven desde fuera, y el que se quedo quieto al impacto entra si le pilla dentro.
		if Net.activo and not Net.soy_sala:
			anunciar_mi_zona(pe.id, pe)
	pe.montaje_ms = 0   # ya hay pantalla: el destrabe puede volver a vigilar
	# La magia de apoyo con la que has entrado (ver player._soltar_apoyo).
	var quien: PersonajeData = pe.aliados_pjs[0] if not pe.aliados_pjs.is_empty() else lider()
	_soltar_hechizo_de_entrada(combat, quien, pe)
	# Y el canto que te interrumpieron al abrirse esta misma pelea: se sigue por su frase.
	_soltar_canto_a_medias(combat, quien, pe)
	return true


# Cuelga la pantalla de combate y deja el mundo en modo "estoy peleando". Se saco de _abrir_pelea
# porque el ESPEJO (hito 5.4-C) monta exactamente lo mismo: misma capa, mismo modal, mismo aviso.
#
# 'jefe' se pasa desde fuera (−1 = deducelo tu). No se puede deducir SIEMPRE aqui: _active_enemies
# son los bichos que simula ESTA maquina, y el que se une a la pelea de otro no tiene ninguno, asi
# que el espejo se comia siempre la pista de "combate" aunque enfrente hubiera un jefe. El espejo la
# saca del roster, que ya trae la bandera (ver combat._fila_de_roster).
func _montar_pantalla_combate(combat: Node, jefe: int = -1, pe: PeleaViva = null) -> void:
	if pe == null:
		pe = pelea
	# EN LA SALA (etapa 3): la pelea va colgada de SU pelea (que cuelga del piso), sin dibujar y sin nada de pantalla:
	# ni musica, ni modal (pausaria el arbol, con todos los pisos dentro), ni mundo escondido, ni avisos. Varias a la vez.
	if Net.soy_sala:
		var capa := CanvasLayer.new()
		capa.layer = 100
		capa.visible = false
		capa.process_mode = Node.PROCESS_MODE_ALWAYS
		pe.add_child(capa)
		capa.add_child(combat)
		pe.capa = capa
		return
	# LA MUSICA DE PELEA. Va AQUI y no en _abrir_pelea porque por aqui pasan TODAS las peleas: la
	# tuya, la del espejo que se une a la de otro y la que te embiste. Enganchandola arriba, el que
	# se une entraria a pelear con la musica de la mazmorra puesta.
	#
	# Se APILA en vez de ponerse: al acabar, la de mazmorra vuelve donde estaba en vez de empezar
	# de cero cada vez que matas una rata.
	var hay_jefe: bool = _hay_jefe_en_pelea(pe) if jefe < 0 else jefe > 0
	Musica.apilar("jefe" if hay_jefe else "combate")
	# Y el ambiente de la mazmorra se calla mientras dure. Es POR MAQUINA: el compañero que se quede
	# fuera lo sigue oyendo, que es lo correcto -- el sigue ahi.
	Ambiente.pausar(true)
	# Si estabas recitando en el mapa, el canto se lo lleva la pelea por delante: el conjuro se
	# pierde y NO se cobra (ver casteo_mapa.interrumpir). Va aqui, en el sitio por el que pasan
	# TODAS las peleas —la tuya, la del espejo, la que te embiste—, y no en _abrir_pelea.
	var pnode: Node = get_tree().get_first_node_in_group("player")
	if pnode != null and pnode.has_method("interrumpir_casteo"):
		pnode.interrumpir_casteo()
	# Lo metemos en una CanvasLayer: asi NO le afecta la camara 2D de la
	# mazmorra (si no, la pantalla de combate sale descentrada).
	var layer := CanvasLayer.new()
	layer.layer = 100  # por encima de todo
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(layer)
	layer.add_child(combat)
	pe.capa = layer

	entrar_modal(Modal.COMBATE, layer)  # congela la mazmorra mientras luchas
	# ...y deja de PINTARLA: la pantalla de combate la tapa entera.
	# EN EL TACTICO NO: ahi la pelea ES el mapa. La capa es transparente y debajo tiene que verse la
	# mazmorra, con los cuerpos en su sitio y la arena dibujada en el suelo. La pausa se queda
	# puesta igual -- lo que se congela es el resto del piso, no el combate, que va con
	# PROCESS_MODE_ALWAYS como siempre.
	if not bool(combat.get("tactico")):
		esconder_mundo(true)
	# MULTI: que los demas sepan que estoy peleando. En multi el mundo NO se para, asi que las
	# paredes seguirian pariendo: saberlo les sirve para no plantarme un bicho en las narices
	# mientras estoy en una pantalla donde no puedo ni verlo (ver spawn_zone).
	Net.jugadores.avisar_combate(true)


# ABRE LA PANTALLA EN MODO ESPEJO (hito 5.4-C): me he unido a la pelea de otro. Aqui no se simula
# nada; se pinta lo que llegue por instantaneas. Devuelve la pantalla, o null si ya habia una.
func abrir_combate_espejo(roster: Dictionary) -> Node:
	if _active_layer != null:
		return null   # ya estoy en otra pantalla (una por maquina)
	cerrar_menus_abiertos()   # tampoco se espeja una pelea con un menu delante
	var combat := _combat_scene.instantiate()
	combat.pelea = pelea
	combat.process_mode = Node.PROCESS_MODE_ALWAYS
	# ¿LA PELEA ES EN EL MAPA? Lo dice quien la lleva: su roster trae la ARENA (el rectangulo, en
	# celdas) si es tactica. No se recalcula aqui: con el trazado de esta maquina podria salir otra
	# arena, y el que se atasca contra una pared que el otro no ve es un desincronizado de los caros.
	var arena: Array = roster.get("arena", [])
	var rect_arena := Rect2i()
	if arena.size() == 4:
		rect_arena = Rect2i(int(arena[0]), int(arena[1]), int(arena[2]), int(arena[3]))
	# La FORMA (03/10): sin ella (una version vieja, o la arena de siempre), el rectangulo entero.
	var mascara_arena: PackedByteArray = roster.get("arena_m", PackedByteArray())
	combat.tactico = rect_arena.has_area()
	combat.arena_celdas = rect_arena
	combat.arena_mascara = mascara_arena
	if combat.tactico:
		_log_zona_recibida(rect_arena, mascara_arena)
	combat.setup_espejo(roster)
	combat.combat_finished.connect(_on_combate_espejo_cerrado)
	# LA MUSICA SALE DEL ROSTER, no de _active_enemies: aqui no simulo ningun bicho, asi que la
	# deduccion de siempre daba "no hay jefe" y unirse a la pelea del Rey Slime sonaba a pelea de rata.
	_montar_pantalla_combate(combat, 1 if _hay_jefe_en_roster(roster) else 0)
	if combat.tactico:
		_montar_arena_tactica(rect_arena, mascara_arena)
	return combat


func _hay_jefe_en_roster(roster: Dictionary) -> bool:
	for fila in roster.get("enemigos", []):
		if bool((fila as Dictionary).get("jefe", false)):
			return true
	return false


# El espejo se cierra: NO hay resultados que volcar (los personajes que peleaban de verdad los
# lleva quien ejecuta la pelea, y sus vidas vuelven por el camino de siempre). Solo se recoge la
# pantalla y se devuelve el mundo.
#
# El desenganche de la red lo lleva Net.peleas.salir_del_espejo y NO cerrar_pelea, que es lo que habia
# aqui. La diferencia importa solo en un caso -cuando el que cierra soy YO, pulsando Continuar
# antes que el anfitrion-, pero en ese caso cerrar_pelea vaciaba _mis_en_pelea y tiraba a la basura
# el desgaste que venia de camino: salias de la pelea sin la excelia que habias ganado. Los demas
# cierres (el anfitrion cierra, me muero, se cae el anfitrion) ya llegan aqui con la red apagada
# por su cuenta, y para ellos salir_del_espejo no hace nada.
func _on_combate_espejo_cerrado(_won: bool = false, _hp := [], _mp := [], _en := [],
		_muertos := [], _ehp := [], _duenos := [], _eest := []) -> void:
	var acabada: bool = _pelea_en_pantalla_acabada()   # antes de soltar la pantalla (ver _olvidar_zona_de_mi_pelea)
	var huyo: bool = _huyo_en_pantalla(_huida_pj)      # (tambien antes: lo mira en la pantalla)
	salir_modal(_active_layer)
	esconder_mundo(false)
	_desmontar_arena_tactica(acabada)   # la arena y el encuadre de la camara, a su sitio
	_aplicar_huida(acabada, huyo)
	# ⚠️ LO QUE APILO _montar_pantalla_combate HAY QUE DESAPILARLO AQUI TAMBIEN. El espejo monta la
	# pantalla por el mismo sitio que una pelea de verdad, pero se cierra por OTRA funcion: como esto
	# faltaba, al pulsar Continuar en el espejo la musica de combate (o la de jefe) se quedaba en lo
	# alto de la pila para siempre y te seguia por la mazmorra, con el ambiente mudo encima. Bajar de
	# piso no lo arregla: Musica.poner solo corta la pila al CAMBIAR DE ESCENA, y la mazmorra entera
	# es la misma escena.
	Musica.desapilar()
	Ambiente.pausar(false)
	_bloquear_interaccion_jugador()
	Net.jugadores.avisar_combate(false)
	Net.peleas.salir_del_espejo()
	if is_instance_valid(_active_layer):
		_active_layer.queue_free()
	_active_layer = null


# Exigencia de extraccion de una CATEGORIA de cristal. Dentro de la tabla, el valor afinado a mano;
# por ENCIMA de la tabla se extrapola con pendiente fija (EXTRACTION_REQ_STEP), asi escala a
# cualquier categoria (10, 50, 100...) sin escribir cientos de entradas.
func exigencia_extraccion(categoria: int) -> float:
	return _extraction_req(categoria)

func _extraction_req(categoria: int) -> float:
	var cat: int = maxi(1, categoria)
	var ultimo: int = EXTRACTION_REQ_POR_TIER.size() - 1
	if cat <= ultimo:
		return float(EXTRACTION_REQ_POR_TIER[cat])
	return float(EXTRACTION_REQ_POR_TIER[ultimo]) + EXTRACTION_REQ_STEP * float(cat - ultimo)


# Abre el minijuego de extraccion sobre el cuerpo de un enemigo.
func start_extraction(corpse: Node) -> void:
	if _active_layer != null or corpse == null:
		return
	var data: EnemyData = corpse.data
	if data == null:
		return
	# MULTIJUGADOR: un cuerpo, un extractor. Se pide el candado a quien simula el piso; si es de
	# otro, avisa y no se abre nada. Cuando hay que esperar respuesta, la pantalla la abre despues
	# Net.extraccion._extraccion_concedida llamando aqui otra vez (ya con el permiso dado).
	if Net.activo and corpse.has_meta("net_id") and not corpse.has_meta("permiso_extraccion"):
		if not Net.extraccion.solicitar_extraccion(corpse.get_meta("net_id")):
			return
		corpse.set_meta("permiso_extraccion", true)

	# Categoria ponderada por el poder del bicho (t).
	var t: float = 0.5
	if corpse.has_method("poder_normalizado"):
		t = corpse.poder_normalizado()
	# El +1 del MUTANTE va dentro (ver EnemyData.categoria_cristal: la comparte el cadaver podrido).
	var categoria: int = data.categoria_cristal(t, bool(corpse.get("mutante")),
		StringName(corpse.get("mutacion")) if corpse.get("mutacion") != null else &"")
	# Destreza CONSOLIDADA (la del ultimo altar) y con el plato puesto si lo llevas: es la stat de
	# efecto fuera de combate. No se endurece al subir de nivel (a diferencia de la visible, que cae
	# a 0) y no se mueve con la excelia que aun no has descansado. Ver stat_consolidado_eff.
	var eff_destreza: int = int(round(stat_consolidado_eff("destreza")))
	var cu: ToolData = cuchillo()
	var tm: Dictionary = tool_mods(cu)

	# Exigencia por TIER del cristal (no por enemigo ni por piso): un t4 cuesta lo mismo lo saques
	# donde lo saques. La tabla cubre las categorias bajas y por encima se extrapola (ver _extraction_req).
	var req: float = maxf(1.0, _extraction_req(categoria))

	# Dificultad RELATIVA: exigencia del tier / tu DESTREZA (solo Destreza, con peso y suelo).
	# ~1 = a la par; >1 mas dificil. Subir Destreza sigue facilitando los tiers altos.
	var difficulty: float = req / (float(eff_destreza) * RECOLECCION_STAT_PESO + EXTRACTION_DESTREZA_FLOOR)
	# EL CUCHILLO SOLO ENSANCHA LA ZONA: su afinidad entra en el denominador de ESTA dificultad y de
	# ninguna otra. El marcador y las pulsaciones salen de la de arriba, como si no lo llevaras (asi lo
	# pidio el jefe: margen para acertar, no un minijuego mas lento ni mas corto). Por ir dividiendo,
	# el alivio decae solo con el tier del cristal, igual que en los otros minijuegos.
	var d_zona: float = _reto_recoleccion(req, float(eff_destreza), EXTRACTION_DESTREZA_FLOOR,
		float(tm["afinidad"]))
	var zone_ratio: float = clampf(EXTRACTION_BASE_ZONE / d_zona, 0.05, 0.35)

	# Pulsaciones: base del enemigo, ajustadas por la DIFICULTAD:
	#   dificil (enemigo muy superior) -> MAS pulsaciones (~2x = +1, ~3x = +2...);
	#   facil (tu muy superior) -> MENOS. El cuchillo NO resta (ver arriba).
	# El minimo baja a DOS: superar a un bicho tiene que notarse en que lo despachas rapido, y con
	# el suelo en tres, a un carnicero veterano una rata le costaba lo mismo que el primer dia. En
	# uno no se queda a proposito: una extraccion no puede ser un "toque y listo".
	var ajuste_hits: int = 0
	if difficulty >= 1.0:
		ajuste_hits = floori(difficulty) - 1
	else:
		ajuste_hits = -(floori(1.0 / difficulty) - 1)
	var required_hits: int = maxi(EXTRACTION_HITS_MIN,
		data.extraction_hits + ajuste_hits)
	# LA QUE ENSEÑA, aparte: con la Destreza INTERNA (lo ganado hasta el ultimo golpe) y SIN el plato.
	# Y SIN el cuchillo, al reves que la afinidad en los otros minijuegos: alli entra en la excelia
	# porque la herramienta quita golpes y asi la excelia POR GOLPE sale plana (ver _reto_recoleccion).
	# El cuchillo no quita ninguna pulsacion, asi que cada extraccion cuesta lo mismo y paga lo mismo.
	# Ni la zona ni las pulsaciones entran aqui: las dos estan topadas por jugabilidad y con ellas el
	# aprendizaje se congelaba.
	_last_extraction_reto = req / (float(stat_total("destreza"))
		* RECOLECCION_STAT_PESO + EXTRACTION_DESTREZA_FLOOR)
	# Lo que hace falta al CERRAR para el botin (ver _tirar_drop): el multiplicador del cuchillo se
	# fija aqui, con la exigencia del cristal que sale, y se lee alli.
	_extraccion_drop_mult = Upgrades.cuchillo_drop_mult(float(tm["afinidad"]), req)
	# Marcador: mas rapido cuanto mas DIFICIL (ahora la dificultad la pone el TIER, no el piso),
	# con TECHO y con SUELO (ver RECOLECCION_VEL_RETO_MIN: ser bueno no puede frenar el marcador).
	var marker_speed: float = EXTRACTION_BASE_MARKER \
		* clampf(difficulty, RECOLECCION_VEL_RETO_MIN, RECOLECCION_VEL_RETO_MAX)
	marker_speed = minf(marker_speed, EXTRACTION_MARKER_MAX)
	var speed_step: float = 0.15
	print("[reco] extraccion tier %d (req %.0f) · Destreza %.0f (crudo %d) -> reto %.2f (zona con cuchillo %.2f, paga %.2f)  (zona %.3f, marcador %.2f, pulsaciones %d)%s, perdona %d, drop x%.2f" % [
		categoria, req, stat_consolidado_eff("destreza"), stat_total("destreza"),
		difficulty, d_zona, _last_extraction_reto, zone_ratio, marker_speed, required_hits,
		_log_herramienta(cu, tm), int(tm["perdona"]), _extraccion_drop_mult])

	var ex: Control = _extraction_script.new()
	ex.process_mode = Node.PROCESS_MODE_ALWAYS
	ex.setup(categoria, required_hits, zone_ratio, marker_speed, speed_step, corpse,
		int(tm["perdona"]))
	ex.extraction_finished.connect(_on_extraction_finished.bind(corpse))
	# MULTIJUGADOR: el net_id del cuerpo, para poder DEVOLVER el candado si la extraccion se cancela
	# sola. Se guarda aqui porque en ese caso el nodo ya esta liberado cuando toca soltarlo.
	_extraccion_net_id = int(corpse.get_meta("net_id")) if corpse.has_meta("net_id") else 0
	# De rodillas junto al cuerpo, en el mapa (ver scripts/world/faena.gd).
	_abrir_faena("extraer", corpse, ex, cu, Modal.EXTRACCION)


# 'corpse' SIN tipar a proposito: al salir del piso a media extraccion se libera con la escena, y
# pasar una instancia liberada a un parametro TIPADO revienta en Godot 4 (la trampa de net.gd). Se
# lee siempre con is_instance_valid() antes de tocarlo.
func _on_extraction_finished(cristal: Cristal, progreso: float, corpse) -> void:
	salir_modal(_active_layer)
	_cerrar_faena()
	# El minijuego se juega con ESPACIO, que ahora es TAMBIEN la tecla de atacar/interactuar:
	# sin esto, la ultima pulsacion del minijuego te lanzaria contra el bicho que tengas al
	# lado nada mas volver al mapa.
	_bloquear_interaccion_jugador()
	var net_id: int = _extraccion_net_id
	_extraccion_net_id = 0
	if is_instance_valid(corpse):
		corpse.extracted = true  # ya no se puede volver a extraer
		# MULTIJUGADOR: avisar a quien simula el piso para que consuma el cuerpo DE VERDAD y suelte
		# el candado. Su baja despawnea los espejos de todos, asi que el cadaver desaparece para
		# todo el mundo y nadie puede volver a extraerlo.
		if Net.activo and corpse.has_meta("net_id"):
			Net.extraccion.notificar_extraido(corpse.get_meta("net_id"))
		if corpse.has_method("desvanecer"):
			corpse.desvanecer()  # el cuerpo se desvanece y desaparece
	elif Net.activo and net_id != 0:
		# MULTIJUGADOR: la extraccion se AUTO-CANCELO (el cuerpo se libero con el piso viejo porque
		# alguien me saco de aqui; ver extraction.gd). El cuerpo NO se ha consumido, asi que hay que
		# devolver el candado: si no, ese cuerpo se queda diciendo "lo trabaja tu compañero" para
		# siempre. El net_id se guarda al abrir porque aqui el nodo ya no existe para preguntarselo.
		Net.extraccion.soltar_extraccion(net_id)
	if is_instance_valid(_active_layer):
		_active_layer.queue_free()
	_active_layer = null

	if cristal != null and not cristal.se_pierde():
		cristales.anadir(cristal)
		# Pasiva RNG de extraccion: tira por conseguirla y, si la tienes, un cristal extra igual.
		rodar_pasiva("reco_extraccion")
		if tiene_pasiva("reco_extraccion"):
			var extra := Cristal.new()
			extra.categoria = cristal.categoria
			extra.calidad = cristal.calidad
			cristales.anadir(extra)
			print("[pasiva] +1 cristal por 'Pulso de joyero'.")
		print("Obtienes cristal categoria ", cristal.categoria,
			" (", cristal.calidad_texto(), "). Total: ", cristales.total())
		var cant_cristal: int = 2 if tiene_pasiva("reco_extraccion") else 1
		_aviso_recogida("Cristal T%d" % cristal.categoria, cant_cristal, cristal.calidad_texto())
		# Destreza: subes mas cuanto mas dificil era el cuerpo PARA TI. Mismo trato exacto que las
		# otras tres profesiones (ver _on_herboristeria_finished y sus hermanas): la dificultad
		# cruda -> curva_reto -> ganar, con los mismos pivote/pendiente/tope. Asi un veterano
		# destripando ratas deja de aprender, y un tier alto le sigue enseñando.
		ganar_recoleccion("destreza", curva_reto(_last_extraction_reto, EXTRACTION_DESTREZA_PIVOTE,
			EXTRACTION_DESTREZA_SLOPE, EXTRACTION_DESTREZA_RETO_MAX), GAIN_DESTREZA_MINIJUEGO)
	else:
		print("El cristal se rompio: lo has perdido.")
		# Y AUN ASI entrena, en proporcion a las pulsaciones que clavaste. Esta era la unica de las
		# cuatro profesiones que al fallar no pagaba NADA (el ganar estaba dentro del bloque de
		# exito), asi que un cristal de tier alto que se te partia en la ultima pulsacion —lo mas
		# dificil que habias hecho— no enseñaba nada. Ver ganar_recoleccion.
		if cristal != null:
			ganar_recoleccion("destreza", curva_reto(_last_extraction_reto, EXTRACTION_DESTREZA_PIVOTE,
				EXTRACTION_DESTREZA_SLOPE, EXTRACTION_DESTREZA_RETO_MAX), GAIN_DESTREZA_MINIJUEGO,
				RETO_MAX, progreso, false)

	# Lo que deja el bicho (probabilidad baja; en pruebas, 100%). La CALIDAD del material
	# la hereda de TU cristal: si lo sacaste intacto, el material sale intacto (premia el
	# minijuego, no el grindeo).
	if cristal != null and is_instance_valid(corpse) and corpse.data != null:
		_tirar_drop(corpse, _calidad_material_de_cristal(cristal.calidad))


# Tira (o no) lo que suelta el monstruo. Son DOS tiradas independientes, y esa separacion
# es justo el punto del modelo de familias:
#   - el material CORRIENTE (la baba): frecuente, va a las pociones.
#   - el NUCLEO: raro de verdad, va a mejorar el equipo.
# Un bicho puede dejar los dos, uno, o ninguno. Aparecen en el SUELO (se recogen con F)
# DESPUES de que el cuerpo se desvanezca.
# Calidad de UNA pieza que suelta el cuerpo, con el Pulso de joyero puesto. Se tira POR PIEZA (una
# piel puede salir pura y su nucleo no), y solo si la extraccion fue PERFECTA: la calidad del
# material la hereda del cristal (ver _calidad_material_de_cristal), asi que INTACTO aqui significa
# exactamente "sacaste el cristal sin una grieta".
func _calidad_joyero(calidad: MaterialItem.Calidad, joyero: bool) -> MaterialItem.Calidad:
	if not joyero or calidad != MaterialItem.Calidad.INTACTO:
		return calidad
	if randf() >= PASIVA_RECO_PURO:
		return calidad
	return MaterialItem.Calidad.PURO


func _tirar_drop(corpse: Node, calidad: MaterialItem.Calidad) -> void:
	var data: EnemyData = corpse.data
	var caidos: Array[MaterialItem] = []

	# Factor por PROFUNDIDAD: el mismo bicho rinde menos en los pisos donde acaba de aparecer y
	# llega al 100% mas abajo. Es lo que hace que bajar a por SU material compense. Afecta a las
	# dos tiradas por igual, y los jefes salen a 1.0 solos (ver EnemyData.drop_factor_piso).
	# EL PISO DEL CADAVER, no el de la maquina (30/10): en la sala, que lleva varios pisos, current_floor no es el suyo.
	var f_piso: float = data.drop_factor_piso(PisoVivo.numero_de(corpse))

	# PULSO DE JOYERO: sube las DOS probabilidades (ver PASIVA_JOYERO_*) y, si la extraccion salio
	# perfecta, cada pieza que caiga puede salir PURA. El bonus se suma DESPUES del factor de piso:
	# es tu pulso, no el bicho, asi que no se diluye por bajar a un piso donde ese bicho rinde poco.
	var joyero: bool = tiene_pasiva("reco_extraccion")
	var mas: float = PASIVA_JOYERO_DROP if joyero else 0.0
	var mas_n: float = PASIVA_JOYERO_NUCLEO if joyero else 0.0

	# PLATO DE LA FORTUNA (🍀). Dos palancas distintas y las dos del LIDER: el botin cae al suelo para
	# el grupo entero, asi que no tiene sentido promediar quien ha comido que.
	#   - suerte: MULTIPLICA las probabilidades. Va antes del clamp para que no regale un 100%.
	#   - doble:  cuando el material ya ha salido, a veces sale el doble. Se tira aparte a proposito —
	#     asi el golpe de suerte se ve (sale el DOBLE de baba, no un 3% mas de nada).
	# La tirada de cocina de mas abajo NO las lleva, por lo mismo que no lleva el factor de piso.
	var lid: PersonajeData = lider()
	var suerte: float = lid.estados_drop_mult if lid != null else 1.0
	var doble: float = lid.estados_drop_doble if lid != null else 0.0

	# MUTANTE (mini-jefe): suelta como dos. Se aplica a las dos tiradas de material y NO a la de
	# cocina: lo que tiene que compensar de pelear un mini-jefe es su NUCLEO, que es lo que va al
	# equipo; que un bicho enorme deje el doble de filetes no le interesa a nadie.
	var mut: float = float(EnemyData.mult_mutante(bool(corpse.get("es_boss")), corpse.data.grado_de(true,
		StringName(corpse.get("mutacion")) if corpse.get("mutacion") != null else &""))["botin"]) \
		if bool(corpse.get("mutante")) else 1.0

	# CUCHILLO DE DESOLLAR: multiplica, como la suerte, lo que ya tiene el bicho (ver
	# Upgrades.cuchillo_drop_mult). Solo material y nucleo: la carne se queda como esta, lo pidio el jefe.
	var cuchillo_m: float = _extraccion_drop_mult
	_extraccion_drop_mult = 1.0
	var chance: float = 1.0 if dev_force_drop else clampf(data.drop_chance * f_piso * suerte * mut * cuchillo_m + mas, 0.0, 1.0)
	if data.drop_material != null and randf() < chance:
		var cuantos: int = randi_range(maxi(1, data.drop_cantidad_min), maxi(1, data.drop_cantidad_max))
		if doble > 0.0 and randf() < doble:
			cuantos *= 2
		for _i in range(cuantos):
			caidos.append(MaterialItem.crear(data.drop_material, _calidad_joyero(calidad, joyero)))

	var chance_n: float = 1.0 if dev_force_drop else clampf(data.nucleo_chance * f_piso * suerte * mut * cuchillo_m + mas_n, 0.0, 1.0)
	if data.nucleo != null and randf() < chance_n:
		caidos.append(MaterialItem.crear(data.nucleo, _calidad_joyero(calidad, joyero)))
		# El nucleo tambien puede salir doble: es lo caro, y dejarlo fuera haria que el plato solo se
		# notase en la baba, que es justo lo que menos falta te hace.
		if doble > 0.0 and randf() < doble:
			caidos.append(MaterialItem.crear(data.nucleo, _calidad_joyero(calidad, joyero)))

	# LA RUNA (08/10/2026): casi nunca del normal, mucho de sus mutantes (Runas.DROP_RUNA por grado). Sin factor de
	# piso, suerte ni cuchillo: es lo que se gana por PELEARSE con el mutante, no por desollar bien.
	if data.drop_runa != null:
		var grado: int = data.grado_de(bool(corpse.get("mutante")),
			StringName(corpse.get("mutacion")) if corpse.get("mutacion") != null else &"")
		var p_runa: float = 1.0 if dev_force_drop else float(Runas.DROP_RUNA[clampi(grado, 0, Runas.DROP_RUNA.size() - 1)])
		if randf() < p_runa:
			caidos.append(MaterialItem.crear(data.drop_runa, MaterialItem.Calidad.NORMAL))

	# TERCERA tirada, la de COCINA (carne, y mañana pescado). Va aparte de las dos de arriba y no la
	# tocan ni el factor de piso ni el Pulso de joyero, a proposito:
	#   - el factor de piso existe para que bajar a por EL MATERIAL de un bicho compense; la carne es
	#     un ingrediente, y una rata del piso 1 tiene la misma que la del 4.
	#   - el joyero es una pasiva de EXTRACCION de cristales: no hace mejor carnicero a nadie.
	var chance_x: float = 1.0 if dev_force_drop else clampf(data.drop_extra_chance, 0.0, 1.0)
	if data.drop_extra != null and randf() < chance_x:
		var cuantos_x: int = randi_range(maxi(1, data.drop_extra_min), maxi(1, data.drop_extra_max))
		for _i in range(cuantos_x):
			caidos.append(MaterialItem.crear(data.drop_extra, calidad))

	if caidos.is_empty():
		return

	var pos: Vector2 = corpse.global_position
	var parent: Node = corpse.get_parent()

	# Esperamos a que el cuerpo termine de desvanecerse, y entonces dejamos lo suyo
	# en el suelo donde estaba.
	await get_tree().create_timer(0.7).timeout
	if parent == null or not is_instance_valid(parent):
		return
	for item in caidos:
		var donde: Vector2 = pos + Vector2(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0))
		# MULTIJUGADOR: por la red, para que el suelo sea el MISMO para todos y lo arbitre el host
		# (quien llega primero se lo lleva). Era el unico drop del juego que se plantaba en local
		# saltandose Net: el compañero no llegaba a ver el botin siquiera. Misma via que soltar_item.
		Net.suelo.solicitar_soltar(item, donde)
		print("El monstruo deja en el suelo: ", item.nombre(), " (", item.calidad_texto(), ")")


# Calidad del material que cae, HEREDADA de la del cristal que extrajiste (mismo enum en
# Cristal y MaterialItem). Asi lo que dejas el bicho refleja como te salio el minijuego:
# cristal intacto -> material intacto. Unico matiz: un cristal ROTO (se pierde) no deja el
# material tambien roto (seria doble castigo y ademas ROTO se descarta): baja a DAÑADO, que
# el material bruto -baba, cuero- es mas resistente que el cristal fragil y sobrevive pobre.
func _calidad_material_de_cristal(cal: int) -> MaterialItem.Calidad:
	return mini(int(cal), int(MaterialItem.Calidad.DANADO))


# ============================================================
#  RECOLECCION: mineria (veta -> pico -> FUERZA) y herboristeria (planta -> hoz -> DESTREZA)
#  Los dos abren su pantalla igual que la extraccion (CanvasLayer + arbol en pausa), pero
#  el minijuego de dentro NO se parece: ver mining.gd y harvest.gd.
# ============================================================

# Cuanto exige un material A ESA PROFUNDIDAD (la roca esta mas apretada abajo).
# El piso es parametro (y no siempre current_floor) porque los ENCARGOS calculan lo que pasaria en un
# piso al que no estas: se manda gente al 5 desde el pueblo.
func _exigencia_material(m: MaterialData, piso: int = -1) -> float:
	if m == null:
		return 1.0
	var p: int = current_floor if piso < 0 else piso
	return maxf(1.0, m.exigencia * pow(RECOLECCION_PISO_FACTOR, float(p - 1)))


# DIFICULTAD de un minijuego de recoleccion: lo duro que es el material contra tu stat (con suelo).
# ~1 = a la par. La comparten los cinco, por eso vive aqui y no copiada en cada start_*.
#
# CADA MINIJUEGO LA LLAMA DOS VECES, y la diferencia esta solo en la stat que le pasa:
#   - la 'd' que ARMA el minijuego  -> stat_consolidado_eff(): lo del ultimo altar, CON el plato.
#     Comer te facilita la accion, y la excelia que aun no has consolidado no cuenta todavia.
#   - la 'd_reto' que PAGA la excelia -> stat_total(): el interno crudo y SIN plato. Lo que aprendes
#     no puede depender de lo que hayas cenado (ver el aviso de stat_total).
# Antes era UNA sola sobre stat_total_eff (interno + plato), que juntaba los dos errores.
#
# 'afinidad' es lo que aporta la HERRAMIENTA (Upgrades.tool_mods) y entra en el DENOMINADOR, o sea
# que una herramienta mejor te mide como si fueras mas bueno en ese oficio. Ver el bloque de
# TOOL_AFINIDAD_TIER en upgrades.gd para el porque va aqui y no ensanchando la ventana. Y va en LAS
# DOS: eso NO se separa. Estuvo separado (con herramienta para el minijuego, sin ella para la
# excelia) con la idea de que craftear un pico no te recortara la Fuerza por veta, y MEDIDO hacia lo
# contrario de lo que decia querer: como el pico ademas quita GOLPES, el nodo pagaba lo mismo pero
# costaba menos, o sea un +50% de excelia POR GOLPE DADO — la herramienta regalaba entrenamiento,
# justo lo que la cabecera de tool_data.gd dice que no debe hacer. Acopladas, la excelia por golpe
# se queda PLANA (~0.5 con y sin pico).
#
# 'stat' va en FLOAT y no en int: el plato sale con decimales, y redondearlo aqui se comia buena
# parte del bonus en las stats bajas, que es justo donde se tiene que notar.
func _reto_recoleccion(exigencia: float, stat: float, suelo: float, afinidad: float = 0.0) -> float:
	return exigencia / (stat * RECOLECCION_STAT_PESO + suelo + afinidad)


# Coletilla de la herramienta para el log de los tres minijuegos. Es EL instrumento con el que se
# mide el balance de las herramientas: si no sale por consola, ajustar TOOL_AFINIDAD_TIER es a ciegas.
func _log_herramienta(t: ToolData, tm: Dictionary) -> String:
	if not es_herramienta_forjada(t):
		return "  ·  sin herramienta (basica)"
	var m: Dictionary = meta_de(t)
	return "  ·  %s T%d %s (banda %d): afinidad +%.0f, -%d" % [
		t.tipo_texto(), int(m.get("tier", 1)),
		Upgrades.rareza_nombre(int(m.get("rareza", 0))), int(m.get("banda", 0)),
		float(tm["afinidad"]), int(tm["golpes_menos"])]


# --- MINERIA ---
# 'nodo' va SIN TIPAR (es un ResourceNode, que no tiene class_name): asi GDScript deja
# leerle lo suyo (material_data, celda) sin pelearse con el tipo estatico.
func start_mineria(nodo) -> void:
	if _active_layer != null or nodo == null or nodo.material_data == null:
		return
	var m: MaterialData = nodo.material_data
	var p: ToolData = pico()
	var tm: Dictionary = tool_mods(p)

	# DOS dificultades: la que ARMA el minijuego y la que PAGA la excelia. Ver _reto_recoleccion para
	# el reparto (consolidado+plato vs interno crudo) y por que la afinidad del pico va en LAS DOS.
	var d: float = _reto_recoleccion(_exigencia_material(m), stat_consolidado_eff("fuerza"),
		MINERIA_FUERZA_FLOOR, float(tm["afinidad"]))
	var d_reto: float = _reto_recoleccion(_exigencia_material(m), float(stat_total("fuerza")),
		MINERIA_FUERZA_FLOOR, float(tm["afinidad"]))

	# La Fuerza ensancha la franja optima Y la baja (no necesitas cargar tanto el pico).
	var ancho: float = clampf(MINERIA_BASE_VENTANA / d, 0.06, 0.30)
	var ini: float = clampf(0.45 * d, 0.15, 1.0 - ancho - 0.05)
	var carga: float = MINERIA_BASE_CARGA \
		* clampf(d, RECOLECCION_VEL_RETO_MIN, RECOLECCION_VEL_RETO_MAX) \
		+ 0.06 * float(current_floor - 1)
	# El techo se aplica AL FINAL, con el piso ya dentro: si se aplicara antes, la profundidad
	# volveria a colarse por encima de el.
	carga = clampf(carga, MINERIA_CARGA_MIN, MINERIA_CARGA_MAX)
	var golpes: int = clampi(roundi(MINERIA_GOLPES_BASE * d), 2, 8) - int(tm["golpes_menos"])
	golpes = maxi(2, golpes)

	_last_reco_reto = d_reto
	print("[reco] mineria %s · piso %d · Fuerza %.0f (crudo %d) · exigencia %.0f -> reto %.2f (paga %.2f)  (franja %.3f, carga %.2f, golpes %d)%s" % [
		m.nombre, current_floor, stat_consolidado_eff("fuerza"), stat_total("fuerza"),
		_exigencia_material(m), d, d_reto, ancho, carga, golpes,
		_log_herramienta(p, tm)])
	var ex: Control = _mining_script.new()
	ex.process_mode = Node.PROCESS_MODE_ALWAYS
	ex.setup(m, golpes, ini, ancho, carga)
	ex.mineria_finished.connect(_on_mineria_finished.bind(nodo))
	_abrir_faena("picar", nodo, ex, p)


func _on_mineria_finished(item: MaterialItem, progreso: float, nodo) -> void:
	_cerrar_recoleccion(nodo)
	if item == null:
		return
	if not item.se_pierde():
		guardar_material(item)
		descubrir(item.data)
		# Pasiva RNG: +1 al botin, y esa pieza extra puede salir PURA si la recogida fue perfecta.
		var cal_extra: int = _botin_extra_reco("reco_mineria", item.data, int(item.calidad))
		print("Sacas ", item.nombre(), " (", item.calidad_texto(), "). Materiales: ", bolsa.total())
		_aviso_recogida(item.nombre(), 1, item.calidad_texto())
		if cal_extra == int(MaterialItem.Calidad.PURO):
			_aviso_recogida(item.nombre(), 1, "¡PURO!")
	else:
		print("La veta se deshace en escombro: no sacas nada.")
	# La FUERZA se entrena aunque la pieza salga rota (has picado igual), pero en proporcion a los
	# golpes que llegaste a dar bien: ver ganar_recoleccion.
	ganar_recoleccion("fuerza", curva_reto(_last_reco_reto, MINERIA_PIVOTE, MINERIA_SLOPE, MINERIA_RETO_MAX),
		GAIN_FUERZA_MINERIA, RETO_MAX_FISICO, progreso, not item.se_pierde())


# --- HERBORISTERIA ---
func start_herboristeria(nodo) -> void:
	if _active_layer != null or nodo == null or nodo.material_data == null:
		return
	var m: MaterialData = nodo.material_data
	var h: ToolData = hoz()
	var tm: Dictionary = tool_mods(h)

	# La que arma el minijuego y la que paga la excelia. Ver _reto_recoleccion.
	var d: float = _reto_recoleccion(_exigencia_material(m), stat_consolidado_eff("destreza"),
		HERB_DESTREZA_FLOOR, float(tm["afinidad"]))
	var d_reto: float = _reto_recoleccion(_exigencia_material(m), float(stat_total("destreza")),
		HERB_DESTREZA_FLOOR, float(tm["afinidad"]))

	var nucleo: float = clampf(HERB_BASE_NUCLEO / d, 0.015, 0.14)
	var borde: float = nucleo * HERB_BORDE_MULT
	# El techo (HERB_VEL_MAX) estaba declarado pero NO se aplicaba: la pasada podia dispararse
	# con el piso y volverse imposible de seguir con la vista, que es justo lo que el techo
	# existia para evitar. Ahora se aplica, y con el suelo comun al otro lado.
	var vel: float = HERB_BASE_VEL \
		* clampf(d, RECOLECCION_VEL_RETO_MIN, RECOLECCION_VEL_RETO_MAX) \
		+ 0.05 * float(current_floor - 1)
	vel = minf(vel, HERB_VEL_MAX)
	# Mas cortes (tope 8, antes 5) para compensar el techo de velocidad mas bajo (HERB_VEL_MAX):
	# un material exigente pide mas tallos seguibles en vez de una sola pasada imposible.
	var cortes: int = clampi(2 + floori(d), 2, 8) - int(tm["golpes_menos"])
	cortes = maxi(2, cortes)

	_last_reco_reto = d_reto
	print("[reco] herboristeria %s · piso %d · Destreza %.0f (crudo %d) · exigencia %.0f -> reto %.2f (paga %.2f)  (nucleo %.3f, vel %.2f, cortes %d)%s" % [
		m.nombre, current_floor, stat_consolidado_eff("destreza"), stat_total("destreza"),
		_exigencia_material(m), d, d_reto, nucleo, vel, cortes,
		_log_herramienta(h, tm)])
	var ex: Control = _harvest_script.new()
	ex.process_mode = Node.PROCESS_MODE_ALWAYS
	ex.setup(m, cortes, nucleo, borde, vel)
	ex.recoleccion_finished.connect(_on_herboristeria_finished.bind(nodo))
	_abrir_faena("segar", nodo, ex, h)


func _on_herboristeria_finished(item: MaterialItem, progreso: float, nodo) -> void:
	_cerrar_recoleccion(nodo)
	if item == null:
		return
	if not item.se_pierde():
		guardar_material(item)
		descubrir(item.data)
		# Pasiva RNG: +1 al botin, y esa pieza extra puede salir PURA si la recogida fue perfecta.
		var cal_extra: int = _botin_extra_reco("reco_herboristeria", item.data, int(item.calidad))
		print("Recoges ", item.nombre(), " (", item.calidad_texto(), "). Materiales: ", bolsa.total())
		_aviso_recogida(item.nombre(), 1, item.calidad_texto())
		if cal_extra == int(MaterialItem.Calidad.PURO):
			_aviso_recogida(item.nombre(), 1, "¡PURO!")
	else:
		print("La planta queda hecha jirones: no sirve.")
	# Como sus hermanas: entrena aunque la planta quede hecha jirones, en proporcion a los cortes
	# limpios que le llegaste a dar (ver ganar_recoleccion).
	ganar_recoleccion("destreza", curva_reto(_last_reco_reto, HERB_PIVOTE, HERB_SLOPE, HERB_RETO_MAX),
		GAIN_DESTREZA_PLANTA, RETO_MAX, progreso, not item.se_pierde())


# --- TALADO ---
func start_talado(nodo) -> void:
	if _active_layer != null or nodo == null or nodo.material_data == null:
		return
	var m: MaterialData = nodo.material_data
	var a: ToolData = hacha()
	var tm: Dictionary = tool_mods(a)

	# La que arma el minijuego y la que paga la excelia. Ver _reto_recoleccion.
	var d: float = _reto_recoleccion(_exigencia_material(m), stat_consolidado_eff("agilidad"),
		TALA_AGILIDAD_FLOOR, float(tm["afinidad"]))
	var d_reto: float = _reto_recoleccion(_exigencia_material(m), float(stat_total("agilidad")),
		TALA_AGILIDAD_FLOOR, float(tm["afinidad"]))

	# La Agilidad ensancha la ventana del hachazo y frena el tempo. El hacha, al bajar la dificultad,
	# hace las dos cosas a la vez y ademas quita hachazos: por eso se nota como "esta hacha va
	# conmigo" y no como un numerito suelto (ver Upgrades.TOOL_AFINIDAD_TIER).
	var ancho: float = clampf(TALA_BASE_VENTANA / d, 0.05, 0.26)
	var tempo: float = TALA_BASE_TEMPO \
		* clampf(d, RECOLECCION_VEL_RETO_MIN, RECOLECCION_VEL_RETO_MAX) \
		+ 0.05 * float(current_floor - 1)
	tempo = minf(tempo, TALA_TEMPO_MAX)
	# SUELO 2, como la mineria y la herboristeria. Era 4, y sin ninguna razon escrita: el talado era
	# el unico de los tres con suelo propio. Lo malo no era el tronco de inicio, era que ese 4 se
	# comia el -N de la herramienta justo arriba — una hacha EPICA y una PRISTINA de veta profunda
	# daban los mismos 4 hachazos en las CUATRO maderas, o sea que la mejor del juego no se
	# distinguia de una decente. Con 2 se separan, y el material facil se despacha igual de rapido
	# que una veta de cobre o un tallo, que es lo coherente.
	var hachazos: int = clampi(roundi(TALA_HACHAZOS_BASE * d), 2, 9) - int(tm["golpes_menos"])
	hachazos = maxi(2, hachazos)

	_last_reco_reto = d_reto
	print("[reco] talado %s · piso %d · Agilidad %.0f (crudo %d) · exigencia %.0f -> reto %.2f (paga %.2f)  (ventana %.3f, tempo %.2f, hachazos %d)%s" % [
		m.nombre, current_floor, stat_consolidado_eff("agilidad"), stat_total("agilidad"),
		_exigencia_material(m), d, d_reto, ancho, tempo, hachazos,
		_log_herramienta(a, tm)])
	var ex: Control = _talado_script.new()
	ex.process_mode = Node.PROCESS_MODE_ALWAYS
	ex.setup(m, hachazos, ancho, tempo)
	ex.talado_finished.connect(_on_talado_finished.bind(nodo))
	_abrir_faena("talar", nodo, ex, a)


func _on_talado_finished(item: MaterialItem, progreso: float, nodo) -> void:
	_cerrar_recoleccion(nodo)
	if item == null:
		return
	if not item.se_pierde():
		guardar_material(item)
		descubrir(item.data)
		# Pasiva RNG: +1 al botin, y esa pieza extra puede salir PURA si la recogida fue perfecta.
		var cal_extra: int = _botin_extra_reco("reco_talado", item.data, int(item.calidad))
		print("Sacas ", item.nombre(), " (", item.calidad_texto(), "). Materiales: ", bolsa.total())
		_aviso_recogida(item.nombre(), 1, item.calidad_texto())
		if cal_extra == int(MaterialItem.Calidad.PURO):
			_aviso_recogida(item.nombre(), 1, "¡PURO!")
	else:
		print("El tronco se raja en astillas: no sacas nada.")
	# Como en la mineria: la Agilidad se entrena aunque el tronco se raje, pero SEGUN LO QUE HICISTE
	# (ver ganar_recoleccion): siete hachazos limpios de nueve enseñan, aunque no te lleves la madera.
	ganar_recoleccion("agilidad", curva_reto(_last_reco_reto, TALA_PIVOTE, TALA_SLOPE, TALA_RETO_MAX),
		GAIN_AGILIDAD_TALA, RETO_MAX_FISICO, progreso, not item.se_pierde())


# --- PESCA ---
# El cuarto minijuego, y el unico que NO esconde el mundo. 'nodo' va sin tipar (es un FishingSpot,
# que no tiene class_name), como en los otros tres.
#
# Ojo con lo que NO hace esto: no llama a _abrir_pantalla ni a esconder_mundo. La pantalla se monta
# a mano, en una capa que se pega a un lado y deja ver el charco, el hilo y al pez agitandose. Y el
# MODAL ya lo empujo el estanque al lanzar la caña (fishing_spot._lanzar): el bloqueo del jugador
# empieza cuando echas el sedal, no cuando aparece la barra.
func start_pesca(nodo, data: MaterialData, cm: float) -> void:
	if _active_layer != null or nodo == null or data == null:
		return
	var c: ToolData = cana()
	var tm: Dictionary = tool_mods(c)

	# Misma tuberia de dificultad que las otras tres: una arma el minijuego y otra paga la excelia,
	# con la afinidad de la caña DENTRO de las dos (ver el bloque largo de _reto_recoleccion).
	var d: float = _reto_recoleccion(_exigencia_material(data), stat_consolidado_eff("resistencia"),
		PESCA_RESISTENCIA_FLOOR, float(tm["afinidad"]))
	var d_reto: float = _reto_recoleccion(_exigencia_material(data), float(stat_total("resistencia")),
		PESCA_RESISTENCIA_FLOOR, float(tm["afinidad"]))

	# La Resistencia ENSANCHA tu tramo (aguantas al pez con mas margen) y CALMA la barra: el pez se
	# mueve mas despacio para ti y la tension sube mas rapido. No pesca por ti: sigues teniendo que
	# seguirlo con la mano.
	var tramo: float = clampf(PESCA_BASE_TRAMO / d, PESCA_TRAMO_MIN, PESCA_TRAMO_MAX)
	var vel: float = minf(PESCA_BASE_VEL * clampf(d, RECOLECCION_VEL_RETO_MIN, RECOLECCION_VEL_RETO_MAX)
		+ 0.03 * float(current_floor - 1), PESCA_VEL_MAX)
	var erratico: float = minf(PESCA_BASE_ERRATICO * d, PESCA_ERRATICO_MAX)
	var sube: float = maxf(PESCA_SUBE_BASE / d, PESCA_SUBE_MIN)
	var baja: float = minf(PESCA_BAJA_BASE * d, PESCA_BAJA_MAX)

	_last_reco_reto = d_reto
	print("[reco] pesca %s (%.0f cm) · piso %d · Resistencia %.0f (crudo %d) · exigencia %.0f -> reto %.2f (paga %.2f)  (tramo %.3f, vel %.2f, err %.2f, +%.2f/-%.2f)%s" % [
		data.nombre, cm, current_floor, stat_consolidado_eff("resistencia"), stat_total("resistencia"),
		_exigencia_material(data), d, d_reto,
		tramo, vel, erratico, sube, baja, _log_herramienta(c, tm)])

	var ex: Control = _fishing_script.new()
	ex.process_mode = Node.PROCESS_MODE_ALWAYS
	ex.setup(data, cm, tramo, vel, erratico, sube, baja)
	ex.pesca_finished.connect(_on_pesca_finished.bind(nodo))

	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(layer)
	layer.add_child(ex)
	_active_layer = layer


# La barra ha terminado. AQUI NO SE COBRA EL PEZ: solo se cierra la capa y se le dice al estanque
# como fue. El pez es tuyo cuando LLEGA A TUS MANOS por el hilo (ver cobrar_pesca), ni un frame
# antes -- que es justo lo que se pidio: nada de "has conseguido X" con el bicho aun en el agua.
func _on_pesca_finished(logrado: bool, progreso: float, nodo) -> void:
	if is_instance_valid(_active_layer):
		_active_layer.queue_free()
	_active_layer = null
	# La RESISTENCIA se entrena aunque se te escape, en proporcion a lo que aguantaste: ver
	# ganar_recoleccion. Se paga aqui (y no en cobrar_pesca) porque el esfuerzo fue la pelea.
	ganar_recoleccion("resistencia", curva_reto(_last_reco_reto, PESCA_PIVOTE, PESCA_SLOPE, PESCA_RETO_MAX),
		GAIN_RESISTENCIA_PESCA, RETO_MAX_FISICO, progreso, logrado)
	# Pescar hace ruido: el mismo alboroto que picar una veta.
	sumar_alboroto(ALBOROTO_RECOLECTAR)
	if is_instance_valid(nodo) and nodo.has_method("terminar_lucha"):
		nodo.terminar_lucha(logrado)


# EL PEZ YA ESTA EN TUS MANOS. Lo llama el estanque cuando el bicho termina de venir por el hilo.
# Es el unico sitio donde el pez entra en la bolsa y donde salta el aviso de material obtenido.
func cobrar_pesca(data: MaterialData, cm: float) -> void:
	print("Pescas %s de %.1f cm." % [data.nombre, cm])
	_embolsar_pez(data, cm)
	# Pasiva RNG de recoleccion. No pasa por _botin_extra_reco (que clona la calidad de la pieza
	# original) porque el eje del pez no es la calidad sino la TALLA: la pieza extra se sortea entera,
	# asi que puede salirte mas grande que la que acabas de sacar. Y con eso, batirte el record.
	rodar_pasiva("reco_pesca")
	if tiene_pasiva("reco_pesca"):
		print("[pasiva] +1 %s por 'Muñeca de pescador'." % data.nombre)
		_embolsar_pez(data, data.talla_desde(MaterialData.tirada_talla()))


func _embolsar_pez(data: MaterialData, cm: float) -> void:
	var item := MaterialItem.crear(data, MaterialItem.Calidad.NORMAL)
	item.cm = cm
	# El REGISTRO va ANTES de embolsar: es lo que decide si esta pieza lleva corona, y el inventario
	# se lo pregunta al registro (MaterialItem.es_record).
	var record: bool = apuntar_pesca(data.id, cm)
	var corona: int = item.corona()
	# La CORONA es lo gordo y va primero: es un premio permanente de la especie, no un "por ahora".
	var nueva: bool = corona != MaterialData.Corona.NINGUNA and not tiene_corona(data.id, corona)
	apuntar_corona(data.id, corona)
	guardar_material(item)
	descubrir(data)
	_aviso_recogida(item.nombre(), 1, "%s cm" % StatusEffects.num(snappedf(cm, 0.1)))
	if corona != MaterialData.Corona.NINGUNA:
		print("[pesca] %s: %s (%.1f cm)" % [data.nombre, MaterialData.corona_texto(corona), cm])
		_aviso_recogida(item.nombre(), 1, "¡%s%s!" % [
			MaterialData.corona_texto(corona).to_upper(), "  (NUEVA)" if nueva else ""])
	elif record:
		_aviso_recogida(item.nombre(), 1, "tu mayor hasta ahora")


# Dificultad del ultimo minijuego de recoleccion (para la ganancia de stat al terminar).
var _last_reco_reto: float = 1.0


# Aviso de RECOGIDA a la izquierda (el feed de pildoras del HUD). No bloqueante; si no hay HUD en
# escena (p.ej. en pruebas) no pasa nada. Mismo patron que los toasts de pasivas: via grupo "hud".
func _aviso_recogida(nombre: String, cantidad: int = 1, calidad_txt: String = "") -> void:
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("mostrar_recogida"):
		hud.mostrar_recogida(nombre, cantidad, calidad_txt)


# Monta la pantalla de un minijuego encima del mapa y congela el mundo. Lo comparten la
# mineria y la herboristeria (la extraccion lo hace a mano por su cuenta, ya estaba escrito).
func _abrir_pantalla(pantalla: Control, modal: int = Modal.RECOLECCION) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(layer)
	layer.add_child(pantalla)
	_active_layer = layer
	entrar_modal(modal, layer)
	esconder_mundo(true)
	# Ahora el minijuego es un medidor pequeño (ver MedidorFaena): en esta pantalla de respaldo se
	# centra, que es donde iba cuando ocupaba la pantalla entera.
	pantalla.position = ((pantalla.get_viewport_rect().size - pantalla.size) * 0.5).round()


# LA FAENA EN EL MAPA (ver scripts/world/faena.gd): el hermano de _abrir_pantalla para los minijuegos
# que ya se ven jugando. NO esconde el mundo -- es justo lo que se quiere ver --, y el medidor del
# minijuego va en una capa como siempre, pero pequeño y al lado del personaje. El modal es el mismo
# (pausa el arbol en solitario, como la pesca). Si no hay jugador en el mapa (una escena de pruebas),
# cae a la pantalla de siempre y el minijuego se juega igual.
var _faena: Node = null
var _cerro_una_faena: bool = false   # ¿lo que se esta cerrando era una faena? (ver _cerrar_recoleccion)
const _FAENA_SCRIPT := preload("res://scripts/world/faena.gd")

func _abrir_faena(nombre: String, nodo, pantalla: Control, herramienta: ToolData,
		modal: int = Modal.RECOLECCION) -> void:
	var jugador: Node = get_tree().get_first_node_in_group("player")
	if jugador == null or not jugador.has_method("empezar_faena"):
		_abrir_pantalla(pantalla, modal)
		return
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(layer)
	layer.add_child(pantalla)
	_active_layer = layer
	entrar_modal(modal, layer)
	var meta: Dictionary = item_meta.get(herramienta, {}) if herramienta != null else {}
	_faena = _FAENA_SCRIPT.new()
	layer.add_child(_faena)
	_faena.empezar(nombre, nodo, jugador, pantalla, layer, int(meta.get("tier", 1)),
		mejoras_actuales(herramienta) if es_herramienta_forjada(herramienta) else 0)


# Deshace lo de _abrir_faena (o lo de _abrir_pantalla, si se cayo a ella). Lo llaman los dos cierres:
# el de la recoleccion y el de la extraccion.
func _cerrar_faena() -> void:
	if _faena != null and is_instance_valid(_faena):
		_faena.cerrar()
	else:
		esconder_mundo(false)
	_faena = null


# ESCONDE (o devuelve) el mapa mientras hay una pantalla modal encima.
#
# Pausar el arbol congela la LOGICA, pero no el DIBUJADO: la mazmorra entera (miles de
# ColorRect de suelo y muro, los bichos, sus conos de vision) se seguia RENDERIZANDO cada
# frame por detras de una pantalla opaca que la tapa entera. Godot no descarta lo que queda
# oculto en 2D. O sea: pagabamos el coste de pintar el piso completo para no verlo, y quien
# lo pagaba era el minijuego, que es lo unico que se mueve rapido y donde se nota.
#
# El HUD y las barras NO se van con esto: cuelgan de CanvasLayer, que no es un CanvasItem y
# no hereda la visibilidad del mundo. Y tapados por la pantalla modal quedan igual que antes.
func esconder_mundo(esconder: bool) -> void:
	var escena: Node = get_tree().current_scene
	if escena is CanvasItem:
		(escena as CanvasItem).visible = not esconder


# Cierra el minijuego y AGOTA el recolectable: la veta picada no vuelve a estar entera, ni
# ahora ni cuando vuelvas al piso (su celda queda apuntada en la memoria del piso).
func _cerrar_recoleccion(nodo) -> void:
	salir_modal(_active_layer)
	_cerro_una_faena = _faena != null and is_instance_valid(_faena)
	_cerrar_faena()
	_bloquear_interaccion_jugador()   # el minijuego se juega a ESPACIAZOS: que no ataque al salir
	if is_instance_valid(nodo):
		# CUANTO tarda ESTE en volver. Se decide AQUI porque es el unico punto de la cadena que
		# tiene el nodo delante: de aqui en adelante solo viaja la celda (ver
		# RESPAWN_RETRASO_DESPENSA para el porque de un retraso y no una duracion).
		var retraso: float = RESPAWN_RETRASO_DESPENSA if nodo.es_despensa() else 0.0
		# MULTIJUGADOR: el agotado pasa por el host, que suelta el lock de la veta y lo difunde
		# a TODOS (Net.recoleccion._agotar_celda hace aqui mismo el marcar_agotado + agotar del nodo).
		if es_arena():
			# La arena no recuerda nada: el nodo se gasta y ya (ver resource_node.interactuar).
			if nodo.has_method("agotar"):
				nodo.agotar()
		else:
			Net.recoleccion.notificar_agotado(nodo.celda, current_floor, retraso)
		# ALBOROTO: picar y talar suenan. Menos que pelear, pero un rato dando golpes a una veta
		# tambien te delata y ayuda a cebar un brote. CON FAENA se suma POR GOLPE (ver
		# faena.REACCION), que es lo que deja contarlo tambien a la maquina que simula el piso cuando
		# el que trabaja es otro; aqui solo queda el respaldo de la pantalla sin jugador.
		if not _cerro_una_faena:
			sumar_alboroto(ALBOROTO_RECOLECTAR)
	if is_instance_valid(_active_layer):
		_active_layer.queue_free()
	_active_layer = null


# ============================================================
#  DEV: la curva de las tres actividades sin tener que jugar una hora.
#  Imprime, para un piso, que dificultad tiene cada minijuego CON TUS STATS DE AHORA y
#  cuanta stat te daria. Sirve para afinar el reparto de la Destreza (cristal vs planta)
#  con datos y no a ojo: mira la curva ENTERA (piso 1, 5, 13), no un piso suelto.
# ============================================================
func dev_curva_recoleccion(pisos: Array = [1, 3, 5, 8, 13]) -> void:
	var piso_real: int = current_floor
	var vetas: MaterialTable = load("res://resources/world/vetas.tres")
	var plantas: MaterialTable = load("res://resources/world/plantas.tres")
	print("[dev] curva de recoleccion con F:", player_fuerza, " D:", player_destreza)
	for p in pisos:
		current_floor = int(p)
		var linea: String = "   piso %2d |" % int(p)
		for tabla in [vetas, plantas]:
			if tabla == null:
				continue
			for e in tabla.disponibles(int(p)):
				var m: MaterialData = (e as MaterialEntry).material
				var es_veta: bool = m.es_veta()
				var stat: float = float(stat_total("fuerza") if es_veta else stat_total("destreza"))
				var suelo: float = MINERIA_FUERZA_FLOOR if es_veta else HERB_DESTREZA_FLOOR
				var d: float = _exigencia_material(m) / (stat * RECOLECCION_STAT_PESO + suelo)
				var dif: float = curva_reto(d,
					MINERIA_PIVOTE if es_veta else HERB_PIVOTE,
					MINERIA_SLOPE if es_veta else HERB_SLOPE,
					MINERIA_RETO_MAX if es_veta else HERB_RETO_MAX)
				var base: float = GAIN_FUERZA_MINERIA if es_veta else GAIN_DESTREZA_PLANTA
				linea += "  %s d=%.2f -> %s +%.2f |" % [m.nombre, d,
					"FUE" if es_veta else "DES", dif * base]
		print(linea)
	current_floor = piso_real


# ============================================================
#  DEV: la curva de DROPS por profundidad, sin farmear 200 bichos.
#  Imprime, para cada enemigo, la probabilidad EFECTIVA de material y de nucleo en cada piso en
#  el que aparece (ya con el factor de EnemyData.drop_factor_piso aplicado). Es la forma de ver
#  la curva entera de un vistazo y pegarla en el Excel; contar drops a mano con tiradas del 10%
#  no distingue un balance malo de una mala racha.
#  Las probabilidades son POR CADAVER EXTRAIDO: si no haces la extraccion, no cae nada.
# ============================================================
func dev_curva_drops(pisos: Array = [1, 2, 3, 4, 6, 8, 10, 12]) -> void:
	# Por el MANIFIESTO, no por DirAccess: en el .exe exportado esto salia sin una sola fila.
	var nombres: Array = rutas_enemigos().duplicate()
	nombres.sort()
	print("[dev] curva de drops (%% por cadaver EXTRAIDO; '-' = no aparece en ese piso)")
	var cab: String = "%-20s |" % "enemigo"
	for p in pisos:
		cab += " piso %-2d  |" % int(p)
	print(cab)
	for ruta in nombres:
		var data: EnemyData = load(ruta) as EnemyData
		if data == null or (data.drop_material == null and data.nucleo == null):
			continue
		var linea: String = "%-20s |" % str(ruta).get_file().get_basename()
		for p in pisos:
			var piso: int = int(p)
			if piso < data.drop_piso_debut:
				linea += "    -    |"
				continue
			var fp: float = data.drop_factor_piso(piso)
			var mat: float = (data.drop_chance if data.drop_material != null else 0.0) * fp
			var nuc: float = (data.nucleo_chance if data.nucleo != null else 0.0) * fp
			linea += " %3.0f/%-3.0f |" % [mat * 100.0, nuc * 100.0]
		print(linea, "   (mat/nucleo, debut ", data.drop_piso_debut, " pleno ", data.drop_piso_pleno, ")")


# Los tres primeros arrays vienen POR ALIADO, en el orden en que se le pasaron a la pantalla
# (el lider el primero): con quE vida, maná y energia sale cada uno.
func _hay_jefe_en_pelea(pe: PeleaViva = null) -> bool:
	if pe == null:
		pe = pelea
	for n in pe.enemigos:
		if is_instance_valid(n) and n.get("es_boss"):
			return true
	return false


func _on_combat_finished(player_won: bool, hp_left: Array = [], mp_left: Array = [],
		energy_left: Array = [], muertos: Array = [], enemy_hp_left: Array = [],
		duenos: Array = [], enemy_estados_left: Array = [], pe: PeleaViva = null) -> void:
	if pe == null:
		pe = pelea
	# Se acabo la pelea: vuelve la musica de debajo y suena el remate encima. La huida no lleva
	# remate -- no has ganado, pero tampoco es para tocar la marcha funebre.
	# Se pulso Continuar: se corta el remate y vuelve la musica de debajo POR DONDE IBA. El remate
	# ya sono al aparecer el boton, no aqui (ver combat._end).
	# EN LA SALA (etapa 3) no hay pantalla ni jugador: solo la arena y lo de cada uno (abajo).
	var en_sala: bool = Net.soy_sala
	var acabada: bool = true
	if not en_sala:
		Musica.desapilar()
		Ambiente.pausar(false)
		acabada = _pelea_en_pantalla_acabada()   # antes de soltar la pantalla (ver _olvidar_zona_de_mi_pelea)
		salir_modal(pe.capa)
		esconder_mundo(false)
	# La arena se va y la camara vuelve a su sitio. VA EN LOS DOS CIERRES (este y el del espejo):
	# si se quedara puesta, seguirias jugando la mazmorra desde lejos y con un rectangulo pintado.
	_desmontar_arena_tactica(acabada, pe)
	if not en_sala:
		_aplicar_huida(acabada)
		_bloquear_interaccion_jugador()  # que la tecla que cerro el combate no ataque otra vez al salir
		Net.jugadores.avisar_combate(false)
	# OJO: Net.peleas.cerrar_pelea() NO va aqui. Es la que le devuelve a cada humano lo que vivio su
	# doble, y lo lee de la ficha del doble... que todavia no se ha actualizado con el resultado
	# (eso pasa unas lineas mas abajo, con hp_left/mp_left/energy_left). Llamandola aqui se les
	# mandaba la vida y el mana con los que ENTRARON: el que se unia salia de la pelea intacto.
	# La HUIDA que entrena Agilidad mide el hueco que le abres a tu perseguidor. En multi el mundo
	# sigue vivo mientras peleas, asi que al salir la distancia puede haber dado un salto enorme
	# (el bicho se movio, o cambiaste de perseguidor) y el primer tick lo cobraria como si lo
	# hubieras abierto corriendo: excelia regalada. Se reinicia la marca, como al cambiar de lider.
	var _pj_huida: Node = get_tree().get_first_node_in_group("player")
	if _pj_huida != null and _pj_huida.has_method("reset_huida"):
		_pj_huida.reset_huida()

	# Como sale CADA UNO. El que cayo (0 de vida) se levanta con 1: queda KO, no muerto. Perderlo
	# para siempre no encaja con que a nadie se le despide, y dejarlo a 0 lo dejaria tumbado sin
	# forma de curarlo (las pociones no reviven). Con 1 punto sales del paso: hay que curarlo antes
	# de la siguiente pelea o vuelve a caer al primer golpe.
	#
	# DERROTA POR HUMANO (multi): 'duenos[i]' dice de que humano es cada aliado (0 = anfitrion). Un
	# humano esta derrotado cuando TODOS sus combatientes cayeron; entonces vuelve al pueblo con la
	# penalizacion (el anfitrion aqui mismo, los demas por _moriste). Se mira la vida REAL, ANTES de
	# levantarla a 1. En solitario todos son dueño 0, asi que equivale al viejo "cayo todo el grupo".
	var vivo_por_dueno: Dictionary = {}   # dueno -> tiene al menos uno en pie
	var existe_dueno: Dictionary = {}     # dueno -> participo en la pelea
	for i in pe.aliados_pjs.size():
		var pj: PersonajeData = pe.aliados_pjs[i]
		var hp: float = float(hp_left[i]) if i < hp_left.size() else -1.0
		var dn: int = int(duenos[i]) if i < duenos.size() else 0
		existe_dueno[dn] = true
		if hp > 0.0:
			vivo_por_dueno[dn] = true
		pj.current_hp = maxf(1.0, hp)
		if i < mp_left.size() and float(mp_left[i]) >= 0.0:
			pj.current_mp = float(mp_left[i])   # el mana gastado persiste al salir
		# La energia gastada/regenerada en combate persiste en la STAMINA de exploracion.
		if i < energy_left.size() and float(energy_left[i]) >= 0.0:
			pj.stamina = float(energy_left[i])
			pj.set_meta("sin_fuelle", false)
		# Y la IMBUICION con las cargas que le queden: el manto sigue puesto al salir de la pelea.
		# Los ESTADOS igual (el veneno no se cura al cerrar la pantalla), y con ellos las cargas de
		# Foco arcano, que son munición y no caducan.
		if i < pe.aliados_cs.size():
			guardar_imbue_en_ficha(pe.aliados_cs[i], pj)
			guardar_estados_en_ficha(pe.aliados_cs[i], pj)
	# ¿Cayo mi propio grupo (dueño 0)? Y ¿que PEERS cayeron enteros? (para mandarlos al pueblo).
	var anfitrion_derrotado: bool = existe_dueno.has(0) and not vivo_por_dueno.has(0)
	var peers_derrotados: Array = []
	for dn in existe_dueno:
		if dn != 0 and not vivo_por_dueno.has(dn):
			peers_derrotados.append(dn)
	# El cuerpo del mapa lleva SU propio aguante en variables vivas: hay que recargarselo de la
	# ficha, o el del lider volveria al valor con el que entro al combate.
	var pnode := get_tree().get_first_node_in_group("player")
	if pnode != null and pnode.has_method("recargar_aguante_lider"):
		pnode.recargar_aguante_lider()

	# Los COOLDOWNS que queden al terminar viajan al siguiente combate (ver _abrir_pelea).
	for i in pe.aliados_pjs.size():
		if i < pe.aliados_cs.size():
			ability_cooldowns_persist[pe.aliados_pjs[i]] = \
				(pe.aliados_cs[i].ability_cooldowns as Dictionary).duplicate()
			# LA MUNICION CARGADA QUE NO SE DISPARO se QUEDA PUESTA para la siguiente (03/10, como una
			# imbuicion): va a la ficha, tambien la del doble de otro humano (le vuelve con el desgaste,
			# PersonajeData.municion_cargada esta en _VUELVE). A la bolsa solo vuelve lo que se QUITO cargando
			# otra encima, y solo la de los MIOS: la del doble vuelve a SU bolsa (Net.partida.desgaste_a_dict).
			pe.aliados_pjs[i].municion_cargada = pe.aliados_cs[i].municion_cargada_dict()
			if party.has(pe.aliados_pjs[i]):
				devolver_municion_a_bolsa(pe.aliados_cs[i].municion_devolver)

	# AHORA si: las fichas (incluidas las de los DOBLES de otros humanos) ya llevan el resultado,
	# asi que se le puede devolver a cada uno lo suyo y cerrarles el espejo. A los peers DERROTADOS
	# (todo su grupo cayo) se les manda al pueblo en vez de devolverles el desgaste (ver _moriste).
	Net.peleas.cerrar_pelea(peers_derrotados, pe)

	pe.aliados_cs = []
	pe.aliados_pjs = []

	# Los que CAYERON no desaparecen: quedan como cadaver para poder extraerles el cristal
	# (minijuego, Fase 5). El criterio son los 'muertos' que manda el combate, NO player_won:
	# si huyes tras llevarte a dos de cuatro por delante, esos dos estan muertos igual y su
	# cadaver te lo has ganado. Mirando player_won se perderian.
	for i in muertos:
		# Sin tipar: el nodo puede estar ya liberado (ver matar_enemigo_de_combate).
		var n = pe.enemigos[i] if i < pe.enemigos.size() else null
		matar_enemigo_de_combate(n)

	# Los SUPERVIVIENTES (huiste, o te mataron y aun no lo saben): se quedan quietos unos
	# segundos para darte la ventana de escape, y CONSERVAN las heridas que les hiciste.
	for i in pe.enemigos.size():
		if muertos.has(i):
			continue
		# ...salvo los que se han ido con un TRASPASO: esos siguen peleando en la pantalla de otro.
		# Reanudarlos aqui los devolveria al mundo en mitad de esa pelea, con dos maquinas mandando
		# sobre el mismo bicho.
		var n = pe.enemigos[i]   # sin tipar: puede estar liberado
		if not is_instance_valid(n) or not n.has_method("reanudar_tras_combate"):
			continue
		var hp: float = float(enemy_hp_left[i]) if i < enemy_hp_left.size() else -1.0
		# Y los ESTADOS que le dejaste puestos: al que huyes envenenado le sigue corriendo el veneno
		# por el mapa, y puede morirse solo. El espejo de un enemigo (remote_enemy) no los recibe: el
		# que manda sobre ese bicho es su dueño, y es el quien lo tiquea.
		var est: Array = enemy_estados_left[i] if i < enemy_estados_left.size() else []
		n.reanudar_tras_combate(hp, est)
	pe.enemigos.clear()
	_soltar_cola_combate(pe)
	var lugar_ruido: String = pe.piso.lugar if en_sala and is_instance_valid(pe.piso) else ""
	pe.piso = null

	# ALBOROTO: una pelea mete ruido, y mas cuanto mas grande. El fragor llama a la pared: pelear
	# es la forma mas directa de provocar un brote (y de que se te acumule si encadenas combates).
	# (En la sala el ruido es del humano que la abrio: el brote sale delante de el.)
	var causante: int = Net.peleas.causante_alboroto(pe)
	if causante != 0:
		print("[alboroto] la pelea que ejecuto es de %d: su ruido va a su nombre" % causante)
	sumar_alboroto(ALBOROTO_COMBATE + ALBOROTO_KILL * float(muertos.size()), causante, lugar_ruido)

	# Quitamos la capa del combate (con la pantalla dentro).
	if is_instance_valid(pe.capa):
		pe.capa.queue_free()
	pe.capa = null

	# ¿DERROTA MIA? Se mira la VIDA, no player_won: al HUIR tambien llega player_won = false
	# (combat._end(false, true)), y huir es una decision legitima que ya pagas perdiendo el
	# combate. Castigar la huida como la muerte seria un error muy facil de colar aqui.
	# Solo cuento MI grupo (dueño 0): en multi, el grupo de cada humano decide SU derrota por
	# separado (los demas ya recibieron _moriste arriba). En solitario, mi grupo es el unico.
	if anfitrion_derrotado:
		morir_jugador()
