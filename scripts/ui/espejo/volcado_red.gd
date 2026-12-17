# ============================================================
# VOLCAR AL ESPEJO: valores, estados, magia, mutaciones, apagar caidos y responder
# (tema de combat_espejo.gd: combat.espejo.volcado_red; llega a el por _esp)
# ============================================================
extends RefCounted

const Mejoras = preload("res://scripts/core/mejoras.gd")
const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _esp:
	get: return _pantalla.espejo


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# Los ESTADOS de cada maniqui del espejo (Combatant -> [[texto, tooltip], ...]), tal cual los
# calculo el anfitrion. En el espejo no hay motor de estados que consultar: los chips llegan ya
# resueltos en la instantanea (ver _chips_de).
var _chips_espejo: Dictionary = {}
# ESPEJO: el numero de lo que me han pedido y el de lo ultimo que ya conteste.
var _seq_espejo: int = 0
var _seq_contestada: int = 0


# ESPEJO: los numeros de la ficha de detalle de un aliado tal como los calculo quien ejecuta la pelea.
var _numeros_espejo: Dictionary = {}


# Corre en el ESPEJO: reproduce los golpes que acaba de resolver el anfitrion. Solo pinta -- no
# toca _state ni _pause_left, que aqui no existen (el espejo retorna al principio de _process).
# LOS GOLPES QUE LLEGAN MIENTRAS AUN SE VE EL ANTERIOR esperan su turno (playtest 08/10: "un monton de animaciones no
# se hacen y no suenan"). Arrancar la cola encima de una racha viva reiniciaba su reloj: lo ya lanzado se relanzaba o
# se cortaba a medias. Con tope, por si se amontonan (una pelea a x4).
var _impactos_en_espera: Array = []


func _volcar(lista: Array, valores: Array) -> void:
	for i in mini(lista.size(), valores.size()):
		if valores[i] == null:
			continue   # sin cambios desde la anterior (ver Net.peleas.solo_filas_nuevas): se queda como esta
		var v: Array = valores[i]
		if v.size() > 17:
			lista[i].imbue_cod_red = int(v[17])
		if v.size() > 16:
			preload("res://scripts/core/combatant/herida_vacio.gd").fijar(lista[i], float(v[16]))   # (13/12) la herida del Vacio (su vida maxima llega ya sin ella)
		lista[i].current_hp = float(v[0])
		lista[i].current_mp = float(v[1])
		lista[i].current_energy = float(v[2])
		if v.size() > 3:
			_chips_espejo[lista[i]] = v[3]
		# Los MAXIMOS, si el paquete los trae (un compañero con una version anterior no los manda, y
		# entonces se dejan como estaban en vez de ponerlos a cero y borrarle las barras).
		if v.size() > 6:
			lista[i].max_hp = float(v[4])
			lista[i].max_mp = float(v[5])
			lista[i].max_energy = float(v[6])
		# Las cargas de FOCO: es lo que decide si el boton de otra habilidad de Foco sale apagado.
		if v.size() > 7:
			lista[i].foco_cargas = int(v[7])
		# Y los COOLDOWNS, que son la otra puerta. Se reconstruyen enteros en vez de fusionar: lo que
		# no viene en el paquete es que ya no esta corriendo, y dejarlo puesto apagaria un boton que
		# el anfitrion ya considera listo.
		if v.size() > 9 and not (v[9] as Array).is_empty():
			_numeros_espejo[lista[i]] = v[9]
			if (v[9] as Array).size() > CombateDetalle.NUMEROS_TAM + 1:
				(lista[i] as Combatant).ataques_vistos = (v[9] as Array).slice(CombateDetalle.NUMEROS_TAM)
		# Y LAS PUERTAS: el Silencio y el Enraizado que mande quien ejecuta la pelea. Si el paquete no
		# las trae (una version anterior al otro lado), el maniqui se queda sin ellas y manda lo de
		# siempre: sus estados, que estan vacios. Es lo mismo que hacia antes, no peor.
		if v.size() > 10:
			lista[i].puertas_remotas = int(v[10])
		if v.size() > 11 and (v[11] as Array).size() >= 3:
			lista[i].runa_escudo_agua = float(v[11][0])
			lista[i].runa_escudo_max = float(v[11][1])
			lista[i].runa_agua_paradas = int(v[11][2])
			if (v[11] as Array).size() >= 4:
				lista[i].runa_jaula = 2.0 if int(v[11][3]) == 1 else 0.0   # (en el espejo solo dice QUE escudo es)
				lista[i].escudo_luz = int(v[11][3]) == 2   # (06/12) el Escudo de luz
			if (v[11] as Array).size() >= 5:   # (12/12) su elemento (lo pinta la burbuja y el tramo de la barra)
				if int(v[11][4]) >= 0:
					lista[i].set_meta(&"escudo_elem", int(v[11][4]))
				elif lista[i].has_meta(&"escudo_elem"):
					lista[i].remove_meta(&"escudo_elem")
		if v.size() > 12 and (v[12] as Array).size() >= 2:
			lista[i].costra = float(v[12][0])
			lista[i].costra_max = float(v[12][1])
			if (v[12] as Array).size() >= 3:
				lista[i].hinchazon = int(v[12][2])   # la garrapata del ambar (su sprite)
			if (v[12] as Array).size() >= 5:
				lista[i].cargas = int(v[12][3])
				lista[i].carga_tope = int(v[12][4])
			if (v[12] as Array).size() >= 7:
				lista[i].costra_espera = int(v[12][5])
				lista[i].costra_turnos = int(v[12][6])
			if (v[12] as Array).size() >= 13:   # (14/12) la barra de almas del Rey inmortal
				lista[i].alma = float(v[12][10])
				lista[i].alma_max = float(v[12][11])
				lista[i].recompone = int(v[12][12])
			if (v[12] as Array).size() >= 9:
				lista[i].fase_luna = int(v[12][7])
				lista[i].paciencia_carga = int(v[12][8])
			if (v[12] as Array).size() >= 10:
				var id_carga = v[12][9]   # (22/11) numero, o texto si es una montada con sus nodos
				var carga_r: AbilityData = (Mejoras.cargar(String(id_carga)) if id_carga is String
					else IdsRed.cargar(int(id_carga)) if int(id_carga) >= 0 else null) as AbilityData
				if lista[i].charging != carga_r:
					lista[i].charging = carga_r
		if v.size() > 13:
			_volcar_estados(lista[i], v[13])
		if v.size() > 14:
			lista[i].provocador_remoto = int(v[14])
		if v.size() > 15:   # (01/12) las barras de control
			var br: Array = v[15]
			for k in StatusEffects.CONTROL.size():
				if br.size() > k * 2 + 1:
					lista[i].ctrl_cargas[StatusEffects.CONTROL[k]] = int(br[k * 2])
					lista[i].ctrl_umbral_red[StatusEffects.CONTROL[k]] = int(br[k * 2 + 1])
		if v.size() > 8:
			lista[i].ability_cooldowns.clear()
			for k in (v[8] as Dictionary):
				var ab = IdsRed.cargar(int(k)) if k is int else Mejoras.cargar(String(k))
				if ab != null:
					lista[i].ability_cooldowns[ab] = int((v[8] as Dictionary)[k])


