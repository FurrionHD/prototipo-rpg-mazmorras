# HOJAS DE LOS ATAQUES DEL MAPA, ENTEROS Y EN CINCO DIRECCIONES (lo pidio el usuario el 24/09, al estilo
# de ver_suelo_roto: suelo de losetas, tu en azul y enemigos en rojo). Una hoja por habilidad: una fila
# por direccion (N, NE, E, SE, S) y en cada fila la HUELLA al apuntar y cinco momentos de su efecto.
# La forma sale de la FICHA (de_habilidad_mapa, con el alcance de su arma), asi que es la de verdad.
# CON VENTANA.
#   ATAQUES_SALIDA=/carpeta ATAQUES_LISTA=tajo_del_verdugo godot --path . res://tools/ver_ataques_dirs.tscn
extends Node2D

# El combate tactico no tiene class_name: sus constantes (el salto de los enemigos) se leen de su script.
const _TACTICO := preload("res://scripts/ui/combat_tactico.gd")
var LADO: int = 420          # px de pantalla de cada viñeta (ATAQUES_LADO=640: mas grande, para ver los pixeles)
const HABILIDADES := [
	["martillo", "golpe_sismico"], ["martillo", "martillo_de_guerra"], ["martillo", "rompecorazas"],
	["martillo", "onda_expansiva"], ["martillo", "temblor"],
	["mandoble", "molinete"], ["mandoble", "segar"], ["mandoble", "tajo_devastador"],
	["mandoble", "tajo_del_verdugo"], ["mandoble", "grito_de_guerra"],
	["hacha", "hachazo_brutal"], ["hacha", "carniceria"], ["hacha", "desgarro"], ["hacha", "hendedura"],
	["hacha", "sed_de_sangre"],
	["daga", "rafaga"], ["daga", "punalada"], ["daga", "filo_emponzonado"], ["daga", "desaparecer"],
	["daga", "oportunista"],
	["estoque", "estocada_penetrante"], ["estoque", "fintas"], ["estoque", "punzada_al_nervio"],
	["estoque", "paso_ligero"], ["estoque", "danza_de_acero"], ["estoque", "en_guardia"],
	["estoque", "avance_cubierto"],
	["espada", "basico"], ["espada", "tajo_quebrantador"], ["espada", "doble_tajo"], ["espada", "cambio_de_ritmo"],
	["espada", "senalar_el_hueco"], ["espada", "corte_de_tendones"],
	["larga", "basico"], ["larga", "tajo_pesado"], ["larga", "tajo_desarmante"], ["larga", "estocada_marcial"],
	["larga", "guardia_rota"],
	["escudo", "golpe_escudo_pequeno"], ["escudo", "golpe_escudo_normal"], ["escudo", "golpe_escudo_grande"],
	["escudo", "embestida"],
	["larga", "voto_de_guardia"], ["larga", "voz_de_mando"],
	["escudo", "provocacion"], ["escudo", "cobertura"], ["escudo", "escolta"], ["escudo", "muro_guardian"],
	["escudo", "guardia_de_carne"], ["escudo", "postura_rodela"],
	# LA MAZA PEQUEÑA (25/09). "maza2" = con DOS mazas: sale como <habilidad>_dual.png.
	["maza", "basico"], ["maza", "golpe_demoledor"], ["maza2", "golpe_demoledor"], ["maza", "rompepiernas"],
	["maza2", "rompepiernas"], ["maza", "culatazo"], ["maza2", "culatazo"], ["maza", "aplastamiento"],
	["maza", "grito_de_aliento"], ["maza2", "grito_de_aliento"], ["maza", "muro_de_aliados"],
	# EL BASTON Y LA VARITA (26/09). "canalizar" = el Foco arcano del baston; "canalizar_varita", el de la varita.
	["baston", "basico"], ["baston", "bastonazo"], ["baston", "sello_arcano"], ["baston", "viento_limpio"],
	["baston", "velo_umbrio"], ["baston", "canalizar"],
	["varita", "canalizar_varita"], ["varita", "purificar"], ["varita", "chispa_vinculada"], ["varita", "egida_menor"],
	# LAS MAGIAS (26/09): la huella de cada hechizo, sacada de su ficha (CombatTactico.huella_hechizo).
	["magia", "brasa"], ["magia", "descarga"], ["magia", "rocio"], ["magia", "pulso_menor"],
	["magia", "vendaje_de_luz"], ["magia", "bola_fuego"], ["magia", "chorro_agua"], ["magia", "rayo"], ["magia", "pulso_arcano"],
	["magia", "debilidad"], ["magia", "fortaleza"], ["magia", "filo_ardiente"], ["magia", "filo_fulgurante"], ["magia", "filo_umbrio"], ["magia", "filo_torrente"], ["magia", "filo_radiante"], ["magia", "mar_de_brasas"], ["magia", "venablo_de_tormenta"],
	["magia", "estallido_solar"], ["magia", "voragine_sombra"], ["magia", "luz_restauradora"], ["magia", "shock_termico"], ["magia", "tormenta"], ["magia", "manto_brasas"], ["magia", "manto_marea"], ["magia", "manto_centellas"],
	["magia", "manto_aureo"], ["magia", "manto_umbrio"],
	["magia", "manto_prismatico"], ["magia", "eclipse"],
]
const ALCANCE := {"martillo": 32.25, "mandoble": 34.5, "hacha": 32.25, "daga": 15.0, "estoque": 32.25,
	"espada": 18.75, "larga": 23.25, "escudo": 23.25, "maza": 18.75, "maza2": 18.75,
	"baston": 21.0, "varita": 21.0, "magia": 21.0}
