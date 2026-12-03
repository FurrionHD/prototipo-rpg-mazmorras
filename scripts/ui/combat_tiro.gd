# ============================================================
#  combat_tiro.gd
#  LO QUE HACEN LOS ARBOLES DEL ARCO Y LA BALLESTA (03/12, cerrados con el jefe; memorias arboles-arco y arboles-ballesta).
#  ARCO: las FLECHAS CLAVADAS, la PRESA, la distancia y que no te toquen. BALLESTA: el DETONADOR, PLANTADO y ABRIR LA CORAZA.
#
#  Lo crea CombatHabilidades (como combat_armas_grandes.gd) y le llama en cada habilidad del jugador:
#    antes        -> con el reparto ya hecho y ANTES de moverse nadie: como estaba cada enemigo (flechas, coraza, a que distancia)
#    pen_extra    -> la defensa que ignora de mas cada golpe
#    mult_golpe   -> el daño de mas de cada golpe
#    al_golpe     -> lo que deja cada golpe que entra (flecha clavada, coraza abierta...)
#    tras_golpes  -> acabados los golpes: detonador, presa, garfios, zona de la lluvia, segunda andanada
#    tras_usar    -> al cerrar la habilidad, pegue o no
#  y la pelea le llama fuera de ellas: fijar_quieto (al elegir accion), detonar (cada golpe de los tuyos), tras_tick (los estados de
#  un enemigo), presa_tras_accion, al_morir, garfios y ya_te_tengo. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const S := StatusEffects.Id

var _pantalla   # CombatPantalla
var _hab        # CombatHabilidades

# Lo de la habilidad EN CURSO (lo pone 'antes').
var _foto: Dictionary = {}        # Combatant -> {flechas, coraza, parado, prepara, pegado, d}
var _n_huella: int = 0
var _ultimo_linea: Combatant = null
var _huida: float = 0.0           # Tomar distancia, guardado por el Salto anterior
var _arrancado: Dictionary = {}   # a quien ya se le han arrancado las flechas en este uso -> cuantas
var _energia_arrancada: float = 0.0
var _una_vez: Dictionary = {}     # "que_id" -> true: lo que pasa una vez por enemigo y uso
var _destino: Vector2 = Vector2.INF   # los pies donde acaba quien la usa, si la habilidad le mueve
var _portadores: Array = []       # a quienes les esta estallando un detonador ahora (no se les da por caidos aqui)


func _init(pantalla, hab) -> void:
	_pantalla = pantalla
	_hab = hab


# ¿Este golpe es de FLECHA? (arco; el virote de la ballesta atraviesa: Combatant.perfora)
static func es_arco(c: Combatant) -> bool:
	return c != null and c.a_distancia and not c.perfora


func _d(a: Combatant, b: Combatant) -> float:
	return maxf(0.0, _pantalla.turno_mapa.hueco_entre(a, b)) if _pantalla.tactico else 0.0


func _primera(que: String, o: Combatant) -> bool:
	var k: String = "%s_%d" % [que, o.get_instance_id()]
	if _una_vez.has(k):
		return false
	_una_vez[k] = true
	return true


# ------------------------------------------------------------------ PLANTADO
# ¿No se ha movido en su turno? En la pelea de fila nadie anda: siempre. Con UN PASO DE MARGEN (Presteza), basta con acabar dentro
# del circulo pequeño.
func esta_quieto(c: Combatant) -> bool:
	return c != null and (not _pantalla.tactico or _pantalla.turno_mapa.quieto(c))


# Al ELEGIR la accion se queda fijado hasta su siguiente turno.
func fijar_quieto(c: Combatant) -> void:
	if c == null or _pantalla._espejo or c.quieto_turno >= 0:
		return
	var q: bool = esta_quieto(c)
	c.quieto_turno = 1 if q else 0
	c.quieto_ahora = q
	# CADA VEZ MAS FIRME: otro turno plantado con la Presteza puesta (el turno en que la usa no cuenta: aun no la lleva).
	c.firme_turnos = mini(c.firme_turnos + 1, AbilityData.FIRME_TOPE) if q and float(c.nido("nido_firme")) > 0.0 else 0


# Empieza un turno SUYO de verdad.
func empieza_turno(c: Combatant) -> void:
	if c == null:
		return
	c.quieto_turno = -1
	c.quieto_ahora = true
	c.afianzado = false


