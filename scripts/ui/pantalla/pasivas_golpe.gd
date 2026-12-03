# ============================================================
# PASIVAS AL GOLPEAR: espinas, acido, aura fria, reventones, contagio, dividirse, florecer, reflejo y la camada
# (tema de combat.gd; llega a la capa por _pantalla)
# ============================================================
extends RefCounted

const CombatTactico = preload("res://scripts/ui/combat_tactico.gd")
const Mod = preload("res://scripts/ui/combat.gd")

var _pantalla   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_pantalla = capa


func _pasiva_al_golpearle(obj: Combatant, quien: Combatant, dmg: float = 0.0) -> void:
	if obj == null or _pantalla.final_pelea._pasiva_hecha.has(obj):
		return
	_pantalla.final_pelea._pasiva_hecha[obj] = true
	_reflejo(obj, quien)
	_espinas(obj, quien)
	_esporas(obj, quien)
	_acido_piel(obj, quien)
	_devolver_corte(obj, quien, dmg)
	_vuelo_corto(obj, quien)
	if obj == null or quien == null or obj.al_ser_golpeado.is_empty() or obj.al_ser_golpeado_prob <= 0.0 \
			or not _pantalla._enemies.has(obj) or not quien.is_alive():
		return
	# MOJADO, el de fuego (y la ceniza) no salpica: el agua le apaga las llamas (06/10, su regla).
	if obj.pasiva_se_apaga_mojado and obj.has_status(StatusEffects.Id.MOJADO):
		return
	if _pantalla.turno_mapa.hueco_entre(quien, obj) > Mod._TPasivasMult.HUECO_CUERPO_A_CUERPO:
		return
	if randf() >= obj.al_ser_golpeado_prob:
		return
	var ab := AbilityData.new()
	ab.efectos = obj.al_ser_golpeado
	var puestos: Array = _pantalla.enemigos.defensa_jugador._enemy_tirar_efectos(obj, ab, quien, 1.0, "objetivo")
	if obj.al_ser_golpeado_fx >= 0:
		_pantalla.efectos._fx_golpe(obj, quien, 0.0, false, false, Elementos.Elemento.NINGUNO, obj.al_ser_golpeado_fx, 1.0, true)
	var que: String = obj.al_ser_golpeado_texto if obj.al_ser_golpeado_texto != "" \
		else ("polvo" if obj.al_ser_golpeado_fx == CombatFX.Estilo.SIMA_POLVO else "una bocanada")
	_pantalla._log_extra("%s suelta %s sobre %s%s" % [_pantalla._etq(obj), que, quien.nombre,
		(": " + ", ".join(puestos)) if not puestos.is_empty() else ", que aguanta"])


# LAS ESPORAS (31/10, el Jabali ancestral, ver MutacionData): al que le pega CUERPO A CUERPO, a veces (esporas_prob)
# sus setas sueltan una nube (esporas_radio px desde el) que deja Veneno a todos los tuyos de dentro. Con su dibujo
# (CombatFX.Estilo.JABALI_ESPORAS, la bocanada de polvo y las motitas).
func _esporas(obj: Combatant, quien: Combatant) -> void:
	if obj == null or quien == null or obj.esporas_prob <= 0.0 or not _pantalla._enemies.has(obj) or not obj.is_alive() \
			or not quien.is_alive() or _pantalla._espejo:
		return
	if _pantalla.turno_mapa.hueco_entre(quien, obj) > Mod._TPasivasMult.HUECO_CUERPO_A_CUERPO:
		return   # solo cuerpo a cuerpo
	if randf() >= obj.esporas_prob:
		return
	var a_quien: Array = []
	for al in _pantalla._aliados:
		if al.is_alive() and (_pantalla.turno_mapa.pies_de(al).distance_to(_pantalla.turno_mapa.pies_de(obj)) \
				<= obj.esporas_radio + _pantalla.turno_mapa.radio_pisa(al)):
			a_quien.append(al)
	if a_quien.is_empty():
		a_quien.append(quien)
	var ab := AbilityData.new()
	var sa := StatusApplication.new()
	sa.estado = StatusEffects.Id.VENENO
	sa.prob = obj.esporas_veneno
	ab.efectos = [sa]
	_pantalla.efectos._fx_golpe(obj, obj, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.JABALI_ESPORAS, 1.0, true)
	var puestos: Array = []
	for al in a_quien:
		for nom in _pantalla.enemigos.defensa_jugador._enemy_tirar_efectos(obj, ab, al, 1.0, "objetivo"):
			puestos.append("%s (%s)" % [nom, (al as Combatant).nombre])
	_pantalla._log_extra("🍄 %s suelta una nube de esporas%s" % [_pantalla._etq(obj), (": " + ", ".join(puestos)) if not puestos.is_empty() else ""])


# LA CHEPA QUE AGUANTA (31/10, el Jabali ancestral, ver MutacionData): lo que le queda a un golpe de AREA de los tuyos
# ('area') con su musgo puesto. Sin area, o quemado, entero.
func mult_chepa(obj: Combatant, area: bool) -> float:
	if obj == null or not area or obj.chepa_areas <= 0.0 or obj.has_status(StatusEffects.Id.MUSGO_QUEMADO):
		return 1.0
	return 1.0 - obj.chepa_areas


