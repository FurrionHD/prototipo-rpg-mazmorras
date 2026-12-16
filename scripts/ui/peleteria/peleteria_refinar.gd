# ============================================================
#  peleteria_refinar.gd  --  pestañas CURTIR, CORREAS y CUERDAS de la peleteria (ver tannery_menu.gd,
#  que es el armazon). Son la MISMA pantalla con otro material:
#    - CURTIR:  N pieles de la misma calidad -> 1 cuero curtido de esa calidad.
#    - CORREAS: N cueros curtidos de la misma calidad -> 1 correa de ese tier.
#    - CUERDAS: N cueros curtidos de la misma calidad -> 1 cuerda de SU banda (arco y ballesta, 02/10).
#    - HILAR:   N plantas de la misma calidad -> 1 tela de SU banda (armadura de tela, 08/10).
#
#  LA REJILLA SON LOS MONTONES, uno por material Y CALIDAD, igual que se ven en el baul: el color
#  de la celda dice la calidad y la banda dice cuantos hay. Antes esto era un selector de dos
#  niveles (gama y sub-tier) mas una fila de botones de tier para las correas, y en ninguno de los
#  dos se veia lo que tenias: habia que elegir a ciegas y leer los contadores despues.
#
#  Eso se lleva por delante los tres selectores viejos: con una celda por monton, el material, su
#  tier y su calidad ya estan en la rejilla.
#
#  Las calidades NO se mezclan (es un refinado), asi que cada monton es una operacion aparte: por
#  eso son celdas distintas y no una sola celda con un desplegable de calidad.
# ============================================================
extends RefCounted

const AnimSalida = preload("res://scripts/ui/taller/anim_salida.gd")

# Que se hace en esta pantalla (lo elige la pestaña del armazon).
enum Modo { CURTIR, CORREAS, CUERDAS, HILAR }

# El lado de las celdas de "ya tienes", dentro de la ficha. Mas pequeñas que las de la rejilla (96):
# ahi no se pulsa, solo se mira cuanto llevas.
const LADO_CELDA_ALMACEN := 64.0

var t = null   # el armazon (tannery_menu.gd)
# El tier que se esta mirando. 0 = todos. Se recuerda entre pestañas a proposito: quien esta
# trabajando el T2 lo esta trabajando en las dos.
var _tier: int = 0
# Cuantas tandas se van a hacer del monton elegido. -1 = que la ficha elija (el maximo que salga).
var _cant: int = -1
# De QUE monton es esa cantidad. Sin esto se arrastraba: elegias 2 en un monton, pulsabas otro que
# daba para 5 y la ficha seguia diciendo 2 (visto en captura, al pasar de Curtir a Correas).
var _cant_de: String = ""


func _init(armazon) -> void:
	t = armazon


# ============================================================
#  PINTAR
# ============================================================

func build(modo: int) -> void:
	var todos: Array = _recoger(modo)
	# EL FILTRO POR TIER, en su fila encima de la rejilla. Solo sale si hay mas de un tier que
	# elegir: con una sola piel conocida, una fila de un boton no filtra nada y estorba.
	var tiers: Array = _tiers_de(todos)
	var montones: Array = todos
	if tiers.size() > 1:
		var nombres: Array = ["Todo"]
		var iconos: Array = ["todo"]
		for tier in tiers:
			nombres.append("Tier %d" % int(tier))
			iconos.append("tier_%d" % int(tier))
		var activa: int = 0 if _tier <= 0 else maxi(0, tiers.find(_tier) + 1)
		MenuScaffold._TPiezasMenu.subpestanas(t.barra_sub, nombres, iconos, activa,
			func(i: int) -> void: _on_tier(0 if i == 0 else int(tiers[i - 1])))
		if _tier > 0:
			montones = []
			for m in todos:
				if int(m["tier"]) == _tier:
					montones.append(m)
			t.titulo_seccion("%s  ·  Tier %d" % [t.TABS[t._tab], _tier])
	else:
		_tier = 0
	t.stacks = montones
	# Arrancar en el primer monton QUE DE PARA ALGO, no en el primero a secas: los montones van por
	# calidad (puro delante, como en el baul) y con un solo puro la pantalla abria en un "dan para 0"
	# con el boton apagado, que parece que la peleteria esta rota.
	# Solo mientras NO hayas elegido tu (ver taller_menu.sel_elegida): si pinchas uno que no da para
	# nada, se queda ese.
	if not t.sel_elegida:
		t.sel = _primero_util(montones)
	t.contador(_contador(modo, montones))
	var piezas: Array = []
	for m in montones:
		# EL DIBUJO ES LO QUE VA A SALIR, no la piel que metes (lo pidio el usuario): esta pantalla
		# es para fabricar, y lo que buscas con el ojo es el cuero (o la correa) que quieres tener.
		# De que sale y cuanto llevas lo dicen el pie, el tooltip y la ficha.
		# Los nombres salen del MaterialData ('mat' / 'destino') y NO de los MaterialItem que se
		# pintan: castear un MaterialItem a MaterialData da null, no el data de dentro.
		# La CALIDAD va escrita en la esquina y no solo en el color: la rejilla tiene hasta cuatro
		# montones del mismo material, uno por calidad, y son operaciones distintas -- pulsar el que
		# no era gasta del bueno.
		piezas.append(t.pieza_refino(m["sale"], int(m["cal"]), int(m["tengo"]), int(m["por_uno"]),
			"%s (%s)  ·  de %s  ·  tienes %d" % [(m["destino"] as MaterialData).nombre,
				t.cal_txt(int(m["cal"])), (m["mat"] as MaterialData).nombre, int(m["tengo"])]))
	t.grid_detail(piezas, func(vb: VBoxContainer) -> void: _ficha(vb, modo), _vacio(modo))


