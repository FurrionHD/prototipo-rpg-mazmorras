# ============================================================
#  combat_efectos.gd  (tema de la pantalla de combate: combat.efectos)
#  LO QUE SE VE AL PEGAR: las barras de vida, energia y mana (con su numero), los efectos de cada golpe
#  (estilo, gesto, sonido y color segun arma, habilidad o hechizo) y los CHIPS de estado de cada tarjeta.
#  _update_hp y _bloque_de, que usa todo el combate, siguen en la pantalla.
# ============================================================
extends RefCounted
const HudEstilo = preload("res://scripts/ui/hud_estilo.gd")

# La pantalla de la que es este tema: todo lo que no es del tema se le pide a ella. Tipada con su
# script para que Godot deduzca los tipos (los := sobre ella); los NOMBRES no los comprueba al compilar:
# de eso se encarga tools/verificar_pantalla.py.
const Pantalla = preload("res://scripts/ui/combat.gd")
var _pantalla: Pantalla = null
const _THerida = preload("res://scripts/core/combatant/herida_vacio.gd")
const _TGestosSdf = preload("res://scripts/fx/gestos_sdf.gd")   # (27/12) los gestos de los personajes nuevos
const _TTramoHerida = preload("res://scripts/ui/tramo_herida.gd")
var verdadero: RefCounted = null   # (13/12) el numero aparte del daño verdadero: scripts/ui/pantalla/dano_verdadero.gd


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla
	verdadero = load("res://scripts/ui/pantalla/dano_verdadero.gd").new(pantalla)


const ALTO_BARRA_MENOR := 13.0   # energia y maná


# Crea las barras de ENERGIA (amarilla) y MANA (azul) de UN aliado, justo debajo de su barra de
# vida, dentro de su bloque, y las guarda en el propio bloque. Cada aliado tiene las suyas: la
# energia y el maná se gastan por persona, asi que no puede haber "la barra del jugador".
func _crear_barras_aliado(bloque: Dictionary, c: Combatant) -> void:
	var vb: VBoxContainer = bloque["vbox"]
	# OJO: self_modulate y no modulate. modulate tiñe TAMBIEN a los hijos, y estas barras
	# llevan dentro el Label con el numero: se pintaria de amarillo/azul y no se leeria.
	if c.max_energy > 0.0:
		var en := ProgressBar.new()
		en.show_percentage = false
		en.max_value = c.max_energy
		en.custom_minimum_size = Vector2(0, ALTO_BARRA_MENOR)
		HudEstilo.vestir_barra(en, HudEstilo.ENERGIA)   # (06/11) energia: verde, como en la fila del grupo
		en.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(en)
		bloque["en"] = en
		bloque["en_lbl"] = _crear_label_barra(en, 11)
	if c.max_mp > 0.0:
		var mp := ProgressBar.new()
		mp.show_percentage = false
		mp.max_value = c.max_mp
		mp.custom_minimum_size = Vector2(0, ALTO_BARRA_MENOR)
		HudEstilo.vestir_barra(mp, HudEstilo.MANA)
		mp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(mp)
		bloque["mp"] = mp
		bloque["mp_lbl"] = _crear_label_barra(mp, 11)


# Label centrado que cubre toda la barra, para pintar el numero DENTRO. Con borde oscuro
# para que se lea sobre cualquier color de relleno (mismo patron que las barras del mapa).
func _crear_label_barra(bar: ProgressBar, tam: int) -> Label:
	var l := Label.new()
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(l)
	return l


# Fija el destino de UNA barra. Envoltorio para no repetir en los cuatro sitios el "y si no hay
# capa de efectos, a pelo": la pantalla tiene que funcionar igual sin CombatFX (es decoracion).
func _fijar_barra(bloque: Dictionary, clave: String, valor: float, inmediato := false) -> void:
	if _pantalla._fx != null:
		_pantalla._fx.barras_fx.fijar_barra(bloque, clave, valor, inmediato)
	elif bloque.has(clave):
		bloque[clave].value = valor


# UNA barra y SU numero de una vez: el maximo, el formato, el destino y la cifra.
#
# LA CIFRA SALE DE LA BARRA, NO DEL COMBATIENTE. Es lo que evita el SPOILER: el daño se aplica
# cuando se resuelve la accion, pero el golpe no se ve hasta que la cola lo reproduce, asi que
# escribir aqui `valor` (la vida FINAL) cantaba el resultado antes de tiempo -- lo mas feo era la
# muerte: la cifra ya decia 0.00 mientras la barra seguia bajando tan tranquila.
#
# CombatFX ya repinta el numero cada frame desde bar.value (ver _pintar_numero), pero eso empieza
# en el frame SIGUIENTE; leyendo la barra aqui, la cifra tambien es correcta en este.
# Sin capa de efectos no hay viaje: la barra ya vale el valor final y sale lo mismo de siempre.
func _fijar_barra_num(bloque: Dictionary, clave: String, valor: float, maximo: float,
		fmt: String) -> void:
	if not bloque.has(clave):
		return
	bloque[clave].max_value = maximo
	fmt = Preferencias.fmt(fmt)   # los decimales del ajuste (pestaña Juego)
	bloque[clave + "_fmt"] = fmt
	_fijar_barra(bloque, clave, valor)
	if bloque.has(clave + "_lbl"):
		bloque[clave + "_lbl"].text = (fmt % [bloque[clave].value, float(bloque.get(clave + "_tope", maximo))]).replace(".", ",")   # decimales con coma


# LA VIDA de uno, con la HERIDA DEL VACIO (13/12): la barra mide su vida maxima entera y el numero dice la que le queda.
func fijar_vida(bloque: Dictionary, c: Combatant) -> void:
	bloque["hp_tope"] = _THerida.tope_visto(c)
	_fijar_barra_num(bloque, "hp", c.current_hp, _THerida.entera(c), "%.2f / %.2f")
	_TTramoHerida.poner(bloque["hp"] as ProgressBar, _THerida.vista(c), 1.0)


# EL UNICO ENGANCHE DE ANIMACION. Lo llaman los seis sitios donde se aplica daño (los basicos de
# los dos bandos, los golpes de habilidad, los de hechizo, los de habilidad enemiga y el
# contraataque) y nadie mas. No pinta nada todavia: apunta el golpe en la cola, y quien la echa a
# andar es el final de la accion (ver _pausa_lectura), que es cuando ya se sabe cuantos golpes
# tiene y por tanto cuanto tiene que durar el turno.
# A QUE GOLPE de la accion pertenece lo siguiente que se encole. Los que comparten numero caen A
# LA VEZ: un molinete pega a los cuatro bichos de una tacada, no de uno en uno. Se llama con el
# indice del golpe justo antes de _fx_golpe, y con eso basta -- NO hace falta reordenar como se
# resuelve el combate, que es lo delicado (sobre todo en la rama enemiga, que va victima a
# victima). Ver CombatFX.tanda.
func _fx_tanda(i: int) -> void:
	if _pantalla._fx != null:
		_pantalla._fx.tanda(i)


# EL SUELO QUE SE ROMPE de la accion en curso (martillo en el mapa, AbilityData.suelo_roto). Mientras
# esta puesto, cada golpe que se encola llega cuando la rotura alcanza el cuerpo de su victima. Lo pone
# quien resuelve (antes de los golpes) y el espejo (al leer el paquete de impactos), y se quita al
# acabar los golpes: un contraataque de despues no tiene que esperar a ninguna grieta.
var _suelo_forma: CombatFormas.Forma = null
var _suelo_tipo: int = 0
# LA CADENA sale de donde revienta el golpe principal (la Descarga, 26/09): los ARCOS de la accion no esperan a
# su propia distancia sino a lo que tardo el PRIMER golpe. Es una regla (no viaja): el espejo llama igual.
var _rs_primero: float = -1.0

