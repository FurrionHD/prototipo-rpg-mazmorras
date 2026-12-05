# ============================================================
#  LOS CAMPOS DEL ARBOL DE LAS MAGIAS (05/12; memorias arboles-magia-brasa/-descarga/-rocio): lo que cambian sus nodos y
#  la ficha no tenia. Es la clase base de spell_data.gd (que ya pasaba de 800 lineas): nadie de fuera la nombra, se usa
#  como SpellData. En la ficha valen "apagado"; los enciende un nodo (Mejoras) y los lee nodos_magia.gd en la pelea.
# ============================================================
extends Resource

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
