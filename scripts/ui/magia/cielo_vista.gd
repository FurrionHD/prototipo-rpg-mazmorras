# ============================================================
#  LO QUE SE VE DEL ESTALLIDO SOLAR EN EL CIELO, EN CADA PANTALLA (12/12; memoria visual-siempre-por-la-red).
#  La sala no pinta: nodos_estallido manda EVENTOS DE DIBUJO (estilos ARBOL_SOL, ARBOL_CIELO, ARBOL_LUNA y ARBOL_HALO
#  de tablas_fx) que viajan a todos los jugadores como un golpe mas; aqui se pintan (lo llama pasivas_vista).
#   ARBOL_SOL   nace el sol: semilla = el sitio (cifrar), peso = radio / 100.
#   ARBOL_CIELO lo que hay arriba: peso x2 = 0 nada (se apaga) | 1 sol | 2 luna sola | 3 eclipse.
#   ARBOL_LUNA  sale la luna de la mano: peso 1 = tapa al sol (eclipse), 0,5 = sola.
#   ARBOL_HALO  los halos del turno: peso x2 - 1 = golpe_cielo.Clase (SOL, LUNA, ECLIPSE).
#  El evento va de quien lo lanzo a si mismo (a = v = el lanzador).
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const _TSol = preload("res://scripts/fx/sol_cielo.gd")
const _TGolpe = preload("res://scripts/fx/golpe_cielo.gd")
const _TMayor = preload("res://scripts/fx/magia_mayor.gd")
const TIRA_SOL := "res://assets/sprites/efectos/estallido_solar/sol_corona.png"
const TIRA_ECLIPSE := "res://assets/sprites/efectos/estallido_solar/eclipse_anillo.png"
const ALTO_CIELO := 70.0
enum Cielo { NADA, SOL, LUNA, ECLIPSE }

var _pantalla: Pantalla
var _cielos: Dictionary = {}   # Combatant (el lanzador) -> {"vis": sol_cielo, "punto": Vector2, "radio": float}
var _suelo_ms: int = -1        # cuando empezo a verse el Estallido (combat_efectos.fijar_suelo, suelo MAGIA_SOL)
var halos_pintados: int = 0    # (para las pruebas: cuantas veces se han pintado halos en esta pantalla)


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# --- LO QUE VIAJA ---
static func cifrar(p: Vector2) -> int:
	return ((clampi(roundi(p.x), -16000, 16000) + 16384) << 15) | (clampi(roundi(p.y), -16000, 16000) + 16384)


static func descifrar(s: int) -> Vector2:
	return Vector2(float((s >> 15) & 0x7FFF) - 16384.0, float(s & 0x7FFF) - 16384.0)


# El suelo del Estallido acaba de fijarse en esta pantalla: de aqui se cuenta lo que le queda hasta apretarse en el sol.
func suelo_sol() -> void:
	_suelo_ms = Time.get_ticks_msec()


func hay(c: Combatant) -> bool:
	return _cielos.has(c) and is_instance_valid(_cielos[c]["vis"])


# --- LO QUE LLEGA (pasivas_vista._dibujo_pasiva) ---
func dibujar(ev: Dictionary, a: Combatant, estilo: int) -> void:
	if a == null:
		return
	var peso: float = float(ev.get("peso", 1.0))
	match estilo:
		CombatFX.Estilo.ARBOL_SOL:
			_nace(a, descifrar(int(ev.get("semilla", 0))), peso * 100.0)
		CombatFX.Estilo.ARBOL_CIELO:
			_estado(a, roundi(peso * 2.0))
		CombatFX.Estilo.ARBOL_LUNA:
			_luna(a, peso > 0.75)
		CombatFX.Estilo.ARBOL_HALO:
			_halos(a, roundi(peso * 2.0) - 1)


# (11/12, el jefe) primero sale el Estallido de siempre (el suelo MAGIA_SOL); cuando acaba se aprieta en el sol y SUBE.
# Con un Cazador lunar en la pelea, el sol se va DETRAS DE SU LUNA (este donde este el ataque); el campo sigue en el sitio.
func _nace(a: Combatant, punto: Vector2, radio: float) -> void:
	_apagar(a)
	var arena: Node2D = _pantalla.turno_mapa._arena() if _pantalla.turno_mapa != null else null
	if arena == null:
		return
	var s = _TSol.crear(arena, punto - Vector2(0, ALTO_CIELO), 1, 1)
	s.tira_sol = TIRA_SOL
	s.tira_eclipse = TIRA_ECLIPSE
	var luna_caz: Node2D = arena.get_tree().get_first_node_in_group(&"luna_pelea") as Node2D
	if luna_caz != null:
		s.detras_de(luna_caz)
	var ya: float = float(Time.get_ticks_msec() - _suelo_ms) / 1000.0 if _suelo_ms >= 0 else 0.0
	if ya > 12.0:
		ya = 0.0
	s.nacer(punto - s.position, maxf(t_estallido(_pantalla.turno_mapa.pies_de(a), punto) - ya, 0.0))
	_cielos[a] = {"vis": s, "punto": punto, "radio": radio}


# Lo que tarda el dibujo del Estallido (la chispa hasta el sitio, el sol que crece, se aprieta y la onda), a su ritmo.
static func t_estallido(desde: Vector2, punto: Vector2) -> float:
	var lejos: float = desde.distance_to(punto)
	var t: float = _TMayor.T_CARGA_SOL + maxf(lejos - 6.0, 0.0) / _TMayor.V_CHISPA + _TMayor.T_CRECE + _TMayor.T_APRIETA \
		+ _TMayor.T_ONDA_SOL
	return t * _TMayor.lento(_TMayor.Modo.SOL) / maxf(BarridoAire.ritmo, 0.05)   # (como MagiaMayor.area: _ritmo = ritmo / lento)


func _estado(a: Combatant, cielo: int) -> void:
	if cielo == Cielo.NADA:
		_apagar(a)
		return
	if not hay(a):
		return
	var s = _cielos[a]["vis"]
	s.solo_luna = cielo == Cielo.LUNA
	s.eclipse(1.0 if cielo == Cielo.ECLIPSE else 0.0)


func _luna(a: Combatant, con_sol: bool) -> void:
	if not hay(a):
		return
	var s = _cielos[a]["vis"]
	s.solo_luna = not con_sol
	s.eclipse(1.0 if con_sol else 0.0)
	s.salir_luna(_pantalla.turno_mapa.pies_de(a) - Vector2(0, 22), con_sol)   # sale de su mano


func _halos(a: Combatant, clase: int) -> void:
	if not hay(a):
		return
	var arena: Node2D = _pantalla.turno_mapa._arena()
	var r: Dictionary = _cielos[a]
	var p: Vector2 = r["punto"]
	var circ = CombatFormas.circulo(p, float(r["radio"]))
	var objetivos: Array = []
	for e in (_pantalla._vivos() if _pantalla._aliados.has(a) else _pantalla._aliados):
		if e is Combatant and (e as Combatant).is_alive() and _pantalla.turno_mapa.cuerpo_de(e) != null \
				and circ.toca(_pantalla.turno_mapa.bulto_de(e)):
			objetivos.append(_pantalla.turno_mapa.pies_de(e) - p)
	var astro: Vector2 = arena.to_local((r["vis"] as Node2D).global_position) - p   # de donde este el sol de verdad
	_TGolpe.crear(arena, p, astro, objetivos, clampi(clase, 0, 2), 5, randi())
	halos_pintados += 1


func _apagar(a: Combatant) -> void:
	if hay(a):
		(_cielos[a]["vis"] as Node).queue_free()
	_cielos.erase(a)
