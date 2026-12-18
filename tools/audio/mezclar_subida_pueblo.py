# ============================================================
#  mezclar_subida_pueblo.py -- EL SONIDO DE LA SUBIDA DE NIVEL EN EL PUEBLO (18/12, scripts/town/subida_mundo.gd).
#  Va por CAPAS (cada una la saca el jefe en ElevenLabs) y aqui se pone cada una en su sitio de la animacion:
#    runas/   una por runa, DISTINTAS ("que suene una por runa diferente"), igualadas y de menos a mas, con su golpe
#             justo cuando se enciende la suya (RUNA_T)
#    hilos/   se eleva y le tejen (de ANILLO a CRUJE)          [cuando las haya]
#    grietas/ el capullo se agrieta (de CRUJE a ESTALLA)        [cuando las haya]
#    estallido/                                                  [cuando las haya; si no, el tambor de la mezcla 7]
#    viento/  el final, mientras se funde a negro
#  Los tiempos son LOS DE subida_mundo.gd (el sonido empieza con la animacion). Escribe varias mezclas en
#  material/sonidos de los menus/_para escuchar/subida_pueblo/.
#    python tools/audio/mezclar_subida_pueblo.py
# ============================================================
import glob
import os
import wave

import numpy as np

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CAPAS = os.path.join(RAIZ, "material", "sonidos de los menus", "_subir_nivel_capas")
SALIDA = os.path.join(RAIZ, "material", "sonidos de los menus", "_para escuchar", "subida_pueblo")
FR = 48000

# --- los tiempos de subida_mundo.gd ---
RUNA_T = [1.2, 1.65, 2.1, 2.55, 3.0]
ANILLO = 3.2
SUBE = 3.3
CAPULLO = 3.35
CRUJE = 4.6
ESTALLA = 5.5
FUNDE = 6.4
FIN = 7.6           # vuelve el menu y se vacian las barras (barra_basica: una cada 0,22 s)
ESCALON_BARRA = 0.22
LARGO = 10.6        # (con la musica: sigue sonando mientras se vacian las barras)

RMS_RUNA = 0.09          # todas las runas a esta fuerza de base...
CRECE_DB = [-5.0, -3.5, -2.0, -1.0, 0.0]   # ...y de menos a mas
TAMBOR_ESTALLA = 2.30    # el estallido dentro del tambor #4 (mezcla 7)
VIENTO_FUERTE = 1.73     # el fuerte del viento #3


def leer(f):
	w = wave.open(f)
	assert w.getframerate() == FR and w.getsampwidth() == 2, f
	a = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768.0
	return a.reshape(-1, w.getnchannels()) if w.getnchannels() == 2 else np.repeat(a[:, None], 2, 1)


def de_capa(capa, version=None):
	fs = sorted(glob.glob(os.path.join(CAPAS, capa, "*.wav")))
	if version is not None:
		fs = [x for x in fs if ("#%s-" % version) in os.path.basename(x) or os.path.basename(x) == version]
	return fs


def pico(a):
	return int(np.abs(a).mean(1).argmax())


def poner(out, a, en_seg, alinear=0):
	desde = int(en_seg * FR) - alinear
	if desde < 0:
		a = a[-desde:]
		desde = 0
	m = min(len(a), len(out) - desde)
	if m > 0:
		out[desde:desde + m] += a[:m]


def runas(out, orden):
	fs = de_capa("runas")
	for k, i in enumerate(orden):
		a = leer(fs[i])
		a = a * (RMS_RUNA / max(1e-6, float(np.sqrt((a ** 2).mean())))) * (10 ** (CRECE_DB[k] / 20.0))
		poner(out, a, RUNA_T[k], pico(a))


def eleva(out, nombre, rms):
	# se eleva: desde SUBE, igualada, y se apaga al estallar (el estallido le tapa)
	a = leer(os.path.join(CAPAS, "eleva", nombre))
	a = a * (rms / max(1e-6, float(np.sqrt((a ** 2).mean()))))
	fin = int((ESTALLA - SUBE + 0.15) * FR)
	a = a[:fin].copy()
	ini = int((ESTALLA - SUBE - 0.1) * FR)
	if ini < len(a):
		a[ini:] *= np.linspace(1.0, 0.0, len(a) - ini)[:, None]
	poner(out, a, SUBE - 0.05)


