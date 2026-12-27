# ============================================================
# IMPACTOS POR RED: apuntar impactos, suelo, saltos, deslices, lanzas, animaciones y soltarlos
# (tema de combat_espejo.gd: combat.espejo.impactos_red; llega a el por _esp)
# ============================================================
extends RefCounted

const Pantalla = preload("res://scripts/ui/combat.gd")

var _pantalla: Pantalla
var _esp:
	get: return _pantalla.espejo


func _init(pantalla: Pantalla) -> void:
	_pantalla = pantalla


# --- IMPACTOS PARA EL ESPEJO -----------------------------------------------------------------
# El que espeja la pelea no simula nada: sin esto veria las vidas bajar de golpe, sin embestidas
# ni numeros. Se le manda un paquete por ACCION (no por golpe): se van apuntando los impactos
# segun se resuelven y se sueltan todos juntos al cerrar la accion, JUSTO ANTES del _update_hp
# que difunde la instantanea -- asi alli tambien se ve primero el golpe y despues baja la barra.
#
# Formato: 4 enteros por impacto, y nada mas. Es cosmetico, asi que va por el mismo canal SIN
# GARANTIA que el ATB: un paquete perdido no puede competir con la instantanea ni atascar un turno.
# EL MISMO numero que CombatFX.MAX_EVENTOS, y a proposito: un impacto que el anfitrion ni siquiera
# anima tampoco tiene sentido mandarlo. 40 x 4 x 4 B = 640 B, muy por debajo de la MTU de ENet
# (1392). NO se puede trocear en dos paquetes: aplicar_impactos arranca la cola al terminar de
# leer, asi que un segundo paquete montaria una racha nueva encima de la que ya estaba corriendo.
# (13/12) Son 5 enteros y ahora 96: los normales siguen cabiendo en la MTU, y el de una Tormenta entera (unos 1,5 KB) lo parte
# y lo junta ENet solo. Se cuentan aparte las marcas (suelo, animacion...), que se comian el sitio de los ultimos golpes.
const MAX_IMPACTOS_RED := CombatFX.MAX_EVENTOS
const HUECO_MARCAS := 60   # enteros de mas para las marcas
# EL HIELO es el elemento 7 y el hueco del elemento en las banderas son 3 bits (elemento + 1): llegaba como «sin elemento». Su
# cuarto bit va en el codigo de la victima.
const BIT_ELEM_ALTO := 1 << 16
var _impactos_red: PackedInt32Array = PackedInt32Array()
# La tanda del ultimo impacto apuntado para la red, para saber cuando marcar el bit de "abre tanda".
var _ult_tanda_red := -1


# CADA IMPACTO SON CINCO ENTEROS: atacante, victima, daño x100, flags y SEMILLA DE SONIDO. El
# daño iba x10 y el numero flotante del espejo salia siempre con el segundo decimal a cero (5.60,
# 4.80) mientras la barra, que va por la instantanea, marcaba lo justo (playtest del 15/09). El
# quinto entro al darle varias versiones a cada sonido: la version y el tono se sortean con esa
# semilla, asi que mandandola el golpe suena identico en todas las pantallas en vez de que cada
# maquina se saque el suyo. En los flags no cabia (estan los 31 bits utiles cogidos), y cambiar el
# paso de 4 a 5 es justo lo que obliga a subir Net.PROTOCOLO: una punta vieja leeria el paquete
# corrido y veria una pelea inventada, sin dar ni un error.
#
# El reparto de bits de 'flags', que hay que leer igual en las dos puntas:
#   0      critico
#   1      evadido
#   2      ABRE TANDA (este golpe empieza una tanda nueva; ver CombatFX.tanda)
#   3-5    elemento + 1  (0..4)
#   6-13   estilo        (CombatFX.Estilo; 8 bits = caben 256)
#   14-20  peso x 64     (0..127 -> 0.00..1.98)
#   21     SOLO DIBUJO   (un adorno, no un golpe: ver CombatFX.encolar)
#   22-30  sonido + 1    (indice en Sonido.CLAVES; 0 = ninguno, suena el generico del estilo)
#   31     -             SIN USAR, y que siga asi: es el bit de signo del Int32 y un indice que lo
#                        pisara llegaria al otro lado como un numero negativo.
#
# EL SONIDO VIAJA POR EL MISMO SITIO QUE EL DIBUJO, y tiene que hacerlo: el estilo solo dice la
# FAMILIA (un chillido), no QUIEN grita, asi que sin el indice el compañero oiria el generico de la
# rata cuando el que berrea es el minotauro. Cabe en los bits que sobraban, sin un quinto entero.
#
# El estilo eran 3 bits (8 estilos justos), se ensancho a 4 al añadir la EXPLOSION, a 6 al entrar
# los mordiscos de la familia ROEDOR y a 8 al darle dibujo propio a CADA arma y CADA habilidad del
# jugador, corriendo el peso a la izquierda cada vez. Con 6 no llegaba ni de lejos: 35 estilos de
# bicho + 10 armas + 59 habilidades son 104, y en 64 no caben. Los 256 de ahora dan de sobra.
# Es un PackedInt32Array, asi que sitio sobra: viajan los mismos
# cuatro enteros por impacto. Si se toca una punta y no la otra NO SALTA NINGUN ERROR: el espejo
# simplemente lee otro estilo y otro peso, y ve la pelea con efectos distintos a los tuyos. Las
# mascaras de cada campo tienen que cuadrar aqui y en aplicar_impactos.
# LA MANO QUE PEGA (1 = la izquierda) en el ultimo bit de las banderas: el de signo del entero de 32. Se lee
# con '(flags >> 31) & 1', que vale igual con el signo extendido.
const BIT_MANO_IZQ := 1 << 31

