# ============================================================
# TIRAR, ATRAER Y APARTAR cuerpos por el mapa
# (tema de combat_tactico.gd: combat.turno_mapa.tirones; llega a el por _tm)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const Mod = preload("res://scripts/ui/combat_tactico.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# LA HUELLA CON LA QUE SUELTA 'ab': la de su carga si la estaba cargando (fija, se borra del suelo al soltar)
# y si no la mejor desde donde esta. Se gira hacia ella.
var ultima_forma_enemigo = null
const T_TIRON_ESPERA := 3.0

# 'con_golpe_de' (12/11, la Sobrecarga): arranca cuando se ve el golpe de ESE, no el de 'c'. A los que aparta una reaccion
# no les pega nadie: esperando su propio golpe se quedaban colgados hasta T_TIRON_ESPERA (3 s despues del rayo).
# 'desplaza' (01/12, el Choque en cadena): el desplazamiento ya decidido (el empujon que se para al estamparse contra otro,
# choque_de_tiron); null = el de siempre.
func pedir_tiron(c: Combatant, de: Combatant, px: float, con_golpe_de: Combatant = null, desplaza = null) -> void:
	if _pantalla._espejo or c == null or de == null or is_zero_approx(px) or c.imparable:
		return
	# (30/11) PLANTADO (escudo grande, boton Defender): defendiendo, un % de que no te muevan.
	if c.defiende_boton and c.fac_e("plantado") > 0.0 and randf() < c.fac_e("plantado"):
		return
	if c.carne_plantado() or c.plantado_por_muro():   # (30/11) Plantado en carne, Inamovible (Muro)
		return
	if c.firme_cargando():   # (02/12) Firme en la carga (Tajo del verdugo)
		return
	var tr := {"c": c, "de": de, "px": px, "espera": 0.0, "t": -1.0}
	if con_golpe_de != null:
		tr["espera_a"] = con_golpe_de
	if desplaza != null:
		tr["desplaza"] = desplaza
	if not _tiron_a_otro_humano(tr):
		_tm._tirones.append(tr)


# ATRAER A UN PUNTO (la Vorágine): como el tiron, pero hacia 'hacia' (el centro de la huella) y sin pasarse de el.
func pedir_atraccion(c: Combatant, de: Combatant, hacia: Vector2, px: float) -> void:
	if _pantalla._espejo or c == null or de == null or px <= 0.0 or c.imparable:
		return
	var tr := {"c": c, "de": de, "px": px, "hacia": hacia, "espera": 0.0, "t": -1.0}
	if not _tiron_a_otro_humano(tr):
		_tm._tirones.append(tr)


# APARTAR A UN LADO de la linea del que embiste (la Embestida del jabali, 28/09): cada uno sale hacia SU lado
# de la linea (el de la ultima huella que solto el enemigo); el que va justo por el medio, a uno por su codigo.
# 'fuera' (10/10, las embestidas): por lo menos hasta quedar FUERA de la raya, que el bicho sigue de largo por ella.
func pedir_apartar(c: Combatant, de: Combatant, px: float, fuera: bool = false) -> void:
	if _pantalla._espejo or c == null or de == null or px <= 0.0:
		return
	var tr := {"c": c, "de": de, "px": px, "desplaza": _apartado_de(c, de, px, fuera), "espera": 0.0, "t": -1.0}
	if not _tiron_a_otro_humano(tr):
		_tm._tirones.append(tr)


# UN DESPLAZAMIENTO YA DECIDIDO (17/12, caer_encima.gd), cuando se vea el golpe.
func pedir_desplazar(c: Combatant, de: Combatant, desplaza: Vector2) -> void:
	if _pantalla._espejo or c == null or de == null:
		return
	var tr := {"c": c, "de": de, "px": desplaza.length(), "desplaza": desplaza, "espera": 0.0, "t": -1.0}
	if not _tiron_a_otro_humano(tr):
		_tm._tirones.append(tr)


