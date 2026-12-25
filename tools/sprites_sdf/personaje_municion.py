# ============================================================
#  personaje_municion.py -- LAS FLECHAS Y LOS VIROTES SEGUN LA MUNICION CARGADA (25/12)
#  (el jefe: "las flechas y los virotes se deven ver diferentes segun la municion cargada")
#  Con MUNICION=cobre / cobre_veteado / cobre_profundo / hierro / hierro_templado / hierro_negro / acero / acero_plegado /
#  acero_espejo (los materiales del juego, resources/materials/flecha_* y virote_*); sin ella, la basica de siempre.
#  - FORMA POR TIER: T1 punta de hoja pequeña, 2 plumas pardas, astil liso; T2 punta de rombo larga, 3 plumas grises y
#    una ligadura; T3 punta ancha con aletas, plumas rojas y ligaduras de laton. Los virotes igual, cortos y gordos
#    (T1 conica, T2 piramide, T3 con aletas). El perno (cabeza roma) sigue redondo.
#  - COLOR DE LA PUNTA POR SUBTIER: el metal de la paleta del juego (personaje_paleta), del claro al profundo.
#  El efecto de Godot (scripts/fx/flecha_municion.gd) pinta la misma con 'mun_tier' y los colores de colores().
# ============================================================
import os
import numpy as np
import personaje_paleta as paleta
from sdf_comun import sd_cono, sd_elipsoide

V = np.array
ORDEN = {'cobre': (1, 0), 'cobre_veteado': (1, 1), 'cobre_profundo': (1, 2),
         'hierro': (2, 0), 'hierro_templado': (2, 1), 'hierro_negro': (2, 2),
         'acero': (3, 0), 'acero_plegado': (3, 1), 'acero_espejo': (3, 2)}
PLUMAS = {1: (0.55, 0.42, 0.30), 2: (0.62, 0.64, 0.68), 3: (0.78, 0.18, 0.15)}
MUN = os.environ.get('MUNICION', '')


def activa():
    return MUN in ORDEN


def tier():
    return ORDEN[MUN][0] if activa() else 0


def colores():
    """punta (3 tonos), pluma y ligadura, en 0..1 (los usa tambien el efecto de Godot)."""
    t, s = ORDEN[MUN]
    metal = paleta.TABLA['METAL'][t - 1][s]
    punta = paleta._tonos(metal, brillo=True)
    punta[3] = paleta._derivar(metal, 1.4, 0.85)   # el brillo del color de su metal, no blanco
    return {'punta': punta, 'pluma': paleta._tonos(PLUMAS[t]), 'liga': paleta._tonos(paleta.ACENTOS[t - 1])}


def materiales():
    if not activa():
        return {}
    c = colores()
    return {'mun_punta': c['punta'], 'mun_pluma': c['pluma'], 'mun_liga': c['liga']}


def modelo(mo):
    if activa():
        mo.contorno_siempre = tuple(mo.contorno_siempre) + ('mun_punta',)
        mo.especular = tuple(mo.especular) + ('mun_punta',)


def _cono(e, h, g, a, b, ra, rb, mat):
    e.add(lambda P, a=V(a, dtype=float), b=V(b, dtype=float): sd_cono(P, a, b, ra, rb), mat, 0.0, g, h)


def _elip(e, h, g, c, r, mat):
    e.add(lambda P, c=V(c, dtype=float), r=V(r, dtype=float): sd_elipsoide(P, c, r), mat, 0.0, g, h)


