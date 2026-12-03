# ============================================================
#  capa_jugador.gd  (class_name CapaJugador)
#  LA FABRICA DE CAPAS: convierte "esta funcion sabe donde van mis elipses" en un SpriteFrames
#  completo, con sus 8 direcciones, sus 8 animaciones y su atlas.
#
#  Es lo que hace que escribir una pieza de armadura nueva sea escribir UNA funcion. El cuerpo, un
#  peto, un casco y una espada tienen exactamente el mismo trabajo alrededor -- recorrer las
#  animaciones, pedirle el esqueleto a PoseJugador, pintar, contornear, cachear, empaquetar --, y
#  ese trabajo esta aqui una sola vez.
#
#  Y hay un motivo mas fuerte que ahorrar teclas: LA COHERENCIA ENTRE CAPAS DEJA DE SER ALGO QUE
#  HAYA QUE VIGILAR. Como todas las capas se montan por aqui, todas salen con las mismas
#  animaciones, el mismo numero de fotogramas y el mismo lienzo, porque los tres salen de
#  PoseJugador.ANIMS y PoseJugador.lienzo. Si cada generador montara lo suyo, bastaria con que uno
#  se dejara 'sigilo' para que el personaje se quedara en calzoncillos al agacharse -- sin error,
#  sin aviso, y solo visible agachandose.
#
#  EL CONTRATO DE UN PINTOR (lo unico que escribe quien añade una capa):
#      func(esq: Dictionary, piezas: Array) -> void
#  Recibe el esqueleto de ESTE fotograma (ver PoseJugador.esqueleto) y va metiendo piezas con
#  PoseJugador._TProyeccion.poner / PoseJugador._TProyeccion.cadena. No decide colores (eso es la paleta), ni direcciones, ni
#  fotogramas: solo donde caen sus elipses cuando el cuerpo esta ASI.
#
#  CAPAS, Y NO COMBINACIONES: ver la cabecera de pose_jugador.gd. Aqui lo que importa es la
#  consecuencia practica -- una capa se hornea SOLA, sin saber que llevara debajo ni encima.
# ============================================================

extends RefCounted
class_name CapaJugador

# Las capas del jugador tienen carpeta propia. Son ~35 (un cuerpo, veinte de armadura, catorce de
# mano) y mezcladas con los bichos no habria forma de ver de un vistazo cuanto ocupa cada cosa.
const CARPETA := "res://assets/sprites/player/"

# El tono 0 siempre es el vacio (contrato de SpriteLienzo), y el 1 y el 2 se reservan para la sombra
# de suelo y el borde. A partir del 3, cada capa pone lo suyo.
#
# ESTAN FIJOS PARA TODAS LAS CAPAS a proposito: 'contornear' necesita saber que dos tonos cuentan
# como hueco, y si cada capa los pusiera en un indice distinto habria que pasarselos por parametro
# a todo. Ademas asi una capa puede mirar el tono de otra sin traducir.
const T_VACIO := 0
const T_SOMBRA_SUELO := 1
const T_BORDE := 2

# La geometria cacheada por (capa, animacion, fotograma, direccion, escala). NO por color: ese es el
# truco que ya usan los bichos y que aqui vale doble, porque el color del jugador ni siquiera entra
# en el dibujo -- se hornea en gris y se tiñe en el juego (ver 'generar').
static var _cache_plantillas: Dictionary = {}
# Los SpriteFrames ya montados, por clave de capa.
static var _cache: Dictionary = {}
# Lo leido de disco. Un null cacheado significa "ya se miro y no estaba", para no volver a mirar.
static var _horneado: Dictionary = {}
# Las que NO se sueltan nunca (MunecoJugador.hojas_fijas): tenerlas aqui les sube la cuenta de referencias, y
# SpriteLienzo.soltar_sin_usar solo suelta las que nadie mas tiene.
static var _fijas: Array[SpriteFrames] = []


static func fijar(sf: SpriteFrames) -> void:
	if sf != null and not _fijas.has(sf):
		_fijas.append(sf)


