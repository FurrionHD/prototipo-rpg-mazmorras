# ============================================================
#  consumable_data.gd
#  RECURSO con los DATOS de un OBJETO consumible (poción). Se guarda como .tres.
#  Las pociones CURAN POR EL TIEMPO (heal-over-time), no de golpe:
#   - En COMBATE: `cura_total` repartido en `turnos`. El PRIMER trozo cae en el mismo turno en
#     que la usas (los estados tiquean al inicio del turno, asi que si no, no veias nada subir
#     hasta tu turno siguiente) y el resto va como estado Regeneración en los turnos que queden.
#     Usarla GASTA tu turno, asi que premia aguantar/defender mientras tiquea (KAN-57). Y se le
#     puede dar a OTRO del grupo: eliges a quien en el submenu de Objeto.
#   - FUERA de combate: curan `cura_total` repartido en `segundos` de tiempo real, sobre la
#     persona a la que se la des (ver Game.consumo.beber_pocion_fuera / Game.estados_mapa.tick_heal). La cola de
#     goteo vive en su ficha (PersonajeData.heal_left), asi que cambiar de lider no se la roba.
#  Inventario: Game.consumables (ConsumableData -> cantidad). Se consiguen por ahora
#  desde el panel de debug (boton "OBJETOS").
# ============================================================

extends Resource
class_name ConsumableData

@export var nombre: String = "Poción"
@export_multiline var descripcion: String = ""

# Cura PLANA (fija) de la poción. Manda al principio y hace que las pociones viejas se
# queden cortas al escalar la vida (progresion por tiers: necesitas pociones mejores).
@export var cura_total: float = 30.0
# Cura EXTRA como fraccion de tu vida MAXIMA (0.12 = +12% de tu max_hp). Un pelin de % para
# que una poción vieja no caiga a "rasguño" de golpe, sin volverla eterna. 0 = solo plano.
@export var cura_pct: float = 0.0
# MANÁ que restaura (mismo modelo que la vida: plano + % del maná máx). Una poción de
# MANÁ tiene cura_total 0 y mana_total > 0; una de VIDA al reves; podria haber una mixta.
@export var mana_total: float = 0.0
@export var mana_pct: float = 0.0

# COMBATE: la cura/maná se reparte en estos turnos (efectivo/turnos por turno).
@export var turnos: int = 3
# FUERA de combate: se reparte en estos segundos de tiempo real.
@export var segundos: float = 6.0

# GRIMORIO: si lleva hechizo, este "consumible" no se bebe, se ESTUDIA. Al usarlo desde el
# inventario aprendes ese hechizo (Game.consumo.usar_consumible -> aprender_de_grimorio) y el libro
# se gasta. Un grimorio no cura ni da maná: sus campos de poción se quedan a 0.
@export var spell: SpellData = null

# VUELTA AL PUEBLO: si esta marcado, este "consumible" no se bebe ni se estudia: te teletransporta
# al pueblo desde dentro de la mazmorra (Game.consumo.usar_consumible -> volver_al_pueblo_con_objeto), como
# si cruzaras la puerta del piso del boss. Su ALCANCE es por pisos: solo funciona en el piso
# `piso_max_vuelta` o por debajo; mas hondo no te saca (y no se gasta). Es el eje de tier de este
# objeto: la version de la tienda T1 llega al 6, la de la T2 al 12.
@export var vuelve_al_pueblo: bool = false
@export var piso_max_vuelta: int = 6

# CEBO DE PESCA: si trae radio, este consumible no se bebe, ni se estudia, ni se come. Se PONE en el
# anzuelo desde el menu del estanque y hace que los peces que pasen a menos de `cebo_radio` px del
# corcho se giren hacia el y vayan a por el (ver FishingSpot._nadar).
#
# SIN CEBO NO HAY ATRACCION NINGUNA, y es a proposito: la pesca a pelo es la de siempre (los peces
# deambulan y pican los que se cruzan por accidente) y el cebo es lo que compras cuando quieres que
# vengan ellos. El unico eje del cebo es ese radio: no sesga especies ni tallas y no toca el
# minijuego — eso ultimo ya es terreno de la CAÑA (tool_mods.golpes_menos alarga la ventana).
#
# Se gasta al COBRAR la pieza, con un 80% de probabilidad (Game.consumo.gastar_cebo_al_cobrar): si el pez se
# te escapa o recoges el sedal no pagas nada, que es lo que impide que fallar el tiron cueste doble.
# Un cebo no cura ni da maná: sus campos de poción se quedan a 0.
@export var cebo_radio: float = 0.0

