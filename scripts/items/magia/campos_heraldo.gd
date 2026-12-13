# ============================================================
#  LOS CAMPOS DEL ARBOL DE HERALDO DEL VACIO (13/12; memoria arboles-magia-manto-vacio): lo que cambian sus nodos y la ficha
#  no tenia. Base de campos_fauces.gd (la cadena acaba en spell_data.gd): nadie de fuera la nombra, se usa como SpellData. En
#  la ficha valen "apagado"; los enciende un nodo (Mejoras) y los lee scripts/ui/magia/nodos_heraldo.gd.
# ============================================================
extends Resource

@export var heraldo: bool = false             # ES EL HERALDO DEL VACIO: corona y capa en vez del aura, y la herida de lo suyo

# --- A UN SOLO HERALDO ---
@export var heraldo_arranca: float = 0.0      # LO ARRANCADO ES TUYO: la vida máxima que le quita es un escudo suyo, hasta esta parte de la suya
@export var heraldo_ensana: float = 0.0       # ENSAÑARSE: lo que aumenta la herida de cada golpe seguido al mismo enemigo...
@export var heraldo_ensana_tope: float = 1.0  # ...hasta esto de más

# --- B EL SEQUITO ---
@export var heraldo_grieta: int = 0           # LA GRIETA CRECE: cada cuantos golpes de los portadores muerde un gusano...
@export var heraldo_grieta_mult: float = 1.0  # ...por esta parte del Ataque mágico del lanzador
@export var heraldo_atras: float = 0.0        # NADIE SE QUEDA ATRAS: la herida del que muere es cura del que peor está, hasta esta parte de su vida máxima

# --- NV5 COMUN ---
@export var heraldo_escudo: float = 0.0       # ESCUDO DEL VACIO: parte de su vida máxima; lo que para, hiere al que pega
@export var heraldo_esquirlas: int = 0        # EL HERALDO DESPIERTA: ataques que tarda en cerrar la corona...
@export var heraldo_despierto: int = 2        # ...y los que dura despierto...
@export var heraldo_despierto_mult: float = 2.0   # ...con el daño de Vacío por esto
@export var heraldo_traga: float = 0.0        # SE LO TRAGA: muere el que queda por debajo de su herida, hasta esta parte de su vida máxima
