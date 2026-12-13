# ============================================================
# EL HERALDO DEL VACIO SOBRE EL CUERPO (13/12): corona y capa (vacio/heraldo.gd) de quien lleve la imbuicion de CUERPO de Vacío,
# en el mapa y en la pelea. Sale del codigo de ImbueVisual (bits de la corona), asi que llega por el mismo camino que el aura
# de los Mantos: jugador, compañeros, avatar del otro humano y espejo de la pelea. Lo llama MunecoJugador._aplicar_imbue.
# Sin class_name: se usa por preload.
# ============================================================
extends RefCounted

const _TV = preload("res://scripts/fx/vacio/heraldo.gd")
const NOMBRE := "HeraldoVacio"


static func poner(muneco: Node2D, cod: int) -> void:
	var cuerpo: Node2D = muneco.get_parent() as Node2D if muneco != null and is_instance_valid(muneco) else null
	if cuerpo == null:
		return
	var ya = CapaPixel.hijo_de(cuerpo, NOMBRE)
	if not ImbueVisual.es_heraldo(cod):
		if ya != null:
			ya.name = NOMBRE + "Fuera"
			ya.quitar()
		return
	if ya == null:
		ya = _TV.poner(cuerpo, Rect2(-11, PoseJugador.PIES_BAJO_NODO - 42, 22, 43), int(muneco.get_instance_id() & 0xFFFFFF))
		ya.name = NOMBRE
	var corona: int = ImbueVisual.corona(cod)
	ya.despierto = corona > ImbueVisual.CORONA_DESPIERTA
	ya.esquirlas = 0 if ya.despierto else corona