# PLATO DE COCINA: si trae efectos, este consumible no se bebe ni se estudia, se COME
# (Game.consumo.usar_consumible -> comer_plato). Cada efecto es un StatusApplication que le pone un estado
# largo (20 min) al que elijas del grupo. Ver StatusEffects Id.PLATO_*.
#
# Un plato no cura ni da maná: sus campos de poción se quedan a 0. Y solo puedes llevar UNO puesto:
# la exclusion la resuelve el propio estado por su "familia", no este recurso.
# Array SIN tipar, como AbilityData.efectos y por el mismo motivo: los Array tipados escritos a mano
# en un .tres dan problemas al cargar.
@export var efectos: Array = []
# TIER del plato: escala el BONUS del estado, no el valor. 1.0 = T1, 1.2 = T2 (un +10% pasa a +12%
# y un +5% a +6%). Va aqui y no en el estado porque el T1 y el T2 comparten estado y solo cambia
# cuanto aprieta: asi no hacen falta catorce entradas en el catalogo para siete platos.
@export var escala_efecto: float = 1.0

# TOCHO: si trae id, este "consumible" no se bebe, ni se estudia, ni se come. Se LEE
# (Game.consumo.usar_consumible -> leer_tocho). Es lo que sale del 65% + 25% de la Meditacion: un libro que
# NO enseña magia. Al leerlo se gasta y su entrada queda apuntada en la BIBLIOTECA de la partida
# (Game.biblioteca), donde se puede releer siempre. Venderlo SIN leer pierde la entrada, y eso es a
# proposito: es lo unico que hace que abrirlo antes de soltarlo por calderilla signifique algo.
#
# El id es la CLAVE de la biblioteca y no el nombre: el texto se va a repasar entero cuando el mundo
# este escrito (hoy son de relleno, con humor y sin lore que ate nada), y un retoque de titulo no
# puede borrarle a nadie una entrada que ya tenia.
@export var tomo_id: StringName = &""

# TOMO DE SABIDURIA: el 25% de la Meditacion. Es un tocho como los demas —se lee, se gasta y se
# colecciona— pero ademas suelta un pellizco de excelia MAGICA al que lo lee. Los de relleno (el
# 65%) llevan esto a 0 y solo dan el texto.
#
# Es un valor BASE, no la excelia que recibes: pasa por Game.excelia.ganar, que le aplica los rendimientos
# decrecientes de siempre segun lo lejos que estes de la base de tu nivel. O sea que el mismo tomo
# le da un empujon de verdad a un mago pelado y casi nada a uno hecho, sin tablas por tier.
# EL NUMERO ESTA SIN CUADRAR: ver Game.TOMO_EXCELIA_BASE.
@export var excelia_magia: float = 0.0

# PRECIO base de la tienda. Las de maná valen ~2.5 veces lo que las de vida equivalentes. Los
# grimorios conservan el suyo aunque ya no esten a la venta: es lo que te PAGAN por uno, y lo que
# vale un libro es justo lo que hace que soltarlo duela.
@export var valor_base: int = 100

# TIER del objeto: 1 = las "menores" de la tienda T1, 2 = las "medias" del Rey Slime, y asi.
#
# Hoy solo se usa para el ASPECTO en el suelo (ver drop_pickup.gd): el tier decide la FORMA del
# frasco -- una probeta estrecha las de tier 1, un matraz las de 2, un bulbo panzudo las de 3 --
# mientras que el color lo decide lo que lleva dentro. Asi se distingue de un vistazo una menor de
# una media, que es lo que no se veia teniendolo todo del mismo tamaño.
#
# Es un campo y no algo derivado de la potencia a proposito: la potencia de un tier y del siguiente
# se solapan (la menor +3 cura 85 y la media 90), asi que adivinarlo por el numero fallaria justo en
# el borde, que es donde importa.
@export var tier: int = 1


