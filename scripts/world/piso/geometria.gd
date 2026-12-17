# ============================================================
# EL TRAZADO: semilla, geometria, luz, salidas, decorado y la sala del jefe pintada
# (tema de dungeon_floor.gd; llega a la capa por _piso)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/world/dungeon_floor.gd")
const _TRoca = preload("res://scripts/world/piso/roca_suave.gd")
const _TChoqueAgua = preload("res://scripts/world/piso/choque_agua.gd")
const _TCruces = preload("res://scripts/world/piso/cruces_agua.gd")
const _TAguaForma = preload("res://scripts/world/piso/agua_forma.gd")

var _piso   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_piso = capa


func _semilla_del_piso() -> int:
	var base: int = Game.semilla_mundo if Game.semilla_mundo != 0 else _piso.semilla_base
	# MULTIJUGADOR: se juega en el MUNDO DEL HOST. El cliente usa la semilla que le llego en el
	# handshake (Net.semilla_host) y genera la MISMA mazmorra sin replicar geometria; su propia
	# semilla (la de SU save) no se toca. En el host semilla_host vale 0: usa la suya.
	if Net.activo and Net.semilla_host != 0:
		base = Net.semilla_host
	return base + _piso._numero() * 7919

# Lo que hay pintado de cada capa de adorno: { celda: true }. Hace falta guardarlo porque la
# MASCARA de una celda se calcula mirando a sus vecinas de la MISMA capa.
var _celdas_musgo: Dictionary = {}
# Quien decide, celda a celda, que estilo le toca en un piso donde cambia el tramo (transicion.gd).
var _trans := Transicion.new()
# Si en este piso hay roca de estilo CUEVA (su borde ondula y no llena la celda).
var _estilo_cueva: bool = false
# Hacia donde corre cada celda del riachuelo (lo traza Decorado.agua_dir). Se guarda y no se usa
# solo de paso porque es lo que decide COMO se coloca cada baldosa (girada hacia su rumbo), y sin
# tenerlo a mano no hay forma de comprobar que lo pintado casa con el cauce.
var _celdas_agua_dir: Dictionary = {}
# LA SALA DEL JEFE: de que esta hecha (ver _decorar_sala_jefe). Los cuatro motivos son los mismos
# para todos los jefes y se tiñen con el color del suyo; `_celdas_mancha` ademas FRENA al que la
# pisa, asi que no es solo dibujo (ver freno_en).
var _celdas_losa: Dictionary = {}
var _celdas_mancha: Dictionary = {}
var _celdas_costra: Dictionary = {}
var _celdas_brote: Dictionary = {}
# Lo que frena pisar una mancha, del EnemyData del jefe de este piso. 1.0 = no frena (o no hay jefe).
var _freno_mancha: float = 1.0


