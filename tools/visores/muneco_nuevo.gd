# ============================================================
#  muneco_nuevo.gd  --  HERRAMIENTA, no parte del juego (21/12).
#  EL PERSONAJE NUEVO ENCIMA DEL DE SIEMPRE, para ver las escenas del juego con los nuevos sin haberlos horneado: tapa las
#  capas del MunecoJugador y dibuja la hoja que hace tools/sprites_sdf/personaje_hojas_escena.py. Sigue a lo que el juego le
#  mande animar (walk -> pasear, lo demas -> quieto), salvo que 'guion' diga otra cosa: guion() -> [animacion, dir, fotograma]
#  o [] (fotograma -1 = que corra solo).
# ============================================================
extends Sprite2D

const CARPETA := "res://tools/salida/sdf/personajes/escena/"
const QUIENES := ["nora", "teo", "iris", "bruno"]
const W := 128
const H := 128
const PIES := Vector2(64, 86)          # el lienzo de personaje_prueba_sdf.py (MODELO)
const FPS := {"quieto": 4.0, "pasear": 8.0, "leer": 4.5, "elevarse": 6.0, "celebrar": 12.0}

var guion: Callable
var quien: String = ""
var _filas: Dictionary = {}
var _reloj: float = 0.0
var _anim: String = ""


static func poner(mu: Node2D, indice: int) -> Sprite2D:
	var s: Sprite2D = load("res://tools/visores/muneco_nuevo.gd").new()
	s.quien = QUIENES[indice % QUIENES.size()]
	mu.add_child(s)
	return s


func _ready() -> void:
	name = "Nuevo"
	process_priority = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture = ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(CARPETA + quien + ".png")))
	_filas = JSON.parse_string(FileAccess.get_file_as_string(CARPETA + quien + ".json"))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	centered = false
	region_enabled = true
	offset = -PIES
	position = Vector2(0, PoseJugador.PIES_BAJO_NODO)
	scale = Vector2.ONE * PoseJugador.escala_sprite()
	z_index = 3
	_process(0.0)


func _process(delta: float) -> void:
	var mu: Node = get_parent()
	for h in mu.get_children():
		if h != self and h is CanvasItem and not (h is SombraSuelo):
			h.visible = false
	var partes: PackedStringArray = String(mu.call("anim_actual")).rsplit("_", true, 1)
	var dir: int = int(partes[1]) if partes.size() > 1 else 0
	var anim: String = "pasear" if partes[0] == "walk" or partes[0].ends_with("_and") or partes[0] == "correr" else "quieto"
	var marco: int = -1
	if guion.is_valid():
		var g: Array = guion.call(mu)
		if not g.is_empty():
			anim = g[0]
			dir = g[1]
			marco = g[2]
	if anim != _anim:
		_anim = anim
		_reloj = 0.0
	_reloj += delta
	var f: Array = _filas.get("%s_%d" % [anim, dir], _filas["quieto_%d" % dir])
	var n: int = int(f[1])
	if marco < 0:
		marco = int(_reloj * float(FPS.get(anim, 8.0)))
		marco = mini(marco, n - 1) if anim == "celebrar" else marco % n
	region_rect = Rect2(mini(marco, n - 1) * W, int(f[0]) * H, W, H)
