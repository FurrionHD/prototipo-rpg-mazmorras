# ============================================================
#  combat_habilidades.gd  (tema de la pantalla de combate: combat.habilidades)
#  HABILIDADES DE ARMA en combate: el submenu del loadout, a quien van (enemigo, area, aliado), las
#  CARGAS que sueltas tu, la resolucion golpe a golpe y los estados que tiran. Lo demas, a _pantalla.
# ============================================================
extends RefCounted
# (22/11) los arboles de habilidades (ver scripts/core/mejoras.gd)
const Mejoras = preload("res://scripts/core/mejoras.gd")
const _PorNivel = preload("res://scripts/items/habilidad/habilidad_por_nivel.gd")

# La pantalla de la que es este tema: todo lo que no es del tema se le pide a ella. Tipada con su
# script para que Godot deduzca los tipos (los := sobre ella); los NOMBRES no los comprueba al compilar:
# de eso se encarga tools/verificar_pantalla.py.
const Pantalla = preload("res://scripts/ui/combat.gd")
var _pantalla: Pantalla = null

# LOS TEMAS (03/12): cada cosa en su archivo de scripts/ui/habilidades/. LO NUEVO VA EN SU TEMA, no aqui.
const _TMunicionHab = preload("res://scripts/ui/habilidades/municion_hab.gd")
var municion_hab: _TMunicionHab   # municion y unturas
const _TArbolGolpeHab = preload("res://scripts/ui/habilidades/arbol_golpe_hab.gd")
var arbol_golpe_hab: _TArbolGolpeHab   # el arbol al golpear
const _TGolpeHab = preload("res://scripts/ui/habilidades/golpe_hab.gd")
var golpe_hab: _TGolpeHab   # el golpe de la habilidad
const _TMazaHab = preload("res://scripts/ui/habilidades/maza_hab.gd")
var maza_hab: _TMazaHab   # maza
const _TAliadosHab = preload("res://scripts/ui/habilidades/aliados_hab.gd")
var aliados_hab: _TAliadosHab   # aliados y preparaciones
const _TEspadaLargaHab = preload("res://scripts/ui/habilidades/espada_larga_hab.gd")
var espada_larga_hab: _TEspadaLargaHab   # espada larga
const _TVacio = preload("res://scripts/fx/vacio/ataque_vacio.gd")
const _TEfectosSdf = preload("res://scripts/fx/efectos_sdf.gd")   # (27/12) el suelo roto con el elemento del arma   # (13/12) los ataques con el Vacío puesto
const _TEfectosHab = preload("res://scripts/ui/habilidades/efectos_hab.gd")
var efectos_hab: _TEfectosHab   # formas y efectos
# <<< FIN DE LOS TEMAS >>>
# El % de mana de la habilidad (AbilityData.mana_gain_pct) ya se cobro en este uso (va una vez, no por golpe).
var _mana_pct_cobrado := false


# (02/12) LAS TRES ARMAS GRANDES (martillo, hacha, mandoble): lo de sus arboles, aparte (ver combat_armas_grandes.gd).
const ArmasGrandes = preload("res://scripts/ui/combat_armas_grandes.gd")
var grandes = null
# (03/12) EL ARCO Y LA BALLESTA, igual (ver combat_tiro.gd).
const Tiro = preload("res://scripts/ui/combat_tiro.gd")
var tiro = null


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla
	efectos_hab = _TEfectosHab.new(pantalla)
	espada_larga_hab = _TEspadaLargaHab.new(pantalla)
	aliados_hab = _TAliadosHab.new(pantalla)
	maza_hab = _TMazaHab.new(pantalla)
	golpe_hab = _TGolpeHab.new(pantalla)
	arbol_golpe_hab = _TArbolGolpeHab.new(pantalla)
	municion_hab = _TMunicionHab.new(pantalla)
	grandes = ArmasGrandes.new(pantalla, self)
	tiro = Tiro.new(pantalla, self)


# ============================================================
#  HABILIDADES (KAN-57): submenu del loadout + resolucion
# ------------------------------------------------------------
func _accion_habilidad() -> void:
	_pantalla.submenus._ocultar_cajas()
	for c in _pantalla._ability_box.get_children():
		c.queue_free()
	# EN EL ORDEN DE LOS HUECOS, el que pusiste tu arrastrando en el gestor. Antes esto hacia un
	# sort_custom por coste de energia descendente y tiraba tu orden entero: daba igual donde
	# colocaras cada habilidad, en la pelea salian como quisiera el coste. Y el gestor tiene cuatro
	# huecos justamente para que el 1 sea el que tienes mas a mano.
	var abils: Array = _pantalla._player.abilities_combate.duplicate()
	# Hasta el ULTIMO hueco ocupado, no siempre los cuatro: los huecos de EN MEDIO se pintan vacios
	# (si no, el 3 se subiria al sitio del 2 y las posiciones dejarian de ser fijas), pero los que
	# sobran AL FINAL no se pintan, que serian botones muertos colgando.
	var ultimo: int = -1
	for i in abils.size():
		if abils[i] != null:
			ultimo = i
	var celdas: int = ultimo + 1
	var grid := _pantalla.submenus._rejilla_submenu(_pantalla._ability_box)
	for i in celdas:
		var ab = abils[i]
		if ab == null:
			# Un hueco que dejaste vacio a proposito. Ocupa su sitio y no hace nada.
			var vacio := Button.new()
			vacio.text = "—"
			vacio.disabled = true
			vacio.tooltip_text = "Hueco %d, sin habilidad puesta" % (i + 1)
			_pantalla.submenus._celda_submenu(vacio)
			grid.add_child(vacio)
			continue
		# CARGAR (arco y ballesta): su propio boton, que abre la lista de municion de la bolsa.
		if ab.cargar_municion > 0:
			grid.add_child(municion_hab._boton_cargar(ab))
			continue
		if ab.untar:
			grid.add_child(municion_hab._boton_untar(ab))
			continue
		var tras_prep: bool = not _pantalla._preps_turno.is_empty()
		var manos: int = _pantalla._player.ability_manos(ab)
		var es_conv: bool = ab.energia_a_mana > 0.0   # Canalizar: gasta toda la energia
		var coste: float = _pantalla._player.current_energy if es_conv else _pantalla._player.coste_hab(ab, manos)
		var cd_left: int = _pantalla._player.ability_cd_left(ab)
		var b := TooltipButton.new()
		var cd_txt := "  ⏳%d" % cd_left if cd_left > 0 else ""
		var costo_txt := ("toda la energía → %.1f de maná" % (coste / ab.energia_a_mana)) if es_conv else ("%.0f energía" % coste)
		# A media anchura no cabe todo: en el boton van el nombre, el coste y el cooldown (que es
		# lo que decide si puedes pulsarlo AHORA), y las cargas de Foco se quedan para el tooltip.
		var foco_txt := "  🔮%d cargas" % ab.foco_cargas if ab.foco_cargas > 0 else ""
		b.text = "%s  (%s)%s" % [ab.nombre, costo_txt, cd_txt]
		# Tooltip: datos DERIVADos de los campos (resumen) + el sabor de la descripcion.
		b.tooltip_text = foco_txt.strip_edges() + "\n" + ab.resumen(manos, false, _pantalla._player, municion_hab._tier_arma_activa()) if foco_txt != "" else ab.resumen(manos, false, _pantalla._player, municion_hab._tier_arma_activa())
		if ab.descripcion != "":
			b.tooltip_text += "\n\n" + ab.descripcion
		if tras_prep:
			b.disabled = true
			b.tooltip_text = "⛔ Ya te has preparado este turno: solo la otra preparación\n\n%s" % b.tooltip_text
		elif cd_left > 0:
			b.disabled = true
			b.tooltip_text = "⛔ Se recarga en %d turno%s\n\n%s" % [cd_left, "" if cd_left == 1 else "s", b.tooltip_text]
		elif ab.foco_cargas > 0 and _pantalla._player.foco_cargas > 0:
			b.disabled = true
			b.tooltip_text = "⛔ Aún te quedan %d cargas de Foco arcano: gástalas antes\n\n%s" % [_pantalla._player.foco_cargas, b.tooltip_text]
		elif es_conv and _pantalla._player.current_energy < ab.energia_a_mana:
			b.disabled = true
			b.tooltip_text = "⛔ Necesitas al menos %.0f de energía\n\n%s" % [ab.energia_a_mana, b.tooltip_text]
		elif not es_conv and not _pantalla._player.has_energy(coste):
			b.disabled = true
			b.tooltip_text = "⛔ Sin energía suficiente\n\n%s" % b.tooltip_text
		elif ab.excluye_al_lanzador() and aliados_hab._aliados_hab(ab).is_empty():
			b.disabled = true
			b.tooltip_text = "⛔ No tienes a nadie más a quien cubrir\n\n%s" % b.tooltip_text
		# Las que caen sobre un aliado preguntan A QUIEN antes de resolverse, igual que un Filo.
		# EN EL MAPA, las que ya estan hechas se APUNTAN antes de salir (ver turno_mapa.apuntado.apuntar). Tambien las de
		# un aliado (Escolta, Muro): se le apunta en el suelo en vez de elegirlo en una lista.
		if _pantalla.turno_mapa.formas_golpe.usa_huella(ab):
			b.pressed.connect(_pantalla.turno_mapa.apuntado.apuntar.bind(ab))
		elif ab.objetivo_aliado == AbilityData.Objetivo.ALIADO:
			b.pressed.connect(aliados_hab._elegir_aliado_habilidad.bind(ab))
		else:
			b.pressed.connect(_usar_habilidad.bind(ab))
		_pantalla.submenus._celda_submenu(b)
		grid.add_child(b)
	_pantalla.submenus._cerrar_submenu(_pantalla._ability_box, celdas, _pantalla.turno_jugador._mostrar_acciones)
	_pantalla.submenus._ocultar_log()   # el submenu ocupa el sitio del historial


