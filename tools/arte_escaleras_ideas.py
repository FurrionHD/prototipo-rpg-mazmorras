# IDEAS DE ESCALERAS TALLADAS EN LA ROCA (08/12, el jefe: "las escaleras, como dijimos": 07/12 "ESCULPIDAS EN LA PARED de la
# cueva, que tenga sentido visual; en CUALQUIER pared, arriba, los lados y abajo, cada una con su dibujo segun hacia donde
# mira; y la subida al pueblo del piso 1"). Ya no hay paredes de azulejo: la pared es la ROCA SUAVE (vista desde arriba,
# con su raya de contorno). La escalera es un HUECO TALLADO que se mete en la roca desde el contorno:
#   - el umbral (una losa a ras del suelo que tapa la raya del contorno en la boca),
#   - los peldaños, con su labio y su sombra segun la luz (arriba-izquierda) y hacia donde va el hueco,
#   - las caras de dentro del hueco a los lados (una con luz, la otra en sombra) y su raya, que sigue a la del contorno,
#   - el FONDO: BAJAR = se hunde y se oscurece a negro (se ven los huecos de cada escalon que baja);
#               SUBIR = se ven las contrahuellas que suben, y arriba una luz fria (la del piso de arriba);
#               PUEBLO = igual, con luz de DIA calida que se derrama por la boca al suelo.
# Cada lado (arriba, izq, der, abajo) se dibuja con su direccion, no girando el dibujo: la luz cae siempre de arriba-izq.
# Salen en material/recolectables/cand/escaleras/<tramo>_<tipo>_<lado>.png (el centro del lienzo = la boca, en el contorno).
#   py -3.14 tools/arte_escaleras_ideas.py
import math
import os
import random
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arte_recolectables_ideas as B  # noqa: E402
from arte_menas_ideas import MURO_TRAMO  # noqa: E402

SALIDA = os.path.join(B.SALIDA, "escaleras")
LADO = 72                  # lienzo (px de arte); la boca en el centro
MEDIO = 11                 # medio ancho del hueco (22 px de arte = 44 de mundo, celda y media larga)
HONDO = 28                 # cuanto se mete en la roca
UMBRAL = 5                 # la losa de la boca, hacia el suelo
PASO = 5                   # largo de cada peldaño
LUZ = (-0.6, -0.8)         # de donde viene la luz
# hacia DENTRO de la roca, por lado (el lado es donde esta la pared, visto desde el suelo)
LADOS = {"arriba": (0, -1), "izq": (-1, 0), "der": (1, 0), "abajo": (0, 1)}
FONDO = {"subir": B.hexa("#a8cce4"), "pueblo": B.hexa("#ffe2a0")}


def _mezcla(a, b, t):
	t = max(0.0, min(1.0, t))
	return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3)) + (255,)


def _ondas(rnd, n=3):
	"""Un ruido 1D suave (suma de senos con fase al azar): para que nada sea recto."""
	return [(rnd.uniform(0.15, 0.7), rnd.uniform(0, 6.28), rnd.uniform(0.4, 1.0)) for _ in range(n)]


def _onda(ondas, x):
	return sum(a * math.sin(x * f + ph) for f, ph, a in ondas)


