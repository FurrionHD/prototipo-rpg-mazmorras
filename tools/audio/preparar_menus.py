# ============================================================
#  preparar_menus.py -- LOS SONIDOS DE LOS MENUS (15/12)
#    python tools/audio/preparar_menus.py [carpeta]     con carpeta, las deja ahi para escucharlas y no toca el juego
#
#  Originales:  material/sonidos de los menus/ui_<clave>/*.wav   (no van en git)
#               material/sonidos del inventario/inv_<clave>/*.wav
#  Salen a:     audio/ui/ui_<clave>_v1.wav, _v2...               (los del inventario, ui_inv_<clave>)
#
#  Aparte de preparar_sonidos.py a proposito: aquel iguala TODO audio/sfx al nivel de un golpe, y un
#  boton que se pulsa mil veces tiene que ir muy por debajo de eso.
# ============================================================
import glob
import os
import subprocess
import sys
import wave

import numpy as np

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MATERIAL = os.path.join(RAIZ, "material")
DESTINO = sys.argv[1] if len(sys.argv) > 1 else os.path.join(RAIZ, "audio", "ui")
FR = 48000

# BAJAR LA ESCALERA: cada original trae UNA pisada en piedra (nombre, cuando empieza). Se ponen en fila a paso de grupo,
# no de desfile, y cada una mas lejos que la anterior: mas floja y con menos agudos.
PISADAS = [("#1-1797497612813", 0.0), ("#1-1797497638726", 0.035), ("#2-1797497612813", 0.07), ("#2-1797497638726", 0.0),
	("#3-1797497612813", 0.115), ("#3-1797497638727", 0.07), ("#4-1797497612814", 0.0), ("#4-1797497638727", 0.07)]
COMPAS = [0.27, 0.12, 0.25, 0.22, 0.14, 0.28, 0.21, 0.16, 0.27, 0.23]


def bajada(orden):
	res = []
	for k, i in enumerate(orden):
		nombre, desde = PISADAS[i]
		largo = 0.5
		res.append((nombre, desde, desde + largo, COMPAS[k] - largo if k < len(orden) - 1 else 0, -1.7 * k, 70,
			6000.0 * 0.82 ** k, 1.0 + 0.03 * ((i * 5) % 3 - 1)))
	return res


def salida(orden):
	"""Lo contrario de bajada(): vienen de lejos y acaban aqui al lado (llegar a un piso o a la plaza)."""
	res, n = [], len(orden) - 1
	for k, i in enumerate(orden):
		nombre, desde = PISADAS[i]
		largo, lejos = 0.5, max(0, 4 - k)
		res.append((nombre, desde, desde + largo, COMPAS[k] - largo if k < n else 0, -2.6 * lejos - 0.8 * max(0, k - 4), 70,
			6000.0 * 0.75 ** lejos, 1.0 + 0.03 * ((i * 5) % 3 - 1)))
	return res


