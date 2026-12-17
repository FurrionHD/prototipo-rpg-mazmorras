# ============================================================
#  combat_figuras_mapa.gd  (tema de la pantalla de combate: combat.figuras_mapa)
#  LAS FICHAS, CUANDO SE PELEA EN EL MAPA: cada tarjeta deja de estar en una fila y pasa a flotar
#  SOBRE SU CUERPO, el de verdad, el que anda por la mazmorra.
#
#  LA IDEA, Y POR QUE ASI. La tentacion es montar tarjetas nuevas para el mapa. Seria un error: la
#  tarjeta de combat_figuras no es una caja con un numero, es el sitio del que cuelgan la barra de
#  vida, los chips de estado, el tinte de cadaver, el borde de seleccion, el cursor de objetivo, las
#  embestidas de CombatFX y el clic que elige objetivo. Todo eso ya funciona y esta probado.
#
#  Asi que aqui NO se construye nada: se MUDAN las que ya hizo el montaje de siempre. Se sacan de su
#  banda, se cuelgan de una capa suelta y cada fotograma se les pone la posicion de su cuerpo. El
#  resto de la pantalla (_update_hp, los chips, las altas, los efectos) sigue encontrandose los
#  mismos _bloques de siempre y no se entera de nada.
#
#  Y SE LES QUITA EL HUECO DEL SPRITE, que en la fila reservaba 208 px para dibujar al bicho. Aqui el
#  bicho ya esta dibujado: es el que anda por el mapa. Lo que flota es solo la ficha.
#
#  QUE FLOTA Y QUE NO (decidido mirando como lo hacen los Trails):
#    TUS PERSONAJES     nada. Sus barras se leen ARRIBA, en la fila del grupo del HUD del mapa (ver
#                       player.imbue_barras._rehacer_barras), que ya las pinta. Tenerlas en los dos sitios era
#                       pintar lo mismo dos veces, y una de las dos copias tapaba la pelea.
#    LOS ENEMIGOS       una barrita de vida y ya: sin panel, sin nombre, sin cifras. Con siete
#                       combatientes en un corro de dos celdas, una tarjeta entera por cabeza no cabe
#                       ni encogida.
#    EL APUNTADO        ese SI, entero: nombre, numero, HP con cifras y chips a tamaño normal. Es al
#                       unico al que estas mirando cuando eliges, y es donde hace falta el detalle.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
var _pantalla: Pantalla = null


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# Lo que se deja de aire entre la coronilla del bicho y su barra, en pixeles de MUNDO (se escala con
# el zoom igual que el bicho, para que la barra le siga pegada de lejos y de cerca).
const SOBRE_LA_CABEZA := 4.0

# --- EL MODO MINI -------------------------------------------------------------------------------
# LA BARRA MIDE LO QUE MIDE EL BICHO. No un ancho fijo: una rata y el Rey Slime no pueden llevar la
# misma barra, porque lo que dice de un vistazo cual es la de cada uno es estar a su medida. El
# ancho sale de su forma de colision, que enemy.mutacion_bicho._aplicar_colision ya deja a la medida del cuerpo, y
# se pasa a pixeles de PANTALLA con la escala de la transformada de canvas (que es el zoom de la
# camara: un bicho lejano tiene la barra mas corta, como debe ser).
const ANCHO_CUERPO_POR_DEFECTO := 32.0   # los que no declaran forma (todavia son un ColorRect)
# Y un suelo, porque una barra de 12 px no se lee ni se puede pulsar.
const ANCHO_MINI_MIN := 28.0
const ALTO_BARRA_MINI := 5.0
# El hueco de los chips, y a que escala se dibujan dentro. Se escala el ENVOLTORIO en vez de tocar
# StatusChip.crear porque los chips se borran y se rehacen en CADA _update_hp (ver
# combat_efectos._refrescar_chips): lo que se le haga a un chip suelto no dura ni un golpe.
const ALTO_CHIPS_MINI := 24.0   # (08/12) el chip de la carga entero (24 px): a 14 se cortaba
const ESCALA_CHIPS_MINI := 1.0   # (08/12) ya solo va la carga, y tiene que leerse bien

