# ============================================================
# EL HECHIZO DE ENTRADA, EL CARGADO Y EL QUE VIAJA
# ============================================================
extends Node


# --- EL HECHIZO CON EL QUE ABRES LA PELEA (recitado en el mapa) -------------------------------
# Cuando el conjuro que has cantado fuera IMPACTA, no se resuelve ahi: se APUNTA aquí y lo cobra la
# pantalla de combate en cuanto se monta, por el camino normal de un hechizo. Así el daño, los
# estados, el área, los rebotes, la muerte y la excelia de Magia salen exactamente igual que si lo
# hubieras lanzado dentro, sin una segunda implementación que se desincronice con la primera.
#
# Es una nota de UN SOLO USO y de un solo hueco: se pone justo antes de abrir la pelea y se consume
# al montarla. Si la pelea no llega a abrirse, quien lo apuntó lo borra.
var _hechizo_entrada: Dictionary = {}
# Cuanto se espera a que la pelea se monte antes de dar el conjuro por perdido. En solitario es
# inmediato; en multi, pedir pelea es una vuelta por la red (y el dueño del piso puede decir que no,
# o mandarte a UNIRTE a la pelea de otro, que ya se ejecuta en su maquina y no en la tuya).
const HECHIZO_ENTRADA_ESPERA := 5.0
var _hechizo_entrada_t: float = 0.0

# 'apoyo' = si es una magia de apoyo echada a alguien que estaba PELEANDO: {peer, nombre, grupo}. Viaja
# con la ficha al unirte a esa pelea y el anfitrion la dirige a ese aliado (combat.aplicar_casteo_entrante).
func apuntar_hechizo_de_entrada(spell: SpellData, enemigo: Node, pj: PersonajeData,
		apoyo: Dictionary = {}) -> void:
	_hechizo_entrada = {"spell": spell, "enemigo": enemigo, "pj": pj, "apoyo": apoyo}
	_hechizo_entrada_t = HECHIZO_ENTRADA_ESPERA


func olvidar_hechizo_de_entrada() -> void:
	_hechizo_entrada = {}
	_hechizo_entrada_t = 0.0


# EL CANTO QUE TE INTERRUMPIERON. Estabas recitando en el mapa y te ha caido encima una pelea: el
# conjuro no se tira, se sigue DENTRO por la frase que llevabas. Es la hermana de arriba, y viaja por
# los mismos dos caminos de entrada; la diferencia es que aqui no hay nada que cobrar ni que
# devolver (el maná se paga al soltarlo), asi que si la pelea no se monta aqui, no se pierde nada.
var _canto_a_medias: Dictionary = {}

func apuntar_canto_a_medias(spell: SpellData, frase: int, pj: PersonajeData) -> void:
	if spell == null:
		return
	_canto_a_medias = {"spell": spell, "frase": frase, "pj": pj}


func _soltar_canto_a_medias(combat: Node, pj: PersonajeData, pe: PeleaViva = null) -> void:
	if pe == null:
		pe = Game.pelea
	if _canto_a_medias.is_empty() or combat == null:
		return
	if _canto_a_medias.get("pj") != pj:
		return   # el canto era de otro: no es el que entra ahora
	var nota := _canto_a_medias
	_canto_a_medias = {}
	var idx: int = pe.aliados_pjs.find(pj)
	if idx < 0 or not combat.has_method("retomar_canto"):
		return
	combat.retomar_canto(nota.get("spell"), int(nota.get("frase", 0)), idx)


