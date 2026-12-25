# ============================================================
#  combatant.gd
#  Representa a UN combatiente dentro de una batalla (jugador o enemigo).
#  Junta: nombre, nivel, habilidades (Abilities) y stats base, y a partir
#  de ahi calcula sus valores reales (ataque, defensa, velocidad, vida).
#  No es un nodo: es un objeto ligero que usa el motor de combate.
# ============================================================

extends "res://scripts/core/combatant/funciones_1.gd"
class_name Combatant
const _TUltimoAliento = preload("res://scripts/core/combatant/ultimo_aliento.gd")
const _TAlma = preload("res://scripts/core/combatant/alma.gd")   # (14/12) la barra de almas del Rey inmortal
# (03/12) LAS CAPAS: los campos en scripts/core/combatant/campos.gd y las funciones de abajo en scripts/core/combatant/funciones_N.gd (heredan una de otra).

func plantado_por_muro() -> bool:
	if muro_inamovible and proteger_turnos > 0:
		return true
	# (03/12) AFIANZAR (Perno de impacto) y ECHAR RAICES (Recarga rapida): la ballesta plantada.
	if afianzado or (quieto_turno == 1 and bool(nido("nido_raices", false))):
		return true
	# (01/12) EL MURO NO CEDE (Muro de aliados, la maza): los protegidos tampoco se mueven ni se retrasan.
	var bal = get_status(StatusEffects.Id.BALUARTE)
	return bal != null and bool(bal.extra("muro_no_cede", false))

# Lo que pegan de mas sus disparos por CADA VEZ MAS FIRME.
func mult_firme() -> float:
	if not a_distancia or firme_turnos <= 0 or quieto_turno != 1:
		return 1.0
	return 1.0 + float(nido("nido_firme")) * float(mini(firme_turnos, AbilityData.FIRME_TOPE))

# LA CAPA DE LAS FACULTADES contra un golpe que te llega (StatsMath, defendiendo o no): x lo que dejan pasar. Gasta lo que se
# gasta (la carga de anular, una de coraza). 'defendiendo' = el golpe se resuelve con tu guardia arriba.
func fac_capas_golpe(defendiendo: bool) -> float:
	var f: float = 1.0 - clampf(fac_capa_lado, 0.0, 1.0)
	# (01/12) CAPA DEL MURO (Muro de aliados): los protegidos, su capa mientras dure el Baluarte.
	var bal = get_status(StatusEffects.Id.BALUARTE)
	if bal != null and float(bal.extra("muro_capa", 0.0)) > 0.0:
		f *= 1.0 - clampf(float(bal.extra("muro_capa", 0.0)), 0.0, 1.0)
	# (30/11) AL ABRIGO (Cobertura): las cargas; cada golpe gasta una con su capa (Carga que anima, Ultima carga)
	var ab_g = get_status(StatusEffects.Id.AL_ABRIGO)
	if ab_g != null and int(ab_g.extra("abrigo_cargas", 0)) > 0:
		var n_c: int = int(ab_g.extra("abrigo_cargas", 0)) - 1
		ab_g.extras["abrigo_cargas"] = n_c
		f *= 1.0 - clampf(float(ab_g.extra("abrigo_capa", 0.0)), 0.0, 1.0)
		if float(ab_g.extra("abrigo_anima")) > 0.0:
			regen_energy(float(ab_g.extra("abrigo_anima")) * max_energy)
		if n_c <= 0 and float(ab_g.extra("abrigo_ultima")) > 0.0:
			heal(float(ab_g.extra("abrigo_ultima")) * max_hp)
	# (30/11) CARNE DE GUARDIA: defendiendo (con cualquier guardia) con la Guardia de carne puesta, la capa de su escudo.
	if defendiendo:
		var g = get_status(StatusEffects.Id.GUARDIA_CARNE)
		if g != null and bool(g.extra("carne_capa", false)):
			f *= 1.0 - capa_escudo_nodo()
	if not (defendiendo and defiende_boton):
		return f
	if fac_anula_lista:
		fac_anula_lista = false
		fac_anula_espera = int(fac_e_param("cargas_anulan", "espera"))
		f *= 1.0 - fac_e("cargas_anulan")
	if fac_coraza_cargas > 0:
		fac_coraza_cargas -= 1
		f *= 1.0 - fac_e("coraza_cargas")
	return f

func fac_lista(id: String) -> bool:
	return fac(id) > 0.0 and int(fac_enf.get(id, 0)) <= 0


func recibe_elemento(elem: int) -> void:
	marcar_regen_cortada(elem)
	# BARRO COCIDO: el agua le deshace lo endurecido y le deja blando; el fuego lo cuece (se endurece solo).
	if ablanda_elem != 0 and elem == ablanda_elem:
		if has_status(StatusEffects.Id.FORTALEZA):
			quitar_estado(StatusEffects.Id.FORTALEZA)
		ablandado = ablanda_turnos
		cocido = 0
	elif cuece_elem != 0 and elem == cuece_elem:
		apply_status(StatusEffects.Id.FORTALEZA, ablanda_turnos)
		cocido = ablanda_turnos
		ablandado = 0

# Lo que le suma la rabia por tramos a su ataque y a su velocidad (1 = nada).
func mult_rabia_tramos() -> float:
	return 1.0 + rabia_por_tramo * float(rabia_tramos())


# FICHA de la imbuicion activa, para el tooltip del combate ("" si no hay ninguna). Todos los
# numeros salen de los campos, como en StatusEffects.Instance.resumen().
func imbue_resumen() -> String:
	if not tiene_imbue():
		return ""
	var lineas: PackedStringArray = []
	if imbue_elemento == Elementos.Elemento.NINGUNO:
		# La que no lleva elemento (Filo emponzoñado): su cabecera es el ESTADO, no un elemento.
		var dn: String = str(StatusEffects.def(imbue_estado).get("nombre", "?"))
		lineas.append("%s Arma emponzoñada (%s)" % [
			str(StatusEffects.def(imbue_estado).get("icono", "")), dn])
		lineas.append("Cada golpe que acierta tiene un %d %% de probabilidad base de causar %s." % [
			roundi(imbue_prob * 100.0), dn])
		if not imbue_reparto.is_empty():
			lineas.append("Al causarlo, suma %s." % AbilityData.texto_reparto(imbue_reparto))
		if imbue_tope >= 0:
			lineas.append("Hasta un máximo de %d acumulaciones." % imbue_tope)
		if imbue_extra_estado >= 0:
			lineas.append(_texto_extra())
		lineas.append("Quedan %d ataque%s. Se gasta al atacar, no cuando pasan los turnos." % [
			imbue_usos, "" if imbue_usos == 1 else "s"])
		return "\n".join(lineas)
	var elem: String = Elementos.nombre(imbue_elemento)
	lineas.append("%s Imbuición de %s (%s)" % [
		Elementos.icono(imbue_elemento), elem, "cuerpo" if imbue_cuerpo else "arma"])
	# (06/11, pase de textos) en tercera persona: el chip lo llevan tambien los compañeros.
	# (17/11, repaso) La porcion imbuida sale del Ataque y es MAGICA (StatsMath.resolve_attack), con el numero de quien la lleva.
	lineas.append("Cada golpe inflige además %s." % AbilityData.cuanto_txt(imbue_pct, atk(), "de su Ataque físico",
		"como Daño Mágico de %s" % elem))
	if imbue_cuerpo:
		lineas.append(_texto_afinidad_imbue())
	if imbue_estado >= 0 and imbue_prob > 0.0:
		# El prismatico cambia de estado con el elemento: nombrar el del ultimo golpe seria mentir.
		var deja: String = "el estado del elemento que salga" if imbue_prisma \
			else str(StatusEffects.def(imbue_estado).get("nombre", "?"))
		lineas.append("Cada golpe que acierta tiene un %d %% de probabilidad base de causar %s." % [
			roundi(imbue_prob * 100.0), deja])
	if imbue_extra_estado >= 0:
		lineas.append(_texto_extra())
	if imbue_spd_mult > 1.0:
		lineas.append("Velocidad +%d %%" % roundi((imbue_spd_mult - 1.0) * 100.0))
	# Se gasta por ATAQUE, no por turno: es la diferencia que hay que entender para no
	# fundirsela recitando un conjuro largo.
	lineas.append("Quedan %d ataque%s. Se gasta al atacar, no cuando pasan los turnos." % [
		imbue_usos, "" if imbue_usos == 1 else "s"])
	return "\n".join(lineas)