# El contador de arriba: cuanto material de esta pestaña tienes en total. No es del monton elegido
# (eso va en la ficha): es el estado del almacen, que es lo que decide si bajas a por mas.
func _contador(modo: int, montones: Array) -> String:
	var total: int = 0
	for m in montones:
		total += int(m["tengo"])
	if total <= 0:
		return ""
	var que: String = "cueros curtidos"
	match modo:
		Modo.CURTIR: que = "pieles"
		Modo.HILAR: que = "plantas"
	return "%d %s" % [total, que]


# El primer monton que da para al menos una pieza, o 0 si ninguno (entonces se queda el primero y la
# ficha ya explica que no llega).
func _primero_util(montones: Array) -> int:
	for i in montones.size():
		var m: Dictionary = montones[i]
		if int(m["tengo"]) / maxi(1, int(m["por_uno"])) > 0:
			return i
	return 0


func _vacio(modo: int) -> String:
	if modo == Modo.HILAR:
		return "No tienes plantas guardadas en el hogar. Se recogen con la hoz en la mazmorra."
	if modo != Modo.CURTIR:
		return "No tienes cuero curtido. Cúrtelo primero en la pestaña Curtir."
	return "No tienes pieles guardadas en el hogar. Las sueltan los bichos con pelo; guárdalas al volver."


# ============================================================
#  QUE HAY PARA REFINAR
#  Un monton por material y calidad: {modelo, cal, tengo, destino, por_uno, tier}
# ============================================================

func _recoger(modo: int) -> Array:
	var out: Array = []
	# CURTIR: una piel por sub-tier (las que conoces). CORREAS: el curtido BASE de cada tier, que es
	# el que hace de tela -- cada tier de mochila pide la correa de SU tier, asi que subir de tier no
	# sale gratis por dos de los tres ingredientes.
	# CUERDAS: cada curtido que conoces, de cualquier banda (de cada uno sale la cuerda de su banda, que es
	# la que piden las mejoras del arco y la ballesta).
	var origenes: Array = []
	match modo:
		Modo.CORREAS:
			for c in Game.materiales_taller.correas_forja():
				var tier: int = int((c as MaterialData).tier)
				var cuero: MaterialData = Game.materiales_taller.cuero_de_tier(tier)
				if cuero != null:
					origenes.append(cuero)
		Modo.CUERDAS:
			origenes = Game.materiales_taller.curtidos_para_cuerda()
		Modo.HILAR:
			origenes = Game.materiales_taller.plantas_hilables_conocidas()
		_:
			origenes = Game.materiales_taller.cueros_crudos_conocidos()

	var por_uno: int = Forge.CUERO_POR_CURTIDO
	match modo:
		Modo.CORREAS: por_uno = Forge.CUERO_POR_CORREA
		Modo.CUERDAS: por_uno = Forge.CUERO_POR_CUERDA
		Modo.HILAR: por_uno = Forge.PLANTA_POR_TELA
	for o in origenes:
		var origen: MaterialData = o as MaterialData
		if origen == null:
			continue
		var destino: MaterialData = Game.materiales_taller.curtido_de(origen)
		match modo:
			Modo.CORREAS: destino = Game.materiales_taller.correa_de_tier(int(origen.tier))
			Modo.CUERDAS: destino = Game.materiales_taller.cuerda_de(origen)
			Modo.HILAR: destino = Game.materiales_taller.tela_de(origen)
		if destino == null:
			continue
		# LO DESBLOQUEADO SALE SIEMPRE (lo pidio el usuario): sin nada de esa piel queda una celda
		# Normal a x0, para que se vea que existe y que falta material.
		for par in t.montones_o_vacio(origen):
			var cal: int = int(par[0])
			var tengo: int = int(par[1])
			out.append({
				# 'sale' es lo que se pinta en la celda (lo que vas a crear) y 'modelo' lo que
				# gastas: los dos se necesitan, y los dos con la MISMA calidad -- el refinado no
				# mezcla, asi que de un monton intacto sale un curtido intacto.
				"sale": MaterialItem.crear(destino, int(cal)),
				"modelo": MaterialItem.crear(origen, int(cal)),
				"mat": origen, "cal": int(cal), "tengo": tengo,
				"destino": destino, "por_uno": por_uno, "tier": int(origen.tier),
			})
	return out