# ------------------------------------------------------------------ ANTES DE LOS GOLPES
func antes(ab: AbilityData, p: Combatant, reparto: Array) -> Array:
	var out: Array = []
	_foto.clear()
	_arrancado.clear()
	_una_vez.clear()
	_energia_arrancada = 0.0
	_ultimo_linea = null
	_destino = Vector2.INF
	for e in _pantalla._vivos():
		_foto[e] = {"flechas": e.stacks_de(S.FLECHAS_CLAVADAS), "coraza": e.stacks_de(S.CORAZA_ABIERTA),
			"parado": e.has_status(S.ENRAIZADO) or e.has_status(S.LENTO), "prepara": e.charging != null or _pantalla._casteos.has(e),
			"d": _d(p, e), "pegado": _pantalla.tactico and _d(p, e) <= AbilityData.PEGADOS_RADIO}
	_n_huella = reparto.size() if _pantalla.tactico else (_pantalla._vivos().size() if ab.es_area() else 1)
	# EL ULTIMO PAGA: el mas lejano de los que atraviesa (dos o mas).
	if ab.extra_ultimo > 0.0 and reparto.size() >= 2:
		for o in reparto:
			if _ultimo_linea == null or float(_foto[o["c"]]["d"]) > float(_foto[_ultimo_linea]["d"]):
				_ultimo_linea = o["c"]
	# TOMAR DISTANCIA: lo que guardo el Salto, para esta.
	_huida = 0.0
	if ab.dano_mult > 0.0 and p.extra_huida > 0.0:
		_huida = p.extra_huida
		p.extra_huida = 0.0
	# SACUDIRSE: antes de echar a correr.
	if ab.quita_lentos:
		for id in [S.LENTO, S.ENRAIZADO]:
			if p.has_status(id):
				p.quitar_estado(id)
				out.append("%s se sacude %s" % [p.nombre, str(StatusEffects.def(id).get("nombre", "?"))])
	if _pantalla.tactico and ab.paso:
		_destino = Vector2(_pantalla.turno_mapa.plan_paso(ab, p)["hasta"]) + Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
	# PATADA DE SALIDA: al que tengas pegado (el mas cercano), antes de saltar.
	if ab.patada > 0.0 and _pantalla.tactico:
		var cerca: Combatant = null
		for e in _foto:
			if bool(_foto[e]["pegado"]) and (cerca == null or float(_foto[e]["d"]) < float(_foto[cerca]["d"])):
				cerca = e
		if cerca != null:
			_empujar(cerca, p, ab.patada)
			out.append("%s aparta a %s de una patada" % [p.nombre, _pantalla._etq(cerca)])
			var dsp: String = _pantalla.desplazado(cerca, -ab.patada, p)
			if dsp != "":
				out.append(dsp.trim_suffix("."))
	return out


# EMPUJA a 'c' lejos de 'de' tantos px. El sitio se decide ya (si 'de' se mueve o cae despues, no cambia).
func _empujar(c: Combatant, de: Combatant, px: float, con_golpe_de: Combatant = null) -> void:
	var v: Vector2 = _pantalla.turno_mapa.pies_de(c) - _pantalla.turno_mapa.pies_de(de)
	v = v.normalized() if v.length() > 0.5 else Vector2.RIGHT
	_pantalla.turno_mapa.pedir_tiron(c, de, -px, con_golpe_de, v * px)


# ------------------------------------------------------------------ CADA GOLPE
func pen_extra(ab: AbilityData, o: Combatant) -> float:
	return ab.pen_por_clavada * float(_foto.get(o, {}).get("flechas", 0))   # HUECO EN LA CORAZA


