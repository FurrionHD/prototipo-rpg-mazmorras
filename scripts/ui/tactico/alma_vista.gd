# ============================================================
#  alma_vista.gd -- COMO SE VE EL REY INMORTAL (14/12/2026, memoria minotauro-mutante): su alma y sus circulos
# ============================================================
#  TODO sale de lo que ya viaja (su alma y 'recompone' en la instantanea, lo que carga y su huella): cada pantalla lo pinta por
#  su cuenta, igual en el jugador que en la sala.
#    - SU CUERPO segun el alma que se VE (espera al golpe): entera / a medias / rota (SpritesEnemigo, variantes 'medio' y 'sin_alma')
#    - SE ROMPE: el fogonazo en el pecho (y la cadena de su barra se parte: cadena_almas.gd)
#    - SE DESMORONA cuando aterriza el golpe que le deja a 0; se queda en el monton con la llama; y en su turno SE RECOMPONE
#    - EL CIRCULO MAGICO mientras carga, en el sitio de su huella
extends RefCounted

const _TAlma = preload("res://scripts/core/combatant/alma.gd")
const _TCadena = preload("res://scripts/ui/cadena_almas.gd")
const HOJAS := "minotauro_rey"
const CIRCULOS := {1: "circulo_centro", 2: "circulo_anillo", 3: "circulo_toros", 4: "circulo_caida"}
const MEDIO := 0.55          # por debajo de esta parte del alma, el cuerpo 'medio'
const TOPE_GOLPE := 1.5      # s que espera al golpe que lo tumba antes de desmoronarse igual
const ALTO_PECHO := 72.0     # px de sus pies a la llama

enum Fase { EN_PIE, MONTON, LEVANTA }

const Pantalla = preload("res://scripts/ui/combat.gd")
var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa

var _de: Dictionary = {}       # Combatant -> {fase, t, variante, circulo, hab, tenue, cadena}
var _centros: Dictionary = {}  # en el jugador: Combatant -> donde cae lo que carga (huellas_red)


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


func anotar_carga(c: Combatant, f) -> void:
	if c != null and c.alma_max > 0.0:
		_centros[c] = f.centro


func olvidar() -> void:
	for e in _de:
		_quitar_circulo(_de[e])
	_de.clear()
	_centros.clear()


func tick(delta: float) -> void:
	for e in _pantalla._enemies:
		if e.alma_max <= 0.0:
			continue
		var cu: Node2D = _tm.cuerpo_de(e)
		if not _de.has(e):
			_de[e] = {"fase": Fase.EN_PIE, "t": 0.0, "variante": &"", "circulo": null, "hab": 0, "tenue": null, "cadena": null}
		var s: Dictionary = _de[e]
		_cadena(e, s)
		_sin_roja(e)
		if cu == null:
			continue
		_circulo(e, s)
		if e.is_alive():
			_fase(e, cu, s, delta * _pantalla._vel_pelea)
		_cuerpo(e, cu, s)


# ------------------------------------------------------------------ DESMORONARSE Y LEVANTARSE
func _fase(e: Combatant, cu: Node2D, s: Dictionary, delta: float) -> void:
	s["t"] = float(s["t"]) + delta
	match int(s["fase"]):
		Fase.EN_PIE:
			if e.recompone <= 0:
				s["t"] = 0.0
			elif e.vida_vista() <= e.max_hp * 0.01 or float(s["t"]) >= TOPE_GOLPE:   # ha bajado la barra: se ha visto el golpe
				s["fase"] = Fase.MONTON
				s["t"] = 0.0
				_tm.gestos.gesto_bicho_en_mapa(e, &"rey_desmorona>rey_monton", -1.0, false, true)
		Fase.MONTON:
			if e.recompone <= 0 and float(s["t"]) >= 1.0:
				s["fase"] = Fase.LEVANTA
				s["t"] = 0.0
				_tm.caidos._gestos_bicho.erase(cu)   # (el monton se sostiene solo: se le suelta)
				_tm.gestos.gesto_bicho_en_mapa(e, &"rey_recompone", -1.0)
		Fase.LEVANTA:
			if float(s["t"]) >= 0.95:
				s["fase"] = Fase.EN_PIE
				s["t"] = 0.0


