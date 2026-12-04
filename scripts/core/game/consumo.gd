# ============================================================
# CONSUMIBLES, CEBOS, POCIONES Y MUNICION
# ============================================================
extends Node


# Probabilidad de que el cebo SE GASTE al cobrar una pieza. Un cebo aguanta ~3 piezas.
#
# Estaba en 0.80 (o sea: 1,25 peces por cebo) de cuando pescar era bajar al charco, sacar UNO y
# volverte al mundo. Con el bucle de ahora -cobras y vuelves directo a la mira- eso son cuatro o
# cinco piezas en un minuto seguido: comprabas cuatro cebos y se te iban en lo que dura un rato de
# pesca, sin tiempo de notar que los estabas gastando. Un cebo tiene que durar lo que dura trabajar
# un sitio del agua, no una mordida.
const CEBO_GASTO := 0.30
# Lo que suma el rango de Cocina a la POTENCIA del plato (a rango S). Es el segundo efecto del
# desarrollo, el hermano de la subida de escalon de la Mezcla: no se puede copiar esa porque los
# platos T1 y T2 no forman cadena en los .tres (no hay `pocion_base` entre ellos).
const COCINA_POTENCIA_MAX := 0.25   # PROVISIONAL: cuanto sube por poción fabricada

# La municion de material que hay en la BOLSA para esta arma (WeaponData.Tipo): [{md, n}], de la que pega
# mas a la que menos.
func municion_en_bolsa(arma: int) -> Array:
	var cuenta: Dictionary = {}
	for it in Game.bolsa.montones():
		var md: MunicionData = it.data as MunicionData
		if md != null and md.arma == arma:
			cuenta[md] = int(cuenta.get(md, 0)) + int(it.n)
	var out: Array = []
	for md in cuenta:
		out.append({"md": md, "n": int(cuenta[md])})
	out.sort_custom(func(a, b): return float(a["md"].dano_bonus) > float(b["md"].dano_bonus))
	return out

# SACA de la bolsa hasta 'n' de 'md', de la MEJOR calidad a la peor, y devuelve sus calidades en ese orden.
func sacar_municion_de_bolsa(md: MunicionData, n: int) -> Array:
	# El enum de calidad NO va en orden (INTACTO es 0 y PURO 4): se recorre por su rango de verdad.
	var cals: Array = []
	for cal in [MaterialItem.Calidad.PURO, MaterialItem.Calidad.INTACTO, MaterialItem.Calidad.NORMAL,
			MaterialItem.Calidad.DANADO, MaterialItem.Calidad.ROTO]:
		var q: int = Game.bolsa.quitar_material(md, int(cal), n - cals.size())
		for k in q:
			cals.append(int(cal))
		if cals.size() >= n:
			break
	return cals

# Devuelve a la BOLSA municion [[MunicionData, calidad]] (lo que se cargo y no se disparo).
func devolver_municion_a_bolsa(lista: Array) -> void:
	for par in lista:
		var md: MunicionData = par[0] as MunicionData
		if md != null:
			Game.bolsa.anadir_de(md, int(par[1]))

# ¿Lleva un ARCO o una BALLESTA en la principal? Es lo que hace que el ataque del mapa dispare de lejos.
# Devuelve a la bolsa la municion cargada que el arma de ahora no dispara (cambiar de arco a ballesta o a otra).
func _soltar_municion_que_no_encaja(p: PersonajeData) -> void:
	if p.municion_cargada.is_empty():
		return
	var md: MunicionData = load(String(p.municion_cargada.get("ruta", ""))) as MunicionData
	var w: WeaponData = p.equipped_main as WeaponData
	if md != null and w != null and int(w.tipo) == md.arma:
		return
	var lista: Array = []
	if md != null:
		for cal in (p.municion_cargada.get("cals", []) as Array):
			lista.append([md, int(cal)])
	devolver_municion_a_bolsa(lista)
	p.municion_cargada = {}