var _capa: Control = null
var _fichas: Array = []   # [{bloque: Dictionary, cuerpo: Node2D}]
var _mudados: int = 0     # cuantos bloques de _bloques se han mudado ya (ver seguir: los que entran)


# Muda todas las fichas al mapa. Se llama DESPUES del _setup_ui de siempre: para entonces los
# bloques ya existen, con su numero, su barra y sus chips.
func montar() -> void:
	_capa = Control.new()
	_capa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# La capa no atrapa nada, pero sus hijos si: el clic que elige objetivo sigue siendo de la
	# tarjeta, como en la fila.
	_capa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.clip_contents = false
	_capa.process_mode = Node.PROCESS_MODE_ALWAYS
	_pantalla.add_child(_capa)
	# AL FONDO, DEBAJO DEL HUD (08/10, playtest: "si hay un enemigo bajo los botones de accion, pulsa al enemigo en vez de
	# hacerse la accion"). Se montaba la ultima, encima de la barra de acciones, la linea de tiempo y el registro, y el
	# cristal de clic de un bicho que quedara detras de un boton se llevaba el clic. Las fichas sobre los cuerpos son
	# MUNDO: lo que esta pegado a los bordes de la pantalla manda.
	_pantalla.move_child(_capa, 0)

	for i in _pantalla._bloques.size():
		_mudar(_pantalla._bloques[i], _cuerpo_enemigo(i))
	_mudados = _pantalla._bloques.size()
	# LOS ALIADOS NO SE MUDAN: sus barras salen arriba, no debajo suyo. Sus columnas se quedan donde
	# las dejo el montaje, dentro de una banda con visible=false, asi que siguen existiendo enteras:
	# _update_hp, _refrescar_chips y las altas a media pelea se las encuentran igual que siempre y no
	# se enteran de que nadie las mira.
	seguir()


