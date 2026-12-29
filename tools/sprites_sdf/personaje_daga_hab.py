# ============================================================
#  personaje_daga_hab.py -- LAS HABILIDADES DE LA DAGA (y de las dos dagas) del personaje nuevo (21/12, hablado con el jefe):
#    punalada      Puñalada certera: se encoge y se lanza con la daga recta, que entra y se HUNDE. Con dos, una y luego la otra.
#    filo          Filo emponzoñado: saca un frasco del cinto, MOJA la hoja dentro dos veces, lo guarda y sacude la daga.
#    desaparecer   Desaparecer: tira el frasco de humo a sus pies, se agacha y GIRA bajo dando una puñalada a cada lado.
#                  Con dos dagas la izquierda se queda ENVAINADA (como en el juego, arma_sprites.gd).
#    oportunista   Oportunista: agachado, paso cruzado y la clava de ARRIBA ABAJO, con agarre de puñal. Con dos, una y la otra.
#  Las claves como en personaje_golpes.py (cuerpo SIN girar, +Y = el blanco): (t, derecha, izquierda, cuerpo) con
#  mano = (puño, angulo de la hoja, alto de la hoja) y cuerpo = (giro, inclina, paso). None = la guardia de verdad.
#  La mano izquierda SIEMPRE va por IK: a su daga (dos dagas) o a un hueso 'mano_i' (libre o con el frasco).
# ============================================================
import math
import numpy as np
from sdf_comun import tramos, aplica, comp, sd_elipsoide, sd_cono
from personaje_mandoble import transformada
import personaje_golpes as golpes
import personaje_con_escudo as con_escudo   # (22/12) la izquierda con escudo
import personaje_envainar as envainar
import personaje_piernas as piernas

V = np.array
MAT = {'frasco_veneno': [(0.16, 0.30, 0.12), (0.30, 0.55, 0.20), (0.62, 0.86, 0.42)],
       'frasco_humo': [(0.24, 0.22, 0.30), (0.44, 0.42, 0.52), (0.72, 0.70, 0.80)],
       'frasco_cuello': [(0.42, 0.46, 0.44), (0.66, 0.72, 0.70), (0.88, 0.93, 0.90)],
       'veneno_hoja': [(0.13, 0.40, 0.11), (0.30, 0.72, 0.22), (0.66, 0.96, 0.46)]}
CINTO = ((3.6, 1.2, 8.4), 0.0, 3.0)        # el frasco, colgado a la izquierda del cinto (y la vaina de la izquierda)


def _hacia(puno, punto):
    """(angulo, alto) de una hoja que sale de 'puno' hacia 'punto'."""
    d = V(punto, dtype=float) - V(puno, dtype=float)
    return math.atan2(d[0], d[1]), float(d[2] / max(math.hypot(d[0], d[1]), 0.15))


# EL FILO EMPONZOÑADO (22/12, el jefe: "no tiene sentido untarlo con el frasco por debajo: la gravedad no se invierte; y el
# efecto era un manchon verde que atravesaba al personaje"): la daga TUMBADA delante y el frasco ENCIMA, inclinado, que la
# recorre de la guarda a la punta VERTIENDO; la hoja se queda verde por donde ha caido. Todo con piezas del muñeco (se tapa bien).
_TUMBADA = ((-2.6, 5.4, 10.4), 1.45, 0.0)
_VIERTE = (-1.2, -1.2)                     # el frasco boca abajo hacia la hoja
_VIERTE_DE = ((0.86, 4.92, 14.87), *_VIERTE)    # la boca sobre la guarda
_VIERTE_A = ((4.56, 5.37, 14.87), *_VIERTE)     # y sobre la punta
_AGACHADO = ((-2.2, 3.6, 9.6), 0.4, 0.0)   # el Oportunista, agachado mientras se funde y sale
CUELLO = 2.95                              # de la mano a la boca del frasco
VIERTE = (0.36, 0.62)                      # el chorro
GOTAS = (0.87, 0.91)                       # al sacudirla, sueltan de la punta
PUNTA = 5.75                               # de la mano a la punta de la daga

