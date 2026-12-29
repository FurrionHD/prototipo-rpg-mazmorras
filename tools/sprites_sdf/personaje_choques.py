# ============================================================
#  personaje_choques.py -- ¿ALGO ATRAVIESA EL CUERPO? (18/12/2026, el jefe: "las poses no pueden atravesar el cuerpo: el
#  de la gran espada no puede atravesarse la cabeza con el arma"). Recorre cada fotograma de guardia, andar y atacar de
#  las tres armas y mide, con las mismas formas que se pintan, cuanto se mete:
#    - la HOJA de la espada en la cabeza, el tronco o las piernas;
#    - el ANTEBRAZO y la MANO en la cabeza o el tronco (el brazo "metido dentro del cuerpo").
#  Se mide contra el cuerpo DESNUDO (sin ropa ni armadura): la armadura va pegada a el y sale igual.
#  Uso: python tools/sprites_sdf/personaje_choques.py [arma]   -> una linea por fotograma que choca; al final, el resumen
# ============================================================
import sys, os
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import warnings; warnings.filterwarnings('ignore'); np.seterr(all='ignore')
import personaje_prueba_sdf as pj
from sdf_comun import evalua, aplica

SOLO = [x for x in os.environ.get('ANIM', '').split(',') if x]   # solo esas animaciones
HOLGURA = 0.25   # se admite rozar (el contorno lo tapa); meterse mas, no
CUERPO = ('cuerpo', 'cabeza', 'musloi', 'muslod', 'piernai', 'piernad')


def _cuerpo(pose):
    q = dict(pose, armadura='', ropa_torso='', ropa_piernas='', pelo='')
    return [x for x in pj.escena(q) if x[2] in CUERPO]


def _puntos_hoja(X, hueso, m, largo):
    return np.array([aplica(X[hueso], m + np.array((0.0, 1.3 + largo * k, 0.0))) for k in np.linspace(0.0, 1.0, 48)])


def _puntos_brazo(X, s, n):
    a, b = pj.CODO(s), pj.MUNECA(s)
    pts = [aplica(X['antebrazo_' + n], a * (1 - k) + b * k) for k in np.linspace(0.3, 1.0, 6)]
    pts.append(aplica(X['antebrazo_' + n], pj.MANO(s)))
    return np.array(pts)


def medir(arma):
    pj.elegir(arma)
    peores = []
    for nom, (n, fn) in pj.ANIMS.items():
        if SOLO and nom not in SOLO:
            continue
        for f in range(n):
            t = pj.instante(nom, f)
            pose = fn(t)
            pose['arma'] = arma
            X = pj.huesos(pose)
            L = _cuerpo(pose)
            # LA HOJA (la de la derecha; en dual tambien la izquierda)
            hojas = [] if arma in ('arco', 'ballesta') or pj.punos.es(arma) else [('espada', pj.MANO(pj.DERECHA), pj.armas.largo(arma))]
            if pj.escudos.base(arma) == 'dual':
                hojas.append(('espada_i', pj.MANO(-pj.DERECHA), pj.armas.largo(arma)))
            for hueso, m, largo in hojas:
                pts = np.array([aplica(X[hueso], q) for q in pj.pesadas.de(arma).puntos(m)]) if pj.pesadas.de(arma) else _puntos_hoja(X, hueso, m, largo)
                d, _ = evalua(pj.MODELO, pts, L)
                if d.min() < -HOLGURA:
                    peores.append((nom, f, 'hoja ' + hueso, float(d.min())))
                if pj.escudos.tam(arma):   # y la hoja no atraviesa el escudo, ni el escudo el cuerpo
                    Le = [x for x in pj.escena(dict(pose)) if x[2] == 'escudo']
                    d, _ = evalua(pj.MODELO, _puntos_hoja(X, hueso, m, largo), Le)
                    if d.min() < -0.1:
                        peores.append((nom, f, 'hoja en escudo', float(d.min())))
                    # el brazo de la ESPADA tampoco pisa el escudo
                    d, _ = evalua(pj.MODELO, _puntos_brazo(X, -1, 'd'), Le)
                    if d.min() < 0.8:
                        peores.append((nom, f, 'brazo d escudo', float(d.min() - 0.8)))
                    # la mano y el antebrazo, por DETRAS del escudo (la mano mide 1 de grueso; el antebrazo 0,95)
                    if pose.get('escudo_T') is not None:
                        R, o = X['escudo']
                        y = max([-9.0] + [float(v[1]) for v in ((R.T @ (q - o)) for q in _puntos_brazo(X, 1, 'i')) if abs(v[0]) < 2.6 and abs(v[2]) < 3.2])
                        if y > -0.95:
                            peores.append((nom, f, 'mano en escudo', -0.95 - y))
                    pol = pj.escudos._silueta(pj.escudos.tam(arma))
                    pts = np.array([aplica(X['escudo'], np.array((q[0] * k, -0.36, q[1] * k))) for q in pol for k in (0.0, 0.5, 0.95)])
                    d, _ = evalua(pj.MODELO, pts, L)
                    if d.min() < -HOLGURA:
                        peores.append((nom, f, 'escudo', float(d.min())))
            # EL ANTEBRAZO Y LA MANO, contra el tronco y la cabeza (sin los muslos: la mano puede ir por delante)
            Lt = [x for x in L if x[2] in ('cuerpo', 'cabeza')]
            for s, n2 in ((1, 'i'), (-1, 'd')):
                d, _ = evalua(pj.MODELO, _puntos_brazo(X, s, n2), Lt)
                # el brazo mide 1,1 de grueso: su eje no puede acercarse al cuerpo menos que eso
                if d.min() < 1.05 - HOLGURA:
                    peores.append((nom, f, 'brazo ' + n2, float(d.min() - 1.05)))
    return peores


if __name__ == '__main__':
    armas = sys.argv[1:] or ['una', 'dos', 'dual']
    total = 0
    for a in armas:
        malos = medir(a)
        total += len(malos)
        for nom, f, que, d in malos:
            print('%-5s %-8s fotograma %d: %-14s se mete %.2f' % (a, nom, f, que, -d))
        print('%s: %s' % (a, 'NADA ATRAVIESA' if not malos else '%d choques' % len(malos)))
    print('FIN:', 'TODO BIEN' if total == 0 else 'HAY CHOQUES')
