# ============================================================
#  sprites_enemigo.gd  (class_name SpritesEnemigo)
#  EL REGISTRO: decide QUE generador de sprites le toca a cada enemigo. Nada mas.
#
#  Existe porque esa decision estaba escrita DOS VECES -- en enemy.gd (el juego) y en
#  dev_enemigos_animaciones.gd (el visor) -- y dos copias de la misma regla acaban divergiendo:
#  el visor te enseña una cosa y la mazmorra otra, que es justo lo que no puede pasar en la
#  herramienta con la que se juzga el arte. Ahora los dos preguntan aqui.
#
#  Añadir un enemigo dibujado por codigo = UNA LINEA en GENERADORES. Ni un 'if' en enemy.gd.
#
#  El CONTRATO que cumple un generador (por duck typing, cuatro estaticas):
#     generar_de(ed: EnemyData, t: float) -> SpriteFrames
#     escala_base() -> float      cuanto hay que escalar su textura para medir lo que debe medir
#     ancho_px(escala) -> int     ancho de su textura (el visor lo necesita para su zoom)
#     dimensiona_por_escala() -> bool
#         true  = el generador YA dibuja al bicho grande con mas celdas (lo correcto: el pixel mide
#                 siempre igual). Nadie debe volver a estirar el sprite.
#         false = genera siempre del mismo tamaño y hay que estirarlo con escala_visual, con lo que
#                 al bicho grande le salen los pixeles gordos. Hoy no lo hace ninguno: lo unico que
#                 vuelve por ahi es el arte de verdad, que si viene a un tamaño fijo.
#
#  OJO con las capas: este archivo conoce a los generadores y ellos conocen a SpriteLienzo, pero
#  SpriteLienzo no conoce a nadie. Meter este registro dentro del motor haria un ciclo.
# ============================================================

extends RefCounted
class_name SpritesEnemigo

# Que familia se dibuja con que generador. La familia ya existia como etiqueta de juego (la usan
# las pasivas slayer) y describe exactamente lo que hace falta saber aqui: un ROEDOR se ve como una
# rata. Los 6 .tres con es_slime son justo los 6 de familia SLIME, asi que despachar por familia es
# fiel a lo que habia antes -- y es_slime sigue existiendo para lo suyo (rastro de baba, sequito
# del Rey), que no es cosa del dibujo.
# (static var y no const: una referencia a otra clase no es una expresion constante en GDScript.)
static var GENERADORES := {
	# (05/10) En 3D: Slime3DSprites (gel translucido) y Rata3DSprites (con el rey de corona de oro); SlimeSprites y
	# RataSprites (los de codigo) quedan de referencia y les prestan el lienzo y la caja.
	EnemyData.Familia.SLIME: Slime3DSprites,
	EnemyData.Familia.ROEDOR: Rata3DSprites,
}

