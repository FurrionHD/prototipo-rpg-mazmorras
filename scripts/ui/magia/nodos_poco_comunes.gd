# ============================================================
# LO QUE HACEN LOS NODOS DE LAS MAGIAS POCO COMUNES (10/12; campos en scripts/items/magia/campos_poco_comunes.gd):
# Andanada ignea, Pulso arcano, Rayo y Torrente. Lo llaman con una linea:
#   mult()          nodos_magia.mult_golpe: cada golpe, ANTES de pegar
#   tras_golpe()    nodos_magia.tras_golpe: cada golpe que entra (Secar)
#   bolas_ahora()   cuantas bolas caen YA (apoyo_magia, hechizos_mapa, golpes_magia): sin las rezagadas
#   tras_hechizo()  nodos_magia.tras_hechizo: el suelo que se queda (suelo_magia.gd) y guardar la bola rezagada
#   empieza_turno() turno_jugador: cae la bola rezagada
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const _TSuelo = preload("res://scripts/ui/magia/suelo_magia.gd")

var _pantalla: Pantalla
var suelo: _TSuelo
var _mag:
	get: return _pantalla.magia
var _tenia_contra: bool = false   # el de este golpe llevaba el estado de 'contra_estado' (Secar)
var ultimas_bolas: Array = []     # donde han caido las bolas de este lanzamiento (golpes_magia._resolver_dispersa)
var _rezagadas: Dictionary = {}   # Combatant (quien la lanzo) -> {spell, obj, punto, n}
var _cayendo: bool = false        # esta cayendo una rezagada: no se guarda otra


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla
	suelo = _TSuelo.new(pantalla)


# Lo que multiplica ESTE golpe a 'o' (de lo de las poco comunes). Se mira ANTES de pegarle.
func mult(spell: SpellData, o: Combatant) -> float:
	_tenia_contra = spell.contra_estado >= 0 and o.has_status(spell.contra_estado)
	return 1.0


# Tras un golpe que ha entrado.
func tras_golpe(spell: SpellData, o: Combatant) -> void:
	# SECAR (Andanada): al que llevaba el estado de 'contra_estado' (el Empapado) se le quita; el +daño ya lo puso
	# contra_estado_mult.
	if spell.quita_contra and _tenia_contra and o.quitar_estado(spell.contra_estado):
		_pantalla._log_extra("🔥 La salva seca a %s." % _pantalla._etq(o))
	_tenia_contra = false


# Cuantas bolas caen en ESTE lanzamiento: las de la magia menos las rezagadas (o la rezagada sola, al caer).
func bolas_ahora(spell: SpellData) -> int:
	if _mag._solo_bolas >= 0:
		return _mag._solo_bolas
	return maxi(spell.golpes() - (spell.rezagadas if not _cayendo else 0), 1)


func tras_hechizo(spell: SpellData, obj: Combatant, punto: Variant, en_mapa: bool) -> void:
	var yo: Combatant = _mag._lanza()
	if not en_mapa or not (punto is Vector2):
		ultimas_bolas = []
		return
	# EL SUELO QUE SE QUEDA: en la Andanada, donde ha caido cada bola (del tamaño al que revienta).
	if spell.suelo_turnos > 0 and spell.dispersa and not ultimas_bolas.is_empty():
		var r: float = spell.reventon if spell.reventon > 0.0 else MagiaAire.R_REVIENTA
		var formas: Array = []
		for p in ultimas_bolas:
			formas.append(CombatFormas.circulo(p, r))
		suelo.poner(spell, yo, formas)
	ultimas_bolas = []
	# BOLA REZAGADA: se guarda para el turno siguiente de quien la lanzo (sobre su objetivo, o donde apunto).
	if spell.rezagadas > 0 and not _cayendo and yo != null and not _rezagadas.has(yo):
		_rezagadas[yo] = {"spell": spell, "obj": obj, "punto": punto, "n": spell.rezagadas}


# Al empezar 'c' su turno: si tiene una bola rezagada, cae. true si con ella no queda ningun enemigo.
func empieza_turno(c: Combatant) -> bool:
	if _pantalla._espejo or c == null or not _rezagadas.has(c):
		return false
	var st: Dictionary = _rezagadas[c]
	_rezagadas.erase(c)
	if not c.is_alive() or _pantalla._vivos().is_empty():
		return false
	var obj: Combatant = st.get("obj")
	if obj == null or not obj.is_alive():
		obj = _mas_cerca(st["punto"])
	if obj == null:
		return false
	var tm = _pantalla.turno_mapa
	var caja: Rect2 = tm.bulto_de(obj)
	var donde := Vector2(caja.get_center().x, caja.end.y)
	_pantalla._log_extra("🔥 Cae la bola rezagada de %s." % c.nombre)
	_cayendo = true
	_mag._solo_bolas = int(st["n"])
	var tocados: Array = _mag.lanzar_de_enemigo(c, st["spell"], donde, obj)
	_mag._solo_bolas = -1
	_cayendo = false
	var rematados: Array = []   # (la lista puede repetir a uno; _morir_enemigo, una vez por cada uno)
	for t in tocados:
		if t is Combatant and not (t as Combatant).is_alive() and not rematados.has(t):
			rematados.append(t)
			_pantalla.muertes._morir_enemigo(t)
	if _pantalla._fx != null and not _pantalla._fx.ocupada() and not _pantalla._fx._cola.is_empty():
		_pantalla._fx.arrancar_cola()
		_pantalla.espejo.impactos_red._soltar_impactos_red()
	return _pantalla._vivos().is_empty()


func _mas_cerca(punto) -> Combatant:
	if not (punto is Vector2):
		return null
	var mejor: Combatant = null
	var d_min: float = INF
	for e in _pantalla._vivos():
		var d: float = _pantalla.turno_mapa.pies_de(e).distance_to(punto)
		if d < d_min:
			d_min = d
			mejor = e
	return mejor
