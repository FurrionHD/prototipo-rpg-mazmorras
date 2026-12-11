# ============================================================
# LOS CAMPOS DE LOS FILOS (10/12; memoria arboles-magia-filos; idea del jefe: los campos de Honkai Star Rail, Tribbie y
# Mortenax Blade, solo como concepto). El nodo del Nv4 de la rama B (filo_campo): donde apuntas, filo_campo_radio,
# filo_campo_turnos turnos tuyos. No cuestan nada de mas (el jefe: "tribbie pone un campo y no pide nada a cambio").
#   1 BRASAS (tipo Tribbie): cada golpe que encaja un enemigo DENTRO le añade una llamarada del 40 % de ese golpe.
#   2 TORMENTA (tipo Mortenax): cada golpe a un enemigo dentro carga la tormenta; con 6 cargas cae un rayo del 150 % de un
#     golpe sobre el que mas golpes ha llevado dentro.
#   3 CHARCOS: al enemigo que EMPIEZA su turno dentro, Mojado y Lento.
#   (11/12, los Filos epicos) 4 CLARIDAD: los tuyos no fallan contra los de dentro (StatsMath.sin_esquiva_campo) y dentro
#     pierden el sigilo. 5 SOMBRAS: cada golpe de los tuyos a un enemigo dentro le mete una carga de Miedo.
# Va con las zonas del jugador (turno_mapa._charcos, "jugador": se ve, viaja al espejo y se seca en los turnos de su dueño);
# su dibujo, el de los suelos aprobados (charcos_vista, estilos 16 fuego / 18 rayo / 17 agua).
# Los golpes los oye por Combatant.oyentes_golpe (cualquier golpe que encaje, de quien sea); solo los de SU pelea.
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const LLAMARADA := 0.40
const CARGAS := 6
const RAYO := 1.5
# los campos (con borde) de charcos_vista: brasas, tormenta, charcos; (11/12) claridad y sombras PROVISIONALES (el de la luz y
# el del quebranto) hasta que el jefe vea los suyos
const ESTILO := {1: 19.0, 2: 21.0, 3: 20.0, 4: 15.0, 5: 23.0}
const ELEM := {1: Elementos.Elemento.FUEGO, 2: Elementos.Elemento.RAYO, 3: Elementos.Elemento.AGUA,
	4: Elementos.Elemento.LUZ, 5: Elementos.Elemento.OSCURIDAD}
const NOMBRE := ["", "brasas", "tormenta", "charcos", "claridad", "sombras"]
const SIN_SIGILO := [StatusEffects.Id.SIGILO, StatusEffects.Id.VELO_HUMO, StatusEffects.Id.EN_SOMBRAS]

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa
var _pegando: bool = false   # el golpe que hace el propio campo no vuelve a contar
var _n: int = 0


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla
	Combatant.oyentes_golpe = Combatant.oyentes_golpe.filter(func(x): return (x as Callable).is_valid())
	Combatant.oyentes_golpe.append(_oir)
	StatsMath.sin_esquiva_campo = _sin_esquiva


# Pone el campo de 'spell' donde esta 'donde' (el elegido), de quien lo lanza.
func poner(spell: SpellData, donde: Combatant) -> void:
	var yo: Combatant = _pantalla.magia._lanza()
	if spell.filo_campo <= 0 or _pantalla._espejo or yo == null or donde == null or _tm == null or _tm.cuerpo_de(donde) == null:
		return
	var f = CombatFormas.circulo(_tm.pies_de(donde), spell.filo_campo_radio)
	f.apertura = float(ESTILO.get(spell.filo_campo, 16.0))
	var clase: int = _tm.charcos.CLASE_SAVIA
	_n += 1
	var clave: String = _tm.charcos.clave_charco(clase, _tm.huellas_red._cod(yo)) + "_campo%d" % _n
	_tm._charcos[clave] = {"dueno": yo, "f": f, "turnos": spell.filo_campo_turnos, "max": spell.filo_campo_turnos,
		"ab": AbilityData.new(), "clase": clase, "jugador": true, "grande": "campo_filo", "spell": spell,
		"cargas": 0, "golpes": {}, "clave": clave}
	_tm.huellas_red._anotar_huella_red(yo, clase, f, 1.0)
	_tm.charcos_vista._charco_visible(clave, f, 1.0, yo)
	var vis = _tm.charcos_vista._charco_vis.get(clave)
	if vis != null and is_instance_valid(vis) and spell.filo_campo == 2:
		vis.cargas_max = CARGAS   # las marcas de la tormenta
	_pantalla._log_extra("✨ %s deja un campo de %s." % [yo.nombre, NOMBRE[spell.filo_campo]])
	if spell.filo_campo == 4:
		for e in _pantalla._vivos():
			_quitar_sigilo(e)


