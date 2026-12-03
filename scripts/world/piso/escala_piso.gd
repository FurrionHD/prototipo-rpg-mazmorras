# ============================================================
# LO QUE CRECE CON EL PISO: aforo, areas, pasillos, salas minimas, vivos y ritmo de aparicion
# (tema de dungeon_floor.gd; llega a la capa por _piso)
# ============================================================
extends RefCounted


var _piso   # la capa que pinta (un Node: no cuenta referencias, no hay circulo)


func _init(capa) -> void:
	_piso = capa


# ------------------------------------------------------------
#  DENSIDAD POR PISO
#  Si los topes fueran numeros fijos, un piso el doble de grande tendria la MITAD de densidad: la
#  mazmorra se iria vaciando cuanto mas hondo, que es lo contrario de lo que tiene que pasar. Asi
#  que TODO lo que se reparte por el piso (bichos, vetas, plantas) se declara para el PISO 1 y se
#  escala con el AREA REAL del piso (ver escalar_con_el_piso -> _factor_area_piso).
#
#  OJO, que esto se torcio una vez: antes se escalaba con una constante propia del 10% compuesto,
#  escrita cuando el plan era que el mapa TAMBIEN creciera un 10% por piso. Luego el area se
#  implemento con pasos DECRECIENTES (7% -> 1.5%) y las dos curvas se separaron: los bichos crecian
#  mucho mas rapido que el sitio donde meterlos y sobre el piso 18-20 el piso quedaba saturado (todas
#  las salas al tope). Atandolo al area, la densidad es constante POR CONSTRUCCION y da igual como
#  se toque la curva del mapa mañana.
# ------------------------------------------------------------

# El MAPA crece con la profundidad, pero SIN TOPE y con el aumento DECRECIENTE: cada piso hondo
# crece un poco más, cada vez menos, sin pararse nunca. El % de crecimiento de un piso arranca en
# AREA_STEP_MAX (~7%) y decae hacia AREA_STEP_MIN (un suelo que NUNCA se cruza), así que el mapa
# siempre gana algo aunque bajes mil pisos. El AREA acumulada es el producto de esos pasos; cada
# lado se escala por su raiz, y el nº de salas por el area entera (si no, un mapa mayor con las
# mismas salas queda vacio de pasillos). PROVISIONAL -> Excel.
const AREA_STEP_MAX := 0.07    # crecimiento del primer piso que se baja (~7%)
const AREA_STEP_MIN := 0.015   # suelo: nunca se crece MENOS que esto por piso (nunca se para)
const AREA_STEP_DECAY := 0.88  # cuanto se acerca el paso al suelo cada piso (0..1: mas alto = decae mas lento)

# CUANTOS hay de algo repartido por el piso (bichos, vetas, plantas), a partir de su numero del
# PISO 1. Sigue al AREA del piso, asi que la densidad no cambia por bajar: un piso el doble de
# grande trae el doble de cosas, ni mas ni menos.
func escalar_con_el_piso(base: int) -> int:
	return maxi(1, roundi(float(base) * _factor_area_piso()))


# Rampa del AFORO POR ZONA (cuantos caben en UNA sala/pasillo). Va aparte de escalar_con_el_piso a
# proposito: aquella reparte CANTIDAD por el mapa y por eso sigue al area; esta engorda el CORRO de
# una sala, que es otra promesa de diseño ("abajo te encuentras corros mas gordos") y que ya tiene
# freno propio en TOPE_SALA / TOPE_PASILLO. Por eso puede subir rapido sin desmadrarse.
const AFORO_ZONA_GROWTH := 1.10
func _aforo_zona(base: int) -> int:
	return maxi(1, roundi(float(base) * pow(AFORO_ZONA_GROWTH, float(maxi(1, _piso._piso_construido) - 1))))

# El % de crecimiento del piso `n` (n = pisos bajados desde el 1, empezando en 1): arranca en
# AREA_STEP_MAX y decae exponencialmente hacia AREA_STEP_MIN, sin bajar de él.
func _paso_area(n: int) -> float:
	return AREA_STEP_MIN + (AREA_STEP_MAX - AREA_STEP_MIN) * pow(AREA_STEP_DECAY, float(n - 1))

# Factor de AREA acumulado de este piso (producto de los pasos de cada piso bajado), y el LINEAL.
func _factor_area_piso() -> float:
	var factor: float = 1.0
	for i in range(1, maxi(1, _piso._piso_construido)):   # un paso por cada piso bajado desde el 1
		factor *= 1.0 + _paso_area(i)
	return factor

func _factor_lineal_piso() -> float:
	return sqrt(_factor_area_piso())