# Tira el ESTADO de la imbuicion tras un golpe que ACIERTA. Devuelve su nombre si prende, ""
# si no. La probabilidad escala con tu Magia RELATIVA a la Resistencia del rival (ver
# StatsMath.imbue_proc_chance) y la baja su resistencia a estados. apply_status() ya corta
# solo si el objetivo es inmune (el slime de fuego no se quema).
func roll_imbue(target: Combatant) -> String:
	if imbue_estado < 0 or target == null:
		return ""
	if imbue_prob <= 0.0 and imbue_prob_doble <= 0.0:
		return ""
	if target.es_inmune(imbue_estado):
		return ""
	# (24/11) SEÑAL DEL VENENO (Filo): pegar a uno que ya esta envenenado te devuelve energia.
	if imbue_senal > 0.0 and target.has_status(StatusEffects.Id.VENENO):
		regen_energy(imbue_senal * max_energy)
	# (30/11) VENENO VIVO (Filo): el veneno que ya llevaba le hace al momento el daño de un turno, sin gastarse.
	if imbue_aviva and target.has_status(StatusEffects.Id.VENENO):
		target.avivar_dots(self, [StatusEffects.Id.VENENO], VENENO_VIVO_MULT)
	# Con QUE stat compite: Magia si viene de un hechizo, DESTREZA si la puso un arma. Un picaro
	# que envenena su daga no tiene Magia, asi que medirlo por Magia lo dejaba sin veneno.
	var stat: float = float(abilities.destreza) if imbue_por_destreza else float(abilities.magia)
	var rival: float = float(target.abilities.resistencia)
	# Por la puerta comun: eficacia mia contra su resistencia (ver StatusEffects.prob_final). Antes
	# esto se restaba a mano aqui, que es como el aturdir acabo funcionando distinto a todo lo demas.
	var p2: float = StatusEffects.prob_final(
		StatsMath.imbue_proc_chance(imbue_prob_doble, stat, rival, imbue_por_destreza),
		self, target, imbue_estado)
	var p1: float = StatusEffects.prob_final(
		StatsMath.imbue_proc_chance(imbue_prob, stat, rival, imbue_por_destreza),
		self, target, imbue_estado)
	# DOS ESCALONES en una sola tirada: el gordo primero. Asi "60% un stack, 10% dos" es exactamente
	# eso -- 10% dos, 60% uno, 30% nada -- y no dos tiradas que se pisan.
	var r: float = randf()
	var stacks: int = 0
	if not imbue_reparto.is_empty():
		# LA ESCALERA: imbue_prob dice si PRENDE (p1, ya con su Resistencia); si prende, la fila del tier
		# reparte cuantas dosis suma. Otra tirada aparte, para que la resistencia no toque el reparto.
		if r < p1:
			stacks = _tirar_reparto(imbue_reparto)
	elif r < p2:
		stacks = 2
	elif r < p2 + p1:
		stacks = 1
	if stacks == 0:
		return ""
	# (24/11) EL VENENO DEL FILO: su tipo (por el tier del arma) y su fuerza (la de su arbol, en proporcion a la de siempre).
	var mag_i: float = StatusEffects.magnitud_de(imbue_estado, atk(), atk(), target, motion_value)
	if imbue_estado == StatusEffects.Id.VENENO and not is_equal_approx(imbue_fuerza, 1.0):
		mag_i = StatusEffects.VENENO_BASE_DMG * imbue_fuerza
	# (02/12) DEL BASICO: la dosis = parte de lo que le haria tu basico a ESE enemigo (ver VENENO_FRACCION_BASICO). Va como
	# magnitud FIJA (nivel en negativo: apply_status no la pasa por la tabla; el nivel solo pone el nombre).
	var nivel_i: int = imbue_veneno_nivel
	# (25/12) Y LAS UNTURAS (y cualquier imbuido tuyo con veneno): imbue_veneno_nivel lo fija el Filo (tier del arma) o la
	# untura (tier del frasco, municion_hab.aplicar_untura); sin el, el nombre del piso. Antes la untura caia en la tabla vieja.
	if imbue_estado == StatusEffects.Id.VENENO and not es_enemigo and imbue_veneno_nivel <= 0 and target.es_enemigo:
		mag_i = StatusEffects.VENENO_FRACCION_BASICO * dano_basico_contra(target) * imbue_fuerza
		nivel_i = -StatusEffects.veneno_nivel(target)
	if imbue_estado == StatusEffects.Id.VENENO and not es_enemigo and imbue_veneno_nivel > 0:
		mag_i = StatusEffects.VENENO_FRACCION_BASICO * dano_basico_contra(target) * imbue_fuerza
		nivel_i = -imbue_veneno_nivel
	for _s in stacks:
		# duracion/magnitud por defecto del catalogo; el tope, el de la imbuicion
		target.apply_status(imbue_estado, runa_turnos(imbue_estado, -1), runa_mag(imbue_estado, mag_i, target), 1, false,
			imbue_tope, 0.0, 1.0, -1, nivel_i)
	# (24/11) PONZOÑA Y SANGRE, ACIDO y TOXINA QUE REVIENTA (arbol del Filo)
	if imbue_con_sangre > 0.0:
		target.ponzona_sangre = maxf(target.ponzona_sangre, imbue_con_sangre)
	if imbue_acido > 0.0:
		target.rompe_armadura_n = mini(target.rompe_armadura_n + 1, 3)
		target.rompe_armadura_valor = maxf(target.rompe_armadura_valor, imbue_acido)
		target.rompe_armadura_turnos = 3
	if imbue_revienta and imbue_estado == StatusEffects.Id.VENENO and target.toxina_espera <= 0 \
			and target.stacks_de(StatusEffects.Id.VENENO) >= \
			mini(StatusEffects.VENENO_MAX_STACKS, imbue_tope if imbue_tope > 0 else StatusEffects.VENENO_MAX_STACKS):
		var rev: float = target.detonar_estado(StatusEffects.Id.VENENO, TOXINA_FRACCION)
		if rev > 0.0:
			target.toxina_espera = TOXINA_ESPERA
			print("[estado] %s: el veneno revienta (%.1f)" % [target.nombre, rev])
	var nom: String = String(StatusEffects.def(imbue_estado).get("nombre", "?"))
	var txt: String = nom if stacks == 1 else "%s ×%d" % [nom, stacks]
	# EL SEGUNDO ESTADO (unturas): solo si el primero ha entrado, y con su propia tirada contra su Resistencia.
	if imbue_extra_estado >= 0 and imbue_extra_prob > 0.0 and target.is_alive() 			and not target.es_inmune(imbue_extra_estado):
		var pe: float = StatusEffects.prob_final(
			StatsMath.imbue_proc_chance(imbue_extra_prob, stat, rival, imbue_por_destreza),
			self, target, imbue_extra_estado)
		if randf() < pe:
			target.apply_status(imbue_extra_estado, runa_turnos(imbue_extra_estado, -1), runa_mag(imbue_extra_estado, StatusEffects.magnitud_de(imbue_extra_estado, atk(), atk(), target, motion_value), target))
			txt += ", " + String(StatusEffects.def(imbue_extra_estado).get("nombre", "?"))
	return txt


func _init(nombre_: String, level_: int, abilities_: Abilities,
		base_hp_: float, base_attack_: float, base_defense_: float, base_speed_: float) -> void:
	nombre = nombre_
	level = level_
	abilities = abilities_
	base_hp = base_hp_
	base_attack = base_attack_
	base_defense = base_defense_
	base_speed = base_speed_

	max_hp = StatsMath.max_hp_jugador(abilities, base_hp) if StatsMath.reglas_nuevas \
		else StatsMath.max_hp_value(abilities, level, base_hp)
	current_hp = max_hp
	max_mp = StatsMath.max_mp_value(abilities, level)
	current_mp = max_mp


# Valores reales de combate (calculados con las formulas de StatsMath).
# atk() = (base + arma) × factor_fuerza × motion_value.
#   - base + arma: el raw comun (el arma SUMA ataque, equipar sube el daño).
#   - factor_fuerza (1 + Fuerza/DIV): la Fuerza MULTIPLICA ese raw -> crecer se nota
#     y escala con el arma (estilo MH).
#   - motion_value: reparte el raw por golpe (rapidas < 1, grandes > 1).
# spd() lleva la velocidad del arma (mas/menos turnos).
# (02/12) LO QUE LE HARIA TU ATAQUE BASICO a 'objetivo' (sin azar ni critico): tu ataque x el golpe del arma, con su defensa
# (menos tu penetracion). De aqui sale la dosis del veneno del Filo (StatusEffects.VENENO_FRACCION_BASICO).
func dano_basico_contra(objetivo) -> float:
	var defensa: float = 0.0
	if objetivo != null:
		defensa = float(objetivo.def_value()) * (1.0 - clampf(penetracion, 0.0, 1.0))
	return StatsMath.damage(atk() * motion_value, defensa)


func atk() -> float:
	return (base_ataque() + ataque_arma) * StatsMath.ataque_factor(hab("fuerza"), hab("destreza"), escala_des) \
		* motion_value * status_atk_mult() * mult_bebe_luz_dano()

# EL ATAQUE MAGICO de un ENEMIGO (08/10/2026): su mismo ataque, pero con la MAGIA donde va la Fuerza y la misma curva.
# Asi los dos pesos se comparan 1:1: un slime con tanta Magia como Fuerza pega igual de fuerte con una cosa que con la
# otra, y lo que cambia es contra que defensa entra. El jugador NO lo usa: sus hechizos van por resolve_spell.
func atk_magico() -> float:
	return base_ataque() * StatsMath.fuerza_factor(hab("magia")) * motion_value * status_atk_mult() * mult_bebe_luz_dano()


func atk_escudo() -> float:
	return (def_value() + defend_defense) * StatsMath.ESCUDO_DEF_A_ATAQUE * status_atk_mult()

func def_value() -> float:
	var base: float = base_defense + extra_defense
	var ab: Abilities = abilities_eff()
	var d: float = StatsMath.defense_jugador(ab, base) if _multiplicativa() \
		else StatsMath.defense_value(ab, level, base)
	return d * status_def_mult() * (1.0 + runa_def_pct)
