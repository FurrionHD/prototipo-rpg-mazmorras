# IDEAS DE OBJETOS DE AMBIENTACION (08/12, el jefe: "que la mazmorra no este vacia"; "un hueso en los suelos con musgo
# tendra musgo, si no sera un hueso normal"; "que tengan que ver con los pisos: donde solo hay ratas, un aventurero, una
# rata; mas abajo mas cosas en base a lo que hay"). Cuatro familias:
#   ROCA Y CRISTAL  piedras sueltas, estalagmita, racimo de cristal
#   VIDA VEGETAL    seta gigante, helecho, raices que cuelgan de la pared
#   RESTOS          los de QUIEN VIVE en el tramo: T1 (pisos 1-6) rata y aventurero; T2 (7+, la cueva de los insectos)
#                   caparazon vacio y capullo en su telaraña; en los dos, arma rota y cofre podrido
#   RUINAS          columna rota, losa tallada, escombros de sillar
# Cada uno en la piedra y el musgo DE SU TRAMO (TerrenoSprites: muro y musgo de "roca" y de "cueva"), y lo que yace en el
# suelo tambien CON MUSGO (para los suelos con musgo). Salen en material/recolectables/cand/ambiente/<tramo>/.
#   py -3.14 tools/arte_ambiente_ideas.py
import math
import os
import random
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arte_recolectables_ideas as B  # noqa: E402
from arte_menas_ideas import MURO_TRAMO, _de_godot, punta  # noqa: E402
import arte_musgo  # noqa: E402

SALIDA = os.path.join(B.SALIDA, "ambiente")
R = B.rampa
MUSGO = {
	"roca": _de_godot((0.090, 0.170, 0.110), (0.120, 0.225, 0.135), (0.160, 0.290, 0.165), (0.205, 0.355, 0.195),
		(0.260, 0.430, 0.230)),
	"cueva": _de_godot((0.075, 0.190, 0.170), (0.110, 0.270, 0.235), (0.155, 0.360, 0.305), (0.205, 0.450, 0.375),
		(0.270, 0.560, 0.455)),
}
HUESO = R("#3e382f", "#6a604f", "#968a73", "#c2b69c", "#e4dac4")
OXIDO = R("#2a140c", "#4a2414", "#723a1e", "#985230", "#b8744a")
MADERA_VIEJA = R("#1a120c", "#2c1f15", "#40301f", "#56422c", "#6c573c")
HIERRO_VIEJO = R("#1a1a1e", "#2e2f36", "#4a4c56", "#6c707c", "#9298a4")


def lienzo(w, h, sombra=True, rx=None):
	L = B.Lienzo(w, h)
	if sombra:
		L.sombra_suelo(w / 2, h - 3, rx or w * 0.38, 2.5)
	return L


def linea(L, x0, y0, x1, y1, c, grueso=1):
	n = int(max(abs(x1 - x0), abs(y1 - y0)) * 2) + 1
	for k in range(n + 1):
		t = k / n
		x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
		for g in range(grueso):
			L.px(x, y + g, c)


def elipse(L, cx, cy, rx, ry, ramp, luz=True):
	for y in range(int(cy - ry), int(cy + ry) + 1):
		for x in range(int(cx - rx), int(cx + rx) + 1):
			u, v = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
			if u * u + v * v <= 1:
				L.px(x, y, B.tono(ramp, (0.65 - 0.3 * u - 0.35 * v) if luz else 0.5))


