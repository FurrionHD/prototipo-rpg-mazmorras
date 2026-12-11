# ============================================================
#  LOS NODOS DEL ESTALLIDO SOLAR (11/12; memoria arboles-magia-estallido-solar). Lo llama nodos_magia (mult, tras_hechizo),
#  hechizos_mapa.reparto_hechizo (reparto), turno_jugador (empieza_turno), charcos (turno_enemigo), combat_magia (cambiar y
#  soltar la Luna de mediodia), rarezas (la luna del Cazador llena con tu sol arriba) y StatsMath (el Cobijo de la luna).
#   A: Corazon del sol (2.o golpe al del centro), Amanecer lleno (+25 % si pilla a 3+), Contra la oscuridad (+30 %).
#   B: SEGUNDO AMANECER: el sol se queda en el cielo (sol_turnos): al empezar tu turno estalla (sol_golpe) sobre los de
#      dentro y cura (sol_cura) a tus aliados de dentro; Quemadura solar (cargas), Sol que crece (x1, x1,3, x1,6), Sol que
#      cura (limpia un estado). LUNA DE MEDIODIA: con tu sol arriba el hechizo pasa a ser la luna
#      (resources/spells/derivadas/luna_de_mediodia.tres): 3 turnos; sola = golpe de noche (30 % oscuridad) + cobijo
#      (esquiva); con el sol = ECLIPSE (30 % luz + 30 % oscuridad, cura + esquiva) y el sol aguanta lo que la luna.
#  Lo de los dibujos: el sol/eclipse del cielo (scripts/fx/sol_cielo.gd) y los HALOS de cada turno (golpe_cielo.gd, v5).
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")
const _TGolpe = preload("res://scripts/fx/golpe_cielo.gd")
const _TVista = preload("res://scripts/ui/magia/cielo_vista.gd")
const RUTA_LUNA := "res://resources/spells/derivadas/luna_de_mediodia.tres"
const TURNOS_LUNA := 3
const LUNA_GOLPE := 0.30          # golpe de noche (y la mitad de oscuridad del eclipse)
const ECLIPSE_LUZ := 0.30
const COBIJO := 0.15              # esquiva de mas de tus aliados bajo la luna
const QUEMA_CARGA := 0.08         # daño de luz recibido de mas por carga de Quemadura solar
const QUEMA_POR_TURNO := 0.10     # lo que quema cada turno por carga (del daño del Estallido)
const CRECE := [1.0, 1.3, 1.6]
const META_QUEMA := &"quemadura_solar"

var _pantalla: Pantalla
var _mag:
	get: return _pantalla.magia
var _soles: Dictionary = {}   # Combatant (quien lo lanzo) -> {spell, punto, radio, turnos, golpes, luna}
var vista   # cielo_vista: lo que se ve, en CADA pantalla (le llega por eventos de dibujo)


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla
	vista = _TVista.new(pantalla)
	StatsMath.esquiva_extra_campo = _cobijo


# --- A: el reparto (Corazon del sol, Amanecer lleno, Contra la oscuridad) ---
func reparto(spell: SpellData, out: Array) -> void:
	if out.is_empty():
		return
	if spell.amanecer_lleno > 0.0 and out.size() >= 3:
		for r in out:
			r["escala"] = float(r["escala"]) * (1.0 + spell.amanecer_lleno)
	if spell.contra_oscuridad > 0.0:
		for r in out:
			if (r["c"] as Combatant).elemento == Elementos.Elemento.OSCURIDAD:
				r["escala"] = float(r["escala"]) * (1.0 + spell.contra_oscuridad)
	if spell.corazon_sol > 0.0:   # el primero del reparto es el mas cercano al centro
		var dos: Dictionary = (out[0] as Dictionary).duplicate()
		dos["escala"] = float(dos["escala"]) * spell.corazon_sol
		dos["corazon"] = true
		out.append(dos)


