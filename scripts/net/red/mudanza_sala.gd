# ============================================================
# LA MUDANZA A UN MUNDO AJENO (barrida del servidor, 07/12; memoria barrida-servidor-plan). Traer un jugador ENTERO de una
# partida propia sale de un archivo de su PC: la sala no puede saber si es legitimo. DECIDIDO POR EL JEFE (07/12): solo
# entra si lo ACEPTA alguien de dentro (como el permiso de entrar: entrada_red), viendo antes lo que trae; y con TOPES DE
# CORDURA (lo imposible se recorta). Si no, que se haga un personaje nuevo. Lo llama net_partida._alta_jugador.
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const NIVEL_MAX := 99
const DINERO_MAX := 99_999_999
const PILA_MAX := 9999          # de cada consumible
const PERSONAJES_MAX := 24


# Lo que ve quien decide: el lider, su nivel, cuantos le acompañan, su dinero y lo que lleva en la bolsa.
static func resumen(nombre: String, jd: JugadorData) -> String:
	var lider: PersonajeData = jd.equipo[clampi(jd.lider_pos, 0, jd.equipo.size() - 1)] as PersonajeData if not jd.equipo.is_empty() else null
	var nv: int = 1
	for pj in jd.personajes:
		if pj is PersonajeData:
			nv = maxi(nv, (pj as PersonajeData).level)
	var pociones: int = 0
	for r in jd.consumibles:
		pociones += int(jd.consumibles[r])
	return "«%s» quiere traer a %s (Nv.%d) de una partida suya, con %d personaje(s), %d monedas, %d material(es) y %d consumible(s). ¿Le dejas?" % [
		nombre, lider.nombre if lider != null else "?", nv, jd.personajes.size(), jd.dinero, jd.materiales.size(), pociones]


# LOS TOPES: lo que no puede ser, se recorta (y se cuenta en el registro de la sala).
static func recortar(jd: JugadorData) -> void:
	var antes: String = "%d personajes, %d monedas" % [jd.personajes.size(), jd.dinero]
	while jd.personajes.size() > PERSONAJES_MAX:
		var fuera = jd.personajes.pop_back()
		jd.equipo.erase(fuera)
	jd.dinero = clampi(jd.dinero, 0, DINERO_MAX)
	for r in jd.consumibles.keys():
		jd.consumibles[r] = clampi(int(jd.consumibles[r]), 0, PILA_MAX)
		if int(jd.consumibles[r]) <= 0:
			jd.consumibles.erase(r)
	for pj in jd.personajes:
		if pj is PersonajeData:
			_recortar_pj(pj as PersonajeData)
	print("[multi] mudanza de %s recortada a lo posible (%s)" % [jd.id, antes])


static func _recortar_pj(pj: PersonajeData) -> void:
	pj.level = clampi(pj.level, 1, NIVEL_MAX)
	for s in pj.ability_internal.keys():
		var base: float = float(pj.ability_base_nivel.get(s, 0.0))
		pj.ability_internal[s] = clampf(float(pj.ability_internal[s]), 0.0, base + Game.excelia.ABILITY_CAP)
	for s in pj.ability_consolidado.keys():
		pj.ability_consolidado[s] = minf(float(pj.ability_consolidado[s]), float(pj.ability_internal.get(s, 0.0)))
