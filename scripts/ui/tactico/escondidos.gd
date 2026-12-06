# ============================================================
# EL SIGILO Y LAS SOMBRAS: quien se ve y quien no
# (tema de combat_tactico.gd: combat.turno_mapa.escondidos; llega a el por _tm)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const Mod = preload("res://scripts/ui/combat_tactico.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# EL SIGILO SE VE (24/09, Desaparecer: "te quedas mas transparente para que se note"): los tuyos que lo
# llevan, medio transparentes. 'quitar' los deja a todos enteros (al acabar la pelea).
const ALFA_SIGILO := 0.45
const ESCALA_CARNE := 1.12

func _sigilo_visible(quitar: bool) -> void:
	for al in _pantalla._aliados:
		var cu: Node2D = _tm.cuerpo_de(al)
		if cu == null:
			continue
		var m = cu.get("_muneco")
		if not (m is CanvasItem):
			continue
		var a: float = 1.0 if quitar or not al.en_sigilo() else ALFA_SIGILO
		# LA ECOLOCALIZACION (el chillon, 30/09): al que pilla su eco se le ve entero un momento ("te ha pillado").
		if a < 1.0 and _pantalla.reloj_ms < int(cu.get_meta(&"revelado_hasta", 0)):
			a = 1.0
		# LA GUARDIA DE CARNE SE VE (25/09, lo pidio el): "te tiene que hacer mas grande y ponerte rojito un poco".
		var carne: bool = not quitar and _tm.estados_vistos.tiene(al, StatusEffects.Id.GUARDIA_CARNE)
		var col := Color(1.0, 0.72, 0.7, a) if carne else Color(1.0, 1.0, 1.0, a)
		if not (m as CanvasItem).modulate.is_equal_approx(col):
			(m as CanvasItem).modulate = col
		var esc: Vector2 = Vector2.ONE * (ESCALA_CARNE if carne else 1.0)
		if m is Node2D and not (m as Node2D).scale.is_equal_approx(esc):
			(m as Node2D).scale = esc


# EL SIGILO DE VERDAD DE LOS ENEMIGOS (30/10, la rata sombria: Id.EN_SOMBRAS). No se le ve: el cuerpo escondido (con la
# marca de la niebla, que si no lo vuelve a encender), sin ficha ni barra (combat_figuras_mapa) y, cada pocos segundos, el
# aire ONDULA donde esta (RataAire.onda_sigilo). Lo lee del estado, asi que en el espejo sale igual. 'quitar' los
# devuelve a todos a la vista (al acabar la pelea).
# (10/11, el jefe: "como mucho cada 20 segundos o 15, porque si no va a ser muy evidente") antes 2,2-4 s.
const ONDA_CADA := Vector2(15.0, 20.0)   # cada cuanto ondula el aire (s, al azar entre los dos)
const ONDA_PRIMERA := Vector2(10.0, 15.0)   # la primera, tras esconderse
var _en_sombras: Dictionary = {}   # cuerpo -> segundos que faltan para la siguiente onda
const ALFA_ECO := 0.5   # (18/11) lo que se le ve al escondido en el turno de quien lleva Ecolocalizacion

# ¿Se le ve? (en las sombras y sin la ecolocalizacion de quien mira): el que no, no enseña nada que lo delate -su circulo
# de movimiento, su alcance, sus huellas-.
func _escondido(c: Combatant) -> bool:
	return c != null and c.en_sombras() and not Combatant.ve_sombras


func _sombras_visibles(quitar: bool, dt: float = 0.0) -> void:
	var siguen: Dictionary = {}
	var ocultas: Dictionary = {}
	if not quitar:
		for i in _pantalla._enemies.size():
			var e: Combatant = _pantalla._enemies[i]
			var cu: Node2D = _tm.cuerpo_de(e)
			if cu == null or not e.is_alive() or not e.en_sombras():
				continue
			siguen[cu] = true
			# SUS HUELLAS tampoco (las suyas y, en el espejo, las que llegan por red: "red_<codigo>_<clase>").
			ocultas[e] = true
			ocultas[_tm.formas_golpe._clave_pisoton(e)] = true
			ocultas["red_%d_%d" % [100 + i, Mod._THuellasRed.CLASE_CARGA]] = true
			ocultas["red_%d_%d" % [100 + i, Mod._TAtaqueEnemigo.CLASE_PISOTON]] = true
			if not _en_sombras.has(cu):
				_en_sombras[cu] = randf_range(ONDA_PRIMERA.x, ONDA_PRIMERA.y)
				print("[sombras] %s desaparece" % e.nombre)
				_tm.pixel_bichos._al_fundirse(e, cu)
			# (20/11) mientras se funde (su animacion), aun se le ve
			if _pantalla.reloj_ms < int(cu.get_meta(&"fundiendo_hasta", 0)):
				continue
			# (18/11) ECOLOCALIZACION: en el turno de quien lleva el set (Combatant.ve_sombras) se le ve A MEDIAS y se le
			# puede elegir; en el de los demas, escondido como siempre.
			var spr_v = cu.get("_sprite")
			if Combatant.ve_sombras:
				cu.remove_meta(Mod.OCULTA_PELEA)
				cu.visible = true
				if spr_v is CanvasItem:
					(spr_v as CanvasItem).self_modulate.a = ALFA_ECO
				_en_sombras[cu] = float(_en_sombras[cu]) - dt
				continue
			if spr_v is CanvasItem:
				(spr_v as CanvasItem).self_modulate.a = 1.0
			if cu.visible:
				cu.visible = false
			cu.set_meta(Mod.OCULTA_PELEA, true)
			# (20/11, el jefe: "muestra su circulo de movimiento incluso estando en sigilo, es invisible") si se esconde con su
			# turno en marcha, su circulo se va con el
			if e == _tm._quien and _tm._arena() != null:
				_tm._arena().quitar_circulo()
			_en_sombras[cu] = float(_en_sombras[cu]) - dt
			if float(_en_sombras[cu]) <= 0.0:
				_en_sombras[cu] = randf_range(ONDA_CADA.x, ONDA_CADA.y)
				var spr = cu.get("_sprite")
				if spr is AnimatedSprite2D:
					RataAire.onda_sigilo(_tm._arena(), spr, randi())
	var arena_s: ArenaCombate = _tm._arena()
	if arena_s != null and arena_s.huellas_ocultas != ocultas:
		arena_s.huellas_ocultas = ocultas
	for cu in _en_sombras.keys():
		if siguen.has(cu):
			continue
		_en_sombras.erase(cu)
		if is_instance_valid(cu):
			if not quitar:
				_tm.pixel_bichos._al_emerger(cu)
			(cu as Node2D).remove_meta(Mod.OCULTA_PELEA)
			(cu as Node2D).visible = true
			var spr_f = (cu as Node2D).get("_sprite")
			if spr_f is CanvasItem:
				(spr_f as CanvasItem).self_modulate.a = 1.0
			print("[sombras] vuelve a verse")
