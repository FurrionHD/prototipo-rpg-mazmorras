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
const _TGrupo = preload("res://scripts/core/game/grupo.gd")
var grupo: _TGrupo = _TGrupo.new()   # el grupo
const _TModales = preload("res://scripts/core/game/modales.gd")
var modales: _TModales = _TModales.new()   # pantallas y modales
const _TRelojPisos = preload("res://scripts/core/game/reloj_pisos.gd")
var reloj_pisos: _TRelojPisos = _TRelojPisos.new()   # el piso y el reloj del mundo
const _TMuerte = preload("res://scripts/core/game/muerte.gd")
var muerte: _TMuerte = _TMuerte.new()   # morir
const _TMenusJuego = preload("res://scripts/core/game/menus_juego.gd")
var menus_juego: _TMenusJuego = _TMenusJuego.new()   # abrir y cerrar menus
const _TBolsaPesca = preload("res://scripts/core/game/bolsa_pesca.gd")
var bolsa_pesca: _TBolsaPesca = _TBolsaPesca.new()   # bolsa, hogar y pesca
const _TNumerosJugador = preload("res://scripts/core/game/numeros_jugador.gd")
var numeros_jugador: _TNumerosJugador = _TNumerosJugador.new()   # los numeros del jugador
const _TObjetos = preload("res://scripts/core/game/objetos.gd")
var objetos: _TObjetos = _TObjetos.new()   # objetos
# <<< FIN DE LOS TEMAS >>>


# Los temas son hijos: asi tienen get_tree() y corren con el juego parado, como Game.
func _init() -> void:
	# (03/12) Por las CONSTANTES _TTema (su archivo se llama como su var), no por get() de todas las propiedades: las de getter
	# (player_level, equipped_*...) llaman a temas que aun no tienen a Game.
	var consts: Dictionary = get_script().get_script_constant_map()
	for k in consts:
		var sc = consts[k]
		if not String(k).begins_with("_T") or not (sc is Script) or not String(sc.resource_path).begins_with("res://scripts/core/game/"):
			continue
		var nombre: String = String(sc.resource_path).get_file().get_basename()
		var t = get(nombre)
		if t is Node:
			t.name = nombre
			add_child(t)

# VERSION del juego (SemVer, 0.x = pre-release). Se muestra en el menu principal.
#
# SALE DE project.godot (application/config/version): esa es la UNICA fuente. Antes esto era una
# constante escrita a mano AL LADO del ajuste del proyecto, o sea el mismo numero en dos sitios; al
# subir a 0.8.0 se cambio solo el project.godot y el menu siguio enseñando 0.7.1 durante un dia.
# Para subir de version se toca SOLO project.godot (Proyecto > Ajustes > Aplicacion > Config).
var VERSION: String = ProjectSettings.get_setting("application/config/version", "0.0.0")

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


# --- Stats del que va EN CABEZA (delegan en lider(); ver el bloque de arriba) ---
var player_level: int:
	get: return grupo.lider().level
	set(v): grupo.lider().level = v
# Habilidades VISIBLES (las que usa el combate/capacidad). Empiezan a 0 y solo se actualizan al
# DESCANSAR en el altar (actualizar_estado()). Se DERIVAN de ability_consolidado, no del interno:
# lo ganado desde el ultimo descanso esta pendiente hasta que vuelvas.
var player_fuerza: int:
	get: return grupo.lider().fuerza
	set(v): grupo.lider().fuerza = v
var player_resistencia: int:
	get: return grupo.lider().resistencia
	set(v): grupo.lider().resistencia = v
var player_destreza: int:
	get: return grupo.lider().destreza
	set(v): grupo.lider().destreza = v
var player_agilidad: int:
	get: return grupo.lider().agilidad
	set(v): grupo.lider().agilidad = v
var player_magia: int:
	get: return grupo.lider().magia
	set(v): grupo.lider().magia = v
var player_voluntad: int:
	get: return grupo.lider().voluntad
	set(v): grupo.lider().voluntad = v
var player_base_hp: float:
	get: return grupo.lider().base_hp
	set(v): grupo.lider().base_hp = v
var player_base_attack: float:
	get: return grupo.lider().base_attack
	set(v): grupo.lider().base_attack = v
