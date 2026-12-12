# ============================================================
#  tramo_escudo.gd  (class_name TramoEscudo)
#  EL ESCUDO DE AGUA EN LA BARRA DE VIDA (09/10/2026, set Marea; eligio "burbuja + barra"): un tramo azul encima de la
#  vida, justo detras de lo que tienes. Si vida + escudo pasa del maximo, el tramo se mete hacia dentro desde el final
#  (para que se vea entero). Sin escudo no pinta nada. Es un hijo de la ProgressBar de la vida, del tamaño de ella.
#  Y LA COSTRA DE AMBAR (02/11, el Tocon ambarino; como la quiso el jefe): una capa ambar ENCIMA de la vida, desde la
#  IZQUIERDA y del ancho de lo que le queda (entera, el 20 % de la barra). Los golpes se comen primero el ambar (se
#  encoge hacia la izquierda) y, rota, la vida baja como siempre, de derecha a izquierda (poner_costra, tramo aparte).
# ============================================================
extends Control
class_name TramoEscudo

const _Dibujos = preload("res://scripts/ui/tramo_escudo_dibujos.gd")
const AGUA := Color(0.35, 0.75, 1.0, 0.85)
const ESPUMA := Color(0.85, 0.96, 1.0, 0.9)
const AMBAR := Color(0.95, 0.62, 0.15)          # (12/12) opaca: asi la orilla fundida no deja raya
const AMBAR_BRILLO := Color(1.0, 0.86, 0.5)
# (13/11) el escudo de la JAULA DE FARADAY: la misma capa, violeta con el brillo cian de sus nervios.
const JAULA := Color(0.62, 0.35, 0.95, 0.85)
const JAULA_BRILLO := Color(0.75, 1.0, 1.0, 0.9)
const LUZ := Color(1.0, 0.95, 0.8, 0.9)          # (06/12) el Escudo de luz: blanco dorado
const LUZ_BRILLO := Color(1.0, 1.0, 1.0, 0.95)
# (11/12) el ESCUDO DEL ELEMENTO de los Mantos: su color y su dibujo dentro del tramo (llamitas / rayitos / olas)
const FUEGO := Color(0.95, 0.42, 0.12, 0.88)
const FUEGO_BRILLO := Color(1.0, 0.85, 0.35, 0.95)
const RAYO := Color(0.85, 0.75, 0.15, 0.88)
const RAYO_BRILLO := Color(1.0, 1.0, 0.7, 0.95)
const MAR := Color(0.18, 0.5, 0.95, 0.88)
const MAR_BRILLO := Color(0.8, 0.95, 1.0, 0.95)
enum Dibujo { NADA, LLAMAS, RAYOS, OLAS, LUZ, JAULA, SOMBRA }

var _vida: float = 0.0
var _max: float = 1.0
var _escudo: float = 0.0
var _color: Color = AGUA
var _brillo: Color = ESPUMA
var _dibujo: int = Dibujo.NADA
var version_lamina: int = -1
var _fantasma: float = 0.0   # (11/12) al perder escudo: el trozo perdido se queda blanco y se apaga (lo que se ve en los juegos)
var _golpe_t: float = -10.0   # solo para las laminas: fuerza un estilo de tramo_escudo_dibujos
var _desde_izquierda: bool = false   # la costra: encima de la vida desde el borde izquierdo


