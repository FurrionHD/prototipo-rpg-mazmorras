# ============================================================
# TU GOLPE CARGADO VA CONTIGO (08/12, el jefe: "use muro de aliados, movi al jugador este y su marca de golpe no se movio
# con el; eso esta mal: si te desplazan, tu golpe se mueve tambien, sale desde el personaje, menos magias y otras de
# ese estilo"). Mientras uno de los tuyos carga una habilidad (ataque_enemigo.guardar_carga: el punto apuntado queda
# fijo en el mapa y su huella pintada ahi), si algo le mueve (un empujon, un tiron, un paso...) el punto se corre lo
# mismo que sus pies y la huella se repinta (aqui y en los espejos). Las LIBRES (las que caen en un sitio, como el
# Oportunista) se quedan donde estaban: esas apuntan al suelo, no salen de el.
# Solo quien lleva la pelea (la sala): la huella le llega al espejo por red, como al cargar.
# (tema de combat_tactico.gd: combat.turno_mapa.cargas_siguen; llega a el por _tm)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const Mod = preload("res://scripts/ui/combat_tactico.gd")

const MOVIDO_PX := 1.0   # menos que esto no es que le muevan (el redondeo de cada fotograma)

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa
var _pies: Dictionary = {}   # Combatant -> donde tenia los pies la ultima vez que se miro su carga


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


func tick() -> void:
	if _pantalla._espejo:
		return
	var cargas: Dictionary = _tm.caidos._cargas
	for c in _pies.keys():
		if not cargas.has(c):
			_pies.erase(c)
	for c in cargas.keys():
		var cb: Combatant = c
		var d: Array = cargas[c]
		if _pantalla._enemies.has(cb) or d.size() < 2 or not (d[0] is AbilityData) or not (d[1] is Vector2) \
				or _tm.cuerpo_de(cb) == null:
			continue
		var ab: AbilityData = d[0]
		var pies: Vector2 = _tm.pies_de(cb)
		if not _pies.has(cb):
			_pies[cb] = pies
			continue
		var mov: Vector2 = pies - Vector2(_pies[cb])
		if mov.length() < MOVIDO_PX:
			continue
		_pies[cb] = pies
		if int(ab.forma_apunte) == CombatFormas.Apunte.LIBRE:
			continue
		d[1] = Vector2(d[1]) + mov
		if d.size() >= 3 and d[2] is Vector2:
			d[2] = Vector2(d[2]) + mov
		var f = _tm.formas_golpe.forma_de(ab, cb, d[1])
		var arena: ArenaCombate = _tm._arena()
		if arena != null:
			arena.poner_huella(cb, f, ab.forma_nucleo, Mod._THuellasRed.COLOR_CARGA, "mapa")
		_tm.huellas_red._anotar_huella_red(cb, Mod._THuellasRed.CLASE_CARGA, f, ab.forma_nucleo)
