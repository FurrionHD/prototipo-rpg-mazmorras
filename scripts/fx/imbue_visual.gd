# ============================================================
#  imbue_visual.gd  (class_name ImbueVisual)
#  COMO SE VE UNA IMBUICION PUESTA: un solo numero que dice que pintar y donde.
#
#  Lo pidio el usuario el 24/09: "el veneno no sabes si lo tienes". Habia un rastro de cuadraditos
#  que solo salia con ELEMENTO -- y el Filo emponzoñado no tiene elemento, solo estado --, y ademas
#  era igual para un Filo que para un Manto. Ahora:
#    MANTO (imbuicion de cuerpo)  un AURA del color del elemento alrededor del personaje entero.
#    FILO  (imbuicion de arma)    el efecto encima del ARMA: el veneno gotea, el fuego arde...
#  Lo pinta MunecoJugador (poner_imbue) con shaders/aura_imbue.gdshader.
#
#  EL CODIGO es un entero porque viaja por red en el canal de siempre (Net.jugadores.anunciar_imbue,
#  un PackedInt32Array con uno por personaje) sin cambiar la llamada. Los bits BAJOS siguen siendo el
#  ELEMENTO, como antes: un cliente viejo pinta bien los Filos elementales.
#    bits 0-2  elemento (Elementos.Elemento; 0 = ninguno)
#    bit  3    de CUERPO (Manto)
#    bits 4+   estado + 1 cuando NO hay elemento (el Filo emponzoñado); 0 = ninguno
#  0 = nada puesto.
# ============================================================
extends RefCounted
class_name ImbueVisual

const BIT_CUERPO := 8
const DESDE_ESTADO := 16
# El ARCOIRIS del Manto prismatico (26/09): muy por encima de los estados para no pisarlos.
const BIT_PRISMA := 1 << 20
const BIT_VACIO := 1 << 24   # (13/12) el VACIO (elemento 8) no cabe en los bits 0-2: pisaria el de CUERPO
# LA CORONA DEL HERALDO (13/12), bits 25-28: 0..6 esquirlas encendidas; CORONA_DESPIERTA + n = despierto (Combatant.heraldo_corona)
const CORONA_SHIFT := 25
const CORONA_DESPIERTA := 8
const _TLuzFicha = preload("res://scripts/core/game/escudo_luz_ficha.gd")   # (06/12) bits 21-23: el Escudo de luz

# Que suelta el elemento. Lo lee el shader ('modo'): el fuego LLAMAS, el agua GOTAS y un reflejo, el
# rayo RAYITOS en zigzag, la luz DESTELLOS de estrella, la oscuridad HUMO y el veneno gotas y burbujas.
# (13/12) VACIO: la hoja es una ventana al cielo negro con estrellas, y del filo se sueltan esquirlas.
enum Modo { LLAMA, GOTA, CHISPA, ESTRELLA, HUMO, VENENO, VACIO }

# LA RAMPA de cada uno: sombra, base, luz y nucleo. La hoja de un Filo se repinta con las tres
# primeras (sus tres tonos de metal) y el nucleo es lo mas encendido (la base de la llama, la chispa).
# Parten de Elementos.COLOR / el color del estado Veneno, estirados a cuatro escalones.
const RAMPAS := {
	Elementos.Elemento.FUEGO: [Color(0.55, 0.12, 0.05), Color(0.95, 0.38, 0.08), Color(1.0, 0.70, 0.20), Color(1.0, 0.95, 0.65)],
	Elementos.Elemento.AGUA: [Color(0.10, 0.25, 0.60), Color(0.30, 0.60, 0.95), Color(0.65, 0.88, 1.0), Color(0.95, 1.0, 1.0)],
	Elementos.Elemento.RAYO: [Color(0.55, 0.45, 0.05), Color(0.98, 0.85, 0.20), Color(1.0, 0.97, 0.55), Color(1.0, 1.0, 0.95)],
	Elementos.Elemento.LUZ: [Color(0.70, 0.60, 0.30), Color(0.98, 0.92, 0.65), Color(1.0, 0.98, 0.85), Color(1.0, 1.0, 1.0)],
	Elementos.Elemento.OSCURIDAD: [Color(0.12, 0.04, 0.18), Color(0.32, 0.14, 0.45), Color(0.55, 0.30, 0.72), Color(0.85, 0.60, 1.0)],
	Elementos.Elemento.VACIO: [Color(0.03, 0.01, 0.06), Color(0.09, 0.03, 0.17), Color(0.5, 0.22, 0.88), Color(0.82, 0.72, 1.0)],
}
const RAMPA_VENENO := [Color(0.12, 0.30, 0.05), Color(0.35, 0.72, 0.12), Color(0.62, 0.95, 0.30), Color(0.85, 1.0, 0.60)]


