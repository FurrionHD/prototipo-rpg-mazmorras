# ============================================================
#  elements.gd  (class_name Elementos)
#  Sistema ELEMENTAL: afinidades con resistencias/debilidades.
#  El daño elemental (hechizos ahora; arma imbuida en el futuro) se multiplica
#  segun el DEFENSOR: su override propio manda, si no la TABLA DE TIPOS por
#  defecto de su afinidad, si no neutro (×1.0).
#  Extensible: para meter Hielo u otros, se añaden al enum y a la tabla.
# ============================================================

extends RefCounted
class_name Elementos

# OJO: el VENENO no es un elemento, es solo un ESTADO (DoT). Quien resista el veneno lo
# declara con el override 'inmune_estados', no con una afinidad.
#
# LUZ y OSCURIDAD van AL FINAL y no se reordena nada. El elemento viaja por red COMO NUMERO y esta
# escrito en los .tres de resistencias: meter uno en medio le cambiaria el elemento a todo lo que
# hay detras, en las partidas guardadas y entre un cliente y otro. Al final no rompe nada.
#
# VIENTO (05/11, la Segadora mutante y el set Filo de aire): corta. De momento NO tiene magias ni imbucion: por eso NO entra
# en AZAR_MAGIA.
#
# HIELO (12/11, la tabla del 10/11; de momento solo el Slime de escarcha): congela. Tampoco tiene magias ni imbucion aun.
#
# VACIO (13/12, el jefe con el hechizo del gusano: "esto ya no es ni luz ni oscuridad"): lo de fuera de las brechas, la nada
# entre mundos. NADIE LO RESISTE: no tiene tabla (ni debiles ni resistentes) y se salta las resistencias a medida; solo cuentan
# los estados que amplifican todo. Va el ULTIMO del enum: los numeros de los demas no se mueven (guardados y .tres).
enum Elemento { NINGUNO, FUEGO, AGUA, RAYO, LUZ, OSCURIDAD, VIENTO, HIELO, VACIO }

const NOMBRE := {
	Elemento.NINGUNO: "Físico",
	Elemento.FUEGO: "Fuego",
	Elemento.AGUA: "Agua",
	Elemento.RAYO: "Rayo",
	Elemento.LUZ: "Luz",
	Elemento.OSCURIDAD: "Oscuridad",
	Elemento.VIENTO: "Viento",
	Elemento.HIELO: "Hielo",
	Elemento.VACIO: "Vacío",
}

# LOS ELEMENTOS DE VERDAD, sin el NINGUNO (que es "físico", o sea la ausencia de elemento).
#
# Existe para que nadie tenga que volver a escribir la lista a mano. La ficha de enemigo la tenia
# escrita con los tres de entonces, asi que al añadir Luz y Oscuridad habria seguido enseñando tres
# — y una ficha que se calla una debilidad es peor que una que no dice nada.
const TODOS: Array[int] = [Elemento.FUEGO, Elemento.AGUA, Elemento.RAYO, Elemento.LUZ,
	Elemento.OSCURIDAD, Elemento.VIENTO, Elemento.HIELO, Elemento.VACIO]

# LOS QUE PUEDEN SALIR AL AZAR de una imbucion (el grimorio que sortea; antes tambien el Manto prismatico). El viento aun no: no tiene manto
# ni colores de imbucion, y saldria un golpe sin dibujo. Cuando los tenga, se añade aqui y ya.
const AZAR_MAGIA: Array[int] = [Elemento.FUEGO, Elemento.AGUA, Elemento.RAYO, Elemento.LUZ, Elemento.OSCURIDAD]

# El ESTADO que deja un golpe imbuido de cada elemento: los mismos que llevan los mantos de uno solo
# (brasas, marea, centellas, aureo, umbrio). Lo usa el Manto prismatico al sortear su elemento.
const ESTADO_DE_IMBUIR := {
	Elemento.FUEGO: StatusEffects.Id.QUEMADURA,
	Elemento.AGUA: StatusEffects.Id.MOJADO,
	Elemento.RAYO: StatusEffects.Id.RAYO,
	Elemento.LUZ: StatusEffects.Id.VULNERABLE,
	Elemento.OSCURIDAD: StatusEffects.Id.CEGUERA,
	Elemento.VIENTO: StatusEffects.Id.SANGRADO,   # el viento corta (05/11)
	Elemento.HIELO: StatusEffects.Id.CONGELACION,   # el Frio (12/11)
}

# Icono de cada elemento (para el log: el rastro de golpes de un hechizo multi-elemento).
const ICONO := {
	Elemento.NINGUNO: "✨",
	Elemento.FUEGO: "🔥",
	Elemento.AGUA: "💧",
	Elemento.RAYO: "⚡",
	Elemento.LUZ: "☀",
	Elemento.OSCURIDAD: "🌑",
	Elemento.VIENTO: "💨",
	Elemento.HIELO: "❄",
	Elemento.VACIO: "🛸",   # la raja con estrellas (tools/iconos_estados_vacio.py)
}

