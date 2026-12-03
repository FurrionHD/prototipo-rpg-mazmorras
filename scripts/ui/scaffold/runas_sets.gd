# ============================================================
# BRILLO, RUNAS Y SETS: el brillo de un objeto, el bloque y las filas de runas y el resumen de sets
# (tema de menu_scaffold.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/ui/menu_scaffold.gd")


# Cuelga los destellos de UN LABEL cualquiera, ya creado. Separado de titulo_item porque el nombre de
# un objeto no siempre es un titulo: en la hoja de equipo va dentro de una fila ("Principal: Baston
# +3", "Casco: Casco de cuero") y ahi tambien tiene que brillar.
#
# El emisor es HIJO del Label a proposito: los hijos de un CanvasItem se dibujan DESPUES del padre,
# asi que caen por encima del texto, y al ser hijos heredan su colocacion (siguen al nombre cuando el
# contenedor lo mueve).
static func brillo_en(lbl: Label, color: Color, intensidad: float = 1.0) -> CPUParticles2D:
	# x2 de CANTIDAD (no de brillo): sobre un nombre entero, la cantidad de una veta se pierde.
	var fx := Particulas.destellos(lbl, color, lbl.size, intensidad, 2.0)
	# OBLIGATORIO: abrir un menu PARA el arbol (Game.menus_juego.abrir_menu), asi que sin esto los destellos se
	# quedarian congelados justo donde se supone que se miran.
	fx.process_mode = Node.PROCESS_MODE_ALWAYS

	# El tamaño real del Label no se sabe hasta que el contenedor lo coloca, asi que la zona de
	# emision se ajusta con el layout en vez de clavarse a un numero. Se recorta al ANCHO DEL TEXTO
	# (no al del Label, que se estira a toda la columna): los destellos tienen que estar sobre el
	# nombre, no flotando en el hueco vacio que queda a su derecha.
	#
	# El ancho se MIDE con la fuente y no se pide con get_minimum_size(): con autowrap puesto (y lo
	# ponen las fichas, para que un nombre largo parta linea en vez de ensanchar la columna) el
	# minimo de un Label es el de su palabra mas larga, no el del texto. Los destellos salian todos
	# amontonados en la esquina izquierda del nombre (visto en captura).
	var ajustar := func() -> void:
		var fuente: Font = lbl.get_theme_font("font")
		var tam_letra: int = lbl.get_theme_font_size("font_size")
		var ancho_txt: float = lbl.size.x
		if fuente != null and tam_letra > 0:
			ancho_txt = fuente.get_string_size(lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tam_letra).x
		var ancho: float = minf(lbl.size.x, ancho_txt)
		fx.position = Vector2(ancho * 0.5, lbl.size.y * 0.5)
		fx.emission_rect_extents = Vector2(ancho * 0.5, lbl.size.y * 0.5)
	lbl.resized.connect(ajustar)
	ajustar.call()
	return fx


# `color_valor` (opcional) tiñe el VALOR. Se usa para el color de rareza (ver Upgrades.RAREZA_COLOR),
# que es lo que hace que una tabla de rarezas se lea de un vistazo. Es Variant y no Color para poder
# decir "sin tinte" con null, igual que los _row locales de inventory_menu y forge_menu.
# ============================================================
#  LAS RUNAS EN LAS FICHAS (08/10/2026). UN solo sitio que las pinta, para que salgan IGUAL en todas las pantallas que
#  enseñan una pieza (personaje, inventario, tienda, hogar, herreria, combate) y en el resumen de cada personaje. Lo
#  pidio el usuario: "si no, no tengo ni idea de que tengo equipado".
#    - VERDE = lo que esta funcionando (el set con sus piezas, y cada bonus que se cumple); GRIS = lo que no.
# ============================================================
const RUNA_VERDE := Color(0.55, 0.88, 0.55)
const RUNA_GRIS := Color(0.55, 0.58, 0.64)

static func _linea_color(vb: Control, txt: String, col: Color, tam: int = 12) -> Label:
	var l := Label.new()
	l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", col)
	vb.add_child(l)
	return l