# ---------- LAS CLAVES (una daga; las dos dagas, aparte donde cambian) ----------
CLAVES = {
    'punalada': {
        'daga': [(0.0, None, None, None),
                 (0.3, ((-3.4, 1.4, 9.8), 0.1, 0.05), ((3.4, 3.4, 10.6), 0.0, 3.0), (0.6, -0.08, -1.0)),
                 (0.48, ((-1.1, 7.4, 10.4), 0.0, -0.05), ((3.8, 0.6, 10.6), 0.0, 3.0), (-0.5, 0.25, 1.25)),
                 (0.62, ((-0.9, 7.9, 10.1), 0.0, -0.1), ((3.8, 0.6, 10.6), 0.0, 3.0), (-0.55, 0.28, 1.3)),
                 (0.74, ((-0.9, 7.9, 10.1), 0.0, -0.1), ((3.8, 0.6, 10.6), 0.0, 3.0), (-0.55, 0.28, 1.3)),
                 (1.0, None, None, None)],
        'dual': [(0.0, None, None, None),
                 (0.18, ((-3.4, 1.4, 9.8), 0.1, 0.05), ((1.8, 3.6, 9.8), -0.4, 0.1), (0.6, -0.08, -1.0)),
                 (0.32, ((-1.1, 7.4, 10.4), 0.0, -0.05), ((3.6, 1.4, 9.6), -0.1, 0.05), (-0.5, 0.25, 1.2)),
                 (0.42, ((-0.9, 7.8, 10.1), 0.0, -0.1), ((3.6, 1.4, 9.6), -0.1, 0.05), (-0.5, 0.27, 1.25)),
                 (0.56, ((-2.2, 2.0, 9.8), 0.2, 0.05), ((1.1, 7.4, 9.8), 0.0, -0.05), (0.5, 0.25, 1.25)),
                 (0.68, ((-2.2, 2.2, 9.8), 0.2, 0.05), ((0.9, 7.8, 9.6), 0.0, -0.1), (0.5, 0.27, 1.3)),
                 (1.0, None, None, None)]},
    # (22/12, el jefe) se FUNDE en sombra agachado, viaja hecho sombra (el rastro del juego, DagaAire SOMBRA) y SALE a la
    # espalda del enemigo, de un charco, y la clava de arriba abajo. Agachado mientras se hunde y sale (ver SOMBRA abajo)
    'oportunista': {
        'daga': [(0.0, None, None, None),
                 (0.1, _AGACHADO, ((3.0, 2.6, 9.6), 0.0, 3.0), (0.1, 0.25, -1.0)),
                 (0.42, _AGACHADO, ((3.0, 2.6, 9.6), 0.0, 3.0), (0.1, 0.25, -1.0)),
                 (0.62, ((-2.8, 3.4, 14.4), 0.0, -2.5), ((2.0, 3.0, 9.4), 0.0, 3.0), (0.35, 0.1, -1.0)),
                 (0.74, ((-0.9, 6.4, 9.4), 0.0, -1.3), ((3.8, 3.2, 10.2), 0.0, 3.0), (-0.35, 0.35, 1.2)),
                 (0.8, ((-0.8, 6.6, 8.8), 0.15, -1.5), ((3.8, 3.2, 10.2), 0.0, 3.0), (-0.4, 0.38, 1.25)),
                 (0.88, ((-0.8, 6.6, 8.8), 0.5, -1.5), ((3.8, 3.2, 10.2), 0.0, 3.0), (-0.4, 0.38, 1.25)),
                 (1.0, None, None, None)],
        'dual': [(0.0, None, None, None),
                 (0.1, _AGACHADO, ((2.6, 3.4, 9.4), -0.4, 0.0), (0.1, 0.25, -1.0)),
                 (0.42, _AGACHADO, ((2.6, 3.4, 9.4), -0.4, 0.0), (0.1, 0.25, -1.0)),
                 (0.6, ((-2.8, 3.4, 14.4), 0.0, -2.5), ((1.8, 3.4, 9.6), -0.3, 0.1), (0.35, 0.1, -1.0)),
                 (0.7, ((-0.9, 6.4, 9.4), 0.0, -1.3), ((3.9, 2.8, 13.6), 0.0, -2.5), (-0.35, 0.35, 1.2)),
                 (0.76, ((-0.8, 6.6, 8.8), 0.15, -1.5), ((3.9, 2.8, 13.8), 0.0, -2.5), (-0.3, 0.36, 1.2)),
                 (0.86, ((-2.0, 3.0, 11.0), 0.3, 0.0), ((0.9, 6.4, 9.0), 0.0, -1.3), (0.35, 0.35, 1.25)),
                 (0.92, ((-2.0, 3.0, 11.0), 0.3, 0.0), ((0.8, 6.6, 8.6), -0.15, -1.5), (0.4, 0.38, 1.25)),
                 (1.0, None, None, None)]},
    'filo': {'daga': [(0.0, None, None, None),
                      (0.16, ((-2.0, 4.6, 10.6), 0.9, 0.0), CINTO, (0.1, 0.05, 0.0)),
                      (0.3, _TUMBADA, ((0.4, 4.9, 14.0), 0.0, 4.0), (-0.1, 0.08, 0.0)),
                      (0.36, _TUMBADA, _VIERTE_DE, (-0.1, 0.08, 0.0)),
                      (0.62, _TUMBADA, _VIERTE_A, (-0.1, 0.08, 0.0)),
                      (0.7, _TUMBADA, ((3.6, 4.6, 13.4), 0.0, 4.0), (-0.05, 0.08, 0.0)),
                      (0.8, ((-2.4, 5.0, 10.8), 1.2, 0.0), CINTO, (0.15, 0.05, 0.0)),
                      (0.86, ((-2.8, 4.4, 11.2), 1.2, -0.5), ((3.6, 1.8, 9.6), 0.0, 3.0), (0.3, 0.08, 0.0)),
                      (0.92, ((-2.0, 5.2, 10.6), 0.3, 0.3), ((3.6, 1.8, 9.6), 0.0, 3.0), (0.0, 0.08, 0.0)),
                      (1.0, None, None, None)]},
    'desaparecer': {'daga': [(0.0, None, None, None),
                             (0.12, ((-2.0, 4.0, 10.2), 0.5, 0.1), CINTO, (0.1, 0.0, 0.0)),
                             (0.21, ((-2.1, 3.7, 10.4), 0.55, 0.1), ((4.3, 0.8, 11.4), 0.0, 2.0), (0.2, -0.02, -0.25)),
                             (0.3, ((-2.2, 3.4, 10.6), 0.6, 0.1), ((3.9, 0.6, 15.0), -0.3, 1.5), (0.35, -0.05, -0.5)),
                             (0.4, ((-2.2, 4.0, 10.0), 0.4, 0.0), ((1.2, 4.2, 9.0), 0.0, 0.5), (-0.2, 0.25, 0.5)),
                             (0.5, ((-2.2, 4.0, 8.4), 0.2, -0.1), ((3.6, 2.4, 8.6), 0.0, 3.0), (0.0, 0.35, -1.0))]
                            + [(0.55 + 0.09 * k + w, ((-1.6, 6.8, 8.0), 0.0, -0.12) if w == 0 else ((-2.0, 4.4, 8.4), 0.2, -0.05),
                                ((3.6, 2.4, 8.6), 0.0, 3.0), (0.0, 0.35, -1.0)) for k in range(4) for w in (0.0, 0.045)]
                            + [(0.92, ((-1.8, 4.2, 10.4), 0.6, 0.2), CINTO, (0.0, 0.1, 0.0)), (1.0, None, None, None)]},
}
FOTOGRAMAS = {'punalada': 12, 'filo': 20, 'desaparecer': 22, 'oportunista': 24}
FOTOGRAMAS_DUAL = {'punalada': 16, 'oportunista': 28}
MS = {'punalada': 60, 'filo': 70, 'desaparecer': 55, 'oportunista': 60, 'dagas:punalada': 55, 'dagas:oportunista': 55}
# el frasco: cuando lo lleva en la mano, y el de humo, cuando vuela al suelo y se rompe
FRASCO = {'filo': ('frasco_veneno', 0.18, 0.8), 'desaparecer': ('frasco_humo', 0.12, 0.47)}
SUELTA, ROMPE = 0.4, 0.47                    # Desaparecer: lo suelta y se rompe contra el suelo
SUELO = V((0.6, 3.6, 0.7))
VUELTAS = (0.52, 0.88)
# EL OPORTUNISTA EN SOMBRA (personaje_sombra.py): (parametro, [(t, valor)]); 'salto' = ya esta al otro lado (el juego mueve al
# muñeco a la espalda del enemigo; en los GIF, personaje_efectos_daga.py lo pone alli y de cara al que estaba delante)
SOMBRA = {'sombra': [(0.06, 0.0), (0.24, 1.0), (0.6, 1.0), (0.74, 0.0)],
          'hunde': [(0.18, 0.0), (0.34, 1.0), (0.5, 1.0), (0.64, 0.0)],
          'charco': [(0.08, 0.0), (0.2, 1.0), (0.34, 1.0), (0.4, 0.0), (0.46, 0.0), (0.52, 1.0), (0.64, 1.0), (0.72, 0.0)]}