# Recoloca cada ficha sobre su cuerpo. Se llama cada fotograma desde la pantalla: los cuerpos se
# mueven (en su turno, o porque el mundo sigue vivo en multi) y la camara tambien puede.
func seguir() -> void:
	# LOS QUE ENTRAN A MEDIA PELEA con ficha NUEVA (un refuerzo que no reutiliza el hueco de un cadaver
	# se añade al final de _bloques): montar() solo mudo a los que habia, y este se quedaria escondido
	# en la banda invisible, sin barra y sin poder pulsarlo.
	while _mudados < _pantalla._bloques.size():
		_mudar(_pantalla._bloques[_mudados], _cuerpo_enemigo(_mudados))
		_mudados += 1
	# El TAMAÑO antes que el SITIO: la ficha se coloca centrada sobre el cuerpo usando su ancho y su
	# alto, asi que si va a cambiar de tamaño tiene que hacerlo antes de que se le calcule el sitio.
	refrescar_mini()
	for f in _fichas:
		var col: Control = f["bloque"].get("columna")
		if not is_instance_valid(col):
			continue
		var cuerpo: Node2D = _cuerpo_de_ficha(f)
		if cuerpo == null:
			# Un cuerpo que ya no esta (murio y se lo llevaron): la ficha se queda donde estaba en vez
			# de saltar a la esquina. Ya se apagara sola por el camino de siempre.
			continue
		# LA CRIA QUE AUN NO SE HA FORMADO (09/10, el jefe: "que la barra de vida salga cuando ya se han formado en el
		# suelo, no en el aire") no lleva barra: ni escondida en el Rey, ni volando, ni mientras se levanta del charco.
		# Solo se la quita y se la devuelve esto (la marca), para no pisar a quien apaga la de un muerto.
		if _pantalla.turno_mapa.crias.cria_sin_formar(cuerpo):
			if col.visible:
				col.visible = false
				col.set_meta(&"oculta_cria", true)
			continue
		if col.has_meta(&"oculta_cria"):
			col.remove_meta(&"oculta_cria")
			col.visible = true
		# EN LAS SOMBRAS (30/10, la rata sombria): ni barra ni clic. La marca es suya, como la de la cria.
		var idx: int = int((f["bloque"] as Dictionary).get("idx", -1))
		var zona_s: Control = f.get("zona")
		# (18/11) salvo en el turno de quien lleva Ecolocalizacion (Combatant.ve_sombras): ahi se le ve y se le puede elegir.
		if idx >= 0 and idx < _pantalla._enemies.size() and _pantalla._enemies[idx].en_sombras() and not Combatant.ve_sombras:
			if col.visible:
				col.visible = false
				col.set_meta(&"oculta_sombra", true)
			if is_instance_valid(zona_s):
				zona_s.mouse_filter = Control.MOUSE_FILTER_IGNORE
			continue
		if col.has_meta(&"oculta_sombra"):
			col.remove_meta(&"oculta_sombra")
			col.visible = true
			if is_instance_valid(zona_s):
				zona_s.mouse_filter = Control.MOUSE_FILTER_STOP
		# EL TROZO DE MURO ENTERO, sin barra (14/12): salia antes que el muro y lo delataba. En cuanto le pegan, la enseña.
		if idx >= 0 and idx < _pantalla._enemies.size() and _pantalla._enemies[idx].es_muro:
			col.modulate.a = 0.0 if _pantalla._enemies[idx].current_hp >= _pantalla._enemies[idx].max_hp else 1.0
		# De MUNDO a PANTALLA. La pelea vive en un CanvasLayer, al que la camara de la mazmorra no le
		# afecta; el cuerpo si esta bajo la camara. Esta transformada es la que cruza los dos mundos.
		var cuerpo_px: Rect2 = _rect_cuerpo_px(cuerpo)
		# EL TAMAÑO SE LE IMPONE, no se le pregunta. Un Control suelto se queda con el 'size' que
		# tenia en su fila -- y ahi la columna reservaba 208 px para el sprite del bicho. Aunque ese
		# hueco se oculte al mudarla, el size viejo no se encoge solo: la ficha se coloca restando su
		# alto, asi que salia flotando doscientos pixeles por encima de la cabeza del bicho, sin nada
		# debajo que la explicara.
		var tam: Vector2 = col.get_combined_minimum_size()
		if not col.size.is_equal_approx(tam):
			col.size = tam
		# Centrada sobre el bicho y apoyada en su coronilla, que es el borde de ARRIBA de su cuerpo.
		var aire: float = SOBRE_LA_CABEZA * cuerpo.get_global_transform_with_canvas().get_scale().y
		col.position = Vector2(cuerpo_px.get_center().x - tam.x * 0.5,
			cuerpo_px.position.y - aire - tam.y)

		# Y el cristal del clic, justo encima del cuerpo: el mismo rectangulo que ocupa el bicho.
		var zona: Control = f.get("zona")
		if is_instance_valid(zona):
			zona.position = cuerpo_px.position
			zona.size = cuerpo_px.size


# ¿Cae 'p' (de la pantalla) sobre la columna de uno de los mios en el HUD de arriba? Ver combat._has_point.
func sobre_mis_barras(p: Vector2) -> bool:
	if _pantalla.turno_mapa == null:
		return false
	var jug: Node = _pantalla.turno_mapa._jugador_local()
	return jug != null and jug.pj_en_pantalla(p) != null


