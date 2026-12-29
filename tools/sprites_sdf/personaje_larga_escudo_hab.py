# ============================================================
#  personaje_larga_escudo_hab.py -- LA ESPADA LARGA CON ESCUDO (a una mano; 22/12). En el juego las de escudo piden escudo
#  NORMAL (escudos_tamanos = [1]): arma 'larga_normal'. Las de dos manos, en personaje_larga_hab.py.
#    tajo_pesado          de arriba abajo con todo el peso; tajo_pesado_escudo: el nodo "Golpe y escudo", tras el tajo el canto
#                         del escudo
#    desarmante           tajo corto de lado al brazo (el escudo se aparta abajo para que pase la hoja)
#    estocada             la hoja en horizontal junto a la cabeza (el escudo tapa mientras), aguanta y se lanza
#    guardia_rota         tajo que abre de lado, escudazo y queda en guardia tras el escudo; _2: el nodo "Doble escudazo"
#    voto                 Voto de guardia: planta los pies, cierra con el escudo delante y la hoja encima, al frente, y aguanta
#    voz                  Voz de mando: alza la espada al cielo y grita, y la baja señalando al frente ("¡A por ellos!")
#  Claves como personaje_espada_hab.py: (t, derecha, escudo, cuerpo); derecha = (puño, angulo, alto); escudo = (centro, gira,
#  tumba) de personaje_escudo.colocar; cuerpo = (giro, inclina, paso, rodilla). None = la guardia de verdad.
# ============================================================
import numpy as np
from sdf_comun import tramos
import personaje_escudo as escudos
import personaje_espada_hab as espada_hab
import personaje_golpes as golpes
import personaje_piernas as piernas
from personaje_mandoble_hab import PIERNAS

V = np.array
TAM = 'normal'
ARMAS = ('larga_pequeno', 'larga_normal', 'larga_grande')   # (22/12) con cualquier escudo; las de escudo NORMAL, solo con el
SOLO_NORMAL = ('guardia_rota', 'guardia_rota_2', 'voto', 'voz')
E_GOLPE = escudos.GOLPE[TAM]                          # apartado a su lado mientras pasa la hoja
E_BAJO = ((3.9, 4.0, 8.8), 0.9, 0.0)                  # abajo y a su lado (atras se escondia tras el cuerpo): que pase el tajo
E_ATRAS = ((3.8, 3.2, 10.2), 0.7, 0.1)                # el escudazo, cargado
# (22/12, el jefe: "se pone el escudo en el pecho") recto ADELANTE, delante de su hombro izquierdo, hasta donde llega el brazo
E_DA = ((2.2, 7.4, 10.8), -0.15, 0.1)                 # ...y el canto adelante
G_DA = 0.3                                            # el giro del cuerpo al dar (con mas, el escudo se iba al centro del pecho)
RETIRA = None   # durante el escudazo la espada sigue en su guardia (el jefe: nada de ponerla rara; solo que no se crucen)
E_CIERRA = escudos.DEFENDER[TAM]                      # cerrado delante
E_TAPA = ((3.2, 3.6, 9.6), 0.5, 0.1)                # tapando mientras la hoja esta arriba
ARRIBA = ((-3.4, 1.8, 15.0), -0.6, 1.8)
ALTA = ((-2.5, 2.8, 15.4), 0.05, 0.0)                 # la estocada: horizontal junto a la cabeza
CIELO = ((-2.6, 2.8, 15.6), -0.2, 3.0)                # la voz: la hoja al cielo
APUNTA = ((-1.4, 6.2, 12.6), 0.0, 0.1)
E_VOTO = ((1.8, 5.4, 10.4), 0.25, 0.1)   # el escudo del voto, delante y un poco a su lado (cerrado del todo pisaba el brazo de la espada)
ENCIMA = ((-3.2, 4.0, 11.6), -0.15, 0.2)              # el voto: la hoja AL LADO del escudo, al frente (encima lo atravesaba)
BAJA = ((-0.6, 5.6, 9.6), 0.0, -0.5)                  # el tajo pesado, abajo

_TP = [(0.0, None, None, None),
       (0.25, ARRIBA, E_GOLPE, (0.5, -0.1, -1.0, 0.0)), (0.38, ((-3.4, 1.6, 15.1), -0.6, 1.9), E_GOLPE, (0.55, -0.12, -1.0, 0.0)),
       (0.5, ((-1.6, 4.6, 13.2), -0.1, 0.6), E_GOLPE, (0.1, 0.05, 0.6, 0.0)), (0.58, BAJA, E_GOLPE, (-0.2, 0.3, 1.2, 0.0))]
