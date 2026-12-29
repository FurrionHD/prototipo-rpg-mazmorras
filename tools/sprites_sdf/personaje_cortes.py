# ============================================================
#  personaje_cortes.py -- CORTES EN TODAS LAS DIRECCIONES Y ENCADENADOS (21/12, el jefe: "no quiero que todos los golpes
#  sean siempre iguales": la Rafaga de la daga era el mismo tajo de arriba abajo repetido). Un corte es un ARCO por delante
#  del cuerpo en un plano: solo hay que decir de donde viene. De ahi salen los ocho, y las cadenas:
#    con UN arma, la misma mano los va enlazando (cada uno empieza por donde acabo el anterior)
#    con DOS, se alternan las manos, cada una con el suyo
#  El arco se calcula en cada instante (no hay claves que mezclar), asi la hoja nunca se dobla ni pasa por la cabeza.
# ============================================================
import math
import numpy as np
from sdf_comun import tramos, aplica
from personaje_mandoble import transformada, ADELANTA
from personaje_arco import _al_tronco
import personaje_escudo as escudos
import personaje_piernas as piernas
import personaje_golpes as golpes

V = np.array
# de donde viene, visto por el que pega: (a su derecha = -x, arriba = +z)
R2 = math.sqrt(0.5)
DE = {'abajo': (0.0, 1.0), 'diagonal': (-R2, R2), 'horizontal': (-1.0, 0.0), 'sube_diag': (-R2, -R2), 'sube': (0.0, -1.0),
      'sube_rev': (R2, -R2), 'reves': (1.0, 0.0), 'diag_rev': (R2, R2)}
# CADA CORTE NACE DONDE MURIO EL ANTERIOR (el jefe: "si termina abajo, lo empieza desde ahi hacia el proximo enemigo"): el
# siguiente viene siempre del sitio donde ha quedado la hoja, o del de al lado. La de ocho cierra: del ultimo se vuelve al primero.
CADENA = ('diagonal', 'reves', 'sube_diag', 'abajo', 'sube_rev', 'horizontal', 'diag_rev', 'sube')
RAFAGA = CADENA[:5]
# con dos armas: der, izq, der, izq... y cada mano encadena con LO SUYO
CADENA_2 = ('diagonal', 'horizontal', 'sube_rev', 'reves', 'horizontal', 'abajo', 'reves', 'sube')
RAFAGA_2 = CADENA_2[:6]
POR_GOLPE = 4   # fotogramas de cada golpe: 4 iguales para todos, asi el juego coge el trozo del golpe k en la direccion de SU enemigo
VUELTA = 4      # y los de volver a la guardia
# (21/12, el jefe: "tiene que verse cada tajo, no teletransportarse al siguiente") la Rafaga de DOS dagas lleva mas
# fotogramas por golpe y cada uno mas corto (personaje_laminas.MS 'dagas:rafaga'): dura lo mismo y se ve el corte entero
POR = {('dual', 'rafaga'): 5}


def por(arma, nombre):
    return POR.get((escudos.base(arma), nombre), POR_GOLPE)
ENEMIGOS = (0, 1, -1, -2, 0, 2, 1, -1)   # (lamina) hacia donde esta el de cada golpe


def _suave(u):
    u = min(max(u, 0.0), 1.0)
    return u * u * (3 - 2 * u)


def _arco(de, f, dos, grande):
    """El puño y la hoja del corte que viene de 'de' en el angulo f (+ = aun cargado, 0 = al frente, - = ya ha pasado)."""
    ux, uz = DE[de]
    cx, r = (-0.5, 1.7) if dos else (-1.7, 2.4)
    s, c = math.sin(f), math.cos(f)
    y = (3.5 if dos else 3.3) + (1.3 if dos else 2.3) * max(c, -0.2)
    alto, izq = max(uz * s, 0.0), max(ux * s, 0.0)
    puno = V((cx + ux * r * s - (1.2 if dos else 2.0) * alto * (1.0 - izq), y + 0.6 * izq, 11.0 + uz * (1.9 if uz * s > 0 else 1.3) * s))
    if grande:   # con escudo, el arma no cruza a su lado
        puno[0] = min(puno[0], -2.1)
    return puno, V((ux * s, c, uz * s))


