# ============================================================
# LOS TEXTOS: log del hechizo, desglose, amplificadores, imbuiciones y elementos
# (tema de combat_magia.gd: combat.magia.textos_magia; llega a el por _mag)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _mag:
	get: return _pantalla.magia


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# CUENTA en el log un hechizo ya resuelto y devuelve el daño TOTAL.
#   res_area -> resultados de la fase de area (el principal SIEMPRE el primero).
#   res_reb  -> resultados de los rebotes, en orden.
# El log solo guarda LOG_MAX lineas, y una Descarga sobre 4 enemigos son 18 impactos: en
# multi-objetivo se cuenta UNA LINEA POR FASE (area / rebotes / estados / total), nunca una
# por golpe. El rastro golpe a golpe se ve en la consola.
func _log_hechizo(spell: SpellData, res_area: Array, res_reb: Array, foco: float) -> float:
	var total: float = 0.0
	for r in res_area + res_reb:
		total += float(r.dano)
	var foco_txt: String = "  🔮Foco arcano +%d%% (quedan %d)" % [
		roundi(Combatant.FOCO_BONUS * 100.0), _mag._lanza().foco_cargas] if foco > 1.0 else ""

	# MONO-OBJETIVO: el formato de siempre, intacto (Tormenta, Bola de Fuego...).
	if not spell.es_multiobjetivo():
		var r0: Dictionary = res_area[0]
		if spell.es_multigolpe():
			_pantalla._set_log("🌩 %s descarga %d golpes sobre %s: %s" % [
				spell.nombre, int(r0.golpes), _pantalla._etq(r0.c), " · ".join(r0.trail)])
			if not res_reb.is_empty():
				var saltos: Array = []
				for r in res_reb:
					saltos.append("%s (%s%s)" % [_pantalla._etq(r.c), _pantalla._n(float(r.dano)), _mult_sufijo(float(r.mult))])
				_pantalla._set_log("↪ Los golpes que sobraban saltan a %s" % ", ".join(saltos))
			_pantalla._set_log("… %s de daño en total.%s" % [_pantalla._n(total), foco_txt])
		else:
			# El 💥 del critico: en los multigolpe ya iba dentro del rastro, pero un hechizo de UN
			# golpe no pinta rastro y el critico no se veia por ningun lado — solo intuias que habia
			# pasado algo porque el numero salia mas gordo de lo normal.
			_pantalla._set_log("🔥 %s impacta a %s y le inflige %s de daño.%s%s%s" % [
				spell.nombre, _pantalla._etq(r0.c), _pantalla._n(total),
				"  ¡Crítico! 💥" if bool(r0.get("crit", false)) else "",
				_elem_txt(float(r0.mult)), foco_txt])
		return total

	# MULTI-OBJETIVO: "Nombre (daño)" por enemigo, en una linea.
	var partes: Array = []
	for r in res_area:
		# El 💥 por objetivo: en un area, uno puede comerse el critico y los demas no.
		partes.append("%s (%s%s%s)" % [_pantalla._etq(r.c), "💥" if bool(r.get("crit", false)) else "",
			_pantalla._n(float(r.dano)), _mult_sufijo(float(r.mult))])
	_pantalla._set_log("%s %s alcanza a %s" % [Elementos.icono(spell.elemento), spell.nombre, ", ".join(partes)])
	if not res_reb.is_empty():
		var reb: Array = []
		for r in res_reb:
			# Los repetidos se listan tal cual: que se vea cuando la cadena insiste en el mismo.
			reb.append("%s (%s%s)" % [_pantalla._etq(r.c), _pantalla._n(float(r.dano)), _mult_sufijo(float(r.mult))])
		_pantalla._set_log("↯ Rebota ×%d: %s" % [reb.size(), ", ".join(reb)])
	# Estados PLEGADOS: una linea por estado con todos los que lo cogieron, no una por enemigo.
	var por_estado: Dictionary = {}
	for r in res_area + res_reb:
		for id in r.estados:
			if not por_estado.has(id):
				por_estado[id] = []
			if not por_estado[id].has(_pantalla._etq(r.c)):
				por_estado[id].append(_pantalla._etq(r.c))
	for id in por_estado:
		_pantalla._set_log("✨ %s: %s" % [
			String(StatusEffects.def(int(id)).get("nombre", "?")), ", ".join(por_estado[id])])
	_pantalla._set_log("… %s de daño en total.%s" % [_pantalla._n(total), foco_txt])
	return total


