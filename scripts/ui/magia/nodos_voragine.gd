# ============================================================
# LO QUE HACEN LOS NODOS DE LA VORAGINE DE SOMBRA (11/12; campos en scripts/items/magia/campos_epicas.gd, memoria
# arboles-magia-voragine). Lo llaman con una linea:
#   pedir_salida()  combat_magia._elegir_hechizo: DOS POZOS pide el segundo clic (el pozo de salida)
#   a_la_red() / de_la_red()  el pozo de salida viaja con la peticion del espejo a quien lleva la pelea
#   mult()          nodos_magia.mult_golpe: los golpes de mas (Ni el nombre, Escupe, el pozo que se queda) pegan su parte
#   traga_escudos() golpes_magia, antes del take_damage: SE TRAGA LOS ESCUDOS (los gasta al doble)
#   tras_golpe()    nodos_magia.tras_golpe: SIN FUERZA (el Debil quita mas Ataque)
#   tras_hechizo()  nodos_magia.tras_hechizo: Ni el nombre, Escupe, salir por el otro pozo y guardar el pozo que se queda
#   empieza_turno() turno_jugador: el POZO QUE SE QUEDA vuelve a tirar. true si ya no queda nadie.
#   despues()       tirones._despues: al acabar el tiron, sale por el pozo de salida y/o lo escupe
# El Pozo estrecho, el Remolino ancho, Mas vueltas y el Silencio van con campos que ya existian.
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const HUECO_SALIDA := 22.0   # lo que se separan los que salen por el pozo de salida (no salen todos encima)

var _pantalla: Pantalla
var _mag:
	get: return _pantalla.magia
var _salidas: Dictionary = {}   # Combatant (quien lo lanza) -> Vector2: el pozo de salida que apunto (DOS POZOS)
var _recien: Combatant = null   # acaba de elegir la salida: el siguiente _elegir_hechizo ya no la pide
var _pozos: Dictionary = {}     # Combatant -> {spell, punto, salida, turnos}: el POZO QUE SE QUEDA
var _extra: float = 0.0         # > 0: es un golpe de mas (pega esto de un golpe y no deja nada detras)


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# ------------------------------------------------------------ DOS POZOS: el segundo clic
# true = se queda eligiendo la salida (al elegirla vuelve a 'elegir' con lo mismo).
func pedir_salida(spell: SpellData, aliado: Combatant, punto: Variant, elegir: Callable) -> bool:
	var yo: Combatant = _pantalla._player
	if spell == null or not spell.dos_pozos or not (punto is Vector2) or _pantalla.turno_mapa == null:
		return false
	if _recien == yo:
		_recien = null
		return false
	_salidas.erase(yo)
	_pantalla.submenus._ocultar_cajas()
	_pantalla._set_log("🌀 Elige dónde se abre el pozo de SALIDA: por ahí saldrán los que se trague.", "a")
	_pantalla.turno_mapa.hechizos_mapa.apuntar_sitio(spell, yo, func(p: Vector2) -> void:
		_salidas[yo] = p
		_recien = yo
		elegir.call(spell, aliado, punto))
	return true


func a_la_red(resp: Dictionary) -> void:
	var s = _salidas.get(_pantalla._player)
	if s is Vector2:
		resp["salida"] = [(s as Vector2).x, (s as Vector2).y]


func de_la_red(quien: Combatant, accion: Dictionary) -> void:
	var s: Array = accion.get("salida", [])
	if quien != null and s.size() >= 2:
		_salidas[quien] = Vector2(float(s[0]), float(s[1]))


# ------------------------------------------------------------ AL PEGAR
func mult(_spell: SpellData, _o: Combatant) -> float:
	return _extra if _extra > 0.0 else 1.0


# SE TRAGA LOS ESCUDOS: cada punto de daño se lleva DOS de escudo (el de agua, la jaula, la luz, el del Manto y la costra).
func traga_escudos(spell: SpellData, o: Combatant, dmg: float) -> float:
	if not spell.traga_escudos or o == null or dmg <= 0.0:
		return dmg
	for campo in [&"runa_escudo_agua", &"costra"]:
		var e: float = float(o.get(campo))
		if e > 0.0 and dmg > 0.0:
			var come: float = minf(dmg, e * 0.5)
			o.set(campo, maxf(0.0, e - come * 2.0))
			dmg -= come
	return dmg


