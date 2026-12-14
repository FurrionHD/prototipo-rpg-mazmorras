# ============================================================
#  muros_hab.gd -- LAS HABILIDADES DEL SEÑOR DEL LABERINTO (14/12/2026; memoria minotauro-mutante)
# ============================================================
#  Lo que pone muros (muros.gd los guarda, los cuenta y los manda a los jugadores; muros_vista.gd los dibuja):
#    1 LA ENCERRONA: anillo de 8 trozos (entidades, 4 % de su vida cada uno) alrededor suyo y del mas cercano. 3 turnos.
#    2 LOS PASILLOS: dos muros paralelos de 160 px que le cruzan, hacia el mas cercano. No se rompen. 3 turnos.
#    3 PISOTON DE PIEDRA: pinchos en el nucleo (lo pega la ficha: nucleo 40 x1,7, hasta 70 x1,2) y, EN CAMPO ABIERTO,
#      un anillo de LOSAS bajas con 3 HUECOS mirando a los 3 mas cercanos (2 turnos). Dentro de su Encerrona o de su
#      Pasillo, solo pinchos; y nunca losas encima ni pegadas a un muro.
#    4 PISOTON ENCAUZADO: dentro de su Pasillo y sin nadie a su alcance, el Pisoton sale por las DOS BOCAS (rectangulo
#      a lo largo del pasillo, 160 px a cada lado, x1,2). Y no se sale del pasillo: anda por dentro hacia su presa.
#    MURO QUE PARA (su pasiva, Combatant.muro_para): la magia o la flecha que le llega la para un muro entero que brota
#      delante (1 vez cada 3 turnos suyos).
#  Solo decide quien lleva la pelea; los muros viajan por red y el golpe encauzado es una huella como otra.
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const _TMuros = preload("res://scripts/ui/tactico/muros.gd")
const ENCAUZADO: AbilityData = preload("res://resources/abilities/senor_pisoton_encauzado.tres")

enum Hab { NADA, ENCERRONA, PASILLOS, PISOTON, ENCAUZADO }

const TURNOS_MURO := 3
const ALCANCE_ENCERRONA := 200.0   # la usa si tiene a alguien a esto de sus pies
const ALCANCE_PASILLOS := 260.0
const LARGO_PASILLO := 160.0
const SEPARA_PASILLO := 40.0       # de su linea a cada muro (el pasillo mide el doble)
const GRUESO_PASILLO := 14.0
const LARGO_ENCAUZADO := 160.0     # a cada lado, por las dos bocas
const RADIO_LOSAS := 76.0          # (66 px de la lamina x1,15)
const PUESTOS_LOSAS := 30
const HUECO_PUESTOS := 3           # cada hueco son 3 puestos
const GRUESO_LOSA := 10.0
const TURNOS_LOSAS := 2
const RADIO_PINCHOS := 40.0
const CADA_PARA := 3               # turnos suyos entre un Muro que para y el siguiente
const LARGO_PARA := 46.0           # (40 px de la lamina x1,15)
const GRUESO_PARA := 12.0

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa

var _pasillos: Dictionary = {}   # Combatant -> {ids, centro, dir}
var _para_espera: Dictionary = {}   # Combatant -> turnos suyos que le faltan para volver a parar
var _para_frame: Dictionary = {}    # Combatant -> fotograma en que paro (los demas golpes de ESE hechizo tambien)
var _pinchos: Array = []            # ids de los pinchos del ultimo Pisoton


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# ------------------------------------------------------------------ LA IA
# ¿Le sirve ahora? (sirve_en_mapa pregunta aqui por la Encerrona y los Pasillos; los Pisotones van por su huella).
func sirve(e: Combatant, ab: AbilityData) -> bool:
	var cerca: Combatant = _mas_cercano(e)
	if cerca == null:
		return false
	var d: float = _tm.pies_de(cerca).distance_to(_tm.pies_de(e))
	match ab.muro_hab:
		Hab.ENCERRONA:
			return d <= ALCANCE_ENCERRONA and not _tiene_encerrona(e)
		Hab.PASILLOS:
			return d <= ALCANCE_PASILLOS and not en_su_pasillo(e) and not _pasillos.has(e)
	return true


