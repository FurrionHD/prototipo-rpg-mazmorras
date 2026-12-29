# ============================================================
#  personaje_muerte_arma.py -- MORIR EN COMBATE, CON EL ARMA EN LA MANO (21/12, el jefe: "agarrada y que se le caiga de la
#  mano y caiga el tambien"). La muerte de siempre (personaje_vida.muerte) lleva el arma guardada: esa es la de fuera de pelea.
#  Esta empieza en guardia, recibe el golpe, se le abren las manos, el arma cae por delante girando, da un rebote pequeño (las
#  grandes pesan: casi nada) y se queda tumbada a su lado; el se desploma como en la de siempre.
#  El arma, al soltarse, va EN EL MUNDO (pose 'arma_mundo', el hueso 'espada' sin manos), en la misma escena que el cuerpo.
#  Primero hacha y mandoble ('dos'); (29/12) todas las de mano: las pequeñas rebotan mas, con dos armas caen las dos, el
#  escudo se queda en el brazo; el arco cae de la izquierda y la flecha por su lado; la ballesta cae con su virote
#  montado. Los puños no sueltan nada.
# ============================================================
import math
import numpy as np
from sdf_comun import aplica, tramos

V = np.array
ARMAS = ('dos', 'hacha', 'martillo')   # las primeras; suelta() dice cuales mas
FOTOGRAMAS = 14
SUELTA = 0.16            # se le abren las manos (el respingo del golpe)
SUELTA_FIN = 0.3         # los brazos ya van a lo suyo
CAE = 0.44               # el arma toca el suelo (antes que el: pesa y no la frena nadie)
REBOTE = {'dos': (0.44, 0.54, 0.35), 'hacha': (0.44, 0.52, 0.25), 'martillo': (0.44, 0.5, 0.15),   # (desde, hasta, cuanto sube): pesadas, casi nada
          'baston': (0.44, 0.54, 0.35), 'larga': (0.44, 0.55, 0.45),
          'una': (0.44, 0.57, 0.6), 'maza': (0.44, 0.55, 0.45), 'estoque': (0.44, 0.57, 0.6), 'daga': (0.44, 0.6, 0.9),   # las pequeñas, mas
          'arco': (0.44, 0.58, 0.7), 'ballesta': (0.44, 0.53, 0.3)}
# (29/12) LO QUE NO ES UNA HOJA EN LA MANO: (eje largo, eje que mira al cielo al quedar tumbado, su medio, lo que toca el
# suelo, cuanto mas lejos de la mano se queda), en el hueso. El arco tumbado de plano; la flecha a su lado; la ballesta
# boca arriba.
def _geo_arco():
    import personaje_arco as ar
    m, c = ar.MEDIO, ar.CURVA
    pts = [V((0.0, -c * u * u, s * m * u)) for u in (0.0, 0.5, 1.0) for s in (1, -1)] + [V((0.0, -c + 0.55, s * (m + 0.75))) for s in (1, -1)]
    return ('z', 'x', V((0.0, -0.8, 0.0)), pts, 2.6)


def _geo_flecha():
    import personaje_arco as ar
    return ('y', 'x', V((0.0, ar.LARGO / 2, 0.0)), [V((0.0, y, 0.0)) for y in (0.0, ar.LARGO / 2, ar.LARGO + 0.3)], 5.2)


def _geo_ballesta():
    import personaje_ballesta as ba
    pts = [V((0.0, y, z)) for y in (-4.5, 0.0, 6.0) for z in (-0.4, 0.8)] + [V((s * ba.ARCO_MEDIO, ba.ARCO_Y, z)) for s in (1, -1) for z in (-0.3, 1.3)]
    return ('y', 'z', V((0.0, 1.0, 0.0)), pts, 0.6)


