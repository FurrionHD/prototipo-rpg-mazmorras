# ============================================================
# LO QUE LLEVA ENCIMA TU GRUPO en el mapa: imbuiciones, escudos de agua y estados
# (tema de combat_tactico.gd: combat.turno_mapa.vista_grupo; llega a el por _tm)
# ============================================================
extends RefCounted
const _TEscudoLuz = preload("res://scripts/fx/escudo_luz.gd")   # (06/12) halo y alas del Escudo de luz
const _TEscudoSombra = preload("res://scripts/fx/escudo_sombra.gd")   # (12/12) alas de murcielago y cuernos (Manto umbrio)

const Pantalla = preload("res://scripts/ui/combat.gd")
const Mod = preload("res://scripts/ui/combat_tactico.gd")

var _pantalla: Pantalla
var _tm:
	get: return _pantalla.turno_mapa


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# Lo llama combat._update_hp tras cada cambio de verdad: en solitario el arbol esta en pausa y el
# jugador no repinta solo.
func refrescar_barras_grupo() -> void:
	var pl: Node = _tm._jugador_local()
	if pl != null:
		pl.refrescar_barras()
	pintar_imbuiciones()
	pintar_escudos_agua()


# LA IMBUICION DE CADA UNO DE LOS TUYOS, EN SU CUERPO (aura del Manto, efecto del Filo en el arma). En
# pelea sale del COMBATIENTE: el Filo emponzoñado se pone a media pelea y las cargas se gastan golpe a
# golpe, y la ficha no se entera hasta el cierre. Vale en el espejo (el maniqui trae sus campos).
# 'soltar' devuelve cada muñeco a lo que diga su ficha (al acabar la pelea).
func pintar_imbuiciones(soltar: bool = false) -> void:
	for c in _pantalla._aliados:
		var cu: Node2D = _tm.cuerpo_de(c)
		if cu == null:
			continue
		var m = cu.get("_muneco")
		if m is MunecoJugador:
			(m as MunecoJugador).poner_imbue_pelea(-1 if soltar else ImbueVisual.de_combatiente(c))


