# ============================================================
# FILAS DE ESCUDOS Y ARMADURAS y los daños y factores
# (tema de menu_scaffold.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/ui/menu_scaffold.gd")


const SHIELD_TAMANO_LABELS := ["Pequeño", "Normal", "Grande"]

# La ficha del ESCUDO, por la misma via que la del arma (Upgrades -> la math del combate). Estaba
# copiada a pelo en el menu de personaje, el inventario y la tienda, y las tres leian el .tres
# CRUDO: enseñaban el mismo bloqueo para un T1 comun que para un T3 pristino. Ahora sale de aqui.
static func filas_escudo(sh: ShieldData, tier: int, rareza: int, mejoras: Dictionary,
		pj: PersonajeData = null) -> Array:
	var m: Dictionary = Upgrades.shield_mods(sh, Game.desgaste.tier_mult(tier), rareza, mejoras)
	var filas: Array = [
		["Tipo", "Escudo %s  ·  mano secundaria"
			% SHIELD_TAMANO_LABELS[clampi(int(sh.tamano), 0, SHIELD_TAMANO_LABELS.size() - 1)].to_lower()],
		# Lo primero es la DEFENSA: es el numero que crece con tier, rareza y mejoras, o sea lo que
		# distingue a este escudo de otro igual peor. Y solo cuenta al Defender: hay que decirlo.
		# Su defensa es PLANA (se suma despues del multiplicador de Resistencia), asi que esto YA es
		# lo que te da: no hay una fila "para ti" que añadir, seria repetir el mismo numero.
		["Defensa física al bloquear", "+%.1f" % float(m["def"])],
		# Y la MAGICA (17/11), la misma por la fraccion de su tamaño: solo al Defender contra golpes magicos.
		["Defensa mágica al bloquear", "+%.1f" % float(m["mdef"])],
	]
	filas.append(["Bloqueo", "%.0f%%" % (float(m["bloqueo"]) * 100.0)])
	filas.append(["Bloqueo contra la magia", "%.0f%%" % (float(m["bloqueo"]) * float(m["bloqueo_magia_frac"]) * 100.0)])
	if float(m.get("eficacia", 0.0)) > 0.001:
		filas.append(["Eficacia", "+%.0f%%" % (float(m["eficacia"]) * 100.0)])
	if float(m["resist_estados"]) > 0.0:
		filas.append(["Resistencia a estados", "+%.0f%%" % (float(m["resist_estados"]) * 100.0)])
	filas.append(["Velocidad", "×%.2f" % float(m["vel_mult"])])
	filas.append(["Penalización a la esquiva", "-%.0f%%" % (float(m["evasion_penal"]) * 100.0)])
	# EL PAPEL DEL ESCUDO, derivado de los mismos numeros que lo producen. Es la unica traduccion
	# numero -> palabra del escudo y vive aqui, no en las tres pantallas que llaman a esta funcion.
	# Sin estas filas, elegir escudo volvia a ser mirar cual tiene la defensa mas alta.
	var ag: float = float(m.get("aggro_mult", 1.0))
	filas.append(["Atrae golpes", "×%.1f%s" % [Combatant.AGGRO_ESCUDO * ag,
		"" if is_equal_approx(ag, 1.0)
		else ("  (menos que lo normal)" if ag < 1.0 else "  (más que lo normal)")]])
	# Y LA AMENAZA QUE GENERA lo que haces con el (30/09): del pequeño al grande, cuanto sujetas a los enemigos.
	if m.has("amenaza_mult") and float(m["amenaza_mult"]) != 1.0:
		filas.append(["Genera amenaza", "×%.2f" % float(m["amenaza_mult"])])
	# Solo si de verdad ripostea: el escudo grande no lo hace y una fila con "0%" no dice nada.
	if float(m.get("contra_prob", 0.0)) > 0.0:
		filas.append(["Respuesta al bloquear", "%d%% de probabilidad de devolver el golpe con un %d%% del daño" % [
			roundi(float(m["contra_prob"]) * 100.0), roundi(float(m["contra_mult"]) * 100.0)]])
	return filas


