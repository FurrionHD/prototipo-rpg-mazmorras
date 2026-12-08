# HORNO DE LAS PLANTAS DEL JUEGO (08/12, el jefe: "estan bien insanos, molan mucho mas que antes"). Saca las nueve de
# tools/arte_plantas_ideas.py, cada una naciendo de su grieta, por TRAMO (la piedra del suelo de los pisos 1-6 / la cueva
# de los 7+) y en DOS versiones (otra semilla), a assets/sprites/recolectables/plantas/<tramo>_<planta>_<v>.png. Las lee
# scripts/world/planta_aspecto.gd. Tras tocar el arte, volver a pasar esto y abrir Godot (o --import).
#   py -3.14 tools/hornear_plantas.py
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arte_plantas_ideas as P  # noqa: E402

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SALIDA = os.path.join(RAIZ, "assets", "sprites", "recolectables", "plantas")
VERSIONES = 8   # (08/12, el jefe: "16 opciones en vez de 4") x2 con el espejo = 16


def main():
	os.makedirs(SALIDA, exist_ok=True)
	n = 0
	for tramo in ("roca", "cueva"):
		for i, (nombre, color) in enumerate(P.PLANTAS):
			for v in range(VERSIONES):
				# la version 0 es la de la lamina aprobada (semilla 1300 + i)
				L = P.planta(nombre, color, tramo, 1300 + i + v * 100)
				Image.fromarray(L.p, "RGBA").save(os.path.join(SALIDA, "%s_%s_%d.png" % (tramo, nombre, v)))
				n += 1
	print("plantas del juego:", n, "en", SALIDA, "(lienzo %dx%d, pies en %d,%d)" % (P.W, P.H, P.PX, P.PY))


if __name__ == "__main__":
	main()