# HACIA DONDE Y CUANTO aparta a 'c' la habilidad de 'de' (con su huella, ultima_forma_enemigo): a un lado de la raya.
func _apartado_de(c: Combatant, de: Combatant, px: float, fuera: bool) -> Vector2:
	var f = ultima_forma_enemigo
	var eje: Vector2 = f.dir if f != null and f.dir != Vector2.ZERO else (_tm.pos_de(c) - _tm.pos_de(de)).normalized()
	var perp := Vector2(-eje.y, eje.x)
	var origen: Vector2 = f.origen if f != null else _tm.pies_de(de)
	var lado: float = signf(perp.dot(_tm.pies_de(c) - origen))
	if is_zero_approx(lado):
		lado = 1.0 if _tm.huellas_red._cod(c) % 2 == 0 else -1.0
	if fuera and f != null and f.tipo == CombatFormas.Tipo.LINEA:
		# Medido con SU CAJA (la que pilla la raya), y hacia el lado en que esta su caja: con los pies, si la raya le
		# pasaba entre los pies y el centro de la caja, se le sacaba hacia el lado corto y se quedaba dentro.
		var r: Rect2 = _tm.bulto_de(c)
		var medio: float = absf(perp.x) * r.size.x * 0.5 + absf(perp.y) * r.size.y * 0.5
		var al_eje: float = perp.dot(r.get_center() - origen)
		if not is_zero_approx(al_eje):
			lado = signf(al_eje)
		px = maxf(px, f.ancho * 0.5 + medio - absf(al_eje) + 3.0)
		# Si por ese lado hay pared (o se sale de la arena), por el otro: si no, se queda en medio y le pasa por encima.
		if not _cabe_apartado(c, perp * lado * px):
			var px2: float = f.ancho * 0.5 + medio + absf(al_eje) + 3.0
			if _cabe_apartado(c, -perp * lado * px2):
				lado = -lado
				px = px2
	return perp * lado * px


# (30/11, Embestida) CONTRA QUE SE ESTAMPA un empujon de 'px' (negativo) a 'c' desde 'de', antes de hacerlo: {"pared": true}
# si la pared o el borde de la arena le paran antes de acabar, {"contra": otro} si se da con otro de su bando por el camino,
# {} si llega entero. Se mira por los mismos pasos que _tick_tirones.
func choque_de_tiron(c: Combatant, de: Combatant, px: float) -> Dictionary:
	var cuerpo: Node2D = _tm.cuerpo_de(c)
	if cuerpo == null or _tm.cuerpo_de(de) == null or px >= 0.0:
		return {}
	var desde: Vector2 = _tm.pos_de(c)
	var hasta: Vector2 = _hasta_de_tiron({"c": c, "de": de, "px": px}, desde)
	var a_pies: Vector2 = _tm.pies_de(c) - desde
	var bando: Array = _pantalla._vivos() if _pantalla._enemies.has(c) else _pantalla._aliados_vivos()
	var pasos: int = maxi(1, ceili(desde.distance_to(hasta) / 4.0))
	for k in range(1, pasos + 1):
		var p: Vector2 = desde.lerp(hasta, float(k) / float(pasos))
		if not _tm._sobre_suelo(p, cuerpo) or not _tm._en_arena(p):
			return {"pared": true}
		for o in bando:
			if o != c and _tm.pies_de(o).distance_to(p + a_pies) < _tm.radio_pisa(c) + _tm.radio_pisa(o):
				# (01/12) "desplaza": hasta el paso de antes, pegado al otro (si no se aparta, el empujon acaba ahi)
				return {"contra": o, "desplaza": desde.lerp(hasta, float(k - 1) / float(pasos)) - desde}
	return {}


