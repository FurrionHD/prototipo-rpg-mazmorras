# ============================================================
#  muneco_jugador.gd  (class_name MunecoJugador)
#  EL CUERPO VISIBLE del personaje: apila las capas, las mantiene en el mismo fotograma y las
#  ordena en profundidad. Es lo que sustituye al ColorRect de 32x32 de toda la vida.
#
#  Lo usan los CUATRO sitios donde hay un personaje -- el que llevas (player.gd), los compañeros
#  (companion.gd), el otro humano en multijugador (remote_player.gd) y la figura de la pantalla de
#  combate --, y ese es medio motivo de que exista: cuatro copias de "monta el sprite, ponle el
#  color, elige la animacion" acaban divergiendo, y aqui divergir significa que cada pantalla te
#  enseña a la misma persona con otra ropa.
#
#  TRES COSAS QUE HACE Y QUE NO SON OBVIAS:
#
#  1. LLEVA EL RELOJ EL, Y NO CADA CAPA. Lo natural seria llamar a play() en los nueve
#     AnimatedSprite2D y dejar que cada uno corra; el problema es que cada uno arranca su reloj
#     cuando le toca y con el tiempo se separan -- el peto va un fotograma por detras del cuerpo y
#     la coraza flota medio pixel por encima del torso. Aqui hay UN contador y se escribe 'frame' en
#     todos a la vez, asi que no se pueden desincronizar aunque se quiera. De propina, la pantalla
#     de combate puede clavar una pose concreta cuando la necesita.
#
#  2. LA PROFUNDIDAD SE CALCULA, NO SE TABULA. Cada capa cuelga de un punto del cuerpo (el casco de
#     la cabeza, el escudo de la mano izquierda); se le pregunta a PoseJugador donde cae ese punto
#     en ESTE fotograma y se ordena por ahi. De eso salen solos, sin un solo caso especial, los dos
#     comportamientos que se pidieron: mirando al sur se te ve el icono de la cara y mirando al
#     norte lo tapa la nuca del casco; mirando al este el escudo se va detras del cuerpo.
#
#  3. EL COLOR ENTRA MULTIPLICANDO. Las capas se hornean en gris y se tiñen aqui (ver
#     capa_jugador.gdshader). Por eso el mismo peto vale para cualquier material y cualquier rareza.
# ============================================================

extends Node2D
class_name MunecoJugador

const SHADER: Shader = preload("res://shaders/capa_jugador.gdshader")
const SHADER_CARA: Shader = preload("res://shaders/cara_jugador.gdshader")
# El de las piezas de EQUIPO: sustituye tono por tono en vez de multiplicar, para que el color pueda
# cambiar con el tier y la mejora sin aplanar la pieza a un solo matiz (ver _material).
const SHADER_PALETA: Shader = preload("res://shaders/paleta_equipo.gdshader")

# QUE PARTE DE LA CABEZA OCUPA TU IMAGEN, en fraccion de su diametro. Por debajo de 1 a proposito:
# el anillo de piel que queda alrededor es lo que hace que la cara se lea DENTRO de la cabeza y no
# encima de ella. A 1.0 la cara tapa la cabeza entera y desde arriba el personaje pierde la
# coronilla, que es lo unico que se le ve al andar por el mapa.
# CUANTO DE LA CABEZA OCUPA TU FOTO, en fraccion de su radio menor. Sube a casi la cabeza entera
# desde que la foto va DEBAJO del pelo: lo que se ve es el hueco de piel que deja el peinado, asi que
# la foto tiene que llegar hasta el borde de la cabeza. Un pelin por debajo de 1 para que el contorno
# oscuro de la cabeza no se lo coma la foto.
const CARA_DE_LA_CABEZA := 0.98
# Y CUANTO BAJA, en fraccion del radio de la cabeza. La piel que deja libre el pelo es la franja de
# ABAJO, asi que una foto centrada en la cabeza deja sus ojos justo donde empieza el flequillo. Es el
# mismo criterio con el que se colocan los ojos dibujados (CaraSprites.SITIOS).
const CARA_BAJA := 0.22

# EN QUE DIRECCIONES SE TE VE LA CARA. El indice es el de SpriteLienzo.dir8 (0=S 1=SE 2=E 3=NE 4=N
# 5=NW 6=W 7=SW) y el valor es CUANTO SE ADELANTA la imagen sobre la cabeza, en fraccion de su radio.
#
# De espaldas (NE, N, NW) NO SE DIBUJA: es la nuca. Eso podria salir de PoseJugador._TProyeccion.profundidad como
# sale el orden de las demas capas, y no sale de ahi por un motivo -- la cabeza esta practicamente en
# el eje del cuerpo (x = 0), asi que su profundidad es casi cero en las ocho direcciones y el signo
# lo decidiria el redondeo. Un cero mal redondeado aqui significa que se te ve la cara por detras.
#
# EL NUMERO NO LLEVA SIGNO Y NO LE HACE FALTA: es un desplazamiento HACIA DELANTE en el sistema del
# cuerpo (+Y), y de convertir "delante" en "a la derecha o a la izquierda de la pantalla" ya se
# encarga el giro de la direccion, igual que con cualquier otra pieza. Escribirlo con signo era
# apuntar dos veces la misma informacion, y la segunda no se usaba.
#
# De frente va a cero y de perfil se adelanta media cabeza: centrada, la cara de perfil se leeria
# como alguien mirando a camara con el cuerpo de lado -- la postura del muñeco de escaparate.
# LOS NUMEROS BAJARON AL ENTRAR EL PELO. Iban a 0,30 y 0,52 y con la cabeza pelada colaban; con pelo
# no, porque el pelo dice DONDE ESTA la cabeza -- y ahi se veia que la cara adelantada se salia del
# craneo por el costado, como una pegatina despegada. Adelantada la mitad sigue leyendose "de lado" y
# ya no se sale.
const CARA_DIRS := {0: 0.0, 1: 0.10, 2: 0.20, 6: 0.20, 7: 0.10}

var _capas: Array = []          # [{clave, ranura, ancla, tinte, nodo: AnimatedSprite2D}]
# Indices de las capas del ARMA EN MANO (arma_*_mano_der / _izq). Se les recalcula el z POR
# FOTOGRAMA durante los golpes (ver _reordenar_arma_mano): un tajo es justo la pose en la que la
# mano cruza de detras del cuerpo a delante, y _ordenar -- que congela el z en el frame 0 -- dejaba
# el arma detras toda la animacion. Las de cadera/espalda NO entran: llevan z fijo.
var _idx_arma_mano: PackedInt32Array = []
# Solo en estas: son golpes de un solo barrido (la mano cruza el eje UNA vez, volteo limpio). En
# guardia* el brazo oscila con sin(TAU*t) y reordenar por fotograma daria tembleque de +-16.
# Las FAENAS (PoseJugador.FAENAS) tambien entran, ver _reordenar_arma_mano.
const _BASES_REORDEN_ARMA := ["golpe", "golpe_izq", "golpe_2m", "tajo_2m", "clavar", "barrido_2m",
	"grito", "en_alto", "hendedura_2m", "hachazo_2m", "carniceria_2m", "gancho_2m", "mirada",
	"tajo_daga", "tajo_daga_izq", "tajo_daga_solo", "punalada_daga", "punalada_daga_izq", "lanzar_humo",
	"afilar_veneno", "estocada_estoque", "estocada_honda", "finta_estoque", "pinchazo_estoque",
	"ponerse_en_guardia", "estocada_estoque_esc", "estocada_honda_esc", "finta_estoque_esc",
	"pinchazo_estoque_esc", "ponerse_en_guardia_esc",
	"tajo_espada", "reves_espada", "barrido_espada", "tajo_bajo_espada", "tajo_paso_espada", "tajo_espada2", "tajo_espada2_izq", "reves_espada2", "reves_espada2_izq", "barrido_espada2", "barrido_espada2_izq", "tajo_bajo_espada2", "tajo_bajo_espada2_izq", "tajo_paso_espada2", "tajo_paso_espada2_izq", "tajo_espada_esc", "reves_espada_esc", "barrido_espada_esc", "tajo_bajo_espada_esc", "tajo_paso_espada_esc",
	"tajo_larga", "rota_larga", "pesado_larga", "desarme_larga", "estocada_larga", "voto_larga", "voz_larga", "tajo_larga_esc", "rota_larga_esc", "pesado_larga_esc", "desarme_larga_esc", "estocada_larga_esc", "voto_larga_esc", "voz_larga_esc",
	"golpe_escudo", "embestida_escudo", "provoca_escudo", "amparo_escudo", "rodela_escudo", "carne_escudo", "escolta_escudo",
	"mazazo_maza", "rompe_maza", "culatazo_maza", "demoledor_maza", "aplasta_maza", "aliento_maza", "muro_maza", "mazazo_maza2", "mazazo_maza2_izq", "rompe_maza2", "rompe_maza2_izq", "culatazo_maza2", "culatazo_maza2_izq", "demoledor_maza2", "aliento_maza2", "muro_maza2", "mazazo_maza_esc", "rompe_maza_esc", "culatazo_maza_esc", "demoledor_maza_esc", "aplasta_maza_esc", "aliento_maza_esc", "muro_maza_esc",
	"golpe_baston", "bastonazo_baston", "sello_baston", "viento_baston", "foco_baston", "velo_baston", "conjuro_baston", "floritura", "floritura_daga", "floritura_estoque", "floritura_espada", "floritura_larga", "floritura_maza"]
