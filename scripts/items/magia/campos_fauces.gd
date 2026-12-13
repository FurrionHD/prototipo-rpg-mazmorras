# ============================================================
#  LOS CAMPOS DEL ARBOL DE FAUCES DEL VACIO (13/12; memoria arboles-magia-eclipse): lo que cambian sus nodos y la ficha no
#  tenia. Es la base de campos_epicas.gd (la cadena acaba en spell_data.gd): nadie de fuera la nombra, se usa como SpellData.
#  En la ficha valen "apagado"; los enciende un nodo (Mejoras) y los lee scripts/ui/magia/nodos_fauces.gd. Arrastrar al
#  agujero tira con junta_linea (campos_arbol.gd) y Las grietas no se cierran es el suelo de siempre (suelo_turnos, suelo_dano).
# ============================================================
extends "res://scripts/items/magia/campos_heraldo.gd"

# --- A LA BESTIA ---
@export var devorar: int = 0                # DEVORAR: estados buenos que la grieta del suelo se traga a cada uno de dentro...
@export var devorar_pct: float = 0.15       # ...y lo que aumenta el daño del mordisco a ese por cada uno tragado
@export var arrastra_derribo: int = 0       # ARRASTRAR AL AGUJERO: cargas a la barra de Derribado de cada mordido
@export var traga_mana: float = 0.0         # LO QUE SE TRAGA, ALIMENTA: parte del maná gastado que devuelve cada muerto...
@export var traga_mana_tope: float = 0.40   # ...hasta esto del maná gastado por lanzamiento
@export var bestia_ignora: float = 0.0      # BESTIA ENTERA: parte de la Defensa mágica que ignora el mordisco...
@export var bestia_verdadero: float = 0.0   # ...y parte de su daño que va como daño verdadero (sin defensa)
@export var rugido_cargas: int = 0          # RUGIDO DEL VACIO: cargas a la barra de Miedo de cada mordido...
@export var rugido_prob: float = 0.50       # ...con esta probabilidad base

# --- B LOS ENGENDROS ---
@export var engendros: int = 0              # ENGENDROS: mordiscos repartidos (en vez de un mordisco a cada uno)
@export var olfato: bool = false            # OLFATO: los mordiscos van primero a los que tienen menos vida
@export var hambre: bool = false            # HAMBRE: el que muere dentro suelta un gusanito que muerde a otro de dentro
@export var manada: float = 0.0             # MANADA: +esto por cada mordisco de antes al mismo, en este lanzamiento...
@export var manada_tope: float = 0.30       # ...hasta esto

# --- NV5 COMUN ---
@export var roe_prob: float = 0.0           # VACIO QUE ROE: probabilidad base de dejar Roído a cada mordido...
@export var roe_turnos: int = 3             # ...durante estos turnos