# ¿Este golpe de los tuyos es de FUEGO? (el elemento del golpe, o el de la imbuicion que lo ha puesto). Si lo es y le
# entra al Jabali ancestral, le quema el musgo.
func fuego_al_musgo(obj: Combatant, elem: int) -> void:
	if obj != null and elem == Elementos.Elemento.FUEGO and obj.quemar_musgo():
		_pantalla._log_extra("🔥 ¡A %s le arde el musgo de la chepa! Ya no le aguanta las áreas." % _pantalla._etq(obj))


# ESPINAS (06/10, el slime punzante y el brotado punzante, ver MutacionData): al que le pega CUERPO A CUERPO, a veces
# (espinas_prob, 30 %), le lanza sus puas: espinas_dano de su ataque (50 %) a TODOS los tuyos que le rodean (pegados a
# el, a un paso como el golpe que lo provoca). Con su gesto de lanzar puas y el anillo de cristales (SLIME_PUAS).
const RADIO_ESPINAS := 46.0   # el anillo de puas que se ve (desde su centro)

func _espinas(obj: Combatant, quien: Combatant) -> void:
	if obj == null or quien == null or not obj.espinas or obj.espinas_prob <= 0.0 or not _pantalla._enemies.has(obj) \
			or not obj.is_alive() or not quien.is_alive():
		return
	if _pantalla.turno_mapa.hueco_entre(quien, obj) > Mod._TPasivasMult.HUECO_CUERPO_A_CUERPO:
		return   # solo cuerpo a cuerpo
	if randf() >= obj.espinas_prob:
		return
	var a_quien: Array = []
	for al in _pantalla._aliados:
		if al.is_alive() and _pantalla.turno_mapa.hueco_entre(al, obj) <= Mod._TPasivasMult.HUECO_CUERPO_A_CUERPO:
			a_quien.append(al)
	if a_quien.is_empty():
		a_quien.append(quien)
	var dano: float = obj.atk() * obj.espinas_dano
	if _pantalla._fx != null:
		_pantalla.efectos._fx_tanda(_pantalla._fx.ultima_tanda() + 1)
	# EL ANILLO DE PUAS por el suelo (sin tocar el suelo de la accion en curso: es su respuesta, no tu golpe).
	if _pantalla._fx != null:
		var arena: Node = _pantalla.turno_mapa._arena()
		var anillo := CombatFormas.circulo(_pantalla.turno_mapa.pies_de(obj), RADIO_ESPINAS)
		var sem: int = SlimeAire.semilla_con_color(randi(), Color(0.85, 0.2, 0.2))
		if arena != null:
			_pantalla._fx.suelo_fx.pedir_suelo(arena, anillo, SueloRoto.Tipo.SLIME_PUAS, sem, 0.0)
		_pantalla.espejo._apuntar_suelo_red(SueloRoto.Tipo.SLIME_PUAS, anillo, sem, 0.0)
	var nombres: Array = []
	for i in a_quien.size():
		var v: Combatant = a_quien[i]
		v.take_damage(dano)
		nombres.append(v.nombre)
		# El primero lleva su gesto (lanzar puas); los demas, solo el numero.
		_pantalla.efectos._fx_golpe(obj, v, dano, false, false, obj.elemento_ataque, CombatFX.Estilo.SLIME_GOLPE, 1.0,
			false, "", AbilityData.Gesto.AUTO, &"lanzar_puas" if i == 0 else &"")
	_pantalla._update_hp()
	_pantalla._log_extra("🦔 %s suelta sus púas: %s de daño a %s" % [_pantalla._etq(obj), Mod._n(dano), ", ".join(nombres)])


# DEVOLVER LOS CORTES (06/10, la obsidiana: "como es debil a contundente, tiene prob de reflejar los ataques de corte y
# devolvertelos"): al que le pega con un arma de CORTE, a veces (20 %), le devuelve una parte del daño (la mitad).
func _devolver_corte(obj: Combatant, quien: Combatant, dmg: float) -> void:
	if obj == null or quien == null or obj.devuelve_corte_prob <= 0.0 or dmg <= 0.0 or not _pantalla._enemies.has(obj) \
			or not quien.is_alive() or quien.dano_tipo != 0:
		return
	if randf() >= obj.devuelve_corte_prob:
		return
	var vuelta: float = dmg * obj.devuelve_corte_frac
	quien.take_damage(vuelta)
	_pantalla.efectos._fx_golpe(obj, quien, vuelta, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.PASIVA_DESTELLO, 0.8,
		false)
	_pantalla._update_hp()
	_pantalla._log_extra("🪞 Las aristas de %s le devuelven el corte a %s y le infligen %s de daño" % [_pantalla._etq(obj), quien.nombre, Mod._n(vuelta)])


# VUELO CORTO (05/11, el Vendaval rojo, ver MutacionData): al encajar un golpe CUERPO A CUERPO, a veces (30 %) bate las
# alas, salta hacia atras (el mismo salto que la rata sombria al esquivar) y le suelta un corte de viento a quien le pego.
# Solo en el mapa (en la fila no hay atras) y quien lleva la pelea.
const VUELO_CORTO_PX := 45.0

