# ============================================================
# LO QUE HACEN LOS NODOS DE LOS FILOS (10/12; memoria arboles-magia-filos; campos en scripts/items/magia/campos_raras.gd).
# Lo llaman con una linea:
#   portadores()  apoyo_magia._aplicar_imbuicion: a quien le llega (el elegido, o con el FILO PARA EL GRUPO todos los tuyos
#                 a filo_grupo de ti)
#   al_poner()    apoyo_magia: lo que pasa al ponerlo en cada portador (se apunta en el que lleva: META_FILO)
#   tras_golpe()  acciones (basico) y golpe_hab (habilidades), tras roll_imbue: lo de cada golpe
#   al_agotarse() textos_magia._gastar_imbue: el final (Pira, Descarga final, Ultimo golpe) y se quita lo suyo
# (11/12, el jefe) EL FINAL SALTA UNA VEZ POR LANZAMIENTO: todos los portadores de un lanzamiento comparten su 'lanz'; salta
# al acabarse el ULTIMO (con el Filo para el grupo, una vez y no cuatro) o AL VOLVER A TIRARLO antes (salta ahi y el nuevo
# empieza limpio). Lo de los Filos epicos (Radiante, Umbrio), en nodos_filos_epicos.gd.
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const _Epicos = preload("res://scripts/ui/magia/nodos_filos_epicos.gd")
const _Heraldo = preload("res://scripts/ui/magia/nodos_heraldo.gd")
const _Mantos = preload("res://scripts/ui/magia/nodos_mantos.gd")   # (11/12) lo propio de los Mantos

var _pantalla: Pantalla
const _TCampo = preload("res://scripts/ui/magia/campo_filo.gd")
var campo: _TCampo   # (10/12) los campos (brasas, tormenta, charcos)
var _mag:
	get: return _pantalla.magia


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla
	campo = _TCampo.new(pantalla)


var _lanz_nuevo: Dictionary = {}   # el lanzamiento que se esta poniendo (lo empieza portadores, lo usa al_poner)


func _nuevo_lanz(spell: SpellData) -> Dictionary:
	return {"spell": spell, "elem": spell.elemento_imbuido(), "golpeados": [], "ultimo": null, "ultimo_q": null,
		"elem_dano": 0.0, "vivos": 0, "hecho": false, "cuando": Engine.get_process_frames(), "lanza": _mag._lanza() if _mag != null else null}


func portadores(spell: SpellData, elegido: Combatant) -> Array:
	# (13/12) EL DE TODOS ALREDEDOR (Heraldo del Vacío) llega aqui una vez por aliado: es el mismo lanzamiento para todos.
	if not (spell.heraldo and not _lanz_nuevo.is_empty() and _lanz_nuevo["spell"] == spell and int(_lanz_nuevo["cuando"]) == Engine.get_process_frames()):
		_lanz_nuevo = _nuevo_lanz(spell)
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
	# LO VUELVE A TIRAR antes de que se acabe: el final del anterior salta ya (una vez) y el nuevo empieza limpio.
	if q.has_meta(META_FILO):
		var viejo: Dictionary = q.get_meta(META_FILO)["lanz"]
		q.remove_meta(META_FILO)
		if (viejo["spell"] as SpellData).filo_presteza:
			q.quitar_estado(StatusEffects.Id.PRESTEZA)
		_soltar(viejo, true)
	if _lanz_nuevo.is_empty() or _lanz_nuevo["spell"] != spell or bool(_lanz_nuevo["hecho"]):
		_lanz_nuevo = _nuevo_lanz(spell)
	_lanz_nuevo["vivos"] = int(_lanz_nuevo["vivos"]) + 1
	q.set_meta(META_FILO, {"lanz": _lanz_nuevo, "golpes": 0})
	estrenar(_pantalla, spell, q)


# Lo que da su arbol al ponerselo (aqui, o al abrir la pelea si se lo echaron en el mapa: arbol_guardado.enganchar).
static func estrenar(p: Pantalla, spell: SpellData, q: Combatant) -> void:
	_Epicos.al_poner(p, spell, q)
	_Mantos.al_poner(p, spell, q)
	# ESCUDO DE AGUA: un escudo de esta parte de su vida (si ya llevaba uno mayor, ese).
	if spell.filo_escudo > 0.0 and q.runa_escudo_agua < q.max_hp * spell.filo_escudo:
		q.runa_escudo_agua = q.max_hp * spell.filo_escudo
		q.runa_escudo_max = q.runa_escudo_agua
		q.escudo_luz = false
		q.runa_agua_rota = false
		_Mantos.marcar_escudo(q, Elementos.Elemento.AGUA)
		p._log_extra("💧 El agua cubre a %s: escudo de %s." % [q.nombre, p._n(q.runa_escudo_agua)])
	# PIES DE RAYO: Presteza mientras dura (se quita al agotarse).
	if spell.filo_presteza:
		q.apply_status(StatusEffects.Id.PRESTEZA, 99)