# Y los que NO se pueden despachar por familia, POR NOMBRE (EnemyData.sprite_gen).
#
# Despachar por familia funcionaba con dos generadores y deja de funcionar con cuatro: la familia es
# una etiqueta de JUEGO (la usan las pasivas slayer), no de dibujo, y hay familias que juntan bichos
# que no se parecen en nada. BESTIA son el Jabali y el Acechador de las simas; NINGUNA son el Trent
# y la Aberracion de la sima. Registrando BESTIA -> JabaliSprites, el Acechador saldria con forma de
# jabali.
#
# El nombre gana a la familia, asi que un bicho puede salirse del dibujo de los suyos sin tocar nada
# mas. Y NO se toco el enum Familia para meter una PLANTA: eso es un cambio de juego (las slayer),
# no de dibujo.
#
# LOS INSECTOS VAN TODOS POR AQUI, y no es que no tengan familia: es que la comparten. Araña,
# escarabajo y ciempies son los tres familia INSECTO, asi que despachar por familia les daria a los
# tres el MISMO dibujo -- y una araña, un escarabajo y un ciempies no se parecen en nada. Es el
# mismo caso del Jabali y el Acechador, pero desde dentro de una sola familia.
static var GENERADORES_POR_NOMBRE := {
	# (03/10) En 3D: Jabali3DSprites carga sus hojas; JabaliSprites (el de codigo) queda de referencia.
	&"jabali": Jabali3DSprites,
	# Y aqui esta el Acechador, que es el ejemplo del parrafo de arriba hecho realidad: comparte la
	# familia BESTIA con el Jabali y comparte hasta el esqueleto de cuadrupedo, pero es su lectura
	# CONTRARIA -- alto y estrecho contra bajo y ancho, grupa alta contra cruz alta, morro largo
	# contra hocico romo. Por familia le habria tocado salir con forma de jabali.
	# (05/10) En 3D: Acechador3DSprites; AcechadorSprites (el de codigo) queda de referencia.
	&"acechador": Acechador3DSprites,
	# (05/10) En 3D: el GUARDIAN (Trent3DSprites); TrentSprites (el de codigo) queda de referencia.
	&"trent": Trent3DSprites,
	# Y la Aberracion, que es el otro caso de familia NINGUNA: la comparte con el Trent, o sea con un
	# ARBOL. Ahi ni siquiera hay una familia mal elegida que aprovechar -- NINGUNA quiere decir
	# literalmente que no se parece a nada, asi que por fuerza va por nombre.
	# (05/10) En 3D: Aberracion3DSprites; AberracionSprites (el de codigo) queda de referencia.
	&"aberracion": Aberracion3DSprites,
	# Y LA POLILLA, que es el UNICO BICHO QUE VUELA. Se dibujaba con el de la aberracion -- o sea que
	# salia como un pegote de tentaculos arrastrandose --, y no habia nada mejor que prestarle: es la
	# unica del juego con alas ademas de la gargola, y aquella es de piedra y las lleva plegadas.
	# (05/10) En 3D: Polilla3DSprites (la version A, pavon; la D sale por profundidad en la pasada de mutantes).
	&"polilla": Polilla3DSprites,
	# Y EL MICONIDO, que es el tercero de familia NINGUNA -- la comparte con el Trent y la Aberracion,
	# o sea con un ARBOL y con un pegote de tentaculos. Hasta ahora se dibujaba con el generador del
	# trent, asi que un hongo andante salia con forma de arbol; y no era un despiste, es que sin un
	# generador propio no habia otra cosa que prestarle.
	# (05/10) En 3D: Miconido3DSprites; MiconidoSprites (el de codigo) queda de referencia (y de el saca SimaAire la
	# mano del latigo).
	&"miconido": Miconido3DSprites,
	# Y EL CHILLON, que es el SEGUNDO bicho que vuela (con la polilla) y el unico murcielago. Se
	# dibujaba con el de la GARGOLA -- o sea que salia como una estatua de basalto agazapada --, y no
	# era un despiste: la gargola era lo unico con alas membranosas que habia para prestarle. De ella
	# se queda la tecnica del ala y nada mas: aquella es de piedra, bipeda y las lleva plegadas casi
	# siempre; este no se posa nunca, bate sin parar y ademas no tiene ojos que dibujar.
	# (05/10) En 3D: Chillon3DSprites; ChillonSprites (el de codigo) queda de referencia.
	&"chillon": Chillon3DSprites,
	# (05/10) En 3D: Arana3DSprites; AranaSprites (el de codigo) queda de referencia.
	&"arana": Arana3DSprites,
	# Y LA SEGADORA, que SI es familia INSECTO como la araña y por eso se dibujaba con el suyo: una
	# mantis salia con ocho patas y un racimo de ojos. Se separan por el cuerpo LARGO (cabeza, protorax
	# y abdomen, contra las dos bolas de la araña), por las CUATRO patas mas las dos guadañas, y por
	# que esta acecha ERGUIDA y aquella agazapada.
	# (05/10) En 3D: Segadora3DSprites; SegadoraSprites (el de codigo) queda de referencia.
	&"segadora": Segadora3DSprites,
	# (05/10) En 3D: el del CUERNO y el ciempies (un par de patas cada dos anillos); los de codigo quedan de referencia.
	&"escarabajo": Escarabajo3DSprites,
	&"ciempies": Ciempies3DSprites,
	# Y EL CHUPASIMAS, que NO es un insecto pero comparte con el ciempies el esqueleto de CADENA -- un
	# tubo de anillos sin centro -- y por eso se dibujaba con el suyo: una sanguijuela salia con veinte
	# patas amarillas. Con generador propio se separan por donde de verdad se distinguen, que es el
	# movimiento (bucle de oruga contra onda lateral) y la boca (ventosa contra forcipulas).
	# (05/10) En 3D: Chupasimas3DSprites; ChupasimasSprites (el de codigo) queda de referencia.
	&"chupasimas": Chupasimas3DSprites,
	# LOS CONSTRUCTOS, IGUAL: golem, gargola y coloso son los tres familia PIEDRA -- y tambien lo es
	# la Bestia acorazada --, asi que por familia les tocaria a los cuatro el MISMO dibujo. Y un
	# pegote de barro, una estatua con alas y una mole labrada no se parecen en nada.
	# (03/10) El golem va en 3D: Golem3DSprites carga sus hojas; GolemSprites (el de codigo) queda de referencia.
	&"golem": Golem3DSprites,
	# (05/10) La gargola y el coloso (las rocas facetadas) en 3D; los de codigo quedan de referencia.
	&"gargola": Gargola3DSprites,
	&"coloso": Coloso3DSprites,
	# Y LA BESTIA ACORAZADA ES EL CASO MAS EXTREMO DE TODA ESTA LISTA: comparte la familia PIEDRA con
	# los tres de arriba y NO ES DE PIEDRA. Lo que suelta al morir lo dice -- cuero, carne y un nucleo
	# de BESTIA --, asi que se dibuja como un animal blindado, con el esqueleto de cuadrupedo del
	# jabali y del acechador y con la carne a la vista bajo el caparazon. Por familia le habria tocado
	# salir hecha de granito.
	# (05/10) En 3D: la version E (placas rojas); BestiaAcorazadaSprites (el de codigo) queda de referencia.
	&"bestia_acorazada": BestiaAcorazada3DSprites,
	# EL MINOTAURO es el unico de familia HUMANOIDE, asi que podria ir por familia -- pero va por
	# nombre igual, y a proposito: el dia que haya un segundo humanoide (un bandido, un gigante, lo
	# que sea) no se va a parecer a el en nada, y entonces habria que mover esta linea de sitio
	# justo cuando lo que se esta haciendo es otra cosa. Una familia con un solo miembro es una
	# coincidencia, no una regla.
	&"minotauro": MinotauroSprites,
	# LOS BICHOS DEL AMBAR (02/11, trent-mutante): los suelta la costra del Tocon ambarino. Los tres son familia INSECTO
	# (las slayer) y no se parecen en nada entre ellos ni a los insectos del piso: por nombre, como la araña y compañia.
	&"garrapata": Garrapata3DSprites,
	&"mosquito": Mosquito3DSprites,
	&"pelotero": Pelotero3DSprites,
	# EL CAPULLO DE CENIZA (03/11): lo teje la Tejedora de brasas.
	&"capullo": Capullo3DSprites,
}


