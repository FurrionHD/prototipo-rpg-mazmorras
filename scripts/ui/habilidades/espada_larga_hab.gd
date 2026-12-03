# ============================================================
# ESPADA LARGA: tras usar, asustar, en linea, la forma del buey y el dominio
# (tema de combat_habilidades.gd: combat.habilidades.espada_larga_hab; llega a el por _hab)
# ============================================================
extends RefCounted

const Mejoras = preload("res://scripts/core/mejoras.gd")
const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _hab:
	get: return _pantalla.habilidades


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# 'soltando' = esta habilidad viene de una CARGA que acaba de llegar a cero (la dispara
# _begin_player_turn). Cuando es true no se vuelve a cobrar ni a validar nada: la energia y el
# cooldown se pagaron al EMPEZAR a cargar, hace dos turnos.
# EL DOMINIO (22/11, memoria rangos-magias-y-habilidades): cada vez que la PAGA (energia y recarga), +1 a su ficha. Lo
# cuenta quien lleva la pelea sobre el personaje de la pelea; en multi vuelve a su dueño con lo vivido (_VUELVE).
# (27/11, espada larga) LO QUE HACEN AL USARLAS los nodos del Voto de guardia (Juramento), la Voz de mando, la Guardia del
# buey y la Guardia rota. Los extras de sus estados ya los puso el bloque de los estados con nombre (sumar_autor).
func _espada_larga_tras_usar(ab: AbilityData, p: Combatant) -> Array:
	var out: Array = []
	var los_tuyos: Array = (_hab._aliados_mapa if _hab._aliados_mapa != null else _pantalla._aliados_vivos()).filter(
		func(a): return a != p and (a as Combatant).is_alive())
	# --- VOTO DE GUARDIA ---
	var jur = p.get_status(StatusEffects.Id.JURAMENTO)
	if ab.efectos.any(func(a): return a != null and int(a.estado) == StatusEffects.Id.JURAMENTO) and jur != null:
		# CERRAR FILAS: por cada uno de los tuyos en el circulo, mas defensa (sobre la del Juramento).
		if ab.juramento_filas > 0.0 and not los_tuyos.is_empty():
			var base_d: float = ab.juramento_def if ab.juramento_def > 0.0 else float(jur.d.get("def_mult", 1.25))
			jur.extras["m_def_mult"] = base_d * (1.0 + ab.juramento_filas * float(los_tuyos.size()))
		var circulo: Array = [p] + los_tuyos
		for al in circulo:
			var c: Combatant = al
			if ab.juramento_a_todos and c != p:   # BALUARTE A TODOS: el Juramento tambien a ellos (con lo de tus nodos)
				c.apply_status(StatusEffects.Id.JURAMENTO, jur.turns)
				var ja = c.get_status(StatusEffects.Id.JURAMENTO)
				if ja != null:
					ja.sumar_autor(p, ab, ab.extras_de_estado(StatusEffects.Id.JURAMENTO))
				out.append("%s recibe Juramento" % c.nombre)
			if ab.juramento_cura > 0.0:   # RESPIRO
				c.heal(ab.juramento_cura * c.max_hp)
			if ab.juramento_limpia > 0:   # LIMPIAR: un estado malo
				for e in c.statuses.duplicate():
					if bool(e.d.get("debuff", false)):
						c.quitar_estado(e.id())
						out.append("%s se sacude %s" % [c.nombre, str(e.d.get("nombre", "?"))])
						break
	# --- VOZ DE MANDO ---
	if ab.efectos.any(func(a): return a != null and int(a.estado) == StatusEffects.Id.VOZ_MANDO):
		var reciben: Array = _pantalla._aliados_vivos().filter(func(a): return (a as Combatant).has_status(StatusEffects.Id.VOZ_MANDO))
		# (va a todo el grupo por su propio camino: lo de los nodos se le pone aqui a cada uno)
		for al in reciben:
			var vi = (al as Combatant).get_status(StatusEffects.Id.VOZ_MANDO)
			if vi != null:
				vi.sumar_autor(p, ab, ab.extras_de_estado(StatusEffects.Id.VOZ_MANDO))
		# LIDERAZGO: por cada compañero que la recibe, tu daño de mas (es TUYO); BANDERA: la mitad a los de cerca de ti.
		if ab.voz_liderazgo > 0.0:
			var otros: int = reciben.filter(func(a): return a != p).size()
			var vp = p.get_status(StatusEffects.Id.VOZ_MANDO)
			if vp != null and otros > 0:
				vp.extras["lider"] = ab.voz_liderazgo * float(otros)
				if ab.voz_bandera:
					for al in reciben:
						if al == p:
							continue
						var cerca: bool = _pantalla.turno_mapa.pies_de(al).distance_to(
							_pantalla.turno_mapa.pies_de(p)) <= BANDERA_RADIO
						var va = (al as Combatant).get_status(StatusEffects.Id.VOZ_MANDO)
						if cerca and va != null:
							va.extras["lider"] = float(vp.extras["lider"]) * 0.5
		for al in reciben:
			var c: Combatant = al
			if ab.voz_limpia:   # ¡ARRIBA!: uno malo al azar
				var malos: Array = c.statuses.filter(func(e): return bool(e.d.get("debuff", false)))
				if not malos.is_empty():
					var e = malos[randi() % malos.size()]
					c.quitar_estado(e.id())
					out.append("%s se sacude %s" % [c.nombre, str(e.d.get("nombre", "?"))])
		# AL MAS LENTO: el compañero con la barra mas atrasada avanza de golpe.
		if ab.voz_al_lento > 0.0:
			var lento: Combatant = null
			for al in reciben:
				if al != p and _pantalla._gauge.has(al) and (lento == null or float(_pantalla._gauge[al]) < float(_pantalla._gauge[lento])):
					lento = al
			if lento != null:
				_pantalla._gauge[lento] = float(_pantalla._gauge[lento]) + _pantalla.UMBRAL * ab.voz_al_lento
				out.append("%s se adelanta en la barra" % lento.nombre)
		# VOZ QUE ASUSTA: Miedo a los de cerca.
		if ab.voz_miedo > 0.0:
			out.append_array(_asustar_cerca(p, ab.voz_miedo))
	# ORDEN RAPIDA: tu siguiente turno llega antes.
	if ab.orden_rapida > 0.0 and _pantalla._gauge.has(p):
		_pantalla._gauge[p] = float(_pantalla._gauge[p]) + _pantalla.UMBRAL * ab.orden_rapida
	# --- GUARDIA DEL BUEY ---
	if ab.pone_buey:
		var bu = p.get_status(StatusEffects.Id.GUARDIA_BUEY)
		if bu != null and ab.buey_usos > 1:   # BUEY DOBLE
			bu.usos = ab.buey_usos
		if ab.buey_mirada > 0.0:   # MIRADA DEL BUEY
			out.append_array(_asustar_cerca(p, ab.buey_mirada))
	# --- TAJO DESARMANTE: PARED (por cada Guardia vencida que deja, bloqueo hasta su turno) ---
	if ab.pared_bloqueo > 0.0:
		var vencidos: int = _hab._tocados_hab.keys().filter(func(c): return is_instance_valid(c) and (c as Combatant).is_alive() \
			and (c as Combatant).has_status(StatusEffects.Id.GUARDIA_VENCIDA)).size()
		if vencidos > 0:
			for _v in vencidos:   # (30/11) una capa por cada Guardia vencida
				p.bloqueo_extra = StatsMath.capa(p.bloqueo_extra, ab.pared_bloqueo)
			out.append("%s levanta el escudo (+%d %% de bloqueo)" % [p.nombre, roundi(ab.pared_bloqueo * vencidos * 100.0)])
	# --- GUARDIA ROTA: GUARDIA SOLIDA y CUBRIR AL DE AL LADO, en la guardia en la que te deja ---
	if ab.guardia_bloqueo_extra > 0.0:
		p.bloqueo_extra = StatsMath.capa(p.bloqueo_extra, ab.guardia_bloqueo_extra)
	# (30/11, escudos) LA CAPA DE SU TAMAÑO en la guardia que deja (Guardia solida, Llegar cubierto...)
	if ab.guardia_capa_tamano > 0.0 and p.capa_escudo_nodo() > 0.0:
		p.bloqueo_extra = StatsMath.capa(p.bloqueo_extra, p.capa_escudo_nodo() * ab.guardia_capa_tamano)
	# (30/11, Golpe de escudo) GUARDIA QUE RECUPERA
	if ab.guardia_recupera > 0.0:
		p.guardia_recupera = ab.guardia_recupera
		p.guardia_recupera_quedan = AbilityData.GUARDIA_RECUPERA_TOPE

	if ab.cubre_al_lado:
		var lado: Combatant = null
		var lado_d: float = CUBRIR_LADO_RADIO
		for al in _pantalla._aliados_vivos():
			if al == p:
				continue
			var d_l: float = _pantalla.turno_mapa.pies_de(al).distance_to(_pantalla.turno_mapa.pies_de(p))
			if d_l <= lado_d:
				lado = al
				lado_d = d_l
		if lado != null:
			_pantalla.objetivos._romper_cobertura(p)
			_pantalla.objetivos._romper_cobertura(lado)
			p.protegiendo_a = lado
			lado.protegido_por = p
			p.proteger_turnos = 1
			out.append("%s cubre a %s" % [p.nombre, lado.nombre])
	# --- ESTOCADA MARCIAL: CARGA CONJUNTA (los tuyos que le lleguen, un basico al objetivo) ---
	if ab.carga_conjunta and _hab._obj_principal_hab != null and _hab._obj_principal_hab.is_alive():
		var obj_c: Combatant = _hab._obj_principal_hab
		_pantalla.muertes._en_seguimiento = true
		for al in _pantalla._aliados_vivos():
			if al == p or not obj_c.is_alive():
				continue
			if not _pantalla.turno_mapa.llega(al, obj_c):
				continue
			var reg_antes: Array = _pantalla.registro.abrir_aparte(al)
			_pantalla.muertes._disparar_un_seguimiento(al, obj_c, 1.0, null, null, p)
			_pantalla.registro.volver_a(reg_antes)
		_pantalla._player = p
		_pantalla.muertes._en_seguimiento = false
		out.append("los suyos cargan con %s" % p.nombre)
	# --- GUARDIA ROTA: ¡AHORA! y SEÑAL DE CARGA, sobre los que quedaron Aturdidos ---
	if ab.aliados_extra_si_estado > 0.0 or ab.energia_aliados_si_aturde > 0.0:
		var aturdidos: Array = _hab._tocados_hab.keys().filter(func(c): return is_instance_valid(c) and (c as Combatant).is_alive() \
			and (c as Combatant).has_status(StatusEffects.Id.ATURDIDO))
		for c in aturdidos:
			if ab.aliados_extra_si_estado > 0.0:
				(c as Combatant).set_meta(&"ahora", [p, ab.aliados_extra_si_estado])
		if ab.energia_aliados_si_aturde > 0.0 and not aturdidos.is_empty():
			for al in _pantalla._aliados_vivos():
				if al != p:
					(al as Combatant).regen_energy(ab.energia_aliados_si_aturde * (al as Combatant).max_energy)
			out.append("los suyos cogen aire")
	return out