# EL ARCO Y LA BALLESTA (03/10): se ordenan por el CENTRO DEL ARMA (ArcoSprites.centro), FOTOGRAMA A FOTOGRAMA, y
# del lado de la camara van delante de todo. El arco lo lleva la izquierda: medido por la mano derecha se iba detras
# de las piernas al oeste.
const _BASES_DISTANCIA := ["guardia_arco", "guardia_arco_and", "guardia_arco_cor", "desenvainar_arco", "disparo_arco",
	"guardia_ballesta", "guardia_ballesta_and", "guardia_ballesta_cor", "desenvainar_ballesta", "disparo_ballesta",
	"perfora_arco", "clava_arco", "lluvia_arco", "salto_arco", "tensar_arco", "suelta_arco", "tensado_arco", "defensa_arco", "pesado_ballesta", "perno_ballesta", "clavo_ballesta", "andanada_ballesta", "recarga_ballesta", "defensa_ballesta"]
# Las de DOS MANOS (martillo, mandoble y hacha): en estas el arma del lado de la camara se pinta delante de todo.
# Las de una mano no se tocan todavia (lo pidio el jefe: solo las armas hechas).
const _BASES_ARMA_DELANTE := ["golpe_2m", "tajo_2m", "clavar", "barrido_2m", "grito", "en_alto",
	"guardia_2m", "guardia_2m_and", "guardia_2m_cor", "molinete",
	"hendedura_2m", "hachazo_2m", "carniceria_2m", "gancho_2m", "mirada", "defensa_2m",
	"guardia_baston", "guardia_baston_and", "guardia_baston_cor", "desenvainar_baston", "defensa_baston", "golpe_baston", "bastonazo_baston", "sello_baston", "viento_baston", "foco_baston", "velo_baston", "conjuro_baston"]
# La cara: un Sprite2D con tu PNG, o null si este personaje no tiene imagen.
var _cara: Sprite2D = null
# El esqueleto de cada (animacion, fotograma) ya montado. 'esqueleto' construye un diccionario
# entero con los catorce puntos, y recolocar la cara se hace en _process: sin cache seria montarlo
# ocho veces por segundo y por personaje del grupo.
var _esq_cache: Dictionary = {}
var _anim: String = ""
var _reloj: float = 0.0
var _fps: float = 1.0
var _loop: bool = false
var _marcos: int = 1
# La pose CLAVADA: cuando se pide un fotograma concreto (la pantalla de combate lo hace), el reloj
# deja de correr hasta que alguien vuelva a pedir una animacion.
var _fijo: int = -1

# AVISA CUANDO UNA ANIMACION DE UN SOLO TIRO LLEGA A SU ULTIMO FOTOGRAMA (golpe, encaje, muerte,
# desenvainar...). Es lo que le falta a este nodo para engancharse donde hoy solo engancha
# AnimatedSprite2D.animation_finished (la pantalla de combate, ver combat.gd). NO ES LO MISMO que
# esa señal de Godot: esa dispara en CADA vuelta de una animacion en bucle, y esta SOLO dispara una
# vez por animacion de un solo tiro -- a proposito, porque es lo unico que necesita combate (saber
# cuando el golpe/encaje/muerte del jugador ha terminado, nunca "el idle ha vuelto a empezar"). Si
# algun dia hiciera falta el otro comportamiento, que sea una señal nueva, no que esta cambie de
# sitio.
signal finished
var _fin_emitido: bool = false


func _ready() -> void:
	# Z ABSOLUTO. El muñeco cuelga de un cuerpo que puede estar a cualquier z (el sequito va a -1),
	# y las capas se ordenan entre si con z_index: si fueran relativas, el orden interno del muñeco
	# se sumaria al del padre y dos personajes a distinta altura se apilarian mal entre ellos.
	z_as_relative = false
	set_process(true)
	# Para quien tenga que encontrar el muñeco de un cuerpo desde fuera (la mirada de la Sed de sangre).
	add_to_group(&"munecos_jugador")
	# SU SOMBRA (16/11): ya no va horneada en la capa del cuerpo, la pinta el juego en sus pies.
	SombraSuelo.poner_en_muneco(self)


# DONDE TIENE LOS OJOS EN ESTE FOTOGRAMA, en coordenadas de MUNDO: los que se le ven (dos de frente y en
# diagonal, uno de perfil, ninguno de espaldas). Salen de los MISMOS sitios con los que CaraSprites los
# estampa (SITIOS, respecto al centro de la cabeza y reflejados al oeste), asi que siguen a la cabeza en
# cualquier animacion. Con foto propia es el sitio de los ojos de la cara dibujada: la foto va encima.
# Lo usa la mirada de la Sed de sangre (HachaAire) para encenderle los ojos.
func ojos_en_mundo() -> Array:
	var out: Array = []
	if _anim == "":
		return out
	var d: int = _dir_de(_anim)
	if d == 3 or d == 4 or d == 5:
		return out
	var esq: Dictionary = _esqueleto_de(_base_de(_anim), _marco_actual(), d)
	var c: Vector2i = CaraSprites.centro_cabeza(esq)
	var dm: int = {0: 0, 1: 1, 7: 1, 2: 2, 6: 2}.get(d, 0)
	var signo: float = -1.0 if d == 6 or d == 7 else 1.0
	var sitio: Dictionary = CaraSprites.SITIOS[dm]
	var ojos: Array = []
	if dm == 2:
		# De perfil, uno: sus tres columnas de delante acaban en el borde medido.
		ojos.append(Vector2(float(sitio["borde"]) - 1.0, float(sitio["ojo_y"])))
	else:
		var der: Vector2 = sitio["ojo"]
		ojos.append(der)
		ojos.append(sitio["ojo_atras"] if dm == 1 else Vector2(-der.x - 1.0, der.y))
	var esc: float = PoseJugador.escala_sprite()
	var off: Vector2 = PoseJugador.offset_sprite(1.0)
	for o in ojos:
		var en_lienzo := Vector2(float(c.x) + 0.5 + (o as Vector2).x * signo, float(c.y) + 0.5 + (o as Vector2).y)
		out.append(to_global((en_lienzo + off) * esc))
	return out


# ============================================================
#  MONTAR
# ============================================================
# Deja el muñeco con las capas que le tocan a este personaje. Se puede llamar las veces que haga
# falta (al cambiar de arma, al equiparse un peto): reaprovecha los nodos que siguen valiendo.
# HOJAS FIJAS (optimizacion 1E, 19/10/2026): las de este muneco no se sueltan al cambiar de escena (ver
# CapaJugador.fijar). La ponen los guardias y los vendedores del pueblo: sus hojas se soltaban al bajar a la mazmorra y
# volver al pueblo era recargarlas todas (~180 ms de los ~365). Cuesta ~65 MB de memoria grafica fijos (decidido el 19/10).
var hojas_fijas: bool = false

func montar(pj: PersonajeData) -> void:
	_pj = pj
	_escrito = -1
	var quiere: Array = JugadorSprites.capas_de(pj)
	if hojas_fijas:
		for c in quiere:
			CapaJugador.fijar(c.get("frames") as SpriteFrames)
	# LA HERRAMIENTA DE LA FAENA, al final (ver poner_herramienta): va en la mano y se ordena por
	# profundidad como un arma mas.
	if not _herramienta.is_empty():
		quiere.append(_herramienta)
	# Reconstruir solo si ha cambiado la LISTA. Un cambio de color o de tinte no toca los nodos.
	#
	# PERO SI REPINTA: en la pantalla de creacion se toca el ColorPicker sin parar y ahi la lista de
	# claves no cambia nunca. Volviendo en seco, arrastrar el color no hacia nada hasta que cambiabas
	# de modelo.
	var firma: String = ""
	for c in quiere:
		firma += String(c["clave"]) + "|"
	if firma == _firma_actual():
		for i in mini(_capas.size(), quiere.size()):
			_capas[i]["color"] = quiere[i].get("color", null)
			_capas[i]["metal"] = quiere[i].get("metal", null)
			# Y LA PALETA, que si no MEJORAR UN ARMA NO SE VERIA: subir de +3 a +4 cambia el material y
			# por tanto el color, pero no cambia ni una clave de capa -- la firma es identica y se
			# entra por aqui. Es exactamente la trampa que ya escondio la armadura de los companeros.
			_capas[i]["paleta"] = quiere[i].get("paleta", null)
			_capas[i]["luz_ref"] = quiere[i].get("luz_ref", null)
		_pintar_capas()
		_reindexar_arma_mano()
		# Las auras se quedan: las capas son las mismas nodos (ver poner_imbue).
		return
	for c in _capas:
		c["nodo"].queue_free()
	_capas.clear()
	for c in quiere:
		var s := AnimatedSprite2D.new()
		s.sprite_frames = c["frames"]
		s.centered = false
		s.offset = c.get("offset", PoseJugador.offset_sprite(1.0))   # (27/12) las capas nuevas: su lienzo es de 128
		s.scale = Vector2.ONE * PoseJugador.escala_sprite()
		# El sprite se dibuja a 1 celda = 1 pixel y este nodo lo AMPLIA. Sin NEAREST el escalado lo
		# interpola y el pixel-art sale borroso -- la misma nota que lleva enemy.gd.
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.z_as_relative = true
		s.material = _material(bool(c.get("tinte", true)), c.get("paleta", null))
		if String(c["clave"]).begins_with("sdf/"):   # (27/12) los personajes nuevos: pixeles siempre iguales a cualquier zoom
			(s.material as ShaderMaterial).set_shader_parameter("nitido", true)
		add_child(s)
		var cap := {"clave": c["clave"], "ranura": c["ranura"], "ancla": c["ancla"],
			"tinte": bool(c.get("tinte", true)),
			"color": c.get("color", null), "metal": c.get("metal", null),
			"paleta": c.get("paleta", null), "nodo": s,
			# EL UMBRAL DEL BRILLO del material (ver PaletaEquipo.luz_ref). No se copiaba, y _pintar_capas
			# le pasaba 0 al shader: el metal estiraba el contraste desde casi el negro y cualquier pieza
			# mejorada salia blanca, fuera del material que fuera. Lo tapaba otro fallo que ponia todo
			# el equipo casi negro (ver paleta_equipo.gdshader).
			"luz_ref": c.get("luz_ref", null)}
		# 'z' solo si la capa lo trae: tenerlo o no es lo que distingue "va siempre aqui" de "se
		# ordena por profundidad" (ver _ordenar). Un 0 por defecto haria pasar a las segundas por
		# primeras.
		if c.has("z"):
			cap["z"] = int(c["z"])
		if c.has("z_atras"):
			cap["z_atras"] = int(c["z_atras"])
		_capas.append(cap)
	_pintar_capas()
	_reindexar_arma_mano()
	_montar_auras()
	if _anim != "":
		_aplicar_anim(_anim, true)


