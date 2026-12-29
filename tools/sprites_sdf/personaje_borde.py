# ============================================================
#  personaje_borde.py -- SE CORTA ALGO POR EL BORDE DEL LIENZO? (21/12, el jefe vio cortada la espada del verdugo). En vez de
#  pintarlo todo (15 min), lleva a la pantalla lo que mas lejos llega (punta y pomo del arma, contera de la vaina, puntas del
#  arco, cabeza, manos y pies) en TODOS los fotogramas y las 8 direcciones. Segundos.
#  Uso: python tools/sprites_sdf/personaje_borde.py [armas...]   (sin nada, todas)
# ============================================================
import sys, os
import numpy as np
from concurrent.futures import ProcessPoolExecutor
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
ARMAS = ['una', 'dos', 'dual', 'una_pequeno', 'una_normal', 'una_grande', 'maza', 'mazas', 'daga', 'dagas', 'estoque', 'arco', 'ballesta', 'hacha', 'martillo', 'punos', 'baston', 'una_varita']
MARGEN = 3   # el grueso de la hoja y su contorno


def medir(arma):
    import personaje_prueba_sdf as pj
    from sdf_comun import a_pantalla, aplica
    import personaje_armas as armas, personaje_envainar as en, personaje_escudo as escudos, personaje_hacha as hacha
    pj.elegir(arma)
    V, mo = np.array, pj.MODELO
    caja, mal = [999.0, 999.0, -999.0, -999.0], {}
    c, d = (V(v, dtype=float) for v in en.cadera(arma)); d /= np.linalg.norm(d)
    for anim, (n, fn) in pj.ANIMS.items():
        for i in range(n):
            p = fn(pj.instante(anim, i)); X = pj.huesos(p)
            pts = [aplica(X['cabeza'], V(q)) for q in ((0, 0, 21.5), (4.5, 0, 18), (-4.5, 0, 18), (0, 4.5, 18), (0, -4.5, 18))]
            pts += [aplica(X['pierna_' + l], V((1.3 * s, y, 0.0))) for l, s in (('i', 1), ('d', -1)) for y in (-1.2, 2.2)]
            pts += [aplica(X['antebrazo_' + l], pj.MANO(s)) for l, s in (('i', 1), ('d', -1))]
            if arma == 'ballesta':
                pts += [aplica(X['ballesta'], V((x, y, 0))) for y in (-4.5, 7.5) for x in (-4.5, 4.5)] if 'ballesta' in X else []
            elif arma == 'arco':
                pts += [aplica(X['arco'], V((0, y, z))) for y in (-9.0, 0.0, 9.0) for z in (-9.0, 0.0, 9.0)] if 'arco' in X else []
            else:
                b = escudos.base(arma)
                for h, s in (('espada', -1),) + ((('espada_i', 1),) if b == 'dual' else ()):
                    pts += [aplica(X[h], pj.MANO(s) + V((0.0, y, 0.0))) for y in (armas.largo(arma) + 1.5, -4.4 if b == 'dos' else -2.4)]
                if pj.pesadas.de(arma):
                    pts += [aplica(X['espada'], q) for q in pj.pesadas.de(arma).puntos(pj.MANO(-1))]
                if b != 'dos':
                    pts.append(aplica(X['vaina_d'], c + d * (armas.largo(arma) + 2.2)))
            for k in range(8):
                k2 = pj.vida.de_perfil(k, p['perfil']) if p.get('perfil') else int(k + round(p.get('vuelta', 0))) % 8
                q = V([a_pantalla(mo, v, k2) for v in pts], dtype=float)
                a, z = q.min(axis=0)[:2] - MARGEN, q.max(axis=0)[:2] + MARGEN
                caja = [min(caja[0], a[0]), min(caja[1], a[1]), max(caja[2], z[0]), max(caja[3], z[1])]
                if a.min() < 0 or z[0] > mo.W or z[1] > mo.H:
                    mal.setdefault(anim, set()).add(i)
    return arma, caja, {k: sorted(v) for k, v in mal.items()}, (mo.W, mo.H, mo.OX, mo.OY)


if __name__ == '__main__':
    todo = [999, 999, -999, -999]; hay = False
    with ProcessPoolExecutor(int(os.environ.get('PROCESOS', 8))) as pool:
        for arma, c, mal, L in pool.map(medir, sys.argv[1:] or ARMAS):
            todo = [min(todo[0], c[0]), min(todo[1], c[1]), max(todo[2], c[2]), max(todo[3], c[3])]
            hay = hay or bool(mal)
            print('%-12s de los pies: izq %d arr %d der %d aba %d   %s' % (arma, L[2] - c[0], L[3] - c[1], c[2] - L[2], c[3] - L[3], 'CORTADO ' + ' '.join('%s%s' % x for x in mal.items()) if mal else 'cabe'))
    print('FIN:', 'HAY CORTES' if hay else 'TODO CABE', 'lienzo', L)