static func _generador(ed: EnemyData):
	if ed == null:
		return null
	if ed.sprite_gen != &"":
		return GENERADORES_POR_NOMBRE.get(ed.sprite_gen, null)
	return GENERADORES.get(ed.familia, null)


# Los frames que le tocan a este enemigo, o null si no le toca ninguno (se queda con el ColorRect
# de siempre). EL ARTE DE VERDAD SIEMPRE GANA: el dia que un .tres traiga su sprite_frames dibujado
# a mano, sustituye al generado sin tocar una linea de codigo.
static func frames_de(ed: EnemyData, t: float, mutante: bool = false, mutacion: StringName = &"") -> SpriteFrames:
	if ed == null:
		return null
	if ed.sprite_frames != null:
		return ed.sprite_frames
	var g = _generador(ed)
	if g == null:
		return null
	# EL MUTANTE CON SPRITE PROPIO (05/10): el de su generador, horneado o al vuelo como el normal. El que no lo tenga
	# se queda con el normal, que quien lo pinte estira (ver mutante_propio).
	if mutante and mutante_propio(ed, mutacion):
		var clave_m: String = g.clave_mutante_de(ed, t, mutacion)
		if not _horneado.has(clave_m):
			_horneado[clave_m] = SpriteLienzo.cargar_horneado(clave_m)
		if _horneado[clave_m] != null:
			return _horneado[clave_m]
		return g.generar_mutante_de(ed, t, mutacion)
	# EL HORNEADO MANDA. Si esta variante ya esta en disco (ver herramientas/hornear_sprites.bat), se carga y listo:
	# son milisegundos, contra los ~0,3-1,2 s que cuesta dibujarla. Y si NO esta -- porque acabas de
	# tocar un generador y aun no has horneado --, se genera al vuelo como siempre. Esa caida es
	# deliberada: sin ella, cada retoque de un sprite obligaria a hornear antes de poder probarlo.
	var clave: String = g.clave_de(ed, t)
	if not _horneado.has(clave):
		_horneado[clave] = SpriteLienzo.cargar_horneado(clave)
	if _horneado[clave] != null:
		return _horneado[clave]
	return g.generar_de(ed, t)


