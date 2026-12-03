# ============================================================
# LOS QUE AGARRAN: la carga que persigue, el enrosque y la sanguijuela pegada
# (tema de combat_tactico.gd: combat.turno_mapa.agarres; llega a el por _tm)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const CombatReacciones = preload("res://scripts/ui/combat_reacciones.gd")
const Mod = preload("res://scripts/ui/combat_tactico.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


func _presa_ensarte(e: Combatant, ab: AbilityData) -> Combatant:
	var candidatos: Array = _pantalla._aliados_vivos().duplicate()
	if candidatos.is_empty():
		return null
	if candidatos.size() > 1:
		var tanque: Combatant = null
		var peso_max: float = -INF
		for c in candidatos:
			var p: float = _pantalla.objetivos._peso_aggro(c, e)
			if p > peso_max + 0.0001:
				peso_max = p
				tanque = c
		candidatos.erase(tanque)
	# Mejor uno al que llegue desde aqui; si no llega a ninguno, cualquiera (cargando no se anda, pero la presa
	# puede acercarse sola).
	var a_tiro: Array = candidatos.filter(func(c): return _tm.hueco_entre(e, c) <= ab.forma_radio)
	if not a_tiro.is_empty():
		candidatos = a_tiro
	return candidatos[randi() % candidatos.size()]


func _forma_marca(presa: Combatant) -> RefCounted:
	return CombatFormas.circulo(_tm.pies_de(presa), maxf(_tm.radio_pisa(presa), 10.0) + 4.0)


func _marcar_presa(e: Combatant, presa: Combatant) -> void:
	var f = _forma_marca(presa)
	var arena: ArenaCombate = _tm._arena()
	if arena != null:
		arena.poner_huella(e, f, 0.0, Mod._THuellasRed.COLOR_ENEMIGO, "enemigos")
	_tm.huellas_red._anotar_huella_red(e, Mod._THuellasRed.CLASE_CARGA, f, 0.0)
	var d: Array = _tm.caidos._cargas.get(e, [])
	if d.size() >= 2:
		d[1] = _tm.pies_de(presa)


# Cada fotograma en quien lleva la pelea: la marca sigue a su presa; si cae, se busca otra.
func _tick_presas_carga() -> void:
	if _pantalla._espejo:
		return
	for e in _tm.charcos._presas_carga.keys():
		var presa: Combatant = _tm.charcos._presas_carga[e]
		var d: Array = _tm.caidos._cargas.get(e, [])
		if not (e as Combatant).is_alive() or d.is_empty():
			continue
		if not presa.is_alive():
			presa = _presa_ensarte(e, d[0])
			if presa == null:
				continue
			_tm.charcos._presas_carga[e] = presa
		elif d.size() >= 2 and (d[1] as Vector2).distance_squared_to(_tm.pies_de(presa)) < 1.0:
			continue
		_marcar_presa(e, presa)
		# Y SE GIRA CON ELLA: clavada, pero sin quitarle el ojo de encima (30/09).
		_tm.ataque_enemigo._encarar(e, _tm.pies_de(presa))


# ------------------------------------------------------------
#  EL ENROSQUE (29/09, el ciempies; decisiones del usuario)
# ------------------------------------------------------------
# Si el Enrosque entra, el ciempies se queda enroscado en su presa y los dos llevan el estado Enroscado: clavados
# en el sitio (radio_de, pedir_desliz). Mientras dure:
#   - el ciempies no ataca a nadie mas ni se suelta solo: cada turno suyo le aprieta (el daño de un basico que no
#     se esquiva, CombatEnemigos._enemy_apretar);
#   - la presa solo puede pasar, y al pasar tiene PROB_SOLTARSE de soltarse (forcejear);
#   - lo sueltan los DEMAS: aturdiendole o haciendole SUELTA_POR_DANO de su vida maxima desde que enrosco.
# Todo en quien lleva la pelea; el estado viaja a los espejos como puerta (Combatant.PUERTA_ENROSCADO).
const PROB_SOLTARSE := 0.3
const SUELTA_POR_DANO := 0.35
var _enroscados: Dictionary = {}   # Combatant (el que enrosca) -> {"presas": [{"c", "cabeza"}], "hp": vida al enroscar, "turnos"}

# (05/11, los mutantes) Cada presa va con UNA cabeza: 0 la A, 1 la B. El ciempies normal y el Bicefalo tienen una sola
# presa (con la A); el Nudo carmesi, si hay otro pegado a la primera (enrosque_pegados_radio), tambien con la B.
func empezar_enrosque(e: Combatant, presa: Combatant) -> bool:
	if _pantalla._espejo or e == null or presa == null or not e.is_alive() or not presa.is_alive() \
			or _enroscados.has(e) or presa.enroscado():
		return false
	_enroscados[e] = {"presas": [{"c": presa, "cabeza": 0}], "hp": e.current_hp, "turnos": 0}
	e.apply_status(StatusEffects.Id.ENROSCADO)
	presa.apply_status(StatusEffects.Id.ENROSCADO)
	if e.enrosque_pegados_radio > 0.0:
		var otro: Combatant = _pegado_a(presa, e.enrosque_pegados_radio)
		if otro != null:
			_enroscados[e]["presas"].append({"c": otro, "cabeza": 1})
			otro.apply_status(StatusEffects.Id.ENROSCADO)
	return true


# El de los tuyos mas cercano a 'presa', a 'radio' px como mucho y sin enroscar.
func _pegado_a(presa: Combatant, radio: float) -> Combatant:
	var mejor: Combatant = null
	var mejor_d: float = radio * radio
	for c in _pantalla._aliados:
		if c == presa or not (c as Combatant).is_alive() or (c as Combatant).enroscado() or _tm.cuerpo_de(c) == null:
			continue
		var d: float = _tm.pos_de(c).distance_squared_to(_tm.pos_de(presa))
		if d <= mejor_d:
			mejor_d = d
			mejor = c
	return mejor


# A quien tiene enroscado 'e' (null = a nadie). Con dos, la primera.
func enrosque_de(e: Combatant) -> Combatant:
	var d = _enroscados.get(e)
	return d["presas"][0]["c"] if d != null and not (d["presas"] as Array).is_empty() else null


# Todas sus presas.
func presas_de(e: Combatant) -> Array:
	var d = _enroscados.get(e)
	return [] if d == null else (d["presas"] as Array).map(func(p): return p["c"])


# APRIETA MAS (el Nudo carmesi): un turno mas apretando.
func contar_apreton(e: Combatant) -> void:
	var d = _enroscados.get(e)
	if d != null:
		d["turnos"] = int(d["turnos"]) + 1


func mult_apreton(e: Combatant) -> float:
	var d = _enroscados.get(e)
	if d == null or e.aprieta_por_turno <= 0.0:
		return 1.0
	return 1.0 + minf(e.aprieta_por_turno * maxi(int(d["turnos"]) - 1, 0), e.aprieta_max)


# A QUIEN LLEGA LA CABEZA LIBRE: el mas cercano de los tuyos que no sea su presa (desde su presa: de ahi sale lo libre).
func a_tiro_de_la_libre(e: Combatant) -> Combatant:
	var presa: Combatant = enrosque_de(e)
	if presa == null:
		return null
	var mejor: Combatant = null
	var mejor_d: float = e.cabeza_libre_radio * e.cabeza_libre_radio
	for c in _pantalla._aliados:
		if c == presa or not (c as Combatant).is_alive() or _tm.cuerpo_de(c) == null:
			continue
		var d: float = _tm.pos_de(c).distance_squared_to(_tm.pos_de(presa))
		if d <= mejor_d:
			mejor_d = d
			mejor = c
	return mejor


# Lo suelta: 'solo' = solo a esa presa (el Nudo con dos); si no le queda ninguna, tambien pierde el estado el.
func soltar_enrosque(e: Combatant, motivo: String, solo: Combatant = null) -> void:
	var d = _enroscados.get(e)
	if d == null:
		return
	var quedan: Array = []
	for p in d["presas"]:
		if solo != null and p["c"] != solo:
			quedan.append(p)
		else:
			(p["c"] as Combatant).quitar_estado(StatusEffects.Id.ENROSCADO)
	d["presas"] = quedan
	if quedan.is_empty():
		_enroscados.erase(e)
		e.quitar_estado(StatusEffects.Id.ENROSCADO)
	if motivo != "":
		_pantalla._set_log(motivo)
	_pantalla._update_hp()


# LA PRESA PASA: forcejea, y con PROB_SOLTARSE se suelta. Devuelve la linea del log.
func forcejear(c: Combatant) -> String:
	for e in _enroscados.keys():
		if not presas_de(e).has(c):
			continue
		_temblar_presa(c)   # forcejea
		if randf() < PROB_SOLTARSE:
			soltar_enrosque(e, "", c)
			return "💪 %s forcejea y se suelta de %s." % [c.nombre, _pantalla._etq(e)]
		return "%s forcejea, pero %s no le suelta. 🐛" % [c.nombre, _pantalla._etq(e)]
	return "%s pasa el turno. ⏳" % c.nombre


# DOS MENTES SE VE (05/11): el aviso viaja como el de INMUNE y su peso dice cual es, asi sale en todas las pantallas sin
# gastar un estilo nuevo: 1 INMUNE, 0,5 el set que para el aturdimiento, 0,25 una cabeza dormida.
func _tick_avisos_mentes() -> void:
	if _pantalla._espejo:
		return
	for c in _pantalla._aliados + _pantalla._enemies:
		if (c as Combatant).aviso_mentes == 0:
			continue
		var peso: float = 0.5 if (c as Combatant).aviso_mentes == 1 else 0.25
		(c as Combatant).aviso_mentes = 0
		if (c as Combatant).is_alive():
			_pantalla.efectos._fx_golpe(c, c, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.AVISO_INMUNE, peso, true)


# LAS REACCIONES ELEMENTALES (12/11, CombatReacciones): el rotulo encima y su efecto. El peso dice cual.
#   CONGELA   el destello helado del slime de escarcha a sus pies (el hielo le sube por las piernas)
#   ROMPE     el bloque salta en esquirlas de hielo
#   ESQUIRLAS lo mismo, y cada pegado recibe la suya (ESQUIRLA, sin rotulo: su numero ya lo dice)
#   el resto  solo el rotulo: lo que se ve ya lo pinta su estado (el mojado que chorrea) o el empujon.
func _dibujo_reaccion(ev: Dictionary, arena: ArenaCombate, a: Combatant, v: Combatant, caja_a: Rect2, semilla: int,
		vuelo: float, ritmo: float) -> void:
	var r: int = CombatReacciones.de_peso(float(ev.get("peso", 0.0)))
	match r:
		CombatReacciones.Reaccion.CONGELA:
			ProfundoAire.sobre_cuerpo(arena, ProfundoAire.Modo.HELADA, caja_a, _tm.bulto_de(v), _tm.pies_de(v), semilla, vuelo, ritmo)
		CombatReacciones.Reaccion.ROMPE, CombatReacciones.Reaccion.ESQUIRLAS:
			PasivaAire.sobre_cuerpo(arena, PasivaAire.Modo.ESQUIRLAS, Rect2(), _tm.bulto_de(v), _tm.pies_de(v), semilla, vuelo, ritmo,
				PasivaAire.ESQUIRLAS_HIELO)
		CombatReacciones.Reaccion.ESQUIRLA:
			PasivaAire.sobre_cuerpo(arena, PasivaAire.Modo.ESQUIRLAS, caja_a, _tm.bulto_de(v), _tm.pies_de(v), semilla, vuelo, ritmo,
				PasivaAire.ESQUIRLAS_HIELO)
			return
	var txt_r: String = CombatReacciones.texto_rotulo(float(ev.get("peso", 0.0)))
	if _pantalla._fx != null and txt_r != "":
		_pantalla._fx.numeros_fx.texto_sobre(ev["bv"], txt_r,
			CombatReacciones.color_rotulo(float(ev.get("peso", 0.0))), 15)


func _texto_aviso_inmune(ev: Dictionary) -> String:
	var peso: float = float(ev.get("peso", 1.0))
	if peso < 0.4:
		return "¡UNA CABEZA!"
	return "¡DOS MENTES!" if peso < 0.75 else "INMUNE"


# Cada fotograma en quien lleva la pelea: lo que suelta al ciempies sin que sea su turno.
func _tick_enroscados() -> void:
	if _pantalla._espejo:
		return
	for e in _enroscados.keys():
		var d: Dictionary = _enroscados[e]
		if not (e as Combatant).is_alive():
			soltar_enrosque(e, "")
			continue
		if (e as Combatant).aturdido():
			soltar_enrosque(e, "💫 %s, aturdido, suelta a su presa." % _pantalla._etq(e))
			continue
		if float(d["hp"]) - (e as Combatant).current_hp >= SUELTA_POR_DANO * float((e as Combatant).max_hp):
			soltar_enrosque(e, "🐛 %s no aguanta más golpes y suelta a su presa." % _pantalla._etq(e))
			continue
		for p in (d["presas"] as Array).duplicate():
			var presa: Combatant = p["c"]
			if not presa.is_alive():
				soltar_enrosque(e, "", presa)
			# DOS MENTES: la cabeza que aprieta, dormida, suelta a SU presa.
			elif (e as Combatant).dos_mentes and bool((e as Combatant).cabezas_dormidas[int(p["cabeza"])]):
				soltar_enrosque(e, "💫 La cabeza aturdida de %s suelta a %s." % [_pantalla._etq(e), presa.nombre], presa)
	# Un Enroscado sin nadie que lo sujete (no deberia pasar) no se queda para siempre.
	for c in _pantalla._aliados + _pantalla._enemies:
		if not (c as Combatant).has_status(StatusEffects.Id.ENROSCADO) or _enroscados.has(c):
			continue
		var sujeto: bool = false
		for e2 in _enroscados:
			if presas_de(e2).has(c):
				sujeto = true
		if not sujeto:
			(c as Combatant).quitar_estado(StatusEffects.Id.ENROSCADO)


func olvidar_enroscados() -> void:
	for e in _enroscados.keys():
		(e as Combatant).quitar_estado(StatusEffects.Id.ENROSCADO)
		for presa in presas_de(e):
			(presa as Combatant).quitar_estado(StatusEffects.Id.ENROSCADO)
	_enroscados.clear()
	_tm.charcos._presas_carga.clear()
	for e in _tm.dibujos._vis_enrosque.keys():
		_quitar_vis_enrosque(e)

# Quien tiene enroscado a quien (una lista por ciempies). Quien lleva la pelea lo sabe (_enroscados); al espejo solo le
# llega el ESTADO (Combatant.PUERTA_ENROSCADO), asi que cada uno va con el de los tuyos enroscado mas cercano; el que tiene
# hojas '_b' puede llevarse dos, los que esten pegados a la primera.
func _pares_enrosque() -> Dictionary:
	var out: Dictionary = {}
	if not _pantalla._espejo:
		for e in _enroscados:
			out[e] = presas_de(e)
		return out
	var cogidos: Array = []
	for e in _pantalla._enemies:
		if not (e as Combatant).is_alive() or not (e as Combatant).has_status(StatusEffects.Id.ENROSCADO):
			continue
		var mejor: Combatant = _enroscado_cerca(_tm.pos_de(e), INF, cogidos)
		if mejor == null:
			continue
		cogidos.append(mejor)
		out[e] = [mejor]
		var cu: Node2D = _tm.cuerpo_de(e)
		var sp = cu.get("_sprite") if cu != null else null
		if sp is AnimatedSprite2D and (sp as AnimatedSprite2D).sprite_frames.has_animation(&"enroscado_b_detras_0"):
			var otro: Combatant = _enroscado_cerca(_tm.pos_de(mejor), RADIO_DOS_PRESAS_ESPEJO, cogidos)
			if otro != null:
				cogidos.append(otro)
				out[e].append(otro)
	return out


const RADIO_DOS_PRESAS_ESPEJO := 60.0

func _enroscado_cerca(desde: Vector2, radio: float, fuera: Array) -> Combatant:
	var mejor: Combatant = null
	var mejor_d: float = radio * radio if radio < INF else INF
	for c in _pantalla._aliados:
		if not (c as Combatant).is_alive() or not (c as Combatant).has_status(StatusEffects.Id.ENROSCADO) \
				or fuera.has(c) or _tm.cuerpo_de(c) == null:
			continue
		var d: float = _tm.pos_de(c).distance_squared_to(desde)
		if d < mejor_d:
			mejor_d = d
			mejor = c
	return mejor


func _sprite_enrosque(sp: AnimatedSprite2D, z: int, anim: StringName) -> AnimatedSprite2D:
	var m := AnimatedSprite2D.new()
	m.sprite_frames = sp.sprite_frames
	m.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	m.z_as_relative = false
	m.z_index = z
	_tm._arena().add_child(m)
	m.global_scale = sp.global_scale
	m.play(anim)
	return m


func _tick_vis_enrosque() -> void:
	var arena: ArenaCombate = _tm._arena()
	var pares: Dictionary = _pares_enrosque() if arena != null else {}
	for e in pares:
		var v = _tm.dibujos._vis_enrosque.get(e)
		if v == null:
			var cu: Node2D = _tm.cuerpo_de(e)
			var sp0 = cu.get("_sprite") if cu != null else null
			if not (sp0 is AnimatedSprite2D) or not (sp0 as AnimatedSprite2D).sprite_frames.has_animation(&"enroscado_detras_0"):
				continue   # sin sus mitades (un horneado viejo): se queda como estaba
			(sp0 as AnimatedSprite2D).visible = false
			v = {"sp": sp0, "piezas": [], "libre": null}
			_tm.dibujos._vis_enrosque[e] = v
		var sp: AnimatedSprite2D = v["sp"]
		for presa in pares[e]:
			if (v["piezas"] as Array).any(func(p): return p["presa"] == presa and not bool(p["sale"])):
				continue
			# La primera con su cabeza A; la segunda, con la B.
			var usado: bool = (v["piezas"] as Array).any(func(p): return String(p["suf"]) == "" and not bool(p["sale"]))
			var suf: String = "_b" if usado and sp.sprite_frames.has_animation(&"enroscado_b_detras_0") else ""
			(v["piezas"] as Array).append({"presa": presa, "suf": suf, "sale": false,
				"det": _sprite_enrosque(sp, Game.Z_PERSONAJES - 1, StringName("enroscarse%s_detras_0" % suf)),
				"del": _sprite_enrosque(sp, Game.Z_PERSONAJES + 1, StringName("enroscarse%s_delante_0" % suf))})
	for e in _tm.dibujos._vis_enrosque.keys():
		var v: Dictionary = _tm.dibujos._vis_enrosque[e]
		var deseadas: Array = pares.get(e, [])
		for p in (v["piezas"] as Array).duplicate():
			var det: AnimatedSprite2D = p["det"]
			var dl: AnimatedSprite2D = p["del"]
			if not is_instance_valid(det) or not is_instance_valid(dl):
				(v["piezas"] as Array).erase(p)
				continue
			# El origen del dibujo (el centro del lienzo) a los pies de la presa.
			if _tm.cuerpo_de(p["presa"]) != null:
				det.global_position = _tm.pies_de(p["presa"])
				dl.global_position = det.global_position
			var suf: String = p["suf"]
			if deseadas.has(p["presa"]) and not bool(p["sale"]):
				# Trepar y apretar no son bucle: al acabar, vuelve a respirar.
				if not det.is_playing():
					det.play(StringName("enroscado%s_detras_0" % suf))
					dl.play(StringName("enroscado%s_delante_0" % suf))
				continue
			# Muerto: fuera ya (su muerte la hace su cuerpo). Soltado: se desenrosca y luego se le vuelve a ver.
			if not bool(p["sale"]) and (e as Combatant).is_alive():
				p["sale"] = true
				det.play(StringName("desenroscarse%s_detras_0" % suf))
				dl.play(StringName("desenroscarse%s_delante_0" % suf))
			elif not (e as Combatant).is_alive() or not det.is_playing():
				det.queue_free()
				dl.queue_free()
				(v["piezas"] as Array).erase(p)
		_tick_vis_libre(e, v, deseadas)
		if (v["piezas"] as Array).is_empty():
			_quitar_vis_enrosque(e)


# LO QUE NO ENROSCA (el Bicefalo y el Nudo con una presa): sale de los pies de la presa hacia donde esta su cuerpo.
func _tick_vis_libre(e: Combatant, v: Dictionary, deseadas: Array) -> void:
	var sp: AnimatedSprite2D = v["sp"]
	var libre = v["libre"]
	if deseadas.size() != 1 or not sp.sprite_frames.has_animation(&"libre_idle_0"):
		if is_instance_valid(libre):
			(libre as Node).queue_free()
		v["libre"] = null
		return
	var presa: Combatant = deseadas[0]
	if _tm.cuerpo_de(presa) == null:
		return
	if not is_instance_valid(libre):
		libre = _sprite_enrosque(sp, Game.Z_PERSONAJES - 1, &"libre_idle_0")
		v["libre"] = libre
	(libre as AnimatedSprite2D).global_position = _tm.pies_de(presa)
	if not (libre as AnimatedSprite2D).is_playing() or String((libre as AnimatedSprite2D).animation).begins_with("libre_idle"):
		var hacia: Vector2 = _tm.pos_de(e) - _tm.pos_de(presa)
		var nom := StringName("libre_idle_%d" % SpritesEnemigo.dir8(hacia if hacia.length() > 1.0 else Vector2.DOWN))
		if (libre as AnimatedSprite2D).animation != nom or not (libre as AnimatedSprite2D).is_playing():
			(libre as AnimatedSprite2D).play(nom)


# LA CABEZA LIBRE MUERDE: hacia su victima; al acabar vuelve a su sitio (_tick_vis_libre).
func morder_vis_libre(e: Combatant, obj: Combatant) -> void:
	var v = _tm.dibujos._vis_enrosque.get(e)
	if v == null or not is_instance_valid(v["libre"]):
		return
	if (v["piezas"] as Array).is_empty() or obj == null or _tm.cuerpo_de(obj) == null:
		return
	var presa: Combatant = v["piezas"][0]["presa"]
	(v["libre"] as AnimatedSprite2D).play(StringName("libre_muerde_%d" % SpritesEnemigo.dir8(_tm.pos_de(obj) - _tm.pos_de(presa))))


func _quitar_vis_enrosque(e: Combatant) -> void:
	var v = _tm.dibujos._vis_enrosque.get(e)
	_tm.dibujos._vis_enrosque.erase(e)
	if v == null:
		return
	for p in v["piezas"]:
		for k in ["det", "del"]:
			if is_instance_valid(p[k]):
				(p[k] as Node).queue_free()
	if is_instance_valid(v["libre"]):
		(v["libre"] as Node).queue_free()
	if is_instance_valid(v["sp"]):
		(v["sp"] as CanvasItem).visible = true


# EL APRETON en el sprite enroscado (y en el golpe con el que se enrosca, si ya esta respirando).
func _apretar_vis_enrosque(e: Combatant) -> void:
	var v = _tm.dibujos._vis_enrosque.get(e)
	if v == null:
		return
	for p in v["piezas"]:
		if bool(p["sale"]) or not is_instance_valid(p["det"]):
			continue
		if not String((p["det"] as AnimatedSprite2D).animation).begins_with("enroscado"):
			continue   # aun trepando: que acabe
		(p["det"] as AnimatedSprite2D).play(StringName("apreton%s_detras_0" % String(p["suf"])))
		(p["del"] as AnimatedSprite2D).play(StringName("apreton%s_delante_0" % String(p["suf"])))


# ------------------------------------------------------------
#  LA SANGUIJUELA PEGADA (30/09, el Adherirse del chupasimas; decisiones del usuario)
# ------------------------------------------------------------
# Si el Adherirse entra, el chupasimas se queda PEGADO encima de su presa y los dos llevan el estado Sanguijuela
# (StatusEffects.Id.PEGADO). Lo que la separa del Enrosque del ciempies: la presa SI anda y ataca; la lleva encima.
#   - la sanguijuela va con ella a donde vaya: quien lleva la pelea la coloca a sus pies cada fotograma (su cuerpo de
#     verdad, asi que pegarle es pegarle AHI) y su dibujo sube a la altura del pecho (_tick_vis_pegadas);
#   - cada turno suyo le chupa (el Drenaje, CombatEnemigos) sin andar ni cambiar de presa;
#   - se despega: SUELTA_PEGADA de su vida maxima desde que se pego (a golpes de cualquiera), aturdida, o tras
#     PEGADA_TURNOS turnos suyos; y cae al lado de su presa.
const PEGADA_TURNOS := 3
const SUELTA_PEGADA := 0.25
var _pegadas: Dictionary = {}    # Combatant (la sanguijuela) -> {presa, hp (al pegarse), turnos, bajo (sus pies - nodo)}

func empezar_pegada(e: Combatant, presa: Combatant) -> bool:
	if _pantalla._espejo or e == null or presa == null or not e.is_alive() or not presa.is_alive() \
			or _pegadas.has(e) or presa.enroscado() or _tm.cuerpo_de(e) == null or _tm.cuerpo_de(presa) == null:
		return false
	# Una por presa: dos sanguijuelas en el mismo pecho no se leen.
	for otra in _pegadas:
		if _pegadas[otra]["presa"] == presa:
			return false
	_pegadas[e] = {"presa": presa, "hp": e.current_hp, "turnos": PEGADA_TURNOS, "bajo": _tm.deslices._bajo_de(e)}
	e.apply_status(StatusEffects.Id.PEGADO)
	presa.apply_status(StatusEffects.Id.PEGADO)
	return true


# A quien lleva pegada 'e' (null = a nadie).
func pegada_de(e: Combatant) -> Combatant:
	var d = _pegadas.get(e)
	return d["presa"] if d != null else null


# Un turno suyo chupando: al gastar el ultimo se despega sola.
func gastar_turno_pegada(e: Combatant) -> void:
	var d = _pegadas.get(e)
	if d == null:
		return
	d["turnos"] = int(d["turnos"]) - 1
	if int(d["turnos"]) <= 0:
		soltar_pegada(e, "🩸 %s, harta, se despega de %s." % [_pantalla._etq(e), (d["presa"] as Combatant).nombre])


# Se despega: los dos pierden el estado, y la sanguijuela cae al lado de su presa (del lado de donde vino).
func soltar_pegada(e: Combatant, motivo: String) -> void:
	var d = _pegadas.get(e)
	if d == null:
		return
	_pegadas.erase(e)
	var presa: Combatant = d["presa"]
	e.quitar_estado(StatusEffects.Id.PEGADO)
	presa.quitar_estado(StatusEffects.Id.PEGADO)
	if e.is_alive() and _tm.cuerpo_de(e) != null and _tm.cuerpo_de(presa) != null:
		var lado: float = -1.0 if randf() < 0.5 else 1.0
		var junto: Vector2 = _tm.pies_de(presa) + Vector2(lado * (Mod.SEPARACION + _tm.radio_pisa(e)), 6.0)
		_tm.deslices.pedir_desliz(e, _tm.deslices._sitio_libre_hacia(e, junto), Mod.Desliz.YA, 0, 0.22, 10.0)
	if motivo != "":
		_pantalla._set_log(motivo)
	_pantalla._update_hp()


# Cada fotograma en quien lleva la pelea: lo que la despega sin que sea su turno, y llevarla encima de su presa.
func _tick_pegadas(delta: float) -> void:
	if _pantalla._espejo:
		return
	for e in _pegadas.keys():
		var d: Dictionary = _pegadas[e]
		var presa: Combatant = d["presa"]
		if not (e as Combatant).is_alive() or not presa.is_alive():
			soltar_pegada(e, "")
			continue
		if (e as Combatant).aturdido():
			soltar_pegada(e, "💫 %s, aturdida, se despega de %s." % [_pantalla._etq(e), presa.nombre])
			continue
		if float(d["hp"]) - (e as Combatant).current_hp >= SUELTA_PEGADA * float((e as Combatant).max_hp):
			soltar_pegada(e, "🩸 A %s le arrancan a %s a golpes." % [presa.nombre, _pantalla._etq(e)])
			continue
		# ENCIMA DE SU PRESA: sus pies en los de ella (con los pies que tenia al pegarse: su dibujo va subido y
		# pies_de se iria con el), un pelo mas al sur para que se pinte delante. No en mitad de un salto.
		var cu: Node2D = _tm.cuerpo_de(e)
		if cu == null or _tm.cuerpo_de(presa) == null or _en_desliz(e):
			continue
		var p: Vector2 = _tm.pies_de(presa) - Vector2(d["bajo"])
		p.y = maxf(p.y, _tm.pos_de(presa).y + 2.0)
		if _tm.pos_de(e).distance_to(p) > 0.5:
			_tm._colocar(e, cu, p)
	# Una Sanguijuela sin nadie que la sujete (no deberia pasar) no se queda para siempre.
	for c in _pantalla._aliados + _pantalla._enemies:
		if not (c as Combatant).has_status(StatusEffects.Id.PEGADO) or _pegadas.has(c):
			continue
		var sujeto: bool = false
		for e2 in _pegadas:
			if _pegadas[e2]["presa"] == c:
				sujeto = true
		if not sujeto:
			(c as Combatant).quitar_estado(StatusEffects.Id.PEGADO)


func _en_desliz(c: Combatant) -> bool:
	for d in _tm.crias._deslices:
		if d["c"] == c:
			return true
	return false


func olvidar_pegadas() -> void:
	for e in _pegadas.keys():
		(e as Combatant).quitar_estado(StatusEffects.Id.PEGADO)
		(_pegadas[e]["presa"] as Combatant).quitar_estado(StatusEffects.Id.PEGADO)
	_pegadas.clear()
	for cu in _vis_pegadas.keys():
		_bajar_vis_pegada(cu)


# COMO SE VE, EN TODAS LAS MAQUINAS: la sanguijuela pegada lleva el dibujo subido a la altura del pecho de su presa,
# en su pose 'adherido' en bucle (sus gestos, el Drenaje o encajar, la pisan y luego vuelve), mirando hacia la presa.
# En el espejo la presa se deduce: la de los tuyos con la Sanguijuela mas cercana.
var _vis_pegadas: Dictionary = {}   # cuerpo (Node2D) -> {sp (su sprite), base (la posicion del sprite sin subir)}

func _tick_vis_pegadas() -> void:
	var vivos: Dictionary = {}
	for e in _pantalla._enemies:
		if not (e as Combatant).is_alive() or not (e as Combatant).pegado():
			continue
		var cu: Node2D = _tm.cuerpo_de(e)
		var presa: Combatant = pegada_de(e) if not _pantalla._espejo else _presa_pegada_cerca(e)
		if cu == null or presa == null or _tm.cuerpo_de(presa) == null:
			continue
		var sp = cu.get("_sprite")
		if not (sp is AnimatedSprite2D):
			continue
		vivos[cu] = true
		if not _vis_pegadas.has(cu):
			_vis_pegadas[cu] = {"sp": sp, "base": (sp as Node2D).position}
		if _en_desliz(e):
			continue   # en el aire lo lleva el salto
		# A LA ALTURA DEL PECHO de la presa: el centro de su dibujo (sin subir) sobre el pecho de ella.
		var base: Vector2 = _vis_pegadas[cu]["base"]
		var sube_ya: float = base.y - (sp as Node2D).position.y
		var centro_sin: float = _tm.bulto_de(e).get_center().y + sube_ya
		var pecho: float = _tm.bulto_de(presa).position.y + _tm.bulto_de(presa).size.y * 0.45
		(sp as Node2D).position = base - Vector2(0.0, maxf(centro_sin - pecho, 0.0))
		# Su pose de pegada, si no esta en mitad de un gesto suyo.
		if not _tm.caidos._gestos_bicho.has(cu):
			var d8: int = SpriteLienzo.dir8(_tm.bulto_de(presa).get_center() - _tm.pies_de(e))
			var anim := StringName("adherido_%d" % d8)
			if (sp as AnimatedSprite2D).sprite_frames.has_animation(anim) and (sp as AnimatedSprite2D).animation != anim:
				(sp as AnimatedSprite2D).speed_scale = 1.0
				(sp as AnimatedSprite2D).play(anim)
			cu.set_meta("gesto_pelea", true)
	for cu in _vis_pegadas.keys():
		if not vivos.has(cu):
			_bajar_vis_pegada(cu)


func _bajar_vis_pegada(cu) -> void:
	var v = _vis_pegadas.get(cu)
	_vis_pegadas.erase(cu)
	if v == null or not is_instance_valid(cu):
		return
	if is_instance_valid(v["sp"]):
		(v["sp"] as Node2D).position = v["base"]
	if not _tm.caidos._gestos_bicho.has(cu):
		(cu as Node2D).remove_meta("gesto_pelea")


func _presa_pegada_cerca(e: Combatant) -> Combatant:
	var mejor: Combatant = null
	var mejor_d: float = INF
	for c in _pantalla._aliados:
		if not (c as Combatant).is_alive() or not (c as Combatant).pegado() or _tm.cuerpo_de(c) == null:
			continue
		var d: float = _tm.pos_de(c).distance_squared_to(_tm.pos_de(e))
		if d < mejor_d:
			mejor_d = d
			mejor = c
	return mejor


# LA PRESA TIEMBLA (el apreton, o forcejea al pasar): su dibujo, como la esquiva, sin las ondas del Chillido.
func _temblar_presa(c: Combatant, espera: float = 0.0) -> void:
	var arena: ArenaCombate = _tm._arena()
	var cu: Node2D = _tm.cuerpo_de(c)
	if arena == null or cu == null:
		return
	var dib = cu.get("_muneco") if cu.get("_muneco") is Node2D else cu.get("_sprite")
	var t: BestiaAire = BestiaAire.temblor(arena, dib as CanvasItem, _tm.bulto_de(c), randi(), espera,
		_pantalla._fx.escala_tiempo if _pantalla._fx != null else 1.0)
	if t != null:
		t.mudo = true


# LAS DOS MITADES del cono (la Doble guadaña): de los golpes 0 (mitad izquierda, vista desde quien lo lanza) y 1
# (la derecha), cuales le caen a 'c' con la ultima huella que solto el enemigo. En medio, los dos.
func mitades_que_toca(c: Combatant) -> Array:
	var f = _tm.tirones.ultima_forma_enemigo
	if f == null or f.tipo != CombatFormas.Tipo.CONO:
		return [0, 1]
	var out: Array = []
	var r: Rect2 = _tm.bulto_de(c)
	var cuarto: float = deg_to_rad(f.apertura * 0.25)
	for k in 2:
		var giro: float = -cuarto if k == 0 else cuarto
		if CombatFormas.cono(f.origen, f.dir.rotated(giro), f.radio, f.apertura * 0.5).toca(r):
			out.append(k)
	return out