# ============================================================
#  LA CAPA ENTERA
# ============================================================
# 'clave' identifica la capa en el cache y en el disco ("cuerpo", "peto_placas", "arma_mandoble"...).
# 'colores' son los colores de cada tono EN EL ORDEN DEL ENUM de la capa (contrato de
# SpriteLienzo.paleta), empezando por los tres fijos de arriba.
#
# POR QUE SE HORNEA EN GRIS Y SE TIÑE DESPUES, que es LO UNICO que se aparta del camino de los
# bichos: un bicho tiene tres o cuatro colores en toda su vida, asi que hornear una variante por
# color sale barato. Una pieza de armadura, no -- cambia con el material, con el tier y con la
# rareza, y son ocho rarezas por vete a saber cuantos materiales. Un peto de hierro epico y otro
# comun son EL MISMO DIBUJO con otro tinte, asi que se hornea uno y lo tiñe metal.gdshader, que ya
# esta escrito y ya sabe hacer tinte y brillo metalico. Sin esto la cuenta de atlas se dispara y con
# esto se queda en ~35.
static func generar(clave: String, pintor: Callable, colores: Array, esc: float = 1.0) -> SpriteFrames:
	var e: float = snappedf(esc, 0.05)     # se cuantiza o el cache no acierta
	var ck: String = "%s_%.2f" % [clave, e]
	if _cache.has(ck):
		return _cache[ck]
	var lz: Vector2i = PoseJugador.lienzo(e)
	var anims: Array = []
	for a in PoseJugador.ANIMS:
		var nombre: String = a["n"]
		var dirs: int = int(a["dirs"])
		var marcos: int = int(a["marcos"])
		# 'ancla' desplaza que direcciones se hornean: una anim de 'dirs': 1 con 'ancla': 4 se hornea
		# solo al norte (encaje/muerte). Las de 8 direcciones van con ancla 0 y no cambian.
		var anc: int = int(a.get("ancla", 0))
		for k in dirs:
			var dir: int = (anc + k) % 8
			var plantillas: Array = []
			for i in marcos:
				var pk: String = "%s_%s_%d_%d_%.2f" % [clave, nombre, i, dir, e]
				var plant: PackedByteArray = _cache_plantillas.get(pk, PackedByteArray())
				if plant.is_empty():
					plant = plantilla(pintor, nombre, i, dir, e)
					_cache_plantillas[pk] = plant
				plantillas.append(plant)
			anims.append({"nombre": "%s_%d" % [nombre, dir], "loop": bool(a["loop"]),
				"fps": float(a["fps"]), "plantillas": plantillas})
	var sf: SpriteFrames = SpriteLienzo.montar_frames(
		anims, SpriteLienzo.paleta(colores), lz.x, lz.y)
	_cache[ck] = sf
	return sf


# La plantilla de UN fotograma: que tono le toca a cada celda.
static func plantilla(pintor: Callable, anim: String, marco: int, dir: int,
		esc: float) -> PackedByteArray:
	var lz: Vector2i = PoseJugador.lienzo(esc)
	var plant := PackedByteArray()
	plant.resize(lz.x * lz.y)
	# EL 'resize' NO PONE CEROS: reserva sitio y deja lo que hubiera en esa memoria. Sin este 'fill',
	# toda celda que la capa no pinte sale con BASURA -- y se ve, literalmente, como ruido de puntos
	# blancos y negros por todo el lienzo. Aparecio en la capa de la cara mirando al norte, que es un
	# fotograma en el que no se dibuja nada (una nuca no tiene ojos): el fotograma entero era ruido.
	#
	# En las demas capas colaba de milagro, porque casi siempre la memoria recien pedida viene a cero;
	# es un fallo latente que se despierta en cuanto el proceso recicla un bloque usado.
	plant.fill(0)
	var esq: Dictionary = PoseJugador.esqueleto(anim, marco, dir, esc)
	var piezas: Array = []
	pintor.call(esq, piezas)
	if piezas.is_empty():
		return plant     # una capa puede no dibujar nada en esta direccion (la cara de espaldas)

	# EL ORDEN DE LA LISTA ES LA PROFUNDIDAD: no hay z-buffer, las ultimas tapan a las primeras. Por
	# eso el pintor mete primero lo que va detras (la pierna del fondo) y al final lo que va delante.
	for p in piezas:
		var pos: Vector2 = p["pos"]
		var r: Vector2 = p["radio"]
		SpriteLienzo.elipse(plant, lz.x, lz.y, pos.x, pos.y, r.x, r.y, int(p["tono"]),
			float(p["ang"]), p["solo_sobre"], float(p["persp"]))

	# CONTORNO AL FINAL, sobre la silueta ya fusionada, nunca pieza a pieza: si no, cada elipse
	# traeria su propio circulito marcado por dentro y el brazo dejaria de leerse como parte del
	# cuerpo. La sombra del suelo cuenta como hueco -- es una mancha translucida, no eres tu.
	# Los SELLOS DE PIXELES (ojos y boca, ver CaraSprites.sello) van sin contorno: ya son el dibujo
	# exacto, y en una figura de uno o dos pixeles de grueso TODOS los pixeles tocan el vacio, asi que el
	# contorno se la comia entera (salian caras sin ojos).
	if bool(piezas[0].get("sin_contorno", false)):
		return plant
	SpriteLienzo.contornear(plant, SpriteLienzo.caja_de_piezas(piezas, lz.x, lz.y), lz.x, lz.y,
		T_BORDE, T_VACIO, T_SOMBRA_SUELO)
	return plant