SALTO = 0.42   # (escondido: hundido del todo)                      # Desaparecer: la vuelta entera, de direccion en direccion del juego


def es_daga(arma):
    return golpes.familia(arma) in ('daga',) or arma == 'dagas'


def _claves(nombre, arma):
    d = CLAVES[nombre]
    if nombre == 'filo' and con_escudo.lleva(arma):   # (22/12) deja el escudo a la espalda y lo vuelve a coger
        return con_escudo.claves_filo(d['daga'], arma)
    return d['dual'] if arma == 'dagas' and 'dual' in d else d['daga']


def _guardias(arma, X, mano):
    """La derecha, la izquierda y el cuerpo de la guardia de verdad: el gesto sale de ella y vuelve a ella."""
    R, o = X['raiz']
    def de(h, m):
        q = R.T @ (aplica(X[h], m) - o)
        y = R.T @ X[h][0] @ V((0.0, 1.0, 0.0))
        return q, math.atan2(y[0], y[1]), float(y[2] / max(math.hypot(y[0], y[1]), 0.15))
    d = (V(golpes.DAGA[0]), golpes.DAGA[1], golpes.DAGA[2]) if arma != 'dagas' else de('espada', mano(-1))
    if arma == 'dagas':
        i = de('espada_i', mano(1))
    else:
        i = (R.T @ (aplica(X['antebrazo_i'], mano(1)) - o), 0.0, 3.0)
    return d, i, (golpes.DAGA[3] if arma != 'dagas' else 0.0, 0.0, 0.0)