# Saca una ficha de su banda y la cuelga de la capa suelta, sin su hueco de sprite.
func _mudar(bloque: Dictionary, cuerpo: Node2D) -> void:
	var col: Control = bloque.get("columna")
	if not is_instance_valid(col):
		return
	var padre: Node = col.get_parent()
	if padre != null:
		padre.remove_child(col)
	# Un Container le reescribiria la position en cada re-layout, y aqui la position es nuestra: la
	# capa es un Control pelado a proposito (el mismo motivo por el que la tarjeta va dentro de un
	# 'wrap', ver combat_figuras._crear_bloque).
	_capa.add_child(col)
	col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	# FUERA EL HUECO DEL SPRITE: aqui el cuerpo lo pone el mapa.
	var hueco: Control = bloque.get("actor_wrap")
	if is_instance_valid(hueco):
		hueco.visible = false
		hueco.custom_minimum_size = Vector2.ZERO

	var ficha: Dictionary = {"bloque": bloque, "cuerpo": cuerpo}
	bloque["en_mapa"] = true   # (08/12) encima del bicho solo su carga (combat_efectos._refrescar_chips)
	# AL BICHO SE LE PULSA ENCIMA. En la fila eso lo hacia el hueco del sprite, que aqui no existe:
	# el bicho lo pinta el mapa, y el mapa no es un Control, asi que no recibe clics de interfaz. Se
	# le pone delante un cristal del tamaño de su cuerpo, invisible y sin nada dentro, que se coloca
	# sobre el en seguir(). El clic lo atiende el MISMO sitio que el de la tarjeta, asi que pulsar el
	# bicho y pulsar su barra son literalmente lo mismo.
	if int(bloque.get("idx", -1)) >= 0:
		var zona := Control.new()
		zona.mouse_filter = Control.MOUSE_FILTER_STOP
		zona.gui_input.connect(_pantalla.figuras._on_bloque_gui_input.bind(int(bloque["idx"])))
		_capa.add_child(zona)
		# POR DEBAJO de las fichas: donde se solapen el cristal de un bicho y la barra de otro, manda
		# la barra, que es la que estas viendo.
		_capa.move_child(zona, 0)
		ficha["zona"] = zona

	_fichas.append(ficha)


# --- MINI O ENTERA -----------------------------------------------------------------------------

# Pone cada ficha en su tamaño. SIEMPRE MINI, tambien la del apuntado: sobre el tablero solo hay
# barras a la medida de cada cuerpo, y el detalle del que apuntas sale en sitio fijo, en la columna
# derecha (ver combat_ficha_objetivo). Asi la fila de barras no cambia de forma segun a quien mires.
#
# SE LLAMA CADA FOTOGRAMA, desde seguir(). Es gratis porque _poner_mini no escribe nada si la ficha
# ya esta como toca: lo que cuesta es el re-layout que dispara un custom_minimum_size, y eso solo
# pasa cuando el bicho cambia de tamaño en pantalla.
func refrescar_mini() -> void:
	for f in _fichas:
		if _cuerpo_de_ficha(f) != null:
			_poner_mini(f, true)


# EL CUERPO DE UNA FICHA, BUSCADO CADA VEZ y no guardado. En multi el cuerpo de un bicho es su copia
# de red (remote_enemy), y esa copia se BORRA cuando su dueño la retira, al desconectarse o al
# cambiar de lugar -- y a veces se vuelve a crear otra. Con el nodo guardado desde el montaje, la
# ficha se quedaba apuntando a uno ya liberado y cada fotograma reventaba ("previously freed").
# Buscandolo por el mismo sitio que todo lo demas (turno_mapa.cuerpo_de), si no esta sale null y si
# lo han vuelto a crear se encuentra el nuevo.
func _cuerpo_de_ficha(f: Dictionary) -> Node2D:
	var idx: int = int((f["bloque"] as Dictionary).get("idx", -1))
	var cuerpo: Node2D = _cuerpo_enemigo(idx)
	f["cuerpo"] = cuerpo
	return cuerpo


