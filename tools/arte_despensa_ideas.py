# IDEAS DE LA DESPENSA DE LA CUEVA: LOS SILVESTRES Y LA SAL (08/12, el jefe: "aun no hemos cambiado los cultivos"; "si
# porfas"). Uno por ingrediente (resources/world/silvestres.tres y sal.tres), cada uno DONDE DICE SU DESCRIPCION:
#   T1  seta de las simas = "brota en corro contra el muro, gorda": un corro de setas de sombrero gordo, al pie del muro
#       puerro de gruta   = "tallo largo y correoso que se agarra a las grietas hondas": tallos que salen de una grieta
#       piedra de sal     = "costras blancas que asoman donde la roca rezuma": costra de cristales sobre la mancha humeda
#   T2  hongo de azufre   = "crece sobre la piedra caliente, suelta un vaho; se agarra al muro": repisas amarillas en
#                           escalera sobre una piedra, con el vaho que sube
#       tuberculo palido  = "una raiz gorda y sin color, enterrada": un monticulo de tierra con la raiz asomando
# Mismo lienzo y pies que las plantas (tools/arte_plantas_ideas.py). Salen en material/recolectables/cand/despensa/.
#   py -3.14 tools/arte_despensa_ideas.py
import math
import os
import random
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arte_recolectables_ideas as B  # noqa: E402
import arte_plantas_ideas as P  # noqa: E402
from arte_menas_ideas import MURO_TRAMO  # noqa: E402

SALIDA = os.path.join(B.SALIDA, "despensa")
W, H, PX, PY = P.W, P.H, P.PX, P.PY
# los cinco, con su color de material (resources/materials) y si van AL PIE DEL MURO (en la lamina, contra la pared)
DESPENSA = [("seta_simas", (0.78, 0.70, 0.55), True), ("puerro_gruta", (0.65, 0.82, 0.50), False),
			("piedra_sal", (0.90, 0.90, 0.95), True), ("hongo_azufre", (0.85, 0.72, 0.30), True),
			("tuberculo_palido", (0.86, 0.84, 0.74), False)]
TALLO_SETA = B.rampa("#2a2420", "#4d443b", "#7d7264", "#ada08c", "#d8ccb4", "#f2ead8")
LAMINAS = B.rampa("#1a1410", "#3a2e24", "#5a4a3a")
HUMEDO = {"roca": B.rampa("#0c0b10", "#17151d", "#221f2a"), "cueva": B.rampa("#060b0f", "#0d1820", "#15242f")}
SAL = B.rampa("#5d6170", "#8d92a3", "#b9bdcb", "#dadde7", "#f1f3f8", "#ffffff")


def seta(L, x, y, alto, r, ramp, rnd):
	"""Una seta gorda: pie corto y ancho, sombrero en cupula con su luz, el filo oscuro de las laminas debajo."""
	for i in range(int(alto)):
		for j in range(-int(r * 0.5), int(r * 0.5) + 1):
			L.px(x + j, y - i, TALLO_SETA[4] if j < 0 else TALLO_SETA[3] if j < r * 0.25 else TALLO_SETA[2])
	cy = y - alto
	for yy in range(int(cy - r * 0.8) - 1, int(cy + 2)):
		for xx in range(int(x - r) - 1, int(x + r) + 2):
			u, v = (xx + 0.5 - x) / r, (yy + 0.5 - cy) / (r * 0.75)
			if v > 0.25 or u * u + v * v > 1:
				continue
			luz = -(u * 0.6 + v * 0.8)
			L.px(xx, yy, ramp[max(1, min(5, 3 + int(round(luz * 2.2))))])
	for xx in range(int(x - r) + 1, int(x + r)):   # las laminas
		L.px(xx, cy + 1, LAMINAS[1] if (xx % 2) else LAMINAS[2])
	for _ in range(int(r * 0.8)):   # motas claras del sombrero
		a = rnd.uniform(math.pi * 1.1, math.pi * 1.9)
		k = rnd.uniform(0.3, 0.8)
		L.px(x + math.cos(a) * r * k, cy + math.sin(a) * r * 0.6 * k, ramp[5])


