# ============================================================
#  suelo_roto.gd
#  EL SUELO QUE SE ROMPE bajo los golpes de area del martillo en el mapa (combate tactico). Lo pidio
#  el usuario el 23/09/2026, con un dibujo y una viñeta de manga de referencia:
#    GRIETAS      el Temblor: clavas el martillo a tus pies y salen grietas en circulo.
#    FRAGMENTOS   el Golpe sismico (en circulo, donde golpeas) y la Onda expansiva (en cono, hacia
#                 delante): mas que grietas, el suelo se parte en losas, como la viñeta.
#  Las dos cosas SALEN desde el centro hacia fuera (T_SALIR), se quedan un momento y se desvanecen
#  (T_APAGAR). EL DAÑO VA CON EL FRENTE: a cada uno le llega cuando la rotura le alcanza, y ese
#  instante lo dice retraso(), que es la misma cuenta con la que se dibuja el frente. Si se toca una,
#  se toca la otra sola.
#
#  Es suelo: coordenadas de MUNDO, sin achatar (como las huellas) y con z absoluto BAJO, por debajo de
#  los cuerpos. Todo sale de una SEMILLA, asi que en todas las maquinas la rotura es la misma.
# ============================================================
extends Node2D
class_name SueloRoto

#    ESTALLIDO    el Martillo de guerra (23/09): un golpe tan bestia que revienta el suelo como un GEISER
#                 DE POLVO, con piedras que saltan, y deja un crater con grietas que se escapan hacia fuera.
#    ESTELA       el Rompecorazas: no rompe el suelo, es la estela dentada del arma al balancearla. Vive
#                 en EstelaGolpe; va por aqui para compartir el camino (ficha, red, instante del golpe).
#    CORTE        el Tajo del verdugo (24/09): una cuchilla de aire que corre por la linea. Vive en CorteAire.
#    GIRO, SIEGA, GRITO   el Molinete, el Segar y el Grito de guerra (24/09): estelas y onda de aire.
#                 Viven en BarridoAire (su Modo = tipo - GIRO).
#    TAJO         el basico del mandoble (24/09): tambien en BarridoAire.
#    HACHAZO, CARNICERIA, DESGARRO, HENDEDURA, MIRADA   el HACHA GRANDE (24/09). Viven en HachaAire (su
#                 Modo = tipo - HACHAZO). Van al final: los numeros viajan por red y no se reciclan.
#    HUMO         la bomba de humo de Desaparecer (daga, 24/09). Vive en DagaAire.
enum Tipo { GRIETAS, FRAGMENTOS, ESTALLIDO, ESTELA, CORTE, GIRO, SIEGA, GRITO, TAJO,
	HACHAZO, CARNICERIA, DESGARRO, HENDEDURA, MIRADA, HUMO, DANZA,
	ESPADA_QUIEBRA, ESPADA_CRUZ, ESPADA_TENDON, ESPADA_DESARMA, ESPADA_PESADO, ESCUDO_ONDA,
	ESCUDO_VOTO, ESCUDO_VOZ, ESCUDO_PROVOCA, ESCUDO_AMPARO,
	MAZA_DEMOLEDOR, MAZA_DEMOLEDOR_DOS, MAZA_ROMPE, MAZA_ROMPE_DOS, MAZA_APLASTA, MAZA_ALIENTO, MAZA_ALIENTO_DOS,
	MAZA_MURO, BASTON_BARRE, BASTON_SELLO, BASTON_VIENTO,
	MAGIA_ALIENTO, MAGIA_LLUVIA, MAGIA_ORBE, MAGIA_BOLA, MAGIA_ORBE_FALLA, MAGIA_BOLA_FALLA,
	MAGIA_ANDANADA, MAGIA_OLA, MAGIA_RAYO, MAGIA_HELICE, MAGIA_HELICE_FALLA,
	MAGIA_LAVA, MAGIA_JABALINA, MAGIA_JABALINA_FALLA, MAGIA_MIASMA, MAGIA_ONDA_FUERZA,
	MAGIA_SOL, MAGIA_VORAGINE, MAGIA_SHOCK, MAGIA_TORMENTA, MAGIA_LUZ, MAGIA_PRISMA, MAGIA_ECLIPSE,
	SLIME_SPLAT, SLIME_APLASTA, SLIME_MAREA, SLIME_COMBUSTION, SLIME_SALPICA, SLIME_ROCIADA, SLIME_LLAMARADA,
	SLIME_PRESION, SLIME_PLACAJE, SLIME_EMBATE,
	BESTIA_POLVO, BESTIA_CHILLIDO, BESTIA_ESTELA, BESTIA_SURCO, BESTIA_PISOTON, BESTIA_SAVIA, BESTIA_RAICES,
	BESTIA_RAMAZO,
	INSECTO_TELARANA, INSECTO_RODADA, INSECTO_OLEADA,
	SIMA_ULTRA, SIMA_ANILLO,
	FIERA_ARROLLA, FIERA_CONO, FIERA_ALARIDO,
	CONSTRUCTO_PETREA, CONSTRUCTO_SISMO,
	MINO_BARRIDO, MINO_PISOTON, MINO_BRAMIDO,
	SLIME_PUAS,
	ABISAL_LLUVIA, ABISAL_RAYO, ABISAL_MIRADA, ABISAL_PARPADEO, ABISAL_ECLIPSE, ABISAL_AGUJERO,
	PROFUNDO_MAREA, PROFUNDO_CHORRO, PROFUNDO_CORAL, PROFUNDO_ESTALLIDO, PROFUNDO_ALIENTO, PROFUNDO_CARAMBANOS,
	REY_ESQUIRLAS,
	RATA_ESTELA_SOMBRA, RATA_ANILLO_ESQUIRLAS, RATA_SURCO_CRISTAL, RATA_DESTELLO, RATA_TRAICION,
	TRENT_RESINA, TRENT_SAVIA, TRENT_GEISER, AMBAR_BOLA, MICONIDO_FOCO,
	POLILLA_ORO, POLILLA_CENIZA, POLILLA_ROJO, POLILLA_LLUVIA,
	ABERRACION_DESCARGA, ABERRACION_ARO,
	CHILLON_SOMBRA, CHILLON_CONO,
	MAGIA_LLUVIA_VIENTO,
	INMORTAL_CENTRO, INMORTAL_ANILLO, INMORTAL_TOROS, INMORTAL_CAIDA, INMORTAL_BASTON,
	INMORTAL_ESTAMPIDA }   # (14/12, 124-128) el Rey inmortal (rey_inmortal_aire.gd)
	#   # (06/12) el Rocio con la Barrida helada: lluvia y luego viento (viento_hielo.gd). OJO: va detras de
	# todos y los >= de abajo no lo saben: cada repartidor lo mira el PRIMERO.
