# ============================================================
# LO QUE HACEN LOS NODOS DEL VENABLO DE TORMENTA (11/12; campos en scripts/items/magia/campos_epicas.gd, memoria
# arboles-magia-venablo). Lo llaman con una linea:
#   reparto()       hechizos_mapa.reparto_hechizo: Atraviesa desde el cielo (al de al lado mas cercano)
#   empezar()       nodos_magia.empezar: cuenta las lanzas de este lanzamiento
#   mult()          nodos_magia.mult_golpe: Remate y Pararrayos
#   tras_golpe()    nodos_magia.tras_golpe: Carga de aturdido (y cuenta los aciertos para el Trueno final)
#   tras_hechizo()  nodos_magia.tras_hechizo: Trueno final y clavar la Lanza clavada
#   turno_enemigo() charcos.charcos_turno_enemigo: la chispa de la Lanza clavada
# Lanza unica, Tres lanzas, Jabalina larga, Empuje (forma_tiron), Contra lo grande y la Lanza del cielo (su forma) van con
# campos que ya existian. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const PEGADOS := 45.0          # como las reacciones (combat_reacciones.PEGADOS)
const R_TRUENO := 50.0         # el trueno final, alrededor de su cuerpo
const R_AL_LADO := 70.0        # Atraviesa desde el cielo: lo lejos que puede estar el de al lado
const META_CLAVADA := &"lanza_clavada"   # en el enemigo: {"spell", "dueno"}

var _pantalla: Pantalla
var _mag:
	get: return _pantalla.magia
var _lanzas: Dictionary = {}     # Combatant -> lanzas que le han caido en este lanzamiento (Pararrayos)
var _aciertos: Dictionary = {}   # Combatant -> lanzas que le han entrado (Trueno final)


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


func reparto(spell: SpellData, out: Array) -> void:
	if not spell.lanza_cielo or spell.atraviesa.is_empty() or out.is_empty():
		return
	var primero: Combatant = out[0]["c"]
	var p0: Vector2 = _pantalla.turno_mapa.pies_de(primero)
	var mejor: Combatant = null
	var d_min: float = R_AL_LADO
	for e in _pantalla._vivos():
		if e == primero:
			continue
		var d: float = _pantalla.turno_mapa.pies_de(e).distance_to(p0)
		if d < d_min:
			d_min = d
			mejor = e
	if mejor != null:
		out.append({"c": mejor, "escala": float(out[0]["escala"]) * float(spell.atraviesa[0])})


func empezar(_spell: SpellData) -> void:
	_lanzas.clear()
	_aciertos.clear()


func mult(spell: SpellData, o: Combatant) -> float:
	var m: float = 1.0
	if spell.remate > 0.0 and o.current_hp < o.max_hp * 0.3:
		m *= 1.0 + spell.remate
	var n: int = int(_lanzas.get(o, 0))
	if spell.pararrayos > 0.0 and n > 0 and o.has_status(StatusEffects.Id.RAYO):
		m *= 1.0 + spell.pararrayos
	_lanzas[o] = n + 1
	return m


func tras_golpe(spell: SpellData, o: Combatant) -> void:
	_aciertos[o] = int(_aciertos.get(o, 0)) + 1
	if spell.carga_aturde > 0 and o.is_alive() and not o.es_inmune(StatusEffects.Id.ATURDIDO):
		if o.sumar_cargas_control(StatusEffects.Id.ATURDIDO, spell.carga_aturde):
			_pantalla._log_extra("⚡ La lanza deja a %s Aturdido." % _pantalla._etq(o))
		else:
			_pantalla._log_extra("⚡ La lanza sacude a %s (%s)." % [_pantalla._etq(o), o.texto_barra(StatusEffects.Id.ATURDIDO)])