# LOS PARPADOS de este enemigo (05/10, ver Parpadeo), o null si su generador no los tiene.
# HORNEADOS (08/10): se buscan primero en disco con la clave de su variante + SUFIJO_PARPADO (los deja el horno, ver
# tools/hornear_sprites). Montarlos al vuelo costaba 0,1-1,4 s y era el tiron al transformarse; si no estan (acabas de
# tocar un generador y aun no has horneado), se montan como siempre.
const SUFIJO_PARPADO := "_parpado"

static func parpados_de(ed: EnemyData, t: float, mutante: bool = false, mutacion: StringName = &"") -> SpriteFrames:
	if ed == null or ed.sprite_frames != null:
		return null
	var g = _generador(ed)
	if g == null or not g.has_method("parpados_de"):
		return null
	var mut: bool = mutante and mutante_propio(ed, mutacion)
	var h: SpriteFrames = _horneado_de(clave_parpado(ed, t, mut, mutacion))
	if h != null:
		return h
	return g.parpados_de(ed, t, mut, mutacion)


# Los parpados de los OTROS GRUPOS de ojos (el slime de mil ojos: cada grupo parpadea por su cuenta). [] si no tiene.
# Horneados como los de arriba, con el numero del grupo detras (_parpado2, _parpado3...).
static func parpados_extra_de(ed: EnemyData, t: float, mutante: bool = false, mutacion: StringName = &"") -> Array:
	if ed == null or ed.sprite_frames != null:
		return []
	var g = _generador(ed)
	if g == null or not g.has_method("parpados_extra_de"):
		return []
	var mut: bool = mutante and mutante_propio(ed, mutacion)
	var base: String = clave_parpado(ed, t, mut, mutacion)
	var out: Array = []
	var k: int = 2
	while true:
		var h: SpriteFrames = _horneado_de(base + str(k))
		if h == null:
			break
		out.append(h)
		k += 1
	if not out.is_empty():
		return out
	return g.parpados_extra_de(ed, t, mut, mutacion)


# La clave de los parpados: la de su variante (la del mutante si lo es) + SUFIJO_PARPADO. La usan el horno y el juego.
static func clave_parpado(ed: EnemyData, t: float, mutante: bool = false, mutacion: StringName = &"") -> String:
	var g = _generador(ed)
	if g == null:
		return ""
	var clave: String = String(g.clave_mutante_de(ed, t, mutacion)) if mutante else String(g.clave_de(ed, t))
	return clave + SUFIJO_PARPADO


# Lo horneado con esa clave (leido una vez y guardado en _horneado), o null.
static func _horneado_de(clave: String) -> SpriteFrames:
	if clave.is_empty():
		return null
	if not _horneado.has(clave):
		_horneado[clave] = SpriteLienzo.cargar_horneado(clave)
	return _horneado[clave]


# Los parpados de 'sprite' (todos sus grupos): el de siempre y, si los tiene, los de los demas grupos de ojos.
static func poner_parpados(sprite: AnimatedSprite2D, ed: EnemyData, t: float, mutante: bool = false,
		mutacion: StringName = &"") -> void:
	Parpadeo.poner(sprite, parpados_de(ed, t, mutante, mutacion))
	Parpadeo.poner_extra(sprite, parpados_extra_de(ed, t, mutante, mutacion))
	var g = _generador(ed)
	if g != null and g.has_method("ritmo_parpados") and mutante:
		var r: Array = g.ritmo_parpados()
		Parpadeo.ritmo(sprite, float(r[0]), float(r[1]), float(r[2]))
	# (12/11) POR TURNOS (la Polilla insomne): [cada, sin_repetir] o [] si sus grupos van cada uno a su aire.
	if g != null and g.has_method("turnos_parpados") and mutante:
		var tp: Array = g.turnos_parpados(ed, mutacion)
		if tp.size() >= 2:
			Parpadeo.turnos(sprite, float(tp[0]), int(tp[1]))


