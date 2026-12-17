# ============================================================
#  dungeon_floor.gd
#  Nodo raiz del PISO de la mazmorra. Hace dos trabajos:
#
#  1) LEVANTA EL PISO: lo traza con DungeonGenerator (semilla derivada de la profundidad:
#     el mismo piso da siempre el mismo mapa, y al bajar sale otro), construye la
#     geometria fusionando celdas en tramos, y coloca jugador, puerta y escalera.
#
#  2) HACE DE SPAWNER DEL PISO: crea una SpawnZone por sala y por pasillo (las paredes de
#     cada zona paren monstruos) y lleva la contabilidad GLOBAL: cuantos bichos vivos
#     aguanta el piso, a quien se recicla cuando esta lleno, y a quien se le congela la IA
#     por estar lejisimos.
#
#  El piso NO toca la dificultad: el escalado por profundidad ya lo llevan
#  Game.enemy_floor_stat_factor y Game.enemy_ability_sum_band. Aqui solo se decide la
#  FORMA del piso y QUE bicho nace y DONDE.
# ============================================================

extends Node2D
class_name DungeonFloor

# --- Tamaño del piso (en CELDAS de 32 px) ---
# 100x60 = 3200x1920 px. La sala unica de antes eran 440x260: esto es ~54 veces mas.
@export var ancho_celdas: int = 100
@export var alto_celdas: int = 60
@export var max_salas: int = 14
# (07/12, el jefe) EL LAGO NO SALE EN TODOS LOS PISOS: en cada uno, con esta probabilidad (de la semilla) y nunca en dos seguidos.
@export var lago_prob: float = 0.35
@export var sala_min: Vector2i = Vector2i(8, 6)
@export var sala_max: Vector2i = Vector2i(18, 12)
# Pasillo de 3 celdas (96 px) = cabeis tu y un bicho, y puedes esquivarlo. A 1 celda el
# pasillo mide justo lo que tu, y solo se avanza rozando la pared.
@export var ancho_pasillo: int = 4   # 09/10, el jefe: "de base los pasillos un bloque mas anchos" (era 3)

# Semilla del piso 1. Los siguientes la derivan de esta (ver _semilla_del_piso).
@export var semilla_base: int = 20260712

# --- QUE pare la mazmorra: la tabla del piso (familias -> variantes) ---
@export var spawn_table: SpawnTable

# --- QUE SE RECOLECTA en el piso ---
# Las PLANTAS crecen en los PASILLOS (las pisas de camino a cualquier sitio: es el botin
# del transito). Las VETAS estan en las SALAS LEJANAS, y nunca en la de entrada ni en la de
# la escalera de bajar: picar tiene que costarte meterte en la mazmorra, no ser un peaje que
# pagas de paso. Los .tres van como valor por defecto para no tener que tocar la escena.
@export var tabla_vetas: MaterialTable = preload("res://resources/world/vetas.tres")
@export var tabla_plantas: MaterialTable = preload("res://resources/world/plantas.tres")
# Las ENREDADERAS (madera) trepan por la pared del PASILLO: se reparten como las plantas, y
# _ocupada ya impide que nazcan las dos en la misma celda.
@export var tabla_maderas: MaterialTable = preload("res://resources/world/maderas.tres")
# Los PECES del charco (ver _elegir_estanque). Misma clase de tabla que las otras tres, pero no se
# reparte por celdas: el estanque entero hace su tirada por cada pez que nada dentro.
@export var tabla_peces: MaterialTable = preload("res://resources/world/peces.tres")
# La DESPENSA de la mazmorra: la SAL se pica en las salas (es roca, va con las vetas) y los
# SILVESTRES se cortan en los pasillos (van con las plantas). Tienen tabla y cupo PROPIOS a
# proposito: si compartieran los de la forja, cada cebolla seria un mineral que no sale.
@export var tabla_sal: MaterialTable = preload("res://resources/world/sal.tres")
@export var tabla_silvestres: MaterialTable = preload("res://resources/world/silvestres.tres")
# El CARBON: tabla y cupo propios por lo mismo que la despensa. Es roca (se pica con el pico y va
# con el minijuego de mineria), pero si saliera de la tabla de vetas cada carbon seria un mineral
# de forjar que no sale -- y desde que la mazmorra esta a oscuras el carbon no es un extra: es con
# lo que se ve.
@export var tabla_carbon: MaterialTable = preload("res://resources/world/carbon.tres")
# Cuantas celdas de pasillo por planta, y cuantas plantas aguanta un pasillo.
@export var celdas_por_planta: int = 18
@export var max_plantas_pasillo: int = 3
# Vetas por sala elegida (se tira entre estos dos).
@export var vetas_min_sala: int = 1
@export var vetas_max_sala: int = 2
# TOPE por piso. Es lo que de verdad manda: los numeros de arriba son la forma del reparto
# (donde caen), esto es CUANTAS hay. En el PISO 1. Ver escalar_con_el_piso().
# Densidad subida a 8 (era 5): con el respawn por tiempo ya no es farmeo infinito (picar uno no
# hace aparecer otro; el que picas tarda RESPAWN_SEGUNDOS de juego en volver), asi que puede
# haber mas nodos a la vista sin romper la economia.
@export var max_vetas_piso: int = 8
@export var max_plantas_piso: int = 8
@export var max_madera_piso: int = 8
# La DESPENSA va con CUPO FIJO (se tira entre el minimo y el maximo) y NO pasa por
# escalar_con_el_piso: un cupo de 1-2 escalado con el area se pone en seis en un piso grande, y lo
# que se quiere es justo lo contrario —que la comida sea contada y haya que bajar a por ella—.
# Con el respawn lento (10 min), un piso da como mucho estas piezas por vuelta.
@export var sal_min_piso: int = 1
@export var sal_max_piso: int = 2
@export var silvestres_min_piso: int = 2
@export var silvestres_max_piso: int = 3
# El carbon va igual: contado. Dos por piso como mucho, con el respawn lento de la despensa. Es
# lo que obliga a bajar con el deposito hecho en vez de vivir del carbon que encuentres.
@export var carbon_min_piso: int = 1
@export var carbon_max_piso: int = 2
# EL JEFE ESTA NACIENDO: su aviso tiembla en el suelo y todavia no hay bicho. Hace falta porque
# _repoblar_boss late cada 2 s y el aviso dura 2.6: sin esto arrancaria un segundo temblor -y un
# segundo jefe- en mitad del primero, ya que la comprobacion de "¿hay uno de pie?" mira el grupo
# "enemy" y ahi aun no hay nadie.
var _boss_naciendo: bool = false

