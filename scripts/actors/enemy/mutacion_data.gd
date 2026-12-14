# ============================================================
#  mutacion_data.gd  (class_name MutacionData)
#  UNA MUTACION CON NOMBRE de un enemigo (06/10, el arbol del slime normal que pidio el jefe):
#      Slime --muta--> Slime brotado  (se divide al morir)  --come mas--> Slime brotado punzante (las dos pasivas)
#                 \--> Slime punzante (espinas)             --come mas--/
#  Va en EnemyData.mutaciones. Un enemigo SIN arbol sigue con el mutante de siempre ("X mutante", la tabla
#  EnemyData.MUT_*). Los NUMEROS van aqui, en la ficha, y no en el codigo (ver balance-en-la-ficha).
# ============================================================
extends Resource
class_name MutacionData

@export var id: StringName = &""
# Como se llama en la pelea, en el log y en la ficha (no "X mutante").
@export var nombre: String = ""
# 1 = mutante (sale del normal); 2 = la siguiente (sale de una de 1, comiendo mas cristales).
@export var grado: int = 1
# De que mutaciones de grado 1 se llega a esta (solo las de grado 2).
@export var desde: Array[StringName] = []
# Sus ataques. VACIO = los de su enemigo.
@export var habilidades: Array[AbilityData] = []
# La variante de sprite que le toca (la conoce el generador de su familia; vacio = el normal estirado).
@export var sprite: StringName = &""
# SUS PESOS DE STATS (08/10/2026, lo eligio el usuario): solo las claves que cambia ("fuerza", "resistencia", "destreza",
# "agilidad", "magia", "voluntad"); las demas, las de su enemigo. La obsidiana pega fisico y la escarcha magico aunque
# vengan del mismo slime. La Magia se reparte DENTRO de la suma (lo que se le da se le quita a otra), asi que sumar lo
# mismo que su enemigo deja el cuerpo igual. Ver EnemyData.crear_abilities.
@export var pesos: Dictionary = {}