# (05/11) LA COPIA DE VIENTO del Filo de aire viaja como otro suelo con el tipo + SUELO_VIENTO, detras del de verdad.
const SUELO_VIENTO := 10000
const _TVacio = preload("res://scripts/fx/vacio/ataque_vacio.gd")   # (13/12) el suelo de un ataque con el Vacío puesto

func fijar_suelo_viento(tipo: int, forma: CombatFormas.Forma, semilla: int) -> void:
	if forma == null or _pantalla._fx == null:
		return
	_pantalla._fx.suelo_fx.pedir_suelo_viento(forma)
	_pantalla.espejo.impactos_red._apuntar_suelo_red(tipo + SUELO_VIENTO, forma, semilla, 0.0)


func fijar_suelo(tipo: int, forma: CombatFormas.Forma, semilla: int, nucleo: float) -> void:
	if forma == null or _pantalla._fx == null:
		return
	if tipo >= SUELO_VIENTO and tipo < _TVacio.SUELO:
		_pantalla._fx.suelo_fx.pedir_suelo_viento(forma)   # (en el espejo: la copia de viento que llega por red)
		return
	_suelo_forma = forma
	_suelo_tipo = int(_TVacio.leer(tipo)["tipo"])
	_rs_primero = -1.0
	var arena: Node = _pantalla.turno_mapa._arena()
	if arena != null:
		_pantalla._fx.suelo_fx.pedir_suelo(arena, forma, tipo, semilla, nucleo)
	# Y a los espejos, delante de los golpes en el mismo paquete (solo en quien resuelve).
	_pantalla.espejo.impactos_red._apuntar_suelo_red(tipo, forma, semilla, nucleo)
	if tipo == SueloRoto.Tipo.MAGIA_SOL: _pantalla.magia.nodos_magia.estallido.vista.suelo_sol()   # (12/12) cielo_vista


func soltar_suelo() -> void:
	_suelo_forma = null


func _retraso_suelo(victima: Combatant, estilo: int = -1, elem: int = -1) -> float:
	if _suelo_forma == null or victima == null:
		return -1.0
	# A los enemigos siempre; a los TUYOS solo lo que es de apoyo y va por el suelo (la onda de la Fortaleza) o lo
	# que LANZA UN ENEMIGO (el charco del Reventon, la Marea: SueloRoto.es_de_enemigo).
	if not _pantalla._enemies.has(victima) and estilo != CombatFX.Estilo.FORTALECER and estilo != CombatFX.Estilo.CURA_GRUPO 			and not SueloRoto.es_de_enemigo(_suelo_tipo):
		return -1.0
	# Y al reves: lo de un enemigo no le llega a los suyos por el suelo.
	if _pantalla._enemies.has(victima) and SueloRoto.es_de_enemigo(_suelo_tipo):
		return -1.0
	if estilo == CombatFX.Estilo.ARCO and _rs_primero >= 0.0:
		return _rs_primero
	var rs: float = SueloRoto.retraso_caja(_suelo_forma, _pantalla.turno_mapa.bulto_de(victima), _suelo_tipo, elem)
	# (LA EMBESTIDA, que va en tiempo de la pelea, se pasaba aqui a segundos de verdad. Desde el 21/11 lo decide la cola para
	# todos: CombatFX.arrancar_cola, SueloRoto.al_ritmo_de_pelea.)
	if _rs_primero < 0.0:
		_rs_primero = rs
	return rs


# EL GOLPE AL AIRE (29/10, el jefe: "todas las habilidades se ven aunque no le den a nadie"): el gesto de quien ataca,
# sin victima ni daño. Suelta el efecto por el suelo que este pendiente (fijar_suelo) y viaja a los espejos como
# cualquier golpe (va en el paquete de impactos). Lo usan las habilidades y las magias que no pillan a nadie.
func golpe_al_aire(quien: Combatant, anim_de = null, sfx: String = "") -> void:
	if quien == null:
		return
	_fx_golpe(quien, quien, 0.0, false, false, Elementos.Elemento.NINGUNO, CombatFX.Estilo.MELEE, 1.0, true, sfx,
		AbilityData.Gesto.AUTO, anim_de)


func _fx_golpe(atacante: Combatant, victima: Combatant, dmg: float, crit: bool,
		evadido: bool, elem: int = Elementos.Elemento.NINGUNO,
		estilo: int = CombatFX.Estilo.MELEE, peso: float = 1.0,
		solo_dibujo: bool = false, sfx: String = "",
		gesto: int = AbilityData.Gesto.AUTO, anim_de = null,
		semilla: int = 0, mult_elem: float = 1.0, guardia_red: bool = false, mano: int = -1) -> void:
	_dibujar_golpe(atacante, victima, dmg, crit, evadido, elem, estilo, peso, solo_dibujo, sfx, gesto, anim_de, semilla,
		mult_elem, guardia_red, mano)
	# (la de un ARMA de Vacío sale solo de su parte: dano_verdadero.de_golpe)
	if elem == Elementos.Elemento.VACIO and dmg > 0.0 and not evadido and not _pantalla._espejo \
			and (atacante == null or _TVacio.arma_de_estilo(estilo) < 0):
		_THerida.golpe(victima, dmg)   # (13/12) LA HERIDA DEL VACIO: se come vida maxima
	if not solo_dibujo and not evadido and dmg > 0.0:
		_rebote_hilo(atacante, victima, dmg)
		if not _en_rebote:
			_pantalla.estampida.apuntar(atacante, victima)   # (14/12) set Estampida
		_rebote_tormenta(atacante, victima)
		_al_entrar_viento(atacante, victima, dmg, elem)
		_pantalla.reacciones.al_entrar(atacante, victima, dmg, elem)
		_pantalla.enemigos.rarezas.absorber_elemento(victima, elem, dmg)


# LO QUE HACE EL VIENTO AL ENTRAR (05/11, el jefe). Es ley del elemento, venga de quien venga (tambien contra los tuyos):
# - al que esta elevado cargando (la gargola en su Picado) le corta lo que preparaba y le quita una carga;
# - AVIVA EL FUEGO: el x1,5 va en Elementos; aqui las llamas de un Quemado saltan a los suyos que tenga pegados (el
#   daño; la Quemadura que se les pega, desde el 12/11, la pone la regla general del viento: CombatReacciones._extiende).
# Va una vez por resolucion (si un area pilla a tres quemados, salta solo la primera) y lo que salta no vuelve a saltar.
const AVIVA_RADIO := 30.0
const AVIVA_DANO := 0.3
var _aviva_fotograma: int = -1

