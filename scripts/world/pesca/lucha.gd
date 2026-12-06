# ============================================================
# LA LUCHA Y EL COBRO: guardar la caña, sedal, soltar, pelear, escapar, quitar el pez, cobrar, volver a apuntar y el tactil
# (tema de fishing_spot.gd; llega a la capa por _lago)
# ============================================================
extends RefCounted

const _TOUCH_PAD := preload("res://scripts/ui/touch_pad.gd")
const Mod = preload("res://scripts/world/fishing_spot.gd")

var _lago   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_lago = capa


# LOS QUE SE TE HAN ESCAPADO y esperan turno para volver al agua: [{data, cm}]. Vuelven ELLOS, con su
# talla, no un pez nuevo sorteado (ver _escapar / _nacer_pez). Es de la VISITA: si te vas del piso se
# pierde, lo cual esta bien -- lo que no puede pasar es que se te escape el pez de tu vida y a los
# tres segundos salga otro distinto.
var _escapados: Array = []
# El ultimo cebo con el que echaste el sedal, para volver a ponerlo entre tiro y tiro (ver
# _volver_a_apuntar).
var _ultimo_cebo: ConsumableData = null
# Sellos de reloj de pared en los que vuelve al banco cada pez pescado. Uno por pieza: es lo que
# hace que diez capturas seguidas tarden diez minutos en volver y no diez veces diez.
var _vuelven: Array = []


func _espacio_nuevo() -> bool:
	return Input.is_action_pressed(&"recolectar") and not _lago._press_was


# GUARDAR LA CAÑA: sales de la pesca de un tiron desde donde estes, sin pasar por la mira. Es lo que
# hace el ESC y lo que hace el boton "Salir" de la capa tactil.
func _guardar_cana() -> void:
	_lago.lanzar._decir("Guardas la caña.")
	_soltar_el_pez()
	_soltar()


# RECOGER: hace los DOS pasos. Con el sedal fuera lo recoge y te deja apuntando; ya apuntando, esa es
# la que sale. Asi con lo mismo con lo que pescas dejas de pescar, y ninguna de las dos cosas te pilla
# por sorpresa. Es la F, y el boton "Recoger" de la capa tactil.
func _recoger_sedal() -> void:
	_lago.lanzar._decir("Guardas la caña." if _lago._estado == Mod.APUNTANDO else "Recoges el sedal.")
	_soltar_el_pez()
	if _lago._estado == Mod.APUNTANDO:
		_soltar()
	else:
		_volver_a_apuntar()


# EL PEZ QUE ESTABA PICANDO SE VA, como cuando tiras tarde (playtest 09/10: "si al enganchar un pez pulsas F en vez de
# espacio, se queda marcado como cuando esta picando, bugueado para siempre, sin que lo puedas pescar ni nada"). Antes
# solo se olvidaba la referencia: el pez seguia en el agua enganchado a un corcho que ya no existia y, en multi, el
# dueño no se enteraba. Ahora sale del agua y vuelve a la cola, igual que en _escapar.
func _soltar_el_pez() -> void:
	if _lago._pez.is_empty():
		return
	if _lago._estado in [Mod.PICANDO, Mod.TIRON]:
		_escapados.append({"data": _lago._pez["data"], "cm": float(_lago._pez["cm"]), "nonce": int(_lago._pez.get("nonce", 0))})
		_quitar_pez(false)
		return
	# `_pez = {}` y NO `_pez.clear()`: los Dictionary van por REFERENCIA, y este es el MISMO que esta
	# dentro de `_peces`. Vaciarlo le borraba los datos al pez de la lista y `_nadar` petaba al
	# buscarle el 't_giro' en el frame siguiente. Aqui solo hay que soltarlo: el pez sigue vivo.
	_lago._pez = {}
	_lago._idx_enganchado = -1


func _pelear() -> void:
	_lago._estado = Mod.LUCHA
	_lago._t = 0.0
	# La lucha monta SU propia zona de toque (ver fishing.gd) y las dos empujarian la misma accion:
	# con las dos puestas, levantar el dedo soltaba solo una y el sedal se quedaba tirando solo.
	_quitar_tactil()
	Game.recolectar.start_pesca(_lago, _lago._pez["data"], float(_lago._pez["cm"]))