# EL PISOTON DENTRO DE SU PASILLO, sin nadie a su alcance: sale por las bocas (la otra ficha; la de siempre se enfria).
# 'enfriar' = de verdad la usa (la IA solo pregunta: sin enfriar).
func sustituir(e: Combatant, ab: AbilityData, enfriar: bool = true) -> AbilityData:
	if ab == null or ab.muro_hab != Hab.PISOTON or not en_su_pasillo(e):
		return ab
	if int(_tm.ataque_enemigo.mejor_apunte(e, ab)["n"]) > 0:
		return ab
	if enfriar:
		e.start_cooldown(ab)
	return ENCAUZADO


# Lo que hace al usarla. true = ya esta (no pega: Encerrona y Pasillos); false = sigue el golpe de su ficha.
func usar(e: Combatant, ab: AbilityData) -> bool:
	if ab == null or ab.muro_hab == Hab.NADA or _pantalla._espejo or _tm.cuerpo_de(e) == null:
		return false
	match ab.muro_hab:
		Hab.ENCERRONA:
			e.start_cooldown(ab)
			var n: int = _tm.muros.poner_encerrona(e, TURNOS_MURO)
			_gesto(e, ab)
			_pantalla._set_log("🧱 %s alza %d trozos de muro alrededor: ¡La encerrona!" % [_pantalla._etq(e), n])
			_pantalla.salidas._pausa_lectura()
			return true
		Hab.PASILLOS:
			e.start_cooldown(ab)
			_poner_pasillos(e)
			_gesto(e, ab)
			_pantalla._set_log("🧱 %s levanta dos muros que no se rompen: Los pasillos." % _pantalla._etq(e))
			_pantalla.salidas._pausa_lectura()
			return true
		Hab.PISOTON:
			_poner_pinchos(e)
			if not en_su_pasillo(e) and not _dentro_de_su_encerrona(e):
				_poner_losas(e)
	return false


# LA ENCAUZADA: un rectangulo a lo largo de su pasillo, centrado en sus pies (formas_golpe.forma_de pregunta aqui).
func forma_encauzada(e: Combatant):
	var p: Dictionary = _pasillos.get(e, {})
	var dir: Vector2 = p.get("dir", Vector2.RIGHT)
	var ancho: float = SEPARA_PASILLO * 2.0 - GRUESO_PASILLO
	return CombatFormas.rectangulo(_tm.pies_de(e), Vector2(LARGO_ENCAUZADO * 2.0, ancho), dir)


# ¿Puede ir de donde esta a 'pies_nuevos'? Dentro de su Pasillo no se sale (_puede_estar pregunta aqui).
func no_sale(c: Combatant, pies_nuevos: Vector2) -> bool:
	if not _pasillos.has(c) or not en_su_pasillo(c):
		return true
	return _dentro_pasillo(c, pies_nuevos)


# ------------------------------------------------------------------ SUS PASILLOS
func en_su_pasillo(e: Combatant) -> bool:
	if not _pasillos.has(e):
		return false
	for id in _pasillos[e]["ids"]:
		if not _tm.muros.lista.has(id):
			_pasillos.erase(e)   # ya cayeron
			return false
	return _tm.cuerpo_de(e) != null and _dentro_pasillo(e, _tm.pies_de(e))


func _dentro_pasillo(e: Combatant, p: Vector2) -> bool:
	var ps: Dictionary = _pasillos[e]
	var dir: Vector2 = ps["dir"]
	var v: Vector2 = p - (ps["centro"] as Vector2)
	return absf(v.dot(dir)) <= LARGO_PASILLO * 0.5 and absf(v.dot(dir.orthogonal())) < float(ps["separa"])


