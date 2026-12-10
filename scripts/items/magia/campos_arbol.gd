# ============================================================
#  LOS CAMPOS DEL ARBOL DE LAS MAGIAS (05/12; memorias arboles-magia-brasa/-descarga/-rocio): lo que cambian sus nodos y
#  la ficha no tenia. Es la clase base de spell_data.gd (que ya pasaba de 800 lineas): nadie de fuera la nombra, se usa
#  como SpellData. En la ficha valen "apagado"; los enciende un nodo (Mejoras) y los lee nodos_magia.gd en la pelea.
# ============================================================
extends "res://scripts/items/magia/campos_poco_comunes.gd"   # (10/12) los de las poco comunes

# --- COMUNES ---
# SALE DOS VECES (Chispa doble, Descarga doble, Rocio doble): probabilidad de que, al acabar, se lance otra vez gratis sobre
# el mismo sitio. La segunda no puede volver a salir doble.
@export var doble_prob: float = 0.0
# LA PROBABILIDAD DEL ESTADO PROPIO (Prende mas, Electriza mas facil, Empapa mas): la de su PRIMER efecto pasa a esta en los
# golpes del lanzamiento (no en los rebotes, que llevan la de la ficha). -1 = la de la ficha.
@export var prob_estado: float = -1.0
# PEGA MAS AL QUE YA LO TIENE (Avivar: quemados; Sobretension: electrizados): +este tanto por uno a los que lleven
# 'contra_estado' (StatusEffects.Id) al recibir el golpe.
@export var contra_estado: int = -1
@export var contra_estado_mult: float = 0.0

# --- LA CADENA (Descarga) ---
# ENSAÑARSE: los rebotes no saltan, vuelven todos al primero (y su daño lo sube el nodo con dano_rebote).
@export var ensanarse: bool = false
# VUELTA AL PRIMERO: al final de la cadena, estos rebotes de mas le caen al primero.
@export var vuelta_primero: int = 0
# MAS SALTOS: rebotes de mas que solo saltan a uno NUEVO (sin nadie nuevo a tiro, no salen).
@export var rebotes_nuevos: int = 0
# CADENA CRECIENTE: cada enemigo nuevo que toca la cadena recibe este tanto por uno mas que el anterior (los repetidos no
# crecen): el primero x1, el segundo x1,25, el tercero x1,5...
@export var cadena_crece: float = 0.0
# BUSCAR LO CARGADO: el salto prefiere a un electrizado que no haya recibido, hasta esta distancia (0 = no).
@export var busca_cargado: float = 0.0
# ESPASMO: el golpe a un electrizado le pone estas cargas de Aturdido (por la barra de control).
@export var espasmo: int = 0
# PARAISO DEL MAZON: el Electrizado que pone multiplica asi lo facil que es controlarlo (la ficha: x1,5 = -0,33 de
# resistencia; x2 = -0,5). 0 = el de la ficha.
@export var electrizado_mult: float = 0.0
# DESCARGA A TIERRA: el ultimo golpe de la cadena electriza con esta probabilidad a los que tenga pegados (a_tierra_radio px).
@export var a_tierra_prob: float = 0.0
@export var a_tierra_radio: float = 45.0

# --- EL FUEGO (Brasa) ---
# RACHA POR QUEMADOS: +este tanto por uno por cada enemigo QUEMADO dentro de la forma al lanzarla, hasta racha_tope.
@export var racha_quemados: float = 0.0
@export var racha_tope: float = 0.0
# CHISPA DE MANA: +1 de mana por cada enemigo que quede quemado al acabar, hasta este tope (0 = no).
@export var mana_por_quemado: int = 0
# EL SUELO QUE ARDE: el suelo de la forma arde 1 turno; quien empiece su turno dentro recibe este tanto por uno del daño
# del hechizo y suelo_arde_prob de quemadura (0 = no).
@export var suelo_arde: float = 0.0
@export var suelo_arde_prob: float = 0.0

# --- EL AGUA (Rocio) ---
# MAREA QUE JUNTA: arrastra hacia la linea del centro de la ola a los tocados que sigan en pie, hasta esta distancia.
@export var junta_linea: float = 0.0
# BARRIDA HELADA: tras la ola, un viento de HIELO por la misma linea a este tanto por uno del daño; a los MOJADOS les pone
# barrida_congela cargas de Congelado (por su barra de control).
@export var barrida: float = 0.0
@export var barrida_congela: int = 0
# ESCARCHA: a los que no queden mojados, esta probabilidad de Frio.
@export var escarcha_prob: float = 0.0
# LAS FRASES QUE PONE UN NODO (la Barrida): alargan el recitado pero no suben la probabilidad de los estados.
@export var frases_nodo: int = 0