# Desglose de una habilidad MULTI-GOLPE en dos lineas, COMPARTIDO por tus habilidades y las del
# enemigo (el problema -"6 golpes, 0 de daño" no dice nada- y la solucion son los mismos).
#   titulo    -> lo que va antes de los golpes en la linea 1 ("Rafaga → 2. Slime", "2. Rata usa Frenesi").
#   rastro    -> [{t: token, c: Combatant}] en orden de golpe; token = "4.21" / "falla" / "💥9.80".
#   tocados   -> objetivos alcanzados (para el reparto y para saber si es multi-objetivo).
#   sin_dar   -> linea 2 a devolver si no conecto NINGUN golpe (el llamante la redacta: "le has"/"te ha").
#   sufijo    -> extra que se pega al final de la linea de daño (desglose de imbuicion del jugador; "" en el enemigo).
# Emite la LINEA 1 (el rastro) y DEVUELVE la LINEA 2, que el llamante remata con sus extras
# (estados, guardia, mana...) antes de mandarla al log. _etq() numera enemigos y deja pelados a los
# aliados, asi que la misma funcion etiqueta bien en los dos sentidos.
func _log_desglose(titulo: String, rastro: Array, tocados: Array, dano_por_obj: Dictionary,
		total: float, sin_dar: String, sufijo: String = "") -> String:
	var multi: bool = tocados.size() > 1
	var aciertos: int = 0
	var toks: Array = []
	for g in rastro:
		if String(g["t"]) != "falla":
			aciertos += 1
		toks.append("%s (%s)" % [g["t"], _pantalla._etq(g["c"])] if multi else String(g["t"]))
	if not toks.is_empty():
		_pantalla._set_log("⚔ %s:  %s" % [titulo, " · ".join(toks)])
	if total <= 0.0:
		return sin_dar
	if multi:
		var partes: Array = []
		for c in tocados:
			partes.append("%s (%s)" % [_pantalla._etq(c), _pantalla._n(float(dano_por_obj.get(c, 0.0)))])
		return "… %s de daño en total: %s%s" % [_pantalla._n(total), ", ".join(partes), sufijo]
	if rastro.size() <= 1:
		return "… %s de daño.%s" % [_pantalla._n(total), sufijo]
	return "… %s de daño en total (aciertan %d de %d golpes).%s" % [_pantalla._n(total), aciertos, rastro.size(), sufijo]


# Un golpe de 'elem' gasta los estados que lo amplificaban (Rayo sobre Mojado). Solo se
# anuncia en la consola: en el log del combate seria una linea por golpe.
func _gastar_amplificadores(objetivo: Combatant, elem: int) -> void:
	if elem == Elementos.Elemento.NINGUNO:
		return
	for nom in objetivo.consumir_amplificadores(elem):
		print("[estado] el golpe de %s GASTA el %s de %s (el x1.5 no se repite)" % [
			Elementos.nombre(elem), nom, _pantalla._etq(objetivo)])


# Feedback elemental de UN golpe, compacto, para el rastro del log ("⚡4.1×1.5").
func _mult_sufijo(mult: float) -> String:
	if mult > 1.01 or mult < 0.99:
		return "×" + _pantalla._n(mult)
	return ""


# DESGLOSE de un daño ya hecho: cuanto fue fisico y cuanto lo puso la IMBUICION ("" si no hay
# imbuicion). El daño elemental va DENTRO del total, no encima: por eso se resta en vez de
# sumarse. Ej con un total de 38.16:  "(27.29 físico + 💧10.87 de Agua ×1.5)".
func _desglose_imbue(total: float, dmg_imbue: float, mult_imbue: float) -> String:
	if dmg_imbue <= 0.0:
		return ""
	return "  (%s físico + %s%s de %s%s)" % [
		_pantalla._n(maxf(0.0, total - dmg_imbue)), Elementos.icono(_pantalla._player.imbue_elemento), _pantalla._n(dmg_imbue),
		Elementos.nombre(_pantalla._player.imbue_elemento), _mult_sufijo(mult_imbue)]


