# ============================================================
#  material_item.gd
#  UNA UNIDAD de material en la bolsa: la plantilla (MaterialData) + la CALIDAD con la
#  que la conseguiste. La calidad sale del minijuego (mineria/herboristeria) o del drop.
#
#  Misma escala de calidad que el Cristal a proposito (INTACTO/NORMAL/DAÑADO/ROTO, y
#  ROTO = se pierde): el jugador solo tiene que aprender UNA escala para todo el botin.
# ============================================================

extends Resource
class_name MaterialItem

# PURO va el ULTIMO (no delante de INTACTO) porque los .tres y las partidas guardadas
# almacenan el enum como NUMERO: meterlo en medio le cambiaria la calidad a todo el botin ya
# guardado. Es una calidad que NO se recolecta: solo sale de FUNDIR con Metalurgia alta, y es
# el techo de esa habilidad. Ojo: el orden del enum ya no es el orden de calidad -> para
# comparar o puntuar, usa siempre las funciones de abajo, nunca int(calidad).
enum Calidad { INTACTO, NORMAL, DANADO, ROTO, PURO }

@export var data: MaterialData = null
@export var calidad: Calidad = Calidad.NORMAL

# TALLA de ESTE ejemplar, en cm. Solo la llevan los PESCADOS (0 en todo lo demas). Vive aqui y no en
# Game.objetos.item_meta a proposito: item_meta es para el EQUIPO, que es unico y se puede mejorar; un pez
# es una unidad de bolsa mas, y su medida es parte de la unidad. Ver MaterialData.talla_desde.
@export var cm: float = 0.0

# CUANTAS hay en este monton (plan de optimizacion, fase 1A). La bolsa, el baul y la carbonera van CONTADOS
# (ver Monton): una entrada por material + calidad + talla, con su cantidad aqui. Un objeto suelto es 1.
# Va EXPORTADA porque el mundo compartido y los respaldos aun se guardan como .tres (sin ella un monton de 300
# volveria como 1). En la base de datos NO entra como campo (BDFilas._campos la salta): alli ya va como la
# cantidad de la fila contada. Un objeto suelto es 1, que es el valor por defecto y no se escribe.
@export var n: int = 1


static func crear(d: MaterialData, c: Calidad = Calidad.NORMAL) -> MaterialItem:
	var m := MaterialItem.new()
	m.data = d
	m.calidad = Calidad.NORMAL if d != null and d.sin_estado() else c
	return m


# La CORONA de esta pieza (criterio Monster Hunter): sale de la talla contra la horquilla de la
# especie, NO de tu record. Un ejemplar de museo lo es para siempre, aunque luego saques otro mayor.
func corona() -> int:
	if cm <= 0.0 or data == null:
		return MaterialData.Corona.NINGUNA
	return data.corona_de(cm)


# Nombre para la UI: el pez lleva su talla pegada al nombre (es media identidad del item) y, si le
# toca, el glifo de su corona delante.
func nombre_mostrado() -> String:
	var n: String = nombre()
	if cm <= 0.0:
		return n
	n = "%s (%s cm)" % [n, StatusEffects._TTextosEstado.num(snappedf(cm, 0.1))]
	var g: String = MaterialData.corona_glifo(corona())
	return (g + " " + n) if g != "" else n


func se_pierde() -> bool:
	return calidad == Calidad.ROTO or data == null


func nombre() -> String:
	return data.nombre if data != null else "Material"


# "Cobre (Intacto)", o el nombre a secas si no tiene estado (MaterialData.sin_estado).
func con_estado(texto: String, entre: String = " ") -> String:
	var e: String = calidad_texto()
	return texto if e == "" else "%s%s(%s)" % [texto, entre, e]


# "" si no tiene estado: quien lo pinte en una fila, que la salte.
func calidad_texto() -> String:
	if data != null and data.sin_estado():
		return ""
	match calidad:
		Calidad.PURO: return "Puro"
		Calidad.INTACTO: return "Intacto"
		Calidad.NORMAL: return "Normal"
		Calidad.DANADO: return "Dañado"
		_: return "Roto"


# Mismos multiplicadores que el Cristal (la calidad vale lo mismo saques lo que saques), mas
# el escalon PURO, que solo existe en los lingotes bien fundidos.
func multiplicador_calidad() -> float:
	match calidad:
		Calidad.PURO: return 4.0
		Calidad.INTACTO: return 2.5
		Calidad.NORMAL: return 1.0
		Calidad.DANADO: return 0.45
		_: return 0.0  # ROTO

func peso_mult_calidad() -> float:
	match calidad:
		Calidad.PURO: return 1.0
		Calidad.INTACTO: return 1.0
		Calidad.NORMAL: return 0.9
		Calidad.DANADO: return 0.7
		_: return 0.0


