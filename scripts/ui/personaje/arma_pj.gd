# ============================================================
# EL ARMA: su seccion, cambiar de arma, catalogo, vitrina y equipar
# (tema de character_menu.gd; llega a la capa por _menu)
# ============================================================
extends RefCounted
const _Suena := preload("res://scripts/ui/inventario/sonidos_inv.gd")

const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")
const RetratoPieza = preload("res://scripts/ui/retrato_pieza.gd")
const Mod = preload("res://scripts/ui/character_menu.gd")

var _menu   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_menu = capa


# Lo que baja la ficha de Cambiar para no meterse bajo la ✕: lo que mide la cabecera de la izquierda
# ("Cambiar armadura" + el nombre), asi el titulo queda a la altura de las pestañas.
const ALTO_CAB_CAMBIO := 46.0


# ============================================================
#  2 · ARMA   (las dos manos)
# ============================================================

func _sec_arma() -> void:
	if _menu._cambiando:
		_cambiar_arma()
		return
	var pj: PersonajeData = _menu._pj()
	_menu._sel = clampi(_menu._sel, 0, 1)

	# CENTRO: una celda por mano. Un hueco vacio se pinta igual (celda gris con su rotulo): es lo que
	# dice que ahi CABE algo, que es justo lo que hay que ver para ir a ponerlo.
	var piezas: Array = [
		_menu.stats_pj._celda_equipo(pj.equipped_main, "Principal", _menu.stats_pj._main_nombre(pj.equipped_main)),
		_menu.stats_pj._celda_equipo(pj.equipped_off, "Secundaria", _menu.stats_pj._off_nombre(pj.equipped_off)),
	]
	MenuScaffold._TRejillas.rejilla_objetos(_menu._lista, piezas, _menu._sel, _menu._pick, _menu._columnas(), Mod.LADO_CELDA)

	# LA VELOCIDAD DEL CONJUNTO, que no es la de ninguna de las dos armas por separado: lleva dentro
	# el bonus de ir a dual, lo que aporta la secundaria por su tamaño y las mejoras de Rapidez de las
	# dos manos (la de la izquierda, a mitad). Sin esta linea el jugador ve dos fichas con dos numeros
	# y ninguno es el que manda.
	var lm: Dictionary = Game.ficha.loadout_mods(pj)
	MenuScaffold._TPiezasMenu.fila(_menu._lista, "Velocidad del conjunto", "×%.2f" % float(lm["velocidad_mult"]))
	if pj.equipped_off is WeaponData:
		MenuScaffold._TPiezasMenu.nota(_menu._lista, "Lleva dos armas: se alternan golpe a golpe, cada una con su daño "
			+ "y su crítico. La mejora de Rapidez de la secundaria cuenta la mitad que la de la "
			+ "principal.")
	# Los SETS DE RUNAS de las armas que llevas (2/2 en verde si esta activo).
	_menu._lista.add_child(HSeparator.new())
	MenuScaffold._TRunasSets.resumen_sets(_menu._lista, pj, RunaSetData.Tipo.ARMA)

	# DERECHA: la ficha de la mano elegida.
	var es_main: bool = (_menu._sel == 0)
	var item: Resource = pj.equipped_main if es_main else pj.equipped_off
	if item == null:
		_menu.stats_pj._title("Principal" if es_main else "Secundaria")
		_menu.stats_pj._note("Sin arma: pelea a puños (poco daño, pero rápido y sin peso)." if es_main
			else "Sin mano secundaria. Ahí caben otra arma, un escudo o una varita.")
	else:
		MenuScaffold.titulo_item(_menu._content, Game.escaparate.item_display_name(item),
			Game.escaparate.color_rareza_de(item), Game.escaparate.intensidad_rareza_de(item), 17)
		MenuScaffold._TPastillasModal.banner_item(_menu._content, item, Game.escaparate.item_plus(item),
			"Principal" if es_main else "Secundaria")
		_menu.stats_pj._resumen_pieza(_menu._content, item)   # lo importante + runas; lo demas en ⌕ Información

	# El boton de cambiar. Con el arma principal a dos manos NO hay secundaria que cambiar: se dice y
	# se apaga, en vez de dejar entrar a una rejilla donde nada se puede equipar.
	var dos_manos: bool = Game.numeros_jugador.arma_main(pj).dos_manos and pj.equipped_main != null
	var pueblo: bool = _menu.armadura_desarrollo._se_puede_tocar()
	if not es_main and dos_manos:
		_menu.stats_pj._note("El arma principal es a dos manos: no admite secundaria.")
		return
	_menu.armadura_desarrollo._nota_no_se_toca("El equipo solo se puede cambiar en el pueblo; aquí solo se consulta.")
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	MenuScaffold.pie(_menu._content).add_child(fila)
	var b: Button = MenuScaffold._TPastillasModal.pastilla(fila, "Cambiar", _abrir_cambio, true, pueblo)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _abrir_cambio() -> void:
	_menu._cambiando = true
	_menu._cand = _indice_equipado()
	_menu._rebuild()


