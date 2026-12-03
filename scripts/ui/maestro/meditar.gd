# ============================================================
# MEDITAR: cuantas, x1 y x10, el cupo concedido, la tirada, guardarla, la musica, el ritual y el amago
# (tema de maestro_menu.gd; llega a la capa por _menu)
# ============================================================
extends RefCounted

const GachaRitual = preload("res://scripts/ui/gacha_ritual.gd")
const Mod = preload("res://scripts/ui/maestro_menu.gd")

var _menu   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_menu = capa


# El singular, a mano: "en 1 tiradas" canta, y esta linea se lee una vez por tirada.
func _cuantas(n: int) -> String:
	if n <= 0:
		return "¡la siguiente!"
	if n == 1:
		return "en 1 tirada"
	return "en %d tiradas" % n

func _meditar_x1() -> void:
	_meditar(1)


func _meditar_x10() -> void:
	_meditar(10)


# UNA TANDA DE TIRADAS. Cobra UNA VEZ por la tanda (por eso la x10 puede tener descuento) y despues
# tira: Game.gacha.tirar_meditacion no cobra ni entrega nada a proposito, para que se pueda tirar diez mil
# veces en el visor sin tocar la partida.
func _meditar(cuantas: int) -> void:
	if _menu._de_encargo_avisa(_menu._pj()):
		return
	# EL CUPO SE PIDE ANTES DE COBRAR, y esto no es manía: en un mundo compartido las 30 tiradas del
	# novato las lleva el HOST, asi que cobrar primero y preguntar despues es pagar 4500 y que te
	# digan que no quedan. Ademas la respuesta puede ser PARCIAL (pides 10, quedan 3), y entonces
	# tanto el precio como el numero de tiradas son otros.
	if int(Game.gacha.banner(_menu._banner_idx).get("cupo", 0)) > 0:
		_pidiendo_cupo = cuantas
		Net.hogar.pedir_tiradas_novato(cuantas)
		return
	# Sin cupo, 'ya' da igual (esos banners no tienen tiradas gratis) pero se pasa el de verdad: el
	# dia que un banner grande regale la primera, esta linea ya esta bien.
	_meditar_ya(cuantas, Game.gacha.gacha_precio_tanda(_menu._banner_idx, Net.hogar.tiradas_novato_visibles(), cuantas))


# Lo que el host (o yo mismo, en solitario) me ha concedido del cupo. 'k' puede ser MENOS de lo que
# pedi, y entonces se tira y se cobra por lo concedido, nunca por lo pedido.
func _cupo_concedido(k: int) -> void:
	var pedidas: int = _pidiendo_cupo
	_pidiendo_cupo = 0
	if pedidas <= 0:
		return
	if k <= 0:
		_menu._aviso = "Este rito ya se ha agotado en este mundo."
		_menu._aviso_ok = false
		_menu._rebuild()
		return
	# EL PRECIO SE CALCULA CON LO CONCEDIDO Y CON LO YA GASTADO, no con lo pedido: el host acaba de
	# apuntar las k tiradas, asi que las de esta tanda son las que van de 'ya + 1' a 'ya + k' -- y ahi
	# dentro puede estar la primera del mundo, que es gratis. (El descuento del pack solo sale si se
	# pagan las diez; eso lo decide Game.gacha.gacha_precio_tanda.)
	var ya: int = maxi(0, Net.hogar.tiradas_novato_visibles() - k)
	var precio: int = Game.gacha.gacha_precio_tanda(_menu._banner_idx, ya, k)
	if k < pedidas:
		_aviso_cupo_corto = k
	_meditar_ya(k, precio)


# EL NUMERO DE TIRADA DEL MUNDO de la ULTIMA de esta tanda. Hace falta para saber cual de las diez es
# la que cierra el cupo y se lleva el garantizado de despedida: Game.gacha.tirar_meditacion no puede
# mirarlo por su cuenta porque en una x10 valdria lo mismo en las diez llamadas.
var _pidiendo_cupo: int = 0
var _aviso_cupo_corto: int = 0


