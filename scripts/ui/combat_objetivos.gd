# ============================================================
#  combat_objetivos.gd  (tema de la pantalla de combate: combat.objetivos)
#  A QUIEN SE PEGA: como elige victima un enemigo (amenaza, provocacion, Resistencia), la COBERTURA
#  que redirige golpes y los objetivos de un AREA (adyacentes y escalas), de los dos bandos.
#  Los ayudantes basicos (_objetivo, _vivos, _aliados_vivos, _etq) siguen en la pantalla.
# ============================================================
extends RefCounted

# La pantalla de la que es este tema: todo lo que no es del tema se le pide a ella. Tipada con su
# script para que Godot deduzca los tipos (los := sobre ella); los NOMBRES no los comprueba al compilar:
# de eso se encarga tools/verificar_pantalla.py.
const Pantalla = preload("res://scripts/ui/combat.gd")
var _pantalla: Pantalla = null


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# PROVOCACION (taunt de escudo): cuanto MAS pesa un aliado que provoca al sortear el objetivo del
# enemigo, frente a los que no (peso 1.0). x4 => con 1 provocador entre 4, ~57% de los golpes van a
# el; el resto se reparte. No es forzado: solo inclina la balanza. PROVISIONAL -> playtest.
const PROVOCA_PESO := 4.0
# LA AMENAZA (30/09, como en el WoW; plan stateless-sniffing-bentley): cada enemigo con su tabla (Combatant.amenaza).
# Tu cuota de SU tabla multiplica tu peso: 1 + AMENAZA_PESO x cuota x vivos (con la cuota justa, x3 todos; con
# toda la amenaza, x(1 + 2n)). El sigilo genera la mitad; las curas, la mitad de lo curado repartida entre todos.
const AMENAZA_PESO := 2.0
const AMENAZA_CURA := 0.5
const AMENAZA_SIGILO := 0.5
const AMENAZA_PROVOCA := 1.1     # la Provocacion te pone un 10% por encima del primero de su tabla
# EL TANQUE TAMBIEN SUBE AGUANTANDO (30/09, decision del usuario: "entre que actuas menos porque eres mas lento, lo mas
# probable es que peguen siempre a los DPS"): lo que PARAS de un golpe (lo que le quitan tu defensa, tu armadura y tu
# bloqueo) te sube en la tabla de ESE enemigo, por la generacion de tu escudo. Y los golpes dados CON EL ESCUDO
# (escudazo, embestida, los de escudo de las combinadas) generan AMENAZA_ESCUDO veces.
const AMENAZA_PARAR := 1.0
const AMENAZA_ESCUDO := 3.0
# A QUIEN SE ACERCA (CombatTactico._presa_de): el de mas peso ENTRE LOS QUE LE LLEGAN ESTE TURNO. Solo persigue a
# uno que no le llega si le provoca o si pesa esto veces el mejor de los que si (lo pidio el: "si va a tardar dos
# turnos en llegar al que mas aggro le genera, no debe ir a por el si en este turno puede pegar a uno").
const PERSEGUIR_X := 2.5
# LAS PASIVAS EN EL REPARTO (30/09): el chillon va a por el que va en sigilo (y sin la rebaja del sigilo), la araña
# a por el que esta en su red, y la segadora evita al primero de su tabla (va a por los blandos).
const ECO_SIGILO := 3.0
const EMBOSCADA_PESO := 2.0
const EVITA_TANQUE := 0.35
# IR A INTERRUMPIR (30/09): el que esta cargando o recitando pesa esto veces mas para un enemigo que tenga con que
# cortarselo (aturdir o desplazarle a lo grande), salvo que a ese enemigo le este PROVOCANDO otro: la Provocacion
# manda ("provocar antes de que tu mago tire la magia, para que no vayan a interrumpirle").
const INTERRUMPE_PESO := 3.0


