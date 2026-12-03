# ============================================================
# APUNTAR Y LANZAR: el apuntado, lanzar, reponer, esperar, morder, picar y el tiron
# (tema de fishing_spot.gd; llega a la capa por _lago)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/world/fishing_spot.gd")

var _lago   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_lago = capa


var _toques: int = 0             # picotazos dados en PICANDO
var _toques_max: int = 3
var _ventana: float = 1.2        # duracion de la ventana del TIRON, en segundos
var _t_reponer: float = 0.0


func _decir(txt: String) -> void:
	var hud = _lago.get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("mostrar_toast"):
		hud.mostrar_toast(txt)


func _paso_apuntando(delta: float) -> void:
	# A/D giran la mira. Un angulo solo se acepta si (a) sigue dentro de la apertura y (b) su rayo
	# CORTA el agua: asi el corcho no puede caer fuera del charco ni recortandolo despues, que es lo
	# que haria que la linea de puntos te mintiera.
	if _lago.lucha._pad != null and _lago.lucha._pad.hay_dedo():
		# CON EL DEDO SE APUNTA AL SITIO: tocas el trozo de agua al que quieres tirar y la caña mira
		# ahi. Antes esto mapeaba la MITAD IZQUIERDA/DERECHA de la pantalla a los dos extremos de la
		# apertura, que no se parece a nada: tocabas a la izquierda y la mira se iba a un sitio que no
		# tenia que ver con tu dedo, y ademas el mismo toque ya cargaba la fuerza.
		var destino: Vector2 = _lago.lucha._mundo_desde_pantalla(_lago.lucha._pad.pos_ultima())
		if destino != Vector2.INF:
			var nuevo_t: float = (_lago.to_local(destino) - _lago.dibujo_pesca._origen_hilo()).angle()
			# Se recorta a la apertura en vez de descartarse: si tocas detras de ti, la caña se va al
			# extremo de lo que puede y se queda ahi. Descartarlo dejaria la mira quieta sin decir por
			# que, que desde el movil se lee como que el toque no ha entrado.
			var fuera: float = angle_difference(_lago._ang_base, nuevo_t)
			nuevo_t = _lago._ang_base + clampf(fuera, -Mod.ANGULO_MAX, Mod.ANGULO_MAX)
			if _lago.dibujo_pesca._tramo_de_agua(nuevo_t).x >= 0.0:
				_lago._ang = nuevo_t
	else:
		# LA MIRA VA HACIA DONDE PULSAS, se ponga uno donde se ponga. Antes A/D sumaban y restaban al
		# angulo a pelo, y eso solo se lee bien desde UN lado del charco: plantado al norte, la mira
		# apunta hacia abajo, y sumarle angulo la lleva hacia la IZQUIERDA de la pantalla. O sea que
		# la D movia a la izquierda. Desde el sur iba bien. Un control que se invierte segun por donde
		# llegues es imposible de aprender, porque no hay nada que aprender.
		#
		# Ahora las cuatro teclas son una DIRECCION EN PANTALLA y se proyecta sobre la tangente de la
		# mira (hacia donde se mueve el punto de caida cuando el angulo crece). Sale solo:
		#   - de pie al norte, la mira va hacia abajo -> su tangente es horizontal -> mandan A y D;
		#   - de pie al este, la mira va hacia la izquierda -> la tangente es vertical -> mandan W y S.
		# Y el signo siempre cuadra, porque es el que dice el producto escalar y no una tabla de casos
		# con sus cuatro cuadrantes y sus costuras en las diagonales.
		#
		# La tecla que apunta A LO LARGO de la mira (W estando al norte) da escalar ~0 y no hace nada,
		# que es lo correcto: acercar o alejar el corcho no es el angulo, es el medidor de fuerza.
		var dir := Vector2(
			Input.get_axis(&"move_left", &"move_right"),
			Input.get_axis(&"move_up", &"move_down"))
		if dir != Vector2.ZERO:
			# LA TANGENTE: hacia donde se desplaza el punto de caida cuando el angulo CRECE. El escalar
			# de tu direccion contra ella ES el sentido del giro, con su fuerza.
			#
			# OJO CON EL SIGNO: Vector2.orthogonal() devuelve (y, -x), que gira -90°, y el angulo al
			# crecer gira +90° (la Y va hacia abajo). O sea que la tangente es orthogonal() CAMBIADA DE
			# SIGNO. Sin este menos las cuatro teclas salen invertidas -- exactamente el bug que se
			# venia a arreglar, pero ahora en los cuatro lados en vez de en dos.
			var giro: float = dir.normalized().dot(-Vector2.from_angle(_lago._ang).orthogonal())
			if not is_zero_approx(giro):
				var nuevo: float = _lago._ang + giro * Mod.GIRO_MIRA * delta
				if absf(angle_difference(_lago._ang_base, nuevo)) <= Mod.ANGULO_MAX \
						and _lago.dibujo_pesca._tramo_de_agua(nuevo).x >= 0.0:
					_lago._ang = nuevo

	var pulsa: bool = Input.is_action_pressed(&"recolectar")
	if not pulsa:
		_lago._espacio_libre = true   # a partir de aqui, la siguiente pulsacion ya es tuya
	if pulsa and _lago._espacio_libre:
		_lago._fuerza = minf(1.0, _lago._fuerza + Mod.CARGA_VEL * delta)
	elif not pulsa and _lago._press_was and _lago._fuerza > 0.0:
		_lanzar()   # has soltado: ahi va el sedal
		return
	_lago.dibujo_pesca._pintar_mira()


