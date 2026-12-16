# ============================================================
# LOS NUMEROS: stats de arma, escudo, magia, armadura, resumen de pieza, mejoras, criticos y las filas de texto
# (tema de character_menu.gd; llega a la capa por _menu)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/ui/character_menu.gd")

var _menu   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_menu = capa


const WEAPON_TIPO_LABELS := ["Puños", "Daga", "Espada corta", "Espada larga", "Mandoble",
	"Estoque", "Hacha grande", "Maza pequeña", "Martillo grande", "Bastón"]


# ============================================================
#  FICHAS DE EQUIPO
#  Los numeros REALES (los mismos que usa el combate: Upgrades.*_mods con el tier/rareza/mejoras del
#  objeto), no los del .tres. Una daga T3 +3 NO pega lo que dice su plantilla; entre parentesis va lo
#  que ponen las mejoras, para ver cuanto ha subido.
# ============================================================

func _weapon_stats(vb: VBoxContainer, w: WeaponData) -> void:
	if w == null:
		return
	var m: Dictionary = Game.desgaste.meta_de(w)
	var tier: int = int(m["tier"])
	var rareza: int = int(m["rareza"])
	var mejoras: Dictionary = m["mejoras"]
	var tmult: float = Game.desgaste.tier_mult(tier)
	var mods: Dictionary = Upgrades.weapon_mods(w, tmult, rareza, mejoras)
	# El BASE de ESTA arma no es el del .tres: es el suyo con su tier y su rareza, sin las mejoras.
	var base: Dictionary = Upgrades.weapon_mods(w, tmult, rareza, {})

	var tipo: String = WEAPON_TIPO_LABELS[clampi(int(w.tipo), 0, WEAPON_TIPO_LABELS.size() - 1)]
	_row_en(vb, "Tipo", tipo + ("  ·  magia" if w.es_magica else ""))
	_row_en(vb, "Manejo", "Dos manos" if w.dos_manos else "Una mano")
	# EL DAÑO APLICADO POR GOLPE, no el raw: el raw ya lo multiplican tu Fuerza y el motion value
	# antes de llegar al enemigo. El motion value no tiene fila propia porque va dentro de este
	# numero. El DESGASTE de ESTA pieza entra en la cuenta: decir "20 de ataque" con la fila de abajo
	# marcando un 60% es contar dos cosas que no casan (el combate ya le aplica el ×0.90).
	var dur: float = Game.desgaste.durabilidad_item(w)
	_row_en(vb, "Ataque físico", _con_mejoras("%.1f",
		MenuScaffold._TFilasDefensa.dano_arma(w, float(base["raw"]), _menu._pj(), dur),
		MenuScaffold._TFilasDefensa.dano_arma(w, float(mods["raw"]), _menu._pj(), dur)))
	_row_en(vb, "Velocidad", _con_mejoras("×%.2f",
		w.velocidad_mult * float(base["vel_mult"]), w.velocidad_mult * float(mods["vel_mult"])))
	var crit: float = float(mods["crit"])
	if crit != 0.0:
		_row_en(vb, "Probabilidad de crítico", _con_mejoras_pct(float(base["crit"]), crit))
	_row_en(vb, "Daño crítico", _con_mejoras("×%.2f",
		StatsMath.CRIT_MULT + float(base["crit_dmg"]), StatsMath.CRIT_MULT + float(mods["crit_dmg"])))
	if float(mods["precision"]) > 0.0:
		_row_en(vb, "Acierto", "+%s" % _fmt_pct(float(mods["precision"])))
	if float(mods["evasion"]) > 0.0:
		_row_en(vb, "Esquiva", "+%s" % _fmt_pct(float(mods["evasion"])))
	if float(mods["aturdir"]) > 0.0:
		_row_en(vb, "Probabilidad de aturdir", _con_mejoras_pct(float(base["aturdir"]), float(mods["aturdir"])))
	if Upgrades.penetracion_arma(w) > 0.0:
		_row_en(vb, "Ignora Defensa física", _fmt_pct(Upgrades.penetracion_arma(w)))
	if w.es_magica:
		var mg: Dictionary = Upgrades.magic_mods(w.magic_amp, tmult, rareza, mejoras)
		var mgb: Dictionary = Upgrades.magic_mods(w.magic_amp, tmult, rareza, {})
		_magic_stats(vb, mg, mgb, w.mp_regen_turno, w.cast_vel_mult)
	_pie_pieza(vb, w, mejoras, rareza)


