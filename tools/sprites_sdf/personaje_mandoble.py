# ============================================================
#  personaje_mandoble.py -- EL MANDOBLE LO MANDA EL ARMA (18/12 noche). El jefe: "no lo esta agarrando con las dos manos,
#  solo la usa de postureo". Antes el mandoble colgaba de la mano derecha y la izquierda iba detras con IK: con el puño a
#  un lado de la cadera no llegaba (se quedaba a 4-6 de el). Ahora se anima EL ARMA (donde esta el puño y hacia donde
#  apunta la hoja, en el espacio del tronco) y LAS DOS MANOS van a el con sus huesos (personaje_brazo_ik.py): la derecha
#  arriba, junto a la guarda; la izquierda debajo.
#  (luego: "aunque empiece menos vertical, que el golpe siga siendo hacia abajo": arranca casi vertical y baja)
#  EL TAJO (el jefe: "que ningun golpe sea recto hacia abajo, sino ligeramente en diagonal; asi las manos van para atras
#  sin atravesarse la cabeza"): se carga en alto por detras del hombro DERECHO, baja en DIAGONAL cruzando el cuerpo y
#  acaba abajo a la IZQUIERDA; despues vuelve a la guardia pasando por en medio (sin saltos).
#  Ejes: +X es la izquierda del muñeco, +Y delante (la cara), +Z arriba.
# ============================================================
import sys
import numpy as np
from sdf_comun import tramos
import personaje_hacha as hacha

V = np.array
AGARRE_I = 1.6    # la mano izquierda, tanto por debajo de la derecha en el puño (chibi: las manos juntas)
# Los brazos del chibi miden ~5,5 del hombro a la mano: el puño tiene que ir CERCA DEL PECHO y por el centro (a un lado de
# la cadera, como antes, no llegaba ni estirado). Y al coger un arma a dos manos los HOMBROS SE ADELANTAN (adelanta_*).
ADELANTA = dict(adelanta_i=1.0, adelanta_d=1.0)

# (t, puño, hacia donde apunta la hoja, giro, inclina, sube)
GUARDIA = ((-0.2, 4.2, 11.0), (-0.55, 0.35, 0.76))   # delante del pecho, la hoja DE PIE y a la derecha (hacia delante, desde arriba, se veia tumbada)
TAJO = [
    (0.00, GUARDIA[0], GUARDIA[1], 0.0, 0.0, -0.35),
    (0.30, (-1.7, 2.9, 14.0), (-0.7, -0.45, 0.6), 0.45, -0.1, -0.1),     # cargada: alto, detras del hombro derecho
    (0.44, (-1.0, 4.2, 12.8), (-0.35, 0.3, 0.89), 0.2, 0.05, -0.3),     # arranca: la hoja se pone casi VERTICAL
    (0.56, (0.2, 4.6, 10.6), (0.25, 0.85, -0.45), -0.25, 0.28, -0.7),    # el golpe: baja por delante (de arriba abajo)
    (0.70, (0.1, 4.5, 10.7), (0.35, 0.78, -0.45), -0.35, 0.3, -0.65),    # acaba abajo, un poco a la izquierda (21/12: mas abajo, la punta se metia en el suelo)
    (0.86, (0.0, 4.5, 10.8), (0.05, 0.75, 0.3), -0.2, 0.12, -0.45),      # vuelve por en medio
    (1.00, GUARDIA[0], GUARDIA[1], 0.0, 0.0, -0.35),
]
CLAVES_PASO = [0.0, 0.3, 0.5, 0.7, 1.0]



def agarre(arma):
    """Lo que baja la mano izquierda por el mango."""
    import personaje_pesadas as pesadas
    return pesadas.de(arma).AGARRE if pesadas.de(arma) else AGARRE_I


