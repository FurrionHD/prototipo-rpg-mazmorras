# ============================================================
#  mezclar_subir_nivel.py -- EL SONIDO DE SUBIR DE NIVEL POR CAPAS (18/12)
#    python tools/audio/mezclar_subir_nivel.py
#  El jefe bajo un TAMBOR con estallido, unos LATIDOS y un VIENTO ("podemos hacer pruebas a ver como lo combinamos").
#  Se alinean al ESTALLIDO (ESTALLA s): los latidos llevan la carga y se apagan en el; el viento sube hasta el.
#  Originales: material/sonidos de los menus/_subir_nivel_capas/<capa>/*.wav (no van en git)
#  Salen a:    material/sonidos de los menus/_para escuchar/subir_nivel/<mezcla>.wav, para oirlas y elegir.
# ============================================================
import glob
import os
import wave

import numpy as np

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
CAPAS = os.path.join(RAIZ, "material", "sonidos de los menus", "_subir_nivel_capas")
SALIDA = os.path.join(RAIZ, "material", "sonidos de los menus", "_para escuchar", "subir_nivel")
FR = 48000
ESTALLA = 2.3        # donde cae el estallido en la mezcla (el del tambor #4)
LARGO = 6.2          # lo que dura (con el viento al final hace falta mas cola)
FINAL = 4.6          # (18/12, el jefe: "el viento para el final, cuando bajan los atributos a I") su fuerte, aqui
FUNDIDO = 0.8        # el final se apaga en este rato

# capa -> (version, donde esta SU momento fuerte en el original)
TAMBOR = {"4": 2.30, "1": 1.22}
VIENTO = {"3": 1.73}

# nombre -> [(capa, version, dB, como)]   como: "estallido" = su fuerte al ESTALLA; "carga" = desde 0, se apaga en ESTALLA;
#   "final" = su fuerte a FINAL (cuando se vacian las basicas)
MEZCLAS = {
	"1_tambor_solo": [("tambor", "4", 0, "estallido")],
	"2_tambor_latidos4": [("tambor", "4", 0, "estallido"), ("latidos", "4", -5, "carga")],
	"3_tambor_latidos2": [("tambor", "4", 0, "estallido"), ("latidos", "2", -6, "carga")],
	"4_tambor_latidos4_viento": [("tambor", "4", 0, "estallido"), ("latidos", "4", -5, "carga"), ("viento", "3", -8, "estallido")],
	"5_tambor_viento": [("tambor", "4", 0, "estallido"), ("viento", "3", -7, "estallido")],
	"6_latidos4_viento": [("latidos", "4", -2, "carga"), ("viento", "3", -3, "estallido")],
	"7_tambor_latidos4_viento_al_final": [("tambor", "4", 0, "estallido"), ("latidos", "4", -5, "carga"), ("viento", "3", -6, "final")],
	"8_tambor_latidos2_viento_al_final": [("tambor", "4", 0, "estallido"), ("latidos", "2", -6, "carga"), ("viento", "3", -6, "final")],
}


def leer(capa, version):
	f = [x for x in glob.glob(os.path.join(CAPAS, capa, "*.wav")) if ("#%s-" % version) in os.path.basename(x)][0]
	w = wave.open(f)
	assert w.getframerate() == FR and w.getsampwidth() == 2
	a = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768.0
	return a.reshape(-1, w.getnchannels()) if w.getnchannels() == 2 else np.repeat(a[:, None], 2, 1)


def fuerte(capa, version):
	return {"tambor": TAMBOR, "viento": VIENTO}.get(capa, {}).get(version, 0.0)


def mezclar(capas):
	n = int(LARGO * FR)
	out = np.zeros((n, 2), np.float32)
	for capa, version, db, como in capas:
		a = leer(capa, version) * (10 ** (db / 20.0))
		if como == "carga":
			# Hasta el estallido entero; ahi se apaga en 0,4 s (el estallido le tapa).
			fin = int((ESTALLA + 0.4) * FR)
			a = a[:fin].copy()
			ini = int(ESTALLA * FR)
			if ini < len(a):
				a[ini:] *= np.linspace(1.0, 0.0, len(a) - ini)[:, None]
			desde = 0
		else:
			desde = int(((FINAL if como == "final" else ESTALLA) - fuerte(capa, version)) * FR)
		if desde < 0:
			a = a[-desde:]
			desde = 0
		m = min(len(a), n - desde)
		out[desde:desde + m] += a[:m]
	f = int(FUNDIDO * FR)
	out[-f:] *= np.linspace(1.0, 0.0, f)[:, None]
	pico = np.abs(out).max()
	if pico > 0.89:   # que no rompa (-1 dB)
		out *= 0.89 / pico
	return out


def main():
	os.makedirs(SALIDA, exist_ok=True)
	for nombre, capas in MEZCLAS.items():
		out = mezclar(capas)
		ruta = os.path.join(SALIDA, nombre + ".wav")
		w = wave.open(ruta, "wb")
		w.setnchannels(2)
		w.setsampwidth(2)
		w.setframerate(FR)
		w.writeframes((np.clip(out, -1, 1) * 32767).astype(np.int16).tobytes())
		w.close()
		print("%-28s %.2f s  pico %.1f dB" % (nombre, len(out) / FR, 20 * np.log10(np.abs(out).max() + 1e-9)))


if __name__ == "__main__":
	main()