# Tras un golpe del portador que ha entrado ('res': el resultado del golpe, con su dmg_imbue).
func tras_golpe(q: Combatant, obj: Combatant, res: Dictionary) -> void:
	if q == null or obj == null or not q.has_meta(META_FILO) or q.imbue_usos <= 0:
		return
	_Heraldo.tras_golpe(_pantalla, q, obj)   # (13/12) Se lo traga, La grieta crece
	var por_q: Dictionary = q.get_meta(META_FILO)
	var st: Dictionary = por_q["lanz"]   # lo del lanzamiento (compartido por sus portadores)
	var spell: SpellData = st["spell"]
	var d_e: float = float(res.get("dmg_imbue", 0.0))
	st["ultimo"] = obj
	st["ultimo_q"] = q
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
	_Epicos.tras_golpe(_pantalla, spell, q, obj, float(res.get("damage", res.get("dmg", 0.0))), d_e, por_q)


# Se le acaban los usos al portador: el FINAL de su arbol y se quita lo suyo (la Presteza de Pies de rayo).
func al_agotarse(q: Combatant) -> void:
	if q == null or not q.has_meta(META_FILO):
		return
	var st: Dictionary = q.get_meta(META_FILO)["lanz"]
	q.remove_meta(META_FILO)
	if (st["spell"] as SpellData).filo_presteza:
		q.quitar_estado(StatusEffects.Id.PRESTEZA)
	_Mantos.quitar(q)
	_soltar(st, false)


# Un portador menos del lanzamiento: si era el ultimo (o 'ya': lo han vuelto a tirar), su FINAL, una sola vez. Sin ningun
# golpe del lanzamiento no hay final (si no, volver a tirarlo seria un final gratis).
func _soltar(st: Dictionary, ya: bool) -> void:
	st["vivos"] = int(st["vivos"]) - 1
	if bool(st["hecho"]) or not (ya or int(st["vivos"]) <= 0):
		return
	st["hecho"] = true
	var spell: SpellData = st["spell"]
	if ((st["golpeados"] as Array).is_empty() and not bool(st.get("golpeo", false))) or spell.filo_final <= 0:
		return
	if spell.filo_final == 6:
		_Mantos.final(_pantalla, spell, st)
		return
	if spell.filo_final >= 4:
		_Epicos.final(_pantalla, spell, st)
		return
	var q: Combatant = st["ultimo_q"]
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
			var hechos: Array = []
			for k in 4:
				if desde == null or _pantalla.turno_mapa == null:
					break
				var sig: Combatant = desde if k == 0 and desde.is_alive() else \
					_pantalla.turno_mapa.hechizos_mapa.siguiente_en_cadena(desde, hechos, 75.0)
				if sig == null:
					break
				_golpe_de(q, sig, d, elem, spell, "la descarga")
				hechos.append(sig)
				desde = sig
		3:   # ULTIMO GOLPE: uno de agua de mas al ultimo
			var u: Combatant = st["ultimo"]
			if u != null and u.is_alive():
				_golpe_de(q, u, d, elem, spell, "el ultimo golpe")


# Un golpe de elemento de mas (ya calculado): daño, dibujo, registro y, si cae, se remata.
func _golpe_de(q: Combatant, e: Combatant, d: float, elem: int, spell: SpellData, que: String) -> void:
	if e == null or not e.is_alive() or d <= 0.0:
		return
	preload("res://scripts/core/combatant/alma.gd").elem(e, elem)   # (14/12) la barra de almas
	e.take_damage(d)
	_pantalla.pasivas_mult._apuntar_dano(e, d, q)
	_pantalla.efectos._fx_golpe(q, e, d, false, false, elem, _pantalla.efectos._estilo_hechizo(spell, elem, false, true), 1.0, true)
	_pantalla._log_extra("%s %s: %s a %s." % [Elementos.icono(elem), que, _pantalla._n(d), _pantalla._etq(e)])
	if not e.is_alive():
		_pantalla.muertes._morir_enemigo(e)