# CHILLON_* (18/11, 121-122 en las fichas): EL CHILLON Y SUS MUTANTES EN PIXEL (tools/sprites_sdf/chillon_efectos_horno.py): la
# SOMBRA del Chillido de oscuridad (la C3 Marea: hoja de 70 o de 45 segun el radio, centrada en el) y las ONDAS EN CONO del
# Chillido normal (5 direcciones, desde el vertice). Mirados ANTES que los de la polilla (van detras en el enum).
# ABERRACION_* (13/11, 119-120 en las fichas): LA ABERRACION Y SUS MUTANTES EN PIXEL (tools/sprites_sdf/aberracion_efectos_horno.py):
# el anillo de chispas de la Descarga (Masa galvanica) y el estallido del aro de El ojo se abre (Ojo de la tormenta). Tambien
# el ALARIDO (FIERA_ALARIDO) pasa a pixel, y el CONO de la Mirada (FIERA_CONO) lo pinta su gesto, desde el ojo
# (TacticoPixel.al_gesto): aqui no dibuja nada. Mirados ANTES que los de la polilla (van detras en el enum).
# POLILLA_* (12/11, 115-118 en las fichas): LA POLILLA Y SUS MUTANTES EN PIXEL (tools/sprites_sdf/polilla_efectos_horno.py).
# El anillo de las nubes en el color de quien lo suelta (el lila de la normal sigue siendo SIMA_ANILLO, 82: el Polvo
# dorado, la Nube de ceniza, el Ojo que se abre) y la Lluvia de escamas. Mirados antes que todos los de detras.
# TRENT_* (03/11, los mutantes del trent): viven en TrentAire (el goteron de la Resina y de la Savia negra, el Geiser).
# MICONIDO_FOCO (10/11, 114 en las fichas): el Destello del miconido, su cono de luz EN EL SUELO (FocoAire). Mirado
# antes que todos los de detras.
# AMBAR_BOLA, la Bola de caca del pelotero del ambar (AmbarAire). Al final de todo (110..113 en las fichas) y mirados
# ANTES que los RATA_*.
# RATA_* (30/10, los mutantes de la rata): viven en RataAire (su Modo = tipo - RATA_ESTELA_SOMBRA). Al final de todo
# (105..109 en las fichas) y mirados ANTES que los REY_*.
# REY_* (07/10, los mutantes del Rey Slime): viven en ReyAire (su Modo = tipo - REY_ESQUIRLAS). Al final de todo (104 en
# las fichas) y mirados ANTES que los PROFUNDO_*.
# PROFUNDO_* (07/10, los mutantes del slime profundo: el arrecife y la escarcha): viven en ProfundoAire (su Modo = tipo -
# PROFUNDO_MAREA). Al final de todo (los numeros van en las fichas: 98..103) y mirados ANTES que los ABISAL_*.
# ABISAL_* (06/10, los mutantes del slime abisal): viven en AbisalAire (su Modo = tipo - ABISAL_LLUVIA), tambien el
# Eclipse y el Agujero negro (SUYOS: no las magias nuestras). Al final de todo y mirados ANTES que los demas.
# SLIME_PUAS (06/10, Expandir puas del slime punzante y del brotado punzante): vive en SlimeAire (Modo.PUAS). Al FINAL
# a proposito: estos numeros van guardados en las fichas y meterlo entre los SLIME_* corria todos los de detras.
# MINO_* (el Minotauro, 02/10): el BARRIDO es el Hachazo brutal de HachaAire (barre como su sprite: de su izquierda a su
# derecha); el PISOTON y el BRAMIDO viven en MinotauroAire. Detras de todo: se miran los primeros.
# CONSTRUCTO_* (los constructos, 30/09): viven en ConstructoAire. Detras de todo: se miran los primeros.
# FIERA_* (las bestias de las simas, 30/09): viven en FieraAire (su FieraAire.Suelo = tipo - FIERA_ARROLLA). Detras de todo;
# la Carga acorazada lleva en el NUCLEO el radio de su pisoton (AbilityData.pisoton_final).
# SIMA_* (las simas en el mapa, 30/09): viven en SimaAire (su SimaAire.Suelo = tipo - SIMA_ULTRA). Detras de todo.
# INSECTO_* (los insectoides en el mapa, 29/09): viven en InsectoAire (su InsectoAire.Suelo = tipo - INSECTO_TELARANA).
# De enemigo, y DETRAS de las BESTIA_*: se miran antes.
# BESTIA_* (rata, rey rata, jabali y trent en el mapa, 28/09): viven en BestiaAire (su Modo = tipo - BESTIA_POLVO).
# De enemigo como los SLIME_*, y DETRAS de ellos: se miran antes.
# SLIME_* (los slimes en el mapa, 28/09): viven en SlimeAire (su Modo = tipo - SLIME_SPLAT). Son de ENEMIGO: el golpe
# les llega a los TUYOS con el frente (ver es_de_enemigo). Van DETRAS de todo: se miran los primeros.
# MAGIA_SOL.. (las de 3 frases, 26/09): viven en MagiaMayor (su Modo = tipo - MAGIA_SOL). Van DETRAS de las MAGIA_*: se
# miran antes.
# MAGIA_* (las magias, 26/09): viven en MagiaAire (su Modo = tipo - MAGIA_ALIENTO). Van DETRAS de los BASTON_*: se
# miran antes. Los _FALLA son el mismo proyectil cuando no hay nadie donde cae (se apaga en vez de reventar).
# BASTON_* (baston, 26/09): viven en BastonAire (su Modo = tipo - BASTON_BARRE). Van DETRAS de los MAZA_*: se miran antes.
# MAZA_* (maza pequeña, 25/09): viven en MazaAire (su Modo = tipo - MAZA_DEMOLEDOR). Van DETRAS de los ESCUDO_*, asi
# que se miran ANTES que el 't >= ESCUDO_VOTO'. Los '_DOS' son los de dos mazas: la ficha dice el de una y
# con_manos() cambia al de dos.
# ESCUDO_VOTO..ESCUDO_AMPARO (25/09): las de apoyo de la espada larga y el escudo (Voto de guardia, Voz de mando,
# Provocacion, Cobertura). No pegan: solo se ven. Viven en ApoyoAire (su Modo = tipo - ESCUDO_VOTO).
# ESCUDO_ONDA (25/09): el Golpe de escudo, la onda de choque que sale hacia delante. Vive en EscudoAire. Va
# detras de las ESPADA_* pero NO es una de ellas: se mira antes que el 't >= ESPADA_QUIEBRA'.
# ESPADA_* (espada corta, 25/09): los barridos del Tajo quebrantador, el Doble tajo y el Corte de tendones.
# Y de la ESPADA LARGA (25/09): el Tajo desarmante y el Tajo pesado.
# Viven en EspadaAire (su Modo = QUIEBRA + tipo - ESPADA_QUIEBRA).
# DANZA (estoque, Danza de acero): no rompe ni pinta nada, solo lleva el COMPAS. Un frente que corre por la
# linea a EstoqueAire.V_DANZA, el mismo paso al que avanza el cuerpo (CombatTactico, al oir
# CombatFX.suelo_lanzado): cada estocada cae cuando le pasas al lado. Lo que se ve es el rastro del cuerpo.

const T_SALIR := 1.0      # lo que tarda el frente en llegar al borde
const T_SALIR_ESTALLIDO := 0.4   # el estallido es un golpe seco: sus grietas corren mucho mas
const T_QUIETO := 0.15    # lo que se queda entera antes de empezar a irse
const T_APAGAR := 1.0     # y lo que tarda en desvanecerse
const Z_SUELO := 2        # como AreaCuracion: sobre el suelo, bajo los cuerpos

# LA PERSPECTIVA (cerrado con el usuario, 23/09): el SUELO se pinta tal cual -- los circulos son
# circulos, igual que las huellas --, pero lo que se LEVANTA de el (las losas, las piedras que saltan)
# es altura, y la altura con la camara a 45 grados se ve a sin(45) = 0,707 (PlazaSprites.K).
const K_ALTO := 0.7071
const OSCURO := Color(0.03, 0.03, 0.05)
const LABIO := Color(0.78, 0.76, 0.72)

var tipo: int = Tipo.GRIETAS
var forma: CombatFormas.Forma = null
var nucleo: float = 0.0
var _t: float = 0.0
var _vel: float = 1.0   # (14/12) el reloj de la pelea al lanzarlo (ritmo_pelea.gd): a x2, el doble
var _origen: Vector2 = Vector2.ZERO
var _radio: float = 1.0
var _a0: float = 0.0
var _a1: float = TAU
var _cono: bool = false
var _linea: bool = false
var _rng := RandomNumberGenerator.new()
var _ts: float = T_SALIR   # lo que tarda ESTE en abrirse (t_salir_de su tipo)

# Lo generado una vez. Grietas: [{pts, w}]. Fragmentos: radios, rayos y losas.
var _grietas: Array = []
var _crater: PackedVector2Array = PackedVector2Array()
var _rayos: Array = []        # por rayo: PackedVector2Array (su linea quebrada, del centro al borde)
var _anillos: Array = []      # por anillo: {r, pts: PackedVector2Array por los rayos}
var _losas: Array = []        # {poly, d, alza, piedras: [{v, t0}]}


# LAS EMBESTIDAS (10/10, el jefe tras el playtest del 09/10: "se desplaza en linea recta por dentro de su linea y si
# hay alguien dentro le hace daño"): el bicho recorre su linea ENTERA a V_EMBESTIDA ("yo haria 200 px/s"), y a cada uno
# le llega el golpe cuando su frente le pasa por encima. Sus efectos de suelo (el surco, la rodada, la arrollada, el
# placaje...) tenian cada uno su tiempo fijo (0,2-0,5 s para cualquier largo): ahora todos van al de su linea, en
# el daño (retraso) y en el dibujo (el _ritmo del efecto). Es una regla, no viaja: el espejo saca lo mismo de la forma.
# EMBESTIDA_MUDA = la que no pinta nada en el suelo (el Ensarte de la segadora) pero pega a su paso igual. Numero
# fuera del enum a proposito: los tipos van guardados en las fichas y los REY_* van detras de REY_ESQUIRLAS.
const V_EMBESTIDA := 200.0
const T_EMBESTIDA_MIN := 0.15
const EMBESTIDA_MUDA := 990
const EMBESTIDAS := [Tipo.SLIME_PRESION, Tipo.SLIME_PLACAJE, Tipo.BESTIA_ESTELA, Tipo.BESTIA_SURCO,
	Tipo.INSECTO_RODADA, Tipo.FIERA_ARROLLA, Tipo.RATA_SURCO_CRISTAL]

static func es_embestida(t: int, f: CombatFormas.Forma) -> bool:
	return f != null and f.tipo == CombatFormas.Tipo.LINEA and (t == EMBESTIDA_MUDA or EMBESTIDAS.has(t))

# Lo que tarda el bicho en recorrer la linea 'f' entera, en tiempo de la pelea.
static func t_embestida(f: CombatFormas.Forma) -> float:
	return maxf(f.largo / V_EMBESTIDA, T_EMBESTIDA_MIN) if f != null else T_EMBESTIDA_MIN


# Lo pone en el suelo. 'padre' = algo en coordenadas de mundo (la arena).
# 'espera' = segundos hasta que el martillo toca el suelo (hasta entonces no se pinta nada).
const _TVientoHielo := preload("res://scripts/fx/magia_aire/viento_hielo.gd")   # (06/12) la Barrida helada


static func lanzar(padre: Node, f: CombatFormas.Forma, t: int, semilla: int,
		n_nucleo: float = 0.0, espera: float = 0.0) -> Node2D:
	if padre == null or f == null or t == EMBESTIDA_MUDA:
		return null
	var n: Node2D = _lanzar_tipo(padre, f, t, semilla, n_nucleo, espera)
	# LA EMBESTIDA: su efecto se estira (o encoge) a lo que tarda el bicho en cruzar SU linea (ver V_EMBESTIDA). Todos
	# llevan _ritmo (el de la pelea) y _t arranca en -espera * _ritmo: se escalan los dos, la espera no cambia.
	if n != null and es_embestida(t, f) and n.get("_ritmo") is float and n.get("_t") is float:
		var k: float = t_salir_de(t) / t_embestida(f)
		n.set("_ritmo", float(n.get("_ritmo")) * k)
		if float(n.get("_t")) < 0.0:
			n.set("_t", float(n.get("_t")) * k)
	return n