# ============================================================
#  FICHA DE ARMADURA compartida
#  La armadura era la UNICA categoria sin su filas_*: vivia dentro de character_menu._armor_stats,
#  que ademas PINTA en vez de devolver, asi que la pantalla de combate no podia reusarla. Y esa
#  copia unica decia DOS cosas que no eran verdad, que es lo que se arregla aqui:
#
#    1) Ensenaba los valores A ESTRENAR. Upgrades.armor_piece_mods no sabe nada de durabilidad
#       (el desgaste lo aplica Game.ficha.armor_mods), asi que un peto al 60% ponia "21.87 de defensa"
#       cuando de verdad daba 19.68, y "11% de reduccion" cuando daba 9.9%. De ahi la sensacion
#       de que los numeros del personaje no cuadraban con los de las piezas.
#    2) La DEFENSA de una pieza no es lo que te da a TI. Combatant.def_value mete la defensa de la
#       armadura DENTRO de la base que multiplica tu Resistencia, asi que la misma pieza rinde
#       muchisimo mas en un tanque que en un mago (medido: x5.12 con Resistencia ~1030). Por eso
#       'Defensa para ti' es una fila aparte y no un adorno: es el numero que de verdad importa.
#
#  UN SOLO NUMERO POR CONCEPTO. La primera version enseñaba la cadena entera (valor de la pieza ->
#  con su desgaste -> lo que te da a ti) y sobraban dos tercios: lo que se mira es el ultimo. Asi
#  que con dueño se enseña SOLO el final, y el desgaste se sigue aplicando aunque ya no se vea.
#  Lo mismo con la reduccion: la pieza dice 11%, pero al conjunto le aporta un 2% (se promedia por
#  cobertura de slot), y ese 2% es el numero honesto.
#
#  'durabilidad' 0..1 (1.0 = a estrenar) y 'factor_res' = el multiplicador de Resistencia de quien
#  la lleva. factor_res <= 0 -> no hay dueño (tienda, baul), y entonces no existe un "para ti":
#  ahi se enseña el valor de la pieza, que es lo unico que se puede saber.
# ============================================================

const ARMOR_SLOT_LABELS := {
	ArmorData.Slot.CASCO: "Casco", ArmorData.Slot.PECHO: "Pecho",
	ArmorData.Slot.MANOS: "Manos", ArmorData.Slot.PANTALONES: "Pantalones",
	ArmorData.Slot.BOTAS: "Botas",
}

