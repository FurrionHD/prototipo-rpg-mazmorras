# ============================================================
# LOS CIRCULOS MAGICOS de quien recita
# (tema de combat_tactico.gd: combat.turno_mapa.circulos_magicos; llega a el por _tm)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const Mod = preload("res://scripts/ui/combat_tactico.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


# (13/12) las grietas de Fauces del Vacío, que crecen mientras se recita
var grietas: RefCounted


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# ------------------------------------------------------------
#  LOS CIRCULOS MAGICOS de quien recita (26/09): a sus pies, una capa por frase (CirculoMagico).
# ------------------------------------------------------------
# Se CONCILIAN cada fotograma con los conjuros en curso: asi los cubre todos (huir, morir, cambiar, acabar la
# pelea) sin tocar cada salida. El disparo y el fallo los avisa combat_magia (circulo_acaba) antes de limpiar
# el conjuro, para que el circulo se cierre en un fogonazo o se rompa en vez de apagarse sin mas.
var _circulos: Dictionary = {}   # Combatant -> CirculoMagico


# Los conjuros en curso que se ven: {Combatant: [SpellData, frases dichas]}. En el espejo, los de la red.
func _casteos_vistos() -> Dictionary:
	if _pantalla._espejo:
		return _casteos_red
	var out: Dictionary = {}
	for c in _pantalla._casteos:
		var d: Dictionary = _pantalla._casteos[c]
		if d.get("spell") is SpellData:
			out[c] = [d["spell"], int(d.get("idx", 0)), d.get("punto")]
	# (10/11, fase 3) TU PERSONAJE FLORECIDO recitando: su circulo a sus pies, una capa mas por turno (como tus frases). Su
	# huella ya la pinta su carga (en rojo): aqui sin punto.
	for en in _pantalla._enemies:
		var ec: Combatant = en
		if ec.is_alive() and ec.charging != null and ec.charging.has_meta(&"hechizo"):
			var sp: SpellData = ec.charging.get_meta(&"hechizo")
			out[ec] = [sp, clampi(ec.charging.carga_turnos - ec.charge_left + 1, 1, maxi(1, sp.longitud())), null]
	return out


# (10/11) Quien recita, como numero para la red: los tuyos por su indice; un enemigo (tu florecido), 1000 + el suyo.
func _cod_circulo(c: Combatant) -> int:
	var i: int = _pantalla._aliados.find(c)
	if i >= 0:
		return i
	var j: int = _pantalla._enemies.find(c)
	return 1000 + j if j >= 0 else -1


func _de_cod_circulo(i: int) -> Combatant:
	if i >= 1000 and i - 1000 < _pantalla._enemies.size():
		return _pantalla._enemies[i - 1000]
	if i >= 0 and i < _pantalla._aliados.size():
		return _pantalla._aliados[i]
	return null


# LA HUELLA DEL HECHIZO mientras se recita: donde va a caer (el aviso, como las cargas). Se pinta con la
# forma de AHORA desde la posicion de quien recita, que no se mueve mientras canta.
var _huellas_canto: Dictionary = {}   # Combatant -> clave de la huella en la arena

func _pintar_huellas_canto(vistos: Dictionary) -> void:
	var arena: ArenaCombate = _tm._arena()
	for c in _huellas_canto.keys():
		if not vistos.has(c) or not (vistos[c][2] is Vector2):
			if arena != null:
				arena.quitar_huella(_huellas_canto[c])
			_huellas_canto.erase(c)
	if arena == null:
		return
	for c in vistos:
		var spell: SpellData = vistos[c][0]
		if not (vistos[c][2] is Vector2) or not _tm.hechizos_mapa.usa_huella_hechizo(spell):
			continue
		var clave: StringName = StringName("canto_%d" % _pantalla._aliados.find(c))
		_huellas_canto[c] = clave
		arena.poner_huella(clave, _tm.hechizos_mapa.forma_hechizo(spell, c, vistos[c][2]), 0.0, Mod._THuellasRed.COLOR_CARGA, "mapa")


func _tick_circulos() -> void:
	var vistos: Dictionary = _casteos_vistos()
	_pintar_huellas_canto(vistos)
	if grietas == null:
		grietas = preload("res://scripts/ui/tactico/grietas_canto.gd").new(_tm)
	grietas.tick(vistos)
	for c in vistos:
		var spell: SpellData = vistos[c][0]
		var dichas: int = vistos[c][1]
		var circ = _circulos.get(c)
		if circ != null and (not is_instance_valid(circ) or (circ as CirculoMagico).acabando()):
			circ = null
		if circ != null and str((circ as CirculoMagico).receta.get("clave", "")) != SellosMagicos.clave_de(spell):
			(circ as CirculoMagico).apagar()
			circ = null
		if dichas <= 0:
			continue
		if circ == null:
			var cu: Node2D = _tm.cuerpo_de(c)
			if cu == null:
				continue
			circ = CirculoMagico.crear(cu, spell, Vector2(0.0, PoseJugador.PIES_BAJO_NODO))
			_circulos[c] = circ
		if (circ as CirculoMagico).frases_dichas() < dichas:
			(circ as CirculoMagico).a_la_frase(dichas)
	for c in _circulos.keys():
		if vistos.has(c) and int(vistos[c][1]) > 0:
			continue
		var circ2 = _circulos[c]
		if is_instance_valid(circ2) and not (circ2 as CirculoMagico).acabando():
			(circ2 as CirculoMagico).apagar()
		_circulos.erase(c)


