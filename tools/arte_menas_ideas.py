# IDEAS DE MENAS POR SUBTIPO Y POR SITIO (08/12, el jefe: "hay diferentes tipos de mena: cobre normal, veteado y profundo,
# que no sea solo cambiar el color"; "los quiero ver en paredes verticales y diagonales"). Cada subtipo tiene SU forma:
#   NORMAL   = bulto de roca con pepitas sueltas metidas.
#   VETEADO  = roca en capas, cruzada por bandas de mineral paralelas a la pared.
#   PROFUNDO = roca oscura y rajada de la que revientan puntas grandes de mineral, con las grietas encendidas.
# Y cada una en cada sitio: saliendo de la pared (de arriba, de un lado, de la diagonal; se corta por la linea de la pared
# y se funde con ella, sin contorno en la junta) o suelta en el suelo. Salen en material/recolectables/cand/menas/.
#   py -3.14 tools/arte_menas_ideas.py
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arte_recolectables_ideas as B  # noqa: E402

SALIDA = os.path.join(B.SALIDA, "menas")
LADO = 40   # lienzo cuadrado; el punto donde se pega a la pared es el centro
# (08/12, el jefe: "recuerda de que color es la mazmorra del T2") La roca de cada mena es LA PARED DE SU TRAMO
# (TerrenoSprites, rampa "muro"): el cobre sale en la roca gris violeta de los pisos 1-6 y el hierro en la cueva azul
# verdosa de los 7+. La del profundo es la misma, un escalon mas honda.
def _de_godot(*cs):
	return [(int(r * 255), int(g * 255), int(b * 255), 255) for (r, g, b) in cs]


MURO_TRAMO = {
	"roca": _de_godot((0.150, 0.145, 0.180), (0.225, 0.215, 0.265), (0.300, 0.288, 0.350), (0.370, 0.352, 0.430),
		(0.445, 0.425, 0.515)),
	"cueva": _de_godot((0.070, 0.108, 0.148), (0.115, 0.178, 0.235), (0.165, 0.248, 0.322), (0.220, 0.325, 0.415),
		(0.285, 0.410, 0.520)),
}
TRAMO_DE_METAL = {"cobre": "roca", "hierro": "cueva", "carbon": "roca"}
FUNDE = 7.0   # px de arte que el bulto se mete en la pared deshaciendose a puntos (la junta sin corte)


def _honda(r):
	return [tuple(int(v * 0.6) for v in r[0][:3]) + (255,)] + r[:4]
GRIETA_LUZ = {"cobre": B.hexa("#ff9a3c"), "hierro": B.hexa("#9fd6ff"), "acero": B.hexa("#d6f0ff")}
# (08/12, el jefe: "el hierro como en la realidad, y que cambie al hacer los lingotes") El hierro EN BRUTO no es gris: cada
# subtipo es su mineral de verdad. El gris de metal es del LINGOTE (su .tres), no de la piedra.
#   hierro (normal)    = hematites: rojo oxido terroso
#   templado (veteado) = hematites especular: gris acero con reflejo rojo, en laminas
#   negro (profundo)   = magnetita: negro metalico con brillo azulado
# El ACERO EN BRUTO (T3; el del juego, que se pica): azul acero frio; el plegado en laminas claras, el espejo que
# casi refleja.
ACERO_BRUTO = {
	"normal": B.rampa("#141a26", "#25304a", "#3a4c6e", "#566e94", "#7e98ba", "#c0d4ea"),
	"veteado": B.rampa("#1c222e", "#36405a", "#56627e", "#7c88a4", "#a8b4cc", "#e2eaf6"),
	"profundo": B.rampa("#20262e", "#46505e", "#76828e", "#a8b2bc", "#d8e0e6", "#ffffff"),
}
# (08/12, el jefe: una veta de CARBON junto al cobre era aun el ovalo viejo) El CARBON sale de la pared como las menas:
# hulla negra mate con su reflejo frio (no es metal: no destella); veteado = sus capas (asi sale de verdad), profundo =
# antracita con brasas en las grietas.
CARBON = B.rampa("#08080a", "#141418", "#22232a", "#33353f", "#4c505e", "#7c8294")
GRIETA_LUZ["carbon"] = B.hexa("#ff6a2a")
HIERRO_BRUTO = {
	"normal": B.rampa("#2e0f08", "#521c10", "#7e2e18", "#a8462a", "#c96a44", "#e89a72"),
	"veteado": B.rampa("#1a1216", "#33242a", "#553c42", "#7e5a5e", "#aa8488", "#dcc0c2"),
	"profundo": B.rampa("#06070a", "#111319", "#1f232c", "#343a46", "#56607a", "#a6bad6"),
}