# nivel:  dB del trozo mas fuerte (50 ms, sin los graves que no se oyen). Es LA MEZCLA.
# antes:  si esta, cuantos segundos se dejan por delante del golpe (lo demas se recorta: responde antes).
# agudos: Hz donde se empiezan a suavizar los agudos.
# tono:   menos de 1 = mas grave (y un pelin mas lento).
# previo: dB que se le suben a lo que suena ANTES del golpe (las paginas de cerrar, que no se oian).
# montaje: una version por linea, hecha de trozos: (trozo del nombre, desde, hasta, silencio detras, dB
#          (silencio negativo = el siguiente entra antes de que acabe este)
#          y, si hace falta, los Hz por debajo de los que se quitan graves y por encima de los que se quitan agudos; y el tono).
# de:     usa los originales de esa otra clave.
# tambien: otra carpeta (o una lista) de originales de la que coger trozos para el montaje.
# cola:   segundos de desvanecido al final (lo normal es COLA_S); ademas no recorta lo que se apaga despacio.
# junta:  0..1, cuanto se acercan lo flojo y lo fuerte antes del golpe (como mucho, +14 dB a lo flojo).
# ritmo:  mas de 1 = el sonido entero en menos tiempo, sin cambiarle el tono (con ffmpeg).
# sala:   dB de un eco corto de habitacion, para lo que termina demasiado seco.
# hasta:  segundos como mucho; lo demas se corta (con el desvanecido de cola).
# reves:  True = la toma entera al reves.
# fuera:  trozos de nombre de las tomas que NO entran.
CLAVES = {
	"abrir": {"nivel": -24},
	"cerrar": {"nivel": -22, "previo": 12, "fuera": ["1797325159033", "1797325138825"]},
	"pulsar": {"nivel": -25},
	"pestana": {"nivel": -27, "antes": 0.07},
	"confirmar": {"nivel": -20},
	"no": {"nivel": -21},
	"interruptor": {"nivel": -31, "antes": 0.02, "agudos": 4500},
	"aviso": {"nivel": -23, "fuera": ["1797325974522"]},
	# --- la pantalla del inventario
	"inv_abrir": {"nivel": -24},
	"inv_cerrar": {"nivel": -25, "previo": 18},   # el golpe iba 30 dB por encima del roce
	# Corcho y dos tragos, de tomas distintas: pedido todo junto salia un rasquido.
	"inv_beber": {"nivel": -22, "montaje": [
		[("pulled__#1", 0.0, 0.28, 0.28, 4, 170), ("dri_#1", 0.10, 0.48, 0.09, 0), ("dri_#1", 1.20, 1.56, 0, 0)],
		[("pulled__#4", 0.0, 0.25, 0.28, 4, 170), ("dri_#2", 0.07, 0.40, 0.09, 0), ("dri_#2", 0.82, 1.10, 0, 0)],
	]},
	# Un mordisco y dos masticadas (trozos de otras tomas, flojos y sin agudos: con la boca cerrada).
	"inv_comer": {"nivel": -24, "agudos": 2200, "tono": 0.86, "montaje": [
		[("one__#1", 0.24, 0.74, 0.16, 0), ("one__#3", 0.42, 0.74, 0.14, -5, 45, 1600), ("one__#2", 0.44, 0.72, 0, -7, 45, 1600)],
		[("one__#3", 0.34, 0.80, 0.16, 0), ("one__#1", 0.48, 0.76, 0.14, -5, 45, 1600), ("one__#4", 0.52, 0.80, 0, -7, 45, 1600)],
		[("one__#2", 0.24, 0.68, 0.16, 0), ("one__#4", 0.26, 0.54, 0.14, -5, 45, 1600), ("one__#3", 0.52, 0.82, 0, -7, 45, 1600)],
	]},
	# El libro que se abre, una rafaga de paginas (las de las pestañas, que son las que se oyen) y la magia que sale.
	"inv_leer": {"nivel": -24, "cola": 0.6, "tambien": "sonidos de los menus/ui_pestana", "montaje": [
		[("#1-1797328573088", 0.10, 0.90, -0.22, -5), ("#1-1797325215635", 0.17, 0.35, -0.07, -3),
			("#2-1797325215636", 0.12, 0.30, -0.08, -1), ("#4-1797325232940", 0.12, 0.30, -0.08, 0),
			("#3-1797325215636", 0.12, 0.30, -0.07, 0), ("#2-1797325232939", 0.12, 0.32, -0.04, 1),
			("#3-1797325232940", 0.20, 0.44, -0.40, 2), ("shimm_#2", 0.06, 1.48, 0, 0, 45, 5000)],
		[("#4-1797328599388", 0.10, 0.86, -0.22, -5), ("#4-1797325232940", 0.12, 0.30, -0.08, -3),
			("#3-1797325232940", 0.22, 0.40, -0.07, -1), ("#2-1797325232939", 0.12, 0.30, -0.08, 0),
			("#2-1797325215636", 0.12, 0.30, -0.07, 0), ("#3-1797325215636", 0.12, 0.32, -0.03, 1),
			("#1-1797325215635", 0.15, 0.42, -0.42, 2), ("shimm_#4", 0.06, 1.48, 0, -2, 45, 2500)],
	]},
	# APRENDER UNA HABILIDAD (18/12): sin bajar nada. Una sola pagina (de la pestaña) y el brillo de leer, un pelin mas agudo;
	# sin el libro que se abre ni la rafaga, para que no sea leer un grimorio.
	"habilidad_aprender": {"nivel": -24, "cola": 0.5, "de": "inv_leer", "tambien": "sonidos de los menus/ui_pestana", "montaje": [
		[("#2-1797325232939", 0.12, 0.34, -0.12, 0), ("shimm_#2", 0.06, 1.20, 0, -1, 45, 6000, 1.06)],
		[("#3-1797325215636", 0.12, 0.34, -0.12, 0), ("shimm_#4", 0.06, 1.20, 0, -1, 45, 6000, 1.06)],
	]},
	"inv_arma": {"nivel": -22, "junta": 0.5, "cola": 0.3},   # el cuero del agarre iba 30 dB por debajo del golpe
	"inv_pesada": {"nivel": -22, "junta": 0.35, "cola": 0.3},
	"inv_ligera": {"nivel": -24, "junta": 0.4, "cola": 0.25},
	"inv_quitar": {"nivel": -25, "junta": 0.3, "cola": 0.25},
	# Quitarse placas: el mismo cuero que se afloja y UNA placa que se deja, sorda y mas grave que al ponersela.
	"inv_quitar_pesada": {"nivel": -24, "cola": 0.3, "tono": 0.9, "de": "inv_quitar",
		"tambien": "sonidos del inventario/inv_pesada", "montaje": [
		[("#1-1797329388611", 0.10, 0.74, -0.14, -3), ("on__#2", 0.44, 1.0, 0, 0, 45, 1800)],
		[("#3-1797329388612", 0.10, 0.68, -0.14, -3), ("on__#3", 0.38, 1.0, 0, 0, 45, 1800)],
	]},
	# Objetos sueltos que se van colocando: frasco, caja, monedas y la hebilla que cierra. Pedirlos juntos en un
	# solo audio daba un revoltijo. Las monedas, mas graves: venian en 11.000 Hz.
	"inv_ordenar": {"nivel": -23, "cola": 0.45, "sala": -15, "montaje": [
		[("#3-1797330557536", 0.20, 0.44, 0.06, -3), ("#1-1797330209234", 0.12, 0.30, 0.09, 0),
			("#1-1797330594064", 0.22, 0.54, 0.02, -6, 45, 5000, 0.7), ("#4-1797330238246", 0.15, 0.80, 0, -6)],
		[("#2-1797330180151", 0.39, 0.53, 0.09, 0), ("#2-1797330572025", 0.01, 0.26, 0.06, -3),
			("#2-1797330615031", 0.29, 0.60, 0.02, -6, 45, 5000, 0.7), ("#3-1797330238246", 0.35, 0.95, 0, -6)],
		[("#3-1797330572026", 0.24, 0.50, 0.06, -3), ("#4-1797330192773", 0.43, 0.58, 0.09, 0),
			("#3-1797330644190", 0.25, 0.56, 0.02, -6, 45, 5000, 0.7), ("#1-1797330238244", 0.15, 0.80, 0, -6)],
	]},
	"inv_seleccionar": {"nivel": -29, "antes": 0.08},   # tocar un objeto para ver su ficha: el que mas se repite
	# --- la tienda (las monedas venian en 7.000-11.000 Hz: se bajan para que pesen como oro)
	"tienda_comprar": {"nivel": -24, "cola": 0.3, "tono": 0.75, "agudos": 4500, "ritmo": 1.5},
	"tienda_vender": {"nivel": -24, "cola": 0.3, "tono": 0.7, "agudos": 4500, "ritmo": 1.4},
	# --- los talleres
	"taller_forjar": {"nivel": -22, "cola": 0.25},
	# EL METAL QUE CAE Y EL LINGOTE QUE SALE, en un solo sonido.
	"taller_fundir": {"nivel": -25, "cola": 0.2, "tambien": ["sonidos de los talleres/taller_lingote"], "montaje": [
		[("p_#1-1797332331015", 0.08, 1.00, -0.12, -3), ("down__#2-1797333056841", 0.12, 0.70, 0, 2)],
		[("p_#2-1797332331016", 0.10, 1.00, -0.12, -3), ("down__#2-1797333074248", 0.06, 0.60, 0, 2)],
		[("p_#4-1797332351248", 0.10, 1.00, -0.12, -3), ("down__#3-1797333074248", 0.10, 0.65, 0, 2)],
	]},
	# MEJORAR: el trabajo segun la pieza y, al final, el mismo brillo en todas (el nucleo que se mete).
	"taller_mejorar": {"nivel": -25, "cola": 0.4, "agudos": 7000, "tambien": ["sonidos del inventario/inv_leer"], "montaje": [
		[("#1-1797332451777", 0.04, 0.62, -0.30, 0), ("shimm_#2", 0.10, 1.40, 0, 0, 200, 6000)], [("#1-1797332472436", 0.0, 0.55, -0.28, 0), ("shimm_#2", 0.10, 1.40, 0, 0, 200, 6000)],
		[("#2-1797332451777", 0.15, 0.80, -0.30, 0), ("shimm_#2", 0.10, 1.40, 0, 0, 200, 6000)], [("#4-1797332472438", 0.10, 0.75, -0.30, 0), ("shimm_#2", 0.10, 1.40, 0, 0, 200, 6000)],
	]},
	"taller_mejorar_madera": {"nivel": -26, "cola": 0.4, "tambien": ["sonidos del inventario/inv_leer"], "montaje": [
		[("fin_#1", 0.10, 1.00, -0.35, 0), ("shimm_#2", 0.10, 1.40, 0, 0, 200, 6000)], [("fin_#2", 0.10, 1.00, -0.35, 0), ("shimm_#2", 0.10, 1.40, 0, 0, 200, 6000)], [("fin_#3", 0.10, 1.00, -0.35, 0), ("shimm_#2", 0.10, 1.40, 0, 0, 200, 6000)],
	]},
	"taller_mejorar_arco": {"nivel": -24, "cola": 0.4, "de": "taller_mejorar_madera", "tambien": ["sonidos del inventario/inv_leer"], "montaje": [
		[("fin_#1", 0.30, 1.04, -0.02, -5), ("fin_#1", 1.06, 1.44, -0.28, 2), ("shimm_#2", 0.10, 1.40, 0, 0, 200, 6000)],
		[("fin_#2", 0.30, 1.04, -0.02, -5), ("fin_#2", 1.06, 1.44, -0.28, 2), ("shimm_#2", 0.10, 1.40, 0, 0, 200, 6000)],
	]},
	"taller_mejorar_metal": {"nivel": -25, "cola": 0.4, "de": "taller_forjar", "tambien": ["sonidos del inventario/inv_leer"], "montaje": [
		[("#1-1797331973536", 0.0, 0.60, -0.18, 0, 250, 8000, 1.12), ("#3-1797331991338", 0.0, 0.80, -0.30, 2, 250, 8000, 1.12), ("shimm_#2", 0.10, 1.40, 0, -3, 200, 6000)],
		[("#3-1797332022560", 0.0, 0.60, -0.18, 0, 250, 8000, 1.1), ("#4-1797332022560", 0.0, 0.80, -0.30, 2, 250, 8000, 1.1), ("shimm_#2", 0.10, 1.40, 0, -3, 200, 6000)],
	]},
	"taller_reparar": {"nivel": -25, "cola": 0.2},
	"taller_reparar_madera": {"nivel": -25, "cola": 0.2},
	"taller_carpintero": {"nivel": -25, "cola": 0.25},
	"taller_coser": {"nivel": -25, "cola": 0.25},
	# LOS GOLPES DE RAREZA de esos dos talleres, sueltos (anim_rareza.gd): el mazazo, mas grave que el martillito de reparar,
	# y el tiron que aprieta la costura.
	"taller_mazo": {"nivel": -23, "cola": 0.15, "antes": 0.02, "de": "taller_reparar_madera", "montaje": [
		[("#1-1797332717345", 0.50, 0.85, 0, 0, 60, 5000, 0.68)], [("#1-1797332717345", 0.90, 1.25, 0, 0, 60, 5000, 0.68)],
		[("#2-1797332738906", 0.45, 0.82, 0, 0, 60, 5000, 0.68)], [("#2-1797332738906", 0.93, 1.28, 0, 0, 60, 5000, 0.68)],
	]},
	"taller_cepillo": {"nivel": -25, "cola": 0.12, "montaje": [   # UNA pasada, sin el silencio de delante
		[("#1-1797336674038", 0.15, 0.74, 0, 0)], [("#2-1797336691095", 0.22, 0.78, 0, 0)],
	]},
	"taller_tiron": {"nivel": -23, "cola": 0.08, "antes": 0.02, "de": "taller_coser", "montaje": [
		[("#1-1797333303688", 1.24, 1.44, 0, 0, 90, 7000, 0.85)], [("#2-1797333303688", 1.24, 1.44, 0, 0, 90, 7000, 0.85)],
		[("#3-1797333303689", 1.24, 1.44, 0, 0, 90, 7000, 0.85)],
	]},
	# EL TRABAJO DE ANTES, corto y sin su final (anim_salida.gd: al acabar caen las piezas, con los taller_cae_*).
	"taller_prep_fundir": {"nivel": -25, "cola": 0.2, "hasta": 0.88, "de": "taller_fundir", "montaje": [
		[("p_#1-1797332331015", 0.08, 1.00, 0, 0)], [("p_#2-1797332331016", 0.10, 1.00, 0, 0)], [("p_#4-1797332351248", 0.10, 1.00, 0, 0)],
	]},
	"taller_prep_batir": {"nivel": -23, "cola": 0.25, "hasta": 0.88, "de": "taller_forjar"},
	"taller_prep_serrar": {"nivel": -25, "cola": 0.2, "hasta": 0.88, "de": "taller_carpintero"},
	"taller_prep_coser": {"nivel": -25, "cola": 0.2, "hasta": 0.88, "de": "taller_coser"},
	"taller_prep_cocinar": {"nivel": -25, "cola": 0.3, "hasta": 0.88, "de": "taller_cocinar"},
	"taller_prep_mezclar": {"nivel": -25, "cola": 0.2, "hasta": 0.88, "de": "taller_pocion"},
	# LO QUE SALE DE REFINAR, al posarse (anim_salida.gd): UN golpe suelto por pieza, sin nada del trabajo.
	"taller_cae_metal": {"nivel": -25, "cola": 0.12, "antes": 0.01, "de": "taller_lingote", "montaje": [
		[("down__#2-1797333056841", 0.14, 0.35, 0, 0)], [("down__#3-1797333074248", 0.13, 0.33, 0, 0)],
		[("down__#2-1797333056841", 0.35, 0.65, 0, 0)], [("down__#3-1797333074248", 0.32, 0.62, 0, 0)],
	]},
	"taller_cae_madera": {"nivel": -25, "cola": 0.1, "antes": 0.01, "tambien": "sonidos del inventario/inv_ordenar", "de": "taller_carpintero", "montaje": [
		[("#1-1797330209234", 0.14, 0.32, 0, 0, 60, 5000, 0.8)], [("#2-1797330180151", 0.38, 0.53, 0, 0, 60, 5000, 0.8)],
		[("#1-1797330209234", 0.44, 0.64, 0, 0, 60, 5000, 0.8)], [("#2-1797330180151", 0.53, 0.65, 0, 0, 60, 5000, 0.8)],
	]},
	"taller_cae_cuero": {"nivel": -25, "cola": 0.12, "antes": 0.03, "tambien": "sonidos del inventario/inv_ligera", "de": "taller_coser", "montaje": [
		[("#1-1797329262668", 0.38, 0.62, 0, 0, 60, 2500, 0.85)], [("#1-1797329330998", 0.44, 0.68, 0, 0, 60, 2500, 0.85)],
		[("#4-1797329331001", 0.49, 0.72, 0, 0, 60, 2500, 0.85)],
	]},
	"taller_cae_cristal": {"nivel": -26, "cola": 0.1, "antes": 0.01, "tambien": "sonidos del inventario/inv_ordenar", "de": "taller_pocion", "montaje": [
		[("#3-1797330557536", 0.08, 0.205, 0, 0)], [("#4-1797330572027", 0.08, 0.225, 0, 0)],
		[("#3-1797330557536", 0.205, 0.45, 0, 0)], [("#4-1797330572027", 0.235, 0.48, 0, 0)],
	]},
	# el plato: la misma madera sin bajarle el tono, mas ligera que un tablon
	"taller_cae_plato": {"nivel": -26, "cola": 0.1, "antes": 0.01, "tambien": "sonidos del inventario/inv_ordenar", "de": "taller_cocinar", "montaje": [
		[("#1-1797330209234", 0.14, 0.32, 0, 0, 60, 6000, 1.08)], [("#2-1797330180151", 0.38, 0.53, 0, 0, 60, 6000, 1.08)],
		[("#1-1797330209234", 0.44, 0.64, 0, 0, 60, 6000, 1.08)], [("#2-1797330180151", 0.53, 0.65, 0, 0, 60, 6000, 1.08)],
	]},
	"taller_cocinar": {"nivel": -25, "cola": 0.35},
	"taller_pocion": {"nivel": -25, "cola": 0.35},
	# Se graba la runa (una pasada de la piedra de afilar, mas grave y sin agudos: suena a cincel en piedra) y se enciende.
	# (18/12) LOS RASGOS de la animacion de activar un set (anim_runa.gd): solo el cincel de taller_runa, sin su brillo.
	"taller_runa_rasgo": {"nivel": -24, "cola": 0.08, "antes": 0.03, "hasta": 0.32, "de": "taller_mejorar", "montaje": [
		[("#1-1797332451777", 0.28, 0.66, 0, 0, 200, 3200, 0.75)], [("#1-1797332472436", 0.02, 0.33, 0, 0, 200, 3200, 0.75)],
		[("#4-1797332472438", 0.46, 0.84, 0, 0, 200, 3200, 0.75)],
	]},
	# El sello que se enciende: la carga arcana de taller_runa, sola. Y al desencantar, LA MISMA DEL REVES (se descarga).
	"taller_runa_magia": {"nivel": -24, "cola": 0.35, "de": "taller_runa", "montaje": [
		[("#1-1797333785541", 0.05, 1.30, 0, 0, 70)], [("#2-1797333765430", 0.0, 1.25, 0, 0, 70)],
		[("#3-1797333765431", 0.0, 1.25, 0, 0, 70)], [("#4-1797333785543", 0.05, 1.30, 0, 0, 70)],
	]},
	# (18/12) El fondo de la mesa de encantamiento: un colchon suave por debajo de todo lo demas.
	"taller_runa_fondo": {"nivel": -33, "cola": 0.8},
	"taller_runa_apagar": {"nivel": -25, "cola": 0.45, "reves": True, "de": "taller_runa", "montaje": [
		[("#1-1797333785541", 0.05, 1.30, 0, 0, 70, 0, 0.85)], [("#2-1797333765430", 0.0, 1.25, 0, 0, 70, 0, 0.85)],
	]},
	"taller_runa": {"nivel": -24, "cola": 0.45, "tambien": "sonidos de los talleres/taller_mejorar", "montaje": [
		[("#1-1797332451777", 0.05, 0.46, -0.14, -7, 200, 3200, 0.75), ("#1-1797333785541", 0.05, 1.48, 0, 0, 70)],
		[("#1-1797332472436", 0.02, 0.40, -0.12, -7, 200, 3200, 0.75), ("#2-1797333765430", 0.0, 1.48, 0, 0, 70)],
		[("#4-1797332472438", 0.18, 0.62, -0.12, -7, 200, 3200, 0.75), ("#3-1797333765431", 0.0, 1.48, 0, 0, 70)],
		[("#1-1797332451777", 0.05, 0.46, -0.14, -7, 200, 3200, 0.75), ("#4-1797333785543", 0.05, 1.48, 0, 0, 70)],
	]},
	"taller_arbol": {"nivel": -24, "cola": 0.45},   # desbloquear un nodo del arbol de habilidades
	"taller_temple": {"nivel": -25, "cola": 0.4},
	# EL FOGONAZO DE LAS MAS RARAS (anim_crear.gd): solo el golpe; la subida la pone el brillo de la meditacion.
	"taller_brillo_legendario": {"nivel": -20, "cola": 0.6, "antes": 0.11},
	# casi todo lo suyo esta por debajo de 200 Hz: se aligera el fondo para que un altavoz normal tambien lo oiga
	"taller_brillo_mitico": {"nivel": -18, "cola": 0.6, "antes": 0.11, "bajo": 110},
	# el coro: crece durante 1,2 s, asi que no lleva golpe; con sala, que se quede flotando al apagarse
	"taller_brillo_pristino": {"nivel": -19, "cola": 0.6, "sala": -5},
	# --- la casa (almacen, hucha y equipo)
	"casa_guardar": {"nivel": -24, "cola": 0.3},
	"casa_sacar": {"nivel": -24, "cola": 0.3},
	"hucha_meter": {"nivel": -24, "cola": 0.3},
	"hucha_sacar": {"nivel": -24, "cola": 0.3},
	"equipo_quedarse": {"nivel": -25, "cola": 0.3},
	# (18/12) EL ALTAR: la onda que cura al acercarse (altar_onda.gd) y actualizar el estado
	"altar_onda": {"nivel": -21, "cola": 0.5},
	"altar_estado": {"nivel": -22, "cola": 0.4},
	# (18/12) SUBIR DE NIVEL: la mezcla 7 de tools/audio/mezclar_subir_nivel.py (tambor + latidos + viento al final; estallido a 2,3 s)
	"altar_subir_nivel": {"nivel": -19, "cola": 0.8},
	"altar_runa": {"nivel": -22, "cola": 0.4},   # (18/12) una runa del circulo que se enciende (actualizar estado)
	"altar_barra_sube": {"nivel": -24, "cola": 0.2},   # (18/12) la de bajar AL REVES ("tal cual como el de bajar pero al reves")
	"altar_barra": {"nivel": -24, "cola": 0.3},   # (18/12) una basica que se vacia al subir: la toca barra_basica.sonar, solo las que bajan
	# DOS PISADAS al frente, la segunda mas firme. Cada original trae UNA sola pisada (tacon y punta).
	"equipo_unirse": {"nivel": -24, "cola": 0.2, "montaje": [
		[("Two_firm", 0.0, 0.32, 0.05, -3, 80, 0, 1.04), ("six_firm_leather_boo_#3", 0.0, 0.40, 0, 0, 80)],
		[("six_firm_leather_boo_#4", 0.01, 0.32, 0.06, -3, 80), ("Two_firm", 0.0, 0.40, 0, 0, 80)],
		[("six_firm_leather_boo_#3", 0.0, 0.32, 0.05, -3, 80, 0, 1.05), ("six_firm_leather_boo_#4", 0.01, 0.40, 0, 0, 80, 0, 0.97)],
	]},
	# --- mandar una expedicion (la animacion)
	"encargo_arrancar": {"nivel": -23, "cola": 0.2, "montaje": [   # el rasgon nada mas empezar: cae con el brazo
		[("#1-1797497399628", 0.39, 0.85, 0, 0)], [("#3-1797497399629", 0.12, 0.80, 0, 0)], [("#4-1797497379587", 0.12, 0.80, 0, 0)],
	]},
	"encargo_escalera": {"nivel": -24, "cola": 0.4, "sala": -13, "montaje": [bajada([0, 5, 3, 7, 1, 6, 2, 4, 0, 3]),
		bajada([6, 2, 1, 4, 3, 0, 5, 7, 6, 1])]},
	"escalera_salir": {"de": "encargo_escalera", "nivel": -25, "cola": 0.3, "sala": -13, "montaje": [salida([2, 7, 0, 5, 3, 6, 1, 4]),
		salida([4, 1, 6, 3, 7, 0, 2, 5])]},
	# EL SACO cae y, un quinto de segundo despues, LO DE DENTRO se vacia: mas grave que el original (sonaba agudo) y sin brillo.
	"encargo_recoger": {"nivel": -22, "cola": 0.35, "antes": 0.05, "montaje": [
		[("sack_#1", 0.09, 0.60, -0.30, 0), ("small_s_#2", 0.13, 0.80, 0, -6, 70, 1300, 0.62)],
		[("sack_#2", 0.14, 0.65, -0.30, 0), ("small_s_#3", 0.08, 0.80, 0, -6, 70, 1300, 0.66)],
		[("sack_#4", 0.14, 0.65, -0.30, 0), ("wooden__#3", 0.13, 0.75, 0, -6, 70, 1200, 0.58)],
	]},
	"encargo_sello": {"nivel": -21, "cola": 0.3, "fuera": ["A_wooden_hand"]},
}
# Donde estan los originales de cada familia (lo demas, en "sonidos de los menus").
CARPETAS = {"inv_": "sonidos del inventario", "habilidad_": "sonidos del inventario", "tienda_": "sonidos de la tienda", "taller_": "sonidos de los talleres",
	"casa_": "sonidos de la casa", "hucha_": "sonidos de la casa", "equipo_": "sonidos de la casa",
	"encargo_": "sonidos de los encargos", "escalera_": "sonidos de los encargos"}
