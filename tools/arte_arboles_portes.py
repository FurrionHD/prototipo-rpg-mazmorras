# LOS ARBOLES CON PORTE (08/12, el jefe: "varios tipos de arbol para que no sean todos iguales: alguno mas alto, otros mas
# bajos, con ramas"). Cada madera sigue siendo SU arbol (los colores y lo suyo de tools/arte_arboles_ideas.py: rayas de la
# de veta, anillos de la anillada, contrafuertes de la dura, oxido de la ferrea, cristales de la petrificada, hebras de la
# negra, brasas de la calcinada, yemas de la latente), pero cada una sale en varios PORTES:
#   bajo  = tronco corto y copa ancha y achaparrada      medio = el de siempre
#   alto  = tronco largo, copa estrecha y alta           ramas = ramas abiertas que se ven, la hoja en racimos en las puntas
# Lienzo mas grande que el de las ideas (cabe el alto): W x H con los pies en (PX, PY).
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arte_recolectables_ideas as B  # noqa: E402
from arte_arboles_ideas import rama, brillos  # noqa: E402

R = B.rampa
W, H = 64, 84
PX, PY = 32, 80

# (porte, cuanto mide el tronco, ancho de la copa, alto de la copa) -- en px de arte
PORTES = {
	"bajo": (13, 1.35, 0.8),
	"medio": (24, 1.0, 1.0),
	"alto": (34, 0.9, 1.25),
	"ramas": (24, 1.05, 0.9),
}
# las versiones que se hornean: (porte, semilla extra)
VERSIONES = [("bajo", 0), ("medio", 0), ("alto", 0), ("ramas", 0), ("medio", 1), ("alto", 1)]

ESPECIES = {
	"t1_comun": {"hoja": R("#0e1a15", "#16291f", "#1f3a2a", "#2b5236", "#3c6b40", "#5a8c4c"),
				 "cort": R("#1d130f", "#2e1f17", "#432c1f", "#5c3e2a", "#77533a"), "copa": "bolas", "ancho": 7},
	"t1_de_veta": {"hoja": R("#14200f", "#213417", "#334a1e", "#4a6326", "#647d32", "#86a046"),
				   "cort": R("#2a1a10", "#4a2f1c", "#6e4a2c", "#93693f", "#b98c58"), "copa": "pisos", "ancho": 6, "rayas": True},
	"t1_anillada": {"hoja": R("#1a2a12", "#2a4119", "#3f5e22", "#5a7f2e", "#7da23e", "#a8c85c"),
					"cort": R("#5e5a52", "#8e897d", "#b8b2a4", "#dcd6c6", "#f2eee2"), "copa": "racimos", "ancho": 4, "anillos": True},
	"t2_dura": {"hoja": R("#0b1514", "#10211e", "#173029", "#204437", "#2d5a45", "#417256"),
				"cort": R("#1a120e", "#2b1d16", "#3e2b20", "#55402e", "#6c5340"), "copa": "bolas", "ancho": 12, "contrafuertes": True},
	"t2_ferrea": {"hoja": R("#3a1a10", "#5e2a16", "#8a3c1c", "#b4552a", "#d8784a", "#f0a070"),
				  "cort": R("#1e2026", "#363a44", "#555a66", "#7a808c", "#a4aab4"), "copa": "racimos", "ancho": 6, "oxido": True},
	"t2_petrificada": {"cort": R("#26232c", "#3d3945", "#58535f", "#77717e", "#98919d", "#bab3bd"), "copa": "desnudo",
					   "ancho": 8, "cristales": R("#1e3a46", "#2e5e6e", "#4a8a96", "#78bcc0", "#b4e6e2", "#e8fffb")},
	"t3_negra": {"hoja": R("#140c1c", "#22142e", "#341e46", "#4a2c60", "#66407e", "#8c5ea2"),
				 "cort": R("#0a090c", "#151318", "#211e26", "#2f2b36", "#403b48"), "copa": "bolas", "ancho": 6, "hebras": True},
	"t3_calcinada": {"cort": R("#0c0a0a", "#1a1514", "#2a2220", "#3c312d", "#52453f"), "copa": "desnudo", "ancho": 7,
					 "brasas": True},
	"t3_latente": {"hoja": R("#0a0f1e", "#111a33", "#18264a", "#223562", "#2f487c", "#43609a"),
				   "cort": R("#3a3e4a", "#5c6272", "#828a9c", "#a8b0c2", "#ccd4e4"), "copa": "cono", "ancho": 5,
				   "yemas": [B.hexa("#7ff0ff"), B.hexa("#d6ffff")]},
}


