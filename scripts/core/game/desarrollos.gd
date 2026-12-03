# ============================================================
# LOS DESARROLLOS Y SUS RANGOS
# ============================================================
extends Node


# --- ESCALERA DE RANGOS de los desarrollos (I..S, 10). Va ANTES del catalogo porque DESARROLLOS
# usa RANGO_MULT_COMBATE dentro de la propia constante, y GDScript resuelve las constantes en orden.
const RANGO_MULT := 2.5              # cada rango pide × esto sobre el anterior (base × 2.5^(rango-1))
const RANGO_MAX := 10                # I..S
const LETRAS_RANGO := ["I", "H", "G", "F", "E", "D", "C", "B", "A", "S"]

# --- RANGOS de los desarrollos: SISTEMA PROPIO, nada que ver con el de las stats (0-999). Las
# constantes (RANGO_MULT y cia) estan arriba, justo antes del catalogo.
# Puntos que suma un material/pieza segun su TIER, SOLO cuando ya tienes el desarrollo (para subir de
# rango). T1=1, T2=1.5, T3=2.25. Para DESBLOQUEAR (rango I) siempre suma 1 (ver los incrementos).
func tier_puntos(tier: int) -> float:
	return pow(1.5, float(maxi(1, tier) - 1))

# Puntos que suma UNA acción de oficio a su contador: 1 para DESBLOQUEAR (si aún no tienes el
# desarrollo, cualquier tier da 1), o tier_puntos(tier) una vez lo tienes (para subir de rango).
#
# El "tienes" es DEL ARTESANO, no del líder: el id del desarrollo es también la clave del artesano
# (ver artesano()), que es justo a quien se le va a sumar el contador. Con tiene_desarrollo() a pelo
# se miraba el desarrollo del que va en cabeza, así que un artesano con Herrería B cobraba puntos de
# tier como si no la tuviera —y, al revés, el trabajo de uno sin oficio cobraba por el rango ajeno.
func _puntos_oficio(id: String, tier: int) -> float:
	return tier_puntos(tier) if desarrollo_rango(id, Game.grupo.artesano(id)) > 0 else 1.0

# Requisito (valor del contador) para alcanzar `rango` de un desarrollo de base `umbral`. `mult` es
# lo que pide cada escalon sobre el anterior: por defecto RANGO_MULT, o el `rango_mult` propio del
# desarrollo si lo trae (ver _mult_de_rango y la nota de las DOS ESCALERAS en el catalogo).
func req_de_rango(umbral: float, rango: int, mult: float = RANGO_MULT) -> float:
	return umbral * pow(mult, float(maxi(1, rango) - 1))

# El multiplicador de escalera de UN desarrollo, sacado de su ficha del catalogo.
func _mult_de_rango(d: Dictionary) -> float:
	return float(d.get("rango_mult", RANGO_MULT))

# Rango actual de un desarrollo (0 = no adquirido) y helpers.
func desarrollo_rango(id: String, pj: PersonajeData = null) -> int:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	return int(p.desarrollos_rango.get(id, 0))

func tiene_desarrollo(id: String) -> bool:
	return Game.desarrollos_rango.has(id)

# Letra I..S de un rango 1..10 ("" si 0).
func letra_rango(rango: int) -> String:
	if rango < 1 or rango > RANGO_MAX:
		return ""
	return LETRAS_RANGO[rango - 1]

# Factor 0..1 del efecto segun el rango: rango I = 0.2 del maximo, rango S = 1.0. 0 si no adquirido.
func factor_rango(rango: int) -> float:
	if rango < 1:
		return 0.0
	return 0.2 + 0.8 * float(mini(rango, RANGO_MAX) - 1) / float(RANGO_MAX - 1)

func factor_desarrollo(id: String, pj: PersonajeData = null) -> float:
	return factor_rango(desarrollo_rango(id, pj))

# CAZADOR: +% a TODA la excelia que ganas (no a una stat suelta). Es el unico perk que toca el
# entreno, y por eso es flojo en numero pero se aplica a todo. Los otros tres se aplican en
# _aplicar_loadout: hacen cosas DISTINTAS en vez de ser el mismo +% con tres nombres.
const CAZADOR_GAIN_BONUS := 0.05

# Ficha del catalogo por id ({} si no existe).
func desarrollo_por_id(id: String) -> Dictionary:
	for d in Game.excelia.DESARROLLOS:
		if d["id"] == id:
			return d
	return {}

# Los que AUN puedes DESBLOQUEAR (rango I): no los tienes ya y su contador llega a la base. Se
# ofrecen al SUBIR DE NIVEL. solo_nivel_1 (cazador/autorregen) exige estar en el nivel 1.
func desarrollos_disponibles() -> Array:
	var out: Array = []
	for d in Game.excelia.DESARROLLOS:
		if not tiene_desarrollo(str(d["id"])) and _req_cumplido(d):
			out.append(d)
	return out

# ¿Te has ganado el DESBLOQUEO (rango I) de este desarrollo? El contador llega a la base y, si es
# solo_nivel_1, estas en el nivel 1. El progreso vive en un contador OCULTO (ver DESARROLLOS).
func _req_cumplido(d: Dictionary, pj: PersonajeData = null) -> bool:
	if bool(d.get("solo_nivel_1", false)) and Game.player_level != 1:
		return false
	# El contador se lee DE LA PERSONA a la que se le va a ofrecer, igual que en el rank-up (ver
	# _subir_rangos_desarrollo). Leerlo por Game no vale desde que existe el ARTESANO: peleteria_exp
	# devuelve el del que esté curtiendo, así que al líder se le habría ofrecido la Peletería por el
	# trabajo de otro. El respaldo por Game se queda para un contador que no viva en la ficha.
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	var nombre_cont: String = str(d.get("contador", ""))
	var cont: float = float(p.get(nombre_cont)) if nombre_cont in p else float(get(nombre_cont))
	return cont >= float(d.get("umbral", 0.0))