func _lanzar() -> void:
	var jugador = _lago.get_tree().get_first_node_in_group("player")
	if jugador == null:
		return
	_lago.pesca_red._corcho_base = _lago.dibujo_pesca._punto_de_tiro(_lago._ang)
	_lago._mira.visible = false
	_lago.lucha._ultimo_cebo = Game.cebo_activo   # con el que vuelves a la mira si este tiro te lo gasta

	_lago._estado = Mod.LANZANDO
	_lago._t = 0.0
	_lago._espero_mordida = false   # tiro nuevo: vuelvo a estar a la espera de que el dueño me diga algo
	_lago._idx_enganchado = -1
	_lago._press_was = true   # la F de lanzar no debe contar como el ESPACIO del tiron
	_lago._f_was = true       # ni como la F de recoger (ver _process)
	_lago.dibujo_pesca._hilo.visible = true
	_lago.dibujo_pesca._pintar_hilo(_lago.pesca_red._corcho_base, 0.0)


# Saca UNO del banco al agua cada REPONER segundos, y RE-ARMA el reloj mientras el agua siga por
# debajo del aforo. Sin ese re-armado solo volvia un pez por temporizador: quitar dos seguidos
# (pescar uno y perder otro) dejaba el charco permanentemente corto.
#
# Aqui tambien se atienden los dos relojes lentos, que corren aunque no estes pescando: los peces que
# vuelven al banco y la revision del aforo.
func _reponer(delta: float) -> void:
	var antes: int = _lago._stock
	_lago.agua_lago._cobrar_vueltas()
	_lago.agua_lago._revisar_aforo()
	if _lago._stock != antes:
		_lago.agua_lago._guardar_estado()
		_armar_reposicion()   # ha entrado uno al banco: que salga al agua si hace falta

	if _t_reponer <= 0.0:
		return
	_t_reponer -= delta
	if _t_reponer > 0.0:
		return
	if _hay_sitio_en_el_agua():
		_lago.peces._nacer_pez()
	_armar_reposicion()


# ¿Cabe otro pez en el agua? Hacen falta las DOS cosas: hueco en la superficie (aforo) y una pieza
# en el banco. Es lo que separa "solo se ven cuatro" de "solo quedan cuatro".
func _hay_sitio_en_el_agua() -> bool:
	return _lago._peces.size() < _lago._aforo and _lago._peces.size() < _lago._stock


func _armar_reposicion() -> void:
	if _t_reponer <= 0.0 and _hay_sitio_en_el_agua():
		_t_reponer = Mod.REPONER


func _paso_lanzando() -> void:
	var t: float = clampf(_lago._t / Mod.VUELO, 0.0, 1.0)
	_lago.dibujo_pesca._pintar_hilo(_lago.pesca_red._corcho_base, t)
	if t >= 1.0:
		_lago._estado = Mod.ESPERA
		_lago._t = 0.0


# El pez que CHOCA con el corcho se engancha. Solo puede haber uno: si ya hay enganchado, este
# metodo ni corre (el estado ya no es ESPERA) y los demas siguen nadando tan tranquilos.
func _paso_espera() -> void:
	_lago.dibujo_pesca._pintar_corcho(Vector2(0.0, sin(_lago._t * 2.2) * 1.2))   # cabeceo tonto en el agua
	# EL ESPEJO NO DECIDE MORDIDAS. La colision solo existe donde estan los peces de verdad, asi que
	# aqui solo se manda el corcho (lo hace _publicar_mi_corcho en _process) y se espera el aviso del
	# dueño (Net -> me_ha_picado). Sin esta puerta, las dos maquinas resolverian la misma mordida por
	# su cuenta y cada una engancharia un pez distinto.
	if not _lago._soy_dueno():
		return
	var p: Dictionary = _lago.pesca_red._pez_que_choca(_lago.pesca_red._corcho_base)
	if not p.is_empty():
		_morder(p)


func _morder(p: Dictionary) -> void:
	_lago._pez = p
	_lago._estado = Mod.PICANDO
	_lago._t = 0.0
	_toques = 0
	_toques_max = randi_range(2, 4)
	# La CAÑA se cobra AQUI: su 'golpes_menos' no quita tirones (no hay), alarga la ventana en la
	# que puedes clavarlo. Es donde de verdad se pierden los peces cuando empiezas.
	var tm: Dictionary = Game.utiles.tool_mods(Game.utiles.cana())
	_ventana = Mod.VENTANA_BASE + float(int(tm["golpes_menos"])) * Mod.VENTANA_POR_PUNTO


func _paso_picando() -> void:
	# Pulsar durante el picoteo ESPANTA al pez: el toque flojo es una finta, no la mordida.
	if _lago.lucha._espacio_nuevo():
		_lago.lucha._escapar("Has tirado demasiado pronto: el pez suelta el cebo.")
		return
	var fase: float = _lago._t / Mod.TOQUE_DUR
	_lago.dibujo_pesca._pintar_corcho(Vector2(0.0, sin(fase * TAU) * Mod.TOQUE_AMP))
	if fase >= 1.0:
		_lago._t = 0.0
		_toques += 1
		if _toques >= _toques_max:
			_lago._estado = Mod.TIRON


func _paso_tiron() -> void:
	# El corcho SE HUNDE y tiembla fuerte: es la señal, y dura lo que dure la ventana.
	_lago.dibujo_pesca._pintar_corcho(Vector2(randf_range(-1.5, 1.5), Mod.TIRON_AMP + randf_range(-2.0, 2.0)))
	if _lago.lucha._espacio_nuevo():
		_lago.lucha._pelear()
		return
	if _lago._t >= _ventana:
		_lago.lucha._escapar("Se te ha escapado: has tardado en tirar.")