# --- RITMO de los partos (segundos). Franja ANCHA y LENTA a proposito: ver spawn_zone.gd ---
# DOBLADOS (eran 25-70): con el aforo de la sala, los pasillos que desembocan en ella y los partos
# encima, la mazmorra abrumaba -- entre pelear, extraer el cristal y moverte no habia hueco para
# respirar. Es el ritmo del PISO 1: baja con la profundidad (ver _factor_spawn_piso).
@export var intervalo_min: float = 50.0
@export var intervalo_max: float = 140.0

# --- Topes de poblacion ---
# Vivos que aguanta el piso ENTERO EN EL PISO 1. Toda la mazmorra pare a la vez, asi que sin
# este tope el mapa se llenaria hasta reventar el rendimiento. NO se usa a pelo: se escala
# con la profundidad (ver max_vivos()), porque los pisos van a ir creciendo al bajar.
@export var max_vivos_piso: int = 20
# Vivos por zona: se derivan del AREA (celdas / esto), acotados por los maximos de abajo.
# OJO al contar: los pasillos que desembocan en una sala tienen SUS bichos, y desde dentro
# de la sala parecen suyos. Una sala a tope (3) con dos bocas de pasillo (1 cada una) ya se
# ve como 5 bichos encima. Por eso los topes son bajos: lo que cuenta es lo que VES junto.
@export var celdas_por_bicho: int = 40
@export var max_vivos_sala: int = 3
@export var max_vivos_pasillo: int = 1

# Que fraccion del aforo de cada zona ya esta poblada AL ENTRAR al piso. Una mazmorra
# tiene bichos deambulando cuando llegas; los partos son el goteo que viene despues. A 0
# entrarias a un piso vacio y en silencio durante el primer intervalo entero. Ni vacia ni
# a reventar: la mazmorra se nota habitada, y aun queda hueco para que las paredes paran.
@export_range(0.0, 1.0) var poblacion_inicial: float = 0.6

# La sala DONDE APARECES nace LIMPIA: nada de abrir la puerta y encontrarte tres esperandote.
# Sus paredes siguen pariendo con el tiempo, asi que no es un refugio eterno: es un respiro para
# orientarte y decidir por donde sales. OJO: es la sala en la que aterrizas DE VERDAD, que no
# siempre es la boca del piso (por el atajo o subiendo apareces en el fondo); ver _zona_aterrizaje.
@export var entrada_despejada: bool = true

# --- Distancias (px) ---
# Mas lejos de esto, a un enemigo se le apaga la IA (no lo ves: no hace falta simularlo).
# (03/12) NO BAJARLO a 800 aunque la camara vea solo ~510 px: los de 800-1400 px HACEN cosas que se notan (vienen a
# comerse los cristales que sueltas, huyen asustados...). Probado: prueba_comer_cristales falla con 800.
@export var dist_congelar: float = 1400.0
# Al tope global, se RECICLA (despawnea) al vivo mas lejano para que la sala donde estas
# pueda seguir pariendo. Solo si esta MAS lejos que esto: nunca se borra algo que puedas ver.
@export var dist_reciclar: float = 2000.0

# --- Colores placeholder (el pase visual va al final) ---
@export var color_suelo: Color = Color(0.16, 0.15, 0.19)
@export var color_roca: Color = Color(0.06, 0.06, 0.08)
@export var color_muro: Color = Color(0.34, 0.32, 0.40)

# La puerta de vuelta al pueblo (ya montada en la escena). Va por NodePath y no por grupo:
# el grupo lo añade door.gd en su _ready, que puede correr DESPUES que el nuestro.
@export var puerta_pueblo: NodePath

# LA SALA DEL JEFE, en los pisos que tienen uno: una vez y media el lado de la sala normal mas
# grande del piso (o sea, algo mas del doble de superficie), y con los pasillos que la conectan una
# celda mas anchos que los del resto del piso (eso lo hace el generador, ver sala_jefe_mult). Es
# terreno, no adorno: la sala se lee como suya antes de verle.
const SALA_JEFE_MULT := 1.5