func spd() -> float:
	if dummy_speed_override >= 0.0:
		return dummy_speed_override   # modo prueba: velocidad estandar fija
	return _spd_base() * velocidad_mult * status_spd_mult() * _guardia_spd() * imbue_spd_mult * mult_bebe_luz_vel() \
		* mult_luna_vel()
# La velocidad con la que se decide QUIEN ES EL MAS RAPIDO de la pelea (ver combat._escala_barra):
# la de verdad sin lo pasajero (estados, guardia, imbuicion), para que un Ralentizado frene al que lo
# lleva en vez de acelerar al resto.
func spd_referencia() -> float:
	if dummy_speed_override >= 0.0:
		return dummy_speed_override
	return _spd_base() * velocidad_mult
# Velocidad al CASTEAR (KAN-95): igual que spd() pero con la velocidad de casteo.
# El imbue entra en las DOS igual que los estados: el manto te ligerea entero, no solo al pegar.
func cast_spd() -> float: return _spd_base() * cast_velocidad_mult * status_spd_mult() * _guardia_spd() * imbue_spd_mult * (1.0 + runa_vel_recitado)
# Velocidad "cruda" segun la Agilidad (multiplicativa en el jugador, aditiva en los enemigos).
func _spd_base() -> float:
	var ab: Abilities = abilities_eff()
	return StatsMath.speed_jugador(ab, base_speed + runa_vel) if _multiplicativa() \
		else StatsMath.speed_value(ab, level, base_speed)

# Sale de la postura de guardia y resetea sus numeros (lo llama el combate al empezar tu
# turno: la postura dura "hasta tu proxima accion", como el Defender).
func salir_de_guardia(al_empezar_turno: bool = false) -> void:
	# (30/11) POSTURA LARGA: al empezar tu turno, aguanta las acciones de mas que le queden.
	if al_empezar_turno and en_guardia and guardia_mas > 0:
		guardia_mas -= 1
		return
	# (30/11) POSTURA BARATA: si nadie la ha tocado, devuelve su parte de energia.
	if al_empezar_turno and en_guardia and guardia_barata > 0.0 and not guardia_tocada:
		regen_energy(guardia_barata)
	guardia_contra_aturde = 0.0
	guardia_contra_retrasa = 0.0
	guardia_baila = 0.0
	guardia_aparta = 0.0
	guardia_lee = 0.0
	guardia_barata = 0.0
	guardia_tocada = false
	guardia_mas = 0
	# (25/11) GUARDIA QUE NO CAE: al salir, la mitad de su capa un turno mas (el estado Esquivo).
	if en_guardia and guardia_no_cae and guardia_capa > 0.0:
		apply_status(StatusEffects.Id.ESQUIVO, 1, -1.0, 1, false, -1, 0.0, guardia_capa * 0.5)
	guardia_todos_lados = false
	guardia_contra_critico = false
	guardia_paso = 0.0
	guardia_respiro = 0.0
	guardia_paciencia = false
	guardia_no_cae = false
	en_guardia = false
	guardia_spd_mult = 1.0
	guardia_contra_mult = 1.0
	guardia_contra_escudo = false
	evasion_bonus = 0.0
	guardia_capa = 0.0


func take_damage(amount: float, es_dot: bool = false) -> void:
	if recompone > 0:
		return   # (14/12) el Rey inmortal desmoronado: no hay a quien pegar
	amount = load("res://scripts/core/combatant/cristal.gd").romper(self, amount, es_dot)   # (13/12) Cristal (Shock termico)
	# (27/11, espada larga) AGUANTE (Juramento) y PACIENCIA DEL BUEY: cada golpe que encaja (no los de con el tiempo).
	if not es_dot and amount > 0.0:
		var jur = get_status(StatusEffects.Id.JURAMENTO)
		if jur != null and float(jur.extra("aguante")) > 0.0:
			regen_energy(float(jur.extra("aguante")) * max_energy)
		var buey = get_status(StatusEffects.Id.GUARDIA_BUEY)
		if buey != null and float(buey.extra("buey_paciencia")) > 0.0:
			buey.extras["buey_cargas"] = mini(3, int(buey.extra("buey_cargas")) + 1)
		# (30/11) CALAMBRE (Punzada al nervio; la Reverberacion de HSR): el Nervio tocado con el nodo. El siguiente golpe que
		# encaja, venga de quien venga, tira a dejarlo Aturdido 1 turno; si entra, el Nervio tocado se gasta (o lo debilitas
		# o lo paras). Si falla, sigue y lo intenta el siguiente golpe.
		var nerv = get_status(StatusEffects.Id.NERVIO_TOCADO)
		if nerv != null and float(nerv.extra("calambre")) > 0.0 and is_alive():
			var p_cal: float = StatusEffects.prob_final(float(nerv.extra("calambre")), nerv.autor, self, StatusEffects.Id.ATURDIDO)
			if randf() < p_cal:
				quitar_estado(StatusEffects.Id.NERVIO_TOCADO)
				apply_status(StatusEffects.Id.ATURDIDO, 1)
				print("[estado] %s: el calambre le recorre el nervio y queda Aturdido" % nombre)
	# (02/12) MIENTRAS CARGA (Martillo de guerra, Tajo del verdugo): AGUANTE DE HIERRO / FIRME EN LA CARGA, y RABIA CONTENIDA cuenta.
	if not es_dot and amount > 0.0 and charging != null:
		if charging.carga_aguante > 0.0:
			amount *= 1.0 - charging.carga_aguante
		if charging.carga_rabia > 0.0 or charging.carga_pulso > 0.0:   # (03/12) o Pulso quieto (Disparo cargado)
			carga_golpes = mini(carga_golpes + 1, AbilityData.CARGA_RABIA_TOPE)
	# (03/12) CON LOS PIES EN LA TIERRA (Recarga rapida): plantado con su Presteza, menos daño.
	if not es_dot and amount > 0.0 and quieto_turno == 1 and float(nido("nido_pies")) > 0.0:
		amount *= 1.0 - float(nido("nido_pies"))
	if invulnerable:
		if not es_dot:
			_golpe_recibido = maxf(amount, 0.0)
			_golpe_frame = Engine.get_process_frames()
		return   # modo prueba: no pierde vida (el daño recibido se loguea igual)
	# Escudo del sequito (Rey Slime): solo tapa el daño DIRECTO (magia/golpes). El DoT (veneno,
	# quemadura) pega limpio -> los estados son la via para saltarse el escudo. Cero para todos
	# salvo el Rey con slimes vivos al lado.
	if not es_dot:
		amount *= (1.0 - _reduccion_sequito())
		# RUNAS (08/10): el primer golpe gordo de la pelea entra menos (Masa gelatinosa)...
		if runa_gordo_reduce > 0.0 and not runa_gordo_usado and amount >= max_hp * runa_gordo_umbral:
			runa_gordo_usado = true
			amount *= 1.0 - runa_gordo_reduce
			print("[runas] %s: Masa gelatinosa le quita fuerza al golpe gordo" % nombre)
		# ...y el escudo de agua (Marea) se lo come antes que la vida.
		if runa_escudo_agua > 0.0 and amount > 0.0:
			var come: float = minf(runa_escudo_agua, amount)
			runa_escudo_agua -= come
			amount -= come
			if runa_escudo_agua <= 0.0:
				runa_agua_rota = not escudo_es_jaula() and not escudo_luz and not has_meta(&"escudo_manto")   # (mojar al que lo rompe es de la Marea: ni Jaula ni Luz)
				print("[runas] %s: se rompe su escudo de agua" % nombre)
		# ...y la costra de ambar (el Tocon ambarino) igual, despues del agua.
		if costra > 0.0 and amount > 0.0:
			var come_c: float = minf(costra, amount)
			costra -= come_c
			amount -= come_c
			if costra <= 0.0:
				costra = 0.0
				costra_rota = true
				# La de SANGRE no rebrota sola: se la vuelve a hacer bebiendo (MutacionData.costra_sangre).
				costra_espera = 0 if costra_sangre > 0.0 else costra_turnos
				print("[costra] %s: se le rompe la costra de %s" % [nombre, "sangre" if costra_sangre > 0.0 else "ambar"])
	else:
		amount *= 1.0 - clampf(runa_menos_dot, 0.0, 0.9)
	if not es_dot:
		# LO QUE LE PASA AL ENCAJAR UN GOLPE DE VERDAD (04/11, el escarabajo): se le pegan limaduras; en el aire, lo bajan.
		if amount > 0.0 and limaduras_tope > 0:
			apply_status(StatusEffects.Id.LIMADURAS)
		if amount > 0.0 and has_status(StatusEffects.Id.EN_VUELO):
			_quitar_status(StatusEffects.Id.EN_VUELO)
			derribado = true
			print("[vuelo] %s: el golpe le baja del aire" % nombre)
		_golpe_recibido = maxf(amount, 0.0)
		_golpe_frame = Engine.get_process_frames()
		# EL QUE ESTA EN LAS SOMBRAS sale al encajar un golpe de verdad (30/10, la rata sombria). El veneno no le saca.
		# (20/11) En LUNA NUEVA (el Cazador lunar) los golpes no le sacan.
		if amount > 0.0 and has_status(StatusEffects.Id.EN_SOMBRAS) and fase_luna != FASE_NUEVA:
			_quitar_status(StatusEffects.Id.EN_SOMBRAS)
			print("[sombras] %s: el golpe le saca de las sombras" % nombre)
	if alma > 0.0:
		amount = _TAlma.repartir(self, amount, es_dot)   # (14/12) la barra de almas del Rey inmortal
	var antes_hp: float = current_hp
	current_hp = maxf(0.0, current_hp - amount)
	if current_hp <= 0.0: _TUltimoAliento.caer(self)   # (12/12) el Renace del Manto aureo y el Pacto del umbrio
	if al_recibir.is_valid():
		golpe_entero = amount   # (23/11) lo que pegaba el golpe entero, sin recortar por la vida que le quedaba
		al_recibir.call(self, antes_hp - current_hp, es_dot)
	if not es_dot and amount > 0.0 and al_encajar.is_valid():
		al_encajar.call(self)   # (07/12) el Sello arcano: una runa mas o el estallido
	if not es_dot and amount > 0.0 and not oyentes_golpe.is_empty():
		for f in oyentes_golpe.filter(func(x): return (x as Callable).is_valid()):
			f.call(self, amount)   # (10/12) los campos de los Filos (campo_filo.gd)