# EL NIVEL de esta pocion: el "+2" de "Poción de maná media +2", o 0 si no lo lleva.
#
# Sale del NOMBRE y no de un campo porque aqui el nivel es parte de la IDENTIDAD del objeto: cada
# nivel es su propio .tres (pocion_menor.tres, pocion_menor_1.tres, _2, _3), con su precio y su
# potencia, y no un extra que se le pega a una instancia como las mejoras del equipo. Un campo
# aparte seria un segundo sitio donde apuntar lo mismo, y el dia que discrepasen ganaria el
# equivocado.
#
# Lo usa la celda para pintarlo en su esquina igual que el +N de un arma (ver Game.mejora.mejoras_actuales).
func plus() -> int:
	var i: int = nombre.rfind("+")
	if i < 0:
		return 0
	var cola: String = nombre.substr(i + 1).strip_edges()
	return int(cola) if cola.is_valid_int() else 0

# COLOR del frasco cuando esta TIRADO EN EL SUELO (ver drop_pickup.gd). Se deja en transparente a
# proposito: asi el color lo DERIVA color_suelo() del propio contenido y no hay que rellenarlo a
# mano en cincuenta .tres (ni acordarse de tocarlo al crear el siguiente). Solo se pone aqui para
# forzar un objeto concreto que no encaje en ninguna familia.
@export var color_frasco: Color = Color(0, 0, 0, 0)


# Color con el que se ve este consumible en el SUELO. Por familia, y dentro de la familia por
# POTENCIA: una poción mayor de vida es un rojo mas vivo que una menor, asi que de un vistazo se
# distingue lo que merece la pena agacharse a coger sin leer el nombre.
#
# El eje de potencia es lo que cura/da (`cura_total` / `mana_total`) medido contra un tope suave:
# no hay tabla de tiers escrita a mano, o sea que una poción nueva se colorea sola.
func color_suelo() -> Color:
	if color_frasco.a > 0.0:
		return color_frasco
	# El morado de grimorio, IGUAL PARA TODOS, y es lo correcto: este color es el del DIBUJO (la tapa
	# del libro), y lo que dice es la FAMILIA -- morado el grimorio, ocre el tomo sabio, marron la
	# curiosidad. LA RAREZA NO VA AQUI: va en el FONDO de la celda, que es donde vive en todo el juego
	# (ver IconoItem.escalon). Hubo un intento de pintar la tapa del color de la rareza y lo que
	# conseguia era que un grimorio comun -- tapa gris -- pareciera una curiosidad.
	if es_grimorio():
		return Color(0.62, 0.42, 0.85)          # morado de libro
	# El tocho es libro tambien, pero APAGADO: de lejos tiene que distinguirse de un grimorio de
	# verdad sin leer el nombre, porque la gracia del gacha es justo esa decepcion. El de sabiduria
	# tira a ocre dorado: no es magia, pero algo da.
	if es_tocho():
		return Color(0.72, 0.58, 0.30) if es_tomo_sabio() else Color(0.47, 0.40, 0.33)
	if es_plato():
		return Color(0.92, 0.62, 0.28)          # naranja de guiso
	if es_cebo():
		return Color(0.55, 0.72, 0.32)          # verde de cebo
	if es_vuelta_pueblo():
		return Color(0.95, 0.85, 0.40)          # dorado de piedra
	# Pociones: rojo (vida) o azul (maná), de un tono APAGADO a uno VIVO segun lo que lleven dentro.
	# Una mixta tira al color de lo que mas aporte.
	var vida: float = cura_total
	var mana: float = mana_total
	if vida >= mana:
		return POCION_VIDA_FLOJA.lerp(POCION_VIDA_FUERTE, _t_potencia(vida, VIDA_BASE))
	return POCION_MANA_FLOJA.lerp(POCION_MANA_FUERTE, _t_potencia(mana, MANA_BASE))