# La ficha del ESCUDO, hermana de _weapon_stats: mismos numeros REALES (Upgrades.shield_mods) y el
# mismo desglose "base + (lo que ponen las mejoras) = total". Con el numero pelado veias "Bloqueo
# 15%" y no habia forma de saber que 5 de esos puntos los ponia el Refuerzo que acababas de forjar.
func _shield_stats(vb: VBoxContainer, sh: ShieldData, tier: int, rareza: int,
		mejoras: Dictionary) -> void:
	var tmult: float = Game.desgaste.tier_mult(tier)
	var mods: Dictionary = Upgrades.shield_mods(sh, tmult, rareza, mejoras)
	var base: Dictionary = Upgrades.shield_mods(sh, tmult, rareza, {})
	var tamanos: Array = MenuScaffold._TFilasDefensa.SHIELD_TAMANO_LABELS
	_row_en(vb, "Tipo", "Escudo %s  ·  mano secundaria"
		% String(tamanos[clampi(int(sh.tamano), 0, tamanos.size() - 1)]).to_lower())
	# Lo primero, la DEFENSA: es lo que crece con tier, rareza y mejoras. Y solo cuenta al Defender.
	# Es PLANA (se suma DESPUES del multiplicador de Resistencia, al reves que la armadura), asi que
	# el numero YA es lo que te da: no hace falta una fila "para ti".
	_row_en(vb, "Defensa física al bloquear", _con_mejoras("%.1f", float(base["def"]), float(mods["def"])))
	# Y la MAGICA (17/11): la misma, por la fraccion de su tamaño. Solo cuenta al Defender contra golpes magicos.
	_row_en(vb, "Defensa mágica al bloquear", _con_mejoras("%.1f", float(base["mdef"]), float(mods["mdef"])))
	# El bloqueo NO lleva tier ni rareza (es del tamaño): lo unico que lo sube es el Refuerzo, y eso
	# es justo lo que enseña el parentesis. Contra la magia, la parte de su tamaño (ShieldData.BLOQUEO_MAGIA_FRAC).
	_row_en(vb, "Bloqueo", _con_mejoras_pct(float(base["bloqueo"]), float(mods["bloqueo"])))
	_row_en(vb, "Bloqueo contra la magia", _fmt_pct(float(mods["bloqueo"]) * float(mods["bloqueo_magia_frac"])))
	if float(mods["resist_estados"]) > 0.0:
		_row_en(vb, "Resistencia a estados",
			_con_mejoras_pct(float(base["resist_estados"]), float(mods["resist_estados"])))
	_row_en(vb, "Velocidad", "×%.2f" % float(mods["vel_mult"]))
	_row_en(vb, "Penalización a la esquiva", "-%s" % _fmt_pct(float(mods["evasion_penal"])))