# ¿Tiene este enemigo SPRITE DE MUTANTE propio (dibujado ya a su tamaño)? Si lo tiene, NO se le estira el x1.2 del
# mutante (mapa, espejo, combate): ya viene grande. Si no, se estira el normal como siempre.
static func mutante_propio(ed: EnemyData, mutacion: StringName = &"") -> bool:
	if ed == null or ed.sprite_frames != null:
		return false
	var g = _generador(ed)
	return g != null and g.has_method("tiene_mutante") and bool(g.tiene_mutante(ed, mutacion))


# LAS VARIANTES DE UN MUTANTE EN LA PELEA (31/10, los del jabali: los colmillos rotos, el ancestral pelado): las de su
# generador (variantes_de_mutante / clave_variante_de / generar_variante_de), horneadas o al vuelo. null si no la tiene.
static func frames_variante(ed: EnemyData, mutacion: StringName, variante: StringName) -> SpriteFrames:
	var g = _generador(ed)
	if g == null or ed.sprite_frames != null or not g.has_method("generar_variante_de") \
			or not (g.variantes_de_mutante(ed, mutacion) as Array).has(variante):
		return null
	var clave: String = g.clave_variante_de(ed, mutacion, variante)
	if not _horneado.has(clave):
		_horneado[clave] = SpriteLienzo.cargar_horneado(clave)
	if _horneado[clave] != null:
		return _horneado[clave]
	return g.generar_variante_de(ed, mutacion, variante)


# LA VARIANTE ROTA (01/10, el cuerno partido del Minotauro en rabia): la del generador que la tenga (generar_roto_de /
# clave_roto_de), horneada o al vuelo como la normal. null si ese enemigo no tiene variante rota.
static func frames_roto_de(ed: EnemyData, t: float) -> SpriteFrames:
	var g = _generador(ed)
	if g == null or ed.sprite_frames != null or not g.has_method("generar_roto_de"):
		return null
	var clave: String = g.clave_roto_de(ed, t)
	if not _horneado.has(clave):
		_horneado[clave] = SpriteLienzo.cargar_horneado(clave)
	if _horneado[clave] != null:
		return _horneado[clave]
	return g.generar_roto_de(ed, t)


# Lo ya leido de disco, por clave. null = se miro y no estaba (no se vuelve a mirar en cada bicho).
static var _horneado: Dictionary = {}


# La CLAVE de la variante que le toca a este enemigo con esta 't'. La usa el horno para saber que
# nombre poner al fichero, y el juego para saber cual buscar: tienen que salir del MISMO sitio.
static func clave_de(ed: EnemyData, t: float) -> String:
	var g = _generador(ed)
	return String(g.clave_de(ed, t)) if g != null else ""


# Cuanto hay que escalar el nodo. Las texturas generadas van a 1 celda = 1 pixel y las amplia el
# nodo (con filtro NEAREST), asi que sin esto saldrian con el tamaño de su rejilla. El arte de
# verdad se da por hecho que viene ya a su tamaño (1.0).
static func escala_de(ed: EnemyData) -> float:
	if ed == null or ed.sprite_frames != null:
		return 1.0
	var g = _generador(ed)
	return g.escala_base() if g != null else 1.0


# ¿Hay que estirar el sprite con escala_visual, o el generador ya lo dibujo del tamaño que toca?
# El arte de verdad viene siempre a un tamaño fijo, asi que ese SI hay que estirarlo.
static func hay_que_estirar(ed: EnemyData) -> bool:
	if ed == null:
		return false
	if ed.sprite_frames != null:
		return true
	var g = _generador(ed)
	return not g.dimensiona_por_escala() if g != null else false


# ============================================================
#  QUE ANIMACION TOCA
# ============================================================
# Vive aqui, y no en enemy.gd, por el mismo motivo que el registro de generadores: la regla la
# necesitan DOS sitios -- el bicho que se simula (enemy.gd) y su espejo en la maquina del otro
# jugador (remote_enemy.gd) --, y dos copias de la misma regla divergen. Si divergen, cada jugador
# ve al mismo bicho haciendo cosas distintas, que en un juego donde el sigilo es medio juego no es
# un detalle estetico.

# Una direccion de pantalla (+Y abajo) a uno de los 8 sectores: 0=S 1=SE 2=E 3=NE 4=N 5=NW 6=W 7=SW,
# que es el orden en que TODOS los generadores nombran sus animaciones.
#
# LA CUENTA YA NO ESTA AQUI: se subio a SpriteLienzo al entrar el jugador, porque la convencion de
# direcciones es del juego entera y no solo de los bichos. Esto se queda como delegado para no tocar
# a los que ya llamaban por aqui (combat_fx.gd, los visores).
static func dir8(dir: Vector2) -> int:
	return SpriteLienzo.dir8(dir)