var player_base_defense: float:
	get: return grupo.lider().base_defense
	set(v): grupo.lider().base_defense = v
# Defensa MAGICA base del jugador (espejo de la fisica). Hoy no la usa nadie porque los
# enemigos aun no lanzan hechizos, pero el dia que lo hagan no queremos que el jugador este
# desnudo ante la magia como lo estaban ellos. Ver StatsMath.resolve_spell.
var player_base_magic: float:
	get: return grupo.lider().base_magic
	set(v): grupo.lider().base_magic = v
var player_base_speed: float:
	get: return grupo.lider().base_speed
	set(v): grupo.lider().base_speed = v
# Bases que crecen al SUBIR DE NIVEL (bakeo de Magia y Destreza, que no escalaban con la base):
# player_base_mp = maná base (arranca en StatsMath.BASE_MP 20); player_base_magia_factor = factor
# de daño mágico congelado (1.0 neutro); player_base_crit = crítico plano acumulado (Destreza).
var player_base_mp: float:
	get: return grupo.lider().base_mp
	set(v): grupo.lider().base_mp = v
var player_base_magia_factor: float:
	get: return grupo.lider().base_magia_factor
	set(v): grupo.lider().base_magia_factor = v
var player_base_crit: float:
	get: return grupo.lider().base_crit
	set(v): grupo.lider().base_crit = v
var player_base_eficacia: float:
	get: return grupo.lider().base_eficacia
	set(v): grupo.lider().base_eficacia = v
var player_base_resist_voluntad: float:
	get: return grupo.lider().base_resist_voluntad
	set(v): grupo.lider().base_resist_voluntad = v
# Vida actual (persiste entre combates). -1 = aun no inicializada (= llena).
var player_current_hp: float:
	get: return grupo.lider().current_hp
	set(v): grupo.lider().current_hp = v
# Mana actual (persiste entre combates, como la vida). -1 = lleno. Se rellena en
# el altar (descansar) y regenera muy poco por turno en combate (KAN-56).
var player_current_mp: float:
	get: return grupo.lider().current_mp
	set(v): grupo.lider().current_mp = v

# --- Subida de habilidades (Excelia estilo DanMachi) ---
# Valor INTERNO (float) que sube con el uso. Lo visible (player_*) solo se
# sincroniza al "actualizar estado" (hogar). Rendimientos decrecientes segun
# el interno; dificultad relativa (enemigo/accion facil = sube poco).
var ability_internal: Dictionary:
	get: return grupo.lider().ability_internal
	set(v): grupo.lider().ability_internal = v
# Lo CONSOLIDADO: el valor que tenia ability_internal en el ultimo "actualizar estado" del altar.
# Lo VISIBLE se deriva de aqui (no del interno), asi que la excelia ganada desde entonces esta
# PENDIENTE: existe (cuenta para stat_total: reto y recoleccion) pero todavia no te la has puesto.
# Descansar en el altar es lo unico que la pasa de un sitio al otro. Ver actualizar_estado().
var ability_consolidado: Dictionary:
	get: return grupo.lider().ability_consolidado
	set(v): grupo.lider().ability_consolidado = v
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
	get: return grupo.lider().ability_base_nivel
	set(v): grupo.lider().ability_base_nivel = v
const CRIT_BAKE_MAX := 0.08        # crítico plano que aporta al subir una Destreza MAXIMA (999). PROVISIONAL.
# Estado de la subida de nivel (persistidos, ver save_data):
# Cada NIVEL tiene su propio "guardián del rango": vencerlo desbloquea SU nivel. guardianes_vencidos
# = { nivel_objetivo: true }. Para subir a N hace falta haber vencido al guardián de N (+ rango).
var guardianes_vencidos: Dictionary:
	get: return grupo.lider().guardianes_vencidos
	set(v): grupo.lider().guardianes_vencidos = v
# {id: rango 1..10} de las habilidades de desarrollo (ver DESARROLLOS)
var desarrollos_rango: Dictionary:
	get: return grupo.lider().desarrollos_rango
	set(v): grupo.lider().desarrollos_rango = v
