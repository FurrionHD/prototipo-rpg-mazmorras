# ============================================================
# APOYO Y ENTRADA: bolas a los de dentro, formas, fallos, retomar canto, apoyos, casteo entrante, curar e imbuir
# (tema de combat_magia.gd: combat.magia.apoyo_magia; llega a el por _mag)
# ============================================================
extends RefCounted
const _TOnda = preload("res://scripts/fx/lanza_onda.gd")
const _TFormulaCura := preload("res://scripts/items/magia/formula_cura.gd")   # (06/12) el % de la Magia en las curas

const Mejoras = preload("res://scripts/core/mejoras.gd")
const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _mag:
	get: return _pantalla.magia


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


func _bolas_a_los_de_dentro(spell: SpellData, punto: Vector2) -> Array:
	_mag._bolas_elegidas = []
	var dentro: Array = _pantalla.turno_mapa.hechizos_mapa.dentro_del_hechizo(spell, _mag._lanza(), punto)
	if dentro.is_empty():
		return []
	for i in _mag.nodos_magia.poco.bolas_ahora(spell):   # (10/12) sin las rezagadas
		var caja: Rect2 = _pantalla.turno_mapa.bulto_de(dentro.pick_random())
		var cerca: Vector2 = caja.size * 0.25
		_mag._bolas_elegidas.append(caja.get_center() + Vector2(randf_range(-cerca.x, cerca.x), randf_range(-cerca.y, cerca.y)))
	return _mag._bolas_elegidas


func _forma_efecto(spell: SpellData, punto: Vector2, reparto: Array) -> CombatFormas.Forma:
	var tm = _pantalla.turno_mapa
	var f = tm.hechizos_mapa.forma_hechizo(spell, _mag._lanza(), punto)
	var tipo: int = spell.suelo_mapa
	if _mag.nodos_magia.tormenta.es_descarga():
		f.apertura = 1.0   # (13/12) Supercelula: la nube ya esta en el cielo, no sube de la mano (viaja con el suelo)
	if tipo == SueloRoto.Tipo.MAGIA_ECLIPSE:
		_mag.nodos_magia.fauces.forma_efecto(spell, f, reparto)   # (13/12) engendros, grietas que se quedan
	# EL RAYO DEL CIELO cae sobre los pies del primero (o en el sitio, si no hay nadie).
	if tipo == SueloRoto.Tipo.MAGIA_RAYO:
		# (11/12) la Lanza del cielo del Venablo lleva su radio de marca: magia_aire pinta la lanza con ondas, no el rayo.
		var r: float = _TOnda.RADIO_CIELO if spell.lanza_cielo else 8.0
		if reparto.is_empty():
			return CombatFormas.circulo(f.centro, r)
		var cj: Rect2 = tm.bulto_de(reparto[0]["c"])
		return CombatFormas.circulo(Vector2(cj.get_center().x, cj.end.y), r)
	if not (tipo in [SueloRoto.Tipo.MAGIA_ORBE, SueloRoto.Tipo.MAGIA_BOLA, SueloRoto.Tipo.MAGIA_HELICE,
			SueloRoto.Tipo.MAGIA_JABALINA]):
		return f
	var o: Vector2 = tm.pies_de(_mag._lanza())
	var dir: Vector2 = f.dir if f.tipo == CombatFormas.Tipo.LINEA else (f.centro - o)
	var largo: float = f.largo if f.tipo == CombatFormas.Tipo.LINEA else o.distance_to(f.centro)
	if not reparto.is_empty():
		var caja: Rect2 = tm.bulto_de(reparto[0]["c"])
		if f.tipo != CombatFormas.Tipo.LINEA:
			dir = caja.get_center() + Vector2(0.0, caja.size.y * 0.5) - o
		var cerca := Vector2(clampf(o.x, caja.position.x, caja.end.x), clampf(o.y, caja.position.y, caja.end.y))
		largo = (cerca - o).dot(dir.normalized()) if dir.length_squared() > 0.0001 else 0.0
		largo = maxf(largo, 4.0)
	var fl := CombatFormas.linea(o, dir, largo, 8.0)
	# (10/12, aprobado por el jefe: "los proyectiles estaban muy bien") LOS ORBES DEL PULSO ARCANO, en su 'apertura' (viaja al
	# espejo con el suelo): cuantos (Helice cerrada 1, Tercer orbe 3) y, en negativo, si van abiertos (andanada_ola._helice).
	if tipo == SueloRoto.Tipo.MAGIA_HELICE and (spell.orbes > 0 or spell.helice_carril > 0.0):
		var n: int = spell.orbes if spell.orbes > 0 else 2
		fl.apertura = -float(n) if spell.helice_carril > 0.0 else float(n)
	return fl