func _al_entrar_viento(atacante: Combatant, victima: Combatant, dmg: float, elem: int) -> void:
	if elem != Elementos.Elemento.VIENTO or _en_rebote or _pantalla._espejo or victima == null:
		return
	if victima.en_el_aire():
		victima.frenar_carga()
		if victima.volando():
			var linea: String = _pantalla.control_golpe.interrumpir(victima, atacante)
			if linea != "":
				_pantalla._log_extra(linea)
	if not victima.has_status(StatusEffects.Id.QUEMADURA) or _aviva_fotograma == Engine.get_process_frames():
		return
	_aviva_fotograma = Engine.get_process_frames()
	var es_enemigo: bool = _pantalla._enemies.has(victima)
	var suyos: Array = _pantalla._vivos() if es_enemigo else _pantalla._aliados
	var fuego: int = Elementos.Elemento.FUEGO
	for v in suyos:
		if v == victima or not v.is_alive() or v.no_elegible() \
				or _pantalla.turno_mapa.hueco_entre(victima, v) > AVIVA_RADIO:
			continue
		var mult: float = Elementos.mult_recibido(fuego, v)
		var d: float = maxf(0.1, dmg * AVIVA_DANO * mult)
		v.take_damage(d)
		_en_rebote = true
		_fx_golpe(victima, v, d, false, false, fuego, CombatFX.Estilo.PASIVA_ARDE, 0.6, false, "", AbilityData.Gesto.AUTO, null, 0, mult)
		_en_rebote = false
		if es_enemigo:
			_pantalla.pasivas_mult._apuntar_dano(v, d, atacante)
			_pantalla.final_pelea._caidos_de_rebote.append(v)
		elif not v.is_alive():
			_pantalla.altas._caer_aliado(v)
		_pantalla._log_extra("🔥 El viento aviva las llamas de %s, que saltan a %s y le infligen %s de daño" % [_pantalla._etq(victima), _pantalla._etq(v), _pantalla._n(d)])


# EL SET HILO CONDUCTOR (03/11, las arañas mutantes): el golpe puede saltar en rayo a otro enemigo cercano. Va detras del
# dibujo y aqui porque por _fx_golpe pasan TODOS los golpes, sean del basico, de una habilidad o de un hechizo. Lo
# resuelve quien lleva la pelea; al espejo le llega como un golpe mas. El rebote no vuelve a rebotar (_en_rebote), y
# el que cae por el se remata al final de la accion, como todos (CombatPantalla._caidos_de_rebote).
var _en_rebote: bool = false

func _rebote_hilo(atacante: Combatant, victima: Combatant, dmg: float) -> void:
	if _en_rebote or _pantalla._espejo or atacante == null or victima == null or atacante.runa_hilo_prob <= 0.0 \
			or not _pantalla._aliados.has(atacante) or not _pantalla._enemies.has(victima):
		return
	if not victima.has_status(StatusEffects.Id.RAYO) and randf() >= atacante.runa_hilo_prob:
		return
	var a_tiro: Array = []
	for e in _pantalla._vivos():
		if e != victima and not e.no_elegible() and (_pantalla.turno_mapa.hueco_entre(victima, e) <= atacante.runa_hilo_radio):
			a_tiro.append(e)
	if a_tiro.is_empty():
		return   # sin nadie cerca, el rebote se pierde
	var v: Combatant = a_tiro.pick_random()
	var elem: int = Elementos.Elemento.RAYO
	var mult: float = Elementos.mult_recibido(elem, v)
	var d: float = maxf(0.1, dmg * atacante.runa_hilo_dano * mult)
	v.take_damage(d)
	_en_rebote = true
	_fx_golpe(victima, v, d, false, false, elem, CombatFX.Estilo.ARANA_ARCO, 0.6, false, "", AbilityData.Gesto.AUTO, null, 0, mult)
	_en_rebote = false
	_pantalla.pasivas_mult._apuntar_dano(v, d, atacante)
	_pantalla.magia.textos_magia._gastar_amplificadores(v, elem)
	if v.is_alive() and randf() < StatusEffects.prob_final(1.0, atacante, v, StatusEffects.Id.RAYO):
		v.apply_status(StatusEffects.Id.RAYO)
	_pantalla.final_pelea._caidos_de_rebote.append(v)
	_pantalla._log_extra("⚡ El hilo de %s salta de %s a %s y le inflige %s de daño" % [atacante.nombre,
		_pantalla._etq(victima), _pantalla._etq(v), _pantalla._n(d)])


# EL REBOTE DE LA ARAÑA TORMENTOSA (03/11): UN golpe, UN rebote, siempre (basico, habilidades, areas: uno por cada golpeado).
# A uno al azar a su radio del golpeado (sin nadie, se pierde); el rebote es magico de rayo y pone Electrizado. Si el que
# lo RECIBE ya esta Electrizado, salta una vez mas, y ese segundo si puede volver al primero. Tope: 2 rebotes por golpe.
const REBOTES_TOPE := 2

func _rebote_tormenta(e: Combatant, golpeado: Combatant) -> void:
	if _en_rebote or _pantalla._espejo or e == null or golpeado == null or e.rebote_mult <= 0.0 \
			or not _pantalla._enemies.has(e) or not _pantalla._aliados.has(golpeado):
		return
	var suyo: int = e.elemento_ataque
	e.elemento_ataque = Elementos.Elemento.RAYO
	_en_rebote = true
	var desde: Combatant = golpeado
	for i in REBOTES_TOPE:
		var a_tiro: Array = []
		for al in _pantalla._aliados:
			if al.is_alive() and al != desde and (_pantalla.turno_mapa.hueco_entre(desde, al) <= e.rebote_radio):
				a_tiro.append(al)
		if a_tiro.is_empty():
			break
		var v: Combatant = a_tiro.pick_random()
		# Se mira ANTES de ponerle el suyo: lo que alarga la cadena es que YA estuviera Electrizado.
		var sigue: bool = v.has_status(StatusEffects.Id.RAYO)
		var res: Dictionary = StatsMath.resolve_magico_enemigo(e, v, false, _pantalla.enemigos.golpes_extra.defiende_de(v, e))
		var d: float = float(res.damage) * e.rebote_mult
		v.take_damage(d)
		_fx_golpe(desde, v, d, false, false, Elementos.Elemento.RAYO, CombatFX.Estilo.ARANA_ARCO, 0.6, false, "",
			AbilityData.Gesto.AUTO, null, 0, float(res.get("mult_elem", 1.0)))
		if v.is_alive() and randf() < StatusEffects.prob_final(1.0, e, v, StatusEffects.Id.RAYO):
			v.apply_status(StatusEffects.Id.RAYO)
		if not v.is_alive():
			_pantalla.altas._caer_aliado(v)
		_pantalla._log_extra("⚡ El rayo de %s salta a %s y le inflige %s de daño" % [_pantalla._etq(e), v.nombre, _pantalla._n(d)])
		desde = v
		if not sigue:
			break
	_en_rebote = false
	e.elemento_ataque = suyo