# Las lineas magicas (baston y varita comparten math: Upgrades.magic_mods). 'mg' = con mejoras,
# 'mgb' = el mismo item SIN ellas (su base con tier y rareza).
func _magic_stats(vb: VBoxContainer, mg: Dictionary, mgb: Dictionary, regen_base: float,
		cast_base: float) -> void:
	# EL ATAQUE MAGICO, no la amplificacion. "×11.82" no se puede comparar con un ataque y ademas
	# rinde una cosa en un mago y otra en un guerrero (multiplica TU Magia): se convierte a daño con
	# el hechizo de referencia, que es la misma moneda que el ataque fisico de arriba.
	_row_en(vb, "Ataque mágico", _con_mejoras("%.1f",
		MenuScaffold._TFilasDefensa.dano_magico(_menu._pj(), float(mgb["magic_amp"])),
		MenuScaffold._TFilasDefensa.dano_magico(_menu._pj(), float(mg["magic_amp"]))))
	var regen_b: float = regen_base * float(mgb["regen_mult"])
	var regen_t: float = regen_base * float(mg["regen_mult"])
	_row_en(vb, "Regeneración de maná", _con_mejoras("%.2f", regen_b, regen_t) + " /turno")
	MenuScaffold._TPiezasMenu.nota(vb, "La regeneración sigue mientras recita: un hechizo corto tarda 2 turnos, así que "
		+ "en ese tiempo recupera %s de maná." % StatusEffects._TTextosEstado.num(regen_t * 2.0))
	_row_en(vb, "Velocidad de recitado", _con_mejoras("×%.2f",
		cast_base + float(mgb["cast_vel_add"]), cast_base + float(mg["cast_vel_add"])))
	if float(mg["mana_reduccion"]) > 0.0:
		_row_en(vb, "Coste de maná", "-%s" % _fmt_pct(float(mg["mana_reduccion"])))
	# CRITICO MAGICO del arma (lo que aporta ELLA; la parte que pone tu Destreza va en la lupa). Es
	# lo que sube la mejora de Precision en un baston o una varita.
	if float(mg["crit_magico"]) != 0.0:
		_row_en(vb, "Crítico mágico",
			_con_mejoras_pct(float(mgb["crit_magico"]), float(mg["crit_magico"])))
	_row_en(vb, "Daño crítico mágico", _con_mejoras("×%.2f",
		StatsMath.CRIT_MULT + float(mgb["crit_dmg_magico"]),
		StatsMath.CRIT_MULT + float(mg["crit_dmg_magico"])))


func _off_stats(vb: VBoxContainer, item: Resource) -> void:
	if item == null:
		MenuScaffold._TPiezasMenu.nota(vb, "(sin mano secundaria)")
		return
	if item is WeaponData:
		_weapon_stats(vb, item as WeaponData)
		return
	# Escudo y varita tambien tienen su tier/rareza/mejoras.
	var m: Dictionary = Game.desgaste.meta_de(item)
	var tier: int = int(m["tier"])
	var rareza: int = int(m["rareza"])
	var mejoras: Dictionary = m["mejoras"]
	if item is ShieldData:
		_shield_stats(vb, item as ShieldData, tier, rareza, mejoras)
	elif item is WandData:
		var wd := item as WandData
		var tm: float = Game.desgaste.tier_mult(tier)
		_magic_stats(vb, Upgrades.magic_mods(wd.magic_amp, tm, rareza, mejoras),
			Upgrades.magic_mods(wd.magic_amp, tm, rareza, {}), wd.mp_regen_turno, wd.cast_vel_mult)
	_pie_pieza(vb, item, mejoras, rareza)


# Ficha de una pieza de armadura. Las filas salen de MenuScaffold._TFilasDefensa.filas_armadura, que es la MISMA
# fuente que usa la ficha de detalle del combate. Se le pasan la DURABILIDAD y el factor de
# Resistencia de quien la esta mirando, que es lo que convierte la defensa de la pieza en la defensa
# que de verdad te da a ti.
func _armor_stats(vb: VBoxContainer, a: ArmorData) -> void:
	if a == null:
		return
	var am: Dictionary = Game.desgaste.meta_de(a)
	var mejoras: Dictionary = am["mejoras"]
	for f in MenuScaffold._TFilasDefensa.filas_armadura(a, int(am["tier"]), int(am["rareza"]), mejoras,
			Game.desgaste.durabilidad_item(a), MenuScaffold._TFilasDefensa.factor_resistencia(_menu._pj()),
			MenuScaffold._TFilasDefensa.factor_voluntad(_menu._pj())):
		_row_en(vb, str(f[0]), str(f[1]))
	_row_en(vb, "Durabilidad", Game.desgaste.durabilidad_txt_item(a), Game.desgaste.durabilidad_color(a))
	if not mejoras.is_empty():
		MenuScaffold._TPiezasMenu.nota(vb, _lista_mejoras(mejoras))