func mult_golpe(ab: AbilityData, p: Combatant, o: Combatant) -> float:
	var m: float = 1.0 + _huida
	if ab.carga_pulso > 0.0 and p.carga_golpes == 0:   # PULSO QUIETO
		m *= 1.0 + ab.carga_pulso
	if ab.extra_si_quieto > 0.0 and p.quieto_turno == 1:   # PLANTADO
		m *= 1.0 + ab.extra_si_quieto
	if ab.extra_si_uno > 0.0 and _n_huella == 1:   # TODO PARA UNO
		m *= 1.0 + ab.extra_si_uno
	var f: Dictionary = _foto.get(o, {})
	if f.is_empty():
		return m
	var flechas: float = float(f["flechas"])
	var d: float = float(f["d"])
	if ab.forma_radio > 0.0:
		var lejos: float = clampf(d / ab.forma_radio, 0.0, 1.0) if _pantalla.tactico else 0.5   # (en la fila no hay metros: la media)
		if ab.extra_lejos > 0.0:   # CUANTO MAS LEJOS, PEOR
			m *= 1.0 + ab.extra_lejos * lejos
		if ab.extra_cerca > 0.0:   # A BOCAJARRO
			m *= 1.0 + ab.extra_cerca * (1.0 - lejos)
		if ab.extra_mitad > 0.0 and lejos <= 0.5:   # DE CERCA, PEOR
			m *= 1.0 + ab.extra_mitad
	if ab.extra_por_clavada > 0.0:   # ERIZO
		m *= 1.0 + ab.extra_por_clavada * flechas
	if ab.arranca_extra > 0.0:   # ARRANCAR DE CUAJO
		m *= 1.0 + ab.arranca_extra * flechas
	if ab.extra_si_parado > 0.0 and bool(f["parado"]):   # AL QUE NO SE MUEVE
		m *= 1.0 + ab.extra_si_parado
	if ab.extra_si_pegado > 0.0 and bool(f["pegado"]):   # AL QUE TE PERSIGUE
		m *= 1.0 + ab.extra_si_pegado
	if ab.extra_ultimo > 0.0 and o == _ultimo_linea:   # EL ULTIMO PAGA
		m *= 1.0 + ab.extra_ultimo
	if ab.extra_por_coraza > 0.0:   # POR EL MISMO AGUJERO
		m *= 1.0 + ab.extra_por_coraza * float(f["coraza"])
	if ab.revienta_coraza > 0.0:   # REVENTAR LA CORAZA
		m *= 1.0 + ab.revienta_coraza * float(f["coraza"])
	if ab.extra_si_prepara > 0.0 and bool(f["prepara"]):   # CONTRA EL QUE PREPARA
		m *= 1.0 + ab.extra_si_prepara
	return m


# CADA FLECHA DE ARCO QUE ENTRA se queda clavada (habilidades, basico, seguimientos y la lluvia que sigue).
func clavar(p: Combatant, o: Combatant) -> void:
	if es_arco(p) and o != null and o.is_alive() and not o.es_inmune(S.FLECHAS_CLAVADAS):
		o.apply_status(S.FLECHAS_CLAVADAS)


func al_golpe(ab: AbilityData, p: Combatant, o: Combatant) -> Array:
	var out: Array = []
	# ARRANCARLAS (Vuelven al carcaj, Arrancar de cuajo): las que llevara, todas; la de este golpe se queda.
	if (ab.arranca_energia > 0.0 or ab.arranca_extra > 0.0) and not _arrancado.has(o):
		var n: int = int(_foto.get(o, {}).get("flechas", 0))
		_arrancado[o] = n
		if n > 0:
			o.quitar_estado(S.FLECHAS_CLAVADAS)
			out.append("le arranca %d flecha%s a %s" % [n, "" if n == 1 else "s", _pantalla._etq(o)])
			var en: float = minf(ab.arranca_energia * float(n), AbilityData.ARRANCA_ENERGIA_TOPE - _energia_arrancada)
			if en > 0.0:
				_energia_arrancada += en
				p.regen_energy(en * p.max_energy)
				out.append("%s recupera %d de energía" % [p.nombre, roundi(en * p.max_energy)])
	if not o.is_alive():
		return out
	clavar(p, o)
	if ab.revienta_coraza > 0.0 and o.has_status(S.CORAZA_ABIERTA) and _primera("revienta", o):
		o.quitar_estado(S.CORAZA_ABIERTA)
		out.append("revienta la coraza de %s" % _pantalla._etq(o))
	if ab.abre_coraza > 0 and _primera("abre", o):
		out.append(_abrir_coraza(o, ab.abre_coraza))
	if ab.mareo_quieto > 0 and p.quieto_turno == 1 and _primera("plomo", o):   # CABEZA DE PLOMO
		out.append(_hab._marear(o, ab.mareo_quieto))
	return out.filter(func(x): return String(x) != "")


