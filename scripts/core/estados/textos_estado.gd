# ============================================================
# TEXTOS: numeros, articulos, bonus, frases de efecto, efecto legible, pasivas del portador, iconos y chips de grupo
# (tema de status_effects.gd: solo funciones estaticas; desde fuera, por su clase)
# ============================================================
extends RefCounted

const Mod = preload("res://scripts/core/status_effects.gd")


# PLATOS: 20 minutos de mapa. No es un numero suelto — son los turnos que caben en 20 min al ritmo
# del reloj de fuera de combate (Game.estados_mapa.SEG_POR_TURNO_FUERA = 5 s), y esta escrito asi para que
# cambiar ese reloj no deje los platos durando otra cosa. Dentro de una pelea gastan un turno por
# turno como cualquier estado, que en 20 min de comida no se nota.
# Nombre bonito de cada habilidad base, para los textos de los platos. Las claves son las del
# sub-dict 'hab_mult' y coinciden con las propiedades de Abilities (asi Combatant.hab() lee la
# habilidad por el mismo nombre que aparece en la ficha).
const NOMBRE_HABILIDAD := {
	"fuerza": "Fuerza", "resistencia": "Resistencia", "destreza": "Destreza",
	"agilidad": "Agilidad", "magia": "Magia", "voluntad": "Voluntad",
}


# LA TABLA DE BONUS (06/11, pase de textos): [clave, etiqueta, articulo]. La comparten la ficha del chip
# (Instance.resumen), el formato corto (efecto_legible) y la frase de los platos (efecto_frase).
const BONUS_MULT := [
	["atk_mult", "Ataque físico", "el"], ["def_mult", "Defensa física", "la"], ["mdef_mult", "Defensa mágica", "la"], ["spd_mult", "Velocidad", "la"],
	["hp_mult", "Vida máxima", "la"],
	["dmg_taken_mult", "Daño recibido", "el"], ["heal_recv_mult", "Curación recibida", "la"],
	["aggro_mult", "Amenaza", "la"],
	["dmg_dealt_mult", "Daño infligido", "el"], ["spell_dmg_mult", "Daño mágico", "el"],
	["mana_coste_mult", "Coste de los hechizos", "el"], ["mp_kill_mult", "Maná al derrotar a un enemigo", "el"],
	["mp_regen_mult", "Regeneración de maná", "la"], ["dot_taken_mult", "Daño con el tiempo recibido", "el"],
	["energia_regen_mult", "Energía recuperada", "la"],
	["drop_mult", "Probabilidad de botín", "la"],
]
# Los ADITIVOS: puntos porcentuales, no multiplicadores. Un "+5% crítico" no es un x1.05, y pasarlo por la formula de
# los multiplicadores lo pintaria como "-95%".
const BONUS_FLAT := [
	["crit_flat", "Probabilidad de crítico", "la"], ["evade_flat", "Esquiva", "la"],
	["precision_flat", "Acierto", "el"],
	["status_resist_flat", "Resistencia a estados", "la"],
	["drop_doble_flat", "Probabilidad de botín doble", "la"],
]


# Un numero para leer: coma decimal, hasta 2 decimales, sin ceros de mas (igual que el registro de la pelea).
static func num(x: float) -> String:
	var s: String = ("%.2f" % x).rstrip("0").rstrip(".")
	return ("0" if s == "-0" else s).replace(".", ",")


# "el Veneno" / "la Quemadura"; con 'a' delante, "al Veneno" / "a la Quemadura". Los nombres de estado que acaban en -a
# son femeninos (Quemadura, Ceguera, Marca); el resto, masculinos (Veneno, Sangrado, Mojado).
static func con_articulo(nombre: String, con_a: bool) -> String:
	var fem: bool = nombre.ends_with("a")
	if con_a:
		return ("a la " if fem else "al ") + nombre
	return ("la " if fem else "el ") + nombre


