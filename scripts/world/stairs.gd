# ============================================================
#  stairs.gd
#  ESCALERA entre pisos. Interactuable con F (grupo "interactable"), como la puerta.
#   - BAJAR: en la sala mas lejana a la entrada, asi que descender obliga a cruzar la
#     mazmorra entera.
#   - SUBIR: en la sala de entrada, y solo a partir del piso 2. En el piso 1 ese sitio lo
#     ocupa la puerta al pueblo: el pueblo esta en la BOCA de la mazmorra, no en cada piso.
#  El aspecto lo dibuja PropSprites: un hueco con peldaños. Se distinguen por a donde va la luz
#  (bajando se hunde hacia lo oscuro, subiendo sale hacia la boca iluminada), no por el color.
# ============================================================

extends Node2D

const _Pisos := preload("res://scripts/world/pisos_abiertos.gd")
const _Derrumbe := preload("res://scripts/fx/derrumbe_sprites.gd")

var piso_abajo: int = 0   # a que piso baja (lo pone actores.gd); 0 = al siguiente del mio
var radio_extra: float = 0.0   # lo que choca: la tecla llega desde su borde

var sube: bool = false   # false = baja un piso; true = sube uno


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("escalera")   # para que la libreta (Game.mapa_visto.capturar_mapa) las cartografie
	_crear_aspecto()


# Lo que dice el boton flotante del HUD al tenerlo a mano (ver player.texto_interaccion).
func texto_interaccion() -> String:
	if hundida():
		return "Mirar el derrumbe"
	return ("Subir al piso %d" % (Game.current_floor - 1)) if sube else ("Bajar al piso %d" % (Game.current_floor + 1))


func interact_with_player() -> void:
	# MULTIJUGADOR (hito 5.2): cada uno baja y sube POR SU CUENTA; el compañero se queda donde
	# este. El viaje pasa por el host porque hay que repartir quien SIMULA cada piso: sueltas el
	# que dejas (con su foto) y el host te dice si el nuevo lo simulas tu o solo lo espejas. El
	# cambio de piso local lo hace Net.pisos._viaje_ok cuando llega la respuesta.
	if sube and Game.current_floor <= 1:
		return   # en el piso 1 no hay escalera de subir: ahi esta la puerta al pueblo
	if Game.en_pelea.hay_pelea_en_pantalla() or Net.peleas.espejando():
		return   # en pelea no se viaja (la sala tampoco lo daria: Net.pisos._conceder_piso)
	if hundida():
		_Pisos.avisar()
		return
	# OJO con el segundo flag: 'por_la_bajada' NO significa "voy hacia abajo", significa "llego por
	# la escalera de BAJADA del piso de abajo", o sea que HE SUBIDO (ver Game.menus_juego._cambiar_piso, que lo
	# recibe). Iba invertido: al bajar en multi aparecias en el FONDO del piso nuevo, pegado a su
	# escalera de BAJAR, mientras la de SUBIR se plantaba en la boca al otro extremo del mapa. De
	# ahi el "solo deja bajar y donde deberia estar la subida pone bajar".
	Net.pisos.solicitar_piso(Game.current_floor + (-1 if sube else 1), sube)


# LA BAJADA A UN PISO QUE AUN NO ESTA ABIERTO: se ha venido abajo el techo encima (pisos_abiertos.gd).
func hundida() -> bool:
	return not sube and _Pisos.cerrado(piso_abajo if piso_abajo > 0 else Game.current_floor + 1)


func _crear_aspecto() -> void:
	if hundida():
		_Derrumbe.montar(self)
		radio_extra = _Derrumbe.RADIO
		return
	if has_meta("pared"):   # (08/12) en la pared de la cueva (scripts/world/piso/escaleras_pared.gd)
		preload("res://scripts/world/piso/escaleras_pared.gd").montar(self, "subir" if sube else "bajar", get_meta("pared"), String(get_meta("tramo", "roca")))
		# (08/12, el jefe: "quitalo visualmente, que aparezca dentro del recuadro de la F; asi queda mas natural, y no con
		# un texto guarro") sin letrero: lo que hace ya lo dice el boton de interactuar (texto_interaccion)
		return
	# Integradas en el suelo (EscaleraSprites): la bajada es un hueco en el piso y la subida un tramo de
	# peldaños que sale de el hasta un arco con luz. Antes eran la misma caja con marco, con la luz al reves.
	EscaleraSprites.montar(self, "sube" if sube else "baja")

	var lbl := Label.new()
	lbl.text = "↑ SUBIR" if sube else "↓ BAJAR"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.offset_left = -34.0
	# La subida levanta un arco por encima de su huella: el letrero va por encima de el.
	lbl.offset_top = -86.0 if sube else -40.0
	lbl.offset_right = 34.0
	lbl.offset_bottom = -60.0 if sube else -14.0
	Game.elevar_letrero(lbl)
	add_child(lbl)