func _cancelar_cambio() -> void:
	_menu._cambiando = false
	_menu._rebuild()


func _pick_cand(i: int) -> void:
	_menu._cand = i
	# Solo cambia la ficha: la rejilla del baul no se rehace (ver MenuScaffold._TRejillas.marcar_en_rejilla). Si se
	# rehiciera, el scroll saltaria arriba del todo al elegir algo de muy abajo.
	_menu._solo_seleccion = true
	_menu._rebuild()
	_menu._solo_seleccion = false


# El catalogo del que se elige AHORA: el del arma de la mano elegida, o el del slot de armadura. Es
# UNA sola funcion para las dos secciones a proposito -- la mecanica (rejilla del baul, ficha,
# equipar o desequipar) es identica, y tenerla dos veces es tenerla desincronizada.
func _catalogo() -> Array:
	if _menu._sec == Mod.SEC_ARMADURA:
		return Game.escaparate.owned_armor_de_slot(Mod._TArmaduraDesarrollo.ARMOR_SLOTS[clampi(_menu._sel, 0, 4)])
	if _menu._sel == 0:
		# Armas validas como PRINCIPAL: solo las WeaponData del baul.
		var r: Array = []
		for it in Game.owned_weapons:
			if it is WeaponData:
				r.append(it)
		return r
	# Manos SECUNDARIAS: todo el baul (la validez la filtra _secundaria_valida).
	var todo: Array = []
	for it in Game.owned_weapons:
		todo.append(it)
	return todo


# Lo que llevas puesto AHORA en la mano / el slot elegido.
func _equipado() -> Resource:
	var pj: PersonajeData = _menu._pj()
	if _menu._sec == Mod.SEC_ARMADURA:
		return pj.get("equipped_" + Mod._TArmaduraDesarrollo.ARMOR_SLOTS[clampi(_menu._sel, 0, 4)]) as Resource
	return (pj.equipped_main if _menu._sel == 0 else pj.equipped_off) as Resource


# Deja el candidato en lo que ya llevas puesto (o en lo primero del baul si no llevas nada), para que
# la rejilla abra siempre con stats a la vista.
func _indice_equipado() -> int:
	var puesto: Resource = _equipado()
	var cat: Array = _catalogo()
	for i in cat.size():
		if cat[i] == puesto:
			return i
	return 0


# True si el candidato marcado ahora mismo es justo lo que ya llevas. Entonces el boton no equipa:
# DESEQUIPA. Asi quedarse a puños (o sin pieza) no necesita una entrada falsa de "nada" en la
# rejilla: es el mismo boton, que se da la vuelta.
func _cand_equipado() -> bool:
	var cat: Array = _catalogo()
	if _menu._cand < 0 or _menu._cand >= cat.size():
		return false
	return cat[_menu._cand] == _equipado()


