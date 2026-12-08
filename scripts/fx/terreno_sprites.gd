# ============================================================
#  terreno_sprites.gd  (class_name TerrenoSprites)
#  Las BALDOSAS del mapa, dibujadas por codigo. Hermano de SpritesEnemigo: aquel decide quien
#  dibuja a cada bicho, este dibuja el suelo, las paredes y lo que crece encima.
#
#  POR QUE NO REUSA SpriteLienzo.montar_frames. El motor de los bichos empaqueta por ESTANTES
#  (cada frame recortado a su caja real) porque alli el 70% de cada frame es aire. Una baldosa es
#  un cuadrado de 32x32 y ademas tiene que entrar en un TileSetAtlasSource, que exige rejilla
#  REGULAR. Asi que aqui el atlas es una rejilla. Lo que si se comparte es la idea: dibujar por
#  codigo, hornear a PNG y cargar el PNG en el juego.
#
#  POR QUE UN TileMapLayer Y NO Sprite2D CON texture_repeat. Un AtlasTexture no se puede repetir
#  (texture_repeat repetiria el atlas ENTERO, no la region), y ademas hace falta variante POR
#  CELDA para que una pared larga no se lea como un patron. El TileMapLayer hace las dos cosas,
#  batchea el dibujado el solo y ademas sabe animar baldosas de serie.
#
# ------------------------------------------------------------
#  EL CONCEPTO: CAPAS, NO CASOS SUELTOS
# ------------------------------------------------------------
#  Aqui no hay "la funcion del musgo" y "la funcion del agua". Hay CAPAS, y una capa es una receta
#  con cuatro datos: de que CLASE es, cuantos FRAMES tiene, si es SUPERPOSICION y con que paleta
#  se pinta. Con eso, meter un riachuelo, una veta de musgo, ceniza, hielo o setas es añadir una
#  entrada a CAPAS y su pintor -- no tocar el mapa ni el TileSet ni el horno.
#
#  Dos clases de capa:
#    BASE     -> N variantes sueltas, sin bordes. Es el relleno (el suelo de roca).
#    MASCARA  -> las 16 combinaciones de "por que lados NO soy yo mismo" (1 N, 2 E, 4 S, 8 O).
#                Es el AUTOTILE: sirve igual para la pared (donde el borde es la cara vista) que
#                para una mancha de musgo o un riachuelo (donde el borde es la orilla).
#
#  COMO CONECTAN CON TODO LO DEMAS. Una capa de superposicion se pinta en SU PROPIO TileMapLayer,
#  por encima del suelo, y sus baldosas de borde se desvanecen a alfa. Por eso el musgo casa con
#  cualquier suelo que le pongas debajo y el riachuelo puede desembocar en el estanque sin que
#  nadie tenga que dibujar la pieza "riachuelo-que-toca-lago": la orilla es transparente y lo de
#  abajo se ve. Conectan consigo mismas por el autotile y con el resto por el alfa.
#
#  ANIMACION. 'frames' > 1 reserva ese numero de celdas CONTIGUAS en el atlas por baldosa y
#  Godot las pasa solo (set_tile_animation_frames_count). El agua corre de verdad, no es un
#  degradado quieto.
#
#  SE HORNEA con herramientas/hornear_sprites.bat, igual que los bichos. Si el horneado no esta, se dibuja al
#  vuelo: son unas pocas decenas de baldosas y cuesta milisegundos, asi que tocar los colores no
#  rompe el desarrollo.
# ============================================================

extends RefCounted
class_name TerrenoSprites

const CARPETA := "res://assets/sprites/terreno/"

# El lado de la baldosa es EL de la rejilla del mapa. No es negociable: si no coinciden, el
# TileMapLayer estira y se pierde el pixel-art.
const LADO := 32
# (07/12, el jefe: "la mazmorra en pixel mas gordo, x2"; "rehornea las baldosas a 16") EL LADO DEL DIBUJO: las baldosas se
# PINTAN a 16x16 (todas las medidas en pixeles de los pintores van a esta escala) y el atlas se amplia a LADO sin mezclar.
# Asi cada detalle se dibuja ya gordo (engordar despues perdia las lineas de 1 px). El resto del juego sigue viendo 32.
static var LD: int = LADO   # vale LADO (32) siempre, y LADO_DIBUJO solo mientras generar() pinta el atlas de la mazmorra:
                            # el PUEBLO (PuebloTerreno) usa los mismos pintores y ayudantes a 32 y no cambia
const LADO_DIBUJO := 16


# Una medida en pixeles de 32 (las constantes de abajo), a la escala a la que se esta dibujando.
static func _s(v: float) -> float:
	return v * float(LD) / float(LADO)


static func _si(v: int) -> int:
	return maxi(1, roundi(float(v) * float(LD) / float(LADO)))

# Ancho del atlas en celdas. Tiene que ser multiplo del mayor 'frames' de CAPAS para que los
# frames de una baldosa animada quepan seguidos en la misma fila.
const COLS := 32   # (07/12) los 32 fotogramas del agua seguidos en una fila

enum Clase { BASE, MASCARA }


# ============================================================
#  LAS CAPAS
# ============================================================
# El orden de CAPAS_ORDEN fija el reparto del atlas. Añadir una capa AL FINAL no mueve a las de
# arriba, o sea que un horneado viejo de otra capa sigue valiendo mientras se desarrolla.
const CAPAS_ORDEN := ["suelo", "muro", "musgo", "agua", "sumidero", "columna", "flor", "hondo",
	"lago", "losa", "limo", "costra", "brote"]

# ------------------------------------------------------------
#  'bloque': POR QUE LA TEXTURA NO SE VE A CUADROS
# ------------------------------------------------------------
# El primer intento fue "varias variantes por mascara, elegidas por hash de la celda". No basta, y
# el motivo es de fondo: el ruido de una baldosa es PERIODICO DENTRO DE ELLA (tiene que serlo,
# para que su borde derecho case con su propio borde izquierdo). Eso hace que dos baldosas
# IGUALES casen perfectamente... y que dos DISTINTAS no casen en absoluto. Con variantes al azar,
# casi todas las juntas son entre baldosas distintas, asi que el dibujo se corta en seco cada 32
# px y sale una rejilla marcada -- justo lo que las variantes venian a evitar.
#
# La solucion es dejar de pensar en baldosas sueltas y pensar en un TAPIZ: se dibuja una textura
# continua de 'bloque' x 'bloque' baldosas (4x4 = 128 px), periodica en ese tamaño, y se trocea.
# Cada trozo va SIEMPRE en la misma posicion del tapiz -- la celda (x,y) usa el trozo
# (x mod 4, y mod 4) -- asi que las juntas son las que ya tenia el tapiz por dentro: ninguna.
# Y de propina la repeticion pasa de notarse cada 32 px a cada 128, que ya no se ve.
#
# Consecuencia: 'variantes' NO se elige, sale de bloque² (16 trozos por mascara). Y la variante
# deja de ser aleatoria: es la POSICION en el tapiz. Sigue siendo estable y sigue saliendo igual
# en la maquina del invitado, ahora sin depender ni del hash.
const CAPAS := {
	# El relleno pisable. Sin bordes: lo que dibuja la silueta de una sala es el MURO.
	"suelo": {"clase": Clase.BASE, "bloque": 4, "frames": 1, "overlay": false},
	# La roca. Su 'mascara' no es una orilla: es por donde el bloque esta EXPUESTO al suelo, y de
	# ahi salen la cara vista y el filo de la coronacion.
	"muro": {"clase": Clase.MASCARA, "bloque": 4, "frames": 1, "overlay": false},
	# Superposiciones. Se pintan encima y sus bordes mueren en alfa.
	"musgo": {"clase": Clase.MASCARA, "bloque": 4, "frames": 1, "overlay": true},
	# El agua va a bloque 2 y no 4: son CUATRO frames por baldosa, asi que subirla a 16 trozos
	# multiplicaria el atlas por cuatro. Y se le nota menos: la corriente ya esta moviendose.
	"agua": {"clase": Clase.MASCARA, "bloque": 2, "frames": 32, "overlay": true},   # (07/12) 32: "la corriente va a tirones" (con 4, saltos de 8 px; ver _pintar_agua)
	# EL FONDO DEL LAGO. Un rio corre y se ve entero; un lago tiene HONDO, y sin eso una lamina de
	# agua quieta se lee como una alfombra azul. Esto es el velo que la ahonda por el centro.
	#
	# Va en su propia capa y no dentro de "agua" porque la mascara del autotile son CUATRO BITS que
	# dicen "por donde tengo borde", no "cuanto de dentro estoy": la profundidad no cabe ahi. Y va
	# ENCIMA del agua, no debajo, porque lo que oscurece es la lamina entera vista desde arriba.
	#
	# Y va a UN frame, no a cuatro, aunque el agua de debajo se mueva: es un velo translucido y la
	# corriente se ve a traves de el. Eso mismo es lo que hace que el lago parezca QUIETO mientras
	# el riachuelo corre, siendo los dos la misma capa de agua. De propina cuesta 8 filas de atlas
	# en vez de 32, que importa porque el atlas se hornea cinco veces.
	"hondo": {"clase": Clase.MASCARA, "bloque": 2, "frames": 1, "overlay": true},
	# EL LAGO. Es la capa "agua" con una sola diferencia, y esa diferencia es todo el asunto: aqui
	# el ruido no se DESPLAZA, da una vuelta pequeña y vuelve. Ver _pintar_agua.
	#
	# Va en una capa aparte y no como variante de "agua" porque lo que cambia no es el dibujo sino
	# COMO SE MUEVE, y eso en un TileSet es la baldosa entera. Comparten tapiz, paleta y ruido base,
	# asi que en la fase 0 dibujan exactamente lo mismo: por eso pueden tocarse sin costura.
	"lago": {"clase": Clase.MASCARA, "bloque": 2, "frames": 1, "overlay": true},   # (07/12) quieta: la mueven los brillos de la tarjeta
	# EL DESAGUE. Existe por una regla de diseño: el agua NUNCA puede terminar en seco. Un
	# riachuelo sale de una pared y tiene que acabar en el lago, meterse en otra pared o colarse
	# por un sumidero. Sin esta pieza, la tercera salida no existe y el trazado se queda sin
	# manera de cerrar el recorrido cuando no hay lago cerca. Ver dungeon_floor._trazar_agua.
	#
	# Bloque 1: es una pieza SUELTA (hay uno por piso como mucho), no un tapiz. No tiene vecinos
	# con los que casar, asi que no necesita el tratamiento de los demas.
	"sumidero": {"clase": Clase.BASE, "bloque": 1, "frames": 1, "overlay": true},
	# LA COLUMNA de la cueva: una estalagmita suelta en medio de una sala. Es roca de verdad (choca
	# y tapa la luz), pero NO se dibuja como muro: probado, una celda de pared con los cuatro lados
	# expuestos sale como un azulejo plano y claro que parece un fallo grafico, no una piedra. Asi
	# que la celda se pinta de SUELO y encima va esta pieza con su forma.
	#
	# Bloque 4 y no 1: son varias por sala y con una sola forma se veria el calco enseguida. Al ir
	# por tapiz, la que toca sale de la posicion de la celda, asi que dos vecinas nunca son iguales.
	"columna": {"clase": Clase.BASE, "bloque": 4, "frames": 1, "overlay": true},
	# LA FLOR que alumbra. Va sobre una celda de musgo y son UNAS POCAS MOTAS, no la celda teñida:
	# lo que brilla tiene que ser un punto concreto, porque de lo contrario el piso entero se
	# ilumina y el farolillo deja de hacer falta.
	"flor": {"clase": Clase.BASE, "bloque": 4, "frames": 1, "overlay": true},

	# ------------------------------------------------------------
	#  LA SALA DEL JEFE
	#  Cuatro motivos que se pintan SOLO dentro de su sala y del anillo de muro que la rodea. Van en
	#  GRIS NEUTRO a proposito: el color de cada jefe lo pone el modulate de su TileMapLayer (ver
	#  DungeonFloor._TGeometria._tenir_sala_jefe), asi que un mismo motivo vale para el limo azul del Rey Slime y
	#  para la piedra del Minotauro sin duplicar ni una fila de atlas.
	#
	#  Y por eso las cuatro son BASE menos "limo": lo que decide si un motivo necesita mascara es si
	#  tiene ORILLA. Un charco la tiene (se acaba en algun sitio y ese borde se ve); una losa no --
	#  su borde es la junta, que ya lleva dibujada dentro.
	# ------------------------------------------------------------
	# EL SUELO TRABAJADO. Losas con junta, desgaste y alguna esquina rota. Se pinta ENCIMA del suelo
	# del piso, asi que la roca de debajo sigue asomando por las juntas: es un suelo puesto sobre la
	# mazmorra, no otro suelo.
	"losa": {"clase": Clase.BASE, "bloque": 4, "frames": 1, "overlay": true},
	# LA MANCHA (el limo del Rey Slime). Con mascara porque un charco necesita borde, y a bloque 2 y
	# no 4 por lo mismo que el agua: 16 mascaras x 16 trozos son 32 filas de atlas por cada uno de
	# los cinco horneados. A bloque 2 son 8, y en una mancha organica la repeticion no canta.
	"limo": {"clase": Clase.MASCARA, "bloque": 2, "frames": 1, "overlay": true},
	# LO QUE TREPA POR EL MURO de su sala. Lenguetas que suben desde el suelo: es lo que hace que la
	# sala se lea como suya tambien de lejos, cuando del suelo solo ves el trozo que alumbras.
	"costra": {"clase": Clase.BASE, "bloque": 4, "frames": 1, "overlay": true},
	# EL BROTE QUE ALUMBRA. Hermano de "flor" (mismas motas claras, misma idea) pero en su propia
	# capa: en los pisos de cueva las dos conviven en el mismo piso y cada una lleva su tinte.
	"brote": {"clase": Clase.BASE, "bloque": 4, "frames": 1, "overlay": true},
}