# El mismo proyectil cuando no hay nadie donde cae: se apaga en vez de reventar.
static func _tipo_fallo(tipo: int) -> int:
	match tipo:
		SueloRoto.Tipo.MAGIA_ORBE: return SueloRoto.Tipo.MAGIA_ORBE_FALLA
		SueloRoto.Tipo.MAGIA_BOLA: return SueloRoto.Tipo.MAGIA_BOLA_FALLA
		SueloRoto.Tipo.MAGIA_HELICE: return SueloRoto.Tipo.MAGIA_HELICE_FALLA
		SueloRoto.Tipo.MAGIA_JABALINA: return SueloRoto.Tipo.MAGIA_JABALINA_FALLA
	return tipo


# EL CANTO QUE TE INTERRUMPIERON. Estabas recitando en el mapa y esta misma pelea te ha caido
# encima: el conjuro NO se pierde, se sigue aqui por la frase que llevabas.
#
# No hace falta ni una linea de turnos nueva: los conjuros a medias ya viven en _casteos (es de
# donde tira el espejo para restaurar el canto de otro, ver aplicar_roster), y en cuanto esta ahi
# puesto, _player_turn le saca a ese aliado el examen de SU frase en vez de las acciones normales.
#
# El maná sigue sin cobrarse hasta soltarlo, asi que la cuenta cuadra sola: te interrumpen, no pagas.
func retomar_canto(spell: SpellData, idx_frase: int, idx_lanzador: int) -> void:
	if spell == null or _pantalla._espejo:
		return
	if idx_lanzador < 0 or idx_lanzador >= _pantalla._aliados.size():
		return
	var quien: Combatant = _pantalla._aliados[idx_lanzador]
	var frase: int = clampi(idx_frase, 0, maxi(0, spell.longitud() - 1))
	_pantalla._casteos[quien] = {"spell": spell, "idx": frase}
	_pantalla._set_log("🔮 %s sigue recitando %s (frase %d/%d)." % [
		quien.nombre, spell.nombre, frase + 1, spell.longitud()])
	_pantalla._update_hp()   # repinta el chip del conjuro en su bloque


# A QUIEN iba la magia de apoyo con la que entra alguien (ver Game.conjuros.apuntar_hechizo_de_entrada): el
# personaje 'nombre' del jugador 'peer'. Se busca por DUEÑO + nombre de la ficha, que es lo unico que
# significa lo mismo en las dos maquinas. null = a si mismo, o a todos si es de grupo (ahi da igual).
func _aliado_de_apoyo(apoyo) -> Combatant:
	if not (apoyo is Dictionary) or (apoyo as Dictionary).is_empty() or bool(apoyo.get("grupo", false)):
		return null
	var peer: int = int(apoyo.get("peer", 0))
	# En _dueno_aliado los mios no estan (dueño 0): si el destino soy yo, busco entre los de dueño 0.
	var dueno: int = 0 if peer == Net.multiplayer.get_unique_id() else peer
	var nombre: String = String(apoyo.get("nombre", ""))
	for c in _pantalla._aliados:
		if int(_pantalla.salidas._dueno_aliado.get(c, 0)) != dueno:
			continue
		var pj: PersonajeData = Game.estados_mapa.pj_de_combatant(c)
		if pj != null and pj.nombre == nombre:
			return c
	return null