func _construir_geometria() -> void:
	var celda: float = float(DungeonGenerator.CELDA)

	_piso._geo = Node2D.new()
	_piso._geo.name = "Geo"
	_piso.add_child(_piso._geo)

	# Fondo: la roca maciza (lo que hay detras de las paredes). Sigue siendo un ColorRect: no se
	# ve NUNCA (solo se dibujan los muros que tocan suelo) y ademas con la oscuridad menos.
	var fondo := ColorRect.new()
	fondo.color = _piso.color_roca
	fondo.size = _piso.gen.tam_px()
	# ...Y NO SE COME LOS CLICS. Un ColorRect nace en MOUSE_FILTER_STOP, y este es del tamaño del
	# piso ENTERO: se quedaba todos los clics sobre el mundo antes de que llegaran a nadie. No se
	# notaba porque en la mazmorra no se hace clic en el suelo, pero en la ARENA dejaba muerto el
	# boton "Colocar" del spawner: el panel respondia (sus botones son Controls y reciben el clic
	# directamente) y el clic en el suelo no llegaba nunca a _unhandled_input. Esto es decorado:
	# no atrapa nada.
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_piso._geo.add_child(fondo)

	_piso.avisos_piso._tm.clear()
	_celdas_musgo.clear()
	_piso.avisos_piso._celdas_agua.clear()
	_piso.avisos_piso._celdas_sumidero.clear()
	_celdas_losa.clear()
	_celdas_mancha.clear()
	_celdas_costra.clear()
	_celdas_brote.clear()
	_freno_mancha = 1.0
	# En un piso DE CORTE conviven dos estilos, asi que el TileSet lleva una fuente por tramo y cada
	# celda se pinta con la suya (ver Transicion). En un piso normal solo hay una y esto es lo de
	# siempre.
	_trans.preparar(_piso._piso_estilo(), _piso.gen, _semilla_del_piso())
	# En un piso de corte hay dos estilos; basta con saber si ALGUNO es de cueva para pintar suelo
	# bajo los muros (a los de piedra picada les sobra, pero no les estorba).
	_estilo_cueva = false
	for t in TerrenoSprites.tramos_de(_piso._piso_estilo()):
		if TerrenoSprites.estilo_de(t) == "cueva":
			_estilo_cueva = true
	var ts: TileSet = TerrenoSprites.tileset_de_tramos(
		TerrenoSprites.tramos_de(_piso._piso_estilo()))
	for capa in TerrenoSprites.CAPAS_ORDEN:
		var tml := TileMapLayer.new()
		tml.name = "TM_" + capa
		tml.tile_set = ts
		# POR NODO, que el proyecto no lo pone globalmente (misma nota que en enemy.gd).
		tml.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_piso._geo.add_child(tml)
		_piso.avisos_piso._tm[capa] = tml

	# --- Suelo y muro, celda a celda ---
	var sem: int = _semilla_del_piso()
	var suelo: TileMapLayer = _piso.avisos_piso._tm["suelo"]
	var muro: TileMapLayer = _piso.avisos_piso._tm["muro"]
	for y in _piso.gen.alto:
		await _Trozos.pausa()
		for x in _piso.gen.ancho:
			var c := Vector2i(x, y)
			var fte: int = _trans.fuente(c)
			if _piso._es_formacion.has(c):
				# COLUMNA de la cueva: es roca en el generador (choca y tapa la luz), pero se dibuja
				# como SUELO + una estalagmita encima, no como un trozo de pared. Pintada de muro
				# salia un azulejo plano y claro que parecia un fallo grafico: una celda de pared con
				# los cuatro lados expuestos no tiene forma de piedra suelta.
				suelo.set_cell(c, fte, TerrenoSprites.celda_para("suelo", c, 0, sem))
				if not _piso.ambiente_celdas.has(c):   # (08/12) la de ambientacion trae su dibujo (piso/ambiente.gd)
					_piso.avisos_piso._tm["columna"].set_cell(c, fte, TerrenoSprites.celda_para("columna", c, 0, sem))
			elif _piso.gen.es_suelo(c):
				suelo.set_cell(c, fte, TerrenoSprites.celda_para("suelo", c, 0, sem))
			elif DungeonGenerator.CUEVA:
				# (07/12) LA CUEVA: suelo debajo de toda la roca; la roca la pinta RocaSuave entera, con el contorno suave.
				suelo.set_cell(c, fte, TerrenoSprites.celda_para("suelo", c, 0, sem))
			elif Decorado.muro_visible(_piso.gen, c):
				# EN LA CUEVA, SUELO TAMBIEN DEBAJO DEL MURO. Su roca no llena la celda: el borde
				# ondula y deja pixeles transparentes (ver TerrenoSprites._pintar_muro_cueva), asi
				# que sin esto por esos huecos se veria el fondo negro y la pared saldria con el
				# canto comido. En la mazmorra picada de arriba la roca llena su celda y esto no
				# hace falta.
				if _estilo_cueva:
					suelo.set_cell(c, fte, TerrenoSprites.celda_para("suelo", c, 0, sem))
				# La MASCARA (por que lados esta expuesto) sale de la MISMA regla que usa el
				# musgo para trepar, y por eso vive en Decorado: si aqui y alli no contaran la
				# roca igual, el verde treparia por muros que no existen.
				var m: int = TerrenoSprites.mascara(c, func(v: Vector2i) -> bool:
					return Decorado.es_roca(_piso.gen, v))
				# CON `fte`, no con 0. Estuvo con el 0 fijo y el resultado era que en el piso 7 el
				# suelo era de cueva y las paredes seguian siendo las de la mazmorra de arriba: lo
				# canto el usuario jugando, "es entera la pared de color de los pisos otros".
				muro.set_cell(c, fte, TerrenoSprites.celda_para("muro", c, m, sem))

	if DungeonGenerator.CUEVA:
		await _TRoca.en_piso(_piso._geo, _piso.gen, TerrenoSprites.tramos_de(_piso._piso_estilo())[0], _piso._es_formacion, sem)
		await _Trozos.pausa()
		var tapon = preload("res://scripts/world/piso/ruinas_tapon.gd").montar(_piso._geo, _piso.gen)   # (09/12) las ruinas, cerradas
		preload("res://scripts/world/piso/ruinas_barrotes.gd").montar(_piso._geo, _piso.gen, tapon)   # (6b) barrotes y palanca
		preload("res://scripts/world/piso/ruinas_cofres.gd").montar(_piso._geo, _piso.gen, tapon)   # (6d) los cofres

	# --- Colision: EXACTAMENTE lo de antes ---
	var cuerpo := StaticBody2D.new()
	cuerpo.name = "Muros"
	_piso._geo.add_child(cuerpo)
	# (08/12) con la cueva, la roca choca por SU CONTORNO (piso/roca_choque.gd); aqui solo quedan las cajas de las formaciones
	await _Trozos.pausa()
	var por_contorno: bool = DungeonGenerator.CUEVA and preload("res://scripts/world/piso/roca_choque.gd").montar(cuerpo, _piso.gen)
	for r in _piso.gen.muros_fusionados():
		await _Trozos.pausa()
		if por_contorno and not (r.size == Vector2i.ONE and _piso._es_formacion.has(r.position)):
			continue
		var forma := RectangleShape2D.new()
		forma.size = Vector2(r.size) * celda
		var col := CollisionShape2D.new()
		col.shape = forma
		col.position = (Vector2(r.position) + Vector2(r.size) * 0.5) * celda
		# UNA ESTALAGMITA NO OCUPA SU CELDA ENTERA. Es una piedra en medio del suelo, no un trozo de
		# pared: si su caja fuera la celda completa, chocarias con aire a media celda de distancia
		# de ella -- se ve enseguida en cuanto la rodeas. Asi que a las formaciones (que salen del
		# fusionado como rectangulos de 1x1, porque nacen aisladas) se les da una caja a la medida
		# de lo que se dibuja: mas estrecha que alta y apoyada en el pie, que es donde esta la roca.
		#
		# La LUZ sigue tapandola entera, y es correcto: la sombra va por celdas (ver Vision) y una
		# piedra de este tamaño tapa lo que hay detras.
		if r.size == Vector2i.ONE and _piso._es_formacion.has(r.position):
			forma.size = Vector2(FORMACION_CAJA) 
			col.position = (Vector2(r.position) + Vector2(0.5, 1.0)) * celda 				- Vector2(0.0, FORMACION_CAJA.y * 0.5 + FORMACION_PIE)
		cuerpo.add_child(col)