# El pie comun de toda pieza: en cuantos huecos de mejora va, cuanto le queda de vida y EN QUE se
# gastaron. La lista de mejoras va en su propia linea porque con 12 huecos (obra maestra) no cabe
# nunca al lado del contador.
func _pie_pieza(vb: VBoxContainer, item: Resource, mejoras: Dictionary, rareza: int) -> void:
	_row_en(vb, "Mejoras", "%d / %d" % [
		Upgrades.total_mejoras(mejoras), Upgrades.rareza_slots(rareza)])
	# DESGASTE: gastada pega menos y ROTA se va a los suelos. Se repara en el herrero.
	_row_en(vb, "Durabilidad", Game.desgaste.durabilidad_txt_item(item), Game.desgaste.durabilidad_color(item))
	if not mejoras.is_empty():
		MenuScaffold._TPiezasMenu.nota(vb, _lista_mejoras(mejoras))


# LA FICHA CORTA de una pieza (08/10/2026, lo pidio el usuario: "deja solo lo mas importante y lo otro con un boton tipo
# el de info"): los dos o tres numeros que deciden, sus RUNAS (set con las piezas que llevas, en verde si funciona) y la
# durabilidad. Todo lo demas, en el modal de _abrir_ficha_completa.
func _resumen_pieza(vb: VBoxContainer, item: Resource) -> void:
	var m: Dictionary = Game.desgaste.meta_de(item)
	var tmult: float = Game.desgaste.tier_mult(int(m["tier"]))
	var rareza: int = int(m["rareza"])
	var mejoras: Dictionary = m["mejoras"]
	if item is WeaponData:
		var w := item as WeaponData
		var mods: Dictionary = Upgrades.weapon_mods(w, tmult, rareza, mejoras)
		var tipo: String = WEAPON_TIPO_LABELS[clampi(int(w.tipo), 0, WEAPON_TIPO_LABELS.size() - 1)]
		_row_en(vb, "Tipo", "%s  ·  %s" % [tipo, "dos manos" if w.dos_manos else "una mano"])
		if w.es_magica:
			var mg: Dictionary = Upgrades.magic_mods(w.magic_amp, tmult, rareza, mejoras)
			_row_en(vb, "Ataque mágico", "%.1f" % MenuScaffold._TFilasDefensa.dano_magico(_menu._pj(), float(mg["magic_amp"])))
		_row_en(vb, "Ataque físico", "%.1f" % MenuScaffold._TFilasDefensa.dano_arma(w, float(mods["raw"]), _menu._pj(), Game.desgaste.durabilidad_item(w)))
		_row_en(vb, "Probabilidad de crítico", _fmt_pct(float(mods["crit"])))
		_row_en(vb, "Daño crítico", "×%.2f" % (StatsMath.CRIT_MULT + float(mods["crit_dmg"])))
	elif item is ShieldData:
		var sm: Dictionary = Upgrades.shield_mods(item as ShieldData, tmult, rareza, mejoras)
		_row_en(vb, "Defensa física al bloquear", "%.1f" % float(sm["def"]))
		_row_en(vb, "Defensa mágica al bloquear", "%.1f" % float(sm["mdef"]))
		_row_en(vb, "Bloqueo", _fmt_pct(float(sm["bloqueo"])))
		_row_en(vb, "Bloqueo contra la magia", _fmt_pct(float(sm["bloqueo"]) * float(sm["bloqueo_magia_frac"])))
	elif item is WandData:
		var wd := item as WandData
		var mgw: Dictionary = Upgrades.magic_mods(wd.magic_amp, tmult, rareza, mejoras)
		_row_en(vb, "Ataque mágico", "%.1f" % MenuScaffold._TFilasDefensa.dano_magico(_menu._pj(), float(mgw["magic_amp"])))
		_row_en(vb, "Crítico mágico", _fmt_pct(float(mgw["crit_magico"])))
	elif item is ArmorData:
		for f in MenuScaffold._TFilasDefensa.filas_armadura(item as ArmorData, int(m["tier"]), rareza, mejoras,
				Game.desgaste.durabilidad_item(item), MenuScaffold._TFilasDefensa.factor_resistencia(_menu._pj()), MenuScaffold._TFilasDefensa.factor_voluntad(_menu._pj())):
			if str(f[0]) in ["Defensa física", "Defensa mágica", "Defensa física de la pieza", "Defensa mágica de la pieza"]:
				_row_en(vb, str(f[0]), str(f[1]))
	_row_en(vb, "Mejoras", "%d / %d" % [Upgrades.total_mejoras(mejoras), Upgrades.rareza_slots(rareza)])
	_row_en(vb, "Durabilidad", Game.desgaste.durabilidad_txt_item(item), Game.desgaste.durabilidad_color(item))
	MenuScaffold._TRunasSets.bloque_runas(vb, item)
	# LA LUPA de la pieza: la ficha entera en un modal.
	var lupa := HBoxContainer.new()
	lupa.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(lupa)
	var b: Button = MenuScaffold._TPastillasModal.pastilla(lupa, "⌕  Información", _abrir_ficha_completa.bind(item), false)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# La FICHA ENTERA de una pieza, en un modal con scroll (lo de antes en la columna, mas sus runas).
