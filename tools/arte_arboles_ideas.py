# IDEAS DE ARBOLES, UNO POR MADERA (08/12, el jefe: "cada tipo de arbol es un tipo"; "que los arboles salgan en zonas
# donde el suelo no sea de piedra: tierra y hierba alrededor, a no ser el arbol petrificado, que sea como madera de
# piedra"). Las nueve maderas del taller (materiales_taller._MADERAS), cada una su arbol y su silueta:
#   T1  comun = roble de copa redonda    de_veta = copa plana en pisos, corteza a rayas    anillada = esbelto, corteza clara a anillos
#   T2  dura  = tronco gordisimo, raices de contrafuerte    ferrea = gris metal, ramas en angulo, hoja de oxido
#       petrificada = de piedra, sin hoja, rajado y con cristales (sale en la PIEDRA, sin tierra)
#   T3  negra = corteza negra, hebras violeta que cuelgan    calcinada = quemado, grietas de brasa, ceniza
#       latente = palido, pisos azul noche con yemas que brillan
# Y el PARCHE de tierra y hierba que va debajo de los que no son de piedra. Salen en material/recolectables/cand/arboles/.
#   py -3.14 tools/arte_arboles_ideas.py
import math
import os
import random
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arte_recolectables_ideas as B  # noqa: E402

SALIDA = os.path.join(B.SALIDA, "arboles")
R = B.rampa
W, H = 48, 62   # lienzo de cada arbol (arte); los pies en (24, 58)
PX, PY = 24, 58


def rama(L, x, y, ang, largo, grueso, ramp, rnd, hijos=0, abre=0.6, encoge=0.68):
	"""Rama recta con grosor que baja; si hijos > 0, se abre en dos al final (las de los arboles sin hoja)."""
	for k in range(int(largo)):
		t = k / max(largo, 1)
		g = max(1.0, grueso * (1 - t * 0.5))
		cx, cy = x + math.cos(ang) * k, y - math.sin(ang) * k
		for j in range(-int(g / 2), int(g / 2 + 0.5) + 1):
			c = ramp[3] if j < 0 else ramp[2] if j == 0 else ramp[1]
			L.px(cx + j * math.sin(ang), cy + j * math.cos(ang), c)
	fx, fy = x + math.cos(ang) * largo, y - math.sin(ang) * largo
	if hijos > 0:
		for s in (-1, 1):
			rama(L, fx, fy, ang + s * abre * (0.8 + rnd.random() * 0.4), largo * encoge, grueso * 0.7, ramp, rnd, hijos - 1, abre, encoge)
	return fx, fy


def brillos(L, puntos, ramp, rnd, n=4):
	for cx, cy, r in puntos:
		for _ in range(n):
			x, y = cx - rnd.randint(1, max(1, int(r * 0.6))), cy - rnd.randint(0, max(1, int(r * 0.5)))
			if L.lleno(x, y):
				L.px(x, y, ramp[-1])
				L.px(x + 1, y, ramp[-2])


def nuevo():
	L = B.Lienzo(W, H)
	L.sombra_suelo(PX, PY, 15, 3)
	return L


# ---------------------------------------------------------------- T1

def comun(sem):
	rnd = random.Random(sem)
	L = nuevo()
	hoja = R("#0e1a15", "#16291f", "#1f3a2a", "#2b5236", "#3c6b40", "#5a8c4c")
	cort = R("#1d130f", "#2e1f17", "#432c1f", "#5c3e2a", "#77533a")
	B.tronco(L, PX, PY, PY - 26, 7, 4, 1.5, cort, rnd)
	B.raices(L, PX, PY - 1, cort, [(-1, 5), (1, 6)])
	bolas = [(17, 29, 8), (31, 29, 8), (24, 21, 10), (14, 21, 7), (34, 21, 7), (24, 32, 7), (24, 13, 7)]
	for cx, cy, r in bolas:
		B.bola(L, cx, cy, r, hoja, rnd, textura=0.35)
	brillos(L, bolas[:5], hoja, rnd)
	L.contorno()
	return L