# ============================================================
#  LA IMBUICION PUESTA (ver ImbueVisual y aura_imbue.gdshader)
# ============================================================
# 'cod' es ImbueVisual.codigo (0 = nada). Lo pide quien lleva el cuerpo: el jugador, cada compañero y
# el avatar del otro humano (el suyo le llega por red), y en la pelea tactica el turno del mapa, que
# lo lee del combatiente. Se puede llamar cada fotograma: si no cambia, no hace nada.
#   MANTO  una copia de CADA capa por DETRAS de todo el cuerpo: asoma el aura de la silueta entera.
#   FILO   una copia de las capas del ARMA ('arma_*', en mano o envainada) por ENCIMA del arma.
const SHADER_AURA: Shader = preload("res://shaders/aura_imbue.gdshader")
const AURA_CAPA := preload("res://scripts/fx/aura_capa.gd")
var _imbue_cod: int = 0          # el que se pinta
var _imbue_ficha: int = 0        # el que dice su ficha (lo pone su cuerpo)
var _imbue_pelea: int = -1       # el de su combatiente, en la pelea tactica; -1 = no hay pelea
var _luz_nivel: int = 0           # (06/12) el Escudo de luz de su ficha, 0..7 (escudo_luz_ficha.gd)
const _TLuzFicha = preload("res://scripts/core/game/escudo_luz_ficha.gd")
const _THeraldoMapa = preload("res://scripts/fx/heraldo_mapa.gd")
const _TLuzMapa = preload("res://scripts/fx/escudo_luz_mapa.gd")
var _mat_aura: ShaderMaterial = null
var _mat_aura_plana: ShaderMaterial = null
var _mat_aura_filo: ShaderMaterial = null   # el arma del prismatico (arcoiris encima, como un Filo)

# El sprite de la capa 'clave' (p. ej. "cuerpo"), o null. Lo usan las setas de tu personaje florecido (HongosPixel),
# que se clavan en la silueta del cuerpo fotograma a fotograma.
func capa_nodo(clave: String) -> AnimatedSprite2D:
	for c in _capas:
		if (String(c["clave"]) == clave or String(c["clave"]).ends_with("/" + clave)) and is_instance_valid(c["nodo"]):   # (27/12) "sdf/<config>/cuerpo"
			return c["nodo"]
	return null


func poner_imbue(cod: int) -> void:
	_luz_nivel = _TLuzFicha.nivel(cod)   # (06/12) el Escudo de luz viaja en el mismo codigo (escudo_luz_mapa.gd)
	_imbue_ficha = _TLuzFicha.sin_escudo(cod)
	_aplicar_imbue()


# EN PELEA MANDA EL COMBATIENTE: ahi es donde se pone (el Filo emponzoñado a media pelea) y se gasta la
# imbuicion; la ficha no se entera hasta el cierre. -1 lo suelta y vuelve la de la ficha.
func poner_imbue_pelea(cod: int) -> void:
	_imbue_pelea = cod
	_aplicar_imbue()


func _aplicar_imbue() -> void:
	if _imbue_pelea >= 0: _TLuzMapa.quitar(self)   # en la pelea lo pinta ella, siguiendo al combatiente
	else: _TLuzMapa.poner(self, _luz_nivel)
	var cod: int = _imbue_pelea if _imbue_pelea >= 0 else _imbue_ficha
	_THeraldoMapa.poner(self, cod)   # (13/12) la corona y la capa del Heraldo del Vacío
	cod = ImbueVisual.sin_corona(cod)
	if cod == _imbue_cod:
		return
	_imbue_cod = cod
	_montar_auras()
	_escrito = -1


func _montar_auras() -> void:
	for c in _capas:
		var viejo = c.get("aura")
		if viejo != null and is_instance_valid(viejo):
			(viejo as Node).queue_free()
		c.erase("aura")
		var viejo_f = c.get("aura_filo")
		if viejo_f != null and is_instance_valid(viejo_f):
			(viejo_f as Node).queue_free()
		c.erase("aura_filo")
	if _imbue_cod == 0:
		return
	var cuerpo: bool = ImbueVisual.es_cuerpo(_imbue_cod)
	# DOS materiales: el de las capas de EQUIPO (rampa de indices: el shader sabe que tono es la hoja y
	# cual la sombra de suelo) y el de las que se tiñen (cuerpo, ropa, pelo). Compartidos por todas.
	if _mat_aura == null:
		_mat_aura = ShaderMaterial.new()
		_mat_aura.shader = SHADER_AURA
		_mat_aura.set_shader_parameter("indexada", true)
		_mat_aura.set_shader_parameter("tonos", float(CapaJugador.RAMPA_TONOS))
		_mat_aura_plana = ShaderMaterial.new()
		_mat_aura_plana.shader = SHADER_AURA
		_mat_aura_plana.set_shader_parameter("indexada", false)
	# LOS MANTOS (27/09: "los mantos te imbuyen los ataques de las armas tambien"): el aura de cuerpo por detras Y el
	# arma hecha de su elemento por encima, como un Filo (el prismatico, de arcoiris). Material de arma aparte (filo).
	var prisma: bool = ImbueVisual.es_prisma(_imbue_cod)
	if _mat_aura_filo == null:
		_mat_aura_filo = ShaderMaterial.new()
		_mat_aura_filo.shader = SHADER_AURA
		_mat_aura_filo.set_shader_parameter("indexada", true)
		_mat_aura_filo.set_shader_parameter("tonos", float(CapaJugador.RAMPA_TONOS))
	var rampa: Array = ImbueVisual.rampa(_imbue_cod)
	for m in [_mat_aura, _mat_aura_plana, _mat_aura_filo]:
		(m as ShaderMaterial).set_shader_parameter("c_oscuro", rampa[0])
		(m as ShaderMaterial).set_shader_parameter("c_base", rampa[1])
		(m as ShaderMaterial).set_shader_parameter("c_claro", rampa[2])
		(m as ShaderMaterial).set_shader_parameter("c_nucleo", rampa[3])
		(m as ShaderMaterial).set_shader_parameter("modo", ImbueVisual.modo(_imbue_cod))
		(m as ShaderMaterial).set_shader_parameter("filo", not cuerpo)
		(m as ShaderMaterial).set_shader_parameter("arcoiris", prisma)
	_mat_aura_filo.set_shader_parameter("filo", true)
	for c in _capas:
		var es_arma: bool = String(c["clave"]).begins_with("arma_")
		if not cuerpo and not es_arma:
			continue
		var s: AnimatedSprite2D = c["nodo"]
		if cuerpo and es_arma:
			# El arma de un Manto: hecha de su elemento (el prismatico, de arcoiris), encima del arma (como un Filo).
			var af: Node2D = AURA_CAPA.new()
			af.desfase = s.offset
			af.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			af.material = _mat_aura_filo.duplicate()
			af.z_as_relative = true
			af.z_index = 0
			s.add_child(af)
			c["aura_filo"] = af
		var a: Node2D = AURA_CAPA.new()
		a.desfase = s.offset
		a.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		# SU PROPIO material (copia del comun): cada copia le dice al shader donde acaba SU fotograma.
		a.material = (_mat_aura if c.get("paleta") != null else _mat_aura_plana).duplicate()
		a.z_as_relative = true
		if cuerpo:
			# Colgando del MUÑECO y no de la capa: su z se pone a mano por debajo de todas (ver _z_auras).
			a.scale = s.scale
			add_child(a)
		else:
			# Colgando del ARMA: hereda su escala y su sitio. Con z 0 (el MISMO que el arma) y no +1: como
			# hija se pinta justo despues de ella, pero por debajo de lo que ya iba encima. Las capas se
			# escalonan de 1 en 1 (ver _ordenar), y con +1 empataba con la MANO que agarra el arma y la
			# tapaba (lo vio el usuario con el mandoble, 24/09).
			a.z_index = 0
			s.add_child(a)
		c["aura"] = a
	_sincronizar_auras()