_BASH = lambda f0, n: [((f0 + 2) / n, RETIRA, E_GOLPE, (-0.1, 0.1, 0.6, 0.0)),            # retira la espada...
                       ((f0 + 4) / n, RETIRA, E_ATRAS, (-0.4, 0.05, 0.6, 0.0)),            # ...carga el escudo...
                       ((f0 + 6) / n, RETIRA, E_DA, (G_DA, 0.15, 1.4, 0.0)), ((f0 + 8.5) / n, RETIRA, E_DA, (G_DA, 0.15, 1.4, 0.0)),
                       ((f0 + 11) / n, None, E_GOLPE, (0.0, 0.08, 0.4, 0.0))]   # vuelve por su lado
_GR = [(0.0, None, None, None),
       (0.14, ((-4.2, 2.4, 12.0), -1.8, 0.2), E_GOLPE, (0.5, -0.05, -0.6, 0.0)),
       (0.26, ((-1.2, 5.4, 11.4), -0.3, 0.0), E_BAJO, (0.1, 0.1, 0.6, 0.0)),
       (0.33, ((0.8, 4.6, 11.8), 1.1, 0.15), E_BAJO, (-0.4, 0.12, 0.9, 0.0))]
_FIN_GR = lambda t0, t1: [(t0, None, None, (0.0, 0.08, 0.3, 0.0)),
                          (t1, None, None, (0.0, 0.08, 0.3, 0.0))]   # queda en guardia tras el escudo (su guardia de verdad)


def _escudazos(n, t0, veces):
    """Desde el final del tajo de la guardia rota, 'veces' escudazos (cada uno: carga y da)."""
    k, f = [], t0 * n
    k.append(((f + 1.5) / n, RETIRA, E_GOLPE, (-0.1, 0.1, 0.6, 0.0)))   # primero retira la espada (si no, el escudo la atraviesa)
    f += 1.5
    for _ in range(veces):
        k += [((f + 2) / n, RETIRA, E_ATRAS, (-0.4, 0.05, 0.6, 0.0)), ((f + 4) / n, RETIRA, E_DA, (G_DA, 0.15, 1.4, 0.0))]
        f += 5
    k.append(((f + 0.5) / n, None, E_GOLPE, (0.0, 0.08, 0.4, 0.0)))   # el escudo vuelve por su lado, sin pasar por el brazo
    return k, f / n


_k2, _f2 = _escudazos(22, 0.33, 1)
_k3, _f3 = _escudazos(32, 0.33 * 22 / 32, 2)
CLAVES = {
    'tajo_pesado': _TP + [(0.72, BAJA, E_GOLPE, (-0.2, 0.3, 1.2, 0.0)), (1.0, None, None, None)],
    'tajo_pesado_escudo': [(t * 16 / 26, d, e, c) for t, d, e, c in _TP] + _BASH(9.3, 26) + [(1.0, None, None, None)],
    'desarmante': [(0.0, None, None, None),
                   (0.2, ((-3.6, 3.2, 11.6), -1.6, 0.1), E_BAJO, (0.55, -0.04, -0.6, 0.0)),
                   (0.36, ((-1.0, 5.6, 11.2), -0.1, 0.0), E_BAJO, (0.1, 0.1, 0.6, 0.0)),
                   (0.44, ((1.6, 4.6, 11.0), 1.3, 0.05), E_BAJO, (-0.45, 0.12, 0.9, 0.0)),
                   (0.52, ((1.2, 4.2, 11.8), 1.3, 0.6), E_BAJO, (-0.55, 0.1, 0.9, 0.0)),   # (22/12) el remate alto: que no quede
                   (0.66, ((1.2, 4.2, 11.8), 1.3, 0.6), E_BAJO, (-0.55, 0.1, 0.9, 0.0)), (1.0, None, None, None)],   # la hoja tendida sobre el escudo
    'estocada': [(0.0, None, None, None),
                 (0.2, ALTA, E_TAPA, (0.3, -0.1, -0.6, 0.0)), (0.4, ((-2.5, 2.3, 15.5), 0.05, 0.02), E_TAPA, (0.36, -0.14, -0.8, 0.0)),
                 (0.48, ((-1.4, 4.6, 14.2), 0.02, -0.06), E_GOLPE, (-0.05, 0.18, 0.8, 0.0)),
                 (0.56, ((-0.8, 6.2, 13.2), 0.0, -0.1), E_GOLPE, (-0.25, 0.3, 1.4, 0.0)),
                 (0.72, ((-0.8, 6.2, 13.2), 0.0, -0.1), E_GOLPE, (-0.25, 0.3, 1.4, 0.0)), (1.0, None, None, None)],
    'guardia_rota': _GR + _k2 + _FIN_GR(_f2 + 0.12, 0.94) + [(1.0, None, None, None)],
    'guardia_rota_2': [(t * 22 / 32, d, e, c) for t, d, e, c in _GR] + _k3 + _FIN_GR(_f3 + 0.1, 0.94) + [(1.0, None, None, None)],
    'voto': [(0.0, None, None, None), (0.15, None, None, (0.0, -0.12, 0.0, 0.0)),                        # coge aire...
             (0.3, ENCIMA, E_VOTO, (0.0, 0.12, -0.7, 0.0)),                                             # ...y se planta
             (0.85, ENCIMA, E_VOTO, (0.0, 0.12, -0.7, 0.0)), (1.0, None, None, None)],
    'voz': [(0.0, None, None, None), (0.22, CIELO, None, (0.1, -0.15, 0.0, 0.0)), (0.6, CIELO, None, (0.1, -0.18, 0.0, 0.0)),
            (0.7, APUNTA, None, (-0.2, 0.15, 0.9, 0.0)), (0.86, APUNTA, None, (-0.2, 0.15, 0.9, 0.0)), (1.0, None, None, None)],
}
BOCA = {'voz': (0.25, 0.62)}                          # cuando grita
FOTOGRAMAS = {'tajo_pesado': 16, 'tajo_pesado_escudo': 26, 'desarmante': 14, 'estocada': 20, 'guardia_rota': 22, 'guardia_rota_2': 32,
              'voto': 24, 'voz': 22}