# Color de cada elemento, para las PARTICULAS del cuerpo imbuido y del bicho elemental
# (ver Particulas.ascendentes). Los tonos NO son inventados aqui: se copian del ESTADO que ese
# mismo elemento provoca en StatusEffects.CATALOGO, para que no haya dos naranjas de fuego
# distintos en pantalla.
#   FUEGO -> el de QUEMADURA.
#   AGUA  -> el de MOJADO.
#   RAYO  -> AQUI SI se separa: el del estado (Electrizado) es azulado y se confundiria con el
#            agua a simple vista, asi que el rayo tira a amarillo. Lo que se lee de un vistazo
#            manda sobre la coherencia con el chip de estado.
# NINGUNO no tiene color: sin elemento no hay particulas (ver color()).
const COLOR := {
	Elemento.FUEGO: Color(1.0, 0.5, 0.1),
	Elemento.AGUA: Color(0.4, 0.7, 1.0),
	Elemento.RAYO: Color(1.0, 0.95, 0.4),
	# La LUZ tira a blanco calido y no a amarillo: el amarillo ya es el rayo, y dos amarillos en la
	# misma pantalla no se distinguen. La OSCURIDAD, a morado muy oscuro y NO a negro puro: sobre el
	# fondo del combate, que ya es casi negro, un efecto negro no se ve.
	Elemento.LUZ: Color(1.0, 0.97, 0.85),
	Elemento.OSCURIDAD: Color(0.42, 0.24, 0.55),
	# Verde palido: el blanco ya es de la luz y el azul, del agua.
	Elemento.VIENTO: Color(0.72, 0.95, 0.82),
	# El del Frio (su chip): azul hielo, mas blanco que el del agua.
	Elemento.HIELO: Color(0.6, 0.85, 1.0),
	# El de las brechas del hechizo: violeta vivo tirando a azul (la oscuridad es un morado apagado; no se confunden).
	Elemento.VACIO: Color(0.48, 0.32, 1.0),
}

# TABLA DE TIPOS por defecto: perfil de resistencia segun la AFINIDAD del defensor
# (multiplicador que RECIBE de cada elemento). Lo que no aparezca = 1.0 (neutro).
#   FUEGO: resiste Fuego (×0.5), débil a Agua (×1.5).
#   AGUA:  resiste Agua y Fuego (×0.5), débil a Rayo (×1.5).
#   RAYO:  resiste Rayo, debil al Viento.
# LA TABLA DEL 10/11 (con el jefe; "tabla tipo Pokemon", sin rueda forzada): el hielo se suma (el fuego lo resiste, al
# agua la congela) y Viento y Rayo se cuentan el uno al otro, como la luz y la oscuridad.
#   HIELO: resiste Hielo, debil al Fuego.
# Los valores de esta tabla son los del elemento PURO (intensidad 1.0).
const PERFIL_DEFECTO := {
	Elemento.FUEGO: { Elemento.FUEGO: 0.5, Elemento.HIELO: 0.5, Elemento.AGUA: 1.5 },
	Elemento.AGUA: { Elemento.AGUA: 0.5, Elemento.FUEGO: 0.5, Elemento.RAYO: 1.5, Elemento.HIELO: 1.5 },
	Elemento.RAYO: { Elemento.RAYO: 0.5, Elemento.VIENTO: 1.5 },
	# LUZ y OSCURIDAD se cuentan la una a la otra: cada una resiste lo suyo y es DEBIL a la
	# contraria. Es el unico par del juego que se aguanta mutuamente, y es lo que hace que valga la
	# pena tener las dos en el kit en vez de una sola.
	#
	# El x1.5 va contra el elemento OPUESTO y no contra los tres de siempre a proposito: si la luz
	# fuera fuerte contra todo, seria simplemente el elemento bueno.
	Elemento.LUZ: { Elemento.LUZ: 0.5, Elemento.OSCURIDAD: 1.5 },
	Elemento.OSCURIDAD: { Elemento.OSCURIDAD: 0.5, Elemento.LUZ: 1.5 },
	Elemento.VIENTO: { Elemento.VIENTO: 0.5, Elemento.RAYO: 1.5 },
	Elemento.HIELO: { Elemento.HIELO: 0.5, Elemento.FUEGO: 1.5 },
}