func _apuntar_impacto_red(atacante: Combatant, victima: Combatant, dmg: float,
		crit: bool, evadido: bool, elem: int, estilo: int, peso: float,
		solo_dibujo: bool = false, sfx: String = "", semilla: int = 0, mano: int = 0,
		gesto: int = AbilityData.Gesto.AUTO, anim_de = null) -> void:
	if _pantalla._espejo or not Net.activo or _impactos_red.size() >= MAX_IMPACTOS_RED * 5 + HUECO_MARCAS:
		return
	var ca: int = _esp.atb_red._cod_combatiente(atacante)
	var cv: int = _esp.atb_red._cod_combatiente(victima)
	if cv < 0:
		return
	# LA ANIMACION Y EL GESTO, delante del golpe y solo cuando cambian para ese atacante (ver MARCA_ANIM).
	var clave_anim: Array = [cod_anim(anim_de), gesto, IdsRed.mascara_nodos(anim_de)]
	if _ult_anim_red.get(ca, [0, AbilityData.Gesto.AUTO, 0]) != clave_anim:
		_ult_anim_red[ca] = clave_anim
		_impactos_red.append_array(_bloques_anim(ca, int(clave_anim[0]), gesto, IdsRed.mascara_nodos(anim_de)))
	# LA TANDA VIAJA. El espejo reconstruye la cola llamando a _fx_golpe en orden, pero no pasa por
	# los _fx_tanda de la resolucion, asi que sin esto veria un molinete como cuatro golpes sueltos
	# mientras el anfitrion lo ve como un barrido. No hace falta mandar el numero: como el orden se
	# respeta, basta con marcar DONDE empieza cada tanda y que el espejo lleve el contador.
	var t_ev: int = _pantalla._fx.ultima_tanda() if _pantalla._fx != null else -1
	var abre: bool = t_ev != _ult_tanda_red
	_ult_tanda_red = t_ev
	var flags: int = (1 if crit else 0) | (2 if evadido else 0) | (4 if abre else 0) \
		| (((elem + 1) & 7) << 3) | ((estilo & 255) << 6) \
		| (clampi(roundi(peso * 64.0), 0, 127) << 14) \
		| (2097152 if solo_dibujo else 0) \
		| (((Sonido.CLAVES.find(sfx) + 1) & 511) << 22) \
		| (BIT_MANO_IZQ if mano == 1 else 0)
	_impactos_red.append(ca)
	_impactos_red.append(cv | (BIT_ELEM_ALTO if (elem + 1) > 7 else 0))
	# El daño va como COMA FLOTANTE (sus 32 bits en el hueco del entero): SIN TOPE (hasta ~3e38). Antes iba
	# x100 como entero con tope 3000 y un golpe de 4108 salia 3000.00 en la pantalla de los demas.
	_impactos_red.append(_float_a_bits(dmg))
	_impactos_red.append(flags)
	_impactos_red.append(semilla)


