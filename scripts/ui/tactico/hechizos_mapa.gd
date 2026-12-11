# ============================================================
# LOS HECHIZOS EN EL MAPA: huellas, recolocar, iman y a quien caen
# (tema de combat_tactico.gd: combat.turno_mapa.hechizos_mapa; llega a el por _tm)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# ------------------------------------------------------------
#  LOS HECHIZOS EN EL MAPA (26/09): se apuntan AL ELEGIRLOS y caen en ese sitio al soltarlos
# ------------------------------------------------------------
# La huella de un hechizo es la de una habilidad hecha con los campos de su ficha: asi el apuntado, la huella
# que ven los demas y el reparto son los mismos que ya funcionan con las armas.
var _huellas_hechizo: Dictionary = {}   # SpellData -> AbilityData

func usa_huella_hechizo(spell: SpellData) -> bool:
	return spell != null and spell.forma_apunte >= 0 and spell.forma >= 0


func huella_hechizo(spell: SpellData) -> AbilityData:
	if not _huellas_hechizo.has(spell):
		_huellas_hechizo[spell] = crear_huella_hechizo(spell)
	return _huellas_hechizo[spell]


# La huella de un hechizo, sin pelea por medio: la pelea y el conjuro cargado del mapa (conjuro_cargado.gd).
static func crear_huella_hechizo(spell: SpellData) -> AbilityData:
	var ab := AbilityData.new()
	ab.nombre = spell.nombre
	ab.forma = spell.forma
	ab.forma_apunte = spell.forma_apunte
	ab.forma_radio = spell.forma_radio
	ab.forma_apertura = spell.forma_apertura
	ab.forma_rango = spell.forma_rango
	ab.forma_ancho = spell.forma_ancho
	ab.forma_solo_primero = spell.forma_solo_primero
	ab.forma_a_aliados = spell.forma_a_aliados
	# A UNO de los tuyos (Vendaje, Filos) salvo que caiga ALREDEDOR de ti: entonces es a todos los que pille (Fortaleza).
	if spell.forma_a_aliados and spell.forma_apunte != CombatFormas.Apunte.ALREDEDOR:
		ab.objetivo_aliado = AbilityData.Objetivo.ALIADO
	# CON IMAN, la de verdad llega hasta donde engancha: al soltarla puede ir a por uno que estaba en el borde de la zona
	# (ver punto_con_iman). Lo que se apunta sigue con su alcance de siempre (huella_apunte_hechizo).
	if spell.forma_iman > 0.0 and int(spell.forma_apunte) == CombatFormas.Apunte.LIBRE:
		ab.forma_rango = spell.forma_rango + spell.forma_iman
	return ab


# LO QUE SE VE AL APUNTAR un hechizo con IMAN (SpellData.forma_iman): su zona de enganche (el circulo o la franja), no el
# puntito o la linea fina de verdad. Sin iman, la de siempre.
var _huellas_iman: Dictionary = {}   # SpellData -> AbilityData

func huella_apunte_hechizo(spell: SpellData) -> AbilityData:
	if spell == null or (spell.forma_iman <= 0.0 and not a_un_aliado(spell)):
		return huella_hechizo(spell)
	if not _huellas_iman.has(spell):
		_huellas_iman[spell] = crear_huella_apunte(spell)
	return _huellas_iman[spell]


static func crear_huella_apunte(spell: SpellData) -> AbilityData:
	var ab: AbilityData = crear_huella_hechizo(spell)
	if spell.forma_iman <= 0.0 and not a_un_aliado(spell):
		return ab
	ab = ab.duplicate()
	ab.forma_rango = spell.forma_rango
	# A UNO DE LOS TUYOS (Filos, Mantos, Vendaje; 30/10, el jefe: "seleccionas un aliado y se le lanza independientemente
	# de donde este"): un circulo con iman para elegirle (el mas cercano a su centro, aliados_de_huella), en toda la zona.
	if a_un_aliado(spell):
		ab.forma = CombatFormas.Tipo.CIRCULO
		ab.forma_radio = spell.forma_iman if spell.forma_iman > 0.0 else RADIO_ELEGIR_ALIADO
		ab.forma_rango = ALCANCE_ELEGIR_ALIADO
		return ab
	if int(spell.forma) == CombatFormas.Tipo.LINEA:
		ab.forma_ancho = spell.forma_iman
	else:
		ab.forma = CombatFormas.Tipo.CIRCULO
		ab.forma_radio = spell.forma_iman
	ab.forma_solo_primero = true
	ab.set_meta(&"iman", true)
	return ab


