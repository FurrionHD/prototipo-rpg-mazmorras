# ============================================================
# LO QUE HACEN EN LA PELEA LOS NODOS DE LA LUZ RESTAURADORA (06/12, memoria arboles-magia-luz-restauradora): la cura en area
# que se reparte entre todos y sale de ti. Lo llama nodos_magia (destinos_cura, tras_cura, tras_cura_grupo); los campos, en
# campos_arbol.gd. Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const _TZonas = preload("res://scripts/ui/tactico/zonas_jugador.gd")

var _pantalla: Pantalla


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# AL MAS HERIDO: 'out' = [[c, mult], ...] de los que cura (mult 1 = su parte igual). Con cura_reparto_herido el reparto
# pesa por lo que le falta de vida a cada uno, sin cambiar lo que cura EN TOTAL (la suma de los mult se queda igual).
func reparto(spell: SpellData, out: Array) -> Array:
	if spell.cura_reparto_herido <= 0.0 or out.size() < 2:
		return out
	var pesos: Array = []
	var suma: float = 0.0
	for par in out:
		var c: Combatant = par[0]
		var falta: float = 1.0 - clampf(c.current_hp / maxf(1.0, c.max_hp), 0.0, 1.0)
		var w: float = 1.0 + spell.cura_reparto_herido * falta
		pesos.append(w)
		suma += w
	var total: float = 0.0
	for par in out:
		total += float(par[1])
	for i in out.size():
		out[i][1] = total * float(pesos[i]) / maxf(suma, 0.001)
	return out


# AMPARO sin regeneracion (la Luz no la deja): al que estaba por debajo de cura_limite_vida, Baluarte cura_limite_turnos.
# (Con regeneracion lo hace nodos_magia.tras_cura, como el Al limite del Vendaje.)
func tras_cura(spell: SpellData, c: Combatant, vida_antes: float, entera: float = 0.0) -> void:
	apuntar_cura(spell, c, entera)
	if spell.cura_limite <= 0.0 or spell.cura_regen_turnos > 0 or spell.cura_limite_turnos <= 0:
		return
	if vida_antes < spell.cura_limite_vida:
		c.apply_status(StatusEffects.Id.BALUARTE, spell.cura_limite_turnos, -1.0, 1, false, -1, 1.0 + spell.cura_limite)
		_pantalla._log_extra("🛡 %s estaba al límite: la luz le ampara (Baluarte)." % c.nombre)


# Una vez por lanzamiento, despues de curar a todos. DESLUMBRA: Ceguera a los enemigos dentro del circulo (con su
# resistencia y su inmunidad, como cualquier estado de una magia).
func tras_cura_grupo(spell: SpellData) -> void:
	if spell.cura_queda_turnos > 0:
		_poner_zona(spell)
	if spell.ciega_prob <= 0.0:
		return
	var yo: Combatant = _pantalla._player
	var tm = _pantalla.turno_mapa
	if yo == null or tm == null or tm.cuerpo_de(yo) == null:
		return
	var circulo = CombatFormas.circulo(tm.pies_de(yo), spell.forma_radio)
	var CEG: int = StatusEffects.Id.CEGUERA
	for e in _pantalla._vivos():
		var en: Combatant = e
		if tm.cuerpo_de(en) == null or not circulo.toca(tm.bulto_de(en)) or en.es_inmune(CEG):
			continue
		var p: float = StatusEffects.prob_final(spell.ciega_prob, yo, en, CEG)
		if randf() < p:
			en.apply_status(CEG)
			_pantalla._log_extra("☀ La luz deslumbra a %s." % _pantalla._etq(en))


# ------------------------------------------------------------
#  LUZ QUE SE QUEDA: el circulo se queda en el suelo cura_queda_turnos (turnos de quien la lanzo: se seca en los suyos,
#  como las zonas grandes del jugador). A los tuyos que EMPIECEN su turno dentro, cura_queda_pct de lo que les curo.
#  Va en las zonas del jugador (charcos: viaja por red como ellas) con su dibujo (estilo 15: luz_queda.gd).
# ------------------------------------------------------------
const ESTILO_LUZ := 15.0
var _curados: Dictionary = {}   # Combatant -> lo que le curo (entero) en ESTE lanzamiento


# Lo que le curo a 'c' este lanzamiento (nodos_magia.tras_cura).
func apuntar_cura(spell: SpellData, c: Combatant, entera: float) -> void:
	if spell.cura_queda_turnos > 0:
		_curados[c] = entera