func _dibujar_golpe(atacante: Combatant, victima: Combatant, dmg: float, crit: bool,
		evadido: bool, elem: int, estilo: int, peso: float, solo_dibujo: bool, sfx: String, gesto: int, anim_de,
		semilla: int, mult_elem: float, guardia_red: bool, mano: int) -> void:
	# LA ANIMACION que pide el golpe (vacia = la de siempre): la HABILIDAD que la trae (su fx_anim) o, en los pocos golpes
	# que no salen de una (las puas), su nombre de combat_espejo.ANIMS_SUELTAS. Llega asi y no siempre el nombre porque
	# por la red viaja como numero (ver combat_espejo.MARCA_ANIM).
	var anim: StringName = (anim_de as AbilityData).fx_anim if anim_de is AbilityData \
		else StringName(anim_de) if anim_de is StringName else &""
	if anim == &"":
		anim = _TGestosSdf.para_golpe(atacante, anim_de)   # (27/12) con los personajes nuevos, el gesto de SU habilidad
	# CON QUE MANO pega (0 la principal/derecha, 1 la secundaria/izquierda). La sabe quien RESUELVE (la mano
	# activa del Combatant: las habilidades pegan con el arma que las trae, el basico alterna); el espejo la
	# recibe en el paquete. Con ella el muñeco pega con la mano de verdad (daga + espada corta: cada golpe
	# con su arma) en vez de alternar a ciegas.
	if mano < 0:
		mano = 1 if atacante != null and atacante.current_hand_slot() == "off" else 0
	# LOS QUE HAN ENCAJADO UN GOLPE DE LOS TUYOS en esta accion: solo detras de esos entran la Escolta y
	# el Oportunista (antes entraban contra el enemigo SELECCIONADO aunque la accion fuera un Filo
	# emponzoñado o una cura, lo vio el jefe el 24/09).
	if not solo_dibujo and not evadido and dmg > 0.0 and victima != null \
			and _pantalla._enemies.has(victima) and _pantalla._aliados.has(atacante) \
			and not _pantalla.final_pelea.golpeados_en_la_accion.has(victima):
		_pantalla.final_pelea.golpeados_en_la_accion.append(victima)
	if _pantalla._fx == null:
		return
	var bv: Dictionary = _pantalla._bloque_de(victima)
	if bv.is_empty():
		return
	# LA SEMILLA DEL SONIDO. La tira quien RESUELVE (o sea, aqui, salvo en el espejo, que la recibe
	# hecha) y no Sonido al reproducir, porque de ella salen la version del fichero y el tono: si
	# cada maquina sorteara lo suyo, el mismo golpe sonaria distinto en cada pantalla.
	#
	# Nunca 0: ese valor significa "no viene de red, sortea tu".
	if semilla == 0:
		semilla = (randi() & 0x3FFFFFFF) | 1
	# EL ESCUDO que lleva el que pega, para que se dibuje EL SUYO. No viaja por red y no hace falta:
	# el espejo resuelve al atacante con _de_codigo y ese Combatant ya trae su fx_escudo, igual que
	# el color y el gesto del arma.
	#
	# EL GESTO va por PARAMETRO y no como estado pegajoso (a diferencia de la tanda). Dos motivos: el
	# espejo llama tambien aqui, asi que se enchufa solo; y sobre todo, los contraataques que
	# _pausa_lectura encola al final heredarian el gesto del que acaba de atacar -- un riposte de
	# estoque haciendo el salto del Rey Slime.
	_pantalla._fx.encolar(_pantalla._bloque_de(atacante), bv, dmg, crit, evadido,
		_color_golpe(atacante, elem, estilo), estilo, peso, solo_dibujo, sfx, elem,
		atacante.fx_escudo if atacante != null else -1, gesto, anim, semilla, mult_elem,
		_retraso_suelo(victima, estilo, elem), mano)
	# LA ESQUIVA EN GUARDIA (estoque): el mapa la enseña con su propio gesto (CombatTactico._on_esquiva).
	# En el espejo en_guardia no viaja: le llega marcada en el paquete (guardia_red).
	var en_guardia: bool = evadido and (guardia_red or (not _pantalla._espejo and victima.en_guardia))
	if en_guardia and not _pantalla._fx._cola.is_empty() and is_same(_pantalla._fx._cola.back()["bv"], bv):
		_pantalla._fx._cola.back()["guardia"] = true
	# Y de paso se apunta para los espejos: al pasar TODOS los golpes por aqui, el compañero ve
	# exactamente los mismos que tu, sin tener que acordarse de nada en cada punto de daño.
	# (La esquiva en guardia va en el daño, que en un esquivado es siempre 0: -1 = "en guardia".)
	_pantalla.espejo.impactos_red._apuntar_impacto_red(atacante, victima, -1.0 if en_guardia else dmg, crit, evadido, elem,
		estilo, peso, solo_dibujo, sfx, semilla, mano, gesto, anim_de)
	verdadero.golpe_encolado(victima)


# DE QUE COLOR sale un golpe. Manda el ELEMENTO cuando lo tiene (un rayo es amarillo lo lance quien
# lo lance); si no, lo pinta EL BICHO con su propio color.
#
# El color del bicho es lo que hace que los slimes ataquen de su color -- el venenoso escupe verde y
# el abisal azul oscuro -- sin tener que meterle un elemento falso a cada habilidad solo para
# teñirla. Antes todo lo que no llevaba elemento salia del mismo blanco hueso.
#
# NO VIAJA POR RED, y no hace falta: el espejo resuelve al atacante con _de_codigo y ese Combatant
# ya trae su color_visual, asi que el color se deriva igual en las dos maquinas.
#
# Los golpes a puño limpio (MELEE sin elemento) se quedan con el blanco de siempre: teñir tambien el
# basico de cada bicho llenaba la pantalla de color y le quitaba fuerza justo a las habilidades, que
# es lo que se queria destacar.
# EL ASPECTO de un golpe enemigo. Un solo sitio para que los dos caminos -el basico y el de
# habilidades- no se contesten distinto, que es el error clasico de esta pantalla.
#
# Manda la HABILIDAD si pide algo (AbilityData.fx_estilo). Si no pide nada -o no hay habilidad, que
# es el caso del ataque basico- manda COMO PEGA EL BICHO (EnemyData.fx_basico): una rata muerde
# tanto cuando le sale la tecnica como cuando no. Y si el bicho tampoco dice nada, el empujon de
# tarjeta de siempre.
func _estilo_de_habilidad(ab: AbilityData, atacante: Combatant = null) -> int:
	# EN EL MAPA, lo que se dibuja sobre el cuerpo (28/09): el de su ficha si lo tiene, y el basico de los slimes.
	if ab != null and ab.fx_estilo_mapa >= 0:
		return ab.fx_estilo_mapa
	# El de su ficha (EnemyData.fx_basico_mapa), si lo dice: el ramalazo del trent.
	if ab == null and atacante != null and atacante.fx_basico_mapa >= 0 and _pantalla._enemies.has(atacante):
		return atacante.fx_basico_mapa
	if ab == null and atacante != null and atacante.es_slime and _pantalla._enemies.has(atacante):
		return CombatFX.Estilo.SLIME_GOLPE
	# Los mordiscos de rata (su basico) en el mapa: las mandibulas de BestiaAire.
	if ab == null and atacante != null and atacante.fx_basico == CombatFX.Estilo.MORDISCO and _pantalla._enemies.has(atacante):
		return CombatFX.Estilo.BESTIA_MORDISCO
	# Y el colmillazo del jabali (29/09).
	if ab == null and atacante != null and atacante.fx_basico == CombatFX.Estilo.CORNADA and _pantalla._enemies.has(atacante):
		return CombatFX.Estilo.BESTIA_COLMILLO
	if ab != null and ab.fx_estilo >= 0:
		return ab.fx_estilo
	if atacante != null and atacante.fx_basico >= 0:
		return atacante.fx_basico
	return CombatFX.Estilo.MELEE


# QUE HACE EL CUERPO al lanzar esta habilidad. Hermano del de arriba, y por el mismo motivo: un solo
# sitio para que el ataque basico y las habilidades no se contesten distinto.
#
# El ataque basico no tiene AbilityData, asi que se queda en AUTO -- que es exactamente el
# comportamiento de siempre. Solo lo cambia quien lo pida en su .tres.
func _gesto_de_habilidad(ab: AbilityData) -> int:
	return ab.gesto if ab != null else AbilityData.Gesto.AUTO


# QUE SONIDO PROPIO pide esta habilidad, o "" si se conforma con el generico de su estilo. La clave
# es el nombre de su .tres (minotauro_bramido -> sfx_minotauro_bramido.wav), que es la misma clave
# estable que ya se usa para cooldowns y para mandar habilidades por red.
#
# Solo valen las que estan en Sonido.CLAVES, y no es por desconfianza: ese indice es lo que viaja en
# el paquete de impactos, asi que una clave de fuera de la lista no podria llegarle al compañero.
func _clave_sfx(ab: AbilityData) -> String:
	if ab == null:
		return ""
	var ruta: String = String(ab.resource_path)
	# (10/11) el hechizo de tu personaje florecido (CombatPantalla.habilidad_de_hechizo) no es un fichero: el de su hechizo
	if ruta.is_empty() and ab.has_meta(&"hechizo"):
		ruta = String((ab.get_meta(&"hechizo") as Resource).resource_path)
	var clave: String = ruta.get_file().get_basename()
	return clave if Sonido.CLAVES.has(clave) else ""