const CUBRIR_LADO_RADIO := 80.0   # (27/11) Cubrir al de al lado: "el compañero pegado a ti"
const BANDERA_RADIO := 120.0   # (27/11) Bandera: "que sea mas pequeña el area, tienen que estar cerca de verdad" (el jefe)
const ASUSTA_RADIO := 120.0


# MIEDO a los enemigos de cerca de 'p' (Voz que asusta, Mirada del buey), con su resistencia.
func _asustar_cerca(p: Combatant, prob: float) -> Array:
	var out: Array = []
	for e in _pantalla._vivos():
		var c: Combatant = e
		if _pantalla.turno_mapa.pies_de(c).distance_to(_pantalla.turno_mapa.pies_de(p)) > ASUSTA_RADIO:
			continue
		if not c.es_inmune(StatusEffects.Id.MIEDO) and randf() < StatusEffects.prob_final(prob, p, c, StatusEffects.Id.MIEDO):
			c.apply_status(StatusEffects.Id.MIEDO, 1)
			out.append(("%s se inquieta (%s)" % [c.nombre, c.texto_barra(StatusEffects.Id.MIEDO)]) if c.ultimo_control_cargas
				else "%s se asusta" % c.nombre)
	return out


# (27/11) ATRAVESAR (Media espada): el siguiente enemigo de la linea de la habilidad, por detras de 'obj' (el mas cercano a el,
# dentro del largo de la linea y de su ancho, con el cuerpo). null si no hay.
func _siguiente_en_linea(ab: AbilityData, obj: Combatant) -> Combatant:
	var tm = _pantalla.turno_mapa
	var yo: Vector2 = tm.pies_de(_pantalla._player)
	var dir: Vector2 = (tm.pies_de(obj) - yo).normalized()
	if dir == Vector2.ZERO:
		return null
	var d_obj: float = (tm.pies_de(obj) - yo).dot(dir)
	var mejor: Combatant = null
	var mejor_d: float = INF
	for e in _pantalla._vivos():
		if e == obj or _hab._tocados_hab.has(e):
			continue
		var v: Vector2 = tm.pies_de(e) - yo
		var d: float = v.dot(dir)
		var lado: float = absf(v.cross(dir))
		if d > d_obj and d <= ab.forma_radio + 40.0 and lado <= ab.forma_ancho * 0.5 + 24.0 and d < mejor_d:
			mejor = e
			mejor_d = d
	return mejor