# Lo mismo para UN golpe suelto, a partir del result de resolve_attack.
# 'escala' = el dano_mult de la habilidad (escala el golpe entero, y con el la porcion).
func _imbue_dmg_txt(result: Dictionary, escala: float = 1.0) -> String:
	return _desglose_imbue(float(result.damage) * escala,
		float(result.get("dmg_imbue", 0.0)) * escala,
		float(result.get("mult_imbue", 1.0)))


# Feedback elemental de un GOLPE FISICO ya resuelto, para LAS DOS RAMAS del combate.
#
# Existe porque la rama del enemigo se lo callaba: el slime de fuego aplicaba su ×1.5 contra un
# cuerpo imbuido de agua y el log decia "te ataca por 12.40" a secas, con lo que el jugador no tenia
# forma de enterarse de que su manto estaba haciendo algo. Y esa es justo la trampa de las ramas
# espejo: arreglar solo la mia deja la mitad del sistema invisible.
#
# 'elem' es el elemento del ATACANTE (Combatant.elemento_ataque). En el jugador es siempre NINGUNO
# -- su parte elemental sale de la imbuicion y la cuenta _desglose_imbue -- asi que aqui devuelve "".
func _elem_golpe_txt(result: Dictionary, elem: int) -> String:
	if elem == Elementos.Elemento.NINGUNO:
		return ""
	var txt: String = _elem_txt(float(result.get("mult_elem", 1.0)))
	if txt == "":
		return ""   # neutro: no se dice nada, como en los hechizos
	return "  %s%s" % [Elementos.icono(elem), txt.strip_edges()]


# Lo mismo para una habilidad enemiga, que puede tocar a VARIOS con multiplicadores distintos
# (un area de fuego contra un grupo donde solo uno lleva el manto de agua). Si a todos les entro
# igual se dice una vez y en corto; si no, se dice por nombre, que es la unica forma de que el
# jugador sepa a quien le esta sirviendo su manto.
func _elem_reparto_txt(elem: int, mult_por_obj: Dictionary) -> String:
	if elem == Elementos.Elemento.NINGUNO or mult_por_obj.is_empty():
		return ""
	var notas: PackedStringArray = []
	var iguales: bool = true
	var primero: float = -1.0
	for c in mult_por_obj:
		var m: float = float(mult_por_obj[c])
		if primero < 0.0:
			primero = m
		elif not is_equal_approx(m, primero):
			iguales = false
		if _elem_txt(m) != "":
			notas.append("%s%s" % [c.nombre, _elem_txt(m)])
	if notas.is_empty():
		return ""
	if iguales:
		return "  %s%s" % [Elementos.icono(elem), _elem_txt(primero).strip_edges()]
	return "  %s %s" % [Elementos.icono(elem), ", ".join(notas)]


# Feedback elemental de un hechizo de UN solo golpe. OJO: GDScript no soporta %g.
func _elem_txt(mult: float) -> String:
	if mult > 1.01:
		return "  ¡DÉBIL! ×" + _pantalla._n(mult)
	if mult < 0.99:
		return "  resiste ×" + _pantalla._n(mult)
	return ""


# Gasta UN uso de la imbuicion. Lo llaman las acciones que ATACAN (basico y habilidades que
# pegan), NUNCA el paso del turno: asi recitar un conjuro largo, defenderte o beber no te funde
# el filo antes de haberlo usado. Se llama DESPUES de resolver el ataque (el golpe que la gasta
# tambien se beneficia de ella).
func _gastar_imbue() -> void:
	if _pantalla._player.consumir_imbue():
		_mag.nodos_magia.filos.al_agotarse(_pantalla._player)   # (10/12) el final de los Filos
		print("[imbuicion] Se agota la imbuición de %s (sin usos)." % _pantalla._player.nombre)
		_pantalla._set_log("Se agota la imbuición de %s. ✨" % _pantalla._player.nombre)
	else:
		preload("res://scripts/ui/magia/nodos_heraldo.gd").tras_ataque(_pantalla, _pantalla._player)   # (13/12) El Heraldo despierta