# ¿No se le puede elegir de objetivo? En las sombras o en el aire: las areas si le dan.
# (18/11) En las sombras SI, en el turno de quien lleva ECOLOCALIZACION (ve_sombras).
func no_elegible() -> bool:
	return (en_sombras() and not ve_sombras) or has_status(StatusEffects.Id.EN_VUELO) or recompone > 0


# EN LAS SOMBRAS (30/10): ni se le ve ni se le puede elegir de objetivo; las areas si le dan.
# (20/11) Sale de las sombras sin que le peguen (el acechador al atacar desde ellas).
func salir_de_sombras() -> void:
	if has_status(StatusEffects.Id.EN_SOMBRAS):
		_quitar_status(StatusEffects.Id.EN_SOMBRAS)
		print("[sombras] %s sale de las sombras" % nombre)

# Cura vida SIN pasarse del maximo (pociones / Regeneración). No revive (si estas a 0
# es que ya perdiste el turno de tick).
# PASO UNICO de toda la curacion (pociones, regeneracion, hechizos): por eso la Herida profunda se
# descuenta aqui y no en cada sitio que cura.
func heal(amount: float) -> void:
	# (26/11, espada corta) SIN PODER CURARSE: Desjarretado con el nodo, la cura le hace daño.
	var desj = get_status(StatusEffects.Id.DESJARRETADO) if amount > 0.0 else null
	if desj != null and float(desj.extra("cura_duele")) > 0.0:
		take_damage(amount * float(desj.extra("cura_duele")))
		return
	# (02/12) CURA QUE DUELE (Desgarro): con su Herida profunda, la cura le cura (a la mitad, la de siempre) y le hace este daño.
	var herida = get_status(StatusEffects.Id.HERIDA_PROFUNDA) if amount > 0.0 else null
	if herida != null and float(herida.extra("herida_duele")) > 0.0:
		take_damage(amount * float(herida.extra("herida_duele")))
	# (02/12) CONTRA EL QUE SE CURA (Desgarro): se acaba de curar.
	if amount > 0.0:
		curado_turnos = AbilityData.CURADO_TURNOS
	current_hp = minf(max_hp, current_hp + maxf(0.0, amount) * status_heal_recv_mult() * (1.0 + runa_cura_recibida))


# --- Mana (KAN-56) ---
# EL SET BOCA DE LAS SIMAS: lo que le restaura un golpe fisico de 'dmg' de daño (vida) o un hechizo de 'coste' (maná), sin
# pasar del tope de este turno. Devuelve lo restaurado de verdad (con la vida llena, nada; y nada cuenta para el tope).
func boca_vida(dmg: float) -> float:
	if runa_boca_vida <= 0.0 or dmg <= 0.0 or not is_alive():
		return 0.0
	var queda: float = runa_boca_tope_vida - boca_vida_turno
	if queda <= 0.0:
		return 0.0
	var antes: float = current_hp
	heal(minf(dmg * runa_boca_vida, queda))
	current_hp = minf(current_hp, antes + queda)   # (la cura recibida lo puede inflar: el tope manda)
	boca_vida_turno += current_hp - antes
	return current_hp - antes


# ============================================================
#  ESTADOS ALTERADOS (KAN-58) — motor
# ============================================================

