# ============================================================
# EL ESCUDO DE LUZ EN EL MAPA (paso 4, 06/12): halo y alas sobre el cuerpo de quien lo lleve FUERA de la pelea.
# Llega en el codigo de la imbuicion (bits de escudo_luz_ficha.gd), asi que sale en el jugador, en cada compañero y en
# el avatar del otro humano por el mismo camino que el aura del Manto, sin canal nuevo. Lo llama MunecoJugador.poner_imbue.
# En la pelea tactica NO: alli lo pinta vista_grupo siguiendo al combatiente (y este se quita para no salir dos veces).
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _TEscudoLuz = preload("res://scripts/fx/escudo_luz.gd")
const _TFormasGolpe = preload("res://scripts/ui/tactico/formas_golpe.gd")
const NOMBRE := "EscudoLuzMapa"


# 'nivel' 0 = sin escudo (se rompe: plumas), 1..7 = cuanto queda (encoge las alas).
static func poner(muneco: Node2D, nivel: int) -> void:
	if muneco == null or not is_instance_valid(muneco):
		return
	var cuerpo: Node2D = muneco.get_parent() as Node2D
	if cuerpo == null:
		return
	var ya = CapaPixel.hijo_de(cuerpo, NOMBRE)
	if nivel <= 0:
		if ya != null:
			ya.name = NOMBRE + "Roto"
			ya.romper()
		return
	if ya == null:
		ya = _TEscudoLuz.new()
		ya.name = NOMBRE
		ya._rng.seed = muneco.get_instance_id()
		var base: int = (muneco as CanvasItem).z_index
		ya._z = [Game.Z_PERSONAJES - 1, mini(base + 1100, RenderingServer.CANVAS_ITEM_Z_MAX)]
		cuerpo.add_child(ya)
		CapaPixel.meter(ya)   # (26/12, el jefe) el pixel de los personajes
		_medir(ya, muneco, cuerpo)
	ya.fuerza = float(nivel) / 7.0


# El dibujo entero del muñeco, cuando ya esta pintado (en el mismo fotograma en que nace aun no tiene marco).
static func _medir(e: Node2D, muneco: Node2D, cuerpo: Node2D) -> void:
	if not e.is_inside_tree():
		return
	e.get_tree().process_frame.connect(func() -> void:
		if not is_instance_valid(e) or not is_instance_valid(muneco) or not is_instance_valid(cuerpo):
			return
		var r: Rect2 = _TFormasGolpe.rect_dibujo_entero(muneco)
		if r.has_area():
			e.cuerpo = Rect2(r.position - cuerpo.global_position, r.size), CONNECT_ONE_SHOT)


# La pelea tactica lo pinta ella (siguiendo al combatiente): mientras tanto, fuera el del mapa sin plumas.
static func quitar(muneco: Node2D) -> void:
	var cuerpo: Node2D = muneco.get_parent() as Node2D if muneco != null and is_instance_valid(muneco) else null
	var ya = CapaPixel.hijo_de(cuerpo, NOMBRE) if cuerpo != null else null
	if ya != null:
		ya.queue_free()