# 'factor_vol' = lo mismo para la DEFENSA MAGICA: el multiplicador de la Voluntad de quien la lleva.
static func filas_armadura(a: ArmorData, tier: int, rareza: int, mejoras: Dictionary,
		durabilidad: float = 1.0, factor_res: float = 0.0, factor_vol: float = 0.0) -> Array:
	if a == null:
		return []
	var tm: float = Game.desgaste.tier_mult(tier)
	var mods: Dictionary = Upgrades.armor_piece_mods(a, tm, rareza, mejoras, tier)
	var base: Dictionary = Upgrades.armor_piece_mods(a, tm, rareza, {}, tier)
	# El MISMO desgaste que aplica Game.ficha.armor_mods, no una cuenta paralela.
	var dur: float = Game.desgaste.durabilidad_mult(clampf(durabilidad, 0.0, 1.0))
	var def_estreno: float = float(mods["def"])
	var def_real: float = def_estreno * dur
	var mdef_estreno: float = float(mods["mdef"])
	var red_mag: float = float(mods["reduccion_magica"])

	var filas: Array = [["Ranura", str(ARMOR_SLOT_LABELS.get(int(a.slot), "?"))]]
	var red_estreno: float = float(mods["reduccion"])
	var cob: float = Game.desgaste.cobertura_de_pieza(a)
	if factor_res > 0.0:
		# CON DUEÑO: solo el numero final. La defensa ya multiplicada por su Resistencia, y la
		# reduccion ya ponderada por la cobertura del slot -- que es lo que esta pieza le suma al
		# conjunto, y no el 11% suyo, que a solas no se lo lleva nadie.
		filas.append(["Defensa física", "%.1f" % (def_real * factor_res)])
		filas.append(["Defensa mágica", "%.1f" % (mdef_estreno * dur * maxf(factor_vol, 1.0))])
		filas.append(["Reducción de daño", "+%s" % Mod._TBarrasMejora._pct1(red_estreno * dur * cob)])
		filas.append(["Reducción mágica", "+%s" % Mod._TBarrasMejora._pct1(red_mag * dur * cob)])
	else:
		# SIN DUEÑO (tienda, baul): no hay un "para ti" que calcular, asi que se enseña lo que la
		# pieza vale por si misma. DOS decimales: la DEF de una pieza es un numero pequeño (un peto
		# de cuero son 0.25) y con uno solo se redondea a "0.3" y parece otra cosa.
		filas.append(["Defensa física de la pieza",
			_con_mejoras("%.2f", float(base["def"]), def_estreno)])
		filas.append(["Defensa mágica de la pieza",
			_con_mejoras("%.2f", float(base["mdef"]), mdef_estreno)])
		# Con UN decimal: al redondear a entero, un 9.9% se lee "10%" y no hay quien lo cuadre.
		filas.append(["Reducción de la pieza", Mod._TBarrasMejora._pct1(red_estreno)])
		filas.append(["Reducción mágica de la pieza", Mod._TBarrasMejora._pct1(red_mag)])

	filas.append(["Velocidad", "×%.2f" % float(mods["vel_mult"])])
	if float(mods["evasion"]) > 0.0:
		filas.append(["Esquiva", "+%s" % Mod._TBarrasMejora._pct(float(mods["evasion"]))])
	if float(mods["crit_resist"]) > 0.0:
		filas.append(["Resistencia a críticos", "+%s" % Mod._TBarrasMejora._pct(float(mods["crit_resist"]))])
	if float(mods["resist_estados"]) > 0.0:
		# PONDERADA POR COBERTURA, por lo mismo que la reduccion de arriba: lo que esta pieza le
		# suma al conjunto es su parte, no el numero entero (que es "lo que daria si te cubriera de
		# arriba abajo" y no se lo lleva nadie con una sola pieza). Ver Upgrades.resist_de_armadura.
		filas.append(["Resistencia a estados", "+%s" % Mod._TBarrasMejora._pct1(float(mods["resist_estados"]) * cob)])
	filas.append(["Mejoras", "%d / %d" % [
		Upgrades.total_mejoras(mejoras), Upgrades.rareza_slots(rareza)]])
	return filas


# ============================================================
#  LOS NUMEROS "PARA TI"
#  La ficha de un objeto enseña el numero del OBJETO, y ese numero casi nunca es lo que suma en tu
#  personaje: el ataque del arma lo multiplica tu Fuerza, la defensa de la armadura tu Resistencia,
#  y la amplificacion de un baston es un multiplicador de tu Magia (sola no dice nada). Aqui viven
#  las dos cuentas que convierten lo uno en lo otro, para que las use quien pinte una ficha.
#
#  El ESCUDO no esta: su defensa se suma DESPUES del multiplicador (StatsMath.resolve_attack), o
#  sea que es plana y lo que pone su ficha YA es lo que te da. No hay nada que convertir.
# ============================================================

