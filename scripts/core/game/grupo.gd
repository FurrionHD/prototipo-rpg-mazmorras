# ============================================================
# EL GRUPO: lider, compañeros, banquillo, cambiar de lider, huida, fichar, uids, artesano, equipo, formacion y la taberna
# ============================================================
extends Node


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
	if sin_jugador and Game.party.is_empty():
		if _lider_vacio == null:
			_lider_vacio = PersonajeData.new()
			_lider_vacio.nombre = "la sala"   # lo que leen los clientes al presentarse ("Conectado con...")
		return _lider_vacio
	if Game.party.is_empty():
		var pj: PersonajeData = _original_crudo()
		if pj == null:
			# Ni original marcado ni nada: el primero que haya, y si no hay nadie se estrena uno.
			pj = Game.plantilla[0] if not Game.plantilla.is_empty() else PersonajeData.new()
		if not Game.plantilla.has(pj):
			Game.plantilla.append(pj)
		Game.party.append(pj)
		Game.lider_idx = 0
	return Game.party[clampi(Game.lider_idx, 0, Game.party.size() - 1)]

# MI original, o null. Sin fallback a lider(): esta es la que llama lider() cuando el equipo esta
# vacio, asi que si cayera en original() se llamarian en circulo.
func _original_crudo() -> PersonajeData:
	for pj in Game.plantilla:
		if pj.es_original and (not mundo_compartido or String(pj.dueno) == Identidad.id):
			return pj
	return null

# Los COMPANEROS: todos menos el lider, en su ORDEN FIJO de party (no reordenados por quien manda).
func companeros() -> Array[PersonajeData]:
	var out: Array[PersonajeData] = []
	var li: int = clampi(Game.lider_idx, 0, Game.party.size() - 1)
	for i in Game.party.size():
		if i != li:
			out.append(Game.party[i])
	return out

# Los de la plantilla que HOY no bajan (el banquillo del gestor de equipo del Hogar).
func en_el_banquillo() -> Array[PersonajeData]:
	var out: Array[PersonajeData] = []
	for pj in Game.plantilla:
		if not Game.party.has(pj):
			out.append(pj)
	return out

# Pone en cabeza al del hueco i (0 = el primero del equipo). Ya NO reordena: solo mueve el puntero,
# asi que las barras y las posiciones no se tocan. Devuelve true si de verdad cambio el lider.
# Quien llama (player.gd) se encarga de repintar el cuerpo y refrescar el aguante.
func cambiar_lider(i: int) -> bool:
	if i < 0 or i >= Game.party.size() or i == Game.lider_idx:
		return false
	Game.lider_idx = i
	print("[grupo] ahora va en cabeza %s (hueco %d)" % [Game.party[i].nombre, i + 1])
	return true


# AL HUIR, EL QUE HUYE VA EN CABEZA (12/10). La pantalla de pelea lo apunta (combat.acciones._accion_huir) y se aplica al
# cerrarla (_aplicar_huida): el grupo sale de donde estaba el que huyo, no salta a donde estaba el lider de antes.
# 'espejo': se pidio desde un espejo, donde el dado lo tira otro: solo cuenta si la pantalla se cierra sin que la pelea
# haya acabado (me he ido). Cada jugador, solo con SU grupo.
var _huida_pj: PersonajeData = null
var _huida_espejo := false

func apuntar_huida(pj: PersonajeData, espejo: bool) -> void:
	if pj == null or not Game.party.has(pj):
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
	if pj == null or (de_espejo and acabada and not huyo) or not Game.party.has(pj):
		return
	if cambiar_lider(Game.party.find(pj)):
		var yo: Node = get_tree().get_first_node_in_group("player")
		if yo != null and yo.has_method("refrescar_lider"):
			yo.refrescar_lider()


# Mi personaje (de MI grupo) detras de un combatiente de la pelea, tambien en un espejo (alli las fichas son de
# quien ejecuta la pelea y se reconocen por el nombre).
func pj_mio_de(c) -> PersonajeData:
	var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(c)
	if pj != null and Game.party.has(pj):
		return pj
	if c != null and c is Combatant:
		for p in Game.party:
			if p.nombre == (c as Combatant).nombre:
				return p
	return null


# --- Gestion de la plantilla (taberna y Hogar) ---

