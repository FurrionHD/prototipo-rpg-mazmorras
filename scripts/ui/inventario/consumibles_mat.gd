# ============================================================
# CONSUMIBLES Y MATERIALES: construir, clase, previsualizar, usar y traer del baul
# (tema de inventory_menu.gd; llega a la capa por _menu)
# ============================================================
extends RefCounted
const _Suena := preload("res://scripts/ui/inventario/sonidos_inv.gd")


var _menu   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_menu = capa


# ============================================================
#  Pestaña CONSUMIBLES
# ============================================================

func _build_consumibles() -> void:

	var todos: Array = []
	for c in Game.consumables.keys():
		var n: int = int(Game.consumables[c])
		if n > 0:
			todos.append({"modelo": c, "cantidad": n})
	_menu._stacks = _menu.filtros_inv._aplicar(todos)
	_menu._contador("%d de %d" % [_menu._stacks.size(), todos.size()])
	var piezas: Array = []
	for s in _menu._stacks:
		var cd := s["modelo"] as ConsumableData
		var n: int = int(s["cantidad"])
		piezas.append(_menu._pieza(cd, "x%d" % n, "%s  ×%d" % [cd.nombre, n],
			"PUESTO" if Game.cebo_activo == cd else ""))
	_menu._grid_detail(piezas, _preview_consumible)


# De QUE clase es un consumible, para la etiqueta del banner. La pestaña mezcla cinco cosas que no
# se usan igual (una se bebe, otro se estudia, otro se come, otro se pone en el anzuelo), y el
# nombre solo no siempre lo dice: "Rocío" puede ser una poción o un grimorio.
func _clase_consumible(c: ConsumableData) -> String:
	if c.es_grimorio():
		return "Grimorio"
	# El de sabiduria se anuncia como lo que es: son los dos unicos tochos que dan algo, y no
	# distinguirlos obligaria a abrir uno a uno los que te van cayendo para ver cual era.
	if c.es_tocho():
		return "Tomo de sabiduría" if c.es_tomo_sabio() else "Tocho"
	if c.es_plato():
		return "Plato de cocina"
	if c.es_cebo():
		return "Cebo de pesca"
	if c.es_untura():
		return "Untura"
	if c.da_mana() and not c.cura_hp():
		return "Poción de maná"
	if c.cura_hp():
		return "Poción de vida"
	return "Consumible"