# EL SUELO QUE SE ROMPE (martillo en el mapa) viaja en el MISMO paquete, DELANTE de sus golpes: el
# espejo tiene que tener la forma antes de leerlos, porque de ella sale cuando le llega el golpe a cada
# uno, y en paquetes separados podria llegar uno y el otro no, o al reves. Son TRES bloques de cinco
# enteros, todos con MARCA_SUELO de atacante (ningun combatiente tiene codigo negativo):
#   [M, tipo de rotura, semilla, tipo de forma, nucleo x16]
#   [M, x x16, y x16, radio x16, apertura x16]      (x, y = el centro; en el cono, los pies)
#   [M, dir.x x10000, dir.y x10000, ancho x16, ancho_fin x16]   (los dos ultimos, solo la LINEA)
const MARCA_SUELO := -7

func _apuntar_suelo_red(tipo: int, f: CombatFormas.Forma, semilla: int, nucleo: float) -> void:
	if _pantalla._espejo or not Net.activo or f == null:
		return
	_i_puntos = _impactos_red.size() if not f.puntos.is_empty() else -1
	_impactos_red.append_array(_bloques_suelo(tipo, f, semilla, nucleo))


# (13/12) LOS PUNTOS DEL ULTIMO SUELO, cambiados despues de mandarlo: a quien muerde cada engendro se sabe al resolver, y el suelo
# va delante de sus golpes. Los mismos que se mandaron, en su sitio del paquete.
var _i_puntos: int = -1

func cambiar_puntos(puntos: Array) -> void:
	var i: int = _i_puntos
	if i < 0 or i + 1 >= _impactos_red.size() or _impactos_red[i] != MARCA_PUNTOS or _impactos_red[i + 1] != puntos.size():
		return
	for k in puntos.size():
		_impactos_red[i + 2 + 2 * k] = roundi((puntos[k] as Vector2).x * 16.0)
		_impactos_red[i + 3 + 2 * k] = roundi((puntos[k] as Vector2).y * 16.0)


static func _bloques_suelo(tipo: int, f: CombatFormas.Forma, semilla: int, nucleo: float) -> PackedInt32Array:
	var o: Vector2 = SueloRoto.origen_de(f)
	var pts := PackedInt32Array()
	if not f.puntos.is_empty():
		pts.append_array([MARCA_PUNTOS, f.puntos.size()])
		for q in f.puntos:
			pts.append_array([roundi((q as Vector2).x * 16.0), roundi((q as Vector2).y * 16.0)])
		while pts.size() < 5:
			pts.append(0)
	return pts + PackedInt32Array([
		MARCA_SUELO, tipo, semilla, f.tipo, roundi(nucleo * 16.0),
		MARCA_SUELO, roundi(o.x * 16.0), roundi(o.y * 16.0), roundi(f.radio * 16.0), roundi(f.apertura * 16.0),
		MARCA_SUELO, roundi(f.dir.x * 10000.0), roundi(f.dir.y * 10000.0),
			roundi(f.ancho * 16.0), roundi(f.ancho_fin * 16.0)])


# EL SALTO A LA ESPALDA (Oportunista) viaja igual, DELANTE de los golpes de quien salta: un bloque de
# cinco enteros [M, quien, x x16, y x16, victima] (x, y = donde queda su nodo). Ver turno_mapa.deslices.pedir_salto.
# (30/10) LOS PUNTOS de la forma que viene detras (las bolas de la Andanada, Forma.puntos), DELANTE de su MARCA_SUELO:
#   [M, n, x0 x16, y0 x16, x1 x16, y1 x16, ...] (minimo 5 enteros: se rellena con ceros)
const MARCA_PUNTOS := -12
var _puntos_leidos: Array = []   # los de la proxima MARCA_SUELO que se lea

const MARCA_SALTO := -8

