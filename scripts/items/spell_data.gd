# ============================================================
#  spell_data.gd
#  RECURSO (Resource) con los DATOS de un HECHIZO. Se guarda como .tres.
#
#  Los hechizos se lanzan RECITANDO un encantamiento: una o varias FRASES en
#  orden. En combate, cada turno el juego muestra un test tipo examen (a/b/c/d)
#  con la frase correcta mezclada con distractores del repositorio (SpellBook).
#  Aciertas -> avanzas a la siguiente frase; fallas -> backfire (te daña).
#
#  La LONGITUD del hechizo = numero de frases:
#    1 frase  = CORTO   (T1 recitas, T2 dispara)
#    2 frases = MEDIO   (T1, T2 recitas, T3 dispara)
#    3 frases = LARGO   (T1, T2, T3 recitas, T4 dispara)
#
#  De momento solo se implementa el tipo ATAQUE (daño). BUFF/DEBUFF quedan
#  definidos en el modelo pero se implementan en una tarea futura (con KAN-58).
# ============================================================

extends "res://scripts/items/magia/campos_arbol.gd"
class_name SpellData

# CURACION va AL FINAL, como todo enum que viaje en un .tres: meterla en medio le cambiaria el tipo
# a todos los hechizos que hay detras.
#
# Un hechizo de CURACION no pega: su dano_base es lo que CURA (ver StatsMath.resolve_heal) y su
# alcance se lee sobre los ALIADOS -- OBJETIVO es "a uno del grupo" y TODOS es "a todo el grupo".
enum TipoEfecto { ATAQUE, BUFF, DEBUFF, CURACION }

# ALCANCE del hechizo: a cuantos enemigos llega el AREA.
#   OBJETIVO   = solo al que tengas seleccionado (lo de siempre).
#   ADYACENTES = al seleccionado y a los de su izquierda y derecha. Con 4 enemigos uno se
#                salva: es la contrapartida de que la magia de area sea la reina del grupo.
#   TODOS      = a todos los vivos.
enum Alcance { OBJETIVO, ADYACENTES, TODOS }

@export var nombre: String = "Hechizo"
@export var tipo: TipoEfecto = TipoEfecto.ATAQUE

# Frases del encantamiento EN ORDEN. Se recitan una por turno. El tamaño define
# corto/medio/largo. Deberian salir del repositorio de SpellBook.REPOSITORIO.
#
# OJO: el numero de frases es LARGO DE RECITADO, no PODER, y no sirve para saber lo valioso que es
# un hechizo. Tormenta y los mantos gastan las mismas frases y no estan ni de lejos al mismo nivel.
# Para "cuanto vale" esta `rareza`, aqui abajo.
@export var frases: Array[String] = []

# LO VALIOSO QUE ES este hechizo. Escala de Upgrades.Rareza (la MISMA que el equipo, no una nueva):
# asi un "raro" quiere decir lo mismo en un grimorio que en una espada, y el revelado del gacha se
# lleva gratis el color y el destello (Upgrades.rareza_color / rareza_intensidad).
#
# Es un CAMPO y no algo derivado a proposito. Se intento atarlo al numero de frases y no vale: la
# longitud del recitado no dice nada del poder. "Cuanto vale este hechizo" es una decision de
# diseño, y las decisiones de diseño se escriben, no se adivinan.
#
# Manda el REPARTO DEL GACHA (ver Game.gacha.PESO_RAREZA_GRIMORIO): cada banda tiene su peso y dentro de
# la banda se reparte a partes iguales. Por eso añadir un hechizo nuevo NO toca codigo — entra en
# su banda y el reparto se recoloca solo.
#
# Va en el HECHIZO y no en el grimorio porque el libro es solo el envoltorio: lo que tiene poder es
# la magia. Asi los cofres y cualquier fuente futura heredan la rareza sin apuntarla otra vez.
# Se declara como int, igual que `elemento`, para no atar el .tres al orden de un enum.
@export var rareza: int = Upgrades.Rareza.COMUN

# Coste de maná (se descuenta AL EMPEZAR el casteo; si fallas, se pierde).
@export var coste_mana: int = 5

# RAW del hechizo: se escala con la Magia del lanzador (magia_factor) y con el
# magic_amp del arma (bastones/varitas, futuro KAN-95). PROVISIONAL -> Excel.
# OJO: este NO es el numero que hay que enseñar en pantalla; para eso esta dano_mostrado().
#
# LA REGLA DE DAÑO (21/09/2026, decision del usuario): el daño TOTAL contra 3 enemigos en fila
# (principal + los de al lado + rebotes + bolas que salpican) es
#     BASE × (1 + 0,85 × (frases − 1)) × (1 + 0,05 × rareza)
# La BASE es el total de su HERMANA comun de 1 frase (Andanada = Brasa, Rayo = Descarga, Torrente =
# Rocio, Pulso arcano = Pulso menor), porque cada una es "su version baja pero mejor" y no pueden pegar
# todas igual; las que no tienen hermana salen de la media de Brasa, Descarga y Rocio (22,4).
# Se mide el TOTAL y no el golpe al principal: comparando solo el principal, el Estallido (que pega a los
# lados) hacia dos veces y media lo que las demas. Las comunes de 1 frase se quedan como estan.
# La comprueba tools/prueba_magias_regla: si metes una magia nueva, que salga de ahi y no a ojo.
# En las CURACIONES es lo que cura (ver StatsMath.resolve_heal); esas van aparte y NO siguen esta regla.
@export var dano_base: float = 10.0

# CURACION: fraccion de la VIDA MAXIMA del que la recibe que se cura, ademas de la parte que sale
# del poder magico (dano_base por StatsMath.resolve_heal).
#
# Misma FORMA que la pocion (ConsumableData: plano + cura_pct) pero la cura de un hechizo es
# INSTANTANEA: entra entera al lanzarlo, no gotea por turnos. El % hace que la magia siga sirviendo cuando las vidas son enormes, y la parte
# magica hace que un mago con buen baston cure mas que uno pelado. Solo con el %, subir la Magia no
# haria nada; solo con la parte magica, la cura se quedaria en un rasguño a los pocos tiers.
@export var cura_pct: float = 0.0

# EL AREA de una curacion de grupo lanzada en el MAPA: cura a todos los que esten a esta distancia del
# que la lanza (decision del usuario, 21/09/2026). En combate no hay distancias y va a todo el grupo.
# Empezo en 350 y se bajo a 200 al verlo: con 350 cubria media sala.
const RADIO_CURA_AREA := 200.0
const _TFormulaCura := preload("res://scripts/items/magia/formula_cura.gd")   # (06/12) la formula de las curas

# ELEMENTO del hechizo (Elementos.Elemento): decide la resistencia/debilidad del objetivo.
# NINGUNO = daño mágico neutro (no lo modula ningún elemento). Ver elements.gd.
# Con 'elemento_mix' (abajo) sigue siendo el elemento de IDENTIDAD del hechizo: el que usa
# la imbuicion y el que vale de fallback si no hay reparto.
@export var elemento: int = Elementos.Elemento.NINGUNO

# --- MULTI-GOLPE (KAN: Tormenta) ---
# Nº de GOLPES en que se reparte el dano_base. 1 = un solo impacto (lo normal).
# Cada golpe se resuelve por separado: elige su elemento, se mitiga y tira SUS estados.
# La mitigacion es LINEAL en el ataque, asi que partir el daño no cambia el total: lo que
# cambia es que cada golpe pasa por la tabla de tipos con SU elemento y ve el estado del
# objetivo TAL COMO ESTA en ese momento (los golpes de antes ya han podido mojarlo).
@export var hits: int = 1

# REPARTO de elementos entre los golpes: { Elementos.Elemento: peso }. Vacio = todos los
# golpes usan 'elemento'. Tormenta: { AGUA: 0.7, RAYO: 0.3 } -> llueve mucho y cae algun
# rayo, en orden ALEATORIO. Los pesos no hace falta que sumen 1 (se normalizan solos).
@export var elemento_mix: Dictionary = {}

