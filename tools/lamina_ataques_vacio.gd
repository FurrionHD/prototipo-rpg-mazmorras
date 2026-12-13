# HERRAMIENTA (CON VENTANA). LOS ATAQUES DE SIEMPRE CON EL MANTO DEL VACIO (13/12, para su visto bueno): el mismo efecto de cada arma
# cambiado por ataque_vacio.gd: los filos dejan la raja del cielo sin abrir; los contundentes hunden el suelo como las Fauces.
#   python tools/fuera_de_pantalla.py 200 x.log --path . --resolution 1280x720 --write-movie x.avi --fixed-fps 60 res://tools/lamina_ataques_vacio.tscn
extends "res://tools/lamina_heraldo.gd"

const AV := preload("res://scripts/fx/vacio/ataque_vacio.gd")
const RITMO := CombatFX.RITMO_BASE
const VUELTA := 0.2   # gestos.gd T_VUELTA_MOLINETE
const D := AV.Arma.FILO
const P := AV.Arma.PUNTA
const F := AV.Arma.CONTUNDENTE
# arma, texto, habilidad del suelo ("" = golpe suelto), como, alcance
const LISTA := [
	["espada_larga", "Espada larga: golpe básico", "", D, 23.0],
	["espada_larga", "Espada larga: Tajo pesado", "tajo_pesado", D, 23.0],
	["daga", "Daga: golpe básico", "", D, 15.0],
	["estoque", "Estoque: golpe básico", "", P, 32.0],
	["maza_peq", "Maza: golpe básico", "", F, 18.0],
	["maza_peq", "Maza: Golpe demoledor", "golpe_demoledor", F, 18.0],
	["mandoble", "Mandoble: Molinete (2 golpes)", "molinete", D, 34.0],
	["mandoble", "Mandoble: Segar (2 golpes)", "segar", D, 34.0],
	["hacha_grande", "Hacha: Hendedura", "hendedura", D, 32.0],
	["espada_corta", "Espada corta: Doble tajo (2 golpes)", "doble_tajo", D, 18.0],
	["hacha_grande", "Hacha: Carnicería (3 golpes)", "carniceria", D, 32.0],
	["martillo_grande", "Martillo: Golpe sísmico", "golpe_sismico", F, 32.0],
	["martillo_grande", "Martillo: Martillo de guerra", "martillo_de_guerra", F, 32.0],
]


# EL GESTO DE VERDAD de cada ataque: el de la tabla del juego (CombatFX.ANIM_CUERPO_MAPA), al ritmo de la pelea
const BASICOS := {"espada_larga": "tajo_larga", "daga": "tajo_daga", "estoque": "estocada_estoque", "maza_peq": "mazazo_maza"}


func _gesto_de(e: Array) -> String:
	if e[2] == "":
		return BASICOS[e[0]]
	return String(CombatFX.ANIM_CUERPO_MAPA.get(int((load("res://resources/abilities/%s.tres" % e[2]) as AbilityData).fx_estilo), "golpe_2m"))


# Hace el gesto entero y vuelve a su guardia (como CombatTactico.gestos: el Molinete gira dando dos vueltas).
func _gesticular(d: Dictionary, anim: String) -> void:
	var m: MunecoJugador = d["m"]
	var d0: int = SpriteLienzo.dir8(d["mira"])
	m.velocidad = RITMO
	if anim == "molinete":
		var t: float = 0.0
		while t * RITMO < 2.0 * VUELTA and is_instance_valid(m):
			m.animar("molinete_%d" % posmod(d0 - mini(int(t * RITMO / (VUELTA / 8.0)), 16), 8))
			await get_tree().process_frame
			t += get_process_delta_time()
	else:
		m.reanimar("%s_%d" % [anim, d0])
		if anim == "tajo_espada":   # el Doble tajo: ida y vuelta (CombatFX.ANIM_SIGUIENTE_MAPA), a los 0,2 s como sus golpes
			await _s(0.24 / RITMO)
			if not is_instance_valid(m):
				return
			m.reanimar("reves_espada_%d" % d0)
			m._reloj = 1.0 / m._fps
		while is_instance_valid(m) and not m.terminada():
			await get_tree().process_frame
		await _s(0.12)
	if is_instance_valid(m):
		m.velocidad = 1.0
		m.animar(PoseJugador.animacion(d["mira"], 1, false, false, true))


func _ataque(d: Dictionary, e: Array, obj: Array, sem: int) -> void:
	var pies: Vector2 = d["pies"]
	var anim: String = _gesto_de(e)
	var toca: float = float(CombatFX.IMPACTO_ANIM_MAPA.get(anim, 0.2))
	_gesticular(d, anim)
	if e[2] == "":
		AV.golpe(self, int(e[3]), pies + Vector2(0, -18), Rect2(obj[0] - Vector2(11, 18), Vector2(22, 19)), sem, toca, RITMO)
	else:
		var ab: AbilityData = load("res://resources/abilities/%s.tres" % e[2])
		var f = CombatFormas.de_habilidad_mapa(ab, pies, 6.0, float(e[4]), obj[0])
		if not AV.suelo(self, f, ab.suelo_roto, int(e[3]), sem, maxf(toca - 0.06, 0.0), RITMO):
			print("SIN FORMA: ", e[1], " ", f.tipo)


func _video() -> void:
	seed(7)
	var cam: Camera2D = get_viewport().get_camera_2d()
	await _s(0.3)
	for e in LISTA:
		cam.zoom = Vector2(5.0, 5.0) if e[2] == "" else Vector2(3.6, 3.6)
		var pies := Vector2(-18, 16)
		var d: Dictionary = _heraldo(pies, Vector2.RIGHT, e[0])
		var obj: Array = [pies + Vector2(37, 0)]
		if e[2] != "":
			obj.append_array([pies + Vector2(54, -24), pies + Vector2(56, 24)])
		for p in obj:
			_cosas.append(_slime(p))
		await _s(0.35)
		for k in 3:
			Engine.time_scale = 0.3 if k == 2 else 1.0
			_texto.text = str(e[1]) + ("   (despacio)" if k == 2 else "")
			_ataque(d, e, obj, 40 + k)
			await _s(1.15 if e[2] == "" or k == 2 else 1.5)
		Engine.time_scale = 1.0
		_limpia()
	get_tree().quit(0)