# La animacion, el fotograma y la visibilidad de cada aura, las de su capa.
func _sincronizar_auras() -> void:
	# La del arma del prismatico sigue a su capa igual que las demas.
	for c in _capas:
		var af = c.get("aura_filo")
		if af == null or not is_instance_valid(af):
			continue
		var sf: AnimatedSprite2D = c["nodo"]
		(af as Node2D).visible = sf.visible
		if sf.visible and sf.sprite_frames != null and sf.frame < sf.sprite_frames.get_frame_count(sf.animation):
			af.poner(sf.sprite_frames.get_frame_texture(sf.animation, sf.frame))
	for c in _capas:
		var a = c.get("aura")
		if a == null or not is_instance_valid(a):
			continue
		var s: AnimatedSprite2D = c["nodo"]
		var au: Node2D = a
		au.visible = s.visible
		if s.visible and s.sprite_frames != null and s.frame < s.sprite_frames.get_frame_count(s.animation):
			au.poner(s.sprite_frames.get_frame_texture(s.animation, s.frame))
	_z_auras()


# EL AURA DEL MANTO, POR DETRAS DE TODO EL CUERPO: un pelo por debajo de la capa mas baja que se vea.
# Las costuras entre capas (el borde de un brazo sobre el torso) quedan asi tapadas por el cuerpo y solo
# asoma lo de fuera de la silueta. El orden de las capas cambia al girar y en los golpes, por eso se
# repasa en cada fotograma escrito.
func _z_auras() -> void:
	if _imbue_cod == 0 or not ImbueVisual.es_cuerpo(_imbue_cod):
		return
	# (27/09, "no se ve hacia el noroeste") por debajo de las capas del CUERPO (las de z propio: cuerpo, ropa, pelo),
	# no de todas: al noroeste el arma va detras con un z muy negativo, y el aura bajaba con ella hasta debajo del
	# suelo de la arena. Lo que va detras del cuerpo (el arma) queda por debajo del aura, que solo pinta alrededor.
	var zmin: int = 4096
	for c in _capas:
		var s: AnimatedSprite2D = c["nodo"]
		if s.visible and c.has("z"):
			zmin = mini(zmin, s.z_index)
	if zmin == 4096:
		for c in _capas:
			var s2: AnimatedSprite2D = c["nodo"]
			if s2.visible:
				zmin = mini(zmin, s2.z_index)
	for c in _capas:
		var a = c.get("aura")
		if a != null and is_instance_valid(a):
			(a as CanvasItem).z_index = maxi(0, zmin - 1)   # nunca por debajo del suelo del piso (z -1)


# LA HERRAMIENTA DE UNA FAENA (el pico al picar). {} la quita. Remonta con el mismo personaje: la
# lista de capas cambia, pero todo lo demas se reaprovecha.
var _pj: PersonajeData = null
var _herramienta: Dictionary = {}

func poner_herramienta(capa: Dictionary) -> void:
	_herramienta = capa
	montar(_pj)


# Arranca una animacion DESDE un fotograma dado, con el reloj corriendo. Lo usa la faena: el pico se
# alza con la carga (fijar) y al soltar la descarga sale desde donde empieza el golpe, no desde 0.
func animar_desde(nombre: String, marco: int) -> void:
	_aplicar_anim(nombre, true)
	_reloj = float(clampi(marco, 0, maxi(0, _marcos - 1))) / maxf(0.001, _fps)
	_escribir(_marco_actual())


# ¿Lleva algo en la mano IZQUIERDA? (dos dagas: los tajos alternan de mano). Sale de sus capas, asi que
# vale igual en el espejo, que no tiene la ficha de verdad.
func lleva_arma_izq() -> bool:
	for c in _capas:
		var clave: String = String(c["clave"])
		# La VARITA no cuenta (26/09): no es un arma que pegue, y con ella la daga alternaba de mano y la espada
		# o la maza cogian su guardia de dos.
		if clave.begins_with("arma_") and clave.ends_with("_mano_izq") and not clave.begins_with("arma_varita_"):
			return true
	return false


func anim_actual() -> String:
	return _anim


# ¿La animacion de un solo tiro que va ahora ha llegado al final? (la de 'finished', sin señal).
func terminada() -> bool:
	return _fin_emitido and _fijo < 0


# Cachea que capas son "arma en mano" para el reordenado por fotograma. Se llama al final de cada
# 'montar' (la lista de capas puede haber cambiado: equipar/desequipar un arma).
# ¿Lleva martillo o mandoble? Entonces su guardia es la del arma al hombro (ver animar). De momento
# solo esas dos, que son las armas hechas (lo pidio el jefe el 24/09).
# Que guardia lleva cada una: el mandoble y el martillo, la de DELANTE (guardia_2m).
const _GUARDIA_DE := {"arma_mandoble_": "guardia_2m", "arma_martillo_grande_": "guardia_2m",
	"arma_hacha_grande_": "guardia_2m", "arma_daga_": "guardia_daga", "arma_estoque_": "guardia_estoque",
	"arma_espada_corta_": "guardia_espada", "arma_espada_larga_": "guardia_larga", "arma_maza_peq_": "guardia_maza", "arma_baston_": "guardia_baston",
	"arma_arco_": "guardia_arco", "arma_ballesta_": "guardia_ballesta"}
# Las de una mano mandan solo si van en la mano PRINCIPAL (la derecha): una daga en la izquierda con una
# espada en la derecha no te pone la guardia de la daga.
const _GUARDIA_SOLO_DER := ["arma_daga_", "arma_estoque_", "arma_espada_corta_", "arma_espada_larga_", "arma_maza_peq_"]
var _guardia_propia: String = ""
# EN GUARDIA (estoque): mientras dura, la guardia quieta es la DEFENSIVA (guardia_estoque_def). La pone
# el mapa al ver el gesto de ponerse en guardia y la quita su siguiente gesto (CombatTactico.gesto_en_mapa);
# sacar el arma (empezar otra pelea) tambien.
var guardia_defensiva: bool = false
# CON ESCUDO, el estoque usa sus variantes '_esc' (el escudo delante; ver PoseJugador._pose).
var _con_escudo: bool = false
const _ESTOQUE_CON_ESCUDO := ["guardia_estoque", "guardia_estoque_and", "guardia_estoque_cor",
	"guardia_estoque_def", "desenvainar_estoque", "estocada_estoque", "estocada_honda", "finta_estoque",
	"pinchazo_estoque", "ponerse_en_guardia",
	"guardia_espada", "guardia_espada_and", "guardia_espada_cor", "desenvainar_espada", "tajo_espada", "reves_espada", "barrido_espada", "tajo_bajo_espada", "tajo_paso_espada",
	# La espada larga (25/09): con escudo, la guardia del caballero (PoseLarga).
	"guardia_larga", "guardia_larga_and", "guardia_larga_cor", "desenvainar_larga", "tajo_larga", "rota_larga", "pesado_larga", "desarme_larga", "estocada_larga", "voto_larga", "voz_larga",
	# La maza (26/09): con escudo, la misma pose con el escudo delante.
	"guardia_maza", "guardia_maza_and", "guardia_maza_cor", "desenvainar_maza", "mazazo_maza", "rompe_maza", "culatazo_maza", "demoledor_maza", "aplasta_maza", "aliento_maza", "muro_maza"]
# LA ESPADA CORTA CON DOS (25/09): su guardia es otra ("guardia_espada2", la de las dos espadas) y sus golpes
# tambien: quien anima pide "tajo_espada" (o "tajo_espada_izq") y aqui se cambia por "tajo_espada2(_izq)".
# LA MAZA CON DOS (26/09), igual: "mazazo_maza(_izq)" -> "mazazo_maza2(_izq)". Y las de las dos manos a la vez
# (Demoledor, Grito, Muro), sin '_izq'.
const _MAZA_GOLPES := ["mazazo_maza", "rompe_maza", "culatazo_maza", "demoledor_maza", "aliento_maza", "muro_maza",
	"mazazo_maza_izq", "rompe_maza_izq", "culatazo_maza_izq"]
const _ESPADA_GOLPES := ["tajo_espada", "reves_espada", "barrido_espada", "tajo_bajo_espada", "tajo_paso_espada", "tajo_espada_izq", "reves_espada_izq", "barrido_espada_izq", "tajo_bajo_espada_izq", "tajo_paso_espada_izq"]

func _reindexar_arma_mano() -> void:
	_idx_arma_mano.clear()
	_guardia_propia = ""
	_con_escudo = false
	for i in _capas.size():
		var clave: String = String(_capas[i]["clave"])
		if clave.begins_with("escudo_") and clave.ends_with("_mano_izq"):
			_con_escudo = true
		for pre in _GUARDIA_DE:
			if clave.begins_with(pre) and (not _GUARDIA_SOLO_DER.has(pre) or clave.ends_with("_der")):
				_guardia_propia = String(_GUARDIA_DE[pre])
		if clave.begins_with("arma_") and not _capas[i].has("z") \
				and (clave.ends_with("_mano_der") or clave.ends_with("_mano_izq")):
			_idx_arma_mano.append(i)
	# Espada corta y algo en la izquierda: la guardia de las dos espadas.
	if _guardia_propia == "guardia_espada" and lleva_arma_izq():
		_guardia_propia = "guardia_espada2"
	# Y la maza con algo en la izquierda: la de las dos mazas.
	if _guardia_propia == "guardia_maza" and lleva_arma_izq():
		_guardia_propia = "guardia_maza2"