# Lo que mide el circulo con el que se elige a uno de los tuyos, y hasta donde llega (toda la zona).
const RADIO_ELEGIR_ALIADO := 36.0
const ALCANCE_ELEGIR_ALIADO := 4000.0

# ¿Va a UNO de los tuyos, elegido? (Filos, Mantos, Vendaje: no la Fortaleza ni el Manto prismatico, que van alrededor).
static func a_un_aliado(spell: SpellData) -> bool:
	return spell != null and spell.forma_a_aliados and int(spell.forma_apunte) != CombatFormas.Apunte.ALREDEDOR


# ------------------------------------------------------------
#  RECOLOCAR AL LANZARLA (30/10, el jefe: "justo cuando te pone lanzar, que te deje clicar el circulo y moverlo")
# ------------------------------------------------------------
# Al salir "Lanzar", la huella del conjuro se puede arrastrar: un circulo se mueve hasta REAPUNTE_PX_POR_FRASE por cada
# frase del hechizo, una linea o un cono gira hasta REAPUNTE_GRADOS_POR_FRASE por frase (las largas, que dan mas tiempo
# al enemigo para moverse, se pueden corregir mas). Lo recorta tambien quien lleva la pelea (punto_reapuntado).
const REAPUNTE_PX_POR_FRASE := 30.0
const REAPUNTE_GRADOS_POR_FRASE := 15.0

# ¿Se puede recolocar este conjuro? Los que se apuntan en el suelo; no los de alrededor de ti ni los de un aliado.
func se_recoloca(spell: SpellData) -> bool:
	return spell != null and usa_huella_hechizo(spell) and not spell.forma_a_aliados \
		and int(spell.forma_apunte) != CombatFormas.Apunte.ALREDEDOR


# 'nuevo' recortado al margen del conjuro desde 'base' (donde se apunto): en un circulo, a como mucho N px; en una linea
# o un cono, girado como mucho N grados alrededor de quien lo lanza (a la misma distancia de antes).
func punto_reapuntado(spell: SpellData, c: Combatant, base: Vector2, nuevo: Vector2) -> Vector2:
	if not se_recoloca(spell):
		return base
	var frases: float = float(maxi(spell.longitud(), 1))
	if int(spell.forma_apunte) == CombatFormas.Apunte.LIBRE:
		return base + (nuevo - base).limit_length(REAPUNTE_PX_POR_FRASE * frases)
	var pies: Vector2 = _tm.pies_de(c)
	var v0: Vector2 = base - pies
	var v1: Vector2 = nuevo - pies
	if v0.length_squared() < 0.01 or v1.length_squared() < 0.01:
		return base
	var tope_a: float = deg_to_rad(REAPUNTE_GRADOS_POR_FRASE * frases)
	return pies + v0.rotated(clampf(v0.angle_to(v1), -tope_a, tope_a))


var _recolocar: Dictionary = {}   # {spell, c, base, punto, arrastrando} mientras se puede arrastrar
const CLAVE_RECOLOCAR := &"recolocar"

func empezar_recolocar(spell: SpellData, c: Combatant, base: Vector2) -> void:
	acabar_recolocar()
	if not se_recoloca(spell) or c == null:
		return
	_recolocar = {"spell": spell, "c": c, "base": base, "punto": base, "arrastrando": false}
	_pintar_recolocar()


func acabar_recolocar() -> void:
	if _recolocar.is_empty():
		return
	_recolocar = {}
	var arena: ArenaCombate = _tm._arena()
	if arena != null:
		arena.quitar_huella(CLAVE_RECOLOCAR)


func recolocando() -> bool:
	return not _recolocar.is_empty()


# Donde queda el conjuro tras arrastrarlo (null si no se esta recolocando o no se ha movido).
func punto_recolocado():
	if _recolocar.is_empty() or (_recolocar["punto"] as Vector2).is_equal_approx(_recolocar["base"]):
		return null
	return _recolocar["punto"]


