# ============================================================
#  prueba_onda_altar.gd -- LA ONDA DEL ALTAR EN LA SALA (18/12, net/red/altar_onda_sala.gd): a 4 casillas, tras 1 s dentro,
#  una vez; no se repite hasta salir (con margen); fuera del pueblo, nunca. Y lo que cura (altar_cura.gd).
#   godot --headless --path . res://tools/prueba_onda_altar.tscn
# ============================================================
extends Node

const Onda := preload("res://scripts/net/red/altar_onda_sala.gd")
const Cura := preload("res://scripts/core/game/altar_cura.gd")
const PEER := 77
var _mal: int = 0


func _ready() -> void:
	_probar.call_deferred()


func _ver(ok: bool, que: String) -> void:
	print(("BIEN " if ok else "MAL ") + que)
	if not ok:
		_mal += 1


func _en(casillas: float, lugar: String = "pueblo") -> void:
	Net._peers[PEER] = {"lugar": lugar, "pos": Onda.centro() + Vector2(casillas * PuebloPlano.CELDA, 0)}


func _probar() -> void:
	var o = Onda.new()
	_en(3.0)
	o.tick(0.5)
	_ver(o._dentro.has(PEER) and float(o._dentro[PEER]) > 0.0, "A 3 casillas empieza a contar y aun no la suelta")
	o.tick(0.6)
	_ver(float(o._dentro.get(PEER, 0.0)) < 0.0, "Al segundo dentro, la suelta")
	o.tick(2.0)
	_ver(float(o._dentro.get(PEER, 0.0)) < 0.0, "Quieto dentro no se repite")
	_en(4.5)
	o.tick(0.5)
	_ver(float(o._dentro.get(PEER, 0.0)) < 0.0, "En el borde (4,5) aun no cuenta como salido")
	_en(6.0)
	o.tick(0.5)
	_ver(not o._dentro.has(PEER), "Lejos ya ha salido: la proxima vez vale otra vez")
	_en(3.5)
	o.tick(0.5)
	_en(5.0)
	o.tick(0.6)
	_ver(not o._dentro.has(PEER), "Si se va antes del segundo, no la suelta")
	_en(1.0, "piso:3")
	o.tick(2.0)
	_ver(not o._dentro.has(PEER), "Fuera del pueblo, nunca")
	Net._peers.erase(PEER)
	o.tick(0.5)
	_ver(o._dentro.is_empty(), "El que se va de la sala se olvida")

	# LO QUE CURA
	var pj := PersonajeData.new()
	pj.current_hp = 5.0
	pj.current_mp = 1.0
	pj.herida_vacio = 0.2
	var r: Dictionary = Cura.curar([pj])
	_ver(pj.current_hp == -1.0 and pj.current_mp == -1.0 and pj.stamina == -1.0, "Vida, mana y energia a tope")
	_ver(bool(r["herida"]) and pj.herida_vacio == 0.0, "Cierra la herida del Vacio")
	_ver(Cura.texto(4, 2, false).contains("grupo (4)") and Cura.texto(4, 2, false).contains("2 estados"), "El aviso dice a cuantos y que quita")
	print("TODO BIEN" if _mal == 0 else "FALLOS: %d" % _mal)
	get_tree().quit(1 if _mal > 0 else 0)