# Aplica un estado con su MAGNITUD (daño/turno del DoT, la calcula el aplicador) y
# su DURACION propias. El apilado depende del stack_mode del estado (ver
# status_effects.gd): "none" (1 instancia, resetea+sube al mas fuerte), "merge" (1
# instancia con cuenta de stacks) o "independent" (cada aplicacion = un stack con su
# propia duracion; refresh_all reinicia la duracion de TODOS los stacks existentes).
# turns < 0 = duracion base del def; magnitude < 0 = magnitud por defecto del def.
# stack_cap (>=0) = tope de stacks que ESTA aplicacion puede alcanzar (habilidades/
# enemigos flojos capan a nivel bajo; ataques especiales, mas alto). -1 = tope del def.
# 'usos' = las CARGAS que le quedan a un estado que va por veces y no por turnos (la Escolta). -1 =
# las que diga el catalogo, que es lo normal al echarlo por primera vez.
#
# EXISTE PARA LA VUELTA DE UNA PELEA. Los estados salen del combate serializados (con sus cargas ya
# gastadas dentro) y vuelven a entrar POR AQUI, asi que sin este parametro la instancia se creaba
# con las del catalogo: gastabas una entrada de la Escolta, terminabas la pelea y en la siguiente
# volvias a tener las cinco.
func apply_status(id: int, turns: int = -1, magnitude: float = -1.0,
		stacks_add: int = 1, refresh_all: bool = false, stack_cap: int = -1,
		mult_override: float = 0.0, escala: float = 1.0, usos: int = -1, nivel_veneno: int = 0) -> void:
	if recompone > 0:
		return   # (14/12) desmoronado
	var d: Dictionary = StatusEffects.def(id)
	ultimo_control_cargas = false
	var lleno: bool = _ctrl_lleno   # (la marca vale solo para ESTA llamada, salga por donde salga)
	_ctrl_lleno = false
	if d.is_empty():
		return
	# INMUNIDAD a estados (choke point unico): por AFINIDAD (el de fuego no se quema, el
	# imbuido en agua tampoco) o a medida. Cubre TODAS las vias (golpes, hechizos, skills
	# enemigas, teclas dev) porque todas pasan por aqui.
	if es_inmune(id):
		print("[estado] %s es INMUNE a %s" % [nombre, String(d.get("nombre", "?"))])
		if id == StatusEffects.Id.QUEMADURA and has_meta(&"manto_hoguera"):   # (11/12) La hoguera no arde (nodos_mantos)
			apply_status(StatusEffects.Id.HOGUERA)
		return
	# (27/11, espada larga) PIEL DE HIERRO (Voto de guardia): con su Juramento, lo malo dura 1 turno menos (nunca menos de 1).
	if bool(d.get("debuff", false)) and turns > 1:
		var jur_p = get_status(StatusEffects.Id.JURAMENTO)
		if jur_p != null and bool(jur_p.extra("piel", false)):
			turns -= 1
	# El ESCUDO DE AGUA de las runas (set Marea): mientras dura, ni Lento ni Frio (ni Congelado, 12/11).
	if runa_escudo_agua > 0.0 and not escudo_es_jaula() and (id == StatusEffects.Id.LENTO or id == StatusEffects.Id.CONGELACION 			or id == StatusEffects.Id.CONGELADO):
		print("[runas] %s: el escudo de agua para el %s" % [nombre, String(d.get("nombre", "?"))])
		runa_agua_paradas += 1
		return
	# (01/12) LAS BARRAS DE CONTROL: un control que prende no entra directo, mete CARGAS_POR_CONTROL cargas en su barra;
	# entra solo cuando la llena. Va aqui, en el choke point, y no en cada tirada: fallar no mete nada.
	if StatusEffects.es_control(id) and not lleno:
		if not _ctrl_sumar(id, CARGAS_POR_CONTROL):
			ultimo_control_cargas = true
			return
	# EL SET DOS MENTES: lo aguanta tu otra cabeza (cuando el aturdido ya iba a entrar: la barra llena se gasta igual).
	if id == StatusEffects.Id.ATURDIDO and runa_mentes_turnos > 0 and runa_mentes_espera <= 0:
		runa_mentes_espera = runa_mentes_turnos
		aviso_mentes = 1
		print("[runas] %s: Dos mentes aguanta el aturdimiento" % nombre)
		return
	# DOS MENTES (el ciempies): este aturdimiento se queda en una cabeza; solo con las dos dormidas pasa a ser de verdad.
	if id == StatusEffects.Id.ATURDIDO and dos_mentes and not _dormir_cabezas():
		return
	if id == StatusEffects.Id.DERRIBADO:
		derribo_pendiente = true
	# LAS CARGAS: un control que prende le quita una, y el agua a la de fuego.
	if StatusEffects.es_control(id) or (id == StatusEffects.Id.MOJADO and carga_elemento == Elementos.Elemento.FUEGO):
		frenar_carga()
	# FAMILIAS EXCLUYENTES: solo un estado de cada familia a la vez (hoy, los platos de cocina: no
	# puedes ir comido de dos cosas). Va aqui y no en quien da de comer porque por aqui pasan las dos
	# vias —comer en el mapa y comer en combate— y ademas la vuelta del combate
	# (StatusEffects._TInstancias.aplicar_a), que si no reconstruiria los dos platos que se excluian.
	var fam: String = String(d.get("familia", ""))
	if fam != "":
		for e in statuses.duplicate():
			if e.id() != id and e.familia() == fam:
				_quitar_status(e.id())
				print("[estado] %s: %s sustituye a %s (familia '%s')" % [
					nombre, String(d.get("nombre", "?")), String(e.d.get("nombre", "?")), fam])
	# Estados que APAGAN a otros al aplicarse: Mojado te apaga la Quemadura que llevaras.
	for id_apagado in (d.get("limpia", []) as Array):
		var quitados: int = _quitar_status(id_apagado)
		if quitados > 0:
			print("[estado] %s: %s APAGA %s" % [nombre, String(d.get("nombre", "?")),
				String(StatusEffects.def(id_apagado).get("nombre", "?"))])
	if turns < 0:
		turns = int(d.get("turns", 3))
	# (24/11) UN VENENO POR NIVEL, FIJO (el jefe: lo del Ataque se rompia): su fuerza la pone QUIEN LO SUFRE (la tabla de
	# los que pones tu si es un enemigo, la de los que te ponen si es de los tuyos) y su nivel. Lo que traiga de mas una
	# fuente (el Filo mejorado, un veneno mas fuerte de su ficha) va en proporcion a la fuerza de siempre (3 = x1).
	if id == StatusEffects.Id.VENENO:
		# (24/11) EL TIPO: el que diga quien lo pone (el Filo, por el tier de su arma) o, si no dice, el del nivel de la victima.
		if nivel_veneno < 0 and magnitude > 0.0:
			nivel_veneno = -nivel_veneno   # (02/12) el Filo: magnitud ya hecha (del basico); el nivel solo pone el nombre
		else:
			magnitude = StatusEffects.veneno_base(self, nivel_veneno) * (magnitude / StatusEffects.VENENO_BASE_DMG if magnitude > 0.0 else 1.0)
		var nom_v: String = StatusEffects.veneno_nombre(self, nivel_veneno)
		if nom_v != String(d.get("nombre", "")):
			d = d.duplicate()
			d["nombre"] = nom_v
	if magnitude < 0.0:
		magnitude = float(d.get("dot_default", 0.0))
		if magnitude <= 0.0:
			magnitude = float(d.get("heal_default", 0.0))   # Regeneración: cura por defecto (dev)
		if magnitude <= 0.0:
			magnitude = float(d.get("mana_default", 0.0))   # Regen. maná por defecto (dev)
	var mode: String = String(d.get("stack_mode", "none"))
	var maxs: int = int(d.get("max_stacks", 99))
	# (30/11) EL VENENO: 3 dosis para todos; la 4ª solo si ESTA aplicacion trae su tope (el Filo con Dosis cargadas)
	if id == StatusEffects.Id.VENENO and stack_cap < 0:
		maxs = mini(maxs, StatusEffects.VENENO_MAX_STACKS)
	if stack_cap >= 0:
		maxs = mini(maxs, stack_cap)   # esta aplicacion no puede pasar de su tope

	var nombre_estado: String = String(d.get("nombre", "?"))

	# (31/10) LA CHEPA DEL JABALI ANCESTRAL arde con la primera Quemadura que le entra.
	if id == StatusEffects.Id.QUEMADURA:
		quemar_musgo()
	if mode == "brasas":
		# CADA QUEMADURA POR SU CUENTA (06/10): se añade con sus turnos y su fuerza; en tick_statuses arde solo la mas
		# fuerte. Al tope, se va la que menos haria (la mas floja y, a igualdad, la que menos dura).
		if _count_status(id) >= maxs:
			var floja = null
			for e in statuses:
				if e.id() == id and (floja == null or e.magnitude * e.turns < floja.magnitude * floja.turns):
					floja = e
			if floja != null and floja.magnitude * floja.turns < magnitude * turns:
				statuses.erase(floja)
			else:
				return
		var nb := StatusEffects.Instance.new(d, turns, 1)
		nb.magnitude = magnitude
		statuses.append(nb)
		_invalidar_hab()
		print("[estado] %s recibe %s: %.2f/turno, %d turnos (%d a la vez, arde la mas fuerte)" % [
			nombre, nombre_estado, magnitude, turns, _count_status(id)])
		return

	if mode == "independent":
		# Una habilidad puede reiniciar la duracion de TODOS los stacks existentes.
		if refresh_all:
			for e in statuses:
				if e.id() == id:
					e.turns = turns
		# Al tope: refresca el stack mas proximo a expirar (no añade otro).
		if _count_status(id) >= maxs:
			var viejo = _min_turns_status(id)
			if viejo != null:
				viejo.turns = turns
				viejo.magnitude = maxf(viejo.magnitude, magnitude)
			print("[estado] %s: %s al tope (%d stacks) -> refresca el mas viejo (mag %.2f, %d turnos)" % [
				nombre, nombre_estado, maxs, magnitude, turns])
			return
		var ni := StatusEffects.Instance.new(d, turns, 1)
		ni.magnitude = magnitude
		ni.mult_override = mult_override
		ni.escala = escala
		if usos >= 0:
			ni.usos = usos
		statuses.append(ni)
		_invalidar_hab()
		print("[estado] %s recibe %s: +1 stack (%.2f/turno c/u, %d turnos) -> %d stacks" % [
			nombre, nombre_estado, magnitude, turns, _count_status(id)])
		return

	# "none" / "merge": una sola instancia por id.
	for e in statuses:
		if e.id() == id:
			e.turns = turns   # resetea la duracion
			e.fresh = true    # refrescar = como recien aplicado (se salta el proximo decremento)
			# Volver a echarlo REPONE las cargas (vuelves a untar el filo, vuelves a tener cinco
			# entradas); pero rehidratando desde un save manda lo que traiga el dict, o la pelea
			# siguiente empezaria con el estado lleno otra vez.
			e.usos = usos if usos >= 0 else int(e.d.get("usos", 0))
			# (24/11) UN VENENO MAS FUERTE se queda con su nombre (Veneno -> Ponzoña)
			if id == StatusEffects.Id.VENENO and magnitude > e.magnitude:
				e.d = d
			e.magnitude = maxf(e.magnitude, magnitude)   # sube al mas fuerte
			# Nivel de stat: se queda con el MAS FUERTE (mas lejos de 1.0).
			if mult_override > 0.0 and absf(mult_override - 1.0) > absf(e.base_stat_mult() - 1.0):
				e.mult_override = mult_override
			if mode == "merge":
				# El tope de ESTA aplicacion le impide SUBIR, pero no BAJA lo que ya hay: una daga T1
				# (tope 2) sobre un enemigo con 3 lo dejaba en 2.
				e.stacks = maxi(e.stacks, mini(e.stacks + stacks_add, maxs))
			e.escala = maxf(e.escala, escala)   # re-comer: se queda el plato del mejor tier
			_invalidar_hab()
			print("[estado] %s: %s re-aplicado (x%d, %.2f/turno, %d turnos)" % [
				nombre, nombre_estado, e.stacks, e.dot_damage(), turns])
			return
	var inst := StatusEffects.Instance.new(d, turns, mini(stacks_add, maxs) if mode == "merge" else 1)
	inst.magnitude = magnitude
	inst.mult_override = mult_override
	inst.escala = escala
	if usos >= 0:
		inst.usos = usos
	statuses.append(inst)
	_al_poner_status(inst)
	_invalidar_hab()
	print("[estado] %s recibe %s (x%d, %.2f/turno, %d turnos)" % [
		nombre, nombre_estado, inst.stacks, inst.dot_damage(), turns])


# Quita TODAS las instancias de un estado. Devuelve cuantas quito (0 = no lo tenia).
func _quitar_status(id: int) -> int:
	var antes: int = statuses.size()
	var quedan: Array = []
	for e in statuses:
		if e.id() != id:
			quedan.append(e)
		else:
			_al_quitar_status(e)   # deshace lo que tocara (la vida de la Guardia de carne)
	statuses = quedan
	if antes != statuses.size():
		_invalidar_hab()
	_tras_quitar()
	return antes - statuses.size()

func _tras_quitar() -> void:
	if _conmocion_pendiente > 0:
		var t_c: int = _conmocion_pendiente
		_conmocion_pendiente = 0
		if is_alive():
			apply_status(StatusEffects.Id.LENTO, t_c)
			print("[estado] %s: la conmocion le deja Lento %d turno(s)" % [nombre, t_c])


