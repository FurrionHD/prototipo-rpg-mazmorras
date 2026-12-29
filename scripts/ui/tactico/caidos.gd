# ============================================================
# LOS QUE CAEN y el cuerpo prestado
# (tema de combat_tactico.gd: combat.turno_mapa.caidos; llega a el por _tm)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# LAS CARGAS: el sitio se elige al EMPEZAR a cargar y se queda (combatiente -> [ab, punto]). Mientras
# carga, su huella se queda pintada en el suelo: es el aviso, y lo que deja salir de ella andando.
# Vive en quien lleva la pelea, que es quien suelta la carga (ver _begin_player_turn).
var _cargas: Dictionary = {}


# ------------------------------------------------------------
#  EL GESTO DE UN ENEMIGO en el mapa (28/09, los slimes)
# ------------------------------------------------------------
# Lo mismo para los bichos: la animacion que pide la habilidad (AbilityData.fx_anim: 'inflar', 'escupir'...)
# o su embestida, EN SU CUERPO DEL MAPA y hacia donde mira (antes solo se animaba la tarjeta, que en el mapa
# esta escondida). 'encaje' = le acaban de pegar: sacudida, que nunca pisa un gesto suyo. Mientras dura, el
# cuerpo lleva la marca 'gesto_pelea' y su _actualizar_animacion no le cambia la animacion (en red, la copia
# del bicho la recalcula al verse mover).
# EN CADENA ('pide' = "hinchado>aplaston>deshincharse", ver AbilityData.fx_anim): la primera dura 'dur' y las
# demas salen detras a su ritmo. 'sostener' = la ultima se queda en bucle hasta que otro gesto la pise (la
# pose de CARGA: ver _tick_cargas_bicho). 'dur' <= 0 = a su ritmo.
var _gestos_bicho: Dictionary = {}   # cuerpo -> {t, dur, encaje, cola, sostener}
var _por_nacer: Dictionary = {}       # Combatant -> segundos esperando la gota


# LOS QUE CAEN A MEDIA PELEA (28/09, decision del usuario): se mueren en su sitio (su 'muerte', hacia donde
# miraban) y se DESVANECEN, para no estorbar. Al acabar la pelea vuelven al suelo como CADAVER para recogerlos:
# Game los mata (morir / marcar_cadaver) y ahi se les devuelve el alfa (quitar_muerto_en_pelea). Lo llama el
# apagado de su tarjeta (combat_altas._apagar_visual), que ya espera al golpe que lo mata y corre en TODAS las
# pantallas, tambien en los espejos.
const T_DESVANECE_MUERTO := 0.6

# LOS TUYOS QUE CAEN (03/10, lo vio el jefe: "los personajes no mueren visualmente, se quedan de pie"): en la
# fila se moria el muñeco de la tarjeta, que en el mapa esta escondido, y el cuerpo de verdad seguia en guardia.
# Ahora cae SU CUERPO, con la 'muerte' del muñeco (la misma de la fila), y se queda en el suelo hasta que acaba
# la pelea (no hay forma de levantarse a media pelea). Nadie le vuelve a poner pose mientras: _animar y
# gesto_en_mapa miran la marca. Al desmontar la pelea se le quita y vuelve a su pose de siempre.
const _TMuerte = preload("res://scripts/ui/tactico/muerte_sdf.gd")   # (29/12) con los personajes nuevos, el arma cae de la mano
const MARCA_CAIDO := &"caido_en_pelea"
# Los cuerpos tumbados, apuntados al caer: al cerrar la pantalla Game ya ha soltado a los de la pelea y
# cuerpo_de no los encuentra.
var _caidos: Array[Node2D] = []

func caer_en_mapa(c: Combatant) -> void:
	var cuerpo: Node2D = _tm.cuerpo_de(c)
	if cuerpo == null or cuerpo.has_meta(MARCA_CAIDO):
		return
	var m = cuerpo.get("_muneco")
	if not (m is MunecoJugador) or not (m as MunecoJugador).hay_dibujo():
		return
	_tm.gestos._quitar_gesto(cuerpo)
	_cargas.erase(c)
	cuerpo.set_meta(MARCA_CAIDO, true)
	_caidos.append(cuerpo)
	(m as MunecoJugador).animar(_TMuerte.nombre(m as MunecoJugador))