# ¿Los golpes siguen el ORDEN del elemento_mix en vez de sortearse?
#
# false (lo normal) = mezcla: cada golpe tira su elemento al azar con esos pesos. Es lo que quiere
# Tormenta, donde llueve y caen rayos sin orden ninguno.
#
# true = SECUENCIA: los primeros golpes son del primer elemento escrito, los siguientes del
# segundo, y asi. Es para los hechizos donde el orden ES el hechizo — el Shock termico prende y
# LUEGO moja, porque el agua sobre algo que ya arde pega mas (Elementos.AMPLIFICA_POR_ESTADO).
# Sorteando, la mitad de las veces caia al reves y el hechizo no hacia lo que dice su nombre.
#
# OJO: manda el orden en que este ESCRITO el elemento_mix en el .tres, asi que reordenarlo cambia
# lo que hace el hechizo.
@export var mix_en_orden: bool = false

# DIBUJO PROPIO. -1 = el de siempre, que se elige por el ELEMENTO de cada golpe (una bola de fuego,
# un rayo, una ola). Con un valor >= 0 manda este y se usa para TODOS los golpes del hechizo.
#
# Hace falta cuando el hechizo es una SOLA cosa contada en varios golpes y el reparto por elemento
# la parte en pedazos sin relacion: el Shock termico salia como una bola de fuego y, detras, la ola
# del agua barriendo la fila -- dos conjuros seguidos en vez de un impacto que quema y luego moja.
#
# Es el mismo campo que ya tienen las habilidades (AbilityData.fx_estilo) y con el mismo sentido.
@export var fx_estilo: int = -1

# DIBUJO DE LA SALPICADURA, o sea lo que le llega a un VECINO. -1 = el de siempre.
#
# Va aparte de fx_estilo porque NO es lo mismo: al vecino no le llega el conjuro, le llega lo que ha
# reventado en el principal. Con un solo campo, el Shock termico mandaba una bola volando a CADA
# enemigo de al lado -- tres proyectiles cruzando la pantalla en vez de una explosion que alcanza a
# los que estaban cerca. Es la misma distincion que ya hace _estilo_salpicon con los elementos
# (a los lados de una Brasa les llega la ONDA, no otra bola).
@export var fx_estilo_salpicon: int = -1

# UN SOLO DIBUJO PARA TODOS, en vez de uno por enemigo.
#
# Los efectos se dan de alta POR OBJETIVO, asi que un hechizo de area saca una copia encima de cada
# bicho. Para casi todos esta bien (cuatro brasas cayendo son cuatro brasas), pero hay hechizos que
# son UNA cosa grande que os cae a todos encima: el Eclipse no son cuatro agujeros negros, es uno.
#
# Con esto activado, los golpes por objetivo dejan de dibujar —siguen saliendo su numero y su
# temblor, que eso si es por victima— y se pinta UN efecto, anclado al enemigo del centro y con
# tamaño para cubrir la fila entera.
@export var fx_unico: bool = false

# --- MULTI-OBJETIVO: AREA y REBOTES ---
# Eje DISTINTO al de 'hits': los golpes son POR OBJETIVO. Un hechizo de area con hits=3 le
# mete sus 3 golpes a CADA enemigo que alcanza, y cada golpe sigue tirando su elemento del
# reparto. Los dos ejes se multiplican y no se estorban.
#
# El daño de cada objetivo es dano_base x su MULTIPLICADOR: el principal cobra
# 'dano_objetivo' y el salpicon 'dano_salpicon'. Estan separados para que un mismo alcance
# valga para "150% / 75%" (Brasa) y para "80% a todos" (Rocio).
@export var alcance: Alcance = Alcance.OBJETIVO
@export var dano_objetivo: float = 1.0
@export var dano_salpicon: float = 0.0

# --- LA FORMA EN EL MAPA (combate tactico) -----------------------------------------------------
# Que trozo de SUELO tapa el hechizo cuando se pelea en el mapa. Mismo criterio y mismos numeros
# que AbilityData.forma (ver su comentario): -1 = deducela del alcance, 0 PUNTO, 1 CIRCULO,
# 2 CONO, 3 LINEA, 4 RECTANGULO. La ficha manda; la deduccion solo evita tener que tocar los 30
# hechizos de golpe. Un aliento sale CONO, una lluvia CIRCULO y un rayo LINEA, y eso se decide
# hechizo a hechizo.
@export var forma: int = -1
@export var forma_radio: float = 0.0
@export var forma_apertura: float = 0.0
@export var forma_desde_quien_ataca: bool = false
# LA HUELLA EN EL MAPA, hechizo a hechizo (26/09, las magias una a una). Mismos campos y mismo sentido que en
# AbilityData: el hechizo se APUNTA al elegirlo (antes de la primera frase) y cae en ESE sitio al soltarlo
# (ver magia-tactico-se-apunta-al-empezar). -1 = aun sin huella: va como en la fila.
@export var forma_apunte: int = -1
@export var forma_rango: float = 0.0          # LIBRE: lo mas lejos que puede caer el centro
@export var forma_ancho: float = 0.0          # LINEA
@export var forma_solo_primero: bool = false  # LINEA: se lo lleva solo el primero que se cruza (un proyectil)
# CUÑAS: el CONO partido a lo ancho en tantas cuñas; la del centro es la 0 y hacia fuera suben (con 5: 0 en
# medio, 1 a los lados, 2 en los bordes). La Brasa: el centro de la llamarada quema mas que los bordes.
@export var forma_cunas: int = 0
# El multiplicador de daño por cuña (0 = la del centro). Sin cuñas, todos cobran dano_objetivo.
@export var forma_escalas: Array[float] = []
# CADENA (la Descarga en el mapa): > 0 = los rebotes saltan al enemigo MAS CERCANO del ultimo tocado que
# aun no haya recibido, hasta esta distancia en px; si no hay ninguno, la cadena se corta.
@export var forma_cadena: float = 0.0
# A UNO DE LOS TUYOS (el Vendaje de luz en el mapa): la huella se pone sobre un aliado y se lo echas a ese.
@export var forma_a_aliados: bool = false
# EMPUJE (el Torrente): px que se aparta a cada enemigo al que le entra (negativo = hacia fuera, como el Bastonazo).
@export var forma_tiron: float = 0.0
# CAIDA CON LA DISTANCIA (el Estallido solar): [centro, borde] = el multiplicador de daño en el centro del circulo
# y en su borde; entre medias, segun lo lejos del centro que quede el cuerpo. Vacio = todos cobran igual.
@export var forma_caida: Array[float] = []
# ATRAE AL CENTRO (la Vorágine): px que arrastra hacia el centro de la huella a cada enemigo que pilla; a mas cerca
# del centro, mas tira (del 50% en el borde al 100% en medio), sin pasarse del centro.
@export var forma_atrae: float = 0.0
# SALPICON EN EL MAPA de un hechizo DISPERSO (la Tormenta): los golpes de su elemento alcanzan ademas a los que
# esten a estos px del que lo recibe. 0 = no salpica.
@export var forma_salpicon: float = 0.0
# EL IMAN (30/10, el jefe: "la Descarga es infumable de acertar, es un punto diminuto"): > 0 = al SOLTARLA, si alguien
# esta en su zona de enganche, la magia va a el. En un PUNTO/CIRCULO es el radio de esa zona y se la lleva el enemigo mas
# cercano a su centro; en una LINEA es su anchura y la linea se gira hacia el primero que pilla. 0 = sin iman.
# Ver CombatTactico.punto_con_iman.
@export var forma_iman: float = 0.0
# SU EFECTO EN EL MAPA (SueloRoto.Tipo, los MAGIA_*): lo que se ve al soltarlo, y a cada uno le llega el golpe
# cuando le alcanza. -1 = ninguno (se pinta como en la fila).
@export var suelo_mapa: int = -1

# REBOTES: impactos EXTRA, despues del area, cada uno a un enemigo VIVO al AZAR. Pueden
# repetir objetivo y pueden caer en el principal: en 1v1 rebotan todos sobre el unico
# enemigo. No se pueden dirigir, y esa es su gracia y su limite.
@export var rebotes: int = 0
@export var dano_rebote: float = 0.0
# ¿Los rebotes tiran los ESTADOS del hechizo? NO por defecto, y a proposito: un rebote es la
# misma descarga arqueando, no un lanzamiento nuevo. Si tirasen estados, en 1v1 los rebotes
# caerian todos sobre el mismo bicho y multiplicarian las tiradas (3 golpes al 30% = 66%
# pasarian a ser 12 tiradas = 99%), o sea que prob_total() de la ficha MENTIRIA... y solo
# cuando hay pocos enemigos. Asi la ficha dice la verdad con 1 y con 4.
@export var rebote_estados: bool = false