# LOS BONUS DE UN ESTADO, en piezas: [[etiqueta, valor, es_porcentaje, articulo]], en el orden en que se leen (las
# habilidades base primero: es lo mas gordo que hacen los platos). Lo comparten el formato corto (efecto_legible) y la
# frase al estilo de Genshin (efecto_frase).
# 'mult' = el nivel concreto de esta aplicacion (StatusApplication.mult), o 0 para el del catalogo.
# 'escala' = el tier del plato (1.2 = el T2, que aprieta un 20% mas).
# (16/12) EL ATAQUE DE UN ENEMIGO es uno para todo: un estado que le cambia el Ataque (atk_mult) le toca el fisico y el
# magico (Combatant.atk_magico). En los nuestros solo el fisico. Asi cada ficha dice lo que pasa de verdad.
static func etiqueta(e: Array, a_enemigo: bool) -> String:
	return "Ataque físico y Ataque mágico" if a_enemigo and str(e[0]) == "atk_mult" else String(e[1])


static func _bonus(id: int, mult: float = 0.0, escala: float = 1.0, a_enemigo: bool = false) -> Array:
	var d: Dictionary = Mod.def(id)
	var etiquetas: Array = BONUS_MULT
	var etiquetas_flat: Array = BONUS_FLAT
	var out: Array = []
	for clave in (d.get("hab_mult", {}) as Dictionary):
		out.append([str(NOMBRE_HABILIDAD.get(clave, clave)), (float(d["hab_mult"][clave]) - 1.0) * 100.0 * escala, true, "la"])
	for e in etiquetas:
		if d.has(e[0]):
			var m: float = mult if mult > 0.0 else float(d[e[0]])
			out.append([etiqueta(e, a_enemigo), (m - 1.0) * 100.0 * escala, true, e[2]])
	for e in etiquetas_flat:
		if d.has(e[0]):
			out.append([e[1], float(d[e[0]]) * 100.0 * escala, true, e[2]])
	if d.has("mochila_extra"):
		out.append(["Carga", float(d["mochila_extra"]) * escala, false, "la"])
	return out


# EL MISMO EFECTO EN UNA FRASE, al estilo de la comida de Genshin (06/11, lo eligio el jefe): "aumenta la Agilidad de
# quien se lo come en un 12 %, su Probabilidad de crítico en un 6 % y su Esquiva en un 6 %". 'quien' = "quien se lo
# come", "quien lo bebe"... "" si el estado no mueve ningun numero (entonces lo cuenta su descripcion).
static func efecto_frase(id: int, quien: String, escala: float = 1.0) -> String:
	var bonus: Array = _bonus(id, 0.0, escala)
	if bonus.is_empty():
		return ""
	var trozos: Array = []
	var signo_antes: int = 0
	for i in bonus.size():
		var p: Array = bonus[i]
		var v: float = float(p[1])
		var signo: int = 1 if v >= 0.0 else -1
		var cuanto: String = ("en un %d %%" if bool(p[2]) else "en %d") % absi(roundi(v))
		var art: String = String(p[3])
		var s: String
		if i == 0:
			# "aumenta la Agilidad de quien se lo come en un 12 %"
			s = "%s %s %s de %s %s" % ["aumenta" if signo > 0 else "reduce", art, String(p[0]), quien, cuanto]
		elif signo != signo_antes:
			s = "%s su %s %s" % ["aumenta" if signo > 0 else "reduce", String(p[0]), cuanto]
		else:
			s = "su %s %s" % [String(p[0]), cuanto]
		trozos.append(s)
		signo_antes = signo
	if trozos.size() == 1:
		return String(trozos[0])
	return ", ".join(trozos.slice(0, trozos.size() - 1)) + " y " + String(trozos[trozos.size() - 1])