func _preview_consumible(vb: VBoxContainer) -> void:
	var cons: ConsumableData = _menu._stacks[_menu._sel]["modelo"]
	var n: int = int(_menu._stacks[_menu._sel]["cantidad"])
	_menu._title(vb, cons.nombre)
	_menu._banner(vb, cons, n, _clase_consumible(cons))
	_menu._row(vb, "Cantidad", str(n))

	if cons.es_grimorio():
		# La cuenta de hechizos que se enseña aqui es la del LIDER, solo como referencia: quien lo
		# aprende de verdad lo eliges en el modal, y alli cada tarjeta lleva la suya.
		_menu._row(vb, "Enseña", cons.spell.nombre)
		_menu._row(vb, "Coste", "%d de maná" % cons.spell.coste_mana)
		# Lo que el lider SABE y lo que lleva PUESTO, que ya no son lo mismo: aprender no tiene tope
		# y el %d/%d es solo de las manos.
		_menu._row(vb, "Hechizos", "%d sabidos  ·  lleva %d / %d" % [
			Game.saber.hechizos_sabidos(Game.grupo.lider()).size(),
			Game.saber.hechizos_equipados(Game.grupo.lider()).size(), Game.saber.MAX_HECHIZOS])
	elif cons.es_plato() or cons.es_brebaje_de_estado():
		# La ficha del plato ya trae QUE hace y CUANTO dura, todo derivado de sus efectos: aqui no se
		# escribe ni un numero (ver ConsumableData.resumen_plato). El ANTIDOTO tambien (06/11: salia por la rama de
		# las pociones y decia "cura 30 · 0 s · 0 turnos").
		_menu._note(vb, cons.resumen_plato())
	elif cons.es_untura():
		_menu._note(vb, cons.resumen_untura())
	elif cons.es_cebo():
		_menu._row(vb, "Atracción", cons.resumen(0.0, 0.0))
		_menu._row(vb, "Puesto", "sí" if Game.cebo_activo == cons else "no")
	else:
		_menu._row(vb, "Efecto", cons.resumen(Game.numeros_jugador.player_max_hp(), Game.numeros_jugador.player_max_mp(), Game.grupo.lider().nombre))
		# Solo lo que se reparte (las pociones): la piedra de retorno decia "En combate: 1 turnos".
		if cons.cura_hp() or cons.da_mana():
			_menu._row(vb, "Se reparte en", cons.reparto_txt())
	if cons.descripcion != "":
		_menu._note(vb, cons.descripcion)

	var pie: VBoxContainer = MenuScaffold.pie(vb)
	# UN CONSUMIBLE SE LE DA A ALGUIEN, y con grupo eso es una pregunta: la poción se la bebe quien
	# tu digas, el grimorio se GASTA al estudiarlo (si iba siempre al lider, el que querias que lo
	# aprendiera se quedaba sin el) y el plato se lo queda SOLO quien se lo come.
	#
	# Esa pregunta se hace en un modal con las tarjetas del grupo (ver _abrir_modal_usar), no con
	# una pila de botones aqui dentro: con cuatro en el equipo eran cuatro lineas larguisimas que
	# empujaban el resto de la ficha fuera de pantalla, y encima obligaban a LEER cuatro estados
	# para contestar algo que es visual (quien esta mas tocado).
	#
	# Con UNO SOLO en el grupo no hay nada que preguntar: boton directo, y el motivo por el que no
	# se puede -si no se puede- debajo. Sale de la MISMA funcion que usa el modal, asi que los dos
	# caminos no pueden acabar diciendo cosas distintas.
	# El TOCHO tambien va "a alguien": el de sabiduria le da la excelia a QUIEN lo lee, asi que la
	# pregunta de a quien se lo das es tan real como la del grimorio.
	var a_alguien: bool = cons.cura_hp() or cons.da_mana() or cons.es_grimorio() \
		or cons.es_plato() or cons.es_tocho()
	if cons.es_cebo():
		# Un cebo NO se usa desde la bolsa: se pone en el anzuelo, y eso solo significa algo con el
		# agua delante. En vez de un boton que no haria nada, se dice donde se pone.
		_menu._note(pie, "Los cebos se ponen en el estanque: ponte en la orilla y pulsa [F].")
	elif cons.es_untura():
		# Una untura tampoco se bebe: se unta en combate con el arco o la ballesta (la habilidad Untar).
		_menu._note(pie, "Se usa en combate con la habilidad Untar, con arco o ballesta.")
	# El GRIMORIO siempre por el modal, aunque solo haya uno: es donde se pregunta si estas seguro.
	elif a_alguien and (_menu.usar_inv._candidatos_uso(cons).size() > 1 or cons.es_grimorio()):
		MenuScaffold._TPastillasModal.pastilla(pie, _menu.usar_inv._verbo_usar(cons), _menu.usar_inv._abrir_modal_usar.bind(cons))
	else:
		var solo: PersonajeData = Game.grupo.lider()
		var motivo: String = _menu.usar_inv._motivo_bloqueo(cons, solo) if a_alguien else ""
		_Suena.callar_si_usa(MenuScaffold._TPastillasModal.pastilla(pie, _menu.usar_inv._verbo_usar(cons), _on_usar.bind(cons), true,
			motivo == ""), cons)
		if motivo != "":
			_menu._note(pie, motivo)
		else:
			var aviso: String = _menu.usar_inv._aviso_uso(cons, solo)
			if aviso != "":
				_menu._note(pie, aviso)

	# SOLTAR. En un jugador es tirarla al suelo y volver a cogerla, poco mas; lo que arregla de
	# verdad es el MULTIJUGADOR, donde hasta ahora no habia NINGUNA forma de pasarle una poción a
	# otro: el que las llevaba encima se las quedaba aunque el que se estuviera muriendo fuera el
	# otro. Vale para toda la pestaña (grimorios y platos incluidos) por lo mismo.
	MenuScaffold._TPastillasModal.pastilla(pie, "Soltar al suelo", _menu.bolsa_equipo._on_soltar, false)
	_menu._note(pie, "Lo que sueltes queda a tus pies; lo puede recoger con [F] cualquiera del grupo.")