# --- DISPERSION: los GOLPES caen repartidos a enemigos VIVOS al AZAR ---
# Distinto de los rebotes: aqui cada uno de los 'hits' es un lanzamiento de pleno derecho.
# Cada golpe elige un vivo al azar (recalculado por golpe, nunca un cadaver) y aplica ahi el
# ALCANCE del hechizo: si 'alcance' salpica, cada golpe ademas lame a los adyacentes de SU
# punto de impacto. A diferencia de los rebotes, SI tira los estados (una tormenta moja y una
# andanada quema). En 1v1 todo cae sobre el unico enemigo, asi que no pierde daño single.
#   Tormenta: hits=20, alcance=OBJETIVO -> 20 impactos sueltos repartidos.
#   Andanada: hits=4,  alcance=ADYACENTES -> 4 bolas al azar que salpican 150/75 donde caen.
@export var dispersa: bool = false

# --- IMBUICION: el hechizo no pega, TIÑE tus golpes de arma con su 'elemento' ---
# imbue_tipo: 0 = no es imbuicion | 1 = ARMA (solo ofensiva) | 2 = CUERPO (ademas te da la
# AFINIDAD del elemento: resistencias, debilidades e inmunidades; casteo mas largo).
# imbue_pct: fraccion del daño que se añade como daño ELEMENTAL (0.30 = +30%). Porcentual a
# proposito: escala sola con tu Fuerza/arma/mejoras y no hay que retunearla nunca.
@export var imbue_tipo: int = 0
@export var imbue_pct: float = 0.0
# Duracion en ATAQUES, no en turnos: cada ataque que lanzas (basico o habilidad) gasta un uso.
# Si durase turnos, recitar un conjuro largo te la fundiria antes de poder pegar con ella.
@export var imbue_usos: int = 0
# ESTADO que aplican tus golpes imbuidos (StatusEffects.Id; -1 = ninguno) y su probabilidad
# BASE en igualdad de poder. La prob. real la escala un CONTEST de tu Magia vs la Resistencia
# del rival (neutra en igualdad, sube contra debiles, baja contra fuertes). Las de CUERPO
# llevan menos prob. que las de ARMA: a cambio dan la afinidad entera.
@export var imbue_estado: int = -1
@export var imbue_prob: float = 0.0
# FRANJA de la afinidad que da el imbue de CUERPO (solo aplica si imbue_tipo = 2).
# 1.0 = como una criatura PURA del elemento (×0.5 / ×1.5). 0.4 = imbuido (×0.8 / ×1.2):
# no es lo mismo SER de fuego que haberte echado un manto encima. Ver Elementos.
@export var imbue_intensidad: float = 0.4
# El elemento NO esta escrito: se sortea entre Elementos.TODOS al lanzarlo. El 'elemento' del .tres
# deja de mandar y solo sirve de color por defecto en la ficha (ahi no hay a quien preguntarle que
# salio). Es lo que separa al mitico de un manto normal: pega mucho mas, pero no eliges CONTRA QUE.
@export var imbue_elemento_aleatorio: bool = false
# PRISMATICA (el Manto prismatico): no se queda con un elemento, SORTEA uno en cada golpe que das y en cada uno
# que recibes (Combatant.rodar_prisma). Se ve en arcoiris (ImbueVisual.BIT_PRISMA).
@export var imbue_prisma: bool = false
# VELOCIDAD mientras dure la imbuicion (1.10 = +10%). Va pegado a los USOS y no a los turnos: es el
# manto el que te ligerea, asi que tiene que apagarse con el manto y no con un contador aparte.
# Por eso NO es el estado Presteza, que dura turnos y se te caeria a mitad de los 25 ataques.
@export var imbue_spd_mult: float = 1.0

@export_multiline var descripcion: String = ""

# --- ESTADOS ALTERADOS que aplica el hechizo (KAN-58 Fase 3) ---
# Lista de StatusApplication. Un hechizo puede aplicar VARIOS: p.ej. Tormenta =
# Rayo + Aturdido. En cada uno, 'prob' es la BASE por frase. Ver status_application.gd.
@export var efectos: Array = []
# EL ARBOL de esta ficha (22/11, memoria rangos-magias-y-habilidades): sus nodos (scripts/items/nodo_mejora.gd), que
# la van modificando. Lo monta Mejoras.montar para la pelea con los que haya cogido cada personaje.
@export var arbol: Array = []
# LA POTENCIA DEL NIVEL (24/11, el prestamo): ver AbilityData.potencia. Daño x potencia, mana x potencia_coste.
@export var potencia: float = 1.0
@export var potencia_coste: float = 1.0

const ESTADO_PROB_MAX := 0.95


# Numero de frases (= turnos de recitado). 1=corto, 2=medio, 3=largo.
func longitud() -> int:
	return frases.size()


# Nº de golpes REAL (minimo 1).
func golpes() -> int:
	return maxi(hits, 1)

func es_multigolpe() -> bool:
	return golpes() > 1


# ¿Los golpes que SOBRAN saltan a otro enemigo? En los de un solo objetivo con varios golpes
# (Vorágine, Venablo, Pulso arcano): si el objetivo cae al primero, los demas no se tiran a la basura,
# van a otro vivo (ver combat_magia._saltar_sobrantes). Es REGLA y no un campo: un hechizo de varios
# golpes a uno solo que los pierde al matar era justo el que pegaba menos de su categoria.
# Los de area ya reparten por su cuenta y los dispersos eligen victima en cada bola.
func sobrantes_saltan() -> bool:
	return tipo == TipoEfecto.ATAQUE and es_multigolpe() and not dispersa and alcance == Alcance.OBJETIVO


# Nº de REBOTES real (nunca negativo).
func rebotes_n() -> int:
	return maxi(rebotes, 0)


# ¿Salpica a alguien mas que al objetivo? (un alcance de area con multiplicador a 0 no salpica).
func salpica() -> bool:
	return alcance != Alcance.OBJETIVO and dano_salpicon > 0.0


# ¿Toca a mas de un enemigo? Lo que decide si el combate usa la ruta multi-objetivo (y su
# log compacto) o la de siempre.
func es_multiobjetivo() -> bool:
	return salpica() or rebotes_n() > 0 or dispersa


# Peso (0..1) de un elemento en el reparto. Sin reparto: 1.0 para el elemento del hechizo.
func peso_elemento(elem: int) -> float:
	if elemento_mix.is_empty():
		return 1.0 if elem == elemento else 0.0
	var total: float = 0.0
	for e in elemento_mix:
		total += maxf(0.0, float(elemento_mix[e]))
	if total <= 0.0:
		return 0.0
	return maxf(0.0, float(elemento_mix.get(elem, 0.0))) / total


# Nº de golpes que se espera que salgan de 'elem' (media). Con elem < 0 = todos los golpes.
func golpes_esperados(elem: int) -> float:
	if elem < 0:
		return float(golpes())
	return float(golpes()) * peso_elemento(elem)


# ELEMENTO de UN golpe: tirada ponderada sobre 'elemento_mix'. Sin reparto, siempre el
# elemento del hechizo. Es lo que hace que el orden agua/rayo sea ALEATORIO.
func elemento_de_golpe(indice: int = -1, total_golpes: int = 0) -> int:
	if elemento_mix.is_empty():
		return elemento
	var total: float = 0.0
	for e in elemento_mix:
		total += maxf(0.0, float(elemento_mix[e]))
	if total <= 0.0:
		return elemento

	# EN ORDEN: los golpes se reparten por tramos siguiendo el ORDEN EN QUE ESTA ESCRITO el
	# elemento_mix, en vez de sortearse. Hace falta cuando el hechizo CUENTA UNA SECUENCIA y no una
	# mezcla: en el Shock termico el fuego tiene que entrar ANTES que el agua, porque lo que hace
	# daño de mas es el agua cayendo sobre algo que ya arde (ver Elementos.AMPLIFICA_POR_ESTADO).
	# Al azar, la mitad de las veces el agua llegaba primero y el hechizo no hacia lo que promete.
	if mix_en_orden and indice >= 0 and total_golpes > 0:
		# El centro del tramo que le toca a este golpe, medido sobre la suma de los pesos.
		var pos: float = (float(indice) + 0.5) / float(total_golpes) * total
		var acumulado: float = 0.0
		for e in elemento_mix:
			acumulado += maxf(0.0, float(elemento_mix[e]))
			if pos <= acumulado:
				return int(e)
		return elemento

	var r: float = randf() * total
	for e in elemento_mix:
		r -= maxf(0.0, float(elemento_mix[e]))
		if r <= 0.0:
			return int(e)
	return elemento   # por redondeo


