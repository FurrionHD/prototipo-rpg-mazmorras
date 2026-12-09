# HORNO DE LAS MENAS DEL JUEGO (08/12, el jefe: "vale asi si, metelo en el juego"). Saca de tools/arte_menas_ideas.py el
# dibujo de cada veta para el juego: por TRAMO (la roca del piso donde sale: "roca" pisos 1-6, "cueva" 7+), METAL
# (cobre, hierro, acero), SUBTIPO (normal / veteado / profundo = forma_recolectable 0/1/2) y SITIO (de que pared sale:
# arriba, izq, der, diag; o suelta en el suelo). Las lee scripts/world/mena_aspecto.gd. Como el libro (libros_pixel.py),
# el PNG YA es el dibujo: tras tocar el arte, volver a pasar esto y abrir Godot (o --import) para sus .import.
#   py -3.14 tools/hornear_menas.py
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arte_menas_ideas as M  # noqa: E402

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SALIDA = os.path.join(RAIZ, "assets", "sprites", "recolectables", "menas")
FORMAS = ("normal", "veteado", "profundo")


def main():
	os.makedirs(SALIDA, exist_ok=True)
	n = 0
	for tramo in ("roca", "cueva"):
		for metal in ("cobre", "hierro", "acero", "carbon"):
			for fi, forma in enumerate(FORMAS):
				for si, sitio in enumerate(M.SITIOS):
					# la semilla NO depende del tramo: la misma veta tiene la misma forma en los dos, solo cambia su roca
					L = M.mena(forma, metal, sitio, 1000 + fi * 10 + si + {"cobre": 0, "hierro": 100, "acero": 200, "carbon": 300}[metal], tramo)
					Image.fromarray(L.p, "RGBA").save(os.path.join(SALIDA, "%s_%s_%s_%s.png" % (tramo, metal, forma, sitio)))
					n += 1
	print("menas del juego:", n, "en", SALIDA)


if __name__ == "__main__":
	main()
