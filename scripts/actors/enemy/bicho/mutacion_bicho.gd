# ============================================================
# MUTACION Y ESCALA: fx elemental, marcar mutante, tintes, gestos, mutar, transformarse, escala y colision
# (tema de enemy.gd; llega a la capa por _bicho)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/actors/enemy/enemy.gd")

var _bicho   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_bicho = capa


# El rastro del elemento del bicho. Va DESPUES de _aplicar_escala porque el alto de las particulas
# se saca del tamaño real del cuerpo: un elite del doble de grande con particulas de enano se veria
# raro. La 'intensidad' es su elemento_intensidad, asi que uno solo TOCADO por el elemento (0.5)
# humea la mitad que uno hecho de fuego (1.0).
#
# El VENENO no entra aqui, y no es un olvido: no es un elemento sino un estado (ver elements.gd), y
# el slime venenoso no tiene campo 'elemento'. Sale sin rastro a proposito.
func _crear_fx_elemental() -> void:
	if not Elementos.tiene_color(_bicho.data.elemento):
		return
	_bicho._fx_elem = Particulas.ascendentes(_bicho, Elementos.color(_bicho.data.elemento),
		clampf(_bicho.data.elemento_intensidad, 0.0, 1.0), 32.0 * maxf(0.1, _bicho.data.escala_visual))

# Cuanto agranda LA MUTACION a este bicho (1.0 = no muto). Sale de la tabla que le toque: la de un
# jefe es mas suave. Se lee de EnemyData y no se copia aqui para que no puedan discrepar.
func _mut_escala() -> float:
	if not _bicho.mutante:
		return 1.0
	return float(EnemyData.mult_mutante(_bicho.es_boss, _bicho.data.grado_de(_bicho.mutante, _bicho.mutacion) if _bicho.data != null else 1)["escala"])


var _aura_mut: CPUParticles2D = null

func _marcar_mutante() -> void:
	if not _bicho.mutante:
		return
	var marca: bool = _bicho.data.marca_de_mutante(true, _bicho.mutacion)
	if not marca:
		# CON SPRITE PROPIO, sin marca roja (ver EnemyData.marca_de_mutante). Si venia de una mutacion sin sprite y
		# llevaba el aura, fuera.
		if is_instance_valid(_aura_mut):
			_aura_mut.queue_free()
		_aura_mut = null
	else:
		_bicho._color_rect.modulate = Mod.MUT_TINTE
		_bicho._sprite.modulate = Mod.MUT_TINTE
	# EL TAMAÑO DEL SPRITE. _aplicar_escala ya recibio la escala con el x1.2 dentro, pero solo estira
	# el sprite de los que declaran `hay_que_estirar` (arte de verdad): a los generados NO los toca,
	# porque su generador dibuja al bicho grande con MAS CELDAS y estirarlos deforma el pixel.
	#
	# Para el mutante hay que estirarlos igualmente, y es una excepcion decidida: la alternativa era
	# una version "mutante" del generador de cada uno de los veinte enemigos para decir exactamente lo
	# mismo que ya dicen el tinte y el aura. El pixel sale un 20% mas gordo y se nota si lo buscas;
	# a cambio, un mini-jefe se distingue de su especie a simple vista desde el otro lado de la sala.
	# Si tiene SPRITE DE MUTANTE propio (05/10, el slime brotado) ya viene dibujado a su tamaño: no se estira.
	if _bicho._sprite.visible and not _bicho._sprite_escala_propia and not SpritesEnemigo.mutante_propio(_bicho.data, _bicho.mutacion):
		_bicho._sprite.scale = Vector2.ONE * _bicho._sprite_base_scale * _mut_escala()
	# EL AURA. Las mismas particulas ASCENDENTES que emana un bicho elemental (el slime de fuego
	# humea naranja), aqui en rojo y a intensidad maxima: el mutante "arde" de rabia. Se usa ese
	# sistema y no los destellos del botin a proposito -- los destellos dicen "cogeme" y esto tiene
	# que decir "cuidado".
	#
	# Va DESPUES de _crear_fx_elemental, asi que un slime de fuego mutante lleva las dos: su humo
	# naranja de siempre Y el aura roja. Es correcto y se lee bien: sigue siendo de fuego, y ademas
	# esta mutado.
	# (una sola vez: el que pasa a la 2a mutacion ya la lleva puesta)
	if not marca or is_instance_valid(_aura_mut):
		return
	_aura_mut = Particulas.ascendentes(_bicho, Mod.MUT_AURA, 1.0,
		32.0 * maxf(0.1, _bicho.data.escala_visual * _mut_escala()))


