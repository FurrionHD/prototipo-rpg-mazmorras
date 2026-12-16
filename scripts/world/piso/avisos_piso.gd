# ============================================================
# CELDAS Y AVISOS: celdas rotas y pintadas, agua, celda de un punto y los avisos de pared
# (tema de dungeon_floor.gd; llega a la capa por _piso)
# ============================================================
extends RefCounted


var _piso   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_piso = capa


# El aviso de la pared. Aqui hace falta para pintar los brotes REPLICADOS (ver pintar_aviso_pared);
# los propios los monta SpawnZone con su propia copia del script.
var _fx_pared_script: GDScript = preload("res://scripts/world/wall_birth_fx.gd")


# ------------------------------------------------------------
#  GEOMETRIA
#
#  LO QUE SE VE va en TileMapLayer (uno por capa de TerrenoSprites); LO QUE CHOCA sigue siendo el
#  mismo StaticBody2D de siempre, con una forma por TRAMO FUSIONADO. Son dos cosas distintas y se
#  separan a proposito:
#    - la colision quiere POCAS formas gordas (por eso los tramos fusionados de gen.muros_fusionados)
#    - el dibujo quiere variedad POR CELDA (si no, una pared larga es la misma baldosa clonada y se
#      ve la cuadricula)
#  Fusionar el dibujo era justo lo que impedia darle variedad, y un TileMapLayer ya batchea el
#  dibujado por dentro, asi que no se pierde nada por pintar celda a celda.
#
#  Antes esto eran ColorRect de un color plano. La colision NO ha cambiado ni una linea.
# ------------------------------------------------------------

# Los TileMapLayer por capa (ver TerrenoSprites.CAPAS_ORDEN). Cuelgan de _geo, asi que se los
# lleva por delante el queue_free de _limpiar como todo lo demas.
const _ROCA := preload("res://scripts/world/piso/roca_parto.gd")
var _tm: Dictionary = {}
var _celdas_agua: Dictionary = {}
var _celdas_sumidero: Dictionary = {}

func celda_rota(c: Vector2i) -> bool:
	return _piso._celdas_rotas.has(c)


# ¿Hay algo pintado en esa celda, sea muro o suelo? Lo pregunta la GRIETA para saber por donde puede
# correr: una pared que revienta se raja tambien hacia el SUELO de delante y hacia las paredes de al
# lado, asi que no se le puede atar a las celdas que estallan. Lo unico que no puede es dibujarse
# sobre el vacio, que ahi no hay nada que partir.
func celda_pintada(c: Vector2i) -> bool:
	for capa in ["muro", "suelo"]:
		var tml: TileMapLayer = _tm.get(capa, null)
		if tml != null and tml.get_cell_source_id(c) >= 0:
			return true
	return false


# ¿Por esta celda corre AGUA? Riachuelo, sumidero o el charco de pescar. Lo pregunta la GRIETA, que
# es lo unico que se dibuja por encima de todo lo que hay pintado: la piedra se raja, el agua no, y
# ver una grieta cruzando la corriente rompe la escena entera.
#
# El charco va con margen 0: la ORILLA es tierra y ahi la grieta si tiene sentido.
func celda_con_agua(c: Vector2i) -> bool:
	if _celdas_agua.has(c) or _celdas_sumidero.has(c):
		return true
	return _piso.estanque_recolectables.celda_en_estanque(c, 0)


func soltar_celdas_rotas(celdas: Array) -> void:
	for c in celdas:
		_piso._celdas_rotas.erase(c)



# De pixeles del mundo a celda. floor() y no int(): con coordenadas negativas int() trunca hacia
# cero y la celda sale corrida (misma nota que en _anunciar_boss).
func celda_de_px(px: Vector2) -> Vector2i:
	var lado: float = float(DungeonGenerator.CELDA)
	return Vector2i(int(floor(px.x / lado)), int(floor(px.y / lado)))


# Le presta al aviso las celdas de la capa que le toque y las apunta como "en obras". Es el embudo
# por el que pasan los TRES caminos (el brote de la zona, el parto del jefe y el aviso replicado por
# red), asi que ninguno se puede saltar el registro.
#
# Devuelve false si no ha podido, y entonces quien llama se cae al aviso de color de siempre.
func montar_aviso(fx: Node, celdas: Array, dur: float, amp: float, col: Color) -> bool:
	if celdas.is_empty():
		return false
	# LA CAPA: si esas celdas son pared, la del muro; si no (el jefe sale del suelo de su sala), la
	# del suelo. Se decide mirando donde hay baldosa de verdad, no adivinando por quien llama.
	var muro: TileMapLayer = _tm.get("muro", null)
	var suelo: TileMapLayer = _tm.get("suelo", null)
	var capa: TileMapLayer = null
	var es_muro: bool = false
	var libres: Array = []
	for c in celdas:
		var cel: Vector2i = c as Vector2i
		if _piso._celdas_rotas.has(cel):
			continue   # ya la tiene otro parto: esa no
		# (16/12) en la cueva la pared no tiene baldosas (la pinta roca_suave.gd) y debajo hay suelo: es muro si es roca.
		var baldosa: bool = muro != null and muro.get_cell_source_id(cel) >= 0
		var en_muro: bool = baldosa or _ROCA.es_roca(_piso, cel)
		var la_suya: TileMapLayer = muro if baldosa else suelo
		if la_suya == null or la_suya.get_cell_source_id(cel) < 0:
			continue
		# TODAS DE LA MISMA CAPA. Un tramo a caballo entre muro y suelo tendria que prestar de dos
		# TileMapLayer a la vez y devolverlas a cada uno: manda la primera y las que no casen se
		# quedan fuera, que como mucho cuesta una celda sin temblar.
		if capa == null:
			capa = la_suya
			es_muro = en_muro
		elif capa != la_suya or es_muro != en_muro:
			continue
		libres.append(cel)
	if capa == null or libres.is_empty():
		return false
	# Si lo que revienta es MURO o SUELO. El aviso lo necesita para el boquete: el suelo se ve cenital
	# y siempre lleva agujero, la pared solo si te enseña la cara (ver WallBirthFx._caras_de).
	if not fx.iniciar_capa(_piso, capa, libres, float(DungeonGenerator.CELDA), dur, amp, col,
			es_muro):
		return false
	for c in libres:
		_piso._celdas_rotas[c] = true
	return true


func pintar_aviso_pared(paredes_px: Array, dur: float, amp: float, col: Color) -> void:
	if paredes_px.is_empty() or _piso._geo == null or not is_instance_valid(_piso._geo):
		return
	var fx = _fx_pared_script.new()
	fx.position = paredes_px[0]
	_piso._geo.add_child(fx)
	# LA PIEDRA DE VERDAD tambien en el espejo, por el mismo embudo que el aviso propio. Esto se quedo
	# en el aviso de color cuando se hizo la piedra, y el compañero veia el cuadro rojo de antes (salvo
	# cuando le tocaba simular el piso a el). Las dos maquinas tienen las mismas baldosas, asi que las
	# celdas que llegan en pixeles caen sobre la misma pared.
	var celdas: Array = []
	for px in paredes_px:
		celdas.append(celda_de_px(px as Vector2))
	if not montar_aviso(fx, celdas, dur, amp, col):
		fx.iniciar_tramo(float(DungeonGenerator.CELDA), dur, amp, col, paredes_px)
	# El espejo no tiene reloj de parto: el aviso se borra solo cuando se cumple su duracion.
	fx.borrarse_al_acabar(dur)
