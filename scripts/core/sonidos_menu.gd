# ============================================================
#  sonidos_menu.gd -- LOS SONIDOS DE LOS MENUS (15/12). Cuelga de Sonido: Sonido.menus.pedir("confirmar")
#
#  NADIE TIENE QUE ACORDARSE DE PONERLOS. Todo boton que entra en el arbol se engancha aqui solo (son
#  mas de 170 sitios). El que no es un boton corriente lo dice con una marca:
#    b.set_meta(MARCA, "pestana")      ("" = este boton calla)
#
#  UN GESTO, UN SONIDO. Pulsar "Comprar" es un boton, cierra un modal y a veces cierra el menu: serian
#  tres sonidos a la vez. Por eso se PIDEN, y al acabar el frame suena solo el que mas dice (PRIORIDAD).
#  Es tambien lo que hara que beber una pocion suene a beber y no a beber + toc.
#
#  Solo suenan en TU maquina: no viajan por la red. Los ficheros los hace tools/audio/preparar_menus.py.
# ============================================================
extends Node

const CARPETA := "res://audio/ui/ui_%s_v%d.wav"
const TOPE_VERSIONES := 9
const VOCES := 6   # propias: un clic nunca le roba la voz a un golpe de la pelea (18/12: 6, la subida de nivel suena larga
#                    y encima las barras, que se pisan)
const MARCA := &"sonido_menu"

# Lo que no este aqui es un sonido propio de algo (beber, equipar...) y va por delante de todo lo comun.
const PRIORIDAD := {"cerrar_modal": 0, "pulsar": 1, "interruptor": 2, "pestana": 3, "cerrar": 4, "abrir": 5,
	"aviso": 6, "confirmar": 7, "no": 8}
const PROPIO := 9

# Una pizca de tono en lo que se pulsa sin parar. Lo demas suena siempre igual, para que se reconozca.
const BAILE := {"pulsar": 0.04, "pestana": 0.04, "interruptor": 0.03}

# Los botones que cierran, por su texto.
const TEXTOS_CERRAR := ["Cancelar", "Cerrar", "Volver", "Listo", "✕", "Rechazar", "No"]

# El acuse del guardado sale solo cada poco: con sonido seria una campanilla por minuto.
const AVISOS_CALLADOS := ["Guardando", "Guardado en", "Partida guardada"]

const MS_MISMO_GESTO := 200
const MS_BARRA := 70   # entre clic y clic al arrastrar una barra

var _voces: Array[AudioStreamPlayer] = []
var _cache: Dictionary = {}       # clave -> Array[AudioStream]
var _ultima: Dictionary = {}      # clave -> version que sono la ultima vez, para no repetirla
var _pedido: String = ""
var _azar := RandomNumberGenerator.new()   # el SUYO: gastando del comun, un clic cambiaba las tiradas de la pelea
var _ms_barra: int = 0
var _ms_ultimo: int = -9999
var sonados: Array[String] = []   # los ultimos, para las pruebas


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # los menus paran el arbol
	for i in VOCES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_voces.append(p)
	get_tree().node_added.connect(_al_entrar)


func pedir(clave: String) -> void:
	if clave == "":
		return
	# El modal se borra al FINAL del frame, cuando el boton que lo cerro ya ha sonado: ese gesto ya esta contado.
	if clave == "cerrar_modal" and Time.get_ticks_msec() - _ms_ultimo < MS_MISMO_GESTO:
		return
	if _pedido == "":
		_soltar_pedido.call_deferred()
	elif _peso(clave) <= _peso(_pedido):
		return
	_pedido = clave


# Corta uno que aun suena (o que iba a sonar): el que se salta una preparacion con un clic.
func callar(clave: String) -> void:
	if _pedido == clave:
		_pedido = ""   # _soltar_pedido, ya en cola, no encuentra nada que tocar
	for p in _voces:
		if p.playing and p.stream in _versiones(clave):
			p.stop()


