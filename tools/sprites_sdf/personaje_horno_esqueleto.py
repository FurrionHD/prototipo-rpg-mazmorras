# ============================================================
#  personaje_horno_esqueleto.py -- EL ESQUELETO DE LOS PERSONAJES NUEVOS PARA EL JUEGO (27/12, paso 2 del plan).
#  Las capas del horno (personaje_horno_todo.py) ya traen el cuerpo entero dibujado (cara incluida), asi que el juego no
#  necesita su esqueleto viejo para pintar: solo para ENGANCHAR cosas (los mantos, el halo, la corona, la caña, las
#  manos). Aqui se saca, por cada configuracion, animacion, direccion y fotograma, DONDE CAEN en el lienzo (128 x 128):
#     cabeza (centro), coronilla, cuello, hombro_izq, hombro_der, mano_izq, mano_der
#  cada uno como [x, y, prof] en pixeles del lienzo (prof: hacia dentro de la pantalla, en pixeles; mas = mas lejos).
#  Va en <horno>/<config>/esqueleto.json:
#     {"puntos": [...], "origen": [OX, OY], "radio_cabeza": [rx, ry],
#      "u": [[x,y,p, x,y,p, ...] por pose unica], "anims": {"guardia_3": [id, id, ...]}}
#  Sin grafica: solo huesos (segundos por configuracion). Uso:  python personaje_horno_esqueleto.py [config ...]
# ============================================================
import os, sys, json, subprocess, warnings
warnings.filterwarnings('ignore')
import numpy as np

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
from personaje_horno_todo import SAL, CONFIGS, DIRS

PUNTOS = ['cabeza', 'coronilla', 'cuello', 'hombro_izq', 'hombro_der', 'mano_izq', 'mano_der']
CABEZA = (0.0, 0.2, 17.6)            # el centro de la cabeza (personaje_prueba_sdf.escena)
CABEZA_R = (3.75, 3.45, 3.55)


def _proyecta(sc, mo, P, d):
    """Punto del modelo (ya en su pose) -> [x, y, prof] en pixeles del lienzo, mirando hacia 'd' (sdf_comun.render)."""
    ca, sa = sc.giro_de(d)
    lx, ly, lz = float(P[0]), float(P[1]), float(P[2])
    x = lx * ca + ly * sa; y = -lx * sa + ly * ca; z = lz          # deshace sdf_comun._a_local
    u = x; v = -sc.C * y + sc.S * z
    prof = -sc.S * y - sc.C * z
    return [round(mo.OX + u * mo.ppu, 2), round(mo.OY - v * mo.ppu, 2), round(prof * mo.ppu, 2)]


def puntos_de(pj, sc, pose, d):
    p = dict(pose)
    X = pj.huesos(p)
    d = pj.direccion(p, d)
    V = lambda t: np.array(t, dtype=float)
    pts = [sc.aplica(X['cabeza'], V(CABEZA)),
           sc.aplica(X['cabeza'], V((CABEZA[0], CABEZA[1], CABEZA[2] + CABEZA_R[2]))),
           sc.aplica(X['cabeza'], pj.CUELLO),
           sc.aplica(X['torso'], pj.HOMBRO(1)), sc.aplica(X['torso'], pj.HOMBRO(-1)),
           sc.aplica(X['antebrazo_i'], pj.MANO(1)), sc.aplica(X['antebrazo_d'], pj.MANO(-1))]
    out = []
    for P in pts:
        out += _proyecta(sc, pj.MODELO, P, d)
    return out


def uno(arma):
    import sdf_comun as sc
    import personaje_prueba_sdf as pj
    pj.elegir(arma)
    mo = pj.MODELO
    unicos, cual, anims = [], {}, {}
    for anim in sorted(pj.ANIMS):
        n, fn = pj.ANIMS[anim]
        poses = [fn(pj.instante(anim, i)) for i in range(n)]
        for d in range(DIRS):
            ids = []
            for p in poses:
                k = (repr(sorted(p.items())), d)       # la misma clave que el horno: mismas poses repetidas
                if k not in cual:
                    cual[k] = len(unicos); unicos.append(puntos_de(pj, sc, p, d))
                ids.append(cual[k])
            anims['%s_%d' % (anim, d)] = ids
    js = {'puntos': PUNTOS, 'origen': [mo.OX, mo.OY], 'radio_cabeza': [round(CABEZA_R[0] * mo.ppu, 2), round(CABEZA_R[2] * mo.ppu * sc.C + CABEZA_R[1] * mo.ppu * sc.S, 2)],
          'u': unicos, 'anims': anims}
    dest = os.path.join(SAL, arma); os.makedirs(dest, exist_ok=True)
    with open(os.path.join(dest, 'esqueleto.json'), 'w') as f:
        json.dump(js, f, separators=(',', ':'))
    print('ESQUELETO', arma, 'poses', len(unicos), 'anims', len(anims), flush=True)


if __name__ == '__main__':
    pedidos = sys.argv[1:]
    if len(pedidos) == 1:
        uno(pedidos[0])
    else:   # cada configuracion en su proceso: elegir() deja cosas puestas de la anterior
        for c in (pedidos or CONFIGS):
            subprocess.run([sys.executable, os.path.abspath(__file__), c])
