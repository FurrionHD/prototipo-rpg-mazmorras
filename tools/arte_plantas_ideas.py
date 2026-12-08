# IDEAS DE LAS PLANTAS QUE SALEN DE LAS GRIETAS DEL SUELO (08/12, el jefe: "las plantas pueden salir de grietas en el
# suelo de piedra, ya que esas no quiero que esten siempre en las zonas de hierba como los arboles"). Cada una de las
# nueve (resources/world/plantas.tres) con lo que la identifica (scripts/fx/recolectable_sprites.gd), naciendo de SU
# grieta: una raja oscura e irregular en la piedra del suelo, con su labio de luz y alguna piedrecita suelta.
#   T1  hierba palida = briznas finas      raiz amarga = una raiz que asoma retorcida, con su fibra clara
#       sanguinaria = hojas anchas lobuladas con la gota de savia colgando
#   T2  moho de simas = bultos esponjosos a lo largo de la grieta     raiz umbria = dos raices gruesas cruzadas
#       liquen abisal = costra plana y ancha salpicada de esporas
#   T3  musgo ciego = monticulo blando con brotes que tantean     zarza retorcida = ramas enmarañadas con espinas
#       flor de sima = tallo alto y la flor de petalos de MINERAL en estallido
# Salen en material/recolectables/cand/plantas/<tramo>_<planta>.png; los pies (la grieta) en (PX, PY).
#   py -3.14 tools/arte_plantas_ideas.py
import math
import os
import random
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arte_recolectables_ideas as B  # noqa: E402

SALIDA = os.path.join(B.SALIDA, "plantas")
W, H = 48, 48
PX, PY = 24, 38
LUZ = (-0.6, -0.8)
# el labio de la grieta (la piedra del suelo de cada tramo, un poco mas clara que el suelo)
LABIO = {"roca": B.rampa("#141219", "#36323f", "#57516a", "#7a7390"), "cueva": B.rampa("#0b1218", "#1d3240", "#2f4f64", "#467088")}
# las nueve, en el orden del juego (tier x sub-tier) y su color de material (resources/materials)
PLANTAS = [("hierba_palida", (0.80, 0.82, 0.66)), ("raiz_amarga", (0.45, 0.62, 0.42)), ("sanguinaria", (0.62, 0.24, 0.30)),
		   ("moho_simas", (0.86, 0.84, 0.70)), ("raiz_umbria", (0.72, 0.55, 0.85)), ("liquen_abisal", (0.95, 0.68, 0.52)),
		   ("musgo_ciego", (0.72, 0.80, 0.62)), ("zarza_retorcida", (0.88, 0.64, 0.34)), ("flor_de_sima", (0.90, 0.55, 0.80))]
HOJA = B.rampa("#0f1a10", "#1b2e1a", "#2b4524", "#3f5f2e", "#5b7c3a", "#7e9c50")


def rampa_de(c):
	"""Seis tonos desde el color del material: tres hacia lo oscuro (con algo de azul en la sombra), dos hacia la luz."""
	r, g, b = c
	out = []
	for t in (0.22, 0.4, 0.62, 0.85, 1.0):
		out.append((int(255 * r * t + 18 * (1 - t)), int(255 * g * t + 14 * (1 - t)), int(255 * b * t + 30 * (1 - t)), 255))
	out.append((min(255, int(255 * (r + (1 - r) * 0.45))), min(255, int(255 * (g + (1 - g) * 0.45))), min(255, int(255 * (b + (1 - b) * 0.45))), 255))
	return out


