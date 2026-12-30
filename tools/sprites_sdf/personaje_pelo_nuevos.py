# ============================================================
#  personaje_pelo_nuevos.py -- LOS PEINADOS NUEVOS (30/12, el jefe: "mas tipos de pelo"; valen para los dos cuerpos)
#  trenza, dos coletas, cola alta, moño alto, melena rizada, rastas, flequillo de lado y trenzas de guerrero.
#  Como los de personaje_pelo.py: piezas en el hueso de la cabeza, sobre el casquete con el flequillo en puntas.
#  La cabeza: centro (0, 0.2, 17.6), radios (3.75, 3.45, 3.55); la cara mira a +Y, la nuca a -Y.
# ============================================================
import numpy as np
from sdf_comun import sd_elipsoide, sd_cono

V = np.array
PEINADOS = ('trenza', 'dos_coletas', 'cola_alta', 'mono_alto', 'rizada', 'rastas', 'flequillo', 'guerrero')
CENTRO = V((0.0, 0.2, 17.6))
RADIOS = V((3.75, 3.45, 3.55))


def _add(e, fn, grupo, mat='pelo'):
    e.add(fn, mat, 0.0, grupo, 'cabeza')


def _cara(P, frente=19.5):
    return np.maximum(np.maximum(1.0 - P[:, 1], P[:, 2] - frente), np.abs(P[:, 0]) - 3.0)


def _no_barba(f, tope=30.0):
    # por debajo de la barbilla solo cae por detras y por los lados (si no, asoma por delante del cuello como una barba)
    return lambda P: np.maximum.reduce([f(P), P[:, 2] - tope, np.minimum(P[:, 1] + 1.3, 16.2 - P[:, 2])])


def _trenza(e, grupo, puntos, r0, r1, ata=True):
    """Una trenza: eslabones alternados a un lado y al otro siguiendo 'puntos' (lo que cae), con su lazo al final."""
    puntos = [V(p, dtype=float) for p in puntos]
    tramos = []
    for a, b in zip(puntos[:-1], puntos[1:]):
        for k in range(3):
            tramos.append(a + (b - a) * (k + 0.5) / 3.0)
    n = len(tramos)
    for i, c in enumerate(tramos):
        r = r0 + (r1 - r0) * i / max(n - 1, 1)
        lado = 0.22 * (1 if i % 2 else -1)
        _add(e, lambda P, c=c + V((lado, 0, 0)), r=r: sd_elipsoide(P, c, V((r * 1.05, r * 0.95, r * 0.8))), grupo)
    if ata:
        fin = puntos[-1]
        _add(e, lambda P, c=fin: sd_elipsoide(P, c, V((r1 * 1.15, r1 * 1.15, 0.28))), grupo + '_lazo', 'pelo_o')
        _add(e, lambda P, a=fin, b=fin + V((0, -0.1, -1.0)): sd_cono(P, a, b, r1 * 0.9, 0.15), grupo + '_punta')