# --- PASIVAS ---
# Al morir se encoge y salen dos de su enemigo normal; su cadaver se queda.
@export var se_divide: bool = false
# ESPINAS: al recibir un golpe CUERPO A CUERPO, 'espinas_prob' de lanzar puas que hacen 'espinas_dano' de su ataque
# a todos los que le rodean.
@export var espinas: bool = false
@export var espinas_prob: float = 0.3
@export var espinas_dano: float = 0.5
# (06/10, los mutantes del slime venenoso: miasma y pestilente)
# REVIENTA AL MORIR: deja en su sitio el charco/nube de esta habilidad (su forma de circulo, sus turnos, sus estados).
@export var revienta_al_morir: AbilityData = null
# ACIDO EN LA PIEL: al recibir un golpe CUERPO A CUERPO, 'acido_prob' de meterle 'acido_efectos' al que le pega (el
# acido le come el arma: Debil).
@export var acido_piel: bool = false
@export var acido_prob: float = 0.3
@export var acido_efectos: Array = []
# LO QUE LE SALE AL AZAR POR EL CUERPO (HumoToxico): 0 = nada, 1 = bocanadas de humo a ratos (el miasma), 2 = burbujas
# que se hinchan, revientan y sueltan el humo (el pestilente).
@export var humo: int = 0
# (06/10, los mutantes del slime de fuego)
# SU PASIVA AL SER GOLPEADO, si cambia la de su enemigo: la ceniza suelta ceniza (Rescoldo) en vez de quemar; la
# obsidiana no lleva ninguna (lista vacia con 'al_ser_golpeado_propio').
@export var al_ser_golpeado_propio: bool = false
@export var al_ser_golpeado: Array = []
@export var al_ser_golpeado_prob: float = 0.0
@export var al_ser_golpeado_texto: String = ""
@export var al_ser_golpeado_fx: int = -1
# SU ELEMENTO, si cambia (-1 = el de su enemigo): la obsidiana pierde el fuego (0 = ninguno).
@export var elemento: int = -1
# Sus RESISTENCIAS elementales a medida (vacio = las de su enemigo): la obsidiana, {Rayo: 0,8, Agua: 0,8}.
@export var resist_elemental: Dictionary = {}
# FRAGIL A CONTUNDENTES (1 = no) y DEVOLVER CORTES (la obsidiana: 1,3; 20 % de devolver la mitad).
@export var fragil_contundente: float = 1.0
@export var devuelve_corte_prob: float = 0.0
@export var devuelve_corte_frac: float = 0.5
# EL COLOR DE SUS EFECTOS (el charco, las salpicaduras...), si no es el de su enemigo (alfa 0 = el suyo): la ceniza en
# gris ceniza, la obsidiana en negro.
@export var color_fx: Color = Color(0, 0, 0, 0)
# (06/10, los mutantes del slime ABISAL)
# DEJA ESTRELLAS: al moverse en la pelea deja una ESTRELLA donde estaba. No explotan ni hacen nada solas: son las piezas
# de sus ataques (la Constelacion las une con rayos; la Mirada estelar dispara desde cada una). Como mucho
# 'estrellas_max' (la mas vieja se apaga); duran la pelea.
@export var deja_estrellas: bool = false
@export var estrellas_max: int = 6
# TODO LO VE (el de mil ojos): no se le embosca (sin iniciativa contra el), el sigilo no le engaña (ni en el mapa ni en la
# pelea), ve en redondo y apunta mejor (+precision_extra).
@export var todo_lo_ve: bool = false
@export var precision_extra: float = 0.15
# (07/10, los mutantes del slime PROFUNDO)
# SU BASICO PROPIO: con al_golpear_propio, lo que mete al golpear es esto y no lo del enemigo (el arrecife moja en vez de
# pegar; la escarcha congela).
@export var al_golpear_propio: bool = false
@export var al_golpear: Array = []
# AURA FRIA (la escarcha): quien acabe su turno PEGADO a el (a un paso, como un golpe cuerpo a cuerpo) puede quedar
# con aura_efectos (el Frio), con probabilidad aura_prob. No es segura (su decision).
@export var aura_fria: bool = false
@export var aura_prob: float = 0.35
@export var aura_efectos: Array = []
# (07/10, los mutantes del REY SLIME: el tirano y el destronado; numeros aprobados por el jefe)
# ORDEN REAL (el tirano): al EMPEZAR su turno, si le caben subditos, saca 1 de orden_pool GRATIS (sin carga ni gastar el
# turno), cada orden_cada turnos suyos. Sustituye al Brote.
@export var orden_real: bool = false
@export var orden_cada: int = 2
@export var orden_pool: Array = []
# ESCUDO DE SUBDITOS (el tirano): un golpe de arma a el SOLO, con un subdito pegado: escudo_subditos_prob de que el
# subdito se ponga delante y se lo coma entero.
@export var escudo_subditos_prob: float = 0.0
# TRIBUTO (el tirano): al morir un subdito, recoge su cristal y se cura tributo_cura de su vida maxima.
@export var tributo_cura: float = 0.0
# SIN SEQUITO (el destronado): nadie le sigue: sin la reduccion de daño por los slimes que le acompañan.
@export var sin_sequito: bool = false
# RABIA POR TRAMOS (el destronado): por cada rabia_tramo de vida perdida, +rabia_por_tramo de ataque y de velocidad,
# hasta rabia_tramos_max tramos.
@export var rabia_tramo: float = 0.0
@export var rabia_por_tramo: float = 0.10
@export var rabia_tramos_max: int = 3
# Y si la velocidad sube tambien con los tramos (02/11: el Espantajo, "cuanto mas seco mas pega", solo pega mas).
@export var rabia_tramos_velocidad: bool = true
# (30/10, los mutantes de la RATA; numeros aprobados por el jefe)
# RESISTE MAGIA (la drusa: los cristales la desvian): el daño MAGICO que le entra va por esto (0,6 = un 40 % menos).
@export var resiste_magia: float = 1.0
# SIGILO DE VERDAD (la sombria): al EMPEZAR su turno, sigilo_prob de desaparecer (Id.EN_SOMBRAS): no se le ve, ni su
# vida ni sus huellas, no se le puede elegir de objetivo (solo le dan las AREAS) y sale al recibir un golpe.
@export var sigilo_prob: float = 0.0
# (20/11, los mutantes del ACECHADOR) PACIENCIA DEL CAZADOR (la Sombra sin rostro y el Cazador lunar): al ACABAR cada
# turno suyo se funde SIEMPRE en las sombras (Id.EN_SOMBRAS, sin tirada); cada turno suyo que EMPIEZA aun escondido (nadie
# le ha dado entre medias) suma uno; con paciencia_turnos, su golpe de ese turno sale DESDE LAS SOMBRAS con
# +paciencia_extra y la cuenta vuelve a 0. Si le dan, ese turno no suma, pero lo que llevaba no se pierde. Al atacar desde
# las sombras sale a la vista (hasta que acaba su turno). 0 = no.
@export var paciencia_turnos: int = 0
@export var paciencia_extra: float = 0.5
# (20/11, el CAZADOR LUNAR) FASES DE LA LUNA: una por turno suyo (nueva, creciente, llena, menguante, y vuelta). NUEVA = los
# golpes no le sacan de las sombras (hasta su turno siguiente); CRECIENTE = +luna_vel de velocidad; LLENA = +luna_magia al
# daño magico que inflige y sus habilidades de carga salen sin esperar (tras el retraso de todas); MENGUANTE = recupera
# luna_cura de su vida maxima al empezar el turno (eso es su LUZ DE LUNA).
@export var fases_luna: bool = false
@export var luna_vel: float = 0.2
@export var luna_magia: float = 0.4
@export var luna_cura: float = 0.06
# SE APARTA DE UN SALTO (la sombria): al ESQUIVAR un golpe cuerpo a cuerpo, salta 'salto_esquiva' px hacia atras.
@export var salto_esquiva: float = 0.0
# (05/11, los mutantes de la SEGADORA; plan elegant-popping-firefly, numeros provisionales)
# GARRAS MAS LARGAS: su alcance x alcance_mult (la de sierra: 35 -> 50).
@export var alcance_mult: float = 1.0
# ZONA DE SIEGA (la de sierra): quien ENTRE o SE MUEVA dentro de su alcance se lleva un tajo de zona_siega x su golpe,
# fuera de turno, una vez por turno suyo. 0 = no.
@export var zona_siega: float = 0.0
# CORTES DE VIENTO (el Vendaval rojo): cada golpe de arma suyo lanza ademas un corte de VIENTO, MAGICO (de su Magia,
# contra la defensa magica), de cortes_viento x el golpe; y su cuerpo a cuerpo baja a cortes_melee_mult (te da los dos).
@export var cortes_viento: float = 0.0
@export var cortes_melee_mult: float = 1.0
# VUELO CORTO (el Vendaval rojo): al encajar un golpe cuerpo a cuerpo, vuelo_corto_prob de saltar atras y soltar un corte.
@export var vuelo_corto_prob: float = 0.0
# (31/10, los mutantes del REY RATA: el de las cloacas y el del desguace; numeros aprobados por el jefe)
# LLAMADA: su Chillido trae de llamada_min a llamada_max ratas de un agujero junto a el, sin pasar de llamada_tope ratas
# suyas vivas a la vez.
@export var llamada_min: int = 0
@export var llamada_max: int = 0
@export var llamada_tope: int = 4
# ESCUDO DE CARNE: un golpe de arma a EL, con una rata pegada: escudo_carne_prob de que ella se lleve escudo_carne_frac
# del golpe (el, el resto). El del Rey slime (escudo_subditos_prob) se lo come entero.
@export var escudo_carne_prob: float = 0.0
@export var escudo_carne_frac: float = 0.5
# FURIA DE REY: cada rata suya que muere, +furia_por_muerte de daño, hasta furia_max veces, durante furia_turnos.
@export var furia_por_muerte: float = 0.0
@export var furia_max: int = 3
@export var furia_turnos: int = 3
# A MI ESPALDA: con menos de espalda_vida de su vida y ratas vivas, espalda_prob en su turno de recular detras de ellas
# y cederle el turno a una.
@export var espalda_vida: float = 0.0
@export var espalda_prob: float = 0.5
# FRENTE BLINDADO (el desguace): los golpes de ARMA que le llegan por delante (un cono de frente_angulo grados) le hacen
# frente_blindado menos (0,4 = un 40 % menos). La magia entra entera.
@export var frente_blindado: float = 0.0
@export var frente_angulo: float = 120.0
# ARMA A LA CAMADA (el desguace): las ratas que llama vienen con chatarra (el sprite 'chatarra' de la rata): x vida y
# x velocidad (en el mapa y en la barra de turnos).
@export var camada_acorazada: bool = false
@export var acorazada_vida: float = 1.5
@export var acorazada_lenta: float = 0.75
# (31/10, los mutantes del JABALI: el Jabali ancestral; numeros aprobados por el jefe)
# ESPORAS: al recibir un golpe cuerpo a cuerpo, esporas_prob de soltar una nube (esporas_radio px desde su centro) que
# deja Veneno (esporas_veneno de probabilidad) a todos los tuyos de dentro.
@export var esporas_prob: float = 0.0
@export var esporas_radio: float = 40.0
@export var esporas_veneno: float = 0.6
# DRUSAS QUE REFLEJAN: la magia que le entra por delante (cono de reflejo_angulo) le devuelve reflejo_magia del daño a
# quien la lanzo.
@export var reflejo_magia: float = 0.0
@export var reflejo_angulo: float = 120.0
# (14/12) MURO QUE PARA (el Señor del laberinto): esta prob de que un muro le pare la magia o la flecha entera (1 vez cada 3 turnos suyos).
@export var muro_que_para: float = 0.0
# (14/12) EL REY INMORTAL: su barra de almas (parte de su vida maxima) y con cuanta vida vuelve (ver combatant/alma.gd).
@export var alma_frac: float = 0.0
@export var alma_vuelve: float = 0.35
# CHEPA QUE AGUANTA: los golpes de AREA de los tuyos le hacen chepa_areas menos mientras tenga el musgo; un golpe de
# FUEGO (o una Quemadura) se lo quema el resto de la pelea (StatusEffects.Id.MUSGO_QUEMADO).
@export var chepa_areas: float = 0.0
# (02/11, los mutantes del TRENT: el Tocon ambarino; numeros del jefe)
# EL REBOTE (03/11, la Araña tormentosa): cada golpe suyo salta en rayo a uno al azar a rebote_radio del golpeado, con
# rebote_mult de su ataque, magico. Si el que lo recibe esta Electrizado salta otra vez (tope 2, y puede volver al primero).
@export var rebote_mult: float = 0.0
@export var rebote_radio: float = 0.0
# LAS CARGAS (03/11, las arañas mutantes): gana una al empezar cada turno suyo y otra al darle con carga_elemento (que
# ademas la cura). En cuanto llega a carga_tope, sea su turno o no, suelta carga_estallido sin gastar turno y vuelve a
# 0. Aturdirla, asustarla o retrasarla le quita una; aturdida no gana la de su turno. -1 = no tiene cargas.
@export var carga_elemento: int = -1
@export var carga_tope: int = 4
@export var carga_estallido: AbilityData = null
# (04/11, los mutantes del ESCARABAJO; numeros provisionales)
# ADHERENCIA: si tu turno empieza a adherencia_radio px o menos de el, ese turno mueves la mitad (Id.ADHERIDO).
@export var adherencia_radio: float = 0.0
# LIMADURAS: cada golpe que encaja, +defensa (Id.LIMADURAS, hasta limaduras_tope); la habilidad con gasta_limaduras pega mas y las gasta.
@export var limaduras_tope: int = 0
# PEGA Y SE VA: acabados sus golpes se aleja estos px. Con orbita y alguien Imantado, no: se queda encima.
@export var pega_y_se_va: float = 0.0
# ORBITA: con alguien Imantado (el Pulso), +velocidad y sus golpes a ese no se esquivan.
@export var orbita: bool = false
# LA COSTRA DE AMBAR: como el escudo de agua del set Marea, una capa de costra_frac de su vida POR ENCIMA de la vida (se
# come los golpes antes; el veneno y las brasas no la tocan). Rota, vuelve ENTERA a los costra_turnos turnos suyos, y al
# romperse suelta UNO al azar de costra_bichos (los bichos del ambar), sin pasar de costra_tope vivos.
@export var costra_frac: float = 0.0
@export var costra_turnos: int = 3
@export var costra_tope: int = 2
@export var costra_bichos: Array[EnemyData] = []
# CHUPAR A LOS ENRAIZADOS (el Espantajo): al empezar su turno, a cada uno de los tuyos que este clavado al suelo
# (Enraizado o Resinado) le quita chupa_enraizados de su vida MAXIMA y se cura exactamente lo que le ha quitado.
@export var chupa_enraizados: float = 0.0
# (05/11, los mutantes del CIEMPIES; numeros provisionales)
# DOS MENTES: un aturdimiento solo duerme una cabeza y la otra sigue; hacen falta dos, o uno de AREA que pille a las dos.
# Cada cabeza lleva su propio decaimiento de control. Ver Combatant._dormir_cabezas.
@export var dos_mentes: bool = false
# SU BASICO, si es una habilidad (el mordisco en U: las dos cabezas al mismo). Con una cabeza dormida, basico_una_cabeza.
@export var basico_propio: AbilityData = null
@export var basico_una_cabeza: AbilityData = null
# LA CABEZA LIBRE: enroscando con una, la otra muerde con cabeza_libre_mult de su ataque a otro a cabeza_libre_radio px.
@export var cabeza_libre_mult: float = 0.0
@export var cabeza_libre_radio: float = 70.0
# EL ENROSQUE DOBLE: si otro de los tuyos esta a esta distancia de su presa, lo atrapa tambien (una presa por cabeza).
@export var enrosque_pegados_radio: float = 0.0
# APRIETA MAS: +aprieta_por_turno de daño por cada turno que lleva apretando, hasta +aprieta_max.
@export var aprieta_por_turno: float = 0.0
@export var aprieta_max: float = 0.0
# (09/11, los mutantes del MICONIDO; numeros provisionales, memoria miconido-mutante)
# LUZ QUE ATRAE (la Campana palida y el Aventurero florecido): al empezar su turno, a los tuyos que esten a atrae_radio px
# o menos los acerca atrae_px hacia el (CombatEnemigos._luz_que_atrae).
@export var atrae_radio: float = 0.0
@export var atrae_px: float = 15.0
# (12/11, la Polilla insomne) LAS PASIVAS QUE SE VEN: estados "pasiva" (StatusEffects) con los que nace, para que su
# pasiva salga en su ficha como un buff permanente que no se puede quitar. Lo que hacen lo hacen sus campos de aqui
# (resiste_magia...); el estado es el cartel, y al golpearlo sale su nombre encima.
@export var pasivas_visibles: Array[int] = []
# NO SIENTE EL DOLOR (el Aventurero florecido): su aguante al control, en vez del de su ficha (EnemyData.resist_aturdir).
# -1 = el de la ficha.
@export var resist_aturdir: float = -1.0
# (13/11, el Ojo de la tormenta, memoria aberracion-mutante) Lo que la ficha del enemigo ya sabia decir y la mutacion no:
# VUELA (para el viento va en el aire, como EnemyData.vuela; solo suma: false = lo de su enemigo), ESTADOS A LOS QUE ES
# INMUNE ademas de los de su enemigo (el Ojo: el Aturdido; el Miedo SI le entra, por eso no vale resist_aturdir, que
# frena los dos) y SIN REGENERACION (pierde la Carne que se cierra de la aberracion: EnemyData.regen_turno).
@export var vuela: bool = false
@export var inmune_estados: Array = []
@export var sin_regen: bool = false
# TENTACULOS QUE CUELGAN (13/11, el Ojo de la tormenta; el jefe eligio la version nueva): al EMPEZAR su turno, a todos los
# tuyos que esten a tentaculos_hueco px o menos de su cuerpo (el hueco del cuerpo a cuerpo), un latigazo automatico de
# tentaculos_mult de su golpe MAGICO, del elemento tentaculos_elem (3 = Rayo). Se esquiva y se resiste como cualquier
# golpe magico (CombatEnemigos._tentaculos_que_cuelgan). 0 = no.
@export var tentaculos_hueco: float = 0.0
@export var tentaculos_mult: float = 0.35
@export var tentaculos_elem: int = 3
# (18/11, los mutantes de la CHUPASIMAS, memoria chupasimas-mutante)
# COSTRA DE SANGRE (el Coagulo y la Madre): lo que DRENA (el daño de su habilidad con robo_vida) no le cura: se le vuelve
# COSTRA (la misma capa que la de ambar del Tocon, por encima de la vida) al costra_sangre x ese daño, sin pasar de su vida
# maxima, y NO rebrota sola. Mientras tiene costra: el daño fisico le entra x costra_fisico y los elementos de
# costra_resist cambian (el agua la disuelve: x1,3; el rayo, neutro). Se mira GOLPE A GOLPE: si un golpe la rompe, los
# siguientes de la misma habilidad ya le entran como sin costra. 0 = no tiene.
@export var costra_sangre: float = 0.0
@export var costra_fisico: float = 0.5
@export var costra_resist: Dictionary = {}
# SED DE MANA (la Vidriada y la Madre): al elegir a quien pega, el peso de cada uno se multiplica por su mana MAXIMO
# frente a la media de los vivos (entre x0,5 y x2): va a por el mago (CombatObjetivos._peso_aggro).
@export var sed_de_mana: bool = false
# EL MANA QUE BEBE (AbilityData.roba_mana, tambien en su basico_propio) CARGA su Rayo de mana (AbilityData.rayo_mana): lo
# suelta seguro al llegar a rayo_tope y, antes, con rayo_min o mas, con rayo_prob cada turno. suelta_con_rayo (la Madre):
# pegada a alguien, con el rayo lleno se despega sola para soltarlo.
@export var rayo_tope: float = 12.5   # (lleno = x2 justo: 0,5 + 0,12 x 12,5)
@export var rayo_min: float = 4.0
@export var rayo_prob: float = 0.25
@export var suelta_con_rayo: bool = false
# (18/11, los mutantes del CHILLON, memoria chillon-mutante)
# BEBE LA LUZ (el Apagaluces, la Piña y sus crias): por cada uno de los tuyos que este A oscuras, +bebe_luz_vel de velocidad
# (su barra de turno) y +bebe_luz_dano del daño que inflige (fisico y magico). El tope lo pone tu grupo. Lo cuenta
# Combat._contar_a_oscuras en cada tic de las barras (Combatant.bebe_luz_n).
@export var bebe_luz_vel: float = 0.0
@export var bebe_luz_dano: float = 0.0
# EL RACIMO (la Piña): recibe racimo_reduce menos de TODO el daño (golpes y hechizos), y cada cria suya que le matan le
# quita racimo_por_cria (Combatant.crias_muertas). Suelta una cria en cada turno suyo, sin pasar de crias_tope vivas.
@export var racimo_reduce: float = 0.0
@export var racimo_por_cria: float = 0.0
@export var crias_tope: int = 0
# LA CRIA que suelta (su ficha, en resources/enemigos_invocados) y su vida: cria_vida de la que tendria un mutante
# cria_vida_de de su enemigo en ese piso (la Piña: el 35 % de un Apagaluces). Lleva Bebe la luz con los numeros de la madre.
@export var cria: EnemyData = null
@export var cria_vida: float = 0.35
@export var cria_vida_de: StringName = &""
