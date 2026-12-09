# EL MUSGO QUE SE AGARRA A LO QUE YACE EN UN SUELO CON MUSGO (08/12, el jefe: "el musgo sigue sin pegar mucho"). La primera
# version solo teñia el borde de arriba y quedaba como un objeto limpio con un poco de verde encima, despegado del suelo
# musgoso. Esta hace lo que hace el musgo de verdad:
#   1) SUBE DESDE EL SUELO: la parte de abajo de cada columna del objeto se cubre, y cuanto mas arriba menos.
#   2) SE QUEDA EN LO DE ARRIBA: las caras de arriba (donde cae la humedad) tambien.
#   3) A MANCHAS, con el mismo grano que la capa de musgo del suelo (ruido de 3 px), no en raya.
#   4) Respeta la LUZ del objeto: el tono del musgo sale de lo claro u oscuro que era ese pixel.
#   5) EL FALDON: al pie, el musgo se sale del objeto unos pixeles y se deshace a puntos sobre su sombra -- es lo que lo
#      cose al suelo musgoso de debajo. Y el contorno negro, donde hay musgo, pasa a musgo hondo.
# (lo usa tools/arte_ambiente_ideas.py)
import random

import numpy as np

CONTORNO = (13, 11, 18)
SOMBRA = (8, 6, 12)


def _ruido(h, w, rnd, paso=3):
	g = np.array([[rnd.random() for _ in range(w // paso + 3)] for _ in range(h // paso + 3)])
	ys = np.arange(h) / paso
	xs = np.arange(w) / paso
	y0 = ys.astype(int)
	x0 = xs.astype(int)
	fy = (ys - y0)[:, None]
	fx = (xs - x0)[None, :]
	a = g[y0][:, x0]
	b = g[y0][:, x0 + 1]
	c = g[y0 + 1][:, x0]
	d = g[y0 + 1][:, x0 + 1]
	return a * (1 - fx) * (1 - fy) + b * fx * (1 - fy) + c * (1 - fx) * fy + d * fx * fy


def con_musgo(p, ramp, sem, cuanto=0.75):
	"""p: la imagen RGBA (numpy h x w x 4) del objeto; devuelve otra con su musgo."""
	rnd = random.Random(sem)
	h, w = p.shape[:2]
	out = p.copy()
	rgb = p[:, :, :3].astype(int)
	opaco = p[:, :, 3] == 255
	es_cont = opaco & np.all(rgb == CONTORNO, axis=2)
	cuerpo = opaco & ~es_cont
	if not cuerpo.any():
		return out
	lum = rgb.sum(axis=2) / 3.0
	lmin, lmax = lum[cuerpo].min(), lum[cuerpo].max()
	rel = (lum - lmin) / max(1.0, lmax - lmin)
	n = _ruido(h, w, rnd) * 0.7 + np.array([[rnd.random() for _ in range(w)] for _ in range(h)]) * 0.3
	musgo = np.zeros((h, w), bool)
	for x in range(w):
		ys = np.nonzero(cuerpo[:, x])[0]
		if ys.size == 0:
			continue
		yt, yb = ys.min(), ys.max()
		alto = yb - yt + 1
		for y in ys:
			sube = max(0.0, 1.0 - (yb - y) / (alto * 0.5 + 3.0))                  # 1) desde el suelo
			arriba = 0.85 if (y == 0 or not cuerpo[y - 1, x]) or (y >= 1 and y - 1 == yt) else 0.0   # 2) caras de arriba
			if n[y, x] < max(sube, arriba) * cuanto:
				musgo[y, x] = True
	for y, x in zip(*np.nonzero(musgo)):
		i = int(round(rel[y, x] * 2.6 + (n[y, x] - 0.5) * 1.4))                   # 4) con la luz del objeto
		out[y, x] = ramp[max(0, min(4, i))]
	# el contorno junto al musgo, a musgo hondo
	for y, x in zip(*np.nonzero(es_cont)):
		vec = musgo[max(0, y - 1):y + 2, max(0, x - 1):x + 2]
		if vec.any():
			out[y, x] = ramp[0]
	# 5) el faldon: al pie de cada columna, unos pixeles fuera, deshaciendose
	for x in range(w):
		ys = np.nonzero(opaco[:, x])[0]
		if ys.size == 0:
			continue
		yb = ys.max()
		for k in range(1, 4):
			y = yb + k
			if y >= h:
				break
			if n[y, x] < (0.75 - k * 0.2) * cuanto:
				out[y, x] = ramp[1 + (k == 1) + (n[y, x] < 0.2)]
	# y a los lados del pie (lo que ocupa la sombra)
	sombra = (p[:, :, 3] > 0) & (p[:, :, 3] < 255)
	for y, x in zip(*np.nonzero(sombra)):
		if n[y, x] < 0.35 * cuanto:
			out[y, x] = ramp[1 if n[y, x] > 0.15 else 2]
	# alguna mata que asoma arriba
	for x in range(w):
		ys = np.nonzero(musgo[:, x])[0]
		if ys.size and rnd.random() < 0.18:
			y = ys.min() - 1
			if y >= 0 and not opaco[y, x]:
				out[y, x] = ramp[3]
	return out