# SIN FUERZA: el Debil que acaba de poner (o que ya tenia) quita mas Ataque.
func tras_golpe(spell: SpellData, o: Combatant) -> void:
	if spell.vor_debil <= 0.0 or o == null:
		return
	var inst = o.get_status(StatusEffects.Id.DEBIL)
	if inst != null:
		inst.extras["m_atk_mult"] = minf(float(inst.extras.get("m_atk_mult", 1.0)), 1.0 - spell.vor_debil)


# ------------------------------------------------------------ AL ACABAR
func tras_hechizo(spell: SpellData, obj: Combatant, tocados: Array, punto: Variant, en_mapa: bool) -> void:
	var yo: Combatant = _mag._lanza()
	if _extra > 0.0 or not en_mapa or not (punto is Vector2) or yo == null or spell.forma_atrae <= 0.0:
		return
	var salida = _salidas.get(yo) if spell.dos_pozos else null
	_salidas.erase(yo)
	# NI EL NOMBRE: si se ha tragado a alguien, crece y da un tiron-golpe mas a los que quedan.
	if spell.ni_el_nombre > 0.0 and _murio_alguno(tocados):
		var v: Combatant = _vivo_de(tocados, obj)
		if v != null:
			_pantalla._log_extra("🌀 El pozo se traga a uno y crece: ¡otra vuelta!")
			_golpe_mas(spell, yo, punto, v, tocados, 1.0, spell.ni_el_nombre, spell.forma_atrae, false)
	var cierra: bool = spell.pozo_turnos <= 0
	if cierra:
		_escupir(spell, yo, punto, obj, tocados, false)
	_soltar(spell, yo, tocados, punto, salida, cierra)
	if salida is Vector2:
		_pintar_salida(spell, yo, salida)
	if spell.pozo_turnos > 0:
		_pozos[yo] = {"spell": spell, "punto": punto, "salida": salida, "turnos": spell.pozo_turnos}


# POZO QUE SE QUEDA: al empezar tu turno, tira de los de dentro, les pega su parte y los saca por el otro. El ultimo
# turno se cierra (y escupe, si tiene Escupe).
func empieza_turno(c: Combatant) -> bool:
	if _pantalla._espejo or c == null or not _pozos.has(c):
		return false
	var st: Dictionary = _pozos[c]
	st["turnos"] = int(st["turnos"]) - 1
	var cierra: bool = int(st["turnos"]) <= 0
	if cierra:
		_pozos.erase(c)
	if not c.is_alive() or _pantalla._vivos().is_empty():
		return false
	var spell: SpellData = st["spell"]
	var reparto: Array = _pantalla.turno_mapa.hechizos_mapa.reparto_hechizo(spell, c, st["punto"])
	if reparto.is_empty():
		_pantalla._log_extra("🌀 El pozo de %s gira en vacío%s." % [c.nombre, " y se cierra" if cierra else ""])
		return false
	_pantalla._log_extra("🌀 El pozo de %s sigue abierto y vuelve a tirar." % c.nombre)
	var tocados: Array = []
	_golpe_mas(spell, c, st["punto"], reparto[0]["c"], tocados, spell.pozo_golpe, 0.0, spell.forma_atrae, true)
	if cierra:
		_escupir(spell, c, st["punto"], reparto[0]["c"], tocados, true)
	_soltar(spell, c, tocados, st["punto"], st["salida"], cierra)
	var rematados: Array = []
	for t in tocados:
		if t is Combatant and not (t as Combatant).is_alive() and not rematados.has(t):
			rematados.append(t)
			_pantalla.muertes._morir_enemigo(t)
	if _pantalla._fx != null and not _pantalla._fx.ocupada() and not _pantalla._fx._cola.is_empty():
		_pantalla._fx.arrancar_cola()
		_pantalla.espejo.impactos_red._soltar_impactos_red()
	return _pantalla._vivos().is_empty()


# ESCUPE: al cerrarse, un golpe mas (sin tiron); a los que sigan en pie los despide (_soltar).
func _escupir(spell: SpellData, yo: Combatant, punto: Vector2, obj: Combatant, tocados: Array, en_turno: bool) -> void:
	if spell.escupe <= 0.0:
		return
	var v: Combatant = _vivo_de(tocados, obj)
	if v == null:
		return
	_pantalla._log_extra("🌀 El pozo se cierra y escupe lo que no se ha tragado.")
	_golpe_mas(spell, yo, punto, v, tocados, spell.escupe, 0.0, 0.0, en_turno)