_MS = {'tajo_pesado': 60, 'tajo_pesado_escudo': 60, 'desarmante': 55, 'estocada': 60, 'guardia_rota': 60,
          'guardia_rota_2': 60, 'voto': 70, 'voz': 65}
MS = dict(_MS, **{a + ':' + n: v for a in ARMAS for n, v in _MS.items()})   # (sin arma: para que personaje_laminas sepa que son ataques)


def _en(claves, t, g):
    plano = lambda k: [*V(k[1][0] if k[1] else g[0][0]), *(k[1] or g[0])[1:], *V(k[2][0] if k[2] else g[1][0]), *(k[2] or g[1])[1:], *(k[3] or g[2])]
    filas = [(k[0], plano(k)) for k in claves]
    v = [tramos(t, [(f[0], f[1][j]) for f in filas]) for j in range(14)]
    return (V(v[0:3]), v[3], v[4]), (V(v[5:8]), v[8], v[9]), v[10:14]


def pose(nombre, arma, t, POSE, ik, X_guardia):
    mano = ik[1]
    d0 = espada_hab._guardias('una', X_guardia, mano)[0]
    d, e, (giro, inclina, k, r) = _en(CLAVES[nombre], t, (d0, escudos.GUARDIA[TAM], (0.0, 0.0, 0.0, 0.0)))
    tam = escudos.tam(arma)   # (22/12) otro escudo: las mismas claves, a la altura del suyo (su guardia frente a la del normal)
    e = (e[0] + V(escudos.GUARDIA[tam][0]) - V(escudos.GUARDIA[TAM][0]), e[1], e[2])
    base = {c: piernas.GUARDIA[c] + (((golpes.FONDO if k > 0 else golpes.CARGA)[c]) - piernas.GUARDIA[c]) * min(abs(k), 1.0) for c in piernas.GUARDIA}
    base = {c: base[c] * (1 - r) + PIERNAS['rodilla'][c] * r for c in base}
    p = POSE(giro=giro, mira=giro, inclina=inclina, **base)
    p['espada_T'] = golpes._coloca(p, d[0], d[1], d[2], mano(-1))
    p['adelanta_d'] = 1.0
    p['_ik'] = True
    golpes._agarra(p, 'd', -1, 'espada', ik)
    p['escudo_T'] = escudos.colocar(e[0], e[1], e[2])
    p['adelanta_i'] = 1.0
    if nombre in BOCA and BOCA[nombre][0] < t < BOCA[nombre][1]:
        p['boca'] = 'grito'
    return p


def registrar(arma, ANIMS, hacer):
    for n in FOTOGRAMAS:
        ANIMS.pop(n, None)
    if arma in ARMAS:
        for n, f in FOTOGRAMAS.items():
            if arma == 'larga_normal' or n not in SOLO_NORMAL:
                ANIMS[n] = (f, hacer(n))