# ============================================================
#  LA CARA
# ============================================================
# Tu imagen, pegada a la cabeza. 'null' la quita (un personaje puede no tener imagen: un compañero
# recien reclutado, o el otro humano antes de que llegue su PNG por red).
#
# ES LA UNICA CAPA QUE NO SE HORNEA, y por eso no esta en JugadorSprites.CAPAS: el dibujo lo pones
# tu, asi que no hay atlas que precocinar. A cambio hay que recolocarla a mano en cada fotograma
# (ver '_recolocar_cara'), que es lo que las capas horneadas se ahorran por venir ya dibujadas en su
# sitio.
func poner_cara(tex: Texture2D) -> void:
	# SIN IMAGEN NO SE PONE NADA AQUI, y eso ya no deja la cabeza pelada: los ojos y la boca son una
	# CAPA HORNEADA como el resto (ver cara_sprites.gd), que se monta justo cuando no hay foto.
	#
	# Hubo en medio una version con un circulo liso de color carne. Cumplia lo minimo -- que la cabeza
	# no fuera una bola de pelo -- pero se leia como una pegatina, que es lo que pasa cuando lo unico
	# que separa la cara de la cabeza es un reborde difuminado. Una cara son DOS OJOS.
	if tex == null:
		if _cara != null:
			_cara.queue_free()
			_cara = null
		return
	if _cara == null:
		_cara = Sprite2D.new()
		_cara.centered = true
		# NACE ESCONDIDA. Quien la enseña es _recolocar_cara, que es tambien quien la coloca y la
		# encoge a la cabeza; hasta entonces este sprite lleva el PNG de 128x128 A TAMAÑO NATURAL,
		# que es como quince veces la cabeza. Se veia en multijugador al entrar a un piso: al otro
		# jugador le llega su aspecto ANTES que el primer paquete de postura, o sea que pasa varios
		# fotogramas sin animacion -- y sin animacion _recolocar_cara se rinde y no toca la escala.
		# Resultado: un FLASHAZO de su foto en grande antes de que apareciera el muñeco.
		_cara.visible = false
		# Tu PNG es de 128x128 y la cabeza mide ~16 px: se reduce muchisimo, y sin NEAREST el
		# escalado lo interpola. Es la misma nota que llevan las capas horneadas, por el mismo
		# motivo, solo que aqui se encoge en vez de ampliarse.
		_cara.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_cara.z_as_relative = true
		var m := ShaderMaterial.new()
		m.shader = SHADER_CARA
		_cara.material = m
		add_child(_cara)
	_cara.texture = tex
	if _anim != "":
		_ordenar()
		_recolocar_cara(_marco_actual())


# Deja la cara donde caiga la cabeza en ESTE fotograma, con el tamaño que tenga ahi.
#
# La cuenta no se hace aqui: se le pide a PoseJugador._TProyeccion.proyectar, que es la misma que usan todas las
# capas para colocar sus elipses. Copiarla aqui seria garantizar que el dia que se toque la camara la
# cara se quede medio pixel por delante de la cabeza en unas direcciones y no en otras.
func _recolocar_cara(i: int) -> void:
	if _cara == null:
		return
	# TODAVIA NO SE PUEDE COLOCAR -> se queda escondida, nunca "donde estaba". Salir en seco dejaba
	# el sprite tal cual: sin escalar (la foto entera) y en el origen del muñeco. Ver poner_cara.
	if _cara.texture == null or _anim == "":
		_cara.visible = false
		return
	var d: int = _dir_de(_anim)
	if not CARA_DIRS.has(d):
		_cara.visible = false
		return
	_cara.visible = true
	var cs: Dictionary = JugadorSprites.CapasSdf.cara(self, d, float(CARA_DIRS[d]))   # (27/12) los personajes nuevos
	if not cs.is_empty():
		_cara.position = cs["pos"] + Vector2(0.0, (cs["radio"] as Vector2).y * CARA_BAJA)
		_cara.scale = Vector2.ONE * (minf(cs["radio"].x, cs["radio"].y) * 2.0 * CARA_DE_LA_CABEZA
			/ maxf(1.0, float(maxi(_cara.texture.get_width(), _cara.texture.get_height()))))
		return
	var esq: Dictionary = _esqueleto_de(_base_de(_anim), i, d)
	var r: float = PoseJugador._TMontajeEsqueleto.CABEZA_R
	# El punto de la cara va adelantado (ver CARA_DIRS) EN EL SISTEMA DEL CUERPO, o sea sobre el eje
	# "hacia donde mira" (+Y). Adelantarlo en PANTALLA se saldria de la cabeza en las diagonales,
	# porque la cabeza no se proyecta igual de ancha en todas.
	var centro: Vector3 = esq["puntos"][PoseJugador._TMontajeEsqueleto.P_CABEZA] \
		+ Vector3(0.0, float(CARA_DIRS[d]) * r, 0.0)
	# LOS MISMOS SEMIEJES CON LOS QUE SE DIBUJA LA CABEZA (ver CuerpoSprites.pintar), no una esfera.
	# Con una esfera la cuenta salia mas grande que la cabeza de verdad -- que va achatada de fondo y
	# de alto -- y la cara asomaba por la coronilla: se veia un disco de color por encima del pelo.
	var pr: Dictionary = PoseJugador._TProyeccion.proyectar(esq, centro, Vector3(r, r * 0.90, r * 0.96))
	var pos: Vector2 = pr["pos"]
	var radio: Vector2 = pr["radio"]
	# De celdas a pixeles: el nodo del sprite esta escalado por escala_sprite y desplazado por
	# offset_sprite, exactamente igual que las capas horneadas, y la cara tiene que vivir en el
	# mismo sitio.
	var esc: float = PoseJugador.escala_sprite()
	var off: Vector2 = PoseJugador.offset_sprite(1.0)
	_cara.position = (pos + off + Vector2(0.0, radio.y * CARA_BAJA)) * esc
	# El sprite se escala IGUAL EN LOS DOS EJES (tu imagen no se achata: una cara aplastada se lee
	# como una cara mal dibujada, no como una cabeza vista desde arriba) y se toma el MENOR de los
	# dos radios, que es el que garantiza que el circulo cabe dentro del ovalo de la cabeza. Con el
	# mayor, la cara se sale por el lado corto.
	var lado: float = maxf(1.0, float(maxi(_cara.texture.get_width(), _cara.texture.get_height())))
	var cabe: float = minf(radio.x, radio.y)
	_cara.scale = Vector2.ONE * (cabe * 2.0 * CARA_DE_LA_CABEZA * esc / lado)


# El esqueleto de un fotograma, cacheado. La clave lleva la direccion porque los puntos salen sin
# girar pero el dict trae el angulo dentro.
# Donde cae la MANO (su punto de agarre) en este fotograma, en pixeles relativos al muñeco. La caña de
# pescar cuelga de aqui (ver CanaPesca). Misma cuenta que la cara: proyectar + offset + escala.
# 'izquierda' = la otra mano. Vector2.INF si todavia no hay animacion.
func punto_mano(izquierda: bool = false) -> Vector2:
	if _anim == "":
		return Vector2.INF
	var pm: Vector2 = JugadorSprites.CapasSdf.punto_mano(self, izquierda)   # (27/12) los personajes nuevos
	if pm != Vector2.INF:
		return pm
	var esq: Dictionary = _esqueleto_de(_base_de(_anim), _marco_actual(), _dir_de(_anim))
	var p: Vector3 = esq["puntos"][PoseJugador._TProyeccion.P_EMPUNADURA_IZQ if izquierda else PoseJugador._TProyeccion.P_EMPUNADURA_DER]
	var pos: Vector2 = PoseJugador._TProyeccion.proyectar(esq, p, Vector3.ZERO, {"z_torsion": p.z})["pos"]
	return (pos + PoseJugador.offset_sprite(1.0)) * PoseJugador.escala_sprite() * scale


func _esqueleto_de(base: String, i: int, d: int) -> Dictionary:
	var k: String = "%s_%d_%d" % [base, i, d]
	if not _esq_cache.has(k):
		_esq_cache[k] = PoseJugador.esqueleto(base, i, d, 1.0)
	return _esq_cache[k]


func _marco_actual() -> int:
	if _fijo >= 0:
		return _fijo
	var i: int = int(_reloj * _fps)
	if _loop:
		return i % maxi(1, _marcos)
	return mini(i, maxi(0, _marcos - 1))


func _firma_actual() -> String:
	var f: String = ""
	for c in _capas:
		f += String(c["clave"]) + "|"
	return f


# EL 'base' DEL SHADER NO ES DECORATIVO: es el gris del horneado que tiene que salir EXACTAMENTE del
# color pedido, y el shader divide por el (ver capa_jugador.gdshader). Va en 0,62 para las capas que
# se tiñen, porque estan dibujadas en grises apretados alrededor de ese valor.
#
# UNA CAPA QUE NO SE TIÑE NECESITA base = 1.0, y esto es una trampa que cuesta un rato encontrar: sin
# tinte el 'modulate' es blanco, asi que la cuenta se queda en textura / 0,62 -- o sea que el dibujo
# se ACLARA un 60% y se quema. La piel salia casi blanca y parecia que los colores estaban mal
# elegidos, cuando lo que pasaba es que se estaban dividiendo por un numero que ya no aplicaba. Con
# base = 1.0 la textura pasa tal cual, que es lo unico que se le pide a una capa ya coloreada.
#
# Y HAY UN TERCER CASO, que no es ni teñir ni dejar pasar: las piezas de EQUIPO. Su color no lo
# elegiste tu ni viene horneado -- depende del material, o sea del tier y del nivel de mejora --, asi
# que van con otro shader que SUSTITUYE cada tono en vez de multiplicar (ver paleta_equipo.gdshader).
# Se reconocen porque la capa trae una 'paleta'.
func _material(tinte: bool, paleta: Texture2D = null) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if paleta != null:
		m.shader = SHADER_PALETA
		m.set_shader_parameter("paleta", paleta)
		m.set_shader_parameter("tonos", float(CapaJugador.RAMPA_TONOS))
		return m
	m.shader = SHADER
	m.set_shader_parameter("base", 0.62 if tinte else 1.0)
	return m