func _vuelo_corto(obj: Combatant, quien: Combatant) -> void:
	if obj == null or quien == null or obj.vuelo_corto_prob <= 0.0 or not _pantalla._enemies.has(obj) or not obj.is_alive() \
			or not quien.is_alive() or _pantalla._espejo or quien.a_distancia:
		return
	if _pantalla.turno_mapa.hueco_entre(quien, obj) > Mod._TPasivasMult.HUECO_CUERPO_A_CUERPO:
		return   # solo cuerpo a cuerpo
	if randf() >= obj.vuelo_corto_prob:
		return
	_pantalla.turno_mapa.impactos.pedir_salto_atras(obj, quien, VUELO_CORTO_PX)
	var d: float = _pantalla.enemigos.golpes_extra.corte_viento(obj, quien, obj.cortes_viento if obj.cortes_viento > 0.0 else 0.5)
	_pantalla._update_hp()
	_pantalla._log_extra("💨 %s bate las alas, salta atrás y le suelta un corte a %s%s" % [_pantalla._etq(obj), quien.nombre,
		" y le inflige %s de daño" % Mod._n(d) if d > 0.0 else ", que lo esquiva"])


# ACIDO EN LA PIEL (06/10, el slime pestilente, ver MutacionData): al que le pega CUERPO A CUERPO, a veces (acido_prob,
# 30 %), el acido le come el arma: sus acido_efectos (Debil), con su resistencia, por la puerta comun.
func _acido_piel(obj: Combatant, quien: Combatant) -> void:
	if obj == null or quien == null or not obj.acido_piel or obj.acido_prob <= 0.0 or obj.acido_efectos.is_empty() \
			or not _pantalla._enemies.has(obj) or not quien.is_alive():
		return
	if _pantalla.turno_mapa.hueco_entre(quien, obj) > Mod._TPasivasMult.HUECO_CUERPO_A_CUERPO:
		return   # solo cuerpo a cuerpo
	if randf() >= obj.acido_prob:
		return
	var ab := AbilityData.new()
	ab.efectos = obj.acido_efectos
	# (si sale, prende: la probabilidad ya la ha tirado la pasiva; la resistencia del que pega sigue contando)
	var puestos: Array = _pantalla.enemigos.defensa_jugador._enemy_tirar_efectos(obj, ab, quien, 1.0, "objetivo", 1.0)
	_pantalla.efectos._fx_golpe(obj, quien, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.SLIME_GOLPE, 0.8, true)
	_pantalla._log_extra("🧪 El ácido de %s le come el arma a %s%s" % [_pantalla._etq(obj), quien.nombre,
		(": " + ", ".join(puestos)) if not puestos.is_empty() else ", que aguanta"])


# AURA FRIA (07/10, el slime de escarcha, ver MutacionData): quien acaba su turno PEGADO a el (a un paso, como un golpe
# cuerpo a cuerpo) puede quedar congelado (aura_prob, 35 %; con su resistencia, por la puerta comun). Solo en el mapa (en
# la fila no hay "pegado") y quien lleva la pelea. Uno por cada escarcha que le toque.
func _aura_fria(c: Combatant) -> void:
	if c == null or not c.is_alive() or not _pantalla._aliados.has(c) or _pantalla._espejo:
		return
	for e in _pantalla._enemies:
		var en: Combatant = e
		if not en.aura_fria or en.aura_efectos.is_empty() or not en.is_alive():
			continue
		if _pantalla.turno_mapa.hueco_entre(c, en) > Mod._TPasivasMult.HUECO_CUERPO_A_CUERPO:
			continue
		if randf() >= en.aura_prob:
			continue
		var ab := AbilityData.new()
		ab.efectos = en.aura_efectos
		var puestos: Array = _pantalla.enemigos.defensa_jugador._enemy_tirar_efectos(en, ab, c, 1.0, "objetivo", 1.0)
		# Si le congela, su DESTELLO HELADO en los pies (ProfundoAire.HELADA): el hielo le sube por las piernas.
		if not puestos.is_empty():
			_pantalla.efectos._fx_golpe(en, c, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.PROFUNDO_HELADA, 0.8, true)
		_pantalla._log_extra("❄ El frío de %s le cala a %s%s" % [_pantalla._etq(en), c.nombre,
			(": " + ", ".join(puestos)) if not puestos.is_empty() else ", que aguanta"])