# Quemadura solar: +8 % de daño de LUZ por carga (a todo golpe de luz de tus magias).
func mult(spell: SpellData, o: Combatant) -> float:
	if spell == null or o == null or spell.elemento != Elementos.Elemento.LUZ:
		return 1.0
	return 1.0 + QUEMA_CARGA * float(_cargas(o))


# --- B: el sol que se queda ---
func tras_hechizo(spell: SpellData, punto: Variant, en_mapa: bool) -> void:
	var yo: Combatant = _mag._lanza()
	if spell.sol_turnos <= 0 or not en_mapa or not (punto is Vector2) or yo == null:
		return
	_apagar(yo)
	_soles[yo] = {"spell": spell, "punto": punto, "radio": spell.forma_radio, "turnos": spell.sol_turnos, "golpes": 0,
		"luna": 0}
	_dibujo(yo, CombatFX.Estilo.ARBOL_SOL, float(spell.forma_radio) / 100.0, punto)
	_arrancar()
	_pantalla._log_extra("☀ El sol de %s se queda en el cielo (%d turnos)." % [yo.nombre, spell.sol_turnos])


func sol_arriba() -> bool:
	for c in _soles:
		if int(_soles[c]["turnos"]) > 0:
			return true
	return false


# Al empezar el turno de 'c': estalla su sol (o su luna, o el eclipse). true = no queda ningun enemigo.
func empieza_turno(c: Combatant) -> bool:
	if _pantalla._espejo or c == null or not _soles.has(c):
		return false
	var st: Dictionary = _soles[c]
	var hay_sol: bool = int(st["turnos"]) > 0
	var hay_luna: bool = int(st["luna"]) > 0
	if not hay_sol and not hay_luna:
		_apagar(c)
		return false
	var spell: SpellData = st["spell"]
	var dentro: Array = _enemigos_dentro(st)
	var clase: int = _TGolpe.Clase.ECLIPSE if hay_sol and hay_luna else (_TGolpe.Clase.SOL if hay_sol else _TGolpe.Clase.LUNA)
	if c.is_alive():
		_dibujo(c, CombatFX.Estilo.ARBOL_HALO, float(clase + 1) * 0.5)   # los halos, delante de sus golpes
		match clase:
			_TGolpe.Clase.SOL:
				var f: float = spell.sol_golpe * (CRECE[mini(int(st["golpes"]), 2)] if spell.sol_crece else 1.0)
				_pantalla._log_extra("☀ El sol de %s vuelve a estallar." % c.nombre)
				for e in dentro:
					_pegar(c, e, spell, f, Elementos.Elemento.LUZ)
			_TGolpe.Clase.LUNA:
				_pantalla._log_extra("🌕 La luna de %s: golpe de noche." % c.nombre)
				for e in dentro:
					_pegar(c, e, spell, LUNA_GOLPE, Elementos.Elemento.OSCURIDAD)
			_TGolpe.Clase.ECLIPSE:
				_pantalla._log_extra("🌑 ECLIPSE: luz y sombra a la vez.")
				for e in dentro:
					_pegar(c, e, spell, ECLIPSE_LUZ, Elementos.Elemento.LUZ)
					if e.is_alive():
						_pegar(c, e, spell, LUNA_GOLPE, Elementos.Elemento.OSCURIDAD)
		if hay_sol:
			_curar(st, spell)
			if spell.quemadura_solar:
				for e in dentro:
					if e.is_alive():
						_quemar(e, c, spell)
	st["golpes"] = int(st["golpes"]) + 1
	st["turnos"] = maxi(int(st["turnos"]) - 1, 0)
	st["luna"] = maxi(int(st["luna"]) - 1, 0)
	if int(st["turnos"]) <= 0 and hay_sol:
		_se_pone(c, st)
	if int(st["turnos"]) <= 0 and int(st["luna"]) <= 0:
		_apagar(c)
	else:
		_ver(c, st)
	for e in dentro:
		if not e.is_alive():
			_pantalla.muertes._morir_enemigo(e)
	_arrancar()
	return _pantalla._vivos().is_empty()