# normal hacia el SUELO (por donde asoma); None = suelta en el suelo
SITIOS = {
	"arriba": (0.0, 1.0),
	"izq": (1.0, 0.0),
	"der": (-1.0, 0.0),
	"diag": (-0.7071, 0.7071),   # pared arriba a la derecha, en escalera
	"suelo": None,
	# (08/12, el jefe: "en las de abajo y diagonales de abajo no se ven bien") la pared DEBAJO: el bulto asoma hacia arriba
	"abajo": (0.0, -1.0),
	"diag_abajo": (-0.7071, -0.7071),   # pared abajo a la derecha
}


def _cortar(L, n, rnd):
	"""Lo que queda dentro de la pared no se corta en recto: se deshace a puntos en FUNDE px por un borde que ondula, y
	ahi dentro no hay contorno (la roca del bulto ES la de la pared)."""
	c = LADO / 2
	fase = rnd.random() * 6.0
	for y in range(L.h):
		for x in range(L.w):
			d = -((x + 0.5 - c) * n[0] + (y + 0.5 - c) * n[1])   # lo metido en la pared
			if d <= 0:
				continue
			if tuple(L.p[y, x][:3]) == B.CONTORNO[:3]:
				L.p[y, x] = 0
				continue
			t = (x * -n[1] + y * n[0])   # a lo largo de la pared
			hondo = d + 1.8 * math.sin(t * 0.55 + fase) + 1.2 * math.sin(t * 1.3 + fase * 2)
			if hondo > FUNDE or rnd.random() < hondo / FUNDE:
				L.p[y, x] = 0


def _dentro(L, x, y):
	return L.lleno(x, y) and tuple(L.p[int(y), int(x)][:3]) != B.CONTORNO[:3]


def _puntos_fuera(n, rnd, k, radio, minimo=2.0):
	"""k puntos dentro del bulto y del lado del suelo (los que se ven)."""
	c = LADO / 2
	out = []
	while len(out) < k:
		a = rnd.random() * 2 * math.pi
		r = radio * math.sqrt(rnd.random())
		x, y = c + math.cos(a) * r, c + math.sin(a) * r * 0.85
		if n is None or (x - c) * n[0] + (y - c) * n[1] > minimo:
			out.append((x, y))
	return out


def punta(L, x0, y0, d, largo, base, ramp, borde=True):
	"""Una punta de cristal de mineral de (x0,y0) hacia d: cara iluminada a un lado del eje, en sombra al otro, con su
	borde oscuro para que no se emborrone con las de al lado."""
	nx, ny = -d[1], d[0]
	if borde:
		for k in range(int(largo * 2) + 2):
			t = min(1.0, k / (largo * 2))
			w = base * (1 - t) ** 0.8 + 1.0
			cx, cy = x0 + d[0] * t * (largo + 1), y0 + d[1] * t * (largo + 1)
			for j in range(-int(w * 2), int(w * 2) + 1):
				L.px(cx + nx * j / 2.0, cy + ny * j / 2.0, B.CONTORNO)
	for k in range(int(largo * 2)):
		t = k / (largo * 2)
		w = base * (1 - t) ** 0.8
		cx, cy = x0 + d[0] * t * largo, y0 + d[1] * t * largo
		for j in range(-int(w * 2), int(w * 2) + 1):
			s = j / 2.0
			if abs(s) > w:
				continue
			lado_luz = (nx * s * -0.6 + ny * s * -0.8) > 0
			ilum = 0.85 - 0.3 * t if lado_luz else 0.35 - 0.15 * t
			if abs(s) < 0.6:
				ilum = 1.0
			L.px(cx + nx * s, cy + ny * s, B.tono(ramp, ilum))