# EL CONJURO QUE TRAE EL QUE SE UNE A MI PELEA. Hermana de retomar_canto, pero para un aliado que
# entra a mitad desde OTRA maquina: su nota de casteo no puede soltarse en su pantalla (alli solo hay
# un espejo), asi que viaja con la ficha y se siembra aqui, sobre su doble.
#
# A partir de ahi no hace falta nada mas: el flujo de turnos de siempre ve _casteos puesto y le saca
# el examen de su frase o el disparo, y como su dueño es remoto se lo pide a EL (ver _mostrar_test /
# _mostrar_disparo). Sin esto, el que se metia a ayudar con un conjuro cantado lo perdia.
#
# 'frase' == longitud() significa YA TERMINADO (es lo que mira _begin_player_turn para ir al
# disparo). Por eso el clamp llega hasta longitud() INCLUSIVE, al reves que en retomar_canto.
func aplicar_casteo_entrante(idx_aliado: int, d: Dictionary) -> void:
	if _pantalla._espejo or idx_aliado < 0 or idx_aliado >= _pantalla._aliados.size():
		return
	var sp: SpellData = Mejoras.cargar(String(d.get("ruta", ""))) as SpellData
	if sp == null:
		return
	var quien: Combatant = _pantalla._aliados[idx_aliado]
	var frase: int = clampi(int(d.get("frase", 0)), 0, sp.longitud())
	# 'pagado' = el maná se gasto YA, fuera, al recitarlo en el mapa (casteo_mapa lo cobra antes del
	# impacto). Sin esta marca, _disparar_hechizo se lo volveria a cobrar aqui.
	_pantalla._casteos[quien] = {"spell": sp, "idx": frase, "aliado": _aliado_de_apoyo(d.get("apoyo", {})),
		"pagado": bool(d.get("pagado", false))}
	# CARGADO EN EL MAPA: con su sitio elegido sale solo en su turno (_mostrar_disparo).
	var pt: Array = d.get("punto", [])
	if pt.size() >= 2:
		_pantalla._casteos[quien]["punto"] = Vector2(float(pt[0]), float(pt[1]))
		_pantalla._casteos[quien]["desde_mapa"] = true
	if frase >= sp.longitud():
		_pantalla._set_log("✨ %s entra con %s ya recitado." % [quien.nombre, sp.nombre])
	else:
		_pantalla._set_log("🔮 %s entra recitando %s (frase %d/%d)." % [
			quien.nombre, sp.nombre, frase + 1, sp.longitud()])
	_pantalla._update_hp()   # pinta ya el chip 🔮 de su bloque


