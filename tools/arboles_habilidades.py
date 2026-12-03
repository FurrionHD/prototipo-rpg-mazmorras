# ============================================================
#  arboles_habilidades.py
#  ESCRIBE LOS ARBOLES DE MEJORAS de las habilidades en sus fichas (.tres), a partir de la tabla de abajo (24/11, los
#  arboles que se cierran con el jefe arma a arma; memoria empezar-habilidades-24-11).
#
#      python tools/arboles_habilidades.py            # todas las de la tabla
#      python tools/arboles_habilidades.py rafaga     # solo esa
#
#  Cada nodo: id, nivel, padres, excluye, nombre, sabor y cambios. Los numeros NO van en el sabor: la ficha del nodo los
#  saca de los datos (antes -> despues). El dinero del presupuesto va con ("presupuesto", parte): parte = lo que se lleva
#  ese nodo del +40 % de su nivel (0,75 = 30 de 40). Ver Mejoras.presupuesto.
#
#  Lo que pide cada nodo sale de su NIVEL: dominio 300 por nivel por encima del 1 (tramos de 25 por piso) y el oro de
#  ORO_POR_NIVEL (ver ahi).
#
#  Escribe con saltos de linea LF (memoria python-escribe-crlf) y deja el resto de la ficha como estaba: solo quita los
#  sub-recursos NM_* viejos y la linea 'arbol = [...]' (con su comentario de encima) y pone los nuevos.
# ============================================================
import os
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
DOMINIO_POR_NIVEL = 300
# EL ORO DE LOS NODOS (24/11, el jefe: "el primero tiene que ser mas caro, y mas teniendo en cuenta lo que cuesta comprarlas
# de base"): LA MISMA TABLA PARA TODAS, 10.000 el nivel 2 y x4 por nivel (el oro que se saca sube del orden de x5 cada 12
# pisos: cristales ~5 veces mas caros de T1 a T2 y mas bichos). Referencia: la zona 7-12 da unos 25-35k (~5k por piso) y
# comprar una habilidad cuesta 1.200-4.000; el paso del nivel 2 del basico, 1.000.
# DEL NIVEL 3 PARA ARRIBA, PROVISIONAL (el jefe): se mira bien al poner en los enemigos los cristales de esos pisos.
ORO_POR_NIVEL = {2: 10000, 3: 40000, 4: 160000, 5: 640000}
# los de la LINEA del 6 al 16: x1,6 por nivel desde el 5 (los pisos 61+ aun no tienen economia: se revisara con ella)
for _nv in range(6, 17):
    ORO_POR_NIVEL[_nv] = int(round(ORO_POR_NIVEL[_nv - 1] * 1.6, -3))

# LA LINEA FIJA DEL NIVEL 6 AL 16 (24/11, el jefe: "al principio desarrollas la build y luego le mejoras el daño"): tras
# el arbol, un nodo por nivel en linea recta, cada uno el +40 % de daño y de coste de su nivel (todo el presupuesto). El
# primero cuelga de los del nivel 5 (de cualquiera). En pantalla son ROMBOS (los que empiezan por "linea_").
NIVEL_LINEA = (6, 16)


# Lo que la linea suma ADEMAS en alguna habilidad (25/11, En guardia: no pega, su linea sube la capa de esquiva).
EXTRA_LINEA = {}



# (03/12) EL CUERPO, EN TROZOS (arboles_habilidades_trozos/): se ejecutan aqui, en orden y en este mismo espacio de nombres.
import os as _os_trozos
for _trozo in ['arboles_habilidades_1.py', 'arboles_habilidades_2.py', 'arboles_habilidades_3.py']:
    _ruta_trozo = _os_trozos.path.join(_os_trozos.path.dirname(_os_trozos.path.abspath(__file__)), 'arboles_habilidades_trozos', _trozo)
    exec(compile(open(_ruta_trozo, encoding="utf-8").read(), _ruta_trozo, "exec"), globals())

if __name__ == "__main__":
    for clave in (sys.argv[1:] or list(ARBOLES)):
        escribir(clave)