static func frames_de(capa: String) -> int:
	return int((CAPAS[capa] as Dictionary)["frames"])


static func bloque_de(capa: String) -> int:
	return int((CAPAS[capa] as Dictionary)["bloque"])


# Trozos del tapiz. NO se elige: es bloque al cuadrado (ver la nota de 'bloque' arriba).
static func variantes_de(capa: String) -> int:
	var b: int = bloque_de(capa)
	return b * b


# Cuantas baldosas distintas tiene la capa en total.
static func _cuantas(capa: String) -> int:
	var v: int = variantes_de(capa)
	return v if int((CAPAS[capa] as Dictionary)["clase"]) == Clase.BASE else 16 * v


# ============================================================
#  TRAMOS DE PISOS
# ============================================================
# Cada tramo de la mazmorra tiene su propio juego de baldosas, y el corte cae donde cambia lo que
# te encuentras: los pisos 1-6 son la mazmorra de piedra de siempre y del 7 en adelante es una
# CUEVA VIVA -- gruta humeda y fria, donde ya viven los insectos.
#
# Los tramos de mas abajo caen en el ultimo hasta que se dibujen, asi que el juego se ve entero
# desde el primer dia y meter el siguiente es añadir una entrada aqui con su paleta.
#
# 'formaciones' = si en este tramo crecen columnas de piedra sueltas en medio de las salas (ver
# DungeonFloor._TActores._sembrar_formaciones). La mazmorra de arriba esta picada por alguien y sus salas son
# limpias; una cueva natural no.
#
# 'estilo' = QUE PINTORES usa. No basta con cambiar la paleta: probado y dicho por el usuario --
# "no se nota nada, son la misma mierda; el suelo cambia de color pero de estilo no". Con el mismo
# dibujo, un tramo nuevo es el de siempre con un filtro encima. Lo que hace que algo parezca una
# cueva no es el tono: es que el borde de la roca ONDULE en vez de tener cantos rectos.
const TRAMOS := [
	{"desde": 1, "clave": "roca", "formaciones": false, "estilo": "picada"},
	{"desde": 7, "clave": "cueva", "formaciones": true, "estilo": "cueva"},
]


# El estilo de dibujo de un tramo (ver TRAMOS). Se busca por CLAVE y no por piso porque quien
# dibuja el atlas solo sabe de tramos.
static func estilo_de(tramo: String) -> String:
	# Una mezcla se dibuja con el estilo del tramo AL QUE VA: sus pintores saben hacerse a medias
	# (reciben cuanta mezcla llevan), que es lo que hace continua la transicion.
	var mez: Array = _partes_mezcla(tramo)
	if not mez.is_empty():
		return estilo_de(String(mez[1]))
	for t in TRAMOS:
		if String(t["clave"]) == tramo:
			return String(t.get("estilo", "picada"))
	return "picada"


# ¿En el piso dado crecen formaciones de piedra?
static func hay_formaciones(piso: int) -> bool:
	var si: bool = false
	for t in TRAMOS:
		if piso >= int(t["desde"]):
			si = bool(t.get("formaciones", false))
	return si


static func tramo_de(piso: int) -> String:
	var clave: String = TRAMOS[0]["clave"]
	for t in TRAMOS:
		if piso >= int(t["desde"]):
			clave = String(t["clave"])
	return clave


# ============================================================
#  PALETAS
# ============================================================
# Una rampa de 5 tonos por capa, ordenada de oscuro a claro. Que sean escalones y no un degradado
# continuo es lo que hace que se lea como pixel-art: el ruido elige ESCALON, no color, igual que
# los bichos eligen tono y no RGB (ver SpriteLienzo).
const PALETAS := {
	"roca": {
		"suelo": [
			Color(0.085, 0.080, 0.100), Color(0.115, 0.110, 0.135),
			Color(0.145, 0.140, 0.170), Color(0.175, 0.168, 0.205),
			Color(0.205, 0.196, 0.240),
		],
		"muro": [
			Color(0.150, 0.145, 0.180), Color(0.225, 0.215, 0.265),
			Color(0.300, 0.288, 0.350), Color(0.370, 0.352, 0.430),
			Color(0.445, 0.425, 0.515),
		],
		"musgo": [
			Color(0.090, 0.170, 0.110), Color(0.120, 0.225, 0.135),
			Color(0.160, 0.290, 0.165), Color(0.205, 0.355, 0.195),
			Color(0.260, 0.430, 0.230),
		],
		"agua": [
			Color(0.055, 0.115, 0.190), Color(0.075, 0.165, 0.265),
			Color(0.100, 0.225, 0.340), Color(0.145, 0.300, 0.420),
			Color(0.230, 0.420, 0.530),
		],
		# EL FONDO DEL LAGO. Va POR DEBAJO del agua en tono aunque se pinte por ENCIMA: es un velo
		# que se traga la luz, no otro color de agua. Por eso arranca casi en negro y ni su escalon
		# mas claro llega al mas oscuro de "agua" -- si se cruzaran, el centro del lago se leeria
		# como otra cosa flotando dentro y no como el mismo agua, mas honda.
		"hondo": [
			Color(0.010, 0.022, 0.040), Color(0.016, 0.034, 0.058),
			Color(0.022, 0.046, 0.076), Color(0.028, 0.058, 0.094),
			Color(0.036, 0.072, 0.114),
		],
	},
	# CUEVA VIVA (pisos 7+). La de arriba es una mazmorra de piedra picada, gris y seca; esta es
	# roca natural, humeda y FRIA. Tres decisiones deliberadas:
	#
	#  - Todo vira al AZUL VERDOSO. No es un filtro encima: la rampa entera esta corrida hacia el
	#    cian, asi que el escalon mas claro de un muro de cueva sigue siendo mas frio que el mas
	#    oscuro de uno de roca. Es lo que hace que al cruzar la frontera del piso 7 se note que has
	#    cambiado de sitio y no de iluminacion.
	#  - El SUELO es aun mas oscuro que arriba, por lo mismo que ya lo era alli (ver _pintar_suelo):
	#    es el fondo sobre el que destaca todo lo demas, y esto se juega a oscuras.
	#  - El MURO abre mas su rampa (del 0.09 al 0.52 frente al 0.15-0.44 de la roca). Una cueva es
	#    irregular: con el recorrido corto salia una pared plana, y lo que la hace parecer roca
	#    natural es que haya sombras hondas y cantos claros en la misma pared.
	"cueva": {
		"suelo": [
			Color(0.048, 0.066, 0.088), Color(0.068, 0.094, 0.122),
			Color(0.092, 0.126, 0.160), Color(0.118, 0.158, 0.198),
			Color(0.148, 0.194, 0.238),
		],
		# MEDIDO contra el de roca, porque "se ve distinto" no es una opinion: el primer intento se
		# distinguia sobre todo por ser MAS OSCURO (rojo 0.30 -> 0.20) y apenas por ser mas azul, y a
		# oscuras eso no se lee como otro material sino como la misma pared peor iluminada -- el
		# usuario dijo directamente que las paredes eran "literal las del piso anterior". Ahora el
		# azul casi DOBLA al rojo (antes lo pasaba en un 40%), que es lo que hace que cante como
		# roca humeda y fria en vez de como piedra gris en penumbra.
		"muro": [
			Color(0.070, 0.108, 0.148), Color(0.115, 0.178, 0.235),
			Color(0.165, 0.248, 0.322), Color(0.220, 0.325, 0.415),
			Color(0.285, 0.410, 0.520),
		],
		# El musgo de aqui abajo tira a turquesa, no al verde hierba de arriba: prepara el ojo para
		# el musgo que brilla, que es de esta misma familia de color.
		#
		# Y va MAS CLARO Y MAS SATURADO que el de la roca, aunque parezca al reves de lo que pide
		# una cueva mas oscura. El motivo salio de mirarlo: sobre la pared GRIS de arriba, un verde
		# apagado destaca solo; sobre la pared AZUL de aqui, un turquesa apagado comparte tono con
		# ella y el musgo desaparecia -- se veia una mancha algo mas oscura y ya. El contraste que
		# alli daba el color, aqui hay que darlo con el brillo.
		"musgo": [
			Color(0.075, 0.190, 0.170), Color(0.110, 0.270, 0.235),
			Color(0.155, 0.360, 0.305), Color(0.205, 0.450, 0.375),
			Color(0.270, 0.560, 0.455),
		],
		# LA FLOR que alumbra: el mismo aire que el musgo de aqui, pero llevado hasta el cian casi
		# blanco. Tiene que leerse como "ese musgo ha florecido" y a la vez cantar en la oscuridad.
		"flor": [
			Color(0.120, 0.420, 0.470), Color(0.180, 0.580, 0.640),
			Color(0.280, 0.740, 0.810), Color(0.480, 0.880, 0.930),
			Color(0.780, 0.985, 1.000),
		],
		# El agua, mas clara y mas viva que arriba: en una gruta es lo unico que refleja algo.
		"agua": [
			Color(0.042, 0.102, 0.148), Color(0.058, 0.145, 0.205),
			Color(0.080, 0.196, 0.268), Color(0.115, 0.258, 0.342),
			Color(0.180, 0.360, 0.455),
		],
		# El fondo de la cueva tira al turquesa como todo lo de aqui abajo, pero MENOS oscuro que el
		# de la roca: en una gruta el agua es lo unico que refleja algo, y un pozo negro en medio
		# romperia eso justo donde mas se mira.
		"hondo": [
			Color(0.008, 0.026, 0.038), Color(0.013, 0.040, 0.056),
			Color(0.019, 0.056, 0.076), Color(0.025, 0.072, 0.096),
			Color(0.033, 0.090, 0.118),
		],
	},
}