def _en(claves, t, g):
    plano = lambda k: [*V(k[1][0] if k[1] else g[0][0]), *(k[1] or g[0])[1:], *V(k[2][0] if k[2] else g[1][0]), *(k[2] or g[1])[1:], *(k[3] or g[2])]
    filas = [(k[0], plano(k)) for k in claves]
    v = [tramos(t, [(f[0], f[1][j]) for f in filas]) for j in range(13)]
    return (V(v[0:3]), v[3], v[4]), (V(v[5:8]), v[8], v[9]), v[10:13]


def pose(nombre, arma, t, POSE, ik, X_guardia):
    huesos, mano = ik[0], ik[1]
    g = _guardias(arma, X_guardia, mano)
    d, i, (giro, inclina, k) = _en(_claves(nombre, arma), t, g)
    base = {c: piernas.GUARDIA[c] + (((golpes.FONDO if k > 0 else golpes.CARGA)[c]) - piernas.GUARDIA[c]) * min(abs(k), 1.0) for c in piernas.GUARDIA}
    p = POSE(giro=giro, mira=giro, inclina=inclina, **base)
    p['espada_T'] = golpes._coloca(p, d[0], d[1], d[2], mano(-1))
    p['adelanta_d'] = 1.0
    p['_ik'] = True
    golpes._agarra(p, 'd', -1, 'espada', ik)
    fr = FRASCO.get(nombre)
    con = fr is not None and fr[1] <= t < (0.92 if nombre == 'desaparecer' else fr[2])   # el frasco fuera (y la izquierda, envainada)
    if arma == 'dagas' and not con:
        p['adelanta_i'] = 1.0
        p['espada_i_T'] = golpes._coloca(p, i[0], i[1], i[2], mano(1))
        golpes._agarra(p, 'i', 1, 'espada_i', ik)
    else:
        if con_escudo.lleva(arma):   # (22/12) con escudo: la izquierda lo lleva (personaje_con_escudo.py)
            con_escudo.poner(p, 'daga', nombre, arma, t)
        if not con_escudo.lleva(arma) or con_escudo.mano_libre(nombre, t):   # (Filo con escudo: a la espalda, la mano suelta)
            p['mano_i_T'] = golpes._coloca(p, i[0], i[1], i[2], mano(1))
            golpes._agarra(p, 'i', 1, 'mano_i', ik)
        p['envaina_i'] = arma == 'dagas'
    if fr and fr[1] <= t < fr[2]:
        p['frasco'] = fr[0]
        if nombre == 'desaparecer' and t >= SUELTA:   # vuela de la mano al suelo
            u = (t - SUELTA) / (ROMPE - SUELTA)
            a = V(CLAVES['desaparecer']['daga'][3][2][0])
            q = a * (1 - u) + SUELO * u + V((0.0, 0.0, 1.2 * 4 * u * (1 - u)))
            p['frasco_T'] = golpes._coloca(p, q, 0.4 * u, 4.0 - 3.0 * u, mano(1))
    if nombre == 'oportunista':
        p.update({k: tramos(t, [(0.0, v[0][1])] + v + [(1.0, v[-1][1])]) for k, v in SOMBRA.items()})
        p['salto'] = t >= SALTO
    if nombre == 'filo':
        _veneno(p, t, d, i, _claves(nombre, arma), g)
    if nombre == 'desaparecer':
        u = min(max((t - VUELTAS[0]) / (VUELTAS[1] - VUELTAS[0]), 0.0), 1.0)
        p['vuelta'] = -8.0 * u if u < 1.0 else 0.0
    return p