GEO = {'arco': _geo_arco, 'flecha': _geo_flecha, 'ballesta': _geo_ballesta}
PEGADOS = {'virote': ('ballesta', lambda: __import__('personaje_ballesta').NUEZ + V((0.0, 0.0, 0.1)))}   # van con el otro
DE_DOS = {'dual': 'una', 'dagas': 'daga', 'mazas': 'maza'}   # con dos armas: cual es cada una
LADO = 2.0               # a cuanto de su mano se queda (medio metro de juego)
_BRAZOS = ('brazo_', 'codo_', 'abre_', 'gira_', 'adelanta_')


def familia(arma):
    b = arma.split('_')[0]
    return DE_DOS.get(b, b)


def suelta(arma):
    """Los huesos que se le caen: [(hueso, lado)] (lado 1 = la derecha). Vacio = no tiene muerte con arma."""
    b = arma.split('_')[0]
    if b == 'punos':
        return []
    if b == 'arco':
        return [('arco', -1), ('flecha', -1)]
    if b == 'ballesta':
        return [('ballesta', 1)]
    if b in DE_DOS:
        return [('espada', 1), ('espada_i', -1)]
    return [('espada', 1)]


def registrar(arma, anims):
    if suelta(arma) and familia(arma) in REBOTE:
        anims['muerte_arma'] = (FOTOGRAMAS, anim)
    else:
        anims.pop('muerte_arma', None)


def _girar(eje, a):
    eje = eje / max(np.linalg.norm(eje), 1e-9)
    K = V(((0, -eje[2], eje[1]), (eje[2], 0, -eje[0]), (-eje[1], eje[0], 0)))
    return np.eye(3) + math.sin(a) * K + (1 - math.cos(a)) * K @ K


def _entre(R0, R1, u):
    """El giro de R0 a R1, la parte u (por el camino corto)."""
    Rr = R0.T @ R1
    a = math.acos(max(-1.0, min(1.0, (np.trace(Rr) - 1) / 2)))
    if a < 1e-6:
        return R0
    eje = V((Rr[2, 1] - Rr[1, 2], Rr[0, 2] - Rr[2, 0], Rr[1, 0] - Rr[0, 1]))
    if np.linalg.norm(eje) < 1e-6:   # media vuelta justa: cualquier eje perpendicular
        eje = np.linalg.svd(Rr - np.eye(3))[2][-1]
    return R0 @ _girar(eje, a * u)


def _puntos(pj, arma, lado=1):
    """Lo que puede tocar el suelo, en el hueso del arma."""
    import personaje_armas as armas, personaje_hacha as hacha
    m = pj.MANO(lado * pj.DERECHA)
    pts = [m + V((0.0, y, 0.0)) for y in np.linspace(-4.4 if armas.largo(familia(arma)) > 6 else -1.6, armas.largo(familia(arma)) + 1.5, 12)]
    import personaje_pesadas as pesadas
    if pesadas.de(arma):
        pts += pesadas.de(arma).puntos(m)
    else:
        pts += [m + V((x, 0.9, 0.0)) for x in (-1.6, 1.6)]   # la cruz
    return pts


