extends RefCounted
# ============================================================
#  arbol_guardado.gd -- (12/12, el jefe: "si arreglalo"; "que pase con la cantidad que le quede, no que se renueve")
#  Lo del ARBOL de un Filo / Manto que lleva puesto pasa a la pelea siguiente junto con la imbuicion (que ya pasaba):
#  los golpes que le queden (los de la imbuicion), el Faro, la Hoguera, el Contragolpe, el Aura, la Piel..., el
#  ESCUDO con lo que le quede (no lleno), el RENACE solo si no lo ha gastado y el FINAL solo si no ha saltado.
#    guardar(c, d)       Game.estados_mapa.guardar_imbue_en_ficha: lo apunta en la ficha (pj.imbue["arbol"]).
#    restaurar(c, d)     Game.estados_mapa.restaurar_imbue_de_ficha: lo deja en el combatiente nuevo (sin pantalla).
#    nuevo(spell, d)     (13/12) echado en el MAPA: se apunta sin estrenar.
#    enganchar(p, c)     combat.setup / combat_altas: ya con la pantalla, lo vuelve a poner como estaba.
# ============================================================

const _Mantos = preload("res://scripts/ui/magia/nodos_mantos.gd")
const _Filos = preload("res://scripts/ui/magia/nodos_filos.gd")
const Mejoras = preload("res://scripts/core/mejoras.gd")
const META_PENDIENTE := &"arbol_guardado"

# Los portadores de un MISMO lanzamiento (Manto / Filo para el grupo) vuelven a compartirlo: el final, una vez.
static var _lanz_por_id: Dictionary = {}


static func guardar(c: Combatant, d: Dictionary) -> void:
	if c == null or d.is_empty() or not c.has_meta(_Filos.META_FILO):
		return
	var por_q: Dictionary = c.get_meta(_Filos.META_FILO)
	var st: Dictionary = por_q["lanz"]
	var spell: SpellData = st["spell"]
	# la ficha con sus nodos no se puede cargar por su ruta (es una copia montada): se guarda la base y los nodos
	var base: String = String(spell.get_meta(&"ruta_base", spell.resource_path)) if spell != null else ""
	if base == "" or not ResourceLoader.exists(base):
		return
	if not st.has("id"):
		st["id"] = randi()
	var a: Dictionary = {"spell": base, "nodos": Array(spell.get_meta(&"nodos", [])), "golpes": int(por_q.get("golpes", 0)), "id": int(st["id"]),
		"hecho": bool(st["hecho"]), "golpeo": not (st["golpeados"] as Array).is_empty() or bool(st.get("golpeo", false)),
		"elem_dano": float(st.get("elem_dano", 0.0)), "renace": c.renace, "pacto": c.pacto, "corona": c.heraldo_corona}
	# el escudo de su arbol, con LO QUE LE QUEDA
	if c.has_meta(_Mantos.META_ESCUDO) and c.runa_escudo_agua > 0.0:
		var es: Dictionary = c.get_meta(_Mantos.META_ESCUDO)
		a["escudo"] = c.runa_escudo_agua
		a["escudo_max"] = c.runa_escudo_max
		a["escudo_elem"] = int(es["elem"])
		a["escudo_estado"] = int(es["estado"])
	d["arbol"] = a


# (13/12) RECIEN ECHADO EN EL MAPA (estados_mapa.imbuir_desde_mapa): se apunta su arbol sin estrenar, y al abrir la pelea se pone
# como si lo lanzara alli (escudo lleno, Presteza, Faro...). Los que lo reciben a la vez comparten el lanzamiento.
static var _ultimo_nuevo: Array = [0, "", -1]   # id, magia, fotograma

static func nuevo(spell: SpellData, d: Dictionary) -> void:
	var base: String = String(spell.get_meta(&"ruta_base", spell.resource_path))
	if d.is_empty() or base == "" or not ResourceLoader.exists(base):
		return
	if String(_ultimo_nuevo[1]) != String(spell.resource_path) or int(_ultimo_nuevo[2]) != Engine.get_process_frames():
		_ultimo_nuevo = [randi(), String(spell.resource_path), Engine.get_process_frames()]
	d["arbol"] = {"spell": base, "nodos": Array(spell.get_meta(&"nodos", [])), "golpes": 0, "id": int(_ultimo_nuevo[0]), "hecho": false,
		"golpeo": false, "elem_dano": 0.0, "renace": 0.0, "pacto": 0, "nuevo": true}