def poner(e, peinado, casco, casquete):
    """casquete(e, grueso, frente, baja, puntas): el de personaje_pelo (con su flequillo). casco: '', 'abierto', 'cerrado'."""
    sin = not casco
    if peinado == 'guerrero':
        if sin:
            _guerrero(e)
        else:
            _trenza(e, 'trenza_g', [(0, -4.0, 16.8), (0, -4.3, 14.4), (0, -4.2, 12.6)], 0.6, 0.45)
        return
    if sin:
        casquete(e, 0.32, 19.7, 15.8, True)
    elif casco == 'abierto':
        casquete(e, 0.15, 19.7, 15.8, True)
    tope = 30.0 if sin else 17.0
    if peinado == 'trenza':
        _trenza(e, 'trenza', [(0, -3.9, 17.6), (0, -4.9, 15.2), (0, -5.0, 12.4), (0, -4.8, 10.0)], 1.0, 0.62)
    elif peinado == 'dos_coletas':
        for s in (1, -1):
            a = V((3.35 * s, -1.4, 16.6))
            _add(e, lambda P, a=a: sd_elipsoide(P, a, V((0.75, 0.75, 0.6))), 'coleta_lazo%d' % s, 'pelo_o')
            _add(e, lambda P, a=a, b=a + V((0.6 * s, -0.5, -1.6)): sd_cono(P, a, b, 0.9, 1.1), 'coleta%d' % s)
            _add(e, lambda P, a=a + V((0.6 * s, -0.5, -1.6)), b=a + V((0.75 * s, -0.4, -4.0)): sd_cono(P, a, b, 1.1, 0.3),
                 'coleta%d' % s)
    elif peinado == 'cola_alta':
        if casco == 'cerrado':
            return
        a = V((0, -3.4, 19.9))
        _add(e, lambda P: sd_elipsoide(P, a, V((0.95, 0.85, 0.7))), 'cola_lazo', 'pelo_o')
        b, c, d = a + V((0, -1.3, 0.15)), a + V((0, -2.4, -1.8)), a + V((0, -2.6, -6.2))
        _add(e, lambda P: sd_cono(P, a, b, 0.95, 1.15), 'cola')
        _add(e, lambda P: sd_cono(P, b, c, 1.15, 1.05), 'cola')
        _add(e, lambda P: sd_cono(P, c, d, 1.05, 0.3), 'cola')
    elif peinado == 'mono_alto':
        if casco != 'cerrado':
            _add(e, lambda P: sd_elipsoide(P, V((0, -0.9, 21.9)), V((1.75, 1.65, 1.35))), 'mono')
            _add(e, lambda P: sd_elipsoide(P, V((0, -0.9, 21.0)), V((1.25, 1.2, 0.3))), 'mono_lazo', 'pelo_o')
        for s in (1, -1):   # dos mechones sueltos que caen por la cara
            _add(e, lambda P, a=V((2.75 * s, 2.1, 19.4)), b=V((3.05 * s, 2.0, 15.9)): sd_cono(P, a, b, 0.42, 0.2),
                 'mechon%d' % s)
    elif peinado == 'rizada':
        def riza(P):
            base = sd_elipsoide(P, CENTRO + V((0, -0.5, -0.9)), V((4.75, 4.45, 4.7)))
            bulto = 0.42 * np.sin(P[:, 0] * 3.1) * np.sin(P[:, 1] * 3.1 + 0.7) * np.sin(P[:, 2] * 3.1 + 1.3)
            return np.maximum(np.maximum(base + bulto, -_cara(P, 19.5)), 13.0 - P[:, 2])
        _add(e, _no_barba(riza, tope), 'melena')
    elif peinado == 'rastas':
        nudo = V((0, -4.0, 18.2))
        _add(e, lambda P: sd_elipsoide(P, nudo, V((1.1, 0.8, 0.8))), 'rastas_lazo', 'pelo_o')
        for k, (dx, dz) in enumerate(((-2.6, -0.6), (-1.3, 0.0), (0.0, 0.2), (1.3, 0.0), (2.6, -0.6))):
            a = nudo + V((dx * 0.35, -0.3, -0.2))
            b = nudo + V((dx, -1.0 - 0.1 * abs(dx), -5.6 + dz - 0.5 * (k % 2)))
            _add(e, lambda P, a=a, b=b: sd_cono(P, a, b, 0.62, 0.45), 'rasta%d' % k)
    elif peinado == 'flequillo':
        # media melena hasta el cuello y un FLEQUILLO LARGO de lado sobre la frente (por encima de los ojos)
        f = lambda P: np.maximum(sd_elipsoide(P, CENTRO + V((0, -0.5, -0.4)), V((4.2, 3.9, 3.85))), -_cara(P, 19.5))
        _add(e, _no_barba(lambda P: np.maximum(f(P), 14.8 - P[:, 2]), tope), 'melena')
        if casco != 'cerrado':
            _add(e, lambda P: sd_cono(P, V((1.3, 2.95, 19.8)), V((-1.7, 3.35, 19.0)), 0.62, 0.55), 'flequillo')
            _add(e, lambda P: sd_cono(P, V((-1.7, 3.35, 19.0)), V((-3.0, 2.7, 18.4)), 0.6, 0.3), 'flequillo')


def _guerrero(e):
    # LOS LADOS RAPADOS y una franja de pelo de delante atras, con DOS TRENZAS pegadas a la cabeza que se juntan en
    # una que cuelga por la nuca
    def lados(P):
        return np.maximum(sd_elipsoide(P, CENTRO + V((0, -0.15, 0.1)), RADIOS + 0.2), np.maximum(-_cara(P, 20.3), 15.9 - P[:, 2]))
    _add(e, lados, 'pelo', 'pelo_o')   # lo rapado, del tono de sombra (de lejos, pelo corto y no calva)
    def franja(P):
        shell = sd_elipsoide(P, CENTRO + V((0, -0.15, 0.2)), RADIOS + 0.32)
        return np.maximum.reduce([shell, np.abs(P[:, 0]) - 1.45, 18.6 - P[:, 2], P[:, 1] - 2.9])
    _add(e, franja, 'franja')
    for s in (1, -1):
        pts = []
        for t in np.linspace(0.15, 1.0, 6):   # de la frente (y +) a la nuca (y -), por encima de la cabeza
            ang = np.pi * (0.32 + 0.62 * t)
            pts.append(CENTRO + V((0.62 * s, np.cos(ang) * (RADIOS[1] + 0.45), np.sin(ang) * (RADIOS[2] + 0.45) - 0.2)))
        _trenza(e, 'trenza_g%d' % s, pts, 0.46, 0.42, ata=False)
    _trenza(e, 'trenza_g', [(0, -4.0, 17.2), (0, -4.3, 14.6), (0, -4.2, 12.6)], 0.62, 0.45)