const _Trozos := preload("res://scripts/world/piso/a_trozos.gd")   # (17/12) montar repartido entre fotogramas

var gen: DungeonGenerator = null

var _enemy_scene: PackedScene = preload("res://scenes/actors/enemy/enemy.tscn")

# --- BOSS del piso (si lo hay) ---
# Donde van la bajada y la salida al pueblo, y si ya estan puestas. En un piso con boss SIN
# matar no se colocan: el piso es un callejon hasta que cae.
var _salida_pos: Vector2 = Vector2.INF
var _salidas_puestas: bool = false
# Zona (sala) que ocupa el boss: no pare bichos. Nadie le hace de escolta.
var _sala_boss: int = -1
# Donde se planta el jefe de este piso (INF = este piso no tiene). Se guarda porque tambien se usa
# EN CALIENTE: si su reloj cumple mientras estas dentro, renace ahi mismo (ver _repoblar_boss).
var _boss_pos: Vector2 = Vector2.INF
# Zona en la que ATERRIZA el jugador al construirse el piso. La fija _colocar_actores (que es
# quien decide donde apareces) y la lee _crear_zonas para no poblarla. NO se puede dar por hecho
# que sea la boca: por el atajo, o subiendo, apareces en el FONDO.
var _zona_aterrizaje: int = -1
# SALAS SEGURAS: las de las PUERTAS del piso (la boca -puerta al pueblo o escalera de subir- y el
# fondo -bajada y, en los pisos de jefe, la salida al pueblo-). No se les crea zona de spawn, asi
# que ni entran en la poblacion inicial, ni sus paredes paren, ni las eligen los brotes, ni nadie
# migra a ellas (todo eso pasa por _zonas; ver _crear_zonas). Es el mismo mecanismo que la sala
# del boss.
#
# Lo que NO son es invulnerabilidad: el bicho que ya te esta PERSIGUIENDO entra detras de ti. Huir
# a la escalera sigue siendo huir. Es la diferencia con _zona_aterrizaje, que solo se salta la
# poblacion inicial (esa sala sigue pariendo mientras la cruzas).
var _zonas_seguras: Array[int] = []

# ZONA DEL ESTANQUE: la sala que lleva el charco de pescar. -1 = este piso no tiene (solo pasa si
# el trazado se queda sin salas candidatas).
#
# ES ZONA SEGURA, como las de las puertas: no se le crea zona, asi que no pare, no brota y no
# recibe migraciones. Antes solo pariía mas despacio (x2.5), y en la practica no bastaba: sacar un
# pez lleva su rato, y con dos personas pescando la sala acababa llena igual. Pescar sigue teniendo
# riesgo -el bicho que YA te persigue entra detras de ti- pero deja de ser una tirada de dados.
# Ver _zonas_seguras y celda_en_estanque().
var _zona_estanque: int = -1
var _celda_estanque: Vector2i = Vector2i.MAX

var _geo: Node2D = null      # toda la geometria del piso (se tira entera al regenerar)
var _zonas: Node2D = null    # todas las SpawnZone
var _t_barrido: float = 0.0  # acumulador del barrido de congelado

# CELDAS ya recolectadas de este piso VIVO (celda -> sello de tiempo). Lo unico que hace falta recordar
# de la recoleccion: DONDE estaba cada veta y de que era ya lo decide la semilla, asi que basta con
# saber cuales YA NO estan. Lo agotado del mundo lo lleva Net.recoleccion (celda_agotada_sesion); esto
# es la copia de este piso, la que lee la libreta del mapa (agotados_vivos).
var _agotados: Dictionary = {}

# QUE profundidad esta construida ahora mismo. NO se puede usar Game.current_floor para
# guardar el estado al salir: cuando el piso se regenera, current_floor YA vale el piso
# NUEVO (lo sube Game.menus_juego._cambiar_piso antes de llamarnos), y guardariamos los bichos del piso
# viejo bajo el numero del nuevo -> te los encontrarias esperandote abajo.
var _piso_construido: int = 0

const BARRIDO_CADA := 0.5


# LOS TEMAS (03/12): cada cosa en su archivo de scripts/world/piso/. LO NUEVO VA EN SU TEMA, no aqui.
const _TEscalaPiso = preload("res://scripts/world/piso/escala_piso.gd")
var escala_piso: _TEscalaPiso = _TEscalaPiso.new(self)   # lo que crece con el piso
const _TGeometria = preload("res://scripts/world/piso/geometria.gd")
var geometria: _TGeometria = _TGeometria.new(self)   # el trazado
const _TActores = preload("res://scripts/world/piso/actores.gd")
var actores: _TActores = _TActores.new(self)   # actores y jefe
const _TEstanqueRecolectables = preload("res://scripts/world/piso/estanque_recolectables.gd")
var estanque_recolectables: _TEstanqueRecolectables = _TEstanqueRecolectables.new(self)   # estanque y recolectables
const _TSalonJefe = preload("res://scripts/world/piso/salon_jefe.gd")
var salon_jefe: _TSalonJefe = _TSalonJefe.new(self)   # la sala del jefe
const _TZonasPiso = preload("res://scripts/world/piso/zonas_piso.gd")
var zonas_piso: _TZonasPiso = _TZonasPiso.new(self)   # zonas
const _TMemoriaPiso = preload("res://scripts/world/piso/memoria_piso.gd")
var memoria_piso: _TMemoriaPiso = _TMemoriaPiso.new(self)   # guardar y restaurar el piso
const _TPoblacion = preload("res://scripts/world/piso/poblacion.gd")
var poblacion: _TPoblacion = _TPoblacion.new(self)   # poblacion
const _TLejanos = preload("res://scripts/world/piso/lejanos.gd")
var lejanos: _TLejanos = _TLejanos.new(self)   # los lejanos y los cadaveres
const _TDepurarPiso = preload("res://scripts/world/piso/depurar_piso.gd")
var depurar_piso: _TDepurarPiso = _TDepurarPiso.new(self)   # de desarrollo
const _TAvisosPiso = preload("res://scripts/world/piso/avisos_piso.gd")
var avisos_piso: _TAvisosPiso = _TAvisosPiso.new(self)   # celdas y avisos
# <<< FIN DE LOS TEMAS >>>