def transformada(puno, hoja, m):
    """El hueso del arma en el espacio del tronco: la mano en reposo 'm' cae en 'puno' y la hoja (+Y en reposo) apunta a
    'hoja'. La cara plana (X ancho, Z normal) se gira hacia la camara (arriba y delante) para que la hoja se lea ancha."""
    y = V(hoja, dtype=float); y /= np.linalg.norm(y)
    c = V((0.0, 0.5, 0.85))
    z = c - np.dot(c, y) * y
    if np.linalg.norm(z) < 1e-3:
        z = V((1.0, 0.0, 0.0)) - y[0] * y
    z /= np.linalg.norm(z)
    x = np.cross(y, z)
    R = np.stack([x, y, z], axis=1)
    return (R, V(puno, dtype=float) - R @ m)


def guardia(m):
    return dict(espada_T=transformada(GUARDIA[0], GUARDIA[1], m), **ADELANTA)


def tajo(t, m):
    puno = V([tramos(t, [(k[0], k[1][j]) for k in TAJO]) for j in range(3)])
    hoja = V([tramos(t, [(k[0], k[2][j]) for k in TAJO]) for j in range(3)])
    return dict(espada_T=transformada(puno, hoja, m), giro=tramos(t, [(k[0], k[3]) for k in TAJO]),
                inclina=tramos(t, [(k[0], k[4]) for k in TAJO]), sube=tramos(t, [(k[0], k[5]) for k in TAJO]),
                **ADELANTA)


_REFERENCIA = {}   # la postura de los brazos EN GUARDIA (se calcula una vez): de ella parte cada fotograma


def referencia(clave, p_ref, huesos, mano, puntos_brazo, no_pisar, resolver, aplica, objetivo_i):
    """Resuelve una vez, con la rejilla entera, los brazos en la postura de referencia y los guarda."""
    if clave not in _REFERENCIA:
        q = {k: v for k, v in p_ref.items() if k != '_ik'}
        m = mano(-1)
        resolver(q, huesos, lambda X: aplica(X['espada'], m), lambda X: aplica(X['antebrazo_d'], mano(-1)),
                 lambda X: puntos_brazo(X, -1), no_pisar, lado='d')
        resolver(q, huesos, objetivo_i, lambda X: aplica(X['antebrazo_i'], mano(1)), lambda X: puntos_brazo(X, 1),
                 no_pisar, lado='i')
        _REFERENCIA[clave] = {n: tuple(q[c + '_' + n] for c in ('brazo', 'abre', 'codo', 'gira')) for n in 'di'}
    return _REFERENCIA[clave]


def agarrar(p, huesos, mano, puntos_brazo, no_pisar, resolver, aplica):
    """Las dos manos al puño: la derecha a la mano de reposo del arma, la izquierda AGARRE_I mas abajo en el puño. Parten
    de la postura de guardia (sin espasmos de un fotograma a otro)."""
    m = mano(-1)
    # izq_y (la Media espada de la larga): la izquierda coge la HOJA tan arriba, en vez del puño
    baja = V((0.0, p['izq_y'] if 'izq_y' in p else -agarre(p['arma']), 0.0)); d = V((0.0, -p.get('desliza', 0.0), 0.0))   # desliza: cogida mas hacia el final del mango
    obj_i = lambda X: aplica(X['espada'], m + baja + d)
    base = {k: v for k, v in p.items() if k not in ('espada_T', 'giro', 'inclina', 'sube')}
    import personaje_pesadas as pesadas
    base.update((pesadas.de(p['arma']) or sys.modules[__name__]).guardia(m), giro=0.0, inclina=0.0, sube=-0.35)
    ref = referencia(p['arma'], base, huesos, mano, puntos_brazo, no_pisar, resolver, aplica, lambda X: aplica(X['espada'], m + baja))
    resolver(p, huesos, lambda X: aplica(X['espada'], m + d), lambda X: aplica(X['antebrazo_d'], mano(-1)),
             lambda X: puntos_brazo(X, -1), no_pisar, lado='d', preferido=ref['d'])
    resolver(p, huesos, obj_i, lambda X: aplica(X['antebrazo_i'], mano(1)), lambda X: puntos_brazo(X, 1), no_pisar,
             lado='i', preferido=ref['i'])