func _poner_pasillos(e: Combatant) -> void:
	var pd: Vector2 = _tm.pies_de(e)
	var cerca: Combatant = _mas_cercano(e)
	var hacia: Vector2 = Vector2.RIGHT if cerca == null else _tm.pies_de(cerca) - pd
	# a lo largo de una de las 8 direcciones: la mas cercana a su presa
	var dir: Vector2 = Vector2.from_angle(roundf(hacia.angle() / (PI / 4.0)) * (PI / 4.0))
	var r: Rect2 = _tm.bulto_de(e)
	var separa: float = maxf(SEPARA_PASILLO, maxf(r.size.x, r.size.y) * 0.5 + GRUESO_PASILLO * 0.5 + 4.0)
	var ids: Array = []
	for lado in [-1.0, 1.0]:
		var off: Vector2 = dir.orthogonal() * separa * lado
		ids.append(_tm.muros.poner(pd + off - dir * LARGO_PASILLO * 0.5, pd + off + dir * LARGO_PASILLO * 0.5,
			GRUESO_PASILLO, true, TURNOS_MURO, e))
	_pasillos[e] = {"ids": ids, "centro": pd, "dir": dir, "separa": separa - GRUESO_PASILLO * 0.5}


# ------------------------------------------------------------------ EL PISOTON DE PIEDRA
# Los pinchos salen con el golpe y se hunden al empezar el turno siguiente (de quien sea): al_empezar_turno.
func _poner_pinchos(e: Combatant) -> void:
	var pd: Vector2 = _tm.pies_de(e)
	_pinchos.append(_tm.muros.poner(pd, pd + Vector2(RADIO_PINCHOS, 0.0), 0.0, false, 0, e, null, _TMuros.Tipo.PINCHOS))


func al_empezar_turno() -> void:
	if _pantalla._espejo:
		return
	for id in _pinchos:
		_tm.muros.quitar(id)
	_pinchos.clear()


# El anillo de losas con 3 huecos mirando a los 3 mas cercanos (si hay menos, los demas repartidos).
func _poner_losas(e: Combatant) -> void:
	var pd: Vector2 = _tm.pies_de(e)
	var vivos: Array = _pantalla._aliados_vivos().filter(func(a): return _tm.cuerpo_de(a) != null)
	vivos.sort_custom(func(x, y): return _tm.pies_de(x).distance_squared_to(pd) < _tm.pies_de(y).distance_squared_to(pd))
	# Siempre 3 huecos SEPARADOS: los que miran a los mas cercanos y, si caen juntos (el grupo apiñado), el que sobra a
	# otro lado del anillo (a 120 grados del primero).
	var candidatos: Array = []
	for a in vivos.slice(0, 3):
		candidatos.append((_tm.pies_de(a) - pd).angle())
	var base: float = candidatos[0] if not candidatos.is_empty() else 0.0
	candidatos += [base + TAU / 3.0, base + TAU * 2.0 / 3.0, base + TAU / 6.0, base - TAU / 6.0, base + PI]
	var angulos: Array = []
	for c in candidatos:
		if angulos.size() < 3 and angulos.all(func(x): return absf(angle_difference(x, c)) > TAU / PUESTOS_LOSAS * (HUECO_PUESTOS + 1)):
			angulos.append(c)
	var huecos: Dictionary = {}
	for ang in angulos:
		var k0: int = roundi(posmod(ang, TAU) / TAU * PUESTOS_LOSAS)
		for j in range(-(HUECO_PUESTOS / 2), HUECO_PUESTOS - HUECO_PUESTOS / 2):
			huecos[posmod(k0 + j, PUESTOS_LOSAS)] = true
	var caben: Array = []
	for k in PUESTOS_LOSAS:
		if huecos.has(k):
			continue
		var a: Vector2 = pd + Vector2.from_angle(TAU * (k - 0.5) / PUESTOS_LOSAS) * RADIO_LOSAS
		var b: Vector2 = pd + Vector2.from_angle(TAU * (k + 0.5) / PUESTOS_LOSAS) * RADIO_LOSAS
		if _losa_cabe(a, b):
			caben.append([a, b])
	# (se ponen al final: si no, cada losa chocaba con la de al lado)
	for ab in caben:
		_tm.muros.poner(ab[0], ab[1], GRUESO_LOSA, false, TURNOS_LOSAS, e)


