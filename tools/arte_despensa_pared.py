# LA SAL Y EL HONGO DE AZUFRE, PEGADOS A LA PARED POR CUALQUIER LADO (08/12, el jefe: "algunas cosas parece que salen de
# la nada, no quedan bien" -> "vale, esta bien asi"). Lo de tools/arte_despensa_ideas.py (la lamina aprobada), pero como
# las vetas (tools/arte_menas_ideas.py): un bulto de la roca del muro medio metido en la pared, y lo suyo en el lado que da
# al suelo, para cada SITIO (de que pared sale: arriba, izq, der, diag, abajo, diag_abajo; o suelta en el suelo, sobre su
# piedra). El punto que se pega al contorno de la roca es el CENTRO del lienzo (scripts/world/despensa_aspecto.gd).
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arte_recolectables_ideas as B  # noqa: E402
import arte_plantas_ideas as P  # noqa: E402
import arte_despensa_ideas as D  # noqa: E402
import arte_menas_ideas as M  # noqa: E402
from arte_menas_ideas import MURO_TRAMO, SITIOS  # noqa: E402

LADO = 48   # lienzo cuadrado; el centro es el punto del contorno


def prisma(L, x, y, d, largo, ancho, rnd):
	"""Un cristal de sal a lo largo de 'd': la cara de la luz casi blanca, la otra gris azulada, la punta blanca."""
	q = (-d[1], d[0])
	if q[0] * -0.6 + q[1] * -0.8 < 0:
		q = (-q[0], -q[1])   # q apunta a la luz
	cola = [rnd.uniform(0.0, 2.5) for _ in range(int(ancho * 4) + 3)]   # la base, rota e irregular (no en recto)
	for i in range(int(largo * 2)):
		k = i / 2.0
		w = ancho * (1.0 - 0.45 * k / largo)
		for j in range(-int(w * 2), int(w * 2) + 1):
			jj = j / 2.0
			if k < cola[min(len(cola) - 1, j + int(ancho * 2))]:
				continue
			c = D.SAL[5] if k >= largo - 1.5 else D.SAL[4] if jj > 0.3 else D.SAL[3] if jj > -0.3 else D.SAL[2]
			L.px(x + d[0] * k + q[0] * jj, y + d[1] * k + q[1] * jj, c)


def cortar(L, n, rnd):
	"""El corte de las vetas (arte_menas_ideas._cortar) en este lienzo, que es mas grande: lo de dentro de la pared se
	deshace a puntos por un borde que ondula y ahi no hay contorno."""
	viejo = M.LADO
	M.LADO = LADO
	try:
		M._cortar(L, n, rnd)
	finally:
		M.LADO = viejo


def pared(nombre, color, tramo, sitio, sem):
	rnd = random.Random(sem)
	L = B.Lienzo(LADO, LADO)
	c = LADO / 2
	ramp = P.rampa_de(color)
	n = SITIOS[sitio]
	suelo = n is None
	if suelo:
		L.sombra_suelo(c, c + 9, 13, 3)
		B.roca_grumo(L, c, c + 4, 12, 8, rnd, 0.2, MURO_TRAMO[tramo])
		borde = (c, c + 7)          # donde nace lo suyo: encima de su piedra
		t = (1.0, 0.0)
	else:
		B.roca_grumo(L, c + n[0] * 2, c + n[1] * 2, 13, 11.7, rnd, 0.14, MURO_TRAMO[tramo])   # como el de las vetas
		borde = (c + n[0] * 8, c + n[1] * 8)   # el canto del bulto que da al suelo
		t = (-n[1], n[0])           # a lo largo de la pared
	if nombre == "piedra_sal":
		# los cristales crecen HACIA FUERA de la pared y un poco hacia arriba (si no, en las paredes de los lados se
		# apilaban en una columna)
		d = (0.0, -1.0) if suelo else (n[0], n[1] - (0.45 if abs(n[1]) < 0.5 else 1.2))
		ln = math.hypot(*d)
		d = (d[0] / ln, d[1] / ln)
		ks = [rnd.uniform(-10, 10) for _ in range(rnd.randint(8, 11))]
		for s_ in sorted(ks, key=lambda q: -abs(q)):   # de fuera a dentro: los altos del centro tapan a los bajos
			largo = (13 - abs(s_) * 0.6) * rnd.uniform(0.8, 1.15)
			hondo = rnd.uniform(1.0, 4.5)   # cuanto nace dentro del bulto
			bx = borde[0] + t[0] * s_ - (0.0 if suelo else n[0] * hondo)
			by = borde[1] + t[1] * s_ - (hondo if suelo else n[1] * hondo)
			prisma(L, bx, by, d, max(4, largo + hondo), rnd.uniform(1.8, 2.6), rnd)
	else:   # hongo_azufre: repisas en escalera a lo largo del canto
		sitios = [(-6, 0, 6.5), (4, -2, 7.5), (-2, -6, 5.5), (8, -7, 4.5)]
		for s, dy, r in sitios:
			repisa_x = borde[0] + t[0] * s + rnd.uniform(-1, 1)
			repisa_y = borde[1] + t[1] * s + dy * (0.6 if not suelo and abs(n[1]) < 0.5 else 1.0)
			D.repisa(L, repisa_x, repisa_y, r, ramp, rnd)
	L.contorno()
	if not suelo:
		cortar(L, n, rnd)   # lo metido en la pared se deshace en ella, SIN raya (como las vetas)
	if nombre == "piedra_sal":   # la roca que rezuma, al pie: humeda y SIN contorno
		hum = D.HUMEDO[tramo]
		mx, my = (borde[0], borde[1] + 3) if suelo or n[1] <= 0.5 else (borde[0] + n[0] * 5, borde[1] + n[1] * 5)
		for yy in range(int(my - 4), int(my + 5)):
			for xx in range(int(mx - 15), int(mx + 16)):
				u, v = (xx - mx) / 15.0, (yy - my) / 3.8
				if u * u + v * v < 1 + 0.3 * math.sin(xx * 0.9) and not L.lleno(xx, yy) and 0 <= yy < LADO:
					L.px(xx, yy, hum[2] if v < -0.2 else hum[1] if rnd.random() < 0.8 else hum[0])
		for _ in range(5):
			x, y = mx + rnd.uniform(-12, 12), my + rnd.uniform(0, 2.5)
			if not L.lleno(x, y):
				L.px(x, y, D.SAL[1])
	else:   # el VAHO, que sube desde lo mas alto de las repisas
		alto = min((y for y in range(LADO) for x in range(LADO) if L.lleno(x, y)), default=10)
		for k in range(3):
			x, y = c + rnd.uniform(-8, 8), alto - 1 - k
			for i in range(9):
				if 0 <= y < LADO and not L.lleno(x, y):
					col = ramp[5]
					L.px(x, y, (col[0], col[1], col[2], 150 - i * 14))
				x += math.sin(i * 0.9 + k) * 0.9
				y -= 1
	return L