# Se te ha escapado. El pez se va DEL AGUA (si se quedase volveria a morder a los tres segundos y
# fallar no costaria nada) pero NO SALE DEL BANCO: sigue vivo en el charco y vuelve a salir en unos
# segundos. Perder una pieza cuesta el rato y la excelia, no tu presupuesto de diez minutos.
#
# Y vuelve EL MISMO, con su especie y sus centimetros: es el mismo animal, no otro. Antes se borraba
# y el charco sorteaba uno nuevo, asi que perder el espejo abisal de tu vida y que reapareciera un
# gobio era lo normal — justo el momento en el que mas duele que el juego reparta de nuevo.
func _escapar(motivo: String) -> void:
	_lago.lanzar._decir(motivo)
	if not _lago._pez.is_empty():
		# Con su NONCE: es el mismo animal, y en multi ese numero es su identidad (ver _nacer_pez).
		_escapados.append({"data": _lago._pez["data"], "cm": float(_lago._pez["cm"]),
			"nonce": int(_lago._pez.get("nonce", 0))})
	_quitar_pez(false)
	_volver_a_apuntar()   # fallar no te echa de la pesca: te devuelve a la mira


# 'pescado' distingue las dos formas de salir del agua:
#   true  -> te lo llevas: sale del BANCO y arranca SU contador de 10 minutos para volver.
#   false -> se te ha escapado: el banco no se toca, solo vuelve a la cola de salida.
func _quitar_pez(pescado: bool) -> void:
	if _lago._pez.is_empty():
		return
	var i: int = _lago._peces.find(_lago._pez)
	# MULTI (espejo): el banco no es mio, asi que aqui NO se toca — se le dice al dueño como acabo y
	# el lo apunta en el de verdad (resolver_pez_remoto). Mi copia se limpia igual para que el
	# minijuego siga su curso; la proxima foto la reconcilia.
	if not _lago._soy_dueno():
		# POR NONCE, no por indice. El indice es una posicion en un array que en el dueño cambia
		# entre la foto y esta respuesta (un pez que sale, otro que nace), asi que llegaba apuntando
		# a otro pez -o a ninguno- y el cobro se caia en silencio: la pieza se quedaba en el agua y
		# en el banco. Eso es lo que hacia que los peces del invitado "se auto-sustituyeran". El nonce
		# es la identidad del animal y no baila (ver _nacer_pez).
		Net.pesca.resolver_pesca(int(_lago._pez.get("nonce", 0)), pescado)
		_lago._pez = {}
		_lago._idx_enganchado = -1
		_lago._espero_mordida = false
		return
	if i >= 0:
		(_lago._peces[i]["spr"] as Sprite2D).queue_free()
		_lago._peces.remove_at(i)
	_lago._pez = {}
	_lago._idx_enganchado = -1
	if pescado:
		_cobrar_del_banco()
	_lago.lanzar._armar_reposicion()


# Una pieza SALE del banco: baja el stock y arranca SU contador de 10 minutos. Suelto porque lo
# llaman dos caminos —el pescador local (_quitar_pez) y el remoto (resolver_pez_remoto)— y el banco
# es uno solo: si el invitado saca un pez, el charco del dueño tiene que notarlo igual.
func _cobrar_del_banco() -> void:
	_lago._stock = maxi(0, _lago._stock - 1)
	# SU propio sello, no uno compartido: diez capturas seguidas son diez vueltas escalonadas y
	# no una sola espera. Es lo que hace que vaciar el charco cueste de verdad.
	_vuelven.append(Game.reloj_pisos.reloj_mundo() + Mod.STOCK_REGEN)
	_lago.agua_lago._guardar_estado()