# ------------------------------------------------------------
#  ADORNO: MUSGO Y AGUA
#
#  QUE celdas llevan cada cosa lo decide Decorado, que son datos puros y se puede mirar sin
#  arrancar una partida (ver tools/ver_terreno.gd). Aqui solo se PINTA lo que aquel decide.
#
#  Va APARTE de _construir_geometria y DESPUES de _elegir_estanque, y no es capricho de orden: el
#  riachuelo tiene que saber donde esta el lago para poder desembocar en el, y el estanque se
#  elige mas tarde (necesita saber antes cual es la sala del jefe).
# ------------------------------------------------------------
# ------------------------------------------------------------
#  LA OSCURIDAD
#
#  El nodo de niebla NO cuelga de _geo: _geo se tira entero en cada regenerar() y la niebla tiene
#  que sobrevivir al cambio de piso (si no, cada bajada crearia otra capa encima de la anterior).
#  Se crea una sola vez y en cada piso se le pasa la rejilla nueva.
# ------------------------------------------------------------
const _Trozos := preload("res://scripts/world/piso/a_trozos.gd")   # (17/12) montar repartido entre fotogramas
var _niebla: Node2D = null

func _apagar_la_luz() -> void:
	if _niebla == null or not is_instance_valid(_niebla):
		_niebla = (load("res://scripts/world/niebla.gd") as Script).new()
		_niebla.name = "Niebla"
		_piso.add_child(_niebla)
	_niebla.preparar(_piso.gen)
	_niebla.seguir_roca(_piso._geo)
	var _act = _piso.actores   # (08/12) la luz entra en las escaleras de la pared (piso/luz_escaleras)
	preload("res://scripts/world/piso/luz_escaleras.gd").abrir(_niebla.vision, [_act._pared_boca, _act._pared_bajada, _act._pared_salida])
	# LAS FLORES, aqui y no en _decorar: alli la niebla puede no existir todavia (se crea en esta
	# funcion, que corre justo despues). Van despues de preparar() porque el precalculo de su luz
	# necesita la rejilla de roca ya cargada.
	_niebla.poner_flores(_piso._celdas_flor)
	# Y los BROTES de la sala del jefe, que son la unica luz que tiene: van despues (acumulan sobre
	# las flores, no las sustituyen) y con el radio y la intensidad que pida SU jefe.
	if not _celdas_brote.is_empty():
		var jefe: EnemyData = Game.reloj_jefes.boss_del_piso(_piso._piso_construido)
		if jefe != null:
			_niebla.poner_brotes(_celdas_brote, jefe.sala_luz_radio, jefe.sala_luz_intensidad)


