# ============================================================
#  LOS CAMPOS DEL ARBOL DE LAS MAGIAS EPICAS (11/12; memoria arboles-magia-mar-de-brasas): lo que cambian sus nodos y la
#  ficha no tenia. Es la base de campos_raras.gd (y esta cadena acaba en spell_data.gd): nadie de fuera la nombra, se usa
#  como SpellData. En la ficha valen "apagado"; los enciende un nodo (Mejoras) y los lee scripts/ui/magia/nodos_mar_brasas.gd
#  (y Geiser, ademas, hechizos_mapa.reparto_hechizo).
# ============================================================
extends Resource

# --- MAR DE BRASAS ---
# GEISER: al mas cercano de dentro de la franja (el primero del reparto) le sale ademas un chorro: su golpe x(1 + esto).
@export var geiser: float = 0.0
# CENIZA: probabilidad de dejar Cegado a cada uno que pilla.
@export var ceniza: float = 0.0
# SIN SITIO DONDE PISAR: los que pilla no esquivan nada hasta que les llega su turno (la meta sin_esquiva del Suelo traicionero).
@export var sin_pisar: bool = false
# SEGUNDA OLA: al empezar tu turno siguiente la franja vuelve a romper donde la tiraste, con este multiplicador (0 = no).
@export var segunda_ola: float = 0.0

# --- VENABLO DE TORMENTA (memoria arboles-magia-venablo; los lee scripts/ui/magia/nodos_venablo.gd) ---
# REMATE: este tanto mas a los que esten por debajo del 30 % de su vida.
@export var remate: float = 0.0
# CARGA DE ATURDIDO: cargas de Aturdido (por su barra) por cada lanza que entra.
@export var carga_aturde: int = 0
# PARARRAYOS: las lanzas de despues de la primera pegan este tanto mas al que este Electrizado.
@export var pararrayos: float = 0.0
# LANZA CLAVADA: la ultima se queda clavada un turno: al empezar el suyo, chispa de rayo (este tanto de una lanza) a los pegados.
@export var lanza_clavada: float = 0.0
# TRUENO FINAL: si todas las lanzas aciertan al mismo, trueno chico alrededor de el (este tanto de una lanza a todos los de dentro).
@export var trueno_final: float = 0.0
# LANZA DEL CIELO (la Oracion larga): caen del cielo sobre el que elijas, a cualquier distancia. Con Atraviesa, la segunda parte
# va al de al lado mas cercano (no hay "de detras").
@export var lanza_cielo: bool = false