# QUE hace un estado, en una frase corta y con el NOMBRE de lo que toca ("Defensa -25 %"), para las
# fichas. Sin el nombre, un "(30%, -25%)" no dice si el -25% es probabilidad, daño o duracion.
# 'mult' = el nivel concreto de esta aplicacion (StatusApplication.mult), o 0 para el del catalogo.
# 'escala' = el tier del plato (1.2 = el T2, que aprieta un 20% mas). Escala el BONUS, igual que
# Instance.escala, para que la ficha del plato T2 diga +12% y no +10%.
static func efecto_legible(id: int, mult: float = 0.0, escala: float = 1.0, a_enemigo: bool = false) -> String:
	var d: Dictionary = Mod.def(id)
	var partes: Array = []
	for p in _bonus(id, mult, escala, a_enemigo):
		partes.append(("%s %+d %%" if bool(p[2]) else "%s %+d") % [String(p[0]), roundi(float(p[1]))])
	# Formato corto de la guia de textos (06/11): "Agilidad +12 % · Esquiva +6 %". Si se acumula, lo de aqui es POR
	# acumulacion (el chip ya enseña el total): sin decirlo, la ficha ponia -5 % y el chip -10 % del mismo Pegajoso.
	if not partes.is_empty():
		return " · ".join(partes) + (" por acumulación" if int(d.get("max_stacks", 1)) > 1 else "")
	# (12/12) los que no tenian que decir (salian sin explicar en el bloque de las descripciones), mirados en el codigo
	if bool(d.get("cristal", false)):   # (13/12) Cristal (Shock termico): scripts/core/combatant/cristal.gd
		return "el siguiente golpe que recibe, de quien sea, le hace el doble de daño y rompe el cristal; si no le golpean, se rompe solo al empezar su turno"
	if bool(d.get("derriba", false)):   # Combatant: se levanta al llegarle el turno; ataque_enemigo: todo le entra por la espalda
		return "pierde su siguiente turno levantándose, y todos los golpes que recibe cuentan como por la espalda"
	if bool(d.get("desarmado", false)):   # Combatant.desarmado()
		return "no puede usar sus habilidades de arma; sus hechizos, sí"
	if float(d.get("stun_prob_mult", 0.0)) > 1.0:   # Electrizado: Combatant (prob de aturdir que recibe)
		return "la probabilidad base de que le sumen cargas a la barra de Aturdido aumenta en un %d %%" % roundi((float(d["stun_prob_mult"]) - 1.0) * 100.0)
	# Mojado (+50 % de Rayo), Quemadura (+50 % de Agua, Viento y Rayo: el shock): el siguiente golpe de esos elementos le
	# hace mas y GASTA el estado (Combatant.consumir_amplificadores). La Quemadura, ademas, quema cada turno.
	var amp: Dictionary = load("res://scripts/core/elements.gd").AMPLIFICA_POR_ESTADO.get(id, {})
	if not amp.is_empty():
		var els: Array = []
		var cuanto: int = 0
		for el in amp:
			els.append(load("res://scripts/core/elements.gd").nombre(el))
			cuanto = roundi((float(amp[el]) - 1.0) * 100.0)
		var lista_e: String = els[0] if els.size() == 1 else ", ".join(PackedStringArray(els.slice(0, els.size() - 1))) + " o " + String(els[-1])
		var t_amp: String = "el siguiente golpe de %s que recibe le hace un %d %% más de daño y le quita %s" % [lista_e, cuanto,
			con_articulo(String(d.get("nombre", "")), false)]
		return ("recibe daño al comienzo de cada turno; " + t_amp) if bool(d.get("dot", false)) else t_amp
	if bool(d.get("is_stun", false)):
		# (12/12, el jefe: "esto es mentira, especifica que hace el Miedo, di que tiene prob de disiparse") Combatant:
		# al llegarle el turno tira disipa_prob ANTES de perderlo: si sale, se le quita y actua con normalidad.
		if float(d.get("disipa_prob", 0.0)) > 0.0:
			return "pierde sus turnos, pero al empezar cada uno tiene un %d %% de probabilidad de que se le pase y actuar con normalidad" % roundi(
				float(d["disipa_prob"]) * 100.0)
		return "no puede actuar"
	if bool(d.get("dot", false)):
		return "recibe daño al comienzo de cada turno"
	if bool(d.get("heal", false)):
		return "recupera vida al comienzo de cada turno"
	if bool(d.get("mana_heal", false)):
		return "recupera maná al comienzo de cada turno"
	if bool(d.get("silencia", false)):
		return "no puede usar habilidades ni hechizos"
	if bool(d.get("enraiza", false)):
		return "no puede atacar ni usar habilidades, pero sí lanzar hechizos"
	if bool(d.get("enrosca", false)):
		return "no puede moverse ni hacer nada más que pasar el turno"
	if bool(d.get("pega", false)):
		return "se le adhiere y le quita vida en cada turno"
	if float(d.get("paralisis", 0.0)) > 0.0:
		return "puede perder cada uno de sus turnos"
	if float(d.get("picor", 0.0)) > 0.0:
		return "pierde energía al comienzo de cada turno"
	if bool(d.get("sin_objetos", false)):
		return "no puede usar objetos"
	if float(d.get("seguimiento_pct", 0.0)) > 0.0:
		# (12/12, el jefe: "escolta es un porcentaje del daño del basico y aplica el basico como tal"): muertes.gd lo
		# resuelve como un BASICO por ese %. 'mult' > 0 = el % que le da la habilidad (Entrada fuerte).
		return "acompaña cada ataque del aliado al que escolta con un ataque básico que inflige un %d %% de su daño" % roundi(
			(mult if mult > 0.0 else float(d["seguimiento_pct"])) * 100.0)
	return ""