def con_musgo(L, ramp, sem, cuanto=0.75):
	"""El musgo se agarra ARRIBA de lo que yace en el suelo: la cara de arriba de cada columna de pixeles y unas manchas
	que bajan; y alguna mata que asoma por encima."""
	rnd = random.Random(sem)
	M = B.Lienzo(L.w, L.h)
	M.p = L.p.copy()
	cont = B.CONTORNO[:3]
	for x in range(L.w):
		primero = None
		for y in range(L.h):
			px = L.p[y, x]
			if px[3] == 255 and tuple(px[:3]) != cont and tuple(px[:3]) != (8, 6, 12):
				primero = y
				break
		if primero is None or rnd.random() > cuanto + 0.2:
			continue
		baja = rnd.randint(1, 3)
		for k in range(baja):
			y = primero + k
			if y < L.h and L.p[y, x][3] == 255 and tuple(L.p[y, x][:3]) != cont:
				M.p[y, x] = ramp[min(4, 3 - k + rnd.randint(0, 1))]
		if rnd.random() < 0.25 and primero >= 2:   # una mata que asoma
			M.px(x, primero - 1, ramp[3])
			if rnd.random() < 0.5:
				M.px(x, primero - 2, ramp[4])
	# alguna mancha suelta por los lados
	for _ in range(int(L.w * L.h * 0.02 * cuanto)):
		x, y = rnd.randrange(L.w), rnd.randrange(L.h)
		if L.p[y, x][3] == 255 and tuple(L.p[y, x][:3]) != cont:
			M.p[y, x] = ramp[rnd.randint(1, 3)]
	return M


# ---------------------------------------------------------------- ROCA Y CRISTAL

def piedras(tramo, sem):
	rnd = random.Random(sem)
	L = lienzo(30, 20)
	roca = MURO_TRAMO[tramo]
	B.roca_grumo(L, 11, 12, 7, 5, rnd, 0.2, roca)
	B.roca_grumo(L, 21, 14, 5, 3.5, rnd, 0.25, roca)
	B.roca_grumo(L, 5, 15, 2.5, 2, rnd, 0.3, roca)
	B.roca_grumo(L, 25, 9, 2, 1.6, rnd, 0.3, roca)
	L.contorno()
	return L