# Probabilidad de aplicar un efecto EN UNA TIRADA.
#  - 1 golpe   -> la longitud del hechizo la multiplica: un conjuro largo es mas fiable.
#  - N golpes  -> es la prob POR GOLPE tal cual: la fiabilidad ya la dan las N tiradas
#                 (multiplicarla ademas por la longitud la dispararia). Ver prob_total().
func efecto_prob(app: StatusApplication) -> float:
	# (13/12) la del arbol (Prende mas, Siempre prende...): nodos_magia la usa para el PRIMER efecto en vez de la de la ficha
	var pr: float = prob_estado if prob_estado >= 0.0 and not efectos.is_empty() and efectos[0] == app else app.prob
	if es_multigolpe():
		return clampf(pr, 0.0, ESTADO_PROB_MAX)
	return clampf(pr * float(longitud()), 0.0, ESTADO_PROB_MAX)


# Probabilidad ACUMULADA de que un efecto acabe entrando en todo el hechizo: 1 - (1-p)^n,
# con n = los golpes en los que ese efecto llega a tirarse (los de su elemento_req).
# Es la que va a la FICHA: con 20 golpes, un 9% por golpe es un ~74% de verdad.
func prob_total(app: StatusApplication) -> float:
	var p: float = efecto_prob(app)
	var n: float = golpes_esperados(int(app.elemento_req))
	if n <= 0.0:
		return 0.0
	return clampf(1.0 - pow(1.0 - p, n), 0.0, ESTADO_PROB_MAX)


# "Corto" / "Medio" / "Largo" segun el nº de frases del encantamiento.
func longitud_texto() -> String:
	match longitud():
		1: return "Corto"
		2: return "Medio"
		3: return "Largo"
	return "Muy largo"


# ALCANCE en texto, DERIVADO de los multiplicadores ("150% al objetivo · 75% a los
# adyacentes"). "" si el hechizo no salpica.
func alcance_texto() -> String:
	if not salpica():
		return ""
	var obj: int = roundi(dano_objetivo * 100.0)
	var sal: int = roundi(dano_salpicon * 100.0)
	match alcance:
		Alcance.ADYACENTES:
			return "%d %% al objetivo · %d %% a los adyacentes" % [obj, sal]
		Alcance.TODOS:
			# Reparto plano (Rocio): decirlo de una vez en vez de repetir el mismo numero.
			if is_equal_approx(dano_objetivo, dano_salpicon):
				return "%d %% a todos los enemigos" % obj
			return "%d %% al objetivo · %d %% al resto" % [obj, sal]
	return ""


# REBOTES en texto ("3 rebotes de 50% al azar"). "" si no rebota.
func rebotes_texto() -> String:
	if rebotes_n() <= 0:
		return ""
	return "%d rebote%s de %d %% al azar" % [
		rebotes_n(), "" if rebotes_n() == 1 else "s", roundi(dano_rebote * 100.0)]


# DISPERSION en texto ("4 golpes dispersos al azar"). "" si no dispersa.
func dispersa_texto() -> String:
	if not dispersa:
		return ""
	return "%d golpes dispersos al azar" % golpes()


# LO QUE CURA a alguien de 'vida_max'. 'parte_magica' es la del que lanza (StatsMath.resolve_heal) y
# 'entre' a cuantos se reparte: la de grupo divide TODO (el % y la parte fija) entre los que alcanza.
# Un solo sitio para el combate, el mapa y la ficha, que si no acaban contando curas distintas.
func cura_de(vida_max: float, parte_magica: float, entre: int = 1, pct_magia: float = 0.0) -> float:
	return ((cura_pct + pct_magia) * vida_max + parte_magica) / float(maxi(entre, 1))   # (06/12) pct_magia: formula_cura.gd


func es_imbuicion() -> bool:
	return imbue_tipo > 0

# ¿Cae sobre los TUYOS en vez de sobre un enemigo? Filos y Mantos, curaciones y buffs puros. Son las que
# se pueden recitar en el mapa sin bicho delante (ver casteo_mapa) y las que te meten en la pelea de un
# compañero si se las echas a alguien que esta peleando.
# ¿Sin la media barra de mas tras la primera frase? (26/11, el jefe: las imbuiciones y las magias de BUFF empiezan
# directas la siguiente barra; las curaciones, como siempre).
func sale_directa() -> bool:
	return imbue_tipo > 0 or tipo == TipoEfecto.BUFF

func es_apoyo() -> bool:
	return imbue_tipo > 0 or tipo == TipoEfecto.CURACION or tipo == TipoEfecto.BUFF

# ¿Es una CURA DE AREA? En el mapa cura a todos los que esten a RADIO_CURA_AREA (ver player.casteo_jug._curar_en_area)
# y lo reparte entre ellos; en combate, a todo el grupo.
func es_cura_de_area() -> bool:
	return tipo == TipoEfecto.CURACION and alcance == Alcance.TODOS

# ¿Va a TODO EL GRUPO, sin elegir a nadie? Las curaciones de alcance TODOS y los buffs cuyos estados
# son todos a_todo_el_grupo. Mismo criterio que combat._va_a_aliado, pero al reves.
func es_de_grupo() -> bool:
	if imbue_tipo > 0:
		return radio_imbuir() > 0.0   # (13/12) el Filo / Manto para el grupo y el Heraldo del Vacío, tambien desde el mapa
	if tipo == TipoEfecto.CURACION:
		return alcance == Alcance.TODOS
	if tipo != TipoEfecto.BUFF:
		return false
	var alguno := false
	for a in efectos:
		if a == null or a.estado < 0 or a.en_objetivo:
			continue
		if not bool(a.get("a_todo_el_grupo")):
			return false
		alguno = true
	return alguno

func imbue_texto() -> String:
	return "cuerpo" if imbue_tipo == 2 else "arma"


# El daño que se ENSEÑA, que no es el campo crudo: lleva dentro el multiplicador GLOBAL de la
# magia (StatsMath.SPELL_DAMAGE_MULT), que se aplica a todos los hechizos de todo el mundo en
# resolve_spell. Es del HECHIZO, no de quien lo lanza, asi que su sitio es este.
#
# Estuvo un tiempo colandose en el "Poder magico" de la ficha de personaje, y ahi mentia dos veces:
# hacia creer que tenias un +50% arcano de la nada (un tio sin magia leia ×1.50) y ademas dejaba la
# ficha del hechizo diciendo 10 cuando el bicho recibia 15. Aqui cuadra: daño del hechizo × tu poder.
func dano_mostrado() -> float:
	return dano_base * StatsMath.SPELL_DAMAGE_MULT