func _color_golpe(atacante: Combatant, elem: int, estilo: int) -> Color:
	if Elementos.tiene_color(elem):
		return Elementos.color(elem)
	# LAS ARMAS SON DE ACERO, y esto no es un detalle: color_visual vale ROJO por defecto (es el color
	# con el que se tiñen los bichos), asi que sin esta rama todos los tajos del jugador saldrian
	# rojizos, como si cada golpe fuera de fuego. El elemento sigue mandando por encima: con fuego el
	# corte sale naranja, que es para lo que existen las imbuiciones del mago.
	if CombatFX.FX_JUGADOR.has(estilo):
		# PERO LA IMBUICION SOLO TIÑE TU METAL. Un grito, un signo arcano, una sombra o las placas de
		# tus compañeros no tienen por que ponerse verdes porque lleves veneno en la daga -- y se
		# ponian, porque aqui entraban los 67 estilos del jugador. Ver CombatFX.FX_SIN_IMBUICION.
		if CombatFX.FX_SIN_IMBUICION.has(estilo):
			return CombatFX.ACERO
		# EL VENENO NO ES UN ELEMENTO, es un ESTADO (ver elements.gd), asi que no llega por 'elem' y
		# el Filo emponzoñado se veria de acero pelado. Se saca del arma imbuida del propio atacante:
		# mientras le queden usos, el filo va tintado de su color. Es la misma via por la que un bicho
		# saca su color_visual, y como el espejo tambien resuelve al atacante, tiñe igual en las dos
		# pantallas... siempre que le haya llegado el imbue; si no, ve acero, que es lo de siempre.
		if atacante != null and atacante.imbue_estado >= 0 and atacante.imbue_usos > 0:
			var d: Dictionary = StatusEffects.def(atacante.imbue_estado)
			if d.has("color"):
				return d["color"]
		return CombatFX.ACERO
	if estilo != CombatFX.Estilo.MELEE and atacante != null:
		return atacante.color_visual
	return Color(1, 0.95, 0.9)


# EL ASPECTO de un golpe de hechizo. Manda el ELEMENTO DEL GOLPE, no el del hechizo: Tormenta
# reparte sus 20 golpes entre agua y rayo, y cada uno tiene que pintarse como lo que es (gotas o
# rayos), no todos como "el hechizo de rayo que es Tormenta".
#
# 'dispersa' cambia de DONDE SALE: una tormenta cae del cielo sobre cada bicho, mientras que una
# brasa la lanzas tu desde la mano.
func _estilo_hechizo(spell: SpellData, elem: int, rebote: bool, salpicon: bool = false) -> int:
	# EL DIBUJO PROPIO MANDA sobre el reparto por elemento, pero NO sobre el rebote: un rebote es un
	# arco que salta de una victima a la siguiente y tiene que verse asi venga del hechizo que venga.
	if rebote:
		return CombatFX.Estilo.ARCO
	if salpicon and spell != null and spell.engendros > 0:
		return CombatFX.Estilo.ARBOL_GUSANO   # (13/12) el Hambre: un gusanito sale del que ha caido
	# La SALPICADURA tiene su propio dibujo: al vecino no le llega el conjuro, le llega lo que ha
	# reventado en el principal. Si no se mirase antes que fx_estilo, un hechizo con dibujo propio
	# mandaria una copia entera del conjuro a cada enemigo de al lado.
	# UN SOLO DIBUJO PARA TODOS: los golpes por objetivo no pintan nada. MELEE tiene vuelo 0.0, que
	# en esta casa significa exactamente eso -- no se da de alta. El numero y el temblor siguen
	# saliendo por victima, que es lo correcto: el daño SI es de cada uno.
	if spell != null and spell.fx_unico:
		return CombatFX.Estilo.MELEE
	if spell != null and spell.fx_estilo >= 0:
		# EL DIBUJO GORDO es SOLO para los golpes del elemento de identidad del hechizo. Los demas
		# —y las salpicaduras— usan el secundario.
		#
		# No es cosmetico, es de TIEMPO: cada estilo tiene su propio vuelo en CombatFX.T_VUELO, y el
		# efecto se da de alta ese rato ANTES de su impacto. El golpe de agua del Shock termico
		# usaba el estilo de la bola (vuelo 0.42) y por eso nacia casi medio segundo antes de que le
		# tocara: el vapor se abria mientras la bola aun estaba cruzando la pantalla. Con el estilo
		# del vapor (vuelo 0.10) nace cuando toca.
		if salpicon or elem != spell.elemento:
			if spell.fx_estilo_salpicon >= 0:
				return spell.fx_estilo_salpicon
		else:
			return spell.fx_estilo
	if salpicon:
		return _estilo_salpicon(spell, elem)
	match elem:
		Elementos.Elemento.FUEGO:
			return CombatFX.Estilo.PROYECTIL
		Elementos.Elemento.RAYO:
			return CombatFX.Estilo.CAIDA_RAYO if spell.dispersa else CombatFX.Estilo.RAYO
		Elementos.Elemento.AGUA:
			return CombatFX.Estilo.CAIDA_GOTA if spell.dispersa else CombatFX.Estilo.BARRIDO
		_:
			return CombatFX.Estilo.ARCANO


# EL ASPECTO DE LO QUE LE LLEGA A UN VECINO, que NO es lo mismo que le llega al principal. Sin esto,
# el salpicon se pintaba igual que el golpe gordo y lo que de verdad es una cosa que revienta en uno
# y alcanza a los de al lado se leia como "he lanzado tres bolas a la vez".
#
#   FUEGO -> EXPLOSION. La bola vuela hasta el principal, estalla, y a los lados les llega la ONDA.
#            Vale para Brasa (una bola) y para Andanada ignea (varias).
#   RAYO  -> ARCO: una DESCARGA corta que salta del principal a su vecino, colgando de la linea
#            principal. Ojo: solo las de rayo NORMALES (Descarga, Rayo). TORMENTA se queda como
#            esta -- es dispersa, cae del cielo sobre cada bicho y asi es como tiene que verse.
#   AGUA  -> BARRIDO, sin cambios: esas son de alcance TODOS y las cubre la ola unica y ancha.
func _estilo_salpicon(spell: SpellData, elem: int) -> int:
	match elem:
		Elementos.Elemento.FUEGO:
			return CombatFX.Estilo.EXPLOSION
		Elementos.Elemento.RAYO:
			return CombatFX.Estilo.CAIDA_RAYO if spell.dispersa else CombatFX.Estilo.ARCO
		Elementos.Elemento.AGUA:
			return CombatFX.Estilo.CAIDA_GOTA if spell.dispersa else CombatFX.Estilo.BARRIDO
		_:
			return CombatFX.Estilo.ARCANO


# QUE FRACCION del golpe principal se lleva este objetivo. Es lo que decide el tamaño del temblor
# y del efecto: en Brasa el del medio come 1.5 y los de los lados 0.75, o sea que los lados salen
# a 0.5 y tiemblan la mitad. Se saca de los multiplicadores del hechizo y NO del daño ya
# calculado: el daño lleva dentro el critico y las resistencias, asi que un bicho que resiste el
# fuego temblaria menos que uno que no, justo al reves de lo que cuenta el hechizo.
func _peso_hechizo(spell: SpellData, escala: float) -> float:
	return escala / maxf(spell.dano_objetivo, 0.01)