# FRANJAS DE INTENSIDAD de la afinidad. El perfil de arriba es el del elemento PURO; esta
# intensidad lo suaviza:   mult = 1 + (mult_puro - 1) × intensidad
# No es lo mismo ESTAR HECHO de fuego que haberte echado un manto de fuego por encima.
const INTENSIDAD_PURA := 1.0       # criatura del elemento (slime de fuego): ×0.5 / ×1.5
const INTENSIDAD_IMBUIDO := 0.4    # cuerpo imbuido (jugador):               ×0.8 / ×1.2


# Aplica la franja de intensidad al multiplicador de un elemento PURO.
static func escalar_intensidad(mult_puro: float, intensidad: float) -> float:
	return 1.0 + (mult_puro - 1.0) * intensidad


# Estados a los que te hace INMUNE tener esta afinidad. La inmunidad es CONSECUENCIA del
# elemento, no un dato suelto: un ser de fuego no se quema, y uno de agua tampoco (la apaga).
# Lo aprovechan los enemigos (slime de fuego) y el jugador al imbuirse el CUERPO.
const INMUNIDAD_POR_AFINIDAD := {
	Elemento.FUEGO: [StatusEffects.Id.QUEMADURA, StatusEffects.Id.RESCOLDO],    # eres fuego
	# El agua apaga el fuego. Y NO se puede mojar: un ser de agua ya conduce de por si, su
	# debilidad x1.5 al Rayo ES su humedad; mojarlo encima cobraria dos veces lo mismo (x2.25).
	Elemento.AGUA: [StatusEffects.Id.QUEMADURA, StatusEffects.Id.MOJADO, StatusEffects.Id.RESCOLDO],
	Elemento.RAYO: [StatusEffects.Id.RAYO],
	# A la LUZ no la deslumbras: es ella la que deslumbra.
	Elemento.LUZ: [StatusEffects.Id.CEGUERA],
	# La OSCURIDAD lleva DOS, como el agua, y por el mismo motivo: las dos le salen del mismo sitio.
	# Quien ES la sombra ve sin luz (no hay ceguera que valga) y no le teme a lo que hay dentro.
	Elemento.OSCURIDAD: [StatusEffects.Id.CEGUERA, StatusEffects.Id.MIEDO],
	# Al hielo ni le da frio ni se le congela.
	Elemento.HIELO: [StatusEffects.Id.CONGELACION, StatusEffects.Id.CONGELADO],
}

# Resistencia al ATURDIMIENTO por afinidad: multiplica la probabilidad de aturdir que RECIBES.
# El cuerpo imbuido de Rayo encaja mejor los golpes que atontan: RESISTENTE, no inmune.
const STUN_TAKEN_POR_AFINIDAD := {
	Elemento.RAYO: 0.6,
}

# Estados que AMPLIFICAN el daño elemental que RECIBE quien los sufre.
# Mojado -> el rayo te frie (+50%). Vive AQUI y no en status_effects.gd porque elements.gd ya
# depende de StatusEffects: al reves seria un CICLO de dependencias y no compilaria.
const AMPLIFICA_POR_ESTADO := {
	StatusEffects.Id.MOJADO: { Elemento.RAYO: 1.5 },
	# Quemado -> el agua le da el SHOCK TERMICO (+50%). Es lo mismo que revienta un vaso caliente
	# al meterlo bajo el grifo: no lo rompe el frio, lo rompe el salto.
	#
	# Es una regla GENERAL, no del hechizo que la estrena: cualquier golpe de agua sobre algo que
	# arde pega mas, venga de quien venga. Por eso vive aqui y no en un campo del Shock termico —
	# ahi seria un truco de un hechizo, y asi es una ley del mundo que el hechizo aprovecha.
	# Y EL VIENTO AVIVA EL FUEGO (05/11, el jefe): tambien x1,5 (las llamas que saltan a los de al lado: CombatEfectos._aviva).
	# Y LA SOBRECARGA (12/11): el rayo sobre lo que arde, tambien x1,5 (y empuja a los de al lado: CombatEfectos._reacciones).
	StatusEffects.Id.QUEMADURA: { Elemento.AGUA: 1.5, Elemento.VIENTO: 1.5, Elemento.RAYO: 1.5 },
	# SE ROMPE (12/11): un golpe FISICO (sin elemento) sobre un Congelado, x1,5, y lo suelta (CombatEfectos._reacciones).
	# Es la unica entrada con NINGUNO: por eso mult_recibido ya no corta en seco el golpe fisico.
	StatusEffects.Id.CONGELADO: { Elemento.NINGUNO: 1.5 },
}

# EL VIENTO A QUIEN ESTA EN EL AIRE (05/11, su idea): SUMA esto a lo que ya recibia, antes de los estados. Asi hasta la gargola,
# que resiste (x0,5), lo nota cuando se eleva: x1,0.
const VIENTO_EN_EL_AIRE := 0.5
# Y UN TOPE, por lo que se junta: polilla (1,5) + en el aire (0,5) + quemada (x1,5) serian x3. "me da miedo pasarme de daño".
const VIENTO_TOPE := 2.0