# Las celdas que ocupan (con holgura) las escaleras y puertas del piso, para que el riachuelo no pase
# por debajo. Salen de las MISMAS celdas que _colocar_actores y abrir_salidas: la boca (2 celdas por
# encima del centro de la entrada), la bajada (igual en la sala lejana) y la salida al pueblo de los
# pisos de jefe (3 celdas a su derecha). Se vetan aunque la bajada aun no este abierta: el agua no se
# vuelve a trazar al caer el jefe. El radio cubre la escalera de caracol entera (~5 celdas de ancho).
const RADIO_VETO_SALIDA := 3

func _celdas_de_salidas() -> Dictionary:
	var out: Dictionary = {}
	if _piso.gen.salas.is_empty():
		return out
	var entrada: Rect2i = _piso.gen.salas[0]
	var sitios: Array[Vector2i] = [entrada.get_center() + Vector2i(0, -2)]
	var lejana: Rect2i = _piso.zonas_piso._sala_mas_lejana(entrada)
	if lejana.size != Vector2i.ZERO:
		sitios.append(lejana.get_center() + Vector2i(0, -2))
		sitios.append(lejana.get_center() + Vector2i(3, -2))
	for s in sitios:
		for dy in range(-RADIO_VETO_SALIDA, RADIO_VETO_SALIDA + 1):
			for dx in range(-RADIO_VETO_SALIDA, RADIO_VETO_SALIDA + 1):
				out[s + Vector2i(dx, dy)] = true
	return out


