# ============================================================
# LA EXPERIENCIA QUE SUBE ANDANDO, EN LA SALA (posicion como los competitivos, PASO 6, 07/12; memoria posicion-competitiva-plan).
# Las dos que sumaba el juego de cada uno por su cuenta (huida_ruido.gd) las cuenta la sala con la SOMBRA (net_mover.gd):
#   - HUIR: corriendo con un bicho detras (de ti o de uno de los tuyos), cada _HUIDA_TICK px que le sacas de distancia
#     sobre tu mejor marca, Agilidad para todo el grupo (reto: el poder y el nivel del bicho; mas si corre mas que tu);
#   - LA OSCURIDAD: lo que andas a oscuras (lo que no alumbra tu farolillo), cada _OSCURIDAD_TICK, Voluntad para todos.
# Con lo mismo que huida_ruido, para que no cambie nada para quien juega limpio. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const HUIDA_TICK := 55.0        # huida_ruido._HUIDA_TICK
const OSCURIDAD_TICK := 160.0   # huida_ruido._OSCURIDAD_TICK


# Con su ficha y su cartera PUESTAS (net_mover._mult_sala, una vez por segundo): cuanta oscuridad le rodea.
static func refrescar(s: Dictionary) -> void:
	s["osc"] = Game.excelia.oscuridad_actual()


# Un paso de su sombra: lo andado a oscuras.
static func paso_oscuridad(s: Dictionary, andado: float) -> void:
	var osc: float = float(s.get("osc", 0.0))
	if andado <= 0.0 or osc <= 0.0:
		return
	s["osc_acum"] = float(s.get("osc_acum", 0.0)) + andado * osc
	while float(s["osc_acum"]) >= OSCURIDAD_TICK:
		s["osc_acum"] = float(s["osc_acum"]) - OSCURIDAD_TICK
		s["osc_ticks"] = int(s.get("osc_ticks", 0)) + 1


# Una vez por lote: la HUIDA (como huida_ruido._tick_huida). 'corre': si su ultimo paso iba corriendo.
static func lote_huida(s: Dictionary, peer: int, cuerpo: Node2D, corre: bool) -> void:
	var h: Dictionary = s.get("huida", {})
	if not h.is_empty() and (not is_instance_valid(h["bicho"]) or not is_instance_valid(h["presa"]) \
			or not h["bicho"].persigue_a(h["presa"])):
		h = {}
	if h.is_empty():
		s["huida"] = {}
		if not corre:
			return
		var par: Array = _perseguidor(peer, cuerpo)
		if par.is_empty():
			return
		s["huida"] = {"bicho": par[0], "presa": par[1], "record": (par[1] as Node2D).global_position.distance_to(
			(par[0] as Node2D).global_position), "acum": 0.0}
		return
	if not corre:
		return
	var d: float = (h["presa"] as Node2D).global_position.distance_to((h["bicho"] as Node2D).global_position)
	if d <= float(h["record"]):
		return
	h["acum"] = float(h["acum"]) + d - float(h["record"])
	h["record"] = d
	while float(h["acum"]) >= HUIDA_TICK:
		h["acum"] = float(h["acum"]) - HUIDA_TICK
		var b = h["bicho"]
		(s.get_or_add("huida_ticks", []) as Array).append([float(b.vel_persecucion()) if b.has_method("vel_persecucion") else 0.0,
			float(b.data.suma_habilidades(b.current_t if "current_t" in b else 0.5)) if b.data != null else 0.0,
			int(b.data.level) if b.data != null else 1])


# Quien le persigue (a el o a uno de los suyos; los otros jugadores no cuentan): [bicho, presa] o vacio.
static func _perseguidor(peer: int, cuerpo: Node2D) -> Array:
	var suyos: Array = [Net._avatares.get(peer)] + (Net._avatares_comp.get(peer, []) as Array)
	for e in PisoVivo.nodos_de(cuerpo, &"enemy"):
		if not is_instance_valid(e) or not e.has_method("persigue_a"):
			continue
		for a in suyos:
			if a != null and is_instance_valid(a) and e.persigue_a(a):
				return [e, a]
	return []


# ¿Hay algo que pagar? Se paga con su ficha puesta (Net.ficha.en_la_ficha), que se lo manda.
static func pendiente(s: Dictionary) -> bool:
	return int(s.get("osc_ticks", 0)) > 0 or not (s.get("huida_ticks", []) as Array).is_empty()


static func pagar(s: Dictionary) -> void:
	for _i in int(s.get("osc_ticks", 0)):
		for pj in Game.party:
			Game.excelia.ganar_voluntad_oscuridad(1.0, pj)
	for t in (s.get("huida_ticks", []) as Array):
		for pj in Game.party:
			var vel_mia: float = preload("res://scripts/core/mover/modelo_mover.gd").WALK * preload("res://scripts/core/mover/modelo_mover.gd").RUN \
				* Game.excelia.agilidad_speed_mult(pj) * Game.ficha.armor_speed_mult(pj) * Game.overload_speed_factor()
			var base_pj: float = Game.GAIN_AGILIDAD_HUIDA * Game.huida_dificultad_mult(float(t[0]), vel_mia)
			Game.excelia.ganar("agilidad", Game.excelia.reto(float(t[1]), int(t[2]), pj), base_pj, Game.recolectar.RETO_MAX_FISICO, pj)
	s["osc_ticks"] = 0
	s["huida_ticks"] = []