# UNIDADES que aporta este item a una RECETA de crafteo (KAN, boticaria). La calidad no
# cambia la receta: cambia CUANTOS items necesitas. Un intacto rinde por tres, un dañado
# por uno; asi el que se esfuerza en el minijuego (o tiene suerte) gasta menos botin.
# ROTO no llega nunca a la bolsa (se pierde), pero por si acaso aporta 0.
func unidades_crafteo() -> int:
	match calidad:
		Calidad.PURO: return 4
		Calidad.INTACTO: return 3
		Calidad.NORMAL: return 2
		Calidad.DANADO: return 1
		_: return 0


# Puntuacion de CALIDAD para las tiradas que dependen del material (rareza al forjar, doble
# poción en la boticaria). Es la escala ORDENADA de verdad, que el enum ya no es. El PURO se
# sale del 0..1 a proposito: es lo que permite pasar del techo del material recolectado.
func score_calidad() -> float:
	return score_de(calidad)

# La misma tabla sin objeto (Lampara.duracion_de creaba un MaterialItem solo para preguntarla).
static func score_de(cal: int) -> float:
	match cal:
		Calidad.PURO: return 1.5
		Calidad.INTACTO: return 1.0
		Calidad.NORMAL: return 0.5
		_: return 0.0   # DAÑADO / ROTO


# La calidad de UN escalon por encima (lo que puede regalarte la Metalurgia al fundir). El
# PURO ya es el techo: no sube mas.
static func subir_calidad(cal: int) -> int:
	match cal:
		Calidad.DANADO: return Calidad.NORMAL
		Calidad.NORMAL: return Calidad.INTACTO
		Calidad.INTACTO: return Calidad.PURO
		_: return cal


# CURVA DE PROFUNDIDAD: la aplicaba el codigo (1 + 0.35*(t-1)*t, o sea x8 a grado 5) ENCIMA de un
# valor_base que YA la lleva escrita a mano — el nucleo de rata vale 70 y el de minotauro 900, que
# son x13 solo en la tabla. Multiplicar las dos daba x104 entre los extremos y reventaba la
# economia: un nucleo de trent (500 a mano) se vendia por 2600 en el piso 4, cuando el cristal de
# ese mismo bicho paga 100. El botin valia x4 lo que el cristal en TODO el juego, y hasta x26 en
# los jefes, con lo que los cristales — que son el ingreso que la tienda da por supuesto, ver el
# comentario de T2_PRECIO_MULT en game.gd — no pintaban nada.
#
# La curva se queda SOLO en el valor_base, que es donde se puede afinar bicho a bicho. Este factor
# en 0 no es "curva plana": es la curva contada una vez.
const VALOR_TIER_FACTOR := 0.0

# Un NUCLEO no es mercancia: es la pieza que mejora el equipo. Si venderlo da mas que usarlo, nadie
# lo usa nunca — que es justo lo que pasaba. Al 25% vender un nucleo paga como un cristal de su
# bicho, asi que llevarlo a la forja SIEMPRE renta mas que llevarlo al mostrador.
const REVENTA_NUCLEO := 0.25

func valor_estimado() -> int:
	if data == null:
		return 0
	var tier_mult: float = 1.0 + VALOR_TIER_FACTOR * float(maxi(1, data.tier) - 1) * float(data.tier)
	var nucleo_mult: float = REVENTA_NUCLEO if int(data.familia) == MaterialData.Familia.NUCLEO else 1.0
	return int(round(float(data.valor_base) * tier_mult * nucleo_mult * multiplicador_calidad() * mult_talla()))


# El PESCADO se paga por TAMAÑO: un ejemplar en el minimo de su especie vale la mitad y uno en el
# maximo, el doble. Es lo que le da sentido a coleccionar tallas mas alla del libro — el pez gordo
# no es solo una linea en el registro, es dinero. Todo lo que no es pescado devuelve 1.0.
const VALOR_TALLA_MIN := 0.5
const VALOR_TALLA_MAX := 2.0

func mult_talla() -> float:
	if data == null or cm <= 0.0 or data.cm_max <= data.cm_min:
		return 1.0
	var t: float = clampf((cm - data.cm_min) / (data.cm_max - data.cm_min), 0.0, 1.0)
	return lerpf(VALOR_TALLA_MIN, VALOR_TALLA_MAX, t)


func peso() -> float:
	if data == null:
		return 0.0
	# Sin suelo de 0.1 (02/10): los pesos son kg REALES y un polvo pesa 0.01. El suelo de 0.001 es solo
	# para que nada que este en la bolsa cuente como si no pesara (eso solo lo hace el carbon, por tipo).
	return maxf(0.001, data.peso_base * peso_mult_calidad())


# Color del item (para el pickup del suelo y la UI): el del material, apagado si esta dañado.
func color() -> Color:
	var c: Color = data.color if data != null else Color.WHITE
	match calidad:
		# EL PURO VA CON EL INTACTO, NO CON EL DAÑADO: caia en el '_' de abajo y salia OSCURECIDO,
		# como un material estropeado, siendo el mejor que hay (lo cazo el jefe). Lo que lo distingue
		# del intacto es su destello, que lo pinta el dibujo (ver sprites_objeto._destello).
		Calidad.INTACTO, Calidad.PURO: return c.lightened(0.25)
		Calidad.NORMAL: return c
		_: return c.darkened(0.35)