func _meditar_ya(cuantas: int, precio: int) -> void:
	if not Game.tienda.gastar(precio):
		_menu._aviso = "No te llega."
		_menu._aviso_ok = false
		_menu._rebuild()
		return
	# EL SONIDO DE PAGAR, aqui y no en el boton: solo suena si el cobro ha salido bien. Pulsar sin
	# monedas contesta con el aviso, no con el ruido de la caja.
	Sonido.ui("gacha_tirada")
	var pj: PersonajeData = _menu._pj()
	var pool: Array = _menu.biblioteca_med._pool_grimorios()
	var tochos: Array = _menu.detalles_med._pool_tochos()
	# UN RNG NUEVO POR TANDA, sin semilla fija: aqui se quiere azar de verdad. El parametro existe
	# para que el visor pueda repetir una racha y, el dia que esto vaya por red, para que las tire
	# el host con su semilla (ver Game.gacha.sortear_grimorio).
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_menu.resumen_res._revelado.clear()
	for i in cuantas:
		# EL NUMERO DE TIRADA DEL MUNDO de esta de aqui. Las de la tanda ya estan apuntadas en
		# Game.tiradas_novato (las apunto el host al conceder), asi que la ultima lleva el numero de
		# hoy y las de delante van restando. De ese numero salen los dos garantizados sueltos: el de
		# bienvenida (la primera del mundo) y el de despedida (la que cierra el cupo).
		var num: int = Net.hogar.tiradas_novato_visibles() - (cuantas - 1 - i)
		var garantiza: int = Game.gacha.gacha_garantia_suelta(_menu._banner_idx, num)
		var t: Dictionary = Game.gacha.tirar_meditacion(pj, rng, pool, tochos, _menu._banner_idx, garantiza)
		var c: ConsumableData = t.get("item")
		if c == null:
			continue
		Game.consumo.add_consumable(c, 1)
		Game.gacha.gacha_apuntar(pj, c, int(t.get("pity", -1)))
		_menu.resumen_res._revelado.append(t)
	if _aviso_cupo_corto > 0:
		_menu._aviso = "Solo quedaban %d tiradas en este mundo." % _aviso_cupo_corto
		_menu._aviso_ok = true
		_aviso_cupo_corto = 0
	else:
		_menu._aviso = "%s medita." % pj.nombre
		_menu._aviso_ok = true

	# SE GUARDA AQUI MISMO, ANTES DE ENSEÑAR NADA. Es la excepcion a la regla de la casa (ninguna
	# pantalla guarda al comprar, tampoco la tienda) y tiene un motivo que solo se da en el gacha:
	# el resultado es AZAR, asi que sin guardar bastaba con ver una tirada mala y cerrar por la ✕ o
	# con alt+F4 para que no hubiera pasado nada -- y volver a tirar hasta que saliera el mitico. Un
	# gacha en el que la tirada se puede deshacer no es un gacha.
	#
	# Va DESPUES del bucle y no dentro: una sola escritura por tanda, no diez en una x10. Y por
	# guardar_mi_partida, que es el punto unico (en un mundo compartido o de invitado, escribir la
	# partida entera en la ranura seria justo lo que ese metodo existe para evitar).
	_guardar_tirada()

	_menu._rebuild()
	_mostrar_ritual()


# GUARDAR LA TIRADA DE VERDAD, TAMBIEN EN UN MUNDO COMPARTIDO.
#
# EL FALLO QUE ESTO ARREGLA, medido el 10/09/2026: en un mundo, `guardar_mi_partida` acaba en
# `Mundos.guardar_actual`, que escribe SOLO EN EL DISCO. A la nube se sube cada 60 s (SEG_AUTOGUARDADO)
# o al cerrar el mundo bien. Y al abrirlo, los bytes que baja la nube MACHACAN la copia local a
# proposito (puede haber jugado otro). O sea que un alt+F4 despues de tirar volvia a poner la copia
# de la nube y la tirada no habia pasado: se recupero el dinero, los grimorios y el pity. Justo lo
# que el guardado inmediato existe para impedir -- funcionaba en ranura y no en mundo.
#
# NO SE ESPERA A QUE SUBA, y es deliberado: `autoguardar` recoge los estados de los demas (hasta
# segundo y medio) y luego habla con la red. Bloquear ahi dejaria la pantalla congelada justo al
# pulsar Meditar. Se lanza y sube MIENTRAS CORRE EL RITUAL, que son casi seis segundos de animacion
# durante los que no se puede tocar nada: para cuando la primera carta se voltea, ya esta arriba.
# En disco esta desde el primer instante igual, porque `autoguardar` escribe antes de subir.
func _guardar_tirada() -> void:
	if Mundos.abierto == "":
		Game.partidas.guardar_mi_partida()
		return
	await Mundos.autoguardar()