static func codigo(elem: int, estado: int, cuerpo: bool, usos: int, prisma: bool = false) -> int:
	if usos <= 0:
		return 0
	# El prismatico cambia de elemento en cada golpe: se pinta SIEMPRE igual (arcoiris), no con el que toque.
	if prisma:
		return BIT_PRISMA | (BIT_CUERPO if cuerpo else 0)
	if elem == Elementos.Elemento.VACIO:
		return BIT_VACIO | (BIT_CUERPO if cuerpo else 0)
	var tiene_elem: bool = Elementos.tiene_color(elem)
	if not tiene_elem and estado < 0:
		return 0
	var c: int = elem if tiene_elem else 0
	if cuerpo:
		c |= BIT_CUERPO
	if not tiene_elem:
		c += (estado + 1) * DESDE_ESTADO
	return c


# El de una FICHA (fuera de pelea, o de un personaje que no esta peleando).
static func de_ficha(pj: PersonajeData) -> int:
	if pj == null:
		return 0
	# (06/12) EL ESCUDO DE LUZ viaja aqui tambien (bits 21-23): asi se ve en el mapa y en el otro PC sin canal nuevo.
	var luz: int = _TLuzFicha.bits(pj)
	if pj.imbue.is_empty():
		return luz
	var im: Dictionary = pj.imbue
	return luz | codigo(int(im.get("elem", 0)), int(im.get("estado", -1)), bool(im.get("cuerpo", false)),
		int(im.get("usos", 0)), bool(im.get("prisma", false))) \
		| bits_corona(int((im.get("arbol", {}) as Dictionary).get("corona", 0)), im)


# El de un COMBATIENTE (en pelea la imbuicion vive ahi y se gasta golpe a golpe; la ficha solo se pone
# al dia al cerrar). Vale tambien en el espejo: su maniqui trae los campos (combat_espejo "imbue").
static func de_combatiente(c: Combatant) -> int:
	if c == null:
		return 0
	if c.imbue_cod_red >= 0:
		return c.imbue_cod_red   # (13/12) el maniqui del espejo no lleva imbuicion: le llega el codigo ya hecho
	return bits_corona(c.heraldo_corona) | codigo(c.imbue_elemento, c.imbue_estado, c.imbue_cuerpo, c.imbue_usos, c.imbue_prisma)


static func bits_corona(corona_: int, imbue: Dictionary = {}) -> int:
	if not imbue.is_empty() and int(imbue.get("usos", 0)) <= 0:
		return 0
	return clampi(corona_, 0, 15) << CORONA_SHIFT


static func corona(cod: int) -> int:
	return (cod >> CORONA_SHIFT) & 15


# Sin la corona: lo que decide las auras (que no hay que volver a montar porque se encienda una esquirla).
static func sin_corona(cod: int) -> int:
	return cod & ~(15 << CORONA_SHIFT)


# El cuerpo de Vacío: corona y capa (heraldo_mapa.gd).
static func es_heraldo(cod: int) -> bool:
	return (cod & BIT_VACIO) != 0 and (cod & BIT_CUERPO) != 0


static func es_prisma(cod: int) -> bool:
	return (cod & BIT_PRISMA) != 0


static func es_cuerpo(cod: int) -> bool:
	return cod != 0 and (cod & BIT_CUERPO) != 0


static func elemento(cod: int) -> int:
	return Elementos.Elemento.VACIO if cod & BIT_VACIO else cod & 7


# -1 = no lleva estado (es elemental).
static func estado(cod: int) -> int:
	if es_prisma(cod) or cod & BIT_VACIO:
		return -1
	return (cod / DESDE_ESTADO) - 1


static func color(cod: int) -> Color:
	var e: int = elemento(cod)
	if Elementos.tiene_color(e):
		return Elementos.color(e)
	var st: int = estado(cod)
	if st >= 0:
		return StatusEffects.def(st).get("color", Color.WHITE)
	return Color.WHITE


static func modo(cod: int) -> int:
	if es_prisma(cod):
		return Modo.ESTRELLA   # destellos, que en arcoiris lucen mas que nada
	match elemento(cod):
		Elementos.Elemento.FUEGO:
			return Modo.LLAMA
		Elementos.Elemento.AGUA:
			return Modo.GOTA
		Elementos.Elemento.RAYO:
			return Modo.CHISPA
		Elementos.Elemento.LUZ:
			return Modo.ESTRELLA
		Elementos.Elemento.OSCURIDAD:
			return Modo.HUMO
		Elementos.Elemento.VACIO:
			return Modo.VACIO
	return Modo.VENENO


# [sombra, base, luz, nucleo]. Un estado que no sea el veneno (si algun dia hay otro Filo de estado)
# sale de su color, aclarado y oscurecido.
static func rampa(cod: int) -> Array:
	if es_prisma(cod):
		# El shader la repinta en arcoiris ('arcoiris'); de base, blancos para que tenga luz que teñir.
		return [Color(0.45, 0.45, 0.5), Color(0.8, 0.8, 0.85), Color(0.95, 0.95, 1.0), Color(1.0, 1.0, 1.0)]
	var e: int = elemento(cod)
	if RAMPAS.has(e):
		return RAMPAS[e]
	if estado(cod) == StatusEffects.Id.VENENO:
		return RAMPA_VENENO
	var c: Color = color(cod)
	return [c.darkened(0.6), c, c.lightened(0.35), c.lightened(0.7)]
