# HERRAMIENTA (CON VENTANA, 13/12): FAUCES DEL VACIO EN UNA PELEA DE VERDAD, para el video del jefe: recitado frase a frase, la bestia,
# los engendros con el Hambre y las grietas que se quedan. Lo que sale en pantalla es lo que se lee del paquete de golpes (como lo
# lee el jugador), no lo que pinta quien resuelve.
#   python tools/fuera_de_pantalla.py 200 x.log --path . --resolution 1280x720 --write-movie x.avi --fixed-fps 60 res://tools/video_fauces.tscn
extends "res://tools/arbol_magia_comun.gd"

const FAUCES := "res://resources/spells/eclipse.tres"
var punto: Vector2
var _cam: Camera2D
var _rot: Label


func _seg(s: float) -> void:
	for _i in int(s * 60.0):
		await get_tree().process_frame


func _recita_y_lanza(sp: SpellData, texto: String, cae: int = 0) -> void:
	for e in enes:
		(e as Combatant).statuses.clear()
		(e as Combatant).herida = 0.0
		(e as Combatant).max_hp = 6000.0
		(e as Combatant).current_hp = 6000.0
	if cae > 0:
		(enes[0] as Combatant).current_hp = 30.0
	for e in enes:
		combat._fx.barras_fx.olvidar_barras(combat._bloque_de(e))
		(e as Combatant).vis_herida = -1.0
	combat._update_hp()
	for i in range(0, sp.longitud() + 1):
		combat._casteos[quien] = {"spell": sp, "idx": i, "punto": punto}
		_rot.text = "%s\n%s" % [texto, "«%s»" % sp.frases[i - 1] if i > 0 else ""]
		await _seg(1.0)
	_rot.text = texto
	var ir = combat.espejo.impactos_red
	combat._fx.cancelar()
	ir._impactos_red = PackedInt32Array()
	ir._ult_tanda_red = -1
	combat._player = quien
	combat.magia._resolver_hechizo(sp, enes[0])
	t.circulos_magicos.circulo_acaba(quien, true)
	combat._casteos.erase(quien)
	var pak: PackedInt32Array = ir._impactos_red.duplicate()
	ir._impactos_red = PackedInt32Array()
	combat._fx.cancelar()
	combat._espejo = true
	ir._aplicar_impactos_ya(pak)
	combat._espejo = false
	combat._update_hp()
	await _seg(8.0)


func _correr() -> void:
	if not await _abrir("video_fauces", 5):
		_fin()
		return
	Net.activo = true
	var desde: Vector2 = centro + Vector2(-190, 40)
	punto = desde + Vector2(230, -20)
	_colocar(quien, desde)
	for k in 5:
		_colocar(enes[k], punto + [Vector2(0, -6), Vector2(70, 10), Vector2(-60, 30), Vector2(25, 60), Vector2(-20, -60)][k])
	_cam = Camera2D.new()
	_cam.zoom = Vector2(1.4, 1.4)
	t._arena().add_child(_cam)
	_cam.global_position = punto + Vector2(140, -40)
	_cam.make_current()
	# la sala tiene cada piso en SU mundo (un SubViewport que no se pinta): se enseña en la ventana
	var vista: SubViewport = t._arena().get_viewport() as SubViewport
	if vista != null:
		vista.size = Vector2i(1280, 720)
		vista.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vista.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
		var foto := TextureRect.new()
		foto.texture = vista.get_texture()
		foto.size = Vector2(1280, 720)
		var fondo := CanvasLayer.new()
		fondo.layer = 190
		add_child(fondo)
		fondo.add_child(foto)
	# fuera los paneles de desarrollo y los circulos de alcance: solo la pelea
	for cl in get_tree().root.find_children("*", "CanvasLayer", true, false) + (vista.find_children("*", "CanvasLayer", true, false) if vista != null else []):
		if cl.find_children("*", "Label", true, false).any(func(l): return String(l.text).contains("(dev)") or String(l.text).contains("Inventario")):
			cl.visible = cl == sala.pe.capa
	sala.pe.capa.visible = true   # (la sala esconde la interfaz de la pelea: aqui hacen falta los numeros)
	var capa := CanvasLayer.new()
	capa.layer = 200
	add_child(capa)
	_rot = Label.new()
	_rot.position = Vector2(90, 620)
	_rot.add_theme_font_size_override("font_size", 24)
	_rot.add_theme_color_override("font_outline_color", Color.BLACK)
	_rot.add_theme_constant_override("outline_size", 6)
	capa.add_child(_rot)
	await _seg(1.0)
	await _recita_y_lanza(load(FAUCES), "Fauces del Vacío, sin mejoras")
	await _recita_y_lanza(Mejoras.montar(load(FAUCES), ["engendros", "hambre", "las_grietas_no_se_cierran"]), "Engendros + Hambre + Las grietas no se cierran", 1)
	_rot.text = "Empieza su turno dentro: salta un gusano"
	var ir = combat.espejo.impactos_red
	ir._impactos_red = PackedInt32Array()
	combat.magia.nodos_magia.poco.suelo.turno_enemigo(enes[1])
	var pak: PackedInt32Array = ir._impactos_red.duplicate()
	ir._impactos_red = PackedInt32Array()
	combat._fx.cancelar()
	combat._espejo = true
	ir._aplicar_impactos_ya(pak)
	combat._espejo = false
	await _seg(2.5)
	_rot.text = "Al acabar los 2 turnos, se cierran"
	for k in t._charcos.keys():
		t._charcos.erase(k)
		t.charcos_vista._secar_charco_vis(k)
	await _seg(2.0)
	get_tree().quit()