# Alguien NUEVO. Entra en la plantilla y, si hay hueco, tambien al equipo que baja hoy.
func fichar(pj: PersonajeData) -> void:
	if pj == null or Game.plantilla.has(pj):
		return
	asegurar_uid(pj)
	Game.plantilla.append(pj)
	# En sesion multi el equipo tiene un CUPO menor que PARTY_MAX (Net.cupo_party; en solitario
	# devuelve PARTY_MAX y no cambia nada): el fichado espera en el hogar si no cabe.
	if Game.party.size() < mini(PARTY_MAX, Net.cupo_party()):
		Game.party.append(pj)
	print("[grupo] ficha %s (plantilla %d, equipo %d)" % [pj.nombre, Game.plantilla.size(), Game.party.size()])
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
	for pj in Game.plantilla:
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
	for pj in Game.plantilla:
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
	return pj if pj != null and not Game.encargos_grupo.esta_de_encargo(pj) else lider()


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
	for pj in Game.plantilla:
		if String(pj.uid) == uid:
			return pj
	return null

# Mete a alguien de la plantilla en el equipo que baja. false si no hay sitio o ya estaba.
func meter_en_equipo(pj: PersonajeData) -> bool:
	if pj == null or Game.party.has(pj) or not Game.plantilla.has(pj) \
			or Game.party.size() >= mini(PARTY_MAX, Net.cupo_party()):
		return false
	Game.party.append(pj)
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
		if Game.encargos_grupo.esta_de_encargo(pj):
			return "%s está de encargo." % pj.nombre
		nuevo.append(pj)
	var lider_antes: PersonajeData = lider() if not Game.party.is_empty() else null
	Game.party.assign(nuevo)   # assign y no '=': ver arrays-tipados-por-clase
	var i: int = Game.party.find(lider_antes) if lider_antes != null else -1
	Game.lider_idx = i if i >= 0 else 0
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
	if pj == null or not Game.party.has(pj):
		return false
	var idx: int = Game.party.find(pj)
	Game.party.erase(pj)
	# Mantener el puntero del lider apuntando a la persona correcta tras quitar un hueco: si el que
	# se va estaba ANTES del lider, todo se corre uno; si era el lider mismo, la cabeza pasa al que
	# ocupe ahora ese hueco (clamp). Sin esto, sacar a alguien podia dejar al lider descuadrado.
	if idx < Game.lider_idx:
		Game.lider_idx -= 1
	# maxi(...) porque con el equipo ya vacio el tope seria -1 y clampi devolveria -1, que es un
	# indice sucio que se acabaria serializando en lider_pos.
	Game.lider_idx = clampi(Game.lider_idx, 0, maxi(0, Game.party.size() - 1))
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
	return Game.plantilla.size() <= 1

func precio_fichar() -> int:
	if fichaje_gratis():
		return 0
	return int(round(PRECIO_FICHAR_BASE * pow(PRECIO_FICHAR_MULT, maxi(0, Game.plantilla.size() - 1))))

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
	if precio > 0 and not Game.tienda.gastar(precio):
		return null
	var pj := PersonajeData.new()
	pj.nombre = nombre_.strip_edges() if nombre_.strip_edges() != "" else NOMBRE_POR_DEFECTO
	# El aspecto entero de una vez (ver PersonajeData.aspecto_completo), y el traje por defecto con
	# SU color: en el _init del Resource el color todavia era blanco.
	pj.aspecto = PersonajeData.aspecto_nuevo(asp.get("color", pj.color))
	pj.aplicar_aspecto(asp)
	fichar(pj)
	if gratis and arma_regalo is WeaponData and PACK_ARMAS.has(arma_regalo.resource_path):
		var arma: Resource = Game.objetos.crear_item(arma_regalo, 1, Upgrades.Rareza.COMUN, {})
		Game.ficha.equipar_arma(arma as WeaponData, pj)
		print("[taberna] %s se une GRATIS y trae %s." % [pj.nombre, Game.escaparate.item_display_name(arma)])
	else:
		print("[taberna] %s se une al grupo por %d monedas." % [pj.nombre, precio])
	return pj


# --- IDENTIDAD del personaje (la elige el jugador al crear la partida, ver main_menu.gd) ---
# Van en el SaveData: cada ranura es un personaje distinto, no una preferencia del perfil.
const NOMBRE_POR_DEFECTO := "Aventurero"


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
