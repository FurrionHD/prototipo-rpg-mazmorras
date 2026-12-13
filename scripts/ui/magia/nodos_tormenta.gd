# ============================================================
# LO QUE HACEN LOS NODOS DE LA TORMENTA (13/12; campos en scripts/items/magia/campos_epicas.gd, memoria arboles-magia-tormenta).
# Lo llaman con una linea:
#   empezar()      golpes_magia._resolver_dispersa, antes de los golpes
#   antes_de()     ...antes de cada uno: a la mitad, el VENDAVAL (Tormenta perfecta): un golpe de Viento a cada uno de los de
#                  dentro, que extiende lo que lleven (la ley del Viento, combat_reacciones) y los junta hacia el centro
#   vecinos()      ...a quien salpica el rayo (tras el vendaval, contando donde van a acabar: el arrastre se ve despues)
#   gastar()       ...lo que se gasta: EL AGUA NO SE VA y TRUENO QUE ATURDE
#   al_acabar()    ...RAYO MAYOR
#   tras_hechizo() nodos_magia: SUPERCELULA, la nube se queda (aunque caiga sin nadie debajo: sin_nadie, combat_magia)
#   empieza_turno() turno_jugador: se mueve hacia donde haya mas enemigos y descarga otra vez. true si ya no queda nadie.
#
# LO QUE SE VE VIAJA AL JUGADOR: el vendaval y el rayo mayor son golpes con Estilo.TORMENTA_RAYO (el de Viento, el remolino; el
# de peso PESO_MAYOR, el rayo gordo: scripts/fx/magia_mayor/tormenta_arbol.gd) y la nube que se queda, una zona del suelo
# (ESTILO_NUBE, charcos_vista -> scripts/fx/nube_queda.gd). Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const _TZonas = preload("res://scripts/ui/tactico/zonas_jugador.gd")
const _TArbolFx = preload("res://scripts/fx/magia_mayor/tormenta_arbol.gd")
const ESTILO_NUBE := 28.0
const HUECO_JUNTOS := 30.0   # dos a los que ha juntado el vendaval, a menos de esto de pies a pies, quedan pegados

var _pantalla: Pantalla
var _mag:
	get: return _pantalla.magia
var _tm:
	get: return _pantalla.turno_mapa
var _pies: Dictionary = {}       # Combatant -> donde acabara tras el vendaval (vacio = sin vendaval)
var _centro: Vector2 = Vector2.ZERO
var _tras: int = 0               # 1 = el vendaval ya ha pasado (su tanda va en medio de las de los golpes)
var _nubes: Dictionary = {}      # Combatant (quien la lanzo) -> {spell, punto, turnos, golpes, clave}
var _golpes: Dictionary = {}     # los golpes de las descargas de antes de la nube que descarga ahora
var _descarga: bool = false      # la esta soltando la nube que se queda (no es un lanzamiento nuevo)
var _ultima: bool = true         # la ultima descarga (o la unica): aqui cae el Rayo mayor


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# ------------------------------------------------------------ LOS GOLPES
func empezar(spell: SpellData) -> void:
	_pies = {}
	_tras = 0
	if not _descarga:
		_golpes = {}
		_ultima = spell.supercelula <= 1


func tanda(i: int) -> int:
	return i + _tras


func antes_de(i: int, n: int, spell: SpellData, foco: float, dentro: Array, acc: Dictionary, orden: Array) -> void:
	if spell.vendaval <= 0.0 or dentro.is_empty() or i != n / 2:
		return
	var f = _tm.hechizos_mapa.forma_hechizo(spell, _mag._lanza(), _punto())
	_centro = f.centro
	var vivos: Array = dentro.filter(func(c): return (c as Combatant).is_alive())
	if vivos.is_empty():
		return
	for c in vivos:
		_pies[c] = _acaba(c, spell.vendaval_px)
	_pantalla._log_extra("🌪 ¡El vendaval entra en la tormenta y los arrastra hacia el centro!")
	_tras = 1
	for c in vivos:
		if not c.is_alive():
			continue
		var antes: int = _vistos(c)
		_pantalla.reacciones.otro_salto()   # (el viento, una vez por fotograma: aqui extiende cada golpe)
		_golpe(spell, c, Elementos.Elemento.VIENTO, spell.vendaval * foco, i, 1.0, acc, orden)
		if c.is_alive() and not c.imparable:
			_tm.tirones.pedir_atraccion(c, _mag._lanza(), _centro, spell.vendaval_px)
			for tr in _tm._tirones:
				if tr["c"] == c and float(tr["t"]) < 0.0 and tr.has("hacia"):
					tr["espera"] = -4.0   # (la tormenta tarda en llegar al vendaval)
					tr["saltar"] = antes   # arranca con el golpe de VIENTO, no con la primera gota
			var dsp: String = _pantalla.control_golpe.desplazado(c, spell.vendaval_px, _mag._lanza())
			if dsp != "":
				_pantalla._log_extra(dsp)