# ============================================================
#  TRAMOS MEZCLADOS
# ============================================================
# En un piso de corte no se pasa de un estilo al otro de golpe. Con dos atlas y una frontera, el
# cambio es UNA LINEA RECTA entre celda y celda: el usuario lo vio en cuanto lo jugo y lo llamo
# "super cortante". Asi que entre los dos hay escalones INTERMEDIOS -- baldosas que ya llevan algo
# del aspecto nuevo sin ser del todo el nuevo -- y la frontera pasa a ser una franja.
#
# Una mezcla se nombra "roca~cueva~2": los dos tramos y en que escalon esta. Se pinta con la paleta
# INTERPOLADA entre las dos y con los rasgos del estilo nuevo aplicados a medias (el borde muerde
# menos, las manchas de humedad son mas flojas...), asi que la transicion es continua de verdad y
# no un degradado de color sobre el mismo dibujo.
const MEZCLA_PASOS := 3      # escalones intermedios entre un tramo y el siguiente

static func clave_mezcla(a: String, b: String, paso: int) -> String:
	return "%s~%s~%d" % [a, b, paso]


# Si la clave es una mezcla, devuelve [tramo_a, tramo_b, t]; si no, vacio.
static func _partes_mezcla(clave: String) -> Array:
	var p: PackedStringArray = clave.split("~")
	if p.size() != 3:
		return []
	return [p[0], p[1], float(int(p[2])) / float(MEZCLA_PASOS + 1)]


# Cuanto del estilo NUEVO lleva esta clave: 0 = el tramo tal cual, 1 = el nuevo entero.
static func mezcla_de(clave: String) -> float:
	var m: Array = _partes_mezcla(clave)
	return float(m[2]) if not m.is_empty() else 1.0


static func _rampa(tramo: String, capa: String) -> Array:
	# Una mezcla usa la rampa interpolada entre las de sus dos tramos, color a color.
	var mez: Array = _partes_mezcla(tramo)
	if not mez.is_empty():
		var ra: Array = _rampa(String(mez[0]), capa)
		var rb: Array = _rampa(String(mez[1]), capa)
		var t: float = float(mez[2])
		var out: Array = []
		for i in mini(ra.size(), rb.size()):
			out.append((ra[i] as Color).lerp(rb[i] as Color, t))
		return out
	return _rampa_pura(tramo, capa)


static func _rampa_pura(tramo: String, capa: String) -> Array:
	var p: Dictionary = PALETAS.get(tramo, PALETAS["roca"])
	# La COLUMNA es piedra: usa la rampa del muro salvo que su tramo le de una propia. Asi una
	# estalagmita es del mismo material que las paredes de su cueva sin repetir cinco colores en
	# cada paleta (y si algun dia hay un tramo donde la piedra suelta sea de otra cosa, basta con
	# ponerle su entrada).
	if capa == "columna" and not p.has("columna"):
		return p.get("muro", p["suelo"]) as Array
	if capa == "flor" and not p.has("flor"):
		return p.get("musgo", p["suelo"]) as Array
	# EL LAGO ES LA MISMA AGUA. No tiene rampa propia y no debe tenerla: si el charco y el riachuelo
	# tuvieran colores distintos, por muy parecidos que fueran, la junta entre los dos se veria --
	# que es justo lo unico que esta separacion en dos capas tiene que evitar. Lo unico que cambia
	# entre ellos es que uno corre y el otro no (ver _pintar_agua).
	if capa == "lago":
		return p.get("agua", p["suelo"]) as Array
	# LAS CUATRO DE LA SALA DEL JEFE van en gris neutro: se dibujan con la rampa de la piedra del
	# tramo (asi el relieve y el contraste son los del sitio) y el COLOR se lo pone encima el
	# modulate de su capa, uno por jefe. Por eso no tienen paleta propia ni deben tenerla: dos jefes
	# del mismo tramo comparten atlas.
	if capa == "losa" or capa == "costra" or capa == "limo" or capa == "brote":
		return p.get("muro", p["suelo"]) as Array
	return p.get(capa, p["suelo"]) as Array


# ============================================================
#  REPARTO DEL ATLAS
# ============================================================
# Cada baldosa ocupa 'frames' celdas SEGUIDAS de una fila (Godot pone los frames de una animacion
# a partir de la celda de la baldosa, hacia la derecha). Cuando no caben en lo que queda de fila,
# se salta a la siguiente. El reparto es funcion PURA de la tabla CAPAS, asi que el que dibuja y
# el que consulta llegan al mismo sitio sin ponerse de acuerdo.
static var _plano_cache: Dictionary = {}

static func _plano() -> Dictionary:
	if not _plano_cache.is_empty():
		return _plano_cache
	var celdas: Dictionary = {}
	var col: int = 0
	var fila: int = 0
	for capa in CAPAS_ORDEN:
		var f: int = frames_de(capa)
		var propias: Dictionary = {}
		for i in _cuantas(capa):
			if col + f > COLS:
				col = 0
				fila += 1
			propias[i] = Vector2i(col, fila)
			col += f
		celdas[capa] = propias
		# Cada capa empieza en fila nueva: asi añadir una variante no descoloca a las de abajo.
		col = 0
		fila += 1
	_plano_cache = {"filas": fila, "celdas": celdas}
	return _plano_cache


# INDICE de una baldosa dentro de su capa. En una capa BASE es la variante a secas; en una de
# MASCARA las variantes van seguidas dentro de cada mascara (mascara 0 v0, mascara 0 v1, ...), que
# es lo que deja añadir una variante mas sin recolocar las mascaras.
static func indice(capa: String, mask: int, variante: int) -> int:
	var v: int = variantes_de(capa)
	if int((CAPAS[capa] as Dictionary)["clase"]) == Clase.BASE:
		return posmod(variante, v)
	return posmod(mask, 16) * v + posmod(variante, v)


# La celda del atlas. 'i' es el indice que devuelve indice().
static func celda_de(capa: String, i: int) -> Vector2i:
	return (_plano()["celdas"][capa] as Dictionary)[posmod(i, _cuantas(capa))]


# La celda del atlas que le toca a una posicion del mapa.
#
# El trozo del tapiz sale de la POSICION, no de un hash y desde luego no de un randf(): la celda
# (x,y) usa siempre el trozo (x mod bloque, y mod bloque), que es LO QUE HACE QUE NO SE VEAN LAS
# JUNTAS -- dos celdas vecinas reciben trozos vecinos del mismo dibujo continuo. De propina sale
# gratis lo de siempre: es estable entre reconstrucciones del piso y el invitado ve lo mismo que
# el host sin que viaje nada por la red. La 'semilla' ya no hace falta para elegir (el tapiz es el
# que es), pero se conserva en la firma porque el dia que haya varios tapices por tramo hara falta.
static func celda_para(capa: String, celda: Vector2i, mask: int, _semilla: int = 0,
		giro: int = 0) -> Vector2i:
	var b: int = bloque_de(capa)
	var c: Vector2i = celda
	var m: int = mask
	if posmod(giro, 4) != 0:
		# LA BALDOSA VA A SALIR GIRADA (ver transformada), asi que hay que pedir la de "antes de
		# girar": la mascara girada al REVES -- si no, la orilla que se dibuja arriba acabaria a un
		# lado -- y el trozo del tapiz que corresponda a las coordenadas giradas al reves, para que
		# dos celdas seguidas del mismo tramo sigan casando entre ellas despues del giro.
		m = rotar_mascara(mask, -giro)
		c = _girar_celda(celda, -giro, b)
	var v: int = posmod(c.y, b) * b + posmod(c.x, b)
	return celda_de(capa, indice(capa, m, v))


# ============================================================
#  GIRAR UNA BALDOSA AL COLOCARLA
#  El agua se dibuja corriendo HACIA EL SUR (ver _pintar_agua: el ruido se desplaza en -Y), y esa
#  direccion va horneada en el atlas. Un riachuelo, en cambio, va a donde va. La salida NO es
#  hornear una version por rumbo -- serian cuatro veces las 32 filas que ya ocupa el agua, en cada
#  uno de los cinco atlas, para dibujar lo mismo girado --: TileMapLayer.set_cell admite banderas de
#  transformacion, asi que las cuatro orientaciones salen de la misma baldosa y gratis.
#
#  'giro' va en cuartos de vuelta EN SENTIDO HORARIO.
# ============================================================
# Gira los cuatro bits de la mascara (1 N, 2 E, 4 S, 8 O): un cuarto de vuelta horario los corre una
# posicion, porque estan escritos en ese mismo orden.
static func rotar_mascara(m: int, giro: int) -> int:
	var k: int = posmod(giro, 4)
	var out: int = m & 0xF
	for _i in k:
		out = ((out << 1) | (out >> 3)) & 0xF
	return out


# Las coordenadas de una celda dentro del tapiz de bloque b, giradas. Girar la imagen un cuarto en
# horario lleva el punto (x, y) a (b-1-y, x).
static func _girar_celda(c: Vector2i, giro: int, b: int) -> Vector2i:
	var k: int = posmod(giro, 4)
	var x: int = posmod(c.x, b)
	var y: int = posmod(c.y, b)
	for _i in k:
		var nx: int = b - 1 - y
		y = x
		x = nx
	return Vector2i(x, y)


