# ============================================================
#  herreria_refinar.gd  --  los REFINADOS de la herreria y la carpinteria (ver forge_menu.gd, el
#  armazon). Es la misma pantalla que CURTIR en la peleteria (peleteria_refinar.gd) con otro material:
#    - FUNDIR:    N minerales de la misma calidad  -> 1 lingote de esa calidad.
#    - CHAPAS:    N lingotes                       -> 1 chapa (lo que pide la armadura).
#    - HEBILLAS:  N lingotes                       -> 1 juego de hebillas (mochilas y armadura de cuero).
#    - TABLONES:  N maderas                        -> 1 tablon (el mango de las armas).
#    - CARBONERA: N maderas                        -> 1 carbon (el combustible del farolillo).
#    - FLECHAS / VIROTES (02/10): 2 unidades de lingote + 1 tablon (herreria_municion.gd) -> una tanda de municion de ese metal (carpintero).
#
#  LA REJILLA SON LOS MONTONES, uno por material Y CALIDAD, como en el baul, y la celda pinta LO QUE
#  SALE. Sustituye al selector de dos niveles (gama y veta) y a la lista de filas con su boton: con una
#  celda por monton, el material, su veta y su calidad ya estan a la vista.
#
#  Las calidades NO se mezclan (es un refinado): cada monton es una operacion aparte. Solo el oficio
#  (Herreria o Carpinteria) puede regalar un escalon.
# ============================================================
extends RefCounted

const _Municion = preload("res://scripts/ui/herreria/herreria_municion.gd")
const AnimSalida = preload("res://scripts/ui/taller/anim_salida.gd")

enum Que { FUNDIR, CHAPAS, HEBILLAS, TABLONES, CARBON, FLECHAS, VIROTES }
# A que suena hacerlo (lo que no esta aqui, se funde) y lo que sale al posarse (lo que no, es de metal).
const PREPARA := {Que.CHAPAS: "taller_prep_batir", Que.HEBILLAS: "taller_prep_batir", Que.TABLONES: "taller_prep_serrar",
	Que.FLECHAS: "taller_prep_serrar", Que.VIROTES: "taller_prep_serrar"}
const CAE := {Que.TABLONES: "taller_cae_madera", Que.CARBON: "taller_cae_madera",
	Que.FLECHAS: "taller_cae_madera", Que.VIROTES: "taller_cae_madera"}

const LADO_CELDA_ALMACEN := 64.0

var t = null   # el armazon (forge_menu.gd)
# El tier que se esta mirando. 0 = todos. Se recuerda entre pestañas: quien trabaja el T2 lo trabaja
# en todas.
var _tier: int = 0
# Cuantas tandas se van a hacer del monton elegido, y de QUE monton es (si no, se arrastraba al
# cambiar de celda).
var _cant: int = 1
var _cant_de: String = ""
var _municion = null   # la ficha de las flechas y los virotes (herreria_municion.gd)


func _init(armazon) -> void:
	t = armazon
	_municion = _Municion.new(self)


# ============================================================
#  PINTAR
# ============================================================

func build(que: int) -> void:
	var todos: Array = _recoger(que)
	var tiers: Array = _tiers_de(todos)
	var montones: Array = todos
	# EL FILTRO POR TIER, solo si hay mas de un tier que elegir.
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
			montones = todos.filter(func(m): return int(m["tier"]) == _tier)
			t.titulo_seccion("%s  ·  Tier %d" % [t.nombre_tab(), _tier])
	else:
		_tier = 0
	t.stacks = montones
	# Arrancar en el primer monton QUE DE PARA ALGO: abrir en un "dan para 0" con el boton apagado
	# parece que el taller esta roto.
	# Solo mientras no hayas elegido tu (ver taller_menu.sel_elegida).
	if not t.sel_elegida:
		t.sel = 0
		for i in montones.size():
			if int(montones[i]["tengo"]) / maxi(1, int(montones[i]["por_uno"])) > 0:
				t.sel = i
				break
	t.contador(_contador(que, montones))
	var piezas: Array = []
	for m in montones:
		# EL DIBUJO ES LO QUE VA A SALIR, no lo que metes. La CALIDAD va escrita en la esquina y no solo
		# en el color: hay hasta cuatro montones del mismo material y pulsar el que no era gasta del bueno.
		piezas.append(t.pieza_refino(m["sale"], int(m["cal"]), int(m["tengo"]), int(m["por_uno"]),
			"%s  ·  de %s  ·  tienes %d" % [(m["sale"] as MaterialItem).con_estado((m["destino"] as MaterialData).nombre),
				(m["mat"] as MaterialData).nombre, int(m.get("lingotes", m["tengo"]))]))
	t.grid_detail(piezas, func(vb: VBoxContainer) -> void: _municion.ficha(vb, que) if _es_municion(que) else _ficha(vb, que), _vacio(que))