# ------------------------------------------------------------
#  ANCHO DE LOS PASILLOS POR PROFUNDIDAD
#  Cada PASILLO_CADA_PISOS pisos, los pasillos ganan una celda de ancho: 3 en los pisos 1-6, 4 del 7
#  al 12, 5 del 13 al 18, y asi. La razon no es estetica sino de SITIO: cuanto mas hondo, mas
#  grandes son los bichos (y mas caben por zona, ver AFORO_ZONA_GROWTH), y un pasillo de 3 celdas
#  con un coloso dentro no deja ni pasar ni rodearlo. Los enemigos grandes ya tienen su colision a
#  medida (ver Enemy.mutacion_bicho._aplicar_colision), asi que el que se queda corto es el hueco.
#
#  Crece a ESCALONES y no de forma continua a proposito: un pasillo mide celdas enteras, y asi el
#  cambio se nota como "aqui abajo los tuneles son otra cosa" en vez de diluirse piso a piso.
#
#  Y los escalones SE VAN ESPACIANDO, como los pasos del area (ver _paso_area): el primero cuesta 6
#  pisos y cada uno siguiente un 60% mas que el anterior. Si fuera cada 6 pisos fijos, el ancho
#  crecería sin freno y en la profundidad los pasillos acabarian midiendo mas que las salas -- que
#  es justo el mapa que no queremos, uno donde no se distingue un tunel de una habitacion. Asi el
#  ensanche se nota pronto (donde hace falta) y se va calmando solo:
#
#      pasillo 4 -> pisos 1-6      pasillo 6 -> pisos 16-30
#      pasillo 5 -> pisos 7-15     pasillo 7 -> pisos 31-55     pasillo 8 -> del 56 en adelante
#  (09/10: todo un bloque mas ancho de base, lo pidio el jefe; la escalera y el tope suben con el.)
const PASILLO_PRIMER_ESCALON := 6.0    # pisos hasta el primer ensanche
const PASILLO_ESCALON_CRECE := 1.6     # cada ensanche cuesta un 60% mas de pisos que el anterior
const PASILLO_ANCHO_MAX := 8
# Cuanto mas ancha que un pasillo tiene que ser, como minimo, una sala. Si no, en cuanto el pasillo
# alcanza el lado corto de la sala mas pequeña el mapa deja de leerse como "salas unidas por
# pasillos" y se convierte en una cueva sin forma: las salas dejan de distinguirse de los tuneles.
const SALA_MARGEN_SOBRE_PASILLO := 2

# El ancho de pasillo de ESTE piso. El @export `ancho_pasillo` es el del piso 1.
func _ancho_pasillo_piso() -> int:
	var piso: int = maxi(1, _piso._piso_construido)
	var w: int = _piso.ancho_pasillo
	var coste: float = PASILLO_PRIMER_ESCALON   # lo que cuesta el PROXIMO ensanche
	var acumulado: float = coste                # primer piso en el que ya toca
	while w < PASILLO_ANCHO_MAX and float(piso) > acumulado:
		w += 1
		coste *= PASILLO_ESCALON_CRECE
		acumulado += coste
	return w


# El tamaño minimo de sala de este piso: el del @export, pero nunca tan estrecho como para que una
# sala no se distinga de un pasillo (ver SALA_MARGEN_SOBRE_PASILLO). Solo muerde en los pisos hondos.
func _sala_min_piso(ancho_pas: int) -> Vector2i:
	var suelo: int = ancho_pas + SALA_MARGEN_SOBRE_PASILLO
	return Vector2i(maxi(_piso.sala_min.x, suelo), maxi(_piso.sala_min.y, suelo))

# Vivos que aguanta ESTE piso (el @export es el del piso 1).
func max_vivos() -> int:
	return escalar_con_el_piso(_piso.max_vivos_piso)


# ------------------------------------------------------------
#  RITMO DE LOS PARTOS POR PROFUNDIDAD
#  Cuanto mas hondo, mas seguido pare la pared: es la tercera pata de "abajo aprieta mas", junto al
#  numero de bichos (que sigue al area) y al tamaño del corro (AFORO_ZONA_GROWTH).
#
#  Va con paso DECRECIENTE, la misma construccion que AREA_STEP_* y por el mismo motivo: un 3%
#  compuesto a pelo son x2.36 al piso 30 y x10 al piso 80, o sea paredes escupiendo bichos cada seis
#  segundos. Con el paso decayendo hacia un suelo, el ritmo siempre gana algo al bajar pero no se
#  desmadra nunca: x1.14 al piso 6, x1.27 al 13, x1.45 al 30. Al piso 30 sigue pariendo MAS DESPACIO
#  que lo que paria el piso 1 antes de doblar los intervalos.
#  PROVISIONAL -> Excel, como el resto de las curvas.
# ------------------------------------------------------------
const SPAWN_STEP_MAX := 0.03    # el primer piso que bajas pare un 3% mas seguido
const SPAWN_STEP_MIN := 0.005   # suelo: nunca deja de acelerar, pero cada vez menos
const SPAWN_STEP_DECAY := 0.90  # cuanto se acerca el paso al suelo cada piso (mas alto = decae mas lento)

func _paso_spawn(n: int) -> float:
	return SPAWN_STEP_MIN + (SPAWN_STEP_MAX - SPAWN_STEP_MIN) * pow(SPAWN_STEP_DECAY, float(n - 1))

# Cuantas veces MAS RAPIDO pare este piso que el piso 1. Los intervalos se DIVIDEN por esto.
func _factor_spawn_piso() -> float:
	var factor: float = 1.0
	for i in range(1, maxi(1, _piso._piso_construido)):   # un paso por cada piso bajado desde el 1
		factor *= 1.0 + _paso_spawn(i)
	return factor