# LA ESPADA CORTA (EspadaAire), como la daga: golpe a golpe sobre cada cuerpo. "basico" no tiene ficha: el
# tajo de siempre sobre el de delante.
const MOMENTOS_ESPADA := {
	"basico": [-0.04, -0.01, 0.02, 0.08, 0.16],
	"tajo_quebrantador": [0.03, 0.07, 0.11, 0.18, 0.35],
	"doble_tajo": [-0.06, -0.01, 0.12, 0.2, 0.34],
	"cambio_de_ritmo": [0.04, 0.1, 0.16, 0.24, 0.4],
	"senalar_el_hueco": [-0.02, 0.03, 0.12, 0.4, 0.8],
	"corte_de_tendones": [0.03, 0.07, 0.11, 0.18, 0.35],
	# LA ESPADA LARGA y el ESCUDO (25/09), por el mismo camino (EspadaAire, EstoqueAire, EscudoAire).
	"tajo_pesado": [-0.03, 0.02, 0.07, 0.14, 0.45],
	"tajo_desarmante": [0.03, 0.07, 0.12, 0.2, 0.4],
	"estocada_marcial": [-0.03, 0.0, 0.03, 0.08, 0.2],
	"guardia_rota": [0.04, 0.1, 0.2, 0.26, 0.4],
	"golpe_escudo_pequeno": [-0.03, 0.02, 0.07, 0.13, 0.3],
	"golpe_escudo_normal": [-0.03, 0.02, 0.07, 0.13, 0.3],
	"golpe_escudo_grande": [-0.03, 0.02, 0.07, 0.13, 0.3],
	"embestida": [0.04, 0.1, 0.16, 0.22, 0.4],
	# Las de apoyo (ApoyoAire): los de la huella son de los TUYOS (figuras verdes).
	"voto_de_guardia": [0.03, 0.1, 0.2, 0.45, 0.8],
	"voz_de_mando": [0.02, 0.08, 0.16, 0.26, 0.4],
	"provocacion": [-0.02, 0.04, 0.1, 0.18, 0.3],
	"cobertura": [0.03, 0.1, 0.2, 0.35, 0.6],
	"escolta": [0.05, 0.12, 0.2, 0.3, 0.5],
	"muro_guardian": [0.06, 0.14, 0.22, 0.45, 0.8],
	"guardia_de_carne": [0.03, 0.1, 0.22, 0.35, 0.5],
	"postura_rodela": [0.03, 0.1, 0.18, 0.3, 0.5],
}
# LA MAZA (MazaAire): el suelo por SueloRoto y lo de cada cuerpo golpe a golpe. '_dual' = con dos mazas.
const MOMENTOS_MAZA := {
	"basico": [-0.04, -0.01, 0.02, 0.08, 0.18],
	"golpe_demoledor": [-0.03, 0.02, 0.08, 0.18, 0.45],
	"rompepiernas": [0.03, 0.07, 0.11, 0.18, 0.35],
	"rompepiernas_dual": [-0.06, -0.01, 0.12, 0.2, 0.34],
	"culatazo": [-0.03, 0.0, 0.03, 0.1, 0.2],
	"culatazo_dual": [-0.02, 0.02, 0.1, 0.14, 0.25],
	"aplastamiento": [-0.04, 0.02, 0.1, 0.22, 0.4],
	"grito_de_aliento": [0.02, 0.08, 0.16, 0.26, 0.4],
	"muro_de_aliados": [0.03, 0.1, 0.2, 0.4, 0.7],
}
# EL BASTON Y LA VARITA (BastonAire): el suelo por SueloRoto y lo de cada cuerpo cuando le llega.
const MOMENTOS_BASTON := {
	"basico": [-0.05, -0.02, 0.02, 0.08, 0.18],
	"bastonazo": [0.04, 0.1, 0.16, 0.24, 0.45],
	"sello_arcano": [0.08, 0.2, 0.36, 0.45, 0.6],
	"viento_limpio": [0.06, 0.14, 0.24, 0.36, 0.55],
	"velo_umbrio": [0.06, 0.14, 0.24, 0.36, 0.6],
	"canalizar": [0.06, 0.16, 0.28, 0.36, 0.55],
	"canalizar_varita": [0.06, 0.16, 0.28, 0.36, 0.55],
	"purificar": [0.03, 0.1, 0.22, 0.4, 0.65],
	"chispa_vinculada": [0.06, 0.16, 0.3, 0.42, 0.7],
	"egida_menor": [0.03, 0.08, 0.16, 0.35, 0.65],
}
# LAS MAGIAS (MagiaAire): el efecto por el suelo y, en la Descarga, los arcos de la cadena.
const MOMENTOS_MAGIA := {
	"brasa": [0.1, 0.22, 0.36, 0.55, 0.85],
	"descarga": [0.1, 0.2, 0.3, 0.4, 0.55],
	"rocio": [0.12, 0.3, 0.6, 1.0, 1.9],
	"pulso_menor": [0.05, 0.12, 0.2, 0.28, 0.45],
	"vendaje_de_luz": [0.02, 0.12, 0.3, 0.5, 0.75],
	"bola_fuego": [0.12, 0.26, 0.4, 0.62, 1.1],
	"chorro_agua": [0.12, 0.28, 0.45, 0.7, 1.4],
	"rayo": [0.04, 0.1, 0.2, 0.35, 0.6],
	"pulso_arcano": [0.08, 0.18, 0.3, 0.42, 0.6],
	"debilidad": [0.15, 0.32, 0.45, 0.7, 1.1],
	"fortaleza": [0.12, 0.26, 0.38, 0.6, 0.95],
	"filo_ardiente": [0.12, 0.38, 0.62, 0.85, 1.2],
	"filo_fulgurante": [0.12, 0.38, 0.62, 0.85, 1.2],
	"filo_umbrio": [0.12, 0.38, 0.62, 0.85, 1.2],
	"filo_torrente": [0.12, 0.38, 0.62, 0.85, 1.2],
	"filo_radiante": [0.12, 0.38, 0.62, 0.85, 1.2],
	"mar_de_brasas": [0.2, 0.55, 1.05, 1.65, 2.2],
	"venablo_de_tormenta": [0.08, 0.16, 0.24, 0.34, 0.5],
	"estallido_solar": [0.08, 0.25, 0.5, 0.82, 0.97, 1.12, 1.5],
	"voragine_sombra": [0.2, 0.36, 0.55, 0.72, 0.95, 1.4, 1.75],
	"shock_termico": [0.1, 0.25, 0.4, 0.5, 0.62, 0.8, 1.2, 1.45, 1.6, 1.75, 1.95],
	"tormenta": [0.1, 0.3, 0.5, 0.75, 0.95, 1.25, 1.6, 2.1, 2.4, 2.65],
	"luz_restauradora": [0.1, 0.25, 0.4, 0.55, 0.7, 0.9, 1.2],
	"manto_brasas": [0.12, 0.38, 0.62, 0.8, 0.95, 1.2, 1.5],
	"manto_marea": [0.12, 0.38, 0.62, 0.8, 0.95, 1.2, 1.5],
	"manto_centellas": [0.12, 0.38, 0.62, 0.8, 0.95, 1.2, 1.5],
	"manto_aureo": [0.12, 0.38, 0.62, 0.8, 0.95, 1.2, 1.5],
	"manto_umbrio": [0.12, 0.38, 0.62, 0.8, 0.95, 1.2, 1.5],
	"manto_prismatico": [0.1, 0.25, 0.45, 0.65, 0.85, 1.05, 1.3, 1.55],
	"eclipse": [0.15, 0.3, 0.4, 0.5, 0.62, 0.74, 0.8, 0.95, 1.1, 1.4, 1.95],
}
# EL ESTOQUE (EstoqueAire), como la daga: golpe a golpe sobre cada cuerpo.
const MOMENTOS_ESTOQUE := {
	"estocada_penetrante": [-0.03, 0.0, 0.03, 0.08, 0.2],
	"fintas": [-0.1, -0.05, 0.0, 0.07, 0.14],
	"punzada_al_nervio": [-0.03, 0.0, 0.05, 0.1, 0.2],
	"paso_ligero": [0.05, 0.12, 0.2, 0.24, 0.38],
	"danza_de_acero": [0.06, 0.16, 0.26, 0.36, 0.55],
	# Tres de la postura al activarla y dos de la esquiva en guardia (el golpe llega a los 0.6).
	"en_guardia": [0.05, 0.12, 0.2, 0.63, 0.72],
	# (26/11) estoque + rodela: la carrera (0,16), el rodelazo al llegar y la estocada un golpe despues.
	"avance_cubierto": [0.06, 0.14, 0.19, 0.27, 0.4],
}
# LA DAGA (DagaAire) pinta golpe a golpe sobre cada cuerpo: sus momentos van por habilidad.
const MOMENTOS_DAGA := {
	"rafaga": [-0.02, 0.03, 0.09, 0.16, 0.3],
	"punalada": [-0.04, 0.0, 0.03, 0.07, 0.16],
	"filo_emponzonado": [0.08, 0.25, 0.45, 0.7, 1.2],
	"desaparecer": [0.05, 0.2, 0.3, 0.45, 1.6],
	"oportunista": [0.04, 0.09, 0.15, 0.2, 0.3],
}
const PISA := 6.0
const DIRS := [["N", Vector2(0, -1)], ["NE", Vector2(1, -1)], ["E", Vector2(1, 0)],
	["SE", Vector2(1, 1)], ["S", Vector2(0, 1)]]
