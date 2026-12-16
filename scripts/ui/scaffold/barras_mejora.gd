# ============================================================
# FILAS DE MEJORA: la barra, porcentajes, mejoras de arma y de magia
# (tema de menu_scaffold.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")
const Mod = preload("res://scripts/ui/menu_scaffold.gd")


# Una barra con su numero centrado encima. 'color' se aplica con SELF_MODULATE y no con modulate:
# modulate tiñe TAMBIEN a los hijos, y el Label del numero vive dentro de la barra -- saldria
# amarillo sobre amarillo y no se leeria. (Mismo aviso en combat._crear_barras_aliado.)
static func barra(padre: Node, color: Color, valor: float, maximo: float, fmt: String,
		alto: float = 17.0, tam_fuente: int = 13) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = maxf(maximo, 0.0001)
	b.value = clampf(valor, 0.0, b.max_value)
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, alto)
	HudEstilo.vestir_barra(b, color)   # (06/11) la caja del estilo, opaca, y su color
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(b)
	var l := Label.new()
	l.text = fmt % [valor, maximo]
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", tam_fuente)
	l.add_theme_color_override("font_color", Color.WHITE)
	# Contorno negro: el numero cruza la parte llena y la vacia de la barra, y sin el se pierde
	# justo en el borde entre las dos.
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	return b


static func _pct(x: float) -> String:
	return "%.0f%%" % (x * 100.0)


# Con UN decimal. Para la reduccion de daño, donde el redondeo a entero convertia un 9.9% en un
# "10%" y hacia imposible cuadrarlo con el 11% que dice la pieza.
static func _pct1(x: float) -> String:
	return "%.1f%%" % (x * 100.0)