# {id: true} pasivas RNG binarias conseguidas (ver PASIVAS_RNG)
var pasivas_rng: Dictionary:
	get: return grupo.lider().pasivas_rng
	set(v): grupo.lider().pasivas_rng = v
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
# pasa a ser mas rapido que tu, el hueco no se abre y no cobras NADA (ver player.huida_ruido._tick_huida, que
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

# Profundidad actual de la mazmorra (para escalar dificultad). Aun sin pisos: 1.
var current_floor: int = 1


# La arena viva de la pelea en curso, y lo que hay que devolver a su sitio al acabar.
var _arena_nodo: Node:
	get: return pelea.arena_nodo
	set(v): pelea.arena_nodo = v
# MI zona, para volver a anunciarla al que llegue a mi piso con la pelea ya empezada.
var _mi_zona: Dictionary:
	get: return pelea.zona
	set(v): pelea.zona = v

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


# ¿Hay una partida en marcha? La semilla es el testigo: nueva_partida() se asegura de que NUNCA
# valga 0, asi que un 0 solo puede significar que nadie ha creado ni cargado nada. Lo pregunta la
# mazmorra para no montarse sin personaje si alguien lanza su escena a pelo desde el editor.
func hay_partida() -> bool:
	return semilla_mundo != 0

# Entras por el ATAJO del selector de pisos (no por la boca de la mazmorra). El acceso directo a un
# piso de boss ES su puerta al pueblo, que esta en el FONDO: apareces ahi, junto a la bajada, no en
# la boca. Si te dejara en la boca tendrias que cruzar el piso entero, que es justo lo que el
# premio del boss te ahorra. De UN SOLO USO: lo consume DungeonFloor._TActores._colocar_actores al construir
# el piso, y por eso NO se guarda en la partida (no es estado, es un recado).
var entrada_por_atajo: bool = false
var player_nombre: String:
	get: return grupo.lider().nombre
	set(v): grupo.lider().nombre = v
var player_color: Color:                   # tiñe su cuerpo por el mapa (player.tscn)
	get: return grupo.lider().color
	set(v): grupo.lider().color = v
var player_metalico: float:                # acabado metalico del cuerpo (shaders/metal.gdshader)
	get: return grupo.lider().metalico
	set(v): grupo.lider().metalico = v

# IMAGEN propia del cuerpo, guardada como los BYTES de un PNG (vacio = sin imagen, cuerpo de
# color plano). Se guardan los bytes y NO la ruta al fichero del jugador a proposito: una ruta se
# rompe en cuanto mueve, renombra o borra el original, y la partida se quedaria sin cara. Asi el
# .tres de la ranura es autonomo: se puede copiar de PC y sigue entero, y Perfil.borrar no tiene
# que ir a limpiar ficheros sueltos por ahi. Entra ya encogida y CUADRADA (ver png_cuadrado).
var player_imagen_png: PackedByteArray:
	get: return grupo.lider().imagen
	set(v): grupo.lider().set_imagen(v)
# Cuanto TIÑE el color por encima de la imagen (0 = imagen limpia, 1 = solo color). Sin imagen da
# igual: la base ya es el color.
var player_color_alpha: float:
	get: return grupo.lider().color_alpha
	set(v): grupo.lider().color_alpha = v

const SHADER_METAL: Shader = preload("res://shaders/metal.gdshader")


# Aguante con el que hay que arrancar al jugador tras cargar (-1 = al maximo). Lo lee el
# jugador en su _ready: el nodo aun no existe cuando se importa la partida.
var _stamina_cargada: float = -1.0

# True mientras se resuelve la muerte: le dice a exportar_partida que, aunque el nodo de la
# mazmorra siga vivo, tu ya no estas en ella (te despiertas en el pueblo).
var _muriendo: bool = false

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

const BANNER_NOVATO := 0
const BANNER_IMBUICIONES := 2

# Lo ultimo que ha salido, LO MAS NUEVO PRIMERO. Ver SaveData.gacha_historial para la forma de cada
# entrada y para por que es una lista suelta y no una por personaje.
var gacha_historial: Array = []

# True mientras hay un MENU abierto: lo leen los que necesitan saberlo sin mirar el arbol (el
# jugador, el menu de personaje, el overlay de FPS).
var inventory_open: bool = false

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