def bloque_sal(L, x, y, alto, ancho, incl, rnd):
	"""Un cristal de sal: un prisma corto con la cara de la luz casi blanca y la otra gris azulada."""
	for i in range(int(alto)):
		t = i / max(1, alto)
		w = ancho * (1.0 - 0.45 * t)
		cx = x + incl * i
		for j in range(-int(w), int(w) + 1):
			c = SAL[4] if j < 0 else SAL[3] if j == 0 else SAL[2]
			if i >= alto - 1.5:
				c = SAL[5]
			L.px(cx + j, y - i, c)


def repisa(L, x, y, r, ramp, rnd):
	"""Una repisa de hongo de azufre: media luna plana con el borde claro y sus surcos."""
	for yy in range(int(y - r * 0.55) - 1, int(y + 2)):
		for xx in range(int(x - r) - 1, int(x + r) + 2):
			u, v = (xx + 0.5 - x) / r, (yy + 0.5 - y) / (r * 0.5)
			if v > 0.4 or u * u + v * v > 1:
				continue
			d = math.sqrt(u * u + v * v)
			c = ramp[4] if d > 0.78 else ramp[3] if d > 0.45 else ramp[2]
			if v > 0.1:
				c = ramp[1]
			L.px(xx, yy, c)
	L.px(x - r * 0.5, y - r * 0.3, ramp[5])