def _limites(de, dos):
    ux, uz = DE[de]
    carga = 1.95 if ux < -0.5 and uz >= 0 else (1.4 if dos else 1.7) if uz > 0.9 else 1.25   # por la derecha se carga atras; por la izquierda, delante
    return carga, -1.05 if uz <= 0.9 else -0.85


CARGA, PEGA = 0.25, 0.75   # del golpe: hasta aqui se arma; aqui ya ha cortado


def _final(de, dos, escudo):
    return -0.45 if escudo and DE[de][0] < 0 else _limites(de, dos)[1]


def _fase(antes, de, u, dos, escudo):
    """Un golpe en su instante u: desde donde quedo la hoja ('antes') a la carga, y el corte."""
    c1 = _limites(de, dos)[0]
    if u >= CARGA:
        return _arco(de, c1 + (_final(de, dos, escudo) - c1) * _suave((u - CARGA) / (PEGA - CARGA)), dos, escudo)
    return _entre(antes, _arco(de, c1, dos, escudo), _suave(u / CARGA))


def _fase_seguida(antes, de, u):
    """(21/12, el jefe: "el tajo ES el golpe: en cuanto llega a su sitio, al instante el siguiente") como _fase pero sin
    quedarse en el final ni frenar al llegar: arma deprisa (0-0.2) y el corte va acelerando hasta su final, que es u = 1."""
    c1 = _limites(de, False)[0]
    if u >= 0.2:   # (la carga corta: larga, la hoja casi no se movia y parecia quieta)
        x = (u - 0.2) / 0.8
        return _arco(de, c1 + (_final(de, False, False) - c1) * x * (0.85 + 0.15 * x), False, False)
    return _entre(antes, _arco(de, c1, False, False), u / 0.2)


def _entre(a, b, w):
    h = a[1] / np.linalg.norm(a[1]) * (1 - w) + b[1] / np.linalg.norm(b[1]) * w
    h = h + V((0.0, 1.2, 0.0)) * 4 * w * (1 - w) * (1.0 - float(a[1] @ b[1])) / 2   # la vuelta, siempre por delante
    q = a[0] * (1 - w) + b[0] * w
    return q + V((0.0, 0.8 * 4 * w * (1 - w), 0.0)), h


def _giro(de, pega):
    ux, uz = DE[de]
    return -0.45 * ux if not pega else 0.45 * ux