func _contador(que: int, montones: Array) -> String:
	if que == Que.CARBON:
		# En la carbonera lo que importa es cuanta luz te queda, no cuanta madera hay.
		var trozos: int = Game.utiles.carbon_restante()
		return "" if trozos == 0 else "Carbón: %s de luz" % _mmss(Game.utiles.luz_total_restante() - Game.lampara_llama)
	var total: int = 0
	for m in montones:
		total += int(m.get("lingotes", m["tengo"]))
	if total <= 0:
		return ""
	match que:
		Que.FUNDIR: return "%d minerales" % total
		Que.TABLONES: return "%d maderas" % total
		_: return "%d lingotes" % total


# ¿Es una pestaña de MUNICION? Y el arma (WeaponData.Tipo) para la que es.
static func _es_municion(que: int) -> bool:
	return que == Que.FLECHAS or que == Que.VIROTES

static func _arma_de(que: int) -> int:
	return WeaponData.Tipo.BALLESTA if que == Que.VIROTES else WeaponData.Tipo.ARCO


func _vacio(que: int) -> String:
	match que:
		Que.FUNDIR: return "No tienes mineral en el hogar. Pica vetas en la mazmorra y guárdalo al volver."
		Que.CHAPAS, Que.HEBILLAS: return "No tienes lingotes. Fúndelos primero en la pestaña Fundir."
		Que.FLECHAS, Que.VIROTES: return "No tienes lingotes. Fúndelos en la herrería y tráete también tablones."
		_: return "No tienes madera en el hogar. Tala árboles y enredaderas en la mazmorra y guárdala al volver."


# ============================================================
#  QUE HAY PARA REFINAR
#  Un monton por material y calidad: {sale, mat, cal, tengo, destino, por_uno, tier}
# ============================================================

func _recoger(que: int) -> Array:
	var pares: Array = []   # [origen, destino]
	var vistos: Dictionary = {}
	match que:
		Que.TABLONES, Que.CARBON:
			for md in Game.materiales_taller.maderas_conocidas():
				var madera: MaterialData = md as MaterialData
				pares.append([madera, Game.materiales_taller.carbon_de(madera) if que == Que.CARBON else Game.materiales_taller.tablon_de(madera)])
		Que.FLECHAS, Que.VIROTES:
			# Todos los metales que conoces, con su banda: la flecha de cobre profundo pega mas que la de cobre.
			for fila in Game.materiales_taller.metales_forja_conocidos():
				var lingote: MaterialData = fila["lingote"]
				pares.append([lingote, Game.materiales_taller.municion_de(lingote, _arma_de(que))])
		_:
			for fila in Game.materiales_taller.metales_forja_conocidos():
				# HEBILLAS: solo el metal BASE de cada tier. La hebilla no tiene banda de mejora, y batirla
				# de cobre veteado seria gastar mejor metal para obtener exactamente lo mismo.
				if que == Que.HEBILLAS and int((fila["mineral"] as MaterialData).mejora_min) != 0:
					continue
				var origen: MaterialData = fila["mineral"] if que == Que.FUNDIR else fila["lingote"]
				var clave: String = {Que.FUNDIR: "lingote", Que.CHAPAS: "chapa"}.get(que, "hebillas")
				pares.append([origen, fila[clave]])
	if _es_municion(que):
		return _Municion.montones(pares)
	var por_uno: int = _por_uno(que)
	var out: Array = []
	for par in pares:
		var origen: MaterialData = par[0]
		var destino: MaterialData = par[1]
		if origen == null or destino == null or vistos.has(origen):
			continue
		vistos[origen] = true
		# Lo desbloqueado sale SIEMPRE, aunque no tengas (ver taller_menu.montones_o_vacio).
		for mc in t.montones_o_vacio(origen):
			var cal: int = int(mc[0])
			var tengo: int = int(mc[1])
			out.append({"sale": MaterialItem.crear(destino, cal), "mat": origen, "cal": cal,
				"tengo": tengo, "destino": destino, "por_uno": por_uno, "tier": int(origen.tier)})
	return out


static func _por_uno(que: int) -> int:
	match que:
		Que.CHAPAS: return Forge.LINGOTE_POR_CHAPA
		Que.HEBILLAS: return Forge.LINGOTE_POR_HEBILLAS
		Que.TABLONES: return Forge.MADERA_POR_TABLON
		Que.CARBON: return Forge.MADERA_POR_CARBON
		_: return Forge.MINERAL_POR_LINGOTE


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

func _ficha(vb: VBoxContainer, que: int) -> void:
	var s: Dictionary = t.stacks[t.sel]
	var origen: MaterialData = s["mat"]
	var destino: MaterialData = s["destino"]
	var cal: int = int(s["cal"])
	var por_uno: int = int(s["por_uno"])
	var tengo: int = int(s["tengo"])
	var salen: int = tengo / maxi(1, por_uno)

	MenuScaffold.titulo_item(vb, "%s (%s)" % [destino.nombre, t.cal_txt(cal)], IconoItem.color_escala(destino))
	MenuScaffold._TPastillasModal.banner_item(vb, MaterialItem.crear(destino, cal), "", "Tier %d" % int(destino.tier))
	vb.add_child(HSeparator.new())
	t.row(vb, "De", "%s (%s)" % [origen.nombre, t.cal_txt(cal)])
	t.row(vb, "Hacen falta", "%d por cada uno" % por_uno)
	t.row(vb, "Tienes", "%d  ·  dan para %d" % [tengo, salen], t.VERDE if salen > 0 else t.ROJO)
	if que == Que.CARBON:
		# LA DURACION ES DE ESTA CALIDAD, no la base: el mismo carbon dura mas si es intacto.
		t.row(vb, "Llama", "%s por carbón" % _mmss(Lampara.duracion_de(destino, cal)))
		_en_la_carbonera(vb)
	else:
		_en_el_almacen(vb, destino)
	t.note(vb, _nota(que, por_uno))
	_pie(que, s, salen)