def flecha(e, h, largo):
    """La flecha del arco (el eje Y del hueso, la punta en 'largo')."""
    t = tier()
    _cono(e, h, 'flecha', (0, 0, 0), (0, largo - 0.8, 0), 0.46, 0.46, 'asta')
    if t == 1:     # punta de hoja pequeña
        _cono(e, h, 'flecha', (0, largo - 1.1, 0), (0, largo + 0.3, 0), 0.8, 0.15, 'mun_punta')   # (el jefe: mas grande)
    elif t == 2:   # rombo largo
        _cono(e, h, 'flecha', (0, largo - 1.4, 0), (0, largo - 0.7, 0), 0.4, 0.72, 'mun_punta')
        _cono(e, h, 'flecha', (0, largo - 0.7, 0), (0, largo + 0.6, 0), 0.72, 0.12, 'mun_punta')
    else:          # ancha con aletas
        _cono(e, h, 'flecha', (0, largo - 1.1, 0), (0, largo + 0.5, 0), 0.95, 0.15, 'mun_punta')
        for s in (1, -1):
            _cono(e, h, 'flecha', (0, largo - 0.8, 0), (s * 0.95, largo - 1.5, 0), 0.22, 0.14, 'mun_punta')
    if t >= 2:     # ligaduras
        _cono(e, h, 'flecha', (0, 2.3, 0), (0, 2.6, 0), 0.56, 0.56, 'mun_liga')
    if t == 3:
        _cono(e, h, 'flecha', (0, largo - 1.6, 0), (0, largo - 1.3, 0), 0.56, 0.56, 'mun_liga')
    plumas = {1: (0, 180), 2: (0, 120, 240), 3: (0, 120, 240)}[t]
    for ang in plumas:
        a = np.radians(ang)
        _elip(e, h, 'flecha', (0.45 * np.cos(a), 1.0, 0.45 * np.sin(a)), (0.55 + 0.3 * abs(np.cos(a)), 1.1, 0.55 + 0.3 * abs(np.sin(a))), 'mun_pluma')


def virote(e, h, o, cabeza, grueso, largo):
    """El virote de la ballesta (corto y gordo); el perno sigue con la cabeza redonda."""
    t = tier()
    o = V(o, dtype=float)
    r = 0.3 * grueso
    _cono(e, h, 'virote', o, o + V((0.0, largo - 0.7, 0.0)), r, r, 'asta')
    if cabeza == 'roma':
        _elip(e, h, 'virote', o + V((0.0, largo - 0.2, 0.0)), (0.75, 0.75, 0.75), 'mun_punta')
    elif t == 1:   # conica corta
        _cono(e, h, 'virote', o + V((0.0, largo - 1.0, 0.0)), o + V((0.0, largo + 0.35, 0.0)), 0.7 * grueso, 0.14, 'mun_punta')
    elif t == 2:   # piramide
        _cono(e, h, 'virote', o + V((0.0, largo - 1.0, 0.0)), o + V((0.0, largo + 0.5, 0.0)), 0.72 * grueso, 0.1, 'mun_punta')
    else:          # con aletas
        _cono(e, h, 'virote', o + V((0.0, largo - 0.9, 0.0)), o + V((0.0, largo + 0.5, 0.0)), 0.8 * grueso, 0.12, 'mun_punta')
        for s in (1, -1):
            _cono(e, h, 'virote', o + V((0.0, largo - 0.6, 0.0)), o + V((0.8 * s, largo - 1.2, 0.0)), 0.2, 0.13, 'mun_punta')
    if cabeza == 'garfio':
        for s in (1, -1):
            _cono(e, h, 'virote', o + V((0.0, largo - 0.6, 0.0)), o + V((0.55 * s, largo - 1.3, 0.0)), 0.17, 0.12, 'mun_punta')
    if t >= 2:
        _cono(e, h, 'virote', o + V((0.0, 1.6, 0.0)), o + V((0.0, 1.85, 0.0)), r + 0.12, r + 0.12, 'mun_liga')
    _elip(e, h, 'virote', o + V((0.0, 0.7, 0.0)), (0.65, 0.9, 0.18), 'mun_pluma')
    if t >= 2:
        _elip(e, h, 'virote', o + V((0.0, 0.7, 0.0)), (0.18, 0.9, 0.65), 'mun_pluma')


def al_tiro(tiro):
    """Lo que el efecto de Godot necesita para pintar la misma (flecha_municion.gd)."""
    if activa():
        c = colores()
        tiro['mun_tier'] = tier()
        for k in ('punta', 'pluma', 'liga'):
            tiro['mun_' + k] = [[round(float(x), 3) for x in col[:3]] for col in c[k]]
