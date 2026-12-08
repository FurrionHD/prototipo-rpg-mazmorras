# HORNO DE LAS ESCALERAS DE LA CUEVA (08/12, el jefe: "muy god, probemos en varios pisos de la mazmorra real"). Saca los
# dibujos aprobados de tools/arte_escaleras_ideas.py (bajar, subir, pueblo con su capa de luz; por tramo y por lado) a
# assets/sprites/escaleras_cueva/. Los lee scripts/world/piso/escaleras_pared.gd. Tras tocar el arte, volver a pasar esto
# y abrir Godot (o --import).
#   py -3.14 tools/hornear_escaleras.py
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arte_escaleras_ideas as A  # noqa: E402

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
A.SALIDA = os.path.join(RAIZ, "assets", "sprites", "escaleras_cueva")

if __name__ == "__main__":
	A.main()