# REVIENTA AL MORIR (06/10, el miasma y el pestilente, ver MutacionData): al caer deja en su sitio la NUBE de su
# revienta_al_morir (un circulo con sus turnos y su veneno). Solo en el mapa (en la fila no hay suelo) y quien ejecuta.
# (09/10, playtest 08/10: "la nube no envenena") Su radio se cuenta desde el BORDE de su cuerpo (la mitad de su caja
# marcada, mutacion incluida), no desde el centro: con 45 desde el centro no llegaba ni a quien le mata cuerpo a cuerpo.
# Y al aparecer ya respira el que este dentro (antes solo al empezar tu turno o al andar por ella). Va ANTES de la cola
# de _morir_enemigo: con su hueco ya ocupado su codigo era -1 y sus pies los de otro.
func _revienta(e: Combatant) -> void:
	if e == null or e.revienta_al_morir == null or e._reventado or _pantalla._espejo:
		return
	e._reventado = true
	var ab: AbilityData = e.revienta_al_morir
	var caja: Rect2 = _pantalla.turno_mapa.bulto_de(e)
	var radio: float = ab.forma_radio + maxf(caja.size.x, caja.size.y) * 0.5
	_pantalla.turno_mapa.charcos.poner_charco(e, ab, CombatFormas.circulo(_pantalla.turno_mapa.pies_de(e), radio), _pantalla.turno_mapa.CLASE_MUERTE)
	_pantalla._log_extra("💨 %s revienta y deja %s." % [_pantalla._etq(e), ab.charco_texto])
	_pantalla.turno_mapa.charcos.charcos_al_nacer()


# EL SET CONTAGIO (10/11, la runa del micónido; numeros aprobados el 09/11): el enemigo 'e' que 'quien' derrota con Veneno
# revienta en una nube de esporas. A cada enemigo vivo a menos de runa_contagio_radio del borde de su cuerpo (en la fila,
# los de al lado), Veneno con runa_contagio_prob y la tirada de siempre contra su resistencia (un Veneno nuevo: no pasan
# sus cargas). Sin daño. En cadena: el que caiga despues envenenado a manos del portador revienta igual. Una vez por
# muerto. Solo quien ejecuta la pelea; los efectos viajan como cualquier golpe.
func _contagio(e: Combatant, quien: Combatant) -> void:
	if e == null or quien == null or quien.runa_contagio_prob <= 0.0 or _pantalla._espejo or e.has_meta(&"contagio_hecho") 			or not e.has_status(StatusEffects.Id.VENENO):
		return
	e.set_meta(&"contagio_hecho", true)
	var cerca: Array = []
	var i: int = _pantalla._enemies.find(e)
	for o in _pantalla._enemies:
		if o == e or not o.is_alive():
			continue
		if _pantalla.turno_mapa.hueco_entre(e, o) <= quien.runa_contagio_radio:
			cerca.append(o)
	var ab := AbilityData.new()
	var sa := StatusApplication.new()
	sa.estado = StatusEffects.Id.VENENO
	sa.prob = quien.runa_contagio_prob
	ab.efectos = [sa]
	if _pantalla._fx != null:
		_pantalla.efectos._fx_tanda(_pantalla._fx.ultima_tanda() + 1)
	# LA NUBE se ve aunque no pille a nadie: la tos de esporas en el que revienta y en cada uno de los de alrededor
	_pantalla.efectos._fx_golpe(quien, e, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.SIMA_TOS, 1.0, true)
	var nombres: Array = []
	for v in cerca:
		var puestos: Array = _pantalla.habilidades._tirar_efectos_habilidad(ab, v, false, "objetivo")
		_pantalla.efectos._fx_golpe(quien, v, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.SIMA_TOS, 1.0, true)
		if not puestos.is_empty():
			nombres.append(_pantalla._etq(v))
	_pantalla._log_extra("Contagio: %s revienta en esporas%s" % [_pantalla._etq(e),
		(" y envenena a %s." % ", ".join(nombres)) if not nombres.is_empty() else "."])


# LA GARRAPATA HINCHADA REVIENTA AL MORIR (02/11, ver EnemyData.hincha_tope): a los tuyos a revienta_radio px de sus pies
# (en la fila, al que tenga delante), revienta_mult de su ataque por cada hinchazon y su Veneno (con su tirada). Sin
# hinchar, muere sin mas. Solo quien ejecuta la pelea.
func _reventon_garrapata(e: Combatant) -> void:
	if e == null or e.hinchazon <= 0 or _pantalla._espejo:
		return
	var n: int = e.hinchazon
	e.hinchazon = 0
	var a_quien: Array = []
	for al in _pantalla._aliados:
		if not al.is_alive():
			continue
		if _pantalla.turno_mapa.pies_de(al).distance_to(_pantalla.turno_mapa.pies_de(e)) \
				<= e.revienta_radio + _pantalla.turno_mapa.radio_pisa(al):
			a_quien.append(al)
	var dano: float = e.atk() * e.revienta_mult * float(n)
	var ab := AbilityData.new()
	var sa := StatusApplication.new()
	sa.estado = StatusEffects.Id.VENENO
	sa.prob = e.revienta_veneno
	ab.efectos = [sa]
	if _pantalla._fx != null:
		_pantalla.efectos._fx_tanda(_pantalla._fx.ultima_tanda() + 1)
	# EL REVENTON se ve aunque no pille a nadie (AmbarAire.REVIENTA, en ella)
	_pantalla.efectos._fx_golpe(e, e, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.AMBAR_REVIENTA, 1.0, true)
	var nombres: Array = []
	for v in a_quien:
		v.take_damage(dano)
		var puestos: Array = _pantalla.enemigos.defensa_jugador._enemy_tirar_efectos(e, ab, v, 1.0, "objetivo")
		nombres.append(v.nombre + ((" (%s)" % ", ".join(puestos)) if not puestos.is_empty() else ""))
		_pantalla.efectos._fx_golpe(e, v, dano, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.SLIME_GOLPE, 1.0, false)
		if not v.is_alive():
			_pantalla.altas._caer_aliado(v)
	_pantalla._update_hp()
	_pantalla._log_extra("💥 %s revienta de lo llena que iba%s" % [_pantalla._etq(e),
		(": %s de daño a %s." % [Mod._n(dano), ", ".join(nombres)]) if not nombres.is_empty() else "."])