# Un golpe de mas del pozo: una vuelta, que pega 'mult' de un golpe, con 'radio_mas' de radio de mas y su tiron.
func _golpe_mas(spell: SpellData, yo: Combatant, punto: Vector2, obj: Combatant, tocados: Array, mult_g: float,
		radio_mas: float, atrae: float, en_turno: bool) -> void:
	var sp: SpellData = spell.duplicate()
	sp.hits = 1
	sp.forma_radio += radio_mas
	sp.forma_atrae = atrae
	_extra = mult_g
	if en_turno:
		tocados.append_array(_mag.lanzar_de_enemigo(yo, sp, punto, obj))
	else:
		tocados.append_array(_mag._resolver_hechizo(sp, obj))
	_extra = 0.0


# Lo que les pasa a los que siguen en pie cuando acaba su tiron: salir por el pozo de salida y/o salir escupidos.
func _soltar(spell: SpellData, yo: Combatant, tocados: Array, punto: Vector2, salida, cierra: bool) -> void:
	if _pantalla.turno_mapa == null:
		return
	var escupe: bool = cierra and spell.escupe > 0.0
	if not (salida is Vector2) and not escupe:
		return
	var vistos: Array = []
	for t in tocados:
		var c: Combatant = t as Combatant
		if c == null or not c.is_alive() or vistos.has(c):
			continue
		var l: Dictionary = {"vor": true, "de": yo}
		if salida is Vector2:
			l["salta"] = (salida as Vector2) + _hueco(vistos.size())
		if escupe:
			l["escupe"] = spell.escupe_px
			l["centro"] = salida if salida is Vector2 else punto
		vistos.append(c)
		var tirones: Array = _pantalla.turno_mapa._tirones
		for k in range(tirones.size() - 1, -1, -1):
			if tirones[k]["c"] == c:
				tirones[k]["luego"] = l
				break


# Donde sale el n-esimo: el primero en el centro y los demas en espiral alrededor.
func _hueco(n: int) -> Vector2:
	if n == 0:
		return Vector2.ZERO
	return Vector2.from_angle(float(n) * 2.4) * HUECO_SALIDA * sqrt(float(n))


# Al acabar el tiron (tirones._despues).
func despues(c: Combatant, l: Dictionary) -> void:
	var tm = _pantalla.turno_mapa
	var cuerpo: Node2D = tm.cuerpo_de(c)
	if cuerpo == null or not c.is_alive():
		return
	if l.get("salta") is Vector2:
		var dest: Vector2 = cuerpo.global_position + (Vector2(l["salta"]) - tm.pies_de(c))
		if tm._sobre_suelo(dest, cuerpo) and tm._en_arena(dest):
			tm._colocar(c, cuerpo, dest)
			_pantalla._log_extra("🌀 %s sale por el otro pozo." % _pantalla._etq(c))
	if float(l.get("escupe", 0.0)) > 0.0 and l.get("de") != null:
		var dir: Vector2 = tm.pies_de(c) - Vector2(l["centro"])
		if dir.length() < 1.0:
			dir = Vector2.from_angle(randf() * TAU)
		tm.tirones.pedir_tiron(c, l["de"], -float(l["escupe"]), null, dir.normalized() * float(l["escupe"]))
		for tr in tm._tirones:
			if tr["c"] == c and float(tr["t"]) < 0.0:
				tm.tirones._arrancar_tiron(tr)   # sale ya: no hay otro golpe que lo arranque
				break


# EL POZO DE SALIDA SE VE: el mismo remolino, donde lo apunto.
func _pintar_salida(spell: SpellData, _yo: Combatant, salida: Vector2) -> void:
	# (12/12) El pozo de SALIDA viaja al jugador como el remolino normal: un SUELO (combat_efectos.fijar_suelo
	# lo pinta aqui y lo apunta a la red para todas las pantallas). Luego se deja el suelo de antes como estaba,
	# para que los golpes que vengan detras en la sala no se retrasen con el pozo de salida.
	var ef = _pantalla.efectos
	var antes_f = ef._suelo_forma
	var antes_t: int = ef._suelo_tipo
	ef.fijar_suelo(SueloRoto.Tipo.MAGIA_VORAGINE, CombatFormas.circulo(salida, spell.forma_radio),
		(randi() & 0x3FFFFFFF) | 1, 0.15)
	ef._suelo_forma = antes_f
	ef._suelo_tipo = antes_t


func _murio_alguno(tocados: Array) -> bool:
	for t in tocados:
		if t is Combatant and not (t as Combatant).is_alive():
			return true
	return false


func _vivo_de(tocados: Array, obj: Combatant) -> Combatant:
	if obj != null and obj.is_alive():
		return obj
	for t in tocados:
		if t is Combatant and (t as Combatant).is_alive():
			return t
	return null