def de_veta(sem):
	rnd = random.Random(sem)
	L = nuevo()
	hoja = R("#14200f", "#213417", "#334a1e", "#4a6326", "#647d32", "#86a046")
	cort = R("#2a1a10", "#4a2f1c", "#6e4a2c", "#93693f", "#b98c58")
	# corteza a rayas: el tronco y encima las vetas claras/oscuras en vertical
	B.tronco(L, PX, PY, PY - 34, 6, 4, -1.0, cort, rnd, grietas=False)
	for y in range(PY - 34, PY + 1):
		for x in (PX - 2, PX + 1):
			if (y // 3 + x) % 2 == 0:
				L.px(x + int(round(-1.0 * math.sin((PY - y) / 34 * math.pi * 1.2))), y, cort[4] if x < PX else cort[0])
	B.raices(L, PX, PY - 1, cort, [(-1, 4), (1, 4)])
	# copa plana en tres pisos de nube (tipo acacia)
	for (cy, rx, ry, dx) in ((PY - 34, 19, 4.5, 0), (PY - 41, 14, 4, -3), (PY - 47, 9, 3.5, 2)):
		for y in range(int(cy - ry), int(cy + ry) + 1):
			for x in range(int(PX + dx - rx), int(PX + dx + rx) + 1):
				u, v = (x - PX - dx) / rx, (y - cy) / ry
				if u * u + v * v <= 1 + 0.15 * math.sin(x * 1.3):
					ilum = 0.6 - 0.45 * v - 0.2 * u + (rnd.random() - 0.5) * 0.3
					if v > 0.55:
						ilum -= 0.35
					L.px(x, y, B.tono(hoja, ilum))
	L.contorno()
	return L


def anillada(sem):
	rnd = random.Random(sem)
	L = nuevo()
	hoja = R("#1a2a12", "#2a4119", "#3f5e22", "#5a7f2e", "#7da23e", "#a8c85c")
	cort = R("#5e5a52", "#8e897d", "#b8b2a4", "#dcd6c6", "#f2eee2")
	B.tronco(L, PX, PY, PY - 44, 4, 3, 1.0, cort, rnd, grietas=False)
	# los anillos oscuros
	for y in range(PY - 44, PY + 1):
		if (y * 7) % 5 == 0:
			cx = PX + 1.0 * math.sin((PY - y) / 44 * math.pi * 1.2)
			for x in range(int(cx - 1.5), int(cx + 1.5) + 1):
				L.px(x, y, R("#2a2722")[0] if rnd.random() < 0.8 else cort[1])
	B.raices(L, PX, PY - 1, cort, [(-1, 3), (1, 3)])
	rama(L, PX, PY - 30, 2.4, 8, 1.5, cort, rnd)
	rama(L, PX + 1, PY - 34, 0.7, 8, 1.5, cort, rnd)
	# copa ligera: racimos pequeños sueltos, dejando ver ramas
	bolas = [(PX - 8, PY - 36, 5), (PX + 8, PY - 40, 5), (PX - 3, PY - 46, 6), (PX + 4, PY - 52, 5), (PX - 9, PY - 46, 4),
			 (PX + 10, PY - 48, 4)]
	for cx, cy, r in bolas:
		B.bola(L, cx, cy, r, hoja, rnd, textura=0.4)
	brillos(L, bolas, hoja, rnd, 2)
	L.contorno()
	return L


# ---------------------------------------------------------------- T2

def dura(sem):
	rnd = random.Random(sem)
	L = nuevo()
	hoja = R("#0b1514", "#10211e", "#173029", "#204437", "#2d5a45", "#417256")
	cort = R("#1a120e", "#2b1d16", "#3e2b20", "#55402e", "#6c5340")
	B.tronco(L, PX, PY, PY - 22, 13, 9, 0.5, cort, rnd)
	# contrafuertes: raices como aletas
	for s in (-1, 1):
		for k in range(9):
			x = PX + s * (6 + k)
			alto = max(0, 7 - k)
			for y in range(PY - alto, PY + 1):
				L.px(x, y, cort[3] if s < 0 else cort[1])
	bolas = [(14, 22, 11), (34, 22, 11), (24, 14, 12), (24, 26, 9)]
	for cx, cy, r in bolas:
		B.bola(L, cx, cy, r, hoja, rnd, textura=0.25)
	brillos(L, bolas[:3], hoja, rnd, 3)
	L.contorno()
	return L


def ferrea(sem):
	rnd = random.Random(sem)
	L = nuevo()
	cort = R("#1e2026", "#363a44", "#555a66", "#7a808c", "#a4aab4")
	oxido = R("#3a1a10", "#5e2a16", "#8a3c1c", "#b4552a", "#d8784a", "#f0a070")
	B.tronco(L, PX, PY, PY - 30, 6, 4, 0.0, cort, rnd, grietas=False)
	for _ in range(8):   # manchas de oxido en la corteza
		L.px(PX + rnd.randint(-2, 2), rnd.randint(PY - 28, PY - 2), oxido[2])
	B.raices(L, PX, PY - 1, cort, [(-1, 4), (1, 5)])
	puntas = []
	for ang, lar in ((2.2, 11), (1.0, 12), (1.6, 10)):
		fx, fy = rama(L, PX, PY - 28, ang, lar, 2.5, cort, rnd)
		for s in (-1, 1):
			gx, gy = rama(L, fx, fy, ang + s * 0.7, 6, 1.5, cort, rnd)
			puntas.append((gx, gy))
	for gx, gy in puntas:   # matas sueltas de hoja de oxido
		B.bola(L, gx, gy, 3.5, oxido, rnd, textura=0.4)
	L.contorno()
	return L


def petrificada(sem):
	rnd = random.Random(sem)
	L = nuevo()
	piedra = R("#26232c", "#3d3945", "#58535f", "#77717e", "#98919d", "#bab3bd")
	cristal = R("#1e3a46", "#2e5e6e", "#4a8a96", "#78bcc0", "#b4e6e2", "#e8fffb")
	B.tronco(L, PX, PY, PY - 34, 8, 5, 1.0, piedra, rnd)
	# rajas horizontales, como capas de piedra
	for y in range(PY - 33, PY, 4):
		for x in range(PX - 4, PX + 5):
			if rnd.random() < 0.6 and L.lleno(x, y):
				L.px(x, y, piedra[0])
	B.raices(L, PX, PY - 1, piedra, [(-1, 5), (1, 6)])
	# ramas rotas: muñones cortos, sin hoja
	for ang, lar, y0 in ((2.5, 14, 26), (0.7, 15, 30), (1.75, 9, 33), (2.9, 7, 18)):
		fx, fy = rama(L, PX, PY - y0, ang, lar, 4, piedra, rnd)
		rama(L, fx, fy, ang - 0.6, 5, 2, piedra, rnd)
	# cristales donde se partio
	from arte_menas_ideas import punta
	punta(L, PX - 1, PY - 34, (0.0, -1.0), 6, 1.8, cristal)
	punta(L, PX + 3, PY - 33, (0.5, -0.86), 4, 1.4, cristal)
	punta(L, PX - 5, PY - 1, (-0.7, -0.7), 3, 1.2, cristal)
	L.contorno()
	return L


# ---------------------------------------------------------------- T3

def negra(sem):
	rnd = random.Random(sem)
	L = nuevo()
	hoja = R("#140c1c", "#22142e", "#341e46", "#4a2c60", "#66407e", "#8c5ea2")
	cort = R("#0a090c", "#151318", "#211e26", "#2f2b36", "#403b48")
	B.tronco(L, PX, PY, PY - 30, 6, 3, -2.0, cort, rnd)
	B.raices(L, PX, PY - 1, cort, [(-1, 4), (1, 5)])
	B.bola(L, PX, PY - 42, 12, hoja, rnd, textura=0.3)
	for x in range(PX - 15, PX + 16):
		dx = (x - PX) / 16.0
		y0 = int(PY - 42 + 10 * math.sqrt(max(0.0, 1 - dx * dx)) - 2)
		largo = int(8 + 14 * (1 - abs(dx)) * rnd.random() + 4)
		if abs(x - PX) < 4:
			largo //= 2
		for k in range(largo):
			sway = int(round(math.sin((k + x) * 0.5) * 0.6))
			c = hoja[3 if k < largo * 0.3 else 2 if k < largo * 0.7 else 1]
			L.px(x + sway, y0 + k, c)
		if rnd.random() < 0.35:
			L.px(x, y0 + largo, B.hexa("#e0a8ff"))
	L.contorno()
	return L


def calcinada(sem):
	rnd = random.Random(sem)
	L = nuevo()
	carbon = R("#0c0a0a", "#1a1514", "#2a2220", "#3c312d", "#52453f")
	brasa = [B.hexa("#ff5a1a"), B.hexa("#ffa040"), B.hexa("#ffd890")]
	# ceniza al pie
	for _ in range(60):
		a, r = rnd.random() * 6.28, rnd.random()
		L.px(PX + math.cos(a) * r * 12, PY - 1 + math.sin(a) * r * 2.5, R("#5a5552", "#7a7470")[rnd.randint(0, 1)])
	B.tronco(L, PX, PY, PY - 28, 7, 4, 2.0, carbon, rnd)
	B.raices(L, PX, PY - 1, carbon, [(-1, 4), (1, 4)])
	rama(L, PX + 1, PY - 26, 2.1, 12, 3, carbon, rnd, hijos=2, abre=0.5)
	rama(L, PX + 1, PY - 27, 0.9, 11, 3, carbon, rnd, hijos=2, abre=0.5)
	rama(L, PX + 1, PY - 28, 1.55, 9, 2.5, carbon, rnd, hijos=1, abre=0.4)
	# grietas de brasa en el tronco
	for _ in range(3):
		x, y = PX + rnd.randint(-2, 2), rnd.randint(PY - 24, PY - 4)
		for k in range(5):
			L.px(x, y + k, brasa[0] if k in (0, 4) else brasa[1 + (k == 2)])
			x += rnd.choice((-1, 0, 0, 1))
	L.contorno()
	return L


def latente(sem):
	rnd = random.Random(sem)
	L = nuevo()
	hoja = R("#0a0f1e", "#111a33", "#18264a", "#223562", "#2f487c", "#43609a")
	cort = R("#3a3e4a", "#5c6272", "#828a9c", "#a8b0c2", "#ccd4e4")
	yema = [B.hexa("#7ff0ff"), B.hexa("#d6ffff")]
	B.tronco(L, PX, PY, PY - 12, 5, 4, 0.0, cort, rnd, grietas=False)
	B.raices(L, PX, PY - 1, cort, [(-1, 4), (1, 4)])
	for base, semi in ((PY - 10, 17), (PY - 20, 14), (PY - 30, 11), (PY - 39, 8), (PY - 47, 5)):
		alto = 13
		for y in range(base - alto, base + 1):
			t = (y - (base - alto)) / alto
			w = semi * t
			for x in range(int(PX - w), int(PX + w) + 1):
				u = (x - (PX - w)) / max(2 * w, 1)
				ilum = 0.9 - u * 0.8 - (1 - t) * 0.1 - (0.35 if y >= base - 1 else 0)
				L.px(x, y, B.tono(hoja, ilum))
		for x in range(int(PX - semi) + 1, int(PX + semi), 4):   # las yemas que brillan, al borde de cada piso
			L.px(x, base, yema[0])
			L.px(x, base - 1, yema[1])
	L.contorno()
	return L


# ---------------------------------------------------------------- el parche de tierra y hierba

def parche(sem, ancho=60, alto=22):
	rnd = random.Random(sem)
	L = B.Lienzo(ancho, alto)
	tierra = R("#21170f", "#2f2116", "#3e2d1e", "#4e3a27")
	hierba = R("#16260f", "#223a16", "#30501d", "#436a26", "#5c8634")
	cx, cy = ancho / 2, alto / 2
	for y in range(alto):
		for x in range(ancho):
			u, v = (x + 0.5 - cx) / (ancho / 2), (y + 0.5 - cy) / (alto / 2)
			ang = math.atan2(v, u)
			borde = 0.82 + 0.12 * math.sin(ang * 3 + sem) + 0.08 * math.sin(ang * 7)
			d = math.sqrt(u * u + v * v)
			if d > borde:
				continue
			# hacia el borde se deshace a puntos (no hay raya): mas hueco cuanto mas fuera
			if d > borde - 0.22 and rnd.random() < (d - (borde - 0.22)) / 0.22:
				continue
			L.px(x, y, tierra[rnd.randint(0, 3)] if rnd.random() < 0.9 else tierra[3])
	# matas de hierba por encima, mas espesas hacia el centro
	for _ in range(int(ancho * alto * 0.1)):
		x, y = rnd.uniform(2, ancho - 3), rnd.uniform(2, alto - 2)
		u, v = (x - cx) / (ancho / 2), (y - cy) / (alto / 2)
		if u * u + v * v > 0.7 or not L.lleno(x, y):
			continue
		for k in range(rnd.randint(1, 3)):
			L.px(x + rnd.choice((-1, 0, 1)) * (k > 0), y - k, hierba[min(4, 1 + k + rnd.randint(0, 1))])
	# alguna piedrecita
	for _ in range(3):
		x, y = rnd.uniform(4, ancho - 5), rnd.uniform(3, alto - 3)
		if L.lleno(x, y):
			L.px(x, y, B.ROCA_MURO[3])
			L.px(x + 1, y, B.ROCA_MURO[1])
	return L


ARBOLES = [("t1_comun", comun), ("t1_de_veta", de_veta), ("t1_anillada", anillada),
		   ("t2_dura", dura), ("t2_ferrea", ferrea), ("t2_petrificada", petrificada),
		   ("t3_negra", negra), ("t3_calcinada", calcinada), ("t3_latente", latente)]


def main():
	os.makedirs(SALIDA, exist_ok=True)
	for i, (n, f) in enumerate(ARBOLES):
		Image.fromarray(f(31 + i).p, "RGBA").save(os.path.join(SALIDA, n + ".png"))
	for i in range(3):
		Image.fromarray(parche(70 + i).p, "RGBA").save(os.path.join(SALIDA, "parche_%d.png" % i))
	print("arboles:", len(ARBOLES), "+ 3 parches en", SALIDA)


if __name__ == "__main__":
	main()