# El nombre de la animacion que toca, a partir de hacia donde mira y que esta haciendo.
static func animacion(mirada: Vector2, embistiendo: bool, moviendose: bool) -> String:
	return "%s_%d" % ["embestida" if embistiendo else ("walk" if moviendose else "idle"),
		dir8(mirada)]


# Y LA POSE DE CADAVER, hermana de la de arriba. Vive aqui, y no en enemy.gd, porque la necesitan
# DOS sitios -- el bicho de esta partida y el que refleja el compañero en multijugador (remote_enemy)
# --, y dos copias de la misma regla acaban divergiendo: en una pantalla el muerto se queda mirando
# adonde estaba y en la otra al sur.
#
# UN fotograma por direccion, al reves que la animacion de morir (ocho fotogramas, una direccion):
# en el mapa no se ve morir a nadie -- se entra a la sala y el bicho ya esta tirado --, pero pudo
# caer mirando a cualquier lado.
static func cadaver(mirada: Vector2) -> String:
	return "cadaver_%d" % dir8(mirada)


# ============================================================
#  PRECALENTAR: generar los sprites ANTES de que nazca el bicho
# ============================================================
# Generar los 192 frames de un enemigo cuesta lo suyo (medido: 0,17 s un slime, 0,77 s el jabali,
# 1,17 s el Rey Slime), y hasta ahora se pagaba EN EL _ready DEL BICHO -- o sea, en mitad de la
# partida, la primera vez que a una pared le daba por parir uno de ese tipo. Y no una vez por tipo:
# el color sale de color_visual(t) con 't' aleatorio por bicho, asi que tras cuantizar quedan 3-4
# variantes y cada una es su propia generacion. Un BROTE de cinco podia comerse mas de un segundo
# de golpe, justo cuando estas jugando.
#
# Con el cache caliente, en cambio, un nacimiento cuesta CERO (medido: 50 seguidos, 0 ms). Asi que
# el arreglo no es generar mas rapido, es generar ANTES: aqui, mientras se monta el piso.
#
# El cache es ESTATICO y va por (color cuantizado, escala, variante), asi que esto solo se paga la
# PRIMERA vez que aparece cada tipo en toda la sesion; volver a bajar al mismo piso es gratis.

# Cuantas 't' se prueban por enemigo. No hace falta afinar: 't' solo entra por color_visual, que es
# monotona, y tras cuantizar deja 3-4 escalones. Con 24 muestras se cubren todos de sobra, y las que
# repiten clave salen gratis (el cache acierta).
const _MUESTRAS_T := 24


# Deja listos los sprites de estos EnemyData. Devuelve los milisegundos que ha costado, para poder
# medirlo desde fuera sin instrumentar esto.
# LAS DEL PISO DE AHORA, SUJETAS (optimizacion 1E, 19/10/2026): Game._soltar_hojas_sin_usar suelta al cambiar de
# escena las hojas que no lleva nadie, y corre DESPUES de montarse el piso nuevo. Lo recien precalentado aun no lo lleva
# ningun bicho (nacen despues), asi que se soltaba en el acto y cada bicho la volvia a leer al nacer: cada bajada pagaba
# las hojas dos veces (106-170 ms de precalentar tirados). Esta lista las sujeta mientras dure el piso; precalentar la
# rehace y, en una escena sin mazmorra (el pueblo), Game la vacia.
static var _del_piso: Array[SpriteFrames] = []


static func precalentar(datas: Array) -> int:
	var t0: int = Time.get_ticks_msec()
	_del_piso.clear()
	var vistos := {}
	for d in datas:
		var ed: EnemyData = d as EnemyData
		if ed == null or vistos.has(ed):
			continue
		vistos[ed] = true
		if _generador(ed) == null:
			continue      # sigue siendo un ColorRect: no hay nada que generar
		for i in _MUESTRAS_T:
			await preload("res://scripts/world/piso/a_trozos.gd").pausa()
			var sf: SpriteFrames = frames_de(ed, float(i) / float(_MUESTRAS_T - 1))
			if sf != null and not _del_piso.has(sf):
				_del_piso.append(sf)
		# Y SUS PARPADOS, los suyos y los de cada mutacion (08/10, el tiron al transformarse): esos no van horneados y se
		# montaban en el mismo fotograma de la transformacion. Con un color basta: lo caro (leer las hojas) es igual para
		# todos los colores y se queda guardado (Sprites3D._estructura); cada color nuevo despues solo repinta.
		parpados_de(ed, 0.5)
		parpados_extra_de(ed, 0.5)
		for m in ed.mutaciones:
			await preload("res://scripts/world/piso/a_trozos.gd").pausa()
			if mutante_propio(ed, m.id):
				parpados_de(ed, 0.5, true, m.id)
				parpados_extra_de(ed, 0.5, true, m.id)
	return Time.get_ticks_msec() - t0