# Si 'c' puede hacer ese apartado entero sin toparse con pared ni salirse de la arena (como lo para _tick_tirones).
func _cabe_apartado(c: Combatant, desplaza: Vector2) -> bool:
	var cuerpo: Node2D = _tm.cuerpo_de(c)
	if cuerpo == null:
		return false
	var desde: Vector2 = _tm.pos_de(c)
	var pasos: int = maxi(1, ceili(desplaza.length() / 4.0))
	for k in range(1, pasos + 1):
		var p: Vector2 = desde + desplaza * (float(k) / float(pasos))
		if not _tm._sobre_suelo(p, cuerpo) or not _tm._en_arena(p):
			return false
	return true


# EL PERSONAJE DE OTRO HUMANO no se puede arrastrar desde aqui: su cuerpo lo mueve SU maquina (y en la
# sala, TODOS son de otro). Asi que el sitio donde acaba se decide YA, con la pared que lo
# para, y viaja como un desliz EMPUJON, que su maquina hace al encajar el golpe; aqui se apunta en _pos.
# Antes se movia solo la copia de esta maquina: en las pantallas de los jugadores no se movia nadie, y la
# pelea contaba con un sitio donde el personaje no estaba.
func _tiron_a_otro_humano(tr: Dictionary) -> bool:
	var c: Combatant = tr["c"]
	if not Net.activo or not _pantalla._aliados.has(c) or _tm._es_mio(c):
		return false
	var cuerpo: Node2D = _tm.cuerpo_de(c)
	if cuerpo == null or _tm.cuerpo_de(tr["de"]) == null:
		return true   # sin cuerpo no hay nada que mover (y tampoco aqui)
	var desde: Vector2 = _tm.pos_de(c)
	var hasta: Vector2 = _hasta_de_tiron(tr, desde)
	# La pared (o el borde de la arena) lo para, igual que en _tick_tirones.
	var pasos: int = maxi(1, ceili(desde.distance_to(hasta) / 4.0))
	var fin: Vector2 = desde
	for k in range(1, pasos + 1):
		var p: Vector2 = desde.lerp(hasta, float(k) / float(pasos))
		if not _tm._sobre_suelo(p, cuerpo) or not _tm._en_arena(p):
			break
		fin = p
	if fin.distance_to(desde) > 1.0:
		_tm.deslices.pedir_desliz(c, fin, Mod.Desliz.EMPUJON, 1, Mod._TDeslices.T_TIRON)
	return true


# Hasta donde se acercan al centro los que atrae un pozo: no se amontonan todos en el mismo pixel.
const HUECO_ATRAE := 12.0

func _arrancar_tiron(tr: Dictionary) -> void:
	var c: Combatant = tr["c"]
	var cuerpo: Node2D = _tm.cuerpo_de(c)
	# UN CUERPO, UN TIRON A LA VEZ (12/11): si ya le estaban moviendo, el nuevo sale de donde este y el viejo se deja.
	# Dos a la vez se pisaban fotograma a fotograma (cada uno coloca el cuerpo en SU recorrido).
	for otro in _tm._tirones.duplicate():
		if otro != tr and otro["c"] == c and float(otro["t"]) >= 0.0:
			_tm._tirones.erase(otro)
	tr["t"] = 0.0
	tr["desde"] = Vector2.ZERO
	tr["hasta"] = Vector2.ZERO
	if cuerpo == null or not c.is_alive() or _tm.cuerpo_de(tr["de"]) == null:
		return
	var desde: Vector2 = cuerpo.global_position
	tr["desde"] = desde
	tr["hasta"] = _hasta_de_tiron(tr, desde)