# El bloque de runas de UNA pieza: su set con las piezas que lleva quien la tiene puesta (2/2), lo que hace a 2 y a 5
# piezas (verde si se cumple) y sus sub-stats. Nada si la pieza no admite runas.
static func bloque_runas(vb: VBoxContainer, item: Resource, compacto: bool = false) -> void:
	if item == null or not Runas.admite_runas(item):
		return
	vb.add_child(HSeparator.new())
	var s: RunaSetData = Runas.set_de(item)
	if s == null:
		_linea_color(vb, "Runas: sin set (se activan en el taller de runas).", RUNA_GRIS)
		return
	var duenno: PersonajeData = Game.mejora.quien_lleva(item)
	var n: int = Runas.piezas_de_set(duenno, s) if duenno != null else -1
	var tope: int = s.piezas_efecto()
	var cab: String = "SET %s" % s.nombre.to_upper()
	if n >= 0:
		cab += "   %d/%d" % [mini(n, tope), tope]
	Mod.titulo(vb, cab, 13, RUNA_VERDE if n >= 2 else RUNA_GRIS)
	if s.tipo == RunaSetData.Tipo.ARMA:
		var t2: String = Runas.efecto_txt(s) if s.bonus_2p.is_empty() \
			else "%s. %s" % [Runas.bonus_txt(s.bonus_2p), Runas.efecto_txt(s)]
		_linea_color(vb, "2 piezas: " + t2, RUNA_VERDE if n >= 2 else RUNA_GRIS)
	else:
		_linea_color(vb, "2 piezas: " + Runas.bonus_txt(s.bonus_2p) + ".", RUNA_VERDE if n >= 2 else RUNA_GRIS)
		_linea_color(vb, "5 piezas: " + Runas.efecto_txt(s), RUNA_VERDE if n >= 5 else RUNA_GRIS)
	if n < 0:
		_linea_color(vb, "En el baúl: el set cuenta cuando alguien se la pone.", RUNA_GRIS, 11)
	var subs: Array = Runas.subs_de(item)
	if subs.is_empty():
		_linea_color(vb, "Sin atributos secundarios todavía.", RUNA_GRIS, 11)
		return
	# Las sub-stats: una por fila, o en DOS COLUMNAS si la ficha es ancha ('compacto', la herreria). La etiqueta con
	# sitio para la mas larga ("Daño a mutantes y jefes") y SIN partir: partida en dos lineas se leia fatal.
	var cont: Container = vb
	if compacto:
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 20)
		g.add_theme_constant_override("v_separation", 2)
		vb.add_child(g)
		cont = g
	# El MISMO ancho de etiqueta que las filas de las fichas (200 desde el 06/11) y su nombre: asi los valores caen en la misma
	# columna que Ataque, Critico... de encima (lo pidio el usuario). El nombre completo, al pasar el raton.
	for sub in subs:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var k := Label.new()
		k.text = Runas.nombre_corto(str(sub["s"]))
		k.tooltip_text = Runas.nombre_sub(str(sub["s"]))
		k.mouse_filter = Control.MOUSE_FILTER_STOP
		k.custom_minimum_size = Vector2(200, 0)
		k.autowrap_mode = TextServer.AUTOWRAP_OFF
		k.add_theme_color_override("font_color", Color(0.7, 0.8, 0.95))
		row.add_child(k)
		var v := Label.new()
		v.text = Runas.valor_txt(str(sub["s"]), float(sub["v"]))
		v.autowrap_mode = TextServer.AUTOWRAP_OFF
		# Con ancho: los talleres parten las etiquetas sin ancho (taller_menu._partir_lineas) y en la rejilla el valor
		# salia letra a letra. 120 = el de los atributos de la herreria, para que caigan en su misma columna.
		v.custom_minimum_size = Vector2(95 if compacto else 70, 0)   # 95: el de los atributos de la herreria (medido 06/11)
		row.add_child(v)
		if compacto:
			# El mismo hueco que el "lo que sube" de los atributos de la herreria: asi las columnas caen alineadas.
			var hueco := Control.new()
			hueco.custom_minimum_size = Vector2(76, 0)
			row.add_child(hueco)
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cont.add_child(row)