# (09/11) LA RESPUESTA DEL ENEMIGO EN GUARDIA (tu personaje florecido) a tu habilidad: UNA por accion y por enemigo, como
# la tuya a las suyas (si no, seis golpes contra una rodela serian seis ripostes). Se dice en el registro aparte.
var _ya_respondieron: Array = []

# (25/11) EL ARBOL DEL ESTOQUE, acabados los golpes: 'entraron' = a los que les entro algun golpe.
var _obj_principal_hab: Combatant = null


# Las bajas y el ultimo golpe de la habilidad EN CURSO (los pone _usar_habilidad antes de los golpes).
var _bajas_hab: int = 0
var _ultimo_golpe_hab: int = -1
# (26/11, Avance cubierto) a quien le entro ya el golpe de escudo (Abrirle la guardia) y lo que corriste de la carga, de 0 a 1
# (Peso de la carrera). Los pone a cero _usar_habilidad antes de los golpes.
var _abiertos_escudo: Dictionary = {}
var _tocados_hab: Dictionary = {}   # (27/11) CORTE EN CRUZ: cuantos golpes de esta habilidad le entraron a cada uno
var _aturdio_hab: bool = false      # (01/12, la maza) esta habilidad ha dejado Aturdido a alguien (¡Ahora!, Mango y a otro)
var _extra_uso: float = 0.0   # (27/11) INERCIA / LECCION MARCIAL: lo que trae ESTE uso de lo que se guardo
var _anima_cobrado: bool = false   # (27/11) GOLPE QUE ANIMA: una vez por uso
var _atraveso: bool = false   # (27/11) ATRAVESAR (Media espada): uno mas, una vez por uso
var _grito_hecho: bool = false   # (27/11) GRITO DE VICTORIA: una vez por uso
var _carrera_hab: float = 0.0
# Los criticos de la ultima habilidad (lo miran las pruebas: tools/prueba_avance_cubierto).
var criticos_ultima: int = 0


# LOS TUYOS QUE PILLO LA HUELLA de la habilidad en curso (AbilityData.forma_a_aliados), o null fuera del
# mapa / en las que no van a los tuyos. Lo leen los buffs de grupo: en el mapa, solo a los de dentro.
var _aliados_mapa = null