# El conjuro apuntado CADUCA si la pelea no llega a abrirse aqui. Pasa en multi: el bicho era de
# otro y la pelea acaba ejecutandose en SU maquina (te unes como espejo), asi que este hechizo no
# tiene donde soltarse. En ese caso se DEVUELVE el maná: lo has recitado bien, no es culpa tuya.
# Lo tickea el jugador (ver player._physics_process).
func tick_hechizo_de_entrada(delta: float) -> void:
	if _hechizo_entrada.is_empty():
		return
	_hechizo_entrada_t -= delta
	if _hechizo_entrada_t > 0.0:
		return
	var pj: PersonajeData = _hechizo_entrada.get("pj")
	var spell: SpellData = _hechizo_entrada.get("spell")
	_hechizo_entrada = {}
	if pj == null or spell == null:
		return
	var devuelto: float = Game.coste_mana_efectivo(spell, pj)
	pj.current_mp = minf(Game.player_max_mp(pj), Game.player_mp(pj) + devuelto)
	print("[casteo] la pelea no se abrio aqui: %s se pierde y se devuelven %.2f MP" % [
		spell.nombre, devuelto])
	var hud: Node = get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("mostrar_toast"):
		hud.mostrar_toast("El conjuro se disipa sin llegar a ninguna pelea. Se te devuelve el maná.")


# Se lo pasa a la pantalla de combate y lo borra. El bicho viaja como INDICE dentro de los enemigos
# de la pelea: es lo único que significa lo mismo dentro de ella (el nodo del mapa no le sirve).
func _soltar_hechizo_de_entrada(combat: Node, pj: PersonajeData, pe: PeleaViva = null) -> void:
	if pe == null:
		pe = Game.pelea
	if _hechizo_entrada.is_empty() or combat == null:
		return
	var nota := _hechizo_entrada
	_hechizo_entrada = {}
	# Solo lo cobra QUIEN lo lanzó: si te unes a una pelea y el conjuro apuntado era de otro, no es
	# tuyo. (Hoy solo puede haber uno, pero esto lo deja atado si mañana hay más.)
	if nota.get("pj") != pj:
		return
	var idx: int = pe.enemigos.find(nota.get("enemigo"))
	var idx_lanza: int = pe.aliados_pjs.find(pj)
	if idx < 0 or idx_lanza < 0 or not combat.has_method("hechizo_de_entrada"):
		return
	combat.hechizo_de_entrada(nota.get("spell"), idx, idx_lanza)


# --- EL CONJURO CARGADO (04/11, el jefe) -------------------------------------------------------
#
# Recitado entero en el mapa (y ya pagado), pero sin soltar: andas con el y eliges donde cae
# (conjuro_cargado.gd). Viaja con la ficha a cualquier pelea en la que entres: con 'punto' sale solo en tu
# turno; sin el, te deja apuntarlo (combat_magia._mostrar_disparo). No caduca: el precio ya lo has pagado.
var _conjuro_cargado: Dictionary = {}

func cargar_conjuro(spell: SpellData, pj: PersonajeData) -> void:
	_conjuro_cargado = {"spell": spell, "pj": pj}


# El del lider (null = ninguno). De otro personaje no cuenta: lo lleva el que lo recito.
func conjuro_cargado() -> SpellData:
	return _conjuro_cargado.get("spell") if _conjuro_cargado.get("pj") == Game.lider() else null


func sitio_de_conjuro(punto: Variant) -> void:
	if _conjuro_cargado.is_empty():
		return
	if punto is Vector2:
		_conjuro_cargado["punto"] = punto
	else:
		_conjuro_cargado.erase("punto")


func conjuro_con_sitio() -> bool:
	return _conjuro_cargado.get("punto") is Vector2


func olvidar_conjuro_cargado() -> void:
	_conjuro_cargado = {}


# --- EL CONJURO QUE TE LLEVAS A LA PELEA DE OTRO ----------------------------------------------
#
# Las dos notas de arriba solo saben soltarse en una pelea QUE SE EJECUTA AQUI. Cuando te UNES a la
# de un compañero, la pelea corre en SU maquina y tu abres un espejo, asi que no habia donde
# soltarlas: el conjuro que acababas de cantar se disipaba a los 5 s (con el maná devuelto) y el
# canto a medias se quedaba colgado. Recitabas, te metias a ayudar, y el trabajo se perdia.
#
# Ahora la nota VIAJA con la ficha y el anfitrion la siembra en el doble (combat.aplicar_casteo_
# entrante). El flujo de turnos de siempre hace el resto: al llegar tu turno te saldra el disparo
# (o la frase por la que ibas), pedido a TU pantalla porque el doble es tuyo.
var _casteo_en_vuelo: Dictionary = {}