def _veneno(p, t, d, i, claves, g):
    """El chorro (de la boca del frasco a la hoja), lo verde de la hoja (0 a 1 de su largo) y las gotas al sacudirla:
    puntos en el tronco ('veneno_*'), los pone poner()."""
    from personaje_arco import _al_tronco
    al = lambda q: _al_tronco(p, (np.eye(3), V(q, dtype=float)))[1]
    n = lambda a, z: V(golpes._hoja(a, z)) / np.linalg.norm(golpes._hoja(a, z))
    guarda = d[0] + n(d[1], d[2]) * 1.35; punta = d[0] + n(d[1], d[2]) * PUNTA
    if VIERTE[0] <= t < VIERTE[1]:
        boca = i[0] + n(i[1], i[2]) * CUELLO
        caida = V((boca[0], boca[1], guarda[2] + 0.35))
        p['veneno_chorro'] = (al(boca), al(caida))
        p['veneno_s'] = float(np.clip((boca[0] - guarda[0]) / (punta[0] - guarda[0]), 0.05, 1.0))
    elif t >= VIERTE[1]:
        p['veneno_s'] = 1.0
    gotas = []
    for tr in GOTAS:
        if tr <= t < tr + 0.08:
            dr = _en(claves, tr, g)[0]
            q = dr[0] + n(dr[1], dr[2]) * PUNTA - V((0.0, 0.0, 2600.0 * (t - tr) ** 2))
            if q[2] > 0.3:
                gotas.append(al(q))
    p['veneno_gotas'] = gotas