def despensa(nombre, color, tramo, sem):
	rnd = random.Random(sem)
	L = B.Lienzo(W, H)
	ramp = P.rampa_de(color)
	grieta = False
	mancha = False
	if nombre == "seta_simas":
		# el corro: las de atras mas pequeñas y altas en el lienzo, la gorda delante
		sitios = [(-7, -5, 4, 5.6), (7, -6, 4, 5.2), (-12, 0, 3, 3.6), (12, -1, 3, 3.8), (0, 0, 5, 7.4)]
		for dx, dy, alto, r in sitios:
			seta(L, PX + dx + rnd.uniform(-1, 1), PY + dy, alto + rnd.uniform(-0.5, 0.8), r * rnd.uniform(0.92, 1.08), ramp, rnd)
	elif nombre == "puerro_gruta":
		grieta = True
		n = rnd.randint(4, 5)
		for k in range(n):   # tallos largos de base blanca que se abren y caen un poco, correosos
			f = (k - (n - 1) / 2) / max(1, (n - 1) / 2)
			x, y = PX + f * 4, PY - 1
			ang = math.pi / 2 - f * 0.5 + rnd.uniform(-0.08, 0.08)
			largo = rnd.uniform(20, 28)
			for i in range(int(largo)):
				t = i / largo
				base = t < 0.3
				c1 = B.PUERRO[3] if base else ramp[3]
				c2 = B.PUERRO[2] if base else ramp[2]
				L.px(x, y, c1)
				L.px(x + 1, y, c2)
				if base and i % 3 == 0:
					L.px(x, y, B.PUERRO[4])
				ang -= 0.025 * (1 if math.cos(ang) >= 0 else -1) * (t * 2.5)   # se doblan al crecer
				x += math.cos(ang)
				y -= math.sin(ang)
			L.px(x, y, ramp[1])
	elif nombre == "piedra_sal":
		# la mancha humeda donde rezuma, y encima la costra: prismas cortos apiñados, mas altos al centro
		mancha = True
		B.roca_grumo(L, PX, PY - 11, 15, 11, rnd, 0.16, MURO_TRAMO[tramo])   # el bulto del muro del que rezuma
		ks = sorted(rnd.uniform(-12, 12) for _ in range(rnd.randint(11, 13)))
		for dx in sorted(ks, key=lambda d: -abs(d)):   # de fuera a dentro: los altos del centro tapan a los bajos
			alto = (13 - abs(dx) * 0.7) * rnd.uniform(0.75, 1.15)
			bloque_sal(L, PX + dx, PY + rnd.uniform(-2.5, 0.5), max(3, alto), rnd.uniform(1.8, 2.8), dx * 0.03 + rnd.uniform(-0.15, 0.15), rnd)
		for _ in range(10):   # granitos sueltos
			L.px(PX + rnd.uniform(-17, 17), PY + rnd.uniform(-1, 3), SAL[4])
	elif nombre == "hongo_azufre":
		# la piedra caliente y las repisas en escalera agarradas a ella
		B.roca_grumo(L, PX, PY - 11, 15, 11, rnd, 0.16, MURO_TRAMO[tramo])   # el bulto del muro, caliente

		for k, (dx, dy, r) in enumerate([(-6, -11, 6.5), (5, -7, 7.5), (-4, -3, 6), (7, -14, 4.5)]):
			repisa(L, PX + dx + rnd.uniform(-1, 1), PY + dy, r, ramp, rnd)
	elif nombre == "tuberculo_palido":
		B.monticulo(L, PX, PY - 2, 13, 5, rnd)
		# la raiz gorda que asoma de la tierra: alargada y tumbada, gruesa en la cabeza y afinandose hacia la punta,
		# con sus surcos y raicillas
		x0, x1 = PX - 11, PX + 8
		for xx in range(x0, x1 + 1):
			t = (xx - x0) / (x1 - x0)
			r = 4.2 * (1 - t) ** 0.6 + 0.8
			cy = PY - 5 + t * 2.5
			for yy in range(int(cy - r), int(cy + r) + 1):
				v = (yy + 0.5 - cy) / r
				c = ramp[4] if v < -0.35 else ramp[3] if v < 0.4 else ramp[2]
				if (xx - x0) % 4 == 0 and abs(v) < 0.8:
					c = ramp[2]   # los surcos
				L.px(xx, yy, c)
		for k in range(4):   # raicillas
			x, y = PX - 6 + k * 4, PY - 2 + (k % 2)
			for i in range(3):
				L.px(x + i * 0.5, y + i, ramp[3])
		L.px(PX - 9, PY - 7, ramp[5])
		for k in range(3):   # tres hojitas secas arriba
			P.hoja(L, PX - 10, PY - 8, math.pi / 2 + (k - 1) * 0.6, rnd.uniform(6, 9), 2.0, P.HOJA)
	L.contorno()
	if grieta:
		P.grieta(L, tramo, rnd, 15)
	if nombre == "seta_simas":   # el corro brota de una mancha de tierra humeda con musgo, no del aire
		for yy in range(PY - 4, PY + 5):
			for xx in range(PX - 17, PX + 18):
				u, v = (xx - PX) / 17.0, (yy - PY - 0.5) / 4.0
				if u * u + v * v < 1 + 0.3 * math.sin(xx * 1.1) and not L.lleno(xx, yy):
					r = rnd.random()
					L.px(xx, yy, B.TIERRA[1] if r < 0.5 else B.TIERRA[2] if r < 0.75 else P.HOJA[2] if r < 0.92 else P.HOJA[3])
	if mancha:   # la roca que rezuma: oscura y humeda, SIN contorno, bajo la costra
		hum = HUMEDO[tramo]
		for yy in range(PY - 5, PY + 5):
			for xx in range(PX - 20, PX + 21):
				u, v = (xx - PX) / 20.0, (yy - PY) / 4.2
				if u * u + v * v < 1 + 0.3 * math.sin(xx * 0.9) and not L.lleno(xx, yy):
					L.px(xx, yy, hum[2] if v < -0.2 else hum[1] if rnd.random() < 0.8 else hum[0])
		for _ in range(6):   # brillos del agua
			x, y = PX + rnd.uniform(-17, 17), PY + rnd.uniform(1, 3.5)
			if not L.lleno(x, y):
				L.px(x, y, SAL[1])
	if nombre == "hongo_azufre":   # el VAHO: volutas sueltas y medio transparentes que suben (sin contorno)
		for k in range(3):
			x, y = PX + rnd.uniform(-9, 9), PY - 22 - k * 2
			for i in range(9):
				if not L.lleno(x, y):
					c = ramp[5]
					L.px(x, y, (c[0], c[1], c[2], 150 - i * 14))
				x += math.sin(i * 0.9 + k) * 0.9
				y -= 1
	return L


def main():
	os.makedirs(SALIDA, exist_ok=True)
	n = 0
	for tramo in ("roca", "cueva"):
		for i, (nombre, color, _muro) in enumerate(DESPENSA):
			Image.fromarray(despensa(nombre, color, tramo, 1700 + i).p, "RGBA").save(os.path.join(SALIDA, "%s_%s.png" % (tramo, nombre)))
			n += 1
	print("despensa:", n, "en", SALIDA)


if __name__ == "__main__":
	main()