# EL CONJURO CON EL QUE ABRES LA PELEA. Lo has recitado en el mapa (casteo_mapa.gd), ha impactado, y
# la pelea se ha abierto por el camino de siempre: aqui se cobra el hechizo, contra el bicho al que
# le diste y ANTES del primer turno. No gasta turno ni energia — el turno no ha empezado.
#
# 'idx_enemigo' es el indice del bicho DENTRO de la pelea (el nodo del mapa no significa nada aqui) y
# 'idx_lanzador' el del que lo canto dentro del grupo. Lo llama Game.conjuros._soltar_hechizo_de_entrada por
# los DOS caminos de entrada: el que abre la pelea y el que se une a una ya abierta.
func hechizo_de_entrada(spell: SpellData, idx_enemigo: int, idx_lanzador: int) -> void:
	if spell == null or _pantalla._espejo:
		return
	if idx_enemigo < 0 or idx_enemigo >= _pantalla._enemies.size():
		return
	if idx_lanzador < 0 or idx_lanzador >= _pantalla._aliados.size():
		return
	var obj: Combatant = _pantalla._enemies[idx_enemigo]
	if not obj.is_alive():
		return
	_pantalla._target_idx = idx_enemigo   # al que le diste es el objetivo principal, tambien para el turno 1
	# _resolver_hechizo va por _player para TODO (daño, log, excelia, contadores). Fuera de un turno,
	# _player es quien la pantalla tenga puesto, que no tiene por que ser el que canto: se le presta
	# el sitio al lanzador y se devuelve. Es eso o pasarle el lanzador a media docena de funciones.
	var previo: Combatant = _pantalla._player
	_pantalla._player = _pantalla._aliados[idx_lanzador]
	_pantalla._set_log("✨ %s abre la pelea con %s." % [_pantalla._player.nombre, spell.nombre])
	var tocados: Array = _mag._resolver_hechizo(spell, obj)
	Game.desgaste.desgastar_por_magia(Game.estados_mapa.pj_de_combatant(_pantalla._player))   # DURABILIDAD: la varita / el baston
	_pantalla._player = previo
	_pantalla._update_hp()
	# Si el conjuro se los ha llevado a todos, esto cierra la pelea con victoria (y su loot y su
	# excelia): matar de entrada es un desenlace legitimo, no un caso raro que haya que evitar.
	_pantalla.final_pelea._tras_accion_jugador_varios(tocados if not tocados.is_empty() else [obj])


# CURAR CON UN HECHIZO. A quien elegiste (_cast_aliado) o a TODO el grupo si su alcance es TODOS.
#
# LA CURA SALE POR Combatant.heal Y POR NINGUN OTRO SITIO. Ahi vive status_heal_recv_mult —lo que
# hace que una Herida profunda te cure menos— asi que escribir 'current_hp += x' aqui se saltaria
# ese estado en silencio y solo para la magia.
#
# ES INSTANTANEA. Se parece a la pocion en la FORMULA (un % de la vida maxima mas una parte fija)
# pero NO en como llega: la pocion gotea por turnos con el estado Regeneracion, y esto entra entero
# en el momento en que se lanza. Es lo que justifica que cueste maná y un turno de recitado.
#
# Las dos partes son a proposito: el % hace que la magia siga valiendo cuando las vidas son enormes,
# y la parte magica (dano_base por el poder del que lanza, o sea su Magia y el magic_amp del baston)
# hace que un mago con buen baston cure mas que uno pelado. Solo con el %, subir la Magia no haria
# nada; solo con la parte magica, la cura se quedaria en un rasguño a los pocos tiers.
func _curar_con_hechizo(spell: SpellData) -> void:
	var destinos: Array[Combatant] = []
	if spell.alcance == SpellData.Alcance.TODOS and _pantalla.turno_mapa.hechizos_mapa.usa_huella_hechizo(spell):
		# EN EL MAPA, como fuera de combate: a los tuyos que pille su circulo alrededor del que la lanza.
		for al in _pantalla.turno_mapa.hechizos_mapa.aliados_hechizo(spell, _pantalla._player):
			destinos.append(al)
	elif spell.alcance == SpellData.Alcance.TODOS:
		destinos = _pantalla._aliados_vivos()
	elif _pantalla._cast_aliado != null:
		destinos = [_pantalla._cast_aliado] as Array[Combatant]
	else:
		destinos = [_pantalla._player] as Array[Combatant]

	var vivos: Array[Combatant] = []
	for c in destinos:
		if c != null and c.is_alive():
			vivos.append(c)
	# LA DE GRUPO REPARTE (decision del usuario, 21/09/2026): lo que cura se divide entre todos los que
	# alcanza. Solo contigo cura entero; con cuatro, a cada uno le toca un cuarto.
	var entre: int = vivos.size() if spell.alcance == SpellData.Alcance.TODOS else 1
	var parte_magica: float = StatsMath.resolve_heal(_pantalla._player, spell)
	var partes: PackedStringArray = []
	# (05/12) A QUIEN y A CUANTO, con lo que digan los nodos de su arbol (nodos_magia.gd: la venda que salta...).
	for par in _mag.nodos_magia.destinos_cura(spell, vivos):
		var c: Combatant = par[0]
		var antes: float = c.current_hp
		var entera: float = spell.cura_de(c.max_hp, parte_magica, entre, _TFormulaCura.pct_magia(_pantalla._player)) * float(par[1])
		var cura: float = entera * _mag.nodos_magia.cura_mult(spell, c)
		c.heal(cura)
		var real: float = c.current_hp - antes
		_mag.nodos_magia.tras_cura(spell, c, entera, antes / maxf(1.0, c.max_hp))
		# CURAR GENERA AMENAZA con todos los enemigos (la mitad, repartida: ver CombatObjetivos.amenaza_por_cura).
		_pantalla.objetivos.amenaza_por_cura(_pantalla._player, real * spell.cura_amenaza)
		# EL NUMERO QUE VUELA ES LO QUE CURA EL HECHIZO, aunque pase del maximo: se pidio asi, para ver
		# lo que hace el conjuro. Va como daño NEGATIVO (ver CombatFX.encolar), que es lo que le da su
		# «+N» verde, la barra subiendo despacio y el viaje por red al espejo sin tocar el paquete.
		var pedida: float = cura * c.status_heal_recv_mult()
		_mag.nodos_magia.luz.escudo(spell, c, pedida - real)   # (06/12) Escudo de luz: lo que sobra
		# EN EL MAPA, la de grupo con su efecto por el suelo (la onda de la Luz restauradora): a cada uno le cae su
		# columna de luz cuando la onda le llega.
		var estilo_c: int = spell.fx_estilo if spell.fx_estilo >= 0 else CombatFX.Estilo.CURACION_LUZ
		if spell.suelo_mapa >= 0 and spell.alcance == SpellData.Alcance.TODOS:
			estilo_c = CombatFX.Estilo.CURA_GRUPO
		_pantalla.efectos._fx_golpe(_pantalla._player, c, -pedida, false, false, int(spell.elemento),
			estilo_c, 1.5, false)
		partes.append("%s +%.0f%s" % [c.nombre, pedida,
			"" if absf(real - pedida) < 0.5 else " (le suben %.0f)" % real])
	_mag.nodos_magia.tras_cura_grupo(spell)   # (06/12) lo de sus nodos al acabar (Deslumbra...)
	_pantalla._set_log("✨ %s lanza %s.  %s" % [_pantalla._player.nombre, spell.nombre, "  ·  ".join(partes)])
	print("[magia] %s cura con %s: %s" % [_pantalla._player.nombre, spell.nombre, ", ".join(partes)])