# Los cinco momentos de cada efecto (segundos desde el golpe), por SueloRoto.Tipo.
const MOMENTOS := {
	0: [0.18, 0.45, 0.95, 1.55, 2.0],
	1: [0.18, 0.45, 0.95, 1.55, 2.0],
	2: [0.04, 0.1, 0.25, 0.55, 0.95],
	3: [0.07, 0.14, 0.2, 0.25, 0.4],
	4: [0.08, 0.17, 0.27, 0.36, 0.8],
	5: [0.06, 0.13, 0.2, 0.3, 0.45],
	6: [0.07, 0.14, 0.27, 0.34, 0.5],
	7: [0.08, 0.18, 0.3, 0.45, 0.7],
	# El hacha (HachaAire): en su reloj, que en la Carniceria, el Desgarro y la Hendedura arranca antes del golpe.
	9: [0.05, 0.11, 0.17, 0.25, 0.6],
	10: [0.06, 0.1, 0.29, 0.5, 0.9],
	11: [0.04, 0.08, 0.12, 0.17, 0.3],
	12: [0.04, 0.08, 0.14, 0.24, 0.6],
	13: [0.05, 0.15, 0.3, 0.45, 0.65],
}
const COLOR_HUELLA := Color(1.0, 0.72, 0.25)
# LA CARPETA de cada arma dentro de ATAQUES_SALIDA (25/09, lo pidio el: una por arma).
const CARPETA := {"espada": "espada_corta", "larga": "espada_larga", "maza2": "maza"}
const ROJO := Color(0.8, 0.35, 0.35)