# DONDE ESTA EL CUERPO DEL BICHO EN LA PANTALLA, y cuanto ocupa. Su forma de colision, que
# enemy.mutacion_bicho._aplicar_colision ya deja a la medida de cada uno, pasada a pixeles de pantalla.
#
# SE MIDE, NO SE SUPONE. Antes esto era una constante de 52 px "porque los cuerpos tienen el origen
# en los pies"... que es verdad DEL JUGADOR (ver player.tscn) y no de los bichos, que lo tienen en
# el centro. Con la constante, la barra y la zona de clic se plantaban sesenta pixeles por encima
# del centro del bicho: la barra flotaba en el aire y el clic caia donde no habia nada. Y tampoco
# escalaba con el zoom, asi que el desajuste cambiaba con el tamaño de la arena.
#
# SE MIDE EL DIBUJO, NO LA COLISION. Esto empezo midiendo la forma de colision y estaba mal: la
# colision de un Trent es su TRONCO, no el arbol, asi que la barra le salia metida dentro del cuerpo
# a media altura en vez de encima. Lo que hay que medir es lo que SE VE, que es su sprite: es lo que
# el jugador reconoce como "el bicho" y es lo que tiene que ser pulsable entero.
#
# Cada enemigo trae el suyo y son de tamaños muy distintos (los bichos grandes se dibujan con MAS
# celdas, ver SpriteLienzo.UNIDADES_POR_CELDA), asi que esto sale especifico para cada uno sin una
# sola linea de casos particulares: se le pregunta a SU sprite por SU fotograma de ahora mismo.
#
# La transformada de canvas del sprite ya lleva dentro las dos escalas -- la suya (que es la que
# hace grande al Rey Slime) y el zoom de la camara -- asi que el rectangulo sale ya en pixeles de
# pantalla y sigue al bicho cuando se acerca o se aleja.
func _rect_cuerpo_px(cuerpo: Node2D) -> Rect2:
	if not is_instance_valid(cuerpo):
		return Rect2()

	# POR TIPO Y NO POR NOMBRE. El bicho de tu maquina lo trae la escena y su sprite se llama
	# "AnimatedSprite"; el del ESPEJO se construye por codigo (ver remote_enemy) y se queda con el
	# nombre que le pone Godot. Buscando por nombre, en multi no se encontraba ninguno y todas las
	# barras caian al tamaño por defecto.
	var spr: AnimatedSprite2D = null
	var cr: ColorRect = null
	for hijo in cuerpo.get_children():
		if spr == null and hijo is AnimatedSprite2D and (hijo as CanvasItem).visible:
			spr = hijo
		elif cr == null and hijo is ColorRect and (hijo as CanvasItem).visible:
			cr = hijo

	if spr != null and spr.sprite_frames != null:
		var tex: Texture2D = spr.sprite_frames.get_frame_texture(spr.animation, spr.get_frame())
		if tex != null:
			# LA LONA NO ES EL BICHO, y el bicho va CENTRADO en su origen.
			#
			# Dos cosas, las dos comprobadas pintando la caja encima del bicho y mirandola:
			#
			# 1) get_size() de un fotograma devuelve la HOJA entera (la del Trent mide 306x216), que
			#    es muchisimo mas de lo que hay dibujado (50x82). Midiendo la hoja, la barra salia
			#    cinco veces mas ancha que el bicho y muy por encima de su cabeza.
			# 2) Pero get_image() SI devuelve ya el recorte -- por eso get_used_rect empieza siempre
			#    en (0,0) --, asi que su posicion no dice donde cae el dibujo dentro de la hoja.
			#    Restarle media hoja mandaba la caja del Trent doscientos pixeles a la izquierda,
			#    fuera de la arena.
			#
			# Lo que vale es el TAMAÑO de lo pintado, puesto alrededor del origen del sprite, que es
			# donde se ve el bicho.
			# Y CENTRADA EN EL DIBUJO, no en su origen (04/11, playtest: el jabali de lado lleva el dibujo 3-4 unidades
			# corrido hacia el morro, y la barra quedaba descuadrada con el). Lo corrido es de cada pose.
			return _rect_de(spr, _tam_pose(spr), spr.centered, spr.offset + _centro_pose(spr))

	# Los que todavia no tienen arte son un ColorRect, y enemy._aplicar_escala ya lo deja a su
	# tamaño. Se mide igual: el nodo que pinta, preguntado por lo que ocupa.
	# Sin desfase: la transformada de un Control YA lleva dentro su position (el ColorRect del bicho
	# esta puesto en -16,-16 para salir centrado), asi que su origen ya es la esquina de arriba.
	if cr != null:
		return _rect_de(cr, cr.size, false, Vector2.ZERO)

	var lado: float = ANCHO_CUERPO_POR_DEFECTO
	return _rect_de(cuerpo, Vector2(lado, lado), true, Vector2.ZERO)