# Cuartos de vuelta (horarios) del SUR -- como esta dibujada el agua -- a 'dir'.
static func giro_para(dir: Vector2i) -> int:
	if dir == Vector2i(-1, 0):
		return 1     # oeste
	if dir == Vector2i(0, -1):
		return 2     # norte
	if dir == Vector2i(1, 0):
		return 3     # este
	return 0         # sur, o cualquier cosa rara: se queda como esta dibujada


# Las banderas de set_cell para ese giro. Con volteos y transposicion salen las cuatro vueltas: un
# giro horario es transponer y voltear en horizontal, y el de 180 son los dos volteos.
static func transformada(giro: int) -> int:
	match posmod(giro, 4):
		1:
			return TileSetAtlasSource.TRANSFORM_TRANSPOSE | TileSetAtlasSource.TRANSFORM_FLIP_H
		2:
			return TileSetAtlasSource.TRANSFORM_FLIP_H | TileSetAtlasSource.TRANSFORM_FLIP_V
		3:
			return TileSetAtlasSource.TRANSFORM_TRANSPOSE | TileSetAtlasSource.TRANSFORM_FLIP_V
	return 0



# ============================================================
#  RUIDO: POR CAMPOS, NO POR PIXEL
# ============================================================
# Ruido de valor con la RETICULA PERIODICA dentro de la baldosa. El periodo es lo que hace que las
# baldosas casen entre si: sin el, el borde derecho de una no tiene nada que ver con el borde
# izquierdo de la siguiente y sale una cuadricula marcada a fuego.
#
# POR QUE UN CAMPO ENTERO Y NO UNA FUNCION POR PIXEL. La primera version era ruido(x, y): cada
# pixel calculaba sus cuatro esquinas de reticula con un hash cada una, y cada pixel pide tres
# octavas. Son doce hashes por pixel, 1024 pixeles por baldosa y un par de cientos de baldosas: el
# horno no terminaba ni en cinco minutos.
#
# La reticula de una octava solo tiene 'per x per' valores distintos (16 para la octava gorda, 256
# para la fina) y se repiten para los 1024 pixeles. Asi que se calcula la TABLA una vez y luego el
# campo entero se interpola leyendo de ella. De doce hashes por pixel se pasa a ninguno.
# La tabla de la reticula, CACHEADA. Los 16 trozos de un tapiz comparten exactamente la misma
# reticula (son ventanas distintas del mismo dibujo), asi que calcularla una vez por trozo seria
# hacer el mismo trabajo dieciseis veces.
static var _tablas: Dictionary = {}

static func _tabla(lado: int, semilla: int) -> PackedFloat32Array:
	var clave: int = lado * 1000003 + semilla
	if _tablas.has(clave):
		return _tablas[clave]
	var t := PackedFloat32Array()
	t.resize(lado * lado)
	for j in lado:
		for i in lado:
			var n: int = i * 374761393 + j * 668265263 + semilla * 1013904223
			n = (n ^ (n >> 13)) * 1274126177
			t[j * lado + i] = float((n ^ (n >> 16)) & 0xFFFF) / 65535.0
	_tablas[clave] = t
	return t


# Un campo de ruido del tamaño de UNA baldosa, recortado del tapiz.
#   'per'    = nodos de reticula por baldosa (2 = manchas gordas, 16 = grano fino)
#   'bloque' = tamaño del tapiz en baldosas. La reticula se hace periodica en per*bloque, que es
#              lo que hace que el tapiz entero case consigo mismo y no cada baldosa por su cuenta.
#   'ox/oy'  = donde cae esta baldosa DENTRO del tapiz, en px.
static func _campo(per: int, semilla: int, ox: float = 0.0, oy: float = 0.0,
		sx: float = 1.0, bloque: int = 1) -> PackedFloat32Array:
	var lado: int = per * bloque
	var tabla: PackedFloat32Array = _tabla(lado, semilla)
	var paso: float = float(LD) / float(per)
	var out := PackedFloat32Array()
	out.resize(LD * LD)
	for y in LD:
		var fy: float = (float(y) + oy) / paso
		var y0: int = int(floor(fy))
		var ty: float = fy - float(y0)
		# smoothstep en los dos ejes: con interpolacion lineal a secas se ven los rombos de la
		# reticula
		ty = ty * ty * (3.0 - 2.0 * ty)
		var fa: int = posmod(y0, lado) * lado
		var fb: int = posmod(y0 + 1, lado) * lado
		var fila: int = y * LD
		for x in LD:
			var fx: float = (float(x) * sx + ox) / paso
			var x0: int = int(floor(fx))
			var tx: float = fx - float(x0)
			tx = tx * tx * (3.0 - 2.0 * tx)
			var xa: int = posmod(x0, lado)
			var xb: int = posmod(x0 + 1, lado)
			out[fila + x] = lerpf(lerpf(tabla[fa + xa], tabla[fa + xb], tx),
				lerpf(tabla[fb + xa], tabla[fb + xb], tx), ty)
	return out


# La PIEDRA: tres octavas, y la mas gorda PESA POCO a proposito. Con la reticula de 4 nodos
# mandando el resultado, cada baldosa sale con dos o tres manchas grandes de silueta muy
# reconocible; puesta cien veces en una pared, el ojo las empareja al instante y se ve la
# cuadricula por encima de lo bien dibujada que este la piedra. El grano fino no se empareja.
static func _piedra(semilla: int, ox: float, oy: float, bl: int) -> PackedFloat32Array:
	var a: PackedFloat32Array = _campo(4, semilla, ox, oy, 1.0, bl)
	var b: PackedFloat32Array = _campo(8, semilla + 77, ox, oy, 1.0, bl)
	var c: PackedFloat32Array = _campo(16, semilla + 151, ox, oy, 1.0, bl)
	var out := PackedFloat32Array()
	out.resize(LD * LD)
	for i in LD * LD:
		out[i] = a[i] * 0.30 + b[i] * 0.40 + c[i] * 0.30
	return out


# ============================================================
#  PINTAR SOBRE BYTES
# ============================================================
# Image.set_pixel cuesta una llamada al motor por pixel. Aqui se escribe directo sobre los bytes
# de la hoja y la Image se crea de una vez al final, que es lo mismo que ya hace
# SpriteLienzo.montar_frames con el atlas de los bichos.
static func _poner(d: PackedByteArray, ancho: int, x: int, y: int, c: Color) -> void:
	var o: int = (y * ancho + x) * 4
	d[o] = int(c.r * 255.0)
	d[o + 1] = int(c.g * 255.0)
	d[o + 2] = int(c.b * 255.0)
	d[o + 3] = int(c.a * 255.0)


static func _escalon(v: float, rampa: Array) -> Color:
	return rampa[clampi(int(v * float(rampa.size())), 0, rampa.size() - 1)]


# ============================================================
#  DISTANCIA AL BORDE
# ============================================================
# Cuanto de "dentro" esta un pixel, en px, segun la mascara. Es LA pieza que hace que el autotile
# de superposicion funcione: la orilla del riachuelo y el filo de la mancha de musgo salen los dos
# de aqui, y por eso una capa nueva no tiene que inventarse sus bordes.
#
# Solo cuentan los lados EXPUESTOS (bit a 1). Un lado que continua en la misma capa no es borde,
# asi que dos baldosas seguidas de agua no dibujan orilla entre ellas.
static func _dentro(x: int, y: int, mask: int) -> float:
	var d: float = 999.0
	if (mask & 1) != 0:
		d = minf(d, float(y))
	if (mask & 2) != 0:
		d = minf(d, float(LD - 1 - x))
	if (mask & 4) != 0:
		d = minf(d, float(LD - 1 - y))
	if (mask & 8) != 0:
		d = minf(d, float(x))
	return d


# ============================================================
#  PINTORES
# ============================================================

# SUELO: piedra picada, con alguna grieta y algun guijarro suelto. Se mantiene OSCURO a proposito
# -- es el fondo sobre el que tiene que destacar todo lo demas, y ademas la mazmorra se juega a
# oscuras, asi que un suelo claro se comeria el contraste del farolillo.
static func _pintar_suelo(d: PackedByteArray, W: int, o: Vector2i, rampa: Array,
		sem: int, ox: float, oy: float, bl: int) -> void:
	var base: PackedFloat32Array = _piedra(sem, ox, oy, bl)
	var grieta: PackedFloat32Array = _campo(4, sem + 311, ox, oy, 1.0, bl)
	var mota: PackedFloat32Array = _campo(16, sem + 909, ox, oy, 1.0, bl)
	for y in LD:
		for x in LD:
			var i: int = y * LD + x
			var v: float = base[i]
			# Grietas: el ruido de manchas gordas justo en su valor medio traza lineas finas.
			# FLOJAS y ESTRECHAS a proposito. Con el umbral en 0.035 y un -0.42, cada baldosa
			# salia con una grieta gruesa en forma de C, y una C es una silueta que el ojo
			# reconoce y empareja: el suelo entero se leia como un sello repetido aunque las
			# doce variantes fueran distintas. Una grieta que apenas se ve no se empareja.
			if absf(grieta[i] - 0.5) < 0.020:
				v -= 0.26
			# Guijarros: motas claras muy sueltas.
			if mota[i] > 0.93:
				v += 0.30
			_poner(d, W, o.x + x, o.y + y, _escalon(clampf(v, 0.0, 0.999), rampa))


# MURO. La camara del juego mira desde el sur y desde arriba (SpriteLienzo.CAMARA_GRADOS = 45),
# asi que los cuatro lados NO se dibujan igual:
#   SUR   -> la CARA del muro: la franja alta e iluminada que hace que la roca se lea levantada.
#   NORTE -> el filo de la coronacion: una linea oscura, porque ahi el bloque se va hacia atras.
#   ESTE / OESTE -> chaflan intermedio.
# Y todo lado expuesto lleva su linea negra de contorno, por lo mismo que la llevan los bichos
# (SpriteLienzo.contornear): sin ella la roca y el suelo se funden.
const CARA_ALTO := 13     # px de la cara sur
const CRESTA_ALTO := 3    # px del filo norte
const CHAFLAN := 3        # px de los chaflanes este/oeste

static func _pintar_muro(d: PackedByteArray, W: int, o: Vector2i, rampa: Array, mask: int,
		sem: int, ox: float, oy: float, bl: int) -> void:
	var n: bool = (mask & 1) != 0
	var e: bool = (mask & 2) != 0
	var s: bool = (mask & 4) != 0
	var w: bool = (mask & 8) != 0
	var negro := Color(0.02, 0.02, 0.03)
	var base: PackedFloat32Array = _piedra(sem, ox, oy, bl)
	var veta: PackedFloat32Array = _campo(6, sem + 41, ox, oy, 1.0, bl)
	for y in LD:
		for x in LD:
			var i: int = y * LD + x
			var v: float = base[i] * 0.55 + 0.22
			if s and y >= LD - _si(CARA_ALTO):
				var t: float = float(y - (LD - _si(CARA_ALTO))) / float(_si(CARA_ALTO))
				# se apaga hacia abajo: el pie del muro recibe menos luz que el canto de arriba
				v += 0.42 * (1.0 - t * 0.75)
				v += (veta[i] - 0.5) * 0.22
			if n and y < _si(CRESTA_ALTO):
				v -= 0.30
			if w and x < _si(CHAFLAN):
				v -= 0.16
			if e and x >= LD - _si(CHAFLAN):
				v -= 0.16
			var col: Color = _escalon(clampf(v, 0.0, 0.999), rampa)
			if (n and y == 0) or (s and y == LD - 1) or (w and x == 0) or (e and x == LD - 1):
				col = negro
			_poner(d, W, o.x + x, o.y + y, col)