# Arrastrarlo a mano (las pruebas, y lo que haria el raton): de donde esta a 'nuevo', recortado al margen.
func arrastrar_recolocar(nuevo: Vector2) -> void:
	if _recolocar.is_empty():
		return
	_recolocar["punto"] = punto_reapuntado(_recolocar["spell"], _recolocar["c"], _recolocar["base"], nuevo)
	_pintar_recolocar()


func _pintar_recolocar() -> void:
	var arena: ArenaCombate = _tm._arena()
	if arena == null or _recolocar.is_empty():
		return
	arena.poner_huella(CLAVE_RECOLOCAR, forma_hechizo(_recolocar["spell"], _recolocar["c"], _recolocar["punto"]), 0.0)


# El raton/dedo sobre la huella: pinchar la coge, mover la arrastra (recortada al margen), soltar la deja.
func input_recolocar(event: InputEvent) -> bool:
	if _recolocar.is_empty():
		return false
	var spell: SpellData = _recolocar["spell"]
	var c: Combatant = _recolocar["c"]
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if _pantalla.get_viewport().gui_get_hovered_control() is BaseButton:
				return false   # el boton de Lanzar es del boton
			var raton: Vector2 = _tm.apuntado._raton_en_mundo()
			var f = forma_hechizo(spell, c, _recolocar["punto"])
			if f.toca(Rect2(raton - Vector2(6, 6), Vector2(12, 12))):
				_recolocar["arrastrando"] = true
				_recolocar["agarre"] = (_recolocar["punto"] as Vector2) - raton
				return true
			return false
		if bool(_recolocar["arrastrando"]):
			_recolocar["arrastrando"] = false
			return true
	if event is InputEventMouseMotion and bool(_recolocar["arrastrando"]):
		var nuevo: Vector2 = _tm.apuntado._raton_en_mundo()
		# Un circulo se coge por donde se pincho (su centro se mueve lo mismo que el raton); una linea, hacia el raton.
		if int(spell.forma_apunte) == CombatFormas.Apunte.LIBRE:
			nuevo += _recolocar.get("agarre", Vector2.ZERO)
		arrastrar_recolocar(nuevo)
		return true
	return false

func reelegir_aliado(spell: SpellData, c: Combatant) -> void:
	# El que lo lanza es quien apunta. En el espejo, la peticion de lanzar no pasa por empezar_turno: sin esto no habria
	# cuerpo desde el que apuntar.
	if c != null and _tm._quien != c:
		var cuerpo: Node2D = _tm.cuerpo_de(c)
		if cuerpo != null:
			_tm._quien = c
			_tm._cuerpo = cuerpo
	_tm.apuntado._reeligiendo = spell
	_tm.apuntado.apuntar(huella_apunte_hechizo(spell))
	if _tm._apuntando == null:
		_tm.apuntado._reeligiendo = null

func apuntar_sitio(spell: SpellData, c: Combatant, al_elegir: Callable) -> void:
	if c != null and _tm._quien != c:
		var cuerpo: Node2D = _tm.cuerpo_de(c)
		if cuerpo != null:
			_tm._quien = c
			_tm._cuerpo = cuerpo
	_tm.apuntado._al_elegir_sitio = al_elegir
	_tm.apuntado._sitio_hechizo = spell
	_tm.apuntado.apuntar(huella_apunte_hechizo(spell))
	if _tm._apuntando == null:
		_tm.apuntado._al_elegir_sitio = Callable()
	elif is_instance_valid(_tm.apuntado._boton_volver):
		_tm.apuntado._boton_volver.visible = false   # el conjuro ya esta en marcha: no hay menu al que volver


func confirmar_sitio(punto: Vector2) -> void:
	# (10/11) PROVOCADO: el conjuro tiene que pillar a quien te provoco; si no, se queda apuntando y lo dice.
	_tm.apunte = punto
	_tm._hay_apunte = true
	if _tm.apuntado._bloqueo_provocacion(_tm._apuntando) != "":
		_tm.apuntado._avisar_bloqueo()
		return
	var al_elegir: Callable = _tm.apuntado._al_elegir_sitio
	_tm.apuntado._al_elegir_sitio = Callable()
	_tm.apuntado._dejar_de_apuntar()
	al_elegir.call(punto)