def grieta(L, tramo, rnd, largo=13):
	"""La raja en la piedra (08/12: "que se vea"): dos brazos desde los pies, anchos al nacer y afinandose, con el labio de
	piedra rota claro del lado de la luz (a trozos, como esquirlas) y ramitas que se abren a los lados. Solo donde no
	hay planta encima."""
	labio = LABIO[tramo]

	def brazo(x, y, ang, n, ancho, hijos):
		for i in range(n):
			for j in range(int(round(ancho))):
				if not L.lleno(x, y + j):
					L.px(x, y + j, B.CONTORNO)
			if not L.lleno(x, y - 1):
				L.px(x, y - 1, labio[3] if rnd.random() > 0.25 else labio[2])   # el labio de arriba, con luz
			if not L.lleno(x, y + round(ancho)) and rnd.random() < 0.7:
				L.px(x, y + round(ancho), labio[1])
			if rnd.random() < 0.15 and not L.lleno(x, y - 2):   # una esquirla suelta
				L.px(x + rnd.choice((-1, 1)), y - 2, labio[2])
			if hijos > 0 and i in (n // 3, (2 * n) // 3) and rnd.random() < 0.8:
				brazo(x, y, ang + rnd.choice((-1, 1)) * rnd.uniform(0.6, 1.0), int(n * 0.35), 1, hijos - 1)
			ang += rnd.uniform(-0.4, 0.4)
			x += math.cos(ang)
			y += math.sin(ang) * 0.5
			ancho = max(1.0, ancho - 0.14)

	brazo(PX + 0.5, PY + 0.5, math.pi + rnd.uniform(-0.25, 0.25), int(largo * rnd.uniform(0.8, 1.0)), 3.0, 1)
	brazo(PX + 0.5, PY + 0.5, rnd.uniform(-0.25, 0.25), int(largo * rnd.uniform(0.8, 1.0)), 3.0, 1)
	for _ in range(4):
		x, y = PX + rnd.uniform(-14, 14), PY + rnd.uniform(-2, 5)
		if not L.lleno(x, y):
			L.px(x, y, labio[3])
			L.px(x + 1, y, labio[1])


def brizna(L, x, y, ang, largo, ramp, rnd, grosor=1):
	for i in range(int(largo)):
		t = i / max(1, largo)
		col = ramp[min(len(ramp) - 1, 1 + int(t * (len(ramp) - 2)))]
		for g in range(grosor):
			L.px(x + g, y, col)
		ang += rnd.uniform(-0.12, 0.12) + 0.03 * (1 if math.cos(ang) > 0 else -1)
		x += math.cos(ang)
		y -= math.sin(ang)


def raiz(L, x, y, ang, largo, ramp, rnd, grueso=2.5, fibra=True):
	"""Una raiz que asoma y se vuelve a meter (un arco), con la fibra clara por dentro."""
	pts = []
	for i in range(int(largo)):
		t = i / largo
		alto = math.sin(t * math.pi) * largo * 0.42
		pts.append((x + math.cos(ang) * i, y - alto + math.sin(ang) * i * 0.3))
	for i, (px, py) in enumerate(pts):
		g = grueso * (1.0 - 0.35 * abs(i / len(pts) - 0.5) * 2)
		for j in range(-int(g), int(g) + 1):
			c = ramp[3] if j < 0 else ramp[2] if j == 0 else ramp[1]
			L.px(px, py + j * 0.6, c)
		if fibra and 2 < i < len(pts) - 2 and i % 2 == 0:
			L.px(px, py - 0.4, ramp[5])
	return pts


def hoja(L, cx, cy, ang, largo, ancho, ramp):
	"""Una hoja ancha: un ovalo orientado, con luz de arriba-izquierda y su nervio oscuro por el medio."""
	dx, dy = math.cos(ang), -math.sin(ang)
	for y in range(int(cy - largo - 2), int(cy + largo + 3)):
		for x in range(int(cx - largo - 2), int(cx + largo + 3)):
			rx, ry = x + 0.5 - cx, y + 0.5 - cy
			u = rx * dx + ry * dy            # a lo largo (0 = la base)
			v = -rx * dy + ry * dx           # a lo ancho
			if u < 0 or u > largo:
				continue
			w = ancho * math.sin(math.pi * min(1.0, u / largo * 1.05))
			if abs(v) > w:
				continue
			luz = -(rx * LUZ[0] + ry * LUZ[1]) / max(largo, 1) * 0.8 + (0.25 if v * (dx * LUZ[1] - dy * LUZ[0]) > 0 else -0.1)
			col = ramp[max(1, min(4, 3 + int(round(luz * 2))))]
			if abs(v) < 0.6 and u > 1:
				col = ramp[1]   # el nervio
			L.px(x, y, col)


def planta(nombre, color, tramo, sem):
	rnd = random.Random(sem)
	L = B.Lienzo(W, H)
	ramp = rampa_de(color)
	if nombre == "hierba_palida":
		n = rnd.randint(6, 8)
		for k in range(n):   # en abanico, cada una con su hueco (si no, el contorno las junta en una)
			f = (k - (n - 1) / 2) / ((n - 1) / 2)
			brizna(L, PX + f * 5, PY - 1, math.pi / 2 - f * 0.75 + rnd.uniform(-0.1, 0.1), rnd.uniform(9, 16), ramp, rnd)
	elif nombre == "raiz_amarga":
		lr = rnd.uniform(18, 25)
		raiz(L, PX - lr / 2, PY, rnd.uniform(-0.08, 0.12), lr, ramp, rnd, rnd.uniform(2.2, 2.9))
		for k in range(rnd.randint(2, 4)):
			hoja(L, PX + lr / 2 - 4 + k * 1.5, PY - 2, math.pi / 2 + (k - 1.5) * 0.45 + rnd.uniform(-0.2, 0.2), rnd.uniform(5, 7), 1.6, HOJA)
	elif nombre == "sanguinaria":
		n = rnd.randint(3, 5)
		angs = [0.3 + (2.55 * k / (n - 1)) + rnd.uniform(-0.18, 0.18) for k in range(n)]
		rnd.shuffle(angs)
		for ang in angs:
			hoja(L, PX, PY - 2, ang, rnd.uniform(8, 12), rnd.uniform(2.6, 3.4), ramp)
		ag = min(angs, key=lambda a: abs(a - (0.3 if rnd.random() < 0.5 else 2.85)))   # la gota, de la punta de una de los lados
		gx, gy = PX + int(math.cos(ag) * 11), PY - 2 - int(math.sin(ag) * 11) + 2
		for k in range(4):
			L.px(gx, gy + k, ramp[3] if k < 2 else ramp[5])
		L.px(gx + 1, gy + 3, ramp[4])
	elif nombre == "moho_simas":
		for k in range(rnd.randint(8, 10)):
			bx, by, br = PX + rnd.uniform(-13, 13), PY - rnd.uniform(0.5, 4), rnd.uniform(2.4, 4.2)
			B.bola(L, bx, by, br, ramp, rnd, textura=0.45)
			L.px(bx - 0.5, by - 0.5, ramp[1])   # su poro
	elif nombre == "raiz_umbria":
		raiz(L, PX - rnd.uniform(10, 13), PY + 1, rnd.uniform(0.0, 0.2), rnd.uniform(20, 25), ramp, rnd, 3.4)
		raiz(L, PX + rnd.uniform(5, 9), PY + 3, math.pi - rnd.uniform(0.3, 0.6), rnd.uniform(16, 21), ramp, rnd, 3.0)   # se cruzan
	elif nombre == "liquen_abisal":
		for y in range(PY - 5, PY + 4):
			for x in range(PX - 18, PX + 19):
				u, v = (x - PX) / 18.0, (y - PY + 0.5) / 4.4
				if u * u + v * v < 1 + 0.35 * math.sin(x * 1.3 + y * 0.7) and rnd.random() < 0.85:
					L.px(x, y, ramp[2] if rnd.random() < 0.55 else ramp[3] if v < 0 else ramp[1])
		for _ in range(22):   # las esporas sueltas
			L.px(PX + rnd.uniform(-19, 19), PY + rnd.uniform(-10, 1), ramp[5])
	elif nombre == "musgo_ciego":
		for k in range(rnd.randint(2, 3)):
			B.bola(L, PX + rnd.uniform(-5, 5), PY - rnd.uniform(3.5, 6), rnd.uniform(5.5, 8), ramp, rnd, textura=0.45)
		for _ in range(rnd.randint(2, 4)):
			ang = rnd.choice((rnd.uniform(2.2, 3.0), rnd.uniform(0.15, 0.9)))
			brizna(L, PX + math.cos(ang) * 8, PY - 7, ang, rnd.uniform(6, 10), ramp, rnd)
	elif nombre == "zarza_retorcida":
		for k in range(6):
			ang = math.pi / 2 + (k - 2.5) * 0.42 + rnd.uniform(-0.15, 0.15)
			x, y = PX, PY - 1
			for i in range(int(rnd.uniform(13, 20))):
				L.px(x, y, ramp[2])
				L.px(x + 1, y, ramp[1])
				L.px(x, y - 1, ramp[3])
				if k == 2 and i % 2 == 0:
					L.px(x, y, ramp[5])   # la fibra clara de la rama principal
				if i % 3 == 2:   # una espina
					L.px(x + (2 if math.cos(ang) >= 0 else -1), y - 1, ramp[4])
				ang += rnd.uniform(-0.5, 0.5)
				x += math.cos(ang)
				y -= math.sin(ang)
	elif nombre == "flor_de_sima":
		inclina = rnd.uniform(-0.25, 0.25)
		alto_t = rnd.uniform(17, 24)
		brizna(L, PX, PY - 1, math.pi / 2 + inclina, alto_t, HOJA, rnd, grosor=2)
		for ang, alto in ((2.5 + rnd.uniform(-0.3, 0.3), rnd.uniform(5, 8)), (0.55 + rnd.uniform(-0.3, 0.3), rnd.uniform(9, 12))):
			hoja(L, PX + 1, PY - alto, ang, rnd.uniform(6, 8), 2.2, HOJA)
		fx, fy = PX + 1 - math.cos(math.pi / 2 + inclina) * alto_t, PY - 1 - alto_t
		from arte_menas_ideas import punta
		for k in range(8):   # el estallido de petalos de mineral
			a = k / 8 * 2 * math.pi + rnd.uniform(-0.2, 0.2)
			punta(L, fx, fy, (math.cos(a), math.sin(a)), rnd.uniform(5, 7.5), 1.7, ramp)
		L.px(fx, fy, ramp[5])
		L.px(fx - 1, fy, ramp[4])
	L.contorno()
	# la GRIETA va despues del contorno: es una raja en la piedra, no una pieza con raya alrededor
	grieta(L, tramo, rnd, 22 if nombre in ("liquen_abisal", "moho_simas") else 19)
	return L


def main():
	os.makedirs(SALIDA, exist_ok=True)
	n = 0
	for tramo in ("roca", "cueva"):
		for i, (nombre, color) in enumerate(PLANTAS):
			Image.fromarray(planta(nombre, color, tramo, 1300 + i).p, "RGBA").save(os.path.join(SALIDA, "%s_%s.png" % (tramo, nombre)))
			n += 1
	print("plantas:", n, "en", SALIDA)


if __name__ == "__main__":
	main()
