# LO DE LA AMBIENTACION QUE NO SE PONE SUELTO: VA CON SU SUELO (08/12, el jefe sobre la lamina: las ruinas "puestas tal
# cual no tienen sentido: cerca de las zonas secretas o dentro, con una transicion de suelo que tenga sentido"; la seta
# "desde donde cojones sale: tiene que ser como lo de los arboles, y que tenga mas setas pequeñas, no solo una grande; en
# T2 luminosa"; cristales y seta "sobre el musgo quedan raro").
#   RODAL DE SETAS   un parche de HUMUS con hilos de micelio, una seta grande y un corro de pequeñas; en T2 luminosas, con
#                    su halo en el suelo y esporas que brillan.
#   CRISTALES        salen de SU piedra (un bulto de la roca del tramo), con alguno chico al pie: no sueltos.
#   SUELO DE RUINAS  el enlosado de una zona de ruinas (las zonas secretas): losas labradas con su junta, que hacia fuera se
#                    rompen, faltan y se deshacen en el suelo de la cueva; con musgo en las juntas en su version musgosa.
# Salen junto a los demas, en material/recolectables/cand/ambiente/<tramo>/ (los llama arte_ambiente_ideas.main).
import math
import os
import random
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arte_recolectables_ideas as B  # noqa: E402
from arte_menas_ideas import MURO_TRAMO, punta  # noqa: E402

R = B.rampa


def _ruido(h, w, rnd, paso):
	import arte_musgo
	return arte_musgo._ruido(h, w, rnd, paso)


def rodal_setas(tramo, musgo_ramp, sem):
	rnd = random.Random(sem)
	W, H = 56, 52
	L = B.Lienzo(W, H)
	luminosa = tramo == "cueva"
	if luminosa:
		som = R("#0c2a2e", "#124448", "#1a6466", "#24888a", "#40b4b0", "#9cf0e6")
		luz = (200, 255, 244, 255)
		halo = (90, 230, 210)
	else:
		som = R("#2a160e", "#48261a", "#6c3c26", "#905634", "#b47a4e", "#d8a676")
		luz = (240, 220, 192, 255)
		halo = None
	humus = R("#120d0a", "#1c1510", "#271d16", "#33271d")
	micelio = (196, 190, 176, 255) if not luminosa else (150, 230, 215, 255)
	tallo = R("#4c4440", "#7a706a", "#a89e96", "#cfc6be")
	cx, cy = W / 2, H - 9
	n = _ruido(H, W, rnd, 3)
	# el HALO (solo T2): la luz de las setas sobre el suelo, transparente, mas fuerte junto a ellas
	if halo:
		for y in range(H):
			for x in range(W):
				d = math.hypot((x - cx) / 26, (y - cy) / 12)
				if d < 1:
					L.p[y, x] = halo + (int(55 * (1 - d) ** 1.5),)
	# el parche de humus, que se deshace a puntos por fuera (como el de los arboles)
	for y in range(H):
		for x in range(W):
			u, v = (x + 0.5 - cx) / 22, (y + 0.5 - cy) / 8
			d = math.sqrt(u * u + v * v) + (n[y, x] - 0.5) * 0.35
			if d < 1 and not (d > 0.72 and rnd.random() < (d - 0.72) / 0.28):
				L.p[y, x] = humus[min(3, int(n[y, x] * 4))]
	# los hilos de micelio, blancos, por el humus
	for _ in range(7):
		a = rnd.random() * 2 * math.pi
		x, y = cx + math.cos(a) * 4, cy + math.sin(a) * 2
		for k in range(rnd.randint(6, 14)):
			a += rnd.uniform(-0.6, 0.6)
			x += math.cos(a)
			y += math.sin(a) * 0.45
			if L.lleno(x, y) and L.p[int(y), int(x), 3] == 255:
				L.px(x, y, micelio if k % 3 else humus[3])

	def seta(x, yb, alto, r):
		for k in range(alto):
			c = x + 0.8 * math.sin(k / max(alto, 1) * 2.0)
			w = max(1.0, r * 0.22 - k * 0.02)
			for i in range(int(-w), int(w) + 1):
				L.px(c + i, yb - k, B.tono(tallo, 0.8 - (i + w) / (2 * w + 0.01) * 0.6))
		top = yb - alto
		for yy in range(int(top - r * 0.6), int(top + 2)):
			for xx in range(int(x - r - 1), int(x + r + 2)):
				u, v = (xx + 0.5 - x - 0.5) / r, (yy + 0.5 - top) / (r * 0.6)
				if u * u + v * v <= 1 and yy <= top + 1:
					L.px(xx, yy, B.tono(som, 0.75 - 0.35 * u - 0.45 * v if yy < top else 0.2))
		for _ in range(max(1, int(r * 0.7))):
			xx = x + rnd.randint(-int(r * 0.6), int(r * 0.6))
			yy = top - rnd.randint(1, max(1, int(r * 0.4)))
			L.px(xx, yy, luz)

	# de atras a delante: un par chicas detras, la grande, y el corro de pequeñas delante y a los lados
	for (x, yb, alto, r) in ((18, cy - 3, 6, 3.5), (38, cy - 2, 8, 4.5)):
		seta(x, yb, alto, r)
	seta(cx - 1, cy + 1, 22, 13)
	for (x, yb, alto, r) in ((10, cy + 2, 4, 2.6), (15, cy + 5, 3, 2.0), (41, cy + 4, 5, 3.0), (47, cy + 1, 3, 2.2),
							 (34, cy + 6, 2, 1.6)):
		seta(x, yb, alto, r)
	if luminosa:   # esporas que flotan y brillan
		for _ in range(10):
			L.px(rnd.uniform(6, W - 6), rnd.uniform(4, cy - 10), (210, 255, 245, rnd.choice((160, 255))))
	# contorno solo de lo opaco (el halo no lleva raya)
	_contorno_opaco(L)
	return L


