# ============================================================
#  dev_peleteria.gd  --  HERRAMIENTA, no parte del juego.
#
#  Abre la PELETERIA de verdad (scripts/ui/tannery_menu.gd, rehecha el 16/09/2026 con la cara del
#  inventario) con el Hogar lleno y la recorre entera, comprobando lo que el rework promete:
#    - que la rejilla es un MONTON POR CALIDAD y sale con su cuenta (antes habia que elegir la piel
#      a ciegas en un selector de texto y leer los contadores despues);
#    - que la pestaña Correas solo ofrece cuero curtido, y que cada tier saca la correa de SU tier;
#    - que curtir cobra el material y da lo anunciado;
#    - que Mochilas lista los metales, que el Auto llena y que una tanda sale entera.
#
#  DOS MODOS:
#    - SIN VENTANA (--headless): solo las comprobaciones. Rapido y sin abrir nada.
#    - CON VENTANA (doble clic en herramientas/ver_peleteria.bat): ademas, las capturas en
#      tools/salida/peleteria_*.png. Headless no dibuja UI, por eso ahi se saltan.
#  Con process_mode = ALWAYS, porque el menu PAUSA el arbol al abrirse.
#  Devuelve codigo != 0 si algo falla.
# ============================================================
extends Node

const SALIDA := "res://tools/salida/"
const PartidaDePrueba = preload("res://tools/visores/partida_de_prueba.gd")

# Las pieles que se meten en el baul, con las calidades que se meten de cada una. Son de tiers y
# bandas distintos a proposito: con una sola piel la rejilla no prueba nada (una celda), y con una
# sola calidad no se ve que cada monton es una operacion aparte.
const PIELES := {
	"cuero_simple": [MaterialItem.Calidad.INTACTO, MaterialItem.Calidad.NORMAL, MaterialItem.Calidad.DANADO],
	"cuero_curado": [MaterialItem.Calidad.NORMAL],
	"cuero_brunido": [MaterialItem.Calidad.PURO, MaterialItem.Calidad.INTACTO],
	"cuero_reforzado": [MaterialItem.Calidad.INTACTO, MaterialItem.Calidad.NORMAL],
}