# A QUIEN pega el enemigo: uno de los tuyos que siga en pie, sorteado por PESO. Dos capas, y ninguna
# FUERZA nada (solo inclinan la balanza; el mago nunca esta a salvo del todo):
#   1) PASIVO: llevar ESCUDO pesa AGGRO_ESCUDO (x2). El que va tapado atrae golpes sin hacer nada.
#   2) PROVOCAR: la habilidad de escudo multiplica por PROVOCA_PESO (x4) durante unos turnos.
# Un tanque con escudo pasa de ~40% de los golpes (en un grupo de 4) a ~73% mientras provoca.
func _elegir_objetivo_enemigo(atenuado: bool = false) -> Combatant:
	var vivos: Array[Combatant] = _pantalla._aliados_vivos()
	# EN EL MAPA, solo los que alcanza desde donde esta. Si no llega a nadie sale null, y quien llama
	# ya sabe que hacer con eso (el enemigo pierde el ataque, ver _enemy_turn).
	var quien: Combatant = _pantalla.turno_mapa.atacante
	if quien != null:
		vivos = _pantalla.turno_mapa.disparos.alcanzables(quien, vivos)
	if vivos.is_empty():
		return null
	# OLOR A SANGRE (el acechador): ni aggro ni sorteo, va a por quien sangra. Provocado si hace caso a la Provocacion.
	var olor: Combatant = presa_por_olor(quien, vivos)
	if olor != null and not atenuado:
		return _redirigir_cobertura(olor)
	# EL DECRETO (07/10, el Rey tirano): sus subditos SOLO van a por el marcado; si no le llegan, nada.
	var marcado: Combatant = presa_por_decreto(quien)
	if marcado != null:
		return _redirigir_cobertura(marcado) if vivos.has(marcado) else null
	# PROVOCADO (10/10, el jefe tras el playtest del 09/10: "la provocacion funciona regulin, no le pega casi nada al
	# tanque"): mientras dure, TODO lo que haga (el basico, sus habilidades, cada golpe de una racha) va a por quien le
	# provoca, si le alcanza. Antes solo pesaba x4 en el sorteo y la Cornada se iba al mago igual. Sus areas pillan a
	# quien pillen (si estas pegado al tanque, el Pisoton te cae igual).
	var prov: Combatant = provocador_de(quien)
	if prov != null and vivos.has(prov):
		return _redirigir_cobertura(prov)
	var pesos: Array[float] = []
	var total: float = 0.0
	for c in vivos:
		var w: float = _peso_aggro(c, quien)
		# SORTEO INCLINADO (30/09): en la eleccion de UN objetivo el peso va AL CUADRADO -- casi siempre el primero
		# de su tabla, alguna vez otro. ATENUADO (el reparto GOLPE A GOLPE de una multi-golpe, que sortea 5-6
		# veces seguidas): el peso a secas, para que los demas reciban lo suyo sin invertir el orden.
		if not atenuado:
			w = w * w
		pesos.append(w)
		total += w
	var r: float = randf() * total
	for i in vivos.size():
		r -= pesos[i]
		if r < 0.0:
			return _redirigir_cobertura(vivos[i])
	return _redirigir_cobertura(vivos[vivos.size() - 1])


# QUIEN PROVOCA A 'e' (la Provocacion del escudo): el de los tuyos en pie que le tiene provocado (le pillo su huella; o
# a todos, sin lista), o null. Se acaba solo: cuando al provocador se le acaban los turnos o cae.
func provocador_de(e: Combatant) -> Combatant:
	# (10/11) uno de los TUYOS provocado por un florecido (el 💢 sale tambien en los tuyos)
	if e != null and _pantalla._aliados.has(e):
		return provocador_mio(e)
	if e == null or not _pantalla._enemies.has(e):
		return null
	for c in _pantalla._aliados_vivos():
		if c.provocar_turnos > 0 and (c.provocados.is_empty() or e in c.provocados):
			return c
	return null