func tras_hechizo(spell: SpellData, obj: Combatant, en_mapa: bool) -> void:
	var yo: Combatant = _mag._lanza()
	if not en_mapa or yo == null or obj == null:
		return
	# TRUENO FINAL: todas las lanzas, al mismo.
	if spell.trueno_final > 0.0 and _aciertos.size() == 1 and int(_aciertos.get(obj, 0)) >= spell.golpes() \
			and _pantalla.turno_mapa.cuerpo_de(obj) != null:
		_pantalla._log_extra("⚡ ¡Todas en %s: cae el trueno!" % _pantalla._etq(obj))
		var caja: Rect2 = _pantalla.turno_mapa.bulto_de(obj)
		var circ = CombatFormas.circulo(Vector2(caja.get_center().x, caja.end.y), R_TRUENO)
		_adorno(yo, obj, CombatFX.Estilo.ARBOL_TRUENO, 1.0)
		for e in _pantalla._vivos():
			if circ.toca(_pantalla.turno_mapa.bulto_de(e)):
				_pegar(yo, e, spell, spell.trueno_final, CombatFX.Estilo.ARBOL_TRUENO, yo)
	# LANZA CLAVADA: en el ultimo al que le entro (el objetivo, si sigue en pie).
	if spell.lanza_clavada > 0.0 and obj.is_alive() and _aciertos.has(obj):
		obj.set_meta(META_CLAVADA, {"spell": spell, "dueno": yo})
		_adorno(yo, obj, CombatFX.Estilo.ARBOL_CLAVADA, 1.0)
		_pantalla._log_extra("⚡ La lanza se queda clavada en %s." % _pantalla._etq(obj))


func turno_enemigo(e: Combatant) -> void:
	if not e.has_meta(META_CLAVADA):
		return
	var st: Dictionary = e.get_meta(META_CLAVADA)
	e.remove_meta(META_CLAVADA)
	_adorno(e, e, CombatFX.Estilo.ARBOL_CLAVADA, 0.0)
	var spell: SpellData = st["spell"]
	var dueno: Combatant = st["dueno"]
	if dueno == null or not is_instance_valid(dueno):
		return
	var pegados: Array = []
	for v in _pantalla._vivos():
		if v != e and _pantalla.turno_mapa.hueco_entre(e, v) <= PEGADOS:
			pegados.append(v)
	if pegados.is_empty():
		_pantalla._log_extra("⚡ La lanza clavada en %s chisporrotea: no tiene a nadie pegado." % _pantalla._etq(e))
		return
	_pantalla._log_extra("⚡ La lanza clavada en %s suelta chispas." % _pantalla._etq(e))
	for v in pegados:
		_pegar(dueno, v, spell, spell.lanza_clavada, CombatFX.Estilo.ARBOL_CHISPA, e)


# Un golpe de rayo de 'f' de una lanza de 'spell' (con lo que resista el que lo encaja), fuera del lanzamiento.
# 'estilo' y 'desde': con que se dibuja (desde = de donde sale el dibujo: la chispa sale del clavado, no del que lanzo).
# El golpe va con peso 0 (sin dibujo propio): el dibujo lo pone _adorno una vez (el trueno) o el golpe mismo (la chispa, peso 1).
func _pegar(de: Combatant, e: Combatant, spell: SpellData, f: float, estilo: int, desde: Combatant) -> void:
	var sp: SpellData = spell.duplicate()
	sp.dano_base = spell.dano_base * f
	var d: float = float(StatsMath.resolve_spell(de, e, sp, Elementos.Elemento.RAYO, 1.0).get("damage", 0.0))
	if d <= 0.0:
		return
	e.take_damage(d)
	_pantalla.pasivas_mult._apuntar_dano(e, d, de)
	_pantalla.efectos._fx_golpe(desde, e, d, false, false, Elementos.Elemento.RAYO, estilo,
		1.0 if estilo == CombatFX.Estilo.ARBOL_CHISPA else 0.0, true)
	if not e.is_alive():
		_pantalla.muertes._morir_enemigo(e)


# Un dibujo suelto (sin daño) que viaja a los espejos como un golpe: lo pinta venablo_rayos desde pasivas_vista.
func _adorno(desde: Combatant, a: Combatant, estilo: int, peso: float) -> void:
	_pantalla.efectos._fx_golpe(desde, a, 0.0, false, false, Elementos.Elemento.NINGUNO, estilo, peso, true)