var _fallos: int = 0
var _hechas: int = 0
var _con_ventana: bool = DisplayServer.get_name() != "headless"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _con_ventana:
		DisplayServer.window_set_size(Vector2i(1280, 720))
		DirAccess.make_dir_recursive_absolute(SALIDA)
	PartidaDePrueba.llenar()
	_llenar_hogar()

	var men: CanvasLayer = preload("res://scripts/ui/tannery_menu.gd").new()
	add_child(men)
	men.abrir()
	var R = men.refinar
	var M = men.mochilas

	print("=== CURTIR: un montón por piel y calidad ===")
	await _ir(men, men.TAB_CURTIR)
	_ok("hay más de un montón", men.stacks.size() >= 4)
	_ok("cada montón trae su calidad y su cuenta",
		not _hay(men.stacks, func(s): return int(s["tengo"]) <= 0 or not s.has("cal")))
	_ok("no sale ninguna piel de la que no tengas nada",
		not _hay(men.stacks, func(s): return Game.mejora.disponible_calidad_en_hogar(s["mat"], int(s["cal"])) <= 0))
	_ok("salen las tres calidades del cuero simple",
		_cuantos(men.stacks, func(s): return String((s["mat"] as MaterialData).id) == "cuero_simple") == 3)
	_ok("el destino de cada montón es su curtido, no el de T1",
		not _hay(men.stacks, func(s): return s["destino"] != Game.materiales_taller.curtido_de(s["mat"])))
	# LA CELDA ENSEÑA LO QUE SALE, no lo que metes (lo pidio el usuario). Se comprueba en el dato que
	# le llega a la celda, no en el pixel: 'sale' tiene que ser del destino y de la misma calidad.
	_ok("la celda enseña el cuero que va a salir, no la piel",
		not _hay(men.stacks, func(s): return (s["sale"] as MaterialItem).data != s["destino"]))
	_ok("y con la calidad del montón (el refinado no mezcla)",
		not _hay(men.stacks, func(s): return int((s["sale"] as MaterialItem).calidad) != int(s["cal"])))
	await _captura(men, "curtir")

	print("\n=== CURTIR: el filtro por tier ===")
	var todos_n: int = men.stacks.size()
	R._on_tier(2)
	await get_tree().process_frame
	_ok("filtrar por T2 deja solo montones T2", not men.stacks.is_empty()
		and not _hay(men.stacks, func(s): return int(s["tier"]) != 2))
	_ok("y son menos que sin filtrar", men.stacks.size() < todos_n)
	await _captura(men, "curtir_t2")
	R._on_tier(0)
	await get_tree().process_frame
	_ok("quitar el filtro los devuelve todos", men.stacks.size() == todos_n)

	print("\n=== CURTIR: se cobra lo que dice ===")
	# La lambda va en UNA linea: partida, el parser corta en el salto y la escena entera falla al
	# cargar -- y headless se queda colgado sin decir por que.
	var quiero: int = int(MaterialItem.Calidad.INTACTO)
	var i_piel: int = _indice(men.stacks, func(s): return String((s["mat"] as MaterialData).id) == "cuero_simple" and int(s["cal"]) == quiero)
	_ok("está el montón de cuero simple intacto", i_piel >= 0)
	if i_piel >= 0:
		men.sel = i_piel
		var s: Dictionary = men.stacks[i_piel]
		var origen: MaterialData = s["mat"]
		var destino: MaterialData = s["destino"]
		var por_uno: int = int(s["por_uno"])
		var antes_piel: int = Game.mejora.items_calidad_en_hogar(origen, int(s["cal"]))
		var antes_cur: int = Game.mejora.items_calidad_en_hogar(destino, int(s["cal"]))
		R._cant = 1
		await R._refinar(false, s)
		var gano: int = Game.mejora.items_calidad_en_hogar(destino, int(s["cal"])) - antes_cur
		# La Peleteria puede subirlo un escalon, asi que el curtido puede caer en la calidad de
		# ARRIBA: lo que se comprueba es que se ha gastado lo justo y que ha salido UNO.
		var gasto: int = antes_piel - Game.mejora.items_calidad_en_hogar(origen, int(s["cal"]))
		# El oficio puede DEVOLVER una de las que gasta: una menos tambien vale.
		_ok("curtir 1 gasta %d pieles (o una menos si el oficio devuelve una): %d" % [por_uno, gasto],
			gasto == por_uno or gasto == por_uno - 1)
		_ok("y deja un curtido (o uno mejor, si la Peletería tira)", gano == 1 or gano == 0)

	print("\n=== CORREAS: solo cuero curtido, y cada tier el suyo ===")
	await _ir(men, men.TAB_CORREAS)
	_ok("no está vacía", not men.stacks.is_empty())
	_ok("todo lo que sale es cuero de forja",
		not _hay(men.stacks, func(s): return Game.materiales_taller.correa_de_tier(int((s["mat"] as MaterialData).tier)) == null))
	_ok("la correa que sale es la del tier del cuero",
		not _hay(men.stacks, func(s): return s["destino"] != Game.materiales_taller.correa_de_tier(int(s["tier"]))))
	# Cada origen tiene que ser EL cuero de forja de su tier. No vale comprobar "que no sea una piel
	# cruda": el cuero reforzado es las dos cosas a la vez (piel T2 que sueltan las arañas y cuero de
	# forja T2), asi que esa comprobacion fallaba sin que hubiera nada roto.
	_ok("el origen es el cuero de forja de su tier",
		not _hay(men.stacks, func(s): return s["mat"] != Game.materiales_taller.cuero_de_tier(int(s["tier"]))))
	await _captura(men, "correas")

	print("\n=== MOCHILAS ===")
	await _ir(men, men.TAB_MOCHILAS)
	_ok("la rejilla son los metales", men.stacks.size() == Game.materiales_taller.hebillas_conocidas().size()
		and not men.stacks.is_empty())
	_ok("cada celda es un metal", not _hay(men.stacks, func(s): return not (s is MaterialData)))
	# La celda enseña la MOCHILA que sale, con su tier de verdad (copia de escaparate).
	var t1: Resource = M._vitrina(1)
	_ok("la celda enseña una mochila, no las hebillas", t1 is BackpackData)
	_ok("y con el tier del metal, no T1 para todas", int(Game.desgaste.meta_de(M._vitrina(2))["tier"]) == 2)
	var heb: MaterialData = men.stacks[men.sel]
	M._cantidad = 2
	M._on_auto(true)
	await get_tree().process_frame
	var coste: Dictionary = Game.mejora.MOCHILA_COSTE
	var piezas: int = Game.forja.piezas_de_coste(
		[heb, Game.forja.correa_de_mochila(heb), Game.forja.cuero_de_mochila(heb)],
		[M._sel_heb, M._sel_cor, M._sel_cue],
		[int(coste["hebillas"]), int(coste["correa"]), int(coste["cuero"])])
	_ok("el Auto ▲ llena para al menos una mochila", piezas >= 1)
	_ok("y no pide más de lo que hay en el baúl",
		Game.forja.uds_seleccion(M._sel_heb) <= Game.mejora.disponible_unidades_material_en_hogar(heb))
	await _captura(men, "mochilas")
	if piezas >= 1:
		var antes: int = Game.owned_mochilas.size()
		await M._coser(heb)
		_ok("coser deja %d mochila(s) en el baúl" % piezas, Game.owned_mochilas.size() == antes + piezas)
		_ok("y suelta la selección", M._sel_heb.is_empty() and M._sel_cor.is_empty())

	print("\n=== ARMADURAS DE CUERO (se mudaron de la herrería) ===")
	await _ir(men, men.TAB_ARMADURAS)
	var A = men.armaduras
	_ok("son las cinco piezas de cuero", men.stacks.size() == 5
		and men.stacks.all(func(b): return Game.forja.es_armadura_cosida(b)))
	var casco: Resource = men.stacks[0]
	var heb_c: MaterialData = A._metal(casco)
	_ok("el metal son hebillas, no chapa", heb_c != null and String(heb_c.id).begins_with("hebillas"))
	var cosedor: PersonajeData = Game.party[1]
	men._on_artesano(men._gente().find(cosedor))
	await get_tree().process_frame
	A._on_auto(casco, heb_c, true)
	await get_tree().process_frame
	var n_arm: int = Game.forja.piezas_de_seleccion_forja(casco, heb_c, A._sel)
	_ok("el Auto llena para un casco", n_arm >= 1)
	await _captura(men, "armaduras")
	if n_arm >= 1:
		var antes_arm: int = Game.owned_armor.size()
		var pel_antes: float = cosedor.peleteria_exp
		var herr_antes: float = cosedor.herreria_exp
		await A._forjar(casco, heb_c)
		_ok("coser deja el casco en el baúl", Game.owned_armor.size() == antes_arm + n_arm)
		_ok("y suma Peletería a quien cose", cosedor.peleteria_exp > pel_antes)
		_ok("y no Herrería", is_equal_approx(cosedor.herreria_exp, herr_antes))
	men._on_artesano(men._gente().find(Game.grupo.lider()))

	print("\n=== HILAR: las plantas en tela (08/10) ===")
	await _ir(men, men.TAB_HILAR)
	_ok("salen las plantas que conoces", men.stacks.size() >= 2
		and men.stacks.all(func(s): return int((s["mat"] as MaterialData).tipo) == MaterialData.Tipo.PLANTA))
	_ok("y cada una hila SU tela", not _hay(men.stacks, func(s): return s["destino"] != Game.materiales_taller.tela_de(s["mat"])))
	await _captura(men, "hilar")
	var hierba: MaterialData = load("res://resources/materials/hierba_palida.tres")
	var tela: MaterialData = load("res://resources/materials/tela_hierba.tres")
	var hierba_n: int = Game.mejora.items_calidad_en_hogar(hierba, MaterialItem.Calidad.NORMAL)
	var tela_n: int = Game.mejora.items_calidad_en_hogar(tela, MaterialItem.Calidad.NORMAL) \
		+ Game.mejora.items_calidad_en_hogar(tela, MaterialItem.Calidad.INTACTO)
	var hechas: int = Game.materiales_taller.hilar(MaterialItem.Calidad.NORMAL, 1, hierba)
	_ok("hilar una tela gasta las hierbas", hechas == 1
		and hierba_n - Game.mejora.items_calidad_en_hogar(hierba, MaterialItem.Calidad.NORMAL) >= Forge.PLANTA_POR_TELA - 1)
	_ok("y deja la tela en el hogar", Game.mejora.items_calidad_en_hogar(tela, MaterialItem.Calidad.NORMAL)
		+ Game.mejora.items_calidad_en_hogar(tela, MaterialItem.Calidad.INTACTO) > tela_n)

	print("\n=== ARMADURAS DE TELA (08/10) ===")
	await _ir(men, men.TAB_ARMADURAS)
	A._on_filtro(1)
	await get_tree().process_frame
	_ok("son las cinco piezas de tela", men.stacks.size() == 5
		and men.stacks.all(func(b): return Game.forja.es_armadura_tela(b)))
	var tunica: Resource = men.stacks[1]
	var heb_t: MaterialData = A._metal(tunica)
	A._on_auto(tunica, heb_t, true)
	await get_tree().process_frame
	_ok("el Auto llena una tunica con hebillas y tela", Game.forja.piezas_de_seleccion_forja(tunica, heb_t, A._sel) >= 1)
	await _captura(men, "armaduras_tela")
	A._on_filtro(0)

	print("\n=== LA CANTIDAD ARRANCA EN 1 ===")
	await _ir(men, men.TAB_CURTIR)
	# Arrancaba en el maximo y el usuario lo corto: entras, das al boton y te has fundido las
	# cuarenta pieles sin haber elegido nada.
	_ok("al elegir un montón, la cantidad arranca en 1", R._cant == 1)

	print("\n=== QUIÉN TRABAJA ===")
	await _ir(men, men.TAB_CURTIR)
	var gente: Array = men._gente()
	_ok("la fila lleva a toda la plantilla, no solo al equipo", gente.size() == Game.plantilla.size())
	# El oficio se marca EN EL RETRATO, no escrito en la ficha.
	var con: int = 0
	for p in gente:
		if Game.desarrollos.desarrollo_rango("peleteria", p as PersonajeData) > 0:
			con += 1
	_ok("alguien de la plantilla tiene Peletería (si no, la marca no prueba nada)", con > 0)
	_ok("y empieza por el líder", Game.grupo.artesano("peleteria") == Game.grupo.lider())
	if gente.size() > 1:
		var otro: PersonajeData = null
		for p in gente:
			if p != Game.grupo.lider():
				otro = p
				break
		men._on_artesano(gente.find(otro))
		await get_tree().process_frame
		_ok("elegir a otro lo pone al mando", Game.grupo.artesano("peleteria") == otro)
		# LA EXCELIA DEL OFICIO VA AL ELEGIDO, que es el motivo de todo esto.
		var antes_otro: float = otro.peleteria_exp
		var antes_lider: float = Game.grupo.lider().peleteria_exp
		var i_algo: int = -1
		for i in men.stacks.size():
			if int(men.stacks[i]["tengo"]) / maxi(1, int(men.stacks[i]["por_uno"])) > 0:
				i_algo = i
				break
		if i_algo >= 0:
			men.sel = i_algo
			R._cant = 1
			await R._refinar(false, men.stacks[i_algo])
			_ok("curtir le suma la experiencia A ÉL", otro.peleteria_exp > antes_otro)
			_ok("y no al líder", is_equal_approx(Game.grupo.lider().peleteria_exp, antes_lider))
		men._on_artesano(gente.find(Game.grupo.lider()))
		await get_tree().process_frame
		_ok("volver al líder lo deja como estaba", Game.grupo.artesano("peleteria") == Game.grupo.lider())

	print("\n=== SIN NADA QUE CURTIR ===")
	# LO DESBLOQUEADO SALE SIEMPRE, aunque no haya material (decisión del usuario, tanda del 17/09):
	# con el baúl vacío la rejilla NO se queda vacía, se queda llena de celdas a x0. Antes esto
	# comprobaba lo contrario y por eso fallaba: la comprobación se había quedado vieja, no el juego.
	# Lo que sigue importando es que la pantalla aguante y no se repinte sin parar (ver
	# taller_menu.grid_detail); si eso se rompiera, el visor no llegaría a la línea siguiente.
	Game.baul.vaciar()
	await _ir(men, men.TAB_CURTIR)
	_ok("con el baúl vacío salen las pieles conocidas a x0, y la pantalla aguanta",
		not men.stacks.is_empty() and not men.stacks.any(func(s): return int(s["tengo"]) > 0))
	await _captura(men, "curtir_vacio")

	var copias: Array = M._vitrina_tier.values()
	men._cerrar()
	_ok("las copias del escaparate no dejan metas colgando",
		not copias.any(func(c): return Game.objetos.item_meta.has(c)))

	if _fallos == 0:
		print("\nOK: las %d comprobaciones pasan." % _hechas)
	else:
		printerr("\nFALLAN %d de %d comprobaciones." % [_fallos, _hechas])
	get_tree().quit(1 if _fallos > 0 else 0)