# (10/11, tanda 4) QUIEN TIENE PROVOCADO A UNO DE LOS TUYOS: el enemigo (tu personaje florecido con su Provocacion) que
# lo lleva en sus provocados, vivo y con turnos. null = libre. En el ESPEJO no hay provocados: viaja ya resuelto en la
# instantanea (Combatant.provocador_remoto, indice en _enemies).
func provocador_mio(c: Combatant) -> Combatant:
	if c == null or not _pantalla._aliados.has(c):
		return null
	if c.provocador_remoto > -2:
		var i: int = c.provocador_remoto
		if i >= 0 and i < _pantalla._enemies.size() and _pantalla._enemies[i].is_alive():
			return _pantalla._enemies[i]
		return null
	for e in _pantalla._enemies:
		var ec: Combatant = e
		if ec.is_alive() and ec.provocar_turnos > 0 and c in ec.provocados:
			return ec
	return null


# EL DECRETO (07/10, el Rey tirano): el marcado (estado DECRETO), si 'quien' es un subdito del rey y no esta PROVOCADO
# (la Provocacion del escudo le sigue pudiendo). null = sigue como siempre.
func presa_por_decreto(quien: Combatant) -> Combatant:
	if quien == null or not _pantalla.pasivas_mult.es_subdito(quien):
		return null
	var marcado: Combatant = null
	for c in _pantalla._aliados_vivos():
		if c.provocar_turnos > 0 and quien in c.provocados:
			return null
		if c.has_status(StatusEffects.Id.DECRETO):
			marcado = c
	return marcado


# OLOR A SANGRE (30/09, EnemyData.olor_sangre_mult): entre 'vivos', el que sangra (el que menos vida le quede si son
# varios) y, si nadie sangra, el de menos vida (por fraccion). null si 'quien' no tiene la pasiva o esta PROVOCADO
# (la Provocacion del escudo le puede: es la herramienta del tanque para quitarselo al herido).
func presa_por_olor(quien: Combatant, vivos: Array) -> Combatant:
	if quien == null or quien.olor_sangre_mult == 1.0 or vivos.is_empty():
		return null
	for c in vivos:
		if c.provocar_turnos > 0 and quien in c.provocados:
			return null
	var mejor: Combatant = null
	var clave_mejor: float = INF
	for c in vivos:
		# Los que sangran van antes que cualquiera que no sangre (el +1 los separa: la fraccion va de 0 a 1).
		var clave: float = c.current_hp / maxf(1.0, c.max_hp) + (0.0 if c.has_status(StatusEffects.Id.SANGRADO) else 1.0)
		if clave < clave_mejor:
			clave_mejor = clave
			mejor = c
	return mejor


# COBERTURA (escudo grande): el golpe que el sorteo le manda al protegido se lo come su protector.
# Es lo unico del juego que MUEVE un golpe de un objetivo a otro; la Provocacion solo inclina la
# balanza del sorteo, y por eso son dos cosas y no una.
#
# VA AQUI, en la eleccion de objetivo, y no al aplicar el daño. Tres motivos:
#   - los ~16 sitios que eligen objetivo lo heredan gratis, en vez de parchear las dos ramas de daño;
#   - el _fx_golpe sale con la direccion buena: la tarjeta que se sacude es la del que se lo come;
#   - la defensa, el defend_defense y el bloqueo del protector entran SOLOS, sin tocar StatsMath.
#     "Te tapa con SU escudo" sale de aqui, no de una formula nueva.
#
# Se evalua EN EL MOMENTO de elegir, no al activarla: un protector que acaba de caer o de huir deja
# de tapar sin que nadie tenga que ir a limpiarlo.
#
# SOLO EL OBJETIVO PRINCIPAL. Los secundarios de un area no pasan por aqui (los saca
# _objetivos_area_aliados de los VECINOS del principal), asi que la regla se cumple sola: un area
# que pilla a tres no puede colapsar en tres golpes al tanque. No hay que escribir nada para eso,
# pero queda dicho para que no se "arregle" mas adelante.
#
# ATURDIDO: ese golpe NO se redirige, pero la cobertura NO cae. Estas grogui y se te cuela uno;
# cuando te recuperas sigues plantado delante. Enraizado si tapa (ver Combatant.aturdido).
func _redirigir_cobertura(obj: Combatant) -> Combatant:
	if obj == null:
		return null
	var p: Combatant = obj.protegido_por
	if p == null or p == obj or p.proteger_turnos <= 0:
		return obj
	if not p.is_alive() or _pantalla._huidos.has(p) or p.aturdido():
		return obj
	return p