# QUE TROZO DE LA TEXTURA ESTA PINTADO, en pixeles de la textura. Image.get_used_rect da justo eso:
# la caja que envuelve a todo lo que no es transparente.
#
# CACHEADO POR TEXTURA porque get_image baja la imagen de la tarjeta grafica, y esto se pregunta en
# cada fotograma y por cada bicho. Las texturas de un bicho son las mismas para todos los de su
# especie (SpritesEnemigo las genera una vez), asi que el cache se llena con unas pocas entradas y
# se queda quieto.
static var _cache_pintado := {}
static var _cache_pose := {}
# CON TOPE (19/11, el simulador cazo que crecian sin parar): las texturas de los bichos se sueltan al salir del piso y al
# volver se leen de nuevo, con otro id, y lo viejo se quedaba aqui para siempre. Pasado el tope se vacian (se rehacen
# solas, cada entrada es una medida de un momento).
const TOPE_CACHE := 20000


# LO QUE OCUPA LA POSE ENTERA, no el fotograma suelto: el mayor de todos los fotogramas de la
# animacion que esta corriendo.
#
# Un bicho andando cambia de fotograma varias veces por segundo, y en unos ocupa mas que en otros
# (levanta una pata, se estira). Midiendo el fotograma de ahora mismo, la barra cambiaba de ancho al
# ritmo de la animacion: temblaba. Con la pose entera se queda quieta mientras hace lo mismo, y solo
# cambia cuando cambia de pose o de direccion -- que ahi SI tiene que cambiar, porque una rata de
# lado ocupa el triple que de frente.
func _tam_pose(spr: AnimatedSprite2D) -> Vector2:
	var sf: SpriteFrames = spr.sprite_frames
	var clave: String = "%d/%s" % [sf.get_instance_id(), spr.animation]
	if _cache_pose.has(clave):
		return _cache_pose[clave]
	if _cache_pose.size() >= TOPE_CACHE:
		_cache_pose.clear()
	var tam := Vector2.ZERO
	for i in sf.get_frame_count(spr.animation):
		var t: Texture2D = sf.get_frame_texture(spr.animation, i)
		if t != null:
			var s: Vector2i = _pintado_de(t).size
			tam = Vector2(maxf(tam.x, float(s.x)), maxf(tam.y, float(s.y)))
	_cache_pose[clave] = tam
	return tam

# Cuanto va corrido el dibujo de la pose respecto al centro de su lona (las hojas van recortadas y el 'margin' del
# AtlasTexture repone el hueco: ahi esta donde cae). Del primer fotograma con dibujo, para que no tiemble al animarse.
static var _cache_centro := {}

func _centro_pose(spr: AnimatedSprite2D) -> Vector2:
	var sf: SpriteFrames = spr.sprite_frames
	var clave: String = "%d/%s" % [sf.get_instance_id(), spr.animation]
	if not _cache_centro.has(clave):
		if _cache_centro.size() >= TOPE_CACHE:
			_cache_centro.clear()
		var c := Vector2.ZERO
		for i in sf.get_frame_count(spr.animation):
			var at := sf.get_frame_texture(spr.animation, i) as AtlasTexture
			if at != null and at.region.has_area():
				c = at.margin.position + at.region.size * 0.5 - at.get_size() * 0.5
				break
		_cache_centro[clave] = c
	var v: Vector2 = _cache_centro[clave]
	return Vector2(-v.x if spr.flip_h else v.x, -v.y if spr.flip_v else v.y)