# ============================================================
#  DISCO
# ============================================================
# Misma cadena de prioridad que los bichos: si la capa esta horneada se carga (milisegundos) y si no
# se dibuja al vuelo. Esa caida es deliberada: sin ella, cada retoque de un peto obligaria a hornear
# antes de poder verlo.
static func frames(clave: String, pintor: Callable, colores: Array, esc: float = 1.0) -> SpriteFrames:
	var e: float = snappedf(esc, 0.05)
	var ck: String = "%s_%.2f" % [clave, e]
	if not _horneado.has(ck):
		# PEREZOSA: cada animacion se monta al pedirla (ver SpriteLienzo.cargar_horneado y MunecoJugador._que_anim).
		_horneado[ck] = SpriteLienzo.cargar_horneado(ck, CARPETA, true)
	if _horneado[ck] != null:
		return _horneado[ck]
	return generar(clave, pintor, colores, e)


static func hornear(sf: SpriteFrames, clave: String, esc: float = 1.0) -> int:
	return SpriteLienzo.hornear(sf, "%s_%.2f" % [clave, snappedf(esc, 0.05)], CARPETA)


# ============================================================
#  LA PALETA EN GRIS
# ============================================================
# Los cinco escalones que usa casi cualquier capa. Se hornean asi y el tinte los lleva a su color en
# el juego, asi que el gris NO es un color de relleno provisional: es el dibujo definitivo.
#
# El valor medio va en 0.62 y no en 0.5 porque metal.gdshader mezcla hacia el tinte
# (mix(textura, color, alpha)) y ademas le suma un bisel: partiendo de un gris medio de verdad, todo
# salia apagado. Con la escala un poco alta, el tinte queda con el brillo que se espera.
# ============================================================
#  LA RAMPA DE INDICES: para las capas cuyo color se decide EN EL JUEGO
# ============================================================
# Las capas de EQUIPO (armas, escudos, armaduras) no se hornean con sus colores de verdad: se hornean
# con esta rampa, que es una escala de grises exactos donde el gris ES el numero de tono. Luego
# paleta_equipo.gdshader deshace la cuenta y saca el color de una tabla.
#
# POR QUE, Y ES LA DECISION DE FONDO DE TODO ESTO: el color de una pieza de equipo depende de su
# material, y el material depende del tier y del nivel de mejora -- tres familias por tres tiers por
# tres bandas, veintisiete. Hornear una copia por combinacion es lo que hacen los bichos
# (RataSprites._clave mete el color en el nombre del fichero), y a ellos les sale barato porque un
# bicho tiene tres colores en toda su vida. Aqui serian 57 capas x 27 = mas de mil quinientos atlas.
#
# Y TEÑIR NO VALE, que es el otro camino que ya existe: el tinte MULTIPLICA por un solo color, asi que
# la pieza entera acaba de un matiz y el oro de una cresta deja de ser oro. Para el pelo y la ropa eso
# esta bien (una camisa es de un color); para el equipo era justo lo que no se queria perder.
#
# La rampa deja los tonos en i/(n-1), separados de sobra para que el redondeo del PNG (enteros de 8
# bits) no confunda uno con el vecino: con 16 tonos hay 17 valores de diferencia entre dos, y el
# horneado es PNG sin perdida.
#
# EL TONO 1 (la sombra de suelo) AQUI ES UN GRIS OPACO MAS, no un negro semitransparente: su
# transparencia la pone la tabla de colores. Si se dejara semitransparente, su luminancia dejaria de
# ser la del indice y el shader lo leeria como otro tono.
const RAMPA_TONOS := 16