func _campos_de(c: Combatant) -> Array:
	var out: Array = []
	if _tm == null:
		return out
	for clave in _tm._charcos.keys():
		var ch: Dictionary = _tm._charcos.get(clave, {})
		if String(ch.get("grande", "")) == "campo_filo" and (ch["f"]).toca(_tm.bulto_de(c)):
			out.append(ch)
	return out


# Un golpe que ha encajado alguien (de esta pelea o de otra: se mira).
func _oir(c: Combatant, cuanto: float) -> void:
	if _pegando or _pantalla == null or _pantalla._espejo or c == null or not _pantalla._enemies.has(c):
		return
	for ch in _campos_de(c):
		var spell: SpellData = ch["spell"]
		var dueno: Combatant = ch["dueno"]
		match spell.filo_campo:
			1:   # BRASAS: la llamarada
				_golpe(dueno, c, cuanto * LLAMARADA, 1, spell, "las brasas")
			5:   # SOMBRAS: una carga de Miedo
				if c.is_alive() and c.sumar_cargas_control(StatusEffects.Id.MIEDO, 1):
					_pantalla._log_extra("🌑 %s se queda quieto en las sombras: Miedo." % _pantalla._etq(c))
			2:   # TORMENTA: carga; con CARGAS, el rayo sobre el que mas golpes lleva
				ch["cargas"] = int(ch["cargas"]) + 1
				(ch["golpes"] as Dictionary)[c] = int((ch["golpes"] as Dictionary).get(c, 0)) + 1
				_marcas(ch)
				if int(ch["cargas"]) >= CARGAS:
					ch["cargas"] = 0
					_marcas(ch)
					var blanco: Combatant = null
					var mas: int = -1
					for e in (ch["golpes"] as Dictionary).keys():
						if (e as Combatant).is_alive() and int(ch["golpes"][e]) > mas:
							mas = int(ch["golpes"][e])
							blanco = e
					ch["golpes"] = {}
					if blanco != null:
						_golpe(dueno, blanco, cuanto * RAYO, 2, spell, "la tormenta")


# Las marcas de carga del dibujo del campo (solo en quien lleva la pelea: no viajan por red).
func _marcas(ch: Dictionary) -> void:
	var vis = _tm.charcos_vista._charco_vis.get(String(ch.get("clave", "")))
	if vis != null and is_instance_valid(vis):
		vis.cargas = int(ch["cargas"])


# Al empezar 'e' su turno: CHARCOS, Mojado y Lento.
func turno_enemigo(e: Combatant) -> void:
	if _pantalla._espejo or e == null or not e.is_alive():
		return
	_quitar_sigilo(e)
	for ch in _campos_de(e):
		if int((ch["spell"] as SpellData).filo_campo) != 3:
			continue
		for id in [StatusEffects.Id.MOJADO, StatusEffects.Id.LENTO]:
			if not e.es_inmune(id):
				e.apply_status(id)
		_pantalla._set_log("💧 %s chapotea en los charcos: Mojado y Lento." % _pantalla._etq(e))
		return


func _golpe(dueno: Combatant, e: Combatant, d: float, tipo: int, spell: SpellData, que: String) -> void:
	if e == null or not e.is_alive() or d <= 0.0:
		return
	var elem: int = int(ELEM.get(tipo, 0))
	_pegando = true
	e.take_damage(d)
	_pegando = false
	_pantalla.pasivas_mult._apuntar_dano(e, d, dueno)
	_pantalla.efectos._fx_golpe(dueno, e, d, false, false, elem, _pantalla.efectos._estilo_hechizo(spell, elem, false, true), 1.0, true)
	_pantalla._log_extra("%s %s: %s a %s." % [Elementos.icono(elem), que, _pantalla._n(d), _pantalla._etq(e)])
	if not e.is_alive():
		_pantalla.muertes._morir_enemigo(e)


# CLARIDAD: el golpe de uno de los tuyos a un enemigo dentro no se esquiva.
func _sin_esquiva(atacante, defensor) -> bool:
	if _pantalla == null or _tm == null or atacante == null or defensor == null or not _pantalla._enemies.has(defensor) \
			or not _pantalla._aliados.has(atacante):
		return false
	for ch in _campos_de(defensor):
		if int((ch["spell"] as SpellData).filo_campo) == 4:
			return true
	return false


# CLARIDAD: dentro no hay donde esconderse.
func _quitar_sigilo(e: Combatant) -> void:
	if e == null or not e.is_alive():
		return
	for ch in _campos_de(e):
		if int((ch["spell"] as SpellData).filo_campo) != 4:
			continue
		for sg in SIN_SIGILO:
			if e.has_status(sg):
				e.quitar_estado(sg)
				_pantalla._log_extra("☀ %s queda a la vista en la claridad." % _pantalla._etq(e))
		return