# Filas de ATRIBUTO para el PREVIEW de mejora (pestaña Mejorar del herrero): la MISMA math del
# combate (Upgrades.*_mods) calculada dos veces —con las mejoras actuales y con la categoria `cat`
# subida una vez— para enseñar el valor de ahora y, en verde, cuanto sube. Devuelve una lista de
# [etiqueta, valor, delta]; delta = "" cuando ese stat no cambia con esa mejora. Solo se listan los
# stats que una mejora PUEDE tocar (la reduccion/velocidad de tipo/tamaño no salen: son crudas).
static func filas_mejora(item: Resource, tier: int, rareza: int, mejoras: Dictionary, cat: String) -> Array:
	var despues: Dictionary = mejoras.duplicate(true)
	despues[cat] = int(despues.get(cat, 0)) + 1
	var tm: float = Game.desgaste.tier_mult(tier)
	var filas: Array = []
	if item is WeaponData:
		var w := item as WeaponData
		var a := Upgrades.weapon_mods(w, tm, rareza, mejoras)
		var b := Upgrades.weapon_mods(w, tm, rareza, despues)
		_attr(filas, "Ataque físico", "%.1f" % float(a["raw"]), _d(float(a["raw"]), float(b["raw"]), "+%.1f"))
		_attr(filas, "Velocidad", "×%.2f" % (w.velocidad_mult * float(a["vel_mult"])),
			_d(w.velocidad_mult * float(a["vel_mult"]), w.velocidad_mult * float(b["vel_mult"]), "+%.2f"))
		if float(a["crit"]) != 0.0 or float(b["crit"]) != 0.0:
			_attr(filas, "Probabilidad de crítico", "%+.0f%%" % (float(a["crit"]) * 100.0),
				_d(float(a["crit"]) * 100.0, float(b["crit"]) * 100.0, "+%.0f%%"))
		_attr(filas, "Daño crítico", "×%.2f" % (StatsMath.CRIT_MULT + float(a["crit_dmg"])),
			_d(StatsMath.CRIT_MULT + float(a["crit_dmg"]), StatsMath.CRIT_MULT + float(b["crit_dmg"]), "+%.2f"))
		if float(a["precision"]) > 0.0 or float(b["precision"]) > 0.0:
			_attr(filas, "Acierto", "+%.0f%%" % (float(a["precision"]) * 100.0),
				_d(float(a["precision"]) * 100.0, float(b["precision"]) * 100.0, "+%.0f%%"))
		if float(a["aturdir"]) > 0.0 or float(b["aturdir"]) > 0.0:
			_attr(filas, "Probabilidad de aturdir", "%.0f%%" % (float(a["aturdir"]) * 100.0),
				_d(float(a["aturdir"]) * 100.0, float(b["aturdir"]) * 100.0, "+%.0f%%"))
		# TODO LO QUE TIENE, no solo lo que sube (08/10/2026, lo pidio el usuario: "¿que eficacia tiene si la quiero
		# poner?"): la Eficacia siempre (es una mejora), y la Evasion y la Penetracion si las lleva.
		if float(a.get("evasion", 0.0)) > 0.0:
			_attr(filas, "Esquiva", "+%.0f%%" % (float(a["evasion"]) * 100.0),
				_d(float(a["evasion"]) * 100.0, float(b["evasion"]) * 100.0, "+%.0f%%"))
		if Upgrades.penetracion_arma(w) > 0.0:
			_attr(filas, "Ignora Defensa física", "%.0f%%" % (Upgrades.penetracion_arma(w) * 100.0), "")
		if w.es_magica:
			_filas_mejora_magia(filas, w.magic_amp, w.mp_regen_turno, w.cast_vel_mult, tm, rareza, mejoras, despues)
		_fila_eficacia(filas, rareza, mejoras, despues)
	elif item is WandData:
		var wd := item as WandData
		_filas_mejora_magia(filas, wd.magic_amp, wd.mp_regen_turno, wd.cast_vel_mult, tm, rareza, mejoras, despues)
		_fila_eficacia(filas, rareza, mejoras, despues)
	elif item is ShieldData:
		var sh := item as ShieldData
		var a := Upgrades.shield_mods(sh, tm, rareza, mejoras)
		var b := Upgrades.shield_mods(sh, tm, rareza, despues)
		_attr(filas, "Defensa física al bloquear", "+%.1f" % float(a["def"]), _d(float(a["def"]), float(b["def"]), "+%.1f"))
		_attr(filas, "Defensa mágica al bloquear", "+%.1f" % float(a["mdef"]), _d(float(a["mdef"]), float(b["mdef"]), "+%.1f"))
		_attr(filas, "Bloqueo", "%.0f%%" % (float(a["bloqueo"]) * 100.0),
			_d(float(a["bloqueo"]) * 100.0, float(b["bloqueo"]) * 100.0, "+%.0f%%"))
		if float(a["resist_estados"]) > 0.0 or float(b["resist_estados"]) > 0.0:
			_attr(filas, "Resistencia a estados", "+%.0f%%" % (float(a["resist_estados"]) * 100.0),
				_d(float(a["resist_estados"]) * 100.0, float(b["resist_estados"]) * 100.0, "+%.0f%%"))
		_attr(filas, "Velocidad", "×%.2f" % float(a["vel_mult"]), "")
		if float(a.get("evasion_penal", 0.0)) > 0.0:
			_attr(filas, "Penalización a la esquiva", "-%.0f%%" % (float(a["evasion_penal"]) * 100.0), "")
	elif item is ArmorData:
		var ar := item as ArmorData
		var a := Upgrades.armor_piece_mods(ar, tm, rareza, mejoras, tier)
		var b := Upgrades.armor_piece_mods(ar, tm, rareza, despues, tier)
		_attr(filas, "Defensa física", "%.1f" % float(a["def"]), _d(float(a["def"]), float(b["def"]), "+%.1f"))
		# La defensa MAGICA (la sube la misma Dureza) y las reducciones y la velocidad de su clase: todo lo que tiene.
		_attr(filas, "Defensa mágica", "%.1f" % float(a["mdef"]), _d(float(a["mdef"]), float(b["mdef"]), "+%.1f"))
		_attr(filas, "Reducción de daño", "%.1f%%" % (float(a["reduccion"]) * 100.0), "")
		_attr(filas, "Reducción mágica", "%.1f%%" % (float(a["reduccion_magica"]) * 100.0), "")
		_attr(filas, "Velocidad", "×%.2f" % float(a["vel_mult"]), "")
		if float(a["evasion"]) > 0.0 or float(b["evasion"]) > 0.0:
			_attr(filas, "Esquiva", "+%.0f%%" % (float(a["evasion"]) * 100.0),
				_d(float(a["evasion"]) * 100.0, float(b["evasion"]) * 100.0, "+%.0f%%"))
		if float(a["crit_resist"]) > 0.0 or float(b["crit_resist"]) > 0.0:
			_attr(filas, "Resistencia a críticos", "+%.0f%%" % (float(a["crit_resist"]) * 100.0),
				_d(float(a["crit_resist"]) * 100.0, float(b["crit_resist"]) * 100.0, "+%.0f%%"))
		if float(a["resist_estados"]) > 0.0 or float(b["resist_estados"]) > 0.0:
			# Ponderada por la cobertura de SU slot, como en filas_armadura: si no, el herrero
			# prometeria una subida mucho mayor que la que se va a notar.
			var cob_r: float = Game.desgaste.cobertura_de_pieza(ar)
			_attr(filas, "Resistencia a estados", "+%.1f%%" % (float(a["resist_estados"]) * cob_r * 100.0),
				_d(float(a["resist_estados"]) * cob_r * 100.0,
					float(b["resist_estados"]) * cob_r * 100.0, "+%.1f%%"))
	return filas