def hilos(out, nombre, rms):
	# le tejen el capullo: de CAPULLO a CRUJE (se corta ahi con un apagado corto)
	a = leer(os.path.join(CAPAS, "hilos", nombre))
	a = a * (rms / max(1e-6, float(np.sqrt((a ** 2).mean()))))
	fin = int((CRUJE - CAPULLO + 0.2) * FR)
	a = a[:fin].copy()
	ini = int((CRUJE - CAPULLO - 0.1) * FR)
	if ini < len(a):
		a[ini:] *= np.linspace(1.0, 0.0, len(a) - ini)[:, None]
	poner(out, a, CAPULLO)


def grietas(out, pico_max):
	# las 8 grietas, DISTINTAS, cada vez mas seguidas y mas fuertes hasta el estallido; de cada una solo su golpe
	fs = de_capa("grietas")
	n = len(fs)
	for k, f in enumerate(fs):
		a = leer(f)
		e = np.convolve(np.abs(a).mean(1), np.ones(240) / 240, "same")
		pk = int(e.argmax())
		a = a[max(0, pk - int(0.06 * FR)):pk + int(0.35 * FR)].copy()
		a[-int(0.15 * FR):] *= np.linspace(1.0, 0.0, int(0.15 * FR))[:, None]
		u = k / max(1, n - 1)
		a *= (pico_max * (0.45 + 0.55 * u)) / max(1e-6, float(np.abs(a).max()))
		en = CRUJE + 0.82 * (1.0 - (1.0 - u) ** 1.8)   # cada vez mas seguidas
		poner(out, a, en, int(0.06 * FR))


def estallido(out, capa, nombre, pico_max):
	# el cristal que revienta y el golpe grave: su golpe justo en ESTALLA
	a = leer(os.path.join(CAPAS, capa, nombre))
	e = np.convolve(np.abs(a).mean(1), np.ones(240) / 240, "same")
	pk = int(e.argmax())
	a = a * (pico_max / max(1e-6, float(np.abs(a).max())))
	poner(out, a, ESTALLA, pk)


def coro(out, version, rms):
	# (18/12, el jefe: "despues de que explote, algun sonido de los de coro angelical que tenemos") el coro del brillo
	# pristino de la forja, justo tras el estallido
	f = [x for x in glob.glob(os.path.join(RAIZ, "material", "sonidos de los talleres", "taller_brillo_pristino", "*.wav"))
		if ("#%s-" % version) in os.path.basename(x)][0]
	a = leer(f)
	a = a * (rms / max(1e-6, float(np.sqrt((a ** 2).mean()))))
	poner(out, a, ESTALLA + 0.1)


def musica(out, nombre, rms):
	# la musica de la subida, por debajo: su climax justo en el estallido
	a = leer(os.path.join(CAPAS, "musica", nombre))
	e = np.convolve(np.abs(a).mean(1), np.ones(2400) / 2400, "same")
	a = a * (rms / max(1e-6, float(np.sqrt((a ** 2).mean()))))
	poner(out, a, ESTALLA, int(e.argmax()))


def barras(out, pico_max):
	# una por barra (6 basicas), distintas, justo cuando empieza a vaciarse la suya
	fs = de_capa("barras")[:6]
	for k, f in enumerate(fs):
		a = leer(f)
		e = np.convolve(np.abs(a).mean(1), np.ones(240) / 240, "same")
		ini = int(np.argmax(e > 0.2 * e.max()))
		a = a[ini:].copy() * (pico_max / max(1e-6, float(np.abs(a).max())))
		poner(out, a, FIN + ESCALON_BARRA * k)


def tambor(out, db):
	f = de_capa("tambor", "4")
	if f:
		poner(out, leer(f[0]) * (10 ** (db / 20.0)), ESTALLA - TAMBOR_ESTALLA)


def viento(out, db):
	f = de_capa("viento", "3")
	if f:
		poner(out, leer(f[0]) * (10 ** (db / 20.0)), FUNDE + 0.5 - VIENTO_FUERTE)


def acabar(out):
	f = int(0.6 * FR)
	out[-f:] *= np.linspace(1.0, 0.0, f)[:, None]
	p = np.abs(out).max()
	if p > 0.89:
		out *= 0.89 / p
	return out


def escribir(nombre, out):
	os.makedirs(SALIDA, exist_ok=True)
	w = wave.open(os.path.join(SALIDA, nombre + ".wav"), "wb")
	w.setnchannels(2)
	w.setsampwidth(2)
	w.setframerate(FR)
	w.writeframes((np.clip(out, -1, 1) * 32767).astype(np.int16).tobytes())
	w.close()
	print(nombre)