# LA PANTALLA DE CAMBIAR, comun a armas y armadura: la rejilla del baul a la izquierda y la ficha del
# candidato con Equipar/Cancelar a la derecha. Es la forma de la captura "Cambiar cono de luz".
func _cambiar_arma() -> void:
	var pj: PersonajeData = _menu._pj()
	var es_armadura: bool = (_menu._sec == Mod.SEC_ARMADURA)
	var cat: Array = _catalogo()
	var rotulo: String = ""
	if es_armadura:
		rotulo = Mod._TArmaduraDesarrollo.ARMOR_SLOT_LABELS[Mod._TArmaduraDesarrollo.ARMOR_SLOTS[clampi(_menu._sel, 0, 4)]]
	else:
		rotulo = "Arma principal" if _menu._sel == 0 else "Mano secundaria"
	_menu._cab_cambio_que.text = "Cambiar armadura" if es_armadura else "Cambiar arma"
	_menu._cab_cambio_quien.text = pj.nombre.to_upper()

	# LAS PESTAÑAS DE HUECO, encima de la rejilla: saltar de casco a guantes (o de la principal a la
	# secundaria) sin salir a la seccion y volver a entrar. Cada una con el dibujo de lo que va ahi.
	var nombres: Array = []
	var iconos: Array = []
	if es_armadura:
		for s in Mod._TArmaduraDesarrollo.ARMOR_SLOTS:
			nombres.append(Mod._TArmaduraDesarrollo.ARMOR_SLOT_LABELS[s])
		iconos = ["casco", "coraza", "mano", "pantalon", "botas"]
	else:
		nombres = ["Arma principal", "Mano secundaria"]
		iconos = [MenuScaffold._TFilasArmas.icono_de_arma(pj.equipped_main),
			MenuScaffold._TFilasArmas.icono_de_arma(pj.equipped_off) if pj.equipped_off != null else "escudo_med"]
	MenuScaffold._TPiezasMenu.subpestanas(_menu._barra_sub, nombres, iconos, _menu._sel, _on_hueco)

	if cat.is_empty():
		_menu.stats_pj._note_en(_menu._lista, "No tienes nada de esto en el baúl.")
		var f0 := HBoxContainer.new()
		f0.alignment = BoxContainer.ALIGNMENT_CENTER
		_menu._content.add_child(f0)
		MenuScaffold._TPastillasModal.pastilla(f0, "Volver", _cancelar_cambio, false)
		return
	_menu._cand = clampi(_menu._cand, 0, cat.size() - 1)

	# La rejilla. El candado de la esquina dice "esto se lo estas quitando a alguien" sin tener que
	# leer el nombre entero (ver _quien_lleva): desnudar a un companero por un clic de mas es el error
	# que hay que evitar, y al volver a la mazmorra ya no hay forma de deshacerlo.
	var piezas: Array = []
	for i in cat.size():
		var it: Resource = cat[i]
		var otro: PersonajeData = Game.mejora.quien_lleva(it)
		var activo: bool = true
		# Las secundarias incompatibles con la principal se dejan VER pero no elegir.
		if not es_armadura and _menu._sel == 1 and not Game.ficha._secundaria_valida(pj.equipped_main, it):
			activo = false
		# Lo que se ha llevado alguien de encargo tampoco: no esta en casa para quitarselo.
		if otro != null and otro != pj and Game.encargos_grupo.esta_de_encargo(otro):
			activo = false
		# Sin "pie": el +N que iba ahi lo pinta la celda en su esquina, con el color de su nivel.
		piezas.append({
			"item": it, "pie": "",
			"tooltip": _menu.armadura_desarrollo._etiqueta_con_dueno(it, Game.escaparate.item_display_name(it)),
			"marca": "" if otro == null else otro.nombre, "activo": activo,
		})
	var marcada: bool = _menu._solo_seleccion and MenuScaffold._TRejillas.marcar_en_rejilla(_menu._lista, _menu._cand)
	if not marcada:
		MenuScaffold.vaciar(_menu._lista)   # no habia rejilla que marcar: se pinta entera (con su nota)
		MenuScaffold._TRejillas.rejilla_objetos(_menu._lista, piezas, _menu._cand, _pick_cand, _menu._columnas(), Mod.LADO_CELDA)

	# Con la principal a dos manos no cabe nada en la otra mano: la rejilla sale entera apagada (lo
	# decide _secundaria_valida) y esto dice por que, en vez de dejar adivinarlo. Si solo se ha marcado
	# otra celda, la nota ya esta puesta.
	if not marcada and not es_armadura and _menu._sel == 1 and pj.equipped_main != null and Game.numeros_jugador.arma_main(pj).dos_manos:
		_menu.stats_pj._note_en(_menu._lista, "El arma principal es a dos manos: no admite secundaria.")

	# La ficha del candidato. EMPIEZA A LA ALTURA DE LAS PESTAÑAS y no arriba del todo: sin la fila de
	# retratos, que era la que la empujaba hacia abajo, el titulo subia hasta la esquina y se metia
	# debajo de la ✕.
	var hueco := Control.new()
	hueco.custom_minimum_size = Vector2(0, ALTO_CAB_CAMBIO)
	_menu._content.add_child(hueco)
	var item: Resource = cat[_menu._cand]
	_menu._vitrina_item = item
	_poner_retrato(item)
	_menu._vitrina.queue_redraw()
	MenuScaffold.titulo_item(_menu._content, Game.escaparate.item_display_name(item),
		Game.escaparate.color_rareza_de(item), Game.escaparate.intensidad_rareza_de(item), 17)
	MenuScaffold._TPastillasModal.banner_item(_menu._content, item, Game.escaparate.item_plus(item), rotulo)
	_menu.armadura_desarrollo._aviso_dueno(item)
	_menu.stats_pj._resumen_pieza(_menu._content, item)   # como la puesta: lo importante + runas; lo demas en ⌕ Información

	# Los avisos de "esto ya lo llevas" / "esto no encaja", que es lo que explica el boton de abajo.
	if item == _equipado():
		if es_armadura:
			_menu.stats_pj._note("Ya la lleva puesta: al quitarla, irá ligero (más velocidad y ninguna defensa).")
		elif _menu._sel == 0:
			_menu.stats_pj._note("Ya la lleva puesta: al quitarla, peleará a puños.")
		else:
			_menu.stats_pj._note("Ya la lleva puesta: al quitarla, se quedará con la mano libre.")
	elif not es_armadura and _menu._sel == 1:
		if item == pj.equipped_main:
			_menu.stats_pj._note_en(MenuScaffold.pie(_menu._content), "Ya la lleva en la mano principal: para llevar dos hace falta otra igual.")
		elif not Game.ficha._secundaria_valida(pj.equipped_main, item):
			_menu.stats_pj._note_en(MenuScaffold.pie(_menu._content), "No es compatible con el arma principal que lleva.")

	var pueblo: bool = _menu.armadura_desarrollo._se_puede_tocar()
	_menu.armadura_desarrollo._nota_no_se_toca("El equipo solo se puede cambiar en el pueblo; aquí solo se consulta.")
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	MenuScaffold.pie(_menu._content).add_child(fila)
	var puede: bool = pueblo and not Game.ficha.equipo_bloqueado_por_encargo(item, pj) and (es_armadura
		or _menu._sel == 0 or Game.ficha._secundaria_valida(pj.equipped_main, item) or item == _equipado())
	var eq: Button = MenuScaffold._TPastillasModal.pastilla(fila,
		"Desequipar" if _cand_equipado() else "Equipar", _equipar, true, puede)
	eq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Si lo lleva otro, primero se pregunta y eso si es un boton normal.
	if _cand_equipado() or _menu.armadura_desarrollo._quien_lleva(item) == null:
		_Suena.callar(eq)
	# "Volver" y no "Cancelar": equipar ya no saca de aqui, asi que lo puesto se queda puesto y este
	# boton no deshace nada, solo sale.
	var ca: Button = MenuScaffold._TPastillasModal.pastilla(fila, "Volver", _cancelar_cambio, false)
	ca.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# Salta a otro hueco SIN salir de Cambiar: la pestaña de guantes abre el catalogo de guantes, con el
