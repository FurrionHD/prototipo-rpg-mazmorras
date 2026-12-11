# ============================================================
#  LOS CAMPOS DEL ARBOL DE LAS MAGIAS RARAS (10/12; memorias arboles-magia-filos/-fortaleza/-debilidad): lo que cambian sus
#  nodos y la ficha no tenia. Es la base de campos_poco_comunes.gd (y este, de campos_arbol.gd y spell_data.gd): nadie de
#  fuera la nombra, se usa como SpellData. En la ficha valen "apagado"; los enciende un nodo (Mejoras) y los leen en la pelea
#  scripts/ui/magia/nodos_filos.gd y los suyos.
# ============================================================
extends "res://scripts/items/magia/campos_epicas.gd"   # (11/12) los de las epicas

# --- LOS FILOS ---
# FILO HONDO (x1,2 fijo, por ir a uno solo) y SANGRE QUE ARDE (x1,25): el % del filo se multiplica por esto AL PONERLO
# (despues de lo que sube por nivel: (45 % + nivel) x 1,2).
@export var filo_mult: float = 1.0
# FILO PARA EL GRUPO: a todos los tuyos que esten a esta distancia de ti (0 = solo al elegido).
@export var filo_grupo: float = 0.0
# EL NODO DEL ELEMENTO. ASCUAS QUE SALTAN (Ardiente): cuando prende la Quemadura, esta probabilidad de que salte al de al
# lado (a filo_salta_radio). CHISPA QUE SALTA (Fulgurante): cada golpe salta a otro enemigo (a filo_salta_radio) con esta
# parte del rayo del filo. CORRIENTE (Torrente): cada golpe empuja esto.
@export var filo_salta: float = 0.0
@export var filo_salta_radio: float = 45.0
@export var filo_chispa: float = 0.0
@export var filo_corriente: float = 0.0
# LO UNICO DE LA RAMA A. SANGRE QUE ARDE: cada golpe le quita al portador esta parte de su vida maxima (nunca por debajo de 1).
# PIES DE RAYO: el portador tiene Presteza mientras dura. FILO QUE CURA: le cura esta parte del agua que hace.
@export var filo_sangre: float = 0.0
@export var filo_presteza: bool = false
@export var filo_cura: float = 0.0
# ESCUDO DE AGUA: al ponerlo, un escudo de agua de esta parte de su vida maxima a cada portador.
@export var filo_escudo: float = 0.0
# (11/12) LOS FILOS EPICOS (memoria arboles-magia-filos-epicos; los lee scripts/ui/magia/nodos_filos_epicos.gd).
# FILO QUE ALUMBRA: cada golpe cura a los tuyos a filo_alumbra_radio del portador esta parte del daño (tope: 1 % de la vida
# maxima de cada uno). A LA VISTA: contra los Vulnerables, este % de mas del elemento del golpe. GOLPE EN LA OSCURIDAD: contra
# los Cegados, esta parte del golpe ademas como daño verdadero. SIN AVISAR: Sigilo al ponerlo y cada tantos golpes.
@export var filo_alumbra: float = 0.0
@export var filo_alumbra_radio: float = 60.0
@export var filo_a_la_vista: float = 0.0
@export var filo_verdadero: float = 0.0
@export var filo_sin_avisar: int = 0
# EL FINAL (cuando se agotan los usos): 1 PIRA FINAL (cada quemado que golpeo revienta), 2 DESCARGA FINAL (una cadena desde
# el ultimo), 3 ULTIMO GOLPE (uno de agua de mas). filo_final_mult = cuanto, sobre el daño de elemento de un golpe del filo.
# (11/12) 4 AMANECER (cura a los tuyos a 120 del ultimo portador filo_final_mult de su vida + lo de la Magia, como las curas),
# 5 NOCHE CERRADA (una carga de Miedo a cada Cegado que golpearon). SALTA UNA VEZ POR LANZAMIENTO (nodos_filos).
@export var filo_final: int = 0
@export var filo_final_mult: float = 0.0
# LOS CAMPOS (rama B): 1 BRASAS, 2 TORMENTA, 3 CHARCOS, 4 CLARIDAD, 5 SOMBRAS (scripts/ui/magia/campo_filo.gd). Donde apuntas, filo_campo_radio,
# filo_campo_turnos turnos tuyos.
@export var filo_campo: int = 0
@export var filo_campo_radio: float = 120.0   # (10/12, el jefe: "x2 de base")
@export var filo_campo_turnos: int = 2