def main():
	fs = de_capa("runas")
	# de la mas suave a la mas fuerte, tal como vienen (para que crezcan)
	fuerza = [float(np.sqrt((leer(f) ** 2).mean())) for f in fs]
	suave_a_fuerte = list(np.argsort(fuerza))
	for nombre, orden, con_resto, sube, teje in [
		("1_runas_solas", suave_a_fuerte, False, "", ""),
		("2_runas_solas_otro_orden", list(reversed(suave_a_fuerte)), False, "", ""),
		("3_runas_con_tambor_y_viento", suave_a_fuerte, True, "", ""),
		("4_runas_eleva_A_tambor_viento", suave_a_fuerte, True, "eleva_a.wav", ""),
		("5_runas_eleva_B_tambor_viento", suave_a_fuerte, True, "eleva_b.wav", ""),
		("6_eleva_A_hilos_1", suave_a_fuerte, True, "eleva_a.wav", "hilos_1.wav"),
		("7_eleva_A_hilos_2", suave_a_fuerte, True, "eleva_a.wav", "hilos_2.wav"),
		("8_eleva_A_hilos_3", suave_a_fuerte, True, "eleva_a.wav", "hilos_3.wav"),
		("9_eleva_A_hilos_3_GRIETAS", suave_a_fuerte, True, "eleva_a.wav", "hilos_3.wav"),
		("10_GRIETAS_sin_tambor", suave_a_fuerte, False, "eleva_a.wav", "hilos_3.wav"),
		("11_COMPLETA_cristal_golpe", suave_a_fuerte, False, "eleva_a.wav", "hilos_3.wav"),
		("12_COMPLETA_cristal_golpe_y_tambor", suave_a_fuerte, True, "eleva_a.wav", "hilos_3.wav"),
		("13_COMPLETA_cristal_y_tambor", suave_a_fuerte, True, "eleva_a.wav", "hilos_3.wav"),
		("14_COMPLETA_cristal_golpe_CORO2", suave_a_fuerte, False, "eleva_a.wav", "hilos_3.wav"),
		("15_COMPLETA_cristal_golpe_CORO3", suave_a_fuerte, False, "eleva_a.wav", "hilos_3.wav"),
		("16_COMPLETA_MUSICA", suave_a_fuerte, False, "eleva_a.wav", "hilos_3.wav"),
		("17_COMPLETA_MUSICA_CORO2", suave_a_fuerte, False, "eleva_a.wav", "hilos_3.wav"),
		# (las capas van por PALABRAS del nombre: COMPLETA = grietas y viento; cristal, golpe, MUSICA, BARRAS, CORO<n>)
		("18_COMPLETA_cristal_golpe_MUSICA_BARRAS_sin_coro", suave_a_fuerte, False, "eleva_a.wav", "hilos_3.wav"),
		("19_COMPLETA_cristal_golpe_MUSICA_BARRAS_CORO2", suave_a_fuerte, False, "eleva_a.wav", "hilos_3.wav"),
		# las del JUEGO: sin las barras (esas las toca barra_basica.sonar, solo las que bajan)
		("20_JUEGO_COMPLETA_cristal_golpe_MUSICA_sin_coro", suave_a_fuerte, False, "eleva_a.wav", "hilos_3.wav"),
		("21_JUEGO_COMPLETA_cristal_golpe_MUSICA_CORO2", suave_a_fuerte, False, "eleva_a.wav", "hilos_3.wav"),
	]:
		out = np.zeros((int(LARGO * FR), 2), np.float32)
		runas(out, orden)
		if sube != "":
			eleva(out, sube, 0.06 if teje != "" else 0.07)
		if teje != "":
			hilos(out, teje, 0.08)
		if "GRIETAS" in nombre or "COMPLETA" in nombre:
			grietas(out, 0.55)
		if "cristal" in nombre:
			estallido(out, "cristal", "cristal_1.wav", 0.8)
		if "golpe" in nombre:
			estallido(out, "golpe", "golpe_1.wav", 0.9)
		if "COMPLETA" in nombre and not con_resto:
			viento(out, -6.0)
		if "CORO" in nombre:
			coro(out, nombre[-1], 0.07)
		if "MUSICA" in nombre:
			musica(out, "musica_1.wav", 0.05)
		if "BARRAS" in nombre:
			barras(out, 0.35)
		if con_resto:
			tambor(out, -2.0)
			viento(out, -6.0)
		escribir(nombre, acabar(out))


if __name__ == "__main__":
	main()