func _abrir_ficha_completa(item: Resource) -> void:
	_menu.paginas_pj._cerrar_modal()
	var m: Dictionary = MenuScaffold._TPastillasModal.modal(_menu._root, Game.escaparate.item_display_name(item), 640.0, _menu.paginas_pj._cerrar_modal)
	_menu._modal = m["capa"]
	_menu.paginas_pj._ver_muneco(false)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 440)
	(m["cuerpo"] as VBoxContainer).add_child(scroll)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(vb)
	if item is WeaponData:
		_weapon_stats(vb, item as WeaponData)
	elif item is ArmorData:
		_armor_stats(vb, item as ArmorData)
	else:
		_off_stats(vb, item)
	MenuScaffold._TRunasSets.bloque_runas(vb, item)
	MenuScaffold._TPastillasModal.pastilla(m["acciones"], "Cerrar", _menu.paginas_pj._cerrar_modal)


# "Agudeza 2, Precision 1": en QUE se gastaron las mejoras (dos armas con el mismo +N pueden ser
# cosas muy distintas).
func _lista_mejoras(mejoras: Dictionary) -> String:
	var partes: PackedStringArray = []
	for cat in mejoras:
		partes.append("%s %d" % [Upgrades.cat_nombre(str(cat)), int(mejoras[cat])])
	return ", ".join(partes)


# "14.5 + (6.1) = 20.6". El BASE ya lleva dentro el tier y la rareza de ESTE objeto (no es el numero
# del .tres); lo que va ENTRE PARENTESIS es lo que ponen las mejoras. Sin mejoras, el numero a secas.
#
# DELEGA en MenuScaffold: la ficha de armadura de alli usa la misma cuenta, y dos copias del mismo
# formato acaban discrepando en el umbral (¿0.005 o 0.05?) el dia que alguien afine una sola.
func _con_mejoras(fmt: String, base: float, total: float) -> String:
	return MenuScaffold._TFilasDefensa._con_mejoras(fmt, base, total)


func _con_mejoras_pct(base: float, total: float) -> String:
	if absf(total - base) < 0.0005:
		return "+%s" % _fmt_pct(total)
	return "%s + (%s) = %s" % [_fmt_pct(base), _fmt_pct(total - base), _fmt_pct(total)]


func _main_nombre(item: Resource) -> String:
	return "— (sin arma)" if item == null else Game.escaparate.item_display_name(item)


func _off_nombre(item: Resource) -> String:
	return "— (sin secundaria)" if item == null else Game.escaparate.item_display_name(item)


# UNA CELDA de la rejilla de equipo: el objeto puesto en esa ranura, o la ranura vacia. El rotulo del
# pie es el de la RANURA y no el del objeto, para que la rejilla se lea igual con o sin pieza.
func _celda_equipo(item: Resource, ranura: String, nombre: String) -> Dictionary:
	return {"item": item, "pie": ranura, "tooltip": "%s: %s" % [ranura, nombre], "marca": ""}


# ============================================================
#  Cuentas y helpers
# ============================================================