func _ready() -> void:
	add_to_group("dungeon_floor")  # asi Game.menus_juego._cambiar_piso nos encuentra
	z_index = -1                   # el piso se dibuja por detras del jugador y de los bichos

	# SIN PARTIDA no hay mazmorra que construir. Pasa al ejecutar ESTA escena a pelo desde el
	# editor (F6 / "ejecutar escena actual" con main.tscn abierta): te saltas el menu, no se crea
	# ni se carga nada, y acababas dentro de una mazmorra sin personaje y con el mundo sin semilla.
	# El juego de verdad (F5) arranca en main_menu y nunca pasa por aqui sin partida.
	if not Game.hay_partida():
		push_warning("[mazmorra] no hay partida cargada: al menu principal")
		call_deferred("_al_menu_principal")   # diferido: no se cambia de escena desde un _ready
		return

	await _montar()
	await Game.en_pelea.precalentar_pelea()  # lo que pagaba la primera pelea, ahora tapado por la pantalla de carga
	Cargando.piso_montado()   # la pantalla de carga se va cuando el piso va fluido (ver Cargando)


func _al_menu_principal() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


# Vuelve a trazar el piso ENTERO (lo llama Game.menus_juego._cambiar_piso). Sin recargar la escena: el
# jugador, su HUD y sus menus siguen vivos. Lo del piso viejo (bichos, cadaveres y lo que
# hubiera por el suelo) se queda atras: bajas con lo que llevas encima.
func regenerar(por_la_bajada: bool = false) -> void:
	_limpiar()
	await _montar(por_la_bajada)
	Cargando.piso_montado()
	var player := PisoVivo.primero_de(self, &"player")
	if player != null and player.has_method("bloquear_interaccion"):
		player.bloquear_interaccion()  # bajar es pulsar F: que no dispare nada al aterrizar


# Con la pantalla tapada, a trozos y con la escena PARADA (nadie mira un piso a medias); si no, de golpe, como siempre.
func _montar(por_la_bajada: bool = false) -> void:
	_Trozos.activo = Cargando.tapando_piso()
	var escena: Node = get_parent()
	var a_trozos: bool = _Trozos.activo
	if a_trozos:
		escena.process_mode = Node.PROCESS_MODE_DISABLED
	await _construir(por_la_bajada)
	if a_trozos:
		await get_tree().process_frame   # lo que se dejo en diferido
		escena.process_mode = Node.PROCESS_MODE_INHERIT
	_Trozos.activo = false


func _limpiar() -> void:
	memoria_piso._guardar_estado()   # ANTES de tirar nada: el piso que dejas se queda como lo dejas
	for grupo in ["enemy", "corpse", "pickup", "recolectable"]:
		for n in PisoVivo.nodos_de(self, grupo):
			if not is_instance_valid(n):
				continue
			# SACARLOS DEL GRUPO YA, no solo liberarlos: queue_free() no borra al instante
			# (lo hace al final del frame), asi que los bichos del piso viejo seguian
			# contando como vivos cuando el piso nuevo se poblaba -> el tope global se daba
			# por lleno y el piso 2 nacia VACIO.
			n.remove_from_group(grupo)
			n.queue_free()
	if _geo != null:
		_geo.queue_free()
		_geo = null
	if _zonas != null:
		_zonas.queue_free()
		_zonas = null


