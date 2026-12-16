# ============================================================
# RETRATOS: ancho de la columna de ficha, fila de retratos y cada retrato
# (tema de menu_scaffold.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")
const Mod = preload("res://scripts/ui/menu_scaffold.gd")


# ============================================================
#  LA FILA DE RETRATOS
#  La gente del grupo en una banda arriba, para cambiar de personaje sin salir de la pantalla:
#  la cara de cada uno en un cuadro, el nombre debajo, recuadro ambar en el elegido y una raya
#  entre los que bajan hoy y los que se quedan en el hogar.
#
#  Vive AQUI y no en un menu porque ya la piden dos (la ficha de personaje y el maestro), y son
#  cien lineas con muñeco, corona y velo: con una copia por menu, tocar una deja a la otra
#  distinta sin que nadie se entere.
# ============================================================

# EL HUECO DE LA BARRA DE SCROLL de una columna de ficha. Se reserva SIEMPRE, salga la barra o no: si la
# columna mide justo lo que la ficha, al aparecer la barra (una ficha larga) la columna se ensancha lo
# que mide ella y le come ese ancho a la rejilla de al lado, y todo el contenido pega un salto (lo vio el
# usuario en la tienda, pasando de un arma a otra). Lo usan la tienda y los talleres.
const HUECO_BARRA := 14.0

# Pone el ancho de una columna de ficha: la columna y su scroll con el hueco de la barra, la ficha sin el.
static func ancho_columna_ficha(col: Control, scroll: Control, contenido: Control, ficha: float) -> void:
	col.custom_minimum_size.x = ficha + HUECO_BARRA
	scroll.custom_minimum_size.x = ficha + HUECO_BARRA
	contenido.custom_minimum_size.x = ficha


const LADO_RETRATO := 74.0
# El z de lo que va ENCIMA del muñeco del retrato (marco, corona): el muñeco reparte z absolutos hasta 2048.
const Z_SOBRE_MUNECO := 2049
const ALTO_RETRATO := LADO_RETRATO + 20.0   # el cuadro, mas el renglon del nombre


# Monta la banda dentro del 'header' del esqueleto y devuelve la FILA donde van los retratos
# (la que hay que pasarle luego a retratos()). Va en un scroll horizontal: con doce fichados no
# caben de una vez, y un menu no puede tener gente a la que no se llega.
static func fila_retratos(header: VBoxContainer) -> HBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.custom_minimum_size = Vector2(0, ALTO_RETRATO)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Un poco de aire por arriba: la linea de aviso del esqueleto va oculta en estas pantallas, asi
	# que sin esto los retratos quedan pegados al canto de la ventana.
	var hueco := MarginContainer.new()
	hueco.add_theme_constant_override("margin_top", 8)
	hueco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(hueco)
	hueco.add_child(scroll)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	scroll.add_child(fila)
	# Deslizar con el dedo, igual que las dos columnas del esqueleto (ver construir).
	if Tactil.activo:
		ArrastreScroll.enganchar(scroll)
	return fila


# Pinta la fila entera. 'gente' es la lista YA ordenada (equipo primero, hogar detras), 'sel' el
# indice elegido y 'en_equipo' cuantos de los primeros bajan hoy: ahi va la raya. Con una sola
# persona no se pinta nada, que seria un boton solo que no elige nada.
#
# 'marcas' (opcional) son los indices que llevan el PUNTO AMBAR arriba a la izquierda: "aqui hay algo
# que hacer". Lo usa el altar para quien tiene excelia sin consolidar; los demas no lo pasan.
#
# 'icono_marca' (opcional) cambia ese punto por un ICONO de Iconos, y 'pista_marca' por lo que diga
# su tooltip: asi la misma esquina sirve para decir cosas distintas segun la pantalla. Lo usa la
# peleteria para marcar a quien TIENE el oficio, que en un retrato se lee de un vistazo y no hay que
# escribirlo en la ficha.
static func retratos(fila: HBoxContainer, gente: Array, sel: int, en_equipo: int,
		pulsado: Callable, marcas: Array = [], icono_marca: String = "",
		pista_marca: String = "", siempre: bool = false) -> void:
	Mod.vaciar(fila)
	# 'siempre' (22/11): donde lo que se ve es DE UNA PERSONA (el arbol, el dominio, las tecnicas que sabe), su cara sale
	# aunque sea la unica: si no, no se sabe de quien es lo que estas mirando.
	if gente.size() <= 1 and not siempre:
		return
	for i in gente.size():
		# LA RAYA entre el equipo y el hogar. Sin ella los doce se leen como una lista sola y no hay
		# forma de saber cual de ellos baja hoy contigo.
		if i == en_equipo and i > 0:
			var sep := VSeparator.new()
			sep.add_theme_constant_override("separation", 14)
			fila.add_child(sep)
		_retrato(fila, gente[i], i, i == sel, i < en_equipo, pulsado, marcas.has(i),
			icono_marca, pista_marca)