func _poner_zona(spell: SpellData) -> void:
	var yo: Combatant = _pantalla._player
	var tm = _pantalla.turno_mapa
	if _pantalla._espejo or yo == null or tm == null or tm.cuerpo_de(yo) == null:
		_curados.clear()
		return
	var fc = CombatFormas.circulo(tm.pies_de(yo), spell.forma_radio)
	fc.apertura = ESTILO_LUZ
	var clave: String = tm.charcos.clave_charco(tm.charcos.CLASE_SAVIA, tm.huellas_red._cod(yo)) + "_luz"
	tm.charcos._quitar_pieza(clave)   # (13/12) la de antes, fuera: la nueva, en su sitio
	var clase: int = _TZonas.clase(tm, yo)
	# 'ab' vacia: las zonas del jugador la leen (la nube de humo, su nube_estado) y asi no hace nada que no sea suyo.
	tm._charcos[clave] = {"dueno": yo, "f": fc, "turnos": spell.cura_queda_turnos, "max": spell.cura_queda_turnos,
		"ab": AbilityData.new(), "clase": clase, "jugador": true, "grande": "luz", "cura": _curados.duplicate(),
		"pct": spell.cura_queda_pct, "elem": int(spell.elemento)}
	_curados.clear()
	tm.huellas_red._anotar_huella_red(yo, clase, fc, 1.0)
	tm.charcos_vista._charco_visible(clave, fc, 1.0, yo)


# Al empezar 'c' su turno (turno_jugador): si esta dentro de una Luz que se queda, se cura.
func zona_empezar_turno(c: Combatant) -> void:
	var tm = _pantalla.turno_mapa
	if _pantalla._espejo or c == null or not c.is_alive() or tm == null or tm.cuerpo_de(c) == null:
		return
	for clave in tm._charcos.keys():
		var ch: Dictionary = tm._charcos.get(clave, {})
		if ch.is_empty() or String(ch.get("grande", "")) != "luz" or not (ch["f"]).toca(tm.bulto_de(c)):
			continue
		var curas: Dictionary = ch["cura"]
		var base: float = float(curas.get(c, 0.0))
		if base <= 0.0 and not curas.is_empty():   # no estaba al lanzarla: lo que les toco de media
			for v in curas.values():
				base += float(v)
			base /= float(curas.size())
		var cura: float = base * float(ch["pct"])
		if cura <= 0.0:
			continue
		var antes: float = c.current_hp
		c.heal(cura)
		var pedida: float = cura * c.status_heal_recv_mult()
		var dueno: Combatant = ch["dueno"]
		_pantalla.efectos._fx_golpe(dueno, c, -pedida, false, false, int(ch.get("elem", 0)), CombatFX.Estilo.CURACION_LUZ, 1.5, false)
		_pantalla._log_extra("✨ La luz que se queda cura a %s (+%s)." % [c.nombre, _pantalla._n(c.current_hp - antes)])
	if _pantalla._fx != null and not _pantalla._fx.ocupada() and not _pantalla._fx._cola.is_empty():
		_pantalla._fx.arrancar_cola()
		_pantalla.espejo.impactos_red._soltar_impactos_red()


# ------------------------------------------------------------
#  ESCUDO DE LUZ: lo que SOBRA de la cura (lo que pasa de su vida maxima) se queda como escudo, sumando, hasta
#  cura_escudo_tope de su vida maxima. Va en la capa del escudo de agua (absorbe, barra, red; escudo_luz lo marca: halo y
#  alas). Si ya lleva un escudo de agua o de la Jaula MAYOR, se queda ese (no se suman, como la Jaula).
# ------------------------------------------------------------
func escudo(spell: SpellData, c: Combatant, sobra: float) -> void:
	if spell.cura_escudo_tope <= 0.0 or sobra <= 0.0 or c == null or not c.is_alive():
		return
	var tope: float = c.max_hp * spell.cura_escudo_tope
	var ya: float = c.runa_escudo_agua if c.escudo_luz else 0.0
	var nuevo: float = minf(ya + sobra, tope)
	if nuevo <= ya + 0.01 or (not c.escudo_luz and c.runa_escudo_agua >= nuevo):
		return
	c.runa_escudo_agua = nuevo
	c.runa_escudo_max = tope
	c.escudo_luz = true
	preload("res://scripts/ui/magia/nodos_mantos.gd").marcar_escudo(c, Elementos.Elemento.LUZ)
	c.runa_agua_rota = false
	_pantalla._log_extra("✨ La luz que le sobra a %s se le queda encima: escudo de %s." % [c.nombre, _pantalla._n(nuevo)])
