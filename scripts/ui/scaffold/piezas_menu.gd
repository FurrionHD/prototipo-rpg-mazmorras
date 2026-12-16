# ============================================================
# PIEZAS: filas, notas, huecos, separadores, la equis, botones, pestañas y subpestañas
# (tema de menu_scaffold.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/ui/menu_scaffold.gd")


# EL VALOR DE UNA FILA, en castellano (06/11, pase de textos; docs/guia_textos.md): coma decimal y sin los ceros que
# sobran ("×1.50" -> "×1,5", "3.00" -> "3"), espacio antes del % ("+5%" -> "+5 %") y "por turno" en vez de "/turno".
# Va AQUI, en la puerta por la que pasan todas las filas, y no en los cien sitios que montan el numero con "%.2f": asi
# no se escapa ninguno, ni los que se añadan mañana.
static func valor_es(s: String) -> String:
	if _re_dec == null:
		_re_dec = RegEx.new()
		_re_dec.compile("(\\d+)\\.(\\d+)")
		_re_pct = RegEx.new()
		_re_pct.compile("(\\d)%")
	var out: String = ""
	var pos: int = 0
	for m in _re_dec.search_all(s):
		# Una IP o una version ("192.168.1.10", "0.15.6") no es un decimal: si el numero va pegado a otro punto, se deja.
		var antes_punto: bool = m.get_start() > 0 and s[m.get_start() - 1] == "."
		var despues_punto: bool = m.get_end() < s.length() and s[m.get_end()] == "."
		if antes_punto or despues_punto:
			continue
		out += s.substr(pos, m.get_start() - pos)
		var dec: String = m.get_string(2).rstrip("0")
		out += m.get_string(1) + ("," + dec if dec != "" else "")
		pos = m.get_end()
	out += s.substr(pos)
	out = _re_pct.sub(out, "$1 %", true)
	return out.replace("/turno", " por turno").replace(" /turno", " por turno")

static var _re_dec: RegEx = null
static var _re_pct: RegEx = null


static func fila(vb: VBoxContainer, etiqueta: String, valor: String, ancho: int = 200,
		color_valor: Variant = null) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var k := Label.new()
	k.text = etiqueta
	k.custom_minimum_size = Vector2(ancho, 0)
	k.add_theme_color_override("font_color", Color(0.7, 0.8, 0.95))
	row.add_child(k)
	var v := Label.new()
	v.text = valor_es(valor)
	if color_valor is Color:
		v.add_theme_color_override("font_color", color_valor)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(v)
	vb.add_child(row)


# Texto en gris pequeño. SIN ancho minimo: en el panel de detalle (estrecho) un minimo empuja
# la columna entera fuera de la pantalla.
static func nota(vb: VBoxContainer, txt: String) -> void:
	var l := Label.new()
	l.text = txt
	l.add_theme_color_override("font_color", Mod.GRIS)
	l.add_theme_font_size_override("font_size", 11)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(l)


# LA ✕ DE CERRAR en la esquina de arriba a la derecha, anclada al Control raiz de la pantalla (no al
# layout) para que flote sobre todo.
#
# Va suelta de construir() porque hay pantallas que se montan su PROPIO armazon —el menu de personaje
# es la grande— y la ✕ tiene que ser exactamente la misma, en el mismo sitio y del mismo tamaño. Si
# cada una se la pinta por su cuenta, acaban bailando unos pixeles entre pantalla y pantalla.
#
# El margen respeta Tactil.borde (la zona segura del movil: muescas y esquinas redondeadas).
# El ancho que hay que dejarle LIBRE a la ✕ en la esquina de arriba a la derecha, contando su
# margen. Quien pinte una fila que se estire a todo lo ancho (las pestañas del grupo, un titulo
# largo) tiene que pararse aqui o se le mete por debajo.
#
# Sale de la MISMA cuenta que usa equis_cerrar, y ese es el motivo de que exista: al reservar el
# hueco a mano se olvido Tactil.borde, asi que en un aparato tactil (donde la ✕ se aparta 18 px mas
# del canto) la ✕ se comia el ultimo boton de la fila. Con dos cuentas separadas vuelve a pasar.
static func hueco_equis() -> float:
	return 16.0 + Tactil.borde.x + Mod.LADO_ICONO + 8.0


