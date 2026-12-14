# ============================================================
#  estampida.gd -- EL SET ESTAMPIDA, la runa del Minotauro (14/12/2026, elegido por el jefe; memoria minotauro-mutante)
# ============================================================
#  Cada golpe y cada hechizo del portador que acierta tiene 'prob' de soltar un TORO FANTASMA: sale de el hacia el que ha golpeado,
#  en linea recta, y a TODOS los que arrolla les hace 'dano' de su Ataque (o de su Ataque magico si era un hechizo) y los empuja.
#  UNO por accion: se apunta al pegar (combat_efectos._fx_golpe) y sale al ACABARLA (final_pelea), detras de los golpes, para no
#  colarse en medio de los de un area. Lo resuelve quien lleva la pelea; al jugador le llega como un suelo mas (SueloRoto) y sus golpes.
extends RefCounted

const ANCHO := 30.0
const LARGO_MIN := 150.0
const LARGO_MAX := 340.0
const PASA_DE_LARGO := 70.0   # lo que sigue detras del que ha golpeado
const _HECHIZO_REFERENCIA := preload("res://scripts/ui/scaffold/filas_defensa.gd").HECHIZO_REFERENCIA   # el del Ataque magico de la ficha

const Pantalla = preload("res://scripts/ui/combat.gd")
var _pantalla: Pantalla

var _victima: Combatant = null   # hacia quien sale (null = no ha saltado)
var _magico: bool = false        # la accion es un hechizo


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


func es_hechizo() -> void:
	_magico = true


# Un golpe ha entrado (o un hechizo): ¿salta?
func apuntar(quien: Combatant, a: Combatant) -> void:
	if _victima != null or _pantalla._espejo or quien == null or quien.runa_estampida_prob <= 0.0 or quien != _pantalla._player \
			or not _pantalla._enemies.has(a):
		return
	if randf() < quien.runa_estampida_prob:
		_victima = a


# Al acabar la accion: sale el toro.
func al_acabar() -> void:
	var v0: Combatant = _victima
	var magico: bool = _magico
	_victima = null
	_magico = false
	var p: Combatant = _pantalla._player
	var tm = _pantalla.turno_mapa
	if v0 == null or p == null or not p.is_alive() or tm.cuerpo_de(p) == null or tm.cuerpo_de(v0) == null:
		return
	var pies: Vector2 = tm.pies_de(p)
	var hacia: Vector2 = tm.bulto_de(v0).get_center() - pies
	if hacia.length() < 1.0:
		hacia = Vector2.DOWN
	var f = CombatFormas.linea(pies, hacia, clampf(hacia.length() + PASA_DE_LARGO, LARGO_MIN, LARGO_MAX), ANCHO)
	tm.muros.recortar_forma(f, pies)
	var tocados: Array = _pantalla._vivos().filter(func(e): return tm.cuerpo_de(e) != null and f.toca(tm.bulto_de(e)))
	if tocados.is_empty():
		return
	tocados.sort_custom(func(a, b): return tm.pies_de(a).distance_squared_to(pies) < tm.pies_de(b).distance_squared_to(pies))
	var ef = _pantalla.efectos
	ef.fijar_suelo(SueloRoto.Tipo.INMORTAL_ESTAMPIDA, f, randi(), 0.0)
	var partes: Array = []
	for v in tocados:
		var r: Dictionary = _dano(p, v, magico)
		var d: float = float(r["damage"])
		v.take_damage(d)
		ef._fx_golpe(p, v, d, bool(r.get("crit", false)), false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.MELEE, 0.8, false, "",
			AbilityData.Gesto.QUIETO)
		_pantalla.pasivas_mult._apuntar_dano(v, d, p)
		tm.tirones.pedir_tiron(v, p, -p.runa_estampida_empuja)
		_pantalla.final_pelea._caidos_de_rebote.append(v)
		partes.append("%s %s" % [_pantalla._etq(v), _pantalla._n(d)])
	ef.soltar_suelo()
	_victima = null   # (sus propios golpes no sueltan otro)
	_pantalla._log_extra("🐃 Estampida: un toro fantasma sale de %s y arrolla a %s" % [p.nombre, ", ".join(partes)])


# 'dano' de su Ataque, o de su Ataque magico (el de la ficha: el hechizo de referencia), contra la defensa que toque. No se esquiva.
func _dano(p: Combatant, v: Combatant, magico: bool) -> Dictionary:
	if magico:
		var sp: SpellData = (load(_HECHIZO_REFERENCIA) as SpellData).duplicate()
		sp.elemento = Elementos.Elemento.NINGUNO
		sp.elemento_mix = {}
		return StatsMath.resolve_spell(p, v, sp, Elementos.Elemento.NINGUNO, p.runa_estampida_dano)
	return StatsMath.resolve_attack(p, v, false, p.atk() * p.runa_estampida_dano, 0.0, 0.0, false)