# EL DAÑO QUE PEGA ESTE GOLPE. El raw del arma por tu Fuerza y por su motion value, que es como lo
# calcula el combate (ver Combatant.atk): lo que se enseñaba antes era el raw pelado, y con eso un
# baston ponia "25.4" cuando de verdad arrea 22.6 -- y con Fuerza alta, tres veces mas.
#
# EL DESGASTE VA DENTRO, igual que en la armadura y por el mismo motivo: Game.ficha._hand_from se lo
# aplica al raw antes de metérselo al combatiente (`wm["raw"] * dur_mult`), asi que una ficha que
# lo ignore enseña el arma a estrenar y no la que llevas. Medido: con el baston al 60% la ficha
# decia 26.4 y el combate pegaba 23.8.
static func dano_arma(w: WeaponData, raw: float, pj: PersonajeData,
		durabilidad: float = 1.0) -> float:
	if w == null or pj == null:
		return raw
	return raw * Game.desgaste.durabilidad_mult(clampf(durabilidad, 0.0, 1.0)) \
		* StatsMath.ataque_factor(float(pj.fuerza), float(pj.destreza), w.escala_destreza) * w.motion_value


# EL HECHIZO CON EL QUE SE MIDE el ataque magico. Es el mas basico que hay: sin elemento, una sola
# frase y un solo golpe, asi que su daño es el poder magico pelado sin nada encima que lo enturbie.
# La ruta vive AQUI y en ningun otro sitio: si algun dia se cambia el hechizo de referencia, la
# ficha y lo que se mida contra ella siguen hablando de lo mismo.
const HECHIZO_REFERENCIA := "res://resources/spells/pulso_menor.tres"

# EL ATAQUE MAGICO, en la misma moneda que el ataque fisico. Un multiplicador ("×2.13") no se puede
# comparar con un ataque, asi que se convierte a daño con el hechizo de referencia. El numero que
# sale es EXACTAMENTE el 'magic_atk' pre-mitigacion de StatsMath.resolve_spell -- el paralelo justo
# del ataque fisico, que tambien es raw antes de la defensa del que lo recibe.
#
# 'amp' >= 0 usa la amplificacion de ESA pieza (fichas de un arma que aun no llevas puesta); por
# defecto, la del equipo que lleva ahora.
static func dano_magico(pj: PersonajeData, amp: float = -1.0) -> float:
	if pj == null:
		return 0.0
	var poder: float = Game.ficha.poder_magico(pj) if amp < 0.0 \
		else StatsMath.magia_factor(float(pj.magia)) * pj.base_magia_factor * amp
	if not ResourceLoader.exists(HECHIZO_REFERENCIA):
		return poder   # sin el hechizo no hay con que medir: al menos no revienta
	var sp: SpellData = load(HECHIZO_REFERENCIA) as SpellData
	# dano_mostrado() lleva dentro el SPELL_DAMAGE_MULT global; poder_magico NO (a proposito, ver
	# Game.ficha.poder_magico). Multiplicarlos es la cuenta canonica, la misma que usa el tooltip de un
	# hechizo en combate.
	return sp.dano_mostrado() * poder if sp != null else poder


# El multiplicador que la Resistencia de 'pj' aplica a TODA la defensa (la suya y la de la
# armadura). La formula no se reescribe: defense_jugador con base 1.0 devuelve ese factor.
static func factor_resistencia(pj: PersonajeData) -> float:
	if pj == null:
		return 0.0
	var ab := Abilities.new()
	ab.resistencia = int(pj.resistencia)
	return StatsMath.defense_jugador(ab, 1.0)


# Su gemelo para la DEFENSA MAGICA: lo que la Voluntad de 'pj' multiplica (la suya y la de la armadura).
static func factor_voluntad(pj: PersonajeData) -> float:
	if pj == null:
		return 0.0
	var ab := Abilities.new()
	ab.voluntad = int(pj.voluntad)
	return StatsMath.magic_jugador(ab, 1.0)


# "14.5 + (6.1) = 20.6". El BASE ya lleva dentro el tier y la rareza de ESTE objeto (no es el
# numero del .tres); lo que va ENTRE PARENTESIS es lo que ponen las mejoras. Sin mejoras, el
# numero a secas. Copia de character_menu._con_mejoras, que delega aqui.
static func _con_mejoras(fmt: String, base: float, total: float) -> String:
	if absf(total - base) < 0.005:
		return fmt % total
	return "%s + (%s) = %s" % [fmt % base, fmt % (total - base), fmt % total]
