# ============================================================
# ENTRAR EN LA PARTIDA: conectado, fase de entrada, atascos, saludar, permisos e invitaciones
# (tema de net.gd; llega a la capa por _red)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/net/net.gd")

var _red   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_red = capa


# --- HANDSHAKE + CONTRASEÑA ------------------------------------------------------------------

# Cliente: nada mas conectar, se presenta al host (id 1) con el codigo, su aspecto y su lugar.
func _on_connected_to_server() -> void:
	_red.estado_cambiado.emit("Conectado. Comprobando el código...")
	if not _red.mundo_compartido:
		# LAN de siempre: tengo mi propia partida cargada y hay que protegerla del mundo del host.
		# Guardo MI baul de materiales antes de que el host me mande el suyo (lo recupero al salir).
		_red.hogar._almacen_solo = Game.baul.a_lista()
		_red.hogar._almacen_guardado = true
		_red.partida._congelar_mi_mundo()   # para poder GUARDAR sin volcar en mi save nada del mundo del host

	# EL ASPECTO SOLO SI TENGO PERSONAJE. En un mundo compartido todavia no lo tengo (me lo va a dar
	# el host), y `Game.player_*` delega en Game.grupo.lider(), que con el grupo vacio NO devuelve null: se
	# INVENTA un PersonajeData en blanco y lo mete en la plantilla. Ese fantasma se quedaria ahi al
	# llegar el personaje de verdad. Asi que en compartido se saluda con un aspecto neutro y el bueno
	# se difunde solo (player.refrescar_grupo -> anunciar_aspecto) al pisar el pueblo.
	var col := Color(1, 1, 1)
	var met := 0.0
	var nom := Identidad.nombre
	var hue := 0   # la HUELLA de mi foto: la foto sube sola en cuanto la sala me admita (Net.fotos)
	var alp := 1.0
	if not _red.mundo_compartido:
		col = Game.player_color
		met = Game.player_metalico
		nom = Game.player_nombre
		hue = _red.fotos.publicar_pj(Game.grupo.lider())
		alp = Game.player_color_alpha

	# Sus PIEZAS (pelo y ropa) van con el resto del aspecto. En un mundo compartido todavia no hay
	# personaje, asi que ahi salen vacias y las buenas llegan luego con _listo.
	var pzs: Dictionary = {} if _red.mundo_compartido else Game.grupo.lider().aspecto_completo()["piezas"]
	_red.fase_entrada("saludo")
	_red._saludar.rpc_id(1, _red._codigo, Mod.PROTOCOLO, Identidad.id, Identidad.nombre,
		col, met, nom, _red._mi_lugar, hue, alp, pzs, _red.invitacion_saludo, IdsRed.sello())
	_red.invitacion_saludo = ""   # vale para ESTA entrada; la siguiente vez ya tendre personaje


func _entrada_atascada(fase: String) -> void:
	_red.entradas_atascadas += 1
	var que: String = {
		"conectando": "No se ha podido llegar por Steam a quien tiene el mundo abierto." if _red.tunel.modo == "cliente"
			else "No se ha encontrado ninguna partida en esa dirección.",
		"saludo": "La sala no contesta (puede que sea de otra versión del juego).",
		"alta": "La sala no ha contestado con tu personaje.",
		"alta_mudanza": "Nadie ha contestado si puedes traer a tu personaje.",
		"presentacion": "La sala ha dejado de contestar mientras entrabas.",
	}.get(fase, "Algo ha fallado al entrar.")
	print("[entrada] atascada en '%s'%s" % [fase, "" if _red._reintentada else ": la reintento"])
	var reintento: Callable = _red._reintento
	var puedo: bool = not _red._reintentada and reintento.is_valid()
	var a_menu: bool = fase == "presentacion" and _red.mundo_compartido   # ya me habian llevado a mi pueblo
	_red.desconectar()
	if a_menu:
		_red.avatares_red._sacar_a_escena(Mundos.menu_al_salir())
	if not puedo:
		_red.estado_cambiado.emit(que + " No se ha podido entrar: vuelve a intentarlo.")
		return
	_red._reintentada = true
	_red._en_reintento = true
	var arranca: bool = await reintento.call()
	_red._en_reintento = false
	if arranca:
		_red.estado_cambiado.emit(que + " Segundo intento...")
	else:
		_red.estado_cambiado.emit(que + " No se ha podido entrar: vuelve a intentarlo.")
