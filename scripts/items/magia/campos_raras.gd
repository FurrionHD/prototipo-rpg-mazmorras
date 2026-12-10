# ============================================================
#  LOS CAMPOS DEL ARBOL DE LAS MAGIAS RARAS (10/12; memorias arboles-magia-filos/-fortaleza/-debilidad): lo que cambian sus
#  nodos y la ficha no tenia. Es la base de campos_poco_comunes.gd (y este, de campos_arbol.gd y spell_data.gd): nadie de
#  fuera la nombra, se usa como SpellData. En la ficha valen "apagado"; los enciende un nodo (Mejoras) y los leen en la pelea
#  scripts/ui/magia/nodos_filos.gd y los suyos.
# ============================================================
extends Resource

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
# EL FINAL (cuando se agotan los usos): 1 PIRA FINAL (cada quemado que golpeo revienta), 2 DESCARGA FINAL (una cadena desde
# el ultimo), 3 ULTIMO GOLPE (uno de agua de mas). filo_final_mult = cuanto, sobre el daño de elemento de un golpe del filo.
@export var filo_final: int = 0
@export var filo_final_mult: float = 0.0
# LOS CAMPOS (rama B): 1 BRASAS, 2 TORMENTA, 3 CHARCOS (scripts/ui/magia/campo_filo.gd). Donde apuntas, filo_campo_radio,
# filo_campo_turnos turnos tuyos.
@export var filo_campo: int = 0
@export var filo_campo_radio: float = 60.0
@export var filo_campo_turnos: int = 2