# QUE SUENA Y QUE MUSICA REMATA segun lo mejor de la tanda. Los tramos NO son uno por rareza: el
# escalon fino ya lo dan los plines (uno por estrella, de 1 a 6), asi que aqui basta con cuatro
# peldaños. Comun y poco comun comparten el brillo que no resuelve -- que es lo que significa una
# tanda de relleno -- y legendario y mitico comparten el que desborda.
const SFX_BRILLO := {
	Upgrades.Rareza.COMUN: "gacha_brillo_comun",
	Upgrades.Rareza.POCO_COMUN: "gacha_brillo_comun",
	Upgrades.Rareza.RARO: "gacha_brillo_raro",
	Upgrades.Rareza.EPICO: "gacha_brillo_epico",
	Upgrades.Rareza.LEGENDARIO: "gacha_brillo_god",
	Upgrades.Rareza.MITICO: "gacha_brillo_god",
}
# EL AMAGO. Cada cuantas tandas buenas la animacion miente y luego se transforma.
#
# QUE SEA RARO ES LA MECANICA, no una tacañeria. Si el amago fuera frecuente, el jugador aprende en
# dos tardes que el color bajo no significa nada, deja de decepcionarle -- y con eso se anula justo
# la emocion que esto viene a crear. El color malo tiene que doler de verdad casi siempre para que
# la transformacion valga algo.
#
# Y SOLO SUBE, nunca baja: enseñar dorado y quedarse en morado se lee como estafa y quema la
# animacion entera. Por eso se miente siempre con algo por DEBAJO de lo que ha salido -- y nunca por
# debajo del suelo que el jugador ya tenia garantizado.
#
# EN QUE CARTAS ENTRA Y CON QUE SALTOS: en cualquiera y con cualquiera, ver _elegir_amago. Esta
# probabilidad es la de que la TANDA lleve amago, no la de cada carta: dentro de una tanda solo
# finge una, asi que meter mas cartas candidatas no hace el truco mas frecuente, solo mas variado.
const FAKEOUT_PROB := 0.22

# LA MUSICA DEL GACHA SE APILA, no se pone: al salir, `desapilar` devuelve sola la del pueblo por
# donde iba. Y lleva su propia bandera porque hay TRES puertas de salida (Continuar, cambiar de
# pestaña y cerrar el menu) y una pila desbalanceada no se nota hasta que la musica del pueblo no
# vuelve nunca.
var _mus_apilada: bool = false


func _musica_gacha_dentro() -> void:
	if _mus_apilada:
		return
	_mus_apilada = true
	Musica.apilar("gacha_ritual")


func _musica_gacha_fuera() -> void:
	if not _mus_apilada:
		return
	_mus_apilada = false
	Musica.desapilar()


func _mostrar_ritual() -> void:
	_tirar_ritual()
	if _menu.resumen_res._revelado.is_empty():
		return
	_menu._ritual = GachaRitual.new()
	_musica_gacha_dentro()
	_elegir_amago()
	# EL RITUAL ENTRA CON LA MENTIRA: color, brillo y remate del techo fingido. Es lo mismo que ve la
	# tanda entera, porque la mentira es una sola (ver _elegir_amago), y por eso esto es un simple
	# "lo mejor de la tanda, mirado por lo que se ve" y no un caso aparte.
	#
	# LA ANIMACION NO SE CORRIGE NUNCA: quien deshace el engaño es la carta, que es donde pega. Y no
	# vale dejar la luz real y disfrazar solo las cartas -- la luz es lo PRIMERO que se ve, y una luz
	# dorada sobre una tanda que empieza destapando comunes cuenta el final antes de la primera carta.
	var m: Array = _menu.cartas_res._mejor_de_la_tanda(true)
	var visto: int = int(m[0])
	var col: Color = _menu.detalles_med._color_entrada(visto, String(m[1]))
	_menu._ritual.montar(_menu._root, col, _menu.cartas_res._mostrar_resultados,
		String(SFX_BRILLO.get(visto, "gacha_brillo_comun")),
		String(Mod._TCartasRes.MUS_FINAL.get(visto, "gacha_final_comun")))
	# LOS OTROS MUÑECOS, ESCONDIDOS mientras dura. No es que estorben: es que MunecoJugador dibuja con
	# z ABSOLUTO, asi que un retrato se cuela por delante de cualquier velo -- y subir el velo por
	# encima de ellos taparia tambien al maestro, que es un muñeco igual. La misma salida que usa la
	# ficha de personaje (ver character_menu._ver_muneco). Se vuelven a enseñar solos al morir la capa.
	_menu._ritual.tapar([_menu._capa_med])


