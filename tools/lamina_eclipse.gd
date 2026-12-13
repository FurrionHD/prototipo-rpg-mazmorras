# HERRAMIENTA (CON VENTANA, 13/12). EL EFECTO NUEVO DEL ECLIPSE en bucle (scripts/fx/magia_mayor/eclipse_abismo.gd y los suyos),
# con slimes de verdad: el RECITADO (las grietas crecen frase a frase; a veces se lo cortan) y el lanzamiento.
#   VER=1 = el gusano grande (sin mejoras), VER=2 = los engendros; sin VER, alterna. VIEJO=1 = el efecto de antes.
#   FOTO=ruta.png TIEMPOS=0.5,1.0 -> una tira con esos momentos y cierra.
#   godot --path . --position 20,20 --resolution 900x560 res://tools/lamina_eclipse.tscn
extends "res://tools/lamina_tormenta.gd"

const _TA2 = preload("res://scripts/fx/magia_mayor/eclipse_abismo.gd")
const _TB = preload("res://scripts/fx/magia_mayor/eclipse_brecha.gd")
var _vuelta: int = 0
var _ver: int = 0


func _perfecta() -> void:
	if OS.get_environment("VIEJO") == "1":
		_rot.text = "ECLIPSE (el de antes)"
		_sem += 1
		await _recitar_viejo()
		var f = _forma(Vector2(0, 10))
		f.radio = 140.0
		_TM.area(self, f, _TM.Modo.ECLIPSE, _sem, 0.0)
		await _espera(4.5)
		return
	# (13/12) el elegido: el camino de la 3, con sus referencias. VER=1 = sin mejoras (el gusano), VER=2 = con engendros.
	var solo: int = int(OS.get_environment("VER")) if OS.get_environment("VER") != "" else 0
	_ver = solo if solo > 0 else _ver % 2 + 1
	_sem += 1
	for b in _bichos:   # como en el juego: los gusanos se ordenan contra los enemigos (eclipse_abismo._ordenar)
		b.add_to_group(&"enemy")
	# EL RECITADO: las grietas crecen frase a frase (las frases DEL HECHIZO: el Eclipse tiene 4); de vez en cuando se lo CORTAN
	# tras la segunda
	_vuelta += 1
	var nf: int = (load("res://resources/spells/eclipse.tres") as SpellData).frases.size()
	# EL CIRCULO DEL VACIO a sus pies (sellos_vacio.gd): el hechizo, ya de Vacio (en el .tres aun no: va con el arbol nuevo)
	var sp: SpellData = (load("res://resources/spells/eclipse.tres") as SpellData).duplicate()
	sp.elemento = Elementos.Elemento.VACIO
	sp.elemento_mix = {}
	var circ: CirculoMagico = CirculoMagico.crear(self, sp, _yo.position)
	var brs: Array = _TA2.crear_brechas(self, _ver == 2, Vector2(0, 10), 140.0, _sem)
	var nombre: String = "el GUSANO del abismo" if _ver == 1 else "los ENGENDROS: gusanitos de varias grietas"
	for f in nf:
		if f == 2 and _vuelta % 4 == 0 and OS.get_environment("FOTO") == "":
			_rot.text = "RECITANDO... y le CORTAN el conjuro"
			for b in brs:
				b.cortar()
			circ.fallar()
			await _espera(1.6)
			return
		_rot.text = "RECITANDO (%s): frase %d de %d" % [nombre, f + 1, nf]
		for b in brs:
			b.recitar(float(f + 1) / float(nf))
		circ.a_la_frase(f + 1)
		await _espera(0.9)
	_rot.text = "ECLIPSE: " + nombre
	circ.disparar()
	_TA2.lanzar(self, _ver == 2, Vector2(0, 10), 140.0, _bichos.map(func(b): return _pies(b)), _sem, brs)
	var come: float = _TA2.t_come() if _ver == 1 else _TA2.T_OJO + _TA2.En.VUELO + 0.3
	for b in _bichos:
		var tw: Tween = create_tween()
		tw.tween_interval(come)
		tw.tween_property(b, "modulate", Color(1.6, 1.4, 2.0), 0.06)
		tw.tween_property(b, "modulate", Color.WHITE, 0.25)
		tw.tween_interval(_TA2.t_luz() - come - 0.31)
		tw.tween_property(b, "modulate", Color(1.7, 1.5, 1.1), 0.1)
		tw.tween_property(b, "modulate", Color.WHITE, 0.6)
	await _espera(_TA2.t_total() + 0.8)


func _supercelula() -> void:
	await _perfecta()


# EL DE ANTES, con su circulo de antes (luz y oscuridad), frase a frase, para compararlos
func _recitar_viejo() -> void:
	var sp: SpellData = load("res://resources/spells/eclipse.tres")
	var circ: CirculoMagico = CirculoMagico.crear(self, sp, _yo.position)
	for f in sp.frases.size():
		_rot.text = "ECLIPSE (el de antes): frase %d de %d" % [f + 1, sp.frases.size()]
		circ.a_la_frase(f + 1)
		await _espera(0.9)
	_rot.text = "ECLIPSE (el de antes)"
	circ.disparar()