def _al_suelo(pj, arma, lado=1, hueso='espada'):
    """Donde se queda: junto a su mano, por fuera del cuerpo, tumbada (la cara ancha al cielo)."""
    import personaje_hacha as hacha
    fin = pj.ANIMS['muerte'][1](1.0)
    X = pj.huesos(fin)
    mano = aplica(X['antebrazo_d'], pj.MANO(pj.DERECHA))   # (la izquierda: su reflejo al otro lado del cuerpo, abajo)
    cadera = aplica(X['raiz'], V((0.0, 0.0, 8.0)))
    cabeza = aplica(X['cabeza'], V((0.0, 0.2, 17.6)))
    largo = cabeza - cadera; largo[2] = 0.0; largo /= np.linalg.norm(largo)
    fuera = mano - cadera; fuera[2] = 0.0; fuera -= (fuera @ largo) * largo; fuera /= max(np.linalg.norm(fuera), 1e-6)
    puno = mano + fuera * LADO
    hoja = largo * 0.8 + fuera * 0.6            # la hoja, hacia la cabeza y algo hacia fuera (mas, y se salia del lienzo)
    if lado < 0:   # (29/12) lo de la izquierda: al otro lado del cuerpo (la mano izquierda cae encima del pecho)
        v = puno - cadera
        a = (v @ largo) * largo
        puno = cadera + a - (v - a); puno[2] = mano[2]
        fuera = -fuera
        hoja = largo * 0.8 + fuera * 0.6
    if hueso in GEO:   # (29/12) arco, flecha, ballesta: tumbados por sus ejes
        eje, cielo, medio, pts, aparte = GEO[hueso]()
        h = hoja / np.linalg.norm(hoja); up = V((0.0, 0.0, 1.0)); otro = np.cross(h, up)
        cols = {'x': None, 'y': None, 'z': None}
        cols[eje], cols[cielo] = h, up
        resto = [k for k in 'xyz' if cols[k] is None][0]
        cols[resto] = otro
        R = np.stack([cols['x'], cols['y'], cols['z']], axis=1)
        if np.linalg.det(R) < 0:
            cols[resto] = -otro; R = np.stack([cols['x'], cols['y'], cols['z']], axis=1)
        T = puno + fuera * (aparte + 1.0) - R @ medio
        bajo = min((R @ q + T)[2] for q in pts)
        return R, T + V((0.0, 0.0, 0.15 - bajo))
    m = pj.MANO(lado * pj.DERECHA)
    import personaje_pesadas as pesadas
    if pesadas.de(arma):
        R, T = hacha.transformada_filo(puno, hoja, np.cross(hoja, V((0.0, 0.0, 1.0))), m)
    else:
        y = hoja / np.linalg.norm(hoja); z = V((0.0, 0.0, 1.0)); R = np.stack([np.cross(y, z), y, z], axis=1)
        T = puno - R @ m
    bajo = min((R @ q + T)[2] for q in _puntos(pj, arma, lado))
    return R, T + V((0.0, 0.0, 0.15 - bajo))


def _en_mano(pj, arma):
    """Las armas y los brazos justo al soltarlas (la guardia con el respingo)."""
    p = _pose_golpe(pj, arma, SUELTA)
    X = pj.huesos(p)   # (agarrar deja en p los brazos del agarre)
    return {h: X[h] for h, _ in suelta(arma)}, {k: v for k, v in p.items() if k.startswith(_BRAZOS) or k.startswith('muneca')}


def _pose_golpe(pj, arma, t):
    import personaje_hacha as hacha, personaje_mandoble as mandoble
    import personaje_pesadas as pesadas
    if pesadas.de(arma) or arma == 'dos':
        guardia = (pesadas.de(arma) or mandoble).guardia(pj.MANO(pj.DERECHA))
    else:   # (29/12) las de mano: los brazos de SU guardia (con escudo, tambien el del escudo)
        if arma not in _GUARDIA:
            g = pj.ANIMS['guardia'][1](0.0)
            _GUARDIA[arma] = {k: v for k, v in g.items() if k.startswith(_BRAZOS) or k.startswith('muneca')}
        guardia = _GUARDIA[arma]
    return pj.vida.posar(pj.POSE(**dict(pj.vida.muerte(t), **guardia)), pj._huesos_base)


_GUARDIA = {}


_CACHE = {}


