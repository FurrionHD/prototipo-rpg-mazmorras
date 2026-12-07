# ============================================================
# EL AGUANTE EN LA SALA (posicion como los competitivos, PASO 2c, 07/12; memoria posicion-competitiva-plan). Para mover la
# sombra de cada jugador (net_mover.gd) la sala lleva SU aguante: el de cada uno del grupo, con el mismo modelo
# (modelo_mover.aguante) y las mismas reglas que player.gd y aguante_jug.gd:
#   - se gasta CORRIENDO con peligro: te persigue alguien (a ti o a uno de los tuyos; los otros jugadores no cuentan) o un
#     enemigo a menos de 300 px al que ves (sin roca en medio); si no, se recupera;
#   - el grupo va AGOTADO si alguno se ha quedado a cero, hasta que recupera la mitad.
# PASO 6 (07/12): LA SALA MANDA EN EL AGUANTE. Lo guarda en su ficha (guardar: lo que se salva y con lo que se entra a
# pelear), su juego se corrige con lo que le dice (net_mover._donde) y la stamina ya no es VIVO. Sin class_name: por preload.
# ============================================================
extends RefCounted

const _Mover := preload("res://scripts/core/mover/modelo_mover.gd")
const PELIGRO := 300.0      # player._PELIGRO_RANGE
const CAPA_ROCA := 1
const GASTO := 35.0         # player.run_drain
const RECUPERA := 0.5       # player.exhausted_recover_ratio


# Con su ficha PUESTA (net_mover._mult_sala, una vez por segundo): el maximo de cada uno y lo que se recupera por segundo.
static func refrescar(s: Dictionary) -> void:
	var maximos: Dictionary = {}
	for pj in Game.party:
		maximos[String(pj.uid)] = Game.excelia.max_aguante_de(pj)
	s["ag_max"] = maximos
	s["ag_regen"] = 20.0 + 2.0 * float(Game.player_level - 1)   # player.stamina_regen + stamina_regen_per_level
	if not s.has("ag"):   # la primera vez, de su ficha (-1 = lleno)
		var ag: Dictionary = {}
		for pj in Game.party:
			var m: float = float(maximos[String(pj.uid)])
			ag[String(pj.uid)] = [m if pj.stamina < 0.0 else clampf(pj.stamina, 0.0, m), false]
		s["ag"] = ag


# ¿Va agotado el grupo?
static func agotado(s: Dictionary) -> bool:
	for uid in s.get("ag", {}):
		if bool(s["ag"][uid][1]):
			return true
	return false


# Un paso de aguante para todo el grupo.
static func paso(s: Dictionary, gastando: bool, dt: float) -> void:
	var maximos: Dictionary = s.get("ag_max", {})
	for uid in s.get("ag", {}):
		var a: Array = s["ag"][uid]
		s["ag"][uid] = _Mover.aguante(float(a[0]), bool(a[1]), gastando, dt, {"max": float(maximos.get(uid, 100.0)),
			"gasto": GASTO, "regen": float(s.get("ag_regen", 20.0)), "recupera": RECUPERA})


# ¿Hay PELIGRO para este jugador? (lo que hace que correr canse: huida_ruido._perseguidor y el enemigo cercano a la vista)
static func peligro(peer: int, cuerpo: CharacterBody2D) -> bool:
	var suyos: Array = [Net._avatares.get(peer)] + (Net._avatares_comp.get(peer, []) as Array)
	var espacio: PhysicsDirectSpaceState2D = cuerpo.get_world_2d().direct_space_state
	for e in PisoVivo.nodos_de(cuerpo, &"enemy"):
		if not is_instance_valid(e) or not e.has_method("persigue_a"):
			continue
		for a in suyos:
			if a != null and is_instance_valid(a) and e.persigue_a(a):
				return true
		var d: float = cuerpo.global_position.distance_to((e as Node2D).global_position)
		if d <= PELIGRO:
			var q := PhysicsRayQueryParameters2D.create(cuerpo.global_position, (e as Node2D).global_position, CAPA_ROCA)
			q.exclude = [cuerpo.get_rid()]
			if espacio.intersect_ray(q).is_empty():
				return true
	return false


# Lo que lleva la sala, a SU FICHA (sin montarla): con esto se guarda y se entra a pelear.
static func guardar(s: Dictionary, jd: JugadorData) -> void:
	if jd == null or not s.has("ag"):
		return
	for pj in jd.personajes:
		var a = s["ag"].get(String(pj.uid))
		if a != null:
			pj.stamina = float(a[0])
			pj.set_meta("sin_fuelle", bool(a[1]))


# Para mandarselo a su juego: [[uid, aguante, agotado], ...]
static func foto(s: Dictionary) -> Array:
	var out: Array = []
	for uid in s.get("ag", {}):
		out.append([uid, float(s["ag"][uid][0]), bool(s["ag"][uid][1])])
	return out


# SIN SOMBRA (en el pueblo): se recupera en su ficha montada (reloj_sala, cada medio segundo). -1 = lleno.
static func recuperar_ficha(dt: float) -> void:
	var regen: float = 20.0 + 2.0 * float(Game.player_level - 1)
	for pj in Game.party:
		if pj == null or pj.stamina < 0.0:
			continue
		var m: float = Game.excelia.max_aguante_de(pj)
		var nuevo: float = minf(m, pj.stamina + regen * dt)
		if bool(pj.get_meta("sin_fuelle", false)) and nuevo >= m * RECUPERA:
			pj.set_meta("sin_fuelle", false)
		pj.stamina = -1.0 if nuevo >= m else nuevo