def mena(forma, metal, sitio, sem, tramo=None):
	rnd = random.Random(sem)
	ramp = B.COBRE if metal == "cobre" else HIERRO_BRUTO[forma] if metal == "hierro" else CARBON if metal == "carbon" else ACERO_BRUTO[forma]
	n = SITIOS[sitio]
	L = B.Lienzo(LADO, LADO)
	c = LADO / 2
	suelo = n is None
	if suelo:
		L.sombra_suelo(c, c + 8, 12, 3)
	muro = MURO_TRAMO[tramo or TRAMO_DE_METAL[metal]]   # en el juego, la roca del PISO donde sale
	roca = _honda(muro) if forma == "profundo" else muro
	if suelo:
		rx, ry, cy = (9, 6, c + 3) if forma != "profundo" else (10, 5, c + 5)
		B.roca_grumo(L, c, cy, rx, ry, rnd, 0.2, roca)
	else:
		# el bulto: medio metido en la pared, la otra mitad asoma al suelo
		r = {"normal": 12, "veteado": 13, "profundo": 14}[forma]
		B.roca_grumo(L, c + n[0] * 2, c + n[1] * 2, r, r * 0.9, rnd, 0.14, roca)
	if forma == "normal":
		for (x, y) in _puntos_fuera(n, rnd, 6, 8 if not suelo else 6):
			if _dentro(L, x, y):
				yy = y + (3 if suelo else 0)
				if metal == "hierro":
					for (ox, oy) in ((-2, 0), (2, 1), (0, 2), (1, -2), (-1, 2), (2, -1)):
						if _dentro(L, x + ox, yy + oy):
							L.px(x + ox, yy + oy, B.OXIDO[rnd.randint(0, 2)])
				B.pepita(L, x, yy, ramp, rnd, (1.2 + rnd.random() * 0.9) * (1.7 if metal == "carbon" else 1.0))   # (el carbon, terrones gordos)
	elif forma == "veteado":
		# bandas paralelas a la pared (en el suelo, en horizontal: los estratos)
		t = (1.0, 0.0) if suelo or abs(n[1]) > 0.9 else (n[1], -n[0]) if abs(n[0]) > 0.9 else (0.7071, 0.7071)
		q = (-t[1], t[0])
		for k, off in enumerate((2.0, 7.0, 12.0) if not suelo else (-1.0, 3.0)):
			if not suelo and q[0] * n[0] + q[1] * n[1] < 0:
				q = (-q[0], -q[1])
			fase = rnd.random() * 6
			for s in range(-16, 17):
				ond = math.sin(s * 0.45 + fase) * (0.5 if sitio.startswith("diag") else 1.0)
				x = c + t[0] * s + q[0] * (off + ond)
				y = c + t[1] * s + q[1] * (off + ond) + (3 if suelo else 0)
				if _dentro(L, x, y):
					L.px(x, y, ramp[2 + (k % 2)])
					if _dentro(L, x + q[0], y + q[1]):
						L.px(x + q[0], y + q[1], ramp[1])
					if s % 5 == 0:
						L.px(x - q[0], y - q[1], ramp[4])
			# la raya oscura del estrato entre banda y banda
			for s in range(-16, 17):
				x = c + t[0] * s + q[0] * (off + 2.5)
				y = c + t[1] * s + q[1] * (off + 2.5) + (3 if suelo else 0)
				if _dentro(L, x, y) and rnd.random() < 0.7:
					L.px(x, y, roca[1])
	else:   # profundo
		luz = GRIETA_LUZ[metal]
		# grietas encendidas por la roca
		for _ in range(3):
			x, y = _puntos_fuera(n, rnd, 1, 7)[0]
			y += 4 if suelo else 0
			for k in range(7):
				if _dentro(L, x, y):
					L.px(x, y, luz)
				x += rnd.choice((-1, 0, 1))
				y += rnd.choice((0, 1)) if suelo else rnd.choice((-1, 0, 1))
		# las puntas que revientan hacia fuera (en el suelo, hacia arriba)
		base_d = (0.0, -1.0) if suelo else n
		for k, (largo, ancho, giro) in enumerate(((7, 2.2, 0.6), (6, 2.0, -0.7), (11, 3.0, 0.0))):
			a = math.atan2(base_d[1], base_d[0]) + giro
			d = (math.cos(a), math.sin(a))
			if suelo:
				x0, y0 = c + (k - 1.0) * 4.5 * (1 if k < 2 else 0), c + 5
			else:
				sx = (k * 2 - 1) * 4.5 if k < 2 else 0.0
				x0 = c + n[0] * 3 - n[1] * sx
				y0 = c + n[1] * 3 + n[0] * sx
			punta(L, x0, y0, d, largo, ancho, ramp)
	L.contorno()
	if not suelo:
		_cortar(L, n, rnd)
	return L


def main():
	os.makedirs(SALIDA, exist_ok=True)
	k = 0
	for metal in ("cobre", "hierro"):
		for forma in ("normal", "veteado", "profundo"):
			for sitio in SITIOS:
				k += 1
				L = mena(forma, metal, sitio, 100 + k)
				from PIL import Image
				Image.fromarray(L.p, "RGBA").save(os.path.join(SALIDA, "%s_%s_%s.png" % (metal, forma, sitio)))
	print("menas:", k, "en", SALIDA)


if __name__ == "__main__":
	main()
