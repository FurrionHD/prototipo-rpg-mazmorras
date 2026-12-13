# ============================================================
# BARRAS: fijar, descontar, aterrizar curas, impactos pendientes, mover y saldar barras
# (tema de combat_fx.gd; llega a la capa por _fx)
# ============================================================
extends RefCounted


var _fx   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_fx = capa


# --- barras --------------------------------------------------------------------------------
# Velocidad de acercamiento, en fracciones del maximo por segundo. 3.0 = un golpe que se lleva
# un tercio de la vida tarda ~0.11s; uno que se la lleva entera, ~0.33s. Va con el ritmo de la
# embestida a proposito: la barra acaba de bajar justo cuando la tarjeta vuelve a su sitio.
const VEL_BARRA := 3.0


# ============================================================
#  BARRAS
# ============================================================

# _update_hp sigue siendo el unico que decide el valor, pero ahora fija el DESTINO y la barra
# viaja sola. El NUMERO de al lado VIAJA CON ELLA: lo repinta _mover_barras desde bar.value, asi
# que la cifra y el dibujo cuentan siempre lo mismo. (Antes la cifra iba instantanea al valor
# final: la barra bajaba despacio mientras el numero ya estaba abajo, y eso se leia como un fallo.)
func fijar_barra(bloque: Dictionary, clave: String, valor: float, inmediato := false) -> void:
	if not bloque.has(clave):
		return
	var bar: ProgressBar = bloque[clave]
	if bar == null or not is_instance_valid(bar):
		return
	# La PRIMERA vez que se toca una barra siempre es un salto seco, nunca un viaje. Se detecta
	# por que todavia no tiene meta, y con eso quedan cubiertos de golpe TODOS los caminos que
	# crean tarjetas (el arranque, un refuerzo, un compañero que se une, el roster del espejo):
	# sin esto, cada tarjeta recien nacida hacia subir su vida desde cero como si se curara.
	var primera: bool = not bloque.has(clave + "_meta")
	# 'valor' es la vida FINAL de la accion entera, que es lo unico que sabe combat.gd. Pero la
	# barra no puede irse ya a ese numero: los golpes van cayendo uno a uno y cada uno tiene que
	# descontar LO SUYO cuando toca, o la vida baja antes de que se vea el golpe que la baja.
	# Lo que queda por descontar se guarda en '<clave>_pend' (ver arrancar_cola).
	bloque[clave + "_fin"] = valor
	_recalcular_meta(bloque, clave)
	if inmediato or primera:
		bar.value = bloque[clave + "_meta"]


# EL DESTINO de una barra = la vida final MAS lo que aun no se ha visto caer. Un solo sitio para
# los tres que lo tocan (fijar_barra, encolar y _descontar), porque los tres tienen que respetar
# las mismas dos vallas:
#
#   1. NUNCA por encima del maximo. 'pend' guarda el daño BRUTO del golpe, pero la vida final sale
#      de current_hp, que esta clampeado a 0 (ver Combatant.take_damage). En un remate con exceso
#      (bicho a 10/30 que come 50) daba fin=0 + pend=50 = 50, y la ProgressBar lo recortaba a 30:
#      la barra SUBIA hasta llenarse de rojo justo antes de morir. Mismo desajuste con el escudo
#      del sequito del Rey Slime, que recorta el daño aplicado despues de haberse encolado el bruto.
#   2. MIENTRAS QUEDEN GOLPES POR CAER, LA BARRA SOLO BAJA. Es lo que remata el caso de arriba: un
#      golpe pendiente jamas puede empujar la barra hacia arriba, venga el numero que venga. Solo
#      se aplica con pend > 0, para que una CURACION siga subiendola con toda normalidad.
func _recalcular_meta(bloque: Dictionary, clave: String) -> void:
	if not bloque.has(clave) or not bloque.has(clave + "_fin"):
		return
	var bar: ProgressBar = bloque[clave]
	if bar == null or not is_instance_valid(bar):
		return
	var pend: float = float(bloque.get(clave + "_pend", 0.0))
	var meta: float = clampf(float(bloque[clave + "_fin"]) + pend, 0.0, bar.max_value)
	# Con un golpe O UNA CURA por aterrizar, la barra se queda donde esta: la cura ya esta sumada en la
	# vida final, pero no se puede ver subir antes de que llegue la espiral.
	if pend > 0.0 or float(bloque.get(clave + "_cura_pend", 0.0)) > 0.0:
		meta = minf(meta, bar.value)
	bloque[clave + "_meta"] = meta


