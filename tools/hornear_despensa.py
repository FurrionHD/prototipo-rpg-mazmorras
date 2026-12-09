# HORNO DE LA DESPENSA DEL JUEGO (08/12, el jefe: "vale, esta bien asi"). Los silvestres y la sal de
# tools/arte_despensa_ideas.py (lamina aprobada) a assets/sprites/recolectables/despensa/, por TRAMO (roca pisos 1-6 /
# cueva 7+) y en 8 versiones (x2 con el espejo = 16, como las plantas):
#   - los del SUELO (seta, puerro, tuberculo): <tramo>_<nombre>_<v>.png, lienzo 48x48 con los pies en (24, 38)
#   - los de PARED (sal, azufre; tools/arte_despensa_pared.py): <tramo>_<nombre>_<sitio>_<v>.png, lienzo 48x48 con el
#     punto del contorno en el centro, un dibujo por sitio como las vetas (o suelta, "suelo", sobre su piedra)
# Los lee scripts/world/despensa_aspecto.gd. Tras tocar el arte, volver a pasar esto y abrir Godot (o --import).
#   py -3.14 tools/hornear_despensa.py
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arte_despensa_ideas as D  # noqa: E402
import arte_despensa_pared as DP  # noqa: E402
from arte_menas_ideas import SITIOS  # noqa: E402

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SALIDA = os.path.join(RAIZ, "assets", "sprites", "recolectables", "despensa")
VERSIONES = 8
PARED = ("piedra_sal", "hongo_azufre")


def main():
	os.makedirs(SALIDA, exist_ok=True)
	n = 0
	for tramo in ("roca", "cueva"):
		for i, (nombre, color, _muro) in enumerate(D.DESPENSA):
			for v in range(VERSIONES):
				if nombre in PARED:
					for si, sitio in enumerate(SITIOS):
						L = DP.pared(nombre, color, tramo, sitio, 1700 + i + v * 100 + si * 7)
						Image.fromarray(L.p, "RGBA").save(os.path.join(SALIDA, "%s_%s_%s_%d.png" % (tramo, nombre, sitio, v)))
						n += 1
				else:
					# la version 0 es la de la lamina aprobada (semilla 1700 + i)
					L = D.despensa(nombre, color, tramo, 1700 + i + v * 100)
					Image.fromarray(L.p, "RGBA").save(os.path.join(SALIDA, "%s_%s_%d.png" % (tramo, nombre, v)))
					n += 1
	print("despensa del juego:", n, "en", SALIDA)


if __name__ == "__main__":
	main()