# La EFICACIA del arma (con lo que empuja los estados que metes): la de su rareza y mejoras, y lo que sube la mejora.
static func _fila_eficacia(filas: Array, rareza: int, mejoras: Dictionary, despues: Dictionary) -> void:
	var e0: float = Upgrades.eficacia_de_arma(rareza, mejoras)
	var e1: float = Upgrades.eficacia_de_arma(rareza, despues)
	_attr(filas, "Eficacia", "+%.0f%%" % (e0 * 100.0), _d(e0 * 100.0, e1 * 100.0, "+%.0f%%"))

# La parte magica (baston y varita comparten): amplificacion, regen, casteo y coste de maná.
static func _filas_mejora_magia(filas: Array, base_amp: float, mp_regen: float, cast_base: float,
		tm: float, rareza: int, mejoras: Dictionary, despues: Dictionary) -> void:
	var a := Upgrades.magic_mods(base_amp, tm, rareza, mejoras)
	var b := Upgrades.magic_mods(base_amp, tm, rareza, despues)
	_attr(filas, "Amplificación mágica", "×%.2f" % float(a["magic_amp"]), _d(float(a["magic_amp"]), float(b["magic_amp"]), "+%.2f"))
	_attr(filas, "Regeneración de maná", "%.2f/turno" % (mp_regen * float(a["regen_mult"])),
		_d(mp_regen * float(a["regen_mult"]), mp_regen * float(b["regen_mult"]), "+%.2f"))
	_attr(filas, "Velocidad de recitado", "×%.2f" % (cast_base + float(a["cast_vel_add"])),
		_d(cast_base + float(a["cast_vel_add"]), cast_base + float(b["cast_vel_add"]), "+%.2f"))
	if float(a["mana_reduccion"]) > 0.0 or float(b["mana_reduccion"]) > 0.0:
		_attr(filas, "Coste de maná", "-%.0f%%" % (float(a["mana_reduccion"]) * 100.0),
			_d(float(a["mana_reduccion"]) * 100.0, float(b["mana_reduccion"]) * 100.0, "+%.0f%%"))
	# CRITICO MAGICO: es lo que sube la mejora de Precision en un arma magica, asi que tiene que
	# verse en el preview o la mejora parece que no hace nada.
	if float(a["crit_magico"]) > 0.0 or float(b["crit_magico"]) > 0.0:
		_attr(filas, "Crítico mágico", "%+.0f%%" % (float(a["crit_magico"]) * 100.0),
			_d(float(a["crit_magico"]) * 100.0, float(b["crit_magico"]) * 100.0, "+%.0f%%"))
	_attr(filas, "Daño crítico mágico", "×%.2f" % (StatsMath.CRIT_MULT + float(a["crit_dmg_magico"])),
		_d(StatsMath.CRIT_MULT + float(a["crit_dmg_magico"]),
			StatsMath.CRIT_MULT + float(b["crit_dmg_magico"]), "+%.2f"))

static func _attr(filas: Array, etiqueta: String, valor: String, delta: String) -> void:
	filas.append([etiqueta, valor, delta])

# Delta formateado entre parentesis (o "" si no cambia). `fmt` lleva un unico marcador para el
# numero de la DIFERENCIA (ej. "+%.1f"). El umbral evita pintar "(+0.00)" por ruido de redondeo.
static func _d(antes: float, despues: float, fmt: String) -> String:
	if absf(despues - antes) < 0.005:
		return ""
	return "(" + (fmt % (despues - antes)) + ")"