# Reconstruye los chips de un combatiente: uno por estado ACTIVO (mas la imbuicion, que no es
# un estado -vive en sus propios campos- pero se sufre igual y hay que poder consultarla).
# Se rehace entero en cada refresco: son 0-5 botones y asi no hay que llevar la cuenta de
# cuales han expirado.
# 'idx' = indice del enemigo dueño de los chips (-1 = jugador): los chips tambien seleccionan.
#
# LO QUE TE PONE UN GOLPE SE VE CUANDO TE DA (30/10, playtest: "los iconos de stun, por ejemplo, aparecen antes de que se
# de el golpe, cuando se empieza a ejecutar; el efecto le entra en el momento en el que golpea el arma"). El estado se
# aplica al RESOLVER la accion y el golpe se ve despues, por la cola de efectos: igual que la barra de vida (que se
# retiene hasta que aterriza el impacto), mientras al bloque le quede un golpe por aterrizar sus iconos se quedan como
# estaban, y se repintan cuando aterriza (soltar_chips_retenidos, cada fotograma). Con un tope por si no aterrizara.
const CHIPS_RETENCION_MAX_MS := 5000
var _chips_retenidos: Array = []   # [[Combatant, bloque, idx, desde_ms]] (bloque por referencia: is_same)

func _refrescar_chips(c: Combatant, bloque: Dictionary, idx: int, forzar: bool = false) -> void:
	var box: Container = bloque.get("chips")
	if box == null:
		return
	if not forzar and _golpe_por_ver(bloque):
		for r in _chips_retenidos:
			if is_same(r[1], bloque):
				r[0] = c
				r[2] = idx
				return
		_chips_retenidos.append([c, bloque, idx, _pantalla.reloj_ms])
		return
	for hijo in box.get_children():
		hijo.queue_free()
	var pares: Array = _chips_de(c)
	# Los MISMOS pares alimentan las particulas y el tinte del recuadro. Se leen de aqui y no de
	# c.statuses a proposito: en el espejo los combatientes son maniquis sin motor de estados y
	# esto es lo unico que les llega resuelto, asi que asi las dos pantallas pintan igual.
	if _pantalla._fx != null:
		_pantalla._fx.estados_fx.pintar_estados(bloque, pares, true)
	# ENCIMA DEL BICHO, SOLO SU CARGA (08/12, el jefe: "los iconos dentro del recuadro no se ven... que no se vean y solo se
	# vea el tiempo de carga, pero bien; los efectos ya los veras al seleccionarlo a la derecha"). Lo demas, en la ficha
	# del objetivo (combat_ficha_objetivo). Las particulas y el tinte de arriba si van con todos.
	if bool(bloque.get("en_mapa", false)):
		pares = pares.filter(func(par): return par is Array and not (par as Array).is_empty() and par[0] is String 			and ((par[0] as String).begins_with("⏳") or (par[0] as String).begins_with("⚡") or (par[0] as String).begins_with("🔮")))
	for par in pares:
		# Los chips de ESTADO traen ademas icono y color (chip_de_grupo); los de mecanica de combate
		# (cargando, recitando, provocacion, imbuicion) siguen siendo pares y se pintan en gris claro.
		# Se mira el tamaño y no el tipo para que un espejo con la instantanea vieja (pares de 2) no
		# reviente al llegar: la red manda estos mismos arrays.
		# SOLO EL ICONO cuando lo hay (los del catalogo); los de mecanica, su icono y lo que dicen ademas ("2/3"). Lo
		# demas -magnitud, turnos, que hace- esta en el tooltip. Todo eso lo decide StatusChip.de_par (iconos en pixel).
		var clic: Callable = _pantalla.figuras._seleccionar.bind(idx) if idx >= 0 else Callable()
		box.add_child(StatusChip.de_par(par, clic))
	box.visible = box.get_child_count() > 0
	# (08/12) Encima del bicho, sin nada que enseñar no deja hueco: la ficha se apoya por abajo y la barra no se mueve.
	if bool(bloque.get("en_mapa", false)) and bloque.get("chips_wrap") is Control:
		(bloque["chips_wrap"] as Control).visible = box.visible


# LAS CAPAS SE ROMPEN CUANDO TOCA EL GOLPE (04/11, playtest del .exe; tanto la costra del Tocon como la capa de ambar y el
# escudo de agua de los tuyos). Mismo principio que la barra de vida (CombatFX.encolar): lo resuelto se queda sin verse
# hasta que aterriza su golpe; con varios, baja a tramos y se rompe con el ultimo. En el espejo la instantanea puede
# llegar antes que el paquete de los golpes, asi que lo que baja sin golpe a la vista se espera un rato a que llegue.
const ESPERA_CAPA_MS := 1500
var _capas: Dictionary = {}   # Combatant -> {n: golpes pendientes del fotograma anterior, pend: si habia, desde: ms}

func tick_capas() -> void:
	if _pantalla._fx == null:
		return
	var de_los_mios := false
	for c in _pantalla._aliados:
		if _tick_capa(c):
			de_los_mios = true
	for e in _pantalla._enemies:
		if _tick_capa(e):
			var b: Dictionary = _pantalla._bloque_de(e)
			if b.get("hp") is ProgressBar:
				TramoEscudo.poner_costra(b["hp"] as ProgressBar, e.current_hp, _THerida.entera(e), e.costra_vista())
				b["hp_tope"] = _THerida.tope_visto(e)
				_TTramoHerida.poner(b["hp"] as ProgressBar, _THerida.vista(e), 1.0)
	if de_los_mios:
		_pantalla.turno_mapa.vista_grupo.refrescar_barras_grupo()


# Devuelve true si ha cambiado algo de lo que se ve de 'c'.
func _tick_capa(c: Combatant) -> bool:
	var b: Dictionary = _pantalla._bloque_de(c)
	if b.is_empty():
		return false
	var cambia := false
	var bar = b.get("hp")
	if bar is ProgressBar and is_instance_valid(bar) and b.has("hp_meta") and c.vis_hp != (bar as ProgressBar).value:
		c.vis_hp = (bar as ProgressBar).value
		cambia = true
	if c.costra_max <= 0.0 and c.runa_escudo_max <= 0.0 and c.alma_max <= 0.0 and is_equal_approx(_THerida.vista(c), c.herida):
		return cambia
	var st: Dictionary = _capas.get(c, {})
	if st.is_empty():
		st = {"n": 0, "pend": false, "desde": -1}
		_capas[c] = st
		c.vis_costra = c.costra
		c.vis_agua = c.runa_escudo_agua
		c.vis_alma = c.alma
		return true
	var pend: bool = _golpe_por_ver(b)
	var n: int = _pantalla._fx.barras_fx.impactos_pendientes(b)
	var nc: float = _capa_paso(st, c.vis_costra, c.costra, pend, n)
	var na: float = _capa_paso(st, c.vis_agua, c.runa_escudo_agua, pend, n)
	var nh: float = -_capa_paso(st, -_THerida.vista(c), -c.herida, pend, n)   # (crece en vez de bajar: del reves)
	if not is_equal_approx(nh, _THerida.vista(c)):
		c.vis_herida = nh
		cambia = true
	if c.alma_max > 0.0:   # (14/12) la barra de almas espera a su golpe, como la costra
		c.vis_alma = _capa_paso(st, c.vis_alma if c.vis_alma >= 0.0 else c.alma, c.alma, pend, n)
	if pend or (c.costra >= nc and c.runa_escudo_agua >= na and c.herida <= nh and (c.alma_max <= 0.0 or c.alma >= c.vis_alma)):
		st["desde"] = -1
	st["n"] = n
	st["pend"] = pend
	if nc != c.vis_costra or na != c.vis_agua:
		c.vis_costra = nc
		c.vis_agua = na
		cambia = true
	return cambia