# Ni encima ni pegada a otro muro, ni encima de nadie, ni fuera de la arena.
func _losa_cabe(a: Vector2, b: Vector2) -> bool:
	if not _tm._en_arena((a + b) * 0.5):
		return false
	for id in _tm.muros.lista:
		var m: Dictionary = _tm.muros.lista[id]
		if int(m["tipo"]) == _TMuros.Tipo.PINCHOS:
			continue
		if _TMuros._dist_seg_seg(a, b, m["a"], m["b"]) < (float(m["grueso"]) + GRUESO_LOSA) * 0.5 + 8.0:
			return false
	for c in _pantalla._aliados + _pantalla._enemies:
		if c.is_alive() and _tm.cuerpo_de(c) != null and not c.es_muro \
				and _TMuros._dist_rect_seg(_tm.bulto_de(c), a, b) < GRUESO_LOSA * 0.5 + 1.0:
			return false
	return true


# ------------------------------------------------------------------ MURO QUE PARA
# El golpe de magia o de flecha que le llega a 'obj' (de 'quien'): x0 si se lo para un muro, x1 si no.
# 'cuenta' = este golpe es de los que para (magia o a distancia).
func mult_para(obj: Combatant, quien: Combatant, cuenta: bool = true) -> float:
	if not cuenta or obj == null or obj.muro_para <= 0.0 or _pantalla._espejo or not obj.is_alive():
		return 1.0
	if int(_para_frame.get(obj, -1)) == Engine.get_process_frames():
		return 0.0   # el resto de ESE hechizo tambien se lo come el muro
	if int(_para_espera.get(obj, 0)) > 0 or randf() >= obj.muro_para:
		return 1.0
	_para_espera[obj] = CADA_PARA
	_para_frame[obj] = Engine.get_process_frames()
	_poner_para(obj, quien)
	_pantalla._log_extra("🧱 ¡Un muro brota delante de %s y se come el golpe entero! (Muro que para)" % _pantalla._etq(obj))
	return 0.0


func _poner_para(obj: Combatant, quien: Combatant) -> void:
	if _tm.cuerpo_de(obj) == null:
		return
	var po: Vector2 = _tm.pies_de(obj)
	var hacia: Vector2 = Vector2.DOWN
	if quien != null and _tm.cuerpo_de(quien) != null and _tm.pies_de(quien).distance_to(po) > 1.0:
		hacia = (_tm.pies_de(quien) - po).normalized()
	var medio: Vector2 = po + hacia * (_tm.radio_pisa(obj) + GRUESO_PARA)
	var lado: Vector2 = hacia.orthogonal() * LARGO_PARA * 0.5
	_tm.muros.poner(medio - lado, medio + lado, GRUESO_PARA, true, 1, obj, null, _TMuros.Tipo.PARA)


# Al empezar su turno (muros.turno_de).
func turno_de(c: Combatant) -> void:
	if int(_para_espera.get(c, 0)) > 0:
		_para_espera[c] = int(_para_espera[c]) - 1


func olvidar() -> void:
	_pasillos.clear()
	_para_espera.clear()
	_para_frame.clear()
	_pinchos.clear()


# ------------------------------------------------------------------ AYUDAS
func _mas_cercano(e: Combatant) -> Combatant:
	var pd: Vector2 = _tm.pies_de(e)
	var mejor: Combatant = null
	for a in _pantalla._aliados_vivos():
		if _tm.cuerpo_de(a) != null and (mejor == null or _tm.pies_de(a).distance_to(pd) < _tm.pies_de(mejor).distance_to(pd)):
			mejor = a
	return mejor


func _tiene_encerrona(e: Combatant) -> bool:
	for id in _tm.muros.lista:
		var m: Dictionary = _tm.muros.lista[id]
		if m["dueno"] == e and m["entidad"] != null:
			return true
	return false


# Dentro del anillo de SU Encerrona (el centro, la media de los trozos que quedan).
func _dentro_de_su_encerrona(e: Combatant) -> bool:
	var suma := Vector2.ZERO
	var n: int = 0
	for id in _tm.muros.lista:
		var m: Dictionary = _tm.muros.lista[id]
		if m["dueno"] == e and m["entidad"] != null:
			suma += ((m["a"] as Vector2) + (m["b"] as Vector2)) * 0.5
			n += 1
	if n == 0:
		return false
	return _tm.pies_de(e).distance_to(suma / float(n)) < _TMuros.RADIO_ENCERRONA


func _gesto(e: Combatant, ab: AbilityData) -> void:
	_pantalla.efectos._fx_golpe(e, e, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.MELEE, 1.0,
		true, "", AbilityData.Gesto.AUTO, ab)