# ============================================================
#  DESCRIPCION MECANICA: lo que hace el hechizo, en FICHA TECNICA
#  Antes era una tabla de filas sueltas ("Al objetivo 9 / Alcance 100%·50% / Salpicon 5 a cada
#  uno / Rebotes 3 de 55%") que no decia lo que hace el hechizo: soltaba cinco datos y que los
#  recompusieras tu.
#
#  El registro es SECO y por LINEAS, estilo ficha de habilidad de Honkai: una linea por cosa que
#  pasa (como llega, cuanto pega, que estados deja), los datos de contexto entre parentesis y sin
#  florituras. Nada de prosa corrida: esto se consulta a mitad de un combate, no se lee.
#
#  Los PORCENTAJES son del daño del hechizo (el numero que la ficha enseña justo encima, ya con el
#  poder magico de quien lo lee), que es el papel que en Honkai hace "of Sparxie's ATK".
#
#  Sale TODO de los campos, como el resto de textos de este fichero: si tocas un .tres, la ficha se
#  mueve sola. La 'descripcion' sigue siendo solo SABOR y no repite ni una cifra.
# ============================================================
#  'ref' = el daño al 100% de QUIEN lo lee (dano_mostrado × su poder magico). Con el, cada
#  porcentaje lleva al lado el numero real entre parentesis: "un 150% (44)". Un % solo dice la
#  proporcion; el numero dice si el hechizo mata algo. A 0 (sin personaje delante) se enseñan
#  solo los porcentajes.
#
#  'cura_magica' = la parte de la cura que pone quien la lee (Game.estados_mapa.cura_magica_de). Solo la miran las
#  CURACIONES, y va aparte de 'ref' porque la cura NO escala como el daño (ver StatsMath.resolve_heal).
#  < 0 = no hay nadie delante y se dice sin numero.
# (12/12) + lo que añaden los nodos cogidos del arbol (scripts/items/magia/texto_del_arbol.gd), con su titulo.
func descripcion_mecanica(ref: float = 0.0, cura_magica: float = -1.0) -> String:
	var extra: Array = load("res://scripts/items/magia/texto_del_arbol.gd").lineas(self)
	var t: String = _descripcion_sin_arbol(ref, cura_magica)
	var al_final = load("res://scripts/items/efectos_al_final.gd")   # (12/12) los estados, explicados debajo
	var mults: Dictionary = {}
	var e_arbol = load("res://scripts/items/magia/efecto_del_arbol.gd")
	for a in efectos:
		if a != null and int(a.estado) >= 0 and float(e_arbol.mult(self, a)) > 0.0:
			mults[int(a.estado)] = float(e_arbol.mult(self, a))
	if cura_limite > 0.0:   # Al límite / Amparo: el Baluarte entra con este + (nodos_magia, nodos_luz)
		mults[StatusEffects.Id.BALUARTE] = 1.0 + cura_limite
	if extra.is_empty():
		return al_final.anadir(t, mults)
	# (12/12, el jefe: "la descripcion base cambia para implementar lo nuevo"): dentro, al lado de lo que ya dice
	var causa: Array = []
	for a in efectos:
		if a != null and int(a.estado) >= 0 and a.en_objetivo:
			causa.append(String(StatusEffects.def(int(a.estado)).get("nombre", "")))
	var l: Array = load("res://scripts/items/juntar_del_arbol.gd").juntar(Array(t.split("\n")), extra, causa)
	return al_final.anadir("\n".join(l), mults)


func _descripcion_sin_arbol(ref: float = 0.0, cura_magica: float = -1.0) -> String:
	var forma_l: String = forma_texto()
	if es_imbuicion():
		return _con_forma(forma_l, _texto_imbuicion())
	if tipo == TipoEfecto.CURACION:
		var lineas_cura: Array = [_texto_curacion(cura_magica, ref)]
		var est_cura: String = _texto_estados("a quien alcanza", true)
		if est_cura != "":
			lineas_cura.append(est_cura)
		return _con_forma(forma_l, "\n".join(lineas_cura))
	if tipo != TipoEfecto.ATAQUE or dano_base <= 0.0:
		# BUFF/DEBUFF sin daño: solo tienen sus estados que contar, y van a UN objetivo (no hay
		# area que "alcance" a nadie).
		return _con_forma(forma_l, _texto_estados("a cada enemigo alcanzado" if _forma_de_area() else "a ese enemigo", true))

	var lineas: Array = []
	lineas.append(_texto_ataque(ref) if engendros <= 0 else load("res://scripts/ui/arbol/texto_fauces.gd").ataque(self, ref))   # (13/12)
	var mezcla: String = _texto_mezcla()
	if mezcla != "":
		lineas.append(mezcla)
	var reb: String = _texto_rebotes(ref)
	if reb != "":
		lineas.append(reb)
	if sobrantes_saltan() and not (_con_huella() and int(forma) == 1):
		lineas.append("Si el enemigo cae antes, los golpes que quedan saltan a otros enemigos.")
	var est: String = _texto_estados("a cada enemigo alcanzado" if (es_multiobjetivo() or _forma_de_area()) else "a ese enemigo")
	if est != "":
		lineas.append(est)
	# UNA LINEA POR COSA: en un parrafo corrido hay que releer para encontrar el dato que buscas.
	return _con_forma(forma_l, "\n".join(lineas))


static func _con_forma(forma_l: String, resto: String) -> String:
	return resto if forma_l == "" else forma_l + "\n" + resto


# ------------------------------------------------------------
#  EL REPASO DEL 17/11 (estilo HSR, docs/guia_textos.md): el daño de un hechizo es «un X % del ATAQUE MAGICO del
#  lanzador», la misma stat que enseña la ficha del personaje (MenuScaffold._TFilasDefensa.dano_magico = el daño de Pulso menor con su
#  poder magico). Asi un hechizo de daño_base B es B / (el de Pulso menor) veces ese Ataque magico. Y la FORMA del mapa
#  en su propia linea, en casillas, como las habilidades (AbilityData._forma_txt).
# ------------------------------------------------------------
const HECHIZO_REFERENCIA := "res://resources/spells/pulso_menor.tres"
static var _base_referencia: float = -1.0

static func base_referencia() -> float:
	if _base_referencia < 0.0:
		var sp = load(HECHIZO_REFERENCIA)
		_base_referencia = float(sp.dano_base) if sp != null and float(sp.dano_base) > 0.0 else 1.0
	return _base_referencia


# 'f' (un multiplicador del hechizo: dano_objetivo, una cuña...) en % del Ataque magico, y el numero real con 'ref'.
func _pct_am(f: float, ref: float = 0.0) -> String:
	var v: float = f * dano_base / base_referencia()
	var txt: String = "%d %%" % roundi(v * 100.0)
	if ref <= 0.0 or AbilityData.modo_cifras == AbilityData.ModoCifras.PORCENTAJE:
		return txt
	if AbilityData.modo_cifras == AbilityData.ModoCifras.NUMERO:
		return AbilityData.num_txt(f * ref)
	return "%s (%s)" % [txt, AbilityData.num_txt(f * ref)]


func _con_huella() -> bool:
	return int(forma) >= 0 and int(forma_apunte) >= 0


# ¿Su huella es un AREA (pilla a todos los de dentro)? El punto, la linea de un proyectil y lo de un aliado, no.
func _forma_de_area() -> bool:
	return _con_huella() and int(forma) > 0 and not forma_solo_primero and not forma_a_aliados


# La huella como la ve la pelea (CombatTactico.crear_huella_hechizo, que vive en scripts/ui), para su linea de forma.
func _huella() -> AbilityData:
	var ab := AbilityData.new()
	ab.forma = forma
	ab.forma_apunte = forma_apunte
	ab.forma_radio = forma_radio
	ab.forma_apertura = forma_apertura
	ab.forma_rango = forma_rango
	ab.forma_ancho = forma_ancho
	ab.forma_solo_primero = forma_solo_primero
	ab.forma_a_aliados = forma_a_aliados
	ab.forma_desde_quien_ataca = forma_desde_quien_ataca
	# A UNO de los tuyos (Vendaje, Filos) salvo que caiga ALREDEDOR del lanzador (Fortaleza): se elige en toda la zona.
	if forma_a_aliados and int(forma_apunte) != 2:
		ab.objetivo_aliado = AbilityData.Objetivo.ALIADO
		ab.forma_rango = 0.0
	return ab


# «Forma: círculo · 2 casillas de radio · donde apunte, hasta 5 casillas.» "" sin huella o si va a uno solo.
func forma_texto() -> String:
	if not _con_huella():
		return ""
	if fort_distancia:   # (12/12) FORTALEZA A DISTANCIA: un circulo donde apunta (nodos_fortaleza.aliados)
		return "Forma: círculo · %s de radio · donde apunte, hasta %s." % [AbilityData.casillas_txt(forma_radio), AbilityData.casillas_txt(forma_rango)]
	var t: String = _huella()._forma_txt(false)
	return t.replace("alrededor de quien la usa", "alrededor del lanzador")