def estalagmita(tramo, sem):
	rnd = random.Random(sem)
	L = lienzo(22, 34)
	roca = MURO_TRAMO[tramo]
	B.roca_grumo(L, 11, 29, 8, 3, rnd, 0.2, roca)
	for (x, alto, ancho) in ((11, 26, 5.5), (6, 12, 3.0), (16, 15, 3.2)):
		for k in range(alto):
			t = k / alto
			w = ancho * (1 - t) ** 0.9
			for i in range(int(-w), int(w) + 1):
				u = (i + w) / max(2 * w, 1)
				ilum = 0.95 - u * 0.8 + (0.12 if (k // 3) % 2 == 0 else 0.0)   # los anillos del goteo
				L.px(x + i, 29 - k, B.tono(roca, ilum))
		if tramo == "cueva":   # humeda: la gota que brilla
			L.px(x - 1, 29 - alto + 3, B.hexa("#bfe8ff"))
	L.contorno()
	return L


def cristales(tramo, sem):
	L = lienzo(24, 26)
	ramp = R("#1e2a52", "#2e4a86", "#4a78c0", "#7ab0e8", "#b8e0ff", "#f0fbff") if tramo == "cueva" else \
		R("#2a1e48", "#46307a", "#6a4cae", "#9a7ed8", "#c8b4f2", "#f4eeff")
	# el halo: un circulo de luz transparente
	for y in range(L.h):
		for x in range(L.w):
			d = math.hypot((x - 12) / 11, (y - 15) / 9)
			if d < 1 and L.p[y, x, 3] < 60:
				L.p[y, x] = ramp[3][:3] + (int(40 * (1 - d)),)
	for (x, alto, ancho, d) in ((12, 13, 3.0, (0.0, -1.0)), (8, 8, 2.2, (-0.5, -0.86)), (16, 9, 2.4, (0.45, -0.9)),
								(11, 5, 1.6, (-0.2, -1.0))):
		punta(L, x, 22, d, alto, ancho, ramp)
	return L


# ---------------------------------------------------------------- VIDA VEGETAL

def seta_gigante(tramo, sem):
	rnd = random.Random(sem)
	L = lienzo(40, 50, rx=12)
	tallo = R("#4c4440", "#7a706a", "#a89e96", "#cfc6be")
	if tramo == "cueva":
		som = R("#0c2a2e", "#124448", "#1a6466", "#24888a", "#40b4b0", "#9cf0e6")
		luz = B.hexa("#c8fff4")
	else:
		som = R("#2a160e", "#48261a", "#6c3c26", "#905634", "#b47a4e", "#d8a676")
		luz = B.hexa("#f0dcc0")
	for k in range(26):   # el tallo, algo curvo, mas gordo abajo
		y = 46 - k
		cx = 20 + 2.0 * math.sin(k / 26 * 2.2)
		w = 3.5 - k * 0.05
		for i in range(int(-w), int(w) + 1):
			L.px(cx + i, y, B.tono(tallo, 0.8 - (i + w) / (2 * w) * 0.6))
	for i in range(-5, 6):   # el pie que se abre
		L.px(20 + i, 47, tallo[1])
	# el sombrero: media elipse ancha, con laminas debajo
	cy = 20
	for y in range(cy - 11, cy + 4):
		for x in range(3, 38):
			u, v = (x + 0.5 - 20.5) / 17.5, (y + 0.5 - cy) / 11
			if u * u + v * v <= 1 and y <= cy + 1:
				ilum = 0.75 - 0.35 * u - 0.45 * v
				L.px(x, y, B.tono(som, ilum))
	for x in range(5, 37):   # las laminas de debajo
		if x % 2 == 0:
			linea(L, x, cy + 2, 20 + (x - 20) * 0.7, cy + 4, som[1])
	for _ in range(9):   # motas (en la cueva, que brillan)
		x, y = rnd.randint(8, 32), rnd.randint(cy - 9, cy - 1)
		u, v = (x - 20.5) / 17.5, (y - cy) / 11
		if u * u + v * v < 0.8:
			L.px(x, y, luz)
			L.px(x + 1, y, som[4])
	L.contorno()
	return L


def helecho(tramo, sem):
	"""Un helecho de cueva: frondas que SUBEN y se arquean hacia fuera, cada una con sus hojuelas a los dos lados."""
	rnd = random.Random(sem)
	L = lienzo(36, 32, rx=9)
	hoja = MUSGO[tramo] + [tuple(min(255, int(v * 1.35)) for v in MUSGO[tramo][4][:3]) + (255,)]
	for ang in (0.55, 0.95, 1.3, 1.6, 1.9, 2.25, 2.6):
		largo = 16 + rnd.randint(-2, 4) - int(abs(ang - 1.57) * 4)
		x, y = 18.0, 29.0
		a = ang
		for k in range(largo):
			t = k / largo
			a += (0.045 if ang > 1.57 else -0.045) * (0.3 + t)   # se arquea hacia fuera
			x += math.cos(a)
			y -= math.sin(a)
			L.px(x, y, hoja[1] if t > 0.8 else hoja[2])
			if 1 < k < largo - 1:
				lado = 2.6 * (1 - t) + 0.8
				for s_ in (-1, 1):   # las hojuelas, mas largas abajo, la de la luz mas clara
					hx, hy = x + math.sin(a) * lado * s_, y + math.cos(a) * lado * s_
					linea(L, x, y, hx, hy + 0.6, hoja[4 if s_ < 0 else 3] if k % 2 == 0 else hoja[3 if s_ < 0 else 2])
		L.px(x, y, hoja[5])
	L.contorno()
	return L


def raices_pared(tramo, sem):
	"""Raices que CUELGAN de la pared de arriba: el lienzo se pega por arriba al contorno de la roca."""
	rnd = random.Random(sem)
	L = B.Lienzo(32, 30)
	raiz = R("#1e140e", "#33241a", "#4a3626", "#634a34", "#7c6046")
	for x0 in (4, 9, 13, 18, 22, 27):
		largo = rnd.randint(10, 26)
		x = float(x0)
		grueso = 2 if largo > 18 else 1
		for k in range(largo):
			x += math.sin(k * 0.4 + x0) * 0.45
			for g in range(grueso if k < largo * 0.6 else 1):
				L.px(x + g, k, raiz[3 if g == 0 else 1])
			if rnd.random() < 0.08:   # una raicilla que sale de lado
				for j in range(3):
					L.px(x + (j + 1) * (1 if x0 % 2 else -1), k + j, raiz[2])
	L.contorno()
	L.p[0:2, :, :] = 0
	return L


# ---------------------------------------------------------------- RESTOS

def hueso(L, x0, y0, x1, y1):
	linea(L, x0, y0, x1, y1, HUESO[3])
	linea(L, x0, y0 + 1, x1, y1 + 1, HUESO[1])
	for (x, y) in ((x0, y0), (x1, y1)):
		L.px(x - 1, y - 1, HUESO[4])
		L.px(x, y - 1, HUESO[3])
		L.px(x - 1, y, HUESO[3])
		L.px(x + 1, y + 1, HUESO[1])


def craneo(L, cx, cy, r, mira=1):
	elipse(L, cx, cy, r, r * 0.85, HUESO)
	for y in range(int(cy + r * 0.5), int(cy + r * 1.1)):   # la mandibula
		for x in range(int(cx - r * 0.6), int(cx + r * 0.6) + 1):
			L.px(x, y, HUESO[2] if (x + y) % 3 else HUESO[1])
	L.px(cx - r * 0.4 + mira, cy, B.CONTORNO)   # las cuencas
	L.px(cx + r * 0.3 + mira, cy, B.CONTORNO)
	L.px(cx - r * 0.4 + mira, cy + 1, B.CONTORNO)
	L.px(cx + r * 0.3 + mira, cy + 1, B.CONTORNO)
	L.px(cx + mira * 0.5, cy + r * 0.45, HUESO[0])


def restos_rata(tramo, sem):
	L = lienzo(28, 16)
	# el craneo alargado de rata, con sus dientes
	elipse(L, 7, 9, 4, 2.6, HUESO)
	L.px(3, 10, HUESO[4])
	L.px(3, 11, HUESO[4])
	L.px(6, 8, B.CONTORNO)
	# la columna (vertebras a puntos) y la cola fina
	for k in range(9):
		x = 12 + k * 1.3
		y = 9 + math.sin(k * 0.6) * 1.2
		L.px(x, y, HUESO[3] if k % 2 == 0 else HUESO[2])
		if k % 2 == 0 and k < 6:   # costillas
			L.px(x, y - 1, HUESO[2])
			L.px(x, y + 1, HUESO[1])
	for k in range(7):
		L.px(24 + k * 0.6, 9 + k * 0.5, HUESO[1])
	L.contorno()
	return L


def restos_aventurero(tramo, sem):
	L = lienzo(44, 24)
	# la espada oxidada, tirada
	linea(L, 22, 6, 40, 14, OXIDO[3])
	linea(L, 22, 7, 40, 15, OXIDO[1])
	linea(L, 19, 3, 24, 10, HIERRO_VIEJO[2], 1)   # la cruz
	linea(L, 17, 5, 22, 6, MADERA_VIEJA[3], 2)   # el puño
	# las costillas y la columna
	for k in range(5):
		x = 12 + k * 3
		linea(L, x, 12, x - 2, 19, HUESO[3])
		linea(L, x + 1, 12, x + 3, 19, HUESO[2])
	linea(L, 10, 15, 26, 15, HUESO[2])
	hueso(L, 27, 17, 35, 20)   # un fémur
	craneo(L, 7, 12, 4)
	# el casco abollado al lado
	for y in range(15, 21):
		for x in range(36, 43):
			if (x - 39.5) ** 2 / 12 + (y - 20) ** 2 / 25 <= 1:
				L.px(x, y, B.tono(HIERRO_VIEJO, 0.8 - (x - 36) / 8))
	L.px(38, 17, OXIDO[2])
	L.contorno()
	return L


def caparazon(tramo, sem):
	"""El caparazon VACIO de un escarabajo (la cueva de los insectos): las dos alas duras abiertas, irisadas."""
	L = lienzo(32, 22)
	irid = R("#0a1414", "#12282a", "#1a4040", "#2a5e52", "#3e7e66", "#7ac0a0")
	for lado in (-1, 1):
		cx = 16 + lado * 5
		for y in range(5, 19):
			for x in range(cx - 6, cx + 7):
				u, v = (x - cx) / 6, (y - 12) / 7
				if u * u + v * v <= 1 and (x - 16) * lado >= 0:
					ilum = 0.7 - 0.3 * u * lado - 0.4 * v
					if abs(x - cx) == 2:
						ilum += 0.25   # las estrias
					L.px(x, y, B.tono(irid, ilum))
	for (x0, y0, x1, y1) in ((8, 15, 3, 19), (24, 15, 29, 19), (9, 10, 4, 7), (23, 10, 28, 7)):   # patas sueltas
		linea(L, x0, y0, x1, y1, irid[1])
	L.contorno()
	return L


def capullo_telarana(tramo, sem):
	"""En la ESQUINA de dos paredes: la telaraña con su capullo (lo que la araña guarda para luego)."""
	rnd = random.Random(sem)
	L = B.Lienzo(40, 40)
	hilo = (230, 232, 240, 150)
	for ang in (0.08, 0.4, 0.75, 1.1, 1.45):   # los radios desde la esquina (arriba a la izquierda)
		for k in range(40):
			L.px(math.cos(ang) * k, math.sin(ang) * k, hilo)
	for r in (8, 15, 22, 30):   # las vueltas, combadas
		for k in range(60):
			a = 0.08 + (1.45 - 0.08) * k / 59
			rr = r + 1.5 * math.sin(a * 4.5) + 1.0
			L.px(math.cos(a) * rr, math.sin(a) * rr, hilo)
	# el capullo colgando de un hilo
	for y in range(18, 24):
		L.px(24, y, hilo)
	capullo = R("#6a6a70", "#9a9aa2", "#c4c4cc", "#e6e6ee")
	for y in range(24, 35):
		for x in range(20, 29):
			u, v = (x - 24) / 3.6, (y - 29.5) / 5.5
			if u * u + v * v <= 1:
				ilum = 0.7 - 0.4 * u - 0.3 * v + (0.2 if (y + x // 2) % 3 == 0 else 0)
				L.px(x, y, B.tono(capullo, ilum))
	return L


def arma_rota(tramo, sem):
	"""(08/12, el jefe: "parece una L") Una espada partida, CLAVADA casi de pie con su puño y su cruz arriba (que se lea
	espada), y un escudo redondo tirado al lado, abollado y oxidado. El trozo de la punta, aparte y suelto."""
	rnd = random.Random(sem)
	L = lienzo(34, 40, rx=13)
	# el escudo, tirado detras a la derecha: un ovalo de madera con su cerco y su umbo
	for y in range(24, 37):
		for x in range(16, 33):
			u, v = (x - 24.5) / 8.5, (y - 30.5) / 6.5
			d = u * u + v * v
			if d <= 1:
				ramp = HIERRO_VIEJO if d > 0.7 else MADERA_VIEJA
				c = B.tono(ramp, 0.7 - 0.3 * u - 0.4 * v)
				if d > 0.7 and rnd.random() < 0.25:
					c = OXIDO[2]
				L.px(x, y, c)
	elipse(L, 24.5, 30.5, 2.0, 1.6, HIERRO_VIEJO)
	for x in range(18, 31):   # una tabla partida
		L.px(x, 29 + (x % 3 == 0), MADERA_VIEJA[0])
	# la espada, clavada y algo torcida: hoja de 3 px que entra en el suelo, cruz y puño arriba
	for k in range(17):
		x = 11 - k * 0.12
		y = 35 - k
		for i, c in enumerate((HIERRO_VIEJO[4], HIERRO_VIEJO[3], HIERRO_VIEJO[1])):
			L.px(x + i, y, OXIDO[3] if (k * 5 + i) % 7 == 0 else c)
	for i in range(-4, 7):   # la cruz
		L.px(9 + i, 18, HIERRO_VIEJO[3])
		L.px(9 + i, 19, HIERRO_VIEJO[1])
	for k in range(6):   # el puño, envuelto
		L.px(9, 17 - k, MADERA_VIEJA[3 if k % 2 else 2])
		L.px(10, 17 - k, MADERA_VIEJA[1])
	elipse(L, 9.5, 10.5, 1.6, 1.4, HIERRO_VIEJO)   # el pomo
	# la grieta donde se partio (la hoja acaba corta y en diente) y la tierra levantada al pie
	for i in range(3):
		L.px(10 + i, 35, B.CONTORNO)
	for x in (7, 8, 14, 15):
		L.px(x, 36, MURO_TRAMO[tramo][2])
	# el trozo de la punta, suelto delante a la izquierda
	for k in range(6):
		L.px(2 + k, 37 - k * 0.5, HIERRO_VIEJO[4])
		L.px(2 + k, 38 - k * 0.5, HIERRO_VIEJO[1])
	L.contorno()
	return L


def cofre_podrido(tramo, sem):
	rnd = random.Random(sem)
	L = lienzo(34, 28)
	# la caja: tablas con huecos
	for y in range(12, 25):
		for x in range(5, 27):
			tabla = (y - 12) // 4
			if rnd.random() < 0.05 or (x + tabla * 3) % 11 == 0:
				continue   # podrido: agujeros y rendijas
			ilum = 0.65 - (y - 12) / 26 - (0.25 if (y - 12) % 4 == 3 else 0)
			L.px(x, y, B.tono(MADERA_VIEJA, ilum))
	for x in (8, 23):   # los flejes de hierro oxidado
		for y in range(12, 25):
			L.px(x, y, OXIDO[2] if y % 3 else OXIDO[3])
	# la tapa caida, de lado, apoyada
	for k in range(14):
		linea(L, 24 + k * 0.3, 10 + k, 32, 10 + k * 0.6, MADERA_VIEJA[2 + (k % 2)])
	# alguna moneda vieja al pie
	for (x, y) in ((4, 25), (29, 25)):
		L.px(x, y, B.hexa("#a88a3a"))
		L.px(x + 1, y, B.hexa("#6e5a24"))
	L.contorno()
	return L


# ---------------------------------------------------------------- RUINAS

def piedra_tallada(tramo):
	"""La piedra labrada: la del muro del tramo, un escalon mas clara (la trabajo alguien)."""
	m = MURO_TRAMO[tramo]
	return m[1:] + [tuple(min(255, int(v * 1.25)) for v in m[4][:3]) + (255,)]


def columna_rota(tramo, sem):
	rnd = random.Random(sem)
	L = lienzo(44, 46, rx=16)
	p = piedra_tallada(tramo)
	# el fuste en pie, partido arriba en diente
	for y in range(14, 42):
		for x in range(8, 22):
			u = (x - 8) / 14
			ilum = 0.95 - u * 0.75 + (0.15 if (x - 8) % 4 == 1 else 0)   # las acanaladuras
			L.px(x, y, B.tono(p, ilum))
	for x in range(8, 22):   # el corte roto
		alto = 14 - int(abs(math.sin(x * 1.7)) * 5 + (x - 8) * 0.4)
		for y in range(alto, 14):
			L.px(x, y, B.tono(p, 0.9 - (x - 8) / 14 * 0.7))
		L.px(x, alto, p[-1])
	for x in range(6, 24):   # la basa
		L.px(x, 42, p[1])
		L.px(x, 43, p[0])
	# el tambor caido, tumbado
	for y in range(30, 42):
		for x in range(26, 41):
			v = (y - 36) / 6
			ilum = 0.75 - 0.5 * v + (0.12 if (y - 30) % 3 == 0 else 0)
			if abs(v) <= 1:
				L.px(x, y, B.tono(p, ilum))
	elipse(L, 26, 36, 2.5, 6, p)   # su cara redonda
	# esquirlas
	for _ in range(5):
		L.px(rnd.randint(4, 40), rnd.randint(41, 44), p[2])
	L.contorno()
	return L


def losa(tramo, sem):
	rnd = random.Random(sem)
	L = lienzo(40, 24, sombra=False)
	p = piedra_tallada(tramo)
	for y in range(3, 21):
		for x in range(3, 37):
			mella = (x < 6 and y > 15) or (x > 33 and y < 6) or (rnd.random() < 0.03)
			if mella:
				continue
			L.px(x, y, B.tono(p, 0.45 + 0.1 * math.sin(x * 0.7) * math.sin(y * 0.9) + (rnd.random() - 0.5) * 0.1))
	# el circulo tallado con sus marcas
	for k in range(60):
		a = k / 60 * 2 * math.pi
		L.px(20 + math.cos(a) * 7, 12 + math.sin(a) * 5, p[0])
	for a in (0.3, 1.9, 3.5, 5.0):
		linea(L, 20 + math.cos(a) * 3, 12 + math.sin(a) * 2, 20 + math.cos(a) * 6, 12 + math.sin(a) * 4, p[0])
	# la raja que la parte
	x, y = 10.0, 3.0
	while y < 21:
		L.px(x, y, B.CONTORNO)
		x += rnd.choice((0, 1, 1))
		y += 1
	L.contorno()
	return L


def escombros(tramo, sem):
	rnd = random.Random(sem)
	L = lienzo(36, 24)
	p = piedra_tallada(tramo)
	for (x0, y0, w, h) in ((4, 12, 10, 7), (15, 13, 9, 7), (9, 7, 9, 6), (25, 15, 7, 5)):   # sillares
		for y in range(y0, y0 + h):
			for x in range(x0, x0 + w):
				cara_arriba = y < y0 + 2
				ilum = 0.9 if cara_arriba else 0.55 - (x - x0) / w * 0.3
				L.px(x, y, B.tono(p, ilum + (rnd.random() - 0.5) * 0.08))
		L.px(x0 + rnd.randint(1, w - 2), y0 + rnd.randint(2, h - 1), p[0])   # una mella
	L.contorno()
	return L


# (nombre, pintor, lo que yace en el suelo y por tanto lleva version con musgo, tramos en los que sale)
PIEZAS = [
	("piedras", piedras, True, ("roca", "cueva")),
	("estalagmita", estalagmita, True, ("roca", "cueva")),
	("cristales", cristales, False, ("roca", "cueva")),
	("seta_gigante", seta_gigante, False, ("roca", "cueva")),
	("helecho", helecho, False, ("roca", "cueva")),
	("raices_pared", raices_pared, False, ("roca", "cueva")),
	("restos_rata", restos_rata, True, ("roca",)),
	("restos_aventurero", restos_aventurero, True, ("roca", "cueva")),
	("caparazon", caparazon, True, ("cueva",)),
	("capullo_telarana", capullo_telarana, False, ("cueva",)),
	("arma_rota", arma_rota, True, ("roca", "cueva")),
	("cofre_podrido", cofre_podrido, True, ("roca", "cueva")),
	("columna_rota", columna_rota, True, ("roca", "cueva")),
	("losa", losa, True, ("roca", "cueva")),
	("escombros", escombros, True, ("roca", "cueva")),
]


def main():
	n = 0
	for tramo in ("roca", "cueva"):
		d = os.path.join(SALIDA, tramo)
		os.makedirs(d, exist_ok=True)
		for i, (nombre, f, musgo, tramos) in enumerate(PIEZAS):
			if tramo not in tramos:
				continue
			L = f(tramo, 200 + i)
			Image.fromarray(L.p, "RGBA").save(os.path.join(d, nombre + ".png"))
			n += 1
			if musgo:
				cuanto = 0.45 if L.w * L.h < 600 else 0.75   # en lo pequeño, menos (que no lo tape)
				Image.fromarray(arte_musgo.con_musgo(L.p, MUSGO[tramo], 300 + i, cuanto), "RGBA").save(os.path.join(d, nombre + "_musgo.png"))
				n += 1
	import arte_ambiente_zonas   # lo que va con su suelo: rodal de setas, cristales en su piedra, enlosado de ruinas
	n += arte_ambiente_zonas.main(SALIDA, MUSGO)
	print("ambiente:", n, "en", SALIDA)


if __name__ == "__main__":
	main()