# Pone (o actualiza) el tramo en 'barra'. Devuelve el texto que va detras del numero de vida ("" sin escudo).
static func poner(barra: ProgressBar, vida: float, maximo: float, escudo: float, jaula: bool = false, luz: bool = false,
		manto: int = -1) -> String:
	if manto >= 0 and not luz and not jaula:   # (11/12) escudo de fuego / rayo / agua: con su dibujo vivo
		match manto:
			Elementos.Elemento.FUEGO:
				_poner(barra, "TramoEscudo", vida, maximo, escudo, FUEGO, FUEGO_BRILLO, true, Dibujo.LLAMAS)
				return ("  +%.0f 🔥" % escudo) if escudo > 0.0 else ""
			Elementos.Elemento.RAYO:
				_poner(barra, "TramoEscudo", vida, maximo, escudo, RAYO, RAYO_BRILLO, true, Dibujo.RAYOS)
				return ("  +%.0f ⚡" % escudo) if escudo > 0.0 else ""
			Elementos.Elemento.AGUA:
				_poner(barra, "TramoEscudo", vida, maximo, escudo, MAR, MAR_BRILLO, true, Dibujo.OLAS)
				return ("  +%.0f 💧" % escudo) if escudo > 0.0 else ""
			Elementos.Elemento.OSCURIDAD:   # (12/12) almas oscuras
				_poner(barra, "TramoEscudo", vida, maximo, escudo, JAULA, JAULA_BRILLO, true, Dibujo.SOMBRA)
				return ("  +%.0f 🌑" % escudo) if escudo > 0.0 else ""
	if luz or manto == Elementos.Elemento.LUZ:   # (06/12) el ESCUDO DE LUZ: blanco dorado (el dorado ya es la capa de ambar)
		# (12/12) TODOS los escudos de luz (Luz restauradora y Manto aureo) con su dibujo vivo: haces de luz y destellos.
		_poner(barra, "TramoEscudo", vida, maximo, escudo, LUZ, LUZ_BRILLO, true, Dibujo.LUZ)
		return ("  +%.0f ✨" % escudo) if escudo > 0.0 else ""
	if jaula:   # (12/12) la Jaula de Faraday con su dibujo vivo: rayo enjaulado
		_poner(barra, "TramoEscudo", vida, maximo, escudo, JAULA, JAULA_BRILLO, true, Dibujo.JAULA)
		return ("  +%.0f ⚡" % escudo) if escudo > 0.0 else ""
	_poner(barra, "TramoEscudo", vida, maximo, escudo, AGUA, ESPUMA, true)
	return ("  +%.0f %s" % [escudo, "⚡" if jaula else "💧"]) if escudo > 0.0 else ""


# El elemento de su escudo (el de su Manto o el del set Marea, nodos_mantos.elem_escudo), o -1.
static func manto_de(c: Object) -> int:   # (11/12) tambien el del set Marea: es de agua, se ve con sus olas
	return preload("res://scripts/ui/magia/nodos_mantos.gd").elem_escudo(c)


static func poner_costra(barra: ProgressBar, vida: float, maximo: float, costra: float) -> String:
	_poner(barra, "TramoCostra", vida, maximo, costra, AMBAR, AMBAR_BRILLO, true)
	return "  +%.0f 🍯" % costra if costra > 0.0 else ""


static func _poner(barra: ProgressBar, nombre: String, vida: float, maximo: float, escudo: float, color: Color,
		brillo: Color, desde_izquierda: bool = false, dibujo: int = Dibujo.NADA) -> void:
	var t: TramoEscudo = barra.get_node_or_null(nombre) as TramoEscudo
	if t == null:
		if escudo <= 0.0:
			return
		t = TramoEscudo.new()
		t.name = nombre
		t._color = color
		t._brillo = brillo
		t._desde_izquierda = desde_izquierda
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		barra.add_child(t)
		barra.move_child(t, 0)   # debajo del numero
		# (12/12) el escudo siempre ENCIMA de la costra: entra en ella y la frontera se funde
		var costra: Node = barra.get_node_or_null("TramoCostra")
		var esc: Node = barra.get_node_or_null("TramoEscudo")
		if costra != null and esc != null and esc.get_index() < costra.get_index():
			barra.move_child(esc, costra.get_index())
	if t._color != color or t._dibujo != dibujo:   # el mismo tramo puede cambiar de escudo (agua -> manto)
		t._color = color
		t._brillo = brillo
		t._dibujo = dibujo
		t._desde_izquierda = desde_izquierda   # (11/12) el de Manto va como la vida: pegado a la izquierda
		t.set_process(dibujo != Dibujo.NADA)
		t.queue_redraw()
	if not is_equal_approx(t._vida, vida) or not is_equal_approx(t._max, maximo) or not is_equal_approx(t._escudo, escudo):
		if dibujo != Dibujo.NADA and escudo < t._escudo - 0.01:   # le han quitado escudo: destello y rastro
			t._fantasma = t._escudo
			t._golpe_t = Time.get_ticks_msec() / 1000.0
		t._vida = vida
		t._max = maxf(maximo, 1.0)
		t._escudo = maxf(escudo, 0.0)
		t.queue_redraw()