def _copa_bolas(L, e, cx, cy, rx, ry, rnd, textura=0.3):
	"""Una copa de racimos redondos dentro de una elipse: de atras (arriba) adelante (abajo), para que tenga volumen."""
	n = max(5, int(rx * ry / 22))
	bolas = []
	for _ in range(n):
		a = rnd.random() * 2 * math.pi
		r = math.sqrt(rnd.random()) * 0.72
		rr = rnd.uniform(0.32, 0.46) * min(rx, ry) + 2
		bolas.append((cx + math.cos(a) * r * (rx - rr * 0.6), cy + math.sin(a) * r * (ry - rr * 0.6), rr))
	bolas.append((cx, cy - ry * 0.35, min(rx, ry) * 0.5 + 2))   # la de arriba, que cierra la silueta
	bolas.sort(key=lambda b: b[1])
	for bx, by, br in bolas:
		B.bola(L, bx, by, br, e["hoja"], rnd, textura=textura)
	brillos(L, [b for b in bolas if b[1] < cy][:5], e["hoja"], rnd, 3)
	return bolas


def _tronco(L, e, alto, porte, rnd):
	ancho = e["ancho"] + (1 if porte == "bajo" else -1 if porte == "alto" else 0)
	curva = rnd.uniform(-1.6, 1.6)
	B.tronco(L, PX, PY, PY - alto, ancho, max(2, int(ancho * 0.6)), curva, e["cort"], rnd, grietas=not (e.get("rayas") or e.get("anillos")))
	if e.get("rayas"):
		for y in range(PY - alto, PY + 1):
			for x in (PX - 2, PX + 1):
				if (y // 3 + x) % 2 == 0 and L.lleno(x, y):
					L.px(x, y, e["cort"][4] if x < PX else e["cort"][0])
	if e.get("anillos"):
		for y in range(PY - alto, PY + 1):
			if (y * 7) % 5 == 0:
				for x in range(PX - 2, PX + 2):
					if L.lleno(x, y):
						L.px(x, y, R("#2a2722")[0] if rnd.random() < 0.8 else e["cort"][1])
	if e.get("oxido"):
		for _ in range(alto // 3):
			x, y = PX + rnd.randint(-2, 2), rnd.randint(PY - alto + 2, PY - 2)
			if L.lleno(x, y):
				L.px(x, y, e["hoja"][2])
	if e.get("contrafuertes"):
		for s in (-1, 1):
			for k in range(9):
				for y in range(PY - max(0, 7 - k), PY + 1):
					L.px(PX + s * (ancho // 2 + k), y, e["cort"][3] if s < 0 else e["cort"][1])
	else:
		B.raices(L, PX, PY - 1, e["cort"], [(-1, rnd.randint(3, 5)), (1, rnd.randint(3, 6))])


def arbol(nombre, porte, sem):
	e = ESPECIES[nombre]
	rnd = random.Random(sem)
	alto, fx, fy = PORTES[porte]
	alto = int(alto * rnd.uniform(0.9, 1.12))
	L = B.Lienzo(W, H)
	# (16/12, el jefe: "tiene un suelo falso que no necesita, ya esta sobre hierba") SIN sombra ni ceniza pintadas en el pie: con
	# el contorno eran un ovalo negro, y como el arbol se ordena entero con su tronco les tapaba los pies a los de al lado.
	copa = e["copa"]
	top = PY - alto
	# las RAMAS que se ven (en el porte "ramas" siempre; en el desnudo es todo lo que hay)
	puntas = []
	if porte == "ramas" or copa in ("racimos", "desnudo"):
		n = 4 if porte == "ramas" else 3
		for k in range(n):
			ang = math.pi / 2 + (k - (n - 1) / 2) * rnd.uniform(0.45, 0.62)
			lar = rnd.uniform(9, 14) * (1.35 if porte == "ramas" else 1.0) * fx
			y0 = top + rnd.randint(0, max(1, alto // 4)) + (alto // 5 if porte == "ramas" else 0)
			hijos = 2 if copa == "desnudo" else 1 if porte == "ramas" else 0
			gx, gy = rama(L, PX, y0, ang, lar, 3.0 if copa != "desnudo" else 3.5, e["cort"], rnd, hijos=hijos, abre=0.5)
			puntas.append((gx, gy))
	_tronco(L, e, alto, porte, rnd)
	if copa == "bolas":
		if porte == "ramas":
			for gx, gy in puntas:   # racimos en las puntas: entre uno y otro se ven las ramas
				_copa_bolas(L, e, gx, gy - 2, 6.5, 5.5, rnd)
			_copa_bolas(L, e, PX, top - 7, 7, 6, rnd)
		else:
			rx, ry = 19 * fx * (1.15 if e.get("contrafuertes") else 1.0), 15 * fy
			_copa_bolas(L, e, PX + rnd.uniform(-1.5, 1.5), top - ry * 0.55, rx, ry, rnd, 0.25 if e.get("contrafuertes") else 0.33)
		if e.get("hebras"):
			for x in range(PX - int(15 * fx), PX + int(15 * fx) + 1):
				y0 = None
				for y in range(H - 1, 0, -1):   # el borde de abajo de la copa en esa columna
					if L.lleno(x, y) and y < top + 2:
						y0 = y
						break
				if y0 is None or rnd.random() < 0.25:
					continue
				largo = rnd.randint(4, 12 if porte != "bajo" else 7)
				for k in range(largo):
					L.px(x + int(round(math.sin((k + x) * 0.5) * 0.6)), y0 + k, e["hoja"][3 if k < largo * 0.3 else 2 if k < largo * 0.7 else 1])
				if rnd.random() < 0.35:
					L.px(x, y0 + largo, B.hexa("#e0a8ff"))
	elif copa == "pisos":
		pisos = 2 if porte == "bajo" else 4 if porte == "alto" else 3
		for i in range(pisos):
			cy = top - i * (6 if porte != "alto" else 7)
			rx = (19 - i * 4.5) * fx
			ry = 4.5 - i * 0.4
			dx = rnd.uniform(-3, 3)
			for y in range(int(cy - ry), int(cy + ry) + 1):
				for x in range(int(PX + dx - rx), int(PX + dx + rx) + 1):
					u, v = (x - PX - dx) / rx, (y - cy) / ry
					if u * u + v * v <= 1 + 0.15 * math.sin(x * 1.3):
						ilum = 0.6 - 0.45 * v - 0.2 * u + (rnd.random() - 0.5) * 0.3 - (0.35 if v > 0.55 else 0)
						L.px(x, y, B.tono(e["hoja"], ilum))
	elif copa == "racimos":
		for gx, gy in puntas:
			for _ in range(2):
				B.bola(L, gx + rnd.uniform(-3, 3), gy + rnd.uniform(-3, 1), rnd.uniform(3.5, 5.5) * (1.1 if porte == "bajo" else 1.0), e["hoja"], rnd, textura=0.4)
		for i in range(2 if porte == "bajo" else 4 if porte == "alto" else 3):
			B.bola(L, PX + rnd.uniform(-6, 6) * fx, top - 4 - i * 6 * fy, rnd.uniform(4, 6), e["hoja"], rnd, textura=0.4)
	elif copa == "cono":
		pisos = 3 if porte == "bajo" else 6 if porte == "alto" else 5
		for i in range(pisos):
			base = top + 4 - i * (8 if porte != "bajo" else 9)
			semi = (17 - i * (12.0 / pisos)) * fx
			alto_p = 12
			for y in range(base - alto_p, base + 1):
				t = (y - (base - alto_p)) / alto_p
				w = semi * t
				for x in range(int(PX - w), int(PX + w) + 1):
					u = (x - (PX - w)) / max(2 * w, 1)
					L.px(x, y, B.tono(e["hoja"], 0.9 - u * 0.8 - (1 - t) * 0.1 - (0.35 if y >= base - 1 else 0)))
			for x in range(int(PX - semi) + 1, int(PX + semi), 4):
				L.px(x, base, e["yemas"][0])
				L.px(x, base - 1, e["yemas"][1])
	elif copa == "desnudo":
		if e.get("cristales"):
			from arte_menas_ideas import punta
			for y in range(top + 1, PY, 4):   # las rajas, como capas de piedra
				for x in range(PX - 4, PX + 5):
					if rnd.random() < 0.6 and L.lleno(x, y):
						L.px(x, y, e["cort"][0])
			punta(L, PX - 1, top, (0.0, -1.0), 6 if porte != "bajo" else 4, 1.8, e["cristales"])
			punta(L, PX + 3, top + 1, (0.5, -0.86), 4, 1.4, e["cristales"])
			if porte != "alto":
				punta(L, PX - 5, PY - 1, (-0.7, -0.7), 3, 1.2, e["cristales"])
		if e.get("brasas"):
			brasa = [B.hexa("#ff5a1a"), B.hexa("#ffa040"), B.hexa("#ffd890")]
			for _ in range(70):
				a, r = rnd.random() * 6.28, rnd.random()
				rnd.randint(0, 1)   # (la ceniza del suelo, quitada; se gasta el dado para que el arbol salga el mismo)
			for _ in range(3 if porte != "alto" else 4):
				x, y = PX + rnd.randint(-2, 2), rnd.randint(top + 4, PY - 4)
				for k in range(5):
					if L.lleno(x, y + k):
						L.px(x, y + k, brasa[0] if k in (0, 4) else brasa[1 + (k == 2)])
					x += rnd.choice((-1, 0, 0, 1))
	L.contorno()
	return L