# VUELVES A LA MIRA, no al mundo. Es el hermano de _soltar() y la diferencia es todo: NO saca el
# modal de la pila y NO le devuelve el control al jugador, porque no has terminado de pescar — has
# terminado UN LANZAMIENTO. Cobrar una pieza, perderla o recoger el sedal te dejan con la caña en la
# mano, listo para el siguiente tiro.
#
# El peaje que quita: antes, cada pez te echaba al mundo y repetir la accion que acababas de hacer
# costaba F + menu del estanque + "Tirar la caña". De la pesca ahora solo se sale cuando lo pides tu
# (F o ESC), o cuando el charco se queda seco y ya no hay nada que pescar.
func _volver_a_apuntar() -> void:
	_lago.dibujo_pesca._hilo.visible = false
	# LA UNICA SALIDA AUTOMATICA. Si te has llevado la ultima pieza no tiene sentido dejarte apuntando
	# a un agua vacia diez minutos: eso no es un bucle, es una sala de espera. Mientras quede banco si
	# te quedas, que repone uno cada REPONER segundos y se ve llegar.
	if _lago._stock <= 0:
		_soltar()
		_lago.lanzar._decir("Has dejado el charco seco. Dale un rato y volverán.")
		return
	# El cebo sigue puesto de un tiro al siguiente. Game.cebo_activo solo se vacia al gastar la ultima
	# unidad, asi que esto casi nunca llega a hacer nada: va para que la regla ("si te quedan mas,
	# sigue puesto") este escrita aqui y no dependa de un detalle de gastar_cebo_al_cobrar.
	if Game.cebo_activo == null and _ultimo_cebo != null:
		Net.ficha.hacer("consumo.poner_cebo", [_ultimo_cebo])   # (06/12) lo pone la sala; ella se niega si te quedan 0

	# Se conserva el ANGULO (estas trabajando el mismo sitio del agua: re-apuntar a mano despues de
	# cada pez seria el mismo peaje por otro camino) y se tira la FUERZA, que es la decision del tiro.
	# Al CENTRO DEL AGUA y no al origen local (que es el centro del rectangulo): con forma organica
	# ese punto puede caer en una cala seca, y la apertura de la mira se abriria centrada en tierra.
	_lago._ang_base = (_lago._centro_agua - _lago.dibujo_pesca._origen_hilo()).angle()
	_lago._ang = _lago._ang_base + clampf(angle_difference(_lago._ang_base, _lago._ang), -Mod.ANGULO_MAX, Mod.ANGULO_MAX)
	if _lago.dibujo_pesca._tramo_de_agua(_lago._ang).x < 0.0:
		_lago._ang = _lago._ang_base   # por si el angulo de antes ya no corta el agua
	_lago._fuerza = 0.0
	_lago._estado = Mod.APUNTANDO
	_lago._t = 0.0
	# El ESPACIO con el que has ganado la pelea (o la F con la que has recogido) no puede contar como
	# el ESPACIO que carga el tiro siguiente ni como la F que sale. Misma trampa que en _lanzar().
	_lago._press_was = true
	_lago._f_was = true
	_lago._esc_was = true
	_lago._espacio_libre = false
	_lago._mira.visible = true
	_montar_tactil()   # la lucha se llevo la suya por delante; si volvemos a apuntar, vuelve la nuestra
	_lago.dibujo_pesca._pintar_mira()
var _capa_tactil: CanvasLayer = null
var _pad: Control = null
# El boton de LANZAR (solo se ve apuntando; ver _refrescar_tactil). Se mantiene pulsado para cargar
# la fuerza, igual que el ESPACIO en el teclado.
var _boton_lanzar: Button = null


func _montar_tactil() -> void:
	if not Tactil.activo or _pad != null:
		return
	_capa_tactil = CanvasLayer.new()
	# Por debajo de la barra de tension de la lucha (100), por encima del HUD.
	_capa_tactil.layer = 90
	_capa_tactil.process_mode = Node.PROCESS_MODE_ALWAYS
	_lago.get_tree().root.add_child(_capa_tactil)
	_pad = _TOUCH_PAD.new()
	_capa_tactil.add_child(_pad)
	# LANZAR ES SU PROPIO BOTON, Y SE MANTIENE. Antes apuntar y cargar eran el MISMO dedo: tocabas
	# para elegir a donde tirar y con ese mismo toque ya se estaba llenando el medidor, asi que no
	# habia forma de corregir la punteria sin lanzar. Ahora son dos decisiones seguidas, que es como
	# se lanza una caña: primero eliges el sitio, luego cargas.
	#
	# Va con button_down/button_up y no con 'pressed' porque la fuerza ES el rato que aguantas: el
	# minijuego lee la accion "recolectar" con is_action_pressed, asi que se pulsa y se suelta a mano.
	_boton_lanzar = _pad.anadir_boton("Lanzar", Color(0.22, 0.38, 0.26))
	_boton_lanzar.button_down.connect(func(): Tactil.pulsar(&"recolectar"))
	_boton_lanzar.button_up.connect(func(): Tactil.soltar(&"recolectar"))
	_pad.anadir_boton("Recoger", Color(0.20, 0.30, 0.42)).pressed.connect(_recoger_sedal)
	_pad.anadir_boton("Salir", Color(0.42, 0.20, 0.22)).pressed.connect(_guardar_cana)
	_refrescar_tactil()


# QUE HACE EL DEDO EN CADA FASE. Apuntando, el toque elige el SITIO y no toca la accion (de cargar
# se encarga el boton Lanzar). En cuanto el sedal esta en el agua se vuelve al modo de siempre, que
# es lo que la lucha necesita: ahi mantener la pantalla ES la mecanica.
func _refrescar_tactil() -> void:
	if _pad == null:
		return
	var apuntando: bool = _lago._estado == Mod.APUNTANDO
	_pad.modo_apuntar(apuntando)
	if is_instance_valid(_boton_lanzar):
		_boton_lanzar.visible = apuntando