UMBRAL_DB = -38.0    # respecto al pico: por debajo de esto es silencio
COLA_S = 0.06
PICO_TECHO = 0.8


def leer(ruta):
	with wave.open(ruta, "rb") as w:
		assert w.getsampwidth() == 2 and w.getframerate() == FR, ruta
		x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(float) / 32768.0
		return x.reshape(-1, w.getnchannels()).mean(axis=1)


def escribir(ruta, datos):
	"""Solo si cambia: el que este sonando en el reproductor esta bloqueado por Windows."""
	if os.path.exists(ruta):
		with wave.open(ruta, "rb") as w:
			if w.readframes(w.getnframes()) == datos:
				return
	with wave.open(ruta, "wb") as w:
		w.setnchannels(1)
		w.setsampwidth(2)
		w.setframerate(FR)
		w.writeframes(datos)


def filtrar(x, bajo=45.0, alto=0.0):
	"""Quita el retumbe que no se oye y, si se pide, suaviza los agudos."""
	n = len(x) + FR // 4
	f = np.fft.rfftfreq(n, 1.0 / FR)
	g = (f / bajo) ** 2 / np.sqrt(1.0 + (f / bajo) ** 4)
	if alto > 0:
		g = g / np.sqrt(1.0 + (f / alto) ** 2)
	return np.fft.irfft(np.fft.rfft(x, n) * g, n)[:len(x)]