def cadena(cad, arma, t, POSE, ik, X_guardia, por_golpe=POR_GOLPE):
    """Todos los golpes de 'cad' seguidos, desde la guardia y de vuelta a ella."""
    fam = golpes.familia(arma)
    dos, dual, esc = fam == 'dos', escudos.base(arma) == 'dual', bool(escudos.tam(arma))
    huesos, mano = ik[0], ik[1]
    n = len(cad)
    fin = n * por_golpe / (n * por_golpe + VUELTA - 1.0)
    s = min(t / fin * n + 1e-6, n - 1e-6); i, u = int(s), s - int(s)
    vuelta = _suave((t - fin) / (1 - fin))

    def g(h):
        q = X_guardia['raiz'][0].T @ (aplica(X_guardia[h], mano(-1 if h == 'espada' else 1)) - X_guardia['raiz'][1])
        d = X_guardia['raiz'][0].T @ X_guardia[h][0] @ V((0.0, 1.0, 0.0))
        return (q, d) if h == 'espada' else (q * V((-1, 1, 1)), d * V((-1, 1, 1)))   # la izquierda, en espejo
    espada = {}
    if dual:   # cada mano tiene sus golpes: los pares la derecha, los impares la izquierda
        for m, h in ((0, 'espada'), (1, 'espada_i')):
            # (21/12, el jefe: "los brazos van independientes: un tajo, y a mitad de el empieza el otro brazo, y a mitad de ese
            # el primero otra vez") cada tajo dura DOS golpes y el de la otra mano arranca a su mitad: siempre hay dos en el
            # aire y ninguna mano se para. El golpe k pega dentro de su trozo [k, k+1] (el juego coge ese trozo)
            suyos = [k for k in range(n) if k % 2 == m]
            tramo = lambda k: (0.0, 1.0) if k == 0 else (0.2, 2.0) if k == 1 else (k - 1.0, k + 1.0)
            hechos = [k for k in suyos if s >= tramo(k)[1]]
            q = _arco(cad[hechos[-1]], _final(cad[hechos[-1]], False, False), False, False) if hechos else g(h)
            if hechos and hechos[-1] == suyos[-1]:   # tras su ultimo tajo ya va volviendo a la guardia mientras la otra acaba
                q = _entre(q, g(h), 0.5 * _suave(min(1.0, s - tramo(hechos[-1])[1])))
            for k in suyos:
                a, b = tramo(k)
                if a <= s < b:
                    q = _fase_seguida(q, cad[k], (s - a) / (b - a))
            espada[h] = _entre(q, g(h), vuelta) if vuelta > 0 else q   # mientras pega la otra, se queda donde acabo
    else:
        q = g('espada') if i == 0 else _arco(cad[i - 1], _final(cad[i - 1], dos, esc), dos, esc)
        q = _fase(q, cad[i], u, dos, esc)
        espada['espada'] = _entre(q, g('espada'), vuelta) if vuelta > 0 else q
    # el cuerpo acompaña: se arma hacia donde carga y se vuelca con el corte; los pies abren el paso y ahi se quedan
    lado = -1 if dual and i % 2 else 1
    g0 = 0.0 if i == 0 else _giro(cad[i - 1], True) * (-1 if dual and (i - 1) % 2 else 1)
    giro = tramos(u, [(0, g0), (CARGA, _giro(cad[i], False) * lado), (PEGA, _giro(cad[i], True) * lado), (1, _giro(cad[i], True) * lado)]) * (1 - vuelta) * (0.4 if esc else 1.0)
    uz = DE[cad[i]][1]
    inclina = tramos(u, [(0, 0.08 if i else 0.0), (CARGA, 0.02 - 0.08 * uz), (PEGA, 0.12 + 0.12 * uz), (1, 0.1)]) * (1 - vuelta)
    k = min(1.0, t / fin * n / 0.8) * (1 - vuelta) * 0.75
    p = POSE(giro=giro, mira=giro, inclina=inclina, **{c: piernas.GUARDIA[c] * (1 - k) + golpes.FONDO[c] * k for c in piernas.GUARDIA})
    p['_golpe'] = i if vuelta <= 0 else n - 1
    for h, (q, d) in espada.items():
        sg = V((-1.0, 1.0, 1.0)) if h == 'espada_i' else V((1.0, 1.0, 1.0))
        p[h + '_T'] = _al_tronco(p, transformada(q * sg, d * sg, mano(-1 if h == 'espada' else 1)))
    if dos:
        p.update(ADELANTA)
        return p
    p['adelanta_d'] = 1.0; p['_ik'] = True
    golpes._agarra(p, 'd', -1, 'espada', ik)
    if dual:
        p['adelanta_i'] = 1.0
        golpes._agarra(p, 'i', 1, 'espada_i', ik)
    elif esc:
        p.update(escudos.en_ataque(escudos.tam(arma), 0.5 * (1 - vuelta) * min(1.0, 4 * t)))
    else:
        p.update(brazo_i=-0.35 + 0.35 * k, abre_i=0.3 + 0.2 * k, codo_i=-0.8)
    return p


def anims(arma):
    """nombre -> (fotogramas, golpes): los ocho cortes sueltos, la cadena de todos y la Rafaga de las dagas."""
    if not arma or arma in ('arco', 'ballesta'):
        return {}
    c, r = (CADENA_2, RAFAGA_2) if escudos.base(arma) == 'dual' else (CADENA, RAFAGA)
    d = {'corte_' + n: (n,) for n in DE}
    d.update(cadena=c, enemigos=c)
    if arma.startswith('daga'):
        d['rafaga'] = r
    return {n: (len(v) * por(arma, n) + VUELTA, v) for n, v in d.items()}
