extends RefCounted
# ============================================================
#  alma.gd -- LA BARRA DE ALMAS DEL REY INMORTAL (14/12/2026, memoria minotauro-mutante; decidido por el jefe)
# ============================================================
#  Aparte de la vida tiene un ALMA (MutacionData.alma_frac de su vida maxima: 15 %, "como si tuviese un 115 % de vida").
#    - el daño de LUZ va entero al alma;
#    - el CONTUNDENTE, la mitad al alma y la mitad a la vida (con una maza, si no, se le rompia seguro);
#    - lo demas (corte, otras magias, lo que hace daño con el tiempo), a la vida.
#    - lo que el alma ya no puede parar pasa a la vida; y con el alma ROTA todo va a la vida.
#  SI SU VIDA LLEGA A 0 CON ALMA, no muere: se desmorona (recompone = 1) y en su turno siguiente vuelve con alma_vuelve de su vida
#  (35 %), GASTANDO el alma que le quedaba: la proxima es la de verdad. Desmoronado no se le puede hacer nada.
#  COMO SABE DE QUE ES EL GOLPE: StatsMath (y los golpes sueltos de los nodos) lo APUNTA en el que lo va a recibir justo antes de
#  take_damage, en el mismo fotograma. Sin apuntar, a la vida.
const CONTUNDENTE := 0.5


# 'luz' = que parte del golpe es de luz (0..1); lo demas, contundente o no.
static func apuntar(c: Combatant, luz: float, contundente: bool = false) -> void:
	if c.alma <= 0.0:
		return
	luz = clampf(luz, 0.0, 1.0)
	c.alma_parte = luz + (1.0 - luz) * (CONTUNDENTE if contundente else 0.0)
	c.alma_frame = Engine.get_process_frames()


static func elem(c: Combatant, e: int) -> void:
	apuntar(c, 1.0 if e == Elementos.Elemento.LUZ else 0.0)


# Le entra 'dmg': lo que es del alma se lo come ella. Devuelve lo que va a la vida.
static func repartir(c: Combatant, dmg: float, es_dot: bool) -> float:
	var parte: float = c.alma_parte if not es_dot and c.alma_frame == Engine.get_process_frames() else 0.0
	c.alma_parte = 0.0
	if parte <= 0.0 or dmg <= 0.0 or c.alma <= 0.0:
		return dmg
	var come: float = minf(dmg * parte, c.alma)
	c.alma -= come
	if c.alma <= 0.001:
		c.alma = 0.0
		print("[alma] a %s se le rompe el alma: ya no se levanta" % c.nombre)
	return dmg - come


# Su vida ha llegado a 0: true si se desmorona en vez de morir.
static func desmoronar(c: Combatant) -> bool:
	if c.alma <= 0.0 or c.recompone > 0:
		return false
	c.current_hp = 1.0
	c.recompone = 1
	c.limpiar_debuffs()
	print("[alma] %s se desmorona con alma (%.0f de %.0f): se recompone" % [c.nombre, c.alma, c.alma_max])
	return true


# Se levanta: gasta el alma.
static func levantar(c: Combatant) -> void:
	c.recompone = 0
	c.alma = 0.0
	c.current_hp = c.max_hp * c.alma_vuelve
	print("[alma] %s se levanta con %.0f de vida; ha gastado el alma" % [c.nombre, c.current_hp])


# Lo que se VE del alma ahora (espera al golpe que se la quita, como la costra), de 0 a 1.
static func vista(c: Combatant) -> float:
	if c.alma_max <= 0.0:
		return 0.0
	return clampf((c.vis_alma if c.vis_alma >= 0.0 else c.alma) / c.alma_max, 0.0, 1.0)