# UN RETRATO: la CARA de la persona en un cuadro, con su nombre debajo. Es un Button con el estilo
# quitado y el dibujo a mano, igual que CeldaObjeto.
static func _retrato(fila: HBoxContainer, pj: PersonajeData, i: int, elegido: bool,
		en_equipo: bool, pulsado: Callable, marcado: bool = false,
		icono_marca: String = "", pista_marca: String = "") -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(LADO_RETRATO, ALTO_RETRATO)
	b.clip_contents = true
	b.tooltip_text = "%s%s  ·  %s" % ["👑 " if pj == Game.grupo.lider() else "", pj.nombre,
		"en el equipo" if en_equipo else "en el hogar"]
	if pj == Game.grupo.lider():
		b.tooltip_text += "\n★ Va en cabeza"
	if marcado:
		b.tooltip_text += "\n● " + (pista_marca if pista_marca != "" else "Tiene experiencia sin consolidar")
	# DE ENCARGO: se le sigue pudiendo elegir (para mirar su ficha), pero sale velado y con la ✕ gris
	# en la esquina de abajo, la misma en todas las filas de retratos. Quien lo necesite (el menu de
	# personaje, los talleres, el maestro) ya le cierra lo que no se puede hacer con alguien fuera.
	var fuera: bool = Game.encargos_grupo.esta_de_encargo(pj)
	if fuera:
		b.tooltip_text += "\n✕ Está de encargo: volverá cuando recojas el encargo"
	for estado in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(estado, StyleBoxEmpty.new())
	b.pressed.connect(pulsado.bind(i))
	fila.add_child(b)

	b.draw.connect(func() -> void:
		var w: float = b.size.x
		var lado: float = LADO_RETRATO
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.13, 0.14, 0.19, 1.0) if elegido else Color(0.08, 0.09, 0.12, 1.0)
		sb.border_color = Mod.AMBAR if elegido else Color(1, 1, 1, 0.14)
		sb.set_border_width_all(2 if elegido else 1)
		# Esquinas SUAVES y no un circulo: el recorte del marco es cuadrado (un Control no recorta en
		# redondo), asi que con el cuadro redondo las esquinas del muñeco se salian por fuera y el
		# circulo dejaba de leerse. Ademas es la misma forma que las celdas del inventario.
		sb.set_corner_radius_all(10)
		var caja: StyleBox = sb
		if HudEstilo.es_pixel():   # (06/11) marco de pixel; el elegido, de bronce
			var px = HudEstilo.CajaPixel.new()
			px.grueso = 1
			px.con_remaches = false
			px.fondo = sb.bg_color
			if elegido:
				px.hierro = Color(0.62, 0.45, 0.22)
				px.brillo = Color(0.92, 0.72, 0.38)
				px.sombra = Color(0.36, 0.25, 0.12)
			caja = px
		b.draw_style_box(caja, Rect2(Vector2.ZERO, Vector2(w, lado)))
		var f: Font = b.get_theme_font(&"font")
		# EL NOMBRE DEBAJO, recortado si no cabe. Es lo que de verdad distingue a uno de otro: con
		# cuatro muñecos del mismo tamaño y la misma pose, el color del pelo no llega.
		var nom: String = pj.nombre
		var an: float = f.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		while an > w and nom.length() > 2:
			nom = nom.substr(0, nom.length() - 1)
			an = f.get_string_size(nom + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		if nom != pj.nombre:
			nom += "…"
		b.draw_string(f, Vector2((w - an) * 0.5, lado + 14.0), nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 11,
			Mod.AMBAR if elegido else Color(0.82, 0.85, 0.90))
		# Los del HOGAR, atenuados: siguen siendo tuyos y se les puede tocar el equipo, pero hoy no
		# bajan. El velo lo dice sin quitarles el nombre ni apagar el boton.
		if not en_equipo:
			b.draw_rect(Rect2(Vector2.ZERO, Vector2(w, lado)), Color(0.05, 0.05, 0.07, 0.38)))

	# EL MUÑECO va en SU PROPIO recuadro recortador, no colgado del boton: el boton mide mas que el
	# cuadro (lleva el nombre debajo), asi que recortando con el la figura invadia el nombre y lo
	# tapaba -- los hijos de un CanvasItem se dibujan DESPUES del padre.
	var marco := Control.new()
	marco.custom_minimum_size = Vector2(LADO_RETRATO, LADO_RETRATO)
	marco.size = Vector2(LADO_RETRATO, LADO_RETRATO)
	marco.clip_contents = true
	marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(marco)

	# HORNEADO si ya lo esta (1D, 16/10: ver RetratoHorneado). Si no, el muneco vivo de siempre, y se pide hornear
	# para la proxima vez que se rehaga la fila (en cada clic).
	var horneado: Dictionary = RetratoHorneado.de(pj)
	if not horneado.is_empty():
		marco.add_child(RetratoHorneado.crear(horneado))
	else:
		var mu := MunecoJugador.new()
		mu.montar(pj)
		mu.tenir(pj.color, 0.0)
		mu.poner_cara(pj.textura())
		if mu.hay_dibujo():
			RetratoHorneado.pedir(pj)
			# LA CARA, encuadrada. Mirando al SUR ("idle_0"): es la unica direccion en la que se te ve la
			# cara de frente (ver MunecoJugador.CARA_DIRS, donde 0 = S y 4 = N). Un retrato de espaldas no
			# es un retrato, y de espaldas es justo como estaba.
			#
			# Se escala grande y se baja el origen para que el recorte deje SOLO la cabeza y los hombros:
			# el cuerpo entero en 74 px es un monigote en el que no se distingue quien es.
			# EL ENCUADRE VA MEDIDO, no calculado con ALTO_MUNDO: el dibujo real no ocupa esos 60 px por
			# encima del origen (el lienzo horneado tiene sus propios margenes), asi que la cuenta "teorica"
			# dejaba fuera justo la cara. Estos dos numeros salen de mirar la captura: con esta escala, la
			# cara cae en el centro del cuadro y se ven cabeza y hombros.
			# (La cuenta vive en RetratoHorneado.colocar_fila: el horneado tiene que encuadrar EXACTAMENTE igual.)
			RetratoHorneado.colocar_fila(mu, LADO_RETRATO)
			mu.animar("idle_0")
			marco.add_child(mu)
		else:
			mu.queue_free()

	# (06/11) EN PIXEL, EL MARCO VA ENCIMA del muñeco: debajo (en el draw del boton) el pelo y los hombros llenaban el cuadro
	# y el marco no se veia ("no se si es cuadrado porque el personaje tapa los bordes"). Solo el marco, sin fondo, en la
	# misma capa alta que las marcas.
	if HudEstilo.es_pixel():
		var borde := Control.new()
		borde.custom_minimum_size = Vector2(LADO_RETRATO, LADO_RETRATO)
		borde.size = Vector2(LADO_RETRATO, LADO_RETRATO)
		borde.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# 2049 y NO 4096: justo encima del muñeco (llega a 2048) pero DEBAJO de lo que se abre encima del menu (el
		# "Te ha salido" del gacha va en 3000 y con 4096 el marco y la corona le pasaban por encima).
		borde.z_index = Z_SOBRE_MUNECO
		b.add_child(borde)
		borde.draw.connect(func() -> void:
			borde.draw_style_box(HudEstilo.marco_px(Color(0, 0, 0, 0), elegido), Rect2(Vector2.ZERO, borde.size)))

	# LAS MARCAS DE LAS ESQUINAS (la corona del que va en cabeza y el punto de "algo pendiente") en
	# una capa ENCIMA del muñeco, con z 4096. Pintadas en el draw del boton quedaban DEBAJO: el muñeco
	# va en z absoluto (hasta 2048, ver capas-jugador-z-fijo) y el pelo llena las dos esquinas, asi que
	# la corona no se habia visto nunca. OJO: no todo lo que se pone encima esconde la fila (el revelado
	# del gacha no), por eso va en Z_SOBRE_MUNECO y no en 4096.
	if pj != Game.grupo.lider() and not marcado and not fuera:
		return
	var marcas := Control.new()
	marcas.custom_minimum_size = Vector2(LADO_RETRATO, LADO_RETRATO)
	marcas.size = Vector2(LADO_RETRATO, LADO_RETRATO)
	marcas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marcas.z_index = Z_SOBRE_MUNECO
	b.add_child(marcas)
	var es_lider: bool = pj == Game.grupo.lider()
	marcas.draw.connect(func() -> void:
		var w: float = marcas.size.x
		if fuera:
			var gris := Color(0.6, 0.63, 0.7)
			var c := Vector2(w - 13.0, marcas.size.y - 13.0)
			marcas.draw_rect(Rect2(Vector2.ZERO, marcas.size), Color(0.03, 0.04, 0.06, 0.55))
			marcas.draw_circle(c, 11.0, Color(0.03, 0.04, 0.06, 0.92))
			marcas.draw_arc(c, 10.0, 0.0, TAU, 20, gris, 1.5, true)
			marcas.draw_line(c + Vector2(-5, -5), c + Vector2(5, 5), gris, 2.0, true)
			marcas.draw_line(c + Vector2(-5, 5), c + Vector2(5, -5), gris, 2.0, true)
		if es_lider:
			var f: Font = marcas.get_theme_font(&"font")
			marcas.draw_circle(Vector2(w - 11.0, 11.0), 7.0, Color(0.03, 0.04, 0.06, 0.9))
			marcas.draw_string(f, Vector2(w - 14.0, 15.0), "★", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Mod.AMBAR)
		if marcado:
			marcas.draw_circle(Vector2(11.0, 11.0), 8.5, Color(0.03, 0.04, 0.06, 0.9))
			# Con icono, el icono; sin el, el punto de siempre.
			if icono_marca != "":
				Callable(Iconos, icono_marca).call(marcas, Vector2(3.0, 3.0), 16.0, Mod.AMBAR)
			else:
				marcas.draw_circle(Vector2(11.0, 11.0), 4.5, Mod.AMBAR))