func _decorar() -> void:
	var sem: int = _semilla_del_piso()
	var d := Decorado.new()
	# Las FLORES que alumbran son cosa de la cueva: en la mazmorra picada de arriba no hay.
	await _Trozos.aparte(d.generar.bind(_piso.gen, _piso._celda_estanque, Mod._TEstanqueRecolectables.ESTANQUE_CELDAS, sem, _estilo_cueva, _celdas_de_salidas()))
	_celdas_musgo = d.musgo
	# El riachuelo y el lago van en capas SEPARADAS (uno corre, el otro esta en calma) pero son una
	# sola lamina: `_lamina` es la union, y es contra ella contra la que se calculan las dos
	# mascaras para que en la desembocadura no haya orilla. Ver _pintar_capa.
	_piso.avisos_piso._celdas_agua = d.agua
	_celdas_agua_dir = d.agua_dir
	_piso.estanque_recolectables._celdas_lago = d.lago
	_piso.estanque_recolectables._celdas_hondo = d.lago_hondo
	var lamina: Dictionary = d.agua.duplicate()
	for c in d.lago:
		lamina[c] = true
	# El lago engordado una celda, para el merodeo de los enemigos (ver celda_en_estanque). Se
	# precalcula porque lo pregunta CADA bicho del piso cada vez que elige a donde ir.
	_piso.estanque_recolectables._lago_d1 = Decorado._dilatar(_piso.estanque_recolectables._celdas_lago, 1)
	_piso.avisos_piso._celdas_sumidero = d.sumidero
	_piso._celdas_flor = d.flor
	# EL MUSGO NO ENTRA EN LA SALA DEL JEFE. La sala tiene su propio material y su propio color, y el
	# verde del musgo encima lo emborronaba: se veian dos manchas discutiendo por la misma celda. Lo
	# que crece ahi es lo SUYO (la costra y los brotes), que es justo lo que la hace suya.
	if _piso.memoria_piso._boss_sala.size != Vector2i.ZERO:
		for c in _celdas_musgo.keys():
			if _piso.memoria_piso._boss_sala.grow(1).has_point(c):
				_celdas_musgo.erase(c)
				_piso._celdas_flor.erase(c)
	# EL AGUA, con su RUMBO: cada celda del cauce sabe hacia donde corre (Decorado.agua_dir) y la
	# baldosa se coloca girada hacia alli. Antes se pintaban todas como venian del atlas, o sea
	# corriendo hacia abajo, y un tramo que iba de lado se veia con la corriente cruzada.
	if DungeonGenerator.CUEVA:
		_TChoqueAgua.poner(_piso._geo, d.agua, d.puentes, d.lago)   # (07/12) el arroyo no se pisa (salvo la orilla y los puentes)
	if DungeonGenerator.CUEVA:
		# (07/12, el jefe: "prepara el agua para las formas de la mazmorra nueva") las MISMAS baldosas, recortadas por un
		# contorno suave (agua_forma.gd): orilla en curva, a pixel gordo. Los cruces (cruces_agua.gd) esperan a que el agua
		# este bien ("si metemos los puentes sin modificar esto primero no nos sirve de nada").
		var tramo_agua: String = TerrenoSprites.tramos_de(_piso._piso_estilo())[0]
		var f: Dictionary = await _TAguaForma.preparar(_piso.gen, d.agua, d.lago, d.agua_dir, d.agua_lento,
			TerrenoSprites._rampa(tramo_agua, "agua"), TerrenoSprites._rampa(tramo_agua, "suelo"))
		# (07/12) UNA SOLA AGUA: el arroyo con las baldosas tranquilas del lago (sin junta en la desembocadura); la corriente
		# la ponen las rayitas de la tarjeta (agua_forma.gdshader).
		_piso.set_meta("campo_agua", f["campo"])   # (para los peces: estanque_recolectables -> fishing_spot.hay_agua)
		var quieta: Dictionary = f["rio"].duplicate()
		quieta.merge(f["lago"])
		await _Trozos.pausa()
		_pintar_capa("lago", quieta, sem, f["todo"])
		await _Trozos.pausa()
		# (lo hondo del lago sale del mapa de profundidad de la tarjeta: su velo de baldosas no se pinta)
		for capa in ["agua", "lago", "hondo"]:
			var tml: TileMapLayer = _piso.avisos_piso._tm.get(capa, null)
			if tml != null:
				tml.material = f["material_hondo"] if capa == "hondo" else f["material"]
		# (08/12, el agua ya esta: "en esa ultima estaba encerrado") LOS CRUCES encima: arco donde el arroyo baja, pasaderas
		# donde va de lado. Sin dibujarlos se podia pasar por ellos pero no se veia por donde.
		var con_lago: Dictionary = d.agua.duplicate()
		con_lago.merge(d.lago)
		await _TCruces.poner(_piso._geo, d.cruces, tramo_agua, sem, con_lago)
	else:
		_pintar_capa("agua", d.agua, sem, lamina, d.agua_dir)
		_pintar_capa("lago", _piso.estanque_recolectables._celdas_lago, sem, lamina)
		# El fondo del lago va DETRAS de las dos: es un velo que ahonda el agua, y tiene que quedar
		# debajo de todo lo demas que se pinte encima.
		_pintar_capa("hondo", _piso.estanque_recolectables._celdas_hondo, sem)
	_pintar_capa("sumidero", _piso.avisos_piso._celdas_sumidero, sem)
	await _Trozos.pausa()
	_pintar_capa("musgo", _celdas_musgo, sem)
	await _Trozos.pausa()
	# La flor va DESPUES del musgo: crece en el.
	_pintar_capa("flor", _piso._celdas_flor, sem)
	# Y lo ULTIMO, la sala del jefe: lo suyo va por encima de todo lo demas del piso.
	_decorar_sala_jefe()