# ============================================================
#  REGISTRO DE PESCA: el libro del Pescador
# ============================================================
#  La TABLA de peces vive aqui (y no solo en el @export de DungeonFloor) porque el libro se lee en
#  el PUEBLO, donde no hay piso del que sacarla. Es la misma tabla: una sola fuente para lo que
#  nada en el charco y para lo que sale en la ficha.
const TABLA_PECES := preload("res://resources/world/peces.tres")

#  id del MaterialData del pez -> {"capturas": int, "cm_min": float, "cm_max": float}
#
#  Es la UNICA fuente del libro (fishing_book_menu) y de la corona del inventario. NO se recalcula
#  desde la bolsa a proposito: el pez se vende, se cocina y se pierde, y el record tiene que
#  sobrevivir a todo eso. Un pez pescado se apunta aqui en el momento de COBRARLO y ya nunca se
#  borra (salvo partida nueva).
var registro_pesca: Dictionary = {}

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

# Dinero (obtenido por vender cristales en la tienda).
var money: int = 0

# MEZCLA (調合): parametro OCULTO que sube cada vez que CRAFTEAS pociones (no al comprarlas).
# Semilla de una futura habilidad de desarrollo estilo DanMachi: "Mezcla" mejora la calidad
# al crear objetos. De momento solo se acumula y se guarda; el efecto se ajustara despues.
# DEL PERSONAJE que la prepara, no del grupo (ver herreria_exp para el porque): el ARTESANO que
# elijas en la boticaria (ver artesano()).
var mezcla_exp: float:
	get: return grupo.artesano("mezcla").mezcla_exp
	set(v): grupo.artesano("mezcla").mezcla_exp = v
# Lo mismo para el COCINERO. Contador propio y no compartido con Mezcla: son dos oficios, dos NPCs y
# dos desarrollos, y hasta el 05/08 los platos alimentaban el de la boticaria. Va por el artesano que
# elijas en la cocina.
var cocina_exp: float:
	get: return grupo.artesano("cocina").cocina_exp
	set(v): grupo.artesano("cocina").cocina_exp = v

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


func _ready() -> void:
	preload("res://scripts/core/semilla_pruebas.gd").al_arrancar()   # (06/12) en las pruebas: semilla fija y sin el techo del 95 %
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
	if not (n is Control):
		return   # (03/12) casi todo lo que nace en partida es Node2D (efectos, numeros, bichos): fuera a la primera
	if n is BaseButton:
		(n as BaseButton).focus_mode = Control.FOCUS_NONE
	if n.get_parent() is CanvasLayer and (n as Control).theme == null:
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


const _TOrdenPie = preload("res://scripts/world/orden_por_pie.gd")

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
	_TOrdenPie.meter(lista, vp, vista)   # (16/12) los arboles y los objetos grandes de la mazmorra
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
			z += int(lista[k][3]) if lista[k].size() > 3 else BANDA_MUNECO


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
	get: return grupo.lider().equipped_main as WeaponData
	set(v): grupo.lider().equipped_main = v
var equipped_off: Resource:         # WeaponData | ShieldData | null
	get: return grupo.lider().equipped_off
	set(v): grupo.lider().equipped_off = v

# --- Armadura: loadout de 5 piezas (ArmorData o null en cada slot) ---
# Cada pieza aporta DEF plana (aditiva) + % de reduccion (se PROMEDIA) + peso.
# Ver armor_mods(). Se equipa desde la ficha de personaje (CharacterMenu, pestaña Armadura), que es
# el UNICO sitio que llama a equipar_armadura. La tecla J de DEV que decia esta nota ya no existe.
var equipped_casco: ArmorData:
	get: return grupo.lider().equipped_casco as ArmorData
	set(v): grupo.lider().equipped_casco = v
var equipped_pecho: ArmorData:
	get: return grupo.lider().equipped_pecho as ArmorData
	set(v): grupo.lider().equipped_pecho = v
var equipped_manos: ArmorData:
	get: return grupo.lider().equipped_manos as ArmorData
	set(v): grupo.lider().equipped_manos = v
var equipped_pantalones: ArmorData:
	get: return grupo.lider().equipped_pantalones as ArmorData
	set(v): grupo.lider().equipped_pantalones = v