func _pintado_de(tex: Texture2D) -> Rect2i:
	# (19/11) POR LA TEXTURA, no por su RID: todos los AtlasTexture de una hoja comparten el RID de la hoja, asi que con
	# las hojas horneadas (un atlas por bicho) TODOS sus fotogramas se quedaban con la caja del primero que se midio.
	var clave: int = tex.get_instance_id()
	if _cache_pintado.has(clave):
		return _cache_pintado[clave]
	if _cache_pintado.size() >= TOPE_CACHE:
		_cache_pintado.clear()
	var r := Rect2i(Vector2i.ZERO, tex.get_size())
	var usado: Rect2i = SpriteLienzo.caja_pintada(tex)["caja"]
	# Una textura entera transparente (un fotograma en blanco) devolveria un rect vacio: en ese
	# caso vale mas la lona entera que un cero, que dejaria la barra sin ancho.
	if usado.size.x > 0 and usado.size.y > 0:
		r = usado
	_cache_pintado[clave] = r
	return r


# El rectangulo que ocupa en PANTALLA un nodo que dibuja algo de 'tam_local'. 'centrado' dice si lo
# pinta alrededor de su origen (los sprites) o hacia abajo y a la derecha (un ColorRect).
func _rect_de(nodo: CanvasItem, tam_local: Vector2, centrado: bool, desfase: Vector2) -> Rect2:
	var t: Transform2D = nodo.get_global_transform_with_canvas()
	var tam: Vector2 = tam_local * t.get_scale()
	var esquina: Vector2 = t.origin + desfase * t.get_scale()
	if centrado:
		esquina -= tam * 0.5
	# El suelo es solo para la BARRA: un bicho diminuto no puede llevar una barra de doce pixeles,
	# que ni se lee ni se puede pulsar. Se ensancha desde el centro para no descentrarla.
	if tam.x < ANCHO_MINI_MIN:
		esquina.x -= (ANCHO_MINI_MIN - tam.x) * 0.5
		tam.x = ANCHO_MINI_MIN
	return Rect2(esquina, tam)


# Encoge una ficha a barrita, o la devuelve a su tamaño de siempre. Si ya esta como se le pide, no
# toca nada: escribir un custom_minimum_size dispara un re-layout de la ficha entera, y esto se
# llama en cada fotograma.
#
# NO se toca el recuadro del panel: sin tinte y sin seleccion, _sb_bloque ya lo deja transparente del
# todo (fondo y borde a alpha 0), asi que en mini no se ve solo. Y dejandolo en paz, el borde blanco
# del apuntado y el tinte de los estados siguen mandando ellos, sin pelearse con esto.
# (01/12, el jefe: "si los enemigos estan de lado la barra crece o se encoge con ellos; tiene que ser fija por tamaño de
# enemigo") EL ANCHO DE LA BARRA EN MINI: el de su caja (EnemyData.ancho_barra, con su escala de mutante), pasado a pantalla.
# Los que no tienen caja marcada siguen con lo pintado.
func _ancho_fijo_px(cuerpo: Node2D) -> float:
	if is_instance_valid(cuerpo):
		var dat = cuerpo.get("data")
		if dat != null and dat.has_method("tiene_cuerpo") and dat.tiene_cuerpo():
			var mult: float = 1.0
			if (cuerpo.get("mutacion_bicho") != null):
				mult = cuerpo.mutacion_bicho._mut_escala()
			elif cuerpo.has_method("_mult_cuerpo"):
				mult = cuerpo._mult_cuerpo()
			return dat.ancho_barra(mult) * absf(cuerpo.get_global_transform_with_canvas().get_scale().x)
	return _rect_cuerpo_px(cuerpo).size.x