func _construir(por_la_bajada: bool = false) -> void:
	# El numero de piso PARA LA RED (1000 en la arena): con el se registran los enemigos y se guarda la
	# foto. La fuerza de los enemigos sigue saliendo de Game.current_floor. Ver Game.reloj_pisos.PISO_ARENA.
	_piso_construido = _piso_red()
	# Estado del boss: se recalcula en cada piso (las salidas se colocan mas abajo, y la sala
	# del boss se decide al colocarlo).
	_salida_pos = Vector2.INF
	_salidas_puestas = false
	_sala_boss = -1
	_boss_pos = Vector2.INF
	# Un aviso a medias del piso anterior no puede dejar el candado puesto: su await comprueba el
	# piso y se va sin plantar nada, pero sin esto _repoblar_boss se quedaria mudo aqui para siempre.
	_boss_naciendo = false
	# EL REGISTRO DE OBRAS ES DE ESTE PISO. Sin vaciarlo, el piso nuevo hereda las celdas que estaban
	# rotas en el anterior -- mismas coordenadas, otro mapa -- y esas paredes no vuelven a parir nunca
	# ni pueden temblar. Los avisos viejos ya se han ido con la geometria.
	_celdas_rotas.clear()
	# El cartel cuelga del PADRE del piso (ver _refrescar_cartel_boss), asi que no se lo lleva el
	# desmontaje: hay que tirarlo a mano o el del piso 6 seguiria plantado en el 7.
	if _boss_cartel != null and is_instance_valid(_boss_cartel):
		_boss_cartel.queue_free()
	_boss_cartel = null
	_zona_aterrizaje = -1
	_zonas_seguras.clear()
	_zona_estanque = -1
	_celda_estanque = Vector2i.MAX
	if _es_arena():
		_construir_arena()
		return
	gen = DungeonGenerator.new()
	# El tamaño del @export es el del piso 1; abajo el mapa crece (ver AREA_GROWTH).
	var fl: float = escala_piso._factor_lineal_piso() * DungeonGenerator.escala_cueva()
	var w: int = roundi(float(ancho_celdas) * fl)
	var h: int = roundi(float(alto_celdas) * fl)
	var salas: int = roundi(float(max_salas) * escala_piso._factor_area_piso())
	if _piso_construido > 1:
		print("[mazmorra] piso %d: %dx%d celdas · %d salas (x%.2f area) · pasillos de %d" % [
			_piso_construido, w, h, salas, escala_piso._factor_area_piso(), escala_piso._ancho_pasillo_piso()])
	# Los pasillos se ensanchan con la profundidad (ver _ancho_pasillo_piso) y la sala minima sube
	# con ellos para que una sala nunca se confunda con un tunel.
	var ancho_pas: int = escala_piso._ancho_pasillo_piso()
	# Y si el piso tiene JEFE, se le reserva su sala (mas grande, con los accesos mas anchos). El
	# minimo de sala se mide entonces contra el pasillo MAS ANCHO del piso -el suyo, ancho_pas+1-, o
	# en los pisos hondos la sala mas pequeña se confundiria con el camino a su puerta.
	var jefe: bool = Game.reloj_jefes.BOSSES.has(_piso_construido)
	var pas_max: int = ancho_pas + (1 if jefe else 0)
	var nuevo: DungeonGenerator = gen
	await _Trozos.aparte(nuevo.generar.bind(w, h, geometria._semilla_del_piso(),
		salas, escala_piso._sala_min_piso(pas_max), sala_max, ancho_pas,
		SALA_JEFE_MULT if jefe else 0.0))
	# Las columnas de piedra van AQUI, pegadas al generador y antes que todo lo demas: convierten
	# celdas en roca, y la geometria, la colision, la vision y las zonas de spawn se construyen
	# despues leyendo esa rejilla. Puestas mas tarde, cada uno de esos sistemas tendria que
	# enterarse por su cuenta.
	await actores._sembrar_formaciones()
	await _Trozos.pausa()
	await _TAmbiente.sembrar(self)   # (08/12) los objetos GRANDES de ambientacion: chocan como las formaciones (piso/ambiente.gd)
	preload("res://scripts/world/piso/ruinas_ambiente.gd").sembrar(self)   # (09/12) y los de las ruinas

	# Se arranca en limpio: lo agotado del mundo lo trae Net al construir (celda_agotada_sesion), y los
	# nonces igual (nonce_celda_sesion).
	_agotados = {}

	await _Trozos.pausa()
	await geometria._construir_geometria()
	await _Trozos.pausa()
	actores._colocar_actores(por_la_bajada)
	await _Trozos.pausa()
	# ANTES de _crear_zonas y DESPUES de _colocar_actores, y no es casualidad: necesita saber ya cual
	# es la sala del jefe (la decide _colocar_boss, dentro de _colocar_actores) para no ponerle un
	# charco al minotauro, y _crear_zonas necesita saber ya cual es la del estanque para frenarle el
	# ritmo de partos.
	estanque_recolectables._elegir_estanque()
	# DESPUES del estanque a proposito: el riachuelo tiene que saber donde esta el lago para poder
	# desembocar en el (ver Decorado._trazar_agua).
	await geometria._decorar()
	await _Trozos.pausa()
	geometria._apagar_la_luz()
	await _Trozos.pausa()
	await zonas_piso._crear_zonas()
	# DIFERIDO, por lo mismo que poblar() (ver _crear_zonas): al construir el piso desde
	# _ready, el nodo padre (Main) aun esta montando sus hijos y Godot RECHAZA cualquier
	# add_child. Las vetas y las plantas se creaban, se contaban en el log... y no entraban
	# en la escena: un piso entero sin un solo mineral a la vista.
	if _Trozos.activo:
		await get_tree().process_frame   # (aqui el arbol ya esta montado)
		await estanque_recolectables._colocar_recolectables()
	else:
		estanque_recolectables.call_deferred("_colocar_recolectables")

	print("[mazmorra] piso ", _numero(), " | semilla ", gen.semilla,
		" | ", gen.salas.size(), " salas, ", gen.zonas.size(), " zonas",
		" | ", gen.ancho, "x", gen.alto, " celdas")
	if spawn_table != null:
		print("[mazmorra] paren las paredes: ", spawn_table.resumen(_numero()))
	else:
		push_warning("[mazmorra] el piso no tiene tabla de spawns: no va a parir nada")


