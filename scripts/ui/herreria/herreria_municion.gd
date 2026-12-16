# ============================================================
#  herreria_municion.gd
#  LA FICHA DE HACER FLECHAS Y VIROTES (16/12/2026): una sola carta por metal, porque la municion no tiene estado. El
#  estado se elige en los LINGOTES, con los mismos contadores que la forja (herreria_forjar.ingrediente / fila_autos).
#  La llama herreria_refinar.gd.
# ============================================================
extends RefCounted

const _Forjar = preload("res://scripts/ui/herreria/herreria_forjar.gd")
const _Taller = preload("res://scripts/core/game/municion_taller.gd")
const _Ninguno = preload("res://scripts/ui/taller/ninguno.gd")

var r = null                 # herreria_refinar.gd
var _sel: Dictionary = {}    # {calidad: cuantos lingotes}
var _de: String = ""         # de que metal y arma es la seleccion
var _tandas: int = 1         # la Cantidad de los botones Auto


func _init(refinar) -> void:
	r = refinar


# Un monton por METAL: {sale, mat, cal, tengo (en unidades), destino, por_uno, tier, lingotes}
static func montones(pares: Array) -> Array:
	var out: Array = []
	for par in pares:
		var origen: MaterialData = par[0]
		var destino: MaterialData = par[1]
		if origen == null or destino == null:
			continue
		var todo: Dictionary = _todo(origen)
		var lingotes: int = 0
		for cal in todo:
			lingotes += int(todo[cal])
		out.append({"sale": MaterialItem.crear(destino), "mat": origen, "cal": int(MaterialItem.Calidad.NORMAL),
			"tengo": Game.forja.uds_seleccion(todo), "destino": destino, "por_uno": Forge.LINGOTE_UDS_POR_TANDA,
			"tier": int(origen.tier), "lingotes": lingotes})
	return out


static func _todo(mat: MaterialData) -> Dictionary:
	var out: Dictionary = {}
	for cal in _Taller.ORDEN:
		var n: int = Game.mejora.disponible_calidad_en_hogar(mat, int(cal))
		if n > 0:
			out[int(cal)] = n
	return out


func ficha(vb: VBoxContainer, que: int) -> void:
	var t = r.t
	var s: Dictionary = t.stacks[t.sel]
	var lingote: MaterialData = s["mat"]
	var mun: MunicionData = s["destino"]
	var por_tanda: int = int(Forge.MUNICION_POR_TANDA.get(mun.arma, 10))
	var tab: MaterialData = Game.materiales_taller.tablon_para_municion(lingote)
	var tablones: int = Game.materiales_taller.tablones_para_municion(lingote)
	var clave: String = "%d|%s" % [que, String(lingote.id)]
	if clave != _de:
		_de = clave
		_tandas = 1
		_sel = _Forjar.auto_sel(t, lingote, Forge.LINGOTE_UDS_POR_TANDA, false)
	else:
		_sel = _Taller.limpiar(lingote, _sel)
	var tandas: int = _Taller.tandas_de(lingote, _sel)

	MenuScaffold.titulo_item(vb, mun.nombre, IconoItem.color_escala(mun))
	MenuScaffold._TPastillasModal.banner_item(vb, s["sale"], "", "Tier %d" % int(mun.tier))
	vb.add_child(HSeparator.new())
	t.row(vb, "Daño", "+%d %% por disparo" % roundi(mun.dano_bonus * 100.0))
	t.row(vb, "Salen", "%d por tanda" % por_tanda)
	t.row(vb, "Cada tanda", "%d unidades de lingote y %d tablón" % [Forge.LINGOTE_UDS_POR_TANDA, Forge.TABLON_POR_TANDA])
	t.row(vb, tab.nombre if tab else "Tablón", "tienes %d" % tablones, t.VERDE if tablones > 0 else t.ROJO)
	vb.add_child(HSeparator.new())
	_ingrediente(vb, lingote, maxi(1, tandas) * Forge.LINGOTE_UDS_POR_TANDA)
	vb.add_child(HSeparator.new())
	MenuScaffold.titulo(vb, "YA TIENES", 13)
	var hay: int = Game.mejora.items_calidad_en_hogar(mun, int(MaterialItem.Calidad.NORMAL))
	if hay > 0:
		var fila := HBoxContainer.new()
		vb.add_child(fila)
		MenuScaffold._TPastillasModal.celda_suelta(fila, s["sale"], 64.0, "x%d" % hay)
	else:
		t.note(vb, _Ninguno.frase(mun.nombre))
	t.note(vb, "Se ponen con la habilidad Cargar. Cuanto mejor el metal, más daño infligen y menos se rompen al clavarse; "
		+ "las que no se rompen se pueden recoger tras la pelea.")
	_pie(que, lingote, mun, tandas, por_tanda)


# La celda del lingote y un contador por estado (la misma pieza que la forja).
func _ingrediente(vb: VBoxContainer, lingote: MaterialData, necesita: int) -> void:
	_Forjar.ingrediente(r.t, vb, lingote, _sel, necesita, r.t.rebuild, _Taller.piezas_de_sobra)


func _pie(que: int, lingote: MaterialData, mun: MunicionData, tandas: int, por_tanda: int) -> void:
	var t = r.t
	var vb: VBoxContainer = t.acciones()
	vb.add_child(HSeparator.new())
	_Forjar.fila_autos(vb, _tandas,
		func(n: int) -> void: _tandas = maxi(1, n),
		func(mejor: bool) -> void:
			_sel = _Forjar.auto_sel(t, lingote, _tandas * Forge.LINGOTE_UDS_POR_TANDA, mejor)
			t.rebuild(),
		func() -> void:
			_sel = {}
			t.rebuild())
	var total := Label.new()
	total.add_theme_font_size_override("font_size", 15)
	total.text = "Salen %d  ·  %d tanda%s" % [tandas * por_tanda, tandas, "" if tandas == 1 else "s"]
	total.add_theme_color_override("font_color", t.AMBAR)
	vb.add_child(total)
	MenuScaffold._TPastillasModal.pastilla(vb, r._verbo(que), func() -> void: _hacer(que, lingote, mun, por_tanda), true,
		tandas > 0).set_meta(&"sonido_menu", "")


func _hacer(que: int, lingote: MaterialData, mun: MunicionData, por_tanda: int) -> void:
	var t = r.t
	var n: int = await Net.ficha.hacer("materiales_taller.fabricar_municion", [lingote, _sel.duplicate(), mun.arma])
	if not is_instance_valid(t) or not t.is_inside_tree():   # se cerro mientras contestaba la sala: ya esta hecho
		return
	if n > 0:
		t.decir("")
		r.AnimSalida.lanzar(t._root, MaterialItem.crear(mun), n * por_tanda, "", String(r.PREPARA.get(que, "taller_prep_serrar")),
			String(r.CAE.get(que, "taller_cae_madera")))
	else:
		t.decir(Net.ficha.motivo() if Net.ficha.motivo() != "" else "No te llega el material.", false)
	_de = ""   # la seleccion vuelve a empezar en una tanda
	t.rebuild()