# DIVIDIRSE AL MORIR (06/10, el slime brotado y el brotado punzante, ver MutacionData): se encoge (su muerte) y le salen
# DOS de su enemigo normal a su lado, como las crias del Rey; su cadaver se queda. Si la pelea ya esta llena, los que
# quepan. Solo quien ejecuta la pelea.
const CRIAS_AL_DIVIDIRSE := 2

func _dividirse(e: Combatant) -> void:
	if e == null or not e.se_divide or e._dividido or _pantalla._espejo or e.sprite_res == "" \
			or not ResourceLoader.exists(e.sprite_res):
		return
	e._dividido = true
	var normal: EnemyData = load(e.sprite_res) as EnemyData
	if normal == null:
		return
	var salen: int = 0
	# (09/10, el 14 del playtest 08/10) De donde salen y hacia donde, ANTES de meterlas: la primera puede estrenar el
	# hueco del propio brotado y desde ahi ya no se le encuentra el cuerpo. Salen a LADOS OPUESTOS, de lado respecto a
	# los tuyos, lanzadas en arco a 50-80 px del borde de su cuerpo (CombatTactico._TCrias.lanzar_cria).
	var origen := Vector2.ZERO
	var caja := Rect2()
	var hacia := Vector2.DOWN
	origen = _pantalla.turno_mapa.pies_de(e)
	caja = _pantalla.turno_mapa.bulto_de(e)
	var suma := Vector2.ZERO
	var n_al: int = 0
	for al in _pantalla._aliados:
		if al.is_alive() and _pantalla.turno_mapa.cuerpo_de(al) != null:
			suma += _pantalla.turno_mapa.pies_de(al)
			n_al += 1
	if n_al > 0 and (suma / float(n_al)).distance_to(origen) > 1.0:
		hacia = (suma / float(n_al) - origen).normalized()
	for k in CRIAS_AL_DIVIDIRSE:
		var cria: Combatant = _pantalla.altas._invocar_slime(normal)
		if cria == null:
			break   # no cabe ninguno mas
		salen += 1
		var lado: float = 1.0 if k % 2 == 0 else -1.0
		var hasta: Vector2 = _pantalla.turno_mapa.crias.sitio_cria_lanzada(caja, normal, hacia.rotated(lado * PI * 0.5))
		_pantalla.turno_mapa.crias.lanzar_cria(cria, normal, origen, hasta, false, e.color_visual)
	if salen > 0:
		_pantalla._update_hp()
		_pantalla._log_extra("🫧 %s se encoge... ¡y de él salen %d %s!" % [_pantalla._etq(e), salen, normal.enemy_name.to_lower()
			+ ("s" if salen > 1 else "")])


# FLORECER (09/11, la infeccion del Aventurero florecido, memoria miconido-mutante): el enemigo que cae INFECTADO se
# levanta en su sitio con hongos: el MISMO (su ficha y su mutacion, el mismo sprite), con FLORECIDO_VIDA de su vida
# maxima, sin botin (entra como invocado) y con el estado FLORECIDO para siempre (si vuelve a caer, se queda en el suelo).
# Como mucho FLORECIDOS_TOPE de pie a la vez. Solo quien lleva la pelea; el cuerpo y el estado viajan como los de una cria.
const FLORECIDOS_TOPE := 2
const FLORECIDO_VIDA := 0.5

func _florecer(e: Combatant) -> void:
	if e == null or _pantalla._espejo or not e.has_status(StatusEffects.Id.INFECTADO) or e.has_status(StatusEffects.Id.FLORECIDO) 			or e.sprite_res == "" or not ResourceLoader.exists(e.sprite_res):
		return
	if _pantalla._enemies.filter(func(o: Combatant) -> bool: return o.is_alive() and o.has_status(StatusEffects.Id.FLORECIDO)).size() 			>= FLORECIDOS_TOPE:
		return
	var data: EnemyData = load(e.sprite_res) as EnemyData
	if data == null:
		return
	var mut: StringName = e.mutacion if e.mutante else &""
	var c: Combatant = data.crear_combatant(0.5, e.mutante, e.es_jefe, mut, _pantalla.altas._piso())
	c.max_hp = e.max_hp
	c.current_hp = e.max_hp * FLORECIDO_VIDA
	c.apply_status(StatusEffects.Id.FLORECIDO)
	var pies := Vector2.ZERO
	if _pantalla.turno_mapa.cuerpo_de(e) != null:
		pies = _pantalla.turno_mapa.pies_de(e)
	if _pantalla.altas._meter_enemigo(c, true) < 0:
		return   # no cabe ninguno mas
	# Se levanta donde cayo (un saltito en el sitio: el hongo lo pone de pie de un tiron).
	_pantalla.turno_mapa.crias.lanzar_cria(c, data, pies, pies, false, Color(0, 0, 0, 0), false, mut)
	_pantalla._update_hp()
	print("[florecer] %s se levanta florecido (%.0f/%.0f)" % [e.nombre, c.current_hp, c.max_hp])
	_pantalla._log_extra("🌿 De %s brotan setas por la espalda... y se vuelve a poner en pie." % _pantalla._etq(e))