# Tick AL INICIO del turno de este combatiente: aplica el DoT de todos sus estados,
# calcula si esta ATURDIDO (pierde el turno) y decrementa/expira duraciones.
# Devuelve {damage, stunned, expired:[nombres], dot:[etiquetas]} para el log.
# DoT y stun: aplican su efecto y decrementan/expiran normal. BUFFS/DEBUFFS de stat:
# se saltan el PRIMER decremento (flag 'fresh'), asi un buff/debuff de 3 turnos sigue
# activo durante la accion de los 3 turnos (si no, se "gasta" uno antes de poder usarlo).
func tick_statuses() -> Dictionary:
	turnos_propios += 1   # (30/11) AVIVAR: una vez por turno de cada autor
	if curado_turnos > 0:
		curado_turnos -= 1   # (02/12) Contra el que se cura: se le va pasando
	# (02/12) LO QUE PIERDE, LO GANAS (Desgarro): mientras sangre, cada turno suyo cura a quien le hizo sangrar con el nodo.
	if not sangre_cura_de.is_empty():
		if has_status(StatusEffects.Id.SANGRADO):
			for quien in sangre_cura_de.keys():
				if is_instance_valid(quien) and (quien as Combatant).is_alive():
					(quien as Combatant).heal((quien as Combatant).max_hp * float(sangre_cura_de[quien]))
		else:
			sangre_cura_de.clear()
	if toxina_espera > 0:
		toxina_espera -= 1   # (30/11) Toxina que revienta: su espera corre en los turnos de la victima
	enfriar_control()   # un turno mas sin que le prenda un control: el decaimiento se va soltando
	# DOS MENTES: las cabezas dormidas pierden ESTE turno y luego se despiertan.
	cabezas_este_turno = cabezas_dormidas.duplicate()
	cabezas_dormidas = [false, false]
	# (a mano: los estados sin efecto se saltan su primer descuento, y el aviso duraba un turno de mas)
	if dos_mentes:
		quitar_estado(StatusEffects.Id.UNA_CABEZA)
	if runa_mentes_espera > 0:
		runa_mentes_espera -= 1
	# (18/11) el tope del set Boca de las simas es POR TURNO suyo
	boca_vida_turno = 0.0
	boca_mana_turno = 0.0
	fac_turno()   # (23/11) el arbol del basico: enfriamientos y lo que dura "hasta tu turno"
	var antes_de_tick: int = statuses.size()
	var total_dmg: float = 0.0
	var total_heal: float = 0.0
	var total_mana: float = 0.0
	var picor: float = 0.0   # fraccion de la energia QUE QUEDA que se pierde (el Picor del mosquito del ambar)
	var stunned: bool = false
	var paralizado: bool = false   # stunned por fallar la tirada de la Paralisis (para contarlo bien)
	var expired: Array = []
	var dot_labels: Array = []
	var heal_labels: Array = []
	var kept: Array = []
	var disipados: Array = []
	# LAS BRASAS (Quemadura, Rescoldo): de cada una, solo arde la mas fuerte (las demas se gastan igual).
	var arde: Dictionary = {}   # id -> la instancia que arde
	for e in statuses:
		if String(e.d.get("stack_mode", "")) == "brasas" and (not arde.has(e.id()) or e.magnitude > arde[e.id()].magnitude):
			arde[e.id()] = e
	for e in statuses:
		# DISIPACION (Miedo): te quita el turno SIEMPRE mientras lo tengas, pero al llegarte el
		# turno se tira a ver si se te pasa. La tirada va ANTES de marcar stunned a proposito: si
		# fuera despues siempre perderias al menos un turno y disiparse no serviria de nada. Por eso
		# el Miedo puede irse a la primera sin haber hecho nada o comerte los dos turnos enteros.
		var p_disipa: float = float(e.d.get("disipa_prob", 0.0))
		if p_disipa > 0.0 and randf() < p_disipa:
			disipados.append(str(e.d.get("nombre", "?")))
			_al_quitar_status(e)
			continue   # fuera de 'kept': se le quita y actua con normalidad
		var dmg: float = e.dot_damage()
		# (24/11) PONZOÑA Y SANGRE (arbol del Filo): con veneno Y sangrado encima, los dos hacen mas.
		if ponzona_sangre > 0.0 and (e.id() == StatusEffects.Id.VENENO or e.id() == StatusEffects.Id.SANGRADO) \
				and has_status(StatusEffects.Id.VENENO) and has_status(StatusEffects.Id.SANGRADO):
			dmg *= 1.0 + ponzona_sangre
		var cura: float = e.heal_amount()
		var mana: float = e.mana_amount()
		# Buff/debuff de stat = ni DoT, ni cura, ni maná, ni stun (se salta el primer decremento).
		# La Paralisis tampoco: sus turnos son fijos, cuenta desde el primero.
		var p_paraliza: float = float(e.d.get("paralisis", 0.0))
		# (01/12) el Derribado ("derriba") tampoco se salta el primero: se levanta al llegarle el turno, como el aturdido
		var es_stat: bool = dmg <= 0.0 and cura <= 0.0 and mana <= 0.0 and not e.is_stun() and p_paraliza <= 0.0 			and not bool(e.d.get("derriba", false)) and not bool(e.d.get("cristal", false))   # (13/12) el Cristal se rompe al empezar su turno
		if arde.has(e.id()) and arde[e.id()] != e:
			dmg = 0.0   # una brasa floja: no arde mientras haya una mas fuerte, pero se gasta igual
		if e.is_stun():
			stunned = true
		if p_paraliza > 0.0 and randf() < p_paraliza:
			stunned = true
			paralizado = true
		if dmg > 0.0:
			total_dmg += dmg
			dot_labels.append("%s %.1f" % [str(e.d.get("icono", "?")), dmg])
			if al_recibir.is_valid():
				_dot_desglose[str(e.d.get("nombre", "?"))] = float(_dot_desglose.get(str(e.d.get("nombre", "?")), 0.0)) + dmg
		if cura > 0.0:
			total_heal += cura
			heal_labels.append("%s %.1f" % [str(e.d.get("icono", "?")), cura])
		if mana > 0.0:
			total_mana += mana
		picor += float(e.d.get("picor", 0.0))
		if es_stat and e.fresh:
			e.fresh = false   # se salta el primer decremento: activo durante este turno
			kept.append(e)
			continue
		# LOS PLATOS NO SE GASTAN POR TURNOS. Se venden como "20 minutos" y su duracion esta escrita
		# como los turnos que caben en 20 min AL RELOJ DE FUERA (5 s por turno), pero aqui dentro un
		# turno dura uno o dos segundos -- y encima cada combatiente tiene los SUYOS, mas o menos
		# seguidos segun su velocidad. Resultado medido en el playtest: dos personajes comen a la vez
		# y a uno le quedan 6 minutos cuando al otro ya se le ha acabado. Y con la velocidad de
		# combate x2, mas rapido todavia.
		#
		# Se los gasta el reloj DE VERDAD (combat._tick_platos y Game.estados_mapa.tick_estados), que corre igual
		# para todos y no sabe de turnos ni de ATB.
		if e.es_tiempo_real():
			kept.append(e)
			continue
		# LAS PASIVAS QUE SE VEN (12/11, la Polilla insomne): son de su ficha, no se gastan.
		if bool(e.d.get("pasiva", false)) or bool(e.d.get("de_la_pelea", false)):
			kept.append(e)
			continue
		e.turns -= 1
		if e.turns <= 0:
			expired.append(str(e.d.get("nombre", "?")))
			_al_quitar_status(e)   # deshace lo que el estado hubiera tocado (vida de la Guardia)
		else:
			kept.append(e)
	statuses = kept
	if antes_de_tick != statuses.size():
		_invalidar_hab()
	_tras_quitar()
	# Lo que aguanta el estomago (plato de Encurtidos): recorta TODO el daño por turno de una vez,
	# ya sumado, en vez de estado por estado. Es lo mismo (la suma es lineal) y ademas asi el plato
	# no se puede "colar" dentro de la propia reduccion.
	total_dmg *= status_dot_taken_mult()
	if total_dmg > 0.0:
		ultimo_dot = _dot_desglose.duplicate()   # (solo con el gancho del simulador puesto: si no, vacio)
		_dot_desglose.clear()
		take_damage(total_dmg, true)   # DoT: NO lo tapa el escudo del sequito (pega limpio)
		# Y cada tick que AGUANTAS enseña Voluntad (08/10/2026). Solo a los personajes en pelea: fuera
		# de ella no hay ficha a la que apuntarlo (pj_de_combatant devuelve null).
		if stats_multiplicativas:
			var pj_dot: PersonajeData = Game.estados_mapa.pj_de_combatant(self)
			if pj_dot != null:
				Game.excelia.ganar_voluntad_dot(total_dmg, max_hp, pj_dot)
	if total_heal > 0.0:
		heal(total_heal)
	if total_mana > 0.0:
		regen_mana(total_mana)
	var energia_perdida: float = current_energy * minf(picor, 1.0) if picor > 0.0 else 0.0
	if energia_perdida > 0.0:
		spend_energy(energia_perdida)
		print("[estado] %s pierde energía por el picor: %.2f | EN %.2f/%.2f" % [nombre, energia_perdida,
			current_energy, max_energy])
	# Log de consola para montar Excel (combate completo copiable). Un [estado] por
	# tick con el desglose de DoT + la vida resultante, mas expiraciones y aturdido.
	if total_dmg > 0.0:
		print("[estado] %s sufre DoT: %s = %.2f | HP %.2f/%.2f" % [
			nombre, " ".join(dot_labels), total_dmg, current_hp, max_hp])
	if total_heal > 0.0:
		print("[estado] %s se cura: %s = %.2f | HP %.2f/%.2f" % [
			nombre, " ".join(heal_labels), total_heal, current_hp, max_hp])
	if total_mana > 0.0:
		print("[estado] %s recupera maná: %.2f | MP %.2f/%.2f" % [
			nombre, total_mana, current_mp, max_mp])
	for nom in expired:
		print("[estado] %s: expira %s" % [nombre, nom])
	for nom in disipados:
		print("[estado] %s: se le pasa el %s (se disipa) -> actua con normalidad" % [nombre, nom])
	if stunned:
		print("[estado] %s aturdido: pierde el turno" % nombre)
	return {"damage": total_dmg, "heal": total_heal, "mana": total_mana, "energia": energia_perdida, "stunned": stunned, "paralizado": paralizado,
		"expired": expired, "dot": dot_labels, "heal_labels": heal_labels}