func _quitar_tactil() -> void:
	_pad = null
	# El boton de Lanzar pulsa la accion a mano (button_down) y la suelta en button_up: si el pad se
	# va con el dedo encima, ese button_up no llega nunca y la accion se queda pulsada para siempre.
	# El jugador saldria al mapa dando espadazos solo. Es la misma red que TouchPad._exit_tree.
	if is_instance_valid(_boton_lanzar) and _boton_lanzar.button_pressed:
		Tactil.soltar(&"recolectar")
	_boton_lanzar = null
	if is_instance_valid(_capa_tactil):
		_capa_tactil.queue_free()
	_capa_tactil = null


func _soltar() -> void:
	_lago._estado = Mod.LIBRE
	_lago._t = 0.0
	_quitar_tactil()
	_lago.dibujo_pesca._hilo.visible = false
	_lago._cana.visible = false
	_lago._mira.visible = false
	_lago._fuerza = 0.0
	Game.modales.salir_modal(_lago)
	# El minijuego se juega a espaciazos y lanzar es F: sin esto, la ultima pulsacion vuelve a
	# echar el sedal (o te lanza contra el bicho que tengas al lado) nada mas soltar.
	var jugador = _lago.get_tree().get_first_node_in_group("player")
	if jugador != null and jugador.has_method("bloquear_interaccion"):
		jugador.bloquear_interaccion()


# --- COBRO: el pez viene por el hilo, y SOLO al llegar es tuyo ---
func _paso_cobro(_delta: float) -> void:
	var jugador = _lago.get_tree().get_first_node_in_group("player")
	var destino: Vector2 = _lago.to_local(jugador.global_position) if jugador != null else Vector2.ZERO
	var t: float = clampf(_lago._t / Mod.COBRO_DUR, 0.0, 1.0)
	var aqui: Vector2 = _lago.pesca_red._corcho_base.lerp(destino, ease(t, 0.4))
	_lago.dibujo_pesca._pintar_corcho_en(aqui)
	if not _lago._pez.is_empty():
		_lago._pez["pos"] = aqui
		_lago.peces._colocar(_lago._pez)
	if t >= 1.0:
		_cobrar()


var _cobrando := false   # la sala aun no ha contestado: _paso_cobro llama aqui en cada fotograma

func _cobrar() -> void:
	if _cobrando:
		return
	var d: MaterialData = _lago._pez.get("data", null)
	var nonce: int = int(_lago._pez.get("nonce", 0))
	# Este SI sale del banco, pero lo saca la SALA al darmelo (operacion "pescar"): aqui solo suelto mi copia.
	_lago._pez = {}
	_lago._idx_enganchado = -1
	_lago._espero_mordida = false
	# EL ORDEN IMPORTA: primero se cobra y se paga el cebo, y la vuelta a la mira va LA ULTIMA. Al
	# reves, el re-equipado de _volver_a_apuntar pondria un cebo que la linea siguiente se gasta.
	if d != null:
		# EL CEBO SE PAGA AQUI Y SOLO AQUI: con la pieza ya en la mano. Ni al escaparse el pez ni al
		# recoger el sedal, para que fallar el tiron no cueste dos veces.
		_cobrando = true
		var aviso: String = await Game.recolectar.cobrar_pesca(nonce)
		_cobrando = false
		if not is_instance_valid(_lago) or not _lago.is_inside_tree():
			return
		if aviso != "":
			_lago.lanzar._decir(aviso)
	_volver_a_apuntar()


# ------------------------------------------------------------
#  GEOMETRIA DEL TIRO
# ------------------------------------------------------------
# La punta de la caña en coordenadas locales del charco: el jugador, subido un poco. De aqui salen
# TANTO el hilo como la linea de puntos de la mira, para que apuntes desde donde luego sale.
# De pixeles de PANTALLA a coordenadas del MUNDO. El pad vive en un CanvasLayer, asi que sus toques
# vienen en coordenadas de pantalla y hay que deshacer la camara para saber a que trozo de agua
# apuntan. Vector2.INF si no hay nada que tocar todavia (o no hay viewport).
func _mundo_desde_pantalla(pos: Vector2) -> Vector2:
	if pos == Vector2.INF:
		return Vector2.INF
	var vp: Viewport = _lago.get_viewport()
	if vp == null:
		return Vector2.INF
	return vp.get_canvas_transform().affine_inverse() * pos