# Lo que se ve de una capa este fotograma, de lo que se veia ('visto') y lo que hay de verdad ('real').
func _capa_paso(st: Dictionary, visto: float, real: float, pend: bool, n: int) -> float:
	if pend:
		var antes: int = int(st["n"])
		if n > 0 and n < antes and visto > real:
			return real + (visto - real) * float(n) / float(antes)   # ha caido uno de varios: su tramo
		return visto
	if bool(st["pend"]) or real >= visto or not _pantalla._espejo:
		return real
	var ahora: int = _pantalla.reloj_ms
	if int(st["desde"]) < 0:
		st["desde"] = ahora
	return real if ahora - int(st["desde"]) >= ESPERA_CAPA_MS else visto


# ¿Le queda a 'bloque' un golpe por ver? El suyo en la cola, o (en el espejo) golpes que aun esperan turno.
func _golpe_por_ver(bloque: Dictionary) -> bool:
	if _pantalla._fx == null:
		return false
	return _pantalla._fx.barras_fx.impacto_pendiente(bloque) or (_pantalla._espejo and _pantalla.espejo.impactos_red.impactos_en_espera())


# Los iconos que esperaban a su golpe (ver _refrescar_chips): se pintan en cuanto ha aterrizado.
func soltar_chips_retenidos() -> void:
	if _chips_retenidos.is_empty():
		return
	var ahora: int = _pantalla.reloj_ms
	for r in _chips_retenidos.duplicate():
		var b: Dictionary = r[1]
		if _golpe_por_ver(b) and ahora - int(r[3]) < CHIPS_RETENCION_MAX_MS:
			continue
		_chips_retenidos.erase(r)
		var c: Combatant = r[0]
		if c != null and c.is_alive():   # a un caido ya se los apago _update_hp
			_refrescar_chips(c, b, int(r[2]), true)


