# ============================================================
# LA MEDITACION (gacha): grimorios, tochos, banners y garantias
# ============================================================
extends Node

const _Libros = preload("res://scripts/core/libros.gd")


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
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	# Cuantos hay en cada banda: hace falta ANTES de repartir, porque el peso de uno es el de su
	# banda partido por cuantos la comparten.
	var por_banda := {}
	for s in pool:
		if s == null:
			continue
		var r: int = int(s.rareza)
		por_banda[r] = int(por_banda.get(r, 0)) + 1
	var sabidos: Array = Game.saber.hechizos_sabidos(p) if p != null else []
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
	return id != &"" and bool(Game.biblioteca.get(id, false))


# Cuantos tochos distintos llevas leidos (para el "12 de 30" de la biblioteca).
func tomos_leidos() -> int:
	return Game.biblioteca.size()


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
	Game.biblioteca[id] = true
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
const BANNER_ATAQUE := 1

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
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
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
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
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
	Game.gacha_historial.push_front({
		"quien": p.nombre if p != null else "",
		"nombre": c.nombre,
		"seccion": c.seccion_biblioteca(),
		# La rareza es la DEL HECHIZO: un tocho no tiene, y por eso va a -1 en vez de a 0 (que seria
		# "comun" y lo pintaria de color de rareza en la tabla del historial).
		"rareza": int(c.spell.rareza) if c.spell != null else -1,
		"pity": pity,
		"cuando": int(Time.get_unix_time_from_system()),
	})
	while Game.gacha_historial.size() > GACHA_HISTORIAL_MAX:
		Game.gacha_historial.pop_back()