func prestar_cuerpo(e: Combatant, al: Combatant) -> void:
	var cu: Node2D = _tm.cuerpo_de(al)
	_tm._prestados[e] = al
	if cu == null:
		return
	if cu.has_meta(MARCA_CAIDO):
		cu.remove_meta(MARCA_CAIDO)
	_caidos.erase(cu)
	_tm._pos[e] = cu.global_position
	var m = cu.get("_muneco")
	if m is MunecoJugador and (m as MunecoJugador).hay_dibujo():
		(m as MunecoJugador).animar(PoseJugador.animacion(_tm.gestos._mirada_de(cu), 1, false, false, false, 0))


func devolver_cuerpo(e: Combatant) -> void:
	_tm._prestados.erase(e)


# ¿Usa el muñeco de uno de los tuyos? En quien lleva la pelea, su tabla; en el espejo, su fila del roster (trae 'peer').
func cuerpo_prestado(e: Combatant) -> bool:
	if not _pantalla._espejo:
		return _tm._prestados.has(e)
	var i: int = _pantalla._enemies.find(e)
	var filas: Array = _tm.roster_red.get("enemigos", [])
	return i >= 0 and i < filas.size() and (filas[i] as Dictionary).has("peer")


# El muñeco prestado, de pie (en el espejo tambien: alli lo tumbo su caer_en_mapa al caer el tuyo).
func levantar_prestado(e: Combatant) -> void:
	var cu: Node2D = _tm.cuerpo_de(e)
	if cu == null or not cu.has_meta(MARCA_CAIDO):
		return
	cu.remove_meta(MARCA_CAIDO)
	_caidos.erase(cu)
	var m = cu.get("_muneco")
	if m is MunecoJugador and (m as MunecoJugador).hay_dibujo():
		(m as MunecoJugador).animar(PoseJugador.animacion(_tm.gestos._mirada_de(cu), 1, false, false, false, 0))


# Lo tumbas: el muñeco vuelve a caer, sin desvanecerse como un bicho.
func _caer_prestado(e: Combatant) -> void:
	var cu: Node2D = _tm.cuerpo_de(e)
	if cu == null or cu.has_meta(MARCA_CAIDO):
		return
	var m = cu.get("_muneco")
	if not (m is MunecoJugador) or not (m as MunecoJugador).hay_dibujo():
		return
	_tm.gestos._quitar_gesto(cu)
	cu.set_meta(MARCA_CAIDO, true)
	_caidos.append(cu)
	(m as MunecoJugador).animar(_TMuerte.nombre(m as MunecoJugador))


func _levantar_caidos() -> void:
	for cu in _caidos:
		if not is_instance_valid(cu) or not cu.has_meta(MARCA_CAIDO):
			continue
		cu.remove_meta(MARCA_CAIDO)
		var m = cu.get("_muneco")
		if m is MunecoJugador:
			(m as MunecoJugador).animar(PoseJugador.animacion(_tm.gestos._mirada_de(cu), 1, false, false, false, 0))
	_caidos.clear()


func morir_en_mapa(c: Combatant) -> void:
	# (09/11) el florecido que era uno de los tuyos no se desvanece como un bicho: su muñeco vuelve a caer.
	if cuerpo_prestado(c):
		_caer_prestado(c)
		return
	var cuerpo: Node2D = _tm.cuerpo_de(c)
	if cuerpo == null or cuerpo.has_meta("muerto_en_pelea"):
		return
	_gestos_bicho.erase(cuerpo)
	_por_nacer.erase(c)
	_poses_carga.erase(c)
	var natural: float = _tm.gestos._poner_anim_bicho(cuerpo, "muerte", -1.0, false)
	cuerpo.set_meta("gesto_pelea", true)
	var t: Tween = cuerpo.create_tween()
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.tween_interval(maxf(natural, 0.0) + 0.3)
	t.tween_property(cuerpo, "modulate:a", 0.0, T_DESVANECE_MUERTO)
	cuerpo.set_meta("muerto_en_pelea", t)
	# EN QUE PELEA ha caido (26/10): en la sala hay varias, y Game.en_pelea.quitar_muerto_o_aplazar tiene que mirar ESTA.
	cuerpo.set_meta("muerto_en_pelea_pe", _pantalla.pelea)
var _poses_carga: Dictionary = {}   # Combatant -> {ab, t}
