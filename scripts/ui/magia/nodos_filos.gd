# ============================================================
# LO QUE HACEN LOS NODOS DE LOS FILOS (10/12; memoria arboles-magia-filos; campos en scripts/items/magia/campos_raras.gd).
# Lo llaman con una linea:
#   portadores()  apoyo_magia._aplicar_imbuicion: a quien le llega (el elegido, o con el FILO PARA EL GRUPO todos los tuyos
#                 a filo_grupo de ti)
#   al_poner()    apoyo_magia: lo que pasa al ponerlo en cada portador (se apunta en el que lleva: META_FILO)
#   tras_golpe()  acciones (basico) y golpe_hab (habilidades), tras roll_imbue: lo de cada golpe
#   al_agotarse() textos_magia._gastar_imbue: el final (Pira, Descarga final, Ultimo golpe) y se quita lo suyo
# (Los campos, en el paso 3.)
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
const _TCampo = preload("res://scripts/ui/magia/campo_filo.gd")
var campo: _TCampo   # (10/12) los campos (brasas, tormenta, charcos)
var _mag:
	get: return _pantalla.magia


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla
	campo = _TCampo.new(pantalla)


func portadores(spell: SpellData, elegido: Combatant) -> Array:
	if spell.filo_grupo <= 0.0 or _pantalla.turno_mapa == null:
		return [elegido]
	var yo: Combatant = _mag._lanza()
	var tm = _pantalla.turno_mapa
	var out: Array = []
	for c in _pantalla._aliados_vivos():
		if tm.cuerpo_de(c) != null and tm.pies_de(c).distance_to(tm.pies_de(yo)) <= spell.filo_grupo:
			out.append(c)
	if elegido != null and not out.has(elegido):
		out.append(elegido)
	return out


const META_FILO := &"filo_magia"   # en el portador: lo de su arbol que hace falta en cada golpe y al acabarse


func al_poner(spell: SpellData, q: Combatant) -> void:
	if q == null:
		return
	q.set_meta(META_FILO, {"spell": spell, "elem": spell.elemento_imbuido(), "golpeados": [], "ultimo": null,
		"elem_dano": 0.0})
	# ESCUDO DE AGUA: un escudo de esta parte de su vida (si ya llevaba uno mayor, ese).
	if spell.filo_escudo > 0.0 and q.runa_escudo_agua < q.max_hp * spell.filo_escudo:
		q.runa_escudo_agua = q.max_hp * spell.filo_escudo
		q.runa_escudo_max = q.runa_escudo_agua
		q.escudo_luz = false
		q.runa_agua_rota = false
		_pantalla._log_extra("💧 El agua cubre a %s: escudo de %s." % [q.nombre, _pantalla._n(q.runa_escudo_agua)])
	# PIES DE RAYO: Presteza mientras dura (se quita al agotarse).
	if spell.filo_presteza:
		q.apply_status(StatusEffects.Id.PRESTEZA, 99)