def cambiar_tono(x, k):
	return np.interp(np.arange(0, len(x) - 1, k), np.arange(len(x)), x)


def acelerar(x, k):
	crudo = ["-f", "f32le", "-ar", str(FR), "-ac", "1"]
	r = subprocess.run(["ffmpeg", "-v", "error", *crudo, "-i", "-", "-af", "atempo=%g" % k, *crudo, "-"],
		input=x.astype("<f4").tobytes(), stdout=subprocess.PIPE, check=True)
	return np.frombuffer(r.stdout, "<f4").astype(float)


def ventanas(x, s):
	n = int(FR * s)
	return np.array([np.sqrt((x[i:i + n] ** 2).mean()) for i in range(0, max(1, len(x) - n + 1), n // 2)]), n // 2


def preparar(x, c):
	if "tono" in c:
		x = cambiar_tono(x, c["tono"])
	if "ritmo" in c:
		x = acelerar(x, c["ritmo"])
	x = filtrar(x, float(c.get("bajo", 45)), float(c.get("agudos", 0)))
	env, paso = ventanas(x, 0.01)
	golpe = int(env.argmax()) * paso
	if "previo" in c:
		# Sube las paginas y deja el golpe como estaba; la rampa acaba justo antes de el.
		g = np.ones(len(x))
		hasta = max(1, golpe - int(0.02 * FR))
		g[:hasta] = 10 ** (c["previo"] / 20.0)
		fin = min(len(x), golpe)
		g[hasta:fin] = np.linspace(g[0], 1.0, fin - hasta)
		x = x * g
		env, paso = ventanas(x, 0.01)
	if "sala" in c:
		# Ruido que se apaga en medio segundo: una habitacion pequeña con madera. Semilla fija = siempre sale igual.
		t = np.arange(int(0.5 * FR)) / FR
		eco = filtrar(np.random.default_rng(7).standard_normal(len(t)) * np.exp(-t * 11.0), 200.0, 2500.0)
		eco *= 10 ** (c["sala"] / 20.0) / np.sqrt((eco ** 2).sum())
		n = len(x) + len(eco)
		x = np.concatenate([x, np.zeros(len(eco))]) + np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(eco, n), n)
		env, paso = ventanas(x, 0.01)
	if "junta" in c:
		# Con ventana de 40 ms, centrada: no aplasta el arranque del golpe ni tiembla.
		n = int(0.04 * FR)
		suave = np.sqrt(np.convolve(x ** 2, np.hanning(n) / np.hanning(n).sum(), "same") + 1e-12)
		sube = np.minimum((suave.max() / suave) ** c["junta"], 10 ** (14 / 20.0))
		# El silencio de delante se queda en silencio, poco a poco; y DESPUES DEL GOLPE no se toca nada: subir la
		# cola la dejaba alta y luego caia en seco, como si el sonido se cortara.
		sube = 1.0 + (sube - 1.0) * np.clip((20 * np.log10(suave / suave.max()) + 60.0) / 15.0, 0.0, 1.0)
		sube[int(suave.argmax()):] = 1.0
		x = x * np.convolve(sube, np.ones(n) / n, "same")
		env, paso = ventanas(x, 0.01)
	vivo = np.nonzero(env > env.max() * 10 ** ((-60.0 if "cola" in c else UMBRAL_DB) / 20.0))[0]
	a = max(0, int(vivo[0]) * paso - int(0.005 * FR))
	b = min(len(x), int(vivo[-1]) * paso + int((0.01 + COLA_S) * FR))
	if "antes" in c:
		a = max(a, golpe - int(c["antes"] * FR))
	if "hasta" in c:
		b = min(b, a + int(c["hasta"] * FR))
	x = x[a:b].copy()
	entra, sale = int(0.004 * FR), min(len(x), int(c.get("cola", COLA_S) * FR))
	x[:entra] *= np.linspace(0, 1, entra)
	x[-sale:] *= np.linspace(1, 0, sale) ** 2
	# El nivel se mide sin lo que cae por debajo de 150 Hz: un altavoz normal no lo da.
	g = 10 ** (c["nivel"] / 20.0) / ventanas(filtrar(x, 150.0), 0.05)[0].max()
	return x * min(g, PICO_TECHO / abs(x).max()), golpe - a


def montar(partes, rutas):
	"""Pega los trozos, cada uno ya igualado con los demas."""
	fuera, pos = np.zeros(FR * 6), 0
	for nombre, desde, hasta, calla, db, *mas in partes:
		x = filtrar(leer(next(r for r in rutas if nombre in r)), *mas[:2])[int(desde * FR):int(hasta * FR)].copy()
		if len(mas) > 2:
			x = cambiar_tono(x, mas[2])
		entra, sale = int(0.003 * FR), int(0.04 * FR)
		x[:entra] *= np.linspace(0, 1, entra)
		x[-sale:] *= np.linspace(1, 0, sale)
		x *= 0.1 * 10 ** (db / 20.0) / ventanas(filtrar(x, 150.0), 0.05)[0].max()
		fuera[pos:pos + len(x)] += x
		final = pos + len(x)
		pos = final + int(calla * FR)
	return fuera[:final]


def main():
	os.makedirs(DESTINO, exist_ok=True)
	puestos = set()
	for clave, c in CLAVES.items():
		familia = next((f for f in CARPETAS if clave.startswith(f)), "")
		origen = os.path.join(CARPETAS[familia], c.get("de", clave)) if familia \
			else os.path.join("sonidos de los menus", "ui_" + clave)
		rutas = [r for r in sorted(glob.glob(os.path.join(MATERIAL, origen, "*.wav")))
				if not any(q in r for q in c.get("fuera", []))]
		if not rutas:
			print("  !! sin originales: ui_%s (se queda lo que hubiera)" % clave)
			puestos.update(glob.glob(os.path.join(DESTINO, "ui_%s_v*.wav" % clave)))
		trozos = rutas + [r for d in ([c["tambien"]] if isinstance(c.get("tambien"), str) else c.get("tambien", []))
			for r in sorted(glob.glob(os.path.join(MATERIAL, d, "*.wav")))]
		tomas = [montar(m, trozos) for m in c["montaje"]] if "montaje" in c and rutas else [leer(r) for r in rutas]
		if c.get("reves"):   # del reves: lo que se carga, se descarga
			tomas = [t[::-1].copy() for t in tomas]
		for i, toma in enumerate(tomas):
			x, golpe = preparar(toma, c)
			dest = os.path.join(DESTINO, "ui_%s_v%d.wav" % (clave, i + 1))
			escribir(dest, (x * 32767).astype("<i2").tobytes())
			puestos.add(dest)
			print("%-22s %.2f s  golpe a %.2f s  pico %5.1f dB  nivel %5.1f" % (os.path.basename(dest), len(x) / FR,
				golpe / FR, 20 * np.log10(abs(x).max()), 20 * np.log10(ventanas(filtrar(x, 150.0), 0.05)[0].max())))
	for viejo in set(glob.glob(os.path.join(DESTINO, "ui_*.wav"))) - puestos:
		os.remove(viejo)


if __name__ == "__main__":
	main()