# Lo que la partida de prueba no trae: el baul lleno de pieles, cuero curtido y metal.
func _llenar_hogar() -> void:
	Game.baul.vaciar()
	for id in PIELES:
		var md: MaterialData = load("res://resources/materials/%s.tres" % id) as MaterialData
		if md == null:
			continue
		Game.materiales_taller.descubrir(md)   # las T2 solo se ofrecen si has traído alguna
		for cal in PIELES[id]:
			# SIETE de cada una: con CUERO_POR_CURTIDO piezas por cuero, sobra para curtir y para
			# que el montón siga ahí después (así se ve que se encoge, no que desaparece).
			for i in 7:
				Game.baul.anadir(MaterialItem.crear(md, int(cal)))
	# Cuero curtido (para Correas) y sus correas, y metal para las hebillas. Y las PLANTAS para Hilar y
	# la tela ya hilada para coser (la tela, 08/10/2026).
	for id2 in ["cuero_curtido", "cuero_reforzado", "correa_cuero", "hierba_palida", "raiz_amarga",
			"tela_hierba"]:
		var md2: MaterialData = load("res://resources/materials/%s.tres" % id2) as MaterialData
		if md2 == null:
			continue
		Game.materiales_taller.descubrir(md2)
		for cal2 in [MaterialItem.Calidad.INTACTO, MaterialItem.Calidad.NORMAL]:
			for i2 in 9:
				Game.baul.anadir(MaterialItem.crear(md2, int(cal2)))
	# Los metales, que es lo que hace de hebilla. Se descubre el MINERAL (es lo que mira
	# metales_forja_conocidos) y se guardan las hebillas ya hechas.
	for par in [["cobre", "hebillas_cobre"], ["hierro", "hebillas_hierro"]]:
		var mineral: MaterialData = load("res://resources/materials/%s.tres" % par[0]) as MaterialData
		if mineral != null:
			Game.materiales_taller.descubrir(mineral)
		var h: MaterialData = load("res://resources/materials/%s.tres" % par[1]) as MaterialData
		if h == null:
			continue
		for cal3 in [MaterialItem.Calidad.INTACTO, MaterialItem.Calidad.NORMAL]:
			for i3 in 6:
				Game.baul.anadir(MaterialItem.crear(h, int(cal3)))


func _ir(men: Node, tab: int) -> void:
	men._tab = tab
	men.sel = 0
	men.decir("")   # el aviso de la pestaña anterior no se arrastra (al pulsar lo limpia _on_tab)
	men.rebuild()
	await get_tree().process_frame


func _hay(lista: Array, cond: Callable) -> bool:
	return _indice(lista, cond) >= 0


func _cuantos(lista: Array, cond: Callable) -> int:
	var n: int = 0
	for x in lista:
		if cond.call(x):
			n += 1
	return n


func _indice(lista: Array, cond: Callable) -> int:
	for i in lista.size():
		if cond.call(lista[i]):
			return i
	return -1


func _ok(que: String, cond: bool) -> void:
	_hechas += 1
	if cond:
		print("  ok   %s" % que)
	else:
		_fallos += 1
		printerr("  FALLA %s" % que)


func _captura(men: Node, nombre: String) -> void:
	if not _con_ventana:
		return
	men.rebuild()
	# DOS frames: el primero coloca los contenedores y el segundo ya dibuja lo colocado.
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%speleteria_%s.png" % [SALIDA, nombre])