func _abrir_coraza(o: Combatant, n: int) -> String:
	if not o.is_alive() or o.es_inmune(S.CORAZA_ABIERTA):
		return ""
	o.apply_status(S.CORAZA_ABIERTA, -1, -1.0, n)
	return "·Coraza abierta"


# ------------------------------------------------------------------ ACABADOS LOS GOLPES
# Pone un estado con nombre propio con lo de los nodos de 'ab' dentro. Devuelve su instancia (o null).
func _poner(ab: AbilityData, p: Combatant, o: Combatant, id: int):
	if not o.is_alive() or o.es_inmune(id):
		return null
	o.apply_status(id)
	var inst = o.get_status(id)
	if inst != null:
		inst.sumar_autor(p, ab, ab.extras_de_estado(id))
	return inst


func tras_golpes(ab: AbilityData, p: Combatant, reparto: Array, entraron: Array, en_mapa: bool, log: Array) -> void:
	for o in entraron:
		var c: Combatant = o
		if not c.is_alive():
			continue
		if ab.deto_dano > 0.0 and _poner(ab, p, c, S.DETONADOR) != null:
			log.append("·Detonador")
		if ab.clav_garfio > 0.0 and c.has_status(S.SANGRADO) and _poner(ab, p, c, S.GARFIOS) != null:
			log.append("·Garfios")
		if ab.vista_critico > 0.0 and _poner(ab, p, c, S.A_LA_VISTA) != null:
			log.append("·A la vista")
		if ab.presa_flechas > 0 and not c.es_inmune(S.PRESA):
			for e in _pantalla._vivos():   # una sola presa por arquero
				var vieja = e.get_status(S.PRESA)
				if e != c and vieja != null and vieja.autor == p:
					e.quitar_estado(S.PRESA)
			var inst = _poner(ab, p, c, S.PRESA)
			if inst != null:
				inst.usos = ab.presa_flechas
				log.append("·Presa")
	# SEGUNDA ANDANADA: sin moverte, otra pasada a los mismos.
	if ab.repite_quieto > 0.0 and p.quieto_turno == 1:
		var total: float = 0.0
		var n: int = 0
		for o in reparto:
			var e: Combatant = o["c"]
			if not e.is_alive():
				continue
			var r: Dictionary = _hab._resolver_golpe_hab(ab, e, 0, 1, ab.repite_quieto * float(o["escala"]), " (segunda andanada)", 1.0)
			print("        " + String(r.linea))
			total += float(r.dmg)
			n += 1
			if not e.is_alive():
				_pantalla._caidos_de_rebote.append(e)
		if n > 0:
			log.append("la segunda andanada alcanza a %d (%s)" % [n, _pantalla._n(total)])
	# SIGUE LLOVIENDO / SUELO DE FLECHAS: una sola zona para las dos.
	var t_zona: int = maxi(ab.lluvia_turnos, ab.zona_frena_turnos)
	if en_mapa and t_zona > 0:
		_pantalla.turno_mapa.poner_zona_grande(p, ab, _pantalla.turno_mapa.forma_de(ab, p, _pantalla.turno_mapa.apunte), "lluvia", t_zona)
		log.append("el suelo queda sembrado de flechas")


# ------------------------------------------------------------------ AL CERRAR LA HABILIDAD
func tras_usar(ab: AbilityData, p: Combatant) -> Array:
	var out: Array = []
	if ab.afianza:
		p.afianzado = true
		out.append("%s se afianza" % p.nombre)
	if p.quieto_turno == 1:
		if ab.energia_quieto > 0.0:
			p.regen_energy(ab.energia_quieto * p.max_energy)
			out.append("%s aprovecha el parón (+%d de energía)" % [p.nombre, roundi(ab.energia_quieto * p.max_energy)])
		if ab.nido_turnos > 0:
			var pr = p.get_status(S.PRESTEZA)
			if pr != null:
				pr.turns += ab.nido_turnos
	if ab.presteza_aliados > 0:
		for al in _pantalla._aliados_vivos():
			if al == p or (_pantalla.tactico and _pantalla.turno_mapa.pies_de(al).distance_to(_pantalla.turno_mapa.pies_de(p)) \
					> AbilityData.ALIADOS_CERCA):
				continue
			al.apply_status(S.PRESTEZA, ab.presteza_aliados)
			out.append("%s recibe Presteza" % al.nombre)
	# TOMAR DISTANCIA: segun lo lejos que quedes del mas cercano.
	if ab.extra_por_huida > 0.0:
		var lejos: float = AbilityData.HUIDA_LEJOS
		if _pantalla.tactico:
			var pies: Vector2 = _destino if _destino != Vector2.INF else _pantalla.turno_mapa.pies_de(p)
			for e in _pantalla._vivos():
				var r: Rect2 = _pantalla.turno_mapa.bulto_de(e)
				lejos = minf(lejos, pies.distance_to(pies.clamp(r.position, r.end)))
		p.extra_huida = ab.extra_por_huida * clampf(lejos / AbilityData.HUIDA_LEJOS, 0.0, 1.0)
		if p.extra_huida >= 0.005:
			out.append("%s toma distancia (+%d %% a su siguiente habilidad)" % [p.nombre, roundi(p.extra_huida * 100.0)])
	# TODOS LO VEN: la flecha ya ha salido.
	if ab.senala > 0.0:
		for e in _pantalla._vivos():
			var sn = e.get_status(S.SENALADO)
			if sn != null and sn.autor == p:
				e.quitar_estado(S.SENALADO)
	return out