func modal(tipo: int, abre: bool) -> void:
	# Las peleas, la extraccion y las pantallas de carga tambien son modales, y no son menus.
	var M = Game.menus_juego.Modal
	if tipo in [M.MENU, M.PERSONAJE, M.SISTEMA]:
		pedir("abrir" if abre else "cerrar")


func aviso(texto: String) -> void:
	for t in AVISOS_CALLADOS:
		if texto.begins_with(t):
			return
	pedir("aviso")


func _peso(clave: String) -> int:
	return int(PRIORIDAD.get(clave, PROPIO))


func _soltar_pedido() -> void:
	var clave: String = "cerrar" if _pedido == "cerrar_modal" else _pedido
	_pedido = ""
	var v: Array = _versiones(clave)
	if v.is_empty():
		return
	var i: int = _azar.randi() % v.size()
	if v.size() > 1 and i == int(_ultima.get(clave, -1)):
		i = (i + 1 + _azar.randi() % (v.size() - 1)) % v.size()
	_ultima[clave] = i
	# una libre; si no hay, la que menos le queda (no la primera: podia ser un sonido largo, como el de subir de nivel)
	var voz: AudioStreamPlayer = null
	var queda: float = INF
	for p in _voces:
		if not p.playing:
			voz = p
			break
		var q: float = p.stream.get_length() - p.get_playback_position() if p.stream != null else 0.0
		if q < queda:
			queda = q
			voz = p
	var baile: float = float(BAILE.get(clave, 0.0))
	voz.stream = v[i]
	voz.pitch_scale = _azar.randf_range(1.0 - baile, 1.0 + baile)
	voz.play()
	_ms_ultimo = Time.get_ticks_msec()
	sonados.append(clave)
	if sonados.size() > 20:
		sonados.pop_front()


func _versiones(clave: String) -> Array:
	if not _cache.has(clave):
		var res: Array = []
		for i in range(1, TOPE_VERSIONES + 1):
			var ruta: String = CARPETA % [clave, i]
			if not ResourceLoader.exists(ruta):
				break
			res.append(load(ruta))
		_cache[clave] = res
	return _cache[clave]


# --- EL ENGANCHE -----------------------------------------------------------
func _al_entrar(n: Node) -> void:
	if n is BaseButton:
		var b := n as BaseButton
		if not b.pressed.is_connected(_al_pulsar.bind(b)):
			b.pressed.connect(_al_pulsar.bind(b))
		if b is OptionButton and not (b as OptionButton).item_selected.is_connected(_al_elegir):
			(b as OptionButton).item_selected.connect(_al_elegir)
	elif n is Slider:
		var s := n as Slider
		if not s.value_changed.is_connected(_al_mover.bind(s)):
			s.value_changed.connect(_al_mover.bind(s))


func _al_pulsar(b: BaseButton) -> void:
	pedir(clave_de(b))


func clave_de(b: BaseButton) -> String:
	if b.has_meta(MARCA):
		return String(b.get_meta(MARCA))
	if b is CheckButton or b is CheckBox:
		return "interruptor"
	if b is Button and (b as Button).text in TEXTOS_CERRAR:
		return "cerrar"
	return "pulsar"


func _al_elegir(_i: int) -> void:
	pedir("interruptor")


# Solo si la mueve el jugador: al montar un menu, el codigo tambien cambia el valor de las barras.
func _al_mover(_v: float, s: Slider) -> void:
	var ahora: int = Time.get_ticks_msec()
	if ahora - _ms_barra < MS_BARRA or not s.is_visible_in_tree():
		return
	var raton: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and s.get_viewport().gui_get_hovered_control() == s
	if raton or s.has_focus():
		_ms_barra = ahora
		pedir("interruptor")


# UN BOTON APAGADO no avisa de que lo pulsan (Godot no emite nada), asi que se mira aqui.
func _input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	var b := get_viewport().gui_get_hovered_control() as BaseButton
	if b != null and b.disabled and String(b.get_meta(MARCA, "no")) != "":
		pedir("no")