# 0 = la poción mas floja de su familia, 1 = el tono mas vivo. La escala va por DUPLICACIONES y no
# por un tope fijo, porque la vida y el maná viven en ordenes de magnitud distintos (la menor de
# vida cura 23 y la de maná da 8): con un tope comun, las de maná se quedaban todas en el mismo
# azul. Asi cada vez que una poción dobla a la anterior sube un escalon, den lo que den, y una de
# un tier futuro se colorea sola sin tocar nada.
func _t_potencia(v: float, base: float) -> float:
	if v <= base:
		return 0.0
	return clampf(log(v / base) / log(2.0) / DOBLES_AL_TOPE, 0.0, 1.0)

# La poción mas floja de cada familia (la "menor" de hoy) es el arranque de la escala.
const VIDA_BASE := 20.0
const MANA_BASE := 7.0
# Cuantas veces tiene que DOBLAR la potencia para llegar al tono mas vivo. Cuatro deja sitio de
# sobra: hoy la media es poco mas de dos dobles de la menor.
const DOBLES_AL_TOPE := 4.0

const POCION_VIDA_FLOJA := Color(0.52, 0.13, 0.16)
const POCION_VIDA_FUERTE := Color(1.00, 0.33, 0.30)
const POCION_MANA_FLOJA := Color(0.15, 0.21, 0.52)
const POCION_MANA_FUERTE := Color(0.42, 0.66, 1.00)

func es_grimorio() -> bool:
	return spell != null

# ¿VA A LA BIBLIOTECA? Grimorios y tochos, los dos: los dos son libros que se leen una vez y los dos
# quedan apuntados. Es lo que decide si algo tiene entrada en la coleccion.
func en_biblioteca() -> bool:
	return tomo_id != &""

# ¿Es un TOCHO, o sea un libro que NO enseña magia? Un grimorio tambien lleva tomo_id (esta en la
# biblioteca), asi que hay que descontarlo EXPRESAMENTE: sin este `spell == null`, un grimorio
# entraba por la rama del tocho y su ficha pasaba a decir "se lee una vez" en vez de que hechizo
# enseña. Las dos preguntas se parecen y no son la misma.
func es_tocho() -> bool:
	return tomo_id != &"" and spell == null

# La SECCION de la biblioteca a la que pertenece. Se DERIVA, no se guarda en un campo: un campo
# seria un segundo sitio donde apuntar lo mismo, y el dia que discrepasen ganaria el equivocado.
func seccion_biblioteca() -> String:
	if es_grimorio():
		return "Grimorios"
	if es_tomo_sabio():
		return "Sabiduría"
	return "Curiosidades"

# ¿Este tocho da excelia al leerlo? (el "tomo de sabiduria" del 25%, frente al relleno del 65%).
func es_tomo_sabio() -> bool:
	return es_tocho() and excelia_magia > 0.0

# SER UN PLATO no es lo mismo que PONER UN ESTADO, aunque hasta ahora fueran la misma cosa: los
# platos eran lo unico del juego que usaba 'efectos', asi que "tiene efectos" bastaba para
# reconocerlos. El antidoto es lo segundo sin ser lo primero -- pone un estado y se BEBE -- y sin
# esta distincion el juego anunciaria que te lo comes, lo metia en la familia excluyente de la
# comida (tirandote el plato que llevaras puesto) y lo enseñaba con el resumen de un guiso.
#
# El por defecto es 'true' para que los diecisiete platos que ya existen sigan siendo platos sin
# tocarles el .tres: lo declara quien NO lo es.
@export var es_comida: bool = true

func es_plato() -> bool:
	return es_comida and not efectos.is_empty()


# ¿Pone estados al usarse SIN ser comida? (el antidoto). Se bebe como una pocion, pero antes de
# repartir la cura hay que aplicarle lo suyo -- ver Game.consumo.beber_pocion_fuera y Combat._usar_consumible.
func es_brebaje_de_estado() -> bool:
	return not es_comida and not efectos.is_empty()

func es_vuelta_pueblo() -> bool:
	return vuelve_al_pueblo

func es_cebo() -> bool:
	return cebo_radio > 0.0