# ============================================================
#  TEÑIR
# ============================================================
# El color del personaje (el que eligio al crear la partida) y su acabado metalico. Multiplica: las
# capas van en gris con su sombreado, y esto las lleva a su color sin aplanarlas.
#
# El METAL es por capa y no del personaje: la piel no brilla y unas placas si. Hoy solo esta el
# cuerpo, asi que todo va mate; cuando entren las armaduras, cada una traera el suyo segun su
# categoria (cuero 0, placas casi 1).
#
# LAS CAPAS CON "tinte": false SE SALTAN, y hoy eso es el cuerpo entero: la piel va en su color y no
# en el tuyo (ver JugadorSprites.CAPAS). Se les deja el modulate en BLANCO explicitamente en vez de
# no tocarlas -- si se hubieran teñido antes de que alguien cambiara el flag, no tocarlas dejaria el
# color viejo pegado.
#
# ESTO ES EL COLOR POR DEFECTO, NO EL DE TODOS. Cada pieza del aspecto trae el suyo (una camisa azul
# con un pelo castaño), y esas capas se pintan con el que traen. Este es para las que no traen
# ninguno, y para quien todavia llama con un solo color (el respaldo del jugador remoto).
var _color_defecto: Color = Color.WHITE
var _metal_defecto: float = 0.0

func tenir(color: Color, metal: float = 0.0) -> void:
	_color_defecto = Color(color.r, color.g, color.b, 1.0)
	_metal_defecto = metal
	_pintar_capas()


# Pone en cada capa SU color: el que trae la pieza si lo trae, y si no el de 'tenir'.
func _pintar_capas() -> void:
	for c in _capas:
		var s: AnimatedSprite2D = c["nodo"]
		if not bool(c.get("tinte", true)):
			s.modulate = Color.WHITE
			var m0: ShaderMaterial = s.material as ShaderMaterial
			if m0 != null:
				# EL EQUIPO SI LLEVA METAL. Antes esta rama lo forzaba a cero para todo lo que no se
				# tiñe, y como la armadura entera cae aqui, unas placas de acero salian tan mates como
				# el cuero -- con el shader sabiendo hacer metal desde el principio. Ahora el brillo lo
				# trae la capa, y sube con el nivel de mejora (ver PaletaEquipo.metal_de).
				m0.set_shader_parameter("metal",
					float(c["metal"]) if c.get("metal") != null else 0.0)
				# Y DONDE cae ese brillo, que va con el material (ver PaletaEquipo.luz_ref). Se pone
				# aqui al lado del 'metal' a proposito: son las dos mitades de la misma cosa, y el dia
				# que alguien mueva una y se deje la otra el brillo se apaga entero sin dar error.
				m0.set_shader_parameter("luz_ref",
					float(c["luz_ref"]) if c.get("luz_ref") != null else 0.0)
				# La paleta se vuelve a poner en cada repintado y no solo al crear el material: es lo
				# unico que cambia cuando mejoras una pieza sin cambiar de pieza.
				if c.get("paleta") != null:
					m0.set_shader_parameter("paleta", c["paleta"])
			continue
		var col: Color = _color_defecto
		if c.get("color") != null:
			var p: Color = c["color"]
			col = Color(p.r, p.g, p.b, 1.0)
		s.modulate = col
		var m: ShaderMaterial = s.material as ShaderMaterial
		if m != null:
			m.set_shader_parameter("metal",
				float(c["metal"]) if c.get("metal") != null else _metal_defecto)
			# AQUI NO VA 'luz_ref', Y NO ES UN OLVIDO. Esta rama es la de las capas que SE TIÑEN (pelo,
			# ropa, cuerpo) y esas van por capa_jugador.gdshader, que hace su metal multiplicando por
			# un color y no tiene umbral de destello que ajustar. El uniform es de
			# paleta_equipo.gdshader, o sea de la rama de arriba.


# ============================================================
#  ANIMAR
# ============================================================
# 'nombre' viene ya con su direccion ("walk_3"), como lo devuelve PoseJugador.animacion.
# A que ritmo corre (1 = el suyo). En el combate del mapa, durante un gesto, el de la pelea
# (CombatFX.escala_tiempo), para que el arma toque cuando cae el golpe.
var velocidad: float = 1.0

# Su animacion la lleva otro un momento (salir_escalera.gd): lo que pida su cuerpo no cuenta.
var mandado: bool = false


func animar(nombre: String) -> void:
	if mandado:
		return
	nombre = _con_su_guardia(nombre)
	if nombre == _anim and _fijo < 0:
		return
	_aplicar_anim(nombre, true)


# La MISMA animacion OTRA VEZ desde el principio (26/11, el jefe: "la Rafaga solo hace la animacion en uno de sus hits"):
# los gestos que se repiten en cada golpe (CombatTactico._REPITE_POR_GOLPE) con una sola mano se llaman igual en todos, y
# animar() no reinicia la que ya va.
func reanimar(nombre: String) -> void:
	_aplicar_anim(_con_su_guardia(nombre), true)


# Clava un fotograma concreto y para el reloj. Lo usa la pantalla de combate, que decide ella cuando
# avanza un gesto en vez de dejarlo correr.
func fijar(nombre: String, marco: int) -> void:
	nombre = _con_su_guardia(nombre)
	if nombre != _anim:
		_aplicar_anim(nombre, false)
	_fijo = clampi(marco, 0, maxi(0, _marcos - 1))
	_escribir(_fijo)


# CON MARTILLO O MANDOBLE la guardia es la suya, con el arma al hombro (ver PoseJugador.
# _pose_guardia_2m): quien pide 'guardia_N' no tiene por que saber que arma lleva.
# LA POSTURA DE DEFENSA (el Defender): la enciende su gesto ('defensa', CombatTactico.gesto_en_mapa) y la
# apaga su turno (empezar_turno). Mientras, su guardia quieta es la de defensa de SU combinacion.
var postura_defensa: bool = false

func _variante_defensa() -> String:
	if _con_escudo:
		return "defensa_escudo"
	match _guardia_propia:
		"guardia_2m": return "defensa_2m"
		"guardia_daga": return "defensa_daga"
		"guardia_estoque": return "defensa_estoque"
		"guardia_espada": return "defensa_espada"
		"guardia_espada2": return "defensa_espada2"
		"guardia_larga": return "defensa_larga"
		"guardia_maza": return "defensa_maza"
		"guardia_maza2": return "defensa_maza2"
		"guardia_baston": return "defensa_baston"
		"guardia_arco": return "defensa_arco"
		"guardia_ballesta": return "defensa_ballesta"
	return "defensa_1m"


func _con_su_guardia(nombre: String) -> String:
	if JugadorSprites.CapasSdf.es_gesto_nuevo(self, nombre):   # (27/12) un gesto de los personajes nuevos: tal cual
		return nombre
	# 'defensa_N' (el gesto) y, con la postura puesta, la guardia quieta: la defensa de su combinacion.
	var trozos: PackedStringArray = nombre.rsplit("_", true, 1)
	if trozos.size() == 2 and trozos[1].is_valid_int() and (trozos[0] == "defensa"
			or (postura_defensa and trozos[0] in ["guardia", _guardia_propia])):
		return "%s_%s" % [_variante_defensa(), trozos[1]]
	var n: String = _con_su_guardia_base(nombre)
	if not _con_escudo:
		return n
	# "estocada_estoque_3" -> "estocada_estoque_esc_3"
	var partes: PackedStringArray = n.rsplit("_", true, 1)
	if partes.size() == 2 and partes[1].is_valid_int() and _ESTOQUE_CON_ESCUDO.has(partes[0]):
		return "%s_esc_%s" % [partes[0], partes[1]]
	return n