# EL IMAN AL SOLTARLA: si alguien esta en la zona de enganche apuntada en 'punto', el punto pasa a SU cuerpo (el mas
# cercano al centro en un circulo, el primero que se cruza en una linea) y la magia sale hacia el como siempre. Nadie
# dentro = el punto de siempre (cae donde se apunto).
func punto_con_iman(spell: SpellData, c: Combatant, punto: Vector2) -> Vector2:
	if spell == null or spell.forma_iman <= 0.0 or spell.forma_a_aliados or not usa_huella_hechizo(spell):
		return punto
	var ab: AbilityData = huella_apunte_hechizo(spell)
	# (30/10) El iman no engancha a quien esta en las sombras (le delataria); el area, si le cae, le da igual.
	var rep: Array = _tm.formas_golpe._reparto_en(ab, c, _tm.formas_golpe.forma_de(ab, c, punto)).filter(func(r): return not (r["c"] as Combatant).no_elegible())
	if rep.is_empty():
		return punto
	return _tm.bulto_de(rep[0]["c"]).get_center()


# Elegiste un hechizo con huella: a apuntar. Al confirmar se empieza a recitar (combat_magia._elegir_hechizo).
func apuntar_hechizo(spell: SpellData, aliado: Combatant) -> void:
	_tm.apuntado._hechizo_apuntado = [spell, aliado]
	_tm.apuntado.apuntar(huella_apunte_hechizo(spell))
	if _tm._apuntando == null:
		_tm.apuntado._hechizo_apuntado = []


# La forma del hechizo lanzado por 'c' hacia 'punto', desde sus pies (con las cuñas puestas).
func forma_hechizo(spell: SpellData, c: Combatant, punto: Vector2) -> RefCounted:
	var f = _tm.formas_golpe.forma_de(huella_hechizo(spell), c, punto)
	f.cunas = spell.forma_cunas
	# El centro, en la rejilla de 1/16 de px en la que viaja por red: la Andanada saca de el donde caen sus bolas
	# (MagiaAire.puntos_andanada) y tiene que salir IGUAL aqui y en el espejo.
	f.centro = (f.centro * 16.0).round() / 16.0
	# DE DONDE SALE lo que se lanza a un CIRCULO (la chispa del Estallido): el circulo no guarda su origen y por red
	# solo viaja el centro, asi que en su 'ancho' (que el circulo no usa) va lo lejos que esta de ti, hacia atras por
	# su 'dir'. Ver MagiaMayor.origen.
	if f.tipo == CombatFormas.Tipo.CIRCULO:
		f.ancho = roundf(_tm.pies_de(c).distance_to(f.centro) * 16.0) / 16.0
		# (10/12) LAS BOLAS DE LA ANDANADA, en la forma: con Mas bolas / Oracion corta no son 4, y asi el dibujo y el espejo
		# (bolas_de) caen en los mismos puntos que los golpes.
		if spell.dispersa and spell.forma_salpicon <= 0.0:
			f.puntos = MagiaAire.puntos_andanada(f, _pantalla.magia.nodos_magia.poco.bolas_ahora(spell))
	return f


# A QUIEN LE CAE y con cuanto: [{c, escala}], ordenados como las habilidades (el primero es el principal).
# La escala es el multiplicador de daño: el de su cuña si el cono va por cuñas, si no dano_objetivo. Vacio =
# no hay nadie donde cae: se pierde contra el suelo.
func reparto_hechizo(spell: SpellData, c: Combatant, punto: Vector2) -> Array:
	if spell.forma_a_aliados:
		return []   # va a uno de los tuyos (el elegido al apuntar), no pilla enemigos
	var f = forma_hechizo(spell, c, punto)
	var out: Array = _tm.formas_golpe._reparto_en(huella_hechizo(spell), c, f)
	for d in out:
		var esc: float = spell.dano_objetivo
		if spell.forma_cunas > 1 and not spell.forma_escalas.is_empty():
			var k: int = f.cuna_de(_tm.bulto_de(d["c"]))
			esc = spell.forma_escalas[clampi(k, 0, spell.forma_escalas.size() - 1)]
		elif spell.forma_caida.size() >= 2:
			esc = lerpf(spell.forma_caida[0], spell.forma_caida[1], lejania_al_centro(f, d["c"]))
		d["escala"] = esc
	_pantalla.magia.nodos_magia.mar.geiser(spell, out)   # (11/12) Geiser (Mar de brasas)
	_pantalla.magia.nodos_magia.venablo.reparto(spell, out)   # (11/12) Atraviesa desde el cielo (Venablo)
	_pantalla.magia.nodos_magia.estallido.reparto(spell, out)   # (11/12) Corazon del sol, Amanecer lleno, Contra la oscuridad
	return out