# --- LUNA DE MEDIODIA ---
# Al ELEGIR el hechizo: con tu sol arriba y el nodo, sale la luna (lleva la ficha del Estallido en una meta para su daño).
func cambiar_hechizo(spell: SpellData, quien: Combatant) -> SpellData:
	if spell == null or not spell.luna_mediodia or quien == null or not _soles.has(quien) or int(_soles[quien]["turnos"]) <= 0:
		return spell
	var luna: SpellData = (load(RUTA_LUNA) as SpellData).duplicate()
	luna.set_meta(&"estallido", spell)
	luna.coste_mana = maxi(1, int(round(spell.coste_mana * 0.5)))   # 2 frases de las 4 de tu Estallido: la mitad de su mana
	return luna


func es_luna(spell: SpellData) -> bool:
	return spell != null and spell.has_meta(&"estallido")


# Al SOLTARLA: no hace daño ella; pone la luna donde esta (o estaba) tu sol. true = era la luna (no sigue el hechizo).
func soltar_luna(spell: SpellData, quien: Combatant) -> bool:
	if not es_luna(spell):
		return false
	if not _soles.has(quien):
		_pantalla._log_extra("🌕 La luna sale, pero ya no hay sol ni sitio donde ponerse.")
		return true
	var st: Dictionary = _soles[quien]
	st["luna"] = TURNOS_LUNA
	if int(st["turnos"]) > 0:
		st["turnos"] = TURNOS_LUNA   # el eclipse dura lo que la luna: el sol aguanta con ella
		_pantalla._log_extra("🌑 %s pone la luna delante del sol: ECLIPSE %d turnos." % [quien.nombre, TURNOS_LUNA])
	else:
		_pantalla._log_extra("🌕 %s saca la luna a mediodía: %d turnos." % [quien.nombre, TURNOS_LUNA])
	_dibujo(quien, CombatFX.Estilo.ARBOL_LUNA, 1.0 if int(st["turnos"]) > 0 else 0.5)   # sale de su mano
	_arrancar()
	return true


# El Cobijo de la luna (StatsMath.prob_esquiva): tus aliados dentro de una luna (sola o en eclipse) esquivan mas.
func _cobijo(d: Combatant) -> float:
	if d == null or not _pantalla._aliados.has(d):
		return 0.0
	for c in _soles:
		var st: Dictionary = _soles[c]
		if int(st["luna"]) > 0 and _dentro(st, d):
			return COBIJO
	return 0.0


# --- QUEMADURA SOLAR (en cargas, en una meta del enemigo) ---
func _cargas(o: Combatant) -> int:
	return int((o.get_meta(META_QUEMA) as Dictionary).get("cargas", 0)) if o.has_meta(META_QUEMA) else 0


func _quemar(e: Combatant, de: Combatant, spell: SpellData) -> void:
	var n: int = _cargas(e) + 1
	e.set_meta(META_QUEMA, {"cargas": n, "de": de, "spell": spell})
	if e.has_status(StatusEffects.Id.SIGILO):
		e.quitar_estado(StatusEffects.Id.SIGILO)
	_pantalla._log_extra("☀ Quemadura solar en %s (%d)." % [_pantalla._etq(e), n])


# Al empezar el turno de un enemigo: le quema (mas con las cargas). Lo llama charcos.charcos_turno_enemigo.
func turno_enemigo(e: Combatant) -> void:
	if _pantalla._espejo or e == null or not e.has_meta(META_QUEMA):
		return
	var q: Dictionary = e.get_meta(META_QUEMA)
	var de: Combatant = q.get("de")
	if de == null or not is_instance_valid(de):
		e.remove_meta(META_QUEMA)
		return
	_pegar(de, e, q["spell"], QUEMA_POR_TURNO * float(q["cargas"]), Elementos.Elemento.LUZ)
	if not e.is_alive():
		_pantalla.muertes._morir_enemigo(e)