def _contorno_opaco(L):
	a = L.p[:, :, 3] == 255
	borde = np.zeros_like(a)
	h, w = a.shape
	for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
		m = np.zeros_like(a)
		m[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = a[max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)]
		borde |= m
	# el humus no lleva contorno (es suelo): solo lo que tiene cuerpo (lo que no es tierra oscura)
	cuerpo = a & (L.p[:, :, :3].astype(int).sum(axis=2) > 130)
	b2 = np.zeros_like(a)
	for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
		m = np.zeros_like(a)
		m[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = cuerpo[max(-dy, 0):h + min(-dy, 0), max(-dx, 0):w + min(-dx, 0)]
		b2 |= m
	b2 &= ~cuerpo
	L.p[b2] = B.CONTORNO


def cristales_roca(tramo, sem):
	rnd = random.Random(sem)
	L = B.Lienzo(32, 32)
	L.sombra_suelo(16, 28, 12, 3)
	ramp = R("#1e2a52", "#2e4a86", "#4a78c0", "#7ab0e8", "#b8e0ff", "#f0fbff") if tramo == "cueva" else \
		R("#2a1e48", "#46307a", "#6a4cae", "#9a7ed8", "#c8b4f2", "#f4eeff")
	for y in range(L.h):   # el halo, sin tapar
		for x in range(L.w):
			d = math.hypot((x - 16) / 15, (y - 19) / 12)
			if d < 1 and L.p[y, x, 3] < 60:
				L.p[y, x] = ramp[3][:3] + (int(38 * (1 - d)),)
	B.roca_grumo(L, 16, 23, 10, 5.5, rnd, 0.2, MURO_TRAMO[tramo])   # SU piedra
	for (x, y, alto, ancho, d) in ((16, 22, 14, 3.2, (0.05, -1.0)), (11, 23, 9, 2.4, (-0.55, -0.83)),
								   (21, 23, 10, 2.6, (0.5, -0.86)), (14, 21, 6, 1.8, (-0.25, -0.97))):
		punta(L, x, y, d, alto, ancho, ramp)
	for (x, y) in ((5, 27), (27, 28)):   # alguno chico al pie
		punta(L, x, y, (0.0, -1.0), 3, 1.2, ramp)
	return L


def suelo_ruinas(tramo, musgo_ramp, sem, musgoso=False):
	"""El enlosado de la zona de ruinas: 176x112 de arte (11x7 celdas). Losas en hiladas, labradas, con junta honda; hacia
	fuera se rompen, faltan y el borde se deshace en la cueva, con alguna piedra suelta fuera."""
	rnd = random.Random(sem)
	W, H = 176, 112
	L = B.Lienzo(W, H)
	m = MURO_TRAMO[tramo]
	piedra = m[1:] + [tuple(min(255, int(v * 1.25)) for v in m[4][:3]) + (255,)]
	n = _ruido(H, W, rnd, 6)
	# (08/12: la primera, en hiladas de ladrillo, "parecia una pared") LOSAS de suelo: cuadradas y grandes, de tamaños
	# distintos (alguna doble), con bisel (filo de arriba/izquierda en luz, de abajo/derecha en sombra) y la junta
	# oscura de la piedra, no negra.
	junta = piedra[0]
	LW, LH = 14, 12
	cols, filas = W // LW + 1, H // LH + 1
	usada = set()
	for fila in range(filas):
		for col in range(cols):
			if (col, fila) in usada:
				continue
			ancho, alto = 1, 1
			if rnd.random() < 0.25 and (col + 1, fila) not in usada:
				ancho = 2
			elif rnd.random() < 0.2:
				alto = 2
			for i in range(ancho):
				for j in range(alto):
					usada.add((col + i, fila + j))
			x0, y0 = col * LW, fila * LH
			w, h = LW * ancho, LH * alto
			cxl, cyl = x0 + w / 2, y0 + h / 2
			d = math.hypot((cxl - W / 2) / (W / 2), (cyl - H / 2) / (H / 2)) 				+ (n[min(H - 1, int(cyl)), min(W - 1, int(cxl))] - 0.5) * 0.5
			if d > 1.0 or (d > 0.68 and rnd.random() < (d - 0.68) * 2.4):
				continue   # la losa que falta (o ya es cueva)
			tono = 0.22 + rnd.random() * 0.16   # oscuras: es SUELO, no lo que hay encima
			# la rotura: en las de fuera, un bocado irregular en una esquina
			rota = d > 0.5 and rnd.random() < 0.55
			ex, ey = rnd.choice(((0, 0), (1, 0), (0, 1), (1, 1)))
			for y in range(y0, y0 + h):
				for x in range(x0, x0 + w):
					if not (0 <= x < W and 0 <= y < H):
						continue
					if x == x0 or y == y0:
						L.px(x, y, junta if not musgoso else musgo_ramp[rnd.randint(0, 2)])
						continue
					if rota:
						qx = (x - x0) / w if ex == 0 else (x0 + w - x) / w
						qy = (y - y0) / h if ey == 0 else (y0 + h - y) / h
						if qx + qy < 0.55 + (n[y, x] - 0.5) * 0.4:
							continue
					ilum = tono + (n[y, x] - 0.5) * 0.12 + (rnd.random() - 0.5) * 0.06
					if x == x0 + 1 or y == y0 + 1:
						ilum += 0.18
					elif x == x0 + w - 1 or y == y0 + h - 1:
						ilum -= 0.16
					L.px(x, y, B.tono(piedra, ilum))
			if rnd.random() < 0.22:   # una grieta que cruza la losa
				gx, gy = x0 + rnd.randint(3, w - 4), y0 + 2
				for k in range(h - 3):
					L.px(gx, gy + k, junta)
					gx += rnd.choice((-1, 0, 0, 1))
	# piedras sueltas fuera del enlosado
	for _ in range(30):
		a = rnd.random() * 2 * math.pi
		r = 0.85 + rnd.random() * 0.2
		x, y = W / 2 + math.cos(a) * W / 2 * r, H / 2 + math.sin(a) * H / 2 * r
		if 1 < x < W - 2 and 1 < y < H - 2:
			L.px(x, y, piedra[2])
			L.px(x + 1, y, piedra[0])
	if musgoso:   # musgo a manchas por las losas (donde el ruido lo pide)
		for y in range(H):
			for x in range(W):
				if L.p[y, x, 3] == 255 and n[y, x] < 0.3 and rnd.random() < 0.7:
					L.p[y, x] = musgo_ramp[min(4, 1 + int(rnd.random() * 3))]
	return L


def main(salida, musgo):
	for tramo in ("roca", "cueva"):
		d = os.path.join(salida, tramo)
		os.makedirs(d, exist_ok=True)
		hechos = {
			"rodal_setas": rodal_setas(tramo, musgo[tramo], 501),
			"cristales_roca": cristales_roca(tramo, 502),
			"suelo_ruinas": suelo_ruinas(tramo, musgo[tramo], 503),
			"suelo_ruinas_musgo": suelo_ruinas(tramo, musgo[tramo], 503, True),
		}
		for k, L in hechos.items():
			Image.fromarray(L.p, "RGBA").save(os.path.join(d, k + ".png"))
	return 8