# --- Consultas / agregadores ---
# Le quita un estado, esté como esté. Lo usa lo que se AGOTA por su cuenta y no por el reloj de
# turnos (la Escolta al gastar su ultima carga). Devuelve si habia algo que quitar.
#
# No refresca cachés a proposito: es el mismo trato que consumir_amplificadores. Si algun dia se
# quita por aqui un estado que toque stats, ahi si habra que refrescar la ficha a mano.
# (24/11) DETONAR un daño por turno (Desangrar de la Puñalada, Toxina que revienta del Filo): todo lo que le quedaba por
# hacer (su daño por turno x sus turnos, cada carga), de golpe, y se le quita. Devuelve el daño hecho.
func detonar_estado(id: int, fraccion: float = 1.0) -> float:
	if id < 0 or not is_alive():
		return 0.0
	var queda: float = 0.0
	for e in statuses:
		if e.id() == id:
			queda += e.dot_damage() * float(maxi(0, e.turns))
	queda *= fraccion
	if queda <= 0.0:
		return 0.0
	quitar_estado(id)
	take_damage(queda)
	return queda


# AVIVAR (30/11, la daga: Desangrar, el Remate que aviva y Veneno vivo; idea de HSR): sus DoT (todos, o solo los de 'solo')
# le hacen AHORA el daño de un turno, como en su tick (Ponzoña y sangre, solo la brasa mas fuerte, lo que recorte el daño por
# turno), SIN gastar turnos ni cargas. Una vez por turno de 'autor' a cada uno. Devuelve el daño hecho. 'mult': lo que pega de
# mas al avivarlos CON UNA HABILIDAD (30/11, el jefe: Desangrar y Reabrir x1,4; los ticks normales no cambian, que ya hay runas).
func avivar_dots(autor: Combatant, solo: Array = [], mult: float = 1.0) -> float:
	if not is_alive():
		return 0.0
	var clave: int = autor.get_instance_id() if autor != null else 0
	var marca: int = autor.turnos_propios if autor != null else -1
	if _avivado_en.has(clave) and int(_avivado_en[clave]) == marca:
		return 0.0
	var arde: Dictionary = {}
	for e in statuses:
		if String(e.d.get("stack_mode", "")) == "brasas" and (not arde.has(e.id()) or e.magnitude > arde[e.id()].magnitude):
			arde[e.id()] = e
	var total: float = 0.0
	var etiquetas: Array = []
	for e in statuses:
		if not solo.is_empty() and not solo.has(e.id()):
			continue
		var dmg: float = e.dot_damage()
		if dmg <= 0.0 or (arde.has(e.id()) and arde[e.id()] != e):
			continue
		if ponzona_sangre > 0.0 and (e.id() == StatusEffects.Id.VENENO or e.id() == StatusEffects.Id.SANGRADO) 				and has_status(StatusEffects.Id.VENENO) and has_status(StatusEffects.Id.SANGRADO):
			dmg *= 1.0 + ponzona_sangre
		total += dmg
		etiquetas.append("%s %.1f" % [str(e.d.get("icono", "?")), dmg])
	if total <= 0.0:
		return 0.0
	_avivado_en[clave] = marca
	total *= status_dot_taken_mult() * mult
	take_damage(total, true)   # como un DoT: no lo tapa el escudo del sequito
	print("[estado] %s: le avivan %s = %.2f | HP %.2f/%.2f" % [nombre, " ".join(etiquetas), total, current_hp, max_hp])
	return total


func quitar_estado(id: int) -> bool:
	var fuera: bool = false
	for i in range(statuses.size() - 1, -1, -1):
		if statuses[i].id() == id:
			# (30/11) deshace lo que tocara, como al caducar (la vida de la Guardia de carne se quedaba doble; su arbol: Lo
			# que queda, Furia contenida)
			var inst = statuses[i]
			statuses.remove_at(i)
			_al_quitar_status(inst)
			fuera = true
	return fuera

# LE QUEMAN EL MUSGO DE LA CHEPA (31/10, el Jabali ancestral): si lo tiene y aun no se lo han quemado. True si arde ahora.
func quemar_musgo() -> bool:
	if chepa_areas <= 0.0 or has_status(StatusEffects.Id.MUSGO_QUEMADO) or not is_alive():
		return false
	apply_status(StatusEffects.Id.MUSGO_QUEMADO)
	print("[jabali] a %s le arde el musgo de la chepa" % nombre)
	return true


func status_evade_flat() -> float:
	var s: float = sigilo("esquiva")   # (24/11) Pies en la niebla
	for e in statuses:
		s += e.flat_de("evade_flat")
	return s


# RESISTENCIA A ESTADOS de este combatiente, TODO junto: la suya de siempre (armadura + base, la
# pone Game al montarlo) mas lo que aporten los estados (plato de Estómago).
#
# Existe para que haya UN solo sitio que conteste "cuanto resiste este", porque la probabilidad de
# meter un estado se calcula en cinco puntos distintos (golpes, hechizos, habilidades del jugador,
# habilidades enemigas, imbuiciones) y si uno se queda leyendo status_resist a pelo el plato
# funciona a medias segun quien te ataque, que es justo el bug que no se ve.
# YA NO SE CAPA AL 95%. El tope existia porque la formula era una RESTA (1 - resistencia) y ahi el
# 100% era inmunidad literal: habia que cortar antes de llegar. Con el cociente de
# StatusEffects.prob_final la resistencia es ilimitada y nunca hace inmune, que es justo lo que hace
# falta para que dentro de ocho tiers de armadura subirla siga significando algo. 3.0 = 300%.
#
# 'id' = para que estado se pregunta. Hay resistencias que solo valen para una FAMILIA: los enemigos
# de piedra aguantan el mazazo (control) pero no el veneno. -1 = "en general", lo que pintan las
# fichas.
#
# 'con_afinidad' = false devuelve lo mismo SIN el descuento del manto elemental. Sirve para saber si
# ha sido la afinidad la que te ha librado (y cobrarle una carga solo entonces): es el mismo servicio
# que daba stun_taken_mult(false).
func resist_estados(id: int = -1, con_afinidad: bool = true) -> float:
	var r: float = status_resist + status_resist_flat() + fac_resist_def   # (30/11) + Firme (defendiendo)
	if id >= 0 and StatusEffects.es_control(id):
		r += _resist_control_extra(con_afinidad)
	# Y lo que este bicho tenga DICHO sobre ESE estado en concreto (al trent el fuego le prende mas
	# facil). Suma, no multiplica, porque el carril de la formula es la resistencia -- meterlo por
	# un multiplicador aparte es justo el lio del que se saco stun_taken_mult en su dia.
	if id >= 0 and resist_estado.has(id):
		r += float(resist_estado[id])
	# LA VOLUNTAD, contra TODOS los estados por igual (decision del usuario, 08/10/2026: "la resistencia
	# a efectos es para todos por igual"). La de este nivel (la habilidad) mas la que grabaste al ascender.
	r += resist_voluntad_bake + StatsMath.resist_de_voluntad(hab("voluntad"))
	return maxf(r, -0.9)


# LA DEFENSA MAGICA de este combatiente, en UN sitio: el jugador por la formula multiplicativa (base
# + armadura, por la Voluntad) y el enemigo por la aditiva. La usan los hechizos que recibe, los golpes
# magicos de los enemigos (fase 3) y las fichas: si cada uno la calculara, la armadura se le olvidaria
# a alguno.
func mdef_value() -> float:
	return _mdef_sin_estados() * preload("res://scripts/core/combatant/def_magica_estados.gd").mult(self)   # (13/12) Roído, Vulnerable


func _mdef_sin_estados() -> float:
	var ab := abilities_eff()
	if stats_multiplicativas:
		return StatsMath.magic_jugador(ab, base_magic + extra_magic_def) * (1.0 + runa_mdef_pct)
	if StatsMath.reglas_nuevas:
		return StatsMath.magic_jugador(ab, base_magic)
	return StatsMath.magic_value(ab, level, base_magic)


func eficacia_estados() -> float:
	return maxf(eficacia + _eficacia_flat() + eficacia_bake
		+ StatsMath.eficacia_de_destreza(hab("destreza")), 0.0)


# Para el registro: "Mareo 3/5".
func texto_barra(id: int) -> String:
	return "%s %d/%d" % [nombre_barra(id), cargas_control(id), umbral_control(id)]