func _apuntar_salto_red(c: Combatant, p: Vector2, victima: Combatant) -> void:
	if _pantalla._espejo or not Net.activo:
		return
	_impactos_red.append_array(PackedInt32Array([MARCA_SALTO, _esp.atb_red._cod_combatiente(c),
		roundi(p.x * 16.0), roundi(p.y * 16.0), _esp.atb_red._cod_combatiente(victima)]))


# EL PASO Y EL AVANCE (estoque) viajan igual que el salto: [M, quien, x x16, y x16, modo + golpes x 8]
# (x, y = donde acaba su nodo). Ver turno_mapa.deslices.pedir_desliz.
const MARCA_DESLIZ := -9

# El quinto numero lleva (09/10, PROTOCOLO 34) el modo (3 bits), los golpes (5), la ALTURA del arco en px (8) y la
# DURACION en centesimas (8; 0 = la de siempre): sin ellos, en el espejo un salto o una cria lanzada se arrastraban
# por el suelo.
func _apuntar_desliz_red(c: Combatant, p: Vector2, modo: int, golpes: int, dur: float = -1.0, arco: float = 0.0) -> void:
	if _pantalla._espejo or not Net.activo:
		return
	var v: int = (modo & 7) + clampi(golpes, 0, 31) * 8 + clampi(roundi(arco), 0, 255) * 256 		+ (clampi(roundi(dur * 100.0), 1, 255) if dur > 0.0 else 0) * 65536
	_impactos_red.append_array(PackedInt32Array([MARCA_DESLIZ, _esp.atb_red._cod_combatiente(c),
		roundi(p.x * 16.0), roundi(p.y * 16.0), v]))


# EL GESTO DE LANZAR UN HECHIZO (27/09) viaja igual, DELANTE de los golpes del conjuro: [M, quien, 0, 0, 0].
# Ver CombatFX.lanza_hechizo.
const MARCA_LANZA := -10

# EL DAÑO VERDADERO de un golpe (13/12), DETRAS de el: ver scripts/ui/pantalla/dano_verdadero.gd.
const _TVerdadero = preload("res://scripts/ui/pantalla/dano_verdadero.gd")
func apuntar_verdadero(victima: Combatant, d: float, que: int) -> void:
	if _pantalla._espejo or not Net.activo or _impactos_red.is_empty():
		return
	_impactos_red.append_array(PackedInt32Array([_TVerdadero.MARCA, _esp.atb_red._cod_combatiente(victima),
		_float_a_bits(d), que, 0]))


func _apuntar_lanza_red(c: Combatant, forma: int = 0) -> void:
	if _pantalla._espejo or not Net.activo:
		return
	_impactos_red.append_array(PackedInt32Array([MARCA_LANZA, _esp.atb_red._cod_combatiente(c), forma, 0, 0]))


# LA ANIMACION QUE PIDE LA HABILIDAD (AbilityData.fx_anim) y SU GESTO viajan igual (12/10, playtest del 11/10: en
# los otros PCs el Minotauro no hacia la cornada y se deslizaba de pie). Antes no viajaban ("el Combatant del
# atacante ya los trae"), pero son de la HABILIDAD, no del bicho, y el espejo los perdia. Un bloque de cinco
# [M, quien, gesto, codigo de la animacion, 0] (29/10, IdsRed): el codigo es el ID de la HABILIDAD que la trae (el
# espejo saca de ella su fx_anim), o, negativo, su puesto en ANIMS_SUELTAS; 0 = ninguna. Antes iba el nombre en UTF-8,
# en bloques de 16 bytes y con tope. Va delante de los golpes de ese atacante y SOLO CUANDO CAMBIA (vuelve a "ninguna"
# con un 0): la embestida que pega a cuatro lo manda una vez, no cuatro. Lo lee el espejo y vale hasta el final del
# paquete.
const MARCA_ANIM := -11
# LAS ANIMACIONES QUE SE PIDEN SIN HABILIDAD (un golpe que no sale de una AbilityData): por la red van por su puesto
# aqui. Una nueva se APUNTA AQUI (al final, sin mover las demas): si no, cod_anim da error y no viaja.
# (07/11, log de la sala del .exe: "la animacion 'golpe_6_8' no esta en ANIMS_SUELTAS") TAMBIEN los EnemyData.anim_basico:
# el basico de un bicho no sale de una AbilityData y pide su animacion por el nombre. Lo vigila test_anims_sueltas.gd.
const ANIMS_SUELTAS := [&"lanzar_puas",   # las puas de la pasiva de espinas (combat.pasivas_golpe._espinas)
	&"golpe_6_8", &"golpe_5_8", &"golpe_4_6", &"golem_golpe", &"coloso_golpe", &"mino_hachazo",   # anim_basico
	&"tentaculos",   # (13/11) los Tentaculos que cuelgan del Ojo de la tormenta (CombatEnemigos._TCriasCostras._tentaculos_que_cuelgan)
	&"cargar", &"untar"]   # (27/12) personajes nuevos: el gesto de Cargar la municion y de Untar (municion_hab)