var _esperan_permiso: Dictionary = {}   # peer -> true: en la puerta esperando a que le contesten (host)
var _al_responder: Dictionary = {}      # (07/12) peer -> Callable(si): una pregunta que no es la de entrar (la mudanza)

func _pedir_permiso(quien: int, nombre: String) -> void:
	await _preguntar(quien, nombre, "«%s» quiere entrar en el mundo por primera vez." % nombre)


# (07/12) LA MUDANZA (mudanza_sala.gd): la misma pregunta a los de dentro, con lo que trae, y su respuesta a 'al_responder'.
func pedir_mudanza(quien: int, nombre: String, texto: String, al_responder: Callable) -> void:
	_al_responder[quien] = al_responder
	await _preguntar(quien, nombre, texto)


func _preguntar(quien: int, nombre: String, texto: String) -> void:
	if _red.soy_sala:
		# LA SALA no tiene pantalla: se lo pregunta a los que estan DENTRO, y el primero que conteste decide.
		var dentro: Array = _red.humanos_dentro()
		if dentro.is_empty():
			if _al_responder.has(quien):
				_esperan_permiso[quien] = true
				_permiso_respondido(quien, nombre, false)
				return
			await _red.admitir_red._echar(quien, "Ahora mismo no hay nadie dentro que pueda dejarte entrar. Prueba cuando haya alguien.")
			return
		_esperan_permiso[quien] = true
		for p in dentro:
			_red._te_piden_permiso.rpc_id(p, quien, texto)
	else:
		var hud: Node = _red.get_tree().get_first_node_in_group("hud")
		if hud == null or not hud.has_method("pedir_permiso"):
			await _red.admitir_red._echar(quien, "Ahora mismo no hay nadie que pueda dejarte entrar. Prueba en un rato.")
			return
		_esperan_permiso[quien] = true
		hud.pedir_permiso(texto, func(si: bool): _permiso_respondido(quien, nombre, si), Mod.PLAZO_PERMISO)
	# El plazo tambien va AQUI: si el HUD desaparece (cambio de escena) su pregunta muere sin contestar,
	# y el de la puerta se quedaria esperando para siempre.
	await _red.get_tree().create_timer(Mod.PLAZO_PERMISO + 2.0).timeout
	if _esperan_permiso.has(quien):
		_permiso_respondido(quien, nombre, false)


func _permiso_respondido(quien: int, nombre: String, si: bool) -> void:
	if not _esperan_permiso.has(quien):
		return   # ya contestado (o por el plazo)
	_esperan_permiso.erase(quien)
	if not _red._en_la_puerta.has(quien):
		_al_responder.erase(quien)
		return   # se fue mientras tanto
	if _al_responder.has(quien):
		var cb: Callable = _al_responder[quien]
		_al_responder.erase(quien)
		cb.call(si)
		return
	if si:
		_red.estado_cambiado.emit("%s entra por primera vez: está creando su personaje." % nombre)
		_red.partida._crea_tu_personaje.rpc_id(quien, _red.nombre_para_invitados())
	else:
		_red.estado_cambiado.emit("No se ha dejado entrar a %s." % nombre)
		await _red.admitir_red._echar(quien, "No te han dejado entrar en este mundo.")


func _apuntar_invitacion(token: String, segundos: int, de: String) -> void:
	if token.length() < 16:
		return
	var ahora: int = int(Time.get_unix_time_from_system())
	for t in _red._invitaciones.keys():
		if int(_red._invitaciones[t]) < ahora:
			_red._invitaciones.erase(t)
	_red._invitaciones[token] = ahora + clampi(segundos, 60, 3600)
	print("[net] %s invita por Steam (%d invitaciones vivas)" % [de, _red._invitaciones.size()])


func _invitacion_valida(token: String) -> bool:
	return token != "" and _red._invitaciones.has(token) \
		and int(_red._invitaciones[token]) >= int(Time.get_unix_time_from_system())
