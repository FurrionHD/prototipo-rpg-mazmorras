# ============================================================
# LAS HERRAMIENTAS Y EL FAROLILLO
# ============================================================
extends Node

const PICO_BASICO := preload("res://resources/tools/pico_basico.tres")
const HOZ_BASICA := preload("res://resources/tools/hoz_basica.tres")
const HACHA_BASICA := preload("res://resources/tools/hacha_basica.tres")
const CUCHILLO_BASICO := preload("res://resources/tools/cuchillo_basico.tres")


func pico() -> ToolData:
	return Game.equipped_pico if Game.equipped_pico != null else (PICO_BASICO as ToolData)

func hoz() -> ToolData:
	return Game.equipped_hoz if Game.equipped_hoz != null else (HOZ_BASICA as ToolData)

func hacha() -> ToolData:
	return Game.equipped_hacha if Game.equipped_hacha != null else (HACHA_BASICA as ToolData)

# El CUCHILLO de desollar (la extraccion del cristal) SI tiene respaldo, como el pico: sacar un
# cristal se ha hecho siempre con lo puesto y asi se queda. El basico no aporta nada (no esta en
# item_meta, ver es_herramienta_forjada): quien no lo forja extrae exactamente igual que antes.
func cuchillo() -> ToolData:
	return Game.equipped_cuchillo if Game.equipped_cuchillo != null else (CUCHILLO_BASICO as ToolData)

# La CAÑA es la unica SIN respaldo a la basica, y es la regla del oficio: a picar, cortar y talar se
# puede ir con lo puesto, pero a pescar NO se va sin caña. Devuelve null si no llevas ninguna, y el
# estanque te lo dice a la cara (ver fishing_spot.interactuar). El .tres basico existe solo como
# PLANTILLA de forja (HERRAMIENTA_BASE), no como regalo de salida.
func cana() -> ToolData:
	return Game.equipped_cana

# El FAROLILLO tampoco tiene respaldo automatico, por la misma razon que la caña: si sin llevarlo
# alumbraras igual, el sistema entero sobra. Sin farolillo te quedas en Vision.RADIO_MINIMO, que
# es el suelo duro. El .tres basico SI se regala, pero en el pack inicial de la tienda (ver
# reclamar_pack_inicial) y no aqui: asi es un objeto que TIENES, con su ranura y su ficha, y no
# una excepcion escondida en un getter.
func lampara() -> ToolData:
	return Game.equipped_lampara

# ¿Esta herramienta salio de la FORJA? Las tres basicas son los .tres COMPARTIDOS del proyecto
# (preload de arriba) y nunca pasan por crear_item, asi que nunca tienen entrada en item_meta.
#
# OJO, y es la trampa principal de todo este sistema: aqui NO se puede usar meta_de(), porque
# meta_de CREA la meta por defecto la primera vez que le preguntas. Con la basica eso la
# convertiria en "T1 Comun forjada" (afinidad gratis para todo el mundo) y ademas metaria el .tres
# COMPARTIDO dentro de item_meta, que se serializa al save. tiene_meta() solo pregunta.
func es_herramienta_forjada(t: ToolData) -> bool:
	return Game.desgaste.tiene_meta(t)

# Lo que aporta la herramienta al minijuego: {"afinidad", "golpes_menos"}. Fuente UNICA, la usan
# los tres start_* y tambien la ficha del inventario (MenuScaffold._TFilasArmas.filas_herramienta), asi que lo
# que lees es exactamente lo que juegas. Una basica (o null) no aporta nada: es la linea base.
func tool_mods(t: ToolData) -> Dictionary:
	if not es_herramienta_forjada(t):
		return {"afinidad": 0.0, "golpes_menos": 0, "perdona": 0}
	var m: Dictionary = Game.desgaste.meta_de(t)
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
		ToolData.Tipo.PICO: Game.equipped_pico = t
		ToolData.Tipo.HOZ: Game.equipped_hoz = t
		ToolData.Tipo.CANA: Game.equipped_cana = t
		ToolData.Tipo.LAMPARA: Game.equipped_lampara = t
		ToolData.Tipo.CUCHILLO: Game.equipped_cuchillo = t
		_: Game.equipped_hacha = t

func desequipar_herramienta(tipo: int) -> void:
	match tipo:
		ToolData.Tipo.PICO: Game.equipped_pico = null
		ToolData.Tipo.HOZ: Game.equipped_hoz = null
		ToolData.Tipo.CANA: Game.equipped_cana = null
		ToolData.Tipo.LAMPARA: Game.equipped_lampara = null
		ToolData.Tipo.CUCHILLO: Game.equipped_cuchillo = null
		_: Game.equipped_hacha = null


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
	Game.lampara_llama = maxf(0.0, seg)
	# Un save viejo no trae total (0.0) pero si puede traer llama, y con total a 0 el farol del HUD
	# se pinta vacio con el carbon ardiendo. Se toma la propia llama como trozo entero: no es el
	# numero exacto, pero la fraccion queda coherente (llena y bajando) en vez de mentir a cero.
	Game.lampara_llama_total = maxf(total, Game.lampara_llama)

