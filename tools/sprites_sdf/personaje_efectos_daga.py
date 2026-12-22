# ============================================================
#  personaje_efectos_daga.py -- LOS EFECTOS DE LA DAGA en los GIF (21/12). Lo llama personaje_efectos.py:
#    las estelas  de la punta de SU daga (con dos dagas, cada corte dice de que mano: 'd' o 'i'), sacadas de la pose de verdad
#                 (personaje_cortes / personaje_daga_hab no tienen claves de mundo como las pesadas);
#    el humo      de Desaparecer: la bomba del juego (SueloRoto HUMO) donde se rompe el frasco, a sus pies;
#    la ponzoña   del Filo emponzoñado: la del juego (DagaAire.ponzona), en la mano del arma fotograma a fotograma.
# ============================================================
import math
import numpy as np

V = np.array
R = 22   # hasta donde llega la estela (la hoja es corta: con 30 barria mas lejos que la daga)


def _rafaga_dual(n=6, por=5):
    tramo = lambda k: (0.0, 1.0) if k == 0 else (0.2, 2.0) if k == 1 else (k - 1.0, k + 1.0)   # (personaje_cortes.cadena)
    return [(por * (a + 0.2 * (b - a)), por * b, por * (a + 0.75 * (b - a)), 'di'[k % 2]) for k in range(n) for a, b in [tramo(k)]]


_giro = [(22 * (0.5 if k == 0 else 0.505 + 0.09 * k), 22 * (0.55 + 0.09 * k), 22 * (0.55 + 0.09 * k)) for k in range(4)]
TAJOS = {
    'daga': {'rafaga': ([(4 * k + 1, 4 * k + 3, 4 * k + 3) for k in range(5)], R), 'punalada': ([(3.6, 5.8, 5.8)], R),
             'oportunista': ([(14.9, 17.8, 17.8)], R), 'filo': ([], 0), 'desaparecer': (_giro, R)},
    'dagas': {'rafaga': (_rafaga_dual(), R), 'punalada': ([(2.9, 5.1, 5.1), (6.7, 9.0, 9.0, 'i')], R),
              'oportunista': ([(16.8, 19.6, 19.6), (21.3, 24.1, 24.1, 'i')], R), 'filo': ([], 0), 'desaparecer': (_giro, R)},
}
SUELO = {(a, 'desaparecer'): ('HUMO', 10.3, 'circulo', [64, 0, 0], None) for a in ('daga', 'dagas')}   # el radio de su ficha
# (22/12, el jefe: la mano verde del juego era un manchon verde rancio que atraviesa al personaje) fuera: el veneno ya lo
# pinta el muñeco (la hoja se pone verde por donde cae el chorro, personaje_daga_hab.py)
PONZONA = {}


def hoja(arma, anim, f, mano='d'):
    """(puño, hoja) en el mundo con el cuerpo mirando al sur, de la pose de verdad; con la vuelta de Desaparecer ya girada."""
    import personaje_prueba_sdf as pj
    from sdf_comun import aplica
    if pj.ARMA != arma:
        pj.elegir(arma)
    n, fn = pj.ANIMS[anim]
    p = fn(f / float(n - 1 if anim in pj.SE_QUEDAN else n))
    X = pj.huesos(p)
    h = 'espada' if mano == 'd' else 'espada_i'
    q = aplica(X[h], pj.MANO(-1 if mano == 'd' else 1))
    d = X[h][0] @ V((0.0, 1.0, 0.0))
    v = round(p.get('vuelta', 0.0)) + (4 if p.get('salto') else 0)   # el Oportunista, ya al otro lado: de cara atras
    if v:   # se pinta en la direccion d + v: la punta, girada lo mismo (como Vector2.rotated del juego)
        a = -v * math.pi / 4; c, s = math.cos(a), math.sin(a)
        q = V((q[0] * c - q[1] * s, q[0] * s + q[1] * c, q[2])); d = V((d[0] * c - d[1] * s, d[0] * s + d[1] * c, d[2]))
    return q, d


# EL OPORTUNISTA: viaja hecho sombra (el rastro del juego, DagaAire.sombra) hasta SALTO unidades por delante, y sale alli de
# cara al que tenia delante. En el juego lo mueve el combate; en el GIF se pone el muñeco alli y girado (juntar)
SALTO = 50.0
DIRS = [(0, 1), (1, 1), (1, 0), (1, -1), (0, -1), (-1, -1), (-1, 0), (-1, 1)]   # (las de foto_tajos.gd)


def salto(arma, anim, ms):
    """Para camino.json: cuando sale el rastro de sombra y hasta donde llega; o None."""
    if anim != 'oportunista':
        return None
    import personaje_prueba_sdf as pj
    n = pj.ANIMS[anim][0]
    return dict(t=0.34 * n * ms / 1000, d=SALTO)


def donde(arma, anim, i, d, celda):
    """(direccion con que se pinta, dx, dy en pixeles) del muñeco en el fotograma i: tras el salto, al otro lado y girado."""
    import personaje_prueba_sdf as pj
    if anim != 'oportunista':
        return d, 0, 0
    if pj.ARMA != arma:
        pj.elegir(arma)
    if not pj.ANIMS[anim][1](pj.instante(anim, i)).get('salto'):
        return d, 0, 0
    x, y = DIRS[d]; n = math.hypot(x, y)
    return (d + 4) % 8, int(round(x / n * SALTO / celda)), int(round(y / n * SALTO / celda))


def extra(arma, anim, esc, alto, ms):
    """Lo que el gesto lleva aparte (la ponzoña): un dict para camino.json, o None."""
    if anim not in PONZONA:
        return None
    import personaje_prueba_sdf as pj
    from sdf_comun import aplica
    n, fn = pj.ANIMS[anim]
    manos = []
    for i in range(n):
        X = pj.huesos(fn(pj.instante(anim, i)))
        m = aplica(X['antebrazo_d'], pj.MANO(-1)) * esc
        manos.append([round(float(m[0]), 2), round(float(m[1]), 2), round(float(m[2]) * alto, 2)])
    return dict(t=PONZONA[anim] * ms / 1000, manos=manos)