func _punto() -> Vector2:
	var yo: Combatant = _mag._lanza()
	if _mag._lanzador != null:
		return _mag._punto_lanzador
	return (_pantalla._casteos.get(yo, {}) as Dictionary).get("punto", _tm.pies_de(yo))


# Donde acaba 'c' (sus pies) cuando lo arrastre el vendaval: como tirones.pedir_atraccion.
func _acaba(c: Combatant, px: float) -> Vector2:
	var p: Vector2 = _tm.pies_de(c)
	if c.imparable:
		return p
	return p.move_toward(_centro, minf(px, maxf(0.0, p.distance_to(_centro) - _tm.tirones.HUECO_ATRAE)))


# Los golpes que 'c' ya tiene en la cola: son los que se van a ver antes que el del vendaval.
func _vistos(c: Combatant) -> int:
	if _pantalla._fx == null:
		return 0
	var b: Dictionary = _pantalla._bloque_de(c)
	return _pantalla._fx._cola.filter(func(ev): return is_same(ev["bv"], b) and not bool(ev.get("solo_dibujo", false))).size()


func vecinos(c: Combatant, radio: float) -> Array:
	if _pies.is_empty():
		return _tm.hechizos_mapa.vecinos_de(c, radio)
	return juntos(c, radio + HUECO_JUNTOS)


# Los que, tras el vendaval, quedan a 'px' de 'c' (de pies a pies). Vacio = no hay vendaval.
func juntos(c: Combatant, px: float = HUECO_JUNTOS + 12.0) -> Array:
	var out: Array = []
	if not _pies.has(c):
		return out
	for e in _pies:
		if e != c and (e as Combatant).is_alive() and (_pies[e] as Vector2).distance_to(_pies[c]) <= px:
			out.append(e)
	return out


func hay_vendaval(c: Combatant) -> bool:
	return _pies.has(c)


# Tras un golpe de 'elem' a 'o': gasta lo que lo amplificaba, salvo lo que digan los nodos.
func gastar(spell: SpellData, o: Combatant, elem: int) -> void:
	var mojado = o.get_status(StatusEffects.Id.MOJADO) if elem == Elementos.Elemento.RAYO else null
	_mag.textos_magia._gastar_amplificadores(o, elem)
	if mojado == null or not o.is_alive():
		return
	if spell.agua_no_se_va and not o.has_status(StatusEffects.Id.MOJADO):
		o.statuses.append(mojado)
	if spell.trueno_mojado > 0 and not o.es_inmune(StatusEffects.Id.ATURDIDO):
		if o.sumar_cargas_control(StatusEffects.Id.ATURDIDO, spell.trueno_mojado):
			_pantalla._log_extra("⚡ El trueno cala a %s y queda Aturdido." % _pantalla._etq(o))