# La frase del DAÑO: a quien llega y cuanto, en % del Ataque magico del lanzador.
func _texto_ataque(ref: float) -> String:
	var elem_txt: String = "" if elemento == Elementos.Elemento.NINGUNO else " de %s" % Elementos.nombre(elemento)
	# Con reparto de elementos no se puede decir "de Rayo" a secas: lo aclara _texto_mezcla().
	if not elemento_mix.is_empty():
		elem_txt = ""
	var como: String = "del Ataque mágico del lanzador como Daño Mágico%s" % elem_txt
	var reparto: String = "" if not es_multigolpe() or dispersa else ", repartido en %d golpes" % golpes()
	var huella: bool = _con_huella()
	var t: int = int(forma)
	var del_f: String = AbilityData._DEL_FORMA[t] if huella and t > 0 and t < AbilityData._DEL_FORMA.size() else ""

	# DISPERSO: las bolas caen solas (Tormenta, Andanada). Los numeros van POR GOLPE (el motor divide escala/n,
	# combat._resolver_dispersa): en un disperso el total no significa nada.
	if dispersa:
		var n: float = float(golpes())
		var donde: String = ("los enemigos %s" % del_f) if del_f != "" else "los enemigos"
		var s: String = "Descarga %d golpes%s que caen al azar sobre %s" % [golpes(), elem_txt, donde]
		if not elemento_mix.is_empty():
			var partes: Array = []
			for e in elemento_mix:
				partes.append("%s de %s" % [_pct(peso_elemento(int(e))), Elementos.nombre(int(e))])
			s += " (%s)" % ", ".join(partes)
		s += ".\nCada uno inflige un %s %s al enemigo que alcanza" % [_pct_am(dano_objetivo / n, ref), como]
		if salpica() and (not huella or forma_salpicon > 0.0):
			var a_quien_s: String = "los que estén a menos de %s de él" % AbilityData.casillas_txt(forma_salpicon) \
				if huella and forma_salpicon > 0.0 else "los %s" % _vecinos_texto()
			if not elemento_mix.is_empty():
				s += "; los golpes de %s infligen además un %s a %s" % [Elementos.nombre(elemento),
					_pct_am(dano_salpicon / n, ref), a_quien_s]
			else:
				s += " y un %s a %s" % [_pct_am(dano_salpicon / n, ref), a_quien_s]
		return s + "."

	if huella and t > 0 and not forma_a_aliados:
		if forma_solo_primero:
			return "Inflige un %s %s solo al primer enemigo que encuentra%s." % [_pct_am(dano_objetivo, ref), como, reparto]
		if forma_cunas > 1 and not forma_escalas.is_empty():
			# Las CUÑAS del cono: la 0 en el centro y hacia fuera suben (Brasa: el centro quema mas que los bordes).
			var n_esc: int = mini(forma_escalas.size(), (forma_cunas + 1) / 2)
			var partes_c: Array = []
			for k in n_esc:
				var donde_k: String = "en el centro" if k == 0 else ("en los bordes" if k == n_esc - 1 else "a los lados")
				partes_c.append("un %s %s" % [_pct_am(float(forma_escalas[k]), ref), donde_k])
			return "Inflige a todos los enemigos %s %s %s%s." % [del_f, _y(partes_c), como, reparto]
		if forma_caida.size() >= 2:
			return "Inflige a todos los enemigos %s un %s %s en el centro, que baja hasta un %s en el borde%s." % [
				del_f, _pct_am(float(forma_caida[0]), ref), como, _pct_am(float(forma_caida[1]), ref), reparto]
		return "Inflige un %s %s a todos los enemigos %s%s." % [_pct_am(dano_objetivo, ref), como, del_f, reparto]

	# UN PUNTO (con huella) o sin huella todavia: el de siempre, con su salpicon.
	if alcance == Alcance.TODOS and salpica() and is_equal_approx(dano_objetivo, dano_salpicon):
		return "Inflige un %s %s a todos los enemigos%s." % [_pct_am(dano_objetivo, ref), como, reparto]
	var base: String = "Inflige un %s %s a un enemigo" % [_pct_am(dano_objetivo, ref), como]
	if salpica():
		var vecinos: String = "a los que estén a menos de %s de él" % AbilityData.casillas_txt(45.0) \
			if huella else "a los %s" % _vecinos_texto()
		base += " y un %s %s" % [_pct_am(dano_salpicon, ref), vecinos]
	return base + reparto + "."


# LO QUE CURA, en ficha: el % de la vida maxima de quien la recibe mas la parte del que la lanza. La de
# grupo dice ademas que REPARTE, que es lo que cambia la cuenta: sola te lo llevas entero.
# (17/11, su eleccion) La parte magica de la cura, «como las demas»: en % del ATAQUE MAGICO del lanzador. La formula NO
# cambia (StatsMath.resolve_heal: la Magia y el baston cuentan la mitad, decision del 21/09), asi que ese % no es fijo:
# se calcula con quien la lanza (baja un poco segun sube su Magia o mejora su baston) y siempre dice la verdad.
# 'ref' = el daño al 100 % de este hechizo con su poder (como en el resto de la ficha): de ahi sale su Ataque magico.
func _texto_curacion(cura_magica: float, ref: float = 0.0) -> String:
	# (06/11, pase de textos) "el lanzador" (lo pidio el jefe: la magia no se porta, se lanza) y sin px.
	var fija: String = " + una parte del Ataque mágico del lanzador"
	var atq_mag: float = ref * base_referencia() / dano_base if ref > 0.0 and dano_base > 0.0 else 0.0
	if cura_magica >= 0.0 and atq_mag > 0.0:
		var pct: int = roundi(cura_magica / atq_mag * 100.0)
		match AbilityData.modo_cifras:
			AbilityData.ModoCifras.NUMERO:
				fija = " + %s" % AbilityData.num_txt(cura_magica)
			AbilityData.ModoCifras.PORCENTAJE:
				fija = " + un %d %% del Ataque mágico del lanzador" % pct
			_:
				fija = " + un %d %% (%s) del Ataque mágico del lanzador" % [pct, AbilityData.num_txt(cura_magica)]
	elif cura_magica >= 0.0:
		fija = " + %s" % AbilityData.num_txt(cura_magica)
	if alcance == Alcance.TODOS:
		# Con huella, a los de dentro de ella (17/11, como Fortaleza): «a todos los aliados del círculo».
		var a_quien: String = "todos los aliados (fuera de combate, a los que estén cerca)"
		if _con_huella() and int(forma) > 0:
			a_quien = "todos los aliados %s" % AbilityData._DEL_FORMA[int(forma)]
		return ("Cura a %s con una cantidad de vida equivalente "
			+ "al %s de la vida máxima de cada uno%s.\nSe reparte entre todos los que alcanza: con 4 aliados, cada uno "
			+ "recibe un cuarto.") % [a_quien, "%s (%s)" % [_pct(cura_pct), _TFormulaCura.frase_magia()], fija]
	return "Cura a un aliado con una cantidad de vida equivalente al %s (%s) de su vida máxima%s." % [_pct(cura_pct), _TFormulaCura.frase_magia(), fija]


# A quien llega el salpicon, en palabras.
func _vecinos_texto() -> String:
	return "adyacentes" if alcance == Alcance.ADYACENTES else "demás enemigos"


# El reparto de elementos entre los golpes ("De esos golpes, un 70% de Agua y otro 30% de Rayo").
# Solo para los NO dispersos: en un disperso el reparto va dentro de la primera frase, porque de el
# depende cuales salpican (ver _texto_ataque).
func _texto_mezcla() -> String:
	if elemento_mix.is_empty() or dispersa:
		return ""
	# (13/12) EN ORDEN (el Shock termico): se dice el orden y, si el Agua va detras del Fuego, el shock (elements.gd)
	if mix_en_orden and elemento_mix.size() == golpes():
		return load("res://scripts/items/magia/texto_shock.gd").frase(self)
	var partes: Array = []
	for e in elemento_mix:
		partes.append("un %s de %s" % [_pct(peso_elemento(int(e))), Elementos.nombre(int(e))])
	return "De esos golpes, %s." % _y(partes)