# ------------------------------------------------------------
#  DE QUE ESTA HECHA LA SALA DEL JEFE
#  La sala ya es mas grande y con los accesos mas anchos (ver SALA_JEFE_MULT); esto es el material.
#  Cuatro motivos en gris que se tiñen con el color de SU jefe, y cuanto hay de cada uno lo dicen
#  los campos sala_* de su EnemyData: la del Rey Slime se la come el limo azul, la del Minotauro es
#  piedra enlosada. Ver TerrenoSprites (bloque de CAPAS).
#
#  NO ES UN CORTE EN LA PUERTA. Igual que el cambio de tramo del piso 7 no pasa de un estilo al otro
#  de golpe, su material SALE POR LOS PASILLOS: en la sala esta entero y segun te alejas por el
#  acceso se va quedando en parches, hasta desaparecer. Con capas de baldosas no se puede bajar el
#  alfa celda a celda, asi que el degradado se hace por DENSIDAD -- se pintan cada vez menos celdas,
#  que es lo mismo que hace un tramo de mezcla con sus escalones.
#
#  RNG PROPIO (semilla + 4099, como el estanque con +2027): asi tocar esto no mueve ni el trazado ni
#  las vetas, y el invitado calcula lo mismo sin que viaje nada por la red.
# ------------------------------------------------------------
const SALA_JEFE_DEGRADADO := 7   # celdas de pasillo por las que se va deshaciendo su material

func _decorar_sala_jefe() -> void:
	if _piso.memoria_piso._boss_sala.size == Vector2i.ZERO:
		return
	var data: EnemyData = Game.reloj_jefes.boss_del_piso(_piso._piso_construido)
	if data == null:
		return
	_freno_mancha = data.sala_freno
	var rng := RandomNumberGenerator.new()
	rng.seed = _semilla_del_piso() + 4099

	# Cuanto "manda" su material en cada celda: 1 dentro de la sala y bajando por los pasillos.
	var peso: Dictionary = _peso_sala_jefe()
	var sem_mancha: int = _semilla_del_piso() + 4231
	for c in peso:
		var p: float = float(peso[c])
		# EL AGUA MANDA SOBRE LO SUYO. Un riachuelo puede cruzar cualquier sala, la del jefe incluida
		# (el trazado del agua no sabe de jefes, y esta bien que no lo sepa: un rio que esquivara una
		# sala se veria antinatural). Pero enlosar el cauce o llenarlo de baba lo borraria, asi que
		# donde hay lamina de agua no se pinta nada suyo: el rio la cruza y se le ve cruzarla.
		if _piso.avisos_piso._celdas_agua.has(c) or _piso.estanque_recolectables._celdas_lago.has(c) or _piso.avisos_piso._celdas_sumidero.has(c):
			continue
		if _piso.gen.es_suelo(c):
			# LA LOSA es el suelo de la sala: va a dados celda a celda, y las que fallan dejan ver la
			# roca de debajo (un enlosado viejo al que le faltan piezas).
			if _dado(rng, data.sala_losa * p):
				_celdas_losa[c] = true
			# LA MANCHA, en cambio, va por CHARCOS y no a dados sueltos: con un dado por celda salia
			# una alfombra picada de agujeros que se leia como "el suelo es azul", no como baba
			# derramada. Con el ruido a escala de mapa (el mismo que reparte el musgo) salen pozas de
			# varias celdas con su forma, y entre ellas se ve el suelo.
			if data.sala_mancha > 0.0:
				var m: float = Decorado.mancha(c, sem_mancha, 3)
				if m > 1.0 - data.sala_mancha * p:
					_celdas_mancha[c] = true
		elif Decorado.muro_visible(_piso.gen, c):
			if _dado(rng, data.sala_costra * p):
				_celdas_costra[c] = true
	# Los BROTES solo dentro de la sala: son su luz, y desperdigados por el pasillo delatarian el
	# camino desde media pantalla.
	for c in _celdas_mancha.keys() + _celdas_losa.keys():
		if _en_sala_jefe(c) and _dado(rng, data.sala_brote * 0.35):
			_celdas_brote[c] = true

	var sem: int = _semilla_del_piso()
	_pintar_capa("losa", _celdas_losa, sem)
	_pintar_capa("limo", _celdas_mancha, sem)
	_pintar_capa("costra", _celdas_costra, sem)
	_pintar_capa("brote", _celdas_brote, sem)
	_tenir_sala_jefe(data.sala_color)