# MUSGO: superposicion. NUNCA cubre la baldosa entera, ni siquiera en su corazon -- se agarra a
# manchas y deja ver la roca entre medias, que es lo que hace que parezca crecido y no una mano de
# pintura verde. La primera version tapaba casi el 100% y el muro perdia todo su relieve: se veia
# un rectangulo verde liso pegado encima de la pared.
#
# Hacia el borde se deshilacha: el umbral sube segun te acercas al filo, asi que la mancha se va
# quedando en motas sueltas en vez de cortarse en seco.
const MUSGO_ORILLA := 11.0

static func _pintar_musgo(d: PackedByteArray, W: int, o: Vector2i, rampa: Array, mask: int,
		sem: int, ox: float, oy: float, bl: int) -> void:
	var gordo: PackedFloat32Array = _campo(5, sem, ox, oy, 1.0, bl)
	var fino: PackedFloat32Array = _campo(11, sem + 55, ox, oy, 1.0, bl)
	for y in LD:
		for x in LD:
			var i: int = y * LD + x
			var borde: float = clampf(_dentro(x, y, mask) / _s(MUSGO_ORILLA), 0.0, 1.0)
			var mota: float = gordo[i] * 0.6 + fino[i] * 0.4
			# Umbral: 0.52 en el corazon de la mancha (o sea que ni ahi cubre ni la mitad), 1.05
			# en el filo (o sea nada).
			if mota < lerpf(1.05, 0.52, borde):
				_poner(d, W, o.x + x, o.y + y, Color(0, 0, 0, 0))
				continue
			var col: Color = _escalon(clampf(fino[i] * 0.55 + gordo[i] * 0.45, 0.0, 0.999), rampa)
			# El musgo es translucido: deja asomar el tono de la roca de debajo, y por eso el
			# mismo musgo se ve distinto sobre pared que sobre suelo.
			col.a = lerpf(0.45, 0.88, clampf((mota - 0.52) / 0.35, 0.0, 1.0)) * borde
			_poner(d, W, o.x + x, o.y + y, col)


# AGUA: superposicion ANIMADA. 'fase' recorre 0..1 a lo largo de los frames y desplaza el ruido,
# asi que la corriente CORRE de verdad en vez de latir en el sitio. El desplazamiento es de UNA
# baldosa entera a lo largo del ciclo: por eso el ultimo frame encaja con el primero y el bucle no
# da tirones.
#
# La orilla es lo que la conecta con lo que tenga debajo: los ultimos px se van a alfa y ademas
# llevan espuma, asi que el riachuelo desemboca en el estanque sin que exista ninguna pieza
# "riachuelo-que-toca-lago" -- por debajo se ve el agua del charco y ya esta.
#
# ------------------------------------------------------------
#  UN LAGO NO CORRE
# ------------------------------------------------------------
# La misma funcion pinta el riachuelo y el lago, y la diferencia es UNA cosa: a donde va el ruido
# con la fase.
#
#   CORRIENTE (el riachuelo) -> el ruido se DESPLAZA una baldosa entera a lo largo del ciclo. Por
#     eso el ultimo frame encaja con el primero y el agua avanza de verdad.
#   CALMA (el lago) -> el ruido da una VUELTA PEQUEÑA y vuelve a su sitio. El dibujo cabrillea sin
#     ir a ninguna parte, que es lo que hace una balsa quieta.
#
# El primer intento tenia el lago en la misma capa que el riachuelo (la junta salia gratis) y se
# veia la corriente atravesando el charco de lado a lado. Un lago en calma no es un rio lento: es
# agua que no va a ningun sitio, y eso no se consigue bajando la velocidad, hay que quitarle la
# DIRECCION.
#
# Los dos comparten tapiz, paleta y ruido base, y en la FASE 0 dibujan exactamente lo mismo. Es lo
# que deja que se toquen sin costura aunque sean dos capas: donde el riachuelo desemboca no hay un
# cambio de textura, hay la misma textura que a partir de ahi deja de avanzar.
const AGUA_ORILLA := 7.0
const CALMA_VAIVEN := 2.2     # px que se mueve el cabrilleo del lago. Mas y empieza a derivar

static func _pintar_agua(d: PackedByteArray, W: int, o: Vector2i, rampa: Array, mask: int,
		sem: int, fase: float, ox: float, oy: float, bl: int, calma: bool = false) -> void:
	# Dos capas a distinta velocidad: es lo que da sensacion de profundidad y no de textura que se
	# arrastra en bloque.
	# (07/12, el jefe: "el agua tiene un bucle que no se sincroniza: al terminar y retomar da un tiron") CADA CAPA RECORRE UN
	# NUMERO ENTERO DE VECES SU PERIODO (el ruido se repite cada bloque de baldosas: bl * LD), asi el ultimo fotograma empalma
	# con el primero: la de encima dos periodos por vuelta y la de debajo uno (antes una baldosa y 0,55: no volvian a su sitio).
	var periodo: float = float(LD * bl)
	var ax: float = ox
	var ay: float = oy - fase * periodo * 2.0
	var bx: float = ox
	var by: float = oy - fase * periodo
	if calma:
		# Vuelta pequeña que CIERRA: el -1 dentro del coseno es lo que la hace arrancar y terminar
		# en el sitio, o sea que la fase 0 del lago es identica a la del riachuelo.
		var t: float = fase * TAU
		ax = ox + sin(t) * _s(CALMA_VAIVEN)
		ay = oy + (cos(t) - 1.0) * _s(CALMA_VAIVEN)
		# La segunda capa gira al REVES. Girando las dos igual, el conjunto se traslada y vuelve a
		# leerse como una corriente que va y viene; en contrafase se cruzan y lo que se ve es el
		# reflejo cambiando, que es lo que hace una superficie quieta.
		bx = ox - sin(t) * _s(CALMA_VAIVEN) * 0.7
		by = oy + (cos(t) - 1.0) * _s(CALMA_VAIVEN) * 0.7
	var a: PackedFloat32Array = _campo(6, sem, ax, ay, 1.0, bl)
	var b: PackedFloat32Array = _campo(10, sem + 21, bx, by, 1.3, bl)
	var lisa: bool = calma and LD == LADO_DIBUJO   # (solo en el atlas de la mazmorra: el lago del PUEBLO sigue como estaba)
	if lisa:
		# (07/12, el jefe: "nuestra agua tranquila tiene un aspecto feo y una animacion que no termina de quedar") QUIETA y LISA:
		# manchas grandes y suaves en tonos cercanos; lo que se mueve lo pone la tarjeta del agua (brillos y rayitas).
		a = _campo(3, sem, ox, oy, 1.0, bl)
		b = _campo(7, sem + 21, ox, oy, 1.0, bl)
	var espuma := Color(0.78, 0.88, 0.95)
	for y in LD:
		for x in LD:
			var i: int = y * LD + x
			var borde: float = clampf(_dentro(x, y, mask) / _s(AGUA_ORILLA), 0.0, 1.0)
			var v: float = a[i] * 0.6 + b[i] * 0.4
			var col: Color = _escalon(clampf(v * 0.75 + 0.12, 0.0, 0.999), rampa)
			if lisa:
				col = _escalon(clampf(0.24 + (a[i] * 0.75 + b[i] * 0.25) * 0.38, 0.0, 0.999), rampa)
			# ESPUMA en la orilla: la cresta blanca solo donde el agua roza la tierra.
			if borde < 1.0 and v > lerpf(0.30, 0.95, borde):
				col = espuma
			col.a = borde
			_poner(d, W, o.x + x, o.y + y, col)


# HONDO: el fondo del lago. Un velo oscuro y translucido sobre el CORAZON del agua (las celdas que
# no tocan tierra por ningun lado), con el agua animada viendose por debajo.
#
# TRES numeros y los tres dicen lo mismo: QUE NO SE VEA EL BORDE DEL VELO.
#   HONDO_ORILLA es media baldosa (16 px) y no siete como la del agua. Con la orilla corta del agua
#   el velo moria en dos pixeles y dibujaba un SEGUNDO CONTORNO por dentro del lago: se veia un
#   rectangulo oscuro flotando, que es exactamente el problema que esto viene a arreglar.
#   HONDO_ALFA se queda en 0.5: por encima el agua de debajo deja de correr y el centro del lago se
#   apaga del todo, o sea que la profundidad se come la superficie viva.
#   Y el borde va ROTO por su propio ruido, porque el desvanecido de _dentro es geometrico: sin
#   romperlo, el velo termina en una elipse de compas perfectamente legible.
const HONDO_ORILLA := 16.0
const HONDO_ALFA := 0.50
const HONDO_ROTURA := 5.0     # px que el ruido mueve el borde adentro y afuera

static func _pintar_hondo(d: PackedByteArray, W: int, o: Vector2i, rampa: Array, mask: int,
		sem: int, ox: float, oy: float, bl: int) -> void:
	# Ruido GORDO (periodo 3) y lento: son manchas de fondo, no la textura de la superficie. Con un
	# periodo fino el velo se veia granulado y competia con las ondas del agua.
	var f: PackedFloat32Array = _campo(3, sem + 77, ox, oy, 1.0, bl)
	var g: PackedFloat32Array = _campo(7, sem + 149, ox, oy, 1.0, bl)
	for y in LD:
		for x in LD:
			var i: int = y * LD + x
			var dist: float = _dentro(x, y, mask) + (f[i] - 0.5) * 2.0 * _s(HONDO_ROTURA)
			var borde: float = clampf(dist / _s(HONDO_ORILLA), 0.0, 1.0)
			if borde <= 0.0:
				_poner(d, W, o.x + x, o.y + y, Color(0, 0, 0, 0))
				continue
			var col: Color = _escalon(clampf(g[i] * 0.7 + 0.15, 0.0, 0.999), rampa)
			# Al cuadrado: el velo entra MUY despacio por la orilla y solo se hace notar en el
			# corazon. Lineal dejaba ver donde empieza.
			col.a = HONDO_ALFA * borde * borde
			_poner(d, W, o.x + x, o.y + y, col)


