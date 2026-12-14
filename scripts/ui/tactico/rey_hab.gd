# ============================================================
#  rey_hab.gd -- LAS HABILIDADES DEL REY INMORTAL EN EL MAPA (14/12/2026, memoria minotauro-mutante; numeros aprobados por el jefe)
# ============================================================
#  AbilityData.rey_hab: 1 ANILLOS, el centro (0-60 px)          carga 1 turno
#                       2 ANILLOS, el de fuera (60-130 px)      se le carga solo al soltar el centro y sale en su turno siguiente
#                       3 ESPECTROS DE TORO: 6 calles cada 60 grados, 150 px; entre calle y calle no pega; empujan (tiron)
#                       4 LANZAMIENTO CORTO: al MAS LEJANO; mientras carga el circulo le persigue hasta PERSIGUE px
#                       5 EL BASTON (su basico): una calaverita en linea, al primero que pille
#  TODO con su medida exacta (no se le suma el cuerpo: los circulos son los de la lamina) y saliendo de sus pies.
#  Y SU TURNO DESMORONADO (combatant/alma.gd): se levanta. Solo decide quien lleva la pelea; lo que se ve sale de lo que viaja
#  (lo que carga, su huella, el alma): alma_vista.gd.
extends RefCounted

enum Hab { NADA, CENTRO, ANILLO, TOROS, CAIDA, BASTON }

const _TAlma = preload("res://scripts/core/combatant/alma.gd")
const PERSIGUE := 30.0
const ALCANCE_CAIDA := 280.0
const ANCHO_CALLE := 30.0

const Pantalla = preload("res://scripts/ui/combat.gd")
var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa

var _persigue: Dictionary = {}   # quien carga la Caida -> {"presa": Combatant, "base": Vector2}


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# ------------------------------------------------------------------ LAS FORMAS (formas_golpe.forma_de)
func forma(ab: AbilityData, e: Combatant, hacia: Vector2, f):
	var pies: Vector2 = _tm.pies_de(e)
	match ab.rey_hab:
		Hab.CENTRO:
			f = CombatFormas.circulo(pies, ab.forma_radio)
		Hab.ANILLO:
			f = CombatFormas.circulo(pies, ab.forma_radio)
			f.apertura = -ab.forma_hueco   # (en un CIRCULO, la apertura NEGATIVA es su HUECO: Forma.hueco)
		Hab.TOROS:
			f = CombatFormas.linea(pies, Vector2.RIGHT, ab.forma_radio, ANCHO_CALLE)
			f.abanico = ab.lineas_abanico
			f.abanico_angulo = ab.lineas_angulo
		Hab.CAIDA:
			f = CombatFormas.circulo(pies + (hacia - pies).limit_length(ALCANCE_CAIDA), ab.forma_radio)
		Hab.BASTON:
			f.origen = pies
			f.ancho = ab.forma_ancho
			f.largo = ab.forma_radio
			# LA CALAVERITA se para en el primero que pilla: la linea acaba en el (su dibujo revienta ahi)
			for a in _pantalla._aliados_vivos():
				if _tm.cuerpo_de(a) != null and f.toca(_tm.bulto_de(a)):
					f.largo = clampf((_tm.bulto_de(a).get_center() - pies).dot(f.dir), 12.0, f.largo)
			f.radio = f.largo
			f.centro = pies + f.dir * f.largo * 0.5
	return f


# A DONDE APUNTA (ataque_enemigo.mejor_apunte): la Caida, al que este mas lejos. null = como las demas.
func apunte(e: Combatant, ab: AbilityData):
	if ab.rey_hab != Hab.CAIDA:
		return null
	var v: Combatant = _mas_lejano(e)
	return null if v == null else {"punto": _tm.pies_de(v), "n": 1, "valor": 1.0}


