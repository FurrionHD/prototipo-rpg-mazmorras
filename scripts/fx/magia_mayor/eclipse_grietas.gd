# ============================================================
#  eclipse_grietas.gd -- LAS GRIETAS DE FAUCES DEL VACIO QUE ESTAN ABIERTAS EN ESTA PANTALLA (13/12). El hechizo pasa por tres
#  manos que no se conocen, y las grietas tienen que ser LAS MISMAS de principio a fin:
#    el RECITADO (scripts/ui/tactico/grietas_canto.gd): nacen y crecen con cada frase -> empezar() / recitar() / cortar()
#    el LANZAMIENTO (eclipse_abismo.gd, que llega con los golpes): las coge() y las abre
#    las que SE QUEDAN (nodo Las grietas no se cierran, eclipse_queda.gd): el lanzamiento las deja() y ella las recoge()
#  Se buscan por su sitio: el lanzamiento puede llegar antes o despues que el final del recitado (van por canales distintos).
#  Sin class_name: se usa por load/preload.
# ============================================================
extends RefCounted

const CERCA := 24.0        # px: es la misma (por la red el sitio llega redondeado)
const ESPERA_S := 5.0      # el recitado acabo y nadie ha venido a por ellas: se deshacen

static var _canto: Array = []     # {centro, brechas, semilla, cogida}
static var _quedan: Array = []    # {centro, brechas}


# La semilla del sitio: de que lado sale el gusano y como se raja. La misma en todas las pantallas.
static func semilla_de(centro: Vector2) -> int:
	return (((roundi(centro.x) * 73856093) ^ (roundi(centro.y) * 19349663)) & 0x3FFFFFFF) | 1


static func empezar(padre: Node, engendros: bool, centro: Vector2, radio: float) -> Dictionary:
	var s: int = semilla_de(centro)
	var reg: Dictionary = {"centro": centro, "semilla": s, "cogida": false,
		"brechas": load("res://scripts/fx/magia_mayor/eclipse_abismo.gd").crear_brechas(padre, engendros, centro, radio, s)}
	_canto.append(reg)
	return reg


# 'parte' = frases dichas / frases
static func recitar(reg: Dictionary, parte: float) -> void:
	if bool(reg["cogida"]):
		return   # ya son del lanzamiento
	for b in _vivas(reg["brechas"]):
		b.recitar(parte)


# Se lo cortan (o falla, o se va): se encogen marcha atras.
static func cortar(reg: Dictionary) -> void:
	_canto.erase(reg)
	if bool(reg["cogida"]):
		return
	for b in _vivas(reg["brechas"]):
		b.cortar()


# Recitado entero y soltado: se quedan donde estan hasta que llegue el lanzamiento.
static func soltar(reg: Dictionary, arbol: SceneTree) -> void:
	if not bool(reg["cogida"]) and arbol != null:
		arbol.create_timer(ESPERA_S, true).timeout.connect(func() -> void: cortar(reg))


# El lanzamiento: las de ese sitio, {} si no hay (recitado en el mapa, o me acabo de conectar).
static func coger(centro: Vector2) -> Dictionary:
	for reg in _canto:
		if (reg["centro"] as Vector2).distance_to(centro) <= CERCA and not _vivas(reg["brechas"]).is_empty():
			reg["cogida"] = true
			_canto.erase(reg)
			return reg
	return {}


static func dejar(centro: Vector2, brechas: Array) -> void:
	_quedan.append({"centro": centro, "brechas": brechas})
	if _quedan.size() > 8:
		_quedan.pop_front()


static func recoger(centro: Vector2) -> Array:
	for q in _quedan:
		if (q["centro"] as Vector2).distance_to(centro) <= CERCA:
			_quedan.erase(q)
			return _vivas(q["brechas"])
	return []


static func _vivas(brechas: Array) -> Array:
	return brechas.filter(func(b): return is_instance_valid(b) and not b.is_queued_for_deletion())