# TU PERSONAJE FLORECIDO (09/11, parte D, fase 1, memoria miconido-mutante): el tuyo que cae INFECTADO se levanta en el
# bando del hongo. Es OTRO luchador hecho con su ficha (Game.ficha.crear_player_combatant: sus stats y su arma), con la vida
# x FLORECIDO_PJ_VIDA entera, el estado FLORECIDO, sin botin (entra como invocado) y, en esta fase, solo su BASICO (el
# de su arma). Su cuerpo es el MUÑECO del caido, prestado (CombatTactico._TCaidos.prestar_cuerpo). El personaje sigue caido
# como siempre: al acabar la pelea se levanta con 1, igual que cualquier KO.
const FLORECIDO_PJ_VIDA := 2.0

# LO QUE EL CAMINO DE LOS ENEMIGOS AUN NO SABE HACER (fase 2): los campos de AbilityData que solo resuelve el del jugador
# (combat_habilidades). Una habilidad de su arma que use alguno (con un valor que no sea el de por defecto) no se le da
# todavia; cada tanda que se enseña al camino enemigo, sale de esta lista. Tanda 1: solo los golpes que no usan ninguno.
# TANDA 2 (ya resueltos): en el mapa la HUELLA decide a quien le cae, asi que area_modo, area_falloff y redirige_al_morir
# no cuentan (en la fila, las reglas de area de los enemigos); crit_extra, penetracion_extra, escudo_desde_golpe (el golpe
# de escudo con la DEFENSA) y dual_a_la_vez van golpe a golpe en CombatEnemigos._enemy_resolver_golpes_ (con sus manos);
# municion_por_uso, sin gastar de tu bolsa (pega con su arma); salto_espalda y avance, con el salto y el recorrido de los
# enemigos (CombatTactico._TAtaqueEnemigo.mover_enemigo).
# TANDA 3a (ya resueltos): los APOYOS (forma_a_aliados) van a SU bando, los bichos (CombatEnemigos._apoyo_florecido, con
# CombatTactico._TFormasGolpe.apoyo_de_enemigo: a quien mas lo necesita o donde pille a mas), con limpia_debuffs; la imbuicion de su
# arma (imbue_*) y reduce_cooldowns, a si mismo (_propio_florecido); el paso, en mover_enemigo.
# TANDA 3b (ya resueltos): las DEFENSAS. Tus golpes ya miran si un enemigo defiende o esta en guardia (y le pueden
# contestar), y a quien cubre (CombatPantalla.enemigo_defiende / cobertura_enemiga / respuesta_enemiga); el florecido se
# pone en guardia (bloqueo_turnos), en postura (postura_contraataque y los suyos), cubre a un bicho (protege_turnos), pone
# en defensa a los suyos (defensa_a_aliados), los junta (junta_aliados), escolta a uno (sigue_al_aliado, con sus entradas
# por detras: CombatEnemigos._seguimientos_hongo) y la Guardia rota va con su escudazo (forma_escudo_largo).
# Quedan: la Provocacion (tanda 4); cargar_municion y untar tiran de tu bolsa; el Foco arcano (foco_cargas, energia_a_mana,
# mana_gain) es de magia (fase 3).
# (10/11, tanda 4) "provoca_turnos" ya no: su Provocacion fija a los tuyos (CombatEnemigos._propio_florecido).
const CAMPOS_SOLO_JUGADOR := ["cargar_municion", "untar", "mana_gain", "energia_a_mana", "foco_cargas"]
static var _ab_por_defecto: AbilityData = null

# Las habilidades de su arma que puede usar el florecido (las de su loadout, sin huecos).
static func habilidades_florecido(c: Combatant) -> Array:
	if _ab_por_defecto == null:
		_ab_por_defecto = AbilityData.new()
	var sal: Array = []
	for ab in c.abilities_combate:
		if ab == null or not (ab is AbilityData) or sal.has(ab):
			continue
		var ajena := false
		for campo in CAMPOS_SOLO_JUGADOR:
			if campo in ab and ab.get(campo) != _ab_por_defecto.get(campo):
				ajena = true
				break
		if not ajena:
			sal.append(ab)
	return sal