# RANK-UP automatico: sube el rango de cada desarrollo YA elegido mientras su contador cruce el
# umbral del rango siguiente (base × 2.5^(rango-1)). Lo llama actualizar_estado: no hay que subir de
# nivel para subir de rango. El contador de un desarrollo elegido NO se resetea (ver subir_nivel).
func _subir_rangos_desarrollo(pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	for id in p.desarrollos_rango.keys():
		var d: Dictionary = desarrollo_por_id(str(id))
		if d.is_empty():
			continue
		var umbral: float = float(d.get("umbral", 0.0))
		# TODOS los contadores son de la persona y viven en su PersonajeData, los de oficio incluidos
		# (antes esos eran del grupo: ver herreria_exp). El respaldo por Game se queda para un
		# contador que algun dia no este en la ficha, pero hoy no lo usa ninguno.
		var nombre_cont: String = str(d.get("contador", ""))
		var cont: float = float(p.get(nombre_cont)) if nombre_cont in p else float(get(nombre_cont))
		var rango: int = int(p.desarrollos_rango[id])
		var nuevo: int = rango
		var mult: float = _mult_de_rango(d)
		while nuevo < RANGO_MAX and cont >= req_de_rango(umbral, nuevo + 1, mult):
			nuevo += 1
		if nuevo != rango:
			p.desarrollos_rango[id] = nuevo
			print("[desarrollo] %s sube a rango %s" % [d.get("nombre", id), letra_rango(nuevo)])

# EL CONTADOR DE UN DESARROLLO, LEÍDO DE UNA PERSONA. Todos viven hoy en su PersonajeData (los de
# oficio también, ver herreria_exp), así que se lee de la ficha; el respaldo por Game se queda para
# un contador que algún día no esté ahí.
#
# Hay que pedirlo así y no por Game: las propiedades puente de Game NO apuntan todas al mismo sitio.
# Las de combate van al LÍDER y las de oficio al ARTESANO elegido, o sea que leyendo por Game salen
# los números de dos personas distintas mezclados en la misma lista.
func contador_de(pj: PersonajeData, nombre: String) -> float:
	if nombre == "" or pj == null:
		return 0.0
	return float(pj.get(nombre)) if nombre in pj else float(get(nombre))


func poner_contador(pj: PersonajeData, nombre: String, v: float) -> void:
	if nombre == "" or pj == null:
		return
	if nombre in pj:
		pj.set(nombre, v)
	else:
		set(nombre, v)


# Progreso hacia el SIGUIENTE rango (o el desbloqueo si no lo tienes), DE UNA PERSONA (por defecto,
# el líder). Lo usa el panel de DEBUG.
func desarrollo_progreso(d: Dictionary, pj: PersonajeData = null) -> Dictionary:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	var cont: String = str(d.get("contador", ""))
	var umbral: float = float(d.get("umbral", 0.0))
	var rango: int = desarrollo_rango(str(d.get("id", "")), p)
	var objetivo: float = umbral if rango < 1 else req_de_rango(umbral, rango + 1, _mult_de_rango(d))
	var valor: float = contador_de(p, cont)
	return {
		"contador": cont,
		"umbral": objetivo,
		"valor": valor,
		"rango": rango,
		"letra": letra_rango(rango),
		"cumplido": rango < RANGO_MAX and valor >= objetivo,
	}

# Desbloquea un desarrollo al subir de nivel: lo pone a rango I. El rank-up posterior es automatico
# (ver _subir_rangos_desarrollo). Los efectos se leen del RANGO en vivo (no hay interruptores).
func aplicar_desarrollo(id: String) -> void:
	if id == "" or tiene_desarrollo(id):
		return
	Game.desarrollos_rango[id] = 1
	_subir_rangos_desarrollo()   # por si el contador ya da para varios rangos de golpe
	print("[desarrollo] Adquieres: ", desarrollo_por_id(id).get("nombre", id), " (rango ", letra_rango(desarrollo_rango(id)), ")")

# Multiplicador de ganancia de excelia por el CAZADOR (escala con su rango; 1.0 si no lo tienes).
func desarrollo_gain_mult(_abil: String, pj: PersonajeData = null) -> float:
	return 1.0 + CAZADOR_GAIN_BONUS * factor_desarrollo("cazador", pj)

# Pone a 0 el contador de cada desarrollo que NO tiene ESA PERSONA (lo llama subir_nivel, con el que
# asciende). Los ya elegidos conservan su contador (acumulativo → siguen subiendo de rango).
#
# TODO de una misma ficha, lectura y escritura. Antes decidía con los desarrollos del líder y
# escribía con set(), o sea por las propiedades puente de Game: las de oficio caen en el ARTESANO,
# así que subir de nivel el líder le borraba al herrero de la cuadrilla lo que llevaba fundido.
func _reset_contadores_no_elegidos(pj: PersonajeData = null) -> void:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	for d in Game.excelia.DESARROLLOS:
		if desarrollo_rango(str(d["id"]), p) > 0:
			continue
		var cont: String = str(d.get("contador", ""))
		if cont != "":
			poner_contador(p, cont, 0.0)