# Cierra las coberturas que llegaron por red como INDICE (ver _volatil / _aplicar_volatil). Corre
# una vez, con todos los aliados ya montados.
# Si el indice no cuadra -- el protector habia huido, y estado_para_guardar se salta a los huidos -- la
# cobertura se rompe EN SILENCIO. Mejor quedarse sin protector que quedarse con
# el equivocado: lo primero se nota (te pegan) y lo segundo manda golpes a quien no toca.
func _reenlazar_coberturas() -> void:
	for c in _pantalla._cobertura_pendiente:
		var idx: int = int(_pantalla._cobertura_pendiente[c])
		var otro: Combatant = _pantalla._aliados[idx] if idx >= 0 and idx < _pantalla._aliados.size() else null
		if otro == null or otro == c or not otro.is_alive() or _pantalla._huidos.has(otro):
			_romper_cobertura(c)
			continue
		c.protegiendo_a = otro
		otro.protegido_por = c
	_pantalla._cobertura_pendiente.clear()


# Rompe la pareja de cobertura POR LOS DOS LADOS. Vive aparte porque se llama desde cuatro sitios
# (se acaba el tiempo, cae el protector, cae el protegido, se pone una cobertura nueva) y dejar un
# solo lado puesto es un puntero colgado que solo se nota en la pelea siguiente.
func _romper_cobertura(c: Combatant) -> void:
	if c == null:
		return
	# (30/11, Muro) RELEVO: los que cubria, Baluarte 2 turnos; y el SEGUNDO cubierto (Dos protegidos) se suelta
	if c.proteger_turnos > 0 and c.muro_relevo:
		for cub in [c.protegiendo_a, c.protegiendo_b]:
			if cub != null and is_instance_valid(cub) and (cub as Combatant).is_alive():
				(cub as Combatant).apply_status(StatusEffects.Id.BALUARTE, 2)
	if c.protegiendo_b != null:
		if c.protegiendo_b.protegido_por == c:
			c.protegiendo_b.protegido_por = null
		c.protegiendo_b = null
	c.muro_capa = 0.0
	c.muro_relevo = false
	c.muro_inamovible = false
	c.muro_no_cae = false
	if c.protegiendo_a != null:
		if c.protegiendo_a.protegido_por == c:
			c.protegiendo_a.protegido_por = null
		c.protegiendo_a = null
	c.proteger_turnos = 0
	# Y por el otro lado: si a ESTE lo estaban cubriendo, el que lo cubria se queda sin trabajo.
	if c.protegido_por != null:
		if c.protegido_por.protegiendo_b == c:   # (30/11) era el segundo: solo se suelta el
			c.protegido_por.protegiendo_b = null
		if c.protegido_por.protegiendo_a == c:
			c.protegido_por.protegiendo_a = null
			c.protegido_por.proteger_turnos = 0
		c.protegido_por = null