# ------------------------------------------------------------------ SU CUERPO, segun el alma
func _cuerpo(e: Combatant, cu: Node2D, s: Dictionary) -> void:
	if int(s["fase"]) != Fase.EN_PIE or (e.recompone > 0 and e.is_alive()):
		return   # en el monton y levantandose lleva el que tenia (con su llama)
	var k: float = _TAlma.vista(e)
	var quiere: StringName = &"" if k > MEDIO else (&"medio" if k > 0.0 else &"sin_alma")
	if quiere == s["variante"]:
		return
	var ed = cu.get("data")
	if not (ed is EnemyData):
		return
	if quiere == &"sin_alma":
		var arena: Node = _tm._arena()
		if arena != null:
			EfectoPixel.lanzar(arena, HOJAS, "rotura", _tm.pies_de(e) - Vector2(0.0, ALTO_PECHO), 0, null, 0.0, -1.0, maxf(BarridoAire.ritmo, 0.05))
	s["variante"] = quiere
	_tm.pasivas_vista._poner_frames(cu, SpritesEnemigo.frames_de(ed, 0.5, true, e.mutacion) if quiere == &"" \
		else SpritesEnemigo.frames_variante(ed, e.mutacion, quiere))


# ------------------------------------------------------------------ EL CIRCULO MAGICO
func _circulo(e: Combatant, s: Dictionary) -> void:
	var ab: AbilityData = e.charging if e.is_alive() and e.recompone <= 0 else null
	var hab: int = ab.rey_hab if ab != null and CIRCULOS.has(ab.rey_hab) else 0
	if hab != int(s["hab"]) or (hab > 0 and not is_instance_valid(s["circulo"])):
		_quitar_circulo(s)
		s["hab"] = hab
		if hab > 0:
			var arena: Node = _tm._arena()
			var ritmo: float = maxf(BarridoAire.ritmo, 0.05)
			s["circulo"] = EfectoPixel.lanzar(arena, HOJAS, CIRCULOS[hab], _centro(e), 0, null, 0.0, -1.0, ritmo)
			if hab == 1:   # el de fuera, tenue: se sabe lo que viene despues
				var t: Node2D = EfectoPixel.lanzar(arena, HOJAS, CIRCULOS[2], _centro(e), 0, null, 0.0, -1.0, ritmo)
				if t != null:
					t.modulate.a = 0.4
				s["tenue"] = t
	for n in [s["circulo"], s["tenue"]]:
		if is_instance_valid(n):
			(n as Node2D).position = _centro(e)


# LA HUELLA ROJA de siempre no se pinta NUNCA con el: su marca es el circulo (miden lo mismo). Su clave es el propio combatiente en
# quien lleva la pelea y 'red_<codigo>_<clase>' en el jugador (huellas_red.aplicar_huellas).
func _sin_roja(e: Combatant) -> void:
	var arena: ArenaCombate = _tm._arena()
	if arena != null and not arena.huellas_con_dibujo.has(e):
		arena.huellas_con_dibujo[e] = true
		arena.huellas_con_dibujo["red_%d_%d" % [_tm.huellas_red._cod(e), _tm._THuellasRed.CLASE_CARGA]] = true


func _centro(e: Combatant) -> Vector2:
	if e.charging != null and e.charging.rey_hab == 4:
		var d: Array = _tm.caidos._cargas.get(e, [])
		if d.size() >= 3 and d[2] != null:
			return d[2].centro
		if _centros.has(e):
			return _centros[e]
	return _tm.pies_de(e)


func _quitar_circulo(s: Dictionary) -> void:
	for k in ["circulo", "tenue"]:
		if is_instance_valid(s[k]):
			(s[k] as Node).queue_free()
		s[k] = null


# ------------------------------------------------------------------ LA CADENA DE CALAVERAS, encima de su vida
func _cadena(e: Combatant, s: Dictionary) -> void:
	if is_instance_valid(s["cadena"]):
		return
	var b: Dictionary = _pantalla._bloque_de(e)
	var vb = b.get("vbox")
	var hp = b.get("hp")
	if not is_instance_valid(vb) or not is_instance_valid(hp):
		return
	var c: Control = _TCadena.new()
	c.c = e
	(vb as Node).add_child(c)
	(vb as Node).move_child(c, (hp as Node).get_index())
	s["cadena"] = c