func _dado(rng: RandomNumberGenerator, prob: float) -> bool:
	return prob > 0.0 and rng.randf() < prob


func _en_sala_jefe(c: Vector2i) -> bool:
	return _piso.memoria_piso._boss_sala.size != Vector2i.ZERO and _piso.memoria_piso._boss_sala.has_point(c)


# Cuanto manda el material del jefe en cada celda: 1.0 en su sala y cayendo con la DISTANCIA ANDANDO
# desde ella (no en linea recta: en recta el material aparecería al otro lado de un muro, en la sala
# de al lado). Se recorre a lo ancho desde el borde de la sala, SALA_JEFE_DEGRADADO celdas.
func _peso_sala_jefe() -> Dictionary:
	var peso: Dictionary = {}
	var cola: Array[Vector2i] = []
	for y in range(_piso.memoria_piso._boss_sala.position.y - 1, _piso.memoria_piso._boss_sala.end.y + 1):
		for x in range(_piso.memoria_piso._boss_sala.position.x - 1, _piso.memoria_piso._boss_sala.end.x + 1):
			var c := Vector2i(x, y)
			peso[c] = 1.0
			cola.append(c)
	var paso: int = 0
	while paso < SALA_JEFE_DEGRADADO and not cola.is_empty():
		paso += 1
		# Cae con el CUADRADO de lo que llevas andado: el material se acaba pronto, y lo que dura
		# hasta el final son cuatro parches sueltos en vez de una alfombra que se va aclarando.
		var p: float = pow(1.0 - float(paso) / float(SALA_JEFE_DEGRADADO + 1), 2.0)
		var siguiente: Array[Vector2i] = []
		for c in cola:
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var v: Vector2i = c + d
				if peso.has(v):
					continue
				# Se propaga por el SUELO; el muro se apunta pero no sigue (o la costra treparia por
				# la roca hasta la otra punta del piso).
				if _piso.gen.es_suelo(v):
					peso[v] = p
					siguiente.append(v)
				elif Decorado.muro_visible(_piso.gen, v):
					peso[v] = p
		cola = siguiente
	return peso


# El COLOR de su sala. Los cuatro motivos se dibujan en gris a proposito (ver TerrenoSprites), asi
# que el tinte va aqui, en la capa entera. Vale porque hay como mucho UN jefe por piso: la capa es
# suya y de nadie mas.
func _tenir_sala_jefe(col: Color) -> void:
	# La LOSA se queda SIN teñir: es piedra, y el suelo de su sala tiene que seguir leyendose como
	# suelo. Teñida tambien, la sala entera salia de un solo color y parecia una piscina en vez de
	# una sala enlosada con la baba del bicho encima. Lo que lleva su color es lo que ES suyo: la
	# mancha, la costra que trepa y los brotes que alumbran.
	for capa in ["limo", "costra", "brote"]:
		var tml: TileMapLayer = _piso.avisos_piso._tm.get(capa, null)
		if tml != null:
			tml.modulate = col