func _draw() -> void:
	if _escudo <= 0.0:
		return
	# (12/12, el jefe: "se pone muy por encima de la vida"): el relleno de la vida va metido un pixel de marco hacia
	# dentro (CajaPixel.P); el tramo, igual: mismo alto y mismo ancho que la vida.
	var m: float = _margen()
	var w: float = size.x - m * 2.0
	var h: float = size.y - m * 2.0
	var desde: float = clampf(_vida / _max, 0.0, 1.0)
	var hasta: float = clampf((_vida + _escudo) / _max, 0.0, 1.0)
	if _desde_izquierda:
		# REGLA (11/12, el jefe: "siempre siempre siempre"): TODO escudo va POR ENCIMA de la vida, pegado a la
		# izquierda, y se gasta de derecha a izquierda. Si hay costra a la vez, el escudo va justo detras de ella.
		var antes: float = 0.0
		if name == "TramoEscudo":
			var costra: TramoEscudo = get_parent().get_node_or_null("TramoCostra") as TramoEscudo
			if costra != null:
				antes = costra._escudo
		desde = clampf(antes / _max, 0.0, 1.0)
		hasta = clampf((antes + _escudo) / _max, 0.0, 1.0)
	elif (_vida + _escudo) > _max:
		# No cabe detras: se mete desde el final hacia dentro, del ancho del escudo.
		hasta = 1.0
		desde = clampf(1.0 - _escudo / _max, 0.0, 1.0)
	var r := Rect2(m + w * desde, m, maxf(w * (hasta - desde), 1.0), h)
	# (12/12, el jefe: "que se combinen en la zona de transicion, no un corte recto"): con costra delante, el escudo
	# entra un poco en ella y la frontera se funde a cuadritos (tramado de pixel).
	var mezcla: float = 0.0
	if name == "TramoEscudo" and _desde_izquierda and desde > 0.0:
		mezcla = floorf(minf(MEZCLA, minf(w * desde, r.size.x) * 0.5))
	var r_d: Rect2 = r.grow_side(SIDE_LEFT, mezcla * 0.5)
	if _dibujo != Dibujo.NADA:   # el escudo de un Manto se pinta entero en su modulo
		var ahora: float = Time.get_ticks_msec() / 1000.0
		_Dibujos.pintar(self, r_d, _dibujo, _brillo, ahora, version_lamina)
		_Dibujos.golpe(self, r, w, _fantasma, _max, ahora - _golpe_t)
	else:
		draw_rect(r_d, _color)
		draw_rect(Rect2(r_d.position, Vector2(r_d.size.x, maxf(h * 0.3, 1.0))), _brillo)
	if mezcla >= 2.0:
		_fundir_con_costra(r.position.x, mezcla, h, m)
	if name == "TramoEscudo" and _desde_izquierda and r.end.x < m + w - 2.0:
		_orilla_fin(r, m + w)


func _margen() -> float:
	var sb: StyleBox = (get_parent() as Control).get_theme_stylebox("fill") if get_parent() is Control else null
	return 2.0 if sb != null and sb.get("forma") == 1 else 0.0   # CajaPixel.Forma.RELLENO: se mete P (2) hacia dentro