func _tirar_ritual() -> void:
	if _menu._ritual == null:
		return
	if is_instance_valid(_menu._ritual):
		# remove_child ADEMAS de queue_free, como en los resultados y en el modal: queue_free no saca
		# del arbol hasta el final del frame, y dos tandas seguidas se dibujarian superpuestas.
		if _menu._ritual.get_parent() != null:
			_menu._ritual.get_parent().remove_child(_menu._ritual)
		_menu._ritual.queue_free()
	_menu._ritual = null


# EL COLOR DE LO MEJOR QUE HA SALIDO, que es lo unico que la animacion necesita saber. Se resuelve
# aqui y no alli: quien sabe lo que es una rareza y una seccion de biblioteca es esta pantalla.
#
# MANDA LA RAREZA, y el desempate no existe: si en la tanda hay un legendario, el brillo es el suyo
# aunque haya salido el primero de los diez. Es lo que hace que el color valga de aviso.
# ------------------------------------------------------------
#  CON QUE SE MIENTE: UNA SOLA MENTIRA PARA LA TANDA ENTERA
#
#  El amago no es de una carta: es de la TIRADA. Se sortea UNA rareza fingida y a partir de ahi toda
#  la tanda se enseña como si ese fuera su techo -- la luz de la animacion previa y TODAS las cartas
#  que esten por encima, que salen con esa cara y revientan al destaparse.
#
#  POR QUE NO UNA CARTA SUELTA, que fue el primer intento: si finge la rara y la epica de al lado
#  sale desnuda, el jugador ve la epica y ya sabe que la tanda era buena -- y encima ve una mentira
#  a medias, con una carta disfrazada al lado de otra que no. La mentira tiene que ser coherente o no
#  es mentira: si se finge comun, en esta tanda no hay NADA por encima de comun hasta que se rompa.
#
#  CUALQUIER SALTO, no solo al comun. Se sortea entre todos los que caben: fingir raro cuando hay un
#  mitico es tan valido como fingir comun cuando hay una poco comun, y variar el salto es lo que
#  impide aprenderse el truco ("si se ve comun es que hay legendaria").
#
#  LAS DOS REGLAS DE SIEMPRE, que son las que hacen que esto no queme:
#
#    1) SOLO SE MIENTE HACIA ABAJO. Enseñar dorado y quedarse en morado se lee como estafa. La
#       fingida va siempre por DEBAJO de lo mejor que ha salido, asi que una tanda cuyo techo es
#       comun no puede fingir nada: no es que se prohiba, es que no existe la mentira.
#    2) NUNCA POR DEBAJO DE LO QUE EL JUGADOR YA TIENE PROMETIDO. Si esta tanda traia un garantizado
#       de epico y todo se ve comun, eso no es una decepcion: es un amago cantado antes de empezar,
#       porque el jugador sabe que el epico esta ahi (la pantalla se lo enseña antes de tirar).
#       Fingiendo el propio garantizado sigue siendo creible -- "vale, el minimo" -- y la
#       transformacion a legendario conserva entero el golpe.
func _elegir_amago() -> void:
	_menu.cartas_res._amago_falso = -1
	if randf() >= FAKEOUT_PROB:
		return
	var techo: int = int(_menu.cartas_res._mejor_de_la_tanda()[0])
	var suelo: int = maxi(Upgrades.Rareza.COMUN, _suelo_garantizado())
	if suelo > techo - 1:
		return
	_menu.cartas_res._amago_falso = randi_range(suelo, techo - 1)


# [rareza, seccion] de lo mejor que ha salido. Va aparte porque lo miran DOS cosas -- el color del
# brillo y su sonido -- y la regla de quien manda tiene que ser una sola: en cuanto se copie el
# bucle, un dia el color dira legendario y el sonido dira epico.
# LA RAREZA MAS ALTA QUE ESTA TANDA TENIA GARANTIZADA, o -1 si no habia ninguna. Es lo que el
# jugador SABE antes de ver nada: la pantalla le enseña cuanto le falta para cada garantizado, asi
# que un suelo cumplido no es una sorpresa para nadie.
#
# Sale del propio resultado: cada tirada guarda de QUE era su garantizado ('pity' es la rareza, no
# el numero de tiradas; -1 es tirada limpia). Asi vale igual para el pity de 50, el de 100, el de
# 200 y para el garantizado de despedida del cupo de novato, sin tener que preguntarle a nadie.
func _suelo_garantizado() -> int:
	var suelo: int = -1
	for t in _menu.resumen_res._revelado:
		suelo = maxi(suelo, int(t.get("pity", -1)))
	return suelo