# Tras un golpe del portador que ha entrado ('res': el resultado del golpe, con su dmg_imbue).
func tras_golpe(q: Combatant, obj: Combatant, res: Dictionary) -> void:
	if q == null or obj == null or not q.has_meta(META_FILO) or q.imbue_usos <= 0:
		return
	var st: Dictionary = q.get_meta(META_FILO)
	var spell: SpellData = st["spell"]
	var d_e: float = float(res.get("dmg_imbue", 0.0))
	st["ultimo"] = obj
	if d_e > 0.0:
		st["elem_dano"] = d_e
	if not (st["golpeados"] as Array).has(obj):
		(st["golpeados"] as Array).append(obj)
	var tm = _pantalla.turno_mapa
	# ASCUAS QUE SALTAN: si lleva la Quemadura, puede saltar al de al lado.
	if spell.filo_salta > 0.0 and obj.has_status(spell.imbue_estado) and tm != null and randf() < spell.filo_salta:
		for v in tm.hechizos_mapa.vecinos_de(obj, spell.filo_salta_radio):
			if (v as Combatant).is_alive() and not v.has_status(spell.imbue_estado) and not v.es_inmune(spell.imbue_estado):
				v.apply_status(spell.imbue_estado)
				_pantalla._log_extra("🔥 La quemadura salta a %s." % _pantalla._etq(v))
				break
	# CHISPA QUE SALTA: a otro enemigo cercano, con parte del rayo de este golpe.
	if spell.filo_chispa > 0.0 and d_e > 0.0 and tm != null:
		var otro: Combatant = tm.hechizos_mapa.siguiente_en_cadena(obj, [obj], spell.filo_salta_radio)
		if otro != null:
			_golpe_de(q, otro, d_e * spell.filo_chispa, int(st["elem"]), spell, "la chispa")
	# CORRIENTE: lo aparta.
	if spell.filo_corriente > 0.0 and obj.is_alive() and tm != null:
		tm.tirones.pedir_tiron(obj, q, -spell.filo_corriente)
	# SANGRE QUE ARDE: le quema al portador (nunca por debajo de 1).
	if spell.filo_sangre > 0.0 and q.is_alive():
		q.current_hp = maxf(1.0, q.current_hp - q.max_hp * spell.filo_sangre)
	# FILO QUE CURA: parte del agua que ha hecho.
	if spell.filo_cura > 0.0 and d_e > 0.0 and q.is_alive():
		q.heal(d_e * spell.filo_cura)
	q.set_meta(META_FILO, st)


# Se le acaban los usos al portador: el FINAL de su arbol y se quita lo suyo (la Presteza de Pies de rayo).
func al_agotarse(q: Combatant) -> void:
	if q == null or not q.has_meta(META_FILO):
		return
	var st: Dictionary = q.get_meta(META_FILO)
	q.remove_meta(META_FILO)
	var spell: SpellData = st["spell"]
	if spell.filo_presteza:
		q.quitar_estado(StatusEffects.Id.PRESTEZA)
	var d: float = float(st["elem_dano"]) * spell.filo_final_mult
	var elem: int = int(st["elem"])
	if d <= 0.0 or _pantalla._vivos().is_empty():
		return
	match spell.filo_final:
		1:   # PIRA FINAL: cada quemado que golpeo revienta
			for g in st["golpeados"]:
				if (g as Combatant).is_alive() and g.has_status(StatusEffects.Id.QUEMADURA):
					_golpe_de(q, g, d, elem, spell, "la pira")
		2:   # DESCARGA FINAL: una cadena de 4 saltos desde el ultimo
			var desde: Combatant = st["ultimo"]
			var ya: Array = []
			for k in 4:
				if desde == null or _pantalla.turno_mapa == null:
					break
				var sig: Combatant = desde if k == 0 and desde.is_alive() else \
					_pantalla.turno_mapa.hechizos_mapa.siguiente_en_cadena(desde, ya, 75.0)
				if sig == null:
					break
				_golpe_de(q, sig, d, elem, spell, "la descarga")
				ya.append(sig)
				desde = sig
		3:   # ULTIMO GOLPE: uno de agua de mas al ultimo
			var u: Combatant = st["ultimo"]
			if u != null and u.is_alive():
				_golpe_de(q, u, d, elem, spell, "el ultimo golpe")


# Un golpe de elemento de mas (ya calculado): daño, dibujo, registro y, si cae, se remata.
func _golpe_de(q: Combatant, e: Combatant, d: float, elem: int, spell: SpellData, que: String) -> void:
	if e == null or not e.is_alive() or d <= 0.0:
		return
	e.take_damage(d)
	_pantalla.pasivas_mult._apuntar_dano(e, d, q)
	_pantalla.efectos._fx_golpe(q, e, d, false, false, elem, _pantalla.efectos._estilo_hechizo(spell, elem, false, true), 1.0, true)
	_pantalla._log_extra("%s %s: %s a %s." % [Elementos.icono(elem), que, _pantalla._n(d), _pantalla._etq(e)])
	if not e.is_alive():
		_pantalla.muertes._morir_enemigo(e)