# IMBUICION (KAN-58): tiñe tus golpes de arma con el elemento del hechizo.
#   ARMA   -> solo el bonus de daño elemental.
#   CUERPO -> ademas te da la AFINIDAD: resistes/eres debil a lo que diga la tabla, y te
#             vuelves INMUNE a los estados de ese elemento (imbuido en agua no te queman).
func _aplicar_imbuicion(spell: SpellData) -> void:
	var cuerpo: bool = spell.imbue_tipo == 2
	# EL ELEMENTO SE PREGUNTA UNA VEZ y se usa el resto de la funcion: los que van al azar sacan uno
	# distinto en cada llamada, asi que releer spell.elemento mas abajo pondria en el log un elemento
	# y en el cuerpo otro. Todo lo que sigue mira 'elem_id', nunca spell.elemento.
	var elem_id: int = spell.elemento_imbuido()
	# Al DESTINATARIO elegido (ver _elegir_objetivo_aliado), que puede no ser el que lanza.
	var quien: Combatant = _pantalla._cast_aliado
	# (10/12) LOS FILOS: el % con lo que multiplica su arbol (Filo hondo, Sangre que arde) y, con el FILO PARA EL GRUPO, a todos
	# los tuyos cerca de ti (scripts/ui/magia/nodos_filos.gd).
	for q in _mag.nodos_magia.filos.portadores(spell, quien):
		q.aplicar_imbue(elem_id, spell.imbue_pct * spell.filo_mult, spell.imbue_usos, cuerpo,
			spell.imbue_estado, spell.imbue_prob, spell.imbue_intensidad,
			0.0, false, spell.imbue_spd_mult, spell.imbue_prisma)
		_mag.nodos_magia.filos.al_poner(spell, q)
	_mag.nodos_magia.filos.campo.poner(spell, quien)   # (10/12) el campo de la rama B, donde apuntas
	var elem: String = "🌈 todos (uno al azar cada golpe)" if spell.imbue_prisma else Elementos.nombre(elem_id)
	var usos_txt: String = "%d carga%s" % [spell.imbue_usos, "" if spell.imbue_usos == 1 else "s"]
	print("[imbuicion] %s imbuye %s de %s a %s: +%d%% de daño %s durante %s" % [
		_pantalla._player.nombre, ("el CUERPO" if cuerpo else "el ARMA"), elem, quien.nombre,
		roundi(spell.imbue_pct * spell.filo_mult * 100.0), elem, usos_txt])
	var de_quien: String = "tu" if quien == _pantalla._player else ("el %s de" % ("cuerpo" if cuerpo else "arma"))
	var msg: String = ("✨ Imbuyes tu %s de %s: +%d%% de daño de %s (%s)." % [
		("cuerpo" if cuerpo else "arma"), elem, roundi(spell.imbue_pct * spell.filo_mult * 100.0), elem, usos_txt]
		) if quien == _pantalla._player else ("✨ Imbuyes %s %s de %s: +%d%% de daño de %s (%s)." % [
		de_quien, quien.nombre, elem, roundi(spell.imbue_pct * spell.filo_mult * 100.0), elem, usos_txt])
	if cuerpo and spell.imbue_prisma:
		# El PRISMATICO no tiene una afinidad fija: la sortea en cada golpe (enseñar la del primero seria mentir).
		msg += "  🛡 Defiendes como un elemento al azar en cada golpe que te entra."
	elif cuerpo:
		# Lo que ganas y lo que pierdes, DERIVADO del estado REAL del jugador (ya lleva la
		# afinidad puesta con su FRANJA de intensidad). Nada hardcodeado: si tocas la tabla o
		# la intensidad, este texto se actualiza solo y dice el % de verdad.
		var resiste: Array = []
		var debil: Array = []
		for e in Elementos.PERFIL_DEFECTO.get(elem_id, {}):
			var m: float = Elementos.mult_recibido(e, quien)
			# En positivo y sin restas mentales: "20% de resistencia" / "+20% de daño".
			if m < 0.99:
				resiste.append("%s (%d%%)" % [Elementos.nombre(e), roundi((1.0 - m) * 100.0)])
			elif m > 1.01:
				debil.append("%s (+%d%%)" % [Elementos.nombre(e), roundi((m - 1.0) * 100.0)])
		if not resiste.is_empty():
			msg += "  🛡 Resistes: %s." % ", ".join(resiste)
		var inm: Array = []
		for id in Elementos.inmunidades_de(elem_id):
			inm.append(str(StatusEffects.def(id).get("nombre", "?")))
		if not inm.is_empty():
			msg += "  Inmune a: %s." % ", ".join(inm)
		if not debil.is_empty():
			msg += "  ⚠ Débil a: %s." % ", ".join(debil)
		print("[imbuicion] afinidad %s (intensidad %.2f) -> resiste %s | inmune %s | debil a %s" % [
			elem, spell.imbue_intensidad, resiste, inm, debil])
	# La velocidad va DESPUES de la afinidad: es lo ultimo que gana, y asi la linea se lee en el
	# mismo orden en que se aplica.
	if spell.imbue_spd_mult > 1.0:
		msg += "  🌀 Y te mueves un %d%% más rápido." % roundi((spell.imbue_spd_mult - 1.0) * 100.0)
	_pantalla._set_log(msg)