var _ult_anim_red: Dictionary = {}   # codigo del atacante -> [codigo de la animacion, gesto] lo ultimo que se le mando

# El numero de la animacion de un golpe (ver MARCA_ANIM). 'anim_de' es lo que recibe _fx_golpe.
static func cod_anim(anim_de) -> int:
	if anim_de is AbilityData:
		return IdsRed.de(anim_de)
	if anim_de is StringName and anim_de != &"":
		var k: int = ANIMS_SUELTAS.find(anim_de)
		if k < 0:
			push_error("[red] la animacion '%s' no esta en ANIMS_SUELTAS: no viaja" % anim_de)
			return 0
		return -(k + 1)
	return 0


# Lo contrario: la habilidad, el nombre suelto o null.
static func anim_de_cod(cod: int, nodos: int = 0):
	if cod > 0:
		return IdsRed.cargar_con_nodos(cod, nodos) as AbilityData   # (06/12) con los nodos de su arbol
	if cod < 0 and -cod - 1 < ANIMS_SUELTAS.size():
		return ANIMS_SUELTAS[-cod - 1]
	return null


static func _bloques_anim(quien: int, cod: int, gesto: int, nodos: int = 0) -> PackedInt32Array:
	return PackedInt32Array([MARCA_ANIM, quien, gesto, cod, nodos])   # (06/12) el ultimo: que nodos lleva (IdsRed.mascara_nodos)


# [quien, lo que pide la animacion (habilidad, nombre o null), gesto, enteros que ocupa] desde el bloque que empieza en
# j. Si el paquete viene cortado, lo que ocupa llega igual hasta el final y sin animacion.
static func _leer_anim(d: PackedInt32Array, j: int) -> Array:
	if j + 5 > d.size():
		return [d[j + 1], null, AbilityData.Gesto.AUTO, d.size() - j]
	return [d[j + 1], anim_de_cod(d[j + 3], d[j + 4]), d[j + 2], 5]


static func _leer_suelo(d: PackedInt32Array, j: int) -> Array:
	var tipo_f: int = d[j + 3]
	var o := Vector2(float(d[j + 6]) / 16.0, float(d[j + 7]) / 16.0)
	var r: float = float(d[j + 8]) / 16.0
	var dir := Vector2(float(d[j + 11]) / 10000.0, float(d[j + 12]) / 10000.0)
	var f: CombatFormas.Forma
	match tipo_f:
		CombatFormas.Tipo.CONO:
			f = CombatFormas.cono(o, dir, r, float(d[j + 9]) / 16.0)
		CombatFormas.Tipo.LINEA:
			f = CombatFormas.linea(o, dir, r, float(d[j + 13]) / 16.0)
			f.ancho_fin = float(d[j + 14]) / 16.0
		_:
			f = CombatFormas.circulo(o, r)
			f.dir = dir if dir.length_squared() > 0.0001 else Vector2.RIGHT
			# (13/12) viajaba y aqui se tiraba: la nube de la Supercelula y los engendros de Fauces lo llevan ahi
			f.apertura = float(d[j + 9]) / 16.0
	return [d[j + 1], f, d[j + 2], float(d[j + 4]) / 16.0]