# UN CHIP por estado, aunque tenga varias instancias. Los estados 'independent' (Pegajoso,
# Sangrado) crean una Instance por aplicacion, asi que la UI pintaba cuatro iconos iguales en fila
# y no habia forma de saber cuanto le quedaba a cada uno.
#
# 'insts' = todas las instancias del MISMO estado. Devuelve
# [etiqueta, tooltip, icono, color, ultimo_turno]:
#   - etiqueta: los stacks SUMADOS y los turnos del que MAS le queda (el estado no se te va hasta
#     que caduca el ultimo), y en los DoT el daño total de todas juntas.
#   - tooltip: la ficha de la instancia mas larga + una linea con lo que le queda a cada una, que
#     es justo el dato que se perdia al agrupar.
#   - icono y color: para pintarlo como CHIP con recuadro (ver scripts/ui/status_chip.gd).
#   - ultimo_turno: le queda UN turno y se va. La UI lo hace parpadear, que es como se avisa de
#     que se acaba desde que el chip no lleva escrito lo que le queda.
#
# Los tres ultimos van al final para que quien solo queria [etiqueta, tooltip] siga funcionando
# sin tocar nada (los espejos leen estos mismos arrays y comprueban el size()).
# El chip va como [etiqueta, tooltip, icono (emoji), color, ultimo turno, CLAVE del icono pixel]. El emoji se queda: lo
# usan el registro, la red y CombatFX (que busca el estado por el). La clave es el nombre del Id en minusculas, el
# PNG de assets/ui/estados (05/11: los iconos en pixel art; StatusChip.de_par).
# EL TEXTO DE LAS PASIVAS DE LA CHUPASIMAS (18/11, aprobado tal cual: "si, asi"), con los numeros de 'quien' (guia de
# textos: "quien la tiene", cada % dice de que, los limites en frase aparte al final).
static func texto_pasiva_portador(id_p: int, quien) -> PackedStringArray:
	var out: PackedStringArray = []
	if id_p == Mod.Id.COSTRA_SANGRE:
		var agua: float = float(quien.costra_resist.get(Elementos.Elemento.AGUA, 1.0))
		var rayo: float = float(quien.costra_resist.get(Elementos.Elemento.RAYO, 1.0))
		var partes: Array = ["recibe un %d %% menos de daño físico" % roundi((1.0 - quien.costra_fisico) * 100.0)]
		if agua > 1.0:
			partes.append("un %d %% más de Daño de Agua" % roundi((agua - 1.0) * 100.0))
		var frase: String = "Mientras tiene escudo, " + ", ".join(partes)
		if is_equal_approx(rayo, 1.0):
			frase += " y el Daño de Rayo le afecta con normalidad."
		else:
			frase += "."
		out.append("Lo que drena quien la tiene, con Drenaje o mientras está adherida a alguien, se le convierte en un escudo equivalente al %d %% de lo drenado. %s Si un golpe le rompe el escudo, los siguientes golpes ya no se ven afectados." % [
			roundi(quien.costra_sangre * 100.0), frase])
		out.append("El escudo no puede superar su vida máxima.")
	elif id_p == Mod.Id.ALMA_INMORTAL or id_p == Mod.Id.MURO_PARA:   # (14/12)
		out.append_array(load("res://scripts/core/estados/tabla_estados_minotauro.gd").texto(id_p, quien))
	elif id_p == Mod.Id.BEBE_LUZ:
		out.append("Por cada personaje que esté A oscuras, la velocidad de quien la tiene aumenta en un %d %% y el daño que inflige aumenta en un %d %%." % [
			roundi(quien.bebe_luz_vel * 100.0), roundi(quien.bebe_luz_dano * 100.0)])
	elif id_p == Mod.Id.RACIMO:
		out.append("Quien la tiene recibe un %d %% menos de daño. Cada cría suya derrotada reduce este efecto en un %d %%; con %d derrotadas, desaparece." % [
			roundi(quien.racimo_reduce * 100.0), roundi(quien.racimo_por_cria * 100.0),
			ceili(quien.racimo_reduce / maxf(quien.racimo_por_cria, 0.001) - 0.001)])
		out.append("Al empezar cada uno de sus turnos suelta una cría, sin gastar el turno.")
		out.append("Hasta un máximo de %d crías a la vez." % quien.crias_tope)
	elif id_p == Mod.Id.PACIENCIA:
		out.append("Al acabar cada uno de sus turnos, quien la tiene se funde con las sombras: no se le puede elegir como objetivo y solo le alcanzan los ataques en área. Recibir un golpe o atacar le saca de ellas.")
		out.append("Cada turno suyo que empieza aún en las sombras le da una carga. Con %d cargas, su ataque de ese turno inflige un %d %% más de daño y las cargas vuelven a 0." % [
			quien.paciencia_turnos, roundi(quien.paciencia_extra * 100.0)])
		out.append("Si le golpean, ese turno no suma carga, pero no pierde las que tenía.")
		out.append("Cada vez que uno de sus ataques acierta a alguien con la Marca de la luna, gana una carga más (una por ataque).")
	elif id_p == Mod.Id.FASES_LUNA:
		out.append("Cada uno de sus turnos cambia la fase de la luna: nueva, creciente, llena y menguante, y vuelta a empezar.")
		out.append("Luna nueva: los golpes no le sacan de las sombras. Luna creciente: su velocidad aumenta en un %d %%. Luna llena: el daño mágico que inflige aumenta en un %d %% y sus habilidades de carga salen sin esperar al turno siguiente. Luna menguante: recupera un %d %% de su vida máxima." % [
			roundi(quien.luna_vel * 100.0), roundi(quien.luna_magia * 100.0), roundi(quien.luna_cura * 100.0)])
		if quien.fase_luna >= 0:
			out.append("Ahora: luna %s." % ["nueva", "creciente", "llena", "menguante"][clampi(quien.fase_luna, 0, 3)])
	elif id_p == Mod.Id.LUZ_LUNA:
		out.append("La luz de la luna le protege: el Daño de Luz le afecta con normalidad, en vez de hacerle más daño como al resto de los acechadores.")
		out.append("En luna menguante, recupera un %d %% de su vida máxima al empezar su turno." % roundi(quien.luna_cura * 100.0))
	elif id_p == Mod.Id.NOCHE_LUNA:
		out.append("Cada turno suyo cambia la fase de la luna: nueva, creciente, llena y menguante, y vuelta a empezar.")
		out.append("Luna nueva: su Esquiva aumenta en un %d %%. Luna creciente: su Velocidad aumenta en un %d %%. Luna llena: el daño mágico que inflige aumenta en un %d %% y, si está recitando, recita dos frases en ese turno (un hechizo de una sola frase se lanza ese mismo turno). Luna menguante: recupera un %d %% de su vida máxima al empezar su turno." % [
			roundi(quien.runa_luna_esq * 100.0), roundi(quien.luna_vel * 100.0), roundi(quien.luna_magia * 100.0),
			roundi(quien.luna_cura * 100.0)])
		if quien.fase_luna >= 0:
			out.append("Ahora: luna %s." % ["nueva", "creciente", "llena", "menguante"][clampi(quien.fase_luna, 0, 3)])
	elif id_p == Mod.Id.SED_MANA:
		out.append("Al elegir a quién atacar, prefiere a los que tienen más Maná máximo: la probabilidad de atacar a cada uno se multiplica por su Maná máximo frente a la media de su grupo.")
		# (contraccion: «de el doble» -> «del doble»)
		out.append(("Esa probabilidad no baja de %s ni pasa de %s." % [_veces(SED_MANA_MIN), _veces(SED_MANA_MAX)]).replace(" de el ", " del "))
	return out


