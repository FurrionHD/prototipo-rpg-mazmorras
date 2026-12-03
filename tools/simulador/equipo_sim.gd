# ============================================================
# EL EQUIPO DE LA TANDA: progresion, rareza, tirar equipo, sus textos y todos los equipos
# (tema de simulador_peleas.gd; llega a la capa por _sim)
# ============================================================
extends RefCounted

const Mod = preload("res://tools/simulador_peleas.gd")

var _sim   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_sim = capa


# piso: [nivel, habilidad del nivel, [bakeados], tier, mejoras, piezas de armadura]  (la de tabla_formulas)
# 19/11: 750 AL FINAL DE CADA NIVEL (pisos 12, 24 y 36) y 750 lo que se bakea al subir (su indicacion: "pon 750 en todos y
# asi es mejor media"; antes 700 y 800).
const PROGRESION := {
	1: [1, 50, [], 1, 0, 2],
	2: [1, 100, [], 1, 1, 5],
	6: [1, 350, [], 1, 7, 5],
	7: [1, 400, [], 2, 0, 5],
	12: [1, 750, [], 2, 7, 5],
	13: [2, 100, [750.0], 3, 0, 5],
	18: [2, 500, [750.0], 3, 7, 5],
	24: [2, 750, [750.0], 4, 7, 5],
	25: [3, 100, [750.0, 750.0], 5, 0, 5],
	31: [3, 600, [750.0, 750.0], 6, 0, 5],
	36: [3, 750, [750.0, 750.0], 6, 7, 5],
	# (23/11, el jefe: "hacer tambien prueba mas arriba del nivel 3 para tenerlo bien claro") LOS NIVELES 4 Y 5, con el
	# mismo patron que el 3, para ver la CURVA del aguante de los enemigos. Aun no hay contenido de esos pisos: salen los
	# enemigos del 1-12 con nivel 4/5, igual que el 25-36 saca los del 1-12 con nivel 3.
	37: [4, 100, [750.0, 750.0, 750.0], 7, 0, 5],
	43: [4, 600, [750.0, 750.0, 750.0], 8, 0, 5],
	48: [4, 750, [750.0, 750.0, 750.0], 8, 7, 5],
	49: [5, 100, [750.0, 750.0, 750.0, 750.0], 9, 0, 5],
	55: [5, 600, [750.0, 750.0, 750.0, 750.0], 10, 0, 5],
	60: [5, 750, [750.0, 750.0, 750.0, 750.0], 10, 7, 5],
}
# EL PERSONAJE DE REFERENCIA DE CUALQUIER PISO (19/11, lo pidio: "todos los pisos del 1 al 12, con la armadura, las armas y
# las stats que deberian llevar en ese piso"): las habilidades se interpolan en linea recta entre los pisos de PROGRESION
# (los que aprobo); el tier sube cada 6 pisos; las mejoras van de +0 a +7 dentro de cada tier (+0 +1 +3 +4 +6 +7); dos
# piezas de armadura en el piso 1 y el juego entero despues; nivel cada 12 pisos con lo bakeado de los anteriores.
func _prog(piso: int) -> Array:
	var pr: Array = _prog_750(piso)
	if is_equal_approx(_sim.personaje_sim._tope, 750.0):
		return pr
	# EL JUGADOR QUE NO VA AL ESTANDAR (21/11): todo el camino a escala (llega a _tope en vez de a 750) y guarda _tope.
	var k: float = _sim.personaje_sim._tope / 750.0
	var out: Array = pr.duplicate()
	out[1] = int(round(float(pr[1]) * k))
	out[2] = (pr[2] as Array).map(func(v): return float(v) * k)
	return out


func _prog_750(piso: int) -> Array:
	if PROGRESION.has(piso):
		return PROGRESION[piso]
	var nivel: int = 1 + (piso - 1) / Mod._TCasosSim.PISOS_NIVEL
	var claves: Array = PROGRESION.keys()
	claves.sort()
	var a: int = claves[0]
	var b: int = claves[claves.size() - 1]
	for k in claves:
		if k <= piso and int(PROGRESION[k][0]) == nivel:
			a = k
		if k >= piso and int(PROGRESION[k][0]) == nivel and b > piso and (b < piso or k < b or int(PROGRESION[b][0]) != nivel):
			b = k
	if b < piso or int(PROGRESION[b][0]) != nivel:
		b = a
	var hab: float = float(PROGRESION[a][1])
	if b != a:
		hab = lerpf(float(PROGRESION[a][1]), float(PROGRESION[b][1]), float(piso - a) / float(b - a))
	var tier: int = int(ceil(float(piso) / 6.0))
	var dentro: int = (piso - 1) % 6   # 0..5 dentro del tier
	var mejoras: int = int(round(7.0 * float(dentro) / 5.0))
	return [nivel, int(round(hab)), PROGRESION[a][2], tier, mejoras, 2 if piso == 1 else 5]


