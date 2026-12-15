# ============================================================
#  preparar_menus.py -- LOS SONIDOS DE LOS MENUS (15/12)
#    python tools/audio/preparar_menus.py
#
#  Originales:  material/sonidos de los menus/ui_<clave>/*.wav   (no van en git)
#  Salen a:     audio/ui/ui_<clave>_v1.wav, _v2...               (no se tocan a mano: se rehacen)
#
#  Aparte de preparar_sonidos.py a proposito: aquel iguala TODO audio/sfx al nivel de un golpe, y un
#  boton que se pulsa mil veces tiene que ir muy por debajo de eso.
# ============================================================
import glob
import os
import wave

import numpy as np

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ORIGEN = os.path.join(RAIZ, "material", "sonidos de los menus")
DESTINO = os.path.join(RAIZ, "audio", "ui")
FR = 48000

# nivel:  dB del trozo mas fuerte (50 ms, sin los graves que no se oyen). Es LA MEZCLA.
# antes:  si esta, cuantos segundos se dejan por delante del golpe (lo demas se recorta: responde antes).
# agudos: Hz donde se empiezan a suavizar los agudos.
# previo: dB que se le suben a lo que suena ANTES del golpe (las paginas de cerrar, que no se oian).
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
}
UMBRAL_DB = -38.0    # respecto al pico: por debajo de esto es silencio
COLA_S = 0.06
PICO_TECHO = 0.8


def leer(ruta):
	with wave.open(ruta, "rb") as w:
		assert w.getsampwidth() == 2 and w.getframerate() == FR, ruta
		x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(float) / 32768.0
		return x.reshape(-1, w.getnchannels()).mean(axis=1)


def filtrar(x, bajo=45.0, alto=0.0):
	"""Quita el retumbe que no se oye y, si se pide, suaviza los agudos."""
	n = len(x) + FR // 4
	f = np.fft.rfftfreq(n, 1.0 / FR)
	g = (f / bajo) ** 2 / np.sqrt(1.0 + (f / bajo) ** 4)
	if alto > 0:
		g = g / np.sqrt(1.0 + (f / alto) ** 2)
	return np.fft.irfft(np.fft.rfft(x, n) * g, n)[:len(x)]


def ventanas(x, s):
	n = int(FR * s)
	return np.array([np.sqrt((x[i:i + n] ** 2).mean()) for i in range(0, max(1, len(x) - n + 1), n // 2)]), n // 2


def preparar(x, c):
	x = filtrar(x, alto=float(c.get("agudos", 0)))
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
	vivo = np.nonzero(env > env.max() * 10 ** (UMBRAL_DB / 20.0))[0]
	a = max(0, int(vivo[0]) * paso - int(0.005 * FR))
	b = min(len(x), int(vivo[-1]) * paso + int((0.01 + COLA_S) * FR))
	if "antes" in c:
		a = max(a, golpe - int(c["antes"] * FR))
	x = x[a:b].copy()
	entra, sale = int(0.004 * FR), min(len(x), int(COLA_S * FR))
	x[:entra] *= np.linspace(0, 1, entra)
	x[-sale:] *= np.linspace(1, 0, sale) ** 2
	# El nivel se mide sin lo que cae por debajo de 150 Hz: un altavoz normal no lo da.
	g = 10 ** (c["nivel"] / 20.0) / ventanas(filtrar(x, 150.0), 0.05)[0].max()
	return x * min(g, PICO_TECHO / abs(x).max()), golpe - a


def main():
	os.makedirs(DESTINO, exist_ok=True)
	puestos = set()
	for clave, c in CLAVES.items():
		rutas = [r for r in sorted(glob.glob(os.path.join(ORIGEN, "ui_" + clave, "*.wav")))
				if not any(q in r for q in c.get("fuera", []))]
		if not rutas:
			print("  !! sin originales: ui_%s (se queda lo que hubiera)" % clave)
			puestos.update(glob.glob(os.path.join(DESTINO, "ui_%s_v*.wav" % clave)))
		for i, ruta in enumerate(rutas):
			x, golpe = preparar(leer(ruta), c)
			dest = os.path.join(DESTINO, "ui_%s_v%d.wav" % (clave, i + 1))
			with wave.open(dest, "wb") as w:
				w.setnchannels(1)
				w.setsampwidth(2)
				w.setframerate(FR)
				w.writeframes((x * 32767).astype("<i2").tobytes())
			puestos.add(dest)
			print("%-22s %.2f s  golpe a %.2f s  pico %5.1f dB  nivel %5.1f" % (os.path.basename(dest), len(x) / FR,
				golpe / FR, 20 * np.log10(abs(x).max()), 20 * np.log10(ventanas(filtrar(x, 150.0), 0.05)[0].max())))
	for viejo in set(glob.glob(os.path.join(DESTINO, "ui_*.wav"))) - puestos:
		os.remove(viejo)


if __name__ == "__main__":
	main()