# El CUERPO de este enemigo en planta (ancho, largo) en unidades de mundo, o Vector2.ZERO si no se
# sabe -- que es el caso de los ~15 que siguen siendo un ColorRect y el del arte de verdad, que no
# declara su geometria. Quien pregunte tiene que tratar el ZERO como "usa la caja de siempre".
#
# Existe porque la colision era 32x32 PARA TODOS, escalada con escala_visual, y eso solo le queda
# bien a un bicho macizo y redondo como el slime. La rata es estrecha y larga: media 8,7 unidades de
# ancho vista de frente dentro de una caja de 27, o sea que chocaba con las paredes por un cuerpo
# que no tiene. Ahora cada uno choca por lo que ocupa de verdad.
static func tam_cuerpo(ed: EnemyData) -> Vector2:
	if ed == null or ed.sprite_frames != null:
		return Vector2.ZERO
	var g = _generador(ed)
	return g.tam_cuerpo(ed.escala_visual) if g != null else Vector2.ZERO


# Zoom para que el bicho ocupe 'ancho_pantalla' en el visor. Va por generador Y por escala, porque
# cada rejilla es distinta: la rata es mas ancha que el slime, y un rey se dibuja con mas celdas que
# uno normal. Con una constante, unos se verian enormes y otros diminutos.
static func zoom_visor(ed: EnemyData, ancho_pantalla: float) -> float:
	if ed == null or ed.sprite_frames != null:
		return 1.0
	var g = _generador(ed)
	if g == null:
		return 1.0
	# LO QUE MIDE EL BICHO, no lo que mide su lienzo. No es lo mismo ni de lejos: el lienzo lleva
	# ademas todo el aire que necesitan sus animaciones mas amplias, y en el trent -- que hay que
	# poder dibujar TUMBADO, o sea de largo en horizontal -- ese aire es tres cuartas partes del
	# ancho. Midiendo el lienzo, el visor lo enseñaba como una miniatura en mitad de la pantalla,
	# justo la herramienta con la que se juzga si el dibujo esta bien.
	#
	# Y SE MIDEN LAS OCHO DIRECCIONES, Y TANTO EL ANCHO COMO EL ALTO. Antes se miraba solo el ANCHO de
	# 'idle_0', o sea el bicho visto DE FRENTE, y eso solo funciona con los que son igual de anchos por
	# todos lados (el slime, el golem). Un cuadrupedo alargado visto de frente es justo su medida mas
	# PEQUEÑA -- el acechador mide 17 px de frente y 66 de perfil --, asi que le tocaba un zoom de x24
	# y llenaba la pantalla con un trozo de costado: el visor dejaba de servir para lo unico que sirve.
	#
	# Se coge el mayor de los 16 numeros (8 direcciones x 2 ejes), asi que 'ancho_pantalla' es en
	# realidad el LADO del cuadro en el que tiene que caber el bicho, se ponga como se ponga. Y se mide
	# sobre 'idle' y no sobre todas las animaciones a proposito: el salto y la muerte desplazan el
	# dibujo muchisimo, y encajando ESO el bicho se veria diminuto estando quieto.
	var frames: SpriteFrames = frames_de(ed, 1.0)
	var lado: int = 0
	if frames != null:
		for d in 8:
			var anim := StringName("idle_%d" % d)
			if not frames.has_animation(anim):
				continue
			var tex: Texture2D = frames.get_frame_texture(anim, 0)
			var tam: Vector2i = SpriteLienzo.caja_pintada(tex)["tam"]
			lado = maxi(lado, maxi(tam.x, tam.y))
	if lado > 0:
		return ancho_pantalla / float(lado)
	return ancho_pantalla / float(g.ancho_px(ed.escala_visual))