# TODOS LO VEN (Disparo cargado): al empezar a cargar, el primero de su linea.
func senalar(ab: AbilityData, p: Combatant) -> String:
	if ab.senala <= 0.0:
		return ""
	var a_quien: Combatant = _pantalla._objetivo()
	if _pantalla.tactico:
		a_quien = null
		for o in _pantalla.turno_mapa.reparto_de_carga(p):
			if a_quien == null or _d(p, o["c"]) < _d(p, a_quien):
				a_quien = o["c"]
	if a_quien == null or _poner(ab, p, a_quien, S.SENALADO) == null:
		return ""
	return "%s queda Señalado." % _pantalla._etq(a_quien)


# Lo que multiplica el golpe de 'atacante' a 'defensor' (CombatPantalla._mult_pasivas).
func mult_pasivo(atacante: Combatant, defensor: Combatant) -> float:
	var m: float = atacante.mult_firme()   # CADA VEZ MAS FIRME
	var sn = defensor.get_status(S.SENALADO)
	if sn != null:   # TODOS LO VEN: los compañeros, mientras el que apunta siga cargando
		var mejor: float = 0.0
		for a in sn.autores:
			var au: Combatant = a["c"]
			if au != null and au != atacante and au.is_alive() and au.charging != null:
				mejor = maxf(mejor, float((a["ex"] as Dictionary).get("senal", 0.0)))
		m *= 1.0 + mejor
	if atacante.a_distancia:   # LO DEJA TIESO
		var en = defensor.get_status(S.ENRAIZADO)
		if en != null:
			m *= 1.0 + float(en.de_autor(atacante, "clav_tieso"))
	return m


# ------------------------------------------------------------------ EL DETONADOR
# Un golpe de los tuyos le ha hecho daño a 'o' (CombatPantalla._apuntar_dano): si lleva un detonador, estalla.
func detonar(o: Combatant) -> void:
	if o == null or _pantalla._espejo or not _pantalla._enemies.has(o):
		return
	var inst = o.get_status(S.DETONADOR)
	if inst == null:
		return
	o.quitar_estado(S.DETONADOR)
	o.detonador_acabado = null
	_estallar(o, inst)


func _estallar(o: Combatant, inst) -> void:
	for a in inst.autores.duplicate():
		var autor: Combatant = a["c"]
		if autor != null and is_instance_valid(autor):
			_explosion(o, autor, a["ex"], 1.0, true)