func _mas_lejano(e: Combatant) -> Combatant:
	var mejor: Combatant = null
	var d_m: float = -1.0
	for a in _pantalla._aliados_vivos():
		if _tm.cuerpo_de(a) == null:
			continue
		var d: float = _tm.pies_de(a).distance_to(_tm.pies_de(e))
		if d > d_m and d <= ALCANCE_CAIDA:
			mejor = a
			d_m = d
	return mejor


# ¿Le vale la pena? Los Anillos, con alguien en cualquiera de los dos; las demas, como siempre. null = no es cosa mia.
func sirve(e: Combatant, ab: AbilityData):
	if ab.rey_hab != Hab.CENTRO or ab.sigue_con == null:
		return null
	for a in _pantalla._aliados_vivos():
		if _tm.cuerpo_de(a) != null and _tm.pies_de(a).distance_to(_tm.pies_de(e)) <= ab.sigue_con.forma_radio:
			return true
	return false


# ------------------------------------------------------------------ SU TURNO
# Desmoronado: en su turno se levanta, y en eso se le va. true = ya ha jugado.
func turno(e: Combatant) -> bool:
	if e.recompone <= 0:
		return false
	_TAlma.levantar(e)
	_pantalla._set_log("💀 Los huesos de %s vuelven a su sitio: se levanta con un %d %% de su vida. Ha gastado el alma: no habrá otra vez." % [
		_pantalla._etq(e), roundi(e.alma_vuelve * 100.0)])
	_pantalla._update_hp()
	_pantalla.salidas._pausa_lectura()
	return true


# TRAS SOLTAR una habilidad que SIGUE con otra (el centro de los Anillos): esa se le queda cargando ya, en el mismo sitio.
func sigue(e: Combatant, ab: AbilityData) -> void:
	if ab.sigue_con == null or not e.is_alive() or e.recompone > 0 or _pantalla._state == _pantalla.State.FINISHED:
		return
	e.charging = ab.sigue_con
	e.charge_left = ab.sigue_con.carga_turnos
	_tm.ataque_enemigo.guardar_carga_enemigo(e, ab.sigue_con)
	_pantalla._log_extra("⚡ Se enciende el anillo de fuera: ¡dentro se está a salvo!")
	_pantalla._update_hp()


# ------------------------------------------------------------------ CADA FOTOGRAMA (solo quien lleva la pelea)
func tick() -> void:
	if _pantalla._espejo:
		return
	for e in _pantalla._enemies:
		if e.alma_max <= 0.0:
			continue
		# SE ACABA DE DESMORONAR: lo que estuviera cargando se pierde (y su huella).
		if e.recompone > 0 and (e.charging != null or _tm.ataque_enemigo.tiene_carga(e)):
			e.charging = null
			e.charge_left = 0
			_tm.ataque_enemigo.olvidar_carga(e)
		_perseguir(e)


# EL CIRCULO DE LA CAIDA va detras de su presa, sin pasar de PERSIGUE px de donde la marco.
func _perseguir(e: Combatant) -> void:
	var d: Array = _tm.caidos._cargas.get(e, [])
	if e.charging == null or e.charging.rey_hab != Hab.CAIDA or d.size() < 3 or d[2] == null:
		_persigue.erase(e)
		return
	var f = d[2]
	if not _persigue.has(e):
		_persigue[e] = {"presa": _mas_lejano(e), "base": f.centro}
	var s: Dictionary = _persigue[e]
	var presa: Combatant = s["presa"]
	if presa == null or not presa.is_alive() or _tm.cuerpo_de(presa) == null:
		return
	var nuevo: Vector2 = s["base"] + (_tm.pies_de(presa) - (s["base"] as Vector2)).limit_length(PERSIGUE)
	if nuevo.distance_to(f.centro) < 1.0:
		return
	f.centro = nuevo
	d[1] = nuevo
	_tm.huellas_red._anotar_huella_red(e, _tm._THuellasRed.CLASE_CARGA, f, 0.0)   # (la de la arena es esta misma forma)


func olvidar() -> void:
	_persigue.clear()