# ------------------------------------------------------------
#  LA ARENA DE PRUEBAS: una sala grande, luz encendida y nada mas
#  Sin zonas (no pare nada: los enemigos los pone el spawner), sin recolectables, sin charco, sin
#  decorado ni oscuridad, sin escaleras. La puerta al pueblo, abajo en el centro.
# ------------------------------------------------------------
const ARENA_SALA := Vector2i(44, 30)

func _construir_arena() -> void:
	gen = DungeonGenerator.new()
	gen.generar_arena(ARENA_SALA)
	_agotados = {}
	_celdas_formacion.clear()   # las del piso de antes no son de aqui
	_es_formacion.clear()
	_celdas_flor.clear()
	geometria._construir_geometria()
	var celda: float = float(DungeonGenerator.CELDA)
	var sala: Rect2i = gen.salas[0]
	# EL PORTON, en la pared de ABAJO y en el centro: se entra por el porton NORTE del pueblo, asi que se
	# llega por el sur de la sala y por ahi se vuelve (lo pidio el usuario; antes estaba arriba y se salia
	# "hacia delante"). Un tramo de muralla de 7 casillas tapando las tres filas de roca de debajo de la
	# sala (MurallaSprites.sur), con el porton en medio; la F, en la ultima fila de suelo, justo delante.
	var cx: int = sala.get_center().x
	var fondo: int = sala.end.y   # la primera fila de roca de debajo
	var tramo := Sprite2D.new()
	tramo.name = "PortonArena"
	tramo.texture = ImageTexture.create_from_image(MurallaSprites.sur(7, [int(3.5 * celda)]))
	tramo.centered = false
	tramo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tramo.position = Vector2(float(cx - 3), float(fondo)) * celda
	_geo.add_child(tramo)
	var puerta_pos: Vector2 = gen.centro_px(Vector2i(cx, fondo - 1))
	var destino: Vector2 = gen.centro_px(Vector2i(cx, fondo - 4))
	# Los recados de un solo uso se consumen igual, aunque aqui no signifiquen nada.
	Game.entrada_por_atajo = false
	Game.partidas.pos_cargada = Vector2.INF
	_zona_aterrizaje = gen.zona_en(Vector2i((destino / celda).floor()))
	var player := PisoVivo.primero_de(self, &"player")
	if player != null and player.has_method("recolocar"):
		player.recolocar(destino)
	var puerta := get_node_or_null(puerta_pueblo)
	if puerta is Node2D:
		(puerta as Node2D).visible = true
		(puerta as Node2D).global_position = puerta_pos
	# El piso ya estaba en memoria (vuelve a montarse): vuelven los mismos enemigos.
	if Game.memoria_pisos.has(_piso_construido) and Net.pisos.simulo_el_piso_de(self):
		memoria_piso.call_deferred("_restaurar_estado")
	print("[mazmorra] ARENA de pruebas: sala %dx%d celdas (piso de juego %d)" % [
		ARENA_SALA.x, ARENA_SALA.y, _numero()])


# De que piso se PINTA: la arena, con la piedra del piso de juego (el 1), no con la del 1000.
func _piso_estilo() -> int:
	return _numero() if _es_arena() else _piso_construido


# El spawner de la arena coloca aqui. Lo llama quien lleva la arena (la sala, a la que
# se lo encamina Net.pisos.pedir_spawn_arena). 'muneco' = {modo, hp} o {} si va normal.
func colocar_en_arena(data: EnemyData, pos: Vector2, muneco: Dictionary = {}):
	if not _es_arena() or data == null:
		return null
	# Dentro de la sala, aunque el clic caiga en la pared (o fuera, desde otra maquina con otra camara).
	var celda: float = float(DungeonGenerator.CELDA)
	var sala: Rect2i = gen.salas[0]
	pos = pos.clamp(Vector2(sala.position) * celda + Vector2(celda, celda),
		Vector2(sala.end) * celda - Vector2(celda, celda))
	# (13/10) Un MUTANTE CONCRETO de su arbol ("mutacion": "brotado"...), para las pruebas de la arena. Viaja dentro del
	# diccionario del muñeco hasta el que la lleve, pero no es del muñeco: se saca antes.
	var mutacion := StringName(muneco.get("mutacion", ""))
	if mutacion != &"":
		muneco = muneco.duplicate()
		muneco.erase("mutacion")
	return crear_enemigo(data, pos, 90.0, -1.0, 1 if mutacion != &"" else 0, false, muneco, mutacion)


# Borra lo que hay en la arena (enemigos vivos y cadaveres). Mismo cuidado que el spawner de siempre:
# que el combate se entere, o creeria que sigue habiendo pelea con nodos ya liberados.
func limpiar_arena() -> void:
	if not _es_arena():
		return
	for grupo in ["enemy", "corpse"]:
		for e in PisoVivo.nodos_de(self, grupo):
			if not is_instance_valid(e) or e.has_meta("es_espejo") or bool(e.get("_combat_triggered")):
				continue   # los de una pelea en marcha se quedan: la pelea los necesita
			e.remove_from_group(grupo)
			e.queue_free()
	Game.en_pelea.combate_activo()


# Cada piso, su mapa. La base es la SEMILLA DEL MUNDO de ESTA PARTIDA: cada jugador (y cada
# ranura de guardado) tiene SU mazmorra, y le dura. El numero primo evita que pisos
# consecutivos salgan parecidos. Si no hubiera partida cargada, el @export hace de reserva.
# El piso que es ESTE (fase 2, 19/10): el de su PisoVivo, que en un cliente es Game.current_floor como siempre y en el
# servidor el que le toca a cada uno.
func _numero() -> int:
	return PisoVivo.numero_de(self)