func _poner_mini(ficha: Dictionary, mini: bool) -> void:
	# EL ANCHO se mira aunque no cambie el modo: el bicho puede crecer (un mutante que se hincha) y
	# la camara puede moverse. Se compara con lo aplicado y solo se escribe si de verdad cambia,
	# porque escribir un custom_minimum_size dispara el re-layout de la ficha entera.
	var ancho: float = _ancho_fijo_px(ficha["cuerpo"]) if mini \
		else _pantalla.montaje._ancho_bloque(_pantalla._enemies.size())
	var mismo_modo: bool = ficha.get("mini") == mini
	if mismo_modo and absf(float(ficha.get("ancho", -1.0)) - ancho) < 1.0:
		return
	ficha["mini"] = mini
	ficha["ancho"] = ancho
	var bloque: Dictionary = ficha["bloque"]
	var wrap: Control = bloque.get("wrap")
	if not is_instance_valid(wrap):
		return
	wrap.custom_minimum_size.x = ancho
	if mismo_modo:
		return   # solo cambiaba el ancho: lo demas ya esta como toca

	var margen: MarginContainer = bloque.get("margen")
	if is_instance_valid(margen):
		var m: int = 0 if mini else 6
		for lado in ["left", "right", "top", "bottom"]:
			margen.add_theme_constant_override("margin_" + lado, m)

	# El nombre y el numero, fuera: es lo que mas ancho pide y lo que mas tapa.
	var fila: Control = bloque.get("fila_nombre")
	if is_instance_valid(fila):
		fila.visible = not mini

	var hp: Control = bloque.get("hp")
	if is_instance_valid(hp):
		hp.custom_minimum_size.y = ALTO_BARRA_MINI if mini else _pantalla.figuras.ALTO_BARRA_HP
		# (08/12, el jefe: "la barra de encima del enemigo no representa la vida real: compara con la de la derecha") el
		# relleno de pixel tiene bordes y por eso un ANCHO MINIMO: en 41 px, un 14 % de vida se pintaba como un 40 %. Encima
		# del bicho va un relleno plano sin margenes, que mide justo lo que le queda.
		if mini:
			var plano := StyleBoxFlat.new()
			plano.bg_color = Color(0.82, 0.82, 0.82, 1.0)
			hp.add_theme_stylebox_override("fill", plano)
		else:
			hp.add_theme_stylebox_override("fill", preload("res://scripts/ui/hud_estilo.gd").caja_barra_relleno())
	# Las cifras dentro de la barra no caben en 5 px de alto, y ademas son ruido: lo que dice la
	# barrita es "cuanto le queda", no "cuanto exactamente".
	var barras = bloque.get("barras")   # (01/12) en mini, solo la del Aturdido y fina
	if is_instance_valid(barras):
		barras.modo_mini = mini
	var hp_lbl: Control = bloque.get("hp_lbl")
	if is_instance_valid(hp_lbl):
		hp_lbl.visible = not mini

	# (08/12, el jefe: "sobra mucho espacio entre el chip y la vida") encima del bicho, las filas casi pegadas.
	var vbox: Control = bloque.get("vbox")
	if is_instance_valid(vbox):
		if mini:
			vbox.add_theme_constant_override("separation", 1)
		else:
			vbox.remove_theme_constant_override("separation")
	var chips_wrap: Control = bloque.get("chips_wrap")
	if is_instance_valid(chips_wrap):
		chips_wrap.custom_minimum_size.y = ALTO_CHIPS_MINI if mini else _pantalla.figuras.ALTO_CHIPS
		var e: float = ESCALA_CHIPS_MINI if mini else 1.0
		chips_wrap.scale = Vector2(e, e)


# --- DE COMBATIENTE A CUERPO DEL MAPA ----------------------------------------------------------
# Lo resuelve UN solo sitio, el turno en el mapa (combat_tactico.cuerpo_de), que sabe hacerlo en la
# maquina que lleva la pelea y en el ESPEJO, donde los bichos se buscan por su id de red y los
# aliados por "el personaje k del jugador tal".

func _cuerpo_enemigo(i: int) -> Node2D:
	var lista: Array = _pantalla._enemies
	return _pantalla.turno_mapa.cuerpo_de(lista[i]) if i >= 0 and i < lista.size() else null
