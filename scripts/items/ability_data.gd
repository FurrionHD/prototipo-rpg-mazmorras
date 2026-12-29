# ============================================================
#  ability_data.gd  (KAN-57)
#  RECURSO con los DATOS de una HABILIDAD de arma. Se guarda como .tres.
#  Las arma/escudo TRAEN sus habilidades (WeaponData.habilidades / ShieldData.habilidades);
#  el loadout las junta y el jugador puede usarlas en combate (acción "Habilidad"),
#  gastando ENERGIA (= stamina de entrada, KAN-57). Reutiliza StatusApplication para
#  los estados que aplica (sangrado, aturdido...), como los hechizos.
# ============================================================

extends "res://scripts/items/habilidad/funciones_2.gd"
class_name AbilityData
# (03/12) LAS CAPAS: los campos en scripts/items/habilidad/campos.gd y las funciones de abajo en scripts/items/habilidad/funciones_N.gd (heredan una de otra).


# RESUMEN mecanico GENERADO desde los campos (nunca hardcodeado en la descripcion):
# daño, golpes, coste, cooldown, carga, foco/mana y estados. Asi cambiar un valor
# (p.ej. cooldown) actualiza el texto solo. La 'descripcion' queda para el SABOR.
# Lo usa el tooltip de habilidad (combat.gd) y cualquier UI futura.
#
# PASE DE TEXTOS (06/11, docs/guia_textos.md): cada % dice de que es ("del daño de un ataque basico"), los estados con
# "probabilidad base de causar", el sujeto es "quien la usa" (lo eligio el jefe), a quien se le echa "un aliado", y nada
# de "tú", "encajar" ni "CD".
#
# REPASO 17/11 (estilo HSR): «un X % del Ataque de quien la usa ... a un enemigo» (personajes) / «un X % de su Ataque ... a
# un objetivo» (enemigos: 'de_enemigo'), la FORMA en su linea, y la IMBUICION de 'quien' (Combatant) al final si la lleva.
func resumen(manos: int = 1, de_enemigo: bool = false, quien = null, tier_arma: int = 1) -> String:
	# UNA FRASE POR LINEA, como las magias (SpellData.descripcion_mecanica).
	var l: Array = []
	var rec: String = "objetivo" if de_enemigo else "enemigo"
	var ft: String = _forma_txt(de_enemigo)
	if ft != "":
		l.append(ft)

	# --- QUE HACE AL PEGAR ---
	if dano_mult > 0.0:
		l.append_array(_dano_txt(manos, de_enemigo, quien))
		if manos >= 2 and golpes_dual_max > golpes_max:
			l.append("Los golpes de la segunda arma (del %d.º en adelante) infligen un %s del daño de los de la primera." % [
				golpes_max + 1, _pct_txt(dual_golpe_mult)])
		elif not mults_golpe.is_empty():
			var partes := PackedStringArray()
			for i in mults_golpe.size():
				partes.append("el %d.º un %s" % [i + 1, _pct_txt(float(mults_golpe[i]))])
			l.append("No todos los golpes infligen lo mismo: %s de ese daño." % _y(partes))
		var por: float = golpes_extra_por_enemigo
		if manos >= 2 and golpes_extra_por_enemigo_dual > 0.0:
			por = golpes_extra_por_enemigo_dual
		if por > 0.0:
			l.append("%s. Hasta un máximo de %d golpes más." % [_extra_por_enemigo_txt(por), golpes_extra_max])
		if crit_extra > 0.0:
			l.append("Probabilidad de crítico de esta habilidad +%s." % _pct_txt(crit_extra))
		if penetracion_extra > 0.0:
			l.append("Ignora un %s más de la Defensa física de cada %s al que golpea." % [_pct_txt(penetracion_extra), rec])
	var antes_de_efectos: int = l.size()

	# --- LO QUE APLICA ---
	var est: String = _texto_estados(manos, de_enemigo)
	if est != "":
		l.append(est)
	var t_extra = load("res://scripts/items/habilidad/texto_extra.gd")   # (16/12) el empujon y los muros
	for linea in [t_extra.tiron(self, de_enemigo), t_extra.muros(self), t_extra.turno(self)]:
		if linea != "":
			l.append(linea)
	l.append_array(_texto_fases_luna(de_enemigo))
	if es_imbuicion():
		var nom_est: String = str(StatusEffects.def(imbue_estado).get("nombre", "?"))
		var doble: String = "" if imbue_prob_doble <= 0.0 \
			else " y un %s de que sean 2 acumulaciones" % _pct_txt(imbue_prob_doble)
		# (16/12, el jefe) de la escalera, SOLO la fila del arma que lleva, dentro de la frase (antes salian las diez).
		var que: String = nom_est + doble
		var con_arma: String = ""
		var fila: Array = imbue_reparto_con(tier_arma, imbue_peldano)
		if not fila.is_empty():
			if imbue_estado == StatusEffects.Id.VENENO:
				nom_est = StatusEffects.veneno_nombre(null, StatusEffects.veneno_de_tier(tier_arma))
			que = "%s de %s" % [texto_reparto(fila), nom_est]
			con_arma = "con un arma T%d, " % tier_arma
		l.append("Impregna de %s el arma durante %d ataques: %scada golpe tiene un %s de probabilidad base de causar %s." % [
			nom_est, imbue_usos, con_arma, _pct_txt(imbue_prob), que])
		if not fila.is_empty() and imbue_estado == StatusEffects.Id.VENENO and not de_enemigo:
			# Lo que hace cada dosis: 1, x2, x4 y la cuarta (Dosis cargadas) x5, como StatusEffects.Instance.
			var una: float = StatusEffects.VENENO_FRACCION_BASICO * imbue_fuerza
			var partes: Array = []
			for n in mini(fila.size(), 4):
				partes.append(_pct_txt(una * float([1, 2, 4, 5][n])))
			l.append("Cada turno, inflige un %s del daño que haría a ese enemigo el ataque básico de quien la usa, con %s acumulaciones." % [
				" / ".join(PackedStringArray(partes)), " / ".join(PackedStringArray(range(1, partes.size() + 1).map(func(x): return str(x))))])
		l.append("Se gasta al atacar, no cuando pasan los turnos, y se conserva de un combate al siguiente.")
		if imbue_por_destreza:
			l.append("La probabilidad sube con la Destreza de quien la usa frente a la Resistencia del enemigo.")
	if limpia_debuffs > 0:
		var todos: bool = limpia_debuffs >= 99
		var cuantos: String = "todos los estados negativos" if todos \
			else "%d estado%s negativo%s al azar" % [limpia_debuffs, "" if limpia_debuffs == 1 else "s",
				"" if limpia_debuffs == 1 else "s"]
		l.append("Elimina %s %s." % [cuantos, "de todos los aliados" if objetivo_aliado == Objetivo.GRUPO else "de un aliado"])
	# En las de ENEMIGO el sujeto va callado («Se pone en guardia...»): su nombre ya sale en la ficha (17/11).
	var quien_s: String = "" if de_enemigo else "Quien la usa "
	var de_quien: String = "suyas" if de_enemigo else "de quien la usa"
	if reduce_cooldowns > 0:
		l.append("Las demás habilidades %s se recargan %d turno%s antes." % [de_quien,
			reduce_cooldowns, "" if reduce_cooldowns == 1 else "s"])
	if invoca_cantidad > 0:
		l.append(_invoca_txt())
	# La GUARDIA es la de Defender: bloquea parte del daño (entre StatsMath.DEFEND_TAKEN_MAX y _MIN, segun un pulso de
	# stats: no hay un numero fijo que dar) y deja los criticos en su contra a la mitad.
	var guardia: String = "bloquea parte del daño que recibe y la probabilidad de recibir un golpe crítico se reduce a la mitad"
	if bloqueo_turnos > 0:
		l.append(_mayus("%sse pone en guardia hasta su próximo turno: %s." % [quien_s, guardia]))
	if provoca_turnos > 0:
		# (12/12) cuanto: combat_objetivos.PROVOCA_PESO (x4) o el de su arbol (prov_peso)
		var veces_p: float = prov_peso if prov_peso > 0.0 else 4.0
		l.append("Durante %d turno%s, la probabilidad de que los %s ataquen a %s es %s veces mayor." % [
			provoca_turnos, "" if provoca_turnos == 1 else "s", "personajes" if de_enemigo else "enemigos",
			"este enemigo" if de_enemigo else "quien la usa", String.num(veces_p, 1).replace(".", ",").trim_suffix(",0")])
	if postura_contraataque:
		if contra_con_escudo:
			l.append(_mayus("%sse pone en guardia: aumenta su Esquiva y devuelve con un escudazo (que sale de su Defensa física) los golpes que esquiva o para, pero se vuelve más lento." % quien_s))
		else:
			l.append(_mayus("%sse pone en guardia: aumenta su Esquiva y devuelve los golpes que esquiva, pero se vuelve más lento." % quien_s))
	if defensa_a_aliados:
		l.append("Pone en guardia a los aliados cercanos hasta su próximo turno: %s." % guardia.replace("recibe", "reciben"))
	if protege_turnos > 0:
		l.append("Durante %d turno%s, protege a un aliado: los ataques dirigidos a ese aliado los recibe %s, con su bloqueo y su Defensa física." % [
			protege_turnos, "" if protege_turnos == 1 else "s", "él" if de_enemigo else "quien la usa"])
	if impulso_suma > 0:   # (02/12) el mandoble
		l.append("Suma %d de Impulso. Con %d, gana un turno extra; si pasa un turno sin usar una habilidad que lo sume, se pierde." % [
			impulso_suma, IMPULSO_LLENO])
	if foco_cargas > 0:
		l.append(_mayus("%sobtiene %d carga%s de Foco arcano para %s." % [quien_s, foco_cargas, "" if foco_cargas == 1 else "s",
			"su próximo hechizo" if foco_cargas == 1 else "sus próximos hechizos"]))
	if mana_gain > 0.0:
		l.append(_mayus("%srecupera %d de maná." % [quien_s, roundi(mana_gain)]))
	if energia_a_mana > 0.0:
		l.append("Convierte toda la energía %s en maná." % ("suya" if de_enemigo else "de quien la usa"))
	# LA IMBUICION que lleva quien la usa en la pelea (al final de lo que hace: es un 'y ademas' de su arma).
	if dano_mult > 0.0 and not de_enemigo:
		var imb: String = imbuicion_txt(quien)
		if imb != "":
			l.append(imb)
	# «No hace daño.» solo si no hace NADA que contar (17/11: en las de apoyo sobraba; HSR no lo dice nunca).
	if dano_mult <= 0.0 and l.size() == antes_de_efectos:
		l.append("No hace daño.")

	# --- LO QUE CUESTA (siempre la ultima linea) ---
	var coste_p: Array = []
	var c: float = coste(manos)
	if c > 0.0:
		coste_p.append("%d de energía" % roundi(c))
	if carga_turnos > 0:
		coste_p.append("se carga durante %d turno%s" % [carga_turnos, "" if carga_turnos == 1 else "s"])
	if cooldown > 0:
		coste_p.append("se recarga en %d turno%s" % [cooldown, "" if cooldown == 1 else "s"])
	if requiere_escudo:
		coste_p.append("requiere " + _escudos_txt())
	if requiere_off_libre:
		coste_p.append("requiere la otra mano libre" + ("" if escudos_tamanos.is_empty() else " o " + _escudos_txt()))
	if not coste_p.is_empty():
		if c > 0.0:
			l.append("Coste: " + " · ".join(coste_p) + ".")
		else:
			# Sin energia (las de los enemigos) no hay "Coste:" que poner.
			var resto: String = " · ".join(coste_p)
			l.append(resto.substr(0, 1).to_upper() + resto.substr(1) + ".")

	# --- QUE CAMBIA CON DOS ARMAS IGUALES (al final: es un 'y ademas', no parte del kit) ---
	# Solo se cuenta mirando la ficha a UNA mano: con dos ya se estan viendo los numeros del dual.
	if manos < 2:
		var d: Array = []
		if golpes_dual_max > golpes_max:
			d.append("da %s golpes en vez de %s" % [_golpes_txt(2), _golpes_txt(1)])
			d.append("los golpes de la segunda arma infligen un %s del daño de los de la primera" % _pct_txt(dual_golpe_mult))
		if golpes_extra_por_enemigo_dual > golpes_extra_por_enemigo:
			d.append(_extra_por_enemigo_txt(golpes_extra_por_enemigo_dual).substr(0, 1).to_lower()
				+ _extra_por_enemigo_txt(golpes_extra_por_enemigo_dual).substr(1))
		if coste_energia_dual > 0.0 and coste_energia_dual != coste_energia:
			d.append("cuesta %d de energía" % roundi(coste_energia_dual))
		if not d.is_empty():
			l.append(_lista_efectos("Con dos armas iguales", d))
	var extra: Array = load("res://scripts/items/habilidad/texto_del_arbol.gd").lineas(self)   # (12/12) lo que añaden sus nodos
	if not extra.is_empty():   # (12/12, el jefe: "la descripcion base cambia para implementar lo nuevo")
		var causa: Array = []
		for a in efectos:
			if a != null and int(a.estado) >= 0 and a.en_objetivo:
				causa.append(String(StatusEffects.def(int(a.estado)).get("nombre", "")))
		l = load("res://scripts/items/juntar_del_arbol.gd").juntar(l, extra, causa)
	var mults: Dictionary = {}   # (12/12) los estados, explicados debajo, con el cuanto que les da esta habilidad
	for a in efectos:
		if a != null and int(a.estado) >= 0 and mult_de_efecto(a) > 0.0:
			mults[int(a.estado)] = mult_de_efecto(a)
	mults[StatusEffects.Id.ESCOLTA] = -1.0   # (12/12) la Escolta ya la explica su frase (acumulaciones de Respaldo)
	mults[StatusEffects.Id.OPORTUNISTA] = -1.0   # y el Ojo de oportunista (acumulaciones de Ocasion)
	for ya in [StatusEffects.Id.A_LA_VISTA, StatusEffects.Id.PRESA, StatusEffects.Id.CORAZA_ALZADA]:   # los explica su frase
		mults[ya] = -1.0
	if estado_golpe >= 0 and estado_golpe_mult > 0.0:
		mults[estado_golpe] = estado_golpe_mult
	if estado_propio >= 0 and estado_propio_mult > 0.0:
		mults[estado_propio] = estado_propio_mult
	return load("res://scripts/items/efectos_al_final.gd").anadir("\n".join(l), mults, de_enemigo)