# Lo que FRENA el suelo bajo 'pos' (1.0 = nada). Hoy solo lo hacen los charcos de la sala del jefe:
# el limo del Rey Slime se pega a los pies. Lo pregunta el jugador en cada frame, asi que es un
# diccionario y una division, nada mas. Ver player._physics_process.
func freno_en(pos: Vector2) -> float:
	if _freno_mancha >= 1.0 or _celdas_mancha.is_empty():
		return 1.0
	return _freno_mancha if _celdas_mancha.has(_piso.avisos_piso.celda_de_px(pos)) else 1.0



# Vuelca un conjunto de celdas en su TileMapLayer, calculando la mascara de cada una contra las
# OTRAS DE SU MISMA CAPA (que es lo que hace que la mancha tenga orilla y el riachuelo, cauce).
#
# `contra` deja calcular la mascara contra OTRO conjunto que el que se pinta, y existe por el
# riachuelo y el lago: son dos capas (una corre y la otra no) pero una sola lamina de agua, asi que
# cada una mira a la UNION. Sin esto, en la celda donde el riachuelo desemboca las dos se verian
# borde la una a la otra y dibujarian una orilla con espuma en medio del agua.
# 'dirs' (celda -> Vector2i) es para el AGUA: la baldosa esta dibujada corriendo hacia el sur y el
# riachuelo va a donde va, asi que se coloca GIRADA hacia su rumbo (ver TerrenoSprites.giro_para).
# Sin direcciones, todo se pinta como siempre.
func _pintar_capa(capa: String, celdas: Dictionary, sem: int, contra: Dictionary = {},
		dirs: Dictionary = {}, freno: Dictionary = {}) -> void:
	var tml: TileMapLayer = _piso.avisos_piso._tm.get(capa, null)
	if tml == null or celdas.is_empty():
		return
	var vecinas: Dictionary = contra if not contra.is_empty() else celdas
	var soy := func(v: Vector2i) -> bool: return vecinas.has(v)
	for c in celdas:
		var m: int = TerrenoSprites.mascara(c, soy)
		var giro: int = TerrenoSprites.giro_para(dirs.get(c, Vector2i.ZERO)) if not dirs.is_empty() \
			else 0
		# Con la fuente de SU celda: en un piso de corte, el musgo y el agua que caen dentro de la
		# burbuja de entrada tienen que salir del tramo viejo, o se veria musgo de cueva creciendo
		# en una pared de mazmorra de piedra.
		# (07/12) el agua que frena va con la fuente de su escalon (TerrenoSprites.FRENO)
		tml.set_cell(c, _trans.fuente(c) + TerrenoSprites.FRENO_FUENTE * int(freno.get(c, 0)), TerrenoSprites.celda_para(capa, c, m, sem, giro),
			TerrenoSprites.transformada(giro))
# La CAJA con la que se choca contra una estalagmita, en px, y cuanto se levanta del borde de
# abajo de su celda. Sale de lo que dibuja TerrenoSprites._pintar_columna: si no coinciden, chocas
# con aire. Es un pelin mas estrecha que el dibujo a proposito -- entre rozar una piedra que se ve
# y quedarse trabado en uno que no, es mejor lo primero.
# MEDIDO contra los pixeles que de verdad dibuja TerrenoSprites._pintar_columna, no a ojo: sus
# variantes ocupan x 9..23 (13-15 px de ancho) y llegan hasta y=28. La primera version tenia 20 px
# de ancho, o sea TRES PIXELES DE AIRE A CADA LADO con los que se chocaba -- en una pared larga eso
# no se nota, pero en una piedra suelta que rodeas de cerca es lo que hacia que pareciera rota.
#
# Va un pelin MAS ESTRECHA que el dibujo mas estrecho, a proposito: entre rozar visualmente una
# piedra y quedarse trabado en aire, siempre lo primero.
const FORMACION_CAJA := Vector2(13.0, 20.0)
const FORMACION_PIE := 3.0