# Los TRENT_* en TrentAire: el goteron de la Resina (RESINA), el de la Savia negra (HUMO: la savia) y el GEISER.
const _FOCO := preload("res://scripts/fx/foco_aire.gd")

const _MODO_TRENT := {Tipo.TRENT_RESINA: TrentAire.Modo.RESINA, Tipo.TRENT_SAVIA: TrentAire.Modo.HUMO,
	Tipo.TRENT_GEISER: TrentAire.Modo.GEISER}

# LOS DE LA POLILLA EN PIXEL (12/11): la hoja del anillo de su color (o la lluvia), centrada en el circulo.
const T_LLUVIA_POLILLA := 0.35   # las primeras escamas tocan el suelo
const _HOJA_POLILLA := {Tipo.SIMA_ANILLO: "anillo60_polvo", Tipo.POLILLA_ORO: "anillo60_oro",
	Tipo.POLILLA_CENIZA: "anillo60_ceniza", Tipo.POLILLA_ROJO: "anillo70_rojo", Tipo.POLILLA_LLUVIA: "lluvia"}

# (07/12, el jefe) LOS QUE SE DIBUJAN A MANO (minotauro, constructo, fiera, simas, foco del miconido), en PIXEL GRUESO como
# las magias: no pasaban por la capa de pixel y parecian dibujos.
static func _grueso(n: Node2D) -> Node2D:
	if n != null:
		CapaPixel.meter(n, true)
	return n


static func _polilla(padre: Node, f: CombatFormas.Forma, t: int, espera: float) -> Node2D:
	return EfectoPixel.lanzar(padre, "polilla", String(_HOJA_POLILLA.get(t, "anillo60_polvo")), f.centro, 0, null,
		maxf(espera, 0.0), -1.0, maxf(BarridoAire.ritmo, 0.05))


# LOS DE LA ABERRACION EN PIXEL (13/11): el Alarido sale de sus fauces (la hoja tiene 5 direcciones: hacia donde mira, la
# de la forma), la Descarga y el estallido del aro, centrados en ella; el cono de la Mirada no se pinta aqui (su gesto).
static func _aberracion(padre: Node, f: CombatFormas.Forma, t: int, espera: float) -> Node2D:
	var ritmo: float = maxf(BarridoAire.ritmo, 0.05)
	match t:
		Tipo.FIERA_ALARIDO:
			var d: int = SpriteLienzo.dir8(f.dir) if f.dir.length_squared() > 0.01 else 0
			return EfectoPixel.lanzar(padre, "aberracion", "alarido", f.centro, d, null, maxf(espera, 0.0), -1.0, ritmo)
		Tipo.ABERRACION_DESCARGA:
			return EfectoPixel.lanzar(padre, "aberracion", "descarga", f.centro, 0, null, maxf(espera, 0.0), -1.0, ritmo)
		Tipo.ABERRACION_ARO:
			return EfectoPixel.lanzar(padre, "aberracion", "aro_estalla", f.centro, 0, null, maxf(espera, 0.0), -1.0, ritmo)
	return null


# LOS DEL CHILLON EN PIXEL (18/11): la sombra del Chillido de oscuridad (la de 45 para un circulo pequeño: la cria) y las
# ondas del Chillido normal, desde su vertice hacia donde mira la forma.
const T_SOMBRA_LLEGA := 4.0 / 12.0    # lo que tarda la sombra en llegar a su borde (4 marcos de su hoja, a 12 fps)
const CONO_FPS := 14.0                # las ondas del cono: un frente nace a 8 celdas y avanza 6 por marco

static func _chillon(padre: Node, f: CombatFormas.Forma, t: int, espera: float) -> Node2D:
	var ritmo: float = maxf(BarridoAire.ritmo, 0.05)
	if t == Tipo.CHILLON_CONO:
		var d: int = SpriteLienzo.dir8(f.dir) if f.dir.length_squared() > 0.01 else 0
		return EfectoPixel.lanzar(padre, "chillon", "cono", origen_de(f), d, null, maxf(espera, 0.0), -1.0, ritmo)
	return EfectoPixel.lanzar(padre, "chillon", "sombra45" if f.radio < 57.0 else "sombra70", f.centro, 0, null,
		maxf(espera, 0.0), -1.0, ritmo)


static func _retraso_chillon(f: CombatFormas.Forma, p: Vector2, t: int) -> float:
	if t == Tipo.CHILLON_CONO:
		var celdas: float = p.distance_to(origen_de(f)) / SpriteLienzo.UNIDADES_POR_CELDA
		return (maxf(celdas - 8.0, 0.0) / 6.0 + 1.0) / CONO_FPS
	return clampf(p.distance_to(f.centro) / maxf(f.radio, 1.0), 0.0, 1.0) * T_SOMBRA_LLEGA


const _REY := preload("res://scripts/fx/rey_inmortal_aire.gd")   # (14/12) INMORTAL_*: van los ultimos, se miran los PRIMEROS
static func _lanzar_tipo(padre: Node, f: CombatFormas.Forma, t: int, semilla: int,
		n_nucleo: float, espera: float) -> Node2D:
	if t >= Tipo.INMORTAL_CENTRO:
		return _REY.lanzar(padre, f, t - Tipo.INMORTAL_CENTRO, semilla, espera)
	if t == Tipo.MAGIA_LLUVIA_VIENTO:
		return _TVientoHielo.lanzar(padre, f, semilla, espera)
	if t == Tipo.CHILLON_SOMBRA or t == Tipo.CHILLON_CONO:
		return _chillon(padre, f, t, espera)
	if t in [Tipo.ABERRACION_DESCARGA, Tipo.ABERRACION_ARO, Tipo.FIERA_ALARIDO, Tipo.FIERA_CONO]:
		return _aberracion(padre, f, t, espera)
	if t == Tipo.SIMA_ANILLO or t >= Tipo.POLILLA_ORO:
		return _polilla(padre, f, t, espera)
	if t == Tipo.ESTELA:
		return EstelaGolpe.lanzar(padre, f, semilla, espera)
	if t == Tipo.CORTE:
		return CorteAire.lanzar(padre, f, semilla, espera)
	if t == Tipo.HUMO:
		return DagaAire.humo(padre, f, semilla, espera)
	if t == Tipo.DANZA:
		return null
	if t == Tipo.SLIME_PUAS:
		return SlimeAire.area(padre, f, SlimeAire.Modo.PUAS, semilla, espera)
	if t == Tipo.MICONIDO_FOCO:
		return _grueso(_FOCO.lanzar(padre, f, espera))
	if t == Tipo.AMBAR_BOLA:
		return AmbarAire.bola(padre, f, semilla, espera)
	if t >= Tipo.TRENT_RESINA:
		return TrentAire.area(padre, f, _MODO_TRENT[t], semilla, espera)
	if t >= Tipo.RATA_ESTELA_SOMBRA:
		return RataAire.area(padre, f, t - Tipo.RATA_ESTELA_SOMBRA, semilla, espera)
	if t >= Tipo.REY_ESQUIRLAS:
		return ReyAire.area(padre, f, t - Tipo.REY_ESQUIRLAS, semilla, espera)
	if t >= Tipo.PROFUNDO_MAREA:
		return ProfundoAire.area(padre, f, t - Tipo.PROFUNDO_MAREA, semilla, espera)
	if t >= Tipo.ABISAL_LLUVIA:
		return AbisalAire.area(padre, f, t - Tipo.ABISAL_LLUVIA, semilla, espera, roundi(n_nucleo))
	if t == Tipo.MINO_BARRIDO:
		return HachaAire.lanzar(padre, f, HachaAire.Modo.HACHAZO, semilla, espera)
	if t == Tipo.MINO_PISOTON or t == Tipo.MINO_BRAMIDO:
		return _grueso(MinotauroAire.area(padre, f, t == Tipo.MINO_BRAMIDO, semilla, espera))
	if t == Tipo.CONSTRUCTO_PETREA:
		return _grueso(ConstructoAire.area(padre, f, semilla, espera))
	if t == Tipo.CONSTRUCTO_SISMO:
		return _grueso(ConstructoAire.area_sismo(padre, f, semilla, espera))
	if t >= Tipo.FIERA_ARROLLA:
		return _grueso(FieraAire.area(padre, f, t - Tipo.FIERA_ARROLLA, semilla, espera, n_nucleo))
	if t >= Tipo.SIMA_ULTRA:
		return _grueso(SimaAire.area(padre, f, t - Tipo.SIMA_ULTRA, semilla, espera))
	if t >= Tipo.INSECTO_TELARANA:
		return InsectoAire.area(padre, f, t - Tipo.INSECTO_TELARANA, semilla, espera)
	if t >= Tipo.BESTIA_POLVO:
		return BestiaAire.area(padre, f, t - Tipo.BESTIA_POLVO, semilla, espera)
	if t >= Tipo.SLIME_SPLAT:
		return SlimeAire.area(padre, f, t - Tipo.SLIME_SPLAT, semilla, espera)
	if t == Tipo.MAGIA_PRISMA:   # (13/12) era el Manto prismatico; ahora Heraldo del Vacío: el suelo se rompe bajo quien lo lanza
		return load("res://scripts/fx/vacio/llamada.gd").abrir(padre, f.centro, semilla, espera, BarridoAire.ritmo)
	if t == Tipo.MAGIA_ECLIPSE:   # (13/12) Fauces del Vacío
		return load("res://scripts/fx/magia_mayor/eclipse_abismo.gd").desde_suelo(padre, f, semilla, espera)
	if t >= Tipo.MAGIA_SOL:
		return MagiaMayor.area(padre, f, t - Tipo.MAGIA_SOL, semilla, espera)
	if t >= Tipo.MAGIA_ALIENTO:
		return MagiaAire.area(padre, f, t - Tipo.MAGIA_ALIENTO, semilla, espera)
	if t >= Tipo.BASTON_BARRE:
		return BastonAire.area(padre, f, t - Tipo.BASTON_BARRE, semilla, espera)
	if t >= Tipo.MAZA_DEMOLEDOR:
		return MazaAire.area(padre, f, t - Tipo.MAZA_DEMOLEDOR, semilla, n_nucleo, espera)
	if t >= Tipo.ESCUDO_VOTO:
		return ApoyoAire.area(padre, f, t - Tipo.ESCUDO_VOTO, semilla, espera)
	if t == Tipo.ESCUDO_ONDA:
		return EscudoAire.onda(padre, f, semilla, espera)
	if t >= Tipo.ESPADA_QUIEBRA:
		return EspadaAire.barrido(padre, f, EspadaAire.Modo.QUIEBRA + t - Tipo.ESPADA_QUIEBRA, semilla, espera)
	if t >= Tipo.HACHAZO:
		return HachaAire.lanzar(padre, f, t - Tipo.HACHAZO, semilla, espera)
	if t >= Tipo.GIRO:
		return BarridoAire.lanzar(padre, f, t - Tipo.GIRO, semilla, espera)
	var s := SueloRoto.new()
	s.tipo = t
	s.forma = f
	s.nucleo = n_nucleo
	s._rng.seed = semilla
	s._vel = preload("res://scripts/fx/ritmo_pelea.gd").vel   # (14/12) con el reloj de la pelea (x2)
	s._t = -maxf(espera, 0.0) * s._vel
	s.z_as_relative = false
	s.z_index = Z_SUELO
	s.process_mode = Node.PROCESS_MODE_ALWAYS   # la pelea tactica pausa el arbol
	padre.add_child(s)
	# Las grietas del martillo (GRIETAS..TAJO) en pixel art (memoria efectos-pixel-personajes). Son el mismo dibujo que
	# usan la gargola, el golem y el minotauro: esos tambien salen en pixel (la red no dice quien golpea).
	if t <= Tipo.TAJO:
		CapaPixel.meter(s)
	return s