# Suelta lo apuntado. Se llama al cerrar CADA accion (la del enemigo en _pausa_lectura, la tuya en
# _tras_accion_jugador_varios, y la que remata la pelea en _end). Nunca desde _process: es como
# mucho un paquete por turno.
# Un float metido en un entero de 32 bits tal cual (sus bits), para que viaje en el PackedInt32Array.
static func _float_a_bits(v: float) -> int:
	var b := PackedByteArray()
	b.resize(4)
	b.encode_float(0, v)
	return b.decode_s32(0)


static func _bits_a_float(i: int) -> float:
	var b := PackedByteArray()
	b.resize(4)
	b.encode_s32(0, i)
	return b.decode_float(0)


func _soltar_impactos_red() -> void:
	if _impactos_red.is_empty():
		return
	if not _pantalla._espejo and Net.activo:
		Net.peleas.difundir_impactos(_impactos_red, _pantalla.pelea)
	_impactos_red = PackedInt32Array()
	_i_puntos = -1
	_ult_tanda_red = -1   # la accion se ha ido: la siguiente vuelve a empezar por su tanda 0
	_ult_anim_red.clear()
var _esperando_racha: bool = false
const MAX_EN_ESPERA := 6

func aplicar_impactos(datos: PackedInt32Array) -> void:
	if not _pantalla._espejo or _pantalla._fx == null:
		return
	if _pantalla._fx.ocupada() or not _esp.volcado_red._impactos_en_espera.is_empty():
		_esp.volcado_red._impactos_en_espera.append(datos)
		if _esp.volcado_red._impactos_en_espera.size() > MAX_EN_ESPERA:
			_esp.volcado_red._impactos_en_espera.pop_front()
		_esperar_racha()
		return
	_aplicar_impactos_ya(datos)


# ¿Hay golpes del anfitrion esperando a que acabe la racha que se esta viendo? Mientras los haya, los iconos de estado
# esperan tambien: lo que traen ya esta en la instantanea, pero el golpe que lo pone aun no se ha visto
# (CombatEfectos._refrescar_chips).
func impactos_en_espera() -> bool:
	return not _esp.volcado_red._impactos_en_espera.is_empty()


func _esperar_racha() -> void:
	if _esperando_racha or not _pantalla.is_inside_tree():
		return
	_esperando_racha = true
	await _pantalla.get_tree().create_timer(_pantalla._fx.restante_real() + 0.02).timeout
	_esperando_racha = false
	if not is_instance_valid(_pantalla) or not _pantalla._espejo or _pantalla._fx == null:
		_esp.volcado_red._impactos_en_espera.clear()
		return
	if _pantalla._fx.ocupada():
		_esperar_racha()
		return
	if not _esp.volcado_red._impactos_en_espera.is_empty():
		_aplicar_impactos_ya(_esp.volcado_red._impactos_en_espera.pop_front())
		if not _esp.volcado_red._impactos_en_espera.is_empty():
			_esperar_racha()