# --- FORTALEZA (memoria arboles-magia-fortaleza; los lee scripts/ui/magia/nodos_fortaleza.gd) ---
# LA FUERZA que da (ataque +25 %); Mas fuerza la sube y buff_por_nivel le suma +1 % por nivel.
@export var fort_fuerza: float = 0.25
# DURA MAS: los turnos (0 = los del estado, 3).
@export var fort_turnos: int = 0
# A DISTANCIA: no sale de ti: les llega a los tuyos de alrededor del sitio que apuntas.
@export var fort_distancia: bool = false
# SIN MIEDO: les quita el Miedo y el Debil, y no les entran mientras dura.
@export var fort_sin_miedo: bool = false
# FURIA PROPIA: si te pilla a ti, ademas este tanto mas de daño magico.
@export var fort_furia: float = 0.0
# AGUANTE: al lanzarla, esta parte de su energia maxima a cada uno. Con el CAMPO: al ACABAR cada turno dentro, fort_aguante_campo.
@export var fort_aguante: float = 0.0
@export var fort_aguante_campo: float = 0.0
# CAMPO DE FUERZA: la fuerza se queda en el suelo los turnos del efecto; SOLO vale dentro (si sales, se pierde).
@export var fort_campo: bool = false
# (10/12, el jefe en bucle: "x2 de base"; "que no crezca tanto en el caso de campo") EL RADIO DEL CAMPO, aparte del circulo
# de la magia (que sigue llegando a los mismos): 120, y 150 con Circulo ancho (+25 %).
@export var fort_campo_radio: float = 120.0
# ORACION CORTA (el jefe 10/12: "quedaria bien para este tipo de magias de apoyo"; regla oracion-corta-buffs-duracion): los
# turnos x esto AL FINAL (redondeado: 3 -> 2, 4 -> 3).
@export var fort_turnos_mult: float = 1.0

# --- DEBILIDAD (memoria arboles-magia-debilidad; los lee scripts/ui/magia/nodos_debilidad.gd) ---
# LO QUE QUITA la Debil (ataque -20 %); Mas debil la sube, la Oracion corta la baja y buff_por_nivel le suma +1 % por nivel.
@export var deb_fuerza: float = 0.20
# DURA MAS: los turnos (0 = los del estado, 3); tambien los del campo.
@export var deb_turnos: int = 0
# DOBLE MALDICION: ademas Vulnerable (-20 % de defensa). LO QUE PIERDE, LO GANAS: quien pega a un maldito gana Fuerza robada.
@export var deb_vulnerable: bool = false
@export var deb_roba: bool = false
# QUITA MEJORAS: probabilidad de quitarle una de sus mejoras al caerle.
@export var deb_quita: float = 0.0
# EL CAMPO DE QUEBRANTO: el circulo se queda los turnos del efecto; los de dentro, -20 % de defensa (Vulnerable) y, con
# RECIBEN MAS, un deb_recibe mas de todo el daño. GOLPES QUE CARGAN: cada golpe a uno de dentro, una carga; con deb_cargas
# salen PUAS DEL SUELO a todos los de dentro, de deb_puas_dano de daño de magia (sube x1,4 por nivel, como las de daño).
@export var deb_campo: bool = false
# (10/12) EL RADIO DEL CAMPO de quebranto, aparte del circulo de la magia: 110, y 138 con Circulo ancho (+25 %).
@export var deb_campo_radio: float = 110.0
@export var deb_recibe: float = 0.0
@export var deb_cargas: int = 0
@export var deb_puas_dano: float = 0.0
# ORACION CORTA de la Debilidad (el jefe: "en vez de hacerlo mas debil reduce su duracion en un 33 %": con Dura mas 6 -> 4):
# los turnos se multiplican por esto AL FINAL (redondeado; 3 -> 2).
@export var deb_turnos_mult: float = 1.0