# PESO DE AGGRO de un aliado: el PASIVO (x2 si lleva escudo) x el de PROVOCAR (x4 mientras dure).
# Un tanque quieto ya atrae ~el doble; provocando, se lleva la mayoria de los golpes unos turnos.
# Vive aparte porque lo leen DOS sitios: el sorteo de objetivo y el reparto de la excelia de
# Resistencia (_mult_resistencia_aggro). Si cada uno tuviera su copia, se desincronizarian.
# El SIGILO entra aqui como el espejo exacto de la Provocacion: un multiplicador mas sobre el mismo
# peso. Por eso INCLINA la balanza y no obliga -- al sigiloso le siguen pudiendo pegar, igual que
# (Desde el 10/10 la Provocacion SI fuerza: ver provocador_de en _elegir_objetivo_enemigo. Aqui sigue pesando para el
# reparto de la excelia y para lo que no pasa por ahi.)
#
# 'atacante': EN EL MAPA la Provocacion solo pesa para los enemigos que pillo su huella (Combatant.provocados).
# Sin atacante (el reparto de la excelia) o sin lista (la fila), pesa para todos.
func _peso_aggro(c: Combatant, atacante: Combatant = null) -> float:
	var provoca: bool = c.provocar_turnos > 0 and (atacante == null or c.provocados.is_empty()
		or atacante in c.provocados)
	var w: float = c.aggro_base * ((c.prov_peso if c.prov_peso > 0.0 else PROVOCA_PESO) if provoca else 1.0) * c.status_aggro_mult()
	if c.defiende_boton:   # (30/11) ATRAER (escudo grande, boton Defender)
		w *= 1.0 + c.fac_e("atraer")
	if c.aggro_extra_turnos > 0 and c.aggro_extra > 0.0:   # (01/12) AQUI ESTOY YO (Grito de aliento)
		w *= c.aggro_extra
	# SIN UN ENEMIGO CONCRETO (el reparto de la excelia de Resistencia) se queda como siempre.
	if atacante == null or not _pantalla._enemies.has(atacante):
		return w
	# SU TABLA DE AMENAZA: tu cuota de lo que le han hecho entre todos los que siguen en pie.
	var total: float = 0.0
	for k in atacante.amenaza.keys():
		if is_instance_valid(k) and (k as Combatant).is_alive():
			total += float(atacante.amenaza[k])
	if total > 0.0:
		var cuota: float = float(atacante.amenaza.get(c, 0.0)) / total
		w *= 1.0 + AMENAZA_PESO * cuota * float(_pantalla._aliados_vivos().size())
	if atacante.ecolocaliza and c.en_sigilo():
		w = w / maxf(c.status_aggro_mult(), 0.01) * ECO_SIGILO
	elif atacante.todo_lo_ve and c.en_sigilo():
		w = w / maxf(c.status_aggro_mult(), 0.01)   # el de mil ojos: el sigilo no le esconde a nadie
	if atacante.emboscada_mult != 1.0 and c.has_status(StatusEffects.Id.PEGAJOSO):
		w *= EMBOSCADA_PESO
	if atacante.evita_tanque and _pantalla._aliados_vivos().size() > 1 and atacante.primero_en_amenaza() == c:
		w *= EVITA_TANQUE
	if esta_preparando(c) and puede_interrumpir(atacante) and not provocado_por_otro(atacante, c):
		w *= INTERRUMPE_PESO
	# SED DE MANA (18/11, la Vidriada y la Madre): su mana MAXIMO frente a la media de los vivos, entre x0,5 y x2. Con tres
	# de 20 y un mago de 52, el mago sale x1,86 y los demas x0,71: va a por el.
	if atacante.sed_de_mana:
		w *= sed_de_mana_mult(c)
	return w


func sed_de_mana_mult(c: Combatant) -> float:
	return sed_de_mana_de(c, _pantalla._aliados_vivos())


# La cuenta, sin pantalla (la usa su prueba).
static func sed_de_mana_de(c: Combatant, vivos: Array) -> float:
	if vivos.is_empty():
		return 1.0
	var media: float = 0.0
	for a in vivos:
		media += (a as Combatant).max_mp
	media /= float(vivos.size())
	return clampf(c.max_mp / maxf(media, 0.01), StatusEffects._TTextosEstado.SED_MANA_MIN, StatusEffects._TTextosEstado.SED_MANA_MAX)