# (10/11, FASE 3) SUS MAGIAS: cada hechizo que llevaba equipado, hecho una accion suya (el jefe: "con carga visible" y
# "si es una de 3 frases pues 3 turnos, como nosotros"). Recita tantos turnos como frases (carga_turnos, se ve el chip y su
# huella en rojo; si le aturdes, se le corta) y lo suelta. Gasta SU MANA (coste_mana del hechizo) al empezar a recitar.
# Pega con la formula de los hechizos (StatsMath.resolve_spell: su Magia, su baston), sin esquiva, como los tuyos. Los de
# daño y los que debilitan, a los tuyos; las curas y los apoyos, a los bichos (su apoyo de siempre, _apoyo_florecido); las
# imbuciones (Filos, Mantos), a si mismo. Lo que el camino del enemigo no tiene (rebotes, dispersion, tirones) no lo
# hace: el daño, su huella y sus estados si.
static var _hab_de_hechizo: Dictionary = {}

static func habilidad_de_hechizo(sp: SpellData) -> AbilityData:
	if sp == null:
		return null
	if _hab_de_hechizo.has(sp):
		return _hab_de_hechizo[sp]
	var ab: AbilityData = CombatTactico._THechizosMapa.crear_huella_hechizo(sp)
	ab.es_magico = true
	ab.elemento_golpe = int(sp.elemento)
	ab.carga_turnos = maxi(1, sp.longitud())
	ab.coste_energia = 0.0
	ab.cooldown = 0
	ab.fx_estilo = sp.fx_estilo
	ab.efectos = sp.efectos.duplicate()
	if sp.es_imbuicion():
		# a si mismo: sin huella ni a quien apuntar (lo hace CombatEnemigos._propio_florecido)
		ab.forma = -1
		ab.forma_apunte = -1
		ab.forma_a_aliados = false
		ab.dano_mult = 0.0
	elif sp.tipo == SpellData.TipoEfecto.ATAQUE:
		ab.dano_mult = 1.0
		ab.golpes_min = maxi(1, sp.hits)
		ab.golpes_max = ab.golpes_min
	elif sp.tipo == SpellData.TipoEfecto.DEBUFF:
		ab.dano_mult = 0.0
	else:
		# CURACION y BUFF: a los suyos (los bichos)
		ab.dano_mult = 0.0
		ab.forma_a_aliados = true
		if ab.forma < 0:
			ab.forma = CombatFormas.Tipo.CIRCULO
			ab.forma_apunte = CombatFormas.Apunte.ALREDEDOR
			ab.forma_radio = maxf(ab.forma_radio, 80.0)
	ab.set_meta(&"hechizo", sp)
	_hab_de_hechizo[sp] = ab
	return ab


func _florecer_personaje(al: Combatant) -> void:
	if al == null or _pantalla._espejo:
		return
	var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(al)
	if pj == null:
		return
	var c: Combatant = Game.ficha.crear_player_combatant(pj)
	if c == null:
		return
	c.statuses.clear()
	c.max_hp *= FLORECIDO_PJ_VIDA
	c.current_hp = c.max_hp
	# (fase 2, tanda 1) LAS HABILIDADES DE SU ARMA, con SU ENERGIA de jugador: la que tenia al caer (si no tenia
	# barra, la de su aguante). En su turno usa una si le llega y si no pega el basico, que se la repone.
	c.habilidades = habilidades_florecido(c)
	# (fase 3) Y SUS MAGIAS, con el mana que tenia al caer.
	for sp in c.spells:
		var hab: AbilityData = habilidad_de_hechizo(sp as SpellData)
		if hab != null and not c.habilidades.has(hab):
			c.habilidades.append(hab)
	c.current_mp = clampf(al.current_mp, 0.0, c.max_mp)
	c.prob_habilidad = 0.0
	c.energia_de_jugador = true
	if al.max_energy > 0.0:
		c.max_energy = al.max_energy
		c.current_energy = clampf(al.current_energy, 0.0, al.max_energy)
	else:
		var ag: Vector2 = Game.en_pelea.aguante_para_combate(pj)
		c.max_energy = maxf(1.0, ag.y)
		c.current_energy = c.max_energy
	var w: WeaponData = pj.equipped_main as WeaponData
	c.fx_basico = int(CombatFX.FX_ARMA.get(int(w.tipo) if w != null else 0, CombatFX.Estilo.MELEE))
	if w != null:
		c.alcance = w.alcance_real()
	c.apply_status(StatusEffects.Id.FLORECIDO)
	# El prestamo ANTES de meterlo: el roster que viaja a los espejos lleva ya su direccion (la del muñeco del caido).
	_pantalla.turno_mapa.caidos.prestar_cuerpo(c, al)
	if _pantalla.altas._meter_enemigo(c, true) < 0:
		_pantalla.turno_mapa.caidos.devolver_cuerpo(c)
		return   # no cabe
	_pantalla._update_hp()
	print("[florecer] %s se levanta florecido contra los suyos (%.0f de vida, %.0f/%.0f de energia, habilidades: %s)" % [
		al.nombre, c.max_hp, c.current_energy, c.max_energy, ", ".join(c.habilidades.map(func(a): return a.nombre))])
	_pantalla._log_extra("🌿 A %s le brotan setas por la espalda... y se levanta contra los suyos." % al.nombre)