static func restaurar(c: Combatant, d: Dictionary) -> void:
	if c != null and d.has("arbol") and c.imbue_usos > 0:
		c.set_meta(META_PENDIENTE, d["arbol"])


static func enganchar(p, c: Combatant) -> void:
	if c == null or not c.has_meta(META_PENDIENTE):
		return
	var a: Dictionary = c.get_meta(META_PENDIENTE)
	c.remove_meta(META_PENDIENTE)
	var spell: SpellData = Mejoras.montar(load(String(a["spell"])), Array(a.get("nodos", []))) as SpellData
	if spell == null or c.imbue_usos <= 0:
		return
	var id: int = int(a["id"])
	var st: Dictionary = _lanz_por_id.get(id, {})
	if st.is_empty() or st["spell"] != spell:
		st = {"spell": spell, "elem": spell.elemento_imbuido(), "golpeados": [], "ultimo": null, "ultimo_q": c,
			"elem_dano": float(a["elem_dano"]), "vivos": 0, "hecho": bool(a["hecho"]), "lanza": null, "id": id,
			"golpeo": bool(a["golpeo"])}
		_lanz_por_id[id] = st
	st["vivos"] = int(st["vivos"]) + 1
	c.set_meta(_Filos.META_FILO, {"lanz": st, "golpes": int(a["golpes"])})
	if bool(a.get("nuevo", false)):   # (13/12) echado en el mapa: estrena aqui lo de su arbol
		_Filos.estrenar(p, spell, c)
		return
	if not _Mantos.es_manto(spell):
		return
	# Lo del Manto, como al ponerlo, pero SIN renovar: ni escudo nuevo ni Renace si ya lo gasto.
	var elem: int = spell.elemento_imbuido()
	c.set_meta(_Mantos.META_MANTO, {"spell": spell, "elem": elem, "estado": spell.imbue_estado})
	c.heraldo_corona = int(a.get("corona", 0))   # (13/12) la corona del Heraldo, como iba
	if spell.manto_hoguera:
		c.set_meta(_Mantos.META_HOGUERA, true)
	if spell.manto_faro > 0.0:
		if not c.has_meta(_Mantos.META_FARO):
			c.set_meta(_Mantos.META_FARO, c.amenaza_gen)
		c.amenaza_gen = float(c.get_meta(_Mantos.META_FARO)) * _Mantos.FARO_AMENAZA
	if spell.manto_acecho > 0.0:   # (12/12) el Acecho sigue (sin volver a dar el Sigilo: eso era al ponerselo)
		if not c.has_meta(preload("res://scripts/ui/magia/nodos_umbrio.gd").META_ACECHO):
			c.set_meta(preload("res://scripts/ui/magia/nodos_umbrio.gd").META_ACECHO, c.amenaza_gen)
		c.amenaza_gen = float(c.get_meta(preload("res://scripts/ui/magia/nodos_umbrio.gd").META_ACECHO)) * spell.manto_acecho
	if int(a.get("pacto", 0)) > 0:   # el Pacto sin usar
		c.pacto = int(a["pacto"])
		c.al_pactar = func(q: Combatant) -> void: preload("res://scripts/ui/magia/nodos_umbrio.gd")._pacto(p, q)
	if float(a["renace"]) > 0.0:
		c.renace = float(a["renace"])
		c.al_renacer = func(q: Combatant) -> void: _Mantos._renacio(p, q)
	if float(a.get("escudo", 0.0)) > 0.0:
		c.runa_escudo_agua = float(a["escudo"])
		c.runa_escudo_max = maxf(float(a["escudo_max"]), c.runa_escudo_agua)
		c.escudo_luz = false
		c.runa_agua_rota = false
		c.set_meta(_Mantos.META_ESCUDO, {"elem": int(a["escudo_elem"]), "estado": int(a["escudo_estado"])})
		_Mantos.marcar_escudo(c, int(a["escudo_elem"]), true)