# Lo que se lleva ese personaje, si lleva algo. CONSUME la nota: dejarla apuntada haria que
# tick_hechizo_de_entrada devolviera el maná de un conjuro que SI ha entrado en la pelea.
#   {"ruta": String, "frase": int, "pagado": bool}
#   pagado=true  -> venia YA TERMINADO del mapa, y su maná se gasto en casteo_mapa
#   pagado=false -> canto a medias: el maná se cobra al soltarlo, como siempre
# OJO: NO limpia _casteo_en_vuelo al entrar. Se llama en bucle, una vez por personaje del grupo, y
# solo UNO puede traer nota; si limpiara aqui, la llamada del segundo (que devuelve {}) borraria la
# del primero y ya no habria nada que devolver si la union se deniega. Lo limpia quien abre el
# viaje: Net.peleas.solicitar_unirse (ver soltar_casteo_en_vuelo).
func casteo_para_viajar(pj: PersonajeData) -> Dictionary:
	if not _conjuro_cargado.is_empty() and _conjuro_cargado.get("pj") == pj:
		var sp0: SpellData = _conjuro_cargado.get("spell")
		var nota0 := _conjuro_cargado
		_conjuro_cargado = {}
		_casteo_en_vuelo = {"nota": "cargado", "datos": nota0}
		var d0: Dictionary = {"ruta": sp0.resource_path, "frase": sp0.longitud(), "pagado": true}
		if nota0.get("punto") is Vector2:
			d0["punto"] = [(nota0["punto"] as Vector2).x, (nota0["punto"] as Vector2).y]
		return d0
	if not _hechizo_entrada.is_empty() and _hechizo_entrada.get("pj") == pj:
		var sp: SpellData = _hechizo_entrada.get("spell")
		if sp != null:
			_casteo_en_vuelo = {"nota": "entrada", "datos": _hechizo_entrada}
			_hechizo_entrada = {}
			_hechizo_entrada_t = 0.0
			# La frase es la ULTIMA + 1 = "ya esta terminado": es lo que mira combat._begin_player_turn
			# para ir al disparo en vez de al examen.
			return {"ruta": sp.resource_path, "frase": sp.longitud(), "pagado": true,
				"apoyo": (_casteo_en_vuelo["datos"] as Dictionary).get("apoyo", {})}
	if not _canto_a_medias.is_empty() and _canto_a_medias.get("pj") == pj:
		var sp2: SpellData = _canto_a_medias.get("spell")
		if sp2 != null:
			var fr: int = int(_canto_a_medias.get("frase", 0))
			_casteo_en_vuelo = {"nota": "medias", "datos": _canto_a_medias}
			_canto_a_medias = {}
			return {"ruta": sp2.resource_path, "frase": fr, "pagado": false}
	return {}


# La union se denegó: la nota vuelve a su sitio. NO es opcional — para mandarla ya se le corto el
# canto al jugador, asi que sin esto el conjuro (y su maná) se pierden sin que nadie lo cuente. Con
# la nota de vuelta, tick_hechizo_de_entrada hace lo de siempre y devuelve el maná a los 5 s.
func devolver_casteo_en_vuelo() -> void:
	if _casteo_en_vuelo.is_empty():
		return
	var v := _casteo_en_vuelo
	_casteo_en_vuelo = {}
	if String(v.get("nota", "")) == "cargado":
		# Sigue cargado, pero el sitio era para la pelea que no ha sido: lo eliges otra vez.
		_conjuro_cargado = v["datos"]
		_conjuro_cargado.erase("punto")
	elif String(v.get("nota", "")) == "entrada":
		_hechizo_entrada = v["datos"]
		_hechizo_entrada_t = HECHIZO_ENTRADA_ESPERA
	else:
		_canto_a_medias = v["datos"]


# La union salio bien (o se empieza otra): lo que estuviera en vuelo ya no vuelve. Sin esto, una
# nota vieja de una union denegada podria resucitar en la SIGUIENTE.
func soltar_casteo_en_vuelo() -> void:
	_casteo_en_vuelo = {}