func _con_su_guardia_base(nombre: String) -> String:
	# LA VARITA (26/09): su floritura, con la derecha en la guardia de lo que lleve ('floritura_daga_3'); y el
	# Foco arcano sin baston (el de la varita) tambien es la floritura.
	var pf: PackedStringArray = nombre.rsplit("_", true, 1)
	# LANZAR UN HECHIZO (27/09, CombatFX: la accion es un conjuro): con baston, su conjuro; si no, la floritura
	# (con varita, la varita; sin ella, la mano sola).
	if pf.size() == 2 and pf[1].is_valid_int() and pf[0] == "lanzar":
		if _guardia_propia == "guardia_baston":
			return "conjuro_baston_" + pf[1]
		pf[0] = "floritura"
	if pf.size() == 2 and pf[1].is_valid_int() and (pf[0] == "floritura"
			or (pf[0] == "foco_baston" and _guardia_propia != "guardia_baston")):
		var suf: String = _guardia_propia.substr(7) if _guardia_propia in ["guardia_daga", "guardia_estoque",
			"guardia_espada", "guardia_larga", "guardia_maza"] else ""
		return "floritura%s_%s" % [suf, pf[1]]
	# Y su DESENVAINAR, que acaba en esa guardia (ver PoseJugador._TPosesGuardias._pose_desenvainar_2m / _daga):
	# "guardia_2m" -> "desenvainar_2m", "guardia_daga" -> "desenvainar_daga".
	if _guardia_propia == "":
		return nombre
	# CARGANDO CON ARCO (el Disparo cargado): la pose de carga ('en_alto', CombatTactico._animar) es tensado,
	# aguantando la cuerda en la cara.
	if _guardia_propia == "guardia_arco" and nombre.begins_with("en_alto_"):
		return "tensado_arco_" + nombre.substr(8)
	# EL GOLPE DEL MAPA con arco o ballesta (Player.golpes_jug._arrancar_golpe pide el de dos manos): su disparo.
	if _guardia_propia in ["guardia_arco", "guardia_ballesta"] and nombre.begins_with("golpe_2m_"):
		return ("disparo_arco_" if _guardia_propia == "guardia_arco" else "disparo_ballesta_") + nombre.substr(9)
	if nombre.begins_with("desenvainar"):
		guardia_defensiva = false
	# La DEFENSIVA solo en la quieta ("guardia_N"): andando y corriendo se mueve con la de siempre.
	if guardia_defensiva and _guardia_propia == "guardia_estoque" and nombre.begins_with("guardia_") \
			and nombre.substr(8).is_valid_int():
		return "guardia_estoque_def_" + nombre.substr(8)
	# Con dos espadas, sus golpes: "tajo_espada_izq_3" -> "tajo_espada2_izq_3". Y la espada en la IZQUIERDA con
	# otra cosa en la derecha (daga + espada corta): su golpe con la izquierda solo existe en la de dos.
	var pz: PackedStringArray = nombre.rsplit("_", true, 1)
	if pz.size() == 2 and pz[1].is_valid_int() and _ESPADA_GOLPES.has(pz[0]) \
			and (_guardia_propia == "guardia_espada2" or pz[0].ends_with("_izq")):
			return pz[0].replace("_espada", "_espada2") + "_" + pz[1]
	if pz.size() == 2 and pz[1].is_valid_int() and _MAZA_GOLPES.has(pz[0]) \
			and (_guardia_propia == "guardia_maza2" or pz[0].ends_with("_izq")):
			return pz[0].replace("_maza", "_maza2") + "_" + pz[1]
	var desenv: String = "desenvainar" + _guardia_propia.substr(7)
	if nombre.begins_with("desenvainar_") and not nombre.begins_with(desenv):
		return desenv + "_" + nombre.substr(12)
	if nombre.begins_with("guardia_") and not nombre.begins_with(_guardia_propia):
		return _guardia_propia + "_" + nombre.substr(8)
	return nombre


func _aplicar_anim(nombre: String, reinicia: bool) -> void:
	_anim = nombre
	_fijo = -1
	_fin_emitido = false
	if reinicia:
		_reloj = 0.0
	# Los datos de ritmo salen de la PRIMERA capa que tenga esta animacion. Todas tienen las mismas
	# (se montan de PoseJugador.ANIMS), asi que da igual cual: si alguna no la tuviera, seria un
	# fallo de esa capa y lo canta el validador del horno, no hay que taparlo aqui.
	_fps = 1.0
	_loop = false
	_marcos = 1
	for c in _capas:
		var sf: SpriteFrames = c["nodo"].sprite_frames
		var n: String = _que_anim(sf, nombre)
		if n == "":
			continue
		_fps = maxf(0.001, sf.get_animation_speed(n))
		_loop = sf.get_animation_loop(n)
		_marcos = maxi(1, sf.get_frame_count(n))
		break
	for c in _capas:
		var sf2: SpriteFrames = c["nodo"].sprite_frames
		var n2: String = _que_anim(sf2, nombre)
		if n2 != "":
			c["nodo"].animation = n2
			c["nodo"].visible = true
		else:
			c["nodo"].visible = false
	_ordenar()
	_escribir(0)


# La animacion que de verdad existe en esta capa. 'encaje' y 'muerte' solo se dibujan en UNA
# direccion (en combate al personaje se le ve siempre de frente), asi que si se piden desde otra se
# cae a la _0 -- misma degradacion que ya hace el visor de bichos y que el juego.
func _que_anim(sf: SpriteFrames, nombre: String) -> String:
	if sf == null:
		return ""
	if sf.has_meta(JugadorSprites.CapasSdf.META):   # (27/12) las capas nuevas: sus nombres (capas_sdf.gd)
		return JugadorSprites.CapasSdf.que_anim(sf, nombre)
	# asegurar_anim y no has_animation: las hojas del jugador son PEREZOSAS (cada animacion se monta la primera vez
	# que se pide, ver SpriteLienzo.cargar_horneado). Este es EL sitio por donde pasa toda animacion del muñeco.
	if SpriteLienzo.asegurar_anim(sf, nombre):
		return nombre
	# La anim solo existe en su direccion ANCLA (0 = sur salvo encaje/muerte, que van al norte).
	var base: String = nombre.rsplit("_", true, 1)[0]
	var anc: String = "%s_%d" % [base, PoseJugador.ancla_de(base)]
	return anc if SpriteLienzo.asegurar_anim(sf, anc) else ""


func _process(delta: float) -> void:
	if _capas.is_empty() or _anim == "" or _fijo >= 0:
		return
	_reloj += delta * velocidad
	var i: int = int(_reloj * _fps)
	# SOLO SI CAMBIA EL FOTOGRAMA DE LA ANIMACION (optimizacion 1E, 19/10/2026): van a 8-12 fps y el juego a 60, asi
	# que casi siempre es el mismo, y _escribir repasaba igual todas las capas, el arma en mano, las auras y la cara.
	# Lo que cambie el muñeco desde fuera (montar, imbuicion) pone _escrito = -1 y fuerza la siguiente.
	if _loop:
		i = i % _marcos
		if i != _escrito:
			_escribir(i)
		return
	if i >= _marcos - 1:
		i = _marcos - 1     # las que no repiten se quedan en el ultimo fotograma
		if i != _escrito:
			_escribir(i)
		# SOLO UNA VEZ: sin este guarda, cada fotograma que sigue pasando (la animacion terminada se
		# queda clavada en el ultimo) volveria a emitir. 'finished' DESPUES de escribir, para que
		# quien la escuche vea ya el ultimo fotograma puesto (igual que animation_finished de Godot).
		if not _fin_emitido:
			_fin_emitido = true
			finished.emit()
		return
	if i != _escrito:
		_escribir(i)


var _escrito: int = -1   # el fotograma de la animacion que hay puesto (ver _process)

func _escribir(i: int) -> void:
	_escrito = i
	for c in _capas:
		var s: AnimatedSprite2D = c["nodo"]
		# Solo si CAMBIA (optimizacion 1B, 16/10): esto corre en cada fotograma y la animacion va mas lenta que el juego,
		# asi que casi siempre ya estaba puesto; asignar frame repinta la capa igual. Mismo resultado.
		if s.visible and s.frame != i and i < s.sprite_frames.get_frame_count(s.animation):
			s.frame = i
	# El arma en mano se reordena por fotograma DURANTE LOS GOLPES: el tajo la lleva de detras del
	# cuerpo a delante y _ordenar (frame 0) la dejaba plantada detras todo el rato.
	_reordenar_arma_mano(i)
	# Las auras de la imbuicion, en el mismo fotograma (y detras de todo, con el orden de ahora).
	if _imbue_cod != 0:
		_sincronizar_auras()
	# La cara va enganchada al MISMO contador que las capas, y no a un reloj suyo. Es el punto 1 de
	# la cabecera de este archivo: dos relojes se separan, y aqui separarse significa que tu cara va
	# un fotograma por detras de tu cabeza y flota al andar.
	_recolocar_cara(i)