func _explosion(o: Combatant, autor: Combatant, ex: Dictionary, fuerza: float, puede_seguir: bool) -> void:
	var pct: float = float(ex.get("deto_dano", 0.0)) * fuerza
	if pct <= 0.0:
		return
	var tm = _pantalla.turno_mapa
	var radio: float = float(ex.get("deto_radio", 40.0))
	var alcanza: Array = [o] if o.is_alive() else []
	var tuyos: Array = []
	if _pantalla.tactico and tm.cuerpo_de(o) != null:
		alcanza.append_array(tm.vecinos_de(o, radio))
		var zona: Rect2 = tm.bulto_de(o).grow(radio)
		tuyos = _pantalla._aliados_vivos().filter(func(al): return zona.intersects(tm.bulto_de(al)))
	_portadores.append(o)
	_pantalla.efectos._fx_golpe(autor, o, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.PASIVA_DESTELLO, 1.3, true)
	var caidos: Array = []
	var total: float = 0.0
	for c in alcanza:
		var e: Combatant = c
		if not e.is_alive():
			continue
		var d: float = StatsMath.damage(autor.atk() * pct, e.def_value())
		e.take_damage(d)
		total += d
		_pantalla._apuntar_dano(e, d, autor)
		_pantalla.efectos._fx_golpe(autor, e, d, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.PASIVA_DESTELLO, 0.6, true)
		if not e.is_alive():
			caidos.append(e)
			continue
		if bool(ex.get("deto_coraza", false)):   # METRALLA
			_abrir_coraza(e, 1)
	_pantalla._log_extra("🧨 el virote clavado en %s estalla: %s de daño a %d" % [_pantalla._etq(o), _pantalla._n(total), alcanza.size()])
	# APARTA a todos los de alrededor; a los tuyos, sin daño y sin retrasarlos.
	var px: float = float(ex.get("deto_empuje", 40.0))
	if px > 0.0 and _pantalla.tactico:
		for e in alcanza:
			if e != o and (e as Combatant).is_alive():
				_empujar(e, o, px, o)
				var dsp: String = _pantalla.desplazado(e, -px, autor)
				if dsp != "":
					_pantalla._log_extra(dsp)
		for al in tuyos:
			_empujar(al, o, px, o)
	# EN CADENA: los que derriba, tambien (una vez).
	if puede_seguir and float(ex.get("deto_cadena", 0.0)) > 0.0:
		for e in caidos:
			_explosion(e, autor, ex, fuerza * float(ex["deto_cadena"]), false)
	_portadores.erase(o)
	# (al que lo llevaba lo remata quien le dio el golpe, o el tick de sus estados)
	for e in caidos:
		if e != o and not _portadores.has(e):
			_dar_por_caido(e)


# El que cae sin ser de los golpeados: en tu accion se remata al final con los demas; si no, ya.
func _dar_por_caido(e: Combatant) -> void:
	if _pantalla._state == _pantalla.State.WAITING_PLAYER:
		if not _pantalla._caidos_de_rebote.has(e):
			_pantalla._caidos_de_rebote.append(e)
	elif _pantalla._gauge.has(e):
		_pantalla._morir_enemigo(e)


# Tras el tick de los estados de un enemigo (CombatEnemigos): el detonador que se le ha acabado, De un tiron y los garfios sueltos.
# Si cae, lo remata quien llama.
func tras_tick(e: Combatant) -> void:
	var inst = e.detonador_acabado
	e.detonador_acabado = null
	if inst != null and e.is_alive():
		_estallar(e, inst)
	if e.tiron_sangrado:
		e.tiron_sangrado = false
		var d: float = e.detonar_estado(S.SANGRADO)
		if d > 0.0:
			_pantalla._log_extra("El virote sale de un tirón: %s pierde %s de vida." % [_pantalla._etq(e), _pantalla._n(d)])
	if e.has_status(S.GARFIOS) and not e.has_status(S.SANGRADO):
		e.quitar_estado(S.GARFIOS)


# MOVERSE VA A DOLER: se ha movido (o lo han movido). Una vez por turno suyo. Devuelve true si ha caido.
func garfios(e: Combatant) -> bool:
	if e == null or _pantalla._espejo or not e.is_alive():
		return false
	var g = e.get_status(S.GARFIOS)
	if g == null or not e.has_status(S.SANGRADO) or int(e.get_meta(&"garfio_turno", -1)) == e.turnos_propios:
		return false
	e.set_meta(&"garfio_turno", e.turnos_propios)
	for a in g.autores.duplicate():
		var autor: Combatant = a["c"]
		var pct: float = float((a["ex"] as Dictionary).get("garfio", 0.0))
		if autor == null or pct <= 0.0 or not e.is_alive():
			continue
		var d: float = StatsMath.damage(autor.atk() * pct, e.def_value())
		e.take_damage(d)
		_pantalla._log_extra("🪝 los garfios le pasan factura a %s por moverse: %s de daño" % [_pantalla._etq(e), _pantalla._n(d)])
		_pantalla.efectos._fx_golpe(autor, e, d, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.PASIVA_DESTELLO, 0.6, true)
		_pantalla._apuntar_dano(e, d, autor)
	return not e.is_alive()