func _on_usar(cons: ConsumableData, pj: PersonajeData = null) -> void:
	var ok: bool = await Game.consumo.usar_consumible(cons, pj)   # poción -> se la bebe 'pj'; grimorio -> se estudia
	_Suena.usar(cons, ok)
	if not is_instance_valid(_menu) or not _menu.is_inside_tree():   # la piedra de retorno cierra el menu
		return
	_menu._rebuild()


# ============================================================
#  Pestaña MATERIALES (baul del hogar)
# ============================================================

func _build_materiales() -> void:
	# EN MULTI, EL BAUL SE PIDE AL MIRARLO (Net.hogar.necesito_baul): la primera vez esta pestaña dice que lo esta
	# trayendo y se repinta al llegar. El resto del inventario no lo lee, asi que en la mazmorra no se descarga.
	if not Net.hogar.baul_al_dia():
		_menu._contador("Trayendo el baúl de casa…")
		_traer_baul()
		return
	# El HOGAR no pesa, asi que aqui no hay contador de carga; lo que si dice algo es CUANTO hay
	# guardado, que es lo que se viene a mirar antes de bajar a por mas.
	var todos_m: Array = _menu._agrupar(Game.baul.montones())
	_menu._stacks = _menu.filtros_inv._aplicar(todos_m)
	_menu._contador("%d de %d montones" % [_menu._stacks.size(), todos_m.size()])
	_menu._grid_detail(_menu._piezas_stacks(_menu._stacks), _preview_material)


func _preview_material(vb: VBoxContainer) -> void:
	var m: MaterialItem = _menu._stacks[_menu._sel]["modelo"]
	var n: int = int(_menu._stacks[_menu._sel]["cantidad"])
	_menu._titulo_material(vb, m, m.nombre())
	_menu._banner(vb, m, n, "Material")
	_menu._row(vb, "Cantidad", str(n))
	if m.data != null:
		_menu._row(vb, "Material", m.data.resumen())
	if m.calidad_texto() != "":
		_menu._row(vb, "Calidad", m.calidad_texto())
	_menu._row(vb, "Valor estimado", "%d  (total %d)" % [m.valor_estimado(), m.valor_estimado() * n])
	if m.data != null and m.data.descripcion != "":
		_menu._note(vb, m.data.descripcion)


# ============================================================
#  Pestaña ARMAS (baul)
# ============================================================

# ============================================================
#  LOS FILTROS DE ARMAS Y ARMADURAS
#
#  ARMAS va de LIGERA a PESADA y con los escudos al final. El orden no es un criterio inventado:
#  sale de la velocidad real de cada tipo (velocidad_mult en su .tres -- daga 1.35, estoque 1.20,
#  espada corta 1.10, ... martillo 0.68), que es la pregunta que uno se hace mirando un arma.
#
#  BASTON y VARITA van detras de todo lo fisico aunque el baston sea de los rapidos: lo que los
#  separa del resto no es el peso, es que son de mago, y nadie los va a buscar entre las espadas
#  por su velocidad.
#
#  PUÑOS no esta, y no es un olvido: pelear a puño limpio es NO llevar arma, asi que nunca hay una
#  en el baul y esa pestaña no encontraria nada jamas.
#
#  Los ESCUDOS se parten por TAMAÑO porque es como los parte el juego (ShieldData.Tamano) y es lo
#  unico que los diferencia de verdad.
# ============================================================

func _traer_baul() -> void:
	var tab: int = _menu._tab
	if await Net.hogar.necesito_baul() and _menu._root != null and _menu._root.visible and _menu._tab == tab:
		_menu._rebuild()