# EL RESUMEN DE SETS de un personaje: "Miasma 2/2" en verde, o "Ignicion 1/2 · Miasma 1/2" en gris si van mezclados.
# 'tipo' = RunaSetData.Tipo (solo los de arma o de armadura) o -1 para todos.
# LAS LINEAS DE MAS DE LAS RUNAS (09/10, su peticion: "apareceran lineas adicionales, por ejemplo daño de habilidad, en
# caso de que algun equipo lo tenga; si no, se queda como siempre"). Las sub-stats que no tienen fila propia en los
# atributos (las que si la tienen -critico, defensa, vida...- ya van sumadas en su numero). Solo las que tengas, de lo
# que llevas puesto (Runas.totales + el Cielo nocturno), asi sale igual en el menu, en la ficha de la pelea y en el
# espejo de multi (lee la ficha del personaje, no el maniqui). Devuelve cuantas ha puesto.
static func filas_runas(vb: VBoxContainer, pj: PersonajeData, ancho: int = 170, sangria: String = "") -> int:
	if pj == null:
		return 0
	var t: Dictionary = Runas.totales(pj)
	var lineas: Array = []
	for par in [["dano_hab", "Daño de habilidades"], ["penetracion", "Penetración"],
			["dano_jefes", "Daño a mutantes y jefes"], ["final_fis", "Daño final físico"],
			["final_mag", "Daño final mágico"]]:
		lineas.append([par[1], float(t.get(par[0], 0.0))])
	var cielo: Dictionary = Runas.efecto_activo(pj, &"cielo")
	for e in Runas.ELEMENTOS:
		var d: float = float(t.get("dano_" + e, 0.0)) + float(t.get("dano_todos", 0.0))
		if not cielo.is_empty() and e in ["luz", "oscuridad"]:
			d += float(cielo.get("dano", 0.2))
		lineas.append(["Daño de " + e, d])
	for e in Runas.ELEMENTOS:
		lineas.append(["Resistencia a " + e, float(t.get("res_" + e, 0.0))])
	lineas.append(["Curación recibida", float(t.get("cura_recibida", 0.0))])
	lineas.append(["Menos daño con el tiempo", float(t.get("menos_dot", 0.0))])
	# (20/11) la del set Noche de luna (2 piezas): sin fila propia en los atributos
	lineas.append(["Velocidad de recitado", float(t.get("vel_recitado", 0.0))])
	var n: int = 0
	for l in lineas:
		if float(l[1]) > 0.0001:
			Mod._TPiezasMenu.fila(vb, sangria + str(l[0]), "+%s%%" % _pct_corto(float(l[1]) * 100.0), ancho)
			n += 1
	return n


static func _pct_corto(v: float) -> String:
	return ("%.0f" % v) if absf(v - roundf(v)) < 0.05 else ("%.1f" % v)


static func resumen_sets(vb: VBoxContainer, pj: PersonajeData, tipo: int = -1, con_titulo: bool = true) -> void:
	if pj == null:
		return
	var lista: Array = []
	for e in Runas.sets_activos(pj):
		var s: RunaSetData = e[0]
		if tipo < 0 or int(s.tipo) == tipo:
			lista.append(e)
	if con_titulo:
		Mod.titulo(vb, "SETS DE RUNAS", 13, Mod.GRIS)
	if lista.is_empty():
		_linea_color(vb, "Ningún set de runas puesto.", RUNA_GRIS)
		return
	var flujo := HFlowContainer.new()
	flujo.add_theme_constant_override("h_separation", 14)
	flujo.add_theme_constant_override("v_separation", 4)
	vb.add_child(flujo)
	for e in lista:
		var s: RunaSetData = e[0]
		var n: int = int(e[1])
		var tope: int = s.piezas_efecto()
		var l := Label.new()
		l.text = "%s  %d/%d" % [s.nombre, mini(n, tope), tope]
		l.add_theme_font_size_override("font_size", 14)
		l.add_theme_color_override("font_color", RUNA_VERDE if n >= 2 else RUNA_GRIS)
		l.tooltip_text = Runas.descripcion_set(s)
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		flujo.add_child(l)