# SEPARADOR que se corta solo si le toca pasar por debajo de la ✕, y que llega hasta el borde si no.
# Una linea cruzando por detras del boton se ve fatal y es lo unico que se cuela en esa esquina: el
# resto de filas o son cortas o ya se apartan.
#
# No se puede decidir al construirlo: la altura a la que cae una fila depende de cuantas haya encima
# (con UN personaje no hay selector, y entonces la primera linea sube justo a la ✕). Asi que se mide
# el sitio DESPUES de que el contenedor lo coloque, y se recorta o no segun donde haya quedado.
static func separador(padre: Node) -> MarginContainer:
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_child(HSeparator.new())
	padre.add_child(m)
	var ajustar := func() -> void:
		var arriba: float = 16.0 + Tactil.borde.y
		var en_la_banda: bool = m.global_position.y < arriba + Mod.LADO_ICONO \
			and m.global_position.y + m.size.y > arriba
		m.add_theme_constant_override("margin_right", int(hueco_equis()) - 16 if en_la_banda else 0)
	m.resized.connect(ajustar)
	ajustar.call()
	return m


static func equis_cerrar(root: Control, al_cerrar: Callable, pista: String = "") -> Control:
	var margen_x: float = 16.0 + Tactil.borde.x
	var margen_y: float = 16.0 + Tactil.borde.y
	# SIN CAJA: el aspa a pelo. El cuadro con borde es para los botones del HUD, que flotan sobre el
	# mundo; aqui el fondo es el del menu, plano y oscuro, y el cuadro solo hacia que la esquina
	# pesara mas que nada de lo que hay en la pantalla.
	var equis: Control = BotonIcono.crear(Callable(Iconos, "equis"), al_cerrar, Mod.LADO_ICONO, false)
	equis.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	equis.offset_left = -(margen_x + Mod.LADO_ICONO)
	equis.offset_right = -margen_x
	equis.offset_top = margen_y
	equis.offset_bottom = margen_y + Mod.LADO_ICONO
	# La tecla que hace lo mismo, en el tooltip: al quitar el boton de texto se perdia el unico sitio
	# donde ponia que con Esc (o con C) tambien se sale.
	equis.tooltip_text = pista
	root.add_child(equis)
	return equis


# BOTON ESTANDAR de menu (Vender, Comprar, Fabricar...). Existe para que la medida sea UNA: cada
# menu tenia su propio helper con su propio alto y todos se quedaban por debajo de los 44 tactiles.
static func boton(parent: Node, texto: String, al_pulsar: Callable, activo: bool = true) -> Button:
	var b := Button.new()
	b.text = texto
	b.disabled = not activo
	b.custom_minimum_size = Vector2(0, Mod._TRejillas.ALTO_BOTON)
	if al_pulsar.is_valid():
		b.pressed.connect(al_pulsar)
	parent.add_child(b)
	return b


# Fila de botones-pestaña (los de arriba de la cabecera). `pulsado` recibe el indice.
static func pestanas(vb: BoxContainer, nombres: Array, activa: int, pulsado: Callable,
		ancho: int = 120) -> void:
	var fila_tabs := HBoxContainer.new()
	fila_tabs.add_theme_constant_override("separation", 6)
	for i in nombres.size():
		var b := Button.new()
		b.text = str(nombres[i])
		b.toggle_mode = true
		siempre_una(b)
		b.set_meta(&"sonido_menu", "pestana")
		b.button_pressed = (i == activa)
		# 44 y no 30: una pestaña de 30 px de alto no se acierta con un pulgar. Va tambien en
		# escritorio, que ahi no molesta y evita tener dos medidas del mismo menu.
		b.custom_minimum_size = Vector2(ancho, 44)
		b.pressed.connect(pulsado.bind(i))
		fila_tabs.add_child(b)
	vb.add_child(fila_tabs)


# ============================================================
#  PESTAÑAS EN ICONO
#  Sin caja: solo el dibujo y un SUBRAYADO en la activa. El boton del tema es un ladrillo de 44 px
#  con borde, y seis de esos en fila parecen seis botones de accion en vez de seis solapas de un
#  archivador. Lo que dice cual esta abierta es la linea de abajo, como en un navegador.
#
#  Nacio dentro del inventario y vive aqui desde que hubo un segundo menu con la misma forma (el de
#  personaje): dos copias de esto se separan a la primera que alguien afine el subrayado en una sola.
#
#  El NOMBRE no se pierde: va en el tooltip y, sobre todo, escrito arriba a la izquierda bajo el
#  titulo del menu. Una fila de iconos pelados sin ningun sitio donde leer que es cada uno seria un
#  acertijo.
# ============================================================