# Adonde lleva un tiron a 'c', saliendo de 'desde' (su nodo). La pared no se mira aqui.
func _hasta_de_tiron(tr: Dictionary, desde: Vector2) -> Vector2:
	var c: Combatant = tr["c"]
	# UN DESPLAZAMIENTO YA DECIDIDO (apartar a un lado, pedir_apartar).
	if tr.has("desplaza"):
		return desde + Vector2(tr["desplaza"])
	# HACIA UN PUNTO (la Vorágine): sus pies van hacia el, sin pasarse (se quedan a HUECO_ATRAE del centro).
	if tr.has("hacia"):
		var pies: Vector2 = _tm.pies_de(c)
		var hacia: Vector2 = tr["hacia"]
		var largo_a: float = minf(float(tr["px"]), maxf(0.0, pies.distance_to(hacia) - HUECO_ATRAE))
		return desde + (hacia - pies).normalized() * largo_a
	# NEGATIVO = EMPUJON (la Embestida, la Marea): se aleja de quien golpea. La pared lo para (_tick_tirones).
	if float(tr["px"]) < 0.0:
		return desde + (desde - _tm.pos_de(tr["de"])).normalized() * -float(tr["px"])
	var largo: float = minf(float(tr["px"]), maxf(0.0, _tm.hueco_entre(tr["de"], c) - Mod.ALCANCE_MINIMO))
	return desde + (_tm.pos_de(tr["de"]) - desde).normalized() * largo


func _tick_tirones(delta: float) -> void:
	if _tm._tirones.is_empty():
		return
	for tr in _tm._tirones.duplicate():
		if not _tm._tirones.has(tr):
			continue   # lo ha sustituido otro que acaba de arrancar en este mismo cuerpo
		if float(tr["t"]) < 0.0:
			tr["espera"] = float(tr["espera"]) + delta * _pantalla._vel_pelea   # (14/12) a x2, el tope a la mitad
			if float(tr["espera"]) >= T_TIRON_ESPERA:
				_arrancar_tiron(tr)
			continue
		var c: Combatant = tr["c"]
		var cuerpo: Node2D = _tm.cuerpo_de(c)
		var desde: Vector2 = tr["desde"]
		var hasta: Vector2 = tr["hasta"]
		if cuerpo == null or not c.is_alive() or desde.is_equal_approx(hasta):
			_tm._tirones.erase(tr)
			if tr.get("luego", {}).has("vor"):
				_despues(tr)   # (11/12) ya estaba en el centro del pozo: sale igual por el otro
			continue
		tr["t"] = float(tr["t"]) + delta * _pantalla._vel_pelea
		var u: float = clampf(float(tr["t"]) / Mod._TDeslices.T_TIRON, 0.0, 1.0)
		# Arranca de golpe y frena al llegar: es un tiron, no un paseo.
		var p: Vector2 = desde.lerp(hasta, 1.0 - (1.0 - u) * (1.0 - u))
		if not _tm._sobre_suelo(p, cuerpo) or not _tm._en_arena(p):
			_tm._tirones.erase(tr)
			_despues(tr)
			continue
		_tm._colocar(c, cuerpo, p)
		if u >= 1.0:
			_tm._tirones.erase(tr)
			_despues(tr)


# (10/12) LO QUE VA DETRAS de un tiron (la Resaca del Torrente: la ola vuelve y arrastra hacia quien la lanzo).
func _despues(tr: Dictionary) -> void:
	var l: Dictionary = tr.get("luego", {})
	var c: Combatant = tr["c"]
	if l.has("vor"):
		_pantalla.magia.nodos_magia.voragine.despues(c, l)   # (11/12) Dos pozos y Escupe (Voragine)
		return
	if l.is_empty() or c == null or not c.is_alive() or l.get("de") == null:
		return
	pedir_atraccion(c, l["de"], _tm.pies_de(l["de"]), float(l["px"]))


# Los empujados, DEL MAS CERCANO AL MAS LEJANO de quien empuja (07/12): si el de detras se movia antes, el de delante ya no
# tenia contra quien estamparse (Contra la pared salia o no segun el orden en que venian; prueba_arbol_martillo inestable).
func por_cercania(lista: Array, de: Combatant) -> Array:
	var out: Array = lista.duplicate()
	var o: Vector2 = _tm.pies_de(de)
	out.sort_custom(func(a, b): return _tm.pies_de(a).distance_to(o) < _tm.pies_de(b).distance_to(o))
	return out