static func rampa_indices(n: int) -> Array:
	var out: Array = [Color(0, 0, 0, 0)]
	for i in range(1, n):
		var g: float = float(i) / float(RAMPA_TONOS - 1)
		out.append(Color(g, g, g, 1.0))
	return out


static func grises(borde := 0.20, sombra := 0.42, base := 0.62, luz := 0.80, brillo := 0.94) -> Array:
	return [
		Color(0, 0, 0, 0),                      # T_VACIO
		Color(0, 0, 0, 0.20),                   # T_SOMBRA_SUELO
		Color(borde, borde, borde),             # T_BORDE
		Color(sombra, sombra, sombra),
		Color(base, base, base),
		Color(luz, luz, luz),
		Color(brillo, brillo, brillo),
	]


# La sombra de contacto, que la lleva TODA capa que toque el suelo. Se pone a altura cero: acompaña
# al personaje por el suelo pero no sube con el cuando bota, y esa separacion es lo que se lee como
# un salto. Sin ella el personaje flota, y canta al lado de un bicho que no flota.
#
# No lleva escorzo a mano: con altura cero, la proyeccion de PoseJugador._TProyeccion.poner ya la deja aplastada
# en cos(45), que es exactamente lo que le toca a una mancha tumbada en el suelo.
static func sombra_suelo(piezas: Array, esq: Dictionary, rx: float = 8.5, ry: float = 5.2) -> void:
	PoseJugador._TProyeccion.poner(piezas, esq, Vector3.ZERO, Vector3(rx, ry, 0.0), T_SOMBRA_SUELO,
		{"en_suelo": true, "gira": false})


# ============================================================
#  EL HUECO DEL BRAZO: LO NECESITA TODA CAPA QUE VISTA EL TRONCO
# ============================================================
# EL SINTOMA, cuando falta, son dos quejas que parecen cosas distintas: "de perfil no tiene brazo" y
# "el pantalon se pinta encima del brazo". Es la misma causa. Las capas se apilan con un z FIJO
# (cuerpo 1 · piernas 2 · torso 3, ver JugadorSprites) y NO hay z-buffer por profundidad, asi que lo
# que viste gana siempre al cuerpo -- tambien cuando el brazo esta claramente DELANTE.
#
# Y EL Z FIJO NO SE PUEDE TOCAR: ordenar estas capas por profundidad es lo que hacia desaparecer la
# camisa entera de espaldas al andar (ver la nota de MunecoJugador._ordenar). O sea que el arreglo no
# es reordenar, es RECORTAR.
#
# VIVE AQUI Y NO EN LA ROPA porque lo necesitan las dos: la camisa se comia el brazo de perfil y el
# peto de armadura se lo comeria igual, por el mismo z y con la misma forma. Tenerlo dos veces era
# garantizar que el dia que se corrigiera uno, el otro se quedara con el fallo -- y que nadie lo
# notara hasta ponerse esa pieza concreta y mirar de perfil.
#
# LOS TONOS VAN POR PARAMETRO, y por eso esto puede ser comun: cada capa numera los suyos a partir de
# T_PRIMER_LIBRE, asi que "el tono base" no es el mismo numero en todas. Lo que si es comun es el
# VACIO (contrato de SpriteLienzo), que es lo que de verdad hace el recorte.
#
# EL GUARDARRAIL DE PROFUNDIDAD NO ES OPCIONAL. Este recorte muerde el tono base, no solo el de
# fondo, porque el brazo de delante se proyecta sobre el pecho iluminado. Sin comprobar que el brazo
# esta de verdad DELANTE, de espaldas se abriria un boquete en mitad de la prenda por donde no hay
# nada.
#
# Los radios salen del brazo que dibuja CuerpoSprites, no de numeros a mano, y con un pelin de mas
# ('holgura'): a ras exacto queda un hilo de prenda entre el recorte y el contorno del brazo, que se
# lee como un halo sucio pegado al codo. En la capa de las piernas hace falta MAS holgura, porque
# alli el corte cae en el canto de la cinturilla y a ras dejaba una mota suelta de cuatro pixeles.
#
# 'desde' RECORTA MENOS BRAZO, empezando esa fraccion mas abajo del tramo hombro->codo. Lo necesita
# quien lleve HOMBRERA: una hombrera va encima del brazo, asi que el recorte no puede llegar hasta el
# hombro o le corta el enganche con el peto y la deja FLOTANDO -- un trozo suelto en el validador de
# islas y, a la vista, una hombrera partida en dos al correr. Una prenda sin hombrera (la camisa) lo
# deja en 0 y recorta el brazo entero, que es lo que le toca.
static func hueco_brazo(piezas: Array, esq: Dictionary, izq: bool, tonos: Array,
		holgura: float = 1.06, desde: float = 0.0) -> void:
	var p: Dictionary = esq["puntos"]
	var id_mano: StringName = PoseJugador._TMontajeEsqueleto.P_MANO_IZQ if izq else PoseJugador._TProyeccion.P_MANO_DER
	if PoseJugador._TProyeccion.profundidad(esq, id_mano) <= PoseJugador._TProyeccion.profundidad(esq, PoseJugador._TMontajeEsqueleto.P_TORSO):
		return
	var hombro: Vector3 = p[PoseJugador._TProyeccion.P_HOMBRO_IZQ if izq else PoseJugador._TProyeccion.P_HOMBRO_DER]
	var codo: Vector3 = p[PoseJugador._TMontajeEsqueleto.P_CODO_IZQ if izq else PoseJugador._TMontajeEsqueleto.P_CODO_DER]
	var mano: Vector3 = p[id_mano]
	var o := {"solo_sobre": tonos}
	# El mismo arranque que el brazo del cuerpo (metido dentro del pecho), o el recorte deja un medio
	# pixel de prenda justo en la juntura del hombro.
	var arranque := Vector3(hombro.x * 0.88, hombro.y, hombro.z - 2.0)
	# El radio del arranque se estrecha con el, o el recorte volveria a llegar al hombro por lo gordo
	# aunque empiece mas abajo -- y con el la hombrera se soltaria otra vez.
	var r0: float = CuerpoSprites.R_BRAZO
	if desde > 0.0:
		arranque = arranque.lerp(codo, desde)
		r0 = lerpf(CuerpoSprites.R_BRAZO, CuerpoSprites.R_ANTEBRAZO, desde)
	PoseJugador._TProyeccion.cadena(piezas, esq, arranque, codo,
		r0 * holgura, CuerpoSprites.R_ANTEBRAZO * holgura, T_VACIO, o)
	PoseJugador._TProyeccion.cadena(piezas, esq, codo, mano,
		CuerpoSprites.R_ANTEBRAZO * holgura, CuerpoSprites.R_ANTEBRAZO * 0.92 * holgura, T_VACIO, o)
	var m: float = CuerpoSprites.R_MANO * holgura
	PoseJugador._TProyeccion.poner(piezas, esq, mano, Vector3(m, m, m), T_VACIO, o)