# CUANDO LE LLEGA a 'p' (en mundo) la rotura de 'f', en segundos desde que golpeas. Es la inversa del
# frente que se dibuja (ver _frente): el mismo numero manda el dibujo y el daño.
static func retraso(f: CombatFormas.Forma, p: Vector2, t: int = Tipo.GRIETAS) -> float:
	if f == null or f.radio <= 0.0 or t == Tipo.ESTELA:
		return 0.0   # la estela no se propaga: pega en el instante del golpe
	if t >= Tipo.INMORTAL_CENTRO:
		return _REY.retraso(f, p, t - Tipo.INMORTAL_CENTRO)
	if t == Tipo.MAGIA_LLUVIA_VIENTO:
		return MagiaAire.retraso(MagiaAire.Modo.LLUVIA, f, p)   # los de AGUA; los de hielo, retraso_caja con su elemento
	if t == Tipo.ABERRACION_DESCARGA or t == Tipo.ABERRACION_ARO:
		return FieraAire.retraso(Tipo.FIERA_ALARIDO - Tipo.FIERA_ARROLLA, f, p)   # sale de ella, como el Alarido
	if t == Tipo.CHILLON_SOMBRA or t == Tipo.CHILLON_CONO:
		return _retraso_chillon(f, p, t)
	if t == Tipo.POLILLA_LLUVIA:
		return T_LLUVIA_POLILLA
	if t == Tipo.SIMA_ANILLO or t >= Tipo.POLILLA_ORO:
		return SimaAire.retraso(SimaAire.Suelo.ANILLO, f, p)
	# LA EMBESTIDA: cuando el frente del bicho (que sale del origen de la linea) llega a 'p' (ver V_EMBESTIDA).
	if es_embestida(t, f):
		return clampf((p - f.origen).dot(f.dir.normalized()) / maxf(f.largo, 1.0), 0.0, 1.0) * t_embestida(f)
	if t == Tipo.CORTE:
		return CorteAire.retraso_px(p.distance_to(origen_de(f)), f.radio)
	if t == Tipo.HUMO:
		return DagaAire.T_HUMO_ABRE   # las puñaladas, con la nube ya hecha
	if t == Tipo.DANZA:
		return p.distance_to(origen_de(f)) / EstoqueAire.V_DANZA
	if t == Tipo.SLIME_PUAS:
		return SlimeAire.retraso(SlimeAire.Modo.PUAS, f, p)
	if t == Tipo.MICONIDO_FOCO:
		return _FOCO.retraso(f, p)
	if t == Tipo.AMBAR_BOLA:
		return AmbarAire.retraso_bola(f, p)
	if t >= Tipo.TRENT_RESINA:
		return TrentAire.retraso(_MODO_TRENT[t])
	if t >= Tipo.RATA_ESTELA_SOMBRA:
		return RataAire.retraso(t - Tipo.RATA_ESTELA_SOMBRA, f, p)
	if t >= Tipo.REY_ESQUIRLAS:
		return ReyAire.retraso(t - Tipo.REY_ESQUIRLAS, f, p)
	if t >= Tipo.PROFUNDO_MAREA:
		return ProfundoAire.retraso(t - Tipo.PROFUNDO_MAREA, f, p)
	if t >= Tipo.ABISAL_LLUVIA:
		return AbisalAire.retraso(t - Tipo.ABISAL_LLUVIA, f, p)
	if t == Tipo.MINO_BARRIDO:
		return HachaAire.retraso(HachaAire.Modo.HACHAZO, f, p)
	if t == Tipo.MINO_PISOTON or t == Tipo.MINO_BRAMIDO:
		return MinotauroAire.retraso(f, p, t == Tipo.MINO_BRAMIDO)
	if t == Tipo.CONSTRUCTO_PETREA:
		return ConstructoAire.retraso(f, p)
	if t == Tipo.CONSTRUCTO_SISMO:
		return ConstructoAire.retraso_sismo(f, p)
	if t >= Tipo.FIERA_ARROLLA:
		return FieraAire.retraso(t - Tipo.FIERA_ARROLLA, f, p)
	if t >= Tipo.SIMA_ULTRA:
		return SimaAire.retraso(t - Tipo.SIMA_ULTRA, f, p)
	if t >= Tipo.INSECTO_TELARANA:
		return InsectoAire.retraso(t - Tipo.INSECTO_TELARANA, f, p)
	if t >= Tipo.BESTIA_POLVO:
		return BestiaAire.retraso(t - Tipo.BESTIA_POLVO, f, p)
	if t >= Tipo.SLIME_SPLAT:
		return SlimeAire.retraso(t - Tipo.SLIME_SPLAT, f, p)
	if t >= Tipo.MAGIA_SOL:
		return MagiaMayor.retraso(t - Tipo.MAGIA_SOL, f, p)
	if t >= Tipo.MAGIA_ALIENTO:
		return MagiaAire.retraso(t - Tipo.MAGIA_ALIENTO, f, p)
	if t >= Tipo.BASTON_BARRE:
		return BastonAire.retraso(t - Tipo.BASTON_BARRE, f, p)
	if t >= Tipo.MAZA_DEMOLEDOR:
		return MazaAire.retraso(t - Tipo.MAZA_DEMOLEDOR, f, p)
	if t >= Tipo.ESCUDO_VOTO:
		return 0.0
	if t == Tipo.ESCUDO_ONDA:
		return EscudoAire.retraso(f, p)
	if t >= Tipo.ESPADA_QUIEBRA:
		return EspadaAire.retraso(EspadaAire.Modo.QUIEBRA + t - Tipo.ESPADA_QUIEBRA, f, p)
	if t >= Tipo.HACHAZO:
		return HachaAire.retraso(t - Tipo.HACHAZO, f, p)
	if t >= Tipo.GIRO:
		return BarridoAire.retraso_px(t - Tipo.GIRO, p.distance_to(origen_de(f)), f.radio)
	var u: float = clampf(p.distance_to(origen_de(f)) / f.radio, 0.0, 1.0)
	# frente = 1 - (1 - s)^2  ->  s = 1 - sqrt(1 - u)
	return t_salir_de(t) * (1.0 - sqrt(1.0 - u))