# ---------- LOS HUESOS Y LAS PIEZAS ----------
def huesos(X, p, mano):
    if p.get('mano_i_T') is not None:
        X['mano_i'] = comp(X['torso'], p['mano_i_T'])
        X['frasco'] = comp(X['torso'], p['frasco_T']) if p.get('frasco_T') is not None else X['mano_i']
    if p.get('envaina_i') and 'vaina_i' in X:
        X['espada_i'] = comp(X['vaina_i'], transformada(*envainar._espejo(envainar.CADERA), mano(1)))


def poner(e, p, mano):
    """El frasco, en el hueso 'frasco' (la mano lo coge por la panza y el cuello sale hacia +Y), y el veneno."""
    _poner_veneno(e, p, mano)
    if not p.get('frasco'):
        return
    m = V(mano(1), dtype=float)
    e.add(lambda P, c=m + V((0.0, 1.0, 0.0)): sd_elipsoide(P, c, V((1.2, 1.35, 1.2))), p['frasco'], 0.0, 'frasco', 'frasco')
    e.add(lambda P, a=m + V((0.0, 2.1, 0.0)), b=m + V((0.0, 2.9, 0.0)): sd_cono(P, a, b, 0.5, 0.38), 'frasco_cuello', 0.0, 'frasco', 'frasco')
    e.add(lambda P, c=m + V((0.0, 2.95, 0.0)): sd_elipsoide(P, c, V((0.55, 0.2, 0.55))), 'frasco_cuello', 0.0, 'frasco', 'frasco')


def registrar(arma, ANIMS, hacer):
    """Quita las de otra arma y pone las de la daga: hacer(nombre) -> la funcion de t."""
    for n in FOTOGRAMAS:
        ANIMS.pop(n, None)
    if es_daga(arma):
        for n, f in FOTOGRAMAS.items():
            ANIMS[n] = ((FOTOGRAMAS_DUAL.get(n, f) if arma == 'dagas' else f), hacer(n))


def _poner_veneno(e, p, mano):
    import personaje_armas as armas
    s = p.get('veneno_s', 0.0)
    if s > 0.0:   # lo mojado: la hoja un pelin mas gorda, hasta donde ha llegado el chorro (mismo grupo: sin linea)
        m = V(mano(-1), dtype=float); L = armas.LARGO['daga']; hoja = armas._hoja(m, L, 0.66 * 1.12, 0.52 + 0.1, 1.35)
        e.add(lambda P, m=m, hoja=hoja, hasta=1.35 + L * s: np.maximum(hoja(P), P[:, 1] - m[1] - hasta), 'veneno_hoja', 0.0, 'hoja_espada', 'espada')
    if p.get('veneno_chorro'):
        a, b = p['veneno_chorro']
        e.add(lambda P, a=a, b=b: sd_cono(P, a, b, 0.24, 0.2), 'veneno_hoja', 0.0, 'veneno', 'torso')
    for q in p.get('veneno_gotas', []):
        e.add(lambda P, c=q: sd_elipsoide(P, c, V((0.3, 0.3, 0.42))), 'veneno_hoja', 0.0, 'veneno', 'torso')
