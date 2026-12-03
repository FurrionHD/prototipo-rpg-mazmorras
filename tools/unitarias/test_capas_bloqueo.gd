extends "res://tools/unitarias/caso.gd"
# Cubre: res://scripts/core/stats_math.gd
# EL BLOQUEO EN CAPAS (30/11, idea del jefe: "las guardias como la esquiva por capas, que tener mas guardia siempre se
# note"): Defender es una capa (20 %), el escudo otra (25/30/35 % + su Refuerzo, que rinde x0,6/x1/x1,4 por tamaño) y
# cada extra otra. Total bloqueado = 1 - (1-a)(1-b)(1-c)... con techo de seguridad del 90 %. Y las FACULTADES DEL BOTON
# DEFENDER (arbol del basico del escudo): lo que va por el calculo del golpe (Cargas que anulan, Coraza por cargas, Cubrir
# al de al lado) y el arbol de los escudos (sin pisos 4 y 8: cada nivel es su nodo).

const BasicoArbol = preload("res://scripts/core/basico_arbol.gd")
const RUTAS := ["res://resources/shields/escudo_pequeno.tres", "res://resources/shields/escudo_normal.tres",
	"res://resources/shields/escudo_grande.tres"]


func test_una_capa_para_su_parte_de_lo_que_pasa() -> void:
	cerca(StatsMath.capa(0.2, 0.3), 0.44, 0.0001, "20 % y luego 30 % de lo que pasa = 44 %")
	cerca(StatsMath.capa(0.0, 0.25), 0.25, 0.0001, "sobre nada, la capa tal cual")
	cerca(StatsMath.capa(StatsMath.capa(0.2, 0.35), 0.2), 1.0 - 0.8 * 0.65 * 0.8, 0.0001, "tres capas se multiplican")
	cierto(StatsMath.capa(0.9, 0.1) > 0.9, "una capa mas SIEMPRE suma algo (sin techo que se la coma)")


func test_cada_escudo_sin_forja() -> void:
	var esperado := [0.40, 0.44, 0.48]
	for i in 3:
		var sh: ShieldData = load(RUTAS[i])
		var m: Dictionary = Upgrades.shield_mods(sh, 1.0, 0, {})
		cerca(StatsMath.capa(Game.ficha.DEFEND_BLOCK_BASE, float(m["bloqueo"])), esperado[i], 0.0001,
			"%s sin Refuerzo: %d %% al defender" % [sh.nombre, roundi(esperado[i] * 100.0)])


func test_el_refuerzo_rinde_por_tamaño() -> void:
	var subida: Array = []
	for i in 3:
		var sh: ShieldData = load(RUTAS[i])
		var sin: float = float(Upgrades.shield_mods(sh, 1.0, 0, {})["bloqueo"])
		var con: float = float(Upgrades.shield_mods(sh, 1.0, 0, {Upgrades.REFUERZO: 6})["bloqueo"])
		subida.append(con - sin)
	cerca(float(subida[0]) / float(subida[1]), 0.6, 0.0001, "el pequeño saca x0,6 del Refuerzo")
	cerca(float(subida[2]) / float(subida[1]), 1.4, 0.0001, "el grande x1,4")


func _par() -> Array:
	var a := Combatant.new("a", 1, Abilities.new(), 1000.0, 10.0, 10.0, 10.0)
	var d := Combatant.new("d", 1, Abilities.new(), 1000.0, 10.0, 10.0, 10.0)
	return [a, d]


func test_cargas_que_anulan_una_vez_y_espera() -> void:
	var d: Combatant = _par()[1]
	d.fac_escudo = {"cargas_anulan": 0.5}
	d.fac_escudo_rangos = {"cargas_anulan": 3}
	d.fac_escudo_tipo = BasicoArbol.tipo_escudo(1)
	d.defiende_boton = true
	d.fac_anula_lista = true
	cerca(d.fac_capas_golpe(true), 0.5, 0.0001, "el primer golpe se encuentra la capa del 50 %")
	cerca(d.fac_capas_golpe(true), 1.0, 0.0001, "el segundo ya no")
	igual(d.fac_anula_espera, 3, "y vuelve a estar lista en 3 turnos tuyos")
	d.fac_al_empezar_turno()
	igual(d.fac_anula_espera, 2, "cada turno tuyo, uno menos")
	cierto(not d.defiende_boton, "y lo del boton Defender se acaba al empezar tu turno")