# SUMIDERO: el agujero por donde se cuela el agua cuando no hay lago al que llevarla. Existe por
# una regla de diseño -- el agua NUNCA termina en seco -- y es la tercera salida, junto al lago y
# a meterse por otra pared. Ver dungeon_floor._trazar_agua.
static func _pintar_sumidero(d: PackedByteArray, W: int, o: Vector2i, rampa: Array,
		sem: int) -> void:
	var c: float = float(LD) * 0.5
	var tiembla: PackedFloat32Array = _campo(6, sem)
	var negro := Color(0.02, 0.03, 0.05)
	for y in LD:
		for x in LD:
			var i: int = y * LD + x
			var dx: float = (float(x) + 0.5 - c) / 11.0
			var dy: float = (float(y) + 0.5 - c) / 9.5      # elipse: el suelo se ve en escorzo
			# el borde del agujero tiembla, para que no sea un ovalo de compas
			var r: float = sqrt(dx * dx + dy * dy) + (tiembla[i] - 0.5) * 0.16
			if r > 1.12:
				_poner(d, W, o.x + x, o.y + y, Color(0, 0, 0, 0))
			elif r > 0.92:
				_poner(d, W, o.x + x, o.y + y, rampa[rampa.size() - 1])   # labio mojado
			else:
				# hacia dentro se va a negro: no se ve el fondo
				var f: float = clampf(r / 0.92, 0.0, 1.0)
				_poner(d, W, o.x + x, o.y + y, negro.lerp(rampa[0], f * f))


# COLUMNA: una estalagmita, vista con la misma camara que todo lo demas (desde el sur y desde
# arriba, ver _pintar_muro). Se dibuja sobre transparente porque va encima del suelo.
#
# La forma es un cono con la base ancha y la punta arriba, deformado por el ruido para que no sean
# tres conos identicos, y con la MISMA gramatica de luz que el muro: la cara sur iluminada, el
# canto de arriba oscuro y la linea negra de contorno. Es lo que hace que se lea como la misma
# piedra que las paredes y no como un objeto pegado.
static func _pintar_columna(d: PackedByteArray, W: int, o: Vector2i, rampa: Array,
		sem: int, ox: float, oy: float, bl: int) -> void:
	var forma: PackedFloat32Array = _campo(5, sem + 613, ox, oy, 1.0, bl)
	var grano: PackedFloat32Array = _piedra(sem + 71, ox, oy, bl)
	var negro := Color(0.02, 0.02, 0.03)
	var cx: float = float(LD) * 0.5
	# Alto y anchura de ESTA columna, sacados del ruido de su sitio en el tapiz: asi cada una es
	# distinta pero siempre la misma en el mismo sitio (determinista, requisito de multijugador).
	var alto: float = lerpf(20.0, 28.0, forma[0])
	var ancho_pie: float = lerpf(11.0, 15.0, forma[LD * LD - 1])
	var base_y: float = float(LD) - 3.0
	for y in LD:
		for x in LD:
			var i: int = y * LD + x
			var fy: float = float(y) + 0.5
			var t: float = clampf((base_y - fy) / alto, 0.0, 1.0)   # 0 al pie, 1 en la punta
			if fy > base_y or t >= 1.0:
				_poner(d, W, o.x + x, o.y + y, Color(0, 0, 0, 0))
				continue
			# El perfil se estrecha hacia arriba, con el borde mordido por el ruido.
			var medio: float = ancho_pie * 0.5 * (1.0 - t * t * 0.78) \
				+ (forma[i] - 0.5) * 2.6 * (1.0 - t * 0.5)
			var dx: float = absf(float(x) + 0.5 - cx)
			if dx > medio:
				_poner(d, W, o.x + x, o.y + y, Color(0, 0, 0, 0))
				continue
			# Luz: mas clara abajo (la cara que mira al sur) y hacia el lado izquierdo, apagandose
			# hacia la punta. El grano de piedra rompe la banda lisa.
			#
			# Va CLARA, en la mitad alta de la rampa. Con la piedra en tonos medios se leia como una
			# sombra en el suelo: y con esto se choca, asi que hay que verla venir -- sobre todo aqui
			# abajo, donde el suelo ya es oscuro y se juega con el farolillo.
			var v: float = 0.46 + 0.44 * (1.0 - t) + (grano[i] - 0.5) * 0.28
			v -= (dx / maxf(1.0, medio)) * 0.20
			var col: Color = _escalon(clampf(v, 0.0, 0.999), rampa)
			# Contorno: el borde del perfil y el pie. Sin el, la columna se funde con el suelo.
			if dx > medio - 1.0 or fy > base_y - 1.0:
				col = negro
			_poner(d, W, o.x + x, o.y + y, col)


# FLOR LUMINISCENTE: cuatro o cinco motas brillantes sobre el musgo, con un halo corto alrededor.
# Es lo unico del piso que da luz sin ser tuyo, asi que tiene que leerse como algo VIVO y pequeño y
# no como una baldosa iluminada: por eso son motas sueltas con su nucleo casi blanco, y no una
# mancha. El resplandor de verdad -- el que deja ver lo que hay al lado -- lo pone la niebla, no
# este dibujo (ver Vision.poner_flores).
static func _pintar_flor(d: PackedByteArray, W: int, o: Vector2i, rampa: Array,
		sem: int, ox: float, oy: float, bl: int) -> void:
	var donde: PackedFloat32Array = _campo(9, sem + 1907, ox, oy, 1.0, bl)
	var nucleo: Color = rampa[rampa.size() - 1]
	var borde: Color = rampa[maxi(0, rampa.size() - 3)]
	for y in LD:
		for x in LD:
			var i: int = y * LD + x
			var v: float = donde[i]
			if v > 0.93:
				_poner(d, W, o.x + x, o.y + y, nucleo)          # el corazon de la flor
			elif v > 0.86:
				var c: Color = borde
				c.a = 0.75
				_poner(d, W, o.x + x, o.y + y, c)               # sus petalos
			elif v > 0.80:
				var h: Color = borde
				h.a = 0.28
				_poner(d, W, o.x + x, o.y + y, h)               # el resplandor pegado a ella
			else:
				_poner(d, W, o.x + x, o.y + y, Color(0, 0, 0, 0))


# ============================================================
#  LOS PINTORES DE LA SALA DEL JEFE
#  Los cuatro pintan en GRIS (la rampa de la piedra del tramo) y dejan que el tinte de la capa les
#  ponga el color. Ver el bloque de CAPAS.
# ============================================================
const LOSA_JUNTA := 0.06      # ancho de la junta, en fraccion de baldosa
const LOSA_LADO := 16.0       # px de lado de una losa (dos por baldosa)

# EL SUELO TRABAJADO. Losas cuadradas con junta hundida, cada una con su tono (no todas las piedras
# de un enlosado son la misma) y algun desconchon. Semi-transparente a proposito: por las juntas y
# por los desconchones sigue asomando el suelo del piso, y por eso se lee como un suelo PUESTO
# encima de la mazmorra en vez de como otra mazmorra.
static func _pintar_losa(d: PackedByteArray, W: int, o: Vector2i, rampa: Array,
		sem: int, ox: float, oy: float, bl: int) -> void:
	# Tono por losa: un ruido MUY grueso, para que cambie de losa en losa y no dentro de una.
	var tono: PackedFloat32Array = _campo(4, sem + 311, ox, oy, 1.0, bl)
	var roto: PackedFloat32Array = _campo(13, sem + 733, ox, oy, 1.0, bl)
	for y in LD:
		for x in LD:
			var i: int = y * LD + x
			# Donde cae dentro de SU losa (0..1). Se hace sobre la posicion en el TAPIZ, no en la
			# baldosa, o la reticula se reiniciaria en cada celda y la junta saldria doble.
			var u: float = fposmod(float(x) + ox, _s(LOSA_LADO)) / _s(LOSA_LADO)
			var v: float = fposmod(float(y) + oy, _s(LOSA_LADO)) / _s(LOSA_LADO)
			var junta: bool = u < LOSA_JUNTA or v < LOSA_JUNTA \
				or u > 1.0 - LOSA_JUNTA or v > 1.0 - LOSA_JUNTA
			if roto[i] > 0.88:
				# Desconchon: aqui la losa falta y se ve el suelo de siempre.
				_poner(d, W, o.x + x, o.y + y, Color(0, 0, 0, 0))
				continue
			# Del tercio BAJO de la rampa de la piedra: la losa es del mismo material que la pared,
			# pero es SUELO -- con el recorrido entero salia mas clara que los muros y la sala parecia
			# iluminada, que es justo lo que no puede parecer una sala a oscuras.
			var t: float = clampf(tono[i] * 0.34 + 0.04, 0.0, 0.999)
			var col: Color = _escalon(t, rampa)
			if junta:
				# La junta va HUNDIDA (mas oscura) y bastante opaca: es la linea que dibuja la
				# cuadricula, y es de lo unico que se entera el ojo desde lejos.
				col = _escalon(clampf(t * 0.35, 0.0, 0.999), rampa)
				col.a = 0.85
			else:
				col.a = 0.72
			_poner(d, W, o.x + x, o.y + y, col)


# LA MANCHA (limo). Misma familia que el musgo -- mancha organica que se deshilacha hacia el borde
# de la zona -- pero MAS CUBRIENTE y con brillos: el musgo es seco y esto esta mojado. Los brillos
# son lo que la separa de una simple mancha de color: sin ellos parecia pintura.
const LIMO_ORILLA := 9.0

static func _pintar_limo(d: PackedByteArray, W: int, o: Vector2i, rampa: Array, mask: int,
		sem: int, ox: float, oy: float, bl: int) -> void:
	var gordo: PackedFloat32Array = _campo(4, sem + 91, ox, oy, 1.0, bl)
	var fino: PackedFloat32Array = _campo(9, sem + 137, ox, oy, 1.0, bl)
	var claro: Color = rampa[rampa.size() - 1]
	for y in LD:
		for x in LD:
			var i: int = y * LD + x
			var borde: float = clampf(_dentro(x, y, mask) / _s(LIMO_ORILLA), 0.0, 1.0)
			var mota: float = gordo[i] * 0.65 + fino[i] * 0.35
			# En el corazon del charco cubre bastante (0.32) pero NUNCA del todo: por los huecos se
			# ve la piedra, y eso es lo que separa "baba derramada" de "el suelo es azul".
			if mota < lerpf(1.05, 0.32, borde):
				_poner(d, W, o.x + x, o.y + y, Color(0, 0, 0, 0))
				continue
			var v: float = clampf(gordo[i] * 0.5 + fino[i] * 0.5, 0.0, 0.999)
			var col: Color = _escalon(v, rampa)
			# El BRILLO: unos pocos puntos donde la baba refleja. Van al tope de la rampa para que el
			# tinte del jefe los deje casi blancos, que es lo que se lee como mojado.
			if fino[i] > 0.90:
				col = claro
			col.a = lerpf(0.40, 0.80, clampf((mota - 0.32) / 0.45, 0.0, 1.0)) * borde
			_poner(d, W, o.x + x, o.y + y, col)


# LA COSTRA del muro. Sube desde ABAJO: es lo que la distingue del musgo (que se agarra en manchas
# por toda la pared). Las lenguetas tienen alturas distintas segun un ruido, asi que el borde de
# arriba es irregular y no una linea de nivel.
const COSTRA_ALTO := 20.0     # px que puede subir la lengueta mas alta

