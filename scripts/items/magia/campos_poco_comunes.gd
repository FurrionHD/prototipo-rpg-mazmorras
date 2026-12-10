# ============================================================
#  LOS CAMPOS DEL ARBOL DE LAS MAGIAS POCO COMUNES (10/12; memorias arboles-magia-andanada/-pulso-arcano/-rayo/-torrente):
#  lo que cambian sus nodos y la ficha no tenia. Es la base de campos_arbol.gd (y este, de spell_data.gd): nadie de fuera
#  la nombra, se usa como SpellData. En la ficha valen "apagado"; los enciende un nodo (Mejoras) y los leen en la pelea
#  scripts/ui/magia/nodos_poco_comunes.gd y scripts/ui/magia/suelo_magia.gd.
# ============================================================
extends "res://scripts/items/magia/campos_raras.gd"   # (10/12) los de las raras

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

# --- EL PULSO ARCANO ---
# LOS ORBES QUE SE VEN (Helice cerrada 1, Tercer orbe 3; 0 = los 2 de siempre). El daño y los golpes van en hits/dano_base.
@export var orbes: int = 0
# HELICE ABIERTA: cada orbe va por su carril, a esta distancia a cada lado de la linea: cada uno al primero del suyo (si
# son dos distintos, la mitad a cada uno). 0 = los dos al mismo.
@export var helice_carril: float = 0.0
# ECO: cada impacto a uno al que ya le ha dado otro de este lanzamiento pega este tanto mas.
@export var eco: float = 0.0
# GRIETA ARCANA: al que golpea, la defensa magica le baja este tanto por uno durante grieta_turnos turnos suyos, para los
# hechizos de cualquiera de los tuyos.
@export var grieta: float = 0.0
@export var grieta_turnos: int = 0
# CONTRA LO GRANDE: este tanto mas a jefes y mutantes.
@export var contra_grande: float = 0.0
# SILENCIO: probabilidad de Silencio (un turno sin sus magias).
@export var silencio_prob: float = 0.0

# --- EL RAYO ---
# CIELO PARTIDO: en el primer salto la cadena se parte en dos puntas, que saltan por turnos (los rebotes se reparten).
@export var cielo_partido: bool = false
# IMPACTO ANCHO: a que distancia de su cuerpo salpica lo que cae en un punto (0 = la de siempre, combat_tactico.SALPICON_MIN).
@export var salpicon_radio: float = 0.0
# EL AGUA CONDUCE: de un mojado a otro mojado la cadena salta hasta aqui (0 = como siempre).
@export var cadena_mojado: float = 0.0
# TRUENO QUE ATURDE: probabilidad de prender el Aturdido en el primero (una vez por lanzamiento; va por su barra).
@export var trueno_aturde: float = 0.0
# RAYO QUE ESPERA: si cae donde no hay nadie no se pierde: cae al empezar tu turno siguiente sobre el que este alli.
@export var espera: bool = false

# --- EL TORRENTE ---
# DERRIBA: cargas de Derribado (por su barra de control) a cada uno que pilla, una vez por lanzamiento.
@export var derriba: int = 0
# OLA QUE TE LLEVA: tras soltarlo, avanzas esto con la ola (hacia donde va).
@export var te_lleva: float = 0.0
# RESACA: cuando el empujon acaba, la ola vuelve y arrastra esto hacia ti a los que empujo.
@export var resaca: float = 0.0
