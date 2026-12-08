# LA EMBESTIDA RODANTE POR RED (08/12, el jefe probando: "sale primero la marca completa y luego ya sale el bicho rodando
# detras"). La pelea la lleva la SALA y yo la veo en ESPEJO, como en el juego. Le pido a la sala (sonda: escarabajo_rodar)
# que el escarabajo ruede hacia mi y miro en MI pantalla cuando empieza a verse su rastro (EfectoPixel 'rodada') y cuando
# empieza a moverse la bola: el rastro va DETRAS, nunca se dibuja mas alla de por donde ha pasado la bola.
#   <godot> --headless --path . res://tools/prueba_rodante_red.tscn -- nube_local
extends "res://tools/prueba_sello_red_guion.gd"

const ESCARABAJO := "res://scenes/actors/enemy/escarabajo.tres"
const HOLGURA := 0.1   # lo que el trazo puede ir por delante de lo recorrido (fraccion del camino)


func _ready() -> void:
	prefijo = ""
	slot = 63
	puerto = 24640
	if FileAccess.file_exists(ORDEN):
		DirAccess.remove_absolute(_ruta(ORDEN))
	if not preparar_mundo(GRUPO_A, CASA_A, GRUPO_B, CASA_B) or not await abrir_sala_y_entrar():
		await _acabar()
		return
	await _guion()
	await _acabar()


func _rastro_visible() -> bool:
	return _rastro_hecho() >= 0.0


# Lo que lleva dibujado el rastro (0..1: sus marcos de trazo, hasta _corte), o -1 si aun no se ve.
func _rastro_hecho() -> float:
	for n in get_tree().root.find_children("*", "Node2D", true, false):
		if n is EfectoPixel and String(n.get_meta("hoja", "")) == "rodada" and (n as EfectoPixel)._t >= 0.0:
			var e := n as EfectoPixel
			return clampf(e._t * e._fps / float(maxi(e._corte, 1)), 0.0, 1.0)
	return -1.0


func _guion() -> void:
	Game.dev.entrar_arena_de_pruebas()
	var t0 := await _hasta(func(): return Net._mi_lugar == "piso:%d" % Game.reloj_pisos.PISO_ARENA, 40.0)
	if not _ok_y(Net._mi_lugar == "piso:%d" % Game.reloj_pisos.PISO_ARENA, "estoy en la arena (%.1f s)" % t0):
		return
	await _esperar(3.0)
	var yo: Node2D = get_tree().get_first_node_in_group("player") as Node2D
	Net.pisos.pedir_spawn_arena(ESCARABAJO, yo.global_position + Vector2(0, 140), {})
	await _hasta(func(): return Net.enemigos._enem_nodos.size() + Net.enemigos._enemigos.size() >= 1, 15.0)
	await pelear_con(await esperar_corro(1))
	await _hasta(func(): return pantalla() != null, 10.0)
	var p: Node = pantalla()
	if not _ok_y(p != null, "la pelea se abre en el mapa"):
		return
	_ok(Net.peleas.espejando(), "la lleva la SALA y yo la veo en espejo")
	_ok(await _ordenar("preparar") == "ok", "la sala les sube la vida (que no acabe sola)")
	await _esperar(1.0)
	var bicho: Combatant = null
	for e in p._enemies:
		bicho = e
	var cuerpo: Node2D = p.turno_mapa.cuerpo_de(bicho) if bicho != null else null
	if not _ok_y(cuerpo != null, "veo al escarabajo"):
		return
	var r := await _ordenar("escarabajo_cargar" if OS.get_cmdline_user_args().has("cargada") else "escarabajo_rodar")
	if not _ok_y(r.begins_with("ok:"), "la sala: el escarabajo rueda (%s)" % r):
		return
	# Desde donde lo puso la sala (le llega por red): espero a que se quede quieto ahi antes de medir.
	await _esperar(0.05)
	var desde: Vector2 = cuerpo.global_position
	var t := 0.0
	var t_rastro := -1.0
	var t_mueve := -1.0
	var ult: Vector2 = desde
	var traza: Array = []
	var t_pase := 0.0
	while t < 30.0 and (t_rastro < 0.0 or t < t_rastro + 1.5):
		await get_tree().process_frame
		t += get_process_delta_time()
		# CARGADA: la pelea tiene que seguir para que le llegue su turno y suelte (yo paso los mios).
		if t_rastro < 0.0 and t - t_pase > 0.5:
			t_pase = t
			pasar_turno()
		if t_rastro < 0.0 and _rastro_visible():
			t_rastro = t
		var ahora: Vector2 = cuerpo.global_position
		# Se mueve de verdad hacia abajo (hacia mi), no el saltito de colocarse arriba.
		if t_rastro >= 0.0 and t_mueve < 0.0 and ahora.distance_to(ult) > 1.0 and ahora.distance_to(desde) > 4.0:
			t_mueve = t
		ult = ahora
		# CON VENTANA (-- fotos): una captura alrededor del bicho en cada muestra, para verlo (material/rodante/).
		if OS.get_cmdline_user_args().has("fotos") and (t_rastro >= 0.0 or ahora.distance_to(desde) > 4.0) 				and t < (t_rastro if t_rastro >= 0.0 else t) + 1.0 and (traza.is_empty() or t - float(traza.back()[0]) >= 0.05):
			var img: Image = get_viewport().get_texture().get_image()
			var en_pant: Vector2 = cuerpo.get_global_transform_with_canvas().origin
			var caja := Rect2i(Vector2i(en_pant) - Vector2i(160, 200), Vector2i(320, 400)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://material/rodante"))
			img.save_png(ProjectSettings.globalize_path("res://material/rodante/f%02d.png" % traza.size()))
		if (t_rastro >= 0.0 or ahora.distance_to(desde) > 4.0) and (traza.is_empty() or t - float(traza.back()[0]) >= 0.05):
			traza.append([t, ahora.distance_to(desde), _rastro_hecho()])
	print("[rodante] traza ", ", ".join(traza.map(func(x): return "%.2f:%dpx/R%d%%" % [x[0], int(x[1]), int(float(x[2]) * 100.0)])))
	print("[rodante] rastro a %.2f s, la bola arranca a %.2f s" % [t_rastro, t_mueve])
	_ok(t_rastro >= 0.0, "en mi pantalla sale el rastro de la rodante (%.2f s)" % t_rastro)
	_ok(t_mueve >= 0.0, "la bola rueda (arranca a %.2f s)" % t_mueve)
	# EL RASTRO VA DETRAS (08/12): en ninguna muestra lleva dibujado mas de lo que ha recorrido la bola (con HOLGURA).
	var total: float = float(traza.back()[1]) if not traza.is_empty() else 0.0
	var peor := -1.0
	for x in traza:
		if float(x[2]) >= 0.0 and total > 1.0:
			peor = maxf(peor, float(x[2]) - float(x[1]) / total)
	_ok(total > 20.0 and peor <= HOLGURA, "el rastro nunca adelanta a la bola (lo mas que se adelanta: %d %%; tope %d %%)" % [
		int(peor * 100.0), int(HOLGURA * 100.0)])