# Los tiers que hay entre los montones, de menor a mayor.
func _tiers_de(montones: Array) -> Array:
	var vistos: Dictionary = {}
	for m in montones:
		vistos[int(m["tier"])] = true
	var out: Array = vistos.keys()
	out.sort()
	return out


func _on_tier(tier: int) -> void:
	if tier == _tier:
		return
	_tier = tier
	t.cambiar_pantalla()


# ============================================================
#  LA FICHA
# ============================================================

func _ficha(vb: VBoxContainer, modo: int) -> void:
	var s: Dictionary = t.stacks[t.sel]
	var origen: MaterialData = s["mat"]
	var destino: MaterialData = s["destino"]
	var por_uno: int = int(s["por_uno"])
	var tengo: int = int(s["tengo"])
	var salen: int = tengo / maxi(1, por_uno)

	# LO QUE SALE, con su banner: es la pregunta de esta pantalla, no lo que metes (que ya lo estas
	# viendo marcado en la rejilla).
	MenuScaffold.titulo_item(vb, "%s (%s)" % [destino.nombre, t.cal_txt(int(s["cal"]))],
		IconoItem.color_escala(destino))
	MenuScaffold._TPastillasModal.banner_item(vb, MaterialItem.crear(destino, int(s["cal"])), "",
		"Tier %d" % int(destino.tier))
	vb.add_child(HSeparator.new())
	t.row(vb, "De", "%s (%s)" % [origen.nombre, t.cal_txt(int(s["cal"]))])
	t.row(vb, "Hacen falta", "%d por cada uno" % por_uno)
	t.row(vb, "Tienes", "%d  ·  dan para %d" % [tengo, salen], t.VERDE if salen > 0 else t.ROJO)
	_en_el_almacen(vb, destino)
	match modo:
		Modo.CORREAS:
			t.note(vb, "Son los tirantes de la mochila: sin ellas, un fardo de cuero es un fardo de cuero. Cada tier de mochila pide la correa de SU tier.")
		Modo.CUERDAS:
			t.note(vb, "La cuerda del arco y la ballesta. Con la del cuero base se fabrican; las de los cueros mejores son las que piden sus mejoras.")
		Modo.HILAR:
			t.note(vb, "La tela de la armadura de los magos: poca Defensa física y mucha Defensa mágica. Con la tela base se cose; las de las plantas mejores son las que piden sus mejoras.")
		_:
			t.note(vb, "Las calidades no se mezclan: juntando pieles rotas no sale una buena. Solo la Peletería puede regalarte un escalón.")

	_pie(modo, s, salen)