# ESPEJO: el maniqui lleva los mismos estados que el de verdad. Solo para que se PINTEN (has_status/get_status): aqui no
# corren ni se resuelven. Se rehacen solo si cambian, que esto llega en cada instantanea.
var _estados_vistos: Dictionary = {}

func _volcar_estados(c: Combatant, estados: Array) -> void:
	if _estados_vistos.get(c, []) == estados:
		return
	_estados_vistos[c] = estados
	c.statuses.clear()
	for e in estados:
		var def: Dictionary = StatusEffects.def(int(e[0]))
		if not def.is_empty():
			var inst := StatusEffects.Instance.new(def, int(e[1]), int(e[2]))
			if (e as Array).size() > 3:
				inst.magnitude = float(e[3])
			# (12/11) LA PASIVA QUE SE VE (Ojos en vela): su numero no viaja, sale del propio bicho (su mutacion ya esta aqui)
			if bool(def.get("menos_magia", false)):
				inst.magnitude = 1.0 - _resiste_magia_de(c)
			c.statuses.append(inst)


# Lo que resiste la magia un maniqui (no trae stats): el de su mutacion en su ficha, o el suyo.
func _resiste_magia_de(c: Combatant) -> float:
	var m: MutacionData = _mutacion_de_ficha(c)
	return m.resiste_magia if m != null else c.resiste_magia


# La mutacion de un maniqui, de su ficha (su .tres viaja en el roster).
func _mutacion_de_ficha(c: Combatant) -> MutacionData:
	var ed: EnemyData = load(c.sprite_res) as EnemyData if c.sprite_res != "" and ResourceLoader.exists(c.sprite_res) else null
	return ed.mutacion_de(c.mutacion) if ed != null else null