# Lo que tarda el frente de cada tipo en llegar a su borde.
static func t_salir_de(t: int) -> float:
	if t >= Tipo.INMORTAL_CENTRO:
		return _REY.t_salir(t - Tipo.INMORTAL_CENTRO)
	if t == Tipo.MAGIA_LLUVIA_VIENTO:
		return _TVientoHielo.t_salir()
	if t == EMBESTIDA_MUDA:
		return T_EMBESTIDA_MIN
	if t == Tipo.CORTE:
		return CorteAire.T_VIAJE
	if t == Tipo.GRITO:
		return BarridoAire.T_ONDA
	if t == Tipo.HUMO:
		return DagaAire.T_HUMO_ABRE
	if t == Tipo.DANZA:
		return 0.0
	if t == Tipo.SLIME_PUAS:
		return SlimeAire.t_salir(SlimeAire.Modo.PUAS)
	if t == Tipo.ABERRACION_DESCARGA or t == Tipo.ABERRACION_ARO:
		return FieraAire.t_salir(Tipo.FIERA_ALARIDO - Tipo.FIERA_ARROLLA)
	if t == Tipo.CHILLON_SOMBRA:
		return T_SOMBRA_LLEGA
	if t == Tipo.CHILLON_CONO:
		return (60.0 / SpriteLienzo.UNIDADES_POR_CELDA - 8.0) / 6.0 / CONO_FPS
	if t == Tipo.POLILLA_LLUVIA:
		return T_LLUVIA_POLILLA
	if t >= Tipo.POLILLA_ORO:
		return SimaAire.T_ANILLO
	if t == Tipo.MICONIDO_FOCO:
		return _FOCO.T_ABRE
	if t == Tipo.AMBAR_BOLA:
		return AmbarAire.T_RUEDA
	if t >= Tipo.TRENT_RESINA:
		return TrentAire.retraso(_MODO_TRENT[t])
	if t >= Tipo.RATA_ESTELA_SOMBRA:
		return RataAire.t_salir(t - Tipo.RATA_ESTELA_SOMBRA)
	if t >= Tipo.REY_ESQUIRLAS:
		return ReyAire.t_salir(t - Tipo.REY_ESQUIRLAS)
	if t >= Tipo.PROFUNDO_MAREA:
		return ProfundoAire.t_salir(t - Tipo.PROFUNDO_MAREA)
	if t >= Tipo.ABISAL_LLUVIA:
		return AbisalAire.t_salir(t - Tipo.ABISAL_LLUVIA)
	if t == Tipo.MINO_BARRIDO:
		return HachaAire.T_BRUTAL
	if t == Tipo.MINO_PISOTON:
		return MinotauroAire.T_PISOTON
	if t == Tipo.MINO_BRAMIDO:
		return MinotauroAire.T_BRAMIDO
	if t == Tipo.CONSTRUCTO_PETREA:
		return ConstructoAire.T_CONO
	if t == Tipo.CONSTRUCTO_SISMO:
		return ConstructoAire.T_SISMO
	if t >= Tipo.FIERA_ARROLLA:
		return FieraAire.t_salir(t - Tipo.FIERA_ARROLLA)
	if t >= Tipo.SIMA_ULTRA:
		return SimaAire.t_salir(t - Tipo.SIMA_ULTRA)
	if t >= Tipo.INSECTO_TELARANA:
		return InsectoAire.t_salir(t - Tipo.INSECTO_TELARANA)
	if t >= Tipo.BESTIA_POLVO:
		return BestiaAire.t_salir(t - Tipo.BESTIA_POLVO)
	if t >= Tipo.SLIME_SPLAT:
		return SlimeAire.t_salir(t - Tipo.SLIME_SPLAT)
	if t >= Tipo.MAGIA_SOL:
		return MagiaMayor.t_salir(t - Tipo.MAGIA_SOL)
	if t >= Tipo.MAGIA_ALIENTO:
		return MagiaAire.t_salir(t - Tipo.MAGIA_ALIENTO)
	if t >= Tipo.BASTON_BARRE:
		return BastonAire.t_salir(t - Tipo.BASTON_BARRE)
	if t >= Tipo.MAZA_DEMOLEDOR:
		return MazaAire.t_salir(t - Tipo.MAZA_DEMOLEDOR)
	if t >= Tipo.ESCUDO_VOTO:
		return 0.2
	if t == Tipo.ESCUDO_ONDA:
		return EscudoAire.T_CHOQUE
	if t >= Tipo.ESPADA_QUIEBRA:
		return EspadaAire.t_salir(EspadaAire.Modo.QUIEBRA + t - Tipo.ESPADA_QUIEBRA)
	if t >= Tipo.HACHAZO:
		return HachaAire.t_salir(t - Tipo.HACHAZO)
	if t >= Tipo.GIRO:
		return BarridoAire.T_ENTRE * 2.0
	return T_SALIR_ESTALLIDO if t == Tipo.ESTALLIDO else T_SALIR


# ¿Lo lanza un ENEMIGO? Entonces a quien le llega el frente es a los tuyos (CombatEfectos._retraso_suelo).
static func es_de_enemigo(t: int) -> bool:
	return t >= Tipo.SLIME_SPLAT and t != Tipo.MAGIA_LLUVIA_VIENTO and t != Tipo.INMORTAL_ESTAMPIDA   # (ese es de una runa tuya)


# EL DE DOS MANOS (la maza en dual, 25/09): la ficha lleva el de una; con dos armas que la traen, su variante.
# Solo lo decide quien resuelve: al espejo le llega ya el numero bueno.
static func con_manos(t: int, manos: int) -> int:
	if manos < 2:
		return t
	match t:
		Tipo.MAZA_DEMOLEDOR: return Tipo.MAZA_DEMOLEDOR_DOS
		Tipo.MAZA_ROMPE: return Tipo.MAZA_ROMPE_DOS
		Tipo.MAZA_ALIENTO: return Tipo.MAZA_ALIENTO_DOS
	return t


# De donde sale la rotura: el centro del circulo, o los pies del que golpea en el cono y la linea.
static func origen_de(f: CombatFormas.Forma) -> Vector2:
	return f.origen if f.tipo in [CombatFormas.Tipo.CONO, CombatFormas.Tipo.LINEA] else f.centro


# CUANDO LE LLEGA a un CUERPO (su caja en mundo): por su punto mas cercano al origen, que es por donde
# le alcanza la rotura (la misma regla que el golpe: le da a quien le toca el cuerpo).
# (21/11) ¿Su dibujo corre al RITMO DE LA PELEA? Los que delega en las clases *Aire (desde GIRO: magias, armas, enemigos;
# las de EfectoPixel tambien, con BarridoAire.ritmo) si; el SueloRoto propio (grietas, fragmentos, estallido, estela, corte)
# va en segundos de verdad. Lo mira CombatFX.arrancar_cola para poner el golpe cuando le llega el dibujo.
static func al_ritmo_de_pelea(t: int) -> bool:
	return t >= Tipo.GIRO


static func retraso_caja(f: CombatFormas.Forma, r: Rect2, t: int = Tipo.GRIETAS, elem: int = -1) -> float:
	if f == null:
		return 0.0
	if t == Tipo.MAGIA_LLUVIA_VIENTO and elem == Elementos.Elemento.HIELO:
		return _TVientoHielo.retraso_caja_viento(f, r)   # (06/12) el golpe del viento, cuando le llega el viento
	var o: Vector2 = origen_de(f)
	return retraso(f, Vector2(clampf(o.x, r.position.x, r.end.x), clampf(o.y, r.position.y, r.end.y)), t)


# Lo que se ha abierto a los 't' segundos, en fraccion del radio. Arranca rapido y frena al llegar.
func _frente(t: float) -> float:
	var s: float = clampf(t / _ts, 0.0, 1.0)
	return 1.0 - pow(1.0 - s, 2.0)


func duracion() -> float:
	return _ts + T_QUIETO + T_APAGAR


func _ready() -> void:
	_cono = forma.tipo == CombatFormas.Tipo.CONO
	_linea = forma.tipo == CombatFormas.Tipo.LINEA
	_origen = origen_de(forma)
	_radio = maxf(forma.radio, 8.0)
	if _cono:
		var mitad: float = deg_to_rad(forma.apertura * 0.5)
		_a0 = forma.dir.angle() - mitad
		_a1 = forma.dir.angle() + mitad
	_ts = t_salir_de(tipo)
	match tipo:
		Tipo.GRIETAS: _generar_grietas()
		Tipo.ESTALLIDO: _generar_estallido()
		_:
			if _linea:
				_generar_fragmentos_linea()
			else:
				_generar_fragmentos()


func _process(delta: float) -> void:
	_t += delta * _vel
	if _t >= duracion():
		queue_free()
		return
	queue_redraw()


func _alfa() -> float:
	return 1.0 - clampf((_t - _ts - T_QUIETO) / T_APAGAR, 0.0, 1.0)


# ------------------------------------------------------------
#  GRIETAS (el Temblor)
# ------------------------------------------------------------
# Como la referencia que paso el usuario (23/09): un HUNDIMIENTO redondo con el BORDE grueso y
# dentado, por dentro una RED de grietas que parte el suelo en trozos, y por fuera grietas finas que
# se escapan del borde y se afilan hasta la nada.
const BORDE_TEMBLOR := 0.7   # el borde del hundimiento, en fraccion del radio
var _borde: PackedVector2Array = PackedVector2Array()
var _borde_w: PackedFloat32Array = PackedFloat32Array()
var _r_borde: float = 0.0

func _generar_grietas() -> void:
	_r_borde = _radio * BORDE_TEMBLOR
	# 1) EL BORDE: un anillo quebrado, de grosor irregular.
	var n_b: int = 72
	for i in n_b + 1:
		var a: float = TAU * float(i % n_b) / float(n_b)
		var rr: float = _r_borde * (1.0 + 0.045 * sin(a * 5.0 + 1.3) + _rng.randf_range(-0.03, 0.03))
		_borde.append(_origen + Vector2(cos(a), sin(a)) * rr)
		_borde_w.append(_rng.randf_range(2.2, 4.2))
	_borde[n_b] = _borde[0]
	# 2) LAS DE DENTRO: grietas que van del centro al borde, muy torcidas...
	var n: int = 13
	var radiales: Array = []
	for i in n:
		var ang: float = TAU * (float(i) + _rng.randf_range(-0.35, 0.35)) / float(n)
		var r0: float = _rng.randf_range(2.0, _r_borde * 0.18)
		var pts: PackedVector2Array = _quebrada(ang, r0, _r_borde, 3.5, 0.55)
		radiales.append(pts)
		_grietas.append({"pts": pts, "w0": 1.9, "w1": 1.3})
	# ...y PUENTES entre cada una y la de al lado, a alturas sueltas: son los que cierran los trozos.
	for i in n:
		var p1: PackedVector2Array = radiales[i]
		var p2: PackedVector2Array = radiales[(i + 1) % n]
		for _k in _rng.randi_range(2, 3):
			var u: float = _rng.randf_range(0.2, 0.9)
			var a_pt: Vector2 = p1[clampi(int(u * p1.size()), 0, p1.size() - 1)]
			var b_pt: Vector2 = p2[clampi(int(_rng.randf_range(u - 0.15, u + 0.15) * p2.size()), 0, p2.size() - 1)]
			_grietas.append({"pts": _zigzag(a_pt, b_pt, 3.0, 1.6), "w0": 1.2, "w1": 1.0})
	# 3) LAS DE FUERA: salen del borde, finas y cada vez mas finas; alguna se parte en dos.
	for i in 26:
		var ang2: float = TAU * (float(i) + _rng.randf_range(-0.4, 0.4)) / 26.0
		var largo: float = _r_borde + (_radio - _r_borde) * _rng.randf_range(0.45, 1.0)
		var pts2: PackedVector2Array = _quebrada(ang2, _r_borde * 0.98, largo, 3.0, 0.6)
		_grietas.append({"pts": pts2, "w0": 2.2, "w1": 0.4})
		if _rng.randf() < 0.4 and pts2.size() > 4:
			var base: Vector2 = pts2[pts2.size() / 2]
			var ang_r: float = (base - _origen).angle() + _rng.randf_range(0.4, 0.7) * (1.0 if _rng.randf() < 0.5 else -1.0)
			var fin: Vector2 = base + Vector2(cos(ang_r), sin(ang_r)) * _rng.randf_range(6.0, 12.0)
			_grietas.append({"pts": _zigzag(base, fin, 2.5, 1.2), "w0": 1.0, "w1": 0.3})
	_crater = _mancha(_origen, 3.5, 7)