# EL ESCUDO DE AGUA del set Marea, en el cuerpo de cada uno de los tuyos que lo lleve (09/10, EscudoAgua): la burbuja se
# pone cuando hay escudo y se va sola al romperse (revienta). Mira al combatiente, asi que en el espejo sale de lo que
# llega en la instantanea. 'soltar' = se acaba la pelea: fuera todas (son hijas de los cuerpos del mapa).
func pintar_escudos_agua(soltar: bool = false) -> void:
	for c in _pantalla._aliados:
		var cu: Node2D = _tm.cuerpo_de(c)
		if cu == null:
			continue
		if soltar:
			EscudoAgua.quitar(cu)
			_TEscudoLuz.quitar(cu)
			_TEscudoSombra.quitar(cu)
		elif (c.escudo_luz or preload("res://scripts/ui/magia/nodos_mantos.gd").elem_escudo(c) == Elementos.Elemento.LUZ) \
				and c.agua_vista() > 0.0 and c.is_alive():
			# (06/12) EL ESCUDO DE LUZ (Luz restauradora): halo y alas (escudo_luz.gd), en vez de la burbuja. (12/12) TODOS
			# los escudos de luz (el del Manto aureo tambien): el jefe, "aplicarlo a todos los escudos de luz".
			EscudoAgua.quitar(cu)
			var m_l = cu.get("_muneco")
			var r_l: Rect2 = Mod._TFormasGolpe.rect_dibujo_entero(m_l) if m_l is Node2D else Rect2()
			if not r_l.has_area():
				r_l = _tm.bulto_visual(c)
				r_l.position -= _tm.pos_de(c) - cu.global_position
			var base_l: int = (m_l as CanvasItem).z_index if m_l is CanvasItem else Game.Z_PERSONAJES
			_TEscudoLuz.seguir(cu, c, r_l, Game.Z_PERSONAJES - 1, mini(base_l + 1100, RenderingServer.CANVAS_ITEM_Z_MAX))
		elif preload("res://scripts/ui/magia/nodos_mantos.gd").elem_escudo(c) == Elementos.Elemento.OSCURIDAD \
				and c.agua_vista() > 0.0 and c.is_alive():
			# (12/12) EL ESCUDO DE SOMBRA (Manto umbrio): alas de murcielago y cuernos (escudo_sombra.gd), sin burbuja.
			EscudoAgua.quitar(cu)
			var m_s = cu.get("_muneco")
			var r_s: Rect2 = Mod._TFormasGolpe.rect_dibujo_entero(m_s) if m_s is Node2D else Rect2()
			if not r_s.has_area():
				r_s = _tm.bulto_visual(c)
				r_s.position -= _tm.pos_de(c) - cu.global_position
			var base_s: int = (m_s as CanvasItem).z_index if m_s is CanvasItem else Game.Z_PERSONAJES
			_TEscudoSombra.seguir(cu, c, r_s, Game.Z_PERSONAJES - 1, mini(base_s + 1100, RenderingServer.CANVAS_ITEM_Z_MAX))
		elif c.runa_escudo_max > 0.0 and c.agua_vista() > 0.0 and c.is_alive():
			# EL DIBUJO ENTERO del muñeco (no su caja de choque, que es solo la parte de abajo: la primera lamina salio
			# con la burbuja en los pies). Ya esta donde esta el nodo, que es lo que sigue la burbuja.
			var m = cu.get("_muneco")
			var r: Rect2 = Mod._TFormasGolpe.rect_dibujo_entero(m) if m is Node2D else Rect2()
			if not r.has_area():
				r = _tm.bulto_visual(c)
				r.position -= _tm.pos_de(c) - cu.global_position
			# Sus z, los de las capas del muñeco (absolutos): justo debajo de la mas baja y encima de la mas alta.
			if m is Node2D:
				var zmin: int = 4096
				var zmax: int = -4096
				for capa in (m as Node2D).get_children():
					if capa is CanvasItem and (capa as CanvasItem).visible:
						zmin = mini(zmin, (capa as CanvasItem).z_index)
						zmax = maxi(zmax, (capa as CanvasItem).z_index)
				if zmin <= zmax:
					# Las capas van RELATIVAS al muñeco, que va en z absoluto (Game.Z_PERSONAJES): lo real es la suma.
					# Detras = por debajo de todos los muñecos; delante = por encima de cualquier capa de muñeco (el arma
					# de un compañero se empuja a ~2570 + 1024 y asomaba por encima de la burbuja; lo vio el, 09/10).
					var base_z: int = (m as CanvasItem).z_index
					# (09/10) Detras = por debajo de TODAS las bandas de los muñecos (Game.BANDA_MUNECO): la banda de
					# quien la lleva cambia al moverse, asi que no se ata a la de ahora.
					EscudoAgua.poner(cu, c, r, Game.Z_PERSONAJES - 1,
						mini(maxi(base_z + zmax + 1, EscudoAgua.Z_DELANTE), RenderingServer.CANVAS_ITEM_Z_MAX), true)
					continue
			EscudoAgua.poner(cu, c, r)


# El combatiente de uno de MIS personajes, para sus barras de arriba. En quien lleva la pelea sale de
# Game; en el ESPEJO, del roster: la fila que es mia y lleva su mismo cuerpo (Game.arena_mapa.indice_de_cuerpo).
func combatiente_de_mi_pj(pj: PersonajeData) -> Combatant:
	if not _pantalla._espejo:
		return Game.estados_mapa.combatant_de_pj(pj)
	var k: int = Game.arena_mapa.indice_de_cuerpo(pj)
	var filas: Array = _tm.roster_red.get("aliados", [])
	for i in mini(filas.size(), _pantalla._aliados.size()):
		var d: Dictionary = filas[i]
		if int(d.get("peer", -1)) == Mod._mi_id() and int(d.get("cuerpo", -2)) == k:
			return _pantalla._aliados[i]
	return null


# LOS ESTADOS de uno de MIS personajes, para debajo de su barra de arriba (08/10, playtest: "durante el combate no se
# ven los efectos; no se si me han quemado, envenenado o sangrado"). Los mismos chips que monta la pantalla de combate
# (combat_efectos._chips_de), que en el espejo llegan ya resueltos por la red.
func chips_de_mi_pj(pj: PersonajeData) -> Array:
	var c: Combatant = combatiente_de_mi_pj(pj)
	return _pantalla.efectos._chips_de(c) if c != null else []