# candidato en lo que ya llevas puesto ahi.
func _on_hueco(i: int) -> void:
	if i == _menu._sel:
		return
	_menu._sel = i
	_menu._cand = _indice_equipado()
	_menu._rebuild()


# El retrato de la pieza para la vitrina, con el color de SU tier y SU +N. Se calcula aqui, al
# elegirla, y no en el dibujo: el dibujo corre en cada resize y el retrato no cambia por eso.
func _poner_retrato(item: Resource) -> void:
	RetratoPieza.poner(_menu._vitrina_pieza, item, RetratoPieza.ESC)


# LA VITRINA: el candidato en grande sobre un halo del color de su peldaño, con su +N debajo. La
# pieza sale con su dibujo del muñeco (ver retrato_pieza.gd); lo que no lo tiene, con su icono.
func _pintar_vitrina() -> void:
	var item: Resource = _menu._vitrina_item
	var w: float = _menu._vitrina.size.x
	var h: float = _menu._vitrina.size.y
	if item == null or w <= 1.0 or h <= 1.0:
		return
	var col: Color = IconoItem.color_escala(item)
	# EL ARO, TAN GRANDE COMO QUEPA: casi todo el ancho del hueco, con el tope del alto para que
	# quede sitio al +N de debajo. Es la pieza protagonista de esta pantalla.
	var radio: float = minf(w * 0.47, (h - 70.0) * 0.5)
	# CENTRADO EN VERTICAL, aro y +N juntos como un bloque: pegado arriba dejaba media columna vacia
	# debajo. Los 44 son lo que ocupa la pastilla del +N con su aire.
	var centro := Vector2(w * 0.5, maxf((h - 44.0) * 0.5, radio + 16.0))
	# El HALO: circulos concentricos cada vez mas tenues, como la sombra del muñeco de la ficha.
	# (06/11) EN PIXEL, UN RECUADRO y no un aro (lo pidio el jefe, dibujandolo sobre la captura): el marco de hierro con
	# remaches de los paneles, con el hierro teñido del color del peldaño, y dentro el halo y el foco en cuadrados de
	# pixel concentricos (de fuera, tenue, hacia dentro, claro).
	if HudEstilo.es_pixel():
		var caja = HudEstilo.CajaPixel.new()
		caja.hierro = col.darkened(0.35)
		caja.brillo = col.lightened(0.25)
		caja.sombra = col.darkened(0.65)
		caja.fondo = col.darkened(0.82)
		var lado_c: float = floorf(radio * 2.0 / 4.0) * 4.0
		var r_caja := Rect2((centro - Vector2(lado_c, lado_c) * 0.5).floor(), Vector2(lado_c, lado_c))
		_menu._vitrina.draw_style_box(caja, r_caja)
		var dentro: Rect2 = r_caja.grow(-12.0)
		for i in 6:   # el halo, a escalones de 4 px
			var r_h: Rect2 = dentro.grow(-floorf(dentro.size.x * 0.05 * float(i) / 4.0) * 4.0)
			_menu._vitrina.draw_rect(r_h, Color(col, 0.05 + float(i) * 0.02))
		for i in 5:   # el foco, claro detras de la pieza
			var r_f: Rect2 = dentro.grow(-floorf(dentro.size.x * (0.14 + 0.07 * float(i)) / 4.0) * 4.0)
			_menu._vitrina.draw_rect(r_f, Color(col.lightened(0.45), 0.06))
	else:
		for i in 5:
			var t: float = float(i) / 5.0
			_menu._vitrina.draw_circle(centro, radio * (1.0 - t * 0.16), Color(col, 0.05 + t * 0.05))
		# Y LUZ EN EL CENTRO, detras de la pieza: el cuero y el hierro negro son muy oscuros y sobre el
		# fondo apagado del aro se quedaban en una silueta negra. Con un foco claro detras se leen.
		for i in 6:
			var t: float = float(i) / 6.0
			_menu._vitrina.draw_circle(centro, radio * (0.80 - t * 0.55), Color(col.lightened(0.45), 0.06))
		# El aro, del color del peldaño: la misma "esto es lo bueno que es" que el fondo de la celda.
		_menu._vitrina.draw_arc(centro, radio, 0.0, TAU, 96, Color(col.lightened(0.2), 0.75), 2.5, true)
	# LA PIEZA: su retrato de verdad si tiene dibujo (ver retrato_pieza.gd); si no, el icono de siempre.
	if _menu._vitrina_pieza.visible:
		RetratoPieza.encajar(_menu._vitrina_pieza, centro, radio * 1.25)
	else:
		IconoItem.pintar(_menu._vitrina, centro, radio * 1.05, item, true)
	# EL +N, en una pastilla bajo el aro. Solo si lo hay: "+0" no dice nada.
	var n: int = Game.mejora.mejoras_actuales(item)
	if n <= 0:
		return
	var fuente: Font = _menu._vitrina.get_theme_font(&"font")
	var txt: String = "+%d" % n
	var tam: int = 18
	var an: float = fuente.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var caja := Rect2(Vector2(centro.x - an * 0.5 - 14.0, centro.y + radio + 12.0),
		Vector2(an + 28.0, float(tam) + 10.0))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.04, 0.06, 0.9)
	sb.border_color = IconoItem.color_mejora(n)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(int(caja.size.y * 0.5))
	_menu._vitrina.draw_style_box(HudEstilo.marco_px(sb.bg_color, false, sb.border_color) if HudEstilo.es_pixel() else sb, caja)
	_menu._vitrina.draw_string(fuente, Vector2(caja.position.x + 14.0, caja.position.y + float(tam) + 1.0),
		txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(0.97, 0.98, 1.0))