const TAB_APAGADA := Color(0.55, 0.59, 0.67)
const LADO_TAB := 34.0

# SIEMPRE HAY UNA ELEGIDA (16/12, el jefe): pulsar la que ya esta puesta no la quita. Un boton 'toggle' se desmarca solo al
# segundo clic; aqui se vuelve a marcar en el acto ('pressed' solo salta con el clic de verdad, no al cambiarlo por codigo).
static func siempre_una(b: Button) -> void:
	b.pressed.connect(func() -> void:
		if not b.button_pressed:
			b.button_pressed = true)


# El armazon comun de las dos clases de pestaña (la de arriba, con icono; la de dentro, con texto).
static func pestana_base(b: Button, alto: float) -> void:
	b.toggle_mode = true
	siempre_una(b)
	b.set_meta(&"sonido_menu", "pestana")
	b.custom_minimum_size = Vector2(0, alto)
	for estado in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(estado, StyleBoxEmpty.new())
	b.draw.connect(func() -> void:
		if not b.button_pressed:
			return
		var y: float = b.size.y - 2.0
		b.draw_rect(Rect2(Vector2(4, y), Vector2(b.size.x - 8.0, 2.0)), Mod.AMBAR))
	# Un Button no se repinta al marcarse/desmarcarse, y aqui lo unico que cambia es lo que dibuja
	# ese draw: sin esto, el subrayado se quedaba en la pestaña anterior.
	b.toggled.connect(func(_on): b.queue_redraw())


# PESTAÑA CON ICONO. El icono se dibuja encima del boton, no como textura: los iconos del proyecto
# son funciones de dibujo (ver iconos.gd) para que se vean igual en Windows y en el movil, sin
# depender de que el aparato tenga una fuente con emoji.
# 'marcada' es un SEGUNDO estado, independiente de estar elegida: la pestaña no es donde estas, es
# una que ademas significa algo ahora mismo (en el maestro, el arma que ese personaje lleva puesta).
# Se dice con el icono en claro y un punto ambar en el hombro, que no se confunde con el subrayado
# del elegido. Por defecto FALSE: quien no lo pase tiene la pestaña de siempre.
static func pestana_icono(icono: String, nombre: String, marcada: bool = false) -> Button:
	var b := Button.new()
	pestana_base(b, LADO_TAB + 10.0)
	b.custom_minimum_size.x = LADO_TAB + 14.0
	b.tooltip_text = nombre
	var dibujo := Callable(Iconos, icono)
	b.draw.connect(func() -> void:
		var pad: float = (b.size.x - LADO_TAB) * 0.5
		var col: Color = Mod.AMBAR if b.button_pressed else (
			Color(0.86, 0.89, 0.94) if marcada else TAB_APAGADA)
		dibujo.call(b, Vector2(pad, 3.0), LADO_TAB, col)
		if marcada:
			var p := Vector2(pad + LADO_TAB - 3.0, 5.0)
			b.draw_circle(p, 4.5, Color(0.05, 0.06, 0.08, 0.95))
			b.draw_circle(p, 3.0, Mod.AMBAR))
	return b


# Rellena una fila de SUBpestañas (con icono, igual que la de arriba). La vacia siempre, asi que una
# seccion sin subpestañas simplemente no la llama y la fila desaparece: su contenedor se queda a cero
# de alto y lo de debajo sube.
#
# 'marcadas' es OPCIONAL y va en paralelo a 'nombres': los indices que llevan el punto (ver
# pestana_icono). Vacio = ninguna, que es como se comportaba antes de existir.
static func subpestanas(fila: BoxContainer, nombres: Array, iconos: Array, activa: int,
		pulsado: Callable, marcadas: Array = []) -> void:
	if fila == null:
		return
	for b in fila.get_children():
		fila.remove_child(b)
		b.queue_free()
	for i in nombres.size():
		var b: Button = pestana_icono(String(iconos[i]), String(nombres[i]), marcadas.has(i))
		b.button_pressed = (i == activa)
		b.pressed.connect(pulsado.bind(i))
		fila.add_child(b)


# Los nombres (o los iconos) de una de esas tablas, para pasarselos a subpestanas().
static func campos(tabla: Array, clave: String) -> Array:
	var out: Array = []
	for f in tabla:
		out.append(f[clave])
	return out