func lleva_arma_distancia(pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	return p != null and Forge.es_de_distancia(p.equipped_main)

func lleva_arma_magica(pj: PersonajeData = null) -> bool:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	return Game.forja._es_arma_magica(p.equipped_main) or Game.forja._es_arma_magica(p.equipped_off)

# --- OBJETOS / pociones ---
# UN LIBRO QUE YA TE HAS LEIDO NO ENTRA EN LA BOLSA: se convierte en monedas al vuelo y se avisa.
#
# El problema que resuelve es de sitio, no de dinero: las curiosidades del gacha son el 65% de lo que
# cae, se leen UNA vez y despues no valen para nada, asi que la bolsa se llenaba de libros muertos que
# habia que ir vendiendo a mano de uno en uno. Sin esto, media pestaña de consumibles eran tomos ya
# leidos.
#
# DOS MOTIVOS PARA QUE UN LIBRO SE VENDA SOLO, y no son el mismo:
#
#   1. YA ESTA LEIDO. Criterio: 'tocho_aporta_algo'. Un grimorio y un tomo de sabiduria SIEMPRE
#      entran aunque los tengas leidos, y cada uno por su motivo -- el grimorio se lo puede estudiar
#      OTRO del grupo, y el sabio suelta excelia CADA VEZ que se lee.
#
#   2. YA TIENES UNO EN LA BOLSA, y es una CURIOSIDAD. Ahi el tope es UNA copia: leerla la mete en la
#      biblioteca y a partir de eso la segunda no sirve para nada, ni siquiera para otro personaje
#      (la biblioteca es de la partida, no de nadie -- ver Game.biblioteca).
#
#      Y ESTE TOPE ES SOLO PARA LAS CURIOSIDADES, a proposito. Un grimorio repetido se acumula porque
#      es la unica forma de enseñar el mismo hechizo a varios compañeros; un tomo de sabiduria se
#      acumula porque cada lectura vale excelia. Poner el tope a los tres se cargaria las dos cosas.
#
# Va aqui, en el embudo por el que entra TODO consumible, y no en el gacha ni en la recogida: si se
# pusiera en cada sitio, el dia que alguien añada una via nueva (un cofre, un encargo, un regalo por
# red) se olvidaria de ponerlo y la bolsa volveria a llenarse por ahi.
#
# Devuelve las MONEDAS pagadas (0 si entro todo). Si llegan varios de golpe y solo cabe uno, entra
# ese y se venden los demas.
func add_consumable(c: ConsumableData, n: int = 1) -> int:
	if c == null or n <= 0:
		return 0
	var caben: int = n
	var motivo: String = ""
	if not Game.gacha.tocho_aporta_algo(c):
		caben = 0
		motivo = "ya leído"
	elif _tope_una_copia(c):
		caben = maxi(0, 1 - int(Game.consumables.get(c, 0)))
		motivo = "ya tienes uno"
	var sobran: int = n - caben
	if caben > 0:
		Game.consumables[c] = int(Game.consumables.get(c, 0)) + caben
	if sobran <= 0:
		return 0
	var pago: int = Game.tienda.precio_venta_consumible(c) * sobran
	Game.tienda.ingresar(pago)
	print("[libro] '%s' (%s): se venden %d por %d." % [c.nombre, motivo, sobran, pago])
	Game.recolectar._aviso_recogida("%s (%s)  +%d monedas" % [c.nombre, motivo, pago], sobran, "")
	return pago


# ¿Este libro esta limitado a UNA copia en la bolsa? Solo las curiosidades: ver el motivo 2 de
# add_consumable. Un grimorio (lleva hechizo) y un tomo de sabiduria (da excelia) no lo estan.
func _tope_una_copia(c: ConsumableData) -> bool:
	return c != null and c.es_tocho() and not c.es_tomo_sabio()

# Quita hasta n unidades de un consumible; devuelve cuantas quito de verdad (para el cofre multi).
func quitar_consumible(c: Resource, n: int) -> int:
	if c == null:
		return 0
	var tengo: int = int(Game.consumables.get(c, 0))
	var quita: int = mini(tengo, maxi(0, n))
	if quita <= 0:
		return 0
	if tengo - quita <= 0:
		Game.consumables.erase(c)
		_soltar_cebo_si_era(c)
	else:
		Game.consumables[c] = tengo - quita
	return quita

# Si se acaba el cebo que llevas en el anzuelo, fuera del anzuelo tambien: dejarlo puesto seguia
# atrayendo peces con un cebo que ya no tienes. Va AQUI, en los dos sitios por donde sale un consumible
# (quitar y gastar), porque el cebo se iba por caminos que no lo miraban: venderlo en la tienda o
# meterlo en el cofre del hogar.
func _soltar_cebo_si_era(c: Resource) -> void:
	if c != null and Game.cebo_activo == c:
		Game.cebo_activo = null

# Total de pociones en el inventario (para el contador del HUD).
func consumibles_total() -> int:
	var t: int = 0
	for c in Game.consumables:
		t += int(Game.consumables[c])
	return t

# Quita 1 unidad de una poción (true si habia). Limpia la clave al llegar a 0.
func gastar_consumible(c: ConsumableData) -> bool:
	var n: int = int(Game.consumables.get(c, 0))
	if n <= 0:
		return false
	n -= 1
	if n <= 0:
		Game.consumables.erase(c)
		_soltar_cebo_si_era(c)
	else:
		Game.consumables[c] = n
	return true

# --- CEBOS DE PESCA ---
# Recupera el cebo puesto al cargar una partida. Se llama DESPUES de rellenar `consumables`, porque
# solo se restaura si de verdad te quedan unidades: una partida vieja (sin el campo) o un .tres que
# ya no exista se quedan en null y pescas a pelo, sin un solo error por consola.
func _cargar_cebo(ruta: String) -> void:
	Game.cebo_activo = null
	# El exists() no sobra: load() de una ruta que ya no esta escupe un ERROR por consola aunque
	# luego devuelvas null, y una partida vieja que apunte a un .tres retirado no es un fallo.
	if ruta == "" or not ResourceLoader.exists(ruta):
		return
	var c: Resource = load(ruta)
	if c is ConsumableData and (c as ConsumableData).es_cebo() and int(Game.consumables.get(c, 0)) > 0:
		Game.cebo_activo = c


# Los cebos del inventario, ordenados de menos a mas radio: es lo que pinta el menu del estanque.
func cebos() -> Array:
	var lista: Array = []
	for c in Game.consumables:
		if c != null and int(Game.consumables[c]) > 0 and (c as ConsumableData).es_cebo():
			lista.append(c)
	lista.sort_custom(func(a, b): return a.cebo_radio < b.cebo_radio)
	return lista


# Poner (o quitar, con null) el cebo del anzuelo. No gasta nada: ponerlo y quitarlo es gratis, lo
# que cuesta es PESCAR con el.
func poner_cebo(c: ConsumableData) -> void:
	if c != null and (not c.es_cebo() or int(Game.consumables.get(c, 0)) <= 0):
		return
	Game.cebo_activo = c


# Radio de atraccion efectivo del anzuelo ahora mismo, en px. 0 = sin cebo, o sea sin atraccion.
func cebo_radio() -> float:
	return Game.cebo_activo.cebo_radio if Game.cebo_activo != null else 0.0


# Tirar el dado del cebo AL COBRAR una pieza. Devuelve el aviso para el toast ("" si no hay nada que
# decir). Se llama SOLO desde FishingSpot._cobrar: si el pez se escapa o recoges el sedal no se
# gasta, que es lo que impide que fallar el tiron te cueste dos veces.
func gastar_cebo_al_cobrar() -> String:
	if Game.cebo_activo == null:
		return ""
	if randf() >= CEBO_GASTO:
		return ""   # se ha aguantado en el anzuelo
	var c: ConsumableData = Game.cebo_activo
	gastar_consumible(c)
	if int(Game.consumables.get(c, 0)) > 0:
		return ""
	Game.cebo_activo = null
	return "Se te ha acabado el cebo (%s)." % c.nombre


# USAR un consumible del inventario (lo que hace el boton "Usar"): una poción se BEBE, un
# grimorio se ESTUDIA y una piedra de retorno te SACA al pueblo. Punto unico para que la UI no
# tenga que saber cual es cual.
# 'pj' = a QUIEN se le da (null = el lider). Una poción se le puede dar a cualquiera del grupo;
# un grimorio lo estudia ese mismo personaje; la piedra de retorno saca a todos igual.
func usar_consumible(c: ConsumableData, pj: PersonajeData = null) -> bool:
	if c == null:
		return false
	if c.es_vuelta_pueblo():
		return await volver_al_pueblo_con_objeto(c)
	# Un cebo no se "usa": se PONE, y solo hay un sitio donde eso significa algo (el estanque). Aqui
	# se planta para que el boton de Usar del inventario no se lo trague sin hacer nada.
	if c.es_cebo():
		return false
	if c.es_grimorio():
		return await aprender_de_grimorio(c, pj)
	# El TOCHO va ANTES que el plato y la poción y DESPUES del grimorio: un tocho no lleva hechizo
	# (si lo llevara seria un grimorio de verdad) y tiene los campos de poción a 0, asi que si cayera
	# al final se lo tragaria beber_pocion_fuera y no pasaria nada al pulsar Leer.
	if c.es_tocho():
		return await leer_tocho(c, pj)
	# El ANTIDOTO va por la misma puerta que el plato aunque se beba: los dos ponen un estado y ya,
	# y beber_pocion_fuera lo rechazaria de plano -- su primer filtro es "¿te hace falta vida o
	# mana?", y un antidoto no da ni lo uno ni lo otro.
	if c.es_plato() or c.es_brebaje_de_estado():
		return await comer_plato(c, pj)
	return await beber_pocion_fuera(c, pj)


# COMERSE UN PLATO (cocina). Le pone su estado largo (20 min) al que elijas del grupo, y solo a el:
# cada uno come lo suyo. Va por la ficha (PersonajeData.estados) y no por un Combatant porque esto
# pasa POR EL MAPA; al entrar en combate, restaurar_estados_de_ficha se lo lleva a la pelea solo.
#
# Solo se puede llevar UN plato puesto: comer otro sustituye al anterior. La exclusion NO se hace
# aqui —se hace en Combatant.apply_status por la "familia" del estado— para que valga igual comiendo
# en el mapa que comiendo en mitad de una pelea.
func comer_plato(c: ConsumableData, pj: PersonajeData = null) -> bool:
	if c == null or not (c.es_plato() or c.es_brebaje_de_estado()):
		return false
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	if p == null:
		return false
	if not await Net.cartera.gastar(c):   # (04/12) lo gasta la sala; el efecto, aqui (tanda 4)
		return false
	# Se monta un Combatant de usar y tirar SOLO para reutilizar apply_status: es quien sabe de
	# inmunidades, de familias excluyentes y de stack_modes. Duplicar esa logica aqui seria pedir que
	# comer por el mapa y comer en combate acabaran comportandose distinto.
	var c_tmp := Combatant.new(p.nombre, 1, Game.ficha.abilities_de(p), 1.0, 1.0, 1.0, 1.0)
	StatusEffects._TInstancias.aplicar_a(c_tmp, p.estados)
	# COCINA: el segundo efecto del desarrollo del cocinero. Se aplica AQUI y no al cocinar porque el
	# inventario apila por instancia de ConsumableData: sellar la potencia en el plato obligaria a
	# duplicar el recurso por cada rango y cada plato dejaria de apilar con los demas. La lectura es
	# "sabes cocinar, tu comida alimenta mas", y sube con el rango como todo lo demas.
	#
	# El bono del cocinero solo vale para la COMIDA: saber guisar no te hace mejor el antidoto.
	var escala: float = c.escala_efecto
	if c.es_plato():
		escala *= 1.0 + COCINA_POTENCIA_MAX * Game.materiales_taller.cocina_activa()
	for ap in c.efectos:
		if ap == null:
			continue
		c_tmp.apply_status(int(ap.estado), int(ap.turns), float(ap.magnitud),
			maxi(1, int(ap.stacks)), false, int(ap.cap), float(ap.mult), escala)
	p.estados = StatusEffects._TInstancias.estados_que_salen(c_tmp.statuses)
	Game.estados_mapa.refrescar_cache_estados(p)
	if c.es_plato():
		print("[cocina] %s se come %s" % [p.nombre, c.nombre])
	else:
		print("[objeto] %s se bebe %s" % [p.nombre, c.nombre])
	return true


# NOMBRE del plato que lleva puesto 'p', o "" si va sin comer. Para que el inventario avise de a
# quien le vas a tirar el plato que ya tenia (solo cabe uno).
func plato_puesto(p: PersonajeData) -> String:
	if p == null:
		return ""
	for d in p.estados:
		var def_: Dictionary = StatusEffects.def(int(d.get("id", -1)))
		if String(def_.get("familia", "")) == "plato":
			return String(def_.get("nombre", "?"))
	return ""


# VOLVER AL PUEBLO con un objeto (piedra de retorno): la comodidad que antes solo daba la puerta
# del piso del boss (dungeon_exit.gd), ahora comprada en la tienda. Solo DENTRO de la mazmorra y
# solo hasta el piso de alcance del objeto: mas hondo no te saca. Si no vale, NO se gasta (un
# objeto caro no se quema por un clic tonto, igual que el grimorio).
func volver_al_pueblo_con_objeto(c: ConsumableData) -> bool:
	if c == null or not c.es_vuelta_pueblo():
		return false
	# En combate/extraccion no: escaparse de una pelea con un clic seria un exploit. Hoy el
	# inventario ya no abre con un layer activo, pero esto no depende de que eso siga asi.
	if Game._active_layer != null:
		print("[retorno] No en mitad de un combate.")
		return false
	var piso: Node = get_tree().get_first_node_in_group("dungeon_floor")
	if piso == null:
		print("[retorno] Ya estas en el pueblo.")
		return false
	if Game.current_floor > c.piso_max_vuelta:
		print("[retorno] %s no llega tan hondo: alcanza hasta el piso %d y estas en el %d." % [
			c.nombre, c.piso_max_vuelta, Game.current_floor])
		return false
	if not await Net.cartera.gastar(c):   # (04/12) lo gasta la sala; el efecto, aqui (tanda 4)
		return false
	var desde: int = Game.current_floor
	Game.menus_juego.cerrar_menu()   # lo usas DESDE el inventario: sin esto llegas al pueblo congelado y en pausa
	print("[retorno] Usas %s y vuelves al pueblo desde el piso %d." % [c.nombre, desde])
	# MULTIJUGADOR: la piedra tiene que salir POR DONDE SALEN LAS DEMAS. Esta funcion cambiaba de
	# escena por su cuenta sin avisar a Net, y en sesion eso te dejaba fichado como DENTRO: seguias
	# siendo el dueño de tu piso (nadie mas lo simulaba), no entregabas su foto de bichos, no se
	# liberaban tus vetas, tu lugar seguia siendo "piso:N" y los demas veian tu avatar ahi abajo
	# mientras tu estabas en el pueblo. Y la expedicion no se cerraba jamas por esta via.
	# El VIAJE COMPARTIDO: los que estan dentro y a los que la piedra alcanza reciben la oferta
	# de subirse. Va ANTES de viajar, que despues ya estamos en otra escena.
	Net.jugadores.anunciar_retorno(c.piso_max_vuelta, Game.player_nombre)
	# Vuelves VIVO, asi que lo cartografiado esta bajada SE COMETE al mapa permanente (como por la puerta del piso
	# del boss), y la mazmorra NO se olvida: la piedra es un atajo a casa, no un reinicio.
	Game.mapa_visto.capturar_mapa()
	Game.mapa_visto.comprometer_mapa()
	Net.pisos.viajar_al_pueblo()   # se lleva la foto, suelta el piso, avisa al host y anuncia el lugar
	return true


# ============================================================
#  VIAJE COMPARTIDO DE LA PIEDRA (multijugador)
#  El que la gasta se va al instante; a los demas se les OFRECE subirse, gratis. La oferta se
#  guarda aqui y nada mas: quien decide cuando enseñarla es la UI (ver retorno_menu.gd), porque
#  hay que esperar a que el jugador este libre -- un modal encima de un combate es injugable.
# ============================================================

# {"quien": nombre del que la uso, "piso_max": hasta donde alcanza} o {} si no hay ninguna.
var oferta_retorno: Dictionary = {}

# Corre en el RECEPTOR (lo llama Net). Solo apunta la oferta. Si ya habia una, la nueva la pisa:
# dos piedras seguidas son un solo viaje, y el reloj vuelve a empezar.
func recibir_oferta_retorno(quien: String, piso_max: int) -> void:
	oferta_retorno = {"quien": quien, "piso_max": maxi(1, piso_max)}
	print("[retorno] %s ha usado una piedra de retorno (alcanza al piso %d)." % [quien, piso_max])


func hay_oferta_retorno() -> bool:
	return not oferta_retorno.is_empty()


func descartar_oferta_retorno() -> void:
	oferta_retorno = {}


# Subirse al viaje de otro: no cuesta piedra, pero SIGUE MANDANDO EL ALCANCE de la suya. Si has
# bajado por debajo de el desde que llego la oferta, esa piedra ya no te llega. Devuelve si viajas.
func aceptar_oferta_retorno() -> bool:
	if oferta_retorno.is_empty() or not Net.activo:
		return false
	var piso_max: int = int(oferta_retorno.get("piso_max", 1))
	if Game.current_floor > piso_max:
		print("[retorno] Esa piedra alcanza hasta el piso %d y estas en el %d." % [piso_max, Game.current_floor])
		descartar_oferta_retorno()
		return false
	if get_tree().get_first_node_in_group("dungeon_floor") == null:
		descartar_oferta_retorno()   # ya estas en el pueblo: la oferta sobra
		return false
	descartar_oferta_retorno()
	# Exactamente el mismo camino que el que gasto la piedra (y que la puerta del pueblo).
	Game.mapa_visto.capturar_mapa()
	Game.mapa_visto.comprometer_mapa()
	Net.pisos.viajar_al_pueblo()
	return true

# Estudia un grimorio: aprendes su hechizo y el libro se gasta. Si YA te lo sabias no se gasta: un
# libro caro no se quema por un clic tonto.
#
# LA CABEZA LLENA YA NO LO IMPIDE. Antes aprender y llevar puesto eran la misma lista, asi que con
# seis hechizos el libro no se podia ni abrir; ahora se aprende siempre (sin tope) y el tope es solo
# de lo que LLEVAS -- si no hay hueco, se queda aprendido y lo colocas cuando quieras desde la ficha
# del personaje.
func aprender_de_grimorio(c: ConsumableData, pj: PersonajeData = null) -> bool:
	if c == null or not c.es_grimorio():
		return false
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	if Game.saber.hechizos_sabidos(p).has(c.spell):
		print("[grimorio] %s ya se sabe %s: no abre el libro." % [p.nombre, c.spell.nombre])
		return false
	if not await Net.cartera.gastar(c):   # (04/12) lo gasta la sala; el efecto, aqui (tanda 4)
		return false
	# Un grimorio tambien es un LIBRO: su texto queda en la biblioteca igual que el de un tocho. Va
	# aqui y no en leer_tocho porque el grimorio nunca pasa por ahi (usar_consumible lo desvia antes),
	# y si no se apuntara, la unica seccion que de verdad te has ganado seria la unica que no sale.
	if c.en_biblioteca():
		Game.gacha.apuntar_en_biblioteca(c.tomo_id)
	var hueco: bool = not Game.saber.hechizos_llenos(p)
	Game.saber.aprender_hechizo(c.spell, p)
	if hueco:
		print("[grimorio] %s estudia %s y aprende %s (lleva %d/%d)." % [
			p.nombre, c.nombre, c.spell.nombre, Game.saber.hechizos_equipados(p).size(), Game.saber.MAX_HECHIZOS])
	else:
		print("[grimorio] %s aprende %s, pero ya lleva %d puestos: se queda sin equipar." % [
			p.nombre, c.spell.nombre, Game.saber.MAX_HECHIZOS])
	return true

# LEER UN TOCHO. Se gasta, su entrada queda apuntada en la biblioteca de la partida, y si es un
# "tomo de sabiduria" ademas suelta un pellizco de excelia MAGICA sobre quien lo lee.
#
# LOS REPETIDOS, que es donde los dos sabores dejan de comportarse igual:
#
#   - RELLENO ya leido: no pasa nada y NO SE GASTA. Su unico contenido era el texto, y el texto ya
#     lo tienes en la biblioteca; quemar el ejemplar no te daria nada a cambio. Se queda en la
#     bolsa y se vende por calderilla, que es para lo que sirve.
#   - SABIDURIA ya leido: SI se relee y SI se gasta, porque lo que da no es el texto sino la
#     excelia, y esa se cobra cada vez. Lo que no se repite es la entrada de la biblioteca: ya
#     estaba, y "lo tienes" no es una cantidad.
#
# EL GACHA NO REPARTE RELLENO REPETIDO (ver tocho_aporta_algo), asi que lo normal es que este caso
# no se de nunca. Pero se da por un camino que si es real: te tocan DOS ejemplares del mismo antes
# de leer ninguno —entonces los dos eran nuevos— y al leer el primero el segundo se queda sin uso.
# Para ese es este guardia. Sin el, el segundo se evaporaba sin dar nada.
#
# La excelia pasa por ganar() y no se escribe en ability_internal a pelo: ahi viven los rendimientos
# decrecientes y el multiplicador de desarrollo, que son los que hacen que esto no sea plano.
func leer_tocho(c: ConsumableData, pj: PersonajeData = null) -> bool:
	if c == null or not c.es_tocho():
		return false
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	if p == null:
		return false
	# El repetido de relleno se para ANTES de gastar_consumible: el orden importa, porque al reves
	# el libro desaparecia y encima no hacia nada.
	if not c.es_tomo_sabio() and Game.gacha.tomo_leido(c.tomo_id):
		print("[tocho] %s ya está en la biblioteca: no se abre otra vez." % c.nombre)
		return false
	if not await Net.cartera.gastar(c):   # (04/12) lo gasta la sala; el efecto, aqui (tanda 4)
		return false
	var nuevo: bool = not Game.gacha.tomo_leido(c.tomo_id)
	Game.gacha.apuntar_en_biblioteca(c.tomo_id)
	if c.es_tomo_sabio():
		# reto = 1.0: no hay enemigo contra el que medirse leyendo un libro. Lo que modera el
		# empujon es diminish_factor dentro de ganar(), que mira lo lejos que estas de tu nivel.
		Game.excelia.ganar("magia", 1.0, c.excelia_magia, 1.0, p)
		print("[tocho] %s lee %s y saca algo en claro (magia +%.0f base)." % [
			p.nombre, c.nombre, c.excelia_magia])
	else:
		print("[tocho] %s lee %s. No aprende nada." % [p.nombre, c.nombre])
	if nuevo:
		print("[tocho] biblioteca: %d tomos distintos." % Game.biblioteca.size())
	return true


# BEBER una poción FUERA de combate: arranca la cura/maná-por-tiempo (heal-over-time) de QUIEN
# se la bebe ('pj', null = el lider). La cola vive en su ficha, asi que cambiar de lider a mitad
# del goteo no se la lleva a otro. No hace nada si su efecto no sirve (vida llena en una de
# vida, maná lleno en una de maná). Devuelve true si bebio.
func beber_pocion_fuera(c: ConsumableData, pj: PersonajeData = null) -> bool:
	if c == null:
		return false
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	var maxhp: float = Game.numeros_jugador.player_max_hp(p)
	var maxmp: float = Game.numeros_jugador.player_max_mp(p)
	if p.current_hp < 0.0:
		p.current_hp = maxhp   # concreta la vida "llena"
	if p.current_mp < 0.0:
		p.current_mp = maxmp   # concreta el maná "lleno"
	# ¿Sirve de algo? La cura que YA VIENE DE CAMINO (heal_left) cuenta como vida: si el goteo
	# pendiente ya te va a llenar, otra poción no aporta nada y no se gasta. Sin esto, machacar
	# la tecla de recuperación óptima repartia otra ronda entera al grupo mientras la anterior
	# seguia cayendo (el goteo tarda sus segundos), y eso son pociones a la basura.
	var util_hp: bool = c.cura_hp() and (p.current_hp + p.heal_left < maxhp - 0.01)
	var util_mp: bool = c.da_mana() and (p.current_mp + p.mana_heal_left < maxmp - 0.01)
	if not util_hp and not util_mp:
		print("[objeto] A %s no le hace falta (o ya tiene cura en camino): no bebe la %s" % [
			p.nombre, c.nombre])
		return false
	if not await Net.cartera.gastar(c):   # (04/12) lo gasta la sala; el efecto, aqui (tanda 4)
		return false
	var partes: Array = []
	# CURACION RECIBIDA por estados (plato de Remedios / Herida profunda). Dentro del combate esto lo
	# hace Combatant.heal(), que es el paso unico de toda la cura; fuera no hay Combatant, asi que se
	# aplica AQUI, UNA vez, al encolar el goteo — y no en tick_heal, que corre en cada frame.
	var mult_cura: float = Game.estados_mapa.estados_mult_fuera(p, "heal_recv_mult")
	if c.cura_hp():
		var total: float = c.cura_efectiva(maxhp) * mult_cura
		p.heal_left += total
		p.heal_rate = maxf(p.heal_rate, c.cura_por_segundo(maxhp))
		p.heal_turnos += float(c.turnos)   # los turnos se SUMAN: dos de 3 turnos = 6
		partes.append("+%.0f vida" % total)
	if c.da_mana():
		var total_mp: float = c.mana_efectivo(maxmp)
		p.mana_heal_left += total_mp
		p.mana_heal_rate = maxf(p.mana_heal_rate, c.mana_por_segundo(maxmp))
		p.mana_heal_turnos += float(c.turnos)
		partes.append("+%.0f maná" % total_mp)
	print("[objeto] %s bebe %s: %s en el tiempo" % [p.nombre, c.nombre, ", ".join(partes)])
	return true

# RECUPERACIÓN ÓPTIMA (fuera de combate): atiende a TODO EL GRUPO de una pulsada, no solo al que
# va en cabeza (a nadie le apetece cambiar de lider tres veces para curar al equipo). A cada
# miembro al que le falte algo se le da la poción de VIDA de menor efecto que tengas y/o la de
# MANÁ de menor efecto: la que menos desperdicia. A quien no le falte nada no se le gasta nada.
# Pulsa otra vez para seguir rellenando. Devuelve true si bebio alguien.
func beber_optima() -> bool:
	var atendidos: Array = []
	for p in Game.party:
		var bebio_pj: bool = false
		var pv: ConsumableData = _pocion_menor_util(true, p)
		if pv != null and await beber_pocion_fuera(pv, p):
			bebio_pj = true
		var pm: ConsumableData = _pocion_menor_util(false, p)
		if pm != null and await beber_pocion_fuera(pm, p):
			bebio_pj = true
		if bebio_pj:
			atendidos.append(p.nombre)
	if atendidos.is_empty():
		print("[objeto] Recuperación óptima: nada que recuperar o sin pociones útiles.")
		return false
	print("[objeto] Recuperación óptima: %s" % ", ".join(atendidos))
	return true

# La poción de VIDA (es_vida=true) o de MANÁ (false) de MENOR efecto que tengas en stock
# (menos desperdicio); null si no tienes de ese tipo. El efecto se mide contra los maximos de
# 'pj' (null = el lider): la misma poción desperdicia distinto segun a quien se la des.
func _pocion_menor_util(es_vida: bool, pj: PersonajeData = null) -> ConsumableData:
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	var mejor: ConsumableData = null
	var mejor_val: float = INF
	for c in Game.consumables.keys():
		if int(Game.consumables[c]) <= 0:
			continue
		if es_vida and not c.cura_hp():
			continue
		if not es_vida and not c.da_mana():
			continue
		var val: float = c.cura_efectiva(Game.numeros_jugador.player_max_hp(p)) if es_vida else c.mana_efectivo(Game.numeros_jugador.player_max_mp(p))
		if val < mejor_val:
			mejor_val = val
			mejor = c
	return mejor

# Ritmo (vida/seg) al que se cura por el mapa la Regeneración ARRASTRADA de un combate
# (no cae de golpe, coherente con el HoT de las pociones). PROVISIONAL.
const CARRY_HEAL_RATE := 6.0

# RESPALDO: en cuantos turnos se reparte una cola de la que no sabemos los turnos (una partida
# vieja, o cura llegada por una via que no lleva la cuenta). Lo normal es NO usarlo: la cola sabe
# sus turnos (PersonajeData.heal_turnos) y se arrastra con ellos. PROVISIONAL.
const POCION_ARRASTRE_TURNOS := 3

# En cuantos TURNOS entra al combate una cola de cura pendiente. Los turnos de las pociones se
# suman y se gastan con la cura, asi que esto es "lo que le quedaba": dos pociones de 3 turnos con
# el 80% sin gotear entran en 5 turnos (0.8 x 6), no en 3. Antes eran 3 FIJOS, y eso convertia
# beber fuera y entrar en un curaton al doble de ritmo que beber dentro: prebeber salia gratis y
# ademas mejor, justo lo contrario de lo que se busca (beber en combate te cuesta el turno).
func _turnos_de_cola(turnos_pendientes: float) -> int:
	if turnos_pendientes <= 0.0:
		return POCION_ARRASTRE_TURNOS
	return maxi(1, roundi(turnos_pendientes))

# Arrastra a la cura FUERA de combate la Regeneración que le quedaba pendiente a 'pj' (null = el
# lider) al terminar el combate (la llama combat.gd por cada superviviente). Asi una poción a
# medias no se pierde, y la de cada uno vuelve a SU cola.
# 'turnos' = los que le quedaban a la Regeneración dentro (Combatant.regen_turnos_pendientes).
# Viajan con la cura para que, si vuelves a entrar en combate, la cola no se recomprima.
func arrastrar_regen(total: float, pj: PersonajeData = null, turnos: int = 0) -> void:
	if total <= 0.0:
		return
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	p.heal_left += total
	p.heal_rate = maxf(p.heal_rate, CARRY_HEAL_RATE)
	p.heal_turnos += float(turnos if turnos > 0 else POCION_ARRASTRE_TURNOS)
	print("[objeto] %s arrastra %.1f de cura pendiente al salir del combate (%.1f/s)" % [
		p.nombre, total, CARRY_HEAL_RATE])

# Igual que arrastrar_regen pero para el MANÁ pendiente de una poción de maná (KAN-56/57).
func arrastrar_regen_mana(total: float, pj: PersonajeData = null, turnos: int = 0) -> void:
	if total <= 0.0:
		return
	var p: PersonajeData = pj if pj != null else Game.grupo.lider()
	p.mana_heal_left += total
	p.mana_heal_rate = maxf(p.mana_heal_rate, CARRY_HEAL_RATE)
	p.mana_heal_turnos += float(turnos if turnos > 0 else POCION_ARRASTRE_TURNOS)
	print("[objeto] %s arrastra %.1f de maná pendiente al salir del combate (%.1f/s)" % [
		p.nombre, total, CARRY_HEAL_RATE])