func _texto_rebotes(ref: float) -> String:
	if rebotes_n() <= 0:
		return ""
	var veces: String = "vez" if rebotes_n() == 1 else "veces"
	var cuanto: String = "un %s del Ataque mágico del lanzador" % _pct_am(dano_rebote, ref)
	if ensanarse:   # (12/12) VUELTA AL PRIMERO: la frase lo dice (antes, «Los rebotes ya no saltan a otros» aparte)
		return "Después vuelve a caer %d %s sobre el primer enemigo e inflige %s cada vez." % [rebotes_n(), veces, cuanto]
	if _con_huella() and forma_cadena > 0.0:
		return ("Después salta %d %s, %s al enemigo más cercano que aún no la haya recibido (a menos de %s), e "
			+ "inflige %s en cada salto. Si no queda nadie nuevo a tiro, el salto vuelve a caer sobre uno de los cercanos, "
			+ "también el mismo.") % [rebotes_n(), veces, "cada una" if rebotes_n() > 1 else "y va", AbilityData.casillas_txt(forma_cadena), cuanto]
	return ("Después salta %d %s a enemigos al azar e inflige %s en cada salto. "
		+ "Puede alcanzar varias veces al mismo enemigo.") % [rebotes_n(), veces, cuanto]


# Los estados que aplica, con la probabilidad ACUMULADA de todo el hechizo (prob_total), que es la
# unica que significa algo cuando hay 20 golpes.
#
# (06/11, pase de textos) "Tiene un 82 % de probabilidad base de causar Quemadura a cada enemigo alcanzado": la
# probabilidad dice de que es. Los buffs NO llevan %: sobre los tuyos entran siempre (combat_magia: "a uno mismo,
# siempre"). Con 'detalle' (hechizos sin daño: Debilidad, Fortaleza) se dice ademas QUE hace y CUANTO dura, que si
# no la ficha solo daba un nombre.
func _texto_estados(a_quien: String, detalle: bool = false) -> String:
	var dis = load("res://scripts/items/magia/texto_dispersa.gd")   # (13/12) la Tormenta: por golpe
	if dis.vale(self):
		return dis.estados(self)
	# (17/11, como HSR) Los que solo cambian stats se dicen por lo que hacen: «reducir el Ataque de ese enemigo en un 20 %
	# durante 3 turnos», «Aumenta el Ataque de todos los aliados del círculo en un 25 % durante 3 turnos». Los que tienen
	# mecanica propia (Quemadura, Mojado...), por su nombre.
	var quien: String = a_quien.trim_prefix("a ")
	var trozos: Array = []
	var buffs: Array = []
	var grupo: bool = false
	for a in efectos:
		if a == null or int(a.estado) < 0:
			continue
		if bool(a.get("a_todo_el_grupo")) and not a.en_objetivo:
			grupo = true
	var a_quien_b: String = "todos los aliados" if grupo else "un aliado"
	if forma_a_aliados and _con_huella() and int(forma_apunte) == 2 and int(forma) > 0:
		a_quien_b = "todos los aliados %s" % AbilityData._DEL_FORMA[int(forma)]
	if fort_distancia:
		a_quien_b = "todos los aliados del círculo"
	var out: Array = []
	for a in efectos:
		if a == null or int(a.estado) < 0:
			continue
		var id_est: int = int(a.estado)
		var nom: String = String(StatusEffects.def(id_est).get("nombre", "?"))
		var durante: String = _durante_estado(a)
		if a.en_objetivo:
			# (12/12, el jefe: "lo suyo es decir que mete ese efecto y luego decir que es lo que hace, abajo"): el estado va por su
			var st: String = ""
			var accion: String = st + durante if st != "" \
				else (load("res://scripts/items/texto_control.gd").accion(id_est, (a_quien if trozos.is_empty() else "a ese mismo").trim_prefix("a "), durante, 1, "este hechizo el que")
					if StatusEffects.es_control(id_est)   # (12/12) los controles van por cargas
					else "causar %s %s%s" % [nom, a_quien if trozos.is_empty() else "a ese mismo", _detalle_estado(a) if detalle else durante])
			var p: int = roundi(prob_total(a) * 100.0)
			trozos.append(("un %d %% de probabilidad base de %s" if trozos.is_empty() else "un %d %% de %s") % [p, accion])
		else:
			var st2: String = ""   # (12/12) por su nombre; lo que hace, en el bloque de debajo
			if st2 != "":
				out.append(AbilityData._mayus(st2) + _durante_estado(a) + ".")
			else:
				buffs.append(nom + _detalle_estado(a))
	if not trozos.is_empty():
		out.push_front("Tiene %s." % (trozos[0] if trozos.size() == 1
			else ", ".join(trozos.slice(0, trozos.size() - 1)) + " y " + String(trozos[-1])))
	if not buffs.is_empty():
		out.append("Otorga a %s %s." % [a_quien_b, _y(buffs)])
	return " ".join(out)


# « durante 3 turnos» a secas (sin el parentesis de lo que hace).
func _durante_estado(a) -> String:
	var id_est: int = int(a.estado)
	var turnos: int = load("res://scripts/items/magia/efecto_del_arbol.gd").turnos(self, a)   # (12/12) con lo que cambia el arbol
	return " durante %d turno%s" % [turnos, "" if turnos == 1 else "s"] if turnos > 0 else ""


# " durante 3 turnos (Daño infligido +25 %)": lo que hace un estado y cuanto dura, del catalogo.
func _detalle_estado(a) -> String:
	var id_est: int = int(a.estado)
	var turnos: int = load("res://scripts/items/magia/efecto_del_arbol.gd").turnos(self, a)   # (12/12) con lo que cambia el arbol
	var s: String = ""
	if turnos > 0:
		s += " durante %d turno%s" % [turnos, "" if turnos == 1 else "s"]
	var m_e: float = load("res://scripts/items/magia/efecto_del_arbol.gd").mult(self, a)
	# (12/12) como en las habilidades: solo el cuanto de los que cambian una stat, no que hace cada estado
	var que: String = StatusEffects._TTextosEstado.efecto_legible(id_est, m_e) \
		if not StatusEffects._TTextosEstado._bonus(id_est, m_e, 1.0).is_empty() else ""
	que = ""   # (12/12) lo que hace va en el bloque de debajo (efectos_al_final.gd), con este mismo numero
	if que != "":
		s += " (%s)" % que
	return s


# EL ELEMENTO CON EL QUE ENTRA esta imbuicion. Los normales devuelven el suyo; el que va al azar
# saca uno de los cinco. Vive AQUI y no en cada punta a proposito: el combate y el mapa aplican
# imbuiciones por caminos separados, y si cada uno sorteara por su cuenta acabarian teniendo reglas
# distintas sin que nadie se enterase — que es exactamente como se cuela un bug de rama espejo.
func elemento_imbuido() -> int:
	if not imbue_elemento_aleatorio:
		return elemento
	return Elementos.AZAR_MAGIA[randi() % Elementos.AZAR_MAGIA.size()]


# Los FILOS y MANTOS no pegan: tiñen los golpes. Frase propia. (06/11, pase de textos: se le pueden echar a
# cualquiera del grupo, asi que habla del "aliado elegido", y la afinidad dice QUE resiste y CUANTO.)
# (13/12) Hasta donde llega una imbuicion que va A TODOS (0 = a uno): la del nodo «para el grupo», o la que ya es asi de por si.
func radio_imbuir() -> float:
	if filo_grupo > 0.0:
		return filo_grupo
	return forma_radio if imbue_tipo > 0 and forma_a_aliados and forma_apunte == CombatFormas.Apunte.ALREDEDOR else 0.0