# Equipar el candidato... o DESEQUIPAR, si es justo lo que ya llevas puesto.
func _equipar() -> void:
	var cat: Array = _catalogo()
	if _menu._cand < 0 or _menu._cand >= cat.size():
		return
	var elegido: Resource = null if _cand_equipado() else cat[_menu._cand]
	if not _menu.armadura_desarrollo._se_puede_tocar() or Game.ficha.equipo_bloqueado_por_encargo(elegido, _menu._pj()):
		return
	var es_armadura: bool = (_menu._sec == Mod.SEC_ARMADURA)
	var slot: String = Mod._TArmaduraDesarrollo.ARMOR_SLOTS[clampi(_menu._sel, 0, 4)]
	var es_main: bool = (_menu._sel == 0)
	# Si lo lleva otro, se pregunta antes: el modal llama a esto solo si dices que si.
	var viejo: Resource = _equipado()
	_menu.armadura_desarrollo._confirmar_robo(elegido, func():
		if es_armadura:
			await Net.ficha.hacer("ficha.equipar_armadura", [slot, elegido, _menu._pj()])   # (04/12) lo hace la sala
		elif es_main:
			await Net.ficha.hacer("ficha.equipar_arma", [elegido, _menu._pj()])
		else:
			await Net.ficha.hacer("ficha.equipar_secundaria", [elegido, _menu._pj()])
		_Suena.equipo(elegido, viejo)
		if not is_instance_valid(_menu) or not _menu.is_inside_tree():
			return
		# SE QUEDA EN CAMBIAR: aqui se equipa pieza a pieza (casco, luego guantes...) y echarte a la
		# seccion tras cada una obligaba a volver a entrar. El candidato va a lo que te acabas de poner;
		# si has desequipado, se queda donde estaba.
		if elegido != null:
			_menu._cand = _indice_equipado()
		_menu._rebuild()
		_menu._refrescar_mundo())