# EL LATIDO. El tinte carmesi funciona en un golem pardo o en un jabali marron, pero hay bichos que
# YA son rojos -- el slime, sin ir mas lejos -- y sobre esos no dice nada: al lado del normal se ve
# el mismo rojo un poco mas vivo, y eso no es un aviso. Un PULSO si: el ojo caza el movimiento
# aunque el color sea el mismo, y ademas se lee como "esto esta acelerado", que es justo lo que es.
#
# El color de reposo de un mutante SALE DE AQUI y no de una asignacion suelta, y eso no es un
# capricho: _actualizar_indicadores reescribe el modulate del sprite EN CADA FRAME (es donde vive el
# aviso del golpe), asi que pintar el bicho de rojo una vez en _ready no dura ni un fotograma. Tiene
# que haber una sola autoridad sobre el modulate, y es esa.
func _tinte_reposo() -> Color:
	if not _bicho.mutante:
		return Mod.tinte_cargado(_bicho.comer.carga)
	return EnemyData.tinte_mutante() if _bicho.data.marca_de_mutante(true, _bicho.mutacion) else Color.WHITE


# Lo que mide el fotograma que se esta viendo (para que la transformacion arranque del tamaño que se veia).
func _alto_fotograma() -> float:
	if _bicho._sprite == null or _bicho._sprite.sprite_frames == null or not _bicho._sprite.sprite_frames.has_animation(_bicho._sprite.animation):
		return 0.0
	var tx: Texture2D = _bicho._sprite.sprite_frames.get_frame_texture(_bicho._sprite.animation, 0)
	return float(tx.get_height()) if tx != null else 0.0


# Escala el cuerpo (ColorRect) y su colision. El cuerpo base es 32x32 centrado.
func _aplicar_escala(escala: float) -> void:
	var s: float = maxf(0.1, escala)
	_aplicar_colision(s)     # SIEMPRE, aunque la escala sea 1: la FORMA puede no ser la de siempre
	if is_equal_approx(s, 1.0):
		return
	# radio_extra se queda midiendose con escala_visual y NO con la forma de abajo, a proposito: no
	# es el tamaño del cuerpo sino cuanto hay que descontar en los ALCANCES (atacar, extraerle el
	# cristal). Atarlo a una forma alargada daria un alcance distinto segun por donde te pongas.
	_bicho.radio_extra = 16.0 * (s - 1.0)
	var medio: float = 16.0 * s
	_bicho._color_rect.offset_left = -medio
	_bicho._color_rect.offset_top = -medio
	_bicho._color_rect.offset_right = medio
	_bicho._color_rect.offset_bottom = medio
	# El SPRITE no se estira: los generadores ya dibujan al bicho grande con MAS CELDAS, para que el
	# pixel mida siempre lo mismo (ver SpriteLienzo.UNIDADES_POR_CELDA). Estirarlo aqui es lo que
	# hacia que el Rey Slime y el Rey Rata salieran con unos pixelotes enormes.
	if _bicho._sprite.visible and _bicho._sprite_escala_propia:
		_bicho._sprite.scale = Vector2.ONE * _bicho._sprite_base_scale * s


# La colision, a la medida DEL BICHO y no una caja de 32x32 para todos.
#
# Antes era siempre cuadrada, y eso solo le queda bien a un bicho macizo y redondo como el slime.
# La rata mide 8,7 unidades de ancho vista de frente y chocaba con las paredes por un cuerpo que no
# tiene. Los que todavia son un ColorRect no declaran forma (tam_cuerpo devuelve ZERO) y se quedan
# con la caja de siempre.
#
# OJO: la RectangleShape2D viene del .tscn y se COMPARTE entre instancias -> hay que duplicarla
# antes de tocarla, o cambiaria el tamaño de TODOS los enemigos.
func _aplicar_colision(s: float) -> void:
	var col: CollisionShape2D = _bicho.get_node_or_null("CollisionShape2D")
	if col == null or not (col.shape is RectangleShape2D):
		return
	col.shape = col.shape.duplicate()   # instancia propia: no tocar la de los demas
	var tam: Vector2 = _bicho._tam_cuerpo if _bicho._tam_cuerpo != Vector2.ZERO else Vector2(32.0 * s, 32.0 * s)
	col.position = Vector2.ZERO
	# EL CUERPO MARCADO A MANO manda (09/10, ver EnemyData.cuerpo): su tamaño y su sitio respecto al nodo (en los
	# grandes, las piernas). Mirando al sur; los alargados giran abajo, como siempre.
	if _bicho.data != null and _bicho.data.tiene_cuerpo():
		var rc: Rect2 = _bicho.data.cuerpo_en(_mut_escala())
		tam = rc.size
		col.position = rc.get_center()
	(col.shape as RectangleShape2D).size = tam
	# ALARGADO = la colision GIRA con el bicho. Una rata de lado ocupa el triple que de frente, y sin
	# esto un cuerpo largo y fijo la haria chocar de costado por donde de verdad cabe. Los redondos
	# no giran: no serviria de nada y girar una forma pegada a una pared la empuja.
	_bicho._colision_gira = maxf(tam.x, tam.y) / maxf(1.0, minf(tam.x, tam.y)) >= 1.3
	# El largo va en +Y local, que es hacia donde mira con _facing = abajo (dir 0 = S).
	col.rotation = (_bicho._facing.angle() - PI * 0.5) if _bicho._colision_gira else 0.0