# QUE chips lleva un combatiente, como [[texto, tooltip], ...]. Separado de la pintura porque estos
# mismos pares VIAJAN a los espejos dentro de la instantanea: alli los combatientes son maniquis sin
# motor de estados, asi que la unica forma de que vean los debuffs de los demas es recibirlos ya
# resueltos. Un solo sitio decide, y las dos pantallas pintan lo mismo.
func _chips_de(c: Combatant) -> Array:
	if c == null:
		return []
	if _pantalla._espejo:
		return _pantalla.espejo.volcado_red._chips_espejo.get(c, [])
	var out: Array = []
	if c.herida > 0.0:
		out.append(_THerida.chip(c.herida))   # (13/12) la herida del Vacio
	# ATAQUE CARGADO (telegrafiado): el aviso del log se lo lleva el turno siguiente, asi que sin
	# esto no hay forma de saber CUAL de los tres bichos te esta preparando el pepino. Va como chip
	# (y no como texto suelto) para heredar el tooltip y el clic-para-apuntar, y para no ensanchar
	# el bloque: la zona de chips tiene alto fijo.
	if c.charging != null:
		# Corto como el resto: el icono y los turnos que faltan. QUE esta cargando va al tooltip.
		# RELOJ DE ARENA, no rayo: con el ⚡ este chip se leia como un estado mas de los del catalogo
		# y no habia forma de ver de un vistazo cual era el que te estaba preparando el pepino. Lo
		# que dice es "aqui hay una cuenta atras", que es exactamente lo que pasa.
		#
		# Y con la cuenta a 0 el chip cambia: ya no faltan turnos, esta LISTA y solo espera a que su
		# dueño elija objetivo (ver _pedir_soltar_carga). Sin esta rama ponia "⏳0t", que no dice nada.
		if c.retrasando:
			out.append(["⏳", "PREPARANDO: %s\nSale cuando vuelva a llegar a la barra.\nAturdirlo lo interrumpe." % \
				c.charging.nombre])
		elif c.charge_left <= 0:
			out.append(["⚡!", "%s: lista.\nSolo falta elegir a quién." % c.charging.nombre])
		else:
			out.append(["⏳%dt" % c.charge_left,
				"CARGANDO: %s\nSe dispara en %d turno%s.\nAturdirlo lo interrumpe." % [
					c.charging.nombre, c.charge_left, "" if c.charge_left == 1 else "s"]])
	# RECITANDO un hechizo. Hermano del chip de ataque cargado, y por el mismo motivo: un conjuro dura
	# varios turnos y sin esto no habia forma de saber QUE esta recitando cada uno ni por donde va --
	# ni de ti mismo cuando llevas grupo, ni del personaje del otro humano. Va aqui, en el sitio
	# unico, asi que sale igual en tu pantalla y en la del que espeja la pelea.
	if _pantalla._casteos.has(c):
		var sp: SpellData = _pantalla._casteos[c]["spell"] as SpellData
		if sp != null:
			var i: int = int(_pantalla._casteos[c]["idx"])
			var total: int = sp.longitud()
			if i >= total:
				out.append(["🔮▶",
					"%s: listo.\nEl hechizo está recitado entero: se lanza en el próximo turno." % sp.nombre])
			else:
				out.append(["🔮%d/%d" % [i + 1, total],
					("%s: recitando\nFrase %d de %d. Fallar una descontrola el hechizo:"
					+ " quien lo recita recibe daño y pierde el maná igual.") % [sp.nombre, i + 1, total]])
	# PROVOCANDO (taunt de escudo): sin esto no habia forma de saber si te quedaba taunt ni cuanto.
	# Va en los chips como todo lo demas, asi que sirve igual para ti y para un companero.
	if c.provocar_turnos > 0:
		out.append(["🎯%dt" % c.provocar_turnos,
			"Provocación (%d turno%s)\nLos enemigos provocados atacan a este personaje con todo, si llegan hasta él." % [
				c.provocar_turnos, "" if c.provocar_turnos == 1 else "s"]])
	# PROVOCADO (10/10, el jefe: "no tiene un icono de provocado, no se puede saber si esta haciendo efecto"): en el
	# ENEMIGO, con los turnos que le quedan y quien le tiene provocado. Viaja a los espejos con el resto de chips.
	var prov: Combatant = _pantalla.objetivos.provocador_de(c)
	if prov != null and _pantalla._aliados.has(c):
		# (10/11) UNO DE LOS TUYOS, provocado por tu personaje florecido: objetivo fijado.
		out.append(["💢%dt" % prov.provocar_turnos,
			("Provocado por %s (%d turno%s)
Sus ataques, habilidades y hechizos contra enemigos tienen que alcanzar a %s:"
			+ " un golpe a uno solo, a él; un área, con él dentro. Curar, apoyar y moverse, libre.") % [
				prov.nombre, prov.provocar_turnos, "" if prov.provocar_turnos == 1 else "s", prov.nombre],
			"💢", Color(1.0, 0.45, 0.35)])
	elif prov != null:
		out.append(["💢%dt" % prov.provocar_turnos,
			"Provocado por %s (%d turno%s)
Solo tiene ojos para quien lo provocó: todo lo que haga irá contra ese personaje, si llega hasta él." % [
				prov.nombre, prov.provocar_turnos, "" if prov.provocar_turnos == 1 else "s"],
			"💢", Color(1.0, 0.45, 0.35)])
	# COBERTURA (escudo grande). Va en los DOS: quien cubre y a quien cubren. Sin el segundo chip,
	# el que esta tapado no tiene forma de saber por que de pronto no le pega nadie -- y cuando se
	# le acabe, tampoco sabra por que ha vuelto a llover. La flecha dice el sentido.
	if c.proteger_turnos > 0 and c.protegiendo_a != null:
		out.append(["🛡→%dt" % c.proteger_turnos,
			("Cubre a %s (%d turno%s)\nLos golpes dirigidos a %s los recibe este personaje, con su"
			+ " bloqueo y su Defensa física. Mientras dure, cuenta como si estuviera defendiendo.") % [
				c.protegiendo_a.nombre, c.proteger_turnos,
				"" if c.proteger_turnos == 1 else "s", c.protegiendo_a.nombre]])
	if c.protegido_por != null and c.protegido_por.proteger_turnos > 0:
		out.append(["🛡←",
			"Lo cubre %s\nSe ha puesto delante y recibe los golpes dirigidos a este personaje." % \
				c.protegido_por.nombre])
	var imb: String = c.imbue_etiqueta()
	if imb != "":
		out.append([imb, c.imbue_resumen()])
	# FOCO ARCANO. Faltaba: por el mapa se pinta (Game.estados_mapa.refrescar_cache_estados) y dentro de la pelea
	# no, que es justo donde importa — canalizabas, te quedaban dos cargas y no habia forma de saberlo
	# mas que acordandote. No lleva turnos porque no caduca: es MUNICION, la gasta lanzar.
	# POSTURA DE GUARDIA (estoque). Es un buff con duración —"hasta tu próxima acción"— que te frena
	# mucho y te sube la esquiva, y hasta ahora solo se anunciaba UNA vez en el log y desaparecia de
	# la vista. Igual que Defender y el agotamiento, aqui abajo.
	# (26/11, el jefe: ESTADOS CON NOMBRE PROPIO) GUARDIA DE DUELO: la postura de En guardia con su nombre, y en su ficha lo que
	# le dan los nodos de su arbol (las banderas guardia_* que pone CombatHabilidades.poner_guardia).
	if c.en_guardia:
		var lineas_g: PackedStringArray = ["%s (postura de contraataque)" % ("Postura de rodela" if c.guardia_contra_escudo
			else "Guardia de duelo"),
			"Velocidad -%d %%; de los golpes que le alcanzan, esquiva además un %d %%; devuelve el golpe al esquivar." % [
				roundi((1.0 - c.guardia_spd_mult) * 100.0), roundi(c.guardia_capa * 100.0)]]
		if c.guardia_todos_lados:
			lineas_g.append("Cubre también los lados y la espalda.")
		if c.guardia_contra_critico:
			lineas_g.append("El golpe que devuelve siempre es crítico.")
		if c.guardia_paso > 0.0:
			lineas_g.append("Si el que falla no está a su alcance, da un paso de hasta %s hacia él para devolverlo." % \
				AbilityData.casillas_txt(c.guardia_paso))
		if c.guardia_respiro > 0.0:
			lineas_g.append("Cada golpe que esquiva le devuelve un %d %% de su energía máxima." % roundi(c.guardia_respiro * 100.0))
		if c.guardia_paciencia:
			lineas_g.append("Cada golpe que esquiva le da una carga de Al acecho.")
		if c.guardia_no_cae:
			lineas_g.append("Al salir, le queda la mitad de esta esquiva durante un turno.")
		lineas_g.append("Dura hasta su próxima acción.")
		out.append(["🤺", "\n".join(lineas_g), "🤺", Color(0.85, 0.8, 0.5)])
	# DEFENDIENDO: reduce el daño hasta su próximo turno. Vale para ti y para los compañeros.
	if bool(_pantalla._defendiendo.get(c, false)) or (c == _pantalla._player and _pantalla._player_defending):
		out.append(["🛡", "Defendiendo\nRecibe menos daño hasta su próximo turno, y su probabilidad de recibir un crítico baja a la mitad.",
			"🛡", Color(0.6, 0.75, 0.95)])
	# AGOTAMIENTO: entraste sin fuelle y tus primeras acciones van a medio ritmo. Solo salia en la
	# linea de intro del log, que a los tres turnos ya nadie recuerda.
	var lentas: int = int(_pantalla._lentas.get(c, 0))
	if lentas > 0:
		out.append(["😮×%d" % lentas,
			"Sin fuelle\nEntró agotado: sus próximas %d acción%s van a medio ritmo." % [
				lentas, "" if lentas == 1 else "es"],
			"😮", Color(0.8, 0.6, 0.45)])
	# (02/12) EL IMPULSO DEL MANDOBLE: sin esto solo se veia en el registro.
	if c.impulso > 0:
		out.append(["🌀%d/%d" % [c.impulso, AbilityData.IMPULSO_LLENO],
			"Impulso: %d de %d
Cada habilidad del mandoble suma. Al llegar a %d, gana un turno extra y vuelve a 0.
Se pierde si en un turno suyo no usa ninguna." % [
				c.impulso, AbilityData.IMPULSO_LLENO, AbilityData.IMPULSO_LLENO],
			"", Color(1.0, 0.6, 0.2)])
	# (03/12) EL ARCO Y LA BALLESTA: Cada vez mas firme, Afianzar y Tomar distancia.
	if c.firme_turnos > 0 and float(c.nido("nido_firme")) > 0.0:
		out.append(["⚓%d/%d" % [c.firme_turnos, AbilityData.FIRME_TOPE],
			"Cada vez más firme: %d de %d
Por cada turno seguido sin moverse, sus disparos hacen un %d %% más de daño.
Si se mueve, vuelve a 0." % [
				c.firme_turnos, AbilityData.FIRME_TOPE, roundi(float(c.nido("nido_firme")) * 100.0)],
			"⚓", Color(0.75, 0.85, 1.0)])
	if c.afianzado:
		out.append(["⛰", "Afianzado
Hasta su siguiente turno no le pueden empujar ni retrasar en la barra.", "⛰", Color(0.8, 0.75, 0.6)])
	if c.extra_huida >= 0.005:
		out.append(["📏+%d%%" % roundi(c.extra_huida * 100.0),
			"Tomar distancia
Su siguiente habilidad hace un %d %% más de daño." % roundi(c.extra_huida * 100.0),
			"📏", Color(0.7, 0.95, 0.7)])
	if c.foco_cargas > 0:
		out.append(["🔮×%d" % c.foco_cargas,
			"Foco arcano: %d carga%s\nCada hechizo de ataque gasta una y su daño aumenta un %d %%.\nNo caduca con los turnos." % [
				c.foco_cargas, "" if c.foco_cargas == 1 else "s", roundi(Combatant.FOCO_BONUS * 100.0)],
			"🔮", Color(0.55, 0.7, 1.0)])
	# UN chip por estado, no uno por instancia: los 'independent' (Pegajoso, Sangrado) apilan
	# creando una Instance por aplicacion y salian cuatro iconos iguales en fila. Se agrupan por id
	# conservando el orden en que se aplicaron; el detalle por stack va al tooltip.
	var por_estado: Dictionary = {}
	var orden: Array = []
	for e in c.statuses:
		if not por_estado.has(e.id()):
			por_estado[e.id()] = []
			orden.append(e.id())
		(por_estado[e.id()] as Array).append(e)
	for id_est in orden:
		out.append(StatusEffects._TTextosEstado.chip_de_grupo(por_estado[id_est], c))
	return out


# EL CHIP lo monta StatusChip.de_par, el mismo sitio que usa el HUD del mapa: asi un veneno se ve igual en la pelea y
# andando por el pasillo. Un chip SI se come el clic (un tooltip necesita recibir el raton), asi que se le hace bueno:
# clicar el de un enemigo lo SELECCIONA, y el bloque no tiene zonas muertas.