var _cam: Camera2D
var _enemigos: Array = []    # donde estan los pies de cada figura roja
const FILO_TINTE := Color(0.62, 1.0, 0.8, 0.8)   # el viento: el mismo efecto tenido de verde palido
var _filo_on: bool = false
# ATAQUES_VIVO=1 (21/11, el jefe: "me enseñas todas las magias en tamaño real con su aspecto nuevo, en movimiento?"): sin
# fotos, una direccion, al zoom del juego (1,8) y a su velocidad de verdad (cada momento de 1/60 en 1/60); en bucle.
var _vivo: bool = OS.get_environment("ATAQUES_VIVO") != ""
const ZOOM_JUEGO := 1.8
# (07/12) A LA ESCALA DEL JUEGO: en la pelea los efectos corren a CombatFX.RITMO_BASE (0,70), y los de los tuyos ademas
# entre LENTO_ALIADOS (ritmo_aliados.gd). Con ATAQUES_UNA_VEZ=1 da una vuelta y se cierra (para grabarlo en video).
var _paso_vivo: float = CombatFX.RITMO_BASE / maxf(float(OS.get_environment("LENTO_ALIADOS")) if OS.get_environment("LENTO_ALIADOS") != "" else 1.0, 0.1) / 60.0
const DIR_VIVO := 2   # E
var _filo_ab: AbilityData = null
var _filo_f = null
var _filo_yo: Vector2 = Vector2.ZERO
var _huella: Node2D
var _forma_huella = null
var _forma_huella2 = null   # la segunda huella de la misma habilidad (el pisoton de la Carga acorazada)
var _color_huella: Color = COLOR_HUELLA   # rojo en las de los enemigos
var _rotulo: Label
var _yo_fig: Node2D = null
var _figs: Array = []        # las figuras de alrededor (rojas; verdes en las de apoyo)


# LOS TEMAS (03/12): cada cosa en su archivo de tools/ver_ataques/. LO NUEVO VA EN SU TEMA, no aqui.
const _TFilosVa = preload("res://tools/ver_ataques/filos_va.gd")
var filos_va: _TFilosVa = _TFilosVa.new(self)   # los filos
const _TEfectosArmasVa = preload("res://tools/ver_ataques/efectos_armas_va.gd")
var efectos_armas_va: _TEfectosArmasVa = _TEfectosArmasVa.new(self)   # los efectos de las armas
const _TMagiaVa = preload("res://tools/ver_ataques/magia_va.gd")
var magia_va: _TMagiaVa = _TMagiaVa.new(self)   # la magia y los slimes
const _TNubesVa = preload("res://tools/ver_ataques/nubes_va.gd")
var nubes_va: _TNubesVa = _TNubesVa.new(self)   # nubes, rayos y burbujas
const _TBestiasVa = preload("res://tools/ver_ataques/bestias_va.gd")
var bestias_va: _TBestiasVa = _TBestiasVa.new(self)   # las hojas de bestias, aura fria y el rey
# <<< FIN DE LOS TEMAS >>>