# (08/12, el jefe: "no parecen naturales, parecen artificiales, esculpidas por alguien") NATURALES: una boca de cueva
# irregular que se estrecha hacia dentro, salientes de roca desiguales (no peldaños rectos), rocas caidas a los lados y un
# abanico de piedrecitas que se derrama al suelo en la boca. Sin una sola raya recta.
def escalera(tipo, lado, tramo, sem):
	rnd = random.Random(sem)
	d = LADOS[lado]
	a = (-d[1], d[0])   # a lo ancho
	muro = MURO_TRAMO[tramo]
	L = B.Lienzo(LADO, LADO)
	# (08/12, el jefe: "la del pueblo, la luz sigue siendo segun la hora de fuera, no?") la LUZ del pueblo va en su CAPA
	# aparte (blanca, solo su fuerza): el juego la tiñe con la hora de CicloDia (dia, atardecer, noche, amanecer)
	capa_luz = [[0.0] * LADO for _ in range(LADO)]
	c = LADO / 2
	sube = tipo != "bajar"
	borde_i, borde_d = _ondas(rnd), _ondas(rnd)     # cada lado de la boca, su ondulacion
	luz_riser = -(d[0] * LUZ[0] + d[1] * LUZ[1])
	# los SALIENTES: donde empieza cada uno (desiguales) y como se tuerce
	salientes = []
	t = rnd.uniform(1.0, 3.0)
	while t < HONDO - 2:
		salientes.append((t, _ondas(rnd, 2), rnd.random() < 0.25))   # (donde, su curva, roto por un lado)
		t += rnd.uniform(3.6, 6.4)
	# las ROCAS caidas a los lados del paso
	rocas = []
	for _ in range(rnd.randint(2, 3)):
		lado_r = rnd.choice((-1, 1))
		rocas.append((rnd.uniform(4, HONDO - 6), lado_r * rnd.uniform(MEDIO - 5, MEDIO - 2), rnd.uniform(2.2, 3.6)))

	def ancho(t, signo):
		# la boca se abre hacia el suelo y se estrecha hacia dentro, con su ondulacion
		base = MEDIO * (1.0 - 0.38 * max(0.0, t) / HONDO) + (2.5 if t < 2 else 0)
		return base + _onda(borde_i if signo < 0 else borde_d, t) * 0.75   # (08/12, el jefe: "menos ondulantes")

	def fondo_de(s):
		return HONDO - 2 + _onda(borde_i, s * 0.5 + 3) * 1.0

	for y in range(LADO):
		for x in range(LADO):
			rx, ry = x + 0.5 - c, y + 0.5 - c
			t = rx * d[0] + ry * d[1]
			s = rx * a[0] + ry * a[1]
			if t < -1.5 or t > HONDO + 4:
				continue
			w = ancho(t, -1 if s < 0 else 1)
			fondo = fondo_de(s)
			fuera = abs(s) - w
			if fuera > 2.5 or t > fondo + 3:
				continue
			if fuera > 0.5 or t > fondo + 1:
				# el LABIO de la roca alrededor de la boca (el canto claro, como el del contorno de la roca suave)
				if t >= 0.5 and (fuera <= 2.5 and t <= fondo + 3):
					L.px(x, y, muro[4] if rnd.random() > 0.25 else muro[3])
				continue
			if fuera > -0.5 or t > fondo:
				if tipo == "pueblo" and t > fondo and fuera < -0.5:
					capa_luz[y][x] = 1.0
				L.px(x, y, B.CONTORNO)   # la raya del borde, ondulada
				continue
			hondo = max(0.0, t) / HONDO
			# que saliente pisa este punto (su linea se tuerce a lo ancho)
			col = muro[1]
			for k in range(len(salientes) - 1, -1, -1):
				t0, curva, roto = salientes[k]
				linea = t0 + _onda(curva, s * 0.5) * 1.3
				if roto and s > w * 0.3:
					continue   # roto por un lado: ahi sigue el de antes
				if t >= linea:
					u = t - linea
					if sube:
						# subiendo: la cara del saliente (te mira) y encima su lomo
						if u < 1.8:
							col = muro[2] if luz_riser > 0.2 else B.CONTORNO if u < 0.8 else muro[0]
						elif u < 2.8:
							col = muro[4]   # el canto con luz
						else:
							col = muro[2] if rnd.random() > 0.25 else muro[1]
					else:
						# bajando: el lomo, el canto con luz y la caida en sombra al final
						sig = salientes[k + 1][0] if k + 1 < len(salientes) else HONDO
						if sig - t < 1.2:
							col = B.CONTORNO
						elif sig - t < 2.2:
							col = muro[0]
						elif u < 1.2:
							col = muro[4]
						else:
							col = muro[2] if rnd.random() > 0.3 else muro[1]
					break
			else:
				col = muro[2] if rnd.random() > 0.3 else muro[1]   # el suelo antes del primer saliente
			# las caras de dentro de la boca (1-2 px junto a la raya): la que mira a la luz, clara
			if fuera > -2.2:
				mira = -1 if s > 0 else 1
				lz = -(mira * (a[0] * LUZ[0] + a[1] * LUZ[1]))
				col = muro[3] if lz > 0.2 else muro[0] if lz < -0.2 else col
			# la sombra que echa el borde del lado de la luz
			if (s * (a[0] * LUZ[0] + a[1] * LUZ[1])) > 0 and fuera > -4.0:
				col = _mezcla(col, B.CONTORNO, 0.3)
			# hacia el fondo: bajar se hunde en lo oscuro; subir y pueblo se llenan de su luz
			if tipo == "pueblo":
				capa_luz[y][x] = max(0.0, min(1.0, (hondo - 0.4) * 1.7))
				col = _mezcla(col, B.CONTORNO, (hondo - 0.5) * 0.7)   # sin su luz, lo de dentro va a lo oscuro
			elif sube:
				col = _mezcla(col, FONDO[tipo], (hondo - 0.6) * 1.8)
			else:
				col = _mezcla(col, B.CONTORNO, (hondo - 0.4) * 1.5)
				if hondo > 0.75 and rnd.random() < (hondo - 0.75) * 4:
					col = B.CONTORNO
			L.px(x, y, col)
	# las ROCAS caidas, encima (con su luz y su raya)
	for (rt, rs, rr) in rocas:
		cx, cy = c + d[0] * rt + a[0] * rs, c + d[1] * rt + a[1] * rs
		k_oscuro = (rt / HONDO)
		for y in range(int(cy - rr - 1), int(cy + rr + 2)):
			for x in range(int(cx - rr - 1), int(cx + rr + 2)):
				dd = math.hypot(x + 0.5 - cx, (y + 0.5 - cy) * 1.15)
				if dd > rr + 0.7 or not L.lleno(x, y):
					continue
				if dd > rr - 0.3:
					L.px(x, y, B.CONTORNO)
					continue
				luz = -((x + 0.5 - cx) * LUZ[0] * -1 + (y + 0.5 - cy) * LUZ[1] * -1) / rr
				col = muro[max(1, min(4, 2 + int(round(-luz * 1.4))))]
				col = _mezcla(col, FONDO[tipo] if tipo == "subir" else B.CONTORNO, k_oscuro * (0.3 if tipo == "subir" else 0.6))
				L.px(x, y, col)
	# el ABANICO de piedrecitas que se derrama al suelo en la boca
	for _ in range(16):
		t = -rnd.uniform(0.0, 7.0)
		s = rnd.gauss(0, MEDIO * 0.45)
		x, y = c + d[0] * t + a[0] * s, c + d[1] * t + a[1] * s
		if 0 <= x < LADO - 1 and 0 <= y < LADO - 1 and not L.lleno(x, y):
			g = rnd.random()
			L.px(x, y, muro[3] if g < 0.4 else muro[2])
			if g > 0.6:
				L.px(x + 1, y, muro[1])
			if g > 0.85:
				L.px(x, y + 1, B.CONTORNO)
	# el PUEBLO: la luz de dia se derrama por la boca al suelo (un resplandor con transparencia, a escalones)
	if tipo == "pueblo":
		for y in range(LADO):
			for x in range(LADO):
				rx, ry = x + 0.5 - c, y + 0.5 - c
				t = rx * d[0] + ry * d[1]
				s = rx * a[0] + ry * a[1]
				if t >= -0.5 or t < -16 or L.lleno(x, y):
					continue
				f = 1 - (-t) / 16 - abs(s) / (MEDIO + (-t) * 0.6) * 0.6
				if f > 0:
					capa_luz[y][x] = min(4, int(f * 6)) * 0.22
	L.luz = capa_luz
	return L


def main():
	os.makedirs(SALIDA, exist_ok=True)
	n = 0
	for tramo in ("roca", "cueva"):
		for i, tipo in enumerate(("bajar", "subir", "pueblo")):
			for j, lado in enumerate(LADOS):
				L = escalera(tipo, lado, tramo, 900 + i * 10 + j)
				Image.fromarray(L.p, "RGBA").save(os.path.join(SALIDA, "%s_%s_%s.png" % (tramo, tipo, lado)))
				n += 1
				if tipo == "pueblo":   # su luz, a escalones (5), blanca: la tiñe la hora
					im = Image.new("RGBA", (LADO, LADO), (0, 0, 0, 0))
					for y in range(LADO):
						for x in range(LADO):
							v = L.luz[y][x]
							if v > 0.02:
								im.putpixel((x, y), (255, 255, 255, int(round(v * 5)) * 51))
					im.save(os.path.join(SALIDA, "%s_%s_%s_luz.png" % (tramo, tipo, lado)))
					n += 1
	print("escaleras:", n, "en", SALIDA)


if __name__ == "__main__":
	main()