# EL EQUIPO CON SUERTE (19/11, su tabla: "dependiendo del piso... las probs que tienen de salir"; memoria
# simulador-equipo-por-piso). Cada pieza tira su RAREZA y su MEJORA en cada pelea (con la semilla de la pelea: 'repetir'
# la saca igual) y se apunta (columna 'equipo' de las P). Por la POSICION del piso dentro de su tier (1..6): equipo nuevo
# cada 6 pisos. Pesos de Comun, Poco comun, Raro, Epico, Legendario, Mitico:
const RAREZA_POSICION := {
	1: [100.0, 0.0, 0.0, 0.0, 0.0, 0.0],
	2: [80.0, 20.0, 0.0, 0.0, 0.0, 0.0],
	3: [50.0, 40.0, 10.0, 0.0, 0.0, 0.0],
	4: [20.0, 40.0, 30.0, 9.0, 1.0, 0.0],
	5: [0.0, 20.0, 40.0, 37.0, 3.0, 0.0],
	6: [0.0, 0.0, 0.0, 85.0, 13.0, 2.0],
}
# Las mejoras, de la una a la otra al azar ("entre bajo y con suerte": en el 6 de +5 a +7).
const MEJORA_POSICION := {1: [0, 0], 2: [0, 1], 3: [0, 2], 4: [1, 4], 5: [3, 6], 6: [5, 7]}
# DEL TIER 2 EN ADELANTE se repite "un poco mejor": su primer piso tira como el 2 (ya sabes hacerlo) y en cada tier un 10 %
# de cada rareza sube a la siguiente (como mucho un 20 %).
const RAREZA_ID := ["comun", "poco_comun", "raro", "epico", "legendario", "mitico", "obra_maestra", "pristino"]   # sin acentos: van a CSV
const SUBE_POR_TIER := 0.1
const SUBE_TOPE := 0.2

func _posicion_equipo(piso: int) -> int:
	var pos: int = (piso - 1) % 6 + 1
	return pos if piso <= 6 else mini(6, pos + 1)


func _pesos_rareza(piso: int) -> Array:
	var w: Array = (RAREZA_POSICION[_posicion_equipo(piso)] as Array).duplicate()
	var f: float = minf(SUBE_TOPE, SUBE_POR_TIER * float(int(ceil(float(piso) / 6.0)) - 1))
	if f > 0.0:
		for i in range(w.size() - 2, -1, -1):   # de arriba abajo: lo que sube no vuelve a subir
			var pasa: float = float(w[i]) * f
			w[i] = float(w[i]) - pasa
			w[i + 1] = float(w[i + 1]) + pasa
	return w

func _tirar_rareza(piso: int) -> int:
	var w: Array = _pesos_rareza(piso)
	if _sim.personaje_sim._equipo == "fijo":
		var mejor: int = 0
		for i in w.size():
			if float(w[i]) > float(w[mejor]):
				mejor = i
		return mejor
	var total: float = 0.0
	for x in w:
		total += float(x)
	var t: float = randf() * total
	for i in w.size():
		t -= float(w[i])
		if t <= 0.0:
			return i
	return 0


# La tirada de TODO lo que lleva puesto 'p' en esta pelea (y, en el piso 1, cuantas piezas: 1-3).
func _tirar_equipo(p: PersonajeData, piso: int) -> void:
	var juego: Dictionary = p.get_meta("armadura_entera", {})
	var lleva: Array = Mod._TPersonajeSim.SLOTS.duplicate()
	if piso == 1:
		if _sim.personaje_sim._equipo == "fijo":
			lleva = ["pecho", "manos"]
		else:
			lleva.shuffle()
			lleva = lleva.slice(0, randi_range(1, 3))
	for s in Mod._TPersonajeSim.SLOTS:
		if juego.has(s):
			p.set("equipped_" + s, juego[s] if lleva.has(s) else null)
	var mj: Array = MEJORA_POSICION[_posicion_equipo(piso)]
	for slot in p.equip_meta.keys():
		if slot in Mod._TPersonajeSim.SLOTS and not lleva.has(slot):
			continue
		var m: Dictionary = p.equip_meta[slot]
		m["rareza"] = _tirar_rareza(piso)
		var n: int = int(round((float(mj[0]) + float(mj[1])) * 0.5)) if _sim.personaje_sim._equipo == "fijo" else randi_range(int(mj[0]), int(mj[1]))
		var mejoras: Dictionary = m.get("mejoras", {})
		for k in mejoras.keys():
			mejoras[k] = n
		m["mejoras"] = mejoras


# Lo que le ha tocado, para la columna 'equipo': "main:Raro+3,casco:Epico+5,...".
func _txt_equipo(p: PersonajeData) -> String:
	if p == null:
		return ""
	var out: Array = []
	for slot in ["main", "off"] + Mod._TPersonajeSim.SLOTS:
		if slot in Mod._TPersonajeSim.SLOTS and p.get("equipped_" + slot) == null:
			continue
		if slot == "off" and p.equipped_off == null:
			continue
		if not p.equip_meta.has(slot):
			continue
		var m: Dictionary = p.equip_meta[slot]
		var n: int = 0
		for v in (m.get("mejoras", {}) as Dictionary).values():
			n = maxi(n, int(v))
		out.append("%s:%s+%d" % [slot, RAREZA_ID[int(m["rareza"])], n])
	return ",".join(out)


# TODAS LAS COMBINACIONES LEGALES de manos: las de una mano solas, dobles (si se puede) y con escudo pequeño (broquel),
# normal y grande; las de dos manos solas; arco y ballesta.
static func equipos_todos() -> Array:
	var out: Array = []
	for w in ["daga", "espada_corta", "espada_larga", "estoque", "maza_peq", "punos"]:
		out.append(w)
		var wd: WeaponData = load("res://resources/weapons/%s.tres" % w)
		if wd.puede_dual:
			out.append("%s+%s" % [w, w])
		for e in ["escudo_pequeno", "escudo_normal", "escudo_grande"]:
			out.append("%s+%s" % [w, e])
	for w in ["hacha_grande", "mandobles", "martillo_grande", "arco", "ballesta"]:
		out.append(w)
	return out


func _ver_progresion() -> void:
	for p in range(1, 37):
		print("[prog] piso %2d: %s" % [p, str(_prog(p))])
