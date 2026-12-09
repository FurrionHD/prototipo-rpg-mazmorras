# HORNO DE LA AMBIENTACION DEL JUEGO (08/12, el jefe: "que la mazmorra no este vacia"; "vale asi si, metelo en el juego").
# Saca los dibujos aprobados de tools/arte_ambiente_ideas.py (y de su arte_ambiente_zonas.py: rodal de setas, cristales en
# su piedra, ruinas) con su version de MUSGO, por tramo, a assets/sprites/ambiente/<tramo>/<pieza>[_musgo].png. Los lee
# scripts/world/piso/ambiente.gd. Tras tocar el arte, volver a pasar esto y abrir Godot (o --import).
#   py -3.14 tools/hornear_ambiente.py
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arte_ambiente_ideas as A  # noqa: E402

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
A.SALIDA = os.path.join(RAIZ, "assets", "sprites", "ambiente")

if __name__ == "__main__":
	A.main()