var equipped_botas: ArmorData:
	get: return grupo.lider().equipped_botas as ArmorData
	set(v): grupo.lider().equipped_botas = v

# --- Estado POR ITEM equipado: tier + rareza + mejoras (no van en el .tres
# compartido). keyed por slot: "main","off","casco","pecho","manos","pantalones",
# "botas". mejoras = {categoria: nº}. Ver upgrades.gd. ---
var equip_meta: Dictionary:
	get: return grupo.lider().equip_meta
	set(v): grupo.lider().equip_meta = v

# --- HECHIZOS equipados (KAN-56) ---
# Array[SpellData]. VACIO por defecto: no todos los personajes tienen magia. Se
# equipan desde el panel de debug (la obtencion aleatoria se vera mas adelante).
var equipped_spells: Array:
	get: return grupo.lider().equipped_spells
	set(v): grupo.lider().equipped_spells = v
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
	get: return grupo.artesano("peleteria").peleteria_exp
	set(v): grupo.artesano("peleteria").peleteria_exp = v
# HERRERIA sube al fundir/batir/hacer hebillas Y al forjar (ver _migrar_metalurgia).
var herreria_exp: float:
	get: return grupo.artesano("herreria").herreria_exp
	set(v): grupo.artesano("herreria").herreria_exp = v
# CARPINTERIA es la hermana de la Herreria en la madera: empuja la calidad al ASERRAR tablones y la
# rareza al FORJAR armas magicas. Un unico contador, que sube con ambas acciones.
var carpinteria_exp: float:
	get: return grupo.artesano("carpinteria").carpinteria_exp
	set(v): grupo.artesano("carpinteria").carpinteria_exp = v

# Los contadores ocultos de los perks de COMBATE. Misma idea que los de oficio: suben SOLOS
# haciendo lo suyo, y son lo que decide si el perk te sale al subir de nivel (ver DESARROLLOS y
# _req_cumplido). A diferencia de los de oficio, estos no encienden ningun interruptor: el perk
# se consulta en vivo desde desarrollos_elegidos. El CAZADOR no tiene contador (solo sale en el
# primer ascenso). No se enseñan en ninguna UI: solo en el panel de debug.
# Son del PERSONAJE (cada uno se gana los suyos peleando), asi que delegan en el lider.
var esquivas_exp: float:             # Reflejos: cada ataque que esquivas
	get: return grupo.lider().esquivas_exp
	set(v): grupo.lider().esquivas_exp = v
var hechizos_exp: float:             # Erudito: cada hechizo que lanzas
	get: return grupo.lider().hechizos_exp
	set(v): grupo.lider().hechizos_exp = v
var recitado_exp: float:             # Encantamiento rapido: cada frase de recitado acertada
	get: return grupo.lider().recitado_exp
	set(v): grupo.lider().recitado_exp = v
var dano_recibido_exp: float:        # el daño que encajas. YA NO lo usa ningun desarrollo (ver abajo)
	get: return grupo.lider().dano_recibido_exp
	set(v): grupo.lider().dano_recibido_exp = v
var dano_infligido_exp: float:       # Cazador: el daño que HACES (acumula el daño; solo nivel 1)
	get: return grupo.lider().dano_infligido_exp
	set(v): grupo.lider().dano_infligido_exp = v
# AUTORREGENERACION: el daño que PARAS levantando la guardia. Antes iba por dano_recibido_exp, y eso
# castigaba justo a quien la quiere: el tanque encaja poco PORQUE se defiende bien, asi que cuanto
# mejor hacia su trabajo mas tardaba en ganarse el perk de su trabajo. Con el bloqueo se invierte el
# signo. dano_recibido_exp se queda vivo porque sale en el informe, pero ya no gatea nada.
var dano_bloqueado_exp: float:
	get: return grupo.lider().dano_bloqueado_exp
	set(v): grupo.lider().dano_bloqueado_exp = v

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
	if over <= 0.0 or en_pueblo():   # (17/12) en el pueblo el peso no frena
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
	if modales.escribiendo():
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
# sin tarjeta, y sale en cuanto cae uno (meter_de_la_cola, desde combat.muertes._morir_enemigo). Antes se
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