func _ready() -> void:
	if OS.get_environment("ATAQUES_LADO") != "":
		LADO = int(OS.get_environment("ATAQUES_LADO"))
	_cam = Camera2D.new()
	add_child(_cam)
	_cam.make_current()
	_huella = Node2D.new()
	_huella.z_index = 1
	add_child(_huella)
	_huella.draw.connect(func():
		if _forma_huella != null:
			CombatFormas.dibujar(_forma_huella, _huella, _color_huella)
		if _forma_huella2 != null:
			CombatFormas.dibujar(_forma_huella2, _huella, _color_huella))
	var capa := CanvasLayer.new()
	add_child(capa)
	_rotulo = Label.new()
	_rotulo.add_theme_font_size_override("font_size", 17)
	_rotulo.add_theme_color_override("font_outline_color", Color.BLACK)
	_rotulo.add_theme_constant_override("outline_size", 6)
	capa.add_child(_rotulo)
	# ATAQUES_PIXEL=1 -> los efectos pasados a pixel art por CapaPixel (04/11): el mismo dibujo en la rejilla de los sprites.
	if OS.get_environment("ATAQUES_PIXEL") != "":
		child_entered_tree.connect(func(n: Node):
			var sc = n.get_script()
			if n is Node2D and not (n is CapaPixel) and sc != null and str(sc.resource_path).begins_with("res://scripts/fx/"):
				CapaPixel.meter.call_deferred(n))
	_filo_on = OS.get_environment("ATAQUES_FILO") != ""
	call_deferred("_correr")


func _draw() -> void:
	_losetas(self)


func _losetas(ci: CanvasItem) -> void:
	# Un suelo de losetas oscuro, como el de la mazmorra (el de ver_suelo_roto).
	var r: int = 400
	for x in range(-r, r, 16):
		for y in range(-r, r, 16):
			var v: float = 0.17 + 0.015 * float((x / 16 + y / 16) % 2)
			ci.draw_rect(Rect2(x, y, 16, 16), Color(v, v + 0.02, v + 0.035))
			ci.draw_rect(Rect2(x, y, 16, 16), Color(0.11, 0.12, 0.14), false, 1.0)


# (07/12) MUÑECOS DE VERDAD, no cuadrados (el jefe): tu personaje (azul) y slimes (los rojos), con los pies en 'p'.
func _figura(p: Vector2, col: Color) -> Node2D:
	if col != ROJO:
		var n := Node2D.new()
		n.global_position = p - Vector2(0.0, PoseJugador.PIES_BAJO_NODO)
		n.z_index = 1024
		n.z_as_relative = false
		add_child(n)
		var m := MunecoJugador.new()
		n.add_child(m)
		var pj: PersonajeData = Game.grupo.lider()
		m.montar(pj)
		m.tenir(Game.player_color, Game.player_metalico)
		m.poner_cara(Game.caras.textura_cuerpo())
		m.animar(PoseJugador.animacion(Vector2.RIGHT, 0, false))
		return n
	var ed: EnemyData = load("res://scenes/actors/enemy/slime.tres")
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = SpritesEnemigo.frames_de(ed, 0.5)
	var sur: String = SpritesEnemigo.animacion(Vector2.DOWN, false, false)
	spr.animation = StringName(sur) if spr.sprite_frames.has_animation(sur) else spr.sprite_frames.get_animation_names()[0]
	spr.scale = Vector2.ONE * SpritesEnemigo.escala_de(ed)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.global_position = p - Vector2(0, 8)
	spr.z_index = 1024
	spr.z_as_relative = false
	add_child(spr)
	spr.play()
	return spr