# ============================================================
#  UNTURAS (03/10): frascos de la boticaria que se le untan al ARCO o a la BALLESTA con la habilidad Untar
#  (una preparacion, como Cargar: no acaba el turno). Se ponen como una IMBUICION de arma (Combatant.aplicar_imbue)
#  y duran untura_usos ATAQUES. Cada una hace lo que hace el enemigo del que sale su material.
#  - Venenos (25/12, el jefe): un escalon por debajo del Filo: tier impar [0.8, 0.2], par [0.2, 0.6, 0.2]; el tipo de veneno
#    por el tier (municion_hab.aplicar_untura). untura_reparto = la fila de la ESCALERA de su tier (lo pone el TIER DEL
#    FRASCO, no el del arma: si no, no tendria sentido hacer venenos mejores). Ver AbilityData.imbue_escalera.
#  - Elementales: untura_elemento + untura_pct de daño extra, y su estado con untura_prob.
#  - untura_extra_*: un SEGUNDO estado que solo se tira si el primero ha prendido (Debil, Lento, Ceguera).
# ============================================================
@export var untura_usos: int = 0           # 0 = no es untura
@export var untura_elemento: int = 0       # Elementos.Elemento (NINGUNO en los venenos)
@export var untura_pct: float = 0.0        # daño extra del elemento (fraccion de tu golpe)
@export var untura_estado: int = -1        # StatusEffects.Id
@export var untura_prob: float = 0.0       # prob. de que prenda (Destreza contra su Resistencia)
@export var untura_reparto: Array = []     # [] = una dosis; si no, la fila de la escalera de su tier
@export var untura_extra_estado: int = -1
@export var untura_extra_prob: float = 0.0

func es_untura() -> bool:
	return untura_usos > 0

# La ficha de la untura, todo sacado de los campos (06/11, pase de textos: al estilo de docs/guia_textos.md).
func resumen_untura() -> String:
	var l: PackedStringArray = []
	var nom_est: String = str(StatusEffects.def(untura_estado).get("nombre", "?")) if untura_estado >= 0 else ""
	if untura_elemento != Elementos.Elemento.NINGUNO:
		l.append("Los disparos infligen un daño adicional de %s equivalente al %d %% del daño del disparo." % [
			Elementos.nombre(untura_elemento), roundi(untura_pct * 100.0)])
	if untura_estado >= 0:
		l.append("Cada disparo que acierta tiene un %d %% de probabilidad base de causar %s." % [
			roundi(untura_prob * 100.0), nom_est])
	if not untura_reparto.is_empty():
		var partes: Array = []
		for i in untura_reparto.size():
			partes.append("%d (%d %%)" % [i + 1, roundi(float(untura_reparto[i]) * 100.0)])
		# "suma 1 acumulación (60 %), 2 (30 %) o 3 (10 %)"; con una sola fila, "suma 1 acumulación".
		if partes.size() == 1:
			l.append("Al causarlo, suma 1 acumulación.")
		else:
			partes[0] = "1 acumulación (%d %%)" % roundi(float(untura_reparto[0]) * 100.0)
			l.append("Al causarlo, suma %s o %s." % [", ".join(partes.slice(0, partes.size() - 1)),
				String(partes[partes.size() - 1])])
	if untura_extra_estado >= 0:
		l.append("Cuando causa %s, tiene además un %d %% de probabilidad base de causar %s." % [nom_est,
			roundi(untura_extra_prob * 100.0), str(StatusEffects.def(untura_extra_estado).get("nombre", "?"))])
	l.append("Se aplica al arco o a la ballesta con Untar. Dura %d ataques." % untura_usos)
	return "\n".join(l)

# ¿Esta poción cura VIDA? ¿da MANÁ? (para el menu y el uso).
func cura_hp() -> bool: return cura_total > 0.0 or cura_pct > 0.0
func da_mana() -> bool: return mana_total > 0.0 or mana_pct > 0.0

# --- VIDA: cura EFECTIVA total segun la vida maxima del que bebe (plano + % de max_hp) ---
func cura_efectiva(max_hp: float) -> float:
	return cura_total + cura_pct * max_hp
func cura_por_turno(max_hp: float) -> float:
	return cura_efectiva(max_hp) / float(maxi(1, turnos))