# Una grieta de 'a' a 'b' que no va recta: se sale a los lados a trozos de 'paso'.
func _zigzag(a: Vector2, b: Vector2, paso: float, temblor: float) -> PackedVector2Array:
	var out := PackedVector2Array([a])
	var n: int = maxi(2, int(a.distance_to(b) / paso))
	var normal: Vector2 = (b - a).orthogonal().normalized()
	for i in range(1, n):
		out.append(a.lerp(b, float(i) / float(n)) + normal * _rng.randf_range(-temblor, temblor))
	out.append(b)
	return out


# Una linea quebrada que sale de _origen en 'ang', de r0 a r0+largo, a pasos de 'paso' con temblor.
func _quebrada(ang: float, r0: float, largo: float, paso: float, temblor: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var dir: float = ang
	var r: float = r0
	var p: Vector2 = _origen + Vector2(cos(ang), sin(ang)) * r0
	pts.append(p)
	while r < largo:
		# Se tuerce, pero siempre vuelve hacia su rumbo: una grieta no da la vuelta.
		dir = lerpf(dir, ang, 0.35) + _rng.randf_range(-temblor, temblor)
		p += Vector2(cos(dir), sin(dir)) * paso
		r = p.distance_to(_origen)
		pts.append(p)
	return pts


func _mancha(c: Vector2, r: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var a: float = TAU * float(i) / float(n)
		out.append(c + Vector2(cos(a), sin(a)) * r * _rng.randf_range(0.7, 1.15))
	return out


func _dibujar_grietas(front: float, a: float) -> void:
	var llega: float = front * _radio
	# El HUNDIMIENTO: el suelo de dentro del borde algo mas oscuro, en cuanto el frente pasa el borde.
	if llega >= _r_borde:
		Poligono.relleno(self, _borde, Color(OSCURO, 0.22 * a))
	if _crater.size() >= 3:
		Poligono.relleno(self, _crater, Color(OSCURO, 0.85 * a))
	for g in _grietas:
		var pts: PackedVector2Array = _recortar(g["pts"], front)
		if pts.size() < 2:
			continue
		_trazo(pts, float(g["w0"]), float(g["w1"]), a, g["pts"].size())
	# EL BORDE, grueso y dentado: sale entero cuando le llega el frente.
	if llega >= _r_borde:
		for i in _borde.size() - 1:
			var w: float = _borde_w[i]
			draw_line(_borde[i] + Vector2(0.6, 1.2), _borde[i + 1] + Vector2(0.6, 1.2), Color(LABIO, 0.4 * a), w * 0.5)
		for i in _borde.size() - 1:
			draw_line(_borde[i], _borde[i + 1], Color(OSCURO, 0.95 * a), _borde_w[i])
			draw_circle(_borde[i], _borde_w[i] * 0.5, Color(OSCURO, 0.95 * a))


# Una grieta que se AFILA: de w0 en su arranque a w1 en su punta (contando sobre la linea ENTERA,
# 'n_total' puntos, para que al ir saliendo no cambie de grosor). El labio claro debajo y el negro
# encima: una raja en la piedra, no una raya pintada.
func _trazo(pts: PackedVector2Array, w0: float, w1: float, a: float, n_total: int) -> void:
	for i in pts.size() - 1:
		var w: float = lerpf(w0, w1, float(i) / float(maxi(1, n_total - 1)))
		draw_line(pts[i] + Vector2(0.6, 1.0), pts[i + 1] + Vector2(0.6, 1.0), Color(LABIO, 0.35 * a), maxf(0.6, w * 0.5))
	for i in pts.size() - 1:
		var w2: float = lerpf(w0, w1, float(i) / float(maxi(1, n_total - 1)))
		draw_line(pts[i], pts[i + 1], Color(OSCURO, 0.95 * a), w2)


# ------------------------------------------------------------
#  FRAGMENTOS (Golpe sismico y Onda expansiva)
# ------------------------------------------------------------
func _generar_fragmentos() -> void:
	var n_rayos: int = 15 if not _cono else 7
	var n_anillos: int = 5
	var angs: Array = []
	for i in n_rayos + (1 if _cono else 0):
		var u: float = float(i) / float(n_rayos)
		var jit: float = 0.0 if (_cono and (i == 0 or i == n_rayos)) else _rng.randf_range(-0.28, 0.28) / float(n_rayos)
		angs.append(lerpf(_a0, _a1, u) + jit * (_a1 - _a0))
	# Los anillos se aprietan cerca del centro (losas pequeñas donde pega, grandes lejos).
	var r_ini: float = maxf(nucleo * 0.55, _radio * 0.08)
	var radios: Array = [r_ini]
	for k in range(1, n_anillos + 1):
		radios.append(lerpf(r_ini, _radio, pow(float(k) / float(n_anillos), 0.85)))
	# Cada vertice (anillo k, rayo j), con su temblor: asi los anillos no son circulos perfectos.
	var v: Array = []
	for k in radios.size():
		var fila: Array = []
		for j in angs.size():
			var rr: float = float(radios[k]) * (1.0 if k == 0 else _rng.randf_range(0.9, 1.08))
			if k == radios.size() - 1:
				rr = minf(rr, _radio)
			fila.append(_origen + Vector2(cos(angs[j]), sin(angs[j])) * rr)
		v.append(fila)
	var n_ang: int = angs.size()
	var cerrar: bool = not _cono
	# Los rayos: del anillo 0 al borde, pasando por sus vertices.
	for j in n_ang:
		var linea := PackedVector2Array()
		for k in radios.size():
			linea.append(v[k][j])
		_rayos.append(linea)
	# Los anillos, quebrados entre rayo y rayo.
	for k in range(1, radios.size() - (0 if _cono else 1)):
		var pts := PackedVector2Array()
		var tope: int = n_ang + (1 if cerrar else 0)
		for jj in tope:
			var j: int = jj % n_ang
			pts.append(v[k][j])
			if jj < tope - 1:
				var sig: Vector2 = v[k][(j + 1) % n_ang]
				var medio: Vector2 = (v[k][j] + sig) * 0.5
				medio += (medio - _origen).normalized() * _rng.randf_range(-2.5, 2.5)
				pts.append(medio)
		_anillos.append({"r": float(radios[k]), "pts": pts})
	# Las losas: cada hueco entre dos rayos y dos anillos. Unas cuantas se LEVANTAN (la viñeta).
	var n_huecos: int = n_ang - (1 if _cono else 0)
	for k in radios.size() - 1:
		for j in n_huecos:
			var j2: int = (j + 1) % n_ang
			var poly := PackedVector2Array([v[k][j], v[k][j2], v[k + 1][j2], v[k + 1][j]])
			var c: Vector2 = (poly[0] + poly[1] + poly[2] + poly[3]) * 0.25
			var alza: float = 0.0
			# Cerca del golpe se levantan mas; lejos, pocas.
			if _rng.randf() < lerpf(0.55, 0.2, float(k) / float(radios.size() - 1)):
				alza = _rng.randf_range(2.0, 4.5)
			var piedras: Array = []
			for _p in _rng.randi_range(0, 2 if k < 2 else 1):
				piedras.append({"v": Vector2(_rng.randf_range(-18, 18), _rng.randf_range(-40, -22)),
					"o": c + Vector2(_rng.randf_range(-3, 3), _rng.randf_range(-3, 3)),
					"tam": _rng.randf_range(1.5, 2.8)})
			_losas.append({"poly": poly, "c": c, "d": c.distance_to(_origen), "alza": alza,
				"piedras": piedras, "encoge": _rng.randf_range(0.8, 0.9)})
	_crater = _mancha(_origen, maxf(r_ini * 0.9, 5.0), 11)


# LOSAS EN LINEA (el Tajo devastador, 24/09: "como la onda expansiva pero en linea"). La misma rotura que
# la Onda, pero en una franja: una raja por el medio que va de tus pies al fondo, cortes de lado a lado a
# trechos, y entre ellos las losas, que se levantan como en la viñeta. Todo se guarda en las mismas listas
# que los fragmentos (rayos = rajas a lo largo, anillos = cortes de lado a lado con su distancia), asi
# que se pinta con _dibujar_fragmentos tal cual y el frente avanza a lo largo igual que en el cono.
func _generar_fragmentos_linea() -> void:
	var dir: Vector2 = forma.dir
	var nor: Vector2 = Vector2(-dir.y, dir.x)
	var n: int = maxi(4, int(_radio / 15.0))
	var ts: Array = []
	for k in n + 1:
		var u: float = float(k) / float(n)
		var jit: float = 0.0 if (k == 0 or k == n) else _rng.randf_range(-0.3, 0.3) / float(n)
		ts.append(lerpf(3.0, _radio, u + jit))
	# Por estacion: borde izquierdo, la raja del medio (que se tuerce) y el borde derecho.
	var filas: Array = []
	for k in ts.size():
		var t: float = ts[k]
		var h: float = maxf(forma.ancho_en(t), 2.0) * 0.5
		var c: Vector2 = _origen + dir * t + nor * _rng.randf_range(-0.18, 0.18) * h
		filas.append([_origen + dir * t - nor * h * _rng.randf_range(0.92, 1.08), c,
			_origen + dir * t + nor * h * _rng.randf_range(0.92, 1.08)])
	# Las rajas a lo largo: la del medio, gruesa y quebrada; los bordes, mas finos.
	for lado in 3:
		var linea := PackedVector2Array()
		for k in filas.size():
			var p: Vector2 = filas[k][lado]
			linea.append(p)
			if lado == 1 and k < filas.size() - 1:
				var sig: Vector2 = filas[k + 1][1]
				linea.append((p + sig) * 0.5 + nor * _rng.randf_range(-2.5, 2.5))
		_rayos.append(linea)
	# Los cortes de lado a lado, quebrados, a su distancia de tus pies.
	for k in range(1, filas.size() - 1):
		var f: Array = filas[k]
		var pts := PackedVector2Array([f[0], (f[0] + f[1]) * 0.5 + dir * _rng.randf_range(-2.0, 2.0), f[1],
			(f[1] + f[2]) * 0.5 + dir * _rng.randf_range(-2.0, 2.0), f[2]])
		_anillos.append({"r": float(ts[k]), "pts": pts})
	# Las losas: a cada lado de la raja, entre corte y corte. Cerca de ti se levantan mas.
	for k in filas.size() - 1:
		for lado in 2:
			var poly := PackedVector2Array([filas[k][lado], filas[k][lado + 1], filas[k + 1][lado + 1],
				filas[k + 1][lado]])
			var cc: Vector2 = (poly[0] + poly[1] + poly[2] + poly[3]) * 0.25
			var alza: float = 0.0
			if _rng.randf() < lerpf(0.6, 0.3, float(k) / float(filas.size() - 1)):
				alza = _rng.randf_range(2.0, 4.5)
			var piedras: Array = []
			for _p in _rng.randi_range(0, 2):
				piedras.append({"v": Vector2(_rng.randf_range(-18, 18), _rng.randf_range(-40, -22)),
					"o": cc + Vector2(_rng.randf_range(-3, 3), _rng.randf_range(-3, 3)),
					"tam": _rng.randf_range(1.5, 2.8)})
			_losas.append({"poly": poly, "c": cc, "d": cc.distance_to(_origen), "alza": alza,
				"piedras": piedras, "encoge": _rng.randf_range(0.8, 0.9)})
	# Donde entra el filo: una muesca a tus pies, no un crater.
	_crater = _mancha(_origen + dir * 5.0, maxf(forma.ancho * 0.15, 3.0), 9)


func _dibujar_fragmentos(front: float, a: float) -> void:
	var llega: float = front * _radio
	# 1) Las losas LEVANTADAS: su sombra y su cara de arriba, un poco subidas y separadas de las vecinas.
	for l in _losas:
		var d: float = float(l["d"])
		if d > llega or float(l["alza"]) <= 0.0:
			continue
		# Salta al llegarle el frente (con un pelin de rebote) y luego se queda.
		var t_l: float = _t - retraso_px(d)
		var salto: float = clampf(t_l / 0.12, 0.0, 1.0)
		var h: float = float(l["alza"]) * (salto + 0.35 * sin(clampf(t_l / 0.25, 0.0, 1.0) * PI)) * K_ALTO
		var c: Vector2 = l["c"]
		var poly: PackedVector2Array = l["poly"]
		var cara := PackedVector2Array()
		for p in poly:
			cara.append(c + (p - c) * float(l["encoge"]))
		Poligono.relleno(self, _desplazar(cara, Vector2(0, 1.5)), Color(OSCURO, 0.7 * a))
		var arriba: PackedVector2Array = _desplazar(cara, Vector2(0, -h))
		Poligono.relleno(self, arriba, Color(1, 1, 1, 0.10 * a))
		var borde := arriba.duplicate()
		borde.append(arriba[0])
		draw_polyline(borde, Color(LABIO, 0.35 * a), 1.0)
	# 2) Las rajas: rayos hasta el frente y los anillos que ya ha pasado.
	for r in _rayos:
		var pts: PackedVector2Array = _recortar(r, llega / _radio)
		if pts.size() >= 2:
			draw_polyline(_desplazar(pts, Vector2(0.8, 1.2)), Color(LABIO, 0.4 * a), 1.2)
			draw_polyline(pts, Color(OSCURO, 0.95 * a), 2.2)
	for an in _anillos:
		if float(an["r"]) > llega:
			continue
		var pts2: PackedVector2Array = an["pts"]
		draw_polyline(_desplazar(pts2, Vector2(0.8, 1.2)), Color(LABIO, 0.35 * a), 1.0)
		draw_polyline(pts2, Color(OSCURO, 0.9 * a), 1.8)
	# 3) El agujero del golpe.
	if _crater.size() >= 3:
		Poligono.relleno(self, _crater, Color(OSCURO, 0.9 * a))
	# 4) Las piedrecitas que saltan de cada losa al llegarle el frente.
	for l in _losas:
		var d2: float = float(l["d"])
		if d2 > llega:
			continue
		var tp: float = _t - retraso_px(d2)
		if tp > 0.45:
			continue
		for pd in l["piedras"]:
			var o: Vector2 = pd["o"]
			var vel: Vector2 = pd["v"]
			# Lo que salta es ALTURA: en x anda por el suelo tal cual, en y se ve a K_ALTO.
			var p: Vector2 = o + Vector2(vel.x * tp, (vel.y * tp + 160.0 * tp * tp) * K_ALTO)
			var tam: float = float(pd["tam"])
			draw_rect(Rect2(p - Vector2(tam, tam) * 0.5, Vector2(tam, tam)),
				Color(LABIO, 0.9 * (1.0 - tp / 0.45)))


# ------------------------------------------------------------
#  ESTALLIDO (el Martillo de guerra)
# ------------------------------------------------------------
# DOS PIEZAS. En el SUELO, un crater de borde dentado y grietas finas que se escapan hacia fuera (las
# del Temblor, sin hundimiento). Y ENCIMA, el GEISER DE POLVO (lo pidio asi el usuario: "como si
# explotase un geiser", pero de POLVO de la explosion, no de agua, y lo que cae son PIEDRAS del suelo
# reventado, no gotas): chorros de polvo que salen disparados hacia arriba y se abren en nubes que se
# disipan, una nube baja que se extiende por el suelo, y piedras que salen despedidas girando y caen.
# Todo eso es ALTURA (va a K_ALTO) y se pinta en su propio nodo por ENCIMA de los cuerpos: lo que sale
# disparado desde debajo de un enemigo no puede quedar tapado por el.
const T_GEISER_SUBE := 0.14    # lo que tarda en salir disparado
const T_GEISER := 1.3          # lo que dura entero
const ALTO_GEISER := 78.0      # en unidades de mundo (en pantalla, x K_ALTO)
const GRAVEDAD_PIEDRAS := 300.0
const POLVO := Color(0.66, 0.62, 0.56)
const PIEDRA := Color(0.36, 0.34, 0.33)
const PIEDRA_LUZ := Color(0.58, 0.55, 0.52)

var _geiser: Node2D = null
var _hebras: Array = []    # chorros de polvo: {x0, ang, largo, w, curva}  (ang: desviacion de la vertical)
var _nubes: Array = []     # bocanadas: {hebra, s (0..1 a lo largo), r, t0}
var _pie: Array = []       # la nube baja del suelo: {ang, dist, r}
var _piedras: Array = []   # {p0: Vector2 (x, z), v: Vector2 (vx, vz), poly local, rot, vrot, t0}


func _generar_estallido() -> void:
	var r_cr: float = maxf(nucleo * 0.8, 7.0)
	_crater = _mancha(_origen, r_cr, 12)
	# Las grietas que se escapan del crater hacia fuera, finas y afilandose; alguna se parte.
	for i in 16:
		var ang: float = TAU * (float(i) + _rng.randf_range(-0.4, 0.4)) / 16.0
		var largo: float = r_cr + (_radio - r_cr) * _rng.randf_range(0.5, 1.0)
		var pts: PackedVector2Array = _quebrada(ang, r_cr * 0.9, largo, 3.0, 0.6)
		_grietas.append({"pts": pts, "w0": 2.6, "w1": 0.4})
		if _rng.randf() < 0.45 and pts.size() > 4:
			var base: Vector2 = pts[pts.size() / 2]
			var ang_r: float = (base - _origen).angle() + _rng.randf_range(0.4, 0.8) * (1.0 if _rng.randf() < 0.5 else -1.0)
			var fin: Vector2 = base + Vector2(cos(ang_r), sin(ang_r)) * _rng.randf_range(6.0, 13.0)
			_grietas.append({"pts": _zigzag(base, fin, 2.5, 1.2), "w0": 1.1, "w1": 0.3})
	# LOS CHORROS DE POLVO: casi verticales, los del medio los mas altos.
	for i in 11:
		var u: float = (float(i) + 0.5) / 11.0 * 2.0 - 1.0      # -1..1, de un lado al otro
		_hebras.append({"x0": u * r_cr * 0.7 + _rng.randf_range(-1.5, 1.5),
			"ang": u * deg_to_rad(22.0) + _rng.randf_range(-0.08, 0.08),
			"largo": ALTO_GEISER * lerpf(1.0, 0.45, absf(u)) * _rng.randf_range(0.8, 1.05),
			"w": _rng.randf_range(3.0, 5.5), "curva": _rng.randf_range(-6.0, 6.0)})
	# Las BOCANADAS: nubecitas a lo largo de cada chorro, mas gordas arriba (donde se abre).
	for j in _hebras.size():
		for _k in 4:
			var s: float = _rng.randf_range(0.35, 1.0)
			_nubes.append({"hebra": j, "s": s, "r": lerpf(3.0, 8.0, s) * _rng.randf_range(0.8, 1.2),
				"t0": T_GEISER_SUBE * s})
	# LA NUBE BAJA: bocanadas a ras de suelo que se abren hacia fuera desde el crater.
	for j in 12:
		_pie.append({"ang": TAU * (float(j) + _rng.randf_range(-0.3, 0.3)) / 12.0,
			"dist": _rng.randf_range(0.6, 1.0) * _radio * 0.55, "r": _rng.randf_range(4.0, 8.0)})
	# LAS PIEDRAS: salen del crater hacia arriba y hacia fuera, girando, y caen.
	for j in 14:
		var ang_p: float = _rng.randf_range(0.0, TAU)
		var poly := PackedVector2Array()
		var n_lados: int = _rng.randi_range(4, 6)
		var tam: float = _rng.randf_range(1.4, 3.2)
		for q in n_lados:
			var aq: float = TAU * float(q) / float(n_lados) + _rng.randf_range(-0.3, 0.3)
			poly.append(Vector2(cos(aq), sin(aq)) * tam * _rng.randf_range(0.7, 1.2))
		var sale: float = _rng.randf_range(20.0, 70.0)
		_piedras.append({"p0": Vector2(cos(ang_p) * r_cr * 0.5, 2.0),
			"v": Vector2(cos(ang_p) * sale, _rng.randf_range(90.0, 170.0)),
			"poly": poly, "rot": _rng.randf_range(0.0, TAU), "vrot": _rng.randf_range(-12.0, 12.0),
			"t0": _rng.randf_range(0.0, 0.06)})
	_geiser = Node2D.new()
	_geiser.z_as_relative = false
	_geiser.z_index = Game.Z_ENCIMA_PERSONAJES + 80
	add_child(_geiser)
	_geiser.draw.connect(_dibujar_geiser)


func _dibujar_estallido(front: float, a: float) -> void:
	if _crater.size() >= 3:
		Poligono.relleno(self, _crater, Color(OSCURO, 0.9 * a))
		var borde := _crater.duplicate()
		borde.append(_crater[0])
		draw_polyline(_desplazar(borde, Vector2(0.6, 1.2)), Color(LABIO, 0.4 * a), 1.2)
		draw_polyline(borde, Color(OSCURO, a), 2.6)
	for g in _grietas:
		var pts: PackedVector2Array = _recortar(g["pts"], front)
		if pts.size() >= 2:
			_trazo(pts, float(g["w0"]), float(g["w1"]), a, g["pts"].size())
	if _geiser != null:
		_geiser.queue_redraw()


# Un punto del geiser (x a lo ancho, z de altura) en el mundo: la altura sube en pantalla a K_ALTO.
func _alz(x: float, z: float) -> Vector2:
	return _origen + Vector2(x, -z * K_ALTO)


# Donde cae el punto 's' (0 pie, 1 punta) de un chorro de 'largo'.
func _en_hebra(h: Dictionary, largo: float, s: float) -> Vector2:
	var z: float = largo * s
	return _alz(float(h["x0"]) + sin(float(h["ang"])) * z + float(h["curva"]) * sin(s * PI) * s, z)


func _dibujar_geiser() -> void:
	if _t < 0.0 or _t > T_GEISER:
		return
	var sube: float = clampf(_t / T_GEISER_SUBE, 0.0, 1.0)
	sube = 1.0 - pow(1.0 - sube, 3.0)
	# El polvo NO cae: se abre y se disipa (crece y se apaga), y sigue subiendo un poco despacio.
	var disipa: float = clampf((_t - 0.2) / (T_GEISER - 0.2), 0.0, 1.0)
	var a: float = pow(1.0 - disipa, 1.5)
	var crece: float = 1.0 + 1.3 * disipa
	var sigue: float = 1.0 + 0.25 * disipa
	# 1) La nube baja, a ras de suelo, abriendose desde el crater.
	for pd in _pie:
		var ab: float = clampf(_t / 0.25, 0.0, 1.0)
		var d: float = float(pd["dist"]) * (1.0 - pow(1.0 - ab, 2.0)) * (1.0 + 0.4 * disipa)
		var ang: float = float(pd["ang"])
		var c: Vector2 = _origen + Vector2(cos(ang) * d, sin(ang) * d - 3.0)
		_geiser.draw_circle(c, float(pd["r"]) * crece, Color(POLVO, 0.35 * a))
	# 2) Los chorros: un trazo ancho y tenue y un nucleo mas denso, que se ensanchan al disiparse.
	for h in _hebras:
		var largo: float = float(h["largo"]) * sube * sigue
		var prev: Vector2 = Vector2.ZERO
		for k in 11:
			var s: float = float(k) / 10.0
			var p: Vector2 = _en_hebra(h, largo, s)
			if k > 0:
				var w: float = lerpf(float(h["w"]), float(h["w"]) * 0.45, s) * crece
				_geiser.draw_line(prev, p, Color(POLVO, 0.35 * a), w * 1.8)
				_geiser.draw_line(prev, p, Color(POLVO.lightened(0.15), 0.6 * a), w * 0.8)
			prev = p
	# 3) Las bocanadas: donde el chorro se abre en nube.
	for nb in _nubes:
		if _t < float(nb["t0"]):
			continue
		var h2: Dictionary = _hebras[int(nb["hebra"])]
		var c2: Vector2 = _en_hebra(h2, float(h2["largo"]) * sube * sigue, float(nb["s"]))
		var r: float = float(nb["r"]) * crece
		_geiser.draw_circle(c2, r, Color(POLVO, 0.4 * a))
		_geiser.draw_circle(c2 + Vector2(-r * 0.25, -r * 0.3), r * 0.55, Color(POLVO.lightened(0.2), 0.35 * a))
	# 4) Las piedras: vuelan girando y caen; al tocar el suelo, fuera.
	for pz in _piedras:
		var tp: float = _t - float(pz["t0"])
		if tp < 0.0:
			continue
		var p0: Vector2 = pz["p0"]
		var v: Vector2 = pz["v"]
		var z: float = p0.y + v.y * tp - GRAVEDAD_PIEDRAS * tp * tp
		if z < 0.0:
			continue
		var c3: Vector2 = _alz(p0.x + v.x * tp, z)
		var rot: float = float(pz["rot"]) + float(pz["vrot"]) * tp
		var cara := PackedVector2Array()
		for q in pz["poly"]:
			cara.append(c3 + (q as Vector2).rotated(rot))
		Poligono.relleno(_geiser, cara, PIEDRA)
		_geiser.draw_line(cara[0], cara[1], PIEDRA_LUZ, 1.0)


# Lo mismo que retraso() pero con la distancia ya medida (px desde el origen).
func retraso_px(d: float) -> float:
	var u: float = clampf(d / _radio, 0.0, 1.0)
	return _ts * (1.0 - sqrt(1.0 - u))


# ------------------------------------------------------------
#  DIBUJO
# ------------------------------------------------------------
func _draw() -> void:
	if _t < 0.0:
		return
	var front: float = _frente(_t)
	var a: float = _alfa()
	if a <= 0.0:
		return
	# EL FRENTE: un anillo claro y fino donde esta rompiendo ahora; se lee "va llegando".
	if _t < _ts:
		var rf: float = front * _radio
		var af: float = 0.45 * (1.0 - clampf(_t / _ts, 0.0, 1.0) * 0.6)
		if _linea:
			# En la linea el frente es un corte de lado a lado que avanza.
			var q: Vector2 = _origen + forma.dir * rf
			var hh: Vector2 = Vector2(-forma.dir.y, forma.dir.x) * forma.ancho_en(rf) * 0.5
			draw_line(q - hh, q + hh, Color(LABIO, af), 2.0)
		else:
			draw_arc(_origen, rf, _a0, _a1, 64, Color(LABIO, af), 2.0)
	match tipo:
		Tipo.GRIETAS: _dibujar_grietas(front, a)
		Tipo.ESTALLIDO: _dibujar_estallido(front, a)
		_: _dibujar_fragmentos(front, a)


# La parte de la linea que ya ha alcanzado el frente (fraccion del radio), cortando el ultimo tramo.
func _recortar(pts: PackedVector2Array, front: float) -> PackedVector2Array:
	var lim: float = front * _radio
	var out := PackedVector2Array()
	for i in pts.size():
		var d: float = pts[i].distance_to(_origen)
		if d <= lim:
			out.append(pts[i])
			continue
		if i > 0:
			var d0: float = pts[i - 1].distance_to(_origen)
			if d0 < lim and d > d0:
				out.append(pts[i - 1].lerp(pts[i], (lim - d0) / (d - d0)))
		break
	return out


static func _desplazar(pts: PackedVector2Array, o: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(p + o)
	return out