# (27/11, el jefe) LA FORMA DEL BUEY: si 'p' tiene la Guardia del buey puesta, 'ab' sale en su forma (AbilityData.forma_buey,
# aplicada como los cambios de un nodo) y la postura se gasta. null = sale la de siempre (sin postura, sin forma, o es la propia
# postura). Lo de los nodos de la postura (sus extras) se le suma aqui.
static func forma_del_buey(p: Combatant, ab: AbilityData) -> AbilityData:
	if p == null or ab == null or ab.pone_buey or ab.forma_buey.is_empty():
		return null
	var inst = p.get_status(StatusEffects.Id.GUARDIA_BUEY)
	if inst == null:
		return null
	var nodo = preload("res://scripts/items/nodo_mejora.gd").new()
	nodo.id = &"buey"
	nodo.cambios = ab.forma_buey
	var copia: AbilityData = ab.duplicate(false)
	Mejoras._aplicar(copia, nodo)
	if ab.forma_buey_nombre != "":
		copia.nombre = ab.forma_buey_nombre
	copia.set_meta(&"ruta_base", Mejoras.ruta_base(ab))
	copia.set_meta(&"del_buey", true)
	# Lo de los nodos de la postura: PESO DEL BUEY (la forma cuesta menos), PACIENCIA DEL BUEY (mas por golpe encajado).
	var menos: float = float(inst.extra("buey_coste"))
	if menos > 0.0:
		copia.coste_energia = roundf(copia.coste_energia * (1.0 - menos))
		copia.coste_energia_dual = roundf(copia.coste_energia_dual * (1.0 - menos))
	if float(inst.extra("buey_salpica")) > 0.0:
		copia.salpica_frac = maxf(copia.salpica_frac, float(inst.extra("buey_salpica")))
		copia.salpica_radio = maxf(copia.salpica_radio, 30.0)
	var cargas: int = int(inst.extra("buey_cargas"))
	if cargas > 0:
		copia.dano_mult *= 1.0 + float(inst.extra("buey_paciencia")) * float(cargas)
	if inst.gastar_uso():
		p.quitar_estado(StatusEffects.Id.GUARDIA_BUEY)
	return copia


func _sumar_dominio(ab: AbilityData) -> void:
	Mejoras.sumar_dominio(Game.estados_mapa.pj_de_combatant(_pantalla._player), ab)