# El Combatant de quien estas mirando, que es de donde salen TODAS las stats de esta pantalla.
#
# crear_player_combatant() concreta el −1 (= "lleno") de vida/maná, asi que se guardan y se
# restauran los sentinels: aqui solo se LEE, y mutar el estado persistente por abrir una ficha
# curaria al personaje sin que nadie lo pidiera.
func _combatiente() -> Combatant:
	var pj: PersonajeData = _menu._pj()
	var hp_was: float = pj.current_hp
	var mp_was: float = pj.current_mp
	var c: Combatant = Game.ficha.crear_player_combatant(pj)
	pj.current_hp = hp_was
	pj.current_mp = mp_was
	return c


# Ataque TOTAL (raw): (base + arma) × factor_fuerza × estados, SIN el motion value (ese se aplica por
# golpe). Es la misma cuenta que combate_detalle._atk_total.
# (17/11) CON lo que pega el arma de la mano (motion_value), como la ficha del arma y como pega de verdad (Combatant.atk):
# «un 200 % del Ataque» de una habilidad tiene que cuadrar con este numero.
func _ataque_total(c: Combatant) -> float:
	return (c.base_ataque() + c.ataque_arma) * c.factor_ataque_crudo() * c.motion_value * c.status_atk_mult()


# El critico es un CONTEST (tu Destreza contra la Agilidad de quien recibe el golpe); aqui no hay
# rival delante, asi que se mide contra un maniqui con TUS mismas stats.
func _crit_fisico(c: Combatant) -> float:
	return clampf(StatsMath.crit_chance(float(c.abilities.destreza),
		float(c.abilities.agilidad)) + c.crit_bonus_promedio() + c.crit_flat, 0.0, 1.0)


# El magico NO se promedia por manos: loadout_mods ya suma lo del baston y lo de la varita.
func _crit_magico(c: Combatant) -> float:
	return clampf(StatsMath.crit_chance(float(c.abilities.destreza),
		float(c.abilities.agilidad)) + c.crit_magico, 0.0, 1.0)


# UN SOLO formato para el daño critico en toda la pantalla, el mismo que la ficha de combate.
func _crit_dmg_txt(extra: float) -> String:
	var m: float = StatsMath.CRIT_MULT + extra
	return "×%.2f (+%d%%)" % [m, roundi((m - 1.0) * 100.0)]


# COPIA de las habilidades con UNA puesta a cero. Sirve para medir lo que aporta esa habilidad por
# DIFERENCIA: "lo que tienes" menos "lo que tendrias sin ella". Se hace asi y no reescribiendo cada
# formula porque reescribirlas es de donde venia el desfase (las aditivas de los enemigos frente a
# las multiplicativas del jugador). Por diferencia da igual cual sea la formula: sale la de verdad.
func _sin_habilidad(ab: Abilities, cual: String) -> Abilities:
	var z := Abilities.new()
	z.fuerza = ab.fuerza
	z.resistencia = ab.resistencia
	z.destreza = ab.destreza
	z.agilidad = ab.agilidad
	z.magia = ab.magia
	z.voluntad = ab.voluntad
	z.set(cual, 0)
	return z


func _fmt_pct(x: float) -> String:
	return "%.1f%%" % (x * 100.0)


# --- Piezas de la ficha de la derecha (la columna estrecha) ---
# El ancho de etiqueta es 150 y no los 170 de MenuScaffold._TPiezasMenu.fila: la ficha mide ANCHO_FICHA, y con
# 170 un valor largo ("14.5 + (6.1) = 20.6") se partia en dos lineas en casi todas las filas.

func _title(txt: String) -> void:
	MenuScaffold.titulo(_menu._content, txt, 16, Mod.AMBAR)


func _row(etiqueta: String, valor: String, color: Variant = null) -> void:
	MenuScaffold._TPiezasMenu.fila(_menu._content, etiqueta, valor, 200, color)


func _row_en(vb: VBoxContainer, etiqueta: String, valor: String, color: Variant = null) -> void:
	MenuScaffold._TPiezasMenu.fila(vb, etiqueta, valor, 200, color)


func _note(txt: String) -> void:
	MenuScaffold._TPiezasMenu.nota(_menu._content, txt)


func _note_en(vb: VBoxContainer, txt: String) -> void:
	MenuScaffold._TPiezasMenu.nota(vb, txt)