# ESPEJO: los que han caido en la instantanea se apagan aqui igual que en la pantalla que ejecuta.
# Alli lo hacen _apagar_bloque y _caer_aliado desde el motor; aqui no hay motor, solo numeros, asi
# que se mira quien esta a 0 y se le apaga el bloque y se le quita del marcador de turnos. Sin esto
# el espejo dejaba cadaveres pintados como vivos.
#
# LA VIDA A 0 LLEGA ANTES QUE EL GOLPE (03/10, lo vio el jefe: "en cuanto le doy a soltar la magia los enemigos
# mueren visualmente y luego se hace la animacion y le baja la barra"). La instantanea y el paquete de impactos
# son dos envios distintos, y la instantanea puede llegar primero: el bloque estaba a 0 SIN golpes pendientes y
# se moria en el acto. Ahora se le ESPERA (T_ESPERA_IMPACTOS): si sus golpes llegan, se muere cuando aterriza el
# ultimo (fx_apagar, como en la pantalla que ejecuta); si no llega ninguno, se le apaga igual pasado el margen.
const T_ESPERA_IMPACTOS := 1.5

func _apagar_caidos() -> void:
	for i in _pantalla._bloques.size():
		if i >= _pantalla._enemies.size() or _pantalla._enemies[i].is_alive():
			continue
		if not _toca_apagar(_pantalla._bloques[i], false):
			continue
		_pantalla.altas._apagar_bloque(_pantalla._enemies[i])
		if _pantalla._timeline != null:
			_pantalla._timeline.quitar(_pantalla._enemies[i])
	for i in _pantalla._bloques_aliados.size():
		if i >= _pantalla._aliados.size() or _pantalla._aliados[i].is_alive():
			continue
		if not _toca_apagar(_pantalla._bloques_aliados[i], true):
			continue
		_pantalla.altas._apagar_diferido(_pantalla._bloques_aliados[i], true)
		if _pantalla._timeline != null:
			_pantalla._timeline.quitar(_pantalla._aliados[i])


# ¿Se le apaga ya a este bloque a 0? Si ya esta muerto en pantalla, o le quedan golpes por ver (entonces lo
# apaga la cola al aterrizar, via _apagar_diferido), si. Si no tiene ninguno, se espera a que lleguen.
func _toca_apagar(b: Dictionary, es_aliado: bool) -> bool:
	if bool(b.get("muerte_pintada", false)):
		return true
	if _pantalla._fx != null and _pantalla._fx.barras_fx.golpes_pendientes(b):
		b.erase("cero_desde")
		return true
	# Golpes en espera de turno (ver aplicar_impactos): su muerte viene en ellos, no se le apaga antes.
	if not _impactos_en_espera.is_empty():
		b.erase("cero_desde")
		b["fx_apagar"] = true   # y cuando aterricen, la cola lo apaga (CombatFX._TBarrasFx._soltar_apagado)
		b["fx_apagar_aliado"] = es_aliado
		return false
	var ahora: float = _pantalla.reloj_ms / 1000.0
	if not b.has("cero_desde"):
		b["cero_desde"] = ahora
		# Si su golpe llega en la espera, la cola lo apaga al aterrizar (CombatFX._TBarrasFx._soltar_apagado).
		b["fx_apagar"] = true
		b["fx_apagar_aliado"] = es_aliado
		return false
	return ahora - float(b["cero_desde"]) >= T_ESPERA_IMPACTOS


# En el ESPEJO las acciones no se resuelven aqui: se le mandan al anfitrion, que es quien lleva la
# pelea. Devuelve true si ya se ha enviado (y por tanto hay que salir sin hacer nada mas).
func _enviar_si_espejo(tipo: String) -> bool:
	if not _pantalla._espejo:
		return false
	_responder_al_anfitrion({"tipo": tipo, "obj": _pantalla._target_idx})
	return true


# LA UNICA PUERTA DE SALIDA de las respuestas del espejo. Todas pasan por aqui para que ninguna se
# olvide de dos cosas: sellar la respuesta con el numero de lo que me pidieron, y APUNTAR que ya
# conteste a ese numero. Lo segundo es lo que hace que un reenvio del anfitrion no me vuelva a poner
# los botones de un turno que ya jugue (ver turno_mio y _pet_seq).
func _responder_al_anfitrion(accion: Dictionary) -> void:
	accion["seq"] = _seq_espejo
	# EN EL MAPA, donde he dejado a mi personaje: sellado con la accion (ver turno_mapa.pos_para_red).
	# Se lee ANTES de _ocultar_cajas y del cambio de estado, que dan el turno por acabado.
	var pos: Array = _pantalla.turno_mapa.pos_para_red()
	if not pos.is_empty():
		accion["pos"] = pos
	preload("res://scripts/ui/tactico/registro_golpe.gd").elijo(_pantalla.turno_mapa, accion)
	_seq_contestada = _seq_espejo
	_pantalla.submenus._ocultar_cajas()
	_pantalla._state = _pantalla.State.ADVANCING
	_pantalla._traza_add("CONTESTO #%d '%s'" % [_seq_espejo, String(accion.get("tipo", "?"))])
	Net.peleas.enviar_accion(accion)