# EL HUECO DE LA CABEZA: lo mismo que el del brazo y por el mismo motivo, pero arriba.
#
# LA CARA VA SIEMPRE CERRADA POR SU LINEA NEGRA. La cabeza vive en la capa del cuerpo y su contorno
# se dibuja ahi; lo que viste el tronco va POR ENCIMA, asi que toda pieza que se proyecte sobre la
# barbilla TAPA ESA LINEA y la cara se queda sin cerrar por abajo. Se nota de frente (la prenda asoma
# por encima de la mandibula) y sobre todo en SE y SW, donde ademas le corta un trozo de mejilla.
#
# VA AL FINAL DEL TODO en el pintor que lo use, despues de mangas y hombreras: la pieza que se sube a
# la cara suele ser justo la ultima que se dibujo.
#
# Los radios salen de la cabeza que dibuja CuerpoSprites, no de numeros a mano: si algun dia cambia
# la forma de la cabeza, el hueco la sigue solo. Y va A RAS (holgura 1.0): con holgura de mas queda
# un anillo de piel entre las dos lineas negras y el cuello de la prenda se lee como una BARRA gruesa
# cruzando el pecho en vez de como un arco.
static func hueco_cabeza(piezas: Array, esq: Dictionary, tonos: Array,
		holgura: float = 1.0) -> void:
	var r: Vector3 = Vector3(CuerpoSprites.R_CABEZA, CuerpoSprites.R_CABEZA * 0.90,
		CuerpoSprites.R_CABEZA * 0.96) * holgura
	PoseJugador._TProyeccion.poner(piezas, esq, esq["puntos"][PoseJugador._TMontajeEsqueleto.P_CABEZA], r,
		T_VACIO, {"solo_sobre": tonos})
