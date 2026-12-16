# ============================================================
# LOS PARTOS EN LA ROCA DE LA CUEVA (16/12, el jefe: "ahora que las formas son nuevas deja vacios visuales en las paredes, no
# se ve la grieta en las paredes nuevas"). El aviso (wall_birth_fx.gd) hacia temblar una copia de las BALDOSAS de la pared,
# pero la roca de la cueva no tiene baldosas: la pinta el shader de roca_suave.gd, y debajo hay suelo. Cogia ese suelo y lo
# ponia, a cuadros, encima de la pared.
# Aqui la copia que tiembla es un trozo redondeado de LA MISMA roca: discos con el mismo material y las UV de su sitio, asi
# que sale identica, con su contorno, y sin costuras de celda.
# (tema de wall_birth_fx.gd y avisos_piso.gd; sin class_name, por preload)
# ============================================================
extends Node2D

const RADIO := 1.0        # lo que tiembla del todo alrededor de cada celda, en celdas
const RADIO_HALO := 1.8   # y lo que tiembla a medias
const LADOS := 28
const DENTRO := 0.44      # el campo por debajo de esto es roca seguro (el dibujo corta en 0,5 con un ruido de 0,06)

var _centros: PackedVector2Array = []
var _radio: float = 32.0
var _tam := Vector2.ONE


static func _roca(piso) -> ColorRect:
	if not DungeonGenerator.CUEVA or piso == null or piso.get("_geo") == null or not is_instance_valid(piso._geo):
		return null
	return piso._geo.find_child("RocaSuave", true, false) as ColorRect


# ¿Esta celda es pared de la cueva? (Las formaciones son piedras sueltas sobre suelo: no.)
static func es_roca(piso, c: Vector2i) -> bool:
	return DungeonGenerator.CUEVA and piso != null and piso.get("gen") != null and piso.gen.es_solido(c) \
		and not piso._es_formacion.has(c)


# El trozo de roca de esas celdas, con 'radio' celdas alrededor de cada una. Cuelga JUSTO ENCIMA de la roca, por debajo del
# musgo, las vetas y lo demas que va pegado a la pared (encima de todo, el aviso los borraba). Lo quita quien lo pide.
static func copia(piso, celdas: Array, radio: float) -> Node2D:
	var rect := _roca(piso)
	if rect == null:
		return null
	var n = (load("res://scripts/world/piso/roca_parto.gd") as Script).new()
	n.material = rect.material   # (el mismo, no una copia: si se abre una ruina, cambia con la pared)
	n._tam = rect.size
	var lado: float = float(DungeonGenerator.CELDA)
	n._radio = radio * lado
	for c in celdas:
		n._centros.append((Vector2(c) + Vector2(0.5, 0.5)) * lado)
	rect.get_parent().add_sibling(n)
	return n


func _draw() -> void:
	for c in _centros:
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		for i in LADOS:
			var p: Vector2 = (c + Vector2.from_angle(TAU * float(i) / float(LADOS)) * _radio).clamp(Vector2.ZERO, _tam)
			pts.append(p)
			uvs.append(p / _tam)
		draw_colored_polygon(pts, Color.WHITE, uvs)


# Para el BOQUETE: ¿este punto (px del piso) cae en la roca que se ve? El hueco se abre en la pared, no en el suelo de
# delante. Sin cueva, vacio (= sin recorte).
static func filtro(piso) -> Callable:
	var rect := _roca(piso)
	if rect == null or not rect.has_meta(&"campo"):
		return Callable()
	var campo: Image = rect.get_meta(&"campo")
	var mena: GDScript = load("res://scripts/world/mena_aspecto.gd")
	return func(p: Vector2) -> bool: return mena._suelo_en(campo, p) < DENTRO