func cura_por_segundo(max_hp: float) -> float:
	return cura_efectiva(max_hp) / maxf(0.1, segundos)

# --- MANÁ: mismo modelo con el maná maximo ---
func mana_efectivo(max_mp: float) -> float:
	return mana_total + mana_pct * max_mp
func mana_por_turno(max_mp: float) -> float:
	return mana_efectivo(max_mp) / float(maxi(1, turnos))
func mana_por_segundo(max_mp: float) -> float:
	return mana_efectivo(max_mp) / maxf(0.1, segundos)

# El efecto para menus y HUD (06/11, pase de textos): "Restaura 90 de vida + 12 % de la vida máxima de quien la bebe
# (114 para Dasui)". 'quien' = el nombre para el numero de ejemplo ("" = sin ejemplo). El alcance de la vuelta sale del
# CAMPO, nunca de la descripcion: si cambias piso_max_vuelta en el .tres, el texto se entera solo.
func resumen(max_hp: float, max_mp: float, quien: String = "") -> String:
	if es_vuelta_pueblo():
		return "Devuelve al pueblo desde el piso %d o más arriba." % piso_max_vuelta
	if es_cebo():
		return atraccion_txt().capitalize()   # va en la fila "Atracción": "Corta"
	if es_untura():
		return resumen_untura()
	if es_plato() or es_brebaje_de_estado():
		return resumen_plato()
	# El tocho no dice cuanta excelia da EN NUMERO: la que recibes depende de lo lejos que estes de
	# tu base de nivel (Game.excelia.ganar), asi que un numero aqui mentiria a la mitad del grupo.
	if es_tocho():
		return "Se lee una vez." if not es_tomo_sabio() else "Se lee una vez. Enseña algo de magia."
	# Como la comida de Genshin (06/11, lo eligio el jefe): "Restaura un 22 % de la Vida Máx. y 1200 pts. de Vida al
	# personaje seleccionado" -> "Restaura un 12 % de la vida máxima y 90 de vida a quien la bebe (114 para Dasui)."
	var p: Array = []
	var ejemplo: Array = []
	if cura_hp():
		p.append(_restaura("vida", cura_total, cura_pct))
		ejemplo.append("%d de vida" % roundi(cura_efectiva(max_hp)))
	if da_mana():
		p.append(_restaura("maná", mana_total, mana_pct))
		ejemplo.append("%d de maná" % roundi(mana_efectivo(max_mp)))
	var s: String = "Restaura " + " y ".join(p) + " a quien la bebe"
	# El ejemplo solo si hay un % (si es fijo, el numero ya esta dicho).
	if quien != "" and (cura_pct > 0.0 or mana_pct > 0.0):
		var solo_num: bool = ejemplo.size() == 1
		s += " (%s para %s)" % [ejemplo[0].split(" ")[0] if solo_num else " y ".join(ejemplo), quien]
	return s + "."

# "un 12 % de la vida máxima y 90 de vida" (primero el %, luego lo fijo, como Genshin).
static func _restaura(que: String, plano: float, pct: float) -> String:
	var de_max: String = "un %d %% %s" % [roundi(pct * 100.0), "de la vida máxima" if que == "vida" else "del maná máximo"]
	if pct <= 0.0:
		return "%d de %s" % [roundi(plano), que]
	if plano <= 0.0:
		return de_max
	return "%s y %d de %s" % [de_max, roundi(plano), que]

# Cuanto se reparte una pocion: "3 turnos en combate · 6 s fuera de combate".
func reparto_txt() -> String:
	return "%d turno%s en combate · %d s fuera de combate" % [turnos, "" if turnos == 1 else "s", roundi(segundos)]

# LA ATRACCION DE UN CEBO, sin pixeles (06/11, decision del jefe: comparar en palabras, no "26 px").
func atraccion_txt() -> String:
	if cebo_radio < 40.0:
		return "corta"
	if cebo_radio < 80.0:
		return "media"
	return "larga"