func test_coraza_por_cargas_se_gasta() -> void:
	var d: Combatant = _par()[1]
	d.fac_escudo = {"coraza_cargas": 0.1}
	d.defiende_boton = true
	d.fac_coraza_cargas = 2
	cerca(d.fac_capas_golpe(true), 0.9, 0.0001, "primer golpe -10 %")
	cerca(d.fac_capas_golpe(true), 0.9, 0.0001, "segundo -10 %")
	cerca(d.fac_capas_golpe(true), 1.0, 0.0001, "sin cargas, nada")
	cerca(d.fac_capas_golpe(false), 1.0, 0.0001, "y sin defender con el boton, nada")


func test_cubrir_al_de_al_lado_vale_aunque_no_defienda() -> void:
	var d: Combatant = _par()[1]
	d.fac_capa_lado = 0.3
	cerca(d.fac_capas_golpe(false), 0.7, 0.0001, "la capa que te pone el compañero vale sin que tu defiendas")


func test_el_golpe_defendido_va_por_capas() -> void:
	var p: Array = _par()
	var a: Combatant = p[0]
	var d: Combatant = p[1]
	d.defend_block = 0.44
	d.bloqueo_extra = 0.5
	# lo que deja pasar (daño / daño sin mitigar), defendiendo y sin defender: el cociente es el bloqueo
	var r_lib: Dictionary = StatsMath.resolve_attack(a, d, false, -1.0, 0.0, 0.0, false)
	var r_def: Dictionary = StatsMath.resolve_attack(a, d, true, -1.0, 0.0, 0.0, false)
	var pasa_lib: float = float(r_lib["damage"]) / maxf(0.0001, float(r_lib["dmg_sin_mitigar"]))
	var pasa_def: float = float(r_def["damage"]) / maxf(0.0001, float(r_def["dmg_sin_mitigar"]))
	cierto(pasa_def > 0.0, "defendido sigue entrando algo")
	cerca(pasa_def / maxf(0.0001, pasa_lib), 0.56 * 0.5, 0.001,
		"defender con 44 % y una capa extra del 50 % deja pasar 0,56 x 0,5")


func test_los_escudos_tienen_su_arbol_sin_pisos_4_y_8() -> void:
	for t in 3:
		var tipo: int = BasicoArbol.tipo_escudo(t)
		cierto(BasicoArbol.es_escudo(tipo), "el %d es un escudo" % tipo)
		igual(BasicoArbol.facultades(tipo).size(), 4, "cada escudo, 4 facultades (2 principales y 2 comunes)")
		igual(BasicoArbol.opciones_columna(tipo, 0).size(), 2, "el primer nivel, una de las dos principales")
	var tipo_n: int = BasicoArbol.tipo_escudo(1)
	var d := {"pasos": 0, "fac": {}, "elec": []}
	igual(BasicoArbol.motivo_no_nodo(tipo_n, d, 0, "cargas_anulan", 2, 12, 999999), "",
		"el escudo no pide los pisos 4 y 8: con nivel, piso y oro, se coge")
	var d2: Dictionary = BasicoArbol.con_nodo(d, "cargas_anulan", true)
	igual(int(d2["pasos"]), 3, "cada nodo del escudo es un nivel entero")
	igual(BasicoArbol.puntos(int(d2["pasos"])), 1, "y da su punto")
	cierto(BasicoArbol.frase(tipo_n, "cargas_anulan", 5).contains("70 %"), "a rango 5, la capa del 70 %")
	cierto(not BasicoArbol.es_escudo(WeaponData.Tipo.DAGA), "una daga no es un escudo")