func _usar_habilidad(ab: AbilityData, soltando: bool = false) -> void:
	_ya_respondieron.clear()
	_mana_pct_cobrado = false
	# EL ALIADO ELEGIDO SOLO VALE PARA LAS DE UN ALIADO (26/09, fallo suyo): se quedaba guardado de la ultima
	# (una Egida, un Purificar...) y el Velo umbrio, que es sobre ti, se lo echaba a ese.
	if ab != null and ab.objetivo_aliado != AbilityData.Objetivo.ALIADO:
		_pantalla._hab_aliado = null
	# En el espejo se elige, pero resuelve el anfitrion: le viaja QUE habilidad (por su ruta) y
	# contra quien. El la busca en el loadout de mi personaje, que es el mismo que tiene el.
	if _pantalla._espejo and ab != null:
		# Y A QUIEN, si es de aliado: como la magia, por indice en _aliados. No viajaba, y el anfitrion
		# resolvia el Muro del que se unia siempre sobre si mismo.
		var ia_h: int = -1
		if ab.objetivo_aliado == AbilityData.Objetivo.ALIADO and _pantalla._hab_aliado != null:
			ia_h = _pantalla._aliados.find(_pantalla._hab_aliado)
		var resp: Dictionary = {"tipo": "habilidad", "ruta": ab.resource_path, "obj": _pantalla._target_idx,
			"aliado": ia_h}
		# EN EL MAPA, a donde la apunte: sellado con la accion (ver turno_mapa.ataque_enemigo.anotar_apunte).
		if _pantalla.turno_mapa.formas_golpe.usa_huella(ab):
			resp["apunte"] = _pantalla.turno_mapa.apuntado.apunte_para_red()
		_pantalla.espejo.volcado_red._responder_al_anfitrion(resp)
		return
	# OBJETIVO capturado UNA vez, al principio de la accion. No se vuelve a preguntar por el
	# dentro del bucle de golpes a proposito: si el objetivo cae al tercer tajo de una habilidad
	# de cinco, los dos que quedan tienen que caer en el vacio, no saltar solos al siguiente
	# enemigo. Una accion = un objetivo, el que elegiste al lanzarla.
	var obj: Combatant = _pantalla._objetivo()
	# EN EL MAPA, las ya hechas pegan a quien toque su HUELLA, no a los vecinos de la fila: el conjunto
	# y la escala de cada uno salen de la geometria del mapa, y todo lo de abajo (golpes, criticos,
	# efectos, log) es el de siempre. El "principal" es el mas cercano al centro. Vacio = al suelo.
	# (27/11) LA FORMA DEL BUEY: desde la Guardia del buey, esta habilidad sale en su otra forma (la que se paga y se usa). La
	# de la ficha (ab_cd) es la que entra en espera y suma dominio.
	var ab_cd: AbilityData = ab
	# (tambien al soltar una retrasada o una carga: si la postura sigue ahi, sale en su forma; la que ya lo es, no otra vez)
	if not ab.has_meta(&"del_buey"):
		var fb: AbilityData = espada_larga_hab.forma_del_buey(_pantalla._player, ab)
		if fb != null:
			ab = fb
	if not soltando:
		tiro.fijar_quieto(_pantalla._player)   # (03/12) PLANTADO: se ha movido o no, desde aqui hasta su siguiente turno
	var en_mapa: bool = _pantalla.turno_mapa.formas_golpe.usa_huella(ab)
	var reparto_mapa: Array = []
	# Manos que aportan ESTA habilidad (dual solo si son 2: daga+daga, no daga+estoque).
	var idxs: Array = _pantalla._player.ability_hand_indices(ab)
	var manos: int = maxi(1, idxs.size())
	var es_conversion: bool = ab.energia_a_mana > 0.0   # Canalizar: gasta TODA la energia
	var coste: float = _pantalla._player.current_energy if es_conversion else _pantalla._player.coste_hab(ab, manos)
	# Al SOLTAR una carga no se valida ni se cobra: ya se hizo al empezarla, y volver a exigir
	# energia aqui te dejaria la habilidad a medias por haberte quedado seco entre medias.
	if not soltando:
		# Fuera de turno = ni es una eleccion ni hay turno que gastar (un click perdido, un eco de la
		# interfaz): se ignora y ya. Es el UNICO caso que sale por un return seco, ver abajo.
		if _pantalla._state != _pantalla.State.WAITING_PLAYER:
			return
		# LA HABILIDAD NO SE PUEDE LANZAR (en cooldown, con cargas de Foco pendientes, sin energia).
		# En local no llegas aqui: el boton sale deshabilitado. Pero una eleccion REMOTA se valida en
		# esta maquina, y su pantalla puede estar mintiendole (era el caso del dual perdido: el espejo
		# le ponia Rafaga a 48 EN, la pulsaba con 50 y aqui costaba 70). Un return seco dejaba la
		# pelea COLGADA PARA TODOS: _aplicar_accion_remota ya hizo _fin_de_espera, asi que nadie
		# vuelve a pedirle el turno y el estado se queda en WAITING_PLAYER para siempre.
		# Se cae a basico, igual que cuando la habilidad ya no esta en su loadout: no se pierde el turno.
		#
		# Y DICE POR QUE. Antes solo imprimia "no puede lanzarla": desde el mando eso es un basico que
		# sale de la nada, indistinguible de un bug de la interfaz, y asi se pierde una tarde buscando
		# el fallo donde no esta. El motivo es lo que delata cual de las tres puertas se cerro y, si es
		# una pantalla que miente, en que campo.
		var motivo: String = ""
		if not _pantalla._player.ability_ready(ab):
			var cd: int = _pantalla._player.ability_cd_left(ab)
			motivo = "aún se está recargando (%d turno%s)" % [cd, "" if cd == 1 else "s"]
		elif ab.foco_cargas > 0 and _pantalla._player.foco_cargas > 0:
			motivo = "aún le quedan %d cargas de Foco por gastar" % _pantalla._player.foco_cargas
		elif es_conversion:
			if _pantalla._player.current_energy < ab.energia_a_mana:
				motivo = "necesita %.0f de energía y tiene %.0f" % [ab.energia_a_mana, _pantalla._player.current_energy]
		elif not _pantalla._player.has_energy(coste):
			motivo = "necesita %.0f de energía y tiene %.0f" % [coste, _pantalla._player.current_energy]
		if motivo != "":
			print("[habilidad] %s no puede lanzar %s (%s): ataca de basico" % [
				_pantalla._player.nombre, ab.nombre, motivo])
			_pantalla._set_log("%s no puede usar %s: %s. Hace un ataque básico." % [_pantalla._player.nombre, ab.nombre, motivo])
			_pantalla.acciones._accion_atacar()
			return
		# ATAQUE DE CARGA: si la habilidad tarda turnos en soltarse, este turno se va en ANUNCIARLA.
		# Va DESPUES de cobrar la energia y ANTES de resolver nada: te comprometes al empezar.
		# El campo existia desde siempre (AbilityData.carga_turnos) y la ficha lo prometia, pero solo
		# lo implementaba la rama ENEMIGA: las del jugador se disparaban al instante. Ver
		# _enemy_begin_charge.
		#
		# LAS DOS RAMAS YA NO SON ESPEJO, y es a proposito: la del BICHO sigue resolviendose sola al
		# llegar su turno (_enemy_turn), y la del JUGADOR pide la orden a su dueño con un boton
		# "Soltar X" para que elija objetivo (ver _pedir_soltar_carga). Antes se disparaba sola con el
		# _target_idx de la pantalla, que en multi era el ultimo clic del anfitrion.
		# EL RETRASO (06/10, CombatPantalla.RETRASO_HABILIDAD): se paga YA (energia, cooldown) y el sitio se elige YA,
		# pero sale cuando vuelva a llegar a la barra. Tambien las de carga: su carga empieza al llegar.
		if _pantalla.retrasa(ab):
			_pantalla._player.spend_energy(coste)
			_pantalla._player.descuento_hab = 0.0   # (25/11) Encadenar: se gasta al pagar
			_pantalla._player.start_cooldown(ab_cd)
			espada_larga_hab._sumar_dominio(ab_cd)
			# La conversion (Canalizar) funde la energia al comprometerse: el maná, ahora (al salir ya no hay coste).
			if es_conversion and coste > 0.0:
				_pantalla._player.regen_mana(coste / ab.energia_a_mana)
			if en_mapa:
				_pantalla.turno_mapa.ataque_enemigo.guardar_carga(_pantalla._player, ab)
			aliados_hab._empezar_retraso_jugador(ab)
			return
		if ab.carga_turnos > 0 and not ArmasGrandes.sale_sin_cargar(_pantalla._player, ab):
			_pantalla._player.spend_energy(coste)
			_pantalla._player.descuento_hab = 0.0   # (25/11) Encadenar: se gasta al pagar
			_pantalla._player.start_cooldown(ab_cd)
			espada_larga_hab._sumar_dominio(ab_cd)
			# En el mapa el sitio se elige AL EMPEZAR y se queda: al soltarla cae ahi.
			if en_mapa:
				_pantalla.turno_mapa.ataque_enemigo.guardar_carga(_pantalla._player, ab)
			aliados_hab._empezar_carga_jugador(ab)
			return
		_pantalla._player.spend_energy(coste)
		_pantalla._player.descuento_hab = 0.0   # (25/11) Encadenar: se gasta al pagar
		_pantalla._player.start_cooldown(ab_cd)   # entra en cooldown (si la habilidad tiene)
		espada_larga_hab._sumar_dominio(ab_cd)
	# LA MUNICION: se gasta al SOLTARLA (el Disparo cargado, al soltar la carga, no al empezarla).
	municion_hab._preparar_municion_hab(ab)
	# Maná recuperado: FIJO (mana_gain) + por CONVERSION de toda la energia (energia_a_mana).
	# Al SOLTAR una carga la conversion NO paga otra vez: la energia se fundio al empezarla, y aqui
	# 'coste' vale lo que tengas AHORA. Sin este guardia, una habilidad de conversion con carga te
	# daria maná gratis por energia que ya no gastas.
	_aliados_mapa = null
	_carrera_hab = 0.0
	_abiertos_escudo.clear()
	_tocados_hab.clear()   # (27/11) Corte en cruz: a quien le entro ya un golpe de esta
	_aturdio_hab = false
	_anima_cobrado = false
	_atraveso = false
	_grito_hecho = false
	# (27/11) INERCIA y LECCION MARCIAL: lo guardado para el siguiente ataque, a este uso (y se gasta).
	var ruta_l: String = Mejoras.ruta_base(ab_cd)
	_extra_uso = _pantalla._player.extra_siguiente + float(_pantalla._player.extra_proxima_hab.get(ruta_l, 0.0))
	_pantalla._player.extra_siguiente = 0.0
	_pantalla._player.extra_proxima_hab.erase(ruta_l)
	# (27/11) TODO EL PESO (Tajo pesado, dos manos): gasta hasta esa parte MAS de su coste si le sobra; el daño sube igual.
	if ab.todo_el_peso > 0.0 and ab.coste_energia > 0.0:
		var de_mas: float = minf(_pantalla._player.current_energy, ab.todo_el_peso * ab.coste_energia)
		if de_mas > 0.0:
			_pantalla._player.spend_energy(de_mas)
			_extra_uso += de_mas / ab.coste_energia
			_pantalla._player.apply_status(StatusEffects.Id.SEGUNDO_ALIENTO, 2)
			print("[habilidad] %s echa todo el peso: %.0f de energia mas, +%d %%" % [_pantalla._player.nombre, de_mas,
				roundi(de_mas / ab.coste_energia * 100.0)])
	var reparto_escudo: Array = []   # a quien le cae el escudazo, si tiene huella propia (Guardia rota)
	var pre_tiro: Array = []
	if en_mapa:
		reparto_mapa = _pantalla.turno_mapa.formas_golpe.reparto_habilidad(ab, _pantalla._player)
		reparto_escudo = _pantalla.turno_mapa.formas_golpe.reparto_escudazo(ab, _pantalla._player)
		# LAS DE LOS TUYOS (Voz de mando, Cobertura, Voto, Escolta, Muro): a quien pillo la huella. La de UN
		# aliado se queda con el mas cercano al centro; sin nadie, con nadie (no se cae al que la lanza).
		if ab.forma_a_aliados:
			_aliados_mapa = _pantalla.turno_mapa.formas_golpe.aliados_de_huella(ab, _pantalla._player)
			if ab.objetivo_aliado == AbilityData.Objetivo.ALIADO:
				_pantalla._hab_aliado = null if _aliados_mapa.is_empty() else _aliados_mapa[0]
		# A LA ESPALDA (Oportunista): uno solo, el mas cercano al centro, y apareces detras de el. El
		# salto se pide ANTES de sus golpes, que es el orden en que viaja al espejo.
		if ab.salto_espalda and reparto_mapa.size() > 1:
			reparto_mapa = reparto_mapa.slice(0, 1)
		if not reparto_mapa.is_empty():
			obj = reparto_mapa[0]["c"]
			if ab.salto_espalda:
				_pantalla.turno_mapa.deslices.pedir_salto(_pantalla._player, obj, _pantalla._player)
		# SIN NADIE, SE LANZA IGUAL (29/10, el jefe: "aunque el enemigo muera el personaje se lanzara a su sitio"): al
		# sitio que apuntaste, con el mismo salto.
		elif ab.salto_espalda:
			_pantalla.turno_mapa.deslices.pedir_salto_al_sitio(_pantalla._player,
				_pantalla.turno_mapa.formas_golpe.forma_de(ab, _pantalla._player, _pantalla.turno_mapa.apunte).centro)
		# (03/12) EL ARCO Y LA BALLESTA: como esta cada uno ANTES de que te muevas (a que distancia, quien tienes pegado...)
		pre_tiro = tiro.antes(ab, _pantalla._player, reparto_mapa)
		# EL PASO (Paso ligero) y EL AVANCE (Danza de acero): te mueves, antes o despues de pegar. Se pide
		# ANTES de los golpes, que es el orden en que viaja al espejo (como el salto).
		if ab.paso or ab.avance:
			_pantalla.turno_mapa.deslices.pedir_movimiento(ab, _pantalla._player,
				0 if reparto_mapa.is_empty() else ab.num_golpes(manos, reparto_mapa.size()))
		# (24/11) ENTRAR BAILANDO (Rafaga): te acercas antes de pegar. ESCABULLIRSE (Desaparecer): te vas al sitio del
		# segundo clic cuando acaban los golpes. Tambien antes de los golpes, por el orden en que viajan al espejo.
		if ab.acercarse > 0.0:
			_pantalla.turno_mapa.deslices.pedir_acercarse(ab, _pantalla._player,
				0 if reparto_mapa.is_empty() else ab.num_golpes(manos, reparto_mapa.size()))
		if ab.se_mueve > 0.0:
			_pantalla.turno_mapa.deslices.pedir_escabullirse(ab, _pantalla._player,
				0 if reparto_mapa.is_empty() else ab.num_golpes(manos, reparto_mapa.size()))
		# LA CARGA (Embestida): corres hasta el primero que pilla, y le pegas al llegar.
		if ab.carga:
			_carrera_hab = _pantalla.turno_mapa.deslices.carrera_de_carga(ab, _pantalla._player,
				null if reparto_mapa.is_empty() else reparto_mapa[0]["c"])
			_pantalla.turno_mapa.deslices.pedir_carga(ab, _pantalla._player,
				null if reparto_mapa.is_empty() else reparto_mapa[0]["c"],
				0 if reparto_mapa.is_empty() else ab.num_golpes(manos, reparto_mapa.size()))
		# EL SUELO QUE SE ROMPE: desde aqui cada golpe que se encole llega cuando la rotura alcanza a
		# su victima (ver efectos.fijar_suelo). Se quita al acabar los golpes, mas abajo.
		if ab.suelo_roto >= 0:
			var f_suelo = _pantalla.turno_mapa.formas_golpe.forma_de(ab, _pantalla._player, _pantalla.turno_mapa.apunte)
			# La ESTELA no cae en la huella: sale del que golpea hacia donde golpea (un cono sin abrir).
			if ab.suelo_roto == SueloRoto.Tipo.ESTELA:
				var pies: Vector2 = _pantalla.turno_mapa.pies_de(_pantalla._player)
				f_suelo = CombatFormas.cono(pies, f_suelo.centro - pies, EstelaGolpe.RADIO, 0.0)
			# Con dos armas, su variante de dos manos si la tiene (la maza: SueloRoto.con_manos).
			var sem_suelo: int = (randi() & 0x3FFFFFFF) | 1
			# (27/12) con los personajes nuevos, el suelo roto con el elemento de su arma (efectos_sdf.gd); si no, el Vacio de siempre
			_pantalla.efectos.fijar_suelo(_TEfectosSdf.disfrazar_suelo(SueloRoto.con_manos(ab.suelo_roto, manos), _pantalla._player)
				if JugadorSprites.CapasSdf.hay() else _TVacio.disfrazar(SueloRoto.con_manos(ab.suelo_roto, manos), _pantalla._player,
				_pantalla.efectos._estilo_de_habilidad(ab, _pantalla._player), maxi(ab.golpes_max, ab.golpes_dual_max if manos >= 2 else 1)), f_suelo, sem_suelo, ab.forma_nucleo)
			# EL FILO DE AIRE (05/11): el mismo efecto, alargado y de viento, detras (lo aprobo el jefe en la lamina).
			var p_f: Combatant = _pantalla._player
			if p_f.runa_filo_dano > 0.0 and ab.dano_mult > 0.0 and not ab.es_magico:
				var f_v = efectos_hab.forma_alargada(f_suelo, p_f)
				if f_v != null:
					_pantalla.efectos.fijar_suelo_viento(SueloRoto.con_manos(ab.suelo_roto, manos), f_v, sem_suelo)
	# (02/12) LAS ARMAS GRANDES antes de pegar: Sacrificio, Descargar el impulso, Acierto para la siguiente...
	var pre_grandes: Array = grandes.antes_de_golpes(ab, _pantalla._player, reparto_mapa)
	if not en_mapa:
		pre_tiro = tiro.antes(ab, _pantalla._player, reparto_mapa)
	pre_grandes += pre_tiro
	var mana_ganado: float = ab.mana_gain
	if es_conversion and not soltando:
		mana_ganado += coste / ab.energia_a_mana
	if mana_ganado > 0.0:
		_pantalla._player.regen_mana(mana_ganado)
	var mana_txt := "  +%.1f de maná" % mana_ganado if mana_ganado > 0.0 else ""
	# Al soltar una carga el coste ya se pago hace dos turnos: decir "76 EN" aqui haria pensar que se
	# cobra dos veces cuando se lea el log buscando por que alguien se queda sin energia.
	print("[habilidad] %s usa %s  (%s, %s%s)" % [
		_pantalla._player.nombre, ab.nombre, ("dual" if manos >= 2 else "1 mano"),
		"carga soltada, ya pagada" if soltando else "%.0f de energía" % coste, mana_txt])
	var total: float = 0.0
	var total_imbue: float = 0.0   # cuanto del total lo ha puesto la imbuicion (va DENTRO de 'total')
	var mult_imbue: float = 1.0
	var golpes: int = 0
	var estados_log: Array = pre_grandes.duplicate()
	var tocados: Array = [obj]      # todos los enemigos alcanzados: se rematan AL FINAL, de una vez
	# LOG: el RASTRO (un token por golpe, en orden: "4.21" / "falla" / "💥9.80") y el REPARTO
	# (Combatant -> daño acumulado). Antes el desglose golpe a golpe solo iba a la consola y en
	# pantalla salia un "0 de daño (2 golpes)" que no explicaba nada.
	var rastro: Array = []
	var dano_por_obj: Dictionary = {}
	# ¿Alguno de los golpes fue CRITICO? Se declara AQUI FUERA, y no dentro del bloque de golpes,
	# porque lo necesita la tirada de efectos, que ahora vive fuera (ver el bloque de EFECTOS mas
	# abajo). Sin golpes se queda en false, que es lo correcto: una habilidad que no pega no critea.
	var hubo_critico: bool = false
	var criticos_hab: int = 0                  # (25/11) Respiracion: cuantos golpes han criteado
	var ultimo_golpeado: Combatant = null      # (25/11) Herida en cruz: el ultimo al que le entro un golpe
	# GOLPES de daño (rango aleatorio; cada tajo con su ESQUIVA y CRITICO propios). Si
	# efectos_por_golpe, cada tajo que acierta tira los efectos (sangrado 40%/hit).
	# Las de UTILIDAD PURA (dano_mult 0, p.ej. Canalizar) NO golpean.
	if ab.dano_mult > 0.0:
		# Flurries: más golpes cuantos más enemigos. En el mapa cuentan los que pilla la HUELLA, no todos
		# los de la pelea (la Ráfaga en medio de un grupo; el Desaparecer, una puñalada a cada uno).
		var n_enemigos: int = reparto_mapa.size() if en_mapa and not reparto_mapa.is_empty() \
			else _pantalla._vivos().size()
		golpes = ab.num_golpes(manos, n_enemigos)
		# (25/11) ACOSO: con uno solo en la huella, golpes de mas. NINGUNO SE LIBRA: uno por lo menos a cada uno.
		var golpes_base: int = golpes
		if ab.golpes_si_uno > 0 and n_enemigos == 1:
			golpes += ab.golpes_si_uno
		if ab.golpe_a_cada_uno and en_mapa:
			golpes = maxi(golpes, reparto_mapa.size())
		_obj_principal_hab = obj
		_bajas_hab = 0
		_ultimo_golpe_hab = golpes - 1
		# PLAN de golpes: mano y multiplicador de cada uno. Intercala las manos del dual (der, izq,
		# der, izq) y, en arma+escudo, alterna arma (fuerte) / escudo (flojo). Ver ab.plan_golpes.
		var plan: Array = ab.plan_golpes(golpes, manos)
		var conecto: int = 0
		# Aciertos POR OBJETIVO (combatiente -> nº de golpes que le entraron). El contador de arriba
		# es el total contra TODOS y no vale para decidir a quien se le aplican los efectos: ver el
		# bloque de efectos no-por-golpe al final del bucle.
		var conecto_por_obj: Dictionary = {}
		# Los que se han comido un ESCUDAZO que entra (solo cuenta con huella de escudo propia, ver abajo).
		var conecto_escudo: Dictionary = {}
		# FRACCION DE DAÑO que ha encajado cada objetivo (1.0 el principal, menos los secundarios de
		# un area). De aqui sale la probabilidad de que les prenda el estado: quien se come el 40%
		# del golpe tiene el 40% de la tirada. Derivarlo del daño y no de un campo aparte hace que
		# al tocar area_secundario / area_falloff esto se ajuste solo.
		var escala_por_obj: Dictionary = {}
		var mana_ganado_golpes: float = 0.0
		# Objetivos del ÁREA (el principal siempre el primero). En single-target = [obj].
		var objetivos: Array[Combatant] = municion_hab._objetivos_hab(ab, obj)
		tocados = []
		for i in golpes:
			# La mano activa alterna con el dual (daga+daga); con una sola arma, siempre la misma.
			var m_golpe: float = float(plan[i]["mult"])
			if i >= golpes_base and ab.golpes_si_uno > 0 and n_enemigos == 1:
				m_golpe *= ab.golpes_si_uno_mult   # (03/12) Todas para ti / Los tres al mismo: los de mas, flojos
			_pantalla._player.set_active_hand(idxs[mini(int(plan[i]["hand"]), idxs.size() - 1)])
			var golpe_res: Array = []   # resultados de ESTE golpe (varios si es área)
			# -1 = la huella del mapa: cada uno con la escala de la zona en la que cae.
			match -1 if en_mapa else ab.area_modo:
				-1:
					var de_este_golpe: Array = reparto_mapa
					# EL ESCUDAZO CON HUELLA PROPIA (Guardia rota): los golpes de escudo van a su linea.
					if ab.forma_escudo_largo > 0.0 and ab.golpe_es_de_escudo(i):
						de_este_golpe = reparto_escudo
					# REPARTIDOS (la Carniceria): este golpe es para UNO de los vivos, por turnos. El
					# orden de reparto_mapa es el mismo en todas las maquinas.
					if ab.forma_reparte:
						var vivos_h: Array = reparto_mapa.filter(func(o): return (o["c"] as Combatant).is_alive())
						# EN EL AVANCE (Danza de acero) van EN ORDEN, los de cada uno seguidos: se los das
						# al pasar a su lado, no volviendo atras. Del reparto ENTERO (no de los vivos), para
						# que un muerto a mitad no cambie a quien le toca cada golpe de los que quedan.
						# (Sin nadie en su recorrido, nadie: antes el indice salia -1 y la habilidad petaba a medias, 29/10.)
						if ab.avance and reparto_mapa.is_empty():
							de_este_golpe = []
						elif ab.avance:
							var suyo: Dictionary = reparto_mapa[mini(i * reparto_mapa.size() / maxi(golpes, 1),
								reparto_mapa.size() - 1)]
							de_este_golpe = [suyo] if (suyo["c"] as Combatant).is_alive() else []
						else:
							de_este_golpe = [] if vivos_h.is_empty() else [vivos_h[i % vivos_h.size()]]
					for o in de_este_golpe:
						var tm: Combatant = o["c"]
						if not tm.is_alive():
							continue
						var esc_m: float = grandes.escala_corte(ab, float(o["escala"]))   # (02/12) Corte que sigue
						golpe_res.append(golpe_hab._resolver_golpe_hab(ab, tm, i, manos, esc_m,
							"" if tm == obj else " (%s)" % tm.nombre, m_golpe))
						escala_por_obj[tm] = maxf(float(escala_por_obj.get(tm, 0.0)), esc_m)
						if tm not in tocados: tocados.append(tm)
					# (03/12) NO SE PARA (Disparo cargado): si tumba al que se la come, sigue ENTERA al de detras, y asi.
					if ab.sigue_si_mata:
						while not golpe_res.is_empty() and not (golpe_res.back().c as Combatant).is_alive():
							var sig_l: Combatant = espada_larga_hab._siguiente_en_linea(ab, golpe_res.back().c)
							if sig_l == null:
								break
							golpe_res.append(golpe_hab._resolver_golpe_hab(ab, sig_l, i, manos, 1.0, " (no se para: %s)" % sig_l.nombre, m_golpe))
							if sig_l not in tocados: tocados.append(sig_l)
					# (26/11, espada corta) REMATE EN CRUZ: si el ultimo golpe ha tumbado a alguien, otro al mas cercano a tu alcance.
					if ab.golpe_si_mata_ultimo and i == golpes - 1 and golpe_res.any(func(rr): return not (rr.c as Combatant).is_alive()):
						var cerca_c: Combatant = null
						var d_c: float = INF
						# a tiro de la PROPIA habilidad (el cono del Doble tajo llega a 69 px; el basico, a unos 19)
						var tiro: float = ab.forma_radio if ab.forma_radio > 0.0 else _pantalla.turno_mapa.alcance_de(_pantalla._player)
						for e2 in _pantalla._vivos():
							var dd2: float = _pantalla.turno_mapa.hueco_entre(_pantalla._player, e2)
							if dd2 > tiro:
								continue
							if dd2 < d_c:
								d_c = dd2
								cerca_c = e2
						if cerca_c != null:
							golpe_res.append(golpe_hab._resolver_golpe_hab(ab, cerca_c, i, manos, 1.0, " (remate en cruz: %s)" % cerca_c.nombre, m_golpe))
							if cerca_c not in tocados: tocados.append(cerca_c)
				AbilityData.AreaModo.SPLASH:
					# Principal al 100%, cada secundario x el % que toca (baja con la multitud si la
					# habilidad tiene decay). El total CRECE con cada enemigo tocado.
					var n_vivos_s: int = 0
					for t in objetivos:
						if t.is_alive(): n_vivos_s += 1
					var esc_sec: float = ab.secundario_para(n_vivos_s)
					for t in objetivos:
						if not t.is_alive():
							continue
						var esc: float = 1.0 if t == obj else esc_sec
						var etq: String = "" if t == obj else " (%s)" % t.nombre
						golpe_res.append(golpe_hab._resolver_golpe_hab(ab, t, i, manos, esc, etq, m_golpe))
						escala_por_obj[t] = maxf(float(escala_por_obj.get(t, 0.0)), esc)
						if t not in tocados: tocados.append(t)
				AbilityData.AreaModo.BARRIDO:
					# Todos reciben el golpe, pero x falloff^(n-1) con n = vivos alcanzados EN ESTE
					# golpe (se recalcula): si uno cae, n baja y el resto pega más fuerte.
					var vivos_alc: Array = objetivos.filter(func(c): return c.is_alive())
					var n: int = vivos_alc.size()
					var esc_b: float = pow(ab.area_falloff, maxi(0, n - 1))
					for t in vivos_alc:
						var etq2: String = "" if t == obj else " (%s)" % t.nombre
						golpe_res.append(golpe_hab._resolver_golpe_hab(ab, t, i, manos, esc_b, etq2, m_golpe))
						escala_por_obj[t] = maxf(float(escala_por_obj.get(t, 0.0)), esc_b)
						if t not in tocados: tocados.append(t)
				_:
					# SIN área. Un objetivo; si cae y la habilidad REDIRIGE, salta al siguiente vivo.
					var actual: Combatant = obj
					if not actual.is_alive() and ab.redirige_al_morir:
						actual = municion_hab._siguiente_vivo(actual)
					if actual == null or not actual.is_alive():
						break   # nadie a quien pegar: los golpes que quedan se pierden
					golpe_res.append(golpe_hab._resolver_golpe_hab(ab, actual, i, manos, 1.0,
						"" if actual == obj else " (%s)" % actual.nombre, m_golpe))
					if actual not in tocados: tocados.append(actual)
			# Acumular y loguear los golpes resueltos, en orden.
			for r in golpe_res:
				total += r.dmg
				total_imbue += r.imbue
				if r.dmg > 0.0:
					mult_imbue = r.mult_imbue
				if r.conecto:
					conecto += 1
					# Y POR OBJETIVO, que es lo que decide luego a quien se le tiran los efectos: el
					# contador de arriba suma los aciertos contra CUALQUIERA, asi que no sirve para
					# saber si a ESTE le llego algo. Ver el bloque de efectos no-por-golpe.
					conecto_por_obj[r.c] = int(conecto_por_obj.get(r.c, 0)) + 1
					if ab.golpe_es_de_escudo(r.get("i", 0)):
						conecto_escudo[r.c] = true
				if r.crit:
					hubo_critico = true
					criticos_hab += 1
				if r.conecto:
					ultimo_golpeado = r.c
				mana_ganado_golpes += r.mana
				estados_log += r.estados
				# Token de ESTE golpe para el rastro del log (con su objetivo: si la habilidad toca a
				# varios, al final se le pega la etiqueta de a quien fue), y su daño a la cuenta
				# del objetivo para el reparto.
				rastro.append({"t": "falla" if r.evaded
					else ("💥" + _pantalla._n(r.dmg) if r.crit else _pantalla._n(r.dmg)), "c": r.c})
				dano_por_obj[r.c] = float(dano_por_obj.get(r.c, 0.0)) + r.dmg
				print("        " + r.linea)
			# Fin de la habilidad si, sin área ni redirección, el objetivo ya cayó (los que
			# sobran no saltan solos). En área/barrido seguimos: aún puede quedar gente viva.
			if not en_mapa and ab.area_modo == AbilityData.AreaModo.NINGUNO and not ab.redirige_al_morir \
					and not obj.is_alive():
				break
			# Si no queda NADIE vivo entre los objetivos, no hay a quién seguir pegando.
			if _pantalla._vivos().is_empty():
				break
		# Efectos NO por golpe: UNA tirada al final por cada objetivo VIVO AL QUE LE ENTRO ALGUN
		# GOLPE (golpe de escudo -> stun; Onda -> aturde+ralentiza a los que alcanzo de verdad).
		#
		# EL QUE ESQUIVA NO SE COME EL DEBUFF. Esto se preguntaba con el contador GLOBAL (`conecto`),
		# que suma los aciertos contra cualquiera, y se aplicaba a todo `tocados` -- y en `tocados`
		# entra cualquier enemigo BARRIDO por el area, esquive o no (los mete _resolver_golpe_hab
		# antes de saber si esquivo). Resultado: en un area contra tres bichos, si le acertabas a uno
		# solo, los otros dos se comian el aturdido igual sin haber sido tocados. Lo mismo con
		# redirige_al_morir. Ahora se mira acierto POR OBJETIVO, que es justo lo que ya hacia la rama
		# enemiga (_enemy_resolver_golpes lleva su `conecto` de uno en uno porque se llama por bicho).
		#
		# Vale para todos sin escribirlo dos veces: las acciones de los compas y de los otros
		# jugadores las resuelve el anfitrion por esta misma funcion (ver aplicar_accion_remota).
		if not ab.efectos_por_golpe:
			for t in tocados:
				if t.is_alive() and int(conecto_por_obj.get(t, 0)) > 0:
					# CON ESCUDAZO DE HUELLA PROPIA (Guardia rota), lo que aplica (el aturdido) es del escudo: solo a
					# quien se lo ha comido, no a todo el cono del tajo.
					if en_mapa and ab.forma_escudo_largo > 0.0 and not conecto_escudo.has(t):
						continue
					# "objetivo": aqui solo van los efectos que le lanzas AL RIVAL. Los buffs propios
					# se aplican una sola vez, justo debajo -- si fueran por este bucle, un area
					# contra tres bichos te daria el buff tres veces.
					estados_log += efectos_hab._tirar_efectos_habilidad(ab, t, hubo_critico, "objetivo",
						float(escala_por_obj.get(t, 1.0)), float(escala_por_obj.get(t, 1.0)))
			# EL TIRON (Desgarro): a los que les entro y siguen en pie. Se arrastran cuando se VEA el golpe.
			if en_mapa and not is_zero_approx(ab.tiron):
				for t in _pantalla.turno_mapa.tirones.por_cercania(tocados, _pantalla._player):   # (07/12) el de delante, primero
					if t.is_alive() and int(conecto_por_obj.get(t, 0)) > 0:
						# (30/11, Embestida) CONTRA LA PARED / APLASTADO / CHOQUE EN CADENA: antes de moverlo, contra que se estampa
						# (01/12) y si se estampa contra otro (y no se aparta), el empujon se queda pegado a el ("desplaza").
						var choque: Dictionary = {}
						if ab.pared_aturde > 0.0 or ab.aplastado > 0.0 or ab.choque_cadena > 0.0 or ab.pared_extra > 0.0 \
								or ab.pared_mareo > 0 or ab.pared_enraiza > 0 or ab.bola_bolera > 0.0:
							choque = _pantalla.turno_mapa.tirones.choque_de_tiron(t, _pantalla._player, ab.tiron)
							estados_log += maza_hab._estampar(ab, t, choque)
						_pantalla.turno_mapa.tirones.pedir_tiron(t, _pantalla._player, ab.tiron, null, choque.get("desplaza"))
						# Grande, le corta la carga que tenga; pequeño, le retrasa en la barra.
						var dsp: String = _pantalla.control_golpe.desplazado(t, ab.tiron, _pantalla._player)
						if dsp != "":
							_pantalla._set_log(dsp)
		criticos_ultima = criticos_hab
		arbol_golpe_hab._arbol_tras_golpes(ab, tocados.filter(func(t): return int(conecto_por_obj.get(t, 0)) > 0), criticos_hab,
			ultimo_golpeado, estados_log)
		grandes.tras_golpes(ab, _pantalla._player, obj, tocados.filter(func(t): return int(conecto_por_obj.get(t, 0)) > 0),
			en_mapa, estados_log)
		tiro.tras_golpes(ab, _pantalla._player, reparto_mapa, tocados.filter(func(t): return int(conecto_por_obj.get(t, 0)) > 0),
			en_mapa, estados_log)
		# Excelia: como el ataque, entrena la stat de su arma (por impacto medio, contra el principal).
		var pj_hab: PersonajeData = Game.estados_mapa.pj_de_combatant(_pantalla._player)
		Game.excelia.ganar_golpe(_pantalla._reto(obj, pj_hab) * _pantalla._player.motion_value, pj_hab, _pantalla._player)
		# Y si en la habilidad ha entrado algun CRITICO, entrena Agilidad igual que el basico: el
		# hueco lo encuentras igual con una habilidad que con un espadazo suelto. Antes esta rama
		# solo pagaba Fuerza, asi que a quien juega a base de habilidades —o sea, cualquiera en
		# cuanto tiene energia— la Agilidad no le subia por critear en toda la pelea.
		# Se paga UNA vez por habilidad aunque hayan criteado varios golpes (mismo criterio que la
		# esquiva de las habilidades enemigas) y con el mismo tope de peso que el basico.
		if hubo_critico:
			Game.excelia.ganar("agilidad", _pantalla._reto(obj, pj_hab)
				* minf(_pantalla._player.motion_value, Game.GAIN_AGILIDAD_CRIT_MV_MAX),
				Game.GAIN_AGILIDAD_CRITICO, Game.recolectar.RETO_MAX_FISICO, pj_hab)
		# (10/10, logs del 09/10: "0.00 de daño" justo cuando el enemigo se apartaba) Sin nadie en la huella, que lo diga.
		print("        total: %.2f de daño en %d golpe%s%s%s | EN -%.0f -> %.1f/%.1f%s" % [
			total, golpes, "" if golpes == 1 else "s",
			" | NO PILLA A NADIE (no queda nadie en su huella)" if tocados.is_empty() else "",
			_pantalla.magia.textos_magia._desglose_imbue(total, total_imbue, mult_imbue),
			0.0 if soltando else coste, _pantalla._player.current_energy, _pantalla._player.max_energy,
			"" if mana_ganado_golpes <= 0.0 else " | MP +%.1f -> %.1f/%.1f" % [
				mana_ganado_golpes, _pantalla._player.current_mp, _pantalla._player.max_mp]])
		# El maná que han repuesto los golpes se suma al del propio efecto de la habilidad
		# (mana_gain), que ya se aplico arriba: aqui solo se junta para el mensaje.
		mana_ganado += mana_ganado_golpes
		_pantalla.salidas._dps_add(ab.nombre, total)
		# Una habilidad = UN uso de imbuicion, traiga los golpes que traiga (si no, las
		# multi-golpe la fundirian de una). Las de utilidad pura (Canalizar) no la gastan.
		_pantalla.magia.textos_magia._gastar_imbue()
	else:
		# UTILIDAD PURA (dano_mult 0): no hay golpes, pero SI puede llevar efectos que le lanzas al
		# rival (un debuff sin daño). Sin esta rama se perdian: no hay acierto que comprobar, asi que
		# entran directos, y su propia `prob` decide.
		var sin_dano: Array = municion_hab._objetivos_hab(ab, obj)
		if en_mapa:
			sin_dano = reparto_mapa.map(func(o): return o["c"])
		if ab.forma_a_aliados:
			sin_dano = []
		for t in sin_dano:
			if t != null and t.is_alive():
				estados_log += efectos_hab._tirar_efectos_habilidad(ab, t, false, "objetivo")

	# LA HUELLA NO PILLA A NADIE: el ataque se ve igual, dandole al aire (29/10, el jefe): el gesto, su sonido y su efecto
	# por el suelo (el que se fijo arriba), por el mismo camino que un golpe, tambien en los espejos.
	if en_mapa and reparto_mapa.is_empty() and reparto_escudo.is_empty() and not ab.forma_a_aliados:
		_pantalla.efectos.golpe_al_aire(_pantalla._player, ab, _pantalla.efectos._clave_sfx(ab))
	_pantalla.efectos.soltar_suelo()
	# BUFFS PROPIOS (en_objetivo = false): UNA vez por uso, pegue la habilidad o no.
	#
	# ESTO ESTABA DENTRO DEL `if ab.dano_mult > 0.0` y era un agujero de los gordos: las OCHO
	# habilidades de puro apoyo del jugador (Grito de aliento, Cobertura, Muro de aliados, Voz de
	# mando, Égida menor, Chispa vinculada, Guardia de carne, Velo umbrío) no aplicaban NADA. Se
	# gastaban la energía, salían en el log y no pasaba nada. La rama enemiga siempre lo hizo bien
	# (ver _enemy_use_ability: su llamada "self" va fuera del if/else de daño) — son funciones
	# espejo y se habian desincronizado justo aqui. Si se vuelve a tocar una, tocar la otra.
	# (24/11) SALIR DE LAS SOMBRAS: si esta habilidad ha pegado estando oculto con ese bonus, el sigilo se gasta (antes de
	# que esta misma, si es Desaparecer, ponga el nuevo).
	if total > 0.0:
		arbol_golpe_hab.gastar_salir_de_sombras(_pantalla._player)
	estados_log += efectos_hab._tirar_efectos_habilidad(ab, obj, hubo_critico, "self")
	estados_log += arbol_golpe_hab._arbol_tras_usar(ab, obj, en_mapa, reparto_mapa)
	estados_log += maza_hab._maza_tras_usar(ab, obj)
	estados_log += grandes.tras_usar(ab, _pantalla._player, en_mapa)   # (02/12) el Impulso, lo de al matar...
	estados_log += tiro.tras_usar(ab, _pantalla._player)
	estados_log += preload("res://scripts/ui/pantalla/turno_extra.gd").tras_habilidad(_pantalla, ab, _pantalla._player)   # (25/12) turno extra / adelanto

	if ab.bloqueo_turnos > 0:
		_pantalla._player_defending = true   # golpe de escudo: te deja en guardia
		# (26/11) LLEGAR CUBIERTO: y te dura turnos de mas.
		if ab.guardia_turnos_extra > 0:
			_pantalla._player.guardia_turnos_quedan = maxi(_pantalla._player.guardia_turnos_quedan, ab.guardia_turnos_extra)
	# (26/11) ESCUDO QUE DEVUELVE: hasta tu siguiente turno.
	if ab.escudo_contra_extra > 0.0:
		_pantalla._player.escudo_contra_extra = maxf(_pantalla._player.escudo_contra_extra, ab.escudo_contra_extra)
	# Postura de contraataque del estoque (KAN-57): entras en guardia hasta tu proxima accion.
	# Bajas velocidad (data-driven), esquivas mas y devuelves los golpes que esquivas (riposte).
	_pantalla.final_pelea._tras_habilidad = true   # (30/11) Doble entrada (Escolta): lo que abre el hueco ha sido una habilidad
	if ab.postura_contraataque:
		estados_log += arbol_golpe_hab.poner_guardia(_pantalla._player, ab, true)
	# (26/11, espada corta) PRESTEZA (Cambio de ritmo): un estado para quien la usa.
	if ab.estado_propio >= 0 and not _pantalla._player.es_inmune(ab.estado_propio):
		_pantalla._player.apply_status(ab.estado_propio, ab.estado_propio_turnos, -1.0, 1, false, -1, ab.estado_propio_mult)
		estados_log.append("%s recibe %s" % [_pantalla._player.nombre, str(StatusEffects.def(ab.estado_propio).get("nombre", "?"))])
	# Foco arcano (Canalización): concede cargas que amplifican tus proximos hechizos.
	if ab.foco_cargas > 0:
		_pantalla._player.foco_cargas += ab.foco_cargas
	# Provocacion (escudo): pasas a atraer los golpes N turnos (ver _elegir_objetivo_enemigo).
	# OJO: va al MISMO nivel que el Foco, no dentro. Estuvo anidada por error y, como la
	# Provocacion no da cargas de Foco, no se aplicaba NUNCA.
	# EN EL MAPA, solo a los que pillo su huella (Combatant.provocados); si no pillo a nadie, no provoca.
	if ab.provoca_turnos > 0 and not (en_mapa and reparto_mapa.is_empty()):
		_pantalla._player.provocar_turnos = ab.provoca_turnos
		_PorNivel.apuntar(_pantalla._player, "prov", ab)
		_pantalla._player.provocados = reparto_mapa.map(func(o): return o["c"]) if en_mapa else []
		# (30/11) LO DEL ARBOL DE LA PROVOCACION
		var pv: Combatant = _pantalla._player
		pv.prov_castigo = ab.prov_castigo
		pv.prov_ira = ab.prov_ira
		pv.prov_espinas = ab.prov_espinas
		pv.prov_escapa = ab.prov_escapa
		pv.prov_peso = ab.prov_peso
		pv.prov_castigados.clear()
		# DUELO: a UNO solo (el mas cerca de los que pilla; en la fila, al que apuntas), con el estado RETADO
		if ab.duelo:
			var candidatos: Array = pv.provocados if not pv.provocados.is_empty() else ([obj] if obj != null else [])
			var retado: Combatant = null
			var dmin: float = INF
			for c in candidatos:
				var dd: float = _pantalla.turno_mapa.pies_de(c).distance_to(_pantalla.turno_mapa.pies_de(pv)) if en_mapa else 0.0
				if c != null and (c as Combatant).is_alive() and dd < dmin:
					dmin = dd
					retado = c
			if retado != null:
				pv.provocados = [retado]
				retado.apply_status(StatusEffects.Id.RETADO, ab.provoca_turnos)
				var rt = retado.get_status(StatusEffects.Id.RETADO)
				if rt != null:
					rt.sumar_autor(pv, ab, ab.extras_de_estado(StatusEffects.Id.RETADO))
				estados_log.append("%s queda Retado" % _pantalla._etq(retado))
		# Y en SU tabla de amenaza te pone arriba del todo (el taunt de verdad).
		_pantalla.objetivos.provocar_amenaza(_pantalla._player, _pantalla._player.provocados)
	# COBERTURA (escudo grande, "Muro"): te plantas delante del aliado elegido. Va al MISMO nivel
	# que la Provocacion, no dentro de nada -- ver el aviso de ahi arriba, que a la Provocacion le
	# paso justo eso y no se aplicaba nunca.
	# La pareja se monta por LOS DOS LADOS y se rompe la anterior primero: solo se puede cubrir a
	# uno, y sin el _romper_cobertura de delante el aliado viejo se quedaba con un protegido_por
	# apuntando a alguien que ya cubre a otro.
	if ab.protege_turnos > 0:
		var a_cubrir: Combatant = _pantalla._hab_objetivo_aliado()
		if a_cubrir != null and a_cubrir != _pantalla._player:
			_pantalla.objetivos._romper_cobertura(_pantalla._player)
			_pantalla.objetivos._romper_cobertura(a_cubrir)   # y si a EL ya lo cubria otro, ese otro se queda libre
			_pantalla._player.protegiendo_a = a_cubrir
			_PorNivel.apuntar(_pantalla._player, "muro", ab)
			a_cubrir.protegido_por = _pantalla._player
			_pantalla._player.proteger_turnos = ab.protege_turnos
			_pantalla._defendiendo[_pantalla._player] = true   # cubrir es tener el escudo alto: ver _begin_player_turn
			# (30/11) LO DEL ARBOL DEL MURO
			var pm: Combatant = _pantalla._player
			pm.muro_capa = pm.capa_escudo_nodo() * ab.guardia_capa_tamano
			pm.muro_relevo = ab.muro_relevo
			pm.muro_inamovible = ab.muro_inamovible
			pm.muro_no_cae = ab.muro_no_cae
			pm.muro_no_cae_usado = false
			if ab.muro_dos:   # DOS PROTEGIDOS: y el compañero mas cerca del elegido
				var mejor: Combatant = null
				var dmin: float = INF
				for al in _pantalla._aliados_vivos():
					if al == pm or al == a_cubrir or al.protegido_por != null:
						continue
					var dd: float = _pantalla.turno_mapa.pies_de(al).distance_to(_pantalla.turno_mapa.pies_de(a_cubrir)) \
						if en_mapa else 0.0
					if (not en_mapa or dd <= ab.forma_rango) and dd < dmin:
						dmin = dd
						mejor = al
				if mejor != null:
					pm.protegiendo_b = mejor
					mejor.protegido_por = pm
					estados_log.append("cubre también a %s" % mejor.nombre)
			if ab.muro_coraza_cargas > 0:   # CORAZA DE MURO
				pm.apply_status(StatusEffects.Id.CORAZA_ALZADA, ab.protege_turnos)
				var cor = pm.get_status(StatusEffects.Id.CORAZA_ALZADA)
				if cor != null:
					cor.usos = ab.muro_coraza_cargas
					cor.sumar_autor(pm, ab, ab.extras_de_estado(StatusEffects.Id.CORAZA_ALZADA))
			# EN EL MAPA te pones a su lado, de donde le viene el enemigo.
			if en_mapa:
				_pantalla.turno_mapa.deslices.pedir_ponerse_delante(_pantalla._player, a_cubrir)
	# EN DEFENSA A LOS TUYOS (Voto de guardia): en el mapa, los de la huella; en la fila, todo el grupo.
	if ab.defensa_a_aliados:
		var a_defender: Array = []
		if _aliados_mapa != null:
			a_defender = _aliados_mapa
		else:
			a_defender.assign(_pantalla._aliados_vivos())
		for al in a_defender:
			_pantalla.acciones._poner_en_defensa(al)
		if not a_defender.is_empty():
			estados_log.append("en guardia: %s" % ", ".join(a_defender.map(func(x): return x.nombre)))
	# CIERRAN FILAS (Muro de aliados): los de la huella se arriman un paso al que la lanza.
	if ab.junta_aliados > 0.0 and _aliados_mapa != null:
		for al in _aliados_mapa:
			if al != _pantalla._player and al.is_alive():
				_pantalla.turno_mapa.deslices.pedir_juntar(al, _pantalla._player, ab.junta_aliados)
	# IMBUICION DESDE EL ARMA (el veneno de la daga). Reutiliza la misma maquinaria que los Filos:
	# se gasta 1 carga por ATAQUE, aguanta entre combates y se ve en el mismo chip. OJO: aplicar_imbue
	# SUSTITUYE, asi que envenenar la daga te quita el Filo o el Manto que llevaras -- hay una sola
	# ranura de imbuicion, y es a proposito.
	if ab.es_imbuicion():
		# El TIER que cuenta: el del arma (el tipo de veneno). (30/11) Dosis cargadas ya no sube el tier: corre su fila de
		# dosis (AbilityData.imbue_reparto_con), que subir el tier en los pares metia el veneno del tramo siguiente.
		var tier_i: int = municion_hab._tier_arma_activa()
		var reparto_i: Array = ab.imbue_reparto_con(tier_i, ab.imbue_peldano)
		var quienes: Array = [_pantalla._player]
		# COMPARTIR EL FRASCO: tambien el aliado vivo mas cercano (en el mapa; fuera, el primero que no sea el), con menos ataques.
		if ab.imbue_comparte_usos > 0:
			var cerca_a: Combatant = null
			var d_min: float = INF
			for al in _pantalla._aliados_vivos():
				if al == _pantalla._player:
					continue
				var dd: float = _pantalla.turno_mapa.pies_de(al).distance_to(_pantalla.turno_mapa.pies_de(_pantalla._player))
				if dd < d_min:
					d_min = dd
					cerca_a = al
			if cerca_a != null:
				quienes.append(cerca_a)
		for q in quienes:
			q.aplicar_imbue(ab.imbue_elemento, ab.imbue_pct, ab.imbue_usos if q == _pantalla._player else ab.imbue_comparte_usos,
				false, ab.imbue_estado, ab.imbue_prob, Elementos.INTENSIDAD_IMBUIDO,
				ab.imbue_prob_doble, ab.imbue_por_destreza, 1.0, false,
				reparto_i.size() if not reparto_i.is_empty() else -1, reparto_i)
			# lo de su arbol (aplicar_imbue lo deja a lo normal)
			if ab.imbue_estado == StatusEffects.Id.VENENO:
				q.imbue_veneno_nivel = StatusEffects.veneno_de_tier(tier_i)
			q.imbue_fuerza = ab.imbue_fuerza
			q.imbue_acido = ab.imbue_acido
			q.imbue_con_sangre = ab.imbue_con_sangre
			q.imbue_revienta = ab.imbue_revienta
			q.imbue_senal = ab.imbue_senal
			q.imbue_aviva = ab.imbue_aviva
			estados_log.append("el arma de %s puede causar %s durante %d ataques" % [q.nombre,
				StatusEffects.veneno_nombre(null, q.imbue_veneno_nivel) if q.imbue_veneno_nivel > 0
				else str(StatusEffects.def(ab.imbue_estado).get("nombre", "?")), q.imbue_usos])
	# LIMPIAR DEBUFFS: a un aliado elegido (Purificar) o a todo el grupo (el area del baston).
	if ab.limpia_debuffs > 0:
		# Sin ternario a proposito: _aliados_vivos() devuelve Array[Combatant] y la otra rama un
		# Array pelado, y GDScript avisa de que los dos lados no son del mismo tipo.
		# EN EL MAPA el de grupo (Viento limpio, 26/09) solo limpia a los que pilla su cono.
		var a_limpiar: Array = []
		if ab.objetivo_aliado == AbilityData.Objetivo.GRUPO and _aliados_mapa != null:
			a_limpiar = _aliados_mapa
		elif ab.objetivo_aliado == AbilityData.Objetivo.GRUPO:
			a_limpiar.assign(_pantalla._aliados_vivos())
		else:
			a_limpiar.append(_pantalla._hab_objetivo_aliado())
		for al in a_limpiar:
			var quitados: Array = al.limpiar_debuffs(ab.limpia_debuffs)
			if not quitados.is_empty():
				estados_log.append("%s se quita %s" % [al.nombre, ", ".join(quitados)])
	# (24/11) EJECUCION: si ha derribado a alguien, vuelve a estar lista ya.
	if ab.recarga_al_matar and _bajas_hab > 0:
		_pantalla._player.ability_cooldowns[ab] = 0
		estados_log.append("%s vuelve a estar lista" % ab.nombre)
	# (24/11) GOLPE Y FUERA: tras clavarla, un salto hacia atras (como el Sorbo de la Vidriada enemigo).
	if ab.se_aparta > 0.0 and total > 0.0 and not _pantalla._espejo and obj != null:
		_pantalla.turno_mapa.impactos.pedir_retirada(_pantalla._player, obj, ab.se_aparta)
	# RECORTE DE COOLDOWNS: a las OTRAS habilidades, nunca a la suya (ver AbilityData).
	if ab.reduce_cooldowns > 0:
		var destrabadas: int = _pantalla._player.reducir_cooldowns(ab.reduce_cooldowns, ab)
		estados_log.append("las demás habilidades se recargan %d turno%s antes%s" % [ab.reduce_cooldowns,
			"" if ab.reduce_cooldowns == 1 else "s",
			"" if destrabadas == 0 else " (%d ya disponible%s)" % [destrabadas, "" if destrabadas == 1 else "s"]])

	# ---- Mensaje al jugador ----
	# Con daño van DOS lineas: el RASTRO (que hizo cada golpe) y el REPARTO (cuanto se llevo cada
	# uno y el total). Un "0 de daño (2 golpes)" no decia si habias fallado, esquivado o pegado a
	# un muerto. Mismo criterio que los hechizos (ver _log_hechizo): nunca una linea por golpe,
	# que el log solo tiene LOG_MAX.
	var msg: String
	if en_mapa and reparto_mapa.is_empty() and reparto_escudo.is_empty() and not ab.forma_a_aliados:
		# La huella no rozo a nadie: el golpe da en el suelo (la regla que dio el usuario para la magia,
		# y que vale igual aqui: si se han ido, mala suerte).
		msg = ("%s usa %s, pero golpea el suelo: no alcanza a nadie." if ab.dano_mult > 0.0
			else "%s usa %s, pero no hay ningún enemigo a su alcance.") % [_pantalla._player.nombre, ab.nombre]
	elif ab.dano_mult > 0.0:
		var titulo: String = ab.nombre if tocados.size() > 1 else "%s → %s" % [ab.nombre, _pantalla._etq(obj)]
		var sin_dar: String = "… falla el golpe." if rastro.size() == 1 else "… falla los %d golpes." % rastro.size()
		msg = _pantalla.magia.textos_magia._log_desglose(titulo, rastro, tocados, dano_por_obj, total, sin_dar,
			_pantalla.magia.textos_magia._desglose_imbue(total, total_imbue, mult_imbue))
	else:
		# Lo que se echa encima, en la misma frase: "usa Grito de aliento y recibe Ánimo" (06/11, igual que los bichos;
		# antes "usa Grito de aliento.  Daniel recibe Ánimo.").
		# Solo si es SOLO suyo: un buff de grupo va entero en una frase ("Daniel, Dasui y Coco reciben Furia").
		var yo_recibo: String = "%s recibe " % _pantalla._player.nombre
		var propios: Array = []
		var otros_reciben: bool = false
		for s in estados_log:
			if String(s).begins_with(yo_recibo):
				propios.append(String(s).trim_prefix(yo_recibo))
			elif String(s).contains(" recibe "):
				otros_reciben = true
		if otros_reciben:
			propios.clear()
		else:
			estados_log = estados_log.filter(func(s): return not String(s).begins_with(yo_recibo))
		msg = "%s usa %s%s." % [_pantalla._player.nombre, ab.nombre,
			"" if propios.is_empty() else " y recibe " + ", ".join(propios)]
	if mana_ganado > 0.0:
		msg += "  Recupera %s de maná. 🔷" % _pantalla._n(mana_ganado)
	if not estados_log.is_empty():
		msg += _pantalla._frase_estados(estados_log)
	if ab.bloqueo_turnos > 0:
		msg += "  🛡️ En guardia."
	if ab.postura_contraataque:
		msg += "  🤺 En guardia (contraataque al esquivar)."
	if ab.foco_cargas > 0:
		msg += "  🔮 Foco arcano: %d cargas (+%d%% de daño a los próximos hechizos)." % [
			_pantalla._player.foco_cargas, roundi(Combatant.FOCO_BONUS * 100.0)]
	if ab.provoca_turnos > 0:
		msg += "  🎯 Provocas %d turnos: los enemigos irán más a por ti." % ab.provoca_turnos
	_pantalla._set_log(msg)
	# LAS QUE NO PEGAN TAMBIEN SE VEN. Una habilidad con dano_mult 0 no entra en el reparto de golpes,
	# o sea que NO PASA POR _fx_golpe EN SU VIDA: sin esto, el Filo emponzoñado se aplicaria en
	# silencio y sin dibujo. Es la gemela de la llamada que ya hacia la rama enemiga (ver _fx_adorno
	# y _enemy_use_ability): el mismo agujero, en el otro bando.
	#
	# VA AQUI ABAJO Y NO ARRIBA, y no da igual: el COLOR del adorno sale de lo que el personaje lleve
	# puesto en ese instante (ver _color_golpe), y la imbuicion se aplica en este mismo bloque de
	# efectos. Pintandolo antes, el Filo emponzoñado salia de acero -- el bote gris, el liquido gris y
	# la hoja sin cambiar de color-- porque todavia no se habia envenenado nada.
	_pantalla.enemigos.adornos._fx_adorno(_pantalla._player, ab, _pantalla._objetivo())
	# Y LO QUE TE ECHAS TU ENCIMA (el Voto de guardia: pegas Y te cubres). Va aparte del adorno
	# porque estas SI hacen daño, asi que su dibujo de golpe ya se ha pintado sobre el enemigo.
	# (En el mapa, las que ya tienen su efecto nuevo -- suelo_roto -- no sacan su dibujo viejo encima: el
	# martillo gigante en alto del Martillo de guerra salia al soltarlo y tapaba al personaje.)
	if not (en_mapa and ab.suelo_roto >= 0):
		_pantalla.enemigos.adornos._fx_sobre_mi(ab)
	# EL SET FILO DE AIRE: la forma alargada, a quien la normal no ha tocado.
	if en_mapa:
		var ya: Array = reparto_mapa.map(func(d): return d["c"])
		for v in efectos_hab.filo_de_aire(_pantalla._player, ab, ya, obj):
			if not tocados.has(v):
				tocados.append(v)
	_pantalla._update_hp()
	_pantalla.turno_jugador._fin_de_eleccion()
	# A TODOS los alcanzados, no solo al objetivo principal (misma regla que la magia de area).
	# _tras_accion_jugador_varios es el UNICO camino que llama a _morir_enemigo, asi que rematando
	# solo a 'obj' un enemigo que cayera como objetivo SECUNDARIO (area) o REDIRIGIDO no se apagaba
	# nunca: se quedaba con el recuadro de vivo, los chips de sus estados congelados a la vista y su
	# marca en la barra de turnos, pero sin poder atacarlo. Como todas las habilidades que alcanzan
	# a secundarios llevan estado, parecia un bug "de los debuffs".
	_aliados_mapa = null   # ya se ha usado (tambien el adorno): que no lo lea nada que no sea de esta accion
	_pantalla.final_pelea._tras_accion_jugador_varios(tocados if not tocados.is_empty() else [obj])