# (12/12, el jefe: "que no corten tan recto"): el final del escudo contra la vida tampoco es una raya: en cada fila
# sobresale un poco (ondas que se mueven), con su color de abajo y una costura clara en la punta.
func _orilla_fin(r: Rect2, tope: float) -> void:
	var t: float = Time.get_ticks_msec() / 1000.0
	var k: int = clampi(_dibujo - 1, 0, 5)
	for y in int(r.size.y):
		var fy: float = float(y)
		var f: float = fy / maxf(r.size.y - 1.0, 1.0)
		var col: Color = (_Dibujos.MEDIO[k].lerp(_Dibujos.OSCURO[k], snappedf(f, 0.25))) if _dibujo != Dibujo.NADA else _color
		var ola: float = 0.5 + 0.3 * sin(fy * 1.2 - t * 2.6) + 0.2 * sin(fy * 0.5 + t * 1.5)
		var largo: float = floorf(clampf(ola, 0.0, 1.0) * 4.0)
		for i in int(largo):
			var x: float = r.end.x + i
			if x >= tope:
				break
			c_rect(x, r.position.y + fy, Color(col, 1.0 - float(i) / (largo + 1.0) * 0.5))
		if largo > 0.0 and r.end.x + largo < tope:
			c_rect(r.end.x + largo, r.position.y + fy, Color(col.lightened(0.4), 0.6))


const MEZCLA := 12.0  # px de la zona donde se funden costra y escudo


# (12/12, el jefe: "que parezca que se combinan, y entre todos los elementos"): la frontera ya no es un tramado de
# cremallera. Es una ORILLA viva: en cada fila el borde de la capa de la izquierda entra o sale (ondas que se mueven),
# justo en la orilla los dos colores se mezclan y brillan (la costura), y sueltan gotitas: trocitos de una capa que se
# meten en la otra. Vale para cualquier pareja: la de la izquierda pone sus colores (hoy, la costra de ambar).
func _fundir_con_costra(x0: float, mezcla: float, h: float, oy: float = 0.0) -> void:
	var izq: TramoEscudo = get_parent().get_node_or_null("TramoCostra") as TramoEscudo
	var c_izq: Color = izq._color if izq != null else AMBAR
	var b_izq: Color = izq._brillo if izq != null else AMBAR_BRILLO
	var c_der: Color = _Dibujos.MEDIO[clampi(_dibujo - 1, 0, 5)] if _dibujo != Dibujo.NADA else _color
	var t: float = Time.get_ticks_msec() / 1000.0
	var alto_brillo: float = maxf(h * 0.3, 1.0)
	var mitad: float = mezcla * 0.5
	for y in int(h):
		var fy: float = float(y)
		var py: float = oy + fy
		var ola: float = 0.5 * sin(fy * 1.1 + t * 3.1) + 0.35 * sin(fy * 0.45 - t * 1.7) + 0.15 * sin(fy * 2.3 + t * 5.0)
		var borde: float = floorf(x0 + clampf(ola * mitad * 1.4, -mitad + 1.0, mitad - 1.0))   # donde acaba la izquierda
		var cizq: Color = b_izq if fy < alto_brillo else c_izq
		var x: float = floorf(x0 - mitad)
		while x < borde:   # la izquierda, hasta su orilla
			c_rect(x, py, cizq)
			x += 1.0
		var mezclado: Color = cizq.lerp(c_der, 0.5).lightened(0.2)   # la costura: los dos a la vez, encendidos
		c_rect(borde, py, mezclado)
		c_rect(borde + 1.0, py, Color(c_der.lerp(cizq, 0.3), 0.7))
		c_rect(borde - 1.0, py, cizq.lerp(c_der, 0.25))
		# gotitas: un pixel de cada capa que se cuela en la otra y vuelve
		var g: float = fmod(t * 1.3 + fy * 0.37, 1.0)
		if g < 0.5 and (y % 2) == int(t * 2.0) % 2:
			var d: float = floorf(2.0 + g * 6.0)
			c_rect(borde + d, py, Color(cizq, 0.9 - g))
			c_rect(borde - d, py, Color(c_der, 0.9 - g))


func c_rect(x: float, y: float, col: Color) -> void:
	draw_rect(Rect2(x, y, 1.0, 1.0), col)


func _ready() -> void:
	set_process(_dibujo != Dibujo.NADA)


func _process(_d: float) -> void:
	queue_redraw()