# El carbon SOLO arde en la mazmorra. En el pueblo apagas y punto: si consumiera ahi, cada rato
# muerto en la tienda o en la forja te costaria luz, que es cobrar por no jugar.
#
# OJO CON LOS MENUS: quien llama a esto tiene que hacerlo desde un _process NORMAL, sin
# process_mode = ALWAYS. Los menus paran el arbol a proposito (ver abrir_menu/cerrar_menu), asi
# que con ALWAYS revisar el inventario te quemaria el carbon.
func gastar_llama(delta: float) -> void:
	if Game.current_floor <= 0 or Game.equipped_lampara == null:
		return
	Game.lampara_llama -= delta
	if Game.lampara_llama > 0.0:
		return
	Game.lampara_llama = 0.0
	_prender_siguiente_carbon()


# Enciende el siguiente trozo. Coge EL DE MENOS DURACION primero: asi la antracita se te queda
# para lo hondo, que es donde hace falta, sin que tengas que administrarla a mano.
#
# (04/12, SALA DUENA) EL TROZO LO GASTA LA SALA; la llama que arde la lleva este juego, que es quien tiene el reloj. Mientras
# contesta, el farolillo sigue dando luz si queda carbon.
var _prendiendo := false

func _prender_siguiente_carbon() -> bool:
	if not Net.activo or Net.es_host:
		return prender_de_la_carbonera()
	if Game.carbonera.esta_vacio():
		return false
	if not _prendiendo:
		_pedir_prender()
	return true


func _pedir_prender() -> void:
	_prendiendo = true
	var r: Dictionary = await Net.cartera.pedir("prender")
	if bool(r.get("ok", false)):
		Game.lampara_llama = float(r["res"])
		Game.lampara_llama_total = float(r["res"])
	_prendiendo = false


func prender_de_la_carbonera() -> bool:
	var mejor: MaterialItem = null
	var mejor_dur: float = INF
	for m in Game.carbonera.montones():
		var d: float = Lampara.duracion(m)
		if d < mejor_dur:
			mejor_dur = d
			mejor = m
	if mejor == null:
		return false
	Game.carbonera.quitar(mejor, 1)
	Game.lampara_llama = mejor_dur
	Game.lampara_llama_total = mejor_dur
	return true


# ¿Esta dando luz ahora mismo? Necesita farolillo Y llama. Si se te acaba el carbon te quedas con
# el suelo duro de Vision: ves tu corro y nada mas.
func lampara_encendida() -> bool:
	if Game.equipped_lampara == null:
		return false
	if Game.lampara_llama > 0.0:
		return true
	# Sin llama pero con carbon en la bolsa: se prende solo. Se hace aqui y no solo en gastar_llama
	# para que al ENTRAR a la mazmorra ya vayas alumbrando, sin esperar al primer tic.
	return _prender_siguiente_carbon()


# Cuantos trozos te quedan en la carbonera (sin contar el que esta ardiendo).
func carbon_restante() -> int:
	return Game.carbonera.total()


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
	if Game.carbonera != _luz_carbonera_de or Game.carbonera.version != _luz_carbonera_ver:
		_luz_carbonera_de = Game.carbonera
		_luz_carbonera_ver = Game.carbonera.version
		_luz_carbonera = 0.0
		for m in Game.carbonera.montones():
			_luz_carbonera += Lampara.duracion(m) * int(m.n)
	return maxf(Game.lampara_llama, 0.0) + _luz_carbonera


# Y lo mismo en fraccion, para el farol del HUD: cuanto le queda al trozo EN CURSO. 0 = sin llama.
func llama_fraccion() -> float:
	if Game.lampara_llama <= 0.0 or Game.lampara_llama_total <= 0.0:
		return 0.0
	return clampf(Game.lampara_llama / Game.lampara_llama_total, 0.0, 1.0)


# EL RADIO DE VISION, en celdas, para un piso dado. Es la union de las tres piezas: el objeto
# (tier/rareza/banda/mejoras), el combustible y la profundidad.
#
# 'piso' entra como parametro para que la ficha pueda enseñar "en el piso 9 tendrias X" sin que
# estes en el 9, igual que hace la recoleccion con la exigencia del material.
func radio_lampara(piso: int = -1) -> float:
	var p: int = Game.current_floor if piso < 0 else piso
	if not lampara_encendida():
		return Vision.RADIO_MINIMO
	# (18/11) A OSCURAS (el Chillido de oscuridad del chillon): el corro minimo, aunque lleves la mejor lampara. Solo el de
	# ahora: la ficha que enseña "en el piso X tendrias" (piso pedido) no se ve afectada.
	if piso < 0 and Game.estados_mapa.a_oscuras():
		return Vision.RADIO_MINIMO
	# (20/11) LA LUNA DEL CIELO del Cazador lunar: los farolillos se apagan y alumbra ella (LunaCielo, Niebla._focos).
	if piso < 0 and LunaCielo.hay(get_tree()):
		return Vision.RADIO_MINIMO
	var m: Dictionary = Game.objetos.item_meta.get(Game.equipped_lampara, {})
	var mejoras: int = int((m.get("mejoras", {}) as Dictionary).get(Upgrades.LUMINOSIDAD, 0))
	var pot: float = Lampara.potencia(int(m.get("tier", 1)),
		int(m.get("rareza", Upgrades.Rareza.COMUN)), int(m.get("banda", 0)), mejoras)
	return Lampara.radio(pot, maxi(1, p))


# ¿La llevas puesta? Lo consultan la UI (para el boton Equipar/Quitar) y la venta.
func herramienta_equipada(t: ToolData) -> bool:
	return t != null and (t == Game.equipped_pico or t == Game.equipped_hoz or t == Game.equipped_hacha
		or t == Game.equipped_cana or t == Game.equipped_lampara or t == Game.equipped_cuchillo)
