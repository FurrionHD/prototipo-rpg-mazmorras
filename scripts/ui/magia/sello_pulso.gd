# ============================================================
# EL SELLO ARCANO del Pulso menor (Nv5, 07/12; memoria arboles-magia-pulso-menor). Lo decidido con el jefe:
#   - El Pulso (con el nodo) le pone al enemigo una CORONA DE RUNAS (estado SELLO_ARCANO; se ve con corona_runas.gd).
#   - CADA GOLPE que encaje despues, DE CUALQUIERA (habilidad, basico, magia), le añade una runa. UNA POR TURNO: una
#     habilidad de varios golpes es un golpe; lo que llega en otro turno (la replica del martillo) es otro. Los daños con
#     el tiempo no son golpes.
#   - Con las 'sello_marcas' runas, el SIGUIENTE golpe la hace ESTALLAR: un sello_mult del daño de aquel Pulso a todos los
#     de su bando que esten a sello_radio de el (el tambien), y la corona se va.
# El golpe lo avisa el propio combatiente (Combatant.al_encajar, puesto mientras lleva la corona). La pelea la lleva la sala:
# en el espejo esto no corre (alli se ve el estado y sus runas, que viajan en sus extras). Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

var _pantalla = null
var _turno: int = 0   # cuantos turnos van en esta pelea (combat.turno_empieza): "uno por turno"


func montar(pantalla) -> void:
	_pantalla = pantalla
	if pantalla.has_signal("turno_empieza"):
		pantalla.turno_empieza.connect(_al_turno)


func _al_turno(_c) -> void:
	_turno += 1


# Tras un golpe del Pulso que ha entrado: si su hechizo lleva el Sello y aun no tiene corona, se la pone (sin runas: las
# pondran los golpes que vengan; los de este mismo turno no cuentan). 'dmg': lo que ha hecho este Pulso (la base del estallido).
func poner(spell: SpellData, o: Combatant, dmg: float, lanza: Combatant) -> void:
	if spell.sello_marcas <= 0 or _pantalla == null or _pantalla._espejo or o == null or not o.is_alive():
		return
	if o.has_status(StatusEffects.Id.SELLO_ARCANO):
		return   # ya la lleva: este golpe ya ha contado como runa (al encajarlo)
	o.apply_status(StatusEffects.Id.SELLO_ARCANO, 999)
	var e = o.get_status(StatusEffects.Id.SELLO_ARCANO)
	if e == null:
		return   # (inmune)
	e.extras = {"sello_runas": 0, "marcas": spell.sello_marcas, "mult": spell.sello_mult, "radio": spell.sello_radio,
		"base": dmg, "turno": _turno}
	e.autor = lanza
	e.magnitude = 0.0   # (las RUNAS van tambien en la magnitud: es lo que lleva un estado en la foto de la pelea al espejo)
	o.al_encajar = _encaja
	_pantalla._log_extra("🔯 El Pulso le pone a %s una corona de runas." % _pantalla._etq(o))


# 'o' acaba de encajar un golpe (no de los de con el tiempo).
func _encaja(o: Combatant) -> void:
	var e = o.get_status(StatusEffects.Id.SELLO_ARCANO)
	if e == null or _pantalla == null or _pantalla._espejo:
		o.al_encajar = Callable()
		return
	if int(e.extras.get("turno", -1)) == _turno:
		return   # otro golpe del mismo turno: ya conto
	e.extras["turno"] = _turno
	var n: int = int(e.extras.get("sello_runas", 0))
	if n < int(e.extras.get("marcas", 5)):
		e.extras["sello_runas"] = n + 1
		e.magnitude = float(n + 1)
		_pantalla._log_extra("🔯 La corona de %s suma una runa (%d de %d)." % [_pantalla._etq(o), n + 1, int(e.extras.get("marcas", 5))])
		return
	_estallar(o, e)


func _estallar(o: Combatant, e) -> void:
	o.al_encajar = Callable()
	var dano: float = float(e.extras.get("base", 0.0)) * float(e.extras.get("mult", 0.0))
	var radio: float = float(e.extras.get("radio", 0.0))
	o.quitar_estado(StatusEffects.Id.SELLO_ARCANO)   # (antes del daño: el estallido no le vuelve a contar)
	var tm = _pantalla.turno_mapa
	var tocados: Array = [o]
	if tm != null and radio > 0.0:
		var bando: Array = _pantalla._vivos() if _pantalla._enemies.has(o) else _pantalla._aliados_vivos()
		var c0: Vector2 = tm.pies_de(o)
		for v in bando:
			if v != o and (v as Combatant).is_alive() and tm.pies_de(v).distance_to(c0) <= radio:
				tocados.append(v)
	var nombres: PackedStringArray = []
	for v in tocados:
		if dano > 0.0 and (v as Combatant).is_alive():
			(v as Combatant).take_damage(dano)
			nombres.append(_pantalla._etq(v))
	_pantalla._log_extra("💥 El sello de %s estalla: %s de daño a %s." % [_pantalla._etq(o), _pantalla._n(dano), ", ".join(nombres)])
	print("[sello] estalla en %s: %.2f a %d (radio %.0f)" % [o.nombre, dano, tocados.size(), radio])