static func _veces(x: float) -> String:
	if is_equal_approx(x, 0.5):
		return "la mitad"
	if is_equal_approx(x, 2.0):
		return "el doble"
	return "x" + num(x)


# SED DE MANA (18/11): el peso de objetivo de cada uno, por su mana maximo frente a la media, entre estos dos.
const SED_MANA_MIN := 0.5
const SED_MANA_MAX := 2.0


# (20/11) La del chip de UNA instancia: la de su id, salvo NOCHE_LUNA, que enseña la lunita de su fase (su magnitud).
static func clave_icono_de(inst: Mod.Instance) -> String:
	if inst.id() == Mod.Id.NOCHE_LUNA:
		return "noche_luna_%d" % clampi(int(inst.magnitude), 0, 3)
	return clave_icono(inst.id())


static func clave_icono(id: int) -> String:
	var k = Mod.Id.find_key(id)
	return String(k).to_lower() if k != null else ""


static func chip_de_grupo(insts: Array, quien = null) -> Array:
	if insts.is_empty():
		return ["", "", "", Color.WHITE, false, ""]
	var larga: Mod.Instance = insts[0]
	var stacks_tot: int = 0
	var dot_tot: float = 0.0
	var turnos: PackedStringArray = []
	for e in insts:
		if e.turns > larga.turns:
			larga = e
		stacks_tot += maxi(1, e.stacks)
		dot_tot += e.dot_damage() + e.heal_amount() + e.mana_amount()
		turnos.append(e.duracion_texto())
	# LAS BRASAS (Quemadura, Rescoldo): arde solo la mas fuerte; el chip enseña esa, no la suma.
	if String(larga.d.get("stack_mode", "")) == "brasas":
		var fuerte: Mod.Instance = insts[0]
		for e in insts:
			if e.magnitude > fuerte.magnitude:
				fuerte = e
		return [fuerte.etiqueta(), fuerte.resumen(quien) + "\n\n%d quemaduras a la vez (arde la más fuerte): %s" % [
			insts.size(), ", ".join(turnos)], str(fuerte.d.get("icono", "?")), fuerte.d.get("color", Color.WHITE),
			larga.turns == 1, clave_icono(fuerte.id())]
	var ic: String = str(larga.d.get("icono", "?"))
	var col: Color = larga.d.get("color", Color.WHITE)
	# Se mira el que MAS le queda, igual que la etiqueta: mientras siga vivo uno, el estado sigue
	# puesto. Los permanentes (turns < 0) no parpadean nunca: no se van solos.
	var ultimo: bool = larga.turns == 1
	if insts.size() == 1:
		return [larga.etiqueta(), larga.resumen(quien), ic, col, ultimo, clave_icono_de(larga)]

	# Mismo formato corto que etiqueta(): icono, stacks y lo que le queda. El daño total de todas
	# las instancias juntas y el desglose por aplicacion van al tooltip, aqui debajo.
	var etq: String = "%sx%d %s" % [ic, stacks_tot, larga.duracion_texto()]
	var tip: String = larga.resumen(quien) + "\n\n%d aplicaciones: %s" % [
		insts.size(), ", ".join(turnos)]
	return [etq, tip, ic, col, ultimo, clave_icono(larga.id())]