# Olvida los destinos de las barras de UNA tarjeta, para que el siguiente fijar_barra vuelva a
# ser un salto seco. Lo usa el hueco de cadaver que se reestrena: la barra del que entra no puede
# venir viajando desde la vida del que estaba antes.
#
# Se borra TAMBIEN lo pendiente y la vida final: si solo se quitaba la meta, el que entra en el
# hueco heredaba los golpes sin aterrizar del muerto y su barra nacia midiendo con la vida ajena.
func olvidar_barras(bloque: Dictionary) -> void:
	for clave in ["hp", "en", "mp"]:
		bloque.erase(clave + "_meta")
		bloque.erase(clave + "_pend")
		bloque.erase(clave + "_cura_pend")
		bloque.erase(clave + "_vel_subida")
		bloque.erase(clave + "_fin")


# Le quita a la barra de UNA tarjeta lo que acaba de comerse en este golpe. Cuando ya no queda
# nada pendiente, la meta es la vida final y todo cuadra solo.
func _descontar(bloque: Dictionary, dmg: float) -> void:
	if bloque.is_empty() or not bloque.has("hp_fin"):
		return
	var pend: float = maxf(0.0, float(bloque.get("hp_pend", 0.0)) - maxf(dmg, 0.0))
	bloque["hp_pend"] = pend
	_recalcular_meta(bloque, "hp")
	if pend <= 0.0:
		_soltar_apagado(bloque)


# LA CURA HA LLEGADO: se suelta la barra, que sube hasta la vida nueva en T_SUBIDA_CURA. La velocidad
# se fija AQUI, con lo que le queda por subir de verdad (la cura que pasa del maximo no cuenta), para
# que tarde lo mismo una cura pequeña que una grande: lo que dura la espiral.
const T_SUBIDA_CURA := 1.1

func _aterrizar_cura(bloque: Dictionary, cura: float) -> void:
	if bloque.is_empty():
		return
	bloque["hp_cura_pend"] = maxf(0.0, float(bloque.get("hp_cura_pend", 0.0)) - cura)
	_recalcular_meta(bloque, "hp")
	var bar = bloque.get("hp")
	if bar is ProgressBar and is_instance_valid(bar):
		var falta: float = float(bloque.get("hp_meta", bar.value)) - (bar as ProgressBar).value
		if falta > 0.0:
			bloque["hp_vel_subida"] = falta / T_SUBIDA_CURA


# Si esta tarjeta estaba esperando a morirse en pantalla, ya le ha caido todo lo que le tenia que caer.
# (06/12, el jefe: "muere cuando termina de bajar la vida") Pero aun no se muere: lo hace cuando su barra de vida
# LLEGA AL FONDO (ver _mover_barras), no en el instante del ultimo golpe, con la barra aun bajando.
func _soltar_apagado(bloque: Dictionary) -> void:
	if not bool(bloque.get("fx_apagar", false)):
		return
	bloque.erase("fx_apagar")
	bloque["fx_apagar_barra"] = true


# ¿Ya ha terminado de bajar su vida? (sin barra, si)
func vida_abajo(b: Dictionary) -> bool:
	var bar = b.get("hp")
	if not (bar is ProgressBar) or not is_instance_valid(bar) or not b.has("hp_meta"):
		return true
	return _barra_llego(bar, float(b["hp_meta"]))


# ¿Le queda a esta tarjeta algun golpe por aterrizar? Lo pregunta combat.gd antes de poner un
# cadaver en gris.
# ¿Le queda a 'bloque' algun golpe de la cola por ATERRIZAR? (o, si es un adorno sin impacto, por salir su dibujo).
# Lo pregunta el pintado de los iconos de estado: lo que le pone el golpe se ve cuando le da, no antes (ver
# CombatEfectos._refrescar_chips).
func impacto_pendiente(bloque: Dictionary) -> bool:
	for ev in _fx._cola:
		if not is_same(ev["bv"], bloque):
			continue
		if bool(ev.get("solo_dibujo", false)):
			if not bool(ev.get("fx_lanzado", false)):
				return true
		elif not bool(ev["lanzado"]):
			return true
	return false


# Cuantos golpes le quedan a 'bloque' por aterrizar (la capa de ambar o de agua baja a tramos con ellos: CombatEfectos).
func impactos_pendientes(bloque: Dictionary) -> int:
	var n: int = 0
	for ev in _fx._cola:
		if is_same(ev["bv"], bloque) and not bool(ev.get("solo_dibujo", false)) and not bool(ev["lanzado"]):
			n += 1
	return n


func golpes_pendientes(bloque: Dictionary) -> bool:
	return float(bloque.get("hp_pend", 0.0)) > 0.0