# LO QUE YA TIENES DE ESO, en celdas y no en una linea de texto. Ocupa el hueco que quedaba entre la
# ficha y el pie, y de paso contesta la pregunta que uno se hace antes de curtir otra tanda: cuanto
# llevo ya, y de que calidad. Una fila "En el almacen: 9 cuero simple" no dice de que calidad son.
func _en_el_almacen(vb: VBoxContainer, destino: MaterialData) -> void:
	var hay: Array = []
	for cal in t.CALIDADES:
		var n: int = Game.mejora.items_calidad_en_hogar(destino, int(cal))
		if n > 0:
			hay.append({"cal": int(cal), "n": n})
	vb.add_child(HSeparator.new())
	MenuScaffold.titulo(vb, "YA TIENES", 13)
	if hay.is_empty():
		t.note(vb, preload("res://scripts/ui/taller/ninguno.gd").frase(destino.nombre))
		return
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	vb.add_child(fila)
	for h in hay:
		MenuScaffold._TPastillasModal.celda_suelta(fila, MaterialItem.crear(destino, int(h["cal"])),
			LADO_CELDA_ALMACEN, "x%d" % int(h["n"]), t.cal_txt(int(h["cal"])))


# El pie fijo: cuantas tandas y el boton. Fuera del scroll de la ficha, siempre a la vista.
func _pie(modo: int, s: Dictionary, salen: int) -> void:
	var vb: VBoxContainer = t.acciones()
	vb.add_child(HSeparator.new())
	# Monton nuevo: se arranca en UNO, no en el maximo. Arrancaba al maximo ("es lo que se quiere casi
	# siempre") y el usuario lo corto: entras, das al boton y te has fundido las cuarenta pieles sin
	# haber elegido nada. Lo que se selecciona solo se selecciona hacia arriba (misma regla que
	# fila_refino, que arranca en 0).
	var clave: String = "%s|%d" % [String((s["mat"] as MaterialData).id), int(s["cal"])]
	if clave != _cant_de or _cant < 1 or _cant > maxi(1, salen):
		_cant = 1
		_cant_de = clave
	var total := Label.new()
	total.add_theme_font_size_override("font_size", 15)
	var refrescar := func(n: int) -> void:
		total.text = "Salen %d  ·  gastas %d" % [n, n * int(s["por_uno"])]
		total.add_theme_color_override("font_color", t.AMBAR)

	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var k := Label.new()
	k.text = "Cantidad"
	k.custom_minimum_size = Vector2(90, 0)
	k.add_theme_color_override("font_color", Color(0.7, 0.8, 0.95))
	fila.add_child(k)
	# El numero vale AL ESCRIBIR, sin Enter (ver MenuScaffold._TRejillas.stepper): el total se reescribe en
	# sitio, sin rehacer el panel, que es la trampa que avisa el propio stepper.
	MenuScaffold._TRejillas.stepper(fila, _cant, 1, maxi(1, salen),
		func(n: int) -> void:
			_cant = n
			refrescar.call(n),
		func(n: int) -> void:
			_cant = n
			refrescar.call(n))
	vb.add_child(fila)
	refrescar.call(_cant)
	vb.add_child(total)

	var boton: String = ["Curtir", "Hacer correas", "Trenzar cuerdas", "Hilar"][modo]
	MenuScaffold._TPastillasModal.pastilla(vb, boton, func() -> void: _refinar(modo, s), true, salen > 0).set_meta(&"sonido_menu", "")


func _refinar(modo: int, s: Dictionary) -> void:
	var veces: int = clampi(_cant, 1, maxi(1, int(s["tengo"]) / maxi(1, int(s["por_uno"]))))
	var n: int = 0
	match modo:
		Modo.CORREAS: n = await Net.ficha.hacer("materiales_taller.hacer_correa", [int(s["cal"]), veces, int(s["tier"])])
		Modo.CUERDAS: n = await Net.ficha.hacer("materiales_taller.hacer_cuerda", [s["mat"] as MaterialData, int(s["cal"]), veces])
		Modo.HILAR: n = await Net.ficha.hacer("materiales_taller.hilar", [int(s["cal"]), veces, s["mat"] as MaterialData])
		_: n = await Net.ficha.hacer("materiales_taller.curtir", [int(s["cal"]), veces, s["mat"] as MaterialData])
	if not is_instance_valid(t) or not t.is_inside_tree():   # se cerro mientras contestaba la sala: ya esta hecho
		return
	if n > 0:
		t.decir("")
		AnimSalida.lanzar(t._root, s["sale"], n, "Calidad: %s" % t.cal_txt(int(s["cal"])).to_lower(),
			"taller_prep_coser", "taller_cae_cuero")   # lo que sale (15/12)
	else:
		t.decir(Net.ficha.motivo() if Net.ficha.motivo() != "" else "No te llega el material.", false)
	# El montón se ha encogido (o ha desaparecido): la cantidad vuelve a salir del nuevo máximo.
	_cant = -1
	t.rebuild()
