# HORNO DE LOS ARBOLES DEL JUEGO (08/12, el jefe: "cada tipo de arbol es un tipo"; "si haz el commit y sigue con los
# arboles"). Saca de tools/arte_arboles_ideas.py el arbol de cada madera (las nueve de materiales_taller._MADERAS, en su
# orden: tier 1-3 x sub-tier normal/veteado/profundo) en SEIS versiones de PORTE (tools/arte_arboles_portes.py), a
# assets/sprites/recolectables/arboles/<nombre>_<v>.png. Los lee scripts/world/arbol_aspecto.gd. Como las menas: tras
# tocar el arte, volver a pasar esto y abrir Godot (o --import).
#   py -3.14 tools/hornear_arboles.py
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arte_arboles_ideas as A  # noqa: E402
import arte_arboles_portes as P  # noqa: E402  (08/12: cada madera en varios portes: bajo, medio, alto, ramas)

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SALIDA = os.path.join(RAIZ, "assets", "sprites", "recolectables", "arboles")


def main():
	os.makedirs(SALIDA, exist_ok=True)
	n = 0
	for i, (nombre, _f) in enumerate(A.ARBOLES):
		for v, (porte, extra) in enumerate(P.VERSIONES):
			L = P.arbol(nombre, porte, 500 + i * 10 + v + extra * 100)
			Image.fromarray(L.p, "RGBA").save(os.path.join(SALIDA, "%s_%d.png" % (nombre, v)))
			n += 1
	print("arboles del juego:", n, "en", SALIDA, "(lienzo %dx%d, pies en %d,%d)" % (P.W, P.H, P.PX, P.PY))


if __name__ == "__main__":
	main()