# Lo lejos del centro de un circulo que queda un cuerpo: 0 en medio, 1 en el borde (por su punto mas cercano).
func lejania_al_centro(f, c: Combatant) -> float:
	var r: Rect2 = _tm.bulto_de(c)
	var cerca := Vector2(clampf(f.centro.x, r.position.x, r.end.x), clampf(f.centro.y, r.position.y, r.end.y))
	return clampf(cerca.distance_to(f.centro) / maxf(f.radio, 1.0), 0.0, 1.0)


# LOS DE DENTRO de un hechizo disperso (la Tormenta), para repartir sus golpes al azar entre ellos.
func dentro_del_hechizo(spell: SpellData, c: Combatant, punto: Vector2) -> Array:
	var out: Array = []
	for d in _tm.formas_golpe._reparto_en(huella_hechizo(spell), c, forma_hechizo(spell, c, punto)):
		out.append(d["c"])
	return out


# LOS QUE SALPICA un golpe sobre 'c' (el rayo de la Tormenta): los vivos a 'radio' px de su cuerpo, sin el.
func vecinos_de(c: Combatant, radio: float) -> Array:
	var out: Array = []
	var r: Rect2 = _tm.bulto_de(c).grow(radio)
	# (10/11) los de SU bando: el salpicon de un hechizo de tu florecido cae entre los tuyos
	for e in (_pantalla._aliados_vivos() if _pantalla._aliados.has(c) else _pantalla._vivos()):
		if e != c and r.intersects(_tm.bulto_de(e)):
			out.append(e)
	return out


# LOS TUYOS QUE PILLA LA HUELLA de un hechizo de apoyo en area (Fortaleza alrededor de ti), en el orden de siempre.
func aliados_hechizo(spell: SpellData, c: Combatant) -> Array:
	var ab: AbilityData = huella_hechizo(spell)
	var lista: Array = []
	var f = forma_hechizo(spell, c, _tm.pies_de(c))
	for al in _pantalla._aliados_vivos():
		var r: Rect2 = _tm.bulto_de(al)
		if f.toca(r):
			lista.append(al)
	return lista


# LOS QUE SE CRUZA UN PROYECTIL (una linea de solo_primero), en orden desde quien lo lanza: a donde siguen los
# golpes que sobran si el primero cae (el Pulso arcano).
func fila_del_proyectil(spell: SpellData, c: Combatant, punto: Vector2) -> Array:
	var ab: AbilityData = huella_hechizo(spell).duplicate()
	ab.forma_solo_primero = false
	var out: Array = []
	for d in _tm.formas_golpe._reparto_en(ab, c, forma_hechizo(spell, c, punto)):
		out.append(d["c"])
	# De cerca a lejos desde quien lo lanza (el reparto ordena por el centro de la huella).
	var pies: Vector2 = _tm.pies_de(c)
	out.sort_custom(func(x, y): return _tm.bulto_de(x).get_center().distance_squared_to(pies) < _tm.bulto_de(y).get_center().distance_squared_to(pies))
	return out


# EL SIGUIENTE ESLABON de una cadena (la Descarga): el vivo mas cercano a 'desde' que no este en 'ya', a no
# mas de 'maximo' px entre cuerpos. null = no hay a quien saltar. A igualdad, el de menor indice.
func siguiente_en_cadena(desde: Combatant, ya: Array, maximo: float) -> Combatant:
	var mejor: Combatant = null
	var d_mejor: float = INF
	# (10/11) salta por el bando de 'desde' (la cadena de tu florecido, entre los tuyos)
	for e in (_pantalla._aliados_vivos() if _pantalla._aliados.has(desde) else _pantalla._vivos()):
		if ya.has(e) or e.no_elegible():
			continue   # (30/10) la cadena salta a quien se ve
		var d: float = _tm.hueco_entre(desde, e)
		if d <= maximo and d < d_mejor - 0.001:
			mejor = e
			d_mejor = d
	return mejor