# Suelta lo que quedara a medias: la barra se va ya a la vida real. Se llama al acabar la racha y
# al cancelarla (tecla P), para que un golpe que no se llego a ver no deje la barra mintiendo.
func _saldar_barras() -> void:
	for b in _fx._tarjetas:
		if float(b.get("hp_pend", 0.0)) != 0.0 or float(b.get("hp_cura_pend", 0.0)) != 0.0:
			b["hp_pend"] = 0.0
			b["hp_cura_pend"] = 0.0
			_recalcular_meta(b, "hp")
		# Y si alguien se quedo esperando a morirse en pantalla, que se muera ya: la racha se ha
		# acabado (o la han cortado con la P) y no va a caerle nada mas.
		_soltar_apagado(b)


# ¿Han llegado todas las barras a donde van? (el "Continuar" espera a que se vea bajar la ultima vida, ver
# combat.final_pelea.mostrar_continuar)
func barras_quietas() -> bool:
	for b in _fx._tarjetas:
		for clave in ["hp", "en", "mp"]:
			if not b.has(clave) or not b.has(clave + "_meta"):
				continue
			var bar: ProgressBar = b[clave]
			if bar != null and is_instance_valid(bar) and bar.is_visible_in_tree() \
					and not _barra_llego(bar, float(b[clave + "_meta"])):
				return false
	return true


# ¿Ha llegado? La barra se redondea a su 'step' (0,01) y la meta no: 18,72 contra 18,722193 no era "igual" NUNCA, y con un
# enemigo herido el boton de Continuar esperaba hasta su tope, 6 s con todo parado (playtest del .exe, 04/11: al huir).
func _barra_llego(bar: ProgressBar, meta: float) -> bool:
	return absf(bar.value - meta) <= maxf(bar.step, 0.0001)


func _mover_barras(delta: float) -> void:
	var mueren: Array = []
	for b in _fx._tarjetas:
		if bool(b.get("fx_apagar_barra", false)) and vida_abajo(b):
			mueren.append(b)
		for clave in ["hp", "en", "mp"]:
			if not b.has(clave) or not b.has(clave + "_meta"):
				continue
			var bar: ProgressBar = b[clave]
			if bar == null or not is_instance_valid(bar):
				continue
			var meta: float = b[clave + "_meta"]
			if not _barra_llego(bar, meta):
				var paso: float = maxf(bar.max_value, 1.0) * VEL_BARRA * delta
				# SUBIENDO POR UNA CURA: a su paso, lo que dura la espiral (ver _aterrizar_cura).
				if bar.value < meta and b.has(clave + "_vel_subida"):
					paso = float(b[clave + "_vel_subida"]) * delta
				bar.value = move_toward(bar.value, meta, paso)
			else:
				b.erase(clave + "_vel_subida")
			# El numero se repinta SIEMPRE, tambien con la barra quieta. Es lo que cubre la RETENCION:
			# entre que el golpe se resuelve y el impacto aterriza, la barra se queda a proposito
			# donde estaba... pero _update_hp ya ha escrito el numero de despues. Sin repintar aqui,
			# la cifra seguia adelantandose al golpe justo en el hueco que importa.
			_pintar_numero(b, clave)
	for b in mueren:   # (06/12) se mueren cuando su vida ha terminado de bajar (fuera del bucle: apagar toca las tarjetas)
		b.erase("fx_apagar_barra")
		_fx.apagar_ahora.emit(b)


# EL NUMERO de una barra, sacado de la BARRA y no del combatiente: es lo que hace que la cifra y
# el dibujo cuenten lo mismo mientras la vida viaja. Al llegar a la meta, move_toward aterriza
# exacto, asi que en reposo la cifra sigue siendo la de verdad.
#
# El formato lo deja _update_hp en '<clave>_fmt' (cada barra tiene el suyo: "EN 1/1", "MP 1.00/1.00").
# Sin formato no se toca nada: manda lo que haya escrito _update_hp, que es el camino que funciona
# tambien cuando no hay capa de efectos.
func _pintar_numero(bloque: Dictionary, clave: String) -> void:
	if not bloque.has(clave + "_lbl") or not bloque.has(clave + "_fmt"):
		return
	var lbl: Label = bloque[clave + "_lbl"]
	if lbl == null or not is_instance_valid(lbl):
		return
	var bar: ProgressBar = bloque[clave]
	lbl.text = (String(bloque[clave + "_fmt"]) % [bar.value, float(bloque.get(clave + "_tope", bar.max_value))]).replace(".", ",")   # coma decimal, como _fijar_barra_num


func _snap_barras() -> void:
	for b in _fx._tarjetas:
		for clave in ["hp", "en", "mp"]:
			if b.has(clave) and b.has(clave + "_meta") and is_instance_valid(b[clave]):
				b[clave].value = b[clave + "_meta"]
				_pintar_numero(b, clave)