# FICHA de un plato: QUE te da y CUANTO dura, TODO derivado de los efectos y del catalogo de
# estados. Ni una cifra escrita a mano — la `descripcion` del .tres es sabor puro y no repite un
# solo numero, para que retocar el balance no deje el texto mintiendo.
#
# Se enseña ANTES de cocinar (en el menu del Cocinero) y tambien en el inventario: hay que poder
# decidir si merece la pena gastar los ingredientes sin haber hecho el plato una vez.
func resumen_plato() -> String:
	# Como la comida de Genshin (06/11, lo eligio el jefe): una frase con la duracion dentro. "Aumenta la Prob. CRIT de
	# todos los miembros del equipo en un 9 % durante 300 s" -> "💨 Reflejos: aumenta la Agilidad de quien se lo come
	# en un 12 %, su Probabilidad de crítico en un 6 % y su Esquiva en un 6 % durante 20 minutos."
	var turnos: int = StatusEffects.PLATO_TURNOS
	for ap in efectos:
		if ap != null and int(ap.turns) > 0:
			turnos = int(ap.turns)
			break
	# UN PLATO se mide en MINUTOS (dura 20 y lo llevas puesto por el mapa); un brebaje de combate,
	# en TURNOS. Con la cuenta del plato, un antidoto de 3 turnos anunciaba "dura 0 minutos".
	var durante: String = ("durante %d minutos" % int(round(float(turnos) / 60.0))) if es_comida \
		else ("durante %d turno%s" % [turnos, "" if turnos == 1 else "s"])
	var quien: String = "quien se lo come" if es_comida else "quien lo bebe"
	var lineas: PackedStringArray = []
	for ap in efectos:
		if ap == null:
			continue
		var d: Dictionary = StatusEffects.def(int(ap.estado))
		if d.is_empty():
			continue
		var que: String = StatusEffects._TTextosEstado.efecto_frase(int(ap.estado), quien, escala_efecto)
		if que != "":
			lineas.append("%s %s: %s %s." % [str(d.get("icono", "")), str(d.get("nombre", "?")), que, durante])
			continue
		# Sin numeros (el Resguardo solo limpia y hace inmune): la frase sale de 'limpia' e 'inmune' del catalogo.
		# "Elimina el Veneno de quien lo bebe y, durante 3 turnos, es inmune al Veneno."
		var limpia: Array = []
		for id in (d.get("limpia", []) as Array):
			limpia.append(_con_articulo(str(StatusEffects.def(int(id)).get("nombre", "?")), false))
		var inmune: Array = []
		for id in (d.get("inmune", []) as Array):
			inmune.append(_con_articulo(str(StatusEffects.def(int(id)).get("nombre", "?")), true))
		if not limpia.is_empty() or not inmune.is_empty():
			var s: String
			if not limpia.is_empty() and not inmune.is_empty():
				s = "Elimina %s de %s y, %s, es inmune %s" % [_y(limpia), quien, durante, _y(inmune)]
			elif not limpia.is_empty():
				s = "Elimina %s de %s" % [_y(limpia), quien]
			else:
				s = "%s es inmune %s %s" % [quien.capitalize(), _y(inmune), durante]
			lineas.append("%s %s: %s." % [str(d.get("icono", "")), str(d.get("nombre", "?")), s])
		else:
			lineas.append("%s %s: %s" % [str(d.get("icono", "")), str(d.get("nombre", "?")), str(d.get("descripcion", ""))])
	return "\n".join(lineas)


# "el Veneno" / "la Quemadura"; con 'a' delante, "al Veneno" / "a la Quemadura". Los nombres de estado que acaban en
# -a son femeninos (Quemadura, Ceguera, Marca); el resto, masculinos (Veneno, Sangrado, Mojado).
static func _con_articulo(nombre: String, con_a: bool) -> String:
	var fem: bool = nombre.ends_with("a")
	if con_a:
		return ("a la " if fem else "al ") + nombre
	return ("la " if fem else "el ") + nombre


# "a", "a y b", "a, b y c".
static func _y(lista: Array) -> String:
	if lista.size() <= 1:
		return "" if lista.is_empty() else String(lista[0])
	return ", ".join(lista.slice(0, lista.size() - 1)) + " y " + String(lista[lista.size() - 1])