func _correr() -> void:
	var salida: String = OS.get_environment("ATAQUES_SALIDA")
	if salida == "":
		salida = "user://ataques"
	DirAccess.make_dir_recursive_absolute(salida)
	var yo := Vector2.ZERO
	_yo_fig = _figura(yo, Color(0.35, 0.6, 1.0))
	# Enemigos alrededor: un anillo cerca y unos cuantos mas lejos, para ver hasta donde llega cada uno.
	# ATAQUES_ANILLO=34 -> el anillo de cerca mas pegado (la daga no llega a 62).
	var anillo: float = float(OS.get_environment("ATAQUES_ANILLO")) if OS.get_environment("ATAQUES_ANILLO") != "" else 62.0
	for i in 8:
		var a: float = TAU * float(i) / 8.0 + 0.2
		_figs.append(_figura(Vector2(cos(a), sin(a)) * anillo, ROJO))
		_enemigos.append(Vector2(cos(a), sin(a)) * anillo)
	for i in 5:
		var a2: float = TAU * float(i) / 5.0 + 0.9
		_figs.append(_figura(Vector2(cos(a2), sin(a2)) * 118.0, ROJO))
		_enemigos.append(Vector2(cos(a2), sin(a2)) * 118.0)
	var pedidas: String = OS.get_environment("ATAQUES_LISTA")
	# ATAQUES_ENEMIGOS=1 -> las hojas de los ENEMIGOS (28/09, los slimes): enemigos/slimes/<slime>/<habilidad>.png.
	if OS.get_environment("ATAQUES_ENEMIGOS") != "" and OS.get_environment("ATAQUES_BESTIA") != "":
		await bestias_va._hojas_bestias(salida, pedidas, OS.get_environment("ATAQUES_BESTIA"))
		get_tree().quit(0)
		return
	# ATAQUES_AURA=1 -> la neblina y el destello del aura fria (escarcha) y el pinchazo de la anemona (arrecife).
	if OS.get_environment("ATAQUES_AURA") != "":
		await bestias_va._hojas_aura_fria(salida)
		get_tree().quit(0)
		return
	# ATAQUES_REY=1 -> el Decreto, el Tributo y las piezas que se quedan (esquirlas clavadas, pedazos) del Rey Slime.
	if OS.get_environment("ATAQUES_REY") != "":
		await bestias_va._hojas_rey(salida)
		get_tree().quit(0)
		return
	if OS.get_environment("ATAQUES_ENEMIGOS") != "":
		await magia_va._hojas_slimes(salida, pedidas)
		get_tree().quit(0)
		return
	# ATAQUES_ECLIPSE=1 -> la version B del Eclipse (corona de esquirlas); sin nada, la A (corona de llamas).
	if OS.get_environment("ATAQUES_ECLIPSE") != "":
		MagiaMayor._TEclipse.eclipse_variante = int(OS.get_environment("ATAQUES_ECLIPSE"))
	for h in HABILIDADES:
		var arma: String = h[0]
		var nom: String = h[1]
		if pedidas != "" and not (nom in pedidas.split(",")):
			continue
		# ATAQUES_SIN_MAGIA=1 -> solo las armas
		if arma == "magia" and OS.get_environment("ATAQUES_SIN_MAGIA") != "":
			continue
		var ab: AbilityData
		var hechizo: SpellData = null
		if arma == "magia":
			hechizo = load("res://resources/spells/%s.tres" % nom)
			ab = AbilityData.new()
			ab.nombre = hechizo.nombre
			ab.forma = hechizo.forma
			ab.forma_apunte = hechizo.forma_apunte
			ab.forma_radio = hechizo.forma_radio
			ab.forma_apertura = hechizo.forma_apertura
			ab.forma_rango = hechizo.forma_rango
			ab.forma_ancho = hechizo.forma_ancho
			ab.forma_solo_primero = hechizo.forma_solo_primero
		elif nom == "basico":
			ab = AbilityData.new()
			ab.nombre = "Tajo (basico)"
			ab.forma = CombatFormas.Tipo.CIRCULO
			ab.forma_apunte = CombatFormas.Apunte.DELANTE
			ab.forma_radio = 10.0
		else:
			ab = load("res://resources/abilities/%s.tres" % nom)
		var dual: bool = arma == "maza2"
		var tiempos: Array = MOMENTOS_BASTON.get(nom, []) if arma in ["baston", "varita"] 			else MOMENTOS_DAGA.get(nom, []) if arma == "daga" \
			else (MOMENTOS_MAZA.get(nom + ("_dual" if dual else ""), MOMENTOS_MAZA.get(nom, [])) if arma.begins_with("maza") \
			else (MOMENTOS_ESTOQUE.get(nom, []) if arma == "estoque" \
			else (MOMENTOS_ESPADA.get(nom, []) if arma in ["espada", "larga", "escudo"] \
			else MOMENTOS.get(ab.suelo_roto, []))))
		if arma == "magia":
			tiempos = MOMENTOS_MAGIA.get(nom, [])
		if _vivo and not tiempos.is_empty():
			# lo que dura, estirado si es de las que van MAS DESPACIO
			var lento_v: float = 1.0
			if hechizo != null and int(hechizo.suelo_mapa) >= SueloRoto.Tipo.MAGIA_SOL:
				lento_v = MagiaMayor.lento(int(hechizo.suelo_mapa) - SueloRoto.Tipo.MAGIA_SOL)
			elif hechizo != null and int(hechizo.suelo_mapa) >= SueloRoto.Tipo.MAGIA_ALIENTO:
				lento_v = MagiaAire.lento(int(hechizo.suelo_mapa) - SueloRoto.Tipo.MAGIA_ALIENTO)
			var fin: float = float(tiempos.max()) * lento_v + 0.5
			var densos: Array = []
			var tt: float = 0.0
			while tt <= fin:
				densos.append(tt)
				tt += _paso_vivo
			tiempos = densos
		var cols: int = 1 + tiempos.size()
		# El zoom de toda la hoja: que quepa la forma mas larga de esta habilidad, en cualquier direccion.
		var f0 = CombatFormas.de_habilidad_mapa(ab, yo, PISA, ALCANCE[arma], yo + Vector2(70, 0))
		var medida: float = maxf(maxf(f0.radio, f0.largo), 40.0)
		if int(ab.forma_apunte) == CombatFormas.Apunte.DELANTE and int(ab.forma) == CombatFormas.Tipo.CIRCULO:
			medida += PISA + ALCANCE[arma]
		# Un circulo LIBRE (las magias) cae a 70 px de ti: que quepa entero.
		if int(ab.forma_apunte) == CombatFormas.Apunte.LIBRE and int(ab.forma) == CombatFormas.Tipo.CIRCULO:
			medida = maxf(medida, f0.radio + 70.0 * 0.65)
		# ATAQUES_ACERCA=3 -> tres veces mas cerca (para mirar un efecto de cerca).
		var acerca: float = maxf(float(OS.get_environment("ATAQUES_ACERCA")), 1.0) if OS.get_environment("ATAQUES_ACERCA") != "" else 1.0
		var zoom: float = float(LADO) / (2.0 * (medida + 30.0)) * acerca
		_cam.zoom = Vector2(zoom, zoom) if not _vivo else Vector2.ONE * ZOOM_JUEGO
		var hoja := Image.create(LADO * cols, LADO * DIRS.size(), false, Image.FORMAT_RGBA8)
		for fila in DIRS.size():
			if _vivo and fila != DIR_VIVO:
				continue
			var dir_n: String = DIRS[fila][0]
			var hacia: Vector2 = yo + (DIRS[fila][1] as Vector2).normalized() * 70.0
			# El Oportunista se pone ENCIMA de un enemigo: el mas cercano a esa direccion.
			if nom in ["oportunista", "purificar", "chispa_vinculada", "egida_menor"]:
				var mejor: float = INF
				for p in _enemigos:
					var dd: float = absf(angle_difference((p - yo).angle(), (DIRS[fila][1] as Vector2).angle())) \
						+ (p - yo).length() * 0.002
					if dd < mejor:
						mejor = dd
						hacia = p + Vector2(0, -13)
			var f = CombatFormas.de_habilidad_mapa(ab, yo, PISA, ALCANCE[arma], hacia)
			_filo_ab = ab
			_filo_f = f if hechizo == null else null   # (la magia no lo activa)
			_filo_yo = yo
			if hechizo != null:
				f.cunas = hechizo.forma_cunas
				# De donde sale lo que se lanza a un circulo (ver CombatTactico.forma_hechizo).
				if f.tipo == CombatFormas.Tipo.CIRCULO:
					f.ancho = yo.distance_to(f.centro)
			# La camara, un poco hacia donde va el ataque (salvo los que caen a tu alrededor).
			var hacia_cam: float = 0.0 if int(ab.forma_apunte) == CombatFormas.Apunte.ALREDEDOR else 0.35
			_cam.global_position = yo + (DIRS[fila][1] as Vector2).normalized() * medida * hacia_cam / acerca
			# 1) Apuntando: la huella.
			_forma_huella = f if int(ab.forma) >= 0 and nom != "basico" else null
			_huella.queue_redraw()
			await magia_va._viñeta(hoja, 0, fila, "%s · %s · apuntando" % [ab.nombre, dir_n])
			_forma_huella = null
			_huella.queue_redraw()
			if tiempos.is_empty():
				continue
			if arma == "daga":
				await efectos_armas_va._efecto_daga(ab, nom, f, fila, hoja, tiempos, dir_n, yo)
				continue
			if arma == "estoque":
				await efectos_armas_va._efecto_estoque(ab, nom, f, fila, hoja, tiempos, dir_n, yo)
				continue
			if arma in ["espada", "larga", "escudo"]:
				await efectos_armas_va._efecto_espada(ab, nom, f, fila, hoja, tiempos, dir_n, yo)
				continue
			if arma in ["baston", "varita"]:
				await efectos_armas_va._efecto_baston(ab, nom, f, fila, hoja, tiempos, dir_n, yo, DIRS[fila][1])
				continue
			if hechizo != null:
				await magia_va._efecto_magia(hechizo, f, fila, hoja, tiempos, dir_n, yo)
				continue
			if arma.begins_with("maza"):
				await efectos_armas_va._efecto_maza(ab, nom, dual, f, fila, hoja, tiempos, dir_n, yo)
				continue
			# 2) El efecto, en sus cinco momentos.
			var f_suelo = f
			if ab.suelo_roto == SueloRoto.Tipo.ESTELA:
				f_suelo = CombatFormas.cono(yo, f.centro - yo, EstelaGolpe.RADIO, 0.0)
			# EL FILO DE AIRE (05/11, el jefe: "tiene que unirse visualmente al efecto, hacerlo mas grande pero con viento"): el
			# MISMO efecto del arma con la forma alargada, tenido de viento y detras del de verdad.
			var s_viento: Node2D = null
			if _filo_on and filos_va._filo_alargada(f_suelo) != null:
				s_viento = SueloRoto.lanzar(self, filos_va._filo_alargada(f_suelo), ab.suelo_roto, 1234 + fila, 0.0)
				if s_viento != null:
					s_viento.set_process(false)
					s_viento.modulate = FILO_TINTE
					s_viento.z_index -= 1
				_filo_f = null   # (con el efecto alargado no hace falta la media luna suelta)
			var s: Node2D = SueloRoto.lanzar(self, f_suelo, ab.suelo_roto, 1234 + fila, ab.forma_nucleo)
			s.set_process(false)
			# LA SANGRE DEL HACHA: sale en el juego cuando el golpe entra (CombatTactico._on_impacto); aqui se
			# simula sobre cada figura que pilla la huella, a su instante (retraso del efecto).
			var sangres: Array = []   # {n: SangreMapa, t0, hecho}
			if ab.suelo_roto >= SueloRoto.Tipo.HACHAZO and ab.suelo_roto != SueloRoto.Tipo.MIRADA:
				BarridoAire.ritmo = 1.0
				var antes: float = HachaAire._antes(ab.suelo_roto - SueloRoto.Tipo.HACHAZO)
				for p in _enemigos:
					if not f.toca(Rect2(p - Vector2(7, 26), Vector2(14, 26))):
						continue
					var radial: Vector2 = (p - yo).normalized()
					var dir_g: Vector2 = radial.rotated(PI * 0.5) * 0.85 + radial * 0.45
					var fuerza: float = 1.0
					match ab.suelo_roto:
						SueloRoto.Tipo.HACHAZO: fuerza = 1.4
						SueloRoto.Tipo.DESGARRO: dir_g = -radial
						SueloRoto.Tipo.HENDEDURA: dir_g = radial
					SangreMapa.salpicar(self, p - Vector2(0, 13), p, dir_g, fuerza, 77 + fila)
					var n: Node2D = get_child(get_child_count() - 1)
					n.set_process(false)
					sangres.append({"n": n, "t0": antes + SueloRoto.retraso(f_suelo, p, ab.suelo_roto), "hecho": 0.0})
			for col in tiempos.size():
				# (07/12) EN VIVO, los del suelo que en el juego van en SEGUNDOS DE VERDAD (las grietas y ondas del martillo:
				# SueloRoto.al_ritmo_de_pelea falso) no se escalan con la pelea: su tiempo es el real (tt / escala).
				var t_s: float = float(tiempos[col])
				if _vivo and not SueloRoto.al_ritmo_de_pelea(int(ab.suelo_roto)):
					t_s /= maxf(_paso_vivo * 60.0, 0.01)
				s.set("_t", t_s)
				if is_instance_valid(s_viento):
					s_viento.set("_t", float(tiempos[col]))
					for hijo_v in ["_geiser", "_aire", "_atras", "_delante"]:
						if s_viento.get(hijo_v) != null:
							(s_viento.get(hijo_v) as Node2D).queue_redraw()
					s_viento.queue_redraw()
				for sg in sangres:
					var quiere: float = float(tiempos[col]) - float(sg["t0"])
					while float(sg["hecho"]) + 0.01 <= quiere:
						(sg["n"] as Node2D).call("_process", 0.01)
						sg["hecho"] = float(sg["hecho"]) + 0.01
					(sg["n"] as Node2D).visible = quiere >= 0.0
				for hijo in ["_geiser", "_aire", "_atras", "_delante"]:
					if s.get(hijo) != null:
						(s.get(hijo) as Node2D).queue_redraw()
				s.queue_redraw()
				await magia_va._viñeta(hoja, col + 1, fila, "%s · %s · %.2f s" % [ab.nombre, dir_n, float(tiempos[col])])
			s.queue_free()
			if is_instance_valid(s_viento):
				s_viento.queue_free()
			for sg in sangres:
				if is_instance_valid(sg["n"]):
					(sg["n"] as Node).queue_free()
			await get_tree().process_frame
		var carpeta: String = "%s/%s" % [salida, CARPETA.get(arma, arma)]
		DirAccess.make_dir_recursive_absolute(carpeta)
		var ruta: String = "%s/%s%s.png" % [carpeta, nom, "_dual" if arma == "maza2" else ""]
		if not _vivo:
			hoja.save_png(ruta)
		print("[hoja] ", ruta)
	if _vivo and OS.get_environment("ATAQUES_UNA_VEZ") == "":
		call_deferred("_correr")   # otra vuelta, hasta que se cierre la ventana
		return
	get_tree().quit(0)