# El conjuro de 'c' se acaba: 'disparo' = se suelta (fogonazo); si no, se ha recitado mal (se rompe). Si aun no
# habia circulo (falla la primera frase), sale uno para romperse.
func circulo_acaba(c: Combatant, disparo: bool, spell: SpellData = null) -> void:
	if spell == null:
		spell = (_pantalla._casteos.get(c, {}) as Dictionary).get("spell") as SpellData
	if grietas != null:
		grietas.acaba(c, disparo)
	# Para los espejos: viaja en la instantanea (circulos_para_red).
	if not _pantalla._espejo and spell != null:
		_fin_seq += 1
		_fines.append([_cod_circulo(c), disparo, IdsRed.de_o_texto(spell), _fin_seq])   # el hechizo: id, o con sus nodos (06/12)
		if _fines.size() > 4:
			_fines.pop_front()
	var circ = _circulos.get(c)
	if circ == null or not is_instance_valid(circ) or (circ as CirculoMagico).acabando():
		circ = null
		if disparo:
			return
		var cu: Node2D = _tm.cuerpo_de(c)
		if cu == null or spell == null:
			return
		circ = CirculoMagico.crear(cu, spell, Vector2(0.0, PoseJugador.PIES_BAJO_NODO))
	if disparo:
		(circ as CirculoMagico).disparar()
	else:
		(circ as CirculoMagico).fallar()
	_circulos.erase(c)


# --- EN RED: quien lleva la pelea manda los conjuros en curso y los finales; el espejo los pinta igual. ---
var _fines: Array = []            # [aliado, disparo, id del hechizo, seq]: los ultimos, por si se pierde una instantanea
var _fin_seq: int = 0
var _casteos_red: Dictionary = {} # ESPEJO: {Combatant: [SpellData, frases dichas]}
var _fin_visto: int = -1          # ESPEJO: el ultimo final ya pintado (-1 = aun no ha llegado ninguna)

func circulos_para_red() -> Dictionary:
	var cs: Array = []
	for c in _pantalla._casteos:
		var d: Dictionary = _pantalla._casteos[c]
		var i: int = _pantalla._aliados.find(c)
		if i >= 0 and d.get("spell") is SpellData:
			var pt = d.get("punto")
			cs.append([i, IdsRed.de_o_texto(d["spell"]), int(d.get("idx", 0))]
				+ ([(pt as Vector2).x, (pt as Vector2).y] if pt is Vector2 else []))
	# (10/11) y los florecidos que recitan (1000 + su indice), sin punto
	var vistos: Dictionary = _casteos_vistos()
	for c2 in vistos:
		if _pantalla._enemies.has(c2):
			cs.append([_cod_circulo(c2), IdsRed.de_o_texto(vistos[c2][0]), int(vistos[c2][1])])
	return {"c": cs, "f": _fines}


func aplicar_circulos_red(d: Dictionary) -> void:
	# Los finales primero: el circulo se cierra (o se rompe) antes de que la conciliacion lo apague.
	var fines: Array = d.get("f", [])
	var tope: int = _fin_visto
	for f in fines:
		var seq: int = int(f[3])
		tope = maxi(tope, seq)
		if _fin_visto < 0 or seq <= _fin_visto:
			continue   # al llegar a mitad no se repiten los de antes
		var quien: Combatant = _de_cod_circulo(int(f[0]))
		var sp = IdsRed.cargar_o_texto(f[2])
		if quien != null and sp is SpellData:
			circulo_acaba(quien, bool(f[1]), sp)
	_fin_visto = maxi(tope, 0)
	_casteos_red.clear()
	for c in d.get("c", []):
		var quien2: Combatant = _de_cod_circulo(int(c[0]))
		var sp2 = IdsRed.cargar_o_texto(c[1])
		if quien2 != null and sp2 is SpellData:
			_casteos_red[quien2] = [sp2, int(c[2]),
				Vector2(float(c[3]), float(c[4])) if (c as Array).size() >= 5 else null]


func _apagar_circulos() -> void:
	_pintar_huellas_canto({})
	if grietas != null:
		grietas.tick({})
	for c in _circulos:
		var circ = _circulos[c]
		if is_instance_valid(circ) and not (circ as CirculoMagico).acabando():
			(circ as CirculoMagico).apagar()
	_circulos.clear()