def anim(t):
    import personaje_prueba_sdf as pj
    arma = pj.ARMA
    if t <= SUELTA:
        return _pose_golpe(pj, arma, t)
    if arma not in _CACHE:
        _CACHE[arma] = (_en_mano(pj, arma), {h: _al_suelo(pj, arma, lado, h) for h, lado in suelta(arma)})
    (en_mano, brazos), al_suelo = _CACHE[arma]
    p = pj.POSE(**pj.vida.muerte(t))
    # LOS BRAZOS, del agarre a los de caer
    s = min(1.0, (t - SUELTA) / (SUELTA_FIN - SUELTA)); s = s * s * (3 - 2 * s)
    for k, v in brazos.items():
        p[k] = v * (1 - s) + p.get(k, 0.0) * s
    p['_ik'] = True   # nada de agarrar: el arma ya no esta en las manos
    # EL ARMA: cae (la gravedad: lenta al salir, rapida al llegar) girando hasta quedar tumbada; un rebote pequeño
    u = min(1.0, (t - SUELTA) / (CAE - SUELTA))
    sueltas = {}
    for n, (hueso, lado) in enumerate(suelta(arma)):
        (R0, T0), (R1, T1) = en_mano[hueso], al_suelo[hueso]
        T = T0 * (1 - u * u) + T1 * u * u
        T[2] += 2.2 * u * (1 - u)                      # se le escapa un poco hacia arriba antes de caer
        R = _entre(R0, R1, 1 - (1 - u) ** 1.5)
        a, b, h = REBOTE[familia(arma)]
        a, b = a + 0.03 * n, b + 0.03 * n               # la segunda toca el suelo un poco despues
        if a < t < b:
            k = (t - a) / (b - a)
            T = T + V((0.0, 0.0, h * math.sin(math.pi * k)))
            R = _girar(R1[:, 1], 0.12 * math.sin(math.pi * k)) @ R1   # se mece un poco sobre el mango
        sueltas[hueso] = (R, T)
    for h, (de, off) in PEGADOS.items():   # lo que va montado en otro (el virote en la ballesta)
        if de in sueltas:
            R, T = sueltas[de]
            sueltas[h] = (R, T + R @ off())
    p['arma_mundo'] = sueltas.pop('espada', None)
    if sueltas:
        p['sueltas'] = sueltas   # (29/12) la otra mano (personaje_prueba_sdf.huesos)
    p['arma_quieta'] = u * u * (3 - 2 * u)   # de seguir su giro (en las manos) a quedarse quieta (en el suelo): por_direccion
    return pj.vida.posar(p, pj._huesos_base)


SIGNO = 1.0


def por_direccion(pose, d):
    """AL CAER SE PONE DE PERFIL (vida.de_perfil: la camara salta de 45 en 45) y lo que hay en el suelo giraria con el: el
    hacha ya caida pegaba un brinco. Lo que se suelta va pasando, del giro de el (en las manos) al de la vista final (en el
    suelo): asi se queda quieta donde cae. Lo llaman personaje_prueba_sdf.fotograma y personaje_gpu, con la direccion."""
    if (pose.get('arma_mundo') is None and not pose.get('sueltas')) or not pose.get('perfil'):
        return pose
    import personaje_vida as vida
    from sdf_comun import rz
    k = vida.de_perfil(d, pose['perfil']) - vida.de_perfil(d, 1.0)
    if not k:
        return pose
    Rz = rz(SIGNO * k * math.pi / 4 * pose.get('arma_quieta', 1.0))
    sale = dict(pose)
    if pose.get('arma_mundo') is not None:
        R, T = pose['arma_mundo']
        sale['arma_mundo'] = (Rz @ R, Rz @ T)
    if pose.get('sueltas'):
        sale['sueltas'] = {h: (Rz @ R2, Rz @ T2) for h, (R2, T2) in pose['sueltas'].items()}
    return sale


def sin_hundir(p, huesos):
    """LA MUERTE DE SIEMPRE (arma guardada): tumbado boca arriba, el mandoble de la espalda se metia en el suelo (hasta 2,7).
    Se queda tendido ENCIMA de su arma: el cuerpo sube lo justo (clavarse un poco, hasta 0,6, se deja)."""
    import personaje_prueba_sdf as pj
    import personaje_armas as armas, personaje_hacha as hacha
    X = huesos(p)
    m = pj.MANO(pj.DERECHA)
    import personaje_pesadas as pesadas
    pts = pesadas.de(p['arma']).puntos(m) if pesadas.de(p['arma']) else [m + V((0.0, y, 0.0)) for y in (-2.0, armas.largo(p['arma']) + 1.3)]
    bajo = min(aplica(X['espada'], q)[2] for q in pts)
    if bajo < -0.6:
        p['sube'] += -0.6 - bajo
    return p