static func _pintar_costra(d: PackedByteArray, W: int, o: Vector2i, rampa: Array,
		sem: int, ox: float, oy: float, bl: int) -> void:
	var alto: PackedFloat32Array = _campo(6, sem + 401, ox, oy, 1.0, bl)
	var grano: PackedFloat32Array = _campo(12, sem + 419, ox, oy, 1.0, bl)
	for x in LD:
		# La altura de ESTA columna: se lee el ruido en la fila de abajo para que la lengueta sea
		# vertical y no una mancha (si se leyera por pixel, saldria musgo otra vez).
		var h: float = _s(COSTRA_ALTO) * clampf(alto[(LD - 1) * LD + x] * 1.15, 0.0, 1.0)
		for y in LD:
			var i: int = y * LD + x
			var desde_abajo: float = float(LD - 1 - y)
			if desde_abajo > h:
				_poner(d, W, o.x + x, o.y + y, Color(0, 0, 0, 0))
				continue
			var t: float = clampf(desde_abajo / maxf(h, 1.0), 0.0, 1.0)   # 0 = pegado al suelo
			# Se va deshaciendo hacia arriba, y el grano le come motas por el camino.
			if grano[i] < lerpf(0.05, 0.55, t):
				_poner(d, W, o.x + x, o.y + y, Color(0, 0, 0, 0))
				continue
			var col: Color = _escalon(clampf(grano[i] * 0.6 + (1.0 - t) * 0.4, 0.0, 0.999), rampa)
			col.a = lerpf(0.90, 0.30, t)
			_poner(d, W, o.x + x, o.y + y, col)


# EL BROTE que alumbra. Es la flor de la cueva con otro nombre y un nucleo mas gordo: lo que tiene
# que hacer es CANTAR en la oscuridad, porque es la unica luz de la sala (ver Niebla.poner_brotes).
static func _pintar_brote(d: PackedByteArray, W: int, o: Vector2i, rampa: Array,
		sem: int, ox: float, oy: float, bl: int) -> void:
	var donde: PackedFloat32Array = _campo(7, sem + 2311, ox, oy, 1.0, bl)
	var nucleo: Color = rampa[rampa.size() - 1]
	var borde: Color = rampa[maxi(0, rampa.size() - 2)]
	for y in LD:
		for x in LD:
			var i: int = y * LD + x
			var v: float = donde[i]
			if v > 0.90:
				_poner(d, W, o.x + x, o.y + y, nucleo)
			elif v > 0.82:
				var c: Color = borde
				c.a = 0.80
				_poner(d, W, o.x + x, o.y + y, c)
			elif v > 0.74:
				var h: Color = borde
				h.a = 0.30
				_poner(d, W, o.x + x, o.y + y, h)
			else:
				_poner(d, W, o.x + x, o.y + y, Color(0, 0, 0, 0))


# ============================================================
#  LOS PINTORES DE LA CUEVA
# ============================================================
# La mazmorra de arriba esta PICADA por alguien: sus paredes son bloques con la cara plana, el filo
# recto y la coronacion marcada. Una cueva no la ha tallado nadie, y esa es toda la diferencia:
#
#   1) EL BORDE ONDULA. En vez de acabar en el canto de la celda, la roca entra y sale unos pixeles
#      segun un ruido continuo. Es lo que mas se nota de lejos, y es lo que hacia que la primera
#      version -- misma forma, otro color -- se leyera como "la misma pared peor iluminada".
#      Como la roca deja de llenar su celda, hace falta suelo pintado debajo: lo pone
#      DungeonFloor._TGeometria._construir_geometria en los tramos de cueva.
#   2) ESTRATOS. Bandas horizontales onduladas de tono distinto, como la roca sedimentaria. La
#      piedra picada no las tiene (se las lleva el cincel) y son lo que dice "esto es natural".
#   3) NADA DE CRESTA NI CHAFLANES. Esos tres detalles son de canteria.

# Cuanto muerde el borde hacia dentro, en px, y el tamaño de sus ondas.
const CUEVA_MORDIDA := 5.0
const CUEVA_ONDA := 5

# 'mezcla' 0..1 = cuanto de este estilo se aplica. Un escalon intermedio de la transicion muerde el
# borde a medias y marca menos los estratos, asi que la pared se va volviendo cueva en vez de
# cambiar de golpe (ver clave_mezcla).
static func _pintar_muro_cueva(d: PackedByteArray, W: int, o: Vector2i, rampa: Array, mask: int,
		sem: int, ox: float, oy: float, bl: int, mezcla: float = 1.0) -> void:
	var base: PackedFloat32Array = _piedra(sem, ox, oy, bl)
	var onda: PackedFloat32Array = _campo(CUEVA_ONDA, sem + 137, ox, oy, 1.0, bl)
	var estrato: PackedFloat32Array = _campo(3, sem + 421, ox, oy * 0.35, 1.0, bl)
	var negro := Color(0.02, 0.02, 0.03)
	for y in LD:
		for x in LD:
			var i: int = y * LD + x
			# Hasta donde llega la roca por este lado: el borde entra y sale con el ruido.
			var borde: float = (onda[i] - 0.35) * _s(CUEVA_MORDIDA) * mezcla
			var dentro: float = _dentro(x, y, mask)
			if dentro < borde:
				_poner(d, W, o.x + x, o.y + y, Color(0, 0, 0, 0))   # aqui ya es suelo
				continue
			# EL VOLUMEN. Se ilumina la cara SUR -- la que mira al jugador -- y se apaga el filo
			# NORTE, igual que en la piedra picada y por el mismo motivo: la camara mira desde el
			# sur y desde arriba. Sin esto la pared queda plana y, con el borde ondulado, se lee
			# antes como una mancha de agua que como roca levantada (probado y visto).
			#
			# Lo que cambia respecto a la canteria es que aqui la franja NO es recta: se mide desde
			# el borde ondulado, asi que la banda de luz sube y baja con el.
			var d_sur: float = float(LD - 1 - y) if (mask & 4) != 0 else 999.0
			var d_norte: float = float(y) if (mask & 1) != 0 else 999.0
			var luz: float = clampf(1.0 - (d_sur - borde) / 14.0, 0.0, 1.0)
			var v: float = base[i] * 0.5 + 0.16 + luz * 0.52
			if d_norte < borde + 4.0:
				v -= 0.30
			# Estratos: bandas anchas y onduladas, muy suaves para que no rayen la pared.
			v += (estrato[i] - 0.5) * 0.26 * mezcla
			var col: Color = _escalon(clampf(v, 0.0, 0.999), rampa)
			# El contorno: la primera fila de roca, sea donde sea que haya caido el borde ondulado.
			if dentro < borde + 1.0:
				col = negro
			_poner(d, W, o.x + x, o.y + y, col)


# SUELO de cueva: roca lisa mojada, no piedra picada. Sin grietas rectas ni guijarros sueltos --
# eso es un suelo trabajado. Aqui hay manchas HUMEDAS: charcos finos mas oscuros y brillantes, que
# es lo que cuenta que del techo gotea.
static func _pintar_suelo_cueva(d: PackedByteArray, W: int, o: Vector2i, rampa: Array,
		sem: int, ox: float, oy: float, bl: int, mezcla: float = 1.0) -> void:
	var base: PackedFloat32Array = _piedra(sem, ox, oy, bl)
	var humedad: PackedFloat32Array = _campo(4, sem + 733, ox, oy, 1.0, bl)
	var brillo: PackedFloat32Array = _campo(11, sem + 155, ox, oy, 1.0, bl)
	# Las grietas de la piedra picada, para los escalones intermedios. Se saca AQUI y no dentro del
	# bucle: ahi serian mil campos de ruido por baldosa.
	var grieta: PackedFloat32Array = _campo(4, sem + 311, ox, oy, 1.0, bl)
	for y in LD:
		for x in LD:
			var i: int = y * LD + x
			var v: float = base[i] * 0.8 + 0.10
			# Las manchas de humedad OSCURECEN (el agua fina apaga la piedra)...
			var mojado: float = clampf((humedad[i] - 0.52) * 3.2, 0.0, 1.0) * mezcla
			v -= mojado * 0.22
			# En los escalones intermedios quedan restos de la piedra picada de arriba: sus grietas
			# se van borrando segun avanza la mezcla, en vez de desaparecer de una celda a otra.
			if absf(grieta[i] - 0.5) < 0.020 * (1.0 - mezcla):
				v -= 0.26
			# ...y justo en ellas aparece algun reflejo puntual, que es lo que las lee como agua y
			# no como una sombra.
			if mojado > 0.55 and brillo[i] > 0.90:
				v += 0.60
			_poner(d, W, o.x + x, o.y + y, _escalon(clampf(v, 0.0, 0.999), rampa))


# 'ox/oy' es DONDE CAE esta baldosa dentro del tapiz (en px) y 'bl' el tamaño del tapiz. Con eso,
# cada trozo mira su ventana del mismo dibujo continuo y las juntas desaparecen.
static func _pintar(d: PackedByteArray, W: int, capa: String, o: Vector2i, rampa: Array,
		mask: int, sem: int, fase: float, ox: float, oy: float, bl: int,
		estilo: String = "picada", mezcla: float = 1.0) -> void:
	match capa:
		"suelo":
			if estilo == "cueva":
				_pintar_suelo_cueva(d, W, o, rampa, sem, ox, oy, bl, mezcla)
			else:
				_pintar_suelo(d, W, o, rampa, sem, ox, oy, bl)
		"muro":
			if estilo == "cueva":
				_pintar_muro_cueva(d, W, o, rampa, mask, sem, ox, oy, bl, mezcla)
			else:
				_pintar_muro(d, W, o, rampa, mask, sem, ox, oy, bl)
		"musgo":
			_pintar_musgo(d, W, o, rampa, mask, sem, ox, oy, bl)
		"agua":
			_pintar_agua(d, W, o, rampa, mask, sem, fase, ox, oy, bl)
		"lago":
			_pintar_agua(d, W, o, rampa, mask, sem, fase, ox, oy, bl, true)
		"hondo":
			_pintar_hondo(d, W, o, rampa, mask, sem, ox, oy, bl)
		"sumidero":
			_pintar_sumidero(d, W, o, rampa, sem)
		"columna":
			_pintar_columna(d, W, o, rampa, sem, ox, oy, bl)
		"flor":
			_pintar_flor(d, W, o, rampa, sem, ox, oy, bl)
		"losa":
			_pintar_losa(d, W, o, rampa, sem, ox, oy, bl)
		"limo":
			_pintar_limo(d, W, o, rampa, mask, sem, ox, oy, bl)
		"costra":
			_pintar_costra(d, W, o, rampa, sem, ox, oy, bl)
		"brote":
			_pintar_brote(d, W, o, rampa, sem, ox, oy, bl)


# ============================================================
#  EL ATLAS
# ============================================================
static func generar(tramo: String) -> Image:
	LD = LADO_DIBUJO
	var img: Image = _generar(tramo)
	LD = LADO
	return img