# RAYO MAYOR: sobre el que sigue en pie y mas golpes ha recibido (con la Supercelula, sumando todas sus descargas).
func al_acabar(spell: SpellData, foco: float, n: int, acc: Dictionary, orden: Array) -> void:
	_pies = {}
	for c in acc:
		_golpes[c] = int(_golpes.get(c, 0)) + int(acc[c]["golpes"])
	if spell.rayo_mayor <= 0.0 or not _ultima:
		return
	var blanco: Combatant = null
	for c in _golpes:
		if (c as Combatant).is_alive() and (blanco == null or int(_golpes[c]) > int(_golpes[blanco])):
			blanco = c
	if blanco == null:
		return
	var parte: float = minf(spell.rayo_mayor + spell.rayo_mayor_golpe * float(_golpes[blanco]), spell.rayo_mayor_tope)
	_pantalla._log_extra("⚡ ¡El rayo mayor cae sobre %s, que ha recibido %d golpes!" % [_pantalla._etq(blanco), int(_golpes[blanco])])
	_golpe(spell, blanco, Elementos.Elemento.RAYO, parte * foco, n, _TArbolFx.PESO_MAYOR, acc, orden)


# Un golpe de los nodos: 'parte' del daño del hechizo entero. Cuenta como uno mas del hechizo (su daño, el registro y las
# muertes salen de 'acc' y 'orden', golpes_magia).
func _golpe(spell: SpellData, o: Combatant, elem: int, parte: float, t: int, peso: float, acc: Dictionary, orden: Array) -> void:
	var yo: Combatant = _mag._lanza()
	var res: Dictionary = StatsMath.resolve_spell(yo, o, spell, elem, parte)
	var d: float = float(res.damage)
	var mult: float = float(res.get("mult_elem", 1.0))
	var crit: bool = bool(res.get("crit", false))
	Combatant.elem_golpe = elem
	o.take_damage(d)
	Combatant.elem_golpe = -1
	_pantalla.efectos._fx_tanda(t if elem == Elementos.Elemento.VIENTO else tanda(t))
	_pantalla.efectos._fx_golpe(yo, o, d, crit, false, elem, CombatFX.Estilo.TORMENTA_RAYO, peso, false, "",
		AbilityData.Gesto.AUTO, null, 0, mult)
	_pantalla.efectos.verdadero.de_golpe(yo, o, d, true)   # (13/12)
	if _mag._lanzador == null:
		_pantalla.pasivas_mult._apuntar_dano(o, d, yo)
	if not acc.has(o):
		acc[o] = {"c": o, "dano": 0.0, "mult": 1.0, "crit": false, "golpes": 0, "trail": [], "estados": []}
		orden.append(o)
	var a: Dictionary = acc[o]
	a.dano = float(a.dano) + d
	a.mult = mult
	a.crit = bool(a.crit) or crit
	a.golpes = int(a.golpes) + 1
	a.trail.append("%s%s%.1f%s" % [Elementos.icono(elem), "💥" if crit else "", d, _mag.textos_magia._mult_sufijo(mult)])
	gastar(spell, o, elem)


# ------------------------------------------------------------ SUPERCELULA: la nube se queda
func tras_hechizo(spell: SpellData, punto: Variant, en_mapa: bool) -> void:
	if not _descarga and en_mapa and punto is Vector2 and spell.supercelula > 1:
		_dejar(spell, punto)


func sin_nadie(spell: SpellData, punto: Variant) -> void:
	if not _descarga and punto is Vector2 and spell.supercelula > 1:
		_golpes = {}
		_dejar(spell, punto)


func _dejar(spell: SpellData, punto: Vector2) -> void:
	var yo: Combatant = _mag._lanza()
	if _pantalla._espejo or yo == null or _tm == null or _tm.cuerpo_de(yo) == null:
		return
	_quitar(yo)
	var f = _tm.hechizos_mapa.forma_hechizo(spell, yo, punto)
	var clase: int = _TZonas.clase(_tm, yo)
	var clave: String = _tm.charcos.clave_charco(clase, _tm.huellas_red._cod(yo)) + "_nube"
	f.apertura = ESTILO_NUBE
	var t: int = spell.supercelula + 2   # (la quita la ultima descarga; si su dueño cae, se va sola)
	_tm._charcos[clave] = {"dueno": yo, "f": f, "turnos": t, "max": t, "ab": AbilityData.new(), "clase": clase,
		"jugador": true, "grande": "nube", "spell": spell}
	_tm.huellas_red._anotar_huella_red(yo, clase, f, 1.0)
	_tm.charcos_vista._charco_visible(clave, f, 1.0, yo)
	_nubes[yo] = {"spell": spell, "punto": punto, "turnos": spell.supercelula - 1, "golpes": _golpes.duplicate(), "clave": clave}
	_pantalla._log_extra("La nube se queda: volverá a descargar al empezar los %d turnos siguientes de %s." % [spell.supercelula - 1, yo.nombre]
		if spell.supercelula > 2 else "La nube se queda: volverá a descargar al empezar el turno siguiente de %s." % yo.nombre)


