# ============================================================
# EL AGUANTE: maximo, el de cada uno, el de los compañeros, agotados y el del grupo
# (tema de player.gd; llega a la capa por _jug)
# ============================================================
extends RefCounted


var _jug   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_jug = capa


# Aguante maximo segun la Resistencia y la Agilidad. Usa lo CONSOLIDADO (lo del ultimo altar), no
# el total oculto: ese crece con CADA golpe (Game.excelia.ganar escribe en ability_internal), asi que el
# aguante maximo subia en vivo mientras el resto de stats esperaba al altar —una incoherencia que
# se veia jugando—. El consolidado tampoco se desploma al subir de nivel (a diferencia del visible),
# asi que crece solo al descansar sin caer a base_stamina en cada ascenso. Ver Game.excelia.stat_consolidado.
func _calc_max_aguante(pj: PersonajeData = null) -> float:
	return Game.excelia.max_aguante_de(pj)


# El aguante ACTUAL de un companero, concretando el -1 (= "nunca ha corrido" -> lleno).
func _aguante_de(pj: PersonajeData) -> float:
	var maxi_: float = _calc_max_aguante(pj)
	return maxi_ if pj.stamina < 0.0 else clampf(pj.stamina, 0.0, maxi_)


# ============================================================
#  AGUANTE DEL GRUPO
#  Correr lo pagan TODOS: el grupo corre junto, asi que el aguante baja en las tres barras a la
#  vez. Y el grupo va al paso del MAS CANSADO: si CUALQUIERA se agota, nadie corre hasta que se
#  recupere (ver _pj_agotado). Eso hace que la Resistencia de todo el mundo importe y que
#  meter en el equipo a uno que no aguanta tenga un coste de verdad.
#
#  Este aguante es la MISMA barra que la energia con la que entras al combate (el que llega
#  agotado actua lento las primeras acciones). Correr antes de pelear se paga: es la decision.
# ============================================================

# Gasta o repone aguante a los COMPANEROS (el del lider lo lleva current_stamina, aparte, porque
# es el que pinta la barra grande y el que ya existia).
func _tick_aguante_companeros(delta: float, corriendo: bool) -> void:
	for pj in Game.grupo.companeros():
		var maxi_: float = _calc_max_aguante(pj)
		var actual: float = _aguante_de(pj)
		if corriendo:
			actual = maxf(0.0, actual - _jug.run_drain * delta)
		else:
			actual = minf(maxi_, actual + _jug._regen_actual * delta)
		pj.stamina = actual


# QUIEN del equipo (tu incluido) esta sin fuelle y MAS frena al grupo; null si nadie lo esta. Un
# companero se considera agotado por debajo del mismo umbral de recuperacion que tu: se queda tirado
# hasta recuperar la mitad, o si no bastaria con soltar Shift un instante para volver a correr con
# el a cero.
# Devuelve al agotado de MENOS Agilidad porque el grupo va al paso del mas lento: si se arrastran
# dos, manda el peor. Y devuelve la FICHA (no un bool) porque el que frena decide tambien CUANTO se
# frena el grupo: su Agilidad es la que multiplica la velocidad (ver _physics_process).
func _pj_agotado() -> PersonajeData:
	var peor: PersonajeData = null
	# Con la CONSOLIDADA (y su plato), que es la misma que luego decide CUANTO se frena el grupo en
	# Game.excelia.agilidad_speed_mult. Con la interna, el que mandaba aqui no era siempre el que mas frena.
	var peor_agi: float = 0.0
	if _jug._exhausted:
		peor = _jug._pj_actual
		peor_agi = Game.excelia.stat_consolidado_eff("agilidad", _jug._pj_actual)
	for pj in Game.grupo.companeros():
		var maxi_: float = _calc_max_aguante(pj)
		if _aguante_de(pj) <= 0.0:
			pj.set_meta("sin_fuelle", true)
		elif _aguante_de(pj) >= maxi_ * _jug.exhausted_recover_ratio:
			pj.set_meta("sin_fuelle", false)
		if not bool(pj.get_meta("sin_fuelle", true)):   # sin marca aqui = recien cargado y a medio recuperar
			continue
		var agi: float = Game.excelia.stat_consolidado_eff("agilidad", pj)
		if peor == null or agi < peor_agi:
			peor = pj
			peor_agi = agi
	return peor

# Recalcula el aguante maximo por si las stats cambiaron (panel DEBUG, tecla U, subida en
# el hogar...). Si la barra estaba llena, la mantiene llena; si no, respeta lo que quede.
func _actualizar_max_aguante() -> void:
	var nuevo: float = _calc_max_aguante()
	if is_equal_approx(nuevo, _jug.max_stamina):
		return
	var estaba_llena: bool = _jug.current_stamina >= _jug.max_stamina - 0.01
	_jug.max_stamina = nuevo
	_jug.current_stamina = _jug.max_stamina if estaba_llena else minf(_jug.current_stamina, _jug.max_stamina)