static func _generar(tramo: String) -> Image:
	var plano: Dictionary = _plano()
	var ancho: int = COLS * LD
	var alto: int = int(plano["filas"]) * LD
	var datos := PackedByteArray()
	datos.resize(ancho * alto * 4)     # resize deja a cero = transparente, que es lo que toca
	var base: int = hash(tramo)
	for capa in CAPAS_ORDEN:
		var f: int = frames_de(capa)
		var v: int = variantes_de(capa)
		var rampa: Array = _rampa(tramo, capa)
		var sem: int = base + hash(capa)
		var bl: int = bloque_de(capa)
		for i in _cuantas(capa):
			var c: Vector2i = celda_de(capa, i)
			# Las variantes de una misma mascara comparten SEMILLA y solo cambian de VENTANA: son
			# trozos del mismo tapiz, no dibujos distintos. (Antes cada variante llevaba su propia
			# semilla, que es justo lo que hacia que no casaran entre ellas.)
			var trozo: int = i % v
			var ox: float = float(trozo % bl) * float(LD)
			var oy: float = float(trozo / bl) * float(LD)
			for k in f:
				_pintar(datos, ancho, capa, Vector2i((c.x + k) * LD, c.y * LD), rampa,
					int(i / v), sem, float(k) / float(f), ox, oy, bl,
					estilo_de(tramo), mezcla_de(tramo))
	var img := Image.create_from_data(ancho, alto, false, Image.FORMAT_RGBA8, datos)
	# (07/12) Dibujado a LD (16) por celda: se amplia a LADO (32) sin mezclar, cada pixel del dibujo = 2x2 del mundo.
	img.resize(ancho * LADO / LD, alto * LADO / LD, Image.INTERPOLATE_NEAREST)
	return img



# ============================================================
#  HORNEADO
# ============================================================
# TODAS las claves que hay que hornear: los tramos y, en cada corte, sus escalones de mezcla. Si un
# atlas de mezcla no esta horneado se dibuja al vuelo, y eso son varios atlas de golpe justo al
# entrar en el piso del corte: un tiron al bajar la escalera.
static func claves_a_hornear() -> PackedStringArray:
	var out := PackedStringArray()
	for t in TRAMOS:
		out.append(String(t["clave"]))
	for i in range(1, TRAMOS.size()):
		var a: String = String(TRAMOS[i - 1]["clave"])
		var b: String = String(TRAMOS[i]["clave"])
		for k in range(1, MEZCLA_PASOS + 1):
			out.append(clave_mezcla(a, b, k))
	return out


static func hornear(tramo: String) -> int:
	DirAccess.make_dir_recursive_absolute(CARPETA)
	# El "~" de las mezclas no vale en un nombre de fichero de Godot (se lo come el importador).
	var png: String = CARPETA + "terreno_" + tramo.replace("~", "_") + ".png"
	if generar(tramo).save_png(ProjectSettings.globalize_path(png)) != OK:
		return 0
	var f := FileAccess.open(png, FileAccess.READ)
	var n: int = f.get_length() if f != null else 0
	if f != null:
		f.close()
	return n


# La textura del tramo: del disco si esta horneada, y si no dibujada al vuelo. Cacheada por tramo
# porque la piden todos los pisos del tramo y el TileSet se rehace en cada regenerar().
static var _cache: Dictionary = {}

static func atlas_de(tramo: String) -> Texture2D:
	if _cache.has(tramo):
		return _cache[tramo]
	var tex: Texture2D = null
	# El MISMO nombre de fichero que usa hornear(), con el "~" traducido. Cuando no coincidian, el
	# horneado se escribia pero no lo encontraba nadie: los cuatro atlas de la transicion se
	# dibujaban al vuelo al entrar en el piso 7 y eso eran 3 segundos clavados al bajar la escalera.
	var png: String = CARPETA + "terreno_" + tramo.replace("~", "_") + ".png"
	if ResourceLoader.exists(png):
		tex = load(png) as Texture2D
	if tex == null:
		tex = ImageTexture.create_from_image(generar(tramo))
	_cache[tramo] = tex
	return tex


# ============================================================
#  EL TileSet
# ============================================================
# Se construye en codigo y no como .tres a proposito, por lo mismo que los sprites de los bichos:
# el atlas puede venir de un PNG horneado o de una textura recien creada en memoria, y un .tres
# que apunte a una textura de runtime obliga a reimportar a media herramienta.
#
# Es UNO para todas las capas (fuente 0). Asi el suelo, el muro, el musgo y el agua comparten
# TileSet y lo unico que cambia entre TileMapLayers es QUE celdas pintan.
const VELOCIDAD_ANIM := 6.0    # frames por segundo de las capas animadas
# ...salvo el LAGO, que va a la cuarta parte. No basta con quitarle la direccion a la corriente:
# aunque el cabrilleo no vaya a ninguna parte, a seis frames por segundo se lee como agitacion, y
# una balsa quieta se mueve DESPACIO. Es la segunda mitad de "esto es un lago y no un rio", y va
# aparte porque a la corriente del riachuelo esta velocidad le sienta bien.
const VELOCIDAD_ANIM_LAGO := 1.5

# (07/12) el agua, a 16 fotogramas por segundo: un pixel gordo cada vez, la misma velocidad que antes con 4 a 6 pero sin saltos
const VELOCIDAD_ANIM_AGUA := 16.0   # 32 fotogramas: 2 s por vuelta

static func velocidad_de(capa: String) -> float:
	if capa == "agua":
		return VELOCIDAD_ANIM_AGUA
	return VELOCIDAD_ANIM_LAGO if capa == "lago" else VELOCIDAD_ANIM

static func tileset_de(tramo: String) -> TileSet:
	return tileset_de_tramos(PackedStringArray([tramo]))


# EL MISMO TileSet, pero con UNA FUENTE POR TRAMO. Es lo que permite que dos estilos convivan en el
# mismo piso (la transicion del piso 7, ver Transicion): cada celda se pinta con la fuente del tramo
# que le toque y todo lo demas -- las capas, las mascaras, la colision -- sigue exactamente igual.
#
# Sale casi gratis porque el REPARTO DEL ATLAS es identico en todos los tramos (lo decide _plano(),
# que no sabe de tramos): la misma coordenada de baldosa vale para los dos, y lo unico que cambia es
# de que textura se lee. Por eso NO puede haber un CAPAS distinto por tramo.
static func tileset_de_tramos(tramos: PackedStringArray) -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(LADO, LADO)
	for id in tramos.size():
		var src := TileSetAtlasSource.new()
		src.texture = atlas_de(tramos[id])
		src.texture_region_size = Vector2i(LADO, LADO)
		for capa in CAPAS_ORDEN:
			var f: int = frames_de(capa)
			for i in _cuantas(capa):
				var c: Vector2i = celda_de(capa, i)
				src.create_tile(c)
				if f <= 1:
					continue
				# Los frames van SEGUIDOS a la derecha de la celda de la baldosa. 'columns' a 0 =
				# todos en la misma fila, que es justo como los reparte _plano().
				src.set_tile_animation_columns(c, 0)
				src.set_tile_animation_frames_count(c, f)
				for k in f:
					src.set_tile_animation_frame_duration(c, k, 1.0 / velocidad_de(capa))
		ts.add_source(src, id)
		# (07/12, el jefe: "que la corriente vaya frenando segun se acerca al lago") el AGUA otra vez, mas despacio: una fuente
		# por escalon de freno (id + FRENO_FUENTE * k), con la misma textura y la animacion alargada FRENO[k] veces.
		for k in range(1, FRENO.size()):
			var lenta := TileSetAtlasSource.new()
			lenta.texture = src.texture
			lenta.texture_region_size = Vector2i(LADO, LADO)
			var f: int = frames_de("agua")
			for i in _cuantas("agua"):
				var c: Vector2i = celda_de("agua", i)
				lenta.create_tile(c)
				if f <= 1:
					continue
				lenta.set_tile_animation_columns(c, 0)
				lenta.set_tile_animation_frames_count(c, f)
				for kk in f:
					lenta.set_tile_animation_frame_duration(c, kk, FRENO[k] / velocidad_de("agua"))
			ts.add_source(lenta, id + FRENO_FUENTE * k)
	return ts


const FRENO := [1.0, 1.35, 1.8, 2.6, 4.0]   # lo que se alarga la animacion del agua en cada escalon de freno
const FRENO_FUENTE := 16                    # (la fuente del agua frenada k: la del tramo + 16 * k)


# ============================================================
#  CORTES DE TRAMO
# ============================================================
# Un piso es DE CORTE si es el primero de su tramo (y no del primer tramo de todos): ahi el estilo
# cambia, y en vez de cambiar de golpe al cruzar la escalera, la entrada mantiene el estilo del piso
# anterior y se transforma unas celdas mas adelante.
#
# Se DEDUCE de TRAMOS en vez de escribirse en una lista aparte: asi, el dia que se añada el tramo
# del piso 13, su corte funciona sin tocar una linea mas.
static func hay_corte(piso: int) -> bool:
	for i in range(1, TRAMOS.size()):
		if piso == int(TRAMOS[i]["desde"]):
			return true
	return false


# Los tramos presentes en este piso, en orden: el indice de cada uno ES su id de fuente en el
# TileSet (0 = el de siempre; en un piso de corte, 0 = el viejo y 1 = el nuevo).
static func tramos_de(piso: int) -> PackedStringArray:
	if not hay_corte(piso):
		return PackedStringArray([tramo_de(piso)])
	var viejo: String = tramo_de(piso - 1)
	var nuevo: String = tramo_de(piso)
	# El viejo, los escalones intermedios y el nuevo. El indice de cada uno ES su id de fuente en el
	# TileSet, asi que Transicion solo tiene que decir "esta celda va en el escalon N".
	var out := PackedStringArray([viejo])
	for i in range(1, MEZCLA_PASOS + 1):
		out.append(clave_mezcla(viejo, nuevo, i))
	out.append(nuevo)
	return out


# ============================================================
#  MASCARA DE UNA CELDA
# ============================================================
# 1 norte, 2 este, 4 sur, 8 oeste. Bit a 1 = por ese lado NO soy yo mismo, o sea que ahi hay
# borde. 'soy' contesta si la celda vecina es de la misma capa.
#
# Esta aqui y no en cada sitio que pinta porque los cuatro bits tienen que valer lo mismo para
# todos: el muro, el musgo y el agua leen la misma mascara y por eso comparten los 16 dibujos.
static func mascara(celda: Vector2i, soy: Callable) -> int:
	var m: int = 0
	if not bool(soy.call(celda + Vector2i(0, -1))):
		m |= 1
	if not bool(soy.call(celda + Vector2i(1, 0))):
		m |= 2
	if not bool(soy.call(celda + Vector2i(0, 1))):
		m |= 4
	if not bool(soy.call(celda + Vector2i(-1, 0))):
		m |= 8
	return m
