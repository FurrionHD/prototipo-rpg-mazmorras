# ============================================================
#  LOS CAMPOS DEL ARBOL DE LAS MAGIAS POCO COMUNES (10/12; memorias arboles-magia-andanada/-pulso-arcano/-rayo/-torrente):
#  lo que cambian sus nodos y la ficha no tenia. Es la base de campos_arbol.gd (y este, de spell_data.gd): nadie de fuera
#  la nombra, se usa como SpellData. En la ficha valen "apagado"; los enciende un nodo (Mejoras) y los leen en la pelea
#  scripts/ui/magia/nodos_poco_comunes.gd y scripts/ui/magia/suelo_magia.gd.
# ============================================================
extends Resource

# --- LA ANDANADA ---
# REVENTON: el radio al que revienta cada bola (0 = el de siempre, MagiaAire.R_REVIENTA).
@export var reventon: float = 0.0
# SECAR: ademas de pegar mas al que lleva 'contra_estado' (campos_arbol), se lo quita.
@export var quita_contra: bool = false
# BOLA REZAGADA: cuantas de las bolas no caen ahora sino al empezar tu turno siguiente, sobre donde este entonces el objetivo.
@export var rezagadas: int = 0

# --- EL SUELO QUE SE QUEDA (Suelo en llamas, Charcos, Aire cargado) ---
# Donde cae (cada bola, la ola, el rayo) el suelo se queda 'suelo_turnos' turnos tuyos; al enemigo que EMPIECE su turno
# dentro: suelo_dano del daño del hechizo y suelo_prob de 'suelo_estado' (StatusEffects.Id; -1 = ninguno).
@export var suelo_turnos: int = 0
@export var suelo_estado: int = -1
@export var suelo_prob: float = 0.0
@export var suelo_dano: float = 0.0