func _nota(que: int, por_uno: int) -> String:
	match que:
		Que.CHAPAS:
			return "Las chapas son lo que pide la armadura; el arma se golpea del lingote directamente."
		Que.HEBILLAS:
			return "Salen caras en metal (son muchos herrajes pequeños). Sujetan una mochila y una armadura de cuero: las dos se cosen en la peletería."
		Que.TABLONES:
			return "El tablón es el mango del arma; la madera cruda no va directa a la forja. Solo la Carpintería puede regalarte un escalón."
		Que.CARBON:
			return "Cuanto más densa la madera, más rato aguanta la brasa. El carbón no va al almacén: va con el farolillo, y no pesa."
		_:
			return "%d minerales de la misma calidad dan un lingote de esa calidad: juntando dañados no sale un normal. Solo la Herrería puede regalarte un escalón." % por_uno


# LO QUE YA TIENES DE ESO, en celdas: cuanto llevo ya, y de que calidad.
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


func _en_la_carbonera(vb: VBoxContainer) -> void:
	vb.add_child(HSeparator.new())
	MenuScaffold.titulo(vb, "EN LA CARBONERA", 13)
	var trozos: int = Game.utiles.carbon_restante()
	if trozos == 0:
		t.note(vb, "No te queda carbón.")
		return
	t.row(vb, "Llevas", "%d trozos  ·  %s de luz en total" % [
		trozos, _mmss(Game.utiles.luz_total_restante() - Game.lampara_llama)])


# Segundos como "m:ss": los escalones del carbon son de 30 s y en minutos a secas no se verian.
static func _mmss(seg: float) -> String:
	var s: int = int(round(seg))
	return "%d:%02d" % [s / 60, s % 60]


# El pie fijo: cuantas tandas y el boton. Arranca en UNO, nunca en el maximo.
func _pie(que: int, s: Dictionary, salen: int) -> void:
	var vb: VBoxContainer = t.acciones()
	vb.add_child(HSeparator.new())
	var clave: String = "%d|%s|%d" % [que, String((s["mat"] as MaterialData).id), int(s["cal"])]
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
	# El numero vale AL ESCRIBIR (ver MenuScaffold._TRejillas.stepper): el total se reescribe en sitio.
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
	MenuScaffold._TPastillasModal.pastilla(vb, _verbo(que), func() -> void: refinar(que, s), true, salen > 0).set_meta(&"sonido_menu", "")


static func _verbo(que: int) -> String:
	match que:
		Que.FLECHAS: return "Hacer flechas"
		Que.VIROTES: return "Hacer virotes"
		Que.CHAPAS: return "Batir chapas"
		Que.HEBILLAS: return "Hacer hebillas"
		Que.TABLONES: return "Aserrar"
		Que.CARBON: return "Quemar"
		_: return "Fundir"


func refinar(que: int, s: Dictionary) -> void:
	var veces: int = clampi(_cant, 1, maxi(1, int(s["tengo"]) / maxi(1, int(s["por_uno"]))))
	var origen: MaterialData = s["mat"]
	var cal: int = int(s["cal"])
	var n: int = 0
	match que:
		Que.CHAPAS: n = await Net.ficha.hacer("materiales_taller.batir_chapa", [origen, cal, veces])
		Que.HEBILLAS: n = await Net.ficha.hacer("materiales_taller.hacer_hebillas", [origen, cal, veces])
		Que.TABLONES: n = await Net.ficha.hacer("materiales_taller.aserrar", [origen, cal, veces])
		Que.CARBON: n = await Net.ficha.hacer("materiales_taller.carbonizar", [origen, cal, veces])
		_: n = await Net.ficha.hacer("materiales_taller.fundir", [origen, cal, veces])
	if not is_instance_valid(t) or not t.is_inside_tree():   # se cerro mientras contestaba la sala: ya esta hecho
		return
	if n > 0:
		t.decir("")
		AnimSalida.lanzar(t._root, s["sale"], n, "Calidad: %s" % t.cal_txt(cal).to_lower(),
			String(PREPARA.get(que, "taller_prep_fundir")), String(CAE.get(que, "taller_cae_metal")))   # lo que sale (15/12)
	else:
		t.decir(Net.ficha.motivo() if Net.ficha.motivo() != "" else "No te llega el material.", false)
	# El montón se ha encogido (o ha desaparecido): la cantidad vuelve a 1.
	_cant = 1
	t.rebuild()