# Mete 'n' cargas en la barra de 'id' SIN tirar (los nodos de Mareo: el golpe que no aturde, el escudazo que marea...). Si
# la llena, entra el estado (con su duracion de siempre). Devuelve true si ha entrado.
func sumar_cargas_control(id: int, n: int) -> bool:
	if n <= 0 or not StatusEffects.es_control(id) or es_inmune(id) or not is_alive():
		return false
	if not _ctrl_sumar(id, n):
		return false
	_ctrl_lleno = true
	apply_status(id)
	_ctrl_lleno = false
	return has_status(id)


# Suma a la barra; true si la ha llenado (y entonces la vacia y apunta la caida).
func _ctrl_sumar(id: int, n: int) -> bool:
	# (02/12) IMPARABLE (Martillo de guerra): cargando, cada control mete una carga menos (nunca menos de 1).
	if charging != null and charging.carga_imparable and n > 1:
		n -= 1
	ctrl_cargas[id] = cargas_control(id) + n
	_ctrl_recibio[id] = true
	var pide: int = umbral_control(id)
	if cargas_control(id) < pide:
		print("[control] %s: +%d de %s (%d / %d)" % [nombre, n, String(StatusEffects.def(id).get("nombre", "?")),
			cargas_control(id), pide])
		return false
	ctrl_cargas[id] = 0
	_ctrl_caidas[id] = int(_ctrl_caidas.get(id, 0)) + 1
	_ctrl_frio[id] = 0
	print("[control] %s: se llena la barra de %s (%d): ENTRA; la siguiente pide %d" % [nombre,
		String(StatusEffects.def(id).get("nombre", "?")), pide, umbral_control(id)])
	return true


# DOS MENTES (05/11, sus palabras): "se estunee dos veces, o con un ataque de area que golpee a las dos cabezas, y que cada
# cabeza lleve su contador". Duerme una cabeza (o las dos, si es de area). Devuelve true si ya no queda ninguna despierta:
# entonces SI es un Aturdido de los de siempre, y apply_status sigue.
func _dormir_cabezas() -> bool:
	var area: bool = aturdir_en_area
	aturdir_en_area = false
	for _k in (2 if area else 1):
		var c: int = _cabeza_siguiente()
		if bool(cabezas_dormidas[c]):
			break
		cabezas_dormidas[c] = true
		_cabeza_control[c] = int(_cabeza_control[c]) + 1
		_cabeza_frio[c] = 0
	if bool(cabezas_dormidas[0]) and bool(cabezas_dormidas[1]):
		quitar_estado(StatusEffects.Id.UNA_CABEZA)
		return true
	apply_status(StatusEffects.Id.UNA_CABEZA)
	aviso_mentes = 2
	frenar_carga()
	return false


# RETIRA un estado desde fuera del tick de turnos. Lo usa el reloj de los platos (combat._tick_platos),
# que los gasta por tiempo real y no por turnos: tiene que deshacer lo que el estado tocara (la vida
# de la Guardia) y tirar la cache de habilidades igual que hace tick_statuses al expirar uno.
func retirar_status(inst) -> void:
	var i: int = statuses.find(inst)
	if i < 0:
		return
	statuses.remove_at(i)
	_al_quitar_status(inst)
	_invalidar_hab()

func hab(clave: String) -> float:
	var base: float = float(abilities.get(clave))
	return base * _hab_mult(clave)

# Abilities EFECTIVAS. Si no hay ningun estado que toque habilidades devuelve el objeto original tal
# cual (caso normal: cero copias, cero basura); solo duplica cuando de verdad hace falta.
func abilities_eff() -> Abilities:
	if _abilities_eff != null:
		return _abilities_eff
	var toca: bool = false
	for e in statuses:
		if not (e.d.get("hab_mult", {}) as Dictionary).is_empty():
			toca = true
			break
	if not toca:
		_abilities_eff = abilities
		return _abilities_eff
	var a: Abilities = abilities.duplicate() as Abilities
	for clave in StatusEffects._TTextosEstado.NOMBRE_HABILIDAD:
		a.set(clave, int(round(float(abilities.get(clave)) * _hab_mult(str(clave)))))
	_abilities_eff = a
	return _abilities_eff


func limpiar_debuffs(cuantos: int = 99) -> Array:
	if cuantos <= 0:
		return []
	var ids: Array = []
	for e in statuses:
		# (01/12) lo que no se cura (la Cojera: lo que rompe el Rompepiernas, roto se queda)
		if bool(e.d.get("debuff", false)) and not bool(e.d.get("no_se_limpia", false)) and not ids.has(e.id()):
			ids.append(e.id())
	ids.shuffle()
	var out: Array = []
	for id_est in ids:
		if out.size() >= cuantos:
			break
		_quitar_status(id_est)   # se lleva TODAS las instancias de ese estado (sus stacks)
		out.append(str(StatusEffects.def(id_est).get("nombre", "?")))
	if not out.is_empty():
		print("[estado] %s se limpia: %s" % [nombre, ", ".join(out)])
	return out


# Las puertas en un numero, para mandarlas en la instantanea del espejo (ver puertas_remotas).
func puertas() -> int:
	var v: int = 0
	if silenciado():
		v |= PUERTA_SILENCIO
	if enraizado():
		v |= PUERTA_ENRAIZADO
	if enroscado():
		v |= PUERTA_ENROSCADO
	if pegado():
		v |= PUERTA_PEGADO
	if congelado():
		v |= PUERTA_CONGELADO
	if pringado():
		v |= PUERTA_PRINGADO
	return v


# ¿Puede llegar a dar un golpe AHORA MISMO? Junta las dos cosas que se lo impiden:
#   - lo que te quita el turno: Aturdido y Miedo (los dos llevan is_stun)
#   - lo que te clava al suelo: Enraizado
# El SILENCIO no cuenta: te corta las jugadas, no el brazo, y el golpe basico te lo deja.
#
# No lo usan los turnos normales (el del jugador y el del bicho se apoyan en el flag que devuelve
# tick_statuses, que es donde ademas se tira la disipacion del Miedo). Esto es para los golpes que
# saltan FUERA de tu turno -- hoy el ataque de seguimiento de la Escolta --, que no pasan por ningun
# tick y por tanto no se enteraban de nada: entrabas a pegar aturdido, con miedo o enraizado.
func puede_atacar() -> bool:
	if enraizado():
		return false
	return not aturdido()

func roll_on_hit(target: Combatant) -> Array:
	var aplicados: Array = []
	if target == null:
		return aplicados
	for a0 in on_hit:
		if a0.estado < 0:
			continue
		var a = a0
		if carga_elemento == Elementos.Elemento.FUEGO and a0.estado == StatusEffects.Id.VENENO and a0.prob > 0.0 \
				and randf() < minf(CALOR_QUEMA * cargas, a0.prob) / a0.prob:
			a = a0.duplicate()
			a.estado = StatusEffects.Id.QUEMADURA
		# Mi eficacia contra su resistencia, por la puerta comun (ver StatusEffects.prob_final).
		var p: float = StatusEffects.prob_final(a.prob, self, target, a.estado)
		if randf() >= p:
			target.anotar_intento_estado(self, a.estado, false)
			continue
		target.anotar_intento_estado(self, a.estado, true)
		var mag: float = StatusEffects.app_magnitude(a, atk(), motion_value, atk(), target)   # del golpe real que acaba de encajar
		# N stacks por tirada, igual que la rama de habilidades enemigas. Antes se aplicaba
		# siempre 1 e ignoraba a.stacks: hoy ningun on_hit lo usa, pero el dia que se ponga
		# tiene que hacer lo que dice el dato y no fallar en silencio.
		var mv: Array = preload("res://scripts/core/estados/veneno_jugador.gd").mag_y_nivel(a.estado, self, target, runa_mag(a.estado, mag, target))   # (25/12) el tuyo, de tu basico
		for _s in maxi(1, a.stacks):
			target.apply_status(a.estado, runa_turnos(a.estado, a.turns), mv[0], 1, false, a.cap, 0.0, 1.0, -1, mv[1])
		aplicados.append(str(StatusEffects.def(a.estado).get("nombre", "?")))
	aplicados.append_array(tirar_refuerzo(target, atk()))
	return aplicados


# LOS REFUERZOS (06/10: Avivado, Afilado): lo que añade cada golpe suyo que acierta mientras lleve ese estado. 'golpe' =
# lo que pega ese golpe sobre el papel (el fuego arde un % de el). Devuelve los nombres que han entrado.
func tirar_refuerzo(target: Combatant, golpe: float) -> Array:
	var out: Array = []
	if target == null or not target.is_alive():
		return out
	for e in statuses:
		var est: int = int(e.d.get("golpe_estado", -1))
		if est < 0 or target.es_inmune(est):
			continue
		if randf() >= StatusEffects.prob_final(float(e.d.get("golpe_prob", 1.0)), self, target, est):
			target.anotar_intento_estado(self, est, false)
			continue
		target.anotar_intento_estado(self, est, true)
		var mag: float = StatusEffects.magnitud_de(est, atk(), golpe, target, motion_value)
		var mv: Array = preload("res://scripts/core/estados/veneno_jugador.gd").mag_y_nivel(est, self, target, runa_mag(est, mag, target))   # (25/12) el tuyo, de tu basico
		target.apply_status(est, runa_turnos(est, -1), mv[0], 1, false, -1, 0.0, 1.0, -1, mv[1])
		out.append(str(StatusEffects.def(est).get("nombre", "?")))
	return out