# ¿'c' esta cargando una habilidad o recitando un conjuro? (lo que se le puede cortar)
func esta_preparando(c: Combatant) -> bool:
	return c != null and (c.charging != null or _pantalla._casteos.has(c))


# La habilidad LISTA de 'e' que corta lo que otro prepara: la que aturde, la que desplaza a lo grande (tiron >=
# Pantalla.DESPLAZA_CORTA) o la carga que arrolla. null si no tiene ninguna lista.
func habilidad_que_interrumpe(e: Combatant) -> AbilityData:
	if e == null or e.silenciado():
		return null
	for ab in e.habilidades:
		var a: AbilityData = ab
		if not e.ability_ready(a) or a.invoca_cantidad > 0:
			continue
		if absf(a.tiron) >= _pantalla.control_golpe.DESPLAZA_CORTA or (a.carga and a.atraviesa):
			return a
		for ef in a.efectos:
			if ef != null and int(ef.get("estado")) == StatusEffects.Id.ATURDIDO:
				return a
	return null


# ¿Tiene con que interrumpir? Una habilidad lista de las de arriba, o un basico que aturde.
func puede_interrumpir(e: Combatant) -> bool:
	return e != null and (habilidad_que_interrumpe(e) != null or e.aturdir_base > 0.0)


# ¿A 'e' le esta provocando alguien que no es 'c'? Entonces va a por el provocador, no a cortarle nada a 'c'.
func provocado_por_otro(e: Combatant, c: Combatant) -> bool:
	for d in _pantalla._aliados_vivos():
		if d != c and d.provocar_turnos > 0 and (d.provocados.is_empty() or e in d.provocados):
			return true
	return false


# LA HABILIDAD CON LA QUE 'e' IRIA A CORTARLE a 'obj' lo que prepara (null si no toca: no prepara nada, no tiene
# con que, o le provoca otro). _enemy_turn la prefiere a la tirada de siempre.
func habilidad_para_interrumpir(e: Combatant, obj: Combatant) -> AbilityData:
	if not esta_preparando(obj) or provocado_por_otro(e, obj):
		return null
	return habilidad_que_interrumpe(e)


# CUANTA AMENAZA GENERA 'quien' por cada punto: la de su escudo (Combatant.amenaza_gen: 2,5 / 3,25 / 4 del pequeño
# al grande, decision del usuario: el tanque actua menos y pega menos) y la mitad en sigilo.
func generacion_amenaza(quien: Combatant) -> float:
	if quien == null:
		return 1.0
	return quien.amenaza_gen * (AMENAZA_SIGILO if quien.en_sigilo() else 1.0)


# PARAR TAMBIEN SE NOTA: 'defensor' (de los tuyos) ha parado 'parado' puntos de un golpe de 'enemigo'.
func amenaza_por_parar(defensor: Combatant, enemigo: Combatant, parado: float) -> void:
	if defensor == null or enemigo == null or parado <= 0.0 or not _pantalla._aliados.has(defensor) \
			or not _pantalla._enemies.has(enemigo):
		return
	enemigo.sumar_amenaza(defensor, parado * AMENAZA_PARAR * generacion_amenaza(defensor))


# CURAR TAMBIEN SE NOTA: la mitad de lo curado, repartida entre todos los enemigos vivos. El curandero no pasa
# desapercibido, pero pega menos que pegar.
func amenaza_por_cura(sanador: Combatant, cura: float) -> void:
	if sanador == null or cura <= 0.0 or not _pantalla._aliados.has(sanador):
		return
	var vivos: Array = _pantalla._vivos()
	if vivos.is_empty():
		return
	var parte: float = cura * AMENAZA_CURA * generacion_amenaza(sanador) / float(vivos.size())
	for e in vivos:
		(e as Combatant).sumar_amenaza(sanador, parte)