# ------------------------------------------------------------------ LA PRESA
# Acabada la accion de 'quien': a la presa de OTRO que haya golpeado, quien la marco le suelta otra flecha. Una por accion.
func presa_tras_accion(quien: Combatant, golpeados: Array) -> void:
	if quien == null or _pantalla._espejo or _pantalla._en_seguimiento or not _pantalla._aliados.has(quien):
		return
	for g in golpeados:
		var o: Combatant = g
		var inst = o.get_status(S.PRESA) if o != null and o.is_alive() else null
		if inst == null:
			continue
		for a in inst.autores:
			var au: Combatant = a["c"]
			if au == null or au == quien or not au.is_alive() or not au.puede_atacar() or not es_arco(au) \
					or (_pantalla.tactico and not _pantalla.turno_mapa.llega(au, o)):
				continue
			var ex: Dictionary = a["ex"]
			_suelta(au, o, float(ex.get("presa_pct", 0.0)), quien, "suelta otra flecha")
			if float(ex.get("presa_barra", 0.0)) > 0.0 and o.is_alive() and _pantalla._gauge.has(o) and not o.plantado_por_muro() \
					and not o.carne_plantado():
				_pantalla._gauge[o] = float(_pantalla._gauge[o]) - _pantalla.UMBRAL * float(ex["presa_barra"])
			if inst.gastar_uso():
				o.quitar_estado(S.PRESA)
			return


# 'al' dispara su basico fuera de turno a 'pct', con su fila en el registro.
func _suelta(al: Combatant, o: Combatant, pct: float, quien: Combatant, verbo: String) -> void:
	_pantalla._en_seguimiento = true
	var antes_r: Array = _pantalla.registro.abrir_aparte(al)
	_pantalla._disparar_un_seguimiento(al, o, pct, null, null, quien, verbo)
	_pantalla.registro.volver_a(antes_r)
	_pantalla._en_seguimiento = false
	_pantalla._update_hp()


# QUE NO SE ENFRIE (la presa cae): la marca pasa al mas cercano con las flechas que quedaban.
func al_morir(e: Combatant) -> void:
	var inst = e.get_status(S.PRESA)
	if inst == null or _pantalla._espejo or not bool(inst.extra("presa_salta", false)) or inst.usos <= 0:
		return
	var sig: Combatant = null
	var mejor: float = INF
	for o in _pantalla._vivos():
		var d: float = _pantalla.turno_mapa.pies_de(o).distance_to(_pantalla.turno_mapa.pies_de(e)) if _pantalla.tactico else 0.0
		if o != e and not o.es_inmune(S.PRESA) and d < mejor:
			mejor = d
			sig = o
	if sig == null:
		return
	sig.apply_status(S.PRESA, maxi(1, inst.turns))
	var nueva = sig.get_status(S.PRESA)
	if nueva != null:
		nueva.usos = inst.usos
		for a in inst.autores:
			nueva.sumar_autor(a["c"], a["ab"], a["ex"])
		_pantalla._log_extra("La caza sigue: ahora la presa es %s." % _pantalla._etq(sig))


# ------------------------------------------------------------------ YA TE TENGO
# 'e' acaba de andar en su turno: si se ha pegado a uno de los tuyos con el nido montado, virote y lo aparta. Una vez por Presteza.
# Devuelve true si ha disparado (hay que esperar a que se vea).
func ya_te_tengo(e: Combatant) -> bool:
	if e == null or _pantalla._espejo or not e.is_alive():
		return false
	for al in _pantalla._aliados_vivos():
		var pct: float = float(al.nido("nido_tengo"))
		if pct <= 0.0 or not al.a_distancia or not al.puede_atacar() or _d(al, e) > AbilityData.PEGADOS_RADIO:
			continue
		al.get_status(S.PRESTEZA).extras["nido_tengo"] = 0.0
		_suelta(al, e, pct, _pantalla._player, "lo estaba esperando y dispara")
		if e.is_alive():
			_empujar(e, al, AbilityData.TENGO_EMPUJE, e)
			var dsp: String = _pantalla.desplazado(e, -AbilityData.TENGO_EMPUJE, al)
			if dsp != "":
				_pantalla._log_extra(dsp)
		return true
	return false
