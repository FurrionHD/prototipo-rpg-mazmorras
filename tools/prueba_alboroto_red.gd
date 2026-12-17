# ============================================================
#  prueba_alboroto_red.gd  --  EL ALBOROTO Y SU BARRA, con su sala (17/12): el ruido llega a la barra del jugador, al llenarse
#  sale la emboscada y empieza el respiro, y durante el respiro no sube. Con ventana saca fotos (VER_FOTOS=<carpeta>).
# ============================================================
extends Node

var j = null


func _ready() -> void:
	call_deferred("_empezar")


func _empezar() -> void:
	reparent(get_tree().root)
	var hueco := Node.new()
	get_tree().root.add_child(hueco)
	get_tree().current_scene = hueco
	process_mode = Node.PROCESS_MODE_ALWAYS
	j = preload("res://tools/prueba_con_jugador.gd").new()
	add_child(j)
	j.con_sonda = true
	if not await j.arrancar("prueba_alboroto_red", 79, 1):
		print("FALLA no entro al piso")
		get_tree().quit(1)
		return
	var mal: int = 0
	await j._esperar(2.0)
	Cargando.ocultar()
	mal += _ve("hay medidor en el piso (%.2f)" % Net.alboroto.lleno, Net.alboroto.lleno >= 0.0)
	_foto("1_al_entrar")
	var antes: float = Net.alboroto.lleno
	Net.pisos.aportar_alboroto(45.0)
	await j._esperar(1.6)
	mal += _ve("el ruido se ve en la barra (%.2f -> %.2f)" % [antes, Net.alboroto.lleno], Net.alboroto.lleno >= antes + 0.1)
	_foto("2_con_ruido")
	var t := 0.0
	while Net.alboroto.respiro == 0 and t < 60.0:   # (la sala solo deja subir 12 por segundo)
		Net.pisos.aportar_alboroto(12.0)
		await j._esperar(1.0)
		t += 1.0
	mal += _ve("se llena, sale la emboscada y empieza el respiro (%d s)" % Net.alboroto.respiro, Net.alboroto.respiro > 150)
	_foto("3_respiro")
	Net.pisos.aportar_alboroto(40.0)
	await j._esperar(1.6)
	mal += _ve("en el respiro no sube (%.2f)" % Net.alboroto.lleno, Net.alboroto.lleno == 0.0)
	print("RESULTADO: %s" % ("TODO BIEN" if mal == 0 else "%d MAL" % mal))
	await j.cerrar() if j.has_method("cerrar") else null
	get_tree().quit(0 if mal == 0 else 1)


func _ve(que: String, bien: bool) -> int:
	print("%s %s" % ["ok " if bien else "MAL", que])
	return 0 if bien else 1


func _foto(nombre: String) -> void:
	var d: String = OS.get_environment("VER_FOTOS")
	if d != "" and DisplayServer.get_name() != "headless":
		get_viewport().get_texture().get_image().save_png(d + "/alb_%s.png" % nombre)