# LA PROVOCACION: a los que pillo (o a todos, en la fila) les pone a 'quien' un poco por encima del primero de su
# tabla. Ademas sigue pesando PROVOCA_PESO mientras dure.
func provocar_amenaza(quien: Combatant, enemigos: Array) -> void:
	if quien == null:
		return
	for e in (enemigos if not enemigos.is_empty() else _pantalla._vivos()):
		var c: Combatant = e
		var top: float = 0.0
		for k in c.amenaza.keys():
			top = maxf(top, float(c.amenaza[k]))
		c.amenaza[quien] = maxf(float(c.amenaza.get(quien, 0.0)), top * AMENAZA_PROVOCA + 1.0)


func _peso_aggro_total() -> float:
	var total: float = 0.0
	for c in _pantalla._aliados_vivos():
		total += _peso_aggro(c)
	return total


# CUANTA Resistencia entrena 'obj' por encajar un golpe, comparado con lo que entrenaria si el
# aggro no existiera. Ver el bloque de constantes en game.gd (RESIS_COMPENSA_K y compania):
#   - Al que el tanque protege le llegan pocos golpes -> se le compensa fuerte.
#   - Al tanque le llegan muchos pero mermados -> se le compensa poco (ya gana por frecuencia).
# Con un solo aliado vivo, o sin escudo ni Provocar, devuelve 1.0: nada cambia respecto a antes.
func _mult_resistencia_aggro(obj: Combatant) -> float:
	var vivos: Array[Combatant] = _pantalla._aliados_vivos()
	if vivos.size() < 2:
		return 1.0
	var total: float = _peso_aggro_total()
	if total <= 0.0:
		return 1.0
	var cuota: float = _peso_aggro(obj) / total
	var justa: float = 1.0 / float(vivos.size())
	if cuota <= 0.0:
		return 1.0
	if cuota < justa:
		# Le pegan MENOS de lo que le tocaria: el mago detras del escudo.
		var deficit: float = clampf(1.0 - cuota / justa, 0.0, 1.0)
		return 1.0 + Game.RESIS_COMPENSA_K * pow(deficit, Game.RESIS_APORTE_EXP)
	# Le pegan MAS de lo que le tocaria: el que va tapado y plantado delante.
	var exceso: float = clampf(1.0 - justa / cuota, 0.0, 1.0)
	return 1.0 + Game.RESIS_TANQUE_K * pow(exceso, Game.RESIS_APORTE_EXP)


# --- EL ALCANCE, que ahora vive en combat_geometria.gd -----------------------------------------
# Lo de "a quien MAS alcanza" se mudo a su propio tema (`geo`) porque es la unica pieza del combate
# que depende de COMO estan colocados los combatientes: cambiando esa pieza se puede pelear en el
# mapa con posiciones de mundo sin tocar una sola linea de daño. Aqui se quedo lo que decide a quien
# se pega por AMENAZA (aggro, provocacion, cobertura), que no mira el sitio de nadie.
#
# Estos cuatro nombres NO se mueven: son la puerta por la que entran combat_magia, combat_enemigos y
# tools/prueba_formacion_combate.gd. Delegan y ya.
func _adyacentes_vivos(principal: Combatant) -> Array[Combatant]:
	return _pantalla.geo._adyacentes_vivos(principal)


func _objetivos_area(spell: SpellData, principal: Combatant) -> Array:
	return _pantalla.geo._objetivos_area(spell, principal)


func _adyacentes_aliados_vivos(principal: Combatant) -> Array[Combatant]:
	return _pantalla.geo._adyacentes_aliados_vivos(principal)


func _objetivos_area_aliados(ab: AbilityData, principal: Combatant) -> Array:
	return _pantalla.geo._objetivos_area_aliados(ab, principal)