# Nombre legible de un elemento (para logs / UI).
static func nombre(elem: int) -> String:
	return String(NOMBRE.get(elem, "?"))


# Icono de un elemento (para el log).
static func icono(elem: int) -> String:
	return String(ICONO.get(elem, "✨"))


# ¿Este elemento se ve? NINGUNO (fisico) no pinta nada: un cuerpo sin imbuir no emana.
static func tiene_color(elem: int) -> bool:
	return COLOR.has(elem)


# Color de un elemento para las particulas. Blanco si no lo tiene, pero lo normal es preguntar
# antes con tiene_color() y no emitir en absoluto.
static func color(elem: int) -> Color:
	return COLOR.get(elem, Color.WHITE)


# Estados a los que es inmune quien tenga esta afinidad ([] si NINGUNO).
static func inmunidades_de(elem: int) -> Array:
	return INMUNIDAD_POR_AFINIDAD.get(elem, [])


# Multiplicador de la prob. de aturdir que recibe quien tenga esta afinidad (1.0 = neutro).
static func stun_taken_por_afinidad(elem: int) -> float:
	return float(STUN_TAKEN_POR_AFINIDAD.get(elem, 1.0))


# Amplificacion del daño de 'elem' por los ESTADOS del defensor (Mojado -> +50% Rayo).
static func mult_por_estados(elem: int, defender) -> float:
	var m := 1.0
	for e in defender.statuses:
		var tabla: Dictionary = AMPLIFICA_POR_ESTADO.get(e.id(), {})
		m *= float(tabla.get(elem, 1.0))
	return m


# El multiplicador PELADO del perfil de una afinidad, sin intensidad ni estados ni overrides:
# solo "¿esta afinidad resiste (o sufre) este elemento?". Lo usa Combatant.resiste_por_afinidad
# para decidir si a la imbuicion de cuerpo le toca pagar una carga.
static func mult_afinidad_pura(afinidad: int, elem: int) -> float:
	return float((PERFIL_DEFECTO.get(afinidad, {}) as Dictionary).get(elem, 1.0))


# Multiplicador de daño que RECIBE 'defender' de un ataque de elemento 'elem'.
# Prioridad: override propio del defensor > perfil por defecto de su afinidad > 1.0.
# Encima MULTIPLICA la amplificacion de sus ESTADOS (Mojado -> +50% de Rayo).
# 'defender' es un Combatant (tiene .elemento, .resist_elemental y .statuses).
static func mult_recibido(elem: int, defender) -> float:
	if defender == null:
		return 1.0
	if elem == Elemento.NINGUNO or elem == Elemento.VACIO:
		# el fisico no tiene tabla; el VACIO, a proposito: nadie lo resiste. Solo lo que lleve encima (Se rompe)
		var m_v: float = mult_por_estados(elem, defender)
		if elem == Elemento.VACIO and defender is Combatant:
			m_v *= load("res://scripts/core/combatant/herida_vacio.gd").mult(defender)   # (13/12) el herido recibe mas
		return m_v
	# El MANTO PRISMATICO defiende como un elemento al azar en cada golpe que le entra.
	if defender is Combatant and defender.imbue_prisma and defender.imbue_cuerpo:
		defender.rodar_prisma()
	var base: float
	# LA COSTRA DE SANGRE (18/11, el Coagulo y la Madre): con ella puesta, el agua la disuelve y el rayo le entra normal; sin
	# ella, lo suyo de siempre. Golpe a golpe (MutacionData.costra_resist).
	if defender is Combatant and defender.con_costra_sangre() and defender.costra_resist.has(elem):
		base = float(defender.costra_resist[elem])
	elif defender.resist_elemental.has(elem):
		# Override a medida: es un valor ABSOLUTO que puso el diseñador. No se escala.
		base = float(defender.resist_elemental[elem])
	else:
		# Perfil de la afinidad, suavizado por su FRANJA de intensidad (puro vs imbuido).
		var perfil: Dictionary = PERFIL_DEFECTO.get(defender.elemento, {})
		base = escalar_intensidad(float(perfil.get(elem, 1.0)), defender.elemento_intensidad)
	# RUNAS (08/10): la resistencia a un elemento de las sub-stats de armadura.
	var runa: float = float(defender.runa_resist_elem.get(elem, 0.0)) if defender is Combatant else 0.0
	if elem == Elemento.VIENTO and defender is Combatant and defender.en_el_aire():
		base += VIENTO_EN_EL_AIRE
	var m: float = base * mult_por_estados(elem, defender) * (1.0 - clampf(runa, 0.0, 0.9))
	return minf(m, VIENTO_TOPE) if elem == Elemento.VIENTO else m