# El z de las capas 'arma_*_mano_*' para el fotograma i. Misma formula y mismo desempate ('+ k')
# que _ordenar -- solo cambia que aqui el esqueleto es el del fotograma ACTUAL, no el 0. Solo corre
# en los golpes de _BASES_REORDEN_ARMA; fuera de ahi manda lo que dejo _ordenar.
func _reordenar_arma_mano(i: int) -> void:
	var base: String = _base_de(_anim)
	if _idx_arma_mano.is_empty() or not (_BASES_REORDEN_ARMA.has(base) or PoseJugador.FAENAS.has(base)
			or _BASES_ARMA_DELANTE.has(base) or _BASES_DISTANCIA.has(base)):
		return
	var esq: Dictionary = _esqueleto_de(base, i, _dir_de(_anim))
	# EL HACHAZO A DOS MANOS, EN LA DESCARGA, SE FUERZA DELANTE. El golpe empuja la empuñadura
	# hacia +Y ("hacia donde mira" el cuerpo): mirando al sur eso es "hacia la camara" y se ve solo;
	# mirando al norte ese mismo "hacia delante" es "lejos de la camara" -- oclusion geometrica de
	# verdad, no un fallo de este reordenado (profundidad sale con el signo exactamente cambiado).
	# Y al norte es donde MAS se pega en combate (el enemigo esta arriba), asi que en vez de dejar
	# que desaparezca entera se le pone un minimo hacia delante a partir de la descarga (mitad
	# tardia de los fotogramas: el windup se queda con su profundidad real, recogido detras del
	# hombro tiene que poder ocultarse igual que al sur).
	# (24/09) YA NO SE FUERZA en los golpes: pintada encima de todo se veia el arma SOBRE el personaje al
	# pegar hacia el norte (lo vio el jefe). Ahora esos golpes caen a su derecha (rumbo) y se ven solos.
	var forzar: bool = false
	# LAS FAENAS, SIEMPRE DELANTE. Se agarran por el centro del cuerpo (las dos manos juntas, x = 0),
	# asi que su profundidad cae en el mismo plano que la cabeza y el redondeo decidia: alzado, el pico
	# se iba detras del pelo y no se veia subir. En una faena la herramienta ES lo que se mira.
	if PoseJugador.FAENAS.has(base):
		forzar = true
	for k in _idx_arma_mano:
		var c: Dictionary = _capas[k]
		var prof: float = PoseJugador._TProyeccion.profundidad(esq, c["ancla"])
		# A DOS MANOS SE MIDE EL MEDIO DEL ARMA, no el agarre: apoyada en el hombro las manos quedan delante
		# del pecho y el mango asoma por detras (de espaldas, hacia la camara), y por el agarre se pintaba
		# detras del cuerpo y no se veia.
		if _BASES_ARMA_DELANTE.has(base):
			var ag: Dictionary = PoseJugador._TProyeccion.agarre_arma(esq, 2, "mano")
			prof = PoseJugador._TProyeccion.profundidad_de(esq, (ag["empunadura"] as Vector3) + (ag["eje"] as Vector3) * 26.0)
		# DELANTE DE VERDAD, DELANTE DE TODO: si el agarre esta del lado de la camara, el arma se pinta por
		# encima del cuerpo y del pelo (con su profundidad pura quedaba detras del torso, cuyo z es fijo, y
		# al sur el tajo desaparecia). Si esta del otro lado, se queda detras: es donde esta.
		if prof > 1.0 and _BASES_ARMA_DELANTE.has(base):
			prof = maxf(prof, 40.0)
		if _BASES_DISTANCIA.has(base):
			var tipo_d: String = "arco" if String(c["clave"]).begins_with("arma_arco_") else "ballesta"
			prof = PoseJugador._TProyeccion.profundidad_de(esq, ArcoSprites.centro(esq, tipo_d))
			if prof > 1.0:
				prof = maxf(prof, 40.0)
		if forzar:
			# NO BASTA CON "delante del cuerpo": mirando al norte el pelo que cuelga TAMBIEN se pone
			# delante (te tapa la espalda, JugadorSprites.Z_CUELGA_DELANTE = 2046 -- correcto, es tu
			# espalda). Un empujon pequeño (prof ~ pocas unidades, z de unos pocos cientos) dejaba el
			# arma detras del pelo igual. 40 da z ~2560: por delante de TODO menos la cara (2048, que
			# aqui no se dibuja -- de espaldas no hay cara), y lejos del tope de Godot (+-4096).
			prof = maxf(prof, 40.0)
		c["zp"] = int(round(prof * 4.0)) * 16 + k
	_compactar_z()


# ============================================================
#  LA PROFUNDIDAD
# ============================================================
# Ordena las capas segun donde caiga su punto de anclaje una vez girado por la direccion. Lo que
# queda detras del cuerpo se dibuja detras, y lo que queda delante, delante.
#
# Se recalcula al CAMBIAR DE ANIMACION y no fotograma a fotograma, y eso es a proposito: dentro de
# una animacion la direccion no cambia, que es lo unico que decide de verdad este orden. Los brazos
# se mueven, si, pero un escudo no se pasa al otro lado del cuerpo a mitad de un paso -- y hacerlo
# por fotograma haria PARPADEAR el orden en las poses en las que el anclaje cruza el eje.
func _ordenar() -> void:
	if _capas.is_empty() or _anim == "":
		return
	var d: int = _dir_de(_anim)
	var esq: Dictionary = PoseJugador.esqueleto(_base_de(_anim), 0, d, 1.0)
	for i in _capas.size():
		var c: Dictionary = _capas[i]
		# CAPA CON Z PROPIO: no entra en el reparto.
		#
		# LO LLEVAN TODAS LAS QUE VISTEN EL EJE DEL CUERPO -- el propio cuerpo, la ropa, el pelo y la
		# cara --, y esto costo un fallo que solo se veia ANDANDO: la camisa desaparecia de espaldas.
		# El ancla del torso esta en x=0, y=0, asi que su profundidad es cero... hasta que la pose
		# INCLINA el tronco sobre la cadera y lo mueve dos decimas. De espaldas esas dos decimas son
		# negativas, y 'round(-0,88) x 16' las convierte en z = -14: la camisa se iba DEBAJO del
		# cuerpo y este la tapaba entera. Quieto no pasaba porque el idle inclina cuatro veces menos
		# y el redondeo lo devolvia a cero.
		#
		# La regla que sale de ahi: si una pieza va SIEMPRE delante o SIEMPRE detras, su z se escribe;
		# la formula de abajo es solo para lo que de verdad cruza al otro lado del cuerpo al girar
		# (una mano, un escudo), que son piezas bien separadas del eje.
		#
		# Y SI ADEMAS TRAE 'z_atras', ES UNA CAPA DE DOS POSICIONES: delante del cuerpo o detras, segun
		# de que lado caiga su ancla. Es lo que necesita el pelo que CUELGA -- una melena va por la
		# espalda cuando miras de frente y por encima cuando miras de espaldas --, y no se resuelve con
		# la formula de abajo por un motivo practico: la nuca esta a diez unidades del eje, asi que
		# 'prof x 4 x 16' daria z de +-600, y estas capas van en z ABSOLUTO (ver _ready). Un -600 se
		# cuela por debajo del suelo del piso, que va a z_index -1.
		if c.has("z"):
			var z: int = int(c["z"])
			if c.has("z_atras"):
				z = z if PoseJugador._TProyeccion.profundidad(esq, c["ancla"]) > 0.0 else int(c["z_atras"])
			c["zp"] = z
			continue
		var prof: float = PoseJugador._TProyeccion.profundidad(esq, c["ancla"])
		# El orden de la lista (JugadorSprites.CAPAS) sigue mandando entre capas que estan a la
		# misma profundidad: el peto va SIEMPRE por encima del torso, este donde este. La
		# profundidad solo desempata delante/detras del cuerpo, que es lo que cambia al girar.
		c["zp"] = int(round(prof * 4.0)) * 16 + i
	# La cara va por encima de TODO el cuerpo y no entra en el reparto por profundidad. No es un
	# atajo: la cabeza esta casi en el eje del personaje, asi que su profundidad es casi cero y el
	# orden lo decidiria el redondeo -- se te veria la cara por detras de tu propia cabeza en unas
	# direcciones y no en otras. Quien decide si se te ve la cara es CARA_DIRS, que mira la
	# direccion y no el redondeo (ver '_recolocar_cara'); una vez decidido que se ve, se ve entera.
	# 2048 y no un numero enorme: Godot solo acepta z_index entre -4096 y 4096, y pasarse no lo
	# recorta -- lo rechaza con un error y deja el z_index ANTERIOR, o sea que la cara acaba
	# ordenandose por donde estuviera. Las capas del cuerpo se reparten en unos pocos cientos
	# (profundidad x 4 x 16), asi que esto queda muy por encima de todas con sitio de sobra.
	# LA CARA entra en el reparto de _compactar_z con z = Z_CUELGA_DELANTE - 1: por encima de los rasgos dibujados
	# (JugadorSprites.Z_CARA; si llevas foto los rasgos ni se montan, pero el orden tiene que ser correcto igualmente) y
	# POR DEBAJO DEL PELO (18/09/2026, pedido por el usuario). Antes iba por ENCIMA de todo (Z_CARA + 1) y por eso se
	# leia como una pegatina: un disco con tu foto pegado sobre la cabeza, tapando el flequillo. Ahora va por debajo del
	# casquete (2047) y del pelo que cuelga por delante (2046), asi que lo que queda a la vista es EXACTAMENTE la piel de
	# la cara -- la misma franja donde se dibujan los ojos y la boca cuando no llevas foto.
	_compactar_z()


# LAS CAPAS NUMERADAS DE 2 EN ADELANTE (09/10, el 22: personajes que se pisan). Lo de arriba calcula el z de cada capa
# como siempre ('zp': profundidad x 4 x 16, o el suyo escrito, hasta ~2560) y aqui se ORDENAN y se numeran seguidas,
# respetando empates (mismo zp = mismo z, y manda el orden del arbol, como antes). Asi el muñeco entero cabe en su
# BANDA (Game.BANDA_MUNECO) y Game lo ordena por altura con los demas. El 0 y el 1 quedan para el aura (_z_auras).
const Z_PRIMERA_CAPA := 2

func _compactar_z() -> void:
	var orden: Array = []
	for i in _capas.size():
		orden.append([int(_capas[i].get("zp", 0)), i, _capas[i]["nodo"]])
	if _cara != null:
		orden.append([JugadorSprites.Z_CUELGA_DELANTE - 1, _capas.size(), _cara])
	orden.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var z: int = Z_PRIMERA_CAPA
	for j in orden.size():
		if j > 0 and int(orden[j][0]) != int(orden[j - 1][0]):
			z += 1
		var n: CanvasItem = orden[j][2]
		if is_instance_valid(n) and n.z_index != z:
			n.z_index = z


func _base_de(nombre: String) -> String:
	return nombre.rsplit("_", true, 1)[0]


func _dir_de(nombre: String) -> int:
	var p: PackedStringArray = nombre.rsplit("_", true, 1)
	return int(p[1]) if p.size() > 1 else 0


# ============================================================
#  RESPALDO
# ============================================================
# ¿Se ha podido montar? Si las capas no estan horneadas y algo falla al dibujarlas, quien llame a
# esto se queda con su ColorRect de siempre en vez de con un personaje invisible. Es la misma red
# que tiene enemy.gd cuando un bicho no tiene generador.
func hay_dibujo() -> bool:
	return not _capas.is_empty() and _capas[0]["nodo"].sprite_frames != null