func _quitar(yo: Combatant) -> void:
	if _nubes.has(yo):
		_tm.charcos._quitar_pieza(String(_nubes[yo]["clave"]))
		_nubes.erase(yo)


func empieza_turno(yo: Combatant) -> bool:
	if _pantalla._espejo or yo == null or not _nubes.has(yo):
		return false
	var st: Dictionary = _nubes[yo]
	if not yo.is_alive() or _pantalla._vivos().is_empty():
		_quitar(yo)
		return false
	var spell: SpellData = st["spell"]
	st["turnos"] = int(st["turnos"]) - 1
	_ultima = int(st["turnos"]) <= 0
	var punto: Vector2 = _mejor_sitio(spell, yo, st["punto"])
	st["punto"] = punto
	if _tm._charcos.has(st["clave"]):
		var ch: Dictionary = _tm._charcos[st["clave"]]
		ch["f"].centro = punto
		_tm.huellas_red._anotar_huella_red(yo, int(ch["clase"]), ch["f"], 1.0)
		_tm.charcos_vista._charco_visible(String(st["clave"]), ch["f"], 1.0, yo)
	var dentro: Array = _tm.hechizos_mapa.dentro_del_hechizo(spell, yo, punto)
	var tocados: Array = []
	if dentro.is_empty():
		_pantalla._log_extra("La nube de %s se mueve, pero no tiene a nadie debajo." % yo.nombre)
	else:
		_pantalla._log_extra("La nube de %s se mueve y vuelve a descargar." % yo.nombre)
		_golpes = (st["golpes"] as Dictionary).duplicate()
		_descarga = true
		tocados = _mag.lanzar_de_enemigo(yo, spell, punto, dentro[0])
		_descarga = false
		st["golpes"] = _golpes.duplicate()
	if _ultima:
		_quitar(yo)
	_ultima = true
	var rematados: Array = []
	for t in tocados:
		if t is Combatant and not (t as Combatant).is_alive() and not rematados.has(t):
			rematados.append(t)
			_pantalla.muertes._morir_enemigo(t)
	if _pantalla._fx != null and not _pantalla._fx.ocupada() and not _pantalla._fx._cola.is_empty():
		_pantalla._fx.arrancar_cola()
		_pantalla.espejo.impactos_red._soltar_impactos_red()
	return _pantalla._vivos().is_empty()


# ¿La nube que descarga es la que ya estaba en el cielo? (apoyo_magia._forma_efecto: no sube de la mano)
func es_descarga() -> bool:
	return _descarga


# HACIA DONDE HAYA MAS ENEMIGOS, como mucho 'supercelula_paso': el sitio que mas pilla; a igualdad, el que menos se mueve. Si
# no llega a nadie, hacia el mas cercano.
func _mejor_sitio(spell: SpellData, yo: Combatant, desde: Vector2) -> Vector2:
	var sitios: Array = [desde]
	for k in 16:
		for p in [0.5, 1.0]:
			sitios.append(desde + Vector2.RIGHT.rotated(TAU * float(k) / 16.0) * spell.supercelula_paso * p)
	var mejor: Vector2 = desde
	var n_mejor: int = 0
	for s in sitios:
		var n: int = _tm.hechizos_mapa.dentro_del_hechizo(spell, yo, s).size()
		if n > n_mejor:
			n_mejor = n
			mejor = s
	if n_mejor > 0:
		return mejor
	var cerca: Combatant = null
	for e in _pantalla._vivos():
		if cerca == null or _tm.pies_de(e).distance_to(desde) < _tm.pies_de(cerca).distance_to(desde):
			cerca = e
	return desde if cerca == null else desde.move_toward(_tm.pies_de(cerca), spell.supercelula_paso)