# El sol se pone: los quemados se quedan Lentos un turno y se les va la Quemadura solar.
func _se_pone(c: Combatant, st: Dictionary) -> void:
	_pantalla._log_extra("☀ El sol de %s se pone." % c.nombre)
	for e in _pantalla._vivos():
		if e.has_meta(META_QUEMA) and (e.get_meta(META_QUEMA) as Dictionary).get("de") == c:
			e.remove_meta(META_QUEMA)
			e.apply_status(StatusEffects.Id.LENTO, 1)


# --- AYUDAS ---
func _dentro(st: Dictionary, c: Combatant) -> bool:
	var circ = CombatFormas.circulo(st["punto"], float(st["radio"]))
	return circ.toca(_pantalla.turno_mapa.bulto_de(c))


func _enemigos_dentro(st: Dictionary) -> Array:
	var out: Array = []
	for e in _pantalla._vivos():
		if _dentro(st, e):
			out.append(e)
	return out


func _curar(st: Dictionary, spell: SpellData) -> void:
	if spell.sol_cura <= 0.0:
		return
	for a in _pantalla._aliados:
		var al: Combatant = a
		if not al.is_alive() or not _dentro(st, al):
			continue
		al.heal(al.max_hp * spell.sol_cura)
		if spell.sol_limpia:
			al.limpiar_debuffs(1)
		_pantalla._log_extra("☀ El sol cura a %s." % al.nombre)
	_pantalla._update_hp()


# Un golpe de 'f' del daño del Estallido, de 'elem', fuera del lanzamiento (como nodos_venablo._pegar).
func _pegar(de: Combatant, e: Combatant, spell: SpellData, f: float, elem: int) -> void:
	var sp: SpellData = spell.duplicate()
	sp.dano_base = spell.dano_base * f
	sp.elemento = elem
	var d: float = float(StatsMath.resolve_spell(de, e, sp, elem, 1.0).get("damage", 0.0))
	if elem == Elementos.Elemento.LUZ:
		d *= mult(sp, e)
	if d <= 0.0:
		return
	e.take_damage(d)
	_pantalla.pasivas_mult._apuntar_dano(e, d, de)
	# (el dibujo lo ponen los halos: el golpe va con un estilo de adorno con peso 0, que no pinta nada)
	_pantalla.efectos._fx_golpe(de, e, d, false, false, elem, CombatFX.Estilo.ARBOL_TRUENO, 0.0, true)


# --- DIBUJOS: la sala no pinta; manda eventos de dibujo que pinta cada pantalla (cielo_vista) ---
# Un evento de dibujo del lanzador a si mismo, sin daño (viaja a los jugadores como un golpe mas).
func _dibujo(c: Combatant, estilo: int, peso: float, punto: Vector2 = Vector2.ZERO) -> void:
	_pantalla.efectos._fx_golpe(c, c, 0.0, false, false, Elementos.Elemento.LUZ, estilo, peso, true, "",
		AbilityData.Gesto.AUTO, null, _TVista.cifrar(punto))


# Lo que se queda en la cola fuera del lanzamiento (el sol al acabar, la luna, el turno): que se vea y que viaje ya.
func _arrancar() -> void:
	if _pantalla._fx != null and not _pantalla._fx.ocupada() and not _pantalla._fx._cola.is_empty():
		_pantalla._fx.arrancar_cola()
		_pantalla.espejo.impactos_red._soltar_impactos_red()


# Lo que hay en el cielo: sol, luna sola o eclipse.
func _ver(c: Combatant, st: Dictionary) -> void:
	var hay_sol: bool = int(st["turnos"]) > 0
	var hay_luna: bool = int(st["luna"]) > 0
	var cielo: int = _TVista.Cielo.ECLIPSE if hay_sol and hay_luna else (_TVista.Cielo.SOL if hay_sol else _TVista.Cielo.LUNA)
	_dibujo(c, CombatFX.Estilo.ARBOL_CIELO, float(cielo) * 0.5)


func _apagar(c: Combatant) -> void:
	if not _soles.has(c):
		return
	_soles.erase(c)
	_dibujo(c, CombatFX.Estilo.ARBOL_CIELO, 0.0)