# --- LA LUZ QUE CURA (Vendaje de luz) ---
# PRIMEROS AUXILIOS: +este tanto por uno de cura si te curas a ti.
@export var cura_propia: float = 0.0
# VENDA QUE SALTA: tras curar, cura a otro de los tuyos (el mas herido a cura_salto_dist o menos) a este tanto por uno.
@export var cura_salto: float = 0.0
@export var cura_salto_dist: float = 60.0
# CURA QUE DURA: al instante solo este tanto por uno; el resto llega con REGENERACION: cura_regen_pct de la cura entera en
# cada uno de cura_regen_turnos turnos.
@export var cura_inmediata: float = 1.0
@export var cura_regen_turnos: int = 0
@export var cura_regen_pct: float = 0.0
# AL LIMITE: si el curado tenia menos de cura_limite_vida de su vida, ademas Baluarte a este tanto por uno mientras dura la
# regeneracion (0 = no).
@export var cura_limite: float = 0.0
@export var cura_limite_vida: float = 0.30
# CIERRA LA HERIDA: le quita estos males (los de limpiar_debuffs).
@export var cura_quita_males: int = 0
# VENDA FIRME: le pone Fortaleza (la de la ficha) estos turnos.
@export var cura_fortaleza: int = 0
# LUZ QUE NO SE VE: la amenaza que da curar, multiplicada por esto.
@export var cura_amenaza: float = 1.0

# --- LA LUZ RESTAURADORA (cura en area; memoria arboles-magia-luz-restauradora) ---
# AMPARO: los turnos del Baluarte de cura_limite cuando no hay regeneracion (0 = los de la regeneracion, como el Vendaje).
@export var cura_limite_turnos: int = 0
# AL MAS HERIDO: el reparto no es a partes iguales; el peso de cada uno es 1 + esto x lo que le falta de vida (0..1).
@export var cura_reparto_herido: float = 0.0
# ORACION CORTA: toda la cura multiplicada por esto (una frase menos, cura algo menos).
@export var cura_mult_nodo: float = 1.0
# LUZ QUE SE QUEDA: el circulo se queda estos turnos; quien de los tuyos EMPIECE su turno dentro recibe cura_queda_pct de lo
# que le curo la Luz (con cura_inmediata al instante).
@export var cura_queda_turnos: int = 0
@export var cura_queda_pct: float = 0.0
# ESCUDO DE LUZ: lo que sobra de la cura se queda como escudo, hasta este tanto por uno de su vida maxima (0 = no).
@export var cura_escudo_tope: float = 0.0
# DESLUMBRA: probabilidad de Ceguera a cada ENEMIGO dentro del circulo (con su resistencia).
@export var ciega_prob: float = 0.0

# --- PULSO MENOR (06/12; memoria arboles-magia-pulso-menor; los lee scripts/ui/magia/nodos_pulso.gd) ---
# ATRAVIESA: el proyectil sigue tras el primero; lo que hace a cada uno de detras, por orden ([0.6, 0.35] = 2.º y 3.º).
@export var atraviesa: Array = []
# REBOTE: el salto de la cadena (rebotes/forma_cadena/dano_rebote) nunca vuelve al mismo: si no hay otro, no salta.
@export var rebote_a_otro: bool = false
# MARTILLEO: cada Pulso seguido al MISMO enemigo pega este tanto mas, hasta el tope. Se pierde al cambiar de enemigo o
# al pasar un turno tuyo sin darle.
@export var martilleo_paso: float = 0.0
@export var martilleo_tope: float = 0.0
# EMPUJON: con forma_tiron (negativo = lo aparta); si la pared o el borde lo paran antes de acabar, pega este tanto mas.
@export var pared_mult: float = 0.0
# DISIPAR: probabilidad de quitarle al enemigo una de sus mejoras (nunca las pasivas: StatusEffects.se_puede_disipar).
@export var disipa_prob: float = 0.0
# ATURDE: probabilidad de que el golpe prenda el Aturdido (mete sus cargas en la barra, no aturde directo).
@export var aturde_prob: float = 0.0
# SELLO ARCANO: el Pulso le dibuja al enemigo una corona de runas; cada golpe que reciba (de lo que sea, de cualquiera) le
# pone una; con sello_marcas el siguiente golpe la hace estallar: sello_mult del daño del Pulso a todos a sello_radio.
@export var sello_marcas: int = 0
@export var sello_mult: float = 0.0
@export var sello_radio: float = 0.0