func _aplicar_impactos_ya(datos: PackedInt32Array) -> void:
	var j: int = 0
	var tanda: int = -1
	var anims: Dictionary = {}   # codigo del atacante -> [anim, gesto] (ver MARCA_ANIM)
	while j + 4 < datos.size():
		var ca: int = datos[j]
		if ca == MARCA_ANIM:
			var a: Array = _leer_anim(datos, j)
			anims[a[0]] = [a[1], a[2]]
			j += int(a[3])
			continue
		if ca == MARCA_PUNTOS:
			var n_p: int = datos[j + 1] if j + 1 < datos.size() else 0
			_puntos_leidos = []
			for k in n_p:
				if j + 3 + 2 * k < datos.size():
					_puntos_leidos.append(Vector2(float(datos[j + 2 + 2 * k]) / 16.0, float(datos[j + 3 + 2 * k]) / 16.0))
			j += maxi(5, 2 + 2 * n_p)
			continue
		if ca == MARCA_SUELO:
			if j + 14 < datos.size():
				var s: Array = _leer_suelo(datos, j)
				(s[1] as CombatFormas.Forma).puntos = _puntos_leidos
				_pantalla.efectos.fijar_suelo(int(s[0]), s[1], int(s[2]), float(s[3]))
			_puntos_leidos = []
			j += 15
			continue
		if ca == MARCA_SALTO:
			var quien: Combatant = _de_codigo(datos[j + 1])
			var vic: Combatant = _de_codigo(datos[j + 4])
			var a_salto := Vector2(float(datos[j + 2]) / 16.0, float(datos[j + 3]) / 16.0)
			# Sin victima (el salto al sitio, turno_mapa.deslices.pedir_salto_al_sitio): mira hacia donde salta.
			if quien != null:
				_pantalla.turno_mapa.deslices.anotar_salto(quien, a_salto, _pantalla.turno_mapa.pies_de(vic) if vic != null
					else a_salto + (a_salto - _pantalla.turno_mapa.pos_de(quien)))
			j += 5
			continue
		if ca == _TVerdadero.MARCA:
			_pantalla.efectos.verdadero.de_red(_de_codigo(datos[j + 1]), _bits_a_float(datos[j + 2]), datos[j + 3])
			j += 5
			continue
		if ca == MARCA_LANZA:
			var quien_l: Combatant = _de_codigo(datos[j + 1])
			if quien_l != null:
				_pantalla._fx.lanza_hechizo(_pantalla._bloque_de(quien_l), datos[j + 2])   # (27/12) y la forma del hechizo
			j += 5
			continue
		if ca == MARCA_DESLIZ:
			var quien_d: Combatant = _de_codigo(datos[j + 1])
			if quien_d != null:
				var vd: int = datos[j + 4]
				_pantalla.turno_mapa.deslices.anotar_desliz(quien_d,
					Vector2(float(datos[j + 2]) / 16.0, float(datos[j + 3]) / 16.0),
					vd & 7, (vd >> 3) & 31)
				var dur_d: int = (vd >> 16) & 255
				_pantalla.turno_mapa.deslices.ajustar_ultimo_desliz(float(dur_d) / 100.0 if dur_d > 0 else -1.0,
					float((vd >> 8) & 255))
			j += 5
			continue
		var cv: int = datos[j + 1] & (BIT_ELEM_ALTO - 1)
		var elem_alto: int = 8 if (datos[j + 1] & BIT_ELEM_ALTO) != 0 else 0
		var dmg: float = _bits_a_float(datos[j + 2])
		var flags: int = datos[j + 3]
		var semilla: int = datos[j + 4]
		j += 5
		# El bit de "abre tanda" se lee SIEMPRE, aunque la victima ya no exista en esta pantalla:
		# el contador tiene que seguir el mismo compas que el del anfitrion pase lo que pase.
		if (flags & 4) != 0:
			tanda += 1
		var victima: Combatant = _de_codigo(cv)
		if victima == null:
			continue
		_pantalla.efectos._fx_tanda(maxi(0, tanda))
		# Con MASCARA en cada campo: sin ella, el elemento se leia con los bits del estilo y del
		# peso pegados detras y salia un numero absurdo.
		# Un esquivado con daño -1 = esquivado EN GUARDIA (ver efectos._fx_golpe).
		var guardia_red: bool = (flags & 2) != 0 and dmg < 0.0
		if guardia_red:
			dmg = 0.0
		_pantalla.efectos._fx_golpe(_de_codigo(ca), victima, dmg, (flags & 1) != 0, (flags & 2) != 0,
			((flags >> 3) & 7) + elem_alto - 1, (flags >> 6) & 255, float((flags >> 14) & 127) / 64.0,
			(flags & 2097152) != 0, Sonido.clave_de((flags >> 22) & 511),
			# El gesto y la animacion, los del ultimo MARCA_ANIM de ese atacante (o los de siempre). La SEMILLA
			# se pasa TAL CUAL: es lo que hace que el golpe suene con la misma version y el mismo tono que en
			# la pantalla del que pega.
			int(anims.get(ca, [null, AbilityData.Gesto.AUTO])[1]), anims.get(ca, [null, AbilityData.Gesto.AUTO])[0],
			semilla, 1.0, guardia_red, (flags >> 31) & 1)
	_pantalla.efectos.soltar_suelo()
	_pantalla._fx.arrancar_cola()


func _de_codigo(cod: int) -> Combatant:
	if cod < 0:
		return null
	if cod >= 100:
		var i: int = cod - 100
		return _pantalla._enemies[i] if i < _pantalla._enemies.size() else null
	return _pantalla._aliados[cod] if cod < _pantalla._aliados.size() else null