# Si ESTE piso es la arena y su numero para la red (1000 en la arena). Sin PisoVivo (pruebas que montan el suelo suelto),
# los de la maquina, como antes.
func _es_arena() -> bool:
	var pv: PisoVivo = PisoVivo.de(self)
	return pv.es_arena if pv != null else Game.arena_mapa.es_arena()


func _piso_red() -> int:
	var pv: PisoVivo = PisoVivo.de(self)
	return pv.piso_red if pv != null else Game.reloj_pisos.piso_de_red()
# Los musgos que han florecido: los unicos que dan luz (ver Decorado._sembrar_flores).
var _celdas_flor: Dictionary = {}
# Las columnas de piedra de este piso (ver _sembrar_formaciones). Ya son roca en el generador; esta
# lista existe para poder pintarlas distinto de una pared y para las pruebas.
var _celdas_formacion: Array[Vector2i] = []
# Las mismas, como diccionario, para preguntarlo rapido dentro del bucle que pinta el piso entero.
var _es_formacion: Dictionary = {}
const _TAmbiente := preload("res://scripts/world/piso/ambiente.gd")
var ambiente_celdas: Dictionary = {}   # (08/12) celda -> objeto grande de ambientacion (piso/ambiente.gd)

var _boss_cartel: Label = null
const _FX_PARTO := preload("res://scripts/world/wall_birth_fx.gd")

# SITIOS de recoleccion del piso: { celda: {"tipo": int, "material": MaterialData} }. Se llena al
# generar, con TODOS los huecos planificados (haya nodo vivo o no). Es la memoria que necesita el
# respawn en vivo para saber que brota en cada celda sin regenerar el piso. Es de RUNTIME: se
# rehace sola al construir el piso, asi que no va al save.
var _sitios: Dictionary = {}


# Que material y de que tipo brota en esa celda, o {} si ahi no hay sitio de recoleccion. Lo usa
# Game.mapa_visto.capturar_mapa para que el plano sepa dibujar una celda AGOTADA cuando le venza el respawn:
# sin esto, el mapa se queda sin saber de que color pintarla y la celda desaparece del plano.
func sitio_de(celda: Vector2i) -> Dictionary:
	return _sitios.get(celda, {})


# Un material REPRESENTATIVO de lo que brota en esa celda, para pintar en el mapa una celda
# AGOTADA (que aun no tiene nodo vivo del que sacar el color). null si ahi no hay sitio. Se tira
# de la tabla como en un respawn: el color puede variar entre capturas, pero para una marca del
# plano da igual, y evita que capturar_mapa pete leyendo un "material" que el sitio no guarda
# (el sitio solo apunta el tipo, porque el material se re-tira en cada brote; ver _sitios).
func material_de_sitio(celda: Vector2i) -> MaterialData:
	if not _sitios.has(celda):
		return null
	# Con el nonce del brote VIVO: sin el, esto contestaria lo que habia al principio de la epoca y
	# no lo que de verdad hay plantado ahi despues de un respawn.
	return estanque_recolectables._material_del_sitio(celda, estanque_recolectables._nonce_del_sitio(celda))


# Lo llama Game al terminar un minijuego de recoleccion: esa celda queda explotada, con el
# SELLO del tiempo actual. A partir de ahi cuenta RESPAWN_SEGUNDOS para reaparecer. Se guarda en
# mazmorra_persistente (sobrevive a volver al pueblo) Y en la copia local del piso vivo.
#
# 'retraso' es lo que tarda de MAS que un nodo normal (la despensa, el doble). Se suma al sello en
# vez de guardarse aparte para que las restas de ahi abajo no tengan que saber de tipos: ver
# Game.recolectar.RESPAWN_RETRASO_DESPENSA.
func marcar_agotado(celda: Vector2i, retraso: float = 0.0) -> void:
	var sello: float = Game.reloj_pisos.reloj_mundo() + retraso
	_agotados[celda] = sello


# Los nodos AGOTADOS de este piso VIVO (celda -> sello de tiempo). La libreta del mapa los lee de
# aqui y no de Game.mazmorra_persistente, porque en sesion ese diccionario es del mundo PROPIO del
# invitado (marcar_agotado no lo toca en multi): leerlo pintaba vetas de otro mundo en este mapa.
func agotados_vivos() -> Dictionary:
	return _agotados