# FILO DE REFLEJO (la segadora, 30/09, EnemyData.reflejo_prob): al que le pega CUERPO A CUERPO se lo devuelve con un
# tajo de los suyos, a veces. Va en SU propia tanda, detras del golpe que lo provoca. Si le tumba, lo remata el cierre
# de la accion (_tras_accion_jugador_varios).
func _reflejo(obj: Combatant, quien: Combatant) -> void:
	if obj == null or quien == null or obj.reflejo_prob <= 0.0 or not _pantalla._enemies.has(obj) or not obj.is_alive() \
			or not quien.is_alive() or not obj.puede_atacar():
		return
	if _pantalla.turno_mapa.hueco_entre(quien, obj) > Mod._TPasivasMult.HUECO_CUERPO_A_CUERPO:
		return
	if randf() >= obj.reflejo_prob:
		return
	var estilo: int = _pantalla.efectos._estilo_de_habilidad(null, obj)
	var r := StatsMath.resolve_attack(obj, quien, false)
	_pantalla.pasivas_mult._aplicar_pasivas(r, obj, quien)
	# EL DESTELLO en su guadaña al pararlo (30/09, PasivaAire), en la tanda del golpe que lo provoca.
	_pantalla.efectos._fx_golpe(obj, quien, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.PASIVA_DESTELLO, 1.0, true)
	if _pantalla._fx != null:
		_pantalla.efectos._fx_tanda(_pantalla._fx.ultima_tanda() + 1)
	if r.evaded:
		_pantalla.efectos._fx_golpe(obj, quien, 0.0, false, true, obj.elemento_ataque, estilo)
		_pantalla._log_extra("%s devuelve el golpe, pero %s lo esquiva. 💨" % [_pantalla._etq(obj), quien.nombre])
		return
	var dmg: float = float(r.damage) * obj.dummy_dmg_out_mult
	quien.take_damage(dmg)
	_pantalla.efectos._fx_golpe(obj, quien, dmg, r.crit, false, obj.elemento_ataque, estilo)
	_pantalla._update_hp()
	_pantalla._log_extra("%s le devuelve el golpe a %s y le inflige %s de daño%s" % [_pantalla._etq(obj), quien.nombre, Mod._n(dmg), " 💥" if r.crit else ""])


# REY DE LA CAMADA (el rey rata, 30/09, EnemyData.camada_salto): cuando EL le pega a 'victima', las ratas de su familia
# que esten cerca de ella (en el mapa, a camada_radio; en la fila, todas) saltan a morderla detras de el -- el
# Oportunista de la daga, en rata --, cada una a camada_salto de su golpe y hasta CAMADA_MAX: que tres ratas no te
# revienten. Una vez por accion suya. Devuelve lo que pasa, para el log.
const CAMADA_MAX := 3
var _camada_hecha: bool = false

func _camada_salta(rey: Combatant, victima: Combatant) -> String:
	if _camada_hecha or rey == null or victima == null or rey.camada_salto <= 0.0 or not victima.is_alive():
		return ""
	_camada_hecha = true
	var ratas: Array = []
	for e in _pantalla._enemies:
		if e == rey or not e.is_alive() or e.familia != rey.familia or e.camada_mult != 1.0 or not e.puede_atacar():
			continue
		if _pantalla.turno_mapa.pies_de(e).distance_to(_pantalla.turno_mapa.pies_de(victima)) > rey.camada_radio:
			continue
		ratas.append(e)
	var pv: Vector2 = _pantalla.turno_mapa.pies_de(victima)
	ratas.sort_custom(func(a, b): return _pantalla.turno_mapa.pies_de(a).distance_squared_to(pv) \
		< _pantalla.turno_mapa.pies_de(b).distance_squared_to(pv))
	var partes: Array = []
	# LA LLAMADA (30/09, PasivaAire): el rey chilla a los suyos antes de que salten.
	if not ratas.is_empty() and _pantalla._fx != null:
		_pantalla.efectos._fx_tanda(_pantalla._fx.ultima_tanda() + 1)
		_pantalla.efectos._fx_golpe(rey, victima, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.PASIVA_LLAMADA, 1.0, true)
	for rata in ratas.slice(0, CAMADA_MAX):
		if not victima.is_alive():
			break
		_pantalla.turno_mapa.deslices.pedir_salto(rata, victima, rey)
		var estilo: int = _pantalla.efectos._estilo_de_habilidad(null, rata)
		var r := StatsMath.resolve_attack(rata, victima, false)
		_pantalla.pasivas_mult._aplicar_pasivas(r, rata, victima)
		if _pantalla._fx != null:
			_pantalla.efectos._fx_tanda(_pantalla._fx.ultima_tanda() + 1)
		if r.evaded:
			_pantalla.efectos._fx_golpe(rata, victima, 0.0, false, true, rata.elemento_ataque, estilo)
			partes.append("%s falla" % rata.nombre)
			continue
		var dmg: float = float(r.damage) * rey.camada_salto * rata.dummy_dmg_out_mult
		victima.take_damage(dmg)
		_pantalla.efectos._fx_golpe(rata, victima, dmg, r.crit, false, rata.elemento_ataque, estilo)
		partes.append("%s %s" % [rata.nombre, Mod._n(dmg)])
	_pantalla._update_hp()
	if partes.is_empty():
		return ""
	return "🐀 La camada salta detrás de su rey: %s." % ", ".join(partes)