func _texto_imbuicion() -> String:
	var que: String = "el cuerpo" if imbue_tipo == 2 else "el arma"
	# (12/12) FILO / MANTO PARA EL GRUPO: la frase ya dice a quien llega (antes: «de un aliado» + «Ya no se echa a un aliado»)
	var a_quien: String = ("de todos los aliados que estén a %s o menos del lanzador" % AbilityData.casillas_txt(radio_imbuir())) \
		if radio_imbuir() > 0.0 else "de un aliado"
	var lineas: Array = []
	if imbue_prisma:
		lineas.append("Imbuye de todos los elementos %s %s durante %d ataque%s: cada golpe que da y cada uno que recibe es de un elemento al azar." % [
			que, a_quien, imbue_usos, "" if imbue_usos == 1 else "s"])
	else:
		# Con elemento al azar la ficha NO puede nombrar uno: seria mentir en la mitad de las tiradas.
		var elem_txt: String = "un elemento al azar" if imbue_elemento_aleatorio else Elementos.nombre(elemento)
		lineas.append("Imbuye de %s %s %s durante %d ataque%s." % [
			elem_txt, que, a_quien, imbue_usos, "" if imbue_usos == 1 else "s"])
	# El % de la imbuicion es del daño del GOLPE de quien la lleva (su Fuerza y su arma), no del daño del hechizo.
	var de: String = "del elemento que salga" if (imbue_prisma or imbue_elemento_aleatorio) \
		else "de %s" % Elementos.nombre(elemento)
	var linea: String = "Lo que hace que cada golpe " + ("de cada uno" if radio_imbuir() > 0.0 else "de ese aliado") + " inflija además un %s de su Ataque físico como Daño Mágico %s" % [
		_pct(imbue_pct * filo_mult), de]
	if imbue_estado >= 0 and imbue_prob > 0.0:
		linea += " y tenga un %s de probabilidad base de causar %s" % [_pct(imbue_prob),
			String(StatusEffects.def(imbue_estado).get("nombre", "?"))]
	elif imbue_prisma and imbue_prob > 0.0:
		linea += " y tenga un %s de probabilidad base de causar el estado de ese elemento" % _pct(imbue_prob)
	lineas[lineas.size() - 1] = String(lineas[-1]).trim_suffix(".") + ", " + linea.substr(0, 1).to_lower() + linea.substr(1) + "."
	if imbue_tipo == 2:
		var afin: String = _texto_afinidad()
		if afin != "":
			lineas.append(afin)
	# La velocidad va en su propia linea: es un efecto de otra clase (no tiñe los golpes, mueve antes).
	if imbue_spd_mult > 1.0:
		lineas.append("Mientras dure, Velocidad +%s." % _pct(imbue_spd_mult - 1.0))
	return "\n".join(lineas)


# LA AFINIDAD DE UN MANTO, con sus numeros (06/11: "resiste lo mismo, ¿cuanto es lo mismo?", el jefe). Sale de la
# tabla de Elementos con la intensidad de un cuerpo IMBUIDO (no la de un bicho hecho de ese elemento).
func _texto_afinidad() -> String:
	if imbue_prisma:
		return "Además, en cada golpe que recibe, ese aliado se defiende como el elemento que salga."
	if imbue_elemento_aleatorio:
		return "Además, ese aliado toma la afinidad del elemento que salga."
	var menos: Array = []
	var mas: Array = []
	var perfil: Dictionary = Elementos.PERFIL_DEFECTO.get(elemento, {})
	if perfil.is_empty():
		return ""   # (13/12) el Vacío no da afinidad
	for e in perfil:
		var m: float = Elementos.escalar_intensidad(float(perfil[e]), Elementos.INTENSIDAD_IMBUIDO)
		var txt: String = "un %s %s de Daño de %s" % [_pct(absf(1.0 - m)), "menos" if m < 1.0 else "más", Elementos.nombre(int(e))]
		if m < 1.0:
			menos.append(txt)
		elif m > 1.0:
			mas.append(txt)
	var partes: Array = menos + mas
	var s: String = "Además, %s la afinidad de %s: recibe %s" % ["cada uno toma" if radio_imbuir() > 0.0 else "ese aliado toma", Elementos.nombre(elemento), _y(partes)]
	var inmune: Array = []
	for id in Elementos.inmunidades_de(elemento):
		inmune.append(String(StatusEffects.def(int(id)).get("nombre", "?")))
	if not inmune.is_empty():
		s += "%s y es inmune a %s" % ["," if partes.size() > 1 else "", _y(inmune)]
	s += "."
	var stun: float = Elementos.stun_taken_por_afinidad(elemento)
	if stun < 1.0:
		s += " La probabilidad de quedar Aturdido se reduce en un %s." % _pct(1.0 - stun)
	return s


# Una fraccion en porcentaje, con UN decimal solo si hace falta: "5%", "37.5%", "18.8%". Redondear
# a entero se comia justo lo que distingue a una bola de otra cuando el hechizo tiene muchas.
#
# Con 'ref' (el daño al 100% de quien lo lee) añade el numero REAL entre parentesis: "37.5% (19)".
# El porcentaje dice la proporcion, pero el que te dice si el hechizo mata algo es el numero.
func _pct(f: float, ref: float = 0.0) -> String:
	var v: float = f * 100.0
	# (06/11) coma decimal y espacio antes del %: "37,5 %".
	var txt: String = "%d %%" % roundi(v) if is_equal_approx(v, roundf(v)) else "%s %%" % ("%.1f" % v).replace(".", ",")
	return txt if ref <= 0.0 else "%s (%.0f)" % [txt, f * ref]


# Une una lista en lenguaje natural: "a", "a y b", "a, b y c".
func _y(lista: Array) -> String:
	if lista.size() <= 1:
		return "" if lista.is_empty() else String(lista[0])
	var ultimo: String = String(lista[lista.size() - 1])
	var resto: Array = lista.slice(0, lista.size() - 1)
	return "%s y %s" % [", ".join(resto), ultimo]


# RESUMEN mecanico GENERADO desde los campos (nunca hardcodeado en la descripcion, que
# queda para el SABOR). Version COMPACTA de una linea (campos separados por ·), para lista
# apretadas; la version en prosa que se lee es descripcion_mecanica().
func resumen() -> String:
	var p: Array = []
	p.append("%s (%d frase%s)" % [longitud_texto(), longitud(), "" if longitud() == 1 else "s"])
	p.append("%d maná" % coste_mana)
	if tipo == TipoEfecto.ATAQUE and dano_base > 0.0:
		var d: String = "%s del Ataque mágico" % _pct_am(dano_objetivo)
		if es_multigolpe():
			d += " en %d golpes" % golpes()
		if not elemento_mix.is_empty():
			# Reparto DERIVADO de los pesos: "70% Agua · 30% Rayo".
			var partes: Array = []
			for e in elemento_mix:
				partes.append("%d %% %s" % [roundi(peso_elemento(int(e)) * 100.0), Elementos.nombre(int(e))])
			d += " (%s)" % " · ".join(partes)
		elif elemento != Elementos.Elemento.NINGUNO:
			d += " de %s" % Elementos.nombre(elemento)
		p.append(d)
		# Alcance y rebotes: los textos salen de los multiplicadores, no escritos a mano.
		if salpica():
			# En un disperso con mezcla, solo el elemento de identidad salpica: no mentir diciendo
			# "X% a los adyacentes" como si salpicaran todos los golpes.
			if dispersa and not elemento_mix.is_empty():
				p.append("los golpes de %s salpican %d %% a los adyacentes" % [
					Elementos.nombre(elemento), roundi(dano_salpicon * 100.0)])
			else:
				p.append(alcance_texto())
		if rebotes_n() > 0:
			p.append(rebotes_texto())
		if dispersa:
			p.append(dispersa_texto())
	if tipo == TipoEfecto.CURACION:
		p.append("cura un %s (%s) de la vida + una parte del Ataque mágico del lanzador%s" % [_pct(cura_pct), _TFormulaCura.frase_magia(),
			" · repartido entre los aliados cercanos" if alcance == Alcance.TODOS else " · a un aliado"])
	if es_imbuicion():
		p.append("imbuye el %s de %s" % [imbue_texto(), "todos los elementos" if imbue_prisma
			else ("un elemento al azar" if imbue_elemento_aleatorio else Elementos.nombre(elemento))])
		p.append("+%d %% de daño" % roundi(imbue_pct * filo_mult * 100.0))
		p.append("%d ataque%s" % [imbue_usos, "" if imbue_usos == 1 else "s"])
		if imbue_estado >= 0 and imbue_prob > 0.0:
			p.append("%s %d %% al golpear" % [
				String(StatusEffects.def(imbue_estado).get("nombre", "?")),
				roundi(imbue_prob * 100.0)])
	for a in efectos:
		if a == null or int(a.estado) < 0:
			continue
		# El % que se enseña es el ACUMULADO de todo el hechizo (no el de una tirada suelta). Los buffs, sin %:
		# sobre los tuyos entran siempre.
		var nom_r: String = String(StatusEffects.def(int(a.estado)).get("nombre", "?"))
		if a.en_objetivo:
			p.append("%s %d %%" % [nom_r, roundi(prob_total(a) * 100.0)])
		else:
			p.append("%s (%s)" % [nom_r, "al grupo" if bool(a.get("a_todo_el_grupo")) else "a un aliado"])
	return " · ".join(p)