# Instancia un enemigo. Mismo patron que el spawner de dev (scripts/ui/spawner.gd): el
# 'data' se asigna ANTES de add_child (su _ready lo usa) y se le recoloca DESPUES para
# re-fijar su "hogar" (si no, deambula hacia el (0,0) y cruza las paredes).
func crear_enemigo(data: EnemyData, pos: Vector2, radio: float, t: float = -1.0, mut: int = -1,
		boss: bool = false, muneco: Dictionary = {}, mutacion: StringName = &""):
	if data == null:
		return null
	var e = _enemy_scene.instantiate()
	e.data = data
	# MUÑECO DE PRUEBAS (solo la arena): el modo va EN EL ENEMIGO y viaja con su alta, asi vale tambien
	# en la sala, que es la que ejecuta la pelea (ver Game.en_pelea.volver_muneco).
	if not muneco.is_empty():
		e.set_meta("muneco", muneco)
	e.wander_radius = radio
	# LA BANDERA DE JEFE VA AQUI, antes de add_child, y no despues como estaba: su _ready la
	# necesita para saber cuanto agrandarlo si le ha tocado mutar (un jefe mutante se agranda menos,
	# ver EnemyData.mult_mutante). Y de paso Net.enemigos.registrar_enemigo, que se llama ahi abajo, ya la
	# manda puesta en el alta.
	e.es_boss = boss
	# DE QUE PISO ES. Se lo lleva puesto porque Game.current_floor es donde esta el JUGADOR y los dos
	# se desacompasan (ver el comentario de _colocar_boss, y enemy.piso_nacido). Al jefe le importa de
	# verdad: es con este numero con el que sella su cuenta atras al morir.
	e.piso_nacido = _piso_construido
	# 't' impuesta (restaurando el piso): el bicho vuelve con las MISMAS stats que tenia.
	# Va antes de add_child porque su _ready es quien la lee.
	e.t_forzada = t
	# Lo mismo con la MUTACION (-1 = que la tire el, que es lo normal): el jefe la trae apagada y
	# un piso restaurado trae la que tenia. Va antes de add_child por lo mismo, y ademas antes de
	# Net.enemigos.registrar_enemigo, que la manda ya resuelta al otro lado.
	e.mut_forzada = mut
	e.mutacion_forzada = mutacion   # CUAL (06/10), con mut = 1
	# Cuelgan del PADRE del piso (junto al jugador) y no del piso: asi no heredan su
	# z_index de -1 y no se dibujan por debajo del suelo.
	var mundo: Node = get_parent()
	if mundo == null:
		mundo = self
	mundo.add_child(e)
	e.recolocar(pos)
	# MULTIJUGADOR (hito 5.1): el host lo registra para replicarlo a los clientes de este piso
	# (ya con su posicion puesta). En solitario / de cliente no hace nada.
	Net.enemigos.registrar_enemigo(e, "piso:%d" % _piso_construido)
	return e


# Barrido: a los bichos que estan lejisimos se les apaga la IA (no los ves, no hace falta
# simularlos) y se les vuelve a encender al acercarte. Los cadaveres ya vienen con la IA
# apagada de fabrica (morir()), asi que ni los tocamos.
func _process(delta: float) -> void:
	# El reloj de expedicion (Game.tiempo_mazmorra) lo lleva Game._process: tiene que contar
	# tambien el tiempo de combate, y este _process se congela con el arbol.
	salon_jefe._repoblar_boss(delta)

	_t_barrido -= delta
	if _t_barrido > 0.0:
		return
	_t_barrido = BARRIDO_CADA

	lejanos._pudrir_cadaveres()
	lejanos._tintar_cadaveres()

	var player := PisoVivo.primero_de(self, &"player")
	if not (player is Node2D):
		return
	var pj: Vector2 = (player as Node2D).global_position
	# NIEBLA del mapa: la zona que pisas queda vista para siempre. Va con MI posicion a proposito: el
	# mapa es mi libreta, no la de mi compañero. En sesion se apunta en la libreta del mundo del HOST y
	# NO en mi save (vistas_de_piso decide donde); antes se colaba en mazmorra_persistente incluso en
	# multi, y el save del invitado se iba llenando de niebla de un mundo ajeno.
	if gen != null:
		var celda: Vector2i = Vector2i((pj / DungeonGenerator.CELDA).floor())
		var z: int = gen.zona_en(celda)
		if z >= 0 and not _es_arena():   # la arena no va a la libreta
			Game.mapa_visto.vistas_de_piso(_piso_construido)[z] = true

	# MULTIJUGADOR (hito 5.4): el congelado se mide contra el aliado MAS CERCANO, no solo contra mi.
	# Yo simulo el piso para TODOS, asi que medir solo desde mi cuerpo dejaba dormidos a los bichos
	# que rodean a mi compañero: no lo perseguirian ni podrian saltarle encima nunca.
	lejanos._congelar_lejanos(lejanos._posiciones_de_jugadores())


# MULTIJUGADOR: pinta el AVISO de un parto/brote que esta pariendo OTRA maquina. El que solo espeja el
# piso no tiene zonas activas (SpawnZone muere en piso.hay_sitio, que corta si no eres el dueño), asi
# que veia salir los bichos de la pared SIN el temblor de aviso: un susto gratis en vez de la decision
# de quedarse o largarse, que es justo la mecanica. Solo es FX, sin autoridad ni estado: si se pierde
# un paquete no pasa nada. Cuelga de _geo para morir con el piso, como todo lo demas de aqui.
# Lo llama Net.pisos._pintar_brote; el nacimiento de los bichos sigue viniendo replicado por su via de siempre.
# ============================================================
#  LA PIEDRA QUE TIEMBLA: registro de lo que esta en obras
# ============================================================
# Un WallBirthFx se LLEVA PRESTADAS unas celdas del TileMapLayer mientras tiemblan y las devuelve al
# terminar. Si dos partos cogieran la MISMA celda, el segundo la tomaria prestada ya vacia y el
# primero la devolveria al acabar: la pared se quedaria con un agujero permanente. Este registro es
# lo que lo impide, y por eso lo consulta quien elige donde parir (SpawnZone._elegir_celda).
var _celdas_rotas: Dictionary = {}
